C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = CHECKR                                        *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. GAME LIBRARY -- CHECKERS             *
C*                                                                   *
C*  FUNCTION         = PLAYS ONE TURN OF CHECKERS.  READS ONE WOPR/1 *
C*                     REQUEST FRAME, WRITES ONE RESPONSE FRAME, AND *
C*                     STOPS.  NO NETWORK, NO FILES, NOTHING KEPT    *
C*                     BETWEEN CALLS:  THE GAME TRAVELS IN THE STATE *
C*                     BLOCK.  THE SAME STATE AND INPUT ALWAYS GIVE  *
C*                     THE SAME RESPONSE, BYTE FOR BYTE.             *
C*                                                                   *
C*  INPUT            = UNIT 5.  WOPR/1 CHECKERS NEW|MOVE|QUERY       *
C*                              STATE <N>, THEN N STATE LINES        *
C*                              INPUT <MOVE>            (OPTIONAL)   *
C*                              END                                  *
C*                     NEW    THE OPENING POSITION, BLACK TO MOVE.   *
C*                            STATE 0.                               *
C*                     MOVE   WITH AN INPUT LINE, PLAY THAT MOVE FOR *
C*                            THE SIDE WHOSE TURN IT IS:  11-15      *
C*                            QUIET, 18X25 JUMP, 1X10X19 MULTI-JUMP  *
C*                            (EVERY LANDING SQUARE, X BETWEEN).     *
C*                            WITHOUT ONE, THE ENGINE PLAYS THE SIDE *
C*                            TO MOVE.                               *
C*                     QUERY  WRITES STATE AND DISPLAY;  CHANGES     *
C*                            NOTHING.                               *
C*                                                                   *
C*  OUTPUT           = UNIT 6.  HEADER, STATE, DISPLAY, STATUS,      *
C*                              RESULT WHEN THE GAME IS OVER, END.   *
C*                     STATUS IS BLACK'S (THE HUMAN'S):  WIN WHEN    *
C*                     WHITE IS OUT OF PIECES OR MOVES, LOSS WHEN    *
C*                     BLACK IS.  A DRAW REACHED ON A PLY THE ENGINE *
C*                     CHOSE IS NO-WIN, WITH THE CANONICAL LINE (AS  *
C*                     TIC-TAC-TOE'S T1 RULING HAS IT);  A DRAW SEEN *
C*                     AFTER A TYPED MOVE OR BY A QUERY IS DRAW.     *
C*                                                                   *
C*  STATE BLOCK      = THREE LINES, OPAQUE OUTSIDE THIS GAME:        *
C*                     <32 CHARACTERS>   SQUARES 1 TO 32             *
C*                     TURN B|W                                      *
C*                     QUIET <N>         PLIES SINCE THE LAST        *
C*                                       CAPTURE OR CROWNING         *
C*                     ON THE BOARD LINE . IS AN EMPTY SQUARE, A     *
C*                     LOWER-CASE B OR W A MAN, A CAPITAL B OR W A   *
C*                     KING.  QUIET IS 0 TO 9999.  ANY BOARD OF      *
C*                     THOSE FIVE CHARACTERS IS TAKEN AS GIVEN.      *
C*                                                                   *
C*  RULES            = STANDARD AMERICAN CHECKERS (DRAUGHTS) ON THE  *
C*                     32 DARK SQUARES, NUMBERED 1-32 TOP LEFT TO    *
C*                     BOTTOM RIGHT (ROW 1 = SQUARES 1-4).  BLACK    *
C*                     SITS ON 1-12 AND MOVES FIRST, DOWN THE BOARD; *
C*                     WHITE SITS ON 21-32 AND MOVES UP.  CAPTURES   *
C*                     ARE FORCED:  WHEN A JUMP EXISTS, ONLY JUMPS   *
C*                     ARE LEGAL, AND A JUMP SEQUENCE MUST BE        *
C*                     ENTERED IN FULL.  A MAN REACHING THE FAR ROW  *
C*                     IS CROWNED KING, AND CROWNING ENDS A JUMP     *
C*                     SEQUENCE.  40 PLIES IN A ROW WITH NO CAPTURE  *
C*                     AND NO CROWNING DRAW.  THE SIDE TO MOVE WITH  *
C*                     NO PIECES OR NO LEGAL MOVE LOSES.             *
C*                                                                   *
C*  THE ENGINE       = DEPTH-6 MINIMAX WITH ALPHA-BETA PRUNING OVER  *
C*                     MATERIAL AND ADVANCEMENT (MAN 100, KING 150,  *
C*                     2 FOR EACH ROW A MAN HAS ADVANCED), SCORED    *
C*                     FROM BLACK'S SIDE;  A WIN FOUND SOONER SCORES *
C*                     HIGHER, A LOSS FOUND LATER LESS LOW.  A TIE   *
C*                     GOES TO THE MOVE FOUND FIRST IN THE FIXED     *
C*                     GENERATION ORDER (SQUARES ASCENDING,          *
C*                     DIRECTIONS NW NE SW SE).  NO RANDOMNESS       *
C*                     ANYWHERE.  ALPHA-BETA AT THIS DEPTH IS        *
C*                     COMFORTABLY 1983-PLAUSIBLE:  SAMUEL'S         *
C*                     CHECKERS PROGRAM RAN THE SAME SCHEME ON 1950S *
C*                     IBM HARDWARE.  FORTRAN 77 HAS NO RECURSION,   *
C*                     SO THE SEARCH (SEARCH) AND THE MULTI-JUMP     *
C*                     WALK (JMPGEN) KEEP THEIR OWN STACKS, ONE      *
C*                     ENTRY PER LEVEL, IN SAVED STORAGE.            *
C*                                                                   *
C*  LIMITS           = A POSITION HOLDS AT MOST 96 MOVES (MAXM) AND  *
C*                     A MOVE AT MOST 14 SQUARES (MAXP).  MORE ARE   *
C*                     DROPPED WITHOUT A WORD.                       *
C*                                                                   *
C*  DISPLAY          = A LINE-PRINTER BOARD, 8 LINES OF 32:  LIGHT   *
C*                     SQUARES ::::, AN EMPTY DARK SQUARE SHOWS ITS  *
C*                     NUMBER, MEN B AND W, KINGS KB AND KW.  UPPER  *
C*                     CASE ONLY.                                    *
C*                                                                   *
C*  PERIOD           = FORTRAN 77 AS VS FORTRAN TOOK IT, WITH        *
C*                     INCLUDE.  NO LIBRARY BUT WOPRLIB, NO CLOCK.   *
C*                     THE MEMORY BUDGET IS IN THE MANIFEST;         *
C*                     PACK.MD HAS THE WIRE FORMAT.                  *
C*                                                                   *
C*  EXIT, NORMAL     = STOP                                          *
C*  EXIT, ERROR      = STOP 1, AFTER AN ERROR FRAME (DIE IN WOPRLIB) *
C*                                                                   *
C*  COPY MEMBERS     = CHKCOM                                        *
C*                                                                   *
C*  ROUTINES         = THE FRAME    RDMOVE PRSBRD PRSTRN PRSQT       *
C*                                  PRSMOV PUSHSQ WRSTAT WRDISP      *
C*                     THE GAME     VALMOV SEARCH EVAL OUTCOM GENMV  *
C*                                  JMPGEN RECMV APLMOV              *
C*                     SERVICE      ROWOF COLOF SQAT STEPSQ OWNS     *
C*                                  ENEMY DIROK CROWNS OTHER         *
C*                     TABLES       CKDATA (BLOCK DATA)              *
C*                     WOPRLIB      SETID RDLINE PRSHDR PRSCNT       *
C*                                  PUTHDR PUT DIE CTOI ITOA LENTRM  *
C*                                                                   *
C*********************************************************************
      PROGRAM CHECKR
      INCLUDE 'CHKCOM.INC'
      CHARACTER*1024 LINE
      CHARACTER*64 MOVE
      CHARACTER*32 NB
      CHARACTER*8 CMD
      CHARACTER*1 OC, OUTCOM, OTHER
      LOGICAL HASINP, ENGMVD, ISJMP, CAP, CRN
      INTEGER NSTATE, PATH(MAXP), PLEN, PRSCNT
C
      CALL SETID ('checkers')
      BOARD  = 'bbbbbbbbbbbb........wwwwwwwwwwww'
      TURN   = 'B'
      QUIET  = 0
      ENGMVD = .FALSE.
C
C  REQUEST HEADER
C
      CALL RDLINE (LINE)
      CALL PRSHDR (LINE, CMD)
C
C  STATE BLOCK
C
      CALL RDLINE (LINE)
      NSTATE = PRSCNT (LINE)
      IF (CMD .EQ. 'NEW') THEN
         IF (NSTATE .NE. 0) CALL DIE ('STATE MUST BE EMPTY FOR NEW')
      ELSE
         IF (NSTATE .NE. 3) CALL DIE ('BAD STATE BLOCK')
         CALL RDLINE (LINE)
         CALL PRSBRD (LINE)
         CALL RDLINE (LINE)
         CALL PRSTRN (LINE)
         CALL RDLINE (LINE)
         CALL PRSQT (LINE)
      END IF
C
C  OPTIONAL INPUT LINE, THEN END
C
      CALL RDMOVE (MOVE, HASINP)
C
C  THE TURN.  NEW AND QUERY CHANGE NOTHING.  A TYPED MOVE MUST BE
C  ONE OF THE LEGAL MOVES;  WITHOUT ONE THE ENGINE CHOOSES.
C
      IF (CMD .EQ. 'MOVE') THEN
         IF (OUTCOM (BOARD, TURN, QUIET) .NE. 'P')
     *      CALL DIE ('GAME ALREADY OVER')
         IF (HASINP) THEN
            CALL PRSMOV (MOVE, PATH, PLEN, ISJMP)
            CALL VALMOV (BOARD, TURN, PATH, PLEN, ISJMP)
         ELSE
            CALL SEARCH (BOARD, TURN, PATH, PLEN)
            ENGMVD = .TRUE.
         END IF
         CALL APLMOV (BOARD, PATH, PLEN, NB, CAP, CRN)
         BOARD = NB
         IF (CAP .OR. CRN) THEN
            QUIET = 0
         ELSE
            QUIET = QUIET + 1
         END IF
         OC   = OTHER (TURN)
         TURN = OC
      END IF
C
C  RESPONSE FRAME
C
      OC = OUTCOM (BOARD, TURN, QUIET)
      CALL PUTHDR
      CALL WRSTAT
      CALL WRDISP
      IF (OC .EQ. 'B') THEN
         CALL PUT ('STATUS WIN')
         CALL PUT ('RESULT BLACK WINS')
      ELSE IF (OC .EQ. 'W') THEN
         CALL PUT ('STATUS LOSS')
         CALL PUT ('RESULT WHITE WINS')
      ELSE IF (OC .EQ. 'D' .AND. ENGMVD) THEN
         CALL PUT ('STATUS NO-WIN')
         CALL PUT ('RESULT A STRANGE GAME. '//
     *             'THE ONLY WINNING MOVE IS NOT TO PLAY.')
      ELSE IF (OC .EQ. 'D') THEN
         CALL PUT ('STATUS DRAW')
         CALL PUT ('RESULT DRAW - 40 PLIES WITHOUT CAPTURE OR '//
     *             'CROWNING')
      ELSE
         CALL PUT ('STATUS PLAYING')
      END IF
      CALL PUT ('END')
      STOP
      END
C*********************************************************************
C*  RDMOVE -- READ WHAT FOLLOWS THE STATE BLOCK:  AN OPTIONAL        *
C*            INPUT <MOVE> LINE, THEN END.  WOPRLIB'S RDINP WITH     *
C*            THIS GAME'S ANSWER (ILLEG) TO AN EMPTY INPUT LINE.     *
C*            MOVE GETS THE TEXT, LEFT-JUSTIFIED AND CUT AT ITS      *
C*            LENGTH;  HASINP SAYS WHETHER THE LINE WAS THERE.       *
C*********************************************************************
      SUBROUTINE RDMOVE (MOVE, HASINP)
      INCLUDE 'CHKCOM.INC'
      CHARACTER*(*) MOVE
      LOGICAL HASINP
      CHARACTER*1024 LINE
      INTEGER I, LENTRM
C
      MOVE   = ' '
      HASINP = .FALSE.
      CALL RDLINE (LINE)
      IF (LINE(1:6) .EQ. 'INPUT ') THEN
         IF (LENTRM(LINE) .LT. 7) CALL DIE (ILLEG)
         I = 7
  100    IF (LINE(I:I) .EQ. ' ') THEN
            I = I + 1
            GO TO 100
         END IF
         MOVE   = LINE(I:)
         HASINP = .TRUE.
         CALL RDLINE (LINE)
      END IF
      IF (LINE .NE. 'END') CALL DIE ('MISSING END')
      RETURN
      END
C*********************************************************************
C*  PRSBRD -- THE BOARD LINE:  EXACTLY 32 CHARACTERS, EACH ONE OF    *
C*            . B W (MEN, LOWER CASE) OR B W (KINGS, CAPITALS).      *
C*********************************************************************
      SUBROUTINE PRSBRD (LINE)
      INCLUDE 'CHKCOM.INC'
      CHARACTER*(*) LINE
      INTEGER I, LENTRM
C
      IF (LENTRM(LINE) .NE. 32) CALL DIE ('BAD BOARD LINE')
      DO 100 I = 1, 32
         IF (INDEX ('.bwBW', LINE(I:I)) .EQ. 0)
     *      CALL DIE ('BAD BOARD LINE')
  100 CONTINUE
      BOARD = LINE(1:32)
      RETURN
      END
C*********************************************************************
C*  PRSTRN -- THE TURN LINE,  TURN B  OR  TURN W.                    *
C*********************************************************************
      SUBROUTINE PRSTRN (LINE)
      INCLUDE 'CHKCOM.INC'
      CHARACTER*(*) LINE
C
      IF (LINE .NE. 'TURN B' .AND. LINE .NE. 'TURN W')
     *   CALL DIE ('BAD TURN LINE')
      TURN = LINE(6:6)
      RETURN
      END
C*********************************************************************
C*  PRSQT -- THE QUIET LINE,  QUIET <N>,  N FROM 0 TO MAXQ.          *
C*********************************************************************
      SUBROUTINE PRSQT (LINE)
      INCLUDE 'CHKCOM.INC'
      CHARACTER*(*) LINE
      INTEGER LENTRM, CTOI
C
      IF (LENTRM(LINE) .LT. 7 .OR. LINE(1:6) .NE. 'QUIET ')
     *   CALL DIE ('BAD QUIET LINE')
      QUIET = CTOI (LINE(7:))
      IF (QUIET .LT. 0 .OR. QUIET .GT. MAXQ) CALL DIE ('BAD QUIET LINE')
      RETURN
      END
C*********************************************************************
C*  PRSMOV -- A TYPED MOVE AS A PATH OF SQUARES:  11-15 (QUIET,      *
C*            EXACTLY TWO SQUARES) OR 1X10X19 (A JUMP CHAIN).  ISJ   *
C*            SAYS WHICH FORM.  ONLY THE FORM IS CHECKED HERE;       *
C*            VALMOV DECIDES WHETHER THE MOVE IS LEGAL.              *
C*********************************************************************
      SUBROUTINE PRSMOV (S, PTH, N, ISJ)
      INCLUDE 'CHKCOM.INC'
      CHARACTER*(*) S
      INTEGER PTH(MAXP), N
      LOGICAL ISJ
      CHARACTER*1 CH
      INTEGER I, VAL, DIG, LENTRM
      LOGICAL INNUM, DASH, XSEP
C
      N     = 0
      VAL   = 0
      INNUM = .FALSE.
      DASH  = .FALSE.
      XSEP  = .FALSE.
      DO 100 I = 1, LENTRM (S)
         CH  = S(I:I)
         DIG = INDEX ('0123456789', CH) - 1
         IF (DIG .GE. 0) THEN
            VAL = 10*VAL + DIG
            IF (VAL .GT. 32) CALL DIE (ILLEG)
            INNUM = .TRUE.
         ELSE IF (CH .EQ. '-' .OR. CH .EQ. 'X') THEN
            IF (.NOT. INNUM) CALL DIE (ILLEG)
            CALL PUSHSQ (PTH, N, VAL)
            VAL   = 0
            INNUM = .FALSE.
            IF (CH .EQ. '-') THEN
               DASH = .TRUE.
            ELSE
               XSEP = .TRUE.
            END IF
         ELSE
            CALL DIE (ILLEG)
         END IF
  100 CONTINUE
      IF (.NOT. INNUM) CALL DIE (ILLEG)
      CALL PUSHSQ (PTH, N, VAL)
C
C  ONE KIND OF SEPARATOR, NOT BOTH AND NOT NEITHER;  A QUIET MOVE
C  IS TWO SQUARES.
C
      IF (DASH .EQV. XSEP) CALL DIE (ILLEG)
      IF (DASH .AND. N .NE. 2) CALL DIE (ILLEG)
      ISJ = XSEP
      RETURN
      END
C*********************************************************************
C*  PUSHSQ -- ADD SQUARE VAL TO THE TYPED PATH.  IT MUST BE 1-32,    *
C*            AND THE PATH MAY HOLD NO MORE THAN MAXP SQUARES.       *
C*********************************************************************
      SUBROUTINE PUSHSQ (PTH, N, VAL)
      INCLUDE 'CHKCOM.INC'
      INTEGER PTH(MAXP), N, VAL
C
      IF (VAL .LT. 1 .OR. VAL .GT. 32) CALL DIE (ILLEG)
      IF (N .GE. MAXP) CALL DIE (ILLEG)
      N = N + 1
      PTH(N) = VAL
      RETURN
      END
C*********************************************************************
C*  WRSTAT -- WRITE THE STATE BLOCK.                                 *
C*********************************************************************
      SUBROUTINE WRSTAT
      INCLUDE 'CHKCOM.INC'
      CHARACTER*12 NUM
      INTEGER LN
C
      CALL PUT ('STATE 3')
      CALL PUT (BOARD)
      CALL PUT ('TURN '//TURN)
      CALL ITOA (QUIET, NUM, LN)
      CALL PUT ('QUIET '//NUM(1:LN))
      RETURN
      END
C*********************************************************************
C*  WRDISP -- WRITE THE DISPLAY BLOCK:  THE BOARD AS A LINE PRINTER  *
C*            DRAWS IT, ONE LINE OF FOUR-CHARACTER CELLS PER ROW.    *
C*********************************************************************
      SUBROUTINE WRDISP
      INCLUDE 'CHKCOM.INC'
      CHARACTER*32 ROW
      CHARACTER*4 CELL
      CHARACTER*1 CH
      INTEGER R, C, S, SQAT
C
      CALL PUT ('DISPLAY 8')
      DO 200 R = 1, 8
         ROW = ' '
         DO 100 C = 1, 8
            S = SQAT (R, C)
            IF (S .EQ. 0) THEN
               CELL = '::::'
            ELSE
               CH = BOARD(S:S)
               IF (CH .EQ. '.') THEN
                  WRITE (CELL,9000) S
               ELSE IF (CH .EQ. 'b') THEN
                  CELL = '   B'
               ELSE IF (CH .EQ. 'w') THEN
                  CELL = '   W'
               ELSE IF (CH .EQ. 'B') THEN
                  CELL = '  KB'
               ELSE
                  CELL = '  KW'
               END IF
            END IF
            ROW(4*C-3:4*C) = CELL
  100    CONTINUE
         CALL PUT (ROW)
  200 CONTINUE
      RETURN
 9000 FORMAT (I4)
      END
C*********************************************************************
C*  VALMOV -- A TYPED MOVE MUST BE EXACTLY ONE OF THE LEGAL MOVES.   *
C*            THE QUIET FORM WHILE A JUMP IS FORCED, THE JUMP FORM   *
C*            WHEN THERE IS NONE, AND THE FIRST PART OF A LONGER     *
C*            JUMP CHAIN EACH HAVE THEIR OWN ANSWER.                 *
C*********************************************************************
      SUBROUTINE VALMOV (B, SIDE, PTH, N, ISJ)
      INCLUDE 'CHKCOM.INC'
      CHARACTER*32 B
      CHARACTER*1 SIDE
      INTEGER PTH(MAXP), N
      LOGICAL ISJ
      INTEGER MSQ(MAXP,MAXM), MLEN(MAXM), NM, K, J
      LOGICAL JMPS, SAME
C
      CALL GENMV (B, SIDE, MSQ, MLEN, NM, JMPS)
      IF (JMPS .AND. .NOT. ISJ) CALL DIE
     *   ('CAPTURES ARE FORCED - USE THE 18X25 JUMP FORM')
      IF (ISJ .AND. .NOT. JMPS) CALL DIE
     *   ('NO JUMP AVAILABLE - USE THE 11-15 QUIET FORM')
C
C  THE WHOLE MOVE?
C
      DO 200 K = 1, NM
         IF (MLEN(K) .EQ. N) THEN
            SAME = .TRUE.
            DO 100 J = 1, N
               IF (MSQ(J,K) .NE. PTH(J)) SAME = .FALSE.
  100       CONTINUE
            IF (SAME) RETURN
         END IF
  200 CONTINUE
C
C  THE FIRST PART OF A LONGER JUMP CHAIN?
C
      IF (ISJ) THEN
         DO 400 K = 1, NM
            IF (MLEN(K) .GT. N) THEN
               SAME = .TRUE.
               DO 300 J = 1, N
                  IF (MSQ(J,K) .NE. PTH(J)) SAME = .FALSE.
  300          CONTINUE
               IF (SAME) CALL DIE ('MUST COMPLETE THE FULL JUMP '//
     *                             'SEQUENCE')
            END IF
  400    CONTINUE
      END IF
      CALL DIE (ILLEG)
      END
C*********************************************************************
C*  SEARCH -- THE ENGINE'S MOVE FOR SIDE IN POSITION B:  DEPTH-PLY   *
C*            MINIMAX WITH ALPHA-BETA, SCORED FROM BLACK'S SIDE.     *
C*            BLACK TAKES THE HIGHEST SCORE, WHITE THE LOWEST;  A    *
C*            TIE GOES TO THE MOVE GENERATED FIRST.  PTH AND N GET   *
C*            THE MOVE CHOSEN.                                       *
C*                                                                   *
C*            FORTRAN 77 HAS NO RECURSION, SO THE SEARCH KEEPS ITS   *
C*            OWN STACK.  LEVEL 1 IS POSITION B;  LEVEL L+1 IS THE   *
C*            POSITION AFTER MOVE KM(L) OF LEVEL L.  EACH LEVEL      *
C*            HOLDS ITS POSITION BRD, THE SIDE TO MOVE SD, ITS MOVE  *
C*            LIST MSQ, MLEN AND NM, THE MOVE BEING TRIED KM, THE    *
C*            WINDOW ALF AND BET, AND THE BEST SCORE SO FAR V.  A    *
C*            LEVEL WITH NO MOVES SCORES A LOSS FOR THE SIDE TO      *
C*            MOVE (WINVAL LESS THE PLIES TO IT), AND LEVEL          *
C*            DEPTH+1 IS SCORED BY EVAL;  EITHER SCORE, OR A         *
C*            LEVEL'S BEST WHEN ITS MOVES ARE DONE OR CUT OFF, IS    *
C*            HANDED BACK TO THE LEVEL ABOVE.  AT LEVEL 1 PICK       *
C*            KEEPS WHICH MOVE GAVE THE BEST SCORE.  THE POSITION    *
C*            SEARCHED ALWAYS HAS A MOVE:  THE MAIN PROGRAM HAS      *
C*            ALREADY STOPPED A GAME THAT IS OVER.                   *
C*********************************************************************
      SUBROUTINE SEARCH (B, SIDE, PTH, N)
      INCLUDE 'CHKCOM.INC'
      CHARACTER*32 B
      CHARACTER*1 SIDE
      INTEGER PTH(MAXP), N
      CHARACTER*32 BRD(NLEVEL)
      CHARACTER*1 SD(NLEVEL)
      INTEGER MSQ(MAXP,MAXM,NLEVEL), MLEN(MAXM,NLEVEL), NM(NLEVEL)
      INTEGER KM(NLEVEL), ALF(NLEVEL), BET(NLEVEL), V(NLEVEL)
      INTEGER L, J, VAL, PICK, EVAL
      LOGICAL JMPS, CAP, CRN
      SAVE BRD, SD, MSQ, MLEN, NM, KM, ALF, BET, V
C
      L      = 1
      BRD(1) = B
      SD(1)  = SIDE
      ALF(1) = -INF
      BET(1) = INF
      PICK   = 1
C
C  A NEW LEVEL:  ITS MOVES, AND A SCORE AT ONCE IF IT HAS NONE OR
C  IS AS DEEP AS THE SEARCH GOES.
C
  100 CALL GENMV (BRD(L), SD(L), MSQ(1,1,L), MLEN(1,L), NM(L), JMPS)
      IF (NM(L) .EQ. 0) THEN
         VAL = WINVAL - (L - 1)
         IF (SD(L) .EQ. 'B') VAL = -VAL
         GO TO 300
      END IF
      IF (L .GT. DEPTH) THEN
         VAL = EVAL (BRD(L))
         GO TO 300
      END IF
      IF (SD(L) .EQ. 'B') THEN
         V(L) = -INF
      ELSE
         V(L) = INF
      END IF
      KM(L) = 0
C
C  THE NEXT MOVE AT LEVEL L:  DOWN A LEVEL INTO THE POSITION IT
C  LEAVES.  WHEN THE MOVES ARE DONE, THE LEVEL IS WORTH ITS BEST.
C
  200 KM(L) = KM(L) + 1
      IF (KM(L) .GT. NM(L)) THEN
         VAL = V(L)
         GO TO 300
      END IF
      CALL APLMOV (BRD(L), MSQ(1,KM(L),L), MLEN(KM(L),L), BRD(L+1),
     *             CAP, CRN)
      IF (SD(L) .EQ. 'B') THEN
         SD(L+1) = 'W'
      ELSE
         SD(L+1) = 'B'
      END IF
      ALF(L+1) = ALF(L)
      BET(L+1) = BET(L)
      L = L + 1
      GO TO 100
C
C  LEVEL L IS WORTH VAL.  BACK UP A LEVEL AND TAKE IT INTO ACCOUNT;
C  A WINDOW THAT HAS CLOSED CUTS THAT LEVEL OFF.
C
  300 IF (L .EQ. 1) GO TO 400
      L = L - 1
      IF (SD(L) .EQ. 'B') THEN
         IF (VAL .GT. V(L)) THEN
            V(L) = VAL
            IF (L .EQ. 1) PICK = KM(1)
         END IF
         IF (V(L) .GT. ALF(L)) ALF(L) = V(L)
      ELSE
         IF (VAL .LT. V(L)) THEN
            V(L) = VAL
            IF (L .EQ. 1) PICK = KM(1)
         END IF
         IF (V(L) .LT. BET(L)) BET(L) = V(L)
      END IF
      IF (ALF(L) .GE. BET(L)) THEN
         VAL = V(L)
         GO TO 300
      END IF
      GO TO 200
C
C  THE SEARCH IS BACK AT LEVEL 1:  THE MOVE IS THE ONE PICKED.
C
  400 N = MLEN(PICK,1)
      DO 500 J = 1, N
         PTH(J) = MSQ(J,PICK,1)
  500 CONTINUE
      RETURN
      END
C*********************************************************************
C*  EVAL -- MATERIAL AND ADVANCEMENT OF POSITION B, FROM BLACK'S     *
C*          SIDE:  A MAN 100 AND 2 FOR EACH ROW IT HAS ADVANCED, A   *
C*          KING 150.                                                *
C*********************************************************************
      INTEGER FUNCTION EVAL (B)
      CHARACTER*32 B
      INTEGER MANVAL, KNGVAL, ADVVAL
      PARAMETER (MANVAL=100, KNGVAL=150, ADVVAL=2)
      INTEGER S, R, ROWOF
C
      EVAL = 0
      DO 100 S = 1, 32
         R = ROWOF (S)
         IF (B(S:S) .EQ. 'b') THEN
            EVAL = EVAL + MANVAL + ADVVAL*(R - 1)
         ELSE IF (B(S:S) .EQ. 'B') THEN
            EVAL = EVAL + KNGVAL
         ELSE IF (B(S:S) .EQ. 'w') THEN
            EVAL = EVAL - MANVAL - ADVVAL*(8 - R)
         ELSE IF (B(S:S) .EQ. 'W') THEN
            EVAL = EVAL - KNGVAL
         END IF
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  OUTCOM -- WHERE THE GAME STANDS FOR SIDE T TO MOVE IN POSITION   *
C*            B AFTER Q QUIET PLIES:  B OR W THE WINNER (THE SIDE TO *
C*            MOVE WITH NO PIECES OR NO MOVES LOSES), D DRAWN        *
C*            (DRWLIM QUIET PLIES), P STILL PLAYING.                 *
C*********************************************************************
      CHARACTER*1 FUNCTION OUTCOM (B, T, Q)
      INCLUDE 'CHKCOM.INC'
      CHARACTER*32 B
      CHARACTER*1 T, OTHER
      INTEGER Q
      INTEGER MSQ(MAXP,MAXM), MLEN(MAXM), NM
      LOGICAL JMPS
C
      CALL GENMV (B, T, MSQ, MLEN, NM, JMPS)
      IF (NM .EQ. 0) THEN
         OUTCOM = OTHER (T)
      ELSE IF (Q .GE. DRWLIM) THEN
         OUTCOM = 'D'
      ELSE
         OUTCOM = 'P'
      END IF
      RETURN
      END
C*********************************************************************
C*  GENMV -- THE LEGAL MOVES OF SIDE IN POSITION B, IN THE FIXED     *
C*           ORDER (SQUARES ASCENDING, DIRECTIONS NW NE SW SE):  THE *
C*           JUMPS IF THERE ARE ANY, ONLY THEN THE QUIET MOVES.      *
C*           MOVE K IS MSQ(1..MLEN(K),K);  NM COUNTS THEM;  JMPS     *
C*           SAYS THEY ARE JUMPS.                                    *
C*********************************************************************
      SUBROUTINE GENMV (B, SIDE, MSQ, MLEN, NM, JMPS)
      INCLUDE 'CHKCOM.INC'
      CHARACTER*32 B
      CHARACTER*1 SIDE
      INTEGER MSQ(MAXP,MAXM), MLEN(MAXM), NM
      LOGICAL JMPS
      INTEGER S, D, T, PTH(2), STEPSQ
      LOGICAL OWNS, DIROK
C
      NM = 0
      DO 100 S = 1, 32
         IF (OWNS (SIDE, B(S:S))) CALL JMPGEN (B, S, MSQ, MLEN, NM)
  100 CONTINUE
      JMPS = NM .GT. 0
      IF (JMPS) RETURN
      DO 300 S = 1, 32
         IF (.NOT. OWNS (SIDE, B(S:S))) GO TO 300
         DO 200 D = 1, 4
            IF (.NOT. DIROK (B(S:S), D)) GO TO 200
            T = STEPSQ (S, D, 1)
            IF (T .LE. 0) GO TO 200
            IF (B(T:T) .NE. '.') GO TO 200
            PTH(1) = S
            PTH(2) = T
            CALL RECMV (PTH, 2, MSQ, MLEN, NM)
  200    CONTINUE
  300 CONTINUE
      RETURN
      END
C*********************************************************************
C*  JMPGEN -- EVERY JUMP CHAIN OF THE PIECE ON SQUARE S, ADDED TO    *
C*            THE MOVE LIST.  A CHAIN GOES ON WHILE THE PIECE CAN    *
C*            JUMP AGAIN, AND ENDS WHEN IT CANNOT OR WHEN A MAN IS   *
C*            CROWNED.  EACH CHAIN THAT ENDS IS ONE MOVE.            *
C*                                                                   *
C*            A DEPTH-FIRST WALK WITH ITS OWN STACK:  LEVEL N IS THE *
C*            PIECE STANDING ON PTH(N) AFTER N-1 JUMPS, ON BOARD     *
C*            WB(N) (ITS START SQUARE AND THE PIECES JUMPED SO FAR   *
C*            EMPTIED), TRYING DIRECTION DR(N);  EXT(N) SAYS SOME    *
C*            DIRECTION WENT ON FROM IT.                             *
C*********************************************************************
      SUBROUTINE JMPGEN (B, S, MSQ, MLEN, NM)
      INCLUDE 'CHKCOM.INC'
      CHARACTER*32 B
      INTEGER S, MSQ(MAXP,MAXM), MLEN(MAXM), NM
      CHARACTER*32 WB(MAXP)
      CHARACTER*1 PIECE
      INTEGER PTH(MAXP), DR(MAXP), N, MID, LAND, STEPSQ
      LOGICAL EXT(MAXP), DIROK, ENEMY, CROWNS
      SAVE WB, PTH, DR, EXT
C
      PIECE    = B(S:S)
      N        = 1
      PTH(1)   = S
      WB(1)    = B
      WB(1)(S:S) = '.'
      DR(1)    = 0
      EXT(1)   = .FALSE.
C
C  THE NEXT DIRECTION FROM PTH(N).  A JUMP OVER AN ENEMY PIECE TO
C  AN EMPTY SQUARE GOES DOWN A LEVEL, UNLESS IT CROWNS A MAN.
C
  100 DR(N) = DR(N) + 1
      IF (DR(N) .GT. 4) GO TO 200
      IF (.NOT. DIROK (PIECE, DR(N))) GO TO 100
      MID  = STEPSQ (PTH(N), DR(N), 1)
      LAND = STEPSQ (PTH(N), DR(N), 2)
      IF (MID .LE. 0 .OR. LAND .LE. 0) GO TO 100
      IF (.NOT. ENEMY (PIECE, WB(N)(MID:MID))) GO TO 100
      IF (WB(N)(LAND:LAND) .NE. '.') GO TO 100
      IF (N .GE. MAXP) GO TO 100
      EXT(N)   = .TRUE.
      PTH(N+1) = LAND
      IF (CROWNS (PIECE, LAND)) THEN
         CALL RECMV (PTH, N+1, MSQ, MLEN, NM)
         GO TO 100
      END IF
      WB(N+1) = WB(N)
      WB(N+1)(MID:MID) = '.'
      N      = N + 1
      DR(N)  = 0
      EXT(N) = .FALSE.
      GO TO 100
C
C  LEVEL N HAS NO DIRECTION LEFT.  IF NOTHING WENT ON FROM IT, THE
C  CHAIN ENDS HERE (AFTER ONE JUMP AT LEAST).  BACK UP A LEVEL.
C
  200 IF (.NOT. EXT(N) .AND. N .GE. 2)
     *   CALL RECMV (PTH, N, MSQ, MLEN, NM)
      IF (N .EQ. 1) RETURN
      N = N - 1
      GO TO 100
      END
C*********************************************************************
C*  RECMV -- ADD THE N-SQUARE PATH PTH TO THE MOVE LIST.  A LIST     *
C*           ALREADY HOLDING MAXM MOVES TAKES NO MORE.               *
C*********************************************************************
      SUBROUTINE RECMV (PTH, N, MSQ, MLEN, NM)
      INCLUDE 'CHKCOM.INC'
      INTEGER N, PTH(N), MSQ(MAXP,MAXM), MLEN(MAXM), NM, J
C
      IF (NM .GE. MAXM) RETURN
      NM = NM + 1
      DO 100 J = 1, N
         MSQ(J,NM) = PTH(J)
  100 CONTINUE
      MLEN(NM) = N
      RETURN
      END
C*********************************************************************
C*  APLMOV -- PLAY THE N-SQUARE MOVE PTH ON POSITION B, GIVING NB.   *
C*            EVERY TWO-ROW STEP TAKES THE PIECE JUMPED.  CAP SAYS A *
C*            PIECE WAS TAKEN, CRN THAT A MAN WAS CROWNED.           *
C*********************************************************************
      SUBROUTINE APLMOV (B, PTH, N, NB, CAP, CRN)
      CHARACTER*32 B, NB
      INTEGER N, PTH(N)
      LOGICAL CAP, CRN
      CHARACTER*1 PIECE
      INTEGER K, R1, R2, MID, ROWOF, COLOF, SQAT
      LOGICAL CROWNS
C
      NB    = B
      PIECE = B(PTH(1):PTH(1))
      NB(PTH(1):PTH(1)) = '.'
      CAP = .FALSE.
      DO 100 K = 2, N
         R1 = ROWOF (PTH(K-1))
         R2 = ROWOF (PTH(K))
         IF (ABS (R2 - R1) .EQ. 2) THEN
            MID = SQAT ((R1 + R2)/2,
     *                  (COLOF (PTH(K-1)) + COLOF (PTH(K)))/2)
            NB(MID:MID) = '.'
            CAP = .TRUE.
         END IF
  100 CONTINUE
      CRN = CROWNS (PIECE, PTH(N))
      IF (CRN .AND. PIECE .EQ. 'b') PIECE = 'B'
      IF (CRN .AND. PIECE .EQ. 'w') PIECE = 'W'
      NB(PTH(N):PTH(N)) = PIECE
      RETURN
      END
C*********************************************************************
C*  ROWOF -- THE ROW (1-8) OF SQUARE S.                              *
C*********************************************************************
      INTEGER FUNCTION ROWOF (S)
      INTEGER S
C
      ROWOF = (S - 1)/4 + 1
      RETURN
      END
C*********************************************************************
C*  COLOF -- THE COLUMN (1-8) OF SQUARE S.  ON AN ODD ROW THE DARK   *
C*           SQUARES ARE THE EVEN COLUMNS, ON AN EVEN ROW THE ODD.   *
C*********************************************************************
      INTEGER FUNCTION COLOF (S)
      INTEGER S, I, ROWOF
C
      I = MOD (S - 1, 4)
      IF (MOD (ROWOF (S), 2) .EQ. 1) THEN
         COLOF = 2*I + 2
      ELSE
         COLOF = 2*I + 1
      END IF
      RETURN
      END
C*********************************************************************
C*  SQAT -- THE SQUARE AT ROW R, COLUMN C, OR 0 FOR A LIGHT SQUARE   *
C*          OR ONE OFF THE BOARD.                                    *
C*********************************************************************
      INTEGER FUNCTION SQAT (R, C)
      INTEGER R, C
C
      SQAT = 0
      IF (R .LT. 1 .OR. R .GT. 8 .OR. C .LT. 1 .OR. C .GT. 8) RETURN
      IF (MOD (R, 2) .EQ. 1) THEN
         IF (MOD (C, 2) .NE. 0) RETURN
         SQAT = (R - 1)*4 + (C - 2)/2 + 1
      ELSE
         IF (MOD (C, 2) .NE. 1) RETURN
         SQAT = (R - 1)*4 + (C - 1)/2 + 1
      END IF
      RETURN
      END
C*********************************************************************
C*  STEPSQ -- THE SQUARE K STEPS FROM S IN DIRECTION D (1 FOR THE    *
C*            NEXT SQUARE, 2 FOR A JUMP'S LANDING), OR 0 OFF THE     *
C*            BOARD.                                                 *
C*********************************************************************
      INTEGER FUNCTION STEPSQ (S, D, K)
      INCLUDE 'CHKCOM.INC'
      INTEGER S, D, K, ROWOF, COLOF, SQAT
C
      STEPSQ = SQAT (ROWOF (S) + K*DIRR(D), COLOF (S) + K*DIRC(D))
      RETURN
      END
C*********************************************************************
C*  OWNS -- .TRUE. WHEN CH IS ONE OF SIDE'S PIECES.                  *
C*********************************************************************
      LOGICAL FUNCTION OWNS (SIDE, CH)
      CHARACTER*1 SIDE, CH
C
      IF (SIDE .EQ. 'B') THEN
         OWNS = CH .EQ. 'b' .OR. CH .EQ. 'B'
      ELSE
         OWNS = CH .EQ. 'w' .OR. CH .EQ. 'W'
      END IF
      RETURN
      END
C*********************************************************************
C*  ENEMY -- .TRUE. WHEN CH IS A PIECE OF THE OTHER SIDE FROM PIECE. *
C*********************************************************************
      LOGICAL FUNCTION ENEMY (PIECE, CH)
      CHARACTER*1 PIECE, CH
C
      IF (PIECE .EQ. 'b' .OR. PIECE .EQ. 'B') THEN
         ENEMY = CH .EQ. 'w' .OR. CH .EQ. 'W'
      ELSE
         ENEMY = CH .EQ. 'b' .OR. CH .EQ. 'B'
      END IF
      RETURN
      END
C*********************************************************************
C*  DIROK -- .TRUE. WHEN PIECE MAY MOVE IN DIRECTION D.  MEN MOVE    *
C*           FORWARD ONLY, BLACK DOWN THE BOARD AND WHITE UP;  KINGS *
C*           ANY DIAGONAL.                                           *
C*********************************************************************
      LOGICAL FUNCTION DIROK (PIECE, D)
      INCLUDE 'CHKCOM.INC'
      CHARACTER*1 PIECE
      INTEGER D
C
      IF (PIECE .EQ. 'b') THEN
         DIROK = DIRR(D) .EQ. 1
      ELSE IF (PIECE .EQ. 'w') THEN
         DIROK = DIRR(D) .EQ. -1
      ELSE
         DIROK = .TRUE.
      END IF
      RETURN
      END
C*********************************************************************
C*  CROWNS -- .TRUE. WHEN PIECE IS A MAN THAT IS CROWNED ON SQUARE S *
C*            (BLACK ON ROW 8, WHITE ON ROW 1).                      *
C*********************************************************************
      LOGICAL FUNCTION CROWNS (PIECE, S)
      CHARACTER*1 PIECE
      INTEGER S, ROWOF
C
      CROWNS = (PIECE .EQ. 'b' .AND. ROWOF (S) .EQ. 8) .OR.
     *         (PIECE .EQ. 'w' .AND. ROWOF (S) .EQ. 1)
      RETURN
      END
C*********************************************************************
C*  OTHER -- THE OTHER SIDE FROM T.                                  *
C*********************************************************************
      CHARACTER*1 FUNCTION OTHER (T)
      CHARACTER*1 T
C
      IF (T .EQ. 'B') THEN
         OTHER = 'W'
      ELSE
         OTHER = 'B'
      END IF
      RETURN
      END
C*********************************************************************
C*  CKDATA -- BLOCK DATA.  THE DIRECTION TABLE /CKDIR/:  NW, NE,     *
C*            SW, SE, AS ROW AND COLUMN STEPS (ROWS GROW DOWN THE    *
C*            BOARD).                                                *
C*********************************************************************
      BLOCK DATA CKDATA
      INCLUDE 'CHKCOM.INC'
      DATA DIRR / -1, -1,  1,  1 /
      DATA DIRC / -1,  1, -1,  1 /
      END
