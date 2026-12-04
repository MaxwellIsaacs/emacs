;;; early-init.el --- before the first frame -*- lexical-binding: t; -*-
;; Generated from config.org.  Do not edit.

(setq gc-cons-threshold most-positive-fixnum
      package-enable-at-startup nil
      load-prefer-newer t
      frame-inhibit-implied-resize t
      frame-resize-pixelwise t
      inhibit-startup-screen t
      inhibit-startup-echo-area-message user-login-name
      initial-scratch-message nil
      native-comp-async-report-warnings-errors 'silent)

(dolist (parameter '((menu-bar-lines . 0)
                     (tool-bar-lines . 0)
                     (vertical-scroll-bars)
                     (horizontal-scroll-bars)
                     (undecorated . t)
                     (alpha-background . 95)
                     (background-color . "#1f2124")
                     (foreground-color . "#d8d4cc")))
  (push parameter default-frame-alist))

(when (fboundp 'startup-redirect-eln-cache)
  (startup-redirect-eln-cache (expand-file-name "var/eln/" user-emacs-directory)))

;;; early-init.el ends here
