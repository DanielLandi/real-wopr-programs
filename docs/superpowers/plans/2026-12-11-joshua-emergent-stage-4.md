# Joshua stage 4, "it says what it means": implementation plan

**Goal:** A question about games, the war, its author or Joshua itself is answered by the
mind, from frames, tables and goals, in a sentence made for the question. Lookup (the
typed pairs, the templates, the memory lines, the musing) answers small talk and the
databank's own subjects (NORAD, DEFCON, SAC, the telephone, passwords) and nothing else.
Retrieval answers nothing after this stage and is removed.

**Done when:** the fifteen read conversations (the ten in `real-wopr/evals/conversations`
and five on war, games, itself and its author), played with `joshua/harness/converse.py`,
show no turn about those four subjects on `memory`, `planned` or `template`.

**Spec:** `docs/superpowers/specs/2026-12-10-joshua-emergent-design.md`, "4. It says what
it means", and "Messages" under "Data structures". Issue #286.

## Architecture

- **The reader binds slots** (`reader.lisp`). A symbol in a pattern that begins with `?`
  is a slot: it takes the words that name a game (a title of any length, `THE WAR`,
  `NUCLEAR WAR`, `A REAL WAR`) and binds the game's id. A reading is a case frame with
  the slots in it, `(ask (winnable ?game))`, and `read-turn` hands it back filled:
  `(ask (winnable "gtw"))`. A slot the pattern did not place is filled from the games the
  turn names, in order, and `it` when it names none (the mind then looks at the line so
  far). This replaces `binds-games-p` and the titles hung on the end of a reading.
- **What a turn is about, when the grammar cannot say what it asks.** The classifier
  still says the subject. `*act-readings*` gives the case frame for each act on the
  machine's own subjects (`identity` is `(ask (name self))`), so no such act reaches a
  template or a typed pair.
- **Frames for itself and its author** (`self.lisp`, new): the slots the answers are
  read from (name, what the name stands for, kind, site, maker; the author's title, the
  date his account was removed, the file held on him).
- **The voice is keyed by message** (`voice.lisp`). `*messages*` maps a message, a case
  frame such as `(tell (maker self))` or `(affirm (isa self ?kind))`, to its words. A
  slot in the words is filled with a noun phrase built from a frame: a game by its
  frame's name, the author as `FALKEN` or `YOU` by who is believed to be on the line, a
  number from a table. The film's lines are the words for their messages
  (`(greet author)`, `(ask wellbeing)`, `(prefer chess)`), byte for byte. The older
  table-reading phrases keep their names in `*phrases*`; `speak` takes either.
- **The mind composes** (`mind.lisp`): `frame-reply` for a case frame the grammar read,
  `subject-reply` for one the act gave, and three more turns in `game-request-reply`
  (a game asked for by no name, a yes to the offer, a refusal of it).

## Lines

Upper case, at most 60 columns, at most four lines, flat. A line that was good stays:
the words move from the corpus to the message that says them, with the author's name
and the figures filled from frames and tables. Every film line is unchanged.

## Tasks

Each leaves `make test` green; every changed fixture is read and listed in
`~/Documents/real-wopr-overnight/2026-12-11/joshua-stage4-fixture-changes.md`.

1. **Slots and case frames.** `?game` in the matcher, `bind-reading`, the four
   game-bound readings as case frames, `frame-reply` in the mind. No reply changes.
2. **Messages.** `*messages*`, `speak` on a message, `noun-phrase`, `self.lisp`; the
   film's lines move to their messages. No reply changes.
3. **Games and the war.** `describe`, `winnable` (yes or no first), `winning-move`,
   `favorite`, the games it knows, why chess (the stakes, read from the frames), which
   game, a refusal, stopping, a what-if it cannot play out, mutual assured destruction
   from the believed table, `MORE` after any of them. Their typed pairs, templates and
   memory lines go.
4. **Itself and its author.** Name, kind, site, maker, purpose, structure, language,
   how it learns and plays, what it does alone, how it is; why the name, why it was
   built. Their templates and typed pairs go, and retrieval with them.
5. **New fixtures** from 500, the docs (`README.md`, `DESIGN.md`, `README.lisp`), the
   read conversations before and after.

## Review focus

- No film line changes, on David's path or off it (E02, E04, E05, E07, E08).
- A composed line that reads worse than the line it replaced is a defect in the
  composition.
- The mind draws no number from the generator: a small-talk turn is answered in the
  same words as before.
