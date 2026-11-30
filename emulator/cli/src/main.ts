#!/usr/bin/env node
// wopr — run the W.O.P.R., bring up the federation the pack declares, look at it.
//
//   wopr play              the W.O.P.R., Joshua and the home terminal on one port
//   wopr host              the same, tied into the realwopr.ai hub (tools/host.sh)
//   wopr up [--fresh]      start every relay and every program node
//   wopr map               print the topology without starting anything
//   wopr node <id>         run one node against relays already running
//   wopr dial <address>    dial a line on a running `wopr up`

import { resolve } from "node:path";
import { spawn } from "node:child_process";
import { loadTopology, errorsOf, pythonFor, TopologyError } from "./topology.ts";
import { renderMap } from "./map.ts";
import { up, readRelays } from "./up.ts";
import { play, WOPR_NUMBER } from "./play.ts";

const USAGE = `wopr — the W.O.P.R. federation

  wopr play             the W.O.P.R. and Joshua in your browser, local only
                        --port <n>   front port (default 3000, or the next free one)
                        --bind <ip>  front address (default 127.0.0.1)
  wopr host             as play, tied into the realwopr.ai hub (use \`make host\`)
  wopr up [--fresh]     start one relay per network and one process per node
  wopr map              print the topology; start nothing
  wopr node <id>        run a single node against relays already running
  wopr dial <address>   dial a line on a running federation
                        --network <name>  which network (default: pstn)
                        --from <node>     who to claim to be (default: console)

  --pack <dir>          pack root (default: cwd)
`;

function packRootFrom(argv: string[]): string {
  const i = argv.indexOf("--pack");
  return resolve(i >= 0 && argv[i + 1] ? argv[i + 1] : process.cwd());
}

/** Either number the W.O.P.R. has gone by: the terminal's, and the one its
 *  manifest gives the federation's pstn relay. */
function isWoprNumber(address: string): boolean {
  const digits = address.replace(/\D/g, "");
  return digits === "3113992364" || digits === "3114860623";
}

async function main(argv: string[]): Promise<number> {
  const command = argv[0];
  if (!command || command === "--help" || command === "-h") {
    process.stdout.write(USAGE);
    return command ? 0 : 2;
  }

  const packRoot = packRootFrom(argv);

  if (command === "dial") {
    const address = argv[1];
    if (!address) { process.stderr.write("wopr: dial what?\n"); return 2; }
    const netIdx = argv.indexOf("--network");
    const network = netIdx >= 0 ? argv[netIdx + 1] : "pstn";
    const fromIdx = argv.indexOf("--from");
    const from = fromIdx >= 0 ? argv[fromIdx + 1] : "console";

    const relays = readRelays(packRoot);
    const relay = relays[network];
    if (!relay) {
      process.stderr.write(
        `wopr: no ${network} relay running (start one with \`wopr up\`)\n`);
      return 2;
    }
    // Lazily: only `dial` needs the terminal package (and its `ws`) installed.
    const { runTerminal } = await import("../../terminal/src/render-tty.ts");
    const reason = await runTerminal(relay, address, { from });
    if (reason === "NO ANSWER" && isWoprNumber(address)) {
      // The W.O.P.R. is not one of `wopr up`'s nodes: it is the bridge's own
      // composite host (it mounts the games, Joshua and NORAD), and that runs
      // under `wopr play`. Say so instead of letting the film's number ring out.
      process.stderr.write(
        `wopr: the W.O.P.R. does not answer on \`wopr up\`. Run \`make play\` and dial ${WOPR_NUMBER} in the browser.\n`);
    }
    return reason === "NO ANSWER" ? 1 : 0;
  }

  if (command === "play" || command === "host") {
    const portIdx = argv.indexOf("--port");
    const bindIdx = argv.indexOf("--bind");
    let running;
    try {
      running = await play(packRoot, {
        mode: command,
        port: portIdx >= 0 ? Number(argv[portIdx + 1]) : undefined,
        bind: bindIdx >= 0 ? argv[bindIdx + 1] : undefined,
      });
    } catch (err) {
      process.stderr.write(`wopr: ${(err as Error).message}\n`);
      return 1;
    }
    return await new Promise<number>((resolve) => {
      const done = (code: number) => { void running.stop().then(() => resolve(code)); };
      for (const sig of ["SIGINT", "SIGTERM"] as const) process.once(sig, () => done(0));
      void running.died.then((why) => { process.stderr.write(`wopr: ${why} — stopping\n`); done(1); });
    });
  }

  if (command === "node") {
    const id = argv[1];
    if (!id) { process.stderr.write("wopr: which node?\n"); return 2; }
    const proc = spawn(pythonFor(packRoot),
      ["-m", "app.noderun", "--pack", packRoot, "--node", id],
      { cwd: `${packRoot}/emulator/node`, stdio: "inherit",
        env: { ...process.env, WOPR_NODE: id } });
    return await new Promise((r) => proc.once("exit", (code) => r(code ?? 0)));
  }

  let topo;
  try {
    topo = await loadTopology(packRoot);
  } catch (err) {
    process.stderr.write(`wopr: ${(err as TopologyError).message}\n`);
    return 2;
  }

  if (command === "map") {
    process.stdout.write(renderMap(topo) + "\n");
    return errorsOf(topo).length ? 1 : 0;
  }

  if (command === "up") {
    const fresh = argv.includes("--fresh");
    let running;
    try {
      running = await up(packRoot, topo, { fresh });
    } catch (err) {
      process.stderr.write(`wopr: ${(err as Error).message}\n`);
      return 1;
    }
    process.stdout.write("\nup. ^C to stop.\n");
    await new Promise<void>((resolve) => {
      for (const sig of ["SIGINT", "SIGTERM"] as const) {
        process.on(sig, () => { void running.stop().then(() => resolve()); });
      }
    });
    return 0;
  }

  process.stderr.write(`wopr: unknown command ${JSON.stringify(command)}\n${USAGE}`);
  return 2;
}

const code = await main(process.argv.slice(2));
process.exitCode = code;
// `play`/`host` run the relay in this process; once it is stopped, leave.
if (process.argv[2] === "play" || process.argv[2] === "host") process.exit(code);
