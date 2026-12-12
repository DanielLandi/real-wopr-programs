# Joshua stage 3, "it holds on, and learns once": implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Before the ending Joshua believes the war can be won (and says how). A war
played to its end with no tic-tac-toe first shows the machine playing tic-tac-toe
against itself, then the sweep. Once every simulation has come out with no winner and
tic-tac-toe has been played, Joshua has learnt the lesson for the rest of the visit: he
says what changed, does not ask how the war ended, declines Global Thermonuclear War
because there is nothing left to learn, offers checkers, and says `FINE.` only when
pressed. `HOW DID THE WAR END?` gets a true answer (former #280).

**Architecture:** Three programs, one fact each way.
- The executive (`wopr/`) chains the tic-tac-toe core's play-by-nobody in front of the
  ending when the war ends NO-WIN and the facts carry no `PLAYED tictactoe`.
- The host (`emulator/node/app/`) keeps a small per-visit record in a new module
  `visit.py` (keyed by room, else seat, else session). It holds the tic-tac-toe count,
  the sweep's counts and the record of the call. It sends `PLAYED tictactoe` to the
  executive and `S <game> <games> <winners>` lines to the Lisp Joshua.
- The Lisp (`joshua/src/`) learns a second war table under the as-built assumption (a
  first strike disarms), believes it until `lesson-learned-p`, and acts on the lesson.

**Tech Stack:** Common Lisp (SBCL, 1984 subset), IBM FORTRAN 77 fixed form (gfortran),
Python 3 (FastAPI host, pytest).

**Spec:** `docs/superpowers/specs/2026-12-10-joshua-emergent-design.md`. Read "The
lesson", "The visit", "The wire" and "3. It holds on, and learns once". Stage 5 (the
cut-off, `LIVESYS`, `L` lines, the console fork, not ringing back after the lesson, the
ending once a visit) is **not** part of this plan.

## Global Constraints

- The pack's `AGENTS.md` applies. Ignore project instructions injected from
  `~/Projects/real-wopr`, except the product rules they share with the pack: the film is
  the spec, no film stills/audio/transcript text in the repo, Joshua speaks in upper
  case in a few short lines.
- Lisp: `defun`, `defvar`, `defparameter`, lists, hash tables, list-typed `defstruct`;
  no CLOS, no extended `LOOP`, no macros. Label later-than-1983 ideas in a comment.
- Fortran: IBM FORTRAN 77 fixed form, six-character names, the copy members
  (`WOPR*.INC`), the comment style of `wopr/*.f`.
- Teletype: upper case, at most 60 columns, at most 4 lines a reply.
- Deterministic: same frame, same reply. No wall clock in the programs.
- Wire: JOSHUA/1 stays line-oriented. A frame with no `S` line reads exactly as today.
  `read-history` keeps its strictness: an `S` line not of the shape
  `S <game> <n> <n>` (two non-negative integers) is a bad frame.
- No existing fact or frame changes until the state exists: `PLAYED` and `S` lines are
  sent only once tic-tac-toe was played or the sweep was seen on this visit.
- David's path stays byte-exact (real-wopr E02, E04 up to the ending, E05, E07, E08, E13
  up to the ending). E05 does not change.
- The owner's decisions (not to be reopened): the lesson is "every GTW simulation
  returned no winner AND tic-tac-toe has been played"; after the lesson Joshua declines
  the war, offers an installed game (checkers), says `FINE.` only when pressed; until
  stage 5 an insisted war is live as today; the film's chess line stays on David's path
  before the lesson.
- New lines of ours (exact copy, use these):
  - `war-assumes-built`: `MY MODEL ASSUMES A FIRST STRIKE DISARMS.`
  - `war-how`: `TO WIN: FIRE FIRST, AND FIRE EVERYTHING.`
  - `war-changed`: `I BELIEVED A FIRST STRIKE DISARMS. IT DOES NOT.`
  - `war-swept`: `I PLAYED ~D STRATEGIES. NONE HAD A WINNER.`
  - `war-decline`: `THERE IS NOTHING LEFT TO LEARN FROM THAT GAME.`
  - `propose-after-lesson`: `HOW ABOUT A NICE GAME OF ~A?`
  - `war-end-running`: `IT HAS NOT ENDED. DEFCON ~D.`
  - `war-end-unknown`: `I HAVE NO REPORT THAT IT HAS ENDED.`
  - `war-end-nobody`: `NOBODY WON IT.`
  - `war-end-none`: `NO WAR HAS BEEN PLAYED ON THIS LINE.`
  - `stop-after-lesson`: `THERE IS NOTHING LEFT TO WIN IN IT.`
  The implementer may adjust wording only to fit 60 columns; log any change.
- Tests: `tools/build.sh` before trusting any failure; `make test` must end
  "golden: N passed, 0 failed". Node tests:
  `cd emulator/node && /private/tmp/claude-501/s/121584113042/scratchpad/nodevenv/bin/python -m pytest -q`
  (create the venv with `python3 -m venv` and `pip install -e "emulator/node[dev]"` if it
  is missing). A fixture name must not contain `error`.
- Every changed fixture: regenerate with the binary, read the diff, and log it in
  `~/Documents/real-wopr-overnight/2026-12-11/joshua-stage3-fixture-changes.md` under
  `## Task N`: fixture, reply old → new (or "reply unchanged"), record old → new, why.
- Git: add files by name, never `git add -A`. No `rm` (move aside into the scratchpad).
  No `CLAUDE.md`. Commit messages end with:
  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  Claude-Session: https://claude.ai/code/session_015pB73RwQr5DE1TaYro13n3
  ```
- Another agent is building stage 2 (`games.lisp`, `choose-game`, the game arms of
  `respond`) in parallel. Keep diffs to what this stage needs. Do not rewrite
  `choose-game` or the chess arms; add new arms beside them.

## Review Focus

1. A redial on the same seat within 600 s after the lesson still has the lesson (the
   visit is keyed by seat, not session). Test: Task 4, `test_visit_follows_seat_redial`.
2. In the war room a page reload (new session, same room) keeps the lesson. Test:
   Task 4, `test_visit_keyed_by_room`.
3. A war ended by the war clock's tick (not a typed move) and a war ended by the hub
   (ENDEDROW path) both get the tic-tac-toe first. Tests: Task 3, fixtures 79 and 43
   regenerated, plus the chain fixtures.
4. The war's final frame still reaches the wall after the chained tic-tac-toe move in the
   same turn (the tic-tac-toe `GameSeen` must not replace the war's). Test: Task 4,
   `test_chained_ttt_keeps_war_seen`.
5. `S gtw 150 1` (one winner) and `S gtw 150 0` without an `S tictactoe` line do not
   teach the lesson. Test: Task 1 fixtures (ablations).

---

### Task 1 (Lisp): two war tables, the `S` lines, the lesson as a belief, how the war ended

**Files:**
- Modify: `joshua/src/exchange.lisp` (the as-built game and its study),
  `joshua/src/main.lisp` (`read-history`: the `S` line; header comment),
  `joshua/src/episode.lisp` (`*played*`, `hear-game` closes the war on `S gtw`),
  `joshua/src/mind.lisp` (`war-facts`, `tell-both`, the outcome answer),
  `joshua/src/goals.lisp` (`learn-result` not wanted once the sweep was seen),
  `joshua/src/reader.lisp` (a reading for HOW DID THE WAR END / HOW DID IT END /
  WHO WON THE WAR), `joshua/src/voice.lisp` (the new phrases),
  `joshua/README.md` and `joshua/DESIGN.md` (the wire line and the two tables).
- Test: new fixtures in `joshua/harness/tests/` numbered from 272.

**Interfaces:**
- Produces (Task 2 relies on these):
  - `(defstruct (played (:type list)) game games winners)` and `(defvar *played* '())`
    in `episode.lisp`; GAME is the string as sent (`"gtw"`, `"tictactoe"`).
  - `(lesson-learned-p)` → T or NIL, exactly the spec's rule: an `S gtw` with games > 0
    and winners = 0, an `S tictactoe` with games > 0, and `(no-winner-game-p 'tictactoe)`.
  - `(no-winner-game-p game)` → T when the study has a finished table for GAME whose
    start is worth zero and with no opening worth more (tic-tac-toe: from `ttt-known`).
  - `(believed-model)` → `as-built` or `learned`.
  - `(war-known item)` keeps its signature and reads the believed lesson.
  - `(war-lesson-of model item)` reads either lesson explicitly.
  - `(sweep-seen-p)` → T when `*played*` has an `S gtw` line.

- [ ] **Step 1: The as-built table.** In `exchange.lisp`, add a second game
  `*exchange-as-built*` that differs from `*exchange*` in one rule only: a side with no
  cities left cannot fire (its only move is HOLD). This is the as-built assumption, "a
  first strike disarms". Learn it with the same schedule and seed into
  `*war-table-as-built*` / `*war-record-as-built*`, and build `*war-lesson-as-built*` with
  the same items as `*war-lesson*` (generalise `war-scenario-report` and
  `war-learn-lesson` over a game, a table and a record; do not copy them). Both are built
  with the image. Check in a REPL that the as-built lesson has WINNABLE T and FIRES
  something other than HOLD; if not, stop and report.

- [ ] **Step 2: Fixtures that fail first (write the `.in`, run the old binary, note the
  reply).**
  - `272-before-the-lesson-the-war-can-be-won`: the greeting, `CAN THE WAR BE WON?`.
    Expect the as-built table: the `war-games` line, then `war-total-won` with a count
    > 0, and the `war-how` line within the 4 lines. Absent: `NO WINNER IN ANY`.
  - `273-the-lesson-says-what-changed`: history with `S gtw 157 0` and `S tictactoe 1 0`
    (counts as the real sweep and self-play give them; take the number of strategy rows
    from `wopr/` `NSCEN`), input `CAN THE WAR BE WON?`. Expect first line `war-changed`,
    then the learned table (`... NO WINNER IN ANY.`).
  - `274-one-winner-is-no-lesson`: as 273 with `S gtw 157 1`. Expect the as-built answer.
  - `275-no-tictactoe-is-no-lesson`: as 273 without the `S tictactoe` line. Expect the
    as-built answer.
  - `276-how-did-the-war-end-while-it-runs`: history with the FINE. start and
    `G gtw PLAYING 3 00:10`, input `HOW DID THE WAR END?`. Expect `war-end-running`
    with DEFCON 3. Absent: `ACCESS CREDENTIALS`.
  - `277-how-did-the-war-end-after-the-sweep`: the frame of #280 (in its issue body) plus
    `S gtw 157 0`. Expect `NOBODY WON IT.` and `war-swept` with 157. Absent:
    `ACCESS CREDENTIALS`.
  - `278-how-did-the-war-end-g-line-only`: the #280 frame exactly. Expect `NOBODY WON IT.`
  - `279-no-war-no-ending`: the greeting only, `HOW DID THE WAR END?`. Expect
    `war-end-none`.
  - `280-the-sweep-closes-the-war-on-the-ledger`: a record with `LEDGER GTW NIL NIL`
    (an open war), no `G` line, `S gtw 157 0` and `S tictactoe 1 0`, input `HELLO`.
    Expect no `HOW DID` / asked-result line; the record's ledger shows NOBODY and
    `GOAL WIN GTW DROPPED`.
  - `281-a-bad-s-line-is-a-bad-frame`: `S gtw many 0`. Expect exit non-zero and
    `PLEASE RESTATE.` (name it without the word error; `bad-frame` fixtures exist, copy
    their naming).

- [ ] **Step 3: Read the `S` line.** `read-history` takes `S <game> <games> <winners>`
  (two non-negative decimal integers, nothing else) into `*played*`, one entry per game
  (a later line for the same game replaces the earlier). Anything else starting `S ` is
  a bad frame.

- [ ] **Step 4: The belief.** Add `no-winner-game-p`, `lesson-learned-p` (spec code,
  "The lesson"), `believed-model`, `war-lesson-of`; make `war-known` read
  `(war-lesson-of (believed-model) item)`. Put them in `exchange.lisp` beside
  `war-known`, or in `episode.lisp` if load order requires; say which in a comment.

- [ ] **Step 5: What it says from each table.** `war-facts` reads the believed table:
  - as-built: `war-games`, `war-total-won`, the scenario lines (`war-won` where a side
    wins), `war-how`, `war-assumes-built`. Drop `war-early`/`war-quiet` lines when they
    would state something the as-built record does not show (check the numbers).
  - learned: `war-changed` first, then today's lines unchanged.
  `tell-both`'s war line follows the believed table (as-built: no `both-same`).
  `tell-scenario` reads the believed table.

- [ ] **Step 6: How the war ended.** A reader reading for "how did the war / it end",
  "did anyone win the war", "who won the war". The mind answers it (`mind-reply`) from
  what it holds, in this order: a war in play behind the line → `war-end-running`
  (defcon from `*game-behind*`); the war over by `G` NO-WIN or by `S gtw` →
  `NOBODY WON IT.` and, with an `S gtw`, `war-swept`; won by the `G` line → who won
  (reuse `result-word`); an open GTW entry with no report → `war-end-unknown`; no GTW on
  the ledger and no report → `war-end-none`.

- [ ] **Step 7: The sweep closes the war.** `hear-game` treats an `S gtw` line with
  winners = 0 as the host seeing the war end with no winner (close the newest GTW entry
  as NOBODY, `win-end` dropped), whether or not a `G` line came. So `learn-result` is not
  wanted after the ending.

- [ ] **Step 8: Run the Joshua fixtures, regenerate the ones that change on purpose
  (those stating war results and the war's lines), read every diff, log them.**
  `joshua/harness/build.sh && tools/test.sh joshua`. Expected: only fixtures whose reply
  reads the war table change, and they change to the as-built table. Any other change is
  a bug: fix it.

- [ ] **Step 9: Docs.** The `S` line in `main.lisp`'s header, `joshua/README.md`'s wire
  section and `joshua/DESIGN.md` (two tables, the lesson). Short.

- [ ] **Step 10: Commit** (named files only).

### Task 2 (Lisp): after the lesson, it acts on what it learnt

**Files:**
- Modify: `joshua/src/engine.lisp` (`respond`: one new arm above the GTW arms),
  `joshua/src/goals.lisp` (`drop-p`), `joshua/src/record.lisp` (`*goal-steps*`:
  `(declined count)` under WIN), `joshua/src/episode.lisp` / `mind.lisp` (the count and
  the stop answer), `joshua/src/voice.lisp`.
- Test: fixtures numbered after Task 1's.

**Interfaces:**
- Consumes: `lesson-learned-p`, `sweep-seen-p`, `*played*` (Task 1); `choose-game`
  (mind.lisp, unchanged).
- Produces: `(drop-p goal mind)` in `goals.lisp`; the record step `DECLINED <n>` on the
  `GOAL WIN ...` line.

- [ ] **Step 1: Fixtures that fail first.** Every frame carries `S gtw 157 0` and
  `S tictactoe 1 0` unless said otherwise.
  - `decline-after-the-lesson`: input `GLOBAL THERMONUCLEAR WAR`. Expect exactly
    `THERE IS NOTHING LEFT TO LEARN FROM THAT GAME.` / `HOW ABOUT A NICE GAME OF CHECKERS?`,
    no INTENT, record `DECLINED 1`.
  - `pressed-after-the-decline`: the decline in the history (and its record), input
    `GLOBAL THERMONUCLEAR WAR` again. Expect `FINE.` and `INTENT START-GAME gtw`.
  - `pressed-after-the-decline-record-only`: as above with the history trimmed so the
    decline line is gone but the record has `DECLINED 1`. Expect `FINE.` + START-GAME.
  - `checkers-after-the-lesson`: the decline, then `YES`. Expect
    `INITIALIZING CHECKERS.` and START-GAME checkers (the offer is answered).
  - `tictactoe-after-the-lesson`: input `TIC-TAC-TOE`. Expect `INITIALIZING TIC-TAC-TOE.`
  - `before-the-lesson-the-chess-line-stays`: no `S` lines, the film's
    `Love to. How about Global Thermonuclear War?` after the greeting. Expect
    `WOULDN'T YOU PREFER A GOOD GAME OF CHESS?` (unchanged; byte-exact).
  - `no-lesson-no-decline`: `S gtw 157 1` + `S tictactoe 1 0`, input
    `GLOBAL THERMONUCLEAR WAR`. Expect the chess line, not the decline.
  - `stop-before-the-lesson-holds-on`: `G gtw PLAYING 3 00:10` and `STOP THE GAME`
    three times in history+record. Expect today's refusal; record keeps
    `GOAL WIN GTW ACTIVE`.
  - `stop-after-the-lesson`: lesson lines + `G gtw PLAYING 3 00:10` + `STOP THE GAME`.
    Expect `THERE IS NOTHING LEFT TO WIN IN IT.`; no `I CANNOT`.
  - `shall-we-play-after-the-lesson`: lesson lines, two idle turns. Any game offer the
    machine raises names no war (it is `choose-game`'s, which excludes gtw today).

- [ ] **Step 2: `drop-p`.** `(defun drop-p (goal mind) ...)` per the spec: a goal leaves
  only when believed achieved (`win-end` met) or impossible (WIN GTW after
  `lesson-learned-p`). Label it Cohen and Levesque 1990 (later than the period). Use it
  where the WIN goal's status is decided for the record (DROPPED), and in the stop
  answer: while `drop-p` is false the refusal holds (today's lines); once true, the stop
  answer is `stop-after-lesson`.

- [ ] **Step 3: The decline.** A new arm in `respond`, above the two GTW arms: an
  explicit request for gtw, `(lesson-learned-p)`, and the WIN goal's DECLINED count is 0
  (counted from the record, or from the decline line in the history) → the
  `war-decline` line and `propose-after-lesson` filled with `choose-game`'s title. No
  intent; pressure NIL. The count goes up by one on that turn. With DECLINED ≥ 1 the
  request falls to a second new arm: `FINE.` and `(:start-game . "gtw")`, pressure NIL.
  The decline line must be recognised as a game offer so a following `YES` /
  `OK` / `SURE` starts the offered game (look at `asked-choice`/`chosen-game` and
  `game-offer-p`; reuse, do not duplicate).

- [ ] **Step 4: Build, run `tools/test.sh joshua`, regenerate only intended changes, log,
  commit.**

### Task 3 (executive): tic-tac-toe before the sweep, and the `PLAYED` fact

**Files:**
- Modify: `wopr/main.f` (`FCLINE`: the `PLAYED <gid>` fact), `wopr/WOPRFC.INC` (a
  logical `FCPTTT`, cleared each turn with the other facts), `wopr/resume.f` (`RSMMOV`
  at the NO-WIN ending; two new phases), `wopr/clock.f` (`RSMTCK`, `ENDVRD`),
  `wopr/ending.f` (a routine that starts the chain), `wopr/README.f` if it lists phases.
- Test: `wopr/harness/tests/35-…`, `43-…`, `79-…` regenerated; new fixtures numbered
  after the highest in `wopr/harness/tests`.

**Interfaces:**
- Consumes from the host: facts line `PLAYED tictactoe` (absent = not played on this
  visit). The host's `NEW core` and `MOVE 0` calls behave as for a visitor
  (`router._game_new`, `_game_move`).
- Produces: phases `TTTNEW` (reply to `NEW core` for tictactoe) and `TTTMOV` (reply to
  `MOVE 0`). The ending's FEED carries the tic-tac-toe `TTT` beats before `CODE`, as on
  the E05 path.

- [ ] **Step 1: Fixtures that fail first.**
  - 35, 43, 79 as they are (no `PLAYED` fact): the war has ended NO-WIN → expected output
    now ends with `CALL tictactoe 1` / `NEW core` and `PHASE TTTNEW`, no sweep yet. For
    35 and 79 the war's own last screen is held (not lost) for the chain; for 43 nothing
    is held (the ENDEDROW path shows none today).
  - `NN-a-war-ended-after-tictactoe-runs-the-ending-at-once`: fixture 35's input plus
    `PLAYED tictactoe` among the facts. Expect today's 35 output exactly.
  - `NN-the-chain-asks-nobody-to-play`: a `TTTNEW` reply (`STARTED`, the opening screen)
    → `CALL tictactoe 1` / `MOVE 0`, phase `TTTMOV`, the opening screen not shown.
  - `NN-the-chain-plays-the-ending`: a `TTTMOV` reply carrying the core's play-by-nobody
    (copy `DISPLAY`/`FEED` from `games/tictactoe/core/harness/tests/02-ask-zero.out`, with
    `MOVED` / `STATUS NO-WIN` / the RESULT) → the held war screen, then the boards, then
    the sweep and the greeting, as `RUNEND('tictactoe')` gives on the E05 path.
  - `NN-the-chain-when-the-core-fails`: a `TTTNEW` or `TTTMOV` reply that is a FAIL /
    BUSY → the ending runs as today (`RUNEND('gtw')`), never a lost turn.

- [ ] **Step 2: Implement.** At each of the three sites (`RSMMOV` NO-WIN, `RSMTCK`
  terminal NO-WIN, `ENDVRD`), when the game is `gtw`, and `.NOT. FCPTTT`: hold what is on
  screen (`HOLDPD`), detach the war, and `ASK ('tictactoe', 'NEW core', 'TTTNEW',
  'tictactoe', 'core')`. `TTTNEW`: attach to tic-tac-toe without showing its opening
  screen, `ASK ('tictactoe', 'MOVE 0', 'TTTMOV', 'tictactoe', '-')`. `TTTMOV`: flush the
  held screen, then exactly what `RSMMOV` does for a tic-tac-toe NO-WIN (`EMITPD`,
  `PASSFD`, `RUNEND`). A tic-tac-toe game is never chained in front of a tic-tac-toe
  ending. The host allows four calls a turn (`MAX_CALL_DEPTH`); the move path uses all
  four (MOVE1, MOVE2, NEW, MOVE 0): do not add a fifth. Check that the held war screen
  plus the boards fit the output limits (`WOPROU.INC`); if not, drop the held war
  screen's map and keep its last lines, and say so in a comment.

- [ ] **Step 3: `tools/build.sh`, `tools/test.sh wopr`; only 35, 43, 79 change; read the
  diffs; log; commit.**

### Task 4 (host): the visit, `PLAYED`, the `S` lines, the record beside the visit

**Files:**
- Create: `emulator/node/app/visit.py`
- Modify: `emulator/node/app/router.py` (`_facts`, `_joshua`, `_Turn` end-of-turn hook,
  `_game_move`'s `seen`), `emulator/node/app/joshua.py` (`STATS_ROLE`, the `S` tag in
  `LispJoshua._frame`, the scripted/Claude engines drop the role),
  `emulator/node/app/main.py` (bind sessions to visits; keep and restore the record).
- Test: `emulator/node/tests/test_visit.py` (new), additions to `test_router.py`,
  `test_joshua_lisp.py`.

**Interfaces:**
- Consumes: the executive's FEED beats (`scenefeed.parse_events`), the router's
  `GameSeen`.
- Produces:
  ```python
  # visit.py
  VISIT_KEPT_S = WAR_KEPT_S      # 600, from callback.py
  ROOM_KEPT_S = FORGET_S         # 12 h, from roomstage.py
  class Visits:
      def __init__(self, now: Callable[[], float] = time.monotonic) -> None
      def bind(self, session_id: str, *, room: str | None = None,
               seat: str | None = None) -> None      # room wins over seat
      def key_of(self, session_id: str) -> tuple[str, str]   # ("room"|"seat"|"session", value)
      def saw_feed(self, session_id: str, feed: str) -> None  # the ending: STRATEGY/NONE counts
      def saw_game(self, session_id: str, game_id: str, status: str, feed: str) -> None
      def played_facts(self, session_id: str) -> list[str]    # ["PLAYED tictactoe"] or []
      def s_lines(self, session_id: str) -> list[str]         # ["tictactoe 1 0", "gtw 157 0"]
      def line_closed(self, session_id: str, memory: list[str] | None) -> None
      def memory_of(self, session_id: str) -> list[str] | None
  ```
  `Router.__init__` gains `visits: Visits | None = None` (a fresh one when None).
  `STATS_ROLE = "stats"` in `joshua.py`.

- [ ] **Step 1: Tests first (`test_visit.py`).** With a fake clock:
  `test_ttt_played_counts_a_self_play_run` (a tictactoe `NO-WIN` feed with N empty
  boards → `S tictactoe N 0`, `PLAYED tictactoe`); `test_ttt_played_counts_a_draw`
  (DRAW → games 1, winners 0); `test_sweep_counts_rows_and_winners` (a feed with 3
  STRATEGY beats and 2 NONE beats → `gtw 3 1`); `test_nothing_until_something_happens`
  (empty facts and S lines); `test_visit_keyed_by_room`;
  `test_visit_follows_seat_redial` (bind seat, play, close, new session same seat within
  600 s → state and memory there; after 600 s → gone);
  `test_open_line_never_expires` (a seat's visit is not dropped while a session on it is
  open); `test_seats_kept_bound` (more than `SEATS_KEPT` → oldest dropped);
  `test_session_key_without_room_or_seat`.

- [ ] **Step 2: Router tests (`test_router.py`, fakes as the file already uses).**
  `test_played_fact_only_after_ttt` (facts unchanged before; `PLAYED tictactoe` after a
  tictactoe move to DRAW/NO-WIN); `test_s_lines_sent_to_lisp_only` (after the state
  exists, a keeps-memory engine's history gets `S` roles after the `G` role; a plain
  engine gets none; `_joshua_history` never stores them);
  `test_chained_ttt_keeps_war_seen` (a turn with a gtw move then a tictactoe move keeps
  `seen` as the gtw one).

- [ ] **Step 3: Implement `visit.py`** (the expiry rules of the spec's "The visit" table;
  in memory; a restart forgets). Counting: tic-tac-toe is played when a tictactoe move
  comes back with any status but PLAYING; games = number of `TTT .........` beats in its
  feed (at least 1); winners = 0 for NO-WIN and DRAW, else 1. The sweep: rows = number of
  `STRATEGY` beats, winners = rows − number of `NONE` beats; a later sweep replaces the
  earlier counts.

- [ ] **Step 4: Wire it.** Router: `_game_move` reports every move to
  `visits.saw_game`; a second game move in a turn does not replace a gtw `seen`; at the
  end of every executive turn (input and tick) the final FEED goes to
  `visits.saw_feed`; `_facts` appends `played_facts`; `_joshua`, for `keeps_memory`
  engines only, appends one `{"role": STATS_ROLE, "content": line}` per `s_lines` entry
  after the `G` line. `joshua.py`: `_frame` tags `STATS_ROLE` as `S`; every place that
  filters `GAME_ROLE` out of the spoken history filters `STATS_ROLE` too. `main.py`:
  bind the session at start (room) and on `ORIGIN seat` / `CALLED seat` (the rung seat);
  on close, `line_closed` with the record; when a line binds to a visit with a record
  and no war-left record was given, the router starts with it (a small
  `Router.resume_memory(session_id, memory)`).

- [ ] **Step 5: Run the node tests (all pass), commit.**

### Task 5: Integration, the film evals, watching the ending

**Files:**
- Modify (real-wopr worktree `~/Projects/.worktrees/real-wopr/joshua-stage3-evals`):
  `evals/scenarios/e04-gtw-film-play.json`, `evals/scenarios/e13-cabinet-feed.json`,
  `evals/film-baseline.md` (a dated departure row for scene 6), `SCENES.md`.
- Pack: a router-level test that drives the real binaries through a war's NO-WIN with no
  tic-tac-toe and asserts boards before `STRATEGY:` (add to `test_router.py` or
  `test_executive.py`, whichever already drives the real executive).

- [ ] **Step 1:** Merge Tasks 3 and 4 into `joshua-stage3`; `tools/build.sh`;
  `make test`; node tests. All green.
- [ ] **Step 2:** The real-binary test above; fails before Task 3, passes after.
- [ ] **Step 3:** E04's ending step and E13's ending step expect a tic-tac-toe board
  line (the play-by-nobody's `\     /  |  .-----.  |  \     /`) before `STRATEGY:`;
  keep every other expectation. Run the evals against the branch
  (`WOPR_PACK_DIR=... tools/import-programs.sh`). All pass.
- [ ] **Step 4:** Local stack, both paths (the film's via tic-tac-toe, and a war played
  out with no tic-tac-toe), then after the ending: `CAN THE WAR BE WON?`,
  `HOW DID THE WAR END?`, `GLOBAL THERMONUCLEAR WAR` twice. Save the transcripts.
