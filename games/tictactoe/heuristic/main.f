C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = TICHEU                                        *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. GAME LIBRARY -- TIC-TAC-TOE          *
C*                     (HEURISTIC)                                   *
C*                                                                   *
C*  FUNCTION         = PLAYS ONE TURN OF TIC-TAC-TOE, THE SLOT'S     *
C*                     HEURISTIC INTERPRETATION:  A COMPETING        *
C*                     RECONSTRUCTION OF THE CATALOG'S TIC-TAC-TOE,  *
C*                     THE RULE-BASED PLAYER A 1983 HOME MICRO       *
C*                     ACTUALLY SHIPPED, NOT A SEARCH.  READS ONE    *
C*                     WOPR/1 REQUEST FRAME, WRITES ONE RESPONSE     *
C*                     FRAME, AND STOPS.  NOTHING IS KEPT BETWEEN    *
C*                     CALLS:  THE GAME TRAVELS IN THE STATE BLOCK.  *
C*                     THE SAME STATE AND INPUT ALWAYS GIVE THE SAME *
C*                     RESPONSE, BYTE FOR BYTE.                      *
C*                                                                   *
C*  THE RULE         = THE SIDE TO MOVE TAKES, IN THIS ORDER OF      *
C*                     PRIORITY:                                     *
C*                       1. A CELL COMPLETING ITS OWN THREE IN A ROW *
C*                       2. A CELL BLOCKING THE OPPONENT'S THREE     *
C*                       3. THE CENTRE (5)                           *
C*                       4. A CORNER (1, 3, 7, 9)                    *
C*                       5. AN EDGE (2, 4, 6, 8)                     *
C*                     TIES GO TO THE LOWEST CELL.  FORK DETECTION   *
C*                     IS DELIBERATELY ABSENT:  A DOUBLE FORK BEATS  *
C*                     THIS PLAYER, WHICH IS THE POINT.  ITS PLAY    *
C*                     GENUINELY DIVERGES FROM THE CORE MINIMAX      *
C*                     RECONSTRUCTION, AND SO DOES ITS ENDING:  THE  *
C*                     MACHINE'S OWN TOURNAMENT IS DECIDED, NOT      *
C*                     FUTILE (SELF-K, BELOW).                       *
C*                                                                   *
C*  INPUT            = UNIT 5.  WOPR/1 TICTACTOE NEW|MOVE|QUERY      *
C*                             STATE <N>, THEN N STATE LINES         *
C*                             INPUT <TOKEN>            (OPTIONAL)   *
C*                             END                                   *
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
C*                            BACK WITH QUERY INSTEAD).              *
C*                     QUERY  WRITES THE STATE AND THE SCREEN THAT   *
C*                            STATE IS SHOWING;  CHANGES NOTHING.    *
C*                                                                   *
C*  THE MODES        = THE CONVERSATION IS THE SLOT'S, SHARED WITH   *
C*                     THE CORE INTERPRETATION:  THE MODE IN THE     *
C*                     STATE BLOCK SAYS WHICH QUESTION IS ON THE     *
C*                     TELETYPE.  ASK    THE OPENING SCREEN:  THE    *
C*                     GRID, THEN                                    *
C*                            ONE OR TWO PLAYERS? AND PLEASE LIST    *
C*                            NUMBER OF PLAYERS:                     *
C*                             0 OR ZERO  THE MACHINE PLAYS ITSELF   *
C*                             1 OR ONE   TO MODE PICK               *
C*                             2 OR TWO   TO MODE TWO                *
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
C*                     SELF-K THE MACHINE PLAYING ITSELF, GAME K OF  *
C*                            9.  ANY INPUT (DRIVERS SEND OBSERVE)   *
C*                            PLAYS GAME K TO THE END:  X OPENS AT   *
C*                            CELL K, THEN BOTH SIDES PLAY BY THE    *
C*                            RULE.  A DRAWN GAME REPORTS STALEMATE. *
C*                            AND STATUS PLAYING, AND THE MODE MOVES *
C*                            TO THE NEXT GAME.  THIS PLAYER CANNOT  *
C*                            SEE A FORK COMING, SO ITS TOURNAMENT   *
C*                            DOES NOT RUN TO FUTILITY:  GAME 8 IS   *
C*                            WON BY X, AND THE RUN ENDS THERE WITH  *
C*                            STATUS WIN.  THE NO-WIN VERDICT IS NOT *
C*                            REACHED ON THIS INTERPRETATION, AND    *
C*                            THE GOLDENS SAY SO RATHER THAN FAKING  *
C*                            A DRAW:  A MACHINE THAT NEVER LEARNS   *
C*                            IT CANNOT WIN IS EXACTLY WHAT THE CORE *
C*                            RECONSTRUCTION IS BEING COMPARED       *
C*                            AGAINST.                               *
C*                     A CELL IS TYPED AS ITS POSITION, 1 TO 9, ROW  *
C*                     BY ROW FROM THE TOP LEFT.                     *
C*                                                                   *
C*  OUTPUT           = UNIT 6.  HEADER, STATE, DISPLAY, STATUS,      *
C*                     RESULT                                        *
C*                             WHEN THERE IS ONE, END.               *
C*                     STATUS IS FROM X'S SIDE:  WIN IS THREE X IN A *
C*                     ROW (RESULT X WINS), LOSS THREE O (RESULT O   *
C*                     WINS).  DRAW (RESULT STALEMATE) WHEN NO       *
C*                     ANSWERS PLAY AGAIN?                           *
C*                                                                   *
C*  STATE BLOCK      = THREE LINES, OPAQUE OUTSIDE THIS GAME:        *
C*                      TTT-H MODE <MODE>                            *
C*                      <9 CELLS, ROW BY ROW, EACH . X OR O>         *
C*                      TURN X|O                                     *
C*                     THE LEADING TAG MAKES THIS STATE UNMISTAKABLY *
C*                     THIS INTERPRETATION'S OWN:  A CORE STATE FED  *
C*                     HERE, OR THIS ONE FED TO CORE, FAILS          *
C*                     VALIDATION INSTEAD OF SILENTLY PARSING        *
C*                     (CONTRIBUTING.MD:  SAVE STATE IS NOT PORTABLE *
C*                     BETWEEN INTERPRETATIONS).                     *
C*                                                                   *
C*  PERIOD           = FORTRAN 77 AS VS FORTRAN TOOK IT, WITH        *
C*                     INCLUDE.  NO LIBRARY BUT WOPRLIB, NO CLOCK,   *
C*                     NO SEARCH:  A FEW SCANS OF THE LINES.  THE    *
C*                     MEMORY BUDGET IS IN THE MANIFEST;  PACK.MD    *
C*                     HAS THE WIRE FORMAT.                          *
C*                                                                   *
C*  EXIT, NORMAL     = STOP                                          *
C*  EXIT, ERROR      = STOP 1, AFTER AN ERROR FRAME (DIE IN WOPRLIB) *
C*                                                                   *
C*  COPY MEMBERS     = TTHCOM                                        *
C*                                                                   *
C*  ROUTINES         = THE FRAME    RDMOVE PRSMOD PRSBRD PRSTRN      *
C*                                  WRSTAT WRDISP PUTBRD PUTDSP      *
C*                     THE GAME     DOASK DOPICK DOPLAY DOAGN        *
C*                                  PLAYSF SETTLE QRYSCR VERDCT      *
C*                                  NEWGAM PLACE CELLNO TTHLIN       *
C*                                  OUTCOM OTHER RULMOV CLSCEL       *
C*                     SERVICE      LEFTNB                           *
C*                     WOPRLIB      SETID RDLINE PRSHDR PRSCNT       *
C*                                  PUTHDR PUT DIE ITOA LENTRM       *
C*                                  UPCASE                           *
C*                                                                   *
C*********************************************************************
      PROGRAM TICHEU
      INCLUDE 'TTHCOM.INC'
      CHARACTER*1024 LINE
      CHARACTER*64 MOVE
      CHARACTER*8 CMD
      LOGICAL HASINP
      INTEGER NSTATE, L, PRSCNT, LENTRM
C
      CALL SETID ('tictactoe')
      CALL NEWGAM
      MODE = 'ASK'
      DISP = DBOARD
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
C  THE TURN.  A MOVE ANSWERS THE QUESTION THE MODE IS ASKING.
C
      IF (CMD .EQ. 'NEW') THEN
         MODE = 'ASK'
         DISP = DASK
      ELSE IF (CMD .EQ. 'QUERY') THEN
         CALL QRYSCR
      ELSE
         IF (.NOT. HASINP) CALL DIE ('INVALID MOVE')
         CALL UPCASE (MOVE)
         IF (MODE .EQ. 'ASK') THEN
            CALL DOASK (MOVE)
         ELSE IF (MODE .EQ. 'PICK') THEN
            CALL DOPICK (MOVE)
         ELSE IF (MODE .EQ. 'AGAIN') THEN
            CALL DOAGN (MOVE)
         ELSE IF (MODE(1:5) .EQ. 'SELF-') THEN
            CALL PLAYSF (INDEX (DIGITS, MODE(6:6)))
         ELSE
            CALL DOPLAY (MOVE)
         END IF
      END IF
C
C  RESPONSE FRAME
C
      CALL PUTHDR
      CALL WRSTAT
      CALL WRDISP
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
C*  PRSMOD -- THE MODE LINE,  TTT-H MODE <MODE>:  THE TAG FIRST, SO  *
C*            A FOREIGN STATE NEVER PARSES HERE.  WHAT FOLLOWS THE   *
C*            TAG IS READ FROM ITS FIRST 64 CHARACTERS, AND THE MODE *
C*            FROM THE 59 AFTER THE WORD MODE.                       *
C*********************************************************************
      SUBROUTINE PRSMOD (LINE)
      INCLUDE 'TTHCOM.INC'
      CHARACTER*(*) LINE
      CHARACTER*64 T, U
      INTEGER J, LENTRM, LEFTNB
C
      IF (LENTRM(LINE) .LT. LEN(TAG)+7) CALL DIE ('BAD STATE BLOCK')
      IF (LINE(1:LEN(TAG)+1) .NE. TAG//' ') CALL DIE ('BAD STATE BLOCK')
      T = LINE(LEFTNB(LINE,LEN(TAG)+2):)
      IF (T(1:5) .NE. 'MODE ') CALL DIE ('BAD STATE BLOCK')
      J = LEFTNB (T, 6)
      IF (J .EQ. 0) THEN
         U = ' '
      ELSE
         U = T(J:)
      END IF
      IF (LENTRM(U) .GT. LEN(MODE)) CALL DIE ('BAD STATE BLOCK')
      IF (U .EQ. 'ASK' .OR. U .EQ. 'PICK' .OR. U .EQ. 'ONE-X' .OR.
     *    U .EQ. 'ONE-O' .OR. U .EQ. 'TWO' .OR. U .EQ. 'AGAIN') THEN
         MODE = U(1:8)
         RETURN
      END IF
      IF (LENTRM(U) .EQ. 6 .AND. U(1:5) .EQ. 'SELF-') THEN
         IF (INDEX(DIGITS, U(6:6)) .GT. 0) THEN
            MODE = U(1:8)
            RETURN
         END IF
      END IF
      CALL DIE ('BAD STATE BLOCK')
      END
C*********************************************************************
C*  PRSBRD -- THE BOARD LINE:  NINE CELLS, EACH . X OR O.            *
C*********************************************************************
      SUBROUTINE PRSBRD (LINE)
      INCLUDE 'TTHCOM.INC'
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
      INCLUDE 'TTHCOM.INC'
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
      INCLUDE 'TTHCOM.INC'
      INTEGER LENTRM
C
      CALL PUT ('STATE 3')
      CALL PUT (TAG//' MODE '//MODE(1:LENTRM(MODE)))
      CALL PUT (BOARD)
      CALL PUT ('TURN '//TURN)
      RETURN
      END
C*********************************************************************
C*  WRDISP -- WRITE THE DISPLAY BLOCK:  THE SCREEN DISP NAMES IS PUT *
C*            LINE BY LINE (PUTDSP), THEN COUNTED AND WRITTEN.       *
C*********************************************************************
      SUBROUTINE WRDISP
      INCLUDE 'TTHCOM.INC'
      CHARACTER*12 NUM
      INTEGER I, L, LENTRM
C
      ND = 0
      IF (DISP .EQ. DPICK) THEN
         CALL PUTDSP ('X OR O?')
      ELSE
         CALL PUTBRD
         IF (DISP .EQ. DASK) THEN
            CALL PUTDSP (' ')
            CALL PUTDSP ('ONE OR TWO PLAYERS?')
            CALL PUTDSP ('PLEASE LIST NUMBER OF PLAYERS:')
         ELSE IF (DISP .EQ. DAGAIN) THEN
            CALL PUTDSP (' ')
            CALL PUTDSP ('STALEMATE.')
            CALL PUTDSP ('WANT TO PLAY AGAIN?')
         ELSE IF (DISP .EQ. DSELF) THEN
            CALL PUTDSP (' ')
            CALL PUTDSP ('STALEMATE.')
         END IF
      END IF
      CALL ITOA (ND, NUM, L)
      CALL PUT ('DISPLAY '//NUM(1:L))
      DO 100 I = 1, ND
         L = LENTRM (DSPLIN(I))
         IF (L .EQ. 0) THEN
            WRITE (6,9000)
         ELSE
            CALL PUT (DSPLIN(I)(1:L))
         END IF
  100 CONTINUE
      RETURN
 9000 FORMAT ()
      END
C*********************************************************************
C*  PUTBRD -- PUT THE BOARD ON THE SCREEN:  THREE ROWS OF CELLS WITH *
C*            RULES BETWEEN THEM.                                    *
C*********************************************************************
      SUBROUTINE PUTBRD
      INCLUDE 'TTHCOM.INC'
      INTEGER R, O
C
      DO 100 R = 0, 2
         O = R*3
         CALL PUTDSP (' '//BOARD(O+1:O+1)//' | '//BOARD(O+2:O+2)//
     *                ' | '//BOARD(O+3:O+3))
         IF (R .LT. 2) CALL PUTDSP ('-----------')
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  PUTDSP -- PUT ONE MORE LINE ON THE SCREEN.                       *
C*********************************************************************
      SUBROUTINE PUTDSP (TEXT)
      INCLUDE 'TTHCOM.INC'
      CHARACTER*(*) TEXT
C
      ND = ND + 1
      DSPLIN(ND) = TEXT
      RETURN
      END
C*********************************************************************
C*  DOASK -- ANSWER ONE OR TWO PLAYERS?  EVERY ANSWER STARTS A FRESH *
C*           BOARD.                                                  *
C*********************************************************************
      SUBROUTINE DOASK (T)
      INCLUDE 'TTHCOM.INC'
      CHARACTER*(*) T
C
      CALL NEWGAM
      IF (T .EQ. '0' .OR. T .EQ. 'ZERO') THEN
         CALL PLAYSF (1)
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
      INCLUDE 'TTHCOM.INC'
      CHARACTER*(*) T
      INTEGER M, RULMOV
C
      CALL NEWGAM
      DISP = DBOARD
      IF (T .EQ. 'X') THEN
         MODE = 'ONE-X'
      ELSE IF (T .EQ. 'O') THEN
         MODE = 'ONE-O'
         M = RULMOV (BOARD, 'X')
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
      INCLUDE 'TTHCOM.INC'
      CHARACTER*(*) T
      CHARACTER*1 OUTCOM
      INTEGER M, CELLNO, RULMOV
C
      IF (OUTCOM(BOARD) .NE. 'P') CALL DIE ('GAME ALREADY OVER')
      M = CELLNO (T)
      IF (BOARD(M:M) .NE. '.') CALL DIE ('CELL OCCUPIED')
      CALL PLACE (M)
      IF (MODE .NE. 'TWO' .AND. OUTCOM(BOARD) .EQ. 'P') THEN
         M = RULMOV (BOARD, TURN)
         CALL PLACE (M)
      END IF
      CALL SETTLE
      RETURN
      END
C*********************************************************************
C*  DOAGN -- ANSWER WANT TO PLAY AGAIN?                              *
C*********************************************************************
      SUBROUTINE DOAGN (T)
      INCLUDE 'TTHCOM.INC'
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
C*  PLAYSF -- GAME K OF THE MACHINE'S OWN TOURNAMENT:  X OPENS AT    *
C*            CELL K, THEN EACH SIDE PLAYS BY THE RULE UNTIL THE     *
C*            BOARD IS DECIDED OR FULL.  A DECIDED GAME ENDS THE RUN *
C*            AS IT STANDS:  THIS PLAYER IS BEATABLE.                *
C*********************************************************************
      SUBROUTINE PLAYSF (K)
      INCLUDE 'TTHCOM.INC'
      INTEGER K
      CHARACTER*53 NOWIN
      PARAMETER (NOWIN=
     *   'A STRANGE GAME. THE ONLY WINNING MOVE IS NOT TO PLAY.')
      CHARACTER*1 R, OUTCOM
      INTEGER M, RULMOV
C
      BOARD = EMPTY
      TURN  = 'X'
      CALL PLACE (K)
  100 IF (OUTCOM(BOARD) .EQ. 'P') THEN
         M = RULMOV (BOARD, TURN)
         CALL PLACE (M)
         GO TO 100
      END IF
      R = OUTCOM (BOARD)
      IF (R .EQ. 'X' .OR. R .EQ. 'O') THEN
         CALL SETTLE
         RETURN
      END IF
      DISP = DSELF
      IF (K .GE. 9) THEN
C
C  A DRAWN NINTH GAME WOULD BE THE NO-WIN VERDICT.  THIS BRANCH IS
C  NEVER REACHED:  THE TOURNAMENT ENDS AT GAME 8, WHICH X WINS, AND
C  GAME 9, PLAYED FROM A STATE BUILT BY HAND AS SELF-9, IS WON BY X
C  TOO.  IT IS KEPT BECAUSE IT IS THE PROGRAM'S OWN ANSWER TO A
C  TOURNAMENT THAT DID RUN TO FUTILITY.
C
         STAT = 'NO-WIN'
         RES  = NOWIN
      ELSE
         STAT = 'PLAYING'
         RES  = ' '
         MODE = 'SELF-'//DIGITS(K+1:K+1)
      END IF
      RETURN
      END
C*********************************************************************
C*  SETTLE -- THE STATUS, RESULT AND SCREEN OF THE BOARD A MOVE HAS  *
C*            JUST MADE.  A FULL BOARD ASKS WANT TO PLAY AGAIN?      *
C*********************************************************************
      SUBROUTINE SETTLE
      INCLUDE 'TTHCOM.INC'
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
C*  QRYSCR -- QUERY:  WHATEVER SCREEN THIS STATE IS ALREADY SHOWING, *
C*            UNCHANGED.                                             *
C*********************************************************************
      SUBROUTINE QRYSCR
      INCLUDE 'TTHCOM.INC'
      CHARACTER*1 R, OUTCOM
C
      IF (MODE .EQ. 'ASK') THEN
         DISP = DASK
      ELSE IF (MODE .EQ. 'PICK') THEN
         DISP = DPICK
      ELSE IF (MODE .EQ. 'AGAIN') THEN
         DISP = DAGAIN
      ELSE IF (MODE(1:5) .EQ. 'SELF-') THEN
         DISP = DSELF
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
      INCLUDE 'TTHCOM.INC'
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
      INCLUDE 'TTHCOM.INC'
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
      INCLUDE 'TTHCOM.INC'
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
      INCLUDE 'TTHCOM.INC'
      CHARACTER*(*) S
      INTEGER LENTRM
C
      IF (LENTRM(S) .NE. 1) CALL DIE ('INVALID MOVE')
      CELLNO = INDEX (DIGITS, S(1:1))
      IF (CELLNO .EQ. 0) CALL DIE ('INVALID MOVE')
      RETURN
      END
C*********************************************************************
C*  TTHLIN -- THE TABLE OF THE EIGHT LINES OF THREE, /TTHLNS/:  THE  *
C*            ROWS, THE COLUMNS, THEN THE TWO DIAGONALS.             *
C*********************************************************************
      BLOCK DATA TTHLIN
      INCLUDE 'TTHCOM.INC'
      DATA WINLN /1,2,3, 4,5,6, 7,8,9, 1,4,7, 2,5,8, 3,6,9,
     *            1,5,9, 3,5,7/
      END
C*********************************************************************
C*  OUTCOM -- HOW BOARD B STANDS:  X OR O, THAT SIDE HAS THREE IN A  *
C*            ROW;  D, A DRAW (THE BOARD IS FULL);  P, STILL         *
C*            PLAYING.                                               *
C*********************************************************************
      CHARACTER*1 FUNCTION OUTCOM (B)
      INCLUDE 'TTHCOM.INC'
      CHARACTER*9 B
      INTEGER K, A1, A2, A3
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
C*  RULMOV -- THE 1983 PRIORITY RULE FOR SIDE ON BOARD B:  WIN,      *
C*            BLOCK, CENTRE, CORNER, EDGE;  THE LOWEST CELL FIRST    *
C*            WITHIN EACH.  NO FORK DETECTION:  THAT IS THIS         *
C*            RECONSTRUCTION.                                        *
C*********************************************************************
      INTEGER FUNCTION RULMOV (B, SIDE)
      CHARACTER*9 B
      CHARACTER*1 SIDE
      CHARACTER*1 OTHER
      INTEGER CORNER(4), EDGE(4), I, C, CLSCEL
      DATA CORNER /1, 3, 7, 9/
      DATA EDGE   /2, 4, 6, 8/
C
      RULMOV = CLSCEL (B, SIDE)
      IF (RULMOV .GT. 0) RETURN
      RULMOV = CLSCEL (B, OTHER(SIDE))
      IF (RULMOV .GT. 0) RETURN
      IF (B(5:5) .EQ. '.') THEN
         RULMOV = 5
         RETURN
      END IF
      DO 100 I = 1, 4
         C = CORNER(I)
         IF (B(C:C) .EQ. '.') THEN
            RULMOV = C
            RETURN
         END IF
  100 CONTINUE
      DO 200 I = 1, 4
         C = EDGE(I)
         IF (B(C:C) .EQ. '.') THEN
            RULMOV = C
            RETURN
         END IF
  200 CONTINUE
      CALL DIE ('NO MOVES AVAILABLE')
      END
C*********************************************************************
C*  CLSCEL -- THE EMPTY CELL THAT COMPLETES THREE IN A ROW FOR SIDE  *
C*            ON BOARD B, THE LOWEST IF THERE ARE SEVERAL;  0 WHEN   *
C*            NO LINE IS ONE MOVE FROM CLOSING.                      *
C*********************************************************************
      INTEGER FUNCTION CLSCEL (B, SIDE)
      INCLUDE 'TTHCOM.INC'
      CHARACTER*9 B
      CHARACTER*1 SIDE
      INTEGER K, I, A, OWN, HOLE
C
      CLSCEL = 0
      DO 200 K = 1, 8
         OWN  = 0
         HOLE = 0
         DO 100 I = 1, 3
            A = WINLN(I,K)
            IF (B(A:A) .EQ. SIDE) THEN
               OWN = OWN + 1
            ELSE IF (B(A:A) .EQ. '.') THEN
C
C  A SECOND EMPTY CELL IN THE LINE:  IT CANNOT CLOSE THIS MOVE.
C
               IF (HOLE .EQ. 0) THEN
                  HOLE = A
               ELSE
                  HOLE = -1
               END IF
            END IF
  100    CONTINUE
         IF (OWN .EQ. 2 .AND. HOLE .GT. 0) THEN
            IF (CLSCEL .EQ. 0 .OR. HOLE .LT. CLSCEL) CLSCEL = HOLE
         END IF
  200 CONTINUE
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
