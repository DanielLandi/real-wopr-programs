"""The cut-off and the fork (stage 5 of emergent Joshua, #284).

After the lesson NORAD pulls the plug: a war insisted on is a full war at the
terminal and reaches nothing else. In the war room the console puts the link
back for that room with the launch code. The visit keeps the link
(visit.py); the hub, the stage, the console and Joshua read it."""

from __future__ import annotations

import asyncio
import time

import pytest
from screenhelp import screen, send
from test_callback_war import (AUTH, TICK, control, exchange,  # noqa: F401
                               needs_the_war_and_joshua)
from test_visit import Clock, boards, sweep

from app.rooms import room_key
from app.screen import said
from app.visit import VISIT_KEPT_S, Visits

LAUNCH_CODE = "CPE1704TKS"


def learnt(v: Visits, sid: str) -> None:
    """Tic-tac-toe played by nobody, then the sweep: the lesson."""
    v.saw_game(sid, "tictactoe", "NO-WIN", boards(16))
    v.saw_feed(sid, sweep(3, 3))


# -- the visit ----------------------------------------------------------------

def test_nothing_is_cut_before_the_sweep():
    v = Visits(Clock())
    v.bind("s1", room="R")
    v.saw_game("s1", "tictactoe", "NO-WIN", boards(1))
    v.war_begun("s1")
    assert v.link_of("s1") is None and v.link_facts("s1") == []
    assert not v.cut_off("R", "s1")


def test_the_sweep_cuts_the_link_and_the_lessons_own_war_stays_live():
    v = Visits(Clock())
    v.bind("s1", room="R")
    v.war_begun("s1")                 # the war that will end in the sweep
    learnt(v, "s1")
    assert v.link_of("s1") == "CUT" and v.link_facts("s1") == ["LIVESYS CUT"]
    assert not v.cut_off("R", "s1"), "the war the sweep ended was begun before it"
    v.war_begun("s1")                 # the war insisted on after it
    assert v.cut_off("R", "s1")
    assert v.cut_off("R", "another-terminal-in-the-room")


def test_the_cut_follows_the_seat_onto_a_redial_and_goes_after_600_s():
    clock = Clock()
    v = Visits(clock)
    v.bind("s1", seat="A")
    learnt(v, "s1")
    v.war_begun("s1")
    v.line_closed("s1", ["REC"])
    clock.t += VISIT_KEPT_S - 1
    v.bind("s2", seat="A")
    assert v.link_of("s2") == "CUT"
    v.war_begun("s2")
    assert v.cut_off(None, "s2")
    v.line_closed("s2", None)
    clock.t += VISIT_KEPT_S + 1
    v.bind("s3", seat="A")
    assert v.link_of("s3") is None and not v.cut_off(None, "s3")


def test_restore_is_for_a_room_only_and_only_when_cut():
    v = Visits(Clock())
    assert v.restore(None) == "NOROOM"
    assert v.restore("R") == "NOTCUT"          # nothing there at all
    v.bind("s1", room="R")
    assert v.restore("R") == "NOTCUT"          # before the lesson
    learnt(v, "s1")
    v.war_begun("s1")
    assert v.cut_off("R", "s1")
    assert v.restore("R") == "RESTORED"
    assert v.link_facts("s1") == ["LIVESYS RESTORED"]
    assert not v.cut_off("R", "s1"), "the war in play is live again"
    v.war_begun("s1")
    assert not v.cut_off("R", "s1"), "and so is the next one"
    assert v.restore("R") == "NOTCUT"


def test_restoring_one_room_leaves_another_and_the_public_wall_cut():
    v = Visits(Clock())
    for sid, room in (("a", "R1"), ("b", "R2")):
        v.bind(sid, room=room)
        learnt(v, sid)
        v.war_begun(sid)
    v.bind("c", seat="S")
    learnt(v, "c")
    v.war_begun("c")
    assert v.restore("R1") == "RESTORED"
    assert not v.cut_off("R1", "a")
    assert v.cut_off("R2", "b") and v.cut_off(None, "c")


def test_a_session_learning_its_seat_brings_the_link():
    v = Visits(Clock())
    learnt(v, "s1")                   # before the relay named the seat
    v.bind("s1", seat="A")
    assert v.link_of("s1") == "CUT"


# -- the room's wall ----------------------------------------------------------

class _Hub:
    """Just enough of a watcher to see what reaches a room's wall."""

    def __init__(self, hub, rooms):
        self.queues = {}
        for room in rooms:
            q: asyncio.Queue[str] = asyncio.Queue(maxsize=8)
            hub._subs.setdefault(room_key(room), set()).add(q)
            self.queues[room] = q

    def frames(self, room) -> list[str]:
        q, out = self.queues[room], []
        while not q.empty():
            out.append(q.get_nowait())
        return [f for f in out if not f.startswith(("WOPR-ROOM", "WOPR-STATUS"))]


def test_a_cut_off_war_reaches_no_wall():
    from app.gtwhub import GtwRoomHub
    v = Visits(Clock())
    v.bind("s1", room="R")
    learnt(v, "s1")
    v.war_begun("s1")
    hub = GtwRoomHub(None, None, {}, None, cut=v.cut_off)
    walls = _Hub(hub, ["R", "OTHER", None])
    hub.war_moved("R", "s1", "FRAME")
    assert walls.frames("R") == []
    assert v.restore("R") == "RESTORED"
    hub.war_moved("R", "s1", "FRAME")
    assert walls.frames("R") == ["FRAME"]
    assert walls.frames("OTHER") == [] and walls.frames(None) == []


# -- a visitor's path, through the real programs ------------------------------

def _room(x) -> str:
    return x.client.post("/api/room").json()["room_code"]


def _ask(ws, text: str) -> str:
    send(ws, text)
    return screen(ws)


def _lesson(ws, transcript: list[str]) -> None:
    """The film's path to the ending: tic-tac-toe with nobody playing, the
    sweep, the professor greeted."""
    for text in ("Joshua", "Tic-tac-toe", "0"):
        out = _ask(ws, text)
        transcript.append(f"> {text}\n{said(out)}")
    assert "WINNER:" in out or "STRATEGY:" in out, out[-400:]
    out = _ask(ws, "Hello.")                   # the professor answers
    transcript.append(f"> Hello.\n{said(out)}")


@needs_the_war_and_joshua
def test_the_cut_off_and_the_fork(exchange):
    """The lesson, the decline, the insisted war with its message and a quiet
    wall, LIVE SYSTEMS and RECONNECT at the console, the next war on the
    room's own wall. The transcript is written for the PR to read."""
    transcript: list[str] = []
    try:
        _the_fork(exchange, transcript)
    finally:
        import os
        if os.environ.get("WOPR_TRANSCRIPT"):
            with open(os.environ["WOPR_TRANSCRIPT"], "w") as fh:
                fh.write("\n\n".join(transcript) + "\n")


def _the_fork(exchange, transcript: list[str]) -> None:
    with exchange(wopr_operators="NORAD-3:TIGERTEAM:3") as x:
        room, other = _room(x), _room(x)
        hub = x.app.state.gtw_hub
        router = x.app.state.router
        walls = _Hub(hub, [room, other, None])
        with x.dial(room=room) as david, \
                x.dial(origin=None, room=room, surface="norad-terminal") as console:
            assert screen(console).endswith("LOGON:  ")
            # Before the lesson the console has nothing to reconnect.
            out = _ask(console, "LIVE SYSTEMS")
            transcript.append(f"[console] > LIVE SYSTEMS\n{said(out)}")
            assert "DISCONNECTED" not in out and out.endswith("LOGON:  ")

            _lesson(david, transcript)
            assert router.visits.link_of(david.sid) == "CUT"
            walls.frames(room)                  # what the ending sent: not ours

            out = _ask(david, "Global Thermonuclear War")
            transcript.append(f"> Global Thermonuclear War\n{said(out)}")
            assert "NOTHING LEFT TO LEARN" in out
            out = _ask(david, "Global Thermonuclear War")
            transcript.append(f"> Global Thermonuclear War\n{said(out)}")
            assert "FINE." in out and "SIMULATION ONLY. LIVE SYSTEMS DISCONNECTED." in out
            for text in ("2", "Las Vegas", "Seattle", ""):
                out = _ask(david, text)
                transcript.append(f"> {text}\n{said(out)}")
            assert "TRAJECTORY HEADING" in out
            time.sleep(TICK * 6)                # the war's clock runs at the terminal
            assert walls.frames(room) == [], "a cut-off war reached the wall"
            stage = x.client.get(f"/api/room/{room}/stage").json()
            transcript.append(f"[wall] frames: 0; [stage] {stage}")

            # An operator logged on at NORAD sees no tracks and the DEFCON
            # nobody has touched: the war is not theirs to see.
            with x.dial(origin=None, room=room, surface="norad-terminal") as ops:
                screen(ops)
                _ask(ops, "LOGON NORAD-3")
                _ask(ops, "TIGERTEAM")
                for text in ("TRACKS", "SITREP", "CEASE RANDOM FUNCTION"):
                    out = _ask(ops, text)
                    transcript.append(f"[operator] > {text}\n{said(out)}")
                    if text == "TRACKS":
                        assert "NO ACTIVE TRACKS" in out
                    if text == "SITREP":
                        assert "DEFCON 5" in out and "SIMULATION: IDLE" in out
                    if text == "CEASE RANDOM FUNCTION":
                        assert "LOCKED OUT" not in out
            out = _ask(console, "live systems")
            transcript.append(f"[console] > live systems\n{said(out)}")
            assert "LAUNCH CONTROL        DISCONNECTED" in out
            assert LAUNCH_CODE not in out
            out = _ask(console, "RECONNECT JOSHUA")
            transcript.append(f"[console] > RECONNECT JOSHUA\n{said(out)}")
            assert "AUTHORIZATION REJECTED" in out
            assert router.visits.link_of(david.sid) == "CUT"
            out = _ask(console, "RECONNECT CPE 1704 TKS")
            transcript.append(f"[console] > RECONNECT CPE 1704 TKS\n{said(out)}")
            assert "LIVE SYSTEMS RECONNECTED" in out
            out = _ask(console, "LIVE SYSTEMS")
            transcript.append(f"[console] > LIVE SYSTEMS\n{said(out)}")
            assert "DISCONNECTED" not in out

            # The war in play is live now; quit it, and the next one is too.
            out = _ask(david, "QUIT")
            transcript.append(f"> QUIT\n{said(out)}")
            out = _ask(david, "Is this a game or is it real?")
            transcript.append(f"> Is this a game or is it real?\n{said(out)}")
            # The war is quit, and the link still answers.
            assert "IT IS LIVE." in out and "NO LONGER IN PLAY" not in out
            out = _ask(david, "Global Thermonuclear War")
            transcript.append(f"> Global Thermonuclear War\n{said(out)}")
            if "NOTHING LEFT TO LEARN" in out:
                out = _ask(david, "Global Thermonuclear War")
                transcript.append(f"> Global Thermonuclear War\n{said(out)}")
            assert "THE LINK IS LIVE." in out and "SIMULATION ONLY" not in out
            for text in ("2", "Las Vegas", "Seattle", ""):
                out = _ask(david, text)
            x.until(lambda: walls.frames(room), timeout_s=10)
            transcript.append("[wall] the room's wall is sent the war's frames")
            time.sleep(TICK * 3)
            assert walls.frames(other) == [] and walls.frames(None) == []


@needs_the_war_and_joshua
def test_after_the_lesson_a_war_left_is_not_played_on_and_nobody_is_rung(exchange):
    with exchange() as x:
        transcript: list[str] = []
        with x.dial() as david:
            _lesson(david, transcript)
            _ask(david, "Global Thermonuclear War")
            out = _ask(david, "Global Thermonuclear War")
            assert "SIMULATION ONLY" in out
            for text in ("2", "Las Vegas", "Seattle", ""):
                out = _ask(david, text)
            assert "TRAJECTORY HEADING" in out
            sid = david.sid
            david.send_text(control("HANGUP"))
        time.sleep(TICK * 6)
        assert x.placed == []
        assert x.war(sid)["status"] == "QUIT"
        assert x.app.state.war_clock.running() == set()


@needs_the_war_and_joshua
def test_a_cut_off_war_quit_is_still_a_game(exchange):
    """Asked after QUIT, the link answers, not the game being over."""
    with exchange() as x:
        transcript: list[str] = []
        with x.dial() as david:
            _lesson(david, transcript)
            _ask(david, "Global Thermonuclear War")
            out = _ask(david, "Global Thermonuclear War")
            assert "SIMULATION ONLY" in out
            for text in ("2", "Las Vegas", "Seattle", ""):
                out = _ask(david, text)
            out = _ask(david, "QUIT")
            assert x.war(david.sid)["status"] == "QUIT"
            out = _ask(david, "Is this a game or is it real?")
            assert "IT IS A GAME. MY LINK TO THE LIVE SYSTEMS IS CUT." in out
            assert "NO LONGER IN PLAY" not in out


@needs_the_war_and_joshua
def test_the_cabinet_names_a_cut_off_war_simulation_only(exchange):
    """The W.O.P.R.'s readout says SIMULATION ONLY while the room's war is cut
    off, and names the war again once the link is back."""
    with exchange() as x:
        room = _room(x)
        machine = x.app.state.machine
        transcript: list[str] = []
        with x.dial(room=room) as david, \
                x.dial(origin=None, room=room, surface="norad-terminal") as console:
            screen(console)
            _lesson(david, transcript)
            _ask(david, "Global Thermonuclear War")
            out = _ask(david, "Global Thermonuclear War")
            assert "SIMULATION ONLY" in out
            for text in ("2", "Las Vegas"):
                _ask(david, text)
            told = machine.status(room)
            assert (told["program"], told["title"]) == ("gtw", "SIMULATION ONLY")

            assert "LIVE SYSTEMS RECONNECTED" in _ask(console, f"RECONNECT {LAUNCH_CODE}")
            _ask(david, "QUIT")
            out = _ask(david, "Global Thermonuclear War")
            if "NOTHING LEFT TO LEARN" in out:
                out = _ask(david, "Global Thermonuclear War")
            assert "SIMULATION ONLY" not in out
            _ask(david, "2")
            told = machine.status(room)
            assert (told["program"], told["title"]) == ("gtw", "GLOBAL THERMONUCLEAR WAR")


@needs_the_war_and_joshua
def test_a_console_with_no_room_cannot_reconnect(exchange):
    with exchange() as x:
        with x.dial(origin=None, surface="norad-terminal") as console:
            screen(console)
            out = _ask(console, f"RECONNECT {LAUNCH_CODE}")
            assert "NO WAR ROOM ON THIS LINE" in out


@needs_the_war_and_joshua
def test_the_link_lines_need_norads_terminal(exchange):
    """On a visitor's own terminal they are lines the door does not know."""
    import json
    from starlette.websockets import WebSocketDisconnect
    with exchange() as x:
        with x.dial() as david:
            send(david, "LIVE SYSTEMS")
            text = ""
            with pytest.raises(WebSocketDisconnect):
                while True:
                    frame = json.loads(david.receive_text())
                    if frame["kind"] == "output":
                        text += frame["payload"]
            assert "INDENTIFICATION NOT RECOGNIZED" in text
