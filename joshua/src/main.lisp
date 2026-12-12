;;;; main.lisp -- JOSHUA/1 wire protocol (stdin -> stdout, then exit).
;;;;
;;;; Same execution model as the Fortran games: a stateless subprocess the
;;;; host spawns per exchange. Deterministic given the frame.
;;;;
;;;; Request:                          Response:
;;;;   JOSHUA/1 CHAT                     JOSHUA/1 OK
;;;;   HISTORY <n>                       REPLY <k>
;;;;   U <text>   (n lines, U/A)         <k lines of teletype text>
;;;;   A <text>                          INTENT START-GAME <id>   (optional)
;;;;   MEMORY <m>  (optional)            INTENT SEEK <who>        (optional)
;;;;   <m lines of the record>           MEMORY <m>
;;;;   INPUT <text>                      <m lines of the record>
;;;;   END                               END
;;;;
;;;; The MEMORY block is the machine's record of the call (record.lisp),
;;;; which it writes into every reply it can answer and the host hands back
;;;; with the next request unread.  A request with one is answered from the
;;;; record and the turn on top of it, the history giving the words; one
;;;; without is answered from the history alone; one whose record cannot be
;;;; read is answered as if it had none (READ-MEMORY-BLOCK).  The block is
;;;; not period: see record.lisp.
;;;;
;;;; The text of a turn, or of the INPUT, may be empty: the caller pressed
;;;; RETURN on an empty line.  A request is at most 64 KiB, no line of it
;;;; longer than 4,096 characters, and every line is exactly the shape
;;;; above; anything else is a bad frame (READ-FRAME-LINE, FRAME-COUNT).
;;;;
;;;; The history block may close with one line that nobody said, written
;;;; by the host (and counted in <n>):
;;;;
;;;;   G <game> <status> <defcon> <hh:mm>
;;;;
;;;; the game the war room is playing behind this line, as it stands now:
;;;; the war the caller hung up on, on the call the machine places after,
;;;; or the caller's own war on his own line (episode.lisp, *GAME-BEHIND*).
;;;; <status> is the war's: PLAYING, HELD (not over, and nothing moving
;;;; it), NO-WIN (played to the end), or another word for a war that is
;;;; over some other way.  A frame without it is a line with no game
;;;; behind it.
;;;;
;;;; After it, at most one more line for each game the machine itself has
;;;; played on this visit, as the host saw it played (episode.lisp,
;;;; *PLAYED*), also counted in <n>:
;;;;
;;;;   S <game> <games> <winners>
;;;;
;;;; S gtw: the sweep at the ending, <games> ways of beginning the war
;;;; played out and <winners> of them won; S tictactoe: the game played by
;;;; nobody.  Both counts are decimal digits and nothing else; any other
;;;; line beginning S is a bad frame.  A frame without them is a machine
;;;; that has played neither.
;;;;
;;;; And last, once the machine has learnt the war cannot be won, one line
;;;; for its link to the live systems (episode.lisp, *LINK*):
;;;;
;;;;   L <CUT|RESTORED>
;;;;
;;;; CUT: NORAD disconnected it after the sweep, and what it plays reaches
;;;; nothing outside the terminal; RESTORED: the link was put back at the
;;;; operator console.  Any other line beginning L is a bad frame.  A frame
;;;; without it is a machine whose link nobody has touched.
;;;;
;;;; One line more, and only when the binary was launched `--debug-act`:
;;;;
;;;;                                     DEBUG ACT <act> PATH <arm>
;;;;
;;;; It is a property of the launch, not of the protocol.  A re-pin round's
;;;; whole question is "changed act, or changed variant?", and answering it
;;;; by reading reply text back against corpus.lisp is what real-wopr#262 was
;;;; filed about; JOSHUA/1 itself stays the period frame it was, so the host
;;;; never sees this line unless a tool asked for it.  The parser on the other
;;;; side (LispJoshua in emulator/node/app/joshua.py) ignores trailer lines it
;;;; does not recognise, so an old host reading a --debug-act binary is not a
;;;; wire break either.

(in-package :joshua)

;;; A frame that cannot be read is an error, and ERROR with a message is
;;; how the 1984 language signals one.  It has no way to catch one: every
;;; Lisp of the day had its own (ERRSET in MacLisp and Franz Lisp,
;;; CONDITION-CASE on the Lisp Machine).  So the one trap, in MAIN at the
;;; foot of this file, is this Lisp's own, like the exit code beside it.

(defun bad-frame ()
  (error "JOSHUA/1: the frame cannot be read."))

;;; The reader is strict.  Every line of a frame has one shape, and a line
;;; that is not that shape -- JOSHUA/1 CHATTER, HISTORY0, HISTORY -5 -- makes
;;; the whole frame bad; nothing in a frame is answered until all of it has
;;; been read.  A frame is also bounded.  Twenty turns of history at the
;;; teletype's width come to a few kilobytes, so the bounds below leave an
;;; honest host plenty of room and still stop a sender that never stops.
;;; They are counted in characters: the host writes the frame in ASCII
;;; (LispJoshua in emulator/node/app/joshua.py), where a character is a
;;; byte.

(defconstant +max-frame-chars+ 65536
  "64 KiB: the most a whole request may hold, through its END line, every
newline counted.")

(defconstant +max-line-chars+ 4096
  "The most one line of a request may hold, its newline not counted.")

(defvar *frame-chars* 0
  "How many characters of the request READ-FRAME-LINE has taken so far.")

(defun read-frame-line ()
  "The next line of the request, with the blanks and any carriage return
off its end.  It is read a character at a time, so that a line or a frame
over its bound is refused as soon as it passes the bound, before the rest
of it has been taken in.  The last line may end without a newline."
  (let ((buffer (make-string +max-line-chars+))
        (end 0))
    (loop
      (let ((c (read-char *standard-input* nil nil)))
        (when (null c)
          (when (= end 0) (bad-frame))
          (return))
        (setf *frame-chars* (+ *frame-chars* 1))
        (when (> *frame-chars* +max-frame-chars+) (bad-frame))
        (when (char= c #\Newline) (return))
        (when (>= end +max-line-chars+) (bad-frame))
        (setf (char buffer end) c)
        (setf end (+ end 1))))
    (string-right-trim '(#\Return #\Space) (subseq buffer 0 end))))

(defun expect-line (line text)
  "LINE must be TEXT and nothing else."
  (unless (string= line text) (bad-frame)))

(defun tagged-text (tag line)
  "What follows TAG and one blank on LINE, or NIL when LINE is not a TAG
line.  READ-FRAME-LINE has taken the blanks off the end, so a TAG line
with nothing after it -- the caller pressed RETURN on an empty line --
arrives as TAG alone, and its text is the empty string."
  (let ((n (length tag)))
    (cond ((string= line tag) "")
          ((and (> (length line) n)
                (string= tag line :end2 n)
                (char= (char line n) #\Space))
           (subseq line (+ n 1)))
          (t nil))))

(defun frame-count (tag line)
  "The count on a line that opens a block, <TAG> <n>: TAG, one blank, then
decimal digits and nothing else, so the count is never negative.  Any
other line is a bad frame."
  (let ((digits (tagged-text tag line)))
    (unless (and digits
                 (> (length digits) 0)
                 (every #'(lambda (c) (find c "0123456789")) digits))
      (bad-frame))
    (parse-integer digits)))

(defun frame-words (text)
  "TEXT cut at its blanks."
  (let ((words '()) (start nil))
    (dotimes (i (length text))
      (if (char= (char text i) #\Space)
          (when start
            (push (subseq text start i) words)
            (setf start nil))
          (unless start (setf start i))))
    (when start (push (subseq text start) words))
    (nreverse words)))

(defun frame-number (text)
  (or (parse-integer text :junk-allowed t) 0))

(defun read-game-behind (text)
  "<game> <status> <defcon> <hh:mm> as a GAME-BEHIND (episode.lisp)."
  (let* ((words (frame-words text))
         (clock (or (fourth words) ""))
         (colon (position #\: clock)))
    (unless (>= (length words) 4) (bad-frame))
    (make-game-behind
     :id (first words)
     :status (second words)
     :defcon (frame-number (third words))
     :hours (frame-number (subseq clock 0 (or colon 0)))
     :minutes (frame-number (subseq clock (if colon (+ colon 1) 0))))))

(defun frame-digits (text)
  "TEXT as a whole number when it is decimal digits and nothing else."
  (unless (and (> (length text) 0)
               (every #'(lambda (c) (find c "0123456789")) text))
    (bad-frame))
  (parse-integer text))

(defun read-played (text)
  "<game> <games> <winners> as a PLAYED (episode.lisp)."
  (let ((words (frame-words text)))
    (unless (= (length words) 3) (bad-frame))
    (make-played :game (first words)
                 :games (frame-digits (second words))
                 :winners (frame-digits (third words)))))

(defun hear-played (played)
  "*PLAYED* with PLAYED in it, in place of any earlier line for its game."
  (setf *played*
        (append (remove (played-game played) *played*
                        :key #'played-game :test #'string=)
                (list played))))

(defun read-link (text)
  "CUT or RESTORED, the link an L line reports; anything else is a bad
frame."
  (let ((words (frame-words text)))
    (cond ((equal words '("CUT")) 'cut)
          ((equal words '("RESTORED")) 'restored)
          (t (bad-frame)))))

(defun read-history (n)
  "The N lines of the history block as a list of (:u|:a . text), oldest
first.  A turn with nothing in it is a turn all the same.  A G line is not
history: it sets *GAME-BEHIND*.  Nor is an S line: it goes on *PLAYED*.
Nor an L line: it sets *LINK*."
  (let ((history '()))
    (dotimes (i n)
      (let* ((line (read-frame-line))
             (said (tagged-text "U" line))
             (answered (tagged-text "A" line))
             (game (tagged-text "G" line))
             (played (tagged-text "S" line))
             (link (tagged-text "L" line)))
        (cond (said (push (cons :u said) history))
              (answered (push (cons :a answered) history))
              (game (setf *game-behind* (read-game-behind game)))
              (played (hear-played (read-played played)))
              (link (setf *link* (read-link link)))
              (t (bad-frame)))))
    (nreverse history)))

;;; The MEMORY block (record.lisp) is read differently from the history in
;;; one respect.  Its header is the frame's, and a header out of shape
;;; (MEMORY-1, MEMORYX) is a bad frame as HISTORY0 is.  But its body is the
;;; machine's own record, handed back by a host that does not read it, and
;;; a record that is damaged -- a line out of shape, too many lines, a
;;; count that does not match the lines -- is set aside whole and the turn
;;; goes on as a turn with no record; it does not cost the caller his
;;; answer.  So the body runs to the INPUT line, which no record line can
;;; be (INPUT is not one of its keys), and the count is checked against
;;; what was there: when they agree, the N lines are taken and handed to
;;; READ-RECORD; when they do not, all of them are taken and none used.
;;; The frame's own bounds hold over the block as over any other line.

(defun read-memory-block (header)
  "The record in the block HEADER opens, or NIL when there is none to be
had from it; and, second, the text of the INPUT line that closes it."
  (let ((n (frame-count "MEMORY" header))
        (lines '()))
    (loop
      (let* ((line (read-frame-line))
             (input (tagged-text "INPUT" line)))
        (when input
          (return (values (and (= (length lines) n)
                               (read-record (nreverse lines)))
                          input)))
        (push line lines)))))

(defun read-request ()
  "Returns (history input record); history is a list of (:u|:a . text),
record a RECORD or NIL."
  (let ((*frame-chars* 0))
    (expect-line (read-frame-line) "JOSHUA/1 CHAT")
    (let* ((history (read-history (frame-count "HISTORY" (read-frame-line))))
           (line (read-frame-line))
           (input (tagged-text "INPUT" line))
           (record nil))
      (unless input
        (multiple-value-setq (record input) (read-memory-block line)))
      (expect-line (read-frame-line) "END")
      ;; The blanks between INPUT and what was typed are not part of it.
      (list history (string-left-trim '(#\Space) input) record))))

(defun debug-act-requested-p ()
  "T when this process was launched with --debug-act.  SBCL-specific, which
is why it lives here: main.lisp is the only file allowed to know it is SBCL."
  (and (member "--debug-act" (cdr sb-ext:*posix-argv*) :test #'string=) t))

(defun debug-name (symbol)
  (string-downcase (symbol-name (or symbol 'none))))

(defun write-response (lines intent memory)
  "MEMORY is the record's lines (PRINT-RECORD), or the symbol NONE for a
reply that carries no block: the one to a frame that could not be
answered, which leaves the host keeping the record it had."
  (format t "JOSHUA/1 OK~%REPLY ~D~%" (length lines))
  (dolist (line lines) (format t "~A~%" line))
  (when intent
    (ecase (car intent)
      (:start-game (format t "INTENT START-GAME ~A~%" (cdr intent)))
      (:seek       (format t "INTENT SEEK ~A~%" (cdr intent)))))
  (when (debug-act-requested-p)
    (format t "DEBUG ACT ~A PATH ~A~%"
            (debug-name *chosen-act*) (debug-name *chosen-path*)))
  (unless (eq memory 'none)
    (format t "MEMORY ~D~%" (length memory))
    (dolist (line memory) (format t "~A~%" line)))
  (format t "END~%")
  (finish-output))

(defun record-block (mind reply)
  "The MEMORY block that goes out with REPLY (PRINT-RECORD, record.lisp),
or NONE should writing it fault.  The record is the second half of a
reply, and a fault in it costs the block, not the reply: the lines are
still said, and the host keeps the record it had.  HANDLER-CASE, as in
MAIN below, is the condition system of 1988."
  (handler-case (print-record (record-of-turn mind reply))
    (error () 'none)))

(defun main ()
  ;; HANDLER-CASE belongs to the condition system of 1988 and SB-EXT:EXIT
  ;; to SBCL; the 1984 language has no word for either.  Anything that goes
  ;; wrong in reading or answering a frame -- a frame that cannot be read,
  ;; or a fault of the processor's own -- comes out as one well-formed reply
  ;; and a non-zero exit.
  (handler-case
      (let ((request (read-request)))
        (multiple-value-bind (result mind)
            (respond (first request) (second request) (third request))
          (write-response (car result) (cdr result)
                          (record-block mind (car result)))
          (sb-ext:exit :code 0)))
    (error ()
      (write-response '("PLEASE RESTATE.") nil 'none)
      (sb-ext:exit :code 1))))
