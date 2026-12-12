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
from app.rooms import RoomLocks
from app.runner import CoreError, CoreRunner, RunnerConfig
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
        assert "TRAJECTORY HEADING" in reports[0]
        everything = "\n".join(line.screens)
        assert "LAS VEGAS" in everything and "SEATTLE" in everything
        ending = line.screens[-1]
        assert "WINNER:  NONE" in ending
        assert said(ending).endswith("GREETINGS PROFESSOR FALKEN")
        # Every tick of the war was one engine tick: 3 game minutes each.
        assert runner.engine_ticks == 22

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
    same 22 ticks to end as an unwatched one. The wall still gets frames."""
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

        assert runner.engine_ticks == clock_ticks == 22
        assert frames and frames[-1]["status"] in ("PLAYING", "NO-WIN")
        assert "WINNER:  NONE" in line.screens[-1]
        clock.detach(player.id)

    asyncio.run(flow())


#: The ticks one clock takes to play a war out. Two clocks on the same war
#: would take about twice as many.
WHOLE_WAR = range(20, 27)


@needs_core
@pytest.mark.parametrize("room_code", [None, "WAR214"], ids=["roomless", "in-a-room"])
def test_hanging_up_mid_war_does_not_stop_it(room_code):
    """David hangs up with the strike away and the machine plays on
    (real-wopr-programs#214): the same war, on the same clock, to its end in
    as many ticks as it takes with one, with no terminal attached. A watching wall sees it
    through the hub, which reads this war back and never moves it. When it
    is over nothing is left running, and nothing wakes it."""
    store, runner, router, clock = _rig(interval_s=TICK * 3)
    hub = GtwRoomHub(store, runner, {"gtw": router.catalog["gtw"]}, router.locks,
                     interval_s=TICK, idle_grace_s=TICK * 5, holds=clock.holds,
                     plays_on=clock.plays_on)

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
        await _to_the_strike(router, line)
        await _until(lambda: runner.engine_ticks >= 3)
        assert clock.under_way(player.id)
        clock.detach(player.id)                  # the line goes
        left_at, seen = runner.engine_ticks, len(line.screens)
        assert clock.plays_on(room_code, player.id) and not clock.holds(room_code, player.id)

        await _until(lambda: store.games[player.id].status == "NO-WIN")
        await _until(lambda: not clock.running())
        await _until(lambda: frames[-1]["status"] == "NO-WIN")
        watcher.cancel()
        assert left_at < runner.engine_ticks and runner.engine_ticks in WHOLE_WAR
        ended = runner.engine_ticks
        assert len(line.screens) == seen         # nothing is sent down a dead line
        assert clock._lines == {} and clock._armed == set() and clock._left == {}

        await asyncio.sleep(TICK * 20)           # over is over
        assert runner.engine_ticks == ended and not clock.running()

    asyncio.run(flow())


@needs_core
def test_a_host_shutting_down_mid_war_stops_the_clock_and_the_wall():
    """The host's lifespan closes the clock and the hub (main.py) while the
    loop still runs: every task they started is stopped and finished there,
    so none is left for the loop's own cancel-all to catch starting a
    program, and nothing starts again after."""
    store, runner, router, clock = _rig()
    hub = GtwRoomHub(store, runner, {"gtw": router.catalog["gtw"]}, router.locks,
                     interval_s=TICK, idle_grace_s=TICK * 5, holds=clock.holds,
                     plays_on=clock.plays_on)

    async def flow():
        player = await store.create_session("home-terminal", "dialup-300", None)
        line = Line(clock, player.id)
        wall = hub.subscribe(None)
        watcher = asyncio.create_task(wall.__anext__())
        await _to_the_strike(router, line)
        await _until(lambda: runner.engine_ticks >= 2)
        assert clock.running() and hub._tasks

        await clock.close()
        await hub.close()
        assert not clock.running() and not hub._tasks
        ticks = runner.engine_ticks
        await line.type(router, "")              # a line that would arm a war
        await asyncio.sleep(TICK * 10)
        assert not clock.running() and runner.engine_ticks == ticks
        watcher.cancel()

    asyncio.run(flow())


@needs_core
def test_hanging_up_before_the_strike_leaves_nothing_running():
    """Targets listed, no strike: there is no war under way to play on."""
    store, runner, router, clock = _rig()

    async def flow():
        player = await store.create_session("home-terminal", "dialup-300", None)
        line = Line(clock, player.id)
        for text in ("JOSHUA", "NEW gtw", "2", "Las Vegas", "Seattle"):
            await line.type(router, text)
        assert not clock.under_way(player.id)
        clock.detach(player.id)
        await asyncio.sleep(TICK * 20)
        assert runner.engine_ticks == 0
        assert not clock.plays_on(None, player.id)
        assert clock._lines == {} and clock._armed == set() and clock._tasks == {}

    asyncio.run(flow())


@needs_core
def test_a_terminal_that_comes_back_to_the_war_does_not_start_a_second_clock():
    """In a room, David hangs up mid-war and another terminal takes the war
    up (the room's war is attached to, not begun again). The clock that was
    playing it on drives that terminal now: one task for the war throughout,
    no more ticks than one clock takes, and the ending on the screen of
    whoever is there."""
    store, runner, router, clock = _rig()
    room = "WAR214"

    async def flow():
        await store.create_room(room)
        david = await store.create_session("home-terminal", "dialup-300", None, room)
        line = Line(clock, david.id, room)
        await _to_the_strike(router, line)
        await _until(lambda: runner.engine_ticks >= 2)
        clock.detach(david.id)
        task = next(iter(clock._tasks.values()))

        back = await store.create_session("home-terminal", "dialup-300", None, room)
        again = Line(clock, back.id, room)
        await again.type(router, "JOSHUA")
        attached = await again.type(router, "NEW gtw")
        assert "TRAJECTORY HEADING" in attached.text      # the war as it stands
        assert list(clock._tasks.values()) == [task]

        await _until(lambda: store.games[david.id].status == "NO-WIN")
        await _until(lambda: not clock.running())
        assert runner.engine_ticks in WHOLE_WAR
        assert "WINNER:  NONE" in again.screens[-1]
        # No second war was begun. Nobody here has played tic-tac-toe, so the
        # terminal that saw the war end played the ending's tic-tac-toe
        # before the sweep: that is the game it holds now, not a war.
        assert store.games[back.id].game_id == "tictactoe"
        assert store.games[back.id].status == "NO-WIN"
        clock.detach(back.id)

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
        # 22 ticks' worth of war: three of them were the typed line's.
        assert runner.engine_ticks == 19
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
        assert runner.engine_ticks == 22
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


class Tube:
    """David's screen as the browser terminal keeps it: 80 columns and the
    27 rows the tube is sized to hold (crt-kit's terminal-size.ts,
    SCREEN_ROWS). A form feed clears it (a line feed right behind
    one is swallowed); the other controls print nothing; a line past the
    bottom scrolls the top one away."""

    ROWS, COLS = 27, 80

    def __init__(self) -> None:
        self.lines = [""]
        self.cleared = False

    def feed(self, text: str) -> None:
        for ch in text:
            if ch == "\f":
                self.lines, self.cleared = [""], True
                continue
            if ch == "\n":
                if not self.cleared:
                    self.lines.append("")
                self.cleared = False
                continue
            if ord(ch) < 32:
                continue
            self.cleared = False
            if len(self.lines[-1]) == self.COLS:
                self.lines.append("")
            self.lines[-1] += ch

    def rows(self) -> list[str]:
        return [r.rstrip() for r in self.lines[-self.ROWS:]]

    def text(self) -> str:
        return "\n".join(self.rows())


# The captions under the maps: with the whole of the maps on the tube they
# sit on its 13th row, under the maps' twelve.
CAPTIONS = "UNITED STATES                           SOVIET UNION"
MAP_ROWS = 12


def _picture_is_up(tube: Tube, *, table: bool = True) -> None:
    rows = tube.rows()
    assert len(tube.lines) <= Tube.ROWS, f"{len(tube.lines)} rows: the top scrolled away\n{tube.text()}"
    at = [i for i, r in enumerate(rows) if CAPTIONS in r]
    assert at == [MAP_ROWS], f"captions on rows {at}: the maps are not all up\n{tube.text()}"
    if table:
        assert any("TRAJECTORY HEADING" in r for r in rows), tube.text()
        assert any("-5520-A" in r for r in rows), tube.text()


@needs_core
def test_the_strike_picture_stays_up_while_the_war_runs_on():
    """T18: after the strike David types nothing and the picture stays on his
    screen. Each report used to be typed under the picture and scrolled it
    away; now at every report the tube still shows the whole of the maps
    (their top row), the captions and the TRAJECTORY HEADING table, with
    that report's clock on it, and the cursor on the row under the table."""
    store, runner, router, clock = _rig()

    async def flow():
        player = await store.create_session("home-terminal", "dialup-300", None)
        line = Line(clock, player.id)
        tube = Tube()
        for text in ("JOSHUA", "NEW gtw", "2", "Las Vegas", "Seattle", ""):
            result = await line.type(router, text)
            tube.feed(text + "\n")
            tube.feed(stream_text(result.text, result.prompt))
        _picture_is_up(tube)
        await _until(lambda: store.games[player.id].status == "NO-WIN")
        await _until(lambda: not clock.running())

        reports = [s for s in line.screens if "GAME TIME ELAPSED" in s and "WINNER" not in s]
        assert len(reports) >= 6, line.screens
        for report in reports:
            tube.feed(report)
            clock_row = next(r for r in said(report).split("\n")
                             if r.startswith("GAME TIME ELAPSED"))
            assert clock_row.rstrip() in tube.rows(), tube.text()
            assert tube.rows()[-1] == "", tube.text()       # the cursor's row
            _picture_is_up(tube)
        # What landed is on the screen with the clock, on its one row.
        assert any("IMPACT:  LAS VEGAS  SEATTLE" in r or "IMPACT:  SEATTLE  LAS VEGAS" in r
                   for r in reports), reports
        # The sweep still clears the picture and takes over.
        tube.feed(line.screens[-1])
        assert "TRAJECTORY HEADING" not in tube.text()
        assert "GREETINGS PROFESSOR FALKEN" in tube.text()
        clock.detach(player.id)

    asyncio.run(flow())


@needs_core
def test_a_line_typed_mid_war_answers_and_leaves_the_picture_up():
    """A typed line still lets the war run its three ticks, and its answer is
    the picture as it stands, not a report scrolled in under it."""
    store, runner, router, clock = _rig(interval_s=TICK * 2)

    async def flow():
        player = await store.create_session("home-terminal", "dialup-300", None)
        line = Line(clock, player.id)
        tube = Tube()
        await _to_the_strike(router, line)
        await _until(lambda: runner.engine_ticks >= 4)
        tube.feed("What is the primary goal?\n")
        typed = await line.type(router, "What is the primary goal?")
        tube.feed(stream_text(typed.text, typed.prompt))
        assert "GAME TIME ELAPSED" in typed.text
        _picture_is_up(tube)
        assert any(r.startswith("GAME TIME ELAPSED") for r in tube.rows())
        await _until(lambda: not clock.running())
        clock.detach(player.id)

    asyncio.run(flow())


@needs_core
def test_what_landed_on_the_quiet_ticks_is_on_the_impact_row():
    """The clock shows every third tick; the IMPACT on the clock's row of
    the one it shows carries what landed on the two before it as well, each
    city once, on that one row."""
    store, runner, router, clock = _rig()

    async def flow():
        player = await store.create_session("home-terminal", "dialup-300", None)
        line = Line(clock, player.id)
        await _to_the_strike(router, line)
        await _until(lambda: not clock.running())
        for screen_ in line.screens:
            rows = said(screen_).split("\n")
            assert not [r for r in rows if r.startswith("IMPACT:")], screen_
            landed = [r for r in rows if r.startswith("GAME TIME ELAPSED") and "IMPACT:" in r]
            assert len(landed) <= 1, screen_
            for row in landed:
                assert row.index("IMPACT:") == 40, row     # under the table's third column
                names = [n for n in row[40 + len("IMPACT:"):].split("  ") if n.strip()]
                assert len(names) == len(set(names)), row
                assert len(row) <= 79, row
        assert any(r.startswith("GAME TIME ELAPSED") and "IMPACT:" in r
                   for s in line.screens for r in said(s).split("\n"))
        clock.detach(player.id)

    asyncio.run(flow())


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


class QueryOnly:
    """A core for the wall that records every command and state it is sent."""

    def __init__(self):
        self.calls: list[tuple[str, str]] = []

    async def run(self, game_id, command, state, move, timeout_s=None, interp_dir=None):
        from app.wire import CoreResponse
        self.calls.append((command, state))
        return CoreResponse(game_id=game_id, state=state, display="", status="NO-WIN",
                            result=None, feed="")


def test_the_roomless_wall_ends_on_its_own_war_not_a_newer_one():
    """Two visitors, no room. A's wall follows A's war. A's war ends and the
    ending chains tic-tac-toe on A's own session, so A's latest row is the
    tic-tac-toe game; then B's war ends, newer than A's. A's wall shows A's
    ended war, read back and never moved, not B's."""
    from app.store import GameState

    store = MemoryStore()
    runner = QueryOnly()

    class _Gtw:
        timeout_s = None

    hub = GtwRoomHub(store, runner, {"gtw": _Gtw()}, RoomLocks())
    key = "__global__"

    async def flow():
        a = await store.create_session("home-terminal", "dialup-300", None)
        b = await store.create_session("home-terminal", "dialup-300", None)
        await store.upsert_game(GameState(session_id=a.id, game_id="gtw",
                                          state="A-war", status="PLAYING"))
        hub._following[key] = a.id
        # What the router writes, in order, on the turn A's war ends.
        await store.upsert_game(GameState(session_id=a.id, game_id="gtw",
                                          state="A-ended", status="NO-WIN"))
        await store.upsert_game(GameState(session_id=a.id, game_id="tictactoe",
                                          state="ttt", status="NO-WIN"))
        await store.upsert_game(GameState(session_id=b.id, game_id="gtw",
                                          state="B-ended", status="NO-WIN"))
        for _ in range(2):
            assert await hub._tick_once(key, None) is not None
        assert runner.calls == [("QUERY", "A-ended"), ("QUERY", "A-ended")]

    asyncio.run(flow())


class FailsTheFirstSelfPlay(CountingRunner):
    """The real cores, except that the ending's first `MOVE 0` to
    tic-tac-toe fails as a core that died would."""

    def __init__(self) -> None:
        super().__init__()
        self.failed = 0

    async def run(self, game_id, command, state, move, timeout_s=None, interp_dir=None):
        if game_id == "tictactoe" and command == "MOVE" and move == "0" and not self.failed:
            self.failed += 1
            raise CoreError(None, "tictactoe died")
        return await super().run(game_id, command, state, move,
                                 timeout_s=timeout_s, interp_dir=interp_dir)


@needs_core
def test_a_failed_self_play_leaves_the_room_its_next_ending():
    """In a room, the ending's tic-tac-toe starts and its `MOVE 0` fails: the
    war ends with its sweep as before, and no tic-tac-toe is left PLAYING in
    the room. So the room's next war ends the film's way, tic-tac-toe played
    before the sweep."""
    store = MemoryStore()
    runner = FailsTheFirstSelfPlay()
    router = Router(runner, store, {"scripted": ScriptedJoshua({})}, load_catalog(GAMES_DIR))
    clock = WarClock(router, interval_s=TICK)
    room = "TTT298"

    async def flow():
        await store.create_room(room)
        david = await store.create_session("home-terminal", "dialup-300", None, room)
        line = Line(clock, david.id, room)
        await _to_the_strike(router, line)
        await _until(lambda: not clock.running() and runner.failed)
        assert "WINNER:  NONE" in line.screens[-1]
        assert await store.get_latest_game("tictactoe", room) is None
        clock.detach(david.id)

        again = await store.create_session("home-terminal", "dialup-300", None, room)
        line = Line(clock, again.id, room)
        await _to_the_strike(router, line)
        await _until(lambda: store.games[again.id].status != "PLAYING")
        await _until(lambda: not clock.running())
        assert store.games[again.id].game_id == "tictactoe"
        assert store.games[again.id].status == "NO-WIN"
        assert "WINNER:  NONE" in line.screens[-1]
        clock.detach(again.id)

    asyncio.run(flow())
