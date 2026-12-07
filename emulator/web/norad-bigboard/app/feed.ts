// The Big Board's machine feed — the shape the bridge relays for a running
// GTW simulation (surfaces.md §3; deployment.md impact #3: bridge-relayed,
// never a direct connection to the store). Frames arrive as `output`
// envelopes whose payload is `GTW-FEED <json>` — text terminals observing
// the same session simply print the raw line, which is period-appropriate
// telemetry.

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
  /** The targets the player typed, in the order typed, for as long as their
   *  warheads are in the air (emulator/node/app/gtwfeed.py). The game's
   *  names are letters only (`LASVEGAS`). */
  aimed?: { name: string; position: [number, number] }[];
  events?: string[];
}

export const FEED_PREFIX = "GTW-FEED ";

/** The terminal's ending, as the executive timed it: each event `at` so many
 *  character times after the scene starts, a character time being `char_ms`
 *  on the player's line, which starts `lead_ms` after the message is sent
 *  (emulator/node/app/scenefeed.py). Sent once, not repeated. */
export interface SceneEvent {
  at: number;
  what: string; // TTT | CODE | CLEAR | STRATEGY | LAUNCH | TRK | NONE | VERDICT | DARK | GREETING | HELLO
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

/** The accumulate-until-eom half of the feed, extracted from useGtwFeed's
 *  frame handler so it is testable without a DOM. Feed messages arrive
 *  chunked by the link shaper; only a complete message may reach
 *  parseFeed() — a fragment stranded by a mid-message drop corrupts a JSON
 *  parse, not just a cosmetic prefix, so the hook calls reset() right
 *  before it constructs a new WoprLink. */
export class FeedAssembler {
  private buffer = "";

  /** Drop any fragment stranded by a mid-message carrier loss. */
  reset(): void {
    this.buffer = "";
  }

  /** Feed one frame; returns the parsed feed when a complete `output`
   *  message lands, null otherwise. Non-output frames — including the
   *  handshake ritual the internal bus does not have — are ignored and do
   *  not disturb the buffer. */
  push(f: FeedFrame): GtwFeed | null {
    const message = this.take(f);
    return message === null ? null : parseFeed(message);
  }

  /** The same, for a watcher that wants both kinds of message: the game's
   *  feed and the terminal's scene. */
  pushAny(f: FeedFrame): GtwFeed | Scene | RoomStage | null {
    const message = this.take(f);
    return message === null ? null : (parseFeed(message) ?? parseScene(message) ?? parseRoom(message));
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
