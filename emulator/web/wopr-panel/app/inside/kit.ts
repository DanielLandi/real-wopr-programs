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
      if (name !== "position" && name !== "normal" && name !== "uv") geo.deleteAttribute(name);
    }
    list.push(geo.index ? geo : indexed(geo));
    return this;
  }

  box(mat: THREE.Material, b: Box): this {
    const geo = new THREE.BoxGeometry(b[1] - b[0], b[3] - b[2], b[5] - b[4]);
    geo.translate((b[0] + b[1]) / 2, (b[2] + b[3]) / 2, (b[4] + b[5]) / 2);
    return this.add(mat, geo);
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
  quad(mat: THREE.Material, a: Vec3, b: Vec3, c: Vec3, d: Vec3): this {
    const geo = new THREE.BufferGeometry();
    geo.setAttribute("position", new THREE.Float32BufferAttribute([...a, ...b, ...c, ...d], 3));
    geo.setAttribute("uv", new THREE.Float32BufferAttribute([0, 0, 1, 0, 1, 1, 0, 1], 2));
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

export function boxGeometry(b: Box): THREE.BufferGeometry {
  const geo = new THREE.BoxGeometry(b[1] - b[0], b[3] - b[2], b[5] - b[4]);
  geo.translate((b[0] + b[1]) / 2, (b[2] + b[3]) / 2, (b[4] + b[5]) / 2);
  return geo;
}

/** A cage's cards: the same few solids at every card's place, and a share of
 *  the slide-out for each card. */
export class Deck {
  readonly meshes: THREE.InstancedMesh[] = [];
  private readonly matrix = new THREE.Matrix4();

  constructor(readonly at: readonly Vec3[], readonly share: readonly number[]) {}

  /** One solid of every card, in the card's own frame (its origin at `at`). */
  add(geo: THREE.BufferGeometry, mat: THREE.Material | THREE.Material[]): THREE.InstancedMesh {
    const mesh = new THREE.InstancedMesh(geo, mat, this.at.length);
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    mesh.frustumCulled = false;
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

export function makeMaterials() {
  const std = (color: THREE.ColorRepresentation, roughness: number, metalness = 0, more: THREE.MeshStandardMaterialParameters = {}) =>
    new THREE.MeshStandardMaterial({ color, roughness, metalness, ...more });
  return {
    // The cabinet's own finishes (the site repo's build_wopr.py, without the wear).
    paint: new THREE.MeshPhysicalMaterial({
      color: linear(0.085, 0.099, 0.1), roughness: 0.46, clearcoat: 0.25, clearcoatRoughness: 0.4,
    }),
    // the inside of a painted cover: primed, never finished
    primer: std(0x454a40, 0.85, 0, { side: THREE.BackSide }),
    plinth: std(linear(0.014, 0.015, 0.016), 0.55),
    shelf: std(linear(0.42, 0.42, 0.43), 0.58, 1),
    face: std(linear(0.4, 0.4, 0.41), 0.5, 0.15),
    label: std(linear(0.62, 0.62, 0.6), 0.45, 0.6),
    dark: std(linear(0.008, 0.008, 0.009), 0.5),
    window: std(linear(0.018, 0.018, 0.02), 0.45),
    chrome: std(linear(0.82, 0.82, 0.83), 0.2, 1),
    letter: std(linear(0.6, 0.61, 0.6), 0.55),
    // What the insides are made of.
    steel: std(0x53585c, 0.55, 0.35), // the frame: grey enamel on steel
    sheet: std(0x2a2d30, 0.6, 0.4), // floor pans and decks
    zinc: std(0xa8a184, 0.58, 0.75), // passivated plated steel: card cages
    alu: std(0xc4c8cc, 0.36, 1),
    aluDark: std(0x15171a, 0.45, 0.7), // black anodised
    cast: std(0x9a9da0, 0.62, 0.85), // cast aluminium
    galv: std(0xa9b0b4, 0.5, 0.9),
    copper: std(0xc46f3d, 0.3, 1),
    brass: std(0xb9984c, 0.35, 1),
    gold: std(0xd9b04f, 0.28, 1),
    platter: std(0x6a4a2c, 0.16, 0.85), // a disk's oxide coating
    black: std(0x0b0b0c, 0.5),
    rubber: std(0x0d0d0e, 0.92), // pipe insulation
    fr4: std(0x596138, 0.8), // a board's edge
    white: std(0xd9d6c8, 0.6),
    red: std(0x9a1f16, 0.55),
    blue: std(0x1e3f8f, 0.55),
    yellow: std(0xc79f1c, 0.55),
    orange: std(0xb5591a, 0.55),
    grey: std(0x7d8286, 0.7),
    olive: std(0x4a5144, 0.75), // wrinkle-finished military equipment
    winding: std(0xa86a24, 0.55, 0.3), // enamelled copper under varnish
    core: std(0x25272a, 0.5, 0.6), // transformer laminations
    can: std(0x24468c, 0.35, 0.5), // an electrolytic's sleeve
    glass: new THREE.MeshPhysicalMaterial({ color: 0x06171c, roughness: 0.12, metalness: 0, clearcoat: 1, clearcoatRoughness: 0.08 }),
    ledGreen: new THREE.MeshBasicMaterial({ color: linear(0.1, 1.6, 0.25) }),
    ledAmber: new THREE.MeshBasicMaterial({ color: linear(2.2, 0.8, 0.05) }),
    ledRed: new THREE.MeshBasicMaterial({ color: linear(2.0, 0.12, 0.06) }),
    ledOff: std(0x2a0b08, 0.4),
  };
}

/** A material for a painted board. */
export function boardMaterial(map: THREE.Texture, bump: THREE.Texture): THREE.MeshStandardMaterial {
  return new THREE.MeshStandardMaterial({ map, bumpMap: bump, bumpScale: 2.2, roughness: 0.5, metalness: 0.12 });
}

export { X_AXIS, Z_AXIS };
