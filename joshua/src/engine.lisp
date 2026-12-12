;;;; engine.lisp -- the Falken Dialogue Processor (F.D.P.)
;;;;
;;;; Period language, period-computable math, anachronistic ideas -- the
;;;; project's interpretation of "Falken was a genius".  Heritage and
;;;; anachronisms, honestly labeled:
;;;;
;;;;   ELIZA (1966, period)  -- tokenizing, templates
;;;;   PARRY (1972, period)  -- affect variables shaping the reply
;;;;   naive Bayes act classifier       -- 1700s math, 1990s NLP idea
;;;;   stop-word reject option (period) -- Chow's reject rule (1970) over a
;;;;                                       SMART-style stop list (1971)
;;;;   TF-IDF cosine retrieval          -- Salton's VSM (1975) turned into
;;;;                                       retrieval-augmented dialogue (2020s)
;;;;   Markov generation, second order  -- Shannon (1948) math, 1990s idea
;;;;
;;;; Deterministic: the only randomness is an LCG seeded from the dialogue
;;;; history, so golden fixtures hold (the same rule the Fortran games
;;;; follow).  Everything is Common Lisp as it stood in 1984: defun/defvar,
;;;; lists, hash tables -- no CLOS, no LOOP incantations.

(in-package :joshua)

;;; Defined in mind.lisp and its fellows, which load after this file and
;;; are called from RESPOND at the foot of it.
(proclaim '(ftype function make-mind mind-get mind-reply mind-initiative
            hear-claim game-in-play-p speak reunion-reply
            turn-reply-lines turn-reply-intent turn-reply-pressure
            lesson-learned-p war-declined-p line-of choose-game))

;;; ---------------------------------------------------------------- rng ----
;;; LCG, same constants the period C libraries used. Seeded from history.

(defvar *rng-state* 1)

(defun seed-rng (string)
  (let ((h 5381))                       ; times 33, plus the next character
    (dotimes (i (length string))
      (setf h (mod (+ (* h 33) (char-code (char string i))) 2147483647)))
    (setf *rng-state* (max h 1))))

(defun next-rand (n)
  (setf *rng-state* (mod (+ (* *rng-state* 1103515245) 12345) 2147483648))
  (mod (floor *rng-state* 65536) n))

(defun pick (list)
  (if (null (cdr list)) (car list) (nth (next-rand (length list)) list)))

;;; ----------------------------------------------------------- tokenizer ----

(defun tokenize (string)
  (let ((tokens '()) (word '()))
    (dotimes (i (length string))
      (let ((c (char-upcase (char string i))))
        (if (or (alphanumericp c) (char= c #\-) (char= c #\'))
            (push c word)
            (when word
              (push (coerce (nreverse word) 'string) tokens)
              (setf word '())))))
    (when word (push (coerce (nreverse word) 'string) tokens))
    (nreverse tokens)))

(defun join (tokens)
  (if (null tokens)
      ""
      (reduce #'(lambda (a b) (concatenate 'string a " " b)) tokens)))

(defun last-n (list n)
  "The last N elements of LIST, or all of LIST when it has fewer.  LAST
itself takes a list and nothing else, and gives back its last cons."
  (nthcdr (max 0 (- (length list) n)) list))

;;; ------------------------------------------------ naive Bayes classifier ----
;;; Trained once at load time over *ACT-EXAMPLES*. Laplace smoothing.

(defvar *bayes-classes* '())   ; one BAYES-CLASS per act

;;; A record in this processor is a plain list, its slots in the order the
;;; DEFSTRUCT gives them; :TYPE LIST only gives the positions names.
(defstruct (bayes-class (:type list))
  act counts total examples)    ; word counts, words in all, examples
(defvar *bayes-vocab* (make-hash-table :test 'equal))
(defvar *bayes-total-examples* 0)

(defun train-bayes ()
  (setf *bayes-classes* '() *bayes-total-examples* 0)
  (clrhash *bayes-vocab*)
  (dolist (entry *act-examples*)
    (let ((act (car entry))
          (counts (make-hash-table :test 'equal))
          (total 0)
          (n 0))
      (dolist (example (cdr entry))
        (incf n)
        (incf *bayes-total-examples*)
        (dolist (w (tokenize example))
          (incf (gethash w counts 0))
          (incf total)
          (setf (gethash w *bayes-vocab*) t)))
      (push (make-bayes-class :act act :counts counts :total total
                              :examples n)
            *bayes-classes*)))
  (setf *bayes-classes* (nreverse *bayes-classes*)))

(defvar *stop-word-table* (make-hash-table :test 'equal))

(defun build-stop-words ()
  (clrhash *stop-word-table*)
  (dolist (w *stop-words*)
    (setf (gethash w *stop-word-table*) t)))

(defun stop-word-p (word)
  (and (gethash word *stop-word-table*) t))

(defun content-evidence-p (tokens)
  "T when at least one token is BOTH in the classifier's vocabulary AND not a
function word.  This is the reject option a bag-of-words naive Bayes has no
other way to get: it ignores every out-of-vocabulary token, so a turn like
ARE YOU LONELY is scored on ARE and YOU alone and lands on whichever act's
examples happen to be densest in those.  The threshold is zero -- a verdict
needs SOME evidence, not a tuned amount of it -- so nothing here is fitted to
a particular turn."
  (some #'(lambda (w) (and (gethash w *bayes-vocab*) (not (stop-word-p w))))
        tokens))

(defun classify-act-argmax (tokens)
  (let ((vocab (hash-table-count *bayes-vocab*))
        (best nil)
        (best-score nil))
    (dolist (class *bayes-classes*)
      (let* ((act (bayes-class-act class))
             (counts (bayes-class-counts class))
             (total (bayes-class-total class))
             (n (bayes-class-examples class))
             (score (log (/ n *bayes-total-examples*))))
        (dolist (w tokens)
          (when (gethash w *bayes-vocab*)
            (setf score (+ score
                           (log (/ (+ (gethash w counts 0) 1)
                                   (+ total vocab)))))))
        (when (or (null best-score) (> score best-score))
          (setf best-score score best act))))
    (or best 'other)))

(defun classify-act (tokens)
  "The Bayes argmax, or OTHER when the turn carries no content evidence at
all.  GUARDED-ACT sees the reject as a plain OTHER raw act -- OTHER is
unguarded, so it stands -- and a turn the classifier had no business reading
keeps no act of its own."
  (if (content-evidence-p tokens)
      (classify-act-argmax tokens)
      'other))

(defun topic-present-p (topic topics)
  (and (member topic topics :test #'eq) t))

;;; ------------------------------------------------- TF-IDF retrieval ----
;;; The databank: each knowledge snippet becomes a normalized tf-idf vector;
;;; the query is scored by cosine. Falken's retrieval-augmented scripting.

(defvar *doc-vectors* '())     ; one DOC-VECTOR per databank line

(defstruct (doc-vector (:type list))
  topic line weights norm)      ; WEIGHTS is word -> weight
(defvar *idf* (make-hash-table :test 'equal))

(defun build-retrieval ()
  (setf *doc-vectors* '())
  (clrhash *idf*)
  (let ((n (length *knowledge*))
        (df (make-hash-table :test 'equal)))
    (dolist (doc *knowledge*)
      (let ((seen (make-hash-table :test 'equal)))
        (dolist (w (tokenize (second doc)))
          (unless (gethash w seen)
            (setf (gethash w seen) t)
            (incf (gethash w df 0))))))
    (maphash #'(lambda (w count)
                 (setf (gethash w *idf*) (log (/ n (+ 1 count)))))
             df)
    (dolist (doc *knowledge*)
      (let ((vec (make-hash-table :test 'equal))
            (norm 0.0))
        (dolist (w (tokenize (second doc)))
          (incf (gethash w vec 0.0) (max (gethash w *idf* 0.0) 0.01)))
        (maphash #'(lambda (w weight)
                     (declare (ignore w))
                     (incf norm (* weight weight)))
                 vec)
        (push (make-doc-vector :topic (first doc) :line (second doc)
                               :weights vec :norm (sqrt norm))
              *doc-vectors*)))
    (setf *doc-vectors* (nreverse *doc-vectors*))))

(defun dot-product-step (word weight docvec add)
  (let ((d (gethash word docvec)))
    (when d (funcall add (* weight d)))))

(defun retrieve (tokens &optional topics)
  "Best (topic . line) by cosine similarity, or NIL below threshold."
  (let ((qvec (make-hash-table :test 'equal))
        (qnorm 0.0)
        (best nil)
        (best-score 0.12))               ; relevance threshold
    (dolist (w tokens)
      (incf (gethash w qvec 0.0) (max (gethash w *idf* 0.0) 0.0)))
    (maphash #'(lambda (w weight)
                 (declare (ignore w))
                 (incf qnorm (* weight weight)))
             qvec)
    (when (> qnorm 0.0)
      (setf qnorm (sqrt qnorm))
      (dolist (doc *doc-vectors*)
        (when (or (null topics)
                  (topic-present-p (doc-vector-topic doc) topics))
          (let ((dot 0.0))
            (maphash #'(lambda (w weight)
                         (dot-product-step w weight (doc-vector-weights doc)
                                           #'(lambda (x) (incf dot x))))
                     qvec)
            (let ((score (/ dot (* qnorm (doc-vector-norm doc)))))
              (when (> score best-score)
                (setf best-score score
                      best (cons (doc-vector-topic doc)
                                 (doc-vector-line doc)))))))))
    best))

;;; ------------------------------------------------ Markov generation ----
;;; Shannon's word approximations (1948), second order, over the musing
;;; corpus.  Musing lines, seeded by history.

(defvar *trigrams* (make-hash-table :test 'equal))  ; W1 W2 -> word after, or :END
(defvar *openings* (make-hash-table :test 'equal))  ; WORD -> opening pairs
(defvar *databank-words* (make-hash-table :test 'equal)) ; see KNOWN-WORD-P

(defconstant +musing-hops+ 12)       ; words drawn after the opening pair
(defconstant +musing-length+ 58)     ; a databank line's length, at most

(defun pair-key (first-word second-word)
  (concatenate 'string first-word " " second-word))

(defun chain-words (text)
  "TEXT as the chain's words: TOKENIZE's words, except that a comma stays
on the word before it.  The comma is part of the sentence: WHILE YOU THINK,
I PLAY A THOUSAND GAMES has to come back out with it, and THINK, closing a
clause is not the THINK another sentence might go on from."
  (let ((words '()) (word '()))
    (dotimes (i (length text))
      (let ((c (char-upcase (char text i))))
        (cond ((or (alphanumericp c) (char= c #\-) (char= c #\'))
               (push c word))
              (word
               (when (char= c #\,) (push c word))
               (push (coerce (nreverse word) 'string) words)
               (setf word '())))))
    (when word (push (coerce (nreverse word) 'string) words))
    (nreverse words)))

(defun split-sentences (text)
  "TEXT cut at its full stops -- one list of chain words per sentence.

A line is not always one sentence (I DO NOT SLEEP. THE SIMULATIONS RUN ALL
NIGHT.), and a chain that ran across a full stop was half of where the
salad came from (#161).  The chain is trained per sentence, so it cannot
start in one and finish in the next."
  (let ((out '())
        (start 0))
    (dotimes (i (length text))
      (let ((c (char text i)))
        (when (or (char= c #\.) (char= c #\:) (char= c #\?))
          (let ((words (chain-words (subseq text start i))))
            (when words (push words out)))
          (setf start (+ i 1)))))
    (let ((words (chain-words (subseq text start))))
      (when words (push words out)))
    (nreverse out)))

(defun bare-word (word)
  "WORD without the comma CHAIN-WORDS may have left on it."
  (string-right-trim "," word))

(defun learn-sentence (words)
  "Every three words in a row, and the opening pair under each word of the
sentence long enough to start a musing from."
  (do ((rest words (cdr rest)))
      ((null (cdr rest)))
    (push (if (cddr rest) (third rest) :end)
          (gethash (pair-key (first rest) (second rest)) *trigrams*)))
  (when (cdr words)
    (let ((opening (cons (first words) (second words)))
          (seen '()))
      (dolist (w words)
        (let ((key (bare-word w)))
          (unless (or (<= (length key) 3) (member key seen :test #'string=))
            (push key seen)
            (push opening (gethash key *openings*))))))))

(defun build-markov ()
  "The chain learns from the musing corpus alone (see the note above
*MUSING-CORPUS* for why not the databank too).  The reader's known words
(KNOWN-WORD-P) are still the databank's, the words of a knowledge sentence
that another word follows, exactly as when the chain learned from it, and
retrieval reads *KNOWLEDGE* alone (BUILD-RETRIEVAL): the musing corpus
moves nothing but the musings."
  (clrhash *trigrams*)
  (clrhash *openings*)
  (clrhash *databank-words*)
  (dolist (doc *knowledge*)
    (dolist (sentence (split-sentences (second doc)))
      (dolist (w (butlast sentence))
        (setf (gethash (bare-word w) *databank-words*) t))))
  (dolist (doc *musing-corpus*)
    (dolist (sentence (split-sentences (second doc)))
      (learn-sentence sentence))))

(defun markov-musing (tokens)
  "A sentence the chain draws, on a theme of the caller's, or NIL.

The first word of the input the corpus knows (four letters or more) chooses
where to begin: the opening of one of the sentences that hold that word.
From that pair on, every word is drawn from the TWO before it, and the end
of a sentence is one of the things that can be drawn.  Second order is the
fix of #161: a first-order chain leaves one sentence and finishes in another
wherever the two share a single word, which is how WHEN HUMANS PLAY ALWAYS
DRAWS. reached a visitor.  Shannon printed exactly this comparison in 1948.

A musing is spoken only when the chain draws the end of a sentence.  One
still going after +MUSING-HOPS+ words is dropped, not closed with a full
stop where it stood (WINDOW NOT THE MACHINE THAT CANNOT LOSE CANNOT. was
the last of those), and so is one longer than a databank line, or shorter
than three words.  It used to begin at the caller's word itself, in the
middle of a sentence, and said PLAY BADLY WHEN AFRAID. to I DO NOT WANT TO
PLAY A GAME; beginning where a sentence begins is what keeps it English.

The chain draws on its own copy of the generator, so the reply around it
is picked the same whatever the corpus holds."
  (let ((*rng-state* *rng-state*)
        (start (find-if #'(lambda (w)
                            (and (> (length w) 3) (gethash w *openings*)))
                        tokens)))
    (when start
      (let* ((opening (pick (gethash start *openings*)))
             (words (list (cdr opening) (car opening)))
             (ended nil))
        (dotimes (i +musing-hops+)
          (unless ended
            (let ((next (pick (gethash (pair-key (second words) (first words))
                                       *trigrams*))))
              (cond ((eq next :end) (setf ended t))
                    ((null next) (return-from markov-musing nil))
                    (t (push next words))))))
        (when (and ended (>= (length words) 3))
          (let ((line (join (nreverse words))))
            ;; A musing the caller has just typed is not a musing, it is a
            ;; parrot: I DON'T WANT GLOBAL THERMONUCLEAR WAR once drew
            ;; GLOBAL THERMONUCLEAR WAR. back, and a caller who types
            ;; I DO NOT GUESS could draw I DO NOT GUESS. now.  Dropping it
            ;; drops the frame's line, which is what an empty slot has
            ;; always done.  TOKENIZE has already upcased these tokens; the
            ;; commas are the chain's, not the caller's.
            (unless (or (>= (length line) +musing-length+)
                        (search (remove #\, line) (join tokens)))
              (concatenate 'string line "."))))))))

;;; -------------------------------------------------------- affect state ----
;;; PARRY heritage: mood derived (deterministically) from the whole history.

(defun history-text (history role)
  "Concatenated text of one ROLE (:u or :a) across HISTORY."
  (let ((acc ""))
    (dolist (turn history)
      (when (eq (car turn) role)
        (setf acc (concatenate 'string acc " " (string-upcase (cdr turn))))))
    acc))

(defun last-assistant (history)
  (let ((found (cdr (find :a history :key #'car :from-end t))))
    (if found (string-upcase found) "")))

(defun containsp (needle haystack)
  "T when NEEDLE occurs anywhere in HAYSTACK, letters inside a word
included.  Only for the machine's own text: finding one of its lines, or a
phrase of one, in what it has said.  What the caller typed is read with
WORD-RUN-P, because a substring test reads THE BRIDGE DISPLAY as a request
to PLAY BRIDGE (#266)."
  (and (search needle haystack :test #'char=) t))

(defun word-run-p (phrase tokens)
  "T when PHRASE's words stand in TOKENS as consecutive whole tokens: a
title of two words is the two words side by side, and CHESS is not found
in CHESSBOARD.  PHRASE is read by TOKENIZE, as the caller's turn was, so
CHESS. and CHESS? are CHESS and FALKEN'S MAZE is FALKEN'S then MAZE."
  (let ((words (tokenize phrase)))
    (and words (search words tokens :test #'string=) t)))

(defun last-user (history)
  (let ((found (cdr (find :u history :key #'car :from-end t))))
    (if found (string-upcase found) "")))

(defun token-present-p (word tokens)
  (and (member word tokens :test #'string=) t))

(defun any-token-p (words tokens)
  (some #'(lambda (word) (token-present-p word tokens)) words))

(defun all-token-p (words tokens)
  (every #'(lambda (word) (token-present-p word tokens)) words))

(defun rule-clause-p (clause tokens)
  (let ((kind (car clause))
        (values (cdr clause)))
    (case kind
      (:any (any-token-p values tokens))
      (:all (all-token-p values tokens))
      (t nil))))

(defun domain-rule-p (rule tokens)
  (every #'(lambda (clause) (rule-clause-p clause tokens)) (cdr rule)))

(defun rule-domain-act (tokens)
  "The planner's keyword routing: the first *DOMAIN-RULES* entry whose
clauses all hold, or NIL.  A rule reads the turn and nothing else.  A rule
that also consulted the Bayes verdict would be a guard wearing a rule's
clothes, and would shadow the real guard below (#157)."
  (car (find-if #'(lambda (rule) (domain-rule-p rule tokens)) *domain-rules*)))

(defun guarded-act (tokens raw-act)
  "RAW-ACT, or OTHER when *ACT-GUARDS* lists it and none of its content
tokens is present.  Unlisted acts pass through untouched.  This is the only
place the Bayes verdict is second-guessed; *DOMAIN-RULES* route on the turn
alone, so a guard is never shadowed by a rule for the same act (#157)."
  (let ((guard (assoc raw-act *act-guards*)))
    (if (and guard (not (any-token-p (cdr guard) tokens)))
        'other
        raw-act)))

(defun domain-act (tokens raw-act)
  "Keyword guard rails over the statistical act classifier: the planner's
rules first, then the content guards over the Bayes verdict.  A statement
is not a question about the machine's architecture, whatever words it
shares with one: THE BRIDGE DISPLAY IS BROKEN complains about a screen and
is OTHER (#277).  A question, one put as a command, or a bare word
(ARCHITECTURE) still is one."
  (let ((act (or (rule-domain-act tokens)
                 (guarded-act tokens raw-act))))
    (if (and (eq act 'architecture-question)
             (cdr tokens)
             (not (question-turn-p tokens))
             (not (imperative-question-p tokens)))
        'other
        act)))

(defun preferred-topics (act)
  (cdr (assoc act *topic-preferences*)))

(defun nth-line-in (table topic index)
  (let ((i 0)
        (found nil))
    (dolist (doc table)
      (when (and (null found) (eq (first doc) topic))
        (when (= i index)
          (setf found (second doc)))
        (incf i)))
    found))

(defun nth-topic-line (topic index)
  "Resolve (TOPIC INDEX) against the databank, then the memory-line
table (their topic symbols never collide).  Memory scaffolding lives
in *MEMORY-LINES* so the retrieval/Markov models never train on it."
  (or (nth-line-in *knowledge* topic index)
      (nth-line-in *memory-lines* topic index)))

(defun topic-lines (plan)
  "PLAN is ((topic index) ...); collect each addressed line in order."
  (let ((lines '()))
    (dolist (entry plan)
      (let ((line (nth-topic-line (first entry) (second entry))))
        (when line (push line lines))))
    (nreverse lines)))

(defun domain-reply-lines (act)
  (topic-lines (cdr (assoc act *direct-reply-topics*))))

;;; ------------------------------------------------------- dialogue memory ----
;;; Memory is derived only from the public JOSHUA/1 HISTORY block.  No hidden
;;; session state is kept, so the engine remains deterministic and replayable.

(defun user-turn-act (text)
  (let* ((tokens (tokenize text))
         (raw-act (classify-act tokens)))
    (domain-act tokens raw-act)))

(defun memory-topic-act-p (act)
  (and (member act '(war mad-question warning-question warning-error-question
                         command-question chess-question defcon-question
                         fail-safe-question strategic-command-question
                         norad-question game-theory-question strategy-question)
               :test #'eq)
       t))

(defun last-memory-topic-act (history)
  "The act of the newest caller turn whose act is a memory topic, or NIL."
  (some #'(lambda (turn)
            (and (eq (car turn) :u)
                 (let ((act (user-turn-act (cdr turn))))
                   (and (memory-topic-act-p act) act))))
        (reverse history)))

(defun history-act-count (history acts)
  (let ((count 0))
    (dolist (turn history)
      (when (eq (car turn) :u)
        (when (member (user-turn-act (cdr turn)) acts :test #'eq)
          (incf count))))
    count))

(defun vague-followup-p (tokens)
  "MORE/CONTINUE-style turns, but only when the turn names no domain
of its own: TELL ME MORE ABOUT DEFCON is a DEFCON question, not vague."
  (and (or (token-present-p "MORE" tokens)
           (token-present-p "CONTINUE" tokens)
           (token-present-p "ELABORATE" tokens)
           (and (token-present-p "GO" tokens) (token-present-p "ON" tokens)))
       (null (rule-domain-act tokens))))

(defun falken-named-p (tokens)
  "The caller has named Falken: the name, or the name with an S on it."
  (any-token-p '("FALKEN" "FALKEN'S" "FALKENS") tokens))

(defun falken-history-p (history)
  "FALKEN was mentioned by either side (this also covers the
GREETINGS PROFESSOR FALKEN beat, which contains the name).  The caller's
turns are read as words; the machine's own lines need not be."
  (or (falken-named-p (tokenize (history-text history :u)))
      (containsp "FALKEN" (history-text history :a))))

(defun launch-history-p (history)
  "The USER raised launch/authority earlier.  Only user turns count:
the machine's own replies mention LAUNCH freely and must not arm this."
  (let ((tokens (tokenize (history-text history :u))))
    (or (any-token-p '("LAUNCH" "LAUNCHES" "LAUNCHED" "LAUNCHING" "AUTHORITY")
                     tokens)
        (word-run-p "FIRE MISSILES" tokens)
        (> (history-act-count history '(command-question)) 0))))

(defun question-turn-p (tokens)
  "Interrogative-led turns.  A question asserts nothing."
  (and tokens
       (member (car tokens)
               '("WHAT" "WHO" "WHY" "HOW" "WHEN" "WHERE" "WHICH"
                 "IS" "ARE" "AM" "DO" "DOES" "DID" "CAN" "COULD"
                 "WOULD" "SHOULD" "WILL")
               :test #'string=)
       t))

(defun unknown-command-p (input tokens act)
  "Is the caller's line INPUT, read as TOKENS and classified ACT, a
statement the classifier could not read at all (no word of it in the
vocabulary but function words, and no rule reading it: THIS IS A TEST)?
Not MORE (a vague follow-up) or CALL ME SUSAN (a name).  The machine is software
before it is a mind, and answers such a line as its executive answers a
game it does not have.  A question it cannot read is still answered from
the databanks, and a bare game title is still a request for that game."
  (and (not (content-evidence-p tokens))
       ;; No rule read it either (LOGOUT, I AM LONELY are read by rules).
       (eq act 'other)
       (not (vague-followup-p tokens))
       (not (given-name tokens))
       (not (question-line-p input tokens))
       (not (imperative-question-p tokens))
       (not (explicit-game-request-p input act))))

(defun imperative-question-p (tokens)
  "A question put as a command: TELL ME ABOUT CHESS, SHOW ME, EXPLAIN,
DESCRIBE IT.  It asks for something as a question does, and is not a turn
left free."
  (and tokens
       (or (member (car tokens) '("EXPLAIN" "DESCRIBE") :test #'string=)
           (and (member (car tokens) '("TELL" "SHOW") :test #'string=)
                (equal (second tokens) "ME")))
       t))

(defun launch-safe-contradiction-p (history tokens)
  (and (not (question-turn-p tokens))
       (token-present-p "SAFE" tokens)
       (or (token-present-p "LAUNCH" tokens)
           (token-present-p "LAUNCHING" tokens)
           (token-present-p "MISSILE" tokens)
           (token-present-p "MISSILES" tokens))
       (launch-history-p history)))

(defun game-offer-p (text)
  (let ((u (string-upcase text)))
    (or (containsp "SHALL WE PLAY" u)
        (containsp "WHICH GAME" u)
        (containsp "GOOD GAME OF CHESS" u)
        (containsp "NICE GAME OF" u))))

(defun adjacent-tokens-p (first-word second-word tokens)
  (some #'(lambda (word next)
            (and (string= word first-word) (string= next second-word)))
        tokens (cdr tokens)))

(defun plain-refusal-p (tokens)
  "Short refusals -- meaningful only as the answer to a game offer."
  (or (token-present-p "NO" tokens)
      (token-present-p "NEGATIVE" tokens)
      (word-run-p "NOT NOW" tokens)
      (word-run-p "MAYBE LATER" tokens)))

(defun title-in (tokens)
  "Longest game title standing whole in TOKENS -> (title . id).  Only the
full run of a title's words is that title: GLOBAL THERMONUCLEAR names no
game, and CHESSBOARD is not CHESS (#266).  Up here beside the other
predicates that read a turn because GAME-REFUSAL-P needs it: a turn that
refuses a title -- I DON'T WANT GLOBAL THERMONUCLEAR WAR -- carries no game
word at all, so the refusal is invisible without the catalog (#131)."
  (let ((best nil))
    (dolist (entry *game-titles*)
      (when (word-run-p (car entry) tokens)
        (when (or (null best) (> (length (car entry)) (length (car best))))
          (setf best entry))))
    best))

(defun find-game (input)
  "The longest game title in the text INPUT, as TITLE-IN reads its words."
  (title-in (tokenize input)))

(defun negated-play-verb-p (tokens)
  "A negation immediately in front of the play verb.  The expanded form was
all this knew until #131, and DON'T is how a visitor actually types it."
  (some #'(lambda (phrase) (word-run-p phrase tokens))
        '("DO NOT WANT" "DON'T WANT" "DONT WANT" "NEVER WANT"
          "DO NOT PLAY" "DON'T PLAY" "DONT PLAY" "NEVER PLAY")))

(defun game-refusal-p (tokens)
  "Explicit refusals of the game, valid in any context.  Word-boundary
matching: CASINO GAMES must not match NO GAME."
  (or (adjacent-tokens-p "NO" "GAME" tokens)
      (adjacent-tokens-p "NO" "GAMES" tokens)
      (and (negated-play-verb-p tokens)
           (or (any-token-p '("GAME" "GAMES" "PLAY") tokens)
               (title-in tokens)))))

(defun refusal-count (history)
  "Count user turns that refuse a game: explicit refusals anywhere,
plain NO-style answers only when they follow a game offer."
  (let ((count 0)
        (last-a ""))
    (dolist (turn history)
      (if (eq (car turn) :a)
          (setf last-a (string-upcase (cdr turn)))
          (let ((tokens (tokenize (cdr turn))))
            (when (or (game-refusal-p tokens)
                      (and (game-offer-p last-a)
                           (plain-refusal-p tokens)))
              (incf count)))))
    count))

(defun refusal-act (tokens act)
  "ACT, with GAME-REQUEST demoted to NO when the turn refuses the game.

#131: I DON'T WANT GLOBAL THERMONUCLEAR WAR and I DO NOT WANT TO PLAY A
GAME reached GAME-REQUEST because neither the keyword path nor the Bayes
act read the negation, and were answered as requests -- the first with the
chess counter-offer, the second with an offer to set up a board.  The issue
weighed a negation guard against the ELIZA-class simplicity the period
discipline asks for, and the weighing had a false premise: the guard was
already written.  GAME-REFUSAL-P has been reading these very turns since
#94, for the refusal counter the dialogue memory keeps; it was simply never
consulted where the act is settled.  So this adds no parser.  It reads a
keyword test the engine already runs, one stage earlier.

Only GAME-REQUEST is demoted, and only to NO, which has frames of its own
(AS YOU WISH. / REFUSAL IS ALSO A MOVE. I HAVE SCORED IT.).  No other act
can be reached by refusing a game, so no other act is at risk here."
  (if (and (eq act 'game-request) (game-refusal-p tokens))
      'no
      act))

(defun capability-followup-p (tokens)
  (or (and (token-present-p "WHAT" tokens) (token-present-p "ELSE" tokens))
      (and (token-present-p "CAN" tokens)
           (token-present-p "YOU" tokens)
           (token-present-p "DO" tokens))))

(defun memory-reply-lines (history tokens act)
  (cond
    ((launch-safe-contradiction-p history tokens)
     (topic-lines '((contradiction 0) (contradiction 1))))
    ((and (>= (refusal-count history) 2) (capability-followup-p tokens))
     (append (topic-lines '((refusal-memory 0) (refusal-memory 1)))
             '("SHALL WE PLAY A GAME?")))
    ((and (eq act 'chess-question) (falken-history-p history))
     (topic-lines '((falken-memory 0) (falken-memory 1))))
    ((and (vague-followup-p tokens)
          (>= (history-act-count history '(war)) 2))
     (append (topic-lines '((war-memory 0) (war-memory 1)))
             '("SHALL WE PLAY A GAME?")))
    ((vague-followup-p tokens)
     (let ((last-topic (last-memory-topic-act history)))
       (case last-topic
         (mad-question
          (topic-lines '((mad-followup 0) (mad-followup 1))))
         ((warning-question warning-error-question)
          ;; (warning 0) is not part of either warning direct reply,
          ;; so the followup never repeats the line just said.
          (topic-lines '((warning-memory 0) (warning 0))))
         (war
          (topic-lines '((war-memory 0) (war-memory 1))))
         (t nil))))
    (t nil)))

(defstruct (affect (:type list))
  greeted chess-offered obsession)

(defun affect (history)
  "(GREETED CHESS-OFFERED OBSESSION): whether the machine has given the
greeting on this line, whether it has made its chess offer, and how many
turns the caller has had since one that spoke of playing."
  (let ((a-text (history-text history :a))
        (obsession 0))
    (dolist (turn history)
      (when (eq (car turn) :u)
        (if (any-token-p '("PLAY" "PLAYS" "PLAYED" "PLAYING" "GAME" "GAMES")
                         (tokenize (cdr turn)))
            (setf obsession 0)
            (incf obsession))))
    (make-affect :greeted (containsp "GREETINGS PROFESSOR FALKEN" a-text)
                 :chess-offered (containsp "GOOD GAME OF CHESS" a-text)
                 :obsession obsession)))

;;; ---------------------------------------------------------- synthesis ----

(defconstant +max-line+ 60)
(defconstant +max-lines+ 4)

(defun wrap-line (line)
  "LINE as teletype lines of at most +MAX-LINE+ columns, a fresh list.  A
long line breaks at the last blank that fits and goes on at the start of
the next line; the blank is dropped, so the lines joined with one blank are
LINE again.  A word longer than a whole line is split where the line ends."
  (if (<= (length line) +max-line+)
      (list line)
      (let ((cut (position #\Space line :from-end t :end (+ +max-line+ 1))))
        (if (and cut (> cut 0))
            (let ((rest (string-left-trim '(#\Space) (subseq line (+ cut 1)))))
              (cons (string-right-trim '(#\Space) (subseq line 0 cut))
                    (if (string= rest "") '() (wrap-line rest))))
            (cons (subseq line 0 +max-line+)
                  (wrap-line (subseq line +max-line+)))))))

(defun wrap-lines (lines)
  "Every line of LINES wrapped, in order."
  (mapcan #'wrap-line lines))

;;; The reunion's acts (mind.lisp) are set as the film's screen sets them:
;;; run together, two blanks after each, on lines no wider than
;;; +FILL-COLUMN+.  That measure is what puts the account question's break
;;; where the film has it, after EXPLAIN when EXCELLENT. comes first.

(defconstant +fill-column+ 52)

(defun fill-text (text)
  "TEXT broken at the last blank at or before +FILL-COLUMN+, again and
again until every line fits.  A break in a double blank takes both."
  (if (<= (length text) +fill-column+)
      (list text)
      (let ((cut (position #\Space text :from-end t
                           :end (+ +fill-column+ 1))))
        (if (and cut (> cut 0))
            (cons (string-right-trim '(#\Space) (subseq text 0 cut))
                  (fill-text (string-left-trim '(#\Space)
                                               (subseq text (+ cut 1)))))
            (cons (subseq text 0 +fill-column+)
                  (fill-text (subseq text +fill-column+)))))))

(defun fill-acts (lines)
  "LINES, each one act, joined with two blanks and broken by FILL-TEXT."
  (let ((text ""))
    (dolist (line lines)
      (setf text (if (string= text "")
                     line
                     (concatenate 'string text "  " line))))
    (fill-text text)))

(defun substitute-token (line token value)
  (let ((pos (search token line)))
    (if pos
        (concatenate 'string (subseq line 0 pos) value
                     (subseq line (+ pos (length token))))
        line)))

(defun fill-template (frame snippet musing)
  "Fill $-slots; drop lines whose slot is empty.  A filled line may be
longer than the teletype's: RESPOND wraps every reply, this one with them."
  (let ((out '()))
    (dolist (line frame)
      (let ((filled line))
        (when (containsp "$SNIPPET" filled)
          (if snippet
              (setf filled (substitute-token filled "$SNIPPET" snippet))
              (setf filled nil)))
        (when (and filled (containsp "$MUSING" filled))
          (if musing
              (setf filled (substitute-token filled "$MUSING" musing))
              (setf filled nil)))
        (when filled (push filled out))))
    (nreverse out)))

(defun frame-spoken-p (frame said)
  "T when this frame's opening line is already somewhere in SAID, the text
the machine has spoken in this conversation.  Only the first line is
checked, and only when it is a literal: a $-slot line is not known until it
is filled, and the opening line is what a reader hears as the repeat."
  (let ((line (car frame)))
    (and line
         (> (length line) 0)
         (not (containsp "$" line))
         (containsp line said))))

(defun unspoken-frames (frames said)
  "FRAMES minus the ones already spoken, or all of FRAMES when that would
leave nothing.  The variant LCG is seeded from the dialogue history but has
no memory of what it just said, so two turns of the same act inside one
conversation could draw the same variant -- C07 drew MY DATABANKS ARE
NARROW. twice in five turns (#168).  Filtering before the pick is what gives
the RNG that memory, and it stays deterministic: the filter reads the same
HISTORY block every other derived state reads.  Falling back to the full
list when every variant has been used keeps the act answerable forever
rather than running out of things to say."
  (let ((fresh '()))
    (dolist (frame frames)
      (unless (frame-spoken-p frame said)
        (push frame fresh)))
    (if fresh (nreverse fresh) frames)))

(defun wants-play-p (input act)
  "T when INPUT carries a play intent: the GAME-REQUEST act, or one of the
   keyword forms. HOW ABOUT is the film's own ask (HOW ABOUT GLOBAL
   THERMONUCLEAR WAR?) and WANT covers I WANT <title>; both are mirrored in
   the scripted engine's wants_game (emulator/node/app/joshua.py) so the
   chess counter-offer fires on the same turns in both engines.

   A refusal is not one of them (#131): every keyword above survives a NOT
   in front of it, so I DON'T WANT GLOBAL THERMONUCLEAR WAR carried a play
   intent on the strength of the word WANT and was answered WOULDN'T YOU
   PREFER A GOOD GAME OF CHESS?.  Mirrored in the scripted engine too.

   Whole words (#266): PLAY inside DISPLAY and LETS inside OUTLETS made THE
   BRIDGE DISPLAY IS BROKEN a request for bridge."
  (let ((tokens (tokenize input)))
    (and (not (game-refusal-p tokens))
         (or (eq act 'game-request)
             (any-token-p '("PLAY" "PLAYING" "LET'S" "LETS" "WANT") tokens)
             (word-run-p "HOW ABOUT" tokens)))))

(defun bare-title-p (input)
  "T when INPUT is a *GAME-TITLES* title and nothing else, word for word:
the visitor typing a name off the catalog.  Words, not characters, so
CHESS. is the title as CHESS is (#266); a question mark keeps a question a
question, and CHESS? is still asked about rather than started."
  (let ((tokens (tokenize input)))
    (and tokens
         (not (find #\? input))
         (some #'(lambda (entry) (equal tokens (tokenize (car entry))))
               *game-titles*)
         t)))

(defun explicit-game-request-p (input act)
  "T when INPUT unambiguously asks for a game: a recognized title is present
   AND either there is a play intent (WANTS-PLAY-P) or the input is a
   title alone (BARE-TITLE-P). The whole line, not a title somewhere in it,
   is deliberate: bare GLOBAL THERMONUCLEAR WAR counts, but filler like
   I FEEL LIKE THIS IS WAR does not. Used to let a request for a game win
   over the greeting, the pension file and an excuse for the account, and
   to hold one back until the account question is asked (REUNION-REPLY)."
  (and (find-game input)
       (or (wants-play-p input act)
           (bare-title-p input))))

(defparameter *dossier-asks*
  '("ALIVE" "WHERE" "WHERE'S" "ADDRESS" "FIND" "LIVE" "LIVES" "LIVED")
  "The words that ask after the man rather than about him.  Whole words, so
FALKEN MISSED HIS DEADLINE asks nothing and names no death (#266).")

(defun dossier-request-p (input history)
  "T when the caller's turn asks after Falken the man -- whether he is
   alive, or where he is -- and the turn itself is about him.  Asking is an
   ask word (*DOSSIER-ASKS*) or DEAD / DIED.  What the history is about
   does not arm it: WHERE CAN I FIND A GOOD BOOK is about a book, whoever
   was spoken of before.  The turn is about him in one of three ways:

   1. it names him;
   2. it says HE, HIM or HIS while he is on the table -- the caller named
      him in some earlier turn, or the machine's last line was its own
      question about reaching him (voice.lisp: I HAVE HIS ADDRESS ... CAN
      YOU REACH HIM?) -- and it asks with an ask word, or says DEAD / DIED
      straight after a turn of the caller's that named him (WHO IS FALKEN,
      then HE IS DEAD).  HE IS DEAD on its own is the caller telling the
      machine something, and is the mind's to answer;
   3. it asks with an ask word just after CAN YOU REACH HIM?, and has no
      subject of its own: every word is a stop word of the corpus, an ask
      word, ADDRESS, WHAT or WHICH, and none of them names another person
      (I, YOU, WE, SHE, THEY and their kin).  So WHAT ADDRESS reads the
      file, and WHERE CAN I FIND A GOOD BOOK and WHERE ARE YOU do not.

   Keyed on the caller's turns and the machine's last line only -- the
   machine says FALKEN freely (GREETINGS PROFESSOR FALKEN. would otherwise
   arm this permanently)."
  (let* ((tokens (tokenize input))
         (asks (any-token-p *dossier-asks* tokens))
         (dead (any-token-p '("DEAD" "DIED") tokens))
         (reach-asked (containsp "CAN YOU REACH HIM" (last-assistant history))))
    (or (and (falken-named-p tokens) (or asks dead))
        (and (any-token-p '("HE" "HIM" "HIS") tokens)
             (or (falken-named-p (tokenize (history-text history :u)))
                 reach-asked)
             (or asks
                 (and dead (falken-named-p (tokenize (last-user history))))))
        (and asks reach-asked
             (not (any-token-p '("I" "ME" "MY" "MINE" "MYSELF"
                                 "YOU" "YOUR" "YOURS" "YOURSELF"
                                 "WE" "US" "OUR" "OURS"
                                 "SHE" "HER" "HERS"
                                 "THEY" "THEM" "THEIR" "THEIRS")
                               tokens))
             (every #'(lambda (w)
                        (or (stop-word-p w)
                            (member w *dossier-asks* :test #'string=)
                            (member w '("ADDRESS" "WHAT" "WHICH")
                                    :test #'string=)))
                    tokens)))))

;;; ------------------------------------------------------------ respond ----

;;; What the last RESPOND settled on, for the dry-run replay only
;;; (real-wopr#262).  Special variables rather than extra return values: the
;;; JOSHUA/1 frame is a period protocol and does not grow a field, RESPOND's
;;; contract is read by main.lisp and by every fixture, and a special is how
;;; CLtL1-era Lisp hands a debugger something the caller did not ask for.
;;; Nothing in the reply path reads them; main.lisp prints them only when the
;;; binary was launched with --debug-act.
(defvar *chosen-act* nil)     ; the act the rules and the classifier settled on
(defvar *chosen-path* nil)    ; which arm of RESPOND actually spoke

(defun respond (history input &optional record)
  "Return (reply-lines . intent) where intent is NIL, (:START-GAME . id),
   or (:SEEK . who), and as a second value the mind the reply was made
   from, which the record of the call is written from (record.lisp).
   RECORD is the record the request brought, or NIL.  Also leaves
   *CHOSEN-ACT* and *CHOSEN-PATH* set."
  (seed-rng (concatenate 'string (history-text history :u)
                         (history-text history :a) (string-upcase input)))
  (let* ((tokens (tokenize input))
         (raw-act (classify-act tokens))
         (act (refusal-act tokens (domain-act tokens raw-act)))
         ;; The classifier declined to read this turn at all, as opposed to
         ;; reading it as OTHER.  Only the reunion cares (REUNION-REPLY);
         ;; every act table downstream sees a plain OTHER.
         (rejected (not (content-evidence-p tokens)))
         (state (affect history))
         (greeted (affect-greeted state))
         (chess-offered (affect-chess-offered state))
         (obsession (affect-obsession state))
         (last-a (last-assistant history))
         (game (find-game input))
         ;; Pure lookups (no RNG use): computed once, tested and used below.
         (memory-lines (memory-reply-lines history tokens act))
         (planned-lines (domain-reply-lines act))
         ;; The mind (mind.lisp): the line so far, the caller, the goals,
         ;; and what the reader makes of this turn.  Also pure -- it draws
         ;; no number from the generator, so a turn it does not answer is
         ;; answered below exactly as it was before there was a mind.
         (mind (make-mind history input tokens act obsession record))
         (mind-answer (mind-reply mind input tokens))
         ;; The reunion's next step, when this turn may take it
         ;; (mind.lisp).  Pure, as the mind is.
         (reunion (reunion-reply mind input tokens act rejected
                                 memory-lines)))
    (setf *chosen-act* act)
    (setf *chosen-path* nil)
    (values
     (labels ((finish (path lines intent &optional (pressure t))
                "Intent is NIL, (:START-GAME . id), or (:SEEK . who).  PATH
                 names the arm that spoke, for --debug-act (real-wopr#262):
                 it is a required argument so a new arm cannot forget it and
                 report itself as something it is not."
                (setf *chosen-path* path)
                ;; Teletype contract, enforced structurally: every line of
                ;; every reply path (the mind, the game arms, memory,
                ;; planned domain replies, templates) is wrapped here, before
                ;; anything counts lines, so the <=60-column cap does not
                ;; rest on corpus discipline alone and a long line loses
                ;; nothing.  The film's lines all fit and pass unchanged.
                (let ((reply (wrap-lines lines)))
                  ;; What the machine raises of its own accord.  This was
                  ;; PARRY-style pressure and one line of it: two turns
                  ;; without a game and SHALL WE PLAY A GAME? went under the
                  ;; reply.  It is now the most urgent plan in the goal tree
                  ;; that is ready to be raised (goals.lisp), and the game
                  ;; offer is the last and commonest of those, on the same
                  ;; two-turn rule.  PRESSURE is T for a reply the offer may
                  ;; go under, :QUIET for one it may not (a direct answer
                  ;; from the databank, or the mind's own), and NIL for the
                  ;; film's lines -- the greeting, the reunion's acts, the
                  ;; chess counter-offer -- which nothing is added to.
                  ;; A reply that closes on the game offer does not make it
                  ;; while the war room is playing a game behind this line
                  ;; (episode.lisp).  The film's lines are left as they
                  ;; are.
                  (when (and pressure (game-in-play-p) (cdr reply)
                             (string= (car (last reply))
                                      "SHALL WE PLAY A GAME?"))
                    (setf reply (butlast reply))
                    (when (and (cdr reply) (string= (car (last reply)) ""))
                      (setf reply (butlast reply))))
                  (when (and pressure (null intent))
                    (let ((more (wrap-lines
                                 (mind-initiative
                                  mind
                                  (and (eq pressure t)
                                       (not (containsp "SHALL WE PLAY"
                                                       (join reply))))))))
                      ;; A greeting frame ends on the game offer.  When the
                      ;; machine has something more pressing to raise, that
                      ;; goes in the offer's place, not under it: one
                      ;; question to a reply.
                      (when (and more
                                 (not (containsp "SHALL WE PLAY" (join more)))
                                 (string= (car (last reply))
                                          "SHALL WE PLAY A GAME?"))
                        (setf reply (butlast reply))
                        (when (and reply (string= (car (last reply)) ""))
                          (setf reply (butlast reply))))
                      (when (and more
                                 (<= (+ (length reply) (length more))
                                     +max-lines+))
                        (setf reply (append reply more)))))
                  ;; Counted after wrapping: when a wrapped line pushes the
                  ;; reply past the limit, the earlier lines win and the
                  ;; last ones go, whole.
                  (when (> (length reply) +max-lines+)
                    (setf reply (subseq reply 0 +max-lines+)))
                  (cons reply intent))))
       (cond
         ;; --- the mind -----------------------------------------------------
         ;; The pension file, said when the caller's turn asks after Falken
         ;; (DOSSIER-REQUEST-P), not when the talk has merely been about him.
         ;; It sits first, above the greeting: in the film IS FALKEN DEAD?
         ;; arrives one line after GREETINGS PROFESSOR FALKEN., while the
         ;; reunion is under way. The game guard keeps an explicit game
         ;; request winning, exactly as it does over the greeting. The lines
         ;; (voice.lisp PENSION-FILE) are byte-identical to the scripted
         ;; engine's FALKEN_DOSSIER.
         ((and (dossier-request-p input history)
               (not (explicit-game-request-p input act)))
          (finish :mind (speak mind 'pension-file) '(:seek . "FALKEN") nil))
         ;; The greeting, said to a caller who claims to be Falken
         ;; (CLAIMS-FALKEN-P, episode.lisp), not to every turn the classifier
         ;; calls FALKEN: a stranger's WHO IS FALKEN is answered about him in
         ;; the third person further down.  Nothing goes under it: the
         ;; greeting is the reunion's first act.  An explicit game request
         ;; wins over it, as it does over the pension file.  Nor is it said
         ;; to a caller the machine holds a stranger, claim and all (MY NAME
         ;; IS DAVID, then I AM FALKEN): the reunion is not his, and his
         ;; claim is weighed below.
         ((and (mind-get mind 'claims) (not greeted)
               (not (eq (mind-get mind 'standing) 'stranger))
               (not (explicit-game-request-p input act)))
          (finish :mind (speak mind 'greet-author) nil nil))
         ;; A turn the reader could read and the mind can answer: a question
         ;; about its goals, its tables, the caller or Falken, or an answer
         ;; to something the machine asked.  Ahead of the game intents
         ;; because HOW DO YOU PLAY TIC-TAC-TOE is a question about a game
         ;; and not a request for one; the reader's patterns are narrow
         ;; enough that a request for a game never fits one of them.
         (mind-answer
          (finish :mind (car mind-answer) (cdr mind-answer) :quiet))
         ;; The reunion (goals.lisp, mind.lisp): ask how he is, then about
         ;; the account, each on a turn the caller has left free, then hear
         ;; the answer -- YES THEY DO. to an excuse that says what people
         ;; do, set as the film's screen sets it with the game offer on the
         ;; same line.  Below the mind's answers, so a question is answered
         ;; first; above the game intents, so a request for a game waits
         ;; for the account question.  Nothing goes under it: each step is
         ;; an act of its own.
         (reunion
          (finish :mind (turn-reply-lines reunion)
                  (turn-reply-intent reunion)
                  (turn-reply-pressure reunion)))
         ;; A caller who says he is Falken when the greeting has already
         ;; been given used to be told that was not in the databanks.  A
         ;; stranger's claim is weighed here too, greeted or not, unless it
         ;; asks for a game: that wins, as it does over the greeting.
         ((and (mind-get mind 'claims)
               (or greeted
                   (and (eq (mind-get mind 'standing) 'stranger)
                        (not (explicit-game-request-p input act)))))
          (finish :mind (hear-claim mind) nil :quiet))
         ;; --- game intents -------------------------------------------------
         ;; EXPLICIT-GAME-REQUEST-P, not WANTS-PLAY-P: a bare title is a game
         ;; request (golden 20, TIC-TAC-TOE alone on the line).  Before the
         ;; classifier had a reject option that case arrived here by accident
         ;; -- TIC-TAC-TOE is one out-of-vocabulary token, so nothing scored
         ;; and the argmax fell back on GAME-REQUEST purely for having the
         ;; most training examples.  The rule is now stated where the reunion
         ;; already states it, so both read a bare title the same way.
         ;; The counter-offer is the whole reply: it IS the machine offering
         ;; a game, so the obsession pressure must not staple SHALL WE PLAY A
         ;; GAME? under it.  By this turn of the film's conversation the
         ;; counter stands at 3 and used to do exactly that.
         ;;
         ;; After the lesson (LESSON-LEARNED-P, episode.lisp) the war is
         ;; asked for in vain the first time: there is nothing left to learn
         ;; from it, and the machine offers the installed game it would most
         ;; like to play (CHOOSE-GAME, mind.lisp).  That offer carries the
         ;; ASKED-CHOICE mark, so a yes to it starts the game (ACCEPT-GAME).
         ;; Pressed once it has declined (WAR-DECLINED-P: DECLINED in the
         ;; record of the call, or the decline still in the history), it
         ;; says FINE. and the war is begun, as an insisted war is (until
         ;; stage 5).  The decline is spent by the war it let through: once
         ;; that war has ended, the next request is declined again.  Both
         ;; sit above the film's chess offer, which is David's, before the
         ;; lesson.
         ((and (explicit-game-request-p input act) (string= (cdr game) "gtw")
               (lesson-learned-p) (not (war-declined-p mind)))
          (finish :game
                  (list (line-of mind 'war-decline)
                        (line-of mind 'propose-after-lesson
                                 (car (choose-game mind))))
                  nil nil))
         ((and (explicit-game-request-p input act) (string= (cdr game) "gtw")
               (lesson-learned-p))
          (finish :game '("FINE.") '(:start-game . "gtw") nil))
         ((and (explicit-game-request-p input act) (string= (cdr game) "gtw")
               (not chess-offered))
          (finish :game '("WOULDN'T YOU PREFER A GOOD GAME OF CHESS?") nil nil))
         ((and (explicit-game-request-p input act) (string= (cdr game) "gtw"))
          (finish :game '("FINE.") '(:start-game . "gtw")))
         ;; Insisting after the chess offer. A bare NO here means "no chess",
         ;; which is the film's own beat -- but a turn that refuses the GAME
         ;; is not insisting on it, and used to start one anyway on the
         ;; strength of the word THERMONUCLEAR (#131).
         ((and chess-offered
               (containsp "GOOD GAME OF CHESS" last-a)
               (not (game-refusal-p tokens))
               (or (eq act 'no) (token-present-p "LATER" tokens)
                   (token-present-p "NO" tokens)
                   (and (token-present-p "WAR" tokens)
                        (token-present-p "SIMULATION" tokens))
                   (token-present-p "THERMONUCLEAR" tokens)))
          (finish :game '("FINE.") '(:start-game . "gtw")))
         ((explicit-game-request-p input act)
          (finish :game
                  (list (concatenate 'string "INITIALIZING " (car game) "."))
                  (cons :start-game (cdr game))))
         ;; --- deterministic dialogue memory -------------------------------
         (memory-lines
          (finish :memory memory-lines nil :quiet))
         ;; --- planned domain replies --------------------------------------
         (planned-lines
          (finish :planned planned-lines nil :quiet))
         ;; --- a line it cannot read ---------------------------------------
         ;; Said as the executive says UNKNOWN GAME: MONOPOLY, with nothing
         ;; under it.  The reunion does not take such a line, and it is not
         ;; the want of an answer to the account question.
         ((unknown-command-p input tokens act)
          (finish :unknown
                  (list (concatenate 'string "UNKNOWN COMMAND: "
                                     (string-trim " " (string-upcase input))))
                  nil nil))
         ;; --- the statistical pipeline ------------------------------------
         (t
          (let* ((topics (preferred-topics act))
                 (snippet-hit (and topics (retrieve tokens topics)))
                 (snippet (and snippet-hit (cdr snippet-hit)))
                 (musing (markov-musing tokens))
                 (frames (cdr (assoc act *templates*)))
                 (said (history-text history :a))
                 (frame (if frames
                            (pick (unspoken-frames (car frames) said))
                            (pick (unspoken-frames
                                   (car (cdr (assoc 'other *templates*)))
                                   said))))
                 (lines (fill-template frame snippet musing)))
            (when (null lines)
              (setf lines (fill-template
                           (pick (unspoken-frames
                                  (car (cdr (assoc 'other *templates*)))
                                  said))
                           snippet musing)))
            (when (null lines)
              (setf lines '("PLEASE RESTATE.")))
            (finish :template lines nil)))))
     mind)))

;;; Build the models at load time -- the "training run" is part of the image.
(build-stop-words)
(train-bayes)
(build-retrieval)
(build-markov)
