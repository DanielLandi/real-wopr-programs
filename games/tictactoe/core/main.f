C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = TICTAC                                        *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. GAME LIBRARY -- TIC-TAC-TOE (CORE)   *
C*                                                                   *
C*  FUNCTION         = PLAYS ONE TURN OF TIC-TAC-TOE, THE SLOT'S     *
C*                     CORE INTERPRETATION.  READS ONE WOPR/1        *
C*                     REQUEST FRAME, WRITES ONE RESPONSE FRAME, AND *
C*                     STOPS.  NO NETWORK, NO FILES, NOTHING KEPT    *
C*                     BETWEEN CALLS:  THE GAME TRAVELS IN THE STATE *
C*                     BLOCK.  THE SAME STATE AND INPUT ALWAYS GIVE  *
C*                     THE SAME RESPONSE, BYTE FOR BYTE.  THE FILM'S *
C*                     ENDING DRIVES THIS PROGRAM, SO IT OWNS THE    *
C*                     WHOLE CONVERSATION THE FILM SHOWS:  IT DOES   *
C*                     NOT HAND THE TERMINAL A BARE GRID AND WAIT    *
C*                     FOR A CELL.  THE MODE IN THE STATE BLOCK SAYS *
C*                     WHICH QUESTION IS ON THE TELETYPE.            *
C*                                                                   *
C*  INPUT            = UNIT 5.  WOPR/1 TICTACTOE NEW|MOVE|QUERY      *
C*                              STATE <N>, THEN N STATE LINES        *
C*                              INPUT <TOKEN>            (OPTIONAL)  *
C*                              END                                  *
C*                     NEW    MODE ASK, AN EMPTY BOARD.  STATE 0.    *
C*                     MOVE   THE TOKEN, FOLDED TO CAPITALS, ANSWERS *
C*                            THE MODE'S QUESTION (THE MODES,        *
C*                            BELOW).  THE BRIDGE UPPERCASES         *
C*                            TERMINAL INPUT;  FIXTURES AND OTHER    *
C*                            DRIVERS MAY NOT.  EVERY SEAT THIS      *
C*                            PROGRAM ANSWERS FOR IS PLAYED INSIDE   *
C*                            THE REQUEST, SO A MOVE WITHOUT AN      *
C*                            INPUT LINE IS NOT A TURN:  IT IS AN    *
C*                            INVALID MOVE (THE BRIDGE READS A BOARD *
C*                            BACK WITH QUERY INSTEAD).  INPUT HELP, *
C*                            IN ANY MODE, IS NOT A MOVE:  THE GRID  *
C*                            WITH THE NINE POSITIONS NUMBERED,      *
C*                            HELD, THEN THE SCREEN AGAIN, THE STATE *
C*                            UNTOUCHED.  THE PLAYING BOARD ITSELF   *
C*                            IS NEVER NUMBERED.                     *
C*                     QUERY  WRITES THE STATE AND THE SCREEN THAT   *
C*                            STATE IS SHOWING;  CHANGES NOTHING.    *
C*                                                                   *
C*  THE MODES        = ASK    THE OPENING SCREEN:  THE GRID, THEN    *
C*                            ONE OR TWO PLAYERS? AND PLEASE LIST    *
C*                            NUMBER OF PLAYERS:                     *
C*                              0 OR ZERO  THE MACHINE PLAYS ITSELF  *
C*                              1 OR ONE   TO MODE PICK              *
C*                              2 OR TWO   TO MODE TWO               *
C*                            EVERY ANSWER STARTS A FRESH BOARD:     *
C*                            ASK IS ONLY REACHED BEFORE A GAME OR   *
C*                            AFTER ONE IS OVER.                     *
C*                     PICK   X OR O?  WHICH SIDE THE SINGLE PLAYER  *
C*                            TAKES.  X TO MODE ONE-X (THE PLAYER    *
C*                            OPENS);  O TO MODE ONE-O (THE ENGINE   *
C*                            IS X AND OPENS AT ONCE).               *
C*                     ONE-X  ONE PLAYER, WHO IS X, OR               *
C*                     ONE-O  WHO IS O.  THE ENGINE ANSWERS IN THE   *
C*                            SAME RESPONSE AS THE PLAYER'S MOVE     *
C*                            (HENCE SELF_RESOLVING IN THE           *
C*                            MANIFEST).                             *
C*                     TWO    TWO PLAYERS AT ONE TERMINAL;  THE      *
C*                            ENGINE NEVER MOVES.                    *
C*                     AGAIN  A FULL BOARD:  STALEMATE. WANT TO PLAY *
C*                            AGAIN?  A FULL BOARD IS NOT THE END OF *
C*                            THE EVENING;  THE FILM ASKS AGAIN.     *
C*                            YES OR Y BACK TO ASK;  NO OR N ENDS    *
C*                            WITH STATUS DRAW;  0 1 2 ZERO ONE TWO  *
C*                            AS AT ASK.                             *
C*                     A CELL IS TYPED AS ITS POSITION, 1 TO 9, ROW  *
C*                     BY ROW FROM THE TOP LEFT.                     *
C*                                                                   *
C*  THE SELF-PLAY    = ZERO PLAYERS IS THE FILM'S ENDING, PLAYED OUT *
C*                     IN ONE ANSWER:  16 GAMES, EACH A BOARD        *
C*                     FILLING MOVE BY MOVE, EVERY ONE A DRAW, EACH  *
C*                     FASTER THAN THE LAST UNTIL THE BOARDS BLUR.   *
C*                     GAME G OPENS AT CELL G (THE NINTH WRAPS       *
C*                     ROUND), X FIRST IN THE FIRST NINE AND O FIRST *
C*                     AFTER THAT;  BOTH SIDES THEN PLAY THE         *
C*                     ENGINE'S MOVE.  THE ANSWER ENDS STATUS NO-WIN *
C*                     WITH THE CANONICAL LINE:  FUTILITY LEARNED BY *
C*                     EXHAUSTION.  A DECIDED GAME (IMPOSSIBLE FOR   *
C*                     MINIMAX) WOULD BE REPORTED AS WIN OR LOSS.    *
C*                                                                   *
C*  THE BOARD        = THE FILM'S:  A BIG # GRID IN THE MIDDLE OF    *
C*                     THE SCREEN (F01/F02), EACH CELL ELEVEN        *
C*                     COLUMNS BY FIVE ROWS, ABOUT SQUARE IN THE     *
C*                     TERMINAL'S TALL CELLS, WITH ITS X OR O DRAWN  *
C*                     IN STROKES.  EVERY BOARD CLEARS THE SCREEN    *
C*                     AND IS DRAWN IN THE SAME PLACE, SO A GAME     *
C*                     PLAYS OUT ON ONE BOARD.                       *
C*                                                                   *
C*  THE SCREEN       = ANIMATED, NOT TYPED (PACK.MD, THE SCREEN):    *
C*                     EVERY FRAME IS A FORM FEED AND A BOARD PUT    *
C*                     DOWN AT ONCE (SHIFTED OUT TWICE), AND IT      *
C*                     STAYS UP FOR SO MANY SYN, THE LINE'S IDLE     *
C*                     CHARACTER.  THE HOLDS SHRINK GAME BY GAME:    *
C*                     THAT IS THE SPEEDING UP.  THE FEED BLOCK SAYS *
C*                     WHICH BOARD IS UP AFTER HOW MANY HOLDS, SO    *
C*                     THE NORAD WALL CAN SHOW THE SAME GAME IN STEP *
C*                     WITH THE TERMINAL:  AT <HOLDS> TTT <9 CELLS>. *
C*                     THE DISPLAY BLOCK IS COMPOSED TWICE, ONCE TO  *
C*                     COUNT ITS LINES FOR THE DISPLAY LINE AND ONCE *
C*                     TO WRITE THEM (WRSCRN).                       *
C*                                                                   *
C*  THE ENGINE       = MINIMAX OVER THE WHOLE GAME (3**9 BOARDS AT   *
C*                     MOST), SCORED FROM X'S SIDE, PREFERRING       *
C*                     FASTER WINS AND SLOWER LOSSES;  OF EQUAL      *
C*                     MOVES THE LOWEST CELL.  THE SEARCH IS A LOOP  *
C*                     OVER A STACK OF PLIES, NOT A RECURSION        *
C*                     (MINMAX).                                     *
C*                                                                   *
C*  OUTPUT           = UNIT 6.  HEADER, STATE, DISPLAY, FEED (THE    *
C*                              SELF-PLAY ONLY), STATUS, RESULT WHEN *
C*                              THERE IS ONE, END.                   *
C*                     STATUS IS FROM X'S SIDE:  WIN IS THREE X IN A *
C*                     ROW (RESULT X WINS), LOSS THREE O (RESULT O   *
C*                     WINS).  DRAW (RESULT STALEMATE) WHEN NO       *
C*                     ANSWERS PLAY AGAIN?;  NO-WIN AFTER THE        *
C*                     SELF-PLAY.                                    *
C*                                                                   *
C*  STATE BLOCK      = THREE LINES, OPAQUE OUTSIDE THIS GAME:        *
C*                     MODE <MODE>                                   *
C*                     <9 CELLS, ROW BY ROW, EACH . X OR O>          *
C*                     TURN X|O                                      *
C*                                                                   *
C*  PERIOD           = FORTRAN 77 AS VS FORTRAN TOOK IT, WITH        *
C*                     INCLUDE.  NO LIBRARY BUT WOPRLIB, NO CLOCK.   *
C*                     THE MEMORY BUDGET IS IN THE MANIFEST;         *
C*                     PACK.MD HAS THE WIRE FORMAT.                  *
C*                                                                   *
C*  EXIT, NORMAL     = STOP                                          *
C*  EXIT, ERROR      = STOP 1, AFTER AN ERROR FRAME (DIE IN WOPRLIB) *
C*                                                                   *
C*  COPY MEMBERS     = TTTCOM                                        *
C*                                                                   *
C*  ROUTINES         = THE FRAME    RDMOVE PRSMOD PRSBRD PRSTRN      *
C*                                  WRSTAT WRSCRN SCREEN HLPSCR      *
C*                                  SLFSCR PUTBRD BRDLIN WRFEED      *
C*                                  EMIT                             *
C*                     THE GAME     DOASK DOPICK DOPLAY DOAGN        *
C*                                  PLAYSF ADDFRM SETTLE QRYSCR      *
C*                                  VERDCT NEWGAM PLACE CELLNO       *
C*                     THE ENGINE   OUTCOM OTHER BSTMOV MINMAX       *
C*                     SERVICE      CTLINI HOLDLN LEFTNB             *
C*                     WOPRLIB      SETID RDLINE PRSHDR PRSCNT       *
C*                                  PUTHDR PUT DIE ITOA LENTRM       *
C*                                  UPCASE                           *
C*                                                                   *
C*********************************************************************
      PROGRAM TICTAC
      INCLUDE 'TTTCOM.INC'
      CHARACTER*1024 LINE
      CHARACTER*64 MOVE
      CHARACTER*8 CMD
      LOGICAL HASINP, HELPNG
      INTEGER NSTATE, L, PRSCNT, LENTRM
C
      CALL SETID ('tictactoe')
      CALL CTLINI
      CALL NEWGAM
      MODE   = 'ASK'
      DISP   = DBOARD
      NFRAME = 0
      HELPNG = .FALSE.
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
         CALL PRSMOD (LINE)
         CALL RDLINE (LINE)
         CALL PRSBRD (LINE)
         CALL RDLINE (LINE)
         CALL PRSTRN (LINE)
      END IF
C
C  OPTIONAL INPUT LINE, THEN END
C
      CALL RDMOVE (MOVE, HASINP)
C
C  THE TURN.  A MOVE ANSWERS THE QUESTION THE MODE IS ASKING;  HELP
C  ANSWERS NONE OF THEM.
C
      IF (CMD .EQ. 'NEW') THEN
         MODE = 'ASK'
         DISP = DASK
      ELSE IF (CMD .EQ. 'QUERY') THEN
         CALL QRYSCR
      ELSE
         IF (.NOT. HASINP) CALL DIE ('INVALID MOVE')
         CALL UPCASE (MOVE)
         IF (MOVE .EQ. 'HELP') THEN
            HELPNG = .TRUE.
            CALL QRYSCR
         ELSE IF (MODE .EQ. 'ASK') THEN
            CALL DOASK (MOVE)
         ELSE IF (MODE .EQ. 'PICK') THEN
            CALL DOPICK (MOVE)
         ELSE IF (MODE .EQ. 'AGAIN') THEN
            CALL DOAGN (MOVE)
         ELSE
            CALL DOPLAY (MOVE)
         END IF
      END IF
C
C  RESPONSE FRAME
C
      CALL PUTHDR
      CALL WRSTAT
      CALL WRSCRN (HELPNG)
      CALL PUT ('STATUS '//STAT(1:LENTRM(STAT)))
      L = LENTRM (RES)
      IF (L .GT. 0) CALL PUT ('RESULT '//RES(1:L))
      CALL PUT ('END')
      STOP
      END
C*********************************************************************
C*  RDMOVE -- READ WHAT FOLLOWS THE STATE BLOCK:  AN OPTIONAL INPUT  *
C*            <TOKEN> LINE, THEN END.  MOVE GETS THE TOKEN,          *
C*            LEFT-JUSTIFIED AND CUT AT 64 CHARACTERS;  HASINP SAYS  *
C*            WHETHER THE LINE WAS THERE.  RDINP IN WOPRLIB, BUT AN  *
C*            EMPTY INPUT LINE IS THIS GAME'S INVALID MOVE.          *
C*********************************************************************
      SUBROUTINE RDMOVE (MOVE, HASINP)
      CHARACTER*(*) MOVE
      LOGICAL HASINP
      CHARACTER*1024 LINE
      INTEGER I, LENTRM, LEFTNB
C
      MOVE   = ' '
      HASINP = .FALSE.
      CALL RDLINE (LINE)
      IF (LINE(1:6) .EQ. 'INPUT ') THEN
         IF (LENTRM(LINE) .LT. 7) CALL DIE ('INVALID MOVE')
         I = LEFTNB (LINE, 7)
         MOVE   = LINE(I:)
         HASINP = .TRUE.
         CALL RDLINE (LINE)
      END IF
      IF (LINE .NE. 'END') CALL DIE ('MISSING END')
      RETURN
      END
C*********************************************************************
C*  PRSMOD -- THE MODE LINE,  MODE <MODE>.  THE MODE IS READ FROM    *
C*            ITS FIRST 64 CHARACTERS.                               *
C*********************************************************************
      SUBROUTINE PRSMOD (LINE)
      INCLUDE 'TTTCOM.INC'
      CHARACTER*(*) LINE
      CHARACTER*64 T
      INTEGER LENTRM, LEFTNB
C
      IF (LENTRM(LINE) .LT. 6 .OR. LINE(1:5) .NE. 'MODE ')
     *   CALL DIE ('BAD STATE BLOCK')
      T = LINE(LEFTNB(LINE,6):)
      IF (LENTRM(T) .GT. LEN(MODE)) CALL DIE ('BAD STATE BLOCK')
      IF (T .NE. 'ASK' .AND. T .NE. 'PICK' .AND. T .NE. 'ONE-X' .AND.
     *    T .NE. 'ONE-O' .AND. T .NE. 'TWO' .AND. T .NE. 'AGAIN')
     *   CALL DIE ('BAD STATE BLOCK')
      MODE = T(1:8)
      RETURN
      END
C*********************************************************************
C*  PRSBRD -- THE BOARD LINE:  NINE CELLS, EACH . X OR O.            *
C*********************************************************************
      SUBROUTINE PRSBRD (LINE)
      INCLUDE 'TTTCOM.INC'
      CHARACTER*(*) LINE
      INTEGER I, LENTRM
C
      IF (LENTRM(LINE) .NE. 9) CALL DIE ('BAD BOARD LINE')
      DO 100 I = 1, 9
         IF (INDEX('.XO', LINE(I:I)) .EQ. 0) CALL DIE ('BAD BOARD LINE')
  100 CONTINUE
      BOARD = LINE(1:9)
      RETURN
      END
C*********************************************************************
C*  PRSTRN -- THE TURN LINE,  TURN X  OR  TURN O.                    *
C*********************************************************************
      SUBROUTINE PRSTRN (LINE)
      INCLUDE 'TTTCOM.INC'
      CHARACTER*(*) LINE
C
      IF (LINE .NE. 'TURN X' .AND. LINE .NE. 'TURN O')
     *   CALL DIE ('BAD TURN LINE')
      TURN = LINE(6:6)
      RETURN
      END
C*********************************************************************
C*  WRSTAT -- WRITE THE STATE BLOCK.                                 *
C*********************************************************************
      SUBROUTINE WRSTAT
      INCLUDE 'TTTCOM.INC'
      INTEGER LENTRM
C
      CALL PUT ('STATE 3')
      CALL PUT ('MODE '//MODE(1:LENTRM(MODE)))
      CALL PUT (BOARD)
      CALL PUT ('TURN '//TURN)
      RETURN
      END
C*********************************************************************
C*  WRSCRN -- WRITE THE DISPLAY BLOCK, AND AFTER THE SELF-PLAY ITS   *
C*            FEED.  THE SCREEN IS COMPOSED TWICE:  THE FIRST PASS   *
C*            ONLY COUNTS ITS LINES, BECAUSE THE COUNT GOES OUT      *
C*            FIRST, AND THE SECOND WRITES THEM.  THE SELF-PLAY IS   *
C*            OVER 3,500 LINES, TOO MANY TO HOLD.  HELPNG PUTS       *
C*            HELP'S NUMBERED GRID FIRST.                            *
C*********************************************************************
      SUBROUTINE WRSCRN (HELPNG)
      INCLUDE 'TTTCOM.INC'
      LOGICAL HELPNG
      CHARACTER*12 NUM
      INTEGER N, L
C
      N = 0
      CALL SCREEN (HELPNG, .FALSE., N)
      CALL ITOA (N, NUM, L)
      CALL PUT ('DISPLAY '//NUM(1:L))
      N = 0
      CALL SCREEN (HELPNG, .TRUE., N)
      IF (DISP .EQ. DSELF) CALL WRFEED
      RETURN
      END
C*********************************************************************
C*  SCREEN -- COMPOSE THE SCREEN DISP NAMES, AFTER HELP'S GRID WHEN  *
C*            HELPNG.  EACH LINE GOES TO EMIT, WHICH COUNTS IT IN N  *
C*            AND WRITES IT WHEN WRT.                                *
C*********************************************************************
      SUBROUTINE SCREEN (HELPNG, WRT, N)
      INCLUDE 'TTTCOM.INC'
      LOGICAL HELPNG, WRT
      INTEGER N
C
      IF (DISP .EQ. DSELF) THEN
         CALL SLFSCR (WRT, N)
         RETURN
      END IF
      IF (HELPNG) CALL HLPSCR (WRT, N)
C
C  X OR O? IS ASKED UNDER THE EMPTY BOARD, WHICH IS STILL UP;  ONLY
C  AFTER HELP DOES THE BOARD COME BACK FOR IT.
C
      IF (DISP .NE. DPICK .OR. HELPNG) THEN
         CALL PUTBRD (FF, BOARD, .FALSE., WRT, N)
         CALL EMIT (' ', WRT, N)
      END IF
      IF (DISP .EQ. DASK) THEN
         CALL EMIT ('ONE OR TWO PLAYERS?', WRT, N)
         CALL EMIT ('PLEASE LIST NUMBER OF PLAYERS:', WRT, N)
      ELSE IF (DISP .EQ. DPICK) THEN
         CALL EMIT ('X OR O?', WRT, N)
      ELSE IF (DISP .EQ. DAGAIN) THEN
         CALL EMIT ('STALEMATE.', WRT, N)
         CALL EMIT ('WANT TO PLAY AGAIN?', WRT, N)
      END IF
      RETURN
      END
C*********************************************************************
C*  HLPSCR -- HELP:  THE GRID WITH EVERY POSITION NUMBERED, PUT DOWN *
C*            AT ONCE AND HELD, THE HOLDS ON THE LINE UNDER IT AS IN *
C*            THE SELF-PLAY.  THE SCREEN IT WAS ASKED FROM FOLLOWS,  *
C*            FROM A CLEAR SCREEN.                                   *
C*********************************************************************
      SUBROUTINE HLPSCR (WRT, N)
      INCLUDE 'TTTCOM.INC'
      LOGICAL WRT
      INTEGER N
      CHARACTER*(HLDW) LEAD
C
      LEAD = SO//SO//FF
      CALL PUTBRD (LEAD, EMPTY, .TRUE., WRT, N)
      CALL HOLDLN (HLPHLD, SI, LEAD)
      CALL EMIT (LEAD, WRT, N)
      RETURN
      END
C*********************************************************************
C*  SLFSCR -- THE SELF-PLAY:  EVERY FRAME CLEARED AND PUT DOWN AT    *
C*            ONCE, THEN HELD.  THE FORM FEED OPENS A FRAME, THE     *
C*            HOLDS CLOSE IT.  THE HOLDS GO ON THE LINE UNDER THE    *
C*            BOARD, SO WHILE A FRAME IS UP THE CURSOR WAITS CLEAR   *
C*            OF IT, AT THE START OF THAT LINE, NOT AFTER THE LAST   *
C*            STROKE OF THE BOTTOM ROW, WHICH PUT IT ON THE NINTH    *
C*            CELL.  THE NEXT FRAME'S FORM FEED FOLLOWS ITS HOLDS ON *
C*            THAT LINE, AND SHIFT-IN AFTER THE LAST HOLDS GIVES THE *
C*            LINE BACK.                                             *
C*********************************************************************
      SUBROUTINE SLFSCR (WRT, N)
      INCLUDE 'TTTCOM.INC'
      LOGICAL WRT
      INTEGER N, F
      CHARACTER*(HLDW) LEAD
C
      DO 100 F = 1, NFRAME
         IF (F .EQ. 1) THEN
            LEAD = SO//SO//FF
         ELSE
            CALL HOLDLN (FRHOLD(F-1), FF, LEAD)
         END IF
         CALL PUTBRD (LEAD, FRBRD(F), .FALSE., WRT, N)
  100 CONTINUE
      CALL HOLDLN (FRHOLD(NFRAME), SI, LEAD)
      CALL EMIT (LEAD, WRT, N)
      RETURN
      END
C*********************************************************************
C*  PUTBRD -- ONE BOARD B ON THE SCREEN:  THE LINE FIRST (A FORM     *
C*            FEED, WITH WHAT GOES BEFORE IT), THE GAP, THEN THE     *
C*            BOARD'S ROWS.  NUMBRD NUMBERS THE EMPTY CELLS (HELP).  *
C*********************************************************************
      SUBROUTINE PUTBRD (FIRST, B, NUMBRD, WRT, N)
      INCLUDE 'TTTCOM.INC'
      CHARACTER*(*) FIRST
      CHARACTER*9 B
      LOGICAL NUMBRD, WRT
      INTEGER N, K
      CHARACTER*(BRDW) ROW
C
      CALL EMIT (FIRST, WRT, N)
      DO 100 K = 1, GAP
         CALL EMIT (' ', WRT, N)
  100 CONTINUE
      DO 200 K = 1, BH
         CALL BRDLIN (B, K, NUMBRD, ROW)
         CALL EMIT (ROW, WRT, N)
  200 CONTINUE
      RETURN
      END
C*********************************************************************
C*  BRDLIN -- ROW K (1 TO BH) OF THE BIG BOARD B, IN T:  A ROW OF    *
C*            THREE CELLS' STROKES, OR ONE OF THE TWO RULES ACROSS   *
C*            IT.  NUMBRD PUTS EACH EMPTY CELL'S POSITION, THE DIGIT *
C*            A MOVE IS TYPED AS, IN ITS MIDDLE.                     *
C*********************************************************************
      SUBROUTINE BRDLIN (B, K, NUMBRD, T)
      INCLUDE 'TTTCOM.INC'
      CHARACTER*9 B
      INTEGER K
      LOGICAL NUMBRD
      CHARACTER*(*) T
      CHARACTER*9 XART(CH), OART(CH), ART
      INTEGER R, A, C, I, J, CELL
      DATA XART /' \     / ', '   \ /   ', '    X    ', '   / \   ',
     *           ' /     \ '/
      DATA OART /' .-----. ', '/       \', '|       |', '\       /',
     *           ' ''-----'' '/
C
      T = ' '
      IF (MOD(K, CH+1) .EQ. 0) THEN
         DO 100 I = LEFT + 1, BRDW
            T(I:I) = '-'
  100    CONTINUE
         T(LEFT+CW+1:LEFT+CW+1)     = '+'
         T(LEFT+2*CW+2:LEFT+2*CW+2) = '+'
         RETURN
      END IF
      R = K / (CH+1)
      A = K - R*(CH+1)
      DO 200 C = 0, 2
         CELL = R*3 + C + 1
         IF (B(CELL:CELL) .EQ. 'X') THEN
            ART = XART(A)
         ELSE IF (B(CELL:CELL) .EQ. 'O') THEN
            ART = OART(A)
         ELSE
            ART = ' '
            IF (NUMBRD .AND. A .EQ. (CH+1)/2)
     *         ART(5:5) = DIGITS(CELL:CELL)
         END IF
         J = LEFT + C*(CW+1)
         T(J+2:J+10) = ART
         IF (C .LT. 2) T(J+CW+1:J+CW+1) = '|'
  200 CONTINUE
      RETURN
      END
C*********************************************************************
C*  WRFEED -- THE SELF-PLAY'S FEED:  WHICH BOARD IS UP AFTER HOW     *
C*            MANY HOLDS,  AT <HOLDS> TTT <9 CELLS>,  ONE LINE A     *
C*            FRAME.                                                 *
C*********************************************************************
      SUBROUTINE WRFEED
      INCLUDE 'TTTCOM.INC'
      CHARACTER*12 NUM
      INTEGER F, H, L
C
      CALL ITOA (NFRAME, NUM, L)
      CALL PUT ('FEED '//NUM(1:L))
      H = 0
      DO 100 F = 1, NFRAME
         CALL ITOA (H, NUM, L)
         CALL PUT ('AT '//NUM(1:L)//' TTT '//FRBRD(F))
         H = H + FRHOLD(F)
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  EMIT -- ONE LINE OF THE SCREEN:  COUNT IT IN N, AND WHEN WRT     *
C*          WRITE IT WITHOUT ITS TRAILING BLANKS (A BLANK LINE AS AN *
C*          EMPTY ONE).                                              *
C*********************************************************************
      SUBROUTINE EMIT (TEXT, WRT, N)
      CHARACTER*(*) TEXT
      LOGICAL WRT
      INTEGER N, L, LENTRM
C
      N = N + 1
      IF (.NOT. WRT) RETURN
      L = LENTRM (TEXT)
      IF (L .EQ. 0) THEN
         WRITE (6,9000)
      ELSE
         CALL PUT (TEXT(1:L))
      END IF
      RETURN
 9000 FORMAT ()
      END
C*********************************************************************
C*  DOASK -- ANSWER ONE OR TWO PLAYERS?  EVERY ANSWER STARTS A FRESH *
C*           BOARD.                                                  *
C*********************************************************************
      SUBROUTINE DOASK (T)
      INCLUDE 'TTTCOM.INC'
      CHARACTER*(*) T
C
      CALL NEWGAM
      IF (T .EQ. '0' .OR. T .EQ. 'ZERO') THEN
         CALL PLAYSF
      ELSE IF (T .EQ. '1' .OR. T .EQ. 'ONE') THEN
         MODE = 'PICK'
         DISP = DPICK
      ELSE IF (T .EQ. '2' .OR. T .EQ. 'TWO') THEN
         MODE = 'TWO'
         DISP = DBOARD
      ELSE
         CALL DIE ('INVALID MOVE')
      END IF
      RETURN
      END
C*********************************************************************
C*  DOPICK -- ANSWER X OR O?  WHEN THE PLAYER TAKES O, X IS THE      *
C*            MACHINE'S AND IT OPENS AT ONCE.                        *
C*********************************************************************
      SUBROUTINE DOPICK (T)
      INCLUDE 'TTTCOM.INC'
      CHARACTER*(*) T
      INTEGER M, BSTMOV
C
      CALL NEWGAM
      DISP = DBOARD
      IF (T .EQ. 'X') THEN
         MODE = 'ONE-X'
      ELSE IF (T .EQ. 'O') THEN
         MODE = 'ONE-O'
         M = BSTMOV (BOARD, 'X')
         CALL PLACE (M)
      ELSE
         CALL DIE ('INVALID MOVE')
      END IF
      RETURN
      END
C*********************************************************************
C*  DOPLAY -- A PLAYER'S MOVE IN ONE-X, ONE-O OR TWO.  WITH ONE      *
C*            PLAYER THE ENGINE ANSWERS HERE TOO, SO THE BRIDGE      *
C*            NEVER HAS TO SEND A SECOND FRAME.                      *
C*********************************************************************
      SUBROUTINE DOPLAY (T)
      INCLUDE 'TTTCOM.INC'
      CHARACTER*(*) T
      CHARACTER*1 OUTCOM
      INTEGER M, CELLNO, BSTMOV
C
      IF (OUTCOM(BOARD) .NE. 'P') CALL DIE ('GAME ALREADY OVER')
      M = CELLNO (T)
      IF (BOARD(M:M) .NE. '.') CALL DIE ('CELL OCCUPIED')
      CALL PLACE (M)
      IF (MODE .NE. 'TWO' .AND. OUTCOM(BOARD) .EQ. 'P') THEN
         M = BSTMOV (BOARD, TURN)
         CALL PLACE (M)
      END IF
      CALL SETTLE
      RETURN
      END
C*********************************************************************
C*  DOAGN -- ANSWER WANT TO PLAY AGAIN?                              *
C*********************************************************************
      SUBROUTINE DOAGN (T)
      INCLUDE 'TTTCOM.INC'
      CHARACTER*(*) T
C
      IF (T .EQ. 'YES' .OR. T .EQ. 'Y') THEN
         CALL NEWGAM
         MODE = 'ASK'
         DISP = DASK
      ELSE IF (T .EQ. 'NO' .OR. T .EQ. 'N') THEN
         STAT = 'DRAW'
         RES  = 'STALEMATE'
         DISP = DBOARD
      ELSE IF (T .EQ. '0' .OR. T .EQ. 'ZERO' .OR. T .EQ. '1' .OR.
     *         T .EQ. 'ONE' .OR. T .EQ. '2' .OR. T .EQ. 'TWO') THEN
         CALL DOASK (T)
      ELSE
         CALL DIE ('INVALID MOVE')
      END IF
      RETURN
      END
C*********************************************************************
C*  PLAYSF -- ZERO PLAYERS:  THE MACHINE'S OWN TOURNAMENT, EVERY     *
C*            GAME IN THIS ONE ANSWER (THE SELF-PLAY IN THE          *
C*            PROLOGUE).  EACH BOARD IS A FRAME, HELD FOR THE GAME'S *
C*            HOLD;  THE FINISHED BOARD IS HELD FINHLD TIMES AS      *
C*            LONG.  SLOW ENOUGH TO FOLLOW AT FIRST, THEN A BLUR.    *
C*********************************************************************
      SUBROUTINE PLAYSF
      INCLUDE 'TTTCOM.INC'
      CHARACTER*53 NOWIN
      PARAMETER (NOWIN=
     *   'A STRANGE GAME. THE ONLY WINNING MOVE IS NOT TO PLAY.')
      INTEGER SHOLD(NSELF), G, H, M, BSTMOV
      CHARACTER*1 R, OUTCOM
      DATA SHOLD /20, 12, 8, 5, 3, 2, 10*1/
C
      DO 200 G = 1, NSELF
         BOARD = EMPTY
         H = SHOLD(G)
         CALL ADDFRM (H)
         IF (G .LE. 9) THEN
            TURN = 'X'
         ELSE
            TURN = 'O'
         END IF
         CALL PLACE (MOD(G-1, 9) + 1)
         CALL ADDFRM (H)
  100    IF (OUTCOM(BOARD) .EQ. 'P') THEN
            M = BSTMOV (BOARD, TURN)
            CALL PLACE (M)
            CALL ADDFRM (H)
            GO TO 100
         END IF
         FRHOLD(NFRAME) = FINHLD*H
C
C  A DECIDED GAME IS NOT REACHABLE WHILE BOTH SIDES PLAY MINIMAX;  IF
C  ONE EVER IS, IT IS REPORTED AS IT STANDS, NOT AS A DRAW.
C
         R = OUTCOM (BOARD)
         IF (R .EQ. 'X' .OR. R .EQ. 'O') THEN
            NFRAME = 0
            CALL SETTLE
            RETURN
         END IF
  200 CONTINUE
      DISP = DSELF
      MODE = 'AGAIN'
      STAT = 'NO-WIN'
      RES  = NOWIN
      RETURN
      END
C*********************************************************************
C*  ADDFRM -- THE BOARD AS IT STANDS BECOMES THE NEXT FRAME OF THE   *
C*            SELF-PLAY, HELD H.                                     *
C*********************************************************************
      SUBROUTINE ADDFRM (H)
      INCLUDE 'TTTCOM.INC'
      INTEGER H
C
      NFRAME = NFRAME + 1
      FRBRD(NFRAME)  = BOARD
      FRHOLD(NFRAME) = H
      RETURN
      END
C*********************************************************************
C*  SETTLE -- THE STATUS, RESULT AND SCREEN OF THE BOARD A MOVE HAS  *
C*            JUST MADE.  A FULL BOARD ASKS WANT TO PLAY AGAIN?      *
C*********************************************************************
      SUBROUTINE SETTLE
      INCLUDE 'TTTCOM.INC'
      CHARACTER*1 R, OUTCOM
C
      R = OUTCOM (BOARD)
      CALL VERDCT (R)
      DISP = DBOARD
      IF (R .EQ. 'D') THEN
         MODE = 'AGAIN'
         DISP = DAGAIN
      END IF
      RETURN
      END
C*********************************************************************
C*  QRYSCR -- QUERY, AND HELP:  WHATEVER SCREEN THIS STATE IS        *
C*            ALREADY SHOWING, UNCHANGED.                            *
C*********************************************************************
      SUBROUTINE QRYSCR
      INCLUDE 'TTTCOM.INC'
      CHARACTER*1 R, OUTCOM
C
      IF (MODE .EQ. 'ASK') THEN
         DISP = DASK
      ELSE IF (MODE .EQ. 'PICK') THEN
         DISP = DPICK
      ELSE IF (MODE .EQ. 'AGAIN') THEN
         DISP = DAGAIN
      ELSE
         DISP = DBOARD
      END IF
      R = 'P'
      IF (DISP .EQ. DBOARD) R = OUTCOM (BOARD)
      CALL VERDCT (R)
      RETURN
      END
C*********************************************************************
C*  VERDCT -- STATUS AND RESULT FOR OUTCOME R (OUTCOM):  THREE X IN  *
C*            A ROW IS WIN, THREE O LOSS;  ANYTHING ELSE IS PLAYING, *
C*            WITH NO RESULT.                                        *
C*********************************************************************
      SUBROUTINE VERDCT (R)
      INCLUDE 'TTTCOM.INC'
      CHARACTER*1 R
C
      IF (R .EQ. 'X') THEN
         STAT = 'WIN'
         RES  = 'X WINS'
      ELSE IF (R .EQ. 'O') THEN
         STAT = 'LOSS'
         RES  = 'O WINS'
      ELSE
         STAT = 'PLAYING'
         RES  = ' '
      END IF
      RETURN
      END
C*********************************************************************
C*  NEWGAM -- A FRESH GAME:  THE EMPTY BOARD, X TO MOVE, PLAYING.    *
C*********************************************************************
      SUBROUTINE NEWGAM
      INCLUDE 'TTTCOM.INC'
C
      BOARD = EMPTY
      TURN  = 'X'
      STAT  = 'PLAYING'
      RES   = ' '
      RETURN
      END
C*********************************************************************
C*  PLACE -- THE SIDE TO MOVE TAKES CELL M, AND THE TURN PASSES.     *
C*********************************************************************
      SUBROUTINE PLACE (M)
      INCLUDE 'TTTCOM.INC'
      INTEGER M
C
      BOARD(M:M) = TURN
      IF (TURN .EQ. 'X') THEN
         TURN = 'O'
      ELSE
         TURN = 'X'
      END IF
      RETURN
      END
C*********************************************************************
C*  CELLNO -- THE CELL A MOVE NAMES:  ONE DIGIT, 1 TO 9.             *
C*********************************************************************
      INTEGER FUNCTION CELLNO (S)
      INCLUDE 'TTTCOM.INC'
      CHARACTER*(*) S
      INTEGER LENTRM
C
      IF (LENTRM(S) .NE. 1) CALL DIE ('INVALID MOVE')
      CELLNO = INDEX (DIGITS, S(1:1))
      IF (CELLNO .EQ. 0) CALL DIE ('INVALID MOVE')
      RETURN
      END
C*********************************************************************
C*  OUTCOM -- HOW BOARD B STANDS:  X OR O, THAT SIDE HAS THREE IN A  *
C*            ROW;  D, A DRAW (THE BOARD IS FULL);  P, STILL         *
C*            PLAYING.                                               *
C*********************************************************************
      CHARACTER*1 FUNCTION OUTCOM (B)
      CHARACTER*9 B
      INTEGER WINLN(3,8), K, A1, A2, A3
      DATA WINLN /1,2,3, 4,5,6, 7,8,9, 1,4,7, 2,5,8, 3,6,9,
     *            1,5,9, 3,5,7/
C
      DO 100 K = 1, 8
         A1 = WINLN(1,K)
         A2 = WINLN(2,K)
         A3 = WINLN(3,K)
         IF (B(A1:A1) .NE. '.' .AND. B(A1:A1) .EQ. B(A2:A2) .AND.
     *       B(A2:A2) .EQ. B(A3:A3)) THEN
            OUTCOM = B(A1:A1)
            RETURN
         END IF
  100 CONTINUE
      IF (INDEX(B, '.') .EQ. 0) THEN
         OUTCOM = 'D'
      ELSE
         OUTCOM = 'P'
      END IF
      RETURN
      END
C*********************************************************************
C*  OTHER -- THE OTHER SIDE.                                         *
C*********************************************************************
      CHARACTER*1 FUNCTION OTHER (T)
      CHARACTER*1 T
C
      IF (T .EQ. 'X') THEN
         OTHER = 'O'
      ELSE
         OTHER = 'X'
      END IF
      RETURN
      END
C*********************************************************************
C*  BSTMOV -- THE BEST CELL FOR SIDE ON BOARD B:  THE MOVE WHOSE     *
C*            BOARD MINMAX SCORES HIGHEST FOR X (LOWEST FOR O).  OF  *
C*            EQUAL MOVES THE LOWEST CELL, SO THE CHOICE IS ALWAYS   *
C*            THE SAME.                                              *
C*********************************************************************
      INTEGER FUNCTION BSTMOV (B, SIDE)
      INCLUDE 'TTTCOM.INC'
      CHARACTER*9 B
      CHARACTER*1 SIDE
      CHARACTER*9 NB
      CHARACTER*1 OTHER
      INTEGER I, S, BEST, MINMAX
C
      BSTMOV = 0
      IF (SIDE .EQ. 'X') THEN
         BEST = -INFSC
      ELSE
         BEST = INFSC
      END IF
      DO 100 I = 1, 9
         IF (B(I:I) .EQ. '.') THEN
            NB = B
            NB(I:I) = SIDE
            S = MINMAX (NB, OTHER(SIDE), 1)
            IF (SIDE .EQ. 'X' .AND. S .GT. BEST .OR.
     *          SIDE .NE. 'X' .AND. S .LT. BEST) THEN
               BEST   = S
               BSTMOV = I
            END IF
         END IF
  100 CONTINUE
      IF (BSTMOV .EQ. 0) CALL DIE ('NO MOVES AVAILABLE')
      RETURN
      END
C*********************************************************************
C*  MINMAX -- THE MINIMAX SCORE OF BOARD B, SIDE TO MOVE, FOUND      *
C*            DEPTH MOVES BELOW THE BOARD BEING DECIDED.  SCORED     *
C*            FROM X'S SIDE:  WINSC LESS THE DEPTH FOR A WIN, THE    *
C*            DEPTH LESS WINSC FOR A LOSS, 0 FOR A DRAW.  THE TREE   *
C*            IS WALKED WITH A STACK OF PLIES, P = 0 TO 9, INSTEAD   *
C*            OF A RECURSIVE CALL:  FOR EACH PLY ITS BOARD (BRD),    *
C*            THE NEXT CELL TO TRY (NXT) AND THE BEST SCORE SO FAR   *
C*            (BST).  THE SIDE TO MOVE AT A PLY IS SIDE WHEN P IS    *
C*            EVEN AND THE OTHER WHEN IT IS ODD.  A PLY IS ENTERED   *
C*            AT 100, ITS NEXT MOVE TRIED AT 200, AND ITS SCORE      *
C*            HANDED BACK TO THE PLY ABOVE AT 300.                   *
C*********************************************************************
      INTEGER FUNCTION MINMAX (B, SIDE, DEPTH)
      INCLUDE 'TTTCOM.INC'
      CHARACTER*9 B
      CHARACTER*1 SIDE
      INTEGER DEPTH
      CHARACTER*9 BRD(0:9)
      CHARACTER*1 MOVER(0:1), W, OUTCOM, OTHER
      INTEGER NXT(0:9), BST(0:9), P, I, D, VAL
C
      MOVER(0) = SIDE
      MOVER(1) = OTHER (SIDE)
      P = 0
      BRD(0) = B
C
C  ENTER PLY P.  A FINISHED BOARD IS SCORED AT ONCE.
C
  100 W = OUTCOM (BRD(P))
      D = DEPTH + P
      IF (W .EQ. 'X') THEN
         VAL = WINSC - D
         GO TO 300
      ELSE IF (W .EQ. 'O') THEN
         VAL = D - WINSC
         GO TO 300
      ELSE IF (W .EQ. 'D') THEN
         VAL = 0
         GO TO 300
      END IF
      IF (MOVER(MOD(P,2)) .EQ. 'X') THEN
         BST(P) = -INFSC
      ELSE
         BST(P) = INFSC
      END IF
      NXT(P) = 1
C
C  TRY THE NEXT EMPTY CELL OF PLY P, ONE PLY DOWN.  WHEN NONE IS
C  LEFT THE PLY'S SCORE IS THE BEST IT FOUND.
C
  200 DO 210 I = NXT(P), 9
         IF (BRD(P)(I:I) .EQ. '.') GO TO 220
  210 CONTINUE
      VAL = BST(P)
      GO TO 300
  220 NXT(P) = I + 1
      BRD(P+1) = BRD(P)
      BRD(P+1)(I:I) = MOVER(MOD(P,2))
      P = P + 1
      GO TO 100
C
C  PLY P SCORED VAL.  AT THE TOP THAT IS THE ANSWER;  BELOW IT, THE
C  PLY ABOVE KEEPS THE BETTER OF VAL AND ITS BEST FOR ITS SIDE.
C
  300 IF (P .EQ. 0) THEN
         MINMAX = VAL
         RETURN
      END IF
      P = P - 1
      IF (MOVER(MOD(P,2)) .EQ. 'X') THEN
         IF (VAL .GT. BST(P)) BST(P) = VAL
      ELSE
         IF (VAL .LT. BST(P)) BST(P) = VAL
      END IF
      GO TO 200
      END
C*********************************************************************
C*  CTLINI -- SET THE SCREEN'S CONTROL CHARACTERS IN /TTTCTL/, ONCE, *
C*            AT START-UP.  THEY ARE THE ONLY CHARACTERS THIS        *
C*            PROGRAM NAMES BY CODE;  PACK.MD (THE SCREEN) SAYS WHAT *
C*            EACH MEANS INSIDE A DISPLAY LINE:                      *
C*                                                                   *
C*    NAME CODE CHARACTER    ON THE SCREEN                           *
C*    FF    12  FORM FEED    CLEARS IT;  THE NEXT CHARACTER          *
C*                           LANDS TOP LEFT                          *
C*    SO    14  SHIFT OUT    TWICE:  WHAT FOLLOWS IS PUT DOWN        *
C*                           AT ONCE, AT NO COST IN TIME             *
C*    SI    15  SHIFT IN     ENDS THE SHIFT, AND THE LINE IS         *
C*                           TYPED AGAIN                             *
C*    SYN   22  SYNCHRONOUS  A HOLD:  THE LINE IDLES ONE             *
C*              IDLE         CHARACTER TIME                          *
C*                                                                   *
C*            THE CODES ARE ASCII, THE TERMINAL'S;  THE HOST'S LINE  *
C*            IS ASCII WHATEVER THIS PROGRAM RUNS ON.                *
C*********************************************************************
      SUBROUTINE CTLINI
      INCLUDE 'TTTCOM.INC'
C
      FF  = CHAR (12)
      SO  = CHAR (14)
      SI  = CHAR (15)
      SYN = CHAR (22)
      RETURN
      END
C*********************************************************************
C*  HOLDLN -- A HOLD LINE IN S:  H SYN, THEN THE CHARACTER ENDCH,    *
C*            CUT AT THE LENGTH OF S.                                *
C*********************************************************************
      SUBROUTINE HOLDLN (H, ENDCH, S)
      INCLUDE 'TTTCOM.INC'
      INTEGER H
      CHARACTER*1 ENDCH
      CHARACTER*(*) S
      INTEGER I
C
      S = ' '
      DO 100 I = 1, MIN (H, LEN(S))
         S(I:I) = SYN
  100 CONTINUE
      IF (H .LT. LEN(S)) S(H+1:H+1) = ENDCH
      RETURN
      END
C*********************************************************************
C*  LEFTNB -- THE FIRST NON-BLANK CHARACTER OF S AT OR AFTER K;  0   *
C*            WHEN THERE IS NONE.                                    *
C*********************************************************************
      INTEGER FUNCTION LEFTNB (S, K)
      CHARACTER*(*) S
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
