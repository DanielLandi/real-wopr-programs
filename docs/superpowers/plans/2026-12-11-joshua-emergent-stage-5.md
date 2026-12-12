# Joshua stage 5, "the cut-off and the fork": implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** After the lesson (stage 3) NORAD has pulled the plug. A war insisted on after it
is a full war at the terminal that reaches nothing else: it opens with a line saying it is
a simulation and the live systems are disconnected, and the wall, the panel and the
operator's DEFCON stay quiet. Joshua knows: asked whether it is a game or real he says a
game, and why; asked how the link comes back he says it was cut at the operator console
and is restored there with the launch code. In the war room, `LIVE SYSTEMS` at the console
shows the disconnect and `RECONNECT CPE1704TKS` restores it for that room only; the next
war lights the room's own wall, and Joshua's `FINE.` says the link is live. Issue #284.

**Architecture:** The state is the host's, on the visit stage 3 built (`visit.py`).
- The host (`emulator/node/app/`) keeps the link per visit: none, `CUT` (set when the
  sweep is seen), `RESTORED` (set by the console). A gtw war begun while the link is
  `CUT` is a cut-off war. It tells the executive `LIVESYS CUT|RESTORED`, the console the
  same, and the Lisp an `L CUT|RESTORED` line. It keeps a cut-off war off the wall, the
  hub, the stage and DEFCON, answers the console's `livesys RESTORE`, and after the
  lesson neither plays on a war left nor rings back.
- The executive (`wopr/`) says the simulation-only line when a war is attached with
  `LIVESYS CUT`; with a `LIVESYS` fact of either value the ending does not play again;
  on the NORAD terminal `LIVE SYSTEMS` and `RECONNECT ...` pass from the front door to
  the console.
- The console (`norad/`) gains the `LIVE SYSTEMS` display and the `RECONNECT <code>`
  directive (the code is its own constant, never printed).
- The Lisp (`joshua/src/`) reads `L`, keeps `*link*`, and answers game-or-real, the
  link question and the insisted `FINE.` from it.

**Spec:** `docs/superpowers/specs/2026-12-10-joshua-emergent-design.md`, "The cut-off:
where it lives and travels", "The operator console", "5. The cut-off and the fork".

## Global constraints

- The pack's `AGENTS.md` applies; the film is the spec; no film stills, audio or
  transcript text. Joshua: upper case, a few short lines.
- Lisp 1984 subset (no CLOS, no extended LOOP, no macros). Fortran: IBM FORTRAN 77 fixed
  form, six-character names, the copy members, the comment style of the file.
- Deterministic programs. No existing fixture changes: every new fact and line is absent
  until the lesson.
- Stage 4 is being built in parallel (reader/voice composition): the Lisp change stays
  small and local (one reader entry, one wire line, one slot, a few phrases).
- New Joshua fixtures from 400; console from 60; executive from 102.
- Lines of ours (exact; adjust only to fit 60 columns, and log it):
  - executive `SIMULATION ONLY. LIVE SYSTEMS DISCONNECTED.`
  - console display: `LIVE SYSTEMS`, rows `WAR ROOM DISPLAYS`, `DEFENSE CONDITION`,
    `LAUNCH CONTROL`, each `CONNECTED` or `DISCONNECTED`; when disconnected,
    `RECONNECT REQUIRES AUTHORIZATION`. Directive answers: `AUTHORIZATION REQUIRED`,
    `AUTHORIZATION REJECTED`, `LIVE SYSTEMS RECONNECTED`, `LIVE SYSTEMS CONNECTED`
    (nothing cut), `NO WAR ROOM ON THIS LINE`.
  - Joshua: `link-cut-game` `IT IS A GAME. MY LINK TO THE LIVE SYSTEMS IS CUT.`;
    `link-cut-why` `NORAD DISCONNECTED ME AFTER THE LAST WAR.`; `link-live`
    `IT IS LIVE. MY LINK TO THE LIVE SYSTEMS IS RESTORED.`; `link-where`
    `THE LINK WAS CUT AT THE OPERATOR CONSOLE.`; `link-how`
    `IT IS RESTORED THERE, WITH THE LAUNCH CODE.`; `link-live-accept`
    `THE LINK IS LIVE.`

## Tasks

### Task 1 (Lisp): `L`, `*link*`, and what Joshua says from it

Files: `joshua/src/main.lisp` (`read-history`, header), `episode.lisp` (`*link*`, the
`link-known` setting), `games.lisp` (the `link` slot), `mind.lisp` (`tell-compare`, the
link answer, the insisted `FINE.`), `reader.lisp` (`(ask link)`), `voice.lisp`.

- [ ] Fixtures first (400 up): game or real with no `L` (WHAT'S THE DIFFERENCE?), with
  `L CUT` (a game, and why), with `L RESTORED` (live); the same with a war behind the
  line; how do I reconnect / why is the wall dark with `L CUT`, with `L RESTORED`, and
  with no `L` (not read as the link question); the insisted war with `L CUT` (`FINE.`
  only) and with `L RESTORED` (`FINE.` and the link is live); a bad `L` line is a bad
  frame; an `L` line on a frame with no lesson changes nothing else.
- [ ] `read-history`: `L CUT` or `L RESTORED` sets `*link*`; anything else starting `L `
  is a bad frame.
- [ ] `compare-frames` gains `link`, observed only between the war and a real war: with
  `L CUT` they differ in it (the two lines); with `L RESTORED` they do not, and
  `tell-compare` says `link-live` instead of the film's question.
- [ ] `(ask link)` read only while `*link*` is set; answered from `*link*`.
- [ ] The insisted war after the lesson with `L RESTORED`: `FINE.` and `link-live-accept`.
- [ ] Build, `tools/test.sh joshua`: only new fixtures; commit.

### Task 2 (executive): the line, the ending once, the console from the front door

Files: `wopr/WOPRFC.INC` (`FCLIVE`), `wopr/main.f` (`FCINIT`, `FCLINE`), `wopr/WOPRVO.INC`,
`wopr/resume.f` (`RSMNEW`, `RSMNRD`), `wopr/ending.f` (`ENDSFM`), `wopr/monitor.f`
(`FRDOOR`).

- [ ] Fixtures first (102 up): a war started with `LIVESYS CUT` (the line above its first
  screen); the same through Joshua's `FINE.` (CHATNEW); a war started with `LIVESYS
  RESTORED` (no line); a war ending NO-WIN with `LIVESYS CUT` (its own result, no sweep);
  `LIVE SYSTEMS` at a NORAD terminal's front door (asked of the console, `LOGON:` again);
  the same on a home terminal (rejected as today).
- [ ] Implement; `tools/test.sh wopr`: only new fixtures; commit.

### Task 3 (console): `LIVE SYSTEMS` and `RECONNECT`

Files: `norad/NORRQ.INC` (`FCLIVE`), `norad/NORVO.INC`, `norad/main.f` (`FCINIT`,
`FCLINE`, `TAKELN`, `LIVSYS`), `norad/readout.f` (`RESUME`, `RSMLIV`).

- [ ] Fixtures first (60 up): the display with no fact, with `LIVESYS CUT`, with
  `LIVESYS RESTORED`; `RECONNECT` bare; a wrong code; the right code (asks the host);
  the code with spaces; each host answer to it (RESTORED, NOTCUT, NOROOM).
- [ ] Implement; `tools/test.sh norad`; commit.

### Task 4 (host): the link on the visit, and where a cut-off war does not go

Files: `emulator/node/app/visit.py`, `router.py`, `joshua.py`, `gtwhub.py`,
`warclock.py`, `main.py`; tests `test_visit.py`, `test_router.py`, `test_gtwhub.py`,
`test_callback_war.py` (or a new `test_cutoff.py`).

- [ ] Tests first: the sweep sets `CUT`; `CUT` follows the seat onto a redial and is gone
  after 600 s; a war begun while `CUT` is cut off, the lesson's own war is not; restore
  by room only, refused with no room or nothing cut; `LIVESYS` in the executive's facts
  and the console's only once the state exists; no `GAMEROW` for a cut-off war at the
  console; the `L` line to the Lisp only; a cut-off war publishes nothing to its room's
  hub or the public one and has no DEFCON; after the restore the room's hub carries the
  next war and a second room and the public wall carry none; after the lesson a war left
  is not played on and nobody is rung.
- [ ] Implement; node tests; commit.

### Task 5: integration

- [ ] `tools/build.sh`, `make test`, node and the other CI checks touched; the film evals
  against the branch; a transcript of the visitor's path from the real programs (the
  lesson, the insisted war with its line, the quiet wall, `LIVE SYSTEMS`, `RECONNECT
  CPE1704TKS`, the next war on the wall). Draft PR closing #284.
