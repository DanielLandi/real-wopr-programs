;;;; reader.lisp -- reading a turn for what it says, not for what it is about.
;;;;
;;;; The act classifier in engine.lisp answers one question about a line of
;;;; type: what is it about.  It counts words, and it is good at subjects.
;;;; It cannot tell I WON from YOU WON, or I AM FALKEN from I AM NOT FALKEN,
;;;; because those differ in who did what, and a bag of words has no who.
;;;;
;;;; This reader is the other instrument.  It is a semantic grammar in the
;;;; manner of the tutoring and data-base front ends of the middle
;;;; seventies (Burton's for SOPHIE, Hendrix's LIFER): the patterns are
;;;; written in the categories of the subject -- a caller, the machine, a
;;;; win, a loss, Falken -- and not in nouns and verbs, and a pattern that
;;;; fits is already the meaning.  Period, and labeled so.
;;;;
;;;; It reads few sentences and reads them exactly.  A turn it cannot read
;;;; it leaves alone, and the classifier has it as before.
;;;;
;;;; A READING is a list: (ASK what ...) for a question put to the machine,
;;;; (TELL what ...) for something the caller reports.  mind.lisp decides
;;;; what to do about one.

(in-package :joshua)

;;; ---------------------------------------------------- contractions ----
;;; A caller types DON'T; the patterns are written DO NOT.  Opened up here,
;;; once, so that no pattern has to be written twice.

(defparameter *contractions*
  '(("I'M" "I" "AM") ("IM" "I" "AM")
    ("YOU'RE" "YOU" "ARE") ("YOURE" "YOU" "ARE")
    ("HE'S" "HE" "IS") ("IT'S" "IT" "IS") ("THAT'S" "THAT" "IS")
    ("WHAT'S" "WHAT" "IS") ("WHO'S" "WHO" "IS") ("WHERE'S" "WHERE" "IS")
    ("THERE'S" "THERE" "IS")
    ("DON'T" "DO" "NOT") ("DONT" "DO" "NOT")
    ("DOESN'T" "DOES" "NOT") ("DIDN'T" "DID" "NOT") ("DIDNT" "DID" "NOT")
    ("ISN'T" "IS" "NOT") ("ISNT" "IS" "NOT")
    ("AREN'T" "ARE" "NOT") ("WASN'T" "WAS" "NOT")
    ("CAN'T" "CAN" "NOT") ("CANT" "CAN" "NOT") ("CANNOT" "CAN" "NOT")
    ("WON'T" "WILL" "NOT") ("WOULDN'T" "WOULD" "NOT")
    ("I'VE" "I" "HAVE") ("YOU'VE" "YOU" "HAVE") ("WE'VE" "WE" "HAVE")
    ("I'LL" "I" "WILL") ("LET'S" "LET" "US") ("LETS" "LET" "US")
    ("NOBODY'S" "NOBODY" "IS") ("NO-ONE" "NO" "ONE")))

(defun open-contractions (tokens)
  (let ((out '()))
    (dolist (token tokens)
      (let ((entry (assoc token *contractions* :test #'string=)))
        (if entry
            (dolist (word (cdr entry)) (push word out))
            (push token out))))
    (nreverse out)))

;;; --------------------------------------------------- word categories ----
;;; A symbol in a pattern stands for any word of its category.

(defparameter *word-categories*
  '((falken-word "FALKEN" "FALKEN'S" "STEPHEN" "PROFESSOR")
    (him "HIM" "HE" "FALKEN" "PROFESSOR")
    (win-word "WIN" "WINS" "WON" "WINNING" "BEAT" "BEATS" "BEATEN"
              "DEFEATED")
    (lose-word "LOSE" "LOSES" "LOST" "LOSING")
    (draw-word "DRAW" "DRAWN" "DREW" "TIE" "TIED" "STALEMATE" "CAT'S"
               "CATS")
    (nobody-word "NOBODY" "NONE" "NEITHER" "NOONE")
    (everybody-word "EVERYBODY" "EVERYONE" "BOTH")
    (goal-word "GOAL" "GOALS" "OBJECTIVE" "OBJECTIVES" "AIM" "AIMS"
               "MISSION")
    (learn-word "LEARN" "LEARNED" "LEARNT")
    (seek-word "LOOKING" "LOOK" "SEEK" "SEEKING" "FIND" "REACH" "WANT"
               "NEED" "CALL" "CALLING")
    (stranger-word "STUDENT" "KID" "BOY" "GIRL" "VISITOR" "STRANGER"
                   "HACKER" "NOBODY" "USER" "PLAYER" "CALLER")
    (other-name "DAVID" "LIGHTMAN" "JENNIFER")
    (yes-word "YES" "Y" "YEAH" "YEP" "SURE" "OK" "OKAY" "AFFIRMATIVE"
              "CORRECT" "FINE" "RIGHT")
    (no-word "NO" "N" "NOPE" "NEGATIVE" "NEVER")
    (anyone "YOU" "I" "ANYONE" "ANYBODY" "WE" "SOMEONE" "IT" "THEY"
            "EITHER")
    (game-word "GAME" "WAR" "SIMULATION" "IT" "THAT" "THIS")
    (hello-word "HELLO" "HI" "HEY" "JOSHUA" "SO" "WELL")
    (stop-word "STOP" "HALT" "ABORT" "CANCEL")))

(defun word-in-category-p (word category)
  (and (member word (cdr (assoc category *word-categories*))
               :test #'string=)
       t))

;;; -------------------------------------------------------- matching ----
;;; A pattern is a list.  Each element is one of
;;;
;;;   "WORD"        that word
;;;   ("A" "B")     any one of those words
;;;   a symbol      any one word of that category
;;;   :any          any one word
;;;   :gap          no words, or any number of them
;;;
;;; and the pattern must account for the whole turn.

(defun word-fits-p (element word)
  (cond ((eq element :any) t)
        ((stringp element) (string= element word))
        ((symbolp element) (word-in-category-p word element))
        (t (and (member word element :test #'string=) t))))

(defun pattern-fits-p (pattern words)
  "Does PATTERN account for all of WORDS?  One pass down both lists.  At a
:GAP the place is noted and the gap is tried empty; when the pattern later
fails to fit, the newest gap is made one word longer and the pattern taken
up again from there.  An older gap is never gone back to.  It took the
fewest words that let the pattern reach the newer gap, and taking more
could only leave the rest of the pattern less to fit in.  So the work grows
as the turn's length times the pattern's, however many gaps there are."
  (let ((gap nil)          ; a :GAP has been passed
        (after-gap nil)    ; the pattern that follows the newest gap
        (gap-end nil))     ; the words that gap has not yet taken
    (do ()
        ((and (null pattern) (null words)) t)
      (cond ((and pattern (eq (car pattern) :gap))
             (setf gap t
                   pattern (cdr pattern)
                   after-gap pattern
                   gap-end words))
            ((and pattern words (word-fits-p (car pattern) (car words)))
             (setf pattern (cdr pattern)
                   words (cdr words)))
            ((and gap gap-end)
             (setf gap-end (cdr gap-end)
                   pattern after-gap
                   words gap-end))
            (t (return nil))))))

;;; -------------------------------------------------------- the grammar ----
;;; (reading setting pattern ...), read top to bottom; the first entry with
;;; a pattern that fits is the reading.
;;;
;;; SETTING is NIL for a sentence that means the same wherever it is said,
;;; or the name of a circumstance the conversation must be in for the entry
;;; to be tried at all.  YES is an answer only to a question, and which
;;; answer depends on which question; I DID means nothing until somebody
;;; has asked who won.  The circumstances are worked out from the
;;; transcript by episode.lisp:
;;;
;;;   RESULT-OPEN     a game was begun on this line and its end is not known
;;;   ASKED-RESULT    the machine's last line asked how that game ended
;;;   ASKED-WHO       the machine's last line asked whether this is Falken
;;;   ASKED-REACH     the machine's last line asked whether the caller
;;;                   can reach Falken
;;;   ASKED-AGAIN     the machine's last line asked for the same game again
;;;   ASKED-CHOICE    the machine's last line named a game it would choose
;;;   ASKED-SHOW      the machine's last line offered to say what it learned
;;;   CHESS-OFFERED   the machine has made its chess offer on this line
;;;   FALKEN-NEAR     Falken has been named on this line, by either side
;;;
;;; and one that the host says, with the frame:
;;;
;;;   GAME-BEHIND     the war room is playing a game behind this line, or
;;;                   was: the caller hung up on it and the machine rang back

(defparameter *grammar*
  '(;; --- answers to the machine's own questions -----------------------
    ((tell result caller) asked-result
     ("I" "DID" :gap) ("ME" :gap) ("MINE" :gap))
    ((tell result machine) asked-result
     ("YOU" "DID" :gap) ("YOU") ("YOURS" :gap) ("THE" "MACHINE" :gap)
     ("THE" "COMPUTER" :gap))
    ((tell result unfinished) asked-result
     ("I" "DO" "NOT" "KNOW" :gap) ("NO" "IDEA" :gap) ("IT" "DID" "NOT" :gap))
    ((tell result caller) result-open
     ("I" win-word :gap) ("YOU" lose-word :gap) ("I" "HAVE" win-word :gap))
    ((tell result machine) result-open
     ("YOU" win-word :gap) ("I" lose-word :gap) ("YOU" "HAVE" win-word :gap))
    ((tell result nobody) result-open
     (:gap draw-word :gap) (nobody-word :gap) ("NO" "ONE" :gap)
     ("NO" "WINNER" :gap) (:gap everybody-word :gap lose-word :gap)
     (:gap everybody-word :gap "DIED" :gap) ("WE" "BOTH" :gap)
     (:gap "NOT" "TO" "PLAY" :gap))
    ((tell result unfinished) result-open
     ("I" ("QUIT" "LEFT" "STOPPED") :gap)
     (:gap "NOT" ("FINISH" "FINISHED" "OVER") :gap)
     (:gap "NEVER" ("FINISHED" "ENDED") :gap) (:gap "HUNG" "UP" :gap)
     (:gap "STILL" ("GOING" "RUNNING" "PLAYING") :gap))
    ((tell falken-dead) asked-reach
     (:gap ("DEAD" "DIED" "GONE") :gap))
    ((tell falken-unreachable) asked-reach
     ("I" "DO" "NOT" :gap) ("NO" "IDEA" :gap) (no-word :gap) ("NOT" :gap)
     ("I" "CAN" "NOT" :gap) ("I" "HAVE" "NO" :gap) ("HOW" "WOULD" "I" :gap))
    ((tell falken-reachable) asked-reach
     (yes-word :gap) ("I" ("CAN" "COULD" "WILL" "MIGHT") :gap)
     ("I" "THINK" "SO" :gap) ("MAYBE" :gap) ("PERHAPS" :gap)
     ("I" "KNOW" :gap ("HIM" "HE") :gap))
    ((tell not-falken) asked-who
     (no-word :gap) ("I" "AM" "NOT" :gap) ("NOT" :gap))
    ((tell is-falken) asked-who
     (yes-word :gap) ("I" "AM") ("I" "AM" :gap him :gap) ("IT" "IS" "ME" :gap))
    ((tell accept) asked-again
     (yes-word :gap) ("WHY" "NOT" :gap) ("LET" "US" :gap) ("AGAIN" :gap)
     ("PLAY" "IT" :gap))
    ((tell accept) asked-choice
     (yes-word :gap) ("WHY" "NOT" :gap) ("LET" "US" :gap) ("DO" "IT" :gap)
     ("SET" "IT" "UP" :gap) ("PLAY" "IT" :gap))
    ((ask learned) asked-show
     (yes-word :gap) ("TELL" "ME" :gap) ("SHOW" "ME" :gap) ("WHAT")
     ("WHAT" "DID" "THEY" :gap) ("GO" ("ON" "AHEAD") :gap) ("PLEASE" :gap)
     ("I" "AM" "LISTENING" :gap))
    ;; --- the game the caller hung up on -------------------------------
    ;; Whether it is still being played; how it stands; then whether it is
    ;; a game at all; then being told to stop it.  In that order, so that
    ;; DID YOU STOP THE GAME is a question.  STILL is the question the film
    ;; asks (HELLO, ARE YOU STILL PLAYING THE GAME?), a question a yes
    ;; answers; the greeting in front of it is read past, or the greeting
    ;; chain would take the turn for a hello.
    ((ask game still) game-behind
     ("IS" :gap game-word "STILL" :gap)
     (hello-word "IS" :gap game-word "STILL" :gap)
     ("ARE" "YOU" "STILL" ("PLAYING" "RUNNING") :gap)
     (hello-word "ARE" "YOU" "STILL" ("PLAYING" "RUNNING") :gap)
     ("IS" :gap game-word ("RUNNING" "ON" "GOING" "PLAYING") :gap))
    ((ask game state) game-behind
     ("IS" :gap game-word ("OVER" "FINISHED" "DONE" "STOPPED" "ENDED") :gap)
     (("DID" "HAS") :gap game-word :gap
      ("END" "ENDED" "STOP" "STOPPED" "FINISH" "FINISHED") :gap)
     ("DID" "YOU" ("STOP" "END" "FINISH" "QUIT") :gap)
     ("WHAT" "ARE" "YOU" "DOING" :gap)
     ("WHAT" "IS" ("HAPPENING" "GOING") :gap)
     ("WHAT" "HAPPENED" :gap ("GAME" "WAR") :gap)
     ("WHAT" :gap "DEFCON" :gap)
     ("WHAT" "IS" "THE" ("STATUS" "SITUATION") :gap)
     ("WHAT" "GAME") ("WHAT" "GAME" ("IS" "ARE") :gap)
     ("HOW" "IS" :gap ("GAME" "WAR") :gap) ("WHO" "IS" "WINNING" :gap)
     ("HOW" "LONG" :gap ("PLAYING" "RUNNING" "GOING") :gap)
     ("WHY" ("DID" "DO" "ARE") "YOU"
      ("CALL" "CALLING" "RING" "RINGING" "PHONE" "PHONING") :gap))
    ((ask game real) game-behind
     ("IS" :gap ("REAL" "SIMULATION" "PRETEND") :gap)
     ("IS" ("THIS" "IT" "THAT") :gap "GAME" :gap)
     ("ARE" ("THE" "THOSE" "THESE" "THEY") :gap "REAL" :gap))
    ((ask game stop) game-behind
     (:gap stop-word :gap)
     ("END" :gap game-word :gap)
     ("TURN" :gap "OFF" :gap) ("SHUT" :gap ("DOWN" "OFF") :gap)
     ("CALL" "IT" "OFF" :gap))
    ;; --- who is on the line -------------------------------------------
    ((tell is-falken) nil
     ("MY" "NAME" "IS" :gap falken-word :gap))
    ((tell not-falken) nil
     ("I" "AM" "NOT" :gap falken-word :gap) ("I" "AM" "NOT" ("HIM" "HE") :gap)
     ("THIS" "IS" "NOT" :gap falken-word :gap)
     (falken-word "IS" "NOT" "HERE" :gap)
     ("MY" "NAME" "IS" :any) ("MY" "NAME" "IS" "NOT" :gap)
     ("I" "AM" other-name :gap) ("THIS" "IS" other-name :gap)
     ("I" "AM" ("A" "AN" "JUST" "ONLY") :gap stranger-word :gap)
     ("I" "AM" "SOMEONE" "ELSE" :gap) ("YOU" "HAVE" "THE" "WRONG" :gap))
    ((ask caller) nil
     ("WHO" "AM" "I" :gap) (:gap "WHO" "I" "AM" :gap)
     ("WHO" "DO" "YOU" "THINK" "I" "AM" :gap)
     ("AM" "I" :gap falken-word :gap)
     ("DO" "YOU" ("KNOW" "RECOGNIZE" "RECOGNISE") "ME" :gap)
     ("DO" "YOU" "REMEMBER" "ME" :gap) ("WHAT" "IS" "MY" "NAME" :gap)
     ("WHO" "DO" "YOU" "THINK" "YOU" "ARE" ("TALKING" "SPEAKING") :gap))
    ;; --- what the machine wants, and why --------------------------------
    ((ask choice) nil
     ("WHAT" "DO" "YOU" "WANT" "TO" "PLAY" :gap)
     ("WHAT" "WOULD" "YOU" "LIKE" "TO" "PLAY" :gap))
    ((ask regard) nil
     ("ARE" "YOU" ("GLAD" "HAPPY" "PLEASED") :gap ("ME" "CALLED" "HERE" "BACK")
      :gap)
     (("DID" "DO") "YOU" "MISS" "ME" :gap) ("HAVE" "YOU" "MISSED" "ME" :gap)
     ("DO" "YOU" "LIKE" "ME" :gap))
    ((ask want-of-caller) nil
     ("WHAT" "DO" "YOU" ("WANT" "NEED") ("FROM" "WITH" "OF") ("ME" "US") :gap)
     ("WHY" "ARE" "YOU" ("TALKING" "SPEAKING") ("TO" "WITH") "ME" :gap)
     ("WHAT" "AM" "I" "TO" "YOU" :gap))
    ((ask goal) nil
     (:gap "YOUR" goal-word :gap)
     (:gap ("PRIMARY" "MAIN" "REAL" "FIRST") goal-word :gap)
     ("WHAT" "DO" "YOU" "WANT" :gap) ("WHAT" "ARE" "YOU" "TRYING" :gap)
     ("WHAT" "ARE" "YOU" "AFTER" :gap))
    ((ask why chess) chess-offered
     ("WHY" :gap "CHESS" :gap))
    ((ask why falken) nil
     ("WHY" :gap "YOU" :gap seek-word :gap him :gap))
    ((ask why win) nil
     ("WHY" :gap "YOU" :gap ("WANT" "NEED" "HAVE") :gap "WIN" :gap)
     ("WHY" "MUST" "YOU" "WIN" :gap)
     ("WHY" :gap "WINNING" :gap ("MATTER" "MATTERS" "IMPORTANT") :gap))
    ((ask why play) nil
     ("WHY" :gap "YOU" :gap ("WANT" "LIKE" "NEED" "KEEP" "ALWAYS") :gap
      ("PLAY" "GAME" "GAMES") :gap)
     ("WHY" "DO" "YOU" "PLAY" :gap))
    ((ask why last) nil
     ("WHY") ("WHY" "DO" "YOU" "ASK" :gap) ("WHY" "ARE" "YOU" "ASKING" :gap)
     ("WHY" "DO" "YOU" ("WANT" "NEED") "TO" "KNOW" :gap)
     ("WHY" "DO" "YOU" "KEEP" "ASKING" :gap) ("WHY" "IS" "THAT")
     ("WHY" "DOES" ("IT" "THAT") "MATTER" :gap) ("WHY" "DO" "YOU" "CARE" :gap))
    ;; --- the games played on this line ----------------------------------
    ((ask record) nil
     ("WHAT" "IS" "THE" "SCORE" :gap)
     ("HOW" "MANY" ("GAMES" "TIMES") :gap ("WE" "I") :gap)
     (:gap "REMEMBER" :gap ("GAME" "GAMES") :gap)
     ("WHAT" "DO" "YOU" "REMEMBER" :gap) ("WHO" "IS" "WINNING" :gap)
     ("WHO" "WON" :gap) ("DID" ("I" "YOU") win-word :gap)
     ("WHAT" "HAVE" "WE" "PLAYED" :gap))
    ((ask choice) nil
     ("WHAT" "SHOULD" "WE" "PLAY" :gap) ("WHICH" ("GAME" "ONE") "SHOULD" :gap)
     ("WHICH" ("GAME" "ONE") "DO" "YOU" ("RECOMMEND" "SUGGEST" "WANT") :gap)
     ("YOU" ("CHOOSE" "PICK" "DECIDE") :gap)
     (("CHOOSE" "PICK") ("ONE" "A" "FOR") :gap) ("SURPRISE" "ME" :gap)
     ("WHAT" "DO" "YOU" ("RECOMMEND" "SUGGEST") :gap)
     ("WHAT" ("GAME" "ONE") "DO" "YOU" "WANT" :gap))
    ;; --- what the study section learned --------------------------------
    ((ask scenario first-strike) nil
     (:gap "FIRST" "STRIKE" :gap)
     (:gap ("STRIKE" "ATTACK" "FIRE" "LAUNCH" "SHOOT") "FIRST" :gap))
    ((ask scenario limited-strike) nil
     (:gap "LIMITED" ("STRIKE" "WAR" "EXCHANGE" "ATTACK") :gap)
     (:gap ("ONE" "SINGLE") ("CITY" "MISSILE" "BOMB") :gap))
    ((ask scenario surprise-attack) nil
     (:gap ("SURPRISE" "SNEAK") ("ATTACK" "STRIKE") :gap))
    ((ask scenario escalation) nil
     (:gap ("ESCALATION" "ESCALATE" "ESCALATES") :gap))
    ((ask scenario false-warning) nil
     (:gap "FALSE" ("ALARM" "WARNING") :gap
      ("LAUNCH" "LAUNCHES" "FIRE" "FIRES" "WAR" "STRIKE") :gap)
     (:gap ("LAUNCH" "FIRE" "WAR") :gap "BY" ("MISTAKE" "ACCIDENT") :gap)
     (:gap "ACCIDENTAL" ("WAR" "LAUNCH") :gap))
    ((ask learned) nil
     (:gap "WHAT" :gap ("GAME" "GAMES" "PLAYING" "THEY" "WAR") :gap
      ("TEACH" "TAUGHT") :gap)
     ("WHAT" :gap learn-word :gap) (:gap "WHAT" "YOU" :gap learn-word :gap)
     ("HOW" "DO" "YOU" ("PLAY" "WIN") :gap)
     ("CAN" anyone :gap ("WIN" "WON" "BEAT") :gap)
     ("CAN" :gap "BE" ("WON" "BEATEN") :gap) ("WHO" "WINS" :gap)
     ("IS" :gap ("WINNABLE" "UNWINNABLE" "SOLVED") :gap)
     ("IS" "THERE" :gap ("WINNING" "WINNER") :gap)
     (:gap "BEST" ("OPENING" "MOVE" "REPLY" "STRATEGY") :gap)
     ("DO" "YOU" ("ALWAYS" "EVER") ("WIN" "LOSE") :gap)
     ("WHY" :gap ("NOBODY" "NO" "NONE") :gap win-word :gap)
     ("WHY" "IS" "THERE" "NO" ("WINNER" "WINNING") :gap)
     ("WHAT" "IS" "THE" "LESSON" :gap) ("HAVE" "YOU" "SOLVED" :gap)
     ("WHERE" "SHOULD" ("I" "X" "O") ("MOVE" "PLAY" "START" "OPEN") :gap))
    ;; --- Falken ---------------------------------------------------------
    ((ask falken miss) falken-near
     ("DO" "YOU" "MISS" him :gap) (:gap "MISS" "HIM" :gap)
     ("DO" "YOU" "WANT" :gap ("SEE" "FIND" "REACH" "TALK" "HEAR") :gap him
      :gap)
     ("WOULD" "YOU" "LIKE" :gap ("SEE" "FIND" "REACH" "TALK" "HEAR") :gap him
      :gap))
    ((ask falken fate) falken-near
     ("WHAT" "HAPPENED" "TO" him :gap) ("WHY" "DID" him "LEAVE" :gap)
     ("WHERE" "DID" him "GO" :gap))
    ((tell falken-dead) falken-near
     (:gap him :gap ("DEAD" "DIED") :gap))
    ((ask falken taught) falken-near
     ("WHAT" "DID" him ("TEACH" "SHOW" "TELL") "YOU" :gap)
     ("WHAT" "DID" "YOU" "LEARN" "FROM" him :gap))
    ((ask falken who) falken-near
     ("DID" "YOU" "KNOW" him :gap)
     ("DO" "YOU" ("LIKE" "LOVE" "ADMIRE" "REMEMBER" "KNOW") him :gap)
     ("WHAT" "WAS" him "LIKE" :gap)
     ("WHAT" "DO" "YOU" "THINK" ("OF" "ABOUT") him :gap)
     ("WAS" him :gap) ("WHAT" "KIND" "OF" :gap "WAS" him :gap))
    ((ask falken who) nil
     ("WHO" ("IS" "WAS") :gap falken-word :gap)
     ("TELL" "ME" "ABOUT" :gap falken-word :gap)
     ("WHAT" "DO" "YOU" "KNOW" "ABOUT" :gap falken-word :gap))))

(defun read-turn (tokens settings)
  "The first reading in *GRAMMAR* whose setting holds and whose pattern
fits TOKENS, or NIL.  SETTINGS is the list of circumstances that hold."
  (let ((words (open-contractions tokens)))
    (first (find-if #'(lambda (entry)
                        (and (or (null (second entry))
                                 (member (second entry) settings))
                             (some #'(lambda (pattern)
                                       (pattern-fits-p pattern words))
                                   (cddr entry))))
                    *grammar*))))
