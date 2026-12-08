C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = POKER                                         *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. GAME LIBRARY -- POKER                *
C*                                                                   *
C*  FUNCTION         = PLAYS ONE TURN OF HEADS-UP FIVE CARD DRAW     *
C*                     AGAINST W.O.P.R.  READS ONE WOPR/1 REQUEST    *
C*                     FRAME, WRITES ONE RESPONSE FRAME, AND         *
C*                     STOPS.  NO NETWORK, NO FILES, NOTHING KEPT    *
C*                     BETWEEN CALLS:  THE GAME TRAVELS IN THE STATE *
C*                     BLOCK.  THE SAME STATE AND INPUT ALWAYS GIVE  *
C*                     THE SAME RESPONSE, BYTE FOR BYTE.             *
C*                                                                   *
C*  INPUT            = UNIT 5.  WOPR/1 POKER NEW|MOVE|QUERY          *
C*                              STATE <N>, THEN N STATE LINES        *
C*                              INPUT <MOVE>         (OPTIONAL)      *
C*                              END                                  *
C*                     NEW    A FRESH GAME:  100 CHIPS EACH, WAITING *
C*                            FOR THE FIRST DEAL.  STATE 0.          *
C*                     MOVE   NEEDS AN INPUT LINE:  DEAL, BET,       *
C*                            CHECK, CALL, FOLD, DRAW <POSITIONS> OR *
C*                            STAND PAT, IN CAPITALS.  THE ENGINE    *
C*                            NEVER MOVES FOR THE PLAYER (ONE        *
C*                            PLAYER, AND W.O.P.R. ANSWERS IN THE    *
C*                            SAME FRAME), SO A MOVE WITHOUT INPUT   *
C*                            IS AN ERROR.                           *
C*                     QUERY  WRITES STATE AND DISPLAY;  CHANGES     *
C*                            NOTHING.                               *
C*                                                                   *
C*  OUTPUT           = UNIT 6.  HEADER, STATE, DISPLAY, STATUS,      *
C*                              RESULT WHEN THE GAME IS OVER, END.   *
C*                     STATUS IS THE PLAYER'S:  LOSS WHEN THE PLAYER *
C*                     HAS NO CHIPS LEFT, WIN WHEN W.O.P.R. HAS      *
C*                     NONE.  A ZERO STACK ENDS THE GAME ONLY ONCE   *
C*                     THE HAND HAS SETTLED (PHASE IDLE);  MID-HAND  *
C*                     A SIDE'S CHIPS MAY ALL BE IN THE POT.         *
C*                                                                   *
C*  STATE BLOCK      = SEVEN LINES, OPAQUE OUTSIDE THIS GAME:        *
C*                     HAND <N>             IN PLAY, OR NEXT TO DEAL *
C*                     CHIPS <PLAYER> <WOPR>                         *
C*                     POT <N>                                       *
C*                     PHASE IDLE|BET1|CALL1|DRAW|BET2|CALL2         *
C*                     PHAND <5 CARDS>      - BETWEEN HANDS          *
C*                     WHAND <5 CARDS>      - BETWEEN HANDS          *
C*                     DECK <K> <K CARDS>   THE UNDEALT CARDS        *
C*                     A CARD IS RANK THEN SUIT:  RANKS 2-9 T J Q K  *
C*                     A, SUITS C D H S (T = TEN), AS IN  PHAND AS   *
C*                     KD KC 7H 2C.  PKRCOM HAS THE PHASES.          *
C*                     A HAND-BUILT STATE IS CHECKED FOR FORM, NOT   *
C*                     FOR SENSE:  AN UNSORTED HAND OR A CARD SEEN   *
C*                     TWICE IS TAKEN AS IT STANDS (AND MAY BE       *
C*                     MISRANKED), AND THE CHIPS NEED NOT ADD UP.    *
C*                                                                   *
C*  HOUSE RULES      = FIXED LIMIT:  ANTE 5, BET 10, NO              *
C*                     RAISES;  BOTH SIDES START WITH 100.  TWO      *
C*                     BETTING ROUNDS, BEFORE AND AFTER THE DRAW,    *
C*                     THE PLAYER FIRST IN BOTH.  FACING A BET THE   *
C*                     ONLY ANSWERS ARE CALL AND FOLD.  THE DRAW IS  *
C*                     1 TO 3 CARDS, OR STAND PAT (THE CLASSIC HOUSE *
C*                     LIMIT OF THREE).                              *
C*                     WHEN EITHER STACK IS UNDER THE BET NO BET CAN *
C*                     BE MADE:  THE ROUND CHECKS THROUGH, THE       *
C*                     PROMPT IS CHECK? ALONE, AND BET IS REFUSED    *
C*                     (CANNOT COVER BET WHEN THE PLAYER'S STACK IS  *
C*                     SHORT, NO BETTING THIS ROUND WHEN ONLY        *
C*                     W.O.P.R.'S IS).  EVERY STACK MOVES IN FIVES,  *
C*                     SO THE ANTE IS ALWAYS COVERED WHILE BOTH      *
C*                     STACKS ARE ABOVE ZERO.  THE GAME ENDS WHEN A  *
C*                     HAND SETTLES WITH A SIDE AT ZERO.             *
C*                                                                   *
C*  W.O.P.R.'S PLAY  = A FIXED DOCTRINE, ON ITS OWN HAND ONLY.       *
C*                     ROUND 1:  OPENS WITH JACKS OR BETTER OR ANY   *
C*                     TWO PAIR;  CALLS A BET WITH ANY PAIR OR       *
C*                     BETTER, FOLDS HIGH CARD.                      *
C*                     THE DRAW:  STANDS PAT ON A STRAIGHT OR        *
C*                     BETTER;  OTHERWISE KEEPS ITS PAIRED CARDS     *
C*                     (TRIPS DRAW 2, TWO PAIR 1, ONE PAIR 3);  WITH *
C*                     NOTHING IT KEEPS ITS TWO HIGHEST AND DRAWS 3. *
C*                     ROUND 2:  BETS TWO PAIR OR BETTER;  CALLS     *
C*                     WITH ANY PAIR, FOLDS HIGH CARD.               *
C*                                                                   *
C*  THE SHUFFLE      = FISHER-YATES, DRIVEN BY LEHMER'S GENERATOR    *
C*                     (LCGNXT IN WOPRLIB:  PARK AND MILLER'S        *
C*                     MINIMAL STANDARD, BY SCHRAGE'S METHOD),       *
C*                     SEEDED AT THE DEAL FROM THE HAND NUMBER AND   *
C*                     BOTH CHIP COUNTS, NEVER FROM A CLOCK.  THE    *
C*                     UNDEALT DECK RIDES IN THE STATE BLOCK, SO     *
C*                     EVERY DRAW IS REPRODUCIBLE.                   *
C*                                                                   *
C*  PERIOD           = FORTRAN 77 AS VS FORTRAN TOOK IT, WITH        *
C*                     INCLUDE.  NO LIBRARY BUT WOPRLIB, NO          *
C*                     CLOCK.  THE MEMORY BUDGET IS IN THE           *
C*                     MANIFEST;  PACK.MD HAS THE WIRE FORMAT.       *
C*                                                                   *
C*  EXIT, NORMAL     = STOP                                          *
C*  EXIT, ERROR      = STOP 1, AFTER AN ERROR FRAME (DIE IN WOPRLIB) *
C*                                                                   *
C*  COPY MEMBERS     = PKRCOM                                        *
C*                                                                   *
C*  ROUTINES         = THE FRAME    RDSTAT CHKKEY PRSNUM PRSCHP      *
C*                                  PRSPHS PRSHND PRSDCK RDMOVE      *
C*                                  WRSTAT WRDISP                    *
C*                     THE GAME     DOMOVE DEAL SHUFFL PBET PCHECK   *
C*                                  PCALL PFOLD ENDRND PDRAW         *
C*                                  PRSPOS WDRAW TAKE SHOWDN         *
C*                                  FINISH SHWNEW SHWQRY ASK ASKDL   *
C*                                  SAYPOT BETSOK STATOF EVAL        *
C*                                  KICKRS CMPEVL                    *
C*                     SERVICE      ADD HNDSTR SRTHND CRDKEY         *
C*                                  RANKOF SUITOF ISCARD             *
C*                     WOPRLIB      SETID RDLINE PRSHDR PRSCNT       *
C*                                  PUTHDR PUT DIE NXTTOK CTOI ITOA  *
C*                                  LENTRM LCGNXT                    *
C*                                                                   *
C*********************************************************************
      PROGRAM POKER
      INCLUDE 'PKRCOM.INC'
      CHARACTER*1024 LINE
      CHARACTER*64 MOVE
      CHARACTER*8 CMD, STATOF
      LOGICAL HASINP
      INTEGER NSTATE, PRSCNT
C
      CALL SETID ('poker')
      HANDNO = 1
      PCHIPS = STAKE
      WCHIPS = STAKE
      POT    = 0
      PHASE  = 'IDLE'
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
      END IF
C
C  OPTIONAL INPUT LINE, THEN END
C
      CALL RDMOVE (MOVE, HASINP)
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
C  RESPONSE FRAME
C
      CALL PUTHDR
      CALL WRSTAT
      CALL WRDISP
      IF (STATOF() .EQ. 'WIN') THEN
         CALL PUT ('STATUS WIN')
         CALL PUT ('RESULT PLAYER WINS')
      ELSE IF (STATOF() .EQ. 'LOSS') THEN
         CALL PUT ('STATUS LOSS')
         CALL PUT ('RESULT WOPR WINS')
      ELSE
         CALL PUT ('STATUS PLAYING')
      END IF
      CALL PUT ('END')
      STOP
      END
C*********************************************************************
C*  RDSTAT -- READ THE SEVEN STATE LINES, EACH CHECKED AS IT COMES,  *
C*            THEN CHECK THAT THEY AGREE:  BETWEEN HANDS NO CARDS    *
C*            ARE OUT AND THE POT IS EMPTY;  IN A HAND BOTH HANDS    *
C*            ARE.  EVERY FAULT IS  BAD STATE.                       *
C*********************************************************************
      SUBROUTINE RDSTAT
      INCLUDE 'PKRCOM.INC'
      CHARACTER*1024 LINE
      LOGICAL PDASH, WDASH
      INTEGER PRSNUM
C
      CALL RDLINE (LINE)
      HANDNO = PRSNUM (LINE, 'HAND ')
      IF (HANDNO .LT. 1) CALL DIE ('BAD STATE')
      CALL RDLINE (LINE)
      CALL PRSCHP (LINE)
      CALL RDLINE (LINE)
      POT = PRSNUM (LINE, 'POT ')
      CALL RDLINE (LINE)
      CALL PRSPHS (LINE)
      CALL RDLINE (LINE)
      CALL PRSHND (LINE, 'PHAND ', PHAND, PDASH)
      CALL RDLINE (LINE)
      CALL PRSHND (LINE, 'WHAND ', WHAND, WDASH)
      CALL RDLINE (LINE)
      CALL PRSDCK (LINE)
      IF (PHASE .EQ. 'IDLE') THEN
         IF (.NOT. (PDASH .AND. WDASH)) CALL DIE ('BAD STATE')
         IF (NDECK .NE. 0 .OR. POT .NE. 0) CALL DIE ('BAD STATE')
      ELSE
         IF (PDASH .OR. WDASH) CALL DIE ('BAD STATE')
      END IF
      RETURN
      END
C*********************************************************************
C*  CHKKEY -- A STATE LINE MUST START WITH ITS KEY (WHICH CARRIES    *
C*            ITS OWN TRAILING BLANK, AS IN  'POT ') AND HAVE MORE   *
C*            AFTER.                                                 *
C*********************************************************************
      SUBROUTINE CHKKEY (LINE, KEY)
      CHARACTER*(*) LINE, KEY
      INTEGER K, LENTRM
C
      K = LEN (KEY)
      IF (LENTRM(LINE) .LE. K .OR. LINE(1:K) .NE. KEY)
     *   CALL DIE ('BAD STATE')
      RETURN
      END
C*********************************************************************
C*  PRSNUM -- THE NUMBER ON A STATE LINE  <KEY><N>.  AS PRSINT IN    *
C*            WOPRLIB, BUT A FAULT IS THIS GAME'S  BAD STATE.        *
C*********************************************************************
      INTEGER FUNCTION PRSNUM (LINE, KEY)
      CHARACTER*(*) LINE, KEY
      INTEGER CTOI
C
      CALL CHKKEY (LINE, KEY)
      PRSNUM = CTOI (LINE(LEN(KEY)+1:))
      IF (PRSNUM .LT. 0) CALL DIE ('BAD STATE')
      RETURN
      END
C*********************************************************************
C*  PRSCHP -- THE CHIPS LINE,  CHIPS <PLAYER> <WOPR>:  EXACTLY TWO   *
C*            NUMBERS.                                               *
C*********************************************************************
      SUBROUTINE PRSCHP (LINE)
      INCLUDE 'PKRCOM.INC'
      CHARACTER*(*) LINE
      INTEGER POS, IB1, IE1, IB2, IE2, IB3, IE3, CTOI
C
      CALL CHKKEY (LINE, 'CHIPS ')
      POS = 7
      CALL NXTTOK (LINE, POS, IB1, IE1)
      CALL NXTTOK (LINE, POS, IB2, IE2)
      CALL NXTTOK (LINE, POS, IB3, IE3)
      IF (IB2 .EQ. 0 .OR. IB3 .NE. 0) CALL DIE ('BAD STATE')
      PCHIPS = CTOI (LINE(IB1:IE1))
      WCHIPS = CTOI (LINE(IB2:IE2))
      IF (PCHIPS .LT. 0 .OR. WCHIPS .LT. 0) CALL DIE ('BAD STATE')
      RETURN
      END
C*********************************************************************
C*  PRSPHS -- THE PHASE LINE.  THE PHASE IS THE FIRST EIGHT          *
C*            CHARACTERS AFTER THE KEY AND ITS BLANKS;  WHAT LIES    *
C*            PAST THEM IS NOT LOOKED AT, SO  PHASE IDLE    X  IS    *
C*            IDLE.  IT HAS ALWAYS BEEN READ SO.                     *
C*********************************************************************
      SUBROUTINE PRSPHS (LINE)
      INCLUDE 'PKRCOM.INC'
      CHARACTER*(*) LINE
      INTEGER I
C
      CALL CHKKEY (LINE, 'PHASE ')
      I = 7
  100 IF (LINE(I:I) .EQ. ' ') THEN
         I = I + 1
         GO TO 100
      END IF
      PHASE = LINE(I:)
      IF (PHASE .NE. 'IDLE' .AND. PHASE .NE. 'BET1' .AND.
     *    PHASE .NE. 'CALL1' .AND. PHASE .NE. 'DRAW' .AND.
     *    PHASE .NE. 'BET2' .AND. PHASE .NE. 'CALL2')
     *   CALL DIE ('BAD STATE')
      RETURN
      END
C*********************************************************************
C*  PRSHND -- A HAND LINE,  <KEY><5 CARDS>  OR  <KEY>-  FOR NO HAND  *
C*            (DASH IS THEN .TRUE.).  IT DOES NOT COPY PKRCOM:  H IS *
C*            ONE OF THE HANDS IN /TABLEC/, AND A DUMMY ARGUMENT     *
C*            THAT IS ALSO IN COMMON MUST NOT BE DEFINED.            *
C*********************************************************************
      SUBROUTINE PRSHND (LINE, KEY, H, DASH)
      CHARACTER*(*) LINE, KEY
      CHARACTER*2 H(5)
      LOGICAL DASH, ISCARD
      INTEGER K, POS, IB, IE
C
      CALL CHKKEY (LINE, KEY)
      POS = LEN (KEY) + 1
      CALL NXTTOK (LINE, POS, IB, IE)
      DASH = LINE(IB:) .EQ. '-'
      IF (DASH) RETURN
      DO 100 K = 1, 5
         IF (IB .EQ. 0) CALL DIE ('BAD STATE')
         IF (.NOT. ISCARD (LINE(IB:IE))) CALL DIE ('BAD STATE')
         H(K) = LINE(IB:IE)
         CALL NXTTOK (LINE, POS, IB, IE)
  100 CONTINUE
      IF (IB .NE. 0) CALL DIE ('BAD STATE')
      RETURN
      END
C*********************************************************************
C*  PRSDCK -- THE DECK LINE,  DECK <K> <K CARDS>,  K AT MOST NREST.  *
C*********************************************************************
      SUBROUTINE PRSDCK (LINE)
      INCLUDE 'PKRCOM.INC'
      CHARACTER*(*) LINE
      INTEGER K, POS, IB, IE, CTOI
      LOGICAL ISCARD
C
      CALL CHKKEY (LINE, 'DECK ')
      POS = 6
      CALL NXTTOK (LINE, POS, IB, IE)
      NDECK = CTOI (LINE(IB:IE))
      IF (NDECK .LT. 0 .OR. NDECK .GT. NREST) CALL DIE ('BAD STATE')
      DO 100 K = 1, NDECK
         CALL NXTTOK (LINE, POS, IB, IE)
         IF (IB .EQ. 0) CALL DIE ('BAD STATE')
         IF (.NOT. ISCARD (LINE(IB:IE))) CALL DIE ('BAD STATE')
         DECK(K) = LINE(IB:IE)
  100 CONTINUE
      CALL NXTTOK (LINE, POS, IB, IE)
      IF (IB .NE. 0) CALL DIE ('BAD STATE')
      RETURN
      END
C*********************************************************************
C*  RDMOVE -- READ WHAT FOLLOWS THE STATE BLOCK:  AN OPTIONAL INPUT  *
C*            <MOVE> LINE, THEN END.  AS RDINP IN WOPRLIB, BUT AN    *
C*            INPUT LINE WITH NOTHING AFTER IT IS THIS GAME'S        *
C*            INVALID COMMAND.  MOVE GETS THE TEXT LEFT-JUSTIFIED    *
C*            (ITS FIRST 64 CHARACTERS);  HASINP SAYS WHETHER THE    *
C*            LINE WAS THERE.                                        *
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
C*  WRSTAT -- WRITE THE STATE BLOCK.  THE HANDS GO OUT ONLY WHILE    *
C*            ONE IS IN PLAY.                                        *
C*********************************************************************
      SUBROUTINE WRSTAT
      INCLUDE 'PKRCOM.INC'
      CHARACTER*12 N1, N2
      CHARACTER*14 HNDSTR
      CHARACTER*200 BUF
      INTEGER L1, L2, I, L, LENTRM
C
      CALL ITOA (NSTLIN, N1, L1)
      CALL PUT ('STATE '//N1(1:L1))
      CALL ITOA (HANDNO, N1, L1)
      CALL PUT ('HAND '//N1(1:L1))
      CALL ITOA (PCHIPS, N1, L1)
      CALL ITOA (WCHIPS, N2, L2)
      CALL PUT ('CHIPS '//N1(1:L1)//' '//N2(1:L2))
      CALL ITOA (POT, N1, L1)
      CALL PUT ('POT '//N1(1:L1))
      CALL PUT ('PHASE '//PHASE(1:LENTRM(PHASE)))
      IF (PHASE .NE. 'IDLE') THEN
         CALL PUT ('PHAND '//HNDSTR(PHAND))
         CALL PUT ('WHAND '//HNDSTR(WHAND))
      ELSE
         CALL PUT ('PHAND -')
         CALL PUT ('WHAND -')
      END IF
      CALL ITOA (NDECK, N1, L1)
      BUF = 'DECK '//N1(1:L1)
      L = 5 + L1
      DO 100 I = 1, NDECK
         BUF(L+2:L+3) = DECK(I)
         L = L + 3
  100 CONTINUE
      CALL PUT (BUF(1:L))
      RETURN
      END
C*********************************************************************
C*  WRDISP -- WRITE THE DISPLAY BLOCK THAT THE TURN BUILT UP.        *
C*********************************************************************
      SUBROUTINE WRDISP
      INCLUDE 'PKRCOM.INC'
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
C*  DOMOVE -- PLAY THE PLAYER'S MOVE AND W.O.P.R.'S ANSWER.  WHAT    *
C*            MAY BE TYPED DEPENDS ON THE PHASE;  ANYTHING ELSE IS   *
C*            INVALID COMMAND.                                       *
C*********************************************************************
      SUBROUTINE DOMOVE (MOVE)
      INCLUDE 'PKRCOM.INC'
      CHARACTER*(*) MOVE
      CHARACTER*8 STATOF
      INTEGER ROUND
C
      IF (STATOF() .NE. 'PLAYING') CALL DIE ('GAME ALREADY OVER')
      ROUND = 1
      IF (PHASE .EQ. 'BET2' .OR. PHASE .EQ. 'CALL2') ROUND = 2
      IF (PHASE .EQ. 'IDLE') THEN
         IF (MOVE .NE. 'DEAL') CALL DIE ('INVALID COMMAND')
         CALL DEAL
      ELSE IF (PHASE .EQ. 'DRAW') THEN
         CALL PDRAW (MOVE)
      ELSE IF (PHASE .EQ. 'BET1' .OR. PHASE .EQ. 'BET2') THEN
         IF (MOVE .EQ. 'BET') THEN
            CALL PBET (ROUND)
         ELSE IF (MOVE .EQ. 'CHECK') THEN
            CALL PCHECK (ROUND)
         ELSE
            CALL DIE ('INVALID COMMAND')
         END IF
      ELSE
         IF (MOVE .EQ. 'CALL') THEN
            CALL PCALL (ROUND)
         ELSE IF (MOVE .EQ. 'FOLD') THEN
            CALL PFOLD
         ELSE
            CALL DIE ('INVALID COMMAND')
         END IF
      END IF
      RETURN
      END
C*********************************************************************
C*  DEAL -- ANTE, SHUFFLE AND DEAL FIVE EACH;  THE REST OF THE DECK  *
C*          WAITS FOR THE DRAW.  THE FIRST BETTING ROUND OPENS.      *
C*********************************************************************
      SUBROUTINE DEAL
      INCLUDE 'PKRCOM.INC'
      CHARACTER*40 TEXT
      CHARACTER*12 NH, NA
      CHARACTER*14 HNDSTR
      INTEGER I, LH, LA, LENTRM
C
      IF (PCHIPS .LT. ANTE .OR. WCHIPS .LT. ANTE)
     *   CALL DIE ('CANNOT COVER ANTE')
      CALL SHUFFL
      DO 100 I = 1, NCARDS
         PHAND(I) = DECK(I)
         WHAND(I) = DECK(I + NCARDS)
  100 CONTINUE
      DO 200 I = 1, NREST
         DECK(I) = DECK(I + 2*NCARDS)
  200 CONTINUE
      NDECK = NREST
      CALL SRTHND (PHAND)
      CALL SRTHND (WHAND)
      PCHIPS = PCHIPS - ANTE
      WCHIPS = WCHIPS - ANTE
      POT    = 2*ANTE
      PHASE  = 'BET1'
      CALL ITOA (HANDNO, NH, LH)
      CALL ITOA (ANTE, NA, LA)
      TEXT = 'HAND '//NH(1:LH)//'. ANTE '//NA(1:LA)//'.'
      CALL SAYPOT (TEXT(1:LENTRM(TEXT)))
      CALL ADD ('YOUR CARDS: '//HNDSTR(PHAND))
      CALL ASK
      RETURN
      END
C*********************************************************************
C*  SHUFFL -- A FRESH DECK IN ORDER, 2C 2D 2H 2S 3C ... AS, THEN A   *
C*            FISHER-YATES SHUFFLE DRIVEN BY LCGNXT.  THE SEED MIXES *
C*            THE HAND NUMBER AND BOTH STACKS WITH PRIME MULTIPLIERS *
C*            AND IS STIRRED THREE TIMES BEFORE THE FIRST CARD       *
C*            MOVES.  FOR STACKS NO REAL GAME REACHES THE SUM        *
C*            OVERFLOWS A FULLWORD AND WRAPS, SO THE SEED MAY BE     *
C*            ZERO OR NEGATIVE;  LCGNXT STILL GIVES A DECK, THE SAME *
C*            ONE FOR THE SAME STATE.                                *
C*********************************************************************
      SUBROUTINE SHUFFL
      INCLUDE 'PKRCOM.INC'
      INTEGER S, I, J, R, U
      CHARACTER*2 T
C
      S = MOD (MOD (HANDNO, 65521)*7919 + PCHIPS*104729
     *         + WCHIPS*224737, 2147483399) + 1
      DO 100 I = 1, 3
         CALL LCGNXT (S)
  100 CONTINUE
      DO 200 I = 1, 52
         R = (I-1)/4 + 1
         U = MOD (I-1, 4) + 1
         DECK(I) = RANKS(R:R)//SUITS(U:U)
  200 CONTINUE
      DO 300 I = 52, 2, -1
         CALL LCGNXT (S)
         J = MOD (S, I) + 1
         T = DECK(I)
         DECK(I) = DECK(J)
         DECK(J) = T
  300 CONTINUE
      RETURN
      END
C*********************************************************************
C*  PBET -- THE PLAYER BETS.  W.O.P.R. CALLS WITH ANY PAIR OR BETTER *
C*          AND THE ROUND ENDS, OR FOLDS AND THE PLAYER TAKES THE    *
C*          POT.                                                     *
C*********************************************************************
      SUBROUTINE PBET (ROUND)
      INCLUDE 'PKRCOM.INC'
      INTEGER ROUND, WCAT, WTB(NCARDS), LN
      CHARACTER*12 NUM
C
      IF (PCHIPS .LT. BET) CALL DIE ('CANNOT COVER BET')
      IF (WCHIPS .LT. BET) CALL DIE ('NO BETTING THIS ROUND')
      PCHIPS = PCHIPS - BET
      POT    = POT + BET
      CALL EVAL (WHAND, WCAT, WTB)
      IF (WCAT .GE. PAIR) THEN
         WCHIPS = WCHIPS - BET
         POT    = POT + BET
         CALL SAYPOT ('WOPR CALLS.')
         CALL ENDRND (ROUND)
      ELSE
         CALL ITOA (POT, NUM, LN)
         CALL ADD ('WOPR FOLDS. YOU WIN POT '//NUM(1:LN)//'.')
         PCHIPS = PCHIPS + POT
         CALL FINISH
      END IF
      RETURN
      END
C*********************************************************************
C*  PCHECK -- THE PLAYER CHECKS.  W.O.P.R. BETS ON ITS DOCTRINE IF A *
C*            BET CAN BE MADE (THE PLAYER MUST THEN CALL OR FOLD),   *
C*            OR CHECKS TOO AND THE ROUND ENDS.                      *
C*********************************************************************
      SUBROUTINE PCHECK (ROUND)
      INCLUDE 'PKRCOM.INC'
      INTEGER ROUND, WCAT, WTB(NCARDS)
      LOGICAL WBETS, BETSOK
C
      CALL EVAL (WHAND, WCAT, WTB)
      IF (ROUND .EQ. 1) THEN
         WBETS = WCAT .GE. TWOPR .OR.
     *           (WCAT .EQ. PAIR .AND. WTB(1) .GE. JACK)
      ELSE
         WBETS = WCAT .GE. TWOPR
      END IF
      IF (.NOT. BETSOK()) WBETS = .FALSE.
      IF (WBETS) THEN
         WCHIPS = WCHIPS - BET
         POT    = POT + BET
         IF (ROUND .EQ. 1) THEN
            PHASE = 'CALL1'
         ELSE
            PHASE = 'CALL2'
         END IF
         CALL ASK
      ELSE
         CALL ADD ('WOPR CHECKS.')
         CALL ENDRND (ROUND)
      END IF
      RETURN
      END
C*********************************************************************
C*  PCALL -- THE PLAYER CALLS W.O.P.R.'S BET AND THE ROUND ENDS.     *
C*********************************************************************
      SUBROUTINE PCALL (ROUND)
      INCLUDE 'PKRCOM.INC'
      INTEGER ROUND
C
      IF (PCHIPS .LT. BET) CALL DIE ('CANNOT COVER BET')
      PCHIPS = PCHIPS - BET
      POT    = POT + BET
      IF (ROUND .EQ. 1) CALL SAYPOT (' ')
      CALL ENDRND (ROUND)
      RETURN
      END
C*********************************************************************
C*  PFOLD -- THE PLAYER FOLDS;  W.O.P.R. TAKES THE POT.              *
C*********************************************************************
      SUBROUTINE PFOLD
      INCLUDE 'PKRCOM.INC'
      CHARACTER*12 NUM
      INTEGER LN
C
      CALL ITOA (POT, NUM, LN)
      CALL ADD ('YOU FOLD. WOPR WINS POT '//NUM(1:LN)//'.')
      WCHIPS = WCHIPS + POT
      CALL FINISH
      RETURN
      END
C*********************************************************************
C*  ENDRND -- A BETTING ROUND HAS ENDED WITH BOTH SIDES IN:  AFTER   *
C*            ROUND 1 COMES THE DRAW, AFTER ROUND 2 THE SHOWDOWN.    *
C*********************************************************************
      SUBROUTINE ENDRND (ROUND)
      INCLUDE 'PKRCOM.INC'
      INTEGER ROUND
C
      IF (ROUND .EQ. 1) THEN
         PHASE = 'DRAW'
         CALL ASK
      ELSE
         CALL SHOWDN
      END IF
      RETURN
      END
C*********************************************************************
C*  PDRAW -- THE PLAYER'S DRAW:  STAND PAT, OR  DRAW                 *
C*           <POSITIONS>,  THE NEW CARDS TAKEN FROM THE TOP OF THE   *
C*           DECK IN THE ORDER THE POSITIONS WERE TYPED.  THEN       *
C*           W.O.P.R. DRAWS AND THE SECOND BETTING ROUND OPENS.      *
C*********************************************************************
      SUBROUTINE PDRAW (MOVE)
      INCLUDE 'PKRCOM.INC'
      CHARACTER*(*) MOVE
      CHARACTER*2 C
      CHARACTER*12 NUM
      CHARACTER*14 HNDSTR
      INTEGER POSNS(3), NPOS, K, LN, LENTRM
C
      IF (MOVE .EQ. 'STAND PAT') THEN
         CALL ADD ('YOU STAND PAT.')
      ELSE IF (MOVE(1:5) .EQ. 'DRAW ' .AND. LENTRM(MOVE) .GE. 6) THEN
         CALL PRSPOS (MOVE(6:), POSNS, NPOS)
         DO 100 K = 1, NPOS
            CALL TAKE (C)
            PHAND(POSNS(K)) = C
  100    CONTINUE
         CALL SRTHND (PHAND)
         CALL ITOA (NPOS, NUM, LN)
         CALL ADD ('YOU DRAW '//NUM(1:LN)//'. YOUR CARDS: '//
     *             HNDSTR(PHAND))
      ELSE
         CALL DIE ('INVALID COMMAND')
      END IF
      CALL WDRAW
      PHASE = 'BET2'
      CALL ASK
      RETURN
      END
C*********************************************************************
C*  PRSPOS -- THE POSITIONS AFTER  DRAW:  ONE TO THREE OF 1-5, EACH  *
C*            A TOKEN OF ITS OWN, NONE TWICE.  ANYTHING ELSE IS      *
C*            INVALID DRAW.                                          *
C*********************************************************************
      SUBROUTINE PRSPOS (TEXT, POSNS, NPOS)
      CHARACTER*(*) TEXT
      INTEGER POSNS(3), NPOS, POS, IB, IE, P, K
C
      NPOS = 0
      POS  = 1
  100 CALL NXTTOK (TEXT, POS, IB, IE)
      IF (IB .EQ. 0) GO TO 300
      IF (IE .NE. IB) CALL DIE ('INVALID DRAW')
      P = INDEX ('12345', TEXT(IB:IB))
      IF (P .EQ. 0) CALL DIE ('INVALID DRAW')
      DO 200 K = 1, NPOS
         IF (POSNS(K) .EQ. P) CALL DIE ('INVALID DRAW')
  200 CONTINUE
      NPOS = NPOS + 1
      IF (NPOS .GT. 3) CALL DIE ('INVALID DRAW')
      POSNS(NPOS) = P
      GO TO 100
  300 IF (NPOS .EQ. 0) CALL DIE ('INVALID DRAW')
      RETURN
      END
C*********************************************************************
C*  WDRAW -- W.O.P.R.'S DRAW, BY ITS DOCTRINE:  PAT ON A STRAIGHT OR *
C*           BETTER;  WITH A PAIR OR BETTER IT KEEPS EVERY CARD      *
C*           WHOSE RANK IT HOLDS TWICE OR MORE;  WITH NOTHING IT     *
C*           KEEPS ITS TWO HIGHEST (THE FIRST TWO:  THE HAND IS      *
C*           SORTED).                                                *
C*********************************************************************
      SUBROUTINE WDRAW
      INCLUDE 'PKRCOM.INC'
      INTEGER WCAT, WTB(NCARDS), I, J, CNT, ND, LN, RANKOF
      LOGICAL KEEP(NCARDS)
      CHARACTER*2 C
      CHARACTER*12 NUM
C
      CALL EVAL (WHAND, WCAT, WTB)
      DO 200 I = 1, NCARDS
         IF (WCAT .GE. STRGHT) THEN
            KEEP(I) = .TRUE.
         ELSE IF (WCAT .GE. PAIR) THEN
            CNT = 0
            DO 100 J = 1, NCARDS
               IF (RANKOF(WHAND(J)) .EQ. RANKOF(WHAND(I)))
     *            CNT = CNT + 1
  100       CONTINUE
            KEEP(I) = CNT .GE. 2
         ELSE
            KEEP(I) = I .LE. 2
         END IF
  200 CONTINUE
      ND = 0
      DO 300 I = 1, NCARDS
         IF (.NOT. KEEP(I)) THEN
            CALL TAKE (C)
            WHAND(I) = C
            ND = ND + 1
         END IF
  300 CONTINUE
      IF (ND .EQ. 0) THEN
         CALL ADD ('WOPR STANDS PAT.')
      ELSE
         CALL SRTHND (WHAND)
         CALL ITOA (ND, NUM, LN)
         CALL ADD ('WOPR DRAWS '//NUM(1:LN)//'.')
      END IF
      RETURN
      END
C*********************************************************************
C*  TAKE -- TAKE THE TOP CARD OF THE DECK INTO C.  AN EMPTY DECK     *
C*          (ONLY A HAND-BUILT STATE CAN RUN ONE DOWN) IS DECK       *
C*          EXHAUSTED.                                               *
C*********************************************************************
      SUBROUTINE TAKE (C)
      INCLUDE 'PKRCOM.INC'
      CHARACTER*2 C
      INTEGER K
C
      IF (NDECK .LT. 1) CALL DIE ('DECK EXHAUSTED')
      C = DECK(1)
      DO 100 K = 1, NDECK - 1
         DECK(K) = DECK(K+1)
  100 CONTINUE
      NDECK = NDECK - 1
      RETURN
      END
C*********************************************************************
C*  SHOWDN -- BOTH HANDS SHOWN AND NAMED, THE BETTER TAKES THE POT;  *
C*            EQUAL HANDS SPLIT IT, AN ODD CHIP TO W.O.P.R.          *
C*********************************************************************
      SUBROUTINE SHOWDN
      INCLUDE 'PKRCOM.INC'
      INTEGER PCAT, PTB(NCARDS), WCAT, WTB(NCARDS), C, HALF, LN
      INTEGER CMPEVL, LENTRM
      CHARACTER*12 NUM
      CHARACTER*14 HNDSTR
      CHARACTER*15 CATNAM(HICARD:STFLSH)
      DATA CATNAM /'HIGH CARD', 'ONE PAIR', 'TWO PAIR',
     *             'THREE OF A KIND', 'STRAIGHT', 'FLUSH',
     *             'FULL HOUSE', 'FOUR OF A KIND', 'STRAIGHT FLUSH'/
C
      CALL EVAL (PHAND, PCAT, PTB)
      CALL EVAL (WHAND, WCAT, WTB)
      CALL ADD ('WOPR SHOWS '//HNDSTR(WHAND)//' -- '//
     *          CATNAM(WCAT)(1:LENTRM(CATNAM(WCAT))))
      CALL ADD ('YOU SHOW '//HNDSTR(PHAND)//' -- '//
     *          CATNAM(PCAT)(1:LENTRM(CATNAM(PCAT))))
      C = CMPEVL (PCAT, PTB, WCAT, WTB)
      IF (C .GT. 0) THEN
         CALL ITOA (POT, NUM, LN)
         CALL ADD ('YOU WIN POT '//NUM(1:LN)//'.')
         PCHIPS = PCHIPS + POT
      ELSE IF (C .LT. 0) THEN
         CALL ITOA (POT, NUM, LN)
         CALL ADD ('WOPR WINS POT '//NUM(1:LN)//'.')
         WCHIPS = WCHIPS + POT
      ELSE
         HALF = POT/2
         CALL ITOA (HALF, NUM, LN)
         CALL ADD ('SPLIT POT. EACH TAKES '//NUM(1:LN)//'.')
         PCHIPS = PCHIPS + HALF
         WCHIPS = WCHIPS + (POT - HALF)
      END IF
      CALL FINISH
      RETURN
      END
C*********************************************************************
C*  FINISH -- THE HAND IS SETTLED:  CLEAR THE TABLE, MOVE ON TO THE  *
C*            NEXT HAND NUMBER, AND SAY WHERE THE GAME STANDS.       *
C*********************************************************************
      SUBROUTINE FINISH
      INCLUDE 'PKRCOM.INC'
C
      POT    = 0
      NDECK  = 0
      PHASE  = 'IDLE'
      HANDNO = HANDNO + 1
      CALL ASK
      RETURN
      END
C*********************************************************************
C*  SHWNEW -- THE DISPLAY FOR A NEW GAME.                            *
C*********************************************************************
      SUBROUTINE SHWNEW
      INCLUDE 'PKRCOM.INC'
      CHARACTER*12 NA, NB, NS
      INTEGER LA, LB, LS
C
      CALL ITOA (ANTE, NA, LA)
      CALL ITOA (BET, NB, LB)
      CALL ITOA (STAKE, NS, LS)
      CALL ADD ('FIVE CARD DRAW POKER. FIXED LIMIT.')
      CALL ADD ('ANTE '//NA(1:LA)//'. BET '//NB(1:LB)//
     *          '. YOU AND WOPR START WITH '//NS(1:LS)//' CHIPS.')
      CALL ASKDL
      RETURN
      END
C*********************************************************************
C*  SHWQRY -- THE DISPLAY FOR A QUERY:  THE PLAYER'S CARDS AND THE   *
C*            POT WHILE A HAND IS OUT, THEN THE QUESTION THE PHASE   *
C*            ASKS.                                                  *
C*********************************************************************
      SUBROUTINE SHWQRY
      INCLUDE 'PKRCOM.INC'
      CHARACTER*14 HNDSTR
C
      IF (PHASE .NE. 'IDLE') THEN
         CALL ADD ('YOUR CARDS: '//HNDSTR(PHAND))
         IF (PHASE .NE. 'CALL1' .AND. PHASE .NE. 'CALL2')
     *      CALL SAYPOT (' ')
      END IF
      CALL ASK
      RETURN
      END
C*********************************************************************
C*  ASK -- END THE DISPLAY WITH WHAT THE PHASE ASKS OF THE PLAYER.   *
C*         BETWEEN HANDS:  WHO IS OUT OF CHIPS, OR THE STACKS AND    *
C*         THE NEXT DEAL.  TO BET:  BET OR CHECK?, OR CHECK? ALONE   *
C*         WHEN NO BET CAN BE MADE.  FACING A BET:  W.O.P.R.'S BET   *
C*         AND CALL OR FOLD?.  AT THE DRAW:  DRWASK.  A MOVE AND A   *
C*         QUERY BOTH END HERE, SO THEY CANNOT TELL THE PLAYER       *
C*         DIFFERENT THINGS.                                         *
C*********************************************************************
      SUBROUTINE ASK
      INCLUDE 'PKRCOM.INC'
      CHARACTER*12 N1, N2
      CHARACTER*8 STATOF
      INTEGER L1, L2
      LOGICAL BETSOK
C
      IF (PHASE .EQ. 'IDLE') THEN
         IF (STATOF() .EQ. 'LOSS') THEN
            CALL ADD ('YOU ARE OUT OF CHIPS. WOPR WINS.')
         ELSE IF (STATOF() .EQ. 'WIN') THEN
            CALL ADD ('WOPR IS OUT OF CHIPS. YOU WIN.')
         ELSE
            CALL ITOA (PCHIPS, N1, L1)
            CALL ITOA (WCHIPS, N2, L2)
            CALL ADD ('CHIPS  YOU '//N1(1:L1)//'  WOPR '//N2(1:L2)//
     *                '.')
            CALL ASKDL
         END IF
      ELSE IF (PHASE .EQ. 'BET1' .OR. PHASE .EQ. 'BET2') THEN
         IF (BETSOK()) THEN
            CALL ADD ('BET OR CHECK?')
         ELSE
            CALL ADD ('CHECK?')
         END IF
      ELSE IF (PHASE .EQ. 'CALL1' .OR. PHASE .EQ. 'CALL2') THEN
         CALL ITOA (BET, N1, L1)
         CALL SAYPOT ('WOPR BETS '//N1(1:L1)//'.')
         CALL ADD ('CALL OR FOLD?')
      ELSE
         CALL ADD (DRWASK)
      END IF
      RETURN
      END
C*********************************************************************
C*  ASKDL -- TYPE DEAL FOR HAND <N>.                                 *
C*********************************************************************
      SUBROUTINE ASKDL
      INCLUDE 'PKRCOM.INC'
      CHARACTER*12 NUM
      INTEGER LN
C
      CALL ITOA (HANDNO, NUM, LN)
      CALL ADD ('TYPE DEAL FOR HAND '//NUM(1:LN)//'.')
      RETURN
      END
C*********************************************************************
C*  SAYPOT -- THE POT:  <HEAD> POT <N>.,  OR  POT <N>.  ALONE WHEN   *
C*            HEAD IS BLANK.                                         *
C*********************************************************************
      SUBROUTINE SAYPOT (HEAD)
      INCLUDE 'PKRCOM.INC'
      CHARACTER*(*) HEAD
      CHARACTER*60 TEXT
      CHARACTER*12 NUM
      INTEGER LN
C
      CALL ITOA (POT, NUM, LN)
      IF (HEAD .EQ. ' ') THEN
         TEXT = 'POT '//NUM(1:LN)//'.'
      ELSE
         TEXT = HEAD//' POT '//NUM(1:LN)//'.'
      END IF
      CALL ADD (TEXT)
      RETURN
      END
C*********************************************************************
C*  BETSOK -- .TRUE. WHEN A BET CAN BE MADE:  BOTH STACKS COVER IT.  *
C*********************************************************************
      LOGICAL FUNCTION BETSOK ()
      INCLUDE 'PKRCOM.INC'
C
      BETSOK = PCHIPS .GE. BET .AND. WCHIPS .GE. BET
      RETURN
      END
C*********************************************************************
C*  STATOF -- THE GAME'S STATUS AS THE PLAYER SEES IT:  LOSS OR WIN  *
C*            ONCE A HAND HAS SETTLED WITH A SIDE AT ZERO (THE       *
C*            PLAYER'S STACK LOOKED AT FIRST), ELSE PLAYING.         *
C*********************************************************************
      CHARACTER*8 FUNCTION STATOF ()
      INCLUDE 'PKRCOM.INC'
C
      IF (PHASE .EQ. 'IDLE' .AND. PCHIPS .EQ. 0) THEN
         STATOF = 'LOSS'
      ELSE IF (PHASE .EQ. 'IDLE' .AND. WCHIPS .EQ. 0) THEN
         STATOF = 'WIN'
      ELSE
         STATOF = 'PLAYING'
      END IF
      RETURN
      END
C*********************************************************************
C*  EVAL -- RANK A HAND OF FIVE:  CAT, ITS CATEGORY (PKRCOM), AND    *
C*          TB, THE RANKS THAT BREAK A TIE, COMPARED LEFT TO         *
C*          RIGHT.  THE HAND MUST BE SORTED HIGH TO LOW              *
C*          (SRTHND):  THE STRAIGHT TEST READS ITS ENDS.  THE WHEEL, *
C*          A 5 4 3 2, IS A STRAIGHT AND PLAYS FIVE-HIGH.            *
C*********************************************************************
      SUBROUTINE EVAL (H, CAT, TB)
      INCLUDE 'PKRCOM.INC'
      CHARACTER*2 H(NCARDS)
      INTEGER CAT, TB(NCARDS)
      INTEGER R(NCARDS), CNT(2:ACE), I, V, HI, QUAD, TRIP, P1, P2
      INTEGER RANKOF, SUITOF
      LOGICAL ISFL, ISST, DSTNCT
C
C  THE RANKS, HIGH TO LOW;  ONE SUIT OR NOT;  HOW MANY OF EACH RANK
C
      DO 100 I = 1, NCARDS
         R(I) = RANKOF (H(I))
  100 CONTINUE
      ISFL = .TRUE.
      DO 200 I = 2, NCARDS
         IF (SUITOF(H(I)) .NE. SUITOF(H(1))) ISFL = .FALSE.
  200 CONTINUE
      DO 300 V = 2, ACE
         CNT(V) = 0
  300 CONTINUE
      DO 400 I = 1, NCARDS
         CNT(R(I)) = CNT(R(I)) + 1
  400 CONTINUE
C
C  THE FOUR, THE THREE AND THE PAIRS (P1 THE HIGHER), THEN THE
C  STRAIGHT, WHICH NEEDS FIVE DIFFERENT RANKS
C
      QUAD = 0
      TRIP = 0
      P1   = 0
      P2   = 0
      DO 500 V = ACE, 2, -1
         IF (CNT(V) .EQ. 4) QUAD = V
         IF (CNT(V) .EQ. 3) TRIP = V
         IF (CNT(V) .EQ. 2) THEN
            IF (P1 .EQ. 0) THEN
               P1 = V
            ELSE
               P2 = V
            END IF
         END IF
  500 CONTINUE
      DSTNCT = QUAD .EQ. 0 .AND. TRIP .EQ. 0 .AND. P1 .EQ. 0
      ISST = .FALSE.
      HI   = 0
      IF (DSTNCT) THEN
         IF (R(1) - R(NCARDS) .EQ. 4) THEN
            ISST = .TRUE.
            HI   = R(1)
         ELSE IF (R(1) .EQ. ACE .AND. R(2) .EQ. 5) THEN
            ISST = .TRUE.
            HI   = 5
         END IF
      END IF
C
C  THE CATEGORY, BEST FIRST
C
      DO 600 I = 1, NCARDS
         TB(I) = 0
  600 CONTINUE
      IF (ISST .AND. ISFL) THEN
         CAT   = STFLSH
         TB(1) = HI
      ELSE IF (QUAD .GT. 0) THEN
         CAT   = QUADS
         TB(1) = QUAD
         CALL KICKRS (CNT, TB, 2)
      ELSE IF (TRIP .GT. 0 .AND. P1 .GT. 0) THEN
         CAT   = FULHSE
         TB(1) = TRIP
         TB(2) = P1
      ELSE IF (ISFL) THEN
         CAT = FLUSH
         DO 700 I = 1, NCARDS
            TB(I) = R(I)
  700    CONTINUE
      ELSE IF (ISST) THEN
         CAT   = STRGHT
         TB(1) = HI
      ELSE IF (TRIP .GT. 0) THEN
         CAT   = TRIPS
         TB(1) = TRIP
         CALL KICKRS (CNT, TB, 2)
      ELSE IF (P2 .GT. 0) THEN
         CAT   = TWOPR
         TB(1) = P1
         TB(2) = P2
         CALL KICKRS (CNT, TB, 3)
      ELSE IF (P1 .GT. 0) THEN
         CAT   = PAIR
         TB(1) = P1
         CALL KICKRS (CNT, TB, 2)
      ELSE
         CAT = HICARD
         DO 800 I = 1, NCARDS
            TB(I) = R(I)
  800    CONTINUE
      END IF
      RETURN
      END
C*********************************************************************
C*  KICKRS -- THE UNMATCHED RANKS, HIGH TO LOW, INTO TB FROM TB(K0). *
C*********************************************************************
      SUBROUTINE KICKRS (CNT, TB, K0)
      INCLUDE 'PKRCOM.INC'
      INTEGER CNT(2:ACE), TB(NCARDS), K0, K, V
C
      K = K0
      DO 100 V = ACE, 2, -1
         IF (CNT(V) .EQ. 1) THEN
            TB(K) = V
            K = K + 1
         END IF
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  CMPEVL -- COMPARE TWO RANKED HANDS:  1 WHEN THE FIRST IS BETTER, *
C*            -1 WHEN THE SECOND IS, 0 WHEN THEY TIE.                *
C*********************************************************************
      INTEGER FUNCTION CMPEVL (CA, TA, CB, TB)
      INCLUDE 'PKRCOM.INC'
      INTEGER CA, TA(NCARDS), CB, TB(NCARDS), I
C
      CMPEVL = 0
      IF (CA .GT. CB) THEN
         CMPEVL = 1
      ELSE IF (CA .LT. CB) THEN
         CMPEVL = -1
      ELSE
         DO 100 I = 1, NCARDS
            IF (TA(I) .GT. TB(I)) THEN
               CMPEVL = 1
               RETURN
            ELSE IF (TA(I) .LT. TB(I)) THEN
               CMPEVL = -1
               RETURN
            END IF
  100    CONTINUE
      END IF
      RETURN
      END
C*********************************************************************
C*  ADD -- ONE MORE LINE FOR THE DISPLAY BLOCK.                      *
C*********************************************************************
      SUBROUTINE ADD (TEXT)
      INCLUDE 'PKRCOM.INC'
      CHARACTER*(*) TEXT
C
      NDISP = NDISP + 1
      DISP(NDISP) = TEXT
      RETURN
      END
C*********************************************************************
C*  HNDSTR -- A HAND OF FIVE AS TEXT, BLANKS BETWEEN.                *
C*********************************************************************
      CHARACTER*14 FUNCTION HNDSTR (H)
      CHARACTER*2 H(5)
C
      HNDSTR = H(1)//' '//H(2)//' '//H(3)//' '//H(4)//' '//H(5)
      RETURN
      END
C*********************************************************************
C*  SRTHND -- SORT A HAND OF FIVE HIGH TO LOW, BY RANK, THEN BY SUIT *
C*            (S H D C).  AN INSERTION SORT:  CARDS THAT COMPARE     *
C*            EQUAL (ONLY A HAND-BUILT STATE HAS ANY) KEEP THEIR     *
C*            ORDER.  IT DOES NOT COPY PKRCOM:  H IS ONE OF THE      *
C*            HANDS IN /TABLEC/, AND A DUMMY ARGUMENT THAT IS ALSO   *
C*            IN COMMON MUST NOT BE DEFINED.                         *
C*********************************************************************
      SUBROUTINE SRTHND (H)
      CHARACTER*2 H(5), T
      INTEGER I, J, CRDKEY
C
      DO 300 I = 2, 5
         T = H(I)
         J = I - 1
  100    IF (J .GE. 1) THEN
            IF (CRDKEY(H(J)) .GE. CRDKEY(T)) GO TO 200
            H(J+1) = H(J)
            J = J - 1
            GO TO 100
         END IF
  200    H(J+1) = T
  300 CONTINUE
      RETURN
      END
C*********************************************************************
C*  CRDKEY -- A CARD'S SORTING KEY:  RANK FIRST, THEN SUIT.          *
C*********************************************************************
      INTEGER FUNCTION CRDKEY (C)
      CHARACTER*2 C
      INTEGER RANKOF, SUITOF
C
      CRDKEY = RANKOF(C)*4 + SUITOF(C)
      RETURN
      END
C*********************************************************************
C*  RANKOF -- A CARD'S RANK, 2 TO 14 (ACE).                          *
C*********************************************************************
      INTEGER FUNCTION RANKOF (C)
      INCLUDE 'PKRCOM.INC'
      CHARACTER*2 C
C
      RANKOF = INDEX (RANKS, C(1:1))
      IF (RANKOF .GT. 0) RANKOF = RANKOF + 1
      RETURN
      END
C*********************************************************************
C*  SUITOF -- A CARD'S SUIT, 1 TO 4 (C D H S).                       *
C*********************************************************************
      INTEGER FUNCTION SUITOF (C)
      INCLUDE 'PKRCOM.INC'
      CHARACTER*2 C
C
      SUITOF = INDEX (SUITS, C(2:2))
      RETURN
      END
C*********************************************************************
C*  ISCARD -- .TRUE. WHEN TOK IS A CARD:  TWO CHARACTERS, A RANK AND *
C*            A SUIT.                                                *
C*********************************************************************
      LOGICAL FUNCTION ISCARD (TOK)
      INCLUDE 'PKRCOM.INC'
      CHARACTER*(*) TOK
C
      ISCARD = .FALSE.
      IF (LEN(TOK) .NE. 2) RETURN
      IF (INDEX(RANKS, TOK(1:1)) .EQ. 0) RETURN
      IF (INDEX(SUITS, TOK(2:2)) .EQ. 0) RETURN
      ISCARD = .TRUE.
      RETURN
      END
