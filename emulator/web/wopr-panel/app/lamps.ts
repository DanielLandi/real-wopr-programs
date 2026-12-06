// Which of the cabinet's lamps burn at a given step.
//
// On film the lamps do not fade: each one is on or off, and the panels change
// in steps, several times a second. The machine runs sixteen looping patterns
// and, as a game runs toward DEFCON 1, the steps come faster and more lamps
// join in on top of the pattern, so the panels fill and quicken.
//
// When the exchange says what the machine is doing (feed.ts `MachineStatus`)
// the lamps show it:
//   - a step for every period program the machine runs, with a slow floor
//     when nothing runs (`tickClock`), so the machine is nearly still at the
//     front door and works when someone types;
//   - which four of the sixteen patterns the steps cycle through follows the
//     program the terminal is in (`familyOf`);
//   - the bars at the tower window's edges are the two arsenals, and the two
//     clusters in the window are the missiles each side has in the air, or,
//     in the ending, the tic-tac-toe board (`LampMeaning`).
// An exchange that says nothing gets the machine as it always was.
//
// Pure module, no clock and no DOM: a lamp's state is a function of the step
// counter, the density and what the lamps mean, so it can be checked under
// bare `node --test`.

import { BARS, EYES, LAMP_COUNT, LAMP_PATTERNS, MATRIX } from "./lampdata.ts";
import { bits } from "./lockin.ts";
import type { Board } from "./selfplay.ts";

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

/** The pattern families: the front door, Joshua, Global Thermonuclear War,
 *  and tic-tac-toe with every other game. Four patterns each. */
export const FAMILY = { frontDoor: 0, joshua: 1, war: 2, games: 3 } as const;

/** The family for where the terminal is (feed.ts `MachineStatus.at`) and the
 *  program it is in. Nobody on the line, or the operators' console, is the
 *  front door's. */
export function familyOf(at: string | null, program: string | null): number {
  if (at === "joshua") return FAMILY.joshua;
  if (at === "game") return program === "gtw" ? FAMILY.war : FAMILY.games;
  return FAMILY.frontDoor;
}

/** What the lamps that mean something show. */
export interface LampMeaning {
  /** Which four of the sixteen patterns the steps cycle through (`FAMILY`),
   *  or null: all sixteen. */
  family: number | null;
  /** The bars: warheads each side has left, 24 at the start, two a lamp.
   *  The United States on the left, the Soviet Union on the right. null: the
   *  bars run their pattern. */
  arsenal: { us: number; su: number } | null;
  /** The two clusters in the tower window: missiles in the air per side (the
   *  United States' on the left), or the tic-tac-toe board, X on the left
   *  and O on the right. null: they run their pattern. */
  eyes: { us: number; su: number } | { board: Board } | null;
}

/** The machine as it was before it was told anything. */
export const PATTERN_ONLY: LampMeaning = { family: null, arsenal: null, eyes: null };

/** Lamps in one bar graph, and in a side's two bars: the lower bar fills
 *  first, bottom up, then the upper. */
const BAR_LAMPS = 6;
export const BAR_SIDE = 2 * BAR_LAMPS;

/** Where lamp `i` of the bars stands in its side's column of twelve (0 the
 *  bottom of the lower bar), and which side it is. The model builds the left
 *  side's upper bar, then its lower, then the right side's, each bottom up
 *  (site repo, 3d/wopr build_wopr.py `tower_face_lamps`). */
export function barPlace(i: number): { side: "us" | "su"; level: number } {
  const b = i - BARS[0];
  const k = b % BAR_SIDE;
  const upper = Math.floor(k / BAR_LAMPS) === 0;
  return { side: b < BAR_SIDE ? "us" : "su", level: (upper ? BAR_LAMPS : 0) + (k % BAR_LAMPS) };
}

/** Lamps lit in a side's bars for so many warheads: two a lamp, the last
 *  one burning while a warhead is left. */
export function barLamps(warheads: number): number {
  return Math.max(0, Math.min(BAR_SIDE, Math.ceil(warheads / 2)));
}

/** The order a cluster's sixteen lamps light in as missiles go up (places
 *  row by row from the top left): the red centre first, then round the ring. */
const EYE_ORDER = [5, 10, 6, 9, 0, 15, 3, 12, 1, 14, 7, 8, 2, 13, 4, 11];
const EYE_RANK: number[] = [];
EYE_ORDER.forEach((at, k) => {
  EYE_RANK[at] = k;
});

/** A cluster is four lamps by four; a tic-tac-toe board three by three. The
 *  middle square is the red centre, an edge square two ring lamps, a corner
 *  the corner lamp. */
const SQUARE_OF_ROW = [0, 1, 1, 2];

/** Lamp `i` of the clusters: which side, and its place in the 4x4 (0 to 15,
 *  row by row from the top left). */
export function eyePlace(i: number): { side: "us" | "su"; at: number } {
  const e = i - EYES[0];
  return { side: e < 16 ? "us" : "su", at: e % 16 };
}

/** The square of the board a cluster lamp shows. */
export function squareOf(at: number): number {
  return SQUARE_OF_ROW[at >> 2] * 3 + SQUARE_OF_ROW[at & 3];
}

function meant(i: number, the: LampMeaning): boolean | null {
  if (the.arsenal !== null && i >= BARS[0] && i <= BARS[1]) {
    const { side, level } = barPlace(i);
    return level < barLamps(the.arsenal[side]);
  }
  if (the.eyes !== null && i >= EYES[0] && i <= EYES[1]) {
    const { side, at } = eyePlace(i);
    if ("board" in the.eyes) return the.eyes.board[squareOf(at)] === (side === "us" ? "X" : "O");
    return EYE_RANK[at] < Math.min(16, the.eyes[side]);
  }
  return null;
}

/** Is lamp `i` lit at `step`, with `density` percent agitation (16 = idle)?
 *
 *  The looping pattern always shows through: one of the sixteen, or of the
 *  four in the meaning's family. Above idle, each lamp also has its own
 *  chance of burning, re-drawn every 1, 2 or 4 steps (fixed per lamp) so the
 *  extra lamps flicker at different rates instead of all at once. The LED
 *  matrix in the middle of the tower window is behind the readout and stays
 *  dark; the bars and the clusters show what they mean, when they mean
 *  something. */
export function lampLit(i: number, step: number, density: number, the: LampMeaning = PATTERN_ONLY): boolean {
  if (i >= MATRIX[0] && i <= MATRIX[1]) return false;
  const told = meant(i, the);
  if (told !== null) return told;
  const s = ((step % 16) + 16) % 16;
  const pattern = the.family === null ? s : the.family * 4 + (s % 4);
  if (PATTERN_BITS[pattern][i] === 1) return true;
  const extra = density - IDLE_DENSITY;
  if (extra <= 0) return false;
  const hold = 1 << (bits(i, 0, 31) % 3);
  return bits(i, Math.floor(step / hold), 7) % 100 < extra;
}

/** How many lamps are lit at `step`: the slot's red spill follows it. */
export function litCount(step: number, density: number, the: LampMeaning = PATTERN_ONLY): number {
  let n = 0;
  for (let i = 0; i < LAMP_COUNT; i++) if (lampLit(i, step, density, the)) n++;
  return n;
}

// --- when the lamps step ----------------------------------------------------

/** The slowest the lamps step when the machine runs nothing: twice a second. */
export const FLOOR_MS = 500;
/** The closest two steps come, however much the machine is running. */
export const MIN_STEP_MS = 60;
/** Steps owed and not yet taken, at most: a burst of runs is a flurry, not
 *  seconds of catching up. */
export const MAX_OWED = 4;

/** What the lamps step on: a counter that rises once for everything the
 *  machine does (`source` says what it counts: program runs, or the beats of
 *  the ending), and how long they wait for it before stepping anyway. */
export interface Pace {
  source: string;
  count: number;
  floorMs: number;
}

export interface StepClock {
  step: number;
  /** When the next step is due if nothing happens. */
  due: number;
  /** When the last step was taken. */
  last: number;
  /** The counter as last seen, and what it counted. */
  seen: { source: string; count: number } | null;
  /** Steps owed to the counter, not yet taken. */
  owed: number;
}

export const START: StepClock = { step: 0, due: 0, last: -Infinity, seen: null, owed: 0 };

/** The clock at `now` (milliseconds). With no pace the lamps step every
 *  `timerMs` (stepMs: faster as DEFCON falls), as they always have. With one
 *  they step once for each rise of its counter, no closer than MIN_STEP_MS,
 *  and on its floor when it does not rise. A counter that falls, or starts
 *  counting something else, is taken as it is, with nothing owed. Still, the
 *  lamps hold where they are. */
export function tickClock(
  c: StepClock,
  now: number,
  pace: Pace | null,
  timerMs: number,
  still = false,
): StepClock {
  let { step, due, last, seen, owed } = c;
  const every = pace === null ? timerMs : pace.floorMs;
  if ((pace?.source ?? null) !== (seen?.source ?? null) && Number.isFinite(last)) {
    // Stepping on something else now: the next step is due on its terms,
    // from the last one taken.
    due = last + every;
  }
  if (pace === null) {
    seen = null;
    owed = 0;
  } else if (seen === null || seen.source !== pace.source || pace.count < seen.count) {
    seen = { source: pace.source, count: pace.count };
    owed = 0;
  } else if (pace.count > seen.count) {
    owed = Math.min(MAX_OWED, owed + (pace.count - seen.count));
    seen = { source: pace.source, count: pace.count };
  }
  if (still) return { step, due: now + every, last, seen, owed: 0 };
  if (owed > 0 && now - last >= MIN_STEP_MS) {
    step++;
    owed--;
    last = now;
    due = now + every;
  } else if (now >= due) {
    step++;
    last = now;
    // A tab left in the background catches up in one step, not hundreds.
    due = Math.max(due, now - 1000) + every;
  }
  return { step, due, last, seen, owed };
}
