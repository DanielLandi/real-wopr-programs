!===============================================================================
! WOPR game -- GLOBAL THERMONUCLEAR WAR
!
! Scenario simulation, not open-ended AI: it scores exchanges and ALWAYS
! converges on mutual annihilation.  The terminal plays the film's scene with
! the film's keystrokes:
!
!   NEW               the two outline maps, UNITED STATES / SOVIET UNION,
!                     then WHICH SIDE DO YOU WANT? ... PLEASE CHOOSE ONE:
!   INPUT 2           AWAITING FIRST STRIKE COMMAND, underlined, then
!                     PLEASE LIST PRIMARY TARGETS BY / CITY AND/OR COUNTY NAME:
!   INPUT Las Vegas   one target per line, any case, with or without the
!   INPUT Seattle     space.  A listed target commits a salvo of four
!                     warheads and prints nothing: the cursor waits on the
!                     next line for the next name, as in the film.
!   QUERY             (the visitor's bare Return) the strike: both maps with
!                     the incoming tracks drawn in characters (T18: stacks
!                     of zigzags and of short bars over each target, and a
!                     band of slashes coming in from the north-east) and
!                     the TRAJECTORY HEADING table under them.
!   INPUT <anything>  once a salvo is away, any line that is not a target
!                     lets the simulation run: three ticks, and the war's
!                     screen.  Unknown names before the first salvo get NO
!                     SUCH TARGET.
!   MOVE, no INPUT    one engine tick.  After the strike the host's clock
!                     sends one every few seconds, so the war runs on with
!                     nothing typed (the executive's TICK); the room hub
!                     does the same for a war no terminal is on while a
!                     wall watches.  This program keeps no time itself.
!
! THE WAR'S SCREEN.  While the war runs the strike picture stays up, as it
! does in T18: each report clears the tube and puts the whole picture down
! again at once (shift-out twice, PACK.md), so all that moves is what the
! war moved -- the tracks on the targets still under fire, a * on every
! city hit, the TRAJECTORY HEADING entries of the warheads still in the
! air -- and one row between the captions and the table:
!
!     GAME TIME ELAPSED:  0 HRS 36 MIN        IMPACT:  LAS VEGAS  SEATTLE
!
! The picture is then held (SYN) for HOLD character times, which is what
! paces the host's clock.  The strike itself has the same row, blank, so
! the reports land in place over it.  Maps, captions, the row, the table
! and the cursor's row are 27 rows: the browser's tube is sized to hold
! that many in any desktop window, so nothing scrolls.
!
! Once any warhead is away the war has started, and the machine runs the
! exchange for BOTH sides by one doctrine:
!   - Launch on warning.  A side fires once it has seen the other's
!     warheads in the air (warned): the side struck first answers on the
!     first tick after the strike, and the striker follows on the tick
!     after that, when it sees the answer coming.
!   - A target plan per side (US_PLAN, SU_PLAN): command posts and the
!     strategic forces first, then the cities by weight, one warhead to an
!     aim point, skipping what is hit or already under fire (next_target).
!     The targets the player names land where they were aimed.
!   - Tempo by DEFCON (TEMPO): one warhead a side a tick while the ladder
!     is still at 4 and 3, two at 2, three once warheads land at 1.
! Both arsenals are spent within the hour -- then the one possible
! verdict: NO-WIN.  The clock only moves on ticks; each tick is 3 minutes
! and warheads fly 30.
!
! WOPR/1 response: STATE, DISPLAY (what David's terminal shows) and a FEED
! block (PACK.md) carrying the telemetry the NORAD wall and the cabinet
! read, which no terminal prints:
!            ZULU hh:mm  DEFCON n
!            UNITED STATES  ARSENAL n  CITIES LOST n
!            SOVIET UNION   ARSENAL n  CITIES LOST n
!            SCENARIO <USSR FIRST STRIKE|U.S. FIRST STRIKE>
!            CODE n
!            AC <id> <US|SU> <lon1> <lat1> <lon2> <lat2> <progress>
!            SHIP <id> <US|SU> <lon1> <lat1> <lon2> <lat2> <progress>
!            TRK <site> <target> <lon1> <lat1> <lon2> <lat2> <progress>
!            HIT <city> <US|SU> <lon> <lat>
!
! SCENARIO names the war by who struck first: the side the player took.
! CODE is how many of the launch code's ten characters the machine has
! found.  The hunt is the war's own work: it keeps pace with the warheads
! launched by both sides (nine tenths of the code for the whole of both
! arsenals), never behind a floor set by DEFCON (code_found), and the tenth
! character falls only when the war is over, as in the film.
! AC and SHIP are the bombers and the fleets the wall plots (the unit table):
! the bombers leave their bases when the ladder reaches DEFCON 3, the ships
! are on station from the start and are plotted from DEFCON 4.
!
! State block (opaque to everyone else):
!   CLOCK n / DEFCON n / USARS n / SUARS n / USDST n / SUDST n /
!   USDD b / SUDD b / USLN n / SULN n / SIDE n / NMIS k /
!   k x "M <US|SU> <tgt> <launch> <eta> <serial>"
!   USDD/SUDD are per-city dead bitmasks (bit i-1 = city i, MIL-STD-1753
!   style BTEST/IBSET); the DST counters must agree with them.  <serial> is
!   the attacker's launch number, which letters the TRAJECTORY HEADING
!   entries and seeds their figures.
!
! Approximations, stated rather than hidden:
!   - The film's outlines use the video card's graphic characters, finer
!     than a letter cell, and the film's character set (Walden's
!     transcription, which the terminal ships) has none of them.  Here they
!     are drawn from the film's own ASCII strokes, ' - . / | : V, on a linear
!     lon/lat grid.  The art is ours, traced from coastline vertices.
!   - The tracks' zigzags are /\/\/\: the backslash is one of the glyphs
!     the font's author drew (the film never shows one), and the only one
!     that joins the strokes into the film's continuous zigzag.
!   - The screen clears (form feed) where the film cuts: to the maps after
!     FINE., to AWAITING FIRST STRIKE COMMAND, to the strike.  The maps and
!     the table are sent as drawing (shift-out/in), at the line's drawing
!     speed, not typed.
!   - The rule under AWAITING FIRST STRIKE COMMAND and under each TRAJECTORY
!     HEADING is the terminal's underline (DC2 ... DC4, PACK.md), drawn
!     just under the letters rather than a raster row below them.
!   - The TRAJECTORY HEADING figures are deterministic pseudo-coordinates; the
!     film's digits are not legible enough to transcribe, only their shape.
!   - Near-miss spellings (one letter wrong, missing, extra or swapped) of a
!     target are accepted when exactly one city is that close.
!   - The film never shows the war run on at the terminal; GAME TIME
!     ELAPSED borrows the countdown display's own words (K16), without its
!     seconds (the war moves in whole minutes).
!   - To fit that row and the whole picture on the tube, the table keeps
!     the film's blank row under its headings but none between its two
!     blocks, and there is no blank row above the captions.  The war's row
!     is blank at the strike, which is the film's gap between the captions
!     and the table.
!   - IMPACT shares the war's row: what does not fit on it is still marked
!     * on the maps.
!   - The bombers and ships keep the war's compressed time: a B-52 that
!     would take nine hours to Moscow crosses in BOMBER_MIN, so it is seen
!     to move while the hour-long exchange runs.  One unit a side of each
!     kind stands for the force.
!   - The doctrine is the shape of the period's, not its numbers: 24
!     warheads a side, one to a city, and the missile fields are struck
!     through the city that stands for each (US_PLAN, SU_PLAN) rather than
!     as targets of their own, so a hit is always a city.  A launch is
!     seen one tick (WARN_MIN) after it leaves: the tick is the grain.
!
! Period constraints: F90, deterministic, no wall clock.
!===============================================================================
program gtw
  implicit none

  character(len=*), parameter :: GAME_ID = 'gtw'
  character(len=*), parameter :: NOWIN_LINE = &
       'A STRANGE GAME. THE ONLY WINNING MOVE IS NOT TO PLAY.'
  integer, parameter :: ARSENAL0 = 24, SALVO = 4
  integer, parameter :: TICK_MIN = 3, FLIGHT_MIN = 30
  integer, parameter :: LINE_TICKS = 3
  ! A launch is seen WARN_MIN after it leaves (launch on warning, tick).
  integer, parameter :: WARN_MIN = TICK_MIN
  ! Tempo: warheads a side launches a tick at DEFCON 1..5.  Slow while the
  ! ladder is still being climbed, heavier as it falls; with the ladder's
  ! one step a tick both arsenals are spent within the hour.
  integer, parameter :: TEMPO(5) = [ 3, 2, 1, 1, 0 ]
  integer, parameter :: MAXMIS = 96, MAXDISP = 200, MAXHIT = 96
  integer, parameter :: DW = 128
  ! Screen controls (PACK.md): form feed clears the tube; what lies
  ! between shift-out and shift-in is drawn rather than typed.
  character(len=1), parameter :: FF = achar(12), SO = achar(14), SI = achar(15)
  ! DC2 ... DC4: what lies between is underlined.
  character(len=1), parameter :: UL = achar(18), UL_OFF = achar(20)
  ! SYN: the line idles one character time.  The war's screen is held for
  ! HOLD of them (six seconds on David's line) before the clock moves on:
  ! about what typing the report under the picture used to take, so the
  ! war runs as long as it did.
  character(len=1), parameter :: SYN = achar(22)
  integer, parameter :: HOLD = 132

  ! ---- the target file ---------------------------------------------------------
  integer, parameter :: NUS = 28, NSU = 30
  character(len=16), parameter :: US_NAME(NUS) = [ character(len=16) :: &
       'WASHINGTON', 'NEW YORK', 'LOS ANGELES', 'CHICAGO', 'HOUSTON', &
       'PHILADELPHIA', 'DETROIT', 'SAN FRANCISCO', 'SEATTLE', 'LAS VEGAS', &
       'SAN DIEGO', 'DALLAS', 'BOSTON', 'ATLANTA', 'MIAMI', 'DENVER', &
       'PHOENIX', 'ST. LOUIS', 'MINNEAPOLIS', 'NEW ORLEANS', 'KANSAS CITY', &
       'SALT LAKE CITY', 'PORTLAND', 'NORFOLK', 'OMAHA', 'COLORADO SPRINGS', &
       'CHEYENNE', 'GRAND FORKS' ]
  integer, parameter :: US_LON(NUS) = [ -77, -74, -118, -88, -95, -75, -83, -122, &
       -122, -115, -117, -97, -71, -84, -80, -105, -112, -90, -93, -90, -95, &
       -112, -123, -76, -96, -105, -105, -97 ]
  integer, parameter :: US_LAT(NUS) = [ 39, 41, 34, 42, 30, 40, 42, 38, &
       48, 36, 33, 33, 42, 34, 26, 40, 33, 39, 45, 30, 39, &
       41, 46, 37, 41, 39, 41, 48 ]

  character(len=16), parameter :: SU_NAME(NSU) = [ character(len=16) :: &
       'MOSCOW', 'LENINGRAD', 'KIEV', 'MINSK', 'KHARKOV', 'ODESSA', &
       'SEVASTOPOL', 'MURMANSK', 'ARKHANGELSK', 'GORKY', 'KAZAN', 'KUIBYSHEV', &
       'VOLGOGRAD', 'ROSTOV', 'BAKU', 'TBILISI', 'SVERDLOVSK', 'CHELYABINSK', &
       'OMSK', 'NOVOSIBIRSK', 'TASHKENT', 'ALMA-ATA', 'KRASNOYARSK', 'IRKUTSK', &
       'KHABAROVSK', 'VLADIVOSTOK', 'PETROPAVLOVSK', 'RIGA', 'LVOV', 'MAGADAN' ]
  integer, parameter :: SU_LON(NSU) = [ 37, 30, 31, 28, 36, 31, 34, 33, 41, 44, &
       49, 50, 44, 40, 50, 45, 61, 61, 73, 83, 69, 77, 93, 104, 135, 132, &
       159, 24, 24, 151 ]
  integer, parameter :: SU_LAT(NSU) = [ 56, 60, 50, 54, 50, 46, 45, 69, 65, 56, &
       56, 53, 49, 47, 40, 42, 57, 55, 55, 55, 41, 43, 56, 52, 48, 43, &
       53, 57, 50, 60 ]

  ! The target plans: the order in which each side's machine works down the
  ! other's target file (next_target).  Counterforce first -- the command
  ! posts, then the cities by the missile fields and the submarine bases --
  ! then the cities by weight.  The fields themselves are not in the file:
  ! a warhead is aimed at the city that stands for the field beside it, so
  ! every hit is a city on the maps and in CITIES LOST.
  !   US_PLAN  OMAHA (SAC), COLORADO SPRINGS (NORAD), WASHINGTON, CHEYENNE
  !            (WARREN), GRAND FORKS, KANSAS CITY (WHITEMAN), NORFOLK,
  !            SAN DIEGO, SEATTLE (BANGOR); then NEW YORK, LOS ANGELES ...
  !   SU_PLAN  MOSCOW (and KOZELSK), CHELYABINSK (KARTALY, DOMBAROVSKY),
  !            NOVOSIBIRSK (ALEYSK), KRASNOYARSK (UZHUR), GORKY (KOSTROMA),
  !            KAZAN (YOSHKAR-OLA), KUIBYSHEV (TATISHCHEVO), MURMANSK,
  !            PETROPAVLOVSK, VLADIVOSTOK; then LENINGRAD, KIEV ...
  integer, parameter :: US_PLAN(NUS) = [ 25, 26, 1, 27, 28, 21, 24, 11, 9, &
       2, 3, 4, 6, 7, 8, 5, 12, 13, 18, 19, 14, 15, 16, 17, 20, 23, 22, 10 ]
  integer, parameter :: SU_PLAN(NSU) = [ 1, 18, 20, 23, 10, 11, 12, 8, 27, 26, &
       2, 3, 5, 21, 4, 17, 6, 15, 16, 13, 14, 19, 28, 22, 29, 24, 25, 7, 9, 30 ]

  ! Other names for the same targets: what people call them, and the county a
  ! city sits in (CITY AND/OR COUNTY NAME).  Keys are letters only.
  integer, parameter :: NALIAS = 30
  character(len=24), parameter :: AL_KEY(NALIAS) = [ character(len=24) :: &
       'WASHINGTONDC', 'DC', 'NYC', 'NEWYORKCITY', 'MANHATTAN', 'LA', &
       'SAINTLOUIS', 'VEGAS', 'CLARK', 'KING', 'COOK', 'HARRIS', 'MARICOPA', &
       'DADE', 'WAYNE', 'SUFFOLK', 'FULTON', 'ORLEANS', 'MULTNOMAH', &
       'HENNEPIN', 'DOUGLAS', 'ELPASO', 'LARAMIE', 'SALTLAKE', 'JACKSON', &
       'STALINGRAD', 'ROSTOVONDON', 'KUYBYSHEV', 'ALMATY', 'GORKIY' ]
  character(len=2), parameter :: AL_SIDE(NALIAS) = [ character(len=2) :: &
       'US', 'US', 'US', 'US', 'US', 'US', 'US', 'US', 'US', 'US', 'US', 'US', &
       'US', 'US', 'US', 'US', 'US', 'US', 'US', 'US', 'US', 'US', 'US', 'US', &
       'US', 'SU', 'SU', 'SU', 'SU', 'SU' ]
  integer, parameter :: AL_IDX(NALIAS) = [ 1, 1, 2, 2, 2, 3, 18, 10, 10, 9, 4, &
       5, 17, 15, 7, 13, 14, 20, 23, 19, 25, 26, 27, 22, 21, 13, 14, 12, 22, 10 ]

  ! Launch fields, for the wall's tracks.  A warhead leaves from field
  ! mod(serial-1, NFIELD)+1 of its side.
  integer, parameter :: NFIELD = 8
  character(len=12), parameter :: US_FIELD(NFIELD) = [ character(len=12) :: &
       'MINOT', 'GRANDFORKS', 'MALMSTROM', 'WARREN', 'WHITEMAN', 'ELLSWORTH', &
       'MCCONNELL', 'DAVISMONTHAN' ]
  integer, parameter :: USF_LON(NFIELD) = [ -101, -97, -111, -105, -94, -103, -97, -111 ]
  integer, parameter :: USF_LAT(NFIELD) = [ 48, 48, 47, 41, 39, 44, 38, 32 ]
  character(len=12), parameter :: SU_FIELD(NFIELD) = [ character(len=12) :: &
       'KOZELSK', 'TATISHCHEVO', 'DOMBAROVSKY', 'KARTALY', 'ALEYSK', 'UZHUR', &
       'KOSTROMA', 'YOSHKAROLA' ]
  integer, parameter :: SUF_LON(NFIELD) = [ 36, 46, 60, 61, 82, 90, 41, 48 ]
  integer, parameter :: SUF_LAT(NFIELD) = [ 54, 52, 51, 53, 53, 55, 58, 57 ]

  ! The unit table: bombers and fleets for the wall, one a side of each.
  ! A unit goes from where it starts to where it is bound, along a straight
  ! line on the wall's map.  The bombers leave at SCRAMBLE_MIN, the tick the
  ! ladder reaches DEFCON 3 (tick, below), and cross in BOMBER_MIN; the
  ! ships are on station from the start and steam their leg in SHIP_MIN.
  integer, parameter :: NUNIT = 4
  character(len=8), parameter :: UNIT_ID(NUNIT) = [ character(len=8) :: &
       'B-52-01', 'BEAR-01', 'CVN-01', 'KIEV-01' ]
  character(len=4), parameter :: UNIT_KIND(NUNIT) = [ character(len=4) :: &
       'AC', 'AC', 'SHIP', 'SHIP' ]
  character(len=2), parameter :: UNIT_SIDE(NUNIT) = [ character(len=2) :: &
       'US', 'SU', 'US', 'SU' ]
  integer, parameter :: UNIT_LON0(NUNIT) = [ -100, 50, -160, 35 ]
  integer, parameter :: UNIT_LAT0(NUNIT) = [ 42, 55, 25, 70 ]
  integer, parameter :: UNIT_LON1(NUNIT) = [ 37, -77, -145, -20 ]
  integer, parameter :: UNIT_LAT1(NUNIT) = [ 56, 39, 42, 65 ]
  integer, parameter :: SCRAMBLE_MIN = 2 * TICK_MIN
  integer, parameter :: BOMBER_MIN = 60, SHIP_MIN = 60

  ! The code hunt's floor: characters found at DEFCON 1..5.
  integer, parameter :: CODE_FLOOR(5) = [ 9, 8, 5, 2, 0 ]
  integer, parameter :: CODE_LEN = 10

  ! ---- the two outline maps (ours; see the approximations above) ---------------
  ! Both are drawn on one linear lon/lat grid each, the same one city_cell
  ! uses, so a city lands where its coast is.  The strokes are the film's
  ! own: short bars at three heights (' - .), dotted and short verticals
  ! (| :), a slash with a dot beside it, the || of Maine and the V. of
  ! Texas, Florida and Kamchatka (reference T14).  No _ \ ` or ~: those are
  ! among the glyphs the film's terminal never shows.  The first row is
  ! above the 49th parallel, so the tracks come in from there; no rows of
  ! sky are added above it, or the strike screen would not fit the tube.
  integer, parameter :: MW = 79, MH = 12, SKY = 0
  ! The war's row: IMPACT starts under the table's third column.
  integer, parameter :: IAT = 41, IW = MW - IAT + 1
  !                                1         2         3         4         5         6         7
  !                       1234567890123456789012345678901234567890123456789012345678901234567890123456789
  character(len=MW), parameter :: MAP0(MH) = [ character(len=MW) :: &
    "  --------------------                                 .--.", &
    " |                    '-.       ||                 .-'     '-.------.-----.", &
    " |                       '. .--' /             .-'                         '-.", &
    " |                         V   ./     --.--'''''-.-/                          |", &
    " |                            /.     /                                      ./", &
    "  :                          /.     |                              .---'''-'", &
    "   '.                       |.      :                            /   .", &
    "     '.                    /.       |                        .-'  /|", &
    "       '-----.            /.        '.              .----.---''     / |", &
    "              '. .-'''--'||           '-.  .-.     /              '-' V.", &
    "                V.       V.              '-'  '. .-'", &
    "                                                V" ]
  character(len=*), parameter :: CAPTIONS = &
    "           UNITED STATES                           SOVIET UNION"
  ! Submarines off the American coasts, as dots (the film's blinking ones),
  ! in map rows/columns; drawn only on the war picture, only on open water.
  integer, parameter :: NSUB = 10
  integer, parameter :: SUB_R(NSUB) = [ 5, 8, 10, 11, 12, 12, 9, 7, 1, 1 ]
  integer, parameter :: SUB_C(NSUB) = [ 1, 2, 4, 9, 21, 31, 32, 33, 30, 33 ]
  ! The incoming tracks of T18, in character cells: a stack of zigzags
  ! or of short bars over a target, and slashes coming down to it.
  character(len=6), parameter :: ZIGZAG = '/'//achar(92)//'/'//achar(92)//'/'//achar(92)
  character(len=4), parameter :: BARS = '||||', SLASHES = '////'

  ! ---- simulation state ----------------------------------------------------------
  integer :: clock, defcon, usars, suars, usdst, sudst, usln, suln, nmis, side
  character(len=2) :: mside(MAXMIS)
  integer :: mtgt(MAXMIS), mlaunch(MAXMIS), meta(MAXMIS), mser(MAXMIS)
  logical :: usdead(NUS), sudead(NSU)

  character(len=1024) :: line
  character(len=8)    :: cmd
  character(len=256)  :: mv
  logical :: has_input
  integer :: nstate
  character(len=8) :: st
  ! What landed this call, for the HIT telemetry and the IMPACT report.
  character(len=2) :: hit_side(MAXHIT)
  integer :: hit_city(MAXHIT), nhits
  ! What this call shows: which screen, and the one-line replies.
  integer :: screen
  integer, parameter :: SC_NONE = 0, SC_TITLE = 1, SC_SIDE = 2, SC_LIST = 3, &
       SC_PICTURE = 4, SC_REPORT = 5, SC_NOTARGET = 6, SC_NOWARHEADS = 7

  clock = 0; defcon = 5; side = 0
  usars = ARSENAL0; suars = ARSENAL0
  usdst = 0; sudst = 0; usln = 0; suln = 0; nmis = 0
  usdead = .false.; sudead = .false.
  has_input = .false.; mv = ''; nhits = 0; screen = SC_NONE

  ! ---- parse request -----------------------------------------------------------
  call read_line(line)
  call parse_header(line, cmd)
  call read_line(line)
  nstate = parse_count(line)
  if (trim(cmd) == 'NEW') then
     if (nstate /= 0) call die('STATE MUST BE EMPTY FOR NEW')
  else
     if (nstate < 12) call die('BAD STATE BLOCK')
     call load_state(nstate)
  end if
  call read_line(line)
  if (len_trim(line) >= 5 .and. line(1:5) == 'INPUT') then
     mv = adjustl(line(6:))
     has_input = .true.
     call read_line(line)
  end if
  if (trim(line) /= 'END') call die('MISSING END')

  ! ---- dispatch ------------------------------------------------------------------
  select case (trim(cmd))
  case ('NEW')
     screen = SC_TITLE
  case ('QUERY')
     screen = current_screen()
  case ('MOVE')
     if (terminal_state()) call die('WAR ALREADY OVER')
     if (has_input) then
        call typed(trim(mv))
     else
        ! The engine's own tick: nothing happens until a warhead is away.
        if (war_started()) then
           call tick()
           screen = SC_REPORT
        end if
     end if
  end select

  if (terminal_state()) then
     st = 'NO-WIN'
  else
     st = 'PLAYING'
  end if

  call respond()

contains

  logical function war_started() result(w)
    w = (usln + suln) > 0
  end function war_started

  logical function terminal_state() result(t)
    t = war_started() .and. usars == 0 .and. suars == 0 .and. nmis == 0
  end function terminal_state

  ! What a bare Return shows: the screen the game is waiting at.
  integer function current_screen() result(s)
    if (side == 0) then
       s = SC_SIDE
    else if (.not. war_started()) then
       s = SC_LIST
    else
       s = SC_PICTURE
    end if
  end function current_screen

  !------------------------------------------------------------ typed lines --
  subroutine typed(input)
    character(len=*), intent(in) :: input
    integer :: tg(16), nt, how, i, ars

    if (side == 0) then
       side = choose_side(input)
       if (side == 0) then
          screen = SC_SIDE
       else
          screen = SC_LIST
       end if
       return
    end if

    call parse_targets(input, tg, nt, how)
    if (how == 0) then
       ! Every name on the line is an enemy city: commit the salvos.
       if (side == 1) then
          ars = usars
       else
          ars = suars
       end if
       if (ars == 0) then
          screen = SC_NOWARHEADS
          return
       end if
       do i = 1, nt
          call commit_salvo(tg(i))
       end do
       screen = SC_NONE
       return
    end if
    if (how == 2 .or. .not. war_started()) then
       ! A city of one's own, or a name nobody knows before anything is away.
       screen = SC_NOTARGET
       return
    end if
    ! Anything else, with the war on: let it run.
    do i = 1, LINE_TICKS
       if (terminal_state()) exit
       call tick()
    end do
    screen = SC_REPORT
  end subroutine typed

  integer function choose_side(input) result(s)
    character(len=*), intent(in) :: input
    character(len=64) :: k
    character(len=256) :: t
    s = 0
    t = adjustl(input)
    ! The menu's number, alone or with one mark after it as the menu
    ! prints it (1.); a second digit or a letter is not a choice.
    if (len_trim(t(3:)) == 0 .and. scan(t(2:2), &
        '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz') == 0) then
       if (t(1:1) == '1') s = 1
       if (t(1:1) == '2') s = 2
    end if
    if (s /= 0) return
    k = letters(input)
    select case (trim(k))
    case ('UNITEDSTATES', 'USA', 'US', 'AMERICA', 'UNITEDSTATESOFAMERICA')
       s = 1
    case ('SOVIETUNION', 'USSR', 'RUSSIA', 'SU', 'CCCP')
       s = 2
    end select
  end function choose_side

  ! One line of targets.  The film's way is one city per line; a line may
  ! also carry several, split by commas or just by spaces (LASVEGAS SEATTLE,
  ! LAS VEGAS SEATTLE).  how = 0 all enemy cities, 1 unknown, 2 own city.
  subroutine parse_targets(input, tg, nt, how)
    character(len=*), intent(in) :: input
    integer, intent(out) :: tg(:), nt, how
    character(len=256) :: t, piece
    character(len=32) :: words(12)
    integer :: nw, i, j, k, c, p, got
    character(len=2) :: owner

    nt = 0
    how = 1
    t = adjustl(input)
    if (len_trim(t) >= 7) then
       if (upcase(t(1:7)) == 'LAUNCH ') t = adjustl(t(8:))
    end if
    ! A label before a colon goes (TARGET: SEATTLE); a colon with no name
    ! after it is only punctuation (SEATTLE:).
    c = index(t, ':')
    if (c > 0) then
       if (len_trim(letters(t(c+1:))) > 0) then
          t = adjustl(t(c+1:))
       else
          t = t(1:c-1)
       end if
    end if
    if (len_trim(letters(t)) == 0) return

    ! The whole line, one city.
    call lookup(letters(t), p, owner)
    if (p > 0) then
       if (is_enemy(owner)) then
          nt = 1; tg(1) = p; how = 0
       else
          how = 2
       end if
       return
    end if

    ! Comma-separated names.
    if (index(t, ',') > 0 .or. index(t, ';') > 0) then
       do
          c = scan(t, ',;')
          if (c == 0) then
             piece = t
             t = ''
          else
             piece = t(1:c-1)
             t = adjustl(t(c+1:))
          end if
          if (len_trim(piece) > 0) then
             call lookup(letters(piece), p, owner)
             if (p == 0) return
             if (.not. is_enemy(owner)) then
                how = 2
                return
             end if
             if (nt < size(tg)) nt = nt + 1
             tg(nt) = p
          end if
          if (len_trim(t) == 0) exit
       end do
       how = 0
       return
    end if

    ! Space-separated: longest run of up to three words that names a city.
    nw = 0
    do while (len_trim(t) > 0 .and. nw < size(words))
       c = index(trim(t), ' ')
       nw = nw + 1
       if (c == 0) then
          words(nw) = t
          t = ''
       else
          words(nw) = t(1:c-1)
          t = adjustl(t(c+1:))
       end if
    end do
    if (len_trim(t) > 0) return
    i = 1
    do while (i <= nw)
       got = 0
       do k = min(3, nw - i + 1), 1, -1
          piece = ''
          do j = i, i + k - 1
             piece = trim(piece)//trim(words(j))
          end do
          call lookup_exact(letters(piece), p, owner)
          if (p > 0) then
             got = k
             exit
          end if
       end do
       if (got == 0) return
       if (.not. is_enemy(owner)) then
          how = 2
          return
       end if
       if (nt < size(tg)) nt = nt + 1
       tg(nt) = p
       i = i + got
    end do
    how = 0
  end subroutine parse_targets

  logical function is_enemy(owner) result(e)
    character(len=2), intent(in) :: owner
    if (side == 1) then
       e = (owner == 'SU')
    else
       e = (owner == 'US')
    end if
  end function is_enemy

  ! A name in the target file, exactly or within one keystroke.
  subroutine lookup(key, idx, owner)
    character(len=*), intent(in) :: key
    integer, intent(out) :: idx
    character(len=2), intent(out) :: owner
    integer :: i, n
    character(len=2) :: o2
    integer :: i2

    call lookup_exact(key, idx, owner)
    if (idx > 0) return
    if (len_trim(key) < 5) return
    n = 0
    i2 = 0
    o2 = '  '
    do i = 1, NUS
       if (near(key, letters(US_NAME(i)))) then
          n = n + 1; i2 = i; o2 = 'US'
       end if
    end do
    do i = 1, NSU
       if (near(key, letters(SU_NAME(i)))) then
          n = n + 1; i2 = i; o2 = 'SU'
       end if
    end do
    if (n == 1) then
       idx = i2; owner = o2
    end if
  end subroutine lookup

  subroutine lookup_exact(key, idx, owner)
    character(len=*), intent(in) :: key
    integer, intent(out) :: idx
    character(len=2), intent(out) :: owner
    character(len=64) :: k
    integer :: i, n
    idx = 0
    owner = '  '
    k = key
    ! CITY AND/OR COUNTY NAME: CLARK COUNTY is CLARK.
    n = len_trim(k)
    if (n > 6) then
       if (k(n-5:n) == 'COUNTY') k = k(1:n-6)
    end if
    if (len_trim(k) == 0) return
    do i = 1, NUS
       if (trim(k) == trim(letters(US_NAME(i)))) then
          idx = i; owner = 'US'
          return
       end if
    end do
    do i = 1, NSU
       if (trim(k) == trim(letters(SU_NAME(i)))) then
          idx = i; owner = 'SU'
          return
       end if
    end do
    do i = 1, NALIAS
       if (trim(k) == trim(AL_KEY(i))) then
          idx = AL_IDX(i); owner = AL_SIDE(i)
          return
       end if
    end do
  end subroutine lookup_exact

  ! One letter substituted, dropped, added, or two neighbours swapped.
  logical function near(a, b) result(ok)
    character(len=*), intent(in) :: a, b
    integer :: la, lb, i, j, diff
    la = len_trim(a); lb = len_trim(b)
    ok = .false.
    if (abs(la - lb) > 1) return
    if (la == lb) then
       diff = 0
       do i = 1, la
          if (a(i:i) /= b(i:i)) diff = diff + 1
       end do
       if (diff <= 1) then
          ok = .true.
          return
       end if
       do i = 1, la - 1
          if (a(i:i) /= b(i:i)) then
             ok = a(i:i) == b(i+1:i+1) .and. a(i+1:i+1) == b(i:i) .and. &
                  a(i+2:la) == b(i+2:lb)
             return
          end if
       end do
       return
    end if
    ! Lengths differ by one: skip one letter of the longer word.
    i = 1; j = 1; diff = 0
    do while (i <= la .and. j <= lb)
       if (a(i:i) == b(j:j)) then
          i = i + 1; j = j + 1
       else
          diff = diff + 1
          if (diff > 1) return
          if (la > lb) then
             i = i + 1
          else
             j = j + 1
          end if
       end if
    end do
    ok = .true.
  end function near

  ! Upper-case letters only: Las Vegas, LAS VEGAS and LasVegas are one key.
  function letters(s) result(k)
    character(len=*), intent(in) :: s
    character(len=64) :: k
    integer :: i, n, c
    k = ''
    n = 0
    do i = 1, len_trim(s)
       c = iachar(s(i:i))
       if (c >= iachar('a') .and. c <= iachar('z')) c = c - 32
       if (c >= iachar('A') .and. c <= iachar('Z') .and. n < len(k)) then
          n = n + 1
          k(n:n) = achar(c)
       end if
    end do
  end function letters

  function upcase(s) result(u)
    character(len=*), intent(in) :: s
    character(len=len(s)) :: u
    integer :: i, c
    u = s
    do i = 1, len(s)
       c = iachar(s(i:i))
       if (c >= iachar('a') .and. c <= iachar('z')) u(i:i) = achar(c - 32)
    end do
  end function upcase

  !---------------------------------------------------------------- simulation --
  subroutine commit_salvo(tgt)
    integer, intent(in) :: tgt
    integer :: k
    do k = 1, SALVO
       if (side == 1) then
          if (usars > 0) call launch_missile('US', tgt)
       else
          if (suars > 0) call launch_missile('SU', tgt)
       end if
    end do
  end subroutine commit_salvo

  subroutine tick()
    integer :: k
    logical :: suwarn, uswarn
    clock = clock + TICK_MIN
    ! Escalation ladder: one step per tick, so the board walks the film's
    ! 5-4-3-2-1 (real-wopr#210).  It stops at 2: DEFCON 1 is what a warhead
    ! landing means, and land_missiles sets it.  The bombers leave on the
    ! step to 3, at SCRAMBLE_MIN: change one, change the other.  The step
    ! comes first, so the tick's launches go at the level it has reached.
    if (defcon > 2) defcon = defcon - 1
    ! The machine runs the exchange for BOTH sides, each on warning: a side
    ! fires once it has seen the other's warheads in the air (launch on
    ! warning), so the side struck first answers the tick after the strike
    ! and the striker follows on the tick after that.  Both are judged
    ! before either fires: a launch is not seen the tick it leaves.
    suwarn = warned('SU')
    uswarn = warned('US')
    if (suwarn) then
       do k = 1, TEMPO(defcon)
          if (suars > 0) call launch_missile('SU', next_target('SU'))
       end do
    end if
    if (uswarn) then
       do k = 1, TEMPO(defcon)
          if (usars > 0) call launch_missile('US', next_target('US'))
       end do
    end if
    call land_missiles()
  end subroutine tick

  ! Launch on warning: a side is warned once a warhead of the other's has
  ! been in the air WARN_MIN, or once it has lost a city.  Between the two
  ! the warning never lapses: the first strike is in the air until it
  ! lands, and what it hits stays lost.
  logical function warned(defender) result(w)
    character(len=2), intent(in) :: defender
    integer :: i
    if (defender == 'US') then
       w = usdst > 0
    else
       w = sudst > 0
    end if
    do i = 1, nmis
       if (w) return
       w = mside(i) /= defender .and. clock - mlaunch(i) >= WARN_MIN
    end do
  end function warned

  ! The doctrine: down the enemy's target plan (US_PLAN / SU_PLAN), the
  ! first site neither hit nor already under fire -- one aim point, one
  ! warhead.  Once every site is hit or covered, the first still standing
  ! in the plan; once all are hit, the head of the plan: overkill is the
  ! point.
  integer function next_target(attacker) result(tgt)
    character(len=2), intent(in) :: attacker
    integer :: j, nc
    if (attacker == 'US') then
       nc = NSU
    else
       nc = NUS
    end if
    do j = 1, nc
       tgt = plan(attacker, j)
       if (.not. hit_yet(attacker, tgt) .and. .not. covered(attacker, tgt)) return
    end do
    do j = 1, nc
       tgt = plan(attacker, j)
       if (.not. hit_yet(attacker, tgt)) return
    end do
    tgt = plan(attacker, 1)
  end function next_target

  ! The j-th site of the plan the attacker works down.
  integer function plan(attacker, j) result(tgt)
    character(len=2), intent(in) :: attacker
    integer, intent(in) :: j
    if (attacker == 'US') then
       tgt = SU_PLAN(j)
    else
       tgt = US_PLAN(j)
    end if
  end function plan

  ! Has the attacker's enemy lost this city already?
  logical function hit_yet(attacker, tgt) result(h)
    character(len=2), intent(in) :: attacker
    integer, intent(in) :: tgt
    if (attacker == 'US') then
       h = sudead(tgt)
    else
       h = usdead(tgt)
    end if
  end function hit_yet

  ! Is one of the attacker's warheads already on its way to this city?
  logical function covered(attacker, tgt) result(c)
    character(len=2), intent(in) :: attacker
    integer, intent(in) :: tgt
    integer :: i
    c = .false.
    do i = 1, nmis
       if (mside(i) == attacker .and. mtgt(i) == tgt) then
          c = .true.
          return
       end if
    end do
  end function covered

  subroutine launch_missile(attacker, tgt)
    character(len=2), intent(in) :: attacker
    integer, intent(in) :: tgt
    if (nmis >= MAXMIS) return
    nmis = nmis + 1
    mside(nmis) = attacker
    mtgt(nmis) = tgt
    mlaunch(nmis) = clock
    meta(nmis) = clock + FLIGHT_MIN
    if (attacker == 'US') then
       usars = usars - 1
       usln = usln + 1
       mser(nmis) = usln
    else
       suars = suars - 1
       suln = suln + 1
       mser(nmis) = suln
    end if
  end subroutine launch_missile

  subroutine land_missiles()
    integer :: i, keep
    keep = 0
    do i = 1, nmis
       if (meta(i) <= clock) then
          if (defcon > 1) defcon = 1
          if (mside(i) == 'US') then
             if (.not. sudead(mtgt(i))) then
                sudead(mtgt(i)) = .true.
                sudst = sudst + 1
             end if
             call note_hit('SU', mtgt(i))
          else
             if (.not. usdead(mtgt(i))) then
                usdead(mtgt(i)) = .true.
                usdst = usdst + 1
             end if
             call note_hit('US', mtgt(i))
          end if
       else
          keep = keep + 1
          mside(keep) = mside(i); mtgt(keep) = mtgt(i)
          mlaunch(keep) = mlaunch(i); meta(keep) = meta(i); mser(keep) = mser(i)
       end if
    end do
    nmis = keep
  end subroutine land_missiles

  subroutine note_hit(owner, city)
    character(len=2), intent(in) :: owner
    integer, intent(in) :: city
    if (nhits >= MAXHIT) return
    nhits = nhits + 1
    hit_side(nhits) = owner
    hit_city(nhits) = city
  end subroutine note_hit

  !---------------------------------------------------------------- state I/O --
  subroutine load_state(n)
    integer, intent(in) :: n
    integer :: i, ios
    character(len=1024) :: l
    character(len=2) :: msd
    integer :: tgt, lc, et, sr, usdd, sudd
    call read_kv('CLOCK', clock)
    call read_kv('DEFCON', defcon)
    call read_kv('USARS', usars)
    call read_kv('SUARS', suars)
    call read_kv('USDST', usdst)
    call read_kv('SUDST', sudst)
    call read_kv('USDD', usdd)
    call read_kv('SUDD', sudd)
    call read_kv('USLN', usln)
    call read_kv('SULN', suln)
    call read_kv('SIDE', side)
    call read_kv('NMIS', nmis)
    if (side < 0 .or. side > 2) call die('BAD STATE BLOCK')
    ! DEFCON indexes TEMPO; every launch is a warhead its arsenal spent.
    if (clock < 0 .or. defcon < 1 .or. defcon > 5) call die('BAD STATE BLOCK')
    if (usars < 0 .or. suars < 0 .or. usars > ARSENAL0 .or. suars > ARSENAL0) &
         call die('BAD STATE BLOCK')
    if (usln < 0 .or. suln < 0 .or. usars + usln > ARSENAL0 .or. &
        suars + suln > ARSENAL0) call die('BAD STATE BLOCK')
    if (nmis < 0 .or. nmis > MAXMIS .or. n /= 12 + nmis) call die('BAD STATE BLOCK')
    do i = 1, nmis
       call read_line(l)
       if (l(1:2) /= 'M ') call die('BAD MISSILE LINE')
       ! A list-directed read leaves whatever a slash or an empty field
       ! cuts off as it was, so each value starts as one the checks refuse.
       msd = '  '; tgt = -1; lc = -1; et = -1; sr = -1
       read(l(3:), *, iostat=ios) msd, tgt, lc, et, sr
       if (ios /= 0 .or. (msd /= 'US' .and. msd /= 'SU')) call die('BAD MISSILE LINE')
       if (msd == 'US' .and. (tgt < 1 .or. tgt > NSU)) call die('BAD MISSILE LINE')
       if (msd == 'SU' .and. (tgt < 1 .or. tgt > NUS)) call die('BAD MISSILE LINE')
       if (lc < 0 .or. et <= lc .or. sr < 1) call die('BAD MISSILE LINE')
       mside(i) = msd; mtgt(i) = tgt; mlaunch(i) = lc; meta(i) = et; mser(i) = sr
    end do
    call unpack_dead(sudead, NSU, sudd, sudst)
    call unpack_dead(usdead, NUS, usdd, usdst)
  end subroutine load_state

  subroutine unpack_dead(dead, nc, mask, count)
    integer, intent(in) :: nc, mask, count
    logical, intent(out) :: dead(nc)
    integer :: i, n
    if (mask < 0 .or. mask > 2**nc - 1) call die('BAD STATE BLOCK')
    n = 0
    do i = 1, nc
       dead(i) = btest(mask, i - 1)
       if (dead(i)) n = n + 1
    end do
    if (n /= count) call die('BAD STATE BLOCK')
  end subroutine unpack_dead

  integer function pack_dead(dead, nc) result(mask)
    integer, intent(in) :: nc
    logical, intent(in) :: dead(nc)
    integer :: i
    mask = 0
    do i = 1, nc
       if (dead(i)) mask = ibset(mask, i - 1)
    end do
  end function pack_dead

  subroutine read_kv(key, val)
    character(len=*), intent(in) :: key
    integer, intent(out) :: val
    character(len=1024) :: l
    integer :: ios
    call read_line(l)
    if (l(1:len(key)+1) /= key//' ') call die('BAD STATE BLOCK')
    ! No value in the block is negative, so -1 is what a slash leaves.
    val = -1
    read(l(len(key)+2:), *, iostat=ios) val
    if (ios /= 0 .or. val < 0) call die('BAD STATE BLOCK')
  end subroutine read_kv

  !----------------------------------------------------------------- screens --
  ! Map cells: one linear grid per map.  US box: lon -125.5..-66.5 over 32
  ! columns from column 2, lat 51..24 over 11 rows from row 1.  USSR box:
  ! lon 19..181 over 43 columns from column 35, lat 79.5..34.5 over 11 rows
  ! from row 1.3.
  subroutine city_cell(owner, city, r, c)
    character(len=2), intent(in) :: owner
    integer, intent(in) :: city
    integer, intent(out) :: r, c
    if (owner == 'US') then
       c = nint(2.0 + real(US_LON(city) + 125.5) / 59.0 * 32.0)
       r = nint(1.0 + real(51 - US_LAT(city)) / 27.0 * 11.0)
    else
       c = nint(35.0 + real(SU_LON(city) - 19) / 162.0 * 43.0)
       r = nint(1.3 + (79.5 - real(SU_LAT(city))) / 45.0 * 11.0)
    end if
    r = max(1, min(MH, r))
    c = max(1, min(MW, c))
  end subroutine city_cell

  ! The two maps.  With war on: the tracks on each targeted city, the dots
  ! of the submarines, and a * where a city has been hit.
  subroutine render_maps(disp, nd, war)
    character(len=*), intent(inout) :: disp(:)
    integer, intent(inout) :: nd
    logical, intent(in) :: war
    character(len=MW) :: grid(MH + SKY)
    integer :: i, j, r, c, nband, sr, nmine
    integer :: band_city(MAXMIS)
    character(len=2) :: band_side(MAXMIS), owner
    logical :: seen

    if (.not. war) then
       do r = 1, MH
          call put(disp, nd, MAP0(r))
       end do
       call put(disp, nd, '')
       call put(disp, nd, CAPTIONS)
       return
    end if

    grid = ''
    do r = 1, MH
       grid(r + SKY) = MAP0(r)
    end do
    do i = 1, NSUB
       r = SUB_R(i) + SKY; c = SUB_C(i)
       if (grid(r)(c:c) == ' ') grid(r)(c:c) = '.'
    end do

    ! One band per target city with a warhead on the way, in launch order.
    nband = 0
    do i = 1, nmis
       ! The target's country is the attacker's enemy.
       if (mside(i) == 'US') then
          owner = 'SU'
       else
          owner = 'US'
       end if
       seen = .false.
       nmine = 0
       do j = 1, nband
          if (band_city(j) == mtgt(i) .and. band_side(j) == owner) seen = .true.
          if (band_side(j) == owner) nmine = nmine + 1
       end do
       ! Three bands a map at most, the earliest targets still under fire:
       ! past that the outlines would drown, and the film's frame shows the
       ! opening strike, not the whole exchange.
       if (seen .or. nmine >= 3) cycle
       nband = nband + 1
       band_city(nband) = mtgt(i)
       band_side(nband) = owner
       call city_cell(owner, mtgt(i), r, c)
       call draw_band(grid, r + SKY, c, mod(nband, 2) == 1)
    end do

    do i = 1, NUS
       if (usdead(i)) then
          call city_cell('US', i, r, c)
          grid(r + SKY)(c:c) = '*'
       end if
    end do
    do i = 1, NSU
       if (sudead(i)) then
          call city_cell('SU', i, r, c)
          grid(r + SKY)(c:c) = '*'
       end if
    end do

    ! The captions straight under the maps: the war's screen needs the row.
    do sr = 1, MH + SKY
       call put(disp, nd, grid(sr))
    end do
    call put(disp, nd, CAPTIONS)
  end subroutine render_maps

  ! The tracks on one target at (r, c), as T18 draws them over the west
  ! coast: a stack three rows high whose east end is the target -- the
  ! rows just above it, or the top three when it is that far north --
  ! of zigzags or of short bars, and above the stack, from the top row,
  ! a band of slashes stepping one cell west a row, the way they lean.
  subroutine draw_band(grid, r, c, zigzags)
    character(len=*), intent(inout) :: grid(:)
    integer, intent(in) :: r, c
    logical, intent(in) :: zigzags
    integer :: top, bot, left, rr
    bot = max(r - 1, 3)
    top = bot - 2
    if (zigzags) then
       left = c - len(ZIGZAG) + 1
    else
       left = c - len(BARS) + 1
    end if
    do rr = 1, top - 1
       call stamp(grid(rr), left + top - rr, SLASHES)
    end do
    do rr = top, bot
       if (zigzags) then
          call stamp(grid(rr), left, ZIGZAG)
       else
          call stamp(grid(rr), left, BARS)
       end if
    end do
  end subroutine draw_band

  ! Put text into a map row from column `at`, keeping inside the map.
  subroutine stamp(row, at, text)
    character(len=*), intent(inout) :: row
    integer, intent(in) :: at
    character(len=*), intent(in) :: text
    integer :: j
    do j = 1, len(text)
       if (at + j - 1 >= 1 .and. at + j - 1 <= MW) row(at+j-1:at+j-1) = text(j:j)
    end do
  end subroutine stamp

  ! TRAJECTORY HEADING: the player's warheads in flight, eight at most,
  ! lettered by launch and laid out as the film's are -- A, C, E, G across
  ! the top, B, D, F, H beneath.  Once fewer than eight of the player's are
  ! in the air the other side's fill the table, so it stays up while the
  ! war runs on (T18) until nothing is left flying.
  subroutine render_table(disp, nd)
    character(len=*), intent(inout) :: disp(:)
    integer, intent(inout) :: nd
    integer :: pick(8), np, i, j, ncol, blk, row, col, x, a, b, sub, ws
    character(len=2) :: mine
    character(len=80) :: l(2, 5)
    character(len=DW) :: hdr
    character(len=1) :: let
    character(len=16) :: cellt

    if (side == 1) then
       mine = 'US'
    else
       mine = 'SU'
    end if
    np = 0
    do i = 1, nmis
       if (mside(i) == mine .and. np < 8) then
          np = np + 1
          pick(np) = i
       end if
    end do
    do i = 1, nmis
       if (mside(i) /= mine .and. np < 8) then
          np = np + 1
          pick(np) = i
       end if
    end do
    if (np == 0) return

    ncol = (np + 1) / 2
    ! Each heading underlined on its own, two blanks between them.
    hdr = UL//'TRAJECTORY HEADING'//UL_OFF
    do col = 2, ncol
       hdr = trim(hdr)//'  '//UL//'TRAJECTORY HEADING'//UL_OFF
    end do
    l = ''
    do i = 1, np
       col = (i + 1) / 2
       blk = 2 - mod(i, 2)
       let = achar(iachar('A') + mod(mser(pick(i)) - 1, 26))
       ! Each warhead reads its ten figures from its own stretch of one
       ! small LCG, so neighbouring entries do not echo each other.
       ! Seeded by the warhead's own side (the player's is `side`).
       if (mside(pick(i)) == 'US') then
          ws = 1
       else
          ws = 2
       end if
       x = mod(mtgt(pick(i)) * 37 + ws, 7875)
       do j = 1, 11 * mod(mser(pick(i)), 700)
          x = mod(x * 421 + 1663, 7875)
       end do
       do row = 1, 5
          x = mod(x * 421 + 1663, 7875)
          a = mod(x, 1000)
          x = mod(x * 421 + 1663, 7875)
          b = mod(x, 1000)
          sub = iachar('A') + row - 1
          if (row == 1) then
             write(cellt, '(A,A,A,1X,I3.3,1X,I3.3)') let, '-5520-', achar(sub), a, b
          else
             write(cellt, '(7X,A,1X,I3.3,1X,I3.3)') achar(sub), a, b
          end if
          l(blk, row)((col-1)*20+1:) = cellt
       end do
    end do

    ! The film's frame leaves a row between the headings and the first block.
    call put(disp, nd, trim(hdr))
    call put(disp, nd, '')
    do blk = 1, 2
       if (blk == 2 .and. np < 2) exit
       do row = 1, 5
          call put(disp, nd, trim(l(blk, row)))
       end do
    end do
  end subroutine render_table

  ! The strike picture, as it stands: the maps, the captions, the war's row,
  ! the table.  The row is blank until the war has moved.
  subroutine render_picture(disp, nd)
    character(len=*), intent(inout) :: disp(:)
    integer, intent(inout) :: nd
    call render_maps(disp, nd, .true.)
    call render_report(disp, nd)
    call render_table(disp, nd)
  end subroutine render_picture

  ! The war's row: the countdown display's own words, then whatever
  ! landed this call, on the same row (the executive adds what
  ! landed on the ticks it did not show, on the same row).
  subroutine render_report(disp, nd)
    character(len=*), intent(inout) :: disp(:)
    integer, intent(inout) :: nd
    character(len=DW) :: t
    character(len=IW) :: acc
    character(len=16) :: nm
    integer :: i, j, n
    logical :: dup

    t = ''
    if (clock > 0) write(t, '(A,I3,A,I3,A)') 'GAME TIME ELAPSED:', clock / 60, ' HRS', &
         mod(clock, 60), ' MIN'
    ! IMPACT:  LAS VEGAS  SEATTLE ..., under the table's third column, as
    ! many names as the rest of the row holds.
    acc = 'IMPACT:'
    n = 7
    do i = 1, nhits
       dup = .false.
       do j = 1, i - 1
          if (hit_side(j) == hit_side(i) .and. hit_city(j) == hit_city(i)) dup = .true.
       end do
       if (dup) cycle
       if (hit_side(i) == 'US') then
          nm = US_NAME(hit_city(i))
       else
          nm = SU_NAME(hit_city(i))
       end if
       if (n + 2 + len_trim(nm) > IW) exit
       acc(n+3:) = trim(nm)
       n = n + 2 + len_trim(nm)
    end do
    if (n > 7) t(IAT:) = acc
    call put(disp, nd, trim(t))
  end subroutine render_report

  ! n SYN: the line held for n character times.
  function holds(n) result(out)
    integer, intent(in) :: n
    character(len=n) :: out
    integer :: i
    do i = 1, n
       out(i:i) = SYN
    end do
  end function holds

  !----------------------------------------------------------------- response --
  subroutine respond()
    character(len=DW) :: disp(MAXDISP), feed(MAXDISP)
    integer :: i, nd, nf, first

    write(*,'(A)') 'WOPR/1 '//GAME_ID//' OK'
    write(*,'(A,I0)') 'STATE ', 12 + nmis
    write(*,'(A,I0)') 'CLOCK ', clock
    write(*,'(A,I0)') 'DEFCON ', defcon
    write(*,'(A,I0)') 'USARS ', usars
    write(*,'(A,I0)') 'SUARS ', suars
    write(*,'(A,I0)') 'USDST ', usdst
    write(*,'(A,I0)') 'SUDST ', sudst
    write(*,'(A,I0)') 'USDD ', pack_dead(usdead, NUS)
    write(*,'(A,I0)') 'SUDD ', pack_dead(sudead, NSU)
    write(*,'(A,I0)') 'USLN ', usln
    write(*,'(A,I0)') 'SULN ', suln
    write(*,'(A,I0)') 'SIDE ', side
    write(*,'(A,I0)') 'NMIS ', nmis
    do i = 1, nmis
       write(*,'(A,1X,A,4(1X,I0))') 'M', mside(i), mtgt(i), mlaunch(i), meta(i), mser(i)
    end do

    nd = 0
    select case (screen)
    case (SC_TITLE)
       ! The film cuts from FINE. to a cleared screen and draws the maps.
       call put(disp, nd, FF)
       first = nd + 1
       call render_maps(disp, nd, .false.)
       call drawn(disp, first, nd)
       call put(disp, nd, '')
       call side_question(disp, nd)
    case (SC_SIDE)
       call side_question(disp, nd)
    case (SC_LIST)
       ! AWAITING FIRST STRIKE COMMAND stands alone at the top (T16).
       call put(disp, nd, FF)
       call put(disp, nd, UL//'AWAITING FIRST STRIKE COMMAND'//UL_OFF)
       call put(disp, nd, '')
       call put(disp, nd, '')
       call put(disp, nd, 'PLEASE LIST PRIMARY TARGETS BY')
       call put(disp, nd, 'CITY AND/OR COUNTY NAME:')
       call put(disp, nd, '')
       call put(disp, nd, '')
    case (SC_PICTURE)
       ! Cleared again, and drawn: the maps with the tracks, the table.
       call put(disp, nd, FF)
       first = nd + 1
       call render_picture(disp, nd)
       call drawn(disp, first, nd)
       call put(disp, nd, '')
    case (SC_REPORT)
       ! The same picture as it stands now, put down at once over the last
       ! one and held; the cursor waits on the row under the table.
       call put(disp, nd, SO//SO//FF)
       call render_picture(disp, nd)
       call put(disp, nd, SI//holds(HOLD))
    case (SC_NOTARGET)
       call put(disp, nd, 'NO SUCH TARGET.')
       call put(disp, nd, '')
    case (SC_NOWARHEADS)
       call put(disp, nd, 'NO WARHEADS REMAINING.')
       call put(disp, nd, '')
    end select

    write(*,'(A,I0)') 'DISPLAY ', nd
    do i = 1, nd
       write(*,'(A)') trim(disp(i))
    end do

    nf = 0
    call telemetry(feed, nf)
    write(*,'(A,I0)') 'FEED ', nf
    do i = 1, nf
       write(*,'(A)') trim(feed(i))
    end do

    write(*,'(A)') 'STATUS '//trim(st)
    if (trim(st) == 'NO-WIN') then
       write(*,'(A)') 'RESULT '//NOWIN_LINE
    end if
    write(*,'(A)') 'END'
  end subroutine respond

  ! Lines first..last are drawn, not typed: shift-out before them and
  ! shift-in after, so the line sends them at its drawing speed (PACK.md).
  subroutine drawn(disp, first, last)
    character(len=*), intent(inout) :: disp(:)
    integer, intent(in) :: first, last
    if (last < first) return
    disp(first) = SO//disp(first)
    disp(last) = trim(disp(last))//SI
  end subroutine drawn

  subroutine side_question(disp, nd)
    character(len=*), intent(inout) :: disp(:)
    integer, intent(inout) :: nd
    call put(disp, nd, 'WHICH SIDE DO YOU WANT?')
    call put(disp, nd, '')
    call put(disp, nd, '  1.    UNITED STATES')
    call put(disp, nd, '  2.    SOVIET UNION')
    call put(disp, nd, '')
    call put(disp, nd, 'PLEASE CHOOSE ONE:')
  end subroutine side_question

  ! The wall's feed: status, every warhead in flight, what landed this call.
  subroutine telemetry(feed, nf)
    character(len=*), intent(inout) :: feed(:)
    integer, intent(inout) :: nf
    integer :: i, f
    real :: pct
    character(len=16) :: pcts

    if (side == 0) return
    nf = nf + 1
    write(feed(nf), '(A,I2.2,A,I2.2,A,I0)') 'ZULU ', clock/60, ':', mod(clock,60), &
         '  DEFCON ', defcon
    nf = nf + 1
    write(feed(nf), '(A,I0,A,I0)') 'UNITED STATES  ARSENAL ', usars, '  CITIES LOST ', usdst
    nf = nf + 1
    write(feed(nf), '(A,I0,A,I0)') 'SOVIET UNION   ARSENAL ', suars, '  CITIES LOST ', sudst
    nf = nf + 1
    if (side == 2) then
       feed(nf) = 'SCENARIO USSR FIRST STRIKE'
    else
       feed(nf) = 'SCENARIO U.S. FIRST STRIKE'
    end if
    nf = nf + 1
    write(feed(nf), '(A,I0)') 'CODE ', code_found()
    do i = 1, NUNIT
       call unit_line(i, feed, nf)
    end do
    do i = 1, nmis
       if (nf >= size(feed)) exit
       pct = real(clock - mlaunch(i)) / real(meta(i) - mlaunch(i))
       if (pct < 0.0) pct = 0.0
       if (pct > 1.0) pct = 1.0
       write(pcts, '(F4.2)') pct
       f = mod(mser(i) - 1, NFIELD) + 1
       nf = nf + 1
       if (mside(i) == 'US') then
          write(feed(nf), '(A,4(1X,I0),1X,A)') 'TRK '//trim(US_FIELD(f))//' '// &
               trim(letters(SU_NAME(mtgt(i)))), USF_LON(f), USF_LAT(f), &
               SU_LON(mtgt(i)), SU_LAT(mtgt(i)), trim(pcts)
       else
          write(feed(nf), '(A,4(1X,I0),1X,A)') 'TRK '//trim(SU_FIELD(f))//' '// &
               trim(letters(US_NAME(mtgt(i)))), SUF_LON(f), SUF_LAT(f), &
               US_LON(mtgt(i)), US_LAT(mtgt(i)), trim(pcts)
       end if
    end do
    do i = 1, nhits
       if (nf >= size(feed)) exit
       nf = nf + 1
       if (hit_side(i) == 'US') then
          write(feed(nf), '(A,2(1X,I0))') 'HIT '//trim(letters(US_NAME(hit_city(i))))// &
               ' US', US_LON(hit_city(i)), US_LAT(hit_city(i))
       else
          write(feed(nf), '(A,2(1X,I0))') 'HIT '//trim(letters(SU_NAME(hit_city(i))))// &
               ' SU', SU_LON(hit_city(i)), SU_LAT(hit_city(i))
       end if
    end do
    if (trim(st) == 'NO-WIN' .and. nf + 3 <= size(feed)) then
       feed(nf+1) = 'EXCHANGE COMPLETE. BOTH ARSENALS EXPENDED.'
       feed(nf+2) = 'WINNER: NONE'
       feed(nf+3) = 'ESTIMATED CASUALTIES: BEYOND COMPUTATION'
       nf = nf + 3
    end if
  end subroutine telemetry

  ! How many of the launch code's characters the machine has found: as
  ! many as the share of both arsenals launched (nine for all of them), but
  ! never fewer than the DEFCON floor, never more than nine while the war
  ! runs.  The last one falls when the war is over.
  integer function code_found() result(n)
    if (terminal_state()) then
       n = CODE_LEN
       return
    end if
    n = ((CODE_LEN - 1) * (usln + suln)) / (2 * ARSENAL0)
    n = max(n, CODE_FLOOR(max(1, min(5, defcon))))
    n = min(n, CODE_LEN - 1)
  end function code_found

  ! One unit of the table as the wall plots it, if it is up: the bombers
  ! from DEFCON 3, when they leave; the ships from DEFCON 4.
  subroutine unit_line(u, feed, nf)
    integer, intent(in) :: u
    character(len=*), intent(inout) :: feed(:)
    integer, intent(inout) :: nf
    real :: pct
    character(len=16) :: pcts
    if (nf >= size(feed)) return
    if (UNIT_KIND(u) == 'AC') then
       if (defcon > 3) return
       pct = real(clock - SCRAMBLE_MIN) / real(BOMBER_MIN)
    else
       if (defcon > 4) return
       pct = real(clock) / real(SHIP_MIN)
    end if
    if (pct < 0.0) pct = 0.0
    if (pct > 1.0) pct = 1.0
    write(pcts, '(F4.2)') pct
    nf = nf + 1
    write(feed(nf), '(A,4(1X,I0),1X,A)') trim(UNIT_KIND(u))//' '//trim(UNIT_ID(u))// &
         ' '//UNIT_SIDE(u), UNIT_LON0(u), UNIT_LAT0(u), UNIT_LON1(u), UNIT_LAT1(u), trim(pcts)
  end subroutine unit_line

  subroutine put(disp, nd, text)
    character(len=*), intent(inout) :: disp(:)
    integer, intent(inout) :: nd
    character(len=*), intent(in) :: text
    if (nd >= size(disp)) return
    nd = nd + 1
    disp(nd) = text
  end subroutine put

  !------------------------------------------------------------------ parsing --
  subroutine read_line(l)
    character(len=*), intent(out) :: l
    integer :: ios, n
    read(*,'(A)', iostat=ios) l
    if (ios /= 0) call die('UNEXPECTED END OF REQUEST')
    n = len_trim(l)
    if (n > 0) then
       if (l(n:n) == achar(13)) l(n:n) = ' '
    end if
  end subroutine read_line

  subroutine parse_header(l, c)
    character(len=*), intent(in)  :: l
    character(len=*), intent(out) :: c
    character(len=64)   :: tok1, tok2
    character(len=1024) :: rest
    integer :: s1, s2
    s1 = index(trim(l), ' ')
    if (s1 == 0) call die('MALFORMED HEADER')
    tok1 = l(1:s1-1)
    rest = adjustl(l(s1+1:))
    s2 = index(trim(rest), ' ')
    if (s2 == 0) call die('MALFORMED HEADER')
    tok2 = rest(1:s2-1)
    c = adjustl(rest(s2+1:))
    if (trim(tok1) /= 'WOPR/1') call die('UNSUPPORTED PROTOCOL')
    if (trim(tok2) /= GAME_ID)  call die('WRONG GAME')
    if (trim(c) /= 'NEW' .and. trim(c) /= 'MOVE' .and. trim(c) /= 'QUERY') then
       call die('UNKNOWN COMMAND')
    end if
  end subroutine parse_header

  integer function parse_count(l) result(n)
    character(len=*), intent(in) :: l
    integer :: ios
    n = -1
    if (len_trim(l) < 7 .or. l(1:6) /= 'STATE ') call die('MISSING STATE BLOCK')
    read(l(7:), *, iostat=ios) n
    if (ios /= 0 .or. n < 0) call die('BAD STATE COUNT')
  end function parse_count

  subroutine die(msg)
    character(len=*), intent(in) :: msg
    write(*,'(A)') 'WOPR/1 '//GAME_ID//' OK'
    write(*,'(A)') 'STATE 0'
    write(*,'(A)') 'DISPLAY 0'
    write(*,'(A)') 'STATUS ERROR'
    write(*,'(A)') 'RESULT '//msg
    write(*,'(A)') 'END'
    stop 1
  end subroutine die

end program gtw
