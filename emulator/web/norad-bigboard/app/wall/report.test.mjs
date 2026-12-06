// The wall says what DEFCON it shows, so the operator's console in the same
// room reads the same number (real-wopr-programs#236). Walked without a
// browser: the wall's own director, frame by frame, and what it would say.

import test from "node:test";
import assert from "node:assert/strict";
import { DefconReport, SAY_AGAIN_SECONDS, wallUrl } from "./report.ts";
import { Director, LOOP } from "./show.ts";

const FRAME = 1 / 30;

/** Plays the wall from `from` to `to` seconds, and returns what it showed
 *  and what it said at each frame. */
function play(director, report, from, to, feed = null) {
  const frames = [];
  for (let now = from; now < to; now += FRAME) {
    const shown = director.show(now, feed, 0).defcon;
    frames.push({ now, shown, said: report.due(shown, now) });
  }
  return frames;
}

/** At every frame, the last DEFCON said is the one on the wall. */
function agrees(frames) {
  let last = null;
  for (const f of frames) {
    if (f.said !== null) last = f.said;
    assert.equal(last, f.shown, `at ${f.now.toFixed(2)} s the wall shows ${f.shown} and last said ${last}`);
  }
}

test("the wall says a room's DEFCON at its own address on the exchange", () => {
  assert.equal(wallUrl("https://wopr.example", "ABC234"), "https://wopr.example/api/room/ABC234/wall");
  assert.equal(wallUrl("", "ABC234"), "/api/room/ABC234/wall");
});

test("it says its DEFCON at once, when it changes, and again every few seconds", () => {
  const r = new DefconReport();
  assert.equal(r.due(5, 0), 5);
  assert.equal(r.due(5, 1), null);
  assert.equal(r.due(4, 1.2), 4);
  assert.equal(r.due(4, 1.2 + SAY_AGAIN_SECONDS - 0.1), null);
  assert.equal(r.due(4, 1.2 + SAY_AGAIN_SECONDS), 4);
  assert.equal(r.due(0, 20), null);
  assert.equal(r.due(6, 20), null);
});

test("through the loop it plays by itself, what it says is what it shows", () => {
  const frames = play(new Director(), new DefconReport(), 0, LOOP + 10);
  agrees(frames);
  // The loop goes all the way down and back to a quiet day.
  const said = frames.map((f) => f.said).filter((x) => x !== null);
  for (const level of [5, 4, 3, 2, 1]) assert.ok(said.includes(level), `never said ${level}`);
  assert.equal(said.at(-1), 5);
  // Never quiet for longer than the exchange believes it.
  let last = 0;
  for (const f of frames) {
    if (f.said !== null) last = f.now;
    assert.ok(f.now - last <= SAY_AGAIN_SECONDS + FRAME);
  }
});

test("jumping ahead to the last act, it says the last act's DEFCON, down to 1", () => {
  const d = new Director();
  const r = new DefconReport();
  d.played({ type: "room", mode: "real", climax: false, war: "off" }, 0);
  const quiet = play(d, r, 0, 10);
  agrees(quiet);
  assert.ok(quiet.every((f) => f.shown === 5));
  d.played({ type: "room", mode: "real", climax: true, war: "off" }, 10);
  const act = play(d, r, 10, 120);
  agrees(act);
  assert.equal(act.at(-1).shown, 1);
});

test("following David's war, it says the war's DEFCON", () => {
  const d = new Director();
  const r = new DefconReport();
  const frames = [];
  for (const [level, from] of [[4, 0], [3, 3], [2, 6]]) {
    frames.push(...play(d, r, from, from + 3, { defcon: level, status: "PLAYING", missiles: [] }));
  }
  agrees(frames);
  assert.deepEqual([...new Set(frames.map((f) => f.shown))], [4, 3, 2]);
});
