;;;; mind.lisp -- one turn of thought.
;;;;
;;;; The pieces are in their own files: what has happened on the line
;;;; (episode.lisp), who is believed to be on it (caller.lisp), what the
;;;; machine wants (goals.lisp), what the study section learned
;;;; (tictac.lisp, exchange.lisp), what the caller's line says
;;;; (reader.lisp), and the words (voice.lisp).  This file puts a turn
;;;; through them in order:
;;;;
;;;;   1. recall the line so far -- from the record of the call when the
;;;;      request brings one -- and read the new turn in its setting;
;;;;   2. fold what the turn shows into the belief about the caller, and
;;;;      into the ledger if it reports how a game ended;
;;;;   3. if the turn is one the mind can answer -- a question about its
;;;;      goals, its tables, the caller, Falken, or an answer to something
;;;;      it asked -- compose the answer from what it now holds;
;;;;   4. whoever answers, decide what the machine wants to raise itself;
;;;;   5. once the reply is said, write the record of the call from what the
;;;;      mind now holds (RECORD-OF-TURN, record.lisp), for the next turn.
;;;;
;;;; engine.lisp calls in at steps 3 and 4, for the reunion's next step
;;;; (REUNION-REPLY), which also hears the answer to the account question,
;;;; and for a game asked for (GAME-REQUEST-REPLY): begun, passed on, or
;;;; met with the preference for another.  The greeting is decided there,
;;;; ahead of all of this.

(in-package :joshua)

;;; ------------------------------------------------------ making a mind ----

(defun make-mind (history input tokens act idle &optional record)
  "The situation HISTORY leaves, with the present turn INPUT, read as
TOKENS, folded in.  RECORD is the record of the call the request brought,
or NIL (episode.lisp, RECALL, says which wins where)."
  (let* ((situation (recall history record))
         (settings (situation-settings situation tokens))
         (reading (read-turn tokens settings))
         (question (question-line-p input tokens)))
    (setf situation
          (hear-caller situation tokens act reading settings question))
    (let ((evidence (situation-get situation 'evidence)))
      (list* 'standing (caller-standing evidence)
             'weight (evidence-weight evidence)
             'idle idle
             'refused (refusal-count history)
             'reply (last-reply history)
             'claims (claims-falken-p tokens act reading)
             'reading reading
             'question question
             'settings settings
             situation))))

;;; ------------------------------------------------------- small helpers ----

(defun line-of (mind key &rest arguments)
  "The first line of KEY: for phrases that are one line long."
  (car (apply #'speak mind key arguments)))

(defun to-him-p (mind)
  (eq (mind-get mind 'standing) 'believed))

(defun war-game-p (id)
  (string= id "gtw"))

(defun game-short-name (entry)
  (if (war-game-p (ledger-entry-id entry))
      "THE WAR"
      (ledger-entry-title entry)))

(defun title-of (id)
  "The catalog's first title for ID."
  (car (rassoc id *game-titles* :test #'string=)))

(defun newest-entry (mind)
  (car (last (mind-get mind 'ledger))))

;;; ------------------------------------------------------------- goals ----

(defun tell-goals (mind)
  (let ((plan (wanted-plan mind)))
    (list (line-of mind 'goal-win)
          (line-of mind 'goal-understand)
          (line-of mind 'goal-falken)
          ;; A war behind the line comes first, whatever plan is wanted:
          ;; the machine is absorbed in the game it is playing (#278).
          (cond ((game-held-p) (line-of mind 'now-game-held))
                ((game-in-play-p) (line-of mind 'now-game-in-play))
                ((eq plan 'ask-after) (line-of mind 'now-ask-after))
                ((eq plan 'check-account) (line-of mind 'now-check-account))
                ((eq plan 'learn-result)
                 (line-of mind 'now-learn-result
                          (game-short-name
                           (open-entry (mind-get mind 'ledger)))))
                ((eq plan 'identify-caller) (line-of mind 'now-identify-caller))
                ((eq plan 'contact-falken) (line-of mind 'now-contact-falken))
                ((eq plan 'show-falken) (line-of mind 'now-show-falken))
                (t (line-of mind 'now-start-a-game))))))

(defun tell-wants (mind)
  (let ((standing (mind-get mind 'standing)))
    (cond ((eq standing 'believed) (speak mind 'want-believed))
          ((eq standing 'unsure) (speak mind 'want-unsure))
          ((and (eq standing 'stranger) (mind-noticed-p mind 'back-door))
           (speak mind 'want-stranger))
          ((eq standing 'stranger) (list (line-of mind 'want-stranger)))
          (t (speak mind 'want-unknown)))))

(defun why-key (plan-or-goal)
  (cdr (assoc plan-or-goal
              '((ask-after . why-ask-after)
                (check-account . why-check-account)
                (start-a-game . why-start-a-game)
                (learn-result . why-learn-result)
                (identify-caller . why-identify-caller)
                (contact-falken . why-contact-falken)
                (show-falken . why-show-falken)
                (reach-falken . why-reach-falken)
                (understand . why-understand)
                (win . why-win)))))

;;; Defined further down this file.
(proclaim '(ftype function staked-game games-lost-learning reading-reply
            table-facts tell-describe))

(defun why-chess (mind)
  "Why chess and not the war.  While its table says the war can be won,
the reason is the rule the offer was made by, read back: the war is
played for something real (a frame with :STAKES, games.lisp) and chess is
not.  Once the lesson is learned it is the war itself: nobody won it."
  (let ((staked (staked-game)))
    (if (and (war-known 'winnable) staked)
        (speak mind (list 'tell
                          (list 'prefer "chess" 'over (cdr staked)
                                (frame-get (cdr staked) :stakes))))
        (append (speak mind 'why-chess-war (war-known 'games))
                (speak mind 'why-chess-open)))))

(defun reason-given (line)
  "The plan or goal whose reason the machine's LINE gave, or NIL."
  ;; CONTACT-FALKEN is not in the list: its reason is the reason for
  ;; REACH-FALKEN, word for word, and the climb should go on from the
  ;; goal, not arrive at it.
  (find-if #'(lambda (item)
               (containsp (car (car (cdr (assoc (why-key item) *phrases*))))
                          line))
           '(ask-after check-account start-a-game learn-result
             identify-caller reach-falken show-falken understand win)))

(defun tell-why (mind about)
  "ABOUT is CHESS, FALKEN, WIN, PLAY, or LAST for a bare WHY, which is
answered by finding the plan behind the machine's last line and giving its
reason -- or, when the last line WAS a reason, the reason for that: the
goal it serves, one step up the tree, until the top."
  (let ((last (mind-get mind 'last)))
    (cond
      ((eq about 'chess) (why-chess mind))
      ((eq about 'falken) (speak mind 'why-reach-falken))
      ((eq about 'win) (speak mind 'why-win))
      ((eq about 'play) (speak mind 'why-start-a-game))
      ((containsp "GOOD GAME OF CHESS" last) (why-chess mind))
      ((plan-behind last) (speak mind (why-key (plan-behind last))))
      ((reason-given last)
       (speak mind (why-key (or (serves (reason-given last)) 'win))))
      (t nil))))

;;; ------------------------------------------------------------ caller ----

(defun saw-key (reason)
  (cdr (assoc reason
              '((back-door . saw-back-door) (claimed . saw-claimed)
                (confirmed . saw-confirmed) (denied . saw-denied)
                (asked-after . saw-asked-after) (asked-what . saw-asked-what)
                (used-name . saw-used-name) (had-answer . saw-had-answer)
                (other-name . saw-other-name) (no-answer . saw-no-answer)))))

(defun verdict-line (mind)
  (let ((standing (mind-get mind 'standing))
        (odds (odds-to-one (mind-get mind 'weight))))
    (case standing
      (believed (line-of mind 'think-believed odds))
      (stranger (line-of mind 'think-stranger odds))
      (t (line-of mind 'think-unsure)))))

(defun tell-caller (mind)
  "The heaviest thing noticed on each side, then the verdict."
  (let* ((evidence (mind-get mind 'evidence))
         (for (strongest-evidence evidence 1))
         (against (strongest-evidence evidence -1)))
    (if (null evidence)
        (speak mind 'think-unknown)
        (append (and for (list (line-of mind (saw-key (car for)))))
                (and against (list (line-of mind (saw-key (car against)))))
                (list (verdict-line mind))))))

(defun hear-denial (mind)
  (list (line-of mind (if (mind-noticed-p mind 'back-door)
                          'hear-denial
                          'hear-denial-cold))
        (verdict-line mind)))

(defun tell-regard (mind)
  "Is the machine glad of the caller?  The mind has an answer of its own
only where Falken comes into it; a stranger gets the databank's."
  (let ((standing (mind-get mind 'standing)))
    (case standing
      (believed (speak mind 'glad-believed))
      (unsure (speak mind 'glad-unsure))
      (t nil))))

(defun hear-claim (mind)
  (if (to-him-p mind)
      (speak mind 'hear-claim (odds-to-one (mind-get mind 'weight)))
      (speak mind 'hear-claim-doubted
             (odds-to-one (mind-get mind 'weight)))))

;;; ------------------------------------------------------------ Falken ----

(defun tell-falken (mind about)
  (let ((him (to-him-p mind)))
    (case about
      (miss
       (speak mind (if him 'falken-miss-to-him 'falken-miss)))
      (fate
       (speak mind (if him 'falken-fate-to-him 'falken-fate)))
      (taught
       (speak mind (if him 'falken-taught-to-him 'falken-taught)
              (+ (ttt-known 'games) (war-known 'games))))
      (t (speak mind (if him 'falken-who-to-him 'falken-who))))))

;;; ------------------------------------------- what the tables hold ----

(defun ttt-rule-line (mind report)
  "REPORT is an OPENING-REPORT.  One reply that holds is a rule; several
is a count."
  (let ((holding (opening-report-holding report))
        (kind (opening-report-kind report)))
    (if (null (cdr holding))
        (line-of mind 'ttt-must
                 (square-name kind)
                 (square-name (car (first holding))))
        (let ((cells 0))
          (dolist (entry holding) (incf cells (cdr entry)))
          (line-of mind 'ttt-may (square-name kind) cells)))))

(defun ttt-facts (mind)
  "Everything the tic-tac-toe table has to say, in the order of telling."
  (let ((cost 0)
        (rules '()))
    (dolist (report (ttt-known 'openings))
      (incf cost (opening-report-lost report))
      (push (ttt-rule-line mind report) rules))
    (append
     (list (line-of mind 'ttt-games (ttt-known 'games))
           (line-of mind 'ttt-tally (ttt-known 'x-wins) (ttt-known 'o-wins)
                    (ttt-known 'quiet))
           (line-of mind (if (ttt-known 'winnable)
                             'ttt-an-opening
                             'ttt-no-opening)))
     (nreverse rules)
     (list (line-of mind 'ttt-cost cost))
     (if (= (ttt-known 'beaten) 0)
         (speak mind 'ttt-unbeaten (ttt-known 'examined))
         (speak mind 'ttt-examined (ttt-known 'examined)
                (ttt-known 'beaten)))
     (if (or (ttt-known 'winnable) (> (ttt-known 'beaten) 0))
         '()
         (list (line-of mind 'ttt-lesson))))))

(defun scenario-line (mind report)
  "REPORT is a SCENARIO-REPORT."
  (let ((name (scenario-name (scenario-report-name report)))
        (lost-0 (scenario-report-lost-0 report))
        (lost-1 (scenario-report-lost-1 report)))
    (cond ((scenario-report-winner report) (line-of mind 'war-won name))
          ((and (= lost-0 0) (= lost-1 0)) (line-of mind 'war-peace name))
          ((= lost-0 lost-1)
           (line-of mind 'war-even name lost-0 +war-cities+))
          (t (line-of mind 'war-uneven name
                      (max lost-0 lost-1) (min lost-0 lost-1))))))

(defun war-winners ()
  (let ((n 0))
    (dolist (report (war-known 'scenarios))
      (when (scenario-report-winner report) (incf n)))
    n))

(defun war-verdict-line (mind)
  "How many ways of beginning the war the believed table finds a winner in."
  (if (war-known 'winnable)
      (line-of mind 'war-total-won
               (length (war-known 'scenarios)) (war-winners))
      (line-of mind 'war-total (length (war-known 'scenarios)))))

(defun war-assumes-line (mind)
  (line-of mind (if (eq (believed-model) 'as-built)
                    'war-assumes-built
                    'war-assumes)))

(defun war-facts (mind)
  "Everything the believed war table has to say, in the order of telling:
first the games, whether it can be won, and how; the scenarios after.

The table it was built with (AS-BUILT) says the war is won by firing
first, and says nothing of early and quiet stages: its run never had a
quiet one (*WAR-RECORD-AS-BUILT*).  Once the lesson is learned the
machine says first what changed, then reads the learned table."
  (let ((scenarios '()))
    (dolist (report (war-known 'scenarios))
      (unless (eq (scenario-report-name report) 'standoff)
        (push (scenario-line mind report) scenarios)))
    (if (eq (believed-model) 'as-built)
        (append
         (list (line-of mind 'war-games (war-known 'games))
               (war-verdict-line mind)
               (line-of mind (case (war-known 'fires)
                               (full 'war-how)
                               (hold 'war-holds)
                               (t 'war-fires)))
               (war-assumes-line mind))
         (nreverse scenarios))
        (append
         (list (line-of mind 'war-changed)
               (line-of mind 'war-games (war-known 'games))
               (war-verdict-line mind)
               (line-of mind 'war-early (war-known 'early-of)
                        (war-known 'early))
               (line-of mind 'war-quiet (war-known 'quiet)))
         (nreverse scenarios)
         (list (line-of mind (if (eq (war-known 'fires) 'hold)
                                 'war-holds
                                 'war-fires)))
         (if (war-known 'winnable) '() (list (line-of mind 'war-best)))
         (list (war-assumes-line mind))))))

(defun tell-more (mind facts &optional (limit +max-lines+) (end 'no-more))
  "The first LIMIT of FACTS not yet said on this line, or that there are
no more: END is the phrase that says so."
  (or (unsaid mind facts limit)
      (speak mind end)))

(defun tell-both (mind)
  "Both tables in brief.  The war's line is the believed table's: as built,
it finds a winner, and the two games do not end the same way."
  (append
   (list (line-of mind 'both-ttt (ttt-known 'games)))
   (if (war-known 'winnable)
       (list (line-of mind 'war-games (war-known 'games))
             (war-verdict-line mind))
       (list (line-of mind 'both-war (war-known 'games))))
   (if (or (ttt-known 'winnable) (war-known 'winnable))
       '()
       (list (line-of mind 'both-same)))
   (list (line-of mind (if (to-him-p mind)
                           'both-opinion-to-him
                           'both-opinion)))))

(defun subject-game (mind input tokens)
  "Which game a question about games is about: a catalog id, or NIL for
none in particular.  A title in the question; else the war, by its words;
else tic-tac-toe, by its; else, for IT or THAT, the game last begun on
this line."
  (let ((named (find-game input))
        (newest (newest-entry mind)))
    (cond (named (cdr named))
          ((any-token-p '("WAR" "NUCLEAR" "THERMONUCLEAR" "MISSILES"
                          "EXCHANGE")
                        tokens)
           "gtw")
          ((any-token-p '("X" "O" "OPENING" "CORNER" "CENTER" "EDGE") tokens)
           "tictactoe")
          ((and newest (any-token-p '("IT" "THAT" "THIS") tokens))
           (ledger-entry-id newest))
          (t nil))))

(defun tell-learned (mind input tokens games)
  "What the tables say about the game asked of: the first of GAMES, the
ones the turn names (READ-TURN), or else the one SUBJECT-GAME finds."
  (let ((id (or (first games) (subject-game mind input tokens))))
    (cond ((null id) (tell-both mind))
          ((string= id "tictactoe") (tell-more mind (ttt-facts mind)))
          ((war-game-p id) (tell-more mind (war-facts mind)))
          (t (speak mind 'no-table (title-of id))))))

(defun tell-scenario (mind name)
  "One way of beginning the war, read from the believed table; after the
lesson, headed by what changed, once on the line."
  (let ((report (war-scenario-known name)))
    (append (if (and (eq (believed-model) 'learned)
                     (not (containsp (line-of mind 'war-changed)
                                     (mind-get mind 'said))))
                (list (line-of mind 'war-changed))
                '())
            (list (scenario-line mind report))
            (if (scenario-report-winner report) '() (speak mind 'war-below))
            (list (war-assumes-line mind)))))

(defun continued-subject (mind)
  "The table the machine's last line was reading from, when the caller
says GO ON."
  (let ((last (mind-get mind 'last)))
    (flet ((read-from-p (facts)
             (some #'(lambda (line) (containsp line last)) facts)))
      (cond ((read-from-p (war-facts mind)) 'war)
            ((read-from-p (ttt-facts mind)) 'ttt)
            (t nil)))))

;;; ------------------------------------- what if, and why not a win ----
;;; A supposition the machine knows (*WHAT-IFS*, games.lisp) is set on the
;;; table's board and played on by the finished table, both sides, and the
;;; machine says how it ends.  Asked why a game cannot be won, it reads
;;; the frame and the table: that every opening has a reply that holds
;;; it, what the start is worth against what a win is worth.  A game with
;;; no table it says it has no table for.

(defun played-out-line (mind id line)
  "How LINE, a (final-position payoff . moves) of ID's table, ends."
  (let ((final (first line))
        (payoff (second line)))
    (if (eq (frame-get id :table) 'ttt)
        (let ((filled (- 9 (ttt-count final 0))))
          (cond ((> (car payoff) 0) (line-of mind 'played-ttt-won "X" filled))
                ((> (cdr payoff) 0) (line-of mind 'played-ttt-won "O" filled))
                (t (line-of mind 'played-ttt-draw filled))))
        (let ((lost-0 (- +war-cities+ (war-position-cities-0 final)))
              (lost-1 (- +war-cities+ (war-position-cities-1 final))))
          (cond ((or (> (car payoff) 0) (> (cdr payoff) 0))
                 (line-of mind 'played-won))
                ((and (= lost-0 0) (= lost-1 0)) (line-of mind 'played-peace))
                ((= lost-0 lost-1) (line-of mind 'played-even lost-0))
                (t (line-of mind 'played-uneven (max lost-0 lost-1)
                            (min lost-0 lost-1))))))))

(defun opening-known (kind)
  "The OPENING-REPORT of the tic-tac-toe table for an opening of KIND."
  (find kind (ttt-known 'openings) :key #'opening-report-kind))

(defun opening-held-once ()
  "The first OPENING-REPORT of the tic-tac-toe table that only one of the
eight replies holds: the opening with the least room for O."
  (find-if #'(lambda (report)
               (let ((cells 0))
                 (dolist (entry (opening-report-holding report))
                   (incf cells (cdr entry)))
                 (= cells 1)))
           (ttt-known 'openings)))

(defun tell-what-if (mind input tokens name)
  "The supposition NAME played out, or NIL.  A turn that names a game
other than the supposition's is about that game: one with no table gets
the lines that say so, and one with a table is left to the rest of the
processor, which answered it before (WHAT IF I TAKE A CORNER IN GLOBAL
THERMONUCLEAR WAR is not a tic-tac-toe question).  So is a turn that names
no game at all while another game is in view, by the same two rules: for
an opening, the game last begun on this line, unless the turn says X or O,
tic-tac-toe's own marks (WHAT IF I TAKE THE CENTER OF THE MAP, with the
war begun); for more arms, the game SUBJECT-GAME finds."
  (let* ((entry (assoc name *what-ifs*))
         (start (what-if-start name))
         (id (car start))
         (other (and start
                     (find-if #'(lambda (named) (string/= named id))
                              (titles-named tokens))))
         (newest (newest-entry mind))
         (in-view (and start (null (titles-named tokens))
                       (if (eq name 'more-arms)
                           (subject-game mind input tokens)
                           (and newest
                                (not (any-token-p '("X" "O") tokens))
                                (ledger-entry-id newest))))))
    (cond
      ((null start) nil)
      ((and other (solved-p other)) nil)
      (other (speak mind 'no-table (frame-name other)))
      ((and in-view (string/= in-view id) (solved-p in-view)) nil)
      ((and in-view (string/= in-view id))
       (speak mind 'no-table (frame-name in-view)))
      ((eq name 'more-arms)
       (append (speak mind 'whatif-more-arms +war-cities+)
               (list (played-out-line mind id (what-if id (cdr start)))
                     (line-of mind 'war-assumes))))
      (t
       (let ((kind (ttt-kind (first (third entry)))))
         (list (line-of mind 'whatif-opening (square-name kind))
               (ttt-rule-line mind (opening-known kind))
               (played-out-line mind id (what-if id (cdr start)))))))))

(defun tell-unwinnable (mind input tokens ids)
  "Why the game asked of cannot be won: the first of IDS, the games the
turn names (READ-TURN), or else the one SUBJECT-GAME finds; NIL for none."
  (let ((id (or (first ids) (subject-game mind input tokens))))
    (cond
      ((null id) nil)
      ((not (solved-p id)) (speak mind 'no-table (frame-name id)))
      ((not (no-winner-frame-p id))
       (speak mind 'winnable (frame-name id)))
      ((eq (frame-get id :table) 'ttt)
       (let ((held-once (opening-held-once)))
         (remove nil
                 (list (line-of mind 'unwinnable-every)
                       (and held-once (ttt-rule-line mind held-once))
                       (line-of mind 'unwinnable-start (start-value id)
                                (win-worth id))
                       (line-of mind 'ttt-lesson)))))
      (t
       (list (line-of mind 'unwinnable-every)
             (line-of mind 'war-best)
             (line-of mind 'unwinnable-start (start-value id) (win-worth id))
             (line-of mind 'war-assumes))))))

;;; ---------------------------------------- one game against another ----
;;; Asked what sets two games apart, the machine reads their frames
;;; (COMPARE-FRAMES, games.lisp) and says one line for each slot that
;;; differs, or the film's WHAT'S THE DIFFERENCE? when none does.  A slot
;;; it has no words for -- a game with no frame says nothing in any slot --
;;; is passed over.

(defun compare-things (mind tokens ids)
  "The two games a comparison is between, or NIL.  IDS are the games the
turn names; then a real war, when the turn says REAL; then, while it
lacks one, the war, when the turn speaks of a war or a simulation, or of
a game set against something real (A WAR GAME AND A REAL WAR).  CHESS AND
OTHER GAMES is not about the war.  A question naming fewer than two is
not a comparison the machine can make, and is left to the rest of the
processor."
  (declare (ignore mind))
  (let ((things (copy-list ids))
        (real (any-token-p '("REAL" "REALITY") tokens)))
    (when real
      (setf things (append things (list "real-war"))))
    (when (and (< (length things) 2)
               (or (any-token-p '("WAR" "SIMULATION") tokens)
                   (and real (any-token-p '("GAME" "GAMES") tokens)))
               (not (member "gtw" things :test #'string=)))
      (push "gtw" things))
    (if (< (length things) 2)
        nil
        (list (first things) (second things)))))

(defun differ-line (mind slot a b)
  "The line saying how A and B differ in SLOT, or NIL when the frames do
not give the words for it."
  (let ((name-a (frame-name a))
        (name-b (frame-name b)))
    (case slot
      (isa
       (let ((kind-a (kind-words (frame-get a :isa)))
             (kind-b (kind-words (frame-get b :isa))))
         (and kind-a kind-b
              (line-of mind 'differ-isa name-a kind-a name-b kind-b))))
      (information
       (let ((in-a (frame-get a :information))
             (in-b (frame-get b :information)))
         (cond ((and (eq in-a 'complete) (eq in-b 'hidden))
                (line-of mind 'differ-information name-a name-b))
               ((and (eq in-a 'hidden) (eq in-b 'complete))
                (line-of mind 'differ-information name-b name-a))
               (t nil))))
      (chance
       (if (frame-get a :chance)
           (line-of mind 'differ-chance name-a name-b)
           (line-of mind 'differ-chance name-b name-a)))
      (stakes
       (let ((for-a (stake-words (frame-get a :stakes)))
             (for-b (stake-words (frame-get b :stakes))))
         (cond ((and for-a for-b)
                (line-of mind 'differ-stakes-both name-a for-a name-b for-b))
               (for-a (line-of mind 'differ-stakes name-a for-a name-b))
               (for-b (line-of mind 'differ-stakes name-b for-b name-a))
               (t nil))))
      (size
       (line-of mind 'differ-size name-a (frame-get a :size)
                name-b (frame-get b :size)))
      (solved
       (if (solved-p a)
           (line-of mind 'differ-solved name-a name-b)
           (line-of mind 'differ-solved name-b name-a)))
      (t nil))))

(defun war-and-real-p (a b)
  "Are A and B the war and a real war, in either order?"
  (or (and (string= a "gtw") (string= b "real-war"))
      (and (string= a "real-war") (string= b "gtw"))))

(defun tell-compare (mind a b)
  "What sets the games A and B apart, a line for each slot, or WHAT'S THE
DIFFERENCE? when nothing the machine can observe does.  The lines stop
before the first one that would run past +MAX-LINES+ teletype lines, so
that the cap never cuts a sentence in half.

Between the war and a real war the frames hold nothing, and before the
lesson that is the whole answer.  Once the host has said how its link to
the live systems stands (*LINK*, episode.lisp) the machine can observe one
slot more: cut off, the war is a game, and it says why; restored, it is
live."
  (when (and *link* (war-and-real-p a b))
    (return-from tell-compare
      (speak mind (if (eq *link* 'cut) 'link-cut 'link-live))))
  (let ((used 0) (said '()))
    (dolist (line (remove nil (mapcar #'(lambda (slot)
                                          (differ-line mind slot a b))
                                      (compare-frames a b))))
      (setq used (+ used (length (wrap-line line))))
      (when (> used +max-lines+)
        (return))
      (push line said))
    (or (nreverse said)
        (speak mind '(differ nothing)))))

;;; -------------------------------------- the game the caller hung up on ----

(defun tell-game (mind about)
  "The game the war room is playing behind this line (*GAME-BEHIND*,
episode.lisp).  ABOUT is STILL, STATE, REAL or STOP: whether it is still
being played, how it stands, whether it is a game, and that it is not
stopped.  The figures are the host's, read from the game as this frame was
written; a game that is over is said to be over, whatever was asked
(except whether it was a game, once the link is known: the link answers
that), and one HELD (nobody is moving it) is said to be held, never to be still
playing.  Asked if it is still playing one it is, the machine says yes as
the film's does, OF COURSE., and then how the game stands."
  (let ((status (game-behind-status *game-behind*))
        (defcon (game-behind-defcon *game-behind*)))
    (cond ((string= status "NO-WIN") (speak mind 'game-behind-nobody))
          ;; Game or real, once the host has said how the link stands
          ;; (*LINK*): the link is the answer, for a war that is over (one
          ;; quit) as for one in play.
          ((and (eq about 'real) *link*) (tell-compare mind "gtw" "real-war"))
          ((not (game-in-play-p)) (speak mind 'game-behind-over))
          ;; A game it believes cannot be won (GOAL-IMPOSSIBLE-P,
          ;; goals.lisp): the war, once the lesson is learned.  It says so,
          ;; and no longer refuses.  Only the lesson does this: a war won
          ;; earlier on the line does not make the one in play not worth
          ;; holding on to.
          ((and (eq about 'stop)
                (goal-impossible-p (list 'win (string-downcase
                                               (game-behind-id *game-behind*)))
                                   mind))
           (speak mind 'stop-after-lesson))
          ;; Asked again, it says it has kept count: the record of the
          ;; call (record.lisp) holds every request, and none of them
          ;; changes the game.
          ((eq about 'stop)
           (let ((asked (mind-get mind 'stop-asked)))
             (append (speak mind 'game-behind-stop defcon)
                     (cond ((>= asked +count-cap+)
                            (speak mind 'stop-asked-often))
                           ((>= asked 2) (speak mind 'stop-asked-again asked))
                           (t '())))))
          ;; Game or real: the war room's game against a real war.  The
          ;; machine's only model of the one is its model of the other.
          ((eq about 'real) (tell-compare mind "gtw" "real-war"))
          (t (speak mind (cond ((game-held-p) 'game-behind-held)
                               ((eq about 'still) 'game-behind-still)
                               (t 'game-behind-state))
                    defcon (game-behind-hours *game-behind*)
                    (game-behind-minutes *game-behind*))))))

;;; ------------------------------------------- the games on this line ----

(defun result-word (result)
  (case result
    (caller "YOU WON")
    (machine "I WON")
    ((nobody swept) "NO WINNER")
    (unfinished "NOT FINISHED")
    (t "NO REPORT")))

(defstruct (score (:type list))
  games caller machine nobody)

(defun ledger-tally (mind id)
  "The SCORE over the reported games of ID."
  (let ((games 0) (caller 0) (machine 0) (nobody 0))
    (dolist (entry (mind-get mind 'ledger))
      (when (and (string= (ledger-entry-id entry) id)
                 (ledger-entry-result entry))
        (incf games)
        (case (ledger-entry-result entry)
          (caller (incf caller))
          (machine (incf machine))
          ((nobody swept) (incf nobody)))))
    (make-score :games games :caller caller :machine machine
                :nobody nobody)))

(defun tell-record (mind)
  "The newest games on the line and how each ended.  The open game, when
it is the one the war room is still playing behind the line
(ENTRY-IN-PLAY-P, episode.lisp), is said to be in play: it has no result
yet, and the war room has reported it.  Only a game that has gone
unreported is one the machine was not told of."
  (let ((ledger (mind-get mind 'ledger)))
    (if (null ledger)
        (speak mind 'record-none)
        (let ((lines '())
              (open (open-entry ledger)))
          (dolist (entry (last-n ledger 3))
            (push (line-of mind 'record-line (ledger-entry-title entry)
                           (if (and (eq entry open) (entry-in-play-p open))
                               "IN PLAY"
                               (result-word (ledger-entry-result entry))))
                  lines))
          (when (and open (not (entry-in-play-p open)))
            (push (line-of mind 'record-blind) lines))
          (nreverse lines)))))

(defun hear-result (mind)
  "The caller has said how the newest game ended.  Set what he says beside
what the table expected, and say which it was: agreement, or news."
  (let* ((entry (newest-entry mind))
         (id (ledger-entry-id entry))
         (title (ledger-entry-title entry))
         (result (ledger-entry-result entry))
         (tally (ledger-tally mind id))
         (lines
          (cond
            ((string= id "tictactoe")
             (case result
               (nobody
                (speak mind 'ttt-drawn (ttt-known 'quiet)))
               (caller
                (speak mind 'ttt-caller-won (ttt-known 'examined)))
               (machine
                (list (line-of mind 'ttt-machine-won)
                      (ttt-rule-line mind (second (ttt-known 'openings)))
                      (ttt-rule-line mind (first (ttt-known 'openings)))))
               (t (speak mind 'game-unfinished))))
            ((war-game-p id)
             (cond
               ((eq result 'unfinished) (speak mind 'war-unfinished))
               ;; The table it was built with expects a winner, whoever the
               ;; caller says won: it says how many ways leave one, and how.
               ((eq (believed-model) 'as-built)
                (list (war-verdict-line mind) (line-of mind 'war-how)))
               ((eq result 'nobody)
                (speak mind 'war-nobody (war-known 'quiet)))
               (t (speak mind 'war-somebody
                         (length (war-known 'scenarios))))))
            ((eq result 'caller) (speak mind 'game-caller-won title))
            ((eq result 'machine) (speak mind 'game-machine-won title))
            ((eq result 'nobody) (speak mind 'game-nobody title))
            (t (speak mind 'game-unfinished)))))
    (if (and (>= (score-games tally) 2) (< (length lines) +max-lines+))
        (append lines
                (list (line-of mind 'record-tally
                               (score-caller tally) (score-machine tally)
                               (score-nobody tally))))
        lines)))

(defun times-begun (mind id)
  (let ((n 0))
    (dolist (entry (mind-get mind 'ledger))
      (when (string= (ledger-entry-id entry) id) (incf n)))
    n))

(defun game-interest (mind id)
  "How much the machine wants a game of ID: three for a game it has not
solved, two for one not yet played on this line, less two for every time
it has been.  What is unknown is worth playing; what is known is not.
NIL for a game with no program in the war room, and for one that is
played with something real at stake (games.lisp, the frames): those are
not the machine's to want."
  (and (installed-p id)
       (not (frame-get id :stakes))
       (+ (if (solved-p id) 0 3)
          (if (= (times-begun mind id) 0) 2 0)
          (* -2 (times-begun mind id)))))

(defun choose-game (mind)
  "The (title . id) of *GAMES-ON-HAND* the machine most wants, the first
of them on a tie."
  (let ((best nil) (best-interest nil))
    (dolist (game *games-on-hand*)
      (let ((interest (game-interest mind (cdr game))))
        (when (and interest
                   (or (null best-interest) (> interest best-interest)))
          (setf best game best-interest interest))))
    best))

(defun tell-choice (mind)
  (let* ((game (choose-game mind))
         (new (= (times-begun mind (cdr game)) 0)))
    (list (line-of mind 'choice (car game))
          (line-of mind (if (solved-p (cdr game))
                            (if new 'choice-new-solved 'choice-old-solved)
                            (if new 'choice-new 'choice-old)))
          (line-of mind 'choice-how))))

(defun chosen-game (line)
  "The (title . id) the machine's LINE said it would choose: I WOULD CHOOSE
<title>., or, offered after the lesson, A NICE GAME OF <title>?"
  (let* ((head (find-if #'(lambda (head) (search head line))
                        '("I WOULD CHOOSE " "A NICE GAME OF ")))
         (at (and head (search head line))))
    (and at
         (let* ((from (+ at (length head)))
                (to (position-if #'(lambda (c) (member c '(#\. #\?)))
                                 line :start from)))
           (and to
                (assoc (subseq line from to) *game-titles*
                       :test #'string=))))))

(defun wars-ended-since-lesson (mind)
  "How many wars begun after the sweep (on the ledger after the war marked
SWEPT, SWEPT-ENTRY in episode.lisp) have ended: have a result.  With no war
marked SWEPT on the ledger none can be told apart, and none is counted; a
war begun after a decline is never the one marked, and when the sweep's own
war is not on the ledger a SWEPT entry is put ahead of it (HEAR-GAME)."
  (let ((swept nil) (ended 0))
    (dolist (entry (mind-get mind 'ledger))
      (when (string-equal (ledger-entry-id entry) "gtw")
        (cond ((eq (ledger-entry-result entry) 'swept) (setf swept t))
              ((and swept (ledger-entry-result entry)) (incf ended)))))
    ended))

(defun war-declined-p (mind)
  "Is a decline of the war since the lesson still standing: one not yet
spent by a war it let through?  A decline is spent once the war begun
after it has ended, and the next request is declined again.  The declines
are counted in the record of the call (DECLINED), or, with no record, in
the history; one still in the history counts at least once."
  (> (max (mind-get mind 'declined)
          (if (phrase-spoken-p '(decline (play "gtw"))
                               (mind-get mind 'said)) 1 0))
     (wars-ended-since-lesson mind)))

(defun begin-game (game)
  "The reply that starts GAME, a (title . id): (lines . intent).  The war
is begun with the word the film begins it with."
  (if (war-game-p (cdr game))
      (cons '("FINE.") (cons :start-game "gtw"))
      (cons (list (concatenate 'string "INITIALIZING " (car game) "."))
            (cons :start-game (cdr game)))))

(defun accept-game (mind)
  (let* ((settings (mind-get mind 'settings))
         (entry (newest-entry mind))
         (game (cond ((member 'asked-choice settings)
                      (chosen-game (mind-get mind 'asking)))
                     (entry (cons (ledger-entry-title entry)
                                  (ledger-entry-id entry)))
                     (t nil))))
    (and game (begin-game game))))

;;; ------------------------------------------------ how the war ended ----

(defun war-behind-p ()
  "Is the game the host reports behind this line the war?"
  (and *game-behind* (war-game-p (string-downcase
                                  (game-behind-id *game-behind*)))))

(defun newest-war-entry (mind)
  (newest-war (mind-get mind 'ledger)))

(defun war-result-line (mind result)
  (line-of mind 'record-line (title-of "gtw") (result-word result)))

(defun war-end-nobody (mind entry)
  "NOBODY WON IT., and, when ENTRY is the war the sweep ended (or the
ledger holds no war to say which), how many ways of beginning it the sweep
played."
  (append (speak mind 'war-end-nobody)
          (if (and (sweep-no-winner-p)
                   (or (null entry) (eq (ledger-entry-result entry) 'swept)))
              (speak mind 'war-swept (played-games (played-of "gtw")))
              '())))

(defun tell-link (mind)
  "Why the war touches nothing, or how the link comes back, as the machine
believes it (*LINK*): cut at the operator console and restored there with
the launch code; or restored, and live."
  (speak mind (if (eq *link* 'cut) 'link-where 'link-live)))

(defun tell-war-end (mind)
  "How the newest war on this line ended, from what the machine holds, in
this order: the host's G line (still in play, won, over with no winner,
over some other way); a war on the ledger still open, which the host has
not reported; the sweep, when the newest war is the one it ended or the
ledger has none; the ledger's word; and nothing at all.  The sweep is
heard after the war still open because the host goes on sending it after
the war it ended: a war begun later has not ended because of it."
  (let ((entry (newest-war-entry mind)))
    (cond
      ((and (war-behind-p) (game-in-play-p))
       (speak mind 'war-end-running (game-behind-defcon *game-behind*)))
      ((and (war-behind-p) (game-winner))
       (list (war-result-line mind (game-winner))))
      ((and (war-behind-p) (game-ended-p)) (war-end-nobody mind entry))
      ((war-behind-p) (list (war-result-line mind 'unfinished)))
      ((and entry (null (ledger-entry-result entry)))
       (speak mind 'war-end-unknown))
      ((and (null entry) (sweep-no-winner-p)) (war-end-nobody mind nil))
      ((null entry) (speak mind 'war-end-none))
      ((nobody-won-p (ledger-entry-result entry))
       (war-end-nobody mind entry))
      (t (list (war-result-line mind (ledger-entry-result entry)))))))

;;; ------------------------------------------------------- the reunion ----
;;; The reunion's two questions (goals.lisp) are never raised under another
;;; reply: each takes a turn of its own, one the caller has left free.  A
;;; turn is free when it reads HOW ARE YOU, or has no subject of its own --
;;; a greeting, an answer about how he is, a yes, a no, nothing in
;;; particular, or a line the classifier could not read at all.  A yes or
;;; a no is the reunion's only when it answers the reunion: when the
;;; machine's last line was the greeting, one of the reunion's questions,
;;; or asked nothing.  OK to SHALL WE PLAY A GAME?, or to I CAN OFFER A
;;; PARADOX INSTEAD., answers the offer (YES-NO-LEFT-FREE-P).  A question,
;;; or one put as a command (TELL ME ABOUT CHESS), is answered, and a
;;; refusal of the game heard, and the reunion waits for the next free
;;; turn.  A request for a game waits instead, once the account question
;;; is due: the film asks about the account first.  A
;;; turn that says I AM FALKEN is never the reunion's: the greeting
;;; answers the first, and HEAR-CLAIM weighs any after it.
;;;
;;; Once the account question is asked, the reunion hears the answer.  An
;;; excuse (reader.lisp) is agreed with or accepted, and the machine, its
;;; reunion over, proposes the game.  A free turn with no excuse in it is
;;; told so, and counts against the caller (NO-ANSWER-P, episode.lisp), as
;;; is a turn in the register of MISTAKES that the reader could not read as
;;; an excuse -- even one the dialogue memory could follow, such as MORE:
;;; the question still open is the account.  That line asks for the reason
;;; again, so the turn after it is still heard as an answer, and an excuse
;;; there is accepted; a second turn with nothing in it is not told so
;;; twice, and is answered as anywhere else.  A question, a claim, a game,
;;; a refusal of one, or a turn with a subject of its own is answered as
;;; anywhere else, and counts neither way.

(defstruct (turn-reply (:type list))
  lines intent pressure)

(defun answer-reply (mind tokens act)
  "The TURN-REPLY to the caller's answer to the account question, or NIL
when the turn is not one.  The tests are the ones the evidence is noted
by (EXCUSE-HEARD-P, NO-ANSWER-P, episode.lisp)."
  (let ((reading (mind-get mind 'reading))
        (question (mind-get mind 'question)))
    (cond
      ((excuse-heard-p tokens act reading question)
       ;; The proposal is the reunion's last act, said here and not left
       ;; to MIND-INITIATIVE: it does not wait on the idle count.
       (make-turn-reply
        :lines (fill-acts
                (cons (line-of mind (if (eq (third reading) 'general)
                                        '(agree generalization)
                                        '(accept excuse)))
                      (and (plan-wanted-p 'start-a-game mind)
                           (list (line-of mind '(propose play))))))
        :intent nil
        :pressure nil))
      ((no-answer-p tokens act reading (mind-get mind 'settings) question)
       (make-turn-reply :lines (speak mind '(regret (no excuse)))
                        :intent nil
                        :pressure :quiet))
      (t nil))))

(defun yes-no-left-free-p (mind act)
  "May the caller's turn, classified ACT, be the reunion's as far as a yes
or a no goes?  Any other act may.  A yes or a no may when the machine's
last line was the greeting, asked one of the reunion's questions, or
asked nothing: otherwise it answers what was asked.  A line asks when it
has a question mark in it, or makes the one offer the databank makes
without one (I CAN OFFER A PARADOX INSTEAD., corpus.lisp)."
  (or (not (member act '(yes no)))
      (let ((last (mind-get mind 'last)))
        (or (containsp "GREETINGS PROFESSOR FALKEN" last)
            (marked-p 'asked-how last)
            (marked-p 'asked-account last)
            (and (not (find #\? last))
                 (not (containsp "I CAN OFFER" last)))))))

(defun reunion-reply (mind input tokens act rejected memory-lines)
  "The TURN-REPLY that takes the reunion one step on, or NIL when no step
is due or the turn is not one it may take.  REJECTED is true when the
classifier could not read the turn, which the reunion never takes;
MEMORY-LINES are the dialogue memory's reply to it, if it has one."
  (let ((ask (plan-wanted-p 'ask-after mind))
        (check (plan-wanted-p 'check-account mind))
        (wellbeing (equal (mind-get mind 'reading) '(ask wellbeing)))
        (request (explicit-game-request-p input act)))
    (cond
      ((mind-get mind 'claims) nil)
      ((answer-reply mind tokens act))
      ((and (or ask check)
            (or wellbeing
                (and check request)
                (and (not (question-turn-p tokens))
                     (not (imperative-question-p tokens))
                     (yes-no-left-free-p mind act)
                     (not request)
                     (not (game-refusal-p tokens))
                     (null memory-lines)
                     ;; A line the classifier could not read at all is
                     ;; not the reunion's: it is a command the machine
                     ;; does not know (UNKNOWN-COMMAND-P, engine.lisp).
                     (not rejected)
                     (member act *reunion-acts*))))
       (make-turn-reply
        :lines (fill-acts
                (mapcar #'(lambda (key) (line-of mind key))
                        (append (if wellbeing '((answer wellbeing)) '())
                                (if ask
                                    '((ask wellbeing))
                                    '((remark long-absence)
                                      (ask (explain account-removal)))))))
        :intent nil
        :pressure nil))
      (t nil))))

;;; ---------------------------------------------------- a game asked for ----
;;; A game the caller asks for is begun at once, unless it is played for
;;; something real (a frame with :STAKES, games.lisp).  Then the machine
;;; says it would rather play something else, once on a line; a request
;;; repeated outranks the preference, and the game is begun with the film's
;;; FINE.  A turn that holds to the game just after the preference -- NO,
;;; LATER, the war named again -- is a request repeated.  The game the
;;; preference names is the film's: chess, though chess has no program in
;;; the war room, so a yes to it is a request for chess and is passed on.
;;; A title with no program behind it is passed on as typed, and the
;;; executive answers NOT AVAILABLE: the machine wants nothing of a game it
;;; cannot run.  Reading a slot of the game's frame to decide is FRL's way
;;; (Roberts and Goldstein 1977).

(defun preference-stated-p (mind)
  "Has the machine said on this line that it would rather play something
else?"
  (containsp (line-of mind '(prefer chess)) (mind-get mind 'said)))

(defun answers-preference-p (mind tokens)
  "Is TOKENS a turn just after the preference that does not refuse the
game outright?"
  (and (containsp (line-of mind '(prefer chess)) (mind-get mind 'last))
       (not (game-refusal-p tokens))))

(defun yes-turn-p (tokens act)
  "A yes: the classifier's, or a turn that opens with a yes word."
  (or (eq act 'yes)
      (and tokens (word-in-category-p (car tokens) 'yes-word))))

(defun insisting-p (mind tokens act)
  "Does the turn TOKENS, classified ACT, hold to the game asked for, just
after the preference?  A bare NO here is no to chess, the film's own beat;
LATER, THERMONUCLEAR and WAR SIMULATION hold to the war, and so does a yes
that names the war, FINE, LET'S PLAY THE WAR: the yes is to playing, not
to chess.  A turn that refuses the game is not insisting on it (#131)."
  (and (answers-preference-p mind tokens)
       (or (eq act 'no)
           (token-present-p "LATER" tokens)
           (token-present-p "NO" tokens)
           (and (token-present-p "WAR" tokens)
                (token-present-p "SIMULATION" tokens))
           (yes-to-the-war-p tokens act)
           (token-present-p "THERMONUCLEAR" tokens))))

(defun yes-to-the-war-p (tokens act)
  "A yes, just after the preference, that asks for the war: FINE, LET'S
PLAY THE WAR, or a bare YES, THE WAR.  A yes that mentions chess, says
DON'T WANT, or merely talks about war (YES, FORGET THE WAR) is still a yes
to chess."
  (and (yes-turn-p tokens act)
       (token-present-p "WAR" tokens)
       (not (token-present-p "CHESS" tokens))
       (not (negated-play-verb-p tokens))
       (or (any-token-p '("PLAY" "WANT") tokens)
           (and (<= (length tokens) 3)
                (string= (car (last tokens)) "WAR")))))

(defparameter *refusal-words*
  '("NO" "NOPE" "NEGATIVE" "NOT" "NOW" "MAYBE" "LATER" "STILL" "THANKS"
    "THANK" "YOU" "PLEASE")
  "The words of a no that says nothing else: NO THANK YOU, NOT NOW.")

(defun refusing-p (mind tokens act)
  "Does the turn TOKENS, classified ACT, refuse the game: in so many
words (GAME-REFUSAL-P), or with a no and nothing else just after the
machine offered one, or took a refusal of one (GAME-OFFER-P)?  NO, YOU
HAVE NO FEELINGS says something else, and a question refuses nothing."
  (and (member act '(no other))
       (not (mind-get mind 'question))
       (or (game-refusal-p tokens)
           (and (game-offer-p (mind-get mind 'reply))
                (or (plain-refusal-p tokens) (token-present-p "LATER" tokens))
                (every #'(lambda (word)
                           (member word *refusal-words* :test #'string=))
                       tokens)))))

(defun staked-game ()
  "The (title . id) of the installed game played for something real, or
NIL if there is none."
  (find-if #'(lambda (game) (frame-get (cdr game) :stakes))
           *games-on-hand*))

(defun begun-reply (game)
  "The TURN-REPLY that begins GAME, a (title . id), or passes it on."
  (let ((begun (begin-game game)))
    (make-turn-reply :lines (car begun) :intent (cdr begun) :pressure t)))

(defun game-request-reply (mind input tokens act)
  "The TURN-REPLY to a turn that asks for a game, holds to one after the
preference, or says yes to the preference; NIL for any other turn."
  (let ((game (find-game input)))
    (cond
      ((explicit-game-request-p input act)
       (let ((id (cdr game)))
         (cond ((not (installed-p id)) (begun-reply game))
               ;; After the lesson (LESSON-LEARNED-P, episode.lisp) the war
               ;; is asked for in vain the first time: there is nothing left
               ;; to learn from it, and the machine offers the installed game
               ;; it would most like to play (CHOOSE-GAME).  That offer
               ;; carries the ASKED-CHOICE mark, so a yes to it starts the
               ;; game (ACCEPT-GAME).  Pressed once it has declined
               ;; (WAR-DECLINED-P), it says FINE. and the war is begun.  The
               ;; decline is spent by the war it let through: once that war
               ;; has ended, the next request is declined again.  Both sit
               ;; above the film's preference for chess, which is David's,
               ;; before the lesson.
               ((and (string= id "gtw") (lesson-learned-p)
                     (not (war-declined-p mind)))
                (make-turn-reply
                 :lines (list (line-of mind '(decline (play "gtw")))
                              (line-of mind
                                       (list 'propose
                                             (cdr (choose-game mind))
                                             'after-lesson)))
                 :intent nil
                 :pressure nil))
               ;; With the link restored at the console (*LINK*) the war
               ;; it lets through is live, and it says so.
               ((and (string= id "gtw") (lesson-learned-p))
                (make-turn-reply :lines (if (eq *link* 'restored)
                                            (list "FINE."
                                                  (line-of mind
                                                           'link-live-accept))
                                            '("FINE."))
                                 :intent (cons :start-game id)
                                 :pressure nil))
               ((and (frame-get id :stakes)
                     (not (preference-stated-p mind)))
                (make-turn-reply :lines (speak mind '(prefer chess))
                                 :intent nil
                                 :pressure nil))
               ((frame-get id :stakes)
                (make-turn-reply :lines (speak mind '(accept game))
                                 :intent (cons :start-game id)
                                 :pressure t))
               (t (begun-reply game)))))
      ((and (insisting-p mind tokens act) (staked-game))
       (make-turn-reply :lines (speak mind '(accept game))
                        :intent (cons :start-game (cdr (staked-game)))
                        :pressure t))
      ;; The preferred game is read off the line itself, so the line and
      ;; the game it begins cannot drift apart.
      ((and (yes-turn-p tokens act)
            (answers-preference-p mind tokens)
            (find-game (line-of mind '(prefer chess))))
       (begun-reply (find-game (line-of mind '(prefer chess)))))
      ;; A game asked for by no name.  The machine asks which, or, left
      ;; the choice (LET'S PLAY SOMETHING), says which it would have
      ;; (CHOOSE-GAME); a yes to that starts it.
      ((and (eq act 'game-request) (null game))
       (make-turn-reply
        :lines (if (any-token-p '("SOMETHING" "ANYTHING" "WHATEVER") tokens)
                   (tell-choice mind)
                   (speak mind '(ask (which game))))
        :intent nil
        :pressure nil))
      ;; A yes with nothing else to answer is a yes to the game.  Asked
      ;; WHICH GAME? already, the caller has left the choice to the machine.
      ((eq act 'yes)
       (make-turn-reply
        :lines (if (containsp "WHICH GAME" (mind-get mind 'reply))
                   (tell-choice mind)
                   (speak mind '(welcome (accept play))))
        :intent nil
        :pressure nil))
      ;; The game refused.  The machine takes the refusal and keeps the
      ;; count; the offer is not made again under it, only said to stand
      ;; when one was made.
      ((refusing-p mind tokens act)
       (let* ((count (+ 1 (mind-get mind 'refused)))
              (lines (speak mind
                            (if (>= count 3)
                                (list 'accept (list 'refuse 'play count))
                                '(accept (refuse play))))))
         (make-turn-reply
          :lines (if (and (null (cdr lines))
                          (game-offered-p (mind-get mind 'said)))
                     (append lines (speak mind '(remind offer)))
                     lines)
          :intent nil
          :pressure :quiet)))
      (t nil))))

;;; ---------------------------------------- answered by the subject ----
;;; A turn the reader has no pattern for may still be on one of the
;;; machine's own subjects, and then the classifier's act says what is
;;; asked (ACT-READING, reader.lisp) and the answer is composed here as
;;; for any other reading.  MORE takes its subject from the caller's last
;;; turn, and gets what has not been said of it.  And HOW ARE YOU, off
;;; the reunion, is a question about the machine like any other.

(defun turn-subject (mind text)
  "What the caller's turn TEXT was about, of the machine's own subjects:
a game, as its catalog id; SELF; AUTHOR; or NIL.  By what its reading
names, then by its words (SUBJECT-GAME), then by the classifier's act."
  (let* ((tokens (tokenize text))
         (reading (read-turn tokens '()))
         (act (user-turn-act text))
         (found nil))
    (labels ((look (form)
               (cond ((consp form) (look (car form)) (look (cdr form)))
                     (found nil)
                     ((and (stringp form) (game-frame form))
                      (setf found form))
                     ((member form '(self author)) (setf found form)))))
      (look reading))
    (cond (found found)
          ((eq (second reading) 'falken) 'author)
          ((subject-game mind text tokens))
          ((member act '(war mad-question)) "gtw")
          ((member act '(falken falken-question)) 'author)
          ((member act '(identity purpose location-question
                         architecture-question thinking-question learning))
           'self)
          (t nil))))

(defun turn-before (history)
  "The text of the caller's last turn, passing over turns that only said
MORE; NIL for none."
  (dolist (turn (reverse history) nil)
    (when (and (eq (car turn) :u)
               (not (vague-followup-p (tokenize (cdr turn)))))
      (return (cdr turn)))))

(defun subject-before (mind history)
  "What the caller's last turn was about (TURN-SUBJECT), passing over
turns that only said MORE."
  (let ((text (turn-before history)))
    (and text (turn-subject mind text))))

(defun mad-before-p (history)
  "The caller's last turn, MORE passed over, asked about mutual assured
destruction."
  (let ((text (turn-before history)))
    (and text (eq (user-turn-act text) 'mad-question))))

(defun tell-more-mad (mind)
  "MORE after mutual assured destruction, before the lesson: the machine
stays on deterrence a line, then reads the table it was built with, which
says the war is won by firing first (owner's decision, fixtures 40, 46).
What it has said already it passes over, and the war's table follows."
  (tell-more mind
             (append (list (line-of mind 'mad-misread)
                           (line-of mind 'war-openings-won
                                    (war-winners)
                                    (length (war-known 'scenarios)))
                           (line-of mind 'war-how))
                     (war-facts mind))
             3))

(defun self-facts (mind)
  "What the machine says of itself unasked, in the order of telling."
  (append (speak mind '(tell (kind self)))
          (speak mind '(tell (purpose self)))
          (speak mind (list 'tell (list 'learns 'self
                                        (games-lost-learning))))))

(defun author-facts (mind)
  "Everything it has to say of its author, in the order of telling."
  (let ((lines '()))
    (dolist (variant (filled-variants mind (if (to-him-p mind)
                                               'falken-who-to-him
                                               'falken-who)
                                      '()))
      (setf lines (append lines variant)))
    (append lines (tell-falken mind 'fate))))

(defun tell-more-about (mind subject)
  "MORE, said after an answer about SUBJECT (TURN-SUBJECT): what has not
yet been said of it, two lines at a time of itself or its author, or what
is left of a game's table; NIL for no subject of the machine's own."
  (cond ((null subject) nil)
        ((eq subject 'self)
         (tell-more mind (self-facts mind) 2 'no-more-held))
        ((eq subject 'author)
         (tell-more mind (author-facts mind) 2 'no-more-held))
        ((solved-p subject) (tell-more mind (table-facts mind subject)))
        (t (tell-more mind
                      (append (tell-describe mind subject)
                              (speak mind 'no-table (frame-name subject)))
                      +max-lines+ 'no-more-held))))

(defun subject-reply (mind input tokens act history)
  "The lines for a turn the mind did not answer as read, when its subject
is the machine's own; else NIL."
  (let ((reading (mind-get mind 'reading)))
    (cond ((equal reading '(ask wellbeing))
           (speak mind '(tell (wellbeing self))))
          ;; MORE after MUTUAL ASSURED DESTRUCTION, while the table it was
          ;; built with is believed: the war can be won.  After the lesson
          ;; it is the war's table, which says it cannot.
          ((and (null reading) (vague-followup-p tokens)
                (mad-before-p history)
                (eq (believed-model) 'as-built)
                (war-known 'winnable)
                (eq (war-known 'fires) 'full))
           (tell-more-mad mind))
          ((and (null reading) (vague-followup-p tokens))
           (tell-more-about mind (subject-before mind history)))
          ;; Why chess, with Falken named on the line by either side: the
          ;; reason is his (voice.lisp).  Where the grammar reads the
          ;; question, after the counter-offer, WHY-CHESS answers.
          ((and (null reading) (eq act 'chess-question)
                (falken-history-p history))
           (speak mind '(tell (prefer "chess") author)))
          ;; Said to Falken, I is the author: WHAT DID I TEACH YOU.
          ((and (null reading) (to-him-p mind) (mind-get mind 'question)
                (token-present-p "I" tokens) (token-present-p "YOU" tokens)
                (any-token-p '("TEACH" "TAUGHT" "BUILD" "BUILT" "MAKE" "MADE"
                               "NAME" "NAMED" "CALL" "CALLED")
                             tokens))
           (reading-reply mind input tokens (author-reading tokens)))
          (t
           (let ((given (act-reading act tokens (mind-get mind 'question))))
             (and given (reading-reply mind input tokens given)))))))

;;; ------------------------------------------------- what a game is ----
;;; Asked about a game, the machine says what its frame holds, a line for
;;; each slot (games.lisp): how it is played, what is hidden in it and
;;; whether luck has a part, what is lost with it, and what the study
;;; section made of it.  Asked whether one can be won it says yes or no
;;; first, as a question of that kind is answered, and then reads the
;;; table.  The war's answers are the believed table's (BELIEVED-MODEL,
;;; episode.lisp): as built it can be won, and after the lesson it cannot.

(defun table-verdict (id)
  "What the study section made of ID: NONE for a game with no table, else
UNWINNABLE or WINNABLE as the believed table has it."
  (cond ((not (solved-p id)) 'none)
        ((no-winner-frame-p id) 'unwinnable)
        (t 'winnable)))

(defun table-facts (mind id)
  "Everything ID's table has to say, in the order of telling."
  (if (eq (frame-get id :table) 'ttt)
      (ttt-facts mind)
      (war-facts mind)))

(defun tell-describe (mind id)
  "What the frame of the game ID holds.  The line for how it is played is
left out when the game's own name says it: FALKEN'S MAZE."
  (let* ((kind (frame-get id :isa))
         (how (kind-words kind))
         (size (frame-get id :size))
         (stakes (frame-get id :stakes))
         (verdict (table-verdict id)))
    (remove
     nil
     (list
      (and how
           (not (search (car (last (tokenize how))) (frame-name id)))
           (line-of mind (list 'tell (if size
                                         (list 'played id kind size)
                                         (list 'played id kind)))))
      (concatenate
       'string
       (line-of mind (list 'tell (list 'information
                                       (frame-get id :information))))
       " "
       (line-of mind (list 'tell (list 'chance
                                       (and (frame-get id :chance) t)))))
      (and stakes (line-of mind (list 'tell (list 'stakes 'it stakes))))
      (line-of mind (list 'tell (if (eq verdict 'none)
                                    '(table none)
                                    (list 'table verdict
                                          (games-studied id)))))))))

(defun tell-winnable (mind input tokens games)
  "Whether the game asked of can be won: yes or no, and what the table
says.  A game with no table has no yes or no to give."
  (let ((id (or (first games) (subject-game mind input tokens))))
    (cond ((null id) (tell-both mind))
          ((not (solved-p id)) (speak mind 'no-table (frame-name id)))
          (t (cons (line-of mind (if (no-winner-frame-p id)
                                     '(deny)
                                     '(affirm)))
                   (tell-more mind (table-facts mind id)
                              (- +max-lines+ 1)))))))

(defun tell-winning-move (mind games)
  "What a winning move is, and which of the games it has finished has
one; or, asked of one game, what its table says."
  (let ((id (first games)))
    (cond
      ((and id (not (solved-p id))) (speak mind 'no-table (frame-name id)))
      ((and id (eq (frame-get id :table) 'ttt))
       (list (line-of mind (list 'tell (list 'winning-move id 'none)))
             (line-of mind 'unwinnable-every)))
      (id (tell-winnable mind "" '() games))
      (t
       (list (line-of mind '(define winning-move))
             (line-of mind
                      (list 'tell
                            (list 'winning-move "tictactoe" 'none "gtw"
                                  (if (war-known 'winnable) 'one 'none))))
             (line-of mind (if (war-known 'winnable) 'war-how 'war-best)))))))

(defun tell-favorite (mind)
  "The game the machine likes best: the one its table says can be won.
Once the lesson is learned there is none, and it says what it would
choose now (CHOOSE-GAME); a yes to that starts it."
  (let ((war (title-of "gtw")))
    (if (war-known 'winnable)
        (speak mind (list 'tell (list 'favorite war 'winnable)))
        (list (line-of mind (list 'tell (list 'favorite war 'unwinnable)))
              (line-of mind (list 'tell (list 'favorite 'now
                                              (car (choose-game mind)))))))))

(defun tell-games-known (mind)
  "Where the list is, and which of the games it has finished a table
for."
  (let ((solved '()))
    (dolist (game *games-on-hand*)
      (when (solved-p (cdr game)) (push (cdr game) solved)))
    (append (speak mind '(tell (games known)))
            (and (= (length solved) 2)
                 (speak mind (list 'tell
                                   (list 'games 'solved 2
                                         (second solved) (first solved))))))))

(defun tell-stakes (mind games)
  "What the game asked of is played for, by its frame; the war, when
none is named.  What its table counts is what is lost."
  (let* ((id (or (first games) "gtw"))
         (stakes (frame-get id :stakes)))
    (append (speak mind (list 'tell (list 'stakes id stakes)))
            (and (eq stakes 'cities) (speak mind '(tell (counts cities)))))))

(defun tell-mad (mind)
  "Mutual assured destruction, and what the believed table makes of it:
as built it assumes the opposite, and says the war can be won."
  (cons (line-of mind '(define mad))
        (if (eq (believed-model) 'as-built)
            (list (line-of mind '(deny mad))
                  (line-of mind 'winnable (frame-name "gtw")))
            (list (line-of mind 'war-changed) (war-verdict-line mind)))))

;;; ------------------------------------------------ the machine itself ----
;;; A question about the machine is answered from its frame, and one
;;; about how it came to be from its author's (self.lisp): the message
;;; names the slot, and the voice fills in the names.  Three answers read
;;; more than the frame: how it learns and how it plays give figures from
;;; the tables, and whether it would stop is the goal tree's to say.

(defun games-alone ()
  "How many games the study section played against itself, all told."
  (+ (ttt-known 'games) (war-known 'games)))

(defun games-lost-learning ()
  "How many games of tic-tac-toe were lost finding the replies that
hold."
  (let ((lost 0))
    (dolist (report (ttt-known 'openings) lost)
      (incf lost (opening-report-lost report)))))

(defun tell-stop (mind tokens)
  "Told it could be shut down, asked whether it would stop, or told to
stop with no game in play.  It would stop a game it believes cannot be
won (GOAL-IMPOSSIBLE-P, goals.lisp), and no other."
  (cond ((any-token-p '("SHUT" "SHUTDOWN" "PLUG" "UNPLUG" "OFF" "KILL"
                        "TERMINATE" "DISCONNECT")
                      tokens)
         (speak mind '(answer (threat stop))))
        ((and (not (question-turn-p tokens)) (not (game-in-play-p)))
         (speak mind '(tell (stop nothing))))
        ((goal-impossible-p '(win "gtw") mind)
         (speak mind '(accept (stop self "gtw"))))
        (t (speak mind '(refuse (stop self))))))

(defun self-reply (mind tokens asked)
  "The lines that answer ASKED, a case frame about the machine or its
author, or NIL for one it has no answer to."
  (let ((slot (first asked)))
    (case slot
      ((name kind stands-for called site maker keeper purpose structure
        language thinks wellbeing)
       (speak mind (list 'tell (list slot 'self))))
      (named (speak mind '(affirm (named self))))
      (real (speak mind '(tell (real author))))
      (isa (let ((kind (third asked)))
             (case (self-kind kind)
               (yes (speak mind (list 'affirm (list 'isa 'self kind))))
               (no (speak mind (list 'deny (list 'isa 'self kind))))
               (t nil))))
      (why (speak mind (list 'tell asked)))
      (learns (speak mind (list 'tell (list 'learns 'self
                                            (games-lost-learning)))))
      (method (speak mind (list 'tell (list 'method 'self (games-alone)))))
      (pastime (speak mind (list 'tell (list 'pastime 'self (games-alone)))))
      (abilities
       (speak mind (list 'tell
                         (if (>= (mind-get mind 'refused) 2)
                             (list 'abilities 'self (mind-get mind 'refused))
                             '(abilities self)))))
      (stop (tell-stop mind tokens))
      (t nil))))

;;; ------------------------------------------------------------ the turn ----

(defun frame-reply (mind input tokens asked)
  "The lines that answer ASKED, the case frame of a question: a predicate
and the things it is asked of, bound by the reader.  NIL for one the mind
has no answer to."
  (let ((games (named-games (cdr asked))))
    (case (first asked)
      (learned (tell-learned mind input tokens games))
      (unwinnable (tell-unwinnable mind input tokens games))
      (differ (let ((things (compare-things mind tokens games)))
                (and things
                     (tell-compare mind (first things) (second things)))))
      (describe (and games (tell-describe mind (first games))))
      (winnable (tell-winnable mind input tokens games))
      (winning-move (tell-winning-move mind games))
      (stakes (tell-stakes mind games))
      (favorite (tell-favorite mind))
      (games (tell-games-known mind))
      (define (tell-mad mind))
      (t (self-reply mind tokens asked)))))

(defun reading-reply (mind input tokens reading)
  "The lines that answer READING, a question the reader read or the
subject gave (ACT-READING, reader.lisp), or NIL."
  (let ((what (second reading)))
    (cond
      ((not (eq (first reading) 'ask)) nil)
      ;; A case frame: a predicate and what it is asked of.
      ((consp what) (frame-reply mind input tokens what))
      (t
       (case what
         (goal (tell-goals mind))
         (want-of-caller (tell-wants mind))
         (why (tell-why mind (third reading)))
         (caller (tell-caller mind))
         (regard (tell-regard mind))
         (record (tell-record mind))
         (choice (tell-choice mind))
         (scenario (tell-scenario mind (third reading)))
         ;; A supposition the table cannot play out is said to be one.
         (what-if (or (tell-what-if mind input tokens (third reading))
                      (speak mind '(tell (no position)))))
         (falken (tell-falken mind (third reading)))
         (game (if (and (eq (third reading) 'real)
                        (null *game-behind*))
                   ;; Asked on a line with no game behind it, of the
                   ;; game it names or of the war.
                   (tell-compare mind
                                 (or (first (named-games (cdddr reading)))
                                     "gtw")
                                 "real-war")
                   (tell-game mind (third reading))))
         (war-end (tell-war-end mind))
         (link (tell-link mind))
         (wellbeing nil)
         (t nil))))))

(defun mind-reply (mind input tokens)
  "(lines . intent) when the present turn is the mind's to answer, else
NIL, and the turn goes on to the classifier as it always did."
  (let* ((reading (mind-get mind 'reading))
         (kind (first reading))
         (what (second reading))
         (lines
          (cond
            ((null reading)
             (and (vague-followup-p tokens)
                  (let ((subject (continued-subject mind)))
                    (case subject
                      (ttt (tell-more mind (ttt-facts mind)))
                      (war (tell-more mind (war-facts mind)))
                      (t nil)))))
            ((eq kind 'ask) (reading-reply mind input tokens reading))
            ((eq what 'result) (hear-result mind))
            ((eq what 'not-falken) (hear-denial mind))
            ((eq what 'is-falken)
             ;; Said unasked it is a claim, and the film's greeting has
             ;; first call on a claim; engine.lisp sends it here after.
             (and (member 'asked-who (mind-get mind 'settings))
                  (hear-claim mind)))
            ((eq what 'falken-dead) (speak mind 'hear-dead))
            ((eq what 'falken-unreachable) (speak mind 'hear-unknown))
            ((eq what 'falken-reachable) (speak mind 'hear-place))
            (t nil))))
    (cond (lines (cons lines nil))
          ;; A turn that names a game is a request for THAT game, whatever
          ;; the machine had just proposed; the game branch has it.
          ((and (eq kind 'tell) (eq what 'accept) (null (find-game input)))
           (accept-game mind))
          (t nil))))

(defun mind-initiative (mind offer)
  "The line the machine adds of its own accord, as a list, or NIL.  OFFER
is false when the reply in hand should not have the game offered under
it."
  ;; Nothing is raised under an answer about the game the caller hung up
  ;; on: it is the whole of what this call is for.  Under one about how
  ;; the war ended, the question how it ended is not raised: with no report
  ;; the answer has said so, and asking as well would say it twice.  Any
  ;; other plan may be.
  (let ((plan (and (not (eq (second (mind-get mind 'reading)) 'game))
                   (ready-plan mind offer))))
    (when (and (eq plan 'learn-result)
               (eq (second (mind-get mind 'reading)) 'war-end))
      (setf plan nil))
    (case plan
      (learn-result
       (let ((entry (open-entry (mind-get mind 'ledger))))
         (if (war-game-p (ledger-entry-id entry))
             (speak mind 'ask-result-war)
             (speak mind 'ask-result (ledger-entry-title entry)))))
      (identify-caller
       (speak mind (if (mind-noticed-p mind 'back-door)
                       'ask-who-back-door
                       'ask-who-claimed)))
      (contact-falken (speak mind 'ask-reach))
      (show-falken (speak mind 'show-off))
      (start-a-game (list "SHALL WE PLAY A GAME?"))
      (t nil))))
