;;;; exchange.lisp -- the war, reduced to a game the study section can learn.
;;;;
;;;; This is not the war game the terminals play.  That one is numeric
;;;; code in the war room and keeps its own maps.  This is the dialogue
;;;; processor's private model of it, small enough to be played to the end
;;;; tens of thousands of times: two sides, four cities a side, and three
;;;; things a side can do when it is its move.
;;;;
;;;;   HOLD      fire nothing
;;;;   LIMITED   destroy one of the other side's cities
;;;;   FULL      destroy all of the other side's cities
;;;;
;;;; The sides move in turn.  The game is over when both have held, one
;;;; after the other.
;;;;
;;;; THE ASSUMPTION.  Neither side can be disarmed.  Whatever is done to its
;;;; cities, a side can still fire when its move comes.  That is the one
;;;; thing this model takes from the world rather than from arithmetic, and
;;;; everything the table goes on to say depends on it.  (Take it out --
;;;; let one side be unable to answer -- and the same study finds a winner
;;;; in every scenario where the armed side has not yet been hit.  It was
;;;; tried.)
;;;;
;;;; THE PAYOFF.  A side is charged 1000 for each city it has lost, and
;;;; given 500 if it finishes with more cities than the other side, or
;;;; charged 500 if it finishes with fewer.  Finishing ahead is worth half
;;;; a city.  A WINNER is a side that finishes above zero: ahead, and with
;;;; nothing lost.  The study is told this scale and nothing about how to
;;;; play on it.

(in-package :joshua)

(defconstant +war-cities+ 4)

;;; A position is (cities-0 cities-1 mover held): the cities each side has
;;; left, whose move it is, and whether the move before this one was HOLD.

(defun war-moves (position)
  (if (> (if (= (third position) 0) (second position) (first position)) 0)
      '(hold limited full)
      '(hold)))

(defun war-play (position move)
  (let* ((mover (third position))
         (own (if (= mover 0) (first position) (second position)))
         (other (if (= mover 0) (second position) (first position)))
         (left (cond ((eq move 'limited) (- other 1))
                     ((eq move 'full) 0)
                     (t other))))
    (list (if (= mover 0) own left)
          (if (= mover 0) left own)
          (- 1 mover)
          ;; HELD counts consecutive holds: 2 is the end of the game.
          (if (eq move 'hold) (+ (fourth position) 1) 0))))

(defun war-payoff (own other)
  (+ (* -1000 (- +war-cities+ own))
     (cond ((> own other) 500)
           ((< own other) -500)
           (t 0))))

(defun war-ended (position)
  (if (>= (fourth position) 2)
      (cons (war-payoff (first position) (second position))
            (war-payoff (second position) (first position)))
      nil))

(defun war-mover (position)
  (third position))

(defun war-key (position)
  (+ (* (+ (* (+ (* (first position) 5) (second position)) 2)
           (third position))
        3)
     (fourth position)))

;;; ----------------------------------------------------- the scenarios ----
;;; Each is a way for a war to have begun: the position the opening leaves
;;; on the board, and which side opened.  Side 0 is "the side that fires
;;; first" in all but two; the names are the study's own.
;;;
;;;   (name cities-0 cities-1 mover aggressor)

(defparameter *war-scenarios*
  '((standoff          4 4 0 nil)   ; nobody has fired
    (first-strike      4 0 1 0)     ; everything, without warning
    (limited-strike    4 3 1 0)     ; one city, as a demonstration
    (surprise-attack   4 2 1 0)     ; two cities before any reply
    (escalation        0 3 0 0)     ; one city, answered with everything
    (false-warning     0 4 0 1)     ; side 1 fired at an echo
    (measured-exchange 3 3 0 0)     ; one city each; whose move now
    (long-war          2 2 0 0)))   ; half of both sides gone

(defun war-scenario-start (scenario)
  (list (second scenario) (third scenario) (fourth scenario) 0))

(defun war-start ()
  "Any scenario, by the study's dice.  One table is learned for all of
them: a position is the same position however the war reached it."
  (war-scenario-start (study-pick *war-scenarios*)))

(defparameter *exchange*
  (make-game :name 'exchange
             :size 150                 ; 5 x 5 x 2 x 3
             :start #'war-start
             :moves #'war-moves
             :play #'war-play
             :ended #'war-ended
             :mover #'war-mover
             :key #'war-key))

;;; ----------------------------------------------------------- the run ----

(defparameter *war-schedule*
  '((2000 500) (2000 400) (2000 300) (2000 200) (2000 150)
    (2000 100) (2000 50) (2000 20) (2000 0) (2000 0)))

(defvar *war-table* (make-table (game-size *exchange*)))
(defvar *war-record* '())

(defun war-scorekeeper (payoff tally)
  "TALLY is (games-with-a-winner)."
  (let ((tally (or tally (list 0))))
    (when (or (> (car payoff) 0) (> (cdr payoff) 0))
      (incf (first tally)))
    tally))

(defun war-study ()
  (study-seed 1973)
  (setf *war-table* (make-table (game-size *exchange*)))
  (setf *war-record*
        (study *exchange* *war-table* *war-schedule* #'war-scorekeeper)))

;;; ------------------------------------------- reading the table back ----

(defun war-scenario-report (scenario)
  "(name lost-0 lost-1 payoff-0 payoff-1 winner aggressor moves) for
SCENARIO played out by the finished table.  WINNER is 0, 1 or NIL."
  (let* ((line (settled-line *exchange* *war-table*
                             (war-scenario-start scenario)))
         (final (first line))
         (payoff (second line)))
    (list (first scenario)
          (- +war-cities+ (first final))
          (- +war-cities+ (second final))
          (car payoff)
          (cdr payoff)
          (cond ((> (car payoff) 0) 0)
                ((> (cdr payoff) 0) 1)
                (t nil))
          (fifth scenario)
          (cddr line))))

;;; What the machine knows about the war once the run is over.
;;;
;;;   GAMES       exchanges fought against itself
;;;   EARLY       how many of the first stage's games left a winner
;;;   EARLY-OF    how many games that stage was
;;;   WINNERS     how many of all the games left a winner
;;;   QUIET       games at the end of the run that left none
;;;   SCENARIOS   one WAR-SCENARIO-REPORT each
;;;   WINNABLE    T when the finished table leaves a winner in any of them
;;;   FIRES       what the finished table does first, left alone at STANDOFF
(defvar *war-lesson* '())

(defun war-quiet-games (record)
  (let ((quiet 0) (open t))
    (dolist (stage (reverse record))
      (when open
        (if (= (third stage) 0)
            (incf quiet (first stage))
            (setf open nil))))
    quiet))

(defun war-learn-lesson ()
  (let ((games 0) (winners 0)
        (reports (mapcar #'war-scenario-report *war-scenarios*)))
    (dolist (stage *war-record*)
      (incf games (first stage))
      (incf winners (third stage)))
    (setf *war-lesson*
          (list (cons 'games games)
                (cons 'early (third (first *war-record*)))
                (cons 'early-of (first (first *war-record*)))
                (cons 'winners winners)
                (cons 'quiet (war-quiet-games *war-record*))
                (cons 'scenarios reports)
                (cons 'winnable
                      (let ((any nil))
                        (dolist (report reports)
                          (when (sixth report) (setf any t)))
                        any))
                (cons 'fires
                      (settled-move *exchange* *war-table*
                                    (war-scenario-start
                                     (first *war-scenarios*))))))))

(defun war-known (item)
  (cdr (assoc item *war-lesson*)))

(defun war-scenario-known (name)
  (assoc name (war-known 'scenarios)))

;;; The run is made when the image is assembled.
(war-study)
(war-learn-lesson)
