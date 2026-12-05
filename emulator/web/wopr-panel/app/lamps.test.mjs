// The cabinet's lamps, checked against what the film shows of them: they are
// on or off and change in steps; the machine is alive with nothing running;
// and as the game runs down to DEFCON 1 the panels fill and quicken.

import test from "node:test";
import assert from "node:assert/strict";
import { BARS, EYES, LAMP_COUNT, MATRIX, SLOT } from "./lampdata.ts";
import {
  FLOOR_MS, MAX_OWED, MIN_STEP_MS, PATTERN_ONLY, START, barPlace, familyOf, lampLit, litCount, stepMs, tickClock,
} from "./lamps.ts";
import { agitation, lockin } from "./lockin.ts";

const densityAt = (defcon, status = "PLAYING") =>
  agitation(lockin({ defcon, status }), 0).density;

test("idle, the machine is already alive: lamps burn, and some change at every step", () => {
  const idle = agitation(lockin(null), 0).density;
  for (let step = 0; step < 32; step++) {
    const lit = litCount(step, idle);
    assert.ok(lit > LAMP_COUNT * 0.25 && lit < LAMP_COUNT * 0.6, `step ${step}: ${lit} lit`);
    let changed = 0;
    for (let i = 0; i < LAMP_COUNT; i++) {
      if (lampLit(i, step, idle) !== lampLit(i, step + 1, idle)) changed++;
    }
    assert.ok(changed > 20, `step ${step}: only ${changed} lamps changed`);
    assert.ok(changed < LAMP_COUNT / 2, `step ${step}: ${changed} lamps changed at once`);
  }
});

test("idle, the patterns loop without a seam", () => {
  const idle = agitation(lockin(null), 0).density;
  for (let i = 0; i < LAMP_COUNT; i++) {
    assert.equal(lampLit(i, 3, idle), lampLit(i, 19, idle));
  }
});

test("activity rises as the game runs: more lamps, faster steps, at every DEFCON", () => {
  let lit = 0;
  let hold = Infinity;
  for (const defcon of [5, 4, 3, 2, 1]) {
    // averaged over a loop, so one sparse step cannot hide the trend
    let total = 0;
    for (let step = 0; step < 16; step++) total += litCount(step, densityAt(defcon));
    assert.ok(total > lit, `DEFCON ${defcon}: ${total} lamp-steps, no more than before (${lit})`);
    lit = total;
    assert.ok(stepMs(defcon, false) < hold || defcon === 5, `DEFCON ${defcon} steps no faster`);
    hold = stepMs(defcon, false);
  }
  assert.ok(stepMs(1, true) < hold, "NO-WIN does not quicken the lamps further");
});

test("the LED matrix behind the readout stays dark", () => {
  for (const defcon of [5, 1]) {
    for (let step = 0; step < 16; step++) {
      for (let i = MATRIX[0]; i <= MATRIX[1]; i++) {
        assert.equal(lampLit(i, step, densityAt(defcon)), false);
      }
    }
  }
});

// --- what the lamps show when the exchange says what the machine is doing ---

const meaning = (more) => ({ ...PATTERN_ONLY, ...more });
const range = ([a, b]) => Array.from({ length: b - a + 1 }, (_, k) => a + k);

test("the patterns follow the program: four of the sixteen for each", () => {
  assert.equal(familyOf("front-door", null), 0);
  assert.equal(familyOf(null, null), 0);
  assert.equal(familyOf("joshua", null), 1);
  assert.equal(familyOf("game", "gtw"), 2);
  assert.equal(familyOf("game", "tictactoe"), 3);
  assert.equal(familyOf("game", "checkers"), 3);
  const slot = range(SLOT);
  for (const family of [0, 1, 2, 3]) {
    for (let step = 0; step < 16; step++) {
      // the pattern the step shows is one of the family's own four
      const own = family * 4 + (step % 4);
      const differs = slot.filter((i) => lampLit(i, step, 16, meaning({ family })) !== lampLit(i, own, 16));
      assert.equal(differs.length, 0, `family ${family} step ${step}`);
    }
  }
  // and the families look different from one another
  const at = (family) => slot.map((i) => lampLit(i, 0, 16, meaning({ family }))).join("");
  assert.equal(new Set([0, 1, 2, 3].map(at)).size, 4);
});

const barsLit = (the, step = 0) => {
  const out = { us: [], su: [] };
  for (const i of range(BARS)) if (lampLit(i, step, 60, the)) out[barPlace(i).side].push(barPlace(i).level);
  out.us.sort((a, b) => a - b);
  out.su.sort((a, b) => a - b);
  return out;
};

test("the bars are the two arsenals, two warheads a lamp, draining from the top", () => {
  const full = barsLit(meaning({ arsenal: { us: 24, su: 24 } }));
  assert.equal(full.us.length + full.su.length, 24);
  const war = barsLit(meaning({ arsenal: { us: 12, su: 5 } }));
  assert.deepEqual(war.us, [0, 1, 2, 3, 4, 5], "12 warheads: the lower bar, full");
  assert.deepEqual(war.su, [0, 1, 2], "5 warheads: three lamps, the last for the odd one");
  for (let step = 0; step < 16; step++) {
    assert.deepEqual(barsLit(meaning({ arsenal: { us: 0, su: 0 } }), step), { us: [], su: [] }, "spent: dark");
    assert.deepEqual(barsLit(meaning({ arsenal: { us: 12, su: 5 } }), step), war, "the bars do not flicker");
  }
  // with no war to show, the bars run their pattern (Joshua's, at step 3, is the eighth)
  const pattern = range(BARS).map((i) => lampLit(i, 7, 16));
  assert.deepEqual(range(BARS).map((i) => lampLit(i, 3, 16, meaning({ family: 1 }))), pattern);
});

const eyesLit = (the) => {
  const out = { us: [], su: [] };
  for (const i of range(EYES)) {
    if (lampLit(i, 5, 60, the)) out[i - EYES[0] < 16 ? "us" : "su"].push((i - EYES[0]) % 16);
  }
  return out;
};

test("the clusters count each side's missiles in the air", () => {
  assert.deepEqual(eyesLit(meaning({ eyes: { us: 0, su: 0 } })), { us: [], su: [] });
  const three = eyesLit(meaning({ eyes: { us: 3, su: 1 } }));
  assert.equal(three.us.length, 3);
  assert.equal(three.su.length, 1);
  assert.equal(eyesLit(meaning({ eyes: { us: 40, su: 16 } })).us.length, 16, "sixteen lamps at most");
  // one more missile, one more lamp, the others staying lit
  const four = eyesLit(meaning({ eyes: { us: 4, su: 1 } }));
  assert.ok(three.us.every((at) => four.us.includes(at)));
});

test("in the ending the clusters are the board: X on the left, O on the right", () => {
  const board = [" ", " ", "O", " ", "X", " ", " ", " ", " "];
  const lit = eyesLit(meaning({ eyes: { board } }));
  // the middle square is the red centre of the left cluster; a corner, the corner lamp
  assert.deepEqual(lit.us.sort((a, b) => a - b), [5, 6, 9, 10]);
  assert.deepEqual(lit.su, [3]);
});

// The clock, walked a frame (16 ms) at a time.
function walk(frames, pace, { timerMs = 167, still = false, from = START, at = 0 } = {}) {
  let c = from;
  let steps = 0;
  for (let f = 0; f < frames; f++) {
    const before = c.step;
    const p = typeof pace === "function" ? pace(f) : pace;
    c = tickClock(c, at + f * 16, p, timerMs, still);
    steps += c.step - before;
  }
  return { c, steps };
}

test("told nothing, the lamps step on the DEFCON timer as they always have", () => {
  const { steps } = walk(Math.round(2000 / 16), null, { timerMs: 167 });
  assert.ok(steps >= 11 && steps <= 13, `${steps} steps in two seconds`);
  assert.equal(walk(100, null, { still: true }).steps, 0);
});

test("the lamps step once for every program run, and twice a second when nothing runs", () => {
  // nothing runs for four seconds: the floor
  const quiet = walk(250, { source: "runs", count: 7, floorMs: FLOOR_MS });
  assert.ok(quiet.steps >= 8 && quiet.steps <= 9, `${quiet.steps} steps in four seconds of nothing`);
  // three runs at once: three steps, quickly, then the floor again
  const runs = { source: "runs", count: 10, floorMs: FLOOR_MS };
  const busy = walk(Math.round(400 / 16), runs, { from: quiet.c, at: 4000 });
  assert.equal(busy.steps, 3, "three runs, three steps");
  assert.ok(400 / 3 >= MIN_STEP_MS);
  // a burst of a hundred is a flurry, not seconds of catching up
  const burst = walk(Math.round(400 / 16), (f) => ({ source: "runs", count: f < 2 ? 10 : 110, floorMs: FLOOR_MS }),
    { from: busy.c, at: 5000 });
  // (the floor was due as the burst came: one step of its own)
  assert.equal(burst.steps, MAX_OWED + 1);
  // an exchange that restarted counts from nothing again: nothing is owed
  const restart = walk(Math.round(400 / 16), { source: "runs", count: 2, floorMs: FLOOR_MS }, { from: burst.c, at: 6000 });
  const unchanged = walk(Math.round(400 / 16), { source: "runs", count: 110, floorMs: FLOOR_MS }, { from: burst.c, at: 6000 });
  assert.equal(restart.steps, unchanged.steps, "a counter that fell owes no steps");
  // the ending counts its beats instead: switching is not a burst
  const beats = walk(Math.round(400 / 16), { source: "beats", count: 0, floorMs: Infinity }, { from: busy.c, at: 7000 });
  assert.equal(beats.steps, 0, "the ending steps on its beats alone");
});
