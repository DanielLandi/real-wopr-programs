C*********************************************************************
C*  BLACK JACK.                                                      *
C*  BLACK JACK AGAINST THE HOUSE, ONE DECK, A FIXED BET.             *
C*                                                                   *
C*  PLAYS ONE TURN AND STOPS:  READS ONE WOPR/1 REQUEST ON UNIT 5    *
C*  AND WRITES ONE RESPONSE ON UNIT 6.  THE PLAYER TYPES DEAL, HIT   *
C*  OR STAND.  THE STAKE IS 100 AND THE BET 10.  THE DEALER STANDS   *
C*  ON ALL 17S;  A NATURAL PAYS 3 TO 2;  NO SPLIT, NO DOUBLE, NO     *
C*  INSURANCE.  UNDER 10 CHIPS THE PLAYER HAS LOST, AT 200 WON.  A   *
C*  MOVE WITH NO INPUT LINE PLAYS FOR THE PLAYER:  DEAL BETWEEN      *
C*  HANDS, HIT BELOW 17, STAND AT 17 OR MORE.                        *
C*                                                                   *
C*  MEMBERS   MAIN.F       THE FRAME, THE DEAL AND THE PLAY          *
C*            BJKCOM.INC   COPY MEMBER.  THE HOUSE RULES, THE CARDS  *
C*                         AND THE TABLE                             *
C*  LIBRARY   ../LIB/WOPRLIB.F, THE GAME LIBRARY, AND                *
C*            ../../WOPR/LIB/CHRLIB.F, THE CHARACTER ROUTINES        *
C*            IT SHARES WITH THE EXECUTIVE.  THIS PROGRAM BUILDS     *
C*            ONLY BESIDE ../../WOPR.                                *
C*  BUILD     HARNESS/BUILD.SH                                       *
C*  TEST      HARNESS/TESTS.  EACH .IN, RUN THROUGH THE PROGRAM,     *
C*            MUST GIVE ITS .OUT BYTE FOR BYTE.                      *
C*                                                                   *
C*  NOTE      NOTHING IS KEPT BETWEEN RUNS.  THE CHIPS, THE HAND     *
C*            NUMBER AND THE CARDS ON THE TABLE TRAVEL IN THE STATE  *
C*            BLOCK.                                                 *
C*  NOTE      THE DECK IS SHUFFLED BY LCGNXT IN THE LIBRARY, SEEDED  *
C*            FROM THE HAND NUMBER AND THE CHIPS, NEVER FROM A       *
C*            CLOCK.  CHIPS MOVE ONLY WHEN A HAND SETTLES, SO EVERY  *
C*            RUN WITHIN ONE HAND BUILDS THE SAME DECK AGAIN.        *
C*********************************************************************
