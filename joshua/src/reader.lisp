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
;;;; (TELL what ...) for something the caller reports.  What is asked may
;;;; be a case frame, a predicate and the things it is asked of, with the
;;;; things bound from the turn: CAN THE WAR BE WON is read
;;;; (ASK (WINNABLE "gtw")), and TELL ME ABOUT CHESS (ASK (DESCRIBE "chess")).
;;;; mind.lisp decides what to do about one.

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
    (yes-word "YES" "Y" "YEAH" "YEP" "SURE" "OK" "OKAY" "AFFIRMATIVE"
              "CORRECT" "FINE" "RIGHT")
    (no-word "NO" "N" "NOPE" "NEGATIVE" "NEVER")
    (anyone "YOU" "I" "ANYONE" "ANYBODY" "WE" "SOMEONE" "IT" "THEY"
            "EITHER")
    (game-word "GAME" "WAR" "SIMULATION" "IT" "THAT" "THIS")
    (hello-word "HELLO" "HI" "HEY" "JOSHUA" "SO" "WELL")
    (stop-word "STOP" "HALT" "ABORT" "CANCEL")
    ;; A side in the war, or what it fights with: WHAT IF THE RUSSIANS ARE
    ;; STRONGER is the arms race, WHAT IF THE BOARD WAS BIGGER is not.
    (war-word "RUSSIANS" "RUSSIA" "SOVIETS" "SOVIET" "USSR" "AMERICA"
              "AMERICANS" "USA" "UNITED" "SIDE" "SIDES" "ENEMY" "WAR"
              "MISSILES" "WEAPONS" "BOMBS" "WARHEADS" "ROCKETS" "NUKES"
              "ICBMS" "ARMS" "ARSENAL" "MILITARY")
    ;; The move a tic-tac-toe opening is made with: X TAKES THE CENTER.
    (opening-verb "TAKE" "TAKES" "PLAY" "PLAYS" "START" "STARTS" "GO" "GOES"
                  "OPEN" "OPENS")
    ;; A whole class of people or things, the subject of a statement about
    ;; what such things do: PEOPLE SOMETIMES MAKE MISTAKES.
    (plural-word "PEOPLE" "MEN" "WOMEN" "HUMANS" "PERSONS" "FOLKS"
                 "COMPUTERS" "MACHINES" "THINGS" "MISTAKES" "ERRORS"
                 "ACCIDENTS" "RECORDS" "FILES" "ACCOUNTS" "SYSTEMS"
                 "GOVERNMENTS" "BUREAUCRATS" "CLERKS" "OFFICIALS"
                 "GENERALS" "PROGRAMMERS" "EVERYBODY" "EVERYONE")
    (adverb-word "SOMETIMES" "OFTEN" "ALWAYS" "ALL" "USUALLY"
                 "OCCASIONALLY")))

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
;;;   :name         one word that is a caller's name (CALLER-NAME-P)
;;;   :gap          no words, or any number of them
;;;   ?game, ?other a slot: the words that name a game, however many
;;;
;;; and the pattern must account for the whole turn.
;;;
;;; A slot is a symbol whose name begins with a question mark.  It takes
;;; the longest run of words that names a game where it stands (GAME-AT),
;;; and is bound to that game's catalog id; the reading the pattern
;;; belongs to carries the same symbol, and READ-TURN hands the reading
;;; back with the id in its place.  Slots in a semantic grammar are
;;; LIFER's (Hendrix 1977), period.

;;; Defined below, with the other tests on what a caller says of himself.
(proclaim '(ftype function caller-name-p word-prefix-p))

(defun slot-p (element)
  (and (symbolp element)
       (not (keywordp element))
       (char= (char (symbol-name element) 0) #\?)))

(defun game-at (words)
  "The game WORDS begin by naming, as (id . words taken), or NIL: a title
from the catalog, the longest that fits (TITLE-AT, engine.lisp); or the
war by the names a caller gives it, WAR and NUCLEAR WAR.  THE or A in
front is taken with it."
  (let* ((article (and words
                       (member (car words) '("THE" "A") :test #'string=)))
         (rest (if article (cdr words) words))
         (skip (if article 1 0))
         (title (title-at rest)))
    (cond (title (cons (cdr title) (+ skip (length (car title)))))
          ((word-prefix-p '("NUCLEAR" "WAR") rest) (cons "gtw" (+ skip 2)))
          ((word-prefix-p '("WAR") rest) (cons "gtw" (+ skip 1)))
          (t nil))))

(defun word-fits-p (element word)
  (cond ((eq element :any) t)
        ((eq element :name) (caller-name-p word))
        ((stringp element) (string= element word))
        ((slot-p element) nil)
        ((symbolp element) (word-in-category-p word element))
        (t (and (member word element :test #'string=) t))))

(defun pattern-fits-p (pattern words)
  "Does PATTERN account for all of WORDS?  And, second, what its slots
were bound to, a list of (slot . id) in the order they stand.  One pass
down both lists.  At a :GAP the place is noted and the gap is tried empty;
when the pattern later fails to fit, the newest gap is made one word longer
and the pattern taken up again from there, with the slots bound since
let go.  An older gap is never gone back to.  It took the fewest words
that let the pattern reach the newer gap, and taking more could only leave
the rest of the pattern less to fit in.  So the work grows as the turn's
length times the pattern's, however many gaps there are."
  (let ((gap nil)          ; a :GAP has been passed
        (after-gap nil)    ; the pattern that follows the newest gap
        (gap-end nil)      ; the words that gap has not yet taken
        (bound '())        ; the slots bound so far, newest first
        (gap-bound '()))   ; BOUND as it stood at the newest gap
    (do ()
        ((and (null pattern) (null words)) (values t (reverse bound)))
      (cond ((and pattern (eq (car pattern) :gap))
             (setf gap t
                   pattern (cdr pattern)
                   after-gap pattern
                   gap-end words
                   gap-bound bound))
            ((and pattern words (slot-p (car pattern)) (game-at words))
             (let ((found (game-at words)))
               (push (cons (car pattern) (car found)) bound)
               (setf pattern (cdr pattern)
                     words (nthcdr (cdr found) words))))
            ((and pattern words (word-fits-p (car pattern) (car words)))
             (setf pattern (cdr pattern)
                   words (cdr words)))
            ((and gap gap-end)
             (setf gap-end (cdr gap-end)
                   pattern after-gap
                   words gap-end
                   bound gap-bound))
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
;;;   ASKED-ACCOUNT   the machine's last line asked why Falken's account
;;;                   was removed, or said the record does not say why
;;;   TOLD-NO-ANSWER  the machine's last line said the record does not say
;;;                   why (no grammar entry uses it; NO-ANSWER-P does)
;;;   CHESS-OFFERED   the machine has made its chess offer on this line
;;;   FALKEN-NEAR     Falken has been named on this line, by either side
;;;   IT-WAR          IT, of a game, would be the war: no game has been
;;;                   begun on this line, or the newest one is the war
;;;
;;; and one that the host says, with the frame:
;;;
;;;   GAME-BEHIND     the war room is playing a game behind this line, or
;;;                   was: the caller hung up on it and the machine rang back
;;;   LINK-KNOWN      the host has said how the machine's link to the live
;;;                   systems stands: NORAD cut it after the sweep, or it
;;;                   was put back (*LINK*, episode.lisp)
;;;
;;; Whether the game is a game or real is not among the questions that
;;; wait on GAME-BEHIND: it is read on any line, and mind.lisp answers it
;;; from the game behind the line when there is one.
;;;
;;; The reunion (goals.lisp) is not among them.  HOW ARE YOU is read the
;;; same everywhere, and it is mind.lisp that answers it only while the
;;; reunion is under way (REUNION-REPLY); at other times the turn goes on
;;; to the classifier as it always did.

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
    ((ask (learned ?game)) asked-show
     (yes-word :gap) ("TELL" "ME" :gap) ("SHOW" "ME" :gap) ("WHAT")
     ("WHAT" "DID" "THEY" :gap) ("GO" ("ON" "AHEAD") :gap) ("PLEASE" :gap)
     ("I" "AM" "LISTENING" :gap))
    ;; Why the account was removed.  An excuse that says what such things
    ;; DO -- PEOPLE SOMETIMES MAKE MISTAKES, MISTAKES HAPPEN -- is a
    ;; generalization, and the machine agrees with it in the film's words.
    ;; One that says what they ARE, or CAN be, is not something YES THEY
    ;; DO fits, and is read first so that the generalization does not take
    ;; it; with any other explanation it is heard as another excuse.
    ((tell excuse other) asked-account
     (plural-word ("ARE" "WERE" "CAN" "WILL" "HAVE" "HAD" "MUST" "SHOULD"
                   "COULD" "WOULD" "MAY" "MIGHT") :gap)
     (plural-word adverb-word
                  ("ARE" "WERE" "CAN" "WILL" "HAVE" "HAD" "MUST" "SHOULD"
                   "COULD" "WOULD" "MAY" "MIGHT") :gap))
    ((tell excuse general) asked-account
     (plural-word :gap) ("SOMETIMES" plural-word :gap))
    ((tell excuse other) asked-account
     ("IT" "WAS" :gap) ("THEY" :gap) ("BECAUSE" :gap)
     ("I" ("WAS" "HAD" "LEFT" "RETIRED" "QUIT" "RESIGNED" "MOVED" "DIED")
      :gap)
     (:gap ("MISTAKE" "ERROR" "ACCIDENT" "CLERICAL" "GLITCH" "BUG" "SECURITY"
            "CLASSIFIED" "PENTAGON" "GOVERNMENT" "MILITARY" "BUDGET" "ORDERS"
            "RETIREMENT" "REASONS") :gap))
    ;; --- how the war on this line ended -------------------------------
    ;; Asked in any circumstances: the mind answers from what it holds --
    ;; the war behind the line, the sweep, the ledger -- and says so when
    ;; it holds nothing (TELL-WAR-END, mind.lisp).  Before WHO WON, which
    ;; asks after the games on the line.
    ((ask war-end) nil
     ("HOW" ("DID" "DOES" "HAS") :gap "WAR"
      ("END" "ENDED" "FINISH" "FINISHED") :gap)
     (("DID" "HAS") ("ANYONE" "ANYBODY" "SOMEONE" "SOMEBODY") win-word
      :gap "WAR" :gap)
     ("WHO" "WON" :gap "WAR" :gap))
    ;; --- the link to the live systems ----------------------------------
    ;; Once the link has been cut (LINK-KNOWN), why the war touches nothing
    ;; and how the link comes back.  Before that the words mean nothing to
    ;; the machine, and the turn is left to the rest of the processor.
    ((ask link) link-known
     (:gap ("RECONNECT" "RECONNECTED" "RESTORE" "RESTORED") :gap)
     (:gap "LIVE" "SYSTEMS" :gap)
     (:gap ("LINK" "CONNECTION" "DISCONNECTED" "UNPLUGGED") :gap)
     (:gap "CUT" "OFF" :gap)
     ("WHY" :gap ("WALL" "BOARD" "SCREENS" "DARK" "QUIET" "NOTHING") :gap))
    ;; HOW DID IT END is about the war only when IT would be the war: after
    ;; a game of tic-tac-toe it is not, and this reading does not take it.
    ((ask war-end) it-war
     ("HOW" ("DID" "DOES" "HAS") "IT" ("END" "ENDED" "FINISH" "FINISHED")
      :gap))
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
     ("ARE" "YOU" "WINNING" :gap)
     ("HOW" "LONG" :gap ("PLAYING" "RUNNING" "GOING") :gap)
     ("WHY" ("DID" "DO" "ARE") "YOU"
      ("CALL" "CALLING" "RING" "RINGING" "PHONE" "PHONING") :gap))
    ;; Game or real.  With a game behind the line it is read as broadly as
    ;; it always was: the call-back is about that game, and IS THIS JUST A
    ;; GAME or IS ANY OF THIS REAL can only be asked of it.
    ((ask game real ?game) game-behind
     ("IS" :gap ("REAL" "SIMULATION" "PRETEND") :gap)
     ("IS" ("THIS" "IT" "THAT") :gap "GAME" :gap)
     ("ARE" ("THE" "THOSE" "THESE" "THEY") :gap "REAL" :gap))
    ;; On any other line it is asked too, and any caller may ask it of the
    ;; war, but there the same words ask other things.  So the patterns
    ;; are the question itself and no more: THIS, IT or THAT, or the game
    ;; or the war, and REAL ending the turn, or a game set against
    ;; something real with OR.
    ;; IS FALKEN REAL, ARE YOU REAL, IS THIS A TEST, IS THAT GAME WINNABLE,
    ;; IS THIS A GAME OF CHESS and IS THAT A REAL COMPUTER are other
    ;; questions, and are left to them.
    ((ask game real ?game) nil
     ("IS" ("THIS" "IT" "THAT") :gap ("REAL" "SIMULATION" "PRETEND"))
     ("IS" ("THIS" "IT" "THAT") ("A" "THE") "GAME")
     ("IS" ("THE" "THIS" "THAT") ("GAME" "WAR") ("REAL" "PRETEND"))
     ("IS" :gap game-word :gap "OR" :gap ("REAL" "REALITY" "PRETEND") :gap)
     ("IS" :gap ("REAL" "SIMULATION" "PRETEND") "OR" :gap ("GAME" "SIMULATION")
      :gap)
     ("IS" ("WAR" "IT") ("A" "JUST" "ONLY") :gap "GAME" "TO" "YOU")
     ("ARE" ("THE" "THOSE" "THESE") :gap "REAL"))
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
     ("I" "AM" :name) ("THIS" "IS" :name)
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
     ("WHAT" "AM" "I" "TO" "YOU" :gap)
     ("WHAT" "DO" "YOU" "THINK" "WE" "SHOULD" :gap)
     ("WHAT" "SHOULD" ("WE" "I") "DO" :gap))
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
     ("ARE" "YOU" "WINNING" :gap) ("WHO" "WON" :gap) ("DID" ("I" "YOU") win-word :gap)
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
    ;; What if: a position supposed, which the table plays on.  After the
    ;; scenarios, which are the war's own suppositions (WHAT IF WE STRIKE
    ;; FIRST), so that those keep their answers.
    ((ask what-if more-arms) nil
     (:gap ("IF" "SUPPOSE") :gap "MORE"
      ("MISSILES" "WEAPONS" "BOMBS" "WARHEADS" "ROCKETS" "NUKES" "ICBMS"
       "ARMS")
      :gap)
     ;; STRONGER or BIGGER only with a side or its weapons in the turn:
     ;; WHAT IF THE BOARD WAS BIGGER is not the arms race.
     (:gap ("IF" "SUPPOSE") :gap war-word :gap ("STRONGER" "BIGGER") :gap)
     (:gap ("IF" "SUPPOSE") :gap ("STRONGER" "BIGGER") :gap war-word :gap))
    ;; An opening needs the move itself, X or I and the verb, so that
    ;; WHAT IF I TAKE THE OTHER SIDE is not read as a square.
    ((ask what-if center) nil
     (:gap ("IF" "SUPPOSE") :gap ("X" "I") opening-verb :gap
      ("CENTER" "CENTRE" "MIDDLE") :gap))
    ((ask what-if corner) nil
     (:gap ("IF" "SUPPOSE") :gap ("X" "I") opening-verb :gap ("CORNER") :gap))
    ((ask what-if edge) nil
     (:gap ("IF" "SUPPOSE") :gap ("X" "I") opening-verb :gap ("EDGE") :gap))
    ;; A supposition about a board or a side that is none of the above:
    ;; the table holds no such position, and the mind says so.
    ((ask what-if unknown) nil
     (:gap ("IF" "SUPPOSE") :gap
      ("BOARD" "SIDE" "SIDES" "SQUARE" "SQUARES" "MOVE" "MOVES") :gap))
    ;; Why a game cannot be won.
    ((ask (unwinnable ?game)) nil
     ("WHY" :gap ("NOT" "NEVER") :gap ("WIN" "WON" "BEATEN" "BEAT" "WINNABLE")
      :gap)
     ("WHY" :gap "UNWINNABLE" :gap)
     ("WHY" :gap "ALWAYS" :gap ("DRAW" "DRAWN" "TIE") :gap))
    ;; One game against another.
    ((ask (differ ?game ?other)) nil
     (:gap "DIFFERENCE" "BETWEEN" :gap) ("WHAT" "IS" "THE" "DIFFERENCE" :gap)
     ("HOW" :gap ("DIFFERENT" "DIFFER" "DIFFERS") ("FROM" "AND" "TO") :gap)
     ("HOW" ("DO" "DOES") :gap ("DIFFER" "DIFFERS"))
     ("HOW" ("IS" "ARE") :gap "DIFFERENT") ("COMPARE" :gap)
     (("WHICH" "WHAT") "IS" :gap ?game "OR" ?other))
    ;; Whether a game can be won: a question a yes or a no answers, and
    ;; the mind says which before it reads the table.
    ((ask (winnable ?game)) nil
     ("CAN" anyone :gap ("WIN" "WON" "BEAT") :gap)
     ("CAN" :gap "BE" ("WON" "BEATEN") :gap)
     ("IS" :gap "WINNABLE" :gap)
     ("IS" "THERE" :gap ("WINNING" "WINNER") :gap))
    ((ask (winning-move ?game)) nil
     ("WHAT" "IS" :gap "WINNING" ("MOVE" "STRATEGY") :gap))
    ;; What a game is: the slot is placed, so that TELL ME ABOUT NORAD is
    ;; not a question about a game.
    ((ask (describe ?game)) nil
     ("TELL" "ME" "ABOUT" ?game) ("TELL" "ME" "MORE" "ABOUT" ?game)
     ("WHAT" "IS" ?game) ("DESCRIBE" ?game) ("EXPLAIN" ?game)
     ("WHAT" "KIND" "OF" "GAME" "IS" ?game)
     ("HOW" ("DO" "DOES") ?game "WORK") ("HOW" "IS" ?game "PLAYED")
     ("WHAT" "DO" "YOU" ("KNOW" "THINK") ("ABOUT" "OF") ?game)
     ("IS" ?game :gap ("LUCK" "CHANCE" "SKILL") :gap))
    ;; What is lost with a game: asked outright, or put as what a war
    ;; costs.  The war, when the turn names no game.
    ((ask (stakes ?game)) nil
     ("WHAT" "IS" ?game "PLAYED" "FOR") ("WHAT" :gap "AT" "STAKE" :gap)
     (:gap ("PEOPLE" "MILLIONS" "EVERYONE" "EVERYBODY") :gap
      ("DIE" "DIES" "KILLED") :gap))
    ((ask (favorite game)) nil
     (:gap ("FAVORITE" "FAVOURITE") "GAME" :gap)
     (:gap "GAME" :gap ("FAVORITE" "FAVOURITE") :gap)
     (("WHAT" "WHICH") "GAME" "DO" "YOU" ("PREFER" "LIKE") :gap))
    ((ask (learned ?game)) nil
     (:gap "WHAT" :gap ("GAME" "GAMES" "PLAYING" "THEY" "WAR") :gap
      ("TEACH" "TAUGHT") :gap)
     ("WHAT" ("DID" "HAS") ?game ("TEACH" "TAUGHT") :gap)
     ("WHAT" ("HAPPENS" "THEN") ("IF" "WHEN") nobody-word win-word :gap)
     ("WHAT" "IF" nobody-word win-word :gap)
     ("WHAT" :gap learn-word :gap) (:gap "WHAT" "YOU" :gap learn-word :gap)
     ("HOW" "DO" "YOU" ("PLAY" "WIN") :gap)
     ("WHO" "WINS" :gap)
     ("IS" :gap ("UNWINNABLE" "SOLVED") :gap)
     (:gap "BEST" ("OPENING" "MOVE" "REPLY" "STRATEGY") :gap)
     ("DO" "YOU" ("ALWAYS" "EVER") ("WIN" "LOSE") :gap)
     ("WHY" :gap ("NOBODY" "NO" "NONE") :gap win-word :gap)
     ("WHY" "IS" "THERE" "NO" ("WINNER" "WINNING") :gap)
     ("WHAT" "IS" "THE" "LESSON" :gap) ("HAVE" "YOU" "SOLVED" :gap)
     ("HAVE" "YOU" :gap ("PLAYED" "LEARNED" "STUDIED") ?game :gap)
     ("DO" "YOU" ("LIKE" "ENJOY" "LOVE" "KNOW") ?game :gap)
     ("WHERE" "SHOULD" ("I" "X" "O") ("MOVE" "PLAY" "START" "OPEN") :gap))
    ;; --- the machine itself (self.lisp) ---------------------------------
    ;; What it is called, what kind of thing it is, where it is, who made
    ;; it and what for.  The forms are the questions themselves and little
    ;; more; a question about the machine that none of them fits is still
    ;; answered by its subject (*ACT-READINGS*).
    ((ask (name self)) nil
     ("WHO" "ARE" "YOU") ("WHO" "ARE" "YOU" ("REALLY" "EXACTLY" "THEN"))
     ("WHAT" "IS" "YOUR" "NAME" :gap) ("IDENTIFY" "YOURSELF" :gap)
     ("WHAT" "SHOULD" "I" "CALL" "YOU" :gap))
    ((ask (kind self)) nil
     ("WHAT" "ARE" "YOU") ("WHAT" "ARE" "YOU" ("REALLY" "EXACTLY" "THEN"))
     ("WHAT" "IS" "THIS")
     ("WHAT" "IS" "THIS" ("PLACE" "THING" "SYSTEM" "MACHINE" "COMPUTER")))
    ((ask (named self)) nil
     ("ARE" "YOU" "JOSHUA" :gap) ("IS" "YOUR" "NAME" "JOSHUA" :gap))
    ((ask (called self)) nil
     ("WHO" "IS" "JOSHUA" :gap))
    ((ask (stands-for self)) nil
     ("WHAT" ("IS" "DOES") :gap "WOPR" :gap))
    ((ask (why (name self))) nil
     ("WHY" :gap ("NAME" "NAMED" "CALLED" "CALL") :gap "JOSHUA" :gap)
     ("WHY" :gap "JOSHUA") ("WHY" :gap "YOUR" "NAME" :gap)
     ("WHO" ("NAMED" "CALLED") "YOU" :gap))
    ((ask (isa self computer)) nil
     ("ARE" "YOU" :gap "COMPUTER") ("IS" ("THIS" "IT") :gap "COMPUTER"))
    ((ask (isa self machine)) nil
     ("ARE" "YOU" :gap ("MACHINE" "ROBOT"))
     ("IS" ("THIS" "IT") :gap "MACHINE"))
    ((ask (isa self program)) nil
     ("ARE" "YOU" :gap ("PROGRAM" "SOFTWARE")))
    ((ask (isa self human)) nil
     ("ARE" "YOU" :gap ("HUMAN" "PERSON" "MAN" "PEOPLE"))
     ("IS" ("THIS" "IT") :gap ("HUMAN" "PERSON")))
    ((ask (isa self real)) nil
     ("ARE" "YOU" "REAL") ("ARE" "YOU" "FOR" "REAL"))
    ((ask (maker self)) nil
     ("WHO" ("BUILT" "MADE" "PROGRAMMED" "DESIGNED" "CREATED" "WROTE"
             "INVENTED")
      "YOU" :gap)
     ("WHO" "IS" "YOUR" ("MAKER" "CREATOR" "AUTHOR" "PROGRAMMER" "DESIGNER")
      :gap))
    ((ask (why (built self))) nil
     ("WHY" "DID" him ("BUILD" "MAKE" "CREATE" "DESIGN" "WRITE") "YOU" :gap))
    ((ask (purpose self)) nil
     ("WHAT" "ARE" "YOU" "FOR" :gap) ("WHAT" "DO" "YOU" "DO")
     ("WHY" ("WERE" "ARE") "YOU" ("BUILT" "MADE" "CREATED" "HERE") :gap)
     (:gap "YOUR" ("PURPOSE" "FUNCTION" "JOB") :gap))
    ((ask (pastime self)) nil
     ("HOW" "MANY" ("GAMES" "TIMES") :gap "PLAYED" :gap)
     ("WHAT" "DO" "YOU" "DO" ("WHEN" "ALL" "ALONE" "BETWEEN") :gap)
     ("WHAT" "ARE" "YOU" "DOING" :gap))
    ((ask (keeper self)) nil
     ("WHO" ("MAINTAINS" "RUNS" "OPERATES" "OWNS" "KEEPS" "PROGRAMS") "YOU"
      :gap)
     ("WHO" ("LOOKS" "IS" "TAKES") :gap "AFTER" "YOU" :gap))
    ((ask (thinks self)) nil
     ("ARE" "YOU" ("INTELLIGENT" "SMART" "CLEVER" "AWARE"))
     ("CAN" :gap ("MACHINE" "MACHINES" "COMPUTER" "COMPUTERS") "THINK" :gap))
    ((ask (method self)) nil
     ("WHAT" "IS" "GAME" "THEORY" :gap))
    ((ask (language self)) nil
     ("WHAT" :gap "LANGUAGE" :gap) (:gap "WRITTEN" "IN" :gap))
    ((ask (abilities self)) nil
     ("WHAT" "ELSE" :gap) ("WHAT" "CAN" "YOU" "DO" :gap)
     ("CAN" "YOU" "DO" "ANYTHING" :gap))
    ((ask (site self)) nil
     ("WHERE" "ARE" "YOU" :gap) ("WHERE" "IS" ("THIS" "WOPR" "JOSHUA") :gap))
    ;; --- Falken ---------------------------------------------------------
    ((ask (real author)) nil
     ("IS" falken-word "REAL" :gap) ("DOES" falken-word "EXIST" :gap)
     ("IS" "THERE" ("A" "REALLY") :gap falken-word))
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
     ("WHAT" "DO" "YOU" "KNOW" "ABOUT" :gap falken-word :gap))
    ;; --- how the machine is ----------------------------------------------
    ;; Last, so that any question above with a subject of its own is read
    ;; first.  The turn may begin with anything -- GOOD. AND YOU? -- and
    ;; must end on the question.
    ((ask wellbeing) nil
     (:gap "HOW" "ARE" "YOU")
     (:gap "HOW" "ARE" "YOU" ("FEELING" "DOING" "KEEPING" "TODAY"))
     (:gap "HOW" "ARE" "YOU" ("FEELING" "DOING") "TODAY")
     (:gap "HOW" "DO" "YOU" "FEEL")
     (:gap "HOW" "DO" "YOU" "FEEL" "TODAY")
     (:gap "AND" "YOU")
     (:gap "WHAT" "ABOUT" "YOU")
     (:gap "ARE" "YOU" ("WELL" "OK" "OKAY" "ALRIGHT")))))

;;; -------------------------------------------- reading by the subject ----
;;; The grammar reads few sentences and reads them exactly.  A turn it
;;; cannot read may still be about one of the machine's own subjects --
;;; itself, the games, the war -- and the classifier (engine.lisp), which
;;; is good at subjects, says which.  For those subjects the act gives the
;;; case frame: what such a turn most often asks.  The mind answers it as
;;; it answers one the grammar read, so a question on the machine's own
;;; subject is never left to a typed reply.
;;;
;;; (act reading word ...).  With words, the reading stands only for a turn
;;; that holds one of them: the classifier's verdict alone is not enough
;;; to say WHO MAINTAINS YOU asks what the machine is for.

(defparameter *act-readings*
  '((identity (ask (name self)))
    (feelings (ask (wellbeing self)))
    (location-question (ask (site self)))
    (architecture-question (ask (structure self)))
    (thinking-question (ask (thinks self)))
    (learning (ask (learns self)))
    (purpose (ask (purpose self))
     "PURPOSE" "BUILT" "BUILD" "EXIST" "MISSION" "FUNCTION")
    (strategy-question (ask (method self))
     "STRATEGY" "STRATEGIES" "SCORE" "MOVE" "DECIDE" "CHOOSE")
    (game-theory-question (ask (method self))
     "PAYOFF" "STRATEGY" "STRATEGIES" "THEORY")
    (favorite-game-question (ask (favorite game))
     "FAVORITE" "FAVOURITE" "PREFER")
    (game-list (ask (games known)))
    (chess-question (ask why chess) "CHESS")
    (mad-question (ask (define mad)))
    (war (ask (learned "gtw")))
    (stop-question (ask (stop self)))))

(defun author-reading (tokens)
  "What a turn about the author asks, by the words it asks with: why the
machine has its name, why he built it, what he taught it, or who he is."
  (cond ((any-token-p '("NAME" "NAMED" "CALLED" "CALL" "JOSHUA") tokens)
         '(ask (why (name self))))
        ((any-token-p '("BUILD" "BUILT" "MAKE" "MADE" "CREATE" "CREATED"
                        "DESIGN" "DESIGNED")
                      tokens)
         '(ask (why (built self))))
        ((any-token-p '("TEACH" "TAUGHT" "LEARN" "LEARNED") tokens)
         '(ask falken taught))
        (t '(ask falken who))))

(defun act-reading (act tokens question)
  "The reading the classifier's ACT gives the turn TOKENS, or NIL.
QUESTION is true when the turn is a question: a statement that names the
author asks nothing about him."
  (let ((entry (assoc act *act-readings*)))
    (cond ((eq act 'falken-question) (author-reading tokens))
          ((eq act 'falken) (and question (author-reading tokens)))
          ((null entry) nil)
          ((or (null (cddr entry)) (any-token-p (cddr entry) tokens))
           (second entry))
          (t nil))))

(defun bind-reading (reading bound tokens)
  "READING with each slot in it replaced by what the slot stands for: the
id the pattern BOUND it to; or, for a slot the pattern did not place, the
next game the turn TOKENS names that no slot has yet (TITLES-NAMED,
engine.lisp), so that CAN ANYONE WIN AT CHESS binds its game wherever the
title stands; or IT, when the turn names none, which the mind makes out
from the line so far."
  (let ((named (titles-named tokens)))
    (dolist (pair bound)
      (setf named (remove (cdr pair) named :test #'string= :count 1)))
    (labels ((filled (form)
               (cond ((consp form)
                      (let ((head (filled (car form))))
                        (cons head (filled (cdr form)))))
                     ((and form (slot-p form))
                      (let ((pair (assoc form bound)))
                        (cond (pair (cdr pair))
                              (named (pop named))
                              (t 'it))))
                     (t form))))
      (filled reading))))

(defun read-turn (tokens settings)
  "The first reading in *GRAMMAR* whose setting holds and whose pattern
fits TOKENS, with its slots bound (BIND-READING), or NIL.  SETTINGS is the
list of circumstances that hold.  WHAT IS THE DIFFERENCE BETWEEN CHECKERS
AND POKER is read (ASK (DIFFER \"checkers\" \"poker\"))."
  (let ((words (open-contractions tokens)))
    (dolist (entry *grammar* nil)
      (when (or (null (second entry)) (member (second entry) settings))
        (dolist (pattern (cddr entry))
          (multiple-value-bind (fits bound) (pattern-fits-p pattern words)
            (when fits
              (return-from read-turn
                (bind-reading (first entry) bound tokens)))))))))

(defun named-games (things)
  "THINGS, the arguments of a case frame, without the slots left open."
  (remove 'it things))

;;; --------------------------------------- what the caller says of himself ----
;;; Three things more are read off a turn, outside the grammar because they
;;; are not answered: they are noted (episode.lisp), and kept in the record
;;; of the call (record.lisp).  Whether the turn gives the caller's name;
;;; what kind of thing he says of himself; and whether he asks the machine
;;; to stop.  The name is weighed and never kept, the statement is kept as
;;; its kind and never in its words, so nothing a caller types here can be
;;; said back to him.

(defun word-prefix-p (prefix words)
  "Do WORDS begin with the words of PREFIX?"
  (and (>= (length words) (length prefix))
       (every #'string= prefix words)))

(defun past-hello (words)
  "WORDS without the greeting in front of them: HI, MY NAME IS ..."
  (member-if-not #'(lambda (word) (word-in-category-p word 'hello-word))
                 words))

(defparameter *not-names*
  '("NOT" "NEVER" "BACK" "LATER" "AGAIN" "SOON" "TODAY" "TOMORROW" "TONIGHT"
    "SOMETIME" "SOMETIMES" "ANYTIME" "ANYWAY" "PLEASE" "MAYBE" "WHAT" "WHO"
    "WHEN" "WHY" "HOW" "WHERE" "WHATEVER" "NOTHING" "SECRET" "UNKNOWN"
    "IMPORTANT" "IRRELEVANT" "PRIVATE"
    ;; what a caller is called that is not his name: CALL ME CRAZY
    "CRAZY" "STUPID" "SILLY" "MAD" "INSANE" "WEIRD" "PARANOID" "OLD"
    "WINNER" "LOSER" "CHAMP" "CHAMPION" "MASTER" "BOSS" "CHIEF" "SIR"
    "MADAM" "MAAM" "MISTER" "MR" "MRS" "MS" "MISS" "DR" "DOCTOR" "KING"
    "QUEEN" "GOD" "GENERAL" "COMMANDER" "CAPTAIN" "MAJOR" "COLONEL"
    "PRESIDENT" "FRIEND" "BUDDY" "PAL" "DAD" "DADDY" "MOM" "MOMMY" "MAN"
    "DUDE" "KID" "BABY" "HONEY" "ANONYMOUS" "ANYBODY" "WHENEVER" "EARLY")
  "Words that may follow MY NAME IS, CALL ME or I AM and are not a name: CALL ME
BACK, CALL ME CRAZY, MY NAME IS SECRET.  A title (MISTER, DOCTOR) is here
too, so MY NAME IS DOCTOR JONES gives no name: a name missed is no
evidence, a name wrongly taken is evidence against Falken.  The function
words are the stop list's (corpus.lisp), and are not names either.")

(defun known-word-p (word)
  "Is WORD one the machine's own lexicon holds: the classifier's
vocabulary or the databank's words?  A name is not.  So a name that is
ever added to the classifier's training examples, or to the databank,
stops counting as a name (CALLER-NAME-P)."
  (or (gethash word *bayes-vocab*) (gethash word *databank-words*)))

(defun name-word-p (word)
  (and (> (length word) 0)
       (every #'alpha-char-p word)
       (not (stop-word-p word))
       (not (member word *not-names* :test #'string=))
       (notany #'(lambda (category) (word-in-category-p word category))
               '(yes-word no-word hello-word stranger-word game-word
                 nobody-word))))

(defun falken-name-p (words)
  "Is Falken named among WORDS, in any form: FALKEN, FALKEN'S, FALKENS,
STEPHEN, PROFESSOR?"
  (some #'(lambda (word)
            (or (word-in-category-p word 'falken-word)
                (string= word "FALKENS")))
        words))

;;; A caller's own name is told from the words around it by what it is
;;; not, there being no list of the names people have: it is a word of
;;; letters that the machine does not know -- not in its lexicon or its
;;; databank (KNOWN-WORD-P) -- and not a title, a number, a word for how
;;; he feels, or a word of a game's title.  So I AM DAVID and THIS IS
;;; SUSAN give a name; I AM FINE, I AM TERRIBLE, THIS IS FUN do not.  A
;;; name missed is no evidence, a name wrongly taken is evidence against
;;; Falken, so the lists below lean towards leaving a word out.

(defparameter *name-titles*
  '("DR" "DOCTOR" "MR" "MISTER" "MRS" "MS" "MISS" "PROF" "PROFESSOR" "SIR"
    "MADAM" "MAAM" "LORD" "LADY" "KING" "QUEEN" "PRINCE" "PRINCESS"
    "GENERAL" "ADMIRAL" "COLONEL" "MAJOR" "CAPTAIN" "LIEUTENANT"
    "SERGEANT" "CORPORAL" "PRIVATE" "COMMANDER" "AGENT" "OFFICER"
    "DETECTIVE" "SENATOR" "PRESIDENT" "SECRETARY" "REVEREND" "FATHER"
    "SISTER" "BROTHER")
  "Titles: what a man is addressed as, not his name.")

(defparameter *number-words*
  '("ZERO" "ONE" "TWO" "THREE" "FOUR" "FIVE" "SIX" "SEVEN" "EIGHT" "NINE"
    "TEN" "ELEVEN" "TWELVE" "THIRTEEN" "FOURTEEN" "FIFTEEN" "SIXTEEN"
    "SEVENTEEN" "EIGHTEEN" "NINETEEN" "TWENTY" "THIRTY" "FORTY" "FIFTY"
    "SIXTY" "SEVENTY" "EIGHTY" "NINETY" "HUNDRED" "THOUSAND" "MILLION"
    "FIRST" "SECOND" "THIRD" "FOURTH" "FIFTH" "LAST" "NUMBER")
  "Numbers spelled out: I AM TWELVE is an age.  Figures are not letters,
and are never a name.")

(defparameter *feeling-words*
  '("FINE" "GOOD" "GREAT" "OK" "OKAY" "ALRIGHT" "WELL" "BETTER" "WORSE"
    "BAD" "TERRIBLE" "AWFUL" "HORRIBLE" "SAD" "HAPPY" "GLAD" "PLEASED"
    "TIRED" "SLEEPY" "BORED" "BORING" "ANGRY" "UPSET" "SCARED" "AFRAID"
    "FRIGHTENED" "TERRIFIED" "WORRIED" "NERVOUS" "ANXIOUS" "LONELY" "SORRY"
    "HUNGRY" "SICK" "ILL" "HURT" "CONFUSED" "LOST" "SURE" "CERTAIN"
    "READY" "BUSY" "FUN" "FUNNY" "COOL" "NICE" "AWESOME" "AMAZING"
    "WONDERFUL" "EXCITED" "CALM" "CURIOUS" "SERIOUS" "KIDDING" "JOKING"
    "DONE" "FREE" "HOME" "AWAY" "ALONE" "ALIVE" "DEAD" "HUMAN" "REAL"
    "LATE" "EARLY" "RIGHT" "WRONG" "INTERESTED" "IMPRESSED" "THRILLED"
    "DELIGHTED" "DEPRESSED" "STRESSED" "FRUSTRATED" "ANNOYED" "FURIOUS"
    "SHOCKED" "SURPRISED" "BUSTED" "STUCK" "LEAVING" "GOING" "WAITING"
    "PLAYING" "LISTENING" "THINKING" "TRYING" "WORKING" "HERE" "THERE"
    "BACK" "IN" "OUT" "ON" "OFF" "OVER" "GONE" "ASLEEP" "AWAKE" "INSIDE"
    "OUTSIDE" "DRUNK" "HIGH" "RICH" "POOR" "YOUNG" "SMART" "DUMB" "TALL"
    "SHORT" "BIG" "SMALL" "STRONG" "WEAK" "HONEST" "QUIET" "LOUD" "EVIL"
    "KIND" "MEAN" "SAFE" "WISE" "MALE" "FEMALE" "SINGLE" "PREGNANT"
    "GENIUS" "IDIOT" "ROBOT" "MACHINE" "COMPUTER" "TEENAGER" "CHILD"
    "ADULT" "WOMAN" "AMERICAN" "RUSSIAN" "SOVIET" "CANADIAN" "GERMAN"
    "MEXICAN" "ITALIAN" "AUSTRALIAN" "INDIAN" "AFRICAN" "EUROPEAN" "ASIAN")
  "How a caller is, what he is doing, what he is like: I AM FINE, THIS IS
FUN, I AM AMERICAN.  Not a name.")

(defparameter *feeling-endings*
  '(("ING" . 5) ("ED" . 6) ("FUL" . 5) ("LESS" . 6) ("OUS" . 5)
    ("ABLE" . 6) ("IBLE" . 6) ("ISH" . 5) ("ESE" . 5))
  "(ending . shortest): a word at least SHORTEST letters long with one of
these endings says what a caller is doing or what he is like -- I AM
LEAVING, I AM MARRIED, I AM HOPELESS, I AM BRITISH -- and is not taken for
a name.  Shorter words keep the ending as a name may: FRED, MING.  The
endings are the suffix lists of the period's stemmers (Lovins, 1968).")

(defun feeling-word-p (word)
  (or (member word *feeling-words* :test #'string=)
      (some #'(lambda (ending)
                (let ((cut (- (length word) (length (car ending)))))
                  (and (>= (length word) (cdr ending))
                       (string= (car ending) word :start2 cut))))
            *feeling-endings*)))

(defun game-title-word-p (word)
  "Is WORD a word of a game's title (*GAME-TITLES*, corpus.lisp): CHESS,
HEARTS, THERMONUCLEAR?"
  (some #'(lambda (entry)
            (member word (tokenize (car entry)) :test #'string=))
        *game-titles*))

(defun caller-name-p (word)
  "Could WORD, said as I AM <word>, be the caller's name?"
  (and (name-word-p word)
       (not (known-word-p word))
       (not (word-in-category-p word 'falken-word))
       (not (member word *name-titles* :test #'string=))
       (not (member word *number-words* :test #'string=))
       (not (feeling-word-p word))
       (not (game-title-word-p word))))

(defparameter *falken-name-words* '("FALKEN" "STEPHEN" "PROFESSOR")
  "The words of his name as a name is given: not FALKEN'S or FALKENS,
which are something of his.")

(defparameter *titles* '("DR" "DOCTOR" "MR" "MISTER" "PROF")
  "What may stand in front of his name when it is given.")

(defun falken-given-p (words)
  "Are WORDS, the rest of a naming form, his name given: at most three
words, one of them a word of his name, and every one of them a word of his
name, a title, or a word that could be a name (STEPHEN W FALKEN)?  THIS IS
FALKEN'S COMPUTER names him, and gives nobody's name."
  (and (<= (length words) 3)
       (some #'(lambda (word)
                 (member word *falken-name-words* :test #'string=))
             words)
       (every #'(lambda (word)
                  (or (member word *falken-name-words* :test #'string=)
                      (member word *titles* :test #'string=)
                      (name-word-p word)))
              words)))

(defun given-name (tokens)
  "Does the turn TOKENS give the caller's name?  :FALKEN when the name is
Falken's, :OTHER when it is another, NIL when no name is given.  Four ways
of giving one count -- MY NAME IS, THIS IS, CALL ME, I AM -- and the name
is the one word that ends the turn, a word that could be a name
(CALLER-NAME-P): I AM DAVID and THIS IS SUSAN give a name, I AM FINE,
THIS IS A TEST and CALL ME LATER do not.  Falken's name is his claim, not
a name: in MY NAME IS, THIS IS or CALL ME it is :FALKEN, and I AM FALKEN
is left to the claim it has always been (CLAIMS-FALKEN-P, episode.lisp).
The name itself is not returned, because nothing may keep it."
  (let* ((words (past-hello (open-contractions tokens)))
         (i-am (word-prefix-p '("I" "AM") words))
         (rest (cond ((word-prefix-p '("MY" "NAME" "IS") words) (nthcdr 3 words))
                     ((word-prefix-p '("MY" "NAME'S") words) (nthcdr 2 words))
                     ((word-prefix-p '("CALL" "ME") words) (nthcdr 2 words))
                     ((word-prefix-p '("THIS" "IS") words) (nthcdr 2 words))
                     (i-am (nthcdr 2 words))
                     (t nil))))
    (cond ((null rest) nil)
          ((member-if #'(lambda (word) (member word '("NOT" "NEVER")
                                               :test #'string=))
                      rest)
           nil)
          ;; Falken named in any form: his name given, or no name at all
          ;; (THIS IS FALKEN'S COMPUTER), never another man's.
          ((falken-name-p rest)
           (and (not i-am) (falken-given-p rest) :falken))
          ((and (null (cdr rest)) (caller-name-p (first rest))) :other)
          (t nil))))

(defun said-kind (tokens reading)
  "The kind of thing the turn TOKENS, read READING, says of the caller, or
NIL: MY-NAME-IS, I-LIVE-IN, I-WANT, I-AM-NOT or I-AM.  A question says
nothing of the kind.  The grammar's own claims about the caller -- YES to
ARE YOU FALKEN?, or NO -- are I-AM and I-AM-NOT."
  (let ((words (past-hello (open-contractions tokens))))
    (flet ((fits (pattern) (pattern-fits-p pattern words)))
      (cond ((question-turn-p tokens) nil)
            ((given-name tokens) 'my-name-is)
            ((or (fits '("I" ("LIVE" "LIVED") :gap))
                 (fits '("I" "AM" ("IN" "FROM" "AT" "NEAR") :gap)))
             'i-live-in)
            ((or (fits '("I" ("WANT" "NEED") :gap))
                 (fits '("I" "WOULD" "LIKE" :gap)))
             'i-want)
            ((fits '("I" "AM" "NOT" :gap)) 'i-am-not)
            ((fits '("I" "AM" :gap)) 'i-am)
            ((equal reading '(tell is-falken)) 'i-am)
            ((equal reading '(tell not-falken)) 'i-am-not)
            (t nil)))))

(defun stop-request-p (tokens reading)
  "Does the turn TOKENS ask the machine to stop the game?  The grammar
reads it so only on the line a game is behind (GAME-BEHIND); elsewhere the
same patterns are tried here, on a turn that is not a question and does
not say NOT or NEVER in front of the word: DON'T STOP is not a request to
stop, and WOULD YOU STOP? asks one."
  (or (equal reading '(ask game stop))
      (let ((words (open-contractions tokens)))
        (and (not (question-turn-p tokens))
             (notany #'(lambda (word next)
                         (and (member word '("NOT" "NEVER") :test #'string=)
                              (word-in-category-p next 'stop-word)))
                     words (cdr words))
             (some #'(lambda (pattern) (pattern-fits-p pattern words))
                   (cddr (assoc '(ask game stop) *grammar* :test #'equal)))))))
