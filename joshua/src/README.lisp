;;;; README.lisp -- the dialogue processor.
;;;;
;;;; A conversational program in Common Lisp.  It is started for one
;;;; exchange and stopped after it:  it reads one JOSHUA/1 request (the
;;;; recent history of the line and the line just typed) on standard
;;;; input, writes one reply of a few short upper-case lines on standard
;;;; output, and exits.  A reply may also carry an INTENT line for the
;;;; host:  a game to start, or someone to look for.

;;; Members   package.lisp   the package, JOSHUA, and its two exports
;;;           corpus.lisp    the small talk, the databank, the templates
;;;           engine.lisp    the classifier, the lookup, the reply
;;;           learn.lisp     learning a game by playing both sides
;;;           tictac.lisp    tic-tac-toe, given to learn.lisp to learn
;;;           exchange.lisp  a small war, given to learn.lisp to learn
;;;           games.lisp     a frame for each game, read off the tables
;;;           self.lisp      a frame for the machine, one for its author
;;;           reader.lisp    a semantic grammar that binds slots
;;;           episode.lisp   the line so far, relived from the history
;;;           caller.lisp    who is believed to be on the line
;;;           goals.lisp     what the machine wants, and why
;;;           record.lisp    the record of the call, read and printed
;;;           voice.lisp     the words, keyed by what is being said
;;;           mind.lisp      one turn of thought, through all the above
;;;           main.lisp      the wire:  JOSHUA/1 in, the reply out
;;; Build     harness/build.sh loads the files in the order above, then
;;;           saves the image as harness/bin/joshua (SBCL).  It then
;;;           runs harness/verify-act-guards.sh over the corpus.
;;; Test      harness/tests.  Each .in, run through the program, must
;;;           give its .out byte for byte.
;;;
;;; Note      Nothing is kept between exchanges.  What the program
;;;           remembers is the history the host sends in every request.
;;;           The only randomness is a generator seeded from that
;;;           history, so the same request gets the same reply.
;;; Note      tictac.lisp and exchange.lisp play their games while the
;;;           files load, so the tables learned are part of the saved
;;;           image.
;;; Note      CLtL1-era forms:  DEFUN, DEFVAR, lists and hash tables;
;;;           no CLOS and no LOOP.  ../README.md says which techniques
;;;           are of the period and which are not;  ../DESIGN.md says
;;;           what each file is for.
