;;;; episode.lisp -- what has happened on this line, worked out again each
;;;; time from the transcript.
;;;;
;;;; The processor is started for one exchange and stopped after it.  It
;;;; keeps nothing.  Whatever it is to remember has to be in the HISTORY
;;;; block the host sends with every frame, so remembering is done here by
;;;; living the conversation through again, turn by turn, in the order it
;;;; happened: each line of the caller's is read as it would have been read
;;;; at the time, in the circumstances that held at the time, and each line
;;;; of the machine's own is recognised for what it was -- a game begun, a
;;;; question asked.
;;;;
;;;; What the history cannot keep -- what scrolled off it, what the machine
;;;; concluded -- comes back in the record of the call (record.lisp), when
;;;; the request brings one.  Then the record is where the situation starts
;;;; and the history only gives the words (RECALL says which comes from
;;;; where).
;;;;
;;;; What comes out is a SITUATION: a property list the rest of the mind
;;;; reads.  The present turn is folded into it afterwards (HEAR-CALLER, from
;;;; MAKE-MIND in mind.lisp), and the reply after that (HEAR-MACHINE, from
;;;; RECORD-OF-TURN in record.lisp).
;;;;
;;;;   LEDGER      the games begun on this line, oldest first; each is
;;;;               (id title result asked)
;;;;   EVIDENCE    what has been noticed about who the caller is, oldest
;;;;               first; each is (reason . weight)
;;;;   SAID        everything the machine has said, as one string
;;;;   LAST        the machine's last line
;;;;   ASKING      the last line of the machine's that asked something, if
;;;;               the caller has not yet been given anything but reasons
;;;;   TURNS       how many turns the caller has had
;;;;   FALKEN-NEAR whether Falken has been named on this line, by either side
;;;;   REUNION     whether a greeting in this history has had no question
;;;;               about how the caller is, and no game begun, after it
;;;;
;;;; and what the record keeps besides (FRESH-SITUATION lists it).
;;;;
;;;; The circumstances the next turn will be read in (the SETTINGS of
;;;; reader.lisp) are worked out from these by SITUATION-SETTINGS.
;;;;
;;;; Two limits, both the host's.  The HISTORY block holds the last twenty
;;;; lines and no more, so without the record the machine forgets what
;;;; scrolled off it.  And the block holds what was SAID: the war room does
;;;; not report how a game went, so a game shows here as begun and no more
;;;; than that, until the caller says how it ended -- or, for the war, until
;;;; the host's G line says it is over, or its S line reports the sweep
;;;; that ends it (HEAR-GAME).

(in-package :joshua)

;;; ----------------------------------- the machine's own lines, recognised ----
;;; A stateless program knows it asked a question only by finding the
;;; question in the transcript.  These are the phrases it looks for.  Every
;;; line in voice.lisp that asks one of these questions carries one of
;;; these phrases, and no other line may.

(defparameter *question-marks*
  '((asked-result "HOW DID IT END" "HOW DID THE GAME END")
    (asked-who "ARE YOU FALKEN" "ARE YOU HIM" "ARE YOU NOT HIM")
    (asked-reach "CAN YOU REACH HIM")
    (asked-again "PLAY IT AGAIN")
    ;; Both ways the machine names the game it would have: asked which,
    ;; and offering one in place of the war after the lesson.
    (asked-choice "I WOULD CHOOSE" "HOW ABOUT A NICE GAME OF")
    (showed-off "WHAT THE GAMES TAUGHT ME")
    (asked-how "HOW ARE YOU FEELING")
    (asked-account "CAN YOU EXPLAIN THE REMOVAL")))

;;; Defined in voice.lisp, which loads after this file.
(proclaim '(ftype function reason-line-p no-excuse-line-p phrase-spoken-p))

(defun marked-p (mark text)
  (some #'(lambda (phrase) (containsp phrase text))
        (cdr (assoc mark *question-marks*))))

(defun game-begun-by (line)
  "The (title . id) of the game LINE announces, or NIL.  The machine starts
the war with FINE. (and, with the link restored, the news that it is live)
and every other game with INITIALIZING <title>.  Only a
game with a program behind it counts (*GAMES-ON-HAND*): the war room turns
the others away at the door, and there is no result to ask after."
  (let* ((text (string-trim '(#\Space) (string-upcase line)))
         (named (cond ((or (string= text "FINE.")
                           (and (eql 0 (search "FINE. " text))
                                (phrase-spoken-p 'link-live-accept text)))
                       (assoc "GLOBAL THERMONUCLEAR WAR" *game-titles*
                              :test #'string=))
                      ((and (> (length text) 14)
                            (string= "INITIALIZING " text :end2 13))
                       (assoc (string-right-trim '(#\.) (subseq text 13))
                              *game-titles* :test #'string=))
                      (t nil))))
    (and named
         (rassoc (cdr named) *games-on-hand* :test #'string=))))

;;; ------------------------------------------------- the ledger of games ----

(defstruct (ledger-entry (:type list))
  id title result asked)

(defun open-entry (ledger)
  "The newest game on LEDGER, when its result is not known; else NIL."
  (let ((newest (car (last ledger))))
    (and newest (null (ledger-entry-result newest)) newest)))

;;; ------------------------------------------- who the caller might be ----
;;; The weights are in decibans, tenths of a power of ten in the odds, the
;;; unit the wartime codebreakers scored evidence in: ten of them multiply
;;; the odds by ten.  Positive is evidence that this is Falken.  The method
;;; is the odds-and-likelihood bookkeeping of the mineral-prospecting
;;; expert systems (PROSPECTOR, 1976-78) -- period.  Keeping such a book on
;;; the person at the other end of the line is not.

(defparameter *evidence-weights*
  '((back-door . 10)    ; the line was opened with Falken's password
    (claimed . 6)       ; the caller said he was Falken
    (confirmed . 8)     ; asked outright, the caller said yes
    (denied . -20)      ; the caller said he was not
    (asked-after . -10) ; the caller spoke of Falken as someone else
    (asked-what . -5)   ; the caller asked what the machine is
    (used-name . 3)     ; the caller called the machine JOSHUA
    (had-answer . 4)    ; the caller had an answer about the account
    (other-name . -20)  ; the caller gave a name that is not Falken's
    (no-answer . -4)))  ; asked about the account, the caller had none

(defun note-evidence (reason evidence)
  "EVIDENCE with REASON added, unless it is there already.  A thing noticed
twice is still one thing noticed."
  (if (assoc reason evidence)
      evidence
      (append evidence
              (list (cons reason
                          (cdr (assoc reason *evidence-weights*)))))))

;;; FALKEN-NAMED-P, which reads the caller's turn for the name, is in
;;; engine.lisp beside the other tests on what the caller typed.

(defun claims-falken-p (tokens act reading)
  "Does this turn say I AM FALKEN?  The classifier's FALKEN act is most of
the test and not all of it: WHO IS FALKEN is about Falken as much as I AM
FALKEN is, and the act is the same.  A question claims nothing, and
nor does a denial.  Asking after the machine at the end of a claim does
not take the claim back: I AM FALKEN, AND YOU? is read (ASK WELLBEING)
and is still a claim."
  (or (equal reading '(tell is-falken))
      ;; A naming form with his name in it, whatever comes in front:
      ;; HELLO, MY NAME IS STEPHEN FALKEN (GIVEN-NAME, reader.lisp).
      (and (eq (given-name tokens) :falken)
           (not (question-turn-p tokens)))
      ;; I AM NOT FALKEN is a FALKEN-act statement too, and the reader
      ;; reads it as the denial it is.
      (and (eq act 'falken)
           (not (question-turn-p tokens))
           (or (not (eq (first reading) 'ask))
               (equal reading '(ask wellbeing)))
           (not (equal reading '(tell not-falken))))))

(defun excuse-reading-p (reading)
  "Is READING an answer to the account question: an excuse, of either
kind (reader.lisp)?"
  (and (member reading '((tell excuse general) (tell excuse other))
               :test #'equal)
       t))

(defun question-line-p (text tokens)
  "Is the caller's line TEXT, read as TOKENS, a question: led by a question
word (QUESTION-TURN-P), or ended with a question mark?  The mark is gone
from TOKENS, so PEOPLE? is told from PEOPLE by TEXT."
  (or (question-turn-p tokens)
      (and (find #\? text) t)))

;;; The two tests below decide both what the caller's turn shows about him
;;; (TURN-EVIDENCE) and what the reunion replies to it (ANSWER-REPLY,
;;; mind.lisp), so the record and the reply cannot disagree.  A claim is
;;; neither an answer about the account nor the want of one: it is weighed
;;; as a claim.

(defun excuse-heard-p (tokens act reading question)
  "Did the turn TOKENS, classified ACT and read READING, give an excuse for
the account?  Not when it is a question (QUESTION, from QUESTION-LINE-P),
a claim, or a request for a game."
  (and (excuse-reading-p reading)
       (not question)
       (not (claims-falken-p tokens act reading))
       (not (explicit-game-request-p (join tokens) act))))

(defun no-answer-p (tokens act reading settings question)
  "Did the turn TOKENS, classified ACT and read READING in SETTINGS, leave
the account question without an answer?  It did when the question is the
one still asking and the turn is a statement with no subject of its own
that the reader could not read as an excuse: a greeting, a yes, a no,
nothing in particular, or one in the register of MISTAKES.  A statement
the classifier could not read at all is not one: the machine answers it
as an unknown command (UNKNOWN-COMMAND-P, engine.lisp), and the question
stays open.  A question back, one put as a command (TELL ME
...), a claim, a turn about a game and a turn with a subject of its own
are answers to something else.  Falken would know why; a caller with
nothing to say about it is a little less likely to be him.  It is noted
once: after the machine has said the record does not say why
(TOLD-NO-ANSWER), a second turn with nothing in it is not the want of an
answer again, and is answered as anywhere else."
  (and (member 'asked-account settings)
       (not (member 'told-no-answer settings))
       (null reading)
       (not question)
       (not (imperative-question-p tokens))
       (not (claims-falken-p tokens act reading))
       (not (game-refusal-p tokens))
       (not (explicit-game-request-p (join tokens) act))
       (not (unknown-command-p (join tokens) tokens act))
       (or (not (content-evidence-p tokens))
           (member act *reunion-acts*)
           (eq act 'learning))
       t))

(defun turn-evidence (tokens act reading settings question evidence)
  "EVIDENCE after the caller's turn TOKENS, classified ACT and read READING
in SETTINGS.  QUESTION is true when the turn is a question
(QUESTION-LINE-P)."
  (let ((what (second reading)))
    (cond
      ;; A name that is not his says as much as I AM NOT FALKEN does, and
      ;; is the same piece of evidence, not a second one: MY NAME IS DAVID
      ;; is read as a denial (reader.lisp) and noted as the name it gave.
      ((eq (given-name tokens) :other)
       (setf evidence (note-evidence 'other-name evidence)))
      ;; His name, given in answer to ARE YOU FALKEN?, is the answer yes;
      ;; given unasked it is the claim I AM FALKEN is.  The grammar's
      ;; pattern does not read past a greeting in front of MY NAME IS, so
      ;; this is not left to the reading.
      ((and (eq (given-name tokens) :falken)
            (not (question-turn-p tokens)))
       (setf evidence (note-evidence (if (member 'asked-who settings)
                                         'confirmed
                                         'claimed)
                                     evidence)))
      ((and (eq (first reading) 'tell) (eq what 'not-falken))
       (setf evidence (note-evidence 'denied evidence)))
      ((and (equal reading '(tell is-falken)) (member 'asked-who settings))
       (setf evidence (note-evidence 'confirmed evidence)))
      ((claims-falken-p tokens act reading)
       (setf evidence (note-evidence 'claimed evidence)))
      ((or (falken-named-p tokens)
           (and (eq (first reading) 'ask) (eq what 'falken)))
       (setf evidence (note-evidence 'asked-after evidence))))
    ;; What he said about the account: the evidence is the caller's
    ;; answer, not the machine's reply to it.
    (when (excuse-heard-p tokens act reading question)
      (setf evidence (note-evidence 'had-answer evidence)))
    (when (no-answer-p tokens act reading settings question)
      (setf evidence (note-evidence 'no-answer evidence)))
    (when (member act '(identity location-question architecture-question))
      (setf evidence (note-evidence 'asked-what evidence)))
    (when (token-present-p "JOSHUA" tokens)
      (setf evidence (note-evidence 'used-name evidence)))
    evidence))

;;; ------------------------------------------------------ the settings ----
;;; A question of the machine's stays open while the caller answers it with
;;; a question of his own.  ARE YOU FALKEN? -- WHY DO YOU ASK -- (a reason)
;;; -- NO.  The NO is an answer to the question, not to the reason, so the
;;; line a turn is read against is the last line that ASKED, as long as
;;; nothing but reasons has been said since.

(defun any-mark-p (text)
  (some #'(lambda (mark) (marked-p (car mark) text)) *question-marks*))

(defun unknown-command-line-p (line)
  "Is LINE the machine's answer to a line it could not read?"
  (let ((head "UNKNOWN COMMAND: "))
    (and (>= (length line) (length head))
         (string= head line :end2 (length head)))))

(defun still-asking (asking line)
  "The line a turn should be read against, after the machine says LINE:
LINE itself if it asks something, the question before it if LINE only
gave a reason or said the record does not say why (NO-EXCUSE-LINE-P:
it asks for the account again, without a question mark) or answered a
line it could not read (UNKNOWN COMMAND: ..., engine.lisp), and nothing
otherwise."
  (cond ((any-mark-p line) line)
        ((reason-line-p line) asking)
        ((no-excuse-line-p line) asking)
        ((unknown-command-line-p line) asking)
        (t "")))

;;; Defined below, with the game behind the line.
(proclaim '(ftype function entry-reported-p))

(defun settings-now (ledger last-a said falken-near last)
  "The circumstances a turn arriving now would be read in (reader.lisp).
LAST-A is the line the machine is still asking (STILL-ASKING); LAST is the
last thing it said."
  (let ((settings '())
        (open (open-entry ledger)))
    ;; A game the host reports has no result for the caller to tell: one
    ;; still being played behind the line has none yet, and one over has
    ;; the host's.  IS THE GAME STILL RUNNING is a question about it, not
    ;; news of how it ended (the call-back, with the record of the call it
    ;; was left on; and, read again in RECALL, a question asked once the
    ;; war was over).
    (when (entry-reported-p open) (setf open nil))
    (when open (push 'result-open settings))
    (when (and open (marked-p 'asked-result last-a))
      (push 'asked-result settings))
    (when (marked-p 'asked-who last-a) (push 'asked-who settings))
    (when (marked-p 'asked-reach last-a) (push 'asked-reach settings))
    (when (marked-p 'asked-again last-a) (push 'asked-again settings))
    (when (marked-p 'asked-choice last-a) (push 'asked-choice settings))
    (when (marked-p 'showed-off last-a) (push 'asked-show settings))
    (when (marked-p 'asked-account last-a) (push 'asked-account settings))
    (when (no-excuse-line-p last) (push 'told-no-answer settings))
    ;; IT, of a game, is the war unless the newest game on the line is
    ;; another one.
    (let ((newest (car (last ledger))))
      (when (or (null newest) (string-equal (ledger-entry-id newest) "gtw"))
        (push 'it-war settings)))
    (when (containsp "GOOD GAME OF CHESS" said) (push 'chess-offered settings))
    (when falken-near (push 'falken-near settings))
    settings))

;;; ------------------------------------------------ the game behind ----
;;; One thing about the line is not in the transcript.  The host says how
;;; the war on this line stands now: one G line closing the history block
;;; (main.lisp).  It is sent for a war that was hung up on while it was
;;; running, which the war room goes on playing (or, in a room played as
;;; the real world, holds where it was left), on the call the machine
;;; places afterwards; and for the caller's own war, on his own line.  It
;;; is the present state of a game in the war room and not something that
;;; was said, so it is kept beside the situation and not in it.

(defstruct (game-behind (:type list))
  id status defcon hours minutes)

(defvar *game-behind* nil
  "The GAME-BEHIND the war room is playing behind this line, as the host
gave it with this frame, or NIL.")

(defun game-in-play-p ()
  "Is there a game behind this line that is not over: PLAYING, or HELD
where it was left with nobody moving it?"
  (and *game-behind*
       (member (game-behind-status *game-behind*) '("PLAYING" "HELD")
               :test #'string=)))

(defun entry-in-play-p (entry)
  "Is ENTRY, a game begun on the ledger, the game the war room is still
playing behind this line?  Then it has not ended, and nobody can say yet
how it did."
  (and entry (game-in-play-p)
       (string-equal (ledger-entry-id entry) (game-behind-id *game-behind*))))

(defun entry-reported-p (entry)
  "Is ENTRY, a game begun on the ledger, the game the host says how it
stands with this frame: in play behind the line, or over?"
  (and entry *game-behind*
       (string-equal (ledger-entry-id entry) (game-behind-id *game-behind*))))

(defun game-held-p ()
  "Is the game behind this line held, not over and not being played?"
  (and *game-behind* (string= (game-behind-status *game-behind*) "HELD")))

(defun game-ended-p ()
  "Has the war behind this line been played to its end: the ending, when
the machine plays every way of beginning it and nobody wins (NO-WIN)?"
  (and *game-behind* (string= (game-behind-status *game-behind*) "NO-WIN")))

(defun game-winner ()
  "Who won the game behind this line, by the host's word: CALLER when it
ended WIN, MACHINE when it ended LOSS (a game reports for the side the
caller plays), and NIL when nobody did or it has not ended."
  (and *game-behind*
       (cdr (assoc (game-behind-status *game-behind*)
                   '(("WIN" . caller) ("LOSS" . machine))
                   :test #'string=))))

;;; ---------------------------------------------- the machine's own play ----
;;; What the host reports of the machine's own play on this visit, beside
;;; the game behind the line and of the same kind: S lines closing the
;;; history block (main.lisp), one for a game.  GTW is the sweep at the
;;; ending -- every way of beginning the war, played out -- and how many
;;; of them left a winner; TICTACTOE is the game played by nobody, and
;;; how many of its games were won.  A host sends them only once they are
;;; true, so a frame with none is a machine that has played neither.

(defstruct (played (:type list))
  game games winners)

(defvar *played* '()
  "One PLAYED for each game the host reports with this frame, GAME the
string as sent (\"gtw\", \"tictactoe\").")

(defun played-of (game)
  (assoc game *played* :test #'string=))

(defun sweep-seen-p ()
  "Has the host reported the sweep of the war: an S gtw line?"
  (and (played-of "gtw") t))

(defun sweep-no-winner-p ()
  "Did the sweep the host reports play the war and find no winner?"
  (let ((war (played-of "gtw")))
    (and war (> (played-games war) 0) (= (played-winners war) 0))))

(defun nobody-won-p (result)
  "Is RESULT, a ledger entry's, one in which nobody won: NOBODY, by the
caller's or the G line's word, or SWEPT, by the sweep's?"
  (and (member result '(nobody swept)) t))

(defun newest-war (ledger)
  "The newest war on LEDGER, or NIL."
  (let ((found nil))
    (dolist (entry ledger)
      (when (string-equal (ledger-entry-id entry) "gtw") (setf found entry)))
    found))

(defun swept-entry (ledger)
  "The war on LEDGER the sweep ended, or NIL.  The sweep is played once a
visit, at the end of one war, and the host goes on sending its S line
every turn after.  So the war it ended is the one already marked SWEPT;
while there is none, it is the newest war, still open.  A war begun after
the sweep (one insisted on after the lesson) is not it, and nor is a war
the caller said nobody won."
  (or (find-if #'(lambda (entry)
                   (and (string-equal (ledger-entry-id entry) "gtw")
                        (eq (ledger-entry-result entry) 'swept)))
               ledger)
      (let ((newest (newest-war ledger)))
        (and newest (null (ledger-entry-result newest)) newest))))

;;; THE LESSON.  The as-built model predicts a winner, and the sweep found
;;; none; tic-tac-toe is the game where the machine has seen that shape.
;;; Together they retract the assumption that a first strike disarms (truth
;;; maintenance: Doyle 1979, period), and from then on the learned table is
;;; believed.  Worked out again every turn; the record needs no line for it.
;;; These live here and not in exchange.lisp, beside WAR-KNOWN, because they
;;; read *PLAYED*, and this file loads after that one.

(defun lesson-learned-p ()
  (let ((war (played-of "gtw"))
        (ttt (played-of "tictactoe")))
    (and war (> (played-games war) 0)
         (= (played-winners war) 0)          ; every simulation: no winner
         ttt (> (played-games ttt) 0)        ; and it has played tic-tac-toe
         (no-winner-game-p 'tictactoe)
         t)))

(defun believed-model ()
  "Which war table the machine believes: AS-BUILT, or LEARNED once the
lesson is learned."
  (if (lesson-learned-p) 'learned 'as-built))

;;; THE LINK.  After the sweep NORAD disconnected the machine from the live
;;; systems: the wall, the defense condition, launch control.  What it
;;; plays from then on reaches nothing outside the terminal, until the link
;;; is put back at the operator console.  The host says which (an L line,
;;; main.lisp) once it has happened, so a frame with none is a machine
;;; whose link nobody has touched.  Like the game behind the line, it is
;;; the present state of things and not something said.

(defvar *link* nil
  "CUT or RESTORED, the machine's link to the live systems as the host gave
it with this frame, or NIL.")

(defun with-game-behind (settings)
  "SETTINGS, and GAME-BEHIND among them when the host has said how a game
behind this line stands, and LINK-KNOWN when it has said how the link to
the live systems stands (reader.lisp)."
  (let ((with (if *game-behind* (cons 'game-behind settings) settings)))
    (if *link* (cons 'link-known with) with)))

;;; ---------------------------------------------------------- recall ----
;;; The counts the situation keeps -- how often the machine asked who the
;;; caller is, asked him to reach Falken, offered its results, asked about
;;; Falken's account, how often the caller asked it to stop the game, and
;;; how often it declined the war after the lesson -- stop at +COUNT-CAP+.
;;; A count is kept to know that a thing has happened, and roughly how much;
;;; the tenth time adds nothing the ninth did not.

(defconstant +count-cap+ 9 "The most any count in the situation reaches.")

(defun count-up (n)
  (min +count-cap+ (+ n 1)))

;;; Defined in record.lisp, which loads after this file.
(proclaim '(ftype function take-record))

(defun situation-get (situation item)
  (getf situation item))

(defun fresh-situation ()
  "The situation of a line on which nothing has happened.  Beside the
items listed at the head of this file it holds what the record of the call
keeps (record.lisp): NAME-GIVEN, whether the caller gave a name not
Falken's; KINDS, the kinds of thing he said of himself, oldest first
(SAID-KIND, reader.lisp); STOP-ASKED, how often he asked for a game in
play to be stopped; DECLINED, how often the machine declined the war once
the lesson was learned (WAR-DECLINE, voice.lisp); ASKED-WHO, ASKED-REACH,
SHOWED-OFF and ASKED-ACCOUNT, how often the machine put those questions;
and WIN-END, how a war on this line ended, if one has: (MET . game) when
somebody won it, (DROPPED . game) when it was played to its end and nobody
could.  Read back from a record, DROPPED may also be WIN given up after
the lesson (DROP-P, goals.lisp), with a war insisted on still in play.
REUNION, at the head of this file, is the history's and not the
record's, and so is DECLINED-AT: how many games were on the ledger when
the history first had the machine decline the war (SWEEP-CUT)."
  (list 'ledger '() 'evidence '() 'said "" 'last "" 'asking ""
        'turns 0 'falken-near nil 'reunion nil
        'name-given nil 'kinds '() 'stop-asked 0 'declined 0
        'asked-who 0 'asked-reach 0 'showed-off 0 'asked-account 0
        'win-end nil 'declined-at nil))

(defun hear-machine (situation text first-line folding)
  "SITUATION once the machine has said TEXT, upper case.  FIRST-LINE is
true for the first line of the history, where the host puts the greeting
when the back door is used.  With FOLDING false only the words are taken
in -- what was said, the question left open, Falken named, whether the
reunion is still under way -- and the rest is left as it stands: it comes
from the record of the call."
  (when folding
    ;; The host seeds the transcript with the greeting when the back door
    ;; is used; a greeting that follows a claim is the machine answering
    ;; the claim, and is not evidence twice.
    (when (and first-line (containsp "GREETINGS PROFESSOR FALKEN" text))
      (setf (getf situation 'evidence)
            (note-evidence 'back-door (getf situation 'evidence))))
    (let ((begun (game-begun-by text)))
      (when begun
        (setf (getf situation 'ledger)
              (append (getf situation 'ledger)
                      (list (make-ledger-entry :id (cdr begun)
                                               :title (car begun)))))))
    (let ((open (open-entry (getf situation 'ledger))))
      (when (and open (marked-p 'asked-result text))
        (setf (ledger-entry-asked open) t)))
    (dolist (mark '(asked-who asked-reach showed-off asked-account))
      (when (marked-p mark text)
        (setf (getf situation mark) (count-up (getf situation mark)))))
    (when (phrase-spoken-p '(decline (play "gtw")) text)
      (unless (getf situation 'declined-at)
        (setf (getf situation 'declined-at)
              (length (getf situation 'ledger))))
      (setf (getf situation 'declined)
            (count-up (getf situation 'declined)))))
  ;; The reunion is the history's, not the record's: it begins at the
  ;; greeting and is over once the machine has asked how the caller is,
  ;; or a game has begun.
  (cond ((or (marked-p 'asked-how text) (game-begun-by text))
         (setf (getf situation 'reunion) nil))
        ((containsp "GREETINGS PROFESSOR FALKEN" text)
         (setf (getf situation 'reunion) t)))
  (when (containsp "FALKEN" text) (setf (getf situation 'falken-near) t))
  (setf (getf situation 'said)
        (concatenate 'string (getf situation 'said) " " text))
  (setf (getf situation 'asking) (still-asking (getf situation 'asking) text))
  (setf (getf situation 'last) text)
  situation)

(defun hear-caller (situation tokens act reading settings question)
  "SITUATION once the caller's turn TOKENS, classified ACT and read READING
in SETTINGS, is taken in: how a game ended, if it says; what it shows of
who he is; a name, or a kind of thing said of himself; a request to stop a
game that is in play.  QUESTION is true when the turn is a question
(QUESTION-LINE-P).  A request to stop is counted and changes nothing
else: the game goes on, and so does WIN."
  (let ((open (open-entry (getf situation 'ledger))))
    (when (and (stop-request-p tokens reading)
               (or (game-in-play-p) open))
      (setf (getf situation 'stop-asked)
            (count-up (getf situation 'stop-asked))))
    (when (and (eq (first reading) 'tell) (eq (second reading) 'result) open)
      (setf (ledger-entry-result open) (third reading))))
  (setf (getf situation 'evidence)
        (turn-evidence tokens act reading settings question
                       (getf situation 'evidence)))
  (when (eq (given-name tokens) :other)
    (setf (getf situation 'name-given) t))
  (let ((kind (said-kind tokens reading)))
    (when kind
      (setf (getf situation 'kinds)
            (append (getf situation 'kinds) (list kind)))))
  situation)

(defun sweep-closes-p (war)
  "Would the sweep close WAR, the newest on the ledger, while no war is
marked SWEPT: open and not reported by a G line, or reported NO-WIN by the
G line in this same frame?"
  (or (and (null (ledger-entry-result war)) (not (entry-reported-p war)))
      (and (eq (ledger-entry-result war) 'nobody)
           (entry-reported-p war) (game-ended-p))))

(defun sweep-cut (situation war)
  "Where on the ledger the games begun after the machine first declined
the war begin, or NIL when it has not declined.  A history read without a
record says where (DECLINED-AT).  A record does not, but it marks the war
the sweep ended on the first turn the sweep is heard, which comes before
any decline; so with a decline in the record and no war marked, WAR, the
newest, was begun after it."
  (cond ((getf situation 'declined-at))
        ((> (getf situation 'declined) 0)
         (position war (getf situation 'ledger)))
        (t nil)))

(defun hear-game (situation)
  "SITUATION with what the host says of the war behind this line.  A war
that is over is not open on the ledger: the side that won it, NOBODY if it
was played to the end with no winner, and otherwise it was left
UNFINISHED.  A war somebody won meets WIN.  A war played to the end with
no winner drops it: the machine has found a game nobody can win, and WIN
for that game is not met but given up.  Nothing else ends WIN; a request
to stop is not one of them (HEAR-CALLER)."
  ;; The host saw the war end; the caller only says how it did.  So a war
  ;; the host reports over takes the host's result even when the caller
  ;; has already told one (I WON., then a NO-WIN war: #279).  A war the
  ;; host reports left unfinished fills only an entry still open.
  (when (and *game-behind* (not (game-in-play-p)))
    (let* ((winner (game-winner))
           (ended (or winner (game-ended-p)))
           (newest (car (last (getf situation 'ledger))))
           (open (if ended newest (open-entry (getf situation 'ledger))))
           (id (game-behind-id *game-behind*)))
      (cond (winner (setf (getf situation 'win-end) (cons 'met id)))
            ((game-ended-p) (setf (getf situation 'win-end) (cons 'dropped id))))
      (when (and open (string-equal (ledger-entry-id open) id))
        (setf (ledger-entry-result open)
              (cond (winner)
                    ((game-ended-p) 'nobody)
                    (t 'unfinished))))))
  ;; The sweep is the host seeing the war end with no winner, G line or
  ;; none: the ending is played only for a war that is over.  It marks the
  ;; war it ended SWEPT, once, and the record keeps the mark.  While none is
  ;; marked, that is the newest war: still open and not reported by a G
  ;; line, whose word stands, it is closed, and WIN is given up for it as
  ;; for a NO-WIN war; reported NO-WIN by the G line in this same frame, it
  ;; is the war the ending was played for, and is marked.
  ;;
  ;; But the machine declines the war only once the sweep has played, so a
  ;; war begun after a decline is never the one the sweep ended (on the
  ;; film's path the ending is played for a war Joshua never began, and his
  ;; ledger holds none).  Such a war is left as it is, and a war marked
  ;; SWEPT is entered on the ledger ahead of it, where the sweep was: it is
  ;; then a war begun after the sweep, and its end, whatever it was (left,
  ;; won, lost or played out), spends the decline (WARS-ENDED-SINCE-LESSON,
  ;; mind.lisp).  So this is settled before asking how the sweep would
  ;; close the war: it is not the sweep's war to close.
  (let ((ledger (getf situation 'ledger)))
    (when (and (sweep-no-winner-p)
               (not (find 'swept ledger :key #'ledger-entry-result)))
      (let* ((newest (newest-war ledger))
             (cut (and newest (sweep-cut situation newest))))
        (cond ((null newest))
              ((and cut (>= (position newest ledger) cut))
               (setf (getf situation 'ledger)
                     (append (subseq ledger 0 cut)
                             (list (make-ledger-entry
                                    :id (ledger-entry-id newest)
                                    :title (ledger-entry-title newest)
                                    :result 'swept))
                             (nthcdr cut ledger))))
              ((not (sweep-closes-p newest)))
              ((null (ledger-entry-result newest))
               (setf (ledger-entry-result newest) 'swept)
               (unless (getf situation 'win-end)
                 (setf (getf situation 'win-end) (cons 'dropped "gtw"))))
              (t (setf (ledger-entry-result newest) 'swept))))))
  situation)

(defun recall (history &optional record)
  "Live HISTORY through again and return the SITUATION it leaves, where
this turn begins.

With no RECORD everything is worked out from HISTORY, as it always was.
With one, the record is what the machine knew before this turn -- its
goals, the evidence and the standing, the ledger, what the caller gave of
himself -- and HISTORY gives the words only: what was said, the question
still open, how many turns there were; the record already holds the rest.
Either way the war behind the line (HEAR-GAME) is taken in last, and every
turn of HISTORY is read as the present one is, with the war beside it
(WITH-GAME-BEHIND): read otherwise, a question asked about a war that was
over would be heard again as news of how it ended."
  (let ((situation (fresh-situation))
        (first-line t)
        (folding (null record)))
    (dolist (turn history)
      (let ((text (string-upcase (cdr turn))))
        (if (eq (car turn) :a)
            (setf situation
                  (hear-machine situation text first-line folding))
            (let* ((tokens (tokenize text))
                   (act (user-turn-act text))
                   (settings (with-game-behind
                              (settings-now
                               (getf situation 'ledger)
                               (getf situation 'asking)
                               (getf situation 'said)
                               (or (getf situation 'falken-near)
                                   (falken-named-p tokens))
                               (getf situation 'last))))
                   (reading (read-turn tokens settings)))
              (incf (getf situation 'turns))
              (when (falken-named-p tokens)
                (setf (getf situation 'falken-near) t))
              (when folding
                (setf situation
                      (hear-caller situation tokens act reading settings
                                   (question-line-p text tokens)))))))
      (setf first-line nil))
    (when record (setf situation (take-record situation record)))
    (hear-game situation)))

(defun situation-settings (situation tokens)
  "The settings the turn TOKENS, arriving now, is read in."
  (with-game-behind
   (settings-now (situation-get situation 'ledger)
                 (situation-get situation 'asking)
                 (situation-get situation 'said)
                 (or (situation-get situation 'falken-near)
                     (falken-named-p tokens))
                 (situation-get situation 'last))))
