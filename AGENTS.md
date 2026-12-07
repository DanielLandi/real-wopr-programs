# real-wopr-programs

Everything that runs behind [realwopr.ai](https://realwopr.ai), a fan homage to *WarGames*
(1983): the period-language programs (`wopr/`, `joshua/`, `games/`, `systems/`, `norad/`)
and the modern harness that hosts them and draws the screens (`emulator/`). A clone is
self-sufficient; `emulator/README.md` has the run commands.

## What matters

**The film is the spec.** Someone who has seen the movie should recognise it within a few
seconds, and be able to play its scenes with the keystrokes David uses, looking the way the
film looks. Work is worth doing in proportion to how much closer it brings a scene on our
screen to the scene in the film.

The scenes, in the order they matter: the `LOGON:` front door (`Help Games`, `List Games`);
the back door and the first conversation with Joshua; Global Thermonuclear War at the
terminal (the map, choosing a side, listing targets); the NORAD wall of screens; the
W.O.P.R. cabinet and the launch code; the ending (tic-tac-toe against itself,
`WINNER: NONE`, `A STRANGE GAME.`); the other numbers David dials (the school, Pan Am).

What that means in this repo:

- **The terminal behaves like David's.** The host prints its prompt and you type on the
  same line. Your characters appear where you type them, as you type them (the film's
  typed lines are mixed case; its replies are capitals). There is one block cursor,
  where the next character will go. No prompt sigils, status bars, mode tags or usage
  hints that the film does not show.
- **A program accepts what the film's characters type.** If David types `Las Vegas`, so can
  a visitor.
- **A screen is judged against the film's frame**, by looking at both. Public stills are
  easy to find; keep them out of the repo, they are MGM's.
- **Period discipline serves the scenes.** Program source stays in its 1983 language
  (`CONTRIBUTING.md` has the per-language rules) because that is the depth people come to
  read. When a period rule, a wire format or the program/harness line forces something on
  screen that the film does not show, change the rule and note the approximation.
- **Things the film never shows are frozen.** Extra dialable systems, the multi-exchange
  network (worlds, slots, tie lines), the operator console's clearance workflow,
  interpretations, the devkit: keep them working, do not extend them, and keep them out of
  a first-time visitor's path.
- **A green run does not mean a scene is right.** The suite was green while `Las Vegas`
  was an `IMPROPER REQUEST`. After a change, dial in and do what David does.

Do not add process: no new stamps, provenance files, drift checks, or tests about
documentation. `docs/archive/` holds old plans and specs; they are history, not
instructions.

## Build and test

```bash
make build                 # every program (toolchains: toolchain.md)
make test                  # golden fixtures + behaviour checks
tools/test.sh games        # one category: games | joshua | systems | wopr | norad
make up                    # the whole stack locally
```

Golden fixtures compare byte for byte, and the programs are deterministic (no wall clock,
randomness seeded from state). When behaviour changes on purpose, regenerate the fixtures
and read the diff.

## Landing a change

Branch, PR, squash merge (`gh pr merge --squash`). `main` is protected for everyone. The
required checks are the `pack` workflow's jobs: `programs`, `node`, `relay`, `web`,
`devkit`, `images`, `terminal`, `federation`, `cli`.

`../real-wopr` imports this repo at the commit pinned in its `packs.lock` and runs the film
evals against it. `../real-wopr-site` commits static builds of `emulator/web/*`; after a
surface change, rebuild them there (commands in that repo's README).

External services: `SERVICES.md`. Repo skills: `.claude/skills/` (`fortran-game`,
`joshua-corpus`).
