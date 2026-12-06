// The insides of the machine, built when the page loads from simple solids
// and painted boards: none of it is downloaded, and none of it is in the
// film. parts.ts says what each assembly is read as and where it sits; this
// file gives each a shape a person who knows the hardware of 1983 would
// recognise: card cages, cold plates, sealed disk assemblies, bus bars.
//
// A builder gets the box its piece fills (parts.ts) and returns a group, in
// the cabinet model's own metres, and where it has them the cards that slide
// out of it.
//
// Browser only.

import * as THREE from "three";
import { grid, labelUv, paintBoard, paintRibbon, paintTwistedPairs, paintWireWrap, seeded, type Chip, type Label } from "./boards.ts";
import { staircase } from "./explode.ts";
import { Batch, Deck, boardMaterial, boxGeometry, cardGeometry, type Materials } from "./kit.ts";
import type { Box, Vec3 } from "./parts.ts";

export interface Built {
  group: THREE.Group;
  deck?: Deck;
}

export interface Kit {
  m: Materials;
  /** The renderer's anisotropy limit. */
  anisotropy: number;
  /** The code search unit's row of characters, drawn by scene.ts. */
  characters: THREE.Texture;
  /** Painted boards, made once each. */
  boards: Map<string, THREE.MeshStandardMaterial>;
  /** The sheet of stickers, tags and stencils (boards.ts LABELS). */
  labels: THREE.Material;
}

// ---------------------------------------------------------------------------
// The boards. Millimetres; the edge connector along the bottom.

const GREEN = { mask: "#1b4a2b", trace: "#2c6b41" };
const OLIVE = { mask: "#3a5330", trace: "#587646" };
const TEAL = { mask: "#0f4548", trace: "#1f6d70" };
const BLUE = { mask: "#19365c", trace: "#2b5a94" };
const TAN = { mask: "#6a5126", trace: "#8a6c38" };

function board(kit: Kit, name: string): THREE.MeshStandardMaterial {
  const had = kit.boards.get(name);
  if (had) return had;
  const a = kit.anisotropy;
  let chips: Chip[] = [];
  let painted;
  switch (name) {
    case "ecl": // a logic module of the main processor, on its copper plate
      chips = [
        ...grid("flat", 22, 34, 11, 7, 13, 15, 19.6, 18),
        ...grid("sip", 22, 45, 11, 2.4, 13, 14, 19.6, 18),
        ...grid("hdr", 20, 12, 56, 8, 4, 1, 68, 0),
      ];
      painted = paintBoard({ legend: "LOGIC MODULE", w: 300, h: 330, ...OLIVE, chips, plate: 7, seed: 11 }, a);
      break;
    case "lisp": // a board of the symbolic processor
      chips = [
        ...grid("dip", 18, 24, 25, 7.5, 8, 12, 32, 16),
        ...grid("sip", 18, 34.5, 22, 2.5, 8, 6, 32, 32),
        ...grid("cer", 20, 222, 52, 15, 4, 1, 66, 0),
        ...grid("prom", 18, 248, 32, 13, 7, 1, 38, 0),
        ...grid("dip", 18, 274, 25, 7.5, 8, 1, 32, 0),
        ...grid("hdr", 20, 302, 50, 7, 3, 1, 90, 0),
      ];
      painted = paintBoard({ legend: "TAG PROCESSOR", w: 290, h: 330, ...GREEN, chips, fingers: [[20, 130], [160, 270]], seed: 12 }, a);
      break;
    case "slice": // one processor of the parallel bank
      chips = [
        ...grid("dip", 30, 40, 25, 7.5, 15, 16, 32, 17),
        ...grid("prom", 40, 330, 32, 14, 6, 4, 40, 23),
        ...grid("dip", 300, 330, 23, 7.5, 7, 6, 29, 15.5),
        ...grid("cer", 40, 440, 52, 15, 4, 1, 70, 0),
        { k: "cer", x: 340, y: 440, w: 52, h: 15 },
        { k: "can", x: 440, y: 440, w: 20, h: 13 },
        ...grid("hdr", 60, 492, 60, 7, 2, 1, 240, 0),
        ...grid("sip", 30, 312, 22, 2.5, 15, 1, 32, 0),
      ];
      painted = paintBoard({ legend: "SLICE PROCESSOR", w: 520, h: 530, ...TEAL, chips, fingers: [[40, 240], [280, 480]], seed: 13 }, a);
      break;
    case "dram": // a memory array card
      chips = [
        ...grid("dip", 24, 30, 20, 7, 18, 26, 22.5, 17),
        ...grid("dip", 440, 30, 26, 7.5, 1, 21, 0, 21),
        ...grid("cer", 40, 482, 52, 15, 2, 1, 70, 0),
        ...grid("dip", 190, 486, 25, 7.5, 9, 1, 31, 0),
      ];
      painted = paintBoard({ legend: "MEMORY ARRAY 64K", w: 490, h: 530, ...GREEN, chips, fingers: [[30, 230], [260, 460]], seed: 14 }, a);
      break;
    case "bubble": { // a board of the bubble store
      chips = [...grid("dip", 40, 40, 25, 7.5, 16, 9, 34, 20)];
      for (const y of [262, 372]) {
        for (const x of [50, 185, 320, 455]) {
          chips.push(
            { k: "can", x, y, w: 46, h: 46 },
            { k: "dip", x: x + 54, y: y + 4, w: 25, h: 7.5 },
            { k: "dip", x: x + 54, y: y + 18, w: 25, h: 7.5 },
            { k: "to220", x: x + 54, y: y + 32, w: 10, h: 13 },
            { k: "to220", x: x + 68, y: y + 32, w: 10, h: 13 },
          );
        }
      }
      chips.push(...grid("cap", 60, 228, 18, 18, 4, 1, 135, 0));
      painted = paintBoard({ legend: "BUBBLE STORE", w: 600, h: 500, ...TAN, chips, fingers: [[60, 260], [320, 520]], seed: 15 }, a);
      break;
    }
    case "modem": // one line's modem card
      chips = [
        { k: "xfmr", x: 18, y: 150, w: 32, h: 32 },
        { k: "xfmr", x: 18, y: 106, w: 32, h: 32 },
        { k: "relay", x: 62, y: 184, w: 26, h: 14 },
        { k: "relay", x: 62, y: 164, w: 26, h: 14 },
        { k: "can", x: 100, y: 188, w: 15, h: 10 },
        { k: "cer", x: 126, y: 150, w: 52, h: 15 },
        { k: "dip", x: 126, y: 176, w: 52, h: 15 },
        ...grid("dip", 100, 30, 25, 7.5, 6, 6, 32, 18),
        ...grid("res", 18, 30, 62, 4, 1, 8, 0, 9),
        ...grid("cap", 64, 112, 13, 13, 2, 2, 17, 17),
        ...grid("hdr", 200, 150, 60, 7, 1, 2, 0, 26),
      ];
      painted = paintBoard({ legend: "DATA SET", w: 300, h: 230, ...GREEN, chips, seed: 16, px: 512 }, a);
      break;
    case "lampdriver": // behind a module of a lamp panel: sockets above, drivers below
      chips = [
        ...grid("pad", 10, 52, 8, 5, 20, 9, 12.2, 12),
        ...grid("dip", 12, 14, 25, 7.5, 7, 2, 34, 15),
      ];
      painted = paintBoard({ legend: "LAMP DRIVER", w: 260, h: 165, ...TAN, chips, seed: 17, px: 512 }, a);
      break;
    case "code": // one character position of the code search unit
      chips = [
        ...grid("cer", 12, 30, 32, 14, 3, 14, 40, 27),
        ...grid("flat", 22, 48, 11, 6, 3, 13, 40, 27),
        { k: "hdr", x: 40, y: 418, w: 50, h: 7 },
      ];
      painted = paintBoard({ legend: "CODE POSITION", w: 135, h: 450, ...BLUE, chips, fingers: [[15, 120]], seed: 18, px: 768 }, a);
      break;
    case "driver": // the board behind the tower window
      chips = [
        ...grid("dip", 30, 24, 25, 7.5, 12, 8, 39, 24),
        ...grid("to220", 34, 205, 10, 13, 24, 1, 19, 0),
        ...grid("hdr", 40, 8, 60, 7, 2, 1, 380, 0),
      ];
      painted = paintBoard({ legend: "DISPLAY DRIVER", w: 520, h: 230, ...GREEN, chips, seed: 19, px: 768 }, a);
      break;
    case "drive": // a disk drive's own electronics
      chips = [
        ...grid("dip", 14, 12, 25, 7.5, 12, 4, 33, 17),
        { k: "cer", x: 20, y: 84, w: 52, h: 15 },
        ...grid("to220", 110, 84, 10, 13, 6, 1, 18, 0),
        ...grid("cap", 240, 82, 14, 14, 4, 1, 20, 0),
      ];
      painted = paintBoard({ legend: "DRIVE CONTROL", w: 420, h: 110, ...GREEN, chips, seed: 20, px: 512 }, a);
      break;
    case "mother": // a cage's motherboard, bare but for its slots
      chips = [...grid("hdr", 20, 30, 8, 440, 24, 1, 25.5, 0)];
      painted = paintBoard({ legend: "MOTHERBOARD", w: 640, h: 500, ...GREEN, chips, seed: 21, px: 512 }, a);
      break;
    case "wirewrap":
      painted = paintWireWrap(1080, 350, 31, a);
      break;
    case "pairs": // the main processor's backplane: a connector a module
      painted = paintTwistedPairs(1080, 350, 40, 32, a);
      break;
    default:
      throw new Error(`no board ${name}`);
  }
  const mat = boardMaterial(painted.map, painted.bump);
  if (name === "wirewrap" || name === "pairs") {
    mat.bumpScale = 1.2;
    mat.roughness = 0.45;
  }
  kit.boards.set(name, mat);
  return mat;
}

// ---------------------------------------------------------------------------
// Things several assemblies share.

/** Cards across X in a cage: card `i` at `x0 + i * pitch`, the last `count`
 *  rising in a staircase. */
function cards(n: number, x0: number, pitch: number, y: number, z: number, count: number): Deck {
  const at: Vec3[] = [];
  const share: number[] = [];
  for (let i = 0; i < n; i++) {
    at.push([x0 + i * pitch, y, z]);
    share.push(staircase(i, n, count));
  }
  return new Deck(at, share);
}

/** A card's stiffener along its top edge and an ejector lever at each end. */
function fittings(deck: Deck, dy: number, dz: number, bar: THREE.Material, lever: THREE.Material): void {
  deck.add(boxGeometry([-0.0035, 0.0035, 0.012, dy - 0.012, dz - 0.002, dz + 0.006]), bar);
  const levers = new Batch();
  levers.box(lever, [-0.003, 0.003, -0.004, 0.02, dz - 0.012, dz + 0.012]);
  levers.box(lever, [-0.003, 0.003, dy - 0.02, dy + 0.004, dz - 0.012, dz + 0.012]);
  const built = levers.build().children[0] as THREE.Mesh;
  deck.add(built.geometry, lever);
}

/** What a cage's left end plate has collected: a screw at each corner, the
 *  assembly's serial label, and one sticker from whoever last signed it off. */
function endPlate(kit: Kit, b: Batch, x: number, y0: number, y1: number, z0: number, z1: number, sticker: "inspected" | "calibrated" | "asset"): void {
  const { m } = kit;
  for (const y of [y0 + 0.018, y1 - 0.018]) for (const z of [z0 + 0.02, z1 - 0.02]) b.screw(m.galv, 0, [x - 0.001, y, z]);
  const top = z1 - 0.04;
  b.labelX(kit.labels, labelUv("serial"), x, y0 + 0.04, y0 + 0.04 + 0.084, top - 0.03, top, -1);
  const [, , w, h] = sticker === "inspected" ? [0, 0, 0.05, 0.03] : sticker === "calibrated" ? [0, 0, 0.07, 0.03] : [0, 0, 0.08, 0.03];
  b.labelX(kit.labels, labelUv(sticker), x, y0 + 0.045, y0 + 0.045 + w, top - 0.075, top - 0.075 + h, -1);
}

function addDeck(group: THREE.Group, deck: Deck): void {
  for (const mesh of deck.meshes) group.add(mesh);
  deck.place([0, 0, 0], 0);
}

/** An axial fan in a square frame, on a wall across Y. */
function fan(b: Batch, m: Materials, x: number, y: number, z: number, size: number, out: -1 | 1): void {
  const h = size / 2;
  const d = 0.032;
  const y0 = out < 0 ? y - d : y;
  for (const [dx, dz] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) {
    b.box(m.black, [x + dx * h - 0.006 * (dx + 1), x + dx * h + 0.006 * (1 - dx), y0, y0 + d, z + dz * h - 0.006 * (dz + 1), z + dz * h + 0.006 * (1 - dz)]);
  }
  b.box(m.black, [x - h, x + h, y0, y0 + d, z - h, z - h + 0.008]);
  b.box(m.black, [x - h, x + h, y0, y0 + d, z + h - 0.008, z + h]);
  b.box(m.black, [x - h, x - h + 0.008, y0, y0 + d, z - h, z + h]);
  b.box(m.black, [x + h - 0.008, x + h, y0, y0 + d, z - h, z + h]);
  b.cyl(m.aluDark, 1, [x, y0 + d / 2, z], h * 0.36, d * 0.9, 20);
  for (let k = 0; k < 7; k++) {
    const blade = new THREE.BoxGeometry(h * 0.56, 0.002, h * 0.3);
    blade.rotateX(0.5);
    blade.translate(h * 0.64, 0, 0);
    blade.rotateY((k / 7) * Math.PI * 2);
    blade.translate(x, y0 + d / 2, z);
    b.add(m.black, blade);
  }
  // a wire guard
  for (const r of [0.5, 0.78, 0.98]) {
    const ring = new THREE.TorusGeometry(h * r, 0.0012, 5, 28);
    ring.rotateX(Math.PI / 2);
    ring.translate(x, out < 0 ? y0 - 0.002 : y0 + d + 0.002, z);
    b.add(m.plated, ring);
  }
}

/** A hex bolt head with its washer, standing on a face: `axis` is the way it
 *  points (0 X, 1 Y, 2 Z), `out` the side of the face it is on. */
function bolt(b: Batch, mat: THREE.Material, axis: 0 | 1 | 2, c: Vec3, out: -1 | 1, r = 0.008): void {
  const at = (d: number): Vec3 => [c[0] + (axis === 0 ? out * d : 0), c[1] + (axis === 1 ? out * d : 0), c[2] + (axis === 2 ? out * d : 0)];
  b.cyl(mat, axis, at(0.0008), r * 1.55, 0.0016, 12);
  b.cyl(mat, axis, at(0.0016 + r * 0.35), r, r * 0.7, 6);
}

/** Where a cable through `points` is at height `z` (the cables that drop to
 *  the floor lean, so a tie or a sleeve has to be found on the curve). */
function atHeight(points: readonly Vec3[], tension: number, z: number): Vec3 {
  const curve = new THREE.CatmullRomCurve3(points.map((p) => new THREE.Vector3(...p)), false, "catmullrom", tension);
  let lo = 0;
  let hi = 1;
  const falls = points[0][2] > points[points.length - 1][2];
  for (let i = 0; i < 24; i++) {
    const mid = (lo + hi) / 2;
    if (curve.getPoint(mid).z > z === falls) lo = mid;
    else hi = mid;
  }
  const p = curve.getPoint((lo + hi) / 2);
  return [p.x, p.y, p.z];
}

/** A cable marker: a sleeve shrunk on, and a numbered flag beside it that
 *  reads from the front and from the back. `axis` is the way the cable runs
 *  there (0 along the machine, 2 up and down). */
function marker(kit: Kit, b: Batch, axis: 0 | 2, c: Vec3, r: number, flag: Label | null): void {
  b.cyl(kit.m.white, axis, c, r + 0.0016, 0.034, 12);
  if (!flag) return;
  const [x, y, z] = c;
  const [x0, x1, z0, z1] = axis === 2 ? [x + r, x + r + 0.046, z - 0.01, z + 0.01] : [x - 0.023, x + 0.023, z + r, z + r + 0.02];
  b.labelY(kit.labels, labelUv(flag), y, x0, x1, z0, z1, -1);
  b.labelY(kit.labels, labelUv(flag), y, x0, x1, z0, z1, 1);
}

/** A turn of lacing cord round a cable. */
function lace(b: Batch, mat: THREE.Material, axis: 0 | 2, c: Vec3, r: number, turns: 1 | 2 = 2): void {
  for (const d of turns === 2 ? [-0.0025, 0.0025] : [0]) {
    const tie = new THREE.TorusGeometry(r + 0.0008, 0.0016, 5, 14);
    if (axis === 0) tie.rotateY(Math.PI / 2);
    tie.translate(c[0] + (axis === 0 ? d : 0), c[1], c[2] + (axis === 2 ? d : 0));
    b.add(mat, tie);
  }
}

// ---------------------------------------------------------------------------
// The assemblies.

function frame(kit: Kit): Built {
  const { m } = kit;
  const b = new Batch();
  const t = 0.04;
  const h = t / 2;
  const xs = [0.07, 0.725, 1.285, 1.645, 2.405, 2.575];
  const ys = [0.065, 0.76, 1.455];
  // the base: uprights, and rails at the floor and under the decks
  for (const x of xs) {
    for (const y of ys) b.box(m.steel, [x - h, x + h, y - h, y + h, 0.105, 0.705]);
    for (const z of [0.125, 0.685]) b.box(m.steel, [x - h, x + h, ys[0], ys[2], z - h, z + h]);
  }
  for (const y of ys) {
    for (const z of [0.125, 0.685]) b.box(m.steel, [xs[0], xs[5], y - h, y + h, z - h, z + h]);
  }
  b.box(m.sheet, [xs[0] - h, xs[5] + h, ys[0] - h, ys[2] + h, 0.1, 0.106]);
  // the tower: four posts and a ring round the top, with the bars the cages hang between
  const s = 0.03;
  const k = s / 2;
  const tx = [1.69, 2.37];
  const ty = [0.055, 1.465];
  for (const x of tx) {
    for (const y of ty) b.box(m.steel, [x - k, x + k, y - k, y + k, 0.705, 1.39]);
    b.box(m.steel, [x - k, x + k, ty[0], ty[1], 1.36, 1.39]);
  }
  for (const y of [ty[0], 0.322, 0.92, ty[1]]) b.box(m.steel, [tx[0], tx[1], y - k, y + k, 1.36, 1.39]);
  b.box(m.sheet, [tx[0] - k, tx[1] + k, ty[0] - k, ty[1] + k, 0.762, 0.768]);
  for (const y of [ty[0], 0.322, 0.92, ty[1]]) b.box(m.steel, [tx[0], tx[1], y - k, y + k, 0.74, 0.765]);


  // It is welded: a bead round every rail where it meets an upright.
  const bead = 0.005;
  const lip = 0.0025;
  for (const z of [0.125, 0.685]) {
    for (const x of xs) {
      for (const y of ys) {
        for (const side of [-1, 1]) {
          const bx = x + side * (h + bead / 2);
          if (bx > xs[0] && bx < xs[5]) b.box(m.weld, [bx - bead / 2, bx + bead / 2, y - h - lip, y + h + lip, z - h - lip, z + h + lip]);
          const by = y + side * (h + bead / 2);
          if (by > ys[0] && by < ys[2]) b.box(m.weld, [x - h - lip, x + h + lip, by - bead / 2, by + bead / 2, z - h - lip, z + h + lip]);
        }
      }
    }
  }
  for (const x of tx) for (const y of ty) b.box(m.weld, [x - k - lip, x + k + lip, y - k - lip, y + k + lip, 1.354, 1.36]);
  // The decks, the trays and the cages bolt to it: heads along the outside of
  // the rails, and a foot plate under each of the tower's posts.
  for (const z of [0.125, 0.685]) {
    for (let i = 0; i < xs.length - 1; i++) {
      const n = xs[i + 1] - xs[i] > 0.5 ? 3 : xs[i + 1] - xs[i] > 0.25 ? 2 : 1;
      for (let j = 0; j < n; j++) {
        const x = xs[i] + ((j + 0.5) * (xs[i + 1] - xs[i])) / n + (z > 0.5 ? 0.04 : -0.03);
        bolt(b, m.galv, 1, [x, ys[0] - h, z], -1);
        bolt(b, m.galv, 1, [x, ys[2] + h, z], 1);
      }
    }
    for (const y of [0.24, 0.58, 0.94, 1.28]) {
      bolt(b, m.galv, 0, [xs[0] - h, y, z], -1);
      bolt(b, m.galv, 0, [xs[5] + h, y, z], 1);
    }
  }
  for (const x of tx) {
    for (const y of ty) {
      b.box(m.steel, [x - 0.04, x + 0.04, y - 0.022, y + 0.022, 0.705, 0.711]);
      for (const side of [-1, 1]) bolt(b, m.galv, 2, [x + side * 0.028, y, 0.711], 1, 0.006);
    }
  }
  // what the riggers and the installers stencilled on it, and whose it is
  const front = ys[0] - h;
  b.labelY(kit.labels, labelUv("bay1"), front, 0.2, 0.27, 0.67, 0.7, -1);
  b.labelY(kit.labels, labelUv("bay2"), front, 0.86, 0.93, 0.67, 0.7, -1);
  b.labelY(kit.labels, labelUv("bay3"), front, 1.8, 1.87, 0.67, 0.7, -1);
  b.labelY(kit.labels, labelUv("asset"), front, 1.05, 1.13, 0.11, 0.14, -1);
  b.labelY(kit.labels, labelUv("inspected"), ys[2] + h, 0.3, 0.35, 0.67, 0.7, 1);
  for (const y of [0.13, 1.32]) {
    b.labelX(kit.labels, labelUv("lift"), xs[0] - h, y, y + 0.07, 0.67, 0.7, -1);
    b.labelX(kit.labels, labelUv("lift"), xs[5] + h, y, y + 0.07, 0.67, 0.7, 1);
  }

  // The drop to the raised floor, in the bays behind the two riveted plates:
  // signal cables at the front, the power feed and the refrigerant lines at
  // the back. Each bundle is laced to two cleats across its bay, and every
  // cable wears its number.
  const flags: Label[] = ["w1", "w2", "w3", "w4"];
  let dropped = 0;
  const drop = (x: number, y: number, r: number, mat: THREE.Material, lean: number, cleat: number) => {
    const pts: Vec3[] = [[x + lean, y, 0.7], [x + lean * 0.6, y, 0.5], [x, y, 0.3], [x, y, 0.02]];
    b.pipe(mat, pts, r, 10);
    for (const z of [0.52, 0.22]) {
      const p = atHeight(pts, 0.25, z);
      lace(b, mat === m.white ? m.black : m.lace, 2, p, r);
      // the cord goes on round the cleat behind
      b.box(mat === m.white ? m.black : m.lace, [p[0] - 0.0015, p[0] + 0.0015, Math.min(p[1], cleat), Math.max(p[1], cleat), z - 0.002, z + 0.002]);
    }
    const n = dropped++;
    marker(kit, b, 2, atHeight(pts, 0.25, 0.6 - 0.035 * (n % 3)), r, n % 2 === 0 ? flags[(n / 2) % 4] : null);
  };
  for (const y of [0.27, 1.34]) for (const z of [0.52, 0.22]) b.box(m.galv, [xs[2] + h, xs[3] - h, y - 0.008, y + 0.008, z - 0.012, z + 0.012]);
  drop(1.38, 0.2, 0.016, m.grey, 0.03, 0.27);
  drop(1.43, 0.24, 0.016, m.grey, 0.02, 0.27);
  drop(1.48, 0.2, 0.016, m.grey, -0.01, 0.27);
  drop(1.4, 0.3, 0.012, m.blue, 0.04, 0.27);
  drop(1.46, 0.32, 0.012, m.blue, 0.0, 0.27);
  drop(1.52, 0.3, 0.012, m.white, -0.03, 0.27);
  drop(1.38, 1.3, 0.022, m.black, 0.02, 1.34);
  drop(1.44, 1.3, 0.022, m.black, 0.0, 1.34);
  drop(1.5, 1.3, 0.022, m.black, -0.02, 1.34);
  drop(1.55, 1.24, 0.012, m.yellow, -0.03, 1.34);
  for (const [x, y, r] of [[1.43, 0.25, 0.085], [1.46, 1.29, 0.1]]) {
    const collar = new THREE.TorusGeometry(r, 0.008, 8, 28);
    collar.translate(x, y, 0.108);
    b.add(m.rubber, collar);
  }
  return { group: b.build() };
}

/** The boards behind a lamp panel: one behind each module of the long face,
 *  one behind the end face, each on standoffs. `out` is the way the panel
 *  faces. */
function drivers(kit: Kit, box: Box, out: -1 | 1): Built {
  const { m } = kit;
  const b = new Batch();
  const mat = board(kit, "lampdriver");
  const y = (box[2] + box[3]) / 2;
  const span = (box[1] - box[0] - 0.02) / 4;
  for (let i = 0; i < 4; i++) {
    const x0 = box[0] + 0.01 + i * span + 0.006;
    const x1 = x0 + span - 0.012;
    b.boardY(mat, m.fr4, y, x0, x1, box[4] + 0.004, box[5] - 0.004, (-out) as -1 | 1);
    for (const x of [x0 + 0.012, x1 - 0.012]) {
      for (const z of [box[4] + 0.016, box[5] - 0.016]) b.cyl(m.brass, 1, [x, y + out * 0.008, z], 0.003, 0.016, 6);
    }
    // the ribbon down to the frame
    b.box(m.grey, [x0 + span * 0.38, x0 + span * 0.62, y - out * 0.0035 - 0.001, y - out * 0.0035 + 0.001, box[4] - 0.05, box[4] + 0.03]);
  }
  // the end face's board stands across X, behind the lamps that look out of the machine's left end
  const yEnd0 = out < 0 ? box[3] + 0.02 : box[2] - 0.33;
  b.boardX(mat, m.fr4, box[0] + 0.012, yEnd0, yEnd0 + 0.31, box[4] + 0.004, box[5] - 0.004);
  return { group: b.build() };
}

function mainProcessor(kit: Kit, box: Box): Built {
  const { m } = kit;
  const b = new Batch();
  const [x0, x1, y0, y1, z0, z1] = box;
  const wall = 0.012;
  // the chilled wall the modules' plates are clamped to, on the side the
  // refrigerant comes from: the spine. A line is brazed across it.
  const cold = y1 - 0.004 - wall;
  b.box(m.alu, [x0, x1, cold, cold + wall, z0 + 0.015, z1 - 0.01]);
  const passes = [z0 + 0.06, z0 + 0.14, z0 + 0.22, z0 + 0.3];
  const line: Vec3[] = [[x1 + 0.03, y1, passes[0]]];
  passes.forEach((z, i) => {
    const a = i % 2 === 0 ? x1 - 0.03 : x0 + 0.03;
    const c = i % 2 === 0 ? x0 + 0.03 : x1 - 0.03;
    line.push([a, y1, z], [c, y1, z]);
    if (i < passes.length - 1) line.push([c + (i % 2 === 0 ? -0.022 : 0.022), y1, z + 0.04]);
  });
  line.push([x0 + 0.03 - 0.02, y1, passes[3] + 0.03], [x0 + 0.05, y1 - 0.002, passes[3] + 0.045], [x1 + 0.03, y1 - 0.002, passes[3] + 0.045]);
  b.pipe(m.copper, line, 0.007, 8, 0.05);
  for (const z of [passes[0], passes[3] + 0.045]) b.cyl(m.brass, 0, [x1 + 0.02, y1 - 0.001, z], 0.011, 0.022, 6);
  // the backplane, its wiring side to the front of the machine, where a hand
  // can reach it once the lamp panel is off: twisted pairs from connector to
  // connector, each cut to length for its delay
  const front = y0 + 0.012;
  b.box(m.fr4, [x0 + 0.004, x1 - 0.004, front - 0.003, front, z0 + 0.015, z1 - 0.01]);
  const pairs = board(kit, "pairs");
  b.quad(pairs, [x0 + 0.008, front - 0.0034, z0 + 0.018], [x1 - 0.008, front - 0.0034, z0 + 0.018], [x1 - 0.008, front - 0.0034, z1 - 0.014], [x0 + 0.008, front - 0.0034, z1 - 0.014]);
  // the cage: a base, two ends, and a cold bar between each bank of modules
  b.box(m.zinc, [x0, x1, y0, y1, z0, z0 + 0.014]);
  b.box(m.zinc, [x0, x0 + 0.008, y0, y1, z0, z1 - 0.01]);
  b.box(m.zinc, [x1 - 0.008, x1, y0, y1, z0, z1 - 0.01]);
  endPlate(kit, b, x0, y0, y1, z0, z1 - 0.01, "calibrated");
  const banks = 4;
  const perBank = 10;
  const pitch = 0.0236;
  const bankW = (x1 - x0 - 0.016 - 3 * 0.02) / banks;
  const dy = cold - front - 0.008;
  const dz = z1 - z0 - 0.05;
  const cy = front + 0.004;
  const cz = z0 + 0.018;
  const at: Vec3[] = [];
  const share: number[] = [];
  for (let g = 0; g < banks; g++) {
    const gx = x0 + 0.008 + g * (bankW + 0.02);
    if (g > 0) b.box(m.alu, [gx - 0.017, gx - 0.003, front, cold, z0 + 0.014, z1 - 0.012]);
    for (let i = 0; i < perBank; i++) {
      at.push([gx + (bankW - (perBank - 1) * pitch) / 2 + i * pitch, cy, cz]);
      share.push(g === banks - 1 ? staircase(i, perBank, 7) : 0);
    }
  }
  const group = b.build();
  // a module: a copper plate with a board on each face, the plate standing a little proud
  const deck = new Deck(at, share);
  const ecl = board(kit, "ecl");
  deck.add(boxGeometry([-0.002, 0.002, 0, dy, 0, dz + 0.006]), m.copper, 0.1);
  const pair = new Batch();
  for (const side of [-1, 1]) {
    const g = cardGeometry(0.0016, dy - 0.012, dz - 0.012);
    g.translate(side * 0.0032, 0.006, 0.006);
    pair.add(ecl, g);
  }
  const faces = pair.build().children[0] as THREE.Mesh;
  // the merged pair keeps the faces' texture on every side: its edges are too thin to tell
  deck.add(faces.geometry, ecl, 0.08);
  deck.add(boxGeometry([-0.004, 0.004, dy * 0.42, dy * 0.58, dz + 0.006, dz + 0.016]), m.black);
  addDeck(group, deck);
  return { group, deck };
}

function symbolicProcessor(kit: Kit, box: Box): Built {
  const { m } = kit;
  const b = new Batch();
  const [x0, x1, y0, y1, z0, z1] = box;
  // the backplane, its wiring side to the spine (and to the front of the machine)
  const back = y0 + 0.012;
  b.box(m.fr4, [x0 + 0.004, x1 - 0.004, back - 0.003, back, z0 + 0.015, z1 - 0.01]);
  const ww = board(kit, "wirewrap");
  b.quad(ww, [x0 + 0.008, back - 0.0034, z0 + 0.018], [x1 - 0.008, back - 0.0034, z0 + 0.018], [x1 - 0.008, back - 0.0034, z1 - 0.014], [x0 + 0.008, back - 0.0034, z1 - 0.014]);
  b.box(m.zinc, [x0, x1, y0, y1, z0, z0 + 0.014]);
  b.box(m.zinc, [x0, x0 + 0.008, y0, y1, z0, z1 - 0.01]);
  b.box(m.zinc, [x1 - 0.008, x1, y0, y1, z0, z1 - 0.01]);
  endPlate(kit, b, x0, y0, y1, z0, z1 - 0.01, "inspected");
  // air cooled: a wall of fans on the outside
  const wallY = y1 - 0.034;
  b.box(m.zinc, [x0, x1, wallY - 0.003, wallY, z0 + 0.014, z0 + 0.06]);
  b.box(m.zinc, [x0, x1, wallY - 0.003, wallY, z1 - 0.07, z1 - 0.01]);
  const n = 5;
  const size = 0.19;
  for (let i = 0; i < n; i++) fan(b, m, x0 + 0.06 + size / 2 + i * ((x1 - x0 - 0.12 - size) / (n - 1)), wallY, (z0 + z1) / 2 - 0.002, size, 1);
  // card guides
  for (const y of [back + 0.006, wallY - 0.012]) b.box(m.zinc, [x0 + 0.008, x1 - 0.008, y - 0.003, y + 0.003, z0 + 0.014, z0 + 0.03]);

  const group = b.build();
  const count = 26;
  const pitch = (x1 - x0 - 0.05) / (count - 1);
  const dy = wallY - 0.012 - (back + 0.008);
  const dz = z1 - z0 - 0.05;
  const deck = cards(count, x0 + 0.025, pitch, back + 0.008, z0 + 0.018, 8);
  deck.add(cardGeometry(0.0018, dy, dz), [board(kit, "lisp"), m.fr4], 0.09);
  fittings(deck, dy, dz, m.alu, m.white);
  addDeck(group, deck);
  return { group, deck };
}

/** A card cage in the tower: a motherboard below, two side walls, an end
 *  plate at each end, and `count` cards across X. */
function towerCage(
  kit: Kit, box: Box, name: string, count: number, stair: number,
  walls: THREE.Material, bar: THREE.Material, lever: THREE.Material, leds: boolean,
): Built {
  const { m } = kit;
  const b = new Batch();
  const [x0, x1, y0, y1, z0, z1] = box;
  b.box(m.fr4, [x0, x1, y0, y1, z0, z0 + 0.004]);
  b.quad(board(kit, "mother"), [x0, y1, z0 + 0.0042], [x0, y0, z0 + 0.0042], [x1, y0, z0 + 0.0042], [x1, y1, z0 + 0.0042]);
  for (const y of [y0, y1 - 0.006]) {
    b.box(walls, [x0, x1, y, y + 0.006, z0, z0 + 0.09]);
    b.box(walls, [x0, x1, y, y + 0.006, z1 - 0.09, z1 - 0.012]);
    b.box(walls, [x0, x0 + 0.012, y, y + 0.006, z0, z1 - 0.012]);
    b.box(walls, [x1 - 0.012, x1, y, y + 0.006, z0, z1 - 0.012]);
  }
  for (const x of [x0, x1 - 0.008]) b.box(walls, [x, x + 0.008, y0, y1, z0, z1 - 0.012]);
  endPlate(kit, b, x0, y0, y1, z0, z1 - 0.012, name === "dram" ? "inspected" : "asset");
  const group = b.build();
  const dy = y1 - y0 - 0.03;
  const dz = z1 - z0 - 0.045;
  const pitch = (x1 - x0 - 0.05) / (count - 1);
  const deck = cards(count, x0 + 0.025, pitch, y0 + 0.015, z0 + 0.012, stair);
  deck.add(cardGeometry(0.0018, dy, dz), [board(kit, name), m.fr4], 0.09);
  fittings(deck, dy, dz, bar, lever);
  if (leds) {
    // one lamp a processor, at the front of its top edge
    const lit = deck.add(boxGeometry([-0.003, 0.003, 0.03, 0.042, dz + 0.006, dz + 0.011]), m.ledRed);
    lit.castShadow = false;
    lit.name = "activity";
  }
  addDeck(group, deck);
  return { group, deck };
}

function codeSearch(kit: Kit, box: Box): Built {
  const { m } = kit;
  const b = new Batch();
  const [x0, x1, y0, y1, z0, z1] = box;
  b.box(m.aluDark, [x0, x1, y0, y1, z0, z0 + 0.014]);
  b.box(m.aluDark, [x0, x0 + 0.008, y0, y1, z0, z1 - 0.07]);
  b.box(m.aluDark, [x1 - 0.008, x1, y0, y1, z0, z1 - 0.07]);
  b.box(m.aluDark, [x0, x1, y1 - 0.006, y1, z0, z1 - 0.07]);
  // the row of characters across the top of the front: what each card holds
  const dz0 = z1 - 0.066;
  b.box(m.aluDark, [x0, x1, y0, y0 + 0.012, dz0, z1]);
  b.box(m.aluDark, [x0, x0 + 0.01, y0, y0 + 0.012, z0, dz0]);
  b.box(m.aluDark, [x1 - 0.01, x1, y0, y0 + 0.012, z0, dz0]);
  const lit = new THREE.MeshBasicMaterial({ map: kit.characters, toneMapped: false });
  b.quad(lit, [x0 + 0.02, y0 - 0.0006, dz0 + 0.008], [x1 - 0.02, y0 - 0.0006, dz0 + 0.008], [x1 - 0.02, y0 - 0.0006, z1 - 0.008], [x0 + 0.02, y0 - 0.0006, z1 - 0.008]);
  const group = b.build();
  const count = 10;
  const pitch = (x1 - x0 - 0.04 - 0.018) / (count - 1);
  const dy = y1 - y0 - 0.03;
  const dz = dz0 - z0 - 0.03;
  const at: Vec3[] = [];
  const share: number[] = [];
  for (let i = 0; i < count; i++) {
    at.push([x0 + 0.029 + i * pitch, y0 + 0.018, z0 + 0.018]);
    share.push(staircase(i, count, 10));
  }
  const deck = new Deck(at, share);
  deck.add(cardGeometry(0.0018, dy, dz), [board(kit, "code"), m.fr4], 0.08);
  fittings(deck, dy, dz, m.aluDark, m.orange);
  addDeck(group, deck);
  return { group, deck };
}

function bubbleStore(kit: Kit, box: Box): Built {
  const { m } = kit;
  const b = new Batch();
  const [x0, x1, y0, y1, z0, z1] = box;
  b.box(m.zinc, [x0, x1, y0, y1, z0, z0 + 0.012]);
  for (const x of [x0, x1 - 0.008]) b.box(m.zinc, [x, x + 0.008, y0, y1, z0, z1 - 0.012]);
  for (const y of [y0, y1 - 0.005]) {
    b.box(m.zinc, [x0, x1, y, y + 0.005, z0, z0 + 0.07]);
    b.box(m.zinc, [x0, x1, y, y + 0.005, z1 - 0.08, z1 - 0.012]);
  }
  const group = b.build();
  const count = 8;
  const dy = y1 - y0 - 0.04;
  const dz = z1 - z0 - 0.04;
  const deck = cards(count, x0 + 0.05, (x1 - x0 - 0.1) / (count - 1), y0 + 0.02, z0 + 0.016, 5);
  deck.add(cardGeometry(0.0018, dy, dz), [board(kit, "bubble"), m.fr4], 0.09);
  fittings(deck, dy, dz, m.alu, m.yellow);
  // the modules' shields stand well off the board: two rows of four on each
  const cans = new Batch();
  for (const v of [0.57, 0.79]) {
    for (const u of [0.12, 0.345, 0.57, 0.795]) {
      cans.box(m.galv, [0.001, 0.014, u * dy, u * dy + 0.046 * (dy / 0.6), v * dz - 0.02, v * dz + 0.026]);
    }
  }
  deck.add((cans.build().children[0] as THREE.Mesh).geometry, m.galv);
  addDeck(group, deck);
  return { group, deck };
}

/** Two disk drives side by side in their drawers. The sealed covers are the
 *  piece's "cards": they lift to show the platters. */
function disks(kit: Kit, box: Box): Built {
  const { m } = kit;
  const b = new Batch();
  const [x0, x1, y0, y1, z0] = box;
  const w = (x1 - x0 - 0.07) / 2;
  const covers: Vec3[] = [];
  for (let d = 0; d < 2; d++) {
    const a = x0 + d * (w + 0.07);
    const cx = a + w / 2;
    const cy = y0 + 0.3;
    // the drawer: a tray, slides, and a front panel with a handle and two lamps
    b.box(m.zinc, [a, a + w, y0 + 0.012, y1, z0, z0 + 0.006]);
    for (const x of [a, a + w - 0.006]) b.box(m.zinc, [x, x + 0.006, y0 + 0.012, y1, z0, z0 + 0.05]);
    b.box(m.steel, [a - 0.004, a + w + 0.004, y0, y0 + 0.012, z0 - 0.004, z0 + 0.236]);
    b.box(m.plated, [cx - 0.09, cx + 0.09, y0 - 0.03, y0 - 0.02, z0 + 0.17, z0 + 0.185]);
    for (const x of [cx - 0.085, cx + 0.085]) b.box(m.plated, [x - 0.005, x + 0.005, y0 - 0.03, y0, z0 + 0.172, z0 + 0.183]);
    b.box(m.ledGreen, [a + 0.04, a + 0.052, y0 - 0.003, y0, z0 + 0.19, z0 + 0.202]);
    b.box(m.ledOff, [a + 0.062, a + 0.074, y0 - 0.003, y0, z0 + 0.19, z0 + 0.202]);
    // its number stencilled on the front, a property tag, the last inspection, a screw at each corner
    const unit = (["drive0", "drive1", "drive2", "drive3"] as const)[(z0 > 0.3 ? 0 : 2) + d];
    b.labelY(kit.labels, labelUv(unit), y0, a + 0.03, a + 0.19, z0 + 0.03, z0 + 0.07, -1);
    b.labelY(kit.labels, labelUv("asset"), y0, a + w - 0.115, a + w - 0.03, z0 + 0.03, z0 + 0.062, -1);
    b.labelY(kit.labels, labelUv("inspected"), y0, a + w - 0.085, a + w - 0.03, z0 + 0.185, z0 + 0.218, -1);
    for (const x of [a + 0.012, a + w - 0.012]) for (const z of [z0 + 0.012, z0 + 0.222]) b.screw(m.galv, 1, [x, y0 - 0.001, z]);
    // the head-disk assembly: a cast base, the spindle and its platters, the arm comb
    b.cyl(m.cast, 2, [cx, cy, z0 + 0.03], 0.2, 0.05, 40);
    b.cyl(m.alu, 2, [cx, cy, z0 + 0.1], 0.052, 0.09, 24);
    for (let p = 0; p < 6; p++) b.cyl(m.platter, 2, [cx, cy, z0 + 0.066 + p * 0.013], 0.176, 0.0028, 56);
    b.cyl(m.aluDark, 2, [cx, cy, z0 + 0.148], 0.03, 0.006, 20);
    // the actuator: a voice-coil magnet behind, arms reaching in over the platters
    b.box(m.cast, [cx - 0.085, cx + 0.085, y1 - 0.2, y1 - 0.02, z0 + 0.006, z0 + 0.16]);
    b.cyl(m.core, 1, [cx, y1 - 0.11, z0 + 0.085], 0.06, 0.15, 24);
    for (let p = 0; p < 7; p++) {
      const z = z0 + 0.0595 + p * 0.013;
      b.box(m.alu, [cx - 0.012, cx + 0.012, cy + 0.07, y1 - 0.19, z - 0.0012, z + 0.0012]);
    }
    // its own electronics, flat on the tray at the front
    const pcb = board(kit, "drive");
    b.box(m.fr4, [a + 0.02, a + w - 0.02, y0 + 0.02, y0 + 0.085, z0 + 0.012, z0 + 0.0136]);
    b.quad(pcb, [a + 0.02, y0 + 0.02, z0 + 0.0139], [a + w - 0.02, y0 + 0.02, z0 + 0.0139], [a + w - 0.02, y0 + 0.085, z0 + 0.0139], [a + 0.02, y0 + 0.085, z0 + 0.0139]);
    covers.push([cx, cy, z0 + 0.056]);
  }
  const group = b.build();
  // the sealed cover: a deep cast lid with a rim, ribs across it and a breather
  const deck = new Deck(covers, covers.map(() => 1));
  const lid = new Batch();
  const shell = new THREE.CylinderGeometry(0.19, 0.196, 0.104, 48, 1, true);
  shell.rotateX(Math.PI / 2);
  shell.translate(0, 0, 0.052);
  lid.add(m.cast, shell);
  lid.cyl(m.cast, 2, [0, 0, 0.107], 0.19, 0.006, 48);
  lid.cyl(m.cast, 2, [0, 0, 0.004], 0.204, 0.008, 48);
  for (let r = 0; r < 6; r++) {
    const rib = new THREE.BoxGeometry(0.36, 0.008, 0.006);
    rib.rotateZ((r / 6) * Math.PI);
    rib.translate(0, 0, 0.113);
    lid.add(m.cast, rib);
  }
  lid.cyl(m.aluDark, 2, [0.1, 0.06, 0.114], 0.022, 0.008, 16);
  lid.quad(kit.labels, [-0.075, -0.15, 0.1112], [0.033, -0.15, 0.1112], [0.033, -0.102, 0.1112], [-0.075, -0.102, 0.1112], labelUv("sealed"));
  const lidGroup = lid.build();
  for (const child of lidGroup.children) {
    const mesh = child as THREE.Mesh;
    const made = deck.add(mesh.geometry, mesh.material as THREE.Material);
    made.material = mesh.material as THREE.Material;
  }
  // a cast lid seen from below is still metal
  (m.cast as THREE.MeshStandardMaterial).side = THREE.DoubleSide;
  addDeck(group, deck);
  return { group, deck };
}

function communications(kit: Kit, box: Box): Built {
  const { m } = kit;
  const b = new Batch();
  const [x0, x1, y0, y1, z0, z1] = box;
  const ya = y0 + 0.03; // the front of the equipment, clear of the hatch
  for (const x of [x0, x1 - 0.008]) b.box(m.zinc, [x, x + 0.008, ya, y1 - 0.02, z0, z1]);
  b.box(m.zinc, [x0, x1, ya, y1 - 0.02, z0, z0 + 0.008]);
  // the modem shelf
  const shelf = z0 + 0.285;
  b.box(m.zinc, [x0, x1, ya, ya + 0.36, shelf, shelf + 0.006]);
  b.box(m.zinc, [x0, x1, ya + 0.35, ya + 0.356, shelf, z1 - 0.01]);
  // two link encryptors below it: wrinkle-finished boxes with a key switch and three lamps
  const w = (x1 - x0 - 0.05) / 2;
  for (let i = 0; i < 2; i++) {
    const a = x0 + 0.017 + i * (w + 0.016);
    b.box(m.olive, [a, a + w, ya + 0.012, ya + 0.46, z0 + 0.02, z0 + 0.26]);
    b.box(m.aluDark, [a + 0.012, a + w - 0.012, ya + 0.008, ya + 0.012, z0 + 0.032, z0 + 0.248]);
    b.cyl(m.plated, 1, [a + 0.06, ya + 0.004, z0 + 0.17], 0.016, 0.012, 20);
    b.box(m.black, [a + 0.057, a + 0.063, ya - 0.004, ya, z0 + 0.158, z0 + 0.182]);
    b.cyl(m.plated, 1, [a + 0.06, ya - 0.002, z0 + 0.09], 0.005, 0.02, 10);
    b.box(m.ledGreen, [a + 0.13, a + 0.142, ya + 0.004, ya + 0.008, z0 + 0.19, z0 + 0.202]);
    b.box(m.ledGreen, [a + 0.155, a + 0.167, ya + 0.004, ya + 0.008, z0 + 0.19, z0 + 0.202]);
    b.box(m.ledOff, [a + 0.18, a + 0.192, ya + 0.004, ya + 0.008, z0 + 0.19, z0 + 0.202]);
    b.labelY(kit.labels, labelUv("encryptor"), ya + 0.008, a + 0.105, a + 0.235, z0 + 0.052, z0 + 0.103, -1);
    b.labelY(kit.labels, labelUv("asset"), ya + 0.008, a + 0.17, a + 0.235, z0 + 0.118, z0 + 0.142, -1);
    for (const x of [a + 0.022, a + w - 0.022]) for (const z of [z0 + 0.042, z0 + 0.238]) b.screw(m.galv, 1, [x, ya + 0.007, z]);
    for (const x of [a + 0.03, a + w - 0.03]) {
      b.box(m.plated, [x - 0.005, x + 0.005, ya - 0.022, ya - 0.012, z0 + 0.06, z0 + 0.22]);
      for (const z of [z0 + 0.06, z0 + 0.21]) b.box(m.plated, [x - 0.005, x + 0.005, ya - 0.022, ya + 0.008, z, z + 0.01]);
    }
  }
  // the lines' terminal strip at the back, and the cable away from it
  b.box(m.black, [x0 + 0.04, x1 - 0.04, y1 - 0.08, y1 - 0.06, z0 + 0.32, z0 + 0.42]);
  b.labelY(kit.labels, labelUv("lines"), y1 - 0.06, x0 + 0.045, x1 - 0.045, z0 + 0.425, z0 + 0.445, 1);
  for (let i = 0; i < 24; i++) {
    const x = x0 + 0.06 + (i % 12) * ((x1 - x0 - 0.12) / 11);
    b.cyl(m.brass, 1, [x, y1 - 0.056, z0 + 0.345 + Math.floor(i / 12) * 0.05], 0.006, 0.01, 8);
  }
  const group = b.build();

  // twelve modem cards, their front plates out toward the hatch
  const count = 12;
  const pitch = (x1 - x0 - 0.07) / (count - 1);
  const dy = 0.3;
  const dz = z1 - shelf - 0.03;
  const at: Vec3[] = [];
  const share: number[] = [];
  for (let i = 0; i < count; i++) {
    at.push([x0 + 0.035 + i * pitch, ya + 0.02, shelf + 0.012]);
    share.push(i === count - 1 ? 1 : i === count - 3 ? 0.45 : 0);
  }
  const deck = new Deck(at, share);
  deck.add(cardGeometry(0.0018, dy, dz), [board(kit, "modem"), m.fr4], 0.09);
  deck.add(boxGeometry([-pitch * 0.44, pitch * 0.44, -0.014, -0.011, -0.006, dz + 0.006]), m.alu);
  deck.add(boxGeometry([-0.004, 0.004, -0.03, -0.014, dz * 0.42, dz * 0.58]), m.black);
  // Each line's lamps. The eleven leased circuits show carrier; the last
  // card is the dial-up line, waiting on auto-answer.
  const lamp = (zf: number, pick: (i: number) => THREE.Color) => {
    const mesh = deck.add(boxGeometry([-0.006, 0.006, -0.0165, -0.014, dz * zf - 0.005, dz * zf + 0.005]), new THREE.MeshBasicMaterial({ color: 0xffffff }));
    mesh.castShadow = false;
    for (let i = 0; i < count; i++) mesh.setColorAt(i, pick(i));
    if (mesh.instanceColor) mesh.instanceColor.needsUpdate = true;
  };
  const green = new THREE.Color().setRGB(0.1, 1.5, 0.25);
  const amber = new THREE.Color().setRGB(2.4, 0.85, 0.05);
  const off = new THREE.Color().setRGB(0.03, 0.012, 0.008);
  lamp(0.9, (i) => (i === count - 1 ? off : green));
  lamp(0.8, (i) => (i === count - 1 ? amber : i % 4 === 1 ? off : green));
  lamp(0.7, () => off);
  addDeck(group, deck);
  return { group, deck };
}

function power(kit: Kit, box: Box): Built {
  const { m } = kit;
  const b = new Batch();
  const [x0, x1, y0, y1, z0, z1] = box;
  const w = (x1 - x0 - 0.05) / 2;
  for (let u = 0; u < 2; u++) {
    const a = x0 + u * (w + 0.05);
    b.box(m.zinc, [a, a + w, y0, y1, z0, z0 + 0.008]);
    // the panel at the back of the machine: two breakers and a meter
    b.box(m.steel, [a - 0.004, a + w + 0.004, y1 - 0.01, y1, z0 - 0.004, z1 - 0.02]);
    for (const x of [a + 0.08, a + 0.16]) {
      b.box(m.black, [x - 0.022, x + 0.022, y1, y1 + 0.012, z0 + 0.33, z0 + 0.43]);
      b.box(m.white, [x - 0.008, x + 0.008, y1 + 0.012, y1 + 0.034, z0 + 0.385, z0 + 0.41]);
    }
    b.box(m.black, [a + 0.28, a + 0.4, y1, y1 + 0.008, z0 + 0.3, z0 + 0.42]);
    b.labelY(kit.labels, labelUv("meter"), y1 + 0.008, a + 0.288, a + 0.392, z0 + 0.322, z0 + 0.404, 1);
    b.labelY(kit.labels, labelUv(u === 0 ? "supply1" : "supply2"), y1, a + 0.04, a + 0.2, z0 + 0.07, z0 + 0.116, 1);
    b.labelY(kit.labels, labelUv("caution"), y1, a + 0.04, a + 0.24, z0 + 0.455, z0 + 0.505, 1);
    b.labelY(kit.labels, labelUv("calibrated"), y1, a + 0.3, a + 0.384, z0 + 0.25, z0 + 0.286, 1);
    for (const x of [a + 0.014, a + w / 2, a + w - 0.014]) for (const z of [z0 + 0.014, z1 - 0.036]) b.screw(m.galv, 1, [x, y1 + 0.001, z]);
    b.box(m.ledAmber, [a + 0.3, a + 0.314, y1, y1 + 0.004, z0 + 0.2, z0 + 0.214]);
    // the transformer: a laminated core with a winding on each leg
    const tx = a + 0.13;
    const ty = y0 + 0.2;
    b.box(m.core, [tx - 0.11, tx + 0.11, ty - 0.05, ty + 0.05, z0 + 0.02, z0 + 0.07]);
    b.box(m.core, [tx - 0.11, tx + 0.11, ty - 0.05, ty + 0.05, z0 + 0.27, z0 + 0.32]);
    for (const dx of [-0.085, 0, 0.085]) {
      b.box(m.core, [tx + dx - 0.022, tx + dx + 0.022, ty - 0.05, ty + 0.05, z0 + 0.07, z0 + 0.27]);
      b.cyl(m.winding, 2, [tx + dx, ty, z0 + 0.17], 0.04, 0.17, 20);
    }
    // the rectifiers on a finned heat sink
    const hx = a + 0.37;
    b.box(m.aluDark, [hx - 0.1, hx + 0.1, y0 + 0.08, y0 + 0.33, z0 + 0.02, z0 + 0.034]);
    for (let f = 0; f < 12; f++) {
      const fx = hx - 0.096 + f * (0.192 / 11);
      b.box(m.aluDark, [fx - 0.0025, fx + 0.0025, y0 + 0.08, y0 + 0.33, z0 + 0.034, z0 + 0.19]);
    }
    for (const dy of [0.13, 0.205, 0.28]) {
      b.cyl(m.galv, 2, [hx - 0.05, y0 + dy, z0 + 0.205], 0.016, 0.03, 6);
      b.cyl(m.galv, 2, [hx + 0.05, y0 + dy, z0 + 0.205], 0.016, 0.03, 6);
    }
    // the filter capacitors, and the bars that carry the current up to the spine
    for (let c = 0; c < 6; c++) {
      const cx = a + 0.06 + (c % 3) * 0.085;
      const cy = y0 + 0.42 + Math.floor(c / 3) * 0.085;
      b.cyl(m.can, 2, [cx, cy, z0 + 0.1], 0.036, 0.18, 24);
      b.cyl(m.alu, 2, [cx, cy, z0 + 0.192], 0.034, 0.004, 24);
      b.cyl(m.brass, 2, [cx - 0.014, cy, z0 + 0.2], 0.006, 0.014, 6);
      b.cyl(m.brass, 2, [cx + 0.014, cy, z0 + 0.2], 0.006, 0.014, 6);
    }
    for (const dy of [0.42, 0.505]) b.box(m.copper, [a + 0.03, a + 0.26, y0 + dy - 0.012, y0 + dy + 0.012, z0 + 0.206, z0 + 0.212]);
    for (const [dx, dy] of [[0.3, 0.42], [0.34, 0.505]]) {
      b.box(m.copper, [a + 0.03, a + dx, y0 + dy - 0.012, y0 + dy + 0.012, z0 + 0.206, z0 + 0.212]);
      b.box(m.copper, [a + dx - 0.006, a + dx, y0 + dy - 0.03, y0 + dy + 0.03, z0 + 0.206, z1]);
    }
  }
  return { group: b.build() };
}

function spineRun(kit: Kit, box: Box): Built {
  const { m } = kit;
  const b = new Batch();
  const [x0, x1, y0, y1, z0] = box;
  // three bus bars on red insulators: two supply rails and the return
  const bars = [y0 + 0.022, y0 + 0.05, y0 + 0.078];
  for (const y of bars) b.box(m.copper, [x0 + 0.06, x1 - 0.02, y - 0.006, y + 0.006, z0 + 0.07, z0 + 0.17]);
  for (let i = 0; i < 6; i++) {
    const x = x0 + 0.12 + i * ((x1 - x0 - 0.22) / 5);
    b.box(m.red, [x - 0.012, x + 0.012, bars[0] - 0.012, bars[2] + 0.012, z0 + 0.03, z0 + 0.07]);
    b.box(m.steel, [x - 0.015, x + 0.015, y0, y1, z0, z0 + 0.03]);
    for (const y of bars) b.cyl(m.galv, 2, [x, y, z0 + 0.176], 0.007, 0.012, 6);
  }
  // the refrigerant manifold: a lagged supply and a bare return, with a tee to each bank
  const supply = y1 - 0.06;
  const ret = y1 - 0.022;
  b.pipe(m.rubber, [[x0 + 0.1, supply, z0 + 0.11], [x1, supply, z0 + 0.11]], 0.022, 14);
  b.pipe(m.copper, [[x0 + 0.1, ret, z0 + 0.09], [x1, ret, z0 + 0.09]], 0.013, 12);
  for (let i = 0; i < 4; i++) {
    const x = x0 + 0.3 + i * 0.27;
    b.cyl(m.brass, 2, [x, supply, z0 + 0.145], 0.014, 0.05, 6);
    b.cyl(m.brass, 2, [x + 0.06, ret, z0 + 0.115], 0.01, 0.04, 6);
  }
  b.cyl(m.rubber, 0, [x0 + 0.1, supply, z0 + 0.11], 0.025, 0.012, 14);
  // the lagging is in lengths, taped where two meet
  for (let x = x0 + 0.2; x < x1 - 0.05; x += 0.27) b.cyl(m.grey, 0, [x - 0.07, supply, z0 + 0.11], 0.0235, 0.02, 14);
  // the looms, on a ladder above: signal bundles laced every hand's breadth
  const ladder = z0 + 0.33;
  for (const y of [y0 + 0.012, y1 - 0.012]) b.box(m.galv, [x0 + 0.04, x1, y - 0.004, y + 0.004, ladder, ladder + 0.03]);
  for (let i = 0; i < 9; i++) {
    const x = x0 + 0.08 + i * ((x1 - x0 - 0.12) / 8);
    b.box(m.galv, [x - 0.006, x + 0.006, y0 + 0.012, y1 - 0.012, ladder, ladder + 0.006]);
  }
  const looms: [number, number, THREE.Material][] = [
    [y0 + 0.045, 0.02, m.grey], [y0 + 0.09, 0.024, m.blue], [y0 + 0.14, 0.02, m.grey], [y0 + 0.185, 0.016, m.white],
  ];
  // Each loom rests on the rungs and hangs a little between them; it is
  // laced to every rung and twice between, and numbered where it comes up
  // from the floor and again along the run.
  const rnd = seeded(1983);
  const rung = (i: number) => x0 + 0.08 + i * ((x1 - x0 - 0.12) / 8);
  looms.forEach(([y, r, mat], n) => {
    const rest = ladder + 0.006 + r;
    const cord = mat === m.white ? m.black : m.lace;
    // at the machine's left end the looms turn down toward the floor
    const pts: Vec3[] = [[x0 - 0.03, y, ladder - 0.2], [x0 - 0.02, y, ladder - 0.05], [x0 + 0.03, y, rest - 0.004]];
    for (let i = 0; i <= 8; i++) {
      const wander = 0.005 * (rnd() - 0.5);
      pts.push([rung(i), y + wander, rest]);
      if (i === 8) break;
      const sag = 0.007 + 0.009 * rnd();
      const mid = (rung(i) + rung(i + 1)) / 2;
      pts.push([mid, y + wander + 0.006 * (rnd() - 0.5), rest - sag]);
      for (const f of [0.33, 0.67]) lace(b, cord, 0, [rung(i) + f * (rung(i + 1) - rung(i)), y + wander, rest - sag * 0.8], r, 1);
    }
    pts.push([x1, y, rest - 0.004]);
    b.pipe(mat, pts, r, 10, 0.5);
    for (let i = 0; i <= 8; i++) {
      // round the loom and down round the rung
      lace(b, cord, 0, [rung(i), y, rest], r);
      b.box(cord, [rung(i) - 0.008, rung(i) + 0.008, y - 0.002, y + 0.002, ladder - 0.002, ladder + 0.008]);
    }
    const flag = (["w1", "w2", "w3", "w4"] as const)[n];
    marker(kit, b, 0, [rung(0) + 0.07 + 0.012 * n, y, rest - 0.008], r, flag);
    marker(kit, b, 0, [rung(5) + 0.05 + 0.02 * n, y, rest - 0.008], r, n % 2 ? flag : null);
  });
  // ribbons across to each processor's backplane
  const ribbon = new THREE.MeshStandardMaterial({ map: paintRibbon(), roughness: 0.7 });
  for (let i = 0; i < 5; i++) {
    const x = x0 + 0.26 + i * 0.26;
    b.box(ribbon, [x, x + 0.06, y0 - 0.02, y1 + 0.02, ladder + 0.052, ladder + 0.054]);
  }
  return { group: b.build() };
}

function cooling(kit: Kit, box: Box): Built {
  const { m } = kit;
  const b = new Batch();
  const [x0, x1, y0, y1, z0, z1] = box;
  // an open frame that everything hangs in
  for (const x of [x0, x1 - 0.012]) {
    for (const y of [y0, y1 - 0.012]) b.box(m.steel, [x, x + 0.012, y, y + 0.012, z0, z1]);
    b.box(m.steel, [x, x + 0.012, y0, y1, z1 - 0.012, z1]);
  }
  for (const y of [y0, y1 - 0.012]) b.box(m.steel, [x0, x1, y, y + 0.012, z1 - 0.012, z1]);
  b.box(m.zinc, [x0, x1, y0, y1, z0, z0 + 0.008]);
  // the exchanger: a pack of thin fins with copper tubes through it, return bends at each end
  const fy0 = y0 + 0.08;
  const fy1 = y0 + 0.74;
  const fz0 = z0 + 0.5;
  const fz1 = z1 - 0.02;
  const fx0 = x0 + 0.03;
  const fx1 = x1 - 0.02;
  const fins = Math.round((fy1 - fy0) / 0.0075);
  for (let i = 0; i <= fins; i++) {
    const y = fy0 + (i * (fy1 - fy0)) / fins;
    b.box(m.alu, [fx0, fx1, y - 0.0009, y + 0.0009, fz0, fz1]);
  }
  for (const y of [fy0 - 0.004, fy1 + 0.004]) b.box(m.galv, [fx0 - 0.004, fx1 + 0.004, y - 0.002, y + 0.002, fz0 - 0.01, fz1 + 0.01]);
  const rows = 5;
  for (let r = 0; r < rows; r++) {
    const z = fz0 + 0.04 + r * ((fz1 - fz0 - 0.08) / (rows - 1));
    for (const x of [fx0 + 0.035, fx1 - 0.035]) b.cyl(m.copper, 1, [x, (fy0 + fy1) / 2, z], 0.006, fy1 - fy0 + 0.03, 8);
    for (const y of [fy0 - 0.018, fy1 + 0.018]) {
      const bend = new THREE.TorusGeometry((fx1 - fx0 - 0.07) / 2, 0.006, 6, 12, Math.PI);
      bend.rotateZ(y < fy0 ? Math.PI : 0);
      bend.translate((fx0 + fx1) / 2, y, z);
      b.add(m.copper, bend);
    }
  }
  // the pack sits in a channel top and bottom, over a tray that catches what
  // condenses on it and a tube that takes it to the floor
  for (const z of [fz0 - 0.008, fz1 + 0.008]) b.box(m.galv, [fx0 - 0.006, fx1 + 0.006, fy0 - 0.008, fy1 + 0.008, z - 0.004, z + 0.004]);
  for (const y of [fy0 - 0.004, fy1 + 0.004]) for (const z of [fz0 + 0.03, fz1 - 0.03]) bolt(b, m.galv, 0, [fx1 + 0.004, y, z], 1, 0.005);
  b.box(m.galv, [fx0 - 0.012, fx1 + 0.012, fy0 - 0.03, fy1 + 0.03, fz0 - 0.04, fz0 - 0.037]);
  b.box(m.galv, [fx1 + 0.01, fx1 + 0.012, fy0 - 0.03, fy1 + 0.03, fz0 - 0.04, fz0 - 0.018]);
  b.box(m.galv, [fx0 - 0.012, fx0 - 0.01, fy0 - 0.03, fy1 + 0.03, fz0 - 0.04, fz0 - 0.018]);
  b.pipe(m.white, [[fx1 - 0.01, fy0 - 0.02, fz0 - 0.04], [fx1 - 0.01, fy0 - 0.03, fz0 - 0.12], [fx1 - 0.02, y0 + 0.03, z0 + 0.2], [fx1 - 0.02, y0 + 0.03, z0 + 0.01]], 0.006, 8);
  for (const y of [fy0 + 0.05, fy1 - 0.05]) {
    // the straps it hangs from
    b.box(m.steel, [fx0, fx1, y - 0.012, y + 0.012, fz1 + 0.012, z1 - 0.012]);
    bolt(b, m.galv, 0, [fx1, y, fz1 + 0.02], 1, 0.005);
  }
  // two blowers below it, a motor between them
  const bz = z0 + 0.24;
  const bx = (x0 + x1) / 2 + 0.01;
  const wide = x1 - x0 - 0.05;
  for (const y of [y0 + 0.2, y0 + 0.62]) {
    // the scroll: two pressed halves, seamed round the middle and flanged at each side
    b.cyl(m.galv, 0, [bx, y, bz], 0.17, wide, 32);
    b.cyl(m.galv, 0, [bx, y, bz], 0.1725, 0.014, 32);
    for (const x of [bx - wide / 2 + 0.003, bx + wide / 2 - 0.003]) b.cyl(m.galv, 0, [x, y, bz], 0.178, 0.006, 32);
    const face = bx + wide / 2;
    for (let i = 0; i < 8; i++) {
      const a = (i + 0.5) * (Math.PI / 4);
      bolt(b, m.galv, 0, [face, y + 0.15 * Math.cos(a), bz + 0.15 * Math.sin(a)], 1, 0.0055);
    }
    // the inlet: a rolled mouth, and the wheel's blades behind it
    b.cyl(m.black, 0, [x1 - 0.012, y, bz], 0.09, 0.006, 24);
    const mouth = new THREE.TorusGeometry(0.094, 0.009, 8, 32);
    mouth.rotateY(Math.PI / 2);
    mouth.translate(face + 0.002, y, bz);
    b.add(m.galv, mouth);
    for (let i = 0; i < 26; i++) {
      const blade = new THREE.BoxGeometry(0.008, 0.03, 0.0016);
      blade.rotateX(0.5);
      blade.translate(0, 0.068, 0);
      blade.rotateX((i / 26) * Math.PI * 2);
      blade.translate(face + 0.001, y, bz);
      b.add(m.alu, blade);
    }
    b.cyl(m.aluDark, 0, [face + 0.002, y, bz], 0.036, 0.012, 20);
    b.cyl(m.galv, 0, [face + 0.009, y, bz], 0.009, 0.006, 6);
    // the outlet, flanged where the duct to the cages bolts on, and the maker's plate
    b.box(m.galv, [x0 + 0.02, x1 - 0.015, y - 0.17, y - 0.02, bz + 0.1, bz + 0.2]);
    b.box(m.galv, [x0 + 0.012, x1 - 0.008, y - 0.178, y - 0.012, bz + 0.196, bz + 0.202]);
    for (const dy of [-0.16, -0.095, -0.03]) bolt(b, m.galv, 2, [x1 - 0.012, y + dy, bz + 0.202], 1, 0.004);
    b.labelX(kit.labels, labelUv("rating"), x1 - 0.015, y - 0.165, y - 0.08, bz + 0.158, bz + 0.191, 1);
    // its cradle
    for (const x of [x0 + 0.035, x1 - 0.03]) b.box(m.steel, [x - 0.005, x + 0.005, y - 0.12, y + 0.12, z0 + 0.008, bz - 0.115]);
  }
  // the motor: ribbed, a terminal box on top, its feed in flexible conduit
  const my = y0 + 0.41;
  b.cyl(m.aluDark, 1, [bx, my, bz], 0.06, 0.2, 20);
  for (let i = -2; i <= 2; i++) b.cyl(m.aluDark, 1, [bx, my + i * 0.012, bz], 0.066, 0.004, 20);
  b.box(m.cast, [bx - 0.03, bx + 0.03, my - 0.028, my + 0.028, bz + 0.052, bz + 0.086]);
  b.pipe(m.grey, [[bx - 0.03, my, bz + 0.07], [bx - 0.06, my, bz + 0.07], [x0 + 0.025, my, bz], [x0 + 0.025, my, z0 + 0.01]], 0.008, 8);
  b.box(m.steel, [bx - 0.045, bx + 0.045, my - 0.05, my + 0.05, z0 + 0.008, bz - 0.058]);
  // the refrigerant lines up from the floor: lagged supply, bare return, valves, a drier
  const ly = y1 - 0.1;
  b.pipe(m.rubber, [[x0 + 0.06, ly, z0 - 0.1], [x0 + 0.06, ly, z0 + 0.7], [x0 + 0.06, ly - 0.06, fz0 + 0.1], [x0 + 0.06, fy1 + 0.03, fz0 + 0.12]], 0.022, 12, 0.2);
  b.pipe(m.copper, [[x0 + 0.13, ly + 0.03, z0 - 0.1], [x0 + 0.13, ly + 0.03, z0 + 0.8], [x0 + 0.12, ly - 0.05, fz1 - 0.08], [x0 + 0.11, fy1 + 0.03, fz1 - 0.06]], 0.012, 10, 0.2);
  b.cyl(m.brass, 2, [x0 + 0.13, ly + 0.03, z0 + 0.5], 0.02, 0.05, 6);
  b.cyl(m.red, 0, [x0 + 0.155, ly + 0.03, z0 + 0.5], 0.022, 0.008, 16);
  b.cyl(m.brass, 2, [x0 + 0.06, ly, z0 + 0.42], 0.03, 0.05, 6);
  b.cyl(m.can, 2, [x0 + 0.11, y1 - 0.26, z0 + 0.36], 0.042, 0.3, 20);
  b.cyl(m.brass, 2, [x0 + 0.11, y1 - 0.26, z0 + 0.52], 0.012, 0.03, 6);
  // the lagging taped where its lengths meet, a tag wired to the valve, and
  // the bolts that hold the floor of the unit down
  for (const z of [z0 + 0.1, z0 + 0.28, z0 + 0.6]) b.cyl(m.grey, 2, [x0 + 0.06, ly, z], 0.0235, 0.02, 12);
  b.pipe(m.lace, [[x0 + 0.13, ly + 0.03, z0 + 0.48], [x0 + 0.15, ly + 0.01, z0 + 0.46], [x0 + 0.162, ly - 0.01, z0 + 0.455]], 0.001, 4);
  b.labelX(kit.labels, labelUv("refrigerant"), x0 + 0.162, ly - 0.085, ly - 0.01, z0 + 0.435, z0 + 0.456, 1);
  b.labelX(kit.labels, labelUv("refrigerant"), x0 + 0.162, ly - 0.085, ly - 0.01, z0 + 0.435, z0 + 0.456, -1);
  for (const x of [x0 + 0.02, x1 - 0.02]) for (const y of [y0 + 0.03, y1 - 0.03]) bolt(b, m.galv, 2, [x, y, z0 + 0.008], 1, 0.005);
  return { group: b.build() };
}

/** What stands behind the tower window's panel: a holder for each cluster
 *  lamp, the readout's body, and the board that drives them. */
function displayBack(kit: Kit, box: Box): Built {
  const { m } = kit;
  const b = new Batch();
  const [x0, x1, y0, y1, z0, z1] = box;
  const cx = (x0 + x1) / 2;
  const cz = (z0 + z1) / 2;
  for (const ex of [cx - 0.15, cx + 0.15]) {
    for (let r = 0; r < 4; r++) {
      for (let c = 0; c < 4; c++) {
        b.cyl(m.alu, 1, [ex + (c - 1.5) * 0.026, y0 + 0.012, cz + 0.042 + (1.5 - r) * 0.026], 0.0095, 0.022, 10);
      }
    }
  }
  b.box(m.aluDark, [cx - 0.1, cx + 0.1, y0 + 0.001, y0 + 0.024, cz - 0.1, cz - 0.0]);
  const y = y1 - 0.008;
  b.boardY(board(kit, "driver"), m.fr4, y, x0 + 0.01, x1 - 0.01, z0 + 0.008, z1 - 0.008, 1);
  for (const x of [x0 + 0.02, x1 - 0.02]) {
    for (const z of [z0 + 0.02, z1 - 0.02]) b.cyl(m.brass, 1, [x, (y0 + y) / 2, z], 0.0035, y - y0, 6);
  }
  return { group: b.build() };
}

/** Build the piece called `key`; null when the key is a node of the skins
 *  model instead. */
export function build(kit: Kit, key: string, box: Box): Built | null {
  const { m } = kit;
  switch (key) {
    case "frame":
      return frame(kit);
    case "drivers_front":
      return drivers(kit, box, -1);
    case "drivers_rear":
      return drivers(kit, box, 1);
    case "display_back":
      return displayBack(kit, box);
    case "main_processor":
      return mainProcessor(kit, box);
    case "symbolic_processor":
      return symbolicProcessor(kit, box);
    case "parallel_bank":
      return towerCage(kit, box, "slice", 24, 8, m.aluDark, m.aluDark, m.red, true);
    case "memory":
      return towerCage(kit, box, "dram", 20, 7, m.zinc, m.alu, m.blue, false);
    case "code_search":
      return codeSearch(kit, box);
    case "bubble_store":
      return bubbleStore(kit, box);
    case "disks_upper":
    case "disks_lower":
      return disks(kit, box);
    case "communications":
      return communications(kit, box);
    case "power":
      return power(kit, box);
    case "spine_run":
      return spineRun(kit, box);
    case "cooling":
      return cooling(kit, box);
    default:
      return null;
  }
}
