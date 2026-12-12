C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = READOUT (MEMBER OF NORAD)                     *
C*                                                                   *
C*  DESCRIPTIVE NAME = NORAD OPERATIONS -- THE INSTRUMENTS           *
C*                                                                   *
C*  FUNCTION         = WHAT THE CONSOLE PRINTS FROM WHAT IT KNOWS:   *
C*                     THE SITUATION REPORT FROM THE FACTS, AND,     *
C*                     WHEN THE HOST ANSWERS ONE OF ITS CALLS, THE   *
C*                     RADAR PICTURE AS A TELEPRINTER TABLE, THE     *
C*                     JOURNAL AS THREE COLUMNS, OR THE NEW DEFCON;  *
C*                     OR, WHEN THE CALL DID NOT COME BACK OK, THE   *
C*                     LINES A PLAYER WOULD GET FROM THE EXECUTIVE.  *
C*                                                                   *
C*  ROUTINES         = THE REPORT     SITREP                         *
C*                     THE ANSWERS    RESUME RSMRAD TRKROW COORD     *
C*                                    RSMJRN RSMDEF HOSTFL           *
C*                     SERVICE        HUNDTH                         *
C*                                                                   *
C*********************************************************************
C
C*********************************************************************
C*  SITREP -- THE SITUATION REPORT:  WHO IS AT THE CONSOLE AND AT    *
C*            WHAT LEVEL, DEFCON, THE SIMULATION IF THERE IS ONE AND *
C*            ITS TURN, THE CONFERENCE, AND THE LINK.                *
C*********************************************************************
      SUBROUTINE SITREP
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORLM.INC'
      INCLUDE 'NORRQ.INC'
      INCLUDE 'NORVO.INC'
      CHARACTER LINE*(LL), W*(LL)
      INTEGER L
C
      LINE = SITHD
      L = LEN (SITHD)
      CALL APPTRM (LINE, L, FCCALL)
      CALL APPEND (LINE, L, LVLHD)
      CALL APPINT (LINE, L, FCCLR)
      CALL EMIT (LINE)
C
      LINE = DEFCN
      L = LEN (DEFCN)
      CALL APPINT (LINE, L, FCDEFC)
      CALL EMIT (LINE)
C
      IF (FCHROW) THEN
         W = FCRWID
         CALL UPCASE (W)
         LINE = SIMULN
         L = LEN (SIMULN)
         CALL APPTRM (LINE, L, W)
         CALL APPEND (LINE, L, SIMTRN)
         CALL APPINT (LINE, L, FCRWTN)
         CALL EMIT (LINE)
      ELSE
         CALL EMIT (SIMIDL)
      END IF
C
      IF (FCROOM .EQ. '-') THEN
         CALL EMIT (CONFNO)
      ELSE
         LINE = CONFHD
         L = LEN (CONFHD)
         CALL APPTRM (LINE, L, FCROOM)
         CALL EMIT (LINE)
      END IF
C
      W = FCLINK
      CALL UPCASE (W)
      LINE = LINKHD
      L = LEN (LINKHD)
      CALL APPTRM (LINE, L, W)
      CALL EMIT (LINE)
      RETURN
      END
C*********************************************************************
C*  RESUME -- THE REPLY HAS COME:  TAKE THE TURN UP AT ITS PHASE.  A *
C*            REPLY NOTHING WAS WAITING FOR IS A PROTOCOL ERROR.     *
C*            CHANGES STPHAS.                                        *
C*********************************************************************
      SUBROUTINE RESUME
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORCA.INC'
      CHARACTER PHASE*(LL)
C
      PHASE = STPHAS
      STPHAS = '-'
      IF (PHASE .EQ. 'RADAR') THEN
         CALL RSMRAD
      ELSE IF (PHASE .EQ. 'JOURNAL') THEN
         CALL RSMJRN
      ELSE IF (PHASE .EQ. 'DEFCON') THEN
         CALL RSMDEF
      ELSE IF (PHASE .EQ. 'LIVESYS') THEN
         CALL RSMLIV
      ELSE
         CALL S1FAIL ('REPLY WITH NO CONTINUATION')
      END IF
      RETURN
      END
C*********************************************************************
C*  RSMRAD -- THE ANSWER TO TRACKS, THE RADAR PICTURE, HAS COME:     *
C*            PRINT IT.                                              *
C*********************************************************************
      SUBROUTINE RSMRAD
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORLM.INC'
      INCLUDE 'NORRQ.INC'
      INCLUDE 'NORVO.INC'
      CHARACTER LINE*(LL), KEY*(LL), VAL*(LL), TGT*(LL), W*(LL)
      CHARACTER KINDS(3)*4
      INTEGER I, K, L, LT, NROWS, NMSL, NTG, NEV, SEEN, LENTRM
      LOGICAL HOSTFL
      DATA KINDS /'AC', 'SHIP', 'MSL'/
C
C  THE RADAR PICTURE, AS THE HOST SENDS IT:
C
C    NONE                       THE WAR ENDED BETWEEN THE FACTS AND
C                               THE ANSWER
C    CLOCK <HH:MM|--:-->        THE WAR'S OWN CLOCK
C    DEFCON <1-5>               THE WAR'S OWN DEFCON, NOT THE
C                               SESSION'S
C    AC <ID> <SIDE> <FX> <FY> <TX> <TY> <PROGRESS>
C    SHIP <ID> <SIDE> <FX> <FY> <TX> <TY> <PROGRESS>
C    MSL <FX> <FY> <TX> <TY> <PROGRESS>     NUMBERED HERE, IN ORDER
C    TARGET <NAME> <STATUS>
C    EVENT <TEXT>               THE LAST LASTEV ARE SHOWN
C
C  PRINTED AS A FIXED-WIDTH TELEPRINTER TABLE:  AIRCRAFT, THEN SHIPS,
C  THEN MISSILES;  A QUIET BOARD SAYS SO;  THE TARGETS ON ONE LINE;  AND
C  THE TAIL OF THE EVENT LIST.
C
      IF (HOSTFL ()) RETURN
      IF (RPN .GE. 1) THEN
         IF (RPLINE(1) .EQ. 'NONE') THEN
            CALL EMIT (NOTRK)
            RETURN
         END IF
      END IF
C
      LINE = TRKHD
      L = LEN (TRKHD)
      CALL S1FLD ('CLOCK', RPLINE, RPN, VAL)
      CALL APPTRM (LINE, L, VAL)
      CALL APPEND (LINE, L, TRKDC)
      CALL S1FLD ('DEFCON', RPLINE, RPN, VAL)
      CALL APPTRM (LINE, L, VAL)
      CALL EMIT (LINE)
      CALL EMIT (TRKCOL)
C
C  THE TRACKS, A KIND AT A TIME.  A CARD'S KEY IS WHAT ITS ROW SHOWS
C  UNDER TYP.
C
      NROWS = 0
      NMSL = 0
      DO 200 K = 1, 3
         DO 100 I = 1, RPN
            CALL WORD (RPLINE(I), 1, KEY)
            IF (KEY .EQ. KINDS(K)) THEN
               CALL TRKROW (RPLINE(I), KINDS(K), NMSL)
               NROWS = NROWS + 1
            END IF
  100    CONTINUE
  200 CONTINUE
      IF (NROWS .EQ. 0) CALL EMIT (NOAIR)
C
C  THE TARGETS, NAME AND STATUS, ON ONE LINE:  ONE BLANK AFTER THE
C  HEADING, TWO BETWEEN TARGETS.  THE LINE LOSES ITS TRAILING BLANKS
C  BEFORE EACH TARGET IS ADDED, SO A TARGET CARD WITH NOTHING ON IT
C  LEAVES NOTHING BEHIND.  AFTER MAXTG THE REST ARE LEFT OUT.
C
      NTG = 0
      LINE = TGTHD
      L = LEN (TGTHD)
      DO 300 I = 1, RPN
         CALL WORD (RPLINE(I), 1, KEY)
         IF (KEY .NE. 'TARGET') GO TO 300
         IF (NTG .GE. MAXTG) GO TO 310
         TGT = ' '
         LT = 0
         CALL WORD (RPLINE(I), 2, W)
         CALL APPTRM (TGT, LT, W)
         CALL APPEND (TGT, LT, ' ')
         CALL WORD (RPLINE(I), 3, W)
         CALL UPCASE (W)
         CALL APPTRM (TGT, LT, W)
         L = LENTRM (LINE)
         IF (NTG .EQ. 0) THEN
            CALL APPEND (LINE, L, ' ')
         ELSE
            CALL APPEND (LINE, L, '  ')
         END IF
         CALL APPTRM (LINE, L, TGT)
         NTG = NTG + 1
  300 CONTINUE
  310 IF (NTG .GT. 0) CALL EMIT (LINE)
C
C  THE LAST LASTEV EVENT CARDS, IN ORDER, WITHOUT THEIR KEY.
C
      NEV = 0
      DO 400 I = 1, RPN
         CALL WORD (RPLINE(I), 1, KEY)
         IF (KEY .EQ. 'EVENT') NEV = NEV + 1
  400 CONTINUE
      SEEN = 0
      DO 500 I = 1, RPN
         CALL WORD (RPLINE(I), 1, KEY)
         IF (KEY .NE. 'EVENT') GO TO 500
         SEEN = SEEN + 1
         IF (SEEN .LE. NEV - LASTEV) GO TO 500
         CALL REST (RPLINE(I), 2, LINE)
         CALL EMIT (LINE)
  500 CONTINUE
      RETURN
      END
C*********************************************************************
C*  TRKROW -- ONE ROW OF THE TRACKS TABLE, FROM ONE CARD OF THE KIND *
C*            TYP (AC, SHIP OR MSL).  COLUMNS ARE PADDED TO A WIDTH, *
C*            NEVER CUT:  ID, TYP, SIDE, FROM AND TO, THEN THE       *
C*            PROGRESS (NORLM).  NMSL COUNTS THE MISSILES.           *
C*********************************************************************
      SUBROUTINE TRKROW (CARD, TYP, NMSL)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORLM.INC'
      INCLUDE 'NORVO.INC'
      CHARACTER CARD*(*), TYP*(*)
      INTEGER NMSL
      CHARACTER ID*(LL), SIDE*(LL), FROM*(LL), TO*(LL), PROG*(LL)
      CHARACTER ROW*(LL), W*(LL), NN*2
      INTEGER F, COL
C
C  A MISSILE'S CARD HAS NO ID AND NO SIDE:  IT IS NUMBERED HERE, IN
C  ORDER, AND ITS POSITIONS START ONE WORD EARLIER.
C
      IF (TYP .EQ. 'MSL') THEN
         NMSL = NMSL + 1
         WRITE (NN,9000) NMSL
         ID = MSLPFX // NN
         SIDE = ' '
         F = 2
      ELSE
         CALL WORD (CARD, 2, ID)
         CALL WORD (CARD, 3, SIDE)
         F = 4
      END IF
      CALL COORD (CARD, F, FROM)
      CALL COORD (CARD, F + 2, TO)
      CALL WORD (CARD, F + 4, W)
      CALL HUNDTH (W, PROG)
C
      ROW = ' '
      COL = 1
      CALL PUTCOL (ROW, COL, ID, CWID)
      CALL PUTCOL (ROW, COL, TYP, CWTYP)
      CALL PUTCOL (ROW, COL, SIDE, CWSIDE)
      CALL PUTCOL (ROW, COL, FROM, CWFROM)
      CALL PUTCOL (ROW, COL, TO, CWTO)
      CALL PUTCOL (ROW, COL, PROG, 0)
      CALL EMIT (ROW)
      RETURN
 9000 FORMAT (I2.2)
      END
C*********************************************************************
C*  COORD -- A POSITION OFF A CARD, IN OUT:  ITS N-TH AND N+1-TH     *
C*           WORDS, X AND Y, WITH ONE BLANK BETWEEN.                 *
C*********************************************************************
      SUBROUTINE COORD (CARD, N, OUT)
      INCLUDE 'S1EIB.INC'
      CHARACTER CARD*(*), OUT*(*)
      INTEGER N, L
      CHARACTER W*(LL)
C
      OUT = ' '
      L = 0
      CALL WORD (CARD, N, W)
      CALL APPTRM (OUT, L, W)
      CALL APPEND (OUT, L, ' ')
      CALL WORD (CARD, N + 1, W)
      CALL APPTRM (OUT, L, W)
      RETURN
      END
C*********************************************************************
C*  RSMJRN -- THE ANSWER TO EVENTS, THE JOURNAL, HAS COME:  PRINT    *
C*            IT.                                                    *
C*********************************************************************
      SUBROUTINE RSMJRN
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORLM.INC'
      INCLUDE 'NORRQ.INC'
      INCLUDE 'NORVO.INC'
      CHARACTER KEY*(LL), W*(LL), SUMM*(LL), ROW*(LL)
      INTEGER I, N, COL
      LOGICAL HOSTFL
C
C  THE EVENT LOG, AS THE HOST SENDS IT:  EVENT <KIND> <ACTOR> <SUMMARY>,
C  OLDEST FIRST.  PRINTED AS THREE COLUMNS -- KIND AND ACTOR PADDED TO
C  EIGHT, THE SUMMARY CUT AT FORTY-FOUR -- ALL IN CAPITALS.  A CARD THAT
C  IS NOT AN EVENT IS READ PAST.
C
      IF (HOSTFL ()) RETURN
      N = 0
      DO 100 I = 1, RPN
         CALL WORD (RPLINE(I), 1, KEY)
         IF (KEY .NE. 'EVENT') GO TO 100
         N = N + 1
         ROW = ' '
         COL = 1
         CALL WORD (RPLINE(I), 2, W)
         CALL UPCASE (W)
         CALL PUTCOL (ROW, COL, W, CWKIND)
         CALL WORD (RPLINE(I), 3, W)
         CALL UPCASE (W)
         CALL PUTCOL (ROW, COL, W, CWACTR)
         CALL REST (RPLINE(I), 4, SUMM)
         CALL UPCASE (SUMM)
         CALL PUTCOL (ROW, COL, SUMM(1:CWSUMM), 0)
         CALL EMIT (ROW)
  100 CONTINUE
      IF (N .EQ. 0) CALL EMIT (NOEVT)
      RETURN
      END
C*********************************************************************
C*  RSMDEF -- THE STORE HAS TAKEN THE NEW DEFCON, STPA1:  SAY SO.    *
C*********************************************************************
      SUBROUTINE RSMDEF
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORCA.INC'
      INCLUDE 'NORVO.INC'
      CHARACTER LINE*(LL)
      INTEGER L
      LOGICAL HOSTFL
C
      IF (HOSTFL ()) RETURN
      LINE = DEFCN
      L = LEN (DEFCN)
      CALL APPTRM (LINE, L, STPA1)
      CALL APPEND (LINE, L, DCSET)
      CALL EMIT (LINE)
      RETURN
      END
C*********************************************************************
C*  RSMLIV -- THE HOST'S ANSWER TO RECONNECT:  RESTORED, THE LINK IS *
C*            BACK FOR THIS ROOM;  NOTCUT, THERE WAS NOTHING TO PUT  *
C*            BACK;  NOROOM, THIS CONSOLE IS IN NO WAR ROOM, AND THE *
C*            ONE PUBLIC WALL IS NOBODY'S TO RECONNECT.              *
C*********************************************************************
      SUBROUTINE RSMLIV
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORLM.INC'
      INCLUDE 'NORRQ.INC'
      INCLUDE 'NORVO.INC'
      LOGICAL HOSTFL
C
      IF (HOSTFL ()) RETURN
      IF (RPN .LT. 1) THEN
         CALL EMIT (NOROOM)
      ELSE IF (RPLINE(1) .EQ. 'RESTORED') THEN
         CALL EMIT (RECOND)
      ELSE IF (RPLINE(1) .EQ. 'NOTCUT') THEN
         CALL EMIT (ALRCON)
      ELSE
         CALL EMIT (NOROOM)
      END IF
      RETURN
      END
C*********************************************************************
C*  HOSTFL -- .TRUE. WHEN THE CALL DID NOT COME BACK OK, AND THE     *
C*            FAILURE HAS BEEN SAID THE WAY A PLAYER HEARS IT FROM   *
C*            THE EXECUTIVE.  A SUBSYSTEM BEING DOWN WAS AN ORDINARY *
C*            TUESDAY IN 1983, AND THE HONEST BEHAVIOUR IS A         *
C*            MESSAGE, NOT A HANG.                                   *
C*********************************************************************
      LOGICAL FUNCTION HOSTFL ()
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORLM.INC'
      INCLUDE 'NORRQ.INC'
      INCLUDE 'NORVO.INC'
      CHARACTER KIND*(LL), WHY*(LL), LINE*(LL)
      INTEGER L
C
      HOSTFL = .FALSE.
      IF (RPSTAT .EQ. 'OK') RETURN
      HOSTFL = .TRUE.
      IF (RPSTAT .EQ. 'TIMEOUT') THEN
         CALL EMIT (TIMOUT)
         RETURN
      END IF
C
C  THE FAILURE'S KIND IS THE REPLY'S FIRST LINE AND ITS REASON THE
C  SECOND, EITHER OF THEM BLANK WHEN THE REPLY IS SHORTER.
C
      KIND = ' '
      WHY = ' '
      IF (RPN .GE. 1) KIND = RPLINE(1)
      IF (RPN .GE. 2) WHY = RPLINE(2)
      IF (KIND .EQ. 'BUSY') THEN
         CALL EMIT (BUSY)
      ELSE IF (KIND .EQ. 'REFUSED') THEN
         CALL UNDERL (IMPROP, LINE)
         CALL EMIT (LINE)
         IF (WHY .NE. ' ') THEN
            CALL EMIT (' ')
            CALL EMIT (WHY)
         END IF
      ELSE IF (KIND .EQ. 'INTERP') THEN
         CALL UPCASE (WHY)
         LINE = UNKINT
         L = LEN (UNKINT)
         CALL APPTRM (LINE, L, WHY)
         CALL EMIT (LINE)
      ELSE
         LINE = ERRPFX
         L = LEN (ERRPFX)
         IF (WHY .NE. ' ') THEN
            CALL APPTRM (LINE, L, WHY)
         ELSE
            CALL APPTRM (LINE, L, KIND)
         END IF
         CALL EMIT (LINE)
      END IF
      RETURN
      END
C*********************************************************************
C*  HUNDTH -- A NUMBER AS THE HOST WROTE IT, S, SHOWN TO TWO DECIMAL *
C*            PLACES AND LEFT-JUSTIFIED, IN OUT.  WHAT DOES NOT READ *
C*            AS A NUMBER IS SHOWN AS 0.00.                          *
C*********************************************************************
      SUBROUTINE HUNDTH (S, OUT)
      INCLUDE 'S1EIB.INC'
      CHARACTER S*(*), OUT*(*)
      CHARACTER F*(LL), C*1, D*1, FMT*16, NUM*12, BUF*12
      DOUBLE PRECISION V
      INTEGER I, L, IOS
C
C  THE FIELD IS READ WHOLE, IN CAPITALS, WITH AN F EDIT DESCRIPTOR AS
C  WIDE AS IT IS:  A SIGN, A MISSING DECIMAL POINT, AN EXPONENT, INF AND
C  NAN ARE TAKEN AS FORTRAN TAKES THEM.  IT MUST START, AFTER ITS SIGN,
C  AS A NUMBER DOES -- A DIGIT, A POINT AND A DIGIT, OR THE I OF INF OR
C  THE N OF NAN -- BECAUSE THE F EDIT DESCRIPTOR READS A SIGN WITH NO
C  DIGIT AFTER IT (-.  -E5) AS A ZERO WITH THAT SIGN.
C
      F = S
      CALL UPCASE (F)
      I = 1
      IF (F(1:1) .EQ. '+' .OR. F(1:1) .EQ. '-') I = 2
      C = F(I:I)
      D = F(I+1:I+1)
      V = 0.0D0
      IF (INDEX ('0123456789IN', C) .GT. 0 .OR.
     *    (C .EQ. '.' .AND. INDEX ('0123456789', D) .GT. 0)) THEN
         CALL ITOA (LEN (F), NUM, L)
         FMT = '(F' // NUM(1:L) // '.0)'
         READ (F,FMT,IOSTAT=IOS) V
         IF (IOS .NE. 0) V = 0.0D0
      END IF
      WRITE (BUF,9000) V
      OUT = BUF
      CALL LJUST (OUT)
      RETURN
 9000 FORMAT (F12.2)
      END
