C*********************************************************************
C*  WOPRLIB.                                                         *
C*  THE GAME LIBRARY:  WHAT EVERY GAME DOES THE SAME WAY.            *
C*                                                                   *
C*  READS THE WOPR/1 REQUEST FRAME, WRITES THE RESPONSE HEADER AND   *
C*  THE ERROR FRAME, AND HOLDS THE TEXT, NUMBER AND RANDOM-NUMBER    *
C*  SERVICES THE GAMES SHARE.  EACH GAME IS ONE MAIN PROGRAM LINKED  *
C*  WITH THIS LIBRARY;  ITS RULES, STATE LINES AND CARDS STAY IN THE *
C*  GAME.  A GAME'S FIRST STATEMENT IS  CALL SETID (ID).             *
C*                                                                   *
C*  MEMBERS   WOPRLIB.F    THE ROUTINES:  THE FRAME (SETID, RDLINE,  *
C*                         PRSHDR ... DIE) AND THE SERVICES (CTOI    *
C*                         ... LCGNXT).  NXTTOK, ITOA, LENTRM AND    *
C*                         UPCASE ARE IN ../../WOPR/LIB/CHRLIB.F,    *
C*                         SHARED WITH THE EXECUTIVE                 *
C*            WOPRCM.INC   COPY MEMBER.  WHAT THE LIBRARY KEEPS:     *
C*                         THE GAME'S WIRE ID.  ONLY THE LIBRARY     *
C*                         COPIES IT                                 *
C*  BUILD     NONE OF ITS OWN.  EVERY GAME'S HARNESS/BUILD.SH        *
C*            COMPILES WOPRLIB.F AND CHRLIB.F WITH THE GAME.         *
C*  TEST      THROUGH THE GAMES' TESTS.  A CHANGE HERE TOUCHES EVERY *
C*            GAME:  REBUILD AND TEST THEM ALL (TOOLS/TEST.SH        *
C*            GAMES).                                                *
C*                                                                   *
C*  NOTE      THE READING IS STRICT:  A HEADER OF EXACTLY THREE      *
C*            TOKENS, A COUNT OF AT MOST NINE DIGITS WITH NOTHING    *
C*            AFTER IT, AND A BLANK AFTER THE WORD INPUT.            *
C*  NOTE      DIE WRITES THE ERROR FRAME AND STOPS WITH 1.           *
C*  NOTE      LCGNXT IS LEHMER'S GENERATOR, PARK AND MILLER'S        *
C*            MINIMAL STANDARD, BY SCHRAGE'S METHOD, SO EVERY STEP   *
C*            STAYS INSIDE A FULLWORD.                               *
C*********************************************************************
