;;; agent-shell-hop.el --- Hop agent-shell sessions between machines in place  -*- lexical-binding: t; -*-

;;; Commentary:

;; The Emacs side of claude-hop v4 (docs/claude-hop-v4.md sections 5 and 7,
;; docs/v4-contract.md sections 7.6, 7.7 and 11).
;;
;; A hopped session runs on the other machine under a long-lived
;; `claude-hop host'.  Its buffer here stays the same buffer, and its ACP
;; process is the local program `claude-hop attach HOST SID --kind emacs
;; --name BUFFER', which reconnects by itself, replays what was missed and
;; reports the link with `_claudeHop/status'.  Emacs reconnects nothing.
;; The buffer's `default-directory' is /ssh:HOST:CWD so file links open
;; remote files; the process itself is started locally.
;;
;; Moving is `claude-hop hop' (out) and `claude-hop back' (home), run as
;; asynchronous processes whose last stdout line is a JSON object with
;; `ok', `error' and `committed'.
;;
;; A request to move is an intent (design 7.4): an idle session moves at
;; once, a mid-turn one when agent-shell emits `turn-complete' (or, for a
;; turn another client ran, when attach reports the turn idle).  At most
;; `my/agent-shell-hop-max-moves' hop/back processes run at once; the rest
;; wait in a queue.
;;
;; Entry points for the Go side (all return at once): `my/agent-shell-hop'
;; (returns "queued"), `my/agent-shell-hop-cancel', `my/agent-shell-hop-list',
;; `my/agent-shell-hop-note'.  Interactive: `my/agent-shell-hop-this',
;; `my/agent-shell-hop-all', `my/agent-shell-hop-cancel-pending'.  For a session picker:
;; `my/agent-shell-hop-hosted-sessions' and `my/agent-shell-hop-open'.

;;; Code:

(require 'agent-shell)
(require 'agent-shell-anthropic)
(require 'acp)
(require 'map)
(require 'seq)
(require 'subr-x)

(defgroup my/agent-shell-hop nil
  "Move agent-shell sessions between machines in place."
  :group 'agent-shell)

(defcustom my/agent-shell-hop-local-label "arch"
  "Header label of this machine, and its `name' in claude-hop's config."
  :type 'string)

(defcustom my/agent-shell-hop-host-labels
  '(("homelab-thinkpad" . "thinkpad") ("homelab" . "thinkpad"))
  "Header labels for hosts, as (HOST . LABEL).  Unlisted hosts show as is."
  :type '(alist :key-type string :value-type string))

(defcustom my/agent-shell-hop-default-host "thinkpad"
  "Where `my/agent-shell-hop-this' sends a local session (a claude-hop alias)."
  :type 'string)

(defcustom my/agent-shell-hop-program "claude-hop"
  "The claude-hop executable on this machine."
  :type 'string)

(defcustom my/agent-shell-hop-max-moves 4
  "At most this many `claude-hop hop'/`back' processes run at once.
Further moves wait in a queue and start as earlier ones finish."
  :type 'natnum)

;;;; Buffer state

(defvar-local my/agent-shell-hop--host nil
  "Host alias claude-hop hosts this buffer's session on, or nil.")
(defvar-local my/agent-shell-hop--sid nil
  "Session id, kept while the client is down and (:session :id) is nil.")
(defvar-local my/agent-shell-hop--cwd nil
  "The session's working directory as a bare path (no TRAMP prefix).")
(defvar-local my/agent-shell-hop--state nil
  "Link state (a symbol) from the last `_claudeHop/status', or nil.")
(defvar-local my/agent-shell-hop--since nil "Unix time the link state began.")
(defvar-local my/agent-shell-hop--detail nil "Detail of the last status.")
(defvar-local my/agent-shell-hop--turn nil "Turn of the last status: idle or running.")
(defvar-local my/agent-shell-hop--queued nil
  "While an accepted move waits to start: (TARGET BY), TARGET nil for home.
It waits for the deferral after `my/agent-shell-hop' answers, or for a
free slot (`my/agent-shell-hop-max-moves').")
(defvar-local my/agent-shell-hop--pending nil
  "The pending intent: nil, or (:to HOST-OR-NIL :requested-by SYMBOL :at TIME).
A nil :to means home.  It waits for the current turn to end.")
(defvar-local my/agent-shell-hop--turn-sub nil
  "Token of this buffer's `turn-complete' subscription, or nil.")
(defvar-local my/agent-shell-hop--swap nil
  "Plist of the move in progress: :op `hop', `back' or `up' (client starting).")
(defvar-local my/agent-shell-hop--incomplete nil
  "Non-nil when a hop committed but did not finish; the host owns the session.")
(defvar-local my/agent-shell-hop--quiet nil
  "Non-nil while tearing a client down: bootstrapping noise is dropped.")
(defvar-local my/agent-shell-hop--local-mcp 'unset
  "The local `agent-shell-mcp-servers' while the session is remote.
`unset' when nothing is saved; else a list holding the buffer-local value,
or nil when the variable was not buffer-local.")

(defvar my/agent-shell-hop--buffers nil "Buffers hopped or opened on a host.")
(defvar my/agent-shell-hop--offline-timer nil "The shared 1 s offline display timer.")
(defvar my/agent-shell-hop--sending nil "Prompt text `agent-shell--send-command' sends.")
(defvar my/agent-shell-hop--movers nil "The running `claude-hop hop'/`back' processes.")
(defvar my/agent-shell-hop--move-queue nil
  "Buffers whose move waits for a free slot, oldest first.")

(defun my/agent-shell-hop--shell-p (buf)
  (and (buffer-live-p buf)
       (eq (buffer-local-value 'major-mode buf) 'agent-shell-mode)))

(defun my/agent-shell-hop--session-id (buf)
  (or (map-nested-elt (buffer-local-value 'agent-shell--state buf) '(:session :id))
      (buffer-local-value 'my/agent-shell-hop--sid buf)))

(defun my/agent-shell-hop--find (sid)
  (seq-find (lambda (b) (and (my/agent-shell-hop--shell-p b)
                             (equal (my/agent-shell-hop--session-id b) sid)))
            (buffer-list)))

(defun my/agent-shell-hop--buffer (sid)
  (or (my/agent-shell-hop--find sid)
      (error "No agent-shell buffer holds session %s" sid)))

(defun my/agent-shell-hop--label (host)
  (if host
      (or (cdr (assoc host my/agent-shell-hop-host-labels)) host)
    my/agent-shell-hop-local-label))

(defun my/agent-shell-hop--busy-p ()
  "Non-nil while the current buffer's session is mid-turn.
In a hosted buffer a turn another client started counts too: attach
reports it as `turn' in `_claudeHop/status'."
  (or (and (boundp 'shell-maker--busy) shell-maker--busy)
      (seq-find (lambda (r) (equal (map-elt r :method) "session/prompt"))
                (map-elt agent-shell--state :active-requests))
      (and my/agent-shell-hop--host (equal my/agent-shell-hop--turn "running"))))

(defun my/agent-shell-hop--live-p ()
  (let ((proc (map-nested-elt agent-shell--state '(:client :process))))
    (and (processp proc) (process-live-p proc)
         (map-nested-elt agent-shell--state '(:session :id)))))

(defun my/agent-shell-hop--local-directory ()
  "A local directory, so `make-process' never goes through TRAMP."
  (let ((home (expand-file-name "~/")))
    (if (and (not (file-remote-p home)) (file-directory-p home))
        home
      temporary-file-directory)))

(defun my/agent-shell-hop--register (buf)
  (add-to-list 'my/agent-shell-hop--buffers buf)
  (my/agent-shell-hop--watch-turns buf))

(defun my/agent-shell-hop--watch-turns (buf)
  "Give BUF its one `turn-complete' subscription, if it has none yet."
  (with-current-buffer buf
    (add-hook 'kill-buffer-hook #'my/agent-shell-hop--killed nil t)
    (unless (and my/agent-shell-hop--turn-sub
                 (seq-find (lambda (s) (equal (map-elt s :token) my/agent-shell-hop--turn-sub))
                           (map-elt agent-shell--state :event-subscriptions)))
      (setq my/agent-shell-hop--turn-sub
            (condition-case err
                (agent-shell-subscribe-to
                 :shell-buffer buf :event 'turn-complete
                 :on-event (lambda (_) (my/agent-shell-hop--turn-ended buf)))
              (error (my/agent-shell-hop--log "%s: no turn subscription: %s"
                                              (buffer-name buf) (error-message-string err))
                     nil))))))

(defun my/agent-shell-hop--killed ()
  (when my/agent-shell-hop--turn-sub
    (ignore-errors (agent-shell-unsubscribe :subscription my/agent-shell-hop--turn-sub))
    (setq my/agent-shell-hop--turn-sub nil))
  (setq my/agent-shell-hop--swap nil
        my/agent-shell-hop--pending nil
        my/agent-shell-hop--queued nil
        my/agent-shell-hop--move-queue (delq (current-buffer) my/agent-shell-hop--move-queue)
        my/agent-shell-hop--buffers (delq (current-buffer) my/agent-shell-hop--buffers))
  (my/agent-shell-hop--update-offline-timer))

(defun my/agent-shell-hop--log (fmt &rest args)
  (with-current-buffer (get-buffer-create " *claude-hop log*")
    (goto-char (point-max))
    (insert (format-time-string "%T ") (apply #'format fmt args) "\n")))

;;;; Header line and mode line (design 5.2)

(defun my/agent-shell-hop--view ()
  "The current buffer's place and link as (TEXT . FACE)."
  (let* ((host my/agent-shell-hop--host)
         (op (plist-get my/agent-shell-hop--swap :op))
         (to (my/agent-shell-hop--label (plist-get my/agent-shell-hop--swap :host)))
         (name (concat "⇢ " (my/agent-shell-hop--label host)))
         (base (my/agent-shell-hop--place-view host name)))
    (cond
     ((eq op 'hop) (cons (format "⌂ → %s hopping…" to) 'shadow))
     ((eq op 'back) (cons (format "⇢ %s → ⌂ returning…" to) 'shadow))
     (my/agent-shell-hop--queued
      (let ((target (car my/agent-shell-hop--queued)))
        (cons (if target
                  (format "⌂ → %s queued…" (my/agent-shell-hop--label target))
                (format "%s → ⌂ queued…" name))
              'shadow)))
     (my/agent-shell-hop--pending
      (cons (format "%s %s → %s after this turn"
                    (if host "⇢" "⌂") (my/agent-shell-hop--label host)
                    (my/agent-shell-hop--label (plist-get my/agent-shell-hop--pending :to)))
            (cdr base)))
     (t base))))

(defun my/agent-shell-hop--place-view (host name)
  "Where the current buffer runs and its link, as (TEXT . FACE)."
  (let ((op (plist-get my/agent-shell-hop--swap :op)))
    (cond
     ((and (not host) (file-remote-p default-directory))
      ;; Opened on a remote directory without claude-hop: not ours.
      (cons (format "⇢ %s (not hosted)"
                    (my/agent-shell-hop--label (file-remote-p default-directory 'host)))
            'shadow))
     ((not host) (cons (concat "⌂ " my/agent-shell-hop-local-label) 'shadow))
     (my/agent-shell-hop--incomplete (cons (concat name " · hop incomplete") 'warning))
     ((or (eq op 'up) (eq my/agent-shell-hop--state 'connecting))
      (cons (concat name " · connecting…") 'shadow))
     (t
      (pcase my/agent-shell-hop--state
        ('offline (cons (format "%s · offline %s · agent still running" name
                                (my/agent-shell-hop--clock my/agent-shell-hop--since))
                        'warning))
        ('needs-you (cons (concat name " · needs you") 'warning))
        ('agent-died (cons (concat name " · agent died") 'error))
        ('stopped (cons (concat name " · stopped") 'shadow))
        ((or 'attached (guard (my/agent-shell-hop--live-p))) (cons name 'success))
        (_ (cons (concat name " · not attached") 'error)))))))

(defun my/agent-shell-hop--clock (since)
  "Time since SINCE (unix seconds) as M:SS."
  (let ((s (max 0 (floor (- (float-time) (or since (float-time)))))))
    (format "%d:%02d" (/ s 60) (% s 60))))

(defun my/agent-shell-hop--segment ()
  "The host segment for the current buffer's header line."
  (let ((view (my/agent-shell-hop--view)))
    (propertize (car view) 'face (cdr view)
                'help-echo (if my/agent-shell-hop--host
                               (format "hosted on %s%s" my/agent-shell-hop--host
                                       (if my/agent-shell-hop--detail
                                           (format " (%s)" my/agent-shell-hop--detail) ""))
                             "running on this machine"))))

(defun my/agent-shell-hop--header-model (fn state &rest args)
  "Around `agent-shell--make-header-model': add the host after the project.
The segment goes into :project-name, which the text and graphical headers
both draw and the header cache key covers."
  (let ((model (apply fn state args))
        (buf (map-elt state :buffer)))
    (condition-case nil
        (let ((seg (with-current-buffer (if (my/agent-shell-hop--shell-p buf) buf (current-buffer))
                     (my/agent-shell-hop--segment))))
          (mapcar (lambda (cell)
                    (if (eq (car cell) :project-name)
                        (cons :project-name (concat (or (cdr cell) "") " " seg))
                      cell))
                  model))
      (error model))))

(defun my/agent-shell-hop--mode-line (s)
  "Filter for `my/claude-mode-line': hosted sessions with their state.
Mode lines draw in every window, so this shows sessions whose buffer
isn't selected (or isn't shown at all)."
  (let (parts)
    (dolist (buf my/agent-shell-hop--buffers)
      (when (and (my/agent-shell-hop--shell-p buf)
                 (buffer-local-value 'my/agent-shell-hop--host buf))
        (with-current-buffer buf
          (let ((view (my/agent-shell-hop--view)))
            (push (propertize (format "⇢%s" (file-name-nondirectory
                                             (directory-file-name (or my/agent-shell-hop--cwd "?"))))
                              'face (cdr view)
                              'help-echo (format "%s: %s" (buffer-name) (car view)))
                  parts)))))
    (if parts
        (concat (or s " ") (string-join (nreverse parts) " ") " ")
      s)))

(defun my/agent-shell-hop--refresh (&optional buf)
  (with-current-buffer (or buf (current-buffer))
    (when (derived-mode-p 'agent-shell-mode)
      (ignore-errors (agent-shell--update-header-and-mode-line)))
    (force-mode-line-update t)))

(defun my/agent-shell-hop--update-offline-timer ()
  "Run the shared 1 s display timer only while some buffer is offline."
  (let ((any (seq-some (lambda (b) (and (buffer-live-p b)
                                        (eq (buffer-local-value 'my/agent-shell-hop--state b) 'offline)))
                       my/agent-shell-hop--buffers)))
    (cond
     ((and any (not (timerp my/agent-shell-hop--offline-timer)))
      (setq my/agent-shell-hop--offline-timer
            (run-at-time 1 1 #'my/agent-shell-hop--offline-tick)))
     ((and (not any) (timerp my/agent-shell-hop--offline-timer))
      (cancel-timer my/agent-shell-hop--offline-timer)
      (setq my/agent-shell-hop--offline-timer nil)))))

(defun my/agent-shell-hop--offline-tick ()
  (dolist (b my/agent-shell-hop--buffers)
    (when (and (buffer-live-p b) (eq (buffer-local-value 'my/agent-shell-hop--state b) 'offline))
      (my/agent-shell-hop--refresh b)))
  (my/agent-shell-hop--update-offline-timer))

;;;; Advice on agent-shell and acp

(defun my/agent-shell-hop--quiet-fragment (fn &rest args)
  "Around `agent-shell--update-fragment': keep bootstrapping out during a move.
The status blocks (\"Starting agent\", \"Resuming session\", placeholders)
and request failures would otherwise land in the conversation each time
the client changes; failures are kept for the move's error message."
  (let* ((state (plist-get args :state))
         (buf (and (listp state) (map-elt state :buffer)))
         (problem (string-match-p "\\`failed-\\|-notices\\'"
                                  (format "%s" (plist-get args :block-id)))))
    (if (and (buffer-live-p buf)
             (or (buffer-local-value 'my/agent-shell-hop--swap buf)
                 (buffer-local-value 'my/agent-shell-hop--quiet buf))
             (or problem (equal (plist-get args :namespace-id) "bootstrapping")))
        (when problem
          (let ((text (string-trim (substring-no-properties
                                    (format "%s" (or (plist-get args :body) ""))))))
            (my/agent-shell-hop--log "%s: %s" (buffer-name buf) text)
            (with-current-buffer buf
              (when my/agent-shell-hop--swap
                (plist-put my/agent-shell-hop--swap :errors
                           (cons text (plist-get my/agent-shell-hop--swap :errors)))))))
      (apply fn args))))

(defun my/agent-shell-hop--resume-by-id (fn &rest args)
  "Around `agent-shell--initiate-session-resume-by-id' during a move.
A failed resume must fail the move: agent-shell's own fallback lists
sessions or starts a new one, which would put a different conversation
into this buffer."
  (let ((buf (current-buffer)))
    (if (and my/agent-shell-hop--swap (not (plist-member args :on-failure)))
        (apply fn (append args
                          (list :on-failure
                                (lambda ()
                                  (my/agent-shell-hop--swap-done
                                   buf (format "couldn't resume session %s"
                                               (plist-get args :session-id)))))))
      (apply fn args))))

(defun my/agent-shell-hop--start-client (fn &rest args)
  "Around `acp--start-client': start a hosted buffer's process locally.
`acp--start-client' gives `make-process' the file handler of
`default-directory', /ssh:HOST:CWD in a hosted buffer, so bind a local one
around the call.  Plain TRAMP buffers are left alone."
  (let ((buf (map-elt (plist-get args :client) :context-buffer)))
    (if (and (buffer-live-p buf) (buffer-local-value 'my/agent-shell-hop--host buf))
        (let ((default-directory (my/agent-shell-hop--local-directory)))
          (apply fn args))
      (apply fn args))))

(defun my/agent-shell-hop--send-command (fn &rest args)
  "Around `agent-shell--send-command': remember the prompt text being sent."
  (let ((my/agent-shell-hop--sending (plist-get args :prompt)))
    (apply fn args)))

(defun my/agent-shell-hop--send-request (fn &rest args)
  "Around `agent-shell--send-request': a prompt refused offline goes back.
attach answers a session/prompt sent while offline with -32000 \"offline,
not sent\".  agent-shell has moved the text out of the input by then, so
put it back at the prompt."
  (let ((text my/agent-shell-hop--sending)
        (buf (current-buffer))
        (fail (plist-get args :on-failure)))
    (if (and text my/agent-shell-hop--host
             (equal (map-elt (plist-get args :request) :method) "session/prompt"))
        (apply fn (plist-put
                   (copy-sequence args) :on-failure
                   (lambda (acp-error raw-message)
                     (when fail (funcall fail acp-error raw-message))
                     (when (and (eql (map-elt acp-error 'code) -32000) (buffer-live-p buf))
                       (with-current-buffer buf
                         (my/agent-shell-hop--restore-view (list :input text)))
                       (message "offline, not sent")))))
      (apply fn args))))

;;;; Notifications

(defun my/agent-shell-hop--on-notification (fn &rest args)
  "Around `agent-shell--on-notification'.
claude-hop's own notifications never reach agent-shell.  A
user_message_chunk outside a turn (another client's prompt, echoed by the
host) is drawn as a prompt rather than as an ACP server bug."
  (let* ((state (plist-get args :state))
         (notification (plist-get args :acp-notification))
         (buf (map-elt state :buffer))
         (method (map-elt notification 'method))
         (params (map-elt notification 'params)))
    (cond
     ((and (stringp method) (string-prefix-p "_claudeHop/" method))
      (when (buffer-live-p buf)
        (pcase method
          ("_claudeHop/status" (my/agent-shell-hop--on-status buf params))
          ("_claudeHop/resolved" (my/agent-shell-hop--on-resolved buf params))
          ("_claudeHop/agentExit"
           (my/agent-shell-hop--insert-note
            buf (format "agent on %s stopped (status %s); the last turn is incomplete, nothing was re-sent"
                        (my/agent-shell-hop--label (buffer-local-value 'my/agent-shell-hop--host buf))
                        (or (map-elt params 'status) (map-elt params 'signal) "?"))))
          ("_claudeHop/request" (my/agent-shell-hop--on-request buf params))
          (_ (my/agent-shell-hop--log "%s: ignoring %s" (buffer-name buf) method)))))
     ((and (buffer-live-p buf)
           (equal method "session/update")
           (equal (map-nested-elt params '(update sessionUpdate)) "user_message_chunk")
           (not (map-elt state :active-requests))
           (not (map-elt state :pending-restore)))
      (with-current-buffer buf
        (my/agent-shell-hop--render-echo fn args state)))
     (t (apply fn args)))))

(defun my/agent-shell-hop--render-echo (fn args state)
  "Render an out-of-turn user_message_chunk above the live prompt.
Does what `agent-shell--render-pending-restore' does for a replay: pretend
a session/load is in flight, and narrow so the text lands above the prompt
and any half-typed input."
  (let ((saved (map-elt state :active-requests))
        (prompt-start (and comint-last-prompt
                           (agent-shell--live-input-prompt-p comint-last-prompt)
                           (car comint-last-prompt))))
    (map-put! state :active-requests (list (list (cons :method "session/load"))))
    ;; Text inserted at the prompt's start must land before the prompt.
    (when prompt-start (set-marker-insertion-type prompt-start t))
    (unwind-protect
        (save-excursion
          (save-restriction
            (when prompt-start
              (narrow-to-region (point-min) (marker-position prompt-start)))
            (apply fn args)))
      (map-put! state :active-requests saved))))

(defun my/agent-shell-hop--on-status (buf params)
  "Store a `_claudeHop/status' (contract 7.7) in BUF and redraw."
  (with-current-buffer buf
    (let ((state (map-elt params 'state)))
      (if (equal state "gap")
          (my/agent-shell-hop--insert-note
           buf "some output from while you were away is no longer in the log; the conversation itself is intact")
        (setq my/agent-shell-hop--state (and (stringp state) (intern state))
              my/agent-shell-hop--since (or (map-elt params 'since) (float-time))
              my/agent-shell-hop--detail (map-elt params 'detail)
              my/agent-shell-hop--turn (map-elt params 'turn)))
      (my/agent-shell-hop--update-offline-timer)
      (my/agent-shell-hop--refresh)
      ;; A turn another client ran has no `turn-complete' here: an idle
      ;; status is when its intent fires.
      (when (and my/agent-shell-hop--pending (equal my/agent-shell-hop--turn "idle"))
        (my/agent-shell-hop--fire buf)))))

(defun my/agent-shell-hop--on-resolved (buf params)
  "Another client answered a permission request: dismiss BUF's prompt for it.
agent-shell keeps a pending request as :permission-request-id on its tool
call and draws it as fragment \"permission-<tool call id>\"."
  (with-current-buffer buf
    (let* ((state agent-shell--state)
           (key (or (map-elt params 'id) (map-elt params 'requestId) (map-elt params 'seq)))
           (by (or (map-elt params 'by) "another client"))
           (pending (seq-filter (lambda (e) (map-elt (cdr e) :permission-request-id))
                                (map-elt state :tool-calls)))
           (entry (seq-find (lambda (e) (equal (map-elt (cdr e) :permission-request-id) key))
                            pending)))
      (when entry
        (agent-shell--delete-fragment :state state :block-id (format "permission-%s" (car entry)))
        (map-put! (map-elt state :tool-calls) (car entry)
                  (map-delete (copy-alist (cdr entry)) :permission-request-id)))
      ;; Without a match there is no clean way to tell which prompt it was.
      (when (and pending (or entry (not (equal by (buffer-name)))))
        (my/agent-shell-hop--insert-note buf (format "answered on %s" by))))))

(defun my/agent-shell-hop--on-request (buf params)
  "Handle `_claudeHop/request' (contract 7.1).
Action \"return\" (the session ran `claude-hop self' on its host) sets the
intent to come home, requested by `session'.  Other actions are ignored."
  (if (not (equal (map-elt params 'action) "return"))
      (message "claude-hop: ignoring request %S" params)
    (with-current-buffer buf
      (if (or my/agent-shell-hop--swap my/agent-shell-hop--queued)
          (message "claude-hop: %s is already moving" (buffer-name))
        (my/agent-shell-hop--request buf nil 'session)))))

;;;; Intents (design 7.4)

(defun my/agent-shell-hop--here-p (target)
  "Non-nil when the current buffer's session already runs at TARGET."
  (and (equal target my/agent-shell-hop--host)
       (not my/agent-shell-hop--incomplete)
       (or (not target) (my/agent-shell-hop--live-p))))

(defun my/agent-shell-hop--set-intent (buf target by)
  "Set BUF's pending intent: move to TARGET (nil for home) when the turn ends."
  (with-current-buffer buf
    (setq my/agent-shell-hop--pending
          (list :to target :requested-by by :at (float-time)))
    (my/agent-shell-hop--watch-turns buf)
    (my/agent-shell-hop--refresh)))

(defun my/agent-shell-hop--clear-intent (buf)
  (with-current-buffer buf
    (when my/agent-shell-hop--pending
      (setq my/agent-shell-hop--pending nil)
      (my/agent-shell-hop--refresh))))

(defun my/agent-shell-hop--request (buf target by)
  "Ask for BUF's session to move to TARGET (nil for home), on behalf of BY.
Already there: the intent is cleared.  Mid-turn: the intent is set (it
replaces an earlier one).  Idle: the move is accepted and starts right
after this returns.  Returns `here', `intent' or `started'."
  (with-current-buffer buf
    (cond
     ((my/agent-shell-hop--here-p target)
      (my/agent-shell-hop--clear-intent buf)
      'here)
     ((my/agent-shell-hop--busy-p)
      (my/agent-shell-hop--set-intent buf target by)
      'intent)
     (t
      (my/agent-shell-hop--clear-intent buf)
      (my/agent-shell-hop--accept buf target by)
      'started))))

(defun my/agent-shell-hop--accept (buf target by)
  "Start the move of BUF to TARGET from a deferral, so callers answer first."
  (with-current-buffer buf
    (setq my/agent-shell-hop--queued (list target by))
    (my/agent-shell-hop--refresh)
    (run-at-time 0 nil #'my/agent-shell-hop--start-queued buf target)))

(defun my/agent-shell-hop--fire (buf)
  "The turn in BUF is over: if an intent is set, clear it and start the move."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (when-let* ((intent my/agent-shell-hop--pending)
                  ((not (or my/agent-shell-hop--swap my/agent-shell-hop--queued))))
        (setq my/agent-shell-hop--pending nil)
        (my/agent-shell-hop--accept buf (plist-get intent :to)
                                    (plist-get intent :requested-by))))))

(defun my/agent-shell-hop--turn-ended (buf)
  "The `turn-complete' handler of BUF."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      ;; This buffer's own turn: the session's turn is over too.
      (when my/agent-shell-hop--host (setq my/agent-shell-hop--turn "idle"))
      (my/agent-shell-hop--fire buf))))

;;;###autoload
(defun my/agent-shell-hop-cancel-pending (&optional buffer)
  "Drop the pending intent of BUFFER (default: this agent-shell buffer)."
  (interactive)
  (let ((buf (or buffer
                 (if (derived-mode-p 'agent-shell-mode) (current-buffer)
                   (or (agent-shell--current-shell) (user-error "No agent-shell here"))))))
    (with-current-buffer buf
      (if (not my/agent-shell-hop--pending)
          (message "claude-hop: nothing pending in %s" (buffer-name))
        (my/agent-shell-hop--clear-intent buf)
        (message "claude-hop: %s stays where it is" (buffer-name))))))

;;;; Moving the buffer

(defun my/agent-shell-hop--cwd-function ()
  "Buffer-local `agent-shell-cwd-function' of a hosted buffer."
  (concat (file-remote-p default-directory) my/agent-shell-hop--cwd))

(defun my/agent-shell-hop--configure (host)
  "Point the current buffer at HOST (nil for here) for the next client."
  (if host
      (progn
        (setq default-directory
              (file-name-as-directory (format "/ssh:%s:%s" host my/agent-shell-hop--cwd)))
        (setq-local agent-shell-cwd-function #'my/agent-shell-hop--cwd-function)
        ;; The emacs-tools MCP server listens on this machine's localhost.
        (when (eq my/agent-shell-hop--local-mcp 'unset)
          (setq my/agent-shell-hop--local-mcp
                (and (local-variable-p 'agent-shell-mcp-servers) (list agent-shell-mcp-servers))))
        (setq-local agent-shell-mcp-servers nil)
        (setq-local agent-shell-anthropic-claude-acp-command
                    (list my/agent-shell-hop-program "attach" host my/agent-shell-hop--sid
                          "--kind" "emacs" "--name" (buffer-name))))
    (setq default-directory (file-name-as-directory my/agent-shell-hop--cwd))
    (kill-local-variable 'agent-shell-cwd-function)
    (unless (eq my/agent-shell-hop--local-mcp 'unset)
      (if my/agent-shell-hop--local-mcp
          (setq-local agent-shell-mcp-servers (car my/agent-shell-hop--local-mcp))
        (kill-local-variable 'agent-shell-mcp-servers))
      (setq my/agent-shell-hop--local-mcp 'unset))
    (kill-local-variable 'agent-shell-anthropic-claude-acp-command)
    (setq my/agent-shell-hop--state nil my/agent-shell-hop--detail nil
          my/agent-shell-hop--turn nil))
  (setq my/agent-shell-hop--host host)
  (my/agent-shell-hop--update-offline-timer)
  ;; session/resume: the buffer already shows the history.
  (setq-local agent-shell-session-restore-verbosity 'minimal))

(defun my/agent-shell-hop--teardown ()
  "Shut the current buffer's client down, ready for `agent-shell--handle'."
  (let ((state agent-shell--state)
        (sid (my/agent-shell-hop--session-id (current-buffer))))
    (let ((my/agent-shell-hop--quiet t))
      (when-let* ((client (map-elt state :client)))
        (ignore-errors (acp--fail-pending-requests :client client :event "claude-hop: moving")))
      (agent-shell--shutdown))
    (map-put! (map-elt state :session) :id nil)
    (map-put! state :resume-session-id sid)
    (map-put! state :pending-restore nil)
    (map-put! state :active-requests nil)
    ;; Don't re-apply the default model and mode over the session's own;
    ;; the host applies the session's settings (contract 7.5).
    (map-put! state :set-model t)
    (map-put! state :set-session-mode t)
    (map-put! state :set-config-options t)))

(defun my/agent-shell-hop--save-view (buf)
  "Point, windows and half-typed input of BUF, to put back after a move."
  (with-current-buffer buf
    (let* ((prompt-end (and comint-last-prompt
                            (agent-shell--live-input-prompt-p comint-last-prompt)
                            (marker-position (cdr comint-last-prompt))))
           (pos (lambda (p)
                  ;; In the input area: as an offset from the end, which
                  ;; output landing above the prompt doesn't move.
                  (if (and prompt-end (>= p prompt-end))
                      (cons 'input (- (point-max) p))
                    (copy-marker p)))))
      (list :input (and prompt-end (buffer-substring prompt-end (point-max)))
            :point (funcall pos (point))
            :windows (mapcar (lambda (w)
                               (list w (funcall pos (window-point w))
                                     (copy-marker (window-start w))))
                             (get-buffer-window-list buf nil t))))))

(defun my/agent-shell-hop--restore-view (view)
  "Put VIEW back; with only :input, put that text at the live prompt."
  (let* ((prompt-end (and comint-last-prompt
                          (agent-shell--live-input-prompt-p comint-last-prompt)
                          (marker-position (cdr comint-last-prompt))))
         (input (plist-get view :input))
         (pos (lambda (p)
                (if (markerp p)
                    (prog1 (marker-position p) (set-marker p nil))
                  (max (or prompt-end (point-min)) (- (point-max) (cdr p)))))))
    (when (and input prompt-end
               (not (equal (buffer-substring-no-properties prompt-end (point-max))
                           (substring-no-properties input))))
      (let ((inhibit-read-only t))
        (delete-region prompt-end (point-max))
        (goto-char (point-max))
        (insert input)))
    (when (plist-get view :point)
      (goto-char (funcall pos (plist-get view :point))))
    (pcase-dolist (`(,w ,p ,start) (plist-get view :windows))
      (when (and (window-live-p w) (eq (window-buffer w) (current-buffer)))
        (set-window-start w start t)
        (set-window-point w (funcall pos p)))
      (set-marker start nil))))

(defun my/agent-shell-hop--swap (buf target)
  "Move BUF's session to TARGET (a host alias, or nil for here).  Asynchronous."
  (with-current-buffer buf
    (let ((host my/agent-shell-hop--host))
      (cond
       (my/agent-shell-hop--swap (error "Session is already moving"))
       ((and target host (not (equal target host)))
        (error "Session runs on %s; bring it home first" (my/agent-shell-hop--label host)))
       ((and (not target) (not host)) (error "Session already runs here"))
       ((and (not host) (file-remote-p default-directory))
        (error "This buffer runs over TRAMP, not claude-hop"))
       (t (my/agent-shell-hop--move buf (if target 'hop 'back) (or target host)))))))

(defun my/agent-shell-hop--config-args ()
  "claude-hop arguments for the session's config options, or its mode."
  (let ((options (agent-shell--config-options agent-shell--state))
        (mode-id (map-nested-elt agent-shell--state '(:session :mode-id))))
    (cond
     (options (mapcan (lambda (o)
                        (when (map-elt o :current-value)
                          (list "--config-option"
                                (format "%s=%s" (map-elt o :id) (map-elt o :current-value)))))
                      options))
     (mode-id (list "--mode" mode-id)))))

(defun my/agent-shell-hop--move (buf op host)
  "Run claude-hop OP (`hop' or `back') for BUF's session and HOST.
The client is torn down first; the result decides which client comes up."
  (with-current-buffer buf
    (let ((sid (or (my/agent-shell-hop--session-id buf)
                   (error "Buffer %s has no session yet" (buffer-name))))
          (view (my/agent-shell-hop--save-view buf)))
      (setq my/agent-shell-hop--sid sid)
      (unless my/agent-shell-hop--cwd
        (setq my/agent-shell-hop--cwd
              (file-name-as-directory (file-local-name (agent-shell-cwd)))))
      (my/agent-shell-hop--register buf)
      (if (>= (my/agent-shell-hop--slots-used) my/agent-shell-hop-max-moves)
          ;; No free slot: wait in the queue, client untouched.
          (progn
            (setq my/agent-shell-hop--queued (list (and (eq op 'hop) host) 'queue))
            (unless (memq buf my/agent-shell-hop--move-queue)
              (setq my/agent-shell-hop--move-queue
                    (append my/agent-shell-hop--move-queue (list buf))))
            (my/agent-shell-hop--refresh))
      (let ((args (append (list (symbol-name op) sid (if (eq op 'hop) "--to" "--from") host
                                "--cwd" (directory-file-name my/agent-shell-hop--cwd) "--json")
                          (and (eq op 'hop) (my/agent-shell-hop--config-args)))))
        (setq my/agent-shell-hop--swap (list :op op :host host :view view))
        (my/agent-shell-hop--teardown)
        (my/agent-shell-hop--refresh)
        (let (proc)
          (setq proc
                (my/agent-shell-hop--run
                 args (lambda (text status)
                        (setq my/agent-shell-hop--movers (delq proc my/agent-shell-hop--movers))
                        (unwind-protect
                            (my/agent-shell-hop--moved buf op host view
                                                       (my/agent-shell-hop--result text status args))
                          (my/agent-shell-hop--pump)))))
          (when (processp proc) (push proc my/agent-shell-hop--movers))))))))

(defun my/agent-shell-hop--slots-used ()
  "How many `claude-hop hop'/`back' processes are running."
  (setq my/agent-shell-hop--movers (seq-filter #'process-live-p my/agent-shell-hop--movers))
  (length my/agent-shell-hop--movers))

(defun my/agent-shell-hop--pump ()
  "Start queued moves while slots are free."
  (while (and my/agent-shell-hop--move-queue
              (< (my/agent-shell-hop--slots-used) my/agent-shell-hop-max-moves))
    (let ((buf (pop my/agent-shell-hop--move-queue)))
      (when (and (buffer-live-p buf) (buffer-local-value 'my/agent-shell-hop--queued buf))
        (my/agent-shell-hop--start-queued
         buf (car (buffer-local-value 'my/agent-shell-hop--queued buf)))))))

(defun my/agent-shell-hop--result (text status args)
  "The JSON object on the last line of TEXT, or one made from exit STATUS."
  (or (my/agent-shell-hop--parse (car (last (split-string text "\n" t "[ \t\r]+"))))
      `((ok . nil) (committed . nil)
        (error . ,(format "claude-hop %s exited %s%s" (car args) status
                          (if (string-blank-p text) "" (concat ": " (string-trim text))))))))

(defun my/agent-shell-hop--moved (buf op host view result)
  "Act on the RESULT of claude-hop OP for BUF and HOST (contract 9.3)."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (setq my/agent-shell-hop--swap nil)
      (let* ((err (map-elt result 'error))
             (label (my/agent-shell-hop--label host))
             (hosted (if (eq op 'hop)
                         (or (map-elt result 'ok) (map-elt result 'committed)
                             my/agent-shell-hop--incomplete)
                       (not (or (map-elt result 'ok) (map-elt result 'committed)))))
             (note (cond
                    ((map-elt result 'ok) nil)
                    ((and (eq op 'hop) hosted)
                     (format "hop to %s incomplete: %s. M-x my/agent-shell-hop-this to finish"
                             label err))
                    ((eq op 'hop) (format "hop to %s failed: %s" label err))
                    (hosted (format "return from %s failed: %s" label err))
                    (t (format "back home, but %s: %s" label err)))))
        (my/agent-shell-hop--configure (and hosted host))
        (setq my/agent-shell-hop--incomplete
              (and (eq op 'hop) hosted (not (map-elt result 'ok))))
        (if my/agent-shell-hop--incomplete
            ;; The host owns the session: no local agent.
            (progn (my/agent-shell-hop--restore-view view)
                   (my/agent-shell-hop--refresh))
          (when hosted (setq my/agent-shell-hop--state 'connecting))
          (my/agent-shell-hop--bring-up buf view))
        (when note
          (message "claude-hop: %s" note)
          (my/agent-shell-hop--insert-note buf note))))))

(defun my/agent-shell-hop--bring-up (buf view)
  "Start BUF's client again (as configured) and restore VIEW once it is up."
  (with-current-buffer buf
    (setq my/agent-shell-hop--swap
          (list :op 'up :host my/agent-shell-hop--host :view view :errors nil
                :subscriptions
                (list (agent-shell-subscribe-to
                       :shell-buffer buf :event 'init-finished
                       :on-event (lambda (_) (my/agent-shell-hop--swap-done buf nil)))
                      (agent-shell-subscribe-to
                       :shell-buffer buf :event 'error
                       :on-event (lambda (e)
                                   (my/agent-shell-hop--swap-done
                                    buf (or (map-nested-elt e '(:data :message)) "agent error")))))))
    (my/agent-shell-hop--refresh)
    (condition-case err
        (agent-shell--handle :shell-buffer buf)
      (error (my/agent-shell-hop--swap-done buf (error-message-string err))))))

(defun my/agent-shell-hop--swap-done (buf err)
  "Finish bringing BUF's client up, successfully when ERR is nil."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (when-let* ((swap my/agent-shell-hop--swap))
        (setq my/agent-shell-hop--swap nil)
        (dolist (token (plist-get swap :subscriptions))
          (ignore-errors (agent-shell-unsubscribe :subscription token)))
        (if (not err)
            (message "claude-hop: %s now runs on %s" (buffer-name)
                     (my/agent-shell-hop--label my/agent-shell-hop--host))
          (let ((msg (string-join (cons err (reverse (plist-get swap :errors))) "; ")))
            (my/agent-shell-hop--teardown)
            (setq my/agent-shell-hop--state nil)
            (message "claude-hop: %s" msg)
            (my/agent-shell-hop--insert-note
             buf (format "couldn't start the session's client: %s. M-x my/agent-shell-hop-this %s"
                         msg (if my/agent-shell-hop--host "to try again" "after fixing it")))))
        (my/agent-shell-hop--restore-view (plist-get swap :view))
        (my/agent-shell-hop--refresh)))))

;;;; Running claude-hop

(defun my/agent-shell-hop--parse (json)
  (ignore-errors
    (json-parse-string json :object-type 'alist :array-type 'list
                       :null-object nil :false-object nil)))

(defun my/agent-shell-hop--run (args callback)
  "Run claude-hop ARGS here, asynchronously; CALLBACK gets stdout and exit status."
  (let ((default-directory (my/agent-shell-hop--local-directory))
        (out (generate-new-buffer " *claude-hop*")))
    (my/agent-shell-hop--log "claude-hop %s" (string-join args " "))
    (condition-case err
        (make-process
         :name "claude-hop" :buffer out :noquery t :connection-type 'pipe
         :stderr (get-buffer-create " *claude-hop stderr*")
         :command (cons my/agent-shell-hop-program args)
         :sentinel (lambda (p _)
                     (when (memq (process-status p) '(exit signal))
                       (let ((text (with-current-buffer out (buffer-string))))
                         (kill-buffer out)
                         (my/agent-shell-hop--log "claude-hop %s: %s" (car args) (string-trim text))
                         (funcall callback text (process-exit-status p))))))
      (error
       (kill-buffer out)
       ;; Still answer asynchronously, like every other outcome.
       (run-at-time 0 nil callback "" (error-message-string err))))))

;;;; Entry points

;;;###autoload
(defun my/agent-shell-hop (sid host)
  "Ask for the agent-shell buffer holding session SID to move to HOST.
HOST is a claude-hop host alias, or \"local\" to bring it home.  Returns
\"queued\" at once.  If the session is idle the move starts right after;
if it is mid-turn the request becomes the buffer's pending intent and the
move starts when the turn ends.  A second request replaces the first; a
request for where the session already is clears it.  Signals an error at
once when there is no such buffer or the session is already moving.
For `emacsclient --eval' (contract section 11); it never blocks."
  (let* ((buf (my/agent-shell-hop--buffer sid))
         (target (unless (member host '(nil "" "local")) host)))
    (with-current-buffer buf
      (when (or my/agent-shell-hop--swap my/agent-shell-hop--queued)
        (error "Session %s is already moving" sid))
      (my/agent-shell-hop--request buf target 'emacsclient)
      "queued")))

(defun my/agent-shell-hop--start-queued (buf target)
  "Start the accepted move of BUF to TARGET.
If the buffer became busy meanwhile, the move becomes its intent again."
  (when (buffer-live-p buf)
    (with-current-buffer buf
      (let ((by (or (nth 1 my/agent-shell-hop--queued) 'queue)))
        (setq my/agent-shell-hop--queued nil)
        (if (my/agent-shell-hop--busy-p)
            (progn (my/agent-shell-hop--set-intent buf target by)
                   (message "claude-hop: %s is mid-turn; it moves when the turn ends"
                            (buffer-name)))
          (condition-case err
              (my/agent-shell-hop--swap buf target)
            (error
             (my/agent-shell-hop--refresh)
             (message "claude-hop: move to %s failed: %s"
                      (my/agent-shell-hop--label target) (error-message-string err)))))))))

;;;###autoload
(defun my/agent-shell-hop-this (&optional host)
  "Hop this agent-shell session to HOST, or bring it home if it is hosted.
Runs `claude-hop hop' going out and `claude-hop back' coming home and
keeps the buffer.  After an incomplete hop, runs `hop' again to finish.
The session must be at rest."
  (interactive
   (list (when current-prefix-arg
           (read-string "Hop to host: " my/agent-shell-hop-default-host))))
  (let ((buf (if (derived-mode-p 'agent-shell-mode) (current-buffer)
               (or (agent-shell--current-shell) (user-error "No agent-shell here")))))
    (with-current-buffer buf
      (when (my/agent-shell-hop--busy-p) (user-error "Session is mid-turn"))
      (when (or my/agent-shell-hop--swap my/agent-shell-hop--queued)
        (user-error "Session is already moving"))
      (let ((away my/agent-shell-hop--host))
        (cond
         ((and away my/agent-shell-hop--incomplete) (my/agent-shell-hop--move buf 'hop away))
         ((and away (not (map-elt agent-shell--state :client)))
          ;; The attach client didn't come up after a move: try again.
          (setq my/agent-shell-hop--state 'connecting)
          (my/agent-shell-hop--bring-up buf (my/agent-shell-hop--save-view buf)))
         (away (my/agent-shell-hop--move buf 'back away))
         ((file-remote-p default-directory)
          (user-error "This buffer runs over TRAMP, not claude-hop"))
         (t (my/agent-shell-hop--move buf 'hop (or host my/agent-shell-hop-default-host))))))))

;;;###autoload
(defun my/agent-shell-hop-cancel (sid)
  "Interrupt the current turn of the buffer holding session SID.  Returns \"ok\"."
  (with-current-buffer (my/agent-shell-hop--buffer sid)
    (unless (map-nested-elt agent-shell--state '(:session :id))
      (error "Session %s is not connected" sid))
    (agent-shell-interrupt t)
    "ok"))

;;;###autoload
(defun my/agent-shell-hop-list ()
  "JSON array of the live agent-shell sessions, for `claude-hop all'.
Each: sid, cwd, host (\"local\" or the alias), busy, status, buffer,
pending (the queued destination, \"local\", or null)."
  (json-serialize
   (vconcat
    (delq nil
          (mapcar
           (lambda (buf)
             (when-let* (((my/agent-shell-hop--shell-p buf))
                         (sid (my/agent-shell-hop--session-id buf)))
               (with-current-buffer buf
                 `((sid . ,sid)
                   (cwd . ,(or my/agent-shell-hop--cwd
                               (file-local-name (expand-file-name default-directory))))
                   (host . ,(or my/agent-shell-hop--host "local"))
                   (busy . ,(if (my/agent-shell-hop--busy-p) t :false))
                   (status . ,(cond (my/agent-shell-hop--swap "moving")
                                    (my/agent-shell-hop--incomplete "incomplete")
                                    (my/agent-shell-hop--state (symbol-name my/agent-shell-hop--state))
                                    ((my/agent-shell-hop--live-p) "attached")
                                    (t "detached")))
                   (buffer . ,(buffer-name))
                   (pending . ,(cond
                                (my/agent-shell-hop--pending
                                 (or (plist-get my/agent-shell-hop--pending :to) "local"))
                                (my/agent-shell-hop--queued
                                 (or (car my/agent-shell-hop--queued) "local"))
                                (t :null)))))))
           (buffer-list))))
   :false-object :false :null-object :null))

;;;###autoload
(defun my/agent-shell-hop-all (&optional home)
  "Send every local agent-shell session to `my/agent-shell-hop-default-host'.
With prefix argument HOME, bring every hosted session home instead.  Idle
sessions start moving now, at most `my/agent-shell-hop-max-moves' at a
time; mid-turn ones get the intent and move when their turn ends."
  (interactive "P")
  (let ((moving 0) (waiting 0))
    (dolist (buf (buffer-list))
      (when (and (my/agent-shell-hop--shell-p buf) (my/agent-shell-hop--session-id buf))
        (with-current-buffer buf
          (when (and (not (or my/agent-shell-hop--swap my/agent-shell-hop--queued))
                     (if home
                         my/agent-shell-hop--host
                       (and (not my/agent-shell-hop--host)
                            (not (file-remote-p default-directory)))))
            (pcase (my/agent-shell-hop--request
                    buf (unless home my/agent-shell-hop-default-host) 'all)
              ('started (setq moving (1+ moving)))
              ('intent (setq waiting (1+ waiting))))))))
    (message "%d moving, %d after %s turn" moving waiting (if (= waiting 1) "its" "their"))))

;;;###autoload
(defun my/agent-shell-hop-note (sid text)
  "Show TEXT as a one-line note above the prompt in SID's buffer.  Returns \"ok\"."
  (my/agent-shell-hop--insert-note (my/agent-shell-hop--buffer sid) text)
  "ok")

(defun my/agent-shell-hop--insert-note (buf text)
  "Insert TEXT as a one-line note above the prompt in BUF."
  (with-current-buffer buf
    (agent-shell--update-fragment
     :state agent-shell--state :namespace-id "claude-hop"
     :block-id (format "note-%s" (float-time)) :body text
     :create-new t :navigation 'never :above-last-prompt t)))

;;;; Hosted sessions, for a session picker

(defun my/agent-shell-hop--parse-status (text)
  "Sessions hosted elsewhere in `claude-hop status --json' output TEXT.
Reads an array of sessions, or an object with a `sessions' array."
  (let* ((obj (or (my/agent-shell-hop--parse (string-trim text))
                  (my/agent-shell-hop--parse (car (last (split-string text "\n" t))))))
         (sessions (if (and (consp (car-safe obj)) (symbolp (caar obj)))
                       (map-elt obj 'sessions)
                     obj)))
    (delq nil
          (mapcar (lambda (s)
                    (let ((host (map-elt s 'host))
                          (since (map-elt s 'turn_since)))
                      (unless (member host (list nil "" "local" my/agent-shell-hop-local-label))
                        (list :sid (map-elt s 'sid) :cwd (map-elt s 'cwd) :host host
                              :state (map-elt s 'state)
                              :turn-since (and (numberp since) (> since 0) since)))))
                  (and (listp sessions) sessions)))))

;;;###autoload
(defun my/agent-shell-hop-hosted-sessions (callback)
  "Call CALLBACK with the sessions hosted on other machines.  Asynchronous.
Runs `claude-hop status --json'.  CALLBACK gets a list of plists
\(:sid :cwd :host :state :turn-since), nil when there are none or the
command failed."
  (my/agent-shell-hop--run
   '("status" "--json")
   (lambda (text status)
     (unless (eql status 0) (message "claude-hop status: exit %s" status))
     (funcall callback (my/agent-shell-hop--parse-status text)))))

;;;###autoload
(defun my/agent-shell-hop-open (sid host cwd)
  "Open a new agent-shell buffer attached to session SID hosted on HOST in CWD.
If a buffer already holds SID, show that one instead.  Returns the buffer."
  (if-let* ((existing (my/agent-shell-hop--find sid)))
      (progn (pop-to-buffer existing) existing)
    ;; `agent-shell-start' creates the buffer and starts its client at
    ;; once, so the attach command (with the name the buffer is about to
    ;; get) and a local directory are bound around it.
    (let* ((cwd (file-name-as-directory (file-local-name cwd)))
           (default-directory (if (file-directory-p cwd) cwd (my/agent-shell-hop--local-directory)))
           (config (agent-shell-anthropic-make-claude-code-config))
           (name (generate-new-buffer-name
                  (agent-shell--format-buffer-name (map-elt config :buffer-name)
                                                   (agent-shell--project-name))))
           (agent-shell-anthropic-claude-acp-command
            (list my/agent-shell-hop-program "attach" host sid "--kind" "emacs" "--name" name))
           (agent-shell-mcp-servers nil)
           (agent-shell-session-strategy 'new)
           (agent-shell-session-restore-verbosity 'full)
           (buf (agent-shell-start :config config :session-id sid)))
      (with-current-buffer buf
        (setq my/agent-shell-hop--sid sid my/agent-shell-hop--cwd cwd)
        (my/agent-shell-hop--configure host)
        ;; session/load, so the history is drawn into this new buffer.
        (setq-local agent-shell-session-restore-verbosity 'full)
        (setq my/agent-shell-hop--state 'connecting)
        (my/agent-shell-hop--register buf)
        (my/agent-shell-hop--refresh))
      buf)))

;;;; Which Emacs a session belongs to

(defun my/agent-shell-hop--export-server (&rest _)
  "Export this Emacs's server socket as EMACS_SOCKET_NAME.
`claude-hop self' runs inside a session's own tool calls and reaches Emacs
with plain `emacsclient'.  Every agent this Emacs starts inherits
`process-environment', so pointing EMACS_SOCKET_NAME at this server makes
`self' land in the Emacs that owns the session, not whichever server is
the default (a second daemon, `emacs --daemon=NAME', would otherwise send
its sessions' hop requests to the main Emacs)."
  (when (and (boundp 'server-process) (processp server-process)
             (process-live-p server-process)
             (boundp 'server-name) (stringp server-name)
             (not (and (boundp 'server-use-tcp) server-use-tcp)))
    (setenv "EMACS_SOCKET_NAME"
            (expand-file-name server-name
                              (or (and (boundp 'server-socket-dir) server-socket-dir)
                                  temporary-file-directory)))))

;;;; Install

(advice-add 'agent-shell--make-header-model :around #'my/agent-shell-hop--header-model)
(advice-add 'agent-shell--update-fragment :around #'my/agent-shell-hop--quiet-fragment)
(advice-add 'agent-shell--initiate-session-resume-by-id :around #'my/agent-shell-hop--resume-by-id)
(advice-add 'agent-shell--on-notification :around #'my/agent-shell-hop--on-notification)
(advice-add 'agent-shell--send-command :around #'my/agent-shell-hop--send-command)
(advice-add 'agent-shell--send-request :around #'my/agent-shell-hop--send-request)
(advice-add 'acp--start-client :around #'my/agent-shell-hop--start-client)
(advice-add 'my/claude-mode-line :filter-return #'my/agent-shell-hop--mode-line)

(my/agent-shell-hop--export-server)
(advice-add 'server-start :after #'my/agent-shell-hop--export-server)

(provide 'agent-shell-hop)

;;; agent-shell-hop.el ends here
