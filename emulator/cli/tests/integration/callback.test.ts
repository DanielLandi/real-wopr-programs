// The callback, end to end, through the processes that actually ship (#76):
//
//   seat ⇄ hub relay ⇄ trunk ⇄ peer relay (tie line inside it) ⇄ bridge ⇄ Joshua
//
// Every one of those is the real thing, started the way `make host` and the
// flagship start it: two `node src/main.ts` relays configured by environment,
// the bridge under uvicorn with the scripted Joshua, the W.O.P.R. executive
// answering LOGON:. The only client code here is a handful of raw WebSocket
// envelopes — what a browser's crt-kit would send.
//
// Why it exists: four Criticals hid behind five green suites, because every
// suite stubbed the seam on its far side (#76). Three of the four are invisible
// to any test that does not send a line FROM the seat TO the program on an
// answered callback, which is step 6 below. So this walks the film beat and
// asserts on both directions of it:
//
//   1. a seat is held at the hub, and its token rides on a relayed dial
//   2. David starts Global Thermonuclear War and sends the strike
//   3. he hangs up in the middle of it — and that close reaches the bridge,
//      because
//   4. the bridge places the call (hanging up on a war under way is the
//      trigger, in its `finally`), over the peer's tie line, and the
//      operator's log says so
//   5. the hub rings the seat; the seat answers
//   6. frames cross both ways: Joshua greets, the seat types, Joshua replies
//   7. the seat hangs up, and the stack is whole enough to do it all again
//
// Fast mode (baud 0, no jitter), no model, ephemeral ports. The first walk
// runs the scripted engine; the flagship walk runs the Lisp Joshua, who is
// the one that can say how the war he is still playing stands. Under a
// minute — most of it is the bridge importing FastAPI.

import { test } from "node:test";
import assert from "node:assert/strict";
import { spawn, type ChildProcess } from "node:child_process";
import net from "node:net";
import { resolve } from "node:path";
import { pythonFor } from "../../src/topology.ts";

const PACK = resolve(import.meta.dirname, "../../../..");
const VERBOSE = Boolean(process.env.WOPR_TEST_VERBOSE);
const INTERNAL_TOKEN = "peer-secret";

// --- processes ---------------------------------------------------------------

/** Everything a subprocess said, line by line, plus a way to wait for a line. */
interface Logged {
  proc: ChildProcess;
  lines: string[];
  until: (re: RegExp, ms?: number) => Promise<RegExpMatchArray>;
  stop: () => Promise<void>;
}

function spawnLogged(name: string, cmd: string, args: string[],
                     opts: { cwd: string; env: NodeJS.ProcessEnv }): Logged {
  const proc = spawn(cmd, args, { ...opts, stdio: ["ignore", "pipe", "pipe"] });
  const lines: string[] = [];
  const waiters: Array<{ re: RegExp; resolve: (m: RegExpMatchArray) => void }> = [];
  for (const stream of [proc.stdout!, proc.stderr!]) {
    stream.setEncoding("utf8");
    let buf = "";
    stream.on("data", (chunk: string) => {
      buf += chunk;
      const parts = buf.split("\n");
      buf = parts.pop() ?? "";
      for (const line of parts) {
        if (!line.trim()) continue;
        lines.push(line);
        if (VERBOSE) process.stderr.write(`${name.padEnd(8)} ${line}\n`);
        for (const w of waiters.splice(0)) {
          const m = line.match(w.re);
          if (m) w.resolve(m); else waiters.push(w);
        }
      }
    });
  }
  const until = (re: RegExp, ms = 30_000) => new Promise<RegExpMatchArray>((res, rej) => {
    for (const line of lines) { const m = line.match(re); if (m) { res(m); return; } }
    const timer = setTimeout(() => rej(new Error(
      `${name}: never printed ${re}; said:\n${lines.join("\n")}`)), ms);
    waiters.push({ re, resolve: (m) => { clearTimeout(timer); res(m); } });
  });
  const stop = () => new Promise<void>((res) => {
    if (proc.exitCode !== null) { res(); return; }
    proc.once("exit", () => res());
    proc.kill("SIGTERM");
    setTimeout(() => { if (proc.exitCode === null) proc.kill("SIGKILL"); }, 3_000).unref();
  });
  return { proc, lines, until, stop };
}

/** A port the OS has just handed out and released — the two ends that have
 *  to know each other's address before either exists (the bridge's
 *  BRIDGE_TRUNK_URL names the peer relay; the peer's BRIDGE_WS_URL names the
 *  bridge) are started on ports picked this way. */
function freePort(): Promise<number> {
  return new Promise((res, rej) => {
    const srv = net.createServer();
    srv.once("error", rej);
    srv.listen(0, "127.0.0.1", () => {
      const { port } = srv.address() as net.AddressInfo;
      srv.close(() => res(port));
    });
  });
}

/** The environment a process gets: the caller's, minus anything that would
 *  make this stack something other than what the test declares — a developer's
 *  `.env` values for the flagship, an API key that would register the Claude
 *  engine, a database that would outlive the run. */
function scrubbedEnv(): NodeJS.ProcessEnv {
  const env: NodeJS.ProcessEnv = {};
  for (const [k, v] of Object.entries(process.env)) {
    if (/^(TRUNK_|TIELINE_|BRIDGE_|JOSHUA_|COMMS_|WOPR_RELAY_|WOPR_OPERATORS$|DATABASE_URL$|ANTHROPIC_API_KEY$)/.test(k)) continue;
    env[k] = v;
  }
  return env;
}

async function startRelay(name: string, env: NodeJS.ProcessEnv): Promise<Logged & { port: number }> {
  const relay = spawnLogged(name, "node", ["src/main.ts"], {
    cwd: `${PACK}/emulator/relay`,
    env: { ...scrubbedEnv(), COMMS_MODE: "fast", ...env },
  });
  const m = await relay.until(/^relay listening on :(\d+)/, 20_000);
  return Object.assign(relay, { port: Number(m[1]) });
}

async function startBridge(port: number, env: NodeJS.ProcessEnv): Promise<Logged> {
  const bridge = spawnLogged("bridge", pythonFor(PACK), [
    "-m", "uvicorn", "app.main:create_app", "--factory",
    "--host", "127.0.0.1", "--port", String(port),
  ], {
    cwd: `${PACK}/emulator/node`,
    env: { ...scrubbedEnv(), JOSHUA_ENGINE: "scripted", ...env },
  });
  const deadline = Date.now() + 60_000;
  while (Date.now() < deadline) {
    if (bridge.proc.exitCode !== null) {
      throw new Error(`bridge exited (${bridge.proc.exitCode}):\n${bridge.lines.join("\n")}`);
    }
    try {
      const r = await fetch(`http://127.0.0.1:${port}/api/games`);
      if (r.ok) return bridge;
    } catch { /* not up yet */ }
    await new Promise((r) => setTimeout(r, 100));
  }
  throw new Error(`bridge never answered on :${port}:\n${bridge.lines.join("\n")}`);
}

// --- the client side ---------------------------------------------------------
//
// Raw envelopes over Node's own WebSocket, which is what the terminal's
// crt-kit sends once the fiction is peeled off. No `ws` here on purpose: this
// package does not depend on it, and the CLI job must still typecheck.

interface WsLike {
  send(data: string): void;
  close(): void;
  addEventListener(type: "open" | "message" | "close" | "error",
                   fn: (ev: { data?: unknown; code?: number }) => void): void;
}
const WebSocketCtor = (globalThis as unknown as { WebSocket: new (url: string) => WsLike }).WebSocket;

interface Envelope {
  v: 1; session: string; seq: number; kind: string; link: string; payload: string; eom: boolean;
}

/** One line: every reassembled message the far end sent, by kind, and a
 *  poll for the next one that says a thing. Fragments (the shaper cuts a
 *  message into frame-sized pieces even at baud 0) are stitched by kind. */
class Line {
  readonly messages: Array<{ kind: string; text: string }> = [];
  closed = false;
  private readonly partial = new Map<string, string>();
  private cursor = 0;
  private readonly ws: WsLike;

  private constructor(ws: WsLike) {
    this.ws = ws;
    ws.addEventListener("message", (ev) => {
      let e: Envelope;
      try { e = JSON.parse(String(ev.data)) as Envelope; } catch { return; }
      const so_far = (this.partial.get(e.kind) ?? "") + e.payload;
      if (!e.eom) { this.partial.set(e.kind, so_far); return; }
      this.partial.delete(e.kind);
      this.messages.push({ kind: e.kind, text: so_far });
    });
    ws.addEventListener("close", () => { this.closed = true; });
  }

  static open(url: string): Promise<Line> {
    return new Promise((res, rej) => {
      const ws = new WebSocketCtor(url);
      ws.addEventListener("open", () => res(new Line(ws)));
      ws.addEventListener("error", () => rej(new Error(`could not open ${url}`)));
    });
  }

  send(kind: "input" | "control", payload: string, session = "client"): void {
    const e: Envelope = { v: 1, session, seq: 0, kind, link: "client", payload, eom: true };
    this.ws.send(JSON.stringify(e));
  }

  close(): void { this.ws.close(); }

  /** Everything of one kind, in order, whitespace flattened. */
  transcript(kind: string): string {
    return this.messages.filter((m) => m.kind === kind).map((m) => m.text).join("")
      .replace(/\s+/g, " ");
  }

  /** Wait for a message of `kind` containing `needle` that has NOT already
   *  been waited on — a cursor, so two identical greetings in a row are two
   *  events and not one. Returns that message's text. */
  async until(kind: string, needle: string, ms = 20_000): Promise<string> {
    const deadline = Date.now() + ms;
    while (Date.now() < deadline) {
      for (; this.cursor < this.messages.length; this.cursor++) {
        const m = this.messages[this.cursor]!;
        if (m.kind === kind && m.text.replace(/\s+/g, " ").includes(needle)) {
          this.cursor++;
          return m.text;
        }
      }
      if (this.closed) break;
      await new Promise((r) => setTimeout(r, 10));
    }
    throw new Error(`never saw ${kind} ${JSON.stringify(needle)}` +
                    `${this.closed ? " (line closed)" : ""}; got: ${JSON.stringify(this.messages)}`);
  }
}

// --- the beat ----------------------------------------------------------------

/** What David types, from the back door to the bare Return that sends the
 *  strike. The war is under way when the trajectory tables are up. */
async function startTheWar(visitor: Line, session: string): Promise<void> {
  visitor.send("input", "Joshua", session);
  await visitor.until("output", "GREETINGS PROFESSOR FALKEN.");
  visitor.send("input", "Global Thermonuclear War", session);
  await visitor.until("output", "GOOD GAME OF CHESS?");
  visitor.send("input", "Later. Let's play Global Thermonuclear War.", session);
  await visitor.until("output", "PLEASE CHOOSE ONE:");
  visitor.send("input", "2", session);
  await visitor.until("output", "AWAITING FIRST STRIKE COMMAND");
  for (const line of ["Las Vegas", "Seattle", ""]) visitor.send("input", line, session);
  await visitor.until("output", "TRAJECTORY HEADING");
}

test("the callback, end to end: seat -> hub -> trunk -> bridge -> Joshua and back",
     { timeout: 120_000 }, async (t) => {
  const bridgePort = await freePort();
  const peerPort = await freePort();

  // The hub: seats live here, calls are relayed from here, nothing is hosted
  // here. Its bridge URL is a closed port on purpose — a `/link` that landed
  // on the hub itself would be the wrong machine answering.
  const hub = await startRelay("hub", {
    COMMS_PORT: "0",
    BRIDGE_WS_URL: "ws://127.0.0.1:9",
    TRUNK_PUBLIC_BASE: "http://hub.invalid",
  });
  let bridge: Logged | undefined;
  let peer: (Logged & { port: number }) | undefined;
  try {
    // The bridge, as `make host` runs it: its own token, its trunk URL
    // pointing at ITS OWN relay (the peer), the scripted Joshua, in-memory
    // store. Started before the peer so the peer's session lookups have
    // somewhere to go from the first dial.
    bridge = await startBridge(bridgePort, {
      BRIDGE_INTERNAL_TOKEN: INTERNAL_TOKEN,
      BRIDGE_TRUNK_URL: `http://127.0.0.1:${peerPort}`,
    });
    // The peer: a relay that holds a tie line to the hub inside itself.
    peer = await startRelay("peer", {
      COMMS_PORT: String(peerPort),
      BRIDGE_WS_URL: `ws://127.0.0.1:${bridgePort}`,
      BRIDGE_INTERNAL_TOKEN: INTERNAL_TOKEN,
      TRUNK_HUB_URL: `ws://127.0.0.1:${hub.port}/trunk`,
      TIELINE_NAME: "BASEMENT EXCH",
      TIELINE_REGION: "PORTLAND US",
      TIELINE_SLOT: "PANAM",
    });
    const [, exchange] = await peer.until(/^TIE LINE UP .* EXCHANGE (\S+)$/);
    assert.match(exchange!, /^[A-Z2-9]{6}$/);

    // Twice, on the same stack: a stack that wedges on the first call's close
    // — a hub channel never freed, a peer leg never torn down, a seat hold
    // never released — cannot ring a second seat. The second pass is the
    // clean-close assertion for the first.
    let completed = 0;
    for (const pass of [1, 2]) {
      // A second pass after a failed first one is 20 seconds of the same
      // failure with less context, not a second finding.
      if (completed < pass - 1) break;
      await t.test(`pass ${pass}: the film beat`, async () => {
        // 1. David's desk holds a seat at the hub ...
        const seat = await Line.open(`ws://127.0.0.1:${hub.port}/seat?surface=home-terminal`);
        seat.send("control", "SEAT?");
        const seatToken = (await seat.until("control", "SEAT ")).split(" ")[1]!;

        // ... mints a session on the PEER's bridge through the hub's REST
        // relay (down the trunk, out of the tie line, into the real bridge) ...
        const post = await fetch(`http://127.0.0.1:${hub.port}/x/${exchange}/api/session`, {
          method: "POST", headers: { "content-type": "application/json" },
          body: JSON.stringify({ surface: "home-terminal" }),
        });
        const minted = await post.text();
        assert.equal(post.status, 201, minted);
        const { session_id, token } = JSON.parse(minted) as { session_id: string; token: string };

        // ... and dials the peer, carrying its seat token.
        const visitor = await Line.open(
          `ws://127.0.0.1:${hub.port}/x/${exchange}/link?surface=home-terminal` +
          `&session=${encodeURIComponent(session_id)}&token=${encodeURIComponent(token)}` +
          `&seat=${encodeURIComponent(seatToken)}`);
        await visitor.until("handshake", "CONNECTED");
        // The W.O.P.R. executive answers the line — a period program, not a
        // fixture.
        await visitor.until("output", "LOGON:");

        // 2. David starts the war and sends the strike.
        await startTheWar(visitor, session_id);

        // 3./4. He hangs up in the middle of it. That close has to travel
        // hub -> trunk -> peer -> bridge, because the bridge's `finally` is
        // what places the call — and the peer's operator log is where a
        // placement, or its refusal, is announced.
        visitor.close();
        await peer!.until(/^CALLBACK PLACED — CHAN \d+$/, 20_000);
        assert.ok(!peer!.lines.some((l) => l.includes("CALLBACK NOT PLACED")),
          `a refusal was logged: ${peer!.lines.filter((l) => l.includes("CALLBACK")).join(" | ")}`);

        // 5. The hub rings the seat, naming the PEER's exchange, and the seat
        // answers.
        const ring = await seat.until("control", "RING ");
        assert.equal(ring, "RING BASEMENT EXCH");
        seat.send("control", "ANSWER", seatToken);

        // 6. Frames cross both ways. The answering leg is Joshua's, not a
        // front door: it greets, and the seat's typed line reaches the
        // program and is answered — the hop that dropped every `input` on
        // the floor before #71, and that no fake-socket test could see.
        await seat.until("output", "GREETINGS PROFESSOR FALKEN.");
        assert.ok(!seat.transcript("output").includes("LOGON:"),
          "the callback greeted with a front door, not Joshua");
        seat.send("input", "HELLO", seatToken);
        const reply = await seat.until("output", "HOW ARE YOU FEELING TODAY?");
        assert.ok(!reply.includes("--CONNECTION TERMINATED--"),
          "the typed line was rejected rather than answered");

        // 7. The seat hangs up. The only way a seat ends a call it answered
        // is by letting go of the seat itself, and that close has the whole
        // path to travel: hub channel, CLOSE on the trunk, the peer's local
        // leg, the bridge's socket. None of those ends announces itself, so
        // the proof that they all let go is the next pass: a fresh seat on
        // the same hub, peer and bridge, rung and answered again. (The
        // visitor's close at step 3 needs no such proof — the placement
        // itself is the bridge's `finally` having run.)
        seat.close();
        await new Promise((r) => setTimeout(r, 200));
        completed = pass;
      });
    }

    // Nothing on either relay's log complained on the way through.
    for (const [name, r] of [["hub", hub], ["peer", peer]] as const) {
      const bad = r.lines.filter((l) => /error|failed|refused|NOT PLACED/i.test(l));
      assert.deepEqual(bad, [], `${name} logged: ${bad.join(" | ")}`);
    }
  } finally {
    await peer?.stop();
    await bridge?.stop();
    await hub.stop();
  }
});

// --- the flagship -----------------------------------------------------------
//
// The same beat on the deployed topology (#124): one relay that IS the hub
// and hosts world 1 itself (`TRUNK_LOCAL_WORLD`, the `seededPort` path),
// with its own bridge behind it. No tie line, no peer: the visitor dials the
// hub's own `/link`, the bridge places the call at the hub's `/trunk/place`,
// the switchboard rings the seat and `seededPort.attach()` mints the machine
// end of the call — the `trunk-caller` leg — into the same bridge.
//
//   seat ⇄ hub relay (world 1 seeded) ⇄ bridge ⇄ Joshua
//
// One thing the peer walk above could only prove by ringing again: that the
// seat's hang-up reaches the bridge. Here it is read back from the
// exchange's journal — the trunk-caller leg's close writes a `callback-ended`
// row against the exchange (the shelf #88 put the machine's own calls on),
// and an operator console at the same installation reads it with EVENTS.

test("the callback, flagship: seat -> hub (world 1) -> bridge -> Joshua and back, journaled",
     { timeout: 120_000 }, async () => {
  const bridgePort = await freePort();
  const hubPort = await freePort();

  // The bridge first, as the flagship runs it: its trunk URL is the hub —
  // the relay in front of it — and its operator roster names the console
  // that will read the journal at the end.
  // The Lisp Joshua here, as the flagship runs him: he is told how the war
  // behind the call stands, and says so.
  const bridge = await startBridge(bridgePort, {
    BRIDGE_INTERNAL_TOKEN: INTERNAL_TOKEN,
    BRIDGE_TRUNK_URL: `http://127.0.0.1:${hubPort}`,
    WOPR_OPERATORS: "NORAD-3:TIGERTEAM:3",
    JOSHUA_ENGINE: "lisp",
  });
  let hub: (Logged & { port: number }) | undefined;
  try {
    // The hub, seeded with world 1: its own WOPR slot, dialled directly.
    hub = await startRelay("hub", {
      COMMS_PORT: String(hubPort),
      BRIDGE_WS_URL: `ws://127.0.0.1:${bridgePort}`,
      BRIDGE_INTERNAL_TOKEN: INTERNAL_TOKEN,
      TRUNK_LOCAL_WORLD: JSON.stringify([
        { slot: "WOPR", name: "CHEYENNE MOUNTAIN", region: "COLORADO US" },
      ]),
    });
    const bridgeHttp = `http://127.0.0.1:${bridgePort}`;
    const mint = async (surface: string) => {
      const post = await fetch(`${bridgeHttp}/api/session`, {
        method: "POST", headers: { "content-type": "application/json" },
        body: JSON.stringify({ surface }),
      });
      const minted = await post.text();
      assert.equal(post.status, 201, minted);
      return JSON.parse(minted) as { session_id: string; token: string };
    };
    const dial = (surface: string, s: { session_id: string; token: string }, seat?: string) =>
      Line.open(`ws://127.0.0.1:${hub!.port}/link?surface=${surface}` +
                `&session=${encodeURIComponent(s.session_id)}&token=${encodeURIComponent(s.token)}` +
                (seat ? `&seat=${encodeURIComponent(seat)}` : ""));

    // 1. A seat at the hub; a session minted at the flagship's own bridge,
    //    dialled on the hub's own front door with the seat token.
    const seat = await Line.open(`ws://127.0.0.1:${hub.port}/seat?surface=home-terminal`);
    seat.send("control", "SEAT?");
    const seatToken = (await seat.until("control", "SEAT ")).split(" ")[1]!;
    const home = await mint("home-terminal");
    const visitor = await dial("home-terminal", home, seatToken);
    await visitor.until("handshake", "CONNECTED");
    await visitor.until("output", "LOGON:");

    // 2. David starts the war and sends the strike.
    await startTheWar(visitor, home.session_id);

    // 3./4. He hangs up in the middle of it; the bridge places the call at
    //       the hub's own switchboard, and the hub's log says so.
    visitor.close();
    await hub.until(/^CALLBACK PLACED — CHAN \d+$/, 20_000);
    assert.ok(!hub.lines.some((l) => l.includes("CALLBACK NOT PLACED")),
      `a refusal was logged: ${hub.lines.filter((l) => l.includes("CALLBACK")).join(" | ")}`);

    // 5. The hub rings the seat in the name of its own world-1 slot; the seat
    //    answers.
    const ring = await seat.until("control", "RING ");
    assert.equal(ring, "RING CHEYENNE MOUNTAIN");
    seat.send("control", "ANSWER", seatToken);

    // 6. Frames cross both ways through the seeded port's trunk-caller leg,
    //    and the call is about the war: it was not stopped by the hang-up,
    //    and Joshua says how it stands.
    await seat.until("output", "GREETINGS PROFESSOR FALKEN.");
    assert.ok(!seat.transcript("output").includes("LOGON:"),
      "the callback greeted with a front door, not Joshua");
    seat.send("input", "IS THE GAME STILL RUNNING?", seatToken);
    const reply = await seat.until("output", "THE WAR ROOM IS STILL PLAYING IT. DEFCON");
    assert.match(reply.replace(/\s+/g, " "), /GAME TIME ELAPSED: \d+ HRS \d+ MIN\./);
    assert.ok(!reply.includes("--CONNECTION TERMINATED--"),
      "the typed line was rejected rather than answered");

    // 7. The seat hangs up. The close travels hub channel -> seeded port ->
    //    the trunk-caller leg's socket -> the bridge's `finally`, which
    //    journals it against the exchange. An operator console minted AFTER
    //    the call, with no part in it, reads that row — and until it does,
    //    the row is the only witness that the hang-up ever arrived.
    seat.close();
    const op = await mint("norad-terminal");
    const console_ = await dial("norad-terminal", op);
    await console_.until("output", "LOGON:");
    console_.send("input", "LOGON NORAD-3", op.session_id);
    await console_.until("output", "ACCESS CODE:");
    console_.send("input", "TIGERTEAM", op.session_id);
    await console_.until("output", "CLEARANCE ACCEPTED");
    let events = "";
    const deadline = Date.now() + 10_000;
    while (Date.now() < deadline) {
      console_.send("input", "EVENTS", op.session_id);
      events = await console_.until("output", "", 5_000);
      if (events.includes("CALLBACK-ENDED")) break;
      await new Promise((r) => setTimeout(r, 100));
    }
    assert.match(events, /ROUTE\s+SYSTEM\s+EVENT CALLBACK-ENDED/,
      `the trunk-caller leg's close never reached the bridge; EVENTS said: ${events}`);
    // The console's own rows are its own, and the machine leg's are the
    // machine leg's (E10): the seat's typed line is not in the exchange's book.
    assert.ok(!events.includes("TEXT IS THE GAME"), `a machine leg's row leaked: ${events}`);
    console_.close();

    const bad = hub.lines.filter((l) => /error|failed|refused|NOT PLACED/i.test(l));
    assert.deepEqual(bad, [], `hub logged: ${bad.join(" | ")}`);
  } finally {
    await hub?.stop();
    await bridge.stop();
  }
});
