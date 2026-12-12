// The wall's arc, walked without a browser: the loop it plays by itself,
// what a live game changes, and the ending a live game earns.

import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import {
  CODE,
  CODE_ORDER,
  CODE_SCREEN,
  DRAWN_GAMES,
  Director,
  FINALE_SECONDS,
  ENDING_WAIT_SECONDS,
  LOOP,
  SCENARIOS,
  SWEEP_CLEARS,
  SWEEP_STARTS,
  SWEEP_VERDICT_AT,
  T,
  TTT_LOCKED,
  closingLines,
  demoShow,
  huntPass,
  liveShow,
  programs,
  sweepAt,
  sweepTable,
  tttCells,
} from "./show.ts";
import { hasGlyph } from "./strokefont.ts";
import { US_CITIES as US_CITIES_FOR_TEST, NAMED_BASES as BASES_FOR_TEST } from "./places.ts";

const playing = (over = {}) => ({ defcon: 5, status: "PLAYING", missiles: [], ...over });

test("the loop runs the film's arc in order and comes back to peacetime", () => {
  const stages = [];
  for (let t = 0; t < LOOP; t++) {
    const { stage } = demoShow(t);
    if (stages.at(-1) !== stage) stages.push(stage);
  }
  // Dark twice: for a second once the code is found, and after the verdict.
  assert.deepEqual(stages, ["peace", "detect", "attack", "ttt", "dark", "sweep", "dark", "closing"]);
  assert.equal(demoShow(LOOP + 3).stage, "peace");
  assert.ok(LOOP >= 120 && LOOP <= 300, "the whole loop is a few minutes");
  assert.ok(T.attack < 60, "someone watching for a minute sees the attack begin");
});

test("DEFCON falls 5 to 1 through the attack and is back at 5 by the end", () => {
  const levels = [];
  for (let t = 0; t < LOOP; t++) {
    const { defcon } = demoShow(t);
    if (levels.at(-1) !== defcon) levels.push(defcon);
  }
  assert.deepEqual(levels, [5, 4, 3, 2, 1, 5]);
});

test("the launch code locks one character at a time and ends as the film's", () => {
  let last = 0;
  for (let t = T.attack; t < T.dark; t += 0.5) {
    const { locked } = demoShow(t);
    if (locked === null) continue;
    assert.ok(locked === last || locked === last + 1, `locked jumped at ${t}`);
    last = locked;
  }
  assert.equal(last, 10);
  assert.equal(demoShow(T.found - 0.5).locked, 9, "one character still hunted near the end of the tic-tac-toe");
  assert.equal(demoShow(T.found).locked, 10, "then the whole code");
  assert.equal(demoShow(T.sweep).locked, 10, "and through the sweep");
  assert.equal(demoShow(T.sweep).code, CODE);
  assert.equal(CODE, "CPE1704TKS");
});

/** When each character locked, in seconds, from a run of (time, locked). */
const lockTimes = (from, to, lockedAt) => {
  const times = [];
  for (let t = from; t <= to; t += 0.05) {
    const locked = lockedAt(t);
    while (locked !== null && times.length < locked) times.push(t);
  }
  return times;
};

test("the last character is not hunted alone for longer than the others were", () => {
  const times = lockTimes(T.attack, T.sweep + 1, (t) => demoShow(t).locked);
  assert.equal(times.length, 10);
  const waits = times.slice(1).map((t, n) => t - times[n]);
  const alone = waits.at(-1);
  assert.ok(alone <= Math.max(...waits.slice(0, -1)) + 0.1,
            `the last one cycles alone for ${alone.toFixed(1)} s, the others waited ${waits.slice(0, -1).map((w) => w.toFixed(1))}`);
  assert.equal(demoShow(T.ttt).locked, TTT_LOCKED, "tic-tac-toe starts on the film's legible frame");
});

/** What each position of the code screen showed, in order, from the frames
 *  `textAt` gives at 30 a second: a character counts once however many
 *  frames it is held for. */
const CODE_UP_AT_TEST = 56;
const shownBy = (from, to, textAt) => {
  const shown = [...CODE].map(() => []);
  for (let n = Math.ceil(from * 30); n <= to * 30; n++) {
    const text = textAt(n / 30);
    if (text === null) continue;
    [...text].forEach((c, i) => {
      if (shown[i].at(-1) !== c) shown[i].push(c);
    });
  }
  return shown;
};
const codeScreen = (show) => {
  const prog = programs(show)[CODE_SCREEN];
  return prog.k === "code" ? prog.text : null;
};
/** The hunt at the film's speed, as the owner asked: each position shows the
 *  right character only when it locks; never one character twice in a row;
 *  and counted back from the lock, every 35 characters it shows are the 35
 *  wrong ones each once (a pass), each pass in an order of its own, so the
 *  eye never catches a loop. `anchored`: passes end at the lock (a hunt whose
 *  lock is known); a live war's are not, and are checked as a whole. */
const assertHunted = (shown, where, anchored = true) => {
  shown.forEach((seen, i) => {
    assert.equal(seen.indexOf(CODE[i]), seen.length - 1,
                 `${where}: position ${i} showed ${CODE[i]} before it locked: ${seen.join("")}`);
    const tries = seen.slice(0, -1);
    if (!anchored) return;
    const passes = [];
    for (let end = tries.length; end > 0; end -= 35) passes.unshift(tries.slice(Math.max(0, end - 35), end).join(""));
    passes.forEach((pass, k) => {
      assert.equal(new Set(pass).size, pass.length, `${where}: position ${i} repeated a character within a pass: ${pass}`);
      if (pass.length === 35) assert.ok(!pass.includes(CODE[i]));
      if (k > 0 && pass.length === 35 && passes[k - 1].length === 35) {
        assert.notEqual(pass, passes[k - 1], `${where}: position ${i} went round in the same order twice: ${pass}`);
      }
    });
  });
};
/** How many times a second position `i` changes from `from` to `to`, seen
 *  120 times a second. */
const changesPerSecond = (from, to, i, textAt) => {
  let changes = 0;
  let was = null;
  for (let n = Math.ceil(from * 120); n < to * 120; n++) {
    const c = textAt(n / 120)?.[i];
    if (was !== null && c !== was) changes++;
    was = c;
  }
  return changes / (to - from);
};

test("the hunt's passes: each the 35 wrong characters once, a fresh order each, no character twice running", () => {
  CODE.split("").forEach((right, i) => {
    let before = null;
    for (let k = -40; k < 40; k++) {
      const pass = huntPass(i, k);
      assert.equal(pass.length, 35);
      assert.equal(new Set(pass).size, 35, `position ${i}, pass ${k}: ${pass}`);
      assert.ok(!pass.includes(right), `position ${i}, pass ${k} has the right character`);
      if (before !== null) {
        assert.notEqual(pass, before, `position ${i}: pass ${k} in the same order as the one before`);
        assert.notEqual(pass[0], before[34], `position ${i}: pass ${k} begins with the character the one before ended on`);
      }
      before = pass;
    }
  });
});

test("the loop's hunt runs at the film's speed and shows the right character only as it locks", () => {
  const shown = shownBy(T.attack, T.sweep, (t) => codeScreen(demoShow(t)));
  assertHunted(shown, "loop");
  // Every position is seen trying: the film's frame has the unfound ones moving.
  for (const seen of shown) assert.ok(seen.length >= 30, `only ${seen.length} characters: ${seen.join("")}`);
  // The last one, hunted alone at the end, is a blur: at least fifteen
  // changes a second, and in one or two passes.
  const last = CODE_ORDER[9];
  const times = lockTimes(T.attack, T.sweep + 1, (t) => demoShow(t).locked);
  const textAt = (t) => codeScreen(demoShow(t));
  const rate = changesPerSecond(T.found - 3, T.found - 0.02, last, textAt);
  assert.ok(rate >= 15 && rate <= 24, `the last position changes ${rate.toFixed(1)} times a second`);
  // Waiting, it never stands still: alone after the ninth lock it is already lively.
  const waiting = changesPerSecond(times[8], times[8] + 1, last, textAt);
  assert.ok(waiting >= 8, `just after the ninth lock the last position changes ${waiting.toFixed(1)} times a second`);
  // Every unfound position changes, all the way through.
  for (let t = CODE_UP_AT_TEST; t < T.found - 0.5; t += 0.5) {
    const locked = demoShow(t + 0.5).locked;
    CODE_ORDER.slice(locked).forEach((i) => {
      assert.ok(changesPerSecond(t, t + 0.5, i, textAt) >= 8, `position ${i} stood still at ${t} s`);
    });
  }
});

test("a hunt whose locks are not known yet (a live war) keeps changing, and never shows the right one early", () => {
  // Ten minutes at DEFCON 4, then down a level every minute, with what the
  // game says it has found at each (games/gtw `CODE n` in David's war).
  const d = new Director();
  const at = (now) => (now < 600 ? 4 : now < 660 ? 3 : now < 720 ? 2 : 1);
  // At 780 the war is over (NO-WIN) and the game has found the whole code.
  const found = { 4: 2, 3: 5, 2: 8, 1: 9 };
  const over = { ...playing({ defcon: 1, code: 10 }), status: "NO-WIN" };
  const feedAt = (now) => (now < 780 ? playing({ defcon: at(now), code: found[at(now)] }) : over);
  let lastWhileLive = null;
  const textAt = (now) => {
    const text = codeScreen(d.show(now, feedAt(now), 0.5));
    if (now < 780) lastWhileLive = text;
    return text;
  };
  const shown = shownBy(0, 790, textAt);
  assertHunted(shown, "live war", false);
  // At DEFCON 1 the last character is still hunted; it falls with the war's end.
  assert.notEqual(lastWhileLive, CODE);
  assert.equal(textAt(790.5), CODE);
  // Ten minutes in, the next to lock is still a blur.
  const e = new Director();
  const later = (now) => e.show(now, playing({ defcon: 4, code: 2 }), 0.5).code;
  for (let now = 0; now < 590; now += 1 / 30) later(now);
  assert.ok(changesPerSecond(590, 592, CODE_ORDER[2], later) >= 15);
});

test("halfway through the crack the fixed characters are the film's frame", () => {
  // The one legible mid-crack still shows C P _ 1 _ 0 4 _ _ _ fixed.
  const fixed = CODE_ORDER.slice(0, 5).sort((a, b) => a - b);
  assert.deepEqual(fixed.map((i) => CODE[i]).join(""), "CP104");
  assert.equal(demoShow(T.ttt).locked, 5);
  const seen = CODE_ORDER.slice(5).map(() => new Set());
  for (let t = T.attack; t < T.sweep; t += 0.1) {
    if (demoShow(t).locked !== 5) continue;
    const text = demoShow(t).code;
    for (const i of fixed) assert.equal(text[i], CODE[i]);
    CODE_ORDER.slice(5).forEach((i, k) => seen[k].add(text[i]));
  }
  // The others really do change: the one being worked on most.
  assert.ok(seen[0].size > 10);
  for (const s of seen) assert.ok(s.size >= 2);
});

test("every tic-tac-toe game is a draw, and the first is the film's board", () => {
  assert.equal(tttCells(0, 9), "XOXOXXOXO");
  const lines = [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]];
  assert.ok(DRAWN_GAMES.length >= 6);
  DRAWN_GAMES.forEach((_, g) => {
    const cells = tttCells(g, 9);
    assert.ok(!cells.includes(" "));
    for (const [a, b, c] of lines) assert.ok(!(cells[a] === cells[b] && cells[b] === cells[c]));
  });
});

/** A scenario `index` of the sweep with its strike in the air, or landed. */
const flying = (index) => ({ index, phase: 0.2, flown: 0.5, flight: 2 });
const struck = (index) => ({ index, phase: 0.8, flown: 2.1, flight: 2 });

test("the sweep fills the table a row at a time and ends WINNER:  NONE", () => {
  const opening = sweepAt(0);
  assert.equal(opening.index, 0);
  assert.equal(opening.fast, false);
  assert.ok(opening.flown < 0, "the map is up before anything is launched");
  const second = sweepTable(flying(1), "right");
  assert.deepEqual(second.rows, [
    { name: "USSR FIRST STRIKE", winner: true },
    { name: "U.S. FIRST STRIKE", winner: false },
  ]);
  // Its NONE lands when its strike does, while it is still the one being played.
  assert.deepEqual(sweepTable(struck(1), "right").rows.map((r) => r.winner), [true, true]);
  // The left-hand screen holds the page before.
  const left = sweepTable(flying(7), "left");
  assert.equal(left.rows.length, 5);
  assert.ok(left.rows.every((r) => r.winner));

  const verdict = programs(demoShow(T.sweep + SWEEP_VERDICT_AT + 1));
  assert.equal(verdict[2].caption.text, "WINNER:  NONE");
  assert.equal(verdict[CODE_SCREEN].text, CODE);
  assert.ok(verdict[2].blooms.length > 50);
  assert.ok(SWEEP_VERDICT_AT < T.dark - T.sweep, "the verdict is held before the wall goes dark");
  assert.equal(SCENARIOS[0], "USSR FIRST STRIKE", "the film's first row (F04)");
});

test("the sweep quickens scenario by scenario, never in a step", () => {
  const rows = SWEEP_STARTS.slice(1).map((t, i) => t - SWEEP_STARTS[i]);
  assert.equal(rows.length, SCENARIOS.length);
  rows.slice(1).forEach((now, i) => {
    const was = rows[i];
    assert.ok(now <= was + 1e-9, `scenario ${i + 2} is slower than the one before`);
    assert.ok(now >= was * 0.8, `scenario ${i + 2}: ${was.toFixed(2)} s, then ${now.toFixed(2)} s`);
  });
  assert.ok(rows[0] > 5 && rows.at(-1) < 0.5, "from slow enough to watch to a flicker");
  // Each of the slow ones (with the dark beat after it) seven eighths of the
  // one before, as on the terminal's table, so the quickest pace is reached
  // only at the twentieth.
  rows.slice(1, 18).forEach((now, i) => assert.ok(Math.abs(now / rows[i] - 7 / 8) < 1e-9, `scenario ${i + 2}: ${(now / rows[i]).toFixed(3)} of the one before`));
  const quickest = rows.at(-1);
  assert.equal(rows.findIndex((r) => r < quickest + 1e-9), 21, "the quickest from the twenty-second, its dark beats over");
  assert.ok(SWEEP_STARTS[20] - SWEEP_STARTS[19] < 0.55 && SWEEP_STARTS[19] > 40, "the twentieth is nearly as quick, forty seconds in");
  // The quick ones flash, the slow ones do not.
  assert.equal(sweepAt(1).fast, false);
  assert.equal(sweepAt(SWEEP_VERDICT_AT - 1).fast, true);
  const dark = programs(demoShow(T.sweep + SWEEP_STARTS[39] - 0.05))[2];
  assert.equal(dark.tracks.length, 0, "the last quarter of a quick scenario is a dark frame");
});

/** The map screens of a sweep frame (every screen but the code and the two
 *  tables), and its two table screens' rows. */
const maps = (progs) => progs.filter((p) => p.k === "map");
const tableRows = (progs) => [...progs[5].rows, ...progs[11].rows];
/** One simulation, watched 60 times a second from `from` to `to` (the next
 *  strategy's start): when its name went up, when the first missile left,
 *  when the last one landed, when its NONE went up, and what was seen. */
const simulation = (name, from, to, showAt) => {
  const seen = screens(from, to, showAt).filter((f) => f.progs[2].k === "map" && f.progs[2].caption?.text === name);
  const world = (f) => f.progs[2];
  const inAir = (f) => world(f).tracks.some((t) => t.p > 0 && t.p < 1);
  const named = seen[0].t;
  const launched = seen.find((f) => world(f).tracks.length > 0)?.t;
  const landed = seen.find((f) => world(f).tracks.length > 0 && !inAir(f))?.t;
  const answered = seen.find((f) => tableRows(f.progs).some((r) => r.name === name && r.winner))?.t;
  return { seen, world, named, launched, landed, answered, until: seen.at(-1).t + 1 / 60 };
};
/** The film's order, and the owner's: the map with its name, the launch, a
 *  flight that can be followed, the impact, the picture left up. */
const assertWatched = (sim, where, { map, flight, linger }) => {
  const { seen, world } = sim;
  // Within three frames: the screens are sampled 60 times a second, and a
  // wave's first missile may leave a hair after the launch.
  const close = (a, b, what) => assert.ok(Math.abs(a - b) < 0.05, `${where}: ${what} ${a.toFixed(2)} s, not ${b.toFixed(2)} s`);
  close(sim.launched - sim.named, map, "the map is up alone for");
  close(sim.landed - sim.launched, flight, "the flight takes");
  close(sim.until - sim.landed, linger, "the picture is left up for");
  close(sim.answered, sim.landed, "NONE goes up at");
  // The map alone: every map screen lit and empty, the name on the world screen.
  for (const f of seen.filter((f) => f.t < sim.launched)) {
    assert.equal(maps(f.progs).length, 9);
    assert.ok(maps(f.progs).every((p) => p.tracks.length === 0 && p.blooms.length === 0), `${where}: something on the map before the launch`);
  }
  // The trajectory travels: a missile's track only ever grows, and is seen
  // part-way on many frames.
  const first = seen.find((f) => f.t >= sim.launched);
  const key = (t) => `${t.a}|${t.b}|${t.k}`;
  const watchedTrack = key(world(first).tracks[0]);
  const progress = seen.filter((f) => f.t >= sim.launched).map((f) => world(f).tracks.find((t) => key(t) === watchedTrack)?.p ?? 0);
  progress.slice(1).forEach((p, i) => assert.ok(p >= progress[i], `${where}: a track went backwards`));
  assert.ok(new Set(progress.filter((p) => p > 0 && p < 1)).size >= flight * 30, `${where}: the flight is seen on only ${new Set(progress).size} frames`);
  assert.equal(progress.at(-1), 1);
  // Nothing has detonated half-way; everything has once it has landed, and stays.
  const half = seen.find((f) => f.t >= sim.launched + flight / 2);
  assert.equal(world(half).blooms.length, 0, `${where}: a detonation while everything is still in the air`);
  for (const f of seen.filter((f) => f.t >= sim.landed + 0.3)) {
    assert.ok(world(f).blooms.length >= world(f).tracks.length * 0.9, `${where}: the detonations did not stay up`);
    assert.ok(world(f).tracks.every((t) => t.p === 1), `${where}: the tracks did not stay up`);
  }
};

test("the loop's first scenarios are simulations: the map, the launch, three seconds' flight, the impact, a second and a half left up", () => {
  const at = (i) => simulation(SCENARIOS[i], T.sweep + SWEEP_STARTS[i], T.sweep + SWEEP_STARTS[i + 1], (t) => demoShow(t));
  assertWatched(at(0), "USSR FIRST STRIKE", { map: 0.5, flight: 3.1, linger: 1.5 });
  // Each one a little shorter in every part, until there is no flight to see.
  const sims = SCENARIOS.slice(0, 20).map((_, i) => at(i));
  const flights = sims.map((s) => s.landed - s.launched);
  const lingers = sims.map((s) => s.until - s.landed);
  flights.slice(1, 17).forEach((f, i) => assert.ok(f < flights[i] && f > flights[i] * 0.75, `flight ${i + 2}: ${flights[i].toFixed(2)} s then ${f.toFixed(2)} s`));
  lingers.slice(1, 17).forEach((l, i) => assert.ok(l < lingers[i] + 1e-6, `linger ${i + 2}: ${lingers[i].toFixed(2)} s then ${l.toFixed(2)} s`));
  // The first five long enough to enjoy: every flight over a second and a
  // half, every picture left up most of a second.
  for (const n of [0, 1, 2, 3, 4]) {
    assert.ok(flights[n] > 1.7 && lingers[n] > 0.9, `${SCENARIOS[n]}: ${flights[n].toFixed(2)} s in the air, ${lingers[n].toFixed(2)} s left up`);
  }
  assert.ok(flights[9] > 0.8, "the tenth can still be followed");
  assert.ok(flights[19] < 0.2, "the quick ones are a flash");
  for (const s of sims) assert.ok(s.answered >= s.landed - 0.02 && s.until - s.answered > 0.2, "a row's NONE lands with its strike, and a beat follows");
  // The verdict leaves no row unanswered.
  const end = programs(demoShow(T.sweep + SWEEP_VERDICT_AT + 0.5));
  assert.ok(tableRows(end).every((r) => r.winner));
});

/** Between one strike and the next: the map screens dark for a beat (the
 *  code and the two tables stay up), then the next map with its name. Seen
 *  60 times a second from `from` to `to`; returns each dark run [start, s]. */
const assertDarkBetween = (seen, where) => {
  const dark = (f) => maps(f.progs).length === 0 && f.progs.filter((p) => p.k === "off").length === 9;
  for (const f of seen.filter(dark)) {
    assert.equal(f.progs[CODE_SCREEN].text, CODE, `${where}: the code stays up through the dark`);
    assert.equal(f.progs[5].k, "table");
    assert.equal(f.progs[11].k, "table");
  }
  return runs(seen, dark);
};

test("the loop: between strikes the maps go dark for a beat, then the next map, then its launch", () => {
  const seen = screens(T.sweep, T.sweep + SWEEP_STARTS[14], (t) => demoShow(t));
  const gaps = assertDarkBetween(seen, "loop");
  // Before every row but the first (it comes out of the dark second), a dark
  // beat that ends as the next map goes up with its name.
  assert.ok(gaps.length >= 12, `${gaps.length} dark beats in the first fourteen rows`);
  gaps.slice(0, 12).forEach(([t, seconds], n) => {
    assert.ok(Math.abs(t - (T.sweep + SWEEP_CLEARS[n + 1])) < 0.02, `row ${n + 2}: dark at ${(t - T.sweep).toFixed(2)} s`);
    assert.ok(Math.abs(t + seconds - (T.sweep + SWEEP_STARTS[n + 1])) < 0.02, `row ${n + 2}: lit again at the wrong time`);
    const after = seen.find((f) => f.t >= t + seconds + 0.01).progs[2];
    assert.equal(after.caption.text, SCENARIOS[n + 1], `row ${n + 2}: the map comes up with its name`);
    assert.equal(after.tracks.length, 0, `row ${n + 2}: and nothing launched yet`);
  });
  const lengths = gaps.map(([, s]) => s);
  assert.ok(lengths[0] > 0.75 && lengths[0] < 0.85, `the first dark beat is ${lengths[0].toFixed(2)} s`);
  lengths.slice(1).forEach((l, i) => assert.ok(l <= lengths[i] + 1e-6, `dark beat ${i + 2} longer than the one before`));
  // Each seven eighths of the one before (to the frame).
  lengths.slice(1, 12).forEach((l, i) => assert.ok(Math.abs(l - lengths[i] * 7 / 8) < 0.025, `dark beat ${i + 3}: ${l.toFixed(2)} s after ${lengths[i].toFixed(2)} s`));
  lengths.forEach((l, i) => {
    const row = SWEEP_STARTS[i + 2] - SWEEP_STARTS[i + 1];
    assert.ok(l < row / 3, `dark beat ${i + 2}: ${l.toFixed(2)} s of a ${row.toFixed(2)} s row`);
  });
});

test("a live ending: the maps go dark at the terminal's CLEAR, and the next map comes with its name", () => {
  const scene = fixtureScene("94-a-war-ended-after-tictactoe-runs-the-ending-at-once");
  const cs = cues(scene);
  const beat = (what, row) => scene.events.find((e) => e.what === what && e.arg.split(" ")[0] === String(row))?.at;
  const verdict = scene.events.find((e) => e.what === "VERDICT").at / 22;
  const seen = screens(beat("STRATEGY", 1) / 22, beat("STRATEGY", 22) / 22, (s) => endingAt(cs, s, s));
  const gaps = assertDarkBetween(seen, "live ending");
  const cleared = [];
  for (let row = 2; row <= 22; row++) if (beat("CLEAR", row) !== undefined) cleared.push(row);
  // Every watched row after the first has its dark beat, through the twentieth.
  assert.deepEqual(cleared, Array.from({ length: 19 }, (_, n) => n + 2), `rows with a dark beat: ${cleared}`);
  cleared.forEach((row, n) => {
    const [t, seconds] = gaps[n];
    assert.ok(Math.abs(t - beat("CLEAR", row) / 22) < 0.02, `row ${row}: dark at ${t.toFixed(2)} s, CLEAR at ${(beat("CLEAR", row) / 22).toFixed(2)} s`);
    assert.ok(Math.abs(t + seconds - beat("STRATEGY", row) / 22) < 0.02, `row ${row}: the map back at the wrong time`);
    const after = seen.find((f) => f.t >= t + seconds + 0.005);
    assert.match(after.progs[2].caption.text, new RegExp(`^${SCENARIOS[row - 1].replace(/[./]/g, "\\$&")}`));
    // The table has the row before answered, and not yet this one's name.
    const during = seen.find((f) => f.t >= t + 0.005);
    const rows = tableRows(during.progs);
    assert.ok(rows.some((r) => r.name === SCENARIOS[row - 2] && r.winner), `row ${row}: the last NONE is in the table`);
    assert.ok(!rows.some((r) => r.name === SCENARIOS[row - 1]), `row ${row}: its name is in the table before its map`);
  });
  assert.ok(gaps[0][1] > 0.8 && gaps[0][1] < 0.9, `the first dark beat is ${gaps[0][1].toFixed(2)} s`);
  assert.ok(verdict > 30, "the verdict comes after the table");
});

/** True if `[lon, lat]` is in the box west, south, east, north. */
const inBox = ([lon, lat], [w, s, e, n]) => lon >= w && lon <= e && lat >= s && lat <= n;
const AMERICA = [-135, 24, -64, 50];
const SOVIET = [20, 35, 160, 72];

test("where a strategy's name says who strikes whom, they do", () => {
  // The opening shots: what is in the air a tenth of the way through the flight.
  const opening = (i) => {
    const s = T.sweep + SWEEP_STARTS[i];
    const sw = sweepAt(SWEEP_STARTS[i]);
    return programs(demoShow(s - sw.flown + sw.flight * 0.2))[2].tracks;
  };
  const every = (i, from, to) => {
    const tracks = opening(i);
    assert.ok(tracks.length >= 6, `${SCENARIOS[i]}: ${tracks.length} tracks`);
    for (const t of tracks) {
      assert.ok(from.some((box) => inBox(t.a, box)) , `${SCENARIOS[i]}: launched from ${t.a}`);
      assert.ok(to.some((box) => inBox(t.b, box)), `${SCENARIOS[i]}: aimed at ${t.b}`);
    }
  };
  const name = (text) => SCENARIOS.indexOf(text);
  // The Soviet side launches from its own soil and from its submarines off both American coasts.
  every(name("USSR FIRST STRIKE"), [SOVIET, [-131, 26, -64, 48]], [AMERICA]);
  every(name("U.S. FIRST STRIKE"), [AMERICA], [SOVIET]);
  const europe = [-10, 36, 45, 61];
  every(name("NATO / WARSAW PACT"), [europe], [europe]);
  const middleEast = [29, 20, 60, 38];
  every(name("MIDDLE EAST WAR"), [middleEast], [middleEast]);
  const southAsia = [60, 8, 92, 36];
  every(name("INDIA PAKISTAN WAR"), [southAsia], [southAsia]);
  every(name("USSR CHINA ATTACK"), [[65, 20, 160, 72]], [[65, 20, 160, 72]]);
  // The answer comes: by the impact both powers have been hit, whoever began.
  for (const i of [0, 1, 4, 5]) {
    const blooms = programs(demoShow(T.sweep + SWEEP_CLEARS[i + 1] - 0.05))[2].blooms;
    assert.ok(blooms.some((b) => inBox(b.at, AMERICA)) && blooms.some((b) => inBox(b.at, SOVIET)), `${SCENARIOS[i]}: someone was spared`);
  }
});

test("a live ending's first strategies are simulations, timed by the terminal's beats", () => {
  const scene = fixtureScene("94-a-war-ended-after-tictactoe-runs-the-ending-at-once");
  const cs = cues(scene);
  const beat = (what, row) => scene.events.find((e) => e.what === what && e.arg.split(" ")[0] === String(row)).at;
  const starts = scene.events.filter((e) => e.what === "STRATEGY" || e.what === "VERDICT").map((e) => e.at / 22);
  const at = (row) => simulation(scene.events.find((e) => e.what === "STRATEGY" && e.arg.startsWith(`${row} `)).arg.replace(/^\d+ /, ""),
                                 starts[row - 1], starts[row], (s) => endingAt(cs, s, s));
  // The first: half a second of map, three in the air, a second and a half
  // left up (character times of 1/22 s), then a dark beat of most of a second.
  assert.equal(beat("LAUNCH", 1) - beat("STRATEGY", 1), 11);
  assert.equal(beat("NONE", 1) - beat("LAUNCH", 1), 68);
  assert.equal(beat("CLEAR", 2) - beat("NONE", 1), 33);
  assert.equal(beat("STRATEGY", 2) - beat("CLEAR", 2), 19);
  assertWatched(at(1), "row 1", { map: 0.5, flight: 68 / 22, linger: 1.5 });
  // The first five long enough to enjoy.
  for (const row of [1, 2, 3, 4, 5]) {
    const flight = (beat("NONE", row) - beat("LAUNCH", row)) / 22;
    const left = (beat("CLEAR", row + 1) - beat("NONE", row)) / 22;
    assert.ok(flight > 1.7 && left > 0.85, `row ${row}: ${flight.toFixed(2)} s in the air, ${left.toFixed(2)} s left up`);
  }
  // The next ones a little faster each, by the terminal's own beats.
  for (const row of [2, 3, 5, 8]) {
    assertWatched(at(row), `row ${row}`, {
      map: (beat("LAUNCH", row) - beat("STRATEGY", row)) / 22,
      flight: (beat("NONE", row) - beat("LAUNCH", row)) / 22,
      linger: (beat("CLEAR", row + 1) - beat("NONE", row)) / 22,
    });
  }
  const rows = starts.slice(1).map((t, i) => t - starts[i]);
  rows.slice(1).forEach((now, i) => assert.ok(now <= rows[i] + 1e-9, `row ${i + 2} is slower than the one before`));
  assert.ok(rows[0] > 5.5 && rows.at(-1) < 0.05);
  // The watched rows, each with the dark beat after it, about seven eighths
  // of the one before.
  rows.slice(1, 10).forEach((now, i) => assert.ok(Math.abs(now / rows[i] - 7 / 8) < 0.03, `row ${i + 2}: ${(now / rows[i]).toFixed(3)} of the one before`));
  // The pace reaches the fast sequence: rows that flash, the last one's
  // detonations still up under the next, every map screen filling.
  const quick = endingAt(cs, starts[60] + 0.01, 0);
  assert.equal(quick.sweep.state.fast, true);
  assert.equal(endingAt(cs, starts[4] + 0.5, 0).sweep.state.fast, false);
  // The flashing begins with the first row after the watched ones (the last
  // watched row, the twentieth, is the last with a dark beat before it).
  assert.ok(beat("CLEAR", 20) !== undefined && scene.events.every((e) => !(e.what === "CLEAR" && e.arg === "21")));
  assert.equal(endingAt(cs, starts[19] + 0.01, 0).sweep.state.fast, false, "the twentieth does not flash");
  assert.equal(endingAt(cs, starts[20] + 0.01, 0).sweep.state.fast, true, "the twenty-first does");
  const verdict = programs(endingAt(cs, starts.at(-1) + 1, 0));
  assert.equal(verdict[2].caption.text, "WINNER:  NONE");
  assert.ok(maps(verdict).every((p) => p.blooms.length > 50));
});

test("a live ending draws the flights the scene carries for a row, exactly, and its own picture for a row without any", () => {
  // A tenth of a second a character time. The first row is a war the
  // executive played: two flights, the second a second after the first,
  // three seconds in the air each. The second row comes with none.
  const scene = {
    type: "scene", char_ms: 100, lead_ms: 0,
    events: [
      { at: 0, what: "STRATEGY", arg: "1 USSR CHINA ATTACK" }, { at: 10, what: "LAUNCH", arg: "1" },
      { at: 10, what: "TRK", arg: "1 82.8 52.5 116.4 39.9 30" },
      { at: 20, what: "TRK", arg: "1 121.5 31.2 -131.9 43.1 30" },
      { at: 12, what: "TRK", arg: "1 ALEYSK PEKING" },
      { at: 12, what: "TRK", arg: "1 82.8 52.5 116.4 99.9 30" },
      { at: 50, what: "NONE", arg: "1" }, { at: 70, what: "CLEAR", arg: "2" },
      { at: 80, what: "STRATEGY", arg: "2 USSR CHINA ATTACK" }, { at: 85, what: "LAUNCH", arg: "2" },
      { at: 110, what: "NONE", arg: "2" }, { at: 130, what: "VERDICT", arg: "" },
    ],
  };
  const cs = cues(scene);
  assert.deepEqual(cs.filter((c) => c.what === "TRK").map((c) => c.arg),
                   ["1 82.8 52.5 116.4 39.9 30", "1 121.5 31.2 -131.9 43.1 30"], "a TRK that is not a flight is left out");
  const world = (s) => programs(endingAt(cs, s, 0))[2];
  const flown = (s) => world(s).tracks.map((t) => [t.a, t.b, Number(t.p.toFixed(3))]);
  const first = [[82.8, 52.5], [116.4, 39.9]];
  const second = [[121.5, 31.2], [-131.9, 43.1]];
  assert.deepEqual(flown(0.5), [], "the map alone before the launch");
  assert.deepEqual(flown(1.5), [[...first, 0.167]], "the first is away, the second not yet");
  assert.deepEqual(flown(2.5), [[...first, 0.5], [...second, 0.167]]);
  assert.deepEqual(world(2.5).blooms, [], "nothing has landed");
  // The first lands a second before the second, which lands at the row's NONE.
  assert.deepEqual(flown(4.5), [[...first, 1], [...second, 0.833]]);
  assert.deepEqual(world(4.5).blooms.map((b) => b.at), [first[1]]);
  assert.deepEqual(flown(5.5), [[...first, 1], [...second, 1]]);
  assert.deepEqual(world(5.5).blooms.map((b) => b.at), [first[1], second[1]]);
  assert.deepEqual(tableRows(programs(endingAt(cs, 5.5, 0))).map((r) => [r.name, r.winner]), [["USSR CHINA ATTACK", true]]);
  // Every map screen shows the same two flights, and the dark beat none.
  for (const p of maps(programs(endingAt(cs, 5.5, 0)))) assert.equal(p.tracks.length, 2);
  assert.equal(maps(programs(endingAt(cs, 7.5, 0))).length, 0);
  // The second row has no flights in the scene: the wall draws its own
  // picture of the name, as it always did, rather than an empty map.
  assert.deepEqual(flown(8.2), []);
  const own = world(10.5).tracks;
  assert.ok(own.length >= 30, `the wall's own picture: ${own.length} tracks`);
  assert.ok(!own.some((t) => String(t.a) === String(first[0]) && String(t.b) === String(first[1])), "not the first row's flights");
  assert.ok(world(11.5).blooms.length >= 30);
});

test("a terminal's ending: the watched rows are the executive's wars, flight for flight, and the blur is the wall's", () => {
  const scene = fixtureScene("94-a-war-ended-after-tictactoe-runs-the-ending-at-once");
  const cs = cues(scene);
  const row = (e) => Number(e.arg.split(" ")[0]);
  const beat = (what, n) => scene.events.find((e) => e.what === what && row(e) === n).at / 22;
  const told = (n) => scene.events.filter((e) => e.what === "TRK" && row(e) === n)
    .map((e) => e.arg.split(" ").slice(1, 5).map(Number)).map(([a, b, c, d]) => `${a},${b}>${c},${d}`).sort();
  const drawn = (s) => programs(endingAt(cs, s, 0))[2].tracks.map((t) => `${t.a}>${t.b}`).sort();
  for (let n = 1; n <= 20; n++) {
    const flights = told(n);
    assert.ok(flights.length >= 36, `row ${n}: ${flights.length} flights in the scene`);
    // Just after its NONE every flight of the row is on the map, landed,
    // and nothing else is.
    const after = beat("NONE", n) + 0.02;
    assert.deepEqual(drawn(after), flights, `row ${n}`);
    const world = programs(endingAt(cs, after, 0))[2];
    assert.ok(world.tracks.every((t) => t.p === 1), `row ${n}: something still in the air at its NONE`);
    assert.equal(world.blooms.length, flights.length, `row ${n}: a detonation a flight`);
  }
  // Part-way through the first row's flight only the strike is away: the
  // twenty-four from Soviet soil and the boats, none of the answer.
  const early = programs(endingAt(cs, beat("LAUNCH", 1) + 0.5, 0))[2].tracks;
  assert.equal(early.length, 24);
  assert.ok(early.every((t) => inBox(t.b, AMERICA) && t.p > 0 && t.p < 1));
  // The rows after the watched ones have no flights in the scene, and are
  // not blank: the wall's own picture.
  assert.deepEqual(told(21), []);
  assert.ok(drawn(beat("NONE", 21) + 0.001).length >= 30);
});

test("the closing lines are the film's, typed out", () => {
  assert.deepEqual(closingLines(0.3).length, 1);
  assert.ok("GREETINGS PROFESSOR FALKEN".startsWith(closingLines(0.3)[0]));
  assert.deepEqual(closingLines(60), [
    "GREETINGS PROFESSOR FALKEN",
    "",
    "HELLO",
    "",
    "A STRANGE GAME.",
    "THE ONLY WINNING MOVE IS",
    "NOT TO PLAY.",
    "",
    "HOW ABOUT A NICE GAME OF CHESS?",
  ]);
  const end = programs(demoShow(T.end - 1));
  assert.equal(end.filter((p) => p.k === "closing").length, 1);
  assert.ok(end.every((p) => p.k === "closing" || p.k === "off"));
});

test("twelve screens at every second, and the font can draw all their text", () => {
  const strings = (value, out) => {
    if (typeof value === "string") out.push(value);
    else if (Array.isArray(value)) value.forEach((v) => strings(v, out));
    else if (value && typeof value === "object") {
      for (const [key, v] of Object.entries(value)) {
        // Names of things, not text on the glass.
        if (!["k", "map", "at", "kind", "tone", "cells"].includes(key)) strings(v, out);
      }
    }
    return out;
  };
  for (let t = 0; t < LOOP; t += 1) {
    const progs = programs(demoShow(t));
    assert.equal(progs.length, 12);
    for (const text of strings(progs, [])) {
      for (const ch of text) assert.ok(hasGlyph(ch), `no glyph for ${JSON.stringify(ch)} in "${text}" at ${t}s`);
    }
  }
});

test("a live game drives DEFCON, tracks, impacts and the code", () => {
  const feed = playing({
    defcon: 2,
    code: 8,
    missiles: [{ from: [37, 56], to: [-122, 48], progress: 0.4 }],
    targetStates: [
      { name: "SEATTLE", side: "US", position: [-122, 48], status: "hit" },
      { name: "MOSCOW", side: "SU", position: [37, 56], status: "warned" },
    ],
  });
  const show = liveShow(feed, 3, 100);
  assert.equal(show.stage, "attack");
  assert.equal(show.defcon, 2);
  assert.equal(show.locked, 8, "as many characters as the game says it has found");
  assert.deepEqual(show.tracks.map((t) => [t.a, t.b, t.p]), [[[37, 56], [-122, 48], 0.4]]);
  assert.deepEqual(show.blooms.map((b) => b.at), [[-122, 48]]);
  // The code is up on the lower-centre screen, and the track is on the maps.
  const progs = programs(show);
  assert.equal(progs[CODE_SCREEN].k, "code");
  assert.ok(progs.some((p) => p.k === "map" && p.tracks?.length === 1));

  assert.equal(liveShow(playing(), 0, 0).stage, "peace");
  assert.equal(liveShow(playing({ defcon: 4 }), 0, 0).stage, "detect");
  assert.equal(liveShow(playing({ defcon: 9 }), 0, 0).defcon, 5, "a nonsense level reads as 5");
});

test("a live war never shows the whole code: the game finds the last character at NO-WIN", () => {
  // At DEFCON 1 the game has found nine; the tenth is still being hunted.
  const show = liveShow(playing({ defcon: 1, code: 9 }), 0, 100, 90);
  assert.equal(show.locked, 9);
  assert.notEqual(show.code, CODE, "the code on the wall is whole before the war is over");
  // A feed from an exchange that does not send the count has found nothing.
  assert.equal(liveShow(playing({ defcon: 2 }), 0, 0).locked, 0);
  assert.equal(liveShow(playing({ defcon: 3, code: 99 }), 0, 0).locked, 10, "clamped to the code");
  // The war over, the code stands whole on the held picture.
  const over = liveShow({ ...playing({ defcon: 1, code: 10 }), status: "NO-WIN" }, 0, 100, 90);
  assert.equal(over.locked, 10);
  assert.equal(over.code, CODE);
});

test("the director: loop alone, follow a live war, then its ending, then the loop", () => {
  const d = new Director();
  assert.equal(d.show(10, null, Infinity).stage, "peace");

  // A war that ended before we arrived is still relayed: it is not live.
  const stale = playing({ status: "NO-WIN", defcon: 1 });
  assert.equal(d.show(30, stale, 1).stage, "detect", "the loop carries on");

  // A war in progress takes the wall over at once.
  const war = playing({ defcon: 3, missiles: [{ from: [37, 56], to: [-77, 39], progress: 0.1 }] });
  const live = d.show(31, war, 0.5);
  assert.equal(live.stage, "attack");
  assert.equal(live.defcon, 3);
  assert.equal(d.show(34, war, 1).s, 3, "reveals count from when the stage began");

  // NO-WIN after a live war: the war's last picture stays up while the
  // player's terminal is expected to play the ending...
  const over = playing({ status: "NO-WIN", defcon: 1 });
  assert.equal(d.show(40, over, 0.5).stage, "attack");
  assert.equal(d.show(40 + ENDING_WAIT_SECONDS - 5, over, 0.5).stage, "attack");
  // ...and when no scene comes, the wall plays the ending by itself: the
  // code found over that picture, a dark second, the sweep, the closing lines.
  const alone = 40 + ENDING_WAIT_SECONDS;
  assert.equal(d.show(alone - 5, over, 0.5).found, undefined);
  const blinking = d.show(alone - 3.9, over, 0.5);
  assert.equal(blinking.stage, "attack");
  assert.ok(Math.abs(blinking.found - 0.1) < 1e-6, "the code is found four seconds before the sweep");
  assert.equal(programs(blinking)[CODE_SCREEN].text, CODE);
  assert.equal(d.show(alone - 0.5, over, 0.5).stage, "dark");
  assert.equal(d.show(alone, over, 0.5).stage, "sweep");
  assert.equal(d.show(alone + FINALE_SECONDS - 5, over, 0.5).stage, "closing");
  // Then the loop again, from peacetime, though NO-WIN is still being relayed.
  assert.equal(d.show(alone + FINALE_SECONDS + 1, over, 0.5).stage, "peace");

  // A war the room's hub ended: the terminal's scene comes a while later,
  // and the wall has played nothing of its own in between.
  const h = new Director();
  assert.equal(h.show(5, war, 1).stage, "attack");
  assert.equal(h.show(9, over, 1).stage, "attack");
  assert.equal(h.show(30, over, 1).stage, "attack");
  h.scene(SCENE, 30);
  assert.equal(h.show(30.7 + 30 / 22, over, 1).stage, "ttt");

  // A feed that goes quiet mid-war hands the wall back to the loop.
  const e = new Director();
  assert.equal(e.show(5, war, 1).stage, "attack");
  assert.equal(e.show(60, war, 40).stage, "peace");
});

// ------------------------------------------------------ the player's targets

/** Every name on the attack's map screens. */
const namesOn = (progs) => progs.flatMap((p) => (p.k === "map" ? (p.names ?? []).map((n) => n.name) : []));

/** David's war as the feed tells it: the targets typed, four warheads each. */
const aimedWar = (aimed, progress = 0.3) =>
  playing({
    defcon: 2,
    missiles: aimed.flatMap((a) => Array(4).fill({ from: [40, 55], to: a.position, progress })),
    aimed,
  });
const MIAMI_HOUSTON = [
  { name: "MIAMI", position: [-80, 26] },
  { name: "HOUSTON", position: [-95, 30] },
];

test("a live war names the targets the player typed, not the film's", () => {
  const progs = programs(liveShow(aimedWar(MIAMI_HOUSTON), 10, 100));
  const names = namesOn(progs);
  assert.ok(names.includes("MIAMI") && names.includes("HOUSTON"), `named: ${names}`);
  for (const film of ["SEATTLE", "LAS VEGAS", "GRAND FORKS", "LORING"]) {
    assert.ok(!names.includes(film), `${film} is on the wall of a war on Miami and Houston`);
  }
  // The first screen zooms in on the first target typed: no regional map
  // holds Miami, so it is the whole country, marked there.
  assert.equal(progs[0].map, "usa");
  assert.deepEqual(progs[0].names.map((n) => n.name), ["MIAMI"]);
  assert.deepEqual(progs[0].marks, [{ at: [-80.2, 25.8], kind: "zone" }]);
  // The loop still plays the film's: Seattle, zoomed in on the northwest.
  const loop = programs(demoShow(T.attack + 10));
  assert.equal(loop[0].map, "northwest");
  assert.deepEqual(loop[0].names.map((n) => n.name), ["SEATTLE"]);
});

test("the first screen follows the first target typed", () => {
  const zoom = (name, position) => programs(liveShow(aimedWar([{ name, position }]), 10, 100))[0];
  assert.equal(zoom("LASVEGAS", [-115, 36]).map, "westcoast");
  assert.deepEqual(zoom("LASVEGAS", [-115, 36]).names.map((n) => n.name), ["LAS VEGAS"], "the wall's spelling");
  assert.equal(zoom("SEATTLE", [-122, 48]).map, "northwest");
  assert.equal(zoom("BOSTON", [-71, 42]).map, "neusa");
  assert.equal(zoom("MOSCOW", [37, 56]).map, "europe");
  // A name the wall's map spells otherwise is found where it is...
  assert.deepEqual(zoom("WASHINGTON", [-77, 39]).names.map((n) => n.name), ["WASHINGTON DC"]);
  // ...and one it does not have at all is shown as the game sent it.
  const omaha = zoom("OMAHA", [-96, 41]);
  assert.equal(omaha.map, "usa");
  assert.deepEqual(omaha.names, [{ name: "OMAHA", at: [-96, 41] }]);
});

test("the director keeps naming the player's targets after their warheads land, and forgets them for the next war", () => {
  const d = new Director();
  d.show(1, aimedWar(MIAMI_HOUSTON, 0), 0.5);
  // Landed: the feed no longer names them; the answer is still in the air.
  const after = playing({ defcon: 1, missiles: [{ from: [-101, 48], to: [37, 56], progress: 0.5 }] });
  const later = programs(d.show(30, after, 0.5));
  assert.deepEqual(later[0].names.map((n) => n.name), ["MIAMI"]);
  assert.ok(namesOn(later).includes("HOUSTON"));
  // The next war, on Las Vegas, starts from a quiet board.
  d.show(40, playing({ defcon: 5 }), 0.5);
  const next = programs(d.show(41, aimedWar([{ name: "LASVEGAS", position: [-115, 36] }], 0), 0.5));
  assert.ok(!namesOn(next).includes("MIAMI"));
  assert.equal(next[0].map, "westcoast");
});

// ------------------------------------------------------------ live ending

import { endingAt, cues } from "./show.ts";

const SCENE = {
  type: "scene", char_ms: 1000 / 22, lead_ms: 700,
  events: [
    { at: 0, what: "TTT", arg: "........." },
    { at: 22, what: "TTT", arg: "X........" },
    { at: 44, what: "TTT", arg: "XO.......", },
    { at: 100, what: "STRATEGY", arg: "1 USSR FIRST STRIKE" },
    { at: 112, what: "NONE", arg: "1" },
    { at: 124, what: "STRATEGY", arg: "2 U.S. FIRST STRIKE" },
    { at: 136, what: "NONE", arg: "2" },
    { at: 160, what: "VERDICT", arg: "" },
    { at: 200, what: "DARK", arg: "" },
    { at: 240, what: "GREETING", arg: "" },
  ],
};
const at = (chars) => chars / 22;

test("a live ending follows the terminal beat by beat", () => {
  const cs = cues(SCENE);
  assert.equal(endingAt(cs, -0.1, 0), null, "nothing before the first frame lands");
  const board = endingAt(cs, at(30), 0);
  assert.equal(board.stage, "ttt");
  assert.equal(board.boards[0], "X        ", "the board the terminal shows, blanks for dots");
  const centre = programs(board)[2];
  assert.deepEqual(centre, { k: "ttt", cells: "X        ", hollow: false });

  const row = endingAt(cs, at(118), 0);
  assert.equal(row.stage, "sweep");
  assert.equal(row.sweep.state.index, 0);
  assert.equal(row.sweep.filled, 1, "NONE is in for the first row");
  const world = programs(row)[2];
  assert.equal(world.caption.text, "USSR FIRST STRIKE", "the caption names the scenario being played");

  const verdict = programs(endingAt(cs, at(170), 0));
  assert.equal(verdict[2].caption.text, "WINNER:  NONE");
  assert.deepEqual(verdict[11].rows.map((r) => [r.name, r.winner]),
                   [["USSR FIRST STRIKE", true], ["U.S. FIRST STRIKE", true]]);
  assert.equal(endingAt(cs, at(210), 0).stage, "dark");
  const greeting = endingAt(cs, at(240) + 2, 0);
  assert.equal(greeting.stage, "closing");
  assert.deepEqual(greeting.closing, ["GREETINGS PROFESSOR FALKEN"]);
});

test("in a live ending the code locks through the tic-tac-toe, the last as the sweep begins", () => {
  // The terminal's own lengths: about 34 s of self-play, then the table.
  const scene = {
    type: "scene", char_ms: 1000 / 22, lead_ms: 700,
    events: [
      ...Array.from({ length: 76 }, (_, n) => ({ at: n * 10, what: "TTT", arg: "X........" })),
      { at: 760, what: "STRATEGY", arg: "1 USSR FIRST STRIKE" },
      { at: 770, what: "NONE", arg: "1" },
      { at: 790, what: "VERDICT", arg: "" },
    ],
  };
  const cs = cues(scene);
  const sweepAt = at(760);
  const times = lockTimes(0, sweepAt + 1, (s) => endingAt(cs, s, s).locked);
  assert.equal(endingAt(cs, 0, 0).locked, TTT_LOCKED);
  assert.equal(times.length, 10);
  assert.ok(Math.abs(times[9] - sweepAt) < 0.1, "the last one locks as the first strategy goes up");
  const waits = times.slice(TTT_LOCKED).map((t, n) => t - (n ? times[TTT_LOCKED + n - 1] : 0));
  const share = sweepAt / (10 - TTT_LOCKED);
  for (const w of waits) assert.ok(Math.abs(w - share) < 0.2, `a lock waited ${w.toFixed(1)} s, an even share is ${share.toFixed(1)} s`);
  // What is on the code screen is that count, on the lower-centre screen.
  assert.equal(programs(endingAt(cs, sweepAt - 0.2, 3))[CODE_SCREEN].text.split("").filter((c, i) => c === CODE[i]).length, 9);
  assert.equal(programs(endingAt(cs, sweepAt + 0.2, 3))[CODE_SCREEN].text, CODE);
  // Each of the five still hunted shows the right one only as it locks, in
  // passes that never repeat an order; the last is a blur at the end.
  const shown = shownBy(0, sweepAt + 0.5, (s) => codeScreen(endingAt(cs, s, s)));
  assertHunted(shown, "live ending");
  const rate = changesPerSecond(times[9] - 2, times[9] - 0.02, CODE_ORDER[9], (s) => codeScreen(endingAt(cs, s, s)));
  assert.ok(rate >= 15, `the last position changes ${rate.toFixed(1)} times a second`);
});

/** The beats of one of the executive's own golden answers, as the node host
 *  hands them to the wall (scenefeed.py) on David's line. */
const fixtureScene = (name) => {
  const out = readFileSync(new URL(`../../../../../wopr/harness/tests/${name}.out`, import.meta.url), "utf8");
  const events = out.split("\n").filter((ln) => ln.startsWith("AT ")).map((ln) => {
    const [, n, what, arg = ""] = ln.match(/^AT (\d+) (\S+) ?(.*)$/);
    return { at: Number(n), what, arg };
  });
  return { type: "scene", char_ms: 1000 / 22, lead_ms: 700, events };
};

/** The wall drawn 30 times a second from `from` to `to`: the stage of every
 *  frame. `feedAt(now)` is what the room's hub is relaying then. */
const frames = (d, from, to, feedAt) => {
  const seen = [];
  for (let n = Math.round(from * 30); n < to * 30; n++) {
    const now = n / 30;
    const [feed, age] = feedAt(now);
    seen.push({ now, show: d.show(now, feed, age) });
  }
  return seen;
};
const stagesOf = (seen) => seen.map((f) => f.show.stage).filter((st, i, all) => st !== all[i - 1]);

test("a war's ending is played from its first beat, which comes seconds after its message", () => {
  const war = playing({ defcon: 2, missiles: [{ from: [37, 56], to: [-77, 39], progress: 0.6 }] });
  const over = playing({ status: "NO-WIN", defcon: 1 });
  for (const name of ["94-a-war-ended-after-tictactoe-runs-the-ending-at-once", "99-a-war-the-room-followed-with-tictactoe-ends-at-once"]) {
    const scene = fixtureScene(name);
    const first = scene.events.find((e) => e.what !== "CODE").at / 22;
    const verdict = scene.events.find((e) => e.what === "VERDICT").at / 22;
    const greeting = scene.events.find((e) => e.what === "GREETING").at / 22;
    assert.ok(first > 1, `${name}: the terminal's screen clears some seconds in (${first.toFixed(1)} s)`);
    const table = scene.events.find((e) => e.what === "STRATEGY").at / 22;

    // The player's own line ends the war: the scene at 10 s, and the hub's
    // NO-WIN frame on its next tick, at 12 s.
    const d = new Director();
    const start = 10 + 0.7;
    const seen = frames(d, 5, 10, () => [war, 1]);
    d.scene(scene, 10);
    seen.push(...frames(d, 10, start + greeting + 5, (now) => [now < 12 ? war : over, 1]));
    assert.deepEqual(stagesOf(seen), ["attack", "dark", "sweep", "dark", "closing"], name);
    const at = (t) => seen.find((f) => f.now >= start + t).show;
    assert.equal(at(first - 0.2).stage, "attack", "the war's picture until the terminal's screen clears");
    assert.equal(at(first + 0.2).stage, "dark");
    assert.equal(at(table + 0.2).sweep.names[0], "USSR FIRST STRIKE", "then the terminal's own table");
    assert.equal(programs(at(verdict + 1))[2].caption.text, "WINNER:  NONE");
    assert.deepEqual(at(greeting + 2).closing, ["GREETINGS PROFESSOR FALKEN"]);

    // The room's hub ended the war at 9 s; the player's line, and so the
    // scene, comes at 30 s. Nothing of the loop shows in between.
    const h = new Director();
    const held = frames(h, 5, 30, (now) => [now < 9 ? war : over, 1]);
    h.scene(scene, 30);
    held.push(...frames(h, 30, 30.7 + greeting + 5, () => [over, 1]));
    assert.deepEqual(stagesOf(held), ["attack", "dark", "sweep", "dark", "closing"], name);

    // The same with the line coming just as the wall's own wait runs out,
    // when the wall has already gone dark for its own sweep: it stays dark
    // until the terminal's table, and never shows the war's picture again.
    const late = new Director();
    const last = 9 + ENDING_WAIT_SECONDS - 0.5;
    const run = frames(late, 5, last, (now) => [now < 9 ? war : over, 1]);
    late.scene(scene, last);
    run.push(...frames(late, last, last + 0.7 + table + 2, () => [over, 1]));
    assert.deepEqual(stagesOf(run), ["attack", "dark", "sweep"], name);
    assert.ok(run.at(-1).show.sweep, "the terminal's table, not the wall's own");
  }
});

test("a war that ends before anyone has played tic-tac-toe: the war's picture, the boards, then the table", () => {
  // The executive's chained ending (wopr fixture 96): the war's last report
  // stays on the terminal, then nobody plays tic-tac-toe, then the sweep.
  const war = playing({ defcon: 2, missiles: [{ from: [37, 56], to: [-77, 39], progress: 0.6 }] });
  const over = playing({ status: "NO-WIN", defcon: 1 });
  const scene = fixtureScene("96-the-chain-plays-the-ending");
  const beat = (what) => scene.events.find((e) => e.what === what).at / 22;
  const boards = beat("TTT");
  assert.ok(boards < beat("CODE") && beat("CODE") < beat("STRATEGY"), "the boards come before the code and the table");
  const d = new Director();
  const start = 10 + 0.7;
  const seen = frames(d, 5, 10, () => [war, 1]);
  d.scene(scene, 10);
  seen.push(...frames(d, 10, start + beat("GREETING") + 5, (now) => [now < 12 ? war : over, 1]));
  assert.deepEqual(stagesOf(seen), ["attack", "ttt", "dark", "sweep", "dark", "closing"]);
  const at = (t) => seen.find((f) => f.now >= start + t).show;
  assert.equal(at(boards - 0.2).stage, "attack", "the war's picture while its last report is on the terminal");
  assert.equal(at(boards + 0.2).stage, "ttt");
  assert.equal(at(beat("STRATEGY") + 0.2).sweep.names[0], "USSR FIRST STRIKE");
  assert.deepEqual(at(beat("GREETING") + 2).closing, ["GREETINGS PROFESSOR FALKEN"]);
});

test("a feed that goes quiet while the wall waits does not freeze it on the sweep's first frame", () => {
  const war = playing({ defcon: 2, missiles: [{ from: [37, 56], to: [-77, 39], progress: 0.6 }] });
  const over = playing({ status: "NO-WIN", defcon: 1 });
  // The war ends at 9 s and that frame is the last the wall hears: its link
  // dropped. The feed is twelve seconds old, and no longer fresh, from 21 s.
  const d = new Director();
  const seen = frames(d, 5, 9 + ENDING_WAIT_SECONDS + FINALE_SECONDS + 2,
                      (now) => (now < 9 ? [war, 1] : [over, now - 9]));
  assert.deepEqual(stagesOf(seen), ["attack", "dark", "sweep", "dark", "closing", "peace"]);
  const sweep = seen.filter((f) => f.show.stage === "sweep");
  const begins = sweep[0].now;
  assert.ok(Math.abs(begins - (9 + ENDING_WAIT_SECONDS)) < 0.1,
            `the wall's own ending begins when its wait is up, not at ${begins.toFixed(1)} s`);
  // And it moves: no two frames of it are the same moment of the sweep.
  sweep.slice(1).forEach((f, i) => assert.ok(f.show.s > sweep[i].show.s, `the sweep stood still at ${f.now.toFixed(1)} s`));

  // Heard again before the wait is up, nothing has changed on the wall.
  const back = new Director();
  const again = frames(back, 5, 9 + ENDING_WAIT_SECONDS - 1,
                       (now) => (now < 9 ? [war, 1] : now < 60 ? [over, now - 9] : [over, 1]));
  assert.deepEqual(stagesOf(again), ["attack"]);
});

/** The wall's twelve screens 60 times a second from `from` to `to`:
 *  `showAt(t)` is the show at each. */
const screens = (from, to, showAt) => {
  const seen = [];
  for (let n = Math.round(from * 60); n < to * 60; n++) seen.push({ t: n / 60, progs: programs(showAt(n / 60)) });
  return seen;
};
/** Runs of consecutive frames for which `is` holds: [start, seconds]. */
const runs = (seen, is) => {
  const out = [];
  seen.forEach((f, i) => {
    if (!is(f)) return;
    if (i > 0 && is(seen[i - 1])) out.at(-1)[1] += 1 / 60;
    else out.push([f.t, 1 / 60]);
  });
  return out;
};
/** The found code blinks for `blink` seconds at a rate that can be read,
 *  then every screen but the code's is dark for `dark` seconds, the code
 *  alone on its screen, then the maps. */
const assertFoundThenDark = (seen, foundAt, where, blink = 3, dark = 1) => {
  const during = seen.filter((f) => f.t >= foundAt && f.t < foundAt + blink - 1e-9);
  for (const f of during) {
    const p = f.progs[CODE_SCREEN];
    assert.ok(p.k === "off" || (p.k === "code" && p.text === CODE),
              `${where}: ${JSON.stringify(p)} on the code screen ${(f.t - foundAt).toFixed(2)} s after it was found`);
  }
  const lit = runs(during, (f) => f.progs[CODE_SCREEN].k === "code");
  const unlit = runs(during, (f) => f.progs[CODE_SCREEN].k === "off");
  assert.ok(lit.length >= 4 && lit.length <= 7, `${where}: the code flashed ${lit.length} times in ${blink} s`);
  for (const [, seconds] of [...lit, ...unlit]) {
    assert.ok(seconds > 0.2 && seconds < 0.5, `${where}: on or off for ${seconds.toFixed(2)} s is not a readable blink`);
  }
  assert.ok(Math.abs(lit[0][0] - foundAt) < 0.03, `${where}: it is lit as the last character lands`);
  assert.equal(during.at(-1).progs[CODE_SCREEN].k, "code", `${where}: and lit when the screens go`);
  // The other eleven carry on with what they were showing.
  assert.ok(during.every((f) => f.progs.filter((p) => p.k !== "off").length >= 6), `${where}: the wall stays up behind it`);
  const alone = (f) => f.progs[CODE_SCREEN].k === "code" && f.progs[CODE_SCREEN].text === CODE &&
    f.progs.every((p, i) => i === CODE_SCREEN || p.k === "off");
  const off = runs(seen, alone).find(([t]) => t >= foundAt + blink - 0.05);
  assert.ok(off, `${where}: the screens never all went dark`);
  assert.ok(Math.abs(off[0] - (foundAt + blink)) < 0.03, `${where}: dark ${(off[0] - foundAt).toFixed(2)} s after the code was found`);
  assert.ok(Math.abs(off[1] - dark) < 0.03, `${where}: dark for ${off[1].toFixed(2)} s`);
  const after = seen.find((f) => f.t >= foundAt + blink + dark + 0.05);
  assert.ok(after.progs.filter((p) => p.k === "map").length >= 8, `${where}: then the maps of the first strategy`);
  assert.equal(after.progs[CODE_SCREEN].text, CODE);
};

test("the loop: the found code blinks for three seconds, the wall is dark for one, then the sweep", () => {
  const seen = screens(T.found - 2, T.sweep + 2, (t) => demoShow(t));
  const before = seen.find((f) => f.t >= T.found - 0.5).progs[CODE_SCREEN];
  assert.ok(before.k === "code" && before.text !== CODE, "still hunting just before");
  assertFoundThenDark(seen, T.found, "loop");
  assert.equal(T.blank - T.found, 3);
  assert.equal(T.sweep - T.blank, 1);
  // Tic-tac-toe plays on behind the blinking code.
  assert.ok(seen.find((f) => f.t >= T.found + 1).progs.filter((p) => p.k === "ttt").length >= 6);
});

test("a tic-tac-toe ending: the code is found as the terminal says, blinks, and the wall goes dark with its screen", () => {
  // The executive's own lengths (wopr/ending.f, RUNEND): CODE 66 character
  // times before the clear, the clear 22 before the first strategy.
  const scene = {
    type: "scene", char_ms: 1000 / 22, lead_ms: 700,
    events: [
      ...Array.from({ length: 73 }, (_, n) => ({ at: n * 10, what: "TTT", arg: n % 10 === 9 ? "XOXOXXOXO" : "X........" })),
      { at: 721 - 66, what: "CODE", arg: "" },
      { at: 721, what: "DARK", arg: "" },
      { at: 743, what: "STRATEGY", arg: "1 USSR FIRST STRIKE" },
      { at: 809, what: "NONE", arg: "1" },
      { at: 831, what: "VERDICT", arg: "" },
    ],
  };
  // In the order the executive lists them: the game's boards, then its own.
  assert.ok(scene.events.findIndex((e) => e.what === "CODE") > scene.events.findLastIndex((e) => e.what === "TTT"));
  const cs = cues(scene);
  const found = at(721 - 66);
  const times = lockTimes(0, found + 1, (s) => endingAt(cs, s, s).locked);
  assert.ok(Math.abs(times[9] - found) < 0.1, `the last character locks at ${times[9].toFixed(1)} s, CODE is at ${found.toFixed(1)} s`);
  const seen = screens(found - 2, at(743) + 2, (s) => endingAt(cs, s, s));
  assertFoundThenDark(seen, found, "tic-tac-toe ending");
  assert.ok(seen.find((f) => f.t >= found + 1).progs.filter((p) => p.k === "ttt").length >= 6, "the boards play on");
  assertHunted(shownBy(0, found + 0.2, (s) => codeScreen(endingAt(cs, s, s))), "tic-tac-toe ending");
});

test("a war's ending: the code blinks over the war's picture, a dark second, then the table", () => {
  const war = playing({ defcon: 2, missiles: [{ from: [37, 56], to: [-77, 39], progress: 0.6 }] });
  const over = playing({ status: "NO-WIN", defcon: 1 });
  for (const name of ["94-a-war-ended-after-tictactoe-runs-the-ending-at-once", "99-a-war-the-room-followed-with-tictactoe-ends-at-once"]) {
    const scene = fixtureScene(name);
    const beat = (what) => scene.events.find((e) => e.what === what).at;
    assert.equal(beat("DARK") - beat("CODE"), 66, `${name}: three seconds from the code to the dark`);
    assert.equal(beat("STRATEGY") - beat("DARK"), 22, `${name}: one second of dark`);
    const d = new Director();
    for (let now = 5; now < 10; now += 1 / 30) d.show(now, war, 1);
    d.scene(scene, 10);
    const start = 10.7;
    const seen = screens(10, start + beat("STRATEGY") / 22 + 2, (now) => d.show(now, now < 12 ? war : over, 1));
    assertFoundThenDark(seen, start + beat("CODE") / 22, name);
    // What stays up behind the blinking code is the war: maps, not boards.
    const behind = seen.find((f) => f.t >= start + beat("CODE") / 22 + 1).progs;
    assert.ok(behind.filter((p) => p.k === "map").length >= 8);
  }
});

test("the wall's own ending after a war: the code found, a dark second, the sweep", () => {
  const war = playing({ defcon: 2, missiles: [{ from: [37, 56], to: [-77, 39], progress: 0.6 }] });
  const over = playing({ status: "NO-WIN", defcon: 1 });
  const d = new Director();
  for (let now = 5; now < 9; now += 1 / 30) d.show(now, war, 1);
  const sweepAt = 9 + ENDING_WAIT_SECONDS;
  const seen = screens(9, sweepAt + 2, (now) => d.show(now, over, 1));
  assertFoundThenDark(seen, sweepAt - 4, "the wall's own ending");
});

test("the closing lines follow the professor's answer, and then the wall lets go", () => {
  const d = new Director();
  d.scene(SCENE, 0);
  const greeted = 0.7 + at(240) + 2;
  assert.equal(d.show(greeted, null, 99).stage, "closing");
  // Still waiting a minute later: the greeting holds for him.
  assert.deepEqual(d.show(greeted + 60, null, 99).closing, ["GREETINGS PROFESSOR FALKEN"]);
  d.scene({ type: "scene", char_ms: 1000 / 22, lead_ms: 700, events: [{ at: 1, what: "HELLO", arg: "" }] },
          greeted + 60);
  const after = d.show(greeted + 70, null, 99);
  assert.deepEqual(after.closing, [
    "GREETINGS PROFESSOR FALKEN", "", "HELLO", "",
    "A STRANGE GAME.", "THE ONLY WINNING MOVE IS", "NOT TO PLAY.", "",
    "HOW ABOUT A NICE GAME OF CHESS?",
  ]);
  assert.notEqual(d.show(greeted + 200, null, 99).stage, "closing", "back to the loop in the end");
});

test("a line typed during the ending does not cut the wall to the closing lines", () => {
  // Anything typed after the `0` is taken as the professor's answer at once,
  // though the terminal is still on its tic-tac-toe: the closing lines wait
  // behind the rest of the ending on its line. The wall is told HELLO then.
  const d = new Director();
  d.scene(SCENE, 0);
  const seen = frames(d, 0, 2, () => [null, Infinity]);
  d.scene({ type: "scene", char_ms: 1000 / 22, lead_ms: 700, events: [{ at: 1, what: "HELLO", arg: "" }] }, 2);
  const greeting = 0.7 + at(240);
  seen.push(...frames(d, 2, greeting + 6, () => [null, Infinity]));
  assert.deepEqual(stagesOf(seen), ["peace", "ttt", "sweep", "dark", "closing"]);
  const closing = seen.filter((f) => f.show.stage === "closing");
  assert.ok(closing[0].now >= greeting - 0.05, "the closing screen comes when the terminal's does");
  // The greeting is typed out first, alone; then his answer and the verdict.
  const alone = closing.find((f) => f.show.closing.length === 1 && f.show.closing[0] === "GREETINGS PROFESSOR FALKEN");
  assert.ok(alone, "the greeting is typed in full before anything follows it");
  for (const f of closing) assert.ok("GREETINGS PROFESSOR FALKEN".startsWith(f.show.closing[0] ?? ""), JSON.stringify(f.show.closing));
  assert.deepEqual(closing.at(-1).show.closing.slice(0, 5),
                   ["GREETINGS PROFESSOR FALKEN", "", "HELLO", "", "A STRANGE GAME."]);
});

test("a new war outranks a greeting nobody answered, never the ending itself", () => {
  const d = new Director();
  d.scene(SCENE, 0);
  const war = playing({ defcon: 3, missiles: [{ from: [0, 0], to: [1, 1], progress: 0.5 }] });
  assert.equal(d.show(0.7 + at(50), war, 1).stage, "ttt", "the sweep is not interrupted");
  assert.equal(d.show(0.7 + at(240) + 5, war, 1).stage, "attack");
});

test("the dark second after the code is found leaves the code alone on its screen", () => {
  const dark = (T.blank + T.sweep) / 2;
  const show = demoShow(dark);
  assert.equal(show.stage, "dark");
  const progs = programs(show);
  assert.deepEqual(progs[CODE_SCREEN], { k: "code", text: CODE }, "the code stays up");
  for (let i = 0; i < progs.length; i++) {
    if (i !== CODE_SCREEN) assert.equal(progs[i].k, "off", `screen ${i} is dark`);
  }
  // After the verdict the wall goes wholly dark before the closing lines.
  const after = demoShow((T.dark + T.closing) / 2);
  assert.equal(after.stage, "dark");
  assert.ok(programs(after).every((p) => p.k === "off"), "every screen dark after the verdict");
});

// -------------------------------------------------------- the real world

import { climaxShow, quietShow } from "./show.ts";

const room = (over = {}) => ({ type: "room", mode: "real", climax: false, war: "off", ...over });
const strike = playing({ defcon: 3, missiles: [{ from: [37, 56], to: [-115, 36], progress: 0.3 }] });

test("the real world: the wall is quiet for as long as nobody starts a war", () => {
  const d = new Director();
  d.played(room(), 0);
  for (const t of [1, 30, 100, 400, 5000]) {
    const show = d.show(t, null, Infinity);
    assert.equal(show.stage, "peace", `quiet at ${t}s`);
    assert.equal(show.defcon, 5);
    assert.deepEqual(show.tracks, []);
    assert.equal(show.code, null);
  }
  // The same seconds of the loop are well into the attack.
  assert.equal(new Director().show(100, null, Infinity).stage, "ttt");
  assert.equal(programs(quietShow(5000)).length, 12);
});

test("the real world: David's war is on the wall while his terminal is on it, and gone when he hangs up", () => {
  const d = new Director();
  d.played(room(), 0);
  // A war in the room that no terminal is on is not shown.
  assert.equal(d.show(10, strike, 0.5).stage, "peace");
  d.played(room({ war: "on" }), 11);
  const live = d.show(12, strike, 0.5);
  assert.equal(live.stage, "attack");
  assert.equal(live.defcon, 3);
  assert.equal(live.tracks.length, 1);
  // The launch code is the last act's: the same war in the show has it up.
  assert.equal(live.code, null);
  assert.notEqual(new Director().show(12, strike, 0.5).code, null);
  // He hangs up: the exchange says the war was left, and the wall is quiet
  // at once, though the last frame is only a second old.
  d.played(room({ war: "left" }), 20);
  const after = d.show(20.1, strike, 1);
  assert.equal(after.stage, "peace");
  assert.equal(after.defcon, 5);
  assert.deepEqual(after.tracks, []);
});

test("the real world: a war that ends is followed by the terminal's ending, never the wall's own", () => {
  const d = new Director();
  d.played(room({ war: "on" }), 0);
  assert.equal(d.show(5, strike, 1).stage, "attack");
  const over = playing({ status: "NO-WIN", defcon: 1 });
  assert.equal(d.show(9, over, 1).stage, "attack", "the last picture is held for the ending");
  // No scene ever comes (the line dropped as the war ended): quiet, with no
  // sweep of the wall's own however long it is left.
  for (const t of [40, 100, 100 + ENDING_WAIT_SECONDS, 400]) {
    assert.equal(d.show(t, over, 1).stage, "peace", `quiet at ${t}s`);
  }
});

test("the last act: the attack builds, then holds with the code half found until an ending comes", () => {
  const d = new Director();
  d.played(room(), 0);
  assert.equal(d.show(50, null, Infinity).stage, "peace");
  d.played(room({ climax: true }), 100);
  assert.equal(d.show(101, null, Infinity).stage, "detect");
  const building = d.show(100 + 25, null, Infinity);
  assert.equal(building.stage, "attack");
  assert.ok(building.tracks.length > 0);
  // Minutes later it is still there: DEFCON 1, the film's five characters
  // fixed, the other five still being tried.
  const held = [d.show(400, null, Infinity), d.show(400.5, null, Infinity), d.show(2000, null, Infinity)];
  for (const show of held) {
    assert.equal(show.stage, "attack");
    assert.equal(show.defcon, 1);
    assert.equal(show.locked, TTT_LOCKED);
    assert.equal(show.found, undefined);
    CODE_ORDER.forEach((i, rank) => {
      if (rank < TTT_LOCKED) assert.equal(show.code[i], CODE[i], `position ${i} is fixed`);
      else assert.notEqual(show.code[i], CODE[i], `position ${i} is not found`);
    });
    assert.equal(programs(show)[CODE_SCREEN].k, "code");
  }
  assert.notEqual(held[0].code, held[1].code, "the hunt keeps moving while it is held");
  assert.equal(held[0].tracks.length, held[2].tracks.length, "the picture is held");
  // A war still in the room does not take the wall back.
  assert.equal(d.show(2001, strike, 0.5).stage, "attack");
  assert.equal(d.show(2001, strike, 0.5).defcon, 1);
});

test("the last act ends in the terminal's ending: the attack stays up until its first board", () => {
  const d = new Director();
  d.played(room({ climax: true }), 0);
  assert.equal(d.show(300, null, Infinity).stage, "attack");
  // Tic-tac-toe is played by nobody at a console: the scene, and with it the
  // exchange putting the last act behind it.
  d.scene(SCENE, 300);
  d.played(room(), 300.01);
  assert.equal(d.show(300.3, null, Infinity).stage, "attack", "the line has not started yet");
  assert.equal(d.show(300.7 + at(30), null, Infinity).stage, "ttt");
  assert.equal(d.show(300.7 + at(118), null, Infinity).stage, "sweep");
  assert.equal(d.show(300.7 + at(240) + 2, null, Infinity).stage, "closing");
  // Nobody answers the greeting: the wall lets go of it, and is quiet.
  const quiet = d.show(300.7 + at(240) + 700, null, Infinity);
  assert.equal(quiet.stage, "peace");
  assert.equal(quiet.defcon, 5);
});

test("going back to the show puts the loop on again from the top", () => {
  const d = new Director();
  d.played(room({ climax: true }), 0);
  assert.equal(d.show(200, null, Infinity).defcon, 1);
  d.played({ type: "room", mode: "show", climax: false, war: "off" }, 200);
  assert.equal(d.show(201, null, Infinity).stage, "peace");
  assert.equal(d.show(200 + T.attack + 1, null, Infinity).stage, "attack");
  assert.equal(climaxShow(0).stage, "detect");
});

// ------------------------------------------- the last act, on David's targets

/** Where the attack's tracks are bound, as the places they land on. */
const boundFor = (show) => show.tracks.map((t) => t.b.join(","));
/** Where the wall has a place, as `boundFor` gives it. */
const placeAt = (name) => [...US_CITIES_FOR_TEST, ...BASES_FOR_TEST].find((p) => p.name === name).at.join(",");

test("the last act is the war the player typed: Miami and Houston, not Seattle", () => {
  const d = new Director();
  d.played(room({ war: "on" }), 0);
  d.show(1, aimedWar(MIAMI_HOUSTON, 0), 0.5);
  // The warheads land, he hangs up, the wall is quiet for days...
  d.show(20, playing({ defcon: 1, missiles: [{ from: [-101, 48], to: [37, 56], progress: 0.5 }] }), 0.5);
  d.played(room({ war: "left" }), 30);
  assert.equal(d.show(31, null, Infinity).stage, "peace");
  // ...and the machine is still playing his game.
  d.played(room({ climax: true }), 1000);
  const show = d.show(1000 + 40, null, Infinity);
  assert.equal(show.stage, "attack");
  const progs = programs(show);
  const names = namesOn(progs);
  assert.ok(names.includes("MIAMI") && names.includes("HOUSTON"), `named: ${names}`);
  for (const film of ["SEATTLE", "LAS VEGAS"]) {
    assert.ok(!names.includes(film), `${film} is on the last act of a war on Miami and Houston`);
  }
  assert.equal(progs[0].map, "usa", "the first screen zooms in on Miami");
  assert.deepEqual(progs[0].names.map((n) => n.name), ["MIAMI"]);
  // The bundles over the pole are aimed at what he typed, not at the film's.
  const bound = boundFor(show);
  assert.ok(bound.includes(placeAt("MIAMI")) && bound.includes(placeAt("HOUSTON")), "salvos on Miami and Houston");
  assert.ok(!bound.includes(placeAt("SEATTLE")) && !bound.includes(placeAt("LAS VEGAS")), "no salvo on Seattle or Las Vegas");
  // The rest of the last act is the film's: the bases, the exchange, the hunt.
  const film = climaxShow(40);
  assert.equal(show.tracks.length, film.tracks.length);
  assert.equal(show.defcon, film.defcon);
  assert.equal(show.code, film.code);
  for (const base of ["LORING", "GRAND FORKS"]) assert.ok(bound.includes(placeAt(base)), `salvo on ${base}`);
  // Held for minutes, it is still his war.
  assert.ok(namesOn(programs(d.show(3000, null, Infinity))).includes("MIAMI"));
  // And the maps tic-tac-toe has not reached yet keep it.
  d.scene(SCENE, 3000);
  d.played(room(), 3000.01);
  const ttt = d.show(3000.7 + at(30), null, Infinity);
  assert.equal(ttt.stage, "ttt");
  assert.equal(programs(ttt)[0].map, "usa");
  assert.deepEqual(programs(ttt)[0].names.map((n) => n.name), ["MIAMI"]);
});

test("the last act with no war remembered plays the film's Seattle and Las Vegas", () => {
  const d = new Director();
  d.played(room({ climax: true }), 0);
  const show = d.show(40, null, Infinity);
  const progs = programs(show);
  assert.equal(progs[0].map, "northwest");
  assert.deepEqual(progs[0].names.map((n) => n.name), ["SEATTLE"]);
  assert.ok(namesOn(progs).includes("LAS VEGAS"));
  assert.ok(boundFor(show).includes(placeAt("SEATTLE")) && boundFor(show).includes(placeAt("LAS VEGAS")));
  assert.deepEqual(show, climaxShow(40));
  // Nor does a war played before the room changed how it is played carry over.
  const e = new Director();
  e.show(1, aimedWar(MIAMI_HOUSTON, 0), 0.5);
  e.played(room({ climax: true }), 10);
  assert.ok(!namesOn(programs(e.show(50, null, Infinity))).includes("MIAMI"));
});

test("the last act on a single target, or on the other side's cities", () => {
  const one = climaxShow(40, false, [{ name: "OMAHA", at: [-96, 41] }]);
  const progs = programs(one);
  assert.deepEqual(progs[0].names.map((n) => n.name), ["OMAHA"]);
  assert.ok(!namesOn(progs).includes("LAS VEGAS"));
  assert.ok(boundFor(one).includes("-96,41"));
  // Playing the United States, his targets are Soviet: they are struck from
  // the missile fields, and the first screen zooms in there.
  const moscow = climaxShow(40, false, [{ name: "MOSCOW", at: [37.6, 55.8] }]);
  const strike = moscow.tracks.find((t) => t.b.join(",") === "37.6,55.8" && t.n === 5);
  assert.ok(strike && strike.a[0] < -30, "launched from the United States");
  assert.equal(programs(moscow)[0].map, "europe");
});
