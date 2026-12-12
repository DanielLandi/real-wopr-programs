C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = RESUME (MEMBER OF WOPR)                       *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. EXECUTIVE -- BEING RESUMED WITH AN   *
C*                     ANSWER                                        *
C*                                                                   *
C*  FUNCTION         = A TURN THAT ENDED IN A CALL IS TAKEN UP AGAIN *
C*                     WITH THE REPLY, AT THE PHASE THE COMMAREA     *
C*                     RECORDED (STPHAS) AND WITH ITS TWO ARGUMENTS  *
C*                     (STPA1, STPA2):  THE ROSTER'S ANSWER TO A     *
C*                     LOGON, A GAME'S TO A START, A MOVE, A QUERY   *
C*                     OR A QUIT, JOSHUA'S, THE CONSOLE'S.  A GAME   *
C*                     OR PROCESSOR THAT COULD NOT ANSWER IS SAID SO *
C*                     HERE, AND WHAT A PEER DREW IS PUT ON THE      *
C*                     SCREEN OR PARKED IN THE COMMAREA UNTIL THE    *
C*                     TURN IS OVER.                                 *
C*                                                                   *
C*  ROUTINES         = RESUMING     RESUME RSMHAS RSMCOD RSMNEW      *
C*                                  RSMMOV RSMTTN RSMTTM RSMQRY      *
C*                                  RSMQUT RSMCHT RSMNRD             *
C*                     THE REPLY    COREFL PAYDSP NEEDLN TERMST      *
C*                     ITS DISPLAY  EMITPD HOLDPD HOLDOU FLSHLD      *
C*                                                                   *
C*  NOTE             = A ROUTINE HERE THAT ENDS ITS TURN WITH        *
C*                     ANOTHER CALL (ASK) FIRST COPIES THE GAME'S ID *
C*                     OUT OF STPA1:  ASK REWRITES STPA1, AND AN     *
C*                     ARGUMENT MAY NOT BE CHANGED UNDER THE ROUTINE *
C*                     IT WAS HANDED TO.                             *
C*                                                                   *
C*********************************************************************
C
C*********************************************************************
C*  RESUME -- THE REPLY HAS COME:  TAKE THE TURN UP AT ITS PHASE.  A *
C*            REPLY NOTHING WAS WAITING FOR IS A PROTOCOL ERROR.     *
C*            CHANGES STPHAS.                                        *
C*********************************************************************
      SUBROUTINE RESUME
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      CHARACTER PHASE*(LL)
C
      PHASE = STPHAS
      STPHAS = '-'
      IF (PHASE .EQ. 'HAS') THEN
         CALL RSMHAS
      ELSE IF (PHASE .EQ. 'CODE') THEN
         CALL RSMCOD
      ELSE IF (PHASE .EQ. 'NEWGAME') THEN
         CALL RSMNEW
      ELSE IF (PHASE .EQ. 'MOVE1') THEN
         CALL RSMMOV (.TRUE.)
      ELSE IF (PHASE .EQ. 'MOVE2') THEN
         CALL RSMMOV (.FALSE.)
      ELSE IF (PHASE .EQ. 'TTTNEW') THEN
         CALL RSMTTN
      ELSE IF (PHASE .EQ. 'TTTMOV') THEN
         CALL RSMTTM
      ELSE IF (PHASE .EQ. 'QUERY') THEN
         CALL RSMQRY
      ELSE IF (PHASE .EQ. 'TICK') THEN
         CALL RSMTCK
      ELSE IF (PHASE .EQ. 'QUIT') THEN
         CALL RSMQUT
      ELSE IF (PHASE .EQ. 'CHAT') THEN
         CALL RSMCHT
      ELSE IF (PHASE .EQ. 'CHATNEW') THEN
         CALL RSMNEW
      ELSE IF (PHASE .EQ. 'NORAD') THEN
         CALL RSMNRD
      ELSE
         CALL S1FAIL ('REPLY WITH NO CONTINUATION')
      END IF
      RETURN
      END
C*********************************************************************
C*  RSMHAS -- THE ROSTER KNOWS THE CALLSIGN (OR NOT):  ASK FOR THE   *
C*            ACCESS CODE, NOT ECHOED, AND REMEMBER WHOSE IT IS      *
C*            (STPEND).  CHANGES STPEND, OUTPRM, OUTNOE.             *
C*********************************************************************
      SUBROUTINE RSMHAS
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPROU.INC'
      INCLUDE 'WOPRVO.INC'
C
      IF (RPSTAT .NE. 'OK' .OR. RPN .LT. 1) THEN
         CALL SAYREJ
         RETURN
      END IF
      IF (RPLINE(1) .NE. 'YES') THEN
         CALL SAYREJ
         RETURN
      END IF
      STPEND = STPA1
      OUTPRM = ACCPRM
      OUTNOE = .TRUE.
      RETURN
      END
C*********************************************************************
C*  RSMCOD -- THE ROSTER'S VERDICT ON THE ACCESS CODE.  CHANGES      *
C*            STPEND, STFAIL, AND ON ACCEPTANCE STMODE, STPRNT AND   *
C*            STPROG.                                                *
C*********************************************************************
      SUBROUTINE RSMCOD
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPRFC.INC'
      INCLUDE 'WOPRVO.INC'
      CHARACTER LINE*(LL)
      INTEGER L
C
      STPEND = '-'
      IF (RPSTAT .NE. 'OK' .OR. RPN .LT. 1) THEN
         STFAIL = STFAIL + 1
         CALL SAYREJ
         RETURN
      END IF
      IF (RPLINE(1) .NE. 'ACCEPT') THEN
         STFAIL = STFAIL + 1
         CALL SAYREJ
         RETURN
      END IF
C
C  CLEARANCE REPLACES WHATEVER THE TERMINAL WAS ON RATHER THAN LAYERING
C  OVER IT:  THIS CONSOLE NOW IS THE OPERATOR'S, AND AN OPERATOR WHO
C  DETACHES MUST LAND ON THE CONSOLE, NEVER IN JOSHUA.  A GAME THE
C  SESSION WAS ATTACHED TO KEEPS RUNNING IN THE STORE -- THE CONSOLE CAN
C  STILL WATCH IT AND END IT, WHICH IS ALL E11 LETS IT DO.
C
      CALL NEEDLN (2)
      STMODE = 'NORAD-OPS'
      STPRNT = 'NORAD-OPS'
      STPROG = '-'
      LINE = CLRACC
      L = LEN (CLRACC)
      CALL APPTRM (LINE, L, STPA1)
      CALL APPEND (LINE, L, CLRLVL)
      CALL APPTRM (LINE, L, RPLINE(2))
      CALL EMIT (LINE)
      LINE = DEFCN
      L = LEN (DEFCN)
      CALL APPINT (LINE, L, FCDEFC)
      CALL APPEND (LINE, L, READY)
      CALL EMIT (LINE)
      RETURN
      END
C*********************************************************************
C*  RSMNEW -- THE GAME HAS STARTED (OR NOT):  ATTACH TO IT AND SHOW  *
C*            ITS OPENING SCREEN.  ALSO THE CONTINUATION OF A START  *
C*            JOSHUA ASKED FOR (CHATNEW).                            *
C*********************************************************************
      SUBROUTINE RSMNEW
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPRFC.INC'
      INCLUDE 'WOPRVO.INC'
      CHARACTER GID*(LL)
      LOGICAL COREFL
C
C  WHATEVER JOSHUA SAID BEFORE ASKING FOR THE ATTACH BELONGS ON THE
C  SCREEN FIRST, AND STAYS THERE WHETHER OR NOT THE ATTACH COULD BE
C  MADE.
C
      GID = STPA1
      CALL FLSHLD (.FALSE.)
      IF (COREFL (GID)) RETURN
      CALL NEEDLN (1)
      CALL ATTACH (GID)
      IF (RPLINE(1) .EQ. 'EXISTING') THEN
         CALL BLANK
         CALL EMIT (SIMRUN)
      END IF
C
C  AFTER THE ENDING NORAD PULLED THE LINK (LIVESYS CUT):  A WAR NOW IS A
C  FULL WAR AT THIS TERMINAL AND REACHES NOTHING ELSE -- NOT THE WALL,
C  NOT DEFCON, NOT LAUNCH CONTROL.  THE MACHINE SAYS SO ABOVE ITS FIRST
C  SCREEN, WHOEVER ASKED FOR THE WAR.
C
      IF (GID .EQ. 'gtw' .AND. FCLIVE .EQ. 'CUT') THEN
         CALL BLANK
         CALL EMIT (SIMONL)
      END IF
C
C  THE GAME'S OPENING SCREEN, AS THE GAME DREW IT.  NOTHING IS ADDED
C  UNDERNEATH:  THE FILM PRINTS NO USAGE LINE, AND THE CURSOR BELONGS
C  WHEREVER THE GAME STOPPED (PLEASE CHOOSE ONE:  2).
C
      CALL EMITPD (.TRUE.)
      RETURN
      END
C*********************************************************************
C*  RSMMOV -- A MOVE IS TWO CALLS:  THE HUMAN'S, THEN W.O.P.R.'S     *
C*            OWN.  FIRST SAYS WHICH ONE JUST CAME BACK.  SHOWS THE  *
C*            GAME'S SCREEN AND WHAT THE MOVE CAME TO, AND LETS GO   *
C*            OF A GAME THAT IS OVER.                                *
C*********************************************************************
      SUBROUTINE RSMMOV (FIRST)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPRFC.INC'
      INCLUDE 'WOPRVO.INC'
      LOGICAL FIRST
      CHARACTER GID*(LL), STATUS*(LL), RSLT*(LL)
      INTEGER G, GAMEIX
      LOGICAL SELF, COREFL, ENDSFM, TERMST, TTTFST
C
      GID = STPA1
      CALL FLSHLD (.TRUE.)
      IF (COREFL (GID)) RETURN
      IF (RPN .GE. 1) THEN
         IF (RPLINE(1) .EQ. 'GONE') THEN
C
C  THE ROW VANISHED OR CHANGED BETWEEN THE FACTS THIS TURN WAS DECIDED
C  ON AND THE LOCK THE HOST TOOK TO ACT ON THEM.
C
            CALL DETACH
            CALL BLANK
            CALL EMIT (NOGAME)
            RETURN
         END IF
      END IF
      CALL S1FLD ('STATUS', RPLINE, RPN, STATUS)
      CALL S1FLD ('RESULT', RPLINE, RPN, RSLT)
      G = GAMEIX (GID)
      SELF = .FALSE.
      IF (G .GT. 0) SELF = GMSELF(G)
C
      IF (FIRST .AND. STATUS .EQ. 'PLAYING' .AND. .NOT. SELF) THEN
C
C  W.O.P.R. PLAYS ITS OWN SIDE:  AFTER A HUMAN MOVE THAT LEAVES THE GAME
C  PLAYING, INVOKE THE ENGINE WITH INPUT OMITTED.  SELF-RESOLVING GAMES
C  ANSWER EVERY NON-HUMAN SEAT INSIDE THE HUMAN'S MOVE, SO THEY OPT OUT:
C  AN INPUTLESS MOVE EITHER DIES (HEARTS, POKER) OR PLAYS THE HUMAN'S
C  OWN NEXT MOVE FOR THEM (BLACK JACK, THE MAZE).
C
         CALL HOLDPD
         CALL ASK (GID, 'MOVE', 'MOVE2', GID, '-')
         RETURN
      END IF
C
      CALL EMITPD (.TRUE.)
      CALL PASSFD
C
C  THE FILM'S CLIMAX:  A WAR RUN TO THE END, OR TIC-TAC-TOE PLAYED BY
C  NOBODY, IS FOLLOWED BY EVERY OTHER STRATEGY W.O.P.R. KNOWS.  A WAR
C  ON A VISIT THAT HAS NOT SEEN TIC-TAC-TOE IS FOLLOWED BY TIC-TAC-TOE
C  FIRST (TTTFST), AND ITS LAST SCREEN IS HELD FOR IT.
C
      IF (STATUS .EQ. 'NO-WIN' .AND. ENDSFM (GID)) THEN
         IF (.NOT. TTTFST (GID)) CALL RUNEND (GID)
         RETURN
      END IF
      IF (RSLT .NE. ' ') THEN
         CALL BLANK
         IF (STATUS .EQ. 'NO-WIN' .AND. RSLT .EQ. NOWIN) THEN
C
C  EVERY GAME REACHING NO-WIN SAYS THE SAME SENTENCE, SO THE THREE-LINE
C  FORM IS KEYED ON THE SENTENCE, NOT THE ID.
C
            CALL EMIT (NOWIN1)
            CALL EMIT (NOWIN2)
            CALL EMIT (NOWIN3)
         ELSE
            CALL EMIT (RSLT)
         END IF
      END IF
      IF (TERMST (STATUS)) CALL DETACH
      RETURN
      END
C*********************************************************************
C*  RSMTTN -- TIC-TAC-TOE HAS STARTED FOR THE ENDING (TTTFST):       *
C*            ATTACH TO IT AND PLAY IT WITH NOBODY, AS A VISITOR'S 0 *
C*            DOES (TTTMOV).  ITS OPENING SCREEN ASKS FOR PLAYERS    *
C*            NOBODY IS GOING TO GIVE, SO IT IS NOT SHOWN, AND THE   *
C*            WAR'S SCREEN STAYS HELD.  A CORE THAT DID NOT START A  *
C*            NEW GAME GETS THE WAR'S ENDING AS IT WAS (WAREND).     *
C*********************************************************************
      SUBROUTINE RSMTTN
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPRCA.INC'
      CHARACTER GID*(LL)
C
      GID = STPA1
      IF (RPSTAT .NE. 'OK') THEN
         CALL WAREND
         RETURN
      END IF
C
C  A ROOM'S OWN TIC-TAC-TOE, ALREADY THERE, IS SOMEBODY'S GAME OR ONE
C  THAT IS OVER:  THE ENDING DOES NOT PLAY IN IT.
C
      IF (RPN .LT. 1) THEN
         CALL WAREND
         RETURN
      END IF
      IF (RPLINE(1) .NE. 'STARTED') THEN
         CALL WAREND
         RETURN
      END IF
      CALL ATTACH (GID)
      CALL ASK (GID, 'MOVE 0', 'TTTMOV', GID, '-')
      RETURN
      END
C*********************************************************************
C*  RSMTTM -- TIC-TAC-TOE PLAYED BY NOBODY HAS COME BACK:  THE WAR'S *
C*            HELD SCREEN, THEN THE BOARDS, THEN THE ENDING, EXACTLY *
C*            AS RSMMOV GIVES A VISITOR'S OWN 0.  A CORE THAT DID    *
C*            NOT PLAY IT TO NO-WIN GETS THE WAR'S ENDING AS IT WAS  *
C*            (WAREND):  THE TURN IS NEVER LOST.                     *
C*********************************************************************
      SUBROUTINE RSMTTM
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPRCA.INC'
      CHARACTER GID*(LL), STATUS*(LL)
C
      GID = STPA1
      STATUS = ' '
      IF (RPSTAT .EQ. 'OK') CALL S1FLD ('STATUS', RPLINE, RPN, STATUS)
      IF (STATUS .NE. 'NO-WIN') THEN
         CALL WAREND
         RETURN
      END IF
      CALL FLSHLD (.TRUE.)
      CALL WARHLD
      CALL EMITPD (.TRUE.)
      CALL PASSFD
      CALL RUNEND (GID)
      RETURN
      END
C*********************************************************************
C*  RSMQRY -- THE GAME'S SCREEN READ BACK, FOR A BARE RETURN.        *
C*********************************************************************
      SUBROUTINE RSMQRY
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPRVO.INC'
      CHARACTER GID*(LL)
      LOGICAL COREFL
C
      GID = STPA1
      IF (COREFL (GID)) RETURN
      IF (RPN .GE. 1) THEN
         IF (RPLINE(1) .EQ. 'GONE') THEN
            CALL DETACH
            CALL BLANK
            CALL EMIT (NOGAME)
            RETURN
         END IF
      END IF
      CALL EMITPD (.TRUE.)
      RETURN
      END
C*********************************************************************
C*  RSMQUT -- THE GAME HAS BEEN ENDED (OR WAS NOT THERE):  LET GO OF *
C*            IT AND SAY SO.                                         *
C*********************************************************************
      SUBROUTINE RSMQUT
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPRVO.INC'
      CHARACTER GID*(LL), LINE*(LL)
      INTEGER L, LENTRM
      LOGICAL COREFL
C
      GID = STPA1
      IF (COREFL (GID)) RETURN
      CALL NEEDLN (1)
      IF (RPLINE(1) .NE. 'DONE') THEN
         CALL BLANK
         CALL EMIT (NOGAME)
         RETURN
      END IF
      CALL DETACH
      CALL BLANK
      IF (RPN .GE. 2) THEN
         LINE = RPLINE(2)
      ELSE
         LINE = GID
      END IF
      CALL UPCASE (LINE)
      L = LENTRM (LINE)
      CALL APPEND (LINE, L, TERMD)
      CALL EMIT (LINE)
      RETURN
      END
C*********************************************************************
C*  RSMCHT -- JOSHUA HAS ANSWERED.  WHAT HE SAID GOES ON THE SCREEN  *
C*            -- OR, WHEN HE ASKS FOR A GAME, IS HELD WHILE THE      *
C*            MONITOR DECIDES.                                       *
C*********************************************************************
      SUBROUTINE RSMCHT
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPRVO.INC'
      CHARACTER START*(LL)
C
      IF (RPSTAT .NE. 'OK') THEN
         CALL EMIT (TIMOUT)
         RETURN
      END IF
      CALL S1FLD ('START', RPLINE, RPN, START)
      IF (START .EQ. '-' .OR. START .EQ. ' ') THEN
         CALL EMITPD (.FALSE.)
         RETURN
      END IF
C
C  JOSHUA ASKS;  THE MONITOR DECIDES.  JOSHUA NEVER REACHES A GAME
C  ITSELF -- THAT IS THE FILM'S ARGUMENT, IN THE ARCHITECTURE -- AND THE
C  REQUEST GOES THROUGH THE SAME GATE A TYPED NEW DOES, SO AN UNKNOWN OR
C  UNIMPLEMENTED TITLE IS REFUSED HERE EXACTLY AS IT WOULD BE IF A
C  PERSON HAD TYPED IT.
C
C  THE MONITOR ALSO DECLINES OUTRIGHT WHEN THE TERMINAL IS NOT ATTACHED
C  TO JOSHUA.  A CONSOLE IS OBSERVATIONAL (E11) AND NOTHING GETS A GAME
C  PAST THE FRONT DOOR, SO A START REQUEST ARRIVING IN EITHER MODE IS
C  ANSWERED WITH WHAT JOSHUA SAID AND NOTHING ELSE.  NO PRODUCTION PATH
C  REACHES JOSHUA FROM THOSE MODES TODAY;  THE REFUSAL LIVES HERE SO
C  THAT JOSHUA'S SAY-SO IS NEVER WHAT DECIDES IT.
C
      IF (STMODE .NE. 'JOSHUA') THEN
         CALL EMITPD (.FALSE.)
         RETURN
      END IF
      CALL HOLDPD
      CALL LOCASE (START)
      CALL NEWGAM (START, '-', .TRUE.)
      RETURN
      END
C*********************************************************************
C*  RSMNRD -- THE NORAD CONSOLE HAS ANSWERED:  ITS SCREEN, IN        *
C*            W.O.P.R.'S VOICE.  CHANGES OUTPRM AT THE FRONT DOOR.   *
C*********************************************************************
      SUBROUTINE RSMNRD
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPROU.INC'
      INCLUDE 'WOPRVO.INC'
C
C  A NORAD TERMINAL STILL AT THE FRONT DOOR ASKED THE CONSOLE ONE OF ITS
C  TWO LINK LINES (FRDOOR):  THE DOOR ASKS AGAIN AFTER THE ANSWER.
C
      IF (STMODE .EQ. 'FRONT-DOOR') OUTPRM = LOGPRM
      IF (RPSTAT .NE. 'OK') THEN
         CALL EMIT (TIMOUT)
         RETURN
      END IF
      CALL EMITPD (.FALSE.)
      RETURN
      END
C*********************************************************************
C*  COREFL -- A GAME OR PROCESSOR, GID, THAT COULD NOT ANSWER.       *
C*            .TRUE. WHEN IT FAILED AND THE PERIOD ERROR MESSAGE HAS *
C*            BEEN PRINTED:  A SUBSYSTEM BEING DOWN WAS AN ORDINARY  *
C*            TUESDAY IN 1983, AND THE HONEST BEHAVIOUR IS A         *
C*            MESSAGE, NOT A HANG.                                   *
C*********************************************************************
      LOGICAL FUNCTION COREFL (GID)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPRVO.INC'
      CHARACTER GID*(*)
      CHARACTER LINE*(LL), WHY*(LL)
      INTEGER L
C
      COREFL = .FALSE.
      IF (RPSTAT .EQ. 'OK') RETURN
      COREFL = .TRUE.
      CALL BLANK
      IF (RPSTAT .EQ. 'TIMEOUT') THEN
         CALL EMIT (TIMOUT)
         RETURN
      END IF
      IF (RPSTAT .EQ. 'FAIL' .AND. RPN .GE. 1) THEN
         IF (RPLINE(1) .EQ. 'BUSY') THEN
            CALL EMIT (BUSY)
            RETURN
         ELSE IF (RPLINE(1) .EQ. 'INTERP') THEN
            CALL NEEDLN (2)
            WHY = RPLINE(2)
            CALL UPCASE (WHY)
            LINE = UNKINT
            L = LEN (UNKINT)
            CALL APPTRM (LINE, L, WHY)
            CALL EMIT (LINE)
            RETURN
         ELSE IF (RPLINE(1) .EQ. 'REFUSED') THEN
C
C  THE GAME PARSED THE FRAME AND DECLARED AN ERROR -- A JUDGEMENT, AND
C  THE FILM'S ANSWER TO IT IS A BANNER, ITS UNDERLINE, AND THE GAME'S
C  OWN REASON UNDERNEATH.
C
            CALL UNDERL (IMPROP, LINE)
            CALL EMIT (LINE)
            IF (RPN .GE. 2) THEN
               IF (RPLINE(2) .NE. ' ') THEN
                  CALL BLANK
                  CALL EMIT (RPLINE(2))
               END IF
            END IF
            RETURN
         ELSE IF (RPLINE(1) .EQ. 'FAULT') THEN
C
C  ANYTHING ELSE IS A GENUINE FAULT.  DRESSING THAT UP IN FILM FLAVOUR
C  WOULD HIDE IT, WHICH IS WORSE THAN THE RAW DUMP.
C
            WHY = ' '
            IF (RPN .GE. 2) WHY = RPLINE(2)
            LINE = ERRPFX
            L = LEN (ERRPFX)
            CALL APPTRM (LINE, L, WHY)
            CALL EMIT (LINE)
            RETURN
         END IF
      END IF
      LINE = ERRPFX
      L = LEN (ERRPFX)
      CALL APPTRM (LINE, L, GID)
      CALL EMIT (LINE)
      RETURN
      END
C*********************************************************************
C*  PAYDSP -- THE DISPLAY BLOCK INSIDE A REPLY:  DISPLAY <N>         *
C*            FOLLOWED BY N LINES, WHICH ARE THE PROGRAM'S OWN AND   *
C*            PASS THROUGH VERBATIM.  FIRST IS ITS FIRST LINE AMONG  *
C*            THE REPLY'S AND COUNT HOW MANY;  BOTH 0 WHEN THERE IS  *
C*            NONE.                                                  *
C*********************************************************************
      SUBROUTINE PAYDSP (FIRST, COUNT)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INTEGER FIRST, COUNT, I, TOINT
      CHARACTER W*(LL)
C
      FIRST = 0
      COUNT = 0
      DO 100 I = 1, RPN
         CALL WORD (RPLINE(I), 1, W)
         IF (W .EQ. 'DISPLAY') THEN
            CALL WORD (RPLINE(I), 2, W)
            COUNT = TOINT (W)
            FIRST = I + 1
C
C  THE COUNT IS THE PEER'S WORD, THE PAYLOAD'S OWN COUNT THE HOST'S:  A
C  BLOCK THAT RUNS PAST THE PAYLOAD IS MALFORMED.
C
            IF (COUNT .LT. 0 .OR. COUNT .GT. RPN - I)
     *         CALL S1FAIL ('DISPLAY OUT OF RANGE')
            RETURN
         END IF
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  NEEDLN -- A REPLY WITH FEWER THAN N LINES, WHEN ITS ANSWER IS    *
C*            MADE OF N, IS A PROTOCOL ERROR.                        *
C*********************************************************************
      SUBROUTINE NEEDLN (N)
      INCLUDE 'S1EIB.INC'
      INTEGER N
C
      IF (RPN .LT. N) CALL S1FAIL ('SHORT REPLY')
      RETURN
      END
C*********************************************************************
C*  EMITPD -- PUT THE REPLY'S DISPLAY ON THE SCREEN.  RAW IS A       *
C*            GAME'S OWN SCREEN:  IT GOES OUT LINE FOR LINE AND IS   *
C*            FRAMED BY NOTHING.  ANYTHING ELSE (JOSHUA, THE         *
C*            CONSOLE) IS SPOKEN IN W.O.P.R.'S VOICE AND SPACED LIKE *
C*            IT.  CHANGES PDFRST, WHERE IT BEGAN.                   *
C*********************************************************************
      SUBROUTINE EMITPD (RAW)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPROU.INC'
      LOGICAL RAW
      INTEGER FIRST, COUNT, I
C
      CALL PAYDSP (FIRST, COUNT)
      PDFRST = NOUT + 1
      IF (COUNT .LE. 0) RETURN
      CALL BLANK
      PDFRST = NOUT + 1
      DO 100 I = 0, COUNT - 1
         IF (RAW) THEN
            CALL EMITRW (RPLINE(FIRST + I))
         ELSE
            CALL EMIT (RPLINE(FIRST + I))
         END IF
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  HOLDPD -- PARK THE REPLY'S DISPLAY IN THE COMMAREA (STHOLD):     *
C*            THE TURN IS NOT OVER, AND THE PROGRAM THAT ENDS HERE   *
C*            WILL BE RESTARTED WITH THE NEXT ONE.  CHANGES STNHLD   *
C*            AND STHOLD.                                            *
C*********************************************************************
      SUBROUTINE HOLDPD
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPRCA.INC'
      INTEGER FIRST, COUNT, I
C
      CALL PAYDSP (FIRST, COUNT)
      STNHLD = 0
      DO 100 I = 0, COUNT - 1
         STNHLD = STNHLD + 1
         STHOLD(STNHLD) = RPLINE(FIRST + I)
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  HOLDOU -- PARK WHAT THIS ANSWER HAS PUT ON THE SCREEN SO FAR IN  *
C*            THE COMMAREA (STHOLD), AND START THE ANSWER AGAIN:     *
C*            THE TURN GOES ON IN A CALL, AND ONLY THE LAST PROGRAM  *
C*            OF IT REACHES THE SCREEN.  FLSHLD PUTS IT BACK, SPACED *
C*            AS IT WAS.  CHANGES STNHLD, STHOLD, AND THE ANSWER     *
C*            (WOPROU).                                              *
C*********************************************************************
      SUBROUTINE HOLDOU
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPROU.INC'
C
C  MAXHL -- THE MOST LINES HELD.  THEY TRAVEL IN THE STATE BLOCK, WHICH
C  IS READ BACK MAXST LINES AT THE MOST, SO A SCREEN LONGER THAN THAT
C  KEEPS ITS LAST LINES:  THE CLOCK AND WHAT LANDED, NOT THE TOP OF THE
C  MAP.  A WAR'S LAST REPORT IS SIXTEEN.
C
      INTEGER MAXHL
      PARAMETER (MAXHL=MAXST-20)
      INTEGER I, K
C
C  THE FEED IS NOT HELD.  WHAT THE ANSWER HAS SAID SO FAR IS A WAR'S,
C  AND A WAR'S FEED IS TELEMETRY THE WALL POLLS (GTWFEED.PY), WITH NO
C  AT LINES FOR PASSFD TO HAVE TIMED.
C
      K = MAX (0, NOUT - MAXHL)
      STNHLD = 0
      DO 100 I = K + 1, NOUT
         STNHLD = STNHLD + 1
         STHOLD(STNHLD) = OUTLN(I)
  100 CONTINUE
      NOUT   = 0
      NFEED  = 0
      PDFRST = 1
      CLKLN  = 1
      CLKTEN = 0
      CLKLVL = 0
      RAWLST = .FALSE.
      RETURN
      END
C*********************************************************************
C*  FLSHLD -- PUT WHAT WAS PARKED (STHOLD) ON THE SCREEN AHEAD OF    *
C*            THIS TURN'S ANSWER, AS A GAME'S OWN SCREEN WHEN RAW.   *
C*            CHANGES STNHLD.                                        *
C*********************************************************************
      SUBROUTINE FLSHLD (RAW)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      LOGICAL RAW
      INTEGER I
C
      IF (STNHLD .LE. 0) RETURN
      CALL BLANK
      DO 100 I = 1, STNHLD
         IF (RAW) THEN
            CALL EMITRW (STHOLD(I))
         ELSE
            CALL EMIT (STHOLD(I))
         END IF
  100 CONTINUE
      STNHLD = 0
      RETURN
      END
C*********************************************************************
C*  TERMST -- .TRUE. FOR A STATUS THAT ENDS A GAME:  WIN, LOSS,      *
C*            DRAW, NO-WIN OR ERROR.                                 *
C*********************************************************************
      LOGICAL FUNCTION TERMST (S)
      CHARACTER S*(*)
C
      TERMST = S .EQ. 'WIN' .OR. S .EQ. 'LOSS' .OR. S .EQ. 'DRAW' .OR.
     *         S .EQ. 'NO-WIN' .OR. S .EQ. 'ERROR'
      RETURN
      END
