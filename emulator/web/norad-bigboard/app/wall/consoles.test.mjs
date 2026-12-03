// Putting the consoles away: the choice (stored, overridden by the URL) and
// the wall's place in the window with and without them.

import test from "node:test";
import assert from "node:assert/strict";
import { consolesShown, consolesValue, screensWidth, wallBox } from "./consoles.ts";

test("the consoles show unless the visitor put them away", () => {
  assert.equal(consolesShown(null, null), true);
  assert.equal(consolesShown(null, "on"), true);
  assert.equal(consolesShown(null, "off"), false);
  assert.equal(consolesShown(null, "garbage"), true);
});

test("the stored choice round-trips", () => {
  assert.equal(consolesShown(null, consolesValue(false)), false);
  assert.equal(consolesShown(null, consolesValue(true)), true);
});

test("?consoles= overrides the stored choice; anything else is ignored", () => {
  assert.equal(consolesShown("off", "on"), false);
  assert.equal(consolesShown("on", "off"), true);
  assert.equal(consolesShown("off", null), false);
  assert.equal(consolesShown("maybe", "off"), false);
  assert.equal(consolesShown("", null), true);
});

test("without the consoles the wall sits in the middle of the window", () => {
  for (const [vw, vh] of [
    [2000, 1180],
    [1440, 900],
    [390, 844],
    [3440, 800],
  ]) {
    const bare = wallBox(vw, vh, false);
    const room = wallBox(vw, vh, true);
    assert.ok(Math.abs(bare.top + bare.h / 2 - vh / 2) < 0.5, `${vw}x${vh} centred`);
    assert.ok(bare.h >= room.h, `${vw}x${vh} never smaller`);
    assert.ok(screensWidth(bare) <= vw + 1e-9, `${vw}x${vh} every screen whole`);
    assert.ok(bare.top + bare.h <= vh, `${vw}x${vh} fits the height`);
  }
});

test("a window wider than the wall gives it the height the consoles had", () => {
  const bare = wallBox(3440, 800, false);
  const room = wallBox(3440, 800, true);
  assert.ok(bare.h > room.h, `${bare.h} > ${room.h}`);
  assert.ok(bare.h > 0.95 * 800);
});

test("without the consoles the screens fill markedly more of the window", () => {
  for (const [vw, vh] of [
    [2000, 1180],
    [1440, 900],
    [390, 844],
  ]) {
    const bare = wallBox(vw, vh, false);
    const room = wallBox(vw, vh, true);
    assert.ok(bare.w * bare.h > 1.3 * room.w * room.h, `${vw}x${vh} markedly larger`);
    assert.ok(bare.top >= 0 && bare.top + bare.h <= vh, `${vw}x${vh} nothing off the top or bottom`);
  }
});

test("showing the consoles again gives today's layout", () => {
  const room = wallBox(1440, 900, true);
  assert.equal(room.w, 1440);
  assert.ok(Math.abs(room.h - 1440 / (1600 / 420)) < 1e-9);
});
