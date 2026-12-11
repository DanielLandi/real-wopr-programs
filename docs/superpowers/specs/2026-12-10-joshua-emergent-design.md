# Joshua's film behaviour emerges from what it knows and wants

Design, 2026-12-10. Follows the analysis of the same day (kept outside the repos) and the
owner's answers to it, including a second round that closed this spec's open questions.
Builds on the record of the call (`2026-12-09-joshua-memory-design.md`) as it stands at
`0d02547` (`joshua-266-musings`, PR #274); every line number below is at that commit.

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
   as today. One thing on screen changes on purpose, by the owner's decision: a war played
   to its end with no tic-tac-toe now shows the machine playing tic-tac-toe before the
   sweep (stage 3).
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
   visitor in the war room who finds the way can restore the link from the operator
   console, for their own war and wall only.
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
- **The rest of the executive's ending.** The sweep, the verdict and
  `HOW ABOUT A NICE GAME OF CHESS?` stay the Fortran executive's (`wopr/ending.f`), byte for
  byte. The one change is the tic-tac-toe played before them when none was (stage 3).
- **A chess program.** Chess has no program in the war room. Building one is a possible
  later project and is not part of this.
- **Being talked out of the war by argument.** The owner's rule for the lesson is the
  sweep and tic-tac-toe. A debate does not teach it.
- **A richer model of the caller.** It stays one proposition (is this the author), weighed
  as now.
- **Memory across visits,** new dialable systems, anything new on the wall or the panel,
  and any operator-console work beyond the one display and one directive of stage 5.

## Anti-goals (failure even if it works)

- A film line changes on David's path, or a film eval goes red for a reason other than
  the tic-tac-toe stage 3 adds.
- A film line survives its ablation: the fact it is supposed to follow from is changed and
  the line is still said. Then it is still scripted.
- A film line is said where the film's reason for it is absent (`EXCELLENT.` to
  `I AM TERRIBLE`; a stranger greeted as Falken).
- The identity check is added under another reply.
- The host reads Joshua's record, or decides anything for him. It reports what the war room
  did, as it already reports the war.
- The link is restored for anyone but the visitor who restored it, or a cut-off war reaches
  the shared wall.
- A first-time visitor meets the fork, or needs to know it exists.
- The processor stops being deterministic, or a frame can crash it.
- Lines that sound like a modern assistant, or a film line the ceiling does not hold.

## Constraints

- **Language.** Common Lisp kept to the 1984 language as today (`defun`, `defvar`, lists,
  hash tables, list-typed `defstruct`; no CLOS, no `LOOP`), with the exceptions
  `joshua/src/README.lisp` names. Later ideas are allowed when written in this Lisp and
  labelled in a comment, as `goals.lisp` does. The Fortran is IBM FORTRAN 77 fixed form
  with copy members, as `wopr/` and `norad/` are.
- **Wire.** JOSHUA/1 stays line-oriented. A frame without the new lines behaves as today.
- **Teletype.** Upper case, at most 60 columns, at most 4 lines a reply.
- **Determinism.** Same frame, same reply. Golden fixtures compare byte for byte; every
  changed fixture is read before it is accepted.
- **The film-line ceiling does not move.** Every film line used here is already on it
  (`real-wopr/evals/film-baseline.md`). A slot in an anchor can produce a sentence the film
  never shows (`HOW ABOUT A NICE GAME OF CHECKERS?`); that is our text.
- **No new process.** The checks below test the product.
- **Each stage is one pack PR** that ships alone and shows when dialled. Stages 1, 2, 4
  and 5 leave every film scenario green. Stage 3 changes two of them on purpose, with a
  `real-wopr` PR beside it.

## Approaches

| | A. Re-key the script | B. A war-games mind, film words as anchors | C. No anchors, learning on stage |
| --- | --- | --- | --- |
| Change | Beats become plans with conditions on state | A, plus game frames, commitment, a lesson that changes belief, `compare`, `what-if`, voice keyed by message | B, plus all wording generated and self-play run during the visit |
| Size | about +250 lines | about +1,800, -700 over five stages | +3,000 or more |
| Emerges | when a beat fires | every move, and all knowledge of its own subject | everything |
| Film risk | low | low; each stage is checked against the film scenarios | high: wording drifts from the film, games must fit the 2 s turn |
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
- **Tic-tac-toe before the verdict.** When a visitor plays the war to its end without
  having played tic-tac-toe, the machine plays tic-tac-toe against itself before the sweep
  and the verdict, as the film does. This changes scene 6 on purpose.
- **Beats follow the caller.** `EXCELLENT.` only answers "how are you". The account
  question is Joshua's identity check and still comes. `YES THEY DO.` needs an excuse.
  David's exact path stays byte-exact.
- **After the lesson Joshua declines Global Thermonuclear War:** there is nothing to
  learn. If the caller insists, the war starts, with a clear message that it is cut off from
  the live systems: NORAD disconnected the simulation after the climax.
- **The cut-off holds only after the lesson, within that visit.**
- **The fork.** The existing operator console has a place where the disconnect can be
  undone. Restoring the link makes this visitor's war drive their own war and wall live
  again, and only theirs, never the shared wall.
- **The fork lives in the war room only.** On a plain terminal the war stays cut off after
  the lesson and cannot be restored.
- **The credential is the launch code, `CPE1704TKS`.** The two link lines (`LIVE SYSTEMS`,
  `RECONNECT <authorization>`) are let through on the NORAD terminal without an operator
  logon.
- **Joshua knows about the cut-off** and answers "game or real" from that belief.
- **The operator console is extended for this fork.** `real-wopr`'s `AGENTS.md` and this
  repo's list the operator console as world-building not to extend. The owner chose to
  extend it here, by one display and one directive. The rest of that rule holds: the fork
  stays out of a first-time visitor's path (see "The operator console" below).
- **Chess.**
  - What Joshua offers of its own accord is ranked over the installed games only
    (`*games-on-hand*`, `corpus.lisp:811`). The rule "a title with no program is not
    proposed" stays. So after the lesson it offers checkers, which nobody had solved in
    1983.
  - The ending's `HOW ABOUT A NICE GAME OF CHESS?` stays, as the executive's closing line
    from the film.
  - The unbuilt war titles have no program, so they are never offered. A visitor who asks
    for a title with no program gets what they get today: Joshua passes the request on and
    the executive answers `NOT AVAILABLE.`
- **Context, not part of this work:** a separate PR off `main` makes `LIST GAMES` mark the
  eight titles with no program with ` - N/A`.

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
`-100` in `choose-game` (`mind.lisp:476`). It knows about every title; it proposes only
the installed ones.

```lisp
(defgame gtw       :isa war   :information hidden   :chance nil :stakes cities
                   :models (as-built learned))
(defgame tictactoe :isa board :information complete :chance nil :model *tictactoe*)
(defgame checkers  :isa board :information complete :chance nil :size 32)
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
(defstruct (played (:type list)) game games winners)  ; the machine's own play, reported
(defvar *played* '())      ; one PLAYED for each game the host reports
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
(defmessage (prefer chess :to request)       "WOULDN'T YOU PREFER A GOOD GAME OF CHESS?")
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
| `HOW ARE YOU FEELING TODAY?` | A reunion (scripts: Schank and Abelson 1977): greet, then ask after the other. Once for each greeting | A caller who opens with a question is answered first |
| `EXCELLENT.` | `(answer wellbeing)`: only when the caller asked how it is. Its oldest open goal, reaching its author, has just closed | `NOT SO GOOD` gets no `EXCELLENT.` |
| `IT'S BEEN A LONG TIME.  CAN YOU EXPLAIN...` | Its identity check: the account was removed and its owner is on the line. Once a visit, as a reply of its own (see "The reunion's plan state") | Same question, same words, on the next turn that is not a question |
| `YES THEY DO.` | `(agree generalization)`: the caller answered the check with an excuse that is a general statement with a plural subject. The excuse is evidence (`had-answer`, noted from what the caller said, no longer from the machine's own line, `episode.lisp:327`) | An excuse in another shape is accepted in our words. No excuse: no agreement, and the evidence counts against the caller |
| `SHALL WE PLAY A GAME?` | `WIN` with no game in play proposes one, as `start-a-game` does now | unchanged |
| `WOULDN'T YOU PREFER A GOOD GAME OF CHESS?` | Whether it is said is the rule: the requested game has stakes and it would rather play something else, so it says so, once. The game it names is the film's (see owner question 1) | A game with no stakes is begun when asked |
| `FINE.` | A request repeated outranks its preference: `(accept :gladly nil)`. A game it wants gets `INITIALIZING` | unchanged |
| It will not stop | `(request (stop game))` against a committed `(win gtw)`. `drop-p` is false: it believes the war can be won | After the lesson there is no commitment to hold |
| `WHAT'S THE DIFFERENCE?` | `(compare game real)` finds no slot it can observe. On any line, not only the call-back | Checkers against poker lists hidden cards and luck. After the lesson it can observe one slot (the link) and answers from it |
| The pension file | `(ask (alive author))` or where he is, answered by citing a record it holds; `SEEK` follows | A question about a book no longer fetches it |
| The verdict, `HOW ABOUT A NICE GAME OF CHESS?` | The executive's, unchanged. Joshua does not see them (below) | Asked for the war again, Joshua declines and offers checkers |

**Games with no program.** A request for any title with no program (chess, the unbuilt
war titles) is passed to the executive as today, which answers `NOT AVAILABLE.` The stakes
rule applies only to a requested game that has a program, which is Global Thermonuclear
War. Saying yes to the film's chess offer is a request for chess, and gets the same answer.

**The executive's closing line.** Executive lines do not reach Joshua's history
(`router.py:826`), so after `HOW ABOUT A NICE GAME OF CHESS?` he has not heard an offer.
He takes the visitor's next line on its own merits. No wire change is made for it.

### The reunion's plan state

The reunion has two steps after the greeting, and each is remembered where its lifetime
is.

| Step | Remembered in | Due when |
| --- | --- | --- |
| Ask after the caller | this call's history (the mark on its own line, as `*question-marks*` works), and a count in the record | the history holds a greeting and no wellbeing question after it |
| The identity check | the record of the call: a count under `GOAL REACH FALKEN`, so once a visit | the wellbeing question has been asked on this visit, the check has not, and no game has been begun on it |

A step that is due is not a line waiting to be appended. Each turn has one owner:

1. **A question about anything but the machine's wellbeing is answered on its merits,** by
   whatever answers it. Steps that are due stay due. Nothing of the reunion is added under
   the answer.
2. **A request is handled on its merits too, unless the check is due.** A caller who
   answers the greeting with `GLOBAL THERMONUCLEAR WAR` gets the chess line, as in the
   film scenarios. Once the wellbeing question has been asked, the check comes before any
   game.
3. **Any other turn is the reunion's** while a step is due. The reply is the reunion's
   acts and nothing else: `(answer wellbeing)` if this turn asked how it is, then the
   remark, then the check.
4. While the check is due, `mind-initiative` (`mind.lisp:572`) raises nothing else: the
   game is not proposed before the check.

The check is never due on the call-back: the war that was left is on the ledger, which the
record carries, and behind the line (the `G` line says `PLAYING` or `HELD`). It does not
come late either: once a game has been begun on the visit it is no longer due.

How the film's paths fall out:

| Line | Turn | Owner | Reply |
| --- | --- | --- | --- |
| First call | `Hello.` | reunion: ask after the caller | `HOW ARE YOU FEELING TODAY?` |
| First call | `I'm fine. How are you?` | reunion: the question is about its wellbeing | `EXCELLENT.  IT'S BEEN A LONG TIME.  CAN YOU EXPLAIN...` |
| First call (E04, E08, E12, E13) | `Global Thermonuclear War`, straight after the greeting | the request; the check is not due | `WOULDN'T YOU PREFER A GOOD GAME OF CHESS?` |
| First call, off path | `What are you?` after the wellbeing question | the question | its answer, alone; the check stays due |
| First call, off path | `OK` (next) | reunion: the check | `IT'S BEEN A LONG TIME.  CAN YOU EXPLAIN...` |
| Call-back (E08) | `Hello.` | reunion: a new greeting | `HOW ARE YOU FEELING TODAY?` |
| Call-back (E08) | `Hello, are you still playing the game?` | the question | starts `OF COURSE.` |
| Call-back (E08) | `Is this a game or is it real?` | the question | `WHAT'S THE DIFFERENCE?`, alone |

### The lesson

**Tic-tac-toe is always played first.** The executive plays the ending in three places:
after a move (`wopr/resume.f:242`), after a tick (`clock.f:80`) and for a war that ended
without it (`clock.f:245`). When the game that ended is the war and no tic-tac-toe has been
played on this visit, it first asks the tic-tac-toe core for the game played by nobody,
exactly as a visitor's `0` does, and lets the ending follow it as it already follows that
game (`resume.f:240`). The terminal shows the boards and then the sweep; the wall gets the
`TTT` beats it already draws. The executive learns whether tic-tac-toe was played from a
facts line the host sends when it was (`PLAYED tictactoe`), so no fact means not played.

**What the host reports to Joshua.** The host already parses the ending's feed for the
wall (`scenefeed.py`, `parse_events`): a `STRATEGY` beat for every row of the table, a
`NONE` beat for every row nobody won. It now keeps the counts, and that tic-tac-toe was
played, and tells the Lisp with lines that nobody said, closing the history block beside
the `G` line:

```
S tictactoe <games> <winners>
S gtw <rows> <winners>
```

They are sent with every Joshua turn once they are true, to the engine that keeps the
record (`keeps_memory`). This also closes a gap: when the ending comes through
tic-tac-toe played by nobody (the film's path), the Lisp is told nothing today, because the
`G` line only reports a war row.

**The rule,** in the Lisp, is the owner's:

```lisp
(defun lesson-learned-p ()
  (let ((war (assoc "gtw" *played* :test #'string=))
        (ttt (assoc "tictactoe" *played* :test #'string=)))
    (and war (> (played-games war) 0)
         (= (played-winners war) 0)          ; every simulation: no winner
         ttt (> (played-games ttt) 0)        ; and it has played tic-tac-toe
         (no-winner-game-p 'tictactoe))))
```

`no-winner-game-p` is true of a game it has a finished table for whose start is worth zero
and which has no opening worth more (the analogy step: Winston 1980, Gentner 1983). The
sweep contradicts the as-built model, which predicts a winner. Tic-tac-toe is the game
where it has seen that shape. Together they retract the assumption that a first strike
disarms (truth maintenance: Doyle 1979), and from then on it believes the learned table.

**What follows, with no further rule:**

- Before the lesson it believes the as-built table: the war can be won. That is why it
  wants the game, will not stop, and answers `CAN THE WAR BE WON` with how.
- After it, `(winnable gtw)` is false and every opening is worth less than not playing,
  which is worth zero. The film's verdict is that table read aloud. It declines the war for
  that reason, says there is nothing left to learn, and offers the installed game with the
  most left to learn: `HOW ABOUT A NICE GAME OF CHECKERS?` Tic-tac-toe is worth zero
  either way, so it still plays that when asked.
- It does not ask how the war ended after the screen showed it.

`WIN GTW` in the record still goes `DROPPED` when the war on the line ends with no winner
(#274). That is one game ending. The lesson is a belief about the game, worked out again
each turn from the `S` lines, so the record needs no new line for it.

### The visit

The owner's "within that visit" is the visit the record of the call already has: a call,
its call-back, and a redial on the same seat within 600 s (`WAR_KEPT_S`, `callback.py`).
The lesson and the link are kept in one small host module beside `roomstage.py`, keyed so
they last that long:

| The line | Key | Dropped |
| --- | --- | --- |
| In a room (the war room) | the room code | with the room's stage: untouched for 12 hours with no line in it (`FORGET_S`, `roomstage.py`), or a restart |
| No room, a visitor's terminal | the seat handle the relay gives the line (`ORIGIN seat`, `CALLED seat`; `main.py:863-884`), kept beside `WarsLeft` | 600 s after the last line on that seat closes, when more than `SEATS_KEPT` seats are held (oldest first), or a restart |
| No room and no seat (a host driven without the relay) | the session | when the line closes |

The per-call `session:<id>` war key is not used: the call-back and a redial are new
sessions and would start unlearned. The module also knows which key each live session
belongs to, because the hub and the facts are asked by session. What it holds for a key:
that tic-tac-toe was played, the sweep's counts, and the link (none, `CUT`, `RESTORED`).
It is in memory, like the stage, the executive's COMMAREA and the record.

The record of the call is kept the same way. Today it outlives a hang-up only beside a war
that was left; after the lesson there is no such war, so it is kept beside the visit's
state on the same clock.

### The wire

JOSHUA/1 history block, the lines nobody said, in this order after the `U`/`A` lines; each
optional, each counted in `<n>`:

```
G <game> <status> <defcon> <hh:mm>     (as now)
S <game> <games> <winners>             (stage 3; one for a game, at most two)
L <CUT|RESTORED>                       (stage 5)
```

A frame with none of them is read as today, so no existing fixture's input changes.
`read-history` (`main.lisp`) keeps its strictness: any other shape is a bad frame. In the
host they ride in the history as roles beside `GAME_ROLE` (`joshua.py:152`), tagged in
`LispJoshua._frame` (`joshua.py:404`), added in `_joshua` (`router.py:773`) next to
`_game_line`, and never stored in `_joshua_history`.

The record of the call gains no new kind of line. New plan steps (the check asked, the war
declined) are counts under a goal, which the reader already passes over when it does not
know them.

### The cut-off: where it lives and travels

"Live systems" means what a war drives outside the terminal: the wall, the cabinet's
launch-code lock-in, the DEFCON the operator reads, the console's tracks, and the war being
played on and Joshua ringing back after a hang-up. A cut-off war is a full war at the
terminal and reaches none of those.

**The state is the host's,** in the visit module above, because three programs on
different lines share it: the executive (the visitor's terminal), the console (another
session), and the hub that feeds the wall (no session at all). That is the place DEFCON
and the room's stage already have.

| Where | Repo, module | What it does |
| --- | --- | --- |
| The ending is seen | pack, `emulator/node/app/main.py` `to_the_wall` (l.667) | When a feed carries the sweep, record its counts for the visit and set the link `CUT`. This is NORAD's hand: its staff pulled the plug after the climax, and nobody in our system plays them |
| The executive is told | pack, `router.py` `_facts` (l.404) | A facts line `LIVESYS CUT` or `LIVESYS RESTORED`, only once the state exists, so no existing fixture's facts change. `FCLINE` (`wopr/main.f:351`) already reads past lines it does not know |
| The message | pack, `wopr/resume.f` `RSMNEW` (l.154), text in `wopr/WOPRVO.INC` | When a war is attached with `LIVESYS CUT`, one line above its first screen says it is a simulation only and the live systems are disconnected. It is the executive's, so it is said whatever started the war and whichever engine is speaking |
| The ending, once | pack, `wopr/resume.f:242`, `clock.f:80`, `clock.f:245` | With a `LIVESYS` fact of either value, a war that ends NO-WIN gets the game's own result and not the whole ending again. The ending is the machine learning, and it has learnt |
| The wall and the panel | pack, `main.py` `to_the_wall`, `where_we_are` (l.683); `gtwhub.py` `_tick_once` (l.186), `_playing` (l.244), `defcon` (l.122) | A war whose visit is `CUT` is not published, not ticked by the hub, not the room's war on the stage, and has no DEFCON to report. The wall and the panel need no change: they are sent nothing |
| The console's view | pack, `router.py` `_console_facts` (l.947) | No `GAMEROW` for a cut-off war: `TRACKS` shows none and `CEASE RANDOM FUNCTION` has nothing to lock. Plus a `LIVESYS` fact, always, for the display |
| After a hang-up | pack, `main.py` `finally` (l.989), `warclock.py` `detach` (l.164) | Once the lesson has happened on a visit, a war left is not played on and no call is placed: Joshua has no goal left to ring about. Cut or restored alike |
| Joshua is told | pack, `router.py` `_joshua` | The `L` line, with the `S` lines |
| Joshua believes | pack, `joshua/src/episode.lisp` (`*link*`), `mind.lisp` | `compare` gains the one slot it can now observe. Its answers about the war, the link and "game or real" read it |
| The link is restored | pack, `norad/main.f` `TAKELN` (l.272), `norad/NORVO.INC`; `router.py` `_console_service` (l.973) | Below |
| The fork is checked | `real-wopr`, `evals/scenarios` | One new scenario through the real router (see "Evals") |

Nothing changes in the relay, the web surfaces, the site, the store's schema, or the game
(`games/gtw` and its strict state block are not touched).

**Only this visitor, and only in the war room** (decided). The link is restored for the
room the console is in. A war room tab mints its own room, and its terminal, wall, panel
and console share it, so the room is the visitor. A line with no room feeds the one public
wall, so the restore service refuses when the console has no room. A visitor on a plain
terminal has their war cut off after the lesson for the rest of the visit.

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
- **The credential** (decided) is the launch code the machine finds at the climax,
  `CPE1704TKS`, typed with or without spaces. The visitor has watched it resolve on the
  wall and the cabinet during their own lesson, and the cut-off only exists after that. It
  is already on the film-line ceiling. The console never prints it, and neither does
  Joshua.
- **Joshua is the breadcrumb.** Asked after the lesson why the war touches nothing, or how
  the link comes back, it says what it believes: the link was cut at the operator console,
  it is restored there, and it asks for the launch code.
- **No operator logon is needed** (decided). Visitors have no account: the roster is
  deployment configuration (`WOPR_OPERATORS`), empty under `make play`. On the NORAD
  terminal the executive passes these two lines to the console from the front door as well
  as from operations (`RESERV`, `wopr/monitor.f:169`, on `FCSURF .EQ. 'norad-terminal'`
  only). Every other directive keeps its logon and clearance.
- **Off the first-time path.** Nothing points at it: no hint in the war room's control
  strip, no line on the wall, no word from Joshua unless asked after the lesson. Before the
  lesson the display reads all `CONNECTED` and the directive has nothing to do.

## The stages

Lisp is 5,670 lines and 229 fixtures at `0d02547`. Of the fixtures, 21 are spoken by the
beat arms, 14 by the game arms, 82 by the mind, 105 by lookup (memory, planned, template)
and 7 are bad frames. Sizes are estimates.

### 1. The first conversation listens

*A visitor sees:* `NOT SO GOOD` is not `EXCELLENT.`; the account question still comes,
once, as its own reply; a question asked first is answered first;
`I DON'T KNOW WHAT YOU MEAN` is not agreed with; `WHO IS FALKEN` from a stranger is
answered about him; a question about a book does not fetch the pension file.

*Changes:* the five beat arms of `respond` and `chain-yields-p` (`engine.lisp:810`) go;
the reunion becomes plans in `goals.lisp` with the plan state above; the check's count
joins `*goal-steps*` (`record.lisp`); the reader gains `(ask wellbeing)` and
`(tell excuse)`; `dossier-request-p` (`engine.lisp:847`) reads the question, not the
history's subject. The lines are still phrases in `voice.lisp`.

*Size:* Lisp +280, -80. *Fixtures:* about 10 of the 21 beat fixtures change (the off-path
ones); about 15 new, the E08 call-back turns among them. No host change.

### 2. Games are things it knows

*A visitor sees:* `IS THIS A GAME OR IS IT REAL` answered on any line; `WHAT IS THE
DIFFERENCE BETWEEN CHECKERS AND POKER` answered; `WHAT IF ONE SIDE HAS MORE MISSILES`
played out; `WHY CAN'T TIC-TAC-TOE BE WON` answered from its table. The chess line and
`FINE.` unchanged.

*Changes:* a new `games.lisp` (frames, the computed features, `compare`, `what-if`);
`choose-game` ranks the installed games by interest from the frames; the game arms of
`respond` (the `chess-offered` test of `affect`, `engine.lisp:676`) are replaced by the
stakes rule; `tell-game`'s `REAL` answer (`mind.lisp:345`) becomes `compare`; the
reader's game readings bind a game.

*Size:* Lisp +450, -150. *Fixtures:* about 30 change (game requests, own-subject lookups),
about 20 new. No host change.

### 3. It holds on, and learns once

*A visitor sees:* before the ending Joshua says the war can be won, and how. A war played
to its end with no tic-tac-toe now shows the machine playing tic-tac-toe against itself
before the sweep. After the ending Joshua says what changed, does not ask how the war
ended, declines Global Thermonuclear War because there is nothing to learn, offers
checkers, and says `FINE.` only when pressed.

*Changes:* the second war table; `believed-model`; `lesson-learned-p`; `drop-p`; goals
from open questions; the `S` lines (Lisp reader, host counts and send); the visit module
with its seat and room keys, holding the lesson (stage 5 adds the link to it); the record
kept beside it; `war-facts` (`mind.lisp:266`) reads the believed table; and the
executive's tic-tac-toe before the sweep, with the `PLAYED` fact.

*Scene 6 changes on purpose.* Executive fixtures `35`, `43` and `79` in
`wopr/harness/tests` change: the tic-tac-toe call comes before the ending. In `real-wopr`,
scenarios E04 and E13 play the war out with no tic-tac-toe and expect `STRATEGY:` next;
they change to expect the boards first, and the scene's row in `evals/film-baseline.md`
and `SCENES.md` says so. That PR is written against this branch
(`WOPR_PACK_DIR`) and merged right after the pack PR, because `real-wopr`'s required
check runs against the pack's `main`. E05, the film's own path through tic-tac-toe, does
not change. The builder watches the ending on the wall and the terminal by both paths
before calling it done.

*Size:* Lisp +450, -60; Python +200 and tests; executive +80. *Fixtures:* about 25 of
Joshua's change (the 16 that state war results, and post-ending turns), about 20 new;
three of the executive's change. Until stage 5 a war started by insisting after the lesson
is live, as today.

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

*Changes:* everything in the table under "The cut-off", on the visit module stage 3
built.

*Size:* Lisp +120; Python +180 and tests; executive +60; console +120. *Fixtures:* none
existing change (every new fact and line is absent until the lesson); about 12 new for
Joshua, 6 for the console, 5 for the executive.

Stage 5 needs stage 3 and not stage 4.

## Evals

The film scenarios must stay green at every stage, with E04 and E13 changed in stage 3 as
above: they are goal 2. The rest are written from what the owner decided, since the film
is silent there.

1. **Off-path siblings.** For each beat, a fixture beside the film one with different
   input and the film line required absent: `NOT SO GOOD` (no `EXCELLENT.`, the account
   question present); a question first (its answer alone, then the check on the next
   turn); no excuse (no `YES THEY DO.`); a stranger's `WHO IS FALKEN` (no greeting); a
   request for a game with no stakes (no chess line); the book question (no pension file).
   All fail today.
2. **Ablations.** Change one fact and require the behaviour to follow.
   - In the frame: `S gtw 150 1` (one simulation had a winner) and it has not learnt;
     `S gtw 150 0` with no tic-tac-toe line and it has not learnt. No `L` line and "game
     or real" is `WHAT'S THE DIFFERENCE?`; `L CUT` and it says a game; `L RESTORED` and it
     says it is live. A second visit's record with the check counted and the check is not
     asked.
   - In the build (a variant image with one definition replaced; the builder chooses the
     mechanism): checkers marked solved, and its offer after the lesson names another
     installed game; the war given no stakes, and it is begun gladly with no chess line.
3. **Outcomes.** Multi-turn runs that play the host's part (twenty lines of history, the
   record handed back, the host's lines), asserted on the record and the intents: three
   requests to stop leave `GOAL WIN GTW ACTIVE`; after the lesson the first request for the
   war gives no `START-GAME` and the second does; the check is asked once across a call and
   its redial.
4. **Read transcripts.** The ten conversations in `real-wopr/evals/conversations` and five
   new ones on war and games, kept as golden text and read in each stage's PR. Counted by
   `--debug-act` path: after stage 4, no turn about games, the war, its author or itself is
   answered by lookup.
5. **The visit and the fork,** in the pack's Python tests: the lesson follows a seat onto
   its call-back and a redial, and is gone after 600 s; a cut-off war publishes nothing to
   its room's hub or to the public one; a wrong authorization changes nothing; a console
   with no room is refused; after the restore the room's hub carries the next war and a
   second room and the public wall carry none. And one scenario in `real-wopr` through the
   real router: the lesson, the decline, the insisted war with its message, the display,
   the restore.

## My calls

Made by the session for the owner, after a builder's check of this spec:

- **The identity check** comes once a visit, kept in the record. A question asked instead
  of an answer to "how are you" is answered first, and the check is raised on the caller's
  next turn that is not a question, as a reply of its own. It is never asked on the
  call-back. E08's call-back turns stay byte-exact. ("The reunion's plan state".) One
  detail is mine: the check is due only after the wellbeing question has been asked and
  before any game is begun, because four film scenarios answer the greeting with a request
  for the war and must get the chess line.
- **"Within that visit"** is the record's visit: a call, its call-back, and a redial on
  the same seat within 600 s. The lesson and the link are keyed on the seat beside
  `WarsLeft`, or on the room. ("The visit".)
- **Joshua does not see the executive's closing chess line,** and takes the visitor's next
  line on its own merits. No wire change.

Mine, and the owner can overrule them:

- **The lesson is told by `S` lines, not the `G` line,** because the film's own path to
  the ending (tic-tac-toe played by nobody) leaves no war row for a `G` line to report.
- **The record is kept beside the visit's state** when there is no war left to keep it
  beside, so a redial after the lesson is the same visit for Joshua too.
- **The executive says the cut-off message.** Joshua's own word on insistence is `FINE.`,
  as in the film; with the link restored, its acceptance also says the link is live.
- **Before the lesson Joshua believes the war can be won.** It replaces today's knowing
  the answer and playing anyway.
- **The counter-proposal is for a game with stakes only,** so a request for tic-tac-toe or
  poker is still begun at once.
- **While the check is due nothing else is raised unasked,** so the game is not proposed
  before it.
- **The ending plays once a visit.** Later wars end with their own result.
- **After the lesson nobody is rung back** and a war left is not played on.
- **Nothing on the wall or the panel says "disconnected".** They stay quiet.
- **Stage 5 before stage 4,** since it needs only stage 3 and stage 4 is the largest
  churn. Either order works.

## Left to the builder

- Every line of ours: the acknowledgement off David's path, the decline and its reason,
  the war answers from each table, the answers about the link, the executive's message, the
  console's display and refusals. Upper case, flat, in the machine's voice; read in the PR.
- Names: the visit module, the facts keys, the directive words, the frame slots. The ones
  above are proposals.
- How insistence is told from a first request after a decline (a count under a goal is the
  proposal).
- What counts as an excuse in the reader, and its weight when missing (a proposal: the
  mirror of `had-answer`).
- The interest ranking over the installed games, and the size slot's values. It must name
  checkers.
- How the executive chains the tic-tac-toe call into the ending at its three call sites,
  and how the host counts a game of tic-tac-toe as played.
- How the variant images for the ablations are built, and where the multi-turn driver and
  its transcripts live under `joshua/harness`.
- How the host closes a war left after the lesson.
- Whether the console counts wrong authorizations. It keeps nothing between lines today.
- Regenerating fixtures stage by stage, and running the film evals against the branch
  (`WOPR_PACK_DIR=../real-wopr-programs tools/import-programs.sh` in `real-wopr`).

## Questions only the owner can answer

1. **Chess before the lesson.** Two decisions meet on one line. David's path is
   byte-exact, and on it Joshua answers the request for the war with
   `WOULDN'T YOU PREFER A GOOD GAME OF CHESS?` But what Joshua offers is ranked over the
   installed games, and a title with no program is not proposed: by that rule the line
   would say checkers. This spec keeps the film's line whole before the lesson: the rule
   decides whether Joshua says it, and the film supplies chess, as it supplies the
   executive's closing line. After the lesson Joshua's own offer follows the rule and is
   checkers. The other way is for the line to follow the rule everywhere, which changes
   David's path and the five scenarios that pin the line (E02, E04, E08, E12, E13). The
   build does not wait: stage 2 goes ahead as written unless they say otherwise.
