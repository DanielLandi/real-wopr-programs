"""The bridge's half of the executive: a CALL executor.

The routing decisions — the front door, the reserved words, what the terminal
is attached to, whose turn it is, what the prompt says, and W.O.P.R.'s own
voice — do not live here any more. They live in the executive, `wopr/*.f`,
the period source at the top of the pack, and this module is what runs it: it
gathers the facts the executive cannot know for itself, spawns it, and executes whatever it
asks for.

A turn is a loop. The executive receives INPUT + STATE + FACTS and either
answers in DISPLAY (its own voice, which ends the turn) or emits a CALL and is
resumed with the REPLY. Four kinds of peer arrive here:

  a game id   a mount. NEW / MOVE / QUERY / QUIT against the core binary,
              under the room lock, with the store row written on the way back.
  joshua      the dialogue processor. One CHAT, and whatever it asks for
              afterwards is a request the executive is free to decline.
  roster      the NORAD roster. Is this callsign real, and is this its access
              code — the two questions whose answers must never ride in FACTS,
              because a clearance code in a frame every turn is a clearance
              code in every log.
  norad       the operator console, `norad/main.f` — a program of its own
              (phase 3). The host spawns it with the console's own FACTS and
              answers the three things it cannot do alone: `radar` (the war
              game's picture), `journal` (the event log), `defcon` (the store).

The room lock is taken lazily, on the first game CALL of a turn, and held to
the end of it. A move is two calls — the human's, then W.O.P.R.'s own — and
they have to be one atomic exchange against the room's row.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Awaitable, Callable

from .attachment import Attachment, FRONT_DOOR, GAME, JOSHUA, NORAD_OPS
from .games import Game, catalog_fact_lines, interpretation_dir
from .gtwfeed import display_to_feed
from .joshua import GAME_ROLE, LINK_ROLE, STATS_ROLE, Joshua
from .operators import Operator
from .rooms import RoomLocks, room_key
from .runner import CoreBusy, CoreError, CoreRunner, CoreTimeout
from .store import GameState, Session, Store
from .systemrunner import (SystemBusy, SystemFault, SystemRunner,
                           SystemRunnerConfig, SystemTimeout)
from .systemwire import MAX_CALL_DEPTH, Reply
from .visit import Visits

# ---------------------------------------------------------------------------
# W.O.P.R.'s voice, as the tests know it.
#
# The executive owns these texts now — they are string constants in
# `wopr/WOPRVO.INC` and the pack's golden fixtures pin them byte-for-byte. The
# copies here are the vocabulary this repo's Python suites assert against, and
# `tests/test_executive.py` cross-checks that the Fortran still says exactly
# what they say, so a drift between the two is a test failure rather than a
# silent divergence.
#
# The console's lines are the same kind of copy: the console's source owns them,
# and the same test cross-checks that source.
# ---------------------------------------------------------------------------
LOGON_REJECTION = ("INDENTIFICATION NOT RECOGNIZED BY SYSTEM"
                   "\n--CONNECTION TERMINATED--")
# sic: the film's own on-screen misspelling, reproduced deliberately
# (fidelity audit 2026-08-03, real-wopr#161).
BACKDOOR_GREETING = "GREETINGS PROFESSOR FALKEN."
LOGON_PROMPT = "LOGON:"
HELP_NOT_AVAILABLE = "HELP NOT AVAILABLE"
HELP_GAMES_DEFINITION = ("'GAMES' REFERS TO MODELS, SIMULATIONS AND GAMES\n"
                         "WHICH HAVE TACTICAL AND STRATEGIC APPLICATIONS.")
CHESS_CODA = "HOW ABOUT A NICE GAME OF CHESS?"
NOWIN_RESULT = "A STRANGE GAME. THE ONLY WINNING MOVE IS NOT TO PLAY."
NOWIN_VERDICT = "A STRANGE GAME.\nTHE ONLY WINNING MOVE IS\nNOT TO PLAY."
NOT_IMPLEMENTED = "NOT AVAILABLE."
CORE_TIMEOUT_TEXT = "WOPR CORE UNRESPONSIVE. REQUEST TERMINATED."
CORE_BUSY_TEXT = "ALL WOPR PROCESSORS COMMITTED. STAND BY."
ACCESS_CODE_PROMPT = "ACCESS CODE:"
IMPROPER_REQUEST = "       ** IMPROPER REQUEST **"
NO_GAME_IN_PROGRESS = "NO GAME IN PROGRESS."
JOSHUA_CAPPED = "SESSION RESOURCES EXHAUSTED. SHALL WE PLAY A GAME?"

UNRECOGNIZED_DIRECTIVE = "UNRECOGNIZED DIRECTIVE"
# The answer to CEASE RANDOM FUNCTION at the NORAD console: you cannot stop it.
CHANGES_LOCKED_OUT = "         CHANGES LOCKED OUT"
CEASE_RANDOM_FUNCTION = "CEASE RANDOM FUNCTION"
CLEARANCE_DENIED = "CLEARANCE DENIED"
NO_ACTIVE_TRACKS = "NO ACTIVE TRACKS"
NO_EVENTS_LOGGED = "NO EVENTS LOGGED"

LOGON_LOCK_LIMIT = 3
#: How many event-log lines the console reads back. The console asks for the
#: number itself (`RECENT <n>`); this is the ceiling the host will honour.
JOURNAL_LIMIT = 10

#: The one line of the executive's STATE block the host reads:
#: ``MODE <mode> <program|-> <PENDING|-> <BACKDOOR|->``. Everything below it is
#: the program's own business. PACK.md states the same relationship for a
#: mount's CALL payload — for a mount the host is acting as the program's own
#: I/O — and the host needs exactly these four things: the mode, to know
#: whether a reconnecting terminal is still at the front door and must be
#: re-greeted; the attached program, to name it; the pending flag, to redact an
#: access code out of the event log *before* it is written; and the backdoor
#: flag, because the moment it flips is the moment the session is
#: authenticated and Joshua's history has to be seeded with the greeting he
#: just gave (or he repeats it on his first reply).
_MODE_BY_NAME = {"FRONT-DOOR": FRONT_DOOR, "JOSHUA": JOSHUA,
                 "GAME": GAME, "NORAD-OPS": NORAD_OPS}


@dataclass(frozen=True)
class _Header:
    """The host-visible first line of the executive's STATE block."""
    mode: str
    program: str
    pending: bool
    backdoor: bool


@dataclass(frozen=True)
class GameSeen:
    """What a game said about itself in this turn, for the host's own use:
    which game, the verb it was run with (MOVE or QUERY), its FEED block
    (the telemetry the instruments read, never printed), its status, and
    whose row it is (in a room, the session that started the war)."""
    game_id: str
    verb: str
    feed: str
    status: str
    row_session: str


@dataclass
class RouteResult:
    text: str
    route: str  # core | bridge | joshua
    detail: dict[str, Any] = field(default_factory=dict)
    # What the executive is asking, if anything: one more line after `text`,
    # with the cursor left after it (LOGON:). None when it asked nothing — the
    # host never invents one, and there are no mode tags (the film shows none).
    prompt: str | None = None
    # The answer to that prompt must not be shown as it is typed.
    noecho: bool = False
    # UP, or DROP: the executive hung up (a refused logon), and the host
    # closes the line once `text` has been said.
    line: str = "UP"
    # The executive's FEED block: what the instruments watching this session
    # should show while `text` plays (scenefeed.py). Never printed.
    feed: str = ""
    # The last game this turn moved or read back, if any (warclock.py arms
    # the war's clock from it; the wall is sent its frame from it).
    seen: GameSeen | None = None


class ExecutiveUnavailable(RuntimeError):
    """The executive is not there, or did not answer in the protocol.

    Raised rather than papered over: a bridge that quietly fell back to
    deciding routing in Python would be a second, undocumented executive with
    its own behaviour, and nobody would find out until the two disagreed. A
    missing or unparseable executive is a deployment fault and should read
    like one.

    Note what this is NOT: a saturated pool or a slow spawn. Those are
    ordinary and transient, they were answered in character before the
    executive existed, and they are answered in character below.
    """


class _ExecutiveBusy(Exception):
    """Transient: no slot, or no answer in time. Carries what to say."""

    def __init__(self, text: str, reason: str):
        super().__init__(reason)
        self.text = text
        self.reason = reason


class Router:
    # Words that always mean the monitor, in every mode but the front door.
    # The executive is what enforces this now; the set is kept here because
    # the suites assert against it — most usefully test_monitor's check that
    # no game in the pack declares an input syntax colliding with one.
    RESERVED = frozenset({"LIST GAMES", "HELP GAMES", "NEW", "QUIT", "STATUS",
                          "HELP", "LOGON"})

    def __init__(self, runner: CoreRunner, store: Store, engines: dict[str, Joshua],
                 catalog: dict[str, Game], joshua_session_cap: int = 50,
                 locks: "RoomLocks | None" = None,
                 operators: dict[str, Operator] | None = None,
                 default_engine: str = "",
                 executive_dir: Path | None = None,
                 meter=None,
                 visits: Visits | None = None):
        self.runner = runner
        self.store = store
        # Every dialogue processor this exchange can serve, by name. One Joshua,
        # several reconstructions of him — a session picks which one answers it
        # (?joshua=), and JOSHUA_ENGINE only decides what it gets if it doesn't.
        if not engines:
            raise ValueError("Router needs at least one Joshua engine")
        self.engines = engines
        self.default_engine = default_engine or next(iter(engines))
        if self.default_engine not in engines:
            raise ValueError(f"default engine {self.default_engine!r} is not in the registry")
        # session_id -> engine name. Scratch, like the executive's STATE and
        # _joshua_history: a restart already loses the conversation this would
        # belong to.
        self._engine_choice: dict[str, str] = {}
        self.catalog = catalog
        self.joshua_session_cap = joshua_session_cap
        self.locks = locks or RoomLocks()
        self._joshua_counts: dict[str, int] = {}
        self._joshua_history: dict[str, list[dict]] = {}
        # session_id -> the Lisp Joshua's record of the call: the lines of the
        # MEMORY block his last reply carried, stored as he printed them and
        # handed back with his next turn. Never read here (joshua/README.md).
        # It goes with the line (`take_memory`), or beside a war left behind
        # (callback.py `WarsLeft`), never further.
        self._joshua_memory: dict[str, list[str]] = {}
        # The lines whose record Joshua himself wrote (a reply's block), as
        # opposed to one they were handed when they came up: only that is
        # worth keeping for the next line of the visit (main.py).
        self._recorded: set[str] = set()
        self._authenticated: set[str] = set()
        # What each line's visit has seen that Joshua learns from (visit.py):
        # tic-tac-toe played, the sweep's counts. main.py binds the lines to
        # their visits; a line it never bound is a visit of its own.
        self.visits = visits if visits is not None else Visits()
        self.operators = operators or {}
        # The executive's COMMAREA, per session, stored verbatim. The host is
        # the executive's monitor: it keeps the block and hands it back, and
        # reads only the header line (see _MODE_BY_NAME above).
        self._state: dict[str, str] = {}
        # session_id -> (the session whose war it is, its room): the war the
        # machine is playing behind this line (`playing_behind`).
        self._behind: dict[str, tuple[str, str | None]] = {}
        #: Is anything moving this war now (room, the session whose war it
        #: is): a terminal's clock, or the clock playing it on after a hang-up
        #: (warclock.py, set by main.py). A war hung up on in the real world
        #: is not moved: it is held where it was left, and Joshua is told so.
        self.war_moving: Callable[[str | None, str], bool] | None = None
        #: The DEFCON an operator reads (main.py): the war's, while the
        #: room's wall follows one, else the session's own. The console's
        #: status line and its SITREP both read it. Raises CoreBusy,
        #: CoreTimeout or CoreError when the war cannot be read just now.
        self.operator_defcon: Callable[[Session], Awaitable[int]] | None = None

        # The pack lays the executive out like every other program:
        # <pack>/wopr/harness/bin/wopr. Two places are worth looking, in this
        # order: beside the games the runner was pointed at (a real pack), and
        # beside this module (which ships inside the pack too, at
        # <pack>/emulator/node/app/). The second is what makes a test that
        # builds a synthetic games/ directory still find the real executive.
        self._exec = SystemRunner(
            SystemRunnerConfig(systems_dir=executive_dir or _find_executive_root(runner),
                               timeout_s=5.0))
        # Every run of the executive is a step of the cabinet's lamps
        # (machinestatus.py).
        self._exec.meter = meter

    # -- what the host is allowed to know -------------------------------------

    def attachment(self, session_id: str) -> Attachment:
        """What this session is connected to. New sessions are at the front door.

        Read off the executive's STATE header, not decided here.
        """
        head = self._header(session_id)
        return Attachment(mode=head.mode, program=head.program)

    def _header(self, session_id: str) -> _Header:
        state = self._state.get(session_id)
        if not state:
            return _Header(FRONT_DOOR, "", False, False)
        parts = state.split("\n", 1)[0].split()
        if len(parts) < 5 or parts[0] != "MODE":
            return _Header(FRONT_DOOR, "", False, False)
        return _Header(mode=_MODE_BY_NAME.get(parts[1], FRONT_DOOR),
                       program="" if parts[2] == "-" else parts[2],
                       pending=parts[3] == "PENDING",
                       backdoor=parts[4] == "BACKDOOR")

    def select_engine(self, session_id: str, name: str) -> None:
        """Bind a session to one dialogue processor for its whole life.

        Raises KeyError for a processor this exchange cannot serve. The caller
        turns that into a 400 rather than quietly substituting another: someone
        comparing two reconstructions and silently handed the wrong one would
        draw a wrong conclusion from it.
        """
        if name not in self.engines:
            raise KeyError(name)
        self._engine_choice[session_id] = name

    def engine_name(self, session_id: str) -> str:
        return self._engine_choice.get(session_id, self.default_engine)

    def _engine_for(self, session_id: str) -> Joshua:
        return self.engines[self.engine_name(session_id)]

    def is_authenticated(self, session_id: str) -> bool:
        """True once the session has opened the JOSHUA backdoor.

        Nothing in production consults this any more: the greeting is decided
        by `attachment(session_id).mode == FRONT_DOOR` instead, because that is
        the question being asked. Left in place for a later phase that may
        still want a pure backdoor check."""
        return session_id in self._authenticated

    async def open_backdoor(self, session_id: str) -> str:
        """Put the session behind the front door, as Joshua, and give back the
        turn he answers with.

        The door the word JOSHUA opens, taken as a whole — so it is opened the
        way anyone else opens it, by handing the executive that word and
        letting it decide. A caller that printed BACKDOOR_GREETING without
        going through here would greet as Joshua and then answer as a locked
        door, because the attachment is what routes the NEXT line.

        Two of the callers are the film's own backdoor word typed at a
        terminal. The third is a `trunk-caller` session — the machine end of a
        call THIS host placed. That end has no visitor to type anything: the
        machine dialled out, so the machine speaks first, and what it has to
        say is the same greeting it gives David.
        """
        return await self._dispatch(session_id, "JOSHUA")

    async def connect(self, session_id: str) -> RouteResult:
        """The line has just come up: let the executive speak first.

        It asks a terminal at the front door to identify itself (LOGON:) and
        says nothing to a session already past the door, so a comms resync
        does not re-greet a conversation in progress. That used to be decided
        here, from the attachment; it is the executive's screen, so it is the
        executive's decision.
        """
        turn = _Turn(self, session_id)
        return await turn.run(None, command="CONNECT")

    # -- a turn ---------------------------------------------------------------

    async def handle(self, session_id: str, text: str) -> RouteResult:
        raw = text.strip()
        logged = "[REDACTED]" if self._header(session_id).pending else raw
        await self.store.log_event(session_id, "input", "user", {"text": logged})
        result = await self._dispatch(session_id, raw)
        await self.store.log_event(session_id, "route", "system",
                                   {"input": logged, "route": result.route, **result.detail})
        return result

    async def _dispatch(self, session_id: str, raw: str) -> RouteResult:
        turn = _Turn(self, session_id)
        return await turn.run(raw)

    async def tick(self, session_id: str) -> RouteResult:
        """The war's clock (warclock.py): one engine tick of the war this
        terminal is attached to, nothing typed. The executive decides
        whether there is a war to move and what goes on the screen
        (TICK in wopr/clock.f); a tick with nothing to move comes
        back empty. Logged by the game's status changes, not per tick, as
        the room hub logs its own."""
        turn = _Turn(self, session_id, ticking=True)
        return await turn.run(None, command="TICK")

    async def play_on(self, war_session: str, room: str | None,
                      game_ids: frozenset[str]) -> GameSeen | None:
        """One engine tick of a war nobody's terminal is on (warclock.py):
        its line hung up with the strike away, and the machine plays on.
        There is no terminal to answer, so no executive is asked; the row is
        moved under the room lock, exactly as a terminal's tick moves it.
        None when there is no such war left to move. A core that is busy or
        slow raises, and the clock counts a tick missed."""
        async with self.locks.lock(room_key(room)):
            row = await self._active_game(war_session, room)
            if row is None or row.game_id not in game_ids:
                return None
            game = self.catalog.get(row.game_id)
            resp = await self.runner.run(
                row.game_id, "MOVE", row.state, None,
                timeout_s=game.timeout_s if game else None,
                interp_dir=self._pinned_dir(game, row))
            await self.store.upsert_game(GameState(
                session_id=row.session_id, game_id=row.game_id, state=resp.state,
                status=resp.status, turn=row.turn + 1, interpretation=row.interpretation))
        if resp.status != row.status:         # logged as a terminal's ticks are
            await self.store.log_event(row.session_id, "core", "wopr",
                                       {"game": row.game_id, "status": resp.status,
                                        "move": None})
        return GameSeen(row.game_id, "MOVE", resp.feed, resp.status, row.session_id)

    # -- the game behind a line ------------------------------------------------

    def playing_behind(self, session_id: str, war_session: str,
                       room: str | None, memory: list[str] | None = None) -> None:
        """This line is one the machine is still playing a war behind: the
        call Joshua placed after it was hung up on, or the seat that hung up
        dialling in again. Joshua is told how that war stands with every
        line said to him here (`_Turn._game_line`). The record of the call
        that left the war, kept beside it, is his record on this line too:
        it is the same visit."""
        self._behind[session_id] = (war_session, room)
        if memory is not None:
            self._joshua_memory[session_id] = list(memory)

    def resume_memory(self, session_id: str, memory: list[str] | None) -> None:
        """This line is on a visit that kept a record of the call (visit.py):
        it starts with that record, unless it has one already (a war left
        behind gave it one, `playing_behind`, and that one wins)."""
        if memory is not None and session_id not in self._joshua_memory:
            self._joshua_memory[session_id] = list(memory)

    def recorded_here(self, session_id: str) -> bool:
        """Did Joshua write this line's record on it (a reply with a block),
        rather than only being handed one when the line came up?"""
        return session_id in self._recorded

    async def close_war_left(self, session_id: str, room: str | None) -> None:
        """After the lesson a war hung up on is not played on: the machine
        has nothing left to learn from it, and no goal to ring back about.
        Its row is quit, so neither the clock nor the hub moves it."""
        async with self.locks.lock(room_key(room)):
            row = await self._active_game(session_id, room)
            if row is None or row.game_id != "gtw" or row.status != "PLAYING":
                return
            row.status = "QUIT"
            await self.store.upsert_game(row)
        await self.store.log_event(session_id, "core", "system",
                                   {"game": "gtw", "status": "QUIT"})

    def take_memory(self, session_id: str) -> list[str] | None:
        """The line has gone: its record of the call, which is kept no longer
        here. The caller keeps it beside a war left behind, or drops it."""
        self._recorded.discard(session_id)
        return self._joshua_memory.pop(session_id, None)

    # -- gathering the facts --------------------------------------------------

    async def _facts(self, session_id: str) -> str:
        """What the executive cannot know for itself, every turn.

        Not seeded once and cached in STATE: every one of these is durable,
        shared with other surfaces, and mutable behind the executive's back —
        DEFCON has an HTTP endpoint, the room hub advances a game on its own
        ticks. A cached copy would mean deciding from a stale one, which is the
        bug class the room locks exist to prevent.
        """
        session = await self.store.get_session(session_id)
        room = session.room_code if session else None
        lines = [
            f"SURFACE {session.surface if session else '-'}",
            f"ROOM {room or '-'}",
            f"DEFCON {session.defcon if session else 5}",
            f"CLEARANCE {await self.store.get_clearance_level(session.user_id if session else None)}",
        ]
        row = await self._active_game(session_id, room)
        if row is not None:
            lines.append(f"GAMEROW {row.game_id} {row.status} {row.turn} {row.interpretation}")
        else:
            # The last game, finished. `_active_game` only reports a PLAYING
            # row, so a war the hub ran to NO-WIN while this terminal was
            # attached to it simply disappears out of the facts, and the
            # executive cannot tell that from a row that was never there:
            # the player's next line got NO GAME IN PROGRESS. and no verdict
            # at all (real-wopr#209). Roomless sessions too: a watching wall
            # makes the hub tick their war under GLOBAL_ROOM_KEY, which is
            # what `make play` does with /bigboard/ open (real-wopr#276).
            # The executive speaks the verdict only for the game it is still
            # on, so a war this terminal's own line ended is not ended twice.
            if room is not None:
                ended = await self.store.get_latest_game(None, room, playing_only=False)
            else:
                ended = await self.store.get_active_game(session_id, playing_only=False)
            if ended is not None:
                lines.append(f"ENDEDROW {ended.game_id} {ended.status}")
        lines += catalog_fact_lines(self.catalog)
        # Tic-tac-toe was played on this visit: the executive plays it first
        # at the end of a war only when it was not (wopr/resume.f).
        lines += self.visits.played_facts(session_id)
        # The link to the live systems, once NORAD has pulled it: a war
        # begun while it is cut says so, and the ending is not played again.
        lines += self.visits.link_facts(session_id)
        return "\n".join(lines)

    async def _session_room(self, session_id: str) -> str | None:
        session = await self.store.get_session(session_id)
        return session.room_code if session else None

    async def _active_game(self, session_id: str, room: str | None) -> GameState | None:
        if room is not None:
            return await self.store.get_latest_game(None, room)
        return await self.store.get_active_game(session_id)

    @staticmethod
    def _pinned_dir(game_meta: Game | None, row: GameState) -> str | None:
        """The runner subdirectory for this row's pinned interpretation.

        Raises KeyError when the pin names a reconstruction the catalog no
        longer has — refused loudly upstream, never run under the wrong binary
        (§8: STATE is not portable across interpretations).
        """
        if game_meta is None:
            return None
        return interpretation_dir(game_meta, row.interpretation)


class _Turn:
    """One user line, from the executive's first spawn to its last word.

    Holds the per-turn scratch the executor needs and the room lock once it has
    been taken, so a two-call move is one atomic exchange against the row.
    """

    def __init__(self, router: Router, session_id: str, ticking: bool = False) -> None:
        self.r = router
        self.sid = session_id
        self.ticking = ticking
        self.seen: GameSeen | None = None
        self.room: str | None = None
        self._lock_cm = None
        self.route = "bridge"
        self.detail: dict[str, Any] = {}
        self._detail_final = False
        # Games this turn started: the ending's tic-tac-toe, played by nobody
        # in the turn it starts (wopr/resume.f).
        self._started: set[str] = set()

    def _set_detail(self, detail: dict[str, Any], final: bool = False) -> None:
        """What this turn reports about itself.

        Locked once Joshua has asked for a game: the router this replaces
        returned only `{"start_game": ...}` for that turn and discarded
        whatever starting the game had to say about itself, so a later
        assignment here must not quietly start reporting it.
        """
        if self._detail_final:
            return
        self.detail = detail
        self._detail_final = final

    async def run(self, raw: str | None, command: str = "INPUT") -> RouteResult:
        self.room = await self.r._session_room(self.sid)
        facts = await self.r._facts(self.sid)
        was_backdoor = self.r._header(self.sid).backdoor

        try:
            return await self._loop(raw, facts, was_backdoor, command)
        except _ExecutiveBusy as exc:
            # The machine could not get to its own executive. Said in
            # character, the way a busy core has always been said, and the
            # COMMAREA is left exactly as it was — the next line the terminal
            # sends abandons the continuation this turn never finished.
            # Spaced the way the executive spaces its own answers (a line
            # skipped before, one after), since this one never reached it.
            await self.r.store.log_event(self.sid, "error", "system",
                                         {"executive": exc.reason})
            return RouteResult(text=f"\n{exc.text}\n\n", route="bridge",
                               detail={"error": exc.reason})
        finally:
            await self._unlock()

    async def _loop(self, raw: str | None, facts: str, was_backdoor: bool,
                    command: str = "INPUT") -> RouteResult:
        """Spawn, and keep spawning for as long as it asks for something."""
        reply: Reply | None = None
        for _ in range(MAX_CALL_DEPTH + 1):
            resp = await self._spawn(raw if reply is None else None, facts, reply,
                                     command)
            self.r._state[self.sid] = resp.state
            if resp.call is None:
                # The turn's last FEED: an ending carries the sweep the
                # visit counts for Joshua (visit.py).
                self.r.visits.saw_feed(self.sid, resp.feed)
                if self.r._header(self.sid).backdoor and not was_backdoor:
                    # The backdoor is the executive's decision; the host learns
                    # of it from the header, and has to, because the session
                    # becomes authenticated by it and Joshua's history needs
                    # the greeting he just gave — joshua.py reads
                    # `last_assistant` and would otherwise repeat it.
                    self.r._authenticated.add(self.sid)
                    self.r._joshua_history.setdefault(self.sid, []).append(
                        {"role": "assistant", "content": BACKDOOR_GREETING})
                    self._set_detail({"backdoor": True})
                return RouteResult(text=resp.display, route=self.route,
                                   detail=self.detail, prompt=resp.prompt,
                                   noecho=resp.noecho, line=resp.line,
                                   feed=resp.feed,
                                   seen=self.seen)
            reply = await self._execute(resp.call.peer, resp.call.payload)
        raise ExecutiveUnavailable(
            f"executive chained more than {MAX_CALL_DEPTH} calls in one turn")

    async def _spawn(self, user_input: str | None, facts: str,
                     reply: Reply | None, command: str = "INPUT"):
        try:
            return await self.r._exec.run("wopr", command, self.r._state.get(self.sid),
                                          user_input, reply=reply, facts=facts)
        except SystemBusy as exc:
            raise _ExecutiveBusy(CORE_BUSY_TEXT, f"busy: {exc}") from exc
        except SystemTimeout as exc:
            raise _ExecutiveBusy(CORE_TIMEOUT_TEXT, f"timeout: {exc}") from exc
        except SystemFault as exc:
            raise ExecutiveUnavailable(f"executive did not answer: {exc}") from exc

    # -- the room lock --------------------------------------------------------

    async def _lock(self) -> None:
        """Serialize with the room's hub ticks, from the first game CALL of the
        turn to the end of it.

        Held across the whole turn rather than per call: a move is the human's
        call and then W.O.P.R.'s own, and a tick landing between them would
        move a row out from under the second one.
        """
        if self._lock_cm is not None:
            return
        self._lock_cm = self.r.locks.lock(room_key(self.room))
        await self._lock_cm.__aenter__()

    async def _unlock(self) -> None:
        if self._lock_cm is None:
            return
        cm, self._lock_cm = self._lock_cm, None
        await cm.__aexit__(None, None, None)

    # -- executing what the executive asked for -------------------------------

    async def _execute(self, peer: str, payload: str) -> Reply:
        lines = payload.split("\n")
        verb = lines[0].split(" ", 1)[0] if lines else ""
        arg = lines[0][len(verb):].strip() if lines else ""
        if peer == "joshua":
            return await self._joshua(arg)
        if peer == "roster":
            return await self._roster(verb, arg)
        if peer == "norad":
            return await self._norad(payload.strip())
        return await self._game(peer, verb, arg)

    # -- the games ------------------------------------------------------------

    async def _game(self, game_id: str, verb: str, arg: str) -> Reply:
        await self._lock()
        if verb == "NEW":
            return await self._game_new(game_id, arg)
        if verb == "QUIT":
            return await self._game_quit(game_id)
        row = await self.r._active_game(self.sid, self.room)
        if row is None or row.game_id != game_id:
            # The row vanished or changed under us (a hub tick, another
            # surface). The executive detaches rather than move a game it is
            # not on, and no core ran, so the turn stays the monitor's.
            return _ok(game_id, ["GONE"])
        if verb == "QUERY":
            return await self._game_query(row)
        return await self._game_move(row, arg or None)

    async def _game_new(self, game_id: str, pin: str) -> Reply:
        game = self.r.catalog.get(game_id)
        if game is None:                      # the executive checked; belt and braces
            return _fail(game_id, ["FAULT", f"unknown game {game_id}"])
        try:
            idir = interpretation_dir(game, pin)
        except KeyError:
            self.route = "core"
            return _fail(game_id, ["INTERP", pin])

        if self.room is not None:
            existing = await self.r.store.get_latest_game(game_id, self.room)
            if existing is not None:
                # The room's game was started under its own pin; attaching must
                # run THAT reconstruction — its STATE is not portable.
                try:
                    existing_dir = interpretation_dir(game, existing.interpretation)
                except KeyError:
                    self.route = "core"
                    return _fail(game_id, ["INTERP", existing.interpretation])
                resp = await self._core(game_id, "QUERY", existing.state, None,
                                        game.timeout_s, existing_dir)
                if isinstance(resp, Reply):
                    self.route = "core"
                    return resp
                self._set_detail({"game": game_id, "attached": True})
                return _ok(game_id, ["EXISTING", f"STATUS {resp.status}"]
                           + _display(resp.display))

        resp = await self._core(game_id, "NEW", None, None, game.timeout_s, idir)
        if isinstance(resp, Reply):
            self.route = "core"
            return resp
        await self.r.store.upsert_game(GameState(
            session_id=self.sid, game_id=game_id, state=resp.state, status=resp.status,
            turn=0, interpretation=pin))
        if game_id == "gtw":
            # Begun now: cut off from the live systems if the link is cut.
            self.r.visits.war_begun(self.sid)
        await self.r.store.log_event(self.sid, "core", "wopr",
                                     {"game": game_id, "event": "NEW"})
        self._started.add(game_id)
        self._set_detail({"game": game_id})
        return _ok(game_id, ["STARTED", f"STATUS {resp.status}"] + _display(resp.display))

    async def _game_move(self, row: GameState, move: str | None) -> Reply:
        self.route = "core"
        game = self.r.catalog.get(row.game_id)
        try:
            idir = self.r._pinned_dir(game, row)
        except KeyError:
            return _fail(row.game_id, ["INTERP", row.interpretation])
        resp = await self._core(row.game_id, "MOVE", row.state, move,
                                game.timeout_s if game else None, idir)
        if isinstance(resp, Reply):
            if row.game_id in self._started and row.session_id == self.sid:
                # The game this turn started could not be played: the
                # executive ends the war as it was (WAREND). Left PLAYING, it
                # would be the room's game, and the room's next ending would
                # find it there and skip tic-tac-toe.
                row.status = "QUIT"
                await self.r.store.upsert_game(row)
            return resp
        await self.r.store.upsert_game(GameState(
            session_id=row.session_id, game_id=row.game_id, state=resp.state,
            status=resp.status, turn=row.turn + 1, interpretation=row.interpretation))
        self.r.visits.saw_game(self.sid, row.game_id, resp.status, resp.feed)
        self._see(GameSeen(row.game_id, "MOVE", resp.feed, resp.status, row.session_id))
        if not self.ticking or resp.status != row.status:
            await self.r.store.log_event(self.sid, "core", "wopr",
                                         {"game": row.game_id, "status": resp.status,
                                          "move": move})
        self._set_detail({"game": row.game_id, "status": resp.status})
        payload = ["MOVED", f"STATUS {resp.status}"]
        if resp.result:
            payload.append(f"RESULT {resp.result}")
        # The game's FEED rides along: the executive times the ending's wall
        # events from it (its AT lines) and ignores the rest.
        feed = resp.feed.split("\n") if resp.feed else []
        if feed:
            feed = [f"FEED {len(feed)}", *feed]
        return _ok(row.game_id, payload + _display(resp.display) + feed)

    def _see(self, seen: GameSeen) -> None:
        """What this turn saw. A war that ended with no winner chains the
        tic-tac-toe played by nobody in the same turn (wopr/resume.f): the
        war's frame is still the one the wall and the war's clock are owed,
        so a later game in the turn does not replace a war."""
        if self.seen is None or self.seen.game_id != "gtw" or seen.game_id == "gtw":
            self.seen = seen

    async def _game_query(self, row: GameState) -> Reply:
        """Re-read a game's display without moving it — what a bare Enter gets,
        since MOVE with no INPUT is an invalid move to the core, not a peek."""
        self.route = "core"
        game = self.r.catalog.get(row.game_id)
        try:
            idir = self.r._pinned_dir(game, row)
        except KeyError:
            return _fail(row.game_id, ["INTERP", row.interpretation])
        resp = await self._core(row.game_id, "QUERY", row.state, None,
                                game.timeout_s if game else None, idir)
        if isinstance(resp, Reply):
            return resp
        self._see(GameSeen(row.game_id, "QUERY", resp.feed, row.status, row.session_id))
        self._set_detail({"game": row.game_id, "status": row.status})
        return _ok(row.game_id, ["QUERIED", f"STATUS {row.status}"]
                   + _display(resp.display))

    async def _game_quit(self, game_id: str) -> Reply:
        """End the room's game. Re-read inside the lock so we quit the freshest
        state, not the snapshot FACTS was built from — otherwise a concurrent
        tick's upsert could be clobbered by a stale copy, or a game that already
        ended could be resurrected back to PLAYING-then-QUIT."""
        fresh = await self.r._active_game(self.sid, self.room)
        if fresh is None:
            return _ok(game_id, ["NONE"])
        fresh.status = "QUIT"
        await self.r.store.upsert_game(fresh)
        self._set_detail({"game": fresh.game_id, "status": "QUIT"})
        return _ok(game_id, ["DONE", fresh.game_id])

    async def _core(self, game_id: str, command: str, state: str | None,
                    move: str | None, timeout_s: float | None,
                    idir: str | None):
        """Run one core turn, or return the REPLY that says why it could not.

        A subsystem being down was an ordinary Tuesday in 1983, so every
        failure comes back as a well-formed answer the executive knows how to
        speak about, never as an exception through the turn.
        """
        try:
            return await self.r.runner.run(game_id, command, state, move,
                                           timeout_s=timeout_s, interp_dir=idir)
        except CoreTimeout:
            await self.r.store.log_event(self.sid, "error", "system",
                                         {"game": game_id, "error": "timeout"})
            self._set_detail({"error": "timeout"})
            return _timeout(game_id)
        except CoreBusy:
            self._set_detail({"error": "busy"})
            return _fail(game_id, ["BUSY"])
        except CoreError as exc:
            # Logged before the answer is decided, and with what the game
            # actually said: the user-facing line changes below, the diagnostic
            # must not.
            await self.r.store.log_event(self.sid, "error", "wopr",
                                         {"game": game_id, "error": str(exc)})
            # Two very different things arrive as CoreError. A game that parsed
            # the frame and *declared* STATUS ERROR has rejected the line — a
            # judgement, and the film's answer to it is IMPROPER REQUEST.
            # Anything else (no frame at all, or a binary that died) is a
            # genuine fault; dressing that up in film flavour would hide it.
            if exc.response is not None and exc.response.status == "ERROR":
                self._set_detail({"error": str(exc), "refused": True})
                return _fail(game_id, ["REFUSED", exc.response.result or ""])
            self._set_detail({"error": str(exc)})
            return _fail(game_id, ["FAULT", str(exc)])

    # -- the dialogue processor ----------------------------------------------

    async def _joshua(self, text: str) -> Reply:
        self.route = "joshua"
        count = self.r._joshua_counts.get(self.sid, 0)
        if count >= self.r.joshua_session_cap:
            # The session budget is the host's to keep, not the executive's:
            # it is a cost ceiling on an outside service, it is configured
            # here, and the executive would have to be told the number every
            # turn to enforce it. So the CALL is refused in kind — an answer
            # the executive prints like any other.
            self._set_detail({"capped": True}, final=True)
            return _ok("joshua", ["START -", "SEEKS -"] + _display(JOSHUA_CAPPED))
        self.r._joshua_counts[self.sid] = count + 1
        history = self.r._joshua_history.setdefault(self.sid, [])
        engine = self.r._engine_for(self.sid)
        told = await self._game_line(engine)
        framed = history + [told] if told else history
        if getattr(engine, "keeps_memory", False):
            # What the visit has seen, after the G line: lines nobody said,
            # for the engine that keeps the record, and never kept here.
            framed = framed + [{"role": STATS_ROLE, "content": line}
                               for line in self.r.visits.s_lines(self.sid)]
            link = self.r.visits.link_of(self.sid)
            if link:
                framed = framed + [{"role": LINK_ROLE, "content": link}]
            memory = self.r._joshua_memory.get(self.sid)
            reply = await engine.chat(self.sid, framed, text, memory=memory)
            if reply.memory is not None:
                # His reply's record replaces the one he was given. A reply
                # with none (the fallback spoke for him) leaves it as it was.
                self.r._joshua_memory[self.sid] = list(reply.memory)
                self.r._recorded.add(self.sid)
        else:
            reply = await engine.chat(self.sid, framed, text)
        history.append({"role": "user", "content": text})
        history.append({"role": "assistant", "content": reply.text})
        del history[:-20]  # bound the context (and the token bill, D5)

        await self.r.store.log_event(self.sid, "joshua", "joshua",
                                     {"input": text, "reply": reply.text,
                                      "start_game": reply.start_game_id,
                                      "seeks": reply.seeks})
        detail: dict[str, Any] = {}
        if reply.act:
            # Which act the F.D.P. chose, when the binary was launched
            # --debug-act (real-wopr#262). Absent from every ordinary run and
            # from every other engine; the dry run is its only reader.
            detail["act"] = reply.act
        if reply.start_game_id:
            detail["start_game"] = reply.start_game_id
            self._set_detail(detail, final=True)
        elif detail:
            self._set_detail(detail)
        # Joshua ASKS for the attach; the executive decides whether to honour
        # it. What comes back here is a request, not an instruction.
        return _ok("joshua", [f"START {reply.start_game_id or '-'}",
                              f"SEEKS {reply.seeks or '-'}"] + _display(reply.text))

    async def _game_line(self, engine: Any) -> dict | None:
        """The one war Joshua is told of on this turn, the newest on the line.

        This line's own war, once it is over, for the engine that keeps the
        record of the call (`keeps_memory`): the executive plays the ending,
        and none of its lines reach Joshua's history, so this is how he learns
        the war ended. Never while it is still on this terminal (PLAYING, or
        HELD): told that, he would talk as if the visitor had hung up on it.
        Only the war this seat started: in a room the latest war may be
        another seat's. And a line with a war of its own is not told of an
        older war behind it, since the Lisp closes the open war its record
        holds, which is this one.

        Otherwise the war behind the line (`_game_behind`). Any other engine
        is told only of that, as before the record: the Claude engine's note
        for a G line says the caller hung up on the war, which is untrue of
        the visitor's own."""
        if not getattr(engine, "keeps_memory", False):
            return await self._game_behind()
        own = await self.r.store.get_active_game(self.sid, playing_only=False)
        if own is not None and own.game_id == "gtw":
            if own.status == "PLAYING":
                return None
            return await self._war_line(own, self.room, self.sid)
        return await self._game_behind()

    async def _game_behind(self) -> dict | None:
        """How the war behind this line stands now, as Joshua is told it: one
        more line of the history block, written by the host and never kept
        (`G <game> <status> <defcon> <clock>` on the wire, joshua/README.md).
        None when this line has no war behind it, or the core cannot be
        asked just now."""
        war = self.r._behind.get(self.sid)
        if war is None:
            return None
        war_session, room = war
        if room is not None:
            row = await self.r.store.get_latest_game("gtw", room, playing_only=False)
        else:
            row = await self.r.store.get_active_game(war_session, playing_only=False)
        if row is None or row.game_id != "gtw":
            return None
        return await self._war_line(row, room, war_session)

    async def _war_line(self, row: GameState, room: str | None,
                        war_session: str) -> dict | None:
        """A war as Joshua is told it. A war still PLAYING that nothing is
        moving is said to be HELD. The same reading of the war the console's
        TRACKS gets (`_radar`): the row through its own core, nothing
        written. None when the core cannot be asked just now."""
        game = self.r.catalog.get("gtw")
        try:
            resp = await self.r.runner.run(
                "gtw", "QUERY", row.state, None,
                timeout_s=game.timeout_s if game else None,
                interp_dir=self.r._pinned_dir(game, row))
        except (CoreBusy, CoreTimeout, CoreError, KeyError):
            return None
        feed = display_to_feed(resp.feed, row.status)
        status = row.status
        if (status == "PLAYING" and self.r.war_moving is not None
                and not self.r.war_moving(room, war_session)):
            # Not over, and nothing is playing it: it waits where it was left.
            status = "HELD"
        return {"role": GAME_ROLE,
                "content": f"gtw {status} {feed['defcon']} {feed['clock']}"}

    # -- the roster -----------------------------------------------------------

    async def _roster(self, verb: str, arg: str) -> Reply:
        """Is this callsign real, and is this its access code.

        The two questions that cannot be answered from FACTS: a roster in
        every frame is a roster in every log, and an access code even more so.
        So the executive asks, and only ever learns yes or no.
        """
        if verb == "HAS":
            known = arg in self.r.operators
            self._set_detail({"logon": "pending"} if known else {})
            return _ok("roster", ["YES" if known else "NO"])
        callsign, _, code = arg.partition(" ")
        op = self.r.operators.get(callsign)
        if op is None or code.strip() != op.code:
            self._set_detail({"logon": "failed"})
            return _ok("roster", ["REJECT"])
        await self.r.store.set_operator(self.sid, callsign, op.level)
        self._set_detail({"logon": "accepted", "callsign": callsign})
        return _ok("roster", ["ACCEPT", str(op.level)])

    # -- the operator console -------------------------------------------------

    async def _norad(self, line: str) -> Reply:
        """The NORAD operator console — `norad/main.f`, run here.

        Joshua is not present at the console, and neither is any decision:
        the program decides what SITREP says, whether CEASE RANDOM FUNCTION
        is locked out, whether an operator's clearance reaches the DEFCON
        they asked for. This host gathers the console's facts, spawns it,
        and answers the three things it asks for by CALL.
        """
        facts = await self._console_facts()
        state: str | None = None
        reply: Reply | None = None
        user_input: str | None = line
        for _ in range(MAX_CALL_DEPTH + 1):
            try:
                resp = await self.r._exec.run("norad", "INPUT", state, user_input,
                                              reply=reply, facts=facts)
            except SystemTimeout as exc:
                await self.r.store.log_event(self.sid, "error", "system",
                                             {"console": f"timeout: {exc}"})
                self._set_detail({"error": "timeout"})
                return _timeout("norad")
            except (SystemBusy, SystemFault) as exc:
                await self.r.store.log_event(self.sid, "error", "system",
                                             {"console": str(exc)})
                self._set_detail({"error": str(exc)})
                return _fail("norad", ["FAULT", str(exc)])
            state = resp.state
            if resp.call is None:
                return _ok("norad", _display(resp.display))
            reply = await self._console_service(resp.call.peer, resp.call.payload)
            user_input = None
        return _fail("norad", ["FAULT", "console chained too many calls"])

    async def _console_facts(self) -> str:
        """What the console cannot know for itself, every turn: who is logged
        on and at what clearance, DEFCON (the wall's, as the status line
        reads it), the conference, the link, and the
        room's game row — the same row TRACKS, SITREP and the executive read."""
        session = await self.r.store.get_session(self.sid)
        level = await self.r.store.get_clearance_level(
            session.user_id if session else None)
        defcon = session.defcon if session else 5
        if session is not None and self.r.operator_defcon is not None:
            try:
                defcon = await self.r.operator_defcon(session)
            except (CoreBusy, CoreTimeout, CoreError):
                pass        # the war cannot be read just now: the session's own
        lines = [
            f"CALLSIGN {session.user_id if session else 'UNKNOWN'}",
            f"CLEARANCE {level}",
            f"DEFCON {defcon}",
            f"ROOM {(session.room_code if session else None) or '-'}",
            f"LINK {session.link_profile if session else 'UNKNOWN'}",
        ]
        row = await self.r._active_game(self.sid, self.room)
        if row is not None and not (row.game_id == "gtw" and self.r.visits.cut_off(
                self.room, row.session_id)):
            # A war cut off from the live systems is not NORAD's to see:
            # no tracks, nothing for CEASE RANDOM FUNCTION to lock.
            lines.append(f"GAMEROW {row.game_id} {row.status} {row.turn} {row.interpretation}")
        lines += self.r.visits.link_facts(self.sid)
        return "\n".join(lines)

    async def _console_service(self, peer: str, payload: str) -> Reply:
        verb, _, arg = payload.strip().partition(" ")
        if peer == "radar":
            return await self._radar()
        if peer == "journal":
            return await self._journal(min(int(arg or JOURNAL_LIMIT), JOURNAL_LIMIT))
        if peer == "defcon":
            return await self._defcon(int(arg))
        if peer == "livesys":
            # RECONNECT, the launch code checked by the console: this room's
            # link, and only this room's (visit.py).
            answer = self.r.visits.restore(self.room)
            self._set_detail({"livesys": answer})
            return _ok("livesys", [answer])
        return _fail(peer, ["FAULT", f"the console asked for {peer!r}, which the host does not serve"])

    async def _radar(self) -> Reply:
        """The war's picture: the room's GTW row, read through its own core
        under the room lock, and handed over as the feed the Big Board
        renders — as card images. The console formats the table."""
        active = await self.r._active_game(self.sid, self.room)
        if active is None or active.game_id != "gtw":
            return _ok("radar", ["NONE"])
        game = self.r.catalog.get("gtw")
        await self._lock()
        resp = await self._core("gtw", "QUERY", active.state, None,
                                game.timeout_s if game else None, None)
        if isinstance(resp, Reply):
            # The console gets the same in-character lines a player would;
            # it says them itself, from the same failure shapes.
            return resp
        feed = display_to_feed(resp.feed, active.status)
        self._set_detail({"game": "gtw"})
        return _ok("radar", _feed_cards(feed))

    async def _journal(self, limit: int) -> Reply:
        rows = await self.r.store.get_recent_events(self.sid, limit=limit)
        cards = []
        for r in rows:
            payload = r.get("payload", {})
            summary = ""
            # A precedence order, so "origin" goes at the END rather than in
            # some tidier-looking spot: the machine-call provenance payload has
            # no other key today, and appending guarantees that a future
            # payload carrying both `origin` and, say, `route` still summarises
            # by `route` — no existing row's rendering changes as a side effect
            # of teaching EVENTS one more word (#78). `event` is the
            # exchange-registered row, the other exchange-wide row a console
            # can now read (#88); appended for the same reason.
            for key in ("text", "route", "defcon", "game", "system", "origin", "event"):
                if key in payload:
                    summary = f"{key} {payload[key]}"
                    break
            cards.append(f"EVENT {r['kind']} {r['actor']} {summary}".rstrip())
        return _ok("journal", cards)

    async def _defcon(self, level: int) -> Reply:
        """The console has already checked the operator's clearance; the
        host's part is the store."""
        await self.r.store.set_defcon(self.sid, level)
        self._set_detail({"defcon": level})
        return _ok("defcon", [f"SET {level}"])


# ---------------------------------------------------------------------------
# REPLY construction. The payload's shape is the two programs' business, not
# the wire's — SYSTEM/1 counts the lines and carries them.
# ---------------------------------------------------------------------------

def _find_executive_root(runner: CoreRunner) -> Path:
    """Where `wopr/harness/bin/wopr` lives, when nobody said.

    Production says: `Settings.executive_dir` (`BRIDGE_EXECUTIVE_DIR`) is
    passed in from `main.py`. This is for everyone else — a test that builds a
    synthetic `games/` directory should still find the real executive rather
    than have to know where it is.
    """
    bin_dir = getattr(getattr(runner, "cfg", None), "bin_dir", None)
    candidates = []
    if bin_dir is not None:
        candidates.append(Path(bin_dir).parent)
    candidates.append(Path(__file__).resolve().parents[3])
    for root in candidates:
        if (root / "wopr" / "harness" / "bin" / "wopr").exists():
            return root
    return candidates[0]


def _display(text: str) -> list[str]:
    lines = text.split("\n") if text else []
    return [f"DISPLAY {len(lines)}"] + lines


def _ok(peer: str, payload: list[str]) -> Reply:
    return Reply(peer=peer, status="OK", payload="\n".join(payload))


def _fail(peer: str, payload: list[str]) -> Reply:
    return Reply(peer=peer, status="FAIL", payload="\n".join(payload))


def _timeout(peer: str) -> Reply:
    return Reply(peer=peer, status="TIMEOUT", payload="")


def _feed_cards(feed: dict[str, Any]) -> list[str]:
    """The GTW feed as the console reads it: one card per fact, per track,
    per target, per event. Positions are `x y`; progress is the feed's own
    number, which the console shows to two places."""
    cards = [f"CLOCK {feed['clock']}", f"DEFCON {feed['defcon']}"]
    for t in feed.get("aircraft") or []:
        cards.append(f"AC {t['id']} {t['side']} {t['from'][0]} {t['from'][1]} "
                     f"{t['to'][0]} {t['to'][1]} {t['progress']}")
    for t in feed.get("ships") or []:
        cards.append(f"SHIP {t['id']} {t['side']} {t['from'][0]} {t['from'][1]} "
                     f"{t['to'][0]} {t['to'][1]} {t['progress']}")
    for m in feed.get("missiles") or []:
        cards.append(f"MSL {m['from'][0]} {m['from'][1]} {m['to'][0]} {m['to'][1]} "
                     f"{m['progress']}")
    for t in feed.get("targetStates") or []:
        cards.append(f"TARGET {t['name']} {t['status']}")
    for line in feed.get("events") or []:
        cards.append(f"EVENT {line}")
    return cards
