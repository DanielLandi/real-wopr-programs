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
  FOOTER_PX,
  LINE_RATIO,
  MIN_FONT_PX,
  MIN_ROW_PX,
  MIN_TEXT_PX,
  SCREEN_ROWS,
  SHORT_WINDOW_PX,
  TEXT_SHARE,
  TURN_HINT_PX,
  fontSizeFor,
  rowsFor,
} from "../src/terminal-size.ts";

const clamp = (lo, x, hi) => Math.min(hi, Math.max(lo, x));

/** The tube in a window of `width` x `height`, as TerminalScreen's sheet lays
 *  it out. `base` is --tty-extra-base (24, +84 for NORAD's status panel);
 *  `footer` and `turn` say whether the page has a line of help and a turn
 *  hint under the tube, `framed` whether it is a pane of another page. */
function tube(width, height, { base = 24, footer = false, turn = false, framed = false } = {}) {
  const room = width - 24; // .tty-room's padding; 100cqw is this
  const footerRoom = footer && height >= SHORT_WINDOW_PX ? FOOTER_PX : 0;
  const hintRoom = turn && footer && !framed && height > width && width <= 600 ? TURN_HINT_PX : 0;
  const extra = base + footerRoom + hintRoom;
  const margin = clamp(12, 0.014 * width, 24);
  const insetLeft = Math.max(0, 0.09 * room - margin);
  const insetRight = Math.max(0, 0.04 * room - margin);
  const tubeWidth = Math.min(
    room,
    Math.max(((height - extra) * 4) / 3, MIN_TEXT_PX + insetLeft + insetRight + 2 * margin),
  );
  // Shares of the tube's width, not of the room's.
  const top = Math.max(0, 0.055 * tubeWidth - margin);
  const bottom = Math.max(0, 0.04 * tubeWidth - margin);
  const minHeight = Math.min(height - extra, SCREEN_ROWS * MIN_ROW_PX + 2 * margin + top + bottom);
  const tubeHeight = Math.max(minHeight, Math.min((tubeWidth * 3) / 4, height - extra));
  return { tubeWidth, tubeHeight, inner: tubeHeight - top - bottom - 2 * margin };
}

/** A row as xterm draws it: the face's height, rounded up to device pixels. */
const cellHeight = (font, dpr, ratio) => Math.ceil(font * ratio * dpr) / dpr;

function screen(width, height, { dpr = 2, ratio = LINE_RATIO, ...page } = {}) {
  const { tubeWidth, inner } = tube(width, height, page);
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
      // David's terminal (a footer under it), NORAD's (a status panel), neither.
      for (const page of [{}, { footer: true, turn: true }, { base: 108, footer: true }]) {
        // A face whose rows run a little taller than the bitmap's 20/19 must fit too.
        for (const ratio of [LINE_RATIO, 1.08]) {
          const { rows, font } = screen(width, height, { dpr, ratio, ...page });
          assert.ok(
            rows >= SCREEN_ROWS,
            `${width}x${height} @${dpr}x ${JSON.stringify(page)} ratio ${ratio}: ${rows} rows at ${font}px`,
          );
        }
      }
    }
  }
});

test("the type is no smaller than 27 rows need", () => {
  for (const [width, height] of WINDOWS) {
    const { tubeWidth } = tube(width, height);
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

/** The sheet before phones held the strike picture: a 4:3 tube, its insets
 *  shares of the room's width, a footer always 28px. */
function oldTube(width, height, extra) {
  const room = width - 24;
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

test("sized from the width alone, the same windows held 26 rows", () => {
  // What the type used to be: TEXT_SHARE of the tube's width. A tall enough
  // inner height makes the width decide.
  const { tubeWidth, inner } = oldTube(1440, 780, 24);
  const old = fontSizeFor(tubeWidth, Number.MAX_SAFE_INTEGER, 2);
  assert.equal(rowsFor(inner, cellHeight(old, 2, LINE_RATIO)), 26);
  assert.ok(Math.abs(old - (tubeWidth * TEXT_SHARE) / COLUMNS / CELL_ASPECT) < 0.25);
});

// Phones: upright, sideways, sideways with the browser's bars showing, and
// the war room's home pane (a frame 388 wide, 82vh tall).
const PHONES = [
  [390, 844, 3], [375, 667, 2], [430, 932, 3], [360, 780, 3],
  [844, 390, 3], [844, 340, 3], [667, 375, 2], [932, 430, 3],
];

test("a phone holds the whole strike picture, upright or sideways", () => {
  for (const [width, height, dpr] of PHONES) {
    // A window under ~360px tall has no row to spare for a face taller than
    // the bitmap's 20/19; fit() measures the real one, which is the bitmap.
    for (const ratio of height < 360 ? [LINE_RATIO] : [LINE_RATIO, 1.08]) {
      const page = { footer: true, turn: true };
      const { rows, font } = screen(width, height, { dpr, ratio, ...page });
      assert.ok(font >= MIN_FONT_PX, `${width}x${height}: ${font}px`);
      assert.ok(rows >= SCREEN_ROWS, `${width}x${height} @${dpr}x ratio ${ratio}: ${rows} rows at ${font}px`);
    }
  }
  const pane = screen(388, Math.round(0.82 * 844), { dpr: 3, footer: true, turn: true, framed: true });
  assert.ok(pane.rows >= SCREEN_ROWS, `war room pane: ${pane.rows} rows`);
});

test("an upright phone's tube is taller than 4:3 only as far as the rows need", () => {
  const { tubeWidth, tubeHeight } = tube(390, 844, { footer: true, turn: true });
  const ratio = tubeWidth / tubeHeight;
  assert.ok(ratio < 4 / 3 && ratio > 1.05, `${tubeWidth.toFixed(0)}x${tubeHeight.toFixed(0)} is ${ratio.toFixed(2)}:1`);
  // A desktop window keeps its 4:3.
  const desk = tube(1280, 800, { footer: true, turn: true });
  assert.ok(Math.abs(desk.tubeWidth / desk.tubeHeight - 4 / 3) < 0.001);
});

test("before the fix a phone lost the top of the maps", () => {
  const old = (width, height, dpr) => {
    const { tubeWidth, inner } = oldTube(width, height, 52);
    const font = fontSizeFor(tubeWidth, inner, dpr);
    return rowsFor(inner, cellHeight(font, dpr, LINE_RATIO));
  };
  assert.ok(old(390, 844, 3) < SCREEN_ROWS, "upright");
  assert.ok(old(844, 390, 3) < SCREEN_ROWS, "sideways");
});
