C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = SYS1LIB                                       *
C*                                                                   *
C*  DESCRIPTIVE NAME = SYSTEM/1 SERVICE LIBRARY                      *
C*                                                                   *
C*  FUNCTION         = WHAT EVERY PROGRAM THAT SPEAKS SYSTEM/1 DOES  *
C*                     THE SAME WAY: READ THE REQUEST FRAME INTO THE *
C*                     INTERFACE BLOCK (S1EIB) AND INTO THE CALLER'S *
C*                     OWN STORAGE, WRITE THE RESPONSE FRAME'S       *
C*                     BLOCKS, REFUSE A FRAME IT CANNOT READ (THE    *
C*                     PROTOCOL-ERROR EXIT), AND THE CHARACTER       *
C*                     SERVICES THOSE PROGRAMS SHARE.  THE W.O.P.R.  *
C*                     EXECUTIVE AND THE NORAD OPERATOR CONSOLE ARE  *
C*                     EACH ONE MAIN PROGRAM LINKED WITH IT.  WHAT A *
C*                     PROGRAM DECIDES, ITS COMMAREA LINES AND ITS   *
C*                     FACTS STAY IN THE PROGRAM.                    *
C*                                                                   *
C*  THE REQUEST      = SYSTEM/1 <PROGRAM> <VERB>                     *
C*                     STATE <N>, THEN N LINES    (THE COMMAREA)     *
C*                     INPUT <LINE>               (OPTIONAL)         *
C*                     FACTS <N>, THEN N LINES    (OPTIONAL)         *
C*                     REPLY <PEER> <STATUS> <N>, THEN N LINES       *
C*                                                (OPTIONAL)         *
C*                     END                                           *
C*                     EVERY LINE IS A CARD IMAGE OF LL CHARACTERS;  *
C*                     A LONGER ONE IS CUT THERE.  THE HEADER STARTS *
C*                     IN COLUMN 1 AND ITS SECOND WORD IS THE        *
C*                     PROGRAM'S ID;  THE THIRD, THE VERB, IS THE    *
C*                     PROGRAM'S BUSINESS (S1HDR).  AFTER THE STATE  *
C*                     BLOCK THE OTHER BLOCKS MAY COME IN ANY ORDER, *
C*                     AND A LINE THAT IS NONE OF THEM IS READ PAST  *
C*                     (S1BODY).  INPUT ALONE IS A BLANK LINE TYPED. *
C*                     A COUNT IS THE WORD AFTER THE KEY.            *
C*                     A NUMBER ON THE WIRE IS A DECIMAL INTEGER,    *
C*                     SIGNED OR NOT, THAT FITS A FULLWORD;  A BLANK *
C*                     FIELD IS 0;  ANYTHING ELSE REFUSES THE FRAME  *
C*                     (TOINT).                                      *
C*                                                                   *
C*  THE RESPONSE     = SYSTEM/1 <PROGRAM> OK                         *
C*                     STATE <N>, THEN N LINES                       *
C*                     DISPLAY <N>, THEN N LINES                     *
C*                     FEED <N>, THEN N LINES     (OPTIONAL)         *
C*                     CALL <PEER> <N>, THEN N LINES  (OPTIONAL)     *
C*                     PROMPT <TEXT>              (OPTIONAL)         *
C*                     NOECHO                     (AFTER PROMPT)     *
C*                     LINE UP OR LINE DROP                          *
C*                     END                                           *
C*                     THE LIBRARY WRITES EACH BLOCK;  THE PROGRAM   *
C*                     DECIDES WHAT IS IN IT AND CALLS THE WRITERS   *
C*                     IN THIS ORDER.  PACK.MD GIVES THE WHOLE       *
C*                     FORMAT.                                       *
C*                                                                   *
C*  EXIT, ERROR      = S1FAIL WRITES A PROTOCOL-ERROR FRAME AND      *
C*                     STOPS WITH 1:  SYSTEM/1 <PROGRAM> OK, STATE   *
C*                     0, DISPLAY 1, PROTOCOL ERROR: <WHY>, LINE     *
C*                     DROP, END.  THE LIBRARY'S OWN REASONS:  EMPTY *
C*                     REQUEST, BAD HEADER, WRONG PROGRAM, MISSING   *
C*                     STATE, STATE OUT OF RANGE, SHORT STATE BLOCK, *
C*                     MISSING END, FACTS OUT OF RANGE, SHORT FACTS  *
C*                     BLOCK, REPLY OUT OF RANGE, SHORT REPLY BLOCK, *
C*                     BAD NUMBER.                                   *
C*                                                                   *
C*  COPY MEMBERS     = S1EIB  THE REQUEST AS READ, AND LL            *
C*                     S1CTL  THE SCREEN'S CONTROL CHARACTERS        *
C*                                                                   *
C*  USE              = A PROGRAM'S FIRST STATEMENT IS  CALL S1INIT   *
C*                     (ID), ITS WIRE ID IN LOWER CASE AS PACK.MD    *
C*                     SPELLS IT.  IT THEN CALLS S1HDR, S1STAT, ITS  *
C*                     OWN READER OF THE STATE LINES, AND S1BODY     *
C*                     WITH ITS OWN READER OF A FACTS LINE;          *
C*                     DECIDES;  AND ANSWERS WITH S1OK AND THE BLOCK *
C*                     WRITERS.                                      *
C*                                                                   *
C*  PERIOD           = FORTRAN 77 AS VS FORTRAN TOOK IT, WITH        *
C*                     INCLUDE.  LETTERS ARE FOLDED AND DIGITS READ  *
C*                     BY INDEX INTO AN ALPHABET, SO THE SERVICES    *
C*                     ARE RIGHT IN ANY CHARACTER CODE, EBCDIC AS    *
C*                     WELL AS ASCII;  THE SCREEN CONTROLS ARE THE   *
C*                     ONE PLACE A CODE IS NAMED (S1INIT).           *
C*                                                                   *
C*  ROUTINES         = FRAME IN   S1INIT S1HDR S1STAT S1BODY         *
C*                                S1READ S1FLD                       *
C*                     FRAME OUT  S1OK S1NUM S1KEY S1PUT S1PUTL      *
C*                                S1DISP S1AT S1CALL S1PRMT S1LINE   *
C*                                S1END S1FAIL                       *
C*                     SERVICE    NXTTOK WORD REST LJUST LENTRM      *
C*                                UPCASE LOCASE SQUEEZ UNDERL ISDIG  *
C*                                ISBLNK ISALNM GETINT TOINT ITOA    *
C*                                APPEND APPTRM APPINT PUTCOL        *
C*                                                                   *
C*********************************************************************
C
C*********************************************************************
C*  S1INIT -- START-UP.  RECORD THE PROGRAM'S WIRE ID (1 TO 16       *
C*            CHARACTERS) FOR THE HEADERS, AND SET THE SCREEN'S      *
C*            CONTROL CHARACTERS.  CALLED ONCE, BEFORE ANYTHING      *
C*            ELSE.                                                  *
C*********************************************************************
      SUBROUTINE S1INIT (ID)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'S1CTL.INC'
      CHARACTER ID*(*)
      INTEGER LENTRM
C
      S1PROG = ID
      LPROG = LENTRM (ID)
      IF (LPROG .GT. 16) LPROG = 16
C
C  CODE  NAME  WHAT IT MEANS IN A DISPLAY LINE (PACK.MD)
C   12   FF    FORM FEED:  CLEAR THE TUBE;  THE NEXT CHARACTER LANDS
C              TOP LEFT
C   14   SO    SHIFT-OUT:  WHAT FOLLOWS IS DRAWN, AT THE LINE'S
C              DRAWING SPEED, NOT TYPED;  TWICE, PUT DOWN AT ONCE
C   15   SI    SHIFT-IN:  TYPED AGAIN;  IT ENDS BOTH SHIFTS
C   18   DC2   UNDERLINE ON (ULON)
C   20   DC4   UNDERLINE OFF (ULOFF)
C   22   SYN   THE LINE IDLES ONE CHARACTER TIME, PRINTING NOTHING
C  AND TWO THAT ARE NOT THE SCREEN'S BUT ARE MET IN ITS LINES
C    9   TAB   A TAB A TERMINAL MAY SEND IN A TYPED LINE (SQUEEZ)
C   10   NL    THE LINE FEED THAT ENDS EACH LINE OF A DISPLAY
C
      FF    = CHAR (12)
      SO    = CHAR (14)
      SI    = CHAR (15)
      ULON  = CHAR (18)
      ULOFF = CHAR (20)
      SYN   = CHAR (22)
      TAB   = CHAR (9)
      NL    = CHAR (10)
      RETURN
      END
C*********************************************************************
C*  S1HDR -- READ AND CHECK THE REQUEST HEADER, SYSTEM/1 <PROGRAM>   *
C*           <VERB>.  THE VERB GOES TO RQVERB AS IT STANDS.  ERRORS  *
C*           IN THIS ORDER:  EMPTY REQUEST, BAD HEADER, WRONG        *
C*           PROGRAM.                                                *
C*********************************************************************
      SUBROUTINE S1HDR
      INCLUDE 'S1EIB.INC'
      CHARACTER LINE*(LL), W*(LL)
C
      CALL S1READ (LINE, 'EMPTY REQUEST')
      IF (LINE(1:9) .NE. 'SYSTEM/1 ') CALL S1FAIL ('BAD HEADER')
      CALL WORD (LINE, 2, W)
      IF (W .NE. S1PROG(1:LPROG)) CALL S1FAIL ('WRONG PROGRAM')
      CALL WORD (LINE, 3, RQVERB)
      RETURN
      END
C*********************************************************************
C*  S1STAT -- READ THE STATE BLOCK, STATE <N> AND ITS N LINES, INTO  *
C*            LINES (THE CALLER'S, OF MAXN LINES).  THE PROGRAM      *
C*            READS THE LINES ITSELF:  THEY ARE ITS COMMAREA.        *
C*********************************************************************
      SUBROUTINE S1STAT (LINES, MAXN, N)
      INCLUDE 'S1EIB.INC'
      INTEGER MAXN, N, I, TOINT
      CHARACTER LINES(MAXN)*(*)
      CHARACTER LINE*(LL), W*(LL)
C
      CALL S1READ (LINE, 'MISSING STATE')
      IF (LINE(1:6) .NE. 'STATE ') CALL S1FAIL ('MISSING STATE')
      CALL WORD (LINE, 2, W)
      N = TOINT (W)
      IF (N .LT. 0 .OR. N .GT. MAXN) CALL S1FAIL ('STATE OUT OF RANGE')
      DO 100 I = 1, N
         CALL S1READ (LINES(I), 'SHORT STATE BLOCK')
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  S1BODY -- READ THE REST OF THE REQUEST, TO END:  THE INPUT LINE  *
C*            INTO THE INTERFACE BLOCK;  EACH LINE OF A FACTS BLOCK  *
C*            (AT MOST MAXFC) HANDED AT ONCE TO THE PROGRAM'S OWN    *
C*            ROUTINE FACTLN (LINE);  THE REPLY'S LINES INTO RPLINE  *
C*            (THE CALLER'S, OF MAXRP LINES).  A LATER INPUT OR      *
C*            REPLY REPLACES AN EARLIER ONE;  A LINE THAT STARTS     *
C*            NONE OF THEM IS READ PAST.                             *
C*********************************************************************
      SUBROUTINE S1BODY (FACTLN, MAXFC, RPLINE, MAXRP)
      INCLUDE 'S1EIB.INC'
      EXTERNAL FACTLN
      INTEGER MAXFC, MAXRP, N, I, TOINT
      CHARACTER RPLINE(MAXRP)*(*)
      CHARACTER LINE*(LL), W*(LL)
C
      RQINPT = ' '
      RQHASI = .FALSE.
      RQHASR = .FALSE.
      RPPEER = '-'
      RPSTAT = '-'
      RPN    = 0
  100 CALL S1READ (LINE, 'MISSING END')
      IF (LINE .EQ. 'END') RETURN
      IF (LINE(1:6) .EQ. 'INPUT ') THEN
         RQINPT = LINE(7:)
         RQHASI = .TRUE.
      ELSE IF (LINE .EQ. 'INPUT') THEN
         RQINPT = ' '
         RQHASI = .TRUE.
      ELSE IF (LINE(1:6) .EQ. 'FACTS ') THEN
         CALL WORD (LINE, 2, W)
         N = TOINT (W)
         IF (N .LT. 0 .OR. N .GT. MAXFC)
     *      CALL S1FAIL ('FACTS OUT OF RANGE')
         DO 200 I = 1, N
            CALL S1READ (LINE, 'SHORT FACTS BLOCK')
            CALL FACTLN (LINE)
  200    CONTINUE
      ELSE IF (LINE(1:6) .EQ. 'REPLY ') THEN
         CALL WORD (LINE, 2, RPPEER)
         CALL WORD (LINE, 3, RPSTAT)
         CALL WORD (LINE, 4, W)
         RPN = TOINT (W)
         IF (RPN .LT. 0 .OR. RPN .GT. MAXRP)
     *      CALL S1FAIL ('REPLY OUT OF RANGE')
         DO 300 I = 1, RPN
            CALL S1READ (RPLINE(I), 'SHORT REPLY BLOCK')
  300    CONTINUE
         RQHASR = .TRUE.
      END IF
      GO TO 100
      END
C*********************************************************************
C*  S1READ -- READ ONE CARD IMAGE OF THE REQUEST INTO LINE.  AT THE  *
C*            END OF THE REQUEST THE FRAME IS REFUSED WITH WHY.      *
C*            NOTHING IS TAKEN OFF THE LINE HERE.  THE RUN-TIME      *
C*            LIBRARY ENDS A CARD IMAGE AT A CARRIAGE RETURN, ALONE  *
C*            OR BEFORE THE LINE FEED, SO A FRAME WHOSE LINES END IN *
C*            BOTH READS AS ONE WHOSE LINES END IN A LINE FEED.      *
C*********************************************************************
      SUBROUTINE S1READ (LINE, WHY)
      CHARACTER LINE*(*), WHY*(*)
      INTEGER IOS
C
      READ (5,9000,IOSTAT=IOS) LINE
 9000 FORMAT (A)
      IF (IOS .NE. 0) CALL S1FAIL (WHY)
      RETURN
      END
C*********************************************************************
C*  S1FLD -- THE VALUE OF A ONE-LINE FIELD IN A REPLY'S LINES:       *
C*           EVERYTHING AFTER THE FIRST WORD OF THE FIRST LINE OF    *
C*           LINES(1..N) WHOSE FIRST WORD IS KEY, OR BLANK WHEN NO   *
C*           LINE IS.                                                *
C*********************************************************************
      SUBROUTINE S1FLD (KEY, LINES, N, VAL)
      INCLUDE 'S1EIB.INC'
      INTEGER N, I
      CHARACTER KEY*(*), LINES(*)*(*), VAL*(*)
      CHARACTER W*(LL)
C
      VAL = ' '
      DO 100 I = 1, N
         CALL WORD (LINES(I), 1, W)
         IF (W .EQ. KEY) THEN
            CALL REST (LINES(I), 2, VAL)
            RETURN
         END IF
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  S1OK -- WRITE THE RESPONSE HEADER, SYSTEM/1 <PROGRAM> OK.        *
C*********************************************************************
      SUBROUTINE S1OK
      INCLUDE 'S1EIB.INC'
C
      WRITE (6,9000) S1PROG(1:LPROG)
 9000 FORMAT ('SYSTEM/1 ',A,' OK')
      RETURN
      END
C*********************************************************************
C*  S1NUM -- WRITE ONE LINE, <KEY> <N>:  THE HEAD OF A COUNTED BLOCK *
C*           (STATE, DISPLAY, FEED ...), OR A NUMBER OF THE          *
C*           COMMAREA.                                               *
C*********************************************************************
      SUBROUTINE S1NUM (KEY, N)
      CHARACTER KEY*(*)
      INTEGER N, L
      CHARACTER NUM*12
C
      CALL ITOA (N, NUM, L)
      WRITE (6,9000) KEY, NUM(1:L)
 9000 FORMAT (A,' ',A)
      RETURN
      END
C*********************************************************************
C*  S1KEY -- WRITE ONE LINE, <KEY> <VALUE>, THE VALUE WITHOUT ITS    *
C*           TRAILING BLANKS.  THE BLANK AFTER THE KEY IS WRITTEN    *
C*           EVEN WHEN THE VALUE IS BLANK.                           *
C*********************************************************************
      SUBROUTINE S1KEY (KEY, VAL)
      CHARACTER KEY*(*), VAL*(*)
      INTEGER L, LENTRM
C
      L = LENTRM (VAL)
      IF (L .EQ. 0) THEN
         WRITE (6,9000) KEY
      ELSE
         WRITE (6,9010) KEY, VAL(1:L)
      END IF
 9000 FORMAT (A,' ')
 9010 FORMAT (A,' ',A)
      RETURN
      END
C*********************************************************************
C*  S1PUT -- WRITE ONE LINE WITHOUT ITS TRAILING BLANKS.  A BLANK    *
C*           LINE GOES OUT EMPTY.                                    *
C*********************************************************************
      SUBROUTINE S1PUT (TEXT)
      CHARACTER TEXT*(*)
      INTEGER LENTRM
C
      CALL S1PUTL (TEXT, LENTRM (TEXT))
      RETURN
      END
C*********************************************************************
C*  S1PUTL -- WRITE THE FIRST L CHARACTERS OF TEXT AS ONE LINE,      *
C*            BLANKS AND ALL.  NONE (L 0) IS AN EMPTY LINE.          *
C*********************************************************************
      SUBROUTINE S1PUTL (TEXT, L)
      CHARACTER TEXT*(*)
      INTEGER L
C
      IF (L .LE. 0) THEN
         WRITE (6,9000)
      ELSE
         WRITE (6,9010) TEXT(1:L)
      END IF
 9000 FORMAT ()
 9010 FORMAT (A)
      RETURN
      END
C*********************************************************************
C*  S1DISP -- WRITE THE DISPLAY BLOCK:  LEAD EMPTY LINES,            *
C*            LINES(1..N) EACH WITHOUT ITS TRAILING BLANKS, THEN     *
C*            TRAIL EMPTY LINES, COUNTED AS ONE BLOCK.               *
C*********************************************************************
      SUBROUTINE S1DISP (LINES, N, LEAD, TRAIL)
      INTEGER N, LEAD, TRAIL, I
      CHARACTER LINES(*)*(*)
C
      CALL S1NUM ('DISPLAY', LEAD + N + TRAIL)
      DO 100 I = 1, LEAD
         CALL S1PUTL (' ', 0)
  100 CONTINUE
      DO 200 I = 1, N
         CALL S1PUT (LINES(I))
  200 CONTINUE
      DO 300 I = 1, TRAIL
         CALL S1PUTL (' ', 0)
  300 CONTINUE
      RETURN
      END
C*********************************************************************
C*  S1AT -- WRITE ONE TIMED LINE OF A FEED BLOCK, AT <T> <WHAT>:     *
C*          WHAT IS ON THE SCREEN T CHARACTER TIMES AFTER THE ANSWER *
C*          STARTS (PACK.MD).  WHAT LOSES ITS TRAILING BLANKS;  THE  *
C*          BLANK BEFORE IT IS ALWAYS WRITTEN.                       *
C*********************************************************************
      SUBROUTINE S1AT (T, WHAT)
      INTEGER T, L, LN, LENTRM
      CHARACTER WHAT*(*)
      CHARACTER NUM*12
C
      CALL ITOA (T, NUM, LN)
      L = LENTRM (WHAT)
      IF (L .EQ. 0) THEN
         WRITE (6,9000) NUM(1:LN)
      ELSE
         WRITE (6,9010) NUM(1:LN), WHAT(1:L)
      END IF
 9000 FORMAT ('AT ',A,' ')
 9010 FORMAT ('AT ',A,' ',A)
      RETURN
      END
C*********************************************************************
C*  S1CALL -- WRITE THE CALL BLOCK:  CALL <PEER> <N>, THEN           *
C*            LINES(1..N), THE PAYLOAD, EACH WITHOUT ITS TRAILING    *
C*            BLANKS.  THE TURN ENDS IN A QUESTION AND THE HOST      *
C*            RESUMES THE PROGRAM WITH THE REPLY.                    *
C*********************************************************************
      SUBROUTINE S1CALL (PEER, LINES, N)
      CHARACTER PEER*(*), LINES(*)*(*)
      INTEGER N, I, L, LN, LENTRM
      CHARACTER NUM*12
C
      CALL ITOA (N, NUM, LN)
      L = LENTRM (PEER)
      IF (L .EQ. 0) THEN
         WRITE (6,9000) NUM(1:LN)
      ELSE
         WRITE (6,9010) PEER(1:L), NUM(1:LN)
      END IF
 9000 FORMAT ('CALL  ',A)
 9010 FORMAT ('CALL ',A,' ',A)
      DO 100 I = 1, N
         CALL S1PUT (LINES(I))
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  S1PRMT -- WRITE THE PROMPT LINE, PROMPT <TEXT>, AND NOECHO AFTER *
C*            IT WHEN THE ANSWER IS NOT TO BE SHOWN AS TYPED (AN     *
C*            ACCESS CODE).                                          *
C*********************************************************************
      SUBROUTINE S1PRMT (TEXT, NOECHO)
      CHARACTER TEXT*(*)
      LOGICAL NOECHO
C
      CALL S1KEY ('PROMPT', TEXT)
      IF (NOECHO) CALL S1PUTL ('NOECHO', 6)
      RETURN
      END
C*********************************************************************
C*  S1LINE -- WRITE THE LINE'S FATE:  LINE DROP TO HANG UP WHEN THIS *
C*            HAS BEEN SAID, LINE UP TO STAY ON.                     *
C*********************************************************************
      SUBROUTINE S1LINE (DROP)
      LOGICAL DROP
C
      IF (DROP) THEN
         CALL S1PUTL ('LINE DROP', 9)
      ELSE
         CALL S1PUTL ('LINE UP', 7)
      END IF
      RETURN
      END
C*********************************************************************
C*  S1END -- WRITE THE LAST LINE OF THE RESPONSE, END.               *
C*********************************************************************
      SUBROUTINE S1END
C
      CALL S1PUTL ('END', 3)
      RETURN
      END
C*********************************************************************
C*  S1FAIL -- THE REQUEST CANNOT BE READ.  WRITE A PROTOCOL-ERROR    *
C*            FRAME CARRYING WHY, DROP THE LINE AND STOP WITH A      *
C*            NON-ZERO RETURN CODE.  NOTHING ELSE HAS BEEN WRITTEN:  *
C*            A PROGRAM ANSWERS ONLY ONCE IT HAS DECIDED.            *
C*********************************************************************
      SUBROUTINE S1FAIL (WHY)
      CHARACTER WHY*(*)
      INTEGER L, LENTRM
C
      CALL S1OK
      CALL S1PUTL ('STATE 0', 7)
      CALL S1PUTL ('DISPLAY 1', 9)
      L = LENTRM (WHY)
      IF (L .EQ. 0) THEN
         WRITE (6,9000)
      ELSE
         WRITE (6,9010) WHY(1:L)
      END IF
 9000 FORMAT ('PROTOCOL ERROR: ')
 9010 FORMAT ('PROTOCOL ERROR: ',A)
      CALL S1LINE (.TRUE.)
      CALL S1END
      STOP 1
      END
C*********************************************************************
C*  NXTTOK -- FIND THE NEXT BLANK-DELIMITED WORD OF LINE AT OR AFTER *
C*            POS.  IT IS LINE(IB:IE);  IB IS 0 WHEN THERE IS NONE.  *
C*            POS IS LEFT JUST PAST IT.                              *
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
C*  WORD -- THE N-TH BLANK-DELIMITED WORD OF LINE, IN OUT;  BLANK    *
C*          WHEN THE LINE HAS FEWER WORDS.  ONLY A BLANK SEPARATES   *
C*          WORDS.                                                   *
C*********************************************************************
      SUBROUTINE WORD (LINE, N, OUT)
      CHARACTER LINE*(*), OUT*(*)
      INTEGER N, K, POS, IB, IE
C
      OUT = ' '
      IF (N .LT. 1) RETURN
      POS = 1
      DO 100 K = 1, N
         CALL NXTTOK (LINE, POS, IB, IE)
         IF (IB .EQ. 0) RETURN
  100 CONTINUE
      OUT = LINE(IB:IE)
      RETURN
      END
C*********************************************************************
C*  REST -- EVERYTHING FROM THE N-TH WORD OF LINE TO ITS END, IN     *
C*          OUT;  BLANK WHEN THE LINE HAS FEWER WORDS.  THE BLANKS   *
C*          INSIDE IT ARE KEPT.                                      *
C*********************************************************************
      SUBROUTINE REST (LINE, N, OUT)
      CHARACTER LINE*(*), OUT*(*)
      INTEGER N, K, POS, IB, IE
C
      OUT = ' '
      POS = 1
      DO 100 K = 1, MAX (N, 1)
         CALL NXTTOK (LINE, POS, IB, IE)
         IF (IB .EQ. 0) RETURN
  100 CONTINUE
      OUT = LINE(IB:)
      RETURN
      END
C*********************************************************************
C*  LJUST -- MOVE S LEFT OVER ITS LEADING BLANKS, IN PLACE, BLANKING *
C*           WHAT IS LEFT AT THE RIGHT.                              *
C*********************************************************************
      SUBROUTINE LJUST (S)
      CHARACTER S*(*)
      INTEGER I, K, N
C
      N = LEN (S)
      DO 100 I = 1, N
         IF (S(I:I) .NE. ' ') GO TO 200
  100 CONTINUE
      RETURN
  200 IF (I .EQ. 1) RETURN
      DO 300 K = I, N
         S(K-I+1:K-I+1) = S(K:K)
  300 CONTINUE
      S(N-I+2:N) = ' '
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
C*  UPCASE -- FOLD S TO CAPITALS IN PLACE.  EACH LETTER IS LOOKED UP *
C*            BY INDEX IN THE TWO ALPHABETS, SO THE FOLD IS RIGHT IN *
C*            ANY CHARACTER CODE.  THE LOWER-CASE ALPHABET IS        *
C*            SPELLED IN LOWER CASE BECAUSE IT IS WHAT A TERMINAL    *
C*            MAY SEND.                                              *
C*********************************************************************
      SUBROUTINE UPCASE (S)
      CHARACTER S*(*)
      CHARACTER UPPER*26, LOWER*26
      PARAMETER (UPPER='ABCDEFGHIJKLMNOPQRSTUVWXYZ')
      PARAMETER (LOWER='abcdefghijklmnopqrstuvwxyz')
      INTEGER I, K
C
      DO 100 I = 1, LEN (S)
         K = INDEX (LOWER, S(I:I))
         IF (K .GT. 0) S(I:I) = UPPER(K:K)
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  LOCASE -- FOLD S TO SMALL LETTERS IN PLACE, THE WAY UPCASE FOLDS *
C*            TO CAPITALS:  A WIRE ID IS SPELLED IN LOWER CASE.      *
C*********************************************************************
      SUBROUTINE LOCASE (S)
      CHARACTER S*(*)
      CHARACTER UPPER*26, LOWER*26
      PARAMETER (UPPER='ABCDEFGHIJKLMNOPQRSTUVWXYZ')
      PARAMETER (LOWER='abcdefghijklmnopqrstuvwxyz')
      INTEGER I, K
C
      DO 100 I = 1, LEN (S)
         K = INDEX (UPPER, S(I:I))
         IF (K .GT. 0) S(I:I) = LOWER(K:K)
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  SQUEEZ -- S WITH EACH RUN OF BLANKS AND TABS MADE ONE BLANK AND  *
C*            NONE AT EITHER END, IN OUT.  WHAT DOES NOT FIT IN OUT  *
C*            IS DROPPED.                                            *
C*********************************************************************
      SUBROUTINE SQUEEZ (S, OUT)
      INCLUDE 'S1CTL.INC'
      CHARACTER S*(*), OUT*(*)
      CHARACTER C*1
      INTEGER I, N, LENTRM
      LOGICAL GAP
C
      OUT = ' '
      N = 0
      GAP = .FALSE.
      DO 100 I = 1, LENTRM (S)
         C = S(I:I)
         IF (C .EQ. TAB) C = ' '
         IF (C .EQ. ' ') THEN
            GAP = N .GT. 0
         ELSE
            IF (GAP) N = N + 1
            GAP = .FALSE.
            IF (N .GE. LEN (OUT)) RETURN
            N = N + 1
            OUT(N:N) = C
         END IF
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  UNDERL -- S WITH THE RULE THE FILM DRAWS UNDER A HEADING, IN     *
C*            OUT:  DC2 BEFORE ITS FIRST MARK AND DC4 AFTER ITS LAST *
C*            (PACK.MD).  THE INDENTATION STAYS OUTSIDE THE RULE.  A *
C*            BLANK S IS COPIED AS IT IS.                            *
C*********************************************************************
      SUBROUTINE UNDERL (S, OUT)
      INCLUDE 'S1CTL.INC'
      CHARACTER S*(*), OUT*(*)
      INTEGER A, B, L, LENTRM
C
      OUT = ' '
      B = LENTRM (S)
      IF (B .EQ. 0) THEN
         OUT = S
         RETURN
      END IF
      DO 100 A = 1, B
         IF (S(A:A) .NE. ' ') GO TO 200
  100 CONTINUE
  200 L = 0
      IF (A .GT. 1) CALL APPEND (OUT, L, S(1:A-1))
      CALL APPEND (OUT, L, ULON)
      CALL APPEND (OUT, L, S(A:B))
      CALL APPEND (OUT, L, ULOFF)
      RETURN
      END
C*********************************************************************
C*  ISDIG -- S, WITHOUT ITS TRAILING BLANKS, IS ONE OR MORE DIGITS   *
C*           AND NOTHING ELSE.                                       *
C*********************************************************************
      LOGICAL FUNCTION ISDIG (S)
      CHARACTER S*(*)
      INTEGER I, N, LENTRM
C
      N = LENTRM (S)
      ISDIG = N .GT. 0
      DO 100 I = 1, N
         IF (INDEX ('0123456789', S(I:I)) .EQ. 0) THEN
            ISDIG = .FALSE.
            RETURN
         END IF
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  ISBLNK -- C IS WHITE ON THE TUBE:  A BLANK, A LINE'S END, OR A   *
C*            FORM FEED.                                             *
C*********************************************************************
      LOGICAL FUNCTION ISBLNK (C)
      INCLUDE 'S1CTL.INC'
      CHARACTER C*1
C
      ISBLNK = C .EQ. ' ' .OR. C .EQ. NL .OR. C .EQ. FF
      RETURN
      END
C*********************************************************************
C*  ISALNM -- C IS A LETTER, EITHER CASE, OR A DIGIT.                *
C*********************************************************************
      LOGICAL FUNCTION ISALNM (C)
      CHARACTER C*1
      CHARACTER ALNUM*62
      PARAMETER (ALNUM='ABCDEFGHIJKLMNOPQRSTUVWXYZ'//
     *                 'abcdefghijklmnopqrstuvwxyz0123456789')
C
      ISALNM = INDEX (ALNUM, C) .GT. 0
      RETURN
      END
C*********************************************************************
C*  GETINT -- READ THE DECIMAL INTEGER WRITTEN IN S:  AN OPTIONAL    *
C*            SIGN AND ONE OR MORE DIGITS, BLANKS AROUND THEM        *
C*            ALLOWED.  OK IS .FALSE. AND V IS 0 WHEN S IS BLANK,    *
C*            HOLDS ANYTHING ELSE, OR NAMES A VALUE A FULLWORD       *
C*            CANNOT HOLD.  THE VALUE IS ADDED UP BELOW ZERO, WHERE  *
C*            THE FULLWORD REACHES ONE FURTHER, AND THE TEST BEFORE  *
C*            EACH DIGIT KEEPS THE SUM INSIDE IT.                    *
C*********************************************************************
      SUBROUTINE GETINT (S, V, OK)
      CHARACTER S*(*)
      INTEGER V
      LOGICAL OK
      INTEGER MINFW
      PARAMETER (MINFW=-2147483647-1)
      INTEGER I, K, N, D, ACC, LENTRM
      LOGICAL NEG
C
      V = 0
      OK = .FALSE.
      N = LENTRM (S)
      IF (N .EQ. 0) RETURN
      I = 1
  100 IF (S(I:I) .EQ. ' ') THEN
         I = I + 1
         GO TO 100
      END IF
      NEG = S(I:I) .EQ. '-'
      IF (NEG .OR. S(I:I) .EQ. '+') I = I + 1
      IF (I .GT. N) RETURN
      ACC = 0
      DO 200 K = I, N
         D = INDEX ('0123456789', S(K:K)) - 1
         IF (D .LT. 0) RETURN
         IF (ACC .LT. (MINFW + D) / 10) RETURN
         ACC = 10*ACC - D
  200 CONTINUE
      IF (.NOT. NEG) THEN
         IF (ACC .EQ. MINFW) RETURN
         ACC = -ACC
      END IF
      V = ACC
      OK = .TRUE.
      RETURN
      END
C*********************************************************************
C*  TOINT -- A NUMBER FIELD OF THE FRAME:  0 WHEN S IS BLANK, ITS    *
C*           VALUE WHEN IT IS AN INTEGER (GETINT), AND OTHERWISE THE *
C*           FRAME IS REFUSED, BAD NUMBER.                           *
C*********************************************************************
      INTEGER FUNCTION TOINT (S)
      CHARACTER S*(*)
      INTEGER V
      LOGICAL OK
C
      TOINT = 0
      IF (S .EQ. ' ') RETURN
      CALL GETINT (S, V, OK)
      IF (.NOT. OK) CALL S1FAIL ('BAD NUMBER')
      TOINT = V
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
C*  APPEND -- APPEND TEXT, ALL OF IT, TO BUF, WHOSE FIRST L          *
C*            CHARACTERS ARE USED;  L GROWS.  WHAT DOES NOT FIT IN   *
C*            BUF IS DROPPED, AS AN ASSIGNMENT DROPS IT.             *
C*********************************************************************
      SUBROUTINE APPEND (BUF, L, TEXT)
      CHARACTER BUF*(*), TEXT*(*)
      INTEGER L, M
C
      M = MIN (LEN (TEXT), LEN (BUF) - L)
      IF (M .LE. 0) RETURN
      BUF(L+1:L+M) = TEXT(1:M)
      L = L + M
      RETURN
      END
C*********************************************************************
C*  APPTRM -- APPEND TEXT WITHOUT ITS TRAILING BLANKS TO BUF         *
C*            (APPEND).                                              *
C*********************************************************************
      SUBROUTINE APPTRM (BUF, L, TEXT)
      CHARACTER BUF*(*), TEXT*(*)
      INTEGER L, N, LENTRM
C
      N = LENTRM (TEXT)
      IF (N .GT. 0) CALL APPEND (BUF, L, TEXT(1:N))
      RETURN
      END
C*********************************************************************
C*  APPINT -- APPEND N IN DECIMAL TO BUF (APPEND).                   *
C*********************************************************************
      SUBROUTINE APPINT (BUF, L, N)
      CHARACTER BUF*(*)
      INTEGER L, N, LN
      CHARACTER NUM*12
C
      CALL ITOA (N, NUM, LN)
      CALL APPEND (BUF, L, NUM(1:LN))
      RETURN
      END
C*********************************************************************
C*  PUTCOL -- WRITE S, WITHOUT ITS TRAILING BLANKS, INTO ROW FROM    *
C*            COLUMN COL, AND MOVE COL ON BY THE COLUMN'S WIDTH W,   *
C*            OR BY THE LENGTH OF S WHEN THAT IS MORE:  A COLUMN     *
C*            NEVER CUTS WHAT IT HOLDS.  A WIDTH OF 0 IS "AS LONG AS *
C*            IT IS".  WHAT RUNS PAST THE END OF ROW IS NOT WRITTEN, *
C*            AND A TABLE IS MADE BY ONE CALL A COLUMN.              *
C*********************************************************************
      SUBROUTINE PUTCOL (ROW, COL, S, W)
      CHARACTER ROW*(*), S*(*)
      INTEGER COL, W, N, M, LENTRM
C
      N = LENTRM (S)
      M = MIN (N, LEN (ROW) - COL + 1)
      IF (M .GT. 0) ROW(COL:COL+M-1) = S(1:M)
      COL = COL + MAX (N, W)
      RETURN
      END
