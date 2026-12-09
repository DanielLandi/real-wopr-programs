C*********************************************************************
C*  CHECKERS.                                                        *
C*  AMERICAN CHECKERS, FORCED CAPTURES, AGAINST A DEPTH-6 SEARCH.    *
C*                                                                   *
C*  PLAYS ONE TURN AND STOPS:  READS ONE WOPR/1 REQUEST ON UNIT 5    *
C*  AND WRITES ONE RESPONSE ON UNIT 6.  THE PLAYER IS BLACK AND      *
C*  MOVES FIRST.  A MOVE IS TYPED AS SQUARES:  11-15, 18X25, OR      *
C*  1X10X19 FOR A MULTI-JUMP.  A MOVE WITH NO INPUT LINE LETS THE    *
C*  ENGINE PLAY THE SIDE TO MOVE.  FORTY PLIES WITH NO CAPTURE AND   *
C*  NO CROWNING ARE A DRAW.                                          *
C*                                                                   *
C*  MEMBERS   MAIN.F       THE FRAME, THE RULES, THE SEARCH, AND THE *
C*                         DIRECTION TABLE (BLOCK DATA CKDATA)       *
C*            CHKCOM.INC   COPY MEMBER.  THE BOARD, THE SIDE TO MOVE *
C*                         AND THE ENGINE'S LIMITS                   *
C*  LIBRARY   ../LIB/WOPRLIB.F, THE GAME LIBRARY, AND                *
C*            ../../WOPR/LIB/CHRLIB.F, THE CHARACTER ROUTINES        *
C*            IT SHARES WITH THE EXECUTIVE.  THIS PROGRAM BUILDS     *
C*            ONLY BESIDE ../../WOPR.                                *
C*  BUILD     HARNESS/BUILD.SH                                       *
C*  TEST      HARNESS/TESTS.  EACH .IN, RUN THROUGH THE PROGRAM,     *
C*            MUST GIVE ITS .OUT BYTE FOR BYTE.                      *
C*                                                                   *
C*  NOTE      NOTHING IS KEPT BETWEEN RUNS.  THE BOARD, THE SIDE TO  *
C*            MOVE AND THE QUIET COUNT TRAVEL IN THE STATE BLOCK.    *
C*  NOTE      FORTRAN 77 HAS NO RECURSION, SO THE SEARCH (SEARCH)    *
C*            AND THE MULTI-JUMP WALK (JMPGEN) KEEP THEIR OWN        *
C*            STACKS.  THE ORDER OF THE DIRECTION TABLE IS THE       *
C*            ENGINE'S TIE-BREAK.                                    *
C*********************************************************************
