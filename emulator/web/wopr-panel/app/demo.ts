// The demo (RUN DEMO, no exchange): what the machine does as David goes from
// the front door to Joshua to the war, the war in the exchange's own feed
// shape, and the ending the machine plays by itself, with a status as the
// exchange would tell it (feed.ts `MachineStatus`) so the lamps and the
// readout do what they do for a real terminal.
//
// A few seconds at each of the front door, Joshua and the game, the readout
// naming each. Then DEFCON steps down every six seconds while the countdown
// runs to first impact, the missiles go up and the arsenals drain, and the
// code is found as the war goes, nine characters by its end; at DEFCON 1 the
// code comes up and has fourteen seconds to resolve and be read; then the war
// is over, the last character falls, and the machine is seen whole for a few
// seconds before the ending.
//
// Pure module: everything is a function of the seconds since the demo began.

import { endingAt, ownEnding, beatsAt, type Show } from "./ending.ts";
import type { GtwFeed, MachineStatus, Missile } from "./feed.ts";

/** Seconds at the front door, with Joshua, and in the game before the war. */
const PLACES = [
  { until: 3, at: "front-door", program: null, title: null, rate: 0.7 },
  { until: 6, at: "joshua", program: null, title: null, rate: 1.5 },
  { until: 9, at: "game", program: "gtw", title: "GLOBAL THERMONUCLEAR WAR", rate: 2 },
] as const;
export const DEMO_PRELUDE = PLACES[PLACES.length - 1].until;
/** Programs run a second while the war is on: the war's clock, the wall's
 *  reads of it, the player's lines. */
const WAR_RATE = 3;

const DEMO_STEP = 6;
export const DEMO_WAR = 4 * DEMO_STEP + 14;
const DEMO_HELD = 6;
const DEMO_ENDING = ownEnding();
/** Warheads each side starts with (games/gtw `ARSENAL0`). */
const ARSENAL = 24;

/** Launch fields and targets the demo's missiles fly between: a western
 *  longitude is the United States'. */
const US_FIELD: [number, number] = [-101, 47];
const SU_FIELD: [number, number] = [37, 55];

function missiles(w: number): Missile[] {
  // Salvos go up as the war runs, each flying eight seconds.
  const out: Missile[] = [];
  for (let k = 0; k < 40; k++) {
    const leaves = 2 + k * 0.85;
    const p = (w - leaves) / 8;
    if (p < 0 || p >= 1) continue;
    const us = k % 3 !== 1;
    out.push(us ? { from: US_FIELD, to: SU_FIELD, progress: p } : { from: SU_FIELD, to: US_FIELD, progress: p });
  }
  return out;
}

/** The war's feed `w` seconds into it. */
export function demoFeed(w: number): GtwFeed {
  const defcon = Math.max(1, 5 - Math.floor(w / DEMO_STEP));
  const left = Math.max(0, Math.ceil(4 * DEMO_STEP - w));
  const spent = Math.min(1, w / DEMO_WAR);
  return {
    type: "gtw_state",
    phase: "running",
    defcon,
    clock: "--:--",
    targets: defcon === 1 ? Math.floor(w - 4 * DEMO_STEP) * 3 : 0,
    impact: defcon === 1 ? null : `${String(Math.floor(left / 60)).padStart(2, "0")}:${String(left % 60).padStart(2, "0")}`,
    status: "PLAYING",
    scenario: "EXERCISE",
    code: Math.min(9, Math.floor(spent * 10)),
    arsenal: { us: Math.round(ARSENAL * (1 - 0.85 * spent)), su: Math.round(ARSENAL * (1 - 0.8 * spent)) },
    missiles: missiles(w),
  };
}

/** What the demo shows `s` seconds in (null: it is over). */
export function demoShow(s: number): Show | null {
  if (s < PLACES[1].until) return { mode: "idle" };
  if (s < DEMO_PRELUDE) return { mode: "war", feed: { ...demoFeed(0), phase: "selecting", missiles: [] }, age: 0 };
  const w = s - DEMO_PRELUDE;
  if (w < DEMO_WAR) return { mode: "war", feed: demoFeed(w), age: 0 };
  if (w < DEMO_WAR + DEMO_HELD) {
    return { mode: "held", feed: { ...demoFeed(DEMO_WAR), phase: "no-win", status: "NO-WIN", impact: null, missiles: [] } };
  }
  const e = w - DEMO_WAR - DEMO_HELD;
  const ending = endingAt(DEMO_ENDING, e);
  return ending ? { mode: "ending", ending, beats: beatsAt(DEMO_ENDING, e) } : null;
}

/** What the exchange would say the machine is doing `s` seconds in. */
export function demoStatus(s: number): MachineStatus {
  let runs = 0;
  let from = 0;
  let place: (typeof PLACES)[number] = PLACES[0];
  for (const p of PLACES) {
    place = p;
    runs += (Math.min(s, p.until) - from) * p.rate;
    from = p.until;
    if (s < p.until) break;
  }
  const war = s >= DEMO_PRELUDE;
  if (war) runs += (Math.min(s, DEMO_PRELUDE + DEMO_WAR) - DEMO_PRELUDE) * WAR_RATE;
  return {
    type: "status",
    at: place.at,
    program: place.program,
    title: place.title,
    runs: Math.floor(Math.max(0, runs)),
    // A program or two in hand while the war runs.
    busy: war && s < DEMO_PRELUDE + DEMO_WAR ? 1 + (Math.floor(s * 2) % 2) : 0,
    queued: 0,
  };
}
