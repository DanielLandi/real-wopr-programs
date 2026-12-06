// What the insides are built with: a way to gather many simple solids into
// one mesh a material, a cage's worth of cards that can slide out, and the
// materials (painted steel, plated steel, aluminium, copper, cable).
//
// Everything is built in the cabinet model's own metres: X along the machine,
// Y front to back, Z up. scene.ts stands the lot up in the scene.
//
// Browser only.

import * as THREE from "three";
import { mergeGeometries } from "three/examples/jsm/utils/BufferGeometryUtils.js";
import type { Box, Vec3 } from "./parts.ts";
import { worn } from "./wear.ts";

const X_AXIS = new THREE.Vector3(1, 0, 0);
const Z_AXIS = new THREE.Vector3(0, 0, 1);

/** Solids gathered by material, then built as one mesh for each. */
export class Batch {
  private lists = new Map<THREE.Material, THREE.BufferGeometry[]>();

  add(mat: THREE.Material, geo: THREE.BufferGeometry, matrix?: THREE.Matrix4): this {
    if (matrix) geo.applyMatrix4(matrix);
    const list = this.lists.get(mat) ?? [];
    if (!this.lists.has(mat)) this.lists.set(mat, list);
    for (const name of Object.keys(geo.attributes)) {
      if (name !== "position" && name !== "normal" && name !== "uv" && name !== "face") geo.deleteAttribute(name);
    }
    // only a box says how large its faces are (wear.ts finds its edges by it)
    if (!geo.getAttribute("face")) {
      geo.setAttribute("face", new THREE.BufferAttribute(new Float32Array(geo.attributes.position.count * 2), 2));
    }
    list.push(geo.index ? geo : indexed(geo));
    return this;
  }

  box(mat: THREE.Material, b: Box): this {
    return this.add(mat, boxGeometry(b));
  }

  /** A cylinder (or a cone, with `r2`) along an axis: 0 X, 1 Y, 2 Z. */
  cyl(mat: THREE.Material, axis: 0 | 1 | 2, c: Vec3, r: number, length: number, seg = 20, r2 = r): this {
    const geo = new THREE.CylinderGeometry(r2, r, length, seg); // along Y
    if (axis === 0) geo.rotateZ(-Math.PI / 2);
    if (axis === 2) geo.rotateX(Math.PI / 2);
    geo.translate(c[0], c[1], c[2]);
    return this.add(mat, geo);
  }

  /** A round pipe or cable through the points. */
  pipe(mat: THREE.Material, points: readonly Vec3[], r: number, seg = 10, tension = 0.25): this {
    const curve = new THREE.CatmullRomCurve3(points.map((p) => new THREE.Vector3(...p)), false, "catmullrom", tension);
    return this.add(mat, new THREE.TubeGeometry(curve, Math.max(8, points.length * 8), r, seg, false));
  }

  /** A flat four-cornered face with the whole of a texture on it: corners in
   *  the order bottom-left, bottom-right, top-right, top-left as seen from
   *  the side it faces. */
  quad(mat: THREE.Material, a: Vec3, b: Vec3, c: Vec3, d: Vec3, uv: readonly [number, number, number, number] = [0, 0, 1, 1]): this {
    const geo = new THREE.BufferGeometry();
    geo.setAttribute("position", new THREE.Float32BufferAttribute([...a, ...b, ...c, ...d], 3));
    geo.setAttribute("uv", new THREE.Float32BufferAttribute([uv[0], uv[1], uv[2], uv[1], uv[2], uv[3], uv[0], uv[3]], 2));
    geo.setIndex([0, 1, 2, 0, 2, 3]);
    geo.computeVertexNormals();
    return this.add(mat, geo);
  }

  /** A thin board standing across X (its faces look along X), a texture on
   *  both faces with its bottom edge down. */
  boardX(face: THREE.Material, edge: THREE.Material, x: number, y0: number, y1: number, z0: number, z1: number, t = 0.0016): this {
    this.box(edge, [x - t / 2, x + t / 2, y0, y1, z0, z1]);
    const e = t / 2 + 0.0002;
    this.quad(face, [x - e, y1, z0], [x - e, y0, z0], [x - e, y0, z1], [x - e, y1, z1]);
    this.quad(face, [x + e, y0, z0], [x + e, y1, z0], [x + e, y1, z1], [x + e, y0, z1]);
    return this;
  }

  /** A thin board standing across Y. `out` is the side its components are
   *  on: -1 the machine's front, +1 its back; the other side is bare. */
  boardY(face: THREE.Material, edge: THREE.Material, y: number, x0: number, x1: number, z0: number, z1: number, out: -1 | 1, t = 0.0016): this {
    this.box(edge, [x0, x1, y - t / 2, y + t / 2, z0, z1]);
    const e = y + out * (t / 2 + 0.0002);
    if (out < 0) this.quad(face, [x0, e, z0], [x1, e, z0], [x1, e, z1], [x0, e, z1]);
    else this.quad(face, [x1, e, z0], [x0, e, z0], [x0, e, z1], [x1, e, z1]);
    return this;
  }

  /** A sticker, tag or stencil on a face across Y. `out` is the way the face
   *  looks: -1 to the machine's front, +1 to its back. */
  labelY(mat: THREE.Material, uv: readonly [number, number, number, number], y: number, x0: number, x1: number, z0: number, z1: number, out: -1 | 1): this {
    const e = y + out * 0.0006;
    if (out < 0) return this.quad(mat, [x0, e, z0], [x1, e, z0], [x1, e, z1], [x0, e, z1], uv);
    return this.quad(mat, [x1, e, z0], [x0, e, z0], [x0, e, z1], [x1, e, z1], uv);
  }

  /** The same on a face across X: -1 looks to the machine's left end. */
  labelX(mat: THREE.Material, uv: readonly [number, number, number, number], x: number, y0: number, y1: number, z0: number, z1: number, out: -1 | 1): this {
    const e = x + out * 0.0006;
    if (out < 0) return this.quad(mat, [e, y1, z0], [e, y0, z0], [e, y0, z1], [e, y1, z1], uv);
    return this.quad(mat, [e, y0, z0], [e, y1, z0], [e, y1, z1], [e, y0, z1], uv);
  }

  /** A screw head on a face across Y or X (axis 1 or 0), at `c`. */
  screw(mat: THREE.Material, axis: 0 | 1, c: Vec3, r = 0.0045): this {
    return this.cyl(mat, axis, c, r, 0.003, 8);
  }

  build(): THREE.Group {
    const group = new THREE.Group();
    for (const [mat, list] of this.lists) {
      const merged = mergeGeometries(list, false);
      for (const g of list) g.dispose();
      if (!merged) continue;
      const mesh = new THREE.Mesh(merged, mat);
      mesh.castShadow = true;
      mesh.receiveShadow = true;
      group.add(mesh);
    }
    this.lists.clear();
    return group;
  }
}

function indexed(geo: THREE.BufferGeometry): THREE.BufferGeometry {
  const n = geo.attributes.position.count;
  geo.setIndex(Array.from({ length: n }, (_, i) => i));
  return geo;
}

/** The solid of one card standing across X: `t` thick, from the origin `dy`
 *  deep and `dz` tall. Its two faces are the first material and carry a
 *  texture, bottom edge down; its edges are the second. */
export function cardGeometry(t: number, dy: number, dz: number): THREE.BufferGeometry {
  const h = t / 2;
  const P: number[] = [];
  const U: number[] = [];
  const N: number[] = [];
  const I: number[] = [];
  const face = (pts: number[][], uv: number[][], n: number[]) => {
    const at = P.length / 3;
    for (let k = 0; k < 4; k++) {
      P.push(...pts[k]);
      U.push(...uv[k]);
      N.push(...n);
    }
    I.push(at, at + 1, at + 2, at, at + 2, at + 3);
  };
  const full = [[0, 0], [1, 0], [1, 1], [0, 1]];
  // seen from the left end of the machine, and from the right
  face([[-h, dy, 0], [-h, 0, 0], [-h, 0, dz], [-h, dy, dz]], full, [-1, 0, 0]);
  face([[h, 0, 0], [h, dy, 0], [h, dy, dz], [h, 0, dz]], full, [1, 0, 0]);
  const flat = [[0, 0], [0, 0], [0, 0], [0, 0]];
  face([[-h, 0, dz], [h, 0, dz], [h, dy, dz], [-h, dy, dz]], flat, [0, 0, 1]);
  face([[-h, dy, 0], [h, dy, 0], [h, 0, 0], [-h, 0, 0]], flat, [0, 0, -1]);
  face([[-h, 0, 0], [h, 0, 0], [h, 0, dz], [-h, 0, dz]], flat, [0, -1, 0]);
  face([[h, dy, 0], [-h, dy, 0], [-h, dy, dz], [h, dy, dz]], flat, [0, 1, 0]);
  const geo = new THREE.BufferGeometry();
  geo.setAttribute("position", new THREE.Float32BufferAttribute(P, 3));
  geo.setAttribute("uv", new THREE.Float32BufferAttribute(U, 2));
  geo.setAttribute("normal", new THREE.Float32BufferAttribute(N, 3));
  geo.setIndex(I);
  geo.addGroup(0, 12, 0);
  geo.addGroup(12, 24, 1);
  return geo;
}

/** A box, each of its faces knowing its own size in metres (`face`), so that
 *  a worn material can tell how near an edge it is. */
export function boxGeometry(b: Box): THREE.BufferGeometry {
  const [w, h, d] = [b[1] - b[0], b[3] - b[2], b[5] - b[4]];
  const geo = new THREE.BoxGeometry(w, h, d);
  geo.translate((b[0] + b[1]) / 2, (b[2] + b[3]) / 2, (b[4] + b[5]) / 2);
  // BoxGeometry's faces, four vertices each: +X, -X (depth by height), +Y, -Y (width by depth), +Z, -Z (width by height)
  const sizes = [[d, h], [d, h], [w, d], [w, d], [w, h], [w, h]];
  const face = new Float32Array(24 * 2);
  for (let f = 0; f < 6; f++) for (let v = 0; v < 4; v++) face.set(sizes[f], (f * 4 + v) * 2);
  geo.setAttribute("face", new THREE.BufferAttribute(face, 2));
  return geo;
}

/** A cage's cards: the same few solids at every card's place, and a share of
 *  the slide-out for each card. */
export class Deck {
  readonly meshes: THREE.InstancedMesh[] = [];
  private readonly matrix = new THREE.Matrix4();

  constructor(readonly at: readonly Vec3[], readonly share: readonly number[]) {}

  /** One solid of every card, in the card's own frame (its origin at `at`).
   *  `vary` makes no two cards quite the same shade: boards of one type came
   *  from different lots, and some have been in the machine longer. */
  add(geo: THREE.BufferGeometry, mat: THREE.Material | THREE.Material[], vary = 0): THREE.InstancedMesh {
    const mesh = new THREE.InstancedMesh(geo, mat, this.at.length);
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    mesh.frustumCulled = false;
    if (vary > 0) {
      const shade = new THREE.Color();
      for (let i = 0; i < this.at.length; i++) {
        // a fixed scatter by the card's place, the same on every visit
        const a = Math.sin(i * 12.9898 + this.at.length * 4.1) * 43758.5453;
        const b = Math.sin(i * 78.233 + 1.7) * 12543.31;
        const v = 1 - vary + 2 * vary * (a - Math.floor(a));
        const warm = (b - Math.floor(b) - 0.5) * vary * 0.6;
        mesh.setColorAt(i, shade.setRGB(v + warm, v, v - warm));
      }
      if (mesh.instanceColor) mesh.instanceColor.needsUpdate = true;
    }
    this.meshes.push(mesh);
    return mesh;
  }

  /** Slide the cards `k` of the way out along `by`. */
  place(by: Vec3, k: number): void {
    for (let i = 0; i < this.at.length; i++) {
      const s = k * this.share[i];
      this.matrix.makeTranslation(this.at[i][0] + by[0] * s, this.at[i][1] + by[1] * s, this.at[i][2] + by[2] * s);
      for (const mesh of this.meshes) mesh.setMatrixAt(i, this.matrix);
    }
    for (const mesh of this.meshes) {
      mesh.instanceMatrix.needsUpdate = true;
      mesh.boundingSphere = null; // found again when something is picked
      mesh.boundingBox = null;
    }
  }
}

export type Materials = ReturnType<typeof makeMaterials>;

function linear(r: number, g: number, b: number): THREE.Color {
  return new THREE.Color().setRGB(r, g, b);
}

export function makeMaterials(wear: THREE.Texture) {
  const std = (color: THREE.ColorRepresentation, roughness: number, metalness = 0, more: THREE.MeshStandardMaterialParameters = {}) =>
    new THREE.MeshStandardMaterial({ color, roughness, metalness, ...more });
  const BARE = 0x9a9c9e; // steel or aluminium where its finish has gone
  return {
    // The cabinet's own finishes (the site repo's build_wopr.py), with the
    // light wear of a few years in service: wear.ts.
    paint: worn(
      new THREE.MeshPhysicalMaterial({ color: linear(0.085, 0.099, 0.1), roughness: 0.46, clearcoat: 0.25, clearcoatRoughness: 0.4 }),
      wear, { curved: true, cover: 0.2, mottle: 0.035, grain: 0.05, smudge: 0.12, dust: 0.1, chip: 0, under: 0x8d8a7e, underMetal: 0.35 },
    ),
    // the inside of a painted cover: primed, never finished
    primer: worn(std(0x454a40, 0.85, 0, { side: THREE.BackSide }), wear, { curved: true, mottle: 0.16, grain: 0.04, smudge: 0.3 }),
    plinth: worn(std(linear(0.014, 0.015, 0.016), 0.55), wear, {
      curved: true, mottle: 0.1, smudge: 0.35, dust: 0.15, chip: 0.12, under: 0x4a4c4e, underMetal: 0.6,
    }),
    // trays: brushed along the machine, scratched front to back where the cages slide on
    shelf: worn(std(linear(0.42, 0.42, 0.43), 0.58, 1), wear, {
      curved: true, mottle: 0.07, smudge: 0.3, streak: 0.5, along: 0, dust: 0.16, slide: 0.7, slideAlong: 1, under: 0xd4d6d8,
    }),
    face: std(linear(0.4, 0.4, 0.41), 0.5, 0.15),
    label: std(linear(0.62, 0.62, 0.6), 0.45, 0.6),
    dark: std(linear(0.008, 0.008, 0.009), 0.5),
    window: std(linear(0.018, 0.018, 0.02), 0.45),
    chrome: std(linear(0.82, 0.82, 0.83), 0.2, 1),
    // handles and guards inside: plated, and handled
    plated: worn(std(linear(0.7, 0.7, 0.71), 0.34, 1), wear, { mottle: 0.06, smudge: 0.5 }),
    letter: std(linear(0.6, 0.61, 0.6), 0.55),
    // What the insides are made of.
    // the frame: grey enamel on steel, knocked bare along its edges
    steel: worn(std(0x53585c, 0.55, 0.35), wear, {
      mottle: 0.1, grain: 0.05, smudge: 0.5, dust: 0.45, chip: 0.85, under: BARE, edge: 0.0035, touchUp: 1, slide: 0.45, slideAlong: 1,
    }),
    // a weld bead, ground back a little and never painted properly
    weld: worn(std(0x34312e, 0.55, 0.75), wear, { mottle: 0.35, grain: 0.3, tarnish: 0.3 }),
    // floor pans and decks
    sheet: worn(std(0x2a2d30, 0.6, 0.4), wear, {
      mottle: 0.16, grain: 0.04, smudge: 0.7, dust: 0.6, chip: 0.6, under: BARE, edge: 0.003, slide: 0.8, slideAlong: 1, touchUp: 0.6,
    }),
    // passivated plated steel: card cages
    zinc: worn(std(0xa8a184, 0.58, 0.75), wear, { mottle: 0.1, smudge: 0.4, dust: 0.2, streak: 0.25, along: 0, chip: 0.35, under: 0xc9c7bd, edge: 0.002 }),
    alu: worn(std(0xc4c8cc, 0.36, 1), wear, { mottle: 0.05, smudge: 0.3, streak: 0.6, along: 0, dust: 0.12 }),
    // black anodised: silver where the anodising has worn through
    aluDark: worn(std(0x15171a, 0.45, 0.7), wear, { mottle: 0.12, smudge: 0.6, dust: 0.3, chip: 0.7, under: 0xb9bcc0, edge: 0.0025 }),
    cast: worn(std(0x9a9da0, 0.62, 0.85), wear, { mottle: 0.14, grain: 0.22, smudge: 0.5, dust: 0.3 }), // cast aluminium
    galv: worn(std(0xa9b0b4, 0.5, 0.9), wear, { mottle: 0.2, grain: 0.12, smudge: 0.4, dust: 0.3, tarnish: 0.12 }),
    lace: std(0xa39a7e, 0.85), // waxed lacing cord
    copper: worn(std(0xc46f3d, 0.3, 1), wear, { mottle: 0.14, smudge: 0.5, tarnish: 0.75 }),
    brass: worn(std(0xb9984c, 0.35, 1), wear, { mottle: 0.1, smudge: 0.6, tarnish: 0.45 }),
    gold: std(0xd9b04f, 0.28, 1),
    platter: std(0x6a4a2c, 0.16, 0.85), // a disk's oxide coating, sealed in
    black: worn(std(0x0b0b0c, 0.5), wear, { mottle: 0.2, smudge: 0.7, dust: 0.4 }),
    rubber: worn(std(0x0d0d0e, 0.92), wear, { mottle: 0.25, dust: 0.5 }), // pipe insulation
    fr4: std(0x596138, 0.8), // a board's edge
    white: worn(std(0xd9d6c8, 0.6), wear, { mottle: 0.08, smudge: 0.4, dust: 0.3 }),
    red: worn(std(0x9a1f16, 0.55), wear, { mottle: 0.1, smudge: 0.4, dust: 0.3 }),
    blue: worn(std(0x1e3f8f, 0.55), wear, { mottle: 0.1, smudge: 0.4, dust: 0.3 }),
    yellow: worn(std(0xc79f1c, 0.55), wear, { mottle: 0.1, smudge: 0.4, dust: 0.3 }),
    orange: worn(std(0xb5591a, 0.55), wear, { mottle: 0.1, smudge: 0.4, dust: 0.3 }),
    grey: worn(std(0x7d8286, 0.7), wear, { mottle: 0.1, smudge: 0.4, dust: 0.3 }),
    // wrinkle-finished military equipment, rubbed through at its corners
    olive: worn(std(0x4a5144, 0.75), wear, { mottle: 0.1, grain: 0.45, dust: 0.3, chip: 0.6, under: 0xa9acae, edge: 0.003 }),
    winding: worn(std(0xa86a24, 0.55, 0.3), wear, { mottle: 0.18, streak: 0.8, along: 0 }), // enamelled copper under varnish
    core: worn(std(0x25272a, 0.5, 0.6), wear, { mottle: 0.12, streak: 0.9, along: 0, dust: 0.3 }), // transformer laminations
    can: worn(std(0x24468c, 0.35, 0.5), wear, { mottle: 0.08, smudge: 0.6, dust: 0.3 }), // an electrolytic's sleeve
    glass: new THREE.MeshPhysicalMaterial({ color: 0x06171c, roughness: 0.12, metalness: 0, clearcoat: 1, clearcoatRoughness: 0.08 }),
    ledGreen: new THREE.MeshBasicMaterial({ color: linear(0.1, 1.6, 0.25) }),
    ledAmber: new THREE.MeshBasicMaterial({ color: linear(2.2, 0.8, 0.05) }),
    ledRed: new THREE.MeshBasicMaterial({ color: linear(2.0, 0.12, 0.06) }),
    ledOff: std(0x2a0b08, 0.4),
  };
}

/** The material the sheet of stickers and stencils is on: only the printed
 *  parts are drawn, and they sit just proud of the face they are stuck to. */
export function labelMaterial(map: THREE.Texture): THREE.MeshStandardMaterial {
  return new THREE.MeshStandardMaterial({
    map, alphaTest: 0.35, roughness: 0.62, metalness: 0, polygonOffset: true, polygonOffsetFactor: -3, polygonOffsetUnits: -3,
  });
}

/** A material for a painted board. */
export function boardMaterial(map: THREE.Texture, bump: THREE.Texture): THREE.MeshStandardMaterial {
  return new THREE.MeshStandardMaterial({ map, bumpMap: bump, bumpScale: 2.2, roughness: 0.5, metalness: 0.12 });
}

export { X_AXIS, Z_AXIS };
