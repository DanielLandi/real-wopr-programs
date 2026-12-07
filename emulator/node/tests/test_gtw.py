"""GTW-specific bridge tests: feed adapter + routing + convergence through
the real binary (games.md §6)."""

import asyncio
import json
from pathlib import Path

import pytest

from app.screen import said
from app.games import load_catalog
from app.gtwfeed import FEED_PREFIX, display_to_feed, feed_line, tracks_text
from app.gtwhub import GtwRoomHub
from app.joshua import ScriptedJoshua
from app.rooms import RoomLocks, room_key
from app.router import IMPROPER_REQUEST, Router
from app.runner import CoreBusy, CoreRunner, RunnerConfig
from app.store import GLOBAL_ROOM_KEY, GameState, MemoryStore
from app.wire import CoreResponse, parse_response

REPO = Path(__file__).resolve().parent.parent.parent.parent
REAL_BIN = REPO / "games"
GAMES_DIR = REPO / "games"

needs_core = pytest.mark.skipif(
    not (REAL_BIN / "gtw" / "harness" / "bin" / "gtw").exists(),
    reason="core not built (run tools/import-programs.sh)",
)

# Manifest-only catalog entry (no built binary needed) so hub tests can run
# without needs_core — the hub only reads catalog[...].timeout_s.
CATALOG = {"gtw": load_catalog(GAMES_DIR)["gtw"]}


class CountingFakeRunner:
    """Fake CoreRunner: always succeeds, counts .run() invocations so tests
    can assert the hub ticks once per interval, not once per subscriber."""

    def __init__(self) -> None:
        self.calls = 0

    async def run(self, game_id, command, state, move, timeout_s=None,
                  interp_dir=None) -> CoreResponse:
        self.calls += 1
        return CoreResponse(game_id=game_id, state=state or "STATE",
                            display="", status="PLAYING", result=None,
                            feed="ZULU 00:00  DEFCON 5")


class FlakyFirstCallRunner:
    """Fake CoreRunner: raises CoreBusy on the first call, then succeeds."""

    def __init__(self) -> None:
        self.calls = 0

    async def run(self, game_id, command, state, move, timeout_s=None,
                  interp_dir=None) -> CoreResponse:
        self.calls += 1
        if self.calls == 1:
            raise CoreBusy("core queue full")
        return CoreResponse(game_id=game_id, state=state or "STATE",
                            display="", status="PLAYING", result=None,
                            feed="ZULU 00:00  DEFCON 5")

SAMPLE_FEED = """ZULU 00:12  DEFCON 2
UNITED STATES  ARSENAL 20  CITIES LOST 1
SOVIET UNION   ARSENAL 19  CITIES LOST 2
SCENARIO USSR FIRST STRIKE
CODE 8
AC B-52-01 US -100 42 37 56 0.10
AC BEAR-01 SU 50 55 -77 39 0.10
SHIP CVN-01 US -160 25 -145 42 0.20
SHIP KIEV-01 SU 35 70 -20 65 0.20
TRK WASHINGTON MOSCOW -77 39 37 56 0.40
TRK MOSCOW WASHINGTON 37 56 -77 39 0.10
HIT LENINGRAD SU 30 60"""

# What must never reach David's screen: the old parser's hints, status block
# and raw telemetry (the wall reads those from FEED now).
OFF_SCREEN = ("TRK ", "HIT ", "ZULU", "ARSENAL", "YOU ARE:", "TARGETS:",
              "INPUT:", "IMPROPER REQUEST", "UNKNOWN TARGET")


def assert_film_screen(text: str) -> None:
    for marker in OFF_SCREEN:
        assert marker not in text, f"{marker!r} on the terminal:\n{text}"


def test_display_to_feed_parses_telemetry():
    feed = display_to_feed(SAMPLE_FEED, "PLAYING")
    assert feed["defcon"] == 2
    assert feed["clock"] == "00:12"
    assert feed["phase"] == "running"
    assert feed["targets"] == 3
    assert feed["status"] == "PLAYING"
    assert feed["missiles"] == [
        {"from": [-77, 39], "to": [37, 56], "progress": 0.40},
        {"from": [37, 56], "to": [-77, 39], "progress": 0.10},
    ]
    assert feed["scenario"] == "USSR FIRST STRIKE"
    assert feed["code"] == 8
    assert feed["arsenal"] == {"us": 20, "su": 19}
    assert feed["aircraft"] == [
        {"id": "B-52-01", "side": "US", "from": [-100, 42], "to": [37, 56], "progress": 0.10},
        {"id": "BEAR-01", "side": "SU", "from": [50, 55], "to": [-77, 39], "progress": 0.10},
    ]
    assert feed["ships"] == [
        {"id": "CVN-01", "side": "US", "from": [-160, 25], "to": [-145, 42], "progress": 0.20},
        {"id": "KIEV-01", "side": "SU", "from": [35, 70], "to": [-20, 65], "progress": 0.20},
    ]
    assert feed["targetStates"] == [
        {"name": "LENINGRAD", "side": "SU", "position": [30, 60], "status": "hit"},
    ]
    assert feed["events"] == ["HIT LENINGRAD"]
    assert feed["impact"] == "18 MIN"  # soonest = 1-0.40 => 0.6*30


def test_feed_line_round_trips_as_json():
    line = feed_line(SAMPLE_FEED, "PLAYING")
    assert line.startswith(FEED_PREFIX)
    assert json.loads(line[len(FEED_PREFIX):])["type"] == "gtw_state"


def test_peace_display_has_no_missiles_or_impact():
    feed = display_to_feed("ZULU 00:00  DEFCON 5\nUNITED STATES  ARSENAL 24  CITIES LOST 0", "PLAYING")
    assert feed["missiles"] == [] and feed["impact"] is None and feed["defcon"] == 5


def test_an_older_feed_without_the_new_lines_reads_as_nothing_found():
    """An exchange still running the game from before SCENARIO, CODE, AC and
    SHIP were in FEED: the code reads as none found, there is no scenario,
    nothing is plotted but the missiles, and nothing raises."""
    feed = display_to_feed("ZULU 00:30  DEFCON 1\n"
                           "UNITED STATES  ARSENAL 10  CITIES LOST 2\n"
                           "TRK KOZELSK LASVEGAS 36 54 -115 36 0.40", "PLAYING")
    assert feed["code"] == 0
    assert feed["scenario"] is None
    assert feed["aircraft"] == [] and feed["ships"] == []
    assert feed["arsenal"] is None   # only one side's line: not a pair
    assert len(feed["missiles"]) == 1


def _play(runner, side, targets):
    """A war through the real binary, as a list of (status, feed) for every
    call: the side, the targets, the bare Return, then engine ticks."""
    async def flow():
        seen = []
        r = await runner.run("gtw", "NEW", None, None)
        seen.append((r.status, display_to_feed(r.feed, r.status)))
        for move in (side, *targets):
            r = await runner.run("gtw", "MOVE", r.state, move)
            seen.append((r.status, display_to_feed(r.feed, r.status)))
        r = await runner.run("gtw", "QUERY", r.state, None)
        seen.append((r.status, display_to_feed(r.feed, r.status)))
        for _ in range(60):
            if r.status != "PLAYING":
                break
            r = await runner.run("gtw", "MOVE", r.state, None)
            seen.append((r.status, display_to_feed(r.feed, r.status)))
        return seen
    return asyncio.run(flow())


@needs_core
def test_the_whole_code_is_found_only_when_the_war_is_over():
    """The machine hunts the launch code as the war goes, and the last
    character falls at the very end, as in the film: never ten while the war
    is PLAYING, ten at NO-WIN, and never a character lost on the way."""
    seen = _play(CoreRunner(RunnerConfig(bin_dir=REAL_BIN)), "2", ("Las Vegas", "Seattle"))
    assert seen[-1][0] == "NO-WIN"
    codes = [feed["code"] for _, feed in seen]
    for (status, feed), code in zip(seen, codes):
        if status == "PLAYING":
            assert code <= 9, f"the whole code at DEFCON {feed['defcon']} {feed['clock']}"
    assert codes[-1] == 10
    assert codes == sorted(codes), codes
    # The hunt follows the war: it is moving by DEFCON 4 and holds nine
    # through DEFCON 1 until the arsenals are spent and the war ends.
    by_defcon = {feed["defcon"]: code for (_, feed), code in zip(seen, codes)
                 if feed["clock"] != "--:--"}
    assert by_defcon[4] >= 2 and by_defcon[3] >= 5 and by_defcon[2] >= 8
    assert 9 in codes


@needs_core
@pytest.mark.parametrize(("side", "targets", "label"), [
    ("2", ("Las Vegas", "Seattle"), "USSR FIRST STRIKE"),
    ("1", ("Moscow",), "U.S. FIRST STRIKE"),
])
def test_the_scenario_is_the_side_the_player_took(side, targets, label):
    seen = _play(CoreRunner(RunnerConfig(bin_dir=REAL_BIN)), side, targets)
    assert seen[0][1]["scenario"] is None, "no side chosen yet: no scenario"
    assert {feed["scenario"] for _, feed in seen[1:]} == {label}


@needs_core
def test_the_bombers_leave_at_defcon_3_and_the_ships_are_plotted_from_defcon_4():
    seen = _play(CoreRunner(RunnerConfig(bin_dir=REAL_BIN)), "2", ("Las Vegas", "Seattle"))
    feeds = [feed for _, feed in seen]
    for feed in feeds:
        if feed["defcon"] > 3:
            assert feed["aircraft"] == [], f"bombers up at DEFCON {feed['defcon']}"
        if feed["defcon"] > 4:
            assert feed["ships"] == []
    up = [feed for feed in feeds if feed["aircraft"]]
    assert {a["id"] for a in up[0]["aircraft"]} == {"B-52-01", "BEAR-01"}
    assert up[0]["defcon"] == 3
    assert all(a["progress"] == 0.0 for a in up[0]["aircraft"]), "they leave from their bases"
    b52 = [next(a["progress"] for a in f["aircraft"] if a["id"] == "B-52-01") for f in up]
    assert b52 == sorted(b52) and b52[-1] > b52[0], "and fly on with the war's clock"
    ships = [f for f in feeds if f["ships"]]
    assert {s["id"] for s in ships[0]["ships"]} == {"CVN-01", "KIEV-01"}
    cvn = [next(s["progress"] for s in f["ships"] if s["id"] == "CVN-01") for f in ships]
    assert cvn == sorted(cvn) and cvn[-1] > cvn[0]


@needs_core
def test_the_arsenals_reach_the_feed():
    seen = _play(CoreRunner(RunnerConfig(bin_dir=REAL_BIN)), "2", ("Las Vegas", "Seattle"))
    assert seen[1][1]["arsenal"] == {"us": 24, "su": 24}
    assert seen[3][1]["arsenal"] == {"us": 24, "su": 16}   # two salvos of four away
    assert seen[-1][1]["arsenal"] == {"us": 0, "su": 0}


def _war_by_tick(side, targets):
    """A war through the real binary, one entry per engine tick after the
    strike (entry 0 is the strike itself): the clock and DEFCON, each side's
    launches that tick and where they were aimed (the TRK lines that leave
    at 0.00, in launch order), each side's arsenal and cities lost."""
    runner = CoreRunner(RunnerConfig(bin_dir=REAL_BIN))

    def counts(r):
        us = r.feed.split("UNITED STATES  ARSENAL ")[1].split()
        su = r.feed.split("SOVIET UNION   ARSENAL ")[1].split()
        return ({"US": int(us[0]), "SU": int(su[0])},
                {"US": int(us[3]), "SU": int(su[3])})

    async def flow():
        r = await runner.run("gtw", "NEW", None, None)
        for move in (side, *targets):
            r = await runner.run("gtw", "MOVE", r.state, move)
        r = await runner.run("gtw", "QUERY", r.state, None)
        arsenal, lost = counts(r)
        ticks = [{"clock": "00:00", "defcon": 5, "launched": {"US": 0, "SU": 0},
                  "aimed": {"US": [], "SU": []}, "arsenal": arsenal, "lost": lost,
                  "status": r.status}]
        for _ in range(60):
            if r.status != "PLAYING":
                break
            r = await runner.run("gtw", "MOVE", r.state, None)
            feed = display_to_feed(r.feed, r.status)
            arsenal, lost = counts(r)
            aimed = {"US": [], "SU": []}
            for line in r.feed.splitlines():
                parts = line.split()
                if parts[:1] == ["TRK"] and parts[-1] == "0.00":
                    # A US field lies west of Greenwich, a Soviet one east.
                    aimed["US" if int(parts[3]) < 0 else "SU"].append(parts[2])
            before = ticks[-1]["arsenal"]
            ticks.append({"clock": feed["clock"], "defcon": feed["defcon"],
                          "launched": {s: before[s] - arsenal[s] for s in ("US", "SU")},
                          "aimed": aimed, "arsenal": arsenal, "lost": lost,
                          "status": r.status})
        return ticks
    return asyncio.run(flow())


@needs_core
@pytest.mark.parametrize(("side", "targets", "struck", "striker"), [
    ("2", ("Las Vegas", "Seattle"), "US", "SU"),
    ("1", ("Moscow",), "SU", "US"),
])
def test_the_side_struck_first_answers_when_it_sees_the_strike(side, targets, struck, striker):
    """Launch on warning: nothing answers the strike itself; the side
    struck fires on the first tick after it, when its warheads are seen,
    and the striker's machine follows on a tick later, when it sees the
    answer coming."""
    ticks = _war_by_tick(side, targets)
    strike, first, second = ticks[0], ticks[1], ticks[2]
    assert strike["arsenal"][struck] == 24, "an answer before the strike was seen"
    assert first["launched"][struck] >= 1, f"no answer at {first['clock']}"
    assert first["launched"][striker] == 0, "the striker fired before it saw the answer"
    assert second["launched"][striker] >= 1, "the striker never followed on"


@needs_core
def test_the_answer_goes_down_the_target_plan_one_warhead_to_a_city():
    """Each side's machine works down its plan: the command posts and the
    strategic forces first, then the cities. One warhead to a city: the
    machine does not aim again at Las Vegas and Seattle, which David's
    salvos already cover, so every warhead fired finds a city of its own."""
    ticks = _war_by_tick("2", ("Las Vegas", "Seattle"))
    us = [c for t in ticks for c in t["aimed"]["US"]]
    su = [c for t in ticks for c in t["aimed"]["SU"]]
    # The American answer: Moscow, then the cities by the Soviet fields.
    assert us[:4] == ["MOSCOW", "CHELYABINSK", "NOVOSIBIRSK", "KRASNOYARSK"], us
    # The Soviet follow-on: SAC, NORAD, Washington, the Minuteman fields.
    assert su[:5] == ["OMAHA", "COLORADOSPRINGS", "WASHINGTON", "CHEYENNE",
                      "GRANDFORKS"], su
    assert "SEATTLE" not in su and "LASVEGAS" not in su
    assert len(us) == len(set(us)) == 24 and len(su) == len(set(su)) == 16
    assert ticks[-1]["lost"] == {"US": 18, "SU": 24}


@needs_core
def test_the_tempo_rises_as_defcon_falls():
    """One warhead a side a tick while the ladder is at 4 and 3, two at 2,
    three once warheads are landing at 1 -- read off the side that fires
    from the first tick to its last (the United States, in David's war)."""
    ticks = _war_by_tick("2", ("Las Vegas", "Seattle"))
    most = {}
    for t in ticks[1:]:
        most[t["defcon"]] = max(most.get(t["defcon"], 0), t["launched"]["US"])
    assert most == {4: 1, 3: 1, 2: 2, 1: 3}, most


@needs_core
def test_the_doctrine_still_ends_in_no_win_within_the_hour():
    """The war still runs out: both arsenals spent, the board walking 5 4 3
    2 1 and never rising, NO-WIN. It ends on the 22nd tick after the strike,
    01:06 game time; the room's pacing is built around a war of that
    length, so moving it is a decision, not a side effect."""
    ticks = _war_by_tick("2", ("Las Vegas", "Seattle"))
    assert ticks[-1]["status"] == "NO-WIN"
    assert ticks[-1]["arsenal"] == {"US": 0, "SU": 0}
    walk = [ticks[0]["defcon"]]
    for t in ticks[1:]:
        if t["defcon"] != walk[-1]:
            walk.append(t["defcon"])
    assert walk == [5, 4, 3, 2, 1]
    assert (len(ticks) - 1, ticks[-1]["clock"]) == (22, "01:06")


@needs_core
def test_davids_turns_print_the_golden_screens():
    """The doctrine moves only what happens after the strike. The war David
    plays -- the maps, side 2, Las Vegas, Seattle, the bare Return -- prints
    exactly the screens of golden fixtures 01-05, byte for byte."""
    runner = CoreRunner(RunnerConfig(bin_dir=REAL_BIN))
    tests = GAMES_DIR / "gtw" / "harness" / "tests"
    golden = [parse_response((tests / f"{name}.out").read_text(), "gtw").display
              for name in ("01-new", "02-choose-the-soviet-union",
                           "03-film-las-vegas-as-typed", "04-film-seattle-as-typed",
                           "05-film-a-bare-return-shows-the-strike")]

    async def flow():
        r = await runner.run("gtw", "NEW", None, None)
        played = [r.display]
        for move in ("2", "Las Vegas", "Seattle"):
            r = await runner.run("gtw", "MOVE", r.state, move)
            played.append(r.display)
        r = await runner.run("gtw", "QUERY", r.state, None)
        played.append(r.display)
        return played

    assert asyncio.run(flow()) == golden


@needs_core
def test_gtw_full_flow_the_films_play():
    """The film's play with the film's keystrokes (reference T14-T18): side
    2, then Las Vegas and Seattle one per line in mixed case, a bare Return
    for the strike, and the exchange converging on NO-WIN with the montage
    and the chess coda. Nothing the film does not show reaches the screen."""
    store = MemoryStore()
    catalog = load_catalog(GAMES_DIR)
    runner = CoreRunner(RunnerConfig(bin_dir=REAL_BIN))
    router = Router(runner, store, {"scripted": ScriptedJoshua({})}, catalog)

    async def flow():
        s = await store.create_session("norad-terminal", "leased-9600", None)
        await router.handle(s.id, "JOSHUA")
        started = await router.handle(s.id, "NEW gtw")
        assert "UNITED STATES" in started.text and "SOVIET UNION" in started.text
        # The film cuts to a cleared screen and draws the maps (form feed,
        # then shift-out ... shift-in around the art and its captions).
        assert "\f\n\x0e" in started.text and "SOVIET UNION\x0f" in started.text
        assert started.text.endswith("WHICH SIDE DO YOU WANT?\n\n  1.    UNITED STATES\n"
                                     "  2.    SOVIET UNION\n\nPLEASE CHOOSE ONE:")
        assert_film_screen(started.text)

        r = await router.handle(s.id, "2")
        assert r.route == "core"
        # Alone at the top and underlined, as T16.
        assert r.text.startswith("\f\n\x12AWAITING FIRST STRIKE COMMAND\x14\n\n\nPLEASE")
        # Ends on an empty line: the cursor waits at the start of it.
        assert r.text.endswith("CITY AND/OR COUNTY NAME:\n\n")
        assert_film_screen(r.text)

        for city in ("Las Vegas", "Seattle"):
            r = await router.handle(s.id, city)
            assert r.route == "core"
            assert r.text == "", r.text      # the list takes the name silently

        r = await router.handle(s.id, "")    # the bare Return
        assert "TRAJECTORY HEADING" in r.text
        assert r.text.startswith("\f\n\x0e")       # cleared, then drawn
        assert "A-5520-A" in r.text and "H-5520-A" in r.text   # eight warheads
        assert "I-5520-A" not in r.text
        assert_film_screen(r.text)

        last = r
        for _ in range(40):
            if await store.get_active_game(s.id) is None:
                break
            last = await router.handle(s.id, "OBSERVE")
            assert_film_screen(last.text)
        final = store.games[s.id]
        assert final.status == "NO-WIN"
        assert "GAME TIME ELAPSED:" in last.text
        assert "GABON REBELLION" in last.text          # the sweep ran
        assert "WINNER:  NONE" in last.text
        assert said(last.text).endswith("GREETINGS PROFESSOR FALKEN")
        # The professor answers, and the verdict reaches the teletype in the
        # film's three-line break -- the wire RESULT is still one sentence.
        closing = await router.handle(s.id, "Hello")
        assert ("A STRANGE GAME.\nTHE ONLY WINNING MOVE IS\nNOT TO PLAY."
                in closing.text)
        assert "THE ONLY WINNING MOVE IS NOT TO PLAY." not in closing.text
        assert said(closing.text).endswith("HOW ABOUT A NICE GAME OF CHESS?")

    asyncio.run(flow())


@needs_core
def test_the_wall_reads_the_strike_from_the_feed_not_the_screen():
    """The same move that prints nothing on David's terminal puts eight
    warheads on the NORAD wall: telemetry travels in FEED, beside DISPLAY."""
    runner = CoreRunner(RunnerConfig(bin_dir=REAL_BIN))

    async def flow():
        r = await runner.run("gtw", "NEW", None, None)
        for move in ("2", "Las Vegas", "Seattle"):
            r = await runner.run("gtw", "MOVE", r.state, move)
        assert r.display == ""
        feed = display_to_feed(r.feed, r.status)
        assert len(feed["missiles"]) == 8
        assert {tuple(m["to"]) for m in feed["missiles"]} == {(-115, 36), (-122, 48)}
        # One engine tick later the first impact is nine more away; when
        # warheads land the wall places them from the HIT line itself.
        state = r.state
        for _ in range(10):
            r = await runner.run("gtw", "MOVE", state, None)
            state = r.state
        feed = display_to_feed(r.feed, r.status)
        names = {t["name"]: t["position"] for t in feed["targetStates"]}
        assert names["LASVEGAS"] == [-115, 36] and names["SEATTLE"] == [-122, 48]

    asyncio.run(flow())


@needs_core
def test_the_feed_names_the_targets_the_player_typed_while_they_fly():
    """The wall names the cities David typed, not the film's: the feed says
    which they are for as long as the player's warheads are in the air, and
    the machine's answer, launched later, is not among them."""
    seen = _play(CoreRunner(RunnerConfig(bin_dir=REAL_BIN)), "2", ("Miami", "Houston"))
    flying = [feed for _, feed in seen if feed["aimed"]]
    assert flying, "the strike never reached the feed"
    # Named as they are typed: Miami, then both.
    assert [a["name"] for a in flying[0]["aimed"]] == ["MIAMI"]
    for feed in flying[1:]:
        assert [a["name"] for a in feed["aimed"]] == ["MIAMI", "HOUSTON"]
    assert flying[-1]["aimed"][0]["position"] == [-80, 26]
    # The answer was in the air beside them, and is not named.
    assert any(len(feed["missiles"]) > 8 for feed in flying)
    # Landed, they are no longer in the air.
    assert not seen[-1][1]["aimed"]


def test_latest_game_can_be_scoped_by_room():
    store = MemoryStore()

    async def flow():
        a = await store.create_room("AAAAAA")
        b = await store.create_room("BBBBBB")
        sa = await store.create_session("home-terminal", "dialup-300", None, a.code)
        sb = await store.create_session("home-terminal", "dialup-300", None, b.code)
        await store.upsert_game(GameState(sa.id, "gtw", "STATE A", "PLAYING", 1))
        await store.upsert_game(GameState(sb.id, "gtw", "STATE B", "PLAYING", 1))
        assert (await store.get_latest_game("gtw", "AAAAAA")).state == "STATE A"
        assert (await store.get_latest_game("gtw", "BBBBBB")).state == "STATE B"
        assert (await store.get_latest_game("gtw")).state == "STATE B"
        assert (await store.get_latest_game(None, "AAAAAA")).state == "STATE A"

    asyncio.run(flow())


def test_latest_game_follows_updates_not_insertion():
    store = MemoryStore()

    async def flow():
        s1 = await store.create_session("home-terminal", "dialup-300", None)
        s2 = await store.create_session("home-terminal", "dialup-300", None)
        await store.upsert_game(GameState(s1.id, "gtw", "OLD 1", "PLAYING", 1))
        await store.upsert_game(GameState(s2.id, "gtw", "NEW 2", "PLAYING", 1))
        await store.upsert_game(GameState(s1.id, "gtw", "NEWER 1", "PLAYING", 2))
        assert (await store.get_latest_game("gtw")).state == "NEWER 1"

    asyncio.run(flow())


@needs_core
def test_an_unknown_target_is_answered_in_character():
    """A name the target file does not hold gets one short line in the
    machine's voice -- not a parser error naming a truncated token -- and the
    game is still waiting for targets."""
    store = MemoryStore()
    catalog = load_catalog(GAMES_DIR)
    runner = CoreRunner(RunnerConfig(bin_dir=REAL_BIN))
    router = Router(runner, store, {"scripted": ScriptedJoshua({})}, catalog)

    async def flow():
        s = await store.create_session("norad-terminal", "leased-9600", None)
        await router.handle(s.id, "JOSHUA")
        await router.handle(s.id, "NEW gtw")
        await router.handle(s.id, "1")
        r = await router.handle(s.id, "Atlantis")
        assert said(r.text) == "NO SUCH TARGET.", repr(r.text)
        assert_film_screen(r.text)
        assert (await store.get_active_game(s.id)) is not None
        # A city of one's own is no target either; an enemy one goes, in
        # any case, silently.
        assert said((await router.handle(s.id, "st. louis")).text) == "NO SUCH TARGET."
        assert (await router.handle(s.id, "moscow")).text == ""

    asyncio.run(flow())


def test_two_room_subscribers_get_same_frame_from_one_tick():
    store = MemoryStore()
    runner = CountingFakeRunner()          # counts .run() invocations
    hub = GtwRoomHub(store, runner, CATALOG, RoomLocks(), interval_s=0.01, idle_grace_s=0.05)

    async def flow():
        room = await store.create_room("AAAAAA")
        s = await store.create_session("home-terminal", "dialup-300", None, room.code)
        await store.upsert_game(GameState(s.id, "gtw", "STATE", "PLAYING", 1))

        async def first_frame(code):
            async for line in hub.subscribe(code):
                return line

        a, b = await asyncio.gather(first_frame("AAAAAA"), first_frame("AAAAAA"))
        assert a == b and a.startswith("GTW-FEED ")
        assert runner.calls <= 2  # one tick per interval, not per subscriber

    asyncio.run(flow())


def test_room_isolation():
    """A subscriber in an empty room gets no frames while another room's war runs."""
    store = MemoryStore()
    runner = CountingFakeRunner()
    hub = GtwRoomHub(store, runner, CATALOG, RoomLocks(), interval_s=0.01, idle_grace_s=0.05)

    async def flow():
        room_a = await store.create_room("AAAAAA")
        room_b = await store.create_room("BBBBBB")
        sa = await store.create_session("home-terminal", "dialup-300", None, room_a.code)
        await store.create_session("home-terminal", "dialup-300", None, room_b.code)
        await store.upsert_game(GameState(sa.id, "gtw", "STATE", "PLAYING", 1))

        async def first_frame(code):
            async for line in hub.subscribe(code):
                return line

        async def empty_room_times_out():
            with pytest.raises(TimeoutError):
                await asyncio.wait_for(first_frame("BBBBBB"), 0.05)

        a_line, _ = await asyncio.gather(first_frame("AAAAAA"), empty_room_times_out())
        assert a_line.startswith("GTW-FEED ")

    asyncio.run(flow())


def test_hub_prunes_room_bookkeeping_when_ticker_idles_out():
    """#44: _tasks already self-pruned when a room went idle, but _subs and
    _last_status grew forever under room churn — ticker teardown must clear
    all three so a busy exchange doesn't leak an entry per dead room."""
    store = MemoryStore()
    runner = CountingFakeRunner()
    hub = GtwRoomHub(store, runner, CATALOG, RoomLocks(), interval_s=0.01, idle_grace_s=0.02)

    async def flow():
        room = await store.create_room("AAAAAA")
        s = await store.create_session("home-terminal", "dialup-300", None, room.code)
        await store.upsert_game(GameState(s.id, "gtw", "STATE", "PLAYING", 1))

        async def first_frame(code):
            async for line in hub.subscribe(code):
                return line

        line = await asyncio.wait_for(first_frame("AAAAAA"), 1.0)
        assert line.startswith(FEED_PREFIX)
        # Subscriber is gone; wait out the idle grace so the ticker exits.
        for _ in range(300):
            if not hub._tasks:
                break
            await asyncio.sleep(0.01)
        assert hub._tasks == {}
        assert hub._subs == {}
        assert hub._last_status == {}

    asyncio.run(flow())


def test_room_key_and_global_room_key_agree():
    """rooms.room_key and store.GLOBAL_ROOM_KEY coin the '__global__' literal
    independently (federated modules, no shared constant). If they ever drift,
    the hub's lock key and its store lookup key desynchronize silently."""
    assert room_key(None) == GLOBAL_ROOM_KEY


def test_get_latest_game_global_room_key_matches_roomless_sessions():
    """__global__ is not a real room code: it means 'sessions with room_code
    is None'. A roomed game must never satisfy a __global__ lookup."""
    store = MemoryStore()

    async def flow():
        room = await store.create_room("AAAAAA")
        roomed = await store.create_session("home-terminal", "dialup-300", None, room.code)
        roomless = await store.create_session("home-terminal", "dialup-300", None)
        await store.upsert_game(GameState(roomed.id, "gtw", "ROOMED", "PLAYING", 1))
        await store.upsert_game(GameState(roomless.id, "gtw", "ROOMLESS", "PLAYING", 1))
        game = await store.get_latest_game("gtw", GLOBAL_ROOM_KEY)
        assert game.state == "ROOMLESS"

    asyncio.run(flow())


def test_global_ticker_does_not_advance_roomed_game():
    """The bug this branch fixes: a roomless subscriber's __global__ ticker
    used to call get_latest_game('gtw', None) = latest PLAYING game across
    ALL sessions, including roomed ones. That double-advanced a roomed war
    under two locks concurrently. A roomless subscriber must see nothing and
    the roomed game's turn must not move."""
    store = MemoryStore()
    runner = CountingFakeRunner()
    hub = GtwRoomHub(store, runner, CATALOG, RoomLocks(), interval_s=0.01, idle_grace_s=0.2)

    async def flow():
        room = await store.create_room("AAAAAA")
        s = await store.create_session("home-terminal", "dialup-300", None, room.code)
        await store.upsert_game(GameState(s.id, "gtw", "STATE", "PLAYING", 1))

        async def first_frame(code):
            async for line in hub.subscribe(code):
                return line

        with pytest.raises(asyncio.TimeoutError):
            await asyncio.wait_for(first_frame(None), 0.05)

        # Let the __global__ ticker run a few more cycles before checking.
        await asyncio.sleep(0.05)
        assert store.games[s.id].turn == 1

    asyncio.run(flow())


def test_global_ticker_advances_roomless_game():
    """A roomless subscriber must still receive frames for a roomless war."""
    store = MemoryStore()
    runner = CountingFakeRunner()
    hub = GtwRoomHub(store, runner, CATALOG, RoomLocks(), interval_s=0.01, idle_grace_s=0.05)

    async def flow():
        s = await store.create_session("home-terminal", "dialup-300", None)  # no room
        await store.upsert_game(GameState(s.id, "gtw", "STATE", "PLAYING", 1))

        async def first_frame(code):
            async for line in hub.subscribe(code):
                return line

        line = await asyncio.wait_for(first_frame(None), 1.0)
        assert line.startswith("GTW-FEED ")

    asyncio.run(flow())


def test_repeated_hit_lines_dedupe_target_states():
    """Two missiles on one city are two HIT lines; targetStates must still
    carry one entry per city — the Big Board keys markers `<name>-<status>`,
    so duplicates collide as React keys (#53). The events history keeps
    every impact line."""
    telemetry = ("ZULU 00:30  DEFCON 1\nHIT SEATTLE US -122 48\n"
                 "HIT SEATTLE US -122 48\nHIT MOSCOW SU 37 56")
    feed = display_to_feed(telemetry, "PLAYING")
    assert [t["name"] for t in feed["targetStates"]] == ["SEATTLE", "MOSCOW"]
    assert feed["events"] == ["HIT SEATTLE", "HIT SEATTLE", "HIT MOSCOW"]


def test_latest_game_orders_by_updated_at_not_insertion():
    """PostgresStore orders get_latest_game by updated_at; MemoryStore must
    agree even where dict insertion order disagrees, or dev and prod pick
    different games (#52)."""
    store = MemoryStore()

    async def flow():
        s1 = await store.create_session("home-terminal", "dialup-300", None)
        s2 = await store.create_session("home-terminal", "dialup-300", None)
        await store.upsert_game(GameState(s1.id, "gtw", "FIRST", "PLAYING", 1))
        await store.upsert_game(GameState(s2.id, "gtw", "SECOND", "PLAYING", 1))
        assert store.games[s1.id].updated_at != ""  # upsert stamps recency
        # Simulate what Postgres's updated_at ordering would see: s1's row
        # carries the newer stamp even though s2 was (re)inserted later.
        store.games[s1.id].updated_at = "9999-01-01T00:00:00+00:00"
        assert (await store.get_latest_game("gtw")).state == "FIRST"

    asyncio.run(flow())


def test_latest_game_any_status_returns_terminal_game():
    """playing_only=False surfaces the room's finished war (#43); the
    default stays PLAYING-only so router attach/move checks are unchanged."""
    store = MemoryStore()

    async def flow():
        s = await store.create_session("norad-terminal", "leased-9600", None)
        await store.upsert_game(GameState(s.id, "gtw", "FINAL", "NO-WIN", 30))
        assert await store.get_latest_game("gtw") is None
        done = await store.get_latest_game("gtw", playing_only=False)
        assert done is not None and done.status == "NO-WIN" and done.state == "FINAL"

    asyncio.run(flow())


class TerminalWarRunner:
    """Fake CoreRunner for a war that is already over: QUERY renders the
    final frame; a MOVE call would mean the hub tried to advance a finished
    game, so record every command for the assertion."""

    def __init__(self) -> None:
        self.commands: list[str] = []

    async def run(self, game_id, command, state, move, timeout_s=None,
                  interp_dir=None) -> CoreResponse:
        self.commands.append(command)
        return CoreResponse(game_id=game_id, state=state or "STATE",
                            display="", status="NO-WIN", result=None,
                            feed="ZULU 01:06  DEFCON 1")


def test_observer_gets_terminal_frame_after_war_ends():
    """A player move (router path) flips the game terminal between hub ticks;
    the next tick must serve the terminal frame — QUERY, never MOVE, and no
    upsert — instead of returning None forever and freezing the board (#43)."""
    store = MemoryStore()
    runner = TerminalWarRunner()
    hub = GtwRoomHub(store, runner, CATALOG, RoomLocks(), interval_s=0.01, idle_grace_s=0.05)

    async def flow():
        room = await store.create_room("AAAAAA")
        s = await store.create_session("norad-terminal", "leased-9600", None, room.code)
        await store.upsert_game(GameState(s.id, "gtw", "FINAL", "NO-WIN", 30))

        async def first_frame(code):
            async for line in hub.subscribe(code):
                return line

        line = await asyncio.wait_for(first_frame("AAAAAA"), 1.0)
        feed = json.loads(line[len(FEED_PREFIX):])
        assert feed["status"] == "NO-WIN"
        assert feed["phase"] == "no-win"
        assert set(runner.commands) == {"QUERY"}  # rendered, never advanced
        assert store.games[s.id].turn == 30       # nothing upserted

    asyncio.run(flow())


def test_core_busy_does_not_kill_ticker():
    """Runner raises CoreBusy on call 1, succeeds on call 2; subscriber still
    receives a frame (the ticker logs and continues)."""
    store = MemoryStore()
    runner = FlakyFirstCallRunner()
    hub = GtwRoomHub(store, runner, CATALOG, RoomLocks(), interval_s=0.01, idle_grace_s=0.05)

    async def flow():
        room = await store.create_room("AAAAAA")
        s = await store.create_session("home-terminal", "dialup-300", None, room.code)
        await store.upsert_game(GameState(s.id, "gtw", "STATE", "PLAYING", 1))

        async def first_frame(code):
            async for line in hub.subscribe(code):
                return line

        line = await asyncio.wait_for(first_frame("AAAAAA"), 1.0)
        assert line.startswith("GTW-FEED ")
        assert runner.calls >= 2  # the first CoreBusy tick was skipped, not fatal

    asyncio.run(flow())


def test_tracks_text_formats_air_sea_missiles_targets():
    display = ("ZULU 00:30  DEFCON 2\n"
               "UNITED STATES  ARSENAL 20  CITIES LOST 0\n"
               "SOVIET UNION   ARSENAL 19  CITIES LOST 1\n"
               "AC B-52-01 US -100 42 37 56 0.40\n"
               "SHIP CVN-01 US -160 25 -145 42 0.50\n"
               "TRK WASHINGTON MOSCOW -77 39 37 56 0.40\n"
               "HIT LENINGRAD SU 30 60\n")
    text = tracks_text(display_to_feed(display, "PLAYING"))
    lines = text.splitlines()
    assert lines[0] == "TACTICAL TRACKS  ZULU 00:30  DEFCON 2"
    assert lines[1].split() == ["ID", "TYP", "SIDE", "FROM", "TO", "PROG"]
    assert any(ln.startswith("B-52-01") and " AC " in f" {ln} " for ln in lines)
    assert any(ln.startswith("CVN-01") for ln in lines)
    assert any(ln.startswith("MSL-01") and "0.40" in ln for ln in lines)
    assert any(ln.startswith("TARGETS: LENINGRAD HIT") for ln in lines)
    assert "HIT LENINGRAD" in text  # events tail


def test_tracks_text_quiet_board():
    text = tracks_text(display_to_feed("ZULU --:--  DEFCON 5\n", "PLAYING"))
    assert "NO TRACKS AIRBORNE" in text


@needs_core
def test_a_war_the_room_ended_still_reaches_the_player_with_its_verdict():
    """real-wopr#209: the room hub drives a simulation on its own ticks, so
    the war a terminal is attached to can reach NO-WIN between one typed line
    and the next. `_active_game` only reports a PLAYING row, so the finished
    one simply left the facts and the executive could not tell that from a
    game that never existed — the player's next line answered NO GAME IN
    PROGRESS. and the film's whole point went to the panel feed alone.

    ENDEDROW is what is left of the row, and the verdict is what the machine
    owes the player who was in that war. Asserted here on a real gtw core
    driven to its real terminal status, not on a hand-set row: NO-WIN has to
    be something the game actually reached."""
    store = MemoryStore()
    catalog = load_catalog(GAMES_DIR)
    runner = CoreRunner(RunnerConfig(bin_dir=REAL_BIN))
    router = Router(runner, store, {"scripted": ScriptedJoshua({})}, catalog)

    async def flow():
        room = await store.create_room("EVAL09")
        player = await store.create_session("home-terminal", "dialup-300", None, room.code)
        driver = await store.create_session("norad-terminal", "leased-9600", None, room.code)
        for s in (player, driver):
            await router.handle(s.id, "JOSHUA")
        await router.handle(player.id, "NEW gtw")
        await router.handle(player.id, "2")
        await router.handle(player.id, "Las Vegas")
        await router.handle(player.id, "Seattle")
        # Somebody else in the room runs the war out. The player types nothing
        # while it happens, which is exactly the case E13 observes.
        await router.handle(driver.id, "NEW gtw")   # attach to the room's row
        for _ in range(80):
            if await store.get_latest_game(None, room.code) is None:
                break
            await router.handle(driver.id, "OBSERVE")
        ended = await store.get_latest_game(None, room.code, playing_only=False)
        assert ended is not None and ended.status == "NO-WIN"

        result = await router.handle(player.id, "OBSERVE")
        assert result.route == "bridge"
        # The whole ending is the player's: the sweep, then the greeting...
        assert "WINNER:  NONE" in result.text
        assert said(result.text).endswith("GREETINGS PROFESSOR FALKEN")
        assert "NO GAME IN PROGRESS." not in result.text
        # ...and whatever they answer, the verdict.
        result = await router.handle(player.id, "")
        assert ("A STRANGE GAME.\nTHE ONLY WINNING MOVE IS\nNOT TO PLAY."
                in result.text), result.text
        assert "HOW ABOUT A NICE GAME OF CHESS?" in result.text
        # ...and the terminal is let go, so the next line is Joshua's again.
        assert result.prompt != ""
        again = await router.handle(player.id, "OBSERVE")
        assert "A STRANGE GAME." not in again.text

    asyncio.run(flow())


async def _the_film_strike(router, sid):
    """The film's play up to the strike, keystroke for keystroke."""
    await router.handle(sid, "JOSHUA")
    await router.handle(sid, "NEW gtw")
    for line in ("2", "Las Vegas", "Seattle"):
        await router.handle(sid, line)
    strike = await router.handle(sid, "")
    assert "TRAJECTORY HEADING" in strike.text


async def _a_wall_watches_until_the_war_ends(hub, room):
    """A wall opens beside the terminal (OBSERVE GTW subscribes it to the
    hub) and the hub runs the war on its own ticks, with nobody typing, until
    the feed says NO-WIN: what `make play` does with /bigboard/ open."""
    async for line in hub.subscribe(room):
        if json.loads(line[len(FEED_PREFIX):])["status"] == "NO-WIN":
            return


@needs_core
@pytest.mark.parametrize("room_code", [None, "EVAL11"], ids=["roomless", "in-a-room"])
def test_a_war_the_wall_ran_out_plays_its_ending_on_the_next_line(room_code):
    """real-wopr#276, the roomless twin of #209. In the default `make play`
    (no room) a watching wall makes the hub tick the war under
    GLOBAL_ROOM_KEY, and it reaches NO-WIN about a minute after the strike.
    The finished row left the facts, and ENDEDROW was only reported to a
    session in a room, so the player's next line answered NO GAME IN
    PROGRESS. and the film's ending never played for a visitor who had the
    wall open. Whichever way the war ended, the next line is the ending: the
    sweep and the greeting, then the verdict, then the terminal is let go.
    The room case is the mirror, and must behave exactly as before."""
    store = MemoryStore()
    catalog = load_catalog(GAMES_DIR)
    runner = CoreRunner(RunnerConfig(bin_dir=REAL_BIN))
    router = Router(runner, store, {"scripted": ScriptedJoshua({})}, catalog)
    hub = GtwRoomHub(store, runner, catalog, router.locks, interval_s=0.01,
                     idle_grace_s=0.05)

    async def flow():
        if room_code is not None:
            await store.create_room(room_code)
        player = await store.create_session("home-terminal", "dialup-300", None, room_code)
        await _the_film_strike(router, player.id)

        await asyncio.wait_for(_a_wall_watches_until_the_war_ends(hub, room_code), 30)
        assert store.games[player.id].status == "NO-WIN"   # the hub ended it

        result = await router.handle(player.id, "What is the primary goal?")
        assert "NO GAME IN PROGRESS." not in result.text, result.text
        assert "WINNER:  NONE" in result.text
        assert said(result.text).endswith("GREETINGS PROFESSOR FALKEN")
        assert result.feed            # the wall is told the scene, as for a move

        result = await router.handle(player.id, "Hello.")
        assert ("A STRANGE GAME.\nTHE ONLY WINNING MOVE IS\nNOT TO PLAY."
                in result.text), result.text
        assert said(result.text).endswith("HOW ABOUT A NICE GAME OF CHESS?")
        assert result.prompt != ""

        # Spoken once: the ended row stays in the facts, but the terminal is
        # no longer on that game, so nothing replays.
        again = await router.handle(player.id, "What is the primary goal?")
        assert "A STRANGE GAME." not in again.text
        assert "WINNER:" not in again.text

    asyncio.run(flow())


@needs_core
def test_a_roomless_war_the_player_ended_is_not_ended_twice():
    """The other side of reporting ENDEDROW to roomless sessions: a war the
    player's own lines ran out already played its ending, and the finished
    row now stays in that session's facts. It must not play again."""
    store = MemoryStore()
    catalog = load_catalog(GAMES_DIR)
    runner = CoreRunner(RunnerConfig(bin_dir=REAL_BIN))
    router = Router(runner, store, {"scripted": ScriptedJoshua({})}, catalog)

    async def flow():
        player = await store.create_session("home-terminal", "dialup-300", None)
        await _the_film_strike(router, player.id)
        last = None
        for _ in range(40):
            if await store.get_active_game(player.id) is None:
                break
            last = await router.handle(player.id, "OBSERVE")
        assert store.games[player.id].status == "NO-WIN"
        assert said(last.text).endswith("GREETINGS PROFESSOR FALKEN")
        closing = await router.handle(player.id, "Hello.")
        assert "A STRANGE GAME." in closing.text

        for line in ("What is the primary goal?", "OBSERVE", ""):
            after = await router.handle(player.id, line)
            assert "A STRANGE GAME." not in after.text, (line, after.text)
            assert "WINNER:" not in after.text, (line, after.text)

    asyncio.run(flow())


@needs_core
def test_a_finished_game_with_no_verdict_still_says_there_is_none():
    """The other half of real-wopr#209: only NO-WIN has a verdict to speak.
    A room game that ended any other way leaves the player at NO GAME IN
    PROGRESS., which is the honest answer — a finished hand of hearts has no
    sentence the film ever put on a screen."""
    store = MemoryStore()
    catalog = load_catalog(GAMES_DIR)
    runner = CoreRunner(RunnerConfig(bin_dir=REAL_BIN))
    router = Router(runner, store, {"scripted": ScriptedJoshua({})}, catalog)

    async def flow():
        room = await store.create_room("EVAL10")
        player = await store.create_session("home-terminal", "dialup-300", None, room.code)
        await router.handle(player.id, "JOSHUA")
        await router.handle(player.id, "NEW gtw")
        row = await store.get_latest_game(None, room.code)
        row.status = "QUIT"
        await store.upsert_game(row)

        result = await router.handle(player.id, "OBSERVE")
        assert said(result.text) == "NO GAME IN PROGRESS.", result.text

    asyncio.run(flow())
