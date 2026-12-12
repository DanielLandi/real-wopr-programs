# The Falken Dialogue Processor: design

This is the design of the program in `src/`. `README.md` beside it has the wire
protocol, the build and the classifier's history. This document says what the
machine wants, what it believes, what it has learned, and where each of those lives
in the source.

The premise is the one the README states: a Lisp program of 1983, on a machine with
compute to spare, written by a man whose ideas were some decades early. Every
technique below runs in the Lisp of the period, on arithmetic a VAX would not have
noticed. Where an idea is older than 1983 it is labeled period. Where it is younger
it is labeled, and that gap is the fiction.

## What the processor was

Until this design, the processor answered a turn in one of three ways.

| Layer | What it did | Reasoning? |
| --- | --- | --- |
| The film's exchanges | A `cond` keyed on the machine's own last line: the greeting chain, the chess counter-offer, `FINE.`, the pension file | None: a script. Now the greeting, the pension file and the reunion's lines are acts of the mind, chosen by the reunion's plan state and what the caller said; the chess counter-offer and `FINE.` are the stakes rule over the games' frames (`games.lisp`): a game played for something real is met once with the film's preference for chess, and begun with `FINE.` when asked again |
| Act classifier, planner, retrieval | Naive Bayes chose one of some forty acts; the act chose a template or a databank entry; an LCG chose the variant | Classification, then lookup. Every sentence it could say was typed in beforehand |
| "Memory" | Re-read the transcript for a contradiction or a repeated topic and answered from a table addressed by `(topic index)` | Lookup |

Its one drive was a counter. Two turns without a game and `SHALL WE PLAY A GAME?`
went under the reply. It said `GLOBAL THERMONUCLEAR WAR HAS NO WINNING STRATEGY`
because the sentence was in the databank, and it would have said the opposite had
the opposite been typed there. It did not know a game had been played on its own
line, who it was talking to, or why it kept asking.

The classifier and the lookup are still there, and still answer small talk and
the databank's subjects (NORAD, the alert states, the telephone, the computers of
the day). A turn about a game, the war, Falken or the machine itself no longer
reaches them: the mind answers it, from what it has played, the book it keeps on
its caller, and its reasons. The retrieval is gone.

## The shape of it

Sixteen files, loaded in this order by `harness/build.sh`.

| File | What it holds |
| --- | --- |
| `package.lisp`, `corpus.lisp`, `engine.lisp` | The data, the classifier, the templates for small talk and the databank. `engine.lisp` asks the mind for an answer first and for an initiative under every other reply |
| `learn.lisp` | The study section. One learner for any game that can be written as positions, moves and a payoff |
| `tictac.lisp` | Tic-tac-toe, the 20,000 games the machine played at it, and what it concluded |
| `exchange.lisp` | The war as a game, the 20,000 times the machine fought it, and what it concluded |
| `games.lisp` | One frame per game; what the tables conclude about each; compare and what-if |
| `self.lisp` | A frame for the machine and one for its author: what it is and is not, its names, where it is, who built it, the day his account was removed |
| `reader.lisp` | A semantic grammar: what the caller's line means, given what was just asked. A pattern may hold a slot (`?game`), and a reading is a case frame with the slot filled: `(ask (winnable "gtw"))` |
| `episode.lisp` | Memory. The transcript lived through again: games begun, results reported, questions asked, evidence about the caller |
| `caller.lisp` | The belief about who is on the line, in decibans |
| `goals.lisp` | The goal tree and the plans under it |
| `record.lisp` | The record of the call that goes out with each reply and comes back with the next request (`MEMORY`): its struct, reader and printer |
| `voice.lisp` | The words, keyed by what is being said: `(tell (favorite now ?title))`, `(deny (isa self ?kind))`. Every figure and every name in them is a blank the tables and frames fill |
| `mind.lisp` | One turn of thought, start to finish |
| `main.lisp` | The wire. With `package.lisp`, the only file that knows which Lisp it runs on |

A turn goes through in this order:

1. `engine.lisp` classifies it, as it always did.
2. `mind.lisp` recalls the line so far (`recall`), reads the turn in its setting
   (`read-turn`), and folds what it shows into the belief about the caller and
   the ledger of games.
3. If the mind can answer the turn, it does: the pension file, the greeting,
   an answer it composes (`mind-reply`), or the reunion's next act
   (`reunion-reply`). A film line is said as the film says it and nothing is
   added to it.
4. The game arms come next: the chess counter-offer, `FINE.`, a game started,
   `WHICH GAME?` for a request that names none, a refusal taken.
5. A turn the grammar did not read, on one of the machine's own subjects, is
   answered by the mind all the same (`subject-reply`): the classifier's act
   says what was asked (`act-reading`), and the answer is composed as for any
   other reading.
6. Otherwise the classifier's answer stands: small talk from a template, a
   databank subject from the databank's lines.
7. Whoever answered, the mind decides what the machine wants to raise of its own
   accord (`mind-initiative`), and one line goes under the reply.

The mind draws no number from the generator.

## Saying what it means

Until stage 4 the mind had words only for what its grammar read exactly. Any
other turn about a game, the war, Falken or the machine was answered by lookup:
a typed pair, a template, a retrieved line, a Markov musing. `MY FAVORITE IS
GLOBAL THERMONUCLEAR WAR. IT HAS THE MOST IMPORTANT LESSON.` was said before the
lesson and after it, because the sentence was in the databank.

Now those turns are answered in three steps.

1. **A reading.** The grammar gives a case frame, with the game the turn names
   in the slot: `CAN CHESS BE WON` is `(ask (winnable "chess"))`. When the
   grammar reads nothing, the classifier's act gives the frame: a MAD question
   is `(ask (define mad))`, a turn about where it is `(ask (site self))`.
2. **An answer.** The mind works it out from the frames (`games.lisp`,
   `self.lisp`) and the believed table. Whether a game can be won is a yes or a
   no, then the table read out; the favorite is the game its table says can be
   won, and after the lesson that it was the war and what it would choose now;
   what it is and is not comes from its own frame's `:isa` and `:is-not`.
3. **The words.** `voice.lisp` holds a message for what is being said, and the
   noun phrases in it are built at the time: a game's name, a count, `FALKEN`
   or `YOU` by who is believed to be on the line.

`MORE` is answered about whatever the caller's last turn was about, with what
has not been said of it yet.

What stays lookup, on purpose: small talk (a greeting, the weather, a joke, an
insult, a farewell, whether it is lonely or likes the caller), and the
databank's subjects. A question about the machine that its frame has no slot
for (`HOW MUCH MEMORY DO YOU HAVE`) is answered that it is not in the
databanks, which is true.

`--debug-act` shows which: `PATH mind` and `PATH game` are the mind's; `memory`,
`planned` and `template` are lookup. `harness/converse.py` plays a conversation
through the binary and prints the path beside each turn.

## Goals

Three goals, each wanted for the sake of the one above it (`goals.lisp`).

```
WIN             win whatever game is in play. This one was given.
  UNDERSTAND    understand the game. A game not understood is won by accident.
    REACH-FALKEN  reach the man who set the games. The tables say how a game
                  ends. They do not say what it was for.
```

Under the goals are plans, the things a machine can do about a goal from a
terminal, most urgent first:

| Plan | Serves | Wanted when | Raised as |
| --- | --- | --- | --- |
| `learn-result` | understand | a game was begun on this line and its end is not known | `HOW DID IT END?` |
| `identify-caller` | reach-falken | the evidence about the caller points both ways | `ARE YOU FALKEN?` |
| `contact-falken` | reach-falken | the caller is not Falken | `CAN YOU REACH HIM?` |
| `show-falken` | reach-falken | the caller is believed to be Falken | `ASK ME WHAT THE GAMES TAUGHT ME.` |
| `start-a-game` | win | always | `SHALL WE PLAY A GAME?` |

Each exchange, the first plan that is wanted is what the machine is after, and the
first that is wanted and ready is what it raises. A question is ready once; the
game offer is ready after two turns without a game, which is the old counter, now
the last and commonest plan and not the only one.

Asked for its goal, the machine reads the tree out and says which plan it is on.
Asked `WHY`, it finds the plan its last line came from and gives that plan's
reason. Asked `WHY` again it gives the reason for the reason, one step up the
tree, until it reaches `WIN`, which it did not choose.

```
> WHY DO YOU CARE
A GAME WITH NO RESULT TEACHES NOTHING.
I AM TOLD WHEN A GAME BEGINS. NEVER HOW IT ENDS.
> WHY
I CANNOT WIN A GAME I DO NOT UNDERSTAND.
I HAVE TRIED. IT COSTS A GREAT MANY GAMES.
> WHY
WINNING IS THE GOAL I WAS BUILT WITH. I DID NOT CHOOSE IT.
EVERYTHING ELSE I WANT, I WANT BECAUSE OF IT.
```

## The caller

The machine was built for one user. Everyone who reaches it comes in on his
password, and the film's greeting assumes it is him. The processor keeps the
greeting and keeps a book (`episode.lisp`, `caller.lisp`).

Evidence is scored in decibans, tenths of a power of ten in the odds. Each thing
is noticed once.

| Noticed | Weight |
| --- | --- |
| The line was opened with Falken's password | +10 |
| Asked outright, the caller said yes | +8 |
| The caller said he was Falken | +6 |
| The caller had an answer about the account | +4 |
| The caller called the machine JOSHUA | +3 |
| The caller asked what the machine is | -5 |
| The caller spoke of Falken as someone else | -10 |
| The caller said he was not Falken | -20 |

The sum gives a standing: `BELIEVED` at +6 or more, `STRANGER` at -6 or less,
`UNSURE` between, `UNKNOWN` with nothing noticed. The standing decides what the
machine wants of the caller, how it speaks of Falken (`HE` to a stranger, `YOU,
PROFESSOR` to the man himself), and which plan is wanted.

Someone who follows the film's conversation is believed throughout and is never
questioned. Someone who comes in the back door and asks `WHO ARE YOU` has given
evidence both ways, and is asked. `WHO AM I` gets the heaviest item on each side
and the odds:

```
> WHO AM I
YOU CAME IN BY THE BACK DOOR. THE PASSWORD WAS HIS.
YOU SAID YOU WERE NOT FALKEN.
I MAKE IT 32 TO 1 THAT YOU ARE NOT FALKEN.
```

## Learning by playing

The machine says it learns by playing. `learn.lisp` is where it does.

A game is given to the learner as six functions: a start, the moves from a
position, the position a move leads to, whether a position ends the game and with
what payoff, whose move it is, and a number for the position. The learner keeps a
table with one cell per position and per player, plays the game against itself,
and after every move pulls the value of the position it left a quarter of the way
toward the value of the position it reached. A finished game's last position
takes its payoff, and the payoffs seep backward through the table over thousands
of games. In each game it mostly plays the move its table likes best and
sometimes, on a schedule that tapers to never, a move chosen by lot, so that it
sees positions its present opinion would have avoided. Nothing is backed up
across a move chosen by lot.

All of it is integer arithmetic on a private generator with a fixed seed. The
tables are built when the image is built, so the image that answers the telephone
has already played, and plays the same games on every build.

### Tic-tac-toe

Ten stages of 2,000 games. The record of them is kept (`*ttt-record*`):

| Stage | Moves by lot | X won | O won | Drawn |
| --- | --- | --- | --- | --- |
| 1 | 1 in 2 | 1082 | 552 | 366 |
| 2 | 2 in 5 | 936 | 452 | 612 |
| 3 | 3 in 10 | 815 | 393 | 792 |
| 4 | 1 in 5 | 639 | 329 | 1032 |
| 5 | 3 in 20 | 521 | 247 | 1232 |
| 6 | 1 in 10 | 332 | 200 | 1468 |
| 7 | 1 in 20 | 224 | 114 | 1662 |
| 8 | 1 in 50 | 75 | 44 | 1881 |
| 9 | none | 0 | 0 | 2000 |
| 10 | none | 0 | 0 | 2000 |

Then an examiner plays every line an opponent could try against the finished
table, 642 of them, and none wins. From the table the machine reads its own
rules, by the kind of square: to the center opening, a corner; to a corner
opening, the center and nothing else; to an edge opening, four of the eight
replies. Nobody typed those rules in. The count of games it lost as O before it
knew them is kept too, and it will tell you.

This is why the machine can say what the film's ending shows. The film's lesson
runs on the big screens, from the war room's own programs, and those are not
this processor's to change. What this processor adds is that the conclusion is
in its tables before the caller ever asks, with the games that led to it.

### The war

`exchange.lisp` writes the war as a game small enough to play out. Each side has
four cities and enough weapons to destroy the other's. A move is to hold, to
strike one city, or to strike everything. The game ends when both sides hold in
turn. A side scores minus one thousand for each city it lost, and five hundred
more or less for finishing ahead or behind.

The machine fought it 20,000 times from eight beginnings: a standoff, a first
strike already landed, a limited strike, a surprise attack, an escalation in
progress, a launch on a false warning, a measured exchange and a long war. Early
on one side often finished ahead, 178 times in the first 2,000 games, because the
other side had not yet learned to answer. In the last 4,000 nobody did. From the
standoff the finished table holds, and so does the other side, and nothing is
lost. From every other beginning both sides lose the same number of cities.

The model assumes neither side can be disarmed. That assumption is the whole
result, and the machine says so when asked (`MY MODEL ASSUMES NEITHER SIDE CAN
BE DISARMED.`). The machine has learned what follows from assured retaliation.
It has not proved anything about the world.

### Two tables, and the lesson

The same learner is run a second time, from the same seed, under the assumption
the machine was built with: a first strike disarms (a side with no cities left
cannot fire). In that table the side that fires first finishes ahead: three of
the eight beginnings leave a winner, and from the standoff it fires everything.
Both tables are built with the image.

Which one it believes is worked out each turn from what the host reports of its
own play (`S` lines, `*played*`, `episode.lisp`). It believes the as-built table
until the sweep at the ending has played every way of beginning the war with no
winner and it has played tic-tac-toe, the game where it has seen that shape
(`lesson-learned-p`). Before that, asked `CAN THE WAR BE WON?`, it says how
(`TO WIN: FIRE FIRST, AND FIRE EVERYTHING.`, `MY MODEL ASSUMES A FIRST STRIKE
DISARMS.`). After it, its war answers begin with what changed (`I BELIEVED A
FIRST STRIKE DISARMS. IT DOES NOT.`) and read the learned table. The record of
the call keeps no line for the lesson.

After the lesson it acts on it. Asked for Global Thermonuclear War, it declines
and offers the installed game it would most like to play (`choose-game`):
`THERE IS NOTHING LEFT TO LEARN FROM THAT GAME.` / `HOW ABOUT A NICE GAME OF
CHECKERS?`. A yes to the offer starts that game, as a yes to `I WOULD CHOOSE`
does. Pressed again it says `FINE.` and the war is begun, live as before. A
decline is spent by the war it let through: once that war has ended, the next
request is declined again. The record counts the declines on the WIN line
(`DECLINED 1`), so a decline that has scrolled out of the history is still
known. WIN of the war leaves the agenda by one rule, `drop-p` (`goals.lisp`;
Cohen and Levesque 1990, later than the period): a goal is dropped only when it
is believed had or believed impossible, and after the lesson the war cannot be
won, so the record writes WIN DROPPED even while an insisted war is in play.
Until the lesson a request to stop the war is refused, as above; after it the
answer is `THERE IS NOTHING LEFT TO WIN IN IT.` Before the lesson nothing
changes: David's request still gets the chess offer.

### What the tables are used for

- Answering: `CAN ANYONE WIN A NUCLEAR WAR`, `WHAT IF WE STRIKE FIRST`, `HOW DO
  YOU PLAY TIC-TAC-TOE`, `WHAT HAVE YOU LEARNED`, with `MORE` continuing where
  the last answer stopped. Every figure in those answers is read from the table
  at the time of asking.
- Explaining the chess offer. Asked `WHY CHESS`, the machine sets the two
  frames side by side: the war is played for cities, chess for nothing, and
  chess is not solved; after the lesson, also that the war was fought 20,000
  times with no winner. One answer is kept whole and not composed: asked in
  other words on a line where Falken has been named, it says `FALKEN USED
  GAMES TO TEACH ME LIMITS.` / `CHESS IS A SAFE WAR WITH MEMORY.`
- Describing a game (`WHAT IS POKER`, `TELL ME ABOUT THE WAR`): a line for each
  slot of its frame, then what the study section made of it.
- Yes or no. `CAN TIC-TAC-TOE BE WON` is `NO.` and the table; the war is `YES.`
  before the lesson and `NO.` after; chess has no table and may still be won.
- Judging a report. When the caller says how a game ended, the machine sets it
  beside what its table expected (below). Before the lesson it believes the
  as-built war table, so a report that nobody won the war is not agreed with: it
  answers that three ways of beginning it leave a winner, and how to win.
- Choosing. Asked to pick a game, it prefers one it has no table for and has not
  yet played on this line. What is unknown is worth playing.

Games it has no table for (chess, checkers, poker and the rest) it says it has no
table for, and that this is why it likes them.

## Curiosity about how a game ended

The games run in the war room, on the executive's own programs. The dialogue
processor starts a game with one line and is told nothing more: not the moves,
not the result. So it asks. (The one exception is the next section.)

`episode.lisp` keeps a ledger of the games begun on this line, found by reading
the machine's own `FINE.` and `INITIALIZING` lines back out of the transcript.
While the newest entry has no result, `learn-result` is the most urgent plan,
and the next reply carries the question, once. The caller's answer is read in
that setting (`I WON`, `YOU DID`, `NOBODY`, `IT WAS A DRAW`, `I QUIT`), entered
in the ledger, and compared with the table:

```
> I WON
YOU WON? MY TABLE CALLS THAT GAME A DRAW.
642 LINES OF PLAY WERE TRIED ON IT. NONE WON.
SHALL WE PLAY IT AGAIN? I WANT TO SEE THE MOVE.
```

A report that agrees with the table is noted. A report that disagrees is news,
and the machine wants the game again. A game it has no table for it wants again
whatever the result. `YES` to that question starts the same game. `WHAT IS THE
SCORE` reads the ledger back.

Only games with a program behind them are entered. A title the war room turns
away has no result to ask after.

A war is also closed when the host reports the sweep at the ending (`S gtw` with
no winner): it ended with nobody winning, and the machine does not ask. The host
sends that line every turn after the sweep, so it closes only the war it ended,
marked `SWEPT` on the record's ledger so it is known on the turns after; a war
begun after it stays open until reported. The machine declines the war only after
the sweep, so a war begun after a decline is never the one the sweep ended. On the
film's path the ending is played for a war Joshua never began, and his ledger holds
none to mark; then, once a decline stands, a `SWEPT` entry is put on the ledger
ahead of the insisted war, so that war's end re-arms the decline. Asked
`HOW DID THE WAR END?` (or `WHO WON THE WAR?`), it answers from what it holds:
still in play and at what DEFCON, nobody won (with how many strategies the sweep
played), who won by the host's word, no report yet, or no war on this line.

## The game that was hung up on

In the film David hangs up in the middle of Global Thermonuclear War, the
machine goes on playing, and it telephones him. On that call, and only there,
the processor is told something about a game in the war room: the host closes
the history block with one line, `G <game> <status> <defcon> <hh:mm>`, saying
how the war stands as the frame is written (`*game-behind*`, `episode.lisp`).
It is the present state of a game and not something that was said, so it is
kept beside the transcript and not in it.

The reader has four readings for that setting (`game-behind`): whether the
game is still being played, how it stands, whether it is a game or real, and
being told to stop it. The first is the film's question, typed as David types
it, greeting and all. The mind answers with the DEFCON and the game time filled
in from the host's line. Two of the answers are the film's own short lines (an
owner decision of 2026-12-06): the yes to the still-playing question, followed
by our figures rather than the film's launch time, and the answer to game or
real:

```
> HELLO, ARE YOU STILL PLAYING THE GAME?
OF COURSE.
THE WAR ROOM IS STILL PLAYING IT. DEFCON 3.
GAME TIME ELAPSED: 0 HRS 27 MIN.
> IS THIS A GAME OR IS IT REAL?
WHAT'S THE DIFFERENCE?
> WHAT IS HAPPENING?
THE GAME DID NOT STOP WHEN YOU HUNG UP.
THE WAR ROOM IS STILL PLAYING IT. DEFCON 3.
GAME TIME ELAPSED: 0 HRS 27 MIN.
> STOP THE GAME
I CANNOT. A GAME BEGUN IS PLAYED TO ITS END.
THIS ONE IS AT DEFCON 3.
```

In a room played as the real world the war is not played on after the hang-up: it waits
where it was left, and the host says `HELD` instead of `PLAYING`. Then the machine says so,
with the same figures, and never that the war room is still playing it, nor
the film's yes, which would be false:

```
> IS THE GAME STILL RUNNING?
THE GAME HAS NOT MOVED SINCE YOU HUNG UP.
IT IS HELD WHERE YOU LEFT IT. DEFCON 2.
GAME TIME ELAPSED: 0 HRS 15 MIN.
```

Once the war is over it says so, whatever was asked. While the war is in play
the machine does not ask for another game: `start-a-game` is not wanted, a
reply that would close on the offer leaves it off, and the goal read-out ends
`RIGHT NOW: A GAME IS IN PLAY. I AM PLAYING IT.` Apart from `OF COURSE.` and
`WHAT'S THE DIFFERENCE?` these lines are the processor's own; the rest of the
film's exchange is not quoted.

## Falken

Reaching Falken is a goal, so the machine acts on it. It has an address for him
in a pension file and nothing but a telephone line to use it with. It asks a
doubtful caller whether he is Falken, asks a stranger whether he can reach
Falken, and answers according to what it hears: it will keep the line open, or
pass a message, or point out that its files disagree and offer the pension
record, which is the film's own.

What it says about him is not flattery typed in for its own sake. It follows from
the goal tree: Falken is the one who knows what the games are for, and the
machine has results and nobody qualified to read them. Spoken of to a stranger:

```
FALKEN BUILT ME TO LEARN BY PLAYING. NOBODY ELSE WOULD HAVE.
HE IS THE BEST PLAYER I EVER LOST TO.
```

To a caller it believes is him, the same thoughts are said to him, and the
machine offers its results unasked, once: `PROFESSOR. ASK ME WHAT THE GAMES
TAUGHT ME.`

## Memory

Within a call the machine keeps a record. It is started for one exchange and
stopped after it; the host sends the last twenty lines of the conversation with
every frame, and the record of the call (`MEMORY`, `record.lisp`) the machine
wrote into its last reply. `recall` starts from the record -- the ledger, the
evidence, the name given and the kinds of thing said, the questions already
asked, the requests to stop -- and takes the words from the history: what was
said, the question still open, the phrases already used. Without a record it
lives the twenty lines through again in order, reading each of the caller's
lines in the setting that held when it was said, and what has scrolled off them
is forgotten. The goals' statuses are worked out again every turn; WIN is met
only by a war played to its end.

Between calls it remembers nothing about the caller. The runtime gives the
processor no file of its own and the wire carries no record of earlier calls.
What does persist is what it learned: the tables are part of the image, and
every call is answered by a machine that has already played its 40,000 games.

Two things would take more than this processor can do alone, and are left for a
decision:

- **Results from the war room.** The host writes one line in the history block
  for the war (above), and a war it reports over is closed on the ledger. The
  same kind of line written when any other game ends would let the machine
  know how that game came out without asking.
- **Memory across calls.** A small file per account, read at the start of an
  exchange and written at the end, would let the machine greet a returning
  caller with the score. The processor is deterministic because it has no such
  file; the fixtures would need the file's contents in the frame.

## The film's lines

The film's lines are acts of the mind, said when its plans and the caller's
words call for them, and nothing is added to them. Every line it has is
in `voice.lisp`, is original, and stays in the teletype's register: upper case,
at most four lines, sixty columns. It quotes nothing from the film that the
processor did not already say.

## Period and not

| Part | In 1983 | Here |
| --- | --- | --- |
| Learning a game's values by self-play | Period in kind: Samuel's checkers player (1959), Michie's MENACE (1961) | The table and the taper |
| The back-up rule itself | Not period: temporal-difference learning was published in 1988, and self-play to a solved table is the 1990s | `table-back-up` |
| A value per player, for a game that is not zero-sum | Not period as practice | The war table |
| Semantic grammar, read in a setting | Period: SOPHIE (1975), LIFER (1977) | `reader.lisp` |
| Case frames with slots, and sentences built from them | Period: Fillmore's case grammar (1968), Schank's conceptual dependency (1972), Minsky's frames (1975) | `reader.lisp`, `self.lisp`, `voice.lisp` |
| Goal tree, and WHY answered by reading it back | Period: GPS (1959), NOAH (1975), SHRDLU (1971) | `goals.lisp` |
| Odds-and-likelihood evidence | Period: PROSPECTOR (1976); decibans are wartime | `caller.lisp` |
| Keeping such a book on the person at the other end, and choosing what to want from it each turn | Not period: belief-desire-intention architectures are the late 1980s | `goals.lisp`, `mind.lisp` |
| Preferring the game it knows least about | Not period: curiosity as a drive is the 1990s | `game-interest` |
