// How big the type on the tube is, and so how many rows the tube holds.
// Kept apart from <TerminalScreen> so it can be checked without a browser.

/** Period-authentic and non-negotiable: an 80-column terminal never reflowed.
 *  Only the row count and the size of the type follow the window. */
export const COLUMNS = 80;

/** The rows the tube always holds, the cursor's row included: the tallest
 *  screen the W.O.P.R. draws is the strike picture in Global Thermonuclear
 *  War (games/gtw/screen.f: the two maps, their captions, the war's row and
 *  the trajectory table are 26 rows, and it ends in a line feed). One row
 *  fewer and the line feed scrolls the top row of the maps off the glass. */
export const SCREEN_ROWS = 27;

/** The face is a bitmap: an 8x20 cell at 19px. */
export const BITMAP_PX = 19;
export const CELL_ASPECT = 8 / BITMAP_PX; // advance width, in ems

/** The height of a row for each pixel of type, before the terminal has drawn
 *  one to measure. */
export const LINE_RATIO = 20 / BITMAP_PX;

/** The type is sized so that 80 columns take TEXT_SHARE of the tube's width:
 *  on David's monitor the maps and the trajectory tables run most of the way
 *  across the glass, and a screen of small type in one corner of it is the
 *  first thing that stops it reading as his. It is smaller only where that
 *  size would leave the tube fewer than SCREEN_ROWS rows, which on a 4:3 tube
 *  is most windows: there the rows decide, and 80 columns take a little
 *  under this share.
 *
 *  A bitmap is crisp only where a font pixel is a whole number of device
 *  pixels, so when such a size lies just under the ideal one (within SNAP) it
 *  is used; otherwise the type is scaled and is a little soft, as the film's
 *  is. Sizing only in whole steps left the type at half the ideal size in an
 *  ordinary laptop window. */
export const TEXT_SHARE = 0.74;
export const SNAP = 0.04;

/** Below this the raster closes up and the type stops being readable; a
 *  window too narrow for it scrolls sideways instead, and a tube too short
 *  for SCREEN_ROWS of it (a phone) holds fewer rows. */
export const MIN_FONT_PX = 9.5;

/** The tallest a row of that smallest type comes out: a face whose rows run
 *  up to 1.08 of its size, rounded up to a whole pixel. A tube too narrow to
 *  hold SCREEN_ROWS of these at 4:3 (a phone held upright) grows taller than
 *  4:3 instead of dropping rows: the strike frame's tube is almost square. */
export const MIN_ROW_PX = Math.ceil(MIN_FONT_PX * 1.08);

/** The room under the tube for its line of help, and for the hint to turn a
 *  phone sideways: a gap and one line of 12px type each. */
export const FOOTER_PX = 28;
export const TURN_HINT_PX = 28;

/** A window shorter than this gives the line of help's room to the tube (a
 *  phone held sideways with the browser's bars showing). */
export const SHORT_WINDOW_PX = 420;

/** What 80 columns of that type take across the glass, and a pixel to spare. */
export const MIN_TEXT_PX = Math.ceil(COLUMNS * MIN_FONT_PX * CELL_ASPECT) + 2;

/**
 * The size of the type, in CSS pixels.
 *
 * @param tubeWidth   the tube's width
 * @param innerHeight the glass's height less its padding: the room for rows
 * @param dpr         device pixels per CSS pixel
 * @param lineRatio   a row's height per pixel of type, as last measured
 */
export function fontSizeFor(
  tubeWidth: number,
  innerHeight: number,
  dpr: number,
  lineRatio: number = LINE_RATIO,
): number {
  const byWidth = (tubeWidth * TEXT_SHARE) / COLUMNS / CELL_ASPECT;
  // xterm rounds a row up to whole device pixels, so leave one per row.
  const byHeight = (innerHeight / SCREEN_ROWS - 1 / dpr) / lineRatio;
  const ideal = Math.min(byWidth, byHeight);
  const step = BITMAP_PX / Math.max(1, Math.round(dpr));
  const crisp = Math.floor(ideal / step) * step;
  const size = crisp > 0 && ideal - crisp <= ideal * SNAP ? crisp : Math.floor(ideal * 4) / 4;
  return Math.max(MIN_FONT_PX, size);
}

/** How many rows fit in `innerHeight` when each is `cellHeight` tall. */
export function rowsFor(innerHeight: number, cellHeight: number): number {
  return Math.floor(innerHeight / cellHeight);
}
