// The tube holds the whole strike picture of Global Thermonuclear War: two
// maps, their captions, the war's row and the trajectory table are 26 rows,
// and the picture ends in a line feed, so with the cursor's row it takes 27.
// The type used to be sized from the tube's width alone, which left 26 rows
// in most windows (1440 x 780 among them): the last line feed scrolled the top
// row of the maps off the glass.
//
// No browser here, so this lays the tube out the way TerminalScreen's sheet
// does and lets xterm's row height round up to whole device pixels, as its DOM
// renderer does.

import assert from "node:assert/strict";
import test from "node:test";
import {
  BITMAP_PX,
  COLUMNS,
  CELL_ASPECT,
  LINE_RATIO,
  MIN_FONT_PX,
  MIN_TEXT_PX,
  SCREEN_ROWS,
  TEXT_SHARE,
  fontSizeFor,
  rowsFor,
} from "../src/terminal-size.ts";

const clamp = (lo, x, hi) => Math.min(hi, Math.max(lo, x));

/** The tube in a window of `width` x `height`, with `extra` pixels of page
 *  around it (--tty-extra: 24, +28 for a footer, +84 for the status panel). */
function tube(width, height, extra) {
  const room = width - 24; // .tty-room's padding; the tube's percentages are of this
  const margin = clamp(12, 0.014 * width, 24);
  const insetLeft = Math.max(0, 0.09 * room - margin);
  const insetRight = Math.max(0, 0.04 * room - margin);
  const tubeWidth = Math.min(
    room,
    Math.max(((height - extra) * 4) / 3, MIN_TEXT_PX + insetLeft + insetRight + 2 * margin),
  );
  const tubeHeight = Math.min((tubeWidth * 3) / 4, height - extra);
  const top = Math.max(0, 0.055 * room - margin);
  const bottom = Math.max(0, 0.04 * room - margin);
  return { tubeWidth, inner: tubeHeight - top - bottom - 2 * margin };
}

/** A row as xterm draws it: the face's height, rounded up to device pixels. */
const cellHeight = (font, dpr, ratio) => Math.ceil(font * ratio * dpr) / dpr;

function screen(width, height, { extra = 24, dpr = 2, ratio = LINE_RATIO } = {}) {
  const { tubeWidth, inner } = tube(width, height, extra);
  const font = fontSizeFor(tubeWidth, inner, dpr, ratio);
  return { font, rows: rowsFor(inner, cellHeight(font, dpr, ratio)), tubeWidth };
}

const WINDOWS = [
  [1440, 780], [1920, 960], [1280, 650], [1366, 768], [1280, 800],
  [1440, 900], [1920, 1080], [2000, 1180], [2560, 1300], [1024, 700],
];

test("the strike picture fits: every desktop window holds 27 rows", () => {
  assert.equal(SCREEN_ROWS, 27);
  for (const [width, height] of WINDOWS) {
    for (const dpr of [1, 2]) {
      // David's terminal (a footer under it) and NORAD's (a status panel too).
      for (const extra of [24, 52, 136]) {
        // A face whose rows run a little taller than the bitmap's 20/19 must fit too.
        for (const ratio of [LINE_RATIO, 1.08]) {
          const { rows, font } = screen(width, height, { extra, dpr, ratio });
          assert.ok(
            rows >= SCREEN_ROWS,
            `${width}x${height} @${dpr}x extra ${extra} ratio ${ratio}: ${rows} rows at ${font}px`,
          );
        }
      }
    }
  }
});

test("the type is no smaller than 27 rows need", () => {
  for (const [width, height] of WINDOWS) {
    const { tubeWidth } = tube(width, height, 24);
    const { font, rows } = screen(width, height, { dpr: 1 });
    // Either the size 80 columns at TEXT_SHARE of the width have, or the
    // largest that holds 27 rows (give or take the row a rounding costs), or
    // the crisp bitmap size just under that.
    const wide = fontSizeFor(tubeWidth, Number.MAX_SAFE_INTEGER, 1);
    assert.ok(font <= wide, `${width}x${height}: never larger than the width's size`);
    if (font < wide && font % BITMAP_PX !== 0) {
      assert.ok(rows <= SCREEN_ROWS + 1, `${width}x${height}: ${rows} rows is type shrunk for nothing`);
    }
  }
});

test("sized from the width alone, the same windows held 26 rows", () => {
  // What the type used to be: TEXT_SHARE of the tube's width. A tall enough
  // inner height makes the width decide.
  const { tubeWidth, inner } = tube(1440, 780, 24);
  const old = fontSizeFor(tubeWidth, Number.MAX_SAFE_INTEGER, 2);
  assert.equal(rowsFor(inner, cellHeight(old, 2, LINE_RATIO)), 26);
  assert.ok(Math.abs(old - (tubeWidth * TEXT_SHARE) / COLUMNS / CELL_ASPECT) < 0.25);
});

test("a phone keeps readable type and holds fewer rows", () => {
  const { font, rows } = screen(390, 844, { dpr: 3 });
  assert.equal(font, MIN_FONT_PX);
  assert.ok(rows >= 20 && rows < SCREEN_ROWS, `${rows} rows`);
});
