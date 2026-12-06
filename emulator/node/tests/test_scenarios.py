"""The ending-montage scenario names — now the executive's, not the bridge's.

The sweep used to be `app/scenarios.py`, a Python tuple the router appended to
a NO-WIN GTW turn. It is W.O.P.R.'s own voice, so it moved into `wopr/main.f90`
as a DATA table (`wopr/scenarios.inc`), which is how 1983 carried a table like
this. These tests drive the built executive and read the sweep off the wire, so
what they pin is what the machine actually prints — not a second copy of it.

The names are facts shown on screen, reproduced in screen order from the abs0
`wargames` recreation's table. Spellings are the source's, verbatim: the
on-screen list has its own oddities and we do not silently correct them,
exactly as with the router's INDENTIFICATION (fidelity audit 2026-08-03,
real-wopr#161).
"""

from pathlib import Path
import subprocess

import pytest

REPO = Path(__file__).resolve().parents[3]
EXEC = REPO / "wopr" / "harness" / "bin" / "wopr"

needs_executive = pytest.mark.skipif(
    not EXEC.exists(), reason="executive not built (run wopr/harness/build.sh)")


def ending_answer(game: str, display: list[str], feed: tuple[str, ...] = ()) -> list[str]:
    """What the executive answers when `game` comes back NO-WIN with `display`
    on the screen (and `feed` beside it).

    Fed as a canned REPLY, which is exactly how a golden fixture drives it:
    the executive asked its host for the game's move and is being resumed
    with the answer.
    """
    reply = ["MOVED", "STATUS NO-WIN",
             "RESULT A STRANGE GAME. THE ONLY WINNING MOVE IS NOT TO PLAY.",
             f"DISPLAY {len(display)}", *display]
    if feed:
        reply += [f"FEED {len(feed)}", *feed]
    state = [f"MODE GAME {game} - BACKDOOR", "PARENT JOSHUA", "BACKDOOR 1",
             "PENDING -", "FAILURES 0", "TURNS 3", "PHASE MOVE2",
             f"PA1 {game}", "PA2 -"]
    frame = ["SYSTEM/1 wopr INPUT", f"STATE {len(state)}", *state,
             "FACTS 1", "SURFACE home-terminal",
             f"REPLY {game} OK {len(reply)}", *reply, "END"]
    out = subprocess.run([str(EXEC)], input="\n".join(frame) + "\n",
                         capture_output=True, text=True, check=True).stdout
    return out.split("\n")


def montage_answer() -> list[str]:
    """What the executive answers when a live GTW exchange ends NO-WIN."""
    return ending_answer("gtw", ["EXCHANGE COMPLETE"])


def montage_lines() -> list[str]:
    """The DISPLAY of that answer, as the screen says it."""
    lines = montage_answer()
    start = next(i for i, ln in enumerate(lines) if ln.startswith("DISPLAY ")) + 1
    count = int(lines[start - 1].split()[1])
    # The sweep is animated (shifted out, held with SYN, pages cleared with
    # form feeds) and the answer ends with the blank lines that leave the
    # cursor below it. None of that is part of what the screen says.
    shown = [ln.translate({0x0c: None, 0x0e: None, 0x0f: None, 0x16: None})
             for ln in lines[start:start + count]]
    while shown and shown[-1] == "":
        shown.pop()
    return shown


@pytest.fixture(scope="module")
def sweep() -> list[str]:
    """The STRATEGY: column of the table, row by row, each row's WINNER NONE."""
    rows = [ln for ln in montage_lines()
            if ln.endswith("NONE") and not ln.startswith(("STRATEGY:", "WINNER:"))]
    assert all(ln[30:] == "NONE" for ln in rows), "the WINNER column is straight"
    return [ln[:30].strip() for ln in rows]


@needs_executive
def test_the_sweep_is_the_whole_on_screen_table(sweep):
    # Pinned downstream (real-wopr evals/scenarios/e04, tests/test_gtw.py).
    assert len(sweep) == 157
    assert sweep[0] == "USSR FIRST STRIKE"  # the film's first row (F04)
    assert sweep[-1] == "CASPIAN DEFENCE"


@needs_executive
def test_the_screens_own_misspellings_survive_the_move(sweep):
    for odd in ("AUSTRAILIAN MANEUVER", "PALISTANIAN LOCAL", "ROMAINIAN WAR",
                "ISREAL DISCRETIONARY", "PACT MEDIAN", "BURMESE THEATERWIOE"):
        assert odd in sweep, odd
    # CHAD ALERT genuinely appears twice in the sweep; the repeat is kept.
    assert sweep.count("CHAD ALERT") == 2


@needs_executive
def test_the_table_is_followed_by_the_verdict_and_the_greeting(sweep):
    lines = montage_lines()
    # No banners the film does not show: the table, then WINNER:  NONE on a
    # cleared screen, then the professor greeted and the cursor left for him.
    assert not any("STRATEG" in ln and "..." in ln for ln in lines)
    assert lines.index("WINNER:  NONE") > lines.index("STRATEGY:" + " " * 21 + "WINNER:")
    assert lines[-1] == "GREETINGS PROFESSOR FALKEN"
    assert "A STRANGE GAME." not in lines     # that waits for his answer
    assert len(sweep) == 157


def row_times() -> list[int]:
    """How many character times each row of the table is up for, from the
    answer's own FEED: from where one row begins (the map screens clearing
    before it, CLEAR, or its name, STRATEGY, when it has no dark gap) to where
    the next does, the last to the verdict."""
    beats = [ln.split(" ", 3) for ln in montage_answer() if ln.startswith("AT ")]
    cleared = {b[3] for b in beats if b[2] == "CLEAR"}
    starts = [int(b[1]) for b in beats
              if b[2] in ("CLEAR", "VERDICT")
              or (b[2] == "STRATEGY" and b[3].split(" ")[0] not in cleared)]
    return [b - a for a, b in zip(starts, starts[1:])]


@needs_executive
def test_the_sweep_quickens_row_by_row_never_in_a_step():
    rows = row_times()
    assert len(rows) == 157
    assert rows[0] == 112, "the first row is a simulation to watch: five seconds"
    assert rows[-1] == 1, "the last rows are a blur"
    # The first comes out of the dark second, with no dark beat of its own:
    # the second, its beat aside, is the shorter.
    at = sweep_beats()
    assert rows[1] - (at[("STRATEGY", "2")] - at[("CLEAR", "2")]) < rows[0]
    for i, (was, now) in enumerate(zip(rows[1:], rows[2:]), start=3):
        assert now <= was, f"row {i} is slower than the one before"
        # A quarter at most, or the one character time that is the least the
        # line can take off a row.
        assert was - now <= max(1, was // 4), f"row {i}: {was} character times, then {now}"
    # Each of the first dozen is a little shorter than the one before.
    assert all(now < was for was, now in zip(rows[1:12], rows[2:13]))
    # From the first row's pace to the blur over a good part of the table.
    assert rows.index(1) > 40
    # The watched rows, each with its dark beat, seven eighths of the one
    # before: over any five of them, about (7/8)^5 (row by row, the whole
    # character times make it jitter).
    for i in range(1, 7):
        assert abs(rows[i + 5] / rows[i] - (7 / 8) ** 5) < 0.04, f"rows {i + 1} to {i + 6}: {rows[i]}, then {rows[i + 5]}"
    # Ten rows to watch in the first thirty-odd seconds, each after a dark
    # beat, then the quick ones: about 55 seconds on David's line.
    assert 720 <= sum(rows[:10]) <= 780
    assert 1170 <= sum(rows) <= 1250


def sweep_beats() -> dict[tuple[str, str], int]:
    beats = [ln.split(" ", 3) for ln in montage_answer() if ln.startswith("AT ")]
    return {(b[2], b[3].split(" ")[0] if len(b) > 3 else ""): int(b[1]) for b in beats}


def row_start(at: dict[tuple[str, str], int], i: int) -> int:
    """Where row i begins: the maps going dark before it, or its name."""
    if i > 157:
        return at[("VERDICT", "")]
    return at.get(("CLEAR", str(i)), at[("STRATEGY", str(i))])


@needs_executive
def test_a_watched_row_is_the_map_the_launch_the_flight_and_the_picture_left_up():
    at = sweep_beats()
    # The first: its name with the map, half a second before the launch,
    # three in the air, NONE at the impact, a second and a half left up.
    assert at[("LAUNCH", "1")] - at[("STRATEGY", "1")] == 11
    assert at[("NONE", "1")] - at[("LAUNCH", "1")] == 68
    assert row_start(at, 2) - at[("NONE", "1")] == 33
    watched = [i for i in range(1, 158) if ("LAUNCH", str(i)) in at]
    assert watched == list(range(1, len(watched) + 1)) and 10 <= len(watched) <= 20
    flights, lingers = [], []
    for i in watched:
        name, launch, none = (at[(w, str(i))] for w in ("STRATEGY", "LAUNCH", "NONE"))
        assert name < launch < none < row_start(at, i + 1), f"row {i}"
        flights.append(none - launch)
        lingers.append(row_start(at, i + 1) - none)
    # Every part shrinks row by row: flights into flashes, with no cut.
    assert flights == sorted(flights, reverse=True) and flights[-1] <= 6
    assert lingers == sorted(lingers, reverse=True)
    # The first five are long enough to enjoy: every flight over a second
    # and a half, every picture left up most of a second.
    assert min(flights[:5]) >= 36 and min(lingers[:5]) >= 18, (flights[:5], lingers[:5])
    assert flights[9] >= 18, "the tenth flight can still be followed (most of a second)"


@needs_executive
def test_between_watched_rows_the_maps_go_dark_and_the_name_waits_for_the_map():
    at = sweep_beats()
    # The first row comes out of the dark second; each watched row after it
    # out of a dark beat of its own, most of a second at first and
    # shrinking with the row, down to a flicker of one character time.
    assert ("CLEAR", "1") not in at
    gapped = [i for i in range(1, 158) if ("CLEAR", str(i)) in at]
    assert gapped == list(range(2, len(gapped) + 2)), gapped
    assert all(("LAUNCH", str(i)) in at for i in gapped[:10])
    gaps = [at[("STRATEGY", str(i))] - at[("CLEAR", str(i))] for i in gapped]
    assert 18 <= gaps[0] <= 20, gaps
    assert gaps == sorted(gaps, reverse=True) and gaps[-1] == 1, gaps
    for i, g in zip(gapped, gaps):
        assert at[("CLEAR", str(i))] > at[("NONE", str(i - 1))], f"row {i}: dark before the last impact was left up"
        row = row_start(at, i + 1) - at[("STRATEGY", str(i))]
        assert g * 4 <= row, f"row {i}: dark for {g} of {row + g}: a beat, not the row"
    # The terminal types the name when the map comes up after the dark: its
    # row's line holds first, as many character times as the dark lasts.
    rows = [ln for ln in montage_answer() if "NONE" in ln and SYN in ln]
    assert rows[1].startswith(SYN * gaps[0] + "U.S. FIRST STRIKE"), repr(rows[1][:20])
    assert not rows[0].startswith(SYN)


@needs_executive
def test_none_lands_then_a_beat_before_the_next_strategy():
    at = sweep_beats()
    for i in range(1, 158):
        name, none = at[("STRATEGY", str(i))], at[("NONE", str(i))]
        nxt = row_start(at, i + 1)
        think, beat = none - name, nxt - none
        assert beat >= 1, f"row {i}: the next name lands with this row's NONE"
        if ("LAUNCH", str(i)) in at or ("CLEAR", str(i)) in at:
            continue    # a watched row: the wait before NONE is its flight
        assert beat >= think, f"row {i}: {think} to NONE, then only {beat}"
        if think + beat >= 3:
            # Wherever the line has the time, the longer wait is the one after.
            assert think >= 1 and beat > think, f"row {i}: {think} to NONE, then {beat}"


def beats_of(answer: list[str]) -> list[tuple[int, str]]:
    """The answer's timed FEED lines: (character times, the rest)."""
    return [(int(ln.split(" ", 2)[1]), ln.split(" ", 2)[2])
            for ln in answer if ln.startswith("AT ")]


SYN, FF = "\x16", "\x0c"


@needs_executive
def test_the_code_is_found_three_seconds_before_the_screen_clears_for_one():
    # A war ends in a line or two. The wall blinks the found code for three
    # seconds (66 character times) all the same, so the terminal holds its
    # last line for the difference; then both are dark for one second (22).
    answer = montage_answer()
    at = {what: n for n, what in reversed(beats_of(answer))}   # first of each
    assert at["DARK"] - at["CODE"] == 66
    assert at["STRATEGY 1 USSR FIRST STRIKE"] - at["DARK"] == 22
    assert at["CODE"] <= 1, "the code is found as the war's last lines begin"
    clear = next(ln for ln in answer if FF in ln)
    held, blank = clear.split(FF)
    assert held.count(SYN) > 0 and blank.count(SYN) == 22
    typed = at["DARK"] - held.count(SYN) - at["CODE"]
    assert 0 < typed < 66, "the lines are typed, then held: three seconds in all"

    # Tic-tac-toe is still playing when the code is found: nothing is held,
    # the last three seconds of the self-play are the blink.
    board = "\x0e\x0e" + FF + "   |   |" + SYN * 100 + "\x0f"
    answer = ending_answer("tictactoe", [board], ("AT 0 TTT .........", "AT 60 TTT X........"))
    at = {what: n for n, what in reversed(beats_of(answer))}
    # (The board's 100 holds, and the line feed after it.)
    assert at["DARK"] == 101 and at["CODE"] == at["DARK"] - 66
    assert at["STRATEGY 1 USSR FIRST STRIKE"] == at["DARK"] + 22
    clear = next(ln for ln in answer if FF in ln and "|" not in ln)
    assert clear.split(FF)[0].count(SYN) == 0, "no hold before the clear"
