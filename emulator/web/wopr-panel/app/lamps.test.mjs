// The cabinet's lamps, checked against what the film shows of them: they are
// on or off and change in steps; the machine is alive with nothing running;
// and as the game runs down to DEFCON 1 the panels fill and quicken.

import test from "node:test";
import assert from "node:assert/strict";
import { LAMP_COUNT, MATRIX } from "./lampdata.ts";
import { lampLit, litCount, stepMs } from "./lamps.ts";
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
