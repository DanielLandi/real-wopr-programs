// The readout on the cabinet, read back off its dots. The film's insert shows
// GAME / TIME REMAINING / hours / minutes and seconds in a ruled box; the
// launch code is ten characters that resolve one at a time to CPE1704TKS; the
// lesson is tic-tac-toe ending WINNER: NONE.

import test from "node:test";
import assert from "node:assert/strict";
import { FONT_5X7 } from "./font5x7.ts";
import { CODE, LOCKS_BY_DEFCON, lockin } from "./lockin.ts";
import {
  BOARDS_TOP, CODE_SCALE, CODE_TOP, COLS, LINE_TOPS, ROWS,
  boardLeft, centred, draw, lit, spoken,
} from "./readout.ts";
import { GAMES } from "./selfplay.ts";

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

test("the launch code resolves a character at a time and ends CPE1704TKS", () => {
  let resolvedBefore = 0;
  for (const defcon of [4, 3, 2, 1]) {
    const { locked } = lockin({ defcon, status: "PLAYING" });
    assert.equal(locked, LOCKS_BY_DEFCON[defcon]);
    const a = read(draw({ view: "code", locked, epoch: 1 }, 0), CODE_TOP, CODE_SCALE, 10);
    const b = read(draw({ view: "code", locked, epoch: 2 }, 0), CODE_TOP, CODE_SCALE, 10);
    assert.ok(!a.includes("?") && !b.includes("?"), `unreadable: ${a} / ${b}`);
    // a resolved character stands still and is the code's; the rest keep spinning
    const steady = [...a].filter((ch, i) => ch === b[i] && ch === CODE[i]).length;
    assert.ok(steady >= locked, `DEFCON ${defcon}: ${steady} steady, ${locked} resolved`);
    assert.ok(locked > resolvedBefore, `DEFCON ${defcon} resolved nothing new`);
    resolvedBefore = locked;
    if (locked < 10) assert.notEqual(a, b, `DEFCON ${defcon}: nothing is spinning`);
  }
  for (const epoch of [0, 7, 99]) {
    assert.equal(read(draw({ view: "code", locked: 10, epoch }, 0), CODE_TOP, CODE_SCALE, 10), "CPE1704TKS");
  }
  assert.equal(spoken({ view: "code", locked: 10, epoch: 0 }), "CPE1704TKS");
});

test("at NO-WIN the readout plays tic-tac-toe against itself: WINNER: NONE", () => {
  const boards = GAMES.map((game) => game[game.length - 1]);
  const grid = draw({ view: "lesson", boards }, 0);
  assert.equal(read(grid, 14, 2, 12), "WINNER: NONE");
  assert.equal(read(grid, 76, 2, 15), "A STRANGE GAME.");
  assert.equal(read(grid, 100, 1, 24), "THE ONLY WINNING MOVE IS");
  assert.equal(read(grid, 112, 1, 12), "NOT TO PLAY.");
  boards.forEach((board, g) => {
    board.forEach((cell, i) => {
      const x = boardLeft(g) + (i % 3) * 8 + 1;
      const y = BOARDS_TOP + Math.floor(i / 3) * 10 + 1;
      assert.equal(charAt(grid, x, y, 1), cell, `board ${g}, square ${i}`);
    });
  });
});
