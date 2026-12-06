// A few years in a clean machine room, put onto the materials: paint that is
// not one flat colour, sheet metal that is not perfectly flat, bare metal
// along the edges a hand or a tool has caught, a little dust on whatever
// faces up, copper that has gone dull. Light, not grimy.
//
// One small tiling texture of noise is made when the page loads (nothing is
// downloaded, and a fixed seed makes it the same on every visit). Every worn
// material reads it through its own few lines of shader, laid over the
// surface from three sides, so no part needs a texture of its own or texture
// coordinates to carry one.
//
// Browser only.

import * as THREE from "three";
import { seeded } from "./boards.ts";

export interface Wear {
  /** Unevenness of colour, about 0.05 to 0.2. */
  mottle?: number;
  /** Unevenness of the surface itself: orange peel on paint, a cast or wrinkle finish. */
  grain?: number;
  /** Unevenness of gloss: wipe marks, fingers. */
  smudge?: number;
  /** Dust on what faces up. */
  dust?: number;
  /** How readily the finish has gone at edges and in scratches, 0 to 1. */
  chip?: number;
  /** What shows where it has gone, and how metallic that is. */
  under?: THREE.ColorRepresentation;
  underMetal?: number;
  /** How far in from an edge the finish can be gone, metres. */
  edge?: number;
  /** Brushing or rolling marks, and the axis they run along (0 X, 1 Y, 2 Z). */
  streak?: number;
  along?: 0 | 1 | 2;
  /** Tarnish: dulled, browned patches. */
  tarnish?: number;
  /** A rounded cover from the skins model: its edges are where it curves, and
   *  where it is in the machine comes from its own `wearP` and `wearN`. */
  curved?: boolean;
  /** One of the cabinet's painted covers, and how hard its years have been on
   *  it, 0 to 1: paint rubbed pale on a rounded edge here and there (never the
   *  length of a rim), scuffed low down where feet and trolleys reach, lightly
   *  scratched in places where a cover slides off its neighbour, polished
   *  where hands rest on the top edges, and never one even sheen across a
   *  large face. Chips are `chip`'s business, at the corners first. Needs
   *  `curved`. */
  cover?: number;
  /** Scratches that run one way, where things are slid in and out: how many
   *  (0 to 1), and the axis they run along (`along`, if not given). */
  slide?: number;
  slideAlong?: 0 | 1 | 2;
  /** Patches painted over by hand later, in a shade that does not quite match. */
  touchUp?: number;
}

const SIZE = 256;

/** Add one octave of smooth noise that tiles, `n` cells across. */
function octave(out: Float32Array, n: number, weight: number, rnd: () => number): void {
  const g = new Float32Array(n * n);
  for (let i = 0; i < g.length; i++) g[i] = rnd();
  const s = (t: number) => t * t * (3 - 2 * t);
  for (let y = 0; y < SIZE; y++) {
    const fy = (y * n) / SIZE;
    const y0 = Math.floor(fy) % n;
    const y1 = (y0 + 1) % n;
    const ty = s(fy - Math.floor(fy));
    for (let x = 0; x < SIZE; x++) {
      const fx = (x * n) / SIZE;
      const x0 = Math.floor(fx) % n;
      const x1 = (x0 + 1) % n;
      const tx = s(fx - Math.floor(fx));
      const a = g[y0 * n + x0] + (g[y0 * n + x1] - g[y0 * n + x0]) * tx;
      const b = g[y1 * n + x0] + (g[y1 * n + x1] - g[y1 * n + x0]) * tx;
      out[y * SIZE + x] += weight * (a + (b - a) * ty);
    }
  }
}

function layered(cells: readonly number[], weights: readonly number[], rnd: () => number): Float32Array {
  const out = new Float32Array(SIZE * SIZE);
  cells.forEach((n, i) => octave(out, n, weights[i], rnd));
  let lo = Infinity;
  let hi = -Infinity;
  for (const v of out) {
    lo = Math.min(lo, v);
    hi = Math.max(hi, v);
  }
  for (let i = 0; i < out.length; i++) out[i] = (out[i] - lo) / (hi - lo);
  return out;
}

/** The noise every worn material reads. Red: slow clouds. Green: fine grain.
 *  Blue: scratches, a few long and most short. Alpha: blotches. */
export function makeWearMap(anisotropy: number): THREE.DataTexture {
  const rnd = seeded(1983);
  const clouds = layered([3, 6, 12, 24], [1, 0.55, 0.3, 0.16], rnd);
  const grain = layered([48, 96, 128], [0.5, 0.35, 0.3], rnd);
  const blotch = layered([7, 14, 28, 56], [1, 0.7, 0.45, 0.25], rnd);
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = SIZE;
  const g = canvas.getContext("2d");
  if (!g) throw new Error("no 2d canvas");
  g.fillStyle = "#000";
  g.fillRect(0, 0, SIZE, SIZE);
  g.lineCap = "round";
  for (let i = 0; i < 90; i++) {
    const long = rnd() < 0.18;
    const x = rnd() * SIZE;
    const y = rnd() * SIZE;
    const angle = (rnd() - 0.5) * (long ? 0.5 : 2.6);
    const length = long ? 60 + rnd() * 120 : 4 + rnd() * 26;
    const bow = (rnd() - 0.5) * length * 0.2;
    const dx = Math.cos(angle) * length;
    const dy = Math.sin(angle) * length;
    g.strokeStyle = `rgba(255,255,255,${(0.35 + rnd() * 0.65).toFixed(2)})`;
    g.lineWidth = 0.5 + rnd() * (long ? 0.5 : 0.9);
    // drawn nine times over, so a scratch that leaves one side comes back in at the other
    for (const ox of [-SIZE, 0, SIZE]) {
      for (const oy of [-SIZE, 0, SIZE]) {
        g.beginPath();
        g.moveTo(x + ox, y + oy);
        g.quadraticCurveTo(x + ox + dx / 2 - (dy / length) * bow, y + oy + dy / 2 + (dx / length) * bow, x + ox + dx, y + oy + dy);
        g.stroke();
      }
    }
  }
  const scratched = g.getImageData(0, 0, SIZE, SIZE).data;
  const data = new Uint8Array(SIZE * SIZE * 4);
  for (let i = 0; i < SIZE * SIZE; i++) {
    data[i * 4] = Math.round(255 * clouds[i]);
    data[i * 4 + 1] = Math.round(255 * grain[i]);
    data[i * 4 + 2] = scratched[i * 4];
    data[i * 4 + 3] = Math.round(255 * blotch[i]);
  }
  const map = new THREE.DataTexture(data, SIZE, SIZE, THREE.RGBAFormat);
  map.wrapS = map.wrapT = THREE.RepeatWrapping;
  map.magFilter = THREE.LinearFilter;
  map.minFilter = THREE.LinearMipmapLinearFilter;
  map.generateMipmaps = true;
  map.anisotropy = Math.min(4, anisotropy);
  map.needsUpdate = true;
  return map;
}

const VERTEX_HEAD = /* glsl */ `
varying vec3 vWearP;
varying vec3 vWearN;
varying vec2 vWearUv;
varying vec2 vWearFace;
attribute vec2 face;
#ifdef WEAR_OWN
attribute vec3 wearP;
attribute vec3 wearN;
#endif
`;

const VERTEX_BODY = /* glsl */ `
#ifdef WEAR_OWN
  vWearP = wearP;
  vWearN = wearN;
#else
  vWearP = position;
  vWearN = normal;
#endif
#ifdef USE_INSTANCING
  // every card of a cage is the same solid: move the pattern along for each
  vWearP += float(gl_InstanceID) * vec3(0.173, 0.091, 0.057);
#endif
  vWearUv = uv;
  vWearFace = face;
`;

const FRAGMENT_HEAD = /* glsl */ `
uniform sampler2D uWear;
uniform vec4 uWearA; // mottle, grain, smudge, dust
uniform vec4 uWearB; // chip, edge width, streak, tarnish
uniform vec4 uWearUnder; // what is under the finish, and its metalness
uniform vec3 uWearAlong;
uniform vec3 uWearC; // cover, slide, touch-up
uniform vec3 uWearSlide;
varying vec3 vWearP;
varying vec3 vWearN;
varying vec2 vWearUv;
varying vec2 vWearFace;
vec4 wearAt(vec3 p, vec3 w) {
  return texture2D(uWear, p.yz) * w.x + texture2D(uWear, p.zx) * w.y + texture2D(uWear, p.xy) * w.z;
}
`;

const FRAGMENT_COLOUR = /* glsl */ `
  vec3 wearN = normalize(vWearN);
  vec3 wearW = pow(abs(wearN), vec3(6.0));
  wearW /= wearW.x + wearW.y + wearW.z;
  vec4 wearLo = wearAt(vWearP * 1.31, wearW);
  vec4 wearHi = wearAt(vWearP * 6.7 + 0.37, wearW);
  diffuseColor.rgb *= 1.0 + uWearA.x * (2.0 * (wearLo.r - 0.5) + 0.7 * (wearHi.r - 0.5));
  float wearStreak = 0.0;
  if (uWearB.z > 0.0) {
    wearStreak = wearAt(vWearP * mix(vec3(55.0), vec3(1.7), uWearAlong), wearW).g - 0.5;
    diffuseColor.rgb *= 1.0 + uWearB.z * 0.7 * wearStreak;
  }
  // painted over by hand, later: a patch with a brushed edge, a shade off and glossier
  float wearTouch = 0.0;
  if (uWearC.z > 0.0) {
    vec4 wearPatch = wearAt(vWearP * 0.83 + 0.61, wearW);
    wearTouch = uWearC.z * smoothstep(0.66, 0.69, wearPatch.a + 0.05 * (wearHi.g - 0.5));
    diffuseColor.rgb = mix(diffuseColor.rgb, diffuseColor.rgb * vec3(1.22, 1.2, 1.12) + 0.006, wearTouch);
  }
  float wearTarnish = uWearB.w * smoothstep(0.3, 0.72, 0.65 * wearLo.a + 0.35 * wearHi.r);
  diffuseColor.rgb = mix(diffuseColor.rgb, diffuseColor.rgb * vec3(0.46, 0.34, 0.32), wearTarnish);
  float wearScuff = smoothstep(0.3, 0.9, wearLo.b) * smoothstep(0.35, 0.6, wearLo.a);
  // where something has rubbed a finish that can chip, it is left a little paler
  diffuseColor.rgb += 0.03 * uWearB.x * wearScuff;
  float wearEdge = 0.0;
  float wearRub = 0.0;
  float wearHand = 0.0;
  float wearKick = 0.0;
  float wearSheen = 0.0;
  float wearCorner = 0.0;
#ifdef WEAR_OWN
  float wearCurve = length(fwidth(wearN)) / max(length(fwidth(vWearP)), 1e-6);
  wearEdge = smoothstep(5.0, 26.0, wearCurve);
  if (uWearC.x > 0.0) {
    vec4 wearMid = wearAt(vWearP * 3.1 + 0.11, wearW);
    vec4 wearWide = wearAt(vWearP * 0.47 + 0.23, wearW);
    float wearSide = 1.0 - smoothstep(0.35, 0.8, abs(wearN.z));
    // never one colour or one sheen across a large face: lots of paint, years of cloths
    wearSheen = uWearC.x * ((wearWide.a - 0.5) + 0.5 * (wearAt(vWearP * vec3(0.9, 0.9, 7.0), wearW).r - 0.5));
    diffuseColor.rgb *= 1.0 + 0.3 * uWearC.x * (wearWide.r - 0.5);
    // rubbed pale on a rounded edge, in the few places a hand or a sleeve
    // keeps finding: patches a hand or two long with soft, uneven ends, and
    // the rest of the rim as painted
    float wearWhere = smoothstep(0.55, 0.75, wearWide.a + 0.16 * (wearMid.r - 0.5));
    wearRub = uWearC.x * smoothstep(3.5, 13.0, wearCurve) * wearWhere * (0.65 + 0.45 * wearMid.a);
    diffuseColor.rgb = mix(diffuseColor.rgb, diffuseColor.rgb * 1.6 + 0.03, 0.85 * wearRub);
    // chipped through at the corners and here and there on the edges
    wearCorner = smoothstep(0.62, 0.7, smoothstep(6.0, 20.0, wearCurve) * (0.15 + 1.05 * wearMid.r) + 0.25 * (wearHi.a - 0.5));
    // scuffed low down: a rubber mark here and there, and a few light scrapes
    // (no band along the bottom: both keep to their own few patches)
    float wearLow = wearSide * (1.0 - smoothstep(0.13, 0.3, vWearP.z)) * step(0.095, vWearP.z);
    vec4 wearAlongFloor = wearAt(vWearP * vec3(2.3, 2.3, 9.0) + 0.3, wearW);
    wearKick = uWearC.x * wearLow * smoothstep(0.66, 0.76, wearAlongFloor.a + 0.25 * (wearWide.r - 0.5)) * smoothstep(0.4, 0.62, wearLo.r);
    diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.012, 0.012, 0.013), 0.45 * wearKick);
    float wearScrape = uWearC.x * wearLow * smoothstep(0.25, 0.8, wearMid.b) * smoothstep(0.5, 0.68, wearWide.a);
    // scratched up and down where a cover slides off the one below it
    // (the lids' lower rims, short of the tower; and the line where the hood,
    // the spine and the skirts meet the base, short of the right-hand end cap)
    float wearSeam = max(
      smoothstep(0.945, 0.96, vWearP.z) * (1.0 - smoothstep(0.975, 1.03, vWearP.z)) * step(vWearP.x, 1.655),
      smoothstep(0.64, 0.68, vWearP.z) * (1.0 - smoothstep(0.71, 0.76, vWearP.z)) * step(vWearP.x, 2.41)
    ) * wearSide;
    vec4 wearUpDown = wearAt(vWearP * vec3(13.0, 13.0, 2.6) + 0.7, wearW);
    float wearSlid = 0.7 * uWearC.x * wearSeam * smoothstep(0.61, 0.7, 0.45 * wearUpDown.g + 0.55 * wearUpDown.a) * smoothstep(0.5, 0.66, wearWide.r + 0.3 * (wearWide.g - 0.5));
    diffuseColor.rgb = mix(diffuseColor.rgb, diffuseColor.rgb * 1.7 + 0.035, 0.65 * max(wearSlid, wearScrape));
    wearRub = max(wearRub, 0.6 * max(wearSlid, wearScrape));
    // polished and darkened where hands rest: the top edges, front and back
    wearHand = uWearC.x * smoothstep(0.2, 0.55, wearN.z) * smoothstep(0.2, 0.55, abs(wearN.y)) * step(0.9, vWearP.z)
      * smoothstep(0.38, 0.6, wearWide.g + 0.6 * (wearLo.r - 0.5));
    diffuseColor.rgb *= 1.0 - 0.22 * wearHand;
  }
#else
  if (vWearFace.x > 0.0) {
    vec2 wearIn = min(vWearUv, 1.0 - vWearUv) * vWearFace;
    wearEdge = 1.0 - smoothstep(0.0, uWearB.y, min(wearIn.x, wearIn.y));
  }
#endif
  float wearDust = clamp(uWearA.w * smoothstep(0.5, 0.92, wearN.z) * (0.3 + 1.2 * wearLo.r), 0.0, 0.6) * (1.0 - 0.8 * wearHand);
  diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.3, 0.29, 0.27), wearDust);
  // slid in and out: bright lines one way, most where the blotches are
  float wearSlide = 0.0;
  if (uWearC.y > 0.0) {
    vec4 wearRun = wearAt(vWearP * mix(vec3(19.0), vec3(0.55), uWearSlide) + 0.19, wearW);
    wearSlide = uWearC.y * smoothstep(0.6, 0.7, 0.5 * wearRun.g + 0.5 * wearRun.a) * smoothstep(0.42, 0.62, wearLo.a);
    diffuseColor.rgb = mix(diffuseColor.rgb, uWearUnder.rgb, 0.7 * wearSlide);
  }
  float wearChip = smoothstep(0.5, 0.58, wearEdge * (0.25 + 0.95 * wearHi.a));
  wearChip = uWearB.x * max(max(wearChip, wearCorner), 0.6 * smoothstep(0.55, 0.9, wearHi.b) * smoothstep(0.52, 0.7, wearLo.a));
  diffuseColor.rgb = mix(diffuseColor.rgb, uWearUnder.rgb, wearChip);
`;

const FRAGMENT_ROUGH = /* glsl */ `
  roughnessFactor += uWearA.z * (0.7 * (wearLo.a - 0.5) + 0.3 * wearScuff) + 0.5 * wearDust + 0.35 * wearTarnish - uWearB.z * 0.5 * wearStreak;
  roughnessFactor += 0.3 * wearSheen - 0.14 * wearRub - 0.3 * wearHand + 0.35 * wearKick - 0.12 * wearTouch - 0.15 * wearSlide;
  roughnessFactor = clamp(mix(roughnessFactor, 0.42, wearChip), 0.05, 1.0);
`;

const FRAGMENT_METAL = /* glsl */ `
  metalnessFactor = mix(metalnessFactor * (1.0 - wearDust) * (1.0 - 0.4 * wearTarnish), uWearUnder.a, wearChip);
`;

const FRAGMENT_NORMAL = /* glsl */ `
  normal = normalize(normal + uWearA.y * (1.0 - wearChip) * (vec3(wearHi.g - 0.5, wearHi.a - 0.5, 0.0) * 1.5 + vec3(wearLo.g - 0.5, wearLo.r - 0.5, 0.0) * 0.5));
`;

/** Put the years on a material. */
export function worn<T extends THREE.MeshStandardMaterial>(material: T, map: THREE.Texture, wear: Wear): T {
  const under = new THREE.Color(wear.under ?? 0x8a8c8e);
  const along = new THREE.Vector3(wear.along === 0 ? 1 : 0, wear.along === 1 ? 1 : 0, (wear.along ?? 2) === 2 ? 1 : 0);
  const run = wear.slideAlong ?? wear.along ?? 2;
  const slide = new THREE.Vector3(run === 0 ? 1 : 0, run === 1 ? 1 : 0, run === 2 ? 1 : 0);
  material.onBeforeCompile = (shader) => {
    shader.uniforms.uWear = { value: map };
    shader.uniforms.uWearA = { value: new THREE.Vector4(wear.mottle ?? 0, wear.grain ?? 0, wear.smudge ?? 0, wear.dust ?? 0) };
    shader.uniforms.uWearB = { value: new THREE.Vector4(wear.chip ?? 0, wear.edge ?? 0.004, wear.streak ?? 0, wear.tarnish ?? 0) };
    shader.uniforms.uWearUnder = { value: new THREE.Vector4(under.r, under.g, under.b, wear.underMetal ?? 1) };
    shader.uniforms.uWearAlong = { value: along };
    shader.uniforms.uWearSlide = { value: slide };
    shader.uniforms.uWearC = { value: new THREE.Vector3(wear.cover ?? 0, wear.slide ?? 0, wear.touchUp ?? 0) };
    if (wear.curved) shader.defines = { ...shader.defines, WEAR_OWN: 1 };
    shader.vertexShader = shader.vertexShader
      .replace("#include <common>", `#include <common>\n${VERTEX_HEAD}`)
      .replace("#include <begin_vertex>", `#include <begin_vertex>\n${VERTEX_BODY}`);
    shader.fragmentShader = shader.fragmentShader
      .replace("#include <common>", `#include <common>\n${FRAGMENT_HEAD}`)
      .replace("#include <color_fragment>", `#include <color_fragment>\n${FRAGMENT_COLOUR}`)
      .replace("#include <roughnessmap_fragment>", `#include <roughnessmap_fragment>\n${FRAGMENT_ROUGH}`)
      .replace("#include <metalnessmap_fragment>", `#include <metalnessmap_fragment>\n${FRAGMENT_METAL}`)
      .replace("#include <normal_fragment_maps>", `#include <normal_fragment_maps>\n${FRAGMENT_NORMAL}`);
  };
  material.customProgramCacheKey = () => (wear.curved ? "wear-curved" : "wear");
  return material;
}

/** Give a mesh of the skins model the two things a curved worn material
 *  reads: where each vertex is in its piece, and which way its surface
 *  faces, both in the cabinet's own metres and axes. */
export function placeForWear(mesh: THREE.Mesh, toPiece: THREE.Matrix4): void {
  const geo = mesh.geometry;
  if (geo.getAttribute("wearP")) return;
  const position = geo.getAttribute("position");
  const normal = geo.getAttribute("normal");
  const turn = new THREE.Matrix3().getNormalMatrix(toPiece);
  const p = new Float32Array(position.count * 3);
  const n = new Float32Array(position.count * 3);
  const v = new THREE.Vector3();
  for (let i = 0; i < position.count; i++) {
    v.fromBufferAttribute(position, i).applyMatrix4(toPiece).toArray(p, i * 3);
    v.fromBufferAttribute(normal, i).applyMatrix3(turn).normalize().toArray(n, i * 3);
  }
  geo.setAttribute("wearP", new THREE.BufferAttribute(p, 3));
  geo.setAttribute("wearN", new THREE.BufferAttribute(n, 3));
}
