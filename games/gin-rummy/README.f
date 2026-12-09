C*********************************************************************
C*  GIN RUMMY.                                                       *
C*  HEADS-UP GIN RUMMY AGAINST THE MACHINE, A MATCH TO 100.          *
C*                                                                   *
C*  PLAYS ONE TURN AND STOPS:  READS ONE WOPR/1 REQUEST ON UNIT 5    *
C*  AND WRITES ONE RESPONSE ON UNIT 6.  THE PLAYER TYPES DEAL, DRAW, *
C*  TAKE, DISCARD <CARD> OR KNOCK <CARD>, AND THE MACHINE ANSWERS IN *
C*  THE SAME RESPONSE.  KNOCK AT 10 OR LESS DEADWOOD;  GIN AND THE   *
C*  UNDERCUT EACH SCORE 25 MORE.  THE SIMPLIFICATIONS FROM STANDARD  *
C*  GIN ARE LISTED IN MAIN.F.  A MOVE THAT BREAKS A RULE IS REFUSED  *
C*  IN THE GAME, WITH THE STATE UNCHANGED;  ONLY A MALFORMED REQUEST *
C*  GETS AN ERROR FRAME.                                             *
C*                                                                   *
C*  MEMBERS   MAIN.F       THE FRAME AND THE PLAY                    *
C*            MELD.F       THE MELD SOLVER AND THE LAYOFFS           *
C*            CARDS.F      THE CARD AND HAND SERVICES                *
C*            GINPRM.INC   COPY MEMBER.  CONSTANTS;  COPIED FIRST    *
C*            GINCOM.INC   COPY MEMBER.  THE GAME IN PLAY            *
C*            MELDCM.INC   COPY MEMBER.  MELD SOLVER WORK AREAS      *
C*  LIBRARY   ../LIB/WOPRLIB.F, THE GAME LIBRARY, AND                *
C*            ../../WOPR/LIB/CHRLIB.F, THE CHARACTER ROUTINES        *
C*            IT SHARES WITH THE EXECUTIVE.  THIS PROGRAM BUILDS     *
C*            ONLY BESIDE ../../WOPR.                                *
C*  BUILD     HARNESS/BUILD.SH                                       *
C*  TEST      HARNESS/TESTS.  EACH .IN, RUN THROUGH THE PROGRAM,     *
C*            MUST GIVE ITS .OUT BYTE FOR BYTE.                      *
C*                                                                   *
C*  NOTE      NOTHING IS KEPT BETWEEN RUNS.  THE HANDS, THE PILE AND *
C*            THE STOCK TRAVEL IN THE STATE BLOCK.                   *
C*  NOTE      THE LEAST DEADWOOD IS FOUND BY TRYING EVERY            *
C*            ARRANGEMENT OF MELDS.  NO HAND HOLDS A FOURTH MELD, SO *
C*            THE SEARCH IS THREE NESTED LOOPS, NOT A RECURSION.     *
C*********************************************************************
