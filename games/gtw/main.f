C*********************************************************************
C*                                                                   *
C*  MODULE NAME      = GTW                                           *
C*                                                                   *
C*  DESCRIPTIVE NAME = W.O.P.R. GAME LIBRARY -- GLOBAL THERMONUCLEAR *
C*                     WAR                                           *
C*                                                                   *
C*  FUNCTION         = A SCENARIO SIMULATION, NOT OPEN-ENDED AI:  IT *
C*                     SCORES EXCHANGES AND ALWAYS CONVERGES ON      *
C*                     MUTUAL ANNIHILATION.  READS ONE WOPR/1        *
C*                     REQUEST FRAME, WRITES ONE RESPONSE FRAME, AND *
C*                     STOPS.  NO NETWORK, NO FILES, NO CLOCK,       *
C*                     NOTHING KEPT BETWEEN CALLS:  THE WAR TRAVELS  *
C*                     IN THE STATE BLOCK, AND THE SAME STATE AND    *
C*                     INPUT ALWAYS GIVE THE SAME RESPONSE, BYTE FOR *
C*                     BYTE.  THE TERMINAL PLAYS THE FILM'S SCENE    *
C*                     WITH THE FILM'S KEYSTROKES.                   *
C*                                                                   *
C*  INPUT            = UNIT 5.  WOPR/1 GTW NEW|MOVE|QUERY            *
C*                              STATE <N>, THEN N STATE LINES        *
C*                              INPUT <TEXT>            (OPTIONAL)   *
C*                              END                                  *
C*                     NEW    THE TWO OUTLINE MAPS, UNITED STATES    *
C*                            AND SOVIET UNION, THEN WHICH SIDE DO   *
C*                            YOU WANT? ... PLEASE CHOOSE ONE:       *
C*                     INPUT 2  (OR 1, 2., US, USSR, RUSSIA ...)     *
C*                            AWAITING FIRST STRIKE COMMAND,         *
C*                            UNDERLINED, THEN PLEASE LIST PRIMARY   *
C*                            TARGETS BY / CITY AND/OR COUNTY NAME:  *
C*                     INPUT LAS VEGAS, INPUT SEATTLE                *
C*                            ONE TARGET A LINE, ANY CASE, WITH OR   *
C*                            WITHOUT THE SPACE.  A LISTED TARGET    *
C*                            COMMITS A SALVO OF FOUR WARHEADS AND   *
C*                            PRINTS NOTHING:  THE CURSOR WAITS ON   *
C*                            THE NEXT LINE FOR THE NEXT NAME, AS IN *
C*                            THE FILM.  A LINE MAY ALSO CARRY       *
C*                            SEVERAL, SPLIT BY COMMAS OR JUST BY    *
C*                            SPACES, AND A CITY'S OWN STATE AFTER   *
C*                            IT IS PART OF ITS NAME (LAS VEGAS,     *
C*                            NEVADA IS ONE TARGET).                 *
C*                     QUERY  (THE VISITOR'S BARE RETURN)  THE       *
C*                            SCREEN THE GAME IS WAITING AT.  AFTER  *
C*                            THE FIRST SALVO, THE STRIKE:  BOTH     *
C*                            MAPS WITH THE INCOMING TRACKS DRAWN IN *
C*                            CHARACTERS (T18:  STACKS OF ZIGZAGS    *
C*                            AND OF SHORT BARS OVER EACH TARGET,    *
C*                            AND A BAND OF SLASHES COMING IN FROM   *
C*                            THE NORTH-EAST) AND THE TRAJECTORY     *
C*                            HEADING TABLE UNDER THEM.  QUERY       *
C*                            CHANGES NOTHING.                       *
C*                     INPUT <ANYTHING ELSE>  ONCE A SALVO IS AWAY,  *
C*                            ANY LINE THAT IS NOT A TARGET LETS THE *
C*                            SIMULATION RUN:  THREE TICKS, AND THE  *
C*                            WAR'S SCREEN.  BEFORE THE FIRST SALVO, *
C*                            AN UNKNOWN NAME (OR ONE OF ONE'S OWN   *
C*                            CITIES, AT ANY TIME) IS NO SUCH        *
C*                            TARGET.                                *
C*                     MOVE, NO INPUT  ONE ENGINE TICK.  AFTER THE   *
C*                            STRIKE THE HOST'S CLOCK SENDS ONE      *
C*                            EVERY FEW SECONDS, SO THE WAR RUNS ON  *
C*                            WITH NOTHING TYPED (THE EXECUTIVE'S    *
C*                            TICK);  THE ROOM HUB DOES THE SAME FOR *
C*                            A WAR NO TERMINAL IS ON WHILE A WALL   *
C*                            WATCHES.  THIS PROGRAM KEEPS NO TIME   *
C*                            ITSELF.  BEFORE ANY WARHEAD IS AWAY A  *
C*                            TICK DOES NOTHING.                     *
C*                                                                   *
C*  THE WAR'S SCREEN = WHILE THE WAR RUNS THE STRIKE PICTURE STAYS   *
C*                     UP, AS IT DOES IN T18:  EACH REPORT CLEARS    *
C*                     THE TUBE AND PUTS THE WHOLE PICTURE DOWN      *
C*                     AGAIN AT ONCE (SHIFT-OUT TWICE, PACK.MD), SO  *
C*                     ALL THAT MOVES IS WHAT THE WAR MOVED -- THE   *
C*                     TRACKS ON THE TARGETS STILL UNDER FIRE, A *   *
C*                     ON EVERY CITY HIT, THE TRAJECTORY HEADING     *
C*                     ENTRIES OF THE WARHEADS STILL IN THE AIR --   *
C*                     AND ONE ROW BETWEEN THE CAPTIONS AND THE      *
C*                     TABLE:                                        *
C*                       GAME TIME ELAPSED:  0 HRS 36 MIN            *
C*                     FOLLOWED, FROM COLUMN 41, BY                  *
C*                       IMPACT:  LAS VEGAS  SEATTLE                 *
C*                     THE PICTURE IS THEN HELD (SYN) FOR HOLD       *
C*                     CHARACTER TIMES, WHICH IS WHAT PACES THE      *
C*                     HOST'S CLOCK.  THE STRIKE ITSELF HAS THE SAME *
C*                     ROW, BLANK, SO THE REPORTS LAND IN PLACE OVER *
C*                     IT.  MAPS, CAPTIONS, THE ROW, THE TABLE AND   *
C*                     THE CURSOR'S ROW ARE 27 ROWS:  THE BROWSER'S  *
C*                     TUBE IS SIZED TO HOLD THAT MANY IN ANY        *
C*                     DESKTOP WINDOW, SO NOTHING SCROLLS.           *
C*                                                                   *
C*  THE DOCTRINE     = ONCE ANY WARHEAD IS AWAY THE WAR HAS STARTED, *
C*                     AND THE MACHINE RUNS THE EXCHANGE FOR BOTH    *
C*                     SIDES BY ONE DOCTRINE:                        *
C*                     LAUNCH ON WARNING.  A SIDE FIRES ONCE IT HAS  *
C*                       SEEN THE OTHER'S WARHEADS IN THE AIR        *
C*                       (WARNED):  THE SIDE STRUCK FIRST ANSWERS ON *
C*                       THE FIRST TICK AFTER THE STRIKE, AND THE    *
C*                       STRIKER FOLLOWS ON THE TICK AFTER THAT,     *
C*                       WHEN IT SEES THE ANSWER COMING.             *
C*                     A TARGET PLAN PER SIDE (PLAN):  COMMAND POSTS *
C*                       AND THE STRATEGIC FORCES FIRST, THEN THE    *
C*                       CITIES BY WEIGHT, ONE WARHEAD TO AN AIM     *
C*                       POINT, SKIPPING WHAT IS HIT OR ALREADY      *
C*                       UNDER FIRE (NXTTGT).  THE TARGETS THE       *
C*                       PLAYER NAMES LAND WHERE THEY WERE AIMED.    *
C*                     TEMPO BY DEFCON (TEMPO):  ONE WARHEAD A SIDE  *
C*                       A TICK WHILE THE LADDER IS STILL AT 4 AND   *
C*                       3, TWO AT 2, THREE ONCE WARHEADS LAND AT 1. *
C*                     BOTH ARSENALS ARE SPENT WITHIN THE HOUR --    *
C*                     THEN THE ONE POSSIBLE VERDICT:  NO-WIN.  THE  *
C*                     CLOCK ONLY MOVES ON TICKS;  EACH TICK IS 3    *
C*                     MINUTES AND WARHEADS FLY 30.                  *
C*                                                                   *
C*  OUTPUT           = UNIT 6.  HEADER;  STATE;  DISPLAY, WHAT       *
C*                     DAVID'S TERMINAL SHOWS;  A FEED BLOCK         *
C*                     (PACK.MD) CARRYING THE TELEMETRY THE NORAD    *
C*                     WALL AND THE CABINET READ, WHICH NO TERMINAL  *
C*                     PRINTS;  STATUS PLAYING OR NO-WIN, AND WITH   *
C*                     NO-WIN THE RESULT LINE A STRANGE GAME. THE    *
C*                     ONLY WINNING MOVE IS NOT TO PLAY.;  END.  THE *
C*                     FEED, ONCE A SIDE IS CHOSEN:                  *
C*                       ZULU HH:MM  DEFCON N                        *
C*                       UNITED STATES  ARSENAL N  CITIES LOST N     *
C*                       SOVIET UNION   ARSENAL N  CITIES LOST N     *
C*                       SCENARIO <USSR|U.S.> FIRST STRIKE           *
C*                       CODE N                                      *
C*                       AC <ID> <US|SU> <LON1> <LAT1> <LON2> <LAT2> *
C*                          <PROGRESS>                               *
C*                       SHIP <ID> <US|SU> <LON1> ... <PROGRESS>     *
C*                       TRK <SITE> <TARGET> <LON1> <LAT1> <LON2>    *
C*                           <LAT2> <PROGRESS>                       *
C*                       HIT <CITY> <US|SU> <LON> <LAT>              *
C*                     AND, AT NO-WIN, THE THREE CLOSING LINES.      *
C*                     SCENARIO NAMES THE WAR BY WHO STRUCK FIRST:   *
C*                     THE SIDE THE PLAYER TOOK.  CODE IS HOW MANY   *
C*                     OF THE LAUNCH CODE'S TEN CHARACTERS THE       *
C*                     MACHINE HAS FOUND.  THE HUNT IS THE WAR'S OWN *
C*                     WORK:  IT KEEPS PACE WITH THE WARHEADS        *
C*                     LAUNCHED BY BOTH SIDES (NINE TENTHS OF THE    *
C*                     CODE FOR THE WHOLE OF BOTH ARSENALS), NEVER   *
C*                     BEHIND A FLOOR SET BY DEFCON (CODFND), AND    *
C*                     THE TENTH CHARACTER FALLS ONLY WHEN THE WAR   *
C*                     IS OVER, AS IN THE FILM.  AC AND SHIP ARE THE *
C*                     BOMBERS AND THE FLEETS THE WALL PLOTS (THE    *
C*                     UNIT TABLE):  THE BOMBERS LEAVE THEIR BASES   *
C*                     WHEN THE LADDER REACHES DEFCON 3, THE SHIPS   *
C*                     ARE ON STATION FROM THE START AND ARE PLOTTED *
C*                     FROM DEFCON 4.  MACHINES READ THESE LINES     *
C*                     (THE HOST'S GTWFEED, THE WALL, THE            *
C*                     EXECUTIVE'S WATCH FOR GAME TIME ELAPSED: AND  *
C*                     FOR IMPACT: IN COLUMN 41 OF THE DISPLAY):     *
C*                     NOT A BYTE OF THEM MAY MOVE.                  *
C*                                                                   *
C*  STATE BLOCK      = NKEYS NUMBERED LINES, THEN ONE LINE A WARHEAD *
C*                     IN FLIGHT;  OPAQUE OUTSIDE THIS GAME:         *
C*                       CLOCK N   DEFCON N   USARS N   SUARS N      *
C*                       USDST N   SUDST N    USDD B    SUDD B       *
C*                       USLN N    SULN N     SIDE N    NMIS K       *
C*                     THEN K LINES, ONE A WARHEAD:                  *
C*                       M <US|SU> <TGT> <LAUNCH> <ETA> <SERIAL>     *
C*                     USDD AND SUDD ARE THE DEAD CITIES AS BIT      *
C*                     MASKS (BIT I-1 = CITY I, MIL-STD-1753 BTEST   *
C*                     AND IBSET), UP TO 30 BITS AND SO UP TO TEN    *
C*                     DIGITS;  THE DST COUNTS MUST AGREE WITH THEM. *
C*                     <SERIAL> IS THE ATTACKER'S LAUNCH NUMBER,     *
C*                     WHICH LETTERS THE TRAJECTORY HEADING ENTRIES  *
C*                     AND SEEDS THEIR FIGURES.  EVERY NUMBER IS AN  *
C*                     UNSIGNED INTEGER WITH NOTHING AFTER IT, AT    *
C*                     MOST 2147483647 (PRSNUM).  A SIDE'S ARS AND   *
C*                     LN ARE EACH AT MOST ITS ARSENAL OF 24, AND SO *
C*                     IS THEIR SUM.                                 *
C*                                                                   *
C*  APPROXIMATIONS   = STATED RATHER THAN HIDDEN:                    *
C*                     THE FILM'S OUTLINES USE THE VIDEO CARD'S      *
C*                       GRAPHIC CHARACTERS, FINER THAN A LETTER     *
C*                       CELL, AND THE FILM'S CHARACTER SET          *
C*                       (WALDEN'S TRANSCRIPTION, WHICH THE TERMINAL *
C*                       SHIPS) HAS NONE OF THEM.  HERE THEY ARE     *
C*                       DRAWN FROM THE FILM'S OWN ASCII STROKES, '  *
C*                       - . / | : V, ON A LINEAR LON/LAT GRID.  THE *
C*                       ART IS OURS, TRACED FROM COASTLINE          *
C*                       VERTICES.                                   *
C*                     THE TRACKS' ZIGZAGS ARE /\/\/\:  THE          *
C*                       BACKSLASH IS ONE OF THE GLYPHS THE FONT'S   *
C*                       AUTHOR DREW (THE FILM NEVER SHOWS ONE), AND *
C*                       THE ONLY ONE THAT JOINS THE STROKES INTO    *
C*                       THE FILM'S CONTINUOUS ZIGZAG.               *
C*                     THE SCREEN CLEARS (FORM FEED) WHERE THE FILM  *
C*                       CUTS:  TO THE MAPS AFTER FINE., TO AWAITING *
C*                       FIRST STRIKE COMMAND, TO THE STRIKE.  THE   *
C*                       MAPS AND THE TABLE ARE SENT AS DRAWING      *
C*                       (SHIFT-OUT/IN), AT THE LINE'S DRAWING       *
C*                       SPEED, NOT TYPED.                           *
C*                     THE RULE UNDER AWAITING FIRST STRIKE COMMAND  *
C*                       AND UNDER EACH TRAJECTORY HEADING IS THE    *
C*                       TERMINAL'S UNDERLINE (DC2 ... DC4,          *
C*                       PACK.MD), DRAWN JUST UNDER THE LETTERS      *
C*                       RATHER THAN A RASTER ROW BELOW THEM.        *
C*                     THE TRAJECTORY HEADING FIGURES ARE            *
C*                       DETERMINISTIC PSEUDO-COORDINATES;  THE      *
C*                       FILM'S DIGITS ARE NOT LEGIBLE ENOUGH TO     *
C*                       TRANSCRIBE, ONLY THEIR SHAPE.               *
C*                     NEAR-MISS SPELLINGS (ONE LETTER WRONG,        *
C*                       MISSING, EXTRA OR SWAPPED) OF A TARGET ARE  *
C*                       ACCEPTED WHEN EXACTLY ONE CITY IS THAT      *
C*                       CLOSE.                                      *
C*                     THE FILM NEVER SHOWS THE WAR RUN ON AT THE    *
C*                       TERMINAL;  GAME TIME ELAPSED BORROWS THE    *
C*                       COUNTDOWN DISPLAY'S OWN WORDS (K16),        *
C*                       WITHOUT ITS SECONDS (THE WAR MOVES IN WHOLE *
C*                       MINUTES).                                   *
C*                     TO FIT THAT ROW AND THE WHOLE PICTURE ON THE  *
C*                       TUBE, THE TABLE KEEPS THE FILM'S BLANK ROW  *
C*                       UNDER ITS HEADINGS BUT NONE BETWEEN ITS TWO *
C*                       BLOCKS, AND THERE IS NO BLANK ROW ABOVE THE *
C*                       CAPTIONS.  THE WAR'S ROW IS BLANK AT THE    *
C*                       STRIKE, WHICH IS THE FILM'S GAP BETWEEN THE *
C*                       CAPTIONS AND THE TABLE.                     *
C*                     IMPACT SHARES THE WAR'S ROW:  WHAT DOES NOT   *
C*                       FIT ON IT IS STILL MARKED * ON THE MAPS.    *
C*                     THE BOMBERS AND SHIPS KEEP THE WAR'S          *
C*                       COMPRESSED TIME:  A B-52 THAT WOULD TAKE    *
C*                       NINE HOURS TO MOSCOW CROSSES IN BMBMIN, SO  *
C*                       IT IS SEEN TO MOVE WHILE THE HOUR-LONG      *
C*                       EXCHANGE RUNS.  ONE UNIT A SIDE OF EACH     *
C*                       KIND STANDS FOR THE FORCE.                  *
C*                     THE DOCTRINE IS THE SHAPE OF THE PERIOD'S,    *
C*                       NOT ITS NUMBERS:  24 WARHEADS A SIDE, ONE   *
C*                       TO A CITY, AND THE MISSILE FIELDS ARE       *
C*                       STRUCK THROUGH THE CITY THAT STANDS FOR     *
C*                       EACH (PLAN) RATHER THAN AS TARGETS OF THEIR *
C*                       OWN, SO A HIT IS ALWAYS A CITY.  A LAUNCH   *
C*                       IS SEEN ONE TICK (WARNMN) AFTER IT LEAVES:  *
C*                       THE TICK IS THE GRAIN.                      *
C*                                                                   *
C*  PERIOD           = FORTRAN 77 AS VS FORTRAN TOOK IT, WITH        *
C*                     INCLUDE AND THE MIL-STD-1753 BIT INTRINSICS   *
C*                     (THE DEAD-CITY MASKS).  NO LIBRARY BUT        *
C*                     WOPRLIB AND CHRLIB, NO CLOCK.  THE SOURCE IS  *
C*                     THREE FILES BY CONCERN:  MAIN.F (THE TURN AND *
C*                     THE FRAME), WAR.F (THE TYPED LINES AND THE    *
C*                     WAR) AND SCREEN.F (THE DISPLAY, THE FEED AND  *
C*                     THE SMALL SERVICES).  PACK.MD HAS THE WIRE    *
C*                     FORMAT.                                       *
C*                                                                   *
C*  EXIT, NORMAL     = STOP                                          *
C*  EXIT, ERROR      = STOP 1, AFTER AN ERROR FRAME (DIE IN WOPRLIB) *
C*                                                                   *
C*  COPY MEMBERS     = GTWCOM (EVERY UNIT), GTWTBL (BLOCK DATA ONLY) *
C*                                                                   *
C*  ROUTINES         = MAIN.F                                        *
C*                       TURN     GTW NEWWAR CTLINI                  *
C*                       FRAME    RDSTAT RDNUM RDMIS UNPKDD          *
C*                                WRSTAT PUTNUM PCKDD PRSNUM         *
C*                       TABLES   GTWTBL (BLOCK DATA)                *
C*                     WAR.F                                         *
C*                       TYPING   TYPED CHSIDE PRSTGT PRSPCE ISRGN   *
C*                                ADDTGT LOOKUP LKEXCT NEAR          *
C*                       WAR      SALVO TICK WARNED NXTTGT           *
C*                                COVERD LAUNCH LAND RECHIT          *
C*                                WARON WAROVR CURSCR FOE            *
C*                     SCREEN.F                                      *
C*                       DISPLAY  WRDISP SIDEQ PICTUR MAPS           *
C*                                CITYRC BAND STAMP REPORT           *
C*                                TABLE DRAWN                        *
C*                       FEED     WRFEED UNITLN CODFND FRAC          *
C*                       SERVICE  ADDLN HOLDS APPNUM LETTRS DROP     *
C*                     WOPRLIB    SETID RDLINE PRSHDR PRSCNT RDINP   *
C*                                PUTHDR PUT PUTBLK DIE CTOIN LEFTNB *
C*                     CHRLIB     NXTTOK ITOA LENTRM UPCASE          *
C*                                                                   *
C*********************************************************************
      PROGRAM GTW
      INCLUDE 'GTWCOM.INC'
      EXTERNAL GTWTBL
      CHARACTER LINE*1024
      CHARACTER MOVE*256
      CHARACTER CMD*8
      LOGICAL HASINP, WARON, WAROVR
      INTEGER NSTATE, SCR, PRSCNT, CURSCR
C
      CALL SETID ('gtw')
      CALL CTLINI
      CALL NEWWAR
      SCR = SCNONE
C
C  REQUEST HEADER, THEN THE STATE BLOCK
C
      CALL RDLINE (LINE)
      CALL PRSHDR (LINE, CMD)
      CALL RDLINE (LINE)
      NSTATE = PRSCNT (LINE)
      IF (CMD .EQ. 'NEW') THEN
         IF (NSTATE .NE. 0) CALL DIE ('STATE MUST BE EMPTY FOR NEW')
      ELSE
         IF (NSTATE .LT. NKEYS) CALL DIE ('BAD STATE BLOCK')
         CALL RDSTAT (NSTATE)
      END IF
C
C  OPTIONAL INPUT LINE, THEN END.  MOVE IS LEFT-JUSTIFIED.
C
      CALL RDINP (MOVE, HASINP, 'INVALID INPUT')
C
C  THE TURN.  NEW SHOWS THE MAPS;  QUERY SHOWS THE SCREEN THE GAME
C  IS WAITING AT AND CHANGES NOTHING;  MOVE TAKES A TYPED LINE, OR
C  WITHOUT ONE IS THE ENGINE'S OWN TICK, WHICH DOES NOTHING UNTIL A
C  WARHEAD IS AWAY.
C
      IF (CMD .EQ. 'NEW') THEN
         SCR = SCTITL
      ELSE IF (CMD .EQ. 'QUERY') THEN
         SCR = CURSCR ()
      ELSE
         IF (WAROVR ()) CALL DIE ('WAR ALREADY OVER')
         IF (HASINP) THEN
            CALL TYPED (MOVE, SCR)
         ELSE IF (WARON ()) THEN
            CALL TICK
            SCR = SCREPT
         END IF
      END IF
C
C  RESPONSE FRAME
C
      CALL PUTHDR
      CALL WRSTAT
      CALL WRDISP (SCR)
      CALL WRFEED
      IF (WAROVR ()) THEN
         CALL PUT ('STATUS NO-WIN')
         CALL PUT ('RESULT '//NOWIN)
      ELSE
         CALL PUT ('STATUS PLAYING')
      END IF
      CALL PUT ('END')
      STOP
      END
C*********************************************************************
C*  NEWWAR -- THE WAR AS NEW FINDS IT:  NO SIDE CHOSEN, FULL         *
C*            ARSENALS, DEFCON 5, NOTHING IN THE AIR, NOTHING HIT.   *
C*********************************************************************
      SUBROUTINE NEWWAR
      INCLUDE 'GTWCOM.INC'
      INTEGER S, I
C
      CLOCK  = 0
      DEFCON = 5
      SIDE   = 0
      NMIS   = 0
      NHITS  = 0
      DO 200 S = USA, USSR
         ARS(S)   = ARSENL
         DST(S)   = 0
         LNCHD(S) = 0
         DO 100 I = 1, MAXCTY
            DEAD(I,S) = .FALSE.
  100    CONTINUE
  200 CONTINUE
      RETURN
      END
C*********************************************************************
C*  CTLINI -- SET THE SCREEN CONTROLS PACK.MD DEFINES, ONCE, BEFORE  *
C*            ANYTHING IS WRITTEN.  THEY ARE THE ONE PLACE THE GAME  *
C*            NAMES A CHARACTER BY ITS CODE.                         *
C*********************************************************************
      SUBROUTINE CTLINI
      INCLUDE 'GTWCOM.INC'
C
C  CODE  NAME  WHAT PACK.MD USES IT FOR
C   12   FF    FORM FEED:  CLEAR THE TUBE
C   14   SO    SHIFT-OUT:  WHAT FOLLOWS IS DRAWN, AT THE LINE'S
C              DRAWING SPEED, NOT TYPED
C   15   SI    SHIFT-IN:  TYPED AGAIN
C   18   DC2   UNDERLINE ON (ULON)
C   20   DC4   UNDERLINE OFF (ULOFF)
C   22   SYN   THE LINE IDLES ONE CHARACTER TIME
C
      FF    = CHAR (12)
      SO    = CHAR (14)
      SI    = CHAR (15)
      ULON  = CHAR (18)
      ULOFF = CHAR (20)
      SYN   = CHAR (22)
      RETURN
      END
C*********************************************************************
C*  RDSTAT -- READ THE STATE BLOCK OF N LINES:  THE NUMBERED LINES,  *
C*            THE CHECKS THAT THEY AGREE, THE WARHEADS IN FLIGHT,    *
C*            THEN THE DEAD-CITY MASKS.  ANY FAULT IS AN ERROR       *
C*            FRAME.                                                 *
C*********************************************************************
      SUBROUTINE RDSTAT (N)
      INCLUDE 'GTWCOM.INC'
      INTEGER N, S, I, MASK(2)
C
      CALL RDNUM ('CLOCK', CLOCK)
      CALL RDNUM ('DEFCON', DEFCON)
      DO 100 S = USA, USSR
         CALL RDNUM (SIDNM(S)//'ARS', ARS(S))
  100 CONTINUE
      DO 110 S = USA, USSR
         CALL RDNUM (SIDNM(S)//'DST', DST(S))
  110 CONTINUE
      DO 120 S = USA, USSR
         CALL RDNUM (SIDNM(S)//'DD', MASK(S))
  120 CONTINUE
      DO 130 S = USA, USSR
         CALL RDNUM (SIDNM(S)//'LN', LNCHD(S))
  130 CONTINUE
      CALL RDNUM ('SIDE', SIDE)
      CALL RDNUM ('NMIS', NMIS)
C
C  DEFCON INDEXES TEMPO;  EVERY LAUNCH IS A WARHEAD ITS ARSENAL SPENT.
C  EACH COUNT IS HELD TO THE ARSENAL BEFORE THE TWO ARE ADDED, SO THE
C  SUM CANNOT OVERFLOW, NOR A LAUNCH NUMBER GO NEGATIVE.
C
      IF (SIDE .GT. 2) CALL DIE ('BAD STATE BLOCK')
      IF (DEFCON .LT. 1 .OR. DEFCON .GT. 5) CALL DIE ('BAD STATE BLOCK')
      DO 200 S = USA, USSR
         IF (ARS(S) .GT. ARSENL .OR. LNCHD(S) .GT. ARSENL)
     *   CALL DIE ('BAD STATE BLOCK')
  200 CONTINUE
      DO 210 S = USA, USSR
         IF (ARS(S) + LNCHD(S) .GT. ARSENL) CALL DIE ('BAD STATE BLOCK')
  210 CONTINUE
      IF (NMIS .GT. MAXMIS .OR. N .NE. NKEYS + NMIS)
     *   CALL DIE ('BAD STATE BLOCK')
      DO 300 I = 1, NMIS
         CALL RDMIS (I)
  300 CONTINUE
C
C  THE SOVIET MASK IS CHECKED FIRST, AS IT ALWAYS HAS BEEN.
C
      CALL UNPKDD (MASK(USSR), USSR)
      CALL UNPKDD (MASK(USA), USA)
      RETURN
      END
C*********************************************************************
C*  RDNUM -- READ ONE NUMBERED STATE LINE,  <KEY> <N>,  INTO VAL.    *
C*********************************************************************
      SUBROUTINE RDNUM (KEY, VAL)
      CHARACTER KEY*(*)
      INTEGER VAL, K, PRSNUM
      CHARACTER LINE*1024
C
      CALL RDLINE (LINE)
      K = LEN (KEY)
      IF (LINE(1:K) .NE. KEY .OR. LINE(K+1:K+1) .NE. ' ')
     *   CALL DIE ('BAD STATE BLOCK')
      VAL = PRSNUM (LINE(K+2:))
      IF (VAL .LT. 0) CALL DIE ('BAD STATE BLOCK')
      RETURN
      END
C*********************************************************************
C*  RDMIS -- READ WARHEAD I'S LINE,  M <US|SU> <TGT> <LAUNCH> <ETA>  *
C*           <SERIAL>:  EXACTLY THOSE FIVE FIELDS AFTER THE M, EACH  *
C*           NUMBER A CLEAN UNSIGNED INTEGER (PRSNUM).               *
C*********************************************************************
      SUBROUTINE RDMIS (I)
      INCLUDE 'GTWCOM.INC'
      INTEGER I, S, K, POS, IB, IE, V(4), PRSNUM, FOE
      CHARACTER LINE*1024
C
      CALL RDLINE (LINE)
      IF (LINE(1:2) .NE. 'M ') CALL DIE ('BAD MISSILE LINE')
      POS = 3
      CALL NXTTOK (LINE, POS, IB, IE)
      IF (IB .EQ. 0) CALL DIE ('BAD MISSILE LINE')
      S = 0
      IF (LINE(IB:IE) .EQ. SIDNM(USA)) S = USA
      IF (LINE(IB:IE) .EQ. SIDNM(USSR)) S = USSR
      IF (S .EQ. 0) CALL DIE ('BAD MISSILE LINE')
      DO 100 K = 1, 4
         CALL NXTTOK (LINE, POS, IB, IE)
         IF (IB .EQ. 0) CALL DIE ('BAD MISSILE LINE')
         V(K) = PRSNUM (LINE(IB:IE))
         IF (V(K) .LT. 0) CALL DIE ('BAD MISSILE LINE')
  100 CONTINUE
      CALL NXTTOK (LINE, POS, IB, IE)
      IF (IB .NE. 0) CALL DIE ('BAD MISSILE LINE')
C
C  THE TARGET IS A CITY OF THE ATTACKER'S FOE;  A WARHEAD LANDS
C  AFTER IT LEAVES;  LAUNCH NUMBERS START AT 1.
C
      IF (V(1) .LT. 1 .OR. V(1) .GT. NCITY(FOE(S)))
     *   CALL DIE ('BAD MISSILE LINE')
      IF (V(3) .LE. V(2) .OR. V(4) .LT. 1)
     *   CALL DIE ('BAD MISSILE LINE')
      MSIDE(I) = S
      MTGT(I)  = V(1)
      MLNCH(I) = V(2)
      META(I)  = V(3)
      MSER(I)  = V(4)
      RETURN
      END
C*********************************************************************
C*  UNPKDD -- SIDE S'S DEAD CITIES FROM ITS MASK, BIT I-1 FOR CITY   *
C*            I. THE MASK MUST NAME NO CITY THE FILE LACKS, AND AS   *
C*            MANY AS DST(S) SAYS ARE LOST.                          *
C*********************************************************************
      SUBROUTINE UNPKDD (MASK, S)
      INCLUDE 'GTWCOM.INC'
      INTEGER MASK, S, I, N
C
      IF (MASK .GT. 2**NCITY(S) - 1) CALL DIE ('BAD STATE BLOCK')
      N = 0
      DO 100 I = 1, NCITY(S)
         DEAD(I,S) = BTEST (MASK, I - 1)
         IF (DEAD(I,S)) N = N + 1
  100 CONTINUE
      IF (N .NE. DST(S)) CALL DIE ('BAD STATE BLOCK')
      RETURN
      END
C*********************************************************************
C*  WRSTAT -- WRITE THE STATE BLOCK, IN THE ORDER RDSTAT READS IT.   *
C*********************************************************************
      SUBROUTINE WRSTAT
      INCLUDE 'GTWCOM.INC'
      INTEGER S, I, L, PCKDD
      CHARACTER LINE*80
C
      CALL PUTNUM ('STATE', NKEYS + NMIS)
      CALL PUTNUM ('CLOCK', CLOCK)
      CALL PUTNUM ('DEFCON', DEFCON)
      DO 100 S = USA, USSR
         CALL PUTNUM (SIDNM(S)//'ARS', ARS(S))
  100 CONTINUE
      DO 110 S = USA, USSR
         CALL PUTNUM (SIDNM(S)//'DST', DST(S))
  110 CONTINUE
      DO 120 S = USA, USSR
         CALL PUTNUM (SIDNM(S)//'DD', PCKDD(S))
  120 CONTINUE
      DO 130 S = USA, USSR
         CALL PUTNUM (SIDNM(S)//'LN', LNCHD(S))
  130 CONTINUE
      CALL PUTNUM ('SIDE', SIDE)
      CALL PUTNUM ('NMIS', NMIS)
      DO 200 I = 1, NMIS
         LINE = 'M '//SIDNM(MSIDE(I))
         L = 4
         CALL APPNUM (LINE, L, MTGT(I))
         CALL APPNUM (LINE, L, MLNCH(I))
         CALL APPNUM (LINE, L, META(I))
         CALL APPNUM (LINE, L, MSER(I))
         CALL PUT (LINE(1:L))
  200 CONTINUE
      RETURN
      END
C*********************************************************************
C*  PUTNUM -- WRITE ONE NUMBERED LINE,  <KEY> <N>.                   *
C*********************************************************************
      SUBROUTINE PUTNUM (KEY, N)
      CHARACTER KEY*(*)
      INTEGER N, L
      CHARACTER LINE*80
C
      LINE = KEY
      L = LEN (KEY)
      CALL APPNUM (LINE, L, N)
      CALL PUT (LINE(1:L))
      RETURN
      END
C*********************************************************************
C*  PCKDD -- SIDE S'S DEAD CITIES AS A MASK, BIT I-1 FOR CITY I.     *
C*********************************************************************
      INTEGER FUNCTION PCKDD (S)
      INCLUDE 'GTWCOM.INC'
      INTEGER S, I
C
      PCKDD = 0
      DO 100 I = 1, NCITY(S)
         IF (DEAD(I,S)) PCKDD = IBSET (PCKDD, I - 1)
  100 CONTINUE
      RETURN
      END
C*********************************************************************
C*  PRSNUM -- THE UNSIGNED INTEGER WRITTEN IN S, LEADING BLANKS      *
C*            ALLOWED.  -1 WHEN S IS NOT ONE:  A SIGN, ANYTHING      *
C*            AFTER THE DIGITS, OR A VALUE PAST 2147483647, THE      *
C*            LARGEST FULLWORD.  WOPRLIB'S CTOIN WITH TEN DIGITS,    *
C*            WHICH THE DEAD-CITY MASKS NEED;  BUT THIS GAME HAS     *
C*            ALWAYS TAKEN ANY NUMBER OF LEADING ZEROS, SO THEY ARE  *
C*            PASSED OVER FIRST (EACH ZERO THAT HAS A DIGIT AFTER    *
C*            IT) AND DO NOT COUNT AGAINST THE TEN.                  *
C*********************************************************************
      INTEGER FUNCTION PRSNUM (S)
      CHARACTER S*(*)
      INTEGER I, N, LENTRM, LEFTNB, CTOIN
C
      PRSNUM = -1
      N = LENTRM (S)
      IF (N .EQ. 0) RETURN
      I = LEFTNB (S, 1)
  100 IF (I .LT. N) THEN
         IF (S(I:I) .EQ. '0' .AND.
     *       INDEX ('0123456789', S(I+1:I+1)) .GT. 0) THEN
            I = I + 1
            GO TO 100
         END IF
      END IF
      PRSNUM = CTOIN (S(I:N), 10)
      RETURN
      END
C*********************************************************************
C*  GTWTBL -- THE TABLES:  THE TARGET FILES, THE PLANS, THE OTHER    *
C*            NAMES, THE LAUNCH FIELDS, THE UNITS, THE MAPS, TEMPO   *
C*            AND THE CODE HUNT'S FLOOR.  COPY MEMBER GTWTBL HOLDS   *
C*            THE DATA.                                              *
C*********************************************************************
      BLOCK DATA GTWTBL
      INCLUDE 'GTWCOM.INC'
      INCLUDE 'GTWTBL.INC'
      END
