"""A war runs on by itself (real-wopr#276): the war's clock (warclock.py).

Driven through the real executive and the real gtw core, with the film's
keystrokes up to the strike and nothing typed after it."""

import asyncio
import json
from pathlib import Path

import pytest

from app.games import load_catalog
from app.gtwfeed import FEED_PREFIX
from app.gtwhub import GtwRoomHub
from app.joshua import ScriptedJoshua
from app.router import Router
from app.runner import CoreRunner, RunnerConfig
from app.screen import said, stream_text
from app.store import MemoryStore
from app.warclock import WarClock

REPO = Path(__file__).resolve().parent.parent.parent.parent
GAMES_DIR = REPO / "games"

needs_core = pytest.mark.skipif(
    not (GAMES_DIR / "gtw" / "harness" / "bin" / "gtw").exists(),
    reason="core not built (run tools/build.sh)",
)

TICK = 0.01


class CountingRunner(CoreRunner):
    """The real core, counting the engine ticks (MOVE with nothing typed)
    each war receives, whoever sends them."""

    def __init__(self) -> None:
        super().__init__(RunnerConfig(bin_dir=GAMES_DIR))
        self.engine_ticks = 0

    async def run(self, game_id, command, state, move, timeout_s=None, interp_dir=None):
        if game_id == "gtw" and command == "MOVE" and move is None:
            self.engine_ticks += 1
        return await super().run(game_id, command, state, move,
                                 timeout_s=timeout_s, interp_dir=interp_dir)


def _rig(interval_s=TICK):
    store = MemoryStore()
    runner = CountingRunner()
    router = Router(runner, store, {"scripted": ScriptedJoshua({})}, load_catalog(GAMES_DIR))
    clock = WarClock(router, interval_s=interval_s)
    return store, runner, router, clock


class Line:
    """A terminal's line, as the clock sees it: what was pushed, in order."""

    def __init__(self, clock, sid, room=None):
        self.sid = sid
        self.screens: list[str] = []
        self.turn = asyncio.Lock()
        clock.attach(sid, room, self.push, self.turn)
        self.clock = clock

    async def push(self, result) -> float:
        text = stream_text(result.text, result.prompt)
        if text:
            self.screens.append(text)
        return 0.0

    async def type(self, router, text):
        async with self.turn:
            result = await router.handle(self.sid, text)
        self.clock.turn_done(self.sid, result, 0.0)
        return result


async def _to_the_strike(router, line):
    """The film's keystrokes, up to David's bare Return."""
    await line.type(router, "JOSHUA")
    await line.type(router, "NEW gtw")
    for text in ("2", "Las Vegas", "Seattle"):
        await line.type(router, text)
    strike = await line.type(router, "")
    assert "TRAJECTORY HEADING" in strike.text


async def _until(cond, timeout=30.0):
    async def wait():
        while not cond():
            await asyncio.sleep(TICK)
    await asyncio.wait_for(wait(), timeout)


@needs_core
def test_with_no_keystroke_after_the_strike_the_war_plays_out_and_ends():
    """The case the issue measured: after the strike nothing reached the
    terminal until the player typed. Now the war runs on: its report every
    third tick, what landed in between with it (the film's own targets
    among them), then the ending exactly as a typed line plays it."""
    store, runner, router, clock = _rig()

    async def flow():
        player = await store.create_session("home-terminal", "dialup-300", None)
        line = Line(clock, player.id)
        await _to_the_strike(router, line)
        await _until(lambda: store.games[player.id].status == "NO-WIN")
        await _until(lambda: not clock.running())

        reports = [s for s in line.screens if "GAME TIME ELAPSED" in s]
        assert 6 <= len(reports) <= 9, line.screens
        assert "ESTIMATED TIME REMAINING" in reports[0]
        everything = "\n".join(line.screens)
        assert "LAS VEGAS" in everything and "SEATTLE" in everything
        ending = line.screens[-1]
        assert "WINNER:  NONE" in ending
        assert said(ending).endswith("GREETINGS PROFESSOR FALKEN")
        # Every tick of the war was one engine tick: 3 game minutes each.
        assert runner.engine_ticks == 23

        # The professor answers, as after a typed ending.
        closing = await line.type(router, "Hello.")
        assert "A STRANGE GAME.\nTHE ONLY WINNING MOVE IS\nNOT TO PLAY." in closing.text
        clock.detach(player.id)

    asyncio.run(flow())


@needs_core
def test_listing_targets_does_not_start_the_clock():
    """Warheads are away from the first target named, but the war waits for
    the strike: no report may land between Las Vegas and Seattle."""
    store, runner, router, clock = _rig()

    async def flow():
        player = await store.create_session("home-terminal", "dialup-300", None)
        line = Line(clock, player.id)
        for text in ("JOSHUA", "NEW gtw", "2", "Las Vegas"):
            await line.type(router, text)
        await asyncio.sleep(TICK * 20)
        assert not clock.running()
        assert line.screens == []
        assert runner.engine_ticks == 0
        clock.detach(player.id)

    asyncio.run(flow())


@needs_core
@pytest.mark.parametrize("room_code", [None, "WAR276"], ids=["roomless", "in-a-room"])
def test_a_watching_wall_does_not_double_advance_the_war(room_code):
    """One war, one clock. With a wall subscribed, the hub used to move the
    war on its own ticks; it now only reads a war a terminal is on, so every
    engine tick the war gets is one of its clock's, and the war takes the
    same 23 ticks to end as an unwatched one. The wall still gets frames."""
    store, runner, router, clock = _rig(interval_s=TICK * 3)
    hub = GtwRoomHub(store, runner, {"gtw": router.catalog["gtw"]}, router.locks,
                     interval_s=TICK, idle_grace_s=TICK * 5, holds=clock.holds)
    clock_ticks = 0
    real_tick = router.tick

    async def counted_tick(sid):
        nonlocal clock_ticks
        result = await real_tick(sid)
        if result.seen is not None:
            clock_ticks += 1
        return result
    router.tick = counted_tick

    async def flow():
        if room_code is not None:
            await store.create_room(room_code)
        player = await store.create_session("home-terminal", "dialup-300", None, room_code)
        line = Line(clock, player.id, room_code)
        frames: list[dict] = []

        async def wall():
            async for msg in hub.subscribe(room_code):
                if msg.startswith(FEED_PREFIX):
                    frames.append(json.loads(msg[len(FEED_PREFIX):]))
        watcher = asyncio.create_task(wall())
        await asyncio.sleep(TICK * 10)          # the wall is up before the war starts
        await _to_the_strike(router, line)
        await _until(lambda: store.games[player.id].status == "NO-WIN")
        await _until(lambda: not clock.running())
        watcher.cancel()

        assert runner.engine_ticks == clock_ticks == 23
        assert frames and frames[-1]["status"] in ("PLAYING", "NO-WIN")
        assert "WINNER:  NONE" in line.screens[-1]
        clock.detach(player.id)

    asyncio.run(flow())


@needs_core
def test_hanging_up_stops_the_clock():
    """A line that goes takes its war's clock with it: nothing ticks a war
    nobody is attached to (no wall either, here), and nothing is left over."""
    store, runner, router, clock = _rig()

    async def flow():
        player = await store.create_session("home-terminal", "dialup-300", None)
        line = Line(clock, player.id)
        await _to_the_strike(router, line)
        await _until(lambda: runner.engine_ticks >= 3)
        assert clock.running()
        clock.detach(player.id)
        await asyncio.sleep(TICK * 3)
        stopped_at = runner.engine_ticks
        await asyncio.sleep(TICK * 20)
        assert runner.engine_ticks == stopped_at
        assert store.games[player.id].status == "PLAYING"
        assert not clock.running()
        assert clock._lines == {} and clock._armed == set() and clock._tasks == {}

    asyncio.run(flow())


@needs_core
def test_typing_mid_war_still_runs_it_on_one_line_at_a_time():
    """A typed line still lets the war run three ticks and prints its report;
    the clock's ticks and the typed lines take turns, so the war's game time
    is exactly 3 minutes a tick plus 9 a typed line, and the war still ends
    with its ending on the terminal."""
    store, runner, router, clock = _rig(interval_s=TICK * 2)

    async def flow():
        player = await store.create_session("home-terminal", "dialup-300", None)
        line = Line(clock, player.id)
        await _to_the_strike(router, line)
        await _until(lambda: runner.engine_ticks >= 2)
        typed = await line.type(router, "What is the primary goal?")
        assert "GAME TIME ELAPSED" in typed.text
        await _until(lambda: store.games[player.id].status == "NO-WIN")
        await _until(lambda: not clock.running())
        # 23 ticks' worth of war: three of them were the typed line's.
        assert runner.engine_ticks == 20
        assert "WINNER:  NONE" in line.screens[-1]
        clock.detach(player.id)

    asyncio.run(flow())


@needs_core
def test_in_a_room_the_other_terminal_on_the_war_gets_the_ending_too():
    """Two terminals in a room on one war: one clock ticks it (through one of
    them), and when it ends the other is told at once, not on its next line."""
    store, runner, router, clock = _rig()

    async def flow():
        room = await store.create_room("ROOM76")
        a = await store.create_session("home-terminal", "dialup-300", None, room.code)
        b = await store.create_session("norad-terminal", "leased-9600", None, room.code)
        la, lb = Line(clock, a.id, room.code), Line(clock, b.id, room.code)
        await lb.type(router, "JOSHUA")
        await _to_the_strike(router, la)
        await lb.type(router, "NEW gtw")          # attaches to the room's war
        await _until(lambda: store.games[a.id].status == "NO-WIN")
        await _until(lambda: not clock.running())
        assert runner.engine_ticks == 23
        for each in (la, lb):
            assert each.screens and "WINNER:  NONE" in each.screens[-1], each.screens
        clock.detach(a.id)
        clock.detach(b.id)

    asyncio.run(flow())


@needs_core
def test_over_the_line_the_war_reaches_the_terminal_with_nothing_typed(monkeypatch):
    """End to end through /ws/session: the film's keystrokes to the strike,
    then nothing typed, and the reports and the ending arrive on their own,
    with no turn marker after them (a marker would release a line the
    visitor typed ahead before its own answer came)."""
    import dataclasses

    from fastapi.testclient import TestClient
    from screenhelp import screen, send

    from app.config import Settings
    from app.main import create_app

    monkeypatch.setenv("COMMS_MODE", "fast")
    app = create_app(settings=dataclasses.replace(Settings(), war_tick_s=TICK),
                     store=MemoryStore())
    client = TestClient(app)
    body = client.post("/api/session", json={"surface": "home-terminal"}).json()
    sid, token = body["session_id"], body["token"]
    with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        screen(ws)                                    # LOGON:
        for text in ("Joshua", "Global Thermonuclear War",
                     "Later. Let's play Global Thermonuclear War.", "2",
                     "Las Vegas", "Seattle"):
            send(ws, text)
            screen(ws)
        send(ws, "")
        assert "TRAJECTORY HEADING" in screen(ws)
        unasked = ""
        while "GREETINGS PROFESSOR FALKEN" not in said(unasked):
            frame = json.loads(ws.receive_text())
            assert frame["kind"] == "output", frame
            unasked += frame["payload"]
        assert "GAME TIME ELAPSED" in unasked
        assert "WINNER:  NONE" in unasked
        send(ws, "Hello.")
        assert "A STRANGE GAME." in screen(ws)
    assert app.state.war_clock.running() == set()


def test_the_roomless_wall_leaves_an_abandoned_war_for_one_being_played():
    """Live at `make play`: a war left PLAYING by a closed tab kept the public
    wall, and the visitor's own war never reached it. A war a terminal is on
    takes the wall from one nobody is on; it never takes it from another
    visitor's."""
    live = {"visitor", "other"}
    hub = GtwRoomHub(MemoryStore(), None, {}, None,
                     holds=lambda room, sid: room is None and sid in live)

    async def flow():
        q: asyncio.Queue = asyncio.Queue()
        hub._subs["__global__"] = {q}
        hub._following["__global__"] = "abandoned"
        hub.war_moved(None, "visitor", "frame-1")
        hub.war_moved(None, "other", "frame-2")       # another visitor's: not taken
        hub.war_moved(None, "visitor", "frame-3")
        assert [q.get_nowait() for _ in range(q.qsize())] == ["frame-1", "frame-3"]

    asyncio.run(flow())
