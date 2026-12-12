"""The ending-montage scenario names — now the executive's, not the bridge's.

The sweep used to be `app/scenarios.py`, a Python tuple the router appended to
a NO-WIN GTW turn. It is W.O.P.R.'s own voice, so it moved into the executive
as a DATA table (`wopr/SCENARIO.INC`, in its BLOCK DATA unit), which is how 1983
carried a table like this. These tests drive the built executive and read the sweep off the wire, so
what they pin is what the machine actually prints — not a second copy of it.

The names are facts shown on screen, reproduced in screen order from the abs0
`wargames` recreation's table. Spellings are the source's, verbatim: the
on-screen list has its own oddities and we do not silently correct them,
exactly as with the router's INDENTIFICATION (fidelity audit 2026-08-03,
real-wopr#161).
"""

from pathlib import Path
import shutil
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
    with the answer. Tic-tac-toe has been played on this visit (PLAYED), so
    a war's NO-WIN goes straight to the sweep instead of asking for the
    tic-tac-toe that comes first otherwise.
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
             "FACTS 2", "SURFACE home-terminal", "PLAYED tictactoe",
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


# ---- every strategy is a war the executive plays (wopr/ending.f, PLAYWR,
# from the theatre table wopr/THEATRES.INC); the first rows' flights go to
# the wall in the FEED, a line a flight.

def flights() -> dict[int, list[tuple[int, tuple[float, float], tuple[float, float], int]]]:
    """Each row's flights in the order they were fired: when it leaves
    (character times), from where and for where (lon, lat), and how long it
    is in the air."""
    rows: dict[int, list] = {}
    for at, what in beats_of(montage_answer()):
        if not what.startswith("TRK "):
            continue
        row, lon1, lat1, lon2, lat2, air = what.split(" ")[1:]
        rows.setdefault(int(row), []).append(
            (at, (float(lon1), float(lat1)), (float(lon2), float(lat2)), int(air)))
    return rows


def inside(place: tuple[float, float], *boxes: tuple[float, float, float, float]) -> bool:
    """True if (lon, lat) is in one of the boxes west, south, east, north."""
    return any(w <= place[0] <= e and s <= place[1] <= n for w, s, e, n in boxes)


AMERICA = (-125.0, 24.0, -66.0, 50.0)
SOVIET = (20.0, 35.0, 160.0, 72.0)
#: Soviet missile boats on station off the two American coasts.
BOATS = ((-131.0, 26.0, -119.0, 48.0), (-78.0, 26.0, -64.0, 43.0))


@needs_executive
def test_the_rows_slow_enough_to_watch_carry_their_wars_flights():
    at, rows = sweep_beats(), flights()
    # The watched rows are the first twenty; the blur carries none.
    assert sorted(rows) == list(range(1, 21))
    # As many as the wall used to make up for a row (36 to 38), or more.
    assert all(36 <= len(f) <= 48 for f in rows.values()), {r: len(f) for r, f in rows.items()}
    for row, flown in rows.items():
        launch = at.get(("LAUNCH", str(row)), at[("STRATEGY", str(row))])
        impact = at[("NONE", str(row))]
        for leave, a, b, air in flown:
            assert a != b
            assert launch <= leave and leave + air <= impact, f"row {row}: {leave} + {air}"
            # Nothing has landed with half the flight gone.
            assert 2 * (leave + air - launch) >= impact - launch, f"row {row}"
        assert flown[0][0] == launch, f"row {row}: the first leaves at the launch"
        assert max(leave + air for leave, _, _, air in flown) == impact, f"row {row}: the last lands at NONE"
        # Fired in order: no flight leaves before one fired earlier.
        assert [f[0] for f in flown] == sorted(f[0] for f in flown)


@needs_executive
def test_every_flight_passes_the_walls_whitelist():
    from app.scenefeed import parse_events

    answer = montage_answer()
    sent = [ln for ln in answer if ln.startswith("AT ") and " TRK " in ln]
    passed = [e for e in parse_events("\n".join(answer)) if e["what"] == "TRK"]
    assert len(sent) == len(passed) > 700


@needs_executive
def test_a_strategy_is_fought_where_its_name_says():
    rows = flights()
    # The first strike, and the answer: twenty-four one way, fourteen back.
    strike, answer = rows[1][:24], rows[1][24:]
    assert all(inside(a, SOVIET, *BOATS) and inside(b, AMERICA) for _, a, b, _ in strike)
    assert any(inside(a, *BOATS) for _, a, _, _ in strike) and any(inside(a, SOVIET) for _, a, _, _ in strike)
    assert len(answer) == 14 and all(inside(a, AMERICA) and inside(b, SOVIET) for _, a, b, _ in answer)
    assert min(f[0] for f in answer) > max(f[0] for f in strike), "the answer leaves after the strike"
    strike, answer = rows[2][:24], rows[2][24:]
    assert all(inside(a, AMERICA) and inside(b, SOVIET) for _, a, b, _ in strike)
    assert len(answer) == 14 and all(inside(a, SOVIET, *BOATS) and inside(b, AMERICA) for _, a, b, _ in answer)

    # A war somewhere: eight warheads a side between the two places named,
    # and then the two powers' own.
    def theatre(row: int, first: tuple, second: tuple) -> None:
        local, powers = rows[row][:16], rows[row][16:]
        out = [f for f in local if inside(f[1], first) and inside(f[2], second)]
        back = [f for f in local if inside(f[1], second) and inside(f[2], first)]
        assert len(out) == 8 and len(back) == 8, f"row {row}: {local}"
        assert len(powers) == 20
        assert sum(inside(a, AMERICA) and inside(b, SOVIET) for _, a, b, _ in powers) == 10
        assert sum(inside(a, SOVIET, *BOATS) and inside(b, AMERICA) for _, a, b, _ in powers) == 10

    soviet_asia, china = (75.0, 40.0, 136.0, 57.0), (100.0, 20.0, 127.0, 46.0)
    theatre(7, soviet_asia, china)                                       # USSR CHINA ATTACK
    theatre(6, (29.0, 20.0, 40.0, 34.5), (40.1, 20.0, 60.0, 38.0))       # MIDDLE EAST WAR
    theatre(8, (72.5, 8.0, 92.0, 30.0), (60.0, 23.0, 75.0, 36.0))        # INDIA PAKISTAN WAR
    theatre(3, (-10.0, 36.0, 12.9, 61.0), (13.0, 41.0, 45.0, 61.0))      # NATO / WARSAW PACT
    theatre(12, (-92.0, 8.0, -64.0, 24.0), (-98.0, 25.0, -75.0, 34.0))   # CUBAN PROVOCATION
    # However it began, both powers are struck by the end.
    for row, flown in rows.items():
        assert any(inside(b, AMERICA) for _, _, b, _ in flown), f"row {row}"
        assert any(inside(b, SOVIET) for _, _, b, _ in flown), f"row {row}"


@needs_executive
def test_nobody_wins_any_of_them(sweep):
    # The WINNER column is how each war came out, and each row's NONE beat is
    # sent only when it came out that way: all 157.
    assert len(sweep) == 157
    at = sweep_beats()
    assert all(("NONE", str(i)) in at for i in range(1, 158))


@needs_executive
@pytest.mark.skipif(shutil.which("gfortran") is None, reason="needs gfortran")
def test_a_side_with_nothing_to_fire_loses_so_the_winner_is_worked_out(tmp_path):
    """The same executive built with one card of the theatre table changed:
    in MIDDLE EAST WAR the second side has no warheads. The first side is
    then the only one not ruined, and its name goes up where NONE was."""
    src = REPO / "wopr"
    # A card is the line under the comment that names it.
    table = (src / "THEATRES.INC").read_text().split("\n")
    card = next(i for i, ln in enumerate(table) if ln.endswith("  MIDDLE EAST WAR")) + 1
    assert "   8,   8,     4," in table[card]
    table[card] = table[card].replace("   8,   8,     4,", "   8,   0,     4,")
    (tmp_path / "lib").mkdir()
    for member in [*src.glob("*.f"), *src.glob("*.INC")]:
        (tmp_path / member.name).write_text(member.read_text())
    for member in (src / "lib").iterdir():
        (tmp_path / "lib" / member.name).write_text(member.read_text())
    (tmp_path / "THEATRES.INC").write_text("\n".join(table))
    # As wopr/harness/build.sh builds it.
    subprocess.run(["gfortran", "-std=f95", "-ffixed-form", "-fimplicit-none", "-O2",
                    "-I.", "-Ilib", "-o", "wopr", "main.f", "monitor.f", "resume.f",
                    "clock.f", "ending.f", "screen.f", "lib/sys1lib.f", "lib/chrlib.f"],
                   cwd=tmp_path, check=True)
    # The war's NO-WIN once tic-tac-toe has been played: the sweep at once.
    fixture = (src / "harness" / "tests"
               / "94-a-war-ended-after-tictactoe-runs-the-ending-at-once.in")
    out = subprocess.run([str(tmp_path / "wopr")], input=fixture.read_text(),
                         capture_output=True, text=True, check=True).stdout
    shown = [ln.translate({0x0c: None, 0x0e: None, 0x0f: None, 0x16: None}) for ln in out.split("\n")]
    rows = {ln[:30].strip(): ln[30:] for ln in shown if len(ln) > 30 and ln[29] == " "}
    assert rows["MIDDLE EAST WAR"] == "LEVANT"
    assert rows["USSR CHINA ATTACK"] == "NONE" and rows["MIDDLE EAST HEAVY"] == "NONE"
    # The wall is told NONE for the rows that came out that way, not for this one.
    beats = [ln.split(" ", 2)[2] for ln in out.split("\n") if ln.startswith("AT ")]
    assert "NONE 6" not in beats and "NONE 5" in beats and "NONE 7" in beats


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
