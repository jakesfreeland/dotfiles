;;;  -*- lexical-binding: t; -*-
;;; terminal-setup.el -- Setup for (multiple) terminals
;;;

;; Use the excellent `vterm' terminal emulator. Fetch it from Github
;; since it's not on `elpa' or `melpa'.
(use-package vterm
  :demand t
  :vc (:url "https://github.com/akermu/emacs-libvterm" :rev :newest)
  :config
  (setq vterm-timer-delay nil
	vterm-max-scrollback 10000)
  (define-key vterm-mode-map (kbd "C-z") nil)
  (define-key vterm-mode-map (kbd "C-z C-z") #'vterm--self-insert))

;; The Elisp code below implements an interface to making and managing
;; `vterm' buffers that I've called `vterm-session'.
;;
;; First, some helper functions that will be used in the definitions
;; of the key-bound `vterm-session/*' functions:

(defun collapse-tilde (path)
  "Un-expand the `~' character in a path, i.e. `string-replace' the full
home directory path with a `~/'."
  (string-replace (expand-file-name "~/") "~/" path))

(defmacro projectify (body)
  "If we're in a project, set the current working directory to the root
directory of that project. This \"projectifies\" the BODY by making it
think it's in the root of the project (if there is a project), which
causes functions that look out from the current directory to have vision
over the whole project tree"
  `(let ((proj (project-current nil)))
     (let ((default-directory (if proj
				  (project-root proj)
				default-directory)))
       ,body)))

(defun cwd ()
  "Get the current working directory. Implemented as `pwd' with the
returned string's tilde collapsed."
  (let ((inhibit-message t))
     (mapconcat #'identity
		(cdr (split-string
		      (collapse-tilde (pwd))
		      " "))
		" ")))

(defun cwd-project ()
  "Get the current working directory, or the root directory of the
current project (in the case that we're in a project). Implemented as
`pwd' with the returned string's tilde collapsed."
  (let ((inhibit-message t))
    (projectify
     (mapconcat #'identity
		(cdr (split-string
		      (collapse-tilde (pwd))
		      " "))
		" "))))

(defun buffer-names-matching-regexp (regexp)
  "Return a list of buffers whose names match `regexp'."
  (require 'cl-lib)
  (cl-remove-if-not
   (lambda (buf-name)
     (string-match-p regexp buf-name))
   (mapcar #'buffer-name (buffer-list))))

(defun vterm-session/go (dir &optional force-new)
  "Go to a `vterm' session for the directory DIR. If a session already
exists for DIR, jump to it; else, create a new vterm session in DIR.
If FORCE-NEW is `t', then a new session will be created unconditionally
(even if one already exists for DIR).

In the case that DIR is subdirectory of a project, the following logic
applies:

- If a `vterm' session already exists for DIR, then jump to it. Else,
- If a `vterm' session already exists for the project root directory,
  then jump to that. Else,
- Create a new `vterm' session for the project root directory.
│
└──> (This raises the question of how to create a new vterm instance
for DIR itself -- that is done by passing FORCE-NEW as `t'.)"
  (let ((default-directory dir)
	(vterm-buf-name (concat "*vterm* " dir)))
    (if (and (get-buffer vterm-buf-name) (not force-new))
	(pop-to-buffer vterm-buf-name)
      (let ((project-dir (cwd-project)))
	(if (and (not (equal dir project-dir))
		 (not force-new))
	    (let ((vterm-proj-buf-name (concat "*vterm* " project-dir)))
	      (if (get-buffer vterm-proj-buf-name)
		  (pop-to-buffer vterm-proj-buf-name)
		(projectify (vterm-other-window vterm-proj-buf-name))))
	  (vterm-other-window vterm-buf-name))))))

(defun vterm-session/in-vterm-buffer-for-dir-p (dir)
  "Check whether we're currently in a `vterm' session buffer for the
directory DIR."
  (string-match
   (rx string-start
       "*vterm* "
       (literal (collapse-tilde dir))
       (optional " <"
		 (one-or-more digit)
		 ">"))
   (buffer-name (current-buffer))))

;; Now the main event: wrappers around `vterm' which enable:
;; - creating new sessions with descriptive names
;;   (`vterm-session/create-*')
;; - switching to existsing sessions by way of a completing-read
;;   (`vterm-session/select')

(defun vterm-session/create-in-current-directory (arg)
  "Create or jump to a new `vterm' session in the current directory
(meaning, that from which this command was executed). If one already
exists there, then jump to it, else create a new session and name the
buffer after the current directory.

If a prefix argument is passed, then a new session will be created
unconditionally (even if one already exists for the current directory)."
  (interactive "P")
  (let ((current-directory (cwd)))
    (vterm-session/go current-directory
		      (or arg
			  (vterm-session/in-vterm-buffer-for-dir-p
			   current-directory)))))

(defun vterm-session/create-in-chosen-directory (arg)
  "Prompt for a directory in which to create a new, or jump to an
existing, `vterm' session.

If a prefix argument is passed, then a new session will be created
unconditionally."
  (interactive "P")
  (let ((dir (read-directory-name "Open vterm in: ")))
    (if dir
        (vterm-session/go dir arg))))

(defun vterm-session/select (arg)
  "Provide a completion menu of all active `vterm' sessions (whose names
match the format used by `vterm-session/go'), and jump to the selected
candidate.

If a prefix argument is passed, then the jump will happen in the current
window, instead of popping to another window"
  (interactive "P")
  (let ((vterm-buffer-names (buffer-names-matching-regexp
			     (rx string-start
				 "*vterm* "
				 (one-or-more nonl)
				 (optional " <"
					   (one-or-more digit)
					   ">")))))
    (if (not vterm-buffer-names)
	(message "No vterm sessions to choose from.")
      (let ((buf-name (completing-read
		       "Select vterm session: " vterm-buffer-names)))
	(if arg
	    (switch-to-buffer buf-name)
	  (pop-to-buffer buf-name
			 #'display-buffer-use-least-recent-window))))))

; ---

(use-package eat
  :vc (:url "https://codeberg.org/akib/emacs-eat" :rev :newest)
  :config
  (define-key eat-semi-char-mode-map (kbd "C-z") nil)
  (define-key eat-semi-char-mode-map (kbd "C-z C-z") #'eat-self-input)
  (setq eat-kill-buffer-on-exit t))

(defun eat-session/go (dir &optional force-new)
  "Go to a `eat' session for the directory DIR. If a session already
exists for DIR, jump to it; else, create a new eat instance in DIR.

If FORCE-NEW is `t', then a new session will be created unconditionally
(even if one already exists for DIR)."
  (let ((eat-buffer-name (concat "*eat* " dir)))
    (if (and (get-buffer eat-buffer-name) (not force-new))
	(pop-to-buffer eat-buffer-name)
      (let ((default-directory dir))
	(eat)))))

;; Now the main event: wrappers around `eat' which enable:
;; - creating new sessions with descriptive names
;;   (`eat-session/create-*')
;; - switching to existsing sessions by way of a completion menu
;;   (`eat-session/select')

(defun eat-session/create-in-current-directory (arg)
  "Create or jump to a new `eat' session in the current directory
(that from which this command was executed). If one already exists there,
then jump to it, else create a new session and name the buffer after
the current directory.

If a prefix argument is passed, then a new session will be created
unconditionally (even if one already exists for the current directory)."
  (interactive "P")
  (let ((current-directory (cwd)))
    (eat-session/go current-directory arg)))

(defun eat-session/create-in-chosen-directory (arg)
  "Prompt for a directory in which to create a new, or jump to an existing,
`eat' session.

If a prefix argument is passed, then a new session will be created
unconditionally."
  (interactive "P")
  (let ((dir (read-directory-name "Open eat in: ")))
    (if dir
        (eat-session/go dir arg))))

(defun eat-session/create-in-home-directory (arg)
  (interactive "P")
  (eat-session/go "~/" arg))

(defun eat-session/open-in-ndev (&optional cmd)
  (interactive)
  (let ((dir default-directory))
    (with-current-buffer (eat nil t)
      (accept-process-output (get-buffer-process (current-buffer)) 2)
      (eat-term-send-string eat-terminal
                            (format "ndev\ncd %s\nclear && printf '\\e[3J'\n%s"
                                    (shell-quote-argument (expand-file-name dir))
                                    (if cmd (concat cmd "\n") ""))))))

(keybinds
 "C-z n" eat-session/open-in-ndev
 "C-z c" (==> (eat-session/open-in-ndev "claude"))
 "C-z ." eat-session/create-in-current-directory
 "C-z ," eat-session/create-in-chosen-directory
 "C-z ~" eat-session/create-in-home-directory
 "C-z /" eat-session/select)
