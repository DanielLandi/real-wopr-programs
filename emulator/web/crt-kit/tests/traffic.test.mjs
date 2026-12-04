// The line monitor lights a lamp only when a link reports a frame, so what a
// link reports must be what crossed its socket: one report per frame, in each
// direction, with the room of the page it is on.

import test from "node:test";
import assert from "node:assert/strict";
import { WoprLink } from "../src/link.ts";
import { ROLL_CALL, TRAFFIC_CHANNEL, roomOf } from "../src/traffic.ts";

const OPEN = 1;
const CLOSED = 3;

function withFakeSocket(t) {
  const made = [];
  class FakeWebSocket {
    static OPEN = OPEN;
    constructor(url) {
      this.url = url;
      this.readyState = 0;
      this.sent = [];
      made.push(this);
    }
    send(data) { this.sent.push(data); }
    close() { this.readyState = CLOSED; this.onclose?.(); }
    accept() { this.readyState = OPEN; this.onopen?.(); }
    deliver(frame) { this.onmessage?.({ data: JSON.stringify(frame) }); }
  }
  const prior = globalThis.WebSocket;
  globalThis.WebSocket = FakeWebSocket;
  t.after(() => { globalThis.WebSocket = prior; });
  return made;
}

function withLocation(t, search) {
  const had = Object.getOwnPropertyDescriptor(globalThis, "location");
  Object.defineProperty(globalThis, "location",
    { value: { protocol: "https:", host: "x.example", search }, configurable: true });
  t.after(() => {
    if (had) Object.defineProperty(globalThis, "location", had);
    else delete globalThis.location;
  });
}

/** Listen on the channel the way the war room does; resolves with every
 *  report heard once `count` have arrived. */
function listen(t, count) {
  const ch = new BroadcastChannel(TRAFFIC_CHANNEL);
  t.after(() => ch.close());
  const heard = [];
  return new Promise((resolve) => {
    ch.onmessage = (ev) => {
      heard.push(ev.data);
      if (heard.length === count) resolve(heard);
    };
  });
}

test("roomOf reads the page's room as the surfaces do", () => {
  assert.equal(roomOf("?room=abc234"), "ABC234");
  assert.equal(roomOf("?room=%20ABC234%20&x=1"), "ABC234");
  assert.equal(roomOf(""), null);
  assert.equal(roomOf("?room="), null);
});

test("a link reports its carrier, each frame it receives and each it sends", async (t) => {
  withLocation(t, "?room=QRS789");
  const made = withFakeSocket(t);
  const heard = listen(t, 4);
  const link = new WoprLink({ url: "wss://x.example/link", surface: "home-terminal", session: "s1" });
  link.connect();
  const socket = made[0];
  socket.accept();
  socket.deliver({ v: 1, session: "s1", seq: 0, kind: "output", link: "dialup-220", payload: "G", eom: false });
  link.sendInput("HELP GAMES");
  link.hangup();

  const [open, rx, tx, ...rest] = await heard;
  for (const r of [open, rx, tx]) {
    assert.equal(r.surface, "home-terminal");
    assert.equal(r.room, "QRS789");
    assert.equal(r.line, open.line, "one link is one line");
  }
  assert.equal(open.event, "open");
  assert.deepEqual([rx.event, rx.kind, rx.chars, rx.profile], ["rx", "output", 1, "dialup-220"]);
  assert.deepEqual([tx.event, tx.kind, tx.chars], ["tx", "input", "HELP GAMES".length]);
  // hangup() sends HANGUP down the line, then the socket closes.
  assert.deepEqual(rest.map((r) => r.event), ["tx"]);
});

test("a malformed frame is not traffic", async (t) => {
  withLocation(t, "");
  const made = withFakeSocket(t);
  const heard = listen(t, 2);
  const link = new WoprLink({ url: "wss://x.example/link", surface: "norad-bigboard", session: "s2" });
  link.connect();
  made[0].accept();
  made[0].onmessage({ data: "not json" });
  made[0].deliver({ v: 2, payload: "x" });
  made[0].close();
  const [open, close] = await heard;
  assert.equal(open.event, "open");
  assert.equal(open.room, null);
  assert.equal(close.event, "close");
});

test("a monitor that starts late hears which lines are already up", async (t) => {
  withLocation(t, "?room=QRS789");
  const made = withFakeSocket(t);
  const link = new WoprLink({ url: "wss://x.example/link", surface: "norad-terminal", session: "s3" });
  link.connect();
  made[0].accept();
  // Let the open report go by before the monitor starts listening.
  await new Promise((r) => setTimeout(r, 20));
  const ch = new BroadcastChannel(TRAFFIC_CHANNEL);
  t.after(() => ch.close());
  const answered = new Promise((resolve) => {
    ch.onmessage = (ev) => { if (ev.data.surface === "norad-terminal") resolve(ev.data); };
  });
  ch.postMessage(ROLL_CALL);
  const r = await answered;
  assert.deepEqual([r.event, r.room], ["open", "QRS789"]);
  made[0].close();
});
