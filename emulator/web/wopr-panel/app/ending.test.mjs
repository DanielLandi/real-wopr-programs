// The ending on the machine, walked with what a live exchange sent while
// `new tictactoe` / `0` played on the terminal beside it (a `make play` stack,
// 2026-11-30; the scene is cut down to two games and the ends of the sweep),
// and with the feed of a war played to NO-WIN on the same stack.

import test from "node:test";
import assert from "node:assert/strict";
import { CLOSING_LINES, Director, ENDING_WAIT, cues, endingAt, ownEnding } from "./ending.ts";
import { FeedAssembler, FEED_PREFIX, SCENE_PREFIX, parseScene } from "./feed.ts";
import { machineState, watching, VIEW } from "./machine.ts";
import { winner } from "./selfplay.ts";

const SCENE = {
  type: "scene", char_ms: 45.455, lead_ms: 700,
  events: [
    { at: 0, what: "TTT", arg: "........." }, { at: 20, what: "TTT", arg: "X........" },
    { at: 40, what: "TTT", arg: "X...O...." }, { at: 60, what: "TTT", arg: "XX..O...." },
    { at: 80, what: "TTT", arg: "XXO.O...." }, { at: 100, what: "TTT", arg: "XXO.O.X.." },
    { at: 120, what: "TTT", arg: "XXOOO.X.." }, { at: 140, what: "TTT", arg: "XXOOOXX.." },
    { at: 160, what: "TTT", arg: "XXOOOXXO." }, { at: 180, what: "TTT", arg: "XXOOOXXOX" },
    { at: 240, what: "TTT", arg: "........." }, { at: 252, what: "TTT", arg: ".X......." },
    { at: 264, what: "TTT", arg: "OX......." }, { at: 276, what: "TTT", arg: "OX.X....." },
    { at: 288, what: "TTT", arg: "OX.XO...." }, { at: 300, what: "TTT", arg: "OX.XO...X" },
    { at: 312, what: "TTT", arg: "OXOXO...X" }, { at: 324, what: "TTT", arg: "OXOXO.X.X" },
    { at: 336, what: "TTT", arg: "OXOXO.XOX" }, { at: 348, what: "TTT", arg: "OXOXOXXOX" },
    { at: 384, what: "TTT", arg: "........." },
    { at: 754, what: "STRATEGY", arg: "1 USSR FIRST STRIKE" }, { at: 766, what: "NONE", arg: "1" },
    { at: 778, what: "STRATEGY", arg: "2 U.S. FIRST STRIKE" }, { at: 790, what: "NONE", arg: "2" },
    { at: 802, what: "STRATEGY", arg: "3 NATO / WARSAW PACT" }, { at: 814, what: "NONE", arg: "3" },
    { at: 1121, what: "STRATEGY", arg: "156 UGANDA OFFENSIVE" }, { at: 1121, what: "NONE", arg: "156" },
    { at: 1122, what: "STRATEGY", arg: "157 CASPIAN DEFENCE" }, { at: 1122, what: "NONE", arg: "157" },
    { at: 1123, what: "VERDICT", arg: "" }, { at: 1211, what: "DARK", arg: "" },
    { at: 1300, what: "GREETING", arg: "" },
  ],
};
const HELLO = { type: "scene", char_ms: 45.455, lead_ms: 700, events: [{ at: 1, what: "HELLO", arg: "" }] };

/** One feed message as the exchange sent it during the war (gtwfeed.py). */
function feed(defcon, impact, extra = {}) {
  return {
    type: "gtw_state", phase: "running", defcon, clock: "00:09", targets: 0, impact,
    status: "PLAYING", scenario: "USSR FIRST STRIKE", missiles: [{ from: [36, 54], to: [-115, 36], progress: 0.4 }],
    ...extra,
  };
}
const NO_WIN = feed(1, null, { phase: "no-win", status: "NO-WIN", targets: 42, missiles: [] });
const CHOSEN = feed(5, null, { phase: "idle", clock: "--:--", missiles: [] });

test("the scene message survives the wire as the feed does", () => {
  const line = SCENE_PREFIX + JSON.stringify(SCENE);
  assert.deepEqual(parseScene(line), SCENE);
  const assembler = new FeedAssembler();
  let got = null;
  for (let i = 0; i < line.length; i += 8) {
    got = assembler.pushAny({ kind: "output", payload: line.slice(i, i + 8), eom: i + 8 >= line.length }) ?? got;
  }
  assert.deepEqual(got, SCENE);
  assert.equal(assembler.pushAny({ kind: "output", payload: FEED_PREFIX + JSON.stringify(NO_WIN), eom: true }).type, "gtw_state");
  assert.equal(parseScene(SCENE_PREFIX + "{"), null);
});

test("the machine plays the terminal's ending beat for beat", () => {
  const cs = cues(SCENE);
  assert.equal(endingAt(cs, -0.1), null, "before the first beat");
  // the board on the terminal, as it stood after each move
  assert.deepEqual(endingAt(cs, 0), { stage: "ttt", board: Array(9).fill(" ") });
  assert.deepEqual(endingAt(cs, 2), { stage: "ttt", board: ["X", " ", " ", " ", "O", " ", " ", " ", " "] });
  const draw = endingAt(cs, 8.5);
  assert.equal(draw.board.join(""), "XXOOOXXOX");
  assert.equal(winner(draw.board), null, "the terminal's game was a draw");
  assert.deepEqual(endingAt(cs, 11), { stage: "ttt", board: Array(9).fill(" ") }, "the next game starts clean");
  // the sweep: a strategy is named, then decided
  assert.deepEqual(endingAt(cs, 34.5), { stage: "sweep", name: "USSR FIRST STRIKE", none: false });
  assert.deepEqual(endingAt(cs, 35), { stage: "sweep", name: "USSR FIRST STRIKE", none: true });
  assert.deepEqual(endingAt(cs, 36.8), { stage: "sweep", name: "NATO / WARSAW PACT", none: false });
  assert.deepEqual(endingAt(cs, 51.02), { stage: "sweep", name: "CASPIAN DEFENCE", none: true });
  assert.deepEqual(endingAt(cs, 52), { stage: "verdict" });
  assert.deepEqual(endingAt(cs, 56), { stage: "dark" });
  // greeted, the machine waits in silence for the professor
  assert.equal(endingAt(cs, 60), null);
});

test("what it learned is typed on, held, and then the readout is done", () => {
  const cs = cues(HELLO);
  assert.deepEqual(endingAt(cs, 0.05), { stage: "closing", lines: [] });
  const early = endingAt(cs, 0.05 + 10 / 22);
  assert.deepEqual(early.lines, ["A STRANGE "]);
  const whole = endingAt(cs, 5);
  assert.deepEqual(whole.lines, [...CLOSING_LINES]);
  assert.deepEqual(endingAt(cs, 30).lines, [...CLOSING_LINES], "the lines did not stay up");
  assert.equal(endingAt(cs, 60), null);
});

test("a war played to NO-WIN holds the code until the terminal plays the ending", () => {
  const d = new Director();
  assert.deepEqual(d.show(0, null, 0), { mode: "idle" });
  assert.equal(d.show(1, feed(4, "27 MIN"), 0).mode, "war");
  assert.equal(d.show(20, feed(1, "03 MIN"), 0).mode, "war");
  assert.equal(d.show(30, NO_WIN, 0).mode, "held");
  assert.equal(d.show(60, NO_WIN, 1).mode, "held", "the code did not hold while the player read the war's end");
  // the player's next line: the scene arrives, and starts after the line's lead
  d.scene(SCENE, 61);
  assert.equal(d.show(61.2, NO_WIN, 0).mode, "held");
  assert.deepEqual(d.show(61.8, NO_WIN, 0), { mode: "ending", ending: { stage: "ttt", board: Array(9).fill(" ") }, beats: 1 });
  assert.equal(d.show(61.7 + 52, NO_WIN, 0).ending.stage, "verdict");
  // greeted: the war's last frame is still being relayed, and is not a game
  assert.deepEqual(d.show(61.7 + 60, NO_WIN, 0), { mode: "idle" });
  assert.deepEqual(d.show(61.7 + 400, NO_WIN, 0), { mode: "idle" });
  // the professor answers
  d.scene(HELLO, 500);
  assert.equal(d.show(503, NO_WIN, 0).ending.stage, "closing");
  // a new game outranks the closing lines
  assert.equal(d.show(504, feed(4, "27 MIN"), 0).mode, "war");
});

test("tic-tac-toe with nobody playing needs no war before it", () => {
  const d = new Director();
  d.scene(SCENE, 10);
  assert.equal(d.show(10.2, null, 0).mode, "idle");
  assert.equal(d.show(13, null, 0).ending.stage, "ttt");
});

test("an old war still being relayed does not flash up while a scene's line starts", () => {
  // seen on a live stack: a finished war in the room, then `new tictactoe` / `0`
  const d = new Director();
  assert.deepEqual(d.show(9, NO_WIN, 0), { mode: "idle" });
  d.scene(SCENE, 10);
  assert.deepEqual(d.show(10.3, NO_WIN, 0), { mode: "idle" }, "the old war's code came up during the line's lead");
  assert.equal(d.show(10.8, NO_WIN, 0).ending.stage, "ttt");
  // and the same for the professor's answer, a minute and a half later
  d.scene(HELLO, 100);
  assert.deepEqual(d.show(100.3, NO_WIN, 0), { mode: "idle" });
  assert.equal(d.show(101, NO_WIN, 0).ending.stage, "closing");
});

test("a finished war still being relayed when the page opens is not a game", () => {
  const d = new Director();
  for (const t of [0, 2.5, 5, 200]) assert.deepEqual(d.show(t, NO_WIN, 0), { mode: "idle" });
  assert.equal(watching(d.show(201, CHOSEN, 0)), false, "a game chosen and not begun hides the demo");
});

test("if the terminal never plays the ending, the machine plays its own, once", () => {
  const d = new Director();
  d.show(0, feed(1, "03 MIN"), 0);
  assert.equal(d.show(1, NO_WIN, 0).mode, "held");
  assert.equal(d.show(ENDING_WAIT, NO_WIN, 0).mode, "held");
  const begun = d.show(ENDING_WAIT + 1.5, NO_WIN, 0);
  assert.equal(begun.ending.stage, "ttt");
  const own = ownEnding();
  const length = own[own.length - 1].t;
  assert.ok(length > 30 && length < 70, `the machine's own ending runs ${length.toFixed(0)} s`);
  assert.deepEqual(d.show(ENDING_WAIT + 1.5 + length + 1, NO_WIN, 0), { mode: "idle" });
  assert.deepEqual(d.show(ENDING_WAIT + 400, NO_WIN, 0), { mode: "idle" }, "the ending played twice");
});

test("a war that ended and then left the room earns nothing", () => {
  const d = new Director();
  d.show(0, feed(1, "03 MIN"), 0);
  assert.equal(d.show(1, NO_WIN, 0).mode, "held");
  // the player starts something else: the war's frames stop coming
  assert.deepEqual(d.show(30, NO_WIN, 20), { mode: "idle" });
  assert.deepEqual(d.show(200, NO_WIN, 190), { mode: "idle" });
});

test("the machine's own ending has every beat in the film's order, and every game a draw", () => {
  const own = ownEnding();
  for (let i = 1; i < own.length; i++) assert.ok(own[i].t >= own[i - 1].t, `beat ${i} is out of order`);
  const order = own.map((c) => c.what).filter((w, i, all) => w !== all[i - 1]);
  assert.deepEqual(order.filter((w) => w !== "STRATEGY" && w !== "NONE"), ["TTT", "VERDICT", "DARK", "HELLO", "END"]);
  const boards = own.filter((c) => c.what === "TTT").map((c) => c.arg);
  const finals = boards.filter((b, i) => !b.includes(".") || boards[i + 1] === ".........");
  assert.equal(finals.filter((b) => !b.includes(".")).length, 9, "nine games played to the end");
  for (const b of finals) assert.equal(winner([...b].map((c) => (c === "." ? " " : c))), null, `${b} has a winner`);
  const names = own.filter((c) => c.what === "STRATEGY").length;
  assert.equal(own.filter((c) => c.what === "NONE").length, names, "a strategy was left undecided");
});

test("a live war on the machine: countdown to first impact, then the code, then it holds", () => {
  // phase, DEFCON and time to impact as the exchange sent them, a message every 2.5 s
  const war = [
    [CHOSEN, "idle"], [feed(4, "27 MIN"), "time"], [feed(3, "24 MIN"), "time"], [feed(2, "21 MIN"), "time"],
    [feed(2, "03 MIN"), "time"], [feed(1, "06 MIN", { targets: 1, code: 9 }), "code"], [feed(1, "03 MIN", { targets: 40, code: 9 }), "code"],
  ];
  const d = new Director();
  let density = 0;
  war.forEach(([message, view], i) => {
    const state = machineState(d.show(i * 2.5, message, 0), 0);
    assert.equal(state.readout.view, view, `message ${i}`);
    assert.ok(state.density >= density, `the lamps thinned at message ${i}`);
    density = state.density;
  });
  // Between the exchange's whole minutes the countdown runs on, at the war's
  // pace and no further than the next tick's (machine.test.mjs).
  const c = new Director();
  c.show(0, feed(2, "21 MIN"), 0);
  const counting = machineState(c.show(1.3, feed(2, "21 MIN"), 1.3), 0);
  assert.equal(counting.readout.view, "time");
  assert.ok(counting.readout.impact < "21:00" && counting.readout.impact >= "18:00", counting.readout.impact);
  assert.equal(counting.view, VIEW.countdown);
  // At DEFCON 1 the code is up with what the game has found: nine, the last
  // character still hunted while the war runs.
  const hunting = machineState(d.show(17.5, feed(1, "03 MIN", { targets: 40, code: 9 }), 0), 0);
  assert.deepEqual(hunting.readout, { view: "code", locked: 9 });
  const held = machineState(d.show(20, NO_WIN, 0), 0);
  assert.deepEqual(held.readout, { view: "code", locked: 10 });
  assert.equal(held.aborted, true);
  assert.equal(held.view, VIEW.machine, "the war over, the camera shows the whole machine racing");
});

test("in the ending the lamps race, stop with the dark, and idle while it speaks", () => {
  const racing = machineState({ mode: "ending", ending: { stage: "ttt", board: Array(9).fill(" ") } }, 0);
  const idle = machineState({ mode: "idle" }, 0);
  assert.ok(racing.density > idle.density && racing.aborted);
  const dark = machineState({ mode: "ending", ending: { stage: "dark" } }, 0);
  assert.deepEqual(dark.readout, { view: "idle" });
  assert.equal(dark.still, true);
  const closing = machineState({ mode: "ending", ending: { stage: "closing", lines: ["A STRANGE GAME."] } }, 0);
  assert.equal(closing.still, false);
  assert.equal(closing.density, idle.density);
  assert.equal(closing.view, VIEW.readout);
});

// ---- a room played as the real world

const realRoom = (over = {}) => ({ type: "room", mode: "real", climax: false, war: "off", ...over });
const warFeed = { type: "gtw_state", phase: "running", defcon: 3, clock: "00:06", targets: 0,
                  impact: "24 MIN", status: "PLAYING", scenario: "X", missiles: [] };

test("the real world: the machine follows only a war a terminal is on, and plays no ending of its own", () => {
  const d = new Director();
  d.played(realRoom());
  assert.equal(d.show(1, warFeed, 0.5).mode, "idle", "a war nobody's terminal is on");
  d.played(realRoom({ war: "on" }));
  assert.equal(d.show(2, warFeed, 0.5).mode, "war");
  d.played(realRoom({ war: "left" }));
  assert.equal(d.show(3, warFeed, 0.5).mode, "idle", "he hung up");
  for (const t of [50, 100, 200, 400]) assert.equal(d.show(t, warFeed, 0.5).mode, "idle");
});

test("the last act holds the machine on the code until the terminal's ending takes over", () => {
  const d = new Director();
  d.played(realRoom({ climax: true }));
  assert.equal(d.show(1, null, Infinity).mode, "climax");
  assert.equal(d.show(900, warFeed, 0.5).mode, "climax", "a war in the room does not take it back");
  const scene = { type: "scene", char_ms: 1000 / 22, lead_ms: 700,
                  events: [{ at: 0, what: "TTT", arg: "........." }, { at: 44, what: "DARK", arg: "" },
                           { at: 66, what: "GREETING", arg: "" }] };
  d.scene(scene, 900);
  d.played(realRoom());
  assert.equal(d.show(900.3, null, Infinity).mode, "climax", "the line has not started");
  assert.equal(d.show(901, null, Infinity).mode, "ending");
  assert.equal(d.show(950, null, Infinity).mode, "idle");
});

test("the beats that are the wall's alone do not take the machine off the ending", () => {
  // The scene as the exchange sends it today: the code found, and each
  // strategy's strike leaving and its maps going dark, for the wall's maps.
  const scene = {
    type: "scene", char_ms: 50, lead_ms: 0,
    events: [
      { at: 0, what: "TTT", arg: "XXOOOXXOX" }, { at: 20, what: "CODE", arg: "" },
      { at: 40, what: "STRATEGY", arg: "1 USSR FIRST STRIKE" }, { at: 50, what: "LAUNCH", arg: "1" },
      { at: 100, what: "NONE", arg: "1" }, { at: 120, what: "CLEAR", arg: "2" },
      { at: 140, what: "STRATEGY", arg: "2 U.S. FIRST STRIKE" }, { at: 150, what: "LAUNCH", arg: "2" },
      { at: 200, what: "NONE", arg: "2" }, { at: 220, what: "VERDICT", arg: "" },
    ],
  };
  const cs = cues(scene);
  assert.deepEqual(endingAt(cs, 1.5), { stage: "code" });
  assert.deepEqual(endingAt(cs, 3), { stage: "sweep", name: "USSR FIRST STRIKE", none: false }, "its strike is away");
  assert.deepEqual(endingAt(cs, 6.5), { stage: "sweep", name: "USSR FIRST STRIKE", none: true }, "the maps are dark");
  assert.deepEqual(endingAt(cs, 8), { stage: "sweep", name: "U.S. FIRST STRIKE", none: false });
  // The whole code is on the readout when it is found.
  const found = machineState({ mode: "ending", ending: { stage: "code" } }, 0);
  assert.deepEqual([found.readout, found.view], [{ view: "code", locked: 10 }, VIEW.readout]);
  // And a director that has started the scene stays on it all the way.
  const d = new Director();
  d.scene(scene, 0);
  for (let t = 0; t <= 11; t += 0.25) assert.equal(d.show(t, null, 0).mode, "ending", `at ${t}s`);
});
