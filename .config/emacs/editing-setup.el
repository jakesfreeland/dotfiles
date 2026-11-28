;;;  -*- lexical-binding: t; -*-
;;; editing-setup.el -- Ways to swiftly edit text
;;;

(use-package multiple-cursors
  :bind (("C-<" . mc/mmlte--up)
	 ("C->" . mc/mmlte--down)
	 ("C-M->" . mc/mark-next-like-this)
	 ("C-M-<" . mc/mark-previous-like-this)
	 ("C-c C->" . mc/mark-all-dwim)))

;; Save undo history across Emacs sessions
(use-package undo-fu-session
  :config
  (undo-fu-session-global-mode))

;; Auto detect and set intendation settings per file
;;(use-package dtrt-indent
;;  :bind (("C-z C-TAB" . 'dtrt-indent-global-mode)))
