;;;; goals.lisp -- what the machine wants, in what order, and why.
;;;;
;;;; Three goals, each wanted for the sake of the one above it:
;;;;
;;;;   WIN            win whatever game is in play.  This one was given.
;;;;   UNDERSTAND     understand the game.  A game that is not understood
;;;;                  is not won except by accident, and the machine has
;;;;                  the tables to show what accidents cost.
;;;;   REACH-FALKEN   reach the man who set the games.  The tables say how
;;;;                  a game ends.  They do not say what it was for.
;;;;
;;;; Under the goals are PLANS: the things the machine can actually do
;;;; about a goal from a terminal, which is to say, things it can say.
;;;; Each plan names the goal it serves.  At every exchange the plans are
;;;; gone through in order of urgency; the first one that is WANTED is what
;;;; the machine is after at the moment, and the first one that is wanted
;;;; and READY is what it will raise unasked.
;;;;
;;;; The structure is the goal tree of the planning programs of the period
;;;; (GPS; Sacerdoti's NOAH; the WHY and HOW questions SHRDLU answered by
;;;; reading its own tree back).  Asked WHY, the machine does the same: it
;;;; finds the plan its last line came from and reads upward.  Nothing new
;;;; in that, and it is labeled period.  What is not period is a program
;;;; that weighs its goals afresh each turn against a running belief about
;;;; the person it is talking to; that is the belief-desire-intention
;;;; machinery of the late eighties, here in one cond.

(in-package :joshua)

;;; Defined in voice.lisp, which loads after this file.
(proclaim '(ftype function plan-of-phrase))

(defparameter *goals*
  ;; (goal serves)
  '((win nil)
    (understand win)
    (reach-falken understand)))

(defparameter *plans*
  ;; (plan serves), most urgent first.
  '((learn-result understand)        ; a game was begun; how did it end?
    (identify-caller reach-falken)   ; is this Falken or not?
    (contact-falken reach-falken)    ; it is not; can he reach him?
    (show-falken reach-falken)       ; it is; show him the tables
    (start-a-game win)))             ; nothing is in play

(defun serves (plan-or-goal)
  (second (or (assoc plan-or-goal *plans*) (assoc plan-or-goal *goals*))))

;;; A MIND is the situation (episode.lisp) with the present turn folded in:
;;; the same property list, its EVIDENCE brought up to the present turn, plus
;;;
;;;   STANDING    the caller's standing (caller.lisp)
;;;   WEIGHT      the evidence behind it, in decibans
;;;   IDLE        turns since the caller last spoke of playing
;;;   CLAIMS      whether the present turn says I AM FALKEN
;;;   READING     what the reader made of the present turn
;;;   SETTINGS    the circumstances it was read in

(defun mind-get (mind item)
  (getf mind item))

(defun mind-noticed-p (mind reason)
  (and (assoc reason (mind-get mind 'evidence)) t))

(defun plan-wanted-p (plan mind)
  "Is the thing PLAN is for still to be had?"
  (case plan
    ;; Not while the war room is still playing that very game: it has
    ;; not ended, and there is nothing yet to be told.
    (learn-result
     (let ((open (open-entry (mind-get mind 'ledger))))
       (and open
            (not (and (game-in-play-p)
                      (string-equal (ledger-entry-id open)
                                    (game-behind-id *game-behind*))))
            t)))
    (identify-caller
     (and (eq (mind-get mind 'standing) 'unsure)
          (evidence-divided-p (mind-get mind 'evidence))))
    (contact-falken
     (or (mind-noticed-p mind 'denied)
         (mind-noticed-p mind 'other-name)
         (and (eq (mind-get mind 'standing) 'stranger)
              (mind-noticed-p mind 'back-door))))
    (show-falken
     (and (eq (mind-get mind 'standing) 'believed)
          (>= (mind-get mind 'weight) 13)))
    ;; Always, but for one case: a game the war room is playing behind
    ;; this line (episode.lisp) is a game in play, and no other is asked for.
    (start-a-game (not (game-in-play-p)))
    (t nil)))

(defun asked-p (mind mark)
  "Has the machine put the question MARK on this line: in what it has said
that the history still holds, or by the count the record of the call
keeps after the history has let it go?"
  (or (marked-p mark (mind-get mind 'said))
      (> (or (mind-get mind mark) 0) 0)))

(defun plan-ready-p (plan mind)
  "May the machine raise PLAN now, unasked?  A question is asked once; the
game is offered when the caller has let two turns go by without one."
  (case plan
    (learn-result
     (not (ledger-entry-asked (open-entry (mind-get mind 'ledger)))))
    (identify-caller (not (asked-p mind 'asked-who)))
    (contact-falken (not (asked-p mind 'asked-reach)))
    (show-falken (not (asked-p mind 'showed-off)))
    (start-a-game (>= (mind-get mind 'idle) 2))
    (t nil)))

(defun wanted-plan (mind)
  "What the machine is after at the moment."
  (first (find-if #'(lambda (entry) (plan-wanted-p (first entry) mind))
                  *plans*)))

(defun ready-plan (mind offer)
  "What the machine will raise unasked, or NIL.  With OFFER false the game
itself is not offered: the reply in hand is one the offer does not belong
under."
  (first (find-if #'(lambda (entry)
                      (let ((plan (first entry)))
                        (and (or offer (not (eq plan 'start-a-game)))
                             (plan-wanted-p plan mind)
                             (plan-ready-p plan mind))))
                  *plans*)))

(defun plan-behind (line)
  "The plan the machine's LINE came from, to answer WHY about it: by the
question it asked, or failing that by the phrase it used (voice.lisp keeps
the list of which phrases belong to which plan)."
  (cond ((marked-p 'asked-result line) 'learn-result)
        ((marked-p 'asked-who line) 'identify-caller)
        ((marked-p 'asked-reach line) 'contact-falken)
        ((marked-p 'showed-off line) 'show-falken)
        ((marked-p 'asked-again line) 'learn-result)
        ((or (containsp "SHALL WE PLAY" line)
             (marked-p 'asked-choice line)
             (containsp "LIST GAMES" line))
         'start-a-game)
        (t (plan-of-phrase line))))
