// `wopr play`, end to end: the command a newcomer runs, dialled the way the
// home terminal dials it — on the ONE origin play prints, POST /api/session,
// then /link — through the front door to Joshua's greeting.
//
// And the promise that makes play safe to run anywhere: it never contacts the
// hub. A TRUNK_HUB_URL left in the shell points at a listener here; play must
// not open a single connection to it.

import { test } from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import net from "node:net";
import { resolve } from "node:path";

const PACK = resolve(import.meta.dirname, "../../../..");

test("wopr play serves the W.O.P.R. on one origin and never dials the hub", { timeout: 120_000 }, async () => {
  let hubHits = 0;
  const hub = net.createServer((s) => { hubHits++; s.destroy(); });
  await new Promise<void>((r) => hub.listen(0, "127.0.0.1", () => r()));
  const hubPort = (hub.address() as net.AddressInfo).port;

  const env: NodeJS.ProcessEnv = {};
  for (const [k, v] of Object.entries(process.env)) {
    if (/^(TRUNK_|TIELINE_|BRIDGE_|JOSHUA_|COMMS_|DATABASE_URL$|ANTHROPIC_API_KEY$|PORT$)/.test(k)) continue;
    env[k] = v;
  }
  const proc = spawn("node", ["emulator/cli/src/main.ts", "play", "--pack", ".", "--port", "0"], {
    cwd: PACK,
    env: { ...env, COMMS_MODE: "fast", TRUNK_HUB_URL: `ws://127.0.0.1:${hubPort}/trunk` },
    stdio: ["ignore", "pipe", "pipe"],
  });
  let said = "";
  proc.stdout!.on("data", (c) => { said += c; });
  proc.stderr!.on("data", (c) => { said += c; });

  try {
    const url = await new Promise<string>((res, rej) => {
      const t = setTimeout(() => rej(new Error(`play never printed OPEN:\n${said}`)), 90_000);
      const poll = setInterval(() => {
        const m = said.match(/^OPEN (http:\/\/\S+)/m);
        if (m) { clearTimeout(t); clearInterval(poll); res(m[1]); }
        if (proc.exitCode !== null) { clearTimeout(t); clearInterval(poll); rej(new Error(`play exited:\n${said}`)); }
      }, 100);
    });

    // The page itself is served from that origin (or, unbuilt, says how to build it).
    const page = await fetch(url);
    assert.equal(page.status, 200);

    // /health reaches the bridge through the same origin.
    const health = await fetch(`${url}/health`);
    assert.equal(health.status, 200);
    assert.equal((await health.json()).joshua_default !== undefined, true);

    const smoke = spawn("node", ["tools/dial-smoke.mjs", url], { cwd: PACK, stdio: ["ignore", "pipe", "pipe"] });
    let transcript = "";
    smoke.stdout!.on("data", (c) => { transcript += c; });
    smoke.stderr!.on("data", (c) => { transcript += c; });
    const code = await new Promise<number>((r) => smoke.once("exit", (c) => r(c ?? 1)));
    assert.equal(code, 0, transcript);
    assert.match(transcript, /LOGON:/);
    assert.match(transcript, /GREETINGS PROFESSOR FALKEN\./);

    assert.equal(hubHits, 0, "wopr play opened a connection to TRUNK_HUB_URL");

    // Ctrl-C with a call still up (a browser tab left open) stops everything.
    const r = await fetch(`${url}/api/session`, {
      method: "POST", headers: { "content-type": "application/json" },
      body: JSON.stringify({ surface: "home-terminal" }),
    });
    const s = await r.json() as { session_id: string; token: string };
    const line = new WebSocket(`${url.replace(/^http/, "ws")}/link?surface=home-terminal` +
                               `&session=${s.session_id}&token=${encodeURIComponent(s.token)}`);
    await new Promise((res, rej) => { line.onopen = res; line.onerror = rej; });
    proc.kill("SIGINT");
    const exited = await Promise.race([
      new Promise((res) => proc.once("exit", () => res(true))),
      new Promise((res) => setTimeout(() => res(false), 15_000)),
    ]);
    assert.equal(exited, true, `wopr play did not stop on SIGINT with a line open:\n${said}`);
  } finally {
    proc.kill("SIGINT");
    await new Promise((r) => { if (proc.exitCode !== null) r(null); else proc.once("exit", r); });
    hub.close();
  }
});
