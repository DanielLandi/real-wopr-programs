// The line monitor lights from reports only: every lamp and meter here is
// driven by a frame a surface said it carried, and goes dark without one.

import test from "node:test";
import assert from "node:assert/strict";
import { LAMP_MS, LineMonitor, METER_MS, profileLabel } from "./lines.ts";

const report = (over) => ({ v: 1, line: "home-terminal:1", surface: "home-terminal", room: "QRS789", event: "rx", ...over });

test("nothing heard, nothing lit", () => {
  const m = new LineMonitor("QRS789");
  for (const s of Object.values(m.read(1000))) {
    assert.deepEqual(s, { carrier: false, fromEnd: false, fromWopr: false, cps: 0, profile: null });
  }
});

test("a character from the W.O.P.R. lights its lamp, for a moment", () => {
  const m = new LineMonitor("QRS789");
  assert.equal(m.hear(report({ kind: "output", chars: 1, profile: "dialup-220" }), 100), true);
  const lit = m.read(100).phone;
  assert.equal(lit.fromWopr, true);
  assert.equal(lit.fromEnd, false);
  assert.equal(lit.carrier, true, "a frame is proof of carrier");
  assert.equal(lit.profile, "220 BAUD");
  assert.equal(m.read(100 + LAMP_MS).phone.fromWopr, false);
  assert.equal(m.read(100 + LAMP_MS).phone.carrier, true, "carrier stays until the line closes");
});

test("David's keystrokes light his end; the meter counts both ways over a second", () => {
  const m = new LineMonitor("QRS789");
  m.hear(report({ event: "tx", kind: "input", chars: 10 }), 0);
  for (let i = 0; i < 22; i++) m.hear(report({ kind: "output", chars: 1 }), 500 + i * 45);
  const s = m.read(500 + 21 * 45);
  assert.equal(s.phone.fromEnd, false);
  assert.equal(s.phone.cps, 22, "the keystrokes left the window");
  assert.equal(m.read(0).phone.fromEnd, true);
  assert.equal(m.read(500 + 21 * 45 + METER_MS).phone.cps, 0);
});

test("other rooms, other surfaces and the cabinet's own link are not drawn", () => {
  const m = new LineMonitor("QRS789");
  assert.equal(m.hear(report({ room: "ABC234" }), 0), false);
  assert.equal(m.hear(report({ room: null }), 0), false);
  assert.equal(m.hear(report({ surface: "wopr-panel" }), 0), false);
  assert.equal(m.hear({ nonsense: true }, 0), false);
  const s = m.read(0);
  assert.equal(Object.values(s).some((l) => l.carrier || l.cps), false);
});

test("each line follows its own surface, and closes when its links do", () => {
  const m = new LineMonitor(null);
  m.hear(report({ room: null, surface: "norad-bigboard", line: "a", event: "open" }), 0);
  m.hear(report({ room: null, surface: "norad-bigboard", line: "b", event: "open" }), 0);
  m.hear(report({ room: null, surface: "norad-terminal", line: "c", event: "rx", chars: 40, profile: "leased-9600" }), 0);
  let s = m.read(10);
  assert.equal(s.wall.carrier, true);
  assert.equal(s.operator.profile, "9600 BAUD");
  assert.equal(s.operator.cps, 40);
  assert.equal(s.phone.carrier, false);
  m.hear(report({ room: null, surface: "norad-bigboard", line: "a", event: "close" }), 20);
  assert.equal(m.read(20).wall.carrier, true, "a second wall is still on the line");
  m.hear(report({ room: null, surface: "norad-bigboard", line: "b", event: "close" }), 30);
  assert.equal(m.read(30).wall.carrier, false);
});

test("the relay's profile names, read for people", () => {
  assert.equal(profileLabel("dialup-220"), "220 BAUD");
  assert.equal(profileLabel("leased-9600"), "9600 BAUD");
  assert.equal(profileLabel("internal-bus"), "BUS");
  assert.equal(profileLabel("off"), "UNPACED");
});
