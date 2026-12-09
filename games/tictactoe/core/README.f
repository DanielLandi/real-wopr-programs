C*********************************************************************
C*  TIC-TAC-TOE.                                                     *
C*  TIC-TAC-TOE FOR ONE OR TWO PLAYERS, OR NONE.                     *
C*                                                                   *
C*  PLAYS ONE TURN AND STOPS:  READS ONE WOPR/1 REQUEST ON UNIT 5    *
C*  AND WRITES ONE RESPONSE ON UNIT 6.  THE PROGRAM ASKS HOW MANY    *
C*  PLAYERS;  WITH ONE IT ASKS X OR O AND ANSWERS EACH MOVE IN THE   *
C*  SAME RESPONSE, WITH TWO IT NEVER MOVES.  A CELL IS TYPED AS ITS  *
C*  POSITION, ROW BY ROW FROM 1 AT THE TOP LEFT TO 9.  WITH ZERO     *
C*  PLAYERS THE MACHINE PLAYS ITSELF GAME AFTER GAME IN ONE ANSWER,  *
C*  EACH FASTER THAN THE LAST, EVERY ONE A DRAW, AND ENDS NO-WIN.    *
C*                                                                   *
C*  MEMBERS   MAIN.F       THE FRAME, THE CONVERSATION, THE SCREEN   *
C*                         AND THE ENGINE                            *
C*            TTTCOM.INC   COPY MEMBER.  THE BOARD, ITS SCREEN, AND  *
C*                         THE GAMES THE MACHINE PLAYS AGAINST       *
C*                         ITSELF                                    *
C*  LIBRARY   ../../LIB/WOPRLIB.F, THE GAME LIBRARY, AND             *
C*            ../../../WOPR/LIB/CHRLIB.F, THE CHARACTER ROUTINES     *
C*            IT SHARES WITH THE EXECUTIVE.  THIS PROGRAM BUILDS     *
C*            ONLY BESIDE ../../../WOPR.                             *
C*  BUILD     HARNESS/BUILD.SH                                       *
C*  TEST      HARNESS/TESTS.  EACH .IN, RUN THROUGH THE PROGRAM,     *
C*            MUST GIVE ITS .OUT BYTE FOR BYTE.  HARNESS/SELFPLAY.SH *
C*            PLAYS THE ZERO-PLAYER RUN AND CHECKS THAT EVERY GAME   *
C*            IS DRAWN.                                              *
C*                                                                   *
C*  NOTE      NOTHING IS KEPT BETWEEN RUNS.  THE MODE (WHICH         *
C*            QUESTION IS ASKED), THE BOARD AND THE SIDE TO MOVE     *
C*            TRAVEL IN THE STATE BLOCK.                             *
C*  NOTE      THE ENGINE IS MINIMAX OVER THE WHOLE GAME, A LOOP OVER *
C*            A STACK OF PLIES (MINMAX), NOT A RECURSION.            *
C*********************************************************************
