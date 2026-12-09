C*********************************************************************
C*  TIC-TAC-TOE, HEURISTIC.                                          *
C*  TIC-TAC-TOE AGAINST A RULE-BASED PLAYER THAT DOES NOT SEARCH.    *
C*                                                                   *
C*  A SECOND PROGRAM FOR THE SAME CATALOG TITLE, BESIDE THE CORE ONE *
C*  IN ../CORE, WITH THE SAME QUESTIONS AND A DIFFERENT PLAYER.      *
C*  PLAYS ONE TURN AND STOPS:  READS ONE WOPR/1 REQUEST ON UNIT 5    *
C*  AND WRITES ONE RESPONSE ON UNIT 6.  THE SIDE TO MOVE TAKES THE   *
C*  FIRST OF:  A CELL THAT WINS, A CELL THAT BLOCKS, THE CENTRE, A   *
C*  CORNER, AN EDGE;  TIES TO THE LOWEST CELL.  IT DOES NOT SEE A    *
C*  FORK COMING, SO WHEN IT PLAYS ITSELF (ONE GAME A RUN) A GAME IS  *
C*  WON, AND THE RUN ENDS STATUS WIN.                                *
C*                                                                   *
C*  MEMBERS   MAIN.F       THE FRAME, THE CONVERSATION, THE RULE,    *
C*                         AND THE EIGHT LINES OF THREE (BLOCK DATA  *
C*                         TTHLIN)                                   *
C*            TTHCOM.INC   COPY MEMBER.  THE BOARD AND ITS SCREEN    *
C*  LIBRARY   ../../LIB/WOPRLIB.F, THE GAME LIBRARY, AND             *
C*            ../../../WOPR/LIB/CHRLIB.F, THE CHARACTER ROUTINES     *
C*            IT SHARES WITH THE EXECUTIVE.  THIS PROGRAM BUILDS     *
C*            ONLY BESIDE ../../../WOPR.                             *
C*  BUILD     HARNESS/BUILD.SH                                       *
C*  TEST      HARNESS/TESTS.  EACH .IN, RUN THROUGH THE PROGRAM,     *
C*            MUST GIVE ITS .OUT BYTE FOR BYTE.  HARNESS/SELFPLAY.SH *
C*            PLAYS THE MACHINE AGAINST ITSELF AND CHECKS THAT THE   *
C*            RUN ENDS WON, NOT DRAWN.                               *
C*                                                                   *
C*  NOTE      NOTHING IS KEPT BETWEEN RUNS.  THE MODE, THE BOARD AND *
C*            THE SIDE TO MOVE TRAVEL IN THE STATE BLOCK, TAGGED     *
C*            TTT-H:  A STATE FROM THE CORE PROGRAM IS REFUSED.      *
C*********************************************************************
