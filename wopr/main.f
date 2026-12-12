C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = WOPR                                          *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. -- WAR OPERATION PLAN RESPONSE.  THE *
C*                     EXECUTIVE.                                    *
C*                                                                   *
C*  FUNCTION         = THE PROGRAM THAT OWNS A TERMINAL SESSION AND  *
C*                     DECIDES WHAT THE TERMINAL IS ATTACHED TO.  IT *
C*                     IS A CONNECTION MONITOR, NOT A PER-LINE       *
C*                     CLASSIFIER:  A SESSION IS ATTACHED TO EXACTLY *
C*                     ONE PROGRAM AT A TIME AND EVERYTHING TYPED    *
C*                     GOES TO THAT PROGRAM, EXCEPT FOR A SMALL SET  *
C*                     OF RESERVED WORDS THAT ALWAYS MEAN THE        *
C*                     MONITOR.                                      *
C*                     FALKEN WROTE THE GAMES IN FORTRAN, SO THE     *
C*                     MACHINE THAT RUNS THEM IS FORTRAN TOO:  ONE   *
C*                     AUTHOR, ONE LANGUAGE.                         *
C*                                                                   *
C*  SYSTEM/1         = ONE REQUEST FRAME IN, ONE RESPONSE FRAME OUT, *
C*                     NO STATE KEPT BETWEEN CALLS:  THE STATE       *
C*                     TRAVELS IN THE STATE BLOCK, WHICH IS THIS     *
C*                     PROGRAM'S COMMAREA (WOPRCA).  ANYTHING THE    *
C*                     EXECUTIVE CANNOT KNOW FOR ITSELF -- THE       *
C*                     CATALOG, THE STORED GAME ROW, DEFCON, THE     *
C*                     SURFACE -- ARRIVES IN A FACTS BLOCK EVERY     *
C*                     TURN (WOPRFC), BECAUSE ALL OF IT IS MUTABLE   *
C*                     BEHIND THE EXECUTIVE'S BACK.  IT REACHES THE  *
C*                     GAMES AND THE DIALOGUE PROCESSOR BY ENDING A  *
C*                     TURN WITH A CALL AND BEING RESUMED WITH THE   *
C*                     REPLY.  A MOVE IS TWO CALLS:  THE HUMAN'S,    *
C*                     THEN W.O.P.R.'S OWN.  SYS1LIB READS AND       *
C*                     WRITES THE FRAMES.                            *
C*                                                                   *
C*  INPUT            = UNIT 5.  SYSTEM/1 WOPR INPUT|CONNECT|TICK     *
C*                     STATE <N> ...           THE COMMAREA          *
C*                     INPUT <LINE>            WHAT WAS TYPED        *
C*                     FACTS <N> ...                                 *
C*                     REPLY <PEER> <STATUS> <N> ...   (OPTIONAL)    *
C*                     END                                           *
C*                     INPUT IS A LINE TYPED (TAKELN).  CONNECT:     *
C*                     THE LINE HAS JUST COME UP (ANSWER).  TICK:    *
C*                     THE HOST'S CLOCK (TICK).  WITH A REPLY,       *
C*                     WHATEVER THE VERB, THE TURN IS RESUMED WHERE  *
C*                     ITS CALL LEFT IT (RESUME).                    *
C*                                                                   *
C*  OUTPUT           = UNIT 6.  SYSTEM/1 WOPR OK                     *
C*                     STATE <N> ...                                 *
C*                     DISPLAY <N> ...                               *
C*                     FEED <N> ...                    (OPTIONAL)    *
C*                     CALL <PEER> <N> ...             (OPTIONAL)    *
C*                     PROMPT <TEXT> [NOECHO]          (OPTIONAL)    *
C*                     LINE UP|DROP                                  *
C*                     END                                           *
C*                                                                   *
C*  THE SCREEN       = THE TERMINAL IS ONE STREAM WITH ONE CURSOR:   *
C*                     IT SHOWS WHAT THIS PROGRAM PRINTED AND LEAVES *
C*                     THE CURSOR WHERE THE PRINTING STOPPED.  SO    *
C*                     THE LAYOUT OF A TURN IS DECIDED HERE AND      *
C*                     NOWHERE ELSE.  A DISPLAY WHOSE LAST LINE IS   *
C*                     BLANK LEAVES THE CURSOR AT THE START OF THAT  *
C*                     LINE;  A PROMPT IS ONE MORE LINE, AND THE     *
C*                     CURSOR WAITS AFTER IT (LOGON:  HELP LOGON).   *
C*                     W.O.P.R. SKIPS A LINE BEFORE IT ANSWERS --    *
C*                     TWO IN CONVERSATION -- AND ONE AFTER, WHICH   *
C*                     IS HOW THE FILM'S SCREEN IS SPACED (WRRESP).  *
C*                     A GAME'S OWN DISPLAY GOES OUT EXACTLY AS THE  *
C*                     GAME WROTE IT.  A FORM FEED CLEARS THE TUBE.  *
C*                     THERE ARE NO MODE TAGS AND NO USAGE HINTS:    *
C*                     THE FILM SHOWS NONE.                          *
C*                                                                   *
C*  THE ENDING       = A GAME THAT REACHES NO-WIN ON THE FILM'S      *
C*                     TERMS (TIC-TAC-TOE PLAYED WITH ZERO PLAYERS,  *
C*                     OR GLOBAL THERMONUCLEAR WAR RUN TO THE END)   *
C*                     IS FOLLOWED BY THE LAUNCH CODE FOUND, A DARK  *
C*                     SECOND, THE SCENARIO SWEEP, WINNER:  NONE, A  *
C*                     DARK SCREEN AND GREETINGS PROFESSOR FALKEN.   *
C*                     A WAR ON A VISIT THAT HAS NOT YET SEEN        *
C*                     TIC-TAC-TOE (THE FACT PLAYED TICTACTOE) IS    *
C*                     FIRST FOLLOWED BY TIC-TAC-TOE PLAYED BY       *
C*                     NOBODY, TWO MORE CALLS IN THE SAME TURN, AND  *
C*                     THE ENDING THEN FOLLOWS THAT GAME.            *
C*                     THEN THE MONITOR WAITS;  WHATEVER IS TYPED    *
C*                     NEXT -- HELLO, ANYTHING, A BARE RETURN -- IS  *
C*                     ANSWERED WITH A STRANGE GAME. AND THE CHESS   *
C*                     CODA.  THE SWEEP IS ANIMATED (PACK.MD):       *
C*                     FRAMES PUT DOWN AT ONCE AND HELD WITH SYN,    *
C*                     THE HOLDS SHRINKING.  THE FEED BLOCK SAYS     *
C*                     WHAT IS ON THE SCREEN AFTER HOW MANY          *
C*                     CHARACTER TIMES (AT <N> ...), SO THE NORAD    *
C*                     WALL CAN PLAY THE SAME SCENE IN STEP.  EVERY  *
C*                     STRATEGY OF THE SWEEP IS PLAYED OUT BEFORE    *
C*                     ITS ROW IS PRINTED (PLAYWR):  THAT IS WHERE   *
C*                     ITS NONE COMES FROM, AND THE FLIGHTS OF THE   *
C*                     FIRST ROWS, THE ONES SLOW ENOUGH TO WATCH, GO *
C*                     TO THE WALL IN THE FEED.                      *
C*                                                                   *
C*  THE WAR RUNS ON  = ONCE THE STRIKE IS AWAY A WAR DOES NOT WAIT   *
C*                     FOR THE PLAYER.  THIS PROGRAM KEEPS NO TIME   *
C*                     (NONE OF THE PROGRAMS DOES):  THE HOST'S      *
C*                     CLOCK SENDS TICK, AND THE WAR THE TERMINAL IS *
C*                     ATTACHED TO MOVES ONE ENGINE TICK.  EVERY     *
C*                     THIRD TICK -- AS FAR AS A TYPED LINE LETS IT  *
C*                     RUN -- THE GAME'S SCREEN GOES UP:  THE STRIKE *
C*                     PICTURE AS IT STANDS, PUT DOWN AT ONCE OVER   *
C*                     THE LAST ONE, WITH THE CLOCK AND WHAT LANDED  *
C*                     IN BETWEEN ON ITS WAR'S ROW.  THE TICK THAT   *
C*                     ENDS THE WAR IS FOLLOWED BY THE ENDING, AS A  *
C*                     TYPED LINE'S WOULD BE.  A TICK WITH NOTHING   *
C*                     TO MOVE SAYS NOTHING.                         *
C*                                                                   *
C*  PERIOD           = FORTRAN 77 AS VS FORTRAN TOOK IT, WITH        *
C*                     INCLUDE.  NO LIBRARY BUT SYS1LIB AND CHRLIB,  *
C*                     NO CLOCK, NO FILES.  THE SOURCE IS SIX        *
C*                     MEMBERS BY FUNCTION, AND THE TABLES ARE DATA  *
C*                     IN A BLOCK DATA UNIT.                         *
C*                                                                   *
C*  EXIT, NORMAL     = THE END OF THE PROGRAM, RETURN CODE 0         *
C*  EXIT, ERROR      = STOP 1, AFTER A PROTOCOL-ERROR FRAME (S1FAIL  *
C*                     IN SYS1LIB):  A FRAME THE EXECUTIVE CANNOT    *
C*                     READ, OR A REPLY SHORTER THAN ITS ANSWER IS   *
C*                     MADE OF.  ITS OWN REASONS:  CATALOG TOO       *
C*                     LARGE, TOO MANY INTERPRETATIONS, SHORT IMPACT *
C*                     BLOCK, SHORT HOLD BLOCK, REPLY WITH NO        *
C*                     CONTINUATION, SHORT REPLY, DISPLAY OUT OF     *
C*                     RANGE.                                        *
C*                                                                   *
C*  COPY MEMBERS     = S1EIB    THE REQUEST AS READ (SYS1LIB)        *
C*                     S1CTL    THE SCREEN CONTROLS (SYS1LIB)        *
C*                     WOPRLM   THE LIMITS                           *
C*                     WOPRRQ   THE STATE AND REPLY LINES            *
C*                     WOPRCA   THE COMMAREA                         *
C*                     WOPRFC   THE FACTS                            *
C*                     WOPROU   THE RESPONSE AS IT IS MADE           *
C*                     WOPRVO   EVERY LINE W.O.P.R. SAYS             *
C*                     WOPRTB   THE TABLES, DECLARED                 *
C*                     WOPRWR   A STRATEGY'S WAR, AS IT IS PLAYED    *
C*                     SCENARIO THE STRATEGY TABLE (IN WOPRTB)       *
C*                     THEATRES THE THEATRE TABLE  (IN WOPRTB)       *
C*                                                                   *
C*  ROUTINES         = MAIN.F     THE TURN AND THE REQUEST           *
C*                       WOPR RDREQ CAINIT CAREAD FCINIT FCLINE      *
C*                       WOPRTB (BLOCK DATA)                         *
C*                     MONITOR.F  A LINE TYPED:  THE DOOR, THE       *
C*                                RESERVED WORDS, ATTACHMENT         *
C*                       TAKELN FRDOOR ANSWER RESERV LOGON GAMELN    *
C*                       CONVRS NEWGAM QUITGM SAYREJ BACKDR SAYCAT   *
C*                       SAYINT SAYSTA ATTACH DETACH ASK GAMEIX      *
C*                       MATCH RESOLV                                *
C*                     RESUME.F   A CALL ANSWERED                    *
C*                       RESUME RSMHAS RSMCOD RSMNEW RSMMOV RSMTTN   *
C*                       RSMTTM RSMQRY RSMQUT RSMCHT RSMNRD COREFL   *
C*                       PAYDSP NEEDLN EMITPD HOLDPD HOLDOU FLSHLD   *
C*                       TERMST                                      *
C*                     CLOCK.F    THE WAR THAT RUNS ON;  THE LINE    *
C*                                CLOCK THAT TIMES THE FEED          *
C*                       TICK RSMTCK REPORT MRGIMP HLDIMP ENDVRD     *
C*                       RUNSON FORGET CLKUPT PASSFD                 *
C*                     ENDING.F   THE FILM'S ENDING                  *
C*                       ENDSFM TTTFST WARHLD WAREND RUNEND PLAYWR   *
C*                       XCHNG FIRE NXTPLC RUINED FDFLTS DEGREE      *
C*                       CLOSNG HOLDS FDHERE                         *
C*                     SCREEN.F   WHAT GOES ON THE TUBE, AND THE     *
C*                                RESPONSE WRITTEN                   *
C*                       OUTINI EMIT EMITRW BLANK CLEARS WRRESP      *
C*                       WRSTAT                                      *
C*                     SYS1LIB    S1INIT S1HDR S1STAT S1BODY S1FLD   *
C*                                S1OK S1NUM S1KEY S1DISP S1AT       *
C*                                S1CALL S1PRMT S1LINE S1END S1FAIL  *
C*                                WORD REST LJUST LOCASE SQUEEZ      *
C*                                UNDERL ISDIG ISBLNK ISALNM GETINT  *
C*                                TOINT APPEND APPTRM APPINT         *
C*                     CHRLIB     LENTRM UPCASE ITOA                 *
C*                                                                   *
C*********************************************************************
      PROGRAM WOPR
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
      INCLUDE 'WOPROU.INC'
      EXTERNAL WOPRTB
C
      CALL S1INIT ('wopr')
      CALL CAINIT
      CALL FCINIT
      CALL OUTINI
      CALL RDREQ
      MODEIN = STMODE
C
C  THE TURN.  A REPLY RESUMES THE TURN ITS CALL LEFT, WHATEVER THE
C  VERB;  OTHERWISE THE LINE HAS COME UP, THE CLOCK HAS TICKED, OR A
C  LINE HAS BEEN TYPED.
C
      IF (RQHASR) THEN
         CALL RESUME
      ELSE IF (RQVERB .EQ. 'CONNECT') THEN
         CALL ANSWER
      ELSE IF (RQVERB .EQ. 'TICK') THEN
         CALL TICK
      ELSE
         CALL TAKELN
      END IF
C
      CALL WRRESP
      END
C*********************************************************************
C*  RDREQ -- READ THE REQUEST:  THE HEADER, THE STATE BLOCK INTO THE *
C*           COMMAREA, AND THE REST -- THE LINE TYPED, THE FACTS     *
C*           (FCLINE), THE REPLY -- TO END.                          *
C*********************************************************************
      SUBROUTINE RDREQ
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      EXTERNAL FCLINE
      INTEGER N
C
      CALL S1HDR
      CALL S1STAT (STLINE, MAXST, N)
      CALL CAREAD (N)
      CALL S1BODY (FCLINE, MAXFC, RPLINE, MAXRP)
      RETURN
      END
C*********************************************************************
C*  CAINIT -- THE COMMAREA OF A SESSION THAT HAS JUST COME UP:  THE  *
C*            FRONT DOOR, NOTHING PENDING, NOTHING HELD.             *
C*********************************************************************
      SUBROUTINE CAINIT
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRCA.INC'
C
      STMODE = 'FRONT-DOOR'
      STPROG = '-'
      STPRNT = 'JOSHUA'
      STBACK = 0
      STPEND = '-'
      STFAIL = 0
      STTURN = 0
      STPHAS = '-'
      STPA1  = '-'
      STPA2  = '-'
      STNHLD = 0
      STENDG = '-'
      STTICK = 0
      STNIMP = 0
      RETURN
      END
C*********************************************************************
C*  CAREAD -- READ THE N STATE LINES INTO THE COMMAREA, A LINE AT A  *
C*            TIME BY ITS FIRST WORD.  A LINE IT DOES NOT KNOW IS    *
C*            READ PAST;  A KEY THAT COMES TWICE IS TAKEN THE SECOND *
C*            TIME.  IMPACT AND HOLD ARE FOLLOWED BY THEIR OWN       *
C*            LINES, WHICH MUST ALL BE THERE.                        *
C*********************************************************************
      SUBROUTINE CAREAD (N)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRRQ.INC'
      INCLUDE 'WOPRCA.INC'
      INTEGER N, I, K, HELD, TOINT
      CHARACTER KEY*(LL), W*(LL)
C
C  AN EMPTY STATE BLOCK IS A SESSION THAT HAS JUST COME UP (CAINIT).
C  THE HOST NEVER WRITES THIS BLOCK, SO "NO STATE YET" IS HOW A NEW
C  SESSION ANNOUNCES ITSELF.
C
      I = 1
  100 IF (I .GT. N) RETURN
      CALL WORD (STLINE(I), 1, KEY)
      IF (KEY .EQ. 'MODE') THEN
         CALL WORD (STLINE(I), 2, STMODE)
         CALL WORD (STLINE(I), 3, STPROG)
      ELSE IF (KEY .EQ. 'PARENT') THEN
         CALL WORD (STLINE(I), 2, STPRNT)
      ELSE IF (KEY .EQ. 'BACKDOOR') THEN
         CALL WORD (STLINE(I), 2, W)
         STBACK = TOINT (W)
      ELSE IF (KEY .EQ. 'PENDING') THEN
         CALL WORD (STLINE(I), 2, STPEND)
      ELSE IF (KEY .EQ. 'FAILURES') THEN
         CALL WORD (STLINE(I), 2, W)
         STFAIL = TOINT (W)
      ELSE IF (KEY .EQ. 'TURNS') THEN
         CALL WORD (STLINE(I), 2, W)
         STTURN = TOINT (W)
      ELSE IF (KEY .EQ. 'PHASE') THEN
         CALL REST (STLINE(I), 2, STPHAS)
      ELSE IF (KEY .EQ. 'PA1') THEN
         CALL REST (STLINE(I), 2, STPA1)
      ELSE IF (KEY .EQ. 'PA2') THEN
         CALL REST (STLINE(I), 2, STPA2)
      ELSE IF (KEY .EQ. 'ENDING') THEN
         CALL WORD (STLINE(I), 2, STENDG)
      ELSE IF (KEY .EQ. 'TICKS') THEN
         CALL WORD (STLINE(I), 2, W)
         STTICK = TOINT (W)
      ELSE IF (KEY .EQ. 'IMPACT') THEN
C
C  WHAT DOES NOT FIT IN STIMP IS READ PAST.
C
         CALL WORD (STLINE(I), 2, W)
         HELD = TOINT (W)
         STNIMP = 0
         DO 200 K = 1, HELD
            I = I + 1
            IF (I .GT. N) CALL S1FAIL ('SHORT IMPACT BLOCK')
            IF (STNIMP .LT. MAXIM) THEN
               STNIMP = STNIMP + 1
               STIMP(STNIMP) = STLINE(I)
            END IF
  200    CONTINUE
      ELSE IF (KEY .EQ. 'HOLD') THEN
         CALL WORD (STLINE(I), 2, W)
         HELD = TOINT (W)
         STNHLD = 0
         DO 300 K = 1, HELD
            I = I + 1
            IF (I .GT. N) CALL S1FAIL ('SHORT HOLD BLOCK')
            STNHLD = STNHLD + 1
            STHOLD(STNHLD) = STLINE(I)
  300    CONTINUE
      END IF
      I = I + 1
      GO TO 100
      END
C*********************************************************************
C*  FCINIT -- THE FACTS OF A TURN THAT SENDS NONE:  NO SURFACE,      *
C*            DEFCON 5, NO GAME ROW, AN EMPTY CATALOG.               *
C*********************************************************************
      SUBROUTINE FCINIT
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRFC.INC'
      INTEGER I
C
      FCSURF = '-'
      FCDEFC = 5
      FCHROW = .FALSE.
      FCRWID = '-'
      FCRWTN = 0
      FCHEND = .FALSE.
      FCENID = '-'
      FCENST = '-'
      NGAME  = 0
      NINTRP = 0
      FCPTTT = .FALSE.
      FCLIVE = '-'
      DO 100 I = 1, MAXGM
         GMSELF(I) = .FALSE.
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  FCLINE -- READ ONE LINE OF A FACTS BLOCK, BY ITS FIRST WORD.     *
C*            SYS1LIB'S S1BODY HANDS EACH LINE HERE AS IT READS IT.  *
C*            A LINE IT DOES NOT KNOW IS READ PAST, AND SO IS A      *
C*            SLOT'S LINE FOR A SLOT NOT IN THE CATALOG.             *
C*********************************************************************
      SUBROUTINE FCLINE (LINE)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'WOPRLM.INC'
      INCLUDE 'WOPRFC.INC'
      CHARACTER LINE*(*)
      CHARACTER KEY*(LL), W*(LL)
      INTEGER G, GAMEIX, TOINT
C
      CALL WORD (LINE, 1, KEY)
      IF (KEY .EQ. 'SURFACE') THEN
         CALL WORD (LINE, 2, FCSURF)
      ELSE IF (KEY .EQ. 'DEFCON') THEN
         CALL WORD (LINE, 2, W)
         FCDEFC = TOINT (W)
      ELSE IF (KEY .EQ. 'GAMEROW') THEN
         FCHROW = .TRUE.
         CALL WORD (LINE, 2, FCRWID)
         CALL WORD (LINE, 4, W)
         FCRWTN = TOINT (W)
      ELSE IF (KEY .EQ. 'ENDEDROW') THEN
         FCHEND = .TRUE.
         CALL WORD (LINE, 2, FCENID)
         CALL WORD (LINE, 3, FCENST)
      ELSE IF (KEY .EQ. 'GAME') THEN
         IF (NGAME .GE. MAXGM) CALL S1FAIL ('CATALOG TOO LARGE')
         NGAME = NGAME + 1
         CALL WORD (LINE, 2, GMID(NGAME))
         CALL WORD (LINE, 3, GMSTAT(NGAME))
         CALL WORD (LINE, 4, GMFLAG(NGAME))
         CALL REST (LINE, 5, GMTITL(NGAME))
      ELSE IF (KEY .EQ. 'SELFRES') THEN
         CALL WORD (LINE, 2, W)
         G = GAMEIX (W)
         IF (G .GT. 0) GMSELF(G) = .TRUE.
      ELSE IF (KEY .EQ. 'INTERP') THEN
         IF (NINTRP .GE. MAXIN)
     *      CALL S1FAIL ('TOO MANY INTERPRETATIONS')
         NINTRP = NINTRP + 1
         CALL WORD (LINE, 2, INGAME(NINTRP))
         CALL WORD (LINE, 3, INNAME(NINTRP))
         CALL WORD (LINE, 4, INAUTH(NINTRP))
      ELSE IF (KEY .EQ. 'PLAYED') THEN
C
C  ONLY TIC-TAC-TOE IS COUNTED:  IT IS THE GAME THE ENDING TEACHES WITH.
C
         CALL WORD (LINE, 2, W)
         IF (W .EQ. 'tictactoe') FCPTTT = .TRUE.
      ELSE IF (KEY .EQ. 'LIVESYS') THEN
         CALL WORD (LINE, 2, FCLIVE)
      END IF
      RETURN
      END
C*********************************************************************
C*  WOPRTB -- THE TABLES:  THE STRATEGIES OF THE ENDING, THE         *
C*            REGIONS, THE PLACES AND THE THEATRES.  COPY MEMBERS    *
C*            SCENARIO AND THEATRES HOLD THE DATA.                   *
C*********************************************************************
      BLOCK DATA WOPRTB
      INCLUDE 'WOPRTB.INC'
      INCLUDE 'SCENARIO.INC'
      INCLUDE 'THEATRES.INC'
      END
