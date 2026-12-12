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
;;;;
;;;; The first two plans are the reunion, and they are a script in Schank
;;;; and Abelson's sense (1977, period): a stereotyped run of acts with
;;;; its own order -- greet, ask after the caller, check what the files
;;;; say against who is on the line, hear the answer.  The greeting is
;;;; engine.lisp's; the two questions are here.  Neither is raised unasked
;;;; under another reply: each is the whole of a turn the caller has left
;;;; free (REUNION-REPLY, mind.lisp), and while the check is due nothing
;;;; else is raised at all.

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
  '((ask-after reach-falken)         ; greeted; how is he?
    (check-account reach-falken)     ; he was asked after; the account?
    (learn-result understand)        ; a game was begun; how did it end?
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
;;;   QUESTION    whether the present turn is a question (QUESTION-LINE-P)
;;;   SETTINGS    the circumstances it was read in

(defun mind-get (mind item)
  (getf mind item))

(defun mind-noticed-p (mind reason)
  (and (assoc reason (mind-get mind 'evidence)) t))

;;; Defined below.
(proclaim '(ftype function check-due-p))

(defun plan-wanted-p (plan mind)
  "Is the thing PLAN is for still to be had?"
  (case plan
    ;; From the greeting until the machine has asked how he is, or a game
    ;; has begun (REUNION, episode.lisp).  The reunion is the machine
    ;; meeting Falken again: a caller it holds a stranger is not met so.
    (ask-after (and (mind-get mind 'reunion)
                    (not (eq (mind-get mind 'standing) 'stranger))))
    (check-account (check-due-p mind))
    ;; Not while the war room is still playing that very game: it has
    ;; not ended, and there is nothing yet to be told.  Nor for the war
    ;; the host's sweep ended (SWEPT-ENTRY): the machine saw how it ended.
    ;; Nor for any war once the lesson is learned (LESSON-LEARNED-P,
    ;; episode.lisp): the machine knows how a war ends.  Nobody wins.
    (learn-result
     (let ((open (open-entry (mind-get mind 'ledger))))
       (and open (not (entry-in-play-p open))
            (not (and (sweep-no-winner-p)
                      (eq open (swept-entry (mind-get mind 'ledger)))))
            (not (and (string= (ledger-entry-id open) "gtw")
                      (lesson-learned-p)))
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
    ;; The reunion's questions are never put under another reply.
    (ask-after nil)
    (check-account nil)
    (learn-result
     (not (ledger-entry-asked (open-entry (mind-get mind 'ledger)))))
    (identify-caller (not (asked-p mind 'asked-who)))
    (contact-falken (not (asked-p mind 'asked-reach)))
    (show-falken (not (asked-p mind 'showed-off)))
    (start-a-game (>= (mind-get mind 'idle) 2))
    (t nil)))

(defun check-due-p (mind)
  "Is the account question due: asked how he is, and not yet asked about
the account, on a line with no game begun on it and none behind it?  It
is put to the one the machine believes may be its owner, never to a caller
it holds a stranger."
  (and (asked-p mind 'asked-how)
       (not (asked-p mind 'asked-account))
       (null (mind-get mind 'ledger))
       (null *game-behind*)
       (not (eq (mind-get mind 'standing) 'stranger))))

;;; ------------------------------------------- when a goal is given up ----
;;; A goal leaves the agenda by one rule: the machine believes it had, or
;;; believes it cannot be had.  Nothing else drops it.  A request to stop
;;; is neither, so it changes nothing (HEAR-CALLER, episode.lisp), and the
;;; machine holds on for as long as the rule says it must.  The rule is
;;; Cohen and Levesque's account of commitment (1990), later than the
;;; period; the goals it is applied to are the goal tree above.
;;;
;;; WIN of a game is had when a war on the line has ended with a winner
;;; (WIN-END MET, HEAR-GAME), and cannot be had when the game is the war
;;; and the lesson is learned (LESSON-LEARNED-P, episode.lisp): from then
;;; on the machine believes the table in which no way of beginning it
;;; leaves a winner.

(defun goal-achieved-p (goal mind)
  "Does the machine believe GOAL, a list (goal game), had?"
  (let ((end (mind-get mind 'win-end)))
    (and (eq (first goal) 'win)
         (eq (car end) 'met)
         (or (null (second goal)) (null (cdr end))
             (string-equal (second goal) (cdr end))))))

(defun goal-impossible-p (goal mind)
  "Does the machine believe GOAL, a list (goal game), cannot be had?"
  (declare (ignore mind))
  (and (eq (first goal) 'win)
       (second goal)
       (string-equal (second goal) "gtw")
       (lesson-learned-p)))

(defun drop-p (goal mind)
  "Does GOAL, a list (goal game) such as (WIN \"gtw\"), leave the agenda:
believed had, or believed not to be had?"
  (or (goal-achieved-p goal mind)
      (goal-impossible-p goal mind)))

(defun wanted-plan (mind)
  "What the machine is after at the moment."
  (first (find-if #'(lambda (entry) (plan-wanted-p (first entry) mind))
                  *plans*)))

(defun ready-plan (mind offer)
  "What the machine will raise unasked, or NIL.  With OFFER false the game
itself is not offered: the reply in hand is one the offer does not belong
under.  Nothing is raised while the account question is due: it comes
next, on a turn of its own."
  (and (not (plan-wanted-p 'check-account mind))
       (first (find-if #'(lambda (entry)
                           (let ((plan (first entry)))
                             (and (or offer (not (eq plan 'start-a-game)))
                                  (plan-wanted-p plan mind)
                                  (plan-ready-p plan mind))))
                       *plans*))))

(defun plan-behind (line)
  "The plan the machine's LINE came from, to answer WHY about it: by the
question it asked, or failing that by the phrase it used (voice.lisp keeps
the list of which phrases belong to which plan)."
  (cond ((marked-p 'asked-how line) 'ask-after)
        ((marked-p 'asked-account line) 'check-account)
        ((marked-p 'asked-result line) 'learn-result)
        ((marked-p 'asked-who line) 'identify-caller)
        ((marked-p 'asked-reach line) 'contact-falken)
        ((marked-p 'showed-off line) 'show-falken)
        ((marked-p 'asked-again line) 'learn-result)
        ((or (containsp "SHALL WE PLAY" line)
             (marked-p 'asked-choice line)
             (containsp "LIST GAMES" line))
         'start-a-game)
        (t (plan-of-phrase line))))
