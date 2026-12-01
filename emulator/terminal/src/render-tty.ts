// The console renderer: a real terminal on one end of the line.
//
// Everything terminal-shaped lives here and nowhere else. protocol.ts knows
// nothing about a TTY, which is what lets sub-project #4 hang an xterm.js
// renderer off the same protocol without forking it.

import { createInterface } from "node:readline";
import { dial, type DialOpts } from "./protocol.ts";
import { ScreenFilter, UNDERLINE_OFF } from "./render-xterm.ts";

/** A form feed on a real terminal: clear it and go home, as the film's screen
 *  cuts and as the browser renderer does. A line feed right behind it is
 *  swallowed there too, so a program may print the form feed as a line of
 *  its own. These and the underline are the only sequences this writes. */
const CLEAR = "\x1b[H\x1b[2J";

/** What reaches the user's own terminal: the far end's text through the
 *  pack's allowlist (ScreenFilter, render-xterm.ts), its form feeds made a clear. */
class TtyScreen {
  private readonly filter = new ScreenFilter();
  private cleared = false;

  push(s: string): string {
    let out = "";
    for (const ch of this.filter.push(s)) {
      if (ch === "\f") {
        out += CLEAR;
        this.cleared = true;
        continue;
      }
      if (this.cleared && ch === "\n") {
        this.cleared = false;
        continue;
      }
      this.cleared = false;
      out += ch;
    }
    return out;
  }
}

export interface RenderOpts extends DialOpts {
  input?: NodeJS.ReadableStream;
  output?: NodeJS.WritableStream;
}

/**
 * Dial, then pump: the far end's text to stdout, typed lines to the far end.
 * Resolves with the reason the line ended.
 */
export async function runTerminal(
  relay: string, address: string, opts: RenderOpts = {},
): Promise<string> {
  const out = opts.output ?? process.stdout;
  const input = opts.input ?? process.stdin;

  out.write("RINGING...\n");
  // One per call: nothing half-read on one line carries into the next.
  const screen = new TtyScreen();
  const line = await dial(relay, address, {
    ...opts,
    // Repaint on every arrival: a system asks TEST: after each command, and
    // the question belongs on the input line each time, not only the first.
    // The far end wrote it, so it goes through the same gate, on its own.
    onPrompt: (next) => { out.write(`\n${new TtyScreen().push(next)} `); },
  });

  const rl = createInterface({ input, terminal: false });
  rl.on("line", (text) => line.send(text));

  const pump = (async () => {
    // Write chunks exactly as they arrive. At 300 baud the shaper delivers
    // fragments of a line, not whole lines — anything added here lands in the
    // middle of a word.
    for await (const chunk of line.output) out.write(screen.push(chunk));
  })();

  const reason = await line.closed;
  rl.close();
  await pump;
  // A call dropped mid-heading must not leave the user's terminal underlined.
  out.write(`${UNDERLINE_OFF}\n${new TtyScreen().push(reason)}\n`);
  return reason;
}
