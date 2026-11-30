// The wall's lettering: a monoline stroke font drawn the way the film's
// HP vector displays drew theirs. Every glyph is a few polylines on a 4 x 6
// grid with 45-degree chamfers where a printed letter would be round (the
// `0` of the launch code is a tall octagon, `M` drops a V to mid-height,
// `W` raises one). Drawn from the reference frames, not traced from a font
// file, so there is nothing to license and nothing to download: the same
// strokes scale from a three-pixel strip label to the full-screen code.
//
// No imports: the layout half is checked under bare `node --test`.

export const GLYPH_W = 4;
export const GLYPH_H = 6;
/** Pen advance per character, in grid units, at tracking 1. */
export const ADVANCE = 5.6;

// "x,y x,y|x,y x,y": polylines separated by `|`, y grows downwards, the
// baseline is y = 6.
const SRC: Record<string, string> = {
  A: "0,6 0,1 1,0 3,0 4,1 4,6|0,3.2 4,3.2",
  B: "0,6 0,0 3,0 4,1 4,2 3,3 4,4 4,5 3,6 0,6|0,3 3,3",
  C: "4,1 3,0 1,0 0,1 0,5 1,6 3,6 4,5",
  D: "0,6 0,0 3,0 4,1 4,5 3,6 0,6",
  E: "4,0 0,0 0,6 4,6|0,3 3,3",
  F: "4,0 0,0 0,6|0,3 3,3",
  G: "4,1 3,0 1,0 0,1 0,5 1,6 3,6 4,5 4,3.2 2.2,3.2",
  H: "0,0 0,6|4,0 4,6|0,3 4,3",
  I: "1,0 3,0|2,0 2,6|1,6 3,6",
  J: "4,0 4,5 3,6 1,6 0,5",
  K: "0,0 0,6|4,0 0,3.6|1.5,2.5 4,6",
  L: "0,0 0,6 4,6",
  M: "0,6 0,0 2,3 4,0 4,6",
  N: "0,6 0,0 4,6 4,0",
  O: "1,0 3,0 4,1 4,5 3,6 1,6 0,5 0,1 1,0",
  P: "0,6 0,0 3,0 4,1 4,2.2 3,3.2 0,3.2",
  Q: "1,0 3,0 4,1 4,5 3,6 1,6 0,5 0,1 1,0|2.4,4.4 4,6",
  R: "0,6 0,0 3,0 4,1 4,2.2 3,3.2 0,3.2|2,3.2 4,6",
  S: "4,1 3,0 1,0 0,1 0,2 1,3 3,3 4,4 4,5 3,6 1,6 0,5",
  T: "0,0 4,0|2,0 2,6",
  U: "0,0 0,5 1,6 3,6 4,5 4,0",
  V: "0,0 2,6 4,0",
  W: "0,0 0,6 2,3 4,6 4,0",
  X: "0,0 4,6|4,0 0,6",
  Y: "0,0 2,3 4,0|2,3 2,6",
  Z: "0,0 4,0 0,6 4,6",
  "0": "1,0 3,0 4,1 4,5 3,6 1,6 0,5 0,1 1,0",
  "1": "1,1 2,0 2,6|1,6 3,6",
  "2": "0,1 1,0 3,0 4,1 4,2 3,3 1,3 0,4 0,6 4,6",
  "3": "0,1 1,0 3,0 4,1 4,2 3,3 4,4 4,5 3,6 1,6 0,5|1.5,3 3,3",
  "4": "2.6,0 0,4 4,4|3,2 3,6",
  "5": "4,0 0,0 0,2.6 3,2.6 4,3.6 4,5 3,6 1,6 0,5",
  "6": "4,1 3,0 1,0 0,1 0,5 1,6 3,6 4,5 4,4 3,3 0,3",
  "7": "0,0 4,0 1.5,6",
  "8": "1,0 3,0 4,1 4,2 3,3 4,4 4,5 3,6 1,6 0,5 0,4 1,3 0,2 0,1 1,0|1,3 3,3",
  "9": "0,5 1,6 3,6 4,5 4,1 3,0 1,0 0,1 0,2 1,3 4,3",
  ".": "1.7,5.4 2.3,5.4 2.3,6 1.7,6 1.7,5.4",
  ":": "1.7,1.6 2.3,1.6 2.3,2.2 1.7,2.2 1.7,1.6|1.7,4.6 2.3,4.6 2.3,5.2 1.7,5.2 1.7,4.6",
  ",": "2.3,5.3 1.6,6.8",
  "'": "2,0 2,1.6",
  "-": "0.6,3 3.4,3",
  "/": "0,6 4,0",
  ">": "0.6,1 3.6,3 0.6,5",
  "<": "3.4,1 0.4,3 3.4,5",
  "?": "0,1 1,0 3,0 4,1 4,2 2,3.4 2,4.2|1.7,5.4 2.3,5.4 2.3,6 1.7,6 1.7,5.4",
  "(": "3,0 2,1 2,5 3,6",
  ")": "1,0 2,1 2,5 1,6",
  "[": "3,0 1.6,0 1.6,6 3,6",
  "]": "1,0 2.4,0 2.4,6 1,6",
  "#": "1.2,0.6 1.2,5.4|2.8,0.6 2.8,5.4|0.2,2 3.8,2|0.2,4 3.8,4",
  "*": "2,1.2 2,4.8|0.5,2 3.5,4|3.5,2 0.5,4",
  "=": "0.6,2.2 3.4,2.2|0.6,3.8 3.4,3.8",
  "+": "2,1.4 2,4.6|0.4,3 3.6,3",
  "!": "2,0 2,4|1.7,5.4 2.3,5.4 2.3,6 1.7,6 1.7,5.4",
  "%": "0,6 4,0|0.2,0.2 1.2,0.2 1.2,1.4 0.2,1.4 0.2,0.2|2.8,4.6 3.8,4.6 3.8,5.8 2.8,5.8 2.8,4.6",
};

const GLYPHS: Record<string, number[][][]> = {};
for (const [ch, src] of Object.entries(SRC)) {
  GLYPHS[ch] = src.split("|").map((poly) => poly.split(" ").map((p) => p.split(",").map(Number)));
}

/** True when the font can draw `ch` (space counts). */
export function hasGlyph(ch: string): boolean {
  return ch === " " || ch in GLYPHS;
}

/** Width of `text` set at cap height `capH`, in the same units as capH. */
export function textWidth(text: string, capH: number, tracking = 1): number {
  if (text.length === 0) return 0;
  const u = capH / GLYPH_H;
  return ((text.length - 1) * ADVANCE * tracking + GLYPH_W) * u;
}

/** The polylines of `text`, laid out from a top-left origin. Pure: this is
 *  what the canvas half strokes, and what the tests measure. */
export function layout(
  text: string,
  x: number,
  y: number,
  capH: number,
  tracking = 1,
): number[][][] {
  const u = capH / GLYPH_H;
  const out: number[][][] = [];
  let pen = x;
  for (const raw of text) {
    const glyph = GLYPHS[raw] ?? GLYPHS[raw.toUpperCase()];
    if (glyph) {
      for (const poly of glyph) out.push(poly.map(([gx, gy]) => [pen + gx * u, y + gy * u]));
    }
    pen += ADVANCE * tracking * u;
  }
  return out;
}

/** Minimal slice of CanvasRenderingContext2D the font needs. */
interface PathSink {
  moveTo(x: number, y: number): void;
  lineTo(x: number, y: number): void;
}

/** Add `text` to the current path (the caller owns beginPath and stroke, so
 *  one glow pass can cover a whole screen of lettering). */
export function textPath(
  ctx: PathSink,
  text: string,
  x: number,
  y: number,
  capH: number,
  tracking = 1,
): void {
  for (const poly of layout(text, x, y, capH, tracking)) {
    ctx.moveTo(poly[0][0], poly[0][1]);
    for (let i = 1; i < poly.length; i++) ctx.lineTo(poly[i][0], poly[i][1]);
  }
}
