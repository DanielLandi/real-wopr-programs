;;;; games.lisp -- what the machine knows about each game, as a frame.
;;;;
;;;; One frame for every title on the catalog, and one for tic-tac-toe.  A
;;;; frame is a few slots that say what kind of thing the game is: a war, a
;;;; board, cards or a maze; whether each side sees all there is to see;
;;;; whether dice or a deal decide any of it; what is lost when it is lost;
;;;; how large the board is.  A frame that the study section has a table
;;;; for names the table, and everything else said about that game -- is it
;;;; finished, what is the start worth, which openings win -- is read off
;;;; the table here, never typed in.
;;;;
;;;; The machine knows every title; it proposes only the games whose
;;;; programs are installed beside it (*GAMES-ON-HAND*, corpus.lisp).  A
;;;; title with no program behind it is still a thing it can talk about.
;;;;
;;;; There are no words here.  What the frames are made to say is in
;;;; voice.lisp, and when they are said is mind.lisp's affair.
;;;;
;;;; Heritage, labeled as the rest of the processor labels it:
;;;;
;;;;   frames, slots and an ISA link     -- Minsky's frames (1975, period),
;;;;       written down as data in the manner of FRL (1977, period)
;;;;   comparing two frames slot by slot -- the compare-and-contrast schema
;;;;       of McKeown's TEXT (1982, period)
;;;;
;;;; A frame is (ID . PLIST), ID a catalog id as *GAME-TITLES* gives it.
;;;;
;;;;   :ISA          WAR, BOARD, CARDS or MAZE
;;;;   :INFORMATION  COMPLETE, or HIDDEN when a side cannot see it all
;;;;   :CHANCE       T when dice or a deal decide some of it
;;;;   :STAKES       what is lost with it, CITIES or LIVES; NIL for a game
;;;;   :SIZE         squares on the board, for a board game
;;;;   :TABLE        TTT or WAR, the study section's finished table for it
;;;;   :NAME         what the machine calls it, when that is not the
;;;;                 catalog's first title

(in-package :joshua)

(defparameter *game-frames*
  '(("gtw" :isa war :information hidden :chance nil :stakes cities
     :table war :name "THE WAR")
    ("tictactoe" :isa board :information complete :chance nil :stakes nil
     :size 9 :table ttt)
    ("checkers" :isa board :information complete :chance nil :stakes nil
     :size 32)
    ("chess" :isa board :information complete :chance nil :stakes nil
     :size 64)
    ("poker" :isa cards :information hidden :chance t :stakes nil)
    ("blackjack" :isa cards :information hidden :chance t :stakes nil)
    ("hearts" :isa cards :information hidden :chance t :stakes nil)
    ("gin-rummy" :isa cards :information hidden :chance t :stakes nil)
    ("bridge" :isa cards :information hidden :chance t :stakes nil)
    ("falkens-maze" :isa maze :information complete :chance nil :stakes nil)
    ("fighter-combat" :isa war :information hidden :chance nil :stakes lives)
    ("guerrilla" :isa war :information hidden :chance nil :stakes lives)
    ("desert-warfare" :isa war :information hidden :chance nil :stakes lives)
    ("air-to-ground" :isa war :information hidden :chance nil :stakes lives)
    ("theater-tactical" :isa war :information hidden :chance nil
     :stakes lives)
    ("theater-biotoxic" :isa war :information hidden :chance nil
     :stakes lives)
    ("real-war" :isa war :information hidden :chance nil :stakes cities
     :table war :name "A REAL WAR")))

;;; ------------------------------------------------------ the slots ----

(defun game-frame (id)
  "The slots of ID's frame, or NIL for a game it has no frame for."
  (cdr (assoc id *game-frames* :test #'string=)))

(defun frame-get (id key)
  (getf (game-frame id) key))

(defun frame-name (id)
  "What the machine calls ID: the frame's name, else the catalog's first
title, else the id itself."
  (or (frame-get id :name)
      (car (rassoc id *game-titles* :test #'string=))
      (string-upcase id)))

(defun installed-p (id)
  "Is there a program for ID in the war room?"
  (and (rassoc id *games-on-hand* :test #'string=) t))

(defun solved-p (id)
  "Has the study section a finished table for ID?"
  (and (frame-get id :table) t))

;;; ------------------------------------------- read off the tables ----

(defun games-studied (id)
  "How many games of ID the study section played against itself."
  (case (frame-get id :table)
    (ttt (ttt-known 'games))
    (war (war-known 'games))
    (t 0)))

(defun study-of (id)
  "(game . table) for ID's finished table, or NIL."
  (case (frame-get id :table)
    (ttt (cons *tic-tac-toe* *ttt-table*))
    (war (cons *exchange* *war-table*))
    (t nil)))

(defun start-position (id)
  "Where ID's table begins: the empty board, or the first scenario, the
standoff in which nobody has fired."
  (case (frame-get id :table)
    (ttt (ttt-start))
    (war (war-scenario-start (first *war-scenarios*)))
    (t nil)))

(defun start-value (id)
  "What the side that moves first can expect from the start, by the
table, or NIL without one."
  (let ((study (study-of id)))
    (and study
         (position-worth (car study) (cdr study) (start-position id) 0))))

(defun winning-openings (id)
  "The reports of the table's ways to begin ID that leave a winner: the
openings rated a win for X, or the scenarios a side finishes ahead in."
  (case (frame-get id :table)
    (ttt (remove-if-not #'(lambda (report)
                            (>= (opening-report-worth report)
                                *ttt-winning-margin*))
                        (ttt-known 'openings)))
    (war (remove-if-not #'scenario-report-winner (war-known 'scenarios)))
    (t nil)))

(defun no-winner-frame-p (id)
  "Does ID's finished table say nobody wins it: the start is worth
nothing to either side, and no way to begin it leaves a winner?"
  (and (solved-p id)
       (eql (start-value id) 0)
       (null (winning-openings id))))

;;; --------------------------------------------- one game against another ----
;;; What sets two games apart is read off their frames, one slot at a time,
;;; in the order below: what kind of thing each is, whether anything in it
;;; is hidden, whether luck has a part, what is lost with it, how large the
;;; board is, and whether the study section has finished it.  The machine
;;; says only what the frames hold.  Its model of a real war is its model
;;; of the game (the frame "real-war"), so between those two it finds
;;; nothing to say.

(defparameter *compare-slots* '(isa information chance stakes size solved)
  "The slots COMPARE-FRAMES reads, in the order the differences are said.")

(defun slot-value-of (id slot)
  "What ID's frame says in SLOT: SOLVED is read off the tables, the rest
off the frame.  A game with no frame says NIL in every slot."
  (if (eq slot 'solved)
      (solved-p id)
      (frame-get id (intern (symbol-name slot) :keyword))))

(defun compare-frames (a b)
  "The slots of *COMPARE-SLOTS* on which the games A and B differ, in that
order.  SIZE counts only when both have a board to measure."
  (remove-if-not
   #'(lambda (slot)
       (let ((in-a (slot-value-of a slot))
             (in-b (slot-value-of b slot)))
         (if (eq slot 'size)
             (and in-a in-b (/= in-a in-b))
             (not (eql in-a in-b)))))
   *compare-slots*))

;;; ------------------------------------------------------- what if ----
;;; A question that supposes something -- WHAT IF X TAKES THE CENTER --
;;; is a position the machine can set on the table's board and play on,
;;; both sides, by the finished table (SETTLED-LINE, learn.lisp).  It says
;;; how that ends; it never guesses at a game it has no table for.

(defun win-worth (id)
  "What a win is worth on ID's table, read off the game's own payoff: in
tic-tac-toe what X is paid for a row, in the war what a side is paid that
finishes with all its cities and none of the other's.  NIL with no table."
  (case (frame-get id :table)
    (ttt (car (ttt-ended (ttt-after '(0 3 1 4 2)))))
    (war (war-payoff +war-cities+ 0))
    (t nil)))

;;; (name id start).  For the war START is the cities each side has, whose
;;; move it is and the holds so far, a WAR-POSITION: more arms on either
;;; side leave each still able to destroy all of the other's cities, the
;;; standoff.  For tic-tac-toe START is the cells played, X first.
(defparameter *what-ifs*
  '((more-arms "gtw" (4 4 0 0))
    (center "tictactoe" (4))
    (corner "tictactoe" (0))
    (edge "tictactoe" (1))))

(defun what-if-start (name)
  "(id . position) for the supposition NAME, or NIL for one it does not
know."
  (let ((entry (assoc name *what-ifs*)))
    (and entry
         (cons (second entry)
               (if (eq (frame-get (second entry) :table) 'ttt)
                   (ttt-after (third entry))
                   (copy-list (third entry)))))))

(defun what-if (id position)
  "POSITION played on by ID's finished table, both sides: (final-position
payoff . moves), or NIL for a game with no table."
  (let ((study (study-of id)))
    (and study (settled-line (car study) (cdr study) position))))
