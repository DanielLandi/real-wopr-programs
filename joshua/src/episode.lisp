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
;;;; What comes out is a SITUATION: a property list the rest of the mind
;;;; reads.  One thing is written into it afterwards: MAKE-MIND (mind.lisp)
;;;; enters the result in the ledger when the present turn reports one.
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
;;;;
;;;; The circumstances the next turn will be read in (the SETTINGS of
;;;; reader.lisp) are worked out from these by SITUATION-SETTINGS.
;;;;
;;;; Two limits, both the host's.  The HISTORY block holds the last twenty
;;;; lines and no more, so the machine forgets what scrolled off it.  And
;;;; the block holds what was SAID: the war room does not report how a game
;;;; went, so a game shows here as begun and no more than that, until the
;;;; caller says how it ended.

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
    (asked-choice "I WOULD CHOOSE")
    (showed-off "WHAT THE GAMES TAUGHT ME")))

;;; Defined in voice.lisp, which loads after this file.
(proclaim '(ftype function reason-line-p))

(defun marked-p (mark text)
  (let ((found nil))
    (dolist (phrase (cdr (assoc mark *question-marks*)))
      (when (containsp phrase text) (setf found t)))
    found))

(defun game-begun-by (line)
  "The (title . id) of the game LINE announces, or NIL.  The machine starts
the war with FINE. and every other game with INITIALIZING <title>.  Only a
game with a program behind it counts (*GAMES-ON-HAND*): the war room turns
the others away at the door, and there is no result to ask after."
  (let* ((text (string-trim '(#\Space) (string-upcase line)))
         (named (cond ((string= text "FINE.")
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

(defun ledger-entry-id (entry) (first entry))
(defun ledger-entry-title (entry) (second entry))
(defun ledger-entry-result (entry) (third entry))
(defun ledger-entry-asked (entry) (fourth entry))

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
    (had-answer . 4)))  ; the caller had an answer about the account

(defun note-evidence (reason evidence)
  "EVIDENCE with REASON added, unless it is there already.  A thing noticed
twice is still one thing noticed."
  (if (assoc reason evidence)
      evidence
      (append evidence
              (list (cons reason
                          (cdr (assoc reason *evidence-weights*)))))))

(defun falken-named-p (tokens)
  (or (token-present-p "FALKEN" tokens) (token-present-p "FALKEN'S" tokens)))

(defun claims-falken-p (tokens act reading)
  "Does this turn say I AM FALKEN?  The classifier's FALKEN act is most of
the test and not all of it: WHO IS FALKEN is about Falken as much as I AM
FALKEN is, and the act is the same.  A question claims nothing."
  (or (equal reading '(tell is-falken))
      (and (eq act 'falken)
           (not (question-turn-p tokens))
           (not (eq (first reading) 'ask)))))

(defun turn-evidence (tokens act reading settings evidence)
  "EVIDENCE after the caller's turn TOKENS, classified ACT and read READING
in SETTINGS."
  (let ((what (second reading)))
    (cond
      ((and (eq (first reading) 'tell) (eq what 'not-falken))
       (setf evidence (note-evidence 'denied evidence)))
      ((and (equal reading '(tell is-falken)) (member 'asked-who settings))
       (setf evidence (note-evidence 'confirmed evidence)))
      ((claims-falken-p tokens act reading)
       (setf evidence (note-evidence 'claimed evidence)))
      ((or (falken-named-p tokens)
           (and (eq (first reading) 'ask) (eq what 'falken)))
       (setf evidence (note-evidence 'asked-after evidence))))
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
  (let ((found nil))
    (dolist (mark *question-marks*)
      (when (marked-p (car mark) text) (setf found t)))
    found))

(defun still-asking (asking line)
  "The line a turn should be read against, after the machine says LINE:
LINE itself if it asks something, the question before it if LINE only
gave a reason, and nothing otherwise."
  (cond ((any-mark-p line) line)
        ((reason-line-p line) asking)
        (t "")))

(defun settings-now (ledger last-a said falken-near)
  "The circumstances a turn arriving now would be read in (reader.lisp).
LAST-A is the line the machine is still asking (STILL-ASKING)."
  (let ((settings '())
        (open (open-entry ledger)))
    (when open (push 'result-open settings))
    (when (and open (marked-p 'asked-result last-a))
      (push 'asked-result settings))
    (when (marked-p 'asked-who last-a) (push 'asked-who settings))
    (when (marked-p 'asked-reach last-a) (push 'asked-reach settings))
    (when (marked-p 'asked-again last-a) (push 'asked-again settings))
    (when (marked-p 'asked-choice last-a) (push 'asked-choice settings))
    (when (marked-p 'showed-off last-a) (push 'asked-show settings))
    (when (containsp "GOOD GAME OF CHESS" said) (push 'chess-offered settings))
    (when falken-near (push 'falken-near settings))
    settings))

;;; ---------------------------------------------------------- recall ----

(defun situation-get (situation item)
  (getf situation item))

(defun recall (history)
  "Live HISTORY through again and return the SITUATION it leaves."
  (let ((ledger '())
        (evidence '())
        (said "")
        (last-a "")
        (asking "")
        (falken-near nil)
        (turns 0)
        (first-line t))
    (dolist (turn history)
      (let ((text (string-upcase (cdr turn))))
        (if (eq (car turn) :a)
            (let ((begun (game-begun-by text)))
              ;; The host seeds the transcript with the greeting when the
              ;; back door is used; a greeting that follows a claim is the
              ;; machine answering the claim, and is not evidence twice.
              (when (and first-line
                         (containsp "GREETINGS PROFESSOR FALKEN" text))
                (setf evidence (note-evidence 'back-door evidence)))
              (when (containsp "YES THEY DO" text)
                (setf evidence (note-evidence 'had-answer evidence)))
              (when (containsp "FALKEN" text) (setf falken-near t))
              (when begun
                (setf ledger
                      (append ledger
                              (list (list (cdr begun) (car begun) nil nil)))))
              (when (and (open-entry ledger) (marked-p 'asked-result text))
                (setf (fourth (open-entry ledger)) t))
              (setf said (concatenate 'string said " " text)
                    asking (still-asking asking text)
                    last-a text))
            (let* ((tokens (tokenize text))
                   (act (user-turn-act text))
                   (settings (settings-now ledger asking said
                                           (or falken-near
                                               (falken-named-p tokens))))
                   (reading (read-turn tokens settings)))
              (incf turns)
              (when (falken-named-p tokens) (setf falken-near t))
              (when (and (eq (first reading) 'tell)
                         (eq (second reading) 'result)
                         (open-entry ledger))
                (setf (third (open-entry ledger)) (third reading)))
              (setf evidence
                    (turn-evidence tokens act reading settings evidence))))
        (setf first-line nil)))
    (list 'ledger ledger
          'evidence evidence
          'said said
          'last last-a
          'asking asking
          'turns turns
          'falken-near falken-near)))

;;; ------------------------------------------------ the game behind ----
;;; One thing about the line is not in the transcript.  When a war was
;;; hung up on while it was running, the war room goes on playing it (or,
;;; in a room played as the real world, holds it where it was left), and
;;; on the call the machine places afterwards the host says how that war
;;; stands now: one G line closing the history block (main.lisp).  It is
;;; the present state of a game in the war room and not something that
;;; was said, so it is kept beside the situation and not in it.

(defvar *game-behind* nil
  "(id status defcon hours minutes) of the game the war room is playing
behind this line, as the host gave it with this frame, or NIL.")

(defun game-in-play-p ()
  "Is there a game behind this line that is not over: PLAYING, or HELD
where it was left with nobody moving it?"
  (and *game-behind*
       (member (second *game-behind*) '("PLAYING" "HELD") :test #'string=)))

(defun game-held-p ()
  "Is the game behind this line held, not over and not being played?"
  (and *game-behind* (string= (second *game-behind*) "HELD")))

(defun situation-settings (situation tokens)
  "The settings the turn TOKENS, arriving now, is read in."
  (let ((settings (settings-now (situation-get situation 'ledger)
                                (situation-get situation 'asking)
                                (situation-get situation 'said)
                                (or (situation-get situation 'falken-near)
                                    (falken-named-p tokens)))))
    (if *game-behind* (cons 'game-behind settings) settings)))
