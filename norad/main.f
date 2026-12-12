C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = NORAD                                         *
C*                                                                   *
C*  DESCRIPTIVE NAME = NORAD OPERATIONS -- THE OPERATOR CONSOLE      *
C*                                                                   *
C*  FUNCTION         = THE PROGRAM A NORAD TERMINAL IS ATTACHED TO   *
C*                     ONCE ITS ROSTER LOGON IS ACCEPTED.  IT IS THE *
C*                     OPERATOR TIER OF THE FILM:  SITREP, TRACKS,   *
C*                     EVENTS, SET DEFCON, AND THE REFUSAL TO CEASE  *
C*                     RANDOM FUNCTION WHILE A SIMULATION IS         *
C*                     RUNNING.  JOSHUA IS NOT PRESENT HERE -- NORAD *
C*                     STAFF NOT KNOWING THE BACKDOOR IS THE PLOT,   *
C*                     SO ANYTHING THE CONSOLE DOES NOT RECOGNISE    *
C*                     GETS THE TERSE MACHINE, NEVER CONVERSATION.   *
C*                                                                   *
C*  OBSERVATIONAL    = THE CONSOLE IS OBSERVATIONAL (DESIGN DECISION *
C*                     E11).  IT DISPLAYS WHAT W.O.P.R. IS DOING;    *
C*                     IT NEVER ATTACHES TO A GAME, SO IT NEVER      *
C*                     LOSES ITS INSTRUMENTS.  NEW <GAME> ARRIVES    *
C*                     HERE LIKE ANY OTHER LINE AND IS REFUSED LIKE  *
C*                     ONE.                                          *
C*                                                                   *
C*  SYSTEM/1         = ONE REQUEST FRAME IN, ONE RESPONSE FRAME OUT, *
C*                     NO STATE KEPT BETWEEN CALLS.  WHAT THE        *
C*                     CONSOLE CANNOT KNOW FOR ITSELF -- WHO IS      *
C*                     LOGGED ON, THE CLEARANCE FLOOR, DEFCON, THE   *
C*                     CONFERENCE, THE LINK, THE ROOM'S GAME ROW --  *
C*                     ARRIVES IN A FACTS BLOCK EVERY TURN (NORRQ),  *
C*                     BECAUSE ALL OF IT IS MUTABLE BEHIND THE       *
C*                     CONSOLE'S BACK.  SYS1LIB READS AND WRITES THE *
C*                     FRAMES.                                       *
C*                                                                   *
C*  INPUT            = UNIT 5.  SYSTEM/1 NORAD INPUT                 *
C*                     STATE <N> ...           THE COMMAREA          *
C*                     INPUT <LINE>            WHAT WAS TYPED        *
C*                     FACTS <N>                                     *
C*                       CALLSIGN <CALLSIGN>                         *
C*                       CLEARANCE <1-5>                             *
C*                       DEFCON <1-5>                                *
C*                       ROOM <CODE|->                               *
C*                       LINK <PROFILE>                              *
C*                       GAMEROW <ID> <STATUS> <TURN> <INTERP>       *
C*                                                  (OPTIONAL)       *
C*                       LIVESYS <CUT|RESTORED>     (OPTIONAL)       *
C*                     REPLY <PEER> <STATUS> <N> ...  (OPTIONAL)     *
C*                     END                                           *
C*                     THE VERB IS NOT READ.  WITH A REPLY THE TURN  *
C*                     IS RESUMED WHERE ITS CALL LEFT IT (RESUME);   *
C*                     OTHERWISE THE LINE TYPED IS TAKEN (TAKELN).   *
C*                                                                   *
C*  OUTPUT           = UNIT 6.  SYSTEM/1 NORAD OK                    *
C*                     STATE 2, PHASE <TAG|->, PA1 <ARG|->           *
C*                     DISPLAY <N> ...                               *
C*                     CALL <PEER> <N> ...           (OPTIONAL)      *
C*                     LINE UP                                       *
C*                     END                                           *
C*                                                                   *
C*  THE CALLS        = FOUR THINGS THE CONSOLE CANNOT DO ALONE ARE   *
C*                     ASKED OF ITS HOST WITH A CALL, AND THE        *
C*                     CONSOLE IS RESUMED WITH THE REPLY:            *
C*                     RADAR    TRACKS       THE RADAR PICTURE OF    *
C*                                           THE ROOM'S RUNNING WAR, *
C*                                           AS CARD IMAGES (RSMRAD) *
C*                     JOURNAL  RECENT <N>   THE LAST N LINES OF THE *
C*                                           SESSION'S EVENT LOG     *
C*                                           (RSMJRN)                *
C*                     DEFCON   SET <1-5>    CHANGE THE SESSION'S    *
C*                                           DEFCON;  THE CLEARANCE  *
C*                                           CHECK IS MADE HERE,     *
C*                                           BEFORE ASKING (TAKELN)  *
C*                     LIVESYS  RESTORE      PUT THE LINK TO THE     *
C*                                           LIVE SYSTEMS BACK FOR   *
C*                                           THIS ROOM;  THE CODE IS *
C*                                           CHECKED HERE (RECONN,   *
C*                                           RSMLIV)                 *
C*                     THE RADAR FEED IS DERIVED BY THE HOST FROM    *
C*                     THE WAR GAME'S OWN DISPLAY (IT IS THE SAME    *
C*                     FEED THE BIG BOARD RENDERS);  THIS CONSOLE    *
C*                     ONLY FORMATS IT.  SPLITTING RADAR TRACKING    *
C*                     AND MISSILE WARNING INTO PROGRAMS OF THEIR    *
C*                     OWN IS THE JOVIAL FOLLOW-ON THE DESIGN        *
C*                     RECORDS AS FUTURE WORK.                       *
C*                                                                   *
C*  LANGUAGE         = JOVIAL J73 IS THE HISTORICALLY CORRECT        *
C*                     LANGUAGE FOR NORAD COMMAND AND CONTROL --     *
C*                     427M AT CHEYENNE MOUNTAIN RAN IT ON HONEYWELL *
C*                     IRON -- AND THE DESIGN RECORDS THAT.  NO      *
C*                     MAINTAINED J73 COMPILER CAN HANDLE CHARACTER  *
C*                     DATA, AND THIS CONSOLE IS A CHARACTER         *
C*                     PROGRAM:  IT PARSES A LINE AND FORMATS A      *
C*                     TABLE.  SO IT IS FORTRAN 77 WITHIN THE PACK'S *
C*                     PERIOD DISCIPLINE, LIKE THE EXECUTIVE THAT    *
C*                     RUNS IT, AND THE APPROXIMATION IS STATED HERE *
C*                     RATHER THAN HIDDEN.  JOVIAL'S HOME IS THE     *
C*                     NUMERIC WORK THIS CONSOLE ASKS ITS HOST FOR.  *
C*                                                                   *
C*  PERIOD           = FORTRAN 77 AS VS FORTRAN TOOK IT, WITH        *
C*                     INCLUDE.  NO LIBRARY BUT SYS1LIB, THE SERVICE *
C*                     LIBRARY IT SHARES WITH THE EXECUTIVE, AND     *
C*                     CHRLIB;  NO CLOCK, NO FILES.  THE SOURCE IS   *
C*                     TWO MEMBERS BY FUNCTION.                      *
C*                                                                   *
C*  EXIT, NORMAL     = THE END OF THE PROGRAM, RETURN CODE 0         *
C*  EXIT, ERROR      = STOP 1, AFTER A PROTOCOL-ERROR FRAME (S1FAIL  *
C*                     IN SYS1LIB):  A FRAME THE CONSOLE CANNOT      *
C*                     READ, A NUMBER IN IT THAT IS NOT ONE (BAD     *
C*                     NUMBER:  A COUNT, DEFCON, A GAME ROW'S TURN), *
C*                     OR A REPLY NOTHING WAS WAITING FOR (REPLY     *
C*                     WITH NO CONTINUATION, ITS OWN REASON).  AN    *
C*                     UNREADABLE CLEARANCE IS NOT AN ERROR:  IT IS  *
C*                     THE LEAST PRIVILEGED LEVEL (FCLINE).          *
C*                                                                   *
C*  COPY MEMBERS     = S1EIB    THE REQUEST AS READ (SYS1LIB)        *
C*                     NORLM    THE LIMITS AND THE TABLES' WIDTHS    *
C*                     NORRQ    THE REPLY'S LINES AND THE FACTS      *
C*                     NORCA    THE COMMAREA                         *
C*                     NOROU    THE RESPONSE AS IT IS MADE           *
C*                     NORVO    EVERY LINE THE CONSOLE SAYS          *
C*                                                                   *
C*  ROUTINES         = MAIN.F     THE TURN, THE LINE TYPED, AND      *
C*                                THE RESPONSE                       *
C*                       NORAD RDREQ CAINIT CAREAD FCINIT FCLINE     *
C*                       TAKELN LIVSYS RECONN DEFLVL ASK OUTINI EMIT *
C*                       WRRESP                                      *
C*                     READOUT.F  THE INSTRUMENTS:  SITREP, AND      *
C*                                THE ANSWERS TO THE CALLS           *
C*                       SITREP RESUME RSMRAD TRKROW COORD RSMJRN    *
C*                       RSMDEF RSMLIV HOSTFL HUNDTH                 *
C*                     SYS1LIB    S1INIT S1HDR S1STAT S1BODY S1FLD   *
C*                                S1OK S1NUM S1KEY S1DISP S1CALL     *
C*                                S1LINE S1END S1FAIL WORD REST      *
C*                                LJUST UNDERL GETINT TOINT APPEND   *
C*                                APPTRM APPINT PUTCOL               *
C*                     CHRLIB     LENTRM UPCASE ITOA                 *
C*                                                                   *
C*********************************************************************
      PROGRAM NORAD
      INCLUDE 'S1EIB.INC'
C
      CALL S1INIT ('norad')
      CALL CAINIT
      CALL FCINIT
      CALL OUTINI
      CALL RDREQ
C
C  THE TURN.  A REPLY RESUMES THE TURN ITS CALL LEFT;  OTHERWISE A LINE
C  HAS BEEN TYPED.
C
      IF (RQHASR) THEN
         CALL RESUME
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
      INCLUDE 'NORLM.INC'
      INCLUDE 'NORRQ.INC'
      EXTERNAL FCLINE
      CHARACTER STLINE(MAXST)*(LL)
      INTEGER N
C
      CALL S1HDR
      CALL S1STAT (STLINE, MAXST, N)
      CALL CAREAD (STLINE, N)
      CALL S1BODY (FCLINE, MAXFC, RPLINE, MAXRP)
      RETURN
      END
C*********************************************************************
C*  CAINIT -- THE COMMAREA OF A LINE JUST TYPED:  NOTHING PENDING.   *
C*********************************************************************
      SUBROUTINE CAINIT
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORCA.INC'
C
      STPHAS = '-'
      STPA1  = '-'
      RETURN
      END
C*********************************************************************
C*  CAREAD -- READ THE N STATE LINES, LINES(1..N), INTO THE          *
C*            COMMAREA, A LINE AT A TIME BY ITS FIRST WORD.  A LINE  *
C*            IT DOES NOT KNOW IS READ PAST;  A KEY THAT COMES TWICE *
C*            IS TAKEN THE SECOND TIME.                              *
C*********************************************************************
      SUBROUTINE CAREAD (LINES, N)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORCA.INC'
      INTEGER N, I
      CHARACTER LINES(*)*(*)
      CHARACTER KEY*(LL)
C
C  AN EMPTY STATE BLOCK IS A LINE JUST TYPED:  NOTHING PENDING (CAINIT).
C
      DO 100 I = 1, N
         CALL WORD (LINES(I), 1, KEY)
         IF (KEY .EQ. 'PHASE') THEN
            CALL WORD (LINES(I), 2, STPHAS)
         ELSE IF (KEY .EQ. 'PA1') THEN
            CALL WORD (LINES(I), 2, STPA1)
         END IF
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  FCINIT -- THE FACTS OF A TURN THAT SENDS NONE:  AN UNKNOWN       *
C*            OPERATOR AT THE LEAST PRIVILEGED LEVEL, DEFCON 5, NO   *
C*            CONFERENCE, AN UNKNOWN LINK, NO GAME ROW.              *
C*********************************************************************
      SUBROUTINE FCINIT
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORLM.INC'
      INCLUDE 'NORRQ.INC'
C
      FCCALL = 'UNKNOWN'
      FCCLR  = LOWCLR
      FCDEFC = 5
      FCROOM = '-'
      FCLINK = 'UNKNOWN'
      FCHROW = .FALSE.
      FCRWID = '-'
      FCRWTN = 0
      FCLIVE = '-'
      RETURN
      END
C*********************************************************************
C*  FCLINE -- READ ONE LINE OF A FACTS BLOCK, BY ITS FIRST WORD.     *
C*            SYS1LIB'S S1BODY HANDS EACH LINE HERE AS IT READS IT.  *
C*            A LINE IT DOES NOT KNOW IS READ PAST.                  *
C*********************************************************************
      SUBROUTINE FCLINE (LINE)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORLM.INC'
      INCLUDE 'NORRQ.INC'
      CHARACTER LINE*(*)
      CHARACTER KEY*(LL), W*(LL)
      INTEGER TOINT
      LOGICAL OK
C
      CALL WORD (LINE, 1, KEY)
      IF (KEY .EQ. 'CALLSIGN') THEN
         CALL WORD (LINE, 2, FCCALL)
      ELSE IF (KEY .EQ. 'CLEARANCE') THEN
C
C  1 IS THE MOST PRIVILEGED LEVEL.  A VALUE THAT DOES NOT READ AS A
C  LEVEL IS THE LEAST PRIVILEGED ONE, NOT LEVEL 0, AND NOT A FRAME
C  REFUSED EITHER:  GETINT, NOT TOINT.
C
         CALL WORD (LINE, 2, W)
         CALL GETINT (W, FCCLR, OK)
         IF (FCCLR .LT. 1) FCCLR = LOWCLR
      ELSE IF (KEY .EQ. 'DEFCON') THEN
         CALL WORD (LINE, 2, W)
         FCDEFC = TOINT (W)
      ELSE IF (KEY .EQ. 'ROOM') THEN
         CALL WORD (LINE, 2, FCROOM)
      ELSE IF (KEY .EQ. 'LINK') THEN
         CALL WORD (LINE, 2, FCLINK)
      ELSE IF (KEY .EQ. 'GAMEROW') THEN
         FCHROW = .TRUE.
         CALL WORD (LINE, 2, FCRWID)
         CALL WORD (LINE, 4, W)
         FCRWTN = TOINT (W)
      ELSE IF (KEY .EQ. 'LIVESYS') THEN
         CALL WORD (LINE, 2, FCLIVE)
      END IF
      RETURN
      END
C*********************************************************************
C*  TAKELN -- A LINE TYPED AT THE CONSOLE:  ANSWER IT, OR ASK THE    *
C*            HOST AND END THE TURN WITH THE QUESTION (ASK).  THE    *
C*            LINE IS READ WITHOUT ITS LEADING BLANKS, IN CAPITALS.  *
C*********************************************************************
      SUBROUTINE TAKELN
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORLM.INC'
      INCLUDE 'NORRQ.INC'
      INCLUDE 'NORVO.INC'
      CHARACTER UP*(LL), LINE*(LL), NUM*12
      INTEGER LEVEL, L, DEFLVL
C
      UP = RQINPT
      CALL LJUST (UP)
      CALL UPCASE (UP)
      LEVEL = DEFLVL (UP)
C
      IF (UP .EQ. DSITRP) THEN
         CALL SITREP
      ELSE IF (UP .EQ. DLIVE) THEN
         CALL LIVSYS
      ELSE IF (UP(1:9) .EQ. DRECON .AND. UP(10:10) .EQ. ' ') THEN
         CALL RECONN (UP(10:))
      ELSE IF (UP .EQ. DTRACK) THEN
C
C  ONLY A RUNNING WAR HAS A RADAR PICTURE.  ANYTHING ELSE IN THE ROOM --
C  OR NOTHING -- IS ANSWERED WITHOUT ASKING THE HOST.
C
         IF (FCHROW .AND. FCRWID .EQ. 'gtw') THEN
            CALL ASK ('radar', 'TRACKS', 'RADAR', '-')
         ELSE
            CALL EMIT (NOTRK)
         END IF
      ELSE IF (UP .EQ. DEVENT) THEN
         CALL ITOA (JRNLN, NUM, L)
         LINE = 'RECENT ' // NUM(1:L)
         CALL ASK ('journal', LINE, 'JOURNAL', '-')
      ELSE IF (UP .EQ. CEASE .AND. FCHROW) THEN
C
C  THE FILM'S WHOLE ARGUMENT, AT THE CONSOLE.  THE ROW IS THE ROOM'S
C  LATEST GAME, THE SAME VIEW TRACKS AND SITREP GET, SO ANY LIVE
C  SIMULATION LOCKS CHANGES OUT -- THE FILM HAD TIC-TAC-TOE ON SCREEN
C  WHILE THE LAUNCH ROUTINE RAN, SO WHAT IS DISPLAYED IS BESIDE THE
C  POINT.  WITH NOTHING RUNNING THERE IS NOTHING TO CEASE, AND THE LINE
C  FALLS THROUGH BELOW.
C
         CALL UNDERL (LOCKED, LINE)
         CALL EMIT (LINE)
      ELSE IF (LEVEL .GT. 0) THEN
C
C  1 IS MOST PRIVILEGED:  AN OPERATOR MAY ONLY COMMAND AT OR ABOVE THEIR
C  NUMERIC FLOOR.  DECIDED HERE, BEFORE THE HOST IS ASKED TO CHANGE
C  ANYTHING.
C
         IF (LEVEL .LT. FCCLR) THEN
            CALL EMIT (DENIED)
         ELSE
            CALL ITOA (LEVEL, NUM, L)
            LINE = 'SET ' // NUM(1:L)
            CALL ASK ('defcon', LINE, 'DEFCON', NUM)
         END IF
      ELSE
         CALL EMIT (UNRDIR)
      END IF
      RETURN
      END
C*********************************************************************
C*  LIVSYS -- LIVE SYSTEMS:  WHAT HANGS OFF THE MACHINE -- THE WAR   *
C*            ROOM'S DISPLAYS, THE DEFENSE CONDITION, LAUNCH CONTROL *
C*            -- AND WHETHER IT IS CONNECTED.  ONE SWITCH FOR ALL OF *
C*            IT:  NORAD PULLED IT AFTER THE ENDING (LIVESYS CUT).   *
C*********************************************************************
      SUBROUTINE LIVSYS
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORLM.INC'
      INCLUDE 'NORRQ.INC'
      INCLUDE 'NORVO.INC'
      CHARACTER LINE*(LL), STATE*(LL)
      CHARACTER NAMES(3)*(LL)
      INTEGER I
C
      NAMES(1) = LIVWR
      NAMES(2) = LIVDC
      NAMES(3) = LIVLC
      STATE = CONN
      IF (FCLIVE .EQ. 'CUT') STATE = DISCON
      CALL EMIT (DLIVE)
      DO 100 I = 1, 3
         LINE = NAMES(I)
         LINE(LIVCOL:) = STATE
         CALL EMIT (LINE)
  100 CONTINUE
      IF (FCLIVE .EQ. 'CUT') CALL EMIT (AUTHRQ)
      RETURN
      END
C*********************************************************************
C*  RECONN -- RECONNECT <AUTHORIZATION>:  THE AUTHORIZATION, ARG,    *
C*            WITH ITS BLANKS TAKEN OUT, AGAINST THE CONSOLE'S OWN   *
C*            (LCODE).  A MATCH ASKS THE HOST TO PUT THE LINK BACK   *
C*            FOR THIS ROOM (RSMLIV);  THE HOST KNOWS WHETHER IT IS  *
C*            CUT AND WHICH ROOM THIS IS.  NOTHING IS COUNTED:  THE  *
C*            CONSOLE KEEPS NOTHING BETWEEN LINES.                   *
C*********************************************************************
      SUBROUTINE RECONN (ARG)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORLM.INC'
      INCLUDE 'NORVO.INC'
      CHARACTER ARG*(*)
      CHARACTER CODE*(LL)
      INTEGER I, N
C
      CODE = ' '
      N = 0
      DO 100 I = 1, LEN (ARG)
         IF (ARG(I:I) .NE. ' ' .AND. N .LT. LL) THEN
            N = N + 1
            CODE(N:N) = ARG(I:I)
         END IF
  100 CONTINUE
      IF (N .EQ. 0) THEN
         CALL EMIT (NOAUTH)
      ELSE IF (CODE .NE. LCODE) THEN
         CALL EMIT (BADAUT)
      ELSE
         CALL ASK ('livesys', 'RESTORE', 'LIVESYS', '-')
      END IF
      RETURN
      END
C*********************************************************************
C*  DEFLVL -- THE LEVEL OF A SET DEFCON <1-5> DIRECTIVE, UP, WRITTEN *
C*            EXACTLY -- ONE SPACE, ONE DIGIT, NOTHING AFTER;  0     *
C*            WHEN THE LINE IS NOT THAT DIRECTIVE.                   *
C*********************************************************************
      INTEGER FUNCTION DEFLVL (UP)
      INCLUDE 'NORVO.INC'
      CHARACTER UP*(*)
      INTEGER N, LENTRM
C
      DEFLVL = 0
      N = LEN (DSETDC)
      IF (LENTRM (UP) .NE. N + 1) RETURN
      IF (UP(1:N) .NE. DSETDC) RETURN
      DEFLVL = INDEX ('12345', UP(N+1:N+1))
      RETURN
      END
C*********************************************************************
C*  ASK -- END THIS TURN WITH A QUESTION FOR THE HOST:  CALL PEER    *
C*         WITH ONE LINE OF PAYLOAD, AND REMEMBER WHERE TO PICK UP   *
C*         WHEN THE ANSWER COMES BACK (PHASE, WITH ITS ARGUMENT      *
C*         PA1).  CHANGES CALLPR, CALLPY, NCALLP, STPHAS, STPA1.     *
C*********************************************************************
      SUBROUTINE ASK (PEER, PAYLD, PHASE, PA1)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORLM.INC'
      INCLUDE 'NORCA.INC'
      INCLUDE 'NOROU.INC'
      CHARACTER PEER*(*), PAYLD*(*), PHASE*(*), PA1*(*)
C
      CALLPR = PEER
      NCALLP = 1
      CALLPY(1) = PAYLD
      STPHAS = PHASE
      STPA1  = PA1
      RETURN
      END
C*********************************************************************
C*  OUTINI -- AN EMPTY ANSWER:  NOTHING SAID, NO CALL.               *
C*********************************************************************
      SUBROUTINE OUTINI
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORLM.INC'
      INCLUDE 'NOROU.INC'
C
      NOUT   = 0
      CALLPR = '-'
      NCALLP = 0
      RETURN
      END
C*********************************************************************
C*  EMIT -- ONE LINE OF THE ANSWER.  WHAT DOES NOT FIT IN OUTLN IS   *
C*          DROPPED.  CHANGES NOUT AND OUTLN.                        *
C*********************************************************************
      SUBROUTINE EMIT (TEXT)
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORLM.INC'
      INCLUDE 'NOROU.INC'
      CHARACTER TEXT*(*)
C
      IF (NOUT .GE. MAXOU) RETURN
      NOUT = NOUT + 1
      OUTLN(NOUT) = TEXT
      RETURN
      END
C*********************************************************************
C*  WRRESP -- WRITE THE RESPONSE FRAME:  THE HEADER, THE COMMAREA,   *
C*            THE DISPLAY, THE CALL WHEN THE TURN ENDS IN ONE, THE   *
C*            LINE KEPT UP, END.                                     *
C*********************************************************************
      SUBROUTINE WRRESP
      INCLUDE 'S1EIB.INC'
      INCLUDE 'NORLM.INC'
      INCLUDE 'NORCA.INC'
      INCLUDE 'NOROU.INC'
C
      CALL S1OK
      CALL S1NUM ('STATE', 2)
      CALL S1KEY ('PHASE', STPHAS)
      CALL S1KEY ('PA1', STPA1)
      CALL S1DISP (OUTLN, NOUT, 0, 0)
      IF (CALLPR .NE. '-') CALL S1CALL (CALLPR, CALLPY, NCALLP)
      CALL S1LINE (.FALSE.)
      CALL S1END
      RETURN
      END
