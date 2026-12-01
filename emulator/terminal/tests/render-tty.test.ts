// The console renderer: reprinting the prompt on every arrival.
//
// protocol.ts already proves a prompt reassembles and updates `line.prompt()`
// without leaking into the text stream; this file proves the TTY renderer
// repaints the input line each time one arrives, not only the first — a
// system re-sends the same question after every turn.

import { test } from "node:test";
import assert from "node:assert/strict";
import { Readable, Writable } from "node:stream";
import { WebSocketServer } from "ws";
import { runTerminal } from "../src/render-tty.ts";

/** A stand-in for the relay's caller leg. */
async function fakeRelay(handler: (ws: any, url: URL) => void) {
  const wss = new WebSocketServer({ port: 0, host: "127.0.0.1" });
  await new Promise<void>((r) => wss.once("listening", () => r()));
  wss.on("connection", (ws, req) =>
    handler(ws, new URL(req.url ?? "/", "http://relay.invalid")));
  const port = (wss.address() as { port: number }).port;
  return {
    url: `ws://127.0.0.1:${port}`,
    close: () => new Promise<void>((r) => wss.close(() => r())),
  };
}

function promptEnvelope(payload: string, seq: number) {
  return JSON.stringify({
    v: 1, session: "s", seq, kind: "prompt", link: "pstn", payload, eom: true,
  });
}

/** A writable stream that only accumulates what was written to it. */
function captureOutput() {
  const chunks: string[] = [];
  const output = new Writable({
    write(chunk, _enc, cb) { chunks.push(chunk.toString()); cb(); },
  });
  return { output, text: () => chunks.join("") };
}

function outputEnvelope(payload: string, seq: number) {
  return JSON.stringify({
    v: 1, session: "s", seq, kind: "output", link: "pstn", payload, eom: true,
  });
}

test("render-tty: the prompt repaints after the display text, never through it", async () => {
  // task-10 Anomaly A, on the surface where it was seen: several frames land
  // in one socket read, and the prompt repaint must not jump the queue.
  const relay = await fakeRelay((ws) => {
    ws.send(outputEnvelope("SUBSCRIBER: LIGHTMAN H  BALANCE DUE $", 0));
    ws.send(outputEnvelope("0.00\n", 1));
    ws.send(promptEnvelope("TEST:", 2));
    setTimeout(() => ws.close(1000, "NO CARRIER"), 100);
  });

  const { output, text } = captureOutput();
  const input = new Readable({ read() {} });

  await runTerminal(relay.url, "(311) 555-0100", { input, output });

  const out = text();
  assert.match(out, /BALANCE DUE \$0\.00\n\nTEST: /, out);
  await relay.close();
});

test("render-tty: an identical prompt repaints on every arrival, not only the first", async () => {
  const relay = await fakeRelay((ws) => {
    ws.send(promptEnvelope("TEST:", 0));
    ws.send(promptEnvelope("TEST:", 1));
    setTimeout(() => ws.close(1000, "NO CARRIER"), 100);
  });

  const { output, text } = captureOutput();
  const input = new Readable({ read() {} });

  await runTerminal(relay.url, "(206) 555-0142", { input, output });

  const out = text();
  const occurrences = out.split("TEST: ").length - 1;
  assert.equal(occurrences, 2, out);

  await relay.close();
});

test("render-tty: nothing the far end sends reaches the real terminal as a control", async () => {
  // OSC (set the window title, here split across two frames), CSI (clear,
  // colour, move the cursor, one of them split), the C1 CSI and an 8-bit
  // OSC, BEL and DEL; and an underline left open when the line drops.
  const relay = await fakeRelay((ws) => {
    ws.send(outputEnvelope("A\x1b]0;own", 0));
    ws.send(outputEnvelope("ed\x07B\x1b[2J\x1b[31mC\x1b[", 1));
    ws.send(outputEnvelope("5;5HD\u009b2JE\u009d0;t\u009cF\x07\x7fG\n", 2));
    ws.send(outputEnvelope("\x12HEADING", 3));
    ws.send(promptEnvelope("Q\x1b]52;c;cGFzdGU=\x07:", 4));
    setTimeout(() => ws.close(1000, "NO CARRIER\x1b[2J"), 100);
  });

  const { output, text } = captureOutput();
  const input = new Readable({ read() {} });
  await runTerminal(relay.url, "(311) 555-0100", { input, output });

  const out = text();
  assert.match(out, /ABCDEFG\n/, out);
  assert.ok(out.includes("\x1b[4mHEADING"), "the pack's underline is the terminal's");
  // Underline on and off are the only escapes left; nothing 8-bit survives.
  const rest = out.split("\x1b[4m").join("").split("\x1b[24m").join("");
  assert.ok(!/[\x00-\x09\x0b-\x1f\x7f-\x9f]/.test(rest), JSON.stringify(out));
  assert.ok(out.includes("\nQ:"), "the prompt is printed, without its escape");
  assert.ok(/\x1b\[24m\nNO CARRIER\n$/.test(out), "the underline is closed before the line's last word");
  await relay.close();
});
