C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = WOPRLIB                                       *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. GAME LIBRARY -- SERVICE ROUTINES     *
C*                                                                   *
C*  FUNCTION         = WHAT EVERY GAME DOES THE SAME WAY:  READ THE  *
C*                     WOPR/1 REQUEST FRAME, WRITE THE RESPONSE      *
C*                     HEADER AND THE ERROR FRAME, AND THE SMALL     *
C*                     TEXT AND NUMBER SERVICES THE GAMES SHARE.     *
C*                     EACH GAME IS ONE MAIN PROGRAM LINKED WITH     *
C*                     THIS LIBRARY.  THE GAME'S OWN RULES, ITS      *
C*                     STATE LINES AND ITS CARDS STAY IN THE GAME.   *
C*                                                                   *
C*  THE REQUEST      = WOPR/1 <GAME> NEW|MOVE|QUERY                  *
C*                     STATE <N>, THEN N STATE LINES                 *
C*                     INPUT <TEXT>                  (OPTIONAL)      *
C*                     END                                           *
C*                     THE HEADER IS EXACTLY THREE TOKENS, THE FIRST *
C*                     IN COLUMN 1.  A COUNT OR A NUMBER IS AN       *
C*                     UNSIGNED INTEGER OF AT MOST NINE DIGITS WITH  *
C*                     NOTHING AFTER IT (A STATE LINE THAT MUST HOLD *
C*                     A FULLWORD MAY HAVE TEN:  PRSKEY).  THE WORD  *
C*                     INPUT IS FOLLOWED BY A BLANK.  PACK.MD GIVES  *
C*                     THE WHOLE FORMAT.                             *
C*                                                                   *
C*  THE RESPONSE     = WOPR/1 <GAME> OK, THEN THE GAME'S OWN STATE,  *
C*                     DISPLAY, STATUS AND RESULT LINES, THEN END.   *
C*                                                                   *
C*  EXIT, ERROR      = DIE WRITES AN ERROR FRAME AND STOPS WITH 1.   *
C*                                                                   *
C*  COPY MEMBERS     = WOPRCM                                        *
C*                                                                   *
C*  USE              = A GAME'S FIRST STATEMENT IS  CALL SETID (ID), *
C*                     ITS WIRE ID IN LOWER CASE AS PACK.MD SPELLS   *
C*                     IT;  DIE AND PUTHDR WRITE IT BACK.            *
C*                                                                   *
C*  ROUTINES         = THE FRAME    SETID RDLINE PRSHDR PRSCNT       *
C*                                  PRSINT PRSKEY RDINP PUTHDR PUT   *
C*                                  PUTTRM PUTBLK DIE                *
C*                     SERVICE      NXTTOK CTOI CTOIN ITOA LENTRM    *
C*                                  LEFTNB UPCASE LCGNXT             *
C*                                                                   *
C*********************************************************************
C
C*********************************************************************
C*  SETID -- RECORD THE GAME'S WIRE ID (1 TO 16 CHARACTERS) FOR THE  *
C*           RESPONSE HEADER.  CALLED ONCE, BEFORE ANYTHING ELSE.    *
C*********************************************************************
      SUBROUTINE SETID (ID)
      INCLUDE 'WOPRCM.INC'
      CHARACTER ID*(*)
      INTEGER LENTRM
C
      GAMEID = ID
      LGAMID = LENTRM (ID)
      IF (LGAMID .GT. 16) LGAMID = 16
      RETURN
      END
C*********************************************************************
C*  RDLINE -- READ ONE LINE OF THE REQUEST.  END OF INPUT IS AN      *
C*            ERROR.  A TRAILING CARRIAGE RETURN IS BLANKED.         *
C*********************************************************************
      SUBROUTINE RDLINE (LINE)
      CHARACTER LINE*(*)
      INTEGER IOS, N, LENTRM
C
      READ (5,9000,IOSTAT=IOS) LINE
 9000 FORMAT (A)
      IF (IOS .NE. 0) CALL DIE ('UNEXPECTED END OF REQUEST')
C
C  A MODERN HOST MAY END ITS LINES CR LF.  CHAR(13) IS THE ASCII
C  CARRIAGE RETURN, THE ONE CODE POINT NAMED IN THE LIBRARY;  ON AN
C  EBCDIC MACHINE THE HOST'S LINE ENDS WOULD NEVER REACH US AS DATA.
C
      N = LENTRM (LINE)
      IF (N .GT. 0) THEN
         IF (LINE(N:N) .EQ. CHAR(13)) LINE(N:N) = ' '
      END IF
      RETURN
      END
C*********************************************************************
C*  PRSHDR -- CHECK THE REQUEST HEADER,  WOPR/1 <GAME> <COMMAND>,    *
C*            AND RETURN THE COMMAND.  EXACTLY THREE TOKENS, THE     *
C*            FIRST IN COLUMN 1.  ERRORS IN THIS ORDER:  MALFORMED   *
C*            HEADER, UNSUPPORTED PROTOCOL, WRONG GAME, UNKNOWN      *
C*            COMMAND.                                               *
C*********************************************************************
      SUBROUTINE PRSHDR (LINE, CMD)
      INCLUDE 'WOPRCM.INC'
      CHARACTER LINE*(*), CMD*(*)
      INTEGER POS, IB1, IE1, IB2, IE2, IB3, IE3, IB4, IE4
C
      POS = 1
      CALL NXTTOK (LINE, POS, IB1, IE1)
      CALL NXTTOK (LINE, POS, IB2, IE2)
      CALL NXTTOK (LINE, POS, IB3, IE3)
      CALL NXTTOK (LINE, POS, IB4, IE4)
      IF (IB3 .EQ. 0 .OR. IB4 .NE. 0) CALL DIE ('MALFORMED HEADER')
      IF (IB1 .NE. 1) CALL DIE ('UNSUPPORTED PROTOCOL')
      IF (LINE(IB1:IE1) .NE. 'WOPR/1')
     *   CALL DIE ('UNSUPPORTED PROTOCOL')
      IF (LINE(IB2:IE2) .NE. GAMEID(1:LGAMID)) CALL DIE ('WRONG GAME')
      IF (LINE(IB3:IE3) .NE. 'NEW' .AND. LINE(IB3:IE3) .NE. 'MOVE'
     *    .AND. LINE(IB3:IE3) .NE. 'QUERY') CALL DIE ('UNKNOWN COMMAND')
      CMD = LINE(IB3:IE3)
      RETURN
      END
C*********************************************************************
C*  PRSCNT -- THE LINE COUNT OF  STATE <N>.                          *
C*********************************************************************
      INTEGER FUNCTION PRSCNT (LINE)
      CHARACTER LINE*(*)
      INTEGER LENTRM, CTOI
C
      IF (LENTRM(LINE) .LT. 7 .OR. LINE(1:6) .NE. 'STATE ')
     *   CALL DIE ('MISSING STATE BLOCK')
      PRSCNT = CTOI (LINE(7:))
      IF (PRSCNT .LT. 0) CALL DIE ('BAD STATE COUNT')
      RETURN
      END
C*********************************************************************
C*  PRSINT -- THE NUMBER ON A STATE LINE  <KEY><N>.  KEY CARRIES ITS *
C*            OWN TRAILING BLANK, AS IN  'CHIPS '.  AT MOST NINE     *
C*            DIGITS;  A FAULT IS  BAD STATE LINE.  (PRSKEY WITH     *
C*            THOSE TWO CHOSEN.)                                     *
C*********************************************************************
      INTEGER FUNCTION PRSINT (LINE, KEY)
      CHARACTER LINE*(*), KEY*(*)
      INTEGER PRSKEY
C
      PRSINT = PRSKEY (LINE, KEY, 9, 'BAD STATE LINE')
      RETURN
      END
C*********************************************************************
C*  PRSKEY -- THE NUMBER ON A STATE LINE  <KEY><N>,  OF AT MOST      *
C*            NDIG DIGITS (9 OR 10, SEE CTOIN).  KEY CARRIES ITS OWN *
C*            TRAILING BLANK, AS IN  'HAND '.  A LINE WITHOUT ITS    *
C*            KEY, OR WITHOUT A CLEAN NUMBER AFTER IT, IS AN ERROR   *
C*            FRAME CARRYING THE GAME'S OWN WORDS, ERRTXT.           *
C*********************************************************************
      INTEGER FUNCTION PRSKEY (LINE, KEY, NDIG, ERRTXT)
      CHARACTER LINE*(*), KEY*(*), ERRTXT*(*)
      INTEGER NDIG, K, LENTRM, CTOIN
C
      K = LEN (KEY)
      IF (LENTRM(LINE) .LE. K .OR. LINE(1:K) .NE. KEY)
     *   CALL DIE (ERRTXT)
      PRSKEY = CTOIN (LINE(K+1:), NDIG)
      IF (PRSKEY .LT. 0) CALL DIE (ERRTXT)
      RETURN
      END
C*********************************************************************
C*  RDINP -- READ WHAT FOLLOWS THE STATE BLOCK:  AN OPTIONAL         *
C*           INPUT <TEXT> LINE, THEN END.  MOVE GETS THE TEXT,       *
C*           LEFT-JUSTIFIED (BLANK WHEN THERE IS NONE) AND CUT AT    *
C*           MOVE'S LENGTH;  HASINP SAYS WHETHER THE LINE WAS THERE. *
C*           AN INPUT LINE WITH NOTHING AFTER THE WORD IS AN ERROR   *
C*           FRAME CARRYING THE GAME'S OWN WORDS, ERRTXT (INVALID    *
C*           MOVE, BAD CARD ... AS THE GAME ANSWERS A BAD ONE).      *
C*********************************************************************
      SUBROUTINE RDINP (MOVE, HASINP, ERRTXT)
      CHARACTER MOVE*(*), ERRTXT*(*)
      LOGICAL HASINP
      CHARACTER LINE*1024
      INTEGER LENTRM, LEFTNB
C
      MOVE   = ' '
      HASINP = .FALSE.
      CALL RDLINE (LINE)
      IF (LINE(1:6) .EQ. 'INPUT ') THEN
         IF (LENTRM(LINE) .LT. 7) CALL DIE (ERRTXT)
         MOVE   = LINE(LEFTNB(LINE,7):)
         HASINP = .TRUE.
         CALL RDLINE (LINE)
      END IF
      IF (LINE .NE. 'END') CALL DIE ('MISSING END')
      RETURN
      END
C*********************************************************************
C*  PUTHDR -- WRITE THE RESPONSE HEADER,  WOPR/1 <GAME> OK.          *
C*********************************************************************
      SUBROUTINE PUTHDR
      INCLUDE 'WOPRCM.INC'
C
      WRITE (6,9000) GAMEID(1:LGAMID)
 9000 FORMAT ('WOPR/1 ',A,' OK')
      RETURN
      END
C*********************************************************************
C*  PUT -- WRITE ONE LINE OF THE RESPONSE.                           *
C*********************************************************************
      SUBROUTINE PUT (TEXT)
      CHARACTER TEXT*(*)
C
      WRITE (6,9000) TEXT
 9000 FORMAT (A)
      RETURN
      END
C*********************************************************************
C*  PUTTRM -- WRITE ONE LINE OF THE RESPONSE WITHOUT ITS TRAILING    *
C*            BLANKS;  A BLANK LINE GOES OUT EMPTY.                  *
C*********************************************************************
      SUBROUTINE PUTTRM (TEXT)
      CHARACTER TEXT*(*)
      INTEGER L, LENTRM
C
      L = LENTRM (TEXT)
      IF (L .EQ. 0) THEN
         WRITE (6,9000)
      ELSE
         CALL PUT (TEXT(1:L))
      END IF
 9000 FORMAT ()
      RETURN
      END
C*********************************************************************
C*  PUTBLK -- WRITE ONE BLOCK OF THE RESPONSE:  THE LINE  <KEY> <N>  *
C*            (DISPLAY 12, FEED 3), THEN THE N LINES OF TEXT, EACH   *
C*            WITHOUT ITS TRAILING BLANKS (PUTTRM).                  *
C*********************************************************************
      SUBROUTINE PUTBLK (KEY, TEXT, N)
      CHARACTER KEY*(*), TEXT(*)*(*)
      INTEGER N, I, L
      CHARACTER NUM*12
C
      CALL ITOA (N, NUM, L)
      WRITE (6,9000) KEY, NUM(1:L)
 9000 FORMAT (A,' ',A)
      DO 100 I = 1, N
         CALL PUTTRM (TEXT(I))
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  DIE -- THE REQUEST CANNOT BE SERVED.  WRITE AN ERROR FRAME       *
C*         CARRYING TEXT AND STOP WITH A NON-ZERO RETURN CODE.       *
C*********************************************************************
      SUBROUTINE DIE (TEXT)
      CHARACTER TEXT*(*)
C
      CALL PUTHDR
      CALL PUT ('STATE 0')
      CALL PUT ('DISPLAY 0')
      CALL PUT ('STATUS ERROR')
      WRITE (6,9000) TEXT
 9000 FORMAT ('RESULT ',A)
      CALL PUT ('END')
      STOP 1
      END
C*********************************************************************
C*  NXTTOK -- FIND THE NEXT BLANK-DELIMITED TOKEN OF LINE AT OR      *
C*            AFTER POS.  IT IS LINE(IB:IE);  IB IS 0 WHEN THERE IS  *
C*            NONE.  POS IS LEFT JUST PAST IT.                       *
C*********************************************************************
      SUBROUTINE NXTTOK (LINE, POS, IB, IE)
      CHARACTER LINE*(*)
      INTEGER POS, IB, IE, N
C
      N = LEN (LINE)
      IB = 0
      IE = 0
  100 IF (POS .GT. N) RETURN
      IF (LINE(POS:POS) .EQ. ' ') THEN
         POS = POS + 1
         GO TO 100
      END IF
      IB = POS
  200 IF (POS .LE. N) THEN
         IF (LINE(POS:POS) .NE. ' ') THEN
            POS = POS + 1
            GO TO 200
         END IF
      END IF
      IE = POS - 1
      RETURN
      END
C*********************************************************************
C*  CTOI -- THE UNSIGNED INTEGER WRITTEN IN S, LEADING BLANKS        *
C*          ALLOWED.  -1 WHEN S IS NOT ONE:  A SIGN, ANYTHING AFTER  *
C*          THE DIGITS, OR MORE THAN NINE DIGITS.  (CTOIN, NINE.)    *
C*********************************************************************
      INTEGER FUNCTION CTOI (S)
      CHARACTER S*(*)
      INTEGER CTOIN
C
      CTOI = CTOIN (S, 9)
      RETURN
      END
C*********************************************************************
C*  CTOIN -- THE UNSIGNED INTEGER WRITTEN IN S IN AT MOST NDIG       *
C*           DIGITS, LEADING BLANKS ALLOWED.  -1 WHEN S IS NOT ONE:  *
C*           A SIGN, ANYTHING AFTER THE DIGITS, MORE THAN NDIG       *
C*           DIGITS, OR A VALUE PAST 2147483647, THE LARGEST         *
C*           FULLWORD.  NINE DIGITS ALWAYS FIT;  TEN ARE FOR A STATE *
C*           NUMBER THAT MAY GROW PAST 999999999 (A SEED, A HAND     *
C*           COUNT, A MASK).  THE TEST BEFORE EACH DIGIT IS ADDED    *
C*           KEEPS THE SUM INSIDE A FULLWORD.                        *
C*********************************************************************
      INTEGER FUNCTION CTOIN (S, NDIG)
      CHARACTER S*(*)
      INTEGER NDIG, MAXINT
      PARAMETER (MAXINT=2147483647)
      INTEGER I, K, N, D, V, LENTRM, LEFTNB
C
      CTOIN = -1
      N = LENTRM (S)
      IF (N .EQ. 0) RETURN
      I = LEFTNB (S, 1)
      IF (N - I + 1 .GT. NDIG) RETURN
      V = 0
      DO 200 K = I, N
         D = INDEX ('0123456789', S(K:K)) - 1
         IF (D .LT. 0) RETURN
         IF (V .GT. (MAXINT - D)/10) RETURN
         V = 10*V + D
  200 CONTINUE
      CTOIN = V
      RETURN
      END
C*********************************************************************
C*  ITOA -- N IN DECIMAL, LEFT-JUSTIFIED IN S.  L IS ITS LENGTH.     *
C*********************************************************************
      SUBROUTINE ITOA (N, S, L)
      INTEGER N, L, I
      CHARACTER S*(*)
      CHARACTER BUF*12
C
      WRITE (BUF,9000) N
 9000 FORMAT (I12)
      I = 1
  100 IF (BUF(I:I) .EQ. ' ') THEN
         I = I + 1
         GO TO 100
      END IF
      S = BUF(I:12)
      L = 13 - I
      RETURN
      END
C*********************************************************************
C*  LENTRM -- LENGTH OF S WITHOUT ITS TRAILING BLANKS.               *
C*********************************************************************
      INTEGER FUNCTION LENTRM (S)
      CHARACTER S*(*)
      INTEGER I
C
      DO 100 I = LEN (S), 1, -1
         IF (S(I:I) .NE. ' ') GO TO 200
  100 CONTINUE
      I = 0
  200 LENTRM = I
      RETURN
      END
C*********************************************************************
C*  LEFTNB -- THE FIRST NON-BLANK CHARACTER OF S AT OR AFTER K;  0   *
C*            WHEN THERE IS NONE.                                    *
C*********************************************************************
      INTEGER FUNCTION LEFTNB (S, K)
      CHARACTER S*(*)
      INTEGER K, I
C
      DO 100 I = K, LEN (S)
         IF (S(I:I) .NE. ' ') THEN
            LEFTNB = I
            RETURN
         END IF
  100 CONTINUE
      LEFTNB = 0
      RETURN
      END
C*********************************************************************
C*  UPCASE -- FOLD S TO CAPITALS IN PLACE.  EACH LETTER IS LOOKED    *
C*            UP BY INDEX IN THE TWO ALPHABETS, SO THE FOLD IS RIGHT *
C*            IN ANY CHARACTER CODE, EBCDIC AS WELL AS ASCII.  THE   *
C*            LOWER-CASE ALPHABET IS THE ONE PLACE THE LIBRARY       *
C*            SPELLS LOWER CASE:  IT IS WHAT A TERMINAL MAY SEND.    *
C*            THE ALPHABETS ARE VARIABLES SET BY DATA, NOT NAMED     *
C*            CONSTANTS:  FORTRAN 77 TAKES A SUBSTRING OF A VARIABLE *
C*            ONLY.                                                  *
C*********************************************************************
      SUBROUTINE UPCASE (S)
      CHARACTER S*(*)
      CHARACTER UPPER*26, LOWER*26
      INTEGER I, K
      SAVE UPPER, LOWER
      DATA UPPER /'ABCDEFGHIJKLMNOPQRSTUVWXYZ'/
      DATA LOWER /'abcdefghijklmnopqrstuvwxyz'/
C
      DO 100 I = 1, LEN (S)
         K = INDEX (LOWER, S(I:I))
         IF (K .GT. 0) S(I:I) = UPPER(K:K)
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  LCGNXT -- ONE STEP OF LEHMER'S GENERATOR, S = 16807*S MOD        *
C*            (2**31-1) (LEWIS, GOODMAN AND MILLER, IBM SYSTEMS      *
C*            JOURNAL, 1969), BY SCHRAGE'S METHOD SO THAT NO PRODUCT *
C*            LEAVES A FULLWORD.  S MUST START IN 1 .. 2**31-2.      *
C*********************************************************************
      SUBROUTINE LCGNXT (S)
      INTEGER S, K
C
      K = S / 127773
      S = 16807 * (S - K*127773) - 2836*K
      IF (S .LE. 0) S = S + 2147483647
      RETURN
      END
