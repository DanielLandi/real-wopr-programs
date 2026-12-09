C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = CHRLIB                                        *
C*                                                                   *
C*  DESCRIPTIVE NAME = CHARACTER SERVICES OF BOTH LIBRARIES          *
C*                                                                   *
C*  FUNCTION         = THE FOUR CHARACTER ROUTINES THAT THE GAME     *
C*                     LIBRARY (WOPRLIB, IN GAMES/LIB) AND THE       *
C*                     SYSTEM/1 SERVICE LIBRARY (SYS1LIB, BESIDE     *
C*                     THIS MEMBER) BOTH CALL, KEPT ONCE.  EVERY     *
C*                     PROGRAM LINKED WITH EITHER LIBRARY IS LINKED  *
C*                     WITH THIS MEMBER TOO:  THE GAMES, THE         *
C*                     EXECUTIVE AND THE NORAD CONSOLE.  NO COPY     *
C*                     MEMBER, NO COMMON, AND NO INPUT OR OUTPUT BUT *
C*                     ITOA'S INTERNAL WRITE.                        *
C*                                                                   *
C*  USE              = A CALLER DECLARES  INTEGER LENTRM;  THE OTHER *
C*                     THREE ARE SUBROUTINES.                        *
C*                                                                   *
C*  PERIOD           = FORTRAN 77 AS VS FORTRAN TOOK IT.  LETTERS    *
C*                     ARE FOLDED BY INDEX INTO AN ALPHABET, SO      *
C*                     UPCASE IS RIGHT IN ANY CHARACTER CODE, EBCDIC *
C*                     AS WELL AS ASCII.                             *
C*                                                                   *
C*  ROUTINES         = NXTTOK  THE NEXT BLANK-DELIMITED TOKEN        *
C*                     ITOA    AN INTEGER IN DECIMAL                 *
C*                     LENTRM  A LENGTH WITHOUT TRAILING BLANKS      *
C*                     UPCASE  A FOLD TO CAPITALS                    *
C*                                                                   *
C*********************************************************************
C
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
C*  UPCASE -- FOLD S TO CAPITALS IN PLACE.  EACH LETTER IS LOOKED    *
C*            UP BY INDEX IN THE TWO ALPHABETS, SO THE FOLD IS RIGHT *
C*            IN ANY CHARACTER CODE, EBCDIC AS WELL AS ASCII.  THE   *
C*            LOWER-CASE ALPHABET IS SPELLED IN LOWER CASE BECAUSE   *
C*            IT IS WHAT A TERMINAL MAY SEND.  THE ALPHABETS ARE     *
C*            VARIABLES SET BY DATA, NOT NAMED CONSTANTS:            *
C*            FORTRAN 77 TAKES A SUBSTRING OF A VARIABLE ONLY.       *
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
