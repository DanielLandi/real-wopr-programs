C*********************************************************************
C*  SYS1LIB.                                                         *
C*  THE SYSTEM/1 SERVICE LIBRARY.                                    *
C*                                                                   *
C*  WHAT EVERY PROGRAM THAT SPEAKS SYSTEM/1 DOES THE SAME WAY:  READ *
C*  THE REQUEST FRAME INTO THE INTERFACE BLOCK AND THE CALLER'S OWN  *
C*  STORAGE, WRITE THE BLOCKS OF THE RESPONSE FRAME, REFUSE A FRAME  *
C*  IT CANNOT READ, AND THE CHARACTER SERVICES THOSE PROGRAMS SHARE. *
C*  THE EXECUTIVE IN .. AND THE NORAD CONSOLE IN ../../NORAD ARE     *
C*  EACH ONE MAIN PROGRAM LINKED WITH IT.  A PROGRAM'S FIRST         *
C*  STATEMENT IS CALL S1INIT (ID).                                   *
C*                                                                   *
C*  MEMBERS   SYS1LIB.F    THE ROUTINES:  FRAME IN (S1INIT, S1HDR,   *
C*                         S1STAT, S1BODY), FRAME OUT (S1OK ...      *
C*                         S1END, S1FAIL), AND THE SERVICES          *
C*            CHRLIB.F     NXTTOK, ITOA, LENTRM AND UPCASE, THE      *
C*                         CHARACTER ROUTINES THIS LIBRARY AND THE   *
C*                         GAME LIBRARY (../../GAMES/LIB) BOTH CALL  *
C*            S1EIB.INC    COPY MEMBER.  THE INTERFACE BLOCK:  THE   *
C*                         REQUEST AS READ, AND LL, THE CARD LENGTH  *
C*            S1CTL.INC    COPY MEMBER.  THE SCREEN'S CONTROL        *
C*                         CHARACTERS, SET ONCE BY S1INIT            *
C*  BUILD     NONE OF ITS OWN.  THE EXECUTIVE'S AND THE CONSOLE'S    *
C*            HARNESS/BUILD.SH EACH COMPILE SYS1LIB.F AND CHRLIB.F   *
C*            WITH THE PROGRAM;  EVERY GAME'S COMPILES CHRLIB.F.     *
C*  TEST      THROUGH THE TESTS OF BOTH PROGRAMS.  A CHANGE HERE     *
C*            TOUCHES BOTH:  REBUILD AND TEST BOTH.  A CHANGE TO     *
C*            CHRLIB.F TOUCHES THE GAMES TOO (TOOLS/TEST.SH).        *
C*                                                                   *
C*  NOTE      S1FAIL WRITES A PROTOCOL-ERROR FRAME AND STOPS WITH 1. *
C*  NOTE      LETTERS ARE FOLDED AND DIGITS READ BY INDEX INTO AN    *
C*            ALPHABET, SO THE SERVICES ARE RIGHT IN EBCDIC AS WELL  *
C*            AS ASCII.  S1INIT IS THE ONE PLACE A CHARACTER IS      *
C*            NAMED BY ITS CODE.                                     *
C*********************************************************************
