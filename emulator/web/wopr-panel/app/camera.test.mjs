// The camera's walk round the machine: all the way round with no stop, never
// inside the cabinet, never through a wall, the floor, the ceiling, the racks
// or the handrail, and never jumping.

import test from "node:test";
import assert from "node:assert/strict";
import { CABINET, CLEAR, HANDRAIL, ROOM, TILT, station, view } from "./camera.ts";

const ZOOMS = Array.from({ length: 21 }, (_, i) => i / 20);
const TILTS = Array.from({ length: 16 }, (_, i) => TILT.min + ((TILT.max - TILT.min) * i) / 15);
const DEG = Math.PI / 180;

/** How far outside a box a point is (negative: that far inside). */
function outside(p, box) {
  const d = [0, 1, 2].map((k) => Math.max(box.min[k] - p[k], p[k] - box.max[k]));
  const out = Math.hypot(...d.map((v) => Math.max(0, v)));
  return out > 0 ? out : Math.max(...d);
}

test("with no turn the camera is the scene's own: the film's three-quarter view and the two closer ones", () => {
  for (const zoom of ZOOMS) {
    const s = station(zoom);
    const v = view(zoom, 0, 0);
    for (let k = 0; k < 3; k++) {
      assert.ok(Math.abs(v.cam[k] - s.cam[k]) < 1e-9, `zoom ${zoom}: camera moved`);
      assert.ok(Math.abs(v.look[k] - s.look[k]) < 1e-9, `zoom ${zoom}: aim moved`);
    }
    assert.equal(v.hfov, s.hfov);
  }
});

test("for any turn, tilt and zoom the camera is outside the cabinet and inside the room", () => {
  const slack = 1e-6;
  for (const zoom of ZOOMS) {
    for (const tilt of TILTS) {
      for (let deg = -360; deg <= 360; deg += 2) {
        const { cam, look } = view(zoom, deg * DEG, tilt);
        const where = `zoom ${zoom} turn ${deg} tilt ${tilt.toFixed(2)}: camera at ${cam.map((v) => v.toFixed(2))}`;
        assert.ok(outside(cam, CABINET) >= CLEAR - slack, `${where} is in the cabinet`);
        assert.ok(-outside(cam, ROOM) >= CLEAR - slack, `${where} is out of the room`);
        for (const rail of HANDRAIL) assert.ok(outside(cam, rail) >= CLEAR - slack, `${where} is in the handrail`);
        // and it looks at the machine, not past it
        assert.ok(outside(look, CABINET) < 0, `${where} looks away from the machine`);
      }
    }
  }
});

test("the turn has no stop: the camera goes all the way round the machine, always the same way", () => {
  for (const zoom of ZOOMS) {
    for (const tilt of [0, 0.5, 1.0]) {
      let before = null;
      let total = 0;
      for (let deg = 0; deg <= 360; deg += 1) {
        // which side of what it looks at the camera is on
        const { cam, look } = view(zoom, deg * DEG, tilt);
        const bearing = Math.atan2(cam[0] - look[0], cam[2] - look[2]);
        if (before !== null) {
          let step = bearing - before;
          step -= 2 * Math.PI * Math.round(step / (2 * Math.PI));
          assert.ok(step > 0, `zoom ${zoom} tilt ${tilt} turn ${deg}: the camera went back by ${-step}`);
          total += step;
        }
        before = bearing;
      }
      assert.ok(Math.abs(total - 2 * Math.PI) < 1e-6, `zoom ${zoom}: went ${total / DEG} degrees round`);
    }
  }
});

test("a whole turn ends where it began, behind the machine as well as in front", () => {
  for (const zoom of ZOOMS) {
    for (const deg of [0, 20, 90, 179.9, 180, 180.1, 270]) {
      const a = view(zoom, deg * DEG, 0.2);
      const b = view(zoom, (deg + 360) * DEG, 0.2);
      const c = view(zoom, (deg - 720) * DEG, 0.2);
      for (let k = 0; k < 3; k++) {
        assert.ok(Math.abs(a.cam[k] - b.cam[k]) < 1e-6);
        assert.ok(Math.abs(a.cam[k] - c.cam[k]) < 1e-6);
      }
    }
  }
});

test("the camera never jumps: a small move of the hand is a small move of the camera", () => {
  const apart = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]);
  for (const zoom of ZOOMS) {
    for (const tilt of TILTS) {
      let before = view(zoom, -200 * DEG, tilt);
      for (let deg = -199.5; deg <= 200; deg += 0.5) {
        const now = view(zoom, deg * DEG, tilt);
        // half a degree at five metres is under five centimetres; allow for
        // the camera coming in or going out as it turns
        assert.ok(apart(now.cam, before.cam) < 0.09, `zoom ${zoom} tilt ${tilt.toFixed(2)} turn ${deg}: camera jumped ${apart(now.cam, before.cam)}`);
        assert.ok(apart(now.look, before.look) < 0.02, `zoom ${zoom} tilt ${tilt.toFixed(2)} turn ${deg}: aim jumped`);
        assert.ok(Math.abs(now.hfov - before.hfov) < 0.5, `zoom ${zoom} tilt ${tilt.toFixed(2)} turn ${deg}: lens jumped`);
        before = now;
      }
    }
  }
  for (const zoom of ZOOMS) {
    for (let deg = -180; deg < 180; deg += 15) {
      let before = view(zoom, deg * DEG, TILT.min);
      for (let tilt = TILT.min + 0.01; tilt <= TILT.max; tilt += 0.01) {
        const now = view(zoom, deg * DEG, tilt);
        assert.ok(apart(now.cam, before.cam) < 0.09, `zoom ${zoom} turn ${deg} tilt ${tilt.toFixed(2)}: camera jumped ${apart(now.cam, before.cam)}`);
        before = now;
      }
    }
  }
  for (let deg = -180; deg < 180; deg += 15) {
    for (const tilt of TILTS) {
      let before = view(0, deg * DEG, tilt);
      for (let zoom = 0.005; zoom <= 1; zoom += 0.005) {
        const now = view(zoom, deg * DEG, tilt);
        assert.ok(apart(now.cam, before.cam) < 0.09, `turn ${deg} tilt ${tilt.toFixed(2)} zoom ${zoom.toFixed(3)}: camera jumped ${apart(now.cam, before.cam)}`);
        before = now;
      }
    }
  }
});

test("a drag up and down goes from looking up at the machine to looking down on its top", () => {
  for (const zoom of [0, 0.55, 1]) {
    for (const deg of [0, 90, 180, 270]) {
      const low = view(zoom, deg * DEG, TILT.min);
      const high = view(zoom, deg * DEG, TILT.max);
      // (far out on the right the camera is held up over the handrail)
      if (low.cam[0] < 2) assert.ok(low.cam[1] < low.look[1], `zoom ${zoom} turn ${deg}: lowest camera at ${low.cam[1]}`);
      assert.ok(high.cam[1] > CABINET.max[1] + 0.5, `zoom ${zoom} turn ${deg}: highest camera at ${high.cam[1]}`);
    }
  }
  // from the far view the camera gets down to knee height
  assert.ok(view(0, 0, TILT.min).cam[1] < 0.5);
});

test("behind the machine, moving in and out goes straight in and out", () => {
  const bearing = (zoom) => {
    const { cam } = view(zoom, Math.PI, 0);
    return Math.atan2(cam[0], cam[2]);
  };
  for (const zoom of ZOOMS) assert.ok(Math.abs(bearing(zoom) - bearing(0)) < 1e-9);
});

test("where the room brings the camera in, the lens opens, and nowhere else", () => {
  for (const zoom of ZOOMS) {
    for (const tilt of TILTS) {
      for (let deg = -180; deg < 180; deg += 5) {
        const { hfov } = view(zoom, deg * DEG, tilt);
        assert.ok(hfov >= station(zoom).hfov - 1e-9 && hfov <= 76 + 1e-9, `zoom ${zoom} turn ${deg}: ${hfov} degrees`);
      }
    }
  }
  // behind the machine the racks are nearer than the far walk
  assert.ok(view(0, 215 * DEG, 0).hfov > station(0).hfov + 5);
  // close to, the room is never in the way
  assert.equal(view(1, Math.PI, 0).hfov, station(1).hfov);
});
