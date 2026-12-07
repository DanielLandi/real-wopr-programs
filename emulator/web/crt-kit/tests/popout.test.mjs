// Popping David's terminal (or the operator's console) out of the war room
// moves it: while its window lives the war room's pane steps aside, and it
// comes back when the window goes. These walk that through, and the war
// room's HANG UP / ANSWER reaching a terminal that is in a window of its own.

import test from "node:test";
import assert from "node:assert/strict";
import {
  PopoutTracker,
  holdPopout,
  watchPopouts,
  popoutName,
  GONE_AFTER_MS,
  HEARTBEAT_MS,
  RELOAD_GRACE_MS,
} from "../src/popout.ts";

const here = (pane, room = "ABCDEF", line) => ({ v: 1, room, pane, say: "here", ...(line ? { line } : {}) });
const gone = (pane, room = "ABCDEF") => ({ v: 1, room, pane, say: "gone" });

test("a window that says it is here moves the station out of the war room", () => {
  const t = new PopoutTracker("ABCDEF");
  assert.equal(t.out("home", 0), false);
  t.hear(here("home"), 0);
  assert.equal(t.out("home", 0), true);
  assert.equal(t.out("operator", 0), false, "only the station that was popped");
});

test("a window of another room is not this room's station", () => {
  const t = new PopoutTracker("ABCDEF");
  assert.equal(t.hear(here("home", "ZZZZZZ"), 0), false);
  assert.equal(t.out("home", 0), false);
});

test("a window that stops saying so is gone, and the pane comes back", () => {
  const t = new PopoutTracker("ABCDEF");
  t.hear(here("home"), 0);
  t.hear(here("home"), HEARTBEAT_MS);
  assert.equal(t.out("home", HEARTBEAT_MS + GONE_AFTER_MS - 1), true);
  assert.equal(t.out("home", HEARTBEAT_MS + GONE_AFTER_MS), false);
});

test("a window that closes comes back after the reload grace, unless it says it is here again", () => {
  const t = new PopoutTracker("ABCDEF");
  t.hear(here("home"), 0);
  t.hear(gone("home"), 100);
  assert.equal(t.out("home", 100), true, "a reload must not flash the pane back");
  assert.equal(t.out("home", 100 + RELOAD_GRACE_MS), false, "closed: back in the war room");

  // Reloaded: it says it is here again inside the grace.
  t.hear(here("home"), 200);
  t.hear(gone("home"), 300);
  t.hear(here("home"), 300 + RELOAD_GRACE_MS / 2);
  assert.equal(t.out("home", 300 + RELOAD_GRACE_MS * 2), true);
});

test("the popped-out terminal's line is the war room's to see; a gone window's line is idle", () => {
  const t = new PopoutTracker("ABCDEF");
  t.hear(here("home", "ABCDEF", "ringing"), 0);
  assert.equal(t.line("home", 0), "ringing");
  t.hear(here("home", "ABCDEF", "call"), 10);
  assert.equal(t.line("home", 10), "call");
  t.hear(gone("home"), 20);
  assert.equal(t.line("home", 20), "idle");
  assert.equal(t.line("home", 20 + GONE_AFTER_MS * 2), "idle");
});

test("a window sent back is back at once, and a heartbeat already on its way does not undo it", () => {
  const t = new PopoutTracker("ABCDEF");
  t.hear(here("home"), 0);
  t.forget("home", 10);
  assert.equal(t.out("home", 10), false);
  t.hear(here("home"), 20);
  assert.equal(t.out("home", 20), false);
  // A window popped out again later is heard.
  t.hear(here("home"), 10 + HEARTBEAT_MS);
  assert.equal(t.out("home", 10 + HEARTBEAT_MS), true);
});

test("a window whose lock is held is out, though its heartbeat has stopped", () => {
  // A background tab's timers run once a minute; its lock is held regardless.
  const t = new PopoutTracker("ABCDEF");
  t.hear(here("home", "ABCDEF", "ringing"), 0);
  t.held("home", 60_000);
  assert.equal(t.out("home", 60_000), true);
  assert.equal(t.line("home", 60_000), "ringing", "the line it last said is kept");
  // Sent back: a lock not yet let go of does not bring it back out.
  t.forget("home", 61_000);
  t.held("home", 61_100);
  assert.equal(t.out("home", 61_100), false);
});

test("the window name is per station and per room", () => {
  assert.notEqual(popoutName("home", "ABCDEF"), popoutName("operator", "ABCDEF"));
  assert.notEqual(popoutName("home", "ABCDEF"), popoutName("home", "ZZZZZZ"));
  assert.equal(popoutName("home", null), popoutName("home", null));
});

// Both ends over a real BroadcastChannel (Node has one).
const settle = () => new Promise((r) => setTimeout(r, 30));

test("the war room hears a popped-out terminal, passes HANG UP and ANSWER to it, and sends it back", async () => {
  const changes = [];
  const asked = [];
  let closed = 0;
  const watch = watchPopouts("ABCDEF", (out, line) => changes.push({ ...out, line }));
  const hold = holdPopout({
    pane: "home",
    room: "ABCDEF",
    onAsk: (what) => asked.push(what),
    close: () => { closed += 1; },
  });
  try {
    await settle();
    assert.deepEqual(changes.at(-1), { home: true, operator: false, line: "idle" });

    hold.line("ringing");
    await settle();
    assert.equal(changes.at(-1).line, "ringing");

    watch.ask("home", "answer");
    watch.ask("home", "hangup");
    watch.ask("operator", "hangup");
    await settle();
    assert.deepEqual(asked, ["answer", "hangup"], "only the station asked");

    watch.ask("home", "close");
    assert.deepEqual(changes.at(-1), { home: false, operator: false, line: "idle" }, "the pane is back at once");
    await settle();
    assert.equal(closed, 1, "the window is asked to close itself");
  } finally {
    hold.stop();
    watch.stop();
  }
});

test("a war room opened after the window asks who is out, and hears it", async () => {
  const hold = holdPopout({ pane: "operator", room: "ABCDEF", close: () => {} });
  const changes = [];
  await settle();
  const watch = watchPopouts("ABCDEF", (out) => changes.push(out));
  try {
    await settle();
    assert.equal(changes.at(-1)?.operator, true);
  } finally {
    hold.stop();
    watch.stop();
  }
});
