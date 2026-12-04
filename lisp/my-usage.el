;;; my-usage.el --- a log of what I actually do in Emacs -*- lexical-binding: t; -*-
;; Generated from config.org.  Do not edit.

(require 'cl-lib)
(require 'subr-x)
(require 'sqlite)                       ; for `with-sqlite-transaction'

(defvar my-usage-db-file (expand-file-name "var/usage.sqlite" user-emacs-directory)
  "SQLite database the log is kept in.")

(defvar my-usage-flush-interval 60
  "Seconds between writes of the in-memory counts to the database.")

(defvar my-usage-idle-cap 60
  "A gap between commands longer than this many seconds is not time spent.")

(defvar my-usage-streak-min 6
  "A run of one motion command counts as a streak from this many repeats.")

(defvar my-usage-ignored-regexp
  (rx bos (or "self-insert" "mwheel" "mouse-" "pixel-scroll" "vterm--self" "ignore"
              "corfu-" "vertico-next" "vertico-previous" "evil-mouse" "handle-"
              "exit-minibuffer" "vertico-exit" "minibuffer-keyboard-quit" "keyboard-quit"
              "abort-recursive-edit" "evil-normal-state" "evil-force-normal-state"
              "evil-insert" "evil-append" "term-send" "undefined"))
  "Commands that are typing, scrolling or plumbing, not decisions.")

(defvar my-usage-motion-regexp
  (rx bos (or "evil-next-line" "evil-previous-line" "evil-next-visual-line"
              "evil-previous-visual-line" "evil-forward-char" "evil-backward-char"
              "next-line" "previous-line" "forward-char" "backward-char" "left-char" "right-char"
              "evil-forward-word-begin" "evil-backward-word-begin" "evil-forward-word-end"
              "dired-next-line" "dired-previous-line"
              "delete-backward-char" "evil-delete-backward-char-and-join" "org-delete-backward-char"
              "evil-delete-char" "evil-collection-vterm-next-line" "evil-collection-vterm-previous-line"
              "agent-shell-next-item" "agent-shell-previous-item")
      eos)
  "Single-step motions and deletions: counted only as streaks, never as commands.")

(defvar my-usage-keymap nil
  "Keymap (a symbol) whose bindings the report audits for never-used keys.")

(defvar my-usage-keymap-skip '("h" "w")
  "Prefixes under `my-usage-keymap' that are borrowed maps and not audited.")

(defvar my-usage-advice
  '(("evil-next-line"      . "} and { by paragraph, C-d / C-u by half page, / to search, 12j with a count")
    ("evil-previous-line"  . "{ by paragraph, C-u by half page, ? to search backwards")
    ("evil-next-visual-line" . "} by paragraph, C-d by half page")
    ("evil-previous-visual-line" . "{ by paragraph, C-u by half page")
    ("evil-forward-char"   . "w / e by word, f<char> to a character, s<two chars> to snipe, $ to the end")
    ("evil-backward-char"  . "b by word, F<char> back to a character, 0 or ^ to the start")
    ("evil-forward-word-begin" . "f<char> or s<two chars>, or ) by sentence")
    ("evil-backward-word-begin" . "F<char>, 0, or ( by sentence")
    ("evil-delete-backward-char-and-join" . "C-w deletes the word; ESC then cb, cc or ciw rewrites it")
    ("delete-backward-char" . "C-w deletes the word; ESC then cb, cc or ciw rewrites it")
    ("evil-delete-char"    . "dw, de, dt<char>, or D to the end of the line")
    ("dired-next-line"     . "/ to search the listing, or SPC . and type the name")
    ("dired-previous-line" . "? to search backwards, gg to the top")
    ("agent-shell-next-item" . "]] jumps to your next prompt; / searches the transcript")
    ("agent-shell-previous-item" . "[[ jumps to your previous prompt; ? searches backwards"))
  "For the report: the faster way, per over-repeated command.")

(defvar my-usage--commands (make-hash-table :test #'equal))
(defvar my-usage--time (make-hash-table :test #'equal))
(defvar my-usage--streaks (make-hash-table :test #'equal))
(defvar my-usage--events nil)
(defvar my-usage--last-time nil)
(defvar my-usage--last-context nil)
(defvar my-usage--run-command nil)
(defvar my-usage--run-length 0)
(defvar my-usage--via-mx nil)
(defvar-local my-usage--project nil)

(defun my-usage--project ()
  "Short name of this buffer's project, found once per buffer."
  (or my-usage--project
      (setq my-usage--project
            (cond ((file-remote-p default-directory)
                   (concat "@" (or (file-remote-p default-directory 'host) "remote")))
                  ((when-let* ((root (locate-dominating-file default-directory ".git")))
                     (file-name-nondirectory (directory-file-name root))))
                  (t "-")))))

(defun my-usage--end-run ()
  (when (and my-usage--run-command (>= my-usage--run-length my-usage-streak-min))
    (let* ((key (list (format-time-string "%F") (symbol-name my-usage--run-command)))
           (cell (gethash key my-usage--streaks (cons 0 0))))
      (puthash key (cons (1+ (car cell)) (+ (cdr cell) my-usage--run-length))
               my-usage--streaks)))
  (setq my-usage--run-command nil
        my-usage--run-length 0))

(defun my-usage--record ()
  "Count the command that just ran.  On `post-command-hook'."
  (let ((command (or real-this-command this-command))
        (now (float-time)))
    (when (and my-usage--last-time my-usage--last-context)
      (let ((gap (- now my-usage--last-time)))
        (when (< gap my-usage-idle-cap)
          (puthash my-usage--last-context
                   (+ gap (gethash my-usage--last-context my-usage--time 0.0))
                   my-usage--time))))
    (setq my-usage--last-time now
          my-usage--last-context (list (format-time-string "%F")
                                       (string-to-number (format-time-string "%H"))
                                       (symbol-name major-mode)
                                       (my-usage--project)))
    (when (and command (symbolp command))
      (let ((name (symbol-name command)))
        (cond
         ((string-match-p my-usage-motion-regexp name)
          (if (eq command my-usage--run-command)
              (setq my-usage--run-length (1+ my-usage--run-length))
            (my-usage--end-run)
            (setq my-usage--run-command command
                  my-usage--run-length 1)))
         ((string-match-p my-usage-ignored-regexp name))
         (t
          (my-usage--end-run)
          (let ((key (list (car my-usage--last-context)
                           (symbol-name major-mode)
                           name
                           (if my-usage--via-mx
                               "M-x"
                             (truncate-string-to-width
                              (key-description (this-command-keys-vector)) 24)))))
            (puthash key (1+ (gethash key my-usage--commands 0)) my-usage--commands)))))
      (setq my-usage--via-mx nil))))

(defun my-usage--note-mx (&rest _)
  (setq my-usage--via-mx t))

(defun my-usage-event (kind &optional detail)
  "Log that something of KIND happened (a string), with optional DETAIL."
  (push (list (floor (float-time)) kind (or detail "")) my-usage--events))

(defvar my-usage--db nil)

(defun my-usage--db ()
  (or my-usage--db
      (let ((db (sqlite-open my-usage-db-file)))
        (dolist (sql '("CREATE TABLE IF NOT EXISTS commands (day TEXT, mode TEXT, command TEXT, keys TEXT, n INTEGER, PRIMARY KEY (day, mode, command, keys))"
                       "CREATE TABLE IF NOT EXISTS time (day TEXT, hour INTEGER, mode TEXT, project TEXT, seconds REAL, PRIMARY KEY (day, hour, mode, project))"
                       "CREATE TABLE IF NOT EXISTS streaks (day TEXT, command TEXT, runs INTEGER, presses INTEGER, PRIMARY KEY (day, command))"
                       "CREATE TABLE IF NOT EXISTS events (ts INTEGER, kind TEXT, detail TEXT)"))
          (sqlite-execute db sql))
        (setq my-usage--db db))))

(defun my-usage-flush ()
  "Write the counts gathered since the last flush to the database."
  (interactive)
  (condition-case err
      (let ((db (my-usage--db)))
        (my-usage--end-run)
        (with-sqlite-transaction db
          (maphash (lambda (key n)
                     (sqlite-execute db "INSERT INTO commands VALUES (?,?,?,?,?) ON CONFLICT(day,mode,command,keys) DO UPDATE SET n = n + excluded.n"
                                     (append key (list n))))
                   my-usage--commands)
          (maphash (lambda (key seconds)
                     (sqlite-execute db "INSERT INTO time VALUES (?,?,?,?,?) ON CONFLICT(day,hour,mode,project) DO UPDATE SET seconds = seconds + excluded.seconds"
                                     (append key (list seconds))))
                   my-usage--time)
          (maphash (lambda (key cell)
                     (sqlite-execute db "INSERT INTO streaks VALUES (?,?,?,?) ON CONFLICT(day,command) DO UPDATE SET runs = runs + excluded.runs, presses = presses + excluded.presses"
                                     (append key (list (car cell) (cdr cell)))))
                   my-usage--streaks)
          (dolist (event (reverse my-usage--events))
            (sqlite-execute db "INSERT INTO events VALUES (?,?,?)" event)))
        (clrhash my-usage--commands)
        (clrhash my-usage--time)
        (clrhash my-usage--streaks)
        (setq my-usage--events nil))
    (error (message "my-usage: flush failed: %s" (error-message-string err)))))

(defvar my-usage--timer nil)

;;;###autoload
(define-minor-mode my-usage-mode
  "Log commands, time, streaks and events to `my-usage-db-file'."
  :global t
  (when my-usage--timer (cancel-timer my-usage--timer) (setq my-usage--timer nil))
  (if my-usage-mode
      (progn
        (add-hook 'post-command-hook #'my-usage--record)
        (add-hook 'kill-emacs-hook #'my-usage-flush)
        (advice-add 'execute-extended-command :after #'my-usage--note-mx)
        (setq my-usage--timer
              (run-with-timer my-usage-flush-interval my-usage-flush-interval #'my-usage-flush)))
    (remove-hook 'post-command-hook #'my-usage--record)
    (remove-hook 'kill-emacs-hook #'my-usage-flush)
    (advice-remove 'execute-extended-command #'my-usage--note-mx)
    (my-usage-flush)))

(defun my-usage-import-keyfreq (file)
  "Import a keyfreq table FILE once, under the pseudo-day \"0-keyfreq\".
It sorts before every real date, so it counts toward all-time totals and
never toward a dated window."
  (interactive "fkeyfreq file: ")
  (let ((db (my-usage--db))
        (table (with-temp-buffer (insert-file-contents file) (read (current-buffer)))))
    (sqlite-execute db "DELETE FROM commands WHERE day = '0-keyfreq'")
    (with-sqlite-transaction db
      (pcase-dolist (`((,mode . ,command) . ,n) table)
        (let ((name (symbol-name command)))
          (unless (or (string-match-p my-usage-ignored-regexp name)
                      (string-match-p my-usage-motion-regexp name))
            (sqlite-execute db "INSERT OR REPLACE INTO commands VALUES ('0-keyfreq',?,?,'',?)"
                            (list (symbol-name mode) name n))))))
    (message "Imported %d keyfreq rows" (length table))))

(defun my-usage--bar (value max width)
  (let ((n (if (> max 0) (round (* width (/ (float value) max))) 0)))
    (concat (make-string n ?█) (make-string (- width n) ?░))))

(defun my-usage--hm (seconds)
  (format "%d:%02d" (/ (floor seconds) 3600) (/ (% (floor seconds) 3600) 60)))

(defun my-usage--leader-bindings (map &optional prefix)
  "List of (KEYS . COMMAND) under keymap MAP."
  (let (found)
    (map-keymap
     (lambda (event def)
       (unless (eq event 'which-key)
         (let ((keys (concat prefix (and prefix " ") (key-description (vector event)))))
           (when (and (consp def) (stringp (car def))) (setq def (cdr def)))
           (cond ((member keys my-usage-keymap-skip))
                 ((keymapp def)
                  (setq found (nconc (my-usage--leader-bindings
                                      (if (symbolp def) (symbol-function def) def) keys)
                                     found)))
                 ((and def (symbolp def)) (push (cons keys def) found))))))
     map)
    found))

(defun my-usage--table (header rows)
  (insert "| " (string-join header " | ") " |\n|-\n")
  (dolist (row rows)
    (insert "| " (mapconcat (lambda (cell) (format "%s" cell)) row " | ") " |\n"))
  (org-table-align)
  (goto-char (point-max))
  (insert "\n"))

;;;###autoload
(defun my-usage-report (&optional all)
  "Show what the last seven days looked like.  With prefix ALL, all time."
  (interactive "P")
  (my-usage-flush)
  (let* ((db (my-usage--db))
         (since (if all "0" (format-time-string "%F" (time-subtract nil (days-to-time 6)))))
         (q (lambda (sql &rest args) (sqlite-select db sql (cons since args))))
         (buf (get-buffer-create "*usage*")))
    (with-current-buffer buf
      (let ((inhibit-read-only t))
        (erase-buffer)
        (org-mode)
        (insert "#+title: Usage, " (if all "all time" (concat "since " since)) "\n\n")
        ;; summary
        (let ((seconds (or (caar (funcall q "SELECT sum(seconds) FROM time WHERE day >= ?")) 0))
              (commands (or (caar (funcall q "SELECT sum(n) FROM commands WHERE day >= ?")) 0))
              (days (or (caar (funcall q "SELECT count(DISTINCT day) FROM time WHERE day >= ?")) 0)))
          (insert (format "%s active over %d day%s, %d commands.\n\n"
                          (my-usage--hm seconds) days (if (= days 1) "" "s") commands)))
        (when-let* ((events (sqlite-select db "SELECT kind, count(*) FROM events WHERE ts >= ? GROUP BY kind ORDER BY 2 DESC"
                                           (list (if all 0 (floor (float-time (time-subtract nil (days-to-time 6)))))))))
          (insert "* Things done\n")
          (my-usage--table '("What" "Times") events))
        ;; time
        (let* ((rows (funcall q "SELECT mode, sum(seconds) s FROM time WHERE day >= ? GROUP BY mode ORDER BY s DESC LIMIT 15"))
               (top (or (cadar rows) 0)))
          (insert "* Where the time went\n")
          (my-usage--table '("Mode" "Time" "")
                           (mapcar (lambda (r) (list (car r) (my-usage--hm (cadr r))
                                                     (my-usage--bar (cadr r) top 24)))
                                   rows)))
        (let* ((rows (funcall q "SELECT project, sum(seconds) s FROM time WHERE day >= ? GROUP BY project ORDER BY s DESC LIMIT 15"))
               (top (or (cadar rows) 0)))
          (insert "* By project\n")
          (my-usage--table '("Project" "Time" "")
                           (mapcar (lambda (r) (list (car r) (my-usage--hm (cadr r))
                                                     (my-usage--bar (cadr r) top 24)))
                                   rows)))
        (let* ((rows (funcall q "SELECT hour, sum(seconds) FROM time WHERE day >= ? GROUP BY hour ORDER BY hour"))
               (top (apply #'max 1 (mapcar #'cadr rows))))
          (insert "* By hour of day\n")
          (my-usage--table '("Hour" "Time" "")
                           (mapcar (lambda (r) (list (format "%02d" (car r)) (my-usage--hm (cadr r))
                                                     (my-usage--bar (cadr r) top 24)))
                                   rows)))
        ;; commands
        (insert "* Most used commands\n")
        (my-usage--table
         '("Command" "Times" "Usual key")
         (funcall q "SELECT command, sum(n) total, (SELECT keys FROM commands c2 WHERE c2.command = c.command AND c2.day >= ?1 ORDER BY n DESC LIMIT 1) FROM commands c WHERE day >= ?1 GROUP BY command ORDER BY total DESC LIMIT 30"))
        (insert "* Run by name (M-x): worth a key?\n")
        (my-usage--table
         '("Command" "Times")
         (funcall q "SELECT command, sum(n) total FROM commands WHERE day >= ? AND keys = 'M-x' GROUP BY command HAVING total >= 3 ORDER BY total DESC LIMIT 15"))
        (when (and my-usage-keymap (boundp my-usage-keymap))
          (let ((used (make-hash-table :test #'equal)))
            (dolist (row (sqlite-select db "SELECT DISTINCT command FROM commands"))
              (puthash (car row) t used))
            (insert "* Leader keys never pressed (all time): learn or delete\n")
            (my-usage--table
             '("Key" "Command")
             (sort (seq-keep (lambda (binding)
                               (unless (gethash (symbol-name (cdr binding)) used)
                                 (list (concat "=SPC " (car binding) "=") (cdr binding))))
                             (my-usage--leader-bindings (symbol-value my-usage-keymap)))
                   (lambda (a b) (string< (car a) (car b)))))))
        ;; habits
        (insert "* Slow habits: the same motion, over and over\n")
        (my-usage--table
         '("Motion" "Runs" "Avg. presses" "Faster")
         (mapcar (lambda (r)
                   (list (nth 0 r) (nth 1 r)
                         (format "%.0f" (/ (float (nth 2 r)) (max 1 (nth 1 r))))
                         (alist-get (nth 0 r) my-usage-advice "" nil #'equal)))
                 (funcall q "SELECT command, sum(runs) r, sum(presses) FROM streaks WHERE day >= ? GROUP BY command ORDER BY r DESC LIMIT 12")))
        (goto-char (point-min))
        (org-fold-show-all)
        (view-mode 1)))
    (pop-to-buffer buf)))

(provide 'my-usage)
;;; my-usage.el ends here
