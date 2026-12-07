// Joshua rings David back. The phone can be answered, declined, or put down
// mid-call, by keyboard or button, here or from the war room. Walked through
// the states the terminal is in.
import test from "node:test";
import assert from "node:assert/strict";
import { hangUpMove, lineState, seatFrameWanted, lineButtons } from "./line.ts";

test("at the dialer there is nothing to hang up and no buttons", () => {
  assert.equal(hangUpMove("idle", false, false), null);
  assert.equal(lineState("idle", false), "idle");
  assert.deepEqual(lineButtons("idle", false), []);
});

test("the phone rings: ANSWER and HANG UP; hanging up declines it", () => {
  assert.equal(lineState("ringing", false), "ringing");
  assert.deepEqual(lineButtons("ringing", false), ["answer", "hangup"]);
  assert.equal(hangUpMove("ringing", false, false), "decline");
  // ...even with a dead link left over from a call David dialled earlier,
  // which is everyone: Joshua only rings back a visitor he has spoken to.
  assert.equal(hangUpMove("ringing", false, true), "decline");
  assert.equal(seatFrameWanted("ringing", false), false);
});

test("answered: HANG UP ends the call-back on the seat, not the old link", () => {
  assert.equal(lineState("connected", true), "call");
  assert.deepEqual(lineButtons("connected", true), ["hangup"]);
  assert.equal(hangUpMove("connected", true, false), "end-callback");
  assert.equal(hangUpMove("connected", true, true), "end-callback");
  assert.equal(seatFrameWanted("connected", true), true);
});

test("hung up: back at the dialer, and the machine's last frames stay off the screen", () => {
  // The page sets the phase to idle and clears the call-back the moment it
  // hangs up; anything still in flight on the seat is dropped.
  assert.equal(seatFrameWanted("idle", false), false);
  assert.equal(lineState("idle", false), "idle");
  assert.deepEqual(lineButtons("idle", false), []);
});

test("a call David dialled is hung up on its link, and has no buttons", () => {
  assert.equal(hangUpMove("connected", false, true), "end-dialled");
  assert.equal(hangUpMove("dialing", false, true), "end-dialled");
  assert.equal(lineState("connected", false), "idle", "the room's status already shows a dialled call");
  assert.deepEqual(lineButtons("connected", false), []);
  assert.equal(seatFrameWanted("connected", false), false);
});
