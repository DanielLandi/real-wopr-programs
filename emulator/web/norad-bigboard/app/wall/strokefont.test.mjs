import test from "node:test";
import assert from "node:assert/strict";
import { ADVANCE, GLYPH_H, GLYPH_W, hasGlyph, layout, textWidth } from "./strokefont.ts";
import { SCREEN_RECTS, SIDES, STRIP, WALL_H, WALL_W } from "./geometry.ts";

test("every glyph stays in its cell, give or take a comma's tail", () => {
  for (const ch of "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.:,'-/><?()[]#*=+!%") {
    assert.ok(hasGlyph(ch), ch);
    for (const poly of layout(ch, 0, 0, GLYPH_H)) {
      assert.ok(poly.length >= 2, `${ch}: a stroke needs two points`);
      for (const [x, y] of poly) {
        assert.ok(x >= 0 && x <= GLYPH_W, `${ch} x=${x}`);
        assert.ok(y >= 0 && y <= GLYPH_H + 1, `${ch} y=${y}`);
      }
    }
  }
  assert.ok(hasGlyph(" "));
  assert.ok(!hasGlyph("~"));
});

test("textWidth is what layout draws", () => {
  const capH = 12;
  const polys = layout("CPE1704TKS", 5, 0, capH);
  const xs = polys.flat().map(([x]) => x);
  assert.equal(Math.min(...xs), 5);
  assert.ok(Math.abs(Math.max(...xs) - 5 - textWidth("CPE1704TKS", capH)) < 1e-9);
  assert.equal(textWidth("", capH), 0);
  // Tracking spreads the advances, not the letters.
  const u = capH / GLYPH_H;
  assert.ok(Math.abs(textWidth("AB", capH, 2) - (ADVANCE * 2 + GLYPH_W) * u) < 1e-9);
  // Lower case is drawn as capitals: the wall has no lower case.
  assert.deepEqual(layout("a", 0, 0, 6), layout("A", 0, 0, 6));
});

test("the wall is five screens over seven, the lower-centre one the widest", () => {
  assert.equal(SCREEN_RECTS.length, 12);
  const upper = SCREEN_RECTS.slice(0, 5);
  const lower = SCREEN_RECTS.slice(5);
  assert.ok(upper.every((r) => r.y === upper[0].y && r.w === upper[0].w));
  assert.ok(lower.every((r) => r.y === lower[0].y));
  assert.ok(upper[0].w > lower[0].w, "the upper row is the large one");
  const centre = lower[3];
  assert.ok(lower.every((r) => r === centre || r.w < centre.w));
  // Both rows span the same width, and nothing overlaps or leaves the wall.
  const right = (r) => r.x + r.w;
  assert.ok(Math.abs(right(upper[4]) - right(lower[6])) < 1e-6);
  assert.equal(upper[0].x, lower[0].x);
  const all = [...SCREEN_RECTS, STRIP, SIDES.left, SIDES.right];
  for (const r of all) {
    assert.ok(r.x >= 0 && right(r) <= WALL_W + 1e-6 && r.y >= 0 && r.y + r.h <= WALL_H + 1e-6);
  }
  for (let i = 0; i < all.length; i++) {
    for (let j = i + 1; j < all.length; j++) {
      const a = all[i];
      const b = all[j];
      const apart = right(a) <= b.x || right(b) <= a.x || a.y + a.h <= b.y || b.y + b.h <= a.y;
      assert.ok(apart, `rects ${i} and ${j} overlap`);
    }
  }
});
