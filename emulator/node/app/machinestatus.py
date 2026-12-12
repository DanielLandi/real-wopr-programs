"""What the W.O.P.R. is doing, for its cabinet (``WOPR-STATUS``).

The cabinet's lamps step once for every period program the machine runs,
cycle the patterns that belong to the program the terminal is attached to,
and fill as the exchange gets busy (emulator/web/wopr-panel/app/lamps.ts).
This module keeps the three facts that takes and tells them to the room's
instruments, through the GTW hub, on their own line:

    WOPR-STATUS {"type": "status", "at": "game", "program": "gtw",
                 "title": "GLOBAL THERMONUCLEAR WAR",
                 "runs": 412, "busy": 1, "queued": 0}

``at`` and ``program``
    Where the terminal that last did something is (the same values as the
    room's ``WOPR-ROOM`` line), and the catalog title of the game it is in.
    Null when no terminal is on the line. A roomless terminal counts for the
    roomless instruments (the public ``/panel/``). The host may name the
    program otherwise for a moment: a war cut off from the live systems is
    ``SIMULATION ONLY`` (main.py ``where_we_are``).
``runs``
    How many period programs (the executive, the games, the hub's reads of
    a war) have run for this room since the exchange started: per room,
    because the session that asks for a run says which room it is in
    (``working_for``). A run nobody claims (a REST read) counts for no room.
``busy`` and ``queued``
    Programs running now and waiting for a slot, across the exchange: the
    pools are the exchange's, not a room's.

Program ids, modes, titles and counts only: never anything a visitor typed.

It does not flood: changes are gathered for a moment (``COALESCE_S``) and
told as one line, so a turn's runs and the attachment it ends on are one
line, and nothing is sent when nothing changed. The dial-in systems (the
school, Pan Am) are other machines and are not counted.
"""

from __future__ import annotations

import asyncio
import json
from contextvars import ContextVar
from dataclasses import dataclass
from typing import Any, Callable

from .rooms import room_key

STATUS_PREFIX = "WOPR-STATUS "

#: How long changes are gathered before they are told.
COALESCE_S = 0.05


class _Nobody:
    pass


_NOBODY = _Nobody()

#: The room the running coroutine is working for (None: roomless), or
#: _NOBODY. Tasks a session starts (the war's clock, the hub's ticks) inherit
#: it from the session that started them.
_ROOM: ContextVar[str | None | _Nobody] = ContextVar("wopr_room", default=_NOBODY)


def working_for(room_code: str | None) -> None:
    """Runs from here on, in this task and the tasks it starts, are this
    room's."""
    _ROOM.set(room_code)


@dataclass
class _Seat:
    at: str
    program: str
    seen: int
    title: str | None = None


class MachineStatus:
    def __init__(self, tell: Callable[[str | None, str], None] | None = None,
                 titles: dict[str, str] | None = None,
                 coalesce_s: float = COALESCE_S) -> None:
        self._tell = tell
        self._titles = titles or {}
        self._coalesce_s = coalesce_s
        self.busy = 0
        self.queued = 0
        self._runs: dict[str, int] = {}
        self._seats: dict[str, dict[str, _Seat]] = {}
        self._rooms: dict[str, str | None] = {}
        self._told: dict[str, str] = {}
        self._due: set[str] = set()
        self._order = 0

    # -- the runners ------------------------------------------------------------

    def waiting(self, n: int) -> None:
        """A run starts (+1) or stops (-1) waiting for a slot."""
        self.queued = max(0, self.queued + n)

    def started(self) -> None:
        self.busy += 1

    def finished(self) -> None:
        """A run is over, whatever came of it: one more for its room."""
        self.busy = max(0, self.busy - 1)
        room = _ROOM.get()
        if isinstance(room, _Nobody):
            return
        key = room_key(room)
        self._runs[key] = self._runs.get(key, 0) + 1
        self._changed(room)

    # -- the terminals ----------------------------------------------------------

    def line_at(self, room_code: str | None, session_id: str, at: str, program: str,
                title: str | None = None) -> None:
        """A terminal's turn was answered: where it is now. `title`, when
        given, is what the readout names in place of the program's own."""
        self._order += 1
        self._seats.setdefault(room_key(room_code), {})[session_id] = _Seat(
            at, program, self._order, title)
        self._changed(room_code)

    def line_down(self, room_code: str | None, session_id: str) -> None:
        key = room_key(room_code)
        seats = self._seats.get(key, {})
        if seats.pop(session_id, None) is not None:
            if not seats:
                self._seats.pop(key, None)
            self._changed(room_code)

    # -- what is told -----------------------------------------------------------

    def status(self, room_code: str | None) -> dict[str, Any]:
        key = room_key(room_code)
        seats = self._seats.get(key, {})
        last = max(seats.values(), key=lambda s: s.seen, default=None)
        program = (last.program or None) if last else None
        return {
            "type": "status",
            "at": last.at if last else None,
            "program": program,
            "title": (last.title or self._titles.get(program)) if program else None,
            "runs": self._runs.get(key, 0),
            "busy": self.busy,
            "queued": self.queued,
        }

    def line(self, room_code: str | None) -> str:
        return STATUS_PREFIX + json.dumps(self.status(room_code))

    def _changed(self, room_code: str | None) -> None:
        if self._tell is None:
            return
        key = room_key(room_code)
        self._rooms[key] = room_code
        if key in self._due:
            return
        try:
            loop = asyncio.get_running_loop()
        except RuntimeError:
            self._flush(key)
            return
        self._due.add(key)
        loop.call_later(self._coalesce_s, self._flush, key)

    def _flush(self, key: str) -> None:
        self._due.discard(key)
        room_code = self._rooms.get(key)
        line = self.line(room_code)
        if self._told.get(key) == line:
            return
        self._told[key] = line
        if self._tell is not None:
            self._tell(room_code, line)
