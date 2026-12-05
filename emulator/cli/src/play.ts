// `wopr play` / `wopr host` — the W.O.P.R. on this machine, on one origin.
//
// Four things, one port:
//
//   http://localhost:<port>/          David's home terminal (static export)
//   http://localhost:<port>/bigboard/ the NORAD wall, following this machine
//   http://localhost:<port>/panel/    the W.O.P.R. cabinet, following it too
//   http://localhost:<port>/norad/    the NORAD operator's console
//   http://localhost:<port>/warroom/  all of them on one screen, with the
//                                     terminal and the lines between them
//   http://localhost:<port>/api/*     the bridge (emulator/node): the W.O.P.R.
//                                     executive, Joshua, the games, the systems
//   ws://localhost:<port>/link|/seat  the relay (emulator/relay): the 600-baud line
//
// That is the flagship's ingress in miniature, and it is why there is no CORS
// list or NEXT_PUBLIC_* URL to get right: the browser only ever talks to the
// page's own origin. The bridge's /ws/* is never routed — the relay is the only
// way onto a session, so the era constraints cannot be skipped.
//
// The bridge and relay sit on loopback ports picked free at start (or
// BRIDGE_PORT / COMMS_PORT when set), so nothing assumes 8000/8081.
//
// `play` never contacts the hub: TRUNK_HUB_URL is removed before the relay
// starts. `host` is the same stack with the tie line to the hub kept (tools/
// host.sh validates the TIELINE_* settings and then runs it).

import { spawn, type ChildProcess } from "node:child_process";
import { createServer, request as httpRequest, type IncomingMessage, type Server } from "node:http";
import net from "node:net";
import { randomBytes } from "node:crypto";
import { existsSync, readFileSync, statSync } from "node:fs";
import { extname, join, normalize, sep } from "node:path";
import { pythonFor } from "./topology.ts";
import { missingPrograms } from "./missing.ts";

export interface PlayOpts {
  /** `host` keeps TRUNK_HUB_URL (the tie line); `play` strips it. */
  mode: "play" | "host";
  /** Front port. Default 3000, or the next free one if 3000 is taken. */
  port?: number;
  /** Front bind address. 127.0.0.1 locally; 0.0.0.0 in the container. */
  bind?: string;
  out?: NodeJS.WritableStream;
}

export interface Playing {
  url: string;
  ports: { front: number; bridge: number; relay: number };
  stop: () => Promise<void>;
  /** Resolves when any component dies on its own (the bridge exiting). */
  died: Promise<string>;
}

/** The number the home terminal's scan found for the W.O.P.R. Its first
 *  screen lists the numbers bare, as the film does, so the hint names the
 *  number rather than a directory index (emulator/web/home-terminal/app/console.ts). */
export const WOPR_NUMBER = "(311) 399-2364";

// --- ports -----------------------------------------------------------------

function canListen(port: number, host: string): Promise<boolean> {
  return new Promise((resolve) => {
    const s = net.createServer();
    s.once("error", () => resolve(false));
    s.listen(port, host, () => s.close(() => resolve(true)));
  });
}

export function freePort(host = "127.0.0.1"): Promise<number> {
  return new Promise((resolve, reject) => {
    const s = net.createServer();
    s.once("error", reject);
    s.listen(0, host, () => {
      const { port } = s.address() as net.AddressInfo;
      s.close(() => resolve(port));
    });
  });
}

function envPort(name: string): number | undefined {
  const v = process.env[name];
  if (v === undefined || v.trim() === "") return undefined;
  const n = Number(v);
  if (!Number.isInteger(n) || n < 0 || n > 65535) throw new Error(`${name} must be a port number (got ${JSON.stringify(v)})`);
  return n;
}

/** 3000, else the first free port above it. An explicit port is not negotiated. */
async function frontPort(requested: number | undefined, bind: string): Promise<number> {
  if (requested !== undefined) {
    if (!(await canListen(requested, bind))) throw new Error(`port ${requested} is in use — pick another with --port`);
    return requested;
  }
  for (let p = 3000; p < 3100; p++) if (await canListen(p, bind)) return p;
  return freePort(bind);
}

// --- the bridge ------------------------------------------------------------

async function waitHealthy(port: number, proc: ChildProcess, said: string[], ms = 90_000): Promise<void> {
  const deadline = Date.now() + ms;
  while (Date.now() < deadline) {
    if (proc.exitCode !== null) {
      throw new Error(`the bridge exited before it answered (code ${proc.exitCode}):\n${said.slice(-20).join("\n")}`);
    }
    try {
      const r = await fetch(`http://127.0.0.1:${port}/health`);
      if (r.ok) return;
    } catch { /* not up yet */ }
    await new Promise((r) => setTimeout(r, 250));
  }
  throw new Error(`the bridge did not answer /health within ${ms / 1000}s:\n${said.slice(-20).join("\n")}`);
}

function startBridge(packRoot: string, port: number, env: NodeJS.ProcessEnv,
                     out: NodeJS.WritableStream): { proc: ChildProcess; said: string[] } {
  const python = pythonFor(packRoot);
  if (!existsSync(python)) {
    throw new Error(`no node host at ${python} — run \`make deps\` (or \`make play\`) first`);
  }
  // --loop asyncio: uvloop's socketpair stdio breaks the GnuCOBOL systems'
  // stdin (same as the node image). --no-access-log: one line per poll and
  // keystroke would bury the one line that matters.
  const proc = spawn(python, [
    "-m", "uvicorn", "app.main:create_app", "--factory",
    "--app-dir", "emulator/node", "--host", "127.0.0.1", "--port", String(port),
    "--loop", "asyncio", "--no-access-log",
  ], { cwd: packRoot, env, stdio: ["ignore", "pipe", "pipe"] });
  const said: string[] = [];
  for (const stream of [proc.stdout!, proc.stderr!]) {
    stream.setEncoding("utf8");
    let buf = "";
    stream.on("data", (chunk: string) => {
      buf += chunk;
      const lines = buf.split("\n");
      buf = lines.pop() ?? "";
      for (const line of lines) {
        if (!line.trim()) continue;
        said.push(line);
        if (said.length > 200) said.shift();
        // Startup chatter stays quiet; warnings, errors and CALLBACK lines don't.
        if (!/^INFO:/.test(line)) out.write(`bridge: ${line}\n`);
      }
    });
  }
  return { proc, said };
}

// --- the front: static terminal + /api + /link on one origin -----------------

const TYPES: Record<string, string> = {
  ".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8", ".json": "application/json", ".txt": "text/plain; charset=utf-8",
  ".svg": "image/svg+xml", ".png": "image/png", ".ico": "image/x-icon", ".jpg": "image/jpeg", ".webp": "image/webp",
  ".woff": "font/woff", ".woff2": "font/woff2", ".ttf": "font/ttf", ".map": "application/json",
  ".wav": "audio/wav", ".mp3": "audio/mpeg", ".ogg": "audio/ogg", ".webmanifest": "application/manifest+json",
  ".glb": "model/gltf-binary",
};

/** The file a static request names, Next-export style: exact, then `.html`,
 *  then `/index.html`. Never outside `root`. */
function staticFile(root: string, urlPath: string): string | null {
  let rel: string;
  try { rel = decodeURIComponent(urlPath.split("?")[0]); } catch { return null; }
  const base = normalize(join(root, rel));
  if (base !== root && !base.startsWith(root + sep)) return null;
  for (const p of [base, `${base}.html`, join(base, "index.html")]) {
    try { if (statSync(p).isFile()) return p; } catch { /* next */ }
  }
  return null;
}

const NOT_BUILT = `<!doctype html><meta charset="utf-8"><title>W.O.P.R.</title>
<body style="background:#000;color:#3f3;font-family:monospace;padding:2em">
THE HOME TERMINAL IS NOT BUILT.<br><br>RUN <b>make play</b> (OR <b>tools/terminal.sh</b>) AND RELOAD.</body>`;

function proxyTarget(path: string, bridge: number, relay: number): number | null {
  if (path.startsWith("/api/") || path === "/health") return bridge;
  if (path === "/link" || path === "/seat") return relay;
  return null;
}

export interface Front {
  server: Server;
  /** Close the listener and every socket on it — WebSockets included, which
   *  `server.close()` alone would wait on forever while a tab is open. */
  close: () => Promise<void>;
}

/** Where the wall's static export is served: its own basePath. */
export const WALL_PATH = "/bigboard";
/** And the cabinet's (emulator/web/wopr-panel). */
export const PANEL_PATH = "/panel";
/** The operator's console (emulator/web/norad-terminal). */
export const NORAD_PATH = "/norad";
/** Every station on one screen (emulator/web/norad-warroom). */
export const WARROOM_PATH = "/warroom";

export function startFront(opts: { port: number; bind: string; staticDir: string;
                                   wallDir?: string; panelDir?: string;
                                   noradDir?: string; warroomDir?: string;
                                   bridge: number; relay: number }): Promise<Front> {
  const { staticDir, bridge, relay } = opts;
  // The other surfaces, each a static export served under its own basePath.
  const surfaces = [
    { at: WALL_PATH, dir: opts.wallDir, missing: "THE WALL IS NOT BUILT. RUN make play.\n" },
    { at: PANEL_PATH, dir: opts.panelDir, missing: "THE W.O.P.R. PANEL IS NOT BUILT. RUN make play.\n" },
    { at: NORAD_PATH, dir: opts.noradDir, missing: "THE NORAD CONSOLE IS NOT BUILT. RUN make play.\n" },
    { at: WARROOM_PATH, dir: opts.warroomDir, missing: "THE WAR ROOM IS NOT BUILT. RUN make play.\n" },
  ];
  const sockets = new Set<net.Socket>();
  const track = (s: net.Socket) => { sockets.add(s); s.once("close", () => sockets.delete(s)); };
  const server = createServer((req, res) => {
    const path = (req.url ?? "/").split("?")[0];
    const target = proxyTarget(path, bridge, relay);
    if (target !== null) {
      const up = httpRequest({
        host: "127.0.0.1", port: target, method: req.method, path: req.url,
        headers: { ...req.headers, host: `127.0.0.1:${target}` },
      }, (r) => { res.writeHead(r.statusCode ?? 502, r.headers); r.pipe(res); });
      up.on("error", () => { if (!res.headersSent) res.writeHead(502); res.end(); });
      req.pipe(up);
      return;
    }
    if (req.method !== "GET" && req.method !== "HEAD") { res.writeHead(405); res.end(); return; }
    const surface = surfaces.find((s) => s.dir !== undefined && (path === s.at || path.startsWith(`${s.at}/`)));
    if (surface?.dir !== undefined) {
      // Exported with its basePath; the page itself is at the trailing slash.
      if (path === surface.at) { res.writeHead(308, { location: `${surface.at}/` }); res.end(); return; }
      const file = existsSync(join(surface.dir, "index.html")) ? staticFile(surface.dir, path.slice(surface.at.length)) : null;
      if (!file) { res.writeHead(404, { "content-type": "text/plain; charset=utf-8" }); res.end(surface.missing); return; }
      res.writeHead(200, { "content-type": TYPES[extname(file)] ?? "application/octet-stream" });
      res.end(req.method === "HEAD" ? undefined : readFileSync(file));
      return;
    }
    if (!existsSync(join(staticDir, "index.html"))) {
      res.writeHead(path === "/" ? 200 : 404, { "content-type": "text/html; charset=utf-8" });
      res.end(NOT_BUILT);
      return;
    }
    const file = staticFile(staticDir, path);
    const status = file ? 200 : 404;
    const body = file ?? join(staticDir, "404.html");
    res.writeHead(status, { "content-type": TYPES[extname(body)] ?? "application/octet-stream" });
    res.end(req.method === "HEAD" ? undefined : readFileSync(body));
  });

  // WebSocket upgrades: /link and /seat go to the relay, byte for byte.
  // Anything else (the bridge's /ws/* in particular) is refused.
  server.on("upgrade", (req: IncomingMessage, socket: net.Socket, head: Buffer) => {
    const path = (req.url ?? "/").split("?")[0];
    if (path !== "/link" && path !== "/seat") {
      socket.end("HTTP/1.1 404 Not Found\r\nConnection: close\r\n\r\n");
      return;
    }
    const up = net.connect(relay, "127.0.0.1", () => {
      const lines = [`${req.method} ${req.url} HTTP/1.1`];
      for (let i = 0; i < req.rawHeaders.length; i += 2) {
        const [k, v] = [req.rawHeaders[i], req.rawHeaders[i + 1]];
        lines.push(`${k}: ${k.toLowerCase() === "host" ? `127.0.0.1:${relay}` : v}`);
      }
      up.write(lines.join("\r\n") + "\r\n\r\n");
      if (head.length) up.write(head);
      socket.pipe(up).pipe(socket);
    });
    track(up);
    const drop = () => { socket.destroy(); up.destroy(); };
    up.on("error", drop);
    socket.on("error", drop);
    up.on("close", () => socket.destroy());
    socket.on("close", () => up.destroy());
  });

  server.on("connection", track);
  const close = () => new Promise<void>((resolve) => {
    server.close(() => resolve());
    for (const s of sockets) s.destroy();
  });

  return new Promise((resolve, reject) => {
    server.once("error", reject);
    server.listen(opts.port, opts.bind, () => resolve({ server, close }));
  });
}

// --- the whole stack ---------------------------------------------------------

export async function play(packRoot: string, opts: PlayOpts): Promise<Playing> {
  const out = opts.out ?? process.stdout;
  const bind = opts.bind ?? "127.0.0.1";

  const missing = await missingPrograms(packRoot);
  out.write(missing.text);

  // `play` is local, always. Removing these before the relay reads its
  // environment is what makes "never contacts the hub" true rather than a
  // default: a TRUNK_HUB_URL left in someone's shell would otherwise make
  // this relay a peer of the production switchboard.
  if (opts.mode === "play") {
    for (const k of ["TRUNK_HUB_URL", "TRUNK_LOCAL_WORLD", "TIELINE_RESERVE_KEY"]) delete process.env[k];
  }

  const token = process.env.BRIDGE_INTERNAL_TOKEN || randomBytes(16).toString("hex");
  process.env.BRIDGE_INTERNAL_TOKEN = token;

  const bridgePort = envPort("BRIDGE_PORT") ?? await freePort();
  const front = await frontPort(opts.port ?? envPort("PORT"), bind);

  // The relay runs in this process: one less thing to supervise, and it can
  // be bound to loopback (its own entry point binds every address). Imported
  // lazily so `wopr map`/`up`/`dial` never need the relay installed.
  const { startServer } = await import("../../relay/src/server.ts");
  const relay = await startServer({
    port: envPort("COMMS_PORT") ?? 0,
    host: "127.0.0.1",
    bridgeUrl: `ws://127.0.0.1:${bridgePort}`,
    internalToken: token,
    // `play` hosts the W.O.P.R. as its own world 1, as the flagship does:
    // without a world of its own a relay has no switchboard, and Joshua's
    // call-back (David hangs up on the war, his telephone rings) could not
    // ring the terminal that is one process away. Seeded here and registered
    // nowhere: still nothing leaves this machine.
    ...(opts.mode === "play"
      ? { trunk: { localWorld: [{ slot: "WOPR", name: "CHEYENNE MOUNTAIN", region: "COLORADO US" }] } }
      : {}),
    onTielineFatal: (reason) => {
      out.write(`TIE LINE HUNG UP FOR GOOD — ${reason} — SERVING LOCAL CALLS ONLY\n`);
    },
  });

  const env: NodeJS.ProcessEnv = {
    ...process.env,
    JOSHUA_ENGINE: process.env.JOSHUA_ENGINE || "lisp",
    BRIDGE_INTERNAL_TOKEN: token,
    BRIDGE_SESSION_SECRET: process.env.BRIDGE_SESSION_SECRET || randomBytes(16).toString("hex"),
    // Where the bridge places Joshua's callback: its own relay, on loopback.
    BRIDGE_TRUNK_URL: process.env.BRIDGE_TRUNK_URL || `http://127.0.0.1:${relay.port}`,
  };
  // The in-memory store for `play`: a DATABASE_URL meant for something else
  // in this shell must not become the W.O.P.R.'s.
  if (opts.mode === "play") delete env.DATABASE_URL;

  let bridge: ReturnType<typeof startBridge>;
  try {
    bridge = startBridge(packRoot, bridgePort, env, out);
    await waitHealthy(bridgePort, bridge.proc, bridge.said);
  } catch (err) {
    await relay.close();
    throw err;
  }

  const staticDir = join(packRoot, "emulator/web/home-terminal/out");
  let front_: Front;
  try {
    front_ = await startFront({ port: front, bind, staticDir, bridge: bridgePort, relay: relay.port,
                                wallDir: join(packRoot, "emulator/web/norad-bigboard/out"),
                                panelDir: join(packRoot, "emulator/web/wopr-panel/out"),
                                noradDir: join(packRoot, "emulator/web/norad-terminal/out"),
                                warroomDir: join(packRoot, "emulator/web/norad-warroom/out") });
  } catch (err) {
    bridge.proc.kill("SIGTERM");
    await relay.close();
    throw err;
  }

  // The port actually bound (`--port 0` asks the kernel for one).
  const frontBound = (front_.server.address() as net.AddressInfo).port;

  let stopping = false;
  const died = new Promise<string>((resolve) => {
    bridge.proc.once("exit", (code) => { if (!stopping) resolve(`the bridge exited (code ${code})`); });
  });

  const stop = async () => {
    if (stopping) return;
    stopping = true;
    // Bounded: a line still draining must not keep Ctrl-C from working.
    const within = (p: Promise<unknown>) => Promise.race([p, new Promise((r) => setTimeout(r, 3000))]);
    await within(front_.close());
    await within(relay.close());
    if (bridge.proc.exitCode === null) {
      bridge.proc.kill("SIGTERM");
      await Promise.race([
        new Promise((r) => bridge.proc.once("exit", r)),
        new Promise((r) => setTimeout(r, 3000)),
      ]);
      if (bridge.proc.exitCode === null) bridge.proc.kill("SIGKILL");
    }
  };

  const shown = bind === "0.0.0.0" || bind === "::" ? "localhost" : bind === "127.0.0.1" ? "localhost" : bind;
  const url = `http://${shown}:${frontBound}`;
  const woprDown = missing.items.some((m) => m.id === "wopr");
  out.write(woprDown
    ? `\nOPEN ${url}  (the W.O.P.R. is not built, see above; the other numbers answer)   ^C to stop\n`
    : `\nOPEN ${url}  at NUMBER TO DIAL: type 399-2364 for the W.O.P.R.; at LOGON: type JOSHUA   ^C to stop\n`);
  out.write(`THE NORAD WALL  ${url}${WALL_PATH}/  (open it beside the terminal)\n`);
  out.write(`THE W.O.P.R.    ${url}${PANEL_PATH}/  (the machine itself, following the same game)\n`);
  out.write(`THE WAR ROOM    ${url}${WARROOM_PATH}/  (every station on one screen, David's terminal too)\n`);

  return { url, ports: { front: frontBound, bridge: bridgePort, relay: relay.port }, stop, died };
}
