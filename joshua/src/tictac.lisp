;;;; tictac.lisp -- tic-tac-toe, given to the study section to learn.
;;;;
;;;; The first game Falken set the machine, and the one it understands
;;;; completely.  This file states the rules (learn.lisp does the learning),
;;;; makes the run, and then reads the finished table back into the few
;;;; sentences a player would actually say about the game: what each
;;;; opening is worth, which replies hold it, and how many games were lost
;;;; finding that out.
;;;;
;;;; Nothing here says that the game is a draw.  The table says it, or it
;;;; does not; *TTT-LESSON* at the bottom is where the processor finds out.
;;;;
;;;; A board is a vector of nine cells, numbered as a telephone dial is not:
;;;;
;;;;        0 | 1 | 2
;;;;       ---+---+---
;;;;        3 | 4 | 5          0 is empty, 1 is X, 2 is O.  X moves first.
;;;;       ---+---+---
;;;;        6 | 7 | 8

(in-package :joshua)

(defparameter *ttt-rows*
  '((0 1 2) (3 4 5) (6 7 8) (0 3 6) (1 4 7) (2 5 8) (0 4 8) (2 4 6)))

;;; The eight ways a square can be turned or turned over.  Each is the list
;;; of cells a turned board takes its nine cells from.  A board and any of
;;; its turnings are one position to the study, which is the saving
;;; Michie's matchboxes were built on: 304 boxes rather than thousands.
(defparameter *ttt-turnings*
  '((0 1 2 3 4 5 6 7 8) (6 3 0 7 4 1 8 5 2)
    (8 7 6 5 4 3 2 1 0) (2 5 8 1 4 7 0 3 6)
    (2 1 0 5 4 3 8 7 6) (6 7 8 3 4 5 0 1 2)
    (0 3 6 1 4 7 2 5 8) (8 5 2 7 4 1 6 3 0)))

(defun ttt-start ()
  (make-array 9 :initial-element 0))

(defun ttt-count (board mark)
  (let ((n 0))
    (dotimes (i 9) (when (= (aref board i) mark) (incf n)))
    n))

(defun ttt-mover (board)
  (if (= (ttt-count board 1) (ttt-count board 2)) 0 1))

(defun ttt-moves (board)
  (let ((moves '()))
    (dotimes (i 9) (when (= (aref board i) 0) (push i moves)))
    (nreverse moves)))

(defun ttt-play (board cell)
  (let ((next (make-array 9)))
    (dotimes (i 9) (setf (aref next i) (aref board i)))
    (setf (aref next cell) (+ 1 (ttt-mover board)))
    next))

(defun ttt-row-of (board mark)
  (some #'(lambda (row)
            (and (= (aref board (first row)) mark)
                 (= (aref board (second row)) mark)
                 (= (aref board (third row)) mark)))
        *ttt-rows*))

(defun ttt-ended (board)
  (cond ((ttt-row-of board 1) '(1000 . -1000))
        ((ttt-row-of board 2) '(-1000 . 1000))
        ((= (ttt-count board 0) 0) '(0 . 0))
        (t nil)))

(defun ttt-key (board)
  "The smallest base-three reading of BOARD over its eight turnings."
  (let ((best nil))
    (dolist (turning *ttt-turnings*)
      (let ((n 0))
        (dolist (cell turning)
          (setf n (+ (* n 3) (aref board cell))))
        (when (or (null best) (< n best))
          (setf best n))))
    best))

(defparameter *tic-tac-toe*
  (make-game :label 'tic-tac-toe
             :size 19683               ; three to the ninth
             :start #'ttt-start
             :moves #'ttt-moves
             :play #'ttt-play
             :ended #'ttt-ended
             :mover #'ttt-mover
             :key #'ttt-key))

;;; ------------------------------------------- naming the first two moves ----
;;; A player does not say "cell six".  He says a corner, the center, the
;;; edge across from it.  An opening is one of three kinds; a reply is
;;; named for where it stands against the opening.

(defun ttt-kind (cell)
  (cond ((= cell 4) 'center)
        ((member cell '(0 2 6 8)) 'corner)
        (t 'edge)))

(defun ttt-turned-to (cell turning)
  "Where CELL lands when the board is given TURNING."
  (position cell turning))

(defun ttt-standard-turning (opening)
  "A turning that carries OPENING to cell 4, 0 or 1."
  (find-if #'(lambda (turning)
               (member (ttt-turned-to opening turning) '(4 0 1)))
           *ttt-turnings*))

(defun ttt-reply-kind (opening reply)
  "REPLY named against OPENING: CENTER, CORNER, EDGE, OPPOSITE-CORNER,
NEAR-CORNER, FAR-CORNER, NEAR-EDGE, FAR-EDGE, SIDE-EDGE or OPPOSITE-EDGE."
  (let* ((turning (ttt-standard-turning opening))
         (o (ttt-turned-to opening turning))
         (r (ttt-turned-to reply turning)))
    (cond ((= r 4) 'center)
          ((= o 4) (ttt-kind r))
          ((= o 0) (cond ((= r 8) 'opposite-corner)
                         ((member r '(2 6)) 'near-corner)
                         ((member r '(1 3)) 'near-edge)
                         (t 'far-edge)))
          (t       (cond ((= r 7) 'opposite-edge)
                         ((member r '(0 2)) 'near-corner)
                         ((member r '(6 8)) 'far-corner)
                         (t 'side-edge))))))

;;; --------------------------------------------------------- the run ----
;;; Twenty thousand games.  The machine starts by moving at random half the
;;; time, because a table of zeroes recommends nothing, and is made less
;;; curious stage by stage until, for the last four thousand games, it
;;; plays only what it believes.  What it believes by then is the lesson.

(defparameter *ttt-schedule*
  '((2000 500) (2000 400) (2000 300) (2000 200) (2000 150)
    (2000 100) (2000 50) (2000 20) (2000 0) (2000 0)))

(defvar *ttt-table* (make-table (game-size *tic-tac-toe*)))

;;; Games lost by O, by how X opened and how O replied: one TTT-LOSS for
;;; each (opening-kind . reply-kind), found by ASSOC on that KEY.
(defvar *ttt-losses* '())

(defstruct (ttt-loss (:type list))
  key games x-wins)

(defun ttt-note-opening (payoff)
  (let ((line *study-line*))
    (when (cdr line)
      (let* ((key (cons (ttt-kind (first line))
                        (ttt-reply-kind (first line) (second line))))
             (entry (assoc key *ttt-losses* :test #'equal)))
        (unless entry
          (setf entry (make-ttt-loss :key key :games 0 :x-wins 0))
          (push entry *ttt-losses*))
        (incf (ttt-loss-games entry))
        (when (> (car payoff) 0) (incf (ttt-loss-x-wins entry)))))))

(defun ttt-scorekeeper (payoff tally)
  "TALLY is (x-wins o-wins draws)."
  (let ((tally (or tally (list 0 0 0))))
    (ttt-note-opening payoff)
    (cond ((> (car payoff) 0) (incf (first tally)))
          ((< (car payoff) 0) (incf (second tally)))
          (t (incf (third tally))))
    tally))

(defvar *ttt-record* '())

(defun ttt-study ()
  (study-seed 1983)
  (setf *ttt-table* (make-table (game-size *tic-tac-toe*))
        *ttt-losses* '())
  (setf *ttt-record*
        (study *tic-tac-toe* *ttt-table* *ttt-schedule* #'ttt-scorekeeper)))

;;; ------------------------------------------- reading the table back ----

(defun ttt-after (cells)
  "The board after CELLS have been played in order from the start."
  (let ((board (ttt-start)))
    (dolist (cell cells) (setf board (ttt-play board cell)))
    board))

(defun ttt-worth-to-x (cells)
  (position-worth *tic-tac-toe* *ttt-table* (ttt-after cells) 0))

(defparameter *ttt-winning-margin* 400
  "A position is called won for X when the table rates it at least this.
The table's numbers are estimates, a few tens off either way; a won
position stands near 1000 and a held one near 0, and 400 is between.")

(defstruct (opening-report (:type list))
  kind worth holding losing lost)

(defun ttt-opening-report (opening)
  "(kind worth holding losing games-lost) for the opening at cell OPENING.
HOLDING and LOSING are lists of (reply-kind . cells) -- how many of the
eight replies carry that name."
  (let ((holding '()) (losing '()) (lost 0))
    (dotimes (reply 9)
      (unless (= reply opening)
        (let* ((kind (ttt-reply-kind opening reply))
               (won (>= (ttt-worth-to-x (list opening reply))
                        *ttt-winning-margin*))
               (entry (assoc kind (if won losing holding))))
          (if entry
              (incf (cdr entry))
              (if won
                  (push (cons kind 1) losing)
                  (push (cons kind 1) holding))))))
    (dolist (entry *ttt-losses*)
      (when (and (eq (car (ttt-loss-key entry)) (ttt-kind opening))
                 (assoc (cdr (ttt-loss-key entry)) losing))
        (incf lost (ttt-loss-x-wins entry))))
    (make-opening-report :kind (ttt-kind opening)
                         :worth (ttt-worth-to-x (list opening))
                         :holding (nreverse holding)
                         :losing (nreverse losing)
                         :lost lost)))

;;; What the machine knows about tic-tac-toe once the run is over.  Every
;;; entry is counted or read off the table; none is typed in.
;;;
;;;   GAMES       games played against itself
;;;   X-WINS      of those, won by the side that moved first
;;;   O-WINS      of those, won by the side that moved second
;;;   DRAWS       of those, won by nobody
;;;   QUIET       games at the end of the run in which nobody won
;;;   OPENINGS    one TTT-OPENING-REPORT for center, corner and edge
;;;   WINNABLE    T when some opening is rated a win for X
;;;   BEATEN      games the examiner won against the finished table,
;;;               the table playing X and then O, out of EXAMINED
(defvar *ttt-lesson* '())

(defun ttt-quiet-games (record)
  (let ((quiet 0) (open t))
    (dolist (stage (reverse record))
      (when open
        (if (and (= (third stage) 0) (= (fourth stage) 0))
            (incf quiet (first stage))
            (setf open nil))))
    quiet))

(defun ttt-learn-lesson ()
  (let ((games 0) (x 0) (o 0) (d 0)
        (openings (mapcar #'ttt-opening-report '(4 0 1)))
        (as-x (examine *tic-tac-toe* *ttt-table* 0))
        (as-o (examine *tic-tac-toe* *ttt-table* 1)))
    (dolist (stage *ttt-record*)
      (incf games (first stage))
      (incf x (third stage))
      (incf o (fourth stage))
      (incf d (fifth stage)))
    (setf *ttt-lesson*
          (list (cons 'games games)
                (cons 'x-wins x)
                (cons 'o-wins o)
                (cons 'draws d)
                (cons 'quiet (ttt-quiet-games *ttt-record*))
                (cons 'openings openings)
                (cons 'winnable
                      (some #'(lambda (report)
                                (>= (opening-report-worth report)
                                    *ttt-winning-margin*))
                            openings))
                (cons 'examined (+ (car as-x) (car as-o)))
                (cons 'beaten (+ (cdr as-x) (cdr as-o)))))))

(defun ttt-known (item)
  (cdr (assoc item *ttt-lesson*)))

;;; The run is made when the image is assembled.
(ttt-study)
(ttt-learn-lesson)
