C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = GINRUM                                        *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. GAME LIBRARY -- GIN RUMMY            *
C*                                                                   *
C*  FUNCTION         = PLAYS ONE TURN OF HEADS-UP STANDARD GIN RUMMY *
C*                     AGAINST W.O.P.R.  READS ONE WOPR/1 REQUEST    *
C*                     FRAME, WRITES ONE RESPONSE FRAME, AND STOPS.  *
C*                     NO NETWORK, NO FILES, NOTHING KEPT BETWEEN    *
C*                     CALLS:  THE GAME TRAVELS IN THE STATE BLOCK.  *
C*                     THE SAME STATE AND INPUT ALWAYS GIVE THE SAME *
C*                     RESPONSE, BYTE FOR BYTE.                      *
C*                                                                   *
C*  INPUT            = UNIT 5.  WOPR/1 GIN-RUMMY NEW|MOVE|QUERY      *
C*                              STATE <N>, THEN N STATE LINES        *
C*                              INPUT <MOVE>       (OPTIONAL)        *
C*                              END                                  *
C*                     NEW    A FRESH MATCH, 0-0, AWAITING DEAL.     *
C*                            STATE 0.                               *
C*                     MOVE   NEEDS AN INPUT LINE:  DEAL, DRAW (FROM *
C*                            THE STOCK), TAKE (THE TOP OF THE       *
C*                            PILE), DISCARD <CARD>, OR KNOCK <CARD> *
C*                            (DISCARD IT AND KNOCK).  ONE PLAYER:   *
C*                            W.O.P.R. ANSWERS IN THE SAME FRAME, SO *
C*                            A MOVE WITHOUT AN INPUT LINE IS AN     *
C*                            ERROR.                                 *
C*                     QUERY  WRITES STATE AND DISPLAY;  CHANGES     *
C*                            NOTHING.                               *
C*                                                                   *
C*  OUTPUT           = UNIT 6.  HEADER, STATE, DISPLAY, STATUS,      *
C*                     RESULT WHEN THE MATCH IS OVER, END.           *
C*                     STATUS IS THE PLAYER'S;  RESULT NAMES THE     *
C*                     WINNER.                                       *
C*                     A WELL-FORMED MOVE THAT BREAKS A RULE (AN     *
C*                     ILLEGAL KNOCK, A CARD NOT HELD, A VERB OF THE *
C*                     WRONG PHASE) IS REFUSED IN THE GAME:  STATUS  *
C*                     PLAYING, A LINE SAYING WHY, THE STATE         *
C*                     UNCHANGED.  ONLY A MALFORMED REQUEST GETS AN  *
C*                     ERROR FRAME.                                  *
C*                                                                   *
C*  STATE BLOCK      = EIGHT LINES, OPAQUE OUTSIDE THIS GAME:        *
C*                     HAND <N>            THE HAND IN PLAY, OR      *
C*                                         THE NEXT TO DEAL          *
C*                     SCORE <YOU> <WOPR>  THE MATCH SCORE           *
C*                     PHASE IDLE|DRAW|DISCARD                       *
C*                     TOOK <CARD>|-       TAKEN FROM THE PILE       *
C*                     PHAND <CARDS>|-     THE PLAYER'S HAND         *
C*                     WHAND <CARDS>|-     W.O.P.R.'S HAND           *
C*                     PILE <K> <CARDS>    THE PILE, TOP FIRST       *
C*                     DECK <K> <CARDS>    THE STOCK, NEXT DRAW      *
C*                                         FIRST                     *
C*                     A CARD IS RANK THEN SUIT:  RANKS A 2-9 T J Q  *
C*                     K (T = TEN), SUITS C D H S, AS IN  PHAND AC   *
C*                     TD.  IDLE HOLDS NO CARDS.  DRAW HOLDS TEN IN  *
C*                     EACH HAND AND A PILE.  DISCARD HOLDS ELEVEN   *
C*                     FOR THE PLAYER AND TEN FOR W.O.P.R.  A PILE   *
C*                     LINE CARRIES AT MOST 32 CARDS, A DECK LINE    *
C*                     31.  THE HAND NUMBER MAY HAVE TEN DIGITS (UP  *
C*                     TO 2147483647);  A SCORE OR A COUNT HAS AT    *
C*                     MOST NINE.  A CARD SHOWN TWICE IS NOT LOOKED  *
C*                     FOR:  A HAND-BUILT STATE IS PLAYED AS IT      *
C*                     STANDS.                                       *
C*                                                                   *
C*  HOUSE RULES      = STANDARD GIN RUMMY, WITH THE SIMPLIFICATIONS  *
C*                     MARKED (S).                                   *
C*                     TEN CARDS EACH;  ONE UPCARD STARTS THE PILE.  *
C*                     (S) THE UPCARD IS NOT OFFERED FIRST:  THE     *
C*                     PLAYER SIMPLY MOVES FIRST EVERY HAND.         *
C*                     A TURN IS DRAW OR TAKE, THEN DISCARD OR       *
C*                     KNOCK.  THE CARD TAKEN FROM THE PILE MAY NOT  *
C*                     BE DISCARDED THE SAME TURN.                   *
C*                     KNOCK WHEN THE TEN CARDS KEPT HOLD 10 OR LESS *
C*                     DEADWOOD.  GIN IS 0 DEADWOOD.                 *
C*                     A KNOCK SCORES THE DEADWOOD DIFFERENCE TO THE *
C*                     KNOCKER.  AN UNDERCUT (THE DEFENDER, AFTER    *
C*                     LAYOFFS, AT OR BELOW THE KNOCKER) SCORES THE  *
C*                     DIFFERENCE AND 25 TO THE DEFENDER.  GIN       *
C*                     SCORES THE DEFENDER'S DEADWOOD AND 25, AND    *
C*                     ALLOWS NO LAYOFFS.                            *
C*                     LAYOFFS ARE MADE FOR BOTH SIDES, AS WELL AS   *
C*                     THEY CAN BE, AND THE KNOCKER MELDS TO BLOCK   *
C*                     THEM (KNKLAY IN MELD SAYS HOW).               *
C*                     (S) THE HAND IS VOID, NO SCORE, WHEN THE      *
C*                     STOCK IS DOWN TO 2 AS A SIDE WOULD BEGIN ITS  *
C*                     TURN, EVEN THOUGH A TAKE FROM THE PILE WOULD  *
C*                     STILL BE POSSIBLE.                            *
C*                     MATCH TO 100.  (S) NO LINE, BOX OR GAME       *
C*                     BONUS.                                        *
C*                     ACES LOW:  A-2-3 IS A RUN, Q-K-A IS NOT.  AN  *
C*                     ACE COUNTS 1, A FACE CARD 10.                 *
C*                                                                   *
C*  W.O.P.R.         = SEES ITS OWN HAND AND THE TOP OF THE PILE,    *
C*                     AND NOTHING ELSE.  IT TAKES THE TOP CARD ONLY *
C*                     IF THAT CARD FORMS OR EXTENDS A MELD AT ONCE  *
C*                     (TWO OF ITS RANK HELD, OR TWO NEIGHBOURS IN   *
C*                     ITS SUIT);  OTHERWISE IT DRAWS FROM THE       *
C*                     STOCK.  IT KNOCKS AS SOON AS IT LEGALLY CAN,  *
C*                     DISCARDING THE CARD THAT LEAVES THE LEAST     *
C*                     DEADWOOD (THE FIRST IN HAND ORDER ON A TIE).  *
C*                     OTHERWISE IT SHEDS ITS HIGHEST-VALUE DEADWOOD *
C*                     CARD (TIES:  THE HIGHER RANK, THEN THE HIGHER *
C*                     SUIT, C D H S).  IT NEVER DISCARDS THE CARD   *
C*                     IT HAS JUST TAKEN.                            *
C*                                                                   *
C*  THE MELDS        = THE LEAST DEADWOOD IS FOUND BY EXHAUSTIVE     *
C*                     SEARCH (MSOLVE IN MELD):  EVERY CANDIDATE SET *
C*                     (THREE OR FOUR OF A RANK) AND RUN (THREE OR   *
C*                     MORE IN A SUIT) IN THE HAND, THEN EVERY       *
C*                     COMBINATION OF DISJOINT CANDIDATES.  A TIE    *
C*                     KEEPS THE FIRST FOUND, SETS BY RANK COMING    *
C*                     BEFORE RUNS BY SUIT AND START:  EXPLICIT AND  *
C*                     DETERMINISTIC.                                *
C*                                                                   *
C*  THE SHUFFLE      = FISHER-YATES, DRIVEN BY LEHMER'S GENERATOR    *
C*                     (LCGNXT IN WOPRLIB), SEEDED AT THE DEAL FROM  *
C*                     THE HAND NUMBER AND BOTH SCORES, NEVER FROM A *
C*                     CLOCK.  THE STOCK AND THE PILE RIDE IN THE    *
C*                     STATE BLOCK, SO EVERY DRAW IS REPRODUCIBLE.   *
C*                                                                   *
C*  PERIOD           = FORTRAN 77 AS VS FORTRAN TOOK IT, WITH        *
C*                     INCLUDE AND THE MIL-STD-1753 BIT FUNCTIONS    *
C*                     (IAND, IOR, BTEST, IBSET) FOR THE MELD MASKS. *
C*                     NO RECURSION:  THE MELD SEARCH IS THREE       *
C*                     NESTED LOOPS, SINCE NO HAND HOLDS A FOURTH    *
C*                     MELD.  NO LIBRARY BUT WOPRLIB, NO CLOCK.  THE *
C*                     MEMORY BUDGET IS IN THE MANIFEST;  PACK.MD    *
C*                     HAS THE WIRE FORMAT.                          *
C*                                                                   *
C*  SOURCE           = THREE FILES:  MAIN (THIS ONE), THE FRAME AND  *
C*                     THE PLAY;  MELD, THE MELD SOLVER AND THE      *
C*                     LAYOFFS;  CARDS, THE CARD AND HAND SERVICES.  *
C*                     HARNESS/BUILD.SH COMPILES ALL THREE.          *
C*                                                                   *
C*  EXIT, NORMAL     = STOP                                          *
C*  EXIT, ERROR      = STOP 1, AFTER AN ERROR FRAME (DIE IN WOPRLIB) *
C*                                                                   *
C*  COPY MEMBERS     = GINPRM GINCOM MELDCM                          *
C*                                                                   *
C*  ROUTINES         = THE FRAME    RDSTAT STNUM STCRDS STSTK        *
C*                                  CHKSTA GETINP WRSTAT WRSTK       *
C*                                  WRDISP                           *
C*                     THE GAME     DOMOVE DEAL DRWSTK TAKPIL        *
C*                                  PLDISC WTURN WDRAW TAKMLD        *
C*                                  WKNOCK WSHED KNOCK FINISH VOID   *
C*                                  SHWNEW SHWQRY                    *
C*                     SERVICE      ADD ADDHND ADDSTK ADDSCR CTOI10  *
C*                     IN MELD      MSOLVE KNKLAY MBUILD MADD MSRCH  *
C*                                  MVISIT LOTRY MDESC DEADOF        *
C*                                  LAYOFF                           *
C*                     IN CARDS     TOPILE POP HNDEXC SORT FNDCRD    *
C*                                  CRDNUM CRDLIN CARDST RANKOF      *
C*                                  SUITOF CARDVL                    *
C*                     WOPRLIB      SETID RDLINE PRSHDR PRSCNT       *
C*                                  PUTHDR PUT DIE NXTTOK CTOI       *
C*                                  ITOA LENTRM LCGNXT               *
C*                                                                   *
C*********************************************************************
      PROGRAM GINRUM
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      CHARACTER*1024 LINE
      CHARACTER*64 MOVE
      CHARACTER*8 CMD
      LOGICAL HASINP
      INTEGER NSTATE, PRSCNT
C
      CALL SETID ('gin-rummy')
      HANDNO = 1
      PSCORE = 0
      WSCORE = 0
      PHASE  = 'IDLE'
      TOOK   = 0
      NPH    = 0
      NWH    = 0
      NPILE  = 0
      NDECK  = 0
      NDISP  = 0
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
         IF (NSTATE .NE. NSTLIN) CALL DIE ('BAD STATE BLOCK')
         CALL RDSTAT
         CALL CHKSTA
      END IF
C
C  OPTIONAL INPUT LINE, THEN END
C
      CALL GETINP (MOVE, HASINP)
C
C  THE TURN.  NEW AND QUERY CHANGE NOTHING.
C
      IF (CMD .EQ. 'NEW') THEN
         CALL SHWNEW
      ELSE IF (CMD .EQ. 'QUERY') THEN
         CALL SHWQRY
      ELSE
         IF (.NOT. HASINP) CALL DIE ('INPUT REQUIRED')
         CALL DOMOVE (MOVE)
      END IF
C
C  RESPONSE FRAME.  THE MATCH IS DECIDED ONLY BETWEEN HANDS.
C
      CALL PUTHDR
      CALL WRSTAT
      CALL WRDISP
      IF (PHASE .EQ. 'IDLE' .AND. PSCORE .GE. GOAL) THEN
         CALL PUT ('STATUS WIN')
         CALL PUT ('RESULT PLAYER WINS')
      ELSE IF (PHASE .EQ. 'IDLE' .AND. WSCORE .GE. GOAL) THEN
         CALL PUT ('STATUS LOSS')
         CALL PUT ('RESULT WOPR WINS')
      ELSE
         CALL PUT ('STATUS PLAYING')
      END IF
      CALL PUT ('END')
      STOP
      END
C*********************************************************************
C*  RDSTAT -- READ THE EIGHT STATE LINES, IN ORDER.  ANY LINE THAT   *
C*            IS NOT WHAT IT SHOULD BE IS AN ERROR, BAD STATE.       *
C*********************************************************************
      SUBROUTINE RDSTAT
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      CHARACTER*1024 LINE
      CHARACTER*200 BUF
      INTEGER POS, IB, IE, STNUM, CTOI, LENTRM, CRDNUM
C
C  HAND <N>,  N AT LEAST 1
C
      CALL RDLINE (LINE)
      HANDNO = STNUM (LINE, 'HAND ')
      IF (HANDNO .LT. 1) CALL DIE ('BAD STATE')
C
C  SCORE <PLAYER> <WOPR>,  TWO NUMBERS AND NOTHING AFTER THEM
C
      CALL RDLINE (LINE)
      IF (LENTRM(LINE) .LT. 7 .OR. LINE(1:6) .NE. 'SCORE ')
     *   CALL DIE ('BAD STATE')
      POS = 7
      CALL NXTTOK (LINE, POS, IB, IE)
      PSCORE = CTOI (LINE(IB:IE))
      CALL NXTTOK (LINE, POS, IB, IE)
      IF (IB .EQ. 0) CALL DIE ('BAD STATE')
      WSCORE = CTOI (LINE(IB:IE))
      CALL NXTTOK (LINE, POS, IB, IE)
      IF (IB .NE. 0 .OR. PSCORE .LT. 0 .OR. WSCORE .LT. 0)
     *   CALL DIE ('BAD STATE')
C
C  PHASE IDLE|DRAW|DISCARD.  THE WORD IS READ INTO EIGHT CHARACTERS,
C  SO WHATEVER FOLLOWS IT PAST THE EIGHTH IS NOT SEEN.
C
      CALL RDLINE (LINE)
      IF (LENTRM(LINE) .LT. 7 .OR. LINE(1:6) .NE. 'PHASE ')
     *   CALL DIE ('BAD STATE')
      POS = 7
      CALL NXTTOK (LINE, POS, IB, IE)
      PHASE = LINE(IB:)
      IF (PHASE .NE. 'IDLE' .AND. PHASE .NE. 'DRAW' .AND.
     *    PHASE .NE. 'DISCARD') CALL DIE ('BAD STATE')
C
C  TOOK <CARD>|-.  WHAT FOLLOWS IS READ INTO 200 CHARACTERS.
C
      CALL RDLINE (LINE)
      IF (LENTRM(LINE) .LT. 6 .OR. LINE(1:5) .NE. 'TOOK ')
     *   CALL DIE ('BAD STATE')
      POS = 6
      CALL NXTTOK (LINE, POS, IB, IE)
      BUF = LINE(IB:)
      IF (BUF .EQ. '-') THEN
         TOOK = 0
      ELSE
         TOOK = CRDNUM (BUF)
         IF (TOOK .EQ. 0) CALL DIE ('BAD STATE')
      END IF
C
C  THE TWO HANDS, THE PILE AND THE STOCK
C
      CALL RDLINE (LINE)
      CALL STCRDS (LINE, 'PHAND ', PHAND, NPH)
      CALL RDLINE (LINE)
      CALL STCRDS (LINE, 'WHAND ', WHAND, NWH)
      CALL RDLINE (LINE)
      CALL STSTK (LINE, 'PILE ', PILE, NPILE, MXPILE)
      CALL RDLINE (LINE)
      CALL STSTK (LINE, 'DECK ', DECK, NDECK, MXDECK)
      RETURN
      END
C*********************************************************************
C*  STNUM -- THE NUMBER ON A STATE LINE  <KEY><N>.  KEY CARRIES ITS  *
C*           OWN TRAILING BLANK, AS IN  'HAND '.  (PRSINT IN         *
C*           WOPRLIB, WITH THIS GAME'S ERROR TEXT, AND TEN DIGITS:   *
C*           CTOI10.)                                                *
C*********************************************************************
      INTEGER FUNCTION STNUM (LINE, KEY)
      CHARACTER*(*) LINE, KEY
      INTEGER K, LENTRM, CTOI10
C
      K = LEN (KEY)
      IF (LENTRM(LINE) .LE. K .OR. LINE(1:K) .NE. KEY)
     *   CALL DIE ('BAD STATE')
      STNUM = CTOI10 (LINE(K+1:))
      IF (STNUM .LT. 0) CALL DIE ('BAD STATE')
      RETURN
      END
C*********************************************************************
C*  STCRDS -- A HAND LINE,  <KEY><CARDS>:  AT MOST ELEVEN            *
C*            TWO-CHARACTER CARDS WITH BLANKS BETWEEN, OR - FOR NO   *
C*            HAND.                                                  *
C*********************************************************************
      SUBROUTINE STCRDS (LINE, KEY, H, N)
      INCLUDE 'GINPRM.INC'
      CHARACTER*(*) LINE, KEY
      INTEGER H(NHAND), N, K, C, POS, IB, IE, LENTRM, CRDNUM
C
      K = LEN (KEY)
      N = 0
      IF (LENTRM(LINE) .LE. K .OR. LINE(1:K) .NE. KEY)
     *   CALL DIE ('BAD STATE')
      POS = K + 1
      CALL NXTTOK (LINE, POS, IB, IE)
      IF (LINE(IB:IE) .EQ. '-') THEN
         CALL NXTTOK (LINE, POS, IB, IE)
         IF (IB .EQ. 0) RETURN
         CALL DIE ('BAD STATE')
      END IF
  100 IF (IB .NE. 0) THEN
         C = CRDNUM (LINE(IB:IE))
         IF (C .EQ. 0 .OR. N .GE. NHAND) CALL DIE ('BAD STATE')
         N = N + 1
         H(N) = C
         CALL NXTTOK (LINE, POS, IB, IE)
         GO TO 100
      END IF
      RETURN
      END
C*********************************************************************
C*  STSTK -- A PILE OR DECK LINE,  <KEY><K> <CARDS>:  A COUNT OF AT  *
C*           MOST MAXN, THEN EXACTLY THAT MANY CARDS.                *
C*********************************************************************
      SUBROUTINE STSTK (LINE, KEY, ARR, N, MAXN)
      CHARACTER*(*) LINE, KEY
      INTEGER ARR(*), N, MAXN, K, I, POS, IB, IE, LENTRM, CTOI, CRDNUM
C
      K = LEN (KEY)
      IF (LENTRM(LINE) .LE. K .OR. LINE(1:K) .NE. KEY)
     *   CALL DIE ('BAD STATE')
      POS = K + 1
      CALL NXTTOK (LINE, POS, IB, IE)
      N = CTOI (LINE(IB:IE))
      IF (N .LT. 0 .OR. N .GT. MAXN) CALL DIE ('BAD STATE')
      DO 100 I = 1, N
         CALL NXTTOK (LINE, POS, IB, IE)
         IF (IB .EQ. 0) CALL DIE ('BAD STATE')
         ARR(I) = CRDNUM (LINE(IB:IE))
         IF (ARR(I) .EQ. 0) CALL DIE ('BAD STATE')
  100 CONTINUE
      CALL NXTTOK (LINE, POS, IB, IE)
      IF (IB .NE. 0) CALL DIE ('BAD STATE')
      RETURN
      END
C*********************************************************************
C*  CHKSTA -- THE STATE MUST AGREE WITH ITS PHASE:  NO CARDS WHEN    *
C*            IDLE;  TEN EACH, A PILE AND NOTHING TAKEN WHEN THE     *
C*            PLAYER MUST DRAW;  ELEVEN AND TEN WHEN THE PLAYER MUST *
C*            DISCARD.                                               *
C*********************************************************************
      SUBROUTINE CHKSTA
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
C
      IF (PHASE .EQ. 'IDLE') THEN
         IF (NPH .NE. 0 .OR. NWH .NE. 0) CALL DIE ('BAD STATE')
         IF (NPILE .NE. 0 .OR. NDECK .NE. 0) CALL DIE ('BAD STATE')
         IF (TOOK .NE. 0) CALL DIE ('BAD STATE')
      ELSE IF (PHASE .EQ. 'DRAW') THEN
         IF (NPH .NE. NDEAL .OR. NWH .NE. NDEAL)
     *      CALL DIE ('BAD STATE')
         IF (NPILE .LT. 1) CALL DIE ('BAD STATE')
         IF (TOOK .NE. 0) CALL DIE ('BAD STATE')
      ELSE
         IF (NPH .NE. NHAND .OR. NWH .NE. NDEAL)
     *      CALL DIE ('BAD STATE')
      END IF
      RETURN
      END
C*********************************************************************
C*  GETINP -- READ WHAT FOLLOWS THE STATE BLOCK:  AN OPTIONAL INPUT  *
C*            <TEXT> LINE, THEN END.  MOVE GETS THE TEXT, LEFT-      *
C*            JUSTIFIED, CUT AT ITS LENGTH;  HASINP SAYS WHETHER THE *
C*            LINE WAS THERE.  (RDINP IN WOPRLIB, WITH THIS GAME'S   *
C*            ERROR TEXT FOR AN EMPTY INPUT LINE.)                   *
C*********************************************************************
      SUBROUTINE GETINP (MOVE, HASINP)
      CHARACTER*(*) MOVE
      LOGICAL HASINP
      CHARACTER*1024 LINE
      INTEGER I, LENTRM
C
      MOVE   = ' '
      HASINP = .FALSE.
      CALL RDLINE (LINE)
      IF (LINE(1:6) .EQ. 'INPUT ') THEN
         IF (LENTRM(LINE) .LT. 7) CALL DIE ('INVALID COMMAND')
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
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      CHARACTER*12 NUM, NUM2
      CHARACTER*40 CARDS
      CHARACTER*2 CARDST
      INTEGER LN, LN2, LC, LENTRM
C
      CALL PUT ('STATE 8')
      CALL ITOA (HANDNO, NUM, LN)
      CALL PUT ('HAND '//NUM(1:LN))
      CALL ITOA (PSCORE, NUM, LN)
      CALL ITOA (WSCORE, NUM2, LN2)
      CALL PUT ('SCORE '//NUM(1:LN)//' '//NUM2(1:LN2))
      CALL PUT ('PHASE '//PHASE(1:LENTRM(PHASE)))
      IF (TOOK .EQ. 0) THEN
         CALL PUT ('TOOK -')
      ELSE
         CALL PUT ('TOOK '//CARDST(TOOK))
      END IF
      CALL CRDLIN (PHAND, NPH, CARDS, LC)
      CALL PUT ('PHAND '//CARDS(1:LC))
      CALL CRDLIN (WHAND, NWH, CARDS, LC)
      CALL PUT ('WHAND '//CARDS(1:LC))
      CALL WRSTK ('PILE ', PILE, NPILE)
      CALL WRSTK ('DECK ', DECK, NDECK)
      RETURN
      END
C*********************************************************************
C*  WRSTK -- WRITE A PILE OR DECK LINE:  KEY, THE COUNT, THE CARDS.  *
C*********************************************************************
      SUBROUTINE WRSTK (KEY, ARR, N)
      CHARACTER*(*) KEY
      INTEGER ARR(*), N, LK, LN, LC, LENTRM
      CHARACTER*12 NUM
      CHARACTER*160 CARDS
      CHARACTER*200 BUF
C
      LK = LEN (KEY)
      CALL ITOA (N, NUM, LN)
      BUF = KEY//NUM(1:LN)
      IF (N .GT. 0) THEN
         CALL CRDLIN (ARR, N, CARDS, LC)
         BUF(LK+LN+1:) = ' '//CARDS(1:LC)
      END IF
      CALL PUT (BUF(1:LENTRM(BUF)))
      RETURN
      END
C*********************************************************************
C*  WRDISP -- WRITE THE DISPLAY BLOCK THAT THE TURN BUILT.           *
C*********************************************************************
      SUBROUTINE WRDISP
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      CHARACTER*12 NUM
      INTEGER I, LN, LENTRM
C
      CALL ITOA (NDISP, NUM, LN)
      CALL PUT ('DISPLAY '//NUM(1:LN))
      DO 100 I = 1, NDISP
         CALL PUT (DISP(I)(1:LENTRM(DISP(I))))
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  DOMOVE -- PLAY THE PLAYER'S MOVE.  THE MOVE IS SPLIT AT ITS      *
C*            FIRST BLANK INTO A VERB AND WHAT FOLLOWS (THE CARD,    *
C*            FOR DISCARD AND KNOCK).  A VERB OF ANOTHER PHASE IS    *
C*            REFUSED IN THE GAME;  ANYTHING ELSE IS AN ERROR.  THE  *
C*            MOVE IS TAKEN AS SENT:  THE TERMINAL SENDS CAPITALS.   *
C*********************************************************************
      SUBROUTINE DOMOVE (MOVE)
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      CHARACTER*(*) MOVE
      CHARACTER*64 VERB, CTOK
      CHARACTER*12 NUM
      INTEGER L, SP, I, LN, C, IDX, LENTRM, CRDNUM, FNDCRD
C
      IF (PHASE .EQ. 'IDLE' .AND.
     *    (PSCORE .GE. GOAL .OR. WSCORE .GE. GOAL))
     *   CALL DIE ('GAME ALREADY OVER')
      L = LENTRM (MOVE)
      SP = INDEX (MOVE(1:L), ' ')
      VERB = MOVE
      CTOK = ' '
      IF (SP .GT. 0) THEN
         VERB = MOVE(1:SP-1)
         I = SP + 1
  100    IF (MOVE(I:I) .EQ. ' ') THEN
            I = I + 1
            GO TO 100
         END IF
         CTOK = MOVE(I:L)
      END IF
C
C  NO HAND IN PLAY:  ONLY DEAL
C
      IF (PHASE .EQ. 'IDLE') THEN
         IF (MOVE .EQ. 'DEAL') THEN
            CALL DEAL
         ELSE IF (VERB .EQ. 'DRAW' .OR. VERB .EQ. 'TAKE' .OR.
     *            VERB .EQ. 'DISCARD' .OR. VERB .EQ. 'KNOCK') THEN
            CALL ITOA (HANDNO, NUM, LN)
            CALL ADD ('NO HAND IN PLAY. TYPE DEAL FOR HAND '//
     *                NUM(1:LN)//'.')
         ELSE
            CALL DIE ('INVALID COMMAND')
         END IF
C
C  THE PLAYER MUST DRAW OR TAKE
C
      ELSE IF (PHASE .EQ. 'DRAW') THEN
         IF (MOVE .EQ. 'DRAW') THEN
            CALL DRWSTK
         ELSE IF (MOVE .EQ. 'TAKE') THEN
            CALL TAKPIL
         ELSE IF (VERB .EQ. 'DEAL') THEN
            CALL ADD ('A HAND IS ALREADY IN PLAY.')
            CALL ADDSTK
         ELSE IF (VERB .EQ. 'DISCARD' .OR. VERB .EQ. 'KNOCK') THEN
            CALL ADD ('DRAW OR TAKE FIRST.')
            CALL ADDSTK
         ELSE
            CALL DIE ('INVALID COMMAND')
         END IF
C
C  THE PLAYER MUST DISCARD OR KNOCK
C
      ELSE
         IF (VERB .EQ. 'DISCARD' .OR. VERB .EQ. 'KNOCK') THEN
            C = CRDNUM (CTOK)
            IF (C .EQ. 0) CALL DIE ('INVALID CARD')
            IDX = FNDCRD (PHAND, NPH, C)
            IF (IDX .EQ. 0) THEN
               CALL ADD ('YOU DO NOT HOLD '//CTOK(1:2)//'.')
               CALL ADD (DPRMPT)
            ELSE IF (C .EQ. TOOK) THEN
               CALL ADD ('CANNOT DISCARD THE CARD YOU TOOK.')
               CALL ADD (DPRMPT)
            ELSE
               CALL PLDISC (IDX, VERB .EQ. 'KNOCK')
            END IF
         ELSE IF (VERB .EQ. 'DRAW' .OR. VERB .EQ. 'TAKE') THEN
            CALL ADD ('YOU MUST DISCARD OR KNOCK.')
            CALL ADD (DPRMPT)
         ELSE IF (VERB .EQ. 'DEAL') THEN
            CALL ADD ('A HAND IS ALREADY IN PLAY.')
            CALL ADD (DPRMPT)
         ELSE
            CALL DIE ('INVALID COMMAND')
         END IF
      END IF
      RETURN
      END
C*********************************************************************
C*  DEAL -- SHUFFLE AND DEAL THE HAND:  TEN EACH, THE UPCARD STARTS  *
C*          THE PILE, THE REST IS THE STOCK.  THE SEED MIXES THE     *
C*          HAND NUMBER AND BOTH SCORES WITH PRIME MULTIPLIERS, AND  *
C*          THE GENERATOR IS STEPPED THREE TIMES BEFORE THE SHUFFLE. *
C*          A DEAL ONLY HAPPENS WITH BOTH SCORES UNDER 100, SO THE   *
C*          SEED IS ALWAYS IN RANGE.                                 *
C*********************************************************************
      SUBROUTINE DEAL
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      CHARACTER*12 NUM
      CHARACTER*2 CARDST
      INTEGER S, I, J, T, LN
C
      S = MOD (MOD (HANDNO, 65521)*7919 + PSCORE*104729 +
     *         WSCORE*224737, 2147483399) + 1
      DO 100 I = 1, 3
         CALL LCGNXT (S)
  100 CONTINUE
      DO 200 I = 1, 52
         DECK(I) = I
  200 CONTINUE
      DO 300 I = 52, 2, -1
         CALL LCGNXT (S)
         J = MOD (S, I) + 1
         T = DECK(I)
         DECK(I) = DECK(J)
         DECK(J) = T
  300 CONTINUE
      DO 400 I = 1, NDEAL
         PHAND(I) = DECK(I)
         WHAND(I) = DECK(I + NDEAL)
  400 CONTINUE
      NPH = NDEAL
      NWH = NDEAL
      PILE(1) = DECK(NUPC)
      NPILE = 1
      DO 500 I = 1, NSTOCK
         DECK(I) = DECK(I + NUPC)
  500 CONTINUE
      NDECK = NSTOCK
      CALL SORT (PHAND, NPH)
      CALL SORT (WHAND, NWH)
      PHASE = 'DRAW'
      TOOK = 0
      CALL ITOA (HANDNO, NUM, LN)
      CALL ADD ('HAND '//NUM(1:LN)//'. YOUR CARDS:')
      CALL ADDHND
      CALL ITOA (NDECK, NUM, LN)
      CALL ADD ('UPCARD '//CARDST(PILE(1))//'. STOCK '//NUM(1:LN)//
     *          '.')
      CALL ADD ('DRAW OR TAKE '//CARDST(PILE(1))//'?')
      RETURN
      END
C*********************************************************************
C*  DRWSTK -- THE PLAYER DRAWS FROM THE STOCK.  A STOCK OF TWO OR    *
C*            LESS CANNOT HAPPEN HERE (THE HAND WOULD BE VOID):  BAD *
C*            STATE.                                                 *
C*********************************************************************
      SUBROUTINE DRWSTK
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      CHARACTER*2 CARDST
      INTEGER C
C
      IF (NDECK .LE. NVOID) CALL DIE ('BAD STATE')
      CALL POP (DECK, NDECK, C)
      NPH = NPH + 1
      PHAND(NPH) = C
      CALL SORT (PHAND, NPH)
      PHASE = 'DISCARD'
      TOOK = 0
      CALL ADD ('YOU DRAW '//CARDST(C)//'. YOUR CARDS:')
      CALL ADDHND
      CALL ADD (DPRMPT)
      RETURN
      END
C*********************************************************************
C*  TAKPIL -- THE PLAYER TAKES THE TOP OF THE PILE, AND MAY NOT      *
C*            DISCARD IT THIS TURN.                                  *
C*********************************************************************
      SUBROUTINE TAKPIL
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      CHARACTER*2 CARDST
      INTEGER C
C
      CALL POP (PILE, NPILE, C)
      NPH = NPH + 1
      PHAND(NPH) = C
      CALL SORT (PHAND, NPH)
      PHASE = 'DISCARD'
      TOOK = C
      CALL ADD ('YOU TAKE '//CARDST(C)//'. YOUR CARDS:')
      CALL ADDHND
      CALL ADD (DPRMPT)
      RETURN
      END
C*********************************************************************
C*  PLDISC -- THE PLAYER DISCARDS CARD IDX OF THE HAND, AND KNOCKS   *
C*            WHEN KNOCKS IS TRUE.  A KNOCK KEEPING MORE THAN 10     *
C*            DEADWOOD IS REFUSED.  A PLAIN DISCARD HANDS THE TURN   *
C*            TO W.O.P.R.                                            *
C*********************************************************************
      SUBROUTINE PLDISC (IDX, KNOCKS)
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      INTEGER IDX
      LOGICAL KNOCKS
      INTEGER KEEP(NHAND), DW, C, LN
      LOGICAL INDEAD(NHAND)
      CHARACTER*12 NUM
      CHARACTER*2 CARDST
C
      IF (KNOCKS) THEN
         CALL HNDEXC (PHAND, NPH, IDX, KEEP)
         CALL MSOLVE (KEEP, NDEAL, DW, INDEAD)
         CALL ITOA (DW, NUM, LN)
         IF (DW .GT. KNKMAX) THEN
            CALL ADD ('CANNOT KNOCK - DEADWOOD '//NUM(1:LN)//
     *                ' EXCEEDS 10.')
            CALL ADD (DPRMPT)
            RETURN
         END IF
      END IF
      CALL TOPILE (PHAND, NPH, IDX, PILE, NPILE, C)
      TOOK = 0
      IF (.NOT. KNOCKS) THEN
         CALL ADD ('YOU DISCARD '//CARDST(C)//'.')
         CALL WTURN
      ELSE IF (DW .EQ. 0) THEN
         CALL ADD ('YOU DISCARD '//CARDST(C)//' AND KNOCK. GIN.')
         CALL KNOCK (1, DW)
      ELSE
         CALL ADD ('YOU DISCARD '//CARDST(C)//' AND KNOCK WITH '//
     *             NUM(1:LN)//'.')
         CALL KNOCK (1, DW)
      END IF
      RETURN
      END
C*********************************************************************
C*  WTURN -- W.O.P.R.'S WHOLE TURN, AFTER THE PLAYER'S PLAIN         *
C*           DISCARD:  THE VOID CHECK, THE DRAW, A KNOCK IF ONE IS   *
C*           LEGAL, ELSE A DISCARD, THE VOID CHECK AGAIN, AND THE    *
C*           PLAYER'S NEXT PROMPT.                                   *
C*********************************************************************
      SUBROUTINE WTURN
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      INTEGER WTOOK, DW, I, C, LN
      CHARACTER*12 NUM
      CHARACTER*2 CARDST
C
      IF (NDECK .EQ. NVOID) THEN
         CALL VOID
         RETURN
      END IF
      CALL WDRAW (WTOOK)
      CALL WKNOCK (WTOOK, DW, I)
      IF (DW .LE. KNKMAX) THEN
         CALL TOPILE (WHAND, NWH, I, PILE, NPILE, C)
         IF (DW .EQ. 0) THEN
            CALL ADD ('WOPR DISCARDS '//CARDST(C)//' AND KNOCKS. GIN.')
         ELSE
            CALL ITOA (DW, NUM, LN)
            CALL ADD ('WOPR DISCARDS '//CARDST(C)//' AND KNOCKS WITH '
     *                //NUM(1:LN)//'.')
         END IF
         CALL KNOCK (2, DW)
         RETURN
      END IF
      CALL WSHED (WTOOK, I)
      CALL TOPILE (WHAND, NWH, I, PILE, NPILE, C)
      CALL ADD ('WOPR DISCARDS '//CARDST(C)//'.')
      IF (NDECK .EQ. NVOID) THEN
         CALL VOID
         RETURN
      END IF
      PHASE = 'DRAW'
      TOOK = 0
      CALL ADD ('YOUR CARDS:')
      CALL ADDHND
      CALL ADDSTK
      RETURN
      END
C*********************************************************************
C*  WDRAW -- W.O.P.R. TAKES THE TOP OF THE PILE IF IT MAKES A MELD   *
C*           AT ONCE (TAKMLD), AND DRAWS FROM THE STOCK OTHERWISE.   *
C*           WTOOK IS THE CARD TAKEN FROM THE PILE, OR 0.            *
C*********************************************************************
      SUBROUTINE WDRAW (WTOOK)
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      INTEGER WTOOK, C
      LOGICAL TAKMLD
      CHARACTER*2 CARDST
C
      WTOOK = 0
      IF (TAKMLD (PILE(1))) THEN
         CALL POP (PILE, NPILE, WTOOK)
         NWH = NWH + 1
         WHAND(NWH) = WTOOK
         CALL ADD ('WOPR TAKES '//CARDST(WTOOK)//'.')
      ELSE
         CALL POP (DECK, NDECK, C)
         NWH = NWH + 1
         WHAND(NWH) = C
         CALL ADD ('WOPR DRAWS FROM STOCK.')
      END IF
      CALL SORT (WHAND, NWH)
      RETURN
      END
C*********************************************************************
C*  TAKMLD -- WOULD CARD C FORM OR EXTEND A MELD IN W.O.P.R.'S HAND  *
C*            AT ONCE:  TWO OF ITS RANK HELD, OR TWO CARDS OF ITS    *
C*            SUIT THAT MAKE A RUN OF THREE WITH IT.                 *
C*********************************************************************
      LOGICAL FUNCTION TAKMLD (C)
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      INTEGER C, R, S, I, K, CNT, RANKOF, SUITOF
      LOGICAL HAS(0:14)
C
      R = RANKOF (C)
      S = SUITOF (C)
      DO 100 K = 0, 14
         HAS(K) = .FALSE.
  100 CONTINUE
      CNT = 0
      DO 200 I = 1, NWH
         IF (RANKOF(WHAND(I)) .EQ. R) CNT = CNT + 1
         IF (SUITOF(WHAND(I)) .EQ. S) HAS(RANKOF(WHAND(I))) = .TRUE.
  200 CONTINUE
      TAKMLD = CNT .GE. 2
      IF (R .GE. 3) THEN
         IF (HAS(R-2) .AND. HAS(R-1)) TAKMLD = .TRUE.
      END IF
      IF (R .GE. 2 .AND. R .LE. 12) THEN
         IF (HAS(R-1) .AND. HAS(R+1)) TAKMLD = .TRUE.
      END IF
      IF (R .LE. 11) THEN
         IF (HAS(R+1) .AND. HAS(R+2)) TAKMLD = .TRUE.
      END IF
      RETURN
      END
C*********************************************************************
C*  WKNOCK -- W.O.P.R.'S BEST KNOCK:  OF ITS ELEVEN CARDS, THE       *
C*            DISCARD (NOT WTOOK) LEAVING THE LEAST DEADWOOD, THE    *
C*            FIRST IN HAND ORDER ON A TIE.  DW IS THAT DEADWOOD,    *
C*            IDX THE CARD.  IT MAY KNOCK WHEN DW IS 10 OR LESS.     *
C*********************************************************************
      SUBROUTINE WKNOCK (WTOOK, DW, IDX)
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      INTEGER WTOOK, DW, IDX, KEEP(NHAND), I, D
      LOGICAL INDEAD(NHAND)
C
      DW = 999
      IDX = 0
      DO 100 I = 1, NWH
         IF (WHAND(I) .EQ. WTOOK) GO TO 100
         CALL HNDEXC (WHAND, NWH, I, KEEP)
         CALL MSOLVE (KEEP, NDEAL, D, INDEAD)
         IF (D .LT. DW) THEN
            DW = D
            IDX = I
         END IF
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  WSHED -- W.O.P.R.'S DISCARD WHEN IT CANNOT KNOCK:  THE           *
C*           HIGHEST-VALUE DEADWOOD CARD OF ITS BEST ELEVEN-CARD     *
C*           ARRANGEMENT (TIES:  THE HIGHER RANK, THEN THE HIGHER    *
C*           SUIT), NEVER WTOOK.  WHEN EVERY CARD BUT WTOOK IS       *
C*           MELDED, THE HIGHEST-VALUE CARD OF THOSE, BY THE SAME    *
C*           ORDER, MELDED OR NOT.  IDX IS THE CARD.                 *
C*********************************************************************
      SUBROUTINE WSHED (WTOOK, IDX)
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      INTEGER WTOOK, IDX, DW, I, PASS, KEY, BESTK
      INTEGER CARDVL, RANKOF, SUITOF
      LOGICAL INDEAD(NHAND)
C
      CALL MSOLVE (WHAND, NWH, DW, INDEAD)
      IDX = 0
      BESTK = -1
      DO 200 PASS = 1, 2
         IF (IDX .NE. 0) RETURN
         DO 100 I = 1, NWH
            IF (WHAND(I) .EQ. WTOOK) GO TO 100
            IF (PASS .EQ. 1 .AND. .NOT. INDEAD(I)) GO TO 100
            KEY = CARDVL(WHAND(I))*1000 + RANKOF(WHAND(I))*10 +
     *            SUITOF(WHAND(I))
            IF (KEY .GT. BESTK) THEN
               BESTK = KEY
               IDX = I
            END IF
  100    CONTINUE
  200 CONTINUE
      RETURN
      END
C*********************************************************************
C*  KNOCK -- SCORE A KNOCK.  WHO IS 1 WHEN THE PLAYER KNOCKED, 2     *
C*           WHEN W.O.P.R. DID;  KDW IS THE KNOCKER'S DEADWOOD.  THE *
C*           DEFENDER LAYS OFF (NOT AGAINST GIN), BOTH DEADWOODS ARE *
C*           SHOWN, THE POINTS GO TO WHOEVER EARNED THEM, AND THE    *
C*           HAND IS OVER.  UNDERCUT TIES GO TO THE DEFENDER.        *
C*********************************************************************
      SUBROUTINE KNOCK (WHO, KDW)
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      INTEGER WHO, KDW
      INTEGER KH(NHAND), DH(NHAND), DDW, PTS, GETTER, PDW, WDW
      INTEGER I, L, LC, LW, LN, LN2
      LOGICAL LAID(NHAND), INDEAD(NHAND)
      CHARACTER*40 CARDS
      CHARACTER*16 WHY
      CHARACTER*12 NUM, NUM2
      CHARACTER*2 CARDST
C
C  THE KNOCKER'S HAND AND THE DEFENDER'S
C
      DO 100 I = 1, NDEAL
         IF (WHO .EQ. 1) THEN
            KH(I) = PHAND(I)
            DH(I) = WHAND(I)
         ELSE
            KH(I) = WHAND(I)
            DH(I) = PHAND(I)
         END IF
         LAID(I) = .FALSE.
  100 CONTINUE
C
C  THE DEFENDER'S DEADWOOD:  AFTER LAYOFFS, OR AGAINST GIN THE LEAST
C  IT CAN MELD TO
C
      IF (KDW .GT. 0) THEN
         CALL KNKLAY (KH, DH, KDW, DDW, LAID)
      ELSE
         CALL MSOLVE (DH, NDEAL, DDW, INDEAD)
      END IF
C
C  THE SHOWDOWN
C
      CALL CRDLIN (WHAND, NDEAL, CARDS, LC)
      CALL ADD ('WOPR SHOWS '//CARDS(1:LC))
      L = 0
      CARDS = ' '
      DO 200 I = 1, NDEAL
         IF (LAID(I)) THEN
            CARDS(L+1:L+3) = ' '//CARDST(DH(I))
            L = L + 3
         END IF
  200 CONTINUE
      IF (L .GT. 0 .AND. WHO .EQ. 1) THEN
         CALL ADD ('WOPR LAYS OFF'//CARDS(1:L)//'.')
      ELSE IF (L .GT. 0) THEN
         CALL ADD ('YOU LAY OFF'//CARDS(1:L)//'.')
      END IF
      IF (WHO .EQ. 1) THEN
         PDW = KDW
         WDW = DDW
      ELSE
         PDW = DDW
         WDW = KDW
      END IF
      CALL ITOA (PDW, NUM, LN)
      CALL ITOA (WDW, NUM2, LN2)
      CALL ADD ('YOUR DEADWOOD '//NUM(1:LN)//'. WOPR DEADWOOD '//
     *          NUM2(1:LN2)//'.')
C
C  THE POINTS:  HOW MANY, TO WHOM (1 THE PLAYER, 2 W.O.P.R.), AND WHY
C
      IF (KDW .EQ. 0) THEN
         GETTER = WHO
         PTS = DDW + BONUS
         WHY = '. GIN BONUS 25.'
         LW = 15
      ELSE IF (DDW .LE. KDW) THEN
         GETTER = 3 - WHO
         PTS = KDW - DDW + BONUS
         WHY = '. UNDERCUT.'
         LW = 11
      ELSE
         GETTER = WHO
         PTS = DDW - KDW
         WHY = '.'
         LW = 1
      END IF
      CALL ITOA (PTS, NUM, LN)
      IF (GETTER .EQ. 1) THEN
         PSCORE = PSCORE + PTS
         CALL ADD ('YOU SCORE '//NUM(1:LN)//WHY(1:LW))
      ELSE
         WSCORE = WSCORE + PTS
         CALL ADD ('WOPR SCORES '//NUM(1:LN)//WHY(1:LW))
      END IF
      CALL FINISH
      RETURN
      END
C*********************************************************************
C*  FINISH -- THE HAND IS OVER:  CLEAR THE TABLE, NUMBER THE NEXT    *
C*            HAND, SHOW THE SCORE AND WHAT COMES NEXT.              *
C*********************************************************************
      SUBROUTINE FINISH
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      CHARACTER*12 NUM
      INTEGER LN
C
      PHASE = 'IDLE'
      TOOK  = 0
      NPH   = 0
      NWH   = 0
      NPILE = 0
      NDECK = 0
      HANDNO = HANDNO + 1
      CALL ADDSCR
      IF (PSCORE .GE. GOAL) THEN
         CALL ADD ('YOU REACH 100. YOU WIN THE MATCH.')
      ELSE IF (WSCORE .GE. GOAL) THEN
         CALL ADD ('WOPR REACHES 100. WOPR WINS THE MATCH.')
      ELSE
         CALL ITOA (HANDNO, NUM, LN)
         CALL ADD ('TYPE DEAL FOR HAND '//NUM(1:LN)//'.')
      END IF
      RETURN
      END
C*********************************************************************
C*  VOID -- THE STOCK IS DOWN TO TWO:  THE HAND IS VOID, NO SCORE.   *
C*********************************************************************
      SUBROUTINE VOID
C
      CALL ADD ('STOCK EXHAUSTED. HAND VOID. NO SCORE.')
      CALL FINISH
      RETURN
      END
C*********************************************************************
C*  SHWNEW -- THE DISPLAY FOR A NEW MATCH.                           *
C*********************************************************************
      SUBROUTINE SHWNEW
C
      CALL ADD ('GIN RUMMY. FIRST TO 100 WINS THE MATCH.')
      CALL ADD ('KNOCK AT 10 OR LESS. GIN AND UNDERCUT PAY 25.')
      CALL ADD ('TYPE DEAL FOR HAND 1.')
      RETURN
      END
C*********************************************************************
C*  SHWQRY -- THE DISPLAY FOR A QUERY:  WHERE THE GAME STANDS.       *
C*********************************************************************
      SUBROUTINE SHWQRY
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      CHARACTER*12 NUM
      INTEGER LN
C
      IF (PHASE .EQ. 'IDLE') THEN
         CALL ADDSCR
         IF (PSCORE .GE. GOAL) THEN
            CALL ADD ('YOU WIN THE MATCH.')
         ELSE IF (WSCORE .GE. GOAL) THEN
            CALL ADD ('WOPR WINS THE MATCH.')
         ELSE
            CALL ITOA (HANDNO, NUM, LN)
            CALL ADD ('TYPE DEAL FOR HAND '//NUM(1:LN)//'.')
         END IF
      ELSE IF (PHASE .EQ. 'DRAW') THEN
         CALL ADD ('YOUR CARDS:')
         CALL ADDHND
         CALL ADDSTK
      ELSE
         CALL ADD ('YOUR CARDS:')
         CALL ADDHND
         CALL ADD (DPRMPT)
      END IF
      RETURN
      END
C*********************************************************************
C*  ADD -- ADD ONE LINE TO THE DISPLAY BLOCK, CUT AT 60 CHARACTERS.  *
C*********************************************************************
      SUBROUTINE ADD (TEXT)
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      CHARACTER*(*) TEXT
C
      IF (NDISP .GE. MXDISP) CALL DIE ('DISPLAY OVERFLOW')
      NDISP = NDISP + 1
      DISP(NDISP) = TEXT
      RETURN
      END
C*********************************************************************
C*  ADDHND -- ADD THE PLAYER'S CARDS TO THE DISPLAY.                 *
C*********************************************************************
      SUBROUTINE ADDHND
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      CHARACTER*40 CARDS
      INTEGER LC
C
      CALL CRDLIN (PHAND, NPH, CARDS, LC)
      CALL ADD (CARDS(1:LC))
      RETURN
      END
C*********************************************************************
C*  ADDSTK -- ADD THE DRAW PROMPT:  THE STOCK LEFT AND THE PILE'S    *
C*            TOP.                                                   *
C*********************************************************************
      SUBROUTINE ADDSTK
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      CHARACTER*12 NUM
      CHARACTER*2 CARDST
      INTEGER LN
C
      CALL ITOA (NDECK, NUM, LN)
      CALL ADD ('STOCK '//NUM(1:LN)//'. DRAW OR TAKE '//
     *          CARDST(PILE(1))//'?')
      RETURN
      END
C*********************************************************************
C*  ADDSCR -- ADD THE MATCH SCORE.                                   *
C*********************************************************************
      SUBROUTINE ADDSCR
      INCLUDE 'GINPRM.INC'
      INCLUDE 'GINCOM.INC'
      CHARACTER*12 NUM, NUM2
      INTEGER LN, LN2
C
      CALL ITOA (PSCORE, NUM, LN)
      CALL ITOA (WSCORE, NUM2, LN2)
      CALL ADD ('SCORE  YOU '//NUM(1:LN)//'  WOPR '//NUM2(1:LN2)//'.')
      RETURN
      END
C*********************************************************************
C*  CTOI10 -- THE UNSIGNED INTEGER WRITTEN IN S, LEADING BLANKS      *
C*            ALLOWED, UP TO 2147483647, THE LARGEST FULLWORD:  CTOI *
C*            IN WOPRLIB, BUT WITH TEN DIGITS.  THE HAND NUMBER      *
C*            NEEDS THEM:  THE GAME COUNTS HANDS PAST 999999999 AND  *
C*            MUST READ BACK WHAT IT WROTE.  -1 WHEN S IS NOT SUCH A *
C*            NUMBER:  A SIGN, ANYTHING AFTER THE DIGITS, MORE THAN  *
C*            TEN DIGITS, OR TEN THAT PASS 2147483647.               *
C*********************************************************************
      INTEGER FUNCTION CTOI10 (S)
      CHARACTER*(*) S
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
         IF (N - I + 1 .LT. 10) V = 10*V + D
  200 CONTINUE
C
C  TEN DIGITS:  COMPARED AS TEXT FIRST, SO THE VALUE NEVER LEAVES A
C  FULLWORD.  DIGITS COLLATE IN ORDER IN EBCDIC AS IN ASCII.
C
      IF (N - I + 1 .EQ. 10) THEN
         IF (S(I:N) .GT. '2147483647') RETURN
         DO 300 K = I, N
            V = 10*V + INDEX ('0123456789', S(K:K)) - 1
  300    CONTINUE
      END IF
      CTOI10 = V
      RETURN
      END
