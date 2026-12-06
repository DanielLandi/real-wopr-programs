// Packs the model for /panel/inside/, the page that takes the machine apart:
// public/wopr-skins.glb is made by this script from what the site repo's
// 3d/wopr/build_inside.py writes.
//
//   node tools/pack-inside.mjs <path to the site repo's 3d/wopr>
//
// It reads <dir>/web/wopr-skins.glb (the cabinet's skins and lamp panels as
// separate named parts, no textures) and gives it Meshopt geometry (glTF
// Transform, run through npx; the page gives three.js the Meshopt decoder).
// The parts' names are what the page finds them by, so nothing is joined,
// flattened or renamed.
//
// Needs network the first time (npx fetches @gltf-transform/cli).

import { execFileSync } from "node:child_process";
import { statSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const GLTF_TRANSFORM = "@gltf-transform/cli@4.5.1";

const source = process.argv[2];
if (!source) {
  console.error("usage: node tools/pack-inside.mjs <path to the site repo's 3d/wopr>");
  process.exit(2);
}
const here = dirname(fileURLToPath(import.meta.url));
const from = join(resolve(source), "web", "wopr-skins.glb");
const to = resolve(here, "..", "public", "wopr-skins.glb");

execFileSync(
  "npx",
  ["--yes", GLTF_TRANSFORM, "meshopt", from, to, "--level", "high", "--quantize-position", "14", "--quantize-texcoord", "14"],
  { stdio: ["ignore", "ignore", "inherit"] },
);
console.log(`${to}: ${statSync(from).size} -> ${statSync(to).size} bytes`);
