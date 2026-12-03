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
const css = source.slice(source.indexOf("const css = `"), source.indexOf("`;", source.indexOf("const css = `")));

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
  const margin = rule(".tty-tube").match(/--tty-margin:\s*clamp\((\d+)px,/);
  assert.ok(margin && Number(margin[1]) >= 12, "at least 12px: the halation's tight blooms reach 9px");
});

test("the margin moves the clip edge, not the text", () => {
  // The tube's own inset gives the margin back, so the type stays where pack
  // #192 put it and fills the same share of the tube.
  const padding = rule(".tty-tube").match(/\bpadding:([^;]*);/)[1];
  for (const share of ["5.5%", "4%", "4%", "9%"]) {
    assert.ok(padding.includes(`calc(${share} - var(--tty-margin))`), `tube padding gives back the margin from ${share}`);
  }
});
