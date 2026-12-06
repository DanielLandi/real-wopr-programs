// Which assemblies are at work, for what the exchange says the machine is
// doing (feed.ts `MachineStatus`) and the war it relays (`GtwFeed`): the page
// lights them when it can see a room. The lamps step as the cabinet page's
// do, by the same rules (machine.ts).
//
// The reading: whoever is on the line came in through the communications
// shelf. The front door and the games are the game executive's, on the main
// processor; Joshua is the symbolic processor's. A war in flight is played on
// the main processor and the parallel bank, off the disks. The code search
// runs from the first launch and is the last thing still working when the war
// is over.
//
// Pure: no three.js and no DOM.

import type { GtwFeed, MachineStatus } from "../feed.ts";
import { IDLE_DENSITY, PATTERN_ONLY, type LampMeaning, type Pace } from "../lamps.ts";
import { machineState } from "../machine.ts";

/** What the machine is doing, as far as this page shows it. */
export interface Working {
  /** Ids of the parts that are working (parts.ts). */
  parts: readonly string[];
  /** The lamps, as the cabinet page drives them. */
  defcon: number;
  density: number;
  lamps: LampMeaning;
  pace: Pace | null;
  /** How many of the code's characters are found; null when no search runs. */
  code: number | null;
}

export const AT_REST: Working = {
  parts: [], defcon: 5, density: IDLE_DENSITY, lamps: PATTERN_ONLY, pace: null, code: null,
};

function atWar(feed: GtwFeed | null): feed is GtwFeed {
  return feed !== null && feed.phase !== "idle" && feed.phase !== "selecting";
}

/** `tick` is the page's housekeeping counter, as machine.ts takes it. */
export function workingFor(status: MachineStatus | null, feed: GtwFeed | null, tick = 0): Working {
  if (!status && !feed) return AT_REST;
  const war = atWar(feed);
  const over = war && (feed.status === "NO-WIN" || feed.phase === "no-win" || feed.phase === "aborted");
  const state = machineState(war ? { mode: "war", feed, age: 0 } : { mode: "idle" }, tick, status);
  const parts: string[] = [];
  if (status?.at) parts.push("communications");
  if (war && !over) parts.push("main-processor", "parallel-bank", "disks", "code-search");
  else if (over) parts.push("code-search");
  else if (status?.at === "joshua") parts.push("symbolic-processor");
  else if (status?.at === "front-door" || status?.at === "game") parts.push("main-processor");
  return {
    parts,
    defcon: state.defcon,
    density: state.density,
    lamps: state.lamps,
    pace: state.pace,
    code: war ? (over ? 10 : Math.max(0, Math.min(9, Math.floor(feed.code ?? 0)))) : null,
  };
}
