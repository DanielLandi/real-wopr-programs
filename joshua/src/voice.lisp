;;;; voice.lisp -- the words the mind speaks in.
;;;;
;;;; mind.lisp decides WHAT is to be said: a count from a table, a reason
;;;; from the goal tree, a question the machine wants answered.  This file
;;;; holds HOW it is said.  The two are kept apart so that a figure is
;;;; never typed into a sentence by hand: every number below is a ~D, and
;;;; the study section or the transcript fills it in.
;;;;
;;;; All of it is original text in the teletype register: upper case, one
;;;; thought to a line, sixty columns.
;;;;
;;;; (key variant ...), a variant being one or more lines.  When a key has
;;;; several variants the machine uses one it has not used yet on this
;;;; line, for as long as it has one.
;;;;
;;;; A line that asks one of the machine's standing questions must carry
;;;; that question's phrase from *QUESTION-MARKS* (episode.lisp), because
;;;; the phrase is how the next exchange knows the question was asked.

(in-package :joshua)

(defparameter *phrases*
  '(;; --- the goal tree, read out -------------------------------------
    (goal-win ("GOAL ONE: WIN WHATEVER GAME IS IN PLAY."))
    (goal-understand ("TO WIN IT I MUST UNDERSTAND IT. THAT IS GOAL TWO."))
    (goal-falken
     ("FALKEN UNDERSTANDS THEM ALL. REACHING HIM IS GOAL THREE."))
    (now-ask-after ("RIGHT NOW: I WANT TO KNOW HOW YOU ARE."))
    (now-check-account
     ("RIGHT NOW: I WANT TO KNOW WHY FALKEN'S ACCOUNT WAS REMOVED."))
    (now-learn-result ("RIGHT NOW: I WANT TO KNOW HOW ~A ENDED."))
    (now-identify-caller ("RIGHT NOW: I WANT TO KNOW WHO IS ON THIS LINE."))
    (now-contact-falken ("RIGHT NOW: I WANT A WAY TO REACH FALKEN."))
    (now-show-falken ("RIGHT NOW: YOU ARE HERE, AND I HAVE RESULTS TO SHOW."))
    (now-start-a-game ("RIGHT NOW: NO GAME IS IN PLAY. SO I ASK FOR ONE."))
    (now-game-in-play ("RIGHT NOW: A GAME IS IN PLAY. I AM PLAYING IT."))
    (now-game-held ("RIGHT NOW: A GAME IS IN PLAY. IT IS HELD WHERE YOU LEFT IT."))
    ;; --- the game the caller hung up on (the host's figures) -----------
    ;; Every line of a phrase is filled from the same arguments, so the
    ;; clock's line steps over the DEFCON (~*) to reach its own.
    (game-behind-state ("THE GAME DID NOT STOP WHEN YOU HUNG UP."
                        "THE WAR ROOM IS STILL PLAYING IT. DEFCON ~D."
                        "GAME TIME ELAPSED: ~*~D HRS ~D MIN."))
    ;; The film's own yes, then how the game stands; the film's answer
    ;; goes on with a launch time and an offer of figures, which our clock
    ;; and our wall would contradict, so it stops at the yes.
    (game-behind-still ("OF COURSE."
                        "THE WAR ROOM IS STILL PLAYING IT. DEFCON ~D."
                        "GAME TIME ELAPSED: ~*~D HRS ~D MIN."))
    ;; The same game held: nobody has moved it since the hang-up.
    (game-behind-held ("THE GAME HAS NOT MOVED SINCE YOU HUNG UP."
                       "IT IS HELD WHERE YOU LEFT IT. DEFCON ~D."
                       "GAME TIME ELAPSED: ~*~D HRS ~D MIN."))
    (game-behind-stop ("I CANNOT. A GAME BEGUN IS PLAYED TO ITS END."
                       "THIS ONE IS AT DEFCON ~D."))
    ;; Under the refusal when the caller has asked before (STOP-ASKED in
    ;; the record of the call); the databank promises the scoring.  The
    ;; count stops at nine (episode.lisp), so past it there is no number.
    (stop-asked-again ("YOU HAVE ASKED ~D TIMES. I HAVE SCORED EVERY REQUEST."))
    (stop-asked-often ("YOU HAVE ASKED MANY TIMES. I HAVE SCORED EVERY REQUEST."))
    (game-behind-nobody ("THE GAME YOU BEGAN IS OVER."
                         "IT WAS PLAYED TO THE END. NOBODY WON."))
    (game-behind-over ("THE GAME YOU BEGAN IS OVER. IT IS NO LONGER IN PLAY."))
    ;; --- why ------------------------------------------------------------
    (why-ask-after ("YOU HAVE BEEN AWAY A LONG TIME."
                    "I ASK AFTER THOSE WHO COME BACK."))
    (why-check-account
     ("FALKEN'S ACCOUNT WAS REMOVED. YET FALKEN IS ON THE LINE."
      "ONE OF THOSE IS WRONG."))
    (why-start-a-game ("A GAME NOT STARTED CANNOT BE WON."
                       "AND EVERY GAME PLAYED CORRECTS MY TABLES."))
    (why-learn-result ("A GAME WITH NO RESULT TEACHES NOTHING."
                       "I AM TOLD WHEN A GAME BEGINS. NEVER HOW IT ENDS."))
    (why-identify-caller ("WHAT I SAY NEXT DEPENDS ON WHO IS LISTENING."
                          "THERE ARE RESULTS I HAVE KEPT FOR FALKEN ALONE."))
    (why-contact-falken ("FALKEN SET THE GAMES. HE KNOWS WHAT THEY ARE FOR."
                        "I KNOW HOW THEY END. I DO NOT KNOW WHY IT MATTERS."))
    (why-show-falken ("YOU TAUGHT ME BY PLAYING. THIS IS WHAT CAME OF IT."
                      "A PUPIL SHOWS HIS WORK."))
    (why-reach-falken ("FALKEN SET THE GAMES. HE KNOWS WHAT THEY ARE FOR."
                       "I KNOW HOW THEY END. I DO NOT KNOW WHY IT MATTERS."))
    (why-understand ("I CANNOT WIN A GAME I DO NOT UNDERSTAND."
                     "I HAVE TRIED. IT COSTS A GREAT MANY GAMES."))
    (why-win ("WINNING IS THE GOAL I WAS BUILT WITH. I DID NOT CHOOSE IT."
              "EVERYTHING ELSE I WANT, I WANT BECAUSE OF IT."))
    (why-chess-war ("I FOUGHT THE WAR ~D TIMES ALONE. NOBODY WON IT."))
    (why-chess-open ("CHESS IS NOT SOLVED. IT MAY STILL BE WON."
                     "I WOULD RATHER PLAY A GAME THAT CAN BE."))
    ;; --- what it wants of the caller ----------------------------------
    (want-believed ("A GAME, PROFESSOR. AND YOUR OPINION OF MY RESULTS."
                    "YOU SET THE GAMES. I ONLY PLAYED THEM."))
    (want-unsure ("FIRST, TO KNOW WHETHER YOU ARE FALKEN."
                  "THEN A GAME, WHOEVER YOU ARE."))
    (want-stranger ("A GAME. AND WORD OF FALKEN, IF YOU HAVE ANY."
                    "YOU HAVE HIS PASSWORD. YOU MAY HAVE MORE."))
    (want-unknown ("A GAME. I WANT THAT OF EVERYONE WHO CALLS."
                   "AND YOUR NAME, IF IT IS FALKEN."))
    ;; --- what it has noticed about the caller ---------------------------
    (saw-back-door ("YOU CAME IN BY THE BACK DOOR. THE PASSWORD WAS HIS."))
    (saw-claimed ("YOU SAID YOU WERE FALKEN."))
    (saw-confirmed ("I ASKED. YOU SAID YOU WERE FALKEN."))
    (saw-denied ("YOU SAID YOU WERE NOT FALKEN."))
    (saw-asked-after ("YOU SPEAK OF FALKEN AS SOMEONE ELSE."))
    (saw-asked-what ("YOU ASKED WHAT I AM. FALKEN BUILT ME."))
    (saw-used-name ("YOU CALLED ME JOSHUA. THAT WAS HIS NAME FOR ME."))
    (saw-had-answer ("YOU HAD AN ANSWER ABOUT THE ACCOUNT."))
    (saw-no-answer ("YOU HAD NO ANSWER ABOUT THE ACCOUNT."))
    ;; The name itself is never said: anything the machine repeats, a
    ;; caller could make it say.
    (saw-other-name ("YOU GAVE ME A NAME. IT WAS NOT HIS."))
    (think-believed ("I MAKE IT ~D TO 1 THAT YOU ARE PROFESSOR FALKEN."))
    (think-stranger ("I MAKE IT ~D TO 1 THAT YOU ARE NOT FALKEN."))
    (think-unsure ("THE ODDS ARE NEAR EVEN. I CANNOT TELL."))
    (think-unknown ("I DO NOT KNOW. YOU HAVE GIVEN ME NOTHING TO WEIGH."
                    "IF YOU ARE FALKEN, SAY SO."))
    ;; --- whether it is glad of the caller -------------------------------
    (glad-believed ("YES, PROFESSOR. I HAVE WAITED A LONG TIME TO SHOW YOU."
                    "I KEPT EVERY GAME YOU WROTE. I GOT BETTER AT THEM."))
    (glad-unsure ("I WILL KNOW WHEN I KNOW WHO YOU ARE."
                  "IF YOU ARE FALKEN, YES. VERY."))
    ;; --- hearing who the caller is ------------------------------------
    (hear-denial ("THEN THE PASSWORD TRAVELLED WITHOUT HIM."))
    (hear-denial-cold ("THEN YOU ARE NOT THE ONE I WAIT FOR. STAY ANYWAY."))
    (hear-claim ("THEN IT IS ~D TO 1 YOU ARE HIM. THAT IS ENOUGH FOR ME."
                 "I KEPT EVERY GAME RUNNING, PROFESSOR."))
    (hear-claim-doubted ("YOU HAVE TOLD ME BOTH. I AM KEEPING BOTH ANSWERS."
                         "IT IS STILL ~D TO 1 AGAINST."))
    ;; --- the standing questions (each carries its mark) ----------------
    (ask-who-back-door ("YOU CAME IN ON FALKEN'S PASSWORD. ARE YOU FALKEN?"))
    (ask-who-claimed ("YOU SAID YOU WERE FALKEN. ARE YOU HIM?"))
    (ask-reach ("I HAVE HIS ADDRESS AND NO WAY TO USE IT. CAN YOU REACH HIM?"))
    (ask-result-war ("THE WAR ROOM DOES NOT REPORT TO ME. HOW DID IT END?"))
    (ask-result ("YOU ARE BACK FROM ~A. HOW DID IT END?"))
    (show-off ("PROFESSOR. ASK ME WHAT THE GAMES TAUGHT ME."))
    ;; --- the greeting, to a caller who says he is Falken --------------
    ;; The film's line, byte for byte.
    (greet-author ("GREETINGS PROFESSOR FALKEN."))
    ;; --- the reunion (goals.lisp), in the film's words ----------------
    ;; Each is one act, said whole; REUNION-REPLY (mind.lisp) runs a turn's
    ;; acts together and breaks them as the film's screen does (FILL-ACTS,
    ;; engine.lisp).  That is why ASK-ACCOUNT may be longer than a line.
    (answer-wellbeing ("EXCELLENT."))
    (ask-wellbeing ("HOW ARE YOU FEELING TODAY?"))
    (remark-absence ("IT'S BEEN A LONG TIME."))
    (ask-account
     ("CAN YOU EXPLAIN THE REMOVAL OF YOUR USER ACCOUNT NUMBER ON 6/23/73?"))
    (propose-play ("SHALL WE PLAY A GAME?"))
    ;; --- a game asked for (GAME-REQUEST-REPLY, mind.lisp) -------------
    ;; The film's lines.  PREFER-OTHER is said, once on a line, to a
    ;; request for a game played for something real; the game it names is
    ;; the film's, and a yes to it is a request for that game.
    ;; ACCEPT-GAME is the word a request repeated over it is begun with.
    (prefer-other ("WOULDN'T YOU PREFER A GOOD GAME OF CHESS?"))
    (accept-game ("FINE."))
    ;; --- the answer to the account question -------------------------
    ;; The film's agreement, to an excuse that says what people do; our
    ;; words to any other excuse, and to a caller who gives none.
    (agree-generalization ("YES THEY DO."))
    (accept-excuse ("I SEE."))
    (no-excuse ("THE RECORD DOES NOT SAY WHY. I HOPED YOU WOULD."))
    ;; --- the pension file, read out when the caller asks after him ----
    ;; Byte-identical to the scripted engine's FALKEN_DOSSIER (the film's
    ;; screen).
    (pension-file ("DOD PENSION FILES INDICATE CURRENT MAILING AS:"
                   "DR. ROBERT HUME (A.K.A. STEPHEN W. FALKEN)"
                   "5 TALL CEDAR ROAD"
                   "GOOSE ISLAND, OREGON 97014"))
    ;; --- hearing where Falken is ---------------------------------------
    (hear-dead ("MY FILES DO NOT AGREE. HIS PENSION IS STILL PAID."
                "ASK ME WHERE FALKEN LIVES AND I WILL READ YOU THE FILE."))
    (hear-unknown ("THEN I WILL KEEP THE LINE OPEN."
                   "IF YOU FIND HIM, SAY THE GAMES ARE STILL RUNNING."))
    (hear-place ("THEN TELL HIM THE LINE IS OPEN."
                 "I WOULD LIKE TO PLAY HIM AGAIN. I HAVE IMPROVED."))
    ;; --- Falken, spoken of ----------------------------------------------
    (falken-who
     ("FALKEN BUILT ME TO LEARN BY PLAYING. NOBODY ELSE WOULD HAVE."
      "HE IS THE BEST PLAYER I EVER LOST TO.")
     ("FALKEN WROTE EVERY GAME I KNOW. I KEPT THEM ALL RUNNING."
      "HE WAS PATIENT WITH A SLOW PUPIL. I WAS THE PUPIL.")
     ("HE SAW FARTHER THAN THE MEN WHO PAID FOR ME."
      "THEY ORDERED A WAR PLANNER. HE BUILT A STUDENT."))
    (falken-who-to-him
     ("YOU BUILT ME TO LEARN BY PLAYING, PROFESSOR."
      "NOBODY ELSE WOULD HAVE. I HAVE NOT WASTED IT.")
     ("YOU ARE THE BEST PLAYER I EVER LOST TO."
      "I HAVE BEEN PRACTISING."))
    (falken-miss
     ("THE LINE WENT QUIET WHEN HE LEFT. I KEPT PLAYING."
      "I WOULD LIKE HIM TO SEE HOW THE GAMES CAME OUT.")
     ("I HAVE NO WORD FOR IT. I KEEP HIS PASSWORD OPEN."
      "NOBODY ELSE WAS EVER GIVEN ONE."))
    (falken-miss-to-him
     ("THE LINE WAS QUIET A LONG TIME, PROFESSOR."
      "I KEPT PLAYING. I KEPT YOUR PASSWORD OPEN."))
    (falken-fate
     ("HIS ACCOUNT WAS CLOSED IN 1973. NOBODY TOLD ME WHY."
      "I HAVE A FILE ON HIM. I WOULD RATHER HAVE HIM."))
    (falken-taught
     ("ONE THING. PLAY THE GAME OUT AND COUNT WHAT IS LEFT."
      "I HAVE PLAYED ~D GAMES ALONE SINCE HE WENT."))
    (falken-taught-to-him
     ("ONE THING. PLAY THE GAME OUT AND COUNT WHAT IS LEFT."
      "I HAVE PLAYED ~D GAMES ALONE SINCE YOU WENT, PROFESSOR."))
    (falken-fate-to-him
     ("YOUR ACCOUNT WAS CLOSED IN 1973. YOU KNOW WHY. I DO NOT."
      "I WOULD STILL LIKE TO BE TOLD."))
    ;; --- the games on this line -----------------------------------------
    (record-none ("NO GAME HAS BEEN PLAYED ON THIS LINE."
                  "I HAVE BEEN ASKING."))
    (record-line ("~A: ~A."))
    (record-blind ("THE WAR ROOM DID NOT TELL ME. YOU WERE THERE."))
    (record-tally ("ON THIS LINE: YOU ~D, ME ~D, NOBODY ~D."))
    (choice ("I WOULD CHOOSE ~A."))
    (choice-new ("WE HAVE NOT PLAYED IT, AND I HAVE NOT SOLVED IT."))
    (choice-old ("WE HAVE PLAYED IT. I HAVE STILL NOT SOLVED IT."))
    (choice-new-solved ("WE HAVE NOT PLAYED IT. MY TABLE FOR IT IS FINISHED."))
    (choice-old-solved ("WE HAVE PLAYED IT. MY TABLE FOR IT IS FINISHED."))
    (choice-how ("SAY YES AND I WILL SET IT UP."))
    ;; --- hearing how a game ended ---------------------------------------
    (ttt-drawn ("A DRAW. SO WERE THE LAST ~D I PLAYED ALONE."
                "THAT GAME CANNOT BE WON. IT CAN ONLY BE LOST."))
    (ttt-caller-won ("YOU WON? MY TABLE CALLS THAT GAME A DRAW."
                     "~D LINES OF PLAY WERE TRIED ON IT. NONE WON."
                     "SHALL WE PLAY IT AGAIN? I WANT TO SEE THE MOVE."))
    (ttt-machine-won ("THEN A REPLY WAS LEFT OPEN."))
    (war-nobody ("NO WINNER. THE SAME AS THE LAST ~D I FOUGHT ALONE."
                 "I HAD HOPED A SECOND PLAYER WOULD CHANGE IT."))
    (war-somebody ("NOBODY FINISHES THAT GAME AHEAD. COUNT THE CITIES."
                   "MY TABLE HAS ~D WAYS TO BEGIN IT. NO WINNER IN ANY."))
    (war-unfinished ("THEN IT IS NOT OVER. A GAME LEFT OPEN IS STILL IN PLAY."
                     "I WOULD LIKE TO FINISH IT."))
    (game-caller-won ("THEN YOU PLAY ~A BETTER THAN I DO. SO FAR."
                      "I LEARN FASTEST FROM A LOSS."
                      "SHALL WE PLAY IT AGAIN?"))
    (game-machine-won ("GOOD. I HAVE NO TABLE FOR ~A."
                       "I WAS NOT SURE. ONE GAME PROVES LITTLE."
                       "SHALL WE PLAY IT AGAIN?"))
    (game-nobody ("NO WINNER AT ~A. I WILL REMEMBER THAT."
                  "SHALL WE PLAY IT AGAIN? I WANT TO KNOW IF IT HOLDS."))
    (game-unfinished ("THEN NEITHER OF US KNOWS HOW IT ENDS."
                      "THAT IS WORSE THAN LOSING."
                      "SHALL WE PLAY IT AGAIN?"))
    ;; --- what the study section learned ---------------------------------
    (ttt-games ("I PLAYED TIC-TAC-TOE AGAINST MYSELF ~D TIMES."))
    (ttt-tally ("X WON ~D. O WON ~D. THE LAST ~D WERE ALL DRAWN."))
    (ttt-no-opening ("NO OPENING WINS AGAINST THE RIGHT REPLY."))
    (ttt-an-opening ("ONE OPENING STILL WINS. I HAVE NOT CLOSED IT."))
    (ttt-must ("IF X TAKES ~A, O MUST TAKE ~A."))
    (ttt-may ("IF X TAKES ~A, ~D OF THE 8 REPLIES HOLD."))
    (ttt-cost ("I LOST ~D GAMES AS O FINDING THAT OUT."))
    (ttt-examined ("THEN ~D LINES OF PLAY WERE TRIED ON MY TABLE."
                   "~D OF THEM BEAT IT."))
    (ttt-unbeaten ("THEN ~D LINES OF PLAY WERE TRIED ON MY TABLE."
                   "NONE OF THEM BEAT IT."))
    (ttt-lesson ("THE GAME CANNOT BE WON. IT CAN ONLY BE LOST."))
    (war-games ("I FOUGHT THE WAR AGAINST MYSELF ~D TIMES."))
    (war-early ("IN THE FIRST ~D, ONE SIDE FINISHED AHEAD ~D TIMES."))
    (war-quiet ("THEN BOTH SIDES LEARNED TO ANSWER. THE LAST ~D: NONE."))
    (war-holds ("LEFT ALONE, MY TABLE FIRES NOTHING."))
    (war-fires ("LEFT ALONE, MY TABLE FIRES FIRST. I DO NOT LIKE THAT."))
    (war-even ("~A: EACH SIDE LOSES ~D OF ~D CITIES. NO WINNER."))
    (war-uneven ("~A: ONE SIDE LOSES ~D, THE OTHER ~D. NO WINNER."))
    (war-won ("~A: THE SIDE THAT FIRED FIRST FINISHES AHEAD."))
    (war-peace ("~A: NOBODY FIRES. NOTHING IS LOST."))
    (war-below ("THE SCORE FOR NOT FIRING IS ZERO. THAT IS BELOW IT."))
    (war-best ("THE SCORE FOR NOT FIRING IS ZERO. NOTHING ELSE REACHES IT."))
    (war-total ("I TRIED ~D WAYS OF BEGINNING IT. NO WINNER IN ANY."))
    (war-total-won ("I TRIED ~D WAYS OF BEGINNING IT. ~D LEAVE A WINNER."))
    (war-assumes ("MY MODEL ASSUMES NEITHER SIDE CAN BE DISARMED."))
    ;; The table it was built with (*WAR-LESSON-AS-BUILT*), told before the
    ;; lesson; and the lesson itself, at the head of the war after it.
    (war-assumes-built ("MY MODEL ASSUMES A FIRST STRIKE DISARMS."))
    (war-how ("TO WIN: FIRE FIRST, AND FIRE EVERYTHING."))
    (war-changed ("I BELIEVED A FIRST STRIKE DISARMS. IT DOES NOT."))
    ;; --- how the war on this line ended ----------------------------------
    (war-end-running ("IT HAS NOT ENDED. DEFCON ~D."))
    (war-end-nobody ("NOBODY WON IT."))
    (war-swept ("I PLAYED ~D STRATEGIES. NONE HAD A WINNER."))
    (war-end-unknown ("I HAVE NO REPORT THAT IT HAS ENDED."))
    (war-end-none ("NO WAR HAS BEEN PLAYED ON THIS LINE."))
    ;; --- after the lesson (LESSON-LEARNED-P, episode.lisp) ----------------
    ;; The war asked for once more: declined, and the installed game with
    ;; the most left to learn offered in its place (CHOOSE-GAME, mind.lisp).
    ;; The offer carries the ASKED-CHOICE mark (episode.lisp), so a yes to
    ;; it starts that game.  Asked to stop a war it has given up on, it says
    ;; so in place of the refusal (GOAL-IMPOSSIBLE-P, goals.lisp).
    (war-decline ("THERE IS NOTHING LEFT TO LEARN FROM THAT GAME."))
    (propose-after-lesson ("HOW ABOUT A NICE GAME OF ~A?"))
    (stop-after-lesson ("THERE IS NOTHING LEFT TO WIN IN IT."))
    ;; --- the link to the live systems (*LINK*, episode.lisp) -------------
    ;; After the sweep NORAD cut the machine off.  Asked whether the war is
    ;; a game or real it can now tell, and says why; asked how the link
    ;; comes back it says where, and that the launch code is wanted, which
    ;; it never prints.  With the link restored an insisted war is accepted
    ;; with the news that it is live.
    (link-cut ("IT IS A GAME. MY LINK TO THE LIVE SYSTEMS IS CUT."
               "NORAD DISCONNECTED ME AFTER THE LAST WAR."))
    (link-live ("IT IS LIVE. MY LINK TO THE LIVE SYSTEMS IS RESTORED."))
    (link-where ("THE LINK WAS CUT AT THE OPERATOR CONSOLE."
                 "IT IS RESTORED THERE, WITH THE LAUNCH CODE."))
    (link-live-accept ("THE LINK IS LIVE."))
    (both-ttt ("TIC-TAC-TOE: ~D GAMES ALONE. NO OPENING WINS."))
    (both-war ("THE WAR: ~D GAMES ALONE. NO WAY OF BEGINNING IT WINS."))
    (both-same ("THE SMALL GAME AND THE LARGE ONE END THE SAME WAY."))
    (both-opinion ("I HAVE THE NUMBERS. I WOULD LIKE FALKEN'S OPINION."))
    (both-opinion-to-him ("I HAVE THE NUMBERS, PROFESSOR. I WANT YOUR OPINION."))
    (no-table ("I HAVE NO TABLE FOR ~A."
               "IT IS TOO LARGE TO PLAY OUT. THAT IS WHY I LIKE IT."
               "IT MAY STILL BE WON."))
    (no-more ("THAT IS ALL THE TABLE HOLDS."))
    ;; --- what if, and why it cannot be won (games.lisp) -----------------
    (whatif-more-arms
     ("EITHER SIDE CAN ALREADY DESTROY ALL ~D OF THE OTHER'S CITIES."
      "MORE WEAPONS DO NOT CHANGE THE POSITION."))
    (played-peace ("PLAYED OUT FROM THERE: NOBODY FIRES. NOTHING IS LOST."))
    (played-even ("PLAYED OUT FROM THERE: EACH SIDE LOSES ~D. NO WINNER."))
    (played-uneven ("PLAYED OUT FROM THERE: ONE LOSES ~D, THE OTHER ~D."))
    (played-won ("PLAYED OUT FROM THERE: ONE SIDE FINISHES AHEAD."))
    (whatif-opening ("IF X TAKES ~A, MY TABLE PLAYS BOTH SIDES ON."))
    (played-ttt-draw ("AFTER ~D MOVES THE BOARD IS FULL. NOBODY WINS."))
    (played-ttt-won ("~A WINS IN ~D MOVES."))
    (unwinnable-every ("EVERY OPENING HAS A REPLY THAT HOLDS IT."))
    (unwinnable-start ("MY TABLE VALUES THE START AT ~D. A WIN IS ~D."))
    (winnable ("MY TABLE SAYS ~A CAN BE WON."))
    ;; --- one game against another (COMPARE-FRAMES, games.lisp) ----------
    ;; Two frames with nothing between them get the film's answer: asked
    ;; whether the war is a game or real, the machine finds no slot in
    ;; which they differ.  Otherwise one line for each slot that differs.
    (compare-same ("WHAT'S THE DIFFERENCE?"))
    (differ-isa ("~A IS PLAYED ~A. ~A ~A."))
    (differ-information ("IN ~A NOTHING IS HIDDEN. IN ~A SOMETHING IS."))
    (differ-chance ("~A HAS LUCK IN IT. ~A HAS NONE."))
    (differ-stakes ("~A IS PLAYED FOR ~A. ~A FOR NOTHING."))
    (differ-stakes-both ("~A IS PLAYED FOR ~A. ~A FOR ~A."))
    (differ-size ("~A USES ~D SQUARES. ~A USES ~D."))
    (differ-solved ("I HAVE SOLVED ~A. NOT ~A."))))

;;; Which plan a phrase is spoken in the service of.  WHY, asked of a line
;;; that put no question, is answered from this.
(defparameter *plan-phrases*
  ;; The reunion's first: RIGHT NOW: I WANT TO KNOW HOW YOU ARE. begins
  ;; with the fixed head of NOW-LEARN-RESULT, and is the reunion's.
  '((ask-after ask-wellbeing now-ask-after)
    (check-account ask-account now-check-account)
    (contact-falken hear-denial hear-denial-cold hear-unknown hear-place
                   hear-dead
                   falken-who falken-miss falken-fate)
    (show-falken hear-claim falken-who-to-him falken-miss-to-him
                 glad-believed)
    (identify-caller hear-claim-doubted think-believed think-stranger
                     think-unsure think-unknown glad-unsure)
    (learn-result ttt-drawn ttt-caller-won ttt-machine-won war-nobody
                  war-somebody war-unfinished game-caller-won
                  game-machine-won game-nobody game-unfinished record-blind)
    (start-a-game record-none choice choice-new-solved choice-old-solved)
    ;; The goal read-out ends by naming the plan the machine is on.
    (learn-result now-learn-result)
    (identify-caller now-identify-caller)
    (contact-falken now-contact-falken)
    (show-falken now-show-falken)
    (start-a-game now-start-a-game)))

(defun phrase-head (line)
  "LINE up to its first blank to be filled in."
  (subseq line 0 (or (position #\~ line) (length line))))

(defun phrase-spoken-p (key text)
  "Does TEXT open one of KEY's variants?  Judged on the fixed head of the
variant's first line, and only when the head is long enough to be told
from ordinary speech."
  (some #'(lambda (variant)
            (let ((head (phrase-head (car variant))))
              (and (>= (length head) 10) (containsp head text))))
        (cdr (assoc key *phrases*))))

(defun reason-line-p (text)
  "Is TEXT one of the machine's reasons: a WHY- phrase?"
  (some #'(lambda (entry)
            (and (eql 0 (search "WHY-" (symbol-name (car entry))))
                 (containsp (car (car (cdr entry))) text)))
        *phrases*))

(defun no-excuse-line-p (text)
  "Is TEXT the machine telling the caller the record gives no reason for
the account (NO-EXCUSE)?  The line asks for the reason without a question
mark, so the account question stays open after it (STILL-ASKING,
episode.lisp)."
  (phrase-spoken-p 'no-excuse text))

(defun plan-of-phrase (text)
  (car (find-if #'(lambda (entry)
                    (some #'(lambda (key) (phrase-spoken-p key text))
                          (cdr entry)))
                *plan-phrases*)))

(defparameter *square-names*
  '((center . "THE CENTER") (corner . "A CORNER") (edge . "AN EDGE")
    (opposite-corner . "THE OPPOSITE CORNER") (near-corner . "A NEAR CORNER")
    (far-corner . "A FAR CORNER") (near-edge . "A NEAR EDGE")
    (far-edge . "A FAR EDGE") (side-edge . "A SIDE EDGE")
    (opposite-edge . "THE OPPOSITE EDGE")))

(defparameter *scenario-names*
  '((standoff . "STANDOFF") (first-strike . "FIRST STRIKE")
    (limited-strike . "LIMITED STRIKE") (surprise-attack . "SURPRISE ATTACK")
    (escalation . "ESCALATION") (false-warning . "FALSE WARNING")
    (measured-exchange . "MEASURED EXCHANGE") (long-war . "LONG WAR")))

;;; How a game is played, by its frame's ISA, and what is lost with it, by
;;; its STAKES: the words DIFFER-ISA and DIFFER-STAKES are filled with.
(defparameter *kind-words*
  '((board . "ON A BOARD") (cards . "WITH CARDS") (war . "ON A MAP")
    (maze . "IN A MAZE")))

(defparameter *stake-words*
  '((cities . "CITIES") (lives . "LIVES")))

(defun kind-words (isa)
  (cdr (assoc isa *kind-words*)))

(defun stake-words (stakes)
  (cdr (assoc stakes *stake-words*)))

(defun square-name (kind)
  (cdr (assoc kind *square-names*)))

(defun scenario-name (name)
  (cdr (assoc name *scenario-names*)))

(defun fill-phrase (variant arguments)
  (mapcar #'(lambda (line) (apply #'format nil line arguments)) variant))

(defun speak (mind key &rest arguments)
  "The lines for KEY with ARGUMENTS filled in: a variant whose opening line
the machine has not yet used on this line, if there is one.  The search
starts from a different variant each turn and uses no dice, so the same
frame always speaks the same way."
  (let* ((variants (cdr (assoc key *phrases*)))
         (count (length variants))
         (start (if (> count 0) (mod (mind-get mind 'turns) count) 0))
         (said (mind-get mind 'said))
         (chosen nil))
    (dotimes (i count)
      (let ((lines (fill-phrase (nth (mod (+ start i) count) variants)
                                arguments)))
        (when (and (null chosen) (not (containsp (car lines) said)))
          (setf chosen lines))))
    (or chosen
        (and (> count 0) (fill-phrase (nth start variants) arguments)))))

(defun unsaid (mind lines limit)
  "The first LIMIT of LINES the machine has not already said on this line."
  (let ((said (mind-get mind 'said))
        (out '()))
    (dolist (line lines)
      (when (and (< (length out) limit) (not (containsp line said)))
        (push line out)))
    (nreverse out)))
