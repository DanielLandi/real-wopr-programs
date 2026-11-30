// The readout on the cabinet: a lit dot-matrix field with dark characters, as
// the film shows it in its insert (`GAME` / `TIME REMAINING` / hours, minutes
// and seconds counting down, inside a ruled box with a small cursor block
// moving along the bottom).
//
// With nothing running the readout is dark. When a game starts it lights and
// its box draws on as in the film's insert (top and bottom rules first, left
// to right, then the sides), and then it shows, one at a time:
//   - time:   the film's four lines, counting down to first impact;
//   - code:   the launch code, ten characters, resolving one at a time while
//             the rest spin (the film resolves it on the war room's board; here
//             it is on the machine, because the machine is all this page shows);
//   - lesson: tic-tac-toe played against itself, and what came of it.
//
// Pure module: a readout is a grid of dots, 1 where a dot is dark. The scene
// uploads the grid as a texture; `readout.test.mjs` reads it back as text.

import { FONT_5X7 } from "./font5x7.ts";
import { CODE, CODE_SLOTS, bits } from "./lockin.ts";
import type { Board } from "./selfplay.ts";

export const COLS = 256;
export const ROWS = 144;
const INSET = 6;

/** Where the four lines of the film's layout start, top to bottom. */
export const LINE_TOPS = [24, 48, 80, 106] as const;
/** The code stands alone in the middle of the field, three dots to a dot. */
export const CODE_TOP = 60;
export const CODE_SCALE = 3;

const CODE_CHARSET = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789";
/** Places the cursor block visits along the bottom of the box. */
const CURSOR_STOPS = [30, 62, 110, 150, 196, 216] as const;

export type Readout =
  | { view: "idle" }
  | { view: "time"; impact: string | null }
  | { view: "code"; locked: number; epoch: number }
  | { view: "lesson"; boards: readonly Board[] };

function gap(scale: number): number {
  // The film's double-size characters stand six dots apart; single-size text
  // keeps one dot between characters.
  return scale === 1 ? 1 : 6;
}

function pitch(scale: number): number {
  return 5 * scale + gap(scale);
}

function put(grid: Uint8Array, x: number, y: number): void {
  if (x >= 0 && x < COLS && y >= 0 && y < ROWS) grid[y * COLS + x] = 1;
}

/** Draw `text` at `scale` with its left edge at `x0`. */
export function drawText(grid: Uint8Array, text: string, x0: number, top: number, scale: number): void {
  const step = pitch(scale);
  for (let c = 0; c < text.length; c++) {
    const glyph = FONT_5X7[text[c]] ?? FONT_5X7[" "];
    for (let gy = 0; gy < 7; gy++) {
      for (let gx = 0; gx < 5; gx++) {
        if (glyph[gy][gx] !== "#") continue;
        for (let dy = 0; dy < scale; dy++) {
          for (let dx = 0; dx < scale; dx++) {
            put(grid, x0 + c * step + gx * scale + dx, top + gy * scale + dy);
          }
        }
      }
    }
  }
}

/** Left edge that centres `text` at `scale`. */
export function centred(text: string, scale: number): number {
  return Math.floor((COLS - (text.length * pitch(scale) - gap(scale))) / 2);
}

function line(grid: Uint8Array, text: string, top: number, scale = 2): void {
  drawText(grid, text, centred(text, scale), top, scale);
}

/** The ruled box, as much of it as has drawn on: `rules` of the top and
 *  bottom rules from the left, `sides` of the two sides from the top. */
function box(grid: Uint8Array, rules: number, sides: number): void {
  const xEnd = INSET + Math.round((COLS - 2 * INSET) * rules);
  for (let x = INSET; x < xEnd; x++) {
    for (const y of [INSET, INSET + 1, ROWS - INSET - 2, ROWS - INSET - 1]) put(grid, x, y);
  }
  const yEnd = INSET + Math.round((ROWS - 2 * INSET) * sides);
  for (let y = INSET; y < yEnd; y++) {
    for (const x of [INSET, INSET + 1, COLS - INSET - 2, COLS - INSET - 1]) put(grid, x, y);
  }
}

/** Is the readout lit at all? Idle, it is a dark pane in the tower window. */
export function lit(readout: { view: Readout["view"] }): boolean {
  return readout.view !== "idle";
}

function two(n: number): string {
  return String(Math.max(0, Math.min(99, Math.floor(n)))).padStart(2, "0");
}

/** The film's last two lines for a feed's time to first impact. The feed sends
 *  `MM:SS`; anything else is shown as it came. */
export function timeLines(impact: string | null): [string, string] {
  if (impact === null) return ["", ""];
  const m = /^(\d{1,3}):(\d{2})$/.exec(impact.trim());
  if (!m) return ["", impact.trim().toUpperCase().slice(0, 15)];
  const minutes = Number(m[1]);
  return [`${two(minutes / 60)} HRS`, `${two(minutes % 60)} MIN  ${m[2]} SEC`];
}

/** The ten characters the code view shows: resolved ones as they are, the
 *  rest spinning with `epoch`. */
export function codeChars(locked: number, epoch: number): string {
  const done = new Set(CODE_SLOTS.slice(0, locked));
  return CODE.split("")
    .map((ch, i) => (done.has(i) ? ch : CODE_CHARSET[bits(i, epoch, 42) % CODE_CHARSET.length]))
    .join("");
}

const BOARD_W = 23; // three 7-dot cells and two rules
const BOARD_H = 29; // three 9-dot cells and two rules
export const BOARDS_TOP = 38;

/** Left edge of board `g` of nine, spread across the box. */
export function boardLeft(g: number): number {
  const total = 9 * BOARD_W + 8 * 3;
  return Math.floor((COLS - total) / 2) + g * (BOARD_W + 3);
}

function board(grid: Uint8Array, b: Board, x0: number, y0: number): void {
  for (const k of [1, 2]) {
    for (let y = 0; y < BOARD_H; y++) put(grid, x0 + k * 8 - 1, y0 + y);
    for (let x = 0; x < BOARD_W; x++) put(grid, x0 + x, y0 + k * 10 - 1);
  }
  b.forEach((cell, i) => {
    if (cell === " ") return;
    drawText(grid, cell, x0 + (i % 3) * 8 + 1, y0 + Math.floor(i / 3) * 10 + 1, 1);
  });
}

/** The readout as a grid of dots (1 = dark). `cursor` picks where the cursor
 *  block stands; pass a counter that advances a few times a second. `drawn`
 *  runs from 0 to 1 as the box draws on after the readout lights: the rules
 *  in the first half, the sides in the second, and only then what it says. */
export function draw(readout: Readout, cursor: number, drawn = 1): Uint8Array {
  const grid = new Uint8Array(COLS * ROWS);
  if (readout.view === "idle") return grid;
  box(grid, Math.min(1, drawn * 2), Math.max(0, drawn * 2 - 1));
  if (drawn < 1) return grid;
  const stop = CURSOR_STOPS[bits(cursor, 0, 6) % CURSOR_STOPS.length];
  for (let y = ROWS - INSET - 7; y < ROWS - INSET - 4; y++) {
    for (let x = stop; x < stop + 4; x++) put(grid, x, y);
  }

  if (readout.view === "time") {
    const [hours, rest] = timeLines(readout.impact);
    line(grid, "GAME", LINE_TOPS[0]);
    line(grid, "TIME REMAINING", LINE_TOPS[1]);
    line(grid, hours, LINE_TOPS[2]);
    line(grid, rest, LINE_TOPS[3]);
  } else if (readout.view === "code") {
    line(grid, codeChars(readout.locked, readout.epoch), CODE_TOP, CODE_SCALE);
  } else if (readout.view === "lesson") {
    line(grid, "WINNER: NONE", 14);
    readout.boards.forEach((b, g) => board(grid, b, boardLeft(g), BOARDS_TOP));
    line(grid, "A STRANGE GAME.", 76);
    line(grid, "THE ONLY WINNING MOVE IS", 100, 1);
    line(grid, "NOT TO PLAY.", 112, 1);
  }
  return grid;
}

/** What the readout says, as plain text, for people who cannot see it. */
export function spoken(readout: Readout): string {
  if (readout.view === "time") {
    return ["GAME", "TIME REMAINING", ...timeLines(readout.impact)].filter(Boolean).join(" ");
  }
  if (readout.view === "code") {
    const done = new Set(CODE_SLOTS.slice(0, readout.locked));
    return CODE.split("").map((ch, i) => (done.has(i) ? ch : "-")).join("");
  }
  if (readout.view === "lesson") {
    return "WINNER: NONE. A STRANGE GAME. THE ONLY WINNING MOVE IS NOT TO PLAY.";
  }
  return "";
}
