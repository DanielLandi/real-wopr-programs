C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = FMAZE                                         *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. GAME LIBRARY -- FALKEN'S MAZE        *
C*                                                                   *
C*  FUNCTION         = PLAYS ONE TURN OF FALKEN'S MAZE.  READS ONE   *
C*                     WOPR/1 REQUEST FRAME, WRITES ONE RESPONSE     *
C*                     FRAME, AND STOPS.  NO NETWORK, NO FILES,      *
C*                     NOTHING KEPT BETWEEN CALLS:  THE GAME TRAVELS *
C*                     IN THE STATE BLOCK.  THE SAME STATE AND INPUT *
C*                     ALWAYS GIVE THE SAME RESPONSE, BYTE FOR BYTE. *
C*                                                                   *
C*  INTERPRETATION   = THE FILM ONLY NAMES THIS GAME.  HERE IT IS A  *
C*                     ONE-PLAYER TEXT MAZE CRAWL IN THE TRADITION   *
C*                     OF THE EARLY-80S MICRO GAMES:  A 12 BY 12     *
C*                     PERFECT MAZE (ONE PATH BETWEEN ANY TWO        *
C*                     CELLS), WALKED A CELL AT A TIME, WITH A MAP   *
C*                     OF ONLY WHAT HAS BEEN SEEN (THE FOG OF WAR).  *
C*                                                                   *
C*  INPUT            = UNIT 5.  WOPR/1 FALKENS-MAZE NEW|MOVE|QUERY   *
C*                              STATE <N>, THEN N STATE LINES        *
C*                              INPUT <MOVE>         (OPTIONAL)      *
C*                              END                                  *
C*                     NEW    THE PLAYER IN THE ENTRANCE (1,1), THE  *
C*                            EXIT AT (12,12), NO MOVES.  STATE 0.   *
C*                     MOVE   N, S, E, W, NORTH, SOUTH, EAST OR WEST *
C*                            WALKS ONE CELL.  A WALL REFUSES,       *
C*                            POLITELY, AND COSTS NO MOVE.  LOOK     *
C*                            DESCRIBES THE CELL AGAIN.  MAP DRAWS   *
C*                            THE CELLS EXPLORED AND NOTHING ELSE.   *
C*                            WITHOUT AN INPUT LINE THE ENGINE WALKS *
C*                            ONE STEP OF THE SHORTEST PATH TO THE   *
C*                            EXIT (SELF-PLAY).  THE MOVE IS TAKEN   *
C*                            AS TYPED, NOT FOLDED TO CAPITALS:  A   *
C*                            LOWER-CASE  E  IS AN INVALID MOVE.     *
C*                     QUERY  WRITES STATE AND THE CELL'S            *
C*                            DESCRIPTION;  CHANGES NOTHING.         *
C*                                                                   *
C*  OUTPUT           = UNIT 6.  HEADER, STATE, DISPLAY, STATUS,      *
C*                     RESULT WHEN THE GAME IS OVER, END.            *
C*                     REACHING THE EXIT IS STATUS WIN WITH  RESULT  *
C*                     ESCAPED IN <N> MOVES.  THERE IS NO LOSING:  A *
C*                     MAZE IS A PUZZLE, NOT AN OPPONENT.  A DISPLAY *
C*                     LINE IS UPPER CASE AND AT MOST 60 CHARACTERS  *
C*                     (THE TELETYPE'S CONTRACT).                    *
C*                                                                   *
C*  STATE BLOCK      = FIFTEEN LINES, OPAQUE OUTSIDE THIS GAME:      *
C*                     SEED <N>          THE MAZE'S SEED, 1 TO       *
C*                                       2147483647                  *
C*                     POS <ROW> <COL>   THE PLAYER'S CELL;  ROW 1   *
C*                                       IS THE NORTH EDGE           *
C*                     MOVES <N>         SUCCESSFUL MOVES SO FAR     *
C*                     <12 LINES>        THE CELLS VISITED, 12       *
C*                                       CHARACTERS OF 0 OR 1 EACH   *
C*                     EVERY NUMBER IS UNSIGNED WITH NOTHING AFTER   *
C*                     IT.  SEED AND MOVES MAY HAVE TEN DIGITS       *
C*                     (CTOI10), THE ROW AND COLUMN NINE (CTOI).     *
C*                     THE PLAYER'S CELL MUST BE ONE VISITED.  A     *
C*                     WALK PAST 2147483647 MOVES IS NOT GUARDED.    *
C*                                                                   *
C*  THE MAZE         = CARVED AFRESH ON EVERY CALL BY A DEPTH-FIRST  *
C*                     BACKTRACKER WITH AN EXPLICIT STACK (NO        *
C*                     ROUTINE CALLS ITSELF), TRYING ITS NEIGHBOURS  *
C*                     IN THE ORDER NORTH, SOUTH, EAST, WEST AND     *
C*                     CHOOSING AMONG THEM WITH LEHMER'S GENERATOR   *
C*                     (LCGNXT IN WOPRLIB) STARTED FROM SEED.        *
C*                     THE WOPR/1 HEADER TAKES NO ARGUMENTS AND NEW  *
C*                     READS NO INPUT, SO EVERY NEW GAME DEALS THE   *
C*                     SAME MAZE, SEED 1983:  A DELIBERATE CHOICE,   *
C*                     SINCE VARIETY WOULD NEED A CHANGE TO THE WIRE *
C*                     FORMAT.                                       *
C*                     SEED 2147483647, THE GENERATOR'S MODULUS, HAS *
C*                     ALWAYS BEEN ACCEPTED.  THE GENERATOR STANDS   *
C*                     STILL THERE, AND THE BACKTRACKER STILL CARVES *
C*                     A PERFECT MAZE FROM IT.                       *
C*                                                                   *
C*  SELF-PLAY        = A BREADTH-FIRST SEARCH OUT FROM THE EXIT      *
C*                     GIVES EVERY CELL ITS DISTANCE.  THE ENGINE'S  *
C*                     STEP IS THE FIRST OPEN DIRECTION, IN THE      *
C*                     ORDER NORTH, SOUTH, EAST, WEST, THAT LEADS    *
C*                     ONE CELL NEARER.  IN A PERFECT MAZE THE PATH  *
C*                     IS UNIQUE.                                    *
C*                                                                   *
C*  PERIOD           = FORTRAN 77 AS VS FORTRAN TOOK IT, WITH        *
C*                     INCLUDE AND THE MIL-STD-1753 BIT FUNCTIONS    *
C*                     IOR AND IAND FOR THE PASSAGE MASKS.  NO       *
C*                     LIBRARY BUT WOPRLIB, NO CLOCK.  SCHRAGE'S     *
C*                     METHOD KEEPS EVERY STEP OF THE GENERATOR      *
C*                     INSIDE A FULLWORD, AS PERIOD CODE HAD TO.     *
C*                     THE MEMORY BUDGET IS IN THE MANIFEST;         *
C*                     PACK.MD HAS THE WIRE FORMAT.                  *
C*                                                                   *
C*  EXIT, NORMAL     = STOP                                          *
C*  EXIT, ERROR      = STOP 1, AFTER AN ERROR FRAME (DIE IN WOPRLIB) *
C*                                                                   *
C*  COPY MEMBERS     = MAZCOM  THE GAME'S STATE AND ITS DISPLAY      *
C*                     MAZDIR  THE COMPASS:  THE DIRECTION TABLES    *
C*                                                                   *
C*  ROUTINES         = THE FRAME    RDSTAT PRSNUM PRSPOS PRSVIS      *
C*                                  RDMOVE WRSTAT WRDISP             *
C*                     THE GAME     NEWGAM GENMAZ WELCOM WALK SOLVE  *
C*                                  ROOM MAP DIRNUM                  *
C*                     SERVICE      ATEXIT ISOPEN SEEN SHOW CTOI10   *
C*                     THE TABLES   MZDATA, BLOCK DATA FOR MAZDIR    *
C*                     WOPRLIB      SETID RDLINE PRSHDR PRSCNT       *
C*                                  PUTHDR PUT DIE NXTTOK CTOI ITOA  *
C*                                  LENTRM LCGNXT                    *
C*                                                                   *
C*********************************************************************
      PROGRAM FMAZE
      INCLUDE 'MAZCOM.INC'
      CHARACTER*1024 LINE
      CHARACTER*64 MOVE
      CHARACTER*8 CMD
      CHARACTER*12 NUM
      LOGICAL HASINP, ATEXIT
      INTEGER NSTATE, K, LN, PRSCNT, SOLVE, DIRNUM
C
      CALL SETID ('falkens-maze')
      ND = 0
C
C  REQUEST HEADER
C
      CALL RDLINE (LINE)
      CALL PRSHDR (LINE, CMD)
C
C  STATE BLOCK.  THE MAZE ITSELF IS NOT IN IT:  IT IS CARVED AGAIN
C  FROM THE SEED.
C
      CALL RDLINE (LINE)
      NSTATE = PRSCNT (LINE)
      IF (CMD .EQ. 'NEW') THEN
         IF (NSTATE .NE. 0) CALL DIE ('STATE MUST BE EMPTY FOR NEW')
         CALL NEWGAM
      ELSE
         IF (NSTATE .NE. NSTLIN) CALL DIE ('BAD STATE BLOCK')
         CALL RDSTAT
      END IF
      CALL GENMAZ
C
C  OPTIONAL INPUT LINE, THEN END
C
      CALL RDMOVE (MOVE, HASINP)
C
C  THE TURN.  QUERY CHANGES NOTHING.
C
      IF (CMD .EQ. 'NEW') THEN
         CALL WELCOM
      ELSE IF (CMD .EQ. 'QUERY') THEN
         IF (ATEXIT ()) THEN
            CALL SHOW ('YOU STAND OUTSIDE THE MAZE.')
         ELSE
            CALL ROOM
         END IF
      ELSE
         IF (ATEXIT ()) CALL DIE ('GAME ALREADY OVER')
         IF (.NOT. HASINP) THEN
            K = SOLVE ()
            CALL WALK (K)
         ELSE IF (MOVE .EQ. 'LOOK') THEN
            CALL ROOM
         ELSE IF (MOVE .EQ. 'MAP') THEN
            CALL MAP
         ELSE
            K = DIRNUM (MOVE)
            IF (K .EQ. 0) CALL DIE ('INVALID MOVE')
            CALL WALK (K)
         END IF
      END IF
C
C  RESPONSE FRAME
C
      CALL PUTHDR
      CALL WRSTAT
      CALL WRDISP
      IF (ATEXIT ()) THEN
         CALL PUT ('STATUS WIN')
         CALL ITOA (MOVES, NUM, LN)
         CALL PUT ('RESULT ESCAPED IN '//NUM(1:LN)//' MOVES')
      ELSE
         CALL PUT ('STATUS PLAYING')
      END IF
      CALL PUT ('END')
      STOP
      END
C*********************************************************************
C*  RDSTAT -- READ THE FIFTEEN STATE LINES, STRICTLY:  ANY DAMAGE IS *
C*            BAD STATE.  THEY ARE CHECKED IN THE ORDER THEY COME.   *
C*********************************************************************
      SUBROUTINE RDSTAT
      INCLUDE 'MAZCOM.INC'
      CHARACTER*1024 LINE
      INTEGER R, PRSNUM
C
      CALL RDLINE (LINE)
      SEED = PRSNUM (LINE, 'SEED ')
      IF (SEED .EQ. 0) CALL DIE ('BAD STATE')
      CALL RDLINE (LINE)
      CALL PRSPOS (LINE)
      CALL RDLINE (LINE)
      MOVES = PRSNUM (LINE, 'MOVES ')
      DO 100 R = 1, NROW
         CALL RDLINE (LINE)
         CALL PRSVIS (LINE, R)
  100 CONTINUE
      IF (.NOT. VISIT(POSR,POSC)) CALL DIE ('BAD STATE')
      RETURN
      END
C*********************************************************************
C*  PRSNUM -- THE NUMBER ON A STATE LINE  <KEY><N>,  UP TO TEN       *
C*            DIGITS (CTOI10).  KEY CARRIES ITS OWN TRAILING BLANK,  *
C*            AS IN 'SEED '.                                         *
C*********************************************************************
      INTEGER FUNCTION PRSNUM (LINE, KEY)
      CHARACTER*(*) LINE, KEY
      INTEGER K, LENTRM, CTOI10
C
      K = LEN (KEY)
      IF (LENTRM(LINE) .LE. K .OR. LINE(1:K) .NE. KEY)
     *   CALL DIE ('BAD STATE')
      PRSNUM = CTOI10 (LINE(K+1:))
      IF (PRSNUM .LT. 0) CALL DIE ('BAD STATE')
      RETURN
      END
C*********************************************************************
C*  PRSPOS -- THE PLAYER'S CELL,  POS <ROW> <COL>:  TWO NUMBERS AND  *
C*            NOTHING AFTER THEM, INSIDE THE GRID.                   *
C*********************************************************************
      SUBROUTINE PRSPOS (LINE)
      INCLUDE 'MAZCOM.INC'
      CHARACTER*(*) LINE
      INTEGER IP, IB, IE, CTOI
C
      IF (LINE(1:4) .NE. 'POS ') CALL DIE ('BAD STATE')
      IP = 5
      CALL NXTTOK (LINE, IP, IB, IE)
      IF (IB .EQ. 0) CALL DIE ('BAD STATE')
      POSR = CTOI (LINE(IB:IE))
      CALL NXTTOK (LINE, IP, IB, IE)
      IF (IB .EQ. 0) CALL DIE ('BAD STATE')
      POSC = CTOI (LINE(IB:IE))
      CALL NXTTOK (LINE, IP, IB, IE)
      IF (IB .NE. 0) CALL DIE ('BAD STATE')
      IF (POSR .LT. 1 .OR. POSR .GT. NROW .OR.
     *    POSC .LT. 1 .OR. POSC .GT. NCOL) CALL DIE ('BAD STATE')
      RETURN
      END
C*********************************************************************
C*  PRSVIS -- ROW R OF THE VISITED MAP:  EXACTLY NCOL CHARACTERS,    *
C*            EACH 0 OR 1.                                           *
C*********************************************************************
      SUBROUTINE PRSVIS (LINE, R)
      INCLUDE 'MAZCOM.INC'
      CHARACTER*(*) LINE
      INTEGER R, C, LENTRM
C
      IF (LENTRM(LINE) .NE. NCOL) CALL DIE ('BAD STATE')
      DO 100 C = 1, NCOL
         IF (LINE(C:C) .EQ. '1') THEN
            VISIT(R,C) = .TRUE.
         ELSE IF (LINE(C:C) .EQ. '0') THEN
            VISIT(R,C) = .FALSE.
         ELSE
            CALL DIE ('BAD STATE')
         END IF
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  RDMOVE -- READ WHAT FOLLOWS THE STATE BLOCK:  AN OPTIONAL INPUT  *
C*            <MOVE> LINE, THEN END.  WOPRLIB'S RDINP, WITH THIS     *
C*            GAME'S OWN WORDS FOR AN EMPTY MOVE:  INVALID MOVE.     *
C*            MOVE GETS THE TEXT LEFT-JUSTIFIED (BLANK WHEN THERE IS *
C*            NONE);  HASINP SAYS WHETHER THE LINE WAS THERE.        *
C*********************************************************************
      SUBROUTINE RDMOVE (MOVE, HASINP)
      CHARACTER*(*) MOVE
      LOGICAL HASINP
      CHARACTER*1024 LINE
      INTEGER I, LENTRM
C
      MOVE   = ' '
      HASINP = .FALSE.
      CALL RDLINE (LINE)
      IF (LINE(1:6) .EQ. 'INPUT ') THEN
         IF (LENTRM(LINE) .LT. 7) CALL DIE ('INVALID MOVE')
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
C*  WRSTAT -- WRITE THE STATE BLOCK.                                 *
C*********************************************************************
      SUBROUTINE WRSTAT
      INCLUDE 'MAZCOM.INC'
      CHARACTER*12 NUM, NUM2
      CHARACTER*(NCOL) VROW
      INTEGER R, C, LN, LN2
C
      CALL ITOA (NSTLIN, NUM, LN)
      CALL PUT ('STATE '//NUM(1:LN))
      CALL ITOA (SEED, NUM, LN)
      CALL PUT ('SEED '//NUM(1:LN))
      CALL ITOA (POSR, NUM, LN)
      CALL ITOA (POSC, NUM2, LN2)
      CALL PUT ('POS '//NUM(1:LN)//' '//NUM2(1:LN2))
      CALL ITOA (MOVES, NUM, LN)
      CALL PUT ('MOVES '//NUM(1:LN))
      DO 200 R = 1, NROW
         DO 100 C = 1, NCOL
            IF (VISIT(R,C)) THEN
               VROW(C:C) = '1'
            ELSE
               VROW(C:C) = '0'
            END IF
  100    CONTINUE
         CALL PUT (VROW)
  200 CONTINUE
      RETURN
      END
C*********************************************************************
C*  WRDISP -- WRITE THE DISPLAY BLOCK HELD IN /MZCHR/, EACH LINE     *
C*            WITHOUT ITS TRAILING BLANKS.  A BLANK LINE GOES OUT    *
C*            EMPTY.                                                 *
C*********************************************************************
      SUBROUTINE WRDISP
      INCLUDE 'MAZCOM.INC'
      CHARACTER*12 NUM
      INTEGER I, L, LN, LENTRM
C
      CALL ITOA (ND, NUM, LN)
      CALL PUT ('DISPLAY '//NUM(1:LN))
      DO 100 I = 1, ND
         L = LENTRM (DISP(I))
         IF (L .EQ. 0) THEN
            WRITE (6,9000)
         ELSE
            CALL PUT (DISP(I)(1:L))
         END IF
  100 CONTINUE
 9000 FORMAT ()
      RETURN
      END
C*********************************************************************
C*  NEWGAM -- A NEW GAME:  THE FIXED SEED, THE PLAYER IN THE         *
C*            ENTRANCE, NO MOVES, ONLY THE ENTRANCE VISITED.         *
C*********************************************************************
      SUBROUTINE NEWGAM
      INCLUDE 'MAZCOM.INC'
      INTEGER R, C
C
      SEED  = FIXSED
      POSR  = 1
      POSC  = 1
      MOVES = 0
      DO 200 C = 1, NCOL
         DO 100 R = 1, NROW
            VISIT(R,C) = .FALSE.
  100    CONTINUE
  200 CONTINUE
      VISIT(1,1) = .TRUE.
      RETURN
      END
C*********************************************************************
C*  GENMAZ -- CARVE THE MAZE FROM SEED INTO PASS:  A DEPTH-FIRST     *
C*            BACKTRACKER WITH AN EXPLICIT STACK, STARTING IN THE    *
C*            ENTRANCE.  FROM THE CELL ON TOP OF THE STACK, LIST THE *
C*            UNCARVED NEIGHBOURS IN COMPASS ORDER, LET LCGNXT PICK  *
C*            ONE, OPEN THE WALL BOTH WAYS AND PUSH IT;  WITH NONE   *
C*            LEFT, POP.  EVERY CELL IS REACHED BY EXACTLY ONE PATH. *
C*********************************************************************
      SUBROUTINE GENMAZ
      INCLUDE 'MAZCOM.INC'
      INCLUDE 'MAZDIR.INC'
      INTEGER SR(NCELL), SC(NCELL), CAND(4)
      LOGICAL CARVED(NROW,NCOL)
      INTEGER S, R, C, K, N, R2, C2, TOP
C
      DO 110 C = 1, NCOL
         DO 100 R = 1, NROW
            PASS(R,C)   = 0
            CARVED(R,C) = .FALSE.
  100    CONTINUE
  110 CONTINUE
      S     = SEED
      TOP   = 1
      SR(1) = 1
      SC(1) = 1
      CARVED(1,1) = .TRUE.
C
  200 IF (TOP .GT. 0) THEN
         R = SR(TOP)
         C = SC(TOP)
         N = 0
         DO 300 K = 1, 4
            R2 = R + DROW(K)
            C2 = C + DCOL(K)
            IF (R2 .GE. 1 .AND. R2 .LE. NROW .AND.
     *          C2 .GE. 1 .AND. C2 .LE. NCOL) THEN
               IF (.NOT. CARVED(R2,C2)) THEN
                  N = N + 1
                  CAND(N) = K
               END IF
            END IF
  300    CONTINUE
         IF (N .EQ. 0) THEN
            TOP = TOP - 1
         ELSE
            CALL LCGNXT (S)
            K  = CAND(MOD(S,N) + 1)
            R2 = R + DROW(K)
            C2 = C + DCOL(K)
            PASS(R,C)   = IOR (PASS(R,C), DBIT(K))
            PASS(R2,C2) = IOR (PASS(R2,C2), DBIT(KOPP(K)))
            CARVED(R2,C2) = .TRUE.
            TOP = TOP + 1
            SR(TOP) = R2
            SC(TOP) = C2
         END IF
         GO TO 200
      END IF
      RETURN
      END
C*********************************************************************
C*  WELCOM -- THE OPENING SCREEN OF A NEW GAME:  THE TITLE, THE SIZE *
C*            OF THE LABYRINTH, AND THE ENTRANCE.                    *
C*********************************************************************
      SUBROUTINE WELCOM
      INCLUDE 'MAZCOM.INC'
      CHARACTER*12 NR, NC
      INTEGER LR, LC
C
      CALL ITOA (NROW, NR, LR)
      CALL ITOA (NCOL, NC, LC)
      CALL SHOW ('FALKEN''S MAZE')
      CALL SHOW ('A LABYRINTH OF '//NR(1:LR)//' BY '//NC(1:LC)//
     *           ' CELLS. FIND THE WAY OUT.')
      CALL ROOM
      RETURN
      END
C*********************************************************************
C*  WALK -- TRY A STEP IN DIRECTION K.  A WALL REFUSES IT, AND IT    *
C*          COSTS NO MOVE.  THE GRID'S EDGE IS A WALL:  NO PASSAGE   *
C*          IS EVER CARVED THROUGH IT.                               *
C*********************************************************************
      SUBROUTINE WALK (K)
      INCLUDE 'MAZCOM.INC'
      INCLUDE 'MAZDIR.INC'
      INTEGER K, L, LENTRM
      LOGICAL ISOPEN, ATEXIT
C
      L = LENTRM (DNAME(K))
      IF (.NOT. ISOPEN (POSR, POSC, K)) THEN
         CALL SHOW ('A WALL BLOCKS YOUR WAY '//DNAME(K)(1:L)//'.')
         CALL ROOM
      ELSE
         POSR = POSR + DROW(K)
         POSC = POSC + DCOL(K)
         VISIT(POSR,POSC) = .TRUE.
         MOVES = MOVES + 1
         CALL SHOW ('YOU WALK '//DNAME(K)(1:L)//'.')
         IF (ATEXIT ()) THEN
            CALL SHOW ('DAYLIGHT AHEAD. YOU STEP OUT OF THE MAZE.')
            CALL SHOW
     *         ('THE PROFESSOR BUILT THIS ONE TO TEACH. WELL PLAYED.')
         ELSE
            CALL ROOM
         END IF
      END IF
      RETURN
      END
C*********************************************************************
C*  SOLVE -- THE ENGINE'S STEP:  THE DIRECTION OF THE ONE SHORTEST   *
C*           PATH TO THE EXIT.  A BREADTH-FIRST SEARCH OUT FROM THE  *
C*           EXIT GIVES EVERY CELL ITS DISTANCE;  THE FIRST OPEN     *
C*           DIRECTION, IN COMPASS ORDER, THAT LEADS ONE NEARER      *
C*           WINS.                                                   *
C*********************************************************************
      INTEGER FUNCTION SOLVE ()
      INCLUDE 'MAZCOM.INC'
      INCLUDE 'MAZDIR.INC'
      INTEGER DIST(NROW,NCOL), QR(NCELL), QC(NCELL)
      INTEGER HEAD, TAIL, R, C, R2, C2, K
      LOGICAL ISOPEN
C
      DO 110 C = 1, NCOL
         DO 100 R = 1, NROW
            DIST(R,C) = -1
  100    CONTINUE
  110 CONTINUE
      DIST(NROW,NCOL) = 0
      HEAD  = 1
      TAIL  = 1
      QR(1) = NROW
      QC(1) = NCOL
  200 IF (HEAD .LE. TAIL) THEN
         R = QR(HEAD)
         C = QC(HEAD)
         HEAD = HEAD + 1
         DO 300 K = 1, 4
            IF (ISOPEN (R, C, K)) THEN
               R2 = R + DROW(K)
               C2 = C + DCOL(K)
               IF (DIST(R2,C2) .LT. 0) THEN
                  DIST(R2,C2) = DIST(R,C) + 1
                  TAIL = TAIL + 1
                  QR(TAIL) = R2
                  QC(TAIL) = C2
               END IF
            END IF
  300    CONTINUE
         GO TO 200
      END IF
C
      DO 400 K = 1, 4
         IF (ISOPEN (POSR, POSC, K)) THEN
            R2 = POSR + DROW(K)
            C2 = POSC + DCOL(K)
            IF (DIST(R2,C2) .EQ. DIST(POSR,POSC) - 1) THEN
               SOLVE = K
               RETURN
            END IF
         END IF
  400 CONTINUE
C
C  A PERFECT MAZE ALWAYS HAS THE PATH;  THIS IS NEVER REACHED.
C
      SOLVE = 0
      CALL DIE ('NO PATH')
      RETURN
      END
C*********************************************************************
C*  ROOM -- DESCRIBE THE PLAYER'S CELL IN ONE DISPLAY LINE:  WHAT    *
C*          KIND OF PLACE IT IS AND ITS OPEN EXITS IN COMPASS ORDER. *
C*          THE LONGEST POSSIBLE LINE IS EXACTLY 60 CHARACTERS.      *
C*********************************************************************
      SUBROUTINE ROOM
      INCLUDE 'MAZCOM.INC'
      INCLUDE 'MAZDIR.INC'
      CHARACTER*18 NOUN(4), NAME
      CHARACTER*(LINWID) TEXT
      INTEGER K, L, LW, LENTRM
      LOGICAL ISOPEN
C
C  THE ENTRANCE HAS ITS OWN NAME;  ANY OTHER CELL IS ONE OF FOUR
C  KINDS, CHOSEN FROM ITS ROW AND COLUMN.
C
      DATA NOUN /'A STONE PASSAGE', 'A NARROW CORRIDOR',
     *           'A COLD CHAMBER', 'AN ECHOING GALLERY'/
C
      IF (POSR .EQ. 1 .AND. POSC .EQ. 1) THEN
         NAME = 'THE ENTRANCE HALL'
      ELSE
         NAME = NOUN(MOD (POSR*7 + POSC*13, 4) + 1)
      END IF
      L = LENTRM (NAME)
      TEXT = 'YOU ARE IN '//NAME(1:L)//'. EXITS:'
      L = LENTRM (TEXT)
      DO 100 K = 1, 4
         IF (ISOPEN (POSR, POSC, K)) THEN
            LW = LENTRM (DNAME(K))
            TEXT(L+2:L+1+LW) = DNAME(K)(1:LW)
            L = L + 1 + LW
         END IF
  100 CONTINUE
      TEXT(L+1:L+1) = '.'
      CALL SHOW (TEXT)
      RETURN
      END
C*********************************************************************
C*  MAP -- DRAW THE MAZE AS EXPLORED (THE FOG OF WAR):  A WALL IS    *
C*         DRAWN ONLY WHERE A CELL BESIDE IT HAS BEEN VISITED.       *
C*         FLOOR WALKED IS  ..  AND THE PLAYER IS  ().  A HEADING,   *
C*         TWO LINES A ROW (CORNERS AND NORTH WALLS, THEN WEST WALLS *
C*         AND FLOORS) AND ONE FOR THE SOUTH EDGE:  26 LINES IN ALL. *
C*********************************************************************
      SUBROUTINE MAP
      INCLUDE 'MAZCOM.INC'
      INCLUDE 'MAZDIR.INC'
      CHARACTER*(MAPWID) BUF
      INTEGER R, C, P
      LOGICAL SEEN, ISOPEN
C
      CALL SHOW ('MAP OF THE MAZE AS EXPLORED:')
      DO 300 R = 1, NROW
         BUF = ' '
         DO 100 C = 1, NCOL
            P = (C - 1)*3 + 1
            IF (SEEN (R, C) .OR. SEEN (R - 1, C) .OR.
     *          SEEN (R, C - 1) .OR. SEEN (R - 1, C - 1))
     *         BUF(P:P) = '+'
            IF (.NOT. ISOPEN (R, C, KNORTH)) THEN
               IF (SEEN (R, C) .OR. SEEN (R - 1, C))
     *            BUF(P+1:P+2) = '--'
            END IF
  100    CONTINUE
         IF (SEEN (R, NCOL) .OR. SEEN (R - 1, NCOL))
     *      BUF(MAPWID:MAPWID) = '+'
         CALL SHOW (BUF)
         BUF = ' '
         DO 200 C = 1, NCOL
            P = (C - 1)*3 + 1
            IF (.NOT. ISOPEN (R, C, KWEST)) THEN
               IF (SEEN (R, C) .OR. SEEN (R, C - 1)) BUF(P:P) = '|'
            END IF
            IF (R .EQ. POSR .AND. C .EQ. POSC) THEN
               BUF(P+1:P+2) = '()'
            ELSE IF (VISIT(R,C)) THEN
               BUF(P+1:P+2) = '..'
            END IF
  200    CONTINUE
         IF (SEEN (R, NCOL)) BUF(MAPWID:MAPWID) = '|'
         CALL SHOW (BUF)
  300 CONTINUE
      BUF = ' '
      DO 400 C = 1, NCOL
         P = (C - 1)*3 + 1
         IF (SEEN (NROW, C) .OR. SEEN (NROW, C - 1)) BUF(P:P) = '+'
         IF (SEEN (NROW, C)) BUF(P+1:P+2) = '--'
  400 CONTINUE
      IF (SEEN (NROW, NCOL)) BUF(MAPWID:MAPWID) = '+'
      CALL SHOW (BUF)
      RETURN
      END
C*********************************************************************
C*  DIRNUM -- THE DIRECTION A TYPED MOVE NAMES:  ITS NAME IN FULL OR *
C*            ITS FIRST LETTER, AS TYPED.  0 WHEN IT NAMES NONE.     *
C*********************************************************************
      INTEGER FUNCTION DIRNUM (MOVE)
      INCLUDE 'MAZDIR.INC'
      CHARACTER*(*) MOVE
      INTEGER K
C
      DIRNUM = 0
      DO 100 K = 1, 4
         IF (MOVE .EQ. DNAME(K) .OR. MOVE .EQ. DNAME(K)(1:1))
     *      DIRNUM = K
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  ATEXIT -- .TRUE. WHEN THE PLAYER STANDS IN THE EXIT, THE SOUTH-  *
C*            EAST CORNER.                                           *
C*********************************************************************
      LOGICAL FUNCTION ATEXIT ()
      INCLUDE 'MAZCOM.INC'
C
      ATEXIT = POSR .EQ. NROW .AND. POSC .EQ. NCOL
      RETURN
      END
C*********************************************************************
C*  ISOPEN -- .TRUE. WHEN CELL (R,C) HAS A PASSAGE IN DIRECTION K.   *
C*********************************************************************
      LOGICAL FUNCTION ISOPEN (R, C, K)
      INCLUDE 'MAZCOM.INC'
      INCLUDE 'MAZDIR.INC'
      INTEGER R, C, K
C
      ISOPEN = IAND (PASS(R,C), DBIT(K)) .NE. 0
      RETURN
      END
C*********************************************************************
C*  SEEN -- .TRUE. WHEN CELL (R,C) IS ON THE GRID AND VISITED.  THE  *
C*          MAP ASKS ABOUT CELLS ONE BEYOND THE EDGE.                *
C*********************************************************************
      LOGICAL FUNCTION SEEN (R, C)
      INCLUDE 'MAZCOM.INC'
      INTEGER R, C
C
      SEEN = .FALSE.
      IF (R .GE. 1 .AND. R .LE. NROW .AND. C .GE. 1 .AND. C .LE. NCOL)
     *   SEEN = VISIT(R,C)
      RETURN
      END
C*********************************************************************
C*  SHOW -- ADD ONE LINE TO THE DISPLAY BLOCK.  THE BLOCK IS HELD    *
C*          UNTIL THE STATE BLOCK, WHICH COMES FIRST ON THE WIRE,    *
C*          HAS BEEN WRITTEN, AND ND COUNTS IT FOR THE  DISPLAY <N>  *
C*          LINE.  THE MAP IS THE LONGEST BLOCK, 26 LINES.           *
C*********************************************************************
      SUBROUTINE SHOW (TEXT)
      INCLUDE 'MAZCOM.INC'
      CHARACTER*(*) TEXT
C
      ND = ND + 1
      DISP(ND) = TEXT
      RETURN
      END
C*********************************************************************
C*  CTOI10 -- THE UNSIGNED INTEGER WRITTEN IN S, LEADING BLANKS      *
C*            ALLOWED:  WOPRLIB'S CTOI FOR A FULLWORD.  -1 WHEN S IS *
C*            NOT ONE:  A SIGN, ANYTHING AFTER THE DIGITS, MORE THAN *
C*            TEN DIGITS, OR A VALUE PAST 2147483647.  THE TEST IS   *
C*            MADE BEFORE EACH DIGIT IS ADDED, SO NOTHING OVERFLOWS. *
C*********************************************************************
      INTEGER FUNCTION CTOI10 (S)
      CHARACTER*(*) S
      INTEGER MAXINT
      PARAMETER (MAXINT=2147483647)
      INTEGER I, K, N, D, V, LENTRM
C
      CTOI10 = -1
      N = LENTRM (S)
      IF (N .EQ. 0) RETURN
      I = 1
  100 IF (S(I:I) .EQ. ' ') THEN
         I = I + 1
         GO TO 100
      END IF
      IF (N - I + 1 .GT. 10) RETURN
      V = 0
      DO 200 K = I, N
         D = INDEX ('0123456789', S(K:K)) - 1
         IF (D .LT. 0) RETURN
         IF (V .GT. (MAXINT - D)/10) RETURN
         V = 10*V + D
  200 CONTINUE
      CTOI10 = V
      RETURN
      END
C*********************************************************************
C*  MZDATA -- THE COMPASS (COPY MEMBER MAZDIR).  THE DIRECTIONS IN   *
C*            THE ORDER THE BACKTRACKER, THE SEARCH AND THE ROOM     *
C*            DESCRIPTION ALL TAKE THEM:  NORTH, SOUTH, EAST, WEST.  *
C*********************************************************************
      BLOCK DATA MZDATA
      INCLUDE 'MAZDIR.INC'
      DATA DROW  /    -1,       1,      0,      0 /
      DATA DCOL  /     0,       0,      1,     -1 /
      DATA DBIT  /     1,       2,      4,      8 /
      DATA KOPP  /     2,       1,      4,      3 /
      DATA DNAME /'NORTH', 'SOUTH', 'EAST', 'WEST'/
      END
