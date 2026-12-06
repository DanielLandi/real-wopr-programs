// What the machine shows when the exchange says what it is doing (feed.ts
// `MachineStatus`): the readout names the program between wars and keeps the
// film's layout during one; the lamps step on program runs in the program's
// patterns; the bars are the arsenals and the clusters the missiles in the
// air or the board. And an exchange that says nothing gets the machine as it
// always was.

import test from "node:test";
import assert from "node:assert/strict";
import { DEMO_PRELUDE, DEMO_WAR, demoShow, demoStatus } from "./demo.ts";
import { Director, beatsAt, ownEnding } from "./ending.ts";
import { FAMILY, FLOOR_MS, PATTERN_ONLY, stepMs } from "./lamps.ts";
import { inFlight, machineState } from "./machine.ts";

const status = (at, program = null, more = {}) => ({
  type: "status", at, program, title: program === "gtw" ? "GLOBAL THERMONUCLEAR WAR" : program === "tictactoe" ? "TIC-TAC-TOE" : null,
  runs: 12, busy: 0, queued: 0, ...more,
});

const US = [-101, 47];
const SU = [37, 55];
function feed(defcon, more = {}) {
  return {
    type: "gtw_state", phase: "running", defcon, clock: "00:10", targets: 0, impact: "21 MIN",
    status: "PLAYING", scenario: "USSR FIRST STRIKE", code: 3, arsenal: { us: 20, su: 13 },
    missiles: [
      { from: US, to: SU, progress: 0.2 }, { from: US, to: SU, progress: 0.7 },
      { from: SU, to: US, progress: 0.5 }, { from: SU, to: US, progress: 1 },
    ],
    ...more,
  };
}

const SHOWS = [
  { mode: "idle" },
  { mode: "war", feed: feed(3, { phase: "selecting", missiles: [] }), age: 0 },
  { mode: "war", feed: feed(3), age: 1 },
  { mode: "war", feed: feed(1), age: 0 },
  { mode: "held", feed: feed(1, { status: "NO-WIN" }) },
  { mode: "climax" },
  { mode: "ending", ending: { stage: "ttt", board: ["X", " ", " ", " ", "O", " ", " ", " ", " "] }, beats: 4 },
  { mode: "ending", ending: { stage: "sweep", name: "U.S. FIRST STRIKE", none: false }, beats: 30 },
  { mode: "ending", ending: { stage: "dark" }, beats: 40 },
  { mode: "ending", ending: { stage: "closing", lines: ["A STRANGE GAME."] }, beats: 40 },
];

test("an exchange that says nothing gets the machine as it always was", () => {
  for (const show of SHOWS) {
    const state = machineState(show, 7);
    assert.deepEqual(state.lamps, PATTERN_ONLY, show.mode);
    assert.equal(state.pace, null, `${show.mode}: the lamps keep their DEFCON timer`);
    assert.notEqual(state.readout.view, "program", show.mode);
  }
  assert.deepEqual(machineState({ mode: "idle" }, 7).readout, { view: "idle" }, "idle, the readout is dark");
});

test("the readout names the program only when no war is on", () => {
  const joshua = status("joshua");
  assert.deepEqual(machineState({ mode: "idle" }, 0, status("front-door")).readout, { view: "program", name: "FRONT DOOR" });
  assert.deepEqual(machineState({ mode: "idle" }, 0, joshua).readout, { view: "program", name: "JOSHUA" });
  assert.deepEqual(machineState({ mode: "idle" }, 0, status("game", "tictactoe")).readout, { view: "program", name: "TIC-TAC-TOE" });
  // the war chosen but nothing in the air yet: still between wars
  const gtw = status("game", "gtw");
  assert.deepEqual(machineState(SHOWS[1], 0, gtw).readout, { view: "program", name: "GLOBAL THERMONUCLEAR WAR" });
  // the war on, the climax and the ending: the film's readout, exactly as told nothing
  for (const show of SHOWS.slice(2)) {
    assert.deepEqual(machineState(show, 0, gtw).readout, machineState(show, 0).readout, show.mode);
  }
  // nobody on the line, or the operators' console: dark
  assert.deepEqual(machineState({ mode: "idle" }, 0, status(null)).readout, { view: "idle" });
  assert.deepEqual(machineState({ mode: "idle" }, 0, status("norad-ops")).readout, { view: "idle" });
});

test("the lamps cycle the program's patterns, and step on its runs", () => {
  const family = (s) => machineState({ mode: "idle" }, 0, s).lamps.family;
  assert.equal(family(status("front-door")), FAMILY.frontDoor);
  assert.equal(family(status("joshua")), FAMILY.joshua);
  assert.equal(family(status("game", "gtw")), FAMILY.war);
  assert.equal(family(status("game", "tictactoe")), FAMILY.games);
  assert.equal(family(status(null)), FAMILY.frontDoor);
  // a war is the war's, whoever typed last; the ending is tic-tac-toe's
  assert.equal(machineState(SHOWS[2], 0, status("front-door")).lamps.family, FAMILY.war);
  assert.equal(machineState(SHOWS[6], 0, status("front-door")).lamps.family, FAMILY.games);

  const idle = machineState({ mode: "idle" }, 0, status("joshua", null, { runs: 31 }));
  assert.deepEqual(idle.pace, { source: "runs", count: 31, floorMs: FLOOR_MS });
  // during a war the floor is the DEFCON's pace, as fast as the lamps went before
  const war = machineState(SHOWS[3], 0, status("game", "gtw", { runs: 31 }));
  assert.deepEqual(war.pace, { source: "runs", count: 31, floorMs: stepMs(1, false) });
});

test("a busy exchange is brighter; a war busier than idle; idle no darker than before", () => {
  const quiet = machineState({ mode: "idle" }, 0, status("front-door"));
  const busy = machineState({ mode: "idle" }, 0, status("front-door", null, { busy: 2, queued: 1 }));
  assert.equal(quiet.density, machineState({ mode: "idle" }, 0).density);
  assert.ok(busy.density > quiet.density);
  assert.ok(machineState(SHOWS[2], 0, status("game", "gtw")).density > quiet.density);
});

test("the bars are the arsenals as the war goes, and empty at NO-WIN", () => {
  const gtw = status("game", "gtw");
  assert.deepEqual(machineState(SHOWS[2], 0, gtw).lamps.arsenal, { us: 20, su: 13 });
  const over = { mode: "war", feed: feed(1, { status: "NO-WIN", phase: "no-win" }), age: 0 };
  assert.deepEqual(machineState(over, 0, gtw).lamps.arsenal, { us: 0, su: 0 });
  assert.deepEqual(machineState(SHOWS[4], 0, gtw).lamps.arsenal, { us: 0, su: 0 }, "held: the war is over");
  // an older feed with no arsenals leaves the bars to their pattern
  assert.equal(machineState({ mode: "war", feed: feed(3, { arsenal: undefined }), age: 0 }, 0, gtw).lamps.arsenal, null);
  // no war: the bars do what they always did
  assert.equal(machineState({ mode: "idle" }, 0, gtw).lamps.arsenal, null);
});

test("the clusters count each side's missiles in the air, and show the board in the ending", () => {
  assert.deepEqual(inFlight(feed(3)), { us: 2, su: 1 }, "a missile that has landed is not in the air");
  assert.deepEqual(machineState(SHOWS[2], 0, status("game", "gtw")).lamps.eyes, { us: 2, su: 1 });
  const ttt = machineState(SHOWS[6], 0, status(null));
  assert.deepEqual(ttt.lamps.eyes, { board: SHOWS[6].ending.board });
  assert.equal(machineState(SHOWS[7], 0, status(null)).lamps.eyes, null, "the sweep: the clusters' own pattern");
});

test("in the ending the lamps step once for each beat of the machine's play", () => {
  const sweep = machineState(SHOWS[7], 0, status(null));
  assert.deepEqual(sweep.pace, { source: "beats", count: 30, floorMs: Infinity });
  const own = ownEnding();
  const strategies = own.filter((c) => c.what === "STRATEGY");
  // as the sweep quickens, so do the beats
  assert.equal(beatsAt(own, strategies[3].t) + 1, beatsAt(own, strategies[4].t));
  const d = new Director();
  d.show(0, feed(3), 0);
  d.show(1, feed(1, { status: "NO-WIN", phase: "no-win" }), 0);
  d.scene({ type: "scene", char_ms: 1000, lead_ms: 0, events: [
    { at: 1, what: "TTT", arg: "X........" }, { at: 2, what: "TTT", arg: "X...O...." },
    { at: 3, what: "STRATEGY", arg: "1 U.S. FIRST STRIKE" }, { at: 4, what: "NONE", arg: "1" },
  ] }, 10);
  assert.deepEqual([11.5, 12.5, 13.5, 14.5].map((t) => d.show(t, null, 99).beats), [1, 2, 3, 3]);
});

test("the demo walks the front door, Joshua and the war, and the machine says so", () => {
  const at = (s) => machineState(demoShow(s) ?? { mode: "idle" }, 0, demoStatus(s));
  assert.deepEqual(at(1).readout, { view: "program", name: "FRONT DOOR" });
  assert.deepEqual(at(4).readout, { view: "program", name: "JOSHUA" });
  assert.deepEqual(at(7).readout, { view: "program", name: "GLOBAL THERMONUCLEAR WAR" });
  assert.equal(at(DEMO_PRELUDE + 3).readout.view, "time");
  // the machine works: runs only rise, faster in the war
  let runs = -1;
  for (let s = 0; s < DEMO_PRELUDE + DEMO_WAR + 80; s += 0.5) {
    const now = demoStatus(s).runs;
    assert.ok(now >= runs, `runs fell at ${s}`);
    runs = now;
  }
  assert.ok(demoStatus(DEMO_PRELUDE + 10).runs - demoStatus(DEMO_PRELUDE + 9).runs >
    demoStatus(2).runs - demoStatus(1).runs);
  // the arsenals drain, missiles go up, and at NO-WIN the bars are empty
  const early = at(DEMO_PRELUDE + 4).lamps;
  const late = at(DEMO_PRELUDE + DEMO_WAR - 2).lamps;
  assert.ok(late.arsenal.us < early.arsenal.us && late.arsenal.su < early.arsenal.su);
  assert.ok(late.eyes.us > 0 && late.eyes.su > 0);
  assert.deepEqual(at(DEMO_PRELUDE + DEMO_WAR + 2).lamps.arsenal, { us: 0, su: 0 });
  // and it ends
  assert.equal(demoShow(DEMO_PRELUDE + DEMO_WAR + 200), null);
});
