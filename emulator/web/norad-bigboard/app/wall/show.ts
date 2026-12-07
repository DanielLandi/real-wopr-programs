// What the wall is showing. One pure function of time (the loop the wall
// plays by itself) or of the live game feed turns into a `Show`, and
// `programs()` turns a Show into twelve screen programs for draw.ts. No
// canvas, no clock, no React: the whole arc can be walked under bare
// `node --test`.
//
// The arc is the film's: a quiet wall at DEFCON 5, launch detection, the
// attack and the falling DEFCON, the launch code locking in on the
// lower-centre screen through the tic-tac-toe, the whole code blinking, a
// dark second, the scenario sweep ending in `WINNER: NONE`, the closing
// lines on navy.

import type { GtwFeed, RoomStage, Scene } from "../feed.ts";
import {
  MISSILE_FIELDS,
  NAMED_BASES,
  SOVIET_CITIES,
  SOVIET_LAUNCH_SITES,
  SUB_STATIONS,
  US_CITIES,
  WORLD_DOTS,
  type LonLat,
  type Place,
} from "./places.ts";

export type MapId =
  | "world"
  | "polar"
  | "usa"
  | "ussr"
  | "westcoast"
  | "northwest"
  | "asia"
  | "neusa"
  | "europe";

/** A salvo: `n` parallel tracks from a to b, drawn up to progress p. */
export interface Track {
  a: LonLat;
  b: LonLat;
  p: number;
  n: number;
  /** Per-track seed (arc height, lane spacing). */
  k: number;
}

export interface Bloom {
  at: LonLat;
  /** Size, 0..1.6; 1 is a full detonation disc. */
  r: number;
}

export interface Mark {
  at: LonLat;
  kind: "sub" | "ringsub" | "ring" | "zone" | "target" | "hex" | "ship" | "plane";
  label?: string;
  /** Whose it is, when a feed says; unmarked hulls are Soviet. */
  tone?: "us" | "su";
}

export interface TextBlock {
  lines: string[];
  /** Corner the block hangs from. */
  at: "tl" | "tr" | "bl" | "bc";
  tone?: "label" | "dim";
  /** A callout pinned to a place instead of a corner. */
  pin?: LonLat;
}

export type Prog =
  | { k: "off" }
  | {
      k: "map";
      map: MapId;
      text?: TextBlock[];
      caption?: { text: string; at: "top" | "bottom" };
      marks?: Mark[];
      names?: { name: string; at: LonLat }[];
      tracks?: Track[];
      blooms?: Bloom[];
      /** 0..1 blue haze behind the blooms. */
      wash?: number;
    }
  | { k: "text"; tone: "green" | "orange" | "blue"; lines: string[]; chars: number; small?: boolean }
  | { k: "code"; text: string }
  | { k: "ttt"; cells: string; hollow: boolean }
  | { k: "table"; rows: { name: string; winner: boolean }[] }
  | { k: "closing"; lines: string[] };

export type Stage = "peace" | "detect" | "attack" | "ttt" | "sweep" | "dark" | "closing";

export interface Show {
  stage: Stage;
  /** Seconds since the stage began: drives reveals. */
  s: number;
  /** A free-running clock: drives tickers and the hunted code characters. */
  clock: number;
  defcon: number;
  tracks: Track[];
  blooms: Bloom[];
  /** How many launch-code characters are locked, or null when the code
   *  screen is not up yet. */
  locked: number | null;
  /** The ten characters on the code screen (`huntText`); with `locked`. */
  code: string | null;
  /** The code is found: seconds since its last character locked. It blinks
   *  (`codeLit`) until the screens go dark. */
  found?: number;
  /** The dark second after the code is found: every screen is off except the
   *  code's, which keeps the whole code on it. */
  keepCode?: boolean;
  /** Ships and aircraft a live feed reports, drawn on the world screen. */
  marks?: Mark[];
  /** A live feed's event lines (HIT ..., EXCHANGE ...), newest last. */
  events?: string[];
  /** A live war's targets, the ones the player typed, in the order typed:
   *  the attack names these and zooms in on the first. Absent, the wall
   *  plays the film's own (Seattle, Las Vegas). */
  targets?: Place[];
  /** The viewer asked for less motion: the sweep does not flash. */
  calm?: boolean;
  /** A live ending (the terminal's scene, `endingAt`): the boards it has
   *  shown, newest first... */
  boards?: string[];
  /** ...the strategies it has played, and how far the table is filled... */
  sweep?: { names: string[]; state: SweepState; filled: number };
  /** ...and the closing lines as far as they have been typed. */
  closing?: string[];
}

// ---------------------------------------------------------------- timeline

/** Stage start times of the loop, in seconds. */
export const T = {
  peace: 0,
  detect: 24,
  attack: 44,
  ttt: 90,
  /** The last character locks and the whole code blinks... */
  found: 116,
  /** ...then every screen is dark for a second before the sweep. */
  blank: 119,
  sweep: 120,
  dark: 180,
  closing: 185,
  end: 222,
} as const;
export const LOOP = T.end;

const DEFCON_AT: [number, number][] = [
  [T.detect, 4],
  [T.attack, 3],
  [60, 2],
  [78, 1],
  [T.closing + 12, 5],
];

const CODE_UP_AT = 56;
/** When each launch-code character locks during the loop: one every six
 *  seconds or so from just after the code goes up, the last at `T.found`,
 *  near the end of the tic-tac-toe. No character is hunted alone for longer
 *  than the others were, and five are fixed (the film's legible frame,
 *  `CODE_ORDER`) as tic-tac-toe starts. */
const FIRST_LOCK_AT = CODE_UP_AT + 2;
const LOCK_AT = Array.from({ length: 10 }, (_, n) => FIRST_LOCK_AT + (n * (T.found - FIRST_LOCK_AT)) / 9);

export function stageAt(t: number): Stage {
  if (t < T.detect) return "peace";
  if (t < T.attack) return "detect";
  if (t < T.ttt) return "attack";
  if (t < T.blank) return "ttt";
  if (t < T.sweep) return "dark";
  if (t < T.dark) return "sweep";
  if (t < T.closing) return "dark";
  return "closing";
}

// ------------------------------------------------------------ determinism

/** Deterministic avalanche hash: the wall's only source of "randomness". */
export function bits(a: number, b: number, c: number): number {
  let h = (Math.imul(a, 374761393) + Math.imul(b, 668265263) + Math.imul(c, 2246822519)) >>> 0;
  h = Math.imul(h ^ (h >>> 13), 1274126177) >>> 0;
  return (h ^ (h >>> 16)) >>> 0;
}

const unit = (a: number, b: number, c: number) => bits(a, b, c) / 4294967296;
const pick = <X>(xs: X[], a: number, b: number, c: number): X => xs[bits(a, b, c) % xs.length];
const clamp01 = (x: number) => Math.max(0, Math.min(1, x));

// ------------------------------------------------------------ launch code

export const CODE = "CPE1704TKS";

/** The order the characters lock in. The film's one legible mid-crack frame
 *  shows C, P, 1, 0 and 4 fixed and the other five still cycling, so those
 *  five come first; the order within each half is ours. */
export const CODE_ORDER = [0, 1, 6, 3, 5, 8, 2, 9, 7, 4];

/** Characters found, as a live feed says (`code`: the game's `CODE n`, in
 *  step with the war it is running). A feed from before the game said so
 *  has found none. */
export function codeFound(feed: { code?: number }): number {
  const n = Math.floor(Number(feed.code ?? 0));
  return Number.isFinite(n) ? Math.max(0, Math.min(CODE.length, n)) : 0;
}

const POOL = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789";

const WRONG = POOL.length - 1;

/** What a position tries is the film's blur: a fresh character fifteen or
 *  more times a second. The characters come in passes of the 35 wrong ones,
 *  each once, every pass in a shuffled order of its own (seeded by the
 *  position and the pass, so the eye never catches a loop), and a pass never
 *  begins on the character the one before ended on. The right character is
 *  in none of them: it is shown only when the position locks. Pass `k` of
 *  position `i`; passes are numbered on from 0 at the code going up (a hunt
 *  whose lock is not known yet), or back from -1 at the lock, so that a
 *  position's last pass ends as it locks. */
function shuffled(i: number, k: number): string[] {
  const tries = [...POOL].filter((c) => c !== CODE[i]);
  for (let n = tries.length - 1; n > 0; n--) {
    const j = bits(i * 7919 + n, k, 1704) % (n + 1);
    [tries[n], tries[j]] = [tries[j], tries[n]];
  }
  return tries;
}
export function huntPass(i: number, k: number): string {
  const pass = shuffled(i, k);
  // Its first two change places if the first is where the last pass ended
  // (which no swap moves: a pass is only ever changed at its start).
  if (pass[0] === shuffled(i, k - 1)[WRONG - 1]) [pass[0], pass[1]] = [pass[1], pass[0]];
  return pass.join("");
}
/** The `n`th character position `i` tries, `n` counted as the passes are. */
const tryAt = (i: number, n: number): string => {
  const k = Math.floor(n / WRONG);
  return huntPass(i, k)[n - k * WRONG];
};

/** How fast a position changes: the one the machine is working on, a blur;
 *  the ones still waiting their turn, a little slower but never still. */
const ACTIVE_RATE = 18;
const WAITING_RATE = 12;
/** The one being worked on runs at full speed for its last two passes, or
 *  from its turn if that is later, coming up to speed over a short ramp:
 *  the hunt that leads to its lock is as few passes as the time allows. */
const ACTIVE_PASSES = 2;
const RAMP = 0.4;
const ACTIVE_SECONDS = (ACTIVE_PASSES * WRONG + ((ACTIVE_RATE - WAITING_RATE) * RAMP) / 2) / ACTIVE_RATE;
/** Characters tried from `since` (where the speed-up starts) to `t`; negative before it. */
const tries = (since: number, t: number): number => {
  const x = t - since;
  if (x <= 0) return WAITING_RATE * x;
  if (x <= RAMP) return WAITING_RATE * x + ((ACTIVE_RATE - WAITING_RATE) * x * x) / (2 * RAMP);
  return WAITING_RATE * RAMP + ((ACTIVE_RATE - WAITING_RATE) * RAMP) / 2 + ACTIVE_RATE * (x - RAMP);
};

/** The hunt as the wall knows it, on one clock: when the code went up, and
 *  when each character locks, in the order they lock (`CODE_ORDER`).
 *  `-Infinity` for one fixed from the start, `Infinity` for one whose lock
 *  is not known yet. */
export interface Hunt {
  from: number;
  locks: number[];
}

/** What position `i`, the one that locks `rank`-th, shows at `clock`. The
 *  machine works on one position at a time, in `CODE_ORDER`: its turn starts
 *  when the one before it locks. */
function trying(hunt: Hunt, i: number, rank: number, clock: number): string {
  const lock = hunt.locks[rank];
  const turn = Math.max(hunt.from, rank > 0 ? hunt.locks[rank - 1] : -Infinity);
  if (Number.isFinite(lock)) {
    // Counted back from the lock: the last pass ends as it comes.
    const since = Math.max(turn, lock - ACTIVE_SECONDS);
    const left = Math.ceil(tries(since, lock) - tries(since, clock));
    return tryAt(i, -Math.max(1, left));
  }
  // A lock not known yet (a live war locks as the game finds it): counted
  // on from the code going up, the next in line at full speed and the rest
  // waiting.
  const rate = turn === hunt.from ? ACTIVE_RATE : WAITING_RATE;
  return tryAt(i, Math.floor(rate * Math.max(0, clock - hunt.from)));
}

/** The ten characters on the code screen at `clock`. */
export function huntText(hunt: Hunt, clock: number): string {
  let out = "";
  for (let i = 0; i < CODE.length; i++) {
    const rank = CODE_ORDER.indexOf(i);
    out += clock >= hunt.locks[rank] ? CODE[i] : trying(hunt, i, rank, clock);
  }
  return out;
}

/** The found code blinks: on for a little longer than it is off, about
 *  three times in two seconds, starting lit as the last character lands.
 *  Three seconds of it (the program's, `wopr/main.f90`) end lit. */
const BLINK_SECONDS = 0.66;
const BLINK_LIT = 0.36;
export const codeLit = (found: number): boolean => found % BLINK_SECONDS < BLINK_LIT;

/** A hunt of which only how many are fixed is known (a live war). */
const openHunt = (from: number, locked: number): Hunt => ({
  from,
  locks: CODE_ORDER.map((_, rank) => (rank < locked ? -Infinity : Infinity)),
});

/** How many characters are fixed when tic-tac-toe starts in a live ending:
 *  the same five the loop has by then. The rest lock while it plays. */
export const TTT_LOCKED = 5;

// ------------------------------------------------------------ tic-tac-toe

const LINES = [
  [0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6],
];

function winner(cells: string[]): string | null {
  for (const [a, b, c] of LINES) {
    if (cells[a] !== " " && cells[a] === cells[b] && cells[b] === cells[c]) return cells[a];
  }
  return null;
}

/** Move orders of drawn games. The first is the board the film holds on
 *  (X O X / O X X / O X O); the rest are seeded playouts that end level. */
export const DRAWN_GAMES: number[][] = (() => {
  const games = [[0, 1, 2, 3, 4, 6, 5, 8, 7]];
  for (let seed = 1; games.length < 9 && seed < 4000; seed++) {
    const order = [0, 1, 2, 3, 4, 5, 6, 7, 8];
    for (let i = 8; i > 0; i--) {
      const j = bits(seed, i, 33) % (i + 1);
      [order[i], order[j]] = [order[j], order[i]];
    }
    const cells = Array<string>(9).fill(" ");
    let won = false;
    order.forEach((cell, n) => {
      cells[cell] = n % 2 === 0 ? "X" : "O";
      if (winner(cells)) won = true;
    });
    if (!won) games.push(order);
  }
  return games;
})();

/** Board after `moves` moves of game `g`, as nine characters. */
export function tttCells(g: number, moves: number): string {
  const order = DRAWN_GAMES[g % DRAWN_GAMES.length];
  const cells = Array<string>(9).fill(" ");
  for (let n = 0; n < Math.min(9, moves); n++) cells[order[n]] = n % 2 === 0 ? "X" : "O";
  return cells.join("");
}

/** What a screen's board shows `s` seconds into the tic-tac-toe stage:
 *  one slow game, then games that finish faster and faster. */
export function tttAt(s: number, screen: number): { cells: string; hollow: boolean } {
  if (s < 10) {
    const moves = Math.floor(s / 0.9) + 1;
    return { cells: tttCells(0, moves), hollow: moves > 9 };
  }
  const x = s - 10;
  // Eleven ticks a game: nine moves and two to hold the drawn board.
  const tick = Math.floor((x + 0.22 * x * x) / 0.4) + screen * 4;
  const move = tick % 11;
  return { cells: tttCells(1 + Math.floor(tick / 11) + screen, move + 1), hollow: move >= 9 };
}

// ---------------------------------------------------------- the scenarios

/** The first of the strategies W.O.P.R. plays out, in screen order, as the
 *  pack's own `wopr/scenarios.inc` carries them (source spellings kept). */
export const SCENARIOS = [
  "USSR FIRST STRIKE", "U.S. FIRST STRIKE", "NATO / WARSAW PACT", "FAR EAST STRATEGY",
  "US USSR ESCALATION", "MIDDLE EAST WAR", "USSR CHINA ATTACK", "INDIA PAKISTAN WAR",
  "MEDITERRANEAN WAR", "HONGKONG VARIANT", "SEATO DECAPITATING", "CUBAN PROVOCATION",
  "INADVERTENT INCIDENT", "U.S. DOMESTIC", "ATLANTIC HEAVY", "CUBAN PARAMILITARY",
  "NICARAGUAN PREEMPTIVE", "PACIFIC TERRITORIAL", "BURMESE THEATERWIOE", "TURKISH DECOY",
  "NATO ALERT", "ARGENTINA ESCALATION", "ICELAND MAXIMUM", "ARABIAN THEATERWIDE",
  "U.S. SUBVERSION", "AUSTRAILIAN MANEUVER", "ARABIAN DIVERSION", "NATO LIMITED",
  "SUDAN SURPRISE", "NATO TERRITORIAL", "ZAIRE ALLIANCE", "ICELANDIC INCIDENT",
  "ENGLISH ESCALATION", "ZAIRE CAMPAIGN", "EASTERN PARAMILITARY", "MIDDLE EAST HEAVY",
  "MEXICAN TAKEOVER", "CHAD ALERT", "SAUDI MANEUVER", "AFRICAN TERRITORIAL",
];

/** The loop's first scenario, as the terminal's first row is: the map alone
 *  for half a second, the missiles in the air for three, the picture left up
 *  for a second and a half... */
const SWEEP_MAP = 0.5;
const SWEEP_FLIGHT = 3.1;
const SWEEP_LEFT_UP = 1.5;
const SWEEP_SLOW = SWEEP_MAP + SWEEP_FLIGHT + SWEEP_LEFT_UP;
/** ...and its quickest ones: as fast as is comfortable to watch. */
const SWEEP_QUICK = 0.45;
/** How long scenario `i` of the loop's sweep is up: each seven eighths of
 *  the one before, as the terminal's watched rows are (`wopr/main.f90`,
 *  run_ending), down to the quickest, with no step. */
const SWEEP_DECAY = 7 / 8;
const sweepSeconds = (i: number) => Math.max(SWEEP_QUICK, SWEEP_SLOW * SWEEP_DECAY ** i);
/** Between one scenario and the next the maps go dark for a beat:
 *  `SWEEP_BEAT` seconds before the second, seven eighths of that before
 *  each after it, as on the terminal's table (`wopr/main.f90`, run_ending),
 *  and none once it would be less than a flicker. None before the first: it
 *  comes out of the dark second. */
const SWEEP_BEAT = 0.8;
const sweepGap = (i: number) => {
  const gap = i === 0 ? 0 : SWEEP_BEAT * SWEEP_DECAY ** (i - 1);
  return gap >= 0.05 ? gap : 0;
};
/** When each scenario's dark beat begins within the sweep (its start, when
 *  it has none)... */
export const SWEEP_CLEARS: number[] = [];
/** ...and when its map goes up with its name; the last entry is when the
 *  last one ends. */
export const SWEEP_STARTS: number[] = (() => {
  const starts: number[] = [];
  let at = 0;
  SCENARIOS.forEach((_, i) => {
    SWEEP_CLEARS.push(at);
    at += sweepGap(i);
    starts.push(at);
    at += sweepSeconds(i);
  });
  starts.push(at);
  return starts;
})();
/** When the last scenario ends and `WINNER:  NONE` holds. */
export const SWEEP_VERDICT_AT = SWEEP_STARTS[SWEEP_STARTS.length - 1];
/** A scenario of the loop that is up for less than this is one of the fast
 *  ones (`SweepState.fast`). */
const SWEEP_FAST_UNDER = 0.75;
/** The same for a live ending: a row of the terminal's table that is up for
 *  less than this (its twenty-first, the first after the watched ones, and
 *  every one after). */
const LIVE_FAST_UNDER = 0.3;
/** When a scenario of the loop that is up for `seconds` launches its
 *  missiles and when they land, after it goes up. The quickest ones land two
 *  fifths of the way through, launched a sixth of the way to the impact; the
 *  first launches after `SWEEP_MAP` and lands `SWEEP_FLIGHT` later. Those in
 *  between are in between, by how far they are from either, so each is a
 *  little shorter than the one before in every part, as on the terminal's
 *  table. */
const strikeTimes = (seconds: number) => {
  const slow = (seconds - SWEEP_QUICK) / (SWEEP_SLOW - SWEEP_QUICK);
  const quickImpact = 0.4 * SWEEP_QUICK;
  const impact = quickImpact + slow * (SWEEP_MAP + SWEEP_FLIGHT - quickImpact);
  const launch = quickImpact / 6 + slow * (SWEEP_MAP - quickImpact / 6);
  return { launch, impact };
};

export interface SweepState {
  /** Scenario being played, or SCENARIOS.length once the verdict is up. */
  index: number;
  /** 0..1 through the current scenario. */
  phase: number;
  /** One of the fast scenarios: its last quarter is a dark frame, so the
   *  screens flash, and asked for less motion it holds one picture. */
  fast?: boolean;
  /** The strike: seconds since its launch (negative while the map is up
   *  alone, with the scenario's name)... */
  flown: number;
  /** ...and how long it is in the air. It lands when `flown` reaches this,
   *  and that is when the row's `NONE` goes up. */
  flight: number;
  /** The maps are dark for a beat before the next scenario: this one is
   *  over (`landed`), the next not yet named. */
  clear?: boolean;
}

/** A scenario that has been played out: everything landed. */
const landed = (index: number): SweepState => ({ index, phase: 1, flown: 60, flight: 0 });

export function sweepAt(s: number): SweepState {
  if (s >= SWEEP_VERDICT_AT) return landed(SCENARIOS.length);
  let index = 0;
  while (SWEEP_CLEARS[index + 1] <= s) index++;
  if (s < SWEEP_STARTS[index]) return { ...landed(index - 1), clear: true };
  const seconds = sweepSeconds(index);
  const t = s - SWEEP_STARTS[index];
  const { launch, impact } = strikeTimes(seconds);
  return { index, phase: t / seconds, fast: seconds < SWEEP_FAST_UNDER, flown: t - launch, flight: impact - launch };
}

// ------------------------------------------------------------ the strikes
// What a strategy looks like on the maps.
//
// In a terminal's ending the first strategies, the ones slow enough to
// watch, are wars the executive played (`wopr/main.f90`, play_war, from its
// theatre table `wopr/theatres.inc`), and the scene carries their flights:
// the wall draws those and nothing else for such a row (`toldFlights`).
//
// What follows here is the wall's own picture, made up from a strategy's
// name and row: for the rows a scene has no flights for (the blur), and for
// the sweep the wall plays with no terminal (the loop, and the ending after
// a war nobody's terminal ended), where there is no program to ask. Where a
// name says who strikes whom, they do; the rest are fought somewhere chosen
// by their row. Every one of them ends with both powers' missiles in the
// air: that is why the winner is NONE.

/** One missile, or a bundle of them: it leaves at `t0` and lands at `t1`,
 *  as shares of the strike's time in the air. */
interface Flight {
  a: LonLat;
  b: LonLat;
  n: number;
  k: number;
  t0: number;
  t1: number;
  /** Its detonation, as `Bloom.r`. */
  size: number;
}

/** A side in a war: where it launches from, and what of it is a target. */
interface Side {
  from: LonLat[];
  to: LonLat[];
}
const places = (ps: Place[]): LonLat[] => ps.map((p) => p.at);
const ATLAS: LonLat[] = [...WORLD_DOTS, ...places(US_CITIES), ...places(SOVIET_CITIES)];
/** The cities in a box of the map: west, south, east, north. */
const region = (w: number, s: number, e: number, n: number): Side => {
  const ps = ATLAS.filter(([lon, lat]) => lon >= w && lon <= e && lat >= s && lat <= n);
  return { from: ps, to: ps };
};
const US: Side = { from: MISSILE_FIELDS, to: [...places(US_CITIES), ...MISSILE_FIELDS] };
const USSR: Side = { from: [...SOVIET_LAUNCH_SITES, ...SUB_STATIONS], to: places(SOVIET_CITIES) };
const SIBERIA: Side = {
  from: SOVIET_LAUNCH_SITES.filter(([lon]) => lon > 75),
  to: places(SOVIET_CITIES).filter(([lon]) => lon > 65),
};
const CHINA = region(100, 20, 127, 46);

/** The strategies whose names say where they are fought, and between whom.
 *  `first`: the first side strikes and the second answers. `powers`: the
 *  two sides are the powers themselves. */
const THEATRES: { name: RegExp; a: Side; b: Side; first?: boolean; powers?: boolean }[] = [
  { name: /^USSR FIRST STRIKE/, a: USSR, b: US, first: true },
  { name: /^U\.S\. FIRST STRIKE/, a: US, b: USSR, first: true },
  { name: /US USSR/, a: US, b: USSR, powers: true },
  { name: /USSR CHINA/, a: SIBERIA, b: CHINA },
  { name: /NATO|PACT/, a: region(-10, 36, 12.9, 61), b: region(13, 41, 45, 61) },
  { name: /FAR EAST/, a: CHINA, b: region(127.1, 30, 160, 55) },
  { name: /MIDDLE EAST/, a: region(29, 20, 40, 34.5), b: region(40.1, 20, 60, 38) },
  { name: /INDIA PAKISTAN/, a: region(72.5, 8, 92, 30), b: region(60, 23, 75, 36) },
  { name: /MEDITERRANEAN/, a: region(-10, 37.1, 30, 45.6), b: region(-8, 29, 37, 37) },
  { name: /HONGKONG/, a: region(105, 10, 123, 26), b: region(100, 28, 127, 46) },
  { name: /SEATO/, a: region(92, -8, 125, 19), b: CHINA },
  { name: /CUBAN/, a: region(-92, 8, -64, 24), b: region(-98, 25, -75, 34) },
];

/** The flights of the strategy `name` in row `row` (0 is the first). */
const strikes = (() => {
  const made = new Map<string, Flight[]>();
  return (name: string, row: number): Flight[] => {
    const key = `${row}|${name}`;
    const have = made.get(key);
    if (have) return have;
    const seed = row + 1;
    const flights: Flight[] = [];
    // The first strikes' detonations are small, so the country under one
    // can still be made out while its picture is left up. They swell row by
    // row to the size of the verdict's, which merge and fill a screen.
    const swell = 1 + 0.65 * clamp01(row / 18);
    /** `count` flights from one side at the other: launched over a tenth of
     *  the time from `leave`, landing over a tenth of it up to `land` (the
     *  first of them then exactly). The first `bundles` are salvos of three. */
    const wave = (salt: number, from: LonLat[], to: LonLat[], count: number, leave: number, land: number, bundles = 0) => {
      if (from.length === 0 || to.length === 0) return;
      for (let i = 0; i < count; i++) {
        const a = pick(from, seed, i, salt);
        const at = bits(seed, i, salt + 1) % to.length;
        // (Where both sides are the same places, never at itself.)
        const b = to[at] === a ? to[(at + 1) % to.length] : to[at];
        if (a === b) continue;
        flights.push({
          a,
          b,
          n: i < bundles ? 3 : 1,
          k: bits(seed, i, salt + 2),
          t0: leave + 0.1 * unit(seed, i, salt + 3),
          t1: land - (i === 0 ? 0 : 0.1 * unit(seed, i, salt + 4)),
          size: swell * (0.35 + unit(seed, i, salt + 5) * 0.55),
        });
      }
    };
    const theatre = THEATRES.find((t) => t.name.test(name));
    if (theatre?.first) {
      // The strike, and the answer launched while it is still in the air:
      // it lands a moment after, and that is the impact.
      wave(10, theatre.a.from, theatre.b.to, 24, 0, 0.9, 4);
      wave(20, theatre.b.from, theatre.a.to, 14, 0.3, 1, 2);
    } else if (theatre?.powers) {
      // A few each way, and then the rest.
      wave(10, US.from, USSR.to, 4, 0, 0.85, 1);
      wave(20, USSR.from, US.to, 4, 0.04, 0.88, 1);
      wave(30, US.from, USSR.to, 14, 0.3, 1);
      wave(40, USSR.from, US.to, 14, 0.34, 1);
    } else {
      // A war somewhere, which lands first; then the powers', as always.
      // Somewhere is where the name says, or a place picked by the row.
      const [lon, lat] = pick(WORLD_DOTS, seed, 0, 50);
      const local = region(lon - 16, lat - 12, lon + 16, lat + 12);
      const { a, b } = theatre ?? { a: local, b: local };
      wave(10, a.from, b.to, 8, 0, 0.85, 2);
      wave(20, b.from, a.to, 8, 0.03, 0.88, 2);
      wave(30, US.from, USSR.to, 10, 0.35, 1);
      wave(40, USSR.from, US.to, 10, 0.38, 1);
    }
    if (made.size > 400) made.clear();
    made.set(key, flights);
    return flights;
  };
})();

/** Everything, everywhere: what is on the maps under `WINNER:  NONE`. */
const EVERYTHING: Flight[] = (() => {
  const from = [...MISSILE_FIELDS, ...SOVIET_LAUNCH_SITES, ...SUB_STATIONS];
  const to = [...places(US_CITIES), ...places(SOVIET_CITIES), ...WORLD_DOTS.slice(0, 96)];
  return Array.from({ length: 110 }, (_, i) => ({
    a: pick(from, 9999, i, 1),
    b: pick(to, 9999, i, 2),
    n: 1,
    k: bits(9999, i, 3),
    t0: 0,
    t1: 1,
    size: 0.55 + unit(9999, i, 4) * 0.9,
  }));
})();

/** A detonation is there at once, at this share of its size, and swells to
 *  the whole of it in `BLOOM_GROWS` seconds. */
const BLOOM_POP = 0.4;
const BLOOM_GROWS = 0.25;

/** `told`: the flights a scene carries, by row (`toldFlights`). A row that
 *  has them is drawn from them, and from nothing else. */
function sweepWar(
  sw: SweepState,
  calm: boolean,
  names: string[] = SCENARIOS,
  told?: Map<number, Flight[]>,
): { tracks: Track[]; blooms: Bloom[] } {
  const verdict = sw.index >= names.length;
  // Asked for less motion, the fast scenarios hold one picture instead of
  // a new one every half second.
  const held = calm && !verdict && sw.fast === true;
  const flights = verdict
    ? EVERYTHING
    : held
      ? strikes("", 12)
      : (told?.get(sw.index) ?? strikes(names[sw.index] ?? "", sw.index));
  const over = verdict || held;
  // How far the strike has got, 0 at the launch to 1 at the impact. A row
  // with no time for a flight is all impact.
  const fly = over || sw.flight <= 0 ? (over || sw.flown >= 0 ? 1 : 0) : clamp01(sw.flown / sw.flight);
  const tracks: Track[] = [];
  const blooms: Bloom[] = [];
  for (const f of flights) {
    const p = clamp01((fly - f.t0) / (f.t1 - f.t0));
    if (p <= 0) continue;
    tracks.push({ a: f.a, b: f.b, p, n: f.n, k: f.k });
    if (p < 1) continue;
    const since = over ? BLOOM_GROWS : sw.flown - f.t1 * Math.max(0, sw.flight);
    blooms.push({ at: f.b, r: f.size * (BLOOM_POP + (1 - BLOOM_POP) * clamp01(since / BLOOM_GROWS)) });
  }
  return { tracks, blooms };
}

// --------------------------------------------------------------- the war

interface Salvo {
  a: LonLat;
  b: LonLat;
  n: number;
  /** Launch time and flight time, seconds on the loop clock. */
  t0: number;
  dur: number;
}

const city = (name: string): LonLat => {
  const c = [...US_CITIES, ...SOVIET_CITIES, ...NAMED_BASES].find((p) => p.name === name);
  if (!c) throw new Error(`no such place: ${name}`);
  return c.at;
};

/** The loop's attack, in the film's order: two bundles over the pole at the
 *  targets David typed, then the bases, then everything. */
const SALVOS: Salvo[] = (() => {
  const s: Salvo[] = [
    { a: [40.6, 62.9], b: city("SEATTLE"), n: 5, t0: 29, dur: 46 },
    { a: [60.6, 53.1], b: city("LAS VEGAS"), n: 5, t0: 32, dur: 50 },
    { a: [35.8, 54.0], b: city("LORING"), n: 4, t0: 45, dur: 40 },
    { a: [89.8, 55.3], b: city("GRAND FORKS"), n: 4, t0: 47, dur: 40 },
    { a: SUB_STATIONS[2], b: city("SAN FRANCISCO"), n: 3, t0: 46, dur: 22 },
    { a: SUB_STATIONS[10], b: city("WASHINGTON DC"), n: 3, t0: 50, dur: 22 },
    { a: SUB_STATIONS[8], b: city("NEW YORK"), n: 3, t0: 55, dur: 22 },
  ];
  // The exchange: single tracks both ways, launched across half a minute.
  for (let i = 0; i < 46; i++) {
    const outbound = i % 2 === 0;
    const a = outbound ? pick(MISSILE_FIELDS, i, 1, 7) : pick(SOVIET_LAUNCH_SITES, i, 2, 7);
    const b = outbound
      ? pick(SOVIET_CITIES, i, 3, 7).at
      : i % 6 === 1
        ? pick(MISSILE_FIELDS, i, 4, 7)
        : pick(US_CITIES, i, 5, 7).at;
    s.push({ a, b, n: 1, t0: 54 + i * 0.62 + unit(i, 6, 7), dur: 20 + unit(i, 8, 7) * 12 });
  }
  return s;
})();

/** The loop's attack with its opening on the targets the player typed: the
 *  two bundles over the pole go at the first two (both at the one, if he
 *  typed one), and any more he typed get a smaller bundle each, close
 *  behind. A target in the Soviet Union is struck from the missile fields.
 *  The bases, the subs and the exchange are the film's. */
function aimedSalvos(targets: Place[]): Salvo[] {
  const opening = SALVOS.slice(0, 2);
  const aimed = (b: LonLat, i: number, from: LonLat): LonLat =>
    b[0] < -30 ? from : MISSILE_FIELDS[(i * 3) % MISSILE_FIELDS.length];
  const first = opening.map((s, i) => {
    const b = targets[i % targets.length].at;
    return { ...s, a: aimed(b, i, s.a), b };
  });
  const more = targets.slice(2, 8).map((p, j) => {
    const s = opening[j % 2];
    return { ...s, a: aimed(p.at, j + 2, s.a), b: p.at, n: 3, t0: s.t0 + 2 + j * 1.5 };
  });
  return [...first, ...more, ...SALVOS.slice(2)];
}

/** Tracks in the air `t` seconds into the loop (or into `salvos`). */
export function loopTracks(t: number, salvos: Salvo[] = SALVOS): Track[] {
  const tracks: Track[] = [];
  salvos.forEach((s, i) => {
    if (t < s.t0) return;
    tracks.push({ a: s.a, b: s.b, n: s.n, p: clamp01((t - s.t0) / s.dur), k: bits(i, 77, 1) });
  });
  return tracks;
}

// ------------------------------------------------------------ building it

const LOOP_HUNT: Hunt = { from: CODE_UP_AT, locks: LOCK_AT };

/** The wall on its own: the loop at `t` seconds. */
export function demoShow(t: number, calm = false): Show {
  const at = ((t % LOOP) + LOOP) % LOOP;
  const stage = stageAt(at);
  let defcon = 5;
  for (const [from, level] of DEFCON_AT) if (at >= from) defcon = level;
  const up = at >= CODE_UP_AT && at < T.dark;
  const locked = up ? LOCK_AT.filter((x) => at >= x).length : null;
  const code = up ? huntText(LOOP_HUNT, at) : null;
  const since = stage === "dark" ? (at < T.sweep ? T.blank : T.dark) : T[stage];
  const base = { stage, clock: at, defcon, locked, code, calm, s: at - since };
  if (stage === "sweep") return { ...base, ...sweepWar(sweepAt(base.s), calm) };
  if (stage === "dark") return { ...base, tracks: [], blooms: [], ...(at < T.sweep ? { keepCode: true } : {}) };
  if (stage === "closing") return { ...base, tracks: [], blooms: [] };
  const found = at >= T.found ? { found: at - T.found } : {};
  return { ...base, ...found, tracks: stage === "peace" ? [] : loopTracks(Math.min(at, T.ttt)), blooms: [] };
}

// ------------------------------------------------------- the real world
// A room played as the real world (emulator/node/app/roomstage.py) has no
// loop. The wall is quiet until David's terminal starts a war, and the
// film's last act is asked for.

/** The wall with nothing happening, `t` seconds after it went quiet: DEFCON
 *  5, the surveillance pages turning, for as long as it lasts. */
export function quietShow(t: number, calm = false): Show {
  const at = Math.max(0, t);
  return { ...demoShow(0, calm), s: at, clock: at };
}

/** Where on the loop the last act starts: launch detection, a few seconds
 *  before the first tracks come over the pole. */
const CLIMAX_FROM = T.detect + 3;
/** The loop's attack runs to here and stops: everything in the air has
 *  landed or nearly, DEFCON 1, half the launch code found. */
const CLIMAX_HOLD = T.ttt - 0.01;
/** The code as the last act hunts it: the loop's hunt as far as the
 *  characters fixed when tic-tac-toe begins, and the rest never found. The
 *  ending the terminal plays finds them (`endingAt`). */
const CLIMAX_HUNT: Hunt = {
  from: CODE_UP_AT,
  locks: LOCK_AT.map((at, rank) => (rank < TTT_LOCKED ? at : Infinity)),
};

/** The last act, `c` seconds after the room jumped ahead to it: the loop's
 *  launch detection and attack, then held at the brink of the ending, the
 *  code still being hunted, until a terminal plays tic-tac-toe by itself.
 *  It is David's game, days later: `targets`, the ones the player typed in
 *  the room's war, are named and struck first. With none (nobody played a
 *  war the wall saw), the film's Seattle and Las Vegas. */
export function climaxShow(c: number, calm = false, targets: Place[] = []): Show {
  const clock = CLIMAX_FROM + Math.max(0, c);
  const at = Math.min(clock, CLIMAX_HOLD);
  const shown = demoShow(at, calm);
  const up = clock >= CODE_UP_AT;
  const theirs = targets.length
    ? { targets, tracks: shown.tracks.length ? loopTracks(Math.min(at, T.ttt), aimedSalvos(targets)) : [] }
    : {};
  return {
    ...shown,
    ...theirs,
    clock,
    s: clock - T[shown.stage === "detect" ? "detect" : "attack"],
    locked: up ? CLIMAX_HUNT.locks.filter((x) => clock >= x).length : null,
    code: up ? huntText(CLIMAX_HUNT, clock) : null,
  };
}

/** The part of a live feed the wall reads. */
export type LiveFeed = Pick<GtwFeed, "defcon" | "status" | "missiles"> &
  Partial<Pick<GtwFeed, "code" | "targetStates" | "aircraft" | "ships" | "events" | "aimed">>;

const KNOWN_PLACES = [...US_CITIES, ...NAMED_BASES, ...SOVIET_CITIES];
const letters = (s: string) => s.replace(/[^A-Z]/gi, "").toUpperCase();

/** The places the player aimed at, as the wall names them: the game says
 *  `LASVEGAS` at whole degrees, the wall `LAS VEGAS` where its map has it.
 *  A name the wall does not know is matched by where it is (`WASHINGTON` is
 *  the wall's `WASHINGTON DC`), and failing that shown as the game sent it. */
export function placeAimed(aimed: NonNullable<LiveFeed["aimed"]>): Place[] {
  return aimed.map(({ name, position }) => {
    const byName = KNOWN_PLACES.find((p) => letters(p.name) === letters(name));
    if (byName) return byName;
    let near: Place | null = null;
    let best = 1;
    for (const p of KNOWN_PLACES) {
      const d = Math.max(Math.abs(p.at[0] - position[0]), Math.abs(p.at[1] - position[1]));
      if (d <= best) [near, best] = [p, d];
    }
    return near ?? { name, at: position };
  });
}

/** The ground each zoomed-in map covers, [west, south, east, north] (draw.ts
 *  projects them), smallest first: the attack's first screen zooms in on
 *  the first target the player typed with the first that holds it. */
export const REGIONS: [MapId, [number, number, number, number]][] = [
  ["northwest", [-128.5, 45.3, -116.5, 50.3]],
  ["westcoast", [-127, 32, -112.5, 42.4]],
  ["neusa", [-89, 35.5, -66, 47.5]],
  ["europe", [10, 35, 80, 68]],
  ["asia", [50, 27, 128, 61]],
];

/** The zoomed-in map for a place: the smallest region holding it, else the
 *  whole country it is in. */
export function regionFor(at: LonLat): MapId {
  const [lon, lat] = at;
  const hit = REGIONS.find(([, [w, s, e, n]]) => lon >= w && lon <= e && lat >= s && lat <= n);
  return hit ? hit[0] : lon < -30 ? "usa" : "ussr";
}

/** Where a ship or aircraft is now, between where it left and where it is
 *  bound, as a mark with its id. */
function moving(kind: "ship" | "plane", t: NonNullable<LiveFeed["ships"]>[number]): Mark {
  const p = clamp01(t.progress);
  return {
    kind,
    label: t.id,
    tone: t.side === "US" ? "us" : "su",
    at: [t.from[0] + (t.to[0] - t.from[0]) * p, t.from[1] + (t.to[1] - t.from[1]) * p],
  };
}

/** True while a war is being played in the room. A finished war keeps being
 *  relayed (its last frame, for ever), so NO-WIN on its own is not live. */
export function isLive(feed: LiveFeed | null): boolean {
  return feed !== null && feed.status !== "NO-WIN";
}

/** The wall following a live game: DEFCON, tracks and impacts come from the
 *  feed; `s` is how long the wall has been in this stage. */
export function liveShow(feed: LiveFeed, s: number, clock: number, codeFrom = clock): Show {
  const defcon = feed.defcon >= 1 && feed.defcon <= 5 ? feed.defcon : 5;
  const flying = feed.missiles.length > 0;
  const stage: Stage = flying || defcon <= 3 ? "attack" : defcon === 4 ? "detect" : "peace";
  // The code screen goes up at DEFCON 4; how much of it is found is the game's.
  const locked = defcon <= 4 ? codeFound(feed) : null;
  return {
    stage,
    s,
    clock,
    defcon,
    locked,
    // `codeFrom` is when the code went up: the wall does not know when the
    // game will find the next character, so the hunt is open-ended until it does.
    code: locked === null ? null : huntText(openHunt(codeFrom, locked), clock),
    tracks: feed.missiles.map((m, i) => ({
      a: m.from,
      b: m.to,
      p: clamp01(m.progress),
      n: 3,
      k: bits(i, 77, 1),
    })),
    blooms: (feed.targetStates ?? [])
      .filter((x) => x.status === "hit")
      .map((x) => ({ at: x.position, r: 1 })),
    marks: [
      ...(feed.ships ?? []).map((t) => moving("ship", t)),
      ...(feed.aircraft ?? []).map((t) => moving("plane", t)),
    ],
    events: feed.events ?? [],
    // The feed names them only while they fly; the Director remembers them
    // for the rest of the war.
    targets: placeAimed(feed.aimed ?? []),
  };
}

/** The ending, `s` seconds after a live war reached NO-WIN: the same sweep,
 *  dark and closing lines the loop plays. Null once it is over. */
export function finaleShow(s: number, calm = false): Show | null {
  const t = T.sweep + s;
  return t < T.end ? demoShow(t, calm) : null;
}
export const FINALE_SECONDS = T.end - T.sweep;

/** How long a war that reached NO-WIN holds its last picture, waiting for
 *  the player's terminal to play the ending (it does on the player's next
 *  line, which may come a while after the room ended the war), before the
 *  wall plays the sweep by itself. The last of that wait is the found code
 *  blinking and then a dark second, as long as the terminal's are. */
export const ENDING_WAIT_SECONDS = 90;
const OWN_FOUND = T.blank - T.found;
const OWN_BLANK = T.sweep - T.blank;

// ----------------------------------------------------------- screen text
// Status lines in the wall's own terse vocabulary. Where a line is legible
// in a reference frame it is that line; the rest are in the same dialect.

const NAVAL_TYPES = ["DESTROYER", "AIRCRAFT CARRIER", "STRATEGIC NUCLEAR SUBMARINE"];
const NAVAL_STATIONS: LonLat[][] = [
  [[-38, 52], [-22, 61], [8, 72], [142, 38], [160, 46], [22, 34], [58, 16], [-150, 40]],
  [[-12, 58], [150, 42], [30, 34]],
  [[-58, 36], [-46, 44], [-30, 56], [-142, 44], [-150, 30], [172, 48], [5, 70], [-66, 30]],
];

const GREEN_PAGES = [
  [
    "STS TRACE: 0345 37/6588 TGK",
    "STS CMCD RQST: VFY RTN",
    "LK INIT AUTO/CONF HNGL CONS 21",
    "RQT 37-5535-5889",
    "SGT WRKNG 53E2F8E8BCH HK",
    "",
    "STS CONFG: 32F/8 OF IHHG : OTL VFY",
    "STS 2,334: 6542 TY/CLR",
    "SYS CONFG: 32F/8 OF IHHG : 66-2224",
  ],
  [
    "SST ALLOCATE COMM CH 35 SELCOD 35480",
    "LT TRANSFER INCOMING: DDF GN ORY",
    "SAGE COMM CONFIGURE: CLEAR ALASKA",
    "SAGE OP VFY: 65/TK PRCD 14/3545",
    "STL (COMMSAGE): 56/DGS",
    "BN DTA AVLB: CH 704 SELECT 35/2110",
    "",
    "STS RQST: TRANSMIT EVENT FILE 35D2 SPOOL",
    "SYS INIT: LINK CONFIGURE 35F TO 35D88 TP",
    "ASSGN IMMD: SPOOL CMMD 354F CODE ENTRY 2",
    "TIMREF: 32-65107 RECHECK 21R TIMREF 35F5",
    "RQST ORIG: VFY STATUS ALERT 7] A3",
    "SELECT: 54D6D5",
  ],
];

const ORANGE_PAGE = [
  "ADTL: RECONFIGURE 320NG ASW PATROL",
  "GT: 321F TRANSFER DF-54FG",
  "RESET PTL: 655 DL/ FN INIT",
  "CPRT: ENTER 540 VHG SCAN",
  "WWR RQST: ASW S 354G5G",
  "IMPL 3205 IMMD: ADL RESTORE 3250",
  "LDF 5 TT: MONITOR ASW INCR 410",
  "DR: ATO REF DELETE TT03 INT 355",
  "DL FLG: SPOOLING FILE 321D50",
  "INIT: SYSTEM CHECK 325 0 RM",
  "TREF: 323F 45F/21 EXTERNAL",
  "INT: MONITOR SOSUS ARRAY UPDATE",
  "SVD TRANSFER PRCD 32/ROUTINE 4.22",
];

const BLUE_PAGE = [
  "RADRUG ROSTON       COLF POL 2 DR-VR",
  "ELRADTOAS REQ           VOL 3 AB",
  "COMSR REQ           VOL 4 PR 3 DR-VR",
  "TELROF RUV          VOL 5 PR 3 DR-VR",
];

const ALERT_PAGE = [
  "DSP RF LOC: SUB-LAUNCH DETECTION S07",
  "SYS REF: AUTO TN > MISSILE WARNING",
  "RQST ORIG: VFY STATUS ALERT 7] A3",
  "TRK BLOCK 32-651: INBOUND POLAR 201",
  "IMPL IMMD: TRNSFR 04 / SAC ALERT",
  "ASSGN IMMD: BMEWS CLEAR / THULE / FYLING",
  "TIMREF: 32-65107 RECHECK 21R",
  "CONFIRM: PAVE PAWS 2 SITES RPT",
  "STS RQST: TRANSMIT EVENT FILE 35D2",
  "SELECT: 54D6D5",
];

const CLOSING: [number, string][] = [
  [0, "GREETINGS PROFESSOR FALKEN"],
  [0, ""],
  [3.5, "HELLO"],
  [0, ""],
  [8, "A STRANGE GAME."],
  [11, "THE ONLY WINNING MOVE IS"],
  [13.2, "NOT TO PLAY."],
  [0, ""],
  [20, "HOW ABOUT A NICE GAME OF CHESS?"],
];

/** The closing lines `s` seconds in, typed a character at a time. */
export function closingLines(s: number): string[] {
  const out: string[] = [];
  for (const [at, line] of CLOSING) {
    if (line === "") {
      out.push("");
      continue;
    }
    const chars = Math.floor((s - at) * 22);
    if (chars <= 0) break;
    out.push(line.slice(0, chars));
  }
  while (out.length && out[out.length - 1] === "") out.pop();
  return out;
}

/** Characters of a page typed out after `s` seconds. */
const typed = (s: number, cps = 70) => Math.max(0, Math.floor(s * cps));
const count = (s: number, per: number, max: number) =>
  Math.max(0, Math.min(max, Math.floor(s * per)));

// --------------------------------------------------------------- programs

const OFF: Prog = { k: "off" };
/** Index of the wide lower-centre screen, the one that carries the code. */
export const CODE_SCREEN = 8;
export const SCREENS = 12;

const usHeader: TextBlock = {
  at: "tl",
  lines: [
    "3215 IMPL IMMD: TRNSFR 04 / CONFIGURE GRFC DSPL S07",
    "ASSGN SE PRTN DSPS02 TO DSP S08 RESCALE SMBL RESET",
    "SYS REF: AUTO TN > SOVIET SUBMARINE ACTIVITY 32-651",
  ],
};

function peace(show: Show): Prog[] {
  const { s, clock } = show;
  const turn = Math.floor(clock / 7) % NAVAL_TYPES.length;
  const page = Math.floor(clock / 16) % GREEN_PAGES.length;
  const progs: Prog[] = [
    {
      k: "map",
      map: "westcoast",
      text: [{ at: "tl", lines: ["SYS RSP: INIT GR DSP FDGRAT 32-321/34"] }],
    },
    { k: "map", map: "usa", text: [usHeader], marks: subs("sub") },
    {
      k: "map",
      map: "world",
      text: [
        {
          at: "bc",
          lines: [
            "STS D: SOVIET NAVAL DEPLOYMENT",
            `TYPE: ${NAVAL_TYPES[turn]}`,
            "CT DPLY REF 3525F: NVOP EF",
            "BN DTA AVLB: CH 704 SELECT 612",
          ],
        },
      ],
      marks: NAVAL_STATIONS[turn].map((at) => ({ at, kind: "ship" as const })),
    },
    {
      k: "map",
      map: "ussr",
      text: [
        { at: "tl", lines: ["GDKL 366X8G 4SF"] },
        { at: "tr", lines: ["BN DTA AVLB: 3215"] },
        { at: "tl", pin: [82.9, 55], lines: ["NOVOSIBIRSK", "ADF: 2105", "DF: 17962", "FL: 4019"] },
        {
          at: "bl",
          lines: [
            "DRP UDT S12: SURVEILLANCE REPORT /32/X22 POLAR 201",
            "DSP RF LOC: DRV STS PRELIMINARY ANALYSIS UPDATE 147",
            "TP SRV4: STATUS ADL 0157.416 [DELTA]",
          ],
        },
      ],
      marks: [{ at: [82.9, 55], kind: "hex" }],
    },
    {
      k: "map",
      map: "asia",
      text: [
        { at: "tr", lines: ["SURVEILLANCE UPDATE DSF", "ATTN DT CONTROL CONS 3"] },
        { at: "bl", lines: ["STS DISPLAY: SPCL RPT PRELIMINARY"] },
      ],
    },
    OFF,
    OFF,
    { k: "text", tone: "blue", small: true, lines: BLUE_PAGE, chars: typed(s) },
    {
      k: "text",
      tone: "green",
      lines: GREEN_PAGES[page],
      chars: typed(clock % 16),
    },
    OFF,
    OFF,
    OFF,
  ];
  // Coming back from the ending, the screens light one after another.
  return progs.map((p, i) => (s < 0.4 + ((i * 5) % 12) * 0.22 ? OFF : p));
}

const subs = (kind: "sub" | "ringsub", n = SUB_STATIONS.length): Mark[] =>
  SUB_STATIONS.slice(0, n).map((at) => ({ at, kind }));

function detect(show: Show): Prog[] {
  const { s, tracks } = show;
  return [
    {
      k: "map",
      map: "usa",
      caption: { text: "SUB-LAUNCH DETECTION", at: "top" },
      marks: subs("ringsub", count(s - 1, 1.6, SUB_STATIONS.length)),
    },
    { k: "map", map: "polar", tracks },
    {
      k: "map",
      map: "world",
      caption: s > 3 ? { text: "MISSILE WARNING", at: "bottom" } : undefined,
      marks: show.marks,
      tracks,
    },
    {
      k: "map",
      map: "ussr",
      caption: { text: "LAUNCH DETECTION", at: "top" },
      marks: SOVIET_LAUNCH_SITES.slice(0, count(s - 4, 0.9, 7)).map((at) => ({
        at,
        kind: "ring" as const,
      })),
    },
    {
      k: "map",
      map: "asia",
      text: [{ at: "tr", lines: ["SURVEILLANCE UPDATE DSF", "ATTN DT CONTROL CONS 3"] }],
    },
    { k: "map", map: "westcoast", tracks },
    s > 2 ? { k: "map", map: "usa", text: [usHeader], marks: subs("sub") } : OFF,
    { k: "text", tone: "blue", lines: ALERT_PAGE, chars: typed(s, 40) },
    { k: "text", tone: "green", lines: GREEN_PAGES[1], chars: typed(s, 50) },
    s > 4 ? { k: "map", map: "europe" } : OFF,
    s > 6 ? { k: "text", tone: "orange", lines: ORANGE_PAGE, chars: typed(s - 6, 50) } : OFF,
    s > 8 ? { k: "map", map: "neusa", tracks } : OFF,
  ];
}

/** The film's targets, for the loop: the two David typed, then the bases
 *  the US screen names as the attack goes on. */
const FILM_TARGETS = ["SEATTLE", "LAS VEGAS", "GRAND FORKS", "LORING"];
const NORTHEAST = ["DETROIT", "CLEVELAND", "PITTSBURGH", "NEW YORK", "BOSTON", "WASHINGTON DC", "NORFOLK"];

function attack(show: Show): Prog[] {
  const { s, tracks, blooms, locked } = show;
  // A live war names what the player typed, all at once; the loop names the
  // film's, the bases a moment after the cities.
  const names = show.targets
    ? show.targets.filter((p) => p.at[0] < -30)
    : [...US_CITIES, ...NAMED_BASES]
        .filter((p) => FILM_TARGETS.includes(p.name))
        .slice(0, 2 + count(s - 6, 0.2, 2));
  // The first screen zooms in on the first target: Seattle in the film, in
  // a live war the first the player typed, or where the first warhead is
  // bound when the wall came in too late to see them typed.
  const first = show.targets ? show.targets[0] : names[0];
  const zoom = first ? regionFor(first.at) : tracks.length ? regionFor(tracks[0].b) : "usa";
  const wash = blooms.length ? 0.25 : 0;
  return [
    {
      k: "map",
      map: zoom,
      names: first ? [first] : [],
      marks: first ? [{ at: first.at, kind: "zone" }] : [],
      tracks,
      blooms,
      wash,
    },
    { k: "map", map: "usa", marks: subs("sub"), names, tracks, blooms, wash },
    { k: "map", map: "polar", tracks, blooms, wash },
    { k: "map", map: "world", marks: show.marks, tracks, blooms, wash },
    {
      k: "map",
      map: "ussr",
      caption: { text: "LAUNCH DETECTION", at: "top" },
      marks: SOVIET_LAUNCH_SITES.map((at) => ({ at, kind: "ring" as const })),
      tracks,
      blooms,
      wash,
    },
    { k: "map", map: "westcoast", tracks, blooms, wash },
    {
      k: "map",
      map: "usa",
      caption: { text: "SUB-LAUNCH DETECTION", at: "top" },
      marks: subs("ringsub"),
      blooms,
      wash,
    },
    show.events?.length
      ? { k: "text", tone: "blue", lines: show.events.slice(-10), chars: 9999 }
      : { k: "text", tone: "blue", lines: ALERT_PAGE, chars: typed(s + 20, 40) },
    locked === null
      ? { k: "text", tone: "green", lines: GREEN_PAGES[1], chars: typed(s + 20, 50) }
      : { k: "code", text: show.code ?? CODE },
    { k: "map", map: "europe", tracks, blooms, wash },
    { k: "text", tone: "orange", lines: ORANGE_PAGE, chars: typed(s + 14, 50) },
    {
      k: "map",
      map: "neusa",
      names: US_CITIES.filter((c) => NORTHEAST.includes(c.name)),
      tracks,
      blooms,
      wash,
    },
  ];
}

/** When each screen gives itself over to tic-tac-toe: the centre first. */
const TTT_JOIN = [14, 10, 0, 10, 14, 99, 18, 18, 99, 18, 18, 99];

/** How many boards behind the newest each screen is, in a live ending: the
 *  centre screen shows the board the terminal shows, the others a moment
 *  earlier, so the wall reads as several games at once. */
const TTT_LAG = [3, 1, 0, 2, 4, 0, 5, 7, 0, 6, 8, 0];

function tictactoe(show: Show): Prog[] {
  const frozen = attack({ ...show, s: 60 });
  return frozen.map((p, i) => {
    if (i === CODE_SCREEN) return { k: "code", text: show.code ?? CODE };
    if (show.s < TTT_JOIN[i]) return p;
    if (show.boards) {
      const cells = show.boards[Math.min(TTT_LAG[i], show.boards.length - 1)] ?? "         ";
      return { k: "ttt", cells, hollow: !cells.includes(" ") };
    }
    return { k: "ttt", ...tttAt(i === 2 ? show.s : Math.max(10, show.s), i) } as Prog;
  });
}

const SWEEP_MAPS: (MapId | null)[] = [
  "westcoast", "usa", "world", "ussr", "asia", null, "neusa", "europe", null, "polar", "ussr", null,
];

/** How many rows of the loop's table have their `NONE`: a row's lands as
 *  its strike does, as on the terminal's table (`wopr/main.f90`,
 *  run_ending), and the picture is left up for a beat before the next name. */
export function sweepFilled(sw: SweepState): number {
  return sw.index + (sw.flown >= sw.flight ? 1 : 0);
}

/** The STRATEGY / WINNER table: five rows a page, the right-hand screen on
 *  the page being filled and the left-hand one on the page before. */
export function sweepTable(
  sw: SweepState,
  side: "left" | "right",
  names: string[] = SCENARIOS,
  filled = sweepFilled(sw),
): Prog {
  const page = Math.floor(Math.min(sw.index, names.length - 1) / 5) - (side === "left" ? 1 : 0);
  if (page < 0) return { k: "table", rows: [] };
  const rows = names
    .slice(page * 5, page * 5 + 5)
    .map((name, n) => ({ name, n: page * 5 + n }))
    .filter((r) => r.n <= sw.index)
    .map((r) => ({ name: r.name, winner: r.n < filled }));
  return { k: "table", rows };
}

function sweep(show: Show): Prog[] {
  const names = show.sweep?.names ?? SCENARIOS;
  const sw = show.sweep?.state ?? sweepAt(show.s);
  const filled = show.sweep?.filled ?? sweepFilled(sw);
  const verdict = sw.index >= names.length;
  // Fast scenarios flash: the last quarter of each is a dark frame.
  const lit = verdict || !sw.fast || sw.phase < 0.72 || show.calm === true;
  // The haze comes up as the detonations do.
  const wash = lit ? 0.55 * clamp01(show.blooms.length / 12) : 0;
  return SWEEP_MAPS.map((map, i): Prog => {
    if (i === CODE_SCREEN) return { k: "code", text: CODE };
    if (map === null) return sweepTable(sw, i === 5 ? "left" : "right", names, filled);
    // Between strikes the maps are dark for a beat; the code and the two
    // tables stay up, so the wall reads as one simulation ending and the
    // next being set up, not as the machine going off.
    if (sw.clear) return OFF;
    const caption =
      map !== "world"
        ? undefined
        : { text: verdict ? "WINNER:  NONE" : names[sw.index], at: "bottom" as const };
    return {
      k: "map",
      map,
      caption,
      tracks: lit ? show.tracks : [],
      blooms: lit ? show.blooms : [],
      wash,
    };
  });
}

/** Twelve screen programs, upper row left to right, then the lower row. */
export function programs(show: Show): Prog[] {
  const progs = staged(show);
  // The code is found: whatever the wall is showing, the whole code is on
  // its screen, blinking.
  if (show.found !== undefined && show.stage !== "sweep" && show.stage !== "dark" && show.stage !== "closing") {
    progs[CODE_SCREEN] = codeLit(show.found) ? { k: "code", text: CODE } : OFF;
  }
  return progs;
}

function staged(show: Show): Prog[] {
  switch (show.stage) {
    case "peace":
      return peace(show);
    case "detect":
      return detect(show);
    case "attack":
      return attack(show);
    case "ttt":
      return tictactoe(show);
    case "sweep":
      return sweep(show);
    case "dark": {
      const progs = Array<Prog>(SCREENS).fill(OFF);
      if (show.keepCode) progs[CODE_SCREEN] = { k: "code", text: CODE };
      return progs;
    }
    case "closing":
      return Array.from({ length: SCREENS }, (_, i): Prog =>
        i === 2 ? { k: "closing", lines: show.closing ?? closingLines(show.s) } : OFF,
      );
  }
}

// ------------------------------------------------------------ live ending
// The terminal's ending, as the executive timed it (feed.ts `Scene`): each
// event at so many seconds after the scene began on the terminal's screen.

export interface Cue {
  /** Seconds after the ending began. */
  t: number;
  what: string;
  arg: string;
  /** A `TRK` beat: one flight of the war the executive played for a
   *  strategy. It leaves at `t`. */
  flight?: {
    /** The strategy's row, 0 for the first. */
    row: number;
    a: LonLat;
    b: LonLat;
    /** Seconds in the air. */
    air: number;
  };
}

/** `TRK <row> <lon> <lat> <lon> <lat> <air>`: the row (1 is the first),
 *  where the flight leaves from and where it is bound, in degrees, and how
 *  many character times it is in the air. */
const TRK = /^(\d{1,3})((?: -?\d{1,3}\.\d){4}) (\d{1,4})$/;
function flightOf(arg: string, charMs: number): Cue["flight"] | null {
  const m = TRK.exec(arg);
  if (!m) return null;
  const [lon1, lat1, lon2, lat2] = m[2].trim().split(" ").map(Number);
  if (Number(m[1]) < 1 || Math.abs(lon1) > 180 || Math.abs(lon2) > 180 || Math.abs(lat1) > 90 || Math.abs(lat2) > 90) return null;
  return { row: Number(m[1]) - 1, a: [lon1, lat1], b: [lon2, lat2], air: (Number(m[3]) * charMs) / 1000 };
}

/** A scene message as cues in the order they happen, `offset` seconds into
 *  the ending. (The executive lists a game's own beats before its own, so
 *  `CODE` comes after the boards it lands among.) A `TRK` that is not a
 *  flight is left out. */
export function cues(scene: Scene, offset = 0): Cue[] {
  const out: Cue[] = [];
  for (const e of scene.events) {
    const cue: Cue = { t: offset + (e.at * scene.char_ms) / 1000, what: e.what, arg: e.arg };
    if (e.what === "TRK") {
      const flight = flightOf(e.arg, scene.char_ms);
      if (!flight) continue;
      cue.flight = flight;
    }
    out.push(cue);
  }
  return out.sort((a, b) => a.t - b.t);
}

/** `CODE` is not a picture of its own: it says the launch code is complete,
 *  over whatever the wall is showing then. Nor is `TRK`: a flight is part
 *  of its row's picture. Every other beat is a picture (`LAUNCH` and `NONE`
 *  belong to their row's `STRATEGY`; `CLEAR` is the maps' dark beat before
 *  it). */
const pictures = (cs: Cue[]) => cs.filter((c) => c.what !== "CODE" && c.what !== "TRK");

/** The flights a scene carries, by row (0 is the first): each strategy the
 *  executive played slowly enough to watch, as it played it. Where from,
 *  where to, when each leaves and when it lands are the scene's; the wall
 *  adds only how a flight is drawn (its arc, one in six as a salvo of three,
 *  the size of its detonation, as its own pictures have them). A row the
 *  scene has no flights for is not in the map. */
const toldFlights = (() => {
  const made = new WeakMap<Cue[], Map<number, Flight[]>>();
  return (cs: Cue[]): Map<number, Flight[]> => {
    const have = made.get(cs);
    if (have) return have;
    const rows = new Map<number, Cue[]>();
    for (const c of cs) {
      if (!c.flight) continue;
      const row = rows.get(c.flight.row);
      if (row) row.push(c);
      else rows.set(c.flight.row, [c]);
    }
    const told = new Map<number, Flight[]>();
    for (const [row, flown] of rows) {
      // The strike's time in the air, as `endingAt` reckons it: from the
      // row's LAUNCH (its name, when it has none) to its NONE.
      const beat = (what: string) => cs.find((c) => c.what === what && c.arg.split(" ")[0] === String(row + 1))?.t;
      const launch = beat("LAUNCH") ?? beat("STRATEGY") ?? flown[0].t;
      const impact = beat("NONE") ?? Math.max(...flown.map((c) => c.t + c.flight!.air));
      const span = impact - launch;
      const seed = row + 1;
      const swell = 1 + 0.65 * clamp01(row / 18);
      told.set(row, flown.map((c, i) => {
        const t0 = span > 0 ? clamp01((c.t - launch) / span) : 0;
        const t1 = span > 0 ? clamp01((c.t + c.flight!.air - launch) / span) : 1;
        return {
          a: c.flight!.a,
          b: c.flight!.b,
          n: i % 6 === 0 ? 3 : 1,
          k: bits(seed, i, 12),
          t0: Math.min(t0, 0.999),
          t1: Math.max(t1, Math.min(t0, 0.999) + 0.001),
          size: swell * (0.35 + unit(seed, i, 15) * 0.55),
        };
      }));
    }
    made.set(cs, told);
    return told;
  };
})();
/** Seconds since an ending's code was found, or null if it has not been. */
function foundSince(cs: Cue[], s: number): number | null {
  const code = cs.find((c) => c.what === "CODE");
  return code && s >= code.t ? s - code.t : null;
}

/** The line's typing speed, characters a second (the relay's David line). */
const TYPED_CPS = 22;
const GREETING_TEXT = "GREETINGS PROFESSOR FALKEN";
/** How long the closing lines stay up after the last one is typed. */
export const CLOSING_HOLD = 40;
/** How long the greeting waits for an answer before the wall gives up. */
export const GREETING_WAIT = 600;

/** The closing screen: the greeting typed from `greet`, then HELLO when the
 *  professor answered (`hello`), then the verdict typed one line skipped
 *  below it, as the terminal types it. */
function closingAt(cs: Cue[], s: number): { lines: string[]; done: boolean } {
  const greet = cs.find((c) => c.what === "GREETING");
  const hello = cs.find((c) => c.what === "HELLO");
  const lines: string[] = [];
  const type = (text: string, from: number) => text.slice(0, Math.max(0, Math.floor((s - from) * TYPED_CPS)));
  const first = greet ? type(GREETING_TEXT, greet.t) : "";
  if (first) lines.push(first);
  if (!hello || s < hello.t) return { lines, done: greet ? s > greet.t + GREETING_WAIT : true };
  // The wall is never told what was typed (it is a shared screen): it shows
  // the film's word, as the film's wall does.
  lines.push("", "HELLO", "");
  let at = hello.t;
  for (const text of ["A STRANGE GAME.", "THE ONLY WINNING MOVE IS", "NOT TO PLAY.", "", "HOW ABOUT A NICE GAME OF CHESS?"]) {
    at += 1 / TYPED_CPS; // the line feed in front of it
    if (s < at) break;
    lines.push(type(text, at));
    at += text.length / TYPED_CPS;
  }
  while (lines.length && lines[lines.length - 1] === "") lines.pop();
  return { lines, done: s > at + CLOSING_HOLD };
}

/** What the wall shows `s` seconds into a live ending, or null once it is
 *  over (or has not begun: the terminal's first frame has not landed). */
export function endingAt(cs: Cue[], s: number, clock: number, calm = false): Show | null {
  const past = pictures(cs).filter((c) => c.t <= s);
  const last = past[past.length - 1];
  if (!last) return null;
  const since = (what: string) => {
    const c = cs.find((x) => x.what === what);
    return c ? s - c.t : 0;
  };
  const base = { clock, defcon: 1, locked: 10, code: CODE as string | null, calm, tracks: [], blooms: [] };
  switch (last.what) {
    case "TTT": {
      const boards = past
        .filter((c) => c.what === "TTT")
        .map((c) => c.arg.replace(/\./g, " "))
        .reverse();
      // The code is still being hunted while the machine plays itself: the
      // characters not yet fixed lock at even intervals, the last one when
      // the terminal says the code is found (`CODE`, a few seconds before
      // the self-play ends), or failing that as the sweep begins.
      const from = cs.find((c) => c.what === "TTT")!.t;
      const full = cs.find((c) => c.what === "CODE" || c.what === "STRATEGY" || c.what === "VERDICT")?.t ?? Infinity;
      const left = CODE.length - TTT_LOCKED;
      const hunt: Hunt = {
        from,
        locks: CODE_ORDER.map((_, rank) =>
          rank < TTT_LOCKED ? -Infinity : from + ((rank - TTT_LOCKED + 1) * (full - from)) / left),
      };
      const locked = hunt.locks.filter((t) => s >= t).length;
      const found = foundSince(cs, s);
      return { ...base, locked, code: huntText(hunt, s), ...(found === null ? {} : { found }),
               stage: "ttt", s: since("TTT"), boards };
    }
    case "CLEAR": {
      // The maps dark for a beat between one strike and the next: the last
      // one answered in the table, the next not named yet.
      const names = cs.filter((c) => c.what === "STRATEGY").map((c) => c.arg.replace(/^\d+ /, ""));
      const index = past.filter((c) => c.what === "STRATEGY").length - 1;
      const state: SweepState = { ...landed(index), clear: true };
      const filled = past.filter((c) => c.what === "NONE").length;
      return { ...base, stage: "sweep", s: since("STRATEGY"), sweep: { names, state, filled } };
    }
    case "STRATEGY":
    case "LAUNCH":
    case "NONE": {
      const plays = cs.filter((c) => c.what === "STRATEGY");
      const names = plays.map((c) => c.arg.replace(/^\d+ /, ""));
      const index = past.filter((c) => c.what === "STRATEGY").length - 1;
      const start = plays[index].t;
      // The row ends where the next begins: its dark beat, or its name.
      const after = String(index + 2);
      const next = cs.find((c) => c.what === "CLEAR" && c.arg === after)?.t ?? plays[index + 1]?.t ??
        cs.find((c) => c.what === "VERDICT")?.t ?? start + 1;
      // The strike is timed by the terminal: the missiles leave at the
      // row's LAUNCH (with its name, when the row has no time for the map
      // alone) and land at its NONE.
      const row = String(index + 1);
      const launch = cs.find((c) => c.what === "LAUNCH" && c.arg === row)?.t ?? start;
      const impact = cs.find((c) => c.what === "NONE" && c.arg === row)?.t ?? next;
      const state: SweepState = {
        index,
        phase: clamp01((s - start) / Math.max(0.01, next - start)),
        fast: next - start < LIVE_FAST_UNDER,
        flown: s - launch,
        flight: impact - launch,
      };
      const filled = past.filter((c) => c.what === "NONE").length;
      // The flights are the scene's, for every row it has them for.
      const told = toldFlights(cs);
      const war = sweepWar(state, calm, names, told);
      // Once the strategies come faster than a bloom can grow, the last
      // one's blooms stay up under the next: the screens fill, as in the film.
      if (state.fast && !calm && index > 0) {
        war.blooms = [...sweepWar(landed(index - 1), calm, names, told).blooms, ...war.blooms];
      }
      return { ...base, stage: "sweep", s: since("STRATEGY"),
               ...war, sweep: { names, state, filled } };
    }
    case "VERDICT": {
      const names = cs.filter((c) => c.what === "STRATEGY").map((c) => c.arg.replace(/^\d+ /, ""));
      const state = landed(names.length);
      return { ...base, stage: "sweep", s: since("VERDICT"),
               ...sweepWar(state, calm, names), sweep: { names, state, filled: names.length } };
    }
    case "DARK":
      // Twice: for a second before the first strategy, with the found code
      // alone on its screen, and after the verdict, with nothing.
      return { ...base, locked: null, code: null, stage: "dark", s: s - last.t,
               ...(past.some((c) => c.what === "STRATEGY") ? {} : { keepCode: true }) };
    default: {
      const { lines, done } = closingAt(cs, s);
      if (done) return null;
      return { ...base, defcon: 5, locked: null, code: null, stage: "closing", s: since("GREETING"), closing: lines };
    }
  }
}

// --------------------------------------------------------------- director

/** How long a wall in the real world keeps a finished war's last picture
 *  while the terminal's ending gets going. That ending follows at once (the
 *  war ended on a terminal), so this is only ever seen through. */
const REAL_ENDING_WAIT_SECONDS = 15;

/** Chooses between the loop, a live game and the ending a live game earns;
 *  or, in a room played as the real world, between a quiet wall, the war a
 *  terminal is on, the last act and the ending. Holds the only state the
 *  wall has; `now` is seconds on any monotonic clock, so it is testable
 *  without one. */
export class Director {
  private live = false;
  /** A live ending: when it began (wall clock) and its cues. */
  private ending: { start: number; cues: Cue[] } | null = null;
  private stage: Stage | null = null;
  private stageSince = 0;
  /** The wall's own ending, after a war no terminal has played the ending
   *  of: when its sweep starts, and before that when the code is found and
   *  when the screens go dark. A terminal's ending that comes in time moves
   *  the sweep back; the other two stay where they were, so a wall that has
   *  gone dark stays dark until one ending or the other starts. */
  private finale: { sweep: number; found: number; dark: number } | null = null;
  /** The finished war's last frame: the picture held until the finale. */
  private last: LiveFeed | null = null;
  /** When the code went up in the war being followed: its hunt starts there. */
  private codeSince: number | null = null;
  /** The targets the player typed in the war being followed. The feed names
   *  them only while their warheads fly; the wall names them all war, and
   *  the last act, days later, is struck on them. */
  private aimed: Place[] = [];
  private loopSince: number;
  /** How the room is played, as the exchange last said; null is the show. */
  private room: RoomStage | null = null;
  /** The last act: when the room jumped ahead to it. */
  private climaxSince: number | null = null;
  /** The room has put the last act behind it, but an ending is on its way to
   *  the wall: the attack stays up until that ending's first picture. */
  private climaxOver = false;

  /** `startAt` puts the loop that many seconds in when the clock reads 0. */
  constructor(startAt = 0) {
    this.loopSince = -startAt;
  }

  /** The exchange said how the room is played (feed.ts `RoomStage`). */
  played(room: RoomStage, now: number): void {
    const was = this.room?.mode ?? "show";
    this.room = room;
    if (room.mode !== was) {
      // Changing how the room is played starts the wall from the top.
      this.live = false;
      this.finale = null;
      this.stage = null;
      this.codeSince = null;
      this.loopSince = now;
      this.climaxSince = null;
      this.climaxOver = false;
      this.aimed = [];
    }
    if (room.mode === "real" && room.climax) {
      this.climaxSince ??= now;
      this.climaxOver = false;
    } else if (this.climaxSince !== null) {
      // The exchange drops the last act as it tells the ending; the wall
      // drops it when that ending has a picture to show.
      if (this.ending) this.climaxOver = true;
      else this.climaxSince = null;
    }
  }

  /** A scene message from the terminal (feed.ts), arrived at `now`. The
   *  professor's answer continues the ending it belongs to; anything else
   *  starts one. */
  scene(scene: Scene, now: number): void {
    const start = now + scene.lead_ms / 1000;
    const answer = scene.events.some((e) => e.what === "HELLO");
    const greet = this.ending?.cues.find((c) => c.what === "GREETING");
    if (answer && this.ending && greet) {
      // A line typed while the ending is still playing is his answer all the
      // same, but the terminal only gets to it once the greeting is typed:
      // a line plays what it was sent in order. So the wall waits as long
      // (the greeting, its line feed and the two lines skipped after it).
      const typed = greet.t + (GREETING_TEXT.length + 4) / TYPED_CPS;
      this.ending.cues = [
        ...this.ending.cues.filter((c) => c.what !== "HELLO"),
        ...cues(scene, start - this.ending.start).map((c) => ({ ...c, t: Math.max(c.t, typed) })),
      ];
      return;
    }
    if (answer) return;
    this.ending = { start, cues: cues(scene) };
    // A wall still holding a finished war's picture holds it until this
    // ending's first picture, however little of its own wait is left.
    if (this.finale && now < this.finale.sweep) {
      const first = Math.min(...pictures(this.ending.cues).map((c) => c.t));
      this.finale.sweep = Math.max(this.finale.sweep, start + first + 1);
    }
  }

  /** `feed` is the last complete feed message, `feedAge` how many seconds
   *  ago it arrived (the room hub repeats it every 2.5 s while it has one). */
  show(now: number, feed: LiveFeed | null, feedAge: number, calm = false): Show {
    const shown = this.picture(now, feed, feedAge, calm);
    if (shown.found !== undefined || shown.stage === "sweep" || shown.stage === "dark" || shown.stage === "closing") {
      return shown;
    }
    // The code is found before the ending has a picture of its own: it
    // blinks over whatever the wall is still showing (a war's last frame).
    const told = this.ending ? foundSince(this.ending.cues, now - this.ending.start) : null;
    const own = this.finale && now >= this.finale.found ? now - this.finale.found : null;
    const found = told === null ? own : own === null ? told : Math.max(told, own);
    return found === null ? shown : { ...shown, locked: CODE.length, code: CODE, found };
  }

  /** A live war's picture with its targets: the ones the feed names now,
   *  or, once they have landed, the ones it named before. A new war (a
   *  quiet board, nothing in the air) forgets the last one's. */
  private remember(war: Show, feed: LiveFeed): Show {
    if (war.targets?.length) this.aimed = war.targets;
    else if (feed.defcon >= 5 && feed.missiles.length === 0) this.aimed = [];
    return { ...war, targets: this.aimed };
  }

  private picture(now: number, feed: LiveFeed | null, feedAge: number, calm: boolean): Show {
    const fresh = feed !== null && feedAge < 12;
    // An ending takes the wall over at its first picture, not when its
    // message arrives: the line takes a moment to start, and a war's ending
    // opens with the terminal typing for some seconds before its screen
    // clears. Until then the wall carries on with what it was showing.
    const s = this.ending ? now - this.ending.start : 0;
    if (this.ending && pictures(this.ending.cues).some((c) => c.t <= s)) {
      this.live = false;
      this.finale = null;
      if (this.climaxOver) {
        this.climaxSince = null;
        this.climaxOver = false;
      }
      const waiting = this.ending.cues.every((c) => c.what !== "HELLO") &&
        this.ending.cues.some((c) => c.what === "GREETING" && c.t <= s);
      // A new war in the room outranks a greeting nobody has answered.
      if (!(waiting && fresh && isLive(feed))) {
        const shown = endingAt(this.ending.cues, s, now, calm);
        // The maps tic-tac-toe has not taken over yet keep the war's targets.
        if (shown) return this.aimed.length ? { ...shown, targets: this.aimed } : shown;
      }
      this.ending = null;
      this.stage = null;
      this.codeSince = null;
      this.loopSince = now;
    }
    const real = this.room?.mode === "real";
    if (real && this.climaxSince !== null) {
      // The last act outranks whatever war is in the room: it is the same
      // game, days later.
      this.live = false;
      this.finale = null;
      this.stage = null;
      this.codeSince = null;
      this.loopSince = now;
      return climaxShow(now - this.climaxSince, calm, this.aimed);
    }
    // In the real world only a war a terminal is on now is on the wall.
    if (fresh && isLive(feed) && (!real || this.room?.war === "on")) {
      if (!this.live) this.aimed = [];
      this.live = true;
      this.finale = null;
      if (feed.defcon > 4) this.codeSince = null;
      else this.codeSince ??= now;
      const war = this.remember(liveShow(feed, 0, now, this.codeSince ?? now), feed);
      // David's game is a strike on the maps and nothing more: the machine
      // goes after the launch code days later, in the last act.
      const next = real ? { ...war, locked: null, code: null } : war;
      if (next.stage !== this.stage) {
        this.stage = next.stage;
        this.stageSince = now;
      }
      return { ...next, s: now - this.stageSince };
    }
    if (this.live) {
      // The war just ended (or its feed went quiet). NO-WIN earns the
      // ending. It is the player's terminal that plays it, in step with a
      // scene, so the wall holds the war's last picture until that comes,
      // and plays the ending alone only if it does not.
      this.live = false;
      if (fresh && feed.status === "NO-WIN") {
        // In the real world the wall plays no ending of its own: it only
        // holds the picture until the terminal's takes over.
        const sweep = now + (real ? REAL_ENDING_WAIT_SECONDS : ENDING_WAIT_SECONDS);
        this.finale = real
          ? { sweep, found: Infinity, dark: Infinity }
          : { sweep, found: sweep - OWN_BLANK - OWN_FOUND, dark: sweep - OWN_BLANK };
        this.last = feed;
      } else {
        this.stage = null;
        this.codeSince = null;
        this.loopSince = now;
      }
    }
    if (this.finale) {
      // The picture is held whether or not the hub is still heard: a feed
      // gone quiet (a dropped link) changes nothing about a war that is
      // over, and the wall's own ending starts when the wait is up: the
      // code found, a dark second, the sweep.
      const held = fresh ? feed : this.last;
      if (now < this.finale.sweep && held) {
        const picture = { ...this.remember(liveShow(held, 0, now, this.codeSince ?? now), held), s: now - this.stageSince };
        if (now < this.finale.dark) return picture;
        return { ...picture, stage: "dark", s: now - this.finale.dark, tracks: [], blooms: [], locked: null, code: null,
                 keepCode: true };
      }
      this.stage = null;
      const ending = real ? null : finaleShow(now - this.finale.sweep, calm);
      if (ending) return ending;
      this.finale = null;
      this.codeSince = null;
      this.loopSince = now;
    }
    return real ? quietShow(now - this.loopSince, calm) : demoShow(now - this.loopSince, calm);
  }
}
