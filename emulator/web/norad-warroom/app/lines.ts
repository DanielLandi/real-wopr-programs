// The line monitor's model: what each line in the room is carrying now.
//
// Its only input is the surfaces' own traffic reports (crt-kit traffic.ts),
// one per frame that crossed a socket. A lamp is lit for LAMP_MS after a
// frame, like a modem's SD/RD lamp on its pulse stretcher, and a meter counts
// the characters of the last second. With no reports nothing lights: there is
// no idle animation.

import type { TrafficReport } from "@real-wopr/crt-kit/src/traffic.ts";

export type LineId = "phone" | "wall" | "operator";

export interface LineSpec {
  id: LineId;
  /** The surface whose link this line is. */
  surface: string;
  /** The far end from the W.O.P.R. */
  end: string;
  /** What the line is, before a frame has named its profile. */
  name: string;
}

/** The three lines into the W.O.P.R. the film shows: David's phone line, the
 *  wall, the operator's console. The cabinet's own observe link is the machine
 *  talking to itself, and is not drawn. */
export const LINES: LineSpec[] = [
  { id: "wall", surface: "norad-bigboard", end: "WALL", name: "BUS" },
  { id: "operator", surface: "norad-terminal", end: "OPERATOR", name: "LEASED LINE" },
  { id: "phone", surface: "home-terminal", end: "DAVID'S MODEM", name: "PHONE LINE" },
];

/** How long one frame keeps a lamp lit, ms. */
export const LAMP_MS = 70;
/** The meter's window, ms. */
export const METER_MS = 1000;

export interface LineState {
  /** A link on this line is open: the far end has carrier. */
  carrier: boolean;
  /** The far end sent a frame within LAMP_MS. */
  fromEnd: boolean;
  /** The W.O.P.R. sent a frame within LAMP_MS. */
  fromWopr: boolean;
  /** Characters carried in the last METER_MS, both ways. */
  cps: number;
  /** How the relay named the line on its last frame, read for people:
   *  `dialup-220` is `220 BAUD`. Null until a frame has said. */
  profile: string | null;
}

/** `dialup-220` -> `220 BAUD`, `leased-9600` -> `9600 BAUD`, `internal-bus` ->
 *  `BUS`, `off` (the relay's fast mode) -> `UNPACED`. Anything else, as sent. */
export function profileLabel(profile: string): string {
  const baud = /^(?:dialup|leased)-(\d+)$/.exec(profile);
  if (baud) return `${baud[1]} BAUD`;
  if (profile === "internal-bus") return "BUS";
  if (profile === "off") return "UNPACED";
  return profile.toUpperCase();
}

interface Heard {
  at: number;
  chars: number;
}

interface Line {
  open: Set<string>;
  lastFromEnd: number;
  lastFromWopr: number;
  heard: Heard[];
  profile: string | null;
}

export class LineMonitor {
  private readonly room: string | null;
  private readonly lines = new Map<LineId, Line>();
  private readonly bySurface = new Map<string, LineId>();

  /** Listen for the reports of one room: a page's `?room=`, or null for the
   *  pages that have none. */
  constructor(room: string | null) {
    this.room = room;
    for (const spec of LINES) {
      this.bySurface.set(spec.surface, spec.id);
      this.lines.set(spec.id, {
        open: new Set(),
        lastFromEnd: -Infinity,
        lastFromWopr: -Infinity,
        heard: [],
        profile: null,
      });
    }
  }

  /** Take one report. False when it is not this room's or not a line drawn. */
  hear(r: TrafficReport, now: number): boolean {
    if (!r || r.v !== 1 || (r.room ?? null) !== this.room) return false;
    const id = this.bySurface.get(r.surface);
    if (!id) return false;
    const line = this.lines.get(id)!;
    switch (r.event) {
      case "open":
        line.open.add(r.line);
        return true;
      case "close":
        line.open.delete(r.line);
        return true;
      case "rx":
      case "tx":
        // A frame is proof of carrier, even from a link that opened before
        // this page was listening.
        line.open.add(r.line);
        if (r.event === "rx") line.lastFromWopr = now;
        else line.lastFromEnd = now;
        line.heard.push({ at: now, chars: r.chars ?? 0 });
        if (r.event === "rx" && r.profile) line.profile = r.profile;
        return true;
      default:
        return false;
    }
  }

  read(now: number): Record<LineId, LineState> {
    const out = {} as Record<LineId, LineState>;
    for (const [id, line] of this.lines) {
      while (line.heard.length && now - line.heard[0].at >= METER_MS) line.heard.shift();
      out[id] = {
        carrier: line.open.size > 0,
        fromEnd: now - line.lastFromEnd < LAMP_MS,
        fromWopr: now - line.lastFromWopr < LAMP_MS,
        cps: line.heard.reduce((n, h) => n + h.chars, 0),
        profile: line.profile === null ? null : profileLabel(line.profile),
      };
    }
    return out;
  }
}
