// Which of the cabinet's lamps burn at a given step.
//
// On film the lamps do not fade: each one is on or off, and the panels change
// in steps, several times a second. Idle, the machine runs its sixteen looping
// patterns. As a game runs toward DEFCON 1 the steps come faster and more
// lamps join in on top of the pattern, so the panels fill and quicken.
//
// Pure module, no clock and no DOM: a lamp's state is a function of the step
// counter and the feed-derived density, so it can be checked under bare
// `node --test`.

import { LAMP_COUNT, LAMP_PATTERNS, MATRIX } from "./lampdata.ts";
import { bits } from "./lockin.ts";

/** The density the panel shows with nothing running (lockin.ts `agitation`). */
export const IDLE_DENSITY = 16;

/** Milliseconds a lamp pattern holds before the next step, by DEFCON. Six
 *  steps a second idle, as in the renders; twelve at DEFCON 1. */
export function stepMs(defcon: number, aborted: boolean): number {
  if (aborted) return 70;
  return { 5: 167, 4: 140, 3: 118, 2: 98, 1: 83 }[defcon] ?? 167;
}

const PATTERN_BITS: readonly Uint8Array[] = LAMP_PATTERNS.map((hex) => {
  const out = new Uint8Array(LAMP_COUNT);
  for (let i = 0; i < LAMP_COUNT; i++) {
    out[i] = (parseInt(hex[i >> 2], 16) >> (3 - (i & 3))) & 1;
  }
  return out;
});

/** Is lamp `i` lit at `step`, with `density` percent agitation (16 = idle)?
 *
 *  The looping pattern always shows through. Above idle, each lamp also has
 *  its own chance of burning, re-drawn every 1, 2 or 4 steps (fixed per lamp)
 *  so the extra lamps flicker at different rates instead of all at once. The
 *  LED matrix in the middle of the tower window is behind the readout and
 *  stays dark. */
export function lampLit(i: number, step: number, density: number): boolean {
  if (i >= MATRIX[0] && i <= MATRIX[1]) return false;
  if (PATTERN_BITS[((step % 16) + 16) % 16][i] === 1) return true;
  const extra = density - IDLE_DENSITY;
  if (extra <= 0) return false;
  const hold = 1 << (bits(i, 0, 31) % 3);
  return bits(i, Math.floor(step / hold), 7) % 100 < extra;
}

/** How many lamps are lit at `step`: the slot's red spill follows it. */
export function litCount(step: number, density: number): number {
  let n = 0;
  for (let i = 0; i < LAMP_COUNT; i++) if (lampLit(i, step, density)) n++;
  return n;
}
