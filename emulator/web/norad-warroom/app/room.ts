// The war room: every station of the film on one screen, following one war.
// Pure composition. Each pane is an iframe of a sibling surface's own export,
// given the same ?room= so they all follow the same game; this page parses no
// feed and speaks no wire protocol. What it adds is the line monitor
// (lines.ts), which reads the surfaces' own traffic reports.

import { trustedOverride } from "@real-wopr/crt-kit/src/endpoint.ts";

/** A station on the screen. `base` is the surface's own route: same-origin by
 *  default, as realwopr.ai and `make play` serve them. */
export interface Pane {
  id: "wall" | "operator" | "panel" | "home";
  /** What the pane's label says. */
  title: string;
  base: string;
}

export function panes(
  env: { wall?: string; operator?: string; panel?: string; home?: string } = {},
): Pane[] {
  return [
    { id: "wall", title: "NORAD — WAR ROOM", base: env.wall || "/bigboard/" },
    { id: "operator", title: "NORAD — OPERATOR", base: env.operator || "/norad/" },
    { id: "panel", title: "W.O.P.R.", base: env.panel || "/panel/" },
    { id: "home", title: "DAVID'S HOME COMPUTER", base: env.home || "/terminal/" },
  ];
}

/** The bridge's room-code alphabet (normalize_room_code). */
export const ROOM_ALPHABET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

export interface RoomParams {
  room?: string;
  malformedRoom?: string;
  api?: string;
  link?: string;
}

/** Read the page's own query string. A malformed room is shown on the page,
 *  never forwarded (the surfaces would each refuse it on their own glass).
 *  `api`/`link` are gated as the panes gate them (crt-kit `trustedOverride`:
 *  https:/wss:, no credentials, a trusted host): this page makes the room and
 *  the control panel drives it at `api`, so an override the panes would ignore
 *  is dropped here too, and the page falls back to the build's own exchange. */
export function roomParams(search: string): RoomParams {
  const q = new URLSearchParams(search);
  const out: RoomParams = {};
  const raw = q.get("room");
  if (raw) {
    const code = raw.trim().toUpperCase();
    if (code.length === 6 && [...code].every((ch) => ROOM_ALPHABET.includes(ch))) out.room = code;
    else out.malformedRoom = code.slice(0, 24);
  }
  for (const key of ["api", "link"] as const) {
    const v = trustedOverride(q.get(key), undefined);
    if (v) out[key] = v;
  }
  return out;
}

/** A pane's address: its route with the room and exchange carried over,
 *  keeping any query the route already had. The same address is the pane's
 *  iframe and its pop-out, so a station opened alone stays in the room. */
export function paneSrc(base: string, params: RoomParams): string {
  const [path, query = ""] = base.split("?");
  const q = new URLSearchParams(query);
  if (params.room) q.set("room", params.room);
  if (params.api) q.set("api", params.api);
  if (params.link) q.set("link", params.link);
  const s = q.toString();
  return s ? `${path}?${s}` : path;
}
