# joshua — The Falken Dialogue Processor (F.D.P.)

**Tech:** Common Lisp (SBCL) · **Spec:** `docs/feasibility.md` §Module 5 in the private
engine repo (`real-wopr`; sibling checkout: `../real-wopr/docs/feasibility.md`) ·
**Protocol:** JOSHUA/1 (below)

Joshua's third engine. The film says Falken was a genius; this module is our interpretation
of what a genius could actually have built in 1983 — a dialogue engine in the **AI language
of the era** whose every technique was **computable on period hardware**, but whose *ideas*
would not be invented for another decade or four. W.O.P.R. was, canonically, a very large
machine — compute is the one thing Falken had plenty of.

What the machine wants, who it believes it is talking to, and what it learned by playing
are in [`DESIGN.md`](DESIGN.md). This file is the wire, the build, and the classifier.

## Heritage vs. anachronism (honestly labeled)

| Layer | Status in 1983 | What it does here |
| --- | --- | --- |
| Tokenizing, reply frames | **Period** — ELIZA (Weizenbaum 1966) | Cuts a turn into words and fills the reply frames |
| Affect variables shaping replies | **Period** — PARRY (Colby 1972, Lisp on a PDP-10) | OBSESSION rises each gameless turn → "SHALL WE PLAY A GAME?" pressure; Falken recognition beats |
| Naive-Bayes dialogue-act classifier | **Anachronism** — 1700s math, 1990s NLP practice | Routes input to GREETING / WAR / LEARNING / GAME-REQUEST… |
| Stop-word reject option on the classifier | **Period** — Chow's reject option (1970) and the SMART system's stop list (1971) both predate the film | A turn whose only known tokens are function words ("ARE YOU LONELY") is answered as OTHER instead of being forced onto an act. The right answer to a turn the machine *can* read is an act, not a reject: "IT IS RAINING HERE" and "I SHOULD BE DOING MY HOMEWORK" were rejects until the corpus grew small-talk acts for them |
| Data-driven topic/domain planner | **Anachronism** — rule-based expert-system practice was period; mixing it with statistical routing is the Falken fiction | Corpus tables keep NORAD, command authority, security, computing, and war replies grounded in the right databank slice |
| Content guards over the classifier's verdict | **Period** — the stop list again, used the other way round | An act with a guard stands only when the turn carries one of that act's *content* tokens (`*act-guards*`); the function words belong to the stop list, never to a guard, and the planner's rules read the turn alone so they cannot shadow a guard |
| TF-IDF cosine retrieval over a databank | **Anachronism** — Salton's vector-space model (1975) existed for document search; retrieval-augmented *dialogue* is a 2020s idea | Grounds replies in W.O.P.R.'s "knowledge databank". Today only the IDENTITY and PURPOSE acts reach it: every other databank act is answered by fixed lines of the databank (`*direct-reply-topics*`) before the retrieval is asked |
| Markov generation, second order | **Anachronism** — Shannon (1948) math, 1990s statistical NLP | Composes "musing" lines from its own corpus (`*musing-corpus*`, which retrieval never reads), under the NO, FEELINGS and PURPOSE acts (the frames with a `$MUSING` slot that are reached). A musing begins where a corpus sentence begins and is spoken only if the chain draws a sentence end |
| Variant selection with a memory of what was said | **Period** — a list filter over the HISTORY block, no new state | The variant LCG is seeded from the dialogue history but had no memory of its own output, so an act asked twice in one conversation could answer twice in the same words. `unspoken-frames` drops the variants already spoken before the pick, and falls back to the whole list once they all have been |
| Self-play learning of a game's values (`learn.lisp`, `tictac.lisp`, `exchange.lisp`, `games.lisp`) | **Period in kind** — Samuel's checkers player (1959), MENACE (1961). **Anachronism** in the rule: temporal-difference back-up is 1988 | 20,000 games each of tic-tac-toe and of a small model of the war, played at image build. What the machine says about either game, down to how a supposed position plays out and why it cannot be won, is read from the resulting tables |
| Semantic grammar read in a setting (`reader.lisp`) | **Period** — SOPHIE (1975), LIFER (1977) | Reads the turns the mind can act on: answers to its own questions, questions about its goals, its tables, the caller and Falken |
| Goal tree and plans, WHY answered by reading the tree (`goals.lisp`) | **Period** — GPS (1959), NOAH (1975), SHRDLU (1971) | Replaces the single game-offer counter. The offer is now one plan of five |
| Evidence about the caller in decibans (`caller.lisp`, `episode.lisp`) | **Period** method — PROSPECTOR (1976). **Anachronism** in use: a running belief about the other party that redirects the machine's goals is the BDI work of the late 1980s | Whether this is Falken; what to ask and how to speak as a result |

The math is all additions, multiplications, and logs over a few hundred numbers — a
VAX-11/780 would not have noticed. What 1983 lacked was the *concept* of statistical dialogue
and the training data; that gap is exactly the Falken fiction, and exactly why the
feasibility verdict for open conversation (**NO**) stands unchanged.

## Execution model

Identical to the Fortran games (the engine repo's design.md §4): a **stateless subprocess**
per exchange, fully deterministic (the only randomness is an LCG seeded from the dialogue
history — the same rule games follow). Golden fixtures are the test suite.

```
Request                     Response
JOSHUA/1 CHAT               JOSHUA/1 OK
HISTORY <n>                 REPLY <k>
U <text>  (n lines, U/A)    <k lines of uppercase teletype, ≤60 chars>
A <text>                    INTENT START-GAME <id>   (optional)
MEMORY <m>     (optional)   INTENT SEEK <who>        (optional)
<m record lines>            MEMORY <m>
INPUT <text>                <m record lines>
END                         END
```

`MEMORY` is the machine's record of the call (`src/record.lisp`): at most 24 lines of at
most 80 characters, `GOAL`, `CALLER`, `EVIDENCE`, `LEDGER`, `NAME-GIVEN` and `SAID` lines.
Every reply the processor can answer carries one (`MEMORY 0` when there is nothing to
keep; none if writing it faults, and the reply still goes); the host stores it without reading it and sends it back with the next request,
and keeps it beside a war hung up on for the call-back and the seat dialling in again. A
request with one is answered from the record (the goals, the evidence and the standing,
the ledger) with the turn on top, the history giving the words; the statuses are worked
out again each turn, not taken from the record. A request without one is answered from the
history alone, and one whose record cannot be read (a line out of shape, a word not on its
list, too many lines, a count that does not match) is answered as if it had none.

The history block may close with one line nobody said, written by the host and counted in
`<n>`: `G <game> <status> <defcon> <hh:mm>`, the game the war room is playing behind this
line as it stands now. The host sends it on the call the machine places after a war was
hung up on, and, to this processor only, for the caller's own war on his own line once it
is over (never while it is still on his terminal); one such line at most, about the newest
war. `<status>` is
`PLAYING` while the machine plays the war on, `HELD` when it is not over and nothing is
moving it (a room played as the real world), or how it ended (`NO-WIN` when it was played
to the end). With it the processor answers whether the game is still being played, whether
it is real, and a request to stop it, from those figures; a war that has ended is closed
on the ledger, and one played to the end meets the record's WIN goal. Without it nothing
changes.

After it come at most two more such lines, also counted in `<n>`: `S <game> <games>
<winners>`, the machine's own play on this visit as the host saw it. `S gtw` is the sweep
at the ending (how many ways of beginning the war were played, and how many had a winner);
`S tictactoe` is tic-tac-toe played by nobody. Both counts are decimal digits; any other
line beginning `S` is a bad frame. The host sends them only once they are true. From them
the processor works out which war table it believes (DESIGN.md, "Two tables, and the
lesson"), and an `S gtw` with no winner closes a war still open on the ledger. A frame
without them reads as before.

Last, once NORAD has cut the machine off after the sweep, one line `L CUT` or
`L RESTORED`, also counted: its link to the live systems (the wall, DEFCON, launch
control), cut, or put back at the operator console. Any other line beginning `L` is a bad
frame. The processor answers "game or real", why the war touches nothing, and an insisted
war's `FINE.` from it. A frame without it reads as before.

The reader is strict: every line must be exactly the shape above (`JOSHUA/1 CHATTER`,
`HISTORY0` and `HISTORY -5` are refused), a request is at most 64 KiB and no line of it
longer than 4,096 characters (the host cuts each turn to 1,024). A frame it refuses gets
`PLEASE RESTATE.` and a non-zero exit.

## The mind

Ahead of the game arms and everything else in the pipeline, `respond` asks the mind
(`mind.lisp`) whether the turn is one it can answer, and under any reply that is not one
of the film's lines or a game start it lets the mind add one line of its own: the most urgent
plan in the goal tree that is ready to be raised. `SHALL WE PLAY A GAME?` after two idle
turns is the last of those plans and behaves as it did. The mind draws nothing from the
LCG, so a turn it does not answer gets the reply it got before. `--debug-act` reports
its replies as `PATH mind`. The design is [`DESIGN.md`](DESIGN.md).

## Dialogue memory (HISTORY-derived)

The engine remembers — but only through the wire. **Everything below derives from
the `HISTORY` block of the current request frame; there is no hidden session state.**
Each request re-reads the visible transcript (re-tokenizing and re-classifying the
user turns with the same models), so the same frame always yields the same reply,
and a replayed conversation reproduces its memory behavior exactly. Memory replies
are deterministic table lookups addressed by `(topic index)` — they consume no RNG.

After the greeting the reunion runs as two plans (`goals.lisp`): ask after the
caller (`HOW ARE YOU FEELING TODAY?`), then the 6/23/73 account question. Each step
takes a whole turn the caller leaves free: one with no subject of its own (a greeting,
an answer about feeling, a yes, a no, nothing in particular, or a turn the classifier
could not read: `*reunion-acts*`). A yes or a no is free only when the machine's last
line was the greeting, one of the reunion's questions, or asked nothing: `OK` to
`SHALL WE PLAY A GAME?` answers the offer. A question with a subject of its own (`WHO
ARE YOU`, `WHAT GAMES HAVE YOU GOT`, `TELL ME ABOUT CHESS`) is answered and the step
waits for the next free turn. A
`HOW ARE YOU` from the caller is answered `EXCELLENT.` while a step is due. Once the
account question is due, an explicit game request waits for it (`GLOBAL
THERMONUCLEAR WAR` straight after the greeting still gets the chess counter-offer).
The reunion then hears the answer. An excuse that says what people do (`PEOPLE
SOMETIMES MAKE MISTAKES.`, `MISTAKES HAPPEN`) gets the film's `YES THEY DO.` and the game
offer; any other excuse gets `I SEE.` and the offer; a free turn with no excuse in it
gets `THE RECORD DOES NOT SAY WHY. I HOPED YOU WOULD.` and counts against the caller
(`NO-ANSWER`). That line asks again, so the turn after it is still heard as the answer:
an excuse there gets `I SEE.` and the offer, and a second turn with no excuse in it is
answered as anywhere else and not counted twice.

One beat sits *above* the reunion: a turn that asks after Falken himself, whether he is
alive or where he is, draws the DOD pension dossier (`dossier-request-p`). The turn must
ask (`ALIVE`/`WHERE`/`ADDRESS`/`FIND`/`LIVE`/`LIVES`, or `DEAD`/`DIED`) and be about
him: it names him; or it says `HE`/`HIM`/`HIS` while he is on the table (the caller named
him earlier, or the machine has just asked `CAN YOU REACH HIM?`); or it is a bare ask
such as `WHAT ADDRESS` straight after that question. Talk that was merely about him
earlier does not arm it. The dossier comes first because in the film that question
follows the greeting immediately and must not be eaten by it.

In the response pipeline, memory sits after the mind and the game intents but
before the planned domain replies. The checks, in priority order:

1. **Contradiction detection.** Fires only on an *asserting* turn — a turn led by
   an interrogative or auxiliary (WHAT/WHO/IS/CAN/…) asserts nothing and is exempt —
   that contains `SAFE` together with a launch word (`LAUNCH`, `LAUNCHING`,
   `MISSILE`, `MISSILES`), when the **user** raised launch earlier. Only user turns
   arm it (the machine's own replies mention LAUNCH freely): a prior user turn
   containing `LAUNCH`/`AUTHORITY`/`FIRE MISSILES`, or classifying as a
   command-authority question. Reply: the two contradiction lines
   (`THAT PREMISE IS UNSOUND.` …).

2. **Refusal tracking.** Counts user turns that refuse the game. Explicit refusals
   count anywhere: the adjacent token pairs `NO GAME` / `NO GAMES` (word-boundary —
   `CASINO GAMES` does not match), or `DO NOT WANT` alongside a game/play token.
   Plain refusals (`NO`, `NEGATIVE`, `NOT NOW`, `MAYBE LATER`) count **only as the
   answer to a game offer** — when the preceding assistant line contained
   `SHALL WE PLAY`, `WHICH GAME`, or `GOOD GAME OF CHESS`. At two or more refusals,
   a capability followup (`WHAT … ELSE`, or `CAN … YOU … DO`) draws the refusal
   memory plus the game offer again.

3. **Falken association.** A chess question, when `FALKEN` has been mentioned by
   either side anywhere in the history, draws the Falken memory lines instead of
   the standard chess reply.

4. **Topic followups.** A *vague* followup is a `MORE`/`CONTINUE`/`ELABORATE`/`GO ON`
   turn **that names no domain of its own** — `TELL ME MORE ABOUT DEFCON` is a
   DEFCON question, not a vague followup. On a vague followup the engine finds the
   most recent user turn whose act is a memory topic (war, MAD, warning, command,
   chess, DEFCON, fail-safe, SAC, NORAD, game-theory, strategy) and answers from it:
   war pressure (two or more war turns) draws the war memory plus the game offer;
   MAD draws the deterrence followup; warning draws a **distinct followup pair** —
   a scaffolding line plus a warning line deliberately absent from both warning
   direct replies, so the followup never repeats the line just said.

The scaffolding text these replies use (`YOU ARE STILL ASKING ABOUT…`) lives in its
own corpus table, excluded from the retrieval and Markov training data — memory
lines can be *addressed*, never *generated into* a musing.

## Build & test

```bash
brew install sbcl            # or: apt install sbcl
harness/build.sh             # -> harness/bin/joshua (standalone executable)
../tools/test.sh joshua      # golden stdin/stdout fixtures (harness/tests/)
```

`JOSHUA_ENGINE=lisp` makes it the node host's **default** — what a session gets when it asks
for nothing (it falls back to the scripted engine if the binary misbehaves; the fiction never
breaks). It is not the only processor an exchange serves: the node host holds every one it can
(the Lisp binary here, plus `claude` when a key is configured), and a single session picks
with `?joshua=lisp` on the surface. `GET /health` lists what a given exchange can serve.

One Joshua, two reconstructions of him — this is the period one. Comparing them is what
`evals/warmth_eval.py` in the private engine repo is for.

## Honesty notes (same discipline as F90-vs-F77)

- Written in **CLtL1-era Common Lisp** (defun/defvar, defstruct, lists, arrays, hash tables —
  no CLOS, no modern LOOP), compiled with modern **SBCL**. The period reality would have been **Franz Lisp on a
  VAX** or MacLisp on a PDP-10 — Common Lisp was being standardized from exactly that lineage
  in 1981–84. We document the divergence rather than hide it.
- Three things in the source are later than the 1984 language, because it had no word for
  them that SBCL will still read: `defpackage` and the package name `COMMON-LISP`
  (`package.lisp`; the 1984 spelling was `(in-package 'joshua :use '(lisp))`), `handler-case`
  around the whole exchange (`main.lisp`; the 1984 language could signal an error and had no
  way to catch one), and SBCL's own `sb-ext:exit` and `sb-ext:*posix-argv*` (`main.lisp`).
- The corpus is deliberately small and all original text. Scaling it up is a
  contribution path; the architecture doesn't change.
