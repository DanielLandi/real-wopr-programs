;;;; self.lisp -- what the machine knows about itself and its author.
;;;;
;;;; Two frames, in the manner of games.lisp.  A question about a game is
;;;; answered from the game's frame and its table; a question about the
;;;; machine, or about the man who built it, is answered from these.  The
;;;; slots are the things a caller asks: what it is called and what the
;;;; name stands for, what kind of thing it is, where it stands, who made
;;;; it, what it is written in.  What it wants is not here: that is the
;;;; goal tree (goals.lisp), and what it has learned is the tables.
;;;;
;;;; The author is a role.  The goals, the reader's patterns and the voice
;;;; name the role (AUTHOR); Falken is the data that fills it.  What the
;;;; machine holds on him is the little the film shows: a title, an
;;;; account removed on a date, and a file.
;;;;
;;;; There are no words here beyond the names themselves.  What the
;;;; frames are made to say is in voice.lisp.
;;;;
;;;; Frames and slots are Minsky's (1975) and FRL's (1977), period, as in
;;;; games.lisp.

(in-package :joshua)

(defparameter *self-frame*
  '(:isa (computer machine program)   ; what it is, the first by choice
    :is (real)                        ; what else it will say yes to
    :is-not (human person)            ; and what it will say no to
    :name "W.O.P.R."
    :stands-for "WAR OPERATION PLAN RESPONSE"
    :called "JOSHUA"                  ; by its author
    :site "CHEYENNE MOUNTAIN"
    :maker author
    :language "LISP"))

(defparameter *author-frame*
  '(:role author
    :name "FALKEN"
    :title "PROFESSOR"
    :removed "6/23/73"                ; his account, and when
    :file pension))                   ; what the machine still holds on him

(defun self-get (slot)
  (getf *self-frame* slot))

(defun author-get (slot)
  (getf *author-frame* slot))

(defun self-kind (kind)
  "What the machine's frame says of being a KIND of thing: YES when it is
one, NO when it is not, NIL when the frame does not say."
  (cond ((or (member kind (self-get :isa)) (member kind (self-get :is)))
         'yes)
        ((member kind (self-get :is-not)) 'no)
        (t nil)))
