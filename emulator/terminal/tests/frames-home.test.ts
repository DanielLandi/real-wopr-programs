// The consumer end of the shaped link (real-wopr#123): drive the extracted
// frame handler with payloads chunked exactly the way the relay's era shaper
// emits them, and assert what the terminal would end up displaying. Both
// shipped surface bugs lived here — a handler that acted on a chunk instead
// of the reassembled message, and buffers that survived a redial.
//
// The screen is one stream with one cursor. `output` is text; `prompt` is
// not — it is the turn marker (the far end is reading a line, and whether to
// show it), and nothing draws a prompt from it.

import test from "node:test";
import assert from "node:assert/strict";
import { HomeFrameHandler, type FrameEvent, type Phase } from "../src/frames.ts";

// Shape a payload the way the relay does on the wire: one character per
// frame on a dial-up line, with eom only on the last (docs/comms-protocol.md
// §3). The producer side of this contract is proven against the real
// LinkShaper in emulator/relay/tests/shaper.test.ts. Surfaces and the comms
// layer are separate modules of the federation and share only the wire spec,
// so this test reproduces the shape from the spec instead of importing the
// relay's shaper. ASCII payloads only, so slicing by character equals
// slicing by byte.
function shaped(kind: string, payload: string, quantum = 1): FrameEvent[] {
  const frames: FrameEvent[] = [];
  for (let i = 0; i < payload.length; i += quantum) {
    frames.push({
      type: "frame",
      frame: {
        v: 1,
        session: "s1",
        seq: frames.length,
        kind,
        link: "dialup-220",
        payload: payload.slice(i, i + quantum),
        eom: i + quantum >= payload.length,
      },
    } as FrameEvent);
  }
  return frames;
}

const NO_CARRIER = {
  type: "frame",
  frame: { v: 1, session: "s1", seq: 0, kind: "control", link: "dialup-220", payload: "NO CARRIER", eom: true },
} as FrameEvent;

/** A recorder standing where page.tsx's refs and peripherals stand. */
function harness(phase: Phase = "connected") {
  const state = {
    phase,
    text: "",
    ready: [] as boolean[],
    clears: 0,
    downs: 0,
    modem: [] as string[],
    spoken: [] as string[],
  };
  const handler = new HomeFrameHandler({
    getPhase: () => state.phase,
    setPhase: (p) => {
      state.phase = typeof p === "function" ? p(state.phase) : p;
    },
    appendText: (s) => {
      state.text += (state.text === "" || state.text.endsWith("\n") ? "" : "\n") + s;
    },
    appendRaw: (s) => {
      state.text += s;
    },
    ready: (noecho) => state.ready.push(noecho),
    clearScreen: () => {
      state.clears += 1;
      state.text = "";
    },
    lineDown: () => {
      state.downs += 1;
    },
    playModem: (st) => state.modem.push(st),
    speakLine: (l) => state.spoken.push(l),
  });
  return { state, handler };
}

test("the turn marker arrives in pieces and is read whole", () => {
  // "NOECHO" crosses a dial-up line as six frames. A handler that tested each
  // frame's payload would never see it — the hazard every chunked kind has.
  const { state, handler } = harness();
  const frames = shaped("prompt", "NOECHO");
  assert.ok(frames.length > 1, "a marker that fits one frame would not prove the hazard");
  for (const e of frames.slice(0, -1)) handler.onEvent(e);
  assert.deepEqual(state.ready, [], "nothing is signalled until the message completes");
  handler.onEvent(frames.at(-1)!);
  assert.deepEqual(state.ready, [true]);
  for (const e of shaped("prompt", "ECHO")) handler.onEvent(e);
  assert.deepEqual(state.ready, [true, false]);
});

test("a marker puts nothing on the screen: there is no prompt to draw", () => {
  const { state, handler } = harness();
  for (const e of shaped("output", "LOGON:  ")) handler.onEvent(e);
  for (const e of shaped("prompt", "ECHO")) handler.onEvent(e);
  assert.equal(state.text, "LOGON:  ", "the question is the text the far end printed, and only that");
});

test("a call that connects clears the screen and prints no banner", () => {
  // The film's LOGON: stands alone at the top of the tube. No CONNECT line,
  // so no baud on it to keep in step with anything.
  const { state, handler } = harness("dialing");
  state.text = "NUMBER TO DIAL:  399-2364\nDIALING (311) 399-2364\nRINGING\n";
  const frames = shaped("handshake", "CONNECTED CONNECT 220");
  for (const e of frames.slice(0, -1)) handler.onEvent(e);
  // Nothing acts until the message completes.
  assert.deepEqual(state.modem, []);
  assert.equal(state.phase, "dialing");
  handler.onEvent(frames.at(-1)!);
  assert.deepEqual(state.modem, ["CONNECTED"]);
  assert.equal(state.phase, "connected");
  assert.equal(state.clears, 1);
  assert.equal(state.text, "");
});

test("the ritual prints only what a person waiting needs: ringing, or that it failed", () => {
  const { state, handler } = harness("dialing");
  for (const st of ["DIALING DIALING...", "RINGING RINGING", "CARRIER_DETECT CARRIER DETECTED",
                    "HANDSHAKE HANDSHAKE"]) {
    for (const e of shaped("handshake", st)) handler.onEvent(e);
  }
  // Every state still reaches the modem's speaker.
  assert.deepEqual(state.modem, ["DIALING", "RINGING", "CARRIER_DETECT", "HANDSHAKE"]);
  assert.equal(state.text, "RINGING\n");
  assert.doesNotMatch(state.text, /[░▒▓]/, "no shade-glyph line: a 1983 tube has no such characters");
});

test("output streams by appending each character; completed lines are spoken", () => {
  const { state, handler } = harness();
  const payload = "GREETINGS PROFESSOR FALKEN.\nSHALL WE PLAY A GAME?\n";
  for (const e of shaped("output", payload)) handler.onEvent(e);
  assert.equal(state.text, payload);
  assert.deepEqual(state.spoken, ["GREETINGS PROFESSOR FALKEN.", "SHALL WE PLAY A GAME?"]);
});

test("regression: a drop mid-marker must not leak into the next call's marker", () => {
  // A line drop between a marker's first and last chunk strands a fragment.
  // dial() calls resetCall(); without it the fragment prefixes the next
  // call's first marker, and "NOENOECHO" is not NOECHO: an access code typed
  // at the next prompt would be shown.
  const { state, handler } = harness();
  const quanta = shaped("prompt", "NOECHO");
  handler.onEvent(quanta[0]);
  handler.onEvent(quanta[1]); // "NO" — then the carrier drops
  handler.onEvent({ type: "close" });
  handler.resetCall(); // what dial() does on redial
  state.phase = "connected";
  for (const e of shaped("prompt", "NOECHO")) handler.onEvent(e);
  assert.deepEqual(state.ready, [true]);

  // Prove the test discriminates: the same sequence without resetCall()
  // reproduces the leak this guards against.
  const leaky = harness();
  leaky.handler.onEvent(quanta[0]);
  leaky.handler.onEvent(quanta[1]);
  leaky.handler.onEvent({ type: "close" });
  leaky.state.phase = "connected";
  for (const e of shaped("prompt", "NOECHO")) leaky.handler.onEvent(e);
  assert.deepEqual(leaky.state.ready, [false]);
});

test("a drop mid-handshake must not leak into the next call's handshake", () => {
  const { state, handler } = harness("dialing");
  const quanta = shaped("handshake", "CONNECTED WOPR");
  handler.onEvent(quanta[0]); // "C" — then the carrier drops
  handler.onEvent({ type: "close" });
  assert.equal(state.phase, "no-carrier");
  handler.resetCall();
  state.phase = "dialing";
  for (const e of shaped("handshake", "NO_CARRIER")) handler.onEvent(e);
  // A leaked "C" prefix would make the state word "CNO_CARRIER" — neither
  // a label nor a phase change.
  assert.deepEqual(state.modem, ["NO_CARRIER"]);
  assert.equal(state.phase, "no-carrier");
  assert.match(state.text, /NO CARRIER\n$/);
});

test("a control NO CARRIER prints once; the WS close behind it stays silent", () => {
  const { state, handler } = harness();
  handler.onEvent(NO_CARRIER);
  assert.equal(state.phase, "no-carrier");
  handler.onEvent({ type: "close" }); // the comms layer closes right after
  assert.equal(state.text.match(/NO CARRIER/g)!.length, 1);
  assert.equal(state.downs, 1, "and the keyboard is handed back once, not twice");
});

test("two control NO CARRIERs for one drop still announce once", () => {
  // One hang-up, one announcement — whichever layer signals it, and however
  // many times (#49). The node host used to announce the drop itself on top
  // of the comms layer's signal, which is how a period system's sign-off
  // printed NO CARRIER twice. The node no longer does, but the guard belongs
  // here too: this handler is what owns the rendering, and it must not be
  // one duplicated signal away from showing the same defect again.
  const { state, handler } = harness();
  handler.onEvent(NO_CARRIER);
  handler.onEvent(NO_CARRIER);
  handler.onEvent({ type: "close" });
  assert.equal(state.text.match(/NO CARRIER/g)!.length, 1);
  assert.equal(state.downs, 1);
  // A later, genuinely separate call announces again.
  handler.resetCall();
  state.phase = "connected";
  handler.onEvent(NO_CARRIER);
  assert.equal(state.text.match(/NO CARRIER/g)!.length, 2);
  assert.equal(state.downs, 2);
});

test("the refusal, the lost carrier, and the keyboard back at the local machine", () => {
  // The film's failed logon, end to end on the terminal's side: the far end
  // says its two lines and hangs up; the local machine says NO CARRIER under
  // them, a line skipped; and the page is told the keyboard is its own again.
  const { state, handler } = harness();
  for (const e of shaped("output", "\nINDENTIFICATION NOT RECOGNIZED BY SYSTEM\n--CONNECTION TERMINATED--")) {
    handler.onEvent(e);
  }
  handler.onEvent(NO_CARRIER);
  assert.equal(state.text,
    "\nINDENTIFICATION NOT RECOGNIZED BY SYSTEM\n--CONNECTION TERMINATED--\n\nNO CARRIER\n");
  assert.equal(state.phase, "no-carrier");
  assert.equal(state.downs, 1);
});

test("an unexpected close with no control frame announces NO CARRIER itself", () => {
  const { state, handler } = harness("connected");
  handler.onEvent({ type: "close" });
  assert.equal(state.text, "\nNO CARRIER\n");
  assert.equal(state.phase, "no-carrier");
  // The line is gone, so the keyboard goes back to the local machine —
  // otherwise it answers under PANAMAC's "READY:" (#26).
  assert.equal(state.downs, 1);
  // Idle close (our own hangup path detaches first, but stay defensive): it
  // is not a carrier loss, prints nothing, changes no phase and hands
  // nothing back.
  const idle = harness("idle");
  idle.handler.onEvent({ type: "close" });
  assert.equal(idle.state.text, "");
  assert.equal(idle.state.phase, "idle");
  assert.equal(idle.state.downs, 0);
});

test("a call that never comes up hands the keyboard back too", () => {
  for (const state_ of ["NO_CARRIER NO CARRIER", "BUSY BUSY"]) {
    const { state, handler } = harness("dialing");
    for (const e of shaped("handshake", state_)) handler.onEvent(e);
    assert.equal(state.phase, "no-carrier");
    assert.equal(state.downs, 1);
  }
});
