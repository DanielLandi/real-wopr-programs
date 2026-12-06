// The readout on the cabinet, read back off its dots. The film's insert shows
// GAME / TIME REMAINING / hours / minutes and seconds in a ruled box; the
// launch code is ten characters that resolve one at a time to CPE1704TKS; the
// ending is tic-tac-toe, every strategy's winner NONE, and A STRANGE GAME.

import test from "node:test";
import assert from "node:assert/strict";
import { FONT_5X7 } from "./font5x7.ts";
import { CODE, lockin } from "./lockin.ts";
import {
  CODE_SCALE, CODE_TOP, COLS, LINE_TOPS, MARK_SCALE, RESOLVE_MS, ROWS, SWEEP_TOPS,
  PROGRAM_PITCH, centred, draw, lit, markAt, nameLines, resolved, spoken, wrapLines,
} from "./readout.ts";

/** The character whose glyph is drawn at (x0, top), or "?" if none is. */
function charAt(grid, x0, top, scale) {
  for (const [ch, glyph] of Object.entries(FONT_5X7)) {
    let same = true;
    for (let gy = 0; gy < 7 && same; gy++) {
      for (let gx = 0; gx < 5 && same; gx++) {
        const want = glyph[gy][gx] === "#" ? 1 : 0;
        for (let d = 0; d < scale * scale && same; d++) {
          const x = x0 + gx * scale + (d % scale);
          const y = top + gy * scale + Math.floor(d / scale);
          if (grid[y * COLS + x] !== want) same = false;
        }
      }
    }
    if (same) return ch;
  }
  return "?";
}

/** Read `length` characters of a centred line. */
function read(grid, top, scale, length) {
  const pitch = 5 * scale + (scale === 1 ? 1 : 6);
  const x0 = centred("x".repeat(length), scale);
  let out = "";
  for (let c = 0; c < length; c++) out += charAt(grid, x0 + c * pitch, top, scale);
  return out;
}

const ink = (grid) => grid.reduce((n, v) => n + v, 0);

test("idle, the readout is dark; when a game starts its box draws on as in the film", () => {
  assert.equal(lit({ view: "idle" }), false);
  assert.equal(ink(draw({ view: "idle" }, 0)), 0);

  const game = { view: "time", impact: "23:14" };
  assert.equal(lit(game), true);
  // the top and bottom rules first, left to right...
  const early = draw(game, 0, 0.25);
  const rule = (grid, y, x) => grid[y * COLS + x];
  assert.equal(rule(early, 6, 20), 1, "the top rule has not started");
  assert.equal(rule(early, ROWS - 7, 20), 1, "the bottom rule has not started");
  assert.equal(rule(early, 6, COLS - 20), 0, "the top rule is already complete");
  assert.equal(rule(early, ROWS / 2, 6), 0, "a side is drawn before the rules");
  // ...then the sides, top to bottom, and nothing is written until the box is whole
  const later = draw(game, 0, 0.75);
  assert.equal(rule(later, 6, COLS - 20), 1);
  assert.equal(rule(later, 30, 6), 1, "the sides have not started");
  assert.equal(rule(later, ROWS - 30, 6), 0, "the sides are already complete");
  assert.equal(read(later, LINE_TOPS[0], 2, 4).trim(), "", "text before the box is whole");
  const whole = draw(game, 0, 1);
  assert.equal(rule(whole, ROWS - 30, 6), 1);
  assert.equal(read(whole, LINE_TOPS[0], 2, 4), "GAME");
  // the cursor moves along the bottom: same ink, different place
  const moved = [1, 2, 3, 4, 5].map((c) => draw(game, c));
  assert.ok(moved.some((g) => g.some((v, i) => v !== whole[i])), "the cursor never moves");
  for (const g of moved) assert.equal(ink(g), ink(whole));
});

test("a running game shows the film's four lines, counting down", () => {
  const grid = draw({ view: "time", impact: "23:14" }, 0);
  assert.equal(read(grid, LINE_TOPS[0], 2, 4), "GAME");
  assert.equal(read(grid, LINE_TOPS[1], 2, 14), "TIME REMAINING");
  assert.equal(read(grid, LINE_TOPS[2], 2, 6), "00 HRS");
  assert.equal(read(grid, LINE_TOPS[3], 2, 14), "23 MIN  14 SEC");
  const next = draw({ view: "time", impact: "23:13" }, 0);
  assert.equal(read(next, LINE_TOPS[3], 2, 14), "23 MIN  13 SEC");
});

test("the exchange's own time to impact (whole minutes) fills the same four lines", () => {
  // what gtwfeed.py sends: "27 MIN", then "24 MIN", ... down to "03 MIN"
  const grid = draw({ view: "time", impact: "27 MIN" }, 0);
  assert.equal(read(grid, LINE_TOPS[0], 2, 4), "GAME");
  assert.equal(read(grid, LINE_TOPS[1], 2, 14), "TIME REMAINING");
  assert.equal(read(grid, LINE_TOPS[2], 2, 6), "00 HRS");
  assert.equal(read(grid, LINE_TOPS[3], 2, 14), "27 MIN  00 SEC");
  assert.equal(read(draw({ view: "time", impact: "03 MIN" }, 0), LINE_TOPS[3], 2, 14), "03 MIN  00 SEC");
  assert.equal(read(draw({ view: "time", impact: "75 MIN" }, 0), LINE_TOPS[2], 2, 6), "01 HRS");
  // between two messages the seconds count down, as the film's do
  assert.equal(read(draw({ view: "time", impact: "27 MIN", since: 1 }, 0), LINE_TOPS[3], 2, 14), "26 MIN  59 SEC");
  assert.equal(read(draw({ view: "time", impact: "27 MIN", since: 2 }, 0), LINE_TOPS[3], 2, 14), "26 MIN  58 SEC");
  assert.equal(read(draw({ view: "time", impact: "00 MIN", since: 9 }, 0), LINE_TOPS[3], 2, 14), "00 MIN  00 SEC");
  assert.equal(spoken({ view: "time", impact: "27 MIN" }), "GAME TIME REMAINING 00 HRS 27 MIN  00 SEC");
});

test("the launch code resolves a character at a time and ends CPE1704TKS", () => {
  let resolvedBefore = 0;
  // What the game sends at each DEFCON of David's war (games/gtw `CODE n`).
  for (const [defcon, code] of [[4, 2], [3, 5], [2, 8], [1, 9]]) {
    const { locked } = lockin({ defcon, status: "PLAYING", code });
    assert.equal(locked, code);
    const a = read(draw({ view: "code", locked, epoch: 1 }, 0), CODE_TOP, CODE_SCALE, 10);
    const b = read(draw({ view: "code", locked, epoch: 2 }, 0), CODE_TOP, CODE_SCALE, 10);
    assert.ok(!a.includes("?") && !b.includes("?"), `unreadable: ${a} / ${b}`);
    // a resolved character stands still and is the code's; the rest keep spinning
    const steady = [...a].filter((ch, i) => ch === b[i] && ch === CODE[i]).length;
    assert.ok(steady >= locked, `DEFCON ${defcon}: ${steady} steady, ${locked} resolved`);
    assert.ok(locked > resolvedBefore, `DEFCON ${defcon} resolved nothing new`);
    resolvedBefore = locked;
    // (over a few epochs: one spinning character can land on the same
    // letter twice running)
    const texts = new Set([1, 2, 3, 4, 5].map((epoch) => read(draw({ view: "code", locked, epoch }, 0), CODE_TOP, CODE_SCALE, 10)));
    if (locked < 10) assert.ok(texts.size > 1, `DEFCON ${defcon}: nothing is spinning`);
  }
  for (const epoch of [0, 7, 99]) {
    assert.equal(read(draw({ view: "code", locked: 10, epoch }, 0), CODE_TOP, CODE_SCALE, 10), "CPE1704TKS");
  }
  assert.equal(spoken({ view: "code", locked: 10, epoch: 0 }), "CPE1704TKS");
});

test("the code comes up unresolved and resolves a character at a time", () => {
  assert.equal(resolved(10, 0), 0);
  assert.equal(resolved(10, RESOLVE_MS), 1);
  assert.equal(resolved(10, RESOLVE_MS * 4.5), 4);
  assert.equal(resolved(10, RESOLVE_MS * 60), 10);
  assert.equal(resolved(8, RESOLVE_MS * 60), 8, "resolved more than the feed says are found");
  assert.equal(resolved(10, -500), 0);
});

test("tic-tac-toe is one board, drawn as the terminal's game stands", () => {
  const board = [..."XXOOOXXOX"];
  const grid = draw({ view: "board", board }, 0);
  board.forEach((cell, i) => {
    const [x, y] = markAt(i);
    assert.equal(charAt(grid, x, y, MARK_SCALE), cell, `square ${i}`);
  });
  const opening = draw({ view: "board", board: [..."    X    "] }, 0);
  [0, 1, 2, 3, 5, 6, 7, 8].forEach((i) => assert.equal(charAt(opening, ...markAt(i), MARK_SCALE), " ", `square ${i}`));
  assert.equal(charAt(opening, ...markAt(4), MARK_SCALE), "X");
  // the board's own rules are there even when it is empty
  assert.ok(ink(draw({ view: "board", board: Array(9).fill(" ") }, 0)) > ink(draw({ view: "verdict" }, 0)) / 2);
});

test("the sweep names a strategy, then its winner: NONE", () => {
  const named = draw({ view: "sweep", name: "USSR FIRST STRIKE", none: false }, 0);
  assert.equal(read(named, SWEEP_TOPS.strategy, 1, 9), "STRATEGY:");
  assert.equal(read(named, SWEEP_TOPS.name[0], 2, 10), "USSR FIRST");
  assert.equal(read(named, SWEEP_TOPS.name[1], 2, 6), "STRIKE");
  assert.equal(read(named, SWEEP_TOPS.winner, 1, 7), "WINNER:");
  assert.equal(read(named, SWEEP_TOPS.none, 2, 4).trim(), "", "decided before it was played");
  const decided = draw({ view: "sweep", name: "USSR FIRST STRIKE", none: true }, 0);
  assert.equal(read(decided, SWEEP_TOPS.none, 2, 4), "NONE");
  // a short name stands on one line; the table's punctuation is drawn
  const short = draw({ view: "sweep", name: "U.S. DOMESTIC", none: true }, 0);
  assert.equal(read(short, SWEEP_TOPS.name[1], 2, 13), "U.S. DOMESTIC");
  assert.deepEqual(nameLines("NATO / WARSAW PACT"), ["NATO /", "WARSAW PACT"]);
  assert.equal(read(draw({ view: "sweep", name: "NATO / WARSAW PACT", none: false }, 0), SWEEP_TOPS.name[0], 2, 6), "NATO /");
  // every name in the executive's table fits (the longest are two long words)
  for (const name of ["INADVERTENT INCIDENT", "NICARAGUAN PREEMPTIVE", "ISREAL DISCRETIONARY", "CZECH HEAVY"]) {
    const lines = nameLines(name);
    assert.ok(lines.length <= 2 && lines.every((l) => l.length <= 15), `${name} -> ${lines.join(" | ")}`);
    assert.equal(lines.join(" "), name);
  }
});

test("the verdict stands alone, and what it learned is typed where it will stand", () => {
  assert.equal(read(draw({ view: "verdict" }, 0), 65, 2, 13), "WINNER:  NONE");
  assert.equal(spoken({ view: "verdict" }), "WINNER: NONE.");
  const whole = draw({ view: "closing", lines: ["A STRANGE GAME.", "THE ONLY", "WINNING MOVE IS", "NOT TO PLAY."] }, 0);
  assert.equal(read(whole, LINE_TOPS[0], 2, 15), "A STRANGE GAME.");
  assert.equal(read(whole, LINE_TOPS[1], 2, 8), "THE ONLY");
  assert.equal(read(whole, LINE_TOPS[2], 2, 15), "WINNING MOVE IS");
  assert.equal(read(whole, LINE_TOPS[3], 2, 12), "NOT TO PLAY.");
  // half typed, the first line's characters are already where they end up
  const typing = draw({ view: "closing", lines: ["A STRAN"] }, 0);
  assert.equal(read(typing, LINE_TOPS[0], 2, 15), "A STRAN        ");
  assert.equal(read(typing, LINE_TOPS[1], 2, 8).trim(), "");
  assert.equal(spoken({ view: "closing", lines: ["A STRANGE GAME.", "THE ONLY"] }), "A STRANGE GAME. THE ONLY");
});

test("between wars the readout names the program, centred, on as few lines as it takes", () => {
  assert.deepEqual(wrapLines("Front door"), ["FRONT DOOR"]);
  assert.deepEqual(wrapLines("GLOBAL THERMONUCLEAR WAR"), ["GLOBAL", "THERMONUCLEAR", "WAR"]);
  assert.deepEqual(wrapLines("TIC-TAC-TOE"), ["TIC-TAC-TOE"]);
  const joshua = { view: "program", name: "JOSHUA" };
  assert.equal(lit(joshua), true);
  const one = draw(joshua, 0);
  assert.equal(read(one, Math.floor((ROWS - 14) / 2), 2, 6), "JOSHUA");
  const war = draw({ view: "program", name: "GLOBAL THERMONUCLEAR WAR" }, 0);
  const top = Math.floor((ROWS - (2 * PROGRAM_PITCH + 14)) / 2);
  assert.deepEqual(
    [read(war, top, 2, 6), read(war, top + PROGRAM_PITCH, 2, 13), read(war, top + 2 * PROGRAM_PITCH, 2, 3)],
    ["GLOBAL", "THERMONUCLEAR", "WAR"],
  );
  assert.equal(spoken({ view: "program", name: "FRONT DOOR" }), "FRONT DOOR");
});
