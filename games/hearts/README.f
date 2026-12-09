C*********************************************************************
C*  HEARTS.                                                          *
C*  FOUR-HAND HEARTS, ONE PLAYER AGAINST THREE MACHINE SEATS.        *
C*                                                                   *
C*  PLAYS ONE TURN AND STOPS:  READS ONE WOPR/1 REQUEST ON UNIT 5    *
C*  AND WRITES ONE RESPONSE ON UNIT 6.  THE PLAYER IS SOUTH;  THE    *
C*  MACHINE PLAYS WEST, NORTH AND EAST.  THE PLAYER TYPES A CARD, AS *
C*  QS OR TH.  AFTER EACH CARD THE OTHER SEATS PLAY, TRICKS RESOLVE, *
C*  HANDS SCORE AND THE NEXT HAND IS DEALT, ALL IN THE SAME RUN,     *
C*  UNTIL SOUTH IS TO PLAY AGAIN OR THE GAME IS OVER.  NO PASSING.   *
C*  A HEART SCORES 1, THE QUEEN OF SPADES 13;  TAKING ALL 26 SHOOTS  *
C*  THE MOON.  AT 100 THE LOWEST TOTAL WINS.                         *
C*                                                                   *
C*  MEMBERS   MAIN.F       THE FRAME, THE PLAY, THE SEATS' DOCTRINE, *
C*                         THE DISPLAY, AND THE NAMES OF THE SEATS   *
C*                         AND SUITS (BLOCK DATA HRTNMS)             *
C*            HRTCOM.INC   COPY MEMBER.  THE RULES, THE LIMITS AND   *
C*                         THE TABLE                                 *
C*  LIBRARY   ../LIB/WOPRLIB.F, THE GAME LIBRARY, AND                *
C*            ../../WOPR/LIB/CHRLIB.F, THE CHARACTER ROUTINES        *
C*            IT SHARES WITH THE EXECUTIVE.  THIS PROGRAM BUILDS     *
C*            ONLY BESIDE ../../WOPR.                                *
C*  BUILD     HARNESS/BUILD.SH                                       *
C*  TEST      HARNESS/TESTS.  EACH .IN, RUN THROUGH THE PROGRAM,     *
C*            MUST GIVE ITS .OUT BYTE FOR BYTE.                      *
C*                                                                   *
C*  NOTE      NOTHING IS KEPT BETWEEN RUNS.  THE FOUR HANDS, THE     *
C*            TRICK AND THE SCORES TRAVEL IN THE STATE BLOCK.        *
C*  NOTE      THE DEAL IS SEEDED FROM THE HAND NUMBER AND THE FOUR   *
C*            SCORES, NEVER FROM A CLOCK:  EVERY NEW GAME OPENS WITH *
C*            THE SAME DEAL.  A RULE BROKEN BY SOUTH IS AN ERROR     *
C*            FRAME.                                                 *
C*********************************************************************
