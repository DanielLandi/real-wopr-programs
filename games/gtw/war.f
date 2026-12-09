C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = GTW, PART 2 OF 3:  WAR.F                      *
C*                                                                   *
C*  DESCRIPTIVE NAME = GLOBAL THERMONUCLEAR WAR -- THE TYPED LINES   *
C*                     AND THE WAR                                   *
C*                                                                   *
C*  FUNCTION         = WHAT A TYPED LINE MEANS (A SIDE, TARGETS, OR  *
C*                     LET THE WAR RUN), AND THE WAR ITSELF:  THE    *
C*                     SALVOS, THE TICK, THE DOCTRINE BOTH SIDES     *
C*                     FOLLOW, AND THE LANDINGS.  MAIN.F'S PROLOGUE  *
C*                     DESCRIBES THE GAME.                           *
C*                                                                   *
C*  COPY MEMBERS     = GTWCOM                                        *
C*                                                                   *
C*********************************************************************
C*  TYPED -- ONE TYPED LINE, INPUT (LEFT-JUSTIFIED).  BEFORE A SIDE  *
C*           IS CHOSEN IT IS THE CHOICE;  AFTER, A LINE OF TARGETS   *
C*           COMMITS THEIR SALVOS, AND ANY OTHER LINE, ONCE THE WAR  *
C*           IS ON, LETS IT RUN LINTCK TICKS.  SCR IS THE SCREEN TO  *
C*           SHOW.                                                   *
C*********************************************************************
      SUBROUTINE TYPED (INPUT, SCR)
      INCLUDE 'GTWCOM.INC'
      CHARACTER INPUT*(*)
      INTEGER SCR, TG(MAXTG), NT, HOW, I, CHSIDE
      LOGICAL WARON, WAROVR
C
      IF (SIDE .EQ. 0) THEN
         SIDE = CHSIDE (INPUT)
         IF (SIDE .EQ. 0) THEN
            SCR = SCSIDE
         ELSE
            SCR = SCLIST
         END IF
         RETURN
      END IF
C
      CALL PRSTGT (INPUT, TG, MAXTG, NT, HOW)
      IF (HOW .EQ. 0) THEN
C
C  EVERY NAME ON THE LINE IS AN ENEMY CITY:  COMMIT THE SALVOS.
C
         IF (ARS(SIDE) .EQ. 0) THEN
            SCR = SCNOWH
            RETURN
         END IF
         DO 100 I = 1, NT
            CALL SALVO (TG(I))
  100    CONTINUE
         SCR = SCNONE
         RETURN
      END IF
C
C  A CITY OF ONE'S OWN, OR A NAME NOBODY KNOWS BEFORE ANYTHING IS
C  AWAY.
C
      IF (HOW .EQ. 2 .OR. .NOT. WARON ()) THEN
         SCR = SCNOTG
         RETURN
      END IF
C
C  ANYTHING ELSE, WITH THE WAR ON:  LET IT RUN.
C
      DO 200 I = 1, LINTCK
         IF (WAROVR ()) GO TO 300
         CALL TICK
  200 CONTINUE
  300 SCR = SCREPT
      RETURN
      END
C*********************************************************************
C*  CHSIDE -- THE SIDE A LINE CHOOSES, OR 0.  THE MENU'S NUMBER,     *
C*            ALONE OR WITH ONE MARK AFTER IT AS THE MENU PRINTS IT  *
C*            (1.) -- A SECOND DIGIT OR A LETTER IS NOT A CHOICE --  *
C*            OR THE SIDE'S NAME, IN ANY CASE AND SPACING.           *
C*********************************************************************
      INTEGER FUNCTION CHSIDE (INPUT)
      INCLUDE 'GTWCOM.INC'
      CHARACTER INPUT*(*)
      CHARACTER K*64, LETTRS*64
      CHARACTER C*1
C
      CHSIDE = 0
      C = INPUT(2:2)
      CALL UPCASE (C)
      IF (INPUT(3:) .EQ. ' ' .AND. INDEX ('0123456789', C) .EQ. 0
     *    .AND. INDEX (ALPHA, C) .EQ. 0) THEN
         IF (INPUT(1:1) .EQ. '1') CHSIDE = USA
         IF (INPUT(1:1) .EQ. '2') CHSIDE = USSR
      END IF
      IF (CHSIDE .NE. 0) RETURN
      K = LETTRS (INPUT)
      IF (K .EQ. 'UNITEDSTATES' .OR. K .EQ. 'USA' .OR. K .EQ. 'US'
     *    .OR. K .EQ. 'AMERICA' .OR. K .EQ. 'UNITEDSTATESOFAMERICA')
     *   CHSIDE = USA
      IF (K .EQ. 'SOVIETUNION' .OR. K .EQ. 'USSR' .OR. K .EQ. 'RUSSIA'
     *    .OR. K .EQ. 'SU' .OR. K .EQ. 'CCCP')
     *   CHSIDE = USSR
      RETURN
      END
C*********************************************************************
C*  PRSTGT -- ONE LINE OF TARGETS.  THE FILM'S WAY IS ONE CITY A     *
C*            LINE;  A LINE MAY ALSO CARRY SEVERAL, SPLIT BY COMMAS  *
C*            OR SEMICOLONS, OR JUST BY SPACES (LASVEGAS SEATTLE,    *
C*            LAS VEGAS SEATTLE).  A CITY'S OWN STATE AFTER IT IS    *
C*            PART OF ITS NAME, NOT ANOTHER TARGET (SEATTLE          *
C*            WASHINGTON;  LAS VEGAS, NEVADA).  A LEADING LAUNCH     *
C*            GOES, AND SO DOES A LABEL BEFORE A COLON (TARGET:      *
C*            SEATTLE);  A COLON WITH NO NAME AFTER IT IS ONLY       *
C*            PUNCTUATION (SEATTLE:).  TG(1..NT) ARE THE CITIES (AT  *
C*            MOST MAXT;  PAST THAT THE LAST IS REPLACED).  HOW IS 0 *
C*            WHEN EVERY NAME IS AN ENEMY CITY, 1 WHEN ONE IS        *
C*            UNKNOWN, 2 WHEN ONE IS THE PLAYER'S OWN.               *
C*********************************************************************
      SUBROUTINE PRSTGT (INPUT, TG, MAXT, NT, HOW)
      INCLUDE 'GTWCOM.INC'
      CHARACTER INPUT*(*)
      INTEGER MAXT, TG(MAXT), NT, HOW
      CHARACTER T*256
      CHARACTER KEY*64, LETTRS*64
      CHARACTER W7*7
      INTEGER C, P, P0, PE, OWNER, I, LC, LO
      INTEGER LENTRM
C
      NT  = 0
      HOW = 1
      T   = INPUT
      IF (LENTRM (T) .GE. 7) THEN
         W7 = T(1:7)
         CALL UPCASE (W7)
         IF (W7 .EQ. 'LAUNCH ') CALL DROP (T, 7)
      END IF
      C = INDEX (T, ':')
      IF (C .GT. 0) THEN
         KEY = ' '
         IF (C .LT. LEN (T)) KEY = LETTRS (T(C+1:))
         IF (KEY .NE. ' ') THEN
            CALL DROP (T, C)
         ELSE
            T(C:) = ' '
         END IF
      END IF
      KEY = LETTRS (T)
      IF (KEY .EQ. ' ') RETURN
C
C  THE WHOLE LINE, ONE CITY.
C
      CALL LOOKUP (KEY, P, OWNER)
      IF (P .GT. 0) THEN
         CALL ADDTGT (P, OWNER, TG, MAXT, NT, HOW)
         RETURN
      END IF
C
C  THE LINE A PIECE AT A TIME.  COMMAS AND SEMICOLONS SPLIT IT:  THE
C  PIECE T(P0:PE) ENDS AT SEPARATOR C (0 FOR THE LAST PIECE, AND FOR
C  THE ONLY ONE).  BLANK PIECES ARE PASSED OVER.  LC IS THE CITY NAMED
C  LAST AND LO ITS SIDE, FOR THE STATE THAT MAY FOLLOW IT.
C
      LC = 0
      LO = 0
      P0 = 1
  100 C = 0
      DO 110 I = P0, LEN (T)
         IF (T(I:I) .EQ. ',' .OR. T(I:I) .EQ. ';') THEN
            C = I
            GO TO 120
         END IF
  110 CONTINUE
  120 PE = LEN (T)
      IF (C .GT. 0) PE = C - 1
      IF (PE .GE. P0) THEN
         IF (T(P0:PE) .NE. ' ') THEN
            CALL PRSPCE (T(P0:PE), TG, MAXT, NT, HOW, LC, LO)
            IF (HOW .NE. 0) RETURN
         END IF
      END IF
      IF (C .GT. 0 .AND. C .LT. LEN (T)) THEN
         IF (T(C+1:) .NE. ' ') THEN
            P0 = C + 1
            GO TO 100
         END IF
      END IF
      HOW = 0
      RETURN
      END
C*********************************************************************
C*  PRSPCE -- ONE PIECE OF A LINE OF TARGETS.  IT IS THE STATE OF    *
C*            THE CITY NAMED LAST (LC, OF SIDE LO;  LC IS 0 WHEN     *
C*            THERE IS NONE) AND IS PASSED OVER;  OR IT IS ONE CITY, *
C*            WHICH LOOKUP FINDS;  OR IT IS WORDS (AT MOST MAXWD),   *
C*            AND AT EACH WORD THE LONGEST RUN OF UP TO THREE THAT   *
C*            IS THAT STATE OR NAMES A CITY EXACTLY.  HOW IS AS      *
C*            PRSTGT HAS IT.  LC AND LO BECOME THE CITY NAMED LAST;  *
C*            A STATE FOLLOWS ITS CITY ONCE.                         *
C*********************************************************************
      SUBROUTINE PRSPCE (PIECE, TG, MAXT, NT, HOW, LC, LO)
      INCLUDE 'GTWCOM.INC'
      CHARACTER PIECE*(*)
      INTEGER MAXT, TG(MAXT), NT, HOW, LC, LO
      CHARACTER RUN*96
      CHARACTER KEY*64, LETTRS*64
      CHARACTER WORDS(MAXWD)*32
      INTEGER P, OWNER, NW, POS, IB, IE, I, J, K, L, LW, GOT
      INTEGER LENTRM
      LOGICAL ISRGN, RGN
C
      HOW = 1
      KEY = LETTRS (PIECE)
      IF (ISRGN (KEY, LC, LO)) THEN
         LC  = 0
         HOW = 0
         RETURN
      END IF
      CALL LOOKUP (KEY, P, OWNER)
      IF (P .GT. 0) THEN
         CALL ADDTGT (P, OWNER, TG, MAXT, NT, HOW)
         LC = P
         LO = OWNER
         RETURN
      END IF
C
C  WORDS.  RUN IS K WORDS FROM WORD I, RUN TOGETHER;  THE LONGEST RUN
C  IS TRIED FIRST, AND A RUN THAT IS THE LAST CITY'S STATE IS THE STATE
C  BEFORE IT IS A CITY (NEW ORLEANS LA IS NOT LOS ANGELES AS WELL).
C
      NW  = 0
      POS = 1
  200 CALL NXTTOK (PIECE, POS, IB, IE)
      IF (IB .NE. 0) THEN
         IF (NW .EQ. MAXWD) RETURN
         NW = NW + 1
         WORDS(NW) = PIECE(IB:IE)
         GO TO 200
      END IF
      I = 1
  300 IF (I .LE. NW) THEN
         GOT = 0
         RGN = .FALSE.
         DO 320 K = MIN (3, NW - I + 1), 1, -1
            RUN = ' '
            L = 0
            DO 310 J = I, I + K - 1
               LW = LENTRM (WORDS(J))
               RUN(L+1:L+LW) = WORDS(J)(1:LW)
               L = L + LW
  310       CONTINUE
            KEY = LETTRS (RUN)
            GOT = K
            RGN = ISRGN (KEY, LC, LO)
            IF (RGN) GO TO 330
            CALL LKEXCT (KEY, P, OWNER)
            IF (P .GT. 0) GO TO 330
            GOT = 0
  320    CONTINUE
  330    IF (GOT .EQ. 0) THEN
            HOW = 1
            RETURN
         END IF
         IF (RGN) THEN
            LC = 0
         ELSE
            CALL ADDTGT (P, OWNER, TG, MAXT, NT, HOW)
            IF (HOW .EQ. 2) RETURN
            LC = P
            LO = OWNER
         END IF
         I = I + GOT
         GO TO 300
      END IF
      HOW = 0
      RETURN
      END
C*********************************************************************
C*  ISRGN -- IS KEY (LETTERS ONLY) THE STATE OF CITY CITY OF SIDE    *
C*           OWNER:  ITS POSTAL LETTERS, OR ITS NAME, EXACTLY OR     *
C*           (FIVE LETTERS AND UP, AS LOOKUP HAS IT) WITHIN ONE      *
C*           KEYSTROKE (CREGN, CABBR)?  FOR NO CITY (0), NO.         *
C*********************************************************************
      LOGICAL FUNCTION ISRGN (KEY, CITY, OWNER)
      INCLUDE 'GTWCOM.INC'
      CHARACTER KEY*(*)
      INTEGER CITY, OWNER, LENTRM
      LOGICAL NEAR
C
      ISRGN = .FALSE.
      IF (CITY .EQ. 0 .OR. KEY .EQ. ' ') RETURN
      IF (KEY .EQ. CABBR(CITY,OWNER)) ISRGN = .TRUE.
      IF (KEY .EQ. CREGN(CITY,OWNER)) ISRGN = .TRUE.
      IF (ISRGN .OR. LENTRM (KEY) .LT. 5) RETURN
      ISRGN = NEAR (KEY, CREGN(CITY,OWNER))
      RETURN
      END
C*********************************************************************
C*  ADDTGT -- A NAMED CITY, OF SIDE OWNER:  HOW IS 2 IF IT IS THE    *
C*            PLAYER'S OWN;  OTHERWISE IT JOINS THE LIST AND HOW IS  *
C*            0.                                                     *
C*********************************************************************
      SUBROUTINE ADDTGT (CITY, OWNER, TG, MAXT, NT, HOW)
      INCLUDE 'GTWCOM.INC'
      INTEGER CITY, OWNER, MAXT, TG(MAXT), NT, HOW, FOE
C
      IF (OWNER .NE. FOE (SIDE)) THEN
         HOW = 2
         RETURN
      END IF
      IF (NT .LT. MAXT) NT = NT + 1
      TG(NT) = CITY
      HOW = 0
      RETURN
      END
C*********************************************************************
C*  LOOKUP -- A NAME (A LETTERS-ONLY KEY) IN THE TARGET FILES,       *
C*            EXACTLY (LKEXCT) OR WITHIN ONE KEYSTROKE (NEAR) OF     *
C*            EXACTLY ONE CITY.  IDX IS THE CITY AND OWNER ITS SIDE; *
C*            IDX IS 0 WHEN THERE IS NONE.                           *
C*********************************************************************
      SUBROUTINE LOOKUP (KEY, IDX, OWNER)
      INCLUDE 'GTWCOM.INC'
      CHARACTER KEY*(*)
      INTEGER IDX, OWNER, I, S, N, I2, S2, LENTRM
      CHARACTER LETTRS*64
      LOGICAL NEAR
C
      CALL LKEXCT (KEY, IDX, OWNER)
      IF (IDX .GT. 0) RETURN
      IF (LENTRM (KEY) .LT. 5) RETURN
      N  = 0
      I2 = 0
      S2 = 0
      DO 200 S = USA, USSR
         DO 100 I = 1, NCITY(S)
            IF (NEAR (KEY, LETTRS (CNAME(I,S)))) THEN
               N  = N + 1
               I2 = I
               S2 = S
            END IF
  100    CONTINUE
  200 CONTINUE
      IF (N .EQ. 1) THEN
         IDX   = I2
         OWNER = S2
      END IF
      RETURN
      END
C*********************************************************************
C*  LKEXCT -- A NAME IN THE TARGET FILES OR AMONG THE OTHER NAMES,   *
C*            EXACTLY.  CITY AND/OR COUNTY NAME:  CLARK COUNTY IS    *
C*            CLARK.                                                 *
C*********************************************************************
      SUBROUTINE LKEXCT (KEY, IDX, OWNER)
      INCLUDE 'GTWCOM.INC'
      CHARACTER KEY*(*)
      INTEGER IDX, OWNER, I, S, N, LENTRM
      CHARACTER K*64, LETTRS*64
C
      IDX   = 0
      OWNER = 0
      K = KEY
      N = LENTRM (K)
      IF (N .GT. 6) THEN
         IF (K(N-5:N) .EQ. 'COUNTY') K(N-5:N) = ' '
      END IF
      IF (K .EQ. ' ') RETURN
      DO 200 S = USA, USSR
         DO 100 I = 1, NCITY(S)
            IF (K .EQ. LETTRS (CNAME(I,S))) THEN
               IDX   = I
               OWNER = S
               RETURN
            END IF
  100    CONTINUE
  200 CONTINUE
      DO 300 I = 1, NALIAS
         IF (K .EQ. ALKEY(I)) THEN
            IDX   = ALIDX(I)
            OWNER = ALSIDE(I)
            RETURN
         END IF
  300 CONTINUE
      RETURN
      END
C*********************************************************************
C*  NEAR -- ARE A AND B ONE KEYSTROKE APART:  ONE LETTER             *
C*          SUBSTITUTED, DROPPED OR ADDED, OR TWO NEIGHBOURS         *
C*          SWAPPED?                                                 *
C*********************************************************************
      LOGICAL FUNCTION NEAR (A, B)
      CHARACTER A*(*), B*(*)
      INTEGER LA, LB, I, J, DIFF, LENTRM
C
      NEAR = .FALSE.
      LA = LENTRM (A)
      LB = LENTRM (B)
      IF (ABS (LA - LB) .GT. 1) RETURN
      IF (LA .EQ. LB) THEN
         DIFF = 0
         DO 100 I = 1, LA
            IF (A(I:I) .NE. B(I:I)) DIFF = DIFF + 1
  100    CONTINUE
         IF (DIFF .LE. 1) THEN
            NEAR = .TRUE.
            RETURN
         END IF
C
C  AT THE FIRST DIFFERENCE, A SWAP OF TWO NEIGHBOURS AND THE REST
C  THE SAME.
C
         DO 200 I = 1, LA - 1
            IF (A(I:I) .NE. B(I:I)) THEN
               NEAR = A(I:I) .EQ. B(I+1:I+1) .AND.
     *                A(I+1:I+1) .EQ. B(I:I)
               IF (NEAR .AND. I + 2 .LE. LA)
     *            NEAR = A(I+2:LA) .EQ. B(I+2:LB)
               RETURN
            END IF
  200    CONTINUE
         RETURN
      END IF
C
C  LENGTHS DIFFER BY ONE:  SKIP ONE LETTER OF THE LONGER WORD.
C
      I = 1
      J = 1
      DIFF = 0
  300 IF (I .LE. LA .AND. J .LE. LB) THEN
         IF (A(I:I) .EQ. B(J:J)) THEN
            I = I + 1
            J = J + 1
         ELSE
            DIFF = DIFF + 1
            IF (DIFF .GT. 1) RETURN
            IF (LA .GT. LB) THEN
               I = I + 1
            ELSE
               J = J + 1
            END IF
         END IF
         GO TO 300
      END IF
      NEAR = .TRUE.
      RETURN
      END
C*********************************************************************
C*  SALVO -- THE PLAYER'S SALVO ON CITY TGT:  NSALVO WARHEADS, AS    *
C*           MANY AS ARE LEFT.                                       *
C*********************************************************************
      SUBROUTINE SALVO (TGT)
      INCLUDE 'GTWCOM.INC'
      INTEGER TGT, K
C
      DO 100 K = 1, NSALVO
         IF (ARS(SIDE) .GT. 0) CALL LAUNCH (SIDE, TGT)
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  TICK -- THE CLOCK MOVES ONE TICK.  THE LADDER STEPS DOWN, EACH   *
C*          SIDE THAT IS WARNED FIRES ITS TEMPO DOWN ITS PLAN, AND   *
C*          WHAT IS DUE LANDS.                                       *
C*********************************************************************
      SUBROUTINE TICK
      INCLUDE 'GTWCOM.INC'
      INTEGER K, S, NXTTGT
      LOGICAL WARN(2), WARNED
C
      CLOCK = CLOCK + TICKMN
C
C  ESCALATION LADDER:  ONE STEP PER TICK, SO THE BOARD WALKS THE
C  FILM'S 5-4-3-2-1 (REAL-WOPR#210).  IT STOPS AT 2:  DEFCON 1 IS
C  WHAT A WARHEAD LANDING MEANS, AND LAND SETS IT.  THE BOMBERS
C  LEAVE ON THE STEP TO 3, AT SCRMIN:  CHANGE ONE, CHANGE THE OTHER.
C  THE STEP COMES FIRST, SO THE TICK'S LAUNCHES GO AT THE LEVEL IT
C  HAS REACHED.
C
      IF (DEFCON .GT. 2) DEFCON = DEFCON - 1
C
C  THE MACHINE RUNS THE EXCHANGE FOR BOTH SIDES, EACH ON WARNING:  A
C  SIDE FIRES ONCE IT HAS SEEN THE OTHER'S WARHEADS IN THE AIR, SO
C  THE SIDE STRUCK FIRST ANSWERS THE TICK AFTER THE STRIKE AND THE
C  STRIKER FOLLOWS ON THE TICK AFTER THAT.  BOTH ARE JUDGED BEFORE
C  EITHER FIRES:  A LAUNCH IS NOT SEEN THE TICK IT LEAVES.  THE
C  SOVIET SIDE FIRES FIRST, SO ITS WARHEADS TAKE THE EARLIER PLACES
C  IN THE FLIGHT LIST.
C
      WARN(USSR) = WARNED (USSR)
      WARN(USA)  = WARNED (USA)
      DO 200 S = USSR, USA, -1
         IF (WARN(S)) THEN
            DO 100 K = 1, TEMPO(DEFCON)
               IF (ARS(S) .GT. 0) CALL LAUNCH (S, NXTTGT (S))
  100       CONTINUE
         END IF
  200 CONTINUE
      CALL LAND
      RETURN
      END
C*********************************************************************
C*  WARNED -- LAUNCH ON WARNING:  SIDE D IS WARNED ONCE A WARHEAD OF *
C*            THE OTHER'S HAS BEEN IN THE AIR WARNMN, OR ONCE IT HAS *
C*            LOST A CITY.  BETWEEN THE TWO THE WARNING NEVER        *
C*            LAPSES:  THE FIRST STRIKE IS IN THE AIR UNTIL IT       *
C*            LANDS, AND WHAT IT HITS STAYS LOST.                    *
C*********************************************************************
      LOGICAL FUNCTION WARNED (D)
      INCLUDE 'GTWCOM.INC'
      INTEGER D, I
C
      WARNED = DST(D) .GT. 0
      DO 100 I = 1, NMIS
         IF (WARNED) RETURN
         WARNED = MSIDE(I) .NE. D .AND. CLOCK - MLNCH(I) .GE. WARNMN
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  NXTTGT -- THE DOCTRINE:  DOWN THE PLAN AGAINST THE ATTACKER'S    *
C*            FOE, THE FIRST CITY NEITHER HIT NOR ALREADY UNDER FIRE *
C*            -- ONE AIM POINT, ONE WARHEAD.  ONCE EVERY CITY IS HIT *
C*            OR COVERED, THE FIRST STILL STANDING IN THE PLAN;      *
C*            ONCE ALL ARE HIT, THE HEAD OF THE PLAN:  OVERKILL IS   *
C*            THE POINT.                                             *
C*********************************************************************
      INTEGER FUNCTION NXTTGT (A)
      INCLUDE 'GTWCOM.INC'
      INTEGER A, E, J, FOE
      LOGICAL COVERD
C
      E = FOE (A)
      DO 100 J = 1, NCITY(E)
         NXTTGT = PLAN(J,E)
         IF (.NOT. DEAD(NXTTGT,E) .AND. .NOT. COVERD (A, NXTTGT))
     *      RETURN
  100 CONTINUE
      DO 200 J = 1, NCITY(E)
         NXTTGT = PLAN(J,E)
         IF (.NOT. DEAD(NXTTGT,E)) RETURN
  200 CONTINUE
      NXTTGT = PLAN(1,E)
      RETURN
      END
C*********************************************************************
C*  COVERD -- IS ONE OF ATTACKER A'S WARHEADS ALREADY ON ITS WAY TO  *
C*            CITY TGT?                                              *
C*********************************************************************
      LOGICAL FUNCTION COVERD (A, TGT)
      INCLUDE 'GTWCOM.INC'
      INTEGER A, TGT, I
C
      COVERD = .FALSE.
      DO 100 I = 1, NMIS
         IF (MSIDE(I) .EQ. A .AND. MTGT(I) .EQ. TGT) THEN
            COVERD = .TRUE.
            RETURN
         END IF
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  LAUNCH -- ATTACKER A LAUNCHES ONE WARHEAD AT CITY TGT OF ITS     *
C*            FOE.  IT LANDS FLTMIN LATER;  ITS LAUNCH NUMBER IS A'S *
C*            COUNT.                                                 *
C*********************************************************************
      SUBROUTINE LAUNCH (A, TGT)
      INCLUDE 'GTWCOM.INC'
      INTEGER A, TGT
C
      IF (NMIS .GE. MAXMIS) RETURN
      NMIS = NMIS + 1
      MSIDE(NMIS) = A
      MTGT(NMIS)  = TGT
      MLNCH(NMIS) = CLOCK
      META(NMIS)  = CLOCK + FLTMIN
      ARS(A)   = ARS(A) - 1
      LNCHD(A) = LNCHD(A) + 1
      MSER(NMIS) = LNCHD(A)
      RETURN
      END
C*********************************************************************
C*  LAND -- EVERY WARHEAD DUE LANDS:  THE LADDER GOES TO 1, THE CITY *
C*          IS LOST (ONCE), AND THE LANDING IS RECORDED FOR THIS     *
C*          CALL'S REPORT AND FEED.  THE REST STAY IN FLIGHT, IN     *
C*          ORDER.                                                   *
C*********************************************************************
      SUBROUTINE LAND
      INCLUDE 'GTWCOM.INC'
      INTEGER I, E, KEEP, FOE
C
      KEEP = 0
      DO 100 I = 1, NMIS
         IF (META(I) .LE. CLOCK) THEN
            IF (DEFCON .GT. 1) DEFCON = 1
            E = FOE (MSIDE(I))
            IF (.NOT. DEAD(MTGT(I),E)) THEN
               DEAD(MTGT(I),E) = .TRUE.
               DST(E) = DST(E) + 1
            END IF
            CALL RECHIT (E, MTGT(I))
         ELSE
            KEEP = KEEP + 1
            MSIDE(KEEP) = MSIDE(I)
            MTGT(KEEP)  = MTGT(I)
            MLNCH(KEEP) = MLNCH(I)
            META(KEEP)  = META(I)
            MSER(KEEP)  = MSER(I)
         END IF
  100 CONTINUE
      NMIS = KEEP
      RETURN
      END
C*********************************************************************
C*  RECHIT -- RECORD THAT CITY CITY OF SIDE OWNER WAS HIT THIS CALL. *
C*********************************************************************
      SUBROUTINE RECHIT (OWNER, CITY)
      INCLUDE 'GTWCOM.INC'
      INTEGER OWNER, CITY
C
      IF (NHITS .GE. MAXHIT) RETURN
      NHITS = NHITS + 1
      HSIDE(NHITS) = OWNER
      HCITY(NHITS) = CITY
      RETURN
      END
C*********************************************************************
C*  WARON -- HAS THE WAR STARTED:  IS ANY WARHEAD AWAY?              *
C*********************************************************************
      LOGICAL FUNCTION WARON ()
      INCLUDE 'GTWCOM.INC'
C
      WARON = LNCHD(USA) + LNCHD(USSR) .GT. 0
      RETURN
      END
C*********************************************************************
C*  WAROVR -- IS THE WAR OVER:  STARTED, BOTH ARSENALS SPENT,        *
C*            NOTHING LEFT IN THE AIR?                               *
C*********************************************************************
      LOGICAL FUNCTION WAROVR ()
      INCLUDE 'GTWCOM.INC'
      LOGICAL WARON
C
      WAROVR = WARON () .AND. ARS(USA) .EQ. 0 .AND. ARS(USSR) .EQ. 0
     *         .AND. NMIS .EQ. 0
      RETURN
      END
C*********************************************************************
C*  CURSCR -- WHAT A BARE RETURN SHOWS:  THE SCREEN THE GAME IS      *
C*            WAITING AT.                                            *
C*********************************************************************
      INTEGER FUNCTION CURSCR ()
      INCLUDE 'GTWCOM.INC'
      LOGICAL WARON
C
      IF (SIDE .EQ. 0) THEN
         CURSCR = SCSIDE
      ELSE IF (.NOT. WARON ()) THEN
         CURSCR = SCLIST
      ELSE
         CURSCR = SCPICT
      END IF
      RETURN
      END
C*********************************************************************
C*  FOE -- THE OTHER SIDE.                                           *
C*********************************************************************
      INTEGER FUNCTION FOE (S)
      INTEGER S
C
      FOE = 3 - S
      RETURN
      END
