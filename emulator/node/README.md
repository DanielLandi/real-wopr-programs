# emulator/node — the node host

**Tech:** Python + FastAPI. To run the whole machine, use `make play` at the pack root; this
page is for working on the node host itself.

The execution wrapper and connection monitor. Per request it: loads `game_state` from the store
(Postgres/Neon or in-memory), spawns the short-lived Fortran core (stdin→stdout), persists the new state, and **attaches**
each session to exactly one program — a game, Joshua (Claude API), or NORAD ops — so every
non-reserved line goes there until the attachment ends. Owns all database and Anthropic access.
Stateless: no in-memory game state.

## Layout

```
emulator/node/
├── app/     # routing, subprocess runner, postgres + claude clients, config
└── tests/   # contract tests; deterministic routing tests that stub Joshua
```

## Status

**Implemented.** All of api-contract.md: REST (session lifecycle, catalog, game state,
clearance-gated DEFCON), the WS stream, the attachment-based connection monitor, the D2
subprocess runner (pool 4, bounded queue, 2 s SIGKILL timeout -> defined error frame), event
logging, and both Joshua engines.

Key wiring facts:

- **Store:** `DATABASE_URL` set => PostgresStore (plain Postgres, Neon in production).
  Unset => MemoryStore (dev/tests). Schema lives at `emulator/node/db/migrations/`,
  applied forward-only in deployment.
- **Joshua:** `JOSHUA_ENGINE` picks the default dialogue processor: `lisp` (the default —
  the period Falken Dialogue Processor in `joshua/`, used when its binary is built), `claude`
  (needs `ANTHROPIC_API_KEY` and the `prod` extra: the canonical persona prompt, `start_game`
  tool, prompt caching, 300-token cap, 15 s timeout + one retry, a per-session exchange cap),
  or `scripted`, the 1983 keyword engine that is always present and backs the others up.
- **WS auth (D3/D4):** `/ws/session/{id}` checks the `x-wopr-internal-token` header (comms
  layer only) and the HMAC session token from `POST /api/session`. In deployment the ingress
  never routes `/ws/*` — the era constraints cannot be bypassed.
- **Session auth (#74):** `POST /api/session` authenticates nobody, deliberately — every
  visitor surface is one a stranger is supposed to open, and a minted session lands at
  `LOGON:` paced at that surface's baud. The exception is `INTERNAL_SURFACES`
  (`trunk-call`, `trunk-caller`): the machine ends of a machine call are behind the front
  door on connect and run at profile `off`, so they require the same
  `x-wopr-internal-token` header, and only they do. With `BRIDGE_INTERNAL_TOKEN` unset the
  two machine surfaces are refused outright (`400 unknown surface`) and startup logs a
  warning — unlike the WS guard above, this endpoint has no second factor to fall back on.
- **WOPR plays itself:** after a human move that leaves the game PLAYING, the node host
  invokes the engine side automatically (`MOVE` with INPUT omitted — see `PACK.md`
  §Wire protocols).

## Run

```bash
cd emulator/node
python3 -m venv .venv && . .venv/bin/activate
pip install -e ".[dev]"          # + ".[prod]" for postgres/anthropic clients
pytest                            # program-spawning paths need `make build` at the pack root
uvicorn app.main:create_app --factory --port 8000 --loop asyncio   # the module exposes the factory, not an instance
```

Modules gated on a `prod` client skip on a plain `[dev]` install, and say so.
CI's `node` job installs `[dev,prod]` and sets `WOPR_REQUIRE_PROD_EXTRAS=1`, which
turns a missing `prod` extra into a refusal to run at all rather than a silent
skip — set it locally too if you want the same guarantee.
