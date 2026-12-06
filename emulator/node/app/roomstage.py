"""What a room is playing, and where everyone in it has got to.

A room is the stations of one war room (emulator/web/norad-warroom): the
wall, the operator's console, the W.O.P.R., David's computer. It can be
played two ways:

``show``
    The wall plays the film's arc by itself and follows a war when somebody
    starts one, as it always has. This is what a room is until it is told
    otherwise, and what the roomless public wall always is.

``real``
    Nothing happens at NORAD that David did not cause. The wall is quiet
    until his terminal starts Global Thermonuclear War; then it shows the
    strike, at a slower pace, with no warhead landing; when he hangs up or
    quits, it is quiet again. The film's last act comes when the room is
    told to jump ahead (``climax``): the full attack, DEFCON 1, the launch
    code being hunted, held there until tic-tac-toe is played by nobody at a
    terminal and the ending runs.

The stage lives in memory, per room, like the hub's own bookkeeping: a
restart puts every room back to ``show``, which is where a room starts
anyway.

Everything here that leaves the exchange (`status`) is a mode, a flag, or a
program's id: never anything a visitor typed. It is told to the room's
instruments on their own lines (``WOPR-ROOM {...}``, through the hub) and
to the war room's control panel over REST.
"""

from __future__ import annotations

import json
import time
from dataclasses import dataclass, field
from typing import Any, Callable

ROOM_PREFIX = "WOPR-ROOM "

SHOW = "show"
REAL = "real"
MODES = (SHOW, REAL)

#: The war in the room: nobody is on one; a terminal is on one; or the
#: terminal that started it hung up with the strike away, and the machine is
#: still playing it (in the real world it holds it instead: `held`).
WAR_OFF, WAR_ON, WAR_LEFT = "off", "on", "left"

#: How long a greeting waits for the professor before the room stops saying
#: it is waiting (the wall gives up on it at the same time, show.ts).
GREETING_WAIT_S = 600.0

#: A room nobody has touched for this long is forgotten.
FORGET_S = 12 * 3600.0

#: How long the DEFCON a wall says it is showing is believed. A wall that is
#: open says it again every few seconds (norad-bigboard/app/wall/report.ts);
#: one that was closed, or whose tab stopped drawing, stops saying it.
WALL_FRESH_S = 15.0

#: The two stations a person types at, by the surface their sessions name.
STATIONS = {"home-terminal": "home", "norad-terminal": "norad"}


@dataclass
class _Line:
    surface: str
    at: str = "front-door"
    program: str = ""
    seen: float = 0.0


@dataclass
class Stage:
    mode: str = SHOW
    climax: bool = False
    war: str = WAR_OFF
    #: The strike is away in the war a terminal is on: its clock is running.
    strike: bool = False
    #: The ending: when its last beat is on the terminal's screen, and whether
    #: the professor has answered the greeting it ends on.
    ending_until: float = 0.0
    greeted_at: float = 0.0
    answered: bool = True
    lines: dict[str, _Line] = field(default_factory=dict)
    touched: float = 0.0
    #: The DEFCON the room's wall last said it shows, and when. Kept apart
    #: from the status: the instruments are not told it, the console asks.
    wall_defcon: int | None = None
    wall_said: float = 0.0

    @property
    def real(self) -> bool:
        return self.mode == REAL

    @property
    def held_back(self) -> bool:
        """The real world before the last act: a war runs slowly, and no
        warhead lands."""
        return self.mode == REAL and not self.climax


#: What a session without a room is in: the show, and nothing else.
_ROOMLESS = Stage()


class RoomStages:
    def __init__(self, now: Callable[[], float] = time.monotonic) -> None:
        self._now = now
        self._stages: dict[str, Stage] = {}
        self._told: dict[str, str] = {}
        #: Is anything moving the room's war now (main.py: a terminal's clock,
        #: or the clock playing it on after a hang-up)? A war left that
        #: nothing moves is held where it was left (`held` in the status).
        self.war_moving: Callable[[str], bool] | None = None

    # -- reading ---------------------------------------------------------------

    def get(self, room_code: str | None) -> Stage:
        """The room's stage. A session without a room gets the show; asking
        does not create anything."""
        if room_code is None:
            return _ROOMLESS
        return self._stages.get(room_code) or _ROOMLESS

    def status(self, room_code: str | None) -> dict[str, Any]:
        stage = self.get(room_code)
        now = self._now()
        if now < stage.ending_until:
            ending = "playing"
        elif not stage.answered and now < stage.greeted_at + GREETING_WAIT_S:
            ending = "greeting"
        else:
            ending = None
        out: dict[str, Any] = {
            "type": "room", "mode": stage.mode, "climax": stage.climax,
            "war": stage.war, "strike": stage.strike and stage.war == WAR_ON,
            "ending": ending, "home": None, "norad": None,
            # The war hung up on is not being played on: held where it was
            # left (the real world). What Joshua is told too (router.py).
            "held": (stage.war == WAR_LEFT and room_code is not None
                     and self.war_moving is not None
                     and not self.war_moving(room_code)),
        }
        # Where each station's terminal is: the one that last did something.
        for line in sorted(stage.lines.values(), key=lambda x: x.seen):
            out[STATIONS[line.surface]] = {"at": line.at, "program": line.program or None}
        return out

    def wall_defcon(self, room_code: str | None) -> int | None:
        """The DEFCON the room's wall is showing, while it keeps saying so;
        None when no wall of this room has said it lately."""
        stage = self.get(room_code)
        if stage.wall_defcon is None or self._now() - stage.wall_said > WALL_FRESH_S:
            return None
        return stage.wall_defcon

    def line(self, room_code: str | None) -> str | None:
        """The room's status as the instruments are sent it, or None for a
        session without a room (it has nothing to be told)."""
        if room_code is None:
            return None
        return ROOM_PREFIX + json.dumps(self.status(room_code))

    def news(self, room_code: str | None) -> str | None:
        """`line`, if it says something the room has not been told yet."""
        line = self.line(room_code)
        if line is None or self._told.get(room_code or "") == line:
            return None
        self._told[room_code or ""] = line
        return line

    # -- writing ---------------------------------------------------------------

    def _stage(self, room_code: str) -> Stage:
        stage = self._stages.get(room_code)
        now = self._now()
        if stage is None:
            for code in [c for c, s in self._stages.items()
                         if not s.lines and now - s.touched > FORGET_S]:
                del self._stages[code]
                self._told.pop(code, None)
            stage = self._stages[room_code] = Stage()
        stage.touched = now
        return stage

    def set_mode(self, room_code: str, mode: str) -> None:
        """Choosing how the room is played starts it from the top: no last
        act, no war left running, no ending half told."""
        stage = self._stage(room_code)
        stage.mode = mode
        stage.climax = False
        stage.ending_until = 0.0
        stage.answered = True
        if stage.war == WAR_LEFT:
            stage.war = WAR_OFF

    def set_climax(self, room_code: str, on: bool) -> None:
        self._stage(room_code).climax = on

    def wall_shows(self, room_code: str, defcon: int) -> None:
        """The room's wall says what DEFCON it is showing: its own loop, the
        last act, or the war it follows (the operator's console reads it)."""
        stage = self._stage(room_code)
        stage.wall_defcon, stage.wall_said = defcon, self._now()

    def line_up(self, room_code: str | None, session_id: str, surface: str) -> None:
        if room_code is None or surface not in STATIONS:
            return
        self._stage(room_code).lines[session_id] = _Line(surface, seen=self._now())

    def line_at(self, room_code: str | None, session_id: str, at: str, program: str) -> None:
        """A turn was answered: where that terminal is now."""
        if room_code is None:
            return
        line = self._stage(room_code).lines.get(session_id)
        if line is not None:
            line.at, line.program, line.seen = at, program, self._now()

    def line_down(self, room_code: str | None, session_id: str) -> None:
        if room_code is None or room_code not in self._stages:
            return
        self._stage(room_code).lines.pop(session_id, None)

    def set_war(self, room_code: str | None, war: str, strike: bool = False) -> None:
        if room_code is None:
            return
        stage = self._stage(room_code)
        stage.war, stage.strike = war, strike

    def scene(self, room_code: str | None, events: list[dict[str, Any]],
              char_ms: float, lead_ms: float) -> None:
        """An ending is being told to the room (scenefeed.py). It is the last
        act's last beat: once the machine has greeted the professor again the
        room is back where it started, and only waits for his answer."""
        if room_code is None or not events:
            return
        stage = self._stage(room_code)
        if any(e["what"] == "HELLO" for e in events):
            stage.answered = True
            return
        now = self._now()
        over = now + (lead_ms + max(e["at"] for e in events) * char_ms) / 1000
        stage.ending_until = over
        if any(e["what"] == "GREETING" for e in events):
            stage.greeted_at = over
            stage.answered = False
            stage.climax = False
            stage.war = WAR_OFF
