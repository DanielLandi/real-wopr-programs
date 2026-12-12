C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = MONITOR (MEMBER OF WOPR)                      *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. EXECUTIVE -- THE CONNECTION MONITOR  *
C*                                                                   *
C*  FUNCTION         = A LINE TYPED, AND WHAT IT IS FOR.  AT THE     *
C*                     FRONT DOOR ONLY THE BACK DOOR, A ROSTER LOGON *
C*                     AND THE FILM'S TWO PRE-LOGON WORDS GET        *
C*                     ANYWHERE;  PAST IT, THE RESERVED WORDS ALWAYS *
C*                     MEAN THE MONITOR, AND EVERYTHING ELSE GOES TO *
C*                     WHAT THE TERMINAL IS ATTACHED TO:  JOSHUA, A  *
C*                     GAME OR THE NORAD CONSOLE.  ATTACHING,        *
C*                     DETACHING, STARTING A GAME, AND THE CALL THAT *
C*                     ENDS A TURN ARE HERE TOO.                     *
C*                                                                   *
C*  ROUTINES         = THE LINE     TAKELN FRDOOR ANSWER RESERV      *
C*                                  LOGON GAMELN CONVRS              *
C*                     GAMES        NEWGAM QUITGM                    *
C*                     ANSWERS      SAYREJ BACKDR SAYCAT SAYINT      *
C*                                  SAYSTA                           *
C*                     ATTACHMENT   ATTACH DETACH ASK                *
C*                     THE CATALOG  GAMEIX MATCH RESOLV              *
C*                                                                   *
C*********************************************************************
C
C*********************************************************************
C*  TAKELN -- A LINE TYPED:  THE MONITOR'S DECISION.  CHANGES THE    *
C*            CONTINUATION (STPHAS, STPA1, STPA2, STNHLD) AND        *
C*            WHATEVER THE LINE LEADS TO.                            *
C*********************************************************************
      SUBROUTINE TAKELN
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      CHARACTER RAW*(LL), UP*(LL), KEY*(LL)
      LOGICAL RESERV
C
C  A NEW LINE FROM THE TERMINAL ABANDONS ANY CONTINUATION STILL RECORDED
C  IN THE COMMAREA.  ONE CAN BE LEFT THERE WHEN THE HOST COULD NOT REACH
C  THE PEER AT ALL -- A POOL WITH NOTHING FREE, A CORE THAT NEVER CAME
C  BACK -- AND THE ANSWER NEVER ARRIVED.  THE TURN IT BELONGED TO IS
C  OVER EITHER WAY, AND A STALE PHASE WOULD OTHERWISE BE RESUMED INTO BY
C  THE NEXT TURN'S REPLY.
C
      STPHAS = '-'
      STPA1  = '-'
      STPA2  = '-'
      STNHLD = 0
C
C  THE MONITOR'S OWN WORDS ARE READ FROM A COPY IN CAPITALS WITH EVERY
C  RUN OF BLANKS OR TABS MADE ONE BLANK:  LIST  GAMES IS LIST GAMES.
C  WHAT GOES ON TO A GAME OR TO JOSHUA IS THE LINE AS IT WAS TYPED.
C
      RAW = RQINPT
      CALL LJUST (RAW)
      UP = RAW
      CALL UPCASE (UP)
      CALL SQUEEZ (UP, KEY)
C
C  THE ENDING ASKED NOTHING, AND ANYTHING TYPED ANSWERS IT.
C
      IF (STENDG .NE. '-') THEN
         CALL CLOSNG
         RETURN
      END IF
      IF (STMODE .EQ. 'FRONT-DOOR') THEN
         CALL FRDOOR (RAW, KEY)
         RETURN
      END IF
C
C  RESERVED WORDS OUTRANK WHATEVER THE SESSION IS ATTACHED TO.
C
      IF (RESERV (RAW, KEY)) RETURN
      IF (STMODE .EQ. 'GAME') THEN
         CALL GAMELN (UP)
      ELSE IF (STMODE .EQ. 'NORAD-OPS') THEN
C
C  NORAD STAFF NOT KNOWING THE BACKDOOR IS THE PLOT.  ONE WHO DOES KNOW
C  IT TYPES THE WORD AND GETS JOSHUA, FROM THE CONSOLE, WHICH IS THE
C  FILM -- NOT A CONVENIENCE.
C
         IF (KEY .EQ. 'JOSHUA' .OR. KEY .EQ. 'LOGON JOSHUA') THEN
            CALL BACKDR
         ELSE
            CALL ASK ('norad', UP, 'NORAD', '-', '-')
         END IF
      ELSE
         CALL CONVRS (RAW)
      END IF
      RETURN
      END
C*********************************************************************
C*  FRDOOR -- THE FRONT DOOR.  NOTHING REACHES A PROGRAM UNTIL THE   *
C*            DOOR OPENS.  RAW IS THE LINE AS TYPED, KEY THE         *
C*            MONITOR'S COPY.                                        *
C*********************************************************************
      SUBROUTINE FRDOOR (RAW, KEY)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRFC.INC'
      INCLUDE 'WOPROU.INC'
      INCLUDE 'WOPRVO.INC'
      CHARACTER RAW*(*), KEY*(*)
      LOGICAL LOGON
C
C  THE FILM'S FRONT DOOR:  ONLY THE JOSHUA BACKDOOR, OR A ROSTER LOGON
C  ON A NORAD TERMINAL, GETS PAST IT.  RESERVED WORDS DO NOT WORK HERE
C  -- EXCEPT THE TWO THE FILM SHOWS DAVID USING BEFORE HE IS EVER
C  ADMITTED.  HE READS THE HELP GAMES DEFINITION AND THEN THE WHOLE
C  GAMES LIST WHILE STILL LOCKED OUT, AND THAT PRE-AUTH SCROLL IS HOW HE
C  FINDS FALKEN'S MAZE.
C
C  THE LOGON IS CHECKED FIRST SO A PENDING ACCESS-CODE PROMPT IS
C  ABANDONED -- NOT MATCHED AS THE CODE -- BEFORE THE BARE-JOSHUA BRANCH
C  FIRES.
C
      IF (LOGON (RAW, KEY)) RETURN
C
C  TWO LINES OF THE CONSOLE NEED NO LOGON, AND ONLY ON NORAD'S OWN
C  TERMINAL:  LIVE SYSTEMS, WHAT HANGS OFF THE MACHINE AND WHETHER IT IS
C  CONNECTED, AND RECONNECT, WHICH TAKES THE LAUNCH CODE ITSELF FOR ITS
C  AUTHORIZATION.  THE CONSOLE ANSWERS BOTH (NORAD TAKELN);  EVERY
C  OTHER DIRECTIVE KEEPS ITS LOGON AND ITS CLEARANCE.
C
      IF (FCSURF .EQ. 'norad-terminal' .AND. (KEY .EQ. 'LIVE SYSTEMS'
     *    .OR. KEY .EQ. 'RECONNECT' .OR. KEY(1:10) .EQ. 'RECONNECT '))
     *   THEN
         CALL ASK ('norad', KEY, 'NORAD', '-', '-')
      ELSE IF (KEY .EQ. 'JOSHUA' .OR. KEY .EQ. 'LOGON JOSHUA') THEN
         CALL BACKDR
      ELSE IF (KEY .EQ. 'LIST GAMES') THEN
         CALL SAYCAT
      ELSE IF (KEY .EQ. 'HELP GAMES') THEN
C
C  THE FILM ASKS AGAIN AFTER HELP LOGON AND DOES NOT AFTER HELP GAMES:
C  THE DEFINITION IS FOLLOWED BY A BARE CURSOR, TWO LINES DOWN, AND LIST
C  GAMES IS TYPED THERE.
C
         CALL EMIT (HGAME1)
         CALL EMIT (HGAME2)
         OUTTRL = 3
      ELSE IF (KEY .EQ. 'HELP' .OR. KEY(1:5) .EQ. 'HELP ') THEN
         CALL EMIT (NOHELP)
         OUTPRM = LOGPRM
      ELSE IF (KEY .EQ. ' ') THEN
C
C  RETURN ON ITS OWN IDENTIFIES NOBODY.  ASK AGAIN RATHER THAN HANG
C  UP ON A SLIP OF THE FINGER.
C
         OUTPRM = LOGPRM
      ELSE
         CALL SAYREJ
      END IF
      RETURN
      END
C*********************************************************************
C*  ANSWER -- THE LINE HAS JUST COME UP.  THE SYSTEM SPEAKS FIRST:   *
C*            A TERMINAL AT THE FRONT DOOR IS ASKED TO IDENTIFY      *
C*            ITSELF.  A LINE THAT COMES BACK UP ON A SESSION        *
C*            ALREADY PAST THE DOOR (A RESYNC) IS TOLD NOTHING --    *
C*            ASKING IT TO LOG ON AGAIN WOULD BE A LIE ABOUT WHERE   *
C*            IT IS.  CHANGES OUTPRM.                                *
C*********************************************************************
      SUBROUTINE ANSWER
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPROU.INC'
      INCLUDE 'WOPRVO.INC'
C
      IF (STMODE .EQ. 'FRONT-DOOR') OUTPRM = LOGPRM
      RETURN
      END
C*********************************************************************
C*  RESERV -- THE MONITOR'S COMMANDS.  .TRUE. WHEN THE LINE WAS ONE  *
C*            AND HAS BEEN ANSWERED;  .FALSE. HANDS IT, UNTOUCHED,   *
C*            TO THE ATTACHED PROGRAM.                               *
C*********************************************************************
      LOGICAL FUNCTION RESERV (RAW, KEY)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPRFC.INC'
      INCLUDE 'WOPRVO.INC'
      CHARACTER RAW*(*), KEY*(*)
      CHARACTER ARG*(LL), GID*(LL), SEL*(LL)
      INTEGER G, K, L, MATCH, GAMEIX, LENTRM
      LOGICAL LOGON
C
      RESERV = .TRUE.
      IF (LOGON (RAW, KEY)) RETURN
C
      IF (KEY .EQ. 'LIST GAMES') THEN
         CALL SAYCAT
         RETURN
      END IF
      IF (KEY .EQ. 'HELP GAMES') THEN
C
C  A DEFINITION, NOT A CATALOG:  IN THE FILM THEY ARE TWO DIFFERENT
C  ANSWERS, AND THE DOOR SERVES BOTH OF THEM.
C
         CALL EMIT (HGAME1)
         CALL EMIT (HGAME2)
         RETURN
      END IF
      IF (KEY(1:5) .EQ. 'LIST ') THEN
C
C  LIST <TITLE> IS THE ONE DOOR INTO A SLOT'S INTERPRETATIONS.  ANYTHING
C  NAMING NO SLOT FALLS THROUGH -- THE ATTACHED PROGRAM OWNS THE LINE,
C  EXACTLY AS BEFORE.
C
         ARG = KEY(6:)
         CALL LJUST (ARG)
         G = MATCH (ARG)
         IF (G .GT. 0) THEN
            IF (GMSTAT(G) .NE. 'IMPLEMENTED') THEN
               CALL EMIT (GMTITL(G))
               CALL EMIT (NOTIMP)
            ELSE
               CALL SAYINT (G)
            END IF
            RETURN
         END IF
      END IF
C
C  TIC-TAC-TOE ANSWERS HELP ITSELF:  THE GRID WITH ITS NINE POSITIONS
C  NUMBERED, THEN THE GAME WHERE IT WAS.  EVERY OTHER GAME STILL GETS
C  THE MONITOR'S ANSWER.
C
      IF (KEY .EQ. 'HELP' .AND. STMODE .EQ. 'GAME' .AND.
     *    STPROG .EQ. 'tictactoe') THEN
         RESERV = .FALSE.
         RETURN
      END IF
      IF (KEY .EQ. 'HELP' .OR. KEY(1:5) .EQ. 'HELP ') THEN
         CALL EMIT (NOHELP)
         RETURN
      END IF
      IF (KEY(1:4) .EQ. 'NEW ') THEN
C
C  THE OPERATOR CONSOLE IS OBSERVATIONAL (E11):  IT DISPLAYS A
C  SIMULATION, IT DOES NOT ATTACH TO ONE.  FALLING THROUGH GIVES THE
C  CONSOLE'S OWN REFUSAL RATHER THAN A SPECIAL CASE HERE.
C
         IF (STMODE .EQ. 'NORAD-OPS') THEN
            RESERV = .FALSE.
            RETURN
         END IF
C
C  THE WHOLE ARGUMENT MAY BE A TITLE (NEW GLOBAL THERMONUCLEAR WAR),
C  STARTED AS IT STANDS;  OTHERWISE THE FIRST WORD IS THE SLOT'S ID AND
C  THE REST PICKS AN INTERPRETATION.
C
         ARG = KEY(5:)
         CALL LJUST (ARG)
         G = MATCH (ARG)
         IF (G .GT. 0) THEN
            CALL NEWGAM (GMID(G), '-', .FALSE.)
            RETURN
         END IF
         L = LENTRM (ARG)
         K = 0
         IF (L .GT. 0) K = INDEX (ARG(1:L), ' ')
         IF (K .EQ. 0) THEN
            GID = ARG
            SEL = '-'
         ELSE
            GID = ARG(1:K-1)
            SEL = ARG(K+1:)
            CALL LJUST (SEL)
            IF (SEL .EQ. ' ') SEL = '-'
         END IF
         CALL LOCASE (GID)
C
C  A LINE THAT NAMES NO GAME, TYPED INTO ONE, IS THE GAME'S:  NEW YORK
C  AT THE WAR'S TARGET PROMPT IS A CITY, NOT NEW YORK.
C
         IF (GAMEIX (GID) .LE. 0 .AND. STMODE .EQ. 'GAME') THEN
            RESERV = .FALSE.
            RETURN
         END IF
         CALL NEWGAM (GID, SEL, .FALSE.)
         RETURN
      END IF
      IF (KEY .EQ. 'QUIT') THEN
         CALL QUITGM
         RETURN
      END IF
      IF (KEY .EQ. 'STATUS') THEN
         CALL SAYSTA
         RETURN
      END IF
      RESERV = .FALSE.
      RETURN
      END
C*********************************************************************
C*  LOGON -- THE ROSTER LOGON, FROM WHEREVER THE SESSION HAPPENS TO  *
C*           BE, AND THE ACCESS CODE THAT FOLLOWS IT.  .TRUE. WHEN   *
C*           THE LINE WAS EITHER AND HAS BEEN DEALT WITH.  CHANGES   *
C*           STPEND, AND ENDS THE TURN WITH A CALL TO THE ROSTER.    *
C*********************************************************************
      LOGICAL FUNCTION LOGON (RAW, KEY)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPRFC.INC'
      CHARACTER RAW*(*), KEY*(*)
      CHARACTER CALLSN*(LL), CODE*(LL), PAYLD*(LL)
      INTEGER L
C
C  A LOGON CHANGES WHAT THE TERMINAL IS ATTACHED TO, WHICH IS PRECISELY
C  WHAT MAKES A WORD RESERVED:  AN OPERATOR WHO TOOK THE BACKDOOR TO
C  PLAY MUST BE ABLE TO LOG BACK ON, AND A NORAD USER WHO TRIED JOSHUA
C  FIRST MUST BE ABLE TO REACH THE CONSOLE AT ALL.
C
      LOGON = .TRUE.
      IF (STPEND .NE. '-') THEN
         IF (KEY .EQ. 'JOSHUA' .OR. KEY .EQ. 'LOGON JOSHUA') THEN
C
C  THE BACKDOOR ABANDONS AN IN-FLIGHT OPERATOR LOGON WITH NO FAILURE
C  INCREMENT -- OTHERWISE THE NEXT LINE IS SWALLOWED AS A WRONG ACCESS
C  CODE AGAINST STALE STATE.
C
            STPEND = '-'
            LOGON = .FALSE.
            RETURN
         END IF
C
C  THE ACCESS CODE IS ARBITRARY TEXT:  CATCH IT BEFORE THE ATTACHED
C  PROGRAM DOES, OR A GAME EATS THE OPERATOR'S CODE.
C
         CODE = RAW
         CALL LJUST (CODE)
         CALL UPCASE (CODE)
         PAYLD = 'CODE '
         L = 5
         CALL APPTRM (PAYLD, L, STPEND)
         CALL APPEND (PAYLD, L, ' ')
         CALL APPTRM (PAYLD, L, CODE)
         CALL ASK ('roster', PAYLD, 'CODE', STPEND, '-')
         RETURN
      END IF
      IF (KEY .EQ. 'LOGON' .OR.
     *    (KEY(1:6) .EQ. 'LOGON ' .AND. KEY .NE. 'LOGON JOSHUA')) THEN
         IF (KEY(1:6) .EQ. 'LOGON ') THEN
            CALLSN = KEY(7:)
            CALL LJUST (CALLSN)
         ELSE
            CALLSN = ' '
         END IF
C
C  ONE REJECTION FOR EVERY FAILURE MODE -- NO ROSTER LEAKAGE, AND THE
C  HOME TERMINAL STAYS BYTE-IDENTICAL TO TODAY.
C
         IF (FCSURF .NE. 'norad-terminal' .OR. CALLSN .EQ. ' ' .OR.
     *       STFAIL .GE. LCKLIM) THEN
            CALL SAYREJ
            RETURN
         END IF
         PAYLD = 'HAS '
         L = 4
         CALL APPTRM (PAYLD, L, CALLSN)
         CALL ASK ('roster', PAYLD, 'HAS', CALLSN, '-')
         RETURN
      END IF
      LOGON = .FALSE.
      RETURN
      END
C*********************************************************************
C*  GAMELN -- A LINE FOR THE ATTACHED GAME, UP BEING THE LINE IN     *
C*            CAPITALS.  EVERYTHING TYPED IS THE GAME'S, INCLUDING   *
C*            LINES JOSHUA WOULD RECOGNISE.  ROUTING IS BY           *
C*            ATTACHMENT, NOT BY INSPECTING THE LINE, WHICH IS WHY   *
C*            NO GAME DECLARES A MOVE PATTERN.                       *
C*********************************************************************
      SUBROUTINE GAMELN (UP)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPRFC.INC'
      INCLUDE 'WOPRVO.INC'
      CHARACTER UP*(*)
      CHARACTER PAYLD*(LL)
      INTEGER L
      LOGICAL ENDVRD
C
      IF (.NOT. FCHROW .OR. FCRWID .NE. STPROG) THEN
C
C  THE ROW VANISHED OR CHANGED UNDER US (A HUB TICK, ANOTHER SURFACE).
C  DETACH RATHER THAN MOVE A GAME WE ARE NOT ON -- BUT FIRST SAY WHAT
C  BECAME OF IT, WHEN THE FACTS STILL SAY (REAL-WOPR#209).  ORDER
C  MATTERS:  DETACH CLEARS STPROG, WHICH IS WHAT ENDVRD MATCHES THE
C  ENDED ROW AGAINST.
C
         IF (.NOT. ENDVRD ()) CALL EMIT (NOGAME)
         CALL DETACH
         RETURN
      END IF
      IF (UP .EQ. ' ') THEN
C
C  A BARE ENTER IS NOT A MOVE, SO IT MUST NOT BE REFUSED LIKE ONE:  MOVE
C  WITH AN EMPTY INPUT FAILS AS AN INVALID MOVE, AND QUERY READS THE
C  BOARD BACK WITHOUT ASKING ANYTHING.
C
         CALL ASK (STPROG, 'QUERY', 'QUERY', STPROG, '-')
         RETURN
      END IF
      PAYLD = 'MOVE '
      L = 5
      CALL APPTRM (PAYLD, L, UP)
      CALL ASK (STPROG, PAYLD, 'MOVE1', STPROG, '-')
      RETURN
      END
C*********************************************************************
C*  CONVRS -- A LINE FOR JOSHUA, AS TYPED.  CHANGES STTURN.          *
C*********************************************************************
      SUBROUTINE CONVRS (RAW)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      CHARACTER RAW*(*)
      CHARACTER PAYLD*(LL)
      INTEGER L
C
      STTURN = STTURN + 1
      PAYLD = 'CHAT '
      L = 5
      CALL APPTRM (PAYLD, L, RAW)
      CALL ASK ('joshua', PAYLD, 'CHAT', '-', '-')
      RETURN
      END
C*********************************************************************
C*  NEWGAM -- START GAME GID, IN THE INTERPRETATION SEL PICKS (- FOR *
C*            THE CORE ONE), OR SAY WHY NOT.  HELD IS .TRUE. WHEN    *
C*            JOSHUA ASKED FOR THE GAME AND WHAT HE SAID IS HELD:    *
C*            IT IS PUT ON THE SCREEN BEFORE A REFUSAL, AND THE      *
C*            CONTINUATION IS CHATNEW, NOT NEWGAME.                  *
C*********************************************************************
      SUBROUTINE NEWGAM (GID, SEL, HELD)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRFC.INC'
      INCLUDE 'WOPRVO.INC'
      CHARACTER GID*(*), SEL*(*)
      LOGICAL HELD
      CHARACTER PIN*(LL), LINE*(LL), PAYLD*(LL)
      INTEGER G, L, GAMEIX
C
      G = GAMEIX (GID)
      IF (G .LE. 0) THEN
         IF (HELD) CALL FLSHLD (.FALSE.)
         CALL BLANK
         PIN = GID
         CALL UPCASE (PIN)
         LINE = UNKGAM
         L = LEN (UNKGAM)
         CALL APPTRM (LINE, L, PIN)
         CALL EMIT (LINE)
         RETURN
      END IF
      IF (GMSTAT(G) .NE. 'IMPLEMENTED') THEN
         IF (HELD) CALL FLSHLD (.FALSE.)
         CALL BLANK
         CALL EMIT (GMTITL(G))
         CALL EMIT (NOTIMP)
         RETURN
      END IF
C
C  A BARE START IS ALWAYS THE CORE INTERPRETATION;  A SELECTOR -- THE
C  NUMBER, NAME, OR AUTHOR LIST <TITLE> PRINTED -- PICKS ANOTHER.
C
      IF (SEL .EQ. '-') THEN
         PIN = 'core'
      ELSE
         CALL RESOLV (GID, SEL, PIN)
         IF (PIN .EQ. '-') THEN
            IF (HELD) CALL FLSHLD (.FALSE.)
            CALL BLANK
            LINE = UNKINT
            L = LEN (UNKINT)
            CALL APPTRM (LINE, L, SEL)
            CALL EMIT (LINE)
            RETURN
         END IF
      END IF
      PAYLD = 'NEW '
      L = 4
      CALL APPTRM (PAYLD, L, PIN)
      IF (HELD) THEN
         CALL ASK (GID, PAYLD, 'CHATNEW', GID, PIN)
      ELSE
         CALL ASK (GID, PAYLD, 'NEWGAME', GID, PIN)
      END IF
      RETURN
      END
C*********************************************************************
C*  QUITGM -- QUIT:  ASK THE ROOM'S GAME TO END, OR SAY THERE IS     *
C*            NONE.                                                  *
C*********************************************************************
      SUBROUTINE QUITGM
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRFC.INC'
      INCLUDE 'WOPRVO.INC'
      LOGICAL ENDVRD
C
      IF (.NOT. FCHROW) THEN
C
C  QUIT IS THE SAME MOMENT AS ANY OTHER LINE FOR A WAR THAT HAS ALREADY
C  ENDED:  SAY WHAT HAPPENED TO IT, THEN LET GO.
C
         IF (ENDVRD ()) THEN
            CALL DETACH
         ELSE
            CALL EMIT (NOGAME)
         END IF
         RETURN
      END IF
      CALL ASK (FCRWID, 'QUIT', 'QUIT', FCRWID, '-')
      RETURN
      END
C*********************************************************************
C*  SAYREJ -- IDENTIFICATION NOT RECOGNIZED, AND THEN THE FILM DOES  *
C*            WHAT THE SECOND LINE SAYS:  THE CONNECTION IS          *
C*            TERMINATED.  A DIALLED LINE IS DROPPED.  NORAD'S OWN   *
C*            CONSOLE IS ON A LEASED CIRCUIT THAT HAS NO CARRIER TO  *
C*            LOSE, SO THERE THE OPERATOR IS SIMPLY ASKED AGAIN.     *
C*            CHANGES OUTPRM OR OUTDRP.                              *
C*********************************************************************
      SUBROUTINE SAYREJ
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPRFC.INC'
      INCLUDE 'WOPROU.INC'
      INCLUDE 'WOPRVO.INC'
C
      CALL BLANK
      CALL EMIT (REJCT1)
      CALL EMIT (REJCT2)
      IF (FCSURF .EQ. 'norad-terminal') THEN
         IF (STMODE .EQ. 'FRONT-DOOR') OUTPRM = LOGPRM
      ELSE
         OUTDRP = .TRUE.
      END IF
      RETURN
      END
C*********************************************************************
C*  BACKDR -- THE BACK DOOR OPENS:  THE TERMINAL IS JOSHUA'S, AND    *
C*            THE SESSION IS AUTHENTICATED (STBACK).  CHANGES        *
C*            STMODE, STPRNT, STPROG, STBACK, AND EMPTIES THE ANSWER *
C*            SO FAR.                                                *
C*********************************************************************
      SUBROUTINE BACKDR
      INCLUDE 'S1EIB.INC'
      INCLUDE 'S1CTL.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPROU.INC'
      INCLUDE 'WOPRVO.INC'
      CHARACTER LINE*(LL)
C
      STMODE = 'JOSHUA'
      STPRNT = 'JOSHUA'
      STPROG = '-'
      STBACK = 1
C
C  THE SCREEN IS WIPED BEFORE HE SPEAKS:  WHATEVER THE CALLER TYPED AT
C  THE DOOR IS GONE, AND THE GREETING STANDS ALONE AT THE TOP.
C
      NOUT = 0
      LINE = FF//GREET
      CALL EMIT (LINE)
      RETURN
      END
C*********************************************************************
C*  SAYCAT -- THE FILM'S RECITATION OF THE GAMES, ENDING ON GLOBAL   *
C*            THERMONUCLEAR WAR AFTER A BLANK LINE.  UNLISTED SLOTS  *
C*            STAY STARTABLE BUT UNRECITED;  THE HOST MARKS WHICH IS *
C*            WHICH, SO THE RECITATION ORDER LIVES IN ONE PLACE.     *
C*********************************************************************
      SUBROUTINE SAYCAT
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRFC.INC'
      INTEGER I
C
      DO 100 I = 1, NGAME
         IF (GMFLAG(I) .EQ. 'RECITED') CALL SAYTTL (I)
  100 CONTINUE
      DO 200 I = 1, NGAME
         IF (GMFLAG(I) .EQ. 'TRAILING') THEN
            CALL EMIT (' ')
            CALL SAYTTL (I)
         END IF
  200 CONTINUE
      RETURN
      END
C*********************************************************************
C*  SAYTTL -- ONE LINE OF THE RECITATION:  SLOT G'S TITLE, MARKED    *
C*            N/A WHEN NOBODY HAS BUILT IT.  THE FILM'S LIST HAS NO  *
C*            MARKS;  THE OWNER ADDED THEM (2026-12-10) SO A VISITOR *
C*            KNOWS WHICH TITLES WILL ANSWER.  THE MARK FOLLOWS THE  *
C*            HOST'S STATE FOR THE SLOT, SO A GAME BUILT LOSES IT.   *
C*********************************************************************
      SUBROUTINE SAYTTL (G)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRFC.INC'
      INCLUDE 'WOPRVO.INC'
      INTEGER G, L, LENTRM
      CHARACTER LINE*(LL)
C
      LINE = GMTITL(G)
      IF (GMSTAT(G) .NE. 'IMPLEMENTED') THEN
         L = LENTRM (LINE)
         CALL APPEND (LINE, L, NAMARK)
      END IF
      CALL EMIT (LINE)
      RETURN
      END
C*********************************************************************
C*  SAYINT -- LIST <TITLE>:  SLOT G'S TITLE AND ITS INTERPRETATIONS, *
C*            NUMBERED, EACH WITH ITS AUTHOR WHEN THAT IS NOT ITS    *
C*            NAME.  A FLAT SLOT BEHAVES AS A SINGLE CORE            *
C*            INTERPRETATION.                                        *
C*********************************************************************
      SUBROUTINE SAYINT (G)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRFC.INC'
      INCLUDE 'WOPRVO.INC'
      INTEGER G, I, N, L, LENTRM
      CHARACTER LABEL*(LL), AUTHOR*(LL), LINE*(LL)
C
      CALL EMIT (GMTITL(G))
      N = 0
      DO 100 I = 1, NINTRP
         IF (INGAME(I) .NE. GMID(G)) GO TO 100
         N = N + 1
         LABEL = INNAME(I)
         CALL UPCASE (LABEL)
         AUTHOR = INAUTH(I)
         CALL UPCASE (AUTHOR)
         IF (AUTHOR .NE. LABEL) THEN
            L = LENTRM (LABEL)
            CALL APPEND (LABEL, L, INTSEP)
            CALL APPTRM (LABEL, L, AUTHOR)
         END IF
         LINE = ' '
         L = 0
         CALL APPINT (LINE, L, N)
         CALL APPEND (LINE, L, '. ')
         CALL APPTRM (LINE, L, LABEL)
         CALL EMIT (LINE)
  100 CONTINUE
      IF (N .EQ. 0) CALL EMIT (CORE1)
      RETURN
      END
C*********************************************************************
C*  SAYSTA -- STATUS:  THE ROOM'S SIMULATION AND ITS TURN, OR IDLE,  *
C*            AND DEFCON.                                            *
C*********************************************************************
      SUBROUTINE SAYSTA
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRFC.INC'
      INCLUDE 'WOPRVO.INC'
      CHARACTER GID*(LL), LINE*(LL)
      INTEGER L
C
      IF (FCHROW) THEN
         GID = FCRWID
         CALL UPCASE (GID)
         LINE = SIMULN
         L = LEN (SIMULN)
         CALL APPTRM (LINE, L, GID)
         CALL APPEND (LINE, L, SIMTRN)
         CALL APPINT (LINE, L, FCRWTN)
         CALL EMIT (LINE)
      ELSE
         CALL EMIT (SIMIDL)
      END IF
      LINE = DEFCN
      L = LEN (DEFCN)
      CALL APPINT (LINE, L, FCDEFC)
      CALL EMIT (LINE)
      RETURN
      END
C*********************************************************************
C*  ATTACH -- ATTACH THE TERMINAL TO GAME GID.  CHANGES STPRNT,      *
C*            STMODE AND STPROG, AND FORGETS A WAR THAT IS NOT THIS  *
C*            ONE.                                                   *
C*********************************************************************
      SUBROUTINE ATTACH (GID)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      CHARACTER GID*(*)
C
C  RE-ATTACHING FROM WITHIN A GAME KEEPS THE PARENT;  ATTACHING FROM
C  ANYWHERE ELSE MAKES THAT MODE THE PARENT.  A DIFFERENT GAME IS A
C  DIFFERENT WAR:  NOTHING HELD FROM THE LAST ONE'S QUIET TICKS BELONGS
C  ON ITS SCREEN.
C
      IF (STMODE .NE. 'GAME') STPRNT = STMODE
      IF (GID .NE. STPROG) CALL FORGET
      STMODE = 'GAME'
      STPROG = GID
      RETURN
      END
C*********************************************************************
C*  DETACH -- RETURN TO WHATEVER ATTACHED THE PROGRAM.  CHANGES      *
C*            STMODE AND STPROG, AND FORGETS THE WAR.                *
C*********************************************************************
      SUBROUTINE DETACH
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
C
C  THE PARENT IS CARRIED THROUGH, NOT DROPPED:  W.O.P.R. ANSWERS A
C  LOSING MOVE INSIDE THE SAME TURN, AND A SECOND DETACH THAT RE-DERIVED
C  THE PARENT FROM A DEFAULT WOULD STRAND A NORAD OPERATOR IN JOSHUA --
C  THE ONE PLACE THE FILM SAYS THEY MUST NEVER END UP.  HOWEVER THE GAME
C  ENDED -- QUIT, A MOVE, A TICK, THE ROOM -- ITS HELD CLOCK AND WHAT
C  LANDED GO WITH IT, OR THE NEXT WAR'S FIRST REPORT WOULD PRINT THEM.
C
      STMODE = STPRNT
      STPROG = '-'
      CALL FORGET
      RETURN
      END
C*********************************************************************
C*  ASK -- END THIS TURN WITH A QUESTION:  PAYLD FOR PEER, TO BE     *
C*         RESUMED AT PHASE WITH ARGUMENTS A1 AND A2 WHEN THE REPLY  *
C*         COMES.  CHANGES CALLPR, NCALLP, CALLPY, STPHAS, STPA1 AND *
C*         STPA2, SO NONE OF THOSE MAY BE PASSED TO IT.              *
C*********************************************************************
      SUBROUTINE ASK (PEER, PAYLD, PHASE, A1, A2)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPROU.INC'
      CHARACTER PEER*(*), PAYLD*(*), PHASE*(*), A1*(*), A2*(*)
C
      CALLPR = PEER
      NCALLP = 1
      CALLPY(1) = PAYLD
      STPHAS = PHASE
      STPA1  = A1
      STPA2  = A2
      RETURN
      END
C*********************************************************************
C*  GAMEIX -- THE CATALOG SLOT OF GAME GID, OR 0.                    *
C*********************************************************************
      INTEGER FUNCTION GAMEIX (GID)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRFC.INC'
      CHARACTER GID*(*)
      INTEGER I
C
      DO 100 I = 1, NGAME
         IF (GMID(I) .EQ. GID) THEN
            GAMEIX = I
            RETURN
         END IF
  100 CONTINUE
      GAMEIX = 0
      RETURN
      END
C*********************************************************************
C*  MATCH -- THE SLOT A LIST <TITLE> OR NEW <TITLE> ARGUMENT NAMES,  *
C*           THE WHOLE OF IT, BY ID OR EXACT TITLE, EITHER CASE;  0  *
C*           FOR NONE.  (NEW <ID> <SELECTOR> IS READ WORD BY WORD IN *
C*           RESERV.)                                                *
C*********************************************************************
      INTEGER FUNCTION MATCH (ARG)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRFC.INC'
      CHARACTER ARG*(*)
      CHARACTER A*(LL), ID*(LL)
      INTEGER I, GAMEIX
C
      A = ARG
      CALL UPCASE (A)
      CALL LJUST (A)
      ID = A
      CALL LOCASE (ID)
      MATCH = GAMEIX (ID)
      IF (MATCH .GT. 0) RETURN
      DO 100 I = 1, NGAME
         IF (GMTITL(I) .EQ. A) THEN
            MATCH = I
            RETURN
         END IF
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  RESOLV -- THE INTERPRETATION OF GAME GID THAT SELECTOR SEL NAMES *
C*            -- ITS NUMBER IN LIST <TITLE>, ITS NAME OR ITS AUTHOR, *
C*            EITHER CASE -- IN PIN;  - WHEN IT NAMES NONE.  A GAME  *
C*            WITH NO INTERPRETATIONS HAS ONE, CORE.                 *
C*********************************************************************
      SUBROUTINE RESOLV (GID, SEL, PIN)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRFC.INC'
      CHARACTER GID*(*), SEL*(*), PIN*(*)
      CHARACTER S*(LL), NAME*(LL), AUTHOR*(LL)
      INTEGER I, N, WANT
      LOGICAL OK, ISDIG
C
      PIN = '-'
      S = SEL
      CALL UPCASE (S)
      CALL LJUST (S)
      N = 0
      DO 100 I = 1, NINTRP
         IF (INGAME(I) .EQ. GID) N = N + 1
  100 CONTINUE
      IF (ISDIG (S)) THEN
C
C  A NUMBER TOO LARGE FOR A FULLWORD IS NO INTERPRETATION'S (GETINT
C  GIVES 0).
C
         CALL GETINT (S, WANT, OK)
         IF (N .EQ. 0) THEN
            IF (WANT .EQ. 1) PIN = 'core'
            RETURN
         END IF
         IF (WANT .LT. 1 .OR. WANT .GT. N) RETURN
         N = 0
         DO 200 I = 1, NINTRP
            IF (INGAME(I) .NE. GID) GO TO 200
            N = N + 1
            IF (N .EQ. WANT) THEN
               PIN = INNAME(I)
               RETURN
            END IF
  200    CONTINUE
         RETURN
      END IF
      IF (N .EQ. 0) THEN
         IF (S .EQ. 'CORE') PIN = 'core'
         RETURN
      END IF
      DO 300 I = 1, NINTRP
         IF (INGAME(I) .NE. GID) GO TO 300
         NAME = INNAME(I)
         CALL UPCASE (NAME)
         AUTHOR = INAUTH(I)
         CALL UPCASE (AUTHOR)
         IF (S .EQ. NAME .OR. S .EQ. AUTHOR) THEN
            PIN = INNAME(I)
            RETURN
         END IF
  300 CONTINUE
      RETURN
      END
