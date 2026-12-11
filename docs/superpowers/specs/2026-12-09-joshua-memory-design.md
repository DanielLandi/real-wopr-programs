# Joshua keeps a record of the call

Design, 2026-12-09. Decided with the owner in conversation; answers issue #266 items 1-4.
Items 5-7 of #266 are decided separately and listed at the end.

## Why

In the film the machine is stubborn. It goes on with Global Thermonuclear War after the
person at the terminal wants it to stop; it treats real resources (missiles, telephone
lines) as moves like any other; it rings David back unasked; it is already looking for
Falken. All of that reads as a program pursuing goals it holds onto, not one reacting to
the last thing typed.

The Lisp dialogue processor (`joshua/src/`) already has the pieces: a goal tree
(`goals.lisp`: WIN, then UNDERSTAND, then REACH-FALKEN, with plans under them), a belief
about the caller (`caller.lisp`: evidence in decibans, sorted into BELIEVED, UNSURE,
STRANGER, UNKNOWN) and a ledger of games begun and how they ended (`episode.lisp`). But
the program is stateless: every turn it rebuilds all of it from the history the host sends,
and the host keeps only the last 20 lines (`emulator/node/app/router.py`,
`del history[:-20]`). So the machine's stubbornness scrolls away. In one long call
`WHO AM I` goes from `I MAKE IT 25 TO 1 THAT YOU ARE PROFESSOR FALKEN.` to `I DO NOT KNOW.`
with nothing new said, because the back-door greeting is no longer the first visible line.

The fix the owner chose: the machine keeps an explicit record of what it wants and what it
believes, carries it from turn to turn, and acts from it.

## Goals

1. **A record, owned by the Lisp.** Each reply carries the machine's record of the call;
   the host stores it without reading it and sends it back with the next turn.
2. **Persistent goals.** Each goal has a status and the step it has reached. WIN is
   stubborn: a request to stop is recorded (and may change how the machine answers) but
   never satisfies or removes WIN. The only thing that ends WIN is the film's ending, when
   the machine learns futility from tic-tac-toe and the war sweep (`A STRANGE GAME.`).
   REACH-FALKEN persists the same way: what the machine has asked, and been told, about
   Falken stays asked and told.
3. **A record of the caller.** The standing and its evidence (so belief no longer drifts
   with the history window), the name the caller gave, if any, and a short list of simple
   things the caller said about themselves (I AM ..., MY NAME IS ..., I LIVE IN ..., I WANT
   ...).
4. **The call-back grows out of it.** When the caller hangs up on a war and the machine
   rings back, what it says on that call comes from the record: WIN is still active, the
   game is still running, and what it still wants of the caller.
5. **#266 item 1, musings.** The Markov musing (`markov-musing`, `engine.lisp`) stays
   second-order and gets a bigger corpus, so that it has enough overlapping word pairs to
   make new lines that read as grammatical. A musing is used only when the chain reaches a
   real sentence end; a chain stopped by its length cap is dropped, never closed with a
   period where it stopped.
6. **#266 item 2, whole words.** Game titles, play words and topic triggers match whole
   words (a multi-word title as a run of words), not substrings: `THE BRIDGE DISPLAY IS
   BROKEN` must not start bridge, `THE CHESSBOARD OUTLETS` must not start chess,
   `FALKEN MISSED HIS DEADLINE` must not send the pension record.
7. **#266 item 3, wrap.** A line longer than the 60-column teletype limit wraps at a word
   boundary onto the next line instead of being cut. The reply's line limit (`+max-lines+`,
   4) still holds.

## Non-goals

- **Memory across visits.** The record lives for one visit (owner's decision). A returning
  visitor starts fresh. No database, no visitor identity.
- **The Claude engine.** Only the Lisp engine reads and writes the record. The Claude
  engine and the scripted engine are unchanged.
- **The film's exchanges.** The `cond` of film beats in `engine.lisp` runs ahead of the
  mind and is not the mind's to change. Every film line comes out byte-identical.
- **New dialable systems, operator features, or anything a first-time visitor would need to
  learn.**

## Anti-goals (failure even if it works)

- Any film line changes, or a film eval goes red.
- The host interprets the record. If Python has to understand Joshua's goals, part of
  Joshua's mind has moved into the modern harness. The host stores and returns it, nothing
  else.
- A forged or damaged record can crash the processor, or make it say something it could
  not have said from an honest record.
- The processor stops being deterministic: the same frame (history, record, input) must
  give the same reply.
- New lines in the corpus that sound like a modern assistant. They are the machine's
  databank, in its voice: upper case, flat, declarative, at most 58 characters each (the
  existing rule in `corpus.lisp`).

## Constraints

- **Language.** Common Lisp, kept to the 1984 language as today, with the three exceptions
  the README already names (DEFPACKAGE, HANDLER-CASE, SBCL's exit and argument list). The
  owner allows data structures and design patterns invented later (a goal stack,
  belief-desire-intention, structs), as long as they are written in this Lisp. Label what
  is later than 1983 in comments, as `goals.lisp` already does.
- **Wire.** JOSHUA/1 stays line-oriented and period-shaped. The request may carry a
  `MEMORY <n>` block of n lines; the response may carry one before `END`. A request with no
  block is an ordinary turn and behaves as today (the record is rebuilt from the history,
  exactly as now). The host's parser (`LispJoshua` in `emulator/node/app/joshua.py`)
  already ignores trailer lines it does not know.
- **Bounds.** The record has a fixed size limit (lines and characters per line). A record
  that is too big, or does not parse, is ignored whole, and the processor falls back to the
  history, as for a turn with no record. The reader must not crash on any input.
- **Tests.** The golden fixtures (`joshua/harness/tests`, 356 today) compare byte for byte.
  Fixtures change only where a decision above changes a reply, and every changed reply is
  read before it is accepted. The film evals in `real-wopr` must stay green.
- **Teletype.** Upper case; at most 60 columns a line; at most 4 lines a reply.

## Approaches

| | Approach | Trade-off | |
| --- | --- | --- | --- |
| A | **Joshua writes his record into each reply; the host hands it back** (a `MEMORY` block in JOSHUA/1, stored opaque in the visitor's session) | The Lisp owns the whole mind; the host change is small; deterministic and testable with fixtures that carry a block. Needs a small wire extension and a parser for the block | **Chosen** |
| B | The host extracts the facts and sends a summary | Puts part of Joshua's mind in Python, against the project's split | Rejected |
| C | Send the whole visit's history instead of 20 lines, keep rebuilding each turn | Smallest change, fixes the drift, but there is no explicit goal state: stubbornness and progress stay re-derived; frames grow with the call | Rejected |

## What the owner decided

- The goals in the record are **the machine's own** (WIN, UNDERSTAND, REACH-FALKEN), with
  WIN stubborn and REACH-FALKEN persistent, as in the film. The caller's facts (name, simple
  statements) are recorded too.
- Memory lasts **one visit**.
- Approach **A**.
- **The caller's name and statements are evidence, never repeated.** A name other than
  Falken's counts against the caller being Falken, as a denial does today, so the standing
  and the WHO AM I odds move (for example `I MAKE IT 4 TO 1 YOU ARE NOT FALKEN.`). The
  machine never says the caller's words back: in the film it calls David Professor Falken
  throughout, and anything it repeats a visitor could make it say. The statements are kept
  for the machine's reasoning only.
- #266: item 1 order-2 with a bigger corpus, written from the situations Joshua faces
  (being asked to stop, being doubted, being asked who he is, waiting for a move, being
  asked about Falken); item 2 whole words; item 3 wrap; item 4 is this record.

## My calls (the owner can overrule)

- **The record's shape on the wire** is a few keyed lines, for example:

  ```
  MEMORY 6
  GOAL WIN GTW ACTIVE STOP-ASKED 2
  GOAL UNDERSTAND GAME WAITING
  GOAL REACH FALKEN ACTIVE ASKED 1
  CALLER BELIEVED 10 NAME DAVID
  EVIDENCE BACK-DOOR HAD-ANSWER
  SAID I AM IN SEATTLE
  ```

  A goal is written verb, then object, then status (owner, 2026-12-10), so a goal with
  another object needs no new kind of line. The exact keys are the builder's, within the
  bounds above. In the Lisp it is a struct (or
  a list-typed `defstruct`) read from and printed to these lines.
- **The record and the history.** The record carries what the machine wants and believes;
  the history still carries the words (the film beats key on the machine's last line, and
  repetition checks read what was said). When both are present, the record wins for goals,
  evidence, standing and ledger; the present turn is folded in on top, as today.
- **The call-back.** The call-back is a new session on the seat that hung up
  (`emulator/node/app/callback.py`, `WarsLeft`). The record goes with the war: when a war is
  left, the session's record is kept beside it, and the call-back session starts with it.
  The machine's lines on that call are our wording (the film-line ceiling is not moved);
  they come from the record's goals.
- **What counts as a simple statement** is what the existing reader (`reader.lisp`) can
  already parse as a claim about the caller, plus I AM / MY NAME IS / I LIVE IN / I WANT
  patterns. At most 8, oldest dropped. A name (owner, 2026-12-10) follows MY NAME IS, THIS
  IS, CALL ME or I AM, is one word that ends the input, and is a word Joshua does not know
  (not in its lexicon or databank), not a title, number or feeling word, and not a word of a
  game's title. No list of names, the film's or anyone's. Falken's name is his claim.
- **The corpus.** `*knowledge*` is both the Markov corpus and the retrieval databank
  (`$SNIPPET`, TF-IDF), so adding lines to it would shift replies to unrelated inputs. The
  new lines go into a separate musing corpus that only the Markov chain learns from (with
  `*knowledge*`); retrieval does not see them. They are written by thinking through the
  situations above, each in the machine's voice, at most 58 characters.
- **How the Lisp learns the war is over.** The executive plays the ending, and its lines
  never reach Joshua's history; today the host sends the `G` line only when a war is
  "behind" the line (the call-back or a redial). The host will also send the `G` line for
  the session's own war, so the record's WIN goal follows the real game on the visitor's own
  line: when the game is played out with no winner (`NO-WIN`, the ending sweep), WIN for it
  is `DROPPED`, found impossible rather than met (owner, 2026-12-10); only a game that ends
  with a winner meets it. The machine never claims a finished game is still on. This is the host reporting the game, which it already
  does; it does not read the record.
- **The call-back opens as the film's does.** The executive's `GREETINGS PROFESSOR
  FALKEN.` stays the first line; the record shapes the machine's answers once the person
  who picks up types. No turn without typed input is added to JOSHUA/1.
- **A redial is the same visit.** The host already treats the call-back and a seat dialling
  in again alike for the war (`WarsLeft`, `playing_behind`). The record is stored beside
  the war under the seat handle, and both start with it.
- **Checking the musings.** Musings are deterministic and enumerable. The builder lists
  every musing the new corpus can produce and reads the list; none may be broken English.
  The count that are new (not a copy of one corpus sentence) is reported.
- **Whole words** are matched on the tokenized input. Where the Python host mirrors a Lisp
  test (`refuses_game` in `joshua.py` mirrors `game-refusal-p`), the mirror moves with it.

## How it is checked

- `make test` in the pack: every fixture passes; each changed fixture is listed with the
  decision that changed it, and its new reply was read.
- New fixtures, each shown to fail before its change and pass after:
  - a long call: the greeting has scrolled out of the history, the record carries the back
    door, and `WHO AM I` still answers 25 TO 1;
  - a stop request during a war: WIN stays ACTIVE in the record, STOP-ASKED counts, and the
    reply says the game is not over;
  - a name other than Falken's, given early, still weighs on WHO AM I 25 turns later, and
    the name itself never appears in a reply;
  - a forged, oversized and a malformed record: each ignored, reply as with no record;
  - the three whole-word cases above;
  - the long title that used to be cut, now wrapped.
- Old against new over mutated frames (the earlier pre-reviews' method): with no `MEMORY`
  block, replies differ only where items 1-3 changed them.
- The film evals in `real-wopr` (`evals/run_evals.py`, scripted and Lisp) stay green.
- Dialled on a local stack: a long call, a stop request, a hang-up and the call-back.

## Left to the builder

- The record's exact keys and limits, and the struct that holds it.
- Where in the turn (`mind.lisp`) the record is read, merged and written.
- How the stop request changes the reply, in the machine's voice.
- The new corpus lines, and the musing's new length cap.
- Splitting the work into commits and PRs (suggested: whole words and wrap first, as they
  change fewest replies; then the record; then the musings and corpus).

## #266 items 5-7 (owner, 2026-12-09)

- **5.** A strict reader with a size cap: malformed headers and counts (`JOSHUA/1 CHATTER`,
  `HISTORY0`, `HISTORY -5`) are refused, and the request has a size limit. The `MEMORY`
  block's reader is built the same way.
- **6.** Delete what nothing reaches: `reflect` and `*reflections*`, and the 24 template
  frames (with their `*topic-preferences*`) that `*direct-reply-topics*` always answers
  first. No reply changes.
- **7.** The three mechanical idiom changes only: flag-and-loop searches to
  `some`/`find-if`/`member`, `cond`-on-`eq` to `case`, positional-list records to
  `(defstruct (x (:type list)))`. The record's struct follows the same style. Words stay
  strings (no rewrite to symbols). No reply changes.

Order: 5-7 change no replies, so they go first, then whole words and wrap, then the record,
then the musings.
