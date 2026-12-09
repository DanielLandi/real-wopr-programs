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
;;;;   INPUT <text>                      INTENT SEEK <who>        (optional)
;;;;                                     END
;;;;   END
;;;;
;;;; The text of a turn, or of the INPUT, may be empty: the caller pressed
;;;; RETURN on an empty line.
;;;;
;;;; The history block may close with one line that nobody said, written
;;;; by the host (and counted in <n>):
;;;;
;;;;   G <game> <status> <defcon> <hh:mm>
;;;;
;;;; the game the war room is playing behind this line, as it stands now:
;;;; the war the caller hung up on, on the call the machine places after
;;;; (episode.lisp, *GAME-BEHIND*).  A frame without it is a line with no
;;;; game behind it, which is every other line.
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

(defun read-frame-line ()
  (let ((line (read-line *standard-input* nil nil)))
    (unless line (bad-frame))
    (string-right-trim '(#\Return #\Space) line)))

(defun expect-prefix (line prefix)
  (unless (and (>= (length line) (length prefix))
               (string= prefix line :end2 (length prefix)))
    (bad-frame))
  (string-left-trim '(#\Space) (subseq line (length prefix))))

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
  "<game> <status> <defcon> <hh:mm> as (id status defcon hours minutes)."
  (let* ((words (frame-words text))
         (clock (or (fourth words) ""))
         (colon (position #\: clock)))
    (unless (>= (length words) 4) (bad-frame))
    (list (first words) (second words) (frame-number (third words))
          (frame-number (subseq clock 0 (or colon 0)))
          (frame-number (subseq clock (if colon (+ colon 1) 0))))))

(defun turn-text (tag line)
  "What follows TAG (U, A or G) on a line of the history block, or NIL when
LINE is not that kind of line.  READ-FRAME-LINE has taken the blanks off
the end, so a turn with nothing in it -- the caller pressed RETURN on an
empty line -- arrives as the tag alone.  It is a turn all the same, and its
text is the empty string."
  (cond ((string= line tag) "")
        ((and (>= (length line) 2)
              (string= tag line :end2 1)
              (char= (char line 1) #\Space))
         (subseq line 2))
        (t nil)))

(defun read-request ()
  "Returns (history . input); history is a list of (:u|:a . text).  A G
line is not history: it sets *GAME-BEHIND*."
  (expect-prefix (read-frame-line) "JOSHUA/1 CHAT")
  (let* ((n (parse-integer (expect-prefix (read-frame-line) "HISTORY")
                           :junk-allowed nil))
         (history '()))
    (dotimes (i n)
      (let* ((line (read-frame-line))
             (said (turn-text "U" line))
             (answered (turn-text "A" line))
             (game (turn-text "G" line)))
        (cond (said (push (cons :u said) history))
              (answered (push (cons :a answered) history))
              (game (setf *game-behind* (read-game-behind game)))
              (t (bad-frame)))))
    (let ((input (expect-prefix (read-frame-line) "INPUT")))
      (expect-prefix (read-frame-line) "END")
      (cons (nreverse history) input))))

(defun debug-act-requested-p ()
  "T when this process was launched with --debug-act.  SBCL-specific, which
is why it lives here: main.lisp is the only file allowed to know it is SBCL."
  (let ((found nil))
    (dolist (arg (cdr sb-ext:*posix-argv*))
      (when (string= arg "--debug-act") (setf found t)))
    found))

(defun debug-name (symbol)
  (string-downcase (symbol-name (or symbol 'none))))

(defun write-response (lines intent)
  (format t "JOSHUA/1 OK~%REPLY ~D~%" (length lines))
  (dolist (line lines) (format t "~A~%" line))
  (when intent
    (ecase (car intent)
      (:start-game (format t "INTENT START-GAME ~A~%" (cdr intent)))
      (:seek       (format t "INTENT SEEK ~A~%" (cdr intent)))))
  (when (debug-act-requested-p)
    (format t "DEBUG ACT ~A PATH ~A~%"
            (debug-name *chosen-act*) (debug-name *chosen-path*)))
  (format t "END~%")
  (finish-output))

(defun main ()
  ;; HANDLER-CASE belongs to the condition system of 1988 and SB-EXT:EXIT
  ;; to SBCL; the 1984 language has no word for either.  Anything that goes
  ;; wrong in reading or answering a frame -- a frame that cannot be read,
  ;; or a fault of the processor's own -- comes out as one well-formed reply
  ;; and a non-zero exit.
  (handler-case
      (let* ((request (read-request))
             (result (respond (car request) (cdr request))))
        (write-response (car result) (cdr result))
        (sb-ext:exit :code 0))
    (error ()
      (write-response '("PLEASE RESTATE.") nil)
      (sb-ext:exit :code 1))))
