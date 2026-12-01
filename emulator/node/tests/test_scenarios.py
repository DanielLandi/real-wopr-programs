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


def montage_answer() -> list[str]:
    """What the executive answers when a live GTW exchange ends NO-WIN.

    Fed as a canned REPLY, which is exactly how a golden fixture drives it:
    the executive asked its host for GTW's move and is being resumed with the
    answer.
    """
    reply = ["MOVED", "STATUS NO-WIN",
             "RESULT A STRANGE GAME. THE ONLY WINNING MOVE IS NOT TO PLAY.",
             "DISPLAY 1", "EXCHANGE COMPLETE"]
    state = ["MODE GAME gtw - BACKDOOR", "PARENT JOSHUA", "BACKDOOR 1",
             "PENDING -", "FAILURES 0", "TURNS 3", "PHASE MOVE2",
             "PA1 gtw", "PA2 -"]
    frame = ["SYSTEM/1 wopr INPUT", f"STATE {len(state)}", *state,
             "FACTS 1", "SURFACE home-terminal",
             f"REPLY gtw OK {len(reply)}", *reply, "END"]
    out = subprocess.run([str(EXEC)], input="\n".join(frame) + "\n",
                         capture_output=True, text=True, check=True).stdout
    return out.split("\n")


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
    answer's own FEED: one STRATEGY beat to the next, the last to the verdict."""
    beats = [ln.split(" ", 3) for ln in montage_answer() if ln.startswith("AT ")]
    starts = [int(b[1]) for b in beats if b[2] in ("STRATEGY", "VERDICT")]
    return [b - a for a, b in zip(starts, starts[1:])]


@needs_executive
def test_the_sweep_quickens_row_by_row_never_in_a_step():
    rows = row_times()
    assert len(rows) == 157
    assert rows[0] >= 22, "the first row is up for a second, long enough to read"
    assert rows[-1] == 1, "the last rows are a blur"
    for i, (was, now) in enumerate(zip(rows, rows[1:]), start=2):
        assert now <= was, f"row {i} is slower than the one before"
        # A quarter at most, or the one character time that is the least the
        # line can take off a row.
        assert was - now <= max(1, was // 4), f"row {i}: {was} character times, then {now}"
    # From the first row's pace to the blur over a good part of the table.
    assert rows.index(1) > 40
    # About as long as it always was: 17 seconds on David's line.
    assert 330 <= sum(rows) <= 420


@needs_executive
def test_none_lands_then_a_beat_before_the_next_strategy():
    beats = [ln.split(" ", 3) for ln in montage_answer() if ln.startswith("AT ")]
    at = {(b[2], b[3].split(" ")[0] if len(b) > 3 else ""): int(b[1]) for b in beats}
    for i in range(1, 158):
        name, none = at[("STRATEGY", str(i))], at[("NONE", str(i))]
        nxt = at[("STRATEGY", str(i + 1))] if i < 157 else at[("VERDICT", "")]
        think, beat = none - name, nxt - none
        assert beat >= 1, f"row {i}: the next name lands with this row's NONE"
        assert beat >= think, f"row {i}: {think} to NONE, then only {beat}"
        if think + beat >= 3:
            # Wherever the line has the time, the longer wait is the one after.
            assert think >= 1 and beat > think, f"row {i}: {think} to NONE, then {beat}"
    # The first row: its NONE within half a second, then two thirds of one.
    assert at[("NONE", "1")] - at[("STRATEGY", "1")] == 9
    assert at[("STRATEGY", "2")] - at[("NONE", "1")] == 15
