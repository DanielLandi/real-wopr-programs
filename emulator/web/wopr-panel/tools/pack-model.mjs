// Packs the model for the page: the files in public/ are made by this script
// from what the site repo's 3d/wopr/build_wopr.py writes (`--web`).
//
//   node tools/pack-model.mjs <path to the site repo's 3d/wopr>
//
// It reads <dir>/wopr.glb, <dir>/web/room.glb and <dir>/web/wopr-light.jpg and
// writes public/wopr.glb, public/room.glb and public/wopr-light.webp:
//
//   - the two models get Meshopt geometry and WebP maps (glTF Transform, run
//     through npx; the page gives three.js the Meshopt decoder);
//   - the light map is smoothed and padded. A bake leaves it a little
//     mottled (a finite number of samples a texel, then a denoiser), which
//     shows as blotches on the paint close to; at 1,024 samples there is
//     much less of it than at 128. Each texel is averaged with those around it on the same UV
//     chart that it does not differ from by much, so a real shadow edge
//     stays where it is and the mottle goes. Then every chart's edge is
//     carried outward until the map is full, so that no black from between
//     the charts gets into the smaller mip levels.
//
// Needs network the first time (npx fetches @gltf-transform/cli). `sharp` is
// the copy Next.js installs.

import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, statSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import sharp from "sharp";

const GLTF_TRANSFORM = "@gltf-transform/cli@4.5.1";
const WEBP_QUALITY = 82; // the models' own maps
const LIGHT_QUALITY = 92; // the light map: smooth, so cheap to keep clean
// Smoothing: how far a texel looks (texels), how different a neighbour may be
// and still count (as a fraction of their brightness), and how many times.
const REACH = 6;
const TOLERANCE = 0.05;
const PASSES = 2;

const source = process.argv[2];
if (!source) {
  console.error("usage: node tools/pack-model.mjs <path to the site repo's 3d/wopr>");
  process.exit(2);
}
const here = dirname(fileURLToPath(import.meta.url));
const out = resolve(here, "..", "public");
const scratch = mkdtempSync(join(tmpdir(), "wopr-pack-"));

function transform(...args) {
  execFileSync("npx", ["--yes", GLTF_TRANSFORM, ...args], { stdio: ["ignore", "ignore", "inherit"] });
}

function packModel(from, to) {
  const webp = join(scratch, "webp.glb");
  // --formats jpeg leaves the lamp atlas (a PNG, one texel a lamp) as it is
  transform("webp", from, webp, "--quality", String(WEBP_QUALITY), "--effort", "100", "--formats", "jpeg");
  transform("meshopt", webp, to, "--level", "high", "--quantize-position", "14", "--quantize-texcoord", "14");
  console.log(`${to}: ${statSync(from).size} -> ${statSync(to).size} bytes`);
}

// --- the light map ---------------------------------------------------------

/** The cabinet body's UVs and triangles, from the unpacked model. */
function bodyTriangles(glbPath) {
  const glb = readFileSync(glbPath);
  const jsonLength = glb.readUInt32LE(12);
  const gltf = JSON.parse(glb.subarray(20, 20 + jsonLength).toString("utf8"));
  const bin = glb.subarray(20 + jsonLength + 8);
  const read = (i) => {
    const a = gltf.accessors[i];
    const view = gltf.bufferViews[a.bufferView];
    const width = { SCALAR: 1, VEC2: 2, VEC3: 3 }[a.type];
    const Type = { 5126: Float32Array, 5123: Uint16Array, 5125: Uint32Array }[a.componentType];
    if (!Type || (view.byteStride && view.byteStride !== width * Type.BYTES_PER_ELEMENT)) {
      throw new Error("pack-model: expected the plain model as Blender exports it");
    }
    const offset = bin.byteOffset + (view.byteOffset ?? 0) + (a.byteOffset ?? 0);
    return new Type(bin.buffer.slice(offset, offset + a.count * width * Type.BYTES_PER_ELEMENT));
  };
  const body = gltf.meshes
    .flatMap((mesh) => mesh.primitives)
    .find((p) => gltf.materials[p.material].name === "wopr_body");
  return { uv: read(body.attributes.TEXCOORD_0), index: read(body.indices) };
}

/** Which UV chart each texel belongs to (-1: none). Triangles that share a
 *  vertex are one chart; a texel belongs to a chart when its centre is within
 *  half a texel of one of the chart's triangles. */
function chartMap({ uv, index }, W, H) {
  const parent = new Int32Array(uv.length / 2).map((_, i) => i);
  const find = (i) => {
    while (parent[i] !== i) {
      parent[i] = parent[parent[i]];
      i = parent[i];
    }
    return i;
  };
  for (let t = 0; t < index.length; t += 3) {
    const a = find(index[t]);
    parent[find(index[t + 1])] = a;
    parent[find(index[t + 2])] = a;
  }
  const chart = new Int32Array(W * H).fill(-1);
  for (let t = 0; t < index.length; t += 3) {
    const id = find(index[t]);
    const p = [0, 1, 2].map((k) => [uv[index[t + k] * 2] * W, uv[index[t + k] * 2 + 1] * H]);
    const area = (p[1][0] - p[0][0]) * (p[2][1] - p[0][1]) - (p[2][0] - p[0][0]) * (p[1][1] - p[0][1]);
    if (area === 0) continue;
    const sign = area > 0 ? 1 : -1;
    const edges = [0, 1, 2].map((k) => {
      const [ax, ay] = p[k];
      const [bx, by] = p[(k + 1) % 3];
      const length = Math.hypot(bx - ax, by - ay) || 1;
      return [ax, ay, (bx - ax) / length, (by - ay) / length];
    });
    const xs = p.map((v) => v[0]);
    const ys = p.map((v) => v[1]);
    const x0 = Math.max(0, Math.floor(Math.min(...xs) - 1));
    const x1 = Math.min(W - 1, Math.ceil(Math.max(...xs) + 1));
    const y0 = Math.max(0, Math.floor(Math.min(...ys) - 1));
    const y1 = Math.min(H - 1, Math.ceil(Math.max(...ys) + 1));
    for (let y = y0; y <= y1; y++) {
      for (let x = x0; x <= x1; x++) {
        if (chart[y * W + x] >= 0) continue;
        // distance inside each edge, in texels
        if (edges.every(([ax, ay, dx, dy]) => sign * (dx * (y + 0.5 - ay) - dy * (x + 0.5 - ax)) >= -0.5)) {
          chart[y * W + x] = id;
        }
      }
    }
  }
  return chart;
}

/** One smoothing pass over linear RGB, chart by chart. */
function smooth(light, chart, W, H) {
  const result = new Float32Array(light);
  const R = Math.ceil(REACH * 2.5);
  const side = 2 * R + 1;
  const near = new Float32Array(side * side);
  for (let dy = -R; dy <= R; dy++) {
    for (let dx = -R; dx <= R; dx++) {
      near[(dy + R) * side + dx + R] = Math.exp(-(dx * dx + dy * dy) / (2 * REACH * REACH));
    }
  }
  const alike = 1 / (2 * TOLERANCE * TOLERANCE);
  const FLOOR = 0.004; // below this both texels are simply dark
  for (let y = 0; y < H; y++) {
    for (let x = 0; x < W; x++) {
      const p = y * W + x;
      const c = chart[p];
      if (c < 0) continue;
      const pr = light[p * 3];
      const pg = light[p * 3 + 1];
      const pb = light[p * 3 + 2];
      let r = 0;
      let g = 0;
      let b = 0;
      let w = 0;
      for (let dy = -R; dy <= R; dy++) {
        const qy = y + dy;
        if (qy < 0 || qy >= H) continue;
        for (let dx = -R; dx <= R; dx++) {
          const qx = x + dx;
          if (qx < 0 || qx >= W) continue;
          const q = qy * W + qx;
          if (chart[q] !== c) continue;
          const qr = light[q * 3];
          const qg = light[q * 3 + 1];
          const qb = light[q * 3 + 2];
          const apart =
            (Math.abs(pr - qr) + Math.abs(pg - qg) + Math.abs(pb - qb)) / (pr + qr + pg + qg + pb + qb + FLOOR);
          const k = near[(dy + R) * side + dx + R] * Math.exp(-apart * apart * alike);
          r += k * qr;
          g += k * qg;
          b += k * qb;
          w += k;
        }
      }
      result[p * 3] = r / w;
      result[p * 3 + 1] = g / w;
      result[p * 3 + 2] = b / w;
    }
  }
  return result;
}

/** Fill every texel outside the charts from the nearest chart edge. */
function pad(light, chart, W, H) {
  const filled = new Uint8Array(W * H);
  for (let i = 0; i < W * H; i++) filled[i] = chart[i] >= 0 ? 1 : 0;
  const beside = (p) => {
    const x = p % W;
    const y = (p - x) / W;
    const list = [];
    if (x > 0) list.push(p - 1);
    if (x < W - 1) list.push(p + 1);
    if (y > 0) list.push(p - W);
    if (y < H - 1) list.push(p + W);
    return list;
  };
  let edge = [];
  for (let p = 0; p < W * H; p++) if (!filled[p] && beside(p).some((q) => filled[q])) edge.push(p);
  while (edge.length) {
    const values = edge.map((p) => {
      const from = beside(p).filter((q) => filled[q]);
      return [0, 1, 2].map((k) => from.reduce((sum, q) => sum + light[q * 3 + k], 0) / from.length);
    });
    edge.forEach((p, n) => {
      light.set(values[n], p * 3);
      filled[p] = 1;
    });
    const next = new Set();
    for (const p of edge) for (const q of beside(p)) if (!filled[q]) next.add(q);
    edge = [...next];
  }
}

async function packLight(glbPath, from, to) {
  const { data, info } = await sharp(from).removeAlpha().raw().toBuffer({ resolveWithObject: true });
  const W = info.width;
  const H = info.height;
  const chart = chartMap(bodyTriangles(glbPath), W, H);
  let light = new Float32Array(W * H * 3);
  for (let i = 0; i < light.length; i++) {
    const c = data[i] / 255;
    light[i] = c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
  }
  for (let i = 0; i < PASSES; i++) light = smooth(light, chart, W, H);
  pad(light, chart, W, H);
  const bytes = Buffer.alloc(W * H * 3);
  for (let i = 0; i < light.length; i++) {
    const v = light[i];
    const c = v <= 0.0031308 ? v * 12.92 : 1.055 * Math.pow(v, 1 / 2.4) - 0.055;
    bytes[i] = Math.round(255 * Math.min(1, Math.max(0, c)));
  }
  await sharp(bytes, { raw: { width: W, height: H, channels: 3 } })
    .webp({ quality: LIGHT_QUALITY, effort: 6, smartSubsample: true })
    .toFile(to);
  console.log(`${to}: ${statSync(from).size} -> ${statSync(to).size} bytes`);
}

try {
  packModel(join(source, "wopr.glb"), join(out, "wopr.glb"));
  packModel(join(source, "web", "room.glb"), join(out, "room.glb"));
  await packLight(join(source, "wopr.glb"), join(source, "web", "wopr-light.jpg"), join(out, "wopr-light.webp"));
} finally {
  rmSync(scratch, { recursive: true, force: true });
}
