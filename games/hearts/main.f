C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = HEARTS                                        *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. GAME LIBRARY -- HEARTS               *
C*                                                                   *
C*  FUNCTION         = PLAYS ONE TURN OF FOUR-HAND HEARTS.  THE      *
C*                     PLAYER IS SOUTH;  W.O.P.R. PLAYS WEST, NORTH  *
C*                     AND EAST.  READS ONE WOPR/1 REQUEST FRAME,    *
C*                     WRITES ONE RESPONSE FRAME, AND STOPS.  NO     *
C*                     NETWORK, NO FILES, NOTHING KEPT BETWEEN       *
C*                     CALLS:  THE GAME TRAVELS IN THE STATE BLOCK.  *
C*                     THE SAME STATE AND INPUT ALWAYS GIVE THE SAME *
C*                     RESPONSE, BYTE FOR BYTE.                      *
C*                     AFTER EVERY CARD SOUTH PLAYS, THE W.O.P.R.    *
C*                     SEATS ANSWER, TRICKS RESOLVE, HANDS SCORE AND *
C*                     THE NEXT HAND IS DEALT, ALL WITHIN THE SAME   *
C*                     MOVE, UNTIL SOUTH IS TO PLAY AGAIN OR THE     *
C*                     GAME ENDS.                                    *
C*                                                                   *
C*  INPUT            = UNIT 5.  WOPR/1 HEARTS NEW|MOVE|QUERY         *
C*                              STATE <N>, THEN N STATE LINES        *
C*                              INPUT <CARD>        (OPTIONAL)       *
C*                              END                                  *
C*                     NEW    STATE 0.  DEAL HAND ONE;  THE W.O.P.R. *
C*                            SEATS PLAY UP TO SOUTH'S FIRST TURN.   *
C*                     MOVE   SOUTH PLAYS THE CARD, AS IN  INPUT QS  *
C*                            OR  INPUT TH.  THE INPUT LINE IS       *
C*                            REQUIRED:  ONE PLAYER, AS IN POKER,    *
C*                            AND THE ENGINE NEVER PLAYS FOR SOUTH.  *
C*                     QUERY  WRITE THE STATE AND THE POSITION       *
C*                            FACING SOUTH;  CHANGES NOTHING.        *
C*                     NEW AND QUERY IGNORE AN INPUT LINE.           *
C*                                                                   *
C*  OUTPUT           = UNIT 6.  HEADER, STATE, DISPLAY, STATUS,      *
C*                              RESULT WHEN THE GAME IS OVER, END.   *
C*                     STATUS IS SOUTH'S:  WIN ONLY WHEN SOUTH IS    *
C*                     STRICTLY LOWEST, LOSS OTHERWISE;  TIES GO TO  *
C*                     THE MACHINE.  RESULT NAMES THE WINNER (SOUTH, *
C*                     OR THE FIRST OF WEST, NORTH, EAST AT THE      *
C*                     LOWEST TOTAL) AND ITS POINTS.  THE DISPLAY    *
C*                     CALLS SOUTH  SOUTH (YOU);  THE STATE BLOCK    *
C*                     NEVER DOES.                                   *
C*                                                                   *
C*  STATE BLOCK      = TEN LINES, OPAQUE OUTSIDE THIS GAME:          *
C*                     HAND <N>               THE HAND, FROM 1       *
C*                     SCORES <S> <W> <N> <E> GAME TOTALS            *
C*                     TAKEN <S> <W> <N> <E>  TAKEN THIS HAND        *
C*                     LEAD <SEAT>            WHO LED THE TRICK      *
C*                     TRICK <CARDS>|-        THE TRICK SO FAR       *
C*                     BROKEN Y|N             HEARTS BROKEN          *
C*                     SOUTH <CARDS>|-        THE FOUR HANDS         *
C*                     WEST <CARDS>|-                                *
C*                     NORTH <CARDS>|-                               *
C*                     EAST <CARDS>|-                                *
C*                     SEATS ARE NAMED SOUTH, WEST, NORTH, EAST;     *
C*                     THE SCORES AND TAKEN LINES ARE IN THAT ORDER, *
C*                     AND THE TRICK IN PLAY ORDER, LEADER FIRST.  A *
C*                     CARD IS RANK THEN SUIT:  RANKS 2-9 T J Q K A  *
C*                     (T = TEN), SUITS C D S H.  THE HANDS THIS     *
C*                     GAME DEALS ARE SORTED C, D, S, H, RANK UP;  A *
C*                     STATE BUILT BY HAND MAY HOLD THEM IN ANY      *
C*                     ORDER, AND THEY ARE KEPT IN THAT ORDER.  A    *
C*                     STATE THAT IS NOT OVER IS ALWAYS SOUTH TO     *
C*                     PLAY.  ONCE ANY SCORE REACHES 100 THE HANDS   *
C*                     AND THE TRICK ARE EMPTY AND THE GAME IS OVER. *
C*                     CHKSTA REFUSES A STATE THAT DISAGREES WITH    *
C*                     ITSELF.                                       *
C*                                                                   *
C*  RULES            = A CASUAL VARIANT, KEPT PERIOD-SIMPLE:         *
C*                     - NO PASSING, SO AN INPUT IS ONLY EVER A      *
C*                       CARD.                                       *
C*                     - THE HOLDER OF THE TWO OF CLUBS LEADS IT TO  *
C*                       TRICK ONE.                                  *
C*                     - NO POINTS ON THE FIRST TRICK, UNLESS A HAND *
C*                       HOLDS NOTHING BUT POINT CARDS.              *
C*                     - HEARTS MAY NOT LEAD UNTIL BROKEN, UNLESS A  *
C*                       HAND HOLDS ONLY HEARTS.  ANY HEART PLAYED   *
C*                       BREAKS HEARTS;  THE QUEEN OF SPADES DOES    *
C*                       NOT, AND MAY BE LED AT ANY TIME.            *
C*                     - A HEART SCORES 1, THE QUEEN OF SPADES 13.   *
C*                       TAKING ALL 26 SHOOTS THE MOON:  26 TO EACH  *
C*                       OPPONENT INSTEAD.                           *
C*                     - A HAND ENDING WITH ANY TOTAL AT 100 OR MORE *
C*                       ENDS THE GAME, AND THE LOWEST TOTAL WINS.   *
C*                                                                   *
C*  THE SHUFFLE      = FISHER-YATES, DRIVEN BY LEHMER'S GENERATOR    *
C*                     (LCGNXT IN WOPRLIB), SEEDED FROM THE HAND     *
C*                     NUMBER AND ALL FOUR SCORES, NEVER FROM A      *
C*                     CLOCK.  SCORES ONLY CHANGE BETWEEN HANDS, SO  *
C*                     THE SEED IS STABLE, AND THE HANDS RIDE IN THE *
C*                     STATE BLOCK, SO NOTHING IS DEALT AGAIN IN     *
C*                     MID-HAND.  EVERY NEW GAME OPENS WITH THE SAME *
C*                     DEAL.  THE SEED IS NEVER ABOVE 9029889 (HAND  *
C*                     1000, EVERY SCORE 999), WELL INSIDE WHAT      *
C*                     LCGNXT TAKES.                                 *
C*                                                                   *
C*  SEAT DOCTRINE    = EACH W.O.P.R. SEAT DECIDES FROM ITS OWN HAND  *
C*                     AND THE CARDS ON THE TABLE, THE SAME WAY      *
C*                     EVERY TIME:                                   *
C*                     - LEADING:  THE TWO OF CLUBS ON TRICK ONE;    *
C*                       OTHERWISE THE LOWEST CARD THAT IS NOT A     *
C*                       HEART, BY RANK, THEN C, D, S ON A TIE.  A   *
C*                       HEART ONLY WHEN NOTHING ELSE IS LEFT:  IT   *
C*                       NEVER LEADS HEARTS BY CHOICE, BROKEN OR     *
C*                       NOT.                                        *
C*                     - FOLLOWING SUIT:  THE HIGHEST CARD THAT      *
C*                       STILL LOSES THE TRICK (DUCK HIGH);  FORCED  *
C*                       TO WIN, THE LOWEST CARD OF THE SUIT         *
C*                       (CHEAPEST WIN).                             *
C*                     - VOID IN THE SUIT LED:  ON TRICK ONE THE     *
C*                       HIGHEST CARD WORTH NO POINTS;  OTHERWISE    *
C*                       THE QUEEN OF SPADES IF HELD, ELSE THE       *
C*                       HIGHEST HEART, ELSE THE HIGHEST CARD (RANK  *
C*                       FIRST, THEN C, D, S, H).                    *
C*                     LOWEST AND HIGHEST AMONG THE HEARTS, AND      *
C*                     AMONG THE CARDS OF THE SUIT LED, ARE READ     *
C*                     FROM WHERE THE CARDS SIT IN THE HAND, WHICH   *
C*                     IS RIGHT FOR THE SORTED HANDS THIS GAME       *
C*                     DEALS.  ON A HAND-BUILT STATE WITH AN         *
C*                     UNSORTED HAND THE SEAT GOES BY POSITION, AS   *
C*                     IT ALWAYS HAS.                                *
C*                                                                   *
C*  ERRORS           = A RULE BROKEN BY SOUTH (A BAD CARD, A CARD    *
C*                     NOT HELD, NOT FOLLOWING SUIT, NOT LEADING THE *
C*                     TWO OF CLUBS, LEADING HEARTS UNBROKEN, POINTS *
C*                     ON TRICK ONE) IS AN ERROR FRAME AND A         *
C*                     NON-ZERO EXIT, AS IN THE OTHER GAMES.  THE    *
C*                     HOST KEEPS THE STORED STATE, SO THE HAND GOES *
C*                     ON WITH THE NEXT INPUT.                       *
C*                                                                   *
C*  PERIOD           = FORTRAN 77 AS VS FORTRAN TOOK IT, WITH        *
C*                     INCLUDE.  NO LIBRARY BUT WOPRLIB, NO CLOCK.   *
C*                     THE MEMORY BUDGET IS IN THE MANIFEST;         *
C*                     PACK.MD HAS THE WIRE FORMAT.                  *
C*                                                                   *
C*  EXIT, NORMAL     = STOP                                          *
C*  EXIT, ERROR      = STOP 1, AFTER AN ERROR FRAME (DIE IN WOPRLIB) *
C*                                                                   *
C*  COPY MEMBERS     = HRTCOM                                        *
C*                                                                   *
C*  ROUTINES         = THE TABLES   HRTNMS (BLOCK DATA)              *
C*                     THE FRAME    RDSTAT PRSFOU PRSLED PRSBRK      *
C*                                  PRSCDS CARDOF GETINP CHKSTA      *
C*                                  WRSTAT WRDISP                    *
C*                     THE GAME     DEALHD VALSTH PLAYCD RMVCRD      *
C*                                  ADVANC RSVTRK SCORHD CHOOSE      *
C*                                  LEADCD FOLLCD VOIDCD TERMNL      *
C*                                  SOUWIN WINSET                    *
C*                     THE DISPLAY  QRYDSP SHOWPS SAYBRK ADDDSP      *
C*                                  TRKLIN TALLY FOURNM CRDFLD       *
C*                                  SEATDS                           *
C*                     SERVICE      CARDST RANKOF SUITOF ISPNT PTSOF *
C*                                  CKEY SEATAT CURTRK FINDCD HOLDS  *
C*                                  HOLDER SRTCDS CATTXT             *
C*                     WOPRLIB      SETID RDLINE PRSHDR PRSCNT       *
C*                                  PRSINT PUTHDR PUT DIE NXTTOK     *
C*                                  CTOI ITOA LENTRM LCGNXT          *
C*                                                                   *
C*********************************************************************
      PROGRAM HEARTS
      INCLUDE 'HRTCOM.INC'
      CHARACTER*1024 LINE
      CHARACTER*64 MOVE
      CHARACTER*12 NUM
      CHARACTER*8 CMD, ST
      LOGICAL HASINP, TERMNL, SOUWIN
      INTEGER NSTATE, MCARD, I, W, LN, LW, PRSCNT, CARDOF, WINSET
      INTEGER LENTRM
C
      CALL SETID ('hearts')
      HANDNO = 1
      DO 100 I = 1, 4
         SCORES(I) = 0
         TAKEN(I)  = 0
         NH(I)     = 0
  100 CONTINUE
      NTR    = 0
      LEAD   = 1
      BROKEN = .FALSE.
      PENDBR = .FALSE.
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
C  THE TURN.  QUERY CHANGES NOTHING.
C
      IF (CMD .EQ. 'NEW') THEN
         CALL DEALHD
         CALL ADDDSP ('HEARTS <3 <3 <3 HAND 1')
         CALL ADDDSP ('YOU ARE SOUTH. JOSHUA PLAYS WEST, NORTH, EAST.')
         CALL ADDDSP ('CARDS ARE RANK+SUIT')
         CALL ADDDSP ('    RANKS: 2-9 T J Q K A (T = TEN)')
         CALL ADDDSP ('    SUITS: C CLUBS D DIAMONDS S SPADES H HEARTS')
         CALL ADVANC
         CALL SHOWPS
      ELSE IF (CMD .EQ. 'QUERY') THEN
         CALL QRYDSP
      ELSE
         IF (TERMNL()) CALL DIE ('GAME ALREADY OVER')
         IF (.NOT. HASINP) CALL DIE ('INPUT REQUIRED')
         MCARD = CARDOF (MOVE)
         IF (MCARD .LT. 0) CALL DIE (BADCRD)
         CALL VALSTH (MCARD)
         CALL PLAYCD (1, MCARD)
         CALL ADVANC
         IF (.NOT. TERMNL()) CALL SHOWPS
      END IF
C
C  RESPONSE FRAME
C
      IF (.NOT. TERMNL()) THEN
         ST = 'PLAYING'
      ELSE IF (SOUWIN()) THEN
         ST = 'WIN'
      ELSE
         ST = 'LOSS'
      END IF
      CALL PUTHDR
      CALL WRSTAT
      CALL WRDISP
      CALL PUT ('STATUS '//ST(1:LENTRM(ST)))
      IF (TERMNL()) THEN
         W = WINSET ()
         LW = LENTRM (SEATNM(W))
         CALL ITOA (SCORES(W), NUM, LN)
         CALL PUT ('RESULT '//SEATNM(W)(1:LW)//' WINS WITH '//
     *             NUM(1:LN)//' POINTS.')
      END IF
      CALL PUT ('END')
      STOP
      END
C*********************************************************************
C*  HRTNMS -- THE NAMES OF THE SEATS AND THE SUITS.                  *
C*********************************************************************
      BLOCK DATA HRTNMS
      INCLUDE 'HRTCOM.INC'
      DATA SEATNM /'SOUTH', 'WEST', 'NORTH', 'EAST'/
      DATA SUITNM /'CLUBS', 'DIAMONDS', 'SPADES', 'HEARTS'/
      END
C*********************************************************************
C*  RDSTAT -- READ THE TEN LINES OF THE STATE BLOCK INTO /HRTGAM/.   *
C*********************************************************************
      SUBROUTINE RDSTAT
      INCLUDE 'HRTCOM.INC'
      CHARACTER*1024 LINE
      INTEGER K, L, PRSINT, LENTRM
C
      CALL RDLINE (LINE)
      HANDNO = PRSINT (LINE, 'HAND ')
      CALL RDLINE (LINE)
      CALL PRSFOU (LINE, 'SCORES ', SCORES)
      CALL RDLINE (LINE)
      CALL PRSFOU (LINE, 'TAKEN ', TAKEN)
      CALL RDLINE (LINE)
      CALL PRSLED (LINE)
      CALL RDLINE (LINE)
      CALL PRSCDS (LINE, 'TRICK ', TRICK, NTR, 4)
      CALL RDLINE (LINE)
      CALL PRSBRK (LINE)
      DO 100 K = 1, 4
         CALL RDLINE (LINE)
         L = LENTRM (SEATNM(K))
         CALL PRSCDS (LINE, SEATNM(K)(1:L)//' ', HANDS(1,K), NH(K),
     *                NCARD)
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  PRSFOU -- A LINE OF FOUR NUMBERS,  <KEY><S> <W> <N> <E>,  ONE    *
C*            PER SEAT.  EACH IS 0 TO MAXNUM.                        *
C*********************************************************************
      SUBROUTINE PRSFOU (LINE, KEY, V)
      INCLUDE 'HRTCOM.INC'
      CHARACTER*(*) LINE, KEY
      INTEGER V(4), J, K, POS, IB, IE, LENTRM, CTOI
C
      K = LEN (KEY)
      IF (LENTRM(LINE) .LE. K .OR. LINE(1:K) .NE. KEY)
     *   CALL DIE ('BAD STATE LINE')
      POS = K + 1
      DO 100 J = 1, 4
         CALL NXTTOK (LINE, POS, IB, IE)
         IF (IB .EQ. 0) CALL DIE ('BAD STATE LINE')
         V(J) = CTOI (LINE(IB:IE))
         IF (V(J) .LT. 0 .OR. V(J) .GT. MAXNUM)
     *      CALL DIE ('BAD STATE LINE')
  100 CONTINUE
      CALL NXTTOK (LINE, POS, IB, IE)
      IF (IB .NE. 0) CALL DIE ('BAD STATE LINE')
      RETURN
      END
C*********************************************************************
C*  PRSLED -- THE LEAD LINE,  LEAD <SEAT>.                           *
C*********************************************************************
      SUBROUTINE PRSLED (LINE)
      INCLUDE 'HRTCOM.INC'
      CHARACTER*(*) LINE
      INTEGER S, LENTRM
C
      IF (LENTRM(LINE) .LE. 5 .OR. LINE(1:5) .NE. 'LEAD ')
     *   CALL DIE ('BAD STATE LINE')
      LEAD = 0
      DO 100 S = 1, 4
         IF (LINE(6:) .EQ. SEATNM(S)) LEAD = S
  100 CONTINUE
      IF (LEAD .EQ. 0) CALL DIE ('BAD STATE LINE')
      RETURN
      END
C*********************************************************************
C*  PRSBRK -- THE BROKEN LINE,  BROKEN Y  OR  BROKEN N.              *
C*********************************************************************
      SUBROUTINE PRSBRK (LINE)
      INCLUDE 'HRTCOM.INC'
      CHARACTER*(*) LINE
C
      IF (LINE .EQ. 'BROKEN Y') THEN
         BROKEN = .TRUE.
      ELSE IF (LINE .EQ. 'BROKEN N') THEN
         BROKEN = .FALSE.
      ELSE
         CALL DIE ('BAD STATE LINE')
      END IF
      RETURN
      END
C*********************************************************************
C*  PRSCDS -- A LINE OF CARDS,  <KEY><CARDS>:  TWO-CHARACTER CARDS   *
C*            WITH BLANKS BETWEEN, OR - FOR NONE.  AT MOST MAXN.     *
C*********************************************************************
      SUBROUTINE PRSCDS (LINE, KEY, ARR, N, MAXN)
      CHARACTER*(*) LINE, KEY
      INTEGER MAXN, ARR(MAXN), N, K, POS, IB, IE, LENTRM, CARDOF
C
      K = LEN (KEY)
      N = 0
      IF (LENTRM(LINE) .LE. K .OR. LINE(1:K) .NE. KEY)
     *   CALL DIE ('BAD STATE LINE')
      POS = K + 1
      CALL NXTTOK (LINE, POS, IB, IE)
      IF (LINE(IB:) .EQ. '-') RETURN
  100 IF (IB .NE. 0) THEN
         N = N + 1
         IF (N .GT. MAXN) CALL DIE ('BAD STATE LINE')
         ARR(N) = CARDOF (LINE(IB:IE))
         IF (ARR(N) .LT. 0) CALL DIE ('BAD STATE LINE')
         CALL NXTTOK (LINE, POS, IB, IE)
         GO TO 100
      END IF
      RETURN
      END
C*********************************************************************
C*  CARDOF -- ONE CARD, RANK THEN SUIT, AS AN INTEGER 0-51.  -1 WHEN *
C*            TOK IS NOT A CARD.                                     *
C*********************************************************************
      INTEGER FUNCTION CARDOF (TOK)
      INCLUDE 'HRTCOM.INC'
      CHARACTER*(*) TOK
      INTEGER R, S, LENTRM
C
      CARDOF = -1
      IF (LENTRM(TOK) .NE. 2) RETURN
      R = INDEX (RANKS, TOK(1:1))
      S = INDEX (SUITS, TOK(2:2))
      IF (R .EQ. 0 .OR. S .EQ. 0) RETURN
      CARDOF = (S - 1)*NCARD + (R - 1)
      RETURN
      END
C*********************************************************************
C*  GETINP -- READ WHAT FOLLOWS THE STATE BLOCK:  AN OPTIONAL INPUT  *
C*            <CARD> LINE, THEN END.  MOVE GETS THE TEXT,            *
C*            LEFT-JUSTIFIED (BLANK WHEN THERE IS NONE);  HASINP     *
C*            SAYS WHETHER THE LINE WAS THERE.  WOPRLIB'S RDINP DOES *
C*            THE SAME, BUT AN INPUT LINE WITH NOTHING ON IT IS A    *
C*            BAD CARD HERE, AS IT ALWAYS WAS.                       *
C*********************************************************************
      SUBROUTINE GETINP (MOVE, HASINP)
      INCLUDE 'HRTCOM.INC'
      CHARACTER*(*) MOVE
      LOGICAL HASINP
      CHARACTER*1024 LINE
      INTEGER I, LENTRM
C
      MOVE   = ' '
      HASINP = .FALSE.
      CALL RDLINE (LINE)
      IF (LINE(1:6) .EQ. 'INPUT ') THEN
         IF (LENTRM(LINE) .LT. 7) CALL DIE (BADCRD)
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
C*  CHKSTA -- A STATE BLOCK MUST AGREE WITH ITSELF.  HAND 1 TO 999;  *
C*            NO SEAT, AND NOT ALL FOUR TOGETHER, TAKING MORE THAN   *
C*            26.  A GAME THAT IS OVER HAS NO CARDS OUT.  OTHERWISE  *
C*            IT IS SOUTH TO PLAY:  SOUTH HOLDS 1 TO 13 CARDS, THE   *
C*            TRICK HOLDS ONE CARD FROM EACH SEAT AHEAD OF SOUTH,    *
C*            THOSE SEATS HOLD ONE CARD FEWER THAN SOUTH AND THE     *
C*            SEATS AFTER SOUTH AS MANY;  NO CARD IS OUT TWICE;  AND *
C*            ON TRICK ONE SOUTH LEADS WITH THE TWO OF CLUBS IN      *
C*            HAND, OR IT WAS LED.                                   *
C*********************************************************************
      SUBROUTINE CHKSTA
      INCLUDE 'HRTCOM.INC'
      INTEGER SEEN(0:NDECK-1), S, K, M, SEATAT, CURTRK, FINDCD
      LOGICAL TERMNL
C
      IF (HANDNO .LT. 1 .OR. HANDNO .GT. MAXNUM)
     *   CALL DIE ('BAD STATE BLOCK')
      DO 100 S = 1, 4
         IF (TAKEN(S) .GT. ALLPTS) CALL DIE ('BAD STATE BLOCK')
  100 CONTINUE
      IF (TAKEN(1) + TAKEN(2) + TAKEN(3) + TAKEN(4) .GT. ALLPTS)
     *   CALL DIE ('BAD STATE BLOCK')
      IF (TERMNL()) THEN
         IF (NTR .NE. 0) CALL DIE ('BAD STATE BLOCK')
         DO 200 S = 1, 4
            IF (NH(S) .NE. 0) CALL DIE ('BAD STATE BLOCK')
  200    CONTINUE
         RETURN
      END IF
C
C  NOT OVER, SO SOUTH TO PLAY
C
      M = NH(1)
      IF (M .LT. 1 .OR. M .GT. NCARD) CALL DIE ('BAD STATE BLOCK')
      IF (NTR .NE. MOD (5 - LEAD, 4)) CALL DIE ('BAD STATE BLOCK')
      DO 300 K = 0, 3
         S = SEATAT (K)
         IF (S .NE. 1) THEN
            IF (K .LT. NTR) THEN
               IF (NH(S) .NE. M - 1) CALL DIE ('BAD STATE BLOCK')
            ELSE
               IF (NH(S) .NE. M) CALL DIE ('BAD STATE BLOCK')
            END IF
         END IF
  300 CONTINUE
C
C  ONE DECK:  NO CARD IN TWO PLACES
C
      DO 400 K = 0, NDECK - 1
         SEEN(K) = 0
  400 CONTINUE
      DO 600 S = 1, 4
         DO 500 K = 1, NH(S)
            SEEN(HANDS(K,S)) = SEEN(HANDS(K,S)) + 1
  500    CONTINUE
  600 CONTINUE
      DO 700 K = 1, NTR
         SEEN(TRICK(K)) = SEEN(TRICK(K)) + 1
  700 CONTINUE
      DO 800 K = 0, NDECK - 1
         IF (SEEN(K) .GT. 1) CALL DIE ('BAD STATE BLOCK')
  800 CONTINUE
C
C  TRICK ONE OPENS WITH THE TWO OF CLUBS
C
      IF (CURTRK() .EQ. 1) THEN
         IF (NTR .EQ. 0) THEN
            IF (LEAD .NE. 1 .OR. FINDCD(1,CARD2C) .EQ. 0)
     *         CALL DIE ('BAD STATE BLOCK')
         ELSE
            IF (TRICK(1) .NE. CARD2C) CALL DIE ('BAD STATE BLOCK')
         END IF
      END IF
      RETURN
      END
C*********************************************************************
C*  WRSTAT -- WRITE THE STATE BLOCK.                                 *
C*********************************************************************
      SUBROUTINE WRSTAT
      INCLUDE 'HRTCOM.INC'
      CHARACTER*12 NUM
      CHARACTER*40 TXT
      INTEGER K, L, LN, LT, LENTRM
C
      CALL PUT ('STATE 10')
      CALL ITOA (HANDNO, NUM, LN)
      CALL PUT ('HAND '//NUM(1:LN))
      CALL FOURNM (SCORES, TXT, LT)
      CALL PUT ('SCORES '//TXT(1:LT))
      CALL FOURNM (TAKEN, TXT, LT)
      CALL PUT ('TAKEN '//TXT(1:LT))
      L = LENTRM (SEATNM(LEAD))
      CALL PUT ('LEAD '//SEATNM(LEAD)(1:L))
      CALL CRDFLD (TRICK, NTR, TXT, LT)
      CALL PUT ('TRICK '//TXT(1:LT))
      IF (BROKEN) THEN
         CALL PUT ('BROKEN Y')
      ELSE
         CALL PUT ('BROKEN N')
      END IF
      DO 100 K = 1, 4
         L = LENTRM (SEATNM(K))
         CALL CRDFLD (HANDS(1,K), NH(K), TXT, LT)
         CALL PUT (SEATNM(K)(1:L)//' '//TXT(1:LT))
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  WRDISP -- WRITE THE DISPLAY BLOCK BUILT IN DISP.  A BLANK LINE   *
C*            GOES OUT EMPTY.                                        *
C*********************************************************************
      SUBROUTINE WRDISP
      INCLUDE 'HRTCOM.INC'
      CHARACTER*12 NUM
      INTEGER I, L, LN, LENTRM
C
      CALL ITOA (NDISP, NUM, LN)
      CALL PUT ('DISPLAY '//NUM(1:LN))
      DO 100 I = 1, NDISP
         L = LENTRM (DISP(I))
         IF (L .EQ. 0) THEN
            WRITE (6,9000)
         ELSE
            CALL PUT (DISP(I)(1:L))
         END IF
  100 CONTINUE
      RETURN
 9000 FORMAT (A)
      END
C*********************************************************************
C*  DEALHD -- DEAL THE HAND:  A FISHER-YATES SHUFFLE DRIVEN BY       *
C*            LCGNXT, SEEDED FROM THE HAND NUMBER AND ALL FOUR       *
C*            SCORES, THIRTEEN CARDS TO EACH SEAT, SORTED.  THE      *
C*            HOLDER OF THE TWO OF CLUBS LEADS.                      *
C*********************************************************************
      SUBROUTINE DEALHD
      INCLUDE 'HRTCOM.INC'
      INTEGER DECK(NDECK), S, I, J, T, SEAT, HOLDER
C
      S = MOD (HANDNO*7919 + SCORES(1)*271 + SCORES(2)*277 +
     *         SCORES(3)*281 + SCORES(4)*283, 2147483646) + 1
      DO 100 I = 1, NDECK
         DECK(I) = I - 1
  100 CONTINUE
      DO 200 I = NDECK, 2, -1
         CALL LCGNXT (S)
         J = 1 + MOD (S, I)
         T = DECK(I)
         DECK(I) = DECK(J)
         DECK(J) = T
  200 CONTINUE
      DO 400 SEAT = 1, 4
         DO 300 I = 1, NCARD
            HANDS(I,SEAT) = DECK((SEAT - 1)*NCARD + I)
  300    CONTINUE
         NH(SEAT) = NCARD
         CALL SRTCDS (HANDS(1,SEAT), NH(SEAT))
         TAKEN(SEAT) = 0
  400 CONTINUE
      NTR    = 0
      BROKEN = .FALSE.
      LEAD   = HOLDER (CARD2C)
      RETURN
      END
C*********************************************************************
C*  VALSTH -- REFUSE SOUTH'S CARD C IF THE RULES DO NOT ALLOW IT.    *
C*********************************************************************
      SUBROUTINE VALSTH (C)
      INCLUDE 'HRTCOM.INC'
      INTEGER C, LED, L, SUITOF, CURTRK, FINDCD, LENTRM
      LOGICAL HOLDS, ISPNT
      CHARACTER*2 CARDST
C
      IF (FINDCD(1,C) .EQ. 0) CALL DIE ('YOU DO NOT HOLD '//CARDST(C))
      IF (NTR .EQ. 0) THEN
         IF (CURTRK() .EQ. 1 .AND. C .NE. CARD2C)
     *      CALL DIE ('THE TWO OF CLUBS MUST LEAD')
         IF (SUITOF(C) .EQ. HSUIT .AND. .NOT. BROKEN .AND.
     *       HOLDS(1,KOTHER,HSUIT))
     *      CALL DIE ('HEARTS NOT BROKEN - LEAD ANOTHER SUIT')
      ELSE
         LED = SUITOF (TRICK(1))
         IF (SUITOF(C) .NE. LED) THEN
            L = LENTRM (SUITNM(LED))
            IF (HOLDS(1,KSUIT,LED))
     *         CALL DIE ('MUST FOLLOW SUIT - '//SUITNM(LED)(1:L)//
     *                   ' LED')
            IF (CURTRK() .EQ. 1 .AND. ISPNT(C) .AND. HOLDS(1,KNOPT,0))
     *         CALL DIE ('NO POINTS ON THE FIRST TRICK')
         END IF
      END IF
      RETURN
      END
C*********************************************************************
C*  PLAYCD -- SEAT PLAYS CARD C TO THE TRICK.  THE FIRST HEART       *
C*            BREAKS HEARTS, AND THE DISPLAY WILL SAY SO (SAYBRK).   *
C*********************************************************************
      SUBROUTINE PLAYCD (SEAT, C)
      INCLUDE 'HRTCOM.INC'
      INTEGER SEAT, C, SUITOF
C
      CALL RMVCRD (SEAT, C)
      NTR = NTR + 1
      TRICK(NTR) = C
      IF (SUITOF(C) .EQ. HSUIT .AND. .NOT. BROKEN) THEN
         BROKEN = .TRUE.
         PENDBR = .TRUE.
      END IF
      RETURN
      END
C*********************************************************************
C*  RMVCRD -- TAKE CARD C OUT OF SEAT'S HAND, KEEPING THE ORDER OF   *
C*            THE REST.                                              *
C*********************************************************************
      SUBROUTINE RMVCRD (SEAT, C)
      INCLUDE 'HRTCOM.INC'
      INTEGER SEAT, C, I, K, FINDCD
C
      K = FINDCD (SEAT, C)
      IF (K .EQ. 0) CALL DIE ('CARD NOT IN HAND')
      DO 100 I = K, NH(SEAT) - 1
         HANDS(I,SEAT) = HANDS(I+1,SEAT)
  100 CONTINUE
      NH(SEAT) = NH(SEAT) - 1
      RETURN
      END
C*********************************************************************
C*  ADVANC -- PLAY THE W.O.P.R. SEATS AND RESOLVE TRICKS UNTIL SOUTH *
C*            IS TO PLAY AGAIN OR THE GAME IS OVER, SCORING THE HAND *
C*            AND DEALING THE NEXT ONE ALONG THE WAY.                *
C*********************************************************************
      SUBROUTINE ADVANC
      INCLUDE 'HRTCOM.INC'
      INTEGER SEAT, SEATAT, CHOOSE
      LOGICAL TERMNL
C
  100 IF (NTR .EQ. 4) THEN
         CALL RSVTRK
         IF (TERMNL()) RETURN
         GO TO 100
      END IF
      SEAT = SEATAT (NTR)
      IF (SEAT .EQ. 1) RETURN
      CALL PLAYCD (SEAT, CHOOSE(SEAT))
      GO TO 100
      END
C*********************************************************************
C*  RSVTRK -- THE TRICK IS COMPLETE:  THE HIGHEST CARD OF THE SUIT   *
C*            LED TAKES IT AND ITS POINTS, AND LEADS NEXT.  THE      *
C*            DISPLAY SHOWS THE TRICK AND WHO TOOK IT.  THE LAST     *
C*            TRICK OF A HAND SCORES THE HAND.                       *
C*********************************************************************
      SUBROUTINE RSVTRK
      INCLUDE 'HRTCOM.INC'
      CHARACTER*60 TXT
      CHARACTER*11 LBL
      CHARACTER*2 CARDST
      INTEGER K, LED, WPOS, WR, PTS, WINNER, WCARD, LT, LL
      INTEGER SUITOF, RANKOF, PTSOF, SEATAT
C
      LED  = SUITOF (TRICK(1))
      WPOS = 1
      WR   = RANKOF (TRICK(1))
      DO 100 K = 2, 4
         IF (SUITOF(TRICK(K)) .EQ. LED .AND.
     *       RANKOF(TRICK(K)) .GT. WR) THEN
            WPOS = K
            WR   = RANKOF (TRICK(K))
         END IF
  100 CONTINUE
      WINNER = SEATAT (WPOS - 1)
      WCARD  = TRICK(WPOS)
      PTS = 0
      DO 200 K = 1, 4
         PTS = PTS + PTSOF (TRICK(K))
  200 CONTINUE
      TAKEN(WINNER) = TAKEN(WINNER) + PTS
C
C  TRKLIN READS THE TRICK, SO SHOW IT BEFORE THE TRICK IS CLEARED
C
      CALL TRKLIN (TXT, LT)
      CALL ADDDSP (TXT(1:LT))
      CALL SEATDS (WINNER, LBL, LL)
      CALL ADDDSP (LBL(1:LL)//' TAKES THE TRICK WITH '//
     *             CARDST(WCARD)//'.')
      CALL SAYBRK
      LEAD = WINNER
      NTR  = 0
      IF (NH(1) + NH(2) + NH(3) + NH(4) .EQ. 0) CALL SCORHD
      RETURN
      END
C*********************************************************************
C*  SCORHD -- THE HAND IS OVER:  ADD WHAT EACH SEAT TOOK TO ITS      *
C*            SCORE, OR 26 TO EACH OPPONENT OF A SEAT THAT SHOT THE  *
C*            MOON.  THE GAME ENDS, OR THE NEXT HAND IS DEALT.       *
C*********************************************************************
      SUBROUTINE SCORHD
      INCLUDE 'HRTCOM.INC'
      CHARACTER*60 TXT
      CHARACTER*12 NUM
      CHARACTER*11 LBL
      INTEGER S, MOON, LN, LT, LL
      LOGICAL TERMNL
C
      MOON = 0
      DO 100 S = 1, 4
         IF (TAKEN(S) .EQ. ALLPTS) MOON = S
  100 CONTINUE
      CALL ITOA (HANDNO, NUM, LN)
      CALL TALLY (TAKEN, TXT, LT)
      CALL ADDDSP ('HAND '//NUM(1:LN)//' POINTS: '//TXT(1:LT))
      IF (MOON .GT. 0) THEN
         CALL SEATDS (MOON, LBL, LL)
         CALL ADDDSP (LBL(1:LL)//
     *                ' SHOOTS THE MOON. 26 TO EACH OPPONENT.')
         DO 200 S = 1, 4
            IF (S .NE. MOON) SCORES(S) = SCORES(S) + ALLPTS
  200    CONTINUE
      ELSE
         DO 300 S = 1, 4
            SCORES(S) = SCORES(S) + TAKEN(S)
  300    CONTINUE
      END IF
      CALL TALLY (SCORES, TXT, LT)
      IF (TERMNL()) THEN
         CALL ADDDSP ('FINAL: '//TXT(1:LT))
      ELSE
         CALL ADDDSP ('SCORE: '//TXT(1:LT))
         HANDNO = HANDNO + 1
         CALL DEALHD
         CALL ITOA (HANDNO, NUM, LN)
         CALL ADDDSP ('HAND '//NUM(1:LN)//' DEALT.')
      END IF
      RETURN
      END
C*********************************************************************
C*  CHOOSE -- THE CARD A W.O.P.R. SEAT PLAYS:  IT LEADS, FOLLOWS THE *
C*            SUIT LED, OR, VOID IN IT, DISCARDS.  IT READS ONLY ITS *
C*            OWN HAND AND THE CARDS ON THE TABLE.                   *
C*********************************************************************
      INTEGER FUNCTION CHOOSE (SEAT)
      INCLUDE 'HRTCOM.INC'
      INTEGER SEAT, LED, SUITOF, LEADCD, FOLLCD, VOIDCD
      LOGICAL HOLDS
C
      IF (NTR .EQ. 0) THEN
         CHOOSE = LEADCD (SEAT)
      ELSE
         LED = SUITOF (TRICK(1))
         IF (HOLDS(SEAT,KSUIT,LED)) THEN
            CHOOSE = FOLLCD (SEAT, LED)
         ELSE
            CHOOSE = VOIDCD (SEAT)
         END IF
      END IF
      RETURN
      END
C*********************************************************************
C*  LEADCD -- A W.O.P.R. LEAD:  THE TWO OF CLUBS ON TRICK ONE, ELSE  *
C*            THE LOWEST CARD THAT IS NOT A HEART (BY CKEY), ELSE    *
C*            THE FIRST CARD IN THE HAND, WHICH IS ALL HEARTS.       *
C*********************************************************************
      INTEGER FUNCTION LEADCD (SEAT)
      INCLUDE 'HRTCOM.INC'
      INTEGER SEAT, I, C, CD, KEY, BKEY, CURTRK, SUITOF, CKEY
C
      IF (CURTRK() .EQ. 1) THEN
         LEADCD = CARD2C
         RETURN
      END IF
      C = -1
      BKEY = NDECK + 1
      DO 100 I = 1, NH(SEAT)
         CD = HANDS(I,SEAT)
         IF (SUITOF(CD) .NE. HSUIT) THEN
            KEY = CKEY (CD)
            IF (KEY .LT. BKEY) THEN
               BKEY = KEY
               C = CD
            END IF
         END IF
  100 CONTINUE
      IF (C .LT. 0) C = HANDS(1,SEAT)
      LEADCD = C
      RETURN
      END
C*********************************************************************
C*  FOLLCD -- A W.O.P.R. SEAT HOLDING THE SUIT LED PLAYS THE LAST    *
C*            CARD OF IT, IN HAND ORDER, THAT STILL LOSES THE TRICK  *
C*            (THE HIGHEST, IN A SORTED HAND).  IF EVERY ONE WINS,   *
C*            THE FIRST (THE LOWEST).                                *
C*********************************************************************
      INTEGER FUNCTION FOLLCD (SEAT, LED)
      INCLUDE 'HRTCOM.INC'
      INTEGER SEAT, LED, I, K, C, CD, W, SUITOF, RANKOF
C
      W = 0
      DO 100 K = 1, NTR
         IF (SUITOF(TRICK(K)) .EQ. LED .AND. RANKOF(TRICK(K)) .GT. W)
     *      W = RANKOF (TRICK(K))
  100 CONTINUE
      C = -1
      DO 200 I = 1, NH(SEAT)
         CD = HANDS(I,SEAT)
         IF (SUITOF(CD) .EQ. LED .AND. RANKOF(CD) .LT. W) C = CD
  200 CONTINUE
      IF (C .LT. 0) THEN
         DO 300 I = 1, NH(SEAT)
            CD = HANDS(I,SEAT)
            IF (SUITOF(CD) .EQ. LED) THEN
               C = CD
               GO TO 400
            END IF
  300    CONTINUE
      END IF
  400 FOLLCD = C
      RETURN
      END
C*********************************************************************
C*  VOIDCD -- A W.O.P.R. SEAT VOID IN THE SUIT LED.  ON TRICK ONE    *
C*            THE HIGHEST CARD WORTH NO POINTS (BY CKEY), ELSE THE   *
C*            QUEEN OF SPADES, ELSE THE LAST CARD IN THE HAND.       *
C*            LATER, THE QUEEN OF SPADES IF HELD, ELSE THE LAST CARD *
C*            IF IT IS A HEART (THE HIGHEST HEART, IN A SORTED       *
C*            HAND), ELSE THE HIGHEST CARD BY CKEY.                  *
C*********************************************************************
      INTEGER FUNCTION VOIDCD (SEAT)
      INCLUDE 'HRTCOM.INC'
      INTEGER SEAT, I, C, CD, KEY, BKEY, LAST
      INTEGER CURTRK, FINDCD, SUITOF, CKEY
      LOGICAL ISPNT, TRICK1
C
      TRICK1 = CURTRK() .EQ. 1
      LAST = HANDS(NH(SEAT),SEAT)
      C = -1
      BKEY = -1
      DO 100 I = 1, NH(SEAT)
         CD = HANDS(I,SEAT)
         IF (.NOT. (TRICK1 .AND. ISPNT(CD))) THEN
            KEY = CKEY (CD)
            IF (KEY .GT. BKEY) THEN
               BKEY = KEY
               C = CD
            END IF
         END IF
  100 CONTINUE
      IF (TRICK1) THEN
         IF (C .GE. 0) THEN
            VOIDCD = C
         ELSE IF (FINDCD(SEAT,CARDQS) .GT. 0) THEN
            VOIDCD = CARDQS
         ELSE
            VOIDCD = LAST
         END IF
      ELSE IF (FINDCD(SEAT,CARDQS) .GT. 0) THEN
         VOIDCD = CARDQS
      ELSE IF (SUITOF(LAST) .EQ. HSUIT) THEN
         VOIDCD = LAST
      ELSE
         VOIDCD = C
      END IF
      RETURN
      END
C*********************************************************************
C*  TERMNL -- .TRUE. WHEN THE GAME IS OVER:  A SCORE AT THE LIMIT.   *
C*********************************************************************
      LOGICAL FUNCTION TERMNL ()
      INCLUDE 'HRTCOM.INC'
      INTEGER S
C
      TERMNL = .FALSE.
      DO 100 S = 1, 4
         IF (SCORES(S) .GE. LIMIT) TERMNL = .TRUE.
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  SOUWIN -- .TRUE. WHEN SOUTH'S TOTAL IS STRICTLY THE LOWEST.      *
C*********************************************************************
      LOGICAL FUNCTION SOUWIN ()
      INCLUDE 'HRTCOM.INC'
C
      SOUWIN = SCORES(1) .LT. SCORES(2) .AND.
     *         SCORES(1) .LT. SCORES(3) .AND. SCORES(1) .LT. SCORES(4)
      RETURN
      END
C*********************************************************************
C*  WINSET -- THE WINNING SEAT:  SOUTH ON A STRICT LOW, ELSE THE     *
C*            FIRST OF WEST, NORTH, EAST AT THE LOWEST TOTAL (TIES   *
C*            GO TO THE MACHINE).                                    *
C*********************************************************************
      INTEGER FUNCTION WINSET ()
      INCLUDE 'HRTCOM.INC'
      INTEGER S
      LOGICAL SOUWIN
C
      IF (SOUWIN()) THEN
         WINSET = 1
         RETURN
      END IF
      WINSET = 2
      DO 100 S = 3, 4
         IF (SCORES(S) .LT. SCORES(WINSET)) WINSET = S
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  QRYDSP -- THE DISPLAY FOR QUERY:  THE FINAL SCORE OF A GAME THAT *
C*            IS OVER, ELSE THE SCORE AND THE POSITION FACING SOUTH. *
C*********************************************************************
      SUBROUTINE QRYDSP
      INCLUDE 'HRTCOM.INC'
      CHARACTER*60 TXT
      CHARACTER*12 NUM, NT
      INTEGER LN, LNT, LT, CURTRK
      LOGICAL TERMNL
C
      CALL ITOA (HANDNO, NUM, LN)
      CALL TALLY (SCORES, TXT, LT)
      IF (TERMNL()) THEN
         CALL ADDDSP ('HEARTS <3 <3 <3 HAND '//NUM(1:LN))
         CALL ADDDSP ('FINAL: '//TXT(1:LT))
      ELSE
         CALL ITOA (CURTRK(), NT, LNT)
         CALL ADDDSP ('HEARTS <3 <3 <3 HAND '//NUM(1:LN)//'  TRICK '//
     *                NT(1:LNT))
         CALL ADDDSP ('SCORE: '//TXT(1:LT))
         CALL SHOWPS
      END IF
      RETURN
      END
C*********************************************************************
C*  SHOWPS -- THE POSITION NOW FACING SOUTH:  A BLANK LINE, WHO      *
C*            LEADS, THE CARDS PLAYED TO THE TRICK SO FAR, THEN      *
C*            SOUTH'S HAND AND THE PROMPT.  THE BLANK LINE BEFORE    *
C*            EVERY  [<SEAT> LEADS]  MAKES THE TRICKS READ AS        *
C*            BLOCKS.  A HEART THAT A W.O.P.R. SEAT JUST BROKE       *
C*            HEARTS WITH IS IN THIS TRICK, AND THIS IS THE LAST     *
C*            CHANCE TO SAY SO.                                      *
C*********************************************************************
      SUBROUTINE SHOWPS
      INCLUDE 'HRTCOM.INC'
      CHARACTER*60 TXT
      CHARACTER*40 CARDS
      CHARACTER*11 LBL
      INTEGER LT, LC, LL
C
      CALL ADDDSP (' ')
      CALL SEATDS (LEAD, LBL, LL)
      CALL ADDDSP ('['//LBL(1:LL)//' LEADS]')
      IF (NTR .GT. 0) THEN
         CALL TRKLIN (TXT, LT)
         CALL ADDDSP (TXT(1:LT))
      END IF
      CALL SAYBRK
      CALL CRDFLD (HANDS(1,1), NH(1), CARDS, LC)
      CALL ADDDSP ('HAND: '//CARDS(1:LC))
      IF (NTR .EQ. 0) THEN
         CALL ADDDSP ('YOUR LEAD?')
      ELSE
         CALL ADDDSP ('YOUR PLAY?')
      END IF
      RETURN
      END
C*********************************************************************
C*  SAYBRK -- IF A HEART HAS BROKEN HEARTS SINCE THE DISPLAY LAST    *
C*            SAID SO, SAY SO NOW.                                   *
C*********************************************************************
      SUBROUTINE SAYBRK
      INCLUDE 'HRTCOM.INC'
C
      IF (PENDBR) THEN
         CALL ADDDSP ('HEARTS ARE BROKEN.')
         PENDBR = .FALSE.
      END IF
      RETURN
      END
C*********************************************************************
C*  ADDDSP -- ADD ONE LINE TO THE DISPLAY BLOCK.  PAST MAXD LINES IT *
C*            IS DROPPED.                                            *
C*********************************************************************
      SUBROUTINE ADDDSP (TEXT)
      INCLUDE 'HRTCOM.INC'
      CHARACTER*(*) TEXT
C
      IF (NDISP .GE. MAXD) RETURN
      NDISP = NDISP + 1
      DISP(NDISP) = TEXT
      RETURN
      END
C*********************************************************************
C*  TRKLIN -- THE CARDS PLAYED TO THE TRICK SO FAR, LEADER FIRST, AS *
C*            WEST: 2C, NORTH: 3C, EAST: 7C  IN S.  L IS THE LENGTH  *
C*            USED.                                                  *
C*********************************************************************
      SUBROUTINE TRKLIN (S, L)
      INCLUDE 'HRTCOM.INC'
      CHARACTER*(*) S
      INTEGER L, K, LL, SEATAT
      CHARACTER*11 LBL
      CHARACTER*2 CARDST
C
      S = ' '
      L = 0
      DO 100 K = 1, NTR
         IF (K .GT. 1) CALL CATTXT (S, L, ', ')
         CALL SEATDS (SEATAT(K-1), LBL, LL)
         CALL CATTXT (S, L, LBL(1:LL))
         CALL CATTXT (S, L, ': ')
         CALL CATTXT (S, L, CARDST(TRICK(K)))
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  TALLY -- FOUR TOTALS AS THE DISPLAY SHOWS THEM, IN S:  SOUTH     *
C*           (YOU) 3  WEST 0  NORTH 13  EAST 10.  L IS THE LENGTH    *
C*           USED.                                                   *
C*********************************************************************
      SUBROUTINE TALLY (V, S, L)
      INTEGER V(4), L, LN
      CHARACTER*(*) S
      CHARACTER*12 NUM
      CHARACTER*11 LBL
C
      S = ' '
      L = 0
      CALL SEATDS (1, LBL, LN)
      CALL CATTXT (S, L, LBL(1:LN))
      CALL ITOA (V(1), NUM, LN)
      CALL CATTXT (S, L, ' '//NUM(1:LN))
      CALL ITOA (V(2), NUM, LN)
      CALL CATTXT (S, L, '  WEST '//NUM(1:LN))
      CALL ITOA (V(3), NUM, LN)
      CALL CATTXT (S, L, '  NORTH '//NUM(1:LN))
      CALL ITOA (V(4), NUM, LN)
      CALL CATTXT (S, L, '  EAST '//NUM(1:LN))
      RETURN
      END
C*********************************************************************
C*  FOURNM -- FOUR NUMBERS WITH A BLANK BETWEEN, AS THE STATE BLOCK  *
C*            CARRIES THEM, IN S.  L IS THE LENGTH USED.             *
C*********************************************************************
      SUBROUTINE FOURNM (V, S, L)
      INTEGER V(4), L, J, LN
      CHARACTER*(*) S
      CHARACTER*12 NUM
C
      S = ' '
      L = 0
      DO 100 J = 1, 4
         IF (J .GT. 1) CALL CATTXT (S, L, ' ')
         CALL ITOA (V(J), NUM, LN)
         CALL CATTXT (S, L, NUM(1:LN))
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  CRDFLD -- THE N CARDS OF ARR AS TEXT IN S, A BLANK BETWEEN, OR - *
C*            WHEN THERE ARE NONE.  L IS THE LENGTH USED.            *
C*********************************************************************
      SUBROUTINE CRDFLD (ARR, N, S, L)
      INTEGER ARR(*), N, L, I
      CHARACTER*(*) S
      CHARACTER*2 CARDST
C
      IF (N .EQ. 0) THEN
         S = '-'
         L = 1
         RETURN
      END IF
      S = ' '
      L = 0
      DO 100 I = 1, N
         IF (I .GT. 1) CALL CATTXT (S, L, ' ')
         CALL CATTXT (S, L, CARDST(ARR(I)))
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  SEATDS -- A SEAT'S NAME AS THE DISPLAY SHOWS IT, IN S:  SOUTH IS *
C*            SOUTH (YOU), SO THE PLAYER CAN SPOT THE SEAT.  THE     *
C*            STATE BLOCK KEEPS THE BARE NAME.  L IS THE LENGTH      *
C*            USED.                                                  *
C*********************************************************************
      SUBROUTINE SEATDS (SEAT, S, L)
      INCLUDE 'HRTCOM.INC'
      INTEGER SEAT, L, LENTRM
      CHARACTER*(*) S
C
      IF (SEAT .EQ. 1) THEN
         S = 'SOUTH (YOU)'
      ELSE
         S = SEATNM(SEAT)
      END IF
      L = LENTRM (S)
      RETURN
      END
C*********************************************************************
C*  CARDST -- ONE CARD AS TEXT, RANK THEN SUIT.                      *
C*********************************************************************
      CHARACTER*2 FUNCTION CARDST (C)
      INCLUDE 'HRTCOM.INC'
      INTEGER C, R, S, RANKOF, SUITOF
C
      R = RANKOF (C)
      S = SUITOF (C)
      CARDST = RANKS(R:R)//SUITS(S:S)
      RETURN
      END
C*********************************************************************
C*  RANKOF -- THE RANK OF CARD C, 1 (TWO) TO 13 (ACE).               *
C*********************************************************************
      INTEGER FUNCTION RANKOF (C)
      INCLUDE 'HRTCOM.INC'
      INTEGER C
C
      RANKOF = MOD (C, NCARD) + 1
      RETURN
      END
C*********************************************************************
C*  SUITOF -- THE SUIT OF CARD C, 1 TO 4:  C, D, S, H.               *
C*********************************************************************
      INTEGER FUNCTION SUITOF (C)
      INCLUDE 'HRTCOM.INC'
      INTEGER C
C
      SUITOF = C/NCARD + 1
      RETURN
      END
C*********************************************************************
C*  ISPNT -- .TRUE. WHEN CARD C SCORES:  A HEART OR THE QUEEN OF     *
C*           SPADES.                                                 *
C*********************************************************************
      LOGICAL FUNCTION ISPNT (C)
      INCLUDE 'HRTCOM.INC'
      INTEGER C, SUITOF
C
      ISPNT = SUITOF(C) .EQ. HSUIT .OR. C .EQ. CARDQS
      RETURN
      END
C*********************************************************************
C*  PTSOF -- WHAT CARD C SCORES:  1 FOR A HEART, 13 FOR THE QUEEN OF *
C*           SPADES, ELSE 0.                                         *
C*********************************************************************
      INTEGER FUNCTION PTSOF (C)
      INCLUDE 'HRTCOM.INC'
      INTEGER C, SUITOF
C
      PTSOF = 0
      IF (SUITOF(C) .EQ. HSUIT) PTSOF = 1
      IF (C .EQ. CARDQS) PTSOF = 13
      RETURN
      END
C*********************************************************************
C*  CKEY -- THE ORDER IN WHICH A W.O.P.R. SEAT RANKS ITS CARDS:      *
C*          RANK FIRST, THEN C, D, S, H.  1 TO 52, NO TWO CARDS      *
C*          ALIKE.                                                   *
C*********************************************************************
      INTEGER FUNCTION CKEY (C)
      INTEGER C, RANKOF, SUITOF
C
      CKEY = (RANKOF(C) - 1)*4 + SUITOF(C)
      RETURN
      END
C*********************************************************************
C*  SEATAT -- THE SEAT PLAYING AT POSITION K (0 TO 3) OF THE TRICK.  *
C*********************************************************************
      INTEGER FUNCTION SEATAT (K)
      INCLUDE 'HRTCOM.INC'
      INTEGER K
C
      SEATAT = MOD (LEAD - 1 + K, 4) + 1
      RETURN
      END
C*********************************************************************
C*  CURTRK -- THE TRICK BEING PLAYED, 1 TO 13, FROM THE CARDS NOT    *
C*            YET PLAYED.                                            *
C*********************************************************************
      INTEGER FUNCTION CURTRK ()
      INCLUDE 'HRTCOM.INC'
C
      CURTRK = (NDECK - (NH(1) + NH(2) + NH(3) + NH(4)) - NTR)/4 + 1
      RETURN
      END
C*********************************************************************
C*  FINDCD -- WHERE SEAT HOLDS CARD C:  ITS PLACE IN THE HAND, OR 0. *
C*********************************************************************
      INTEGER FUNCTION FINDCD (SEAT, C)
      INCLUDE 'HRTCOM.INC'
      INTEGER SEAT, C, I
C
      FINDCD = 0
      DO 100 I = 1, NH(SEAT)
         IF (HANDS(I,SEAT) .EQ. C) FINDCD = I
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  HOLDS -- .TRUE. WHEN SEAT HOLDS A CARD OF THE KIND ASKED FOR:    *
C*           KSUIT, ONE OF SUIT S;  KOTHER, ONE OF ANY SUIT BUT S;   *
C*           KNOPT, ONE WORTH NO POINTS (S IS NOT USED).             *
C*********************************************************************
      LOGICAL FUNCTION HOLDS (SEAT, KIND, S)
      INCLUDE 'HRTCOM.INC'
      INTEGER SEAT, KIND, S, I, CD, SUITOF
      LOGICAL ISPNT
C
      HOLDS = .FALSE.
      DO 100 I = 1, NH(SEAT)
         CD = HANDS(I,SEAT)
         IF (KIND .EQ. KSUIT) THEN
            IF (SUITOF(CD) .EQ. S) HOLDS = .TRUE.
         ELSE IF (KIND .EQ. KOTHER) THEN
            IF (SUITOF(CD) .NE. S) HOLDS = .TRUE.
         ELSE
            IF (.NOT. ISPNT(CD)) HOLDS = .TRUE.
         END IF
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  HOLDER -- THE SEAT HOLDING CARD C (SOUTH IF NONE DOES).          *
C*********************************************************************
      INTEGER FUNCTION HOLDER (C)
      INCLUDE 'HRTCOM.INC'
      INTEGER C, S, FINDCD
C
      HOLDER = 1
      DO 100 S = 1, 4
         IF (FINDCD(S,C) .GT. 0) HOLDER = S
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  SRTCDS -- SORT THE N CARDS OF ARR INTO ASCENDING ORDER (STRAIGHT *
C*            INSERTION).                                            *
C*********************************************************************
      SUBROUTINE SRTCDS (ARR, N)
      INTEGER ARR(*), N, I, J, V
C
      DO 200 I = 2, N
         V = ARR(I)
         J = I - 1
  100    IF (J .GE. 1) THEN
            IF (ARR(J) .GT. V) THEN
               ARR(J+1) = ARR(J)
               J = J - 1
               GO TO 100
            END IF
         END IF
         ARR(J+1) = V
  200 CONTINUE
      RETURN
      END
C*********************************************************************
C*  CATTXT -- PUT T AT THE END OF THE FIRST L CHARACTERS OF S, AND   *
C*            ADD ITS LENGTH TO L.                                   *
C*********************************************************************
      SUBROUTINE CATTXT (S, L, T)
      CHARACTER*(*) S, T
      INTEGER L
C
      S(L+1:L+LEN(T)) = T
      L = L + LEN (T)
      RETURN
      END
