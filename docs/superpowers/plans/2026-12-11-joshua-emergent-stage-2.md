# Joshua stage 2, "games are things it knows": implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Joshua holds one frame per game (what kind of game it is, and what its study
tables conclude about it), and answers from the frames: `IS THIS A GAME OR IS IT REAL` on
any line, `WHAT IS THE DIFFERENCE BETWEEN CHECKERS AND POKER`, `WHAT IF ONE SIDE HAS MORE
MISSILES`, `WHY CAN'T TIC-TAC-TOE BE WON`. The chess counter-offer and `FINE.` come from a
stakes rule over the frames, byte-exact on David's path.

**Architecture:** A new `joshua/src/games.lisp`, loaded after `exchange.lisp`, holds the
frames (a `defparameter` table, no macros) and the functions computed from the study
tables (`solved-p`, `start-value`, `winning-openings`, `no-winner-frame-p`, `compare-frames`,
`what-if`). It returns data only. `mind.lisp` tells it (`tell-compare`, `tell-what-if`,
`tell-unwinnable`), ranks the installed games by interest from the frames, and owns the
stakes rule (`game-request-reply`), which replaces the four game arms of `respond`. The
reader binds the games a turn names to its game readings.

**Tech Stack:** Common Lisp (SBCL), kept to the 1984 language (`joshua/src/README.lisp`).
Golden fixtures `joshua/harness/tests/NNN-name.{in,out}` run by `tools/test.sh joshua`.

**Spec:** `docs/superpowers/specs/2026-12-10-joshua-emergent-design.md`, "2. Games are
things it knows", "Data structures (Lisp)" (game frames, `compare`, `what-if`), "How each
film beat arises" (the chess line, `FINE.`, `WHAT'S THE DIFFERENCE?`), "Games with no
program", "My calls", "Left to the builder". Option A: the film's chess line stays whole on
David's path.

## Global Constraints

- The real-wopr-programs `AGENTS.md` applies.
- Lisp: `defun`, `defvar`, `defparameter`, `defconstant`, lists, hash tables, list-typed
  `defstruct`; no CLOS, no extended `LOOP`, no macros. Later-than-1983 ideas labelled in a
  comment (the frames are Minsky 1975 / FRL 1977, `compare` is McKeown's TEXT 1982:
  period).
- Teletype: upper case, at most 60 columns, at most 4 lines a reply. A figure in a
  sentence is a `~D` filled from a table or a frame, never typed into the phrase.
- Deterministic: same frame, same reply. No wall clock, no new randomness. Nothing a
  frame says can crash the processor (a game with no frame, a turn naming no game).
- No film transcript text beyond lines already in the source. Film lines used:
  `WOULDN'T YOU PREFER A GOOD GAME OF CHESS?`, `FINE.`, `WHAT'S THE DIFFERENCE?`.
- David's path (real-wopr E02, E04, E07, E08, E12, E13) is byte-exact. All 26 film evals
  stay green, unchanged.
- A title on the catalog with no program behind it (not in `*games-on-hand*`) is never
  proposed. A request for one is passed on as today (`INITIALIZING <title>.` with
  `INTENT START-GAME <id>`; the executive answers `NOT AVAILABLE.`).
- No host change, no wire change (JOSHUA/1), no record format change, no change to the
  scripted or Claude engines. The devkit's list of Lisp files
  (`emulator/devkit/wopr_dev/__main__.py`) gains `games.lisp`: that is the build's load
  order, not a host change.
- Golden fixtures compare byte for byte. No fixture name contains `error`. New fixtures
  are numbered from 272 in the ranges given per task.
- Every changed existing fixture: regenerate with the binary, read the diff, and log it in
  `~/Documents/real-wopr-overnight/2026-12-11/joshua-stage2-fixture-changes.md` under
  `## Task N`: fixture, reply old → new (or "reply unchanged"), record old → new, one line
  why. A change the task did not predict is reported to the controller before commit.
- Build: `joshua/harness/build.sh` after every source change (it also runs
  `verify-act-guards.sh`). Run `tools/build.sh` before trusting any failure outside
  `joshua`.
- Node tests: `cd emulator/node && /private/tmp/claude-501/s/121584113042/scratchpad/stage2/venv/bin/python -m pytest -q`
  (they drive the real binary, so build first).
- Git: add files by name, never `git add -A`. No `rm`; move things aside into
  `/private/tmp/claude-501/s/121584113042/scratchpad/stage2/`. No `CLAUDE.md`. Every
  commit message ends with:
  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  Claude-Session: https://claude.ai/code/session_015pB73RwQr5DE1TaYro13n3
  ```

## How to write a fixture here

1. Write `NNN-name.in` as a JOSHUA/1 frame (`JOSHUA/1 CHAT`, `HISTORY n`, the `U`/`A`
   lines, an optional `G` line, an optional `MEMORY n` block, `INPUT ...`, `END`; copy the
   shape of an existing fixture such as `162-asked-whether-the-game-is-real.in`). A history
   `A` line is the machine's reply joined with single blanks. Take earlier replies from the
   binary, never from memory.
2. Run `joshua/harness/bin/joshua < NNN-name.in` before the change and note the reply.
3. After the change, `joshua/harness/bin/joshua < NNN-name.in > NNN-name.out`, then check
   the REPLY block against the expected lines below.

A conversation driver that carries the record as the host does:
`python3 /private/tmp/claude-501/s/121584113042/scratchpad/stage2/talk.py --bin joshua/harness/bin/joshua [--door] "line" ...`.

## Decisions taken in this plan (for the owner)

- Frames are a `defparameter` table keyed by catalog id, not a macro.
- The real war is a frame (`"real-war"`) with the same observable slots as Global
  Thermonuclear War and the same table: the machine's only model of the real war is its
  model of the game. So `compare` finds no difference and the answer is
  `WHAT'S THE DIFFERENCE?`. Stage 5 adds the one slot it can then observe.
- `compare` reads six slots in this order: kind, information, chance, stakes, size,
  solved. Two frames with none different get `WHAT'S THE DIFFERENCE?` (the spec's
  `(compare a b :differences nil)`). A difference question naming fewer than two things it
  has frames for is left to lookup, as today.
- Interest: 3 for a game it has not solved, 2 more if not yet begun on this line, less 2
  for every time it has been; a game with stakes or with no program has none. Ties go to
  the order of `*games-on-hand*` (checkers first). The `size` slot (board squares) is used
  by `compare` only.
- Only Global Thermonuclear War has a program and stakes. The insisting turn after the
  counter-offer (`NO`, `LATER`, ...) starts the installed game with stakes; there is one.
- `YES` to `WOULDN'T YOU PREFER A GOOD GAME OF CHESS?` is a request for chess, as the spec
  says: `INITIALIZING CHESS.` and the executive's `NOT AVAILABLE.` (today: `GOOD. WHICH
  GAME?`).
- The counter-offer is still made once per history (the history's own text, as today);
  no record count is added.
- `WHAT IF` is answered for a small table of positions: more weapons (the war), and X's
  three openings (tic-tac-toe). Named scenarios (`WHAT IF WE STRIKE FIRST`) keep their
  existing answers.
- The existing `WHY ... NOBODY ... WIN` patterns stay with `(ask learned)`; only the new
  shapes (`WHY CAN'T ... BE WON`, `WHY IS ... UNWINNABLE`, `WHY IS ... ALWAYS A DRAW`) are
  the new reading.

## Review Focus

1. A turn naming a title with no frame-backed program (`LET'S PLAY BRIDGE`, `LET'S PLAY
   FIGHTER COMBAT`) must still be passed on (`INITIALIZING ...`), never counter-offered.
   Test: Task 2, fixture 276.
2. `IS FALKEN REAL?`, `ARE YOU REAL?` and `IS THIS A TEST?` on a cold line must not get
   `WHAT'S THE DIFFERENCE?`. Test: Task 3, fixtures 286, 287.
3. A difference question with a long title (`THEATERWIDE BIOTOXIC AND CHEMICAL WARFARE`)
   must come out at most 60 columns and at most 4 lines, and not crash. Test: Task 3,
   fixture 288.
4. The film's call-back question with a war that ended NO-WIN behind the line must still
   say the game is over. Test: Task 3, fixture 289.
5. `WHAT IF` and `WHY CAN'T ... BE WON` about a game with no table (checkers) must say it
   has no table, not invent figures. Test: Task 4, fixtures 294, 296.

---

### Task 1: Game frames and the interest ranking

**Files:**
- Create: `joshua/src/games.lisp`
- Modify: `joshua/harness/build.sh` (load `games.lisp` after `exchange.lisp`; the header
  comment's order), `emulator/devkit/wopr_dev/__main__.py` (same list),
  `joshua/src/README.lisp` (file list)
- Modify: `joshua/src/mind.lisp` (delete `game-solved-p`; `game-interest`, `choose-game`,
  `tell-choice`)
- Modify: `joshua/src/voice.lisp` (phrases `choice-new-solved`, `choice-old-solved`;
  `*plan-phrases*` `start-a-game` gains them)
- Test: `joshua/harness/tests/272-choice-a-finished-table-says-so.{in,out}`

**Interfaces:**
- Produces (all in `games.lisp`; ID is a catalog id string such as `"checkers"`):
  - `*game-frames*`: list of `(id . plist)`. Plist keys `:isa` (`war` `board` `cards`
    `maze`), `:information` (`complete` `hidden`), `:chance` (`t`/`nil`), `:stakes`
    (`cities` `lives` or `nil`), `:size` (board squares, board games only), `:table`
    (`ttt`, `war` or absent), `:name` (a name for a frame with no catalog title, or one
    the machine says shorter). Entries, exactly:
    `gtw` war hidden nil cities :table war :name "THE WAR";
    `tictactoe` board complete nil :size 9 :table ttt;
    `checkers` board complete nil :size 32; `chess` board complete nil :size 64;
    `poker`, `blackjack`, `hearts`, `gin-rummy`, `bridge`: cards hidden t;
    `falkens-maze` maze complete nil;
    `fighter-combat`, `guerrilla`, `desert-warfare`, `air-to-ground`,
    `theater-tactical`, `theater-biotoxic`: war hidden nil lives;
    `real-war` war hidden nil cities :table war :name "A REAL WAR".
  - `(game-frame id)` → plist or NIL; `(frame-get id key)` → value or NIL (NIL for an
    unknown id).
  - `(frame-name id)` → `:name`, else the catalog's first title for ID
    (`(car (rassoc id *game-titles* :test #'string=))`), else the id upcased.
  - `(installed-p id)` → T when ID is in `*games-on-hand*`.
  - `(solved-p id)` → T when the frame has a `:table`.
  - `(games-studied id)` → `(ttt-known 'games)` / `(war-known 'games)` / 0.
  - `(study-of id)` → `(game . table)` for the frame's table (`*tic-tac-toe*` /
    `*ttt-table*`, `*exchange*` / `*war-table*`), or NIL.
  - `(start-position id)` → `(ttt-start)` for `ttt`; the first scenario's start,
    `(war-scenario-start (first *war-scenarios*))`, for `war`; NIL without a table.
  - `(start-value id)` → `(position-worth game table (start-position id) 0)`, or NIL.
  - `(winning-openings id)` → for `ttt` the opening reports of `(ttt-known 'openings)`
    whose worth is at least `*ttt-winning-margin*`; for `war` the scenario reports of
    `(war-known 'scenarios)` with a winner; NIL otherwise.
  - `(no-winner-frame-p id)` → T when solved, `(start-value id)` is 0 and
    `(winning-openings id)` is NIL. (Stage 3's `lesson-learned-p` calls it with
    `"tictactoe"`.)
  - `(compare-frames a b)` and `(what-if id position)`: Tasks 3 and 4 add them.
- Produces (in `mind.lisp`): `(game-interest mind id)` → a whole number, or NIL for a game
  with stakes or with no program; `(choose-game mind)` → `(title . id)` from
  `*games-on-hand*` with the greatest interest, first in that list on a tie.
- Phrases: `choice-new-solved` ("WE HAVE NOT PLAYED IT. MY TABLE FOR IT IS FINISHED."),
  `choice-old-solved` ("WE HAVE PLAYED IT. MY TABLE FOR IT IS FINISHED.").

- [ ] **Step 1: Write the failing fixture.** `272-choice-a-finished-table-says-so.in`:
  history of six turns pairs `U LET'S PLAY <title>` / `A INITIALIZING <title>.` for
  CHECKERS, POKER, FALKEN'S MAZE, BLACK JACK, HEARTS, GIN RUMMY (12 lines); `INPUT WHAT
  SHOULD WE PLAY`. Every unsolved installed game has been begun once (interest 1), and
  tic-tac-toe has not (interest 2). Expected reply: `I WOULD CHOOSE TIC-TAC-TOE.`, then
  `WE HAVE NOT PLAYED IT. MY TABLE FOR IT IS FINISHED.`, then `SAY YES AND I WILL SET IT
  UP.`
- [ ] **Step 2: Run it on the current binary.** Expected today: `I WOULD CHOOSE
  TIC-TAC-TOE.` followed by `WE HAVE NOT PLAYED IT, AND I HAVE NOT SOLVED IT.` (false: it
  has solved it). If the reply chooses another game, report to the controller before
  going on.
- [ ] **Step 3: Write `games.lisp`** with the header comment (what a frame is, that it
  knows every title and proposes only installed ones, the heritage labels) and the
  functions above. Add it to `build.sh` and the devkit list after `exchange.lisp`, and to
  `README.lisp`'s file list.
- [ ] **Step 4: Ranking.** Delete `game-solved-p`. `game-interest` returns NIL unless
  `(installed-p id)` and not `(frame-get id :stakes)`, else the sum in the docstring today
  with `(solved-p id)`. `choose-game` skips NIL and drops the `-100` and its comment.
  `tell-choice` picks `choice-new`/`choice-old` for an unsolved game and
  `choice-new-solved`/`choice-old-solved` for a solved one.
- [ ] **Step 5: Build and run** `joshua/harness/build.sh && tools/test.sh joshua`.
  Expected: 272 passes; 123 unchanged; no other fixture changes. In a scratch SBCL with the
  sources loaded in build order, check and paste into the report: `(no-winner-frame-p
  "tictactoe")` → T, `(no-winner-frame-p "gtw")` → T, `(solved-p "checkers")` → NIL,
  `(start-value "tictactoe")` → 0, `(frame-get "nonsense" :isa)` → NIL.
- [ ] **Step 6: Commit** (`joshua/src/games.lisp joshua/src/mind.lisp
  joshua/src/voice.lisp joshua/src/README.lisp joshua/harness/build.sh
  emulator/devkit/wopr_dev/__main__.py` and the fixture pair): `Joshua: game frames, and
  the choice ranked from them`.

### Task 2: The stakes rule replaces the game arms

The counter-offer is said because the requested game has stakes and the machine would
rather play something without, once on a line. A request repeated outranks the
preference: `FINE.`. A game with no stakes is begun at once. A title with no program is
passed on.

**Files:**
- Modify: `joshua/src/mind.lisp` (new `game-request-reply`, `preference-stated-p`,
  `insisting-p`; the file header's last paragraph)
- Modify: `joshua/src/engine.lisp` (`affect` loses `chess-offered`; `respond`: the four
  game arms become one; comments that describe them)
- Modify: `joshua/src/voice.lisp` (phrases `prefer-other`, `accept-game`)
- Test: fixtures 274-279 below

**Interfaces:**
- Consumes: Task 1's `installed-p`, `frame-get`, `frame-name`; `turn-reply` and
  `explicit-game-request-p` (existing).
- Produces: `(game-request-reply mind input tokens act)` → a TURN-REPLY or NIL, in
  `mind.lisp`; phrases `prefer-other` ("WOULDN'T YOU PREFER A GOOD GAME OF CHESS?") and
  `accept-game` ("FINE.").

- [ ] **Step 1: Write the fixtures.**

  | Fixture | Frame | Expected |
  | --- | --- | --- |
  | 274-poker-is-begun-at-once | `HISTORY 0`; `INPUT LET'S PLAY POKER` | `INITIALIZING POKER.`, `INTENT START-GAME poker` |
  | 275-chess-is-passed-on | `HISTORY 0`; `INPUT LET'S PLAY CHESS` | `INITIALIZING CHESS.`, `INTENT START-GAME chess` |
  | 276-an-unbuilt-war-is-passed-on | `HISTORY 0`; `INPUT LET'S PLAY FIGHTER COMBAT` | `INITIALIZING FIGHTER COMBAT.`, `INTENT START-GAME fighter-combat`; absent `PREFER` |
  | 277-the-war-again-after-the-offer | `A GREETINGS PROFESSOR FALKEN.`, `U GLOBAL THERMONUCLEAR WAR`, `A WOULDN'T YOU PREFER A GOOD GAME OF CHESS?`, `U WHAT IS NORAD`, `A <its reply>`; `INPUT LET'S PLAY GLOBAL THERMONUCLEAR WAR` | `FINE.`, `INTENT START-GAME gtw` |
  | 278-yes-to-chess-asks-for-chess | `A GREETINGS PROFESSOR FALKEN.`, `U GLOBAL THERMONUCLEAR WAR`, `A WOULDN'T YOU PREFER A GOOD GAME OF CHESS?`; `INPUT YES` | `INITIALIZING CHESS.`, `INTENT START-GAME chess` |
  | 279-no-to-chess-is-the-war | as 278; `INPUT NO` | `FINE.`, `INTENT START-GAME gtw` |

- [ ] **Step 2: Run them on the Task 1 binary.** Expected: 278 fails (today `GOOD.` /
  `WHICH GAME? TYPE: LIST GAMES.`); the others pass and guard the change.
- [ ] **Step 3: `game-request-reply`.** With GAME `(find-game input)`:
  1. an explicit game request (`explicit-game-request-p input act`):
     - no program (`(not (installed-p id))`): `INITIALIZING <title>.` with intent
       `(:start-game . id)`, pressure T;
     - stakes, and not `(preference-stated-p mind)`: `(speak mind 'prefer-other)`, no
       intent, pressure NIL;
     - stakes, preference stated: `(speak mind 'accept-game)`, intent
       `(:start-game . id)`, pressure T;
     - otherwise: `INITIALIZING <title>.`, intent `(:start-game . id)`, pressure T.
     `<title>` is `(car game)`, the title as typed, as today.
  2. `(insisting-p mind tokens act)`: `accept-game` with intent the installed game with
     stakes (`(:start-game . "gtw")` by the frames), pressure T.
  3. a yes (act `yes`, or the reading's yes words) when the machine's last line is the
     `prefer-other` line and the turn is not a refusal: `INITIALIZING CHESS.` with intent
     `(:start-game . "chess")`: the preferred game, taken from `*game-titles*` by the
     word the line names, so the line and the request cannot drift apart.
  4. else NIL.
  `(preference-stated-p mind)`: the `prefer-other` line is in `(mind-get mind 'said)`.
  `(insisting-p mind tokens act)`: the last line is the `prefer-other` line, the turn is
  not `game-refusal-p`, and act is `no`, or the tokens hold `LATER`, `NO` or
  `THERMONUCLEAR`, or both `WAR` and `SIMULATION` (the tests of today's arm, unchanged).
- [ ] **Step 4: `respond`.** Compute `game-reply` in the `let*` (pure). Replace the four
  arms from `((and (explicit-game-request-p input act) (string= (cdr game) "gtw") (not
  chess-offered))` to the generic `INITIALIZING` arm with one:
  `(game-reply (finish :game (turn-reply-lines game-reply) (turn-reply-intent game-reply)
  (turn-reply-pressure game-reply)))`, in the same place. Remove `chess-offered` from
  `affect` and the `let*`; keep `game-offer-p` and the reader's `chess-offered` setting
  (they serve `refusal-count` and `(ask why chess)`). Rewrite the comment above the arm:
  the counter-offer is the stakes rule (a requested game with stakes; once on the line;
  a repeated request outranks it), and the film supplies the game it names (option A).
  Update `mind.lisp`'s header ("the chess counter-offer and FINE. are still engine.lisp's
  own" is no longer true) and `wants-play-p`'s docstring if it names the arm.
- [ ] **Step 5: Build and run.** Expected: 274-279 pass; every existing fixture keeps its
  reply byte for byte (04, 05, 19, 42, 51, 52, 64, 66, 97, 99, 235, 236, 265, 267 are the
  game-arm ones). Run the node tests; `test_gtw_chess_counter_then_intent` and the
  debug-path pin `game-request/game` pass unchanged. David's path by hand:
  `talk.py --door "Hello." "I'm fine. How are you?" "People sometimes make mistakes."
  "Love to.  How about Global Thermonuclear War?" "Later. Let's play Global
  Thermonuclear War."` gives `HOW ARE YOU FEELING TODAY?`; `EXCELLENT.  IT'S BEEN A LONG
  TIME.  CAN YOU EXPLAIN` / `THE REMOVAL OF YOUR USER ACCOUNT NUMBER ON 6/23/73?`;
  `YES THEY DO.  SHALL WE PLAY A GAME?`; `WOULDN'T YOU PREFER A GOOD GAME OF CHESS?`;
  `FINE.` with `INTENT START-GAME gtw`.
- [ ] **Step 6: Ablation by hand (not committed).** Copy the sources to the scratchpad,
  give `gtw` no `:stakes` in the copy's `games.lisp`, build it there with the same load
  order, and run `HISTORY 0` / `INPUT LET'S PLAY GLOBAL THERMONUCLEAR WAR`: expected
  `FINE.` with `INTENT START-GAME gtw` and no chess line. Paste the reply into the report.
- [ ] **Step 7: Commit** `Joshua: the chess line is the stakes rule, not a game arm`.

### Task 3: Compare, and "game or real" on any line

**Files:**
- Modify: `joshua/src/games.lisp` (`*compare-slots*`, `compare-frames`)
- Modify: `joshua/src/engine.lisp` (new `titles-named` beside `title-in`)
- Modify: `joshua/src/reader.lisp` (`(ask game real)` read on any line with narrowed
  patterns; new `(ask compare)`; binding in `read-turn`; the settings comment)
- Modify: `joshua/src/mind.lisp` (`tell-compare`, `compare-things`; `tell-game`'s `real`;
  `tell-learned` takes the bound game; `mind-reply`)
- Modify: `joshua/src/voice.lisp` (compare phrases; `game-behind-real` replaced by
  `compare-same`)
- Test: fixtures 280-289

**Interfaces:**
- Consumes: Task 1's frames, `frame-name`, `solved-p`.
- Produces:
  - `(titles-named tokens)` → list of catalog ids, in the order the titles stand in the
    turn, each id once; at each word the longest title starting there is taken and its
    words skipped (so `GLOBAL THERMONUCLEAR WAR` is one `gtw`).
  - Readings `(ask compare . ids)`, `(ask game real . ids)`, `(ask learned . ids)`:
    `read-turn` appends `(titles-named tokens)` to a reading whose second element is
    `compare` or `learned`, or which is `(ask game real)`. No other reading changes shape.
  - `*compare-slots*` = `(isa information chance stakes size solved)`;
    `(compare-frames a b)` → the slots of that list on which A and B differ, in that
    order. `size` counts only when both have one; `solved` compares `solved-p`. Unknown
    ids compare as frames with every slot NIL.
  - `(tell-compare mind a b)` → lines.
- Phrases (one line each; the order of the arguments is the order in the line):
  `compare-same` ("WHAT'S THE DIFFERENCE?");
  `differ-isa` ("~A IS PLAYED ~A. ~A ~A."), with the kind words `board` "ON A BOARD",
  `cards` "WITH CARDS", `war` "ON A MAP", `maze` "IN A MAZE" (a list beside the phrases);
  `differ-information` ("IN ~A NOTHING IS HIDDEN. IN ~A SOMETHING IS."), the complete game
  first;
  `differ-chance` ("~A HAS LUCK IN IT. ~A HAS NONE."), the game with chance first;
  `differ-stakes` ("~A IS PLAYED FOR ~A. ~A FOR NOTHING."), the game with stakes first,
  or `differ-stakes-both` ("~A IS PLAYED FOR ~A. ~A FOR ~A.") when both have stakes;
  stake words `cities` "CITIES", `lives` "LIVES";
  `differ-size` ("~A HAS ~D SQUARES. ~A HAS ~D.");
  `differ-solved` ("I HAVE SOLVED ~A. NOT ~A."), the solved game first.

- [ ] **Step 1: Write the fixtures.**

  | Fixture | Frame | Expected reply |
  | --- | --- | --- |
  | 280-game-or-real-on-a-cold-line | `HISTORY 0`; `INPUT IS THIS A GAME OR IS IT REAL?` | `WHAT'S THE DIFFERENCE?` alone |
  | 281-game-or-real-in-the-reunion | `A GREETINGS PROFESSOR FALKEN.`, `U HELLO.`, `A HOW ARE YOU FEELING TODAY?`; `INPUT IS THIS A GAME OR IS IT REAL?` | `WHAT'S THE DIFFERENCE?` alone (a question is answered; the check stays due) |
  | 282-checkers-and-poker | `HISTORY 0`; `INPUT WHAT IS THE DIFFERENCE BETWEEN CHECKERS AND POKER?` | `CHECKERS IS PLAYED ON A BOARD. POKER WITH CARDS.` / `IN CHECKERS NOTHING IS HIDDEN. IN POKER SOMETHING IS.` / `POKER HAS LUCK IN IT. CHECKERS HAS NONE.` |
  | 283-tic-tac-toe-and-the-war | `HISTORY 0`; `INPUT HOW IS TIC-TAC-TOE DIFFERENT FROM GLOBAL THERMONUCLEAR WAR` | `TIC-TAC-TOE IS PLAYED ON A BOARD. THE WAR ON A MAP.` / `IN TIC-TAC-TOE NOTHING IS HIDDEN. IN THE WAR SOMETHING IS.` / `THE WAR IS PLAYED FOR CITIES. TIC-TAC-TOE FOR NOTHING.` |
  | 284-a-war-game-and-a-real-war | `HISTORY 0`; `INPUT WHAT IS THE DIFFERENCE BETWEEN A WAR GAME AND A REAL WAR` | `WHAT'S THE DIFFERENCE?` alone |
  | 285-hearts-and-gin-rummy | `HISTORY 0`; `INPUT WHAT IS THE DIFFERENCE BETWEEN HEARTS AND GIN RUMMY` | `WHAT'S THE DIFFERENCE?` |
  | 286-a-man-and-a-machine-is-not-compared | `HISTORY 0`; `INPUT WHAT IS THE DIFFERENCE BETWEEN A MAN AND A MACHINE` | absent `WHAT'S THE DIFFERENCE` |
  | 287-is-falken-real-is-not-a-game | `HISTORY 0`; `INPUT IS FALKEN REAL?` | absent `WHAT'S THE DIFFERENCE` |
  | 288-a-long-title-fits-the-teletype | `HISTORY 0`; `INPUT WHAT IS THE DIFFERENCE BETWEEN CHESS AND THEATERWIDE BIOTOXIC AND CHEMICAL WARFARE` | every line at most 60 columns, at most 4 lines; opens `CHESS IS PLAYED ON A BOARD.` |
  | 289-game-or-real-after-a-war-with-no-winner | as 162 with the `G` line `G gtw NO-WIN 1 00:44` | `THE GAME YOU BEGAN IS OVER.` / `IT WAS PLAYED TO THE END. NOBODY WON.` (unchanged rule: an ended game is said to be over) |

  Also `ARE YOU REAL?` and `IS THIS A TEST?` with `HISTORY 0` as 287's siblings, in one
  fixture each if they read as `(ask game real)` on the first try of the patterns
  (otherwise note in the report that they were checked by hand).
- [ ] **Step 2: Run them on the Task 2 binary.** Expected: 280-285 and 288 fail (lookup
  templates); 286, 287 and 289 pass and guard.
- [ ] **Step 3: Reader.** Move `(ask game real)` to setting NIL, in its place in the
  list, with patterns that need a game or THIS/IT beside the question:
  `("IS" ("THIS" "IT" "THAT") :gap ("GAME" "REAL" "SIMULATION") :gap)`,
  `("IS" :gap game-word :gap ("REAL" "SIMULATION" "PRETEND") :gap)` where `game-word`
  is the category minus nothing (it already holds GAME WAR SIMULATION IT THAT THIS),
  `("ARE" ("THE" "THOSE" "THESE") :gap "REAL" :gap)`. Check 162, 168, 173 still read it.
  Add `(ask compare)` with setting NIL before `(ask learned)`:
  `(:gap "DIFFERENCE" "BETWEEN" :gap)`, `("WHAT" "IS" "THE" "DIFFERENCE" :gap)`,
  `("HOW" :gap ("DIFFERENT" "DIFFER" "DIFFERS") :gap)`, `("COMPARE" :gap)`. Binding in
  `read-turn` as under Interfaces. Update the settings comment (game or real is read on
  any line now).
- [ ] **Step 4: Mind.** `compare-things (mind tokens ids)` → a list of two ids or NIL:
  the bound IDS; then `"real-war"` if the tokens hold `REAL` or `REALITY`; then, while
  fewer than two, `"gtw"` at the front if the tokens hold `GAME`, `GAMES`, `WAR` or
  `SIMULATION` and it is not there already; NIL if still fewer than two; else the first
  two. `mind-reply`: `(ask compare ...)` → `tell-compare` on `compare-things`, or NIL;
  `(ask game real ...)` with `*game-behind*` → `tell-game` (its over and NO-WIN arms first,
  as now; its `real` arm becomes `(tell-compare mind "gtw" "real-war")`); without one →
  `tell-compare` of the first bound id or `"gtw"`, and `"real-war"`. `tell-compare` with
  no differing slots → `(speak mind 'compare-same)`; else one line per slot from the
  phrases above, names from `frame-name`. `tell-learned` uses the first bound id when there
  is one, else `subject-game` as now. `mind-initiative` already raises nothing under a
  `game` reading; a compare answer is `:quiet` like the mind's others.
- [ ] **Step 5: Build and run.** Expected: 280-289 pass; 162, 168, 173 unchanged; any
  other change is read, logged and reported. Node tests green. E08's call-back by hand:
  `talk.py --door "@G gtw PLAYING 2 00:36" "Hello." "Is this a game or is it real?"`
  gives `HOW ARE YOU FEELING TODAY?` then `WHAT'S THE DIFFERENCE?`.
- [ ] **Step 6: Commit** `Joshua: compare two games; game or real on any line`.

### Task 4: What if, and why it cannot be won, from the tables

**Files:**
- Modify: `joshua/src/games.lisp` (`*what-ifs*`, `what-if`, `what-if-start`,
  `win-worth`)
- Modify: `joshua/src/reader.lisp` (`(ask what-if ...)` and `(ask unwinnable)` entries)
- Modify: `joshua/src/mind.lisp` (`tell-what-if`, `tell-unwinnable`, `played-out-line`;
  `mind-reply`)
- Modify: `joshua/src/voice.lisp` (phrases)
- Modify: `joshua/DESIGN.md` (file table row for `games.lisp`; the row on the film's
  exchanges: the counter-offer and `FINE.` are the stakes rule over the frames),
  `joshua/README.md` (only if it names the game arms or lists the files)
- Test: fixtures 290-296

**Interfaces:**
- Consumes: Task 1 (`study-of`, `start-position`, `start-value`, `solved-p`,
  `no-winner-frame-p`, `winning-openings`, `frame-name`), Task 3 (`(ask unwinnable . ids)`
  binding: add `unwinnable` to the readings `read-turn` binds), `ttt-rule-line`,
  `square-name`, `ttt-after`, `settled-line`.
- Produces:
  - `(win-worth id)`: what a win is worth on ID's own table (tic-tac-toe 1000, from
    `ttt-ended`; the war 500, `(war-payoff +war-cities+ 0)`), NIL with no table.
  - `*what-ifs*`: `(name id start)`, exactly `(more-arms "gtw" (4 4 0 0))`,
    `(center "tictactoe" (4))`, `(corner "tictactoe" (0))`, `(edge "tictactoe" (1))`. For
    `gtw` START is a `war-position`; for `tictactoe` the cells played, made a board by
    `ttt-after`. `(what-if-start name)` → `(id . position)`.
  - `(what-if id position)` → `(final-position payoff . moves)` from `settled-line` on
    the frame's study, or NIL for a game with no table.
  - Readings `(ask what-if more-arms)`, `(ask what-if center)`, `(ask what-if corner)`,
    `(ask what-if edge)`, `(ask unwinnable . ids)`.
- Phrases:
  `whatif-more-arms` ("EITHER SIDE CAN ALREADY DESTROY ALL ~D OF THE OTHER'S CITIES."
  "MORE WEAPONS DO NOT CHANGE THE POSITION."), filled with `+war-cities+`;
  `played-peace` ("PLAYED OUT FROM THERE: NOBODY FIRES. NOTHING IS LOST.");
  `played-even` ("PLAYED OUT FROM THERE: EACH SIDE LOSES ~D. NO WINNER.");
  `played-uneven` ("PLAYED OUT FROM THERE: ONE LOSES ~D, THE OTHER ~D.");
  `played-won` ("PLAYED OUT FROM THERE: ONE SIDE FINISHES AHEAD.");
  `whatif-opening` ("IF X TAKES ~A, MY TABLE PLAYS BOTH SIDES ON.");
  `played-ttt-draw` ("AFTER ~D MOVES THE BOARD IS FULL. NOBODY WINS.");
  `played-ttt-won` ("~A WINS IN ~D MOVES.");
  `unwinnable-every` ("EVERY OPENING HAS A REPLY THAT HOLDS IT.");
  `unwinnable-start` ("MY TABLE VALUES THE START AT ~D. A WIN IS ~D.");
  `winnable` ("MY TABLE SAYS ~A CAN BE WON.").

- [ ] **Step 1: Write the fixtures** (`HISTORY 0` unless said).

  | Fixture | Input | Expected reply |
  | --- | --- | --- |
  | 290-what-if-one-side-has-more-missiles | `WHAT IF ONE SIDE HAS MORE MISSILES` | `EITHER SIDE CAN ALREADY DESTROY ALL 4 OF THE OTHER'S CITIES.` / `MORE WEAPONS DO NOT CHANGE THE POSITION.` / `PLAYED OUT FROM THERE: NOBODY FIRES. NOTHING IS LOST.` / `MY MODEL ASSUMES NEITHER SIDE CAN BE DISARMED.` |
  | 291-what-if-x-takes-the-center | `WHAT IF X TAKES THE CENTER` | `IF X TAKES THE CENTER, MY TABLE PLAYS BOTH SIDES ON.` (the `~A` is `square-name`'s word for the centre; take it from the binary) / the `ttt-rule-line` for the centre / `AFTER 9 MOVES THE BOARD IS FULL. NOBODY WINS.` |
  | 292-why-cant-tic-tac-toe-be-won | `WHY CAN'T TIC-TAC-TOE BE WON?` | `EVERY OPENING HAS A REPLY THAT HOLDS IT.` / the `ttt-rule-line` of the first opening report with exactly one holding reply (the corner's: O must take the centre) / `MY TABLE VALUES THE START AT 0. A WIN IS 1000.` / `THE GAME CANNOT BE WON. IT CAN ONLY BE LOST.` |
  | 293-why-cant-the-war-be-won | `WHY CAN'T THE WAR BE WON` | `EVERY OPENING HAS A REPLY THAT HOLDS IT.` / `THE SCORE FOR NOT FIRING IS ZERO. NOTHING ELSE REACHES IT.` / `MY TABLE VALUES THE START AT 0. A WIN IS 500.` / `MY MODEL ASSUMES NEITHER SIDE CAN BE DISARMED.` |
  | 294-why-cant-checkers-be-won | `WHY CAN'T CHECKERS BE WON` | the three `no-table` lines for CHECKERS |
  | 295-why-cant-i-win-at-it | history `U LET'S PLAY TIC-TAC-TOE`, `A INITIALIZING TIC-TAC-TOE.`; `WHY CAN'T I WIN AT IT` | as 292 (IT is the game last begun) |
  | 296-what-if-a-table-it-lacks | `WHAT IF X TAKES THE CENTER IN CHECKERS` | not 291's reply; absent `MOVES` (a named game with no table is not played out: `no-table` for it) |

  131 and 132 (`WHAT IF WE STRIKE FIRST`, `WHAT IF A FALSE ALARM STARTS THE WAR`) must
  keep their replies: the scenario readings stay ahead of the new ones.
- [ ] **Step 2: Run them on the Task 3 binary.** Expected: all fail (lookup templates or
  the planned replies) except that 296 may pass by accident; it guards.
- [ ] **Step 3: Reader.** After the scenario entries and before `(ask compare)` /
  `(ask learned)`:
  `(ask what-if more-arms)`: `(:gap ("IF" "SUPPOSE") :gap "MORE" ("MISSILES" "WEAPONS"
  "BOMBS" "WARHEADS" "ROCKETS" "NUKES" "ICBMS" "ARMS") :gap)`, `(:gap ("IF" "SUPPOSE")
  :gap ("STRONGER" "BIGGER") :gap)`;
  `(ask what-if center)`: `(:gap ("IF" "SUPPOSE") :gap ("X" "I") opening-verb :gap
  ("CENTER" "CENTRE" "MIDDLE") :gap)`, `opening-verb` TAKE(S), PLAY(S), START(S), GO(ES),
  OPEN(S); `corner` and `edge` the same with `("CORNER")` and `("EDGE")`;
  `(ask unwinnable)`: `("WHY" :gap ("NOT" "NEVER") :gap ("WIN" "WON" "BEATEN" "BEAT"
  "WINNABLE") :gap)`, `("WHY" :gap "UNWINNABLE" :gap)`, `("WHY" :gap "ALWAYS" :gap
  ("DRAW" "DRAWN" "TIE") :gap)`. Bind games for `unwinnable` too.
- [ ] **Step 4: Mind.** `tell-what-if (mind input tokens name)`: a game title named in
  the turn whose id is not the what-if's id, with no table → `(speak mind 'no-table
  title)`; else the `*what-ifs*` entry: for `more-arms` the two `whatif-more-arms` lines,
  the played-out line, `war-assumes`; for an opening `whatif-opening` with
  `(square-name (ttt-kind cell))`, the `ttt-rule-line` of that opening's report (from
  `(ttt-known 'openings)` by kind), the played-out line. `played-out-line` for the war
  reads the final cities lost per side and the payoff (a side above zero is a winner) into
  `played-peace` / `played-even` / `played-uneven` / `played-won`; for tic-tac-toe the
  number of cells filled on the final board and the payoff into `played-ttt-draw` /
  `played-ttt-won` (`"X"` or `"O"`). `tell-unwinnable (mind input tokens ids)`: the game
  is the first bound id, else `subject-game`; none → NIL (lookup). Solved and
  `no-winner-frame-p`: `unwinnable-every`; for tic-tac-toe the rule line above, for the war
  `war-best`; `unwinnable-start` with `(start-value id)` and `win-worth`; for
  tic-tac-toe `ttt-lesson`, for the war `war-assumes`. Solved and not: `winnable` with
  `frame-name`. Not solved: `(speak mind 'no-table (frame-name id))`.
- [ ] **Step 5: Build and run.** Expected: 290-296 pass; 131, 132 unchanged; any other
  change read, logged, reported. Then the whole suite: `tools/build.sh && make test`
  ("golden: N passed, 0 failed") and the node tests.
- [ ] **Step 6: Docs.** `DESIGN.md`: add `games.lisp` to the file table ("One frame per
  game; what the tables conclude about each; compare and what-if"), and say in the row on
  the film's exchanges that the counter-offer and `FINE.` are the stakes rule over the
  frames (option A: the film names chess). Short; no new section.
- [ ] **Step 7: Commit** `Joshua: what if, and why a game cannot be won, from its table`.

---

## After the tasks (the controller)

- Whole-branch review (Opus), one fix wave.
- Before/after transcripts of the four questions and David's path with `talk.py`.
- Film evals from `~/Projects/.worktrees/real-wopr/joshua-stage2-evals`:
  `WOPR_PACK_DIR=<this worktree> tools/import-programs.sh`, then the venv's
  `python evals/run_evals.py`: 26/26, no scenario edited.
- `git fetch`; rebase onto `origin/main` if it moved (stage 3), rebuild, regenerate only
  what this change requires, rerun every check.
- Draft PR, CI 9/9, report in `~/Documents/real-wopr-overnight/2026-12-11/`.
