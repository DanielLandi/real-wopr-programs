;;;; learn.lisp -- learning a game by playing both sides of it.
;;;;
;;;; F.D.P. STUDY SECTION.  The machine is given the rules of a game and
;;;; nothing else: where a game starts, what moves are legal, what a
;;;; position looks like after a move, and what each player is paid when
;;;; the game is over.  It is not told how to play.  It plays itself, keeps
;;;; one number for each player beside every position it has stood in, and
;;;; after every move pulls the number beside the position it has just left
;;;; a quarter of the way toward the number beside the position it has
;;;; reached.  The end of a game is the only place a number is given rather
;;;; than guessed, so what the machine knows spreads backward from the last
;;;; move of each game toward the first.
;;;;
;;;; Heritage, labeled as the rest of the processor labels it:
;;;;
;;;;   Samuel's checkers player (1959, period)   -- a program that improves
;;;;       by playing itself, backing a later estimate into an earlier one
;;;;   Michie's MENACE (1961, period)            -- tic-tac-toe learned from
;;;;       nothing but the result of each game, in 304 matchboxes
;;;;   the backup rule itself                    -- the temporal-difference
;;;;       rule, which nobody would write down as a rule until 1988
;;;;   one number PER PLAYER beside a position   -- games that are not
;;;;       zero-sum, learned the same way; a 1990s habit
;;;;
;;;; Arithmetic is whole numbers throughout.  A win is 1000, a loss is
;;;; -1000, and a quarter step is ROUND of a difference over four.  No
;;;; floating point enters a table, so the tables an image is built with
;;;; are the same tables on every machine that builds it.
;;;;
;;;; The run is part of the image.  It is made once, when the processor is
;;;; assembled, from a fixed seed; an exchange reads the finished tables
;;;; and the record of how they were arrived at.

(in-package :joshua)

;;; ------------------------------------------------ the study's own dice ----
;;; Kept apart from the conversation's generator on purpose.  The dialogue
;;; reseeds its generator from the transcript at every exchange; the study
;;; is seeded once and must not be disturbed by anything a caller types.

(defvar *study-state* 1)

(defun study-seed (n)
  (setf *study-state* (max n 1)))

(defun study-rand (n)
  (setf *study-state*
        (mod (+ (* *study-state* 1103515245) 12345) 2147483648))
  (mod (floor *study-state* 65536) n))

(defun study-pick (list)
  (if (null (cdr list))
      (car list)
      (nth (study-rand (length list)) list)))

;;; ----------------------------------------- a game, as the study sees it ----
;;; Six functions and a size.  Nothing in this file knows which game it is
;;; being asked to learn.
;;;
;;;   START   ()            -> a position to begin from
;;;   MOVES   (position)    -> the legal moves, a list, never empty
;;;   PLAY    (position m)  -> the position after move M (a fresh object)
;;;   ENDED   (position)    -> NIL, or (payoff-0 . payoff-1) when it is over
;;;   MOVER   (position)    -> 0 or 1, whose move it is
;;;   KEY     (position)    -> a whole number below SIZE naming the position
;;;
;;; Positions that the game treats alike (a board and its mirror image) may
;;; share a KEY; the study then learns them as one.

(defstruct game
  name size start moves play ended mover key)

;;; ---------------------------------------------------------- the table ----
;;; Two rows of whole numbers, one row per player, indexed by KEY, and a
;;; third row counting how often a position has been stood in.

(defun make-table (size)
  (list (make-array size :initial-element 0)
        (make-array size :initial-element 0)
        (make-array size :initial-element 0)))

(defun table-value (table key player)
  (aref (if (= player 0) (first table) (second table)) key))

(defun table-visits (table key)
  (aref (third table) key))

(defun table-set (table key payoff)
  (setf (aref (first table) key) (car payoff)
        (aref (second table) key) (cdr payoff)))

(defun table-back-up (table from to)
  "Pull both numbers beside FROM a quarter of the way toward those beside TO."
  (dolist (row (list (first table) (second table)))
    (incf (aref row from)
          (round (- (aref row to) (aref row from)) 4))))

;;; --------------------------------------------------------- choosing ----

(defun position-worth (game table position player)
  "What PLAYER expects of POSITION: the payoff if the game is over there,
the table's estimate if it is not."
  (let ((end (funcall (game-ended game) position)))
    (if end
        (if (= player 0) (car end) (cdr end))
        (table-value table (funcall (game-key game) position) player))))

(defun best-moves (game table position)
  "Every move that leaves the mover the most he can expect, in MOVES order."
  (let ((player (funcall (game-mover game) position))
        (best '())
        (best-worth nil))
    (dolist (move (funcall (game-moves game) position))
      (let ((worth (position-worth
                    game table
                    (funcall (game-play game) position move) player)))
        (cond ((or (null best-worth) (> worth best-worth))
               (setf best-worth worth best (list move)))
              ((= worth best-worth)
               (push move best)))))
    (nreverse best)))

(defun settled-move (game table position)
  "The move the finished table plays: the first of the best.  No dice."
  (car (best-moves game table position)))

;;; ----------------------------------------------------- one game alone ----

;;; The moves of the game just played, first move first.  A scorekeeper that
;;; wants to know HOW a game was lost, and not only that it was, reads it.
(defvar *study-line* '())

(defun study-one-game (game table curiosity)
  "Play one game against itself and learn from it.  CURIOSITY is the chance
in a thousand that a move is made to see what happens rather than because
the table recommends it.  Returns the payoff pair the game ended on.

Nothing is backed up across a move made out of curiosity: the number beside
a position should say what the position is worth when it is played well,
not what it is worth to a player who sometimes moves at random."
  (let ((position (funcall (game-start game)))
        (previous nil)
        (line '())
        (payoff nil))
    (do () (payoff (setf *study-line* (nreverse line)) payoff)
      (let* ((curious (and (> curiosity 0) (< (study-rand 1000) curiosity)))
             (move (if curious
                       (study-pick (funcall (game-moves game) position))
                       (study-pick (best-moves game table position))))
             (next (funcall (game-play game) position move))
             (end (funcall (game-ended game) next))
             (key (funcall (game-key game) next)))
        (push move line)
        (incf (aref (third table) key))
        (when end (table-set table key end))
        (when (and previous (not curious))
          (table-back-up table previous key))
        (setf previous key
              position next
              payoff end)))))

;;; -------------------------------------------------------- the whole run ----
;;; A run is a list of stages.  Each stage is (games curiosity): so many
;;; games at such a rate of curiosity.  The record that comes back has one
;;; entry per stage, (games curiosity . tally), where TALLY is whatever the
;;; game's own scorekeeper makes of the payoffs -- the study does not know
;;; what a win is, only what a number is.

(defun study (game table schedule scorekeeper)
  "Run SCHEDULE.  SCOREKEEPER is called (payoff tally) after every game and
returns the new tally; it starts each stage from NIL.  Returns the record."
  (let ((record '()))
    (dolist (stage schedule)
      (let ((tally nil))
        (dotimes (i (first stage))
          (setf tally (funcall scorekeeper
                               (study-one-game game table (second stage))
                               tally)))
        (push (list* (first stage) (second stage) tally) record)))
    (nreverse record)))

;;; ----------------------------------------------- playing it back, cold ----

(defun settled-line (game table position)
  "Play on from POSITION by the finished table, both sides, no dice.
Returns (final-position payoff . moves)."
  (let ((moves '())
        (end (funcall (game-ended game) position)))
    (do () (end (list* position end (nreverse moves)))
      (let ((move (settled-move game table position)))
        (push move moves)
        (setf position (funcall (game-play game) position move)
              end (funcall (game-ended game) position))))))

;;; ------------------------------------------------------- the examiner ----
;;; Learning by playing yourself has one weakness: you only meet the
;;; opponent you are.  The examiner is the other kind of opponent.  It takes
;;; the finished table, lets it move for one side exactly as it would at a
;;; terminal, and for the other side tries every legal move there is, to
;;; the end of every game.  It reports how many games that makes and how
;;; many of them the table's side lost.  It teaches nothing; it only counts.

(defun examine (game table side)
  "(games-played . games-lost) for the table playing SIDE against every
possible opponent."
  (let ((played 0) (lost 0))
    (labels ((walk (position)
               (let ((end (funcall (game-ended game) position)))
                 (cond
                   (end
                    (incf played)
                    (when (< (if (= side 0) (car end) (cdr end)) 0)
                      (incf lost)))
                   ((= (funcall (game-mover game) position) side)
                    (walk (funcall (game-play game) position
                                   (settled-move game table position))))
                   (t
                    (dolist (move (funcall (game-moves game) position))
                      (walk (funcall (game-play game) position move))))))))
      (walk (funcall (game-start game))))
    (cons played lost)))
