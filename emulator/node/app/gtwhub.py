"""One GTW ticker per room. Replaces the per-connection observe_gtw loop,
which advanced the shared simulation once per observer socket (double-advance)
and raced the player's moves. Ticks run under the same RoomLocks the router
uses, so a room's game has exactly one writer at a time.

A war a live terminal is on belongs to that terminal's clock (warclock.py,
real-wopr#276): one clock per war. The hub then only reads it back for the
wall (QUERY, nothing written) and never moves it, so a war runs at the same
pace whether or not a wall is watching. A war hung up on with the strike
away stays that clock's (real-wopr-programs#214), and the hub reads it back
the same way. What is left for the hub to move is a war nobody's terminal is
on that was never under way, for as long as a wall watches, as it always
has. The roomless wall follows one war until it is over rather than
whichever roomless war moved last.

A room played as the real world (roomstage.py) is shown only what a
terminal is doing: the hub relays the war a terminal is on and nothing else.
A war whose terminal hung up is neither moved nor shown, and a finished one
is not kept on the wall.

The hub is also how a room's instruments are told the room's stage
(`WOPR-ROOM`) and what the machine is doing (`WOPR-STATUS`,
machinestatus.py): once when they start watching, and again whenever it
changes (`publish`)."""

from __future__ import annotations

import asyncio
import logging
from typing import Callable

from .gtwfeed import display_to_feed, feed_line
from .machinestatus import MachineStatus
from .rooms import RoomLocks, room_key
from .roomstage import RoomStages
from .runner import CoreBusy, CoreError, CoreRunner, CoreTimeout
from .store import GLOBAL_ROOM_KEY, GameState, Store

#: Is a live terminal on this war? (WarClock.holds: the room code, or None and
#: the session whose roomless war it is.)
Holds = Callable[[str | None, str], bool]

log = logging.getLogger("wopr.gtwhub")


class GtwRoomHub:
    def __init__(self, store: Store, runner: CoreRunner, catalog: dict,
                 locks: RoomLocks, interval_s: float = 2.5, idle_grace_s: float = 5.0,
                 holds: Holds | None = None, stages: RoomStages | None = None,
                 machine: MachineStatus | None = None,
                 plays_on: Holds | None = None) -> None:
        self.store = store
        self.runner = runner
        self.catalog = catalog
        self.locks = locks
        self.interval_s = interval_s
        self.idle_grace_s = idle_grace_s
        self._subs: dict[str, set[asyncio.Queue[str]]] = {}
        self._tasks: dict[str, asyncio.Task] = {}
        # Set by close(): the host is shutting down and no room ticks again.
        self._closed = False
        self._last_status: dict[str, str] = {}
        self.holds = holds
        # Is the war's clock playing this war on with its terminal gone?
        # (WarClock.plays_on, the same arguments.)
        self.plays_on = plays_on
        self.stages = stages
        self.machine = machine
        # room key -> the session whose war the wall is showing.
        self._following: dict[str, str] = {}
        # room key -> the last war the roomless wall saw of the session it
        # follows. Once the ending chains tic-tac-toe on that session, its
        # row is no longer the war, and the wall's ended frame comes from here.
        self._last_war: dict[str, GameState] = {}

    async def subscribe(self, room_code: str | None):
        key = room_key(room_code)
        q: asyncio.Queue[str] = asyncio.Queue(maxsize=8)
        self._subs.setdefault(key, set()).add(q)
        # Someone new is watching: what the room is playing comes first.
        stage_line = self.stages.line(room_code) if self.stages is not None else None
        if stage_line is not None:
            q.put_nowait(stage_line)
        # And what the machine is doing, for its cabinet (machinestatus.py).
        if self.machine is not None:
            q.put_nowait(self.machine.line(room_code))
        if key not in self._tasks and not self._closed:
            self._tasks[key] = asyncio.create_task(self._tick_loop(key, room_code))
        try:
            while True:
                yield await q.get()
        finally:
            self._subs[key].discard(q)

    async def close(self) -> None:
        """The host is shutting down: stop every room's ticks and wait until
        they have stopped, for the reason WarClock.close gives."""
        self._closed = True
        tasks = list(self._tasks.values())
        for task in tasks:
            task.cancel()
        await asyncio.gather(*tasks, return_exceptions=True)

    def publish(self, room_code: str | None, line: str) -> None:
        """Hand one message to everything watching this room now (the ending,
        scenefeed.py). Not repeated: a wall that opens later has missed it."""
        self._send(room_key(room_code), line)

    def war_moved(self, room_code: str | None, war_session: str, line: str) -> None:
        """A frame of a war that just moved on a terminal (a tick of its clock
        or a typed line), sent to the wall at once so it moves with the
        terminal. The roomless wall takes it only from the war it follows."""
        key = room_key(room_code)
        if not self._subs.get(key):
            return
        if room_code is None:
            # A war a visitor is playing takes the wall from one nobody is
            # playing any more (a tab closed mid-war), never from another
            # visitor's.
            following = self._following.get(key)
            if following not in (None, war_session) and self._held(None, following):
                return
            self._follow(key, war_session)
        self._send(key, line)

    async def defcon(self, room_code: str | None) -> int | None:
        """The DEFCON of the war this room's wall follows, read back now, or
        None when the wall has no war to follow: the war the ticks choose (a
        room's playing war, in the real world only while a terminal is on
        it; the roomless wall's own), nothing moved. The operator's console
        reads it for its status line (main.py). A core that is busy or slow
        raises, as it does for a tick."""
        if room_code is None:
            sid = self._following.get(room_key(None))
            game = await self.store.get_active_game(sid) if sid is not None else None
        else:
            game = await self.store.get_latest_game("gtw", room_code)
        if game is None or game.game_id != "gtw":
            return None
        if (self.stages is not None and self.stages.get(room_code).real
                and not self._held(room_code, game.session_id)):
            return None
        resp = await self.runner.run("gtw", "QUERY", game.state, None,
                                     timeout_s=self.catalog["gtw"].timeout_s)
        return display_to_feed(resp.feed, game.status)["defcon"]

    def _held(self, room_code: str | None, war_session: str) -> bool:
        return self.holds is not None and self.holds(room_code, war_session)

    def _send(self, key: str, line: str) -> None:
        for q in list(self._subs.get(key, ())):
            if q.full():
                try:
                    q.get_nowait()
                except asyncio.QueueEmpty:
                    pass
            q.put_nowait(line)

    async def _tick_loop(self, key: str, room_code: str | None) -> None:
        idle = 0.0
        try:
            while not self._closed:
                if not self._subs.get(key):
                    idle += self.interval_s
                    if idle >= self.idle_grace_s:
                        return
                    await asyncio.sleep(self.interval_s)
                    continue
                idle = 0.0
                line = await self._tick_once(key, room_code)
                if line is not None:
                    for q in list(self._subs.get(key, ())):
                        if q.full():          # slow consumer: drop oldest frame
                            try:
                                q.get_nowait()
                            except asyncio.QueueEmpty:
                                pass
                        q.put_nowait(line)
                await asyncio.sleep(self.interval_s)
        finally:
            # Teardown prunes ALL per-room bookkeeping, not just the task —
            # otherwise _subs/_last_status grow one entry per dead room (#44).
            # Keep a _subs entry only if a new subscriber raced in ahead of us.
            self._tasks.pop(key, None)
            self._last_status.pop(key, None)
            self._following.pop(key, None)
            self._last_war.pop(key, None)
            if not self._subs.get(key):
                self._subs.pop(key, None)

    async def _tick_once(self, key: str, room_code: str | None) -> str | None:
        # A roomless subscriber's ticks must only ever see roomless games —
        # GLOBAL_ROOM_KEY scopes the lookup to sessions with room_code=None,
        # not "any playing game" (that would double-advance a roomed war
        # under both its own room lock and the __global__ lock).
        lookup_room = room_code if room_code is not None else GLOBAL_ROOM_KEY
        try:
            async with self.locks.lock(key):
                game = await self._playing(key, room_code, lookup_room)
                real = self.stages is not None and self.stages.get(room_code).real
                if real and (game is None or not self._held(room_code, game.session_id)):
                    # The real world: nothing is on the wall that a terminal
                    # is not doing now.
                    return None
                if game is not None and (
                        self._held(room_code, game.session_id)
                        or (self.plays_on is not None
                            and self.plays_on(room_code, game.session_id))):
                    # The war's clock moves this war (or a terminal is on it
                    # and it is not under way yet): read it back for the
                    # wall, write nothing.
                    resp = await self.runner.run("gtw", "QUERY", game.state, None,
                                                 timeout_s=self.catalog["gtw"].timeout_s)
                    status = game.status
                elif game is not None:
                    resp = await self.runner.run("gtw", "MOVE", game.state, None,
                                                 timeout_s=self.catalog["gtw"].timeout_s)
                    await self.store.upsert_game(GameState(
                        session_id=game.session_id, game_id="gtw", state=resp.state,
                        status=resp.status, turn=game.turn + 1,
                        interpretation=game.interpretation))
                    status = resp.status
                else:
                    # No live war. If the room's latest war just ended (a
                    # player move can flip it terminal between ticks), keep
                    # serving its terminal frame — QUERY renders the state
                    # without advancing it, and nothing is upserted — so the
                    # board shows NO-WIN/the montage instead of freezing on
                    # the last mid-war frame.
                    game = await self._ended(key, lookup_room)
                    if game is None:
                        return None
                    resp = await self.runner.run("gtw", "QUERY", game.state, None,
                                                 timeout_s=self.catalog["gtw"].timeout_s)
                    status = game.status
        except (CoreBusy, CoreTimeout, CoreError) as exc:
            log.info("gtw tick skipped (%s): %s", key, type(exc).__name__)
            return None
        except Exception:                     # never let a store fault kill the room
            log.exception("gtw tick failed (%s)", key)
            return None
        if status != self._last_status.get(key):   # log transitions, not ticks
            self._last_status[key] = status
            await self.store.log_event(game.session_id, "core", "system",
                                       {"game": "gtw", "event": "observe-tick",
                                        "status": status, "room": key})
        return feed_line(resp.feed, status)

    async def _playing(self, key: str, room_code: str | None,
                       lookup_room: str) -> GameState | None:
        """The war this room's wall shows. A room has one; the roomless wall
        keeps to the war it is following while that one is on, so two
        visitors' wars do not take turns on it."""
        if room_code is None:
            sid = self._following.get(key)
            if sid is not None:
                game = await self.store.get_active_game(sid)
                if game is not None and game.game_id == "gtw":
                    self._last_war[key] = game
                    return game
        game = await self.store.get_latest_game("gtw", lookup_room)
        if game is not None and room_code is None:
            self._follow(key, game.session_id)
            self._last_war[key] = game
        return game

    def _follow(self, key: str, war_session: str) -> None:
        """The roomless wall follows WAR_SESSION's war from now on; what it
        remembered of another session's war is dropped."""
        if self._following.get(key) != war_session:
            self._last_war.pop(key, None)
        self._following[key] = war_session

    async def _ended(self, key: str, lookup_room: str) -> GameState | None:
        """No war on: the one the wall was following, finished, or else the
        room's latest. Once the ending has chained tic-tac-toe on the
        followed session, its row is that game: the war is the one the wall
        last saw, not the newest roomless war of another visitor."""
        sid = self._following.get(key)
        if sid is not None:
            game = await self.store.get_active_game(sid, playing_only=False)
            if game is not None and game.game_id == "gtw":
                self._last_war[key] = game
                return game
            last = self._last_war.get(key)
            if last is not None and last.session_id == sid:
                return last
        return await self.store.get_latest_game("gtw", lookup_room, playing_only=False)
