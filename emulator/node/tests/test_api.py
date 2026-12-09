"""REST + WS contract tests (api-contract.md §2-3, §7) via Starlette TestClient."""

import asyncio
import json
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from screenhelp import answer, screen, send
from app.config import Settings
from app.main import create_app
from app.store import GameState, MemoryStore
from app.wire import CoreResponse

REPO = Path(__file__).resolve().parent.parent.parent.parent
REAL_BIN = REPO / "games"

needs_core = pytest.mark.skipif(
    not (REAL_BIN / "tictactoe" / "core" / "harness" / "bin" / "tictactoe").exists(),
    reason="core not built (run tools/import-programs.sh)",
)


@pytest.fixture()
def client():
    store = MemoryStore()
    app = create_app(settings=Settings(), store=store)
    c = TestClient(app)
    c.app_store = store
    return c


def make_session(client, surface="home-terminal"):
    r = client.post("/api/session", json={"surface": surface})
    assert r.status_code == 201
    return r.json()


def test_health(client):
    assert client.get("/health").json()["status"] == "ok"


def test_create_session_returns_token_and_link(client):
    body = make_session(client)
    assert set(body) == {"session_id", "token", "link_profile", "room_code", "system", "joshua"}
    assert body["link_profile"] == "dialup-300"
    assert body["room_code"] is None
    assert body["system"] is None


def test_create_session_unknown_surface_is_400(client):
    assert client.post("/api/session", json={"surface": "toaster"}).status_code == 400


def test_session_can_bind_a_system(client):
    r = client.post("/api/session", json={"surface": "home-terminal", "system": "reference"})
    assert r.status_code == 201
    assert r.json()["system"] == "reference"
    sid = r.json()["session_id"]
    assert client.get(f"/api/session/{sid}").json()["system"] == "reference"


def test_session_rejects_unknown_system(client):
    r = client.post("/api/session", json={"surface": "home-terminal", "system": "nope"})
    assert r.status_code == 400


def test_get_session_and_404(client):
    body = make_session(client, "norad-terminal")
    r = client.get(f"/api/session/{body['session_id']}")
    assert r.status_code == 200
    assert r.json()["surface"] == "norad-terminal"
    assert r.json()["defcon"] == 5
    assert client.get("/api/session/00000000-0000-0000-0000-000000000000").status_code == 404


def test_games_catalog_lists_all_sixteen(client):
    games = client.get("/api/games").json()
    assert len(games) == 16
    byid = {g["id"]: g for g in games}
    assert byid["tictactoe"]["status"] == "implemented"
    # Status mirrors the manifests on disk, so this test never goes stale
    # as catalog placeholders get implemented one PR at a time. A slot is
    # implemented whether flat or nested per interpretation (§8).
    games_dir = Path(__file__).resolve().parents[3] / "games"
    for gid, g in byid.items():
        on_disk = ((games_dir / gid / "harness" / "manifest.json").exists()
                   or any((games_dir / gid).glob("*/harness/manifest.json")))
        expected = "implemented" if on_disk else "placeholder"
        assert g["status"] == expected, f"{gid}: {g['status']} != {expected}"


def test_defcon_clearance_gating(client):
    body = make_session(client, "norad-terminal")
    sid = body["session_id"]
    # Anonymous clearance floor is 5: setting 5 is allowed, anything lower 403s.
    assert client.post(f"/api/session/{sid}/defcon", json={"level": 5}).status_code == 200
    assert client.post(f"/api/session/{sid}/defcon", json={"level": 2}).status_code == 403
    # A cleared user may go lower (bridge-side check per deployment.md D4).
    client.app_store.clearances["operator-1"] = 2
    client.app_store.sessions[sid].user_id = "operator-1"
    assert client.post(f"/api/session/{sid}/defcon", json={"level": 2}).status_code == 200
    assert client.post(f"/api/session/{sid}/defcon", json={"level": 1}).status_code == 403
    assert client.get(f"/api/session/{sid}").json()["defcon"] == 2


def test_defcon_validation_is_422(client):
    sid = make_session(client)["session_id"]
    assert client.post(f"/api/session/{sid}/defcon", json={"level": 9}).status_code == 422


class _AlwaysPlayingRunner:
    """Fake CoreRunner: every command reports a PLAYING game, deterministically,
    with no built binary needed — used for WS tests of the OBSERVE GTW gate."""

    async def run(self, game_id, command, state, move, timeout_s=None,
                  interp_dir=None) -> CoreResponse:
        return CoreResponse(game_id=game_id, state=state or "STATE",
                            display="ZULU 00:00  DEFCON 5", status="PLAYING", result=None)


def ws_envelope(session_id, payload, kind="input"):
    return json.dumps({"v": 1, "session": session_id, "seq": 0, "kind": kind,
                       "link": "client", "payload": payload, "eom": True})


def test_ws_rejects_bad_token(client):
    from starlette.websockets import WebSocketDisconnect

    sid = make_session(client)["session_id"]
    # The server closes before accepting; TestClient raises at connect time.
    with pytest.raises(WebSocketDisconnect) as exc:
        with client.websocket_connect(f"/ws/session/{sid}?token=forged"):
            pass
    assert exc.value.code == 4401


@needs_core
def test_ws_full_exchange_list_games_and_play(client):
    body = make_session(client)
    sid, token = body["session_id"], body["token"]
    with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        # The system speaks first: the film's LOGON:, as an output frame — it
        # is text on the screen, with the cursor left two spaces after it.
        greet = json.loads(ws.receive_text())
        assert (greet["kind"], greet["payload"]) == ("output", "LOGON:  ")
        # ...and then the turn marker, its own frame, after the output frame
        # for the same turn. This is the only wire-level assertion of that
        # ordering in the suite (test_monitor.py only ever sees RouteResult).
        # It says the far end is reading a line, and carries no text: there
        # is no prompt for a terminal to draw, at the door or past it.
        mark = json.loads(ws.receive_text())
        assert (mark["kind"], mark["payload"]) == ("prompt", "ECHO")

        send(ws, "Joshua")
        # The screen is cleared (form feed) and the greeting stands alone,
        # with a line skipped and the cursor under it.
        assert answer(ws) == ("\fGREETINGS PROFESSOR FALKEN.\n\n", "ECHO")

        send(ws, "List Games")
        listing, mark = answer(ws)
        assert "GLOBAL THERMONUCLEAR WAR" in listing
        assert mark == "ECHO"

        send(ws, "NEW tictactoe")
        opening, mark = answer(ws)
        assert "ONE OR TWO PLAYERS?" in opening
        # Attached to the game — and nothing says so but the game: no [TTT]>
        # tag, no usage line. The cursor waits where the game stopped.
        assert opening.endswith("PLEASE LIST NUMBER OF PLAYERS:  ")
        assert mark == "ECHO"

        # The film's finale order: number of players, then side, then a cell.
        send(ws, "1")
        assert "X OR O?" in screen(ws)
        send(ws, "X")
        screen(ws)  # empty grid

        send(ws, "5")
        board = screen(ws)
        # WOPR replied: an X (a letter at its centre) and an O (strokes).
        assert "X" in board and "'-----'" in board


@needs_core
def test_ws_reassembles_chunked_input(client):
    body = make_session(client)
    sid, token = body["session_id"], body["token"]
    with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        screen(ws)  # LOGON:
        send(ws, "JOSHUA")
        assert "GREETINGS PROFESSOR FALKEN." in screen(ws)
        for i, (chunk, eom) in enumerate([("LIST ", False), ("GAMES", True)]):
            ws.send_text(json.dumps({"v": 1, "session": sid, "seq": i, "kind": "input",
                                     "link": "client", "payload": chunk, "eom": eom}))
        assert "FALKEN'S MAZE" in screen(ws)


def test_ws_resync_does_not_regreet_an_authenticated_session(client):
    """A relay resync reconnects the same session (engine repo #54): the LOGON:
    greeting belongs only to a line that hasn't opened the backdoor yet."""
    body = make_session(client)
    sid, token = body["session_id"], body["token"]
    with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        assert screen(ws) == "LOGON:  "
        send(ws, "JOSHUA")
        assert "GREETINGS PROFESSOR FALKEN." in screen(ws)
    # Simulated RESYNC: a new WS connection for the same, still-authenticated
    # session. Nothing is printed — only the marker that the line is
    # listening — and the next thing on the screen answers our input.
    with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        assert answer(ws) == ("", "ECHO")
        send(ws, "LIST GAMES")
        out = screen(ws)
        assert "LOGON:" not in out
        assert "GLOBAL THERMONUCLEAR WAR" in out


def test_ws_fresh_session_still_gets_the_logon_greeting_on_reconnect(client):
    """The counterpart: an UNauthenticated session that reconnects is still
    greeted — suppression keys off the backdoor, not off connection count."""
    body = make_session(client)
    sid, token = body["session_id"], body["token"]
    with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        assert screen(ws) == "LOGON:  "
    with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        assert screen(ws) == "LOGON:  "


def test_ws_greets_an_operator_again_after_a_restart():
    """The greeting and the door must agree. The attachment lives in memory and
    does not survive the process; the store's `user_id` does. Greeting by the
    store while answering from memory left a reconnected operator ungreeted and
    every command answering --CONNECTION TERMINATED--."""
    settings = Settings(wopr_operators="NORAD-3:TIGERTEAM:3")
    store = MemoryStore()  # the store outlives the process; the router does not

    with TestClient(create_app(settings=settings, store=store)) as c:
        body = make_session(c, "norad-terminal")
        sid, token = body["session_id"], body["token"]
        with c.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
            assert screen(ws) == "LOGON:  "
            send(ws, "LOGON NORAD-3")
            # The access code is asked for as a prompt, and marked unechoed by
            # W.O.P.R. itself — the terminal masks it on that say-so alone.
            assert answer(ws) == ("ACCESS CODE:  ", "NOECHO")
            send(ws, "TIGERTEAM")
            assert "CLEARANCE ACCEPTED" in screen(ws)

    # Redeploy: a new app over the same store, so user_id survives and the
    # attachment does not.
    with TestClient(create_app(settings=settings, store=store)) as c2:
        with c2.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
            assert screen(ws) == "LOGON:  "
            send(ws, "SITREP")
            # ...and the door agrees with the greeting it just gave. On the
            # leased console the line stays up and the operator is asked again.
            refused = screen(ws)
            assert "--CONNECTION TERMINATED--" in refused
            assert refused.endswith("\nLOGON:  ")


def test_events_shows_the_machine_call_from_the_operator_console():
    """A machine that calls in discloses where it called from on a
    `trunk-call` leg — the machine end, where nobody ever types EVENTS. The
    record of who called is the installation's, so it is logged against the
    exchange and an operator console reads it back (#88). The real writer
    (the ORIGIN control frame) against the real reader; the machine leg's own
    typed lines stay its own (E10's session isolation)."""
    # The machine surfaces are internal (#74): the relay mints them with the
    # bridge's token, on the POST and on the WS alike.
    auth = {"x-wopr-internal-token": "bridge-secret"}
    settings = Settings(wopr_operators="NORAD-3:TIGERTEAM:3", internal_token="bridge-secret")
    store = MemoryStore()

    with TestClient(create_app(settings=settings, store=store)) as c:
        r = c.post("/api/session", json={"surface": "trunk-call"}, headers=auth)
        assert r.status_code == 201, r.text
        leg = r.json()
        with c.websocket_connect(
                f"/ws/session/{leg['session_id']}?token={leg['token']}",
                headers=auth) as machine:
            machine.send_text(ws_envelope(leg["session_id"], "ORIGIN world 1 slot PANAM",
                                          kind="control"))
            # A control frame answers nothing; the knock after it proves the
            # host has read the frame before the console looks.
            machine.send_text(ws_envelope(leg["session_id"], "HELLO"))
            assert "--CONNECTION TERMINATED--" in json.loads(machine.receive_text())["payload"]

        console = make_session(c, "norad-terminal")
        sid, token = console["session_id"], console["token"]
        with c.websocket_connect(f"/ws/session/{sid}?token={token}", headers=auth) as ws:
            assert screen(ws) == "LOGON:  "
            send(ws, "LOGON NORAD-3")
            assert answer(ws) == ("ACCESS CODE:  ", "NOECHO")
            send(ws, "TIGERTEAM")
            assert "CLEARANCE ACCEPTED" in screen(ws)
            send(ws, "EVENTS")
            events = screen(ws)
        assert "ROUTE   SYSTEM  ORIGIN WORLD 1 SLOT PANAM" in events
        assert "TEXT HELLO" not in events  # the machine leg's own rows are its own
        assert "TIGERTEAM" not in events  # redaction holds (E10)


def test_ws_operator_reconnect_in_same_process_is_not_regreeted():
    """The counterpart to the restart case above: a resync *within* the same
    process keeps the router's in-memory attachment, so the door already
    admits the operator's commands. Greeting by `is_authenticated` (which
    only the JOSHUA backdoor sets) would flash a bogus LOGON: here even
    though the door says the operator is in — norad-terminal auto-reconnects
    on every close, so this is a live path, not a hypothetical one."""
    settings = Settings(wopr_operators="NORAD-3:TIGERTEAM:3")
    store = MemoryStore()

    with TestClient(create_app(settings=settings, store=store)) as c:
        body = make_session(c, "norad-terminal")
        sid, token = body["session_id"], body["token"]
        with c.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
            assert screen(ws) == "LOGON:  "
            send(ws, "LOGON NORAD-3")
            assert answer(ws) == ("ACCESS CODE:  ", "NOECHO")
            send(ws, "TIGERTEAM")
            assert "CLEARANCE ACCEPTED" in screen(ws)

        # Resync: a new WS connection for the same session, same process —
        # the router's attachment (NORAD_OPS) survives this, unlike a restart.
        with c.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
            assert answer(ws) == ("", "ECHO")   # nothing printed: not asked again
            send(ws, "SITREP")
            out = screen(ws)
            assert "LOGON:" not in out
            assert "SITREP NORAD-3" in out


def test_ws_dialup_observe_gtw_is_refused(client):
    """A dialup-300 link can't carry the 2.5s telemetry feed (fidelity-notes.md);
    OBSERVE GTW must be refused, not gated later, and never reach the hub."""
    body = make_session(client)  # home-terminal -> dialup-300
    sid, token = body["session_id"], body["token"]
    with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        screen(ws)  # LOGON:
        send(ws, "OBSERVE GTW")
        assert screen(ws).strip() == "FEED NOT AVAILABLE ON THIS LINE"


def test_ws_leased_9600_observe_gtw_is_not_refused(monkeypatch):
    """The counterpart to the dialup refusal: a leased-9600 link is allowed
    the feed and gets real GTW-FEED frames, not the refusal text."""
    import app.main as main_module

    real_hub_cls = main_module.GtwRoomHub
    monkeypatch.setattr(
        main_module, "GtwRoomHub",
        lambda *args, **kw: real_hub_cls(*args, **{**kw, "interval_s": 0.02,
                                                   "idle_grace_s": 0.2}),
    )
    store = MemoryStore()
    app = create_app(settings=Settings(), store=store, runner=_AlwaysPlayingRunner())
    client = TestClient(app)
    body = client.post("/api/session", json={"surface": "norad-terminal"}).json()
    sid, token = body["session_id"], body["token"]
    asyncio.run(store.upsert_game(GameState(sid, "gtw", "STATE", "PLAYING", 1)))

    with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        screen(ws)  # LOGON:
        ws.send_text(ws_envelope(sid, "OBSERVE GTW"))
        out = json.loads(ws.receive_text())
        assert out["payload"].strip() != "FEED NOT AVAILABLE ON THIS LINE"
        # What the machine is doing comes first (machinestatus.py), then the feed.
        assert out["payload"].startswith("WOPR-STATUS ")
        out = json.loads(ws.receive_text())
        assert "GTW-FEED" in out["payload"]


def test_game_state_endpoint_404s_without_active_game(client):
    sid = make_session(client)["session_id"]
    assert client.get(f"/api/games/tictactoe/state/{sid}").status_code == 404
    assert client.get(f"/api/games/nope/state/{sid}").status_code == 404


def test_create_room_returns_short_code(client):
    r = client.post("/api/room")
    assert r.status_code == 201
    body = r.json()
    assert set(body) == {"room_code"}
    assert len(body["room_code"]) == 6
    assert body["room_code"] == body["room_code"].upper()


def test_get_room_metadata(client):
    code = client.post("/api/room").json()["room_code"]
    r = client.get(f"/api/room/{code}")
    assert r.status_code == 200
    assert r.json()["room_code"] == code
    assert client.get("/api/room/ZZZZZZ").status_code == 404


def test_session_can_join_existing_room(client):
    room = client.post("/api/room").json()["room_code"]
    r = client.post("/api/session", json={"surface": "norad-terminal", "room_code": room.lower()})
    assert r.status_code == 201
    body = r.json()
    assert body["room_code"] == room
    sid = body["session_id"]
    assert client.get(f"/api/session/{sid}").json()["room_code"] == room


def test_session_with_unknown_room_creates_it(client):
    r = client.post("/api/session", json={"surface": "home-terminal", "room_code": "AAAAAA"})
    assert r.status_code == 201
    assert r.json()["room_code"] == "AAAAAA"
    assert client.get("/api/room/AAAAAA").status_code == 200


def test_session_join_advances_room_last_seen(client):
    """Joining an existing room must touch its last_seen_at (#44) — one cheap
    write per join, so idle-room reaping has a truthful timestamp to work from."""
    room = client.post("/api/room").json()["room_code"]
    stale = "2020-01-01T00:00:00+00:00"
    client.app_store.rooms[room].last_seen_at = stale
    r = client.post("/api/session", json={"surface": "home-terminal", "room_code": room})
    assert r.status_code == 201
    assert client.app_store.rooms[room].last_seen_at != stale


def test_session_rejects_malformed_room_code(client):
    r = client.post("/api/session", json={"surface": "home-terminal", "room_code": "../bad"})
    assert r.status_code == 400


def test_generated_room_codes_span_full_alphabet(client):
    # Codes must draw from all of ROOM_ALPHABET, not just its hex subset:
    # 200 codes = 1200 chars, so letters beyond 'F' are a statistical certainty.
    async def gen():
        return [(await client.app_store.create_room()).code for _ in range(200)]

    chars = set("".join(asyncio.run(gen())))
    assert any(ch > "F" for ch in chars)


def test_create_room_with_explicit_code_is_idempotent(client):
    assert client.post("/api/room", json={"room_code": "BBBBBB"}).status_code == 201
    created = client.get("/api/room/BBBBBB").json()["created_at"]
    r = client.post("/api/room", json={"room_code": "BBBBBB"})
    assert r.status_code == 201
    assert r.json()["room_code"] == "BBBBBB"
    assert client.get("/api/room/BBBBBB").json()["created_at"] == created


def test_logon_banner_rides_above_the_prompt():
    """A trunk host's BRIDGE_LOGON_BANNER shows above LOGON:, a line skipped
    between them; unset (the default) leaves the prompt bare."""
    import dataclasses
    store = MemoryStore()
    settings = dataclasses.replace(Settings(), logon_banner="GREETINGS FROM SAO PAULO")
    c = TestClient(create_app(settings=settings, store=store))
    body = c.post("/api/session", json={"surface": "home-terminal"}).json()
    sid, token = body["session_id"], body["token"]
    with c.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        greet = json.loads(ws.receive_text())["payload"]
    # Exact, not substring: the banner rides *above* an otherwise untouched
    # prompt, each on its own line. A substring check passes just as happily
    # when the banner lands beside LOGON: or swallows its newline (#164).
    assert greet == "GREETINGS FROM SAO PAULO\n\nLOGON:  "
    # default: no banner, bare prompt
    c2 = TestClient(create_app(settings=Settings(), store=MemoryStore()))
    b2 = c2.post("/api/session", json={"surface": "home-terminal"}).json()
    with c2.websocket_connect(f"/ws/session/{b2['session_id']}?token={b2['token']}") as ws:
        greet2 = json.loads(ws.receive_text())["payload"]
    assert greet2 == "LOGON:  "


def test_the_system_speaks_first_with_the_bare_logon_prompt(client):
    """S4-01, the film's opening beat: the caller types nothing and the machine
    speaks — WOPR answers a fresh line with LOGON: before any input.

    Pinned to the byte, not to a substring (real-wopr#164). The beat is not
    "the word LOGON appears somewhere": it is one output frame carrying exactly
    "LOGON:  " — the word, the colon, and the two spaces the film leaves before
    what David types on the same line. No line feed in front of it (the
    terminal clears the screen when the call connects, so it stands at the top
    of the tube) and none behind it (a line feed there is what used to strand
    the cursor a row below the question). Nothing else above it on the main
    exchange, where no BRIDGE_LOGON_BANNER is set.

    The word comes from the executive (wopr/monitor.f, ANSWER, answers
    CONNECT with PROMPT LOGON:), not from this layer; this pins what reaches
    the wire.

    This lives here and not in real-wopr's film evals by necessity: the
    greeting crosses the WS layer, and run_evals.py drives the Router
    in-process and never opens a socket. Ledger row S4-01 records the split.
    """
    body = make_session(client)
    sid, token = body["session_id"], body["token"]
    with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        greet = json.loads(ws.receive_text())
    assert greet["kind"] == "output"
    assert greet["payload"] == "LOGON:  "


def test_a_refused_logon_ends_the_call(client):
    """The film's front door: IDENTIFICATION NOT RECOGNIZED BY SYSTEM,
    --CONNECTION TERMINATED--, and the connection is terminated. The refusal
    is the last thing on the line — no prompt after it, no marker — and the
    socket closes behind it, so the comms layer plays it out and announces
    the lost carrier. The visitor is back at their own machine."""
    from starlette.websockets import WebSocketDisconnect

    body = make_session(client)
    sid, token = body["session_id"], body["token"]
    with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        assert screen(ws) == "LOGON:  "
        send(ws, "000001")
        refusal = json.loads(ws.receive_text())
        assert refusal["kind"] == "output"
        assert refusal["payload"] == ("\nINDENTIFICATION NOT RECOGNIZED BY SYSTEM\n"
                                      "--CONNECTION TERMINATED--")
        with pytest.raises(WebSocketDisconnect) as exc:
            ws.receive_text()
        assert exc.value.code == 1000


def test_the_front_door_is_spaced_like_the_films(client):
    """LOGON:  Help Logon / HELP NOT AVAILABLE / LOGON:  Help Games / the
    definition / List Games on a bare line / the list — line for line what
    the film's screen shows, typed in the case David types it."""
    body = make_session(client)
    sid, token = body["session_id"], body["token"]
    with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        assert screen(ws) == "LOGON:  "
        send(ws, "Help Logon")
        # A line skipped, the answer, two skipped, and the door asks again.
        assert screen(ws) == "\nHELP NOT AVAILABLE\n\n\nLOGON:  "
        send(ws, "Help Games")
        # The film does not ask again here: a bare cursor, two lines down.
        assert screen(ws) == ("\n'GAMES' REFERS TO MODELS, SIMULATIONS AND GAMES\n"
                              "WHICH HAVE TACTICAL AND STRATEGIC APPLICATIONS.\n\n\n")
        send(ws, "List Games")
        listing = screen(ws)
        assert listing.startswith("\nFALKEN'S MAZE\nBLACK JACK\n")
        assert listing.endswith("\n\nGLOBAL THERMONUCLEAR WAR\n\n")


def test_a_system_sign_off_does_not_announce_the_drop_itself(client, monkeypatch):
    """One NO CARRIER per hang-up (real-wopr-programs#49).

    Dialling a period system and signing off printed NO CARRIER twice, with a
    stray blank line between. The two came from different layers: this one,
    which announced the drop as ordinary output text, and the comms layer,
    which sends a control NO CARRIER out of band the moment this socket closes
    (relay/src/server.ts, issue #88 — covered by relay/tests/server.test.ts).

    Comms wins that argument. It is the only thing that connects to this
    endpoint (D3, enforced above by the internal token), so its announcement
    is on every path a visitor can take, and `sendImmediate` gets it past the
    300-baud queue that teardown discards. A shaped frame from here has no
    such guarantee — and on an uncapped link it would arrive as a *second*
    signal, which the terminal renders as a second announcement.

    Note the fix is emphatically not to have the terminal grep transcript text
    for "NO CARRIER": a system that merely printed those words would trip it.

    So the node closes and says nothing.

    Both drop paths are driven here — the CONNECT that never comes up, and the
    sign-off mid-session, which is the one a visitor actually reproduces by
    dialling a system and typing SO.
    """
    from app import main as main_mod
    from app.session_turn import TurnResult

    def drive(sign_off_after_connect: bool):
        async def turn(runner, frames, command, user_input=None, **kwargs):
            if command == "CONNECT" and sign_off_after_connect:
                return TurnResult(display="PANAMAC READY", prompt="READY:",
                                  line="UP", frames=[])
            return TurnResult(display="PANAMAC OFF", prompt=None, line="DROP", frames=[])

        monkeypatch.setattr(main_mod, "run_session_turn", turn)
        r = client.post("/api/session",
                        json={"surface": "home-terminal", "system": "reference"})
        sid, token = r.json()["session_id"], r.json()["token"]
        seen = []
        with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
            if sign_off_after_connect:
                seen.append(json.loads(ws.receive_text()))   # PANAMAC READY
                seen.append(json.loads(ws.receive_text()))   # prompt
                ws.send_text(json.dumps({"v": 1, "session": sid, "seq": 0,
                                         "kind": "input", "link": "dialup-300",
                                         "payload": "SO", "eom": True}))
            try:
                while True:
                    seen.append(json.loads(ws.receive_text()))
            except Exception:
                pass
        return seen

    for sign_off in (False, True):
        frames = drive(sign_off)
        assert not [f for f in frames if "NO CARRIER" in f["payload"]], \
            "the node must leave carrier loss to comms (sign_off=%s): %r" % (sign_off, frames)
        # The line still drops, and the system's own parting words still arrive.
        assert any(f["kind"] == "output" and "PANAMAC OFF" in f["payload"] for f in frames), \
            "sign_off=%s: %r" % (sign_off, frames)


# --- a fault the visitor cannot act on drops the line cleanly (#99) ----------
#
# Two adjacent paths in ws_session answer the same question: what to do when
# the period binary behind a turn is missing or will not parse. The system-bound
# path always logged and closed; the executive path let ExecutiveUnavailable
# escape, closing the socket with a 500. They now agree — clean drop, one log
# line, one EVENTS row — and these tests pin the agreement from both sides.

def _drop_events(client, sid):
    return [e for e in client.app_store.events
            if e["session_id"] == sid and e["payload"].get("event") == "line-dropped"]


def test_ws_a_missing_executive_drops_the_line_cleanly_and_leaves_an_event(client):
    from starlette.websockets import WebSocketDisconnect

    from app.systemrunner import SystemFault

    async def missing(*args, **kwargs):
        raise SystemFault(None, "no binary for system 'wopr'")

    body = make_session(client)
    sid, token = body["session_id"], body["token"]
    with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        assert screen(ws) == "LOGON:  "
        client.app.state.router._exec.run = missing
        send(ws, "HELLO")
        # A clean close, not a server-side exception surfacing through the
        # socket: TestClient re-raises anything that escapes the endpoint.
        with pytest.raises(WebSocketDisconnect) as exc:
            ws.receive_text()
        assert exc.value.code == 1000

    rows = _drop_events(client, sid)
    assert len(rows) == 1
    assert rows[0]["kind"] == "route" and rows[0]["actor"] == "system"
    assert rows[0]["payload"]["cause"] == "executive-unavailable"
    assert rows[0]["payload"]["at"] == "INPUT"
    assert "no binary for system 'wopr'" in rows[0]["payload"]["detail"]


def test_ws_an_executive_missing_when_the_line_comes_up_drops_it_too(client):
    """LOGON: is the executive's to print now, so an executive that is not
    there is found out the moment the line comes up — and handled the same
    way: a clean close and one EVENTS row, never a dead socket."""
    from starlette.websockets import WebSocketDisconnect

    from app.systemrunner import SystemFault

    async def missing(*args, **kwargs):
        raise SystemFault(None, "no binary for system 'wopr'")

    client.app.state.router._exec.run = missing
    body = make_session(client)
    sid, token = body["session_id"], body["token"]
    with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        with pytest.raises(WebSocketDisconnect) as exc:
            ws.receive_text()
        assert exc.value.code == 1000

    rows = _drop_events(client, sid)
    assert len(rows) == 1
    assert rows[0]["payload"]["cause"] == "executive-unavailable"
    assert rows[0]["payload"]["at"] == "CONNECT"


def test_ws_a_system_that_cannot_connect_drops_the_line_and_leaves_an_event(client):
    from starlette.websockets import WebSocketDisconnect

    from app.systemrunner import SystemFault

    async def missing(*args, **kwargs):
        raise SystemFault(None, "no binary for system 'reference'")

    client.app.state.system_runner.run = missing
    r = client.post("/api/session", json={"surface": "home-terminal", "system": "reference"})
    sid, token = r.json()["session_id"], r.json()["token"]
    with client.websocket_connect(f"/ws/session/{sid}?token={token}") as ws:
        with pytest.raises(WebSocketDisconnect) as exc:
            ws.receive_text()
        assert exc.value.code == 1000

    rows = _drop_events(client, sid)
    assert len(rows) == 1
    assert rows[0]["payload"]["system"] == "reference"
    assert rows[0]["payload"]["cause"] == "fault"
    assert rows[0]["payload"]["at"] == "CONNECT"
