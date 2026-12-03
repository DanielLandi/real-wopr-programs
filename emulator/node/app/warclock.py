"""The war's clock: a war runs on by itself (real-wopr#276).

In the film the war does not wait for David. Once the strike is away it runs
in real time on the big board, whether anybody types or not. The programs
keep no time and must not (they are deterministic), so the clock is the
host's: while a terminal is attached to a war that is running, this module
sends its executive TICK on a timer (`Router.tick`, `clock_tick` in
wopr/main.f90), and whatever the executive answers goes down the line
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
Seattle. It stops when the war is over, when the terminal leaves the war
(QUIT, LOGON), and when the line goes (hang-up, closed tab): a war nobody
is attached to is not ticked by this clock.

PACE. A tick every `interval_s`, and never before the line has finished
typing what the last tick (or the last typed answer) put on it
(`scenefeed.line_seconds`): the clock does not run ahead of the screen.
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
from .router import GameSeen, RouteResult, Router
from .store import GameState

log = logging.getLogger("wopr.warclock")

#: The games this clock runs: the war. The executive keeps the same list
#: (`runs_on` in wopr/main.f90) and is the one that decides.
RUNS_ON = frozenset({"gtw"})

#: Seconds per tick, chosen by eye on David's line (see the PR for
#: real-wopr#276): the room hub's own pace, so the wall moves as it always has.
DEFAULT_INTERVAL_S = 2.5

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


def war_key(session_id: str, room_code: str | None) -> str:
    """A room's war is the room's; a roomless war is its session's."""
    return f"room:{room_key(room_code)}" if room_code is not None else f"session:{session_id}"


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
                 now: Callable[[], float] = time.monotonic) -> None:
        self.router = router
        self.interval_s = interval_s
        self._now = now
        self._lines: dict[str, _Line] = {}
        self._armed: set[str] = set()
        self._tasks: dict[str, asyncio.Task] = {}

    # -- the lines -----------------------------------------------------------

    def attach(self, session_id: str, room_code: str | None, push: Push,
               turn: asyncio.Lock) -> None:
        """A terminal's line is up. `turn` is the lock its typed lines are
        answered under: a tick is a turn too, and the two never overlap."""
        self._lines[session_id] = _Line(session_id, room_code, push, turn)

    def detach(self, session_id: str) -> None:
        """The line went. Its war stops here unless another terminal in the
        room is still on it."""
        line = self._lines.pop(session_id, None)
        if line is None:
            return
        line.attached = False
        key = war_key(session_id, line.room_code)
        if not self._lines_of(key):
            self._armed.discard(key)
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
        if war_is_running(result.seen):
            self._arm(war_key(session_id, line.room_code))

    # -- what the room hub asks ----------------------------------------------

    def holds(self, room_code: str | None, game: GameState) -> bool:
        """Is a live terminal on this war? Then this clock moves it, or it is
        not under way yet and nothing does; the hub only reads it back."""
        if game.game_id not in RUNS_ON:
            return False
        if room_code is None:
            line = self._lines.get(game.session_id)
            return line is not None and self._on_the_war(line)
        return any(self._on_the_war(line) for line in self._lines.values()
                   if line.room_code == room_code)

    def running(self) -> set[str]:
        """The wars being ticked now (for tests and the curious)."""
        return {k for k, t in self._tasks.items() if not t.done()}

    # -- the clock -----------------------------------------------------------

    def _lines_of(self, key: str) -> list[_Line]:
        return [line for line in self._lines.values()
                if war_key(line.session_id, line.room_code) == key]

    def _on_the_war(self, line: _Line) -> bool:
        att = self.router.attachment(line.session_id)
        return att.mode == GAME and att.program in RUNS_ON

    def _arm(self, key: str) -> None:
        self._armed.add(key)
        task = self._tasks.get(key)
        if task is None or task.done():
            self._tasks[key] = asyncio.create_task(self._run(key))

    def _driver(self, key: str) -> _Line | None:
        on = [line for line in self._lines_of(key) if self._on_the_war(line)]
        return on[0] if on else None

    async def _run(self, key: str) -> None:
        try:
            while key in self._armed:
                await asyncio.sleep(self.interval_s)
                line = self._driver(key)
                if line is None:
                    return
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
            if self._tasks.get(key) is asyncio.current_task():
                self._tasks.pop(key, None)

    async def _tick(self, line: _Line) -> bool | None:
        """One tick on one line. False when the war is no longer running;
        None when the line left it before the tick could be taken."""
        async with line.turn:
            if not line.attached or not self._on_the_war(line):
                return None
            result = await self.router.tick(line.session_id)
            row = await self.router._active_game(line.session_id, line.room_code)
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
