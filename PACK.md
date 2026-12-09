# The WOPR Program Pack format

A **pack** is a collection of period-language programs that a W.O.P.R. engine can build, test,
and host. This repository is one pack; you can publish your own.

## A program

Each program is a directory with its **source at the top** and a `harness/` beside it:

```
<category>/<id>/
  <source files>          # the program, in a period language
  data/                   # optional: fixed-width flat data files, read-only
  harness/
    manifest.json         # metadata (below)
    build.sh              # builds the source -> harness/bin/<binary>
    tests/                # golden fixtures: NN.in reproduces NN.out byte-for-byte
```

- `build.sh` runs from its own directory, reads the source from `..`, and writes an executable
  to `bin/<binary>`. Interpreted or emulated programs (BASIC, 6502) ship a small wrapper as
  `bin/<binary>` that runs the source under its interpreter or emulator.
- A `build.sh` may also link members the pack shares between programs. Here the Fortran games
  link the game library `games/lib/woprlib.f`, the executive and the console link the SYSTEM/1
  library `wopr/lib/sys1lib.f`, and all of them link `wopr/lib/chrlib.f`, the character
  routines both libraries use. So `games/` and `norad/` build only beside `wopr/`.
- A **game slot with several interpretations** nests one complete program per reconstruction —
  `games/<id>/<interpretation>/` with this same layout inside each — instead of the flat
  `games/<id>/`. See CONTRIBUTING.md "Reinterpret an existing game".
- A program may keep committed, read-only **data files** under `data/` — fixed-width flat
  records, the era's file technology — and re-read them at every spawn. The program never
  writes them (mutations travel in the `STATE` block like everything else), nothing outside
  the program knows their layout, and because they are committed bytes they do not disturb
  determinism. A program whose binary is not a wrapper script ships one anyway, chdir-ing to
  the program folder so relative paths resolve wherever the host spawns it from.
- The built `bin/<binary>` reads **one request frame** on stdin and writes **one response
  frame** on stdout, then exits. It keeps no state between calls — any state travels in the
  frames. A rule violation writes a well-formed error frame and exits non-zero.
- Determinism is required: the same request bytes must produce the same response bytes. No wall
  clock, no unseeded randomness — seed any randomness from the request.

## manifest.json

```json
{
  "id": "hearts",
  "title": "HEARTS",
  "binary": "hearts",
  "language": "fortran"
}
```

`id`, `title`, and `binary` are required. Games add `players`, an optional `input_syntax`,
and an `abbrev`. Neither of those two is shown on the terminal any more: the film prints
no mode tag in front of the cursor and no usage line under a game's opening screen, so the
monitor prints neither. They remain a catalog entry's own description of itself.

A game does not declare how to recognise its own moves. The terminal is attached to
one program at a time, so while a game is running everything typed goes to it.
Systems add their own fields. The engine reads the manifest to route and present the
program.

### `node` — becoming an endpoint

A program that is not just something another program runs, but a machine you can *reach*,
adds a `node` block. It says which networks the program answers on, what address it answers
at, what it runs locally, which peers it may call, and which programs it may hand the
terminal to. This is `systems/school-mon` — the school district's login monitor, which
answers the phone and runs the records program for whoever gets past it:

```json
"node": {
  "networks": {
    "pstn": { "address": "(206) 555-0142", "protocol": "SYSTEM/1" },
    "bus":  { "address": "SCHOOL-MON",     "protocol": "SYSTEM/1" }
  },
  "execs": ["school"],
  "peers": ["school-ada"]
}
```

That is the block as it ships, verbatim. Everything below `networks` is optional
and defaults to the quiet answer, so a real manifest declares only what it
actually claims — spelling the defaults out would teach a house style the pack
does not use.

| Field | Meaning |
| --- | --- |
| `networks` | Which networks this answers on, and at what address. Networks are declared once in `pack.json`. |
| `mounts` | Program ids or globs (`games/*`) this node runs locally, as subprocesses. |
| `peers` | Node ids this may `CALL` — ask a question of, mid-turn, and be resumed with the answer. `systems/school` declares `"peers": ["school-db"]`. A node with no `peers` cannot make calls at all. |
| `execs` | Program ids this may `EXEC` — *hand the terminal to*, rather than ask. The program taking over owns the session until it says `LINE RETURN`, and never learns it was exec'd. A program id here need not be a node: an exec'd program is run by whoever is serving the call, not dialled. Undeclared targets are rejected before anything runs. See [`docs/systems.md` §2.6](https://github.com/DanielLandi/real-wopr/blob/main/docs/systems.md) for the wire format and the return stack. |
| `state` | `ephemeral` (default) or `persistent`. `persistent` makes the host own this program's `STATE` between calls — what a data store needs. |
| `callable_by` | Node ids permitted to call this one. Omit for "anyone sharing a network". |

`peers` and `execs` are different verbs and are checked separately: `CALL` gets you an answer
and keeps the terminal, `EXEC` gives the terminal away.

**A program with no `node` block is not a node** — it is somebody's mount. The games are
mounts: `GTW` is not something you dial, it is something W.O.P.R. runs for you. The other end
of that is `wopr/harness/manifest.json`, which declares the composite host itself: a phone
number on `pstn`, a hostname on `norad`, `mounts` for the games, Joshua and the console, and
`reference` as a peer. Every node declares itself this way; `pack.json` holds only the
networks, and a `nodes` key there is a validation error (`pack-nodes`) — there is no second
place to declare a node, and no waiting room for one without period source.

A node's declaration is checked before anything runs: unknown networks, duplicate addresses,
unknown or unreachable peers, undeclared `EXEC` targets, empty mount globs and cycles are all
rejected.

## The executive

`wopr/` is the pack's fourth category and holds exactly one program: **the W.O.P.R. executive**,
the connection monitor that owns a terminal session. It has the same layout as any other program
— source at the top, `harness/{manifest.json,build.sh,tests/}` beside it — and is built,
golden-tested and packaged like one. What makes it different is only what it decides: the front
door, what the terminal is attached to, the reserved words, and W.O.P.R.'s own voice. It speaks
SYSTEM/1 and reaches the games and the dialogue processor with `CALL`.

## The operator console

`norad/` is the fifth category and also holds one program: **NORAD operations**, the console a
`norad-terminal` session is attached to once its roster logon is accepted. It is observational —
it displays what W.O.P.R. is doing (`SITREP`, `TRACKS`, `EVENTS`), commands the machine
(`SET DEFCON n`), and refuses to `CEASE RANDOM FUNCTION` while a simulation runs — and it never
attaches to a game, so it never loses those instruments. Joshua is not present there. The
executive hands it each line with `CALL norad` and prints its answer; the console in turn asks the
host for the three things it cannot do alone (`radar`, `journal`, `defcon`). Its language is
FORTRAN 77, with the approximation stated at the top of `norad/main.f`: JOVIAL J73 is the
historically correct language for NORAD command and control, and no maintained compiler for it
handles character data. It is linked with the executive's SYSTEM/1 service library,
`wopr/lib/sys1lib.f`, and with `wopr/lib/chrlib.f`, so `norad/` builds only beside `wopr/`.

## Wire protocols

A program speaks exactly one line-oriented ASCII protocol, named in `pack.json`:

- **WOPR/1** — the games. `WOPR/1 <id> <NEW|MOVE|QUERY>` in; opaque state + display + status out.
- **SYSTEM/1** — the dial-in systems and the executive. `SYSTEM/1 <id> <CONNECT|INPUT>` in;
  state + display out. The executive also takes `TICK`: the host's clock, which moves a war
  the terminal is attached to without anything typed (the programs keep no time).
- **JOSHUA/1** — the dialogue engine. A `CHAT` frame carrying the conversation `HISTORY` in; a
  reply out.

The protocols are designed so a golden fixture pair (`NN.in` / `NN.out`) fully specifies a turn.
They are documented in full in the engine's docs, linked from [realwopr.ai](https://realwopr.ai).

### Asking another program for something

A program may end a turn by asking its host to reach **one peer**, and will be re-invoked with
the answer. `WOPR/1` and `SYSTEM/1` both carry it:

```
CALL <peer> <n>              <- last block of a response, before STATUS / LINE
<n payload lines>

REPLY <peer> <status> <n>    <- last block of the next request, before END
<n payload lines>
```

- The payload is **opaque to the harness**, exactly as `STATE` is. Only the two programs
  understand it.
- At most one `CALL` per response. A program needing two answers asks twice — which keeps the
  state machine explicit and the fixtures readable.
- `<status>` is `OK`, `FAIL` or `TIMEOUT`. Programs **must** handle the failure cases: a
  subsystem being down was an ordinary Tuesday in 1983, and the honest behaviour is a period
  error message, not a hang.
- The host bounds a turn at 4 chained calls; cycles are rejected earlier, when the topology is
  validated.
- A `CALL` may not accompany `LINE DROP` (SYSTEM/1) or a terminal `STATUS` (WOPR/1) — a
  continuation needs something to resume into.

This is the shape a 1983 transaction programmer actually wrote: the program ends, and the
monitor restarts it with its saved context when the answer arrives. `STATE` is the COMMAREA. In
bwBASIC it is a `PRINT "CALL ..."` and a branch on a phase tag; in COBOL a `DISPLAY` plus an
`EVALUATE` on a field saved into the state block. `echo frame | ./binary` still works with
nothing else running, and a golden fixture just carries a canned `REPLY`.

`systems/school-db` is the worked example — the school district's records as a separate
program, reached over the local bus rather than a phone line.

### Telling a program what it cannot know

A SYSTEM/1 request may carry one optional `FACTS` block, after `INPUT` and
before any `REPLY`:

```
FACTS 4
GAME GTW IMPLEMENTED TRAILING GLOBAL THERMONUCLEAR WAR
GAMEROW GTW PLAYING 4
DEFCON 5
SURFACE HOME-TERMINAL
```

Card images, counted like `STATE`, carrying what the program cannot know for
itself: durable state that other surfaces share and can change behind its back.
They are sent **every turn** rather than seeded once, so a program never decides
from a cached copy of something that has since moved, and stays a pure function
of `(frame, STATE)`. The block's contents are between the host and that one
program; a program that ignores it parses exactly as it did before the block
existed.

### Telling the instruments what the terminal does not show

A WOPR/1 response may carry one optional `FEED` block, right after `DISPLAY`
and before any `CALL`:

```
DISPLAY 0                <- what the player's terminal prints (here: nothing)
FEED 4                   <- telemetry for the instruments, never printed
ZULU 00:00  DEFCON 5
UNITED STATES  ARSENAL 24  CITIES LOST 0
SOVIET UNION   ARSENAL 20  CITIES LOST 0
TRK KOZELSK LASVEGAS 36 54 -115 36 0.00
STATUS PLAYING
```

Counted like `DISPLAY`. `DISPLAY` is the screen in the film; `FEED` is for the
surfaces that watch a game rather than play it. `games/gtw` is the one user:
the NORAD wall, the cabinet and the operator console's radar read its feed
(`emulator/node/app/gtwfeed.py`), so David's terminal shows the film's maps and
`TRAJECTORY HEADING` table and never a raw `TRK` line. Its lines are
`ZULU hh:mm  DEFCON n`, one `<SIDE>  ARSENAL n  CITIES LOST n` per side,
`SCENARIO USSR FIRST STRIKE` (or `U.S. FIRST STRIKE`: the side the player took),
`CODE n` (launch-code characters the machine has found: at most 9 while the war
runs, 10 when it is over), one `AC|SHIP <id> <US|SU> <lon1> <lat1> <lon2> <lat2>
<progress>` per bomber or ship up, one
`TRK <site> <target> <lon1> <lat1> <lon2> <lat2> <progress>` per warhead in
flight, one `HIT <city> <US|SU> <lon> <lat>` per warhead that landed during this
call, and the closing `EXCHANGE COMPLETE...` / `WINNER: NONE` lines. A response
without `FEED` parses exactly as before, so no other game changes.

A SYSTEM/1 response may carry a `FEED` block in the same place, and a `FEED` line of
the form `AT <n> <what> ...` is *timed*: it says what is on the screen `n` character
times after the answer starts (holds and the line's pacing, "The screen" below). The
ending uses it. `games/tictactoe` says which board is up when (`AT 44 TTT X...O....`),
the executive moves those lines to where the game's display sits in its own answer and
adds its own (`CODE` when the launch code is found, `DARK` when the screen clears,
`CLEAR 7` when the maps go dark for a beat before a watched row,
`STRATEGY 7 USSR CHINA ATTACK`, `LAUNCH 7` when a row is slow enough for its strike to
be watched leaving, `TRK 7 82.8 52.5 116.4 39.9 21` for each flight of the war it played
for such a row (from where, for where, in degrees, and character times in the air),
`NONE 7` as it lands, `VERDICT`, `DARK`, `GREETING`, and on the next turn `HELLO` — that the professor answered, never what he typed). The host turns character
times into milliseconds for the session's line and hands the wall one `WOPR-SCENE`
message to play in step with the terminal (`emulator/node/app/scenefeed.py`).

### The screen: what a program prints, and where the cursor is left

The terminal is one stream with one cursor, like the one in the film. It shows what the
program printed and leaves the cursor where the printing stopped. The harness adds
nothing: no line feed before or after a display, no prompt of its own, no tags. So a
program's `DISPLAY` block is also its layout.

- **The last line is not blank:** the cursor rests on that line, after it — two spaces
  after a colon (`PLEASE CHOOSE ONE:  2`), one space after anything else — and what is
  typed appears there.
- **The last line is blank:** the cursor is at the start of it. `GREETINGS PROFESSOR
  FALKEN.` followed by two empty lines leaves one line skipped and the cursor under it.
- **`DISPLAY 0`:** nothing is printed. After RETURN the cursor is simply on the next line
  (`Las Vegas`, then `Seattle` straight under it).
- RETURN is the terminal's: when a line is entered the cursor drops to the next line at
  once. A program that wants a line skipped before its answer starts its display with an
  empty line. W.O.P.R. does this for its own voice (one line before, two in conversation,
  one after — `wopr/screen.f`, WRRESP); a game's display goes out exactly as the game
  wrote it.
- What is typed is shown and sent in capitals, whatever case it was typed in (the owner's
  choice; the film's own typed lines are mixed case).

A SYSTEM/1 response may also end with one optional `PROMPT` line, between the `DISPLAY`
block and `LINE`:

```
PROMPT <text>            <- optional: what the system is asking
NOECHO                   <- optional, only after PROMPT: do not show the answer as typed
LINE UP
```

`PROMPT` is the same thing as a non-blank last line: one more line of the screen, with the
cursor left after it (`LOGON:  Help Logon`). At most one per response; it may not
accompany `LINE DROP` (a dropped line asks nothing) or a `CALL` continuation (a program
mid-continuation is not ready for input). `NOECHO` is for an access code. The program
decides it; the terminal never guesses it from a prompt's wording, and the film's
passwords (`pencil`, `Joshua`) are typed in the clear.

Six control characters mean something inside a display line, in either protocol. Nothing
else that is not printable reaches the screen: the terminal drops every other control
character and every escape sequence, whoever sent it.

| Character | Meaning |
| --- | --- |
| form feed (ASCII 12) | Clear the screen; the next character lands top left. A line feed right behind it is swallowed, so it may be printed as a line of its own. |
| shift out (ASCII 14) … shift in (ASCII 15) | What lies between is *drawn*, not typed: the line sends it at its drawing speed. |
| shift out twice … shift in | What lies between is put down *at once*: it costs the line no time, as a frame lands on a screen the machine drives directly. Shift-in ends both shifts. |
| SYN (ASCII 22) | The line idles for one character time of David's line, on any line. Nothing is printed. |
| DC2 (ASCII 18) … DC4 (ASCII 20) | What lies between is underlined: the solid rule the film draws under a heading (`AWAITING FIRST STRIKE COMMAND`, `** IMPROPER REQUEST **`). The terminal turns them into its own underline. They cost the line no time. Close the underline on the line that opened it. |

On the pacing: David's line types text at the rate the film's screen does (about 22
characters a second), skips runs of blanks, and draws rules, boards and map strokes —
marks that touch no letter or digit — about two and a half times as fast, without being
asked. Shift-out is for a block of ordinary text that should go at drawing speed anyway.

Shifting out twice and SYN are how a program animates: put a picture down at once, hold
it for so many SYN, put the next one down. Fill characters were how a 1983 program paced
a terminal; SYN is the one that means "idle". A hold is one character time of David's
line on every line, so twenty-two SYN are a second on NORAD's 9600-baud circuit too, and
what is put down at once costs nothing there either: the ending takes as long on every
terminal. (A real SYN idles one character time of its own line; at 9600 baud the ending
would be over in a few seconds.) Tic-tac-toe playing itself and the scenario sweep are
written this way, and the holds getting shorter is what makes them speed up.

## pack.json

The pack index at the repository root:

```json
{
  "pack": "real-wopr-programs",
  "version": "1.0.0",
  "author": "...",
  "homepage": "https://realwopr.ai",
  "programs": [
    { "id": "hearts", "kind": "game", "protocol": "WOPR/1",
      "language": "fortran", "path": "games/hearts", "binary": "hearts" }
  ]
}
```

`kind` is `game` | `system` | `joshua`. `path` is the program directory. `programs[]` here, and
`emulator/web/home-terminal/app/dial-systems.generated.ts`, are both **generated** from every
`harness/manifest.json` by `tools/gen-dial-directory.py` — the manifest is the one authority for
a program's id, and a hand edit to either generated file is a lint failure waiting to happen:

```
tools/gen-dial-directory.py            # regenerate both from the manifests
tools/gen-dial-directory.py --check    # exit 1 if either is stale (what CI runs)
```

A `systems/` manifest that declares a `number` becomes **dialable**, and
`emulator/web/home-terminal/app/sims.ts` must account for it — listed in the phone book or
explicitly excluded in `UNLISTED` with a reason. That file throws at import if a dialable system
is mentioned nowhere in it, so a new dial-in system that regenerates cleanly but is never
mentioned in `sims.ts` fails loudly instead of silently missing the directory.

## Packaging

`make pack` bundles `pack.json` and every program (source + harness + tests, without build
output) into `dist/real-wopr-programs.woprpack` — a gzip tarball. That single file is what an
operator imports into their engine, and it is how a fan distributes their own pack.
