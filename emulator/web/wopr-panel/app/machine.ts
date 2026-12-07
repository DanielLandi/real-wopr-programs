// What the machine shows for what is going on in the room: lamps, readout and
// camera for a live game, for the ending, and for nothing at all. Pure: the
// page asks the director (ending.ts) what is going on and hands the answer
// here, with what the exchange says the machine is doing (feed.ts
// `MachineStatus`, null when it says nothing); cabinet.ts draws what comes
// back. An exchange that says nothing gets the machine as it always was.

import type { CabinetState } from "./cabinet.ts";
import type { Ending, Show } from "./ending.ts";
import type { GtwFeed, MachineStatus } from "./feed.ts";
import { FAMILY, FLOOR_MS, IDLE_DENSITY, PATTERN_ONLY, familyOf, stepMs, type LampMeaning, type Pace } from "./lamps.ts";
import { clockText } from "./countdown.ts";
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
  lamps: PATTERN_ONLY,
  pace: null,
};

/** Extra lamps for every program running or waiting on the exchange, and the
 *  most they add. */
const LOAD_DENSITY = 8;
const LOAD_DENSITY_MAX = 32;

function loadDensity(status: MachineStatus | null): number {
  return status ? Math.min(LOAD_DENSITY_MAX, (status.busy + status.queued) * LOAD_DENSITY) : 0;
}

/** The lamps step for every program run, and every `floorMs` when none runs. */
function runs(status: MachineStatus | null, floorMs: number): Pace | null {
  return status ? { source: "runs", count: status.runs, floorMs } : null;
}

/** What the readout names for where the terminal is: nothing when nobody is
 *  on the line, or at the operators' console. */
export function programName(status: MachineStatus | null): string | null {
  switch (status?.at) {
    case "front-door":
      return "FRONT DOOR";
    case "joshua":
      return "JOSHUA";
    case "game":
      return status.title ?? status.program?.toUpperCase() ?? null;
    default:
      return null;
  }
}

/** The readout between wars: the program's name when it is known, dark when
 *  it is not. */
function between(status: MachineStatus | null): CabinetState["readout"] {
  const name = programName(status);
  return name ? { view: "program", name } : { view: "idle" };
}

/** Missiles in the air per side, by where they left from: the United States'
 *  fields are west of Greenwich, the Soviet Union's east (games/gtw). */
export function inFlight(feed: Pick<GtwFeed, "missiles">): { us: number; su: number } {
  const out = { us: 0, su: 0 };
  for (const m of feed.missiles ?? []) {
    if (!(m.progress < 1)) continue;
    if (m.from[0] < 0) out.us++;
    else out.su++;
  }
  return out;
}

/** The bars and the clusters during a war: both arsenals, empty once it is
 *  over at NO-WIN, and what each side has in the air. */
function warLamps(feed: GtwFeed, status: MachineStatus | null): LampMeaning {
  if (!status) return PATTERN_ONLY;
  const over = feed.status === "NO-WIN" || feed.phase === "no-win";
  const arsenal = feed.arsenal ? (over ? { us: 0, su: 0 } : feed.arsenal) : null;
  return { family: FAMILY.war, arsenal, eyes: inFlight(feed) };
}

function war(feed: GtwFeed, tick: number, age: number, status: MachineStatus | null, left?: number | null): CabinetState {
  const lock = lockin(feed);
  const lamps = {
    defcon: lock.defcon,
    aborted: lock.aborted,
    density: agitation(lock, tick).density + loadDensity(status),
    still: false,
    lamps: warLamps(feed, status),
    // DEFCON quickens the floor, as it quickened the steps before.
    pace: runs(status, stepMs(lock.defcon, lock.aborted)),
  };
  // The exchange relays a game from the moment it is chosen; until something
  // is in the air the machine only idles a little faster, and the readout
  // says what it is running.
  if (feed.phase === "idle" || feed.phase === "selecting") {
    return { ...lamps, readout: between(status), view: VIEW.machine };
  }
  // The countdown runs to first impact. When the first warhead lands
  // (DEFCON 1) the code comes up with as much of it as the game has found,
  // resolving a character at a time: nine, the last one still spinning until
  // the war is over (`held`, below, has the whole code).
  if (lock.defcon <= 1) {
    return { ...lamps, readout: { view: "code", locked: lock.locked }, view: VIEW.readout };
  }
  // The room's director keeps the countdown running between the exchange's
  // whole minutes (countdown.ts); the demo says its own seconds.
  const readout: CabinetState["readout"] =
    left === undefined || left === null
      ? { view: "time", impact: feed.impact, since: Math.max(0, Math.floor(age)) }
      : { view: "time", impact: clockText(left) };
  return { ...lamps, readout, view: VIEW.countdown };
}

function ending(e: Ending, beats: number | undefined, status: MachineStatus | null): CabinetState {
  // Playing every game it knows, the machine runs as hard as it can: told
  // what the machine is doing, one step for every beat of its play; not, as
  // fast as the lamps go.
  const told = status !== null && beats !== undefined;
  const frantic = {
    defcon: 1,
    aborted: true,
    density: agitation({ defcon: 1, aborted: true, locked: 10 }, 0).density,
    still: false,
    lamps: told ? { family: FAMILY.games, arsenal: null, eyes: null } : PATTERN_ONLY,
    pace: told ? { source: "beats", count: beats, floorMs: Infinity } : null,
  };
  switch (e.stage) {
    case "ttt":
      return {
        ...frantic,
        lamps: told ? { ...frantic.lamps, eyes: { board: e.board } } : frantic.lamps,
        readout: { view: "board", board: e.board },
        view: VIEW.readout,
      };
    case "code":
      return { ...frantic, readout: { view: "code", locked: CODE_SLOTS.length }, view: VIEW.readout };
    case "sweep":
      return { ...frantic, readout: { view: "sweep", name: e.name, none: e.none }, view: VIEW.readout };
    case "verdict":
      return { ...frantic, readout: { view: "verdict" }, view: VIEW.readout };
    case "dark":
      // The screens go dark, and the lamps stop where they are.
      return { ...idle(status), readout: { view: "idle" }, still: true, view: VIEW.readout };
    case "closing":
      return { ...idle(status), readout: { view: "closing", lines: e.lines }, view: VIEW.readout };
  }
}

/** How many of the code's characters the last act has: half, as on the
 *  wall (show.ts `TTT_LOCKED`). The ending finds the rest. */
const CLIMAX_LOCKED = 5;

/** The last act: every lamp racing at DEFCON 1, and the readout on the code
 *  it is hunting. */
function climax(tick: number, status: MachineStatus | null): CabinetState {
  const lock = { defcon: 1, aborted: false, locked: CLIMAX_LOCKED };
  return {
    defcon: 1,
    aborted: false,
    density: agitation(lock, tick).density + loadDensity(status),
    still: false,
    readout: { view: "code", locked: CLIMAX_LOCKED },
    view: VIEW.readout,
    lamps: status ? { family: FAMILY.war, arsenal: null, eyes: null } : PATTERN_ONLY,
    pace: runs(status, stepMs(1, false)),
  };
}

/** Nothing on in the room: the machine runs what the terminal is in, nearly
 *  still until somebody types. */
function idle(status: MachineStatus | null): CabinetState {
  if (!status) return IDLE;
  return {
    ...IDLE,
    density: IDLE_DENSITY + loadDensity(status),
    readout: between(status),
    lamps: { family: familyOf(status.at, status.program), arsenal: null, eyes: null },
    pace: runs(status, FLOOR_MS),
  };
}

/** `tick` is the page's housekeeping counter (lockin.ts `agitation`);
 *  `status` what the exchange last said the machine is doing. */
export function machineState(show: Show, tick: number, status: MachineStatus | null = null): CabinetState {
  switch (show.mode) {
    case "idle":
      return idle(status);
    case "war":
      return war(show.feed, tick, show.age, status, show.left);
    case "held":
      // The war is over and the code stands; the ending has not begun. The
      // camera comes back out to the whole machine, every lamp racing.
      return {
        ...war({ ...show.feed, phase: "no-win" }, tick, 0, status),
        readout: { view: "code", locked: CODE_SLOTS.length },
        view: VIEW.machine,
      };
    case "climax":
      return climax(tick, status);
    case "ending":
      return ending(show.ending, show.beats, status);
  }
}

/** Is there something to watch? When there is not, the page offers its demo. */
export function watching(show: Show): boolean {
  if (show.mode === "idle") return false;
  return !(show.mode === "war" && (show.feed.phase === "idle" || show.feed.phase === "selecting"));
}
