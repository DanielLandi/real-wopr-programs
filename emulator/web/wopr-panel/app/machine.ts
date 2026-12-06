// What the machine shows for what is going on in the room: lamps, readout and
// camera for a live game, for the ending, and for nothing at all. Pure: the
// page asks the director (ending.ts) what is going on and hands the answer
// here; cabinet.ts draws what comes back.

import type { CabinetState } from "./cabinet.ts";
import type { Ending, Show } from "./ending.ts";
import type { GtwFeed } from "./feed.ts";
import { IDLE_DENSITY } from "./lamps.ts";
import { CODE_SLOTS, agitation, lockin } from "./lockin.ts";

/** Camera stations (cabinet.ts): the whole machine, the countdown close
 *  enough to read with the tower's lamps still around it, the readout. */
export const VIEW = { machine: 0, countdown: 0.8, readout: 1 } as const;

const IDLE: CabinetState = {
  defcon: 5,
  aborted: false,
  density: IDLE_DENSITY,
  still: false,
  readout: { view: "idle" },
  view: VIEW.machine,
};

function war(feed: GtwFeed, tick: number, age = 0): CabinetState {
  const lock = lockin(feed);
  const lamps = { defcon: lock.defcon, aborted: lock.aborted, density: agitation(lock, tick).density, still: false };
  // The exchange relays a game from the moment it is chosen; until something
  // is in the air the machine only idles a little faster.
  if (feed.phase === "idle" || feed.phase === "selecting") {
    return { ...lamps, readout: { view: "idle" }, view: VIEW.machine };
  }
  // The countdown runs to first impact. When the first warhead lands
  // (DEFCON 1) the code comes up with as much of it as the game has found,
  // resolving a character at a time: nine, the last one still spinning until
  // the war is over (`held`, below, has the whole code).
  if (lock.defcon <= 1) {
    return { ...lamps, readout: { view: "code", locked: lock.locked }, view: VIEW.readout };
  }
  return { ...lamps, readout: { view: "time", impact: feed.impact, since: Math.max(0, Math.floor(age)) }, view: VIEW.countdown };
}

function ending(e: Ending): CabinetState {
  // Playing every game it knows, the machine runs as hard as it can.
  const frantic = { defcon: 1, aborted: true, density: agitation({ defcon: 1, aborted: true, locked: 10 }, 0).density, still: false };
  switch (e.stage) {
    case "ttt":
      return { ...frantic, readout: { view: "board", board: e.board }, view: VIEW.readout };
    case "code":
      return { ...frantic, readout: { view: "code", locked: CODE_SLOTS.length }, view: VIEW.readout };
    case "sweep":
      return { ...frantic, readout: { view: "sweep", name: e.name, none: e.none }, view: VIEW.readout };
    case "verdict":
      return { ...frantic, readout: { view: "verdict" }, view: VIEW.readout };
    case "dark":
      // The screens go dark, and the lamps stop where they are.
      return { ...IDLE, still: true, view: VIEW.readout };
    case "closing":
      return { ...IDLE, readout: { view: "closing", lines: e.lines }, view: VIEW.readout };
  }
}

/** How many of the code's characters the last act has: half, as on the
 *  wall (show.ts `TTT_LOCKED`). The ending finds the rest. */
const CLIMAX_LOCKED = 5;

/** The last act: every lamp racing at DEFCON 1, and the readout on the code
 *  it is hunting. */
function climax(tick: number): CabinetState {
  const lock = { defcon: 1, aborted: false, locked: CLIMAX_LOCKED };
  return {
    defcon: 1,
    aborted: false,
    density: agitation(lock, tick).density,
    still: false,
    readout: { view: "code", locked: CLIMAX_LOCKED },
    view: VIEW.readout,
  };
}

/** `tick` is the page's housekeeping counter (lockin.ts `agitation`). */
export function machineState(show: Show, tick: number): CabinetState {
  switch (show.mode) {
    case "idle":
      return IDLE;
    case "war":
      return war(show.feed, tick, show.age);
    case "held":
      // The war is over and the code stands; the ending has not begun. The
      // camera comes back out to the whole machine, every lamp racing.
      return { ...war({ ...show.feed, phase: "no-win" }, tick), readout: { view: "code", locked: CODE_SLOTS.length }, view: VIEW.machine };
    case "climax":
      return climax(tick);
    case "ending":
      return ending(show.ending);
  }
}

/** Is there something to watch? When there is not, the page offers its demo. */
export function watching(show: Show): boolean {
  if (show.mode === "idle") return false;
  return !(show.mode === "war" && (show.feed.phase === "idle" || show.feed.phase === "selecting"));
}
