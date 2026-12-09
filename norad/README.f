C*********************************************************************
C*  NORAD OPERATIONS.                                                *
C*  THE OPERATOR CONSOLE.                                            *
C*                                                                   *
C*  RUNS ONE TURN AND STOPS:  READS ONE SYSTEM/1 REQUEST ON UNIT 5   *
C*  AND WRITES ONE RESPONSE ON UNIT 6.  IT IS THE PROGRAM A NORAD    *
C*  TERMINAL IS ATTACHED TO ONCE ITS ROSTER LOGON IS ACCEPTED, AND   *
C*  IT ANSWERS SITREP, TRACKS, EVENTS AND SET DEFCON.  IT ONLY       *
C*  OBSERVES:  IT NEVER ATTACHES TO A GAME.  WHAT IT CANNOT DO ALONE *
C*  IT ASKS OF ITS HOST WITH A CALL (RADAR, JOURNAL, DEFCON) AND IS  *
C*  RESUMED WITH THE REPLY.                                          *
C*                                                                   *
C*  MEMBERS   MAIN.F       THE TURN, THE LINE TYPED, THE RESPONSE    *
C*            READOUT.F    THE INSTRUMENTS:  SITREP AND THE ANSWERS  *
C*                         TO THE CALLS                              *
C*            NORLM.INC    COPY MEMBER.  LIMITS AND TABLE WIDTHS     *
C*            NORRQ.INC    COPY MEMBER.  REPLY LINES AND FACTS       *
C*            NORCA.INC    COPY MEMBER.  THE COMMAREA                *
C*            NOROU.INC    COPY MEMBER.  THE RESPONSE AS IT IS MADE  *
C*            NORVO.INC    COPY MEMBER.  EVERY LINE THE CONSOLE SAYS *
C*  LIBRARY   ../WOPR/LIB/SYS1LIB.F, THE SYSTEM/1 SERVICE LIBRARY,   *
C*            AND ../WOPR/LIB/CHRLIB.F, ITS CHARACTER ROUTINES, BOTH *
C*            SHARED WITH THE EXECUTIVE.  THIS PROGRAM BUILDS ONLY   *
C*            BESIDE ../WOPR.                                        *
C*  BUILD     HARNESS/BUILD.SH                                       *
C*  TEST      HARNESS/TESTS.  EACH .IN, RUN THROUGH THE PROGRAM,     *
C*            MUST GIVE ITS .OUT BYTE FOR BYTE.                      *
C*                                                                   *
C*  NOTE      NOTHING IS KEPT BETWEEN CALLS.  THE COMMAREA TRAVELS   *
C*            IN THE STATE BLOCK;  WHO IS LOGGED ON, THE CLEARANCE   *
C*            AND DEFCON ARRIVE IN THE FACTS BLOCK EVERY TURN.       *
C*  NOTE      JOVIAL J73 WOULD BE THE HISTORICAL LANGUAGE.  THIS     *
C*            CHARACTER PROGRAM IS FORTRAN 77, AND MAIN.F SAYS WHY.  *
C*********************************************************************
