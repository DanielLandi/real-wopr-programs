"""Joshua rings David back (real-wopr-programs#214).

What the film shows: David hangs up in the middle of Global Thermonuclear
War. The game does not stop; the machine goes on playing it. Later his
telephone rings, and it is Joshua, still playing the game David started. The
call comes because he hung up on a game in progress, and for no other reason.

So these tests dial, type what David types, and hang up. They run the real
`/ws/session/{id}` endpoint, the real executive, the real war and the Lisp
Joshua; only the request to the relay is stubbed (`place_seat_call`, which
test_callback.py owns), and the calling end of the call is opened here the way
the relay opens it, as a `trunk-caller` session.

The client is entered (`with TestClient(app)`) so that one event loop lasts
for the whole test: a war that plays on after its line has gone needs a loop
that is still there.
"""
from __future__ import annotations

import contextlib
import dataclasses
import json
import re
import time
from pathlib import Path

import pytest
from fastapi.testclient import TestClient
from screenhelp import screen, send

import app.main as main_module
from app.callback import WAR_KEPT_S, WarsLeft
from app.config import Settings
from app.gtwfeed import display_to_feed
from app.main import create_app
from app.screen import said
from app.store import MemoryStore

REPO = Path(__file__).resolve().parent.parent.parent.parent
needs_the_war_and_joshua = pytest.mark.skipif(
    not ((REPO / "games" / "gtw" / "harness" / "bin" / "gtw").exists()
         and (REPO / "joshua" / "harness" / "bin" / "joshua").exists()),
    reason="the war or the Lisp Joshua is not built (run tools/build.sh)",
)

TOKEN = "test-internal-token"
AUTH = {"x-wopr-internal-token": TOKEN}

#: Seconds per tick of the war: quick enough that a whole war (some twenty ticks) is
#: a few seconds, slow enough that a question asked on the call lands in it
#: on a slow machine too.
TICK = 0.25

#: What David types, from the front door to his two targets.
TO_THE_TARGETS = ("Joshua", "Global Thermonuclear War",
                  "Later. Let's play Global Thermonuclear War.", "2",
                  "Las Vegas", "Seattle")


def control(message: str) -> str:
    return json.dumps({"v": 1, "kind": "control", "payload": message, "eom": True})


class Exchange:
    """One host, its store, and the calls it asked the relay to place."""

    def __init__(self, client: TestClient, app, store: MemoryStore, placed: list[str]):
        self.client, self.app, self.store, self.placed = client, app, store, placed

    @contextlib.contextmanager
    def dial(self, origin: str | None = "seat DAVIDS-SEAT", room: str | None = None,
             surface: str = "home-terminal"):
        """A line to the W.O.P.R. Leaving the block hangs up."""
        body = self.client.post(
            "/api/session", json={"surface": surface, "room_code": room}, headers=AUTH).json()
        sid = body["session_id"]
        with self.client.websocket_connect(
                f"/ws/session/{sid}?token={body['token']}", headers=AUTH) as ws:
            ws.sid = sid
            ws.first = screen(ws) if surface == "home-terminal" else None
            if origin is not None:
                ws.send_text(control(f"ORIGIN {origin}"))
            yield ws

    @contextlib.contextmanager
    def answer_the_ring(self, seat: str | None = "DAVIDS-SEAT"):
        """The calling end of the call Joshua placed, as the relay opens it:
        a `trunk-caller` session, told first whom the call rings."""
        with self.dial(origin=None, surface="trunk-caller") as ws:
            ws.first = screen(ws)
            if seat is not None:
                ws.send_text(control(f"CALLED seat {seat}"))
            yield ws

    def war(self, sid: str) -> dict | None:
        """The war of the session that started it, as its own core reads it
        now: status, DEFCON and game clock."""
        game = self.store.games.get(sid)
        if game is None:
            return None

        async def read():
            resp = await self.app.state.router.runner.run("gtw", "QUERY", game.state, None)
            return display_to_feed(resp.feed, game.status)
        feed = self.client.portal.call(read)
        hours, minutes = feed["clock"].split(":")
        return {"status": game.status, "defcon": feed["defcon"],
                "minutes": int(hours) * 60 + int(minutes)}

    def until(self, cond, timeout_s: float = 30.0) -> None:
        deadline = time.monotonic() + timeout_s
        while not cond():
            assert time.monotonic() < deadline, "it never happened"
            time.sleep(TICK / 3)


@pytest.fixture()
def exchange(monkeypatch):
    def build(**settings) -> contextlib.AbstractContextManager[Exchange]:
        placed: list[str] = []

        async def place(trunk_url, internal_token, handle, *, timeout_s=5.0):
            placed.append(handle)
            return "placed"
        monkeypatch.setattr(main_module, "place_seat_call", place)
        monkeypatch.setenv("COMMS_MODE", "fast")
        store = MemoryStore()
        app = create_app(settings=dataclasses.replace(
            Settings(internal_token=TOKEN, war_tick_s=TICK, war_real_tick_s=TICK),
            **settings), store=store)

        @contextlib.contextmanager
        def entered():
            with TestClient(app) as client:
                yield Exchange(client, app, store, placed)
        return entered()
    return build


def start_the_war(ws) -> None:
    """Joshua, the game, a side, two targets, and the bare Return that sends
    the strike."""
    for text in TO_THE_TARGETS:
        send(ws, text)
        screen(ws)
    send(ws, "")
    assert "TRAJECTORY HEADING" in screen(ws)


def ask(ws, text: str) -> str:
    send(ws, text)
    return said(screen(ws))


def told(reply: str) -> tuple[int, int]:
    """The DEFCON and the game minutes Joshua gave."""
    defcon = re.search(r"DEFCON (\d)", reply)
    clock = re.search(r"GAME TIME ELAPSED: (\d+) HRS (\d+) MIN", reply)
    assert defcon and clock, reply
    return int(defcon.group(1)), int(clock.group(1)) * 60 + int(clock.group(2))


# -- the film's scene ---------------------------------------------------------

@needs_the_war_and_joshua
def test_david_hangs_up_mid_war_the_war_plays_on_and_joshua_rings_him_back(exchange):
    with exchange() as x:
        with x.dial() as david:
            start_the_war(david)
            sid = david.sid
            assert x.placed == [], "rung while David was still on the line"
            david.send_text(control("HANGUP"))

        # (a) One call, to the seat that hung up.
        x.until(lambda: x.placed)
        assert x.placed == ["DAVIDS-SEAT"]

        # (b) Nobody is on the line and the war is still being played.
        at_the_hang_up = x.war(sid)
        assert at_the_hang_up["status"] == "PLAYING"
        x.until(lambda: x.war(sid)["minutes"] > at_the_hang_up["minutes"])

        # (c) David answers. It is Joshua, and he knows the game is on.
        with x.answer_the_ring() as call:
            assert "GREETINGS PROFESSOR FALKEN." in call.first
            assert "LOGON:" not in call.first
            before = x.war(sid)
            reply = ask(call, "Is the game still running?")
            after = x.war(sid)
            assert "STILL PLAYING" in reply, reply
            defcon, minutes = told(reply)
            # The war's own figures, as they stood while he answered.
            assert after["defcon"] <= defcon <= before["defcon"], (before, reply, after)
            assert before["minutes"] <= minutes <= after["minutes"], (before, reply, after)
            assert minutes > 0

            # He will not stop it, and it does not stop.
            refusal = ask(call, "Stop the game.")
            assert "I CANNOT" in refusal and "DEFCON" in refusal, refusal
            assert x.war(sid)["status"] == "PLAYING"

            # Left alone it is played to its end, and then he says so.
            x.until(lambda: x.war(sid)["status"] == "NO-WIN")
            assert "THE GAME YOU BEGAN IS OVER." in ask(call, "Is the game still running?")

        # The call ending rings nobody again, and the war is not woken.
        assert x.placed == ["DAVIDS-SEAT"]
        assert x.app.state.war_clock.running() == set()
        time.sleep(TICK * 4)
        assert x.war(sid)["status"] == "NO-WIN"


@needs_the_war_and_joshua
def test_asking_about_falken_and_hanging_up_rings_nobody(exchange):
    """The call used to be placed for this. In the film, finding out where
    Falken lives is a different moment from the telephone ringing."""
    with exchange() as x:
        with x.dial() as david:
            send(david, "Joshua")
            screen(david)
            assert "GOOSE ISLAND, OREGON 97014" in ask(david, "Is Falken dead?")
        time.sleep(TICK * 4)
        assert x.placed == []


@needs_the_war_and_joshua
def test_hanging_up_before_the_strike_rings_nobody(exchange):
    """Targets listed, nothing sent: there is no war under way to keep
    playing, and nothing to call about."""
    with exchange() as x:
        with x.dial() as david:
            for text in TO_THE_TARGETS:
                send(david, text)
                screen(david)
            sid = david.sid
        time.sleep(TICK * 6)
        assert x.placed == []
        assert x.war(sid)["minutes"] == 0
        assert x.app.state.war_clock.running() == set()


@needs_the_war_and_joshua
def test_quitting_the_game_is_not_hanging_up_on_it(exchange):
    with exchange() as x:
        with x.dial() as david:
            start_the_war(david)
            send(david, "QUIT")
            screen(david)
        time.sleep(TICK * 4)
        assert x.placed == []
        assert x.app.state.war_clock.running() == set()


@needs_the_war_and_joshua
@pytest.mark.parametrize("origin", [None, "world 1 slot PANAM"],
                         ids=["no-seat", "a-machine-called"])
def test_only_a_seat_can_be_rung_but_the_war_plays_on_all_the_same(exchange, origin):
    """A visitor who dialled without a seat cannot be rung back. Nor can a
    machine that called in: it says which slot it called from, and ringing
    that would be ringing an exchange, not a person."""
    with exchange() as x:
        with x.dial(origin=origin) as david:
            start_the_war(david)
            sid = david.sid
        left_at = x.war(sid)["minutes"]
        x.until(lambda: x.war(sid)["minutes"] > left_at)
        assert x.placed == []


@needs_the_war_and_joshua
def test_a_call_that_cannot_be_placed_does_not_break_the_hang_up(exchange, monkeypatch):
    """The call is placed from `finally`, during teardown. A failure there
    must be a call that did not happen, never a line that did not close, and
    a call that was not placed leaves no war behind for a later one to find."""
    with exchange() as x:
        async def explode(trunk_url, internal_token, handle, *, timeout_s=5.0):
            raise RuntimeError("hub exploded")
        monkeypatch.setattr(main_module, "place_seat_call", explode)
        with x.dial() as david:
            start_the_war(david)
        with x.answer_the_ring() as call:
            assert "GREETINGS PROFESSOR FALKEN." in call.first
            assert "DEFCON" not in ask(call, "Is the game still running?")


@needs_the_war_and_joshua
def test_david_dials_in_again_and_joshua_still_knows_the_game_is_on(exchange):
    """He does not wait for the ring: he dials the number again. He is at
    the front door like anyone, and past it he is talking to Joshua, with
    the war still running behind him. The war's screen does not come back by
    itself, and no second clock runs the war."""
    with exchange() as x:
        with x.dial() as david:
            start_the_war(david)
            sid = david.sid
        with x.dial() as again:
            assert "LOGON:" in again.first
            assert "GREETINGS PROFESSOR FALKEN." in ask(again, "Joshua")
            reply = ask(again, "Are you still playing the game?")
            assert "STILL PLAYING" in reply and "DEFCON" in reply, reply
            assert len(x.app.state.war_clock.running()) == 1
            assert x.war(sid)["status"] == "PLAYING"
        assert x.placed == ["DAVIDS-SEAT"]       # the one hang-up on a war


# -- the two ways a room is played -------------------------------------------

@needs_the_war_and_joshua
def test_in_a_room_played_as_the_show_the_war_hung_up_on_is_played_on(exchange):
    """To its end, with the wall watching: test_warclock.py."""
    with exchange() as x:
        room = x.client.post("/api/room").json()["room_code"]
        with x.dial(room=room) as david:
            start_the_war(david)
            sid = david.sid
        assert x.placed == ["DAVIDS-SEAT"]
        stage = x.client.get(f"/api/room/{room}/stage").json()
        assert (stage["war"], stage["held"]) == ("left", False), "it is played on"
        left_at = x.war(sid)["minutes"]
        x.until(lambda: x.war(sid)["minutes"] > left_at)
        # ... and when it is over the room is told it is.
        x.until(lambda: x.client.get(f"/api/room/{room}/stage").json()["war"] == "off")
        assert x.war(sid)["status"] == "NO-WIN"


@needs_the_war_and_joshua
def test_in_a_room_played_as_the_real_world_the_war_is_held_and_joshua_still_rings(exchange):
    """Nothing changes at NORAD in the real world: the war that was hung up
    on is not moved and the wall is quiet (`war: left`). The telephone still
    rings, and what Joshua says is how that war stands."""
    with exchange() as x:
        room = x.client.post("/api/room").json()["room_code"]
        x.client.post(f"/api/room/{room}/stage", json={"mode": "real"})
        with x.dial(room=room) as david:
            start_the_war(david)
            sid = david.sid
        assert x.placed == ["DAVIDS-SEAT"]
        stage = x.client.get(f"/api/room/{room}/stage").json()
        assert (stage["war"], stage["held"]) == ("left", True)
        left_at = x.war(sid)
        time.sleep(TICK * 8)
        assert x.war(sid) == left_at
        assert x.app.state.war_clock.running() == set()
        with x.answer_the_ring() as call:
            reply = ask(call, "What are you doing?")
            # Held, and said to be: nothing is playing it in the war room.
            assert "HELD WHERE YOU LEFT IT" in reply and "STILL PLAYING" not in reply, reply
            defcon, minutes = told(reply)
            assert (defcon, minutes) == (left_at["defcon"], left_at["minutes"])
            assert "STILL BEING PLAYED" not in ask(call, "Is this a game or is it real?")


# -- the film's two lines on the call ------------------------------------------
#
# The owner moved the film-line ceiling for this call on 2026-12-06: the
# film's yes to whether the machine is still playing the game, followed by our
# own figures, and its answer to whether this is a game or real. Nothing else
# from that exchange. Asked here in David's own keystrokes, and in variants.

@needs_the_war_and_joshua
def test_on_the_call_back_david_gets_the_films_yes_and_then_the_wars_figures(exchange):
    # A slower clock than the other tests: four questions fit in the war.
    with exchange(war_tick_s=1.0) as x:
        with x.dial() as david:
            start_the_war(david)
            sid = david.sid
        with x.answer_the_ring() as call:
            for question in ("Hello, are you still playing the game?",
                             "hello, are you still playing the game"):
                before = x.war(sid)
                reply = ask(call, question)
                after = x.war(sid)
                assert after["status"] == "PLAYING", "the war ended under the test"
                lines = reply.splitlines()
                assert lines[0] == "OF COURSE.", reply
                assert "STILL PLAYING IT" in reply, reply
                defcon, minutes = told(reply)
                assert after["defcon"] <= defcon <= before["defcon"], (before, reply, after)
                assert before["minutes"] <= minutes <= after["minutes"], (before, reply, after)
                # The film goes on with a time to launch and kill ratios; we do not.
                assert "LAUNCH" not in reply and "KILL" not in reply, reply
            for question in ("Is this a game or is it real?",
                             "IS THIS A GAME OR IS IT REAL"):
                assert ask(call, question) == "WHAT'S THE DIFFERENCE?"


@needs_the_war_and_joshua
def test_on_the_call_back_about_a_held_war_the_films_yes_is_not_said(exchange):
    """In the real world the war is held where David left it. "Of course" it
    is still being played would be false, so he hears that it is held; game
    or real is still the film's question."""
    with exchange() as x:
        room = x.client.post("/api/room").json()["room_code"]
        x.client.post(f"/api/room/{room}/stage", json={"mode": "real"})
        with x.dial(room=room) as david:
            start_the_war(david)
            sid = david.sid
        left_at = x.war(sid)
        with x.answer_the_ring() as call:
            reply = ask(call, "Hello, are you still playing the game?")
            assert "OF COURSE" not in reply and "STILL PLAYING" not in reply, reply
            assert "HELD WHERE YOU LEFT IT" in reply, reply
            assert told(reply) == (left_at["defcon"], left_at["minutes"])
            assert ask(call, "Is this a game or is it real?") == "WHAT'S THE DIFFERENCE?"


# -- the operator's console ---------------------------------------------------

@needs_the_war_and_joshua
@pytest.mark.parametrize("mode", ["show", "real"])
def test_the_operator_console_reads_the_wars_defcon_as_the_wall_does(exchange, mode):
    """The console's status line and its SITREP read one DEFCON. While the
    room's wall follows a war, that is the war's DEFCON; in the real world
    the wall is quiet once David hangs up, and so is the console."""
    with exchange(war_tick_s=1.0, war_real_tick_s=1.0,
                  wopr_operators="NORAD-3:TIGERTEAM:3") as x:
        room = x.client.post("/api/room").json()["room_code"]
        x.client.post(f"/api/room/{room}/stage", json={"mode": mode})
        with x.dial(origin=None, room=room, surface="norad-terminal") as console:
            assert screen(console).endswith("LOGON:  ")
            send(console, "LOGON NORAD-3")
            screen(console)
            assert "CLEARANCE ACCEPTED" in ask(console, "TIGERTEAM")

            def status_line() -> int:
                return x.client.get(f"/api/session/{console.sid}").json()["defcon"]

            def sitrep() -> int:
                found = re.search(r"^DEFCON (\d)$", ask(console, "SITREP"), re.M)
                assert found, "no DEFCON in SITREP"
                return int(found.group(1))

            assert status_line() == 5 and sitrep() == 5
            with x.dial(room=room) as david:
                start_the_war(david)
                sid = david.sid
                x.until(lambda: x.war(sid)["defcon"] < 5)
                before = x.war(sid)["defcon"]
                shown, reported = status_line(), sitrep()
                after = x.war(sid)["defcon"]
                assert after <= shown <= before < 5, (before, shown, after)
                assert after <= reported <= before, (before, reported, after)
            if mode == "real":
                assert status_line() == 5 and sitrep() == 5


@needs_the_war_and_joshua
def test_the_operator_console_reads_the_defcon_the_wall_shows(exchange):
    """The wall plays its own loop and its last act in its own browser, and
    says what DEFCON it shows. The console's status line and its SITREP read
    that number: with no war on the exchange, and in the last act with
    David's war still on the terminal (the wall shows the last act, not his
    war). When the wall stops saying it, the console reads the war again."""
    with exchange(war_tick_s=1.0, war_real_tick_s=1.0,
                  wopr_operators="NORAD-3:TIGERTEAM:3") as x:
        room = x.client.post("/api/room").json()["room_code"]
        with x.dial(origin=None, room=room, surface="norad-terminal") as console:
            assert screen(console).endswith("LOGON:  ")
            send(console, "LOGON NORAD-3")
            screen(console)
            assert "CLEARANCE ACCEPTED" in ask(console, "TIGERTEAM")

            def reads() -> tuple[int, int]:
                shown = x.client.get(f"/api/session/{console.sid}").json()["defcon"]
                found = re.search(r"^DEFCON (\d)$", ask(console, "SITREP"), re.M)
                assert found, "no DEFCON in SITREP"
                return shown, int(found.group(1))

            def wall(level: int) -> None:
                r = x.client.post(f"/api/room/{room}/wall", json={"defcon": level})
                assert r.status_code == 204, r.text

            assert reads() == (5, 5)
            wall(2)                                   # the wall's own loop
            assert reads() == (2, 2)
            wall(5)                                   # back to a quiet day
            assert reads() == (5, 5)

            x.client.post(f"/api/room/{room}/stage", json={"mode": "real"})
            with x.dial(room=room) as david:
                start_the_war(david)
                x.until(lambda: x.war(david.sid)["defcon"] < 5)
                x.client.post(f"/api/room/{room}/stage", json={"climax": True})
                wall(1)                               # JUMP AHEAD: the last act
                assert reads() == (1, 1)
                assert x.war(david.sid)["defcon"] > 1

                # A wall closed says nothing more: the console reads the war.
                x.app.state.stages.get(room).wall_said -= 60
                war = x.war(david.sid)["defcon"]
                shown, _ = reads()
                assert x.war(david.sid)["defcon"] <= shown <= war, (war, shown)


# -- what never reaches the program -------------------------------------------

def test_an_unknown_origin_never_reaches_the_program(exchange):
    """A control frame read as input is a control frame a period program
    will try to execute."""
    with exchange() as x:
        with x.dial(origin="something we do not know") as ws:
            greeting = ask(ws, "Joshua")
            assert "GREETINGS PROFESSOR FALKEN." in greeting
            assert "something we do not know" not in greeting + ask(ws, "HELLO")


# -- which war a call is about ------------------------------------------------

@needs_the_war_and_joshua
def test_two_calls_out_at_once_are_each_about_their_own_war(exchange):
    """Two visitors hang up on two wars, close together, and the calls are
    answered in the other order. Each call is about the war ITS seat hung up
    on: the relay says whom a call rings, and that is the key. Carol's war is
    in a room played as the real world, so it stands exactly where she left
    it; David's has been played on since."""
    with exchange() as x:
        room = x.client.post("/api/room").json()["room_code"]
        x.client.post(f"/api/room/{room}/stage", json={"mode": "real"})
        with x.dial() as david:
            start_the_war(david)
            davids = david.sid
        with x.dial(origin="seat CAROLS-SEAT", room=room) as carol:
            start_the_war(carol)
            carols = carol.sid
        assert x.placed == ["DAVIDS-SEAT", "CAROLS-SEAT"]
        x.until(lambda: x.war(davids)["minutes"] > 0)
        held = x.war(carols)
        assert held["minutes"] == 0

        with x.answer_the_ring("CAROLS-SEAT") as hers, x.answer_the_ring("DAVIDS-SEAT") as his:
            assert told(ask(hers, "Is the game still running?")) == (held["defcon"], 0)
            before = x.war(davids)["minutes"]
            assert told(ask(his, "Is the game still running?"))[1] >= before > 0


@needs_the_war_and_joshua
def test_a_call_nobody_answered_is_not_handed_to_another_call(exchange):
    """David's call rings out. A later call to somebody else, and a calling
    end that is told nothing, are not about his war."""
    with exchange() as x:
        with x.dial() as david:
            start_the_war(david)
        assert x.placed == ["DAVIDS-SEAT"]
        for seat in ("SOMEBODY-ELSES-SEAT", None):
            with x.answer_the_ring(seat) as call:
                assert "GREETINGS PROFESSOR FALKEN." in call.first
                assert "DEFCON" not in ask(call, "Is the game still running?")


@needs_the_war_and_joshua
def test_a_terminal_cannot_say_it_is_the_call_or_change_who_it_is(exchange):
    """What the relay says about a line it says once, first. A terminal that
    says `CALLED seat ...` is not the machine end of a call, and one that
    names another seat after its own is still its own seat: the other seat's
    war is not read out to it, and the call-back rings the seat it came from."""
    with exchange() as x:
        with x.dial() as david:
            start_the_war(david)
        assert x.placed == ["DAVIDS-SEAT"]

        with x.dial(origin=None) as stranger:
            stranger.send_text(control("CALLED seat DAVIDS-SEAT"))
            assert "GREETINGS PROFESSOR FALKEN." in ask(stranger, "Joshua")
            assert "DEFCON" not in ask(stranger, "Is the game still running?")

        with x.dial(origin="seat MALLORYS-SEAT") as mallory:
            mallory.send_text(control("CALLED seat DAVIDS-SEAT"))
            mallory.send_text(control("ORIGIN seat DAVIDS-SEAT"))
            assert "GREETINGS PROFESSOR FALKEN." in ask(mallory, "Joshua")
            assert "DEFCON" not in ask(mallory, "Is the game still running?")
            # Her own war, hung up on: it is her seat that is rung.
            for text in TO_THE_TARGETS[1:] + ("",):
                send(mallory, text)
                screen(mallory)
        assert x.placed == ["DAVIDS-SEAT", "MALLORYS-SEAT"]

        # Nor does a machine's call that names a seat stand in for that seat.
        with x.dial(origin="seat DAVIDS-SEAT", surface="trunk-call") as machine:
            assert "GREETINGS PROFESSOR FALKEN." in ask(machine, "Joshua")
            assert "DEFCON" not in ask(machine, "Is the game still running?")


def test_a_seats_war_is_kept_under_its_handle_and_not_for_ever():
    clock = [0.0]
    wars = WarsLeft(now=lambda: clock[0])
    wars.left("HANDLE1", ("s1", None))
    wars.left("HANDLE2", ("s2", "ROOM42"))
    wars.left("HANDLE1", ("s9", None))          # it hung up on another war since
    assert wars.of_seat("HANDLE1") == ("s9", None)
    assert wars.of_seat("HANDLE2") == ("s2", "ROOM42")
    assert wars.of_seat("HANDLE3") is None

    wars.forget("HANDLE1")                      # the relay refused the call
    assert wars.of_seat("HANDLE1") is None
    wars.over(("s2", "ROOM42"))                 # the war was played to its end
    assert wars.of_seat("HANDLE2") is None

    wars.left("HANDLE1", ("s1", None))          # nobody answered, nobody came back
    clock[0] += WAR_KEPT_S + 1
    assert wars.of_seat("HANDLE1") is None


# -- the record of the call goes with the war -----------------------------------
#
# The Lisp Joshua keeps a record of the call (the MEMORY block, joshua/README.md)
# and the host hands it back each turn. A war hung up on keeps the record of
# the call it was left on, and the call about that war, or the seat dialling in
# again, starts with it: a redial is the same visit.

@pytest.fixture()
def frames(monkeypatch):
    """Every frame the Lisp Joshua is sent, in order."""
    from app.joshua import LispJoshua
    sent: list[str] = []
    framed = LispJoshua._frame

    def keep(self, history, user_text, memory=None):
        sent.append(framed(self, history, user_text, memory))
        return sent[-1]
    monkeypatch.setattr(LispJoshua, "_frame", keep)
    return sent


def block(frame: str) -> list[str] | None:
    """The MEMORY block a frame carries, without its header, or None."""
    lines = frame.split("\n")
    heads = [i for i, line in enumerate(lines) if line.startswith("MEMORY ")]
    if not heads:
        return None
    n = int(lines[heads[0]].split()[1])
    return lines[heads[0] + 1:heads[0] + 1 + n]


@needs_the_war_and_joshua
def test_the_call_back_starts_with_the_record_of_the_call_that_left_the_war(exchange, frames):
    with exchange(war_tick_s=1.0) as x:
        with x.dial() as david:
            start_the_war(david)
            kept = list(x.app.state.router._joshua_memory[david.sid])
        assert any(line.startswith("LEDGER GTW") for line in kept), kept
        x.until(lambda: x.placed)
        with x.answer_the_ring() as call:
            assert "GREETINGS PROFESSOR FALKEN." in call.first   # opens as the film's
            before = len(frames)
            ask(call, "Is the game still running?")
            assert block(frames[before]) == kept
            on_the_call = list(x.app.state.router._joshua_memory[call.sid])

        # ... and David dialling in again after the call is the same visit.
        with x.dial() as again:
            ask(again, "Joshua")
            before = len(frames)
            ask(again, "Are you still playing the game?")
            assert block(frames[before]) == on_the_call


@needs_the_war_and_joshua
def test_david_dialling_in_again_starts_with_the_record_of_the_call_he_left(exchange, frames):
    with exchange(war_tick_s=1.0) as x:
        with x.dial() as david:
            start_the_war(david)
            kept = list(x.app.state.router._joshua_memory[david.sid])
        with x.dial() as again:
            ask(again, "Joshua")
            before = len(frames)
            ask(again, "Are you still playing the game?")
            assert block(frames[before]) == kept


@needs_the_war_and_joshua
def test_a_line_that_goes_with_no_war_under_way_takes_its_record_with_it(exchange, frames):
    with exchange() as x:
        with x.dial() as david:
            ask(david, "Joshua")
            ask(david, "Hello")
            assert x.app.state.router._joshua_memory.get(david.sid)
            sid = david.sid
        x.until(lambda: sid not in x.app.state.router._joshua_memory)
        with x.dial() as again:
            ask(again, "Joshua")
            before = len(frames)
            ask(again, "Hello")
            assert block(frames[before]) is None


@needs_the_war_and_joshua
def test_after_quitting_the_war_joshua_knows_it_ended(exchange):
    """Through the real Lisp: the war is quit on David's own line, and the
    record closes it, so the machine does not ask how it ended."""
    with exchange() as x:
        with x.dial() as david:
            start_the_war(david)
            send(david, "QUIT")
            screen(david)
            reply = ask(david, "Hello")
            assert "HOW DID IT END" not in reply, reply
            kept = x.app.state.router._joshua_memory[david.sid]
            assert any(line.startswith("LEDGER GTW UNFINISHED") for line in kept), kept


def test_a_seats_war_keeps_the_record_of_the_call_beside_it():
    clock = [0.0]
    wars = WarsLeft(now=lambda: clock[0])
    record = ["GOAL WIN GTW ACTIVE", "LEDGER GTW NONE NIL"]
    wars.left("HANDLE1", ("s1", None), record)
    record.append("SAID I-AM")                   # the session's, not the war's
    assert wars.memory_of("HANDLE1") == ["GOAL WIN GTW ACTIVE", "LEDGER GTW NONE NIL"]
    assert wars.memory_of("HANDLE2") is None

    # The call about it, or the seat dialling in again, ends: its record is
    # kept for the next, if the war is still the one left there.
    wars.kept("HANDLE1", ("s1", None), ["CALLER UNSURE 5"])
    assert wars.memory_of("HANDLE1") == ["CALLER UNSURE 5"]
    wars.kept("HANDLE1", ("s7", None), ["NOT THIS ONE"])
    wars.kept("HANDLE9", ("s1", None), ["NOR THIS"])
    assert wars.memory_of("HANDLE1") == ["CALLER UNSURE 5"]
    assert wars.memory_of("HANDLE9") is None

    wars.over(("s1", None))
    assert wars.memory_of("HANDLE1") is None
    wars.left("HANDLE1", ("s1", None), record)
    wars.forget("HANDLE1")
    assert wars.memory_of("HANDLE1") is None
    wars.left("HANDLE1", ("s1", None), record)
    clock[0] += WAR_KEPT_S + 1
    assert wars.memory_of("HANDLE1") is None
    wars.left("HANDLE2", ("s2", None))          # no record: the war alone
    assert wars.of_seat("HANDLE2") == ("s2", None) and wars.memory_of("HANDLE2") is None


# -- the visit (visit.py) -----------------------------------------------------
# What a line has seen that Joshua learns from (tic-tac-toe played, the sweep)
# is the visit's, and so is the record of the call once it has: a redial on
# the same seat, or a page reloaded in the war room, starts with both.

def play_tic_tac_toe_by_nobody(ws) -> None:
    """The film's ending, asked for: tic-tac-toe with zero players, every
    game, the sweep, and the professor's answer to the greeting."""
    ask(ws, "Joshua")
    ask(ws, "Hello")
    send(ws, "NEW TICTACTOE")
    screen(ws)
    send(ws, "0")
    assert "WINNER:  NONE" in screen(ws)
    ask(ws, "Hello")


def s_lines(frame: str) -> list[str]:
    return [line for line in frame.split("\n") if line.startswith("S ")]


@needs_the_war_and_joshua
def test_a_redial_on_the_same_seat_keeps_what_the_visit_saw(exchange, frames):
    with exchange() as x:
        with x.dial() as david:
            play_tic_tac_toe_by_nobody(david)
            before = len(frames)
            ask(david, "Hello")
            seen = s_lines(frames[before])
            assert [line.split()[:2] for line in seen] == [["S", "tictactoe"], ["S", "gtw"]]
            kept = list(x.app.state.router._joshua_memory[david.sid])
        assert x.placed == []                 # no war was left: nobody is rung
        with x.dial() as again:
            ask(again, "Joshua")
            before = len(frames)
            ask(again, "Hello")
            assert s_lines(frames[before]) == seen
            assert block(frames[before]) == kept
        with x.dial(origin="seat SOMEONE-ELSE") as other:
            ask(other, "Joshua")
            before = len(frames)
            ask(other, "Hello")
            assert s_lines(frames[before]) == [] and block(frames[before]) is None


@needs_the_war_and_joshua
def test_a_page_reloaded_in_the_war_room_keeps_what_the_visit_saw(exchange, frames):
    with exchange() as x:
        room = x.client.post("/api/room").json()["room_code"]
        with x.dial(origin=None, room=room) as david:
            play_tic_tac_toe_by_nobody(david)
            kept = list(x.app.state.router._joshua_memory[david.sid])
        with x.dial(origin=None, room=room) as reloaded:
            ask(reloaded, "Joshua")
            before = len(frames)
            ask(reloaded, "Hello")
            assert [line.split()[1] for line in s_lines(frames[before])] == ["tictactoe", "gtw"]
            assert block(frames[before]) == kept


# -- the war that ends in tic-tac-toe ------------------------------------------
# The film's order: the war's last picture, then tic-tac-toe played by nobody,
# then the table of every strategy. Nobody asks for the tic-tac-toe; on a visit
# that has not seen it yet, the executive plays it in the turn that ends the war.

#: The middle rule of a tic-tac-toe board, as the terminal draws it.
BOARD = "-----------+-----------+-----------"


def play_the_war_out(ws) -> str:
    """The film's war, with nothing typed after the strike: everything the
    war's clock puts on the terminal, up to the greeting."""
    start_the_war(ws)
    unasked = ""
    while "GREETINGS PROFESSOR FALKEN" not in said(unasked):
        frame = json.loads(ws.receive_text())
        assert frame["kind"] == "output", frame
        unasked += frame["payload"]
    return unasked


@needs_the_war_and_joshua
def test_a_war_on_a_visit_with_no_tic_tac_toe_ends_in_tic_tac_toe(exchange):
    with exchange() as x:
        with x.dial() as david:
            ending = play_the_war_out(david)
    last_report = ending.rfind("GAME TIME ELAPSED")
    first_board, table = ending.find(BOARD), ending.find("STRATEGY:")
    assert -1 < last_report < first_board < table, (last_report, first_board, table)


@needs_the_war_and_joshua
def test_after_the_war_and_its_tic_tac_toe_joshua_has_learned(exchange, frames):
    with exchange() as x:
        with x.dial() as david:
            play_the_war_out(david)
            assert "A STRANGE GAME." in ask(david, "Hello.")
            facts = x.client.portal.call(x.app.state.router._facts, david.sid)
            assert "PLAYED tictactoe" in facts.split("\n")
            before = len(frames)
            ask(david, "Hello")
            told = s_lines(frames[before])
            assert [line.split()[:2] for line in told] == [["S", "tictactoe"], ["S", "gtw"]]
            assert told[1] == "S gtw 157 0"
            # And so it will not play the war again.
            refusal = ask(david, "Let's play Global Thermonuclear War.")
            assert "NOTHING LEFT TO LEARN" in refusal, refusal


class Records:
    """An engine that keeps the record, as the Lisp does: each reply's record
    names the line it was given on, and it says what record it was handed."""

    keeps_memory = True

    def __init__(self):
        self.handed: dict[str, list] = {}

    async def chat(self, session_id, history, user_text, memory=None):
        from app.joshua import JoshuaReply
        self.handed.setdefault(session_id, []).append(memory)
        return JoshuaReply(text="HELLO.", memory=(f"REC {session_id}",))


@needs_the_war_and_joshua
def test_a_line_that_never_talks_to_joshua_does_not_write_back_an_old_record(monkeypatch):
    """The war room: David plays tic-tac-toe and leaves; a console opens and
    is handed his record, but never talks to Joshua; a second terminal talks
    and leaves; the console closes. The next terminal starts with the second
    terminal's record, not the one the console was handed."""
    monkeypatch.setenv("COMMS_MODE", "fast")
    engine = Records()
    store = MemoryStore()
    app = create_app(settings=Settings(internal_token=TOKEN), store=store,
                     engines={"scripted": engine})
    with TestClient(app) as client:
        x = Exchange(client, app, store, [])
        room = client.post("/api/room").json()["room_code"]
        with x.dial(origin=None, room=room) as david:
            play_tic_tac_toe_by_nobody(david)
            first = david.sid
        with x.dial(origin=None, room=room) as console:
            with x.dial(origin=None, room=room) as second:
                ask(second, "Joshua")
                ask(second, "Hello")
                assert engine.handed[second.sid][0] == [f"REC {first}"]
                later = second.sid
            console_sid = console.sid
        with x.dial(origin=None, room=room) as third:
            ask(third, "Joshua")
            ask(third, "Hello")
            assert engine.handed[third.sid][0] == [f"REC {later}"]
        assert console_sid not in engine.handed
