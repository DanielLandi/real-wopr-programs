"""Destination tests: what each route actually does once the monitor has
chosen it. Mode and attachment behaviour lives in test_monitor.py.

Joshua is stubbed throughout — the scripted engine IS a deterministic stub."""

import asyncio
from pathlib import Path

import pytest

from app.screen import said
from app.attachment import NORAD_OPS
from app.games import load_catalog, list_games_text
from app.joshua import ScriptedJoshua
from app.rooms import RoomLocks, room_key
from app.router import (Router, LOGON_REJECTION, HELP_GAMES_DEFINITION,
                        CORE_BUSY_TEXT, CORE_TIMEOUT_TEXT)
from app.runner import CoreBusy, CoreRunner, CoreTimeout, RunnerConfig
from app.store import MemoryStore

REPO = Path(__file__).resolve().parent.parent.parent.parent
REAL_BIN = REPO / "games"
GAMES_DIR = REPO / "games"

needs_core = pytest.mark.skipif(
    not (REAL_BIN / "tictactoe" / "core" / "harness" / "bin" / "tictactoe").exists(),
    reason="core not built (run tools/import-programs.sh)",
)


def make_router(store: MemoryStore, locks: RoomLocks | None = None,
                operators=None) -> Router:
    catalog = load_catalog(GAMES_DIR)
    runner = CoreRunner(RunnerConfig(bin_dir=REAL_BIN))
    joshua = ScriptedJoshua({g.id: g.title for g in catalog.values() if g.status == "implemented"})
    return Router(runner, store, {"scripted": joshua}, catalog, locks=locks, operators=operators)


class ContentionSignalingLock(asyncio.Lock):
    """asyncio.Lock whose public `contended` event fires when a second
    acquirer starts waiting — lets tests synchronize on "task X is parked on
    the room lock" without peeking at the private Lock._waiters (#44)."""

    def __init__(self) -> None:
        super().__init__()
        self.contended = asyncio.Event()

    async def acquire(self) -> bool:
        if self.locked():
            self.contended.set()
        return await super().acquire()


class SignalingRoomLocks(RoomLocks):
    """RoomLocks handing out ContentionSignalingLocks; same public surface."""

    def __init__(self) -> None:
        super().__init__()
        self._signal_locks: dict[str, ContentionSignalingLock] = {}

    def lock(self, key: str) -> ContentionSignalingLock:
        return self._signal_locks.setdefault(key, ContentionSignalingLock())


async def new_session(store: MemoryStore) -> str:
    s = await store.create_session("home-terminal", "dialup-300", None)
    return s.id


@pytest.fixture
def router_with_memory_store() -> tuple[Router, MemoryStore]:
    store = MemoryStore()
    return make_router(store), store


async def logon_as_joshua(router: Router, sid: str) -> None:
    r = await router.handle(sid, "JOSHUA")
    assert said(r.text) == "GREETINGS PROFESSOR FALKEN."
    assert r.detail.get("backdoor") is True


def test_commands_are_rejected_until_joshua_backdoor():
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)

        r = await router.handle(sid, "NEW GTW")
        assert r.route == "bridge"
        assert said(r.text) == LOGON_REJECTION
        assert (await store.get_active_game(sid)) is None

        r = await router.handle(sid, "LET'S PLAY TIC-TAC-TOE")
        assert r.route == "bridge"
        assert said(r.text) == LOGON_REJECTION
        assert (await store.get_active_game(sid)) is None

        await logon_as_joshua(router, sid)
        r = await router.handle(sid, "LIST GAMES")
        assert "GLOBAL THERMONUCLEAR WAR" in r.text

    asyncio.run(flow())


def test_list_games_is_bridge_handled_and_film_ordered():
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        r = await router.handle(sid, "LIST GAMES")
        assert r.route == "bridge"
        lines = said(r.text).splitlines()
        assert lines[0] == "FALKEN'S MAZE"
        assert lines[-1] == "GLOBAL THERMONUCLEAR WAR"
        # the film's list holds GTW off on its own, after a blank line
        assert lines[-2] == ""

    asyncio.run(flow())


def test_tictactoe_is_unlisted_but_still_startable():
    """The film's scrolling list does not recite TIC-TAC-TOE — David types it
    himself in the finale (#40). Unlisted is not unplayable."""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)

        r = await router.handle(sid, "LIST GAMES")
        assert "TIC-TAC-TOE" not in r.text
        # the rest of the recitation is untouched
        assert "FALKEN'S MAZE" in r.text
        assert "THEATERWIDE BIOTOXIC AND CHEMICAL WARFARE" in r.text

        # naming the slot directly still opens its door...
        r = await router.handle(sid, "LIST TIC-TAC-TOE")
        assert r.route == "bridge"
        assert said(r.text).splitlines()[0] == "TIC-TAC-TOE"

        # ...and starting it still works
        r = await router.handle(sid, "NEW TICTACTOE")
        assert (await store.get_active_game(sid)) is not None

    asyncio.run(flow())


def test_is_authenticated_tracks_the_backdoor():
    """The WS layer greets a fresh line with LOGON:; after a comms resync it
    must NOT re-greet a session that already opened the backdoor (#54)."""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        assert router.is_authenticated(sid) is False
        await logon_as_joshua(router, sid)
        assert router.is_authenticated(sid) is True
        # A different session on the same router is still unauthenticated.
        other = await new_session(store)
        assert router.is_authenticated(other) is False

    asyncio.run(flow())


def test_logon_is_rejected_by_the_bridge():
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        r = await router.handle(sid, "LOGON")
        assert r.route == "bridge"
        assert said(r.text) == LOGON_REJECTION

    asyncio.run(flow())


def test_joshua_backdoor_and_film_beat_order():
    """The film's greeting chain, whole: GREETINGS -> HOW ARE YOU FEELING
    TODAY? -> EXCELLENT + the 6/23/73 account question -> YES THEY DO."""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        r = await router.handle(sid, "JOSHUA")
        assert said(r.text) == "GREETINGS PROFESSOR FALKEN."
        assert r.detail.get("backdoor") is True
        r = await router.handle(sid, "HELLO. ARE YOU STILL THERE?")
        assert "HOW ARE YOU FEELING TODAY?" in r.text
        r = await router.handle(sid, "I'M FINE. HOW ARE YOU?")
        assert said(r.text) == ("EXCELLENT.  IT'S BEEN A LONG TIME.  CAN YOU EXPLAIN\n"
                          "THE REMOVAL OF YOUR USER ACCOUNT NUMBER ON 6/23/73?")
        r = await router.handle(sid, "PEOPLE SOMETIMES MAKE MISTAKES.")
        assert said(r.text) == "YES THEY DO.  SHALL WE PLAY A GAME?"

    asyncio.run(flow())


@needs_core
def test_zero_players_plays_the_whole_ending_and_waits_for_the_professor():
    """One answer to `0`: every self-play game, the sweep, the greeting. The
    wire RESULT stays one sentence; the verdict comes after the professor
    answers, broken the way the film breaks it."""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        await router.handle(sid, "NEW TICTACTOE")
        last = await router.handle(sid, "0")          # 0 players = self-play
        assert store.games[sid].status == "NO-WIN"
        assert last.text.count("\f") > 100          # boards, pages: animated
        assert "CASPIAN DEFENCE" in last.text and "WINNER:  NONE" in last.text
        assert said(last.text).endswith("GREETINGS PROFESSOR FALKEN")
        # The instruments are told what is up when (scenefeed.py).
        assert last.feed.startswith("AT 0 TTT .........")
        assert "VERDICT" in last.feed and "GREETING" in last.feed
        closing = await router.handle(sid, "Hello")
        assert said(closing.text) == ("A STRANGE GAME.\n"
                                      "THE ONLY WINNING MOVE IS\n"
                                      "NOT TO PLAY.\n\n"
                                      "HOW ABOUT A NICE GAME OF CHESS?")
        assert closing.feed == "AT 1 HELLO"     # never what was typed

    asyncio.run(flow())


def test_asking_after_falken_reads_out_the_dod_dossier():
    """The film's pension-file gag: Robert Hume, Goose Island, Oregon."""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        r = await router.handle(sid, "IS FALKEN DEAD?")
        assert r.route == "joshua"
        assert said(r.text) == ("DOD PENSION FILES INDICATE CURRENT MAILING AS:\n"
                          "DR. ROBERT HUME (A.K.A. STEPHEN W. FALKEN)\n"
                          "5 TALL CEDAR ROAD\n"
                          "GOOSE ISLAND, OREGON 97014")
        assert len(said(r.text).splitlines()) == 4
        assert max(len(line) for line in said(r.text).splitlines()) <= 60

    asyncio.run(flow())


@needs_core
def test_the_account_question_yields_to_an_explicit_game_request():
    """The chain never traps a player: asking for a game still starts one."""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await router.handle(sid, "JOSHUA")
        await router.handle(sid, "HELLO.")
        r = await router.handle(sid, "I'M FINE.")
        assert "6/23/73" in r.text
        await router.handle(sid, "LET'S PLAY TIC-TAC-TOE")
        assert (await store.get_active_game(sid)) is not None

    asyncio.run(flow())


def test_help_is_not_available_but_help_games_is_defined():
    """The film: HELP GAMES answers with a definition, on both sides of the door."""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        assert said((await router.handle(sid, "HELP")).text) == "HELP NOT AVAILABLE"
        assert said((await router.handle(sid, "HELP LOGON")).text) == "HELP NOT AVAILABLE"
        assert said((await router.handle(sid, "HELP GAMES")).text) == HELP_GAMES_DEFINITION
        assert "'GAMES' REFERS TO MODELS, SIMULATIONS AND GAMES" in HELP_GAMES_DEFINITION
        assert "WHICH HAVE TACTICAL AND STRATEGIC APPLICATIONS." in HELP_GAMES_DEFINITION
        await logon_as_joshua(router, sid)
        # Post-auth it stops aliasing LIST GAMES: a definition, not a catalog.
        r = await router.handle(sid, "HELP GAMES")
        assert said(r.text) == HELP_GAMES_DEFINITION
        assert "GLOBAL THERMONUCLEAR WAR" not in r.text
        assert "GLOBAL THERMONUCLEAR WAR" in (await router.handle(sid, "LIST GAMES")).text

    asyncio.run(flow())


def test_the_front_door_lists_and_defines_games_before_logon():
    """David reads the catalog and the definition before he is ever admitted."""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        r = await router.handle(sid, "LIST GAMES")
        assert r.route == "bridge"
        assert "FALKEN'S MAZE" in r.text and "GLOBAL THERMONUCLEAR WAR" in r.text
        assert said(r.text) == list_games_text(load_catalog(GAMES_DIR))
        assert router.is_authenticated(sid) is False
        assert said((await router.handle(sid, "HELP GAMES")).text) == HELP_GAMES_DEFINITION
        assert router.is_authenticated(sid) is False

    asyncio.run(flow())


def test_the_rejection_keeps_the_films_own_misspelling():
    """INDENTIFICATION (sic) is what the film's screen reads — 3 sources."""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        assert LOGON_REJECTION == ("INDENTIFICATION NOT RECOGNIZED BY SYSTEM"
                                   "\n--CONNECTION TERMINATED--")
        assert "IDENTIFICATION NOT RECOGNIZED" not in LOGON_REJECTION
        r = await router.handle(sid, "LOGON DAVID")
        assert "INDENTIFICATION NOT RECOGNIZED BY SYSTEM" in r.text
        assert "--CONNECTION TERMINATED--" in r.text

    asyncio.run(flow())


@needs_core
def test_gtw_request_gets_chess_counteroffer_first():
    """fidelity-notes.md §1: WOULDN'T YOU PREFER A GOOD GAME OF CHESS?"""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        r = await router.handle(sid, "LET'S PLAY GLOBAL THERMONUCLEAR WAR")
        assert "GOOD GAME OF CHESS" in r.text
        assert (await store.get_active_game(sid)) is None
        r = await router.handle(sid, "LATER. LET'S PLAY GLOBAL THERMONUCLEAR WAR")
        assert "FINE." in r.text
        assert (await store.get_active_game(sid)) is not None

    asyncio.run(flow())


def test_placeholder_game_reports_not_implemented():
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        r = await router.handle(sid, "NEW bridge")
        assert r.route == "bridge"
        assert "NOT AVAILABLE." in r.text

    asyncio.run(flow())


def test_chat_routes_to_joshua():
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        assert said((await router.handle(sid, "HELLO ARE YOU JOSHUA")).text) == LOGON_REJECTION
        await logon_as_joshua(router, sid)
        r = await router.handle(sid, "HELLO ARE YOU JOSHUA")
        assert r.route == "joshua"
        assert "HOW ARE YOU FEELING TODAY?" in r.text
        # The route decision is logged (api-contract.md §6).
        kinds = [e["kind"] for e in store.events]
        assert kinds.count("route") == 3 and "joshua" in kinds

    asyncio.run(flow())


@needs_core
def test_digit_without_active_game_goes_to_joshua_not_core():
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        assert said((await router.handle(sid, "5")).text) == LOGON_REJECTION
        await logon_as_joshua(router, sid)
        r = await router.handle(sid, "5")
        assert r.route == "joshua"

    asyncio.run(flow())


@needs_core
def test_full_game_flow_move_routes_to_core_and_wopr_replies():
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        started = await router.handle(sid, "NEW tictactoe")
        assert started.route == "bridge"
        assert (await store.get_active_game(sid)) is not None
        assert "ONE OR TWO PLAYERS?" in started.text

        # The film's finale order: number of players, then side, then a cell.
        assert "X OR O?" in (await router.handle(sid, "1")).text
        await router.handle(sid, "X")

        r = await router.handle(sid, "5")
        assert r.route == "core"
        # WOPR played its own move inside the human's move — the game is
        # self-resolving now, so there is no second frame.
        game = store.games[sid]
        mode_line, board, turn_line = game.state.splitlines()
        assert mode_line == "MODE ONE-X"
        assert board.count("X") == 1 and board.count("O") == 1
        assert turn_line == "TURN X"
        assert game.status == "PLAYING"
        # Both marks on the big board: the X is a letter at its centre, the O
        # is drawn in strokes.
        assert r.text.count("X") == 1 and r.text.count("'-----'") == 1

    asyncio.run(flow())


@needs_core
def test_hearts_move_does_not_fire_inputless_follow_up():
    """Hearts resolves all four seats inside the human's MOVE and dies on an
    inputless follow-up. A self-resolving game must never get the "WOPR plays
    its own side" follow-up call (the T1 convention) — the player must see the
    trick DISPLAY, not ERROR: INPUT REQUIRED."""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        await router.handle(sid, "NEW hearts")
        # SOUTH holds the deterministic fresh deal starting 6C; the opening
        # trick (2C 3C 7C) forces a club, so 6C is the legal opening play.
        r = await router.handle(sid, "6C")
        assert r.route == "core"
        assert "ERROR: INPUT REQUIRED" not in r.text
        assert "YOUR PLAY?" in r.text
        game = await store.get_active_game(sid)
        assert game is not None and game.status == "PLAYING"

    asyncio.run(flow())


@needs_core
def test_gin_rummy_move_does_not_fire_inputless_follow_up():
    """Gin-rummy is self-resolving (players=1); DEAL leaves it PLAYING but an
    inputless follow-up MOVE dies with INPUT REQUIRED."""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        started = await router.handle(sid, "NEW gin-rummy")
        assert "TYPE DEAL" in started.text
        r = await router.handle(sid, "DEAL")
        assert r.route == "core"
        assert "ERROR: INPUT REQUIRED" not in r.text
        assert "DRAW OR TAKE" in r.text
        game = await store.get_active_game(sid)
        assert game is not None and game.status == "PLAYING"

    asyncio.run(flow())


@needs_core
def test_poker_move_does_not_fire_inputless_follow_up():
    """Poker is self-resolving (players=1); DEAL leaves it PLAYING but an
    inputless follow-up MOVE dies with INPUT REQUIRED."""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        started = await router.handle(sid, "NEW poker")
        assert "TYPE DEAL" in started.text
        r = await router.handle(sid, "DEAL")
        assert r.route == "core"
        assert "ERROR: INPUT REQUIRED" not in r.text
        assert "BET OR CHECK?" in r.text
        game = await store.get_active_game(sid)
        assert game is not None and game.status == "PLAYING"

    asyncio.run(flow())


@needs_core
def test_black_jack_waits_for_the_player_after_each_line():
    """In Black Jack an inputless MOVE plays the player's hand for them, so
    the executive must not follow the visitor's line with one (#220). DEAL
    shows the hand and HIT OR STAND?, and nothing else happens until the
    visitor answers; HIT and STAND do what was typed and do not deal the
    next hand."""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        started = await router.handle(sid, "Black Jack")
        assert "TYPE DEAL TO BEGIN" in started.text

        r = await router.handle(sid, "DEAL")
        assert r.route == "core"
        assert "PLAYER: 7C 7H (14)" in r.text
        assert r.text.count("HAND 1") == 1
        assert r.text.rstrip().endswith("HIT OR STAND?")
        assert "BUST" not in r.text and "YOU LOSE" not in r.text

        # The deterministic deck gives this hit an eight: a bust, and the
        # hand is over. The next hand waits for the visitor's DEAL.
        r = await router.handle(sid, "HIT")
        assert "PLAYER: 7C 7H 8C (22)" in r.text
        assert "BUST. YOU LOSE 10" in r.text
        assert "HAND 2" not in r.text

        r = await router.handle(sid, "DEAL")
        assert "PLAYER: JD 4S (14)" in r.text
        assert r.text.rstrip().endswith("HIT OR STAND?")

        r = await router.handle(sid, "STAND")
        assert "DEALER: 9H 9D (18)" in r.text
        assert "YOU LOSE 10" in r.text
        assert "HAND 3" not in r.text
        game = await store.get_active_game(sid)
        assert game is not None and game.status == "PLAYING"

    asyncio.run(flow())


@needs_core
def test_falkens_maze_takes_one_step_per_direction_typed():
    """In Falken's Maze an inputless MOVE walks a step for the player, so the
    executive must not follow the visitor's direction with one (#220)."""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        r = await router.handle(sid, "Falken's Maze")
        assert "YOU ARE IN THE ENTRANCE HALL. EXITS: EAST." in r.text

        r = await router.handle(sid, "E")
        assert r.text.count("YOU WALK EAST.") == 1
        assert "YOU ARE IN A NARROW CORRIDOR." in r.text
        assert "COLD CHAMBER" not in r.text

        # A wall stops the visitor where they stand.
        r = await router.handle(sid, "S")
        assert "A WALL BLOCKS YOUR WAY SOUTH." in r.text
        assert "YOU WALK" not in r.text
        assert "YOU ARE IN A NARROW CORRIDOR." in r.text

    asyncio.run(flow())


@needs_core
def test_natural_language_starts_game_via_joshua_intent():
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        r = await router.handle(sid, "LET'S PLAY TIC-TAC-TOE")
        assert r.route == "joshua"
        assert (await store.get_active_game(sid)) is not None

    asyncio.run(flow())


@needs_core
def test_quit_terminates_the_active_game():
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        await router.handle(sid, "NEW tictactoe")
        r = await router.handle(sid, "QUIT")
        assert "TERMINATED" in r.text
        assert (await store.get_active_game(sid)) is None

    asyncio.run(flow())


@needs_core
def test_room_terminals_share_one_game(router_with_memory_store):
    """Terminal B's digit move applies to the tictactoe game terminal A started,
    once B has joined it with NEW — the join gesture the rooms design already
    specifies ("typing NEW GTW when the room already has a running simulation
    joins it")."""
    router, store = router_with_memory_store

    async def flow():
        room = await store.create_room("AAAAAA")
        sa = await store.create_session("home-terminal", "dialup-300", None, room.code)
        sb = await store.create_session("norad-terminal", "leased-9600", None, room.code)
        await router.handle(sa.id, "JOSHUA")
        await router.handle(sb.id, "JOSHUA")
        await router.handle(sa.id, "NEW tictactoe")
        joined = await router.handle(sb.id, "NEW tictactoe")
        assert joined.detail.get("attached") is True
        # A answers the game's opening questions; B then plays a cell into it.
        await router.handle(sa.id, "1")
        await router.handle(sa.id, "X")
        before = await store.get_latest_game("tictactoe", room.code)
        moved = await router.handle(sb.id, "5")
        assert moved.route == "core"
        after = await store.get_latest_game("tictactoe", room.code)
        assert after.turn > before.turn
        assert after.session_id == sa.id  # ownership stays with the creator

    asyncio.run(flow())


@needs_core
def test_room_terminals_share_one_game_no_longer_without_joining(router_with_memory_store):
    """Deliberate change: a terminal in the room that never joined is still
    attached to Joshua, so its move-shaped line is Joshua's, not the game's.
    Routing is by attachment now, never by inspecting the line (E1/E2) — the
    move pattern that used to claim this line for the room's game is gone."""
    router, store = router_with_memory_store

    async def flow():
        room = await store.create_room("AAAAAA")
        sa = await store.create_session("home-terminal", "dialup-300", None, room.code)
        sb = await store.create_session("norad-terminal", "leased-9600", None, room.code)
        await router.handle(sa.id, "JOSHUA")
        await router.handle(sb.id, "JOSHUA")
        await router.handle(sa.id, "NEW tictactoe")
        before = await store.get_latest_game("tictactoe", room.code)
        # Copied, not aliased: an unmoved MemoryStore hands back the very same
        # GameState object, and comparing it with itself would assert nothing.
        before_turn, before_state = before.turn, before.state
        stray = await router.handle(sb.id, "5")
        assert stray.route == "joshua"
        after = await store.get_latest_game("tictactoe", room.code)
        assert after.turn == before_turn  # A's game did not move
        assert after.state == before_state
        # STATE is MODE / board / TURN — still on the opening question.
        assert after.state.splitlines()[:2] == ["MODE ASK", "........."]

    asyncio.run(flow())


@needs_core
def test_new_attaches_to_rooms_running_game(router_with_memory_store):
    router, store = router_with_memory_store

    async def flow():
        room = await store.create_room("AAAAAA")
        sa = await store.create_session("home-terminal", "dialup-300", None, room.code)
        sb = await store.create_session("home-terminal", "dialup-300", None, room.code)
        await router.handle(sa.id, "JOSHUA")
        await router.handle(sb.id, "JOSHUA")
        await router.handle(sa.id, "NEW tictactoe")
        result = await router.handle(sb.id, "NEW tictactoe")
        assert "IN PROGRESS" in result.text
        games = [g for g in store.games.values()
                 if g.game_id == "tictactoe" and g.status == "PLAYING"]
        assert len(games) == 1

    asyncio.run(flow())


@needs_core
def test_roomless_sessions_stay_isolated(router_with_memory_store):
    router, store = router_with_memory_store

    async def flow():
        sa = await store.create_session("home-terminal", "dialup-300", None)
        sb = await store.create_session("home-terminal", "dialup-300", None)
        await router.handle(sa.id, "JOSHUA")
        await router.handle(sb.id, "JOSHUA")
        await router.handle(sa.id, "NEW tictactoe")
        result = await router.handle(sb.id, "STATUS")
        assert "IDLE" in result.text  # B has no game; A's is not shared

    asyncio.run(flow())


@needs_core
def test_move_does_not_resurrect_game_that_ended_while_lock_was_held():
    """If the room's game ends while a move is parked on the room lock, the
    move must NOT apply to the state it was queued against (which would upsert
    a finished game back to PLAYING)."""
    store = MemoryStore()
    router = make_router(store, locks=SignalingRoomLocks())

    async def flow():
        room = await store.create_room("AAAAAA")
        sa = await store.create_session("home-terminal", "dialup-300", None, room.code)
        sb = await store.create_session("norad-terminal", "leased-9600", None, room.code)
        await router.handle(sa.id, "JOSHUA")
        await router.handle(sb.id, "JOSHUA")
        await router.handle(sa.id, "NEW tictactoe")
        await router.handle(sb.id, "NEW tictactoe")  # B joins the room's game

        # Hold the room lock so B's move parks on it while we end the game
        # underneath it.
        lock = router.locks.lock(room_key(room.code))
        await lock.acquire()
        move_task = asyncio.create_task(router.handle(sb.id, "5"))
        # let the move reach the lock wait
        await asyncio.wait_for(lock.contended.wait(), 1.0)

        game = await store.get_latest_game("tictactoe", room.code)
        game.status = "QUIT"
        await store.upsert_game(game)
        lock.release()

        result = await move_task
        # Deliberate change: the line no longer falls through to Joshua when
        # there is no game to move. The terminal is attached, so the monitor
        # answers for the game that vanished and detaches it.
        assert result.route == "bridge"
        assert said(result.text) == "NO GAME IN PROGRESS."
        assert await store.get_latest_game(None, room.code) is None  # not resurrected
        assert store.games[sa.id].status == "QUIT"  # not flipped back to PLAYING
        assert store.games[sa.id].turn == 0         # and not advanced by the move

    asyncio.run(flow())


@needs_core
def test_quit_does_not_clobber_concurrent_tick_under_room_lock():
    """QUIT re-reads state inside the room lock: if a concurrent tick (e.g.
    the GTW hub, holding the lock) advances state/turn while QUIT's move is
    queued on the pre-lock snapshot, QUIT's upsert must not clobber that
    advance with its stale copy — only the status should flip to QUIT."""
    store = MemoryStore()
    router = make_router(store, locks=SignalingRoomLocks())

    async def flow():
        room = await store.create_room("AAAAAA")
        sa = await store.create_session("home-terminal", "dialup-300", None, room.code)
        await router.handle(sa.id, "JOSHUA")
        await router.handle(sa.id, "NEW tictactoe")

        # Hold the room lock so QUIT's pre-lock active-game snapshot goes
        # stale while a concurrent tick mutates state underneath it.
        lock = router.locks.lock(room_key(room.code))
        await lock.acquire()
        quit_task = asyncio.create_task(router.handle(sa.id, "QUIT"))
        # let the QUIT reach the lock wait
        await asyncio.wait_for(lock.contended.wait(), 1.0)

        game = await store.get_latest_game("tictactoe", room.code)
        game.state = "ADVANCED STATE"
        game.turn = 99
        await store.upsert_game(game)
        lock.release()

        result = await quit_task
        assert "TERMINATED" in result.text
        # QUIT'd games aren't PLAYING anymore, so read the raw record.
        final = store.games[sa.id]
        assert final.status == "QUIT"
        assert final.state == "ADVANCED STATE"  # tick's write wasn't clobbered
        assert final.turn == 99

    asyncio.run(flow())


@needs_core
def test_attach_query_core_failures_are_graceful():
    """The attach-path QUERY in _new_game must catch core failures like the
    sibling NEW call does — no exception may escape router.handle."""
    catalog = load_catalog(GAMES_DIR)

    class FailQueryRunner(CoreRunner):
        exc: Exception | None = None

        async def run(self, game_id, command, state=None, move=None, timeout_s=None,
                      interp_dir=None):
            if command == "QUERY" and self.exc is not None:
                raise self.exc
            return await super().run(game_id, command, state, move, timeout_s=timeout_s,
                                     interp_dir=interp_dir)

    for exc, expected in ((CoreBusy("core queue full"), CORE_BUSY_TEXT),
                          (CoreTimeout("queued too long"), CORE_TIMEOUT_TEXT)):
        store = MemoryStore()
        runner = FailQueryRunner(RunnerConfig(bin_dir=REAL_BIN))
        joshua = ScriptedJoshua({g.id: g.title for g in catalog.values()
                                 if g.status == "implemented"})
        router = Router(runner, store, {"scripted": joshua}, catalog)

        async def flow():
            room = await store.create_room("AAAAAA")
            sa = await store.create_session("home-terminal", "dialup-300", None, room.code)
            sb = await store.create_session("home-terminal", "dialup-300", None, room.code)
            await router.handle(sa.id, "JOSHUA")
            await router.handle(sb.id, "JOSHUA")
            await router.handle(sa.id, "NEW tictactoe")
            runner.exc = exc
            result = await router.handle(sb.id, "NEW tictactoe")
            assert expected in result.text

        asyncio.run(flow())


def test_new_game_core_busy_gets_in_world_line():
    """A busy core on NEW must answer with the same in-character line
    _core_move uses (CORE_BUSY_TEXT), not a bare ERROR: dump (#44)."""
    catalog = load_catalog(GAMES_DIR)

    class BusyRunner(CoreRunner):
        async def run(self, game_id, command, state=None, move=None, timeout_s=None,
                      interp_dir=None):
            raise CoreBusy("core queue full")

    store = MemoryStore()
    joshua = ScriptedJoshua({g.id: g.title for g in catalog.values()
                             if g.status == "implemented"})
    router = Router(BusyRunner(RunnerConfig(bin_dir=REAL_BIN)), store, {"scripted": joshua}, catalog)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        r = await router.handle(sid, "NEW tictactoe")
        assert said(r.text) == CORE_BUSY_TEXT
        assert r.detail.get("error") == "busy"

    asyncio.run(flow())


def test_joshua_session_cap_defers_in_world():
    store = MemoryStore()
    catalog = load_catalog(GAMES_DIR)
    runner = CoreRunner(RunnerConfig(bin_dir=REAL_BIN))
    joshua = ScriptedJoshua({})
    router = Router(runner, store, {"scripted": joshua}, catalog, joshua_session_cap=2)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        await router.handle(sid, "HELLO")
        await router.handle(sid, "HELLO")
        r = await router.handle(sid, "HELLO")
        assert r.detail.get("capped") is True
        assert "RESOURCES EXHAUSTED" in r.text

    asyncio.run(flow())


from app.operators import parse_roster
from app.router import ACCESS_CODE_PROMPT, LOGON_LOCK_LIMIT, UNRECOGNIZED_DIRECTIVE

ROSTER = parse_roster("NORAD-3:TIGERTEAM:3,NORAD-1:CRYSTALPALACE:1")


async def norad_session(store: MemoryStore, room: str | None = None) -> str:
    s = await store.create_session("norad-terminal", "leased-9600", None, room)
    return s.id


async def logon_as_operator(router, store, callsign="NORAD-3", code="TIGERTEAM",
                            room: str | None = None) -> str:
    sid = await norad_session(store, room)
    r = await router.handle(sid, f"LOGON {callsign}")
    assert (r.prompt, r.noecho) == (ACCESS_CODE_PROMPT, True)
    r = await router.handle(sid, code)
    assert said(r.text).startswith(f"CLEARANCE ACCEPTED - {callsign} LEVEL")
    return sid


def test_operator_logon_happy_path_stamps_session():
    store = MemoryStore()
    router = make_router(store, operators=ROSTER)

    async def flow():
        sid = await logon_as_operator(router, store)
        s = await store.get_session(sid)
        assert s.user_id == "NORAD-3"
        assert await store.get_clearance_level("NORAD-3") == 3

    asyncio.run(flow())


def test_operator_logon_wrong_code_rejects_and_three_strikes_locks():
    store = MemoryStore()
    router = make_router(store, operators=ROSTER)

    async def flow():
        sid = await norad_session(store)
        for _ in range(3):
            r = await router.handle(sid, "LOGON NORAD-3")
            assert (r.prompt, r.noecho) == (ACCESS_CODE_PROMPT, True)
            r = await router.handle(sid, "WRONGCODE")
            assert said(r.text) == LOGON_REJECTION
        # locked: even the right callsign is now rejected outright
        r = await router.handle(sid, "LOGON NORAD-3")
        assert said(r.text) == LOGON_REJECTION
        assert (await store.get_session(sid)).user_id is None

    asyncio.run(flow())


def test_operator_logon_unknown_callsign_and_home_terminal_unchanged():
    store = MemoryStore()
    router = make_router(store, operators=ROSTER)

    async def flow():
        sid = await norad_session(store)
        r = await router.handle(sid, "LOGON NOBODY")
        assert said(r.text) == LOGON_REJECTION
        # home terminal: known callsign still rejects (byte-identical today)
        home = await new_session(store)
        r = await router.handle(home, "LOGON NORAD-3")
        assert said(r.text) == LOGON_REJECTION
        r = await router.handle(home, "LOGON")
        assert said(r.text) == LOGON_REJECTION
        # backdoor untouched on both surfaces
        await logon_as_joshua(router, home)
        sid2 = await norad_session(store)
        r = await router.handle(sid2, "LOGON JOSHUA")
        assert said(r.text) == "GREETINGS PROFESSOR FALKEN."

    asyncio.run(flow())


def test_access_code_is_redacted_in_event_log():
    store = MemoryStore()
    router = make_router(store, operators=ROSTER)

    async def flow():
        await logon_as_operator(router, store)
        texts = [e["payload"].get("text", "") for e in store.events
                 if e["kind"] == "input"]
        assert "TIGERTEAM" not in texts
        assert "[REDACTED]" in texts
        # the code appears in NO event payload of any kind
        assert "TIGERTEAM" not in str(store.events)

    asyncio.run(flow())


def test_empty_roster_norad_logon_rejects_like_today():
    store = MemoryStore()
    router = make_router(store)  # no operators

    async def flow():
        sid = await norad_session(store)
        r = await router.handle(sid, "LOGON NORAD-3")
        assert said(r.text) == LOGON_REJECTION

    asyncio.run(flow())


def test_backdoor_during_pending_logon_clears_pending_state():
    store = MemoryStore()
    router = make_router(store, operators=ROSTER)

    async def flow():
        sid = await norad_session(store)
        r = await router.handle(sid, "LOGON NORAD-3")
        assert (r.prompt, r.noecho) == (ACCESS_CODE_PROMPT, True)
        r = await router.handle(sid, "JOSHUA")
        assert said(r.text) == "GREETINGS PROFESSOR FALKEN."
        # next command must NOT be swallowed as an access-code attempt
        r = await router.handle(sid, "LIST GAMES")
        assert "GLOBAL THERMONUCLEAR WAR" in r.text
        # and it must have been logged as itself, not [REDACTED]
        texts = [e["payload"].get("text", "") for e in store.events if e["kind"] == "input"]
        assert "LIST GAMES" in texts

    asyncio.run(flow())


def test_operator_console_joshua_abandons_pending_logon_without_a_strike():
    """The carve-out proven at the front door by
    test_backdoor_during_pending_logon_clears_pending_state must also hold
    from the console: LOGON is reserved and reaches _pending_logon from every
    mode now, so JOSHUA against a pending access-code prompt must abandon it
    there too, not spend one of the three strikes."""
    store = MemoryStore()
    router = make_router(store, operators=ROSTER)

    async def flow():
        sid = await logon_as_operator(router, store)  # NORAD_OPS, not front door
        r = await router.handle(sid, "LOGON NORAD-1")
        assert (r.prompt, r.noecho) == (ACCESS_CODE_PROMPT, True)
        r = await router.handle(sid, "JOSHUA")
        assert said(r.text) == "GREETINGS PROFESSOR FALKEN."

        # Two REAL wrong-code strikes. If the abandonment above had also
        # spent one, this would already be the third and the roster would
        # lock here; it must still take a genuine third failure.
        for _ in range(LOGON_LOCK_LIMIT - 1):
            r = await router.handle(sid, "LOGON NORAD-3")
            assert (r.prompt, r.noecho) == (ACCESS_CODE_PROMPT, True)
            r = await router.handle(sid, "WRONGCODE")
            assert said(r.text) == LOGON_REJECTION
        r = await router.handle(sid, "LOGON NORAD-3")
        assert (r.prompt, r.noecho) == (ACCESS_CODE_PROMPT, True)  # not yet locked

    asyncio.run(flow())


def test_operator_without_backdoor_can_list_games():
    # Narrowed from "…can_use_game_verbs": E11 took NEW off the operator
    # console, and LIST GAMES is the only game verb this test ever exercised.
    store = MemoryStore()
    router = make_router(store, operators=ROSTER)

    async def flow():
        sid = await logon_as_operator(router, store)
        r = await router.handle(sid, "LIST GAMES")
        assert r.route == "bridge"
        assert "GLOBAL THERMONUCLEAR WAR" in r.text

    asyncio.run(flow())


def test_sitrep_reports_defcon_sim_room_link():
    store = MemoryStore()
    router = make_router(store, operators=ROSTER)

    async def flow():
        sid = await logon_as_operator(router, store)
        r = await router.handle(sid, "SITREP")
        assert r.route == "bridge"
        lines = said(r.text).splitlines()
        assert lines[0] == "SITREP NORAD-3 LEVEL 3"
        assert lines[1] == "DEFCON 5"
        assert lines[2] == "SIMULATION: IDLE"
        assert lines[3] == "CONFERENCE: NONE"
        assert lines[4] == "LINK: LEASED-9600"

    asyncio.run(flow())


def test_set_defcon_clearance_boundary():
    store = MemoryStore()
    router = make_router(store, operators=ROSTER)

    async def flow():
        sid = await logon_as_operator(router, store)  # NORAD-3, level 3
        r = await router.handle(sid, "SET DEFCON 3")
        assert said(r.text) == "DEFCON 3 SET"
        assert (await store.get_session(sid)).defcon == 3
        r = await router.handle(sid, "SET DEFCON 2")   # below the floor
        assert said(r.text) == "CLEARANCE DENIED"
        assert (await store.get_session(sid)).defcon == 3
        top = await logon_as_operator(router, store, "NORAD-1", "CRYSTALPALACE")
        r = await router.handle(top, "SET DEFCON 1")
        assert said(r.text) == "DEFCON 1 SET"

    asyncio.run(flow())


def test_events_lists_recent_session_log_lines():
    store = MemoryStore()
    router = make_router(store, operators=ROSTER)

    async def flow():
        sid = await logon_as_operator(router, store)
        await router.handle(sid, "SITREP")
        r = await router.handle(sid, "EVENTS")
        assert r.route == "bridge"
        assert len(said(r.text).splitlines()) <= 10
        assert "INPUT" in r.text
        assert "TIGERTEAM" not in r.text  # redaction holds through EVENTS

    asyncio.run(flow())


def test_events_renders_the_machine_call_provenance_event():
    """The event that records WHO called was the one event an operator could
    not read: `origin` was not among the summary keys, so the row rendered
    with an empty summary column (#78 item 3)."""
    store = MemoryStore()
    router = make_router(store, operators=ROSTER)

    async def flow():
        sid = await logon_as_operator(router, store)
        # The shape main.py writes for an `ORIGIN world ... slot ...` control
        # frame — provenance for a machine that called in, logged against the
        # exchange, since the machine leg it arrives on has no operator (#88).
        # test_api pins the same row from the real writer.
        await store.log_event(None, "route", "system", {"origin": "world 1 slot PANAM"})
        r = await router.handle(sid, "EVENTS")
        assert "ROUTE   SYSTEM  ORIGIN WORLD 1 SLOT PANAM" in r.text

    asyncio.run(flow())


def test_events_renders_the_exchange_registered_event():
    """The other row the exchange keeps for itself. It was written with a key
    EVENTS did not know, so once exchange rows became readable (#88) it would
    have rendered with the blank summary #78 item 3 was about."""
    store = MemoryStore()
    router = make_router(store, operators=ROSTER)

    async def flow():
        sid = await logon_as_operator(router, store)
        # The shape main.py writes in POST /api/exchanges/register.
        await store.log_event(None, "route", "system",
                              {"event": "exchange-registered", "id": "sac-1"})
        r = await router.handle(sid, "EVENTS")
        assert "ROUTE   SYSTEM  EVENT EXCHANGE-REGISTERED" in r.text

    asyncio.run(flow())


def test_operator_tier_gating():
    store = MemoryStore()
    router = make_router(store, operators=ROSTER)

    async def flow():
        # pre-logon on norad: rejected
        sid = await norad_session(store)
        r = await router.handle(sid, "SITREP")
        assert said(r.text) == LOGON_REJECTION
        # backdoor-only home session: SITREP falls through to Joshua, not the tier
        home = await new_session(store)
        await logon_as_joshua(router, home)
        r = await router.handle(home, "SITREP")
        assert r.route == "joshua"
        # operator without backdoor: unknown input is terse, never Joshua
        op = await logon_as_operator(router, store)
        r = await router.handle(op, "WHAT IS THE MEANING OF LIFE")
        assert said(r.text) == UNRECOGNIZED_DIRECTIVE
        assert r.route == "bridge"

    asyncio.run(flow())


@needs_core
def test_falkens_maze_routes_moves_to_core():
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        r = await router.handle(sid, "NEW falkens-maze")
        assert "ENTRANCE HALL" in r.text
        # The seed-1983 maze opens EAST from the entrance; a walled direction
        # refuses in-game (never an error frame), then EAST walks.
        r = await router.handle(sid, "NORTH")
        assert r.route == "core"
        assert "A WALL BLOCKS YOUR WAY NORTH." in r.text
        r = await router.handle(sid, "EAST")
        assert r.route == "core"
        assert "YOU WALK EAST." in r.text
        assert (await store.get_active_game(sid)) is not None

    asyncio.run(flow())


def test_tracks_without_war_reports_no_active_tracks():
    store = MemoryStore()
    router = make_router(store, operators=ROSTER)

    async def flow():
        sid = await logon_as_operator(router, store)
        r = await router.handle(sid, "TRACKS")
        assert said(r.text) == "NO ACTIVE TRACKS"

    asyncio.run(flow())


@needs_core
def test_tracks_with_live_gtw_renders_table():
    """The film's arrangement: the war runs on someone else's terminal and the
    NORAD console watches it. The operator console never attaches to a game
    (spec E11), so the war it reads is the room's, not its own."""
    store = MemoryStore()
    router = make_router(store, operators=ROSTER)

    async def flow():
        room = await store.create_room("AAAAAA")
        player = await store.create_session("home-terminal", "dialup-300", None, room.code)
        await logon_as_joshua(router, player.id)
        r = await router.handle(player.id, "NEW GTW")
        assert "WHICH SIDE DO YOU WANT?" in r.text

        sid = await logon_as_operator(router, store, room=room.code)
        r = await router.handle(sid, "TRACKS")
        assert said(r.text).startswith("TACTICAL TRACKS  ZULU ")
        assert r.detail.get("game") == "gtw"
        # Watching cost the console nothing: it is still in NORAD ops, and its
        # own instruments still answer with the war running.
        assert router.attachment(sid).mode == NORAD_OPS
        assert said((await router.handle(sid, "SITREP")).text).splitlines()[2] == \
            "SIMULATION: GTW TURN 0"
        assert said((await router.handle(sid, "SET DEFCON 3")).text) == "DEFCON 3 SET"

    asyncio.run(flow())


# ---------------------------------------------------------------------------
# The visit (visit.py): what the line has seen, told to the executive as a
# fact and to the Lisp Joshua as lines nobody said.
# ---------------------------------------------------------------------------

from app.joshua import GAME_ROLE, LINK_ROLE, STATS_ROLE, JoshuaReply
from app.store import GameState
from app.systemwire import Call, SystemResponse
from app.wire import CoreResponse


def _ttt_feed(games: int) -> str:
    return "\n".join(f"AT {n * 30} TTT .........\nAT {n * 30 + 10} TTT XXOOOXXOX"
                     for n in range(games))


def _sweep_feed(rows: int, none: int) -> str:
    lines = []
    for row in range(1, rows + 1):
        lines.append(f"AT {1000 + row * 10} STRATEGY {row} U.S. FIRST STRIKE")
        if row <= none:
            lines.append(f"AT {1000 + row * 10 + 2} NONE {row}")
    return "\n".join(lines + [f"AT {1000 + rows * 10 + 50} VERDICT"])


class ScriptedCores:
    """A CoreRunner whose games answer what each test says: game id -> a
    status and a FEED for a MOVE. NEW comes back PLAYING."""

    def __init__(self, moves: dict[str, tuple[str, str]]):
        self.moves = moves

    async def run(self, game_id, command, state, move, timeout_s=None, interp_dir=None):
        status, feed = ("PLAYING", "") if command == "NEW" else self.moves[game_id]
        return CoreResponse(game_id=game_id, state=f"{game_id}-STATE", display="",
                            status=status, result=None, feed=feed)


class ScriptedExecutive:
    """The executive, as a script of CALLs and then its last word: the turn
    a war that ended with no winner chains into tic-tac-toe played by nobody
    (wopr/resume.f), so one turn moves the war and then tic-tac-toe."""

    def __init__(self, calls: list[tuple[str, str]], feed: str):
        self.calls, self.feed = calls, feed
        self.facts: list[str] = []

    async def run(self, program, command, state, user_input, reply=None, facts=None):
        if reply is None:
            self.facts.append(facts or "")
            self.left = list(self.calls)
        state = "MODE GAME tictactoe - -"
        if self.left:
            peer, payload = self.left.pop(0)
            return SystemResponse("wopr", state, "", "UP", call=Call(peer, payload))
        return SystemResponse("wopr", state, "WINNER: NONE", "UP", feed=self.feed)


def _visit_router(moves, calls, feed, engines=None):
    store = MemoryStore()
    router = Router(ScriptedCores(moves), store,
                    engines or {"scripted": ScriptedJoshua({})}, load_catalog(GAMES_DIR))
    router._exec = ScriptedExecutive(calls, feed)
    return router, store


def test_chained_ttt_keeps_war_seen():
    """The war's last frame still reaches the wall after the tic-tac-toe the
    same turn chains: the tic-tac-toe move does not replace the war's
    GameSeen. And the turn's last FEED is the sweep the visit counts."""
    router, store = _visit_router(
        {"gtw": ("NO-WIN", "ZULU 00:42  DEFCON 1"), "tictactoe": ("NO-WIN", _ttt_feed(3))},
        [("gtw", "MOVE 1"), ("tictactoe", "NEW core"), ("tictactoe", "MOVE 0")],
        _ttt_feed(3) + "\n" + _sweep_feed(4, 4))

    async def flow():
        sid = await new_session(store)
        await store.upsert_game(GameState(session_id=sid, game_id="gtw",
                                          state="gtw-STATE", status="PLAYING"))
        result = await router.handle(sid, "1")
        assert result.seen is not None
        assert (result.seen.game_id, result.seen.status) == ("gtw", "NO-WIN")
        assert result.seen.feed == "ZULU 00:42  DEFCON 1"
        assert store.games[sid].game_id == "tictactoe"     # it did play it
        assert router.visits.s_lines(sid) == ["tictactoe 3 0", "gtw 4 0"]

    asyncio.run(flow())


def test_a_tictactoe_move_alone_is_what_the_turn_saw():
    router, store = _visit_router(
        {"tictactoe": ("PLAYING", "AT 0 TTT X........")},
        [("tictactoe", "MOVE 5")], "")

    async def flow():
        sid = await new_session(store)
        await store.upsert_game(GameState(session_id=sid, game_id="tictactoe",
                                          state="s", status="PLAYING"))
        result = await router.handle(sid, "5")
        assert result.seen.game_id == "tictactoe"
        assert router.visits.s_lines(sid) == []          # still playing: not played

    asyncio.run(flow())


@pytest.mark.parametrize("status", ["DRAW", "NO-WIN"])
def test_played_fact_only_after_ttt(status):
    """No fact changes until tic-tac-toe was played on this visit; from then
    on every turn's FACTS carry `PLAYED tictactoe`."""
    router, store = _visit_router({"tictactoe": (status, _ttt_feed(1))},
                                  [("tictactoe", "MOVE 5")], "")

    async def flow():
        sid = await new_session(store)
        before = await router._facts(sid)
        assert "PLAYED" not in before
        await store.upsert_game(GameState(session_id=sid, game_id="tictactoe",
                                          state="s", status="PLAYING"))
        await router.handle(sid, "5")
        assert "PLAYED" not in router._exec.facts[-1]    # the turn it was played
        after = await router._facts(sid)
        assert after.split("\n")[-1] == "PLAYED tictactoe"
        assert [l for l in after.split("\n")[:-1] if not l.startswith("ENDEDROW ")] \
            == before.split("\n")                       # and nothing else changed
        assert router.visits.s_lines(sid) == ["tictactoe 1 0"]

    asyncio.run(flow())


@needs_core
def test_zero_players_is_tic_tac_toe_played_and_a_sweep_seen():
    """The film's path, through the real executive and core: `0` plays every
    self-play game and then the sweep, and the visit counts both."""
    store = MemoryStore()
    router = make_router(store)

    async def flow():
        sid = await new_session(store)
        await logon_as_joshua(router, sid)
        await router.handle(sid, "NEW TICTACTOE")
        assert "PLAYED" not in await router._facts(sid)
        await router.handle(sid, "0")
        # And the sweep is where NORAD pulls the link (stage 5).
        assert (await router._facts(sid)).endswith("\nPLAYED tictactoe\nLIVESYS CUT")
        ttt, gtw = router.visits.s_lines(sid)
        assert ttt.startswith("tictactoe ") and ttt.endswith(" 0") and ttt != "tictactoe 1 0"
        games, rows, winners = int(ttt.split()[1]), *map(int, gtw.split()[1:])
        assert games > 1 and gtw.startswith("gtw ") and rows > 1 and winners == 0

    asyncio.run(flow())


class KeepsRecord:
    """An engine that keeps the record, as the Lisp does, and says what
    history it was handed."""

    keeps_memory = True

    def __init__(self):
        self.calls: list[list[dict]] = []

    async def chat(self, session_id, history, user_text, memory=None):
        self.calls.append(list(history))
        return JoshuaReply(text="HELLO.", memory=None)


class KeepsNone:
    def __init__(self):
        self.calls: list[list[dict]] = []

    async def chat(self, session_id, history, user_text):
        self.calls.append(list(history))
        return JoshuaReply(text="HELLO.")


needs_the_war = pytest.mark.skipif(
    not (REAL_BIN / "gtw" / "harness" / "bin" / "gtw").exists(),
    reason="the war is not built (run tools/build.sh)")


@needs_the_war
def test_s_lines_sent_to_lisp_only():
    """Lines nobody said, closing the history after the G line: only for the
    engine that keeps the record, only once there is something to tell, and
    never kept in the spoken history."""
    async def flow():
        for engine in (KeepsRecord(), KeepsNone()):
            store = MemoryStore()
            router = Router(CoreRunner(RunnerConfig(bin_dir=REAL_BIN)), store,
                            {"e": engine}, load_catalog(GAMES_DIR))
            sid = await new_session(store)
            await router.handle(sid, "JOSHUA")
            await router.handle(sid, "HELLO")
            assert [m for m in engine.calls[-1] if m["role"] == STATS_ROLE] == []

            resp = await router.runner.run("gtw", "NEW", None, None)
            await store.upsert_game(GameState(session_id=sid, game_id="gtw",
                                              state=resp.state, status="NO-WIN"))
            router.visits.saw_game(sid, "tictactoe", "NO-WIN", _ttt_feed(16))
            router.visits.saw_feed(sid, _sweep_feed(157, 157))
            await router.handle(sid, "HELLO")
            roles = [m["role"] for m in engine.calls[-1]]
            told = [m["content"] for m in engine.calls[-1] if m["role"] == STATS_ROLE]
            if getattr(engine, "keeps_memory", False):
                # The sweep cut the link (stage 5): the L line closes the block.
                assert roles[-4:] == [GAME_ROLE, STATS_ROLE, STATS_ROLE, LINK_ROLE], roles
                assert told == ["tictactoe 16 0", "gtw 157 0"]
                assert engine.calls[-1][-1]["content"] == "CUT"
            else:
                assert told == []
                assert LINK_ROLE not in roles
            assert all(m["role"] in ("user", "assistant")
                       for m in router._joshua_history[sid])

    asyncio.run(flow())


def test_resume_memory_starts_a_line_with_the_visits_record():
    """A line on a visit that kept a record starts with it; a line that has a
    record of its own (a war left behind gave it one) keeps its own."""
    engine = KeepsRecord()
    store = MemoryStore()
    router = Router(ScriptedCores({}), store, {"e": engine}, load_catalog(GAMES_DIR))
    router.resume_memory("s1", ["GOAL WIN GTW"])
    assert router.take_memory("s1") == ["GOAL WIN GTW"]
    router.playing_behind("s2", "war", None, memory=["FROM THE WAR"])
    router.resume_memory("s2", ["FROM THE VISIT"])
    assert router.take_memory("s2") == ["FROM THE WAR"]
    router.resume_memory("s3", None)
    assert router.take_memory("s3") is None
