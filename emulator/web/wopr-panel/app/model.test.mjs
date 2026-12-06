// What the page needs from the model it loads (public/wopr.glb): the readout's
// field and its glass, by name, where the camera looks for them, and shaped
// so that the readout's dots come out square.

import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { DISPLAY_CENTRE } from "./camera.ts";
import { COLS, READOUT_NODES, ROWS } from "./readout.ts";

const glb = readFileSync(new URL("../public/wopr.glb", import.meta.url));
const gltf = JSON.parse(glb.subarray(20, 20 + glb.readUInt32LE(12)).toString("utf8"));

// A normalized integer accessor stores a value as a fraction of its type's top.
const TOP = { 5120: 127, 5121: 255, 5122: 32767, 5123: 65535 };

/** A node's box in the scene: its mesh's bounds through its translation and
 *  scale (the model has no rotations, and these nodes no parents). */
function bounds(name) {
  const node = gltf.nodes.find((n) => n.name === name);
  assert.ok(node, `wopr.glb has no node ${name}`);
  assert.ok(!gltf.nodes.some((n) => n.children?.includes(gltf.nodes.indexOf(node))), `${name} has a parent`);
  const [primitive] = gltf.meshes[node.mesh].primitives;
  assert.ok("TEXCOORD_0" in primitive.attributes, `${name} has no UVs`);
  const a = gltf.accessors[primitive.attributes.POSITION];
  const k = a.normalized ? 1 / TOP[a.componentType] : 1;
  const t = node.translation ?? [0, 0, 0];
  const s = node.scale ?? [1, 1, 1];
  return {
    min: a.min.map((v, i) => t[i] + s[i] * v * k),
    max: a.max.map((v, i) => t[i] + s[i] * v * k),
  };
}

test("the readout's field is where the camera looks for it, and its dots are square", () => {
  const { min, max } = bounds(READOUT_NODES.field);
  for (let i = 0; i < 3; i++) {
    const centre = (min[i] + max[i]) / 2;
    assert.ok(Math.abs(centre - DISPLAY_CENTRE[i]) < 0.002, `axis ${i}: field at ${centre}, camera.ts says ${DISPLAY_CENTRE[i]}`);
  }
  const [w, h, depth] = [0, 1, 2].map((i) => max[i] - min[i]);
  assert.ok(depth < 1e-4, "the field faces the front");
  assert.ok(Math.abs(w / h - COLS / ROWS) < 0.005, `field ${w.toFixed(4)} x ${h.toFixed(4)} m, grid ${COLS} x ${ROWS}`);
});

test("the readout's glass stands just in front of its field and covers it", () => {
  const field = bounds(READOUT_NODES.field);
  const glass = bounds(READOUT_NODES.glass);
  const gap = glass.min[2] - field.max[2];
  assert.ok(gap > 0 && gap < 0.02, `glass ${gap} m in front of the field`);
  for (const i of [0, 1]) {
    assert.ok(glass.min[i] <= field.min[i] + 1e-4 && glass.max[i] >= field.max[i] - 1e-4, `glass short on axis ${i}`);
  }
});
