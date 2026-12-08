! ====================================================================
! W.O.P.R. -- WAR OPERATION PLAN RESPONSE
!
! The executive: the program that owns a terminal session and decides
! what the terminal is attached to.  It is a CONNECTION MONITOR, not a
! per-line classifier -- a session is attached to exactly one program
! at a time and everything typed goes to that program, except for a
! small set of reserved words that always mean the monitor.
!
! Falken wrote the games in Fortran, so the machine that runs them is
! Fortran too: one author, one language.  F77/F90 constructs only --
! fixed character buffers, DO loops, SELECT CASE, internal procedures.
!
! It speaks SYSTEM/1.  One request frame in, one response frame out,
! no state kept between calls: the state travels in the STATE block,
! which is this program's COMMAREA.  Anything the executive cannot
! know for itself -- the catalog, the stored game row, DEFCON, the
! clearance floor, the surface -- arrives in a FACTS block every turn,
! because all of it is mutable behind the executive's back.
!
! It reaches the games and the dialogue processor by ending a turn
! with a CALL and being resumed with the REPLY.  A move is two calls:
! the human's, then W.O.P.R.'s own.
!
!   REQUEST                          RESPONSE
!   SYSTEM/1 wopr INPUT|CONNECT|TICK SYSTEM/1 wopr OK
!   STATE <n> ...                    STATE <n> ...
!   INPUT <line>                     DISPLAY <n> ...
!   FACTS <n> ...                    [FEED <n> ...]
!   [REPLY <peer> <st> <n> ...]      [CALL <peer> <n> ...]
!   END                              [PROMPT <text> [NOECHO]]
!                                    LINE UP|DROP
!                                    END
!
! THE SCREEN.  The terminal is one stream with one cursor: it shows
! what this program printed and leaves the cursor where the printing
! stopped.  So the layout of a turn is decided here and nowhere else.
! A DISPLAY whose last line is blank leaves the cursor at the start of
! that line; a PROMPT is one more line, and the cursor waits after it
! (LOGON:  Help Logon).  W.O.P.R. skips a line before it answers -- two
! in conversation -- and one after, which is how the film's screen is
! spaced.  A game's own display goes out exactly as the game wrote it.
! A form feed (ASCII 12) clears the tube.  There are no mode tags and
! no usage hints: the film shows none.
!
! THE ENDING.  A game that reaches NO-WIN on the film's terms (tic-tac-
! toe played with zero players, or Global Thermonuclear War run to the
! end) is followed by the launch code found, a dark second, the
! scenario sweep, WINNER:  NONE, a dark screen and GREETINGS PROFESSOR
! FALKEN.  Then the monitor waits; whatever is
! typed next -- HELLO, anything, a bare RETURN -- is answered with A
! STRANGE GAME. and the chess coda.  The sweep is animated (PACK.md):
! frames put down at once and held with SYN, the holds shrinking.  The
! FEED block says what is on the screen after how many character times
! (AT <n> ...), so the NORAD wall can play the same scene in step.
! Every strategy of the sweep is played out before its row is printed
! (play_war): that is where its NONE comes from, and the flights of the
! first rows, the ones slow enough to watch, go to the wall in the FEED.
!
! THE WAR RUNS ON.  Once the strike is away a war does not wait for the
! player.  This program keeps no time (none of the programs does): the
! host's clock sends TICK, and the war the terminal is attached to moves
! one engine tick.  Every third tick -- as far as a typed line lets it
! run -- the game's screen goes up: the strike picture as it stands,
! put down at once over the last one, with the clock and what landed in
! between on its war's row.  The tick that ends the war is followed by
! the ending, as a typed line's would be.  A tick with nothing to move
! says nothing.
!
! The STATE block is opaque to the host with ONE documented exception:
! its first line is a header the host reads.
!
!   MODE <FRONT-DOOR|JOSHUA|GAME|NORAD-OPS> <program|-> <PENDING|-> <BACKDOOR|->
!
! The host needs the mode to render the session (a reconnecting
! terminal must not be re-greeted with LOGON:), the pending flag to
! redact an access code out of the event log before it is written, and
! the backdoor flag because the moment it flips is the moment the
! session is authenticated and the processor's history must be seeded
! with the greeting just given.  This is the same relationship PACK.md
! already states for a mount's CALL payload: for a mount, the host is
! acting as the program's own I/O, so the first line is host-visible
! while the rest stays the program's business.
! ====================================================================
program wopr
   implicit none

   ! --- limits -----------------------------------------------------
   integer, parameter :: LL    = 1024   ! one card image
   integer, parameter :: MAXST = 400    ! STATE lines in or out
   integer, parameter :: MAXFC = 200    ! FACTS lines
   ! Tic-tac-toe playing itself is 160 boards of 22 lines, and the
   ! sweep follows it in the same answer.
   integer, parameter :: MAXRP = 4800   ! REPLY payload lines
   integer, parameter :: MAXOU = 4800   ! DISPLAY lines out
   ! The ending's beats (two to four a strategy, and tic-tac-toe's 160
   ! boards before them), and a line for every flight of the strategies
   ! slow enough to watch: twenty of them, MAXFL flights at the most.
   integer, parameter :: MAXFD = 1600   ! FEED lines out
   integer, parameter :: MAXGM = 24     ! catalog slots
   integer, parameter :: MAXIN = 48     ! interpretations, all slots
   integer, parameter :: MAXCP = 8      ! CALL payload lines
   integer, parameter :: MAXIM = 48     ! IMPACT lines held between reports
   integer, parameter :: IAT   = 41     ! the war's row: IMPACT starts here (GTW)

   integer, parameter :: LOGON_LOCK_LIMIT = 3
   ! A war's report is put on the screen every third tick of the host's
   ! clock: the three ticks a typed line lets it run.
   integer, parameter :: TICK_REPORT = 3

   ! --- the request ------------------------------------------------
   character(len=LL) :: rq_verb
   character(len=LL) :: rq_input
   logical           :: rq_has_input

   character(len=LL) :: rp_peer, rp_status
   integer           :: rp_n
   character(len=LL) :: rp_line(MAXRP)
   logical           :: rq_has_reply

   ! --- the COMMAREA ------------------------------------------------
   character(len=LL) :: st_mode      ! FRONT-DOOR | JOSHUA | GAME | NORAD-OPS
   character(len=LL) :: st_program   ! the attached game's id, or '-'
   character(len=LL) :: st_parent    ! JOSHUA | NORAD-OPS
   integer           :: st_backdoor  ! 0 | 1
   character(len=LL) :: st_pending   ! callsign awaiting an access code, or '-'
   integer           :: st_failures  ! consecutive bad access codes
   integer           :: st_turns     ! lines this session has sent to Joshua
   character(len=LL) :: st_phase     ! continuation tag, or '-'
   character(len=LL) :: st_pa1, st_pa2
   integer           :: st_nhold
   character(len=LL) :: st_hold(MAXOU)
   ! The ending is waiting for the professor's answer: the game it ended
   ! (gtw | tictactoe), or '-'.
   character(len=LL) :: st_ending
   ! The war running on by itself: ticks since its report was last on
   ! the screen, and what landed meanwhile (the game's IMPACT lines, as
   ! it wrote them), held for the next report.
   integer           :: st_ticks
   integer           :: st_nimp
   character(len=LL) :: st_imp(MAXIM)

   ! --- the facts ---------------------------------------------------
   character(len=LL) :: fc_surface, fc_room
   integer           :: fc_defcon, fc_clearance
   logical           :: fc_haverow
   character(len=LL) :: fc_rowid, fc_rowstat, fc_rowinterp
   integer           :: fc_rowturn
   ! The room's last game once it is no longer PLAYING.  A row that has
   ! reached a terminal status is not in GAMEROW at all, so without this
   ! the executive cannot tell "the war you were in ended" from "there was
   ! never a game", and answered both NO GAME IN PROGRESS.
   logical           :: fc_haveended
   character(len=LL) :: fc_endedid, fc_endedstat

   integer           :: n_game
   character(len=LL) :: gm_id(MAXGM), gm_state(MAXGM), gm_flag(MAXGM)
   character(len=LL) :: gm_title(MAXGM), gm_abbrev(MAXGM), gm_syntax(MAXGM)
   logical           :: gm_selfres(MAXGM)

   integer           :: n_interp
   character(len=LL) :: in_game(MAXIN), in_name(MAXIN), in_author(MAXIN)

   ! --- the response ------------------------------------------------
   integer           :: n_out
   character(len=LL) :: out_line(MAXOU)
   character(len=LL) :: out_prompt
   logical           :: out_noecho      ! the answer to the PROMPT is not echoed
   logical           :: out_drop        ! hang up when this has been said
   integer           :: out_trail       ! lines left after the answer (the last holds the cursor)
   integer           :: out_lead        ! lines skipped before the answer, or -1: the usual
   ! The FEED block: what the instruments should show, and when, in tenths
   ! of a character time from the start of this answer.
   integer           :: n_feed
   integer           :: fd_at(MAXFD)
   character(len=80) :: fd_what(MAXFD)
   ! The line clock: what the answer so far costs the line, in tenths of
   ! a character time, counted up to (not including) line clk_line.
   integer           :: clk_line, clk_tenths, clk_level
   integer           :: pd_first        ! where the last payload display began
   logical           :: raw_first       ! the turn opens with a game's own display
   logical           :: raw_last        ! ...and ends with one
   character(len=LL) :: mode_in         ! what the terminal was attached to on the way in
   character(len=LL) :: call_peer
   integer           :: n_callp
   character(len=LL) :: call_pay(MAXCP)

   ! --- W.O.P.R.'s own voice ---------------------------------------
   ! The film's on-screen misspelling INDENTIFICATION is reproduced
   ! deliberately, as it was in the harness this replaces (fidelity
   ! audit 2026-08-03, real-wopr#161).
   character(len=*), parameter :: LOGON_REJECT_1 = &
      'INDENTIFICATION NOT RECOGNIZED BY SYSTEM'
   character(len=*), parameter :: LOGON_REJECT_2 = '--CONNECTION TERMINATED--'
   character(len=*), parameter :: BACKDOOR_GREETING = 'GREETINGS PROFESSOR FALKEN.'
   character(len=*), parameter :: HELP_NOT_AVAILABLE = 'HELP NOT AVAILABLE'
   character(len=*), parameter :: HELP_GAMES_1 = &
      "'GAMES' REFERS TO MODELS, SIMULATIONS AND GAMES"
   character(len=*), parameter :: HELP_GAMES_2 = &
      'WHICH HAVE TACTICAL AND STRATEGIC APPLICATIONS.'
   character(len=*), parameter :: CHESS_CODA = 'HOW ABOUT A NICE GAME OF CHESS?'
   character(len=*), parameter :: NOWIN_RESULT = &
      'A STRANGE GAME. THE ONLY WINNING MOVE IS NOT TO PLAY.'
   character(len=*), parameter :: NOWIN_1 = 'A STRANGE GAME.'
   character(len=*), parameter :: NOWIN_2 = 'THE ONLY WINNING MOVE IS'
   character(len=*), parameter :: NOWIN_3 = 'NOT TO PLAY.'
   ! On the wall at the end the greeting has no full stop (F09); the
   ! terminal's first greeting has one.  This is the wall's.
   character(len=*), parameter :: FALKEN_AGAIN = 'GREETINGS PROFESSOR FALKEN'
   character(len=*), parameter :: VERDICT = 'WINNER:  NONE'
   character(len=*), parameter :: NOT_IMPLEMENTED = &
      'NOT YET IMPLEMENTED. SEE docs/contributing.md TO CLAIM IT.'
   character(len=*), parameter :: CORE_TIMEOUT_TEXT = &
      'WOPR CORE UNRESPONSIVE. REQUEST TERMINATED.'
   character(len=*), parameter :: CORE_BUSY_TEXT = &
      'ALL WOPR PROCESSORS COMMITTED. STAND BY.'
   character(len=*), parameter :: ACCESS_CODE_PROMPT = 'ACCESS CODE:'
   ! A banner, printed underlined, and the reason beneath it. The
   ! indentation is how it appears on screen, so it is part of the text
   ! rather than formatting of this file.
   character(len=*), parameter :: IMPROPER_1 = '       ** IMPROPER REQUEST **'
   character(len=*), parameter :: NO_GAME = 'NO GAME IN PROGRESS.'
   character(len=*), parameter :: LOGON_PROMPT = 'LOGON:'
   ! Form feed: the tube is cleared and the next character lands top left.
   character(len=1), parameter :: FF = achar(12)
   ! Shift-out / shift-in: what lies between is drawn, not typed -- the
   ! line sends it at its drawing speed rather than its typing speed.
   character(len=1), parameter :: SO = achar(14), SI = achar(15)
   ! DC2 ... DC4: what lies between is underlined (PACK.md).
   character(len=1), parameter :: UL_ON = achar(18), UL_OFF = achar(20)
   ! SYN: the line idles one character time, printing nothing.  Held
   ! pictures are made of it.
   character(len=1), parameter :: SYN = achar(22)

   ! The strategy sweep W.O.P.R. self-plays at the climax. Screen order,
   ! spellings verbatim from the source of record -- see the note above
   ! the table itself.
   integer, parameter :: N_SCENARIO = 157
   character(len=22) :: SCENARIO(N_SCENARIO)
   include 'scenarios.inc'
   ! Where each of them is fought, between whom and with how much -- see
   ! the note above the table itself.
   include 'theatres.inc'
   ! No war stays where it began.  Once warheads are in the air anywhere
   ! the two powers' own follow them: this many each, this many a salvo.
   integer, parameter :: ESCALATE = 10, ESC_SALVO = 5

   ! --- a strategy's war (play_war) ----------------------------------
   ! Its flights in the order they were fired: from which place, for
   ! which, in which salvo.  The first MAXFL are kept, for the wall; a
   ! war in the table has forty-four at the most.
   integer, parameter :: MAXFL = 48
   integer           :: wr_n, wr_salvos
   integer           :: wr_from(MAXFL), wr_to(MAXFL), wr_salvo(MAXFL)
   integer           :: wr_aimed(N_PLACE)    ! 1: a warhead is on its way there
   integer           :: wr_turn(N_REGION)    ! the place that launched last
   integer           :: wr_mark(N_REGION)    ! the place aimed at last
   integer           :: wr_fought(N_REGION)  ! 1: a side in this war

   call main()

contains

   subroutine main()
      call reset_state()
      call reset_facts()
      n_out = 0
      out_prompt = '-'
      out_noecho = .false.
      out_drop = .false.
      out_trail = 2
      out_lead = -1
      n_feed = 0
      pd_first = 1
      clk_line = 1
      clk_tenths = 0
      clk_level = 0
      raw_first = .false.
      raw_last = .false.
      call_peer = '-'
      n_callp = 0

      call read_request()
      mode_in = st_mode

      if (rq_has_reply) then
         call resume_call()
      else if (trim(rq_verb) == 'CONNECT') then
         call answer_the_line()
      else if (trim(rq_verb) == 'TICK') then
         call clock_tick()
      else
         call take_line()
      end if

      call write_response()
   end subroutine main

   ! ================================================================
   ! Reading the request
   ! ================================================================
   subroutine read_request()
      character(len=LL) :: line
      character(len=LL) :: state_line(MAXST)
      integer :: ios, n, i

      rq_verb = ' '
      rq_input = ' '
      rq_has_input = .false.
      rq_has_reply = .false.
      rp_peer = '-'
      rp_status = '-'
      rp_n = 0

      read(*, '(A)', iostat=ios) line
      if (ios /= 0) call protocol_error('EMPTY REQUEST')
      if (line(1:9) /= 'SYSTEM/1 ') call protocol_error('BAD HEADER')
      if (trim(word(line, 2)) /= 'wopr') call protocol_error('WRONG PROGRAM')
      rq_verb = word(line, 3)

      read(*, '(A)', iostat=ios) line
      if (ios /= 0) call protocol_error('MISSING STATE')
      if (line(1:6) /= 'STATE ') call protocol_error('MISSING STATE')
      n = to_int(word(line, 2))
      if (n < 0 .or. n > MAXST) call protocol_error('STATE OUT OF RANGE')
      do i = 1, n
         read(*, '(A)', iostat=ios) state_line(i)
         if (ios /= 0) call protocol_error('SHORT STATE BLOCK')
      end do
      call parse_state(state_line, n)

      do
         read(*, '(A)', iostat=ios) line
         if (ios /= 0) call protocol_error('MISSING END')
         if (trim(line) == 'END') exit
         if (line(1:6) == 'INPUT ') then
            rq_input = line(7:)
            rq_has_input = .true.
         else if (trim(line) == 'INPUT') then
            rq_input = ' '
            rq_has_input = .true.
         else if (line(1:6) == 'FACTS ') then
            call read_facts(to_int(word(line, 2)))
         else if (line(1:6) == 'REPLY ') then
            rp_peer = word(line, 2)
            rp_status = word(line, 3)
            rp_n = to_int(word(line, 4))
            if (rp_n < 0 .or. rp_n > MAXRP) call protocol_error('REPLY OUT OF RANGE')
            do i = 1, rp_n
               read(*, '(A)', iostat=ios) rp_line(i)
               if (ios /= 0) call protocol_error('SHORT REPLY BLOCK')
            end do
            rq_has_reply = .true.
         end if
      end do
   end subroutine read_request

   subroutine reset_state()
      st_mode = 'FRONT-DOOR'
      st_program = '-'
      st_parent = 'JOSHUA'
      st_backdoor = 0
      st_pending = '-'
      st_failures = 0
      st_turns = 0
      st_phase = '-'
      st_pa1 = '-'
      st_pa2 = '-'
      st_nhold = 0
      st_ending = '-'
      st_ticks = 0
      st_nimp = 0
   end subroutine reset_state

   ! An empty STATE block is a session that has just come up: the front
   ! door, nothing pending, nothing held. The host never writes this
   ! block, so "no state yet" is how a new session announces itself.
   subroutine parse_state(sl, n)
      character(len=*), intent(in) :: sl(MAXST)
      integer, intent(in) :: n
      character(len=LL) :: key
      integer :: i, held, k

      i = 1
      do while (i <= n)
         key = word(sl(i), 1)
         select case (trim(key))
         case ('MODE')
            st_mode = word(sl(i), 2)
            st_program = word(sl(i), 3)
         case ('PARENT')
            st_parent = word(sl(i), 2)
         case ('BACKDOOR')
            st_backdoor = to_int(word(sl(i), 2))
         case ('PENDING')
            st_pending = word(sl(i), 2)
         case ('FAILURES')
            st_failures = to_int(word(sl(i), 2))
         case ('TURNS')
            st_turns = to_int(word(sl(i), 2))
         case ('PHASE')
            st_phase = rest(sl(i), 2)
         case ('PA1')
            st_pa1 = rest(sl(i), 2)
         case ('PA2')
            st_pa2 = rest(sl(i), 2)
         case ('ENDING')
            st_ending = word(sl(i), 2)
         case ('TICKS')
            st_ticks = to_int(word(sl(i), 2))
         case ('IMPACT')
            held = to_int(word(sl(i), 2))
            st_nimp = 0
            do k = 1, held
               i = i + 1
               if (i > n) call protocol_error('SHORT IMPACT BLOCK')
               if (st_nimp < MAXIM) then
                  st_nimp = st_nimp + 1
                  st_imp(st_nimp) = sl(i)
               end if
            end do
         case ('HOLD')
            held = to_int(word(sl(i), 2))
            st_nhold = 0
            do k = 1, held
               i = i + 1
               if (i > n) call protocol_error('SHORT HOLD BLOCK')
               st_nhold = st_nhold + 1
               st_hold(st_nhold) = sl(i)
            end do
         end select
         i = i + 1
      end do
   end subroutine parse_state

   subroutine reset_facts()
      integer :: i
      fc_surface = '-'
      fc_room = '-'
      fc_defcon = 5
      fc_clearance = 5
      fc_haverow = .false.
      fc_rowid = '-'
      fc_rowstat = '-'
      fc_rowinterp = 'core'
      fc_rowturn = 0
      fc_haveended = .false.
      fc_endedid = '-'
      fc_endedstat = '-'
      n_game = 0
      n_interp = 0
      do i = 1, MAXGM
         gm_abbrev(i) = ' '
         gm_syntax(i) = ' '
         gm_selfres(i) = .false.
      end do
   end subroutine reset_facts

   subroutine read_facts(n)
      integer, intent(in) :: n
      character(len=LL) :: line, key
      integer :: i, ios, g

      if (n < 0 .or. n > MAXFC) call protocol_error('FACTS OUT OF RANGE')
      do i = 1, n
         read(*, '(A)', iostat=ios) line
         if (ios /= 0) call protocol_error('SHORT FACTS BLOCK')
         key = word(line, 1)
         select case (trim(key))
         case ('SURFACE')
            fc_surface = word(line, 2)
         case ('ROOM')
            fc_room = word(line, 2)
         case ('DEFCON')
            fc_defcon = to_int(word(line, 2))
         case ('CLEARANCE')
            fc_clearance = to_int(word(line, 2))
         case ('GAMEROW')
            fc_haverow = .true.
            fc_rowid = word(line, 2)
            fc_rowstat = word(line, 3)
            fc_rowturn = to_int(word(line, 4))
            fc_rowinterp = word(line, 5)
         case ('ENDEDROW')
            fc_haveended = .true.
            fc_endedid = word(line, 2)
            fc_endedstat = word(line, 3)
         case ('GAME')
            if (n_game >= MAXGM) call protocol_error('CATALOG TOO LARGE')
            n_game = n_game + 1
            gm_id(n_game) = word(line, 2)
            gm_state(n_game) = word(line, 3)
            gm_flag(n_game) = word(line, 4)
            gm_title(n_game) = rest(line, 5)
         case ('ABBREV')
            g = game_index(word(line, 2))
            if (g > 0) gm_abbrev(g) = word(line, 3)
         case ('SYNTAX')
            g = game_index(word(line, 2))
            if (g > 0) gm_syntax(g) = rest(line, 3)
         case ('SELFRES')
            g = game_index(word(line, 2))
            if (g > 0) gm_selfres(g) = .true.
         case ('INTERP')
            if (n_interp >= MAXIN) call protocol_error('TOO MANY INTERPRETATIONS')
            n_interp = n_interp + 1
            in_game(n_interp) = word(line, 2)
            in_name(n_interp) = word(line, 3)
            in_author(n_interp) = word(line, 4)
         end select
      end do
   end subroutine read_facts

   ! ================================================================
   ! Taking a line: the monitor's decision
   ! ================================================================
   subroutine take_line()
      character(len=LL) :: raw, up, key

      ! A new line from the terminal abandons any continuation still
      ! recorded in the COMMAREA. One can be left there when the host
      ! could not reach the peer at all -- a pool with nothing free, a
      ! core that never came back -- and the answer never arrived. The
      ! turn it belonged to is over either way, and a stale PHASE would
      ! otherwise be resumed into by the NEXT turn's reply.
      st_phase = '-'
      st_pa1 = '-'
      st_pa2 = '-'
      st_nhold = 0

      raw = trim(adjustl(rq_input))
      up = upcase(raw)
      ! The monitor's own words are read from a copy with every run of
      ! blanks or tabs made one blank: LIST  GAMES is LIST GAMES.  What
      ! goes on to a game or to Joshua is the line as it was typed.
      key = squeeze(up)

      ! The ending asked nothing, and anything typed answers it.
      if (trim(st_ending) /= '-') then
         call closing()
         return
      end if

      if (trim(st_mode) == 'FRONT-DOOR') then
         call front_door(raw, key)
         return
      end if

      ! Reserved words outrank whatever the session is attached to.
      if (reserved(raw, key)) return

      select case (trim(st_mode))
      case ('GAME')
         call game_line(up)
      case ('NORAD-OPS')
         ! NORAD staff not knowing the backdoor is the plot. One who
         ! does know it types the word and gets Joshua, from the
         ! console, which is the film -- not a convenience.
         if (trim(key) == 'JOSHUA' .or. trim(key) == 'LOGON JOSHUA') then
            call open_backdoor()
            return
         end if
         call ask('norad', trim(up), 'NORAD', '-', '-')
      case default
         call converse(raw)
      end select
   end subroutine take_line

   ! ----------------------------------------------------------------
   ! Nothing reaches a program until the door opens.
   !
   ! The film's front door: only the JOSHUA backdoor, or a roster logon
   ! on a NORAD terminal, gets past it. Reserved words do not work here
   ! -- except the two the film shows David using before he is ever
   ! admitted. He reads the HELP GAMES definition and then the whole
   ! games list while still locked out, and that pre-auth scroll is how
   ! he finds Falken's Maze.
   ! ----------------------------------------------------------------
   subroutine front_door(raw, up)
      character(len=*), intent(in) :: raw, up

      ! Checked first so a pending access-code prompt is abandoned --
      ! not matched as the code -- before the bare-JOSHUA branch fires.
      if (logon_line(raw, up)) return

      if (trim(up) == 'JOSHUA' .or. trim(up) == 'LOGON JOSHUA') then
         call open_backdoor()
         return
      end if
      if (trim(up) == 'LIST GAMES') then
         call say_catalog()
         return
      end if
      if (trim(up) == 'HELP GAMES') then
         ! The film asks again after HELP LOGON and does not after HELP
         ! GAMES: the definition is followed by a bare cursor, two lines
         ! down, and LIST GAMES is typed there.
         call emit(HELP_GAMES_1)
         call emit(HELP_GAMES_2)
         out_trail = 3
         return
      end if
      if (trim(up) == 'HELP' .or. up(1:5) == 'HELP ') then
         call emit(HELP_NOT_AVAILABLE)
         out_prompt = LOGON_PROMPT
         return
      end if
      if (len_trim(up) == 0) then
         ! RETURN on its own identifies nobody.  Ask again rather than
         ! hang up on a slip of the finger.
         out_prompt = LOGON_PROMPT
         return
      end if
      call say_rejection()
   end subroutine front_door

   ! ----------------------------------------------------------------
   ! The line has just come up.  The system speaks first: a terminal at
   ! the front door is asked to identify itself.  A line that comes back
   ! up on a session already past the door (a resync) is told nothing --
   ! asking it to log on again would be a lie about where it is.
   ! ----------------------------------------------------------------
   subroutine answer_the_line()
      if (trim(st_mode) == 'FRONT-DOOR') out_prompt = LOGON_PROMPT
   end subroutine answer_the_line

   ! ----------------------------------------------------------------
   ! Monitor commands. Returns .true. when the line was one -- the
   ! caller then hands anything else to the attached program untouched.
   ! ----------------------------------------------------------------
   logical function reserved(raw, up) result(took)
      character(len=*), intent(in) :: raw, up
      character(len=LL) :: arg, gid, sel
      integer :: g, k

      took = .true.
      if (logon_line(raw, up)) return

      if (trim(up) == 'LIST GAMES') then
         call say_catalog()
         return
      end if
      if (trim(up) == 'HELP GAMES') then
         ! A definition, not a catalog: in the film they are two
         ! different answers, and the door serves both of them.
         call emit(HELP_GAMES_1)
         call emit(HELP_GAMES_2)
         return
      end if
      if (up(1:5) == 'LIST ') then
         ! LIST <TITLE> is the one door into a slot's interpretations.
         ! Anything naming no slot falls through -- the attached
         ! program owns the line, exactly as before.
         arg = trim(adjustl(up(6:)))
         g = match_slot(arg)
         if (g > 0) then
            if (trim(gm_state(g)) /= 'IMPLEMENTED') then
               call emit(trim(gm_title(g)))
               call emit(NOT_IMPLEMENTED)
            else
               call say_interpretations(g)
            end if
            return
         end if
      end if
      ! Tic-tac-toe answers HELP itself: the grid with its nine
      ! positions numbered, then the game where it was.  Every other
      ! game still gets the monitor's answer.
      if (trim(up) == 'HELP' .and. trim(st_mode) == 'GAME' .and. &
          trim(st_program) == 'tictactoe') then
         took = .false.
         return
      end if
      if (trim(up) == 'HELP' .or. up(1:5) == 'HELP ') then
         call emit(HELP_NOT_AVAILABLE)
         return
      end if
      if (up(1:4) == 'NEW ') then
         ! The operator console is observational (E11): it displays a
         ! simulation, it does not attach to one. Falling through gives
         ! the console's own refusal rather than a special case here.
         if (trim(st_mode) == 'NORAD-OPS') then
            took = .false.
            return
         end if
         ! The whole argument may be a title (NEW GLOBAL THERMONUCLEAR
         ! WAR), started as it stands; otherwise the first word is the
         ! slot's id and the rest picks an interpretation.
         arg = trim(adjustl(up(5:)))
         g = match_slot(arg)
         if (g > 0) then
            call new_game(trim(gm_id(g)), '-')
            return
         end if
         k = index(trim(arg), ' ')
         if (k == 0) then
            gid = arg
            sel = '-'
         else
            gid = arg(1:k-1)
            sel = trim(adjustl(arg(k+1:)))
            if (len_trim(sel) == 0) sel = '-'
         end if
         ! A line that names no game, typed into one, is the game's:
         ! New York at the war's target prompt is a city, not NEW YORK.
         if (game_index(locase(gid)) <= 0 .and. trim(st_mode) == 'GAME') then
            took = .false.
            return
         end if
         call new_game(locase(gid), sel)
         return
      end if
      if (trim(up) == 'QUIT') then
         call quit_game()
         return
      end if
      if (trim(up) == 'STATUS') then
         call say_status()
         return
      end if
      took = .false.
   end function reserved

   ! ----------------------------------------------------------------
   ! The roster logon, from wherever the session happens to be.
   !
   ! A logon changes what the terminal is attached to, which is
   ! precisely what makes a word reserved: an operator who took the
   ! backdoor to play must be able to log back on, and a NORAD user who
   ! tried JOSHUA first must be able to reach the console at all.
   ! ----------------------------------------------------------------
   logical function logon_line(raw, up) result(took)
      character(len=*), intent(in) :: raw, up
      character(len=LL) :: callsign

      took = .true.
      if (trim(st_pending) /= '-') then
         if (trim(up) == 'JOSHUA' .or. trim(up) == 'LOGON JOSHUA') then
            ! The backdoor abandons an in-flight operator logon with no
            ! failure increment -- otherwise the next line is swallowed
            ! as a wrong access code against stale state.
            st_pending = '-'
            took = .false.
            return
         end if
         ! The access code is arbitrary text: catch it before the
         ! attached program does, or a game eats the operator's code.
         call ask('roster', 'CODE '//trim(st_pending)//' '//trim(upcase(adjustl(raw))), &
                  'CODE', trim(st_pending), '-')
         return
      end if
      if (trim(up) == 'LOGON' .or. &
          (up(1:6) == 'LOGON ' .and. trim(up) /= 'LOGON JOSHUA')) then
         if (up(1:6) == 'LOGON ') then
            callsign = trim(adjustl(up(7:)))
         else
            callsign = ' '
         end if
         ! One rejection for every failure mode -- no roster leakage,
         ! and the home terminal stays byte-identical to today.
         if (trim(fc_surface) /= 'norad-terminal' .or. len_trim(callsign) == 0 &
             .or. st_failures >= LOGON_LOCK_LIMIT) then
            call say_rejection()
            return
         end if
         call ask('roster', 'HAS '//trim(callsign), 'HAS', trim(callsign), '-')
         return
      end if
      took = .false.
   end function logon_line

   ! ----------------------------------------------------------------
   ! Attached to a game: everything typed is the game's, including
   ! lines Joshua would recognise. Routing is by attachment, not by
   ! inspecting the line, which is why no game declares a move pattern.
   ! ----------------------------------------------------------------
   subroutine game_line(up)
      character(len=*), intent(in) :: up

      if (.not. fc_haverow .or. trim(fc_rowid) /= trim(st_program)) then
         ! The row vanished or changed under us (a hub tick, another
         ! surface). Detach rather than move a game we are not on -- but
         ! first say what became of it, when the facts still say
         ! (real-wopr#209).  Order matters: detach clears st_program,
         ! which is what ended_verdict matches the ended row against.
         if (.not. ended_verdict()) call emit(NO_GAME)
         call detach()
         return
      end if
      if (len_trim(up) == 0) then
         ! A bare Enter is not a move, so it must not be refused like
         ! one: MOVE with an empty INPUT fails as an invalid move, and
         ! QUERY reads the board back without asking anything.
         call ask(trim(st_program), 'QUERY', 'QUERY', trim(st_program), '-')
         return
      end if
      call ask(trim(st_program), 'MOVE '//trim(up), 'MOVE1', trim(st_program), '-')
   end subroutine game_line

   ! ----------------------------------------------------------------
   ! The war ended without us.
   !
   ! The room hub drives a simulation on its own ticks, so the game a
   ! terminal is attached to can reach NO-WIN between one line and the
   ! next.  The row leaves the facts when it stops being PLAYING, and
   ! ENDEDROW is what is left of it.  The film's verdict belongs to that
   ! player as much as to the one whose own move ended the war
   ! (real-wopr#209), so it is spoken here rather than NO GAME IN
   ! PROGRESS.  Keyed exactly as resume_move keys it: a war gets the
   ! whole ending (the sweep, the greeting, the verdict once answered) --
   ! the scene is this player's whether or not their own line ended the
   ! war -- and any other game's NO-WIN gets the sentence.  Any other
   ! terminal status is still NO GAME IN PROGRESS.: a finished hand of
   ! hearts has no verdict to speak.
   ! ----------------------------------------------------------------
   logical function ended_verdict() result(spoke)
      spoke = .false.
      if (.not. fc_haveended) return
      if (trim(fc_endedid) /= trim(st_program)) return
      if (trim(fc_endedstat) /= 'NO-WIN') return
      spoke = .true.
      if (ends_the_film(st_program)) then
         call run_ending(trim(st_program))
         return
      end if
      call emit(NOWIN_1)
      call emit(NOWIN_2)
      call emit(NOWIN_3)
   end function ended_verdict

   ! ----------------------------------------------------------------
   ! The host's clock: the war moves one engine tick without being
   ! asked.  Only a war (runs_on) and only the one this terminal is
   ! attached to; anything else is left exactly as it was and nothing
   ! is said.  A war that ended without this line -- the room hub, or
   ! another terminal in the room -- gets its ending here, as the next
   ! typed line would have (real-wopr#209), so the scene is not left
   ! waiting for a keystroke.
   ! ----------------------------------------------------------------
   subroutine clock_tick()
      st_phase = '-'
      st_pa1 = '-'
      st_pa2 = '-'
      st_nhold = 0
      if (trim(st_ending) /= '-') return
      if (trim(st_mode) /= 'GAME') return
      if (.not. runs_on(st_program)) return
      if (.not. fc_haverow .or. trim(fc_rowid) /= trim(st_program)) then
         if (ended_verdict()) call detach()
         return
      end if
      call ask(trim(st_program), 'MOVE', 'TICK', trim(st_program), '-')
   end subroutine clock_tick

   ! The tick came back.  Nobody asked for it, so nothing goes wrong
   ! out loud: a busy or slow core is a tick missed, and a row that
   ! changed under the host is the next tick's business.
   subroutine resume_tick()
      character(len=LL) :: status

      if (trim(rp_status) /= 'OK') return
      if (rp_n >= 1 .and. trim(rp_line(1)) == 'GONE') return
      status = payload_field('STATUS')
      st_ticks = st_ticks + 1
      if (terminal_status(status)) then
         call emit_report()
         call pass_game_feed()
         if (trim(status) == 'NO-WIN' .and. ends_the_film(st_pa1)) then
            call run_ending(trim(st_pa1))
         else
            call detach()
         end if
         return
      end if
      if (st_ticks < TICK_REPORT) then
         call hold_impact()
         return
      end if
      call emit_report()
   end subroutine resume_tick

   ! The war's screen as the game drew it, with what landed since the
   ! last one on its war's row: GAME TIME ELAPSED, then IMPACT from
   ! column IAT, which is blank when nothing landed this tick.
   subroutine emit_report()
      integer :: first, count, i
      character(len=LL) :: line
      call payload_display(first, count)
      pd_first = n_out + 1
      do i = 0, count - 1
         line = rp_line(first + i)
         if (line(1:18) == 'GAME TIME ELAPSED:') then
            line = line(1:IAT-1)//merged_impact(line(IAT:))
         end if
         call emit_raw(trim(line))
      end do
      st_nimp = 0
      st_ticks = 0
   end subroutine emit_report

   ! The war row's IMPACT: the names held from the quiet ticks, then
   ! this tick's, each once, as many as the rest of an 80-column row
   ! holds.  What does not fit is still marked on the game's maps.
   function merged_impact(row) result(out)
      character(len=*), intent(in) :: row
      character(len=LL) :: out
      integer, parameter :: WIDE = 79 - IAT + 1
      character(len=LL) :: names(4 * MAXIM), s, nm
      integer :: nn, k, j, p
      logical :: dup
      nn = 0
      do k = 1, st_nimp + 1
         if (k <= st_nimp) then
            s = st_imp(k)
         else
            s = row
         end if
         if (s(1:7) /= 'IMPACT:') cycle
         s = s(8:)
         do
            s = adjustl(s)
            if (len_trim(s) == 0) exit
            p = index(trim(s), '  ')
            if (p == 0) then
               nm = s
               s = ''
            else
               nm = s(1:p-1)
               s = s(p+2:)
            end if
            dup = .false.
            do j = 1, nn
               if (trim(names(j)) == trim(nm)) dup = .true.
            end do
            if (.not. dup .and. nn < size(names)) then
               nn = nn + 1
               names(nn) = nm
            end if
         end do
      end do
      out = ''
      if (nn == 0) return
      out = 'IMPACT:'
      do j = 1, nn
         if (len_trim(out) + 2 + len_trim(names(j)) > WIDE) exit
         out = trim(out)//'  '//trim(names(j))
      end do
   end function merged_impact

   ! A tick not shown: keep its IMPACT for the screen that comes next.
   subroutine hold_impact()
      integer :: first, count, i
      character(len=LL) :: line
      call payload_display(first, count)
      do i = 0, count - 1
         line = rp_line(first + i)
         if (line(1:18) /= 'GAME TIME ELAPSED:') cycle
         if (line(IAT:IAT+6) /= 'IMPACT:') cycle
         if (st_nimp >= MAXIM) exit
         st_nimp = st_nimp + 1
         st_imp(st_nimp) = line(IAT:)
      end do
   end subroutine hold_impact

   subroutine converse(raw)
      character(len=*), intent(in) :: raw
      st_turns = st_turns + 1
      call ask('joshua', 'CHAT '//trim(raw), 'CHAT', '-', '-')
   end subroutine converse

   ! ================================================================
   ! Being resumed with an answer
   ! ================================================================
   subroutine resume_call()
      character(len=LL) :: phase

      phase = st_phase
      st_phase = '-'
      select case (trim(phase))
      case ('HAS');      call resume_has()
      case ('CODE');     call resume_code()
      case ('NEWGAME');  call resume_new()
      case ('MOVE1');    call resume_move(.true.)
      case ('MOVE2');    call resume_move(.false.)
      case ('QUERY');    call resume_query()
      case ('TICK');     call resume_tick()
      case ('QUIT');     call resume_quit()
      case ('CHAT');     call resume_chat()
      case ('CHATNEW');  call resume_new()
      case ('NORAD');    call resume_norad()
      case default
         call protocol_error('REPLY WITH NO CONTINUATION')
      end select
   end subroutine resume_call

   subroutine resume_has()
      if (trim(rp_status) /= 'OK' .or. rp_n < 1 .or. trim(rp_line(1)) /= 'YES') then
         call say_rejection()
         return
      end if
      st_pending = st_pa1
      out_prompt = ACCESS_CODE_PROMPT
      out_noecho = .true.
   end subroutine resume_has

   subroutine resume_code()
      st_pending = '-'
      if (trim(rp_status) /= 'OK' .or. rp_n < 1 .or. trim(rp_line(1)) /= 'ACCEPT') then
         st_failures = st_failures + 1
         call say_rejection()
         return
      end if
      ! Clearance replaces whatever the terminal was on rather than
      ! layering over it: this console now IS the operator's, and an
      ! operator who detaches must land on the console, never in
      ! Joshua. A game the session was attached to keeps running in the
      ! store -- the console can still watch it and end it, which is
      ! all E11 lets it do.
      call need_lines(2)
      st_mode = 'NORAD-OPS'
      st_parent = 'NORAD-OPS'
      st_program = '-'
      call emit('CLEARANCE ACCEPTED - '//trim(st_pa1)//' LEVEL '//trim(rp_line(2)))
      call emit('DEFCON '//trim(itoa(fc_defcon))//'. READY.')
   end subroutine resume_code

   subroutine resume_new()
      ! Whatever Joshua said before asking for the attach belongs on
      ! the screen first, and stays there whether or not the attach
      ! could be made.
      call flush_hold(.false.)
      if (core_failed(trim(st_pa1))) return
      call need_lines(1)
      call attach(trim(st_pa1))
      if (trim(rp_line(1)) == 'EXISTING') then
         call blank()
         call emit('SIMULATION ALREADY IN PROGRESS')
      end if
      ! The game's opening screen, as the game drew it.  Nothing is
      ! added underneath: the film prints no usage line, and the cursor
      ! belongs wherever the game stopped (PLEASE CHOOSE ONE:  2).
      call emit_payload_display(.true.)
   end subroutine resume_new

   ! A move is two calls: the human's, then W.O.P.R.'s own. `first`
   ! says which one just came back.
   subroutine resume_move(first)
      logical, intent(in) :: first
      character(len=LL) :: status, result_line
      integer :: g
      logical :: selfres

      call flush_hold(.true.)
      if (core_failed(trim(st_pa1))) return
      if (rp_n >= 1 .and. trim(rp_line(1)) == 'GONE') then
         ! The row vanished or changed between the facts this turn was
         ! decided on and the lock the host took to act on them.
         call detach()
         call blank()
         call emit(NO_GAME)
         return
      end if
      status = payload_field('STATUS')
      result_line = payload_field('RESULT')
      g = game_index(st_pa1)
      selfres = .false.
      if (g > 0) selfres = gm_selfres(g)

      if (first .and. trim(status) == 'PLAYING' .and. .not. selfres) then
         ! W.O.P.R. plays its own side: after a human move that leaves
         ! the game PLAYING, invoke the engine with INPUT omitted.
         ! Self-resolving games answer every non-human seat inside the
         ! human's move, so they opt out: an inputless MOVE either dies
         ! (hearts, poker) or plays the human's own next move for them
         ! (black jack, the maze).
         call hold_payload_display()
         call ask(trim(st_pa1), 'MOVE', 'MOVE2', trim(st_pa1), '-')
         return
      end if

      call emit_payload_display(.true.)
      call pass_game_feed()

      ! The film's climax: a war run to the end, or tic-tac-toe played by
      ! nobody, is followed by every other strategy W.O.P.R. knows.
      if (trim(status) == 'NO-WIN' .and. ends_the_film(st_pa1)) then
         call run_ending(trim(st_pa1))
         return
      end if
      if (len_trim(result_line) > 0) then
         call blank()
         if (trim(status) == 'NO-WIN' .and. trim(result_line) == NOWIN_RESULT) then
            ! Every game reaching NO-WIN says the same sentence, so the
            ! three-line form is keyed on the sentence, not the id.
            call emit(NOWIN_1)
            call emit(NOWIN_2)
            call emit(NOWIN_3)
         else
            call emit(trim(result_line))
         end if
      end if
      if (terminal_status(status)) call detach()
   end subroutine resume_move

   subroutine resume_query()
      if (core_failed(trim(st_pa1))) return
      if (rp_n >= 1 .and. trim(rp_line(1)) == 'GONE') then
         call detach()
         call blank()
         call emit(NO_GAME)
         return
      end if
      call emit_payload_display(.true.)
   end subroutine resume_query

   subroutine resume_quit()
      if (core_failed(trim(st_pa1))) return
      call need_lines(1)
      if (trim(rp_line(1)) /= 'DONE') then
         call blank()
         call emit(NO_GAME)
         return
      end if
      call detach()
      call blank()
      if (rp_n >= 2) then
         call emit(trim(upcase(rp_line(2)))//' TERMINATED.')
      else
         call emit(trim(upcase(st_pa1))//' TERMINATED.')
      end if
   end subroutine resume_quit

   subroutine resume_chat()
      character(len=LL) :: start_id

      if (trim(rp_status) /= 'OK') then
         call emit(CORE_TIMEOUT_TEXT)
         return
      end if
      start_id = payload_field('START')
      if (trim(start_id) == '-' .or. len_trim(start_id) == 0) then
         call emit_payload_display(.false.)
         return
      end if
      ! Joshua ASKS; the monitor decides. Joshua never reaches a game
      ! itself -- that is the film's argument, in the architecture --
      ! and the request goes through the same gate a typed NEW does,
      ! so an unknown or unimplemented title is refused here exactly as
      ! it would be if a person had typed it.
      !
      ! The monitor also declines outright when the terminal is not
      ! attached to Joshua. A console is observational (E11) and
      ! nothing gets a game past the front door, so a start request
      ! arriving in either mode is answered with what Joshua said and
      ! nothing else. No production path reaches Joshua from those
      ! modes today; the refusal lives here so that Joshua's say-so is
      ! never what decides it.
      if (trim(st_mode) /= 'JOSHUA') then
         call emit_payload_display(.false.)
         return
      end if
      call hold_payload_display()
      call new_game_held(locase(start_id))
   end subroutine resume_chat

   subroutine resume_norad()
      if (trim(rp_status) /= 'OK') then
         call emit(CORE_TIMEOUT_TEXT)
         return
      end if
      call emit_payload_display(.false.)
   end subroutine resume_norad

   ! ================================================================
   ! Starting a game
   ! ================================================================
   subroutine new_game(gid, sel)
      character(len=*), intent(in) :: gid, sel
      call new_game_common(gid, sel, .false.)
   end subroutine new_game

   subroutine new_game_held(gid)
      character(len=*), intent(in) :: gid
      call new_game_common(gid, '-', .true.)
   end subroutine new_game_held

   subroutine new_game_common(gid, sel, held)
      character(len=*), intent(in) :: gid, sel
      logical, intent(in) :: held
      character(len=LL) :: pin
      integer :: g

      g = game_index(gid)
      if (g <= 0) then
         if (held) call flush_hold(.false.)
         call blank()
         call emit('UNKNOWN GAME: '//trim(upcase(gid)))
         return
      end if
      if (trim(gm_state(g)) /= 'IMPLEMENTED') then
         if (held) call flush_hold(.false.)
         call blank()
         call emit(trim(gm_title(g)))
         call emit(NOT_IMPLEMENTED)
         return
      end if
      ! A bare start is always the core interpretation; a selector --
      ! the number, name, or author LIST <TITLE> printed -- picks another.
      if (trim(sel) == '-') then
         pin = 'core'
      else
         pin = resolve_selector(gid, sel)
         if (trim(pin) == '-') then
            if (held) call flush_hold(.false.)
            call blank()
            call emit('UNKNOWN INTERPRETATION: '//trim(sel))
            return
         end if
      end if
      if (held) then
         call ask(trim(gid), 'NEW '//trim(pin), 'CHATNEW', trim(gid), trim(pin))
      else
         call ask(trim(gid), 'NEW '//trim(pin), 'NEWGAME', trim(gid), trim(pin))
      end if
   end subroutine new_game_common

   subroutine quit_game()
      if (.not. fc_haverow) then
         ! QUIT is the same moment as any other line for a war that has
         ! already ended: say what happened to it, then let go.
         if (ended_verdict()) then
            call detach()
         else
            call emit(NO_GAME)
         end if
         return
      end if
      call ask(trim(fc_rowid), 'QUIT', 'QUIT', trim(fc_rowid), '-')
   end subroutine quit_game

   ! ================================================================
   ! W.O.P.R.'s own answers
   ! ================================================================
   ! IDENTIFICATION NOT RECOGNIZED, and then the film does what the
   ! second line says: the connection is terminated.  A dialled line is
   ! dropped.  NORAD's own console is on a leased circuit that has no
   ! carrier to lose, so there the operator is simply asked again.
   subroutine say_rejection()
      call blank()
      call emit(LOGON_REJECT_1)
      call emit(LOGON_REJECT_2)
      if (trim(fc_surface) == 'norad-terminal') then
         if (trim(st_mode) == 'FRONT-DOOR') out_prompt = LOGON_PROMPT
      else
         out_drop = .true.
      end if
   end subroutine say_rejection

   subroutine open_backdoor()
      st_mode = 'JOSHUA'
      st_parent = 'JOSHUA'
      st_program = '-'
      st_backdoor = 1
      ! The screen is wiped before he speaks: whatever the caller typed
      ! at the door is gone, and the greeting stands alone at the top.
      n_out = 0
      call emit(FF//BACKDOOR_GREETING)
   end subroutine open_backdoor

   ! The film's recitation, ending on GLOBAL THERMONUCLEAR WAR after a
   ! blank line. UNLISTED slots stay startable but unrecited; the host
   ! marks which is which, so the recitation order lives in one place.
   subroutine say_catalog()
      integer :: i
      do i = 1, n_game
         if (trim(gm_flag(i)) == 'RECITED') call emit(trim(gm_title(i)))
      end do
      do i = 1, n_game
         if (trim(gm_flag(i)) == 'TRAILING') then
            call emit(' ')
            call emit(trim(gm_title(i)))
         end if
      end do
   end subroutine say_catalog

   subroutine say_interpretations(g)
      integer, intent(in) :: g
      character(len=LL) :: label
      integer :: i, n

      call emit(trim(gm_title(g)))
      n = 0
      do i = 1, n_interp
         if (trim(in_game(i)) /= trim(gm_id(g))) cycle
         n = n + 1
         label = upcase(in_name(i))
         if (trim(upcase(in_author(i))) /= trim(label)) then
            label = trim(label)//' - '//trim(upcase(in_author(i)))
         end if
         call emit(trim(itoa(n))//'. '//trim(label))
      end do
      ! A flat slot behaves as a single core interpretation.
      if (n == 0) call emit('1. CORE')
   end subroutine say_interpretations

   subroutine say_status()
      if (fc_haverow) then
         call emit('SIMULATION: '//trim(upcase(fc_rowid))//' TURN '//trim(itoa(fc_rowturn)))
      else
         call emit('SIMULATION: IDLE')
      end if
      call emit('DEFCON '//trim(itoa(fc_defcon)))
   end subroutine say_status

   logical function ends_the_film(gid) result(yes)
      character(len=*), intent(in) :: gid
      yes = trim(gid) == 'gtw' .or. trim(gid) == 'tictactoe'
   end function ends_the_film

   ! A game that goes on without being asked: the war, once the strike
   ! is away.  The host's clock ticks it (clock_tick).
   logical function runs_on(gid) result(yes)
      character(len=*), intent(in) :: gid
      yes = trim(gid) == 'gtw'
   end function runs_on

   ! ----------------------------------------------------------------
   ! The ending.  The launch code is found; the screens go dark; then
   ! every strategy W.O.P.R. knows is played out on a STRATEGY: /
   ! WINNER: table, row by row -- the first ones slowly enough to watch
   ! each strike on the wall, then faster and faster.  A row's winner is
   ! whoever its war left better off (play_war), and that is nobody,
   ! every time.  Then the verdict, a dark screen, and the professor
   ! greeted.  All
   ! of it but the greeting is put down at once and held with SYN
   ! (PACK.md), so the pace is written here, in the holds.
   ! ----------------------------------------------------------------
   subroutine run_ending(gid)
      character(len=*), intent(in) :: gid
      integer, parameter :: PAGE = 18, COL = 30
      ! The pace of a quick row: row i is up for SLOW * EASE /
      ! (EASE + i - 1) character times, never less than one.  So the
      ! rows a second double about every four and a half seconds down
      ! to the blur, with no step anywhere.  A larger EASE takes longer
      ! over it.
      integer, parameter :: SLOW = 24, EASE = 6
      ! The first rows are simulations to be watched on the wall: the
      ! map, the launch, the flight, the impact, the picture left up.
      ! The first is given WATCH character times more than its quick
      ! pace, and each one after it seven eighths of what the one before
      ! had, until less than two are left and the rows are the quick ones.
      integer, parameter :: WATCH = 64
      ! Between one watched row and the next the wall's maps go dark for
      ! a beat: seven twentieths of what the row is given beyond its
      ! quick pace (a fifth, made seven quarters as long below), or a
      ! flicker of one character time where that is less than one, and
      ! nothing before the first, which comes out of the dark second.
      ! The terminal holds that long before it types the name, so the
      ! name goes up with the map.
      integer, parameter :: GAP = 5
      ! The launch code is complete FOUND character times before the
      ! screens go dark, and they are dark for BLANK.
      integer, parameter :: FOUND = 66, BLANK = 22
      integer :: i, a, b, d, row, pad, more, fly, g, won
      character(len=LL) :: text
      character(len=16) :: answer

      ! The wall blinks the code while this terminal finishes what it
      ! is showing: the last of the tic-tac-toe.  A war ends in a line
      ! or two, which is less than FOUND, so those are held for the
      ! difference.  Then a screen cleared, on the terminal and the wall
      ! together, for a second before the table.
      pad = max(0, FOUND - clock_upto(n_out + 1) / 10)
      call feed_here('CODE', 10 * (pad - FOUND))
      call feed_here('DARK', 10 * pad)
      call emit(holds(pad)//SO//SO//FF//holds(BLANK))
      more = WATCH
      do i = 1, N_SCENARIO
         row = mod(i - 1, PAGE)
         if (row == 0) then
            text = 'STRATEGY:'
            text(COL+1:) = 'WINNER:'
            if (i == 1) then
               call emit(trim(text))
            else
               call emit(FF//trim(text))
            end if
            call emit(' ')
         end if
         ! A quick row: quicker row by row, then a blur (the quotient
         ! is rounded to the nearest).  NONE comes two fifths of the
         ! way through it, so the longer wait is the one after: the
         ! answer is read with its own row, and there is a beat before
         ! the next name.  A row with two character times still shows
         ! its name first.
         d = max(1, (2 * SLOW * EASE + EASE + i - 1) / (2 * (EASE + i - 1)))
         a = max(min(1, d - 1), (2 * d) / 5)
         b = d - a
         ! A watched row.  The name goes up with the map (STRATEGY);
         ! the missiles leave a sixth of the way to the impact (LAUNCH);
         ! NONE is the impact, and lands as it does.  Eight ninths of
         ! what the row is given go before that and a ninth after,
         ! where the picture is left up.
         a = a + more - more / 9
         b = b + more / 9
         fly = a / 6
         g = 0
         if (i > 1 .and. more > 0) then
            g = more / GAP
            if (g == 0) then
               ! Too short for a beat of its own: a flicker, out of the
               ! wait after NONE, so the row is no longer than it was.
               g = 1
               b = b - 1
            end if
         end if
         ! A watched row is then drawn out, to be enjoyed: the flight
         ! five quarters as long, the picture left up three halves as
         ! long, the dark beat before it seven quarters as long (a
         ! flicker stays a flicker).  The map alone is as it was.  The
         ! first row: half a second, three in the air, a second and a
         ! half left up.  What the flight and the picture gain is never
         ! more than a quarter of what the row is given beyond its quick
         ! pace, so the stretch fades out with the watched rows instead
         ! of stopping short at the first quick one.
         if (more > 0) then
            a = a + min((a - fly) / 4, more / 4)
            b = b + min(b / 2, more / 4)
            if (g > 1) g = (7 * g) / 4
         end if
         ! The strategy is played, whether or not there is time to
         ! watch it: the answer in the WINNER column is how it came out.
         call play_war(i, won)
         answer = 'NONE'
         if (won > 0) answer = REGION(won)
         if (g > 0) call feed_here('CLEAR '//trim(itoa(i)), 0)
         call feed_here('STRATEGY '//trim(itoa(i))//' '//trim(SCENARIO(i)), 10 * g)
         if (more > 0 .and. fly > 0) call feed_here('LAUNCH '//trim(itoa(i)), 10 * (g + fly))
         ! A watched row's flights, between its launch and its impact.
         if (more > 0) call feed_flights(i, 10 * (g + fly), 10 * (g + a))
         if (won == 0) call feed_here('NONE '//trim(itoa(i)), 10 * (g + a))
         text = holds(g)//trim(SCENARIO(i))//holds(a)
         ! The holds print nothing, so the column is counted past them.
         text(COL+1+g+a:) = trim(answer)//holds(b)
         call emit(trim(text))
         ! One character time to spare is no simulation: from there the
         ! rows are the quick ones.
         more = (7 * more) / 8
         if (more < 2) more = 0
      end do
      call feed_here('VERDICT', 0)
      call emit(FF//VERDICT//holds(88))
      ! The screens go dark.
      call feed_here('DARK', 0)
      call emit(FF//holds(88)//SI)
      call feed_here('GREETING', 0)
      call emit(FALKEN_AGAIN)
      ! One line skipped and the cursor under it, as after the first
      ! greeting: the professor's answer goes there.
      call detach()
      st_ending = gid
   end subroutine run_ending

   ! ----------------------------------------------------------------
   ! A strategy played out.  The two sides of its card in the theatre
   ! table fire at each other, salvo and answer, until neither has a
   ! warhead left; and unless they are the two powers themselves, the
   ! powers' own exchange follows.  (The United States is put first
   ! there.  Which of them is first by a minute changes nothing.)
   !
   ! This machine has no defence to play and no warhead that fails, and
   ! a flight is half an hour where a salvo is minutes: everything a
   ! side has is away before anything lands on it.  So nothing is caught
   ! on the ground, everything fired arrives, and what is left to count
   ! is what each side has lost.  A side is ruined when a quarter of
   ! what it has that can be aimed at is under a warhead.  The winner
   ! is the one side that is not, when there is exactly one; `won` is
   ! its region, or 0: nobody.  The table is such that it is always 0.
   ! That is not arranged here: give a side nothing to fire, and the
   ! other side's name goes up in the WINNER column.
   ! ----------------------------------------------------------------
   subroutine play_war(i, won)
      integer, intent(in) :: i
      integer, intent(out) :: won
      integer :: r, standing
      wr_n = 0
      wr_salvos = 0
      wr_aimed = 0
      wr_turn = 0
      wr_mark = 0
      wr_fought = 0
      call exchange(THEATRE(1, i), THEATRE(2, i), THEATRE(3, i), THEATRE(4, i), THEATRE(5, i))
      if (wr_fought(R_US) == 0 .or. wr_fought(R_SU) == 0) then
         call exchange(R_US, R_SU, ESCALATE, ESCALATE, ESC_SALVO)
      end if
      won = 0
      standing = 0
      do r = 1, N_REGION
         if (wr_fought(r) == 0) cycle
         if (ruined(r)) cycle
         standing = standing + 1
         won = r
      end do
      if (standing /= 1) won = 0
   end subroutine play_war

   ! One exchange: side `ra` with `wa` warheads fires a salvo, side `rb`
   ! with `wb` answers, and so on in turn, a side with nothing left
   ! passing, until both have nothing left.
   subroutine exchange(ra, rb, wa, wb, salvo)
      integer, intent(in) :: ra, rb, wa, wb, salvo
      integer :: side(2), left(2), s, k, n
      side(1) = ra
      side(2) = rb
      left(1) = wa
      left(2) = wb
      wr_fought(ra) = 1
      wr_fought(rb) = 1
      s = 1
      do while (left(1) + left(2) > 0)
         n = min(max(1, salvo), left(s))
         if (n > 0) wr_salvos = wr_salvos + 1
         do k = 1, n
            call fire(side(s), side(3 - s))
         end do
         left(s) = left(s) - n
         s = 3 - s
      end do
   end subroutine exchange

   ! One warhead.  It leaves from the next of its side's launchers in
   ! turn, for the next of the other side's places that nothing is aimed
   ! at yet -- or, when something is aimed at every one of them, for the
   ! next in turn all the same.
   subroutine fire(ra, rb)
      integer, intent(in) :: ra, rb
      integer :: p, q
      p = next_place(ra, 2, wr_turn(ra), .false.)
      q = next_place(rb, 1, wr_mark(rb), .true.)
      if (p == 0 .or. q == 0) return
      wr_turn(ra) = p
      wr_mark(rb) = q
      wr_aimed(q) = 1
      if (wr_n >= MAXFL) return
      wr_n = wr_n + 1
      wr_from(wr_n) = p
      wr_to(wr_n) = q
      wr_salvo(wr_n) = wr_salvos
   end subroutine fire

   ! The next place of region r after place p, going round the table,
   ! that is not a `skip` (a 1, a boat, when a target is wanted; a 2, a
   ! city, when a launcher is).  With `fresh`, the next one nothing is
   ! aimed at yet, if there is one.  0: the region has no such place.
   integer function next_place(r, skip, p, fresh) result(q)
      integer, intent(in) :: r, skip, p
      logical, intent(in) :: fresh
      integer :: j, k
      q = 0
      do k = 1, N_PLACE
         j = mod(p + k - 1, N_PLACE) + 1
         if (PLACE(1, j) /= r .or. PLACE(4, j) == skip) cycle
         if (q == 0) q = j
         if (fresh .and. wr_aimed(j) /= 0) cycle
         q = j
         return
      end do
   end function next_place

   ! A quarter of what region r has that can be aimed at, or more, has
   ! a warhead on its way.
   logical function ruined(r) result(yes)
      integer, intent(in) :: r
      integer :: p, have, lost
      have = 0
      lost = 0
      do p = 1, N_PLACE
         if (PLACE(1, p) /= r .or. PLACE(4, p) == 1) cycle
         have = have + 1
         lost = lost + wr_aimed(p)
      end do
      yes = lost > 0 .and. 4 * lost >= have
   end function ruined

   ! The war just played, told to the wall a line a flight:
   !
   !   AT <n> TRK <row> <lon> <lat> <lon> <lat> <air>
   !
   ! when it leaves, which row's it is, from where, for where (degrees,
   ! west and south negative), and how many character times it is in
   ! the air.  `first` is the row's launch and `last` its impact, in
   ! tenths of a character time from where the row's line begins.  The
   ! salvos leave in order over the first two fifths of that, an equal
   ! share each, and a salvo's launchers one after another over the
   ! first half of its share.  Every flight is in the air as long as the
   ! last one fired, which lands at the impact: so the first lands when
   ! about three fifths of the time has gone, and the answer after it.
   ! A row whose flights would leave no room for the beats still to
   ! come says nothing here, and the wall draws that row for itself.
   subroutine feed_flights(row, first, last)
      integer, intent(in) :: row, first, last
      integer :: k, j, n, m, share, leave, air, base
      integer :: lv(MAXFL)
      if (wr_n == 0) return
      if (n_feed + wr_n + 4 * (N_SCENARIO - row + 1) + 8 > MAXFD) return
      share = (2 * (last - first)) / (5 * max(1, wr_salvos))
      j = 0
      do k = 1, wr_n
         ! Where it stands in its salvo, and how many the salvo has.
         j = j + 1
         if (k > 1) then
            if (wr_salvo(k) /= wr_salvo(k - 1)) j = 1
         end if
         n = 0
         do m = 1, wr_n
            if (wr_salvo(m) == wr_salvo(k)) n = n + 1
         end do
         lv(k) = (wr_salvo(k) - 1) * share + (share * (j - 1)) / (2 * n)
      end do
      air = (last - first) - lv(wr_n)
      base = clock_upto(n_out + 1)
      do k = 1, wr_n
         leave = base + first + lv(k)
         call feed_here('TRK '//trim(itoa(row))// &
            ' '//trim(degrees(PLACE(2, wr_from(k))))//' '//trim(degrees(PLACE(3, wr_from(k))))// &
            ' '//trim(degrees(PLACE(2, wr_to(k))))//' '//trim(degrees(PLACE(3, wr_to(k))))// &
            ' '//trim(itoa((leave + air + 5) / 10 - (leave + 5) / 10)), first + lv(k))
      end do
   end subroutine feed_flights

   ! Tenths of a degree as degrees: -1112 is -111.2.
   function degrees(t) result(out)
      integer, intent(in) :: t
      character(len=8) :: out
      out = trim(itoa(abs(t) / 10))//'.'//trim(itoa(mod(abs(t), 10)))
      if (t < 0) out = '-'//out
   end function degrees

   ! What is typed after the greeting, whatever it is, and the verdict.
   ! One line skipped, as on the wall (F09), not the two of conversation.
   ! The wall is told only that he answered, never what he typed: it is a
   ! screen every other visitor may be watching, and it draws the film's
   ! HELLO itself.
   subroutine closing()
      st_ending = '-'
      out_lead = 1
      call feed_here('HELLO', 0)
      call emit(NOWIN_1)
      call emit(NOWIN_2)
      call emit(NOWIN_3)
      call blank()
      call emit(CHESS_CODA)
   end subroutine closing

   ! n SYN: the line held for n character times.
   function holds(n) result(out)
      integer, intent(in) :: n
      character(len=n) :: out
      integer :: i
      do i = 1, n
         out(i:i) = SYN
      end do
   end function holds

   ! ----------------------------------------------------------------
   ! The FEED block, and the clock it is timed by
   ! ----------------------------------------------------------------
   ! An instrument event at the start of the next line, `extra` tenths
   ! of a character time after it begins.
   subroutine feed_here(what, extra)
      character(len=*), intent(in) :: what
      integer, intent(in) :: extra
      if (n_feed >= MAXFD) return
      n_feed = n_feed + 1
      fd_at(n_feed) = clock_upto(n_out + 1) + extra
      fd_what(n_feed) = what
   end subroutine feed_here

   ! The game's own AT lines, moved to where its display sits in this
   ! answer.  Anything else in a game's FEED is for the instruments that
   ! poll the game (gtwfeed.py), not for this one.
   subroutine pass_game_feed()
      integer :: i, k, n, base
      logical :: inside
      base = clock_upto(pd_first)
      inside = .false.
      n = 0
      do i = 1, rp_n
         if (.not. inside) then
            if (trim(word(rp_line(i), 1)) == 'FEED') then
               inside = .true.
               n = to_int(word(rp_line(i), 2))
            end if
            cycle
         end if
         if (n <= 0) exit
         n = n - 1
         if (trim(word(rp_line(i), 1)) /= 'AT') cycle
         if (n_feed >= MAXFD) exit
         k = to_int(word(rp_line(i), 2))
         n_feed = n_feed + 1
         fd_at(n_feed) = base + 10 * k
         fd_what(n_feed) = rest(rp_line(i), 3)
      end do
   end subroutine pass_game_feed

   ! What lines 1 .. k-1 of this answer cost the line, in tenths of a
   ! character time: the relay's rule (emulator/relay/src/shaper.ts,
   ! `costs`), reckoned here so the FEED can say when a thing will be
   ! on the screen.  Typed 10, drawn 4, at once 0, SYN 10; runs of
   ! blanks are skipped; a mark touching a letter or digit is typed;
   ! the underline's DC2 and DC4 cost nothing.
   integer function clock_upto(k) result(t)
      integer, intent(in) :: k
      integer :: i, j, n
      character(len=LL) :: ln
      character(len=1) :: c, pv, nx
      do while (clk_line < k .and. clk_line <= n_out)
         ln = out_line(clk_line)
         n = len_trim(ln)
         do j = 1, n + 1
            if (j <= n) then
               c = ln(j:j)
            else
               c = achar(10)
            end if
            if (c == UL_ON .or. c == UL_OFF) cycle
            pv = achar(10)
            if (j > 1) pv = ln(j-1:j-1)
            nx = achar(10)
            if (j < n) nx = ln(j+1:j+1)
            if (c == SO) then
               clk_level = min(2, clk_level + 1)
            else if (c == SI) then
               clk_level = 0
            else if (c == SYN) then
               clk_tenths = clk_tenths + 10
            else if (clk_level >= 2 .or. c == FF) then
               continue
            else if (c == ' ') then
               if (.not. is_blank(pv) .and. .not. is_blank(nx)) then
                  if (clk_level == 1) then
                     clk_tenths = clk_tenths + 4
                  else
                     clk_tenths = clk_tenths + 10
                  end if
               end if
            else if (clk_level == 1) then
               clk_tenths = clk_tenths + 4
            else if (c == achar(10) .or. is_alnum(c)) then
               clk_tenths = clk_tenths + 10
            else if (is_alnum(pv) .or. is_alnum(nx)) then
               clk_tenths = clk_tenths + 10
            else
               clk_tenths = clk_tenths + 4
            end if
         end do
         clk_line = clk_line + 1
      end do
      t = clk_tenths
   end function clock_upto

   logical function is_blank(c) result(yes)
      character(len=1), intent(in) :: c
      yes = c == ' ' .or. c == achar(10) .or. c == FF
   end function is_blank

   logical function is_alnum(c) result(yes)
      character(len=1), intent(in) :: c
      yes = (c >= 'A' .and. c <= 'Z') .or. (c >= 'a' .and. c <= 'z') .or. &
            (c >= '0' .and. c <= '9')
   end function is_alnum

   ! ================================================================
   ! Attachment
   ! ================================================================
   subroutine attach(gid)
      character(len=*), intent(in) :: gid
      ! Re-attaching from within a game keeps the parent; attaching
      ! from anywhere else makes that mode the parent.
      if (trim(st_mode) /= 'GAME') st_parent = st_mode
      ! A different game is a different war: nothing held from the
      ! last one's quiet ticks belongs on its screen.
      if (trim(gid) /= trim(st_program)) call forget_war()
      st_mode = 'GAME'
      st_program = gid
   end subroutine attach

   ! Return to whatever attached the program. `parent` is carried
   ! through, not dropped: W.O.P.R. answers a losing move inside the
   ! same turn, and a second detach that re-derived the parent from a
   ! default would strand a NORAD operator in Joshua -- the one place
   ! the film says they must never end up.  However the game ended --
   ! QUIT, a move, a tick, the room -- its held clock and what landed
   ! go with it, or the next war's first report would print them.
   subroutine detach()
      st_mode = st_parent
      st_program = '-'
      call forget_war()
   end subroutine detach

   subroutine forget_war()
      st_ticks = 0
      st_nimp = 0
   end subroutine forget_war

   ! ================================================================
   ! CALL / REPLY plumbing
   ! ================================================================
   subroutine ask(peer, payload, phase, a1, a2)
      character(len=*), intent(in) :: peer, payload, phase, a1, a2
      call_peer = peer
      n_callp = 1
      call_pay(1) = payload
      st_phase = phase
      st_pa1 = a1
      st_pa2 = a2
   end subroutine ask

   ! A game or processor that could not answer. Returns .true. when it
   ! failed and the period error message has been printed: a subsystem
   ! being down was an ordinary Tuesday in 1983, and the honest
   ! behaviour is a message, not a hang.
   logical function core_failed(gid) result(bad)
      character(len=*), intent(in) :: gid
      character(len=LL) :: reason

      bad = .true.
      if (trim(rp_status) == 'OK') then
         bad = .false.
         return
      end if
      call blank()
      if (trim(rp_status) == 'TIMEOUT') then
         call emit(CORE_TIMEOUT_TEXT)
         return
      end if
      if (trim(rp_status) == 'FAIL') then
         if (rp_n >= 1) then
            select case (trim(rp_line(1)))
            case ('BUSY')
               call emit(CORE_BUSY_TEXT)
               return
            case ('INTERP')
               call need_lines(2)
               call emit('UNKNOWN INTERPRETATION: '//trim(upcase(rp_line(2))))
               return
            case ('REFUSED')
               ! The game parsed the frame and DECLARED an error -- a
               ! judgement, and the film's answer to it is a banner, its
               ! underline, and the game's own reason underneath.
               call emit(underlined(IMPROPER_1))
               if (rp_n >= 2) then
                  reason = rp_line(2)
                  if (len_trim(reason) > 0) then
                     call blank()
                     call emit(trim(reason))
                  end if
               end if
               return
            case ('FAULT')
               ! Anything else is a genuine fault. Dressing that up in
               ! film flavour would hide it, which is worse than the
               ! raw dump.
               reason = ' '
               if (rp_n >= 2) reason = rp_line(2)
               call emit('ERROR: '//trim(reason))
               return
            end select
         end if
         call emit('ERROR: '//trim(gid))
         return
      end if
      call emit('ERROR: '//trim(gid))
   end function core_failed

   ! The value of a single-line field in the REPLY payload, or blank.
   function payload_field(key) result(val)
      character(len=*), intent(in) :: key
      character(len=LL) :: val
      integer :: i
      val = ' '
      do i = 1, rp_n
         if (trim(word(rp_line(i), 1)) == key) then
            val = rest(rp_line(i), 2)
            return
         end if
      end do
   end function payload_field

   ! The DISPLAY block inside a REPLY payload: `DISPLAY <n>` followed
   ! by n lines, which are the program's own and pass through verbatim.
   subroutine payload_display(first, count)
      integer, intent(out) :: first, count
      integer :: i
      first = 0
      count = 0
      do i = 1, rp_n
         if (trim(word(rp_line(i), 1)) == 'DISPLAY') then
            count = to_int(word(rp_line(i), 2))
            first = i + 1
            ! The count is the peer's word, the payload's own count the
            ! host's: a block that runs past the payload is malformed.
            if (count < 0 .or. count > rp_n - i) &
               call protocol_error('DISPLAY OUT OF RANGE')
            return
         end if
      end do
   end subroutine payload_display

   ! A REPLY with fewer lines than its answer is made of.
   subroutine need_lines(n)
      integer, intent(in) :: n
      if (rp_n < n) call protocol_error('SHORT REPLY')
   end subroutine need_lines

   ! `raw` is a game's own screen: it goes out line for line and is
   ! framed by nothing.  Anything else (Joshua, the console) is spoken
   ! in W.O.P.R.'s voice and spaced like it.
   subroutine emit_payload_display(raw)
      logical, intent(in) :: raw
      integer :: first, count, i
      call payload_display(first, count)
      pd_first = n_out + 1
      if (count <= 0) return
      call blank()
      pd_first = n_out + 1
      do i = 0, count - 1
         if (raw) then
            call emit_raw(trim(rp_line(first + i)))
         else
            call emit(trim(rp_line(first + i)))
         end if
      end do
   end subroutine emit_payload_display

   ! Park this answer in the COMMAREA: the turn is not over, and the
   ! program that ends here will be restarted with the next one.
   subroutine hold_payload_display()
      integer :: first, count, i
      call payload_display(first, count)
      st_nhold = 0
      do i = 0, count - 1
         st_nhold = st_nhold + 1
         st_hold(st_nhold) = rp_line(first + i)
      end do
   end subroutine hold_payload_display

   subroutine flush_hold(raw)
      logical, intent(in) :: raw
      integer :: i
      if (st_nhold <= 0) return
      call blank()
      do i = 1, st_nhold
         if (raw) then
            call emit_raw(trim(st_hold(i)))
         else
            call emit(trim(st_hold(i)))
         end if
      end do
      st_nhold = 0
   end subroutine flush_hold

   logical function terminal_status(s) result(term)
      character(len=*), intent(in) :: s
      select case (trim(s))
      case ('WIN', 'LOSS', 'DRAW', 'NO-WIN', 'ERROR')
         term = .true.
      case default
         term = .false.
      end select
   end function terminal_status

   ! ================================================================
   ! Catalog lookups
   ! ================================================================
   integer function game_index(gid) result(g)
      character(len=*), intent(in) :: gid
      integer :: i
      g = 0
      do i = 1, n_game
         if (trim(gm_id(i)) == trim(gid)) then
            g = i
            return
         end if
      end do
   end function game_index

   ! A LIST <title> or NEW <title> argument, the whole of it, names a
   ! slot by id or exact title, either case.  (NEW <id> <selector> is
   ! read word by word in reserved.)
   integer function match_slot(arg) result(g)
      character(len=*), intent(in) :: arg
      character(len=LL) :: a
      integer :: i
      a = trim(adjustl(upcase(arg)))
      g = game_index(locase(a))
      if (g > 0) return
      do i = 1, n_game
         if (trim(gm_title(i)) == trim(a)) then
            g = i
            return
         end if
      end do
   end function match_slot

   ! `<TITLE> <n>` / name / author -> interpretation name; '-' = invalid.
   function resolve_selector(gid, sel) result(pin)
      character(len=*), intent(in) :: gid, sel
      character(len=LL) :: pin, s
      integer :: i, n, want

      pin = '-'
      s = trim(adjustl(upcase(sel)))
      n = 0
      do i = 1, n_interp
         if (trim(in_game(i)) == trim(gid)) n = n + 1
      end do
      if (is_digits(s)) then
         want = to_int(s)
         if (n == 0) then
            if (want == 1) pin = 'core'
            return
         end if
         if (want < 1 .or. want > n) return
         n = 0
         do i = 1, n_interp
            if (trim(in_game(i)) /= trim(gid)) cycle
            n = n + 1
            if (n == want) then
               pin = in_name(i)
               return
            end if
         end do
         return
      end if
      if (n == 0) then
         if (trim(s) == 'CORE') pin = 'core'
         return
      end if
      do i = 1, n_interp
         if (trim(in_game(i)) /= trim(gid)) cycle
         if (trim(s) == trim(upcase(in_name(i))) .or. &
             trim(s) == trim(upcase(in_author(i)))) then
            pin = in_name(i)
            return
         end if
      end do
   end function resolve_selector

   ! ================================================================
   ! Writing the response
   ! ================================================================
   subroutine emit(text)
      character(len=*), intent(in) :: text
      if (n_out >= MAXOU) return
      n_out = n_out + 1
      out_line(n_out) = text
      raw_last = .false.
   end subroutine emit

   ! A line of a game's own display.
   subroutine emit_raw(text)
      character(len=*), intent(in) :: text
      if (n_out >= MAXOU) return
      if (n_out == 0) raw_first = .true.
      n_out = n_out + 1
      out_line(n_out) = text
      raw_last = .true.
   end subroutine emit_raw

   ! The blank line that separates two blocks of the answer. Nothing
   ! separates the first block from what is not there.
   subroutine blank()
      if (n_out == 0) return
      call emit(' ')
   end subroutine blank

   subroutine write_response()
      integer :: i, lead, trail

      write(*, '(A)') 'SYSTEM/1 wopr OK'
      call write_state()
      ! A turn that ends in a CALL is not over: what has been said so
      ! far is parked in HOLD and nothing reaches the screen yet.
      lead = 0
      trail = 0
      if (n_out > 0 .and. trim(call_peer) == '-') then
         ! One line skipped before the machine answers; two when it is
         ! conversation (the film's GREETINGS / Hello. / HOW ARE YOU).
         ! Nothing above a screen that starts by clearing itself.
         if (.not. clears(out_line(1))) then
            lead = 1
            if (trim(mode_in) == 'JOSHUA') lead = 2
         end if
         if (out_lead >= 0) lead = out_lead
         ! ...and one after, with the cursor on the line below it.  A
         ! game still in play keeps the cursor where its display ended.
         if (.not. out_drop) then
            if (.not. raw_last .or. trim(st_mode) /= 'GAME') trail = out_trail
         end if
      end if
      write(*, '(A,I0)') 'DISPLAY ', lead + n_out + trail
      do i = 1, lead
         write(*, '(A)') ''
      end do
      do i = 1, n_out
         write(*, '(A)') trim(out_line(i))
      end do
      do i = 1, trail
         write(*, '(A)') ''
      end do
      ! What the instruments should show, timed from the start of this
      ! answer in character times -- after the lines skipped before it,
      ! which are typed.  A turn that is not over yet says nothing.
      if (n_feed > 0 .and. trim(call_peer) == '-') then
         write(*, '(A,I0)') 'FEED ', n_feed
         do i = 1, n_feed
            write(*, '(A,I0,A)') 'AT ', (fd_at(i) + 10 * lead + 5) / 10, &
                                 ' '//trim(fd_what(i))
         end do
      end if
      if (trim(call_peer) /= '-') then
         write(*, '(A,I0)') 'CALL '//trim(call_peer)//' ', n_callp
         do i = 1, n_callp
            write(*, '(A)') trim(call_pay(i))
         end do
      else if (trim(out_prompt) /= '-' .and. .not. out_drop) then
         write(*, '(A)') 'PROMPT '//trim(out_prompt)
         if (out_noecho) write(*, '(A)') 'NOECHO'
      end if
      if (out_drop) then
         write(*, '(A)') 'LINE DROP'
      else
         write(*, '(A)') 'LINE UP'
      end if
      write(*, '(A)') 'END'
   end subroutine write_response

   subroutine write_state()
      integer :: n, i
      character(len=LL) :: pend_flag, back_flag

      pend_flag = '-'
      if (trim(st_pending) /= '-') pend_flag = 'PENDING'
      back_flag = '-'
      if (st_backdoor /= 0) back_flag = 'BACKDOOR'
      n = 9 + st_nhold
      if (st_nhold > 0) n = n + 1
      if (trim(st_ending) /= '-') n = n + 1
      if (st_ticks > 0) n = n + 1
      if (st_nimp > 0) n = n + 1 + st_nimp
      write(*, '(A,I0)') 'STATE ', n
      write(*, '(A)') 'MODE '//trim(st_mode)//' '//trim(st_program)//' '// &
                      trim(pend_flag)//' '//trim(back_flag)
      write(*, '(A)') 'PARENT '//trim(st_parent)
      write(*, '(A,I0)') 'BACKDOOR ', st_backdoor
      write(*, '(A)') 'PENDING '//trim(st_pending)
      write(*, '(A,I0)') 'FAILURES ', st_failures
      write(*, '(A,I0)') 'TURNS ', st_turns
      write(*, '(A)') 'PHASE '//trim(st_phase)
      write(*, '(A)') 'PA1 '//trim(st_pa1)
      write(*, '(A)') 'PA2 '//trim(st_pa2)
      if (trim(st_ending) /= '-') write(*, '(A)') 'ENDING '//trim(st_ending)
      ! HOLD is counted like every other block, and its lines are part
      ! of the STATE count above so the host stores them verbatim.
      if (st_nhold > 0) then
         write(*, '(A,I0)') 'HOLD ', st_nhold
         do i = 1, st_nhold
            write(*, '(A)') trim(st_hold(i))
         end do
      end if
      if (st_ticks > 0) write(*, '(A,I0)') 'TICKS ', st_ticks
      if (st_nimp > 0) then
         write(*, '(A,I0)') 'IMPACT ', st_nimp
         do i = 1, st_nimp
            write(*, '(A)') trim(st_imp(i))
         end do
      end if
   end subroutine write_state

   ! A line that clears the screen before it prints anything (the shift
   ! codes and the holds in front of the form feed print nothing).
   logical function clears(line) result(yes)
      character(len=*), intent(in) :: line
      integer :: j
      yes = .false.
      do j = 1, len_trim(line)
         if (line(j:j) == SO .or. line(j:j) == SI .or. line(j:j) == SYN) cycle
         yes = line(j:j) == FF
         return
      end do
   end function clears

   subroutine protocol_error(why)
      character(len=*), intent(in) :: why
      write(*, '(A)') 'SYSTEM/1 wopr OK'
      write(*, '(A)') 'STATE 0'
      write(*, '(A)') 'DISPLAY 1'
      write(*, '(A)') 'PROTOCOL ERROR: '//trim(why)
      write(*, '(A)') 'LINE DROP'
      write(*, '(A)') 'END'
      stop 1
   end subroutine protocol_error

   ! ================================================================
   ! Card-image helpers
   ! ================================================================

   ! The n-th blank-delimited word of a line, blank when absent.
   function word(line, n) result(out)
      character(len=*), intent(in) :: line
      integer, intent(in) :: n
      character(len=LL) :: out, buf
      integer :: k, i

      buf = adjustl(line)
      out = ' '
      do i = 1, n
         if (len_trim(buf) == 0) then
            out = ' '
            return
         end if
         k = index(trim(buf), ' ')
         if (k == 0) then
            if (i == n) then
               out = buf
            else
               out = ' '
            end if
            return
         end if
         out = buf(1:k-1)
         buf = adjustl(buf(k+1:))
      end do
   end function word

   ! Everything from the n-th word to the end of the line.
   function rest(line, n) result(out)
      character(len=*), intent(in) :: line
      integer, intent(in) :: n
      character(len=LL) :: out, buf
      integer :: k, i

      buf = adjustl(line)
      do i = 1, n - 1
         k = index(trim(buf), ' ')
         if (k == 0) then
            out = ' '
            return
         end if
         buf = adjustl(buf(k+1:))
      end do
      out = buf
   end function rest

   function upcase(s) result(out)
      character(len=*), intent(in) :: s
      character(len=LL) :: out
      integer :: i, c
      out = s
      do i = 1, len_trim(out)
         c = iachar(out(i:i))
         if (c >= 97 .and. c <= 122) out(i:i) = achar(c - 32)
      end do
   end function upcase

   ! The line with each run of blanks and tabs made one blank, and none
   ! at either end.
   function squeeze(s) result(out)
      character(len=*), intent(in) :: s
      character(len=LL) :: out
      character(len=1) :: c
      integer :: i, n
      logical :: gap
      out = ' '
      n = 0
      gap = .false.
      do i = 1, len_trim(s)
         c = s(i:i)
         if (c == achar(9)) c = ' '
         if (c == ' ') then
            gap = n > 0
            cycle
         end if
         if (gap) n = n + 1
         gap = .false.
         if (n >= LL) exit
         n = n + 1
         out(n:n) = c
      end do
   end function squeeze

   ! A heading with the rule the film draws under it: DC2 before its
   ! first mark and DC4 after its last (PACK.md).  The
   ! indentation stays outside the rule.
   function underlined(s) result(out)
      character(len=*), intent(in) :: s
      character(len=LL) :: out
      integer :: a, b
      a = verify(s, ' ')
      b = len_trim(s)
      if (a == 0) then
         out = s
         return
      end if
      out = s(1:a-1)//UL_ON//s(a:b)//UL_OFF
   end function underlined

   function locase(s) result(out)
      character(len=*), intent(in) :: s
      character(len=LL) :: out
      integer :: i, c
      out = s
      do i = 1, len_trim(out)
         c = iachar(out(i:i))
         if (c >= 65 .and. c <= 90) out(i:i) = achar(c + 32)
      end do
   end function locase

   logical function is_digits(s) result(ok)
      character(len=*), intent(in) :: s
      integer :: i, c
      ok = len_trim(s) > 0
      do i = 1, len_trim(s)
         c = iachar(s(i:i))
         if (c < 48 .or. c > 57) then
            ok = .false.
            return
         end if
      end do
   end function is_digits

   function to_int(s) result(v)
      character(len=*), intent(in) :: s
      integer :: v, ios
      if (len_trim(s) == 0) then
         v = 0
         return
      end if
      read(s, *, iostat=ios) v
      if (ios /= 0) v = 0
   end function to_int

   function itoa(v) result(out)
      integer, intent(in) :: v
      character(len=12) :: buf
      character(len=12) :: out
      write(buf, '(I0)') v
      out = buf
      out = adjustl(out)
   end function itoa

end program wopr
