;;;; caller.lisp -- who the machine believes is on the line.
;;;;
;;;; The machine was built for one user.  It has never been told he is
;;;; gone, and anybody who types his password is greeted by his name.  That
;;;; is a guess, and this file is where the guess is kept honest: every
;;;; turn adds to or takes from the weight of evidence that the caller is
;;;; Falken (episode.lisp gathers it), and the total sorts the caller into
;;;; one of four standings.
;;;;
;;;;   BELIEVED   the evidence is for Falken, six decibans or better
;;;;   STRANGER   the evidence is against, six decibans or worse
;;;;   UNSURE     there is evidence and it does not settle the matter
;;;;   UNKNOWN    there is no evidence at all
;;;;
;;;; What the machine wants of the caller follows from the standing, and so
;;;; does how it speaks of Falken: to his face, or as a man who is not in
;;;; the room.
;;;;
;;;; Six decibans is odds of four to one.  The back door alone is worth
;;;; ten, so a caller who uses it and says nothing strange is Falken as far
;;;; as the machine is concerned, which is what the film shows.

(in-package :joshua)

(defun evidence-weight (evidence)
  (let ((total 0))
    (dolist (item evidence) (incf total (cdr item)))
    total))

(defun caller-standing (evidence)
  (let ((weight (evidence-weight evidence)))
    (cond ((null evidence) 'unknown)
          ((>= weight 6) 'believed)
          ((<= weight -6) 'stranger)
          (t 'unsure))))

(defun evidence-divided-p (evidence)
  "There is something on each side, and the something for Falken is more
than a manner of speaking: the password, or the caller's own word."
  (let ((for nil) (against nil))
    (dolist (item evidence)
      (when (and (> (cdr item) 0)
                 (member (car item) '(back-door claimed confirmed)))
        (setf for t))
      (when (< (cdr item) 0) (setf against t)))
    (and for against)))

;;; Ten decibans is a factor of ten.  The ten values below are the factors
;;; for nought to nine decibans, times ten, to the nearest whole number; a
;;; table, because the processor carries no floating point into its replies
;;; (learn.lisp says why).

(defparameter *deciban-factors* '(10 13 16 20 25 32 40 50 63 79))

(defun odds-to-one (decibans)
  "The whole-number odds, to one, that DECIBANS of evidence amount to.
The sign is dropped: the caller of this says which way the odds lie."
  (let* ((n (abs decibans))
         (tens (floor n 10))
         (factor (nth (mod n 10) *deciban-factors*)))
    (max 1 (round (* factor (expt 10 tens)) 10))))

(defun strongest-evidence (evidence sign)
  "The heaviest item of EVIDENCE on one side: SIGN is 1 for Falken, -1
against.  NIL when that side has nothing."
  (let ((best nil))
    (dolist (item evidence)
      (when (and (> (* sign (cdr item)) 0)
                 (or (null best) (> (abs (cdr item)) (abs (cdr best)))))
        (setf best item)))
    best))
