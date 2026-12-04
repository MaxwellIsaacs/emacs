;;; mervyn.el --- Live chat buffer for Mervyn on the thinkpad -*- lexical-binding: t; -*-

;; *mervyn* reads like an agent-shell session: name bars, variable-pitch
;; prose, markdown rendered by agent-shell's own renderer, and a prompt at the
;; bottom.  A small job board sits on top.  It polls the thinkpad over one
;; multiplexed ssh connection while it is on screen, and only redraws when
;; something changed.  Everything goes through the `mervyn' CLI there.
;;
;;   mervyn-open   toggle the buffer
;;   mervyn-menu   the tools (transient)
;;
;; Typing at the prompt and RET uses `mervyn say': your message shows at once,
;; the reply streams in when the brain is done, and nothing goes to the phone.
;; "Ask, reply to phone" uses `mervyn inject', the path a Telegram message takes.
;;
;; Contexts are Vertushka's, and the active one is server state shared with
;; the phone (GET /api/contexts/current on `mervyn-app-url').  Picking one
;; here asks Vertushka to switch Mervyn to that context's own conversation
;; (POST /api/contexts/select); switching back resumes it, so nothing is lost.
;; With a brain that has no threads yet, the context's block is put in front
;; of each message instead.
;;
;; Opening things: a message sent from here ends with a one-line note saying
;; Max is in Emacs, and only the reply to such a message is scanned for
;; "EMACS-OPEN: <target>" lines.  Phone and Vertushka turns never carry the
;; note, so Mervyn can only open things while you are talking to him here.

(require 'cl-lib)
(require 'subr-x)
(require 'json)
(require 'transient)
(require 'agent-shell nil t)            ; faces and markdown renderer, if present

(defgroup mervyn nil "Mervyn chat buffer." :group 'tools)

(defcustom mervyn-host "user@homelab"   ; real value in private.el
  "ssh target that has the `mervyn' CLI." :type 'string)
(defcustom mervyn-ssh-options
  '("-o" "BatchMode=yes" "-o" "ConnectTimeout=8"
    ;; One shared connection, so polling every few seconds costs no handshakes.
    "-o" "ControlMaster=auto" "-o" "ControlPath=%d/.ssh/cm-mervyn-%C" "-o" "ControlPersist=10m")
  "Options passed to ssh before the host." :type '(repeat string))
(defcustom mervyn-app-url "https://homelab.example.ts.net:8443"   ; real value in private.el
  "Vertushka, the phone app for the same agent." :type 'string)
(defcustom mervyn-refresh-seconds 5
  "Seconds between polls while the buffer is visible." :type 'integer)
(defcustom mervyn-history-lines 400
  "Lines of history.log fetched on each refresh." :type 'integer)
(defcustom mervyn-turns 20
  "Messages shown in the conversation." :type 'integer)
(defcustom mervyn-jobs-shown 4
  "Finished jobs shown under the running ones." :type 'integer)

(defface mervyn-me-label '((t :inherit agent-shell-chat-me-label))
  "Name bar of your turns.")
(defface mervyn-agent-label '((t :inherit agent-shell-chat-agent-label))
  "Name bar of Mervyn's turns.")
(defface mervyn-bar '((t :inherit agent-shell-chat-bar))
  "Rest of a name bar.")
(defface mervyn-bar-topic '((t :inherit (shadow agent-shell-chat-bar)))
  "The PERTAINING TO topic on Mervyn's bar.")
(defface mervyn-headline '((t :weight bold))
  "Mervyn's HEADLINE line.")
(defface mervyn-meta '((t :inherit agent-shell-section-heading))
  "Job board, job events and other metadata.")
(defface mervyn-prompt '((t :inherit agent-shell-prompt))
  "The input prompt.")

(defconst mervyn-buffer "*mervyn*")
(defconst mervyn--sep "@@MERVYN@@")
(defconst mervyn--job-re "\\bj[0-9]\\{6\\}-[0-9a-f]\\{4\\}\\b")
(defconst mervyn--prompt "Mervyn> ")
(defconst mervyn--emacs-note
  (concat "[EMACS SESSION: Max is talking to you from his Emacs on the desktop. "
          "To open something there, end your reply with one line per item: "
          "EMACS-OPEN: <url>, EMACS-OPEN: </thinkpad/path> (opened over ssh), "
          "or EMACS-OPEN: desktop:</path>; a path may end in :LINE. "
          "Only when he asks or it clearly helps.]")
  "Goes after each message sent from the buffer.  No closing bracket inside.")
(defconst mervyn--emacs-note-re "[ \t\n]*\\[EMACS SESSION:[^]]*\\][ \t\n]*\\'")
(defconst mervyn--open-re "^[ \t]*EMACS-OPEN:[ \t]*\\(.+?\\)[ \t]*$")

(defvar mervyn--timer nil)
(defvar mervyn--proc nil)
(defvar mervyn--health nil "First line of `mervyn health', or nil before the first fetch.")
(defvar mervyn--updated nil)
(defvar mervyn--plan nil
  "Harness run on the thinkpad from `plan-status': (NAME DONE TOTAL ACTIVE STATE NEXT), or nil.")
(defvar mervyn--raw nil "Last (JOBS HISTORY) fetched, to skip redraws that change nothing.")
(defvar mervyn--pending nil "Messages sent from here whose reply has not come back, oldest first.")
(defvar mervyn--context nil "(ID . NAME) of the active context as the server last said, or nil.")
(defvar mervyn--threads nil "Non-nil when the brain keeps a conversation per context.")
(defvar mervyn--spin-timer nil)
(defvar mervyn--spin-frame 0)
(defvar-local mervyn--input nil "Marker where the text you are typing starts.")
(defvar-local mervyn--spin-ov nil)

;;; ssh

(defun mervyn--ssh (name remote-cmd callback)
  "Run REMOTE-CMD on `mervyn-host'; call CALLBACK with exit code and output."
  (let ((buf (generate-new-buffer (format " *mervyn-%s*" name))))
    (make-process
     :name (format "mervyn-%s" name) :buffer buf :noquery t :connection-type 'pipe
     :command (append '("ssh") mervyn-ssh-options (list mervyn-host remote-cmd))
     :sentinel (lambda (p _event)
                 (when (memq (process-status p) '(exit signal))
                   (let ((out (if (buffer-live-p buf)
                                  (with-current-buffer buf (buffer-string)) ""))
                         (code (process-exit-status p)))
                     (when (buffer-live-p buf) (kill-buffer buf))
                     (funcall callback code out)))))))

(defun mervyn--cmd (&rest args)
  "A remote `mervyn' command line from ARGS, each shell-quoted."
  (mapconcat #'shell-quote-argument (cons "mervyn" args) " "))

;;; parsing

(defconst mervyn--context-re
  (concat
   ;; Multi-line block Vertushka puts ahead of a message ...
   "\\[\\(?:VERTUSHKA\\|WIMSEY\\) \\(?:CONTEXT\\|MEMORY\\):[^]\n]*\n\\(?:.\\|\n\\)*?"
   "\\[END \\(?:VERTUSHKA\\|WIMSEY\\) \\(?:CONTEXT\\|MEMORY\\)\\][ \t\n]*"
   ;; ... or its one-line form.
   "\\|\\`\\[\\(?:VERTUSHKA\\|WIMSEY\\) CONTEXT:[^]\n]*\\][ \t\n]*"))

(defun mervyn--turns (history)
  "Parse HISTORY (tail of history.log) into a list of (WHO . TEXT), oldest first.
WHO is \"Max\", \"Mervyn\", \"Briefing\", \"System\" or \"Event\"."
  (let (turns who lines)
    (cl-flet ((flush ()
                (when who
                  (push (cons who (string-trim (string-join (nreverse lines) "\n"))) turns))
                (setq lines nil)))
      (dolist (l (split-string history "\n"))
        (cond ((string-match "\\`\\[\\(IN\\|OUT\\)\\] ?" l)
               (flush)
               (setq who (match-string 1 l))
               (push (substring l (match-end 0)) lines))
              ((string= l "--- TURN ---"))
              (who (push l lines))))
      (flush))
    (let (out)
      (dolist (turn (nreverse turns))
        (let ((text (cdr turn)))
          (if (string= (car turn) "OUT")
              ;; Replies to job events are "(silent)": nothing to show.
              (unless (string= text "(silent)")
                (push (cons "Mervyn" (replace-regexp-in-string mervyn--open-re "↗ opened \\1" text))
                      out))
            (when (string-prefix-p "OPERATOR: " text) (setq text (substring text 10)))
            (setq text (string-trim (replace-regexp-in-string
                                     mervyn--emacs-note-re ""
                                     (replace-regexp-in-string mervyn--context-re "" text))))
            (let ((turn (cond ((string-match "\\`\\[JOB EVENT[^]]*\\] *\\(.*?\\)\\(?: Result file:.*\\)?\\'" text)
                               (cons "Event" (match-string 1 text)))
                              ((string-prefix-p "SYSTEM: " text) (cons "System" (substring text 8)))
                              ((string-prefix-p "[BRIEFING" text) (cons "Briefing" text))
                              (t (cons "Max" text)))))
              ;; jobd repeats events; one line is enough.
              (unless (or (string-empty-p (cdr turn)) (equal turn (car out)))
                (push turn out))))))
      (nreverse out))))

(defun mervyn--split-reply (text)
  "Split Mervyn's TEXT into (TOPIC HEADLINE BODY); TOPIC and HEADLINE may be nil."
  (if (string-match "\\`PERTAINING TO: *\\(.*\\)\nHEADLINE: *\\(.*\\)\n\\(?:[ \t]*\n\\)*\\(?:BODY: *\n?\\)?" text)
      (list (match-string 1 text) (match-string 2 text) (substring text (match-end 0)))
    (list nil nil text)))

;;; rendering

(defun mervyn--ro (s)
  "S, read-only, with the prompt input still editable after it."
  (propertize s 'read-only t 'rear-nonsticky t))

(defun mervyn--bar (name face &optional topic)
  "A one-line name bar like agent-shell's chat labels."
  (concat (propertize (concat " " name " ") 'face face)
          (if topic (propertize (concat "  " topic) 'face 'mervyn-bar-topic) "")
          (propertize " " 'face 'mervyn-bar 'display '(space :align-to (- right 1)))
          "\n"))

(defun mervyn--markdown (text)
  (if (fboundp 'agent-shell-markdown-convert)
      (condition-case nil (agent-shell-markdown-convert text) (error text))
    text))

(defun mervyn--insert-turn (who text)
  (pcase who
    ("Event" (insert (mervyn--ro (propertize (concat "⚙ " text "\n\n") 'face 'mervyn-meta))))
    ("Mervyn"
     (pcase-let ((`(,topic ,headline ,body) (mervyn--split-reply text)))
       (insert (mervyn--ro (mervyn--bar "Mervyn" 'mervyn-agent-label topic)))
       (when headline (insert (mervyn--ro (propertize (concat headline "\n") 'face 'mervyn-headline))))
       (insert (mervyn--ro (concat (mervyn--markdown (string-trim body)) "\n\n")))))
    (_ (insert (mervyn--ro (mervyn--bar who 'mervyn-me-label))
               (mervyn--ro (concat (mervyn--markdown text) "\n\n"))))))

(defun mervyn--job-glyph (status)
  (pcase status
    ("running" (propertize "◐" 'face 'warning))
    ("queued"  "○")
    ("done"    (propertize "✓" 'face 'success))
    ("failed"  (propertize "✗" 'face 'error))
    (_ "·")))

(defun mervyn--insert-jobs (jobs)
  (let* ((rows (mapcar (lambda (l) (split-string l "[ \t]+" t))
                       (seq-filter (lambda (l) (string-match-p mervyn--job-re l))
                                   (split-string jobs "\n" t))))
         (live (seq-filter (lambda (f) (member (nth 1 f) '("running" "queued"))) rows))
         (rest (last (seq-difference rows live) mervyn-jobs-shown)))
    (when rows
      (insert (mervyn--ro (propertize "Jobs\n" 'face 'mervyn-meta)))
      (dolist (f (append rest live))
        (insert (mervyn--ro
                 (concat (mervyn--job-glyph (nth 1 f)) " "
                         (propertize (format "%s  %4s %7s  %s\n" (nth 0 f) (nth 4 f) (nth 5 f)
                                             (string-join (seq-drop f 6) " "))
                                     'face 'mervyn-meta)))))
      (insert (mervyn--ro "\n")))))

(defun mervyn--shown-p (msg turns)
  "Non-nil when MSG, sent from here, is already among the last TURNS."
  (seq-some (lambda (turn) (and (equal (car turn) "Max")
                                (string-suffix-p (string-trim msg) (cdr turn))))
            (last turns 4)))

(defun mervyn--input-start ()
  (if (and mervyn--input (marker-position mervyn--input)) (marker-position mervyn--input) (point-max)))

(defun mervyn--redraw ()
  "Redraw everything above the prompt, keeping what you are typing and where you are."
  (when-let* ((buf (get-buffer mervyn-buffer)))
    (with-current-buffer buf
      (let* ((inhibit-read-only t)
             (input (mervyn--input-start))
             ;; Per window: point as an offset into the input, or absolute above it.
             (save (lambda (pt) (if (>= pt input) (cons 'input (- pt input)) (cons 'abs pt))))
             (wins (mapcar (lambda (w) (list w (funcall save (window-point w)) (window-start w)))
                           (get-buffer-window-list buf nil t)))
             (here (funcall save (point)))
             (turns (and mervyn--raw (mervyn--turns (cadr mervyn--raw)))))
        (when mervyn--spin-ov (delete-overlay mervyn--spin-ov) (setq mervyn--spin-ov nil))
        (delete-region (point-min) input)
        (goto-char (point-min))
        (if (null mervyn--raw)
            (insert (mervyn--ro (propertize "Connecting to the thinkpad…\n\n" 'face 'mervyn-meta)))
          (mervyn--insert-jobs (car mervyn--raw))
          (dolist (turn (last turns mervyn-turns))
            (mervyn--insert-turn (car turn) (cdr turn))))
        (dolist (msg mervyn--pending)
          (unless (mervyn--shown-p msg turns) (mervyn--insert-turn "Max" msg)))
        (when mervyn--pending
          (insert (mervyn--ro (mervyn--bar "Mervyn" 'mervyn-agent-label)))
          (let ((start (point)))
            (insert (mervyn--ro (propertize " working…\n\n" 'face 'mervyn-meta)))
            (setq mervyn--spin-ov (make-overlay start (1+ start)))
            (overlay-put mervyn--spin-ov 'before-string (mervyn--spin-string))))
        (insert (propertize mervyn--prompt 'face 'mervyn-prompt 'read-only t 'rear-nonsticky t
                            'front-sticky '(read-only) 'field 'prompt))
        (setq mervyn--input (copy-marker (point)))
        (let ((restore (lambda (s) (if (eq (car s) 'input)
                                       (min (+ mervyn--input (cdr s)) (point-max))
                                     (min (cdr s) mervyn--input)))))
          (goto-char (funcall restore here))
          (pcase-dolist (`(,w ,s ,wstart) wins)
            (set-window-point w (funcall restore s))
            (if (eq (car s) 'input)
                ;; Following the conversation: keep the prompt on the bottom line.
                (with-selected-window w (recenter -1))
              (set-window-start w (min wstart mervyn--input) t))))
        (force-mode-line-update t)))))

;;; busy spinner

(defun mervyn--spin-string ()
  (let ((frames (or (bound-and-true-p agent-shell-busy-indicator-frames) '("◐" "◓" "◑" "◒"))))
    (propertize (nth (mod mervyn--spin-frame (length frames)) frames) 'face 'warning)))

(defun mervyn--spin ()
  (if (not mervyn--pending)
      (progn (cancel-timer mervyn--spin-timer) (setq mervyn--spin-timer nil))
    (setq mervyn--spin-frame (1+ mervyn--spin-frame))
    (when-let* ((buf (get-buffer mervyn-buffer)))
      (with-current-buffer buf
        (when (overlayp mervyn--spin-ov)
          (overlay-put mervyn--spin-ov 'before-string (mervyn--spin-string)))))
    (force-mode-line-update t)))

;;; header

(defun mervyn--plan-segment ()
  "Pinned Gosplan/nightrunner progress: current run, tasks left, what is on deck."
  (pcase mervyn--plan
    (`(,name ,done ,total ,active ,state ,next)
     (let ((next-s (if (equal next "-") "" (concat " · next " (propertize next 'face 'bold)))))
       (if (equal state "idle")
           (concat (propertize " ◇ plan idle" 'face 'shadow) next-s " │")
         (let* ((d (string-to-number done)) (n (string-to-number total))
                (left (if (and (> n 0) (string-match-p "\\`[0-9]+\\'" done)) (format " · %d left" (- n d)) "")))
           (concat
            (propertize (if (string-prefix-p "parked" state) " ⏸ " " ▶ ")
                        'face (if (string-prefix-p "parked" state) 'warning 'success))
            (propertize name 'face 'bold)
            (format " %s/%s" done total) left
            (if (equal active "-") "" (concat " · " (propertize (string-replace "," " " active) 'face 'shadow)))
            (if (string-prefix-p "parked" state) (propertize " · parked" 'face 'warning) "")
            next-s " │")))))
    (_ "")))

(defun mervyn--header ()
  (concat
   (mervyn--plan-segment)
   " Mervyn "
   (cond ((null mervyn--health) "…")
         ((string-prefix-p "OK" mervyn--health) (propertize "OK" 'face 'success))
         (t (propertize mervyn--health 'face 'error)))
   " · " (propertize (if mervyn--context (cdr mervyn--context) "main conversation") 'face 'bold)
   (if mervyn--updated (format-time-string " · %H:%M:%S" mervyn--updated) "")
   (if mervyn--pending (concat " · " (mervyn--spin-string) (propertize " working" 'face 'warning)) "")
   (propertize "    RET send · c context · ? tools · q close" 'face 'shadow)))

;;; refresh

(defun mervyn-refresh ()
  "Fetch health, jobs and history; redraw if anything changed."
  (interactive)
  (mervyn--fetch-current)
  (unless (process-live-p mervyn--proc)
    (setq mervyn--proc
          (mervyn--ssh
           "refresh"
           ;; plan-status (thinkpad ~/.local/bin) is a local read of harness state: no model calls.
           (format "~/.local/bin/plan-status 2>/dev/null; echo %s; mervyn health 2>&1; echo %s; mervyn job ls 2>&1; echo %s; mervyn history %d 2>&1"
                   mervyn--sep mervyn--sep mervyn--sep mervyn-history-lines)
           (lambda (_code out)
             (let ((parts (split-string out (concat mervyn--sep "\n"))))
               (setq mervyn--updated (current-time))
               (if (/= (length parts) 4)
                   (setq mervyn--health (concat "unreachable: "
                                                (car (split-string (string-trim out) "\n")))
                         mervyn--plan nil)
                 (let ((plan (split-string (string-trim (car parts)) "\t")))
                   (setq mervyn--plan (and (= (length plan) 6) plan)))
                 (setq mervyn--health (car (split-string (string-trim (cadr parts)) "\n")))
                 (unless (equal (cddr parts) mervyn--raw)
                   (setq mervyn--raw (cddr parts))
                   (mervyn--redraw)))
               (force-mode-line-update t)))))))

(defun mervyn--tick ()
  (cond ((not (get-buffer mervyn-buffer))
         (when mervyn--timer (cancel-timer mervyn--timer) (setq mervyn--timer nil)))
        ((get-buffer-window mervyn-buffer t) (mervyn-refresh))))

;;; mode

(defvar mervyn-mode-map
  (let ((m (make-sparse-keymap)))
    (define-key m (kbd "RET") #'mervyn-ret)
    (define-key m (kbd "C-c C-c") #'mervyn-send-input)
    m))

(define-derived-mode mervyn-mode text-mode "Mervyn"
  "Chat with Mervyn.  Type at the prompt; RET sends."
  (setq truncate-lines nil
        header-line-format '(:eval (mervyn--header)))
  (buffer-disable-undo)
  (visual-line-mode 1)
  ;; Faces come from text properties; font-lock would strip them.
  (setq-local font-lock-defaults '(nil t))
  (add-hook 'after-change-major-mode-hook (lambda () (font-lock-mode -1)) nil t))

(defun mervyn--buffer ()
  (let ((buf (get-buffer-create mervyn-buffer)))
    (with-current-buffer buf
      (unless (derived-mode-p 'mervyn-mode)
        (mervyn-mode)
        (mervyn--redraw)))
    (unless mervyn--timer
      (setq mervyn--timer
            (run-with-timer mervyn-refresh-seconds mervyn-refresh-seconds #'mervyn--tick)))
    buf))

;;;###autoload
(defun mervyn-open ()
  "Toggle the Mervyn buffer."
  (interactive)
  (let ((win (get-buffer-window mervyn-buffer)))
    (cond ((and win (eq win (selected-window))) (quit-window nil win))
          (win (select-window win))
          (t (pop-to-buffer (mervyn--buffer))
             (goto-char (point-max))
             (recenter -1)
             (mervyn-refresh)))))

(defun mervyn-compose ()
  "Go to the prompt to type a message."
  (interactive)
  (goto-char (point-max))
  (when (fboundp 'evil-insert-state) (evil-insert-state)))

(defun mervyn-send-input ()
  "Send what is typed at the prompt."
  (interactive)
  (let ((text (string-trim (buffer-substring-no-properties (mervyn--input-start) (point-max)))))
    (when (string-empty-p text) (user-error "Type a message after the prompt"))
    (let ((inhibit-read-only t)) (delete-region (mervyn--input-start) (point-max)))
    (mervyn-ask text)))

;;; contexts

(defun mervyn--parse-json (string)
  (ignore-errors (json-parse-string string :object-type 'alist :array-type 'list)))

(defun mervyn--api (path &optional post)
  "GET PATH from Vertushka, or POST the alist POST as JSON.  Returns an alist, or nil."
  (with-temp-buffer
    (let ((code (apply #'call-process "curl" nil t nil "-s" "-m" "15"
                       (append (when post
                                 (list "-X" "POST" "-H" "Content-Type: application/json"
                                       "-d" (json-encode post)))
                               (list (concat mervyn-app-url path))))))
      (when (eq code 0) (mervyn--parse-json (buffer-string))))))

(defun mervyn--set-current (cur)
  "Record CUR, the alist Vertushka returns for the active context."
  (when (assq 'id cur)
    (let ((id (alist-get 'id cur)))
      (setq mervyn--context (and (integerp id) (> id 0) (cons id (alist-get 'name cur)))
            mervyn--threads (eq (alist-get 'threads cur) t)))
    (force-mode-line-update t)))

(defun mervyn--fetch-current ()
  "Ask Vertushka, without blocking, which context is active."
  (let ((buf (generate-new-buffer " *mervyn-current*")))
    (make-process
     :name "mervyn-current" :buffer buf :noquery t :connection-type 'pipe
     :command (list "curl" "-s" "-m" "10" (concat mervyn-app-url "/api/contexts/current"))
     :sentinel (lambda (p _event)
                 (when (memq (process-status p) '(exit signal))
                   (when (buffer-live-p buf)
                     (when (eq (process-exit-status p) 0)
                       (mervyn--set-current
                        (mervyn--parse-json (with-current-buffer buf (buffer-string)))))
                     (kill-buffer buf)))))))

(defun mervyn--context-block ()
  "The block to put ahead of a message, or nil.
Only a brain without threads needs it; a thread already knows its context."
  (when (and mervyn--context (not mervyn--threads))
    (or (alist-get 'text (mervyn--api (format "/api/contexts/%d/preview" (car mervyn--context))))
        (progn (message "Could not build the %s context block; sending without it"
                        (cdr mervyn--context))
               nil))))

;;;###autoload
(defun mervyn-set-context ()
  "Pick the context Mervyn works in.  It is the same one the phone shows.
Each context is its own conversation: switching leaves the old one intact and
picks the new one up where it stopped."
  (interactive)
  (let* ((data (or (mervyn--api "/api/contexts") (user-error "Vertushka did not answer")))
         (current (alist-get 'current data))
         (none "Mervyn (main conversation)")
         (cands (append
                 (list (cons none nil))
                 (mapcar (lambda (c)
                           (cons (format "%s  (%s notes)%s" (alist-get 'name c) (alist-get 'notes c)
                                         (if (eql (alist-get 'id c) current) "  (current)" ""))
                                 c))
                         (alist-get 'contexts data))
                 (mapcar (lambda (s)
                           (cons (format "%s  (%s notes, not a context yet)"
                                         (alist-get 'name s) (alist-get 'notes s))
                                 (cons '(new . t) s)))
                         (alist-get 'suggestions data))))
         (choice (completing-read "Context: " cands nil t))
         (c (cdr (assoc choice cands))))
    (when (alist-get 'new c)
      (setq c (mervyn--api "/api/contexts"
                           `((name . ,(alist-get 'name c))
                             (dir . ,(or (alist-get 'dir c) ""))
                             (mem_project . ,(or (alist-get 'mem_project c) "")))))
      (unless (alist-get 'id c) (user-error "Could not add that context")))
    (let* ((id (or (alist-get 'id c) 0))
           (cur (mervyn--api "/api/contexts/select" `((id . ,id)))))
      (unless (eql (alist-get 'id cur) id)
        (user-error "Vertushka did not switch: %S" cur))
      (mervyn--set-current cur)
      (setq mervyn--raw nil)              ; another conversation: redraw on the next fetch
      (mervyn-refresh)
      (message "%s%s"
               (if mervyn--context (format "Context: %s." (cdr mervyn--context))
                 "Main conversation.")
               (if mervyn--threads " The other conversations are kept."
                 " The brain has no threads yet, so this still shares one session.")))))

;;; tools

(defun mervyn--turn (verb text done &optional suffix)
  "Run `mervyn VERB -- TEXT' and call DONE with its output when it succeeds.
A message to the brain (say, inject) carries the context block when one is due,
and shows in the buffer straight away with a working row under it.
SUFFIX, when given, goes after TEXT on the wire but is not shown."
  (when (string-blank-p text) (user-error "Nothing to send"))
  (let* ((chat (member verb '("say" "inject")))
         (block (and chat (mervyn--context-block)))
         (msg (string-trim text)))
    (when chat
      (setq mervyn--pending (append mervyn--pending (list msg)))
      (unless mervyn--spin-timer
        (setq mervyn--spin-timer (run-with-timer 0.2 0.2 #'mervyn--spin)))
      (mervyn--redraw))
    (mervyn--ssh verb (mervyn--cmd verb "--" (concat block text (and suffix (concat "\n\n" suffix))))
                 (lambda (code out)
                   (when chat
                     (setq mervyn--pending (delete msg mervyn--pending))
                     (setq mervyn--raw nil))  ; force the redraw that drops the working row
                   (if (/= code 0)
                       (message "mervyn %s failed: %s" verb (string-trim out))
                     (funcall done (string-trim out)))
                   (mervyn-refresh)))))

;;;###autoload
(defun mervyn-ask (text)
  "Ask Mervyn TEXT.  The reply lands in the buffer; the phone stays quiet."
  (interactive (list (read-string "Mervyn: ")))
  (mervyn--turn "say" text
                (lambda (out)
                  (mervyn--open-from-reply out)
                  (unless (get-buffer-window mervyn-buffer t)
                    (message "Mervyn: %s" (truncate-string-to-width out 300 nil nil "…"))))
                mervyn--emacs-note))

;;; opening things he names

(defun mervyn--open-window ()
  "A window to open things in that is not the Mervyn buffer's."
  (or (seq-find (lambda (w) (not (equal (buffer-name (window-buffer w)) mervyn-buffer)))
                (window-list nil 'no-mini))
      (split-window (frame-root-window) nil 'left)))

(defun mervyn--open (target)
  "Open TARGET: a URL in eww, desktop:PATH here, else a thinkpad path over TRAMP.
A path may end in :LINE."
  (let ((path target) line)
    (when (string-match "\\`\\(.*?\\):\\([0-9]+\\)\\'" path)
      (setq line (string-to-number (match-string 2 path)) path (match-string 1 path)))
    (with-selected-window (mervyn--open-window)
      (cond ((string-match-p "\\`https?://" target) (eww target))
            ((string-prefix-p "desktop:" path) (find-file (expand-file-name (substring path 8))))
            (t (find-file (concat "/ssh:" mervyn-host ":" path))))
      (when line (goto-char (point-min)) (forward-line (1- line))))
    (message "Mervyn opened %s" target)))

(defun mervyn--open-from-reply (reply)
  "Open every EMACS-OPEN target in REPLY."
  (let ((start 0))
    (while (string-match mervyn--open-re reply start)
      (setq start (match-end 0))
      (let ((target (match-string 1 reply)))
        (condition-case err (mervyn--open target)
          (error (message "Mervyn could not open %s: %s" target (error-message-string err))))))))

(defun mervyn-ask-phone (text)
  "Send TEXT as if from the phone.  The reply goes to Telegram and to history."
  (interactive (list (read-string "Mervyn (reply to phone): ")))
  (mervyn--turn "inject" text (lambda (_) (message "Sent. The reply also goes to the phone."))))

;;;###autoload
(defun mervyn-ask-region (beg end question)
  "Ask Mervyn QUESTION about the text between BEG and END."
  (interactive (if (use-region-p)
                   (list (region-beginning) (region-end) (read-string "Mervyn, about this region: "))
                 (user-error "Select some text first")))
  (mervyn-ask (format "%s\n\nFrom %s on the desktop:\n%s" question
                      (or (buffer-file-name) (buffer-name))
                      (buffer-substring-no-properties beg end))))

(defun mervyn-brief (text)
  "Hand Mervyn context so the next chat starts warm."
  (interactive (list (read-string "Brief Mervyn: ")))
  (mervyn--turn "brief" text (lambda (_) (message "Briefed."))))

(defun mervyn-spec (idea)
  "Have Mervyn draft a spec from IDEA.  The approve buttons land on the phone."
  (interactive (list (read-string "Spec this: ")))
  (mervyn--turn "spec" idea (lambda (out) (message "%s" out))))

(defun mervyn-job-new (brief kind title)
  "Queue a background job."
  (interactive (list (read-string "Job brief: ")
                     (completing-read "Kind: " '("task" "answer" "research") nil t nil nil "task")
                     (read-string "Title (optional): ")))
  (when (string-blank-p brief) (user-error "Empty brief"))
  (mervyn--ssh "job-new"
               (apply #'mervyn--cmd "job" "new" "--kind" kind
                      (append (unless (string-blank-p title) (list "-t" title))
                              (list "--" brief)))
               (lambda (_code out)
                 (message "%s" (string-trim out))
                 (mervyn-refresh))))

(defun mervyn--show (title remote-cmd)
  "Show the output of REMOTE-CMD in a side buffer named after TITLE."
  (message "Fetching %s…" title)
  (mervyn--ssh "show" remote-cmd
               (lambda (_code out)
                 (with-current-buffer (get-buffer-create "*mervyn-out*")
                   (let ((inhibit-read-only t))
                     (erase-buffer)
                     (insert out)
                     (goto-char (point-min)))
                   (special-mode)
                   (goto-address-mode 1)
                   (setq header-line-format (concat " " title))
                   (pop-to-buffer (current-buffer))))))

(defun mervyn--job-at-point ()
  (save-excursion
    (beginning-of-line)
    (when (re-search-forward mervyn--job-re (line-end-position) t)
      (match-string-no-properties 0))))

(defun mervyn-job-show (id)
  "Show everything about job ID (the one on this line, or ask)."
  (interactive (list (or (and (< (point) (mervyn--input-start)) (mervyn--job-at-point))
                         (read-string "Job id: "))))
  (mervyn--show (concat "job " id) (mervyn--cmd "job" "show" id)))

(defun mervyn-status ()
  "Show the full `mervyn status'."
  (interactive)
  (mervyn--show "status" "mervyn status 2>&1"))

(defun mervyn-open-app ()
  "Open Vertushka in the browser."
  (interactive)
  (browse-url mervyn-app-url))

(defun mervyn-ret ()
  "At the prompt, send.  On a job, show it.  On a URL, open it."
  (interactive)
  (cond ((>= (point) (mervyn--input-start)) (mervyn-send-input))
        ((mervyn--job-at-point) (call-interactively #'mervyn-job-show))
        ((thing-at-point 'url) (browse-url (thing-at-point 'url)))
        (t (mervyn-compose))))

;;;###autoload (autoload 'mervyn-menu "mervyn" nil t)
(transient-define-prefix mervyn-menu ()
  "Mervyn tools."
  [["Talk"
    ("a" "Ask (reply here)" mervyn-ask)
    ("p" "Ask, reply to phone" mervyn-ask-phone)
    ("r" "Ask about region" mervyn-ask-region)
    ("b" "Brief him" mervyn-brief)
    ("c" "Change context" mervyn-set-context)]
   ["Work"
    ("j" "New job" mervyn-job-new)
    ("J" "Show job" mervyn-job-show)
    ("s" "Spec this" mervyn-spec)]
   ["Look"
    ("v" "Open the buffer" mervyn-open)
    ("g" "Refresh" mervyn-refresh)
    ("S" "Full status" mervyn-status)
    ("o" "Vertushka in browser" mervyn-open-app)]])

(provide 'mervyn)
;;; mervyn.el ends here
