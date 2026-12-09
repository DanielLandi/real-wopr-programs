C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = GINCRD                                        *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. GAME LIBRARY -- GIN RUMMY, THE CARDS *
C*                                                                   *
C*  FUNCTION         = THE CARD AND HAND SERVICES OF GIN RUMMY, FOR  *
C*                     MAIN AND MELD:  A CARD'S RANK, SUIT AND       *
C*                     VALUE, A CARD READ FROM TEXT AND WRITTEN AS   *
C*                     TEXT, AND THE HANDS, PILE AND STOCK KEPT IN   *
C*                     ORDER.  A CARD IS A NUMBER 1-52 (GINPRM SAYS  *
C*                     HOW);  THE ARRAYS COME AS ARGUMENTS, SO       *
C*                     NOTHING HERE COPIES GINCOM.                   *
C*                                                                   *
C*  COPY MEMBERS     = GINPRM                                        *
C*                                                                   *
C*  ROUTINES         = TOPILE POP HNDEXC SORT FNDCRD CRDNUM CRDLIN   *
C*                     CARDST RANKOF SUITOF CARDVL                   *
C*                     FROM WOPRLIB:  DIE                            *
C*                     FROM CHRLIB:  LENTRM                          *
C*                                                                   *
C*********************************************************************
C
C*********************************************************************
C*  TOPILE -- DISCARD:  CARD IDX LEAVES HAND H (N CARDS) AND GOES ON *
C*            TOP OF PILE P (NP CARDS).  C IS THE CARD.              *
C*********************************************************************
      SUBROUTINE TOPILE (H, N, IDX, P, NP, C)
      INTEGER H(*), N, IDX, P(*), NP, C, K
C
      C = H(IDX)
      DO 100 K = IDX, N - 1
         H(K) = H(K+1)
  100 CONTINUE
      N = N - 1
      DO 200 K = NP, 1, -1
         P(K+1) = P(K)
  200 CONTINUE
      P(1) = C
      NP = NP + 1
      RETURN
      END
C*********************************************************************
C*  POP -- TAKE THE FIRST CARD C OFF ARR (N CARDS):  THE PILE'S TOP  *
C*         OR THE STOCK'S NEXT.  AN EMPTY ONE IS BAD STATE.          *
C*********************************************************************
      SUBROUTINE POP (ARR, N, C)
      INTEGER ARR(*), N, C, K
C
      IF (N .LT. 1) CALL DIE ('BAD STATE')
      C = ARR(1)
      DO 100 K = 1, N - 1
         ARR(K) = ARR(K+1)
  100 CONTINUE
      N = N - 1
      RETURN
      END
C*********************************************************************
C*  HNDEXC -- KEEP IS HAND H (N CARDS) WITHOUT CARD IDX, IN ORDER.   *
C*********************************************************************
      SUBROUTINE HNDEXC (H, N, IDX, KEEP)
      INTEGER N, H(N), IDX, KEEP(*), K, KK
C
      KK = 0
      DO 100 K = 1, N
         IF (K .NE. IDX) THEN
            KK = KK + 1
            KEEP(KK) = H(K)
         END IF
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  SORT -- PUT A HAND IN CARD ORDER (RANK, ACE LOW, THEN SUIT) BY   *
C*          STRAIGHT INSERTION.                                      *
C*********************************************************************
      SUBROUTINE SORT (H, N)
      INTEGER N, H(N), I, J, T
C
      DO 200 I = 2, N
         T = H(I)
         J = I - 1
  100    IF (J .GE. 1) THEN
            IF (H(J) .GT. T) THEN
               H(J+1) = H(J)
               J = J - 1
               GO TO 100
            END IF
         END IF
         H(J+1) = T
  200 CONTINUE
      RETURN
      END
C*********************************************************************
C*  FNDCRD -- WHERE CARD C IS IN HAND H (N CARDS), THE FIRST PLACE;  *
C*            0 WHEN IT IS NOT THERE.                                *
C*********************************************************************
      INTEGER FUNCTION FNDCRD (H, N, C)
      INTEGER N, H(N), C, I
C
      DO 100 I = 1, N
         IF (H(I) .EQ. C) THEN
            FNDCRD = I
            RETURN
         END IF
  100 CONTINUE
      FNDCRD = 0
      RETURN
      END
C*********************************************************************
C*  CRDNUM -- THE CARD WRITTEN IN TOK (RANK THEN SUIT, NOTHING       *
C*            ELSE), AS ITS NUMBER;  0 WHEN TOK IS NOT A CARD.       *
C*********************************************************************
      INTEGER FUNCTION CRDNUM (TOK)
      INCLUDE 'GINPRM.INC'
      CHARACTER TOK*(*)
      INTEGER R, S, LENTRM
C
      CRDNUM = 0
      IF (LENTRM(TOK) .NE. 2) RETURN
      R = INDEX (RANKS, TOK(1:1))
      S = INDEX (SUITS, TOK(2:2))
      IF (R .EQ. 0 .OR. S .EQ. 0) RETURN
      CRDNUM = (R - 1)*4 + S
      RETURN
      END
C*********************************************************************
C*  CRDLIN -- THE N CARDS OF ARR AS TEXT IN S, BLANKS BETWEEN, OR -  *
C*            FOR NONE.  L IS THE LENGTH USED.                       *
C*********************************************************************
      SUBROUTINE CRDLIN (ARR, N, S, L)
      INTEGER ARR(*), N, L, I
      CHARACTER S*(*)
      CHARACTER CARDST*2
C
      S = '-'
      L = 1
      IF (N .EQ. 0) RETURN
      S = ' '
      L = 0
      DO 100 I = 1, N
         IF (I .GT. 1) L = L + 1
         S(L+1:L+2) = CARDST (ARR(I))
         L = L + 2
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  CARDST -- ONE CARD AS TEXT, RANK THEN SUIT.                      *
C*            THE ALPHABETS ARE COPIED BY DATA INTO VARIABLES:       *
C*            FORTRAN 77 TAKES A SUBSTRING OF A VARIABLE ONLY, NOT   *
C*            OF A NAMED CONSTANT.                                   *
C*********************************************************************
      FUNCTION CARDST (C)
      INCLUDE 'GINPRM.INC'
      CHARACTER CARDST*2
      INTEGER C, R, S, RANKOF, SUITOF
      CHARACTER RNK*13, SUT*4
      SAVE RNK, SUT
      DATA RNK, SUT /RANKS, SUITS/
C
      R = RANKOF (C)
      S = SUITOF (C)
      CARDST = RNK(R:R)//SUT(S:S)
      RETURN
      END
C*********************************************************************
C*  RANKOF -- THE RANK OF CARD C, 1 (ACE) TO 13 (KING).              *
C*********************************************************************
      INTEGER FUNCTION RANKOF (C)
      INTEGER C
C
      RANKOF = (C - 1)/4 + 1
      RETURN
      END
C*********************************************************************
C*  SUITOF -- THE SUIT OF CARD C, 1 TO 4 IN THE ORDER C D H S.       *
C*********************************************************************
      INTEGER FUNCTION SUITOF (C)
      INTEGER C
C
      SUITOF = MOD (C - 1, 4) + 1
      RETURN
      END
C*********************************************************************
C*  CARDVL -- WHAT CARD C COUNTS AS DEADWOOD:  ACE 1, FACE CARDS 10. *
C*********************************************************************
      INTEGER FUNCTION CARDVL (C)
      INTEGER C, RANKOF
C
      CARDVL = MIN (RANKOF (C), 10)
      RETURN
      END
