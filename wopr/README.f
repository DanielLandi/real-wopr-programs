C*********************************************************************
C*  W.O.P.R.                                                         *
C*  THE EXECUTIVE:  THE PROGRAM THAT OWNS A TERMINAL SESSION.        *
C*                                                                   *
C*  RUNS ONE TURN AND STOPS:  READS ONE SYSTEM/1 REQUEST ON UNIT 5   *
C*  AND WRITES ONE RESPONSE ON UNIT 6.  IT ANSWERS THE LINE, TAKES   *
C*  THE LOGON, AND ATTACHES THE TERMINAL TO ONE PROGRAM AT A TIME:   *
C*  THE DIALOGUE PROCESSOR, A GAME, OR THE NORAD CONSOLE.  A FEW     *
C*  RESERVED WORDS ALWAYS MEAN THE MONITOR.  IT REACHES THE OTHER    *
C*  PROGRAMS BY ENDING A TURN WITH A CALL, AND IS RESUMED WITH THE   *
C*  REPLY.  AFTER A GAME THAT ENDS NO-WIN IT PLAYS OUT EVERY         *
C*  STRATEGY IN ITS TABLE AND PRINTS EACH ONE AND ITS WINNER.        *
C*                                                                   *
C*  MEMBERS   MAIN.F       THE TURN, THE REQUEST, BLOCK DATA WOPRTB  *
C*            MONITOR.F    A LINE TYPED, AND WHAT IT IS FOR          *
C*            RESUME.F     A TURN TAKEN UP AGAIN WITH A REPLY        *
C*            CLOCK.F      THE WAR THAT RUNS ON, AND THE LINE CLOCK  *
C*            ENDING.F     THE STRATEGIES PLAYED OUT, THE VERDICT    *
C*            SCREEN.F     THE TUBE, AND THE RESPONSE WRITTEN        *
C*            WOPR*.INC    COPY MEMBERS.  LIMITS, REQUEST, COMMAREA, *
C*                         FACTS, RESPONSE, VOICE, TABLES, WAR       *
C*            SCENARIO.INC THE STRATEGY TABLE, AS DATA               *
C*            THEATRES.INC THE THEATRE TABLE, AS DATA                *
C*  LIBRARY   LIB/SYS1LIB.F, THE SYSTEM/1 SERVICE LIBRARY, AND       *
C*            LIB/CHRLIB.F, ITS CHARACTER ROUTINES                   *
C*  BUILD     HARNESS/BUILD.SH                                       *
C*  TEST      HARNESS/TESTS.  EACH .IN, RUN THROUGH THE PROGRAM,     *
C*            MUST GIVE ITS .OUT BYTE FOR BYTE.                      *
C*                                                                   *
C*  NOTE      NOTHING IS KEPT BETWEEN CALLS.  THE SESSION TRAVELS IN *
C*            THE STATE BLOCK (THE COMMAREA, WOPRCA.INC);  WHAT THE  *
C*            EXECUTIVE CANNOT KNOW FOR ITSELF ARRIVES IN THE FACTS  *
C*            BLOCK EVERY TURN (WOPRFC.INC).  IT KEEPS NO TIME:  THE *
C*            HOST SENDS TICK.  EVERY LINE IT SAYS IS IN WOPRVO.INC. *
C*********************************************************************
