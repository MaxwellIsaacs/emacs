;;; init.el --- generated from config.org -*- lexical-binding: t; -*-
;; Do not edit.  Edit config.org; saving it rewrites this file.

(defconst my/config-org (expand-file-name "config.org" user-emacs-directory)
  "The literate source of this configuration.")

(defconst my/var-dir (expand-file-name "var/" user-emacs-directory)
  "Everything Emacs writes at run time lives here, out of git.")

(defun my/var (name)
  "Path of NAME under `my/var-dir'.  A trailing slash makes sure the directory exists."
  (let ((path (expand-file-name name my/var-dir)))
    (make-directory (if (directory-name-p path) path (file-name-directory path)) t)
    path))

(add-to-list 'load-path (expand-file-name "lisp" user-emacs-directory))
(add-to-list 'load-path (expand-file-name "site-lisp" user-emacs-directory))
(add-to-list 'custom-theme-load-path (expand-file-name "themes/" user-emacs-directory))

(setq custom-file                       (my/var "custom.el")
      backup-directory-alist            `(("." . ,(my/var "backup/")))
      auto-save-list-file-prefix        (my/var "auto-save/sessions/")
      auto-save-file-name-transforms    `((".*" ,(my/var "auto-save/") t))
      savehist-file                     (my/var "savehist")
      save-place-file                   (my/var "saveplace")
      recentf-save-file                 (my/var "recentf")
      bookmark-default-file             (my/var "bookmarks")
      project-list-file                 (my/var "projects")
      tramp-persistency-file-name       (my/var "tramp")
      transient-history-file            (my/var "transient/history.el")
      transient-levels-file             (my/var "transient/levels.el")
      transient-values-file             (my/var "transient/values.el")
      url-configuration-directory       (my/var "url/")
      eshell-directory-name             (my/var "eshell/")
      multisession-directory            (my/var "multisession/")
      nsm-settings-file                 (my/var "network-security.eld")
      org-id-locations-file             (my/var "org/id-locations")
      org-persist-directory             (my/var "org/persist/")
      org-clock-persist-file            (my/var "org/clock-save.el")
      treesit-extra-load-path           (list (my/var "tree-sitter/")))

(when (file-exists-p custom-file)
  (load custom-file nil t))

(defconst my/private-file (expand-file-name "private.el" user-emacs-directory)
  "Personal settings kept out of git.")

(when (file-exists-p my/private-file)
  (load my/private-file nil t))

(dolist (dir '("~/.cargo/bin" "~/.local/bin"))
  (let ((dir (expand-file-name dir)))
    (when (file-directory-p dir)
      (add-to-list 'exec-path dir)
      (unless (member dir (split-string (or (getenv "PATH") "") ":"))
        (setenv "PATH" (concat dir ":" (getenv "PATH")))))))

(defvar elpaca-installer-version 0.12)
(defvar elpaca-directory (my/var "elpaca/"))
(defvar elpaca-builds-directory (expand-file-name "builds/" elpaca-directory))
(defvar elpaca-sources-directory (expand-file-name "sources/" elpaca-directory))
(defvar elpaca-order '(elpaca :repo "https://github.com/progfolio/elpaca.git"
                              :ref nil :depth 1 :inherit ignore
                              :files (:defaults "elpaca-test.el" (:exclude "extensions"))
                              :build (:not elpaca-activate)))
(let* ((repo  (expand-file-name "elpaca/" elpaca-sources-directory))
       (build (expand-file-name "elpaca/" elpaca-builds-directory))
       (order (cdr elpaca-order))
       (default-directory repo))
  (add-to-list 'load-path (if (file-exists-p build) build repo))
  (unless (file-exists-p repo)
    (make-directory repo t)
    (when (<= emacs-major-version 28) (require 'subr-x))
    (condition-case-unless-debug err
        (if-let* ((buffer (pop-to-buffer-same-window "*elpaca-bootstrap*"))
                  ((zerop (apply #'call-process `("git" nil ,buffer t "clone"
                                                  ,@(when-let* ((depth (plist-get order :depth)))
                                                      (list (format "--depth=%d" depth) "--no-single-branch"))
                                                  ,(plist-get order :repo) ,repo))))
                  ((zerop (call-process "git" nil buffer t "checkout"
                                        (or (plist-get order :ref) "--"))))
                  (emacs (concat invocation-directory invocation-name))
                  ((zerop (call-process emacs nil buffer nil "-Q" "-L" "." "--batch"
                                        "--eval" "(byte-recompile-directory \".\" 0 'force)")))
                  ((require 'elpaca))
                  ((elpaca-generate-autoloads "elpaca" repo)))
            (progn (message "%s" (buffer-string)) (kill-buffer buffer))
          (error "%s" (with-current-buffer buffer (buffer-string))))
      ((error) (warn "%s" err) (delete-directory repo 'recursive))))
  (unless (require 'elpaca-autoloads nil t)
    (require 'elpaca)
    (elpaca-generate-autoloads "elpaca" repo)
    (let ((load-source-file-function nil)) (load "./elpaca-autoloads"))))
(add-hook 'after-init-hook #'elpaca-process-queues)
(elpaca `(,@elpaca-order))

(setq use-package-enable-imenu-support t)   ; SPC s i lists the use-package forms of this file

(elpaca elpaca-use-package
  (elpaca-use-package-mode))
(elpaca-wait)

(defconst my/lock-file (expand-file-name "elpaca.lock" user-emacs-directory))

(when (file-exists-p my/lock-file)
  (setq elpaca-lock-file my/lock-file))

(defun my/lock ()
  "Record the exact commit of every installed package in `my/lock-file'."
  (interactive)
  (elpaca-write-lock-file my/lock-file)
  (message "Wrote %s; commit it" (abbreviate-file-name my/lock-file)))

(defun my/tangle ()
  "Regenerate init.el and friends from `my/config-org'."
  (interactive)
  (require 'ob-tangle)
  (let ((org-confirm-babel-evaluate nil)
        (inhibit-message t))
    (org-babel-tangle-file my/config-org))
  (message "Tangled %s" (file-name-nondirectory my/config-org)))

(defun my/tangle-on-save ()
  (when (and buffer-file-name
             (file-equal-p buffer-file-name my/config-org))
    (my/tangle)))
(add-hook 'after-save-hook #'my/tangle-on-save)

(defun my/reload ()
  "Tangle and load init.el again."
  (interactive)
  (my/tangle)
  (load (expand-file-name "init.el" user-emacs-directory) nil t)
  (elpaca-process-queues)
  (message "Config reloaded"))

(defun my/open-config ()
  "Open this configuration."
  (interactive)
  (find-file my/config-org))

(add-hook 'emacs-startup-hook
          (lambda () (setq gc-cons-threshold (* 64 1024 1024))))
(run-with-idle-timer 15 t #'garbage-collect)

(setq-default indent-tabs-mode nil          ; spaces; tabs only where a mode insists (Makefiles, Go)
              tab-width 4
              fill-column 80
              truncate-lines t              ; code doesn't wrap; prose modes turn wrapping on
              cursor-in-non-selected-windows nil) ; one cursor on screen: the one that types

(setq use-short-answers t                   ; y / n, not yes / no
      use-dialog-box nil                    ; never a GTK dialog; ask in the minibuffer
      confirm-kill-processes nil            ; don't ask about every terminal when quitting
      ring-bell-function #'ignore           ; no beeping
      create-lockfiles nil                  ; .#file symlinks confuse build tools and agents
      make-backup-files t                   ; one backup per file, under var/
      backup-by-copying t                   ; so hard links and file owners survive
      auto-save-interval 100                ; crash insurance (the OOM killer took the daemon once):
      auto-save-timeout 10                  ;   at most 100 keystrokes or 10 idle seconds are lost
      require-final-newline t
      sentence-end-double-space nil
      vc-follow-symlinks t                  ; this very config is a symlink; don't ask each time
      find-file-visit-truename t
      enable-recursive-minibuffers t        ; M-x while in a minibuffer prompt
      read-process-output-max (* 4 1024 1024) ; agents and language servers send big chunks
      process-adaptive-read-buffering nil
      scroll-conservatively 101             ; scroll a line at a time, never recentre with a jump
      scroll-preserve-screen-position t
      fast-but-imprecise-scrolling t
      redisplay-skip-fontification-on-input t
      mouse-yank-at-point t
      save-interprogram-paste-before-kill t ; copying in Firefox doesn't lose what was killed here
      kill-do-not-save-duplicates t
      epg-pinentry-mode 'loopback           ; gpg asks for passphrases in the minibuffer;
                                            ; its own pinentry can't find the sway display
      frame-title-format '("%b — Emacs")
      warning-minimum-level :error)         ; warnings go to *Warnings*, they don't pop up

(setq-default fringe-indicator-alist       ; no arrows in the fringe on wrapped or cut-off lines
              (seq-remove (lambda (entry) (memq (car entry) '(continuation truncation)))
                          fringe-indicator-alist))

(setq recentf-max-saved-items 300
      recentf-exclude (list (regexp-quote my/var-dir) "/tmp/" "/ssh:" "\\.git/")
      savehist-additional-variables '(kill-ring search-ring regexp-search-ring)
      history-length 1000
      history-delete-duplicates t
      auto-revert-verbose nil
      global-auto-revert-non-file-buffers t  ; dired refreshes too
      auto-revert-avoid-polling t
      pixel-scroll-precision-use-momentum t
      window-divider-default-right-width 1
      window-divider-default-places 'right-only)

(add-hook 'elpaca-after-init-hook
          (lambda ()
            (savehist-mode 1)
            (save-place-mode 1)
            (recentf-mode 1)
            (global-auto-revert-mode 1)
            (electric-pair-mode 1)
            (delete-selection-mode 1)
            (global-goto-address-mode 1)
            (repeat-mode 1)
            (window-divider-mode 1)
            (context-menu-mode 1)))

(use-package ultra-scroll
  :ensure t
  :init
  (setq scroll-conservatively 101
        scroll-margin 0)
  :hook (elpaca-after-init . ultra-scroll-mode))

(add-hook 'emacs-startup-hook
          (lambda ()
            (when-let* ((buf (get-buffer "*scratch*")))
              (with-current-buffer buf (emacs-lock-mode 'kill)))))

(require 'server)
(unless (server-running-p) (server-start))
(let ((client (if (equal server-name "server")
                  "emacsclient"
                (format "emacsclient -s %s" server-name)))) ; a second daemon (bin/emacs-try) answers to its own name
  (setenv "EDITOR" client)
  (setenv "VISUAL" client))

(defvar-keymap my/server-edit-mode-map
  "C-c C-c" #'server-edit
  "C-c C-k" #'server-edit-abort)

(define-minor-mode my/server-edit-mode
  "Keys for buffers opened by emacsclient."
  :keymap my/server-edit-mode-map)

(defun my/server-edit-setup ()
  (my/server-edit-mode 1)
  (message "C-c C-c to send back, C-c C-k to abort"))
(add-hook 'server-visit-hook #'my/server-edit-setup)

(use-package evil
  :ensure t
  :demand t
  :init
  (setq evil-want-integration t
        evil-want-keybinding nil
        evil-want-C-u-scroll t
        evil-want-Y-yank-to-eol t
        evil-want-fine-undo t
        evil-undo-system 'undo-redo
        evil-search-module 'evil-search
        evil-symbol-word-search t          ; * searches for the whole symbol, foo-bar not foo
        evil-ex-substitute-global t        ; :s replaces every match on the line without /g
        evil-split-window-below t
        evil-vsplit-window-right t
        evil-kill-on-visual-paste nil      ; pasting over a selection keeps what was copied
        evil-mode-line-format nil
        evil-echo-state nil)
  :config
  (evil-mode 1))

(use-package evil-collection
  :ensure t
  :demand t
  :after evil
  :init
  (setq evil-collection-key-blacklist '("SPC" "M-SPC")
        evil-collection-setup-minibuffer nil   ; the minibuffer stays plain Emacs: type, RET
        evil-collection-want-unimpaired-p t)   ; ]b [b ]q [q and friends
  :config
  (evil-collection-init))

(use-package evil-surround
  :ensure t
  :after evil
  :config (global-evil-surround-mode 1))

(use-package evil-snipe
  :ensure t
  :after evil
  :init
  (setq evil-snipe-smart-case t
        evil-snipe-scope 'line
        evil-snipe-repeat-scope 'visible
        evil-snipe-char-fold t)
  :config
  (evil-snipe-mode 1)
  (evil-snipe-override-mode 1))

(use-package evil-commentary
  :ensure t
  :after evil
  :config (evil-commentary-mode 1))

(use-package undo-fu-session
  :ensure t
  :init
  (setq undo-fu-session-directory (my/var "undo/")
        undo-fu-session-incompatible-files '("/COMMIT_EDITMSG\\'" "/git-rebase-todo\\'"))
  :hook (elpaca-after-init . undo-fu-session-global-mode))

(setq undo-limit (* 8 1024 1024)           ; 8 MB of undo per buffer before old steps are dropped
      undo-strong-limit (* 12 1024 1024))

(require 'which-key)

(defvar-keymap my/leader-map
  :doc "Everything under SPC.")

(defun my/leader (&rest bindings)
  "Bind KEY DEF pairs under the leader.
DEF is a command, a keymap, or (LABEL . COMMAND).  A string DEF names the
prefix KEY for which-key instead of binding it."
  (while bindings
    (let ((key (pop bindings))
          (def (pop bindings)))
      (if (stringp def)
          (which-key-add-keymap-based-replacements my/leader-map key def)
        (keymap-set my/leader-map key def)))))

(defun my/local (keymap &rest bindings)
  "Bind KEY DEF pairs under the local leader (SPC m) in KEYMAP.
KEYMAP must exist, so wrap calls for lazy modes in `with-eval-after-load'."
  (while bindings
    (let ((key (pop bindings))
          (def (pop bindings)))
      (evil-define-key* '(normal visual motion) keymap (kbd (concat "SPC m " key)) def)
      (define-key keymap (kbd (concat "M-SPC m " key)) def))))

(with-eval-after-load 'evil
  (dolist (map (list evil-normal-state-map evil-visual-state-map evil-motion-state-map))
    (define-key map (kbd "SPC") my/leader-map))
  (keymap-global-set "M-SPC" my/leader-map))

(setq which-key-idle-delay 0.4
      which-key-idle-secondary-delay 0.05
      which-key-sort-order #'which-key-key-order-alpha
      which-key-add-column-padding 2
      which-key-max-display-columns 5
      which-key-separator "  "
      which-key-prefix-prefix "+ ")
(which-key-mode 1)

(defun my/escape (&rest _)
  "What ESC does beyond returning to normal state."
  (when (fboundp 'evil-ex-nohighlight) (evil-ex-nohighlight))
  (when (and (minibuffer-window-active-p (minibuffer-window))
             (not (minibufferp)))
    (abort-recursive-edit)))

(with-eval-after-load 'evil
  (advice-add 'evil-force-normal-state :after #'my/escape))

(keymap-set minibuffer-local-map "<escape>" #'abort-recursive-edit)
(with-eval-after-load 'transient
  (keymap-set transient-map "<escape>" #'transient-quit-one))

(defun my/yank-path (&optional relative)
  "Copy this buffer's file path.  With prefix, relative to the project."
  (interactive "P")
  (let* ((path (or buffer-file-name default-directory))
         (path (if relative
                   (file-relative-name path (or (and (project-current) (project-root (project-current)))
                                                default-directory))
                 (abbreviate-file-name path))))
    (kill-new path)
    (message "Copied %s" path)))

(defun my/delete-this-file ()
  "Move this buffer's file to the trash and kill the buffer."
  (interactive)
  (let ((file (or buffer-file-name (user-error "Buffer isn't visiting a file"))))
    (when (y-or-n-p (format "Trash %s? " (abbreviate-file-name file)))
      (move-file-to-trash file)
      (kill-buffer))))

(defun my/sudo-edit ()
  "Reopen this file as root."
  (interactive)
  (find-alternate-file (concat "/sudo::" (or buffer-file-name default-directory))))

(defvar my/window--saved nil)
(defun my/window-maximise ()
  "Make this window the only one.  Again to put the others back."
  (interactive)
  (if (and (one-window-p) my/window--saved)
      (progn (set-window-configuration my/window--saved)
             (setq my/window--saved nil))
    (setq my/window--saved (current-window-configuration))
    (delete-other-windows)))

(defun my/search-symbol-in-project ()
  "Ripgrep the project for the symbol at point."
  (interactive)
  (consult-ripgrep nil (thing-at-point 'symbol t)))

(defun my/restart ()
  "Restart Emacs.  Under systemd the daemon comes straight back."
  (interactive)
  (when (y-or-n-p "Restart Emacs? ")
    (if (daemonp) (kill-emacs) (restart-emacs))))

(winner-mode 1)

(my/leader
 ;; one key
 "SPC" '("Find file in project" . project-find-file)
 "."   '("Find file" . find-file)
 ","   '("Switch buffer (workspace)" . my/workspace-buffer)
 "<"   '("Switch buffer (all)" . consult-buffer)
 ":"   '("M-x" . execute-extended-command)
 ";"   '("Eval expression" . pp-eval-expression)
 "/"   '("Search project" . consult-ripgrep)
 "*"   '("Search project for symbol" . my/search-symbol-in-project)
 "'"   '("Resume last search" . vertico-repeat)
 "`"   '("Last buffer" . evil-switch-to-windows-last-buffer)
 "u"   '("Universal argument" . universal-argument)
 "a"   '("Act on thing at point" . embark-act)

 "f" "file"
 "f f" '("Find file" . find-file)
 "f r" '("Recent files" . consult-recent-file)
 "f s" '("Save" . save-buffer)
 "f S" '("Save as" . write-file)
 "f p" '("This config" . my/open-config)
 "f y" '("Copy path" . my/yank-path)
 "f R" '("Rename file" . rename-visited-file)
 "f D" '("Trash file" . my/delete-this-file)
 "f u" '("Edit as root" . my/sudo-edit)
 "f d" '("Directory" . dired-jump)

 "b" "buffer"
 "b b" '("Switch (workspace)" . my/workspace-buffer)
 "b B" '("Switch (all)" . consult-buffer)
 "b d" '("Kill" . kill-current-buffer)
 "b k" '("Kill" . kill-current-buffer)
 "b n" '("Next" . next-buffer)
 "b p" '("Previous" . previous-buffer)
 "b l" '("Last" . evil-switch-to-windows-last-buffer)
 "b r" '("Revert" . revert-buffer-quick)
 "b s" '("Save" . save-buffer)
 "b i" '("ibuffer" . ibuffer)
 "b x" '("Scratch" . scratch-buffer)
 "b m" '("Set bookmark" . bookmark-set)
 "b z" '("Bury" . bury-buffer)

 "s" "search"
 "s s" '("This buffer" . consult-line)
 "s b" '("Open buffers" . consult-line-multi)
 "s p" '("Project" . consult-ripgrep)
 "s f" '("File names" . consult-fd)
 "s i" '("Outline / symbols" . consult-imenu)
 "s I" '("Symbols, all buffers" . consult-imenu-multi)
 "s o" '("Headings" . consult-outline)
 "s m" '("Bookmarks" . consult-bookmark)
 "s r" '("Registers" . consult-register)
 "s k" '("Manuals" . consult-info)
 "s y" '("Kill ring" . consult-yank-pop)

 "i" "insert"
 "i y" '("From kill ring" . consult-yank-pop)
 "i u" '("Unicode character" . insert-char)
 "i e" '("Emoji" . emoji-search)
 "i r" '("From register" . consult-register)

 "t" "toggle"
 "t l" '("Line numbers" . display-line-numbers-mode)
 "t w" '("Soft wrap" . visual-line-mode)
 "t r" '("Read-only" . read-only-mode)
 "t h" '("Highlight line" . hl-line-mode)
 "t f" '("Diagnostics (flymake)" . flymake-mode)
 "t b" '("Bigger text (this buffer)" . text-scale-increase)

 "q" "quit"
 "q q" '("Close this frame" . save-buffers-kill-terminal)
 "q f" '("Close this frame" . delete-frame)
 "q r" '("Restart Emacs" . my/restart)
 "q Q" '("Kill the daemon" . kill-emacs))

;; Windows: evil's own C-w map, plus a few additions.
(with-eval-after-load 'evil
  (my/leader "w" evil-window-map)
  (define-key evil-window-map "d" #'my/window-delete)   ; Doom's SPC w d; evil only has c
  (define-key evil-window-map "c" #'my/window-delete)
  (define-key evil-window-map "m" #'my/window-maximise)
  (define-key evil-window-map "u" #'winner-undo)
  (define-key evil-window-map "U" #'winner-redo))
(my/leader "w" "window")

;; Help: Emacs's own help map, plus reload / usage / theme.
(my/leader "h" (define-keymap :parent help-map
                 "r r" '("Reload config" . my/reload)
                 "r t" '("Tangle only" . my/tangle)
                 "r l" '("Lock package versions" . my/lock)
                 "T"   '("Load theme" . consult-theme)
                 "'"   '("Describe character" . describe-char)
                 "M"   '("Describe keymap" . describe-keymap)
                 "B"   '("All bindings here" . embark-bindings))
           "h" "help")

(keymap-global-set "C-=" #'text-scale-increase)
(keymap-global-set "C--" #'text-scale-decrease)
(keymap-global-set "C-0" #'text-scale-set)

(defun my/lookup-doc ()
  "Documentation for the thing at point: elisp help, else eldoc."
  (interactive)
  (if (derived-mode-p 'emacs-lisp-mode 'lisp-interaction-mode 'help-mode)
      (describe-symbol (or (symbol-at-point) (user-error "No symbol at point")))
    (eldoc-doc-buffer t)))
(setq evil-lookup-func #'my/lookup-doc)

(defun my/shift-right ()
  (interactive)
  (call-interactively #'evil-shift-right)
  (evil-normal-state)
  (evil-visual-restore))

(defun my/shift-left ()
  (interactive)
  (call-interactively #'evil-shift-left)
  (evil-normal-state)
  (evil-visual-restore))

(with-eval-after-load 'evil
  (evil-define-key* 'visual 'global ">" #'my/shift-right "<" #'my/shift-left)
  (evil-define-key* 'normal 'global
    "gD" #'xref-find-references
    "]d" #'flymake-goto-next-error
    "[d" #'flymake-goto-prev-error))

(defun my/pulse-yank (beg end &rest _)
  ;; only for y itself: d and c also go through evil-yank internally
  (when (memq this-command '(evil-yank evil-yank-line))
    (pulse-momentary-highlight-region beg end)))

(with-eval-after-load 'evil
  (advice-add 'evil-yank :before #'my/pulse-yank))

(elpaca-wait)

(require 'paper-themes)

(setq modus-themes-italic-constructs t
      modus-themes-bold-constructs nil
      modus-themes-mixed-fonts t
      modus-themes-variable-pitch-ui nil
      modus-themes-prompts '(semibold)
      modus-themes-completions '((selection . (semibold)) (matches . (semibold)))
      modus-themes-headings '((0 . (bold 1.6))
                              (1 . (bold 1.3))
                              (2 . (semibold 1.15))
                              (3 . (semibold 1.05))
                              (t . (semibold 1.0))))

(defvar my/theme 'paper-dark
  "The theme to start with: `paper-dark' or `paper'.")

(defun my/dark-p ()
  (not (memq 'paper custom-enabled-themes)))

(defun my/color (name)
  "Hex value of palette colour NAME in the active variant."
  (or (alist-get name (alist-get (if (my/dark-p) 'dark 'light) paper-themes-colors))
      (error "No colour named %s" name)))

(defun my/toggle-theme ()
  "Flip between paper-dark and paper."
  (interactive)
  (let ((next (if (my/dark-p) 'paper 'paper-dark)))
    (mapc #'disable-theme custom-enabled-themes)
    (load-theme next t)))

(load-theme my/theme t)
(my/leader "t p" '("Light / dark" . my/toggle-theme))

(defvar my/face-functions nil
  "Functions returning lists of (FACE ATTRIBUTE VALUE ...), re-run on theme change.")

(defun my/faces--apply (fn)
  (dolist (spec (funcall fn))
    (when spec
      (face-spec-set (car spec) `((t ,@(cdr spec))) 'face-override-spec))))

(defmacro my/faces (&rest specs)
  "Restyle faces, now and after each theme change.
Each of SPECS evaluates to (FACE ATTRIBUTE VALUE ...); they are re-evaluated
every time, so `my/color' calls inside them follow the theme."
  (declare (indent 0))
  `(let ((fn (lambda () (list ,@specs))))
     (push fn my/face-functions)
     (my/faces--apply fn)))

(defun my/faces-refresh (&rest _)
  (mapc #'my/faces--apply (reverse my/face-functions)))
(add-hook 'enable-theme-functions #'my/faces-refresh)

(setq which-key-min-display-lines 4
      which-key-show-docstrings nil
      which-key-dont-use-unicode nil
      which-key-separator " → "
      which-key-prefix-prefix "")

(defun my/which-key-look ()
  (face-remap-add-relative 'default :background (my/color 'bg-alt))
  (face-remap-add-relative 'fringe :background (my/color 'bg-alt))
  (setq-local mode-line-format nil
              header-line-format (propertize " " 'face 'my/which-key-rule
                                             'display '(space :align-to right))))
(add-hook 'which-key-init-buffer-hook #'my/which-key-look)

(defface my/which-key-rule nil "Hairline above the which-key panel.")
(my/faces
  `(my/which-key-rule :height 0.2 :background ,(my/color 'bg-alt)
                      :overline ,(my/color 'base3) :extend t)
  `(which-key-key-face :foreground ,(my/color 'fg) :weight bold)
  `(which-key-separator-face :foreground ,(my/color 'base4))
  `(which-key-command-description-face :foreground ,(my/color 'base6))
  `(which-key-group-description-face :foreground ,(my/color 'blue) :weight semibold)
  `(which-key-local-map-description-face :foreground ,(my/color 'teal)))

(defvar my/font-size 14 "Base font size in points.")
(defvar my/font-mono "JetBrains Mono")
(defvar my/font-sans "Adwaita Sans")
(defvar my/font-serif "Noto Serif")

(defun my/set-fonts ()
  (set-face-attribute 'default nil :family my/font-mono :height (* 10 my/font-size))
  (set-face-attribute 'fixed-pitch nil :family my/font-mono :height 1.0)
  (set-face-attribute 'variable-pitch nil :family my/font-sans :height 1.07))
(my/set-fonts)

(defun my/set-font-fallbacks (&optional frame)
  (when (display-graphic-p frame)
    (set-fontset-font t 'symbol "Symbols Nerd Font Mono" nil 'append)
    (set-fontset-font t 'emoji "Noto Color Emoji" nil 'append)))
(add-hook 'server-after-make-frame-hook #'my/set-font-fallbacks)
(add-hook 'window-setup-hook #'my/set-font-fallbacks)

(defun my/keep-fixed (&rest faces)
  "Keep FACES monospaced in this buffer although its default font is proportional."
  (dolist (face faces)
    (face-remap-add-relative face :family my/font-mono :height 0.935)))

(defun my/prose ()
  "Set this buffer up for reading and writing prose."
  (variable-pitch-mode 1)
  (my/keep-fixed 'fixed-pitch)
  (visual-line-mode 1)
  (display-line-numbers-mode -1)
  (setq-local line-spacing 0.12))

(use-package spacious-padding
  :ensure t
  :init
  (setq spacious-padding-widths
        '(:internal-border-width 14 :header-line-width 4 :mode-line-width 5
          :tab-width 4 :right-divider-width 18 :scroll-bar-width 0 :fringe-width 8))
  :hook (elpaca-after-init . spacious-padding-mode)
  :config
  ;; The daemon turns this on before any window exists, when face colours
  ;; can't be read yet.  Compute the padding colours again per client frame.
  (add-hook 'server-after-make-frame-hook #'spacious-padding-set-faces))

(defun my/sync-cursor-color (&optional frame)
  (let ((frame (or frame (selected-frame))))
    (when (display-graphic-p frame)
      (with-selected-frame frame
        (face-spec-recalc 'cursor frame)
        (put 'cursor 'evil-normal-color (face-background 'cursor frame))
        (set-cursor-color (face-background 'cursor frame))))))
(add-hook 'server-after-make-frame-hook #'my/sync-cursor-color)
(add-hook 'enable-theme-functions (lambda (&rest _) (my/sync-cursor-color)) 90)

(use-package olivetti
  :ensure t
  :commands olivetti-mode
  :init
  (setq olivetti-body-width 90           ; characters; ~75 of proportional text, a book's measure
        olivetti-style nil))
(my/leader "t z" '("Centre text (zen)" . olivetti-mode))

(defvar my/mode-line-segments nil
  "Functions returning a string (or nil) for the right side of the mode line.")

(defface my/mode-line-dim '((t :inherit shadow))
  "Secondary text in the mode line.")

(defun my/workspace-name ()
  "Name of the current workspace (tab)."
  (alist-get 'name (tab-bar--current-tab)))

(defun my/mode-line-left ()
  (concat
   " "
   (propertize (or (my/workspace-name) "") 'face 'my/mode-line-dim)
   (propertize " · " 'face 'my/mode-line-dim)
   (propertize (buffer-name) 'face (when (mode-line-window-selected-p) 'bold))
   (cond ((and buffer-file-name (buffer-modified-p)) " •")
         ((and buffer-file-name buffer-read-only) (propertize " read-only" 'face 'my/mode-line-dim)))
   (when-let* ((host (file-remote-p default-directory 'host)))
     (propertize (concat "  @" host) 'face 'my/mode-line-dim))))

(defun my/mode-line-right ()
  (concat
   (when (mode-line-window-selected-p)
     (mapconcat (lambda (fn) (or (funcall fn) "")) my/mode-line-segments ""))
   (format-mode-line mode-line-misc-info)
   (propertize (concat "  " (format-mode-line mode-name)) 'face 'my/mode-line-dim)
   (when buffer-file-name
     (propertize (format-mode-line "  %l:%c") 'face 'my/mode-line-dim))
   " "))

(setq-default mode-line-format
              '((:eval (my/mode-line-left))
                mode-line-format-right-align
                (:eval (my/mode-line-right))))
(setq mode-line-right-align-edge 'right-margin)

(use-package nerd-icons
  :ensure t
  :defer t
  :init (setq nerd-icons-font-family "Symbols Nerd Font Mono"
              nerd-icons-scale-factor 1.0))

(use-package nerd-icons-completion
  :ensure t
  :after marginalia
  :config
  (nerd-icons-completion-mode 1)
  (add-hook 'marginalia-mode-hook #'nerd-icons-completion-marginalia-setup))

(use-package nerd-icons-corfu
  :ensure t
  :after corfu
  :config (add-to-list 'corfu-margin-formatters #'nerd-icons-corfu-formatter))

(use-package nerd-icons-dired
  :ensure t
  :hook (dired-mode . nerd-icons-dired-mode))

(setq display-line-numbers-width 3
      display-line-numbers-widen t
      show-paren-delay 0
      show-paren-context-when-offscreen 'overlay
      x-stretch-cursor t)
(blink-cursor-mode -1)

(add-hook 'prog-mode-hook #'display-line-numbers-mode)
(add-hook 'conf-mode-hook #'display-line-numbers-mode)

(dolist (hook '(dired-mode-hook org-agenda-mode-hook ibuffer-mode-hook
                tabulated-list-mode-hook))
  (add-hook hook #'hl-line-mode))

(defun my/popup--display (buffer alist)
  "Show BUFFER per ALIST and select it when ALIST says so."
  (when-let* ((window (display-buffer-in-direction buffer alist)))
    (when (alist-get 'my/select alist)
      (select-window window))
    window))

(defun my/popup (regexp &rest options)
  "Show buffers matching REGEXP in a window at the edge of the frame.
OPTIONS: :side (bottom, top, left, right; default bottom), :size (share of
the frame, default 0.3), :select (focus it, default t)."
  (let ((side (or (plist-get options :side) 'bottom))
        (size (or (plist-get options :size) 0.3))
        (select (if (plist-member options :select) (plist-get options :select) t)))
    (setf (alist-get regexp display-buffer-alist nil nil #'equal)
          `((display-buffer-reuse-window my/popup--display)
            (direction . ,side)
            (window . root)
            (,(if (memq side '(left right)) 'window-width 'window-height) . ,size)
            (my/select . ,select)))))

(my/popup "\\`\\*\\(?:Help\\|helpful\\|Apropos\\|info\\|Man \\|eldoc\\)" :size 0.35)
(my/popup "\\`\\*\\(?:compilation\\|Warnings\\|Messages\\|Backtrace\\|Async Shell\\|Shell Command\\)"
          :size 0.3 :select nil)
(my/popup "\\`\\*\\(?:Embark\\|Occur\\|xref\\|grep\\)" :size 0.3)

(setq help-window-select t
      switch-to-buffer-obey-display-actions t   ; SPC , obeys the rules above too
      window-combination-resize t               ; a new split takes space from all, not one
      split-width-threshold 140)                ; side-by-side only when both halves fit 70 columns

(use-package vertico
  :ensure t
  :init
  (setq vertico-count 12
        vertico-cycle t
        vertico-resize nil)
  :hook (elpaca-after-init . vertico-mode)
  :config
  (keymap-set vertico-map "C-j" #'vertico-next)
  (keymap-set vertico-map "C-k" #'vertico-previous)
  (keymap-set vertico-map "DEL" #'vertico-directory-delete-char)
  (keymap-set vertico-map "M-DEL" #'vertico-directory-delete-word)
  (keymap-set vertico-map "RET" #'vertico-directory-enter)
  (add-hook 'rfn-eshadow-update-overlay-hook #'vertico-directory-tidy)
  (add-hook 'minibuffer-setup-hook #'vertico-repeat-save))

(defun my/posframe-centre (info)
  "Place a posframe horizontally centred, its top 40% down the free space."
  (cons (/ (- (plist-get info :parent-frame-width) (plist-get info :posframe-width)) 2)
        (round (* 0.40 (- (plist-get info :parent-frame-height)
                          (plist-get info :posframe-height))))))

(defun my/posframe-width ()
  "62% of the frame, between 80 and 130 columns."
  (max 80 (min 130 (round (* 0.62 (frame-width))))))

(use-package vertico-posframe
  :ensure t
  :after vertico
  :init
  (setq vertico-posframe-poshandler #'my/posframe-centre
        vertico-posframe-width nil
        vertico-posframe-min-width 80
        vertico-posframe-border-width 1
        vertico-posframe-parameters '((left-fringe . 22) (right-fringe . 0)
                                      (line-spacing . 0.35)))
  :config
  ;; width is recomputed per frame, so a big monitor gets a wider card
  (advice-add 'vertico-posframe--show :before
              (lambda (&rest _) (setq vertico-posframe-width (my/posframe-width))))
  (advice-add 'vertico-posframe--show :after #'my/posframe-paint-fringes)
  (vertico-posframe-mode 1)
  (my/faces
    `(vertico-posframe :background ,(my/color 'bg-alt))
    `(vertico-posframe-border :background ,(my/color 'base3))))

(defun my/posframe-paint-fringes (&rest _)
  "Give every posframe child frame a fringe in the card colour."
  (dolist (frame (frame-list))
    (when (frame-parameter frame 'posframe-buffer)
      (set-face-background 'fringe (my/color 'bg-alt) frame))))

(setq vertico-count-format nil)            ; no "1/5324" counter

(defun my/vertico-marker (orig cand prefix suffix index start)
  (let ((line (funcall orig cand prefix suffix index start)))
    (if (= vertico--index index)
        (concat (propertize "▌ " 'face 'my/vertico-bar) line)
      (concat "  " line))))
(with-eval-after-load 'vertico
  (advice-add 'vertico--format-candidate :around #'my/vertico-marker))

(defface my/vertico-bar nil "The marker beside the selected candidate.")

(my/faces
  `(my/vertico-bar :foreground ,(my/color 'orange) :background ,(my/color 'base2) :weight bold)
  `(vertico-current :background ,(my/color 'base2) :foreground ,(my/color 'fg) :extend t :weight semibold)
  `(vertico-group-title :foreground ,(my/color 'base5) :slant normal :weight semibold :height 0.9)
  `(vertico-group-separator :foreground ,(my/color 'base3) :strike-through t)
  `(completions-common-part :foreground ,(my/color 'orange) :weight semibold)
  `(orderless-match-face-0 :foreground ,(my/color 'orange) :weight semibold)
  `(orderless-match-face-1 :foreground ,(my/color 'blue) :weight semibold)
  `(orderless-match-face-2 :foreground ,(my/color 'green) :weight semibold)
  `(orderless-match-face-3 :foreground ,(my/color 'yellow) :weight semibold)
  `(marginalia-documentation :foreground ,(my/color 'base5) :slant normal)
  `(marginalia-key :foreground ,(my/color 'base6))
  `(marginalia-file-name :foreground ,(my/color 'base5))
  `(marginalia-date :foreground ,(my/color 'base5))
  `(marginalia-size :foreground ,(my/color 'base5))
  `(marginalia-mode :foreground ,(my/color 'base5))
  ;; file permissions: one dim colour, not a rainbow of r / w / x
  `(marginalia-file-priv-dir :foreground ,(my/color 'base5))
  `(marginalia-file-priv-read :foreground ,(my/color 'base4))
  `(marginalia-file-priv-write :foreground ,(my/color 'base4))
  `(marginalia-file-priv-exec :foreground ,(my/color 'base4))
  `(marginalia-file-priv-link :foreground ,(my/color 'base4))
  `(marginalia-file-priv-other :foreground ,(my/color 'base4))
  `(marginalia-file-priv-no :foreground ,(my/color 'base3))
  `(minibuffer-prompt :foreground ,(my/color 'base6) :weight semibold))

(with-eval-after-load 'nerd-icons-completion
  (cl-defmethod nerd-icons-completion-get-icon (_cand (_cat (eql command))) ""))

(use-package orderless
  :ensure t
  :demand t
  :config
  (setq completion-styles '(orderless basic)
        completion-category-defaults nil
        completion-category-overrides '((file (styles partial-completion orderless)))))

(use-package marginalia
  :ensure t
  :hook (elpaca-after-init . marginalia-mode))

(setq completion-ignore-case t
      read-buffer-completion-ignore-case t
      read-file-name-completion-ignore-case t
      minibuffer-prompt-properties          ; the cursor can't wander into the prompt text
      '(read-only t cursor-intangible t face minibuffer-prompt))
(add-hook 'minibuffer-setup-hook #'cursor-intangible-mode)

(use-package consult
  :ensure t
  :defer t
  :init
  (setq xref-show-xrefs-function #'consult-xref
        xref-show-definitions-function #'consult-xref
        consult-narrow-key "<"
        consult-async-min-input 2)
  (keymap-global-set "<remap> <switch-to-buffer>" #'consult-buffer)
  (keymap-global-set "<remap> <goto-line>" #'consult-goto-line)
  (keymap-global-set "<remap> <yank-pop>" #'consult-yank-pop)
  (keymap-global-set "<remap> <bookmark-jump>" #'consult-bookmark)
  (keymap-global-set "<remap> <recentf-open-files>" #'consult-recent-file))

(use-package embark
  :ensure t
  :commands (embark-act embark-dwim embark-bindings embark-export)
  :init
  (setq prefix-help-command #'embark-prefix-help-command) ; SPC j C-h lists that prefix, searchable
  (keymap-global-set "C-;" #'embark-act)
  (keymap-set minibuffer-local-map "C-;" #'embark-act)
  (keymap-set minibuffer-local-map "C-c C-e" #'embark-export))

(use-package embark-consult
  :ensure t
  :after (embark consult)
  :hook (embark-collect-mode . consult-preview-at-point-mode))

(use-package wgrep
  :ensure t
  :defer t
  :init (setq wgrep-auto-save-buffer t))

(use-package corfu
  :ensure t
  :init
  (setq corfu-auto t
        corfu-auto-delay 0.2
        corfu-auto-prefix 2
        corfu-cycle t
        corfu-preselect 'prompt            ; RET keeps meaning "new line" until a candidate is chosen
        corfu-quit-no-match 'separator
        corfu-popupinfo-delay '(0.6 . 0.2))
  :hook ((elpaca-after-init . global-corfu-mode)
         (corfu-mode . corfu-popupinfo-mode))
  :config
  (keymap-set corfu-map "C-j" #'corfu-next)
  (keymap-set corfu-map "C-k" #'corfu-previous))

;; Same card as the minibuffer panel: darker surface, hairline border, a little
;; margin, the selection as a band, the scroll thumb in the accent.
(setq corfu-left-margin-width 1.0
      corfu-right-margin-width 1.0
      corfu-bar-width 0.25
      corfu-min-width 24
      corfu-max-width 90)
(my/faces
  `(corfu-default :background ,(my/color 'bg-alt) :foreground ,(my/color 'fg))
  `(corfu-current :background ,(my/color 'base2) :foreground ,(my/color 'fg) :weight semibold)
  `(corfu-border :background ,(my/color 'base3))
  `(corfu-bar :background ,(my/color 'orange))
  `(corfu-annotations :foreground ,(my/color 'base5))
  `(corfu-popupinfo :background ,(my/color 'bg-alt) :foreground ,(my/color 'base7)))

(use-package cape
  :ensure t
  :init
  (add-hook 'completion-at-point-functions #'cape-file)
  (add-hook 'completion-at-point-functions #'cape-dabbrev 90))

(setq tab-always-indent 'complete)       ; TAB indents, then completes

(setq tab-bar-show nil
      tab-bar-new-tab-to 'rightmost
      tab-bar-close-last-tab-choice nil
      tab-bar-tab-name-function #'tab-bar-tab-name-current)
(tab-bar-mode 1)
(tab-bar-history-mode -1)

(defun my/workspace-names ()
  (mapcar (lambda (tab) (alist-get 'name tab)) (tab-bar-tabs)))

(defun my/workspace-display ()
  "Show the workspaces in the echo area, the current one highlighted."
  (interactive)
  (let ((current (my/workspace-name))
        (n 0))
    (message "%s"
             (mapconcat (lambda (name)
                          (setq n (1+ n))
                          (propertize (format " %d %s " n name)
                                      'face (if (equal name current) 'tab-bar-tab 'shadow)))
                        (my/workspace-names) " "))))

(defun my/workspace-new (&optional name)
  "Open a new workspace called NAME, starting from the welcome screen."
  (interactive)
  (tab-bar-new-tab)
  (tab-bar-rename-tab (or name (format "#%d" (length (tab-bar-tabs)))))
  ;; A new tab inherits the frame's list of shown buffers; start it clean so
  ;; SPC , lists only what is opened here.
  (delete-other-windows)
  (switch-to-buffer (if (fboundp 'my/welcome-buffer) (my/welcome-buffer) "*scratch*"))
  (set-frame-parameter nil 'buffer-list (list (current-buffer)))
  (my/workspace-display))

(defun my/workspace-switch (name)
  "Switch to the workspace called NAME, creating it if there is none."
  (interactive (list (completing-read "Workspace: " (my/workspace-names))))
  (if (member name (my/workspace-names))
      (tab-bar-switch-to-tab name)
    (my/workspace-new name))
  (my/workspace-display))

(defun my/workspace-select (n)
  "Jump to workspace number N (1-based); 0 means the last."
  (let ((count (length (tab-bar-tabs))))
    (if (> n count)
        (message "No workspace %d" n)
      (tab-bar-select-tab (if (zerop n) count n))
      (my/workspace-display))))

(defun my/workspace-close ()
  "Close this workspace."
  (interactive)
  (if (cdr (tab-bar-tabs))
      (progn (tab-bar-close-tab) (my/workspace-display))
    (message "This is the only workspace")))

(defun my/window-delete ()
  "Close this window.  Closing the last window of a workspace closes the workspace."
  (interactive)
  (if (one-window-p t)
      (my/workspace-close)
    (delete-window)))
(keymap-global-set "<remap> <evil-window-delete>" #'my/window-delete)

(dotimes (i 10)
  (let ((command (intern (format "my/workspace-%d" i))))
    (defalias command (lambda () (interactive) (my/workspace-select i))
      (format "Jump to workspace %d." i))
    (keymap-global-set (format "M-%d" i) command)))

(defvar-keymap my/workspace-map
  :doc "Workspaces: SPC TAB and SPC W."
  "TAB" '("List" . my/workspace-display)
  "n"   '("New" . my/workspace-new)
  "j"   '("Switch" . my/workspace-switch)
  "."   '("Switch" . my/workspace-switch)
  "r"   '("Rename" . tab-bar-rename-tab)
  "d"   '("Close" . my/workspace-close)
  "["   '("Previous" . tab-bar-switch-to-prev-tab)
  "]"   '("Next" . tab-bar-switch-to-next-tab)
  "`"   '("Last used" . tab-bar-switch-to-recent-tab)
  "1" #'my/workspace-1 "2" #'my/workspace-2 "3" #'my/workspace-3
  "4" #'my/workspace-4 "5" #'my/workspace-5 "6" #'my/workspace-6
  "7" #'my/workspace-7 "8" #'my/workspace-8 "9" #'my/workspace-9
  "0" #'my/workspace-0)

(my/leader "TAB" my/workspace-map "TAB" "workspace"
           "W" my/workspace-map   "W" "workspace")

;; Every frame's first workspace is called "main".
(defun my/workspace-name-first (&optional frame)
  (with-selected-frame (or frame (selected-frame))
    (unless (alist-get 'explicit-name (tab-bar--current-tab))
      (tab-bar-rename-tab "main"))))
(add-hook 'after-make-frame-functions #'my/workspace-name-first)
(add-hook 'emacs-startup-hook #'my/workspace-name-first)

(defun my/workspace-buffers ()
  "Live buffers that have been displayed in this workspace."
  (seq-filter #'buffer-live-p (frame-parameter nil 'buffer-list)))

(defun my/workspace-buffer ()
  "Switch to a buffer of this workspace."
  (interactive)
  (let ((buffers (my/workspace-buffers)))
    (switch-to-buffer
     (read-buffer "Workspace buffer: " nil t
                  (lambda (candidate)
                    (memq (get-buffer (if (consp candidate) (car candidate) candidate))
                          buffers))))))

(setq desktop-dirname (my/var "desktop/")
      desktop-path (list desktop-dirname)
      desktop-base-file-name "session"
      desktop-base-lock-name "session.lock"
      desktop-save t
      desktop-load-locked-desktop t
      desktop-restore-eager 8              ; restore 8 buffers now, the rest when idle
      desktop-restore-frames t
      desktop-restore-in-current-display t
      desktop-restore-reuses-frames t
      desktop-auto-save-timeout nil)

(defun my/session-save ()
  "Save open files and workspaces.  Never asks anything."
  (interactive)
  (require 'desktop)
  (let ((inhibit-message (not (called-interactively-p 'any))))
    ;; desktop.el asks before overwriting a file that changed since it read it,
    ;; or one locked by a dead Emacs.  From a timer, or while a frameless
    ;; daemon is shutting down, a question hangs forever.  Answer yes.
    (cl-letf (((symbol-function 'yes-or-no-p) #'always)
              ((symbol-function 'y-or-n-p) #'always))
      (desktop-save desktop-dirname t))))

(defun my/session-load ()
  "Restore the last saved session."
  (interactive)
  (require 'desktop)
  (desktop-read desktop-dirname))

(defun my/session-autosave ()
  "Save the session if there is one worth saving (a frame with files open)."
  (when (and (seq-some #'display-graphic-p (frame-list))
             (seq-some #'buffer-file-name (buffer-list)))
    (ignore-errors (my/session-save))))

(run-with-timer 300 300 #'my/session-autosave)
(add-hook 'kill-emacs-hook #'my/session-autosave)

(my/leader "q s" '("Save session" . my/session-save)
           "q l" '("Restore last session" . my/session-load))

(require 'project)

(defvar my/project-roots
  '(("~/devdev/" . 1) ("~/sync/dev/arch_dev/" . 2) ("~/school/" . 1) ("~/" . 1))
  "Where to look for repos: (DIR . DEPTH).")

(defvar my/project-ignore-regexps
  '("\\`~/\\."                          ; dotdirs: ~/.emacs.d, ~/.nvm, ~/.cargo ...
    "\\`/tmp/" "\\`/nix/store/"
    "\\.stale-"                         ; ~/devdev/mervyn.stale-20261020
    "\\`~/hop.*test"                    ; claude-hop test repos
    "\\`~/devdev/\\'"                   ; pnpm workspace root, not a repo
    "/coolgit/" "/rustlings/" "/RustScan/" "/gatsby-starter"  ; other people's code
    "\\`~/\\(yay\\|alacritty\\|eww\\|papirus-icon-theme\\)/")
  "Project roots (abbreviated, e.g. ~/foo/) that never count as projects.")

(defvar my/claude-remote-host "thinkpad"
  "ssh host whose projects and Claude sessions are listed next to the local ones.")

(defun my/project-ignored-p (root)
  (let ((r (abbreviate-file-name (file-name-as-directory root))))
    (seq-some (lambda (re) (string-match-p re r)) my/project-ignore-regexps)))

(defun my/remote-project-p (root)
  (string-prefix-p (format "/ssh:%s:" my/claude-remote-host) root))

(defun my/project-root (&optional dir)
  "Root of the project containing DIR (default: here), or nil."
  (when-let* ((project (project-current nil (or dir default-directory))))
    (project-root project)))

(defun my/project-known ()
  "All known project roots."
  (project-known-project-roots))

(defun my/project--set (roots)
  "Make ROOTS the known projects and save the list."
  (setq project--list (mapcar #'list (delete-dups roots)))
  (project--write-project-list))

(defun my/claude-project-dirs ()
  "Existing dirs Claude Code sessions ran in (one cwd per ~/.claude/projects entry)."
  (let (dirs)
    (dolist (d (directory-files (expand-file-name "~/.claude/projects/") t "\\`-") dirs)
      (when-let* ((f (car (directory-files d t "\\.jsonl\\'"))))
        (with-temp-buffer
          (insert-file-contents f nil 0 65536)
          (when (re-search-forward "\"cwd\":\"\\([^\"]+\\)\"" nil t)
            (let ((cwd (file-name-as-directory (match-string 1))))
              (when (file-directory-p cwd) (push cwd dirs)))))))))

(defun my/project--repos-under (dir depth)
  "Git repo roots at most DEPTH levels below DIR."
  (let (found)
    (dolist (sub (directory-files dir t directory-files-no-dot-files-regexp t))
      (when (and (file-directory-p sub) (not (file-symlink-p sub)))
        (cond ((file-exists-p (expand-file-name ".git" sub))
               (push (abbreviate-file-name (file-name-as-directory sub)) found))
              ((> depth 1)
               (setq found (nconc (my/project--repos-under sub (1- depth)) found))))))
    found))

(defun my/projects-sync ()
  "Drop dead projects, discover repos under `my/project-roots', add Claude's repos."
  (interactive)
  (let* ((known (my/project-known))
         (before (length known))
         (remote (seq-filter #'my/remote-project-p known))
         ;; thinkpad roots are pruned by `my/remote-projects-sync', not a TRAMP stat each
         (local (seq-filter (lambda (root)
                              (and (not (file-remote-p root)) (file-directory-p root)))
                            known)))
    (pcase-dolist (`(,dir . ,depth) my/project-roots)
      (when (file-directory-p dir)
        (setq local (append local (my/project--repos-under (expand-file-name dir) depth)))))
    (dolist (dir (my/claude-project-dirs))
      ;; only repo roots: a session started in ~ or a subdir isn't a project
      (when (file-exists-p (expand-file-name ".git" dir))
        (push (abbreviate-file-name dir) local)))
    (my/project--set
     (append (seq-remove #'my/project-ignored-p
                         (mapcar (lambda (r) (abbreviate-file-name (file-name-as-directory r))) local))
             remote))
    (when (called-interactively-p 'any)
      (message "Projects: %d (was %d)" (length (my/project-known)) before))))

(defun my/project-claude-memory ()
  "Open this project's Claude memory index (~/.claude/projects/<root>/memory/MEMORY.md)."
  (interactive)
  (let* ((root (directory-file-name (expand-file-name (or (my/project-root) default-directory))))
         (dir (expand-file-name (concat (replace-regexp-in-string "[^A-Za-z0-9]" "-" root) "/memory/")
                                "~/.claude/projects/")))
    (make-directory dir t)
    (find-file (expand-file-name "MEMORY.md" dir))))

(defvar my/remote-projects-script "
for d in ~/*/ ~/devdev/*/ ~/BunderBuild/*/; do [ -d \"$d.git\" ] && echo \"R ${d%/}\"; done
for p in ~/.claude/projects/-*/; do
  f=$(ls \"$p\"*.jsonl 2>/dev/null | head -1); [ -n \"$f\" ] || continue
  cwd=$(head -c 65536 \"$f\" | grep -o '\"cwd\":\"[^\"]*\"' | head -1 | cut -d'\"' -f4)
  [ -d \"$cwd/.git\" ] || continue
  for j in \"$p\"*.jsonl; do b=${j##*/}; echo \"S $cwd ${b%.jsonl}\"; done
done"
  "Prints `R ROOT' per repo and `S ROOT SESSION-ID' per Claude session.")

(defvar my/remote-projects-hopped-file (my/var "projects-hopped.el"))
(defvar my/remote-projects-hopped nil "Known remote roots that claude-hop carried.")

(defun my/remote-projects--apply (out)
  "Replace the remote roots in the project list with those in OUT."
  (let ((prefix (format "/ssh:%s:" my/claude-remote-host))
        (hopped-ids (my/claude--hopped-ids))
        roots hopped)
    (dolist (line (split-string out "\n" t))
      (pcase-let* ((`(,kind ,dir ,id) (split-string line " "))
                   (local (file-name-as-directory (abbreviate-file-name dir))))
        (unless (or (string-prefix-p "/tmp/" local)
                    (seq-some (lambda (re) (string-match-p re local)) my/project-ignore-regexps))
          (let ((root (concat prefix local)))
            (cl-pushnew root roots :test #'equal)
            (when (and (equal kind "S") (gethash id hopped-ids))
              (cl-pushnew root hopped :test #'equal))))))
    (setq roots (nreverse roots)
          my/remote-projects-hopped hopped)
    (my/project--set (append (seq-remove #'my/remote-project-p (my/project-known)) roots))
    (with-temp-file my/remote-projects-hopped-file (prin1 hopped (current-buffer)))
    (message "Projects: %d on %s (%d hopped)" (length roots) my/claude-remote-host (length hopped))))

(defun my/remote-projects-sync ()
  "Refresh the `my/claude-remote-host' projects in the background."
  (interactive)
  (let* ((buf (generate-new-buffer " *remote-projects*"))
         (proc (make-process
                :name "remote-projects" :buffer buf :noquery t :connection-type 'pipe
                :command (list "ssh" "-o" "BatchMode=yes" "-o" "ConnectTimeout=5"
                               my/claude-remote-host "bash" "-s")
                :stderr (get-buffer-create " *remote-projects-err*")
                :sentinel (lambda (proc _event)
                            (unless (process-live-p proc)
                              (if (eql (process-exit-status proc) 0)
                                  (my/remote-projects--apply (with-current-buffer (process-buffer proc) (buffer-string)))
                                (message "Couldn't list projects on %s" my/claude-remote-host))
                              (kill-buffer (process-buffer proc)))))))
    (process-send-string proc (concat my/remote-projects-script "\n"))
    (process-send-eof proc)))

(when (file-readable-p my/remote-projects-hopped-file)
  (setq my/remote-projects-hopped
        (with-temp-buffer (insert-file-contents my/remote-projects-hopped-file) (read (current-buffer)))))
(run-with-idle-timer 5 nil #'my/projects-sync)
(run-with-idle-timer 6 nil #'my/remote-projects-sync)

(defun my/project-group (root)
  (cond ((not (my/remote-project-p root)) "Here")
        ((member root my/remote-projects-hopped) (concat my/claude-remote-host " · hopped"))
        (t my/claude-remote-host)))

(defun my/project-name (root)
  (file-name-nondirectory (directory-file-name root)))

(defun my/project-switch (root)
  "Open project ROOT in its own workspace."
  (interactive
   (let* ((order (list "Here" (concat my/claude-remote-host " · hopped") my/claude-remote-host))
          (projects (cl-stable-sort (copy-sequence (my/project-known)) #'<
                                    :key (lambda (p) (cl-position (my/project-group p) order :test #'equal)))))
     (unless projects (user-error "No known projects; SPC p y finds them"))
     (list (completing-read
            "Switch to project: "
            (lambda (str pred action)
              (if (eq action 'metadata)
                  `(metadata (category . project-file)
                             (display-sort-function . identity)
                             (group-function
                              . ,(lambda (cand transform)
                                   (if transform
                                       (if (my/remote-project-p cand) (file-local-name cand) cand)
                                     (my/project-group cand)))))
                (complete-with-action action projects str pred)))
            nil t))))
  (let ((name (my/project-name root)))
    (if (member name (my/workspace-names))
        (my/workspace-switch name)
      (my/workspace-new name)
      (let ((default-directory root))
        (project-find-file)))))

(defun my/project-kill-buffers ()
  "Kill the project's buffers and close its workspace."
  (interactive)
  (project-kill-buffers t)
  (when (cdr (tab-bar-tabs)) (tab-bar-close-tab)))

(setq project-switch-commands #'project-find-file
      project-vc-extra-root-markers '(".project"))

(my/leader
 "p" "project"
 "p p" '("Switch project" . my/project-switch)
 "p f" '("Find file" . project-find-file)
 "p b" '("Buffers" . project-switch-to-buffer)
 "p d" '("Directory" . project-dired)
 "p s" '("Search" . consult-ripgrep)
 "p c" '("Compile" . project-compile)
 "p k" '("Kill buffers" . my/project-kill-buffers)
 "p a" '("Add project" . project-remember-projects-under)
 "p x" '("Forget project" . project-forget-project)
 "p M" '("Claude memory" . my/project-claude-memory)
 "p y" '("Sync projects (+Claude)" . my/projects-sync)
 "p Y" '("Sync thinkpad projects" . my/remote-projects-sync))

(use-package dired
  :defer t
  :init
  (setq dired-listing-switches "-Ahl --group-directories-first"
        dired-kill-when-opening-new-dired-buffer t   ; one dired buffer, not one per directory visited
        dired-recursive-copies 'always
        dired-recursive-deletes 'always
        dired-auto-revert-buffer t
        dired-dwim-target t
        dired-mouse-drag-files t
        delete-by-moving-to-trash t
        wdired-allow-to-change-permissions t
        wdired-create-parent-directories t)
  :hook (dired-mode . dired-hide-details-mode)
  :config
  (my/local dired-mode-map
            "w" '("Edit names (wdired)" . wdired-change-to-wdired-mode)))

(with-eval-after-load 'evil
  (evil-define-key* 'normal 'global "-" #'dired-jump))
(my/leader "o -" '("Directory of this file" . dired-jump))

(use-package dwim-shell-command
  :ensure t
  :commands (dwim-shell-command dwim-shell-command-on-marked-files)
  :init
  (keymap-global-set "<remap> <shell-command>" #'dwim-shell-command)
  (with-eval-after-load 'dired
    (keymap-set dired-mode-map "<remap> <dired-do-async-shell-command>" #'dwim-shell-command)
    (keymap-set dired-mode-map "<remap> <dired-do-shell-command>" #'dwim-shell-command)
    (keymap-set dired-mode-map "<remap> <dired-smart-shell-command>" #'dwim-shell-command))
  :config
  (require 'dwim-shell-commands)
  (setq dwim-shell-commands-git-clone-dirs '("~/devdev" "~/Downloads")))
(my/leader "!" '("Shell command on file(s)" . dwim-shell-command))

(use-package transient
  :ensure t
  :defer t)

(use-package magit
  :ensure t
  :commands (magit-status magit-blame-addition magit-log-buffer-file magit-log-current
             magit-file-dispatch magit-dispatch magit-diff-buffer-file magit-clone)
  :init
  (setq magit-display-buffer-function #'magit-display-buffer-fullframe-status-v1
        magit-bury-buffer-function #'magit-restore-window-configuration
        magit-diff-refine-hunk t                 ; word-level highlights inside the current hunk
        magit-save-repository-buffers 'dontask
        magit-no-confirm '(stage-all-changes unstage-all-changes)))

(use-package diff-hl
  :ensure t
  :hook ((elpaca-after-init . global-diff-hl-mode)
         (dired-mode . diff-hl-dired-mode-unless-remote))
  :init
  (setq diff-hl-draw-borders nil
        diff-hl-disable-on-remote t)
  :config
  (diff-hl-flydiff-mode 1)                       ; update while typing, not only on save
  (with-eval-after-load 'magit
    (add-hook 'magit-post-refresh-hook #'diff-hl-magit-post-refresh))
  (evil-define-key* 'normal 'global
    "]h" #'diff-hl-next-hunk
    "[h" #'diff-hl-previous-hunk))

(my/leader
 "g" "git"
 "g g" '("Status" . magit-status)
 "g b" '("Blame" . magit-blame-addition)
 "g l" '("Log (this file)" . magit-log-buffer-file)
 "g L" '("Log (branch)" . magit-log-current)
 "g d" '("Diff (this file)" . magit-diff-buffer-file)
 "g f" '("File actions" . magit-file-dispatch)
 "g c" '("Clone" . magit-clone)
 "g s" '("Stage hunk" . diff-hl-stage-current-hunk)
 "g r" '("Revert hunk" . diff-hl-revert-hunk)
 "g p" '("Show hunk" . diff-hl-show-hunk))

(defun my/vterm-setup ()
  (setq-local truncate-lines nil
              scroll-margin 0)
  (display-line-numbers-mode -1))

(use-package vterm
  :ensure t
  :commands (vterm vterm-other-window)
  :init
  (setq vterm-min-window-width 10
        vterm-max-scrollback 50000
        vterm-kill-buffer-on-exit t
        vterm-always-compile-module t)       ; build the native module without asking
  :hook (vterm-mode . my/vterm-setup)
  :config
  (keymap-set vterm-mode-map "C-<escape>" #'vterm-send-escape))

(with-eval-after-load 'term
  (keymap-set term-raw-map "C-<escape>"
              (lambda () (interactive) (term-send-raw-string "\e"))))

(defun my/vterm-here (&optional here)
  "A new terminal in this window, in the project root.  With prefix, in this directory."
  (interactive "P")
  (let ((default-directory (or (and (not here) (my/project-root)) default-directory)))
    (vterm (generate-new-buffer-name "*vterm*"))))

(defun my/vterm-toggle ()
  "Show or hide this project's terminal at the bottom of the frame."
  (interactive)
  (let* ((root (or (my/project-root) default-directory))
         (name (format "*vterm-popup:%s*" (my/project-name root)))
         (window (get-buffer-window name)))
    (cond (window (delete-window window))
          ((get-buffer name) (pop-to-buffer name))
          (t (let ((default-directory root)
                   (display-buffer-overriding-action '(my/popup--display
                                                       (direction . bottom) (window . root)
                                                       (window-height . 0.3) (my/select . t))))
               (vterm name))))))

(defun my/drop-terminal ()
  "Toggle a window at the top attached to tmux session \"drop\" (shared with sway's Super+`)."
  (interactive)
  (let ((window (get-buffer-window "*drop*")))
    (cond (window (delete-window window))
          ((get-buffer "*drop*") (pop-to-buffer "*drop*"))
          (t (let ((vterm-shell "tmux new-session -A -s drop"))
               (vterm "*drop*"))))))

(my/popup "\\`\\*vterm-popup:" :side 'bottom :size 0.3)
(my/popup "\\`\\*drop\\*\\'" :side 'top :size 0.4)

(my/leader
 "o" "open"
 "o T" '("Terminal here" . my/vterm-here)
 "o t" '("Terminal (toggle)" . my/vterm-toggle)
 "o ~" '("Drop-down terminal (tmux drop)" . my/drop-terminal))

(setq treesit-enabled-modes t
      treesit-auto-install-grammar 'always
      treesit-font-lock-level 3)

(setq eglot-autoshutdown t                    ; stop the server when its last buffer closes
      eglot-events-buffer-config '(:size 0)   ; don't log every message; it is megabytes
      eglot-sync-connect nil
      eldoc-echo-area-use-multiline-p nil
      flymake-show-diagnostics-at-end-of-line nil
      compilation-scroll-output 'first-error
      compilation-ask-about-save nil)

(add-hook 'compilation-filter-hook #'ansi-color-compilation-filter)

(my/leader
 "c" "code"
 "c e" '("Start language server" . eglot)
 "c E" '("Stop language server" . eglot-shutdown)
 "c a" '("Code action" . eglot-code-actions)
 "c r" '("Rename symbol" . eglot-rename)
 "c f" '("Format" . eglot-format)
 "c d" '("Definition" . xref-find-definitions)
 "c D" '("References" . xref-find-references)
 "c k" '("Documentation" . my/lookup-doc)
 "c x" '("Diagnostics" . consult-flymake)
 "c c" '("Compile" . compile)
 "c C" '("Recompile" . recompile))

(use-package markdown-mode
  :ensure t
  :mode (("README\\.md\\'" . gfm-mode) ("\\.md\\'" . gfm-mode))
  :init
  (setq markdown-fontify-code-blocks-natively t
        markdown-hide-markup t
        markdown-hide-urls t
        markdown-header-scaling t
        markdown-command "pandoc")
  :hook ((markdown-mode . my/prose)
         (markdown-mode . olivetti-mode)))

(use-package nix-mode
  :ensure t
  :mode "\\.nix\\'")

(my/local emacs-lisp-mode-map
          "e" '("Eval last form" . eval-last-sexp)
          "b" '("Eval buffer" . eval-buffer)
          "d" '("Eval defun" . eval-defun)
          "r" '("Eval region" . eval-region)
          "m" '("Expand macro" . pp-macroexpand-last-sexp))
(my/leader "o r" '("Elisp REPL" . ielm))

(use-package pdf-tools
  :ensure t
  :mode ("\\.pdf\\'" . pdf-view-mode)
  :magic ("%PDF" . pdf-view-mode)
  :init
  (setq pdf-view-display-size 'fit-width
        pdf-view-use-scaling t
        pdf-annot-activate-created-annotations t)   ; a new note opens for typing straight away
  :config
  ;; Build the helper without asking, and never try to install system
  ;; packages for it (that path runs sudo and waits for a password).
  (pdf-tools-install :no-query :skip-dependencies))

(use-package link-hint
  :ensure t
  :commands (link-hint-open-link link-hint-copy-link)
  :init
  (with-eval-after-load 'evil
    (evil-define-key* '(normal motion) 'global "gl" #'link-hint-open-link))
  (my/leader "L" '("Copy a link (hints)" . link-hint-copy-link)))

(use-package avy
  :ensure t
  :commands (avy-goto-char-timer avy-goto-line)
  :init
  (setq avy-keys '(?a ?s ?d ?f ?g ?h ?j ?k ?l)
        avy-timeout-seconds 0.3            ; policy: long enough to type two letters
        avy-all-windows t
        avy-background t
        avy-style 'at-full)
  (evil-define-key* '(normal visual motion) 'global
    "gs" #'avy-goto-char-timer
    "gS" #'avy-goto-line)
  :config
  (defun my/avy-action-embark (point)
    "Act on the thing at POINT with embark, then come back."
    (unwind-protect
        (save-excursion (goto-char point) (embark-act))
      (select-window (cdr (ring-ref avy-ring 0))))
    t)
  (setf (alist-get ?. avy-dispatch-alist) #'my/avy-action-embark)
  (my/faces
    `(avy-lead-face :foreground ,(my/color 'bg) :background ,(my/color 'orange) :weight bold)
    `(avy-lead-face-0 :foreground ,(my/color 'bg) :background ,(my/color 'blue) :weight bold)
    `(avy-lead-face-1 :foreground ,(my/color 'bg) :background ,(my/color 'base5) :weight bold)
    `(avy-lead-face-2 :foreground ,(my/color 'bg) :background ,(my/color 'teal) :weight bold)
    `(avy-background-face :foreground ,(my/color 'base4))))

(setq ispell-program-name "hunspell"
      ispell-dictionary "en_US"
      ispell-silently-savep t
      ispell-personal-dictionary (my/var "hunspell-personal"))
(my/leader "t s" '("Spell check" . flyspell-mode))

(elpaca-wait)
(require 'transient)

(setenv "CLAUDE_CODE_DISABLE_ALTERNATE_SCREEN" "1")

(autoload 'claude-latex-pretty-mode "claude-latex-pretty" nil t)

(use-package shell-maker
  :ensure (:host github :repo "xenodium/shell-maker"
           :ref "dcc05a8cf24eb62f2f611fd2d009a161fada5f6e")
  :defer t
  :init (setq shell-maker-root-path my/var-dir))   ; prompt history goes under var/, not the config root

(use-package acp
  :ensure (:host github :repo "xenodium/acp.el"
           :ref "5b3abb2956d16f39ed76bc53fe31d3c2ee7fecfd")
  :defer t)

;; eschulte's web-server, not skeeto's simple-httpd (whose repo is also
;; called emacs-web-server).  Without it the MCP tools silently never load.
(use-package web-server
  :ensure (:host github :repo "eschulte/emacs-web-server"
           :ref "6357a1c2d1718778503f7ee0909585094117525b")
  :defer t)

(use-package claude-code-ide
  :ensure (:host github :repo "manzaltu/claude-code-ide.el"
           :ref "50a3d55262805d7207889ed429ff30da96fbf68b")
  :commands (claude-code-ide claude-code-ide-menu claude-code-ide-toggle
             claude-code-ide-continue claude-code-ide-resume claude-code-ide-stop
             claude-code-ide-send-prompt claude-code-ide-insert-at-mentioned
             claude-code-ide-switch-to-buffer claude-code-ide-list-sessions)
  :init
  (setq claude-code-ide-terminal-backend 'vterm
        claude-code-ide-window-width 100)
  :config
  (claude-code-ide-emacs-tools-setup)
  (my/claude-register-tools))

(defun my/claude-buffer-p (buf)
  (eq (buffer-local-value 'major-mode buf) 'agent-shell-mode))

(defun my/claude-buffers ()
  "Live Claude sessions (agent-shell buffers)."
  (seq-filter #'my/claude-buffer-p (buffer-list)))

(defun my/claude-shell ()
  "The session to send to: this project's, else the most recent one."
  (or (and (fboundp 'agent-shell--current-shell) (agent-shell--current-shell))
      (and (fboundp 'agent-shell-project-buffers) (car (agent-shell-project-buffers)))
      (car (my/claude-buffers))
      (user-error "No Claude session; start one with SPC j j")))

(defun my/claude-send (text)
  "Submit TEXT as a prompt to `my/claude-shell'."
  (agent-shell-insert :text text :submit t :shell-buffer (my/claude-shell)))

(defun my/claude-prompt (text)
  "Read a prompt in the minibuffer and send it."
  (interactive "sClaude: ")
  (my/claude-send text))

(defun my/claude-switch ()
  "Pick a Claude session."
  (interactive)
  (pop-to-buffer
   (completing-read "Session: " (mapcar #'buffer-name (my/claude-buffers)) nil t)))

(defun my/claude--buffer-for (dir)
  (seq-find (lambda (b)
              (equal (file-name-as-directory
                      (expand-file-name (buffer-local-value 'default-directory b)))
                     dir))
            (my/claude-buffers)))

(defun my/claude--diagnostic-at-point ()
  (let ((msgs (and (bound-and-true-p flymake-mode)
                   (mapcar #'flymake-diagnostic-text
                           (flymake-diagnostics (point))))))
    (when msgs (string-join msgs "\n"))))

(defun my/claude-send-error ()
  "Ask Claude to fix the diagnostic at point."
  (interactive)
  (let ((err (or (my/claude--diagnostic-at-point)
                 (user-error "No diagnostic at point"))))
    (my/claude-send
     (format "Fix this error at %s:%d: %s"
             (file-relative-name buffer-file-name) (line-number-at-pos) err))))

(defun my/claude-review-diff ()
  "Ask Claude to review uncommitted changes (this file, or the repo from magit)."
  (interactive)
  (my/claude-send
   (if (and buffer-file-name (not (derived-mode-p 'magit-mode)))
       (format "Review my uncommitted changes to %s (git diff). Point out bugs only."
               (file-relative-name buffer-file-name))
     "Review my uncommitted changes in this repo (git diff HEAD). Point out bugs only.")))

(defun my/claude-explain (beg end)
  "Ask Claude to explain the selected code."
  (interactive "r")
  (my/claude-send
   (format "Explain this code from %s:%d:\n\n```\n%s\n```"
           (if buffer-file-name (file-relative-name buffer-file-name) (buffer-name))
           (line-number-at-pos beg)
           (buffer-substring-no-properties beg end))))

(defun my/claude-commit-message ()
  "Draft a commit message for the staged diff with `claude -p', inserted at top."
  (interactive)
  (let ((diff (shell-command-to-string
               "git diff --cached --stat; echo; git diff --cached | head -c 60000"))
        (buf (current-buffer))
        (out (generate-new-buffer " *claude-commit*")))
    (when (string-blank-p diff) (user-error "Nothing staged"))
    (message "Claude is drafting a commit message...")
    (let ((proc (make-process
                 :name "claude-commit" :buffer out :connection-type 'pipe
                 :stderr (get-buffer-create " *claude-commit-err*")
                 :command '("claude" "-p" "--model" "haiku"
                            "Write a git commit message for this diff: imperative subject line under 72 chars, then a blank line and a short body only if the change needs explaining. Output only the message.")
                 :sentinel
                 (lambda (p _)
                   (when (memq (process-status p) '(exit signal))
                     (let ((msg (string-trim (with-current-buffer out (buffer-string)))))
                       (kill-buffer out)
                       (if (or (/= (process-exit-status p) 0) (string-empty-p msg))
                           (message "claude -p failed; see buffer \" *claude-commit-err*\"")
                         (when (buffer-live-p buf)
                           (with-current-buffer buf
                             (goto-char (point-min))
                             (insert msg "\n")
                             (goto-char (point-min))
                             (message "Inserted Claude's draft"))))))))))
      (process-send-string proc diff)
      (process-send-eof proc))))

(with-eval-after-load 'git-commit
  (keymap-set git-commit-mode-map "C-c C-g" #'my/claude-commit-message))

(defvar my/claude-status nil "Alist of (DIR . STATE) from Claude Code hooks.")
(defvar my/claude-status-hook nil "Run whenever a session changes state.")

(defun my/claude-hook (state dir &optional _session-id)
  "Entry point for ~/.local/bin/claude-emacs-hook."
  (let ((dir (file-name-as-directory (expand-file-name dir))))
    (setf (alist-get dir my/claude-status nil 'remove #'equal)
          (unless (equal state "end") (intern state)))
    (when (and (equal state "waiting") (my/claude--buffer-for dir))
      (message "Claude needs you in %s" (abbreviate-file-name dir)))
    (force-mode-line-update t)
    (run-hooks 'my/claude-status-hook)))

(defun my/claude-mode-line ()
  (let (parts)
    (pcase-dolist (`(,dir . ,state) my/claude-status)
      (when (my/claude--buffer-for dir)
        (push (propertize
               (format " %s%s" (pcase state ('waiting "●") ('done "✓") (_ "…"))
                       (file-name-nondirectory (directory-file-name dir)))
               'face (pcase state ('waiting 'error) ('done 'success) (_ 'shadow)))
              parts)))
    (when parts (concat " ✻" (apply #'concat parts) " "))))

(defun my/claude-jump-waiting ()
  "Jump to the Claude session that needs you (or just finished)."
  (interactive)
  (let ((hit (or (rassq 'waiting my/claude-status) (rassq 'done my/claude-status))))
    (if-let* ((buf (and hit (my/claude--buffer-for (car hit)))))
        (pop-to-buffer buf)
      (message "No Claude session waiting"))))

(defun my/claude-clear-done (&rest _)
  "Selecting a finished session's window clears its ✓."
  (when-let* ((dir (and (my/claude-buffer-p (current-buffer))
                        (file-name-as-directory (expand-file-name default-directory))))
              (cell (assoc dir my/claude-status)))
    (when (eq (cdr cell) 'done)
      (setf (alist-get dir my/claude-status nil 'remove #'equal) nil)
      (force-mode-line-update t))))
(add-hook 'window-selection-change-functions #'my/claude-clear-done)


(add-to-list 'my/mode-line-segments #'my/claude-mode-line)

(defun my/claude-tool-open-file (file_path line)
  "Show FILE_PATH at LINE to the user in a non-Claude window."
  (claude-code-ide-mcp-server-with-session-context nil
    (let ((buf (find-file-noselect (expand-file-name file_path))))
      (save-selected-window
        (let ((win (or (seq-find (lambda (w)
                                   (not (my/claude-buffer-p (window-buffer w))))
                                 (window-list))
                       (selected-window))))
          (set-window-buffer win buf)
          (with-selected-window win
            (when line (goto-char (point-min)) (forward-line (1- line)))
            (recenter)
            (pulse-momentary-highlight-one-line (point)))))
      (format "Showing %s%s" file_path (if line (format ":%s" line) "")))))

(defun my/claude-tool-list-buffers ()
  (mapconcat (lambda (b)
               (format "%s\t%s\t%s" (buffer-name b)
                       (buffer-local-value 'major-mode b)
                       (or (buffer-file-name b) "")))
             (seq-remove (lambda (b) (string-prefix-p " " (buffer-name b)))
                         (buffer-list))
             "\n"))

(defun my/claude-tool-buffer-text (buffer_name max_chars)
  (let ((buf (or (get-buffer buffer_name)
                 (error "No buffer named %s" buffer_name)))
        (n (or max_chars 8000)))
    (with-current-buffer buf
      (buffer-substring-no-properties (max (point-min) (- (point-max) n)) (point-max)))))

(defun my/claude-tool-org-add-todo (title notes scheduled)
  (let ((file (expand-file-name "inbox.org" org-directory)))
    (with-current-buffer (find-file-noselect file)
      (goto-char (point-max))
      (unless (bolp) (insert "\n"))
      (insert "* TODO " title "\n")
      (when (and scheduled (not (string-empty-p scheduled)))
        (insert "SCHEDULED: <" scheduled ">\n"))
      (when (and notes (not (string-empty-p notes))) (insert notes "\n"))
      (save-buffer))
    (format "Added TODO to %s" (abbreviate-file-name file))))

(defun my/claude-tool-org-agenda (days)
  (require 'org-agenda)
  (save-window-excursion
    (let ((org-agenda-sticky nil)
          (org-agenda-buffer-name "*claude-agenda*"))
      (org-agenda-list nil nil (or days 7))
      (with-current-buffer org-agenda-buffer-name
        (prog1 (buffer-substring-no-properties (point-min) (point-max))
          (kill-buffer))))))

(defun my/claude-register-tools ()
  (claude-code-ide-make-tool
   :function #'my/claude-tool-open-file
   :name "emacs_show_location"
   :description "Open a file at a line in the user's Emacs (in a window next to Claude) so they can see what you're talking about."
   :args '((:name "file_path" :type string :description "Path, absolute or project-relative")
           (:name "line" :type integer :description "1-based line" :optional t)))
  (claude-code-ide-make-tool
   :function #'my/claude-tool-list-buffers
   :name "emacs_list_buffers"
   :description "List open Emacs buffers (name, major mode, file). Includes REPLs, compilation, test and terminal buffers."
   :args nil)
  (claude-code-ide-make-tool
   :function #'my/claude-tool-buffer-text
   :name "emacs_buffer_text"
   :description "Read the tail of any Emacs buffer, e.g. *compilation*, *Messages*, a REPL or test output."
   :args '((:name "buffer_name" :type string :description "Exact buffer name")
           (:name "max_chars" :type integer :description "How much of the end to return (default 8000)" :optional t)))
  (claude-code-ide-make-tool
   :function #'my/claude-tool-org-add-todo
   :name "org_add_todo"
   :description "Add a TODO to the user's org inbox (~/org/inbox.org). Use for follow-ups the user should do later."
   :args '((:name "title" :type string :description "One-line task")
           (:name "notes" :type string :description "Optional body text" :optional t)
           (:name "scheduled" :type string :description "Optional date YYYY-MM-DD" :optional t)))
  (claude-code-ide-make-tool
   :function #'my/claude-tool-org-agenda
   :name "org_agenda"
   :description "Return the user's org agenda (scheduled items and deadlines) as text."
   :args '((:name "days" :type integer :description "Days to show (default 7)" :optional t))))

;; Transcripts: agent-shell appends every streamed chunk with write-region.
;; For a /ssh:thinkpad: session that's a TRAMP round trip per chunk (slow, and
;; "Copying ... tramp.XXXX.md...done" spam), so remote sessions write locally
;; under ~/.cache/agent-shell/transcripts/<host>/<dir>/.  The real history is
;; in ~/.claude/projects on the remote side anyway.
(defun my/agent-shell-transcript-path ()
  (if-let* ((remote (file-remote-p default-directory)))
      (expand-file-name
       (format-time-string "%F-%H-%M-%S.md")
       (expand-file-name
        (concat (or (file-remote-p default-directory 'host) "remote") "/"
                (file-name-nondirectory
                 (directory-file-name (file-remote-p default-directory 'localname))))
        (my/var "agent-shell/transcripts/")))
    (agent-shell--default-transcript-file-path)))

(use-package agent-shell
  :ensure (:host github :repo "xenodium/agent-shell"
           :ref "ee760a022f8b8a0b3126c692460094451efc1605")
  :commands (agent-shell agent-shell-anthropic-start-claude-code agent-shell-toggle
             agent-shell-insert agent-shell-send-dwim agent-shell-interrupt
             agent-shell-help-menu agent-shell-prompt-compose)
  :init
  (setq agent-shell-session-strategy 'new           ; SPC j c continues, SPC j r picks
        agent-shell-header-style 'text
        agent-shell-show-welcome-message nil
        agent-shell-show-cost-indicator t
        agent-shell-session-restore-verbosity 'full  ; resumed sessions replay their history
        agent-shell-anthropic-default-session-mode-id "auto"  ; like terminal Claude Code
        agent-shell-tool-use-expand-by-default nil
        agent-shell-thought-process-expand-by-default nil
        agent-shell-busy-indicator-frames '("◐" "◓" "◑" "◒")
        agent-shell-prompt-busy-frames '("◐" "◓" "◑" "◒")
        agent-shell-thought-process-icon "✶"
        agent-shell-transcript-file-path-function #'my/agent-shell-transcript-path
        agent-shell-chat-label-function #'my/agent-shell-label
        ;; Open beside the code, like claude-code-ide's side window did
        agent-shell-display-action
        '((display-buffer-reuse-window display-buffer-in-direction)
          (direction . right) (window-width . 0.45))
        ;; Links Claude prints open in the other window, not over the chat
        agent-shell-file-display-action
        '((display-buffer-reuse-window display-buffer-use-some-window)
          (inhibit-same-window . t)))
  :config
  ;; SDK mode leaves Claude's todo/task tools off; with them on, its
  ;; checklist arrives as an ACP plan and renders as a live "Plan" block.
  (setq agent-shell-anthropic-claude-environment
        (agent-shell-make-environment-variables "CLAUDE_CODE_ENABLE_TODO_TOOLS" "1"))
  ;; Claude's question surveys (AskUserQuestion: checkboxes, radios, an
  ;; "Other:" field, Submit/Decline) need the client to render forms; the
  ;; adapter drops the tool otherwise.  agent-shell's renderer is still
  ;; behind this experimental flag.  RET / click on an option toggles it.
  (setq agent-shell-elicitation--experimental-feature-enabled t)
  (add-hook 'agent-shell-mode-hook #'my/agent-shell-org-look)
  (add-hook 'agent-shell-mode-hook #'my/agent-shell-emacs-tools)
  (add-hook 'agent-shell-mode-hook #'my/agent-shell-track-status)
  (add-hook 'agent-shell-mode-hook #'claude-latex-pretty-mode)
  ;; RET sends the prompt in insert state too, as in a terminal Claude Code.
  ;; Newer evil-collection makes insert-state RET a newline; S-RET is the newline.
  (with-eval-after-load 'evil-collection-agent-shell
    (evil-define-key* 'insert agent-shell-mode-map
      (kbd "RET") #'agent-shell-submit
      (kbd "<return>") #'agent-shell-submit
      (kbd "S-<return>") #'newline
      (kbd "M-<return>") #'newline)))

(defface agent-shell-chat-bar nil "Rest of a chat label bar, after the name.")

(defun my/agent-shell-label (label)
  "Chat labels as a compact one-line bar across the text column, like the header."
  (let ((me (eq (map-elt label :role) 'user)))
    ;; The bar is a stretch space to the right edge, so it follows the window
    ;; as it resizes.  Having a `display' property makes
    ;; agent-shell draw the label as a before-string, where it is honoured.
    (concat (propertize (concat " " (if me "Max" (map-elt label :text)) " ")
                        'face (if me 'agent-shell-chat-me-label 'agent-shell-chat-agent-label))
            (propertize " " 'face 'agent-shell-chat-bar
                        'display '(space :align-to (- right 1))))))

(defvar my/agent-shell-fixed-faces
  '(agent-shell-markdown-source-block agent-shell-markdown-source-block-language
    agent-shell-markdown-inline-code agent-shell-markdown-table
    agent-shell-markdown-table-border agent-shell-markdown-table-header
    agent-shell-markdown-table-zebra agent-shell-diff-changes-label
    agent-shell-input agent-shell-prompt)
  "Faces that stay monospaced in a session: code, tables, diffs, what you type.")

(defun my/agent-shell-org-look ()
  (my/prose)
  (apply #'my/keep-fixed my/agent-shell-fixed-faces)
  ;; Zoomed in (C-=), the prompt line can sit half below the window edge;
  ;; this makes redisplay scroll it fully into view.
  (setq-local make-cursor-line-fully-visible t))

(my/faces
  ;; Flat surfaces, bone text, orange is the one accent: Claude's name.
  `(agent-shell-chat-me-label :inherit fixed-pitch :weight bold :inverse-video nil :box nil
    :foreground ,(my/color 'fg) :background ,(my/color 'base2))
  `(agent-shell-chat-agent-label :inherit fixed-pitch :weight bold :inverse-video nil :box nil
    :foreground ,(my/color 'orange) :background ,(my/color 'base2))
  `(agent-shell-chat-bar :inherit fixed-pitch :background ,(my/color 'base1))
  `(agent-shell-markdown-inline-code
    :inherit (fixed-pitch org-code) :background ,(my/color 'bg-alt))
  `(agent-shell-markdown-source-block
    :inherit (fixed-pitch org-block) :foreground unspecified :extend t)
  '(agent-shell-markdown-blockquote :inherit org-quote)
  '(agent-shell-markdown-list-marker :inherit org-list-dt)
  '(agent-shell-markdown-link :inherit org-link)
  `(agent-shell-prompt :foreground ,(my/color 'green) :weight bold))

;; Welcome listings (capabilities, models, modes, options, /commands) are
;; still in agent-shell's state for completion and SPC j m; just not drawn.
;; Notices (errors) and the "starting" status still show.
(defvar my/agent-shell-hidden-blocks
  '("agent_capabilities" "available_commands_update" "available_config_options"
    "available_models" "available_modes"))

(defun my/agent-shell-skip-welcome (fn &rest args)
  (unless (member (plist-get args :block-id) my/agent-shell-hidden-blocks)
    (apply fn args)))
(advice-add 'agent-shell--update-bootstrapping-fragment :around #'my/agent-shell-skip-welcome)

;; `---' draws a 12-column stub; make it a hairline across the text column.
;; A stretch space (not a padded string) so it resizes with the window.
(defface agent-shell-markdown-rule nil "Horizontal rule (---) in agent-shell.")

(defconst my/agent-shell-rule-display '(space :align-to (- right 1)))

(cl-defun my/agent-shell-style-dividers (&key avoid-ranges)
  (let ((case-fold-search nil))
    (goto-char (point-min))
    (while (re-search-forward
            (rx bol (zero-or-more blank)
                (or (seq "***" (zero-or-more "*"))
                    (seq "---" (zero-or-more "-"))
                    (seq "___" (zero-or-more "_")))
                (zero-or-more blank) eol)
            nil t)
      (let* ((start (match-beginning 0)) (end (match-end 0))
             (avoid (agent-shell-markdown-in-avoid-range-p start end avoid-ranges)))
        (if avoid
            (goto-char (cdr avoid))
          (add-text-properties
           start end
           (list 'display my/agent-shell-rule-display
                 'face 'agent-shell-markdown-rule
                 'agent-shell-markdown-frozen t
                 'rear-nonsticky '(display face agent-shell-markdown-frozen))))))))
(advice-add 'agent-shell-markdown--style-dividers :override #'my/agent-shell-style-dividers)

(my/faces
  `(agent-shell-markdown-rule :inherit fixed-pitch :height 0.5
    :underline (:color ,(my/color 'base3) :position t))
  ;; Tool calls, "Ran N tool calls", Plan/Thinking headers: metadata, not content
  `(agent-shell-section-heading :inherit fixed-pitch :foreground ,(my/color 'base5) :weight normal)
  `(agent-shell-section-annotation :inherit fixed-pitch :foreground ,(my/color 'base4) :slant normal)
  `(agent-shell-secondary :inherit fixed-pitch :foreground ,(my/color 'base5))
  `(agent-shell-thought-body :inherit fixed-pitch :foreground ,(my/color 'base5) :slant italic))

(defvar my/claude-local-commands
  '(("/usage" . my/claude-cmd-usage)
    ("/todos" . my/claude-cmd-todos))
  "Prompts handled in Emacs instead of being sent to Claude.")

(defun my/claude--local-command (fn &rest args)
  (if-let* ((input (and (derived-mode-p 'agent-shell-mode)
                        (not (shell-maker-busy))
                        (agent-shell--prompt-input)))
            (cmd (alist-get (string-trim input) my/claude-local-commands nil nil #'equal)))
      (progn (agent-shell--clear-prompt-input)
             (funcall cmd))
    (apply fn args)))
(advice-add 'agent-shell-submit :around #'my/claude--local-command)

(defun my/claude--show (label body)
  "Show BODY (markdown) under LABEL above the prompt, like agent output."
  (agent-shell--update-fragment
   :state agent-shell--state
   :block-id (format "local-%s-%s" label (float-time))
   :label-left (propertize label 'font-lock-face 'agent-shell-section-heading)
   :body body
   :expanded t
   :above-last-prompt t))

(defun my/claude--usage-markdown (out)
  "Turn `claude -p /usage' text into bars plus the breakdown."
  (let (bars rest)
    (dolist (line (split-string out "\n"))
      (if (string-match "^\\(Current [^:]+\\): \\([0-9]+\\)% used · resets \\(.*\\)$" line)
          (let* ((pct (string-to-number (match-string 2 line)))
                 (n (round (* 20 (/ pct 100.0)))))
            (push (format "- **%s** `%s%s` %d%% · resets %s"
                          (match-string 1 line)
                          (make-string n ?█) (make-string (- 20 n) ?░)
                          pct (match-string 3 line))
                  bars))
        (when bars (push line rest))))
    (concat (string-join (nreverse bars) "\n")
            "\n\n```\n" (string-trim (string-join (nreverse rest) "\n")) "\n```\n")))

(defun my/claude-cmd-usage ()
  (let ((buf (current-buffer))
        (out (generate-new-buffer " *claude-usage*")))
    (message "Fetching usage...")
    (make-process
     :name "claude-usage" :buffer out :connection-type 'pipe
     :command '("claude" "-p" "/usage" "--no-session-persistence")
     :sentinel
     (lambda (p _)
       (when (memq (process-status p) '(exit signal))
         (let ((text (with-current-buffer out (buffer-string))))
           (kill-buffer out)
           (when (buffer-live-p buf)
             (with-current-buffer buf
               (my/claude--show "Usage"
                                (if (zerop (process-exit-status p))
                                    (my/claude--usage-markdown text)
                                  (concat "`claude -p /usage` failed:\n\n" text)))
               (message nil)))))))))

(defun my/claude-cmd-todos ()
  (let ((pos (save-excursion
               (goto-char (point-max))
               (re-search-backward "^[▼▶] Plan$" nil t))))
    (cond ((not pos) (message "No checklist in this session yet"))
          ((get-buffer-window) (with-selected-window (get-buffer-window)
                                 (goto-char pos) (recenter 0)))
          (t (goto-char pos)))))

(defun my/claude--state ()
  (buffer-local-value 'agent-shell--state (my/claude-shell)))

(defun my/claude--model-label (id name)
  (let ((cur (ignore-errors (agent-shell--current-model-id (my/claude--state)))))
    (if (equal cur id)
        (propertize (concat "● " name) 'face 'success)
      (concat "  " name))))

(defun my/claude--effort-label (id name)
  (let ((cur (ignore-errors (agent-shell--current-thought-level-id (my/claude--state)))))
    (if (equal cur id)
        (propertize (concat "● " name) 'face 'success)
      (concat "  " name))))

(defun my/claude-set-model (id)
  (with-current-buffer (my/claude-shell)
    (agent-shell--config-option-set-model-id :model-id id)))

(defun my/claude-set-effort (id)
  (with-current-buffer (my/claude-shell)
    (agent-shell--config-option-set-thought-level-id :thought-level-id id)))

(defmacro my/claude--def-choice (name setter id)
  `(defun ,name () (interactive) (,setter ,id)))

(my/claude--def-choice my/claude-model-opus   my/claude-set-model "opus")
(my/claude--def-choice my/claude-model-fable  my/claude-set-model "fable")
(my/claude--def-choice my/claude-model-sonnet my/claude-set-model "sonnet")
(my/claude--def-choice my/claude-model-haiku  my/claude-set-model "haiku")
(my/claude--def-choice my/claude-effort-low    my/claude-set-effort "low")
(my/claude--def-choice my/claude-effort-medium my/claude-set-effort "medium")
(my/claude--def-choice my/claude-effort-high   my/claude-set-effort "high")
(my/claude--def-choice my/claude-effort-xhigh  my/claude-set-effort "xhigh")
(my/claude--def-choice my/claude-effort-max    my/claude-set-effort "max")

(defun my/claude-model-other ()
  "Any model the session offers (older versions included)."
  (interactive)
  (with-current-buffer (my/claude-shell)
    (agent-shell-set-session-model)))

(transient-define-prefix my/claude-model-menu ()
  "Model and effort for the Claude session."
  [:description
   (lambda () (format "Claude model · %s" (buffer-name (my/claude-shell))))
   ["Model"
    ("o" my/claude-model-opus   :description (lambda () (my/claude--model-label "opus" "Opus 5.5")) :transient t)
    ("f" my/claude-model-fable  :description (lambda () (my/claude--model-label "fable" "Fable 5.2")) :transient t)
    ("s" my/claude-model-sonnet :description (lambda () (my/claude--model-label "sonnet" "Sonnet 5.5")) :transient t)
    ("h" my/claude-model-haiku  :description (lambda () (my/claude--model-label "haiku" "Haiku 5.5")) :transient t)
    ("a" "All models..." my/claude-model-other)]
   ["Effort"
    ("1" my/claude-effort-low    :description (lambda () (my/claude--effort-label "low" "Low")) :transient t)
    ("2" my/claude-effort-medium :description (lambda () (my/claude--effort-label "medium" "Medium")) :transient t)
    ("3" my/claude-effort-high   :description (lambda () (my/claude--effort-label "high" "High")) :transient t)
    ("4" my/claude-effort-xhigh  :description (lambda () (my/claude--effort-label "xhigh" "Xhigh")) :transient t)
    ("5" my/claude-effort-max    :description (lambda () (my/claude--effort-label "max" "Max")) :transient t)]])

(defun my/claude--context-summary ()
  (let* ((usage (ignore-errors (map-elt (my/claude--state) :usage)))
         (used (or (map-elt usage :context-used) 0))
         (size (or (map-elt usage :context-size) 0))
         (cost (map-elt usage :cost-amount)))
    (if (> size 0)
        (let* ((pct (/ (* 100.0 used) size))
               (n (round (/ pct 5))))
          (format "Context %s%s %.0f%%  %s / %s%s"
                  (propertize (make-string n ?█) 'face (if (> pct 70) 'warning 'success))
                  (propertize (make-string (- 20 n) ?░) 'face 'shadow)
                  pct
                  (agent-shell--format-number-compact used)
                  (agent-shell--format-number-compact size)
                  (if cost (format "  ·  $%.2f" cost) "")))
      "Context (no usage reported yet)")))

(defun my/claude-ctx-breakdown ()
  "Claude's /context breakdown (by category, tools, skills)."
  (interactive)
  (my/claude-send "/context"))

(defun my/claude-ctx-compact (focus)
  "Summarise the conversation so far to free context; FOCUS steers the summary."
  (interactive "sCompact, keeping focus on (RET for none): ")
  (my/claude-send (string-trim (concat "/compact " focus))))

(defun my/claude-ctx-file (file)
  "Mention FILE (@path) in the prompt so Claude reads it."
  (interactive (list (read-file-name "Add file: " (with-current-buffer (my/claude-shell)
                                                     default-directory))))
  (let ((shell (my/claude-shell)))
    (agent-shell-insert
     :text (concat "@" (file-relative-name file (buffer-local-value 'default-directory shell)) " ")
     :shell-buffer shell)))

(defun my/claude-ctx-buffer (buffer)
  "Put BUFFER's text into the prompt (good for REPLs, logs, compile output)."
  (interactive (list (read-buffer "Add buffer: " (other-buffer (current-buffer) t) t)))
  (with-current-buffer buffer
    (agent-shell-insert
     :text (format "Contents of buffer %s:\n```\n%s\n```\n" (buffer-name)
                   (buffer-substring-no-properties
                    (max (point-min) (- (point-max) 20000)) (point-max)))
     :shell-buffer (my/claude-shell))))

(defun my/claude-ctx-shell-output ()
  "Run a shell command and put its output into the prompt."
  (interactive)
  (with-current-buffer (my/claude-shell)
    (call-interactively #'agent-shell-insert-shell-command-output)))

(defun my/claude-ctx-screenshot ()
  (interactive)
  (with-current-buffer (my/claude-shell)
    (call-interactively #'agent-shell-send-screenshot)))

(defun my/claude-ctx-fresh ()
  "Fresh session in the same project (what /clear does in the terminal)."
  (interactive)
  (let ((default-directory (buffer-local-value 'default-directory (my/claude-shell))))
    (my/claude-new)))

(defun my/claude-ctx-memory ()
  "Open claude-mem's viewer (memories across sessions)."
  (interactive)
  (browse-url "http://127.0.0.1:37700"))

(transient-define-prefix my/claude-context-menu ()
  "See and manage what's in the Claude session's context."
  [:description my/claude--context-summary
   ["Inspect"
    ("c" "Breakdown (/context)" my/claude-ctx-breakdown)
    ("u" "Plan usage (/usage)" (lambda () (interactive)
                                 (with-current-buffer (my/claude-shell) (my/claude-cmd-usage))))
    ("m" "Memory (claude-mem viewer)" my/claude-ctx-memory)]
   ["Add"
    ("f" "File (@mention)" my/claude-ctx-file)
    ("r" "Region" my/claude-send-region)
    ("b" "Buffer" my/claude-ctx-buffer)
    ("!" "Shell command output" my/claude-ctx-shell-output)
    ("i" "Screenshot" my/claude-ctx-screenshot)]
   ["Free up"
    ("k" "Compact (/compact)" my/claude-ctx-compact)
    ("n" "Fresh session (/clear)" my/claude-ctx-fresh)]])

(defvar-local my/agent-shell-mcp-session nil)

(defun my/agent-shell-emacs-tools ()
  (require 'claude-code-ide)
  (when-let* (((not (file-remote-p default-directory)))
              (port (claude-code-ide-mcp-server-ensure-server)))
    (let ((id (format "agent-shell-%s" (sxhash-eq (current-buffer)))))
      (claude-code-ide-mcp-server-session-started id default-directory (current-buffer))
      (setq my/agent-shell-mcp-session id)
      (setq-local agent-shell-mcp-servers
                  `(((name . "emacs-tools")
                     (type . "http")
                     (url . ,(format "http://localhost:%d/mcp/%s" port id))
                     (headers . []))))
      (add-hook 'kill-buffer-hook
                (lambda () (claude-code-ide-mcp-server-session-ended my/agent-shell-mcp-session))
                nil t))))

(defun my/agent-shell-track-status ()
  (let ((buf (current-buffer)))
    (pcase-dolist (`(,event . ,state) '((input-submitted . "working")
                                        (permission-request . "waiting")
                                        (elicitation-request . "waiting")
                                        (turn-complete . "done")
                                        (clean-up . "end")))
      (agent-shell-subscribe-to
       :shell-buffer buf :event event
       :on-event (lambda (_)
                   (when (buffer-live-p buf)
                     (my/claude-hook state (buffer-local-value 'default-directory buf))))))))

(defvar agent-shell-session-strategy)   ; special, so the lets below bind it

(defun my/claude-new ()
  "New Claude session in this project."
  (interactive)
  (let ((agent-shell-session-strategy 'new))
    (agent-shell-anthropic-start-claude-code)))

(defun my/claude-continue ()
  "Reopen this project's latest Claude session."
  (interactive)
  (let ((agent-shell-session-strategy 'latest))
    (agent-shell-anthropic-start-claude-code)))

(defvar my/claude-sessions-limit 150 "Newest N sessions to list.")
(defvar vertico-count)                  ; special, so the picker's let binds it

(defun my/claude--sessions (&optional host)
  "Plists (:id :cwd :title :time :hopped), newest first, here or on ssh HOST."
  (let ((script (expand-file-name "site-lisp/claude-sessions.py" user-emacs-directory))
        (limit (number-to-string my/claude-sessions-limit)))
    (when host (message "Listing Claude sessions on %s..." host))
    (with-temp-buffer
      (let ((status (if host
                        (call-process "ssh" script '(t nil) nil "-o" "BatchMode=yes"
                                      "-o" "ConnectTimeout=5" host "python3" "-" limit)
                      (call-process "python3" nil '(t nil) nil "-I" script limit))))
        (unless (eql status 0)
          (user-error "Couldn't list Claude sessions%s (exit %s)"
                      (if host (concat " on " host) "") status)))
      (goto-char (point-min))
      (let ((hopped (and host (my/claude--hopped-ids))))
        (mapcar (lambda (s)
                  (when hopped (plist-put s :hopped (gethash (plist-get s :id) hopped)))
                  (plist-put s :time (seconds-to-time (plist-get s :time))))
                (json-parse-buffer :object-type 'plist :array-type 'list))))))

(defun my/claude--ago (time)
  (let ((s (float-time (time-subtract nil time))))
    (cond ((< s 3600) (format "%dm" (/ s 60)))
          ((< s 86400) (format "%dh" (/ s 3600)))
          (t (format "%dd" (/ s 86400))))))

(defun my/claude--open-session-buffer (id)
  (seq-find (lambda (b) (equal (ignore-errors (agent-shell-session-id :shell-buffer b)) id))
            (my/claude-buffers)))

(defun my/claude-sessions (&optional host)
  "Pick a past Claude session (any project, terminal or Emacs) and resume it.
With HOST (an ssh host), pick from that machine's sessions and resume there."
  (interactive)
  (require 'agent-shell)
  (let* ((sessions (my/claude--sessions host))
         (table (mapcar (lambda (s)
                          (cons (format "%s%s  %s"
                                        (truncate-string-to-width (plist-get s :title) 50 nil nil "…")
                                        (if (plist-get s :hopped)
                                            (propertize " (hopped)" 'face 'font-lock-keyword-face)
                                          "")
                                        (propertize (plist-get s :id) 'invisible t))
                                s))
                        sessions))
         (choice (let ((vertico-count 10))   ; a short list, not a wall
                   (completing-read
                  (if host (format "Resume on %s: " host) "Resume session: ")
                  (lambda (str pred action)
                    (if (eq action 'metadata)
                        `(metadata
                          (display-sort-function . identity)
                          (annotation-function
                           . ,(lambda (cand)
                                (let ((s (cdr (assoc cand table))))
                                  (propertize
                                   (format "   %s · %s"
                                           (file-name-nondirectory
                                            (directory-file-name (abbreviate-file-name (plist-get s :cwd))))
                                           (my/claude--ago (plist-get s :time)))
                                   'face 'shadow)))))
                      (complete-with-action action table str pred)))
                  nil t)))
         (s (cdr (assoc choice table))))
    (if-let* ((buf (my/claude--open-session-buffer (plist-get s :id))))
        (pop-to-buffer buf)
      (let ((default-directory (concat (if host (format "/ssh:%s:" host) "")
                                       (file-name-as-directory (plist-get s :cwd))))
            (agent-shell-preferred-agent-config 'claude-code))
        (agent-shell-resume-session (plist-get s :id))))))

(defun my/claude--hopped-ids ()
  "Set of session ids that claude-hop carried between this machine and another.
A hop copies the transcript, so the id is in ~/.claude/projects on both
sides; v2 also leaves a marker in ~/.claude-hop/moved/ on the side it left."
  (let ((ids (make-hash-table :test #'equal)))
    (dolist (f (append (file-expand-wildcards (expand-file-name "~/.claude/projects/*/*.jsonl"))
                       (file-expand-wildcards (expand-file-name "~/.claude-hop/moved/*.json"))))
      (puthash (file-name-base f) t ids))
    ids))

(defun my/claude-remote-sessions ()
  "Pick a Claude session on `my/claude-remote-host' and resume it there."
  (interactive)
  (my/claude-sessions my/claude-remote-host))

;; Paths cross the wire bare (/home/max/x): strip TRAMP going out, add the
;; session's host coming back.  Incoming fs requests arrive in a process
;; filter, so run them in their shell buffer to get its default-directory.
(defun my/agent-shell-resolve-path (path)
  (cond ((file-remote-p path) (file-local-name path))
        ((file-remote-p default-directory) (concat (file-remote-p default-directory) path))
        (t path)))

(defun my/agent-shell--in-shell-buffer (fn &rest args)
  (let ((buf (map-elt (plist-get args :state) :buffer)))
    (if (buffer-live-p buf)
        (with-current-buffer buf (apply fn args))
      (apply fn args))))

(with-eval-after-load 'agent-shell
  (setq agent-shell-path-resolver-function #'my/agent-shell-resolve-path)
  (advice-add 'agent-shell--on-fs-read-text-file-request :around #'my/agent-shell--in-shell-buffer)
  (advice-add 'agent-shell--on-fs-write-text-file-request :around #'my/agent-shell--in-shell-buffer))

;; Find claude-agent-acp in the thinkpad's ~/.local/bin, which only its
;; .bashrc puts on PATH (so not `tramp-own-remote-path' either).
;; Direct async: the agent runs as `ssh thinkpad cmd' over real pipes, not
;; inside TRAMP's interactive shell, whose pty echoes ACP's requests back.
;; The ssh method still forces a tty there ("-t -t", its `tramp-direct-async'
;; parameter); the "direct-async" property set to t drops that.  Host-wide:
;; every async process on /ssh:thinkpad: (compile, M-x shell) gets pipes too.
(with-eval-after-load 'tramp
  (add-to-list 'tramp-remote-path "/home/max/.local/bin")
  (connection-local-set-profile-variables
   'my/tramp-direct-async '((tramp-direct-async-process . t)))
  (connection-local-set-profiles
   `(:application tramp :protocol "ssh" :machine ,my/claude-remote-host)
   'my/tramp-direct-async)
  (add-to-list 'tramp-connection-properties
               (list (regexp-quote (format "/ssh:%s:" my/claude-remote-host))
                     "direct-async" t)))

;; ← at an empty prompt opens the picker, as in terminal Claude Code;
;; anywhere else it is still a plain ←.
(defun my/claude--at-empty-prompt-p ()
  (and (derived-mode-p 'agent-shell-mode)
       (= (point) (point-max))
       (string-blank-p (buffer-substring-no-properties
                        (comint-line-beginning-position) (point-max)))))

(defconst my/claude-left-key
  `(menu-item "" my/claude-sessions
    :filter ,(lambda (cmd) (when (my/claude--at-empty-prompt-p) cmd))))

(with-eval-after-load 'agent-shell
  (define-key agent-shell-mode-map (kbd "<left>") my/claude-left-key)
  (evil-define-key* '(normal insert) agent-shell-mode-map (kbd "<left>") my/claude-left-key))

;; [[ / ]] hop between your prompts, landing each one at the top of the
;; window so Claude's reply reads downward from it.  Uses agent-shell's
;; private prompt finder; check it survives upgrades.
(defun my/claude--prompt-jump (n)
  (let* ((starts (mapcar #'cdr (agent-shell-chat--prompt-runs)))
         (here (point))
         (target (if (< n 0)
                     (car (last (seq-filter (lambda (p) (< p (line-beginning-position))) starts)))
                   (seq-find (lambda (p) (> p (line-end-position))) starts))))
    (if (not target)
        (message "No %s prompt" (if (< n 0) "earlier" "later"))
      (push-mark here t)
      (goto-char target)
      (when (eq (window-buffer) (current-buffer))
        (recenter 0)))))

(defun my/claude-previous-prompt ()
  "Jump to the prompt before point."
  (interactive)
  (my/claude--prompt-jump -1))

(defun my/claude-next-prompt ()
  "Jump to the prompt after point."
  (interactive)
  (my/claude--prompt-jump 1))

(with-eval-after-load 'agent-shell
  (evil-define-key* '(normal motion visual) agent-shell-mode-map
    (kbd "[[") #'my/claude-previous-prompt
    (kbd "]]") #'my/claude-next-prompt))

(defun my/claude-send-region (beg end)
  "Put the region into the session prompt as context (not submitted)."
  (interactive "r")
  (agent-shell-insert
   :text (format "%s:%d-%d\n```\n%s\n```\n"
                 (if buffer-file-name (file-relative-name buffer-file-name) (buffer-name))
                 (line-number-at-pos beg) (line-number-at-pos end)
                 (buffer-substring-no-properties beg end))
   :shell-buffer (my/claude-shell)))

(defun my/claude-cycle-mode ()
  "Cycle the session mode (Manual → Accept edits → Plan → Auto), like Shift+Tab."
  (interactive)
  (with-current-buffer (my/claude-shell)
    (agent-shell-cycle-session-mode)))

(defun my/claude-stop ()
  "Interrupt the session, or kill it with a prefix arg."
  (interactive)
  (with-current-buffer (my/claude-shell)
    (if current-prefix-arg
        (kill-buffer)
      (agent-shell-interrupt))))

(dolist (fn '(my/agent-shell-hop my/agent-shell-hop-cancel my/agent-shell-hop-list
              my/agent-shell-hop-note my/agent-shell-hop-hosted-sessions
              my/agent-shell-hop-open))
  (autoload fn "agent-shell-hop"))
(dolist (fn '(my/agent-shell-hop-this my/agent-shell-hop-all my/agent-shell-hop-cancel-pending))
  (autoload fn "agent-shell-hop" nil t))

(defun my/claude-dashboard--entries ()
  (mapcar
   (lambda (buf)
     (with-current-buffer buf
       (let* ((dir (file-name-as-directory (expand-file-name default-directory)))
              (state (alist-get dir my/claude-status nil nil #'equal))
              (usage (ignore-errors (map-elt agent-shell--state :usage)))
              (used (or (map-elt usage :context-used) 0))
              (size (or (map-elt usage :context-size) 0)))
         (list buf
               (vector
                (pcase state
                  ('waiting (propertize "● needs you" 'face 'error))
                  ('done (propertize "✓ done" 'face 'success))
                  ('working (propertize "… working" 'face 'warning))
                  (_ (propertize "idle" 'face 'shadow)))
                (concat (my/project-name dir)
                        (if-let* ((host (file-remote-p dir 'host)))
                            (propertize (concat " @" host) 'face 'shadow)
                          ""))
                (or (ignore-errors (agent-shell--current-model-id agent-shell--state)) "")
                (if (> size 0) (format "%3.0f%%" (/ (* 100.0 used) size)) "")
                (buffer-name buf))))))
   (my/claude-buffers)))

(defun my/claude-dashboard-open ()
  "Go to the session on this line."
  (interactive)
  (pop-to-buffer (tabulated-list-get-id)))

(defun my/claude-dashboard-interrupt ()
  (interactive)
  (with-current-buffer (tabulated-list-get-id) (agent-shell-interrupt)))

(defun my/claude-dashboard-kill ()
  (interactive)
  (when (y-or-n-p (format "Kill %s? " (buffer-name (tabulated-list-get-id))))
    (kill-buffer (tabulated-list-get-id))
    (revert-buffer)))

(defvar-keymap my/claude-dashboard-mode-map
  :parent tabulated-list-mode-map
  "RET" #'my/claude-dashboard-open)

(define-derived-mode my/claude-dashboard-mode tabulated-list-mode "Claude"
  "Live Claude sessions."
  (setq tabulated-list-format [("State" 14 t) ("Project" 26 t) ("Model" 12 t)
                               ("Context" 8 nil) ("Session" 0 t)]
        tabulated-list-entries #'my/claude-dashboard--entries
        tabulated-list-padding 1)
  (tabulated-list-init-header))

(evil-define-key* 'normal my/claude-dashboard-mode-map
  (kbd "RET") #'my/claude-dashboard-open
  "k" #'my/claude-dashboard-interrupt
  "d" #'my/claude-dashboard-kill
  "g" #'revert-buffer
  "q" #'quit-window)

(defun my/claude-dashboard ()
  "Show every live Claude session."
  (interactive)
  (with-current-buffer (get-buffer-create "*claude sessions*")
    (my/claude-dashboard-mode)
    (tabulated-list-print)
    (pop-to-buffer (current-buffer))))

(defun my/claude-dashboard--refresh ()
  (when-let* ((buf (get-buffer "*claude sessions*"))
              ((get-buffer-window buf t)))
    (with-current-buffer buf (tabulated-list-print t))))
(add-hook 'my/claude-status-hook #'my/claude-dashboard--refresh)

(my/popup "\\`\\*claude sessions\\*\\'" :side 'bottom :size 0.25)

(defun my/claude--session-link (buffer)
  "An org link target for the session in BUFFER, or nil before it has an id."
  (when-let* ((id (ignore-errors (agent-shell-session-id :shell-buffer buffer))))
    (format "claude:%s::%s" id
            (abbreviate-file-name (buffer-local-value 'default-directory buffer)))))

(defun my/claude-org-store-link ()
  (when-let* (((derived-mode-p 'agent-shell-mode))
              (link (my/claude--session-link (current-buffer))))
    (org-link-store-props
     :type "claude" :link link
     :description (format "Claude · %s" (my/project-name default-directory)))))

(defun my/claude-org-follow (path _)
  (pcase-let ((`(,id ,dir) (split-string path "::")))
    (require 'agent-shell)
    (if-let* ((buf (my/claude--open-session-buffer id)))
        (pop-to-buffer buf)
      (let ((default-directory (file-name-as-directory (expand-file-name (or dir "~"))))
            (agent-shell-preferred-agent-config 'claude-code))
        (agent-shell-resume-session id)))))

(with-eval-after-load 'ol
  (org-link-set-parameters "claude"
                           :follow #'my/claude-org-follow
                           :store #'my/claude-org-store-link))

(defun my/claude-send-org-subtree ()
  "Send the org subtree at point to Claude and note the session on the heading."
  (interactive)
  (unless (derived-mode-p 'org-mode) (user-error "Not in an org buffer"))
  (let* ((shell (my/claude-shell))
         (text (save-excursion
                 (org-back-to-heading t)
                 (let ((beg (point)))
                   (org-end-of-subtree t)
                   (buffer-substring-no-properties beg (point))))))
    (my/claude-send text)
    (when-let* ((link (my/claude--session-link shell)))
      (org-entry-put nil "CLAUDE" (format "[[%s]]" link)))
    (message "Sent to %s" (buffer-name shell))))

(use-package agent-recall
  :ensure t
  :commands (agent-recall-search agent-recall-browse agent-recall-resume
             agent-recall-stats agent-recall-reindex agent-recall-track-sessions
             global-agent-recall-transcript-mode)
  :init
  (setq agent-recall-search-paths (list (expand-file-name "~/"))
        ;; its index holds previews of conversations: under var/, out of git
        agent-recall-index-file (my/var "agent-recall/index.el")
        agent-recall-metadata-file (my/var "agent-recall/metadata.el"))
  (add-hook 'agent-shell-mode-hook #'agent-recall-track-sessions)
  (my/leader "j /" '("Search past conversations" . agent-recall-search)
             "j B" '("Browse transcripts" . agent-recall-browse)
             "j ?" '("Resume from transcript" . agent-recall-resume))
  :config
  ;; Thinkpad transcripts sit in var/agent-shell/transcripts/HOST/PROJECT/.
  ;; agent-recall takes those as (:dir DIR :project NAME) entries, one per folder.
  (setq agent-recall-extra-transcript-dirs
        (let ((root (my/var "agent-shell/transcripts/")))
          (seq-mapcat
           (lambda (host)
             (mapcar (lambda (dir)
                       (list :dir dir
                             :project (format "%s @%s" (file-name-nondirectory dir)
                                              (file-name-nondirectory host))))
                     (seq-filter #'file-directory-p
                                 (directory-files host t directory-files-no-dot-files-regexp))))
           (seq-filter #'file-directory-p
                       (directory-files root t directory-files-no-dot-files-regexp))))))

(my/leader
 "j" "claude"
 "j j"   '("New session" . my/claude-new)
 "j c"   '("Continue last" . my/claude-continue)
 "j r"   '("Resume session..." . my/claude-sessions)
 "j R"   '("Resume on thinkpad..." . my/claude-remote-sessions)
 "j l"   '("Dashboard" . my/claude-dashboard)
 "j w"   '("Jump to waiting" . my/claude-jump-waiting)
 "j b"   '("Switch session" . my/claude-switch)
 "j t"   '("Toggle window" . agent-shell-toggle)
 "j p"   '("Send prompt" . my/claude-prompt)
 "j P"   '("Compose prompt buffer" . agent-shell-prompt-compose)
 "j s"   '("Region into prompt" . my/claude-send-region)
 "j e"   '("Fix error at point" . my/claude-send-error)
 "j d"   '("Review diff" . my/claude-review-diff)
 "j x"   '("Explain selection" . my/claude-explain)
 "j o"   '("Send org subtree" . my/claude-send-org-subtree)
 "j k"   '("Interrupt (C-u kill)" . my/claude-stop)
 "j TAB" '("Cycle mode (auto...)" . my/claude-cycle-mode)
 "j M"   '("Model & effort" . my/claude-model-menu)
 "j C"   '("Context" . my/claude-context-menu)
 "j m"   '("agent-shell menu" . agent-shell-help-menu)
 "j a"   '("Other agent..." . agent-shell)
 "j h"   '("Hop to thinkpad" . my/agent-shell-hop-this)
 "j H"   '("Hop all sessions" . my/agent-shell-hop-all))

(dolist (fn '(mervyn-open mervyn-menu mervyn-ask mervyn-ask-region mervyn-set-context))
  (autoload fn "mervyn" nil t))

(my/popup "\\`\\*mervyn\\*\\'" :side 'right :size 0.42)
(my/popup "\\`\\*mervyn-out\\*\\'" :side 'bottom :size 0.45)

(my/leader "j v" '("Mervyn buffer" . mervyn-open)
           "j V" '("Mervyn tools" . mervyn-menu))

(with-eval-after-load 'mervyn
  ;; Same look as a Claude session: proportional prose, full width.
  (add-hook 'mervyn-mode-hook #'my/agent-shell-org-look)
  (evil-define-key* 'normal mervyn-mode-map
    "a" #'mervyn-compose
    "i" #'mervyn-compose
    "c" #'mervyn-set-context
    "?" #'mervyn-menu
    "gr" #'mervyn-refresh
    "q" #'quit-window
    (kbd "RET") #'mervyn-ret
    (kbd "<return>") #'mervyn-ret)
  (evil-define-key* 'insert mervyn-mode-map
    (kbd "RET") #'mervyn-ret
    (kbd "<return>") #'mervyn-ret
    (kbd "S-<return>") #'newline))

(use-package org
  :defer t
  :init
  (setq org-directory "~/org/"
        org-agenda-files (list org-directory)
        org-default-notes-file (expand-file-name "inbox.org" org-directory)
        ;; structure
        org-startup-folded t
        org-startup-indented t
        org-cycle-separator-lines 2
        org-insert-heading-respect-content t
        org-return-follows-link t
        org-fold-catch-invisible-edits 'error
        org-outline-path-complete-in-steps nil
        org-refile-use-outline-path 'file
        org-refile-targets '((nil :maxlevel . 3) (org-agenda-files :maxlevel . 3))
        org-log-done nil
        ;; look
        org-ellipsis " …"
        org-hide-emphasis-markers t
        org-hide-leading-stars t
        org-fontify-whole-heading-line t
        org-fontify-done-headline t
        org-tags-column 0
        org-auto-align-tags nil
        org-image-actual-width 500
        ;; source blocks
        org-src-window-setup 'current-window
        org-src-preserve-indentation t
        org-edit-src-content-indentation 0
        org-src-tab-acts-natively t
        ;; tasks
        org-priority-highest ?A
        org-priority-lowest ?D
        org-priority-default ?D
        org-priority-start-cycle-with-default nil
        org-todo-keywords
        '((sequence "TODO(t)" "STARTED(s)" "WAITING(w)" "VOCAB(v)"
                    "|" "DONE(d)" "OBSOLETE(o)" "CANCELLED(c)"))
        org-todo-keyword-faces
        '(("TODO"      . (:inherit error :weight bold))
          ("STARTED"   . (:inherit warning :weight bold))
          ("WAITING"   . (:inherit font-lock-constant-face :weight bold))
          ("VOCAB"     . (:inherit font-lock-type-face :weight bold))
          ("DONE"      . (:inherit success :weight bold))
          ("OBSOLETE"  . (:inherit shadow :weight bold))
          ("CANCELLED" . (:inherit shadow :weight bold :strike-through t)))
        org-priority-faces
        '((?A . (:inherit error :weight bold))
          (?B . (:inherit warning :weight bold))
          (?C . (:inherit font-lock-constant-face))
          (?D . shadow))
        org-tag-faces
        '(("MIT_DONE" . (:background "yellow" :foreground "black"))
          ("LIT_DONE" . (:background "green" :foreground "black"))
          ("GAT_DONE" . (:background "gold" :foreground "black")))
        org-file-apps '((auto-mode . emacs)
                        (directory . emacs)
                        ("\\.pdf\\'" . emacs)))
  :hook ((org-mode . my/prose)
         (org-mode . olivetti-mode)))

(use-package org-modern
  :ensure t
  :hook (org-mode . org-modern-mode)
  :init
  (setq org-modern-star nil                 ; no heading glyphs: my/org-starless hides the stars
        org-modern-table nil
        org-modern-todo nil
        org-modern-keyword "‣ "
        org-modern-block-fringe nil
        org-modern-list '((?- . "→") (?+ . "→") (?* . "→"))
        org-modern-priority '((?A . "HIGH") (?B . "MID") (?C . "LOW") (?D . "OPTIONAL"))))

;; Hide heading stars with a `display' property, not `invisible'.
;; xenodium's org-starless (used under Doom) marks them invisible, and the org
;; bundled with Emacs 31 then no longer sees those lines as headings:
;; TAB on a heading failed with "Before first headline" (2026-12-03).
;; `display' changes only what is drawn, so outline and org-cycle are unaffected.
(defconst my/org-starless-keywords
  '(("^\\(\\*+ \\)\\s-*\\S-"           ; empty headings keep their stars
     (1 '(face nil display "") prepend))))

(define-minor-mode my/org-starless-mode
  "Draw org headings without their leading stars."
  :lighter nil
  (if my/org-starless-mode
      (progn
        (font-lock-add-keywords nil my/org-starless-keywords 'append)
        (setq-local font-lock-extra-managed-props
                    (cons 'display font-lock-extra-managed-props)))
    (font-lock-remove-keywords nil my/org-starless-keywords))
  (font-lock-flush))

(defalias 'org-starless-mode #'my/org-starless-mode)  ; the slides code toggles it by this name
(add-hook 'org-mode-hook #'my/org-starless-mode)

(use-package org-appear
  :ensure t
  :hook (org-mode . org-appear-mode)
  :init
  (setq org-appear-autolinks t
        org-appear-autoentities t
        org-appear-autosubmarkers t
        org-appear-autokeywords t))

;; Depth 90: must run after org-indent-mode has set up the buffer.
(use-package org-modern-indent
  :ensure (:host github :repo "jdtsmith/org-modern-indent")
  :defer t
  :init (add-hook 'org-mode-hook #'org-modern-indent-mode 90))

(use-package evil-org
  :ensure t
  :hook (org-mode . evil-org-mode)
  :config
  (evil-org-set-key-theme '(navigation insert textobjects additional calendar)))

(with-eval-after-load 'org-agenda
  (require 'evil-org-agenda)
  (evil-org-agenda-set-keys))

(defun my/org-dwim-at-point ()
  "Do the obvious thing with what is under the cursor."
  (interactive)
  (let* ((context (org-element-context))
         (type (org-element-type context)))
    (cond
     ((org-at-item-checkbox-p) (org-toggle-checkbox))
     ((eq type 'link) (org-open-at-point))
     ((memq type '(footnote-reference footnote-definition)) (org-footnote-action))
     ((eq type 'headline)
      (if (org-element-property :todo-type context)
          (org-todo (if (eq (org-element-property :todo-type context) 'done) "TODO" 'done))
        (org-cycle)))
     ((memq type '(src-block inline-src-block)) (org-babel-execute-src-block))
     ((memq type '(latex-fragment latex-environment)) (org-latex-preview))
     ((memq type '(table table-row table-cell)) (org-table-recalculate))
     ((eq type 'timestamp) (org-follow-timestamp-link))
     ((eq type 'statistics-cookie) (org-update-statistics-cookies nil))
     (t (org-open-at-point)))))

(with-eval-after-load 'org
  (evil-define-key* 'normal org-mode-map
    (kbd "RET") #'my/org-dwim-at-point
    (kbd "<return>") #'my/org-dwim-at-point)
  ;; a heading or item inserted with C-RET / M-RET is ready to type into
  (add-hook 'org-insert-heading-hook #'evil-insert-state))

(defun my/org-meta-return (&optional arg)
  "Like `org-meta-return', but a new heading keeps the TODO state of this one."
  (interactive "P")
  (if (org-at-heading-p)
      (let ((keyword (org-get-todo-state)))
        (org-meta-return arg)
        (when keyword (org-todo keyword)))
    (org-meta-return arg)))

(defun my/org-insert-link-dwim ()
  "Insert a link.  With a URL in the kill ring, fetch its <title> as the description.
On a region, link the region to the URL."
  (interactive)
  (let ((url (string-trim (or (current-kill 0 t) "")))
        (region (when (use-region-p)
                  (buffer-substring-no-properties (region-beginning) (region-end)))))
    (if (not (string-match-p "\\`https?://[^[:space:]]+\\'" url))
        (call-interactively #'org-insert-link)
      (let ((title (or region
                       (read-string "Title: " (or (my/url-title url) "")))))
        (when region (delete-region (region-beginning) (region-end)))
        (insert (org-link-make-string url (unless (string-empty-p title) title)))))))

(defun my/url-title (url)
  (ignore-errors
    (with-current-buffer (url-retrieve-synchronously url t t 5)
      (prog1 (when (re-search-forward "<title[^>]*>\\([^<]*\\)</title>" nil t)
               (string-trim (decode-coding-string
                             (xml-substitute-special (match-string 1)) 'utf-8)))
        (kill-buffer)))))

(defun my/org-scratch-buffer (&optional new)
  "Switch to an org scratch buffer.  With prefix, make a new one."
  (interactive "P")
  (let ((buf (get-buffer-create (if new
                                    (generate-new-buffer-name "*org scratch*")
                                  "*org scratch*"))))
    (with-current-buffer buf
      (unless (derived-mode-p 'org-mode) (org-mode)))
    (switch-to-buffer buf)))

(with-eval-after-load 'org
  (my/local org-mode-map
            "t" '("TODO state" . org-todo)
            "p" '("Priority" . org-priority)
            "q" '("Tags" . org-set-tags-command)
            "s" '("Schedule" . org-schedule)
            "d" '("Deadline" . org-deadline)
            "r" '("Refile" . org-refile)
            "A" '("Archive subtree" . org-archive-subtree)
            "n" '("Narrow to subtree" . org-toggle-narrow-to-subtree)
            "x" '("Toggle checkbox" . org-toggle-checkbox)
            "'" '("Edit source block" . org-edit-special)
            "e" '("Export" . org-export-dispatch)
            "o" '("Set property" . org-set-property)
            "i" '("Toggle images" . org-toggle-inline-images)
            "L" '("Toggle pretty entities" . org-toggle-pretty-entities)
            "c i" '("Clock in" . org-clock-in)
            "c o" '("Clock out" . org-clock-out)
            "l l" '("Insert link (dwim)" . my/org-insert-link-dwim)
            "l s" '("Store link" . org-store-link)
            "l t" '("Toggle link display" . org-toggle-link-display)
            "N" '("New heading, same TODO" . my/org-meta-return)))

(my/leader
 "b o" '("Org scratch" . my/org-scratch-buffer)
 "n" "notes"
 "n l" '("Store link to here" . org-store-link)
 "n i" '("Inbox" . my/open-inbox)
 "n f" '("Find note" . my/find-note)
 "n s" '("Search notes" . my/search-notes))

(defun my/open-inbox ()
  (interactive)
  (find-file (expand-file-name "inbox.org" org-directory)))

(defun my/find-note ()
  "Open a file under `org-directory'."
  (interactive)
  (let* ((dir (expand-file-name org-directory))
         (files (mapcar (lambda (f) (file-relative-name f dir))
                        (directory-files-recursively dir "\.org\'"))))
    (find-file (expand-file-name (completing-read "Note: " files nil t) dir))))

(defun my/search-notes ()
  "Ripgrep through `org-directory'."
  (interactive)
  (consult-ripgrep (expand-file-name org-directory)))

(use-package org-super-agenda
  :ensure t
  :after org-agenda
  :config
  (setq org-super-agenda-groups
        '((:name "Overdue" :deadline past :scheduled past)
          (:name "Habit" :category "habit")
          (:name "Inbox" :category "inbox")
          (:auto-category t))
        ;; its header keymap shadows j / k on group headings under evil
        org-super-agenda-header-map (make-sparse-keymap))
  (org-super-agenda-mode 1))

(with-eval-after-load 'org-agenda
  (setq org-agenda-span 'day
        org-agenda-start-day nil
        org-agenda-start-on-weekday nil
        org-agenda-use-time-grid nil
        org-agenda-scheduled-leaders '("Scheduled: " "Overdue %dd: ")
        org-agenda-block-separator ?―
        org-agenda-window-setup 'only-window
        org-agenda-restore-windows-after-quit t)
  (setf (alist-get 'agenda org-agenda-prefix-format) "    % s"
        (alist-get 'todo org-agenda-prefix-format) "    ")
  (add-to-list 'org-agenda-custom-commands
               '("c" "Day + unscheduled"
                 ((agenda "" ((org-agenda-sorting-strategy
                               '(time-up todo-state-down priority-down alpha-down category-keep))))
                  (alltodo "" ((org-agenda-overriding-header "Unscheduled:")
                               (org-agenda-skip-function
                                '(org-agenda-skip-entry-if 'scheduled 'deadline)))))))
  (add-hook 'org-agenda-mode-hook #'hl-line-mode)
  ;; Zero-width preview overlays survive a redo's erase-buffer; drop them.
  (add-hook 'org-agenda-finalize-hook
            (lambda () (remove-overlays nil nil 'my/agenda-preview t))))

(defface my/org-agenda-preview '((t :inherit org-block :extend t))
  "Inline entry preview in the agenda.")

(defun my/org-agenda-toggle-preview ()
  "Show or hide the body of the entry at point, inline."
  (interactive)
  (if-let* ((ov (seq-find (lambda (o) (overlay-get o 'my/agenda-preview))
                          (overlays-in (line-end-position) (line-end-position)))))
      (delete-overlay ov)
    (let ((body (org-agenda-with-point-at-orig-entry nil
                  (org-back-to-heading t)
                  (let* ((end (org-entry-end-position))
                         (beg (progn (org-end-of-meta-data t) (min (point) end))))
                    (string-trim (buffer-substring-no-properties beg end))))))
      (if (string-empty-p body)
          (message "No body")
        (let ((text (concat "\n" body "\n")))
          (add-face-text-property 0 (length text) 'my/org-agenda-preview nil text)
          (let ((ov (make-overlay (line-end-position) (line-end-position))))
            (overlay-put ov 'my/agenda-preview t)
            (overlay-put ov 'before-string text)))))))

(defun my/org-agenda-tab-dwim (&optional jump)
  (interactive "P")
  (if jump (call-interactively #'org-agenda-goto) (my/org-agenda-toggle-preview)))

(defun my/org-agenda-done-and-followup ()
  (interactive)
  (org-agenda-todo "DONE")
  (org-agenda-switch-to)
  (org-capture nil "i"))

(defun my/org-agenda-capture ()
  "Capture to the inbox, dated at the agenda day under point."
  (interactive)
  (let ((org-overriding-default-time (org-get-cursor-date)))
    (org-capture nil "i")))

(defun my/org-agenda-toggle ()
  "Agenda (day + unscheduled) ↔ inbox.org."
  (interactive)
  (if (derived-mode-p 'org-agenda-mode)
      (find-file (expand-file-name "inbox.org" org-directory))
    (if-let* ((buf (get-buffer "*Org Agenda*")))
        (switch-to-buffer buf)
      (org-agenda nil "c"))))

;; After evil-org-agenda, which sets its own motion-state keys first.
(with-eval-after-load 'evil-org-agenda
  (evil-define-key* 'motion org-agenda-mode-map
    (kbd "<tab>") #'my/org-agenda-tab-dwim
    (kbd "TAB") #'my/org-agenda-tab-dwim
    "x" (lambda () (interactive) (org-agenda-todo "DONE"))
    "X" #'my/org-agenda-done-and-followup
    "c" #'my/org-agenda-capture))

(my/leader
 "o a" "agenda"
 "o a a" '("Agenda dispatcher" . org-agenda)
 "o a c" '("Agenda ↔ inbox" . my/org-agenda-toggle)
 "o a t" '("All TODOs" . org-todo-list)
 "n a"   '("Agenda ↔ inbox" . my/org-agenda-toggle))

(defvar my/calendar-dir (expand-file-name "~/sync/org/calendar/"))
(defvar my/daily-sections '("MIT" "LIT" "GAT"))

(defun my/daily-file (date)
  (expand-file-name (format-time-string "%Y-%m/daily/%Y-%m-%d.org" date)
                    my/calendar-dir))

(defun my/daily-open-tasks (file)
  "Alist of (SECTION . unchecked task texts) from daily FILE."
  (with-temp-buffer
    (insert-file-contents file)
    (mapcar
     (lambda (section)
       (goto-char (point-min))
       (cons section
             (when (re-search-forward (format "^\\*\\* %s\\b.*$" section) nil t)
               (let ((end (save-excursion
                            (if (re-search-forward "^\\*" nil t) (point) (point-max))))
                     tasks)
                 (while (re-search-forward "^[ \t]*- \\[ \\][ \t]*\\(.*\\S-\\)" end t)
                   (push (string-remove-prefix "↻ " (match-string 1)) tasks))
                 (nreverse tasks)))))
     my/daily-sections)))

(defun my/daily-previous (date)
  "Most recent existing planner in the 7 days before DATE, or nil."
  (cl-loop for n from 1 to 7
           for f = (my/daily-file (time-subtract date (days-to-time n)))
           when (file-exists-p f) return f))

(defun my/daily-template (date carried)
  (concat
   (format-time-string "#+TITLE: Daily Planner - %Y-%m-%d\n#+STARTUP: content\n\n" date)
   (format-time-string "* %Y-%m-%d (%A)\n" date)
   (mapconcat
    (lambda (section)
      (let* ((tasks (mapcar (lambda (task) (concat "↻ " task))
                            (alist-get section carried nil nil #'equal)))
             (blanks (max 0 (- 3 (length tasks)))))
        (concat (format "\n** %s [/]\n" section)
                (mapconcat (lambda (task) (format "   - [ ] %s\n" task)) tasks "")
                (apply #'concat (make-list blanks "   - [ ] \n")))))
    my/daily-sections "")
   "\n** Scheduled Events\n\n** Notes/Reflections\n"))

(defun open-monthly-calendar ()
  "Open today's daily planner, creating it (with carried-over tasks) if needed."
  (interactive)
  (let ((file (my/daily-file (current-time))))
    (unless (file-exists-p file)
      (make-directory (file-name-directory file) t)
      (let ((prev (my/daily-previous (current-time))))
        (with-temp-file file
          (insert (my/daily-template (current-time)
                                     (and prev (my/daily-open-tasks prev)))))))
    (find-file file)
    (org-update-statistics-cookies t)))


(my/leader "o c" '("Today's planner" . open-monthly-calendar))

(use-package calfw
  :ensure t
  :defer t)

(use-package calfw-org
  :ensure t
  :defer t
  :init (setq cfw:org-agenda-schedule-args '(:timestamp)))

(defvar my/assignments-file (expand-file-name "assignments.org" org-directory))

(defun my/assignments-calendar-summary (item)
  "calfw's label minus the TODO keyword (every entry is open, so it's noise).
`substring' keeps the text properties RET uses to jump to the heading."
  (let ((s (cfw:org-summary-format item)))
    (if (string-match "\\`\\(?:[0-9:]+ \\)?\\(TODO \\)" s)
        (concat (substring s 0 (match-beginning 1)) (substring s (match-end 1)))
      s)))

(defun my/assignments-calendar-source ()
  ;; Bindings live inside :data so they also apply when calfw re-fetches on
  ;; month navigation, not just on first open.
  (make-cfw:source
   :name "Assignments"
   :color "#c0392b"
   :data (lambda (begin end)
           (let ((cfw:org-icalendars (list my/assignments-file))
                 (cfw:org-agenda-schedule-args '(:deadline))
                 (org-deadline-warning-days 0)
                 (org-agenda-skip-deadline-if-done t)
                 (cfw:org-schedule-summary-transformer
                  #'my/assignments-calendar-summary))
             (cfw:org-schedule-period-to-calendar begin end)))))

(defun my/assignments-calendar ()
  "Month calendar of open myCourses deadlines."
  (interactive)
  (require 'calfw-org)
  (let ((cp (cfw:create-calendar-component-buffer
             :view 'month
             :contents-sources (list (my/assignments-calendar-source))
             :custom-map cfw:org-schedule-map
             :sorter 'cfw:org-schedule-sorter)))
    (switch-to-buffer (cfw:cp-get-buffer cp))))


(my/leader "o C" '("Assignments calendar" . my/assignments-calendar))

(defun my/org-insert-vocab ()
  "Insert a VOCAB entry skeleton."
  (interactive)
  (insert "VOCAB\n  - Definition: \n  - Example: \n"))

(with-eval-after-load 'org
  (my/local org-mode-map "v" '("Insert VOCAB entry" . my/org-insert-vocab)))

(defun collect-vocab-entries ()
  "Collect all VOCAB entries (as ** subheadings) from org files and save them in a new document."
  (interactive)
  (let ((output-file "~/vocab-collection.org")  ;; Change this path to where you want the document saved
        (vocab-entries '()))
    ;; Loop through all org files in the 'school/Econ' directory
    (dolist (file (directory-files-recursively "~/school/Econ/" "\\.org$"))
      (with-temp-buffer
        (insert-file-contents file)
        (org-mode)
        ;; Search for all ** VOCAB entries
        (goto-char (point-min))
        (while (re-search-forward "^\\*\\* VOCAB" nil t)
          (let ((definition nil)
                (example nil)
                (related-vocab nil))
            ;; Search for list items under VOCAB (Definition, Example, Related Vocab)
            (save-excursion
              (when (re-search-forward "^- Definition" nil t)
                (setq definition (buffer-substring-no-properties
                                  (line-beginning-position)
                                  (progn (org-end-of-item) (point)))))
              (when (re-search-forward "^- Example" nil t)
                (setq example (buffer-substring-no-properties
                               (line-beginning-position)
                               (progn (org-end-of-item) (point)))))
              (when (re-search-forward "^- Related Vocab" nil t)
                (setq related-vocab (buffer-substring-no-properties
                                     (line-beginning-position)
                                     (progn (org-end-of-item) (point))))))
            ;; Store the entry
            (push (list :definition definition
                        :example example
                        :related-vocab related-vocab)
                  vocab-entries)))))

    ;; Write vocab entries to the output file
    (with-temp-file output-file
      (insert "#+TITLE: Collected Vocab Entries\n\n")
      (dolist (entry vocab-entries)
        (insert "** VOCAB\n")
        (when-let* ((definition (plist-get entry :definition)))
          (insert "*** Definition\n" definition "\n"))
        (when-let* ((example (plist-get entry :example)))
          (insert "*** Example\n" example "\n"))
        (when-let* ((related-vocab (plist-get entry :related-vocab)))
          (insert "*** Related Vocab\n" related-vocab "\n"))
        (insert "\n")))))

(with-eval-after-load 'org
  (setq org-html-head ""
        org-html-postamble nil
        org-html-preamble t
        org-html-head-include-default-style nil)

  ;; Custom HTML export settings with new CSS and footer
  (setq org-html-postamble-format
        '(("en" "<footer><p class='author'>Author: %a</p><p class='date'>Created: %d</p></footer>")))

  (setq org-html-head
        "<style>
          /* Custom CSS */
          body { font-family: 'Roboto', 'Open Sans', sans-serif; max-width: 60em; margin: 0 auto; padding: 2em; background-color: #f9f9f9; color: #333; line-height: 1.6; font-size: 0.9em; }
          h1, h2, h3, h4 { color: #2c3e50; margin-top: 1.5em; border-bottom: 2px solid #ecf0f1; padding-bottom: 0.5em; }
          p, li { font-size: 1em; line-height: 1.6; margin-bottom: 1em; }
          code, pre { background-color: #f3f4f6; border-radius: 5px; padding: 0.8em; font-family: 'Courier New', monospace; overflow: auto; margin: 1.2em; font-size: 0.85em; }
          blockquote { border-left: 4px solid #3498db; padding-left: 1em; color: #555; font-style: italic; background-color: #f4f7f9; margin: 1em 0; }
          table { border-collapse: collapse; width: 100%; }
          td, th { border: 1px solid #ddd; padding: 8px; text-align: left; }
          th { background-color: #f2f2f2; font-weight: bold; }
          .todo { font-family: monospace; color: red; }
          .VOCAB { font-family: monospace; color: #6879D0; }
          .done { font-family: monospace; color: green; }
          .priority { font-family: monospace; color: orange; }
        </style>"))

(defun my/desktop-frame-parameters ()
  "Frame parameters that put a new frame on the desktop's display."
  (if (boundp 'pgtk-initialized)
      `((window-system . pgtk) (display . ,(or (getenv "WAYLAND_DISPLAY") "wayland-1")))
    `((window-system . x) (display . ,(or (getenv "DISPLAY") ":0")))))

(defun my/capture--decode (s)
  (if (member s '(nil "" "-")) "" (decode-coding-string (base64-decode-string s) 'utf-8)))

(defun my/capture-browser (kind url title excerpt)
  "Entry point for emacs-capture. KIND is \"link\", \"note\" or \"article\"; the rest base64."
  (let ((url (my/capture--decode url)) (title (my/capture--decode title))
        (excerpt (my/capture--decode excerpt)))
    (pcase kind
      ("article" (my/read-article url title) "saving")
      (_ (my/quick-capture (unless (string-empty-p url) url) title excerpt) "open"))))

;;;; Quick capture frame
(defvar-local my/qc-url nil)
(defvar-local my/qc-title nil)
(defvar-local my/qc-excerpt nil)

(defvar-keymap my/quick-capture-mode-map
  "RET" #'my/quick-capture-save
  "C-c C-c" #'my/quick-capture-save
  "C-g" #'my/quick-capture-cancel
  "C-c C-k" #'my/quick-capture-cancel)

(define-derived-mode my/quick-capture-mode text-mode "Capture")

(evil-define-key* '(normal insert) my/quick-capture-mode-map
  (kbd "RET") #'my/quick-capture-save
  (kbd "<return>") #'my/quick-capture-save)
(evil-define-key* 'normal my/quick-capture-mode-map
  (kbd "<escape>") #'my/quick-capture-cancel
  "q" #'my/quick-capture-cancel)

(defun my/quick-capture (&optional url title excerpt)
  "Open the capture frame. With URL, the line typed becomes a note on that link."
  (let* ((buf (get-buffer-create "*quick-capture*"))
         (frame (make-frame
                 `((name . "quick-capture") (width . 80) (height . 4)
                   (minibuffer . nil) (unsplittable . t) (internal-border-width . 18)
                   ,@(my/desktop-frame-parameters)))))
    (with-current-buffer buf
      (my/quick-capture-mode)
      (erase-buffer)
      (setq my/qc-url url my/qc-title title my/qc-excerpt excerpt
            mode-line-format nil
            header-line-format
            (if url
                (concat (propertize " Link  " 'face 'bold)
                        (propertize (truncate-string-to-width
                                     (if (string-empty-p title) url title) 60 nil nil "…")
                                    'face 'font-lock-comment-face))
              (propertize " Note" 'face 'bold))))
    (select-frame-set-input-focus frame)
    (with-selected-frame frame
      (switch-to-buffer buf)
      (set-window-dedicated-p nil t)
      (when (fboundp 'evil-insert-state) (evil-insert-state)))))

(defun my/quick-capture--close ()
  (let ((frame (selected-frame)))
    (kill-buffer "*quick-capture*")
    (when (equal (frame-parameter frame 'name) "quick-capture")
      (delete-frame frame))))

(defun my/quick-capture-cancel ()
  (interactive)
  (my/quick-capture--close))

(defun my/quick-capture-save ()
  (interactive)
  (let ((text (string-trim (buffer-string)))
        (url my/qc-url) (title my/qc-title) (excerpt my/qc-excerpt))
    (if (and (string-empty-p text) (not url))
        (my/quick-capture--close)
      (my/inbox-add text url title excerpt)
      (my/quick-capture--close)
      (message "Saved to inbox"))))

(defun my/inbox-add (text &optional url title excerpt)
  "Prepend TEXT to inbox.org: a TODO, or with URL a + item under * Links."
  (with-current-buffer (find-file-noselect (expand-file-name "inbox.org" org-directory))
    (save-excursion
      (goto-char (point-min))
      (if url
          (progn
            (unless (re-search-forward "^\\* Links[ \t]*$" nil t)
              (goto-char (point-max))
              (insert (if (bolp) "" "\n") "\n* Links"))
            (end-of-line)
            (insert "\n+ " (org-link-make-string
                            url (if (string-empty-p title) url
                                  (replace-regexp-in-string "[][]" "" title)))
                    (format-time-string " [%Y-%m-%d %a]")
                    (if (string-empty-p text) "" (concat "\n  " text))
                    (if (string-empty-p excerpt) ""
                      (concat "\n  #+begin_quote\n"
                              (replace-regexp-in-string "^" "  " excerpt)
                              "\n  #+end_quote"))))
        (unless (re-search-forward "^\\*" nil t) (goto-char (point-max)))
        (beginning-of-line)
        (insert "* TODO " text "\n" (format-time-string "[%Y-%m-%d %a %H:%M]") "\n")))
    (save-buffer)))

(defun my/inbox-links ()
  "(TITLE . URL) for each + item under inbox.org's * Links."
  (with-temp-buffer
    (insert-file-contents (expand-file-name "inbox.org" org-directory))
    (let (links)
      (when (re-search-forward "^\\* Links[ \t]*$" nil t)
        (let ((end (save-excursion (if (re-search-forward "^\\* " nil t) (point) (point-max)))))
          (while (re-search-forward "^[+-] \\[\\[\\([^]]+\\)\\]\\[\\([^]]+\\)\\]\\]" end t)
            (push (cons (match-string 2) (match-string 1)) links))))
      (nreverse links))))


(defun my/inbox-quick (text)
  "Add TEXT to the inbox as a TODO, from the minibuffer."
  (interactive "sInbox: ")
  (unless (string-blank-p text)
    (my/inbox-add (string-trim text))
    (message "Saved to inbox")))

(my/leader "x" '("Quick inbox line" . my/inbox-quick))

(with-eval-after-load 'org-capture
  (setq org-capture-templates
        '(("i" "Inbox" entry (file "inbox.org")
           "* TODO %?\n%U\n%a" :prepend t)
          ("n" "Note" entry (file "inbox.org")
           "* %?\n%U\n%i" :prepend t)
          ("j" "Journal" entry (file+olp+datetree "journal.org")
           "* %<%H:%M> %?" :empty-lines 1)
          ("m" "Meeting" entry (file "inbox.org")
           "* %? :meeting:\n%U\n- With: \n** Notes\n** Actions\n" :prepend t)))
  (add-hook 'org-capture-mode-hook #'evil-insert-state))

(my/leader "X" '("Capture..." . org-capture)
           "n j" '("Journal entry" . (lambda () (interactive) (org-capture nil "j"))))

(defvar my/everywhere-terminal-apps '("Alacritty" "foot" "kitty" "org.wezfurlong.wezterm" "com.mitchellh.ghostty")
  "sway app ids where Ctrl+C / Ctrl+V are not copy and paste.")

(defvar-local my/everywhere--target nil
  "(CON-ID . APP) of the window this buffer's text goes back to.")

(defun my/sway (&rest args)
  "Run swaymsg with ARGS and return its output."
  (unless (getenv "SWAYSOCK")
    (when-let* ((socket (car (file-expand-wildcards
                              (format "/run/user/%d/sway-ipc.*.sock" (user-uid))))))
      (setenv "SWAYSOCK" socket)))
  (with-output-to-string
    (with-current-buffer standard-output
      (apply #'call-process "swaymsg" nil t nil args))))

(defun my/sway-focused ()
  "(CON-ID . APP) of the focused sway window, or nil."
  (let ((tree (json-parse-string (my/sway "-t" "get_tree")
                                 :object-type 'alist :array-type 'list))
        found)
    (named-let walk ((node tree))
      (cond (found nil)
            ((eq (alist-get 'focused node) t) (setq found node))
            (t (dolist (child (append (alist-get 'nodes node) (alist-get 'floating_nodes node)))
                 (walk child)))))
    (when found
      (let ((app (alist-get 'app_id found))
            (class (alist-get 'class (alist-get 'window_properties found))))
        (cons (alist-get 'id found)
              (cond ((stringp app) app) ((stringp class) class) (t "")))))))

(defun my/clipboard (&optional primary)
  "Text on the Wayland clipboard (or the PRIMARY selection), or an empty string."
  (with-output-to-string
    (with-current-buffer standard-output
      (apply #'call-process "wl-paste" nil '(t nil) nil
             (if primary '("-n" "-p") '("-n"))))))

(defun my/clipboard-set (text)
  (with-temp-buffer
    (insert text)
    (call-process-region (point-min) (point-max) "wl-copy")))

(defun my/everywhere--selection (app)
  "Text currently selected in the focused window of APP."
  (if (member app my/everywhere-terminal-apps)
      (my/clipboard t)
    (let ((saved (my/clipboard)))
      (call-process "wl-copy" nil nil nil "--clear")
      (call-process "wtype" nil nil nil "-M" "ctrl" "c" "-m" "ctrl")
      (sleep-for 0.12)
      (prog1 (my/clipboard)
        (unless (string-empty-p saved) (my/clipboard-set saved))))))

(defvar-keymap my/everywhere-mode-map
  "C-c C-c" #'my/everywhere-finish
  "C-c C-k" #'my/everywhere-abort)

(define-derived-mode my/everywhere-mode text-mode "Everywhere"
  "Write here, paste there."
  (my/prose)
  (setq-local header-line-format
              (concat (propertize " Emacs Everywhere" 'face 'bold)
                      (propertize "   C-c C-c paste back · C-c C-k cancel" 'face 'shadow))
              mode-line-format nil))

(evil-define-key* 'normal my/everywhere-mode-map
  "ZZ" #'my/everywhere-finish
  "ZQ" #'my/everywhere-abort)

(defun my/everywhere ()
  "Edit text for the focused window in an Emacs frame.  Called by sway (Super+i)."
  (interactive)
  (let* ((target (my/sway-focused))
         (text (if target (my/everywhere--selection (cdr target)) ""))
         (buf (generate-new-buffer "*everywhere*"))
         (frame (make-frame `((name . "Emacs Everywhere") (width . 92) (height . 22)
                              (minibuffer . nil) (unsplittable . t)
                              (internal-border-width . 14)
                              ,@(my/desktop-frame-parameters)))))
    (with-current-buffer buf
      (my/everywhere-mode)
      (setq my/everywhere--target target)
      (insert text))
    (select-frame-set-input-focus frame)
    (with-selected-frame frame
      (switch-to-buffer buf)
      (set-window-dedicated-p nil t)
      (goto-char (point-max))
      (evil-insert-state))
    "open"))

(defun my/everywhere--close ()
  (let ((frame (selected-frame))
        (buf (current-buffer)))
    (when (equal (frame-parameter frame 'name) "Emacs Everywhere")
      (delete-frame frame))
    (kill-buffer buf)))

(defun my/everywhere-abort ()
  "Close the frame; paste nothing."
  (interactive)
  (my/everywhere--close))

(defun my/everywhere-finish ()
  "Paste this buffer's text into the window it was opened from."
  (interactive)
  (let ((text (string-trim-right (buffer-string)))
        (target my/everywhere--target))
    (my/everywhere--close)
    (my/clipboard-set text)
    (when target
      (my/sway (format "[con_id=%d] focus" (car target)))
      (run-at-time 0.2 nil
                   (lambda ()
                     (if (member (cdr target) my/everywhere-terminal-apps)
                         (call-process "wtype" nil nil nil "-M" "ctrl" "-M" "shift" "v"
                                       "-m" "shift" "-m" "ctrl")
                       (call-process "wtype" nil nil nil "-M" "ctrl" "v" "-m" "ctrl")))))))

;; sway's Super+i binding calls (emacs-everywhere), the old package's command.
(defalias 'emacs-everywhere #'my/everywhere)

(defvar my/reading-dir "~/org/reading/"
  "The library: one org file per saved article.")

(defvar-local my/reading--cookie nil)

(define-minor-mode my/reading-mode
  "Long-form reading: serif face, narrow centred column, open leading."
  :lighter nil
  (if my/reading-mode
      (progn
        (unless (bound-and-true-p buffer-face-mode) (my/prose))
        (setq my/reading--cookie
              (face-remap-add-relative 'variable-pitch :family my/font-serif :height 1.12))
        (setq-local olivetti-body-width 74
                    line-spacing 0.3)
        (olivetti-mode 1))
    (when my/reading--cookie
      (face-remap-remove-relative my/reading--cookie)
      (setq my/reading--cookie nil))
    (kill-local-variable 'olivetti-body-width)
    (kill-local-variable 'line-spacing)
    (olivetti-mode -1)))

(defun my/reading-maybe ()
  "Turn the reading view on for files in the library."
  (when (and buffer-file-name
             (file-in-directory-p buffer-file-name my/reading-dir)
             (not (string= (file-name-nondirectory buffer-file-name) "marginalia.org")))
    (my/reading-mode 1)))
(add-hook 'org-mode-hook #'my/reading-maybe 80)

(my/leader "r" "reading"
           "t R" '("Reading view" . my/reading-mode))

(use-package elfeed
  :ensure t
  :commands (elfeed elfeed-update)
  :init
  (setq elfeed-db-directory (my/var "elfeed/db/")
        elfeed-enclosure-default-dir (expand-file-name "~/Downloads/")
        elfeed-search-title-max-width 100
        elfeed-show-entry-switch #'my/elfeed-show-switch
        elfeed-show-entry-delete #'elfeed-kill-buffer)
  :hook (elfeed-show-mode . my/reading-mode)
  :config
  (evil-define-key* 'normal elfeed-show-mode-map
    "R"  #'my/elfeed-fulltext
    "S"  #'my/elfeed-save
    "go" #'my/elfeed-eww
    "gO" #'my/elfeed-firefox
    "C"  #'my/elfeed-comments)
  (evil-define-key* 'normal elfeed-search-mode-map
    "S"  #'my/elfeed-save
    "go" #'my/elfeed-eww
    "gO" #'my/elfeed-firefox
    "C"  #'my/elfeed-comments))

(use-package elfeed-org
  :ensure t
  :after elfeed
  :init (setq rmh-elfeed-org-files (list (expand-file-name "~/org/elfeed.org")))
  :config (elfeed-org))

(defvar my/feeds-stale-after 3600
  "Fetch feeds on opening when the last fetch is older than this many seconds.")

(defun my/feeds ()
  "Open the feed list, fetching first if it has gone stale."
  (interactive)
  (elfeed)
  (when (> (- (float-time) (elfeed-db-last-update)) my/feeds-stale-after)
    (elfeed-update)))

(evil-ex-define-cmd "rss" #'my/feeds)
(my/leader "r f" '("Feeds" . my/feeds)
           "o n" '("Feeds" . my/feeds))

;; Full text: many feeds only ship a teaser. Fetch the post's page, keep the readable part
;; (eww's extractor, same as R in eww) and render it in place of the summary.
(defvar my/elfeed-fulltext-below 1500
  "Auto-fetch the full article when the feed's visible text is shorter than this many characters.
Config policy: teasers run a few hundred characters, full posts several thousand.")

(defvar my/elfeed-junk-re
  "share\\|social\\|newsletter\\|subscri\\|related\\|promo\\|comment\\|sidebar\\|breadcrumb\\|\\bnav\\|footer\\|header\\|paywall\\|cta"
  "Elements whose class or id matches this are dropped before extracting the article.")

(defun my/elfeed--prune (node)
  "Copy of DOM NODE without page chrome (nav, share bars, sign-up boxes)."
  (if (not (consp node))
      node
    (unless (or (memq (dom-tag node) '(nav header footer aside form button svg script style noscript iframe))
                (string-match-p my/elfeed-junk-re
                                (format "%s %s" (or (dom-attr node 'class) "") (or (dom-attr node 'id) ""))))
      `(,(dom-tag node) ,(dom-attributes node)
        ,@(delq nil (mapcar #'my/elfeed--prune (dom-children node)))))))

(defun my/elfeed--text-length (html)
  "Length of the visible text in HTML."
  (with-temp-buffer
    (insert html)
    (length (string-trim (dom-texts (libxml-parse-html-region (point-min) (point-max)))))))

(defun my/elfeed--fetch-readable (url callback)
  "Fetch URL and call CALLBACK with the readable part of its DOM, or nil."
  (require 'eww)
  (let ((url-user-agent "Mozilla/5.0 (X11; Linux x86_64; rv:140.0) Gecko/20100101 Firefox/140.0"))
    (url-retrieve
     url
     (lambda (status)
       (let ((dom (unless (plist-get status :error)
                    (set-buffer-multibyte t)
                    (goto-char (point-min))
                    (when (re-search-forward "\r?\n\r?\n" nil t)
                      (decode-coding-region (point) (point-max) 'utf-8)
                      (libxml-parse-html-region (point) (point-max))))))
         (kill-buffer)
         (funcall callback (and dom (eww-readable-dom (my/elfeed--prune dom))))))
     nil t)))

(defun my/elfeed-fulltext ()
  "Replace this entry's feed summary with the readable part of its web page."
  (interactive)
  (let* ((entry elfeed-show-entry)
         (buf (current-buffer))
         (url (elfeed-entry-link entry)))
    (message "Fetching full article...")
    (my/elfeed--fetch-readable
     url
     (lambda (readable)
       (cond
        ((not (buffer-live-p buf)))
        ((not readable) (message "Couldn't extract the article (paywall?); go opens it in Firefox"))
        (t (with-current-buffer buf
             (when (eq elfeed-show-entry entry)
               (let ((inhibit-read-only t)
                     (shr-base (shr-parse-base url)))
                 (goto-char (point-min))
                 (re-search-forward "^$" nil t)
                 (delete-region (point) (point-max))
                 (insert "\n")
                 (shr-insert-document readable)
                 (my/elfeed--remember-page-length entry readable)
                 (my/elfeed--show-length)
                 (goto-char (point-min))
                 (message "Full article loaded"))))))))))

;; Stay in Emacs: go opens the post's page in eww (R there for reader view), gO in Firefox,
;; C opens the Lobsters/HN discussion in eww.
(defun my/elfeed--entry ()
  (if (derived-mode-p 'elfeed-show-mode) elfeed-show-entry (elfeed-search-selected t)))

(defun my/elfeed-eww ()
  "Open the entry's link in eww."
  (interactive)
  (let ((entry (my/elfeed--entry)))
    (when (derived-mode-p 'elfeed-search-mode)
      (elfeed-untag entry 'unread)
      (elfeed-search-update-entry entry))
    (eww (elfeed-entry-link entry))))

(defun my/elfeed-firefox ()
  "Open the entry's link in the main Firefox."
  (interactive)
  (browse-url-xdg-open (elfeed-entry-link (my/elfeed--entry))))

(defun my/elfeed-comments ()
  "Open the entry's discussion page (Lobsters, Hacker News) in eww."
  (interactive)
  (let ((html (or (elfeed-deref (elfeed-entry-content (my/elfeed--entry))) "")))
    (if (string-match "href=\"\\(https://\\(?:lobste\\.rs/s/\\|news\\.ycombinator\\.com/item\\)[^\"]*\\)\"" html)
        (eww (match-string 1 html))
      (message "No discussion link in this entry"))))

;; shr only scales images to fit when the buffer is already in a window, and elfeed renders
;; before switching, so render again once the post is on screen.
(defun my/elfeed-show-switch (buf)
  (switch-to-buffer buf)
  (elfeed-show-refresh)
  (let ((content (elfeed-deref (elfeed-entry-content elfeed-show-entry))))
    (when (and (elfeed-entry-link elfeed-show-entry)
               (< (my/elfeed--text-length (or content "")) my/elfeed-fulltext-below))
      (my/elfeed-fulltext))))

(defvar my/elfeed-default-filter "@1-week-ago +unread")

(defvar my/elfeed-views
  '(("Unread, this week"   . "@1-week-ago +unread")
    ("Tech & code"         . "@1-week-ago +unread +tech")
    ("Emacs"               . "@1-month-ago +unread +emacs")
    ("New York"            . "@1-week-ago +unread +ny")
    ("Policy, econ, tax"   . "@1-week-ago +unread +policy")
    ("Tech culture"        . "@1-week-ago +unread +culture")
    ("Longform"            . "@1-month-ago +unread +longform")
    ("Design & data"       . "@1-month-ago +unread +design")
    ("Clothes, food, music". "@1-month-ago +unread +life")
    ("HN & Lobsters"       . "@1-week-ago +unread +agg")
    ("Quiet (no HN/Lobsters)" . "@1-week-ago +unread -agg")
    ("Starred"             . "+star")
    ("Everything, 2 weeks" . "@2-weeks-ago"))
  "Named elfeed filters for `my/elfeed-view'.")

(defun my/elfeed-view (name)
  "Switch the elfeed list to the saved view NAME."
  (interactive (list (completing-read "View: " (mapcar #'car my/elfeed-views) nil t)))
  (elfeed-search-set-filter (cdr (assoc name my/elfeed-views)))
  (goto-char (point-min)))

(defun my/elfeed-default-view ()
  (interactive)
  (elfeed-search-set-filter my/elfeed-default-filter)
  (goto-char (point-min)))

(defun my/elfeed-mark-all-read ()
  "Mark every entry in the current list as read."
  (interactive)
  (let ((n (length elfeed-search-entries)))
    (elfeed-untag elfeed-search-entries 'unread)
    (elfeed-search-update :force)
    (message "Marked %d entries read" n)))

(defun my/elfeed-toggle-star ()
  (interactive)
  (if (derived-mode-p 'elfeed-show-mode)
      (if (elfeed-tagged-p 'star elfeed-show-entry)
          (elfeed-show-untag 'star)
        (elfeed-show-tag 'star))
    (elfeed-search-toggle-all 'star)))

(with-eval-after-load 'elfeed
  (setq elfeed-search-filter my/elfeed-default-filter)
  (defface my/elfeed-star  '((t :inherit warning :weight bold)) "Starred elfeed entries.")
  (defface my/elfeed-tech  '((t :inherit font-lock-function-name-face)) "")
  (defface my/elfeed-ny    '((t :inherit font-lock-string-face)) "")
  (defface my/elfeed-policy '((t :inherit font-lock-constant-face)) "")
  (defface my/elfeed-longform '((t :inherit font-lock-doc-face)) "")
  (setq elfeed-search-face-alist
        '((star my/elfeed-star)
          (tech my/elfeed-tech)
          (ny my/elfeed-ny)
          (policy my/elfeed-policy)
          (longform my/elfeed-longform)
          (unread elfeed-search-unread-title-face)))
  (evil-define-key* 'normal elfeed-search-mode-map
    "f" #'my/elfeed-view
    "F" #'my/elfeed-default-view
    "A" #'my/elfeed-mark-all-read
    "m" #'my/elfeed-toggle-star)
  (evil-define-key* 'visual elfeed-search-mode-map "m" #'my/elfeed-toggle-star)
  (evil-define-key* 'normal elfeed-show-mode-map "m" #'my/elfeed-toggle-star))

(defvar my/elfeed-wpm 238
  "Reading speed in words per minute.
Basis: Brysbaert 2019 meta-analysis, silent reading of English non-fiction (238 wpm).")

(defvar my/elfeed--length-cache (make-hash-table :test #'equal)
  "Entry id -> (WORDS PARAS SOURCE) computed from the feed's own content.")

(defun my/elfeed--count-html (html)
  "Return (WORDS PARAS) for HTML."
  (with-temp-buffer
    (insert html)
    (goto-char (point-min))
    (let ((paras (how-many "<p[ >]" (point-min) (point-max))))
      (while (re-search-forward "<[^>]*>" nil t) (replace-match " "))
      (when (zerop paras)
        (setq paras (1+ (how-many "\n[ \t]*\n[ \t]*[^ \t\n]" (point-min) (point-max)))))
      (list (count-words (point-min) (point-max)) paras))))

(defun my/elfeed--remember-page-length (entry dom)
  "Store the length of the fetched article DOM on ENTRY."
  (setf (elfeed-meta entry :my-length)
        (list (length (split-string (dom-texts dom " ") "[[:space:]]+" t))
              (length (dom-by-tag dom 'p))
              'page)))

(defun my/elfeed--length (entry)
  "(WORDS PARAS SOURCE) for ENTRY; SOURCE is `page' (fetched article) or `feed'."
  (or (elfeed-meta entry :my-length)
      (let ((id (elfeed-entry-id entry)))
        (or (gethash id my/elfeed--length-cache)
            (puthash id
                     (append (my/elfeed--count-html
                              (or (elfeed-deref (elfeed-entry-content entry)) ""))
                             '(feed))
                     my/elfeed--length-cache)))))

(defun my/elfeed--teaser-p (entry)
  (pcase-let ((`(,words ,_ ,source) (my/elfeed--length entry)))
    (and (eq source 'feed)
         ;; same threshold the auto full-text fetch uses (characters ~ 6 per word)
         (< (* words 6) my/elfeed-fulltext-below))))

(defun my/elfeed--minutes (words)
  (max 1 (round words (float my/elfeed-wpm))))

(defun my/elfeed--length-string (entry)
  (pcase-let ((`(,words ,paras ,_) (my/elfeed--length entry)))
    (format "%d words · %d ¶ · %d min read%s"
            words paras (my/elfeed--minutes words)
            (if (my/elfeed--teaser-p entry) "  (feed teaser only)" ""))))

(defun my/elfeed--show-length ()
  "Put or refresh the Length: line in the current post's header."
  (when elfeed-show-entry
    (let ((inhibit-read-only t)
          (end (save-excursion (goto-char (point-min)) (re-search-forward "^$" nil t))))
      (save-excursion
        (goto-char (point-min))
        (when (re-search-forward "^Length: .*\n" end t)
          (replace-match ""))
        (goto-char (point-min))
        (when (re-search-forward "^Link: .*\n" end t)
          (insert (propertize "Length: " 'face 'message-header-name)
                  (propertize (my/elfeed--length-string elfeed-show-entry)
                              'face 'message-header-other)
                  "\n"))))))

(defun my/elfeed-search-print-entry (entry)
  "Default elfeed line with a minutes-to-read column after the date."
  (let ((start (point)))
    (elfeed-search-print-entry--default entry)
    (save-excursion
      (goto-char start)
      (forward-char (1+ (length (elfeed-search-format-date (elfeed-entry-date entry)))))
      (insert (propertize
               (if (my/elfeed--teaser-p entry)
                   "   · "
                 (format "%3dm " (my/elfeed--minutes (car (my/elfeed--length entry)))))
               'face 'elfeed-search-date-face)))))

;; Teasers: fetch their pages in the background so the list can show a real length.
(defvar my/elfeed-length-jobs 4
  "Page fetches in flight at once. Config policy: fast enough for a 300-post list, gentle on one site.")

(defvar my/elfeed-length-timeout 30
  "Seconds before a page fetch is given up. Config policy; url-retrieve has no timeout of its own.")

(defvar my/elfeed--length-queue nil)
(defvar my/elfeed--length-running 0)

(defun my/elfeed--length-wanted-p (entry)
  (and (elfeed-entry-link entry)
       (not (elfeed-meta entry :my-length-failed))
       (my/elfeed--teaser-p entry)))

(defun my/elfeed--length-done (entry readable)
  (if readable
      (my/elfeed--remember-page-length entry readable)
    (setf (elfeed-meta entry :my-length-failed) t))
  (when-let* ((buf (get-buffer "*elfeed-search*")))
    (with-current-buffer buf (elfeed-search-update-entry entry))))

(defun my/elfeed--length-pump ()
  (while (and my/elfeed--length-queue (< my/elfeed--length-running my/elfeed-length-jobs))
    (let ((entry (pop my/elfeed--length-queue))
          (done nil))
      (when (my/elfeed--length-wanted-p entry)
        (cl-incf my/elfeed--length-running)
        (let ((finish (lambda (readable)
                        (unless done
                          (setq done t)
                          (cl-decf my/elfeed--length-running)
                          (ignore-errors (my/elfeed--length-done entry readable))
                          (my/elfeed--length-pump)))))
          (run-at-time my/elfeed-length-timeout nil finish nil)
          (condition-case nil
              (my/elfeed--fetch-readable (elfeed-entry-link entry) finish)
            (error (funcall finish nil))))))))

(defun my/elfeed-fetch-lengths ()
  "Look up the real length of every teaser in the current list, in the background."
  (interactive)
  (setq my/elfeed--length-queue (seq-filter #'my/elfeed--length-wanted-p elfeed-search-entries))
  (when (called-interactively-p 'any)
    (message "Fetching lengths for %d teasers" (length my/elfeed--length-queue)))
  (my/elfeed--length-pump))

(with-eval-after-load 'elfeed
  (setq elfeed-search-print-entry-function #'my/elfeed-search-print-entry)
  (add-hook 'elfeed-search-update-hook #'my/elfeed-fetch-lengths)
  (evil-define-key* 'normal elfeed-search-mode-map "L" #'my/elfeed-fetch-lengths)
  (advice-add 'elfeed-show-refresh--mail-style :after #'my/elfeed--show-length))

(defun my/reading-files ()
  "Saved articles; marginalia.org is org-remark's notes file, not an article."
  (seq-remove (lambda (f) (string= (file-name-nondirectory f) "marginalia.org"))
              (directory-files my/reading-dir t "\\.org\\'")))

(defun my/read-article--file (url title)
  "Existing reading file for URL, or a new path built from TITLE."
  (or (seq-find (lambda (f)
                  (with-temp-buffer
                    (insert-file-contents f nil 0 1000)
                    (search-forward (concat ":URL: " url "\n") nil t)))
                (my/reading-files))
      (expand-file-name
       (format "%s-%s.org" (format-time-string "%Y-%m-%d")
               (let ((slug (replace-regexp-in-string
                            "[^a-z0-9]+" "-" (downcase (if (string-empty-p title) url title)))))
                 (string-trim (truncate-string-to-width slug 60) "-" "-")))
       my/reading-dir)))

(defun my/read-article--org (dom &optional title)
  "Readable DOM as org text, headings pushed below the file's own.
Anything before the last heading repeating TITLE is page chrome and is dropped."
  (with-temp-buffer
    (dom-print dom)
    (call-process-region (point-min) (point-max) "pandoc" t t nil
                         "-f" "html" "-t" "org" "--wrap=none" "--shift-heading-level-by=1")
    (goto-char (point-min))
    (while (re-search-forward "^[ \t]*:PROPERTIES:\n\\(?:[ \t]*:[A-Z_]+:.*\n\\)*?[ \t]*:END:\n" nil t)
      (replace-match ""))
    ;; <br>-built pages: pandoc's \\ line breaks become plain paragraph breaks
    (goto-char (point-min))
    (while (re-search-forward "[ \t]*\\\\\\\\[ \t]*$" nil t) (replace-match ""))
    (goto-char (point-min))
    (while (re-search-forward "\n\\{3,\\}" nil t) (replace-match "\n\n"))
    (when (and title (> (length title) 12))
      (goto-char (point-min))
      (let ((re (concat "^\\*+ +\\**" (regexp-quote (substring title 0 (min 40 (length title))))))
            (limit (* 6 (/ (point-max) 10)))
            cut)
        (while (re-search-forward re limit t) (setq cut (line-beginning-position 2)))
        (when cut (delete-region (point-min) cut))))
    (string-trim (buffer-string))))

(defun my/read-article (url title &optional open)
  "Save URL's readable text to `my/reading-dir' as org, with a Notes heading.
With OPEN, visit the file when it's ready instead of sending a notification."
  (make-directory my/reading-dir t)
  (let* ((file (my/read-article--file url title))
         (finish (lambda (msg) (if open (find-file file) (my/read-article--done file msg)))))
    (if (file-exists-p file)
        (funcall finish "Already saved")
      (when open (message "Fetching %s..." (if (string-empty-p title) url title)))
      (my/elfeed--fetch-readable
       url
       (lambda (readable)
         (with-temp-file file
           (insert "#+title: " (if (string-empty-p title) url title) "\n"
                   "#+startup: showeverything\n"
                   ":PROPERTIES:\n:URL: " url "\n:SAVED: "
                   (format-time-string "[%Y-%m-%d %a %H:%M]") "\n:END:\n\n"
                   "* Notes\n\n* Article\n"
                   (if readable
                       (my/read-article--org readable title)
                     (concat "Couldn't extract the text (paywall or JS page). [[" url "][Open it]]"))
                   "\n"))
         (funcall finish (if readable "Saved for reading" "Saved link only")))))))

(defun my/read-article--done (file msg)
  (call-process "notify-send" nil 0 nil msg
                (with-temp-buffer (insert-file-contents file nil 0 300)
                                  (if (re-search-forward "^#\\+title: \\(.*\\)" nil t)
                                      (match-string 1) file))))

(defun my/reading-list ()
  "Pick a saved article (newest first) or an inbox link; links are fetched on pick."
  (interactive)
  (make-directory my/reading-dir t)
  (let* ((dim (lambda (s) (propertize (concat "  " s) 'face 'font-lock-comment-face)))
         (saved (mapcar (lambda (f)
                          (with-temp-buffer
                            (insert-file-contents f nil 0 600)
                            (list (concat (if (re-search-forward "^#\\+title: \\(.*\\)" nil t)
                                              (match-string 1) (file-name-base f))
                                          (funcall dim (substring (file-name-base f) 0 10)))
                                  :file f
                                  :url (progn (goto-char (point-min))
                                              (and (re-search-forward "^:URL: \\(.*\\)" nil t)
                                                   (match-string 1))))))
                        (sort (my/reading-files)
                              (lambda (a b) (string> (file-name-nondirectory a)
                                                     (file-name-nondirectory b))))))
         (saved-urls (mapcar (lambda (c) (plist-get (cdr c) :url)) saved))
         (links (seq-keep (lambda (l)
                            (unless (member (cdr l) saved-urls)
                              (list (concat (car l) (funcall dim "inbox link"))
                                    :url (cdr l) :title (car l))))
                          (my/inbox-links)))
         (cands (append saved links)))
    (if (not cands)
        (message "Nothing saved yet: ,a in Firefox saves an article, ,c a link")
      (let* ((pick (cdr (assoc (completing-read
                                "Read: " (lambda (str pred action)
                                           (if (eq action 'metadata)
                                               '(metadata (display-sort-function . identity))
                                             (complete-with-action action cands str pred)))
                                nil t)
                               cands))))
        (if (plist-get pick :file)
            (find-file (plist-get pick :file))
          (my/read-article (plist-get pick :url) (plist-get pick :title) t))))))


(defun my/read-url (url)
  "Save the article at URL to the library and open it."
  (interactive
   (list (read-string
          "Read URL: "
          (or (thing-at-point 'url)
              (let ((clip (string-trim (or (ignore-errors (current-kill 0 t)) ""))))
                (and (string-match-p "\\`https?://[^[:space:]]+\\'" clip) clip))))))
  (my/read-article url (or (my/url-title url) "") t))

(defun my/elfeed-save ()
  "Save this entry to the library and open the copy."
  (interactive)
  (let ((entry (my/elfeed--entry)))
    (my/read-article (elfeed-entry-link entry) (or (elfeed-entry-title entry) "") t)))

(my/leader "r r" '("Read URL" . my/read-url)
           "r l" '("Library" . my/reading-list)
           "n R" '("Reading list" . my/reading-list))

(use-package org-remark
  :ensure t
  :after org
  :config
  (org-remark-global-tracking-mode 1)
  (my/local org-mode-map
            "R h" '("Highlight" . org-remark-mark)
            "R o" '("Note on highlight" . org-remark-open)
            "R v" '("View notes" . org-remark-view)
            "R n" '("Next" . org-remark-view-next)
            "R p" '("Previous" . org-remark-view-prev)
            "R d" '("Delete" . org-remark-delete))
  (evil-define-key* 'normal org-remark-mode-map
    "]r" #'org-remark-view-next
    "[r" #'org-remark-view-prev))

(defun my/highlight (beg end)
  "Highlight the selection (in a saved article, an org file or an EPUB)."
  (interactive "r")
  (unless (or buffer-file-name (derived-mode-p 'nov-mode))
    (user-error "Press S to save this to the library first; highlights live on saved copies"))
  (require 'org-remark)
  (org-remark-mark beg end)
  (when (fboundp 'evil-normal-state) (evil-normal-state)))

(defun my/highlight-note (beg end)
  "Highlight the selection and open its margin note."
  (interactive "r")
  (my/highlight beg end)
  (org-remark-open (max beg (1- end))))

(defun my/highlights ()
  "Open the library's highlights and notes."
  (interactive)
  (find-file (expand-file-name "marginalia.org" my/reading-dir)))

(evil-define-minor-mode-key 'visual 'my/reading-mode
  "H" #'my/highlight
  "N" #'my/highlight-note)
(evil-define-minor-mode-key 'normal 'my/reading-mode
  "N" #'org-remark-open
  "D" #'org-remark-delete
  "]r" #'org-remark-view-next
  "[r" #'org-remark-view-prev)

(my/leader "r h" '("Highlights" . my/highlights))

(setq shr-use-colors nil
      shr-use-fonts t
      shr-max-image-proportion 0.4       ; images never push the text off screen
      shr-fill-text nil                  ; wrap to the window, re-wrap when it resizes
      shr-discard-aria-hidden t
      shr-cookie-policy nil
      eww-search-prefix "https://duckduckgo.com/html/?q="
      eww-bookmarks-directory (my/var "eww/")
      url-privacy-level '(email lastloc))

(add-hook 'eww-mode-hook #'my/reading-mode)

(defun my/eww-save ()
  "Save the page being read to the library and open the copy."
  (interactive)
  (my/read-article (plist-get eww-data :url) (or (plist-get eww-data :title) "") t))

(with-eval-after-load 'eww
  (evil-define-key* 'normal eww-mode-map "S" #'my/eww-save))

(my/leader "r w" '("Browse (eww)" . eww))

(use-package nov
  :ensure t
  :mode ("\\.epub\\'" . nov-mode)
  :init
  (setq nov-save-place-file (my/var "nov-places")
        nov-text-width t)                ; don't hard-wrap: the reading view sets the column
  :hook (nov-mode . my/reading-mode)
  :config
  (with-eval-after-load 'org-remark
    (require 'org-remark-nov)
    (org-remark-nov-mode 1)))

(defun my/feed-discover (url)
  "The feed URL behind URL, or nil."
  (cond
   ((string-match-p "\\(/feed/?\\|\\.xml\\|\\.rss\\|/rss/?\\|atom[^/]*\\)\\'" url) url)
   ((string-match "\\`https?://[^/]+\\.substack\\.com" url)
    (concat (match-string 0 url) "/feed"))
   (t
    (when-let* ((buf (ignore-errors (url-retrieve-synchronously url t t 8))))
      (with-current-buffer buf
        (goto-char (point-min))
        (prog1
            (when (re-search-forward "\r?\n\r?\n" nil t)
              (let* ((dom (libxml-parse-html-region (point) (point-max)))
                     (link (seq-find
                            (lambda (node)
                              (and (equal (dom-attr node 'rel) "alternate")
                                   (string-match-p "rss\\|atom" (or (dom-attr node 'type) ""))))
                            (dom-by-tag dom 'link))))
                (when link
                  (url-expand-file-name (dom-attr link 'href) url))))
          (kill-buffer)))))))

(defun my/feed-categories ()
  "The ** headings of elfeed.org."
  (with-temp-buffer
    (insert-file-contents (expand-file-name "~/org/elfeed.org"))
    (let (found)
      (while (re-search-forward "^\\*\\* \\(.*?\\)\\(?:[ \t]+:[[:alnum:]:_@]+:\\)?[ \t]*$" nil t)
        (push (match-string 1) found))
      (nreverse found))))

(defun my/feed-add (url)
  "Subscribe to the feed behind URL."
  (interactive
   (list (read-string
          "Subscribe to (any page URL): "
          (or (thing-at-point 'url)
              (let ((clip (string-trim (or (ignore-errors (current-kill 0 t)) ""))))
                (and (string-match-p "\\`https?://" clip) clip))))))
  (let* ((feed (or (my/feed-discover (string-trim url))
                   (user-error "No feed found at %s" url)))
         (category (completing-read (format "File %s under: " feed) (my/feed-categories) nil t)))
    (with-current-buffer (find-file-noselect (expand-file-name "~/org/elfeed.org"))
      (save-excursion
        (goto-char (point-min))
        (when (search-forward feed nil t)
          (user-error "Already subscribed to %s" feed))
        (re-search-forward (concat "^\\*\\* " (regexp-quote category)))
        (org-end-of-subtree t)
        (insert "\n*** " feed))
      (save-buffer))
    (message "Subscribed to %s (in %s); G in the feed list fetches it" feed category)))

(my/leader "r a" '("Subscribe to feed" . my/feed-add))

;;; Mail: each From address goes out through its own SMTP server.
;;; Passwords live in ~/.authinfo.gpg, keyed by machine/port/login.
(defvar my/mail-accounts
  ;; The real table is in private.el.  Shape, one row per From address:
  '(("you@example.com" "127.0.0.1" 1025 starttls "you@example.com"))
  "(ADDRESS SERVER PORT STREAM-TYPE LOGIN) per sending address.  First is the default.")

(defvar my/mail-addresses (mapcar #'car my/mail-accounts))

(defun my/mail-send-it ()
  "Send with `smtpmail-send-it' through the server that owns the From address."
  ;; load first: binding smtpmail's vars before it loads makes the let lexical
  (require 'smtpmail)
  (let* ((from (downcase (or (cadr (mail-extract-address-components
                                    (or (message-field-value "From") "")))
                             "")))
         (acct (or (assoc from my/mail-accounts)
                   (user-error "No SMTP account for From: %s" from))))
    (pcase-let ((`(,_ ,server ,port ,stream ,login) acct))
      (let ((smtpmail-smtp-server server)
            (smtpmail-smtp-service port)
            (smtpmail-stream-type stream)
            (smtpmail-smtp-user login))
        (smtpmail-send-it)))))

(setq user-full-name (if (string-empty-p user-full-name) "Max Isaacs" user-full-name)
      user-mail-address (car my/mail-addresses)
      send-mail-function #'my/mail-send-it
      message-send-mail-function #'my/mail-send-it
      ;; envelope sender follows the From header
      mail-specify-envelope-from t
      mail-envelope-from 'header
      message-kill-buffer-on-exit t)

(defun my/mail-choose-from ()
  "Set the From header to one of `my/mail-addresses'."
  (interactive)
  (let ((addr (completing-read "Send from: " my/mail-addresses nil t)))
    (message-replace-header "From" (format "%s <%s>" user-full-name addr))))


(defun my/mail-send-link (to url title)
  "Mail URL, titled TITLE, to TO straight away.
Called by ~/.local/bin/send-to-simon (Tridactyl ,s)."
  (save-window-excursion
    (let ((mail-user-agent 'message-user-agent)
          (message-kill-buffer-on-exit t))
      (message-mail to title)
      (message-goto-body)
      (insert url "\n")
      (message-send-and-exit)))
  title)

(defvar my/notmuch-delete-tags '("+deleted" "-inbox" "-unread")
  "Tags that mean deleted; ~/.local/bin/mail-move then moves the mail to Proton's Trash.")
(defvar my/notmuch-spam-tags '("+spam" "-inbox" "-unread"))
(defvar my/mail-sync-command "~/.local/bin/mail-move; mbsync -a && notmuch new"
  "Move tagged mail to its Proton folder, fetch, index.")

(use-package notmuch
  :commands (notmuch notmuch-search notmuch-tree notmuch-jump-search
             notmuch-mua-new-mail notmuch-mua-mail notmuch-mua-reply
             notmuch-mua-send-and-exit notmuch-refresh-all-buffers)
  :init
  (setq notmuch-fcc-dirs nil               ; Bridge files sent mail itself; an Fcc copy would duplicate it
        notmuch-draft-folder "proton/Drafts" ; drafts sync to the web and the phone
        notmuch-archive-tags '("-inbox" "-unread")
        notmuch-saved-searches
        '((:name "inbox"   :query "tag:inbox"                :key "i")
          (:name "unread"  :query "tag:unread and tag:inbox" :key "u")
          (:name "sent"    :query "tag:sent"                 :key "s")
          (:name "drafts"  :query "tag:draft"                :key "d")
          (:name "all"     :query "*"                        :key "a"))))

(defun my/mail ()
  "Open the inbox in the mail workspace."
  (interactive)
  (my/workspace-switch "mail")
  (delete-other-windows)
  (notmuch-search "tag:inbox"))

(defun my/mail-sync ()
  "Fetch and index mail now, then refresh the mail buffers."
  (interactive)
  (message "Syncing mail...")
  (set-process-sentinel
   (start-process-shell-command "mail-sync" " *mail-sync*" my/mail-sync-command)
   (lambda (process _event)
     (unless (process-live-p process)
       (notmuch-refresh-all-buffers)
       (message "Mail synced%s" (if (zerop (process-exit-status process)) "" " (with errors; see buffer \" *mail-sync*\")"))))))

(defun my/notmuch-delete ()
  "Tag the message or thread at point as deleted and move on."
  (interactive)
  (pcase major-mode
    ('notmuch-search-mode (notmuch-search-tag my/notmuch-delete-tags) (notmuch-search-next-thread))
    ('notmuch-tree-mode (notmuch-tree-tag my/notmuch-delete-tags) (notmuch-tree-next-matching-message))
    ('notmuch-show-mode (notmuch-show-tag my/notmuch-delete-tags) (notmuch-show-next-thread-show))))

(with-eval-after-load 'notmuch
  (dolist (map (list notmuch-search-mode-map notmuch-tree-mode-map notmuch-show-mode-map))
    (evil-define-key* 'normal map "d" #'my/notmuch-delete)
    (my/local map "u" '("Sync mail" . my/mail-sync)
                  "d" '("Delete" . my/notmuch-delete)
                  "c" '("Compose" . notmuch-mua-new-mail))))

(my/leader "o m" '("Mail" . my/mail)
           "o M" '("Compose mail" . notmuch-mua-new-mail))

(defun my/notmuch-flags (fmt result)
  "One glyph per state, for `notmuch-search-result-format'."
  (let ((tags (plist-get result :tags)))
    (format fmt (mapconcat (lambda (p) (if (member (car p) tags) (cdr p) " "))
                           '(("unread" . "●") ("flagged" . "⚑")
                             ("replied" . "↩") ("attachment" . "📎"))
                           ""))))

(with-eval-after-load 'notmuch
  (setq mail-user-agent 'notmuch-user-agent   ; C-x m and friends compose with notmuch
        ;; start screen: just the saved searches, kept fresh
        notmuch-show-logo nil
        notmuch-hello-auto-refresh t
        notmuch-hello-thousands-separator ""
        notmuch-hello-sections '(notmuch-hello-insert-saved-searches)
        notmuch-show-empty-saved-searches t
        notmuch-column-control 1.0
        ;; search list
        notmuch-search-oldest-first nil
        notmuch-search-result-format
        '((my/notmuch-flags . "%s ") ("date" . "%12s  ") ("count" . "%-7s ")
          ("authors" . "%-22s  ") ("subject" . "%-70.70s  ") ("tags" . "%s"))
        notmuch-search-line-faces '(("unread" . notmuch-search-unread-face)
                                    ("flagged" . italic)
                                    ("deleted" . shadow))
        ;; tags the flags column or the current view already say
        notmuch-tag-formats
        '(("unread") ("inbox") ("flagged") ("replied") ("attachment") ("signed")
          ("new"))
        ;; reading
        notmuch-show-relative-dates t
        notmuch-show-indent-messages-width 0
        notmuch-show-indent-multipart nil
        notmuch-message-headers '("To" "Cc" "Date")
        notmuch-message-headers-visible t
        notmuch-wash-citation-lines-prefix most-positive-fixnum
        notmuch-wash-citation-lines-suffix most-positive-fixnum
        notmuch-tree-outline-enabled t
        ;; tag menu on K
        notmuch-tagging-keys
        '(("d" my/notmuch-delete-tags "Delete")
          ("a" notmuch-archive-tags "Archive")
          ("s" my/notmuch-spam-tags "Spam")
          ("f" ("+flagged") "Flag")
          ("r" ("-unread") "Mark read")
          ("u" ("+unread") "Mark unread"))
        ;; composing
        notmuch-always-prompt-for-sender t
        notmuch-mua-cite-function #'message-cite-original-without-signature
        message-citation-line-function #'message-insert-formatted-citation-line
        message-citation-line-format "On %a, %b %d %Y at %H:%M, %f wrote:\n")
  (add-hook 'notmuch-mua-send-hook #'notmuch-mua-attachment-check)
  (add-hook 'notmuch-mua-send-hook #'notmuch-mua-subject-check)
  (add-hook 'notmuch-search-mode-hook #'hl-line-mode))


(defun my/notmuch-show-look ()
  "Read mail centred, with HTML in the theme's colours rather than the sender's."
  (setq-local shr-use-colors nil
              shr-use-fonts nil
              shr-max-width 80)
  (olivetti-mode 1))
(add-hook 'notmuch-show-mode-hook #'my/notmuch-show-look)

(use-package consult-notmuch
  :ensure t
  :commands (consult-notmuch consult-notmuch-tree))
(my/leader "s M" '("Mail" . consult-notmuch))

;; [[notmuch:id:...]] links: capture a TODO while reading a mail and it links back.
(use-package ol-notmuch
  :ensure t
  :after (notmuch org))

(with-eval-after-load 'message
  (keymap-set message-mode-map "C-c f" #'my/mail-choose-from)
  (evil-define-key* 'normal message-mode-map
    "ZZ" #'message-send-and-exit
    "ZQ" #'message-kill-buffer)
  (my/local message-mode-map
            "f" '("Pick From address" . my/mail-choose-from)
            "s" '("Send" . message-send-and-exit)
            "k" '("Discard" . message-kill-buffer))
  (add-hook 'message-mode-hook #'flyspell-mode))

(with-eval-after-load 'notmuch-mua
  (my/local notmuch-message-mode-map
            "d" '("Save draft" . notmuch-draft-save)
            "p" '("Postpone" . notmuch-draft-postpone)))

(use-package org-msg
  :ensure t
  :after notmuch-mua
  :config
  (setq org-msg-options "html-postamble:nil H:5 num:nil ^:{} toc:nil author:nil email:nil \\n:t"
        org-msg-startup "hidestars indent inlineimages"
        org-msg-greeting-fmt nil
        org-msg-signature nil
        org-msg-convert-citation t
        org-msg-default-alternatives '((new . (utf-8 html))
                                       (reply-to-html . (utf-8 html))
                                       (reply-to-text . (utf-8))))
  (org-msg-mode 1)
  (keymap-set org-msg-edit-mode-map "C-c f" #'my/mail-choose-from)
  (keymap-set org-msg-edit-mode-map "C-x C-s" #'notmuch-draft-save)
  (evil-define-key* 'normal org-msg-edit-mode-map
    "ZZ" #'org-msg-ctrl-c-ctrl-c
    "ZQ" #'org-msg-edit-kill-buffer)
  (add-hook 'org-msg-edit-mode-hook #'flyspell-mode))

(use-package notmuch-indicator
  :ensure t
  :hook (elpaca-after-init . notmuch-indicator-mode)
  :init
  (setq notmuch-indicator-args '((:terms "tag:unread and tag:inbox" :label "✉ "))
        notmuch-indicator-hide-empty-counters t
        notmuch-indicator-refresh-count 60))

(use-package tex
  :ensure auctex
  :defer t
  :init
  (setq TeX-parse-self t
        TeX-auto-save t
        TeX-auto-local ".auctex-auto"
        TeX-save-query nil
        TeX-source-correlate-mode t
        TeX-source-correlate-start-server nil
        TeX-view-program-selection '((output-pdf "PDF Tools")))
  :config
  (add-hook 'TeX-after-compilation-finished-functions #'TeX-revert-document-buffer))

(with-eval-after-load 'latex
  (my/local LaTeX-mode-map
            "l c" '("Compile" . TeX-command-master)
            "l v" '("View PDF" . TeX-view)
            "l e" '("Next error" . TeX-next-error)
            "l i" '("Insert citation" . org-cite-insert)
            "l r" '("RefTeX reference" . reftex-reference)
            "l f" '("Toggle folding" . TeX-fold-mode)))

;; === School Templates System ===
(defvar school-templates-dir (expand-file-name "templates/school/" user-emacs-directory)
  "Directory containing school templates.")

(defun school-template-list ()
  "Return list of available school templates."
  (when (file-directory-p school-templates-dir)
    (directory-files school-templates-dir nil "\\.tex$")))

(defun school-template-create-from (template-name)
  "Create a new file from TEMPLATE-NAME."
  (let* ((template-path (expand-file-name template-name school-templates-dir))
         (default-dir (or (my/project-root) default-directory))
         (new-file (read-file-name "Save new file as: " default-dir nil nil
                                   (concat "assignment-" (format-time-string "%Y%m%d") ".tex"))))
    (when (and new-file (not (string-empty-p new-file)))
      (copy-file template-path new-file)
      (find-file new-file)
      (message "Created %s from template %s" new-file template-name))))

(defun school-template-select ()
  "Select and create a new file from a school template."
  (interactive)
  (let ((templates (school-template-list)))
    (if templates
        (let ((selected (completing-read "Select template: " templates nil t)))
          (when selected
            (school-template-create-from selected)))
      (message "No templates found in %s" school-templates-dir))))

(defun school-template-insert ()
  "Insert a school template at point (without creating new file)."
  (interactive)
  (let ((templates (school-template-list)))
    (if templates
        (let* ((selected (completing-read "Insert template: " templates nil t))
               (template-path (expand-file-name selected school-templates-dir)))
          (when (and selected (file-exists-p template-path))
            (insert-file-contents template-path)))
      (message "No templates found in %s" school-templates-dir))))

(my/leader "T" "templates"
           "T s" '("New file from school template" . school-template-select)
           "T i" '("Insert template at point" . school-template-insert))

(with-eval-after-load 'latex
  (my/local LaTeX-mode-map
            "t c" '("New file from template" . school-template-select)
            "t i" '("Insert template" . school-template-insert)))

;;; ---------------------------------------------------------------------------
;;; Math notes in org (318 — mathematical logic)
;;; Display \sim as ∼ etc. without LaTeX preview images.
;;; ---------------------------------------------------------------------------

(with-eval-after-load 'org
  ;; Render \alpha, \sim, \in ... as real glyphs in-buffer. Pure display:
  ;; the buffer text stays \sim, so LaTeX export is unaffected.
  ;; Toggle per buffer with C-c C-x \  (SPC m L: org-toggle-pretty-entities)
  (setq org-pretty-entities t
        org-pretty-entities-include-sub-superscripts t)

  ;; Make math visually distinct from prose in the buffer.
  (setq org-highlight-latex-and-related '(native script entities))

  ;; Symbols org doesn't ship. Fields:
  ;; (name latex needs-math-mode html ascii latin1 utf8)
  (setq org-entities-user
        '(("models"   "\\models"     t "&#8871;"  "|="  "|="  "⊨")
          ("proves"   "\\vdash"      t "&#8866;"  "|-"  "|-"  "⊢")
          ("nmodels"  "\\nvDash"     t "&#8877;"  "|/=" "|/=" "⊭")
          ("nproves"  "\\nvdash"     t "&#8876;"  "|/-" "|/-" "⊬")
          ("NN"       "\\mathbb{N}"  t "&#8469;"  "N"   "N"   "ℕ")
          ("ZZ"       "\\mathbb{Z}"  t "&#8484;"  "Z"   "Z"   "ℤ")
          ("QQ"       "\\mathbb{Q}"  t "&#8474;"  "Q"   "Q"   "ℚ")
          ("RR"       "\\mathbb{R}"  t "&#8477;"  "R"   "R"   "ℝ")
          ("CC"       "\\mathbb{C}"  t "&#8450;"  "C"   "C"   "ℂ")
          ("ulcorner" "\\ulcorner"   t "&#8988;"  "|~"  "|~"  "⌜")
          ("urcorner" "\\urcorner"   t "&#8989;"  "~|"  "~|"  "⌝")
          ("bigwedge" "\\bigwedge"   t "&#8896;"  "/\\" "/\\" "⋀")
          ("bigvee"   "\\bigvee"     t "&#8897;"  "\\/" "\\/" "⋁")
          ("nsim"     "\\nsim"       t "&#8769;"  "!~"  "!~"  "≁")
          ("PP"       "\\mathcal{P}" t "&#119979;" "P()" "P()" "𝒫")
          ;; missing from org-entities; needed so they display in-buffer
          ("subseteq"   "\\subseteq"   t "&#8838;" "(="  "(="  "⊆")
          ("supseteq"   "\\supseteq"   t "&#8839;" ")="  ")="  "⊇")
          ("subsetneq"  "\\subsetneq"  t "&#8842;" "(!=" "(!=" "⊊")
          ("supsetneq"  "\\supsetneq"  t "&#8843;" ")!=" ")!=" "⊋")
          ("nsubseteq"  "\\nsubseteq"  t "&#8840;" "!(=" "!(=" "⊈")
          ("nsupseteq"  "\\nsupseteq"  t "&#8841;" "!)=" "!)=" "⊉")
          ("iff"        "\\iff"        t "&#8660;" "<=>" "<=>" "⟺")
          ("implies"    "\\implies"    t "&#8658;" "=>"  "=>"  "⟹")
          ("mapsto"     "\\mapsto"     t "&#8614;" "|->" "|->" "↦")
          ("varnothing" "\\varnothing" t "&#8709;" "{}"  "{}"  "∅")
          ("vdash"      "\\vdash"      t "&#8866;" "|-"  "|-"  "⊢")
          ("nexists"    "\\nexists"    t "&#8708;" "!E"  "!E"  "∄")
          ("cdot"       "\\cdot"       t "&#8901;" "."   "."   "⋅")
          ("leq"        "\\leq"        t "&#8804;" "<="  "<="  "≤")
          ("geq"        "\\geq"        t "&#8805;" ">="  ">="  "≥")
          ("neq"        "\\neq"        t "&#8800;" "!="  "!="  "≠")
          ("upharpoonright" "\\upharpoonright" t "&#8638;" "|" "|" "↾")))

  ;; <d TAB / <t TAB / <p TAB expand to definition/theorem/proof blocks.
  (require 'org-tempo)
  (dolist (pair '(("d" . "definition")
                  ("t" . "theorem")
                  ("l" . "lemma")
                  ("pf" . "proof")
                  ("ex" . "example")
                  ("rm" . "remark")
                  ("it" . "intuition")
                  ("w" . "warning")
                  ("exr" . "exercise")))
    ;; Replace, don't stack: org ships "l" (export latex); a second "l" makes
    ;; org-tempo warn about duplicated keys.
    (setf (alist-get (car pair) org-structure-template-alist nil nil #'equal)
          (cdr pair)))

  ;; Bigger, better-looking LaTeX previews for the few display formulas that
  ;; genuinely need them (C-c C-x C-l on the fragment).
  (setq org-preview-latex-default-process 'dvisvgm)
  (plist-put org-format-latex-options :scale 1.6)
  (plist-put org-format-latex-options :zoom 1.2))

;; Render Claude Code's LaTeX as Unicode inside terminal buffers (vterm/eat/term).
;; Purely visual overlays; SPC t $ toggles it in the current buffer.
(add-hook 'vterm-mode-hook #'claude-latex-pretty-mode)
(add-hook 'term-mode-hook  #'claude-latex-pretty-mode)
(my/leader "t $" '("LaTeX prettify (terminal)" . claude-latex-pretty-mode))

;;; ---------------------------------------------------------------------------
;;; Math notes: speed layer  (see ~/318/METHOD.org)
;;;   cdlatex  — TAB expands environments/templates, ` + key inserts symbols
;;;   laas     — snippets that expand *as you type* inside $...$ and \[...\]
;;;   fragtog  — LaTeX preview appears when the cursor leaves a fragment
;;; ---------------------------------------------------------------------------

(with-eval-after-load 'org
  (add-hook 'org-mode-hook #'org-cdlatex-mode)
  ;; corfu's auto popup (+ its doc box) fights laas in prose; use C-SPC manually.
  (add-hook 'org-mode-hook (lambda () (setq-local corfu-auto nil))))
(with-eval-after-load 'cdlatex
  ;; cdlatex: ` followed by a key inserts a symbol; ' followed by a key modifies
  ;; the symbol before point (hat, vec, bold ...).  Extra entries for 318:
  (setq cdlatex-math-symbol-alist
        (append '((?N ("\\NN")) (?Z ("\\ZZ")) (?Q ("\\QQ")) (?R ("\\RR")) (?C ("\\CC"))
          (?P ("\\PP")) (?L ("\\Lang"))
          (?= ("\\equiv" "\\models" "\\vdash"))
          (?~ ("\\sim" "\\nsim" "\\simeq"))
          (?< ("\\leq" "\\subseteq" "\\preceq"))
          (?> ("\\geq" "\\supseteq" "\\succeq"))
          (?0 ("\\varnothing"))
          (?e ("\\epsilon" "\\varepsilon" "\\in"))
          (?E ("\\exists" "\\nexists"))
          (?A ("\\forall"))
          (?- ("\\setminus" "\\neg"))
          (?* ("\\times" "\\circ" "\\cdot"))
          (?| ("\\mid" "\\restrict")))
                cdlatex-math-symbol-alist))
  (setq cdlatex-math-modify-alist
        (append '((?B "\\mathbb" nil t nil nil)
          (?c "\\mathcal" nil t nil nil)
          (?f "\\mathfrak" nil t nil nil)
          (?s "\\mathsf" nil t nil nil)
          (?o "\\operatorname" nil t nil nil))
                cdlatex-math-modify-alist))
  ;; Environment templates: type the abbrev at line start, then TAB.
  (setq cdlatex-env-alist
        (append '(("align*"  "\\begin{align*}\n?\n\\end{align*}" nil)
          ("cases"   "\\begin{cases}\n? & \\\\\n & \n\\end{cases}" nil))
                cdlatex-env-alist))
  (setq cdlatex-command-alist
        (append '(("al"  "Insert align*"  "" cdlatex-environment ("align*") t nil)
          ("cas" "Insert cases"   "" cdlatex-environment ("cases") t nil)
          ("set" "\\set{}"        "\\set{?}" cdlatex-position-cursor nil nil t)
          ("abs" "\\abs{}"        "\\abs{?}" cdlatex-position-cursor nil nil t)
          ("fn"  "f : X \\to Y"   "? : X \\to Y" cdlatex-position-cursor nil nil t))
                cdlatex-command-alist)))

(use-package laas
  :ensure t
  :hook (org-mode . laas-mode)
  :config
  ;; Personal language.  Everything here only fires inside math.
  ;; org only reports "inside math" once the closing $ exists; while typing
  ;; left to right it never does, so treat an unclosed $ or \[ as math.
  (defun my/org-mathp ()
    "True inside org math, including a fragment whose closing delimiter is not typed yet."
    (or (org-inside-LaTeX-fragment-p)
        (save-excursion            ; inside \begin{..}...\end{..}
          (and (re-search-backward "^[ \t]*\\\\\\(begin\\|end\\){" (max (point-min) (- (point) 4000)) t)
               (string= (match-string 1) "begin")))
        (save-excursion
          (let* ((p (point))
                 (start (save-excursion (if (re-search-backward "^[ \t]*$" nil t) (point) (point-min))))
                 (dollars 0) (open nil))
            (goto-char start)
            (while (re-search-forward "\\\\\\[\\|\\\\\\]\\|\\\\(\\|\\\\)\\|\\$" p t)
              (pcase (match-string 0)
                ("$" (unless (eq (char-before (match-beginning 0)) ?\\) (cl-incf dollars)))
                ((or "\\[" "\\(") (setq open t))
                (_ (setq open nil))))
            (or open (cl-oddp dollars))))))
  (advice-add 'laas-org-mathp :override #'my/org-mathp)
  (defun my/laas-cond ()
    "Math mode, and the trigger is not the tail of a \\command."
    (and (laas-mathp)
         (not (save-excursion
                (skip-chars-backward "a-zA-Z")
                (eq (char-before) ?\\)))))
  (aas-set-snippets 'laas-mode
    :cond #'my/laas-cond
    ;; sets
    "in "  "\\in "        ; trailing space so inj/inf/inv still work
    "sub " "\\subseteq "  "sup " "\\supseteq "  "psub " "\\subsetneq "
    "subseteq" "\\subseteq" "subsetneq" "\\subsetneq" "supseteq" "\\supseteq"
    "notin" "\\notin"
    "nsub " "\\nsubseteq " "nsup " "\\nsupseteq " "not " "\\neg "
    "thf" "\\therefore" "bcs" "\\because"
    "sse"  "\\subseteq"   "ssn" "\\subsetneq"  "nin" "\\notin"
    "cup"  "\\cup"        "cap" "\\cap"        "sm"  "\\setminus"
    "emp"  "\\varnothing"
    "pow" "\\PP("
    ;; relations / logic
    "iff"  "\\iff"        "imp" "\\implies"    "fa"  "\\forall"  "exs" "\\exists"
    "neg"  "\\neg"        "and" "\\wedge"      "or"  "\\vee"
    "mod"  "\\models"     "prv" "\\vdash"      "eqv" "\\equiv"
    "sim"  "\\sim"        "nsim" "\\nsim"      "sth" "\\st"
    ;; maps
    "inj"  "\\inj"        "sur" "\\surj"       "bij" "\\bij"     "mt"  "\\mapsto"
    "img"  "\\im"         "idd" "\\id_{"        "cmp" "\\circ"
    "->"   "\\to"         "=>"  "\\implies"
    ;; number systems / misc
    "NN" "\\NN" "ZZ" "\\ZZ" "QQ" "\\QQ" "RR" "\\RR" "CC" "\\CC"
    "..." "\\dots"        "inf" "\\infty"      "card" "\\card{"
    "abs"  "\\abs{"        "set " "\\set{"        "nat" "\\nat{"
    "sq"   "^2"            "inv" "^{-1}"         "td"  "^{"        "__"  "_{"
    "gdl"  "\\godel{"      "Th"  "\\Th("         "PA"  "\\PA"      "ZFC" "\\ZFC")
  ;; auto-subscript: x1 -> x_1, xi -> x_i handled by laas defaults
  (setq laas-enable-auto-space nil))

;; $ inserts a $|$ pair; typing $ again at the closing one steps over it.
(defun my/org-dollar ()
  "Insert `$$' with point between, or skip a closing `$'."
  (interactive)
  (if (eq (char-after) ?$)
      (forward-char 1)
    (insert "$$")
    (backward-char 1)))
(with-eval-after-load 'org
  (define-key org-mode-map (kbd "$") #'my/org-dollar))

;; No automatic preview on leaving a fragment (org-fragtog): it blocks Emacs
;; while latex runs.  Preview on demand: C-c C-x C-l (fragment at point),
;; C-u C-c C-x C-l (section).
(use-package cdlatex
  :ensure t
  :hook (LaTeX-mode . cdlatex-mode))

(defun my/do--open-when-single (ext)
  "Return an :on-completion that opens the one output with EXT (outside dired)."
  (let ((files (unless (derived-mode-p 'dired-mode)
                 (when buffer-file-name (list buffer-file-name)))))
    (lambda (buffer process)
      (if (= (process-exit-status process) 0)
          (progn
            (kill-buffer buffer)
            (when files
              (let ((out (concat (file-name-sans-extension (car files)) ext)))
                (when (file-exists-p out) (find-file-other-window out)))))
        (switch-to-buffer buffer)))))

(defun my/do-pdf-to-txt ()
  "pdf → txt, layout kept."
  (interactive)
  (dwim-shell-command-on-marked-files
   "pdf to txt" "pdftotext -layout '<<f>>' '<<fne>>.txt'"
   :utils "pdftotext" :extensions "pdf"
   :on-completion (my/do--open-when-single ".txt")))

(defconst my/do--org-cleanup
  ;; Drop pandoc's :PROPERTIES: drawers, repeats of the previous non-blank line (pptx repeats
  ;; image links), runs of blank lines, and runs of spaces in headings.
  "awk '/^:PROPERTIES:$/{s=1; next} /^:END:$/{s=0; next} s{next}
        /^[[:space:]]*$/{ if (++b > 1) next; print; next }
        $0 == last {next}
        { b=0; last=$0; if (/^\\*/) gsub(/  +/, \" \"); print }'")

(defun my/do-to-org ()
  "pdf / pptx / docx → org next to it."
  (interactive)
  (dwim-shell-command-on-marked-files
   "to org"
   (concat "cd \"$(dirname '<<f>>')\"; b=\"$(basename '<<fne>>')\"\n"
           "case '<<e>>' in\n"
           "  pdf) { printf '#+title: %s\\n\\n' \"$b\"; pdftotext '<<f>>' - |"
           " awk -v RS='\\f' '/[^[:space:]]/{ printf \"* Page %d\\n%s\\n\\n\", NR, $0 }'; } > \"$b.org\" ;;\n"
           "  pptx) { printf '#+title: %s\\n\\n' \"$b\"; pandoc '<<f>>' -t org --wrap=none"
           " --shift-heading-level-by=-1 --extract-media=\"$b-media\" | " my/do--org-cleanup "; } > \"$b.org\" ;;\n"
           "  *) pandoc '<<f>>' -t org --wrap=none --extract-media=\"$b-media\" | "
           my/do--org-cleanup " > \"$b.org\" ;;\n"
           "esac")
   :utils '("pandoc" "pdftotext")
   :extensions '("pdf" "pptx" "docx" "odt" "epub" "html")
   :on-completion (my/do--open-when-single ".org")))

(defun my/do-to-pdf ()
  "Office file → pdf via headless LibreOffice."
  (interactive)
  (dwim-shell-command-on-marked-files
   "to pdf" "soffice --headless --convert-to pdf --outdir \"$(dirname '<<f>>')\" '<<f>>'"
   :utils "soffice" :extensions '("pptx" "ppt" "docx" "doc" "odt" "odp" "xlsx" "rtf")
   :on-completion (my/do--open-when-single ".pdf")))

(defun my/do-merge-pdfs ()
  "Merge the marked pdfs, in dired order."
  (interactive)
  (let ((out (read-string "Merged pdf name: " "merged.pdf")))
    (dwim-shell-command-on-marked-files
     "merge pdfs" (format "pdfunite '<<*>>' '%s'" out)
     :utils "pdfunite" :extensions "pdf")))

(defun my/do-keep-pages ()
  "Keep a page range: 3-7,12 or 12- (to the end).  Ghostscript: qpdf here is broken (libcrypto)."
  (interactive)
  (let* ((range (read-string "Pages (e.g. 3-7,12 or 12-): "))
         (tag (replace-regexp-in-string "[^0-9-]" "_" range)))
    (dwim-shell-command-on-marked-files
     "keep pages"
     (format "gs -q -dNOPAUSE -dBATCH -sDEVICE=pdfwrite -sPageList=%s -sOutputFile='<<fne>>_p%s.pdf' '<<f>>'"
             range tag)
     :utils "gs" :extensions "pdf"
     :on-completion (my/do--open-when-single (format "_p%s.pdf" tag)))))

(defun my/do-ocr ()
  "OCR an image or a scanned pdf → NAME.ocr.txt."
  (interactive)
  (dwim-shell-command-on-marked-files
   "ocr"
   (concat "if [ '<<e>>' = pdf ]; then t=$(mktemp -d); pdftoppm -r 300 -png '<<f>>' \"$t/p\";"
           " for i in \"$t\"/p*.png; do tesseract \"$i\" - 2>/dev/null; done > '<<fne>>.ocr.txt'; rm -r \"$t\";"
           " else tesseract '<<f>>' - > '<<fne>>.ocr.txt'; fi")
   :utils '("tesseract" "pdftoppm")
   :on-completion (my/do--open-when-single ".ocr.txt")))

(defun my/do-extract-images ()
  "Every embedded image of a pptx / docx → NAME-images/."
  (interactive)
  (dwim-shell-command-on-marked-files
   "extract images"
   "mkdir -p '<<fne>>-images' && unzip -j -o '<<f>>' 'ppt/media/*' 'word/media/*' -d '<<fne>>-images'; [ -n \"$(ls -A '<<fne>>-images')\" ]"
   :utils "unzip" :extensions '("pptx" "docx")))

(defun my/do-to-docx ()
  "org / md → docx."
  (interactive)
  (dwim-shell-command-on-marked-files
   "to docx" "pandoc '<<f>>' -o '<<fne>>.docx'"
   :utils "pandoc" :extensions '("org" "md")))

(defun my/do-pick ()
  "Run one of dwim-shell-commands' ready-made commands."
  (interactive)
  (require 'dwim-shell-commands)
  (let ((cmds (let (l)
                (mapatoms (lambda (s)
                            (when (and (commandp s)
                                       (string-prefix-p "dwim-shell-commands-" (symbol-name s)))
                              (push (string-remove-prefix "dwim-shell-commands-" (symbol-name s)) l))))
                (sort l #'string<))))
    (call-interactively
     (intern (concat "dwim-shell-commands-" (completing-read "dwim: " cmds nil t))))))

(my/leader
 "d" "documents"
 "d t" '("pdf → txt" . my/do-pdf-to-txt)
 "d o" '("→ org" . my/do-to-org)
 "d p" '("→ pdf (office)" . my/do-to-pdf)
 "d m" '("Merge pdfs" . my/do-merge-pdfs)
 "d k" '("Keep pdf pages" . my/do-keep-pages)
 "d r" '("OCR → txt" . my/do-ocr)
 "d i" '("Extract images" . my/do-extract-images)
 "d w" '("org/md → docx" . my/do-to-docx)
 "d d" '("All dwim commands" . my/do-pick)
 "d !" '("Ad-hoc command" . dwim-shell-command))

(use-package org-present
  :ensure t
  :commands org-present
  :init
  (my/leader "t P" '("Present (slides)" . org-present))
  :config
  (setq org-present-text-scale 2)

  (defun my/present--next-pos (fn backward)
    (save-excursion
      (let ((before (point)) (inhibit-message t))
        (ignore-errors (funcall fn backward))
        (unless (= before (point)) (point)))))

  (defun my/present-next-item (&optional backward)
    "Jump to and reveal the next heading, link or block; past the last one, next slide."
    (interactive)
    (if (and backward (= (point) (point-min)))
        (org-present-prev)
      (let* ((cands (delq nil
                          (list (my/present--next-pos
                                 (lambda (b) (org-next-visible-heading (if b -1 1))) backward)
                                (my/present--next-pos #'org-next-link backward)
                                (my/present--next-pos (lambda (b) (org-next-block 1 b)) backward))))
             (cands (seq-filter (lambda (p) (if backward (< p (point)) (> p (point)))) cands)))
        (if (not cands)
            (unless backward (org-present-next))
          (goto-char (apply (if backward #'max #'min) cands))
          (org-fold-show-entry)
          (org-fold-show-children)))))

  (defun my/present-prev-item () (interactive) (my/present-next-item t))

  (defun my/present-start ()
    (setq-local face-remapping-alist
                (append `((header-line (:height 5.0 :box nil :background ,(face-background 'default nil t))
                                       header-line)
                          (org-level-1 (:height 1.5) org-level-1)
                          (org-block-begin-line (:height 0.1) org-block-begin-line)
                          (org-block-end-line (:height 0.1) org-block-end-line))
                        face-remapping-alist))
    (org-starless-mode -1)
    (setq-local olivetti-body-width 70
                header-line-format (propertize " " 'face '(:height 300))
                mode-line-format nil)
    (olivetti-mode +1)
    (visual-line-mode +1)
    (org-present-big)
    (org-fold-show-children)
    (evil-normalize-keymaps))

  (defun my/present-quit ()
    (dolist (f '(header-line org-level-1 org-block-begin-line org-block-end-line))
      (setq-local face-remapping-alist (assq-delete-all f face-remapping-alist)))
    (kill-local-variable 'header-line-format)
    (org-present-small)
    (kill-local-variable 'mode-line-format)
    (kill-local-variable 'olivetti-body-width)
    (org-starless-mode +1)
    (olivetti-mode +1))

  (add-hook 'org-present-mode-hook #'my/present-start)
  (add-hook 'org-present-mode-quit-hook #'my/present-quit)
  (add-hook 'org-present-after-navigate-functions
            (lambda (&rest _) (org-overview) (org-fold-show-entry) (org-fold-show-children)))

  (evil-define-key* 'normal org-present-mode-keymap
    "l" #'org-present-next      (kbd "<right>") #'org-present-next
    "h" #'org-present-prev      (kbd "<left>")  #'org-present-prev
    "j" #'my/present-next-item  "k" #'my/present-prev-item
    "q" #'org-present-quit))

(use-package my-usage
  :commands (my-usage-report my-usage-flush my-usage-event my-usage-import-keyfreq)
  :hook (elpaca-after-init . my-usage-mode)
  :init
  (setq my-usage-db-file (my/var "usage.sqlite")
        my-usage-keymap 'my/leader-map))

(my/leader "h u" '("Usage report" . my-usage-report))

(defun my/usage-count (kind)
  "A function that logs an event of KIND, for hooks and advice."
  (lambda (&rest _) (my-usage-event kind)))

(add-hook 'org-capture-after-finalize-hook (my/usage-count "capture (org)"))
(add-hook 'message-sent-hook (my/usage-count "mail sent"))
(advice-add 'my/inbox-add :after (my/usage-count "capture (inbox)"))
(advice-add 'my/read-article :after (my/usage-count "article saved"))
(advice-add 'my/highlight :after (my/usage-count "highlight"))
(advice-add 'my/everywhere-finish :after (my/usage-count "everywhere"))

(defun my/usage-track-prompts ()
  "Count each prompt submitted in this session, by project."
  (let ((buf (current-buffer)))
    (agent-shell-subscribe-to
     :shell-buffer buf :event 'input-submitted
     :on-event (lambda (_)
                 (my-usage-event "prompt"
                                 (when (buffer-live-p buf)
                                   (my/project-name (buffer-local-value 'default-directory buf))))))))
(add-hook 'agent-shell-mode-hook #'my/usage-track-prompts)

(defvar my/welcome-image (expand-file-name "assets/emacs.png" user-emacs-directory))

(define-derived-mode my/welcome-mode special-mode "Welcome"
  "Xenodium-style splash."
  (setq-local cursor-type nil
              evil-normal-state-cursor '(bar . 0)
              evil-motion-state-cursor '(bar . 0)
              mode-line-format nil
              truncate-lines t
              buffer-read-only t)
  (display-line-numbers-mode -1)
  (add-hook 'window-size-change-functions #'my/welcome-refresh nil t)
  (add-hook 'window-configuration-change-hook #'my/welcome-refresh nil t))

(defun my/welcome--line (text face width &optional scale)
  (concat (make-string (max 0 (floor (- width (* (or scale 1) (string-width text))) 2)) ?\s)
          (propertize text 'face face)))

(defun my/welcome-refresh (&rest _)
  "Redraw *Welcome* centred in its window."
  (when-let* ((buf (get-buffer "*Welcome*"))
              (win (get-buffer-window buf t)))
    (with-current-buffer buf
      (let* ((inhibit-read-only t)
             (img (and (display-graphic-p (window-frame win))
                       (file-exists-p my/welcome-image)
                       (create-image my/welcome-image nil nil
                                     :mask 'heuristic
                                     :max-height (min 300 (/ (window-pixel-height win) 2)))))
             (size (if img (image-size img nil (window-frame win)) '(0 . 0)))
             (w (window-width win))
             (title "Welcome to Emacs")
             (keys "r recent   p project   a agenda   j claude   s scratch   o org")
             (top (max 0 (floor (- (window-height win) (cdr size) 6) 2))))
        (erase-buffer)
        (insert (make-string top ?\n))
        (when img
          (insert (make-string (max 0 (floor (- w (car size)) 2)) ?\s))
          (insert-image img "Emacs")
          (insert "\n\n\n"))
        (insert (my/welcome--line title '(:height 1.2) w 1.2) "\n\n")
        (insert (my/welcome--line keys 'shadow w))
        (goto-char (point-min))))))

(defun my/welcome-buffer ()
  "Return the *Welcome* buffer, creating it if needed."
  (let ((buf (get-buffer-create "*Welcome*")))
    (with-current-buffer buf
      (unless (derived-mode-p 'my/welcome-mode)
        (my/welcome-mode)
        (emacs-lock-mode 'kill)))
    buf))

(defun my/welcome-show ()
  (interactive)
  (switch-to-buffer (my/welcome-buffer))
  (my/welcome-refresh))

(setq initial-buffer-choice #'my/welcome-buffer)
;; Daemon frames open on it; draw once the window exists.
(add-hook 'server-after-make-frame-hook
          (lambda () (when (get-buffer-window "*Welcome*") (my/welcome-refresh))))
(add-hook 'window-setup-hook #'my/welcome-refresh)

(evil-define-key* '(normal motion) my/welcome-mode-map
  "r" #'consult-recent-file
  "p" #'my/project-switch
  "a" #'my/org-agenda-toggle
  "j" #'my/claude-new
  "s" #'scratch-buffer
  "o" #'my/org-scratch-buffer
  "q" #'bury-buffer
  "g" #'my/welcome-refresh)
(my/leader "b h" '("Welcome screen" . my/welcome-show))

(use-package ready-player
  :ensure t
  :demand t
  :config
  (setq ready-player-my-media-collection-location "~/Music")
  (ready-player-mode +1)
  ;; Its single-letter keys win over evil normal state; SPC stays the leader, so RET plays.
  (evil-make-overriding-map ready-player-major-mode-map 'normal)
  (evil-define-key* 'normal ready-player-major-mode-map
    (kbd "RET") #'ready-player-toggle-play-stop
    "q" #'ready-player-quit))

(use-package info-colors
  :ensure t
  :hook (Info-selection . info-colors-fontify-node))

(use-package tldr
  :ensure t
  :commands tldr
  :init (setq tldr-directory-path (my/var "tldr/")))

;;; init.el ends here
