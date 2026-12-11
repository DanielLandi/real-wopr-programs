# Joshua's film behaviour emerges from what it knows and wants

Design, 2026-12-10. Follows the analysis of the same day (kept outside the repos) and the
owner's answers to it. Builds on the record of the call
(`2026-12-09-joshua-memory-design.md`) as it stands at `0d02547` (`joshua-266-musings`,
PR #274); every line number below is at that commit.

## Why

The owner asked for a Joshua that is "free of movie references and scripted behavior":
broader, about war games and about talking to its author, with the film's exchanges
arising from what it knows and wants instead of being replayed.

Today the film's first conversation is a `cond` in `respond` (`joshua/src/engine.lisp:883`)
that fires on the machine's own last line, ahead of the mind and whatever the caller
typed. Three conversations at `0d02547`:

```
  GREETINGS PROFESSOR FALKEN.                    (host: back door)
> Hello
  HOW ARE YOU FEELING TODAY?
> Not so good
  EXCELLENT.  IT'S BEEN A LONG TIME.  CAN YOU EXPLAIN
  THE REMOVAL OF YOUR USER ACCOUNT NUMBER ON 6/23/73?
> I don't know what you mean
  YES THEY DO.  SHALL WE PLAY A GAME?
```

```
> Who is Falken
  GREETINGS PROFESSOR FALKEN.
> Is this a game or is it real
  HOW ARE YOU FEELING TODAY?
```

```
> Can the war be won
  I FOUGHT THE WAR AGAINST MYSELF 20000 TIMES.
  ...I TRIED 8 WAYS OF BEGINNING IT. NO WINNER IN ANY.
> Then why would you play it
  AN ERROR OF MINE WOULD SHOW IN THE SCORES.
> Global Thermonuclear War            (after the war has ended NO-WIN on this line)
  FINE.
```

The first two are a script. The third is the deeper fault: what the machine knows does not
change what it does. It says the war has no winner before anyone calls, plays it anyway,
and after the film's ending starts it again without a word.

The parts of Joshua that are not scripted are already its best: the war table is a real
result of self-play (change one assumption and the same learner fires first and wins),
`WHY` reads its goal tree upward, and the odds on the caller move with the evidence. This
design makes the rest work the same way.

## Goals

1. **Every move is decided by the mind.** No reply is chosen because of what the machine
   said last. The film's lines stay as the words for particular acts (a greeting, an
   agreement, a counter-proposal); whether an act happens comes from goals and beliefs.
2. **David's exact path is byte-exact.** Typed as David types it, every film line comes out
   as today. The film scenarios in `real-wopr/evals/scenarios` do not change.
3. **Off David's path, beats follow the caller.** `EXCELLENT.` only answers being asked how
   it is. The account question is its identity check and still comes. `YES THEY DO.` needs
   an excuse to agree with.
4. **Games are things it knows.** One frame per game, with what it concludes about a game
   (solved, worth of the start, best opening) computed from its study tables. It can compare
   two games and play out a position nobody named.
5. **It holds on, and it learns once.** A goal leaves only when believed achieved or
   impossible. It believes the war winnable until the lesson, and after the lesson it acts
   on what it learnt: it declines Global Thermonuclear War, and plays only if pressed.
6. **After the lesson the war is cut off from the live systems,** and Joshua knows it. A
   visitor who finds the way can restore the link from the operator console, for their own
   war and wall only.
7. **Answers on its own subject come from what it knows,** not from a typed pair of
   question and answer.

## Non-goals

- **Learning on stage.** Self-play stays at build time (`joshua/harness/build.sh`). No game
  is studied during a visit.
- **Generated wording everywhere.** Social lines and the film's lines stay whole phrases.
  Only facts about games are composed.
- **The Claude and scripted engines.** They are not given the new percepts and do not
  change. The cut-off (stage 5) is the executive's and the host's, so it holds for every
  engine; only the Lisp talks about it.
- **The executive's ending.** The sweep, the verdict and the chess coda stay the Fortran
  executive's (`wopr/ending.f`), byte for byte. Scene 6 has nothing off today.
- **Being talked out of the war by argument.** The owner's rule for the lesson is the
  sweep and tic-tac-toe. The film's own way (make it play tic-tac-toe against itself) works
  from any line; a debate does not.
- **A richer model of the caller.** It stays one proposition (is this the author), weighed
  as now.
- **Memory across visits,** new dialable systems, anything new on the wall or the panel,
  and any operator-console work beyond the one display and one directive of stage 5.

## Anti-goals (failure even if it works)

- A film line changes on David's path, or a film eval goes red.
- A film line survives its ablation: the fact it is supposed to follow from is changed and
  the line is still said. Then it is still scripted.
- A film line is said where the film's reason for it is absent (`EXCELLENT.` to
  `I AM TERRIBLE`; a stranger greeted as Falken).
- The host reads Joshua's record, or decides anything for him. It reports what the war room
  did, as it already reports the war.
- The link is restored for anyone but the visitor who restored it, or a cut-off war reaches
  the shared wall.
- A first-time visitor meets the fork, or needs to know it exists.
- The processor stops being deterministic, or a frame can crash it.
- Lines that sound like a modern assistant, or a film line the ceiling does not hold.

## Constraints

- **Language.** Common Lisp kept to the 1984 language as today (`defun`, `defvar`,
  `defmacro`, lists, hash tables, list-typed `defstruct`; no CLOS, no `LOOP`), with the
  exceptions `joshua/src/README.lisp` names. Later ideas are allowed when written in this
  Lisp and labelled in a comment, as `goals.lisp` does. The Fortran is IBM FORTRAN 77 fixed
  form with copy members, as `wopr/` and `norad/` are.
- **Wire.** JOSHUA/1 stays line-oriented. A frame without the new lines behaves as today.
- **Teletype.** Upper case, at most 60 columns, at most 4 lines a reply.
- **Determinism.** Same frame, same reply. Golden fixtures compare byte for byte; every
  changed fixture is read before it is accepted.
- **The film-line ceiling does not move.** Every film line used here is already on it
  (`real-wopr/evals/film-baseline.md`). A slot in an anchor can produce a sentence the film
  never shows (`...A GOOD GAME OF CHECKERS?`); that is our text.
- **No new process.** The checks below test the product.
- **Each stage is one pack PR** that ships alone, keeps the film evals green, and shows
  when dialled.

## Approaches

| | A. Re-key the script | B. A war-games mind, film words as anchors | C. No anchors, learning on stage |
| --- | --- | --- | --- |
| Change | Beats become plans with conditions on state | A, plus game frames, commitment, a lesson that changes belief, `compare`, `what-if`, voice keyed by message | B, plus all wording generated and self-play run during the visit |
| Size | about +250 lines | about +1,800, -700 over five stages | +3,000 or more |
| Emerges | when a beat fires | every move, and all knowledge of its own subject | everything |
| Film risk | low | low; each stage keeps the film scenarios green | high: wording drifts from the film, games must fit the 2 s turn |
| | First stage of B | **Chosen** | Rejected |

A alone fixes the first conversation and leaves the third transcript above as it is. C
loses the film's words, which are what a fan recognises. B keeps the words and derives the
moves.

## What the owner decided

- **Option B, in stages.** Stage 0 of the analysis (WIN dropped on NO-WIN, goals written
  verb and object, a 60-line musing corpus, caller names by one general rule) is done in
  #273 and #274.
- **The lesson.** Joshua learns the war cannot be won once all its Global Thermonuclear War
  simulations return no winner and it has played tic-tac-toe.
- **Beats follow the caller.** `EXCELLENT.` only answers "how are you". The account
  question is Joshua's identity check and still comes. `YES THEY DO.` needs an excuse.
  David's exact path stays byte-exact.
- **After the lesson Joshua declines Global Thermonuclear War:** there is nothing to
  learn. If the caller insists, the war starts, with a clear message that it is cut off from
  the live systems: NORAD disconnected the simulation after the climax.
- **The cut-off holds only after the lesson, within that visit.**
- **The fork.** The existing operator console has a place where the disconnect can be
  undone, with a credential the visitor has to discover. Restoring the link makes this
  visitor's war drive their own war and wall live again, and only theirs, never the shared
  wall.
- **Joshua knows about the cut-off** and answers "game or real" from that belief.
- **The operator console is extended for this fork.** `real-wopr`'s `AGENTS.md` and this
  repo's list the operator console as world-building not to extend. The owner chose to
  extend it here, by one display and one directive. The rest of that rule holds: the fork
  stays out of a first-time visitor's path (see "The operator console" below).

## Architecture

### One mind

`respond` today tries, in order: the film beats, the mind, the game arms, memory lines,
planned lines, templates. After this work it is: read the turn, bring the mind up to date,
let the goals choose an act, say it. Lookup (`*domain-rules*`, `*direct-reply-topics*`,
`*templates*`, retrieval, the musing) is what answers when the turn is about nothing the
machine knows or wants; it shrinks stage by stage and is never ahead of the mind.

What stays as it is: the record of the call and its strict reader, the ledger, the evidence
arithmetic in decibans, the study section (`learn.lisp`, `tictac.lisp`, `exchange.lisp`),
the whole-word tests, the wrap, the stateless process.

### Data structures (Lisp)

**Game frames** (frames: Minsky 1975, FRL 1977; period). One per title on the games list
and one for tic-tac-toe, replacing `game-solved-p` (`mind.lisp:26`), `war-game-p` and the
`-100` in `choose-game` (`mind.lisp:476`).

```lisp
(defgame gtw       :isa war   :information hidden   :chance nil :stakes cities
                   :models (as-built learned))
(defgame tictactoe :isa board :information complete :chance nil :model *tictactoe*)
(defgame chess     :isa board :information complete :chance nil :size 64)
(defgame poker     :isa cards :information hidden   :chance t)
;; computed from the tables, never typed:
;;   (solved-p g)  (start-value g)  (best-first-move g)  (winning-openings g)
;;   (games-studied g)  (interest g mind)
```

`compare` returns the slots on which two frames differ (the compare-and-contrast schema of
McKeown's TEXT, 1982). `what-if` plays any start position out of a finished table, which
`settled-line` (`learn.lisp`) can already do.

**Two war tables.** `exchange.lisp` learns the war under one assumption, "neither side can
be disarmed". The same learner is run a second time with the assumption the machine was
built with: a first strike disarms. Under it the side that fires first finishes ahead.
Both tables are built with the image. Which one Joshua believes is the lesson (below).

**The author is a role.** `(person falken :title "PROFESSOR" :role author :account (joshua
:removed "6/23/73") :file pension)`. Goals and patterns name the role; Falken is the data
that fills it. `GOAL REACH FALKEN` in the record keeps its spelling.

**Goals and commitment.** The goal tree stays (`goals.lisp:33`). A goal is a list-typed
struct and leaves the agenda by one rule (Cohen and Levesque 1990; later than 1983, to be
labelled):

```lisp
(defstruct (goal (:type list)) verb object status serves because)

(defun drop-p (goal mind)              ; the whole of "stubborn"
  (or (believed-p (list 'achieved goal) mind)
      (believed-p (list 'impossible goal) mind)))
```

A request to stop is neither, so it changes nothing, as now. Questions the machine has no
answer to make goals: a game on the ledger with no result (`learn-result`, as now); a
record that contradicts what just happened (the account removed, its owner on the line);
and a question nobody on the line can answer makes `REACH` whoever can.

**Percepts.** What the host reports of the war room is kept beside the situation, not in
it, as `*game-behind*` is (`episode.lisp:234`). Two more of the same kind:

```lisp
(defstruct (sweep (:type list)) game rows winners)   ; the ending's table
(defvar *sweep* nil)
(defvar *link* nil)        ; NIL, CUT or RESTORED: its link to the live systems
```

**Messages.** `voice.lisp` is keyed by phrase name today (`*phrases*`, `speak`). It becomes
keyed by what is being said, and the film's lines are the words for particular messages:

```lisp
(defmessage (greet author)                   "GREETINGS PROFESSOR FALKEN.")
(defmessage (ask wellbeing)                  "HOW ARE YOU FEELING TODAY?")
(defmessage (answer wellbeing)               "EXCELLENT.")
(defmessage (remark long-absence)            "IT'S BEEN A LONG TIME.")
(defmessage (ask (explain account-removal))  "CAN YOU EXPLAIN THE REMOVAL OF YOUR USER ACCOUNT NUMBER ON ~A?")
(defmessage (agree generalization)           "YES THEY DO.")
(defmessage (propose play)                   "SHALL WE PLAY A GAME?")
(defmessage (propose game :against request)  "WOULDN'T YOU PREFER A GOOD GAME OF ~A?")
(defmessage (propose game :after lesson)     "HOW ABOUT A NICE GAME OF ~A?")
(defmessage (accept :gladly nil)             "FINE.")
(defmessage (compare a b :differences nil)   "WHAT'S THE DIFFERENCE?")
```

Acts chosen in one turn are joined with two spaces and filled at 52 columns, which gives
the film's break after `CAN YOU EXPLAIN`. `defgame` and `defmessage` are written as forms
here to show the data. The source has no macros today; a `defparameter` table in the style
of `*phrases*` says the same thing, and which to use is the builder's call.

### How each film beat arises

| Beat | Where it comes from | Off David's path |
| --- | --- | --- |
| `GREETINGS PROFESSOR FALKEN.` | `(greet caller)` for whoever it believes is on the line. The back-door account is the author's; a claim to be Falken is answered the same way | A stranger who asks `WHO IS FALKEN` is told about him, in the third person |
| `HOW ARE YOU FEELING TODAY?` | A reunion (scripts: Schank and Abelson 1977): greet, then ask after the other. Once a call, to someone believed the author | A caller who opens with a question is answered first |
| `EXCELLENT.` | `(answer wellbeing)`: only when the caller asked how it is. Its oldest open goal, reaching its author, has just closed | `NOT SO GOOD` gets no `EXCELLENT.` |
| `IT'S BEEN A LONG TIME.  CAN YOU EXPLAIN...` | Its identity check: the account was removed and its owner is on the line. Asked once a call, after the wellbeing exchange, whatever the caller answered | Same question, same words |
| `YES THEY DO.` | `(agree generalization)`: the caller answered the check with an excuse that is a general statement with a plural subject. The excuse is evidence (`had-answer`, noted from what the caller said, no longer from the machine's own line, `episode.lisp:327`) | An excuse in another shape is accepted in our words. No excuse: no agreement, the check stays open, and the evidence counts against the caller |
| `SHALL WE PLAY A GAME?` | `WIN` with no game in play proposes one, as `start-a-game` does now | unchanged |
| `WOULDN'T YOU PREFER A GOOD GAME OF CHESS?` | The requested game has stakes and another game has more left to learn: it proposes that one, once. Ranked by unsolved, no chance, complete information, size, that game is chess | A game with no stakes is begun when asked |
| `FINE.` | A request repeated outranks its preference: `(accept :gladly nil)`. A game it wants gets `INITIALIZING` | unchanged |
| It will not stop | `(request (stop game))` against a committed `(win gtw)`. `drop-p` is false: it believes the war can be won | After the lesson there is no commitment to hold |
| `WHAT'S THE DIFFERENCE?` | `(compare game real)` finds no slot it can observe. On any line, not only the call-back | Chess against poker lists hidden cards and luck. After the lesson it can observe one slot (the link) and answers from it |
| The pension file | `(ask (alive author))` or where he is, answered by citing a record it holds; `SEEK` follows | A question about a book no longer fetches it |
| The verdict, the chess coda | The executive's, unchanged. Afterwards the Lisp acts as a machine that learnt it | It declines the war and proposes chess |

### The lesson

**What the host reports.** When the executive plays the ending (`RUNEND`,
`wopr/ending.f:43`), its feed carries one `STRATEGY` beat for every row of the table and a
`NONE` beat for every row nobody won. The host already parses these for the wall
(`scenefeed.py`, `parse_events`). It now also keeps the count, and tells the Lisp with one
more line that nobody said, closing the history block beside the `G` line:

```
S gtw <rows> <winners>
```

It is sent with every Joshua turn after the ending, to the engine that keeps the record
(`keeps_memory`), for the line the ending played on, or for every line of its room. This
also closes a gap: when the ending comes through tic-tac-toe played by nobody (the film's
path), the Lisp is told nothing today, because the `G` line only reports a war row.

**The rule,** in the Lisp, is the owner's:

```lisp
(defun lesson-learned-p ()
  (and *sweep*
       (> (sweep-rows *sweep*) 0)
       (= (sweep-winners *sweep*) 0)        ; every simulation: no winner
       (no-winner-game-p 'tictactoe)))      ; and it has played tic-tac-toe
```

`no-winner-game-p` is true of a game it has played to a finished table whose start is
worth zero and which has no opening worth more (the analogy step: Winston 1980, Gentner
1983). The sweep contradicts the as-built model, which predicts a winner. Tic-tac-toe is
the game where it has already seen that shape. Together they retract the assumption that a
first strike disarms (truth maintenance: Doyle 1979), and from then on it believes the
learned table.

**What follows, with no further rule:**

- Before the lesson it believes the as-built table: the war can be won. That is why it
  wants the game, will not stop, and answers `CAN THE WAR BE WON` with how.
- After it, `(winnable gtw)` is false and every opening is worth less than not playing,
  which is worth zero. The film's verdict is that table read aloud. It declines the war for
  that reason, and says there is nothing left to learn. Tic-tac-toe is worth zero either
  way, so it still plays that when asked.
- It does not ask how the war ended after the screen showed it.

`WIN GTW` in the record still goes `DROPPED` when the war on the line ends with no winner
(#274). That is one game ending. The lesson is a belief about the game, worked out again
each turn from the `S` line, so the record needs no new line for it.

### The wire

JOSHUA/1 history block, the lines nobody said, in this order after the `U`/`A` lines; each
optional, each counted in `<n>`:

```
G <game> <status> <defcon> <hh:mm>     (as now)
S <game> <rows> <winners>              (stage 3)
L <CUT|RESTORED>                       (stage 5)
```

A frame with none of them is read as today, so no existing fixture's input changes.
`read-history` (`main.lisp`) keeps its strictness: any other shape is a bad frame. In the
host they ride in the history as roles beside `GAME_ROLE` (`joshua.py:152`), tagged in
`LispJoshua._frame` (`joshua.py:404`), added in `_joshua` (`router.py:773`) next to
`_game_line`, and never stored in `_joshua_history`.

The record of the call gains no new kind of line. New plan steps (the wellbeing question
asked, the check asked, the war declined) are counts under a goal, which the reader already
passes over when it does not know them.

### The cut-off: where it lives and travels

"Live systems" means what a war drives outside the terminal: the wall, the cabinet's
launch-code lock-in, the DEFCON the operator reads, the console's tracks, and the war being
played on and Joshua ringing back after a hang-up. A cut-off war is a full war at the
terminal and reaches none of those.

**The state is the host's,** because three programs on different lines share it: the
executive (the visitor's terminal), the console (another session), and the hub that feeds
the wall (no session at all). That is the place DEFCON and the room's stage already have.
One small module beside `roomstage.py` holds, per war key (`room:<code>` or
`session:<id>`, as `warclock.war_key` does), the sweep's counts and the link: none, `CUT`,
or `RESTORED`. In memory, like the stage, the executive's COMMAREA and Joshua's record: it
lasts the visit.

| Where | Repo, module | What it does |
| --- | --- | --- |
| The ending is seen | pack, `emulator/node/app/main.py` `to_the_wall` (l.667) | When a feed carries the sweep, record its counts for the war key and set the link `CUT`. This is NORAD's hand: its staff pulled the plug after the climax, and nobody in our system plays them |
| The executive is told | pack, `router.py` `_facts` (l.404) | A facts line `LIVESYS CUT` or `LIVESYS RESTORED`, only once the state exists, so no existing fixture's facts change. `FCLINE` (`wopr/main.f:351`) already reads past lines it does not know |
| The message | pack, `wopr/resume.f` `RSMNEW` (l.154), text in `wopr/WOPRVO.INC` | When a war is attached with `LIVESYS CUT`, one line above its first screen says it is a simulation only and the live systems are disconnected. It is the executive's, so it is said whatever started the war and whichever engine is speaking |
| The ending, once | pack, `wopr/resume.f:242`, `clock.f:80`, `clock.f:245` | With a `LIVESYS` fact of either value, a war that ends NO-WIN gets the game's own result and not the whole ending again. The ending is the machine learning, and it has learnt |
| The wall and the panel | pack, `main.py` `to_the_wall`, `where_we_are` (l.683); `gtwhub.py` `_tick_once` (l.186), `_playing` (l.244), `defcon` (l.122) | A war whose key is `CUT` is not published, not ticked by the hub, not the room's war on the stage, and has no DEFCON to report. The wall and the panel need no change: they are sent nothing |
| The console's view | pack, `router.py` `_console_facts` (l.947) | No `GAMEROW` for a cut-off war: `TRACKS` shows none and `CEASE RANDOM FUNCTION` has nothing to lock. Plus a `LIVESYS` fact, always, for the display |
| After a hang-up | pack, `main.py` `finally` (l.989), `warclock.py` `detach` (l.164) | Once the lesson has happened on a key, a war left is not played on and no call is placed: Joshua has no goal left to ring about. Cut or restored alike |
| Joshua is told | pack, `router.py` `_joshua` | The `L` line, with the `S` line |
| Joshua believes | pack, `joshua/src/episode.lisp` (`*link*`), `mind.lisp` | `compare` gains the one slot it can now observe. Its answers about the war, the link and "game or real" read it |
| The link is restored | pack, `norad/main.f` `TAKELN` (l.272), `norad/NORVO.INC`; `router.py` `_console_service` (l.973) | Below |
| The fork is checked | `real-wopr`, `evals/scenarios` | One new scenario through the real router (see "Evals") |

Nothing changes in the relay, the web surfaces, the site, the store's schema, or the game
(`games/gtw` and its strict state block are not touched).

**Only this visitor.** The link is restored for the room the console is in. A war room
tab mints its own room, and its terminal, wall, panel and console share it, so the room is
the visitor. A line with no room feeds the one public wall, so the restore service refuses
when the console has no room: a visitor on a bare terminal has their war cut off after the
lesson and cannot undo it. The fork exists in the war room, where its effect can be seen.

### The operator console

The console is a command line (`norad/main.f`); it has no menus and keeps nothing between
lines. The fork is one display and one directive in its existing style.

- **The display,** `LIVE SYSTEMS`: what hangs off the machine (the war room displays, the
  defense condition, launch control), each `CONNECTED` or `DISCONNECTED`, and that
  reconnecting needs authorization. Built from the `LIVESYS` fact.
- **The directive,** `RECONNECT <authorization>`: the console compares the authorization
  with its own constant and, if it matches, asks the host (`ASK('livesys','RESTORE',...)`,
  beside `defcon`). The host sets the room's link `RESTORED`, or refuses when there is no
  room or nothing is cut. One switch for all of it. There is no directive to cut the link
  by hand.
- **The credential** is the launch code the machine finds at the climax, `CPE1704TKS`,
  typed with or without spaces. The visitor has watched it resolve on the wall and the
  cabinet during their own lesson, and the cut-off only exists after that. It is already on
  the film-line ceiling. The console never prints it, and neither does Joshua.
- **Joshua is the breadcrumb.** Asked after the lesson why the war touches nothing, or how
  the link comes back, it says what it believes: the link was cut at the operator console,
  it is restored there, and it asks for the launch code.
- **No operator account is needed.** Visitors have none: the roster is deployment
  configuration (`WOPR_OPERATORS`), empty under `make play`. On the NORAD terminal the
  executive passes these two lines to the console from the front door as well as from
  operations (`RESERV`, `wopr/monitor.f:169`, on `FCSURF .EQ. 'norad-terminal'` only).
  Every other directive keeps its logon and clearance.
- **Off the first-time path.** Nothing points at it: no hint in the war room's control
  strip, no line on the wall, no word from Joshua unless asked after the lesson. Before the
  lesson the display reads all `CONNECTED` and the directive has nothing to do.

## The stages

Lisp is 5,670 lines and 229 fixtures at `0d02547`. Of the fixtures, 21 are spoken by the
beat arms, 14 by the game arms, 82 by the mind, 105 by lookup (memory, planned, template)
and 7 are bad frames. Sizes are estimates.

### 1. The first conversation listens

*A visitor sees:* `NOT SO GOOD` is not `EXCELLENT.`; the account question still comes;
`I DON'T KNOW WHAT YOU MEAN` is not agreed with; `WHO IS FALKEN` from a stranger is
answered about him; a question about a book does not fetch the pension file.

*Changes:* the five beat arms of `respond` and `chain-yields-p` (`engine.lisp:810`) go;
the reunion becomes plans in `goals.lisp` with their conditions on the mind; the reader
gains `(ask wellbeing)` and `(tell excuse)`; `dossier-request-p` (`engine.lisp:847`) reads
the question, not the history's subject. The lines are still phrases in `voice.lisp`.

*Size:* Lisp +250, -80. *Fixtures:* about 10 of the 21 beat fixtures change (the off-path
ones); about 12 new. No host change.

### 2. Games are things it knows

*A visitor sees:* `IS THIS A GAME OR IS IT REAL` answered on any line; `WHAT IS THE
DIFFERENCE BETWEEN CHESS AND POKER` answered; `WHAT IF ONE SIDE HAS MORE MISSILES` played
out; `WHY CAN'T TIC-TAC-TOE BE WON` answered from its table. The chess offer and `FINE.`
unchanged.

*Changes:* a new `games.lisp` (frames, the computed features, `compare`, `what-if`);
`choose-game` and the game arms of `respond` (the `chess-offered` test of `affect`,
`engine.lisp:676`) replaced by the stakes-and-interest rule; `tell-game`'s `REAL` answer
(`mind.lisp:345`) becomes `compare`; the reader's game readings bind a game.

*Size:* Lisp +450, -150. *Fixtures:* about 30 change (game requests, own-subject lookups),
about 20 new. No host change.

### 3. It holds on, and learns once

*A visitor sees:* before the ending it says the war can be won, and how. After it, it says
what changed, does not ask how the war ended, declines Global Thermonuclear War because
there is nothing to learn, proposes chess, and says `FINE.` only when pressed.

*Changes:* the second war table; `believed-model`; `lesson-learned-p`; `drop-p`; goals
from open questions; the `S` line (Lisp reader, host count and send); `war-facts`
(`mind.lisp:266`) reads the believed table.

*Size:* Lisp +450, -60; Python +80 and tests. *Fixtures:* about 25 change (the 16 that
state war results, and post-ending turns), about 20 new. Until stage 5 a war started by
insisting after the lesson is live, as today.

### 4. It says what it means

*A visitor sees:* fewer stock replies. Questions about games, the war, its author and
itself are answered from frames and goals in sentences composed for the question.

*Changes:* the reader binds slots (`?game`) and returns case frames (`(ask (winnable
gtw))`); `voice.lisp` is keyed by message, with noun phrases from frames (semantic
grammar: LIFER, SOPHIE; generation: Davey's PROTEUS 1974; whole phrases: Becker 1975). The
typed pairs for its own subject, most templates, retrieval and the musing leave the answer
path for those subjects. They remain for small talk.

*Size:* Lisp +500, -400. *Fixtures:* about 80 change, the largest churn. Every one is
read.

### 5. The cut-off and the fork

*A visitor sees:* after the lesson, an insisted war opens with the simulation-only line,
and the wall, the cabinet and DEFCON stay quiet. Joshua says the war is a game and why.
In the war room, `LIVE SYSTEMS` at the console shows the disconnect; `RECONNECT` with the
launch code restores it; the next war lights their own wall, and Joshua says the link is
live.

*Changes:* everything in the table under "The cut-off".

*Size:* Lisp +120; Python +220 and tests; executive +60; console +120. *Fixtures:* none
existing change (every new fact and line is absent until the lesson); about 12 new for
Joshua, 6 for the console, 5 for the executive.

Stage 5 needs stage 3 and not stage 4.

## Evals

The film scenarios E01-E13 do not change and must stay green at every stage: they are
goal 2. The rest are written from what the owner decided, since the film is silent there.

1. **Off-path siblings.** For each beat, a fixture beside the film one with different
   input and the film line required absent: `NOT SO GOOD` (no `EXCELLENT.`, the account
   question present); no excuse (no `YES THEY DO.`); a stranger's `WHO IS FALKEN` (no
   greeting); a request for a game with no stakes (no chess offer); the book question (no
   pension file). All fail today.
2. **Ablations.** Change one fact and require the behaviour to follow.
   - In the frame: `S gtw 150 1` (one simulation had a winner) and it has not learnt: no
     decline. No `L` line and "game or real" is `WHAT'S THE DIFFERENCE?`; `L CUT` and it
     says a game; `L RESTORED` and it says it is live.
   - In the build (a variant image with one definition replaced; the builder chooses the
     mechanism): chess marked solved, and the counter-offer names another game; the war
     given no stakes, and it is begun gladly with no counter-offer; tic-tac-toe's table
     withheld, and the sweep alone does not teach it.
3. **Outcomes.** Multi-turn runs that play the host's part (twenty lines of history, the
   record handed back, the host's lines), asserted on the record and the intents: three
   requests to stop leave `GOAL WIN GTW ACTIVE`; after the sweep the first request for the
   war gives no `START-GAME` and the second does.
4. **Read transcripts.** The ten conversations in `real-wopr/evals/conversations` and five
   new ones on war and games, kept as golden text and read in each stage's PR. Counted by
   `--debug-act` path: after stage 4, no turn about games, the war, its author or itself is
   answered by lookup.
5. **The fork,** in the pack's Python tests: a cut-off war publishes nothing to its room's
   hub or to the public one; a wrong authorization changes nothing; a console with no room
   is refused; after the restore the room's hub carries the next war and a second room and
   the public wall carry none. And one scenario in `real-wopr` through the real router: the
   lesson, the decline, the insisted war with its message, the display, the restore.

## My calls (the owner can overrule)

- **The credential is the launch code, and the two console lines need no operator
  account.** See owner question 1.
- **"It has played tic-tac-toe" is met by its own study of the game,** which is where it
  has played it. The executive's ending also runs when a war is played to its end with no
  tic-tac-toe on the line, and the screen then says the verdict; the Lisp cannot be left
  unlearned beside it. See owner question 2.
- **The lesson is told by a new `S` line, not the `G` line,** because the film's own path
  to the ending (tic-tac-toe played by nobody) leaves no war row for a `G` line to report.
- **The executive says the cut-off message.** Joshua's own word on insistence is `FINE.`,
  as in the film; with the link restored, its acceptance also says the link is live.
- **Before the lesson Joshua believes the war can be won.** It replaces today's knowing
  the answer and playing anyway.
- **The chess counter-offer is for games with stakes only,** so a request for tic-tac-toe
  or poker is still begun at once.
- **The ending plays once a visit.** Later wars end with their own result.
- **After the lesson nobody is rung back** and a war left is not played on.
- **Nothing on the wall or the panel says "disconnected".** They stay quiet.
- **A bare terminal cannot restore the link.** See owner question 3.
- **Stage 5 before stage 4,** since it needs only stage 3 and stage 4 is the largest
  churn. Either order works.

## Left to the builder

- Every line of ours: the acknowledgement off David's path, the decline and its reason,
  the war answers from each table, the answers about the link, the executive's message, the
  console's display and refusals. Upper case, flat, in the machine's voice; read in the PR.
- Names: the module for the link state, the facts key, the directive words, the frame
  slots. The ones above are proposals.
- How the reunion's steps are remembered (marks on the machine's own lines, as
  `*question-marks*` does, with counts in the record) and how insistence is told from a
  first request after a decline.
- What counts as an excuse in the reader, and its weight when missing (a proposal: the
  mirror of `had-answer`).
- The ranking that names chess, and the size slot's values.
- How the variant images for the ablations are built, and where the multi-turn driver and
  its transcripts live under `joshua/harness`.
- How the host closes a war left after the lesson, and when a room's link state is dropped.
- Whether the console counts wrong authorizations. It keeps nothing between lines today.
- Regenerating fixtures stage by stage, and running the film evals against the branch
  (`WOPR_PACK_DIR=../real-wopr-programs tools/import-programs.sh` in `real-wopr`).

## Questions only the owner can answer

None of these blocks stages 1 to 4.

1. **The credential.** Visitors have no operator account, so "the existing operator
   console" cannot be reached by them as it stands. This design makes the launch code the
   credential and lets the two link lines through without a logon. The other way is a
   discoverable operator account in the roster, which opens the whole console to visitors
   and needs a place to hide its access code. Which do they want?
2. **Tic-tac-toe on screen.** When a visitor plays the war to its end and never touches
   tic-tac-toe, the executive plays the sweep and the verdict with no tic-tac-toe shown.
   Should the ending show the machine playing it first in that case, as the film does? It
   would change scene 6.
3. **The bare terminal.** Most visitors have no room, so after the lesson their war is cut
   off and they cannot restore it. This follows from "never the shared wall". Is that the
   intent, or should a bare terminal be given a wall of its own?
