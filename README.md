# real-wopr-programs

The W.O.P.R. from *WarGames* (1983), the way David meets it: dial in, get `LOGON:`, ask for
`Help Games`, find the back door, and Joshua says hello. Every program is written in a
language of its era; this repository is everything behind
**[realwopr.ai](https://realwopr.ai)**, and it runs on your own machine.

## Run it

```bash
git clone https://github.com/DanielLandi/real-wopr-programs
cd real-wopr-programs
make play
```

It builds what it can, then ends with one line:

```
OPEN http://localhost:3000  at NUMBER TO DIAL: type 399-2364 for the W.O.P.R.; at LOGON: type JOSHUA   ^C to stop
```

Open it: David's scan lists the numbers it found. Type `399-2364` at `NUMBER TO DIAL:`. When the modem connects and `LOGON:` appears,
type what David types: `Help Games`, `List Games`, then the back door, `Joshua`, and the
machine answers `GREETINGS PROFESSOR FALKEN.`

From there it is the film's conversation, then `Global Thermonuclear War`. Everything runs
locally: nothing is hosted, nothing is registered, no account. Ctrl-C stops it.

**With Docker instead** (nothing else to install):

```bash
docker build -t real-wopr .
docker run --rm -p 3000:3000 real-wopr        # then open http://localhost:3000
```

### What `make play` needs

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

## What's inside

This repository holds **both halves**, and keeps them visibly apart:

- The **programs** — `wopr/`, `norad/`, `games/`, `systems/`, `joshua/` — are period source. Fortran, COBOL,
  BASIC, 6502 assembly, CLtL1-era Lisp. They are the reason to be here.
- The **harness** — `emulator/` — is a modern Python/TypeScript runtime that hosts those
  programs on a modern computer. It is openly modern and does not pretend otherwise.

You do not need the harness to read, change, build, or test a program. You do need it to run
the whole machine, and `git clone` gets you both.

| Folder | Programs | Language | Protocol |
|---|---|---|---|
| `games/` | tictactoe, gtw, blackjack, checkers, falkens-maze, gin-rummy, hearts, poker | Fortran | WOPR/1 |
| `systems/` | airline (Pan Am), school (Seattle), protovision, pactel (Pacific Telephone), reference, umb (Union Marine Bank) | COBOL, BASIC, 6502 asm, C | SYSTEM/1 |
| `joshua/` | the Falken Dialogue Processor | Common Lisp | JOSHUA/1 |
| `wopr/` | the W.O.P.R. executive — the connection monitor that owns a terminal session | Fortran | SYSTEM/1 |
| `norad/` | NORAD operations — the operator console (SITREP, TRACKS, EVENTS, SET DEFCON) | Fortran | SYSTEM/1 |

Every program is a self-contained subprocess: it reads one request frame on standard input
and writes one response frame on standard output. Nothing talks over a network; nothing keeps
state between calls.

And beside them, the harness that runs them:

| Folder | What it is | Language |
|---|---|---|
| `emulator/relay/` | The networks — era shaping (600 baud), dial FSM, switchboard | TypeScript |
| `emulator/node/` | The host that runs programs as subprocesses and serves the API | Python |
| `emulator/web/` | Browser surfaces — a proxy onto what the programs do | TypeScript/Next.js |
| `emulator/cli/` | `wopr` — `make play`, `make up`, and a terminal dialer | TypeScript |
| `emulator/devkit/` | A period line-mode IDE for editing and building programs | Python |

[`emulator/README.md`](./emulator/README.md) has the rest of the run commands, and hosting
a number in the realwopr.ai phone book.

## Layout

Each program keeps its **source alone** at the top of its folder, so you can open it and see
only the thing you would change. Everything else — the build script, the manifest, and the
golden test fixtures — sits in a `harness/` folder beside it.

```
games/hearts/
  main.f90            <- the program
  harness/
    manifest.json     <- what it is (id, title, binary, ...)
    build.sh          <- builds main.f90 -> bin/hearts
    tests/            <- golden fixtures (NN.in must reproduce NN.out)
```

## Build and test

Each program builds on its own; the top-level `make` runs them all.

```
make build      # build every program (needs the per-language toolchains — see toolchain.md)
make test       # build, then golden-test every program
make pack       # bundle everything into dist/real-wopr-programs.woprpack
```

One program on its own:

```
games/hearts/harness/build.sh
games/hearts/harness/bin/hearts < games/hearts/harness/tests/01-new.in
```

## Change, fork, or add a program

See [CONTRIBUTING.md](./CONTRIBUTING.md). In short: the golden fixtures are the contract — a
change is done when the program still reproduces them (or you regenerate them and review the
diff). To add your own program, follow the same source + `harness/` shape and one of the wire
protocols in [PACK.md](./PACK.md). A catalog slot can also hold competing reconstructions of
one title — interpretations — credited per slot in [CREDITS.md](./CREDITS.md).

## Using these with the engine

The programs are distributed as a **pack** — a single `real-wopr-programs.woprpack` file
(`make pack`) indexed by `pack.json`. An operator running the W.O.P.R. engine imports the pack
to build and host the programs. The format is open, so anyone can publish their own pack of
period-language programs and have it hosted the same way. See [PACK.md](./PACK.md).

## Contact

Questions, ideas, or want to run an exchange of your own? Write to
**[contact@realwopr.ai](mailto:contact@realwopr.ai)**. Bugs and proposed changes are best as
[issues](https://github.com/DanielLandi/real-wopr-programs/issues) and pull requests — see
[CONTRIBUTING.md](./CONTRIBUTING.md). Security problems go through [SECURITY.md](./SECURITY.md),
not a public issue.

## Credit

*WarGames* is © MGM/UA. This is a fan reconstruction: it contains no film assets, audio, or
transcripts. The short canonical lines that appear are the ones already spoken on screen.

## License

Copyright (C) 2026 Daniel Landi and contributors.

This repository — the period programs, the `emulator/` harness, and the pack
tooling — is licensed under the GNU General Public License v3.0 **or later**
(SPDX: `GPL-3.0-or-later`). See [LICENSE](./LICENSE). Forks and modified
packs must stay under the same license, which keeps every reconstruction
re-importable by any exchange, including this one's.
