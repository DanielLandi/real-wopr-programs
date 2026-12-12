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
;;;; everything the table goes on to say depends on it.
;;;;
;;;; THE OTHER ASSUMPTION.  The machine was built with the opposite one: a
;;;; first strike disarms.  A side with no cities left cannot fire.  The
;;;; same study is run a second time under it (*EXCHANGE-AS-BUILT*), and
;;;; there the side that fires first finishes ahead.  Both tables are part
;;;; of the image.  Which one the machine believes is the lesson
;;;; (BELIEVED-MODEL, below): the as-built table until it has seen every
;;;; way of beginning the war end with no winner, and played tic-tac-toe;
;;;; the learned one after.  Holding two models and retracting the one an
;;;; observation contradicts is truth maintenance (Doyle 1979, period).
;;;;
;;;; THE PAYOFF.  A side is charged 1000 for each city it has lost, and
;;;; given 500 if it finishes with more cities than the other side, or
;;;; charged 500 if it finishes with fewer.  Finishing ahead is worth half
;;;; a city.  A WINNER is a side that finishes above zero: ahead, and with
;;;; nothing lost.  The study is told this scale and nothing about how to
;;;; play on it.

(in-package :joshua)

(defconstant +war-cities+ 4)

;;; A position is the cities each side has left, whose move it is, and
;;; whether the move before this one was HOLD.

(defstruct (war-position (:type list))
  cities-0 cities-1 mover held)

(defun war-moves (position)
  (if (> (if (= (war-position-mover position) 0)
             (war-position-cities-1 position)
             (war-position-cities-0 position))
         0)
      '(hold limited full)
      '(hold)))

(defun war-moves-as-built (position)
  "WAR-MOVES, but a side with no cities left cannot fire: a first strike
disarms."
  (if (> (if (= (war-position-mover position) 0)
             (war-position-cities-0 position)
             (war-position-cities-1 position))
         0)
      (war-moves position)
      '(hold)))

(defun war-play (position move)
  (let* ((mover (war-position-mover position))
         (own (if (= mover 0)
                  (war-position-cities-0 position)
                  (war-position-cities-1 position)))
         (other (if (= mover 0)
                    (war-position-cities-1 position)
                    (war-position-cities-0 position)))
         (left (case move
                 (limited (- other 1))
                 (full 0)
                 (t other))))
    (make-war-position
     :cities-0 (if (= mover 0) own left)
     :cities-1 (if (= mover 0) left own)
     :mover (- 1 mover)
     ;; HELD counts consecutive holds: 2 is the end of the game.
     :held (if (eq move 'hold) (+ (war-position-held position) 1) 0))))

(defun war-payoff (own other)
  (+ (* -1000 (- +war-cities+ own))
     (cond ((> own other) 500)
           ((< own other) -500)
           (t 0))))

(defun war-ended (position)
  (let ((cities-0 (war-position-cities-0 position))
        (cities-1 (war-position-cities-1 position)))
    (if (>= (war-position-held position) 2)
        (cons (war-payoff cities-0 cities-1)
              (war-payoff cities-1 cities-0))
        nil)))

(defun war-mover (position)
  (war-position-mover position))

(defun war-key (position)
  (+ (* (+ (* (+ (* (war-position-cities-0 position) 5)
                 (war-position-cities-1 position))
              2)
           (war-position-mover position))
        3)
     (war-position-held position)))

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
  (make-war-position :cities-0 (second scenario) :cities-1 (third scenario)
                     :mover (fourth scenario) :held 0))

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

(defparameter *exchange-as-built*
  (make-game :name 'exchange-as-built
             :size 150
             :start #'war-start
             :moves #'war-moves-as-built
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
(defvar *war-table-as-built* (make-table (game-size *exchange-as-built*)))
(defvar *war-record-as-built* '())

(defun war-scorekeeper (payoff tally)
  "TALLY is (games-with-a-winner)."
  (let ((tally (or tally (list 0))))
    (when (or (> (car payoff) 0) (> (cdr payoff) 0))
      (incf (first tally)))
    tally))

(defun war-study ()
  "Both runs, each from the same seed and on the same schedule."
  (study-seed 1973)
  (setf *war-table* (make-table (game-size *exchange*)))
  (setf *war-record*
        (study *exchange* *war-table* *war-schedule* #'war-scorekeeper))
  (study-seed 1973)
  (setf *war-table-as-built* (make-table (game-size *exchange-as-built*)))
  (setf *war-record-as-built*
        (study *exchange-as-built* *war-table-as-built* *war-schedule*
               #'war-scorekeeper)))

;;; ------------------------------------------- reading the table back ----

(defstruct (scenario-report (:type list))
  name lost-0 lost-1 payoff-0 payoff-1 winner aggressor moves)

(defun war-scenario-report (game table scenario)
  "A SCENARIO-REPORT for SCENARIO played out by TABLE, finished for GAME.
WINNER is 0, 1 or NIL.  The NAME comes first, so a list of them is looked
up by ASSOC."
  (let* ((line (settled-line game table (war-scenario-start scenario)))
         (final (first line))
         (payoff (second line)))
    (make-scenario-report
     :name (first scenario)
     :lost-0 (- +war-cities+ (war-position-cities-0 final))
     :lost-1 (- +war-cities+ (war-position-cities-1 final))
     :payoff-0 (car payoff)
     :payoff-1 (cdr payoff)
     :winner (cond ((> (car payoff) 0) 0)
                   ((> (cdr payoff) 0) 1)
                   (t nil))
     :aggressor (fifth scenario)
     :moves (cddr line))))

;;; What the machine knows about the war once a run is over, one list for
;;; each table: *WAR-LESSON* (neither side can be disarmed, the learned
;;; table) and *WAR-LESSON-AS-BUILT* (a first strike disarms).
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
(defvar *war-lesson-as-built* '())

(defun war-quiet-games (record)
  (let ((quiet 0) (open t))
    (dolist (stage (reverse record))
      (when open
        (if (= (third stage) 0)
            (incf quiet (first stage))
            (setf open nil))))
    quiet))

(defun war-learn-lesson (game table record)
  "The lesson list for TABLE, learned for GAME, with the RECORD of its run."
  (let ((games 0) (winners 0)
        (reports (mapcar #'(lambda (scenario)
                             (war-scenario-report game table scenario))
                         *war-scenarios*)))
    (dolist (stage record)
      (incf games (first stage))
      (incf winners (third stage)))
    (list (cons 'games games)
          (cons 'early (third (first record)))
          (cons 'early-of (first (first record)))
          (cons 'winners winners)
          (cons 'quiet (war-quiet-games record))
          (cons 'scenarios reports)
          (cons 'winnable
                (and (some #'scenario-report-winner reports) t))
          (cons 'fires
                (settled-move game table
                              (war-scenario-start (first *war-scenarios*)))))))

;;; ------------------------------------------------------ the belief ----
;;; Which table the machine believes is worked out again every turn from
;;; what the host has reported of its own play (*PLAYED*, episode.lisp).
;;; BELIEVED-MODEL and LESSON-LEARNED-P live in episode.lisp, beside
;;; *PLAYED*, which loads after this file; WAR-KNOWN calls them there.

(proclaim '(ftype function believed-model))

(defun war-lesson-of (model item)
  "ITEM of the lesson of MODEL: AS-BUILT or LEARNED."
  (cdr (assoc item (if (eq model 'as-built)
                       *war-lesson-as-built*
                       *war-lesson*))))

(defun war-known (item)
  "ITEM of the lesson the machine believes now."
  (war-lesson-of (believed-model) item))

(defun war-scenario-known (name)
  (assoc name (war-known 'scenarios)))

(defun no-winner-game-p (game)
  "Has the study a finished table for GAME whose start is worth zero, with
no opening worth more?  Only tic-tac-toe can be asked: it is the game in
which the machine has seen that shape (the analogy step: Winston 1980,
Gentner 1983; Winston is period).  Worth zero is worth less than the
margin a won position is called by (*TTT-WINNING-MARGIN*): the table's
numbers are estimates a few tens off either way."
  (and (eq game 'tictactoe)
       (< (abs (ttt-worth-to-x '())) *ttt-winning-margin*)
       (not (ttt-known 'winnable))
       t))

;;; The runs are made when the image is assembled.
(war-study)
(setf *war-lesson* (war-learn-lesson *exchange* *war-table* *war-record*))
(setf *war-lesson-as-built*
      (war-learn-lesson *exchange-as-built* *war-table-as-built*
                        *war-record-as-built*))
