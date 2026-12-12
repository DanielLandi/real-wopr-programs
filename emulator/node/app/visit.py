"""The visit: what a line has seen that Joshua learns from.

In the film the machine learns once: it plays tic-tac-toe against itself, then
every strategy of the war, and none has a winner. Joshua is told what was seen
by lines nobody said (`S tictactoe <games> <winners>`, `S gtw <rows>
<winners>`, router.py `_joshua`), and the executive is told that tic-tac-toe
was played (`PLAYED tictactoe` in FACTS), so it plays it first only once.

What was seen belongs to the visit, not to one session: a call, Joshua's call
back about the war it left, and the seat dialling in again are new sessions.
So a visit is keyed the way the record of the call already lasts
(callback.py): by the room, when the line is in one (a page reloaded in the
war room is the same visit); otherwise by the seat the relay names
(`ORIGIN seat`, `CALLED seat`); otherwise, for a host driven without the
relay, by the session alone.

  room     dropped with the room's stage: nothing open on it for FORGET_S
  seat     dropped VISIT_KEPT_S after its last line closes, or when more
           than SEATS_KEPT seats are held (oldest first)
  session  dropped when the line closes (or, held by no line, as a seat's)

A key with a line open on it is never dropped. Kept in memory, like the
stage, the executive's COMMAREA and the record of the call: a restart
forgets it.

Beside what was seen, the record of the call (the Lisp's MEMORY block) is
kept for the next line of the visit, once the visit holds something: without
a war left behind, nothing else keeps it past a hang-up.
"""

from __future__ import annotations

import time
from dataclasses import dataclass, field
from typing import Callable

from .callback import SEATS_KEPT, WAR_KEPT_S
from .roomstage import FORGET_S
from .scenefeed import parse_events

#: How long a seat's visit outlives its last line.
VISIT_KEPT_S = WAR_KEPT_S
#: How long a room's visit outlives its last line: as long as its stage.
ROOM_KEPT_S = FORGET_S

#: The empty board a tic-tac-toe game starts from, as its FEED draws it.
_EMPTY_BOARD = "........."
#: A game nobody won.
_NO_WINNER = ("NO-WIN", "DRAW")

Key = tuple[str, str]


@dataclass
class _Visit:
    #: Tic-tac-toe played on this visit: (games, games somebody won).
    ttt: tuple[int, int] | None = None
    #: The last sweep seen: (rows of the table, rows somebody won).
    gtw: tuple[int, int] | None = None
    #: The record of the call, kept for the next line.
    memory: tuple[str, ...] | None = None
    #: The sessions open on this visit now.
    lines: set[str] = field(default_factory=set)
    #: When a line last came up or went on it, or it last saw something.
    touched: float = 0.0

    def holds(self) -> bool:
        return self.ttt is not None or self.gtw is not None


class Visits:
    def __init__(self, now: Callable[[], float] = time.monotonic) -> None:
        self._now = now
        self._bound: dict[str, Key] = {}
        self._visits: dict[Key, _Visit] = {}

    # -- which visit a line is on -----------------------------------------------

    def key_of(self, session_id: str) -> Key:
        return self._bound.get(session_id, ("session", session_id))

    def bind(self, session_id: str, *, room: str | None = None,
             seat: str | None = None) -> None:
        """This line is up, in this room or on this seat. The room wins over
        the seat, and a line already in a room stays in it."""
        old = self.key_of(session_id)
        if room:
            key: Key = ("room", room)
        elif old[0] == "room":
            key = old
        elif seat:
            key = ("seat", seat)
        else:
            key = ("session", session_id)
        self._expire()
        now = self._now()
        visit = self._get(key)
        if visit is None:
            visit = self._visits[key] = _Visit()
        if key != old:
            before = self._visits.get(old)
            if before is not None:
                before.lines.discard(session_id)
                before.touched = now
                if old[0] == "session":
                    # What the line saw before the relay named its seat.
                    del self._visits[old]
                    if before.ttt is not None:
                        now_ttt = visit.ttt or (0, 0)
                        visit.ttt = (now_ttt[0] + before.ttt[0],
                                     now_ttt[1] + before.ttt[1])
                    visit.gtw = visit.gtw or before.gtw
                    visit.memory = visit.memory or before.memory
        self._bound[session_id] = key
        visit.lines.add(session_id)
        visit.touched = now
        self._bound_seats()

    def line_closed(self, session_id: str, memory: list[str] | None) -> None:
        """The line has gone, with this record of the call (None: it had
        none). The record is kept beside the visit if the visit holds
        something; a session's own visit goes with it."""
        key = self._bound.pop(session_id, ("session", session_id))
        visit = self._get(key)
        if visit is None:
            return
        visit.lines.discard(session_id)
        if key[0] == "session":
            del self._visits[key]
            return
        if memory is not None and visit.holds():
            visit.memory = tuple(memory)
        visit.touched = self._now()
        self._expire()

    # -- what the line saw -------------------------------------------------------

    def saw_game(self, session_id: str, game_id: str, status: str, feed: str) -> None:
        """A game was moved on this line. Tic-tac-toe is played when a move
        comes back with it over: as many games as its FEED starts from the
        empty board (a self-play run is many), at least one."""
        if game_id != "tictactoe" or status == "PLAYING":
            return
        played = sum(1 for e in parse_events(feed)
                     if e["what"] == "TTT" and e["arg"] == _EMPTY_BOARD)
        games = max(1, played)
        winners = 0 if status in _NO_WINNER else 1
        visit = self._visit(session_id)
        before = visit.ttt or (0, 0)
        visit.ttt = (before[0] + games, before[1] + winners)

    def saw_feed(self, session_id: str, feed: str) -> None:
        """The executive's last FEED of a turn. An ending carries the sweep:
        a STRATEGY beat for every row of the table, a NONE beat for every row
        nobody won. A later sweep replaces the earlier one."""
        events = parse_events(feed) if feed else []
        rows = {e["arg"].split(" ", 1)[0] for e in events if e["what"] == "STRATEGY"}
        if not rows:
            return
        nobody = {e["arg"] for e in events if e["what"] == "NONE"} & rows
        self._visit(session_id).gtw = (len(rows), len(rows) - len(nobody))

    # -- what is told ------------------------------------------------------------

    def played_facts(self, session_id: str) -> list[str]:
        visit = self._get(self.key_of(session_id))
        return ["PLAYED tictactoe"] if visit is not None and visit.ttt else []

    def s_lines(self, session_id: str) -> list[str]:
        visit = self._get(self.key_of(session_id))
        if visit is None:
            return []
        lines = []
        if visit.ttt is not None:
            lines.append(f"tictactoe {visit.ttt[0]} {visit.ttt[1]}")
        if visit.gtw is not None:
            lines.append(f"gtw {visit.gtw[0]} {visit.gtw[1]}")
        return lines

    def memory_of(self, session_id: str) -> list[str] | None:
        """The record of the call kept beside this line's visit, if any."""
        visit = self._get(self.key_of(session_id))
        if visit is None or visit.memory is None:
            return None
        return list(visit.memory)

    # -- keeping -----------------------------------------------------------------

    def _visit(self, session_id: str) -> _Visit:
        key = self.key_of(session_id)
        visit = self._get(key)
        if visit is None:
            visit = self._visits[key] = _Visit()
        visit.touched = self._now()
        return visit

    def _gone(self, key: Key, visit: _Visit, now: float) -> bool:
        # A session's visit normally goes when its line closes; one nobody
        # holds (a tick that landed after the close) goes on the clock.
        if visit.lines:
            return False
        kept = ROOM_KEPT_S if key[0] == "room" else VISIT_KEPT_S
        return now - visit.touched > kept

    def _get(self, key: Key) -> _Visit | None:
        visit = self._visits.get(key)
        if visit is not None and self._gone(key, visit, self._now()):
            del self._visits[key]
            return None
        return visit

    def _expire(self) -> None:
        now = self._now()
        for key in [k for k, v in self._visits.items() if self._gone(k, v, now)]:
            del self._visits[key]

    def _bound_seats(self) -> None:
        seats = [k for k, v in self._visits.items() if k[0] == "seat" and not v.lines]
        held = sum(1 for k in self._visits if k[0] == "seat")
        seats.sort(key=lambda k: self._visits[k].touched)
        while held > SEATS_KEPT and seats:
            del self._visits[seats.pop(0)]
            held -= 1
