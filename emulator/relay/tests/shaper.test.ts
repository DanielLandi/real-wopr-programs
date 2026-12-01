// Constraint-shaper tests (docs/comms-protocol.md §7): throughput, parity,
// toggle, plus envelope framing round-trips.

import { test } from "node:test";
import assert from "node:assert/strict";
import { LinkShaper, costs, DRAWN } from "../src/shaper.ts";
import { chunkPayload, reassemble, type Envelope } from "../src/envelope.ts";
import { DEFAULT_CONFIG, type LinkProfile } from "../src/config.ts";

const collect = () => {
  const frames: Envelope[] = [];
  return { frames, deliver: (e: Envelope) => frames.push(e) };
};

const done = (shaperFrames: Envelope[], expectedMessages: number) =>
  new Promise<void>((resolve) => {
    const tick = () => {
      if (shaperFrames.filter((f) => f.eom).length >= expectedMessages) resolve();
      else setTimeout(tick, 5);
    };
    tick();
  });

test("throughput: bytes are released at the profile's baud rate, not instantly", async () => {
  // 3000 baud / 10 bits-per-char = 300 chars/s. The bucket starts EMPTY (a
  // real line never bursts), so 450 bytes take ~1.5s end to end.
  const profile: LinkProfile = {
    baud: 3000, bits_per_char: 10, latency_ms: 0, jitter_ms: 0,
    frame_bytes: 30, handshake: "none",
  };
  const { frames, deliver } = collect();
  const shaper = new LinkShaper(profile, "test-3000", "s1", deliver);
  const payload = "X".repeat(450);
  const t0 = performance.now();
  shaper.send({ kind: "output", payload });
  await done(frames, 1);
  const elapsed = (performance.now() - t0) / 1000;
  shaper.close();

  assert.ok(elapsed >= 1.2, `finished too fast (${elapsed.toFixed(3)}s) — limitation not real`);
  assert.ok(elapsed <= 2.5, `took too long (${elapsed.toFixed(3)}s)`);
  assert.equal(reassemble(frames).join(""), payload);
  // Quantized emission: at least one envelope per frame, likely more.
  assert.ok(frames.length >= Math.ceil(450 / 30));
  assert.ok(frames.every((f, i) => f.seq === i));
});

test("parity: authentic and fast modes reassemble to identical bytes", async () => {
  const payload = "GREETINGS PROFESSOR FALKEN.\nSHALL WE PLAY A GAME?\n" + "A".repeat(200);
  const authentic: LinkProfile = {
    baud: 9600, bits_per_char: 10, latency_ms: 5, jitter_ms: 3,
    frame_bytes: 64, handshake: "none",
  };
  const off: LinkProfile = {
    baud: 0, bits_per_char: 10, latency_ms: 0, jitter_ms: 0,
    frame_bytes: 64, handshake: "none",
  };

  const a = collect();
  const sa = new LinkShaper(authentic, "leased-9600", "s1", a.deliver);
  sa.send({ kind: "output", payload });
  await done(a.frames, 1);
  sa.close();

  const f = collect();
  const sf = new LinkShaper(off, "off", "s1", f.deliver);
  sf.send({ kind: "output", payload });
  await done(f.frames, 1);
  sf.close();

  assert.deepEqual(reassemble(a.frames), reassemble(f.frames));
  // Fast mode still applies framing and envelopes (§6) — only timing differs.
  assert.equal(f.frames.length, a.frames.length);
  assert.ok(f.frames.length > 1);
  assert.ok(f.frames.every((fr, i) => fr.seq === i && fr.v === 1 && fr.link === "off"));
});

test("ordering: jitter never reorders frames", async () => {
  const profile: LinkProfile = {
    baud: 0, bits_per_char: 10, latency_ms: 10, jitter_ms: 10,
    frame_bytes: 8, handshake: "none",
  };
  const { frames, deliver } = collect();
  // Adversarial rng: alternate extreme jitter values.
  let i = 0;
  const rng = () => (i++ % 2 === 0 ? 0 : 1);
  const shaper = new LinkShaper(profile, "jittery", "s1", deliver, { rng });
  shaper.send({ kind: "output", payload: "ABCDEFGH".repeat(8) });
  await done(frames, 1);
  shaper.close();
  const seqs = frames.map((f) => f.seq);
  assert.deepEqual(seqs, [...seqs].sort((x, y) => x - y));
  assert.equal(reassemble(frames)[0], "ABCDEFGH".repeat(8));
});

test("ordering: a prompt never overtakes the display it follows", async () => {
  // A system sends DISPLAY then PROMPT back to back, both through the one
  // per-call shaper. The prompt is short and the display is long, so anything
  // resembling a per-kind queue — or a per-message timer — would let the
  // prompt out first and split the display around the input line. One FIFO
  // across kinds is what the terminal client relies on.
  const profile: LinkProfile = {
    baud: 1200, bits_per_char: 10, latency_ms: 10, jitter_ms: 10,
    frame_bytes: 64, handshake: "none",
  };
  const { frames, deliver } = collect();
  let i = 0;
  const rng = () => (i++ % 2 === 0 ? 0 : 1);   // adversarial jitter
  const shaper = new LinkShaper(profile, "dialup-1200", "s1", deliver, { rng });
  const display = "SUBSCRIBER: LIGHTMAN H  BALANCE DUE $0.00\n".repeat(4);
  shaper.send({ kind: "output", payload: display });
  shaper.send({ kind: "prompt", payload: "TEST:" });
  await done(frames, 2);
  shaper.close();

  const kinds = frames.map((f) => f.kind);
  assert.equal(kinds.lastIndexOf("output") < kinds.indexOf("prompt"), true,
    `a prompt frame preceded the tail of the display: ${kinds.join(",")}`);
  const seqs = frames.map((f) => f.seq);
  assert.deepEqual(seqs, [...seqs].sort((x, y) => x - y));
  assert.deepEqual(reassemble(frames), [display, "TEST:"]);
});

test("framing: a prompt is chunked like any other payload at dialup-300", async () => {
  // The shaper never inspects payload (§3), so a prompt gets the same trickle
  // output does — and a consumer that REPLACES rather than appends would keep
  // only the last quantum. This is the real home-terminal profile, so these
  // are the numbers the surfaces actually face.
  const { frames, deliver } = collect();
  const shaper = new LinkShaper(DEFAULT_CONFIG.profiles["dialup-300"],
                                "dialup-300", "s1", deliver);
  shaper.send({ kind: "prompt", payload: "[TTT]>" });
  await done(frames, 1);
  shaper.close();

  assert.ok(frames.length > 1, "a prompt that fits one frame would not prove the hazard");
  assert.equal(frames.filter((f) => f.eom).length, 1);
  assert.equal(frames.at(-1)!.eom, true);
  assert.ok(frames.every((f) => f.kind === "prompt"));
  assert.equal(reassemble(frames).join(""), "[TTT]>");
  // What a replacing consumer would have shown instead.
  assert.notEqual(frames.at(-1)!.payload, "[TTT]>");
});

test("framing: chunker respects byte width and multi-byte boundaries", () => {
  assert.deepEqual(chunkPayload("ABCDE", 2), ["AB", "CD", "E"]);
  assert.deepEqual(chunkPayload("", 64), [""]);
  // 3-byte code points never split mid-character.
  const chunks = chunkPayload("€€€", 4);
  assert.deepEqual(chunks, ["€", "€", "€"]);
});

test("drain: resolves only once every queued byte has reached the surface (issue #62)", async () => {
  // A system's parting words sit in the paced queue when the far end hangs
  // up. Anything that wants them to land needs to know when the line has
  // finished painting — close() alone throws the queue away.
  const profile: LinkProfile = {
    baud: 3000, bits_per_char: 10, latency_ms: 5, jitter_ms: 2,
    frame_bytes: 30, handshake: "none",
  };
  const { frames, deliver } = collect();
  const shaper = new LinkShaper(profile, "test-3000", "s1", deliver);
  const signoff = "PANAMAC OFF. THANK YOU FOR FLYING PAN AM.\n".repeat(4);
  shaper.send({ kind: "output", payload: signoff });

  await shaper.drain();

  assert.deepEqual(reassemble(frames), [signoff],
    "drain resolved with bytes still in the queue or the outbox");
  shaper.close();
});

test("drain: a close mid-drain settles the waiter instead of hanging it", async () => {
  // The error and hang-up paths close without draining. A drain already in
  // flight must not leave its caller awaiting a promise that never settles —
  // that would strand the teardown instead of the bytes.
  const profile: LinkProfile = {
    baud: 300, bits_per_char: 10, latency_ms: 0, jitter_ms: 0,
    frame_bytes: 64, handshake: "none",
  };
  const { frames, deliver } = collect();
  const shaper = new LinkShaper(profile, "dialup-300", "s1", deliver);
  shaper.send({ kind: "output", payload: "X".repeat(600) });   // ~20s at 300 baud
  const drained = shaper.drain();
  setTimeout(() => shaper.close(), 20);

  await drained;    // the test times out rather than fails if this never settles

  assert.equal(frames.filter((f) => f.eom).length, 0,
    "the message completed, so this proves nothing about a close mid-drain");
});

test("drain: a deadline releases the caller with the line still painting (issue #62)", async () => {
  // A drop waits for the parting words, but not forever: a queue that needs
  // minutes at line rate must not hold a socket open for them.
  const profile: LinkProfile = {
    baud: 300, bits_per_char: 10, latency_ms: 0, jitter_ms: 0,
    frame_bytes: 64, handshake: "none",
  };
  const { frames, deliver } = collect();
  const shaper = new LinkShaper(profile, "dialup-300", "s1", deliver);
  shaper.send({ kind: "output", payload: "X".repeat(600) });   // ~20s at 300 baud

  const t0 = performance.now();
  await shaper.drain(80);
  const elapsed = performance.now() - t0;

  assert.ok(elapsed < 1000, `the deadline did not fire (${elapsed.toFixed(0)}ms)`);
  assert.equal(frames.filter((f) => f.eom).length, 0,
    "the line finished painting, so the deadline proved nothing");
  shaper.close();
});

// --- the film's line: typed, not clocked ------------------------------------
//
// David's screen does not run at one speed. Timed off the film (config.ts has
// the frame counts), its words are typed at about 22 characters a second and
// its maps are drawn several times faster; a flat byte rate that matched the
// first would take a minute over the second. `typed` profiles price each
// character instead.

test("typed: words cost a character time each, blank runs nothing, strokes less", () => {
  const price = (s: string) => costs([...s]).cost;
  // GREETINGS PROFESSOR FALKEN. — every character typed, the single spaces
  // between words and the full stop on the end included: the film shows one
  // character per frame straight through them.
  assert.deepEqual(price("A B."), [1, 1, 1, 1]);
  assert.equal(price("GREETINGS PROFESSOR FALKEN.").reduce((a, b) => a + b, 0), 27);
  // A run of blanks is skipped, not spaced along — the gap between two
  // columns, the indent of a list, the cursor room after LOGON:.
  assert.deepEqual(price("LOGON:  "), [1, 1, 1, 1, 1, 1, 0, 0]);
  assert.deepEqual(price("  1.    UNITED"), [0, 0, 1, 1, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1]);
  // Marks that touch a letter or digit are writing (IT'S, 6/23/73)...
  assert.deepEqual(price("IT'S"), [1, 1, 1, 1]);
  assert.deepEqual(price("6/23"), [1, 1, 1, 1]);
  // ...and marks that do not are drawing: a coastline, a rule, a board.
  assert.deepEqual(price("__/'--"), Array(6).fill(DRAWN));
  assert.deepEqual(price(" | "), [0, DRAWN, 0]);
  // Line feeds are typed; a form feed is not a character on the screen.
  assert.deepEqual(price("A\n\fB"), [1, 1, 0, 1]);
});

test("typed: shift-out to shift-in is drawn, and the state carries across messages", () => {
  const first = costs([..."RUN\x0eU.S. FIRST"]);
  assert.deepEqual(first.cost, [1, 1, 1, 0, ...Array(10).fill(DRAWN)]);
  assert.equal(first.level, 1, "still shifted out when the message ends");
  const second = costs([..."STRIKE\x0fNONE"], first.level);
  assert.deepEqual(second.cost, [...Array(6).fill(DRAWN), 0, 1, 1, 1, 1]);
  assert.equal(second.level, 0);
});

test("typed: the underline's DC2 and DC4 cost nothing", () => {
  assert.deepEqual(costs([..."A\x12B\x14C"]).cost, [1, 0, 1, 0, 1]);
});

test("typed: shifted out twice is put down at once, and SYN holds the line", () => {
  // A board lands at once, then three character times of nothing.
  const frame = costs([..."\x0e\x0e\f X | O\n---\x16\x16\x16"]);
  assert.deepEqual(frame.cost, [0, 0, ...Array(11).fill(0), 1, 1, 1]);
  assert.equal(frame.level, 2);
  // A third shift-out is no faster than the second; SI ends both.
  const back = costs([..."\x0eA\x16\x0fB"], frame.level);
  assert.deepEqual(back.cost, [0, 0, 1, 0, 1]);
  assert.equal(back.level, 0);
  // A hold costs the same on a typed stretch: it is the line's own clock.
  assert.deepEqual(costs([..."A\x16B"]).cost, [1, 1, 1]);
});

test("a hold is one of David's character times on every line", async () => {
  // On a line twice as fast as David's, a SYN costs two of its characters.
  assert.deepEqual(costs([..."A\x16"], 0, 2).cost, [1, 2]);
  // NORAD's 9600-baud circuit: a board put down at once, then eleven SYN.
  // At a byte each the board alone would take two seconds; it costs nothing,
  // and the holds take half a second, as on David's line.
  const frames: Envelope[] = [];
  const profile = { ...DEFAULT_CONFIG.profiles["leased-9600"], latency_ms: 0, jitter_ms: 0 };
  const shaper = new LinkShaper(profile, "leased-9600", "s1", (e) => frames.push(e));
  const payload = "\x0e\x0e\f" + "X".repeat(2000) + "\x16".repeat(11) + "\x0f";
  const started = performance.now();
  shaper.send({ kind: "output", payload });
  await shaper.drain();
  const took = performance.now() - started;
  assert.ok(took > 420 && took < 800, `the frame and its holds took ${took.toFixed(0)} ms`);
  assert.equal(reassemble(frames).join(""), payload);
});

test("typed: one frame per typed character, skipped blanks riding with the next", async () => {
  const frames: Envelope[] = [];
  const profile: LinkProfile = {
    baud: 200000, bits_per_char: 10, latency_ms: 0, jitter_ms: 0,
    frame_bytes: 64, handshake: "dialup", quantum_bytes: 1, typed: true,
  };
  const shaper = new LinkShaper(profile, "dialup-220", "s1", (e) => frames.push(e));
  shaper.send({ kind: "output", payload: "LOGON:  " });
  await shaper.drain();
  // Six typed characters, then the two blanks of cursor room in the last
  // frame: nothing on the screen ever arrives in clumps of text.
  assert.deepEqual(frames.map((f) => f.payload), ["L", "O", "G", "O", "N", ":", "  "]);
  assert.equal(frames.filter((f) => f.eom).length, 1);
  assert.equal(frames.at(-1)!.eom, true);
  assert.equal(reassemble(frames).join(""), "LOGON:  ");

  frames.length = 0;
  shaper.send({ kind: "output", payload: "A      B" });
  await shaper.drain();
  assert.deepEqual(frames.map((f) => f.payload), ["A", "      B"]);
});

test("typed: the turn marker is a signal, not text — whole, in order, and free", async () => {
  const frames: Envelope[] = [];
  const profile: LinkProfile = {
    // Slow enough that pacing the marker's four letters would be measurable.
    baud: 500, bits_per_char: 10, latency_ms: 0, jitter_ms: 0,
    frame_bytes: 64, handshake: "dialup", quantum_bytes: 1, typed: true,
  };
  const shaper = new LinkShaper(profile, "dialup-220", "s1", (e) => frames.push(e));
  shaper.send({ kind: "output", payload: "OK" });
  shaper.send({ kind: "prompt", payload: "NOECHO" });
  const started = performance.now();
  await shaper.drain();
  const took = performance.now() - started;
  assert.deepEqual(frames.map((f) => [f.kind, f.payload]),
    [["output", "O"], ["output", "K"], ["prompt", "NOECHO"]]);
  // Two characters at 50/s is ~20 ms; six more would be ~120 ms on top.
  assert.ok(took < 100, `the marker was paced like text (${took.toFixed(0)} ms)`);
});

test("typed: the rate is the profile's — 22 characters a second on David's line", async () => {
  const frames: Array<{ at: number }> = [];
  const profile = { ...DEFAULT_CONFIG.profiles["dialup-220"], latency_ms: 0 };
  const shaper = new LinkShaper(profile, "dialup-220", "s1", () => frames.push({ at: performance.now() }));
  shaper.send({ kind: "output", payload: "HOW ARE YOU" });
  await shaper.drain();
  assert.equal(frames.length, 11);
  const span = frames.at(-1)!.at - frames[0].at;
  // Ten character times at 22/s is 455 ms. Timers are coarse; a wide margin
  // still tells 22/s from the 60/s this line used to run at (167 ms).
  assert.ok(span > 380 && span < 650, `11 characters took ${span.toFixed(0)} ms`);
});

test("every line keeps time over an ending's worth of holds", async () => {
  // The NORAD wall plays the ending by the clock from the executive's count
  // of character times; the terminal gets it at the shaper's pace. After a
  // wait the bucket used to cap its credit at one quantum, which lost what
  // the timer overslept on every wait (David's line ran 1-2% slow, the wall
  // most of a second ahead by the greeting) and, where a hold is more than
  // one of the line's characters (300 baud and up), lost the part of the
  // hold already waited for, so the debt was paid twice (1200 baud: 85% slow).
  const lines = ["dialup-220", "dialup-300", "dialup-600", "dialup-1200", "leased-9600"];
  const took = await Promise.all(lines.map(async (name) => {
    const frames: Envelope[] = [];
    const profile = { ...DEFAULT_CONFIG.profiles[name], latency_ms: 0, jitter_ms: 0 };
    const shaper = new LinkShaper(profile, name, "s1", (e) => frames.push(e));
    // 88 holds: four seconds of David's line, on any line.
    const payload = "\x0e\x0e\f" + "\x16".repeat(88) + "\x0f";
    const started = performance.now();
    shaper.send({ kind: "output", payload });
    await shaper.drain();
    assert.equal(reassemble(frames).join(""), payload);
    return [name, Math.round(performance.now() - started)] as const;
  }));
  for (const [name, ms] of took) {
    assert.ok(ms > 3950 && ms < 4020, `${name}: 88 holds took ${ms} ms, not 4000`);
  }
});
