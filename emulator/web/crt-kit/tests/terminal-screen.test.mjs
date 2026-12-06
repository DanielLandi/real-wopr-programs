// The tube must show the whole of every character, first row and first
// column included. Two boxes used to cut them: xterm's DOM renderer gives
// every row `overflow: hidden` at exactly one cell's height, which sheared the
// tops of the letters and the halation off at the row's edge; and the glass
// (the box that clips, so a window too narrow for 80 columns can scroll
// sideways) began exactly where the first row and column begin, so the ink and
// the glow of `GREETINGS PROFESSOR FALKEN.`'s G ended in a hard edge on the
// left and along the top. Measured in a browser at 2000x1000 to 390x844: the
// first row's box sat at the glass's clip edge, 0 px in from it.
//
// No browser here, so this reads the stylesheet the component injects.

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import test from "node:test";

const source = readFileSync(join(import.meta.dirname, "../src/TerminalScreen.tsx"), "utf8");
// A constant the sheet takes from the code reads `<NAME>` here, so that its
// braces do not end the rule it is in.
const css = source
  .slice(source.indexOf("const css = `"), source.indexOf("`;", source.indexOf("const css = `")))
  .replace(/\$\{(\w+)\}/g, "<$1>");

/** The declarations of the first rule whose selector list is exactly `selector`. */
function rule(selector) {
  const re = new RegExp(`(^|\\n)${selector.replace(/[.*+?^${}()|[\]\\>]/g, "\\$&")}\\s*\\{([^}]*)\\}`);
  const m = css.match(re);
  assert.ok(m, `no rule for ${selector}`);
  return m[2].replace(/\/\*[\s\S]*?\*\//g, "");
}

test("a row does not clip its own characters", () => {
  assert.match(rule(".tty-glass .xterm-rows > div"), /overflow:\s*visible\s*!important/);
});

test("the glass's clip edge stands clear of the first row and column", () => {
  const glass = rule(".tty-glass");
  assert.match(glass, /box-sizing:\s*border-box/);
  assert.match(glass, /\bpadding:\s*var\(--tty-margin\)/, "the text starts a margin in from where the glass clips");
  const margin = rule(".tty-room").match(/--tty-margin:\s*clamp\((\d+)px,/);
  assert.ok(margin && Number(margin[1]) >= 12, "at least 12px: the halation's tight blooms reach 9px");
});

test("the margin moves the clip edge, not the text", () => {
  // The tube's own inset gives the margin back, so the type stays where pack
  // #192 put it and fills the same share of the tube.
  const room = rule(".tty-room");
  const padding = rule(".tty-tube").match(/\bpadding:([^;]*);/)[1];
  for (const share of ["5.5%", "4%"]) {
    assert.ok(padding.includes(`calc(${share} - var(--tty-margin))`), `tube padding gives back the margin from ${share}`);
  }
  for (const [side, share] of [["right", "4%"], ["left", "9%"]]) {
    assert.ok(padding.includes(`var(--tty-inset-${side})`), `the tube is inset on the ${side}`);
    assert.ok(
      room.includes(`--tty-inset-${side}: max(0px, calc(${share} - var(--tty-margin)))`),
      `the ${side} inset gives back the margin from ${share}`,
    );
  }
});

// In a pane of the war room on a laptop (about 495 x 330 px) a 4:3 tube as
// tall as the pane is some 345 px wide, and 80 columns of the smallest type
// need 320 px between its insets: `CARRIER TONES DETECTED` and the last
// column of every map were off the glass (seen at 1382 x 734 and 1280 x 700).
test("a tube in a short, wide window is wide enough for 80 columns of the smallest type", () => {
  const number = (name) => Number(source.match(new RegExp(`const ${name} = ([\\d.]+)`))[1]);
  const columns = number("COLUMNS");
  const smallest = number("MIN_FONT_PX");
  const cell = 8 / number("BITMAP_PX");
  assert.match(source, /const MIN_TEXT_PX = Math\.ceil\(COLUMNS \* MIN_FONT_PX \* CELL_ASPECT\) \+ \d+;/);
  assert.equal(Math.ceil(columns * smallest * cell), 320);

  const width = rule(".tty-room").match(/--tty-width:([^;]*);/)[1].replace(/\s+/g, " ");
  assert.ok(width.includes("min( 100%, max("), "never wider than the window, and the wider of the two below");
  assert.ok(width.includes("calc((100vh - var(--tty-extra)) * 4 / 3)"), "4:3 at the window's height");
  assert.ok(
    width.includes("calc(<MIN_TEXT_PX>px + var(--tty-inset-left) + var(--tty-inset-right) + 2 * var(--tty-margin))"),
    "or what 80 columns and the glass's insets and margins take",
  );
  const tube = rule(".tty-tube");
  assert.match(tube, /\bwidth:\s*var\(--tty-width\)/);
  assert.match(tube, /max-height:\s*calc\(100vh - var\(--tty-extra\)\)/, "wider, never taller than the window");
  assert.match(rule(".tty-chrome"), /\bwidth:\s*var\(--tty-width\)/, "the strip over the tube keeps its width");
});
