C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = BLKJCK                                        *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. GAME LIBRARY -- BLACK JACK           *
C*                                                                   *
C*  FUNCTION         = PLAYS ONE TURN OF BLACK JACK AGAINST THE      *
C*                     HOUSE.  READS ONE WOPR/1 REQUEST FRAME,       *
C*                     WRITES ONE RESPONSE FRAME, AND STOPS.  NO     *
C*                     NETWORK, NO FILES, NOTHING KEPT BETWEEN       *
C*                     CALLS:  THE GAME TRAVELS IN THE STATE BLOCK.  *
C*                     THE SAME STATE AND INPUT ALWAYS GIVE THE SAME *
C*                     RESPONSE, BYTE FOR BYTE.                      *
C*                                                                   *
C*  INPUT            = UNIT 5.  WOPR/1 BLACKJACK NEW|MOVE|QUERY      *
C*                              STATE <N>, THEN N STATE LINES        *
C*                              INPUT DEAL|HIT|STAND     (OPTIONAL)  *
C*                              END                                  *
C*                     NEW    STAKE 100, NO HAND DEALT.  STATE 0.    *
C*                     MOVE   DEAL THE NEXT HAND (BETWEEN HANDS      *
C*                            ONLY), HIT, OR STAND (THE DEALER PLAYS *
C*                            OUT AND THE HAND SETTLES).  WITHOUT AN *
C*                            INPUT LINE THE ENGINE PLAYS FOR THE    *
C*                            PLAYER:  DEAL BETWEEN HANDS, HIT BELOW *
C*                            17, STAND AT 17 OR MORE.               *
C*                     QUERY  WRITES STATE AND DISPLAY;  CHANGES     *
C*                            NOTHING.                               *
C*                                                                   *
C*  OUTPUT           = UNIT 6.  HEADER, STATE, DISPLAY, STATUS,      *
C*                              RESULT WHEN THE GAME IS OVER, END.   *
C*                     STATUS IS THE PLAYER'S:  UNDER 10 CHIPS (THE  *
C*                     BET CANNOT BE COVERED) IS LOSS, 200 OR MORE   *
C*                     (THE HOUSE LIMIT) IS WIN.  HOW EACH HAND CAME *
C*                     OUT IS TOLD IN THE DISPLAY BLOCK ONLY.        *
C*                                                                   *
C*  STATE BLOCK      = FIVE LINES, OPAQUE OUTSIDE THIS GAME:         *
C*                     CHIPS <N>                                     *
C*                     HAND <N>           HANDS DEALT SO FAR         *
C*                     PHASE BETWEEN|PLAYER                          *
C*                     PLAYER <CARDS>     - WHEN NO HAND IS OUT      *
C*                     DEALER <CARDS>     - WHEN NO HAND IS OUT      *
C*                     A CARD IS RANK THEN SUIT:  RANKS A 2-9 T J Q  *
C*                     K, SUITS S H D C (T = TEN), AS IN  PLAYER AH  *
C*                     9C.  WHILE THE PLAYER IS TO ACT THE DEALER    *
C*                     HOLDS EXACTLY TWO.  ONE DECK:  NO CARD MAY BE *
C*                     ON THE TABLE TWICE, AND A HAND HOLDS AT MOST  *
C*                     16.                                           *
C*                                                                   *
C*  HOUSE RULES      = ONE DECK, SHUFFLED FOR EVERY HAND.  BET 10,   *
C*                     STAKE 100.  DEALER STANDS ON ALL 17S, SOFT    *
C*                     ONES INCLUDED.  A NATURAL PAYS 3 TO 2 (15);   *
C*                     BOTH NATURAL IS A PUSH.  NO SPLIT, NO DOUBLE, *
C*                     NO INSURANCE.                                 *
C*                                                                   *
C*  THE SHUFFLE      = FISHER-YATES, DRIVEN BY LEHMER'S GENERATOR    *
C*                     (LCGNXT IN WOPRLIB), SEEDED FROM THE HAND     *
C*                     NUMBER AND THE CHIPS, NEVER FROM A CLOCK.     *
C*                     CHIPS ONLY MOVE WHEN A HAND SETTLES, SO EVERY *
C*                     CALL WITHIN A HAND REBUILDS THE SAME DECK.    *
C*                                                                   *
C*  PERIOD           = FORTRAN 77 AS VS FORTRAN TOOK IT, WITH        *
C*                     INCLUDE.  NO LIBRARY BUT WOPRLIB AND CHRLIB,  *
C*                     NO CLOCK.  THE MEMORY BUDGET IS IN THE        *
C*                     MANIFEST;  PACK.MD HAS THE WIRE FORMAT.       *
C*                                                                   *
C*  EXIT, NORMAL     = STOP                                          *
C*  EXIT, ERROR      = STOP 1, AFTER AN ERROR FRAME (DIE IN WOPRLIB) *
C*                                                                   *
C*  COPY MEMBERS     = BJKCOM                                        *
C*                                                                   *
C*  ROUTINES         = THE FRAME    PRSPHS PRSCDS PRSCRD CHKSTA      *
C*                                  WRSTAT WRDISP                    *
C*                     THE GAME     DEAL HIT STAND RESOLV STATOF     *
C*                                  BLDDCK HNDTOT                    *
C*                     SERVICE      CRDLIN CARDST                    *
C*                     WOPRLIB      SETID RDLINE PRSHDR PRSCNT       *
C*                                  PRSINT RDINP PUTHDR PUT DIE      *
C*                                  LCGNXT                           *
C*                     CHRLIB       ITOA LENTRM NXTTOK               *
C*                                                                   *
C*********************************************************************
      PROGRAM BLKJCK
      INCLUDE 'BJKCOM.INC'
      CHARACTER LINE*1024
      CHARACTER MOVE*64
      CHARACTER CMD*8, STATOF*8
      LOGICAL HASINP
      INTEGER NSTATE, PRSCNT, PRSINT, HNDTOT
C
      CALL SETID ('blackjack')
      CHIPS  = STAKE
      HAND   = 0
      PHASE  = 'BETWEEN'
      NP     = 0
      ND     = 0
      RESLVD = .FALSE.
      MSG    = ' '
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
         CALL RDLINE (LINE)
         CHIPS = PRSINT (LINE, 'CHIPS ')
         CALL RDLINE (LINE)
         HAND = PRSINT (LINE, 'HAND ')
         CALL RDLINE (LINE)
         CALL PRSPHS (LINE)
         CALL RDLINE (LINE)
         CALL PRSCDS (LINE, 'PLAYER ', PL, NP)
         CALL RDLINE (LINE)
         CALL PRSCDS (LINE, 'DEALER ', DL, ND)
         CALL CHKSTA
      END IF
C
C  OPTIONAL INPUT LINE, THEN END
C
      CALL RDINP (MOVE, HASINP, 'INVALID INPUT')
C
C  THE TURN.  NEW AND QUERY CHANGE NOTHING.
C
      IF (CMD .EQ. 'MOVE') THEN
         IF (STATOF(CHIPS) .NE. 'PLAYING')
     *      CALL DIE ('GAME ALREADY OVER')
         IF (.NOT. HASINP) THEN
            IF (PHASE .EQ. 'BETWEEN') THEN
               MOVE = 'DEAL'
            ELSE IF (HNDTOT(PL,NP) .LT. 17) THEN
               MOVE = 'HIT'
            ELSE
               MOVE = 'STAND'
            END IF
         END IF
         IF (MOVE .EQ. 'DEAL') THEN
            IF (PHASE .NE. 'BETWEEN') CALL DIE ('HAND IN PROGRESS')
            CALL DEAL
         ELSE IF (MOVE .EQ. 'HIT') THEN
            IF (PHASE .NE. 'PLAYER') CALL DIE ('NO HAND IN PROGRESS')
            CALL HIT
         ELSE IF (MOVE .EQ. 'STAND') THEN
            IF (PHASE .NE. 'PLAYER') CALL DIE ('NO HAND IN PROGRESS')
            CALL STAND
         ELSE
            CALL DIE ('UNKNOWN INPUT')
         END IF
      END IF
C
C  RESPONSE FRAME
C
      CALL PUTHDR
      CALL WRSTAT
      CALL WRDISP
      IF (STATOF(CHIPS) .EQ. 'WIN') THEN
         CALL PUT ('STATUS WIN')
         CALL PUT ('RESULT HOUSE LIMIT REACHED. YOU BEAT THE HOUSE.')
      ELSE IF (STATOF(CHIPS) .EQ. 'LOSS') THEN
         CALL PUT ('STATUS LOSS')
         CALL PUT ('RESULT OUT OF CHIPS. THE HOUSE WINS.')
      ELSE
         CALL PUT ('STATUS PLAYING')
      END IF
      CALL PUT ('END')
      STOP
      END
C*********************************************************************
C*  PRSPHS -- THE PHASE LINE.                                        *
C*********************************************************************
      SUBROUTINE PRSPHS (LINE)
      INCLUDE 'BJKCOM.INC'
      CHARACTER LINE*(*)
C
      IF (LINE .EQ. 'PHASE BETWEEN') THEN
         PHASE = 'BETWEEN'
      ELSE IF (LINE .EQ. 'PHASE PLAYER') THEN
         PHASE = 'PLAYER'
      ELSE
         CALL DIE ('BAD PHASE LINE')
      END IF
      RETURN
      END
C*********************************************************************
C*  PRSCDS -- A HAND LINE,  <KEY><CARDS>:  TWO-CHARACTER CARDS       *
C*            WITH BLANKS BETWEEN, OR - FOR NO HAND.                 *
C*********************************************************************
      SUBROUTINE PRSCDS (LINE, KEY, ARR, N)
      INCLUDE 'BJKCOM.INC'
      CHARACTER LINE*(*), KEY*(*)
      INTEGER ARR(MAXCRD), N, K, POS, IB, IE, LENTRM, PRSCRD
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
         IF (N .GT. MAXCRD) CALL DIE ('BAD STATE LINE')
         ARR(N) = PRSCRD (LINE(IB:IE))
         CALL NXTTOK (LINE, POS, IB, IE)
         GO TO 100
      END IF
      RETURN
      END
C*********************************************************************
C*  PRSCRD -- ONE CARD, RANK THEN SUIT, AS AN INTEGER 0-51.          *
C*********************************************************************
      INTEGER FUNCTION PRSCRD (TOK)
      INCLUDE 'BJKCOM.INC'
      CHARACTER TOK*(*)
      INTEGER R, S
C
      PRSCRD = -1
      IF (LEN(TOK) .NE. 2) CALL DIE ('BAD CARD')
      R = INDEX (RANKS, TOK(1:1))
      S = INDEX (SUITS, TOK(2:2))
      IF (R .EQ. 0 .OR. S .EQ. 0) CALL DIE ('BAD CARD')
      PRSCRD = (S - 1)*13 + (R - 1)
      RETURN
      END
C*********************************************************************
C*  CHKSTA -- A STATE BLOCK MUST AGREE WITH ITSELF:  NO CARDS OUT    *
C*            BETWEEN HANDS;  IN A HAND, THE DEALER SHOWS TWO;  AND, *
C*            ONE DECK, NO CARD ON THE TABLE TWICE.                  *
C*********************************************************************
      SUBROUTINE CHKSTA
      INCLUDE 'BJKCOM.INC'
      INTEGER SEEN(2*MAXCRD), N, I, J
C
      IF (PHASE .EQ. 'BETWEEN') THEN
         IF (NP .NE. 0 .OR. ND .NE. 0) CALL DIE ('BAD STATE BLOCK')
      ELSE
         IF (NP .LT. 2 .OR. ND .NE. 2) CALL DIE ('BAD STATE BLOCK')
      END IF
      N = 0
      DO 100 I = 1, NP
         N = N + 1
         SEEN(N) = PL(I)
  100 CONTINUE
      DO 200 I = 1, ND
         N = N + 1
         SEEN(N) = DL(I)
  200 CONTINUE
      DO 400 I = 1, N - 1
         DO 300 J = I + 1, N
            IF (SEEN(I) .EQ. SEEN(J)) CALL DIE ('BAD STATE BLOCK')
  300    CONTINUE
  400 CONTINUE
      RETURN
      END
C*********************************************************************
C*  WRSTAT -- WRITE THE STATE BLOCK.  THE HANDS GO OUT ONLY WHILE    *
C*            THE PLAYER IS TO ACT;  A SETTLED HAND IS NOT KEPT.     *
C*********************************************************************
      SUBROUTINE WRSTAT
      INCLUDE 'BJKCOM.INC'
      CHARACTER NUM*12
      CHARACTER CARDS*48
      INTEGER LN, LC
C
      CALL PUT ('STATE 5')
      CALL ITOA (CHIPS, NUM, LN)
      CALL PUT ('CHIPS '//NUM(1:LN))
      CALL ITOA (HAND, NUM, LN)
      CALL PUT ('HAND '//NUM(1:LN))
      IF (PHASE .EQ. 'PLAYER') THEN
         CALL PUT ('PHASE PLAYER')
         CALL CRDLIN (PL, NP, CARDS, LC)
         CALL PUT ('PLAYER '//CARDS(1:LC))
         CALL CRDLIN (DL, ND, CARDS, LC)
         CALL PUT ('DEALER '//CARDS(1:LC))
      ELSE
         CALL PUT ('PHASE BETWEEN')
         CALL PUT ('PLAYER -')
         CALL PUT ('DEALER -')
      END IF
      RETURN
      END
C*********************************************************************
C*  WRDISP -- WRITE THE DISPLAY BLOCK:  THE HAND JUST SETTLED, THE   *
C*            HAND IN PLAY (DEALER'S HOLE CARD DOWN), OR THE TABLE   *
C*            WAITING FOR A DEAL.                                    *
C*********************************************************************
      SUBROUTINE WRDISP
      INCLUDE 'BJKCOM.INC'
      CHARACTER NC*12, NB*12, NH*12, NT*12
      CHARACTER CARDS*48
      CHARACTER CARDST*2
      INTEGER LC, LB, LH, LT, LCD, LENTRM, HNDTOT
C
      CALL ITOA (CHIPS, NC, LC)
      CALL ITOA (BET, NB, LB)
      CALL ITOA (HAND, NH, LH)
      IF (RESLVD .OR. PHASE .EQ. 'PLAYER') THEN
         CALL PUT ('DISPLAY 4')
         CALL PUT ('HAND '//NH(1:LH)//'  CHIPS '//NC(1:LC)//
     *             '  BET '//NB(1:LB))
         IF (RESLVD) THEN
            CALL CRDLIN (DL, ND, CARDS, LCD)
            CALL ITOA (HNDTOT(DL,ND), NT, LT)
            CALL PUT ('DEALER: '//CARDS(1:LCD)//' ('//NT(1:LT)//')')
         ELSE
            CALL PUT ('DEALER: '//CARDST(DL(1))//' ??')
         END IF
         CALL CRDLIN (PL, NP, CARDS, LCD)
         CALL ITOA (HNDTOT(PL,NP), NT, LT)
         CALL PUT ('PLAYER: '//CARDS(1:LCD)//' ('//NT(1:LT)//')')
         IF (RESLVD) THEN
            CALL PUT (MSG(1:LENTRM(MSG)))
         ELSE
            CALL PUT ('HIT OR STAND?')
         END IF
      ELSE IF (HAND .EQ. 0) THEN
         CALL PUT ('DISPLAY 3')
         CALL PUT ('BLACK JACK')
         CALL PUT ('CHIPS '//NC(1:LC)//'  BET '//NB(1:LB)//
     *             ' PER HAND')
         CALL PUT ('TYPE DEAL TO BEGIN')
      ELSE
         CALL PUT ('DISPLAY 2')
         CALL PUT ('CHIPS '//NC(1:LC)//'  BET '//NB(1:LB)//
     *             ' PER HAND')
         CALL PUT ('TYPE DEAL FOR NEXT HAND')
      END IF
      RETURN
      END
C*********************************************************************
C*  DEAL -- DEAL THE NEXT HAND.  A NATURAL ON EITHER SIDE SETTLES    *
C*          IT AT ONCE.                                              *
C*********************************************************************
      SUBROUTINE DEAL
      INCLUDE 'BJKCOM.INC'
      CHARACTER NUM*12
      INTEGER P, D, LN, HNDTOT
C
      HAND = HAND + 1
      CALL BLDDCK
      NP = 2
      ND = 2
      PL(1) = DECK(1)
      PL(2) = DECK(2)
      DL(1) = DECK(3)
      DL(2) = DECK(4)
      P = HNDTOT (PL, NP)
      D = HNDTOT (DL, ND)
      IF (P .EQ. 21 .AND. D .EQ. 21) THEN
         CALL RESOLV (0, 'PUSH. BOTH BLACKJACK')
      ELSE IF (P .EQ. 21) THEN
         CALL ITOA (BET + BET/2, NUM, LN)
         CALL RESOLV (BET + BET/2, 'BLACKJACK. YOU WIN '//NUM(1:LN))
      ELSE IF (D .EQ. 21) THEN
         CALL ITOA (BET, NUM, LN)
         CALL RESOLV (-BET, 'DEALER BLACKJACK. YOU LOSE '//NUM(1:LN))
      ELSE
         PHASE = 'PLAYER'
      END IF
      RETURN
      END
C*********************************************************************
C*  HIT -- THE PLAYER DRAWS ONE CARD.  OVER 21 LOSES THE BET.  A     *
C*         HAND THAT WOULD PASS 16 CARDS IS REFUSED.                 *
C*********************************************************************
      SUBROUTINE HIT
      INCLUDE 'BJKCOM.INC'
      CHARACTER NUM*12
      INTEGER POS, LN, HNDTOT
C
      CALL BLDDCK
      POS = NP + ND + 1
      IF (POS .GT. 52 .OR. NP .GE. MAXCRD) CALL DIE ('DECK EXHAUSTED')
      NP = NP + 1
      PL(NP) = DECK(POS)
      IF (HNDTOT(PL,NP) .GT. 21) THEN
         CALL ITOA (BET, NUM, LN)
         CALL RESOLV (-BET, 'BUST. YOU LOSE '//NUM(1:LN))
      END IF
      RETURN
      END
C*********************************************************************
C*  STAND -- THE DEALER DRAWS TO 17 (STANDS ON ALL 17S, SOFT ONES    *
C*           INCLUDED) AND THE HAND IS SETTLED.                      *
C*********************************************************************
      SUBROUTINE STAND
      INCLUDE 'BJKCOM.INC'
      CHARACTER NUM*12
      INTEGER POS, P, D, LN, HNDTOT
C
      CALL BLDDCK
      POS = NP + ND
  100 D = HNDTOT (DL, ND)
      IF (D .LT. 17) THEN
         POS = POS + 1
         IF (POS .GT. 52 .OR. ND .GE. MAXCRD)
     *      CALL DIE ('DECK EXHAUSTED')
         ND = ND + 1
         DL(ND) = DECK(POS)
         GO TO 100
      END IF
      P = HNDTOT (PL, NP)
      CALL ITOA (BET, NUM, LN)
      IF (D .GT. 21) THEN
         CALL RESOLV (BET, 'DEALER BUSTS. YOU WIN '//NUM(1:LN))
      ELSE IF (P .GT. D) THEN
         CALL RESOLV (BET, 'YOU WIN '//NUM(1:LN))
      ELSE IF (P .LT. D) THEN
         CALL RESOLV (-BET, 'YOU LOSE '//NUM(1:LN))
      ELSE
         CALL RESOLV (0, 'PUSH. BET RETURNED')
      END IF
      RETURN
      END
C*********************************************************************
C*  RESOLV -- SETTLE THE HAND:  MOVE THE CHIPS, KEEP THE MESSAGE.    *
C*            THE CARDS STAY IN /TABLE/ FOR THIS CALL'S DISPLAY;     *
C*            THE STATE BLOCK DOES NOT CARRY THEM (WRSTAT).          *
C*********************************************************************
      SUBROUTINE RESOLV (DELTA, TEXT)
      INCLUDE 'BJKCOM.INC'
      INTEGER DELTA
      CHARACTER TEXT*(*)
C
      CHIPS  = CHIPS + DELTA
      MSG    = TEXT
      RESLVD = .TRUE.
      PHASE  = 'BETWEEN'
      RETURN
      END
C*********************************************************************
C*  STATOF -- THE GAME'S STATUS FOR C CHIPS, AS THE PLAYER SEES IT.  *
C*********************************************************************
      FUNCTION STATOF (C)
      INCLUDE 'BJKCOM.INC'
      CHARACTER STATOF*8
      INTEGER C
C
      IF (C .LT. BET) THEN
         STATOF = 'LOSS'
      ELSE IF (C .GE. LIMIT) THEN
         STATOF = 'WIN'
      ELSE
         STATOF = 'PLAYING'
      END IF
      RETURN
      END
C*********************************************************************
C*  BLDDCK -- REBUILD THIS HAND'S DECK:  A FISHER-YATES SHUFFLE      *
C*            DRIVEN BY LCGNXT, SEEDED FROM HAND AND CHIPS.          *
C*********************************************************************
      SUBROUTINE BLDDCK
      INCLUDE 'BJKCOM.INC'
      INTEGER S, I, J, T
C
      S = MOD (HAND*7919 + CHIPS*271, 2147483646) + 1
      DO 100 I = 1, 52
         DECK(I) = I - 1
  100 CONTINUE
      DO 200 I = 52, 2, -1
         CALL LCGNXT (S)
         J = 1 + MOD (S, I)
         T = DECK(I)
         DECK(I) = DECK(J)
         DECK(J) = T
  200 CONTINUE
      RETURN
      END
C*********************************************************************
C*  HNDTOT -- BEST TOTAL OF A HAND.  AN ACE COUNTS 11, AND 1 WHEN    *
C*            11 WOULD PUT THE HAND OVER 21.                         *
C*********************************************************************
      INTEGER FUNCTION HNDTOT (ARR, N)
      INTEGER N, ARR(N), I, R, T, ACES
C
      T = 0
      ACES = 0
      DO 100 I = 1, N
         R = MOD (ARR(I), 13)
         IF (R .EQ. 0) THEN
            T = T + 11
            ACES = ACES + 1
         ELSE IF (R .GE. 9) THEN
            T = T + 10
         ELSE
            T = T + R + 1
         END IF
  100 CONTINUE
  200 IF (T .GT. 21 .AND. ACES .GT. 0) THEN
         T = T - 10
         ACES = ACES - 1
         GO TO 200
      END IF
      HNDTOT = T
      RETURN
      END
C*********************************************************************
C*  CRDLIN -- THE N CARDS OF ARR AS TEXT IN S, BLANKS BETWEEN.       *
C*            L IS THE LENGTH USED.                                  *
C*********************************************************************
      SUBROUTINE CRDLIN (ARR, N, S, L)
      INTEGER N, ARR(N), L, I
      CHARACTER S*(*)
      CHARACTER CARDST*2
C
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
      INCLUDE 'BJKCOM.INC'
      CHARACTER CARDST*2
      INTEGER C, R, S
      CHARACTER RNK*13, SUT*4
      SAVE RNK, SUT
      DATA RNK, SUT /RANKS, SUITS/
C
      R = MOD (C, 13) + 1
      S = C/13 + 1
      CARDST = RNK(R:R)//SUT(S:S)
      RETURN
      END
