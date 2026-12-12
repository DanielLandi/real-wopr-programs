C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = CLOCK (MEMBER OF WOPR)                        *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. EXECUTIVE -- THE WAR THAT RUNS ON,   *
C*                     AND THE LINE CLOCK                            *
C*                                                                   *
C*  FUNCTION         = TWO CLOCKS.  THE HOST'S:  ONCE THE STRIKE IS  *
C*                     AWAY THE WAR MOVES A TICK AT A TIME WITHOUT   *
C*                     BEING ASKED, AND EVERY THIRD TICK ITS SCREEN  *
C*                     GOES UP WITH WHAT LANDED IN BETWEEN.  A WAR   *
C*                     THAT ENDED WITHOUT THIS LINE IS GIVEN ITS     *
C*                     ENDING HERE.  AND THE LINE'S OWN:  WHAT THE   *
C*                     LINES OF THIS ANSWER COST TO PUT ON THE       *
C*                     SCREEN, IN TENTHS OF A CHARACTER TIME, SO THE *
C*                     FEED CAN SAY WHEN A THING WILL BE THERE.      *
C*                                                                   *
C*  ROUTINES         = THE HOST'S    TICK RSMTCK REPORT MRGIMP       *
C*                                  HLDIMP ENDVRD RUNSON FORGET      *
C*                     THE LINE'S   CLKUPT PASSFD                    *
C*                                                                   *
C*********************************************************************
C
C*********************************************************************
C*  TICK -- THE HOST'S CLOCK:  THE WAR MOVES ONE ENGINE TICK WITHOUT *
C*          BEING ASKED.  ONLY A WAR (RUNSON) AND ONLY THE ONE THIS  *
C*          TERMINAL IS ATTACHED TO;  ANYTHING ELSE IS LEFT EXACTLY  *
C*          AS IT WAS AND NOTHING IS SAID.  A WAR THAT ENDED WITHOUT *
C*          THIS LINE -- THE ROOM HUB, OR ANOTHER TERMINAL IN THE    *
C*          ROOM -- GETS ITS ENDING HERE, AS THE NEXT TYPED LINE     *
C*          WOULD HAVE (REAL-WOPR#209), SO THE SCENE IS NOT LEFT     *
C*          WAITING FOR A KEYSTROKE.                                 *
C*********************************************************************
      SUBROUTINE TICK
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPRFC.INC'
      LOGICAL RUNSON, ENDVRD
C
      STPHAS = '-'
      STPA1  = '-'
      STPA2  = '-'
      STNHLD = 0
      IF (STENDG .NE. '-') RETURN
      IF (STMODE .NE. 'GAME') RETURN
      IF (.NOT. RUNSON (STPROG)) RETURN
      IF (.NOT. FCHROW .OR. FCRWID .NE. STPROG) THEN
         IF (ENDVRD ()) CALL DETACH
         RETURN
      END IF
      CALL ASK (STPROG, 'MOVE', 'TICK', STPROG, '-')
      RETURN
      END
C*********************************************************************
C*  RSMTCK -- THE TICK CAME BACK.  NOBODY ASKED FOR IT, SO NOTHING   *
C*            GOES WRONG OUT LOUD:  A BUSY OR SLOW CORE IS A TICK    *
C*            MISSED, AND A ROW THAT CHANGED UNDER THE HOST IS THE   *
C*            NEXT TICK'S BUSINESS.  CHANGES STTICK, STIMP AND       *
C*            STNIMP.                                                *
C*********************************************************************
      SUBROUTINE RSMTCK
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPRCA.INC'
      CHARACTER GID*(LL), STATUS*(LL)
      LOGICAL TERMST, ENDSFM, TTTFST
C
      IF (RPSTAT .NE. 'OK') RETURN
      IF (RPN .GE. 1) THEN
         IF (RPLINE(1) .EQ. 'GONE') RETURN
      END IF
      GID = STPA1
      CALL S1FLD ('STATUS', RPLINE, RPN, STATUS)
      STTICK = STTICK + 1
      IF (TERMST (STATUS)) THEN
C
C  THE WAR'S LAST SCREEN GOES UP AS ANY OTHER REPORT, AND IS WHAT IS
C  HELD WHEN TIC-TAC-TOE IS PLAYED BEFORE THE ENDING (TTTFST).
C
         CALL REPORT
         CALL PASSFD
         IF (STATUS .EQ. 'NO-WIN' .AND. ENDSFM (GID)) THEN
            IF (.NOT. TTTFST (GID)) CALL RUNEND (GID)
         ELSE
            CALL DETACH
         END IF
         RETURN
      END IF
      IF (STTICK .LT. TICKRP) THEN
         CALL HLDIMP
         RETURN
      END IF
      CALL REPORT
      RETURN
      END
C*********************************************************************
C*  REPORT -- THE WAR'S SCREEN AS THE GAME DREW IT, WITH WHAT LANDED *
C*            SINCE THE LAST ONE ON ITS WAR'S ROW:  GAME TIME        *
C*            ELAPSED, THEN IMPACT FROM COLUMN IAT, WHICH IS BLANK   *
C*            WHEN NOTHING LANDED THIS TICK.  CHANGES PDFRST, AND    *
C*            EMPTIES STIMP AND STTICK.                              *
C*********************************************************************
      SUBROUTINE REPORT
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPROU.INC'
      INTEGER FIRST, COUNT, I
      CHARACTER LINE*(LL), IMPACT*(LL)
C
      CALL PAYDSP (FIRST, COUNT)
      PDFRST = NOUT + 1
      DO 100 I = 0, COUNT - 1
         LINE = RPLINE(FIRST + I)
         IF (LINE(1:18) .EQ. 'GAME TIME ELAPSED:') THEN
            CALL MRGIMP (RPLINE(FIRST + I)(IAT:), IMPACT)
            LINE(IAT:) = IMPACT
         END IF
         CALL EMITRW (LINE)
  100 CONTINUE
      STNIMP = 0
      STTICK = 0
      RETURN
      END
C*********************************************************************
C*  MRGIMP -- THE WAR ROW'S IMPACT, IN OUT:  THE NAMES HELD FROM THE *
C*            QUIET TICKS (STIMP), THEN THIS TICK'S, FROM ROW, EACH  *
C*            ONCE, AS MANY AS THE REST OF AN 80-COLUMN ROW HOLDS.   *
C*            WHAT DOES NOT FIT IS STILL MARKED ON THE GAME'S MAPS.  *
C*            BLANK WHEN NOTHING LANDED.                             *
C*********************************************************************
      SUBROUTINE MRGIMP (ROW, OUT)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      CHARACTER ROW*(*), OUT*(*)
      INTEGER MAXNM
      PARAMETER (MAXNM=4*MAXIM)
      CHARACTER NAMES(MAXNM)*(LL), S*(LL), T*(LL), NM*(LL)
      INTEGER NN, K, J, P, L, LENTRM
      LOGICAL DUP
      SAVE NAMES
C
      NN = 0
      DO 300 K = 1, STNIMP + 1
         IF (K .LE. STNIMP) THEN
            S = STIMP(K)
         ELSE
            S = ROW
         END IF
         IF (S(1:7) .NE. 'IMPACT:') GO TO 300
         T = S(8:)
C
C  THE NAMES ARE SET OFF BY TWO BLANKS OR MORE.
C
  100    CALL LJUST (T)
         L = LENTRM (T)
         IF (L .EQ. 0) GO TO 300
         P = INDEX (T(1:L), '  ')
         IF (P .EQ. 0) THEN
            NM = T
            T = ' '
         ELSE
            NM = T(1:P-1)
            S = T(P+2:)
            T = S
         END IF
         DUP = .FALSE.
         DO 200 J = 1, NN
            IF (NAMES(J) .EQ. NM) DUP = .TRUE.
  200    CONTINUE
         IF (.NOT. DUP .AND. NN .LT. MAXNM) THEN
            NN = NN + 1
            NAMES(NN) = NM
         END IF
         GO TO 100
  300 CONTINUE
      OUT = ' '
      IF (NN .EQ. 0) RETURN
      OUT = 'IMPACT:'
      L = 7
      DO 400 J = 1, NN
         IF (L + 2 + LENTRM (NAMES(J)) .GT. IMPW) RETURN
         CALL APPEND (OUT, L, '  ')
         CALL APPTRM (OUT, L, NAMES(J))
  400 CONTINUE
      RETURN
      END
C*********************************************************************
C*  HLDIMP -- A TICK NOT SHOWN:  KEEP ITS IMPACT FOR THE SCREEN THAT *
C*            COMES NEXT.  CHANGES STIMP AND STNIMP.                 *
C*********************************************************************
      SUBROUTINE HLDIMP
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPRCA.INC'
      INTEGER FIRST, COUNT, I, K
C
      CALL PAYDSP (FIRST, COUNT)
      DO 100 I = 0, COUNT - 1
         K = FIRST + I
         IF (RPLINE(K)(1:18) .NE. 'GAME TIME ELAPSED:') GO TO 100
         IF (RPLINE(K)(IAT:IAT+6) .NE. 'IMPACT:') GO TO 100
         IF (STNIMP .GE. MAXIM) RETURN
         STNIMP = STNIMP + 1
         STIMP(STNIMP) = RPLINE(K)(IAT:)
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  ENDVRD -- THE WAR ENDED WITHOUT US.  .TRUE. WHEN THE VERDICT HAS *
C*            BEEN SPOKEN.                                           *
C*********************************************************************
      LOGICAL FUNCTION ENDVRD ()
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPRFC.INC'
      INCLUDE 'WOPRVO.INC'
      CHARACTER GID*(LL)
      LOGICAL ENDSFM, TTTFST
C
C  THE ROOM HUB DRIVES A SIMULATION ON ITS OWN TICKS, SO THE GAME A
C  TERMINAL IS ATTACHED TO CAN REACH NO-WIN BETWEEN ONE LINE AND THE
C  NEXT.  THE ROW LEAVES THE FACTS WHEN IT STOPS BEING PLAYING, AND
C  ENDEDROW IS WHAT IS LEFT OF IT.  THE FILM'S VERDICT BELONGS TO THAT
C  PLAYER AS MUCH AS TO THE ONE WHOSE OWN MOVE ENDED THE WAR
C  (REAL-WOPR#209), SO IT IS SPOKEN HERE RATHER THAN NO GAME IN
C  PROGRESS.  KEYED EXACTLY AS RSMMOV KEYS IT:  A WAR GETS THE WHOLE
C  ENDING (THE SWEEP, THE GREETING, THE VERDICT ONCE ANSWERED) -- THE
C  SCENE IS THIS PLAYER'S WHETHER OR NOT THEIR OWN LINE ENDED THE WAR --
C  AND ANY OTHER GAME'S NO-WIN GETS THE SENTENCE.  ANY OTHER TERMINAL
C  STATUS IS STILL NO GAME IN PROGRESS.:  A FINISHED HAND OF HEARTS HAS
C  NO VERDICT TO SPEAK.  A WAR ENDED BETWEEN LINES IS FOLLOWED BY
C  TIC-TAC-TOE FIRST, LIKE ANY OTHER (TTTFST);  NOTHING OF THE WAR IS ON
C  THE SCREEN TO HOLD FOR IT.
C
C  THE GAME'S ID IS COPIED OUT OF STPROG FIRST:  RUNEND LETS GO OF THE
C  GAME, WHICH CLEARS STPROG.
C
C  IN A ROOM, THE TERMINAL WHOSE LINE ENDED THE WAR PLAYS TIC-TAC-TOE
C  BEFORE ITS ENDING (TTTFST), AND THAT GAME, NOT THE WAR, IS THEN THE
C  ROOM'S LAST.  FOR A TERMINAL STILL ON THE WAR IT STANDS FOR THE WAR,
C  AND THE ROOM HAS JUST SEEN TIC-TAC-TOE PLAYED BY NOBODY:  THE ENDING
C  FOLLOWS AT ONCE.  HOW THE ROOM'S WAR ENDED CANNOT BE TOLD FROM HERE,
C  SO A TERMINAL STILL ON THE WAR THAT SEES THE ROOM'S TIC-TAC-TOE
C  ENDED NO-WIN TAKES THE WAR'S ENDING.
C
      ENDVRD = .FALSE.
      IF (.NOT. FCHEND) RETURN
      IF (FCENST .NE. 'NO-WIN') RETURN
      GID = STPROG
      IF (FCENID .NE. GID) THEN
         IF (GID .NE. 'gtw' .OR. FCENID .NE. 'tictactoe') RETURN
         IF (.NOT. ENDSFM (GID)) RETURN
         ENDVRD = .TRUE.
         CALL RUNEND (GID)
         RETURN
      END IF
      ENDVRD = .TRUE.
      IF (ENDSFM (GID)) THEN
         IF (.NOT. TTTFST (GID)) CALL RUNEND (GID)
         RETURN
      END IF
      CALL EMIT (NOWIN1)
      CALL EMIT (NOWIN2)
      CALL EMIT (NOWIN3)
      RETURN
      END
C*********************************************************************
C*  RUNSON -- .TRUE. FOR A GAME THAT GOES ON WITHOUT BEING ASKED:    *
C*            THE WAR, ONCE THE STRIKE IS AWAY.  THE HOST'S CLOCK    *
C*            TICKS IT (TICK).                                       *
C*********************************************************************
      LOGICAL FUNCTION RUNSON (GID)
      CHARACTER GID*(*)
C
      RUNSON = GID .EQ. 'gtw'
      RETURN
      END
C*********************************************************************
C*  FORGET -- FORGET THE WAR:  THE QUIET TICKS COUNTED AND WHAT      *
C*            LANDED IN THEM.  CHANGES STTICK AND STNIMP.            *
C*********************************************************************
      SUBROUTINE FORGET
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
C
      STTICK = 0
      STNIMP = 0
      RETURN
      END
C*********************************************************************
C*  PASSFD -- THE GAME'S OWN AT LINES, MOVED TO WHERE ITS DISPLAY    *
C*            SITS IN THIS ANSWER (PDFRST).  ANYTHING ELSE IN A      *
C*            GAME'S FEED IS FOR THE INSTRUMENTS THAT POLL THE GAME  *
C*            (GTWFEED.PY), NOT FOR THIS ONE.  CHANGES NFEED, FDAT   *
C*            AND FDWHAT.                                            *
C*********************************************************************
      SUBROUTINE PASSFD
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPROU.INC'
      INTEGER I, K, N, BASE, CLKUPT, TOINT
      CHARACTER W*(LL)
      LOGICAL INSIDE
C
      BASE = CLKUPT (PDFRST)
      INSIDE = .FALSE.
      N = 0
      DO 100 I = 1, RPN
         CALL WORD (RPLINE(I), 1, W)
         IF (.NOT. INSIDE) THEN
            IF (W .EQ. 'FEED') THEN
               INSIDE = .TRUE.
               CALL WORD (RPLINE(I), 2, W)
               N = TOINT (W)
            END IF
            GO TO 100
         END IF
         IF (N .LE. 0) RETURN
         N = N - 1
         IF (W .NE. 'AT') GO TO 100
         IF (NFEED .GE. MAXFD) RETURN
         CALL WORD (RPLINE(I), 2, W)
         K = TOINT (W)
         NFEED = NFEED + 1
         FDAT(NFEED) = BASE + 10 * K
         CALL REST (RPLINE(I), 3, FDWHAT(NFEED))
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  CLKUPT -- WHAT LINES 1 .. K-1 OF THIS ANSWER COST THE LINE, IN   *
C*            TENTHS OF A CHARACTER TIME:  THE RELAY'S RULE          *
C*            (EMULATOR/RELAY/SRC/SHAPER.TS, COSTS), RECKONED HERE   *
C*            SO THE FEED CAN SAY WHEN A THING WILL BE ON THE        *
C*            SCREEN.  THE COUNT CARRIES ON FROM WHERE THE LAST CALL *
C*            LEFT IT (CLKLN, CLKTEN, CLKLVL).                       *
C*********************************************************************
      INTEGER FUNCTION CLKUPT (K)
      INCLUDE 'S1CTL.INC'
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPROU.INC'
      INTEGER K, J, N, LENTRM
      CHARACTER C*1, PV*1, NX*1
      LOGICAL ISBLNK, ISALNM
C
C  TYPED 10, DRAWN 4, AT ONCE 0, SYN 10;  RUNS OF BLANKS ARE SKIPPED;
C  A MARK TOUCHING A LETTER OR DIGIT IS TYPED;  THE UNDERLINE'S DC2
C  AND DC4 COST NOTHING.  EACH LINE ENDS IN A LINE FEED (NL), WHICH IS
C  TYPED, AND A LINE'S FIRST AND LAST CHARACTERS HAVE A LINE FEED
C  BESIDE THEM.
C
  100 IF (CLKLN .GE. K .OR. CLKLN .GT. NOUT) GO TO 900
      N = LENTRM (OUTLN(CLKLN))
      DO 200 J = 1, N + 1
         IF (J .LE. N) THEN
            C = OUTLN(CLKLN)(J:J)
         ELSE
            C = NL
         END IF
         IF (C .EQ. ULON .OR. C .EQ. ULOFF) GO TO 200
         PV = NL
         IF (J .GT. 1) PV = OUTLN(CLKLN)(J-1:J-1)
         NX = NL
         IF (J .LT. N) NX = OUTLN(CLKLN)(J+1:J+1)
         IF (C .EQ. SO) THEN
            CLKLVL = MIN (2, CLKLVL + 1)
         ELSE IF (C .EQ. SI) THEN
            CLKLVL = 0
         ELSE IF (C .EQ. SYN) THEN
            CLKTEN = CLKTEN + 10
         ELSE IF (CLKLVL .GE. 2 .OR. C .EQ. FF) THEN
            CONTINUE
         ELSE IF (C .EQ. ' ') THEN
            IF (.NOT. ISBLNK (PV) .AND. .NOT. ISBLNK (NX)) THEN
               IF (CLKLVL .EQ. 1) THEN
                  CLKTEN = CLKTEN + 4
               ELSE
                  CLKTEN = CLKTEN + 10
               END IF
            END IF
         ELSE IF (CLKLVL .EQ. 1) THEN
            CLKTEN = CLKTEN + 4
         ELSE IF (C .EQ. NL .OR. ISALNM (C)) THEN
            CLKTEN = CLKTEN + 10
         ELSE IF (ISALNM (PV) .OR. ISALNM (NX)) THEN
            CLKTEN = CLKTEN + 10
         ELSE
            CLKTEN = CLKTEN + 4
         END IF
  200 CONTINUE
      CLKLN = CLKLN + 1
      GO TO 100
  900 CLKUPT = CLKTEN
      RETURN
      END
