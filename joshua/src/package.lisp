;;;; package.lisp -- the Falken Dialogue Processor lives in one package.
;;;;
;;;; DEFPACKAGE, and COMMON-LISP as the name of the language's package, are
;;;; later than 1984: the book's second edition (1990) has them.  The 1984
;;;; spelling was
;;;;
;;;;   (in-package 'joshua :use '(lisp))
;;;;   (export '(respond main))
;;;;
;;;; which the Lisp this is built with no longer reads.  This file and
;;;; main.lisp are the two that know which Lisp they run on.
(defpackage :joshua
  (:use :common-lisp)
  (:export #:respond #:main))
