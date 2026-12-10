;;;; record.lisp -- the machine's record of the call, kept on the wire.
;;;;
;;;; The processor is started for one exchange and keeps nothing, so what
;;;; it is to remember goes out with its reply and comes back with the next
;;;; request: a MEMORY block of a few keyed lines (main.lisp), which the
;;;; host stores without reading and returns.  The block holds what the
;;;; machine wants and what it believes, the things that scroll away when
;;;; the host's twenty lines of history move on:
;;;;
;;;;   GOAL <goal> <status> {<key> <value>}   one line for each goal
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
;;;; This file writes the record from the line so far, reads one back, and
;;;; prints one.  What the mind does with a record it is given is the next
;;;; piece of work (see RECORD-TO-PRINT in main.lisp).

(in-package :joshua)

;;; Defined in main.lisp, which loads after this file.
(proclaim '(ftype function frame-words))

;;; GOALS is a list of (goal status steps), one for each goal of *GOALS*
;;; in its order; STATUS is ACTIVE, WAITING or MET, and STEPS a property
;;; list of what the goal has come to (*GOAL-STEPS*).  STANDING and WEIGHT
;;; are the caller's (caller.lisp), always as EVIDENCE makes them;
;;; EVIDENCE is a list of (reason . weight), as the mind keeps it; LEDGER a
;;; list of LEDGER-ENTRY (episode.lisp), oldest first; NAME-GIVEN T or
;;; NIL; SAID a list of kinds, oldest first.
(defstruct (record (:type list))
  goals standing weight evidence ledger name-given said)

;;; ------------------------------------------------------------ bounds ----
;;; The reader's bounds, and the printer's: every record printed here
;;; reads back within them.  The worst the printer can write is 3 GOAL
;;; lines, 1 CALLER, 2 EVIDENCE (the reasons are a fixed set of fewer than
;;; ten, none longer than 11 characters), 8 LEDGER, 1 NAME-GIVEN and 8 SAID:
;;; 23 lines.  Its longest line is a GOAL REACH-FALKEN with all three of
;;; its steps at +RECORD-NUMBER+, 70 characters.

(defconstant +record-lines+ 24 "The most lines a record may have.")
(defconstant +record-chars+ 72 "The most characters a line of it may have.")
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

(defparameter *goal-statuses* '(active waiting met))

(defparameter *standings* '(believed unsure stranger unknown))

(defparameter *game-results* '(caller machine nobody unfinished)
  "What a caller can report of a game (reader.lisp).  A game with nothing
reported is written NONE.")

(defparameter *said-kinds* '(i-am my-name-is i-live-in i-want)
  "The kinds of thing a caller says of himself that the record keeps.")

(defparameter *goal-steps*
  ;; (goal (key kind) ...): the steps a goal's line may carry, in the
  ;; order they are written.  A COUNT is a number from nought to
  ;; +RECORD-NUMBER+; a GAME is a game on hand.
  '((win (game game) (stop-asked count))
    (understand)
    (reach-falken (asked-who count) (asked-reach count)
                  (showed-off count))))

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
;;; record written by a later processor, with more in it, can still be
;;; read for what this one understands.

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
          (push (cons (first step)
                      (if (eq (second step) 'game)
                          (cdr (or (game-on-hand (second pair)) (bad-record)))
                          (record-number (second pair))))
                found))))
    (let ((steps '()))
      (dolist (entry allowed)
        (let ((step (assoc (first entry) found)))
          (when step (setf steps (append steps (list (car step) (cdr step)))))))
      steps)))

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
             (unless (>= (length rest) 2) (bad-record))
             (let ((goal (record-word (first rest) (mapcar #'car *goals*))))
               (when (assoc goal goals) (bad-record))
               (push (list goal
                           (record-word (second rest) *goal-statuses*)
                           (read-steps goal (cddr rest)))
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
  (let ((line (concatenate 'string "GOAL " (symbol-name (first goal))
                           " " (symbol-name (second goal)))))
    (do ((step (third goal) (cddr step)))
        ((null step))
      (setf line (concatenate 'string line " " (symbol-name (first step)) " "
                              (if (stringp (second step))
                                  (string-upcase (second step))
                                  (number-text (second step))))))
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

(defun print-record (record)
  "RECORD as the lines of a MEMORY block; none when there is nothing to
keep.  A goal waiting with no steps is left out, as is the CALLER line
when there is no evidence: the reader puts them back."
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
    (dolist (entry (last-n (record-ledger record) +record-games+))
      (push (ledger-line entry) lines))
    (when (record-name-given record) (push "NAME-GIVEN T" lines))
    (dolist (kind (last-n (record-said record) +record-said+))
      (push (concatenate 'string "SAID " (symbol-name kind)) lines))
    (nreverse lines)))

;;; --------------------------------------- the record of the line so far ----

(defun host-line (lines)
  "LINES as the host will send them back as one A line of the next
history: run together, one blank between words (LispJoshua._one_line in
emulator/node/app/joshua.py)."
  (join (frame-words (join lines))))

(defun goal-state (goal mind)
  "(goal status steps) as MIND has it.  A goal is ACTIVE when there is
something under it to do: for WIN, a game in play on the line; for the
others, a plan of theirs the machine wants and may raise now.  Otherwise
it is WAITING -- on the caller, or on a game.  Nothing here makes a goal
MET."
  (let ((ledger (mind-get mind 'ledger))
        (said (mind-get mind 'said)))
    (case goal
      (win
       (let ((game (cond ((game-in-play-p)
                          (game-on-hand (game-behind-id *game-behind*)))
                         ((open-entry ledger)
                          (game-on-hand (ledger-entry-id
                                         (open-entry ledger))))
                         (t nil))))
         (list 'win
               (if (or (game-in-play-p) (open-entry ledger)) 'active 'waiting)
               (and game (list 'game (cdr game))))))
      (t
       (let ((steps '()))
         (when (eq goal 'reach-falken)
           (when (marked-p 'asked-who said)
             (setf steps (append steps (list 'asked-who 1))))
           (when (marked-p 'asked-reach said)
             (setf steps (append steps (list 'asked-reach 1))))
           (when (marked-p 'showed-off said)
             (setf steps (append steps (list 'showed-off 1)))))
         (list goal
               (if (some #'(lambda (plan)
                             (and (eq (second plan) goal)
                                  (plan-wanted-p (first plan) mind)
                                  (plan-ready-p (first plan) mind)))
                         *plans*)
                   'active
                   'waiting)
               steps))))))

(defun record-of-line (history input reply)
  "The record of the line once REPLY has answered INPUT: the situation
RECALL (episode.lisp) makes of HISTORY with this turn on the end, as the
next request's history will hold it, read for goals as goals.lisp reads a
mind.  The newest +RECORD-GAMES+ games are kept, each under its catalog
title."
  (let* ((situation (recall (append history
                                    (list (cons :u input)
                                          (cons :a (host-line reply))))))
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
                     (last-n (situation-get situation 'ledger)
                             +record-games+))
     :name-given nil
     :said '())))
