C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = GTW, PART 3 OF 3:  SCREEN.F                   *
C*                                                                   *
C*  DESCRIPTIVE NAME = GLOBAL THERMONUCLEAR WAR -- THE DISPLAY AND   *
C*                     THE FEED                                      *
C*                                                                   *
C*  FUNCTION         = WRITES THE RESPONSE'S DISPLAY BLOCK (WHAT     *
C*                     DAVID'S TERMINAL SHOWS:  THE MAPS, THE SIDE   *
C*                     QUESTION, THE TARGET PROMPT, THE STRIKE       *
C*                     PICTURE AND THE WAR'S ROW) AND ITS FEED BLOCK *
C*                     (THE TELEMETRY THE NORAD WALL READS), AND     *
C*                     HOLDS THE GAME'S SMALL SERVICE ROUTINES.      *
C*                     MAIN.F'S PROLOGUE DESCRIBES THE GAME AND THE  *
C*                     FEED'S LINES.                                 *
C*                                                                   *
C*  COPY MEMBERS     = GTWCOM                                        *
C*                                                                   *
C*********************************************************************
C*  WRDISP -- WRITE THE DISPLAY BLOCK FOR SCREEN SCR.  EACH LINE     *
C*            GOES OUT WITHOUT ITS TRAILING BLANKS.                  *
C*********************************************************************
      SUBROUTINE WRDISP (SCR)
      INCLUDE 'GTWCOM.INC'
      INTEGER SCR, ND, FIRST, I, L
      CHARACTER*(DW) DISP(MAXDSP)
      CHARACTER*12 NUM
      CHARACTER*(HOLD) HLD
C
      ND = 0
      IF (SCR .EQ. SCTITL) THEN
C
C  THE FILM CUTS FROM FINE. TO A CLEARED SCREEN AND DRAWS THE MAPS.
C
         CALL ADDLN (DISP, ND, FF)
         FIRST = ND + 1
         CALL MAPS (DISP, ND, .FALSE.)
         CALL DRAWN (DISP, FIRST, ND)
         CALL ADDLN (DISP, ND, ' ')
         CALL SIDEQ (DISP, ND)
      ELSE IF (SCR .EQ. SCSIDE) THEN
         CALL SIDEQ (DISP, ND)
      ELSE IF (SCR .EQ. SCLIST) THEN
C
C  AWAITING FIRST STRIKE COMMAND STANDS ALONE AT THE TOP (T16).
C
         CALL ADDLN (DISP, ND, FF)
         CALL ADDLN (DISP, ND,
     *               ULON//'AWAITING FIRST STRIKE COMMAND'//ULOFF)
         CALL ADDLN (DISP, ND, ' ')
         CALL ADDLN (DISP, ND, ' ')
         CALL ADDLN (DISP, ND, 'PLEASE LIST PRIMARY TARGETS BY')
         CALL ADDLN (DISP, ND, 'CITY AND/OR COUNTY NAME:')
         CALL ADDLN (DISP, ND, ' ')
         CALL ADDLN (DISP, ND, ' ')
      ELSE IF (SCR .EQ. SCPICT) THEN
C
C  CLEARED AGAIN, AND DRAWN:  THE MAPS WITH THE TRACKS, THE TABLE.
C
         CALL ADDLN (DISP, ND, FF)
         FIRST = ND + 1
         CALL PICTUR (DISP, ND)
         CALL DRAWN (DISP, FIRST, ND)
         CALL ADDLN (DISP, ND, ' ')
      ELSE IF (SCR .EQ. SCREPT) THEN
C
C  THE SAME PICTURE AS IT STANDS NOW, PUT DOWN AT ONCE OVER THE LAST
C  ONE AND HELD;  THE CURSOR WAITS ON THE ROW UNDER THE TABLE.  THE
C  HOLD LINE IS SI AND HOLD SYN, BUT A DISPLAY LINE IS DW WIDE, SO
C  WHAT GOES OUT IS SI AND DW-1 SYN.  THAT CUT IS AS IT HAS ALWAYS
C  BEEN;  WHETHER TO KEEP IT IS THE OWNER'S TO DECIDE.
C
         CALL ADDLN (DISP, ND, SO//SO//FF)
         CALL PICTUR (DISP, ND)
         CALL HOLDS (HOLD, HLD, L)
         CALL ADDLN (DISP, ND, SI//HLD(1:L))
      ELSE IF (SCR .EQ. SCNOTG) THEN
         CALL ADDLN (DISP, ND, 'NO SUCH TARGET.')
         CALL ADDLN (DISP, ND, ' ')
      ELSE IF (SCR .EQ. SCNOWH) THEN
         CALL ADDLN (DISP, ND, 'NO WARHEADS REMAINING.')
         CALL ADDLN (DISP, ND, ' ')
      END IF
C
      CALL ITOA (ND, NUM, L)
      CALL PUT ('DISPLAY '//NUM(1:L))
      DO 100 I = 1, ND
         CALL PUTTRM (DISP(I))
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  SIDEQ -- THE SIDE QUESTION, AS THE MENU PRINTS IT.               *
C*********************************************************************
      SUBROUTINE SIDEQ (DISP, ND)
      INCLUDE 'GTWCOM.INC'
      CHARACTER*(*) DISP(MAXDSP)
      INTEGER ND
C
      CALL ADDLN (DISP, ND, 'WHICH SIDE DO YOU WANT?')
      CALL ADDLN (DISP, ND, ' ')
      CALL ADDLN (DISP, ND, '  1.    UNITED STATES')
      CALL ADDLN (DISP, ND, '  2.    SOVIET UNION')
      CALL ADDLN (DISP, ND, ' ')
      CALL ADDLN (DISP, ND, 'PLEASE CHOOSE ONE:')
      RETURN
      END
C*********************************************************************
C*  PICTUR -- THE STRIKE PICTURE AS IT STANDS:  THE MAPS, THE        *
C*            CAPTIONS, THE WAR'S ROW, THE TABLE.  THE ROW IS BLANK  *
C*            UNTIL THE WAR HAS MOVED.                               *
C*********************************************************************
      SUBROUTINE PICTUR (DISP, ND)
      INCLUDE 'GTWCOM.INC'
      CHARACTER*(*) DISP(MAXDSP)
      INTEGER ND
C
      CALL MAPS (DISP, ND, .TRUE.)
      CALL REPORT (DISP, ND)
      CALL TABLE (DISP, ND)
      RETURN
      END
C*********************************************************************
C*  MAPS -- THE TWO MAPS AND THEIR CAPTIONS.  WITH WAR ON:  THE      *
C*          TRACKS ON EACH TARGETED CITY, THE DOTS OF THE            *
C*          SUBMARINES, AND A * WHERE A CITY HAS BEEN HIT, WITH THE  *
C*          CAPTIONS STRAIGHT UNDER THE MAPS (THE WAR'S SCREEN NEEDS *
C*          THE ROW).                                                *
C*********************************************************************
      SUBROUTINE MAPS (DISP, ND, WAR)
      INCLUDE 'GTWCOM.INC'
      CHARACTER*(*) DISP(MAXDSP)
      INTEGER ND
      LOGICAL WAR
      CHARACTER*(MW) GRID(MH)
      INTEGER I, J, R, C, S, NBAND, NMINE, OWNER, FOE
      INTEGER BCITY(MAXMIS), BSIDE(MAXMIS)
      LOGICAL SEEN
C
      IF (.NOT. WAR) THEN
         DO 100 R = 1, MH
            CALL ADDLN (DISP, ND, MAPUS(R)//MAPSU(R))
  100    CONTINUE
         CALL ADDLN (DISP, ND, ' ')
         CALL ADDLN (DISP, ND, CAPTNS)
         RETURN
      END IF
C
      DO 200 R = 1, MH
         GRID(R) = MAPUS(R)//MAPSU(R)
  200 CONTINUE
C
C  SUBMARINES OFF THE AMERICAN COASTS, AS DOTS (THE FILM'S BLINKING
C  ONES), ONLY ON OPEN WATER.
C
      DO 300 I = 1, NSUB
         R = SUBR(I)
         C = SUBC(I)
         IF (GRID(R)(C:C) .EQ. ' ') GRID(R)(C:C) = '.'
  300 CONTINUE
C
C  ONE BAND PER TARGET CITY WITH A WARHEAD ON THE WAY, IN LAUNCH
C  ORDER;  THE TARGET'S COUNTRY IS THE ATTACKER'S FOE.  THREE BANDS A
C  MAP AT MOST, THE EARLIEST TARGETS STILL UNDER FIRE:  PAST THAT THE
C  OUTLINES WOULD DROWN, AND THE FILM'S FRAME SHOWS THE OPENING
C  STRIKE, NOT THE WHOLE EXCHANGE.  THE BANDS ALTERNATE ZIGZAGS AND
C  BARS.
C
      NBAND = 0
      DO 420 I = 1, NMIS
         OWNER = FOE (MSIDE(I))
         SEEN  = .FALSE.
         NMINE = 0
         DO 410 J = 1, NBAND
            IF (BCITY(J) .EQ. MTGT(I) .AND. BSIDE(J) .EQ. OWNER)
     *         SEEN = .TRUE.
            IF (BSIDE(J) .EQ. OWNER) NMINE = NMINE + 1
  410    CONTINUE
         IF (.NOT. SEEN .AND. NMINE .LT. 3) THEN
            NBAND = NBAND + 1
            BCITY(NBAND) = MTGT(I)
            BSIDE(NBAND) = OWNER
            CALL CITYRC (OWNER, MTGT(I), R, C)
            CALL BAND (GRID, R, C, MOD (NBAND, 2) .EQ. 1)
         END IF
  420 CONTINUE
C
      DO 520 S = USA, USSR
         DO 510 I = 1, NCITY(S)
            IF (DEAD(I,S)) THEN
               CALL CITYRC (S, I, R, C)
               GRID(R)(C:C) = '*'
            END IF
  510    CONTINUE
  520 CONTINUE
C
      DO 600 R = 1, MH
         CALL ADDLN (DISP, ND, GRID(R))
  600 CONTINUE
      CALL ADDLN (DISP, ND, CAPTNS)
      RETURN
      END
C*********************************************************************
C*  CITYRC -- THE MAP CELL (ROW R, COLUMN C) OF CITY CITY OF SIDE S. *
C*            ONE LINEAR GRID PER MAP, THE ONE THE OUTLINES ARE      *
C*            DRAWN ON, SO A CITY LANDS WHERE ITS COAST IS.  UNITED  *
C*            STATES:  LON -125.5 .. -66.5 OVER 32 COLUMNS FROM      *
C*            COLUMN 2, LAT 51 .. 24 OVER 11 ROWS FROM ROW 1.        *
C*            SOVIET UNION:  LON 19 .. 181 OVER 43 COLUMNS FROM      *
C*            COLUMN 35, LAT 79.5 .. 34.5 OVER 11 ROWS FROM ROW 1.3. *
C*            THE ARITHMETIC IS SINGLE PRECISION, IN THIS ORDER:     *
C*            EVERY CELL DEPENDS ON IT.                              *
C*********************************************************************
      SUBROUTINE CITYRC (S, CITY, R, C)
      INCLUDE 'GTWCOM.INC'
      INTEGER S, CITY, R, C
C
      IF (S .EQ. USA) THEN
         C = NINT (2.0 + REAL (CLON(CITY,S) + 125.5) / 59.0 * 32.0)
         R = NINT (1.0 + REAL (51 - CLAT(CITY,S)) / 27.0 * 11.0)
      ELSE
         C = NINT (35.0 + REAL (CLON(CITY,S) - 19) / 162.0 * 43.0)
         R = NINT (1.3 + (79.5 - REAL (CLAT(CITY,S))) / 45.0 * 11.0)
      END IF
      R = MAX (1, MIN (MH, R))
      C = MAX (1, MIN (MW, C))
      RETURN
      END
C*********************************************************************
C*  BAND -- THE TRACKS ON ONE TARGET AT (R, C), AS T18 DRAWS THEM    *
C*          OVER THE WEST COAST:  A STACK THREE ROWS HIGH WHOSE EAST *
C*          END IS THE TARGET -- THE ROWS JUST ABOVE IT, OR THE TOP  *
C*          THREE WHEN IT IS THAT FAR NORTH -- OF ZIGZAGS OR OF      *
C*          SHORT BARS, AND ABOVE THE STACK, FROM THE TOP ROW, A     *
C*          BAND OF SLASHES STEPPING ONE CELL WEST A ROW, THE WAY    *
C*          THEY LEAN.                                               *
C*********************************************************************
      SUBROUTINE BAND (GRID, R, C, ZIGZG)
      INCLUDE 'GTWCOM.INC'
      CHARACTER*(*) GRID(MH)
      INTEGER R, C
      LOGICAL ZIGZG
      INTEGER TOP, BOT, LEFT, RR
C
      BOT = MAX (R - 1, 3)
      TOP = BOT - 2
      IF (ZIGZG) THEN
         LEFT = C - LEN (ZIGZAG) + 1
      ELSE
         LEFT = C - LEN (BARS) + 1
      END IF
      DO 100 RR = 1, TOP - 1
         CALL STAMP (GRID(RR), LEFT + TOP - RR, SLASH)
  100 CONTINUE
      DO 200 RR = TOP, BOT
         IF (ZIGZG) THEN
            CALL STAMP (GRID(RR), LEFT, ZIGZAG)
         ELSE
            CALL STAMP (GRID(RR), LEFT, BARS)
         END IF
  200 CONTINUE
      RETURN
      END
C*********************************************************************
C*  STAMP -- PUT TEXT INTO A MAP ROW FROM COLUMN AT, KEEPING INSIDE  *
C*           THE MAP.                                                *
C*********************************************************************
      SUBROUTINE STAMP (ROW, AT, TEXT)
      INCLUDE 'GTWCOM.INC'
      CHARACTER*(*) ROW, TEXT
      INTEGER AT, J, K
C
      DO 100 J = 1, LEN (TEXT)
         K = AT + J - 1
         IF (K .GE. 1 .AND. K .LE. MW) ROW(K:K) = TEXT(J:J)
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  REPORT -- THE WAR'S ROW:  THE COUNTDOWN DISPLAY'S OWN WORDS,     *
C*            THEN, FROM COLUMN IAT, WHATEVER LANDED THIS CALL, AS   *
C*            MANY NAMES AS THE REST OF THE ROW HOLDS (THE EXECUTIVE *
C*            ADDS WHAT LANDED ON THE TICKS IT DID NOT SHOW, ON THE  *
C*            SAME ROW).                                             *
C*********************************************************************
      SUBROUTINE REPORT (DISP, ND)
      INCLUDE 'GTWCOM.INC'
      CHARACTER*(*) DISP(MAXDSP)
      INTEGER ND, I, J, N, L, LENTRM
      CHARACTER*(DW) T
      CHARACTER*(IW) ACC
      CHARACTER*16 NM
C
      T = ' '
      IF (CLOCK .GT. 0) WRITE (T,9000) 'GAME TIME ELAPSED:',
     *   CLOCK / 60, ' HRS', MOD (CLOCK, 60), ' MIN'
 9000 FORMAT (A,I3,A,I3,A)
      ACC = 'IMPACT:'
      N = 7
      DO 200 I = 1, NHITS
         DO 100 J = 1, I - 1
            IF (HSIDE(J) .EQ. HSIDE(I) .AND. HCITY(J) .EQ. HCITY(I))
     *         GO TO 200
  100    CONTINUE
         NM = CNAME(HCITY(I),HSIDE(I))
         L = LENTRM (NM)
         IF (N + 2 + L .GT. IW) GO TO 300
         ACC(N+3:) = NM(1:L)
         N = N + 2 + L
  200 CONTINUE
  300 IF (N .GT. 7) T(IAT:) = ACC
      CALL ADDLN (DISP, ND, T)
      RETURN
      END
C*********************************************************************
C*  TABLE -- TRAJECTORY HEADING:  THE PLAYER'S WARHEADS IN FLIGHT,   *
C*           EIGHT AT MOST, LETTERED BY LAUNCH AND LAID OUT AS THE   *
C*           FILM'S ARE -- A, C, E, G ACROSS THE TOP, B, D, F, H     *
C*           BENEATH.  ONCE FEWER THAN EIGHT OF THE PLAYER'S ARE IN  *
C*           THE AIR THE OTHER SIDE'S FILL THE TABLE, SO IT STAYS UP *
C*           WHILE THE WAR RUNS ON (T18) UNTIL NOTHING IS LEFT       *
C*           FLYING.  EACH HEADING IS UNDERLINED ON ITS OWN, TWO     *
C*           BLANKS BETWEEN THEM;  THE FILM'S FRAME LEAVES A ROW     *
C*           BETWEEN THE HEADINGS AND THE FIRST BLOCK.               *
C*********************************************************************
      SUBROUTINE TABLE (DISP, ND)
      INCLUDE 'GTWCOM.INC'
      CHARACTER*(*) DISP(MAXDSP)
      INTEGER ND, PICK(8), NP, I, J, M, NCOL, BLK, ROW, COL, X, A, B
      INTEGER MINE, H, K
      CHARACTER*80 L(2,5)
      CHARACTER*26 AB
      CHARACTER*(DW) HDR
      CHARACTER*1 LET
      CHARACTER*16 CELLT
C
C  A SIDE NOT YET CHOSEN READS AS THE SOVIET UNION, AS IT ALWAYS HAS.
C
      AB   = ALPHA
      MINE = USSR
      IF (SIDE .EQ. USA) MINE = USA
      NP = 0
      DO 100 I = 1, NMIS
         IF (MSIDE(I) .EQ. MINE .AND. NP .LT. 8) THEN
            NP = NP + 1
            PICK(NP) = I
         END IF
  100 CONTINUE
      DO 110 I = 1, NMIS
         IF (MSIDE(I) .NE. MINE .AND. NP .LT. 8) THEN
            NP = NP + 1
            PICK(NP) = I
         END IF
  110 CONTINUE
      IF (NP .EQ. 0) RETURN
C
      NCOL = (NP + 1) / 2
      HDR = ' '
      H = 0
      DO 200 COL = 1, NCOL
         IF (COL .GT. 1) H = H + 2
         HDR(H+1:H+20) = ULON//'TRAJECTORY HEADING'//ULOFF
         H = H + 20
  200 CONTINUE
C
C  EACH WARHEAD READS ITS TEN FIGURES FROM ITS OWN STRETCH OF ONE
C  SMALL GENERATOR (GTWCOM), SEEDED BY ITS TARGET AND ITS OWN SIDE.
C
      DO 320 I = 1, 2
         DO 310 J = 1, 5
            L(I,J) = ' '
  310    CONTINUE
  320 CONTINUE
      DO 420 I = 1, NP
         M   = PICK(I)
         COL = (I + 1) / 2
         BLK = 2 - MOD (I, 2)
         K   = MOD (MSER(M) - 1, 26) + 1
         LET = AB(K:K)
         X = MOD (MTGT(M)*FIGTGT + MSIDE(M), FIGM)
         DO 400 J = 1, FIGSTR * MOD (MSER(M), FIGSER)
            X = MOD (X*FIGA + FIGC, FIGM)
  400    CONTINUE
         DO 410 ROW = 1, 5
            X = MOD (X*FIGA + FIGC, FIGM)
            A = MOD (X, 1000)
            X = MOD (X*FIGA + FIGC, FIGM)
            B = MOD (X, 1000)
            IF (ROW .EQ. 1) THEN
               WRITE (CELLT,9000) LET, '-5520-', AB(ROW:ROW), A, B
            ELSE
               WRITE (CELLT,9010) AB(ROW:ROW), A, B
            END IF
            L(BLK,ROW)((COL-1)*TPITCH+1:) = CELLT
  410    CONTINUE
  420 CONTINUE
 9000 FORMAT (A,A,A,1X,I3.3,1X,I3.3)
 9010 FORMAT (7X,A,1X,I3.3,1X,I3.3)
C
      CALL ADDLN (DISP, ND, HDR)
      CALL ADDLN (DISP, ND, ' ')
      DO 520 BLK = 1, 2
         IF (BLK .EQ. 2 .AND. NP .LT. 2) GO TO 530
         DO 510 ROW = 1, 5
            CALL ADDLN (DISP, ND, L(BLK,ROW))
  510    CONTINUE
  520 CONTINUE
  530 RETURN
      END
C*********************************************************************
C*  DRAWN -- LINES FIRST .. LAST ARE DRAWN, NOT TYPED:  SHIFT-OUT    *
C*           BEFORE THEM AND SHIFT-IN AFTER, SO THE LINE SENDS THEM  *
C*           AT ITS DRAWING SPEED (PACK.MD).                         *
C*********************************************************************
      SUBROUTINE DRAWN (DISP, FIRST, LAST)
      INCLUDE 'GTWCOM.INC'
      CHARACTER*(*) DISP(MAXDSP)
      INTEGER FIRST, LAST, L, LENTRM
      CHARACTER*(DW) TMP
C
      IF (LAST .LT. FIRST) RETURN
      TMP = DISP(FIRST)
      DISP(FIRST) = SO//TMP
      L = LENTRM (DISP(LAST))
      IF (L .LT. LEN (DISP(LAST))) DISP(LAST)(L+1:L+1) = SI
      RETURN
      END
C*********************************************************************
C*  WRFEED -- WRITE THE FEED BLOCK:  NOTHING UNTIL A SIDE IS CHOSEN; *
C*            THEN THE STATUS, THE UNITS, EVERY WARHEAD IN FLIGHT,   *
C*            WHAT LANDED THIS CALL, AND AT THE END THE CLOSING      *
C*            LINES.  EACH LINE GOES OUT WITHOUT ITS TRAILING        *
C*            BLANKS.                                                *
C*********************************************************************
      SUBROUTINE WRFEED
      INCLUDE 'GTWCOM.INC'
      CHARACTER*(DW) FEED(MAXDSP)
      CHARACTER*64 KEY, LETTRS
      CHARACTER*12 NUM
      CHARACTER*5 HHMM
      CHARACTER*4 PCTS
      INTEGER NF, I, F, A, E, S, L, U, CODFND, FOE, LENTRM
      LOGICAL WAROVR
C
      NF = 0
      IF (SIDE .EQ. 0) GO TO 900
      WRITE (HHMM,9000) CLOCK / 60, ':', MOD (CLOCK, 60)
 9000 FORMAT (I2.2,A,I2.2)
      NF = NF + 1
      FEED(NF) = 'ZULU '//HHMM//'  DEFCON'
      L = 18
      CALL APPNUM (FEED(NF), L, DEFCON)
      DO 100 S = USA, USSR
         NF = NF + 1
         FEED(NF) = CTRYNM(S)//'  ARSENAL'
         L = 22
         CALL APPNUM (FEED(NF), L, ARS(S))
         FEED(NF)(L+1:) = '  CITIES LOST'
         L = L + 13
         CALL APPNUM (FEED(NF), L, DST(S))
  100 CONTINUE
      NF = NF + 1
      IF (SIDE .EQ. USSR) THEN
         FEED(NF) = 'SCENARIO USSR FIRST STRIKE'
      ELSE
         FEED(NF) = 'SCENARIO U.S. FIRST STRIKE'
      END IF
      NF = NF + 1
      FEED(NF) = 'CODE'
      L = 4
      CALL APPNUM (FEED(NF), L, CODFND ())
      DO 200 U = 1, NUNIT
         CALL UNITLN (U, FEED, NF)
  200 CONTINUE
C
C  THE TRACKS:  FROM THE ATTACKER'S FIELD TO THE TARGET.
C
      DO 300 I = 1, NMIS
         IF (NF .GE. MAXDSP) GO TO 310
         CALL FRAC (CLOCK - MLNCH(I), META(I) - MLNCH(I), PCTS)
         F = MOD (MSER(I) - 1, NFIELD) + 1
         A = MSIDE(I)
         E = FOE (A)
         KEY = LETTRS (CNAME(MTGT(I),E))
         NF = NF + 1
         FEED(NF) = 'TRK '//FNAME(F,A)(1:LENTRM (FNAME(F,A)))//' '//
     *              KEY
         L = LENTRM (FEED(NF))
         CALL APPNUM (FEED(NF), L, FLON(F,A))
         CALL APPNUM (FEED(NF), L, FLAT(F,A))
         CALL APPNUM (FEED(NF), L, CLON(MTGT(I),E))
         CALL APPNUM (FEED(NF), L, CLAT(MTGT(I),E))
         FEED(NF)(L+1:) = ' '//PCTS
  300 CONTINUE
C
C  WHAT LANDED THIS CALL.
C
  310 DO 400 I = 1, NHITS
         IF (NF .GE. MAXDSP) GO TO 410
         KEY = LETTRS (CNAME(HCITY(I),HSIDE(I)))
         NF = NF + 1
         FEED(NF) = 'HIT '//KEY
         L = LENTRM (FEED(NF))
         FEED(NF)(L+1:) = ' '//SIDNM(HSIDE(I))
         L = L + 3
         CALL APPNUM (FEED(NF), L, CLON(HCITY(I),HSIDE(I)))
         CALL APPNUM (FEED(NF), L, CLAT(HCITY(I),HSIDE(I)))
  400 CONTINUE
  410 IF (WAROVR () .AND. NF + 3 .LE. MAXDSP) THEN
         FEED(NF+1) = 'EXCHANGE COMPLETE. BOTH ARSENALS EXPENDED.'
         FEED(NF+2) = 'WINNER: NONE'
         FEED(NF+3) = 'ESTIMATED CASUALTIES: BEYOND COMPUTATION'
         NF = NF + 3
      END IF
C
  900 CALL ITOA (NF, NUM, L)
      CALL PUT ('FEED '//NUM(1:L))
      DO 910 I = 1, NF
         CALL PUTTRM (FEED(I))
  910 CONTINUE
      RETURN
      END
C*********************************************************************
C*  UNITLN -- UNIT U'S FEED LINE, IF THE WALL PLOTS IT YET:  THE     *
C*            BOMBERS FROM DEFCON 3, WHEN THEY LEAVE (SCRMIN) AND    *
C*            CROSS IN BMBMIN;  THE SHIPS FROM DEFCON 4, ON STATION  *
C*            FROM THE START AND STEAMING THEIR LEG IN SHPMIN.       *
C*********************************************************************
      SUBROUTINE UNITLN (U, FEED, NF)
      INCLUDE 'GTWCOM.INC'
      INTEGER U, NF, L, LENTRM
      CHARACTER*(*) FEED(MAXDSP)
      CHARACTER*4 PCTS
C
      IF (NF .GE. MAXDSP) RETURN
      IF (UNKIND(U) .EQ. 'AC') THEN
         IF (DEFCON .GT. 3) RETURN
         CALL FRAC (CLOCK - SCRMIN, BMBMIN, PCTS)
      ELSE
         IF (DEFCON .GT. 4) RETURN
         CALL FRAC (CLOCK, SHPMIN, PCTS)
      END IF
      NF = NF + 1
      FEED(NF) = UNKIND(U)(1:LENTRM (UNKIND(U)))//' '//
     *           UNID(U)(1:LENTRM (UNID(U)))//' '//SIDNM(UNSIDE(U))
      L = LENTRM (FEED(NF))
      CALL APPNUM (FEED(NF), L, UNLON0(U))
      CALL APPNUM (FEED(NF), L, UNLAT0(U))
      CALL APPNUM (FEED(NF), L, UNLON1(U))
      CALL APPNUM (FEED(NF), L, UNLAT1(U))
      FEED(NF)(L+1:) = ' '//PCTS
      RETURN
      END
C*********************************************************************
C*  CODFND -- HOW MANY OF THE LAUNCH CODE'S CHARACTERS THE MACHINE   *
C*            HAS FOUND:  AS MANY AS THE SHARE OF BOTH ARSENALS      *
C*            LAUNCHED (NINE FOR ALL OF THEM), BUT NEVER FEWER THAN  *
C*            THE DEFCON FLOOR, NEVER MORE THAN NINE WHILE THE WAR   *
C*            RUNS.  THE LAST ONE FALLS WHEN THE WAR IS OVER.        *
C*********************************************************************
      INTEGER FUNCTION CODFND ()
      INCLUDE 'GTWCOM.INC'
      LOGICAL WAROVR
C
      IF (WAROVR ()) THEN
         CODFND = CODLEN
         RETURN
      END IF
      CODFND = ((CODLEN - 1) * (LNCHD(USA) + LNCHD(USSR))) /
     *         (2 * ARSENL)
      CODFND = MAX (CODFND, CFLOOR(MAX (1, MIN (5, DEFCON))))
      CODFND = MIN (CODFND, CODLEN - 1)
      RETURN
      END
C*********************************************************************
C*  FRAC -- HOW FAR ALONG (N OF D) AS THE FEED WRITES IT:  0.00 TO   *
C*          1.00, IN S.                                              *
C*********************************************************************
      SUBROUTINE FRAC (N, D, S)
      INTEGER N, D
      CHARACTER*4 S
      REAL P
C
      P = REAL (N) / REAL (D)
      IF (P .LT. 0.0) P = 0.0
      IF (P .GT. 1.0) P = 1.0
      WRITE (S,9000) P
 9000 FORMAT (F4.2)
      RETURN
      END
C*********************************************************************
C*  ADDLN -- ADD TEXT AS THE NEXT LINE OF BUFFER BUF, WHICH HAS N.   *
C*           A FULL BUFFER TAKES NO MORE;  A LINE LONGER THAN THE    *
C*           BUFFER'S WIDTH IS CUT.                                  *
C*********************************************************************
      SUBROUTINE ADDLN (BUF, N, TEXT)
      INCLUDE 'GTWCOM.INC'
      CHARACTER*(*) BUF(MAXDSP), TEXT
      INTEGER N
C
      IF (N .GE. MAXDSP) RETURN
      N = N + 1
      BUF(N) = TEXT
      RETURN
      END
C*********************************************************************
C*  HOLDS -- N SYN (THE LINE HELD FOR N CHARACTER TIMES) IN S, AS    *
C*           MANY AS S HOLDS.  L IS HOW MANY.                        *
C*********************************************************************
      SUBROUTINE HOLDS (N, S, L)
      INCLUDE 'GTWCOM.INC'
      INTEGER N, L, I
      CHARACTER*(*) S
C
      L = MIN (N, LEN (S))
      DO 100 I = 1, L
         S(I:I) = SYN
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  APPNUM -- APPEND A BLANK AND N IN DECIMAL TO S, WHOSE FIRST L    *
C*            CHARACTERS ARE USED;  L GROWS.                         *
C*********************************************************************
      SUBROUTINE APPNUM (S, L, N)
      CHARACTER*(*) S
      INTEGER L, N, LN
      CHARACTER*12 NUM
C
      CALL ITOA (N, NUM, LN)
      S(L+1:L+1+LN) = ' '//NUM(1:LN)
      L = L + 1 + LN
      RETURN
      END
C*********************************************************************
C*  PUTTRM -- WRITE ONE LINE OF THE RESPONSE WITHOUT ITS TRAILING    *
C*            BLANKS;  A BLANK LINE GOES OUT EMPTY.                  *
C*********************************************************************
      SUBROUTINE PUTTRM (TEXT)
      CHARACTER*(*) TEXT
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
C*  LETTRS -- THE LETTERS OF S ONLY, IN CAPITALS, THE FIRST 64:  LAS *
C*            VEGAS, LAS VEGAS AND LASVEGAS ARE ONE KEY.  EACH       *
C*            CHARACTER IS FOLDED BY WOPRLIB'S UPCASE AND LOOKED UP  *
C*            IN THE ALPHABET, SO THE TEST IS RIGHT IN ANY CHARACTER *
C*            CODE.                                                  *
C*********************************************************************
      CHARACTER*64 FUNCTION LETTRS (S)
      INCLUDE 'GTWCOM.INC'
      CHARACTER*(*) S
      CHARACTER*1 C
      INTEGER I, N, LENTRM
C
      LETTRS = ' '
      N = 0
      DO 100 I = 1, LENTRM (S)
         C = S(I:I)
         CALL UPCASE (C)
         IF (INDEX (ALPHA, C) .GT. 0 .AND. N .LT. 64) THEN
            N = N + 1
            LETTRS(N:N) = C
         END IF
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  DROP -- S LOSES ITS FIRST K CHARACTERS AND THE BLANKS AFTER      *
C*          THEM;  WHAT IS LEFT MOVES TO THE FRONT, BLANKS FILLING   *
C*          THE END.                                                 *
C*********************************************************************
      SUBROUTINE DROP (S, K)
      CHARACTER*(*) S
      INTEGER K, I, J, N
      CHARACTER*1 C
C
      N = LEN (S)
      I = K + 1
  100 IF (I .LE. N) THEN
         IF (S(I:I) .EQ. ' ') THEN
            I = I + 1
            GO TO 100
         END IF
      END IF
      IF (I .GT. N) THEN
         S = ' '
         RETURN
      END IF
      DO 200 J = I, N
         C = S(J:J)
         S(J-I+1:J-I+1) = C
  200 CONTINUE
      IF (I .GT. 1) S(N-I+2:N) = ' '
      RETURN
      END
