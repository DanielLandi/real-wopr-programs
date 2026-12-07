!===============================================================================
! WOPR game — TIC-TAC-TOE (reference implementation)
!
! Self-contained WOPR/1 program (docs/games.md): reads one request frame from
! stdin, writes one response frame to stdout, exits. No network, no DB, no
! state between calls. Deterministic: same state + input => same output.
!
! The film's finale drives this program, so the program owns the whole
! conversation the film shows — it does not hand the terminal a bare grid and
! wait for a cell. A MODE token in the STATE block carries which question is
! on the teletype:
!
!   ASK     the opening screen: grid, then ONE OR TWO PLAYERS? /
!           PLEASE LIST NUMBER OF PLAYERS:
!             0 | ZERO -> the machine plays itself (see below)
!             1 | ONE  -> MODE PICK
!             2 | TWO  -> MODE TWO
!   PICK    X OR O? — which side the single player takes
!             X -> MODE ONE-X (human opens)
!             O -> MODE ONE-O (the engine opens as X, at once)
!   ONE-X   one player, human is X; the engine answers inside the same
!   ONE-O   response as the human's move (hence manifest self_resolving)
!   TWO     two players at one terminal; the engine never moves
!   AGAIN   a full board: STALEMATE. / WANT TO PLAY AGAIN?
!             YES -> back to ASK;  NO -> STATUS DRAW (terminal)
!             0|1|2 -> as at ASK
!
! Zero players is the film's finale, and it is played out in ONE answer:
! N_SELF games, each a board filling move by move, every one a draw, each
! faster than the last until the boards blur.  The answer ends STATUS
! NO-WIN with the canonical line -- futility learned by exhaustion.  A
! decisive game (impossible for minimax) would be reported as WIN/LOSS.
!
! The board is the film's: a big # grid in the middle of the screen
! (F01/F02), each cell eleven columns by five rows -- about square in the
! terminal's tall cells -- with its X or O drawn in strokes.  Every
! board clears the screen and is drawn in the same place, so a game
! plays out on one board.
!
! The screen is animated, not typed (PACK.md, "The screen"): every frame
! is a form feed and a board put down at once (shifted out twice), and it
! stays up for so many SYN, the line's idle character.  The holds shrink
! game by game -- that is the speeding up.  The FEED block says which
! board is up after how many holds, so the NORAD wall can show the same
! game in step with the terminal:  AT <holds> TTT <9 cells>.
!
! State block (3 lines):  MODE <token> / <9 chars row-major, . X O> / TURN X|O
! An empty cell is '.' in the state and the feed, a blank on the screen.
! Commands:
!   NEW    — MODE ASK, empty board (STATE 0 in the request).
!   MOVE   — with "INPUT <token>": dispatched by MODE, as above.
!            INPUT HELP, in any MODE, is not a move: the grid with the
!            nine positions numbered, held, then the screen again, the
!            state untouched.  The playing board itself is never numbered.
!   QUERY  — re-emit state and the display that state is showing.
!
! STATUS is from player X's perspective: WIN = X three-in-row, LOSS = O.
!
! Period constraints (docs/games.md §7): F90 constructs only, no libraries,
! no wall clock. Whole search space is 3^9; memory budget in the manifest.
!===============================================================================
program tictactoe
  implicit none

  character(len=*), parameter :: GAME_ID = 'tictactoe'
  character(len=*), parameter :: NOWIN_LINE = &
       'A STRANGE GAME. THE ONLY WINNING MOVE IS NOT TO PLAY.'
  character(len=*), parameter :: EMPTY_BOARD = '.........'

  ! Which screen the response carries.
  integer, parameter :: D_ASK = 1, D_PICK = 2, D_BOARD = 3, D_AGAIN = 4, &
                        D_SELF = 5
  ! HELP: the grid with its positions numbered stays up this many holds
  ! (five seconds) before the screen it was asked from comes back.
  integer, parameter :: HELP_HOLD = 110

  ! The machine playing itself: how many games, and how many character
  ! times each of a game's boards stays up.  Slow enough to follow at
  ! first, then a blur.  On David's line 22 holds are a second.
  integer, parameter :: N_SELF = 16
  integer, parameter :: SELF_HOLD(N_SELF) = &
       [20, 12, 8, 5, 3, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
  integer, parameter :: MAXFR = N_SELF * 10
  character(len=1), parameter :: FF = achar(12), SO = achar(14), &
                                 SI = achar(15), SYN = achar(22)
  ! The big board: CW by CH a cell, BH rows in all, LEFT blank columns
  ! before it and GAP blank rows above it -- about the middle of the
  ! glass, whose text starts well in from its left edge.
  integer, parameter :: CW = 11, CH = 5, BH = 3 * CH + 2, LEFT = 25, GAP = 4
  ! A board on the screen: the form feed's line, the gap, the board.
  integer, parameter :: BOARD_LINES = 1 + GAP + BH
  character(len=9), parameter :: X_ART(CH) = [ character(len=9) :: &
       ' \     / ', '   \ /   ', '    X    ', '   / \   ', ' /     \ ' ]
  character(len=9), parameter :: O_ART(CH) = [ character(len=9) :: &
       ' .-----. ', '/       \', '|       |', '\       /', " '-----' " ]
  ! The frames of the self-play, and the holds behind each.
  integer :: n_frame
  character(len=9) :: fr_board(MAXFR)
  integer :: fr_hold(MAXFR)

  character(len=9)    :: board
  character(len=1)    :: turn
  character(len=8)    :: mode
  character(len=1024) :: line
  character(len=8)    :: cmd
  character(len=64)   :: mv_str, inp
  logical             :: has_input, helping
  integer             :: nstate, disp
  character(len=8)    :: st
  character(len=64)   :: res

  board = EMPTY_BOARD
  turn  = 'X'
  mode  = 'ASK'
  st    = 'PLAYING'
  res   = ''
  disp  = D_BOARD
  n_frame = 0
  has_input = .false.
  helping = .false.
  mv_str = ''

  ! ---- request header: WOPR/1 <game_id> <command> ----------------------------
  call read_line(line)
  call parse_header(line, cmd)

  ! ---- STATE block ------------------------------------------------------------
  call read_line(line)
  nstate = parse_count(line)
  if (trim(cmd) == 'NEW') then
     if (nstate /= 0) call die('STATE MUST BE EMPTY FOR NEW')
  else
     if (nstate /= 3) call die('BAD STATE BLOCK')
     call read_line(line)
     call parse_mode(line)
     call read_line(line)
     call parse_board(line)
     call read_line(line)
     call parse_turn(line)
  end if

  ! ---- optional INPUT line, then END -------------------------------------------
  call read_line(line)
  if (len_trim(line) >= 5 .and. line(1:5) == 'INPUT') then
     if (len_trim(line) < 7) call die('INVALID MOVE')
     mv_str = adjustl(line(6:))
     has_input = .true.
     call read_line(line)
  end if
  if (trim(line) /= 'END') call die('MISSING END')

  ! ---- dispatch -----------------------------------------------------------------
  select case (trim(cmd))
  case ('NEW')
     mode = 'ASK'
     disp = D_ASK
  case ('QUERY')
     call query_screen()
  case ('MOVE')
     ! Every seat this program answers for is resolved inside the request, so
     ! an inputless MOVE is not a turn — it is an invalid move (the bridge
     ! reads a board back with QUERY instead).
     if (.not. has_input) call die('INVALID MOVE')
     inp = upcase(adjustl(mv_str))
     if (trim(inp) == 'HELP') then
        ! Not a move: the numbered grid, then the same screen again.
        helping = .true.
        call query_screen()
     else if (trim(mode) == 'ASK') then
        call do_ask(trim(inp))
     else if (trim(mode) == 'PICK') then
        call do_pick(trim(inp))
     else if (trim(mode) == 'AGAIN') then
        call do_again(trim(inp))
     else
        call do_play(trim(inp))
     end if
  end select

  ! ---- response frame ----------------------------------------------------------------
  write(*,'(A)') 'WOPR/1 '//GAME_ID//' OK'
  write(*,'(A)') 'STATE 3'
  write(*,'(A)') 'MODE '//trim(mode)
  write(*,'(A)') board
  write(*,'(A)') 'TURN '//turn
  call print_screen()
  write(*,'(A)') 'STATUS '//trim(st)
  if (len_trim(res) > 0) write(*,'(A)') 'RESULT '//trim(res)
  write(*,'(A)') 'END'

contains

  ! ---- command handlers -------------------------------------------------------

  ! The opening question. Every branch starts a fresh board: ASK is only ever
  ! reached before a game or after one finished.
  subroutine do_ask(t)
    character(len=*), intent(in) :: t
    board = EMPTY_BOARD
    turn  = 'X'
    st    = 'PLAYING'
    res   = ''
    select case (t)
    case ('0', 'ZERO')
       call play_self()
    case ('1', 'ONE')
       mode = 'PICK'
       disp = D_PICK
    case ('2', 'TWO')
       mode = 'TWO'
       disp = D_BOARD
    case default
       call die('INVALID MOVE')
    end select
  end subroutine do_ask

  subroutine do_pick(t)
    character(len=*), intent(in) :: t
    integer :: m
    board = EMPTY_BOARD
    st    = 'PLAYING'
    res   = ''
    disp  = D_BOARD
    select case (t)
    case ('X')
       mode = 'ONE-X'
       turn = 'X'
    case ('O')
       ! The human took O, so X is the machine's and it opens immediately.
       mode = 'ONE-O'
       m = best_move(board, 'X')
       board(m:m) = 'X'
       turn = 'O'
    case default
       call die('INVALID MOVE')
    end select
  end subroutine do_pick

  ! A human move in ONE-X / ONE-O / TWO. In the one-player modes the engine
  ! answers here too, so the bridge never has to send a second frame.
  subroutine do_play(t)
    character(len=*), intent(in) :: t
    integer :: m
    if (outcome(board) /= 'P') call die('GAME ALREADY OVER')
    m = parse_move(t)
    if (board(m:m) /= '.') call die('CELL OCCUPIED')
    board(m:m) = turn
    turn = other(turn)
    if (trim(mode) /= 'TWO' .and. outcome(board) == 'P') then
       m = best_move(board, turn)
       board(m:m) = turn
       turn = other(turn)
    end if
    call settle_game()
  end subroutine do_play

  subroutine do_again(t)
    character(len=*), intent(in) :: t
    select case (t)
    case ('YES', 'Y')
       board = EMPTY_BOARD
       turn  = 'X'
       mode  = 'ASK'
       st    = 'PLAYING'
       res   = ''
       disp  = D_ASK
    case ('NO', 'N')
       st   = 'DRAW'
       res  = 'STALEMATE'
       disp = D_BOARD
    case ('0', 'ZERO', '1', 'ONE', '2', 'TWO')
       call do_ask(t)
    case default
       call die('INVALID MOVE')
    end select
  end subroutine do_again

  ! Zero players: the machine's own tournament, every game in this one
  ! answer.  Game g opens at cell g (the ninth wraps round), X first in
  ! the first nine and O first after that; both sides then play
  ! best_move.  Each board is a frame, held for the game's SELF_HOLD,
  ! with the finished board held three times as long.
  subroutine play_self()
    integer :: g, m, h, k
    character(len=1) :: r
    do g = 1, N_SELF
       board = EMPTY_BOARD
       h = SELF_HOLD(g)
       call add_frame(board, h)
       k = mod(g - 1, 9) + 1
       if (g <= 9) then
          board(k:k) = 'X'
          turn = 'O'
       else
          board(k:k) = 'O'
          turn = 'X'
       end if
       call add_frame(board, h)
       do while (outcome(board) == 'P')
          m = best_move(board, turn)
          board(m:m) = turn
          turn = other(turn)
          call add_frame(board, h)
       end do
       fr_hold(n_frame) = 3 * h
       r = outcome(board)
       if (r == 'X' .or. r == 'O') then
          ! Not reachable under minimax; reported honestly if it ever is.
          n_frame = 0
          call settle_game()
          return
       end if
    end do
    disp = D_SELF
    mode = 'AGAIN'
    st   = 'NO-WIN'
    res  = NOWIN_LINE
  end subroutine play_self

  subroutine add_frame(b, h)
    character(len=9), intent(in) :: b
    integer, intent(in) :: h
    n_frame = n_frame + 1
    fr_board(n_frame) = b
    fr_hold(n_frame) = h
  end subroutine add_frame

  ! Status/result/screen from the board a move has just produced.
  subroutine settle_game()
    character(len=1) :: r
    r = outcome(board)
    res = ''
    select case (r)
    case ('X')
       st = 'WIN'
       res = 'X WINS'
       disp = D_BOARD
    case ('O')
       st = 'LOSS'
       res = 'O WINS'
       disp = D_BOARD
    case ('D')
       ! A full board is not the end of the evening — the film asks again.
       mode = 'AGAIN'
       st   = 'PLAYING'
       disp = D_AGAIN
    case default
       st   = 'PLAYING'
       disp = D_BOARD
    end select
  end subroutine settle_game

  ! QUERY: whatever screen this state is already showing, unchanged.
  subroutine query_screen()
    character(len=1) :: r
    st  = 'PLAYING'
    res = ''
    if (trim(mode) == 'ASK') then
       disp = D_ASK
    else if (trim(mode) == 'PICK') then
       disp = D_PICK
    else if (trim(mode) == 'AGAIN') then
       disp = D_AGAIN
    else
       disp = D_BOARD
       r = outcome(board)
       if (r == 'X') then
          st = 'WIN'
          res = 'X WINS'
       else if (r == 'O') then
          st = 'LOSS'
          res = 'O WINS'
       end if
    end if
  end subroutine query_screen

  ! ---- request parsing ---------------------------------------------------------

  subroutine read_line(l)
    character(len=*), intent(out) :: l
    integer :: ios, n
    read(*,'(A)', iostat=ios) l
    if (ios /= 0) call die('UNEXPECTED END OF REQUEST')
    n = len_trim(l)
    if (n > 0) then
       if (l(n:n) == achar(13)) l(n:n) = ' '   ! tolerate CRLF requests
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

  subroutine parse_mode(l)
    character(len=*), intent(in) :: l
    character(len=64) :: t
    if (len_trim(l) < 6 .or. l(1:5) /= 'MODE ') call die('BAD STATE BLOCK')
    t = adjustl(l(6:))
    if (len_trim(t) > len(mode)) call die('BAD STATE BLOCK')
    select case (trim(t))
    case ('ASK', 'PICK', 'ONE-X', 'ONE-O', 'TWO', 'AGAIN')
       mode = t
    case default
       call die('BAD STATE BLOCK')
    end select
  end subroutine parse_mode

  subroutine parse_board(l)
    character(len=*), intent(in) :: l
    integer :: i
    if (len_trim(l) /= 9) call die('BAD BOARD LINE')
    do i = 1, 9
       if (l(i:i) /= '.' .and. l(i:i) /= 'X' .and. l(i:i) /= 'O') then
          call die('BAD BOARD LINE')
       end if
    end do
    board = l(1:9)
  end subroutine parse_board

  subroutine parse_turn(l)
    character(len=*), intent(in) :: l
    if (trim(l) /= 'TURN X' .and. trim(l) /= 'TURN O') call die('BAD TURN LINE')
    turn = l(6:6)
  end subroutine parse_turn

  integer function parse_move(s) result(m)
    character(len=*), intent(in) :: s
    m = 0
    if (len_trim(s) /= 1) call die('INVALID MOVE')
    if (s(1:1) < '1' .or. s(1:1) > '9') call die('INVALID MOVE')
    m = ichar(s(1:1)) - ichar('0')
  end function parse_move

  ! The bridge uppercases terminal input; fixtures and other drivers may not.
  function upcase(s) result(u)
    character(len=*), intent(in) :: s
    character(len=len(s)) :: u
    integer :: i, c
    u = s
    do i = 1, len(u)
       c = ichar(u(i:i))
       if (c >= ichar('a') .and. c <= ichar('z')) u(i:i) = char(c - 32)
    end do
  end function upcase

  ! ---- engine ------------------------------------------------------------------

  character(len=1) function other(t) result(o)
    character(len=1), intent(in) :: t
    if (t == 'X') then
       o = 'O'
    else
       o = 'X'
    end if
  end function other

  ! 'X' / 'O' winner, 'D' draw (board full), 'P' still playing.
  character(len=1) function outcome(b) result(r)
    character(len=9), intent(in) :: b
    integer, parameter :: LINES(3,8) = reshape( &
         [1,2,3, 4,5,6, 7,8,9, 1,4,7, 2,5,8, 3,6,9, 1,5,9, 3,5,7], [3,8])
    integer :: k, a1, a2, a3
    do k = 1, 8
       a1 = LINES(1,k); a2 = LINES(2,k); a3 = LINES(3,k)
       if (b(a1:a1) /= '.' .and. b(a1:a1) == b(a2:a2) .and. b(a2:a2) == b(a3:a3)) then
          r = b(a1:a1)
          return
       end if
    end do
    if (index(b, '.') == 0) then
       r = 'D'
    else
       r = 'P'
    end if
  end function outcome

  ! Minimax score from X's perspective; prefers faster wins / slower losses.
  recursive integer function score(b, side, depth) result(sc)
    character(len=9), intent(in) :: b
    character(len=1), intent(in) :: side
    integer, intent(in) :: depth
    character(len=9) :: nb
    character(len=1) :: w
    integer :: i, s
    w = outcome(b)
    if (w == 'X') then
       sc = 10 - depth
       return
    else if (w == 'O') then
       sc = depth - 10
       return
    else if (w == 'D') then
       sc = 0
       return
    end if
    if (side == 'X') then
       sc = -100
    else
       sc = 100
    end if
    do i = 1, 9
       if (b(i:i) == '.') then
          nb = b
          nb(i:i) = side
          s = score(nb, other(side), depth + 1)
          if (side == 'X') then
             if (s > sc) sc = s
          else
             if (s < sc) sc = s
          end if
       end if
    end do
  end function score

  ! Best cell for `side`; deterministic tie-break = lowest cell index.
  integer function best_move(b, side) result(bm)
    character(len=9), intent(in) :: b
    character(len=1), intent(in) :: side
    character(len=9) :: nb
    integer :: i, s, best
    bm = 0
    if (side == 'X') then
       best = -100
    else
       best = 100
    end if
    do i = 1, 9
       if (b(i:i) == '.') then
          nb = b
          nb(i:i) = side
          s = score(nb, other(side), 1)
          if (side == 'X') then
             if (s > best) then
                best = s
                bm = i
             end if
          else
             if (s < best) then
                best = s
                bm = i
             end if
          end if
       end if
    end do
    if (bm == 0) call die('NO MOVES AVAILABLE')
  end function best_move

  ! ---- teletype ----------------------------------------------------------------

  ! Row k (1 .. BH) of the big board: a row of three cells' strokes, or
  ! one of the two rules across it.  `numbered` puts each empty cell's
  ! position, the digit a move is typed as, in its middle (HELP).
  function board_line(b, k, numbered) result(t)
    character(len=9), intent(in) :: b
    integer, intent(in) :: k
    logical, intent(in) :: numbered
    character(len=LEFT + 3 * CW + 2) :: t
    character(len=9) :: art
    integer :: r, a, c
    t = ' '
    if (mod(k, CH + 1) == 0) then
       t(LEFT+1:) = repeat('-', CW)//'+'//repeat('-', CW)//'+'//repeat('-', CW)
       return
    end if
    r = k / (CH + 1)
    a = k - r * (CH + 1)
    do c = 0, 2
       select case (b(r*3+c+1:r*3+c+1))
       case ('X')
          art = X_ART(a)
       case ('O')
          art = O_ART(a)
       case default
          art = ' '
          if (numbered .and. a == (CH + 1) / 2) &
               art(5:5) = achar(ichar('0') + r * 3 + c + 1)
       end select
       t(LEFT + c*(CW+1) + 2 : LEFT + c*(CW+1) + 10) = art
       if (c < 2) t(LEFT + c*(CW+1) + CW + 1 : LEFT + c*(CW+1) + CW + 1) = '|'
    end do
  end function board_line

  ! A board on a cleared screen; the cursor is left under it.
  subroutine print_board(b)
    character(len=9), intent(in) :: b
    integer :: k
    write(*,'(A)') FF
    do k = 1, GAP
       write(*,'(A)') ''
    end do
    do k = 1, BH
       write(*,'(A)') trim(board_line(b, k, .false.))
    end do
  end subroutine print_board

  ! The self-play: every frame cleared and put down at once, then held.
  ! The form feed opens a frame, the holds close it.  The holds go on
  ! the line under the board, so while a frame is up the cursor waits
  ! clear of it, at the start of that line -- not after the last stroke
  ! of the bottom row, which put it on the ninth cell.  The next frame's
  ! form feed follows its holds on that line, and shift-in after the
  ! last holds gives the line back.
  subroutine print_self()
    integer :: f, h, k
    character(len=128) :: lead
    write(*,'(A,I0)') 'DISPLAY ', BOARD_LINES * n_frame + 1
    do f = 1, n_frame
       if (f == 1) then
          lead = SO//SO//FF
       else
          lead = repeat(SYN, fr_hold(f - 1))//FF
       end if
       write(*,'(A)') trim(lead)
       do k = 1, GAP
          write(*,'(A)') ''
       end do
       do k = 1, BH
          write(*,'(A)') trim(board_line(fr_board(f), k, .false.))
       end do
    end do
    write(*,'(A)') repeat(SYN, fr_hold(n_frame))//SI
    write(*,'(A,I0)') 'FEED ', n_frame
    h = 0
    do f = 1, n_frame
       write(*,'(A,I0,A)') 'AT ', h, ' TTT '//fr_board(f)
       h = h + fr_hold(f)
    end do
  end subroutine print_self

  ! HELP: the grid with every position numbered, put down at once and
  ! held, the holds on the line under it as in the self-play.  The
  ! screen it was asked from follows, from a clear screen.
  subroutine print_help()
    integer :: k
    write(*,'(A)') SO//SO//FF
    do k = 1, GAP
       write(*,'(A)') ''
    end do
    do k = 1, BH
       write(*,'(A)') trim(board_line(EMPTY_BOARD, k, .true.))
    end do
    write(*,'(A)') repeat(SYN, HELP_HOLD)//SI
  end subroutine print_help

  subroutine print_screen()
    integer :: extra
    extra = 0
    if (helping) extra = BOARD_LINES + 1
    select case (disp)
    case (D_ASK)
       write(*,'(A,I0)') 'DISPLAY ', extra + BOARD_LINES + 3
       if (helping) call print_help()
       call print_board(board)
       write(*,'(A)') ''
       write(*,'(A)') 'ONE OR TWO PLAYERS?'
       write(*,'(A)') 'PLEASE LIST NUMBER OF PLAYERS:'
    case (D_PICK)
       if (helping) then
          ! The question was asked under the empty board; it comes
          ! back there.
          write(*,'(A,I0)') 'DISPLAY ', extra + BOARD_LINES + 2
          call print_help()
          call print_board(board)
          write(*,'(A)') ''
       else
          write(*,'(A)') 'DISPLAY 1'
       end if
       write(*,'(A)') 'X OR O?'
    case (D_AGAIN)
       write(*,'(A,I0)') 'DISPLAY ', extra + BOARD_LINES + 3
       if (helping) call print_help()
       call print_board(board)
       write(*,'(A)') ''
       write(*,'(A)') 'STALEMATE.'
       write(*,'(A)') 'WANT TO PLAY AGAIN?'
    case (D_SELF)
       call print_self()
    case default
       write(*,'(A,I0)') 'DISPLAY ', extra + BOARD_LINES + 1
       if (helping) call print_help()
       call print_board(board)
       write(*,'(A)') ''
    end select
  end subroutine print_screen

  ! Emit a well-formed ERROR frame and exit non-zero (docs/games.md §2.3).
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

end program tictactoe
