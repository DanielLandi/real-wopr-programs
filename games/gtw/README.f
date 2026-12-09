C*********************************************************************
C*  GLOBAL THERMONUCLEAR WAR.                                        *
C*  A SCENARIO SIMULATION OF A STRATEGIC EXCHANGE.                   *
C*                                                                   *
C*  PLAYS ONE TURN AND STOPS:  READS ONE WOPR/1 REQUEST ON UNIT 5    *
C*  AND WRITES ONE RESPONSE ON UNIT 6.  THE PLAYER CHOOSES A SIDE    *
C*  AND LISTS PRIMARY TARGETS BY CITY NAME, ONE OR SEVERAL TO A      *
C*  LINE.  ONCE A WARHEAD IS AWAY THE MACHINE RUNS THE EXCHANGE FOR  *
C*  BOTH SIDES BY ONE DOCTRINE:  LAUNCH ON WARNING, A TARGET PLAN    *
C*  PER SIDE, A TEMPO SET BY DEFCON.  BOTH ARSENALS ARE SPENT, AND   *
C*  THE ONLY VERDICT IS NO-WIN.  THE DISPLAY BLOCK IS THE TERMINAL'S *
C*  SCREEN;  THE FEED BLOCK CARRIES THE TELEMETRY OTHER DISPLAYS     *
C*  READ.                                                            *
C*                                                                   *
C*  MEMBERS   MAIN.F       THE TURN, THE FRAME, AND THE TABLES       *
C*                         (BLOCK DATA GTWTBL)                       *
C*            WAR.F        THE TYPED LINES AND THE WAR               *
C*            SCREEN.F     THE DISPLAY AND THE FEED                  *
C*            GTWCOM.INC   COPY MEMBER.  THE CONSTANTS, THE WAR IN   *
C*                         PROGRESS, THE TABLES, THE SCREEN CONTROLS *
C*            GTWTBL.INC   COPY MEMBER.  THE TABLES' VALUES, COPIED  *
C*                         ONLY BY BLOCK DATA GTWTBL                 *
C*  LIBRARY   ../LIB/WOPRLIB.F, THE GAME LIBRARY, AND                *
C*            ../../WOPR/LIB/CHRLIB.F, THE CHARACTER ROUTINES        *
C*            IT SHARES WITH THE EXECUTIVE.  THIS PROGRAM BUILDS     *
C*            ONLY BESIDE ../../WOPR.                                *
C*  BUILD     HARNESS/BUILD.SH                                       *
C*  TEST      HARNESS/TESTS.  EACH .IN, RUN THROUGH THE PROGRAM,     *
C*            MUST GIVE ITS .OUT BYTE FOR BYTE.                      *
C*            HARNESS/CONVERGENCE.SH RUNS A WHOLE WAR AND CHECKS     *
C*            THAT IT ENDS NO-WIN.                                   *
C*                                                                   *
C*  NOTE      NOTHING IS KEPT BETWEEN RUNS, AND THE PROGRAM KEEPS NO *
C*            TIME:  THE WAR TRAVELS IN THE STATE BLOCK, AND A MOVE  *
C*            WITH NO INPUT LINE IS ONE TICK OF IT, SENT BY THE      *
C*            HOST.                                                  *
C*********************************************************************
