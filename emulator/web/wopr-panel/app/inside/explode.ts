// How the machine comes apart: where every piece is for a position of the
// page's one control (0 the cabinet as the film shows it, 1 fully apart), the
// box the camera has to keep in the picture, and where the camera stands.
//
// Three stages, in the order a fitter would work: the lids and skins come
// away, then the big assemblies separate along the machine's own axes, then
// the cards slide out of their cages.
//
// No three.js and no DOM, so all of it can be checked under `node --test`.

import { PARTS, STAGES, type Box, type Fan, type Lay, type Move, type Part, type Piece, type Vec3 } from "./parts.ts";

export function clamp01(v: number): number {
  return Math.min(1, Math.max(0, v));
}

/** Slow away, slow to rest. */
export function ease(u: number): number {
  const c = clamp01(u);
  return c * c * c * (c * (6 * c - 15) + 10);
}

function along(move: Move | Fan | Lay, t: number): number {
  return ease((t - move.from) / (move.to - move.from));
}

/** How far a piece has moved from where it sits in the whole machine. */
export function pieceOffset(piece: Piece, t: number): Vec3 {
  let x = 0;
  let y = 0;
  let z = 0;
  for (const m of piece.moves) {
    const k = along(m, t);
    x += m.by[0] * k;
    y += m.by[1] * k;
    z += m.by[2] * k;
  }
  return [x, y, z];
}

/** How far out of its cage the furthest card of a piece has slid, 0 to 1. */
export function fanOut(piece: Piece, t: number): number {
  return piece.fan ? along(piece.fan, t) : 0;
}

/** How far card `i` of `n` goes, as a share of the furthest: the last `count`
 *  cards rise in a staircase, so that each shows its face above the one in
 *  front of it. */
export function staircase(i: number, n: number, count: number): number {
  const first = n - count;
  return i < first ? 0 : (i - first + 1) / count;
}

function shifted(box: Box, by: Vec3): Box {
  return [box[0] + by[0], box[1] + by[0], box[2] + by[1], box[3] + by[1], box[4] + by[2], box[5] + by[2]];
}

function union(a: Box, b: Box): Box {
  return [
    Math.min(a[0], b[0]), Math.max(a[1], b[1]),
    Math.min(a[2], b[2]), Math.max(a[3], b[3]),
    Math.min(a[4], b[4]), Math.max(a[5], b[5]),
  ];
}

/** How far a cover has been laid down, radians about the machine's long axis. */
export function layAngle(piece: Piece, t: number): number {
  return piece.lay ? piece.lay.angle * along(piece.lay, t) : 0;
}

/** The box round a box turned about the X axis through (Y, Z) `pivot`. */
function turned(box: Box, pivot: readonly [number, number], angle: number): Box {
  if (angle === 0) return box;
  const c = Math.cos(angle);
  const s = Math.sin(angle);
  let y0 = Infinity, y1 = -Infinity, z0 = Infinity, z1 = -Infinity;
  for (const y of [box[2], box[3]]) {
    for (const z of [box[4], box[5]]) {
      const dy = y - pivot[0];
      const dz = z - pivot[1];
      // positive takes the top (+Z) towards the front (-Y)
      const ry = pivot[0] + dy * c - dz * s;
      const rz = pivot[1] + dy * s + dz * c;
      y0 = Math.min(y0, ry); y1 = Math.max(y1, ry);
      z0 = Math.min(z0, rz); z1 = Math.max(z1, rz);
    }
  }
  return [box[0], box[1], y0, y1, z0, z1];
}

/** The box a piece fills at `t`, its slid-out cards included. */
export function pieceBox(piece: Piece, t: number): Box {
  const home = piece.lay ? turned(piece.box, piece.lay.pivot, layAngle(piece, t)) : piece.box;
  const at = shifted(home, pieceOffset(piece, t));
  if (!piece.fan) return at;
  const k = fanOut(piece, t);
  const by = piece.fan.by;
  return union(at, shifted(at, [by[0] * k, by[1] * k, by[2] * k]));
}

export function partBox(part: Part, t: number): Box {
  return part.pieces.map((p) => pieceBox(p, t)).reduce(union);
}

/** The box everything fills at `t`. */
export function bounds(t: number): Box {
  return PARTS.map((p) => partBox(p, t)).reduce(union);
}

export function centre(box: Box): Vec3 {
  return [(box[0] + box[1]) / 2, (box[2] + box[3]) / 2, (box[4] + box[5]) / 2];
}

/** Where the control has to be for a part to be seen clear of the others:
 *  the skins are clear when they have come away, anything else when the
 *  assemblies have separated and its own cards are out. */
export function reveal(part: Part): number {
  if (part.pieces.every((p) => p.moves.length > 0 && p.moves[0].to <= STAGES.skins[1])) {
    return STAGES.skins[1];
  }
  let t: number = STAGES.assemblies[1];
  for (const p of part.pieces) {
    for (const m of p.moves) t = Math.max(t, m.to);
    if (p.fan) t = Math.max(t, p.fan.to);
  }
  return Math.min(1, t);
}

// Short of this the covers are still in the way of everything inside.
export const SHUT = STAGES.skins[1] * 0.85;

/** How strongly a picked part is lit and the rest turned down at `t`, 0 to 1.
 *  A part behind the covers is not lit through them: shut, the machine is the
 *  cabinet whatever is picked, and the light comes up as the covers come away. */
export function spotlight(part: Part, t: number): number {
  return part.shows ? 1 : ease(t / SHUT);
}

export type Stage = "whole" | "skins" | "assemblies" | "modules";

/** What is coming apart at `t`, for the page to say. */
export function stageAt(t: number): Stage {
  if (t <= 0.005) return "whole";
  if (t < STAGES.assemblies[0]) return "skins";
  if (t < STAGES.modules[0]) return "assemblies";
  return "modules";
}

// ---------------------------------------------------------------------------
// The camera. The scene is the cabinet page's: Y up, the machine's front
// facing +Z, the origin at the middle of its footprint on the floor.

const HALF_LENGTH = 1.325;
const HALF_DEPTH = 0.76;

/** A model position as a scene position. */
export function toScene(p: Vec3): Vec3 {
  return [p[0] - HALF_LENGTH, p[2], HALF_DEPTH - p[1]];
}

/** A model direction as a scene direction. */
export function toSceneDelta(d: Vec3): Vec3 {
  return [d[0], d[2], -d[1]];
}

// The cabinet page's own three-quarter view stands this far round to the
// left of square-on (camera.ts STATIONS[0]); this page starts from the same
// side, so the machine is recognised before it is opened.
export const HOME_TURN = -0.652;
/** How high the camera looks from, whole and fully apart (radians above level). */
export const HOME_TILT = [0.17, 0.43] as const;
/** How far a drag can tilt the camera from there. */
export const TILT_RANGE = { min: -0.45, max: 0.95 } as const;
const ELEVATION = { min: -0.05, max: 1.4 };

export interface Camera {
  cam: Vec3;
  look: Vec3;
}

/** The direction from what is looked at to the camera, for a visitor's turn
 *  and tilt at `t`. */
export function bearing(turn: number, tilt: number, t: number): Vec3 {
  const heading = HOME_TURN + turn;
  const home = HOME_TILT[0] + (HOME_TILT[1] - HOME_TILT[0]) * ease(t);
  const elevation = Math.min(ELEVATION.max, Math.max(ELEVATION.min, home + tilt));
  return [Math.sin(heading) * Math.cos(elevation), Math.sin(elevation), Math.cos(heading) * Math.cos(elevation)];
}

function cross(a: Vec3, b: Vec3): Vec3 {
  return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
}
function dot(a: Vec3, b: Vec3): number {
  return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}
function unit(a: Vec3): Vec3 {
  const n = Math.hypot(a[0], a[1], a[2]) || 1;
  return [a[0] / n, a[1] / n, a[2] / n];
}

/** The boxes of every piece at `t`: what the camera has to keep in the picture. */
export function pieceBoxes(t: number, parts: readonly Part[] = PARTS): Box[] {
  return parts.flatMap((p) => p.pieces.map((piece) => pieceBox(piece, t)));
}

/** Whether a piece only ever goes straight up: the lids, the spine's cover
 *  and the hood, lifted off over the machine. */
export function lifted(piece: Piece): boolean {
  return !piece.lay && piece.moves.length > 0 && piece.moves.every((m) => m.by[0] === 0 && m.by[1] === 0 && m.by[2] > 0);
}

/** What a narrow screen keeps in the picture: every assembly where it is at
 *  `t`, and of the covers the ones lifted straight up, which hang over the
 *  figure where an upright screen has room to spare (left out, they rose
 *  behind the page's heading). The covers taken off sideways count only where
 *  they sat: they travel furthest, and a phone that framed them all would
 *  show the insides too small to read, so they run off the picture's edges. */
export function innerBoxes(t: number, parts: readonly Part[] = PARTS): Box[] {
  return parts.flatMap((p) => p.pieces.map((piece) => (p.id === "enclosure" && !lifted(piece) ? piece.box : pieceBox(piece, t))));
}

/** The camera that looks at the middle of some model boxes from `dir` and
 *  stands just far enough off for all of them to be in the picture. `halfH`
 *  and `halfV` are the tangents of half the field of view across and up. */
export function frame(boxes: readonly Box[], dir: Vec3, halfH: number, halfV: number, margin = 1.0): Camera {
  const back = unit(dir); // from the look-at point to the camera
  const right = unit(cross([0, 1, 0], back));
  const up = cross(back, right);
  // Seen from `dir`: how far left, right, down and up the boxes reach, so the
  // camera can look at the middle of what it sees, not of what there is.
  const corners: Vec3[] = [];
  for (const box of boxes) {
    for (const x of [box[0], box[1]]) for (const y of [box[2], box[3]]) for (const z of [box[4], box[5]]) corners.push(toScene([x, y, z]));
  }
  const lo = [Infinity, Infinity, Infinity];
  const hi = [-Infinity, -Infinity, -Infinity];
  for (const p of corners) {
    const along = [dot(p, right), dot(p, up), dot(p, back)];
    for (let k = 0; k < 3; k++) {
      lo[k] = Math.min(lo[k], along[k]);
      hi[k] = Math.max(hi[k], along[k]);
    }
  }
  const mid = [(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2];
  const c: Vec3 = [
    right[0] * mid[0] + up[0] * mid[1] + back[0] * mid[2],
    right[1] * mid[0] + up[1] * mid[1] + back[1] * mid[2],
    right[2] * mid[0] + up[2] * mid[1] + back[2] * mid[2],
  ];
  let distance = 0;
  for (const p of corners) {
    const rel: Vec3 = [p[0] - c[0], p[1] - c[1], p[2] - c[2]];
    const towards = dot(rel, back); // how much nearer the camera this corner is
    distance = Math.max(
      distance,
      (Math.abs(dot(rel, right)) * margin) / halfH + towards,
      (Math.abs(dot(rel, up)) * margin) / halfV + towards,
    );
  }
  // That is a safe place to stand, not the nearest one: what is near the
  // camera is drawn larger than what is far, so the picture is not centred.
  // Step sideways and in until the boxes touch the picture's edges.
  const cam = [c[0] + back[0] * distance, c[1] + back[1] * distance, c[2] + back[2] * distance];
  const seen = () => {
    let l = Infinity, r = -Infinity, b = Infinity, t = -Infinity, nearest = Infinity;
    for (const p of corners) {
      const rel: Vec3 = [p[0] - cam[0], p[1] - cam[1], p[2] - cam[2]];
      const depth = -dot(rel, back);
      nearest = Math.min(nearest, depth);
      const x = dot(rel, right) / depth;
      const y = dot(rel, up) / depth;
      l = Math.min(l, x); r = Math.max(r, x); b = Math.min(b, y); t = Math.max(t, y);
    }
    const fill = Math.max(((r - l) / 2) * (margin / halfH), ((t - b) / 2) * (margin / halfV));
    const out = Math.max(Math.max(-l, r) * (margin / halfH), Math.max(-b, t) * (margin / halfV));
    return { x: (l + r) / 2, y: (b + t) / 2, fill, out, nearest };
  };
  const step = (along: Vec3, by: number) => {
    cam[0] += along[0] * by; cam[1] += along[1] * by; cam[2] += along[2] * by;
  };
  for (let pass = 0; pass < 8; pass++) {
    const s = seen();
    step(right, s.x * distance);
    step(up, s.y * distance);
    // never so near that a corner comes within a fifth of the way to the camera
    const closer = Math.min(distance * (1 - s.fill), s.nearest - distance * 0.2);
    step(back, -closer);
    distance -= closer;
  }
  // and back out until every corner is inside, whatever the steps left over
  for (let pass = 0; pass < 40; pass++) {
    const s = seen();
    if (s.out <= 1 && s.nearest > 0) break;
    const further = distance * Math.max(0.002, s.out - 1) + (s.nearest > 0 ? 0 : 1 - s.nearest);
    step(back, further);
    distance += further;
  }
  return {
    cam: [cam[0], cam[1], cam[2]],
    look: [cam[0] - back[0] * distance, cam[1] - back[1] * distance, cam[2] - back[2] * distance],
  };
}

// ---------------------------------------------------------------------------
// What can be seen from where the camera stands. Every piece is taken for its
// box (a cage without the cards that rise out of it). The frame is bars and
// open trays, and is seen through.

/** A scene position as a model position. */
export function toModel(p: Vec3): Vec3 {
  return [p[0] + HALF_LENGTH, HALF_DEPTH - p[2], p[1]];
}

export interface Solid {
  part: Part;
  box: Box;
}

/** Everything that can stand in front of something else at `t`. */
export function solids(t: number): Solid[] {
  return PARTS.filter((part) => part.id !== "frame").flatMap((part) =>
    part.pieces.map((piece) => ({ part, box: pieceBox({ ...piece, fan: undefined }, t) })),
  );
}

// Boxes that only touch do not hide one another.
const SKIN = 0.006;

/** Whether the straight line from `eye` to `point` passes through `box`. */
function through(eye: Vec3, point: Vec3, box: Box): boolean {
  let enter = 0;
  let leave = 1;
  for (let k = 0; k < 3; k++) {
    const lo = box[2 * k] + SKIN;
    const hi = box[2 * k + 1] - SKIN;
    if (lo >= hi) return false;
    const d = point[k] - eye[k];
    if (Math.abs(d) < 1e-12) {
      if (eye[k] <= lo || eye[k] >= hi) return false;
      continue;
    }
    const a = (lo - eye[k]) / d;
    const b = (hi - eye[k]) / d;
    enter = Math.max(enter, Math.min(a, b));
    leave = Math.min(leave, Math.max(a, b));
    if (enter >= leave) return false;
  }
  return true;
}

/** Where a part's leader line ends when nothing is in the way: a point on
 *  one of its pieces. */
export function anchorOf(part: Part, t: number): Vec3 {
  const b = pieceBox({ ...part.pieces[part.anchorPiece ?? 0], fan: undefined }, t);
  const a = part.anchor ?? [0.5, 0.5, 1];
  return [b[0] + (b[1] - b[0]) * a[0], b[2] + (b[3] - b[2]) * a[1], b[4] + (b[5] - b[4]) * a[2]];
}

export interface Sight {
  /** How much of what faces the eye is not behind another part, 0 to 1. */
  share: number;
  /** Where the leader line can end and be seen to touch the part: its own
   *  point when that shows, else the nearest point that does; null when
   *  nothing of the part shows. */
  at: Vec3 | null;
}

/** How a part is seen from `eye` (model metres) at `t`. */
export function sight(part: Part, t: number, eye: Vec3, all: readonly Solid[] = solids(t)): Sight {
  const others = all.filter((s) => s.part !== part);
  const own = all.filter((s) => s.part === part);
  const shows = (p: Vec3) => !others.some((s) => through(eye, p, s.box));
  const home = anchorOf(part, t);
  let tried = 0;
  let seen = 0;
  let at: Vec3 | null = null;
  let nearest = Infinity;
  // the frame is not among the solids: it is seen wherever its own bars are
  const boxes = own.length ? own.map((s) => s.box) : part.pieces.map((piece) => pieceBox(piece, t));
  for (const box of boxes) {
    for (let k = 0; k < 3; k++) {
      // the face of this pair that is turned to the eye, if either is
      const face = eye[k] > box[2 * k + 1] ? box[2 * k + 1] : eye[k] < box[2 * k] ? box[2 * k] : null;
      if (face === null) continue;
      const [u, v] = [(k + 1) % 3, (k + 2) % 3];
      for (const fu of [1 / 8, 3 / 8, 5 / 8, 7 / 8]) {
        for (const fv of [1 / 8, 3 / 8, 5 / 8, 7 / 8]) {
          const p: [number, number, number] = [0, 0, 0];
          p[k] = face;
          p[u] = box[2 * u] + (box[2 * u + 1] - box[2 * u]) * fu;
          p[v] = box[2 * v] + (box[2 * v + 1] - box[2 * v]) * fv;
          tried++;
          // a piece of the same part may stand in front: the line still ends on the part
          if (!shows(p)) continue;
          seen++;
          const d = Math.hypot(p[0] - home[0], p[1] - home[1], p[2] - home[2]);
          if (d < nearest) {
            nearest = d;
            at = p;
          }
        }
      }
    }
  }
  // its own point, when that is in plain sight (not round the back of its own piece)
  const behindOwn = boxes.some((box) => through(eye, home, box));
  if (seen > 0 && !behindOwn && shows(home)) at = home;
  return { share: tried ? seen / tried : 0, at };
}

// ---------------------------------------------------------------------------
// The page's address carries its state, so a view can be linked to.

export interface ViewState {
  /** 0 whole, 1 fully apart. */
  explode: number;
  /** A part's id, or null. */
  part: string | null;
  /** The visitor's turn round the machine and tilt, radians. */
  turn: number;
  tilt: number;
  /** How much larger than fitted the picture is: 1 as framed, 2 twice the size. */
  zoom: number;
  /** The point of the machine (model metres) a zoomed picture heads for, where
   *  the visitor has pointed at one or moved the picture; null for the picked
   *  part, or the middle of the figure with none picked. */
  at: Vec3 | null;
}

export const HOME: ViewState = { explode: 0, part: null, turn: 0, tilt: 0, zoom: 1, at: null };

// --- zooming ---------------------------------------------------------------
// At 1 the picture is as the camera fits it. On a wide screen that is the
// whole figure, and there is nothing further out. A narrow one fits the
// assemblies and lets the covers run off its edges (innerBoxes), so it comes
// out as far as `min`, where the covers are in the picture as well. `max` is
// near enough to read a board's markings and the stencils on the covers.
export const ZOOM_RANGE = { min: 0.5, max: 8 } as const;
/** One press of a zoom button or key: two presses double the picture. */
export const ZOOM_STEP = Math.SQRT2;

export function zoomRange(narrow: boolean): { min: number; max: number } {
  return { min: narrow ? ZOOM_RANGE.min : 1, max: ZOOM_RANGE.max };
}

export function clampZoom(zoom: number, narrow: boolean): number {
  const { min, max } = zoomRange(narrow);
  return Number.isFinite(zoom) ? Math.min(max, Math.max(min, zoom)) : 1;
}

/** The zoom `steps` presses in (or, negative, out) from `zoom`. The fitted
 *  picture is always one of the stops, whichever side it is come to from. */
export function zoomBy(zoom: number, steps: number, narrow: boolean): number {
  const to = clampZoom(zoom * ZOOM_STEP ** steps, narrow);
  if ((zoom - 1) * (to - 1) < 0 || Math.abs(to - 1) < 0.02) return 1;
  return to;
}

/** How far a zoomed picture's middle has gone from the middle of the figure
 *  to the point it heads for: nowhere as fitted, half-way at twice the size,
 *  and never all the way. So the fitted picture's edges are never left
 *  behind, and zooming out brings the whole figure back. */
export function pulled(zoom: number): number {
  return 1 - 1 / Math.max(1, zoom);
}

/** How far a narrow screen's picture has come out from the assemblies to the
 *  whole figure, covers and all: 0 at 1 and nearer, 1 at the furthest out. */
export function widened(zoom: number): number {
  return clamp01((1 - zoom) / (1 - ZOOM_RANGE.min));
}

/** A point held inside a box: the picture cannot be taken off the figure. */
export function heldIn(p: Vec3, box: Box): Vec3 {
  return [
    Math.min(box[1], Math.max(box[0], p[0])),
    Math.min(box[3], Math.max(box[2], p[1])),
    Math.min(box[5], Math.max(box[4], p[2])),
  ];
}

// --- sliding shut ----------------------------------------------------------

/** What a view comes to with the machine slid fully shut. Shut, the machine
 *  is the cabinet as the film shows it. A part behind the covers cannot stay
 *  picked there, since nothing would show that it is: its entry closes and
 *  the view goes back to where the page opens. A part the shut machine shows
 *  (the covers, the lamps, the display) stays picked, lit where it sits; one
 *  with a side of its own is turned to that side at the fitted size, so it is
 *  in the picture. */
export function shutView(v: ViewState): ViewState {
  if (stageAt(v.explode) !== "whole" || !v.part) return v;
  const part = PARTS.find((p) => p.id === v.part);
  if (!part?.shows) return { ...HOME, explode: v.explode };
  if (!part.view) return v;
  return { ...v, turn: part.view.turn, tilt: part.view.tilt ?? 0, zoom: 1, at: null };
}

/** The control moved to `explode`. Arriving at fully shut settles the view
 *  (shutView); a machine already shut is left as the visitor has it. */
export function slideTo(v: ViewState, explode: number): ViewState {
  const next = { ...v, explode: clamp01(explode) };
  return stageAt(v.explode) === "whole" ? next : shutView(next);
}

// --- the address -----------------------------------------------------------

function number(raw: string | null, fallback: number, min: number, max: number): number {
  if (raw === null || raw.trim() === "") return fallback;
  const v = Number(raw);
  return Number.isFinite(v) ? Math.min(max, Math.max(min, v)) : fallback;
}

function point(raw: string | null): Vec3 | null {
  const v = (raw ?? "").trim().split(/[\s,]+/).map((n) => (n === "" ? NaN : Number(n)));
  if (v.length !== 3 || !v.every(Number.isFinite)) return null;
  // somewhere about the machine: the scene holds it to the figure as it stands
  return [number(String(v[0]), 0, -20, 20), number(String(v[1]), 0, -20, 20), number(String(v[2]), 0, -20, 20)];
}

/** Read the state out of a query string. A part that is not in the list is
 *  no part; a picked part with no `explode` opens the machine far enough to
 *  show it; a machine that is shut reads as one slid shut (shutView). */
export function readView(search: string): ViewState {
  const q = new URLSearchParams(search);
  const part = PARTS.find((p) => p.id === q.get("part")) ?? null;
  const zoom = number(q.get("zoom"), HOME.zoom, ZOOM_RANGE.min, ZOOM_RANGE.max);
  const read: ViewState = {
    explode: number(q.get("explode"), part ? reveal(part) : HOME.explode, 0, 1),
    part: part ? part.id : null,
    turn: number(q.get("turn"), HOME.turn, -1000, 1000),
    tilt: number(q.get("tilt"), HOME.tilt, TILT_RANGE.min, TILT_RANGE.max),
    zoom,
    at: zoom > 1 ? point(q.get("at")) : null,
  };
  // an address that gives its own view of a part the shut machine shows keeps it
  const own = q.has("turn") || q.has("tilt") || q.has("zoom");
  return own && part?.shows ? read : shutView(read);
}

/** Write the state into a query string, keeping whatever else is there (the
 *  room, the exchange's address). Values at home are left out. */
export function writeView(search: string, v: ViewState): string {
  const q = new URLSearchParams(search);
  const set = (key: string, value: string | null) => (value === null ? q.delete(key) : q.set(key, value));
  const round = (n: number) => String(Math.round(n * 100) / 100);
  // with a part picked the control is always written: read back, a part with
  // no `explode` opens the machine, and a machine slid shut has to stay shut
  set("explode", v.explode > 0.004 ? round(v.explode) : v.part ? "0" : null);
  set("part", v.part);
  set("turn", Math.abs(v.turn) > 0.004 ? round(v.turn) : null);
  set("tilt", Math.abs(v.tilt) > 0.004 ? round(v.tilt) : null);
  set("zoom", Math.abs(v.zoom - 1) > 0.004 ? round(v.zoom) : null);
  // three numbers with spaces between, which an address writes as `at=1.2+0.4+0.9`
  set("at", v.at && v.zoom > 1.004 ? v.at.map(round).join(" ") : null);
  const out = q.toString();
  return out ? `?${out}` : "";
}
