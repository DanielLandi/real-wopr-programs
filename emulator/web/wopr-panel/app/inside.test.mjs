// The page that takes the machine apart (app/inside/): the parts list, how the
// pieces come away as the one control moves, where the camera stands, where
// the index numbers go, and which part is at work when the machine says what
// it is doing.

import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { CABINET, PARTS, STAGES, index, partById, partByNo } from "./inside/parts.ts";
import {
  HOME, SHUT, TILT_RANGE, ZOOM_RANGE, ZOOM_STEP, anchorOf, bearing, bounds, clampZoom, fanOut, frame, heldIn, innerBoxes, layAngle,
  lifted, pieceBox, pieceBoxes, pieceOffset, pulled, readView, reveal, shutView, sight, slideTo, spotlight, stageAt, staircase,
  toModel, toScene, widened, writeView, zoomBy, zoomRange,
} from "./inside/explode.ts";
import { APART, place } from "./inside/labels.ts";
import { AT_REST, workingFor } from "./inside/working.ts";

const PIECES = PARTS.flatMap((part) => part.pieces.map((piece) => ({ part, piece })));
const STEPS = Array.from({ length: 101 }, (_, i) => i / 100);

// --- the parts list --------------------------------------------------------

test("the parts are numbered from 1 with no gaps, and each can be asked for by id or number", () => {
  assert.ok(PARTS.length >= 12 && PARTS.length <= 20, `${PARTS.length} parts`);
  PARTS.forEach((part, i) => {
    assert.equal(part.no, i + 1);
    assert.match(part.id, /^[a-z][a-z-]*$/);
    assert.equal(partById(part.id), part);
    assert.equal(partByNo(part.no), part);
    assert.equal(index(part), String(i + 1).padStart(2, "0"));
  });
  assert.equal(new Set(PARTS.map((p) => p.id)).size, PARTS.length);
  assert.equal(new Set(PARTS.map((p) => p.name)).size, PARTS.length);
  assert.equal(partById("flux-capacitor"), null);
  assert.equal(partById(null), null);
});

test("every part has a name, the technology it is read as, and one to three short lines", () => {
  for (const part of PARTS) {
    assert.ok(part.name.length > 2, part.id);
    assert.ok(part.tech.length > 10, part.id);
    assert.ok(part.text.length >= 1 && part.text.length <= 3, `${part.id}: ${part.text.length} lines`);
    assert.ok(part.pieces.length >= 1, part.id);
  }
});

test("every guessed part names real hardware, by maker and model, and none of it is later than 1983", () => {
  // The enclosure is the film's; the spine and the frame are steel, copper and cable.
  const unnamed = new Set(["enclosure", "spine", "frame"]);
  for (const part of PARTS) {
    if (unnamed.has(part.id)) {
      assert.equal(part.made, undefined, part.id);
      continue;
    }
    assert.ok(part.made && part.made.length >= 1 && part.made.length <= 3, part.id);
    for (const line of [part.tech, ...part.made]) {
      for (const year of line.match(/\b(19|20)\d\d\b/g) ?? []) {
        assert.ok(Number(year) <= 1983, `${part.id}: ${line}`);
      }
    }
  }
});

test("the words are set as the machine's own: upper case, plain, and about the machine", () => {
  for (const part of PARTS) {
    for (const line of [part.name, part.tech, ...(part.made ?? []), ...part.text, ...(part.tie ? [part.tie] : [])]) {
      assert.equal(line, line.toUpperCase(), `${part.id}: ${line}`);
      assert.doesNotMatch(line, /[—–→←!?]/, `${part.id}: ${line}`);
      assert.doesNotMatch(line, /\b(EXCHANGE|PACK|SURFACE|HARNESS|EMULATOR)\b/, `${part.id}: ${line}`);
      assert.ok(line.length <= 170, `${part.id}: ${line.length} characters`);
    }
  }
});

test("the skins model holds every skin the list names, and nothing the list leaves out", () => {
  const glb = readFileSync(fileURLToPath(new URL("../public/wopr-skins.glb", import.meta.url)));
  const json = JSON.parse(glb.subarray(20, 20 + glb.readUInt32LE(12)).toString("utf8"));
  const nodes = json.nodes.map((n) => n.name).sort();
  const skins = ["enclosure", "lamp-panels", "display", "frame"].flatMap((id) => partById(id).pieces.map((p) => p.key));
  const named = skins.filter((key) => nodes.includes(key)).sort();
  assert.deepEqual(named, nodes, "a node of the model that no part shows, or a skin the model lacks");
  for (const key of partById("enclosure").pieces.map((p) => p.key)) assert.ok(nodes.includes(key), key);
  assert.ok(glb.length < 2 * 1024 * 1024, `${glb.length} bytes`);
});

test("whole, every piece sits inside the cabinet", () => {
  // the skirts' hatches and latches stand a few centimetres proud of the faces
  const [x0, x1, y0, y1, z0, z1] = [-0.06, 2.71, -0.06, 1.58, -0.001, 1.43];
  for (const { piece } of PIECES) {
    const b = pieceBox(piece, 0);
    assert.ok(b[0] < b[1] && b[2] < b[3] && b[4] < b[5], `${piece.key} is a box`);
    assert.ok(b[0] >= x0 && b[1] <= x1 && b[2] >= y0 && b[3] <= y1 && b[4] >= z0 && b[5] <= z1, `${piece.key}: ${b}`);
  }
});

test("a leader line ends on its own part", () => {
  for (const part of PARTS) {
    for (const f of part.anchor ?? [0.5, 0.5, 1]) assert.ok(f >= 0 && f <= 1, part.id);
    assert.ok((part.anchorPiece ?? 0) < part.pieces.length, part.id);
  }
});

// --- coming apart ----------------------------------------------------------

test("at 0 nothing has moved, and no card has left its cage", () => {
  for (const { piece } of PIECES) {
    assert.deepEqual(pieceOffset(piece, 0), [0, 0, 0], piece.key);
    assert.equal(fanOut(piece, 0), 0, piece.key);
    assert.deepEqual(pieceBox(piece, 0), piece.box, piece.key);
  }
});

test("nothing ever moves back towards the machine as the control goes up", () => {
  for (const { piece } of PIECES) {
    let far = 0;
    let out = 0;
    for (const t of STEPS) {
      const d = Math.hypot(...pieceOffset(piece, t));
      const f = fanOut(piece, t);
      assert.ok(d >= far - 1e-9, `${piece.key} at ${t}`);
      assert.ok(f >= out - 1e-9, `${piece.key} cards at ${t}`);
      far = d;
      out = f;
    }
  }
});

test("the order is a fitter's: skins, then assemblies, then cards", () => {
  // the skins come off first, and have stood clear by the time the assemblies have separated
  for (const piece of partById("enclosure").pieces) {
    assert.ok(Math.hypot(...pieceOffset(piece, STAGES.skins[1])) > 0.5, `${piece.key} is off when the skins are off`);
    assert.deepEqual(pieceOffset(piece, STAGES.assemblies[1]), pieceOffset(piece, 1), `${piece.key} stands clear`);
    assert.deepEqual(pieceBox(piece, STAGES.assemblies[1]), pieceBox(piece, 1), `${piece.key} lies where it will`);
  }
  for (const { part, piece } of PIECES) {
    if (part.id === "enclosure") continue;
    // nothing inside starts before the first lid has begun to lift
    assert.deepEqual(pieceOffset(piece, 0.05), [0, 0, 0], piece.key);
    // no card leaves its cage until the assemblies have separated
    assert.equal(fanOut(piece, STAGES.assemblies[1]), 0, piece.key);
    if (piece.fan) assert.equal(fanOut(piece, 1), 1, piece.key);
  }
  assert.equal(stageAt(0), "whole");
  assert.equal(stageAt(0.1), "skins");
  assert.equal(stageAt(0.5), "assemblies");
  assert.equal(stageAt(0.9), "modules");
  assert.equal(stageAt(1), "modules");
});

test("fully apart, no two parts that came away fill the same space", () => {
  // the frame and the spine stay where they are, and cards rise through them
  const moved = PIECES.filter(({ part }) => part.id !== "frame" && part.id !== "spine")
    .map(({ part, piece }) => ({ part, piece, box: pieceBox(piece, 1) }));
  const hit = (a, b) => [0, 2, 4].every((k) => a[k] < b[k + 1] - 1e-6 && b[k] < a[k + 1] - 1e-6);
  for (let i = 0; i < moved.length; i++) {
    for (let j = i + 1; j < moved.length; j++) {
      if (moved[i].part === moved[j].part) continue;
      assert.ok(!hit(moved[i].box, moved[j].box), `${moved[i].piece.key} and ${moved[j].piece.key}`);
    }
  }
});

test("nothing sinks through the floor on the way", () => {
  for (const t of STEPS) assert.ok(bounds(t)[4] >= -1e-9, `at ${t}`);
});

test("cards rise in a staircase: the furthest all the way, the ones before it less", () => {
  assert.equal(staircase(0, 10, 4), 0);
  assert.equal(staircase(5, 10, 4), 0);
  assert.equal(staircase(6, 10, 4), 0.25);
  assert.equal(staircase(9, 10, 4), 1);
});

test("picking a part opens the machine far enough to see it clear", () => {
  assert.equal(reveal(partById("enclosure")), STAGES.skins[1]);
  for (const part of PARTS) {
    const t = reveal(part);
    assert.ok(t >= STAGES.skins[1] && t <= 1, part.id);
    for (const piece of part.pieces) {
      // a skin is seen clear as soon as it is off; it goes on to stand out of the way
      if (part.id === "enclosure") assert.ok(Math.hypot(...pieceOffset(piece, t)) > 0.5, `${piece.key} is off`);
      else assert.deepEqual(pieceOffset(piece, t), pieceOffset(piece, 1), `${piece.key} has finished moving`);
      if (piece.fan) assert.equal(fanOut(piece, t), 1, `${piece.key}: its cards are out`);
    }
  }
});

test("the front and rear skins are laid down flat, outside up, clear of the floor", () => {
  for (const key of ["skirt_front", "skirt_rear"]) {
    const piece = partById("enclosure").pieces.find((p) => p.key === key);
    const laid = pieceBox(piece, 1);
    // It goes down as it comes off, not after: left standing, it hides the
    // drawers it covered. It must not touch the machine on the way down.
    const off = pieceBox(piece, STAGES.skins[1]);
    assert.ok(off[5] - off[4] < 0.35, `${key} is down by the time the skins are off: ${off}`);
    for (let t = 0; t <= 1; t += 0.01) {
      if (layAngle(piece, t) === 0) continue;
      const box = pieceBox(piece, t);
      const gap = key === "skirt_front" ? 0 - box[3] : box[2] - CABINET.depth;
      assert.ok(gap > 0.2, `${key} tips clear of the machine at ${t.toFixed(2)}: ${gap.toFixed(2)} m`);
    }
    assert.ok(laid[5] - laid[4] < 0.25 && laid[3] - laid[2] > 0.6, `${key} lies flat: ${laid}`);
    assert.ok(laid[4] >= 0 && laid[5] < 0.3, `${key} lies on the floor`);
  }
});

// --- the camera ------------------------------------------------------------

test("the camera stands where every piece is in the picture, however it is turned", () => {
  const halfV = Math.tan((32 * Math.PI) / 360);
  for (const aspect of [16 / 10, 390 / 440]) {
    const halfH = halfV * aspect;
    for (const t of [0, 0.33, 0.66, 1]) {
      for (const turn of [0, 1.3, 3.1, -2]) {
        for (const tilt of [TILT_RANGE.min, 0, TILT_RANGE.max]) {
          const dir = bearing(turn, tilt, t);
          assert.ok(Math.abs(Math.hypot(...dir) - 1) < 1e-9);
          const boxes = pieceBoxes(t);
          const { cam, look } = frame(boxes, dir, halfH, halfV);
          const back = dir;
          const r = [back[2], 0, -back[0]];
          const rn = Math.hypot(...r);
          const right = r.map((v) => v / rn);
          const up = [
            back[1] * right[2] - back[2] * right[1], back[2] * right[0] - back[0] * right[2],
            back[0] * right[1] - back[1] * right[0],
          ];
          assert.ok(Math.hypot(cam[0] - look[0], cam[1] - look[1], cam[2] - look[2]) > 1);
          for (const b of boxes) {
            for (const x of [b[0], b[1]]) for (const y of [b[2], b[3]]) for (const z of [b[4], b[5]]) {
              const p = toScene([x, y, z]).map((v, k) => v - cam[k]);
              const depth = -(p[0] * back[0] + p[1] * back[1] + p[2] * back[2]);
              assert.ok(depth > 0.05, "in front of the camera");
              const across = Math.abs(p[0] * right[0] + p[1] * right[1] + p[2] * right[2]) / depth;
              const high = Math.abs(p[0] * up[0] + p[1] * up[1] + p[2] * up[2]) / depth;
              assert.ok(across <= halfH + 1e-6 && high <= halfV + 1e-6, `t ${t} turn ${turn} tilt ${tilt}`);
            }
          }
        }
      }
    }
  }
});

// The outline of a model box as the camera sees it, and how far off it is.
function seenFrom(camera, dir, box, halfH, halfV) {
  const rn = Math.hypot(dir[2], dir[0]);
  const right = [dir[2] / rn, 0, -dir[0] / rn];
  const up = [
    dir[1] * right[2] - dir[2] * right[1], dir[2] * right[0] - dir[0] * right[2], dir[0] * right[1] - dir[1] * right[0],
  ];
  const points = [];
  let depth = 0;
  for (const x of [box[0], box[1]]) for (const y of [box[2], box[3]]) for (const z of [box[4], box[5]]) {
    const p = toScene([x, y, z]).map((v, k) => v - camera.cam[k]);
    const d = -(p[0] * dir[0] + p[1] * dir[1] + p[2] * dir[2]);
    points.push([(p[0] * right[0] + p[1] * right[1] + p[2] * right[2]) / d / halfH, (p[0] * up[0] + p[1] * up[1] + p[2] * up[2]) / d / halfV]);
    depth += d / 8;
  }
  // the convex outline of the eight corners
  points.sort((a, b) => a[0] - b[0] || a[1] - b[1]);
  const turn = (o, a, b) => (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]);
  const half = (list) => {
    const out = [];
    for (const p of list) {
      while (out.length > 1 && turn(out.at(-2), out.at(-1), p) <= 0) out.pop();
      out.push(p);
    }
    return out.slice(0, -1);
  };
  return { outline: [...half(points), ...half([...points].reverse())], depth };
}

// Two convex outlines are apart when a side of one has the other wholly beyond it.
function apart(a, b) {
  for (const poly of [a, b]) {
    for (let i = 0; i < poly.length; i++) {
      const p = poly[i];
      const q = poly[(i + 1) % poly.length];
      const n = [q[1] - p[1], p[0] - q[0]];
      const along = (list) => list.map((v) => v[0] * n[0] + v[1] * n[1]);
      if (Math.max(...along(a)) <= Math.min(...along(b)) + 1e-9 || Math.max(...along(b)) <= Math.min(...along(a)) + 1e-9) return true;
    }
  }
  return false;
}

test("fully apart and seen from where the page opens, no skin stands in front of an assembly", () => {
  // a wide screen, and a phone held upright (the picture above its sheet)
  for (const [aspect, fov] of [[1104 / 770, 30], [390 / 380, 46]]) {
    const halfV = Math.tan((fov * Math.PI) / 360);
    const halfH = halfV * aspect;
    const dir = bearing(0, 0, 1);
    const camera = frame(pieceBoxes(1), dir, halfH, halfV);
    const seen = PIECES.map(({ part, piece }) => ({ part, piece, ...seenFrom(camera, dir, pieceBox(piece, 1), halfH, halfV) }));
    const skins = seen.filter((s) => s.part.id === "enclosure");
    const inner = seen.filter((s) => s.part.id !== "enclosure" && s.part.id !== "frame");
    for (const skin of skins) {
      for (const other of inner) {
        if (skin.depth > other.depth) continue; // behind it: the assembly is seen whole
        assert.ok(apart(skin.outline, other.outline), `${skin.piece.key} over ${other.piece.key} at ${aspect.toFixed(2)}`);
      }
    }
  }
});

// Where the camera stands (model metres) for a view of the whole figure.
function eyeAt(t, turn, tilt, aspect, fov) {
  const halfV = Math.tan((fov * Math.PI) / 360);
  return toModel(frame(pieceBoxes(t), bearing(turn, tilt, t), halfV * aspect, halfV).cam);
}

test("fully apart, some of every part shows from where the page opens, and all of it from its own side", () => {
  // the bubble store once stood on the floor behind the machine, hidden by everything in front of it
  for (const [aspect, fov] of [[1104 / 770, 30], [390 / 380, 46]]) {
    for (const part of PARTS) {
      const opening = sight(part, 1, eyeAt(1, 0, 0, aspect, fov));
      assert.ok(opening.share >= 0.4 && opening.at, `${part.id} from the opening view: ${opening.share.toFixed(2)}`);
      const own = sight(part, 1, eyeAt(1, part.view?.turn ?? 0, part.view?.tilt ?? 0, aspect, fov));
      assert.ok(own.share >= 0.6, `${part.id} from its own side: ${own.share.toFixed(2)}`);
    }
  }
});

test("an index number points at what can be seen of its part, and at nothing when none of it can", () => {
  // the lids are still over the processors: nothing to point at
  assert.equal(sight(partById("symbolic-processor"), 0.1, eyeAt(0.1, 0, 0, 1104 / 770, 30)).at, null);
  // the enclosure is in plain sight from above, and its leader ends on its own point
  assert.deepEqual(sight(partById("enclosure"), 1, eyeAt(1, 0, 0, 1104 / 770, 30)).at, anchorOf(partById("enclosure"), 1));
  // from lower than the lifted hood's top, the line ends on a face that is turned to the eye instead
  const low = sight(partById("enclosure"), 0.2, eyeAt(0.2, 0, 0, 1104 / 770, 30)).at;
  assert.ok(low && low[2] < anchorOf(partById("enclosure"), 0.2)[2]);
  // from behind, the display on the tower's front face cannot be seen
  assert.equal(sight(partById("display"), 0, eyeAt(0, Math.PI, 0, 1104 / 770, 30)).share, 0);
});

test("the page opens on the cabinet page's side of the machine, and looks down more as it opens", () => {
  const whole = bearing(0, 0, 0);
  const apart = bearing(0, 0, 1);
  assert.ok(whole[0] < 0 && whole[2] > 0, "from the front, to the left");
  assert.ok(apart[1] > whole[1] + 0.2);
  // however far a drag tilts it, the camera stays above the floor and short of straight down
  assert.ok(bearing(0, -10, 0)[1] > -0.06);
  assert.ok(bearing(0, 10, 1)[1] < 0.99);
});

// --- the address -----------------------------------------------------------

test("a view written into the address reads back, and the room is kept", () => {
  const view = { explode: 0.62, part: "code-search", turn: -1.25, tilt: 0.3, zoom: 1.5, at: [1.2, 0.4, 0.9] };
  const written = writeView("?room=ABC234&api=http://localhost:8080", view);
  assert.deepEqual(readView(written), view);
  const q = new URLSearchParams(written);
  assert.equal(q.get("room"), "ABC234");
  assert.equal(q.get("api"), "http://localhost:8080");
  assert.equal(writeView("", HOME), "");
  assert.equal(writeView("?room=ABC234&explode=0.4&part=frame", HOME), "?room=ABC234");
  assert.deepEqual(readView(""), HOME);
});

test("the address cannot put the page somewhere it cannot be", () => {
  assert.equal(readView("?explode=7").explode, 1);
  assert.equal(readView("?explode=-3").explode, 0);
  assert.equal(readView("?explode=half").explode, 0);
  assert.equal(readView("?part=warp-core").part, null);
  assert.equal(readView("?tilt=9").tilt, TILT_RANGE.max);
  assert.equal(readView("?zoom=99").zoom, ZOOM_RANGE.max);
  assert.equal(readView("?zoom=0.01").zoom, ZOOM_RANGE.min);
  assert.equal(readView("?zoom=lots").zoom, 1);
  // a point to look at is three numbers, and means something only zoomed in
  assert.deepEqual(readView("?zoom=2&at=1.2+0.4+0.9").at, [1.2, 0.4, 0.9]);
  assert.deepEqual(readView("?zoom=2&at=1.2,0.4,0.9").at, [1.2, 0.4, 0.9]);
  assert.equal(readView("?zoom=2&at=1.2+0.4").at, null);
  assert.equal(readView("?zoom=2&at=here").at, null);
  assert.equal(readView("?at=1.2+0.4+0.9").at, null);
  assert.equal(writeView("", { ...HOME, at: [1.2, 0.4, 0.9] }), "");
  assert.equal(writeView("", { ...HOME, zoom: 2, at: [1.2, 0.4, 0.9] }), "?zoom=2&at=1.2+0.4+0.9");
});

test("a part carries a side to be seen from only where the opening view does not show it", () => {
  for (const part of PARTS) {
    if (!part.view) continue;
    assert.ok(Math.abs(part.view.turn) <= Math.PI, part.id);
    const tilt = part.view.tilt ?? 0;
    assert.ok(tilt >= TILT_RANGE.min && tilt <= TILT_RANGE.max, part.id);
    assert.ok(part.view.turn !== 0 || tilt !== 0, `${part.id}: that is the opening view`);
  }
  for (const id of ["enclosure", "main-processor", "frame"]) assert.equal(partById(id).view, undefined, id);
});

test("a part named in the address with no position opens the machine to show it", () => {
  assert.equal(readView("?part=enclosure").explode, reveal(partById("enclosure")));
  assert.equal(readView("?part=main-processor").explode, reveal(partById("main-processor")));
  assert.equal(readView("?part=main-processor&explode=0.2").explode, 0.2);
});

test("slid shut with a part picked, the machine is the cabinet: every piece home and nothing lit through the covers", () => {
  for (const part of PARTS) {
    for (const piece of part.pieces) {
      assert.equal(Math.hypot(...pieceOffset(piece, 0)), 0, `${part.id}/${piece.key} is not home`);
      assert.equal(Math.abs(fanOut(piece, 0)), 0, `${part.id}/${piece.key} has cards out`);
      assert.equal(Math.abs(layAngle(piece, 0)), 0, `${part.id}/${piece.key} is laid down`);
    }
    // what the shut machine shows may be lit where it sits; what is behind the
    // covers is not, or it reads as a part left hanging outside the cabinet
    const seenShut = ["enclosure", "lamp-panels", "display"].includes(part.id);
    assert.equal(spotlight(part, 0), seenShut ? 1 : 0, part.id);
    assert.equal(spotlight(part, 1), 1, part.id);
    assert.equal(spotlight(part, reveal(part)), 1, `${part.id}: lit in full where a pick opens the machine to`);
    let last = 0;
    for (let t = 0; t <= 1.0001; t += 0.01) {
      const now = spotlight(part, t);
      assert.ok(now >= last - 1e-12 && now <= 1, `${part.id}: the light does not come up steadily at ${t.toFixed(2)}`);
      if (t >= SHUT) assert.equal(now, 1, `${part.id}: not fully lit with the covers away, at ${t.toFixed(2)}`);
      last = now;
    }
  }
});

test("sliding the machine shut lets go of a part behind the covers, and goes back to where the page opens", () => {
  for (const part of PARTS) {
    // picked, opened, looked at from its own side and zoomed in on; then slid shut
    const open = { explode: reveal(part), part: part.id, turn: part.view?.turn ?? 1.1, tilt: 0.3, zoom: 2.5, at: [1, 0.5, 0.5] };
    const shut = slideTo(open, 0);
    assert.equal(shut.explode, 0);
    if (part.shows) {
      // what the shut machine shows stays picked, and is in the picture
      assert.equal(shut.part, part.id, part.id);
      if (part.view) assert.deepEqual(shut, { ...HOME, part: part.id, turn: part.view.turn, tilt: part.view.tilt ?? 0 }, part.id);
      else assert.deepEqual(shut, { ...open, explode: 0 }, part.id);
    } else {
      assert.deepEqual(shut, HOME, `${part.id}: still picked, or still turned away`);
      assert.equal(writeView("?room=ABC234&part=x", shut), "?room=ABC234", `${part.id}: the address keeps it`);
    }
    // by the slider's last step, by the wheel's clamp, by a key: all are a move to 0
    assert.deepEqual(slideTo(open, -0.2), shut, part.id);
    // short of shut, nothing is let go of
    assert.deepEqual(slideTo(open, 0.05), { ...open, explode: 0.05 }, part.id);
  }
  // with nothing picked the view is the visitor's own, shut or not
  const turned = { ...HOME, explode: 0.6, turn: 2, tilt: 0.4 };
  assert.deepEqual(slideTo(turned, 0), { ...turned, explode: 0 });
  // a machine already shut is left alone: nudging the control there turns nothing back
  const kept = { ...HOME, part: "display", turn: 2 };
  assert.deepEqual(slideTo(kept, 0), kept);
  // picking from the list while shut opens the machine (the page takes the larger of the two)
  for (const part of PARTS) assert.ok(stageAt(reveal(part)) !== "whole", part.id);
});

test("the address of a machine slid shut reads back as it was left", () => {
  for (const part of PARTS) {
    const shut = slideTo({ ...HOME, explode: 1, part: part.id }, 0);
    assert.deepEqual(readView(writeView("?room=ABC234", shut)), shut, part.id);
    // an address that names a hidden part and says shut is a shut machine with nothing picked
    const read = readView(`?explode=0&part=${part.id}`);
    assert.equal(read.part, part.shows ? part.id : null, part.id);
    assert.deepEqual(shutView(read), read, part.id);
  }
  // a part the shut machine shows, turned by the visitor afterwards: the address keeps their view
  const own = { ...HOME, part: "display", turn: 1.2 };
  assert.deepEqual(readView(writeView("", own)), own);
  // with nothing picked, a shut machine still has the bare address
  assert.equal(writeView("", HOME), "");
});

// --- zooming ---------------------------------------------------------------

test("zoom stays between the whole figure and near enough to read a board", () => {
  // a wide screen fits the whole figure at 1: there is nothing further out
  assert.deepEqual(zoomRange(false), { min: 1, max: ZOOM_RANGE.max });
  // a narrow one fits the assemblies at 1, and comes out to have the covers in as well
  assert.deepEqual(zoomRange(true), { min: ZOOM_RANGE.min, max: ZOOM_RANGE.max });
  assert.ok(ZOOM_RANGE.min < 1 && ZOOM_RANGE.max >= 6);
  for (const narrow of [false, true]) {
    const { min, max } = zoomRange(narrow);
    for (const z of [-3, 0, 0.2, 0.5, 0.99, 1, 1.5, 4, 8, 50, Infinity]) {
      const c = clampZoom(z, narrow);
      assert.ok(c >= min && c <= max, `${z} -> ${c}`);
      if (z >= min && z <= max) assert.equal(c, z);
    }
    assert.equal(clampZoom(NaN, narrow), 1);
  }
});

test("the zoom buttons step in and out, stop at the ends, and always pass through the fitted picture", () => {
  for (const narrow of [false, true]) {
    const { min, max } = zoomRange(narrow);
    // in from fitted to the end, then out again to the other end
    let z = 1;
    const seen = [z];
    for (let i = 0; i < 20; i++) seen.push((z = zoomBy(z, 1, narrow)));
    assert.equal(z, max);
    assert.equal(zoomBy(max, 1, narrow), max);
    for (let i = 0; i < 20; i++) seen.push((z = zoomBy(z, -1, narrow)));
    assert.equal(z, min);
    assert.equal(zoomBy(min, -1, narrow), min);
    assert.ok(seen.filter((v) => v === 1).length >= 2, "out again did not stop at the fitted picture");
    // two presses double it
    assert.ok(Math.abs(zoomBy(zoomBy(1, 1, narrow), 1, narrow) - 2) < 1e-9);
    assert.ok(Math.abs(ZOOM_STEP ** 2 - 2) < 1e-12);
    // from anywhere, a press that would cross the fitted picture stops on it
    assert.equal(zoomBy(1.2, -1, narrow), 1);
    if (narrow) assert.equal(zoomBy(0.8, 1, narrow), 1);
  }
});

test("a zoomed picture heads for a point of the figure, and the fitted one is left where it was", () => {
  assert.equal(pulled(1), 0);
  assert.equal(pulled(0.5), 0);
  assert.equal(pulled(2), 0.5);
  let last = 0;
  for (let z = 1; z <= ZOOM_RANGE.max; z += 0.25) {
    assert.ok(pulled(z) >= last && pulled(z) < 1, `at ${z}`);
    last = pulled(z);
  }
  // the point is held to the figure as it stands: the picture cannot be taken off it
  for (const t of [0, 0.5, 1]) {
    const box = bounds(t);
    for (const p of [[-9, -9, -9], [9, 9, 9], [1.2, 0.4, 0.9], [1.2, 30, 0.2]]) {
      const held = heldIn(p, box);
      for (let k = 0; k < 3; k++) assert.ok(held[k] >= box[2 * k] && held[k] <= box[2 * k + 1], `${p} at ${t}`);
    }
    assert.deepEqual(heldIn([1.2, 0.4, 0.9], box), [1.2, 0.4, 0.9]);
  }
});

test("a narrow screen keeps the lifted covers in the picture, and zooms out to all of them", () => {
  const covers = partById("enclosure").pieces;
  assert.deepEqual(covers.filter(lifted).map((p) => p.key).sort(), ["hood", "lid_front", "lid_rear", "spine"]);
  const reach = (boxes, k) => [Math.min(...boxes.map((b) => b[2 * k])), Math.max(...boxes.map((b) => b[2 * k + 1]))];
  for (const t of STEPS) {
    // as high as the whole figure: the hood is inside what the camera frames, not behind the heading
    assert.equal(reach(innerBoxes(t), 2)[1], reach(pieceBoxes(t), 2)[1], `at ${t}`);
    // and across and front to back no more than the assemblies with every cover where it sat,
    // so the insides are drawn as large as they were
    const seated = PARTS.flatMap((p) => p.pieces.map((piece) => (p.id === "enclosure" ? piece.box : pieceBox(piece, t))));
    for (const k of [0, 1]) assert.deepEqual(reach(innerBoxes(t), k), reach(seated, k), `at ${t}, axis ${k}`);
  }
  assert.equal(widened(1), 0);
  assert.equal(widened(3), 0);
  assert.equal(widened(ZOOM_RANGE.min), 1);
  assert.ok(widened(0.75) > 0 && widened(0.75) < 1);
});

// --- the index numbers -----------------------------------------------------

test("index numbers stand clear of one another and inside the sheet", () => {
  const sheet = { width: 390, height: 440, keep: [20, 90, 20, 20] };
  const middle = { x: 195, y: 250 };
  // fifteen leaders ending in a tight knot, two of them on the very same point
  const points = PARTS.map((_, i) => ({ x: 180 + (i % 4) * 9, y: 230 + Math.floor(i / 4) * 8 }));
  points[7] = { ...points[6] };
  const tags = place(points, middle, sheet);
  for (const [i, a] of tags.entries()) {
    assert.ok(a.x >= 20 && a.x <= 370 && a.y >= 90 && a.y <= 420, `number ${i + 1} at ${a.x}, ${a.y}`);
    for (const b of tags.slice(i + 1)) assert.ok(Math.hypot(a.x - b.x, a.y - b.y) >= APART - 6, `number ${i + 1}`);
  }
});

test("a part that is not shown gets no number, and the rest keep theirs", () => {
  const sheet = { width: 1100, height: 900, keep: [20, 20, 20, 20] };
  const tags = place([{ x: 300, y: 300 }, null, { x: 700, y: 500 }], { x: 500, y: 400 }, sheet);
  assert.equal(tags[1], null);
  assert.ok(tags[0].x < 300, "out from the middle, to the left");
  assert.ok(tags[2].x > 700, "out from the middle, to the right");
});

// --- the machine at work ---------------------------------------------------

const status = (at, more = {}) => ({ type: "status", at, program: null, title: null, runs: 3, busy: 0, queued: 0, ...more });
const war = (more = {}) => ({
  type: "gtw_state", phase: "running", defcon: 2, clock: "00:10", targets: 0, impact: "21 MIN", status: "PLAYING",
  scenario: "USSR FIRST STRIKE", code: 4, arsenal: { us: 20, su: 13 }, missiles: [], ...more,
});

test("with nothing said, nothing is marked as working", () => {
  assert.equal(workingFor(null, null), AT_REST);
  assert.deepEqual(AT_REST.parts, []);
  assert.equal(AT_REST.code, null);
});

test("the part that is marked is the one doing the work", () => {
  for (const id of ["communications", "symbolic-processor", "main-processor", "parallel-bank", "disks", "code-search"]) {
    assert.ok(partById(id), id);
  }
  assert.deepEqual(workingFor(status("joshua"), null).parts, ["communications", "symbolic-processor"]);
  assert.deepEqual(workingFor(status("front-door"), null).parts, ["communications", "main-processor"]);
  assert.deepEqual(workingFor(status("game"), null).parts, ["communications", "main-processor"]);
  const fighting = workingFor(status("game", { program: "gtw" }), war());
  for (const id of ["main-processor", "parallel-bank", "disks", "code-search"]) assert.ok(fighting.parts.includes(id), id);
  assert.ok(!fighting.parts.includes("symbolic-processor"));
});

test("the code search holds nine characters while the war runs and finds the tenth when it is over", () => {
  assert.equal(workingFor(null, war({ code: 4 })).code, 4);
  assert.equal(workingFor(null, war({ code: 12 })).code, 9);
  assert.equal(workingFor(null, war({ status: "NO-WIN", phase: "no-win" })).code, 10);
  assert.equal(workingFor(null, war({ phase: "selecting" })).code, null);
  assert.equal(workingFor(status("joshua"), null).code, null);
});
