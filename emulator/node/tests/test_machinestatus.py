"""What the W.O.P.R.'s cabinet is told about the machine (machinestatus.py):
which program the terminal is in, how many programs have run for the room,
and how busy the exchange is. Never anything a visitor typed, and nothing
when nothing changed."""

import asyncio
import json

import pytest
from fastapi.testclient import TestClient

from app.config import Settings
from app.machinestatus import STATUS_PREFIX, MachineStatus, working_for
from app.main import create_app
from app.runner import CoreRunner, RunnerConfig
from app.store import MemoryStore

from test_warclock import GAMES_DIR, needs_core


def _told():
    out: list[tuple[str | None, dict]] = []
    machine = MachineStatus(tell=lambda room, line: out.append(
        (room, json.loads(line[len(STATUS_PREFIX):]))), titles={"gtw": "GLOBAL THERMONUCLEAR WAR"})
    return machine, out


def test_a_room_is_told_when_its_terminal_moves_and_not_when_nothing_changed():
    machine, out = _told()
    machine.line_at("ROOM42", "s1", "front-door", "")
    machine.line_at("ROOM42", "s1", "front-door", "")      # the same place: nothing to tell
    machine.line_at("ROOM42", "s1", "joshua", "")
    machine.line_at("ROOM42", "s1", "game", "gtw")
    assert [(room, s["at"], s["program"], s["title"]) for room, s in out] == [
        ("ROOM42", "front-door", None, None),
        ("ROOM42", "joshua", None, None),
        ("ROOM42", "game", "gtw", "GLOBAL THERMONUCLEAR WAR"),
    ]
    # Hung up: nobody is on the line any more.
    machine.line_down("ROOM42", "s1")
    assert out[-1][1]["at"] is None and out[-1][1]["program"] is None
    machine.line_down("ROOM42", "s1")
    assert len(out) == 4


def test_the_terminal_that_last_did_something_is_the_one_shown():
    machine, out = _told()
    machine.line_at("ROOM42", "home", "game", "gtw")
    machine.line_at("ROOM42", "norad", "front-door", "")
    assert out[-1][1]["at"] == "front-door"
    machine.line_at("ROOM42", "home", "game", "gtw")
    assert out[-1][1]["program"] == "gtw"
    # The roomless instruments are told about roomless terminals only.
    machine.line_at(None, "public", "joshua", "")
    assert out[-1] == (None, out[-1][1]) and out[-1][1]["at"] == "joshua"
    assert machine.status("ROOM42")["program"] == "gtw"


def test_the_host_may_name_the_program_otherwise():
    """A war cut off from the live systems is SIMULATION ONLY on the readout
    (main.py where_we_are); the next turn without it names the war again."""
    machine, out = _told()
    machine.line_at("ROOM42", "s1", "game", "gtw", title="SIMULATION ONLY")
    assert (out[-1][1]["program"], out[-1][1]["title"]) == ("gtw", "SIMULATION ONLY")
    machine.line_at("ROOM42", "s1", "game", "gtw")
    assert out[-1][1]["title"] == "GLOBAL THERMONUCLEAR WAR"


def test_runs_are_counted_for_the_room_that_asked_for_them():
    """A run counts for the room of the session that asked for it (and of the
    tasks that session started); one nobody claims counts for no room."""
    machine, out = _told()
    runner = CoreRunner(RunnerConfig(bin_dir=GAMES_DIR))
    runner.meter = machine

    async def go():
        async def a_session(room, runs):
            working_for(room)
            for _ in range(runs):
                with pytest.raises(Exception):
                    await runner.run("no-such-game", "QUERY")   # a run, even one that fails
        await asyncio.gather(asyncio.create_task(a_session("ROOM42", 3)),
                             asyncio.create_task(a_session(None, 2)))
        with pytest.raises(Exception):
            await runner.run("no-such-game", "QUERY")            # nobody's
        await asyncio.sleep(0.1)

    asyncio.run(go())
    assert machine.status("ROOM42")["runs"] == 3
    assert machine.status(None)["runs"] == 2
    assert machine.busy == 0 and machine.queued == 0
    # A burst of runs is told as one line, not one a run.
    assert [s["runs"] for room, s in out if room == "ROOM42"] == [3]


def test_load_is_what_runs_now_and_what_waits():
    machine, _ = _told()
    runner = CoreRunner(RunnerConfig(bin_dir=GAMES_DIR, pool_size=1, queue_wait_s=5))
    runner.meter = machine
    seen = []

    async def go():
        gate = asyncio.Event()
        real_invoke = runner._invoke

        async def slow(*a, **kw):
            seen.append((machine.busy, machine.queued))
            await gate.wait()
            return await real_invoke(*a, **kw)

        runner._invoke = slow
        tasks = [asyncio.create_task(runner.run("no-such-game", "QUERY")) for _ in range(3)]
        await asyncio.sleep(0.05)
        now = (machine.busy, machine.queued)
        gate.set()
        await asyncio.gather(*tasks, return_exceptions=True)
        return now

    assert asyncio.run(go()) == (1, 2)
    assert (machine.busy, machine.queued) == (0, 0)


# -- the whole exchange --------------------------------------------------------


def _say(ws, text):
    ws.send_text(json.dumps({"kind": "input", "payload": text, "eom": True}))
    out = ""
    while True:
        frame = json.loads(ws.receive_text())
        if frame["kind"] == "prompt":
            return out
        out += frame["payload"]


def _session(client, surface, room):
    body = client.post("/api/session", json={"surface": surface, "room_code": room}).json()
    return f"/ws/session/{body['session_id']}?token={body['token']}"


def _statuses_until(ws, done):
    """WOPR-STATUS lines off an observer's socket, until `done` says enough."""
    seen = []
    while True:
        payload = json.loads(ws.receive_text())["payload"]
        if payload.startswith(STATUS_PREFIX):
            seen.append(json.loads(payload[len(STATUS_PREFIX):]))
            if done(seen[-1]):
                return seen


@needs_core
def test_the_cabinet_follows_the_terminal_and_hears_nothing_it_typed():
    app = create_app(settings=Settings(war_tick_s=600, war_real_tick_s=600), store=MemoryStore())
    # One event loop for both sockets, as on a real exchange.
    with TestClient(app) as client:
        _watch_a_terminal(client)


def _watch_a_terminal(client):
    room = client.post("/api/room").json()["room_code"]
    with client.websocket_connect(_session(client, "wopr-panel", room)) as panel:
        panel.send_text(json.dumps({"kind": "input", "payload": "OBSERVE GTW", "eom": True}))
        first = _statuses_until(panel, lambda s: True)
        assert first == [{"type": "status", "at": None, "program": None, "title": None,
                          "runs": 0, "busy": 0, "queued": 0}]
        told = []
        with client.websocket_connect(_session(client, "home-terminal", room)) as ws:
            json.loads(ws.receive_text()), json.loads(ws.receive_text())   # LOGON:
            told += _statuses_until(panel, lambda s: s["at"] == "front-door" and s["runs"] >= 1)
            _say(ws, "Joshua")
            told += _statuses_until(panel, lambda s: s["at"] == "joshua")
            _say(ws, "Is this a game or is it real")
            told += _statuses_until(panel, lambda s: s["runs"] > told[-1]["runs"])
            _say(ws, "NEW gtw")
            told += _statuses_until(panel, lambda s: s["program"] == "gtw")
        told += _statuses_until(panel, lambda s: s["at"] is None)

    assert told[-2]["title"] == "GLOBAL THERMONUCLEAR WAR"
    runs = [s["runs"] for s in told]
    assert runs == sorted(runs) and runs[-1] >= 4
    # Each line says something new.
    assert all(a != b for a, b in zip(told, told[1:]))
    wire = json.dumps(told).upper()
    assert "GAME OR IS IT REAL" not in wire and "IS THIS" not in wire
