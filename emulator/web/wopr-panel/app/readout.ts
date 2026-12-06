// The readout on the cabinet: a lit dot-matrix field with dark characters, as
// the film shows it in its insert (`GAME` / `TIME REMAINING` / hours, minutes
// and seconds counting down, inside a ruled box with a small cursor block
// moving along the bottom).
//
// With nothing known the readout is dark. Between wars, when the exchange
// says what the machine is running, it names it (`program`): the film's
// layout is left alone while a war is on. When a game starts it lights and
// its box draws on as in the film's insert (top and bottom rules first, left
// to right, then the sides), and then it shows, one at a time:
//   - time:    the film's four lines, counting down to first impact;
//   - code:    the launch code, ten characters, resolving one at a time while
//              the rest spin (the film resolves it on the war room's board;
//              here it is on the machine, because the machine is all this
//              page shows);
//   - board:   tic-tac-toe played against itself, one board, as the film's
//              wall shows it;
//   - sweep:   a strategy, and its winner: NONE;
//   - verdict: WINNER: NONE, alone;
//   - closing: A STRANGE GAME. and what follows, typed on.
//
// Pure module: a readout is a grid of dots, 1 where a dot is dark. The scene
// uploads the grid as a texture; `readout.test.mjs` reads it back as text.

import { FONT_5X7 } from "./font5x7.ts";
import { CODE, CODE_SLOTS, bits } from "./lockin.ts";
import type { Board } from "./selfplay.ts";

export const COLS = 256;
export const ROWS = 144;
/** Where the readout is in the model (wopr.glb): the field the dots are drawn
 *  on, as wide as COLS dots and as tall as ROWS, and the glass in front of it
 *  (the site repo's build_wopr.py, `build_web_display`). */
export const READOUT_NODES = { field: "readout", glass: "readout_glass" } as const;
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
  /** What the machine is running, between wars: FRONT DOOR, JOSHUA, or a
   *  game's title as the games list prints it. */
  | { view: "program"; name: string }
  /** `since`: whole seconds since the exchange said so. The film's seconds
   *  count down; the exchange speaks in minutes, every few seconds. */
  | { view: "time"; impact: string | null; since?: number }
  | { view: "code"; locked: number; epoch: number }
  | { view: "board"; board: Board }
  | { view: "sweep"; name: string; none: boolean }
  | { view: "verdict" }
  | { view: "closing"; lines: readonly string[] };

/** The closing lines stand where the countdown's four lines stood. Each is
 *  typed from where it will end up, so it does not slide as it grows. */
export const CLOSING_FULL = ["A STRANGE GAME.", "THE ONLY", "WINNING MOVE IS", "NOT TO PLAY."] as const;

/** How long each character of the code takes to resolve once the code is on
 *  the readout, in milliseconds. The feed says how many are resolved; the
 *  readout gets there one at a time. */
export const RESOLVE_MS = 800;

/** How many characters stand resolved `ms` after the code came up, when the
 *  feed says `locked` are. */
export function resolved(locked: number, ms: number): number {
  return Math.max(0, Math.min(locked, Math.floor(ms / RESOLVE_MS)));
}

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

/** The film's last two lines for a feed's time to first impact. The exchange
 *  sends whole minutes (`27 MIN`, emulator/node/app/gtwfeed.py); the demo
 *  counts seconds too (`MM:SS`). Anything else is shown as it came. `since`
 *  seconds have gone by since it was said, and are counted off it. */
export function timeLines(impact: string | null, since = 0): [string, string] {
  if (impact === null) return ["", ""];
  const text = impact.trim().toUpperCase();
  const m = /^(\d{1,3}):(\d{2})$/.exec(text) ?? /^(\d{1,4}) MIN()$/.exec(text);
  if (!m) return ["", text.slice(0, 15)];
  const left = Math.max(0, Number(m[1]) * 60 + Number(m[2] || 0) - Math.max(0, Math.floor(since)));
  const minutes = Math.floor(left / 60);
  return [`${two(minutes / 60)} HRS`, `${two(minutes % 60)} MIN  ${two(left % 60)} SEC`];
}

/** The ten characters the code view shows: resolved ones as they are, the
 *  rest spinning with `epoch`. */
export function codeChars(locked: number, epoch: number): string {
  const done = new Set(CODE_SLOTS.slice(0, locked));
  return CODE.split("")
    .map((ch, i) => (done.has(i) ? ch : CODE_CHARSET[bits(i, epoch, 42) % CODE_CHARSET.length]))
    .join("");
}

// The tic-tac-toe board: three cells each way with two-dot rules between
// them and no frame, as the film draws it. A mark is a character three dots
// to a dot.
export const CELL = 36;
const RULE = 2;
export const BOARD_SIZE = 3 * CELL + 2 * RULE;
export const BOARD_LEFT = Math.floor((COLS - BOARD_SIZE) / 2);
export const BOARD_TOP = Math.floor((ROWS - BOARD_SIZE) / 2);
export const MARK_SCALE = 3;

/** Top-left dot of the mark in square `i` (0 to 8, row by row). */
export function markAt(i: number): [number, number] {
  const x = BOARD_LEFT + (i % 3) * (CELL + RULE) + Math.floor((CELL - 5 * MARK_SCALE) / 2);
  const y = BOARD_TOP + Math.floor(i / 3) * (CELL + RULE) + Math.floor((CELL - 7 * MARK_SCALE) / 2);
  return [x, y];
}

function board(grid: Uint8Array, b: Board): void {
  for (const k of [1, 2]) {
    const at = k * CELL + (k - 1) * RULE;
    for (let d = 0; d < RULE; d++) {
      for (let n = 0; n < BOARD_SIZE; n++) {
        put(grid, BOARD_LEFT + at + d, BOARD_TOP + n);
        put(grid, BOARD_LEFT + n, BOARD_TOP + at + d);
      }
    }
  }
  b.forEach((cell, i) => {
    if (cell === " ") return;
    const [x, y] = markAt(i);
    drawText(grid, cell, x, y, MARK_SCALE);
  });
}

/** A name on as few lines of at most fifteen characters as it takes, which
 *  is what fits at double size, four lines at most. A word too long for a
 *  line is cut. */
export function wrapLines(name: string): string[] {
  const lines: string[] = [];
  for (const word of name.trim().toUpperCase().split(/\s+/).filter(Boolean)) {
    const last = lines[lines.length - 1];
    if (last !== undefined && last.length + 1 + word.length <= 15) lines[lines.length - 1] = `${last} ${word}`;
    else lines.push(word.slice(0, 15));
  }
  return lines.slice(0, 4);
}

/** Dots from the top of one line of the program's name to the next. */
export const PROGRAM_PITCH = 24;

/** Where the sweep's lines start. */
export const SWEEP_TOPS = { strategy: 18, name: [34, 54], winner: 84, none: 98 } as const;

/** A strategy's name on one or two lines of at most fifteen characters, which
 *  is what fits at double size. */
export function nameLines(name: string): string[] {
  const text = name.trim().toUpperCase();
  if (text.length <= 15) return [text];
  const words = text.split(/\s+/);
  let best = 1;
  for (let k = 1; k < words.length; k++) {
    const longer = (n: number) => Math.max(words.slice(0, n).join(" ").length, words.slice(n).join(" ").length);
    if (longer(k) < longer(best)) best = k;
  }
  return [words.slice(0, best).join(" ").slice(0, 15), words.slice(best).join(" ").slice(0, 15)];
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
    const [hours, rest] = timeLines(readout.impact, readout.since);
    line(grid, "GAME", LINE_TOPS[0]);
    line(grid, "TIME REMAINING", LINE_TOPS[1]);
    line(grid, hours, LINE_TOPS[2]);
    line(grid, rest, LINE_TOPS[3]);
  } else if (readout.view === "program") {
    // Centred both ways, as the verdict stands alone.
    const lines = wrapLines(readout.name);
    const top = Math.floor((ROWS - ((lines.length - 1) * PROGRAM_PITCH + 14)) / 2);
    lines.forEach((text, i) => line(grid, text, top + i * PROGRAM_PITCH));
  } else if (readout.view === "code") {
    line(grid, codeChars(readout.locked, readout.epoch), CODE_TOP, CODE_SCALE);
  } else if (readout.view === "board") {
    board(grid, readout.board);
  } else if (readout.view === "sweep") {
    line(grid, "STRATEGY:", SWEEP_TOPS.strategy, 1);
    const names = nameLines(readout.name);
    names.forEach((text, i) => line(grid, text, SWEEP_TOPS.name[names.length === 1 ? 1 : i]));
    line(grid, "WINNER:", SWEEP_TOPS.winner, 1);
    if (readout.none) line(grid, "NONE", SWEEP_TOPS.none);
  } else if (readout.view === "verdict") {
    line(grid, "WINNER:  NONE", 65);
  } else if (readout.view === "closing") {
    readout.lines.slice(0, CLOSING_FULL.length).forEach((typed, i) => {
      drawText(grid, typed, centred(CLOSING_FULL[i], 2), LINE_TOPS[i], 2);
    });
  }
  return grid;
}

/** What the readout says, as plain text, for people who cannot see it. */
export function spoken(readout: Readout): string {
  if (readout.view === "time") {
    return ["GAME", "TIME REMAINING", ...timeLines(readout.impact, readout.since)].filter(Boolean).join(" ");
  }
  if (readout.view === "code") {
    const done = new Set(CODE_SLOTS.slice(0, readout.locked));
    return CODE.split("").map((ch, i) => (done.has(i) ? ch : "-")).join("");
  }
  if (readout.view === "program") return wrapLines(readout.name).join(" ");
  if (readout.view === "board") return "TIC-TAC-TOE, PLAYED AGAINST ITSELF.";
  if (readout.view === "sweep") return `STRATEGY: ${readout.name}. WINNER: ${readout.none ? "NONE." : ""}`.trim();
  if (readout.view === "verdict") return "WINNER: NONE.";
  if (readout.view === "closing") return readout.lines.join(" ");
  return "";
}
