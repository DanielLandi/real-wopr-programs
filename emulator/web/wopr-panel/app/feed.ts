// The panel's machine feed — the same `GTW-FEED <json>` line the bridge
// relays to any observer of a running GTW simulation (surfaces.md;
// deployment.md impact #3: bridge-relayed, never a direct connection to the
// store). This is a deliberate duplicate of norad-bigboard's parser: surface
// apps stay self-contained and share only the wire contract.

export interface Missile {
  from: [number, number]; // [lon, lat]
  to: [number, number];
  progress: number; // 0..1
}

export interface MovingTrack extends Missile {
  id: string;
  side: "US" | "SU";
}

export interface TargetState {
  name: string;
  side: "US" | "SU";
  position: [number, number];
  status: "hit" | "warned" | "launched" | "aborted";
}

export interface GtwFeed {
  type: "gtw_state";
  phase?: "idle" | "selecting" | "running" | "no-win" | "aborted";
  defcon: number;
  clock: string; // simulation clock, e.g. "00:23"
  targets: number;
  impact: string | null; // countdown to first impact, e.g. "23:14"
  status: string; // PLAYING | NO-WIN | ...
  /** Who struck first, as the game names it: "USSR FIRST STRIKE" when the
   *  player took the Soviet side, "U.S. FIRST STRIKE" for the other; null
   *  before a side is chosen. */
  scenario: string | null;
  /** How many of the launch code's ten characters the machine has found:
   *  never ten while the war is PLAYING, ten when it is over. Absent from an
   *  older exchange, which means none. */
  code?: number;
  /** Warheads each side has left (24 at the start). */
  arsenal?: { us: number; su: number } | null;
  missiles: Missile[];
  aircraft?: MovingTrack[];
  ships?: MovingTrack[];
  targetStates?: TargetState[];
  events?: string[];
}

export const FEED_PREFIX = "GTW-FEED ";

/** The terminal's ending, as the executive timed it: each event `at` so many
 *  character times after the scene starts, a character time being `char_ms`
 *  on the player's line, which starts `lead_ms` after the message is sent
 *  (emulator/node/app/scenefeed.py). Sent once, not repeated. */
export interface SceneEvent {
  at: number;
  what: string; // TTT | STRATEGY | NONE | VERDICT | DARK | GREETING | HELLO
  arg: string;
}

export interface Scene {
  type: "scene";
  char_ms: number;
  lead_ms: number;
  events: SceneEvent[];
}

export const SCENE_PREFIX = "WOPR-SCENE ";

export function parseScene(payload: string): Scene | null {
  const line = payload.trim();
  if (!line.startsWith(SCENE_PREFIX)) return null;
  try {
    const obj = JSON.parse(line.slice(SCENE_PREFIX.length)) as Scene;
    return obj.type === "scene" && Array.isArray(obj.events) ? obj : null;
  } catch {
    return null;
  }
}

/** How the room is being played, as the exchange tells its instruments
 *  (emulator/node/app/roomstage.py): once when they start watching, and again
 *  whenever it changes. `show` is the wall playing the film by itself;
 *  `real` is nothing happening that David's terminal did not cause, with the
 *  last act (`climax`) asked for. `war` says whether a terminal is on a war
 *  now (`on`), or hung up with the strike away (`left`). */
export interface RoomStage {
  type: "room";
  mode: "show" | "real";
  climax: boolean;
  war: "off" | "on" | "left";
}

export const ROOM_PREFIX = "WOPR-ROOM ";

export function parseRoom(payload: string): RoomStage | null {
  const line = payload.trim();
  if (!line.startsWith(ROOM_PREFIX)) return null;
  try {
    const obj = JSON.parse(line.slice(ROOM_PREFIX.length)) as RoomStage;
    if (obj.type !== "room" || (obj.mode !== "show" && obj.mode !== "real")) return null;
    if (obj.war !== "off" && obj.war !== "on" && obj.war !== "left") return null;
    return { type: "room", mode: obj.mode, climax: obj.climax === true, war: obj.war };
  } catch {
    return null;
  }
}

/** What the machine is doing, as the exchange tells its cabinet
 *  (emulator/node/app/machinestatus.py): where the terminal that last did
 *  something is (`at`, as in the room's line, null with nobody on the line),
 *  the program it is in and that program's title, how many period programs
 *  have run for this room (`runs`, only ever rising until the exchange
 *  restarts), and how many run now and wait across the exchange. */
export interface MachineStatus {
  type: "status";
  at: "front-door" | "joshua" | "game" | "norad-ops" | null;
  program: string | null;
  title: string | null;
  runs: number;
  busy: number;
  queued: number;
}

export const STATUS_PREFIX = "WOPR-STATUS ";

const PLACES = ["front-door", "joshua", "game", "norad-ops"];

export function parseStatus(payload: string): MachineStatus | null {
  const line = payload.trim();
  if (!line.startsWith(STATUS_PREFIX)) return null;
  try {
    const obj = JSON.parse(line.slice(STATUS_PREFIX.length)) as MachineStatus;
    if (obj.type !== "status") return null;
    const count = (n: unknown) => (typeof n === "number" && Number.isFinite(n) && n >= 0 ? Math.floor(n) : 0);
    return {
      type: "status",
      at: PLACES.includes(obj.at as string) ? obj.at : null,
      program: typeof obj.program === "string" ? obj.program : null,
      title: typeof obj.title === "string" ? obj.title : null,
      runs: count(obj.runs),
      busy: count(obj.busy),
      queued: count(obj.queued),
    };
  } catch {
    return null;
  }
}

export function parseFeed(payload: string): GtwFeed | null {
  const line = payload.trim();
  if (!line.startsWith(FEED_PREFIX)) return null;
  try {
    const obj = JSON.parse(line.slice(FEED_PREFIX.length)) as GtwFeed;
    return obj.type === "gtw_state" ? obj : null;
  } catch {
    return null;
  }
}

/** Structural mirror of a crt-kit link frame (spec-level duplicate on
 *  purpose, like the parser itself): keeping this module free of runtime
 *  imports is what lets bare `node --test` load it (real-wopr#123). */
export interface FeedFrame {
  kind: string;
  payload: string;
  eom: boolean;
}

/** The accumulate-until-eom half of the feed, extracted from the page's
 *  frame handler so it is testable without a DOM. Feed messages arrive
 *  chunked by the link shaper; only a complete message may reach
 *  parseFeed() — a fragment stranded by a mid-message drop corrupts a JSON
 *  parse, not just a cosmetic prefix, so the page calls reset() right
 *  before it constructs a new WoprLink. */
export class FeedAssembler {
  private buffer = "";

  /** Drop any fragment stranded by a mid-message carrier loss. */
  reset(): void {
    this.buffer = "";
  }

  /** Feed one frame; returns the parsed feed when a complete `output`
   *  message lands, null otherwise. Non-output frames are ignored and do
   *  not disturb the buffer. */
  push(f: FeedFrame): GtwFeed | null {
    const message = this.take(f);
    return message === null ? null : parseFeed(message);
  }

  /** The same, for every kind of message the machine is sent: the game's
   *  feed, the terminal's scene, the room's stage and the machine's status. */
  pushAny(f: FeedFrame): GtwFeed | Scene | RoomStage | MachineStatus | null {
    const message = this.take(f);
    return message === null
      ? null
      : (parseFeed(message) ?? parseScene(message) ?? parseRoom(message) ?? parseStatus(message));
  }

  private take(f: FeedFrame): string | null {
    if (f.kind !== "output") return null;
    this.buffer += f.payload;
    if (!f.eom) return null;
    const message = this.buffer;
    this.buffer = "";
    return message;
  }
}
