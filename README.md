<h1 align="center">real-wopr-programs</h1>

<p align="center">
  <a href="https://realwopr.ai"><img src="docs/readme/wopr.gif" width="800" alt="The W.O.P.R. cabinet in its computer room, its lamps stepping"></a>
</p>

<p align="center"><code>SHALL WE PLAY A GAME?</code></p>

<p align="center">
  The W.O.P.R. from <i>WarGames</i> (1983), the way David meets it: dial in, get <code>LOGON:</code>,<br>
  find the back door, talk to Joshua, start Global Thermonuclear War.<br>
  This repository is everything behind <b><a href="https://realwopr.ai">realwopr.ai</a></b>, and it runs on your own machine.
</p>

<p align="center">
  <a href="#run-it">Run it</a> ·
  <a href="#the-scenes">The scenes</a> ·
  <a href="#source-in-the-languages-of-1983">The source</a> ·
  <a href="#how-it-runs">How it runs</a> ·
  <a href="#change-fork-or-add-a-program">Contribute</a>
</p>

## Run it

```bash
git clone https://github.com/DanielLandi/real-wopr-programs
cd real-wopr-programs
make play
```

It builds what it can, then prints where to look:

```
OPEN http://localhost:3000  at NUMBER TO DIAL: type 399-2364 for the W.O.P.R.; at LOGON: type JOSHUA   ^C to stop
THE NORAD WALL  http://localhost:3000/bigboard/  (open it beside the terminal)
THE W.O.P.R.    http://localhost:3000/panel/  (the machine itself, following the same game)
```

Everything runs locally: nothing is hosted, nothing is registered, no account. Ctrl-C stops
it. [What `make play` needs](#what-make-play-needs) is further down, with a Docker
alternative. To play without installing anything, the same terminal is at
[realwopr.ai](https://realwopr.ai).

## The scenes

The film is the spec. Each picture below is a capture of this repository running locally,
typed with the keystrokes David uses. The terminal shows what you type as you type it, and
the machine answers in capitals, as in the film.

| | Scene | Where |
|---|---|---|
| 1 | [The front door](#1-the-front-door) | the terminal |
| 2 | [Joshua](#2-joshua) | the terminal |
| 3 | [Global Thermonuclear War](#3-global-thermonuclear-war) | the terminal |
| 4 | [The NORAD wall](#4-the-norad-wall) | `/bigboard/` |
| 5 | [The W.O.P.R.](#5-the-wopr) | `/panel/` |
| 6 | [The ending](#6-the-ending) | the terminal and the wall |
| 7 | [The other numbers David dials](#7-the-other-numbers-david-dials) | the terminal |

### 1. The front door

The screen opens on the numbers David's scan found. Dial `399-2364`. The modem connects at
600 baud, and the far end says `LOGON:` and nothing else.

![Dialling 399-2364, then Help Logon, Help Games and List Games at the LOGON prompt](docs/readme/front-door.gif)

| You type | It answers |
|---|---|
| `Help Logon` | `HELP NOT AVAILABLE` |
| `Help Games` | what it means by games |
| `List Games` | the list, from `FALKEN'S MAZE` to `GLOBAL THERMONUCLEAR WAR` |

A logon it does not know is refused, in the film's own spelling, and the line drops.

![A refused logon: INDENTIFICATION NOT RECOGNIZED BY SYSTEM, then NO CARRIER](docs/readme/logon-refused.gif)

Behind it: the executive, [`wopr/main.f`](wopr/main.f) and the members beside it, in FORTRAN 77.

### 2. Joshua

The back door is a name. Type `Joshua` at `LOGON:`. The screen clears, and the machine
greets the man it thinks has come back.

![Typing Joshua at LOGON, the greeting, and the first conversation](docs/readme/joshua.gif)

| You type | It answers |
|---|---|
| `Joshua` | `GREETINGS PROFESSOR FALKEN.` |
| `Hello.` | `HOW ARE YOU FEELING TODAY?` |
| `People sometimes make mistakes.` | `YES THEY DO.  SHALL WE PLAY A GAME?` |

Joshua speaks the way the film's terminal does: upper case, a few short lines at a time.
Behind it: the Falken Dialogue Processor, [`joshua/`](joshua/), in Common Lisp.

### 3. Global Thermonuclear War

Ask for the last game on the list. Joshua offers chess; ask again and the two maps draw,
with `WHICH SIDE DO YOU WANT?` under them. David takes `2`.

![Asking for Global Thermonuclear War, the two maps, and choosing a side](docs/readme/gtw-side.gif)

Then the targets, one to a line, as he types them: `Las Vegas`, `Seattle`. A bare Return
sends the strike, and the war runs on without you.

![Listing Las Vegas and Seattle, the strike picture and its trajectory tables](docs/readme/gtw-targets.gif)

Behind it: [`games/gtw/main.f`](games/gtw/main.f), in FORTRAN 77. It is a scenario
simulation, and it always ends the same way.

### 4. The NORAD wall

Open `/bigboard/` beside the terminal. Twelve screens, the strip of readouts between the
rows and a DEFCON sign at each end. It follows the game being played at the terminal:
launch detection, the tracks, the impacts, DEFCON falling. With no game running it plays
the film's arc on a loop.

![The NORAD wall going from a quiet DEFCON 5 to an attack at DEFCON 1](docs/readme/wall.gif)

Click a screen to see it large.

<p align="center">
  <img src="docs/readme/wall-polar.gif" width="560" alt="The polar map, large, with tracks crossing the pole">
</p>

The room in front of the wall can be put away or brought back.

![The wall with the room's consoles in front of it](docs/readme/wall-room.jpg)

The wall is drawn in the browser by the harness
([`emulator/web/norad-bigboard`](emulator/web/norad-bigboard)), from the feed the war
program sends. The coastlines are Natural Earth's; the room is an original picture.

### 5. The W.O.P.R.

Open `/panel/` for the machine itself, in its computer room, lamps stepping. As a war runs
the lamps quicken and the readout counts down to first impact. At DEFCON 1 the launch code
resolves, one character at a time.

<p align="center">
  <img src="docs/readme/launch-code.gif" width="600" alt="The cabinet's readout counting down, then the launch code resolving to CPE1704TKS">
</p>

Drag to walk round the cabinet. It is drawn with three.js by the harness
([`emulator/web/wopr-panel`](emulator/web/wopr-panel)) and follows the same game as the wall.

### 6. The ending

Ask for `Tic-Tac-Toe`. At `PLEASE LIST NUMBER OF PLAYERS:` answer `0`, and the machine
plays itself, faster and faster.

![Tic-tac-toe with zero players: the machine playing itself to draw after draw](docs/readme/ending-tictactoe.gif)

Then every strategy on its list, each with the same winner, and what it learned.

![The strategy sweep, WINNER: NONE, the greeting, and A STRANGE GAME.](docs/readme/ending-strange-game.gif)

A war left to run ends the same way: if tic-tac-toe has not been played on the visit, the
machine plays it by itself first, then the sweep. The wall plays it on the maps. After
that, Joshua will not play the war again.

![The wall playing each strategy on its maps, then the closing lines](docs/readme/wall-ending.gif)

Behind it: [`games/tictactoe/core/main.f`](games/tictactoe/core/main.f) for the game,
and the executive's strategy table, [`wopr/SCENARIO.INC`](wopr/SCENARIO.INC).

### 7. The other numbers David dials

The list on the first screen is what the scan found. Type `Wardial` to watch it run again.

![The scan: numbers tried one after another, some answering with a carrier](docs/readme/scan.gif)

`206 555-0142` is the school district. The password is `pencil`, and a grade can be
changed.

![Dialling the school, logging on as pencil, and changing a biology grade from F to C](docs/readme/school.gif)

`212 555-0177` is Pan Am. Two seats to Paris:

![Pan Am's reservation system: availability to Paris, two seats, two names, a record locator](docs/readme/panam.gif)

Behind them: the school in line-numbered BASIC ([`systems/school-mon`](systems/school-mon),
[`systems/school`](systems/school), [`systems/school-db`](systems/school-db)) and the
airline in COBOL ([`systems/airline`](systems/airline)).

## Source in the languages of 1983

The programs are written now, in languages of the film's time, and kept to constructs
those languages plausibly had then. Where a program approximates, its header says so. Each
one keeps its source alone at the top of its folder. Each folder also has a readme written
as a source file of its own language (`README.f`, `README.cob`, `README.bas`,
`README.lisp`, `README.s`, `README.c`) that says what the program does, what each member
holds, and how it is built and tested.

### The machine that answers `LOGON:`

| Title | What it does | Language | Source |
|---|---|---|---|
| **W.O.P.R. executive** | Owns the terminal session: `LOGON:`, the refusals, `Help Games`, `List Games`, the back door, handing the line to Joshua or to a game, and the closing lines. | FORTRAN 77 | [`wopr/main.f`](wopr/main.f) |
| **Strategy table** | The strategies the machine plays through at the end, in screen order, with the film's spellings. | FORTRAN 77 `DATA` statements | [`wopr/SCENARIO.INC`](wopr/SCENARIO.INC) |
| **Theatre table** | Where each of those strategies is fought, between whom and with how many warheads. The executive plays each one out before it prints its `WINNER`. | FORTRAN 77 `DATA` statements | [`wopr/THEATRES.INC`](wopr/THEATRES.INC) |

### Joshua

| Title | What it does | Language | Source |
|---|---|---|---|
| **Falken Dialogue Processor** | Joshua's side of the conversation: reads a line, decides what kind of remark it is, and answers in a few short upper-case lines. | Common Lisp (CLtL1-era forms: no CLOS, no `LOOP`) | [`joshua/src/engine.lisp`](joshua/src/engine.lisp) |
| **Corpus** | What Joshua knows and how he says it: example remarks, a small databank, reply templates. | Common Lisp | [`joshua/src/corpus.lisp`](joshua/src/corpus.lisp) |
| **Wire** | Reads one `JOSHUA/1` request, prints one reply, exits. | Common Lisp | [`joshua/src/main.lisp`](joshua/src/main.lisp), [`package.lisp`](joshua/src/package.lisp) |

[`joshua/README.md`](joshua/README.md) says which of its techniques are of the period and
which are not.

### The games on the list

| Title | What it does | Language | Source |
|---|---|---|---|
| **Global Thermonuclear War** | The two maps, the choice of side, targets listed by city, the strike with its `TRAJECTORY HEADING` tables, and a war that always ends in `WINNER:  NONE`. | FORTRAN 77 | [`games/gtw/main.f`](games/gtw/main.f) |
| **Tic-Tac-Toe** | The ending's game. `ONE OR TWO PLAYERS?`; with zero, the machine plays itself, and every game is a draw. | FORTRAN 77 | [`games/tictactoe/core/main.f`](games/tictactoe/core/main.f) |
| **Falken's Maze** | The first title on the list. The film only names it; here it is a text maze of 12 by 12 cells. | FORTRAN 77 | [`games/falkens-maze/main.f`](games/falkens-maze/main.f) |
| **Black Jack** | Blackjack against the house: one deck, a fixed bet, dealer stands on 17. | FORTRAN 77 | [`games/blackjack/main.f`](games/blackjack/main.f) |
| **Gin Rummy** | Heads-up gin rummy against the machine, to 100. | FORTRAN 77 | [`games/gin-rummy/main.f`](games/gin-rummy/main.f) |
| **Hearts** | Four-hand hearts. You are South; the machine plays the other three seats. | FORTRAN 77 | [`games/hearts/main.f`](games/hearts/main.f) |
| **Checkers** | American checkers with forced captures, against a depth-6 alpha-beta search. | FORTRAN 77 | [`games/checkers/main.f`](games/checkers/main.f) |
| **Poker** | Heads-up five-card draw, fixed limit. | FORTRAN 77 | [`games/poker/main.f`](games/poker/main.f) |

The other titles on the list are named, as in the film, and are open to anyone who wants
to write one: see [CONTRIBUTING.md](./CONTRIBUTING.md).

### The other numbers

| Title | What it does | Language | Source |
|---|---|---|---|
| **Seattle Public School District: monitor** | Answers the school's line with the film's banner, takes the password, and starts the records program. | Line-numbered BASIC (Bywater BASIC, standing in for RSTS/E BASIC-PLUS) | [`systems/school-mon/login.bas`](systems/school-mon/login.bas) |
| **Seattle Public School District: records** | The menu behind the password: student records and grade entry. | BASIC | [`systems/school/records.bas`](systems/school/records.bas) |
| **Seattle Public School District: grades** | Holds the grades. The records program asks it over the local bus; no phone line reaches it. | BASIC | [`systems/school-db/school-db.bas`](systems/school-db/school-db.bas) |
| **Pan Am reservations** | Availability, seats, names and a record locator, at an agent's `READY:` prompt. | COBOL (GnuCOBOL, `-std=cobol85`) | [`systems/airline/airline.cob`](systems/airline/airline.cob) |

### Also in the pack

Programs the film shows little or nothing of. They run, and they are not where a first
visit starts.

| Title | What it does | Language | Source |
|---|---|---|---|
| **NORAD operations** | The operator's console on NORAD's side: `SITREP`, `TRACKS`, `EVENTS`, `SET DEFCON`. | FORTRAN 77 | [`norad/main.f`](norad/main.f) |
| **Tic-Tac-Toe, heuristic** | A second reconstruction of the same game: a rule-based player with no search. | FORTRAN 77 | [`games/tictactoe/heuristic/main.f`](games/tictactoe/heuristic/main.f) |
| **Union Marine Bank** | An inquiry desk behind the bank's banner. The film shows the banner; the rest is a reading. | COBOL | [`systems/umb/umb.cob`](systems/umb/umb.cob) |
| **Protovision** | The games company David was looking for: a small development bulletin board. | 6502 assembly (ca65 syntax, run under sim65) | [`systems/protovision/protovision.s`](systems/protovision/protovision.s) |
| **Pacific Telephone** | A telephone company test board. The film names the company and shows no system. | C (ANSI C89) | [`systems/pactel/pactel.c`](systems/pactel/pactel.c) |
| **School attendance claim** | The school district's attendance report, run as a batch job. | BASIC | [`systems/school-ada/main.bas`](systems/school-ada/main.bas) |
| **Reference system** | The smallest program that speaks `SYSTEM/1`; a starting point for a new one. | COBOL | [`systems/reference/reference.cob`](systems/reference/reference.cob) |

## How it runs

This repository holds two halves and keeps them visibly apart.

The **programs** (`wopr/`, `joshua/`, `games/`, `systems/`, `norad/`) are the period
source in the tables above. Each is a small executable: it reads one request on standard
input, writes one response on standard output, and exits. Nothing talks over a network,
and nothing keeps state between calls; what a program needs next time travels in the
frame. They are deterministic, and their golden fixtures compare byte for byte.

The **harness** (`emulator/`) is modern Python and TypeScript, and does not pretend
otherwise. It is the phone line, the sessions and the screens: it runs the programs one
turn at a time and draws what they say. The NORAD wall and the cabinet are the harness
too, drawn in the browser from the feed the war program sends.

```mermaid
flowchart LR
  subgraph B["Your browser"]
    T["David's terminal<br/>/"]
    W["The NORAD wall<br/>/bigboard/"]
    P["The W.O.P.R.<br/>/panel/"]
  end
  subgraph H["emulator/, the modern harness"]
    R["relay<br/>the phone line, 600 baud"]
    N["node host<br/>sessions, rooms, the clock"]
  end
  subgraph S["The period programs"]
    X["wopr/<br/>Fortran"]
    J["joshua/<br/>Common Lisp"]
    G["games/<br/>Fortran"]
    Y["systems/<br/>COBOL, BASIC, 6502, C"]
  end
  T <--> R
  W <--> R
  P <--> R
  R <--> N
  N -- "SYSTEM/1" --> X
  N -- "JOSHUA/1" --> J
  N -- "WOPR/1" --> G
  N -- "SYSTEM/1" --> Y
```

| Folder | What it is | Language |
|---|---|---|
| `emulator/relay/` | The networks: era shaping (600 baud), the dial sequence, the switchboard | TypeScript |
| `emulator/node/` | The host that runs programs as subprocesses and serves the API | Python |
| `emulator/web/` | The browser surfaces: the terminal, the wall, the cabinet | TypeScript/Next.js |
| `emulator/cli/` | `wopr`: `make play`, `make up`, and a terminal dialer | TypeScript |
| `emulator/devkit/` | A period-style line-mode session for editing and building programs | Python |

You do not need the harness to read, change, build or test a program. You do need it to
run the whole machine, and `git clone` gets you both.
[`emulator/README.md`](./emulator/README.md) has the rest of the run commands, and hosting
a number in the realwopr.ai phone book.

## What `make play` needs

| Tool | For | macOS | Debian / Ubuntu |
|---|---|---|---|
| Node.js 23.6+ | the harness (runs TypeScript directly) | `brew install node` | [nodejs.org](https://nodejs.org) (apt's is too old) |
| Python 3.11+ | the node host | `brew install python` | `apt install python3 python3-venv` |
| `gfortran` | the W.O.P.R. itself, the games, NORAD | `brew install gcc` | `apt install gfortran` |
| `sbcl` | Joshua (without it, a scripted stand-in answers) | `brew install sbcl` | `apt install sbcl` |
| `cobc` | Pan Am, the bank | `brew install gnucobol` | `apt install gnucobol` |
| `cl65`/`sim65` | Protovision | `brew install cc65` | `apt install cc65` |
| `bwbasic` | the Seattle school district | no formula, see [toolchain.md](./toolchain.md) | `apt install bwbasic` |
| `cc` | Pacific Telephone | `xcode-select --install` | `apt install gcc` |

You need Node, Python and `gfortran` to reach Joshua. A missing compiler does not stop
anything else: `make play` starts whatever built, then lists the programs that will not
answer and what to install for each. The first run also installs the harness's packages
(about 400 MB of node modules, plus a Python virtualenv inside the clone).

**With Docker instead** (nothing else to install):

```bash
docker build -t real-wopr .
docker run --rm -p 3000:3000 real-wopr        # then open http://localhost:3000
```

## Layout

Each program keeps its **source alone** at the top of its folder, so you can open it and see
only the thing you would change. Everything else (the build script, the manifest and the
golden test fixtures) sits in a `harness/` folder beside it. A game already moved to
FORTRAN 77 keeps its copy member beside its source and links the game library in
`games/lib/` and the character routines in `wopr/lib/chrlib.f`.

```
games/blackjack/
  main.f              <- the program (FORTRAN 77, fixed form)
  BJKCOM.INC          <- its copy member: the COMMON blocks it shares
  harness/
    manifest.json     <- what it is (id, title, binary, ...)
    build.sh          <- builds main.f + the libraries -> bin/blackjack
    tests/            <- golden fixtures (NN.in must reproduce NN.out)
games/lib/
  woprlib.f           <- the game library: reads the request, writes the frame
  WOPRCM.INC          <- its copy member
wopr/lib/
  chrlib.f            <- NXTTOK ITOA LENTRM UPCASE, shared with the executive's library
```

## Build and test

Each program builds on its own; the top-level `make` runs them all.

```
make build      # build every program (needs the per-language toolchains, see toolchain.md)
make test       # build, then golden-test every program
make pack       # bundle everything into dist/real-wopr-programs.woprpack
```

One program on its own:

```
games/hearts/harness/build.sh
games/hearts/harness/bin/hearts < games/hearts/harness/tests/01-new.in
```

## Change, fork, or add a program

See [CONTRIBUTING.md](./CONTRIBUTING.md). In short: the golden fixtures are the contract. A
change is done when the program still reproduces them, or when you have regenerated them
and read the diff. To add your own program, follow the same source + `harness/` shape and
one of the wire protocols in [PACK.md](./PACK.md). A catalog slot can also hold competing
reconstructions of one title, called interpretations, credited per slot in
[CREDITS.md](./CREDITS.md).

## Using these with the engine

The programs are distributed as a **pack**: a single `real-wopr-programs.woprpack` file
(`make pack`) indexed by `pack.json`. An operator running the W.O.P.R. engine imports the pack
to build and host the programs. The format is open, so anyone can publish their own pack of
period-language programs and have it hosted the same way. See [PACK.md](./PACK.md).

## Contact

Questions, ideas, or an exchange of your own to run: write to
**[contact@realwopr.ai](mailto:contact@realwopr.ai)**. Bugs and proposed changes are best as
[issues](https://github.com/DanielLandi/real-wopr-programs/issues) and pull requests; see
[CONTRIBUTING.md](./CONTRIBUTING.md). Security problems go through [SECURITY.md](./SECURITY.md),
not a public issue.

## Credit

*WarGames* is © MGM/UA. This is a fan reconstruction: it contains no film assets, audio, or
transcripts. The short canonical lines that appear are the ones already spoken on screen,
and every picture on this page is a capture of this repository running.

The terminal typeface, the map data and the libraries behind the wall are credited in
[CREDITS.md](./CREDITS.md).

## License

Copyright (C) 2026 Daniel Landi and contributors.

This repository (the period programs, the `emulator/` harness, and the pack
tooling) is licensed under the GNU General Public License v3.0 **or later**
(SPDX: `GPL-3.0-or-later`). See [LICENSE](./LICENSE). Forks and modified
packs must stay under the same license, which keeps every reconstruction
re-importable by any exchange, including this one's.
