"""A room played as the real world (roomstage.py): nothing happens at NORAD
that David did not cause, and the film's last act waits to be asked for.

The war is the real executive and the real gtw core, with the film's
keystrokes."""

import asyncio
import json

import pytest
from fastapi.testclient import TestClient

from app.config import Settings
from app.gtwfeed import FEED_PREFIX, display_to_feed
from app.gtwhub import GtwRoomHub
from app.main import create_app
from app.roomstage import ROOM_PREFIX, WALL_FRESH_S, RoomStages
from app.store import MemoryStore
from app.warclock import WarClock

from test_warclock import TICK, Line, _rig, _to_the_strike, _until, needs_core

ROOM = "REAL42"


def _real_rig():
    store, runner, router, _ = _rig()
    stages = RoomStages()
    stages.set_mode(ROOM, "real")
    clock = WarClock(router, interval_s=TICK, stage=stages.get, real_interval_s=TICK)
    return store, runner, router, clock, stages


@needs_core
def test_in_the_real_world_the_war_stops_at_the_brink_until_the_last_act():
    """David's strike is on its way and both sides are firing, but nothing
    lands: the war waits one tick short of the first impact. Asked to jump
    ahead, it runs to its end, and the ending is told as it always is."""
    store, runner, router, clock, stages = _real_rig()

    async def flow():
        await store.create_room(ROOM)
        player = await store.create_session("home-terminal", "dialup-300", None, ROOM)
        line = Line(clock, player.id, ROOM)
        await _to_the_strike(router, line)

        # The war moves, then holds: the tick count stops growing.
        await _until(lambda: runner.engine_ticks >= 9)
        await asyncio.sleep(TICK * 40)
        held_at = runner.engine_ticks
        await asyncio.sleep(TICK * 40)
        assert runner.engine_ticks == held_at == 9
        assert store.games[player.id].status == "PLAYING"
        # Warheads are in the air, and not one has landed.
        game = store.games[player.id]
        seen = await runner.run("gtw", "QUERY", game.state, None)
        feed = display_to_feed(seen.feed, seen.status)
        assert feed["missiles"] and feed["targetStates"] == []
        assert feed["targets"] == 0
        assert clock.under_way(player.id)

        stages.set_climax(ROOM, True)
        await _until(lambda: store.games[player.id].status == "NO-WIN")
        await _until(lambda: not clock.running())
        # It ran on from where it was held, to the end.
        assert runner.engine_ticks > held_at + 10
        assert "WINNER:  NONE" in line.screens[-1]
        clock.detach(player.id)

    asyncio.run(flow())


@needs_core
def test_the_same_war_in_the_show_runs_straight_through():
    """The room that was not told otherwise is the show: the brink is not a
    stop there."""
    store, runner, router, _ = _rig()
    stages = RoomStages()
    clock = WarClock(router, interval_s=TICK, stage=stages.get, real_interval_s=60)

    async def flow():
        await store.create_room(ROOM)
        player = await store.create_session("home-terminal", "dialup-300", None, ROOM)
        line = Line(clock, player.id, ROOM)
        await _to_the_strike(router, line)
        await _until(lambda: store.games[player.id].status == "NO-WIN")
        # Never held: well past the nine ticks the real world stops at.
        assert runner.engine_ticks > 9 + 10
        clock.detach(player.id)

    asyncio.run(flow())


@needs_core
def test_in_the_real_world_the_wall_is_shown_only_a_war_a_terminal_is_on():
    """David hangs up with the strike away. In the show the hub runs his war
    on for the wall; in the real world the wall is sent nothing more and the
    war is not moved."""
    store, runner, router, clock, stages = _real_rig()
    hub = GtwRoomHub(store, runner, {"gtw": router.catalog["gtw"]}, router.locks,
                     interval_s=TICK, idle_grace_s=TICK * 5, holds=clock.holds, stages=stages)

    async def flow():
        await store.create_room(ROOM)
        player = await store.create_session("home-terminal", "dialup-300", None, ROOM)
        line = Line(clock, player.id, ROOM)
        heard: list[str] = []

        async def wall():
            async for msg in hub.subscribe(ROOM):
                heard.append(msg)
        watcher = asyncio.create_task(wall())
        await _to_the_strike(router, line)
        await _until(lambda: any(m.startswith(FEED_PREFIX) for m in heard))
        # The first thing a new watcher is told is what the room is playing.
        assert heard[0].startswith(ROOM_PREFIX)
        assert json.loads(heard[0][len(ROOM_PREFIX):])["mode"] == "real"

        clock.detach(player.id)                  # the line goes
        await asyncio.sleep(TICK * 10)
        frames, ticks = len(heard), runner.engine_ticks
        await asyncio.sleep(TICK * 30)
        assert len(heard) == frames
        assert runner.engine_ticks == ticks
        assert store.games[player.id].status == "PLAYING"   # still there, inside the machine
        watcher.cancel()

    asyncio.run(flow())


# -- over the wire -------------------------------------------------------------

def _say(ws, text):
    ws.send_text(json.dumps({"kind": "input", "payload": text, "eom": True}))
    out = ""
    while True:
        frame = json.loads(ws.receive_text())
        if frame["kind"] == "prompt":
            return out
        out += frame["payload"]


@pytest.fixture()
def client():
    # A war clock that never ticks during the test: only typed lines move it.
    app = create_app(settings=Settings(war_tick_s=600, war_real_tick_s=600), store=MemoryStore())
    return TestClient(app)


def _dial(client, room):
    r = client.post("/api/session", json={"surface": "home-terminal", "room_code": room})
    assert r.status_code == 201
    body = r.json()
    return f"/ws/session/{body['session_id']}?token={body['token']}"


def test_a_room_starts_as_the_show_and_can_be_told_to_be_the_real_world(client):
    room = client.post("/api/room").json()["room_code"]
    assert client.get(f"/api/room/{room}/stage").json() == {
        "type": "room", "mode": "show", "climax": False, "war": "off", "strike": False,
        "ending": None, "home": None, "norad": None, "held": False}
    # The show reaches its last act by itself: there is nothing to jump to.
    assert client.post(f"/api/room/{room}/stage", json={"climax": True}).status_code == 409
    told = client.post(f"/api/room/{room}/stage", json={"mode": "real"}).json()
    assert told["mode"] == "real" and told["climax"] is False
    assert client.post(f"/api/room/{room}/stage", json={"climax": True}).json()["climax"] is True
    # Choosing the mode again starts the room from the top.
    client.post(f"/api/room/{room}/stage", json={"mode": "show"})
    assert client.get(f"/api/room/{room}/stage").json()["climax"] is False
    assert client.get("/api/room/ZZZZZ2/stage").status_code == 404
    assert client.post(f"/api/room/{room}/stage", json={"mode": "film"}).status_code == 422


@needs_core
def test_the_room_knows_where_david_is_and_that_he_hung_up_on_a_war(client):
    """What the control panel reads: the terminal at the door, with Joshua,
    in the war; and, when the line goes with the strike away, a war left
    running. Program ids and modes only: nothing that was typed."""
    room = client.post("/api/room").json()["room_code"]
    client.post(f"/api/room/{room}/stage", json={"mode": "real"})
    stage = lambda: client.get(f"/api/room/{room}/stage").json()

    with client.websocket_connect(_dial(client, room)) as ws:
        json.loads(ws.receive_text()), json.loads(ws.receive_text())   # LOGON: and its marker
        assert stage()["home"] == {"at": "front-door", "program": None}
        _say(ws, "Joshua")
        assert stage()["home"] == {"at": "joshua", "program": None}
        _say(ws, "NEW gtw")
        assert stage()["home"] == {"at": "game", "program": "gtw"}
        assert stage()["war"] == "on"
        for text in ("2", "Las Vegas", "Seattle"):
            _say(ws, text)
        assert stage()["strike"] is False        # targets listed, nothing away yet
        _say(ws, "")
        assert (stage()["war"], stage()["strike"]) == ("on", True)
    assert stage()["home"] is None
    assert stage()["war"] == "left"

    # Dialling back in and quitting the game ends it for the room too.
    with client.websocket_connect(_dial(client, room)) as ws:
        json.loads(ws.receive_text()), json.loads(ws.receive_text())
        _say(ws, "Joshua")
        _say(ws, "NEW gtw")
        assert stage()["war"] == "on"
        _say(ws, "QUIT")
        assert stage()["war"] == "off"
    assert stage()["war"] == "off"
    assert "Las Vegas" not in json.dumps(stage())


# -- the DEFCON the wall shows ---------------------------------------------------

def test_the_wall_says_what_defcon_it_shows_and_is_believed_while_it_keeps_saying_it():
    clock = [0.0]
    stages = RoomStages(now=lambda: clock[0])
    assert stages.wall_defcon(ROOM) is None and stages.wall_defcon(None) is None
    stages.wall_shows(ROOM, 2)
    assert stages.wall_defcon(ROOM) == 2
    assert stages.wall_defcon("OTHER2") is None      # one room's wall, not another's
    clock[0] += WALL_FRESH_S - 1
    assert stages.wall_defcon(ROOM) == 2
    stages.wall_shows(ROOM, 5)                       # back to a quiet day
    clock[0] += WALL_FRESH_S - 1
    assert stages.wall_defcon(ROOM) == 5
    clock[0] += 2                                    # the wall was closed
    assert stages.wall_defcon(ROOM) is None
    # Not something the instruments are told.
    assert "defcon" not in json.dumps(stages.status(ROOM)).lower()


def test_the_console_reads_the_defcon_the_wall_of_its_own_room_shows(client):
    """The wall plays its own loop (or the last act) in its browser: no war
    on the exchange. What it says it shows is what the console in the same
    room reads; a console in another room, or in none, is not touched."""
    room = client.post("/api/room").json()["room_code"]
    other = client.post("/api/room").json()["room_code"]

    def console(code):
        sid = client.post("/api/session", json={"surface": "norad-terminal",
                                                "room_code": code}).json()["session_id"]
        return lambda: client.get(f"/api/session/{sid}").json()["defcon"]
    here, there, nowhere = console(room), console(other), console(None)
    assert here() == there() == nowhere() == 5

    assert client.post(f"/api/room/{room}/wall", json={"defcon": 2}).status_code == 204
    assert (here(), there(), nowhere()) == (2, 5, 5)
    assert client.post(f"/api/room/{room}/wall", json={"defcon": 1}).status_code == 204
    assert here() == 1
    assert client.post(f"/api/room/{room}/wall", json={"defcon": 5}).status_code == 204
    assert here() == 5

    for bad in (0, 6, "3", 2.5, True, None):
        assert client.post(f"/api/room/{room}/wall", json={"defcon": bad}).status_code == 422, bad
    assert client.post(f"/api/room/{room}/wall", json={}).status_code == 422
    assert client.post("/api/room/ZZZZZ2/wall", json={"defcon": 2}).status_code == 404
    assert client.post("/api/room/nope/wall", json={"defcon": 2}).status_code == 400
    assert here() == 5
