C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = GINMLD                                        *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. GAME LIBRARY -- GIN RUMMY, THE MELDS *
C*                                                                   *
C*  FUNCTION         = THE MELD SOLVER OF GIN RUMMY (MAIN IS THE     *
C*                     GAME):  THE LEAST DEADWOOD OF A HAND, AND THE *
C*                     LAYOFFS WHEN A HAND IS KNOCKED.  HANDS COME   *
C*                     AS ARGUMENTS, AS CARD NUMBERS (GINPRM);  THE  *
C*                     WORK AREAS ARE IN MELDCM.                     *
C*                                                                   *
C*  THE SEARCH       = MBUILD LISTS EVERY CANDIDATE MELD OF THE      *
C*                     HAND:  FOR EACH RANK, ACE TO KING, ITS SET OF *
C*                     THREE, OR EACH THREE OF ITS FOUR AND THEN ALL *
C*                     FOUR;  THEN FOR EACH SUIT, C D H S, EVERY RUN *
C*                     OF THREE OR MORE, BY LOWEST RANK AND THEN     *
C*                     LENGTH.  MSRCH VISITS EVERY ARRANGEMENT       *
C*                     (DISJOINT CANDIDATES, IN LIST ORDER) DEPTH    *
C*                     FIRST, AN ARRANGEMENT BEFORE THOSE THAT       *
C*                     EXTEND IT, STARTING WITH NO MELD AT ALL.  A   *
C*                     TIE KEEPS THE FIRST VISITED, SO THIS ORDER    *
C*                     DECIDES WHICH OF TWO EQUAL ARRANGEMENTS IS    *
C*                     USED.  EACH MELD TAKES THREE OR MORE CARDS OF *
C*                     AT MOST ELEVEN, SO AN ARRANGEMENT HOLDS AT    *
C*                     MOST THREE:  THE SEARCH IS THREE NESTED       *
C*                     LOOPS, NOT A RECURSION.                       *
C*                                                                   *
C*  THE MASKS        = A MELD OR AN ARRANGEMENT IS A MASK OF HAND    *
C*                     POSITIONS, BIT K-1 FOR CARD K, BUILT AND      *
C*                     TESTED WITH THE MIL-STD-1753 FUNCTIONS IBSET, *
C*                     BTEST, IAND AND IOR.                          *
C*                                                                   *
C*  COPY MEMBERS     = GINPRM MELDCM                                 *
C*                                                                   *
C*  ROUTINES         = MSOLVE KNKLAY MBUILD MADD MSRCH MVISIT        *
C*                     LOTRY MDESC DEADOF LAYOFF                     *
C*                     FROM CARDS:  RANKOF SUITOF CARDVL             *
C*                     FROM WOPRLIB:  DIE                            *
C*                                                                   *
C*********************************************************************
C
C*********************************************************************
C*  MSOLVE -- THE LEAST DEADWOOD DW OF HAND H (N CARDS), AND WHICH   *
C*            OF ITS CARDS ARE DEADWOOD IN THE FIRST ARRANGEMENT     *
C*            FOUND THAT LEAVES DW.                                  *
C*********************************************************************
      SUBROUTINE MSOLVE (H, N, DW, INDEAD)
      INCLUDE 'GINPRM.INC'
      INCLUDE 'MELDCM.INC'
      INTEGER N, H(N), DW
      LOGICAL INDEAD(N)
C
      CALL MBUILD (H, N)
      SVBEST = SVTOT
      SVBUSE = 0
      CALL MSRCH (0)
      DW = SVBEST
      CALL DEADOF (SVBUSE, N, INDEAD)
      RETURN
      END
C*********************************************************************
C*  KNKLAY -- THE LAYOFFS OF A KNOCK (NOT GIN).  KH IS THE KNOCKER'S *
C*            TEN CARDS, KDW THEIR LEAST DEADWOOD;  DH THE           *
C*            DEFENDER'S TEN.  THE KNOCKER LAYS DOWN WHICHEVER OF    *
C*            ITS LOWEST- DEADWOOD ARRANGEMENTS (THE FIRST 64, IN    *
C*            SEARCH ORDER) LEAVES THE DEFENDER THE MOST DEADWOOD    *
C*            AFTER LAYOFFS, THE FIRST ON A TIE.  AGAINST IT THE     *
C*            DEFENDER TRIES EVERY WAY OF MELDING ITS HAND, LAYS OFF *
C*            THE REST AS FAR AS IT CAN (LAYOFF) AND KEEPS THE LEAST *
C*            DEADWOOD (TIES:  LESS DEADWOOD BEFORE THE LAYOFFS,     *
C*            THEN THE FIRST FOUND).  DDW IS THE DEFENDER'S          *
C*            DEADWOOD;  LAID MARKS THE CARDS OF DH LAID OFF.        *
C*********************************************************************
      SUBROUTINE KNKLAY (KH, DH, KDW, DDW, LAID)
      INCLUDE 'GINPRM.INC'
      INCLUDE 'MELDCM.INC'
      INTEGER KH(NDEAL), DH(NDEAL), KDW, DDW, A, I
      LOGICAL LAID(NDEAL)
C
C  EVERY LOWEST-DEADWOOD ARRANGEMENT OF THE KNOCKER'S HAND
C
      CALL MBUILD (KH, NDEAL)
      SVBEST = KDW
      KAN = 0
      CALL MSRCH (1)
C
C  AGAINST EACH, THE DEFENDER'S BEST MELDS AND LAYOFFS
C
      CALL MBUILD (DH, NDEAL)
      DO 100 I = 1, NDEAL
         LODH(I) = DH(I)
  100 CONTINUE
      DDW = -1
      DO 300 A = 1, KAN
         LONM = KANM(A)
         CALL MDESC (KH, NDEAL, LONM, KAMASK(1,A), LOMELD)
         LOBEST = 999
         LOBPRE = 999
         CALL MSRCH (2)
         IF (LOBEST .GT. DDW) THEN
            DDW = LOBEST
            DO 200 I = 1, NDEAL
               LAID(I) = LOLAID(I)
  200       CONTINUE
         END IF
  300 CONTINUE
      RETURN
      END
C*********************************************************************
C*  MBUILD -- LIST THE CANDIDATE MELDS OF HAND H (N CARDS) IN        *
C*            MELDWK, IN THE ORDER THE SEARCH VISITS THEM:  SETS BY  *
C*            RANK, THEN RUNS BY SUIT, LOWEST RANK AND LENGTH.       *
C*********************************************************************
      SUBROUTINE MBUILD (H, N)
      INCLUDE 'GINPRM.INC'
      INCLUDE 'MELDCM.INC'
      INTEGER N, H(N)
      INTEGER R(NHAND), S(NHAND), IDX(4), POS(13)
      INTEGER I, K, RR, SS, HI, CNT, DROP, MSK, VAL
      INTEGER RANKOF, SUITOF, CARDVL
C
      SVN = N
      SVTOT = 0
      DO 100 I = 1, N
         R(I) = RANKOF (H(I))
         S(I) = SUITOF (H(I))
         SVTOT = SVTOT + CARDVL (H(I))
  100 CONTINUE
      SVNC = 0
C
C  SETS:  THE THREE OF A RANK;  OR EACH THREE OF ITS FOUR, DROPPING
C  THE FIRST, SECOND, THIRD, FOURTH, AND THEN ALL FOUR.  A RANK HELD
C  MORE THAN FOUR TIMES (A HAND-BUILT STATE) GIVES NO SET.
C
      DO 500 RR = 1, 13
         CNT = 0
         DO 200 I = 1, N
            IF (R(I) .EQ. RR) THEN
               CNT = CNT + 1
               IF (CNT .LE. 4) IDX(CNT) = I
            END IF
  200    CONTINUE
         VAL = MIN (RR, 10)
         IF (CNT .EQ. 3) THEN
            MSK = 0
            DO 300 K = 1, 3
               MSK = IBSET (MSK, IDX(K) - 1)
  300       CONTINUE
            CALL MADD (MSK, 3*VAL)
         ELSE IF (CNT .EQ. 4) THEN
            DO 320 DROP = 1, 4
               MSK = 0
               DO 310 K = 1, 4
                  IF (K .NE. DROP) MSK = IBSET (MSK, IDX(K) - 1)
  310          CONTINUE
               CALL MADD (MSK, 3*VAL)
  320       CONTINUE
            MSK = 0
            DO 330 K = 1, 4
               MSK = IBSET (MSK, IDX(K) - 1)
  330       CONTINUE
            CALL MADD (MSK, 4*VAL)
         END IF
  500 CONTINUE
C
C  RUNS:  FOR EACH SUIT, EVERY STRETCH OF THREE OR MORE RANKS IN A
C  ROW, BY LOWEST RANK, THEN BY LENGTH.  POS(RANK) IS WHERE THE CARD
C  OF THAT RANK AND SUIT SITS IN THE HAND (THE LAST, IF A HAND-BUILT
C  STATE HOLDS IT TWICE), OR 0.
C
      DO 900 SS = 1, 4
         DO 600 K = 1, 13
            POS(K) = 0
  600    CONTINUE
         DO 650 I = 1, N
            IF (S(I) .EQ. SS) POS(R(I)) = I
  650    CONTINUE
         DO 800 RR = 1, 11
            IF (POS(RR) .EQ. 0) GO TO 800
            MSK = IBSET (0, POS(RR) - 1)
            VAL = MIN (RR, 10)
            DO 700 HI = RR + 1, 13
               IF (POS(HI) .EQ. 0) GO TO 800
               MSK = IBSET (MSK, POS(HI) - 1)
               VAL = VAL + MIN (HI, 10)
               IF (HI - RR .GE. 2) CALL MADD (MSK, VAL)
  700       CONTINUE
  800    CONTINUE
  900 CONTINUE
      RETURN
      END
C*********************************************************************
C*  MADD -- ADD ONE CANDIDATE MELD, MASK MSK AND VALUE VAL, TO THE   *
C*          LIST.  NO HAND OF ELEVEN CARDS HAS 64.                   *
C*********************************************************************
      SUBROUTINE MADD (MSK, VAL)
      INCLUDE 'GINPRM.INC'
      INCLUDE 'MELDCM.INC'
      INTEGER MSK, VAL
C
      IF (SVNC .GE. MXMELD) CALL DIE ('MELD TABLE OVERFLOW')
      SVNC = SVNC + 1
      SVMASK(SVNC) = MSK
      SVMVAL(SVNC) = VAL
      RETURN
      END
C*********************************************************************
C*  MSRCH -- VISIT EVERY ARRANGEMENT OF THE CANDIDATE MELDS (MVISIT  *
C*           SAYS WHAT A VISIT DOES IN EACH MODE):  NONE;  THEN EACH *
C*           CANDIDATE K1, EACH LATER CANDIDATE K2 CLEAR OF IT, EACH *
C*           LATER K3 CLEAR OF BOTH, VISITING EVERY ONE AS IT IS     *
C*           REACHED.  THIS IS THE ORDER OF A DEPTH-FIRST RECURSION  *
C*           OVER THE LIST.  A FOURTH MELD WOULD NEED A TWELFTH      *
C*           CARD.                                                   *
C*********************************************************************
      SUBROUTINE MSRCH (MODE)
      INCLUDE 'GINPRM.INC'
      INCLUDE 'MELDCM.INC'
      INTEGER MODE, SEL(MXSEL), K1, K2, K3, U1, U2, V1, V2
C
      CALL MVISIT (MODE, SEL, 0, 0, 0)
      DO 300 K1 = 1, SVNC
         SEL(1) = K1
         U1 = SVMASK(K1)
         V1 = SVMVAL(K1)
         CALL MVISIT (MODE, SEL, 1, U1, V1)
         DO 200 K2 = K1 + 1, SVNC
            IF (IAND (U1, SVMASK(K2)) .NE. 0) GO TO 200
            SEL(2) = K2
            U2 = IOR (U1, SVMASK(K2))
            V2 = V1 + SVMVAL(K2)
            CALL MVISIT (MODE, SEL, 2, U2, V2)
            DO 100 K3 = K2 + 1, SVNC
               IF (IAND (U2, SVMASK(K3)) .NE. 0) GO TO 100
               SEL(3) = K3
               CALL MVISIT (MODE, SEL, 3, IOR (U2, SVMASK(K3)),
     *                      V2 + SVMVAL(K3))
  100       CONTINUE
  200    CONTINUE
  300 CONTINUE
      RETURN
      END
C*********************************************************************
C*  MVISIT -- ONE ARRANGEMENT:  NCUR MELDS, CANDIDATES SEL, MASK     *
C*            USED, VALUE MVAL.  MODE 0 KEEPS THE FIRST WITH THE     *
C*            LEAST DEADWOOD (MSOLVE);  MODE 1 COLLECTS EVERY ONE    *
C*            WHOSE DEADWOOD IS SVBEST, UP TO 64 (KNKLAY, THE        *
C*            KNOCKER);  MODE 2 LAYS OFF AGAINST THE KNOCKER'S MELDS *
C*            (LOTRY).                                               *
C*********************************************************************
      SUBROUTINE MVISIT (MODE, SEL, NCUR, USED, MVAL)
      INCLUDE 'GINPRM.INC'
      INCLUDE 'MELDCM.INC'
      INTEGER MODE, SEL(MXSEL), NCUR, USED, MVAL, DW, J
C
      DW = SVTOT - MVAL
      IF (MODE .EQ. 0) THEN
         IF (DW .LT. SVBEST) THEN
            SVBEST = DW
            SVBUSE = USED
         END IF
      ELSE IF (MODE .EQ. 1) THEN
         IF (DW .EQ. SVBEST .AND. KAN .LT. MXARR) THEN
            KAN = KAN + 1
            KANM(KAN) = NCUR
            DO 100 J = 1, NCUR
               KAMASK(J,KAN) = SVMASK(SEL(J))
  100       CONTINUE
         END IF
      ELSE
         CALL LOTRY (USED, DW)
      END IF
      RETURN
      END
C*********************************************************************
C*  LOTRY -- ONE WAY OF MELDING THE DEFENDER'S HAND (MASK USED, PRE  *
C*           DEADWOOD):  LAY ITS DEADWOOD OFF ON THE KNOCKER'S MELDS *
C*           AND KEEP IT IF IT LEAVES LESS DEADWOOD THAN THE BEST SO *
C*           FAR, OR AS MUCH WITH LESS BEFORE THE LAYOFFS.           *
C*********************************************************************
      SUBROUTINE LOTRY (USED, PRE)
      INCLUDE 'GINPRM.INC'
      INCLUDE 'MELDCM.INC'
      INTEGER USED, PRE, MELD(6,MXSEL), LSUM, I, M
      LOGICAL INDEAD(NHAND), LAID(NHAND)
C
      CALL DEADOF (USED, SVN, INDEAD)
      DO 200 M = 1, LONM
         DO 100 I = 1, 6
            MELD(I,M) = LOMELD(I,M)
  100    CONTINUE
  200 CONTINUE
      CALL LAYOFF (LODH, SVN, INDEAD, LONM, MELD, LAID, LSUM)
      IF (PRE - LSUM .LT. LOBEST .OR.
     *    (PRE - LSUM .EQ. LOBEST .AND. PRE .LT. LOBPRE)) THEN
         LOBEST = PRE - LSUM
         LOBPRE = PRE
         DO 300 I = 1, SVN
            LOLAID(I) = LAID(I)
  300    CONTINUE
      END IF
      RETURN
      END
C*********************************************************************
C*  MDESC -- DESCRIBE NM MELDS OF HAND H (N CARDS), GIVEN AS MASKS,  *
C*           IN THE MELD TABLE MELD:  SET OR RUN, RANK, SUIT, LOWEST *
C*           AND HIGHEST RANK, SIZE.                                 *
C*********************************************************************
      SUBROUTINE MDESC (H, N, NM, MASKS, MELD)
      INCLUDE 'GINPRM.INC'
      INTEGER N, H(N), NM, MASKS(*), MELD(6,MXSEL)
      INTEGER J, K, R, CNT, RMIN, RMAX, RANKOF, SUITOF
C
      DO 200 J = 1, NM
         CNT = 0
         RMIN = 99
         RMAX = 0
         DO 100 K = 1, N
            IF (BTEST (MASKS(J), K - 1)) THEN
               CNT = CNT + 1
               R = RANKOF (H(K))
               IF (R .LT. RMIN) RMIN = R
               IF (R .GT. RMAX) RMAX = R
               MELD(MSUIT,J) = SUITOF (H(K))
               MELD(MRANK,J) = R
            END IF
  100    CONTINUE
         IF (RMIN .EQ. RMAX) THEN
            MELD(MTYPE,J) = MSET
         ELSE
            MELD(MTYPE,J) = MRUN
         END IF
         MELD(MLOW,J)  = RMIN
         MELD(MHIGH,J) = RMAX
         MELD(MSIZE,J) = CNT
  200 CONTINUE
      RETURN
      END
C*********************************************************************
C*  DEADOF -- WHICH OF THE FIRST N CARDS ARE DEADWOOD WHEN THE CARDS *
C*            IN MASK USED ARE MELDED.                               *
C*********************************************************************
      SUBROUTINE DEADOF (USED, N, INDEAD)
      INTEGER USED, N, K
      LOGICAL INDEAD(N)
C
      DO 100 K = 1, N
         INDEAD(K) = .NOT. BTEST (USED, K - 1)
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  LAYOFF -- LAY THE DEFENDER'S DEADWOOD (DH, N CARDS, INDEAD) OFF  *
C*            ON THE KNOCKER'S NM MELDS, AS MANY AS CAN BE:  FIRST   *
C*            ON THE ENDS OF RUNS, SWEEPING THE HAND UNTIL A SWEEP   *
C*            LAYS NOTHING OFF (A CARD LAID OFF CAN MAKE ROOM FOR    *
C*            THE NEXT);  THEN AS THE FOURTH CARD OF A SET.  A CARD  *
C*            THAT FITS BOTH GOES ON THE RUN, WHICH MAY TAKE MORE    *
C*            AFTER IT.  MELD IS CHANGED.  LAID MARKS THE CARDS LAID *
C*            OFF, LSUM IS THEIR VALUE.                              *
C*********************************************************************
      SUBROUTINE LAYOFF (DH, N, INDEAD, NM, MELD, LAID, LSUM)
      INCLUDE 'GINPRM.INC'
      INTEGER N, DH(N), NM, MELD(6,MXSEL), LSUM, I, M, R, S
      INTEGER RANKOF, SUITOF, CARDVL
      LOGICAL INDEAD(N), LAID(N), CHANGD
C
      DO 100 I = 1, N
         LAID(I) = .FALSE.
  100 CONTINUE
      LSUM = 0
C
C  RUN ENDS, SWEPT UNTIL NOTHING CHANGES
C
  200 CHANGD = .FALSE.
      DO 400 I = 1, N
         IF (.NOT. INDEAD(I) .OR. LAID(I)) GO TO 400
         R = RANKOF (DH(I))
         S = SUITOF (DH(I))
         DO 300 M = 1, NM
            IF (MELD(MTYPE,M) .NE. MRUN .OR. S .NE. MELD(MSUIT,M))
     *         GO TO 300
            IF (R .EQ. MELD(MLOW,M) - 1) THEN
               MELD(MLOW,M) = R
            ELSE IF (R .EQ. MELD(MHIGH,M) + 1) THEN
               MELD(MHIGH,M) = R
            ELSE
               GO TO 300
            END IF
            LAID(I) = .TRUE.
            LSUM = LSUM + CARDVL (DH(I))
            CHANGD = .TRUE.
            GO TO 400
  300    CONTINUE
  400 CONTINUE
      IF (CHANGD) GO TO 200
C
C  THEN THE FOURTH CARD OF A SET
C
      DO 600 I = 1, N
         IF (.NOT. INDEAD(I) .OR. LAID(I)) GO TO 600
         R = RANKOF (DH(I))
         DO 500 M = 1, NM
            IF (MELD(MTYPE,M) .EQ. MSET .AND. R .EQ. MELD(MRANK,M)
     *          .AND. MELD(MSIZE,M) .LT. 4) THEN
               MELD(MSIZE,M) = MELD(MSIZE,M) + 1
               LAID(I) = .TRUE.
               LSUM = LSUM + CARDVL (DH(I))
               GO TO 600
            END IF
  500    CONTINUE
  600 CONTINUE
      RETURN
      END
