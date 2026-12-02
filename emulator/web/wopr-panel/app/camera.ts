// Where the camera stands: the scene's three stations in front of the machine,
// and the walk all the way round it that a visitor's drag adds.
//
// In front, a small turn swings the camera about what the station looks at,
// as a head does. Past that arc the camera lets go of the station and walks
// round the machine itself: it looks at the cabinet's middle from far enough
// out to clear it, and where the room is tighter than the walk (the racks on
// the left and at the back, the ceiling) it comes in instead of going through
// anything, and widens its lens by as much so the machine stays whole in the
// picture. It steps up to look over the handrail on the right. Turning back
// to the front eases it onto the station again.
//
// No three.js and no DOM, so the walk can be checked under `node --test`.

import { COLS, ROWS } from "./readout.ts";

export type Vec3 = readonly [number, number, number];

// The model is built in metres with X along the machine, Y front to back and
// Z up, its front-left foot at the origin. glTF turns that to Y up and
// centres it; `at` converts a model position to the scene.
const HALF_LENGTH = 1.325;
const HALF_DEPTH = 0.76;
export function at(x: number, y: number, z: number): Vec3 {
  return [x - HALF_LENGTH, z, HALF_DEPTH - y];
}

// The readout stands in the tower window where the model has its LED matrix.
export const DISPLAY = { x: 2.03, y: 0.094, z0: 1.0285, w: 0.184 };
export const DISPLAY_H = (DISPLAY.w * ROWS) / COLS;
export const DISPLAY_CENTRE = at(DISPLAY.x, DISPLAY.y, DISPLAY.z0 + DISPLAY_H / 2);

/** The box the cabinet fills (wopr.glb's own bounds; the latch knobs are the
 *  furthest things forward and back). */
export const CABINET = { min: [-1.326, 0, -0.822] as Vec3, max: [1.326, 1.42, 0.822] as Vec3 };
/** The space in the room a camera can stand in: the fronts of the equipment
 *  racks on the left and at the back, the glazed wall on the right, the front
 *  wall, the floor and the ceiling (ROOM and rack_row in the site repo's
 *  build_wopr.py). */
export const ROOM = { min: [-4.095, 0, -3.41] as Vec3, max: [5.075, 3.0, 6.36] as Vec3 };
/** The handrail that stands in that space, right of the machine: a run along
 *  the room and a return to the glazed wall, as boxes from the floor to the
 *  top rail. The camera goes over it. */
export const HANDRAIL = [
  { min: [3.104, 0, -0.561] as Vec3, max: [3.146, 1.041, 3.681] as Vec3 },
  { min: [3.104, 0, -0.561] as Vec3, max: [4.346, 1.041, -0.519] as Vec3 },
];
/** The camera keeps this far from all of those. */
export const CLEAR = 0.2;
// The widest the lens opens when the room has brought the camera in (degrees
// across the picture).
const WIDEST = 76;

/** How far a drag can tilt the camera from the station's own height (radians). */
export const TILT = { min: -0.3, max: 1.2 };
// The camera's height above (or below) what it looks at, as an angle.
const ELEVATION = { min: -0.12, max: 1.25 };

// Camera stations, as (camera, look-at, horizontal field of view in degrees):
// the film's three-quarter view of the whole machine, a closer view of the
// tower with the end of the lamp slot still in frame, and the readout.
// `walk` is how far off the machine's sides the camera keeps when the visitor
// takes it round from there: about as far as the far station stands, and
// never so near that the picture is only a slab of paint.
const STATIONS = [
  { z: 0.0, cam: at(-1.3, -2.95, 1.3), look: at(1.22, 0.35, 0.7), hfov: 58.7, walk: 3.3 },
  { z: 0.55, cam: at(1.25, -0.95, 1.12), look: at(1.9, 0.08, 1.05), hfov: 54.4, walk: 2.2 },
  // aimed a little above the readout, so the lamp clusters beside it are whole
  { z: 1.0, cam: at(2.0, -0.33, 1.12), look: [DISPLAY_CENTRE[0], DISPLAY_CENTRE[1] + 0.03, DISPLAY_CENTRE[2]] as Vec3, hfov: 54.4, walk: 1.6 },
];

function smooth(t: number): number {
  const c = Math.min(1, Math.max(0, t));
  return c * c * (3 - 2 * c);
}

function mix(a: Vec3, b: Vec3, t: number): Vec3 {
  return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
}

/** The scene's own camera at `zoom`: 0 the whole machine, 1 the readout. */
export function station(zoom: number): { cam: Vec3; look: Vec3; hfov: number; walk: number } {
  const k = zoom <= STATIONS[1].z ? 0 : 1;
  const a = STATIONS[k];
  const b = STATIONS[k + 1];
  const t = smooth((zoom - a.z) / (b.z - a.z));
  return {
    cam: mix(a.cam, b.cam, t),
    look: mix(a.look, b.look, t),
    hfov: a.hfov + (b.hfov - a.hfov) * t,
    walk: a.walk + (b.walk - a.walk) * t,
  };
}

// Which way the far station stands from the machine. Behind the machine the
// walk is measured from here at every zoom, so moving in and out there goes
// straight in and out.
const FAR_BEARING = Math.atan2(STATIONS[0].cam[0] - STATIONS[0].look[0], STATIONS[0].cam[2] - STATIONS[0].look[2]);

// The turn over which the camera lets go of the station, after the front arc.
// Longer when close: the readout is well off the machine's middle, and the
// aim has that far to travel.
const LET_GO = { far: 0.6, near: 1.1 };
// A station's aim is on the machine's front, so from there the camera must
// have let go before it looks along the front instead of at it: it starts to
// when it is this far round from square-on, and has by the second angle.
const SQUARE_ON = [0.7, 1.5];

/** An angle as the nearest way round to it, -pi to pi. */
function wrap(angle: number): number {
  return angle - 2 * Math.PI * Math.round(angle / (2 * Math.PI));
}

/** The smaller of two lengths, rounded where they meet (never more than
 *  either, and exactly the smaller when they are `k` apart). */
function lesser(a: number, b: number, k: number): number {
  const h = 0.5 + (0.5 * (b - a)) / k;
  if (h >= 1) return a;
  if (h <= 0) return b;
  return b + (a - b) * h - k * h * (1 - h);
}

/** How far a ray from `from` along `dir` (inside the box) goes before it
 *  leaves the box, per axis. */
function exits(from: Vec3, dir: Vec3, min: Vec3, max: Vec3, grow: number): number[] {
  return [0, 1, 2].map((k) => {
    if (dir[k] > 1e-9) return (max[k] + grow - from[k]) / dir[k];
    if (dir[k] < -1e-9) return (min[k] - grow - from[k]) / dir[k];
    return Infinity;
  });
}

export interface View {
  cam: Vec3;
  look: Vec3;
  /** Horizontal field of view, degrees. */
  hfov: number;
}

/** The camera for a zoom (0 to 1), the visitor's turn round the machine
 *  (radians, any number of times round) and tilt (radians, up is positive). */
export function view(zoom: number, turn: number, tilt: number): View {
  const s = station(zoom);
  const off: Vec3 = [s.cam[0] - s.look[0], s.cam[1] - s.look[1], s.cam[2] - s.look[2]];
  const reach = Math.hypot(off[0], off[1], off[2]);
  const bearing = Math.atan2(off[0], off[2]);

  // How far from the station's own view the visitor has gone: 0 within the
  // front arc, 1 once the camera is walking round the machine.
  const round = Math.abs(wrap(turn));
  const arc = 0.55 - 0.3 * zoom; // less room to swing when close
  const letGo = LET_GO.far + (LET_GO.near - LET_GO.far) * zoom;
  const oblique = (Math.abs(wrap(turn + bearing)) - SQUARE_ON[0]) / (SQUARE_ON[1] - SQUARE_ON[0]);
  const walking = smooth(
    Math.hypot(Math.max(0, (round - arc) / letGo, oblique), Math.max(0, tilt - 0.3) / 0.5),
  );
  const behind = smooth((round - arc) / (Math.PI - arc));

  const heading = turn + bearing + (FAR_BEARING - bearing) * behind;
  const elevation = Math.min(ELEVATION.max, Math.max(ELEVATION.min, Math.asin(off[1] / reach) + tilt));
  const dir: Vec3 = [
    Math.sin(heading) * Math.cos(elevation),
    Math.sin(elevation),
    Math.cos(heading) * Math.cos(elevation),
  ];

  // Walking, the camera looks at the middle of the machine from an egg-shaped
  // path around it: the machine's own shape, grown by the distance kept.
  const middle: Vec3 = [0, 0.7 + 0.2 * zoom, 0];
  const kept = s.walk;
  const egg = 1 / Math.hypot(
    dir[0] / (CABINET.max[0] + kept),
    dir[1] / (CABINET.max[1] - middle[1] + kept),
    dir[2] / (CABINET.max[2] + kept),
  );

  const look = mix(s.look, middle, walking);
  const wanted = reach + (egg - reach) * walking;
  let distance = wanted;

  // The room: come in where it is tighter than that. The walls and the
  // ceiling are taken together so that the path rounds the room's corners.
  const walls = exits(look, dir, ROOM.min, ROOM.max, -CLEAR);
  if (dir[1] < 0) walls[1] = Infinity; // the floor is met differently, below
  const room = Math.pow(walls.reduce((sum, t) => sum + Math.pow(t, -6), 0), -1 / 6);
  distance = lesser(distance, room, 0.5);
  // The machine: never nearer than its own box, grown by the same margin.
  // (What the camera looks at is always inside that box.)
  distance = Math.max(distance, Math.min(...exits(look, dir, CABINET.min, CABINET.max, CLEAR)));

  // The floor: a camera that would sink into it stays above it where it is,
  // instead of coming in along it. Towards the handrail the least height
  // rises, so that the camera is over the top rail before it reaches it.
  const x = look[0] + dir[0] * distance;
  const rail = HANDRAIL[0];
  const over = smooth((x - (rail.min[0] - CLEAR - 1.0)) / 1.0);
  const floor = ROOM.min[1] + CLEAR + (rail.max[1] - ROOM.min[1]) * over;
  const height = -lesser(-(look[1] + dir[1] * distance), -floor, 0.15);

  // Brought in by the room, the camera opens its lens so the machine is as
  // large in the picture as it would have been from where it meant to stand.
  const half = Math.tan((s.hfov * Math.PI) / 360) * (wanted / distance);
  const hfov = wanted > distance ? Math.min(Math.max(WIDEST, s.hfov), (Math.atan(half) * 360) / Math.PI) : s.hfov;
  return { cam: [x, height, look[2] + dir[2] * distance], look, hfov };
}
