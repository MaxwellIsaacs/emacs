;;; private.el --- personal settings, kept out of git -*- lexical-binding: t; -*-
;; Copy this file to private.el and fill it in.  init.el loads private.el first,
;; and config.org never overwrites a variable that is already set.

(setq user-full-name "Your Name")

;; Mail: (ADDRESS SERVER PORT STREAM-TYPE LOGIN) per From address.  First is the default.
;; Passwords go in ~/.authinfo.gpg, keyed by machine, port and login.
(setq my/mail-accounts
      '(("you@example.com"   "127.0.0.1"      1025 starttls "you@example.com")   ; Proton Bridge
        ("you@gmail.com"     "smtp.gmail.com" 587  starttls "you@gmail.com")))   ; app password

;; Mervyn (site-lisp/mervyn.el), only if you run something like it.
(setq mervyn-host "user@homelab"
      mervyn-app-url "https://homelab.example.ts.net:8443")
