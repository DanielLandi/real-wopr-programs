C*********************************************************************
C*  POKER.                                                           *
C*  HEADS-UP FIVE CARD DRAW, FIXED LIMIT, AGAINST THE MACHINE.       *
C*                                                                   *
C*  PLAYS ONE TURN AND STOPS:  READS ONE WOPR/1 REQUEST ON UNIT 5    *
C*  AND WRITES ONE RESPONSE ON UNIT 6.  THE PLAYER TYPES DEAL, BET,  *
C*  CHECK, CALL, FOLD, DRAW <POSITIONS> OR STAND PAT, AND THE        *
C*  MACHINE ANSWERS IN THE SAME RESPONSE.  ANTE 5, BET 10, NO        *
C*  RAISES, 100 CHIPS EACH;  TWO BETTING ROUNDS, THE PLAYER FIRST IN *
C*  BOTH;  A DRAW OF ONE TO THREE CARDS.  THE MACHINE PLAYS A FIXED  *
C*  DOCTRINE ON ITS OWN HAND ONLY.  THE GAME ENDS WHEN A HAND        *
C*  SETTLES WITH A SIDE AT ZERO.                                     *
C*                                                                   *
C*  MEMBERS   MAIN.F       THE FRAME, THE BETTING, THE DRAW, THE     *
C*                         SHOWDOWN AND THE HAND EVALUATOR           *
C*            PKRCOM.INC   COPY MEMBER.  THE HOUSE RULES, THE PHASES *
C*                         AND THE TABLE                             *
C*  LIBRARY   ../LIB/WOPRLIB.F, THE GAME LIBRARY, AND                *
C*            ../../WOPR/LIB/CHRLIB.F, THE CHARACTER ROUTINES        *
C*            IT SHARES WITH THE EXECUTIVE.  THIS PROGRAM BUILDS     *
C*            ONLY BESIDE ../../WOPR.                                *
C*  BUILD     HARNESS/BUILD.SH                                       *
C*  TEST      HARNESS/TESTS.  EACH .IN, RUN THROUGH THE PROGRAM,     *
C*            MUST GIVE ITS .OUT BYTE FOR BYTE.                      *
C*                                                                   *
C*  NOTE      NOTHING IS KEPT BETWEEN RUNS.  THE HANDS, THE POT AND  *
C*            THE UNDEALT DECK TRAVEL IN THE STATE BLOCK, SO EVERY   *
C*            DRAW CAN BE MADE AGAIN.                                *
C*  NOTE      A MOVE WITHOUT AN INPUT LINE IS AN ERROR:  THE ENGINE  *
C*            NEVER MOVES FOR THE PLAYER.                            *
C*********************************************************************
