"""The war's clock: a war runs on by itself (real-wopr#276).

In the film the war does not wait for David. Once the strike is away it runs
in real time on the big board, whether anybody types or not. The programs
keep no time and must not (they are deterministic), so the clock is the
host's: while a terminal is attached to a war that is running, this module
sends its executive TICK on a timer (`Router.tick`, TICK in
wopr/clock.f), and whatever the executive answers goes down the line
unasked — every third tick the war's report, and after the last tick the
ending, exactly as a typed line would have it.

ONE CLOCK PER WAR. A war is keyed the way the room locks key it: a room's
war by its room, a roomless war by its session. Only one task ticks a war,
however many terminals in the room are attached to it, and the room hub
(gtwhub.py) defers to it: while a live terminal holds a war, the hub only
reads the war back for the wall and never moves it. So a war watched by a
wall runs at exactly the pace of one that is not, and the wall is sent a
frame from each tick as it happens.

WHEN IT RUNS. From the strike: the war is armed by the bare Return that
puts the strike screen up (a QUERY of a war with warheads away), or by any
line that has already let the war run (its clock past 00:00). Listing the
targets does not arm it, so the reports never land between Las Vegas and
Seattle. It stops when the war is over, and when the terminal leaves the
war by its own word (QUIT, LOGON).

HANGING UP DOES NOT STOP IT (real-wopr-programs#214). David hangs up in the
middle of the war and the machine goes on playing: a line that goes with
the strike away leaves its war to this clock, which moves it with no
terminal to answer (`Router.play_on`) at the same pace, to its end. The
wall and the cabinet see it through the room hub, which reads it back as it
reads a war a terminal is on. A terminal that comes back to the war takes
the driving again; no second clock is started, and a war that is over is
not woken.

PACE. A tick every `interval_s`, and never before the line has finished
typing what the last tick (or the last typed answer) put on it
(`scenefeed.line_seconds`): the clock does not run ahead of the screen.

THE REAL WORLD. A room played as the real world (roomstage.py) has the film's
two acts. In the first the war David started is the one NORAD takes for
real: it runs at `real_interval_s`, slowly enough to watch the wall find it
and the DEFCON fall, and it stops at the brink, with the first warheads one
tick from their targets. Nothing lands. (A line typed at the war still
moves it: that is David playing.) When the room jumps ahead to the last act
the war runs at its ordinary pace again, to its end. A war hung up on in
the real world is not played on: it stays where it was left, and the wall
is quiet.
"""

from __future__ import annotations

import asyncio
import logging
import time
from dataclasses import dataclass, field
from typing import Awaitable, Callable

from .attachment import GAME
from .gtwfeed import display_to_feed
from .rooms import room_key
from .roomstage import Stage
from .router import GameSeen, RouteResult, Router
from .runner import CoreBusy, CoreTimeout

log = logging.getLogger("wopr.warclock")

#: The games this clock runs: the war. The executive keeps the same list
#: (RUNSON in wopr/clock.f) and is the one that decides.
RUNS_ON = frozenset({"gtw"})

#: Seconds per tick, chosen by eye on David's line (see the PR for
#: real-wopr#276): the room hub's own pace, so the wall moves as it always has.
DEFAULT_INTERVAL_S = 2.5

#: The real world's pace before the last act, seconds per tick: the DEFCON
#: falls a step every few seconds, and the strike takes most of a minute to
#: reach the brink.
REAL_INTERVAL_S = 6.0

#: A warhead this far along lands on the next tick (a tick is a tenth of a
#: flight, `games/gtw/GTWCOM.INC`).
BRINK = 0.85

#: What a line is handed: the tick's answer. Returns how long the line will
#: take to put it on the screen, in seconds.
Push = Callable[[RouteResult], Awaitable[float]]


@dataclass
class _Line:
    session_id: str
    room_code: str | None
    push: Push
    turn: asyncio.Lock
    busy_until: float = 0.0
    attached: bool = True


@dataclass(frozen=True)
class _Left:
    """A war whose terminal hung up with the strike away: whose row it is
    (roomless, the session that hung up) and the room it is in."""
    session_id: str
    room_code: str | None


def war_key(session_id: str, room_code: str | None) -> str:
    """A room's war is the room's; a roomless war is its session's."""
    return f"room:{room_key(room_code)}" if room_code is not None else f"session:{session_id}"


def at_the_brink(seen: GameSeen | None) -> bool:
    """Would the next tick land a warhead? None of a turn that showed no war
    is no answer either way; the caller keeps what it knew."""
    feed = display_to_feed(seen.feed, seen.status) if seen is not None else {"missiles": []}
    return any(m["progress"] >= BRINK for m in feed["missiles"])


def war_is_running(seen: GameSeen | None) -> bool:
    """Has this turn shown a war that is under way? The strike screen (a
    QUERY with warheads in the air), or any move after the war's clock has
    started. A target being listed is a MOVE at 00:00, and does not count."""
    if seen is None or seen.game_id not in RUNS_ON or seen.status != "PLAYING":
        return False
    feed = display_to_feed(seen.feed, seen.status)
    started = feed["clock"] not in ("--:--", "00:00")
    if seen.verb == "QUERY":
        return started or bool(feed["missiles"])
    return started


class WarClock:
    def __init__(self, router: Router, interval_s: float = DEFAULT_INTERVAL_S,
                 now: Callable[[], float] = time.monotonic,
                 stage: Callable[[str | None], Stage] | None = None,
                 real_interval_s: float = REAL_INTERVAL_S) -> None:
        self.router = router
        self.interval_s = interval_s
        self.real_interval_s = real_interval_s
        self._now = now
        self._stage = stage
        self._lines: dict[str, _Line] = {}
        self._armed: set[str] = set()
        self._tasks: dict[str, asyncio.Task] = {}
        # Set by close(): the host is shutting down and no war starts again.
        self._closed = False
        # The wars whose first warheads are one tick from landing.
        self._brink: set[str] = set()
        # The wars being played on with nobody's terminal on them.
        self._left: dict[str, _Left] = {}
        #: Called with a war that was played on to its end: the session
        #: whose war it is, and its room.
        self.played_out: Callable[[str, str | None], None] | None = None

    # -- the lines -----------------------------------------------------------

    def attach(self, session_id: str, room_code: str | None, push: Push,
               turn: asyncio.Lock) -> None:
        """A terminal's line is up. `turn` is the lock its typed lines are
        answered under: a tick is a turn too, and the two never overlap."""
        self._lines[session_id] = _Line(session_id, room_code, push, turn)

    def detach(self, session_id: str, play_on: bool = True) -> None:
        """The line went. If it went with the strike away and nobody else is
        on the war, the machine plays on (not in the real world, where a war
        left is held where it was, and not with `play_on` false: after the
        lesson there is nothing left to play it for). Otherwise the war's
        clock stops here unless another terminal in the room is still on
        its line."""
        line = self._lines.pop(session_id, None)
        if line is None:
            return
        line.attached = False
        key = war_key(session_id, line.room_code)
        if (play_on and key in self._armed and self._on_the_war(line)
                and self._driver(key) is None and not self._real(line.room_code)):
            self._left[key] = _Left(session_id, line.room_code)
            return
        if not self._lines_of(key):
            self._armed.discard(key)
            self._brink.discard(key)
            task = self._tasks.pop(key, None)
            if task is not None:
                task.cancel()

    def turn_done(self, session_id: str, result: RouteResult, line_s: float) -> None:
        """A typed line was answered: note how long the answer takes to type,
        and start the war's clock if this line has just put the war under way."""
        line = self._lines.get(session_id)
        if line is None:
            return
        line.busy_until = max(line.busy_until, self._now() + line_s)
        key = war_key(session_id, line.room_code)
        self._saw(key, result.seen)
        if war_is_running(result.seen):
            self._arm(key)

    def under_way(self, session_id: str) -> bool:
        """Is this terminal's war running on its clock: the strike is away
        and the war is not over?"""
        line = self._lines.get(session_id)
        return (line is not None and self._on_the_war(line)
                and war_key(session_id, line.room_code) in self._armed)

    # -- what the room hub asks ----------------------------------------------

    def holds(self, room_code: str | None, war_session: str) -> bool:
        """Is a live terminal on this war (a room's, or the roomless war of
        `war_session`)? Then this clock moves it, or it is not under way yet
        and nothing does; the hub only reads it back."""
        if room_code is None:
            line = self._lines.get(war_session)
            return line is not None and self._on_the_war(line)
        return any(self._on_the_war(line) for line in self._lines.values()
                   if line.room_code == room_code)

    def plays_on(self, room_code: str | None, war_session: str) -> bool:
        """Is this clock playing on a war whose terminal hung up? Then the
        hub leaves that war to it, as it leaves one a terminal is on."""
        return war_key(war_session, room_code) in self._left

    def running(self) -> set[str]:
        """The wars being ticked now (for tests and the curious)."""
        return {k for k, t in self._tasks.items() if not t.done()}

    async def close(self) -> None:
        """The host is shutting down: stop every war's clock, and wait until
        each has stopped. Done while the loop still runs (main.py's lifespan),
        so a tick that is starting its program is stopped the ordinary way.
        Left to the loop's own cancel-all at close, before Python 3.13 that
        tick could wait forever for its child's pipes (CPython gh-119710)."""
        # The loops also stop on the flag: on Python 3.11 a cancel that lands
        # as a program's answer arrives can be lost inside asyncio.wait_for.
        self._closed = True
        tasks = list(self._tasks.values())
        for task in tasks:
            task.cancel()
        await asyncio.gather(*tasks, return_exceptions=True)

    # -- the clock -----------------------------------------------------------

    def _lines_of(self, key: str) -> list[_Line]:
        return [line for line in self._lines.values()
                if war_key(line.session_id, line.room_code) == key]

    def _on_the_war(self, line: _Line) -> bool:
        att = self.router.attachment(line.session_id)
        return att.mode == GAME and att.program in RUNS_ON

    def under_way_in(self, room_code: str) -> bool:
        """The same of a room's war, whichever of its terminals is on it."""
        return war_key("", room_code) in self._armed

    def _saw(self, key: str, seen: GameSeen | None) -> None:
        """A turn showed the war: is it at the brink?"""
        if seen is None or seen.game_id not in RUNS_ON:
            return
        if at_the_brink(seen):
            self._brink.add(key)
        else:
            self._brink.discard(key)

    def _held_back(self, line: _Line) -> bool:
        """The real world before the last act (roomstage.py)."""
        return self._stage is not None and self._stage(line.room_code).held_back

    def _real(self, room_code: str | None) -> bool:
        return self._stage is not None and self._stage(room_code).real

    def _pace(self, key: str) -> float:
        lines = self._lines_of(key)
        return self.real_interval_s if lines and self._held_back(lines[0]) else self.interval_s

    def _arm(self, key: str) -> None:
        if self._closed:
            return
        self._armed.add(key)
        task = self._tasks.get(key)
        if task is None or task.done():
            self._tasks[key] = asyncio.create_task(self._run(key))

    def _driver(self, key: str) -> _Line | None:
        on = [line for line in self._lines_of(key) if self._on_the_war(line)]
        return on[0] if on else None

    async def _run(self, key: str) -> None:
        try:
            while key in self._armed and not self._closed:
                await asyncio.sleep(self._pace(key))
                line = self._driver(key)
                if line is None:
                    # Nobody's terminal is on it: the machine plays on, if
                    # the war was hung up on, and otherwise it waits.
                    if not await self._play_on(key):
                        return
                    continue
                self._left.pop(key, None)     # a terminal is back on the war
                if key in self._brink and self._held_back(line):
                    # Nothing lands before the last act: the war waits here.
                    continue
                # Never ahead of the screen: what the last tick or typed
                # answer put on the line is finished first.
                wait = line.busy_until - self._now()
                if wait > 0:
                    await asyncio.sleep(wait)
                running = await self._tick(line)
                if running is None:           # that line left; another may drive
                    continue
                if not running:
                    await self._tell_the_others(key, line)
                    return
        except asyncio.CancelledError:
            raise
        except Exception:                     # never let one war take the host down
            log.exception("war clock failed (%s)", key)
        finally:
            self._armed.discard(key)
            self._brink.discard(key)
            self._left.pop(key, None)
            if self._tasks.get(key) is asyncio.current_task():
                self._tasks.pop(key, None)

    async def _play_on(self, key: str) -> bool:
        """One tick of a war nobody's terminal is on. False when there is
        nothing more to play: the war was not hung up on, it is over, or its
        room has become the real world."""
        left = self._left.get(key)
        if left is None or self._real(left.room_code):
            return False
        try:
            seen = await self.router.play_on(left.session_id, left.room_code, RUNS_ON)
        except (CoreBusy, CoreTimeout):       # a tick missed
            return True
        if seen is not None and seen.status == "PLAYING":
            return True
        if self.played_out is not None:
            self.played_out(left.session_id, left.room_code)
        return False

    async def _tick(self, line: _Line) -> bool | None:
        """One tick on one line. False when the war is no longer running;
        None when the line left it before the tick could be taken."""
        async with line.turn:
            if not line.attached or not self._on_the_war(line):
                return None
            result = await self.router.tick(line.session_id)
            row = await self.router._active_game(line.session_id, line.room_code)
        self._saw(war_key(line.session_id, line.room_code), result.seen)
        await self._push(line, result)
        return row is not None and row.game_id in RUNS_ON

    async def _push(self, line: _Line, result: RouteResult) -> None:
        if not line.attached:
            return
        try:
            seconds = await line.push(result)
        except Exception:                     # a line closing under us
            log.info("war clock: push to %s failed", line.session_id)
            return
        line.busy_until = self._now() + seconds

    async def _tell_the_others(self, key: str, driver: _Line) -> None:
        """The war is over. Any other terminal in the room still on it gets
        its ending now too, rather than on its next keystroke."""
        for line in self._lines_of(key):
            if line is driver or not self._on_the_war(line):
                continue
            async with line.turn:
                if not line.attached:
                    continue
                result = await self.router.tick(line.session_id)
            await self._push(line, result)
