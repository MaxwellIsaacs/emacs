;;; claude-latex-pretty.el --- Render LaTeX math in terminal buffers -*- lexical-binding: t; -*-

;; Displays inline/display math ($...$, \(...\), \[...\]) in terminal buffers
;; (vterm/eat/term) as Unicode, the way org-mode's pretty entities would.
;; Purely visual: overlays with `display' properties, the underlying terminal
;; text is untouched.

;;; Code:

(require 'subr-x)
(require 'cl-lib)
(require 'org-entities nil t)

(defgroup claude-latex-pretty nil
  "Render LaTeX math in terminal buffers."
  :group 'convenience)

(defcustom claude-latex-pretty-idle-delay 0.12
  "Seconds of idle time before re-rendering the visible region."
  :type 'number)

(defcustom claude-latex-pretty-reveal-at-point t
  "When non-nil, show the raw LaTeX of the math span containing point."
  :type 'boolean)

(defcustom claude-latex-pretty-extra-entities
  '(("colon" . ":") ("to" . "→") ("mapsto" . "↦") ("longmapsto" . "⟼")
    ("le" . "≤") ("leq" . "≤") ("ge" . "≥") ("geq" . "≥")
    ("ne" . "≠") ("neq" . "≠") ("sim" . "∼") ("nsim" . "≁")
    ("cong" . "≅") ("equiv" . "≡") ("approx" . "≈") ("propto" . "∝")
    ("subset" . "⊂") ("subseteq" . "⊆") ("subsetneq" . "⊊")
    ("supset" . "⊃") ("supseteq" . "⊇") ("supsetneq" . "⊋")
    ("in" . "∈") ("notin" . "∉") ("ni" . "∋")
    ("cup" . "∪") ("cap" . "∩") ("bigcup" . "⋃") ("bigcap" . "⋂")
    ("setminus" . "∖") ("times" . "×") ("cdot" . "·") ("cdots" . "⋯")
    ("ldots" . "…") ("dots" . "…") ("vdots" . "⋮") ("ddots" . "⋱")
    ("emptyset" . "∅") ("varnothing" . "∅") ("infty" . "∞")
    ("forall" . "∀") ("exists" . "∃") ("nexists" . "∄")
    ("land" . "∧") ("wedge" . "∧") ("lor" . "∨") ("vee" . "∨")
    ("lnot" . "¬") ("neg" . "¬") ("implies" . "⟹") ("iff" . "⟺")
    ("Rightarrow" . "⇒") ("Leftarrow" . "⇐") ("Leftrightarrow" . "⇔")
    ("rightarrow" . "→") ("leftarrow" . "←") ("leftrightarrow" . "↔")
    ("hookrightarrow" . "↪") ("twoheadrightarrow" . "↠")
    ("vdash" . "⊢") ("models" . "⊨") ("bot" . "⊥") ("top" . "⊤")
    ("circ" . "∘") ("oplus" . "⊕") ("otimes" . "⊗")
    ("pm" . "±") ("mp" . "∓") ("sum" . "∑") ("prod" . "∏") ("int" . "∫")
    ("sqrt" . "√") ("partial" . "∂") ("nabla" . "∇") ("aleph" . "ℵ")
    ("langle" . "⟨") ("rangle" . "⟩") ("lvert" . "|") ("rvert" . "|")
    ("lVert" . "‖") ("rVert" . "‖") ("mid" . "∣") ("parallel" . "∥")
    ("quad" . "  ") ("qquad" . "    ") ("colonequals" . "≔"))
  "Fallback LaTeX macro -> string table, consulted after `org-entities'."
  :type '(alist :key-type string :value-type string))

(defconst claude-latex-pretty--blackboard
  '((?A . "𝔸") (?B . "𝔹") (?C . "ℂ") (?D . "𝔻") (?E . "𝔼") (?F . "𝔽")
    (?G . "𝔾") (?H . "ℍ") (?I . "𝕀") (?J . "𝕁") (?K . "𝕂") (?L . "𝕃")
    (?M . "𝕄") (?N . "ℕ") (?O . "𝕆") (?P . "ℙ") (?Q . "ℚ") (?R . "ℝ")
    (?S . "𝕊") (?T . "𝕋") (?U . "𝕌") (?V . "𝕍") (?W . "𝕎") (?X . "𝕏")
    (?Y . "𝕐") (?Z . "ℤ")))

(defconst claude-latex-pretty--script
  '((?A . "𝒜") (?B . "ℬ") (?C . "𝒞") (?D . "𝒟") (?E . "ℰ") (?F . "ℱ")
    (?G . "𝒢") (?H . "ℋ") (?I . "ℐ") (?J . "𝒥") (?K . "𝒦") (?L . "ℒ")
    (?M . "ℳ") (?N . "𝒩") (?O . "𝒪") (?P . "𝒫") (?Q . "𝒬") (?R . "ℛ")
    (?S . "𝒮") (?T . "𝒯") (?U . "𝒰") (?V . "𝒱") (?W . "𝒲") (?X . "𝒳")
    (?Y . "𝒴") (?Z . "𝒵")))

(defconst claude-latex-pretty--sup
  '((?0 . "⁰") (?1 . "¹") (?2 . "²") (?3 . "³") (?4 . "⁴") (?5 . "⁵")
    (?6 . "⁶") (?7 . "⁷") (?8 . "⁸") (?9 . "⁹") (?+ . "⁺") (?- . "⁻")
    (?= . "⁼") (?\( . "⁽") (?\) . "⁾") (?n . "ⁿ") (?i . "ⁱ")))

(defconst claude-latex-pretty--sub
  '((?0 . "₀") (?1 . "₁") (?2 . "₂") (?3 . "₃") (?4 . "₄") (?5 . "₅")
    (?6 . "₆") (?7 . "₇") (?8 . "₈") (?9 . "₉") (?+ . "₊") (?- . "₋")
    (?= . "₌") (?\( . "₍") (?\) . "₎") (?a . "ₐ") (?e . "ₑ") (?i . "ᵢ")
    (?j . "ⱼ") (?k . "ₖ") (?m . "ₘ") (?n . "ₙ") (?o . "ₒ") (?p . "ₚ")
    (?r . "ᵣ") (?s . "ₛ") (?t . "ₜ") (?u . "ᵤ") (?v . "ᵥ") (?x . "ₓ")))

(defun claude-latex-pretty--entity (name)
  "Unicode string for LaTeX macro NAME, or nil."
  (or (when (fboundp 'org-entity-get)
        (let ((e (org-entity-get name)))
          (and e (nth 6 e))))
      (cdr (assoc name claude-latex-pretty-extra-entities))))

(defun claude-latex-pretty--map-script (str table raise)
  "Render STR as script text using TABLE, falling back to a RAISE display."
  (if (cl-every (lambda (c) (assq c table)) (string-to-list str))
      (mapconcat (lambda (c) (cdr (assq c table))) (string-to-list str) "")
    (propertize str 'display `((raise ,raise) (height 0.8)))))

(defun claude-latex-pretty--group (s i)
  "Read a group at index I in S. Return (TEXT . NEXT-INDEX)."
  (let ((len (length s)))
    (cond
     ((>= i len) (cons "" i))
     ((eq (aref s i) ?{)
      (let ((depth 1) (j (1+ i)))
        (while (and (< j len) (> depth 0))
          (cond ((eq (aref s j) ?{) (setq depth (1+ depth)))
                ((eq (aref s j) ?}) (setq depth (1- depth))))
          (setq j (1+ j)))
        (cons (substring s (1+ i) (max (1+ i) (1- j))) j)))
     ((eq (aref s i) ?\\)
      (let ((j (1+ i)))
        (while (and (< j len) (or (= j (1+ i)) (memq (char-syntax (aref s j)) '(?w))))
          (setq j (1+ j)))
        (cons (substring s i j) j)))
     (t (cons (substring s i (1+ i)) (1+ i))))))

(defun claude-latex-pretty-render (s)
  "Render LaTeX source S (without delimiters) as a display string."
  (let ((out "") (i 0) (len (length s)))
    (while (< i len)
      (let ((c (aref s i)))
        (cond
         ;; macros
         ((and (eq c ?\\) (< (1+ i) len))
          (if (string-match "\\`\\\\\\([a-zA-Z]+\\)" (substring s i))
              (let* ((name (match-string 1 (substring s i)))
                     (j (+ i 1 (length name))))
                ;; skip an optional following space that LaTeX eats
                (pcase name
                  ((or "mathbb" "mathbf") ;; \mathbb{N}
                   (let* ((g (claude-latex-pretty--group s j)))
                     (setq out (concat out
                                       (if (string= name "mathbb")
                                           (mapconcat (lambda (ch)
                                                        (or (cdr (assq ch claude-latex-pretty--blackboard))
                                                            (string ch)))
                                                      (string-to-list (car g)) "")
                                         (propertize (claude-latex-pretty-render (car g))
                                                     'face 'bold)))
                           i (cdr g))))
                  ((or "mathcal" "mathscr")
                   (let ((g (claude-latex-pretty--group s j)))
                     (setq out (concat out (mapconcat
                                            (lambda (ch)
                                              (or (cdr (assq ch claude-latex-pretty--script))
                                                  (string ch)))
                                            (string-to-list (car g)) ""))
                           i (cdr g))))
                  ((or "text" "mathrm" "mathit" "mathsf" "operatorname" "mbox" "textit" "textbf")
                   (let ((g (claude-latex-pretty--group s j)))
                     (setq out (concat out (claude-latex-pretty-render (car g)))
                           i (cdr g))))
                  ((or "frac" "dfrac" "tfrac")
                   (let* ((a (claude-latex-pretty--group s j))
                          (b (claude-latex-pretty--group s (cdr a))))
                     (setq out (concat out (claude-latex-pretty-render (car a))
                                       "⁄" (claude-latex-pretty-render (car b)))
                           i (cdr b))))
                  ((or "left" "right" "big" "Big" "bigg" "Bigg" "displaystyle" "limits")
                   (setq i j))
                  (_
                   (setq out (concat out (or (claude-latex-pretty--entity name) name))
                         i j))
                  )
                )
            ;; \, \; \! \: \\ and friends
            (let ((n (aref s (1+ i))))
              (setq out (concat out (pcase n ((or ?, ?\; ?: ?\s) " ") (?! "") (?\\ "\n") (_ (string n))))
                    i (+ i 2)))))
         ;; scripts
         ((memq c '(?^ ?_))
          (let* ((g (claude-latex-pretty--group s (1+ i)))
                 (inner (claude-latex-pretty-render (car g))))
            (setq out (concat out (if (eq c ?^)
                                      (claude-latex-pretty--map-script inner claude-latex-pretty--sup 0.35)
                                    (claude-latex-pretty--map-script inner claude-latex-pretty--sub -0.25)))
                  i (cdr g))))
         ((memq c '(?{ ?})) (setq i (1+ i)))
         ((eq c ?~) (setq out (concat out " ") i (1+ i)))
         (t (setq out (concat out (string c)) i (1+ i))))))
    out))

;;; Overlay machinery

(defvar-local claude-latex-pretty--state nil)

(defconst claude-latex-pretty--math-re
  (concat "\\$\\([^$\n]+?\\)\\$"                 ; $...$
          "\\|\\\\(\\([^\n]*?\\)\\\\)"  ; \(...\)
          "\\|\\\\\\[\\([^\n]*?\\)\\\\]"))

(defun claude-latex-pretty--clear (beg end)
  (dolist (o (overlays-in beg end))
    (when (overlay-get o 'claude-latex-pretty) (delete-overlay o))))

(defun claude-latex-pretty--render-region (beg end)
  (claude-latex-pretty--clear beg end)
  (let ((pt (point)))
   (save-excursion
    (goto-char beg)
    (while (re-search-forward claude-latex-pretty--math-re end t)
      (let* ((ms (match-beginning 0)) (me (match-end 0))
             (src (or (match-string 1) (match-string 2) (match-string 3)))
             (rendered (ignore-errors (claude-latex-pretty-render src))))
        (when (and rendered (not (string-empty-p (string-trim rendered)))
                   (not (and claude-latex-pretty-reveal-at-point
                             (<= ms pt) (<= pt me))))
          (let ((o (make-overlay ms me nil t nil)))
            (overlay-put o 'claude-latex-pretty t)
            (overlay-put o 'evaporate t)
            (overlay-put o 'display rendered)
            (overlay-put o 'help-echo (buffer-substring-no-properties ms me)))))))))

(defun claude-latex-pretty--refresh ()
  "Re-render math in the visible portion of windows showing this buffer."
  (when claude-latex-pretty-mode
    (dolist (win (get-buffer-window-list (current-buffer) nil t))
      (let* ((ws (max (point-min) (- (window-start win) 2000)))
             (we (min (point-max) (+ (window-end win t) 2000)))
             (key (list ws we (buffer-chars-modified-tick) (point))))
        (unless (equal key claude-latex-pretty--state)
          (setq claude-latex-pretty--state key)
          (with-silent-modifications
            (claude-latex-pretty--render-region ws we)))))))

(defvar claude-latex-pretty--timer nil)

;;;###autoload
(define-minor-mode claude-latex-pretty-mode
  "Render LaTeX math spans as Unicode in this buffer."
  :lighter " τεχ"
  (if claude-latex-pretty-mode
      (progn
        (setq claude-latex-pretty--state nil)
        (unless claude-latex-pretty--timer
          (setq claude-latex-pretty--timer
                (run-with-idle-timer claude-latex-pretty-idle-delay t
                                     #'claude-latex-pretty--refresh)))
        (claude-latex-pretty--refresh))
    (claude-latex-pretty--clear (point-min) (point-max))
    (setq claude-latex-pretty--state nil)))

;;;###autoload
(defun claude-latex-pretty-maybe-enable ()
  "Enable the mode in terminal buffers."
  (when (derived-mode-p 'vterm-mode 'eat-mode 'term-mode 'shell-mode 'comint-mode)
    (claude-latex-pretty-mode 1)))

;;;###autoload
(define-globalized-minor-mode global-claude-latex-pretty-mode
  claude-latex-pretty-mode claude-latex-pretty-maybe-enable)

(provide 'claude-latex-pretty)
;;; claude-latex-pretty.el ends here
