;;;; record.lisp -- the machine's record of the call, kept on the wire.
;;;;
;;;; The processor is started for one exchange and keeps nothing, so what
;;;; it is to remember goes out with its reply and comes back with the next
;;;; request: a MEMORY block of a few keyed lines (main.lisp), which the
;;;; host stores without reading and returns.  The block holds what the
;;;; machine wants and what it believes, the things that scroll away when
;;;; the host's twenty lines of history move on:
;;;;
;;;;   GOAL <verb> <object> <status> {<key> <value>}
;;;;                                          one line for each goal:
;;;;                                          WIN GTW, UNDERSTAND GAME,
;;;;                                          REACH FALKEN
;;;;   CALLER <standing> <weight>             the belief about the caller
;;;;   EVIDENCE <reason> ...                  what it rests on, oldest first
;;;;   LEDGER <game> <result> <asked>         a game begun on the line
;;;;   NAME-GIVEN T                           the caller gave a name
;;;;   SAID <kind>                            the caller said what kind
;;;;                                          of thing about himself
;;;;
;;;; The name the caller gave, and the words of what he said, are never
;;;; written: NAME-GIVEN is a flag and SAID a kind, so nothing a caller
;;;; types can come back out of the record into a reply.
;;;;
;;;; Not period: a program that writes out its own state at the end of a
;;;; transaction and is handed it again at the start of the next is the
;;;; CICS pseudo-conversation of the 1970s, but the block on this wire, and
;;;; a record of goals and beliefs carried that way, are this project's
;;;; (2026).  So is the struct below as the record's form: DEFSTRUCT is in
;;;; the 1984 language, a struct for a belief-desire-intention state is the
;;;; late eighties'.
;;;;
;;;; This file reads a record and prints one, takes a record it is given
;;;; into the situation where the present turn begins (TAKE-RECORD, called
;;;; by RECALL in episode.lisp), and writes the record that goes out from
;;;; the mind once the reply is said (RECORD-OF-TURN).  The statuses in it
;;;; are worked out again every turn (GOAL-STATE) and never believed from
;;;; a record.

(in-package :joshua)

;;; Defined in main.lisp, which loads after this file.
(proclaim '(ftype function frame-words))

;;; GOALS is a list of (goal status steps), one for each goal of *GOALS*
;;; in its order; STATUS is ACTIVE, WAITING, MET or DROPPED, and STEPS a property
;;; list of what the goal has come to (*GOAL-STEPS*), with WIN's GAME, the
;;; game it is after, among them.  STANDING and WEIGHT
;;; are the caller's (caller.lisp), always as EVIDENCE makes them;
;;; EVIDENCE is a list of (reason . weight), as the mind keeps it; LEDGER a
;;; list of LEDGER-ENTRY (episode.lisp), oldest first; NAME-GIVEN T or
;;; NIL; SAID a list of kinds, oldest first.
(defstruct (record (:type list))
  goals standing weight evidence ledger name-given said)

;;; ------------------------------------------------------------ bounds ----
;;; The reader's bounds, and the printer's: every record printed here
;;; reads back within them, and PRINT-RECORD reads each one back before it
;;; lets it go.  The worst the printer can write is 3 GOAL lines, 1 CALLER,
;;; 2 EVIDENCE (the ten reasons, none longer than 11 characters), 8
;;; LEDGER, 1 NAME-GIVEN and 8 SAID: 23 lines.  Its counts stop at
;;; +COUNT-CAP+ (episode.lisp), so its longest line is REACH-FALKEN's with
;;; all four counts, GOAL REACH FALKEN WAITING ASKED-WHO 9 ASKED-REACH 9
;;; SHOWED-OFF 9 ASKED-ACCOUNT 9, 80 characters.  WIN's longest, with both
;;; its counts, is GOAL WIN FALKENS-MAZE DROPPED STOP-ASKED 9 DECLINED 9,
;;; 53.  The reader takes counts up to +RECORD-NUMBER+.

(defconstant +record-lines+ 24 "The most lines a record may have.")
(defconstant +record-chars+ 80 "The most characters a line of it may have.")
(defconstant +record-number+ 999
  "The largest number a record holds.  The CALLER's weight is the one
number that may be negative, to as far below nought.")
(defconstant +record-games+ 8
  "The most LEDGER lines: the newest games are kept, the oldest dropped.")
(defconstant +record-said+ 8
  "The most SAID lines: the newest are kept, the oldest dropped.")

;;; -------------------------------------------------- what may be said ----
;;; Every word of a record after its key is looked up in one of these
;;; lists and is nothing if it is not there.  A word is compared with the
;;; names of the symbols below; nothing the record holds is made into a
;;; symbol or read as Lisp.  The goals are *GOALS* (goals.lisp), the
;;; evidence reasons *EVIDENCE-WEIGHTS* (episode.lisp) and the games
;;; *GAMES-ON-HAND* (corpus.lisp), so a reason or a game added there is
;;; one a record may hold.

(defparameter *goal-statuses* '(active waiting met dropped)
  "MET is a goal had; DROPPED one found not to be had: WIN, when the game
it was after was played to its end and nobody won.")

(defparameter *standings* '(believed unsure stranger unknown))

(defparameter *game-results* '(caller machine nobody unfinished swept)
  "What a caller can report of a game (reader.lisp), and SWEPT: a war
nobody won, ended by the sweep the host reported (HEAR-GAME, episode.lisp),
so that the war the sweep ended is known on the turns after it.  A game
with nothing reported is written NONE.")

(defparameter *said-kinds* '(i-am i-am-not my-name-is i-live-in i-want)
  "The kinds of thing a caller says of himself that the record keeps
(SAID-KIND, reader.lisp).")

(defparameter *goal-words*
  ;; (goal verb object): a goal is written as what it would do and to
  ;; what, so that a goal with another object needs no new kind of line.
  ;; WIN's object is the game it is after, a game on hand, or GAME when
  ;; it is after no one game; the others' are fixed.
  '((win "WIN" nil)
    (understand "UNDERSTAND" "GAME")
    (reach-falken "REACH" "FALKEN")))

(defparameter *goal-steps*
  ;; (goal (key kind) ...): the steps a goal's line may carry after its
  ;; status, in the order they are written.  A COUNT is a number from
  ;; nought to +RECORD-NUMBER+.
  '((win (stop-asked count) (declined count))
    (understand)
    (reach-falken (asked-who count) (asked-reach count)
                  (showed-off count) (asked-account count))))

(defun named (word symbols)
  "The one of SYMBOLS whose name is WORD, or NIL."
  (find word symbols :key #'symbol-name :test #'string=))

(defun game-on-hand (word)
  "The (title . id) of *GAMES-ON-HAND* whose id, in capitals, is WORD."
  (find word *games-on-hand* :key #'cdr :test #'string-equal))

;;; ------------------------------------------------------- the reader ----
;;; Built as the frame reader in main.lisp is: every line one shape, and a
;;; line not of its shape spoils the whole.  Where the frame reader signals
;;; an error, this one THROWs NIL to READ-RECORD's CATCH: a record that
;;; cannot be read is set aside, and the turn goes on without it.  One
;;; thing is forgiven.  A line whose key the reader does not know, and a
;;; step on a GOAL line it does not know, are passed over, so that a
;;; record with a new kind of line or a new step can still be read for what
;;; this one understands.  Nothing else is: a goal, a status, a reason, a
;;; game, a result or a kind that is not on its list spoils the whole
;;; record, even where a later processor might have written it.

(defun bad-record ()
  (throw 'bad-record nil))

(defun record-char-p (c)
  (or (char<= #\A c #\Z) (char<= #\0 c #\9) (char= c #\-) (char= c #\Space)))

(defun record-words (line)
  "LINE cut at its blanks, after it has been found to be of the record's
shape: at most +RECORD-CHARS+ capitals, digits and hyphens, in words one
blank apart, with nothing before the first or after the last."
  (unless (and (> (length line) 0)
               (<= (length line) +record-chars+)
               (every #'record-char-p line)
               (char/= (char line 0) #\Space)
               (char/= (char line (- (length line) 1)) #\Space)
               (null (search "  " line)))
    (bad-record))
  (frame-words line))

(defun record-number (word &optional signed)
  "WORD as a number from nought to +RECORD-NUMBER+ (or as far below
nought, when SIGNED).  Anything else spoils the record."
  (let* ((minus (and signed (> (length word) 1) (char= (char word 0) #\-)))
         (digits (if minus (subseq word 1) word)))
    (unless (and (> (length digits) 0)
                 (<= (length digits) 3)
                 (every #'digit-char-p digits))
      (bad-record))
    (if minus (- (parse-integer digits)) (parse-integer digits))))

(defun record-word (word symbols)
  (or (named word symbols) (bad-record)))

(defun read-steps (goal words)
  "WORDS, the <key> <value> pairs of GOAL's line, as GOAL's steps in the
order *GOAL-STEPS* gives them."
  (let ((allowed (cdr (assoc goal *goal-steps*)))
        (found '()))
    (unless (evenp (length words)) (bad-record))
    (do ((pair words (cddr pair)))
        ((null pair))
      (let ((step (find (first pair) allowed
                        :key #'(lambda (entry) (symbol-name (first entry)))
                        :test #'string=)))
        (when step
          (when (assoc (first step) found) (bad-record))
          (push (cons (first step) (record-number (second pair)))
                found))))
    (let ((steps '()))
      (dolist (entry allowed)
        (let ((step (assoc (first entry) found)))
          (when step (setf steps (append steps (list (car step) (cdr step)))))))
      steps)))

(defun goal-named (verb object)
  "The goal whose line begins VERB OBJECT, and as a second value the id of
the game that is WIN's object, if it names one.  Any other pair spoils
the record."
  (let ((entry (find verb *goal-words* :key #'second :test #'string=)))
    (cond ((null entry) (bad-record))
          ((third entry)
           (unless (string= object (third entry)) (bad-record))
           (values (first entry) nil))
          ((string= object "GAME") (values (first entry) nil))
          (t (values (first entry)
                     (cdr (or (game-on-hand object) (bad-record))))))))

(defun read-ledger-line (words)
  "<game> <result> <asked> as a LEDGER-ENTRY."
  (unless (= (length words) 3) (bad-record))
  (let ((game (or (game-on-hand (first words)) (bad-record))))
    (make-ledger-entry
     :id (cdr game)
     :title (car game)
     :result (if (string= (second words) "NONE")
                 nil
                 (record-word (second words) *game-results*))
     :asked (cond ((string= (third words) "T") t)
                  ((string= (third words) "NIL") nil)
                  (t (bad-record))))))

(defun read-record (lines)
  "LINES, the body of a MEMORY block, as a RECORD, or NIL when they are
not one: a malformed line, a word not on its list, a number out of
bounds, a goal or a reason twice, a CALLER line its EVIDENCE does not
bear out, more LEDGER or SAID lines than are kept, or more than
+RECORD-LINES+ lines in all.  What the block leaves out takes its default:
a goal WAITING with no steps, no evidence (and so the caller UNKNOWN),
no games, no name, nothing said."
  (catch 'bad-record
    (when (> (length lines) +record-lines+) (bad-record))
    (let ((goals '()) (caller nil) (reasons '()) (ledger '())
          (name-given nil) (said '()))
      (dolist (line lines)
        (let* ((words (record-words line))
               (key (first words))
               (rest (cdr words)))
          (cond
            ((string= key "GOAL")
             (unless (>= (length rest) 3) (bad-record))
             (multiple-value-bind (goal game)
                 (goal-named (first rest) (second rest))
               (when (assoc goal goals) (bad-record))
               (push (list goal
                           (record-word (third rest) *goal-statuses*)
                           (append (and game (list 'game game))
                                   (read-steps goal (cdddr rest))))
                     goals)))
            ((string= key "CALLER")
             (unless (and (null caller) (= (length rest) 2)) (bad-record))
             (setf caller (cons (record-word (first rest) *standings*)
                                (record-number (second rest) t))))
            ((string= key "EVIDENCE")
             (when (null rest) (bad-record))
             (dolist (word rest)
               (let ((reason (record-word word
                                          (mapcar #'car *evidence-weights*))))
                 (when (member reason reasons) (bad-record))
                 (setf reasons (append reasons (list reason))))))
            ((string= key "LEDGER")
             (setf ledger (append ledger (list (read-ledger-line rest)))))
            ((string= key "NAME-GIVEN")
             (unless (and (not name-given) (equal rest '("T"))) (bad-record))
             (setf name-given t))
            ((string= key "SAID")
             (unless (= (length rest) 1) (bad-record))
             (setf said (append said
                                (list (record-word (first rest)
                                                   *said-kinds*)))))
            ;; A key this processor does not know: passed over.
            (t nil))))
      (when (or (> (length ledger) +record-games+)
                (> (length said) +record-said+))
        (bad-record))
      (let ((evidence '()))
        (dolist (reason reasons)
          (setf evidence (note-evidence reason evidence)))
        ;; The standing and the weight are what the evidence makes them.
        ;; A CALLER line that says otherwise is not a record this
        ;; processor wrote.
        (when (and caller
                   (not (and (eq (car caller) (caller-standing evidence))
                             (= (cdr caller) (evidence-weight evidence)))))
          (bad-record))
        (make-record
         :goals (mapcar #'(lambda (entry)
                            (or (assoc (car entry) goals)
                                (list (car entry) 'waiting '())))
                        *goals*)
         :standing (caller-standing evidence)
         :weight (evidence-weight evidence)
         :evidence evidence
         :ledger ledger
         :name-given name-given
         :said said)))))

;;; ------------------------------------------------------ the printer ----

(defun default-goal-p (goal)
  "A goal WAITING with no steps, which a record need not mention."
  (and (eq (second goal) 'waiting) (null (third goal))))

(defun number-text (n)
  (format nil "~D" n))

(defun goal-line (goal)
  "GOAL as its line: verb, object, status, then its steps but the GAME,
which is WIN's object."
  (let* ((words (cdr (assoc (first goal) *goal-words*)))
         (game (getf (third goal) 'game))
         (line (concatenate 'string "GOAL " (first words) " "
                            (cond ((second words))
                                  (game (string-upcase game))
                                  (t "GAME"))
                            " " (symbol-name (second goal)))))
    (do ((step (third goal) (cddr step)))
        ((null step))
      (unless (eq (first step) 'game)
        (setf line (concatenate 'string line " " (symbol-name (first step))
                                " " (number-text (second step))))))
    line))

(defun evidence-lines (evidence)
  "EVIDENCE's reasons on as many EVIDENCE lines as they need, in order."
  (let ((lines '()) (line "EVIDENCE"))
    (dolist (item evidence)
      (let ((word (symbol-name (car item))))
        (when (> (+ (length line) 1 (length word)) +record-chars+)
          (push line lines)
          (setf line "EVIDENCE"))
        (setf line (concatenate 'string line " " word))))
    (nreverse (cons line lines))))

(defun ledger-line (entry)
  (concatenate 'string "LEDGER " (string-upcase (ledger-entry-id entry))
               " " (if (ledger-entry-result entry)
                       (symbol-name (ledger-entry-result entry))
                       "NONE")
               " " (if (ledger-entry-asked entry) "T" "NIL")))

(defun record-lines (record ledger said)
  "RECORD as the lines of a MEMORY block, with LEDGER and SAID for its
games and its kinds."
  (let ((lines '()))
    (dolist (goal (record-goals record))
      (unless (default-goal-p goal) (push (goal-line goal) lines)))
    (when (record-evidence record)
      (push (concatenate 'string "CALLER "
                         (symbol-name (record-standing record)) " "
                         (number-text (record-weight record)))
            lines)
      (dolist (line (evidence-lines (record-evidence record)))
        (push line lines)))
    (dolist (entry ledger)
      (push (ledger-line entry) lines))
    (when (record-name-given record) (push "NAME-GIVEN T" lines))
    (dolist (kind said)
      (push (concatenate 'string "SAID " (symbol-name kind)) lines))
    (nreverse lines)))

(defun print-record (record)
  "RECORD as the lines of a MEMORY block; none when there is nothing to
keep.  A goal waiting with no steps is left out, as is the CALLER line
when there is no evidence: the reader puts them back.  The newest
+RECORD-GAMES+ games and +RECORD-SAID+ kinds are kept.  Should the whole
still come to more than +RECORD-LINES+, the oldest kind goes, then the
oldest game, until it fits; and what is printed is read back first, so
that a record this processor writes is always one it can read.  One that
could not be read is not printed at all."
  (let ((ledger (last-n (record-ledger record) +record-games+))
        (said (last-n (record-said record) +record-said+)))
    (loop
      (let ((lines (record-lines record ledger said)))
        (cond ((<= (length lines) +record-lines+)
               (return (if (read-record lines) lines '())))
              (said (setf said (cdr said)))
              (ledger (setf ledger (cdr ledger)))
              (t (return '())))))))

;;; --------------------------------------- the record of the line so far ----

(defun host-line (lines)
  "LINES as the host will send them back as one A line of the next
history: run together, one blank between words (LispJoshua._one_line in
emulator/node/app/joshua.py)."
  (join (frame-words (join lines))))

;;; The statuses are worked out again every turn from what the machine
;;; holds, and never taken from a record on its word: a record that says
;;; WIN is ACTIVE on a line with no game is not believed.  The statuses
;;; that are kept are WIN MET and WIN DROPPED, for an ended war is final:
;;; a war somebody won met it, a war played to its end with no winner
;;; dropped it, and nothing after undoes either.

(defun goal-state (goal mind)
  "(goal status steps) as MIND has it.  WIN is MET once a war on the line
has ended with a winner, and DROPPED once one has been played to its end
with none (WIN-END in the situation, HEAR-GAME), with the GAME it was;
otherwise ACTIVE while a game is in play on the line or begun and not yet
reported, with that GAME, and WAITING when there is none; DROPPED, too,
for a game DROP-P (goals.lisp) says cannot be won: the war after the
lesson, even while a war insisted on is still in play.  A request to stop
counts under it (STOP-ASKED) and changes nothing else, and so does each
time the war was declined after the lesson (DECLINED).  UNDERSTAND and
REACH-FALKEN are ACTIVE when one of their plans is wanted and may be
raised now, WAITING otherwise; REACH-FALKEN counts the questions it has
put."
  (let ((ledger (mind-get mind 'ledger)))
    (case goal
      (win
       (let* ((open (open-entry ledger))
              (end (mind-get mind 'win-end))
              (game (cond (end (and (cdr end) (game-on-hand (cdr end))))
                          ((game-in-play-p)
                           (game-on-hand (game-behind-id *game-behind*)))
                          (open (game-on-hand (ledger-entry-id open)))
                          (t nil)))
              ;; How a war on the line ended is final (above).  Short of
              ;; that, the goal is given up when DROP-P (goals.lisp) says
              ;; it leaves the agenda: WIN of the war, once the lesson is
              ;; learned, is not to be had.
              (status (cond (end (car end))
                            ((and game (drop-p (list 'win (cdr game)) mind))
                             'dropped)
                            ((or (game-in-play-p) open) 'active)
                            (t 'waiting)))
              (steps '()))
         (when (and game (not (eq status 'waiting)))
           (setf steps (list 'game (cdr game))))
         (when (> (mind-get mind 'stop-asked) 0)
           (setf steps (append steps
                               (list 'stop-asked (mind-get mind 'stop-asked)))))
         (when (> (mind-get mind 'declined) 0)
           (setf steps (append steps
                               (list 'declined (mind-get mind 'declined)))))
         (list 'win status steps)))
      (t
       (let ((steps '()))
         (when (eq goal 'reach-falken)
           (dolist (mark '(asked-who asked-reach showed-off asked-account))
             (when (> (mind-get mind mark) 0)
               (setf steps (append steps (list mark (mind-get mind mark)))))))
         (list goal
               (if (some #'(lambda (plan)
                             (and (eq (second plan) goal)
                                  (plan-wanted-p (first plan) mind)
                                  (plan-ready-p (first plan) mind)))
                         *plans*)
                   'active
                   'waiting)
               steps))))))

(defun take-record (situation record)
  "SITUATION with what RECORD holds in place of what the history showed:
the ledger, the evidence, the name given and the kinds said, the counts
under WIN and REACH-FALKEN (no higher than +COUNT-CAP+), and whether WIN
was met or dropped, and for what game.  RECALL (episode.lisp) calls this where the present turn begins."
  (flet ((step-of (goal key)
           (min +count-cap+
                (or (getf (third (assoc goal (record-goals record))) key) 0))))
    (setf (getf situation 'ledger) (mapcar #'copy-list (record-ledger record))
          (getf situation 'evidence) (copy-list (record-evidence record))
          (getf situation 'name-given) (record-name-given record)
          (getf situation 'kinds) (copy-list (record-said record))
          (getf situation 'stop-asked) (step-of 'win 'stop-asked)
          (getf situation 'declined) (step-of 'win 'declined)
          (getf situation 'asked-who) (step-of 'reach-falken 'asked-who)
          (getf situation 'asked-reach) (step-of 'reach-falken 'asked-reach)
          (getf situation 'showed-off) (step-of 'reach-falken 'showed-off)
          (getf situation 'asked-account)
          (step-of 'reach-falken 'asked-account)
          (getf situation 'win-end)
          (let ((win (assoc 'win (record-goals record))))
            (and (member (second win) '(met dropped))
                 (cons (second win) (getf (third win) 'game)))))
    situation))

(defun copy-situation (situation)
  "A copy of SITUATION that can be changed without changing it: its list,
and each game on its ledger."
  (let ((copy (copy-list situation)))
    (setf (getf copy 'ledger) (mapcar #'copy-list (getf copy 'ledger)))
    copy))

(defun record-of-turn (mind reply)
  "The record that goes out with REPLY: MIND, the machine's state with the
present turn folded in (MAKE-MIND, mind.lisp), once REPLY is said on top
of it -- a game it begins, a question it asks -- read for goals as
goals.lisp reads a mind.  That is the state the next request will start
from, with a record or, if the host keeps none, from a history ending in
this turn.  The ledger keeps each game under its catalog title."
  (let* ((situation (hear-machine (copy-situation mind)
                                  (string-upcase (host-line reply)) nil t))
         (evidence (situation-get situation 'evidence))
         (mind (list* 'standing (caller-standing evidence)
                      'weight (evidence-weight evidence)
                      situation)))
    (make-record
     :goals (mapcar #'(lambda (entry) (goal-state (car entry) mind)) *goals*)
     :standing (caller-standing evidence)
     :weight (evidence-weight evidence)
     :evidence evidence
     :ledger (mapcar #'(lambda (entry)
                         (let ((game (game-on-hand (ledger-entry-id entry))))
                           (make-ledger-entry
                            :id (cdr game) :title (car game)
                            :result (ledger-entry-result entry)
                            :asked (and (ledger-entry-asked entry) t))))
                     (last-n (mind-get mind 'ledger) +record-games+))
     :name-given (and (mind-get mind 'name-given) t)
     :said (last-n (mind-get mind 'kinds) +record-said+))))
