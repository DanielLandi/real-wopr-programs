"""The visit (visit.py): what a line has seen that Joshua learns from, kept as
long as the record of the call is: a room's for as long as its stage, a seat's
for 600 s after its last line closes, a bare session's for its own life."""

from app.callback import SEATS_KEPT, WAR_KEPT_S
from app.roomstage import FORGET_S
from app.visit import ROOM_KEPT_S, VISIT_KEPT_S, Visits


class Clock:
    def __init__(self) -> None:
        self.t = 1000.0

    def __call__(self) -> float:
        return self.t


def boards(n: int, last: str = "XXOOOXXOX") -> str:
    """A tic-tac-toe FEED: n games, each from the empty board."""
    lines, at = [], 0
    for _ in range(n):
        lines += [f"AT {at} TTT .........", f"AT {at + 10} TTT X........",
                  f"AT {at + 20} TTT {last}"]
        at += 30
    return "\n".join(lines)


def sweep(rows: int, none: int) -> str:
    """An ending's FEED: a STRATEGY beat for each row, a NONE beat for each
    row nobody won, with the beats around them the wall also gets."""
    lines = ["AT 0 TTT ........."]
    for row in range(1, rows + 1):
        lines += [f"AT {row * 10} STRATEGY {row} U.S. FIRST STRIKE",
                  f"AT {row * 10 + 1} LAUNCH {row}"]
        if row <= none:
            lines.append(f"AT {row * 10 + 2} NONE {row}")
        lines.append(f"AT {row * 10 + 3} CLEAR {row}")
    lines.append(f"AT {rows * 10 + 50} VERDICT")
    return "\n".join(lines)


def test_the_kept_times_are_the_record_of_the_calls():
    assert VISIT_KEPT_S == WAR_KEPT_S == 600.0
    assert ROOM_KEPT_S == FORGET_S


def test_ttt_played_counts_a_self_play_run():
    v = Visits(Clock())
    v.bind("s1", seat="A")
    v.saw_game("s1", "tictactoe", "NO-WIN", boards(16))
    assert v.s_lines("s1") == ["tictactoe 16 0"]
    assert v.played_facts("s1") == ["PLAYED tictactoe"]


def test_ttt_played_counts_a_draw():
    v = Visits(Clock())
    v.bind("s1", seat="A")
    v.saw_game("s1", "tictactoe", "DRAW", "")       # no boards in the feed
    assert v.s_lines("s1") == ["tictactoe 1 0"]
    assert v.played_facts("s1") == ["PLAYED tictactoe"]


def test_ttt_won_by_someone_counts_a_winner():
    v = Visits(Clock())
    v.saw_game("s1", "tictactoe", "WIN", boards(1))
    assert v.s_lines("s1") == ["tictactoe 1 1"]


def test_ttt_still_playing_is_not_played():
    v = Visits(Clock())
    v.saw_game("s1", "tictactoe", "PLAYING", boards(1))
    v.saw_game("s1", "gtw", "NO-WIN", boards(3))
    assert v.s_lines("s1") == [] and v.played_facts("s1") == []


def test_sweep_counts_rows_and_winners():
    v = Visits(Clock())
    v.bind("s1", seat="A")
    v.saw_feed("s1", sweep(3, 2))
    assert v.s_lines("s1") == ["gtw 3 1"]
    assert v.played_facts("s1") == []        # the sweep is not tic-tac-toe
    v.saw_feed("s1", sweep(157, 157))         # a later sweep replaces it
    assert v.s_lines("s1") == ["gtw 157 0"]
    v.saw_feed("s1", "AT 0 TTT .........\nAT 5 VERDICT")   # no table: no change
    assert v.s_lines("s1") == ["gtw 157 0"]


def test_both_lines_tictactoe_first():
    v = Visits(Clock())
    v.saw_feed("s1", sweep(5, 5))
    v.saw_game("s1", "tictactoe", "NO-WIN", boards(2))
    assert v.s_lines("s1") == ["tictactoe 2 0", "gtw 5 0"]


def test_nothing_until_something_happens():
    v = Visits(Clock())
    v.bind("s1", seat="A")
    v.saw_feed("s1", "")
    v.saw_feed("s1", "AT 0 GREETING")
    v.saw_game("s1", "gtw", "PLAYING", "")
    assert v.played_facts("s1") == []
    assert v.s_lines("s1") == []
    v.line_closed("s1", ["GOAL WIN GTW"])
    v.bind("s2", seat="A")
    assert v.memory_of("s2") is None          # no state: the record is not kept


def test_visit_keyed_by_room():
    clock = Clock()
    v = Visits(clock)
    v.bind("s1", room="ROOM1", seat="A")      # the room wins over the seat
    assert v.key_of("s1") == ("room", "ROOM1")
    v.saw_game("s1", "tictactoe", "NO-WIN", boards(4))
    v.line_closed("s1", ["REC 1"])
    clock.t += 3600                           # a reload, an hour later
    v.bind("s2", room="ROOM1")
    assert v.played_facts("s2") == ["PLAYED tictactoe"]
    assert v.memory_of("s2") == ["REC 1"]
    v.bind("s3", seat="A")                    # the seat alone is another visit
    assert v.played_facts("s3") == []
    v.line_closed("s2", None)                 # a line with no record keeps the old
    v.bind("s4", room="ROOM1")
    assert v.memory_of("s4") == ["REC 1"]
    v.line_closed("s4", None)
    clock.t += ROOM_KEPT_S + 1
    v.bind("s5", room="ROOM1")
    assert v.played_facts("s5") == [] and v.memory_of("s5") is None


def test_visit_follows_seat_redial():
    clock = Clock()
    v = Visits(clock)
    v.bind("s1", seat="A")
    assert v.key_of("s1") == ("seat", "A")
    v.saw_game("s1", "tictactoe", "NO-WIN", boards(16))
    v.saw_feed("s1", sweep(3, 3))
    v.line_closed("s1", ["REC 1"])
    clock.t += VISIT_KEPT_S - 1
    v.bind("s2", seat="A")                    # the call-back, or a redial
    assert v.played_facts("s2") == ["PLAYED tictactoe"]
    assert v.s_lines("s2") == ["tictactoe 16 0", "gtw 3 0"]
    assert v.memory_of("s2") == ["REC 1"]
    v.line_closed("s2", ["REC 2"])
    clock.t += VISIT_KEPT_S - 1               # runs from the last close
    v.bind("s3", seat="A")
    assert v.memory_of("s3") == ["REC 2"]
    v.line_closed("s3", None)
    clock.t += VISIT_KEPT_S + 1
    v.bind("s4", seat="A")
    assert v.played_facts("s4") == [] and v.s_lines("s4") == []
    assert v.memory_of("s4") is None


def test_open_line_never_expires():
    clock = Clock()
    v = Visits(clock)
    v.bind("s1", seat="A")
    v.saw_game("s1", "tictactoe", "NO-WIN", boards(1))
    clock.t += 10 * VISIT_KEPT_S
    assert v.played_facts("s1") == ["PLAYED tictactoe"]
    v.bind("s2", seat="A")                    # a second line while it is open
    assert v.played_facts("s2") == ["PLAYED tictactoe"]
    v.line_closed("s1", ["REC"])
    clock.t += 10 * VISIT_KEPT_S              # s2 is still up
    assert v.memory_of("s2") == ["REC"]


def test_seats_kept_bound():
    clock = Clock()
    v = Visits(clock)
    for n in range(SEATS_KEPT + 1):
        sid = f"s{n}"
        v.bind(sid, seat=f"seat{n}")
        v.saw_game(sid, "tictactoe", "NO-WIN", boards(1))
        v.line_closed(sid, [f"REC {n}"])
        clock.t += 1
    v.bind("x1", seat="seat1")                # the next oldest is still there
    assert v.memory_of("x1") == ["REC 1"]
    v.bind("x0", seat="seat0")                # the oldest has gone
    assert v.played_facts("x0") == [] and v.memory_of("x0") is None


def test_session_key_without_room_or_seat():
    v = Visits(Clock())
    assert v.key_of("s1") == ("session", "s1")
    v.bind("s1")
    assert v.key_of("s1") == ("session", "s1")
    v.saw_game("s1", "tictactoe", "NO-WIN", boards(2))
    assert v.played_facts("s1") == ["PLAYED tictactoe"]
    assert v.played_facts("s2") == []         # another session is another visit
    v.line_closed("s1", ["REC"])
    assert v.played_facts("s1") == [] and v.memory_of("s1") is None


def test_a_session_learning_its_seat_brings_what_it_saw():
    """The relay names the seat after the line is up: what the line saw before
    that is the seat's visit's."""
    v = Visits(Clock())
    v.bind("s1")
    v.saw_game("s1", "tictactoe", "NO-WIN", boards(2))
    v.bind("s1", seat="A")
    assert v.key_of("s1") == ("seat", "A")
    assert v.played_facts("s1") == ["PLAYED tictactoe"]
    v.line_closed("s1", ["REC"])
    v.bind("s2", seat="A")
    assert v.memory_of("s2") == ["REC"]


def test_a_session_learning_its_seat_adds_to_what_the_seat_saw():
    v = Visits(Clock())
    v.bind("s1", seat="A")
    v.saw_game("s1", "tictactoe", "NO-WIN", boards(16))
    v.line_closed("s1", None)
    v.bind("s2")
    v.saw_game("s2", "tictactoe", "WIN", boards(1))
    v.bind("s2", seat="A")
    assert v.s_lines("s2") == ["tictactoe 17 1"]


def test_a_visit_nobody_holds_goes_on_the_clock():
    """A tick that lands after its line closed sees the ending under the
    bare session: nobody will close that visit, so the clock drops it."""
    clock = Clock()
    v = Visits(clock)
    v.bind("s1", seat="A")
    v.line_closed("s1", None)
    v.saw_feed("s1", sweep(3, 3))             # after the close: ("session", "s1")
    assert v.s_lines("s1") == ["gtw 3 0"]
    clock.t += VISIT_KEPT_S + 1
    v.bind("s2", seat="B")
    assert ("session", "s1") not in v._visits
    assert v.s_lines("s1") == []
