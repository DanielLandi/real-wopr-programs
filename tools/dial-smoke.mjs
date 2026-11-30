#!/usr/bin/env node
// Dial a running `make play` (or the all-in-one image) the way the home
// terminal does — same origin, POST /api/session, then /link — and walk the
// film's front door: Help Games, then the back door, then the greeting.
//
//   node tools/dial-smoke.mjs http://localhost:3000            # W.O.P.R.
//   node tools/dial-smoke.mjs http://localhost:3000 school-mon  # a system
//
// No dependencies: Node 22+'s global fetch and WebSocket. Prints the
// transcript; exits non-zero if a beat never arrives. Fast mode
// (COMMS_MODE=fast on the stack) keeps it to a few seconds.

const base = (process.argv[2] ?? "http://localhost:3000").replace(/\/$/, "");
const system = process.argv[3] ?? null;
const BEATS = system
  ? [[/PASSWORD/, null]]
  : [[/LOGON:/, "Help Games"], [/STRATEGIC APPLICATIONS/, "Joshua"], [/GREETINGS PROFESSOR FALKEN\./, null]];

const body = system ? { surface: "home-terminal", system } : { surface: "home-terminal" };
const r = await fetch(`${base}/api/session`, {
  method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(body),
});
if (!r.ok) { console.error(`POST /api/session -> ${r.status} ${await r.text()}`); process.exit(1); }
const s = await r.json();

const url = new URL(`${base.replace(/^http/, "ws")}/link`);
url.searchParams.set("surface", "home-terminal");
url.searchParams.set("session", s.session_id);
url.searchParams.set("token", s.token);
const ws = new WebSocket(url);
let seq = 0, text = "", beat = 0, mark = 0;
const timer = setTimeout(() => {
  console.error(`\n--- never saw ${BEATS[beat][0]} ---\n${text}`);
  process.exit(1);
}, Number(process.env.SMOKE_TIMEOUT_MS ?? 60000));

ws.onmessage = (ev) => {
  const f = JSON.parse(String(ev.data));
  if (typeof f.payload !== "string") return;
  text += f.payload + (f.eom ? "\n" : "");
  while (beat < BEATS.length && BEATS[beat][0].test(text.slice(mark))) {
    const send = BEATS[beat][1];
    mark = text.length;
    beat++;
    if (send === null) {
      if (beat === BEATS.length) { clearTimeout(timer); process.stdout.write(text); ws.close(); process.exit(0); }
      continue;
    }
    text += `> ${send}\n`;
    ws.send(JSON.stringify({ v: 1, session: s.session_id, seq: seq++, kind: "input",
                             link: "client", payload: send, eom: true }));
  }
};
ws.onclose = (ev) => { if (beat < BEATS.length) { console.error(`line closed ${ev.code} ${ev.reason}\n${text}`); process.exit(1); } };
