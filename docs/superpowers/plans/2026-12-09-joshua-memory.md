# Joshua memory and #266 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Joshua keeps a record of the call (goals, caller standing, evidence, game ledger, the caller's name and statements as evidence) across turns of one visit, and #266 items 1-3 and 5-7 are done.

**Architecture:** The Lisp processor prints a `MEMORY <n>` block in each JOSHUA/1 reply and reads it from the next request; the Python host stores it opaque per session (and beside a war left behind) and returns it. Everything about what the record means lives in `joshua/src/`.

**Tech Stack:** Common Lisp (SBCL, 1984 language plus DEFPACKAGE, HANDLER-CASE, SBCL exit/args), Python 3.11 host (`emulator/node/app`), golden fixtures (`joshua/harness/tests/*.in|.out`), pytest.

**Spec:** `docs/superpowers/specs/2026-12-09-joshua-memory-design.md` (read it first, whole).

## Global Constraints

- Every film line byte-identical; the real-wopr film evals stay green (`WOPR_PACK_DIR=<this worktree> tools/import-programs.sh` in `~/Projects/real-wopr`, then `.venv/bin/python evals/run_evals.py`).
- Replies: upper case, at most 60 columns a line (`+max-line+`), at most 4 lines (`+max-lines+`).
- Deterministic: same frame (history, record, input) gives the same reply.
- The host never interprets the record. It stores, copies and returns the block.
- A record that is too big or does not parse is ignored whole; reply as with no record; never a crash.
- The caller's name and statements are evidence only; no reply ever contains the caller's own words from a `SAID` or `NAME` entry.
- New corpus lines: the machine's voice, upper case, at most 58 characters, in a musing-only corpus that retrieval does not see.
- Labels: anything later than 1983 is labeled in a comment, as `goals.lisp` does.
- Always run `tools/build.sh` before trusting a test result. `make test` must pass at the end of every task.
- Fixtures change only where a task says so; every changed `.out` is read, and listed in the PR body with the task that changed it.
- Commits end with the two trailer lines in Task 0. Never merge, never mark ready, never deploy. No `rm` (move aside). No `git add -A`.

## Review Focus

1. A record printed by this binary, read back with a key it does not know (a future key) or missing a key: ignore unknown lines, default missing ones. Test in Task 6.
2. A caller who gives another name and later types `I AM FALKEN`: both are evidence; the standing comes from the sum, as today. Test in Task 7.
3. A stop request when no war is running: no STOP-ASKED, no "game is not over" line. Test in Task 7.
4. A multi-word title typed in part (`GLOBAL THERMONUCLEAR`) or with punctuation (`CHESS.`, `CHESS?`): whole-word match on tokens, punctuation stripped as the tokenizer does. Test in Task 4.
5. A reply whose wrapped lines would exceed 4: wrap first, then keep the first 4 lines, ending on a whole word. Test in Task 5.

---

### Task 0: Setup

- [ ] Work in `~/Projects/.worktrees/real-wopr-programs/joshua-memory` (branch `joshua-memory`, already holds the spec and this plan). `git fetch && git rebase origin/main`.
- [ ] `tools/build.sh && make test` — expect all passing (616 golden). Record the count.
- [ ] Commit trailer for every commit:
  ```
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  Claude-Session: https://claude.ai/code/session_015pB73RwQr5DE1TaYro13n3
  ```
- [ ] PRs: four stacked drafts, each based on the previous branch: `joshua-266-hygiene` (Tasks 1-3), `joshua-266-words` (4-5), `joshua-memory-record` (6-8), `joshua-266-musings` (9). The spec and plan commits go in the first. Bodies end with `maybe von_rascher will be read these`, a blank line, `🤖 Generated with [Claude Code](https://claude.com/claude-code)`, a blank line, the session URL above. Note in each body that the owner should retarget the next PR to `main` before squash-merging its base with `--delete-branch`.

### Task 1: Strict reader and size cap (#266 item 5)

**Files:** Modify `joshua/src/main.lisp` (frame reading, around lines 57-78), maybe `joshua/src/reader.lisp`. Test: new fixtures in `joshua/harness/tests/`.

- [ ] Write fixtures (names contain `error`, so they must exit non-zero): `NNN-error-header-chatter` (`JOSHUA/1 CHATTER`), `NNN-error-history-no-space` (`HISTORY0`), `NNN-error-history-negative` (`HISTORY -5`), `NNN-error-frame-too-big` (a frame over the cap). `.out` is the protocol error response the program already uses for a bad frame (match its existing error fixtures' shape).
- [ ] Run `tools/test.sh joshua`; expect these to FAIL on the current binary.
- [ ] Implement: accept only `JOSHUA/1 CHAT`; `HISTORY` followed by one space and a non-negative integer; a size cap of 64 KiB per frame and 4,096 characters per line (constants with a comment).
- [ ] `tools/build.sh && make test`: all pass, no existing fixture changed. Commit.

### Task 2: Delete what nothing reaches (#266 item 6)

**Files:** `joshua/src/engine.lisp`, `joshua/src/corpus.lisp`.

- [ ] Delete `reflect` and `*reflections*`, and the 24 template frames and their `*topic-preferences*` entries that `*direct-reply-topics*` always answers first. Before deleting each, prove it unreachable (grep callers; for the frames, show the topic is in `*direct-reply-topics*`). If the `$REFLECT` slot handling in `fill-template` becomes dead, remove it too.
- [ ] `make test`: all pass, no fixture changed. Commit, listing what was removed.

### Task 3: Three mechanical idiom changes (#266 item 7)

**Files:** `joshua/src/*.lisp`.

- [ ] Flag-and-loop searches → `some` / `find-if` / `member` (about 23); `cond` on `eq` against constants → `case` (about 61); positional-list records → `(defstruct (name (:type list)) ...)` with the same field order, so the printed lists are unchanged. Words stay strings.
- [ ] One commit per kind of change; `make test` after each: all pass, no fixture changed.
- [ ] Open draft PR 1 (`joshua-266-hygiene`) with Tasks 1-3 and the spec and plan.

### Task 4: Whole-word matching (#266 item 2)

**Files:** `joshua/src/engine.lisp:322` (`containsp`) and its callers `find-game`, `wants-play-p`, `dossier-request-p`, `affect`; `emulator/node/app/joshua.py` (`refuses_game` and any title-in-text mirror). Tests: fixtures; `emulator/node/tests/test_joshua_seeks.py` or a new pytest beside it.

**Interfaces:** Produces `(word-run-p phrase tokens) -> boolean`: true when PHRASE's tokens occur as consecutive whole tokens in TOKENS. Tokens come from the existing `tokenize`.

- [ ] Fixtures: `NNN-bridge-display-is-not-bridge` (`THE BRIDGE DISPLAY IS BROKEN` does not start bridge), `NNN-chessboard-is-not-chess`, `NNN-deadline-is-not-dead` (`FALKEN MISSED HIS DEADLINE` does not send the pension file), `NNN-part-of-a-title` and `NNN-title-with-punctuation` (Review Focus 4). Confirm each fails on the old binary.
- [ ] Replace substring tests on game titles, play words and topic triggers with `word-run-p`. Keep `containsp` only where the needle is the machine's own text (for example matching its own last line); list those uses in the commit.
- [ ] Mirror in Python wherever `joshua.py` mirrors these tests; pytest for the three issue examples.
- [ ] `tools/build.sh && make test`; for each existing fixture that changed, read the new reply and record why in `~/Documents/real-wopr-overnight/2026-12-10/joshua-fixture-changes.md`. Commit.

### Task 5: Wrap instead of cut (#266 item 3)

**Files:** `joshua/src/engine.lisp:640-673` (`truncate-line`, `fill-template`).

**Interfaces:** Produces `(wrap-line line) -> list of strings`, each at most `+max-line+`, broken at spaces; a single word longer than the limit is split hard.

- [ ] Fixtures: `NNN-long-title-wraps` (`HOW DO YOU PLAY THEATERWIDE BIOTOXIC AND CHEMICAL WARFARE` → the reply continues `CHEMICAL WARFARE.` on the next line, nothing lost) and `NNN-wrap-keeps-four-lines` (Review Focus 5). Fail first.
- [ ] Replace `truncate-line` with `wrap-line` in `fill-template`; apply `+max-lines+` after wrapping.
- [ ] `make test`; read and log changed fixtures. Commit. Open draft PR 2 (`joshua-266-words`) on top of PR 1.

### Task 6: The record: struct, reader, printer

**Files:** Create `joshua/src/record.lisp` (load it after `goals.lisp`, before `mind.lisp`, in `joshua/harness/build.sh` and wherever the load order is listed); modify `joshua/src/main.lisp` (read the request's `MEMORY <n>` block between the history and `INPUT`; print the block before `END`).

**Interfaces:** Produces:
- `(defstruct (record (:type list)) goals standing weight evidence ledger name-given said)`; `goals` is a list of `(goal status step-plist)`, status one of `active waiting met`.
- `(read-record lines) -> record or nil`: nil on any malformed line, more than 24 lines, or a line over 72 characters. Unknown keys are skipped (Review Focus 1).
- `(print-record record) -> list of strings`: `GOAL <verb> <object> <status> {<key> <value>}` (`GOAL WIN GTW ACTIVE`, `GOAL REACH FALKEN WAITING`; verb and object since 2026-12-10), `CALLER <standing> <weight>`, `EVIDENCE <reason>...`, `LEDGER <game> <result> <asked>`, `NAME-GIVEN T` (a flag, never the name), `SAID <kind>` (the kind of statement only, never its words). At most 24 lines.
- `MEMORY 0` is printed when there is nothing to keep.

- [ ] Fixtures: `NNN-memory-roundtrip` (a request with a record, reply carries the same record when the turn adds nothing), `NNN-memory-unknown-key-ignored`, `NNN-memory-malformed-ignored`, `NNN-memory-oversized-ignored` (each of the last two replies exactly as the same request without the block). Fail first.
- [ ] Implement. All existing fixtures gain a `MEMORY` block in their `.out`: regenerate them, and check with a script that the only difference in every one is the added block (no reply line changed). Note the script's result in the PR.
- [ ] Commit.

### Task 7: The mind reads and writes the record

**Files:** `joshua/src/episode.lisp` (`recall`), `joshua/src/caller.lisp`, `joshua/src/goals.lisp`, `joshua/src/mind.lisp`, `joshua/src/voice.lisp`, `joshua/src/corpus.lisp` (new reply lines only where needed).

- [ ] Fixtures, each failing first:
  - `NNN-long-call-keeps-the-back-door`: history of 20 lines without the greeting, a record with `EVIDENCE BACK-DOOR`, input `WHO AM I` → the 25 TO 1 answer.
  - `NNN-stop-during-war-is-recorded`: a `G` line with a war playing, input `STOP THE GAME` → WIN stays `ACTIVE`, `STOP-ASKED 1` in the record, a reply in the machine's voice that the game is not over.
  - `NNN-stop-without-war` (Review Focus 3): no war → no STOP-ASKED, no such line.
  - `NNN-war-no-winner-drops-win` (was `war-over-meets-win`): a `G ... NO-WIN` line → WIN `DROPPED`, not `MET` (nobody won; owner, 2026-12-10), and no claim the game is on. A war that ends with a winner (`WIN`, `LOSS`) meets it.
  - `NNN-other-name-is-evidence`: `MY NAME IS DAVID` early; 25 turns later (record carries it) `WHO AM I` gives odds against Falken; the reply never contains `DAVID`.
  - `NNN-other-name-then-falken-claim` (Review Focus 2).
- [ ] Implement: `recall` starts from the record when present (goals, evidence, standing, ledger) and folds the history's words on top as today; the present turn is folded in; the new record is printed. A new evidence reason `other-name` weighs like `denied`. WIN is set `MET` only by the game ending (the `G` line's status or the ending sweep), never by a stop request.
- [ ] `make test`; log every changed fixture with its reason. Commit.

### Task 8: The host keeps the record

**Files:** `emulator/node/app/joshua.py` (`LispJoshua._frame`, reply parsing), `emulator/node/app/router.py` (around line 770; a `_joshua_memory: dict[str, list[str]]` beside `_joshua_history`; `playing_behind`), `emulator/node/app/callback.py` (`WarsLeft` keeps the record with the war). Tests: `emulator/node/tests/test_joshua_lisp.py`, `test_callback_war.py`.

- [ ] Tests (pytest), failing first: the frame carries the stored block on the next turn; a reply's block replaces the stored one; a reply without a block keeps the old one; the host sends the `G` line for the session's own war, not only for a war behind; a war left behind keeps the record and the call-back and the redial sessions start with it; the record is dropped when the session ends otherwise.
- [ ] Implement; the host never parses inside the block (store the lines as a list of strings). The call-back still opens with the executive's greeting; nothing about how a call opens changes.
- [ ] `cd emulator/node && ../../.venv/bin/pytest -q` (or the repo's documented test command) and `make test`. Commit. Open draft PR 3 (`joshua-memory-record`) on top of PR 2.

### Task 9: Musings with a bigger corpus (#266 item 1)

**Files:** `joshua/src/corpus.lisp` (new `*musing-corpus*`), `joshua/src/engine.lisp:240-306` (`build-markov`, `markov-musing`).

- [ ] Write 60-120 new lines into `*musing-corpus*`, grouped by situation (asked to stop, doubted, asked who it is, waiting for a move, asked about Falken, a game running, a game ended). Voice: upper case, flat, declarative, at most 58 characters, no modern-assistant phrasing, no film quotations beyond what `corpus.lisp` already holds. Aim for shared word pairs across lines so the chain can cross between sentences.
- [ ] `build-markov` learns from `*knowledge*` and `*musing-corpus*`; retrieval still reads `*knowledge*` only. Raise the hop cap to 12; emit a musing only when the chain reaches `:end`; keep the parrot check.
- [ ] Enumerate every musing the chain can produce (a throwaway script in the scratchpad, not in the repo) and write the list to `~/Documents/real-wopr-overnight/2026-12-10/joshua-musings.txt`. Read all of them. Any broken English: change corpus lines and repeat until none. Report the counts: total, novel (not a copy of one corpus sentence), copies.
- [ ] Fixture `NNN-musing-reaches-a-sentence-end` replacing the `NO WINDOW` case; `make test`; log changed fixtures. Commit. Open draft PR 4 (`joshua-266-musings`) on top of PR 3.

### Task 10: Whole-branch proof

- [ ] Film evals from `~/Projects/real-wopr` against the top branch's worktree (`WOPR_PACK_DIR=...`): green, and every film line identical.
- [ ] Old against new over mutated frames (8,000, without `MEMORY` blocks), as the earlier pre-reviews did: differences only where Tasks 4, 5, 7 and 9 explain them. Put the numbers in PR 4's body.
- [ ] If the local stack can be brought up unattended (`Skill: local-stack` in real-wopr), dial a long call, a stop request, a hang-up and the call-back, and save the transcripts to the overnight folder. If it cannot, log why and skip.
- [ ] Write `~/Documents/real-wopr-overnight/2026-12-10/joshua-memory-report.md`: the four PRs, what each changed, the fixture-change log, the musing counts, anything decided on the way (with the conservative choice taken) and anything skipped.
