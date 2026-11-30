// The web renderer: an xterm on one end of the line (#108 §4).
//
// Sibling of render-tty.ts. Where that one pumps a real TTY for `wopr dial`,
// this one drives an xterm.js terminal in a browser tab — and, like it, knows
// nothing about sockets, frames or timers. A page composes it: frames.ts turns
// arriving link frames into sink calls, this turns sink calls into screen
// writes, and the page owns everything in between.
//
// The screen is ONE STREAM with ONE CURSOR, the way David's is. The far end
// prints; the cursor stays where the printing stopped; what you type appears
// there, as you typed it. `LOGON:` and the name typed at it share a line.
// There is no input row, no prompt this module draws, and no sigil: if a
// question is on the screen it is because a program printed it.
//
// Three things follow from that, and they are the whole job:
//
//   * What is typed is echoed at once — also while the far end is still
//     printing, and after RETURN. A line entered before the far end has asked
//     for one stays on the screen and is SENT when it does (the turn marker,
//     `ready`): the echo is immediate, only the send waits.
//   * RETURN commits the line here. The cursor drops to the next line at the
//     keystroke, not when the answer's first byte arrives.
//   * Output arrives a character at a time and has to continue the line it is
//     on. So this repaints rather than appends: it remembers the rows it drew
//     last (the unfinished line of output and whatever is typed after it),
//     walks back over exactly those, and writes them again. Rows are measured
//     against the terminal's width, never assumed to be one.
//
// A form feed clears the tube. Shift-out and shift-in, which a program uses to
// say a stretch is drawn rather than typed, are for the line's pacing and are
// dropped here. The one escape sequence that reaches the screen is the
// underline (ESC [ 4 m on, ESC [ 24 m off): the film's headings have a rule
// drawn under them. Any other escape in the output is dropped, because this
// renderer has to know where every character it painted is.
//
// There is no import of @xterm/xterm here. The terminal arrives as a
// structural TerminalLike, which keeps this file loadable under bare
// `node --test` and lets the tests drive the real emulator core through
// @xterm/headless.

/** The slice of the xterm API this renderer uses. Both `@xterm/xterm` and
 *  `@xterm/headless` Terminals satisfy it structurally. */
export interface TerminalLike {
  readonly cols: number;
  write(data: string, callback?: () => void): void;
  onData(handler: (data: string) => void): { dispose(): void };
}

/** What a frame handler is allowed to do to the screen. Shaped to match
 *  HomeFrameSinks/NoradFrameSinks so a page can wire one straight to the
 *  other (frames.ts `appendLine` is this `appendText`). */
export interface RendererSinks {
  /** The stream: output as it arrives, mid-line or not. */
  appendRaw(s: string): void;
  /** A notice that must start on a line of its own (the local machine's). */
  appendText(s: string): void;
}

/** setTimeout/clearTimeout, injectable so a test decides when they fire. */
export interface Timers {
  set(fn: () => void, ms: number): unknown;
  clear(handle: unknown): void;
}

export interface XtermMountOpts {
  term: TerminalLike;
  /** A line is being sent. The renderer has already committed it to the
   *  screen. `echo` is what it looked like there — the line itself, or stars
   *  if the far end asked for it unechoed — for pages that keep a text mirror
   *  of the screen. */
  onLine: (line: string, echo: string) => void;
  /** Ctrl+C — the period BREAK interrupt (docs/surfaces.md). */
  onBreak?: () => void;
  /** Defaults to the global setTimeout/clearTimeout. */
  timers?: Timers;
}

export interface XtermMount {
  /** Feed a frame handler's output here. */
  sinks: RendererSinks;
  /** The far end is reading a line now (the turn marker that follows every
   *  answer). Ends a hold, sending the first line typed ahead if there is
   *  one. `noecho`: the next line sent is shown as stars — an access code.
   *  The program decides that and says so; nothing here guesses it. */
  ready(noecho?: boolean): void;
  /** While false nothing typed is shown or kept — the NORAD console before
   *  its leased line comes up. */
  setEnabled(on: boolean): void;
  /** The far end is not reading yet: a call is going through, or it is
   *  answering. What is typed is still echoed where the cursor is, and a line
   *  entered is kept — in order — and sent when `ready` says so. A hold is
   *  ended by `ready`, by `release`, or after CEILING_MS with no word at all,
   *  so a lost marker cannot leave the keyboard dead. Never by a pause in the
   *  output: a dial has seconds of silence in it by design. */
  hold(): void;
  /** End a hold the page started. `discard` throws away what was typed ahead
   *  (the call never connected, so there is nobody to send it to). */
  release(discard?: boolean): void;
  /** Wipe the screen; the next character lands top left. */
  clear(): void;
  dispose(): void;
}

/** How long a hold may last with nothing heard from the far end. Past the
 *  dialogue processor's own timeout (JOSHUA_TIMEOUT_S, 15s). */
const CEILING_MS = 30000;

// Escape sequences a modern keyboard emits for keys a 1983 line editor does
// not have: arrows, function keys, Home/End. Dropped rather than typed.
const ESCAPE_SEQUENCE = /\x1b(?:[[O][0-?]*[ -/]*[@-~]|.)?/g;

const FORM_FEED = "\f";
// SO / SI set how fast the line puts text down, and SYN holds it (relay
// shaper). None of them is anything on the screen.
const SHIFT_CODES = /[\x0e\x0f\x16]/g;
// Underline on and off pass through; every other escape sequence is dropped.
const UNDERLINE = /^\x1b\[(?:4|24)m$/;
const ANY_ESCAPE = /\x1b(?:\[[0-?]*[ -/]*[@-~]|[^[])/g;
// An escape sequence cut off by the end of a chunk, held for the next one.
const CUT_ESCAPE = /\x1b(?:\[[0-?]*[ -/]*)?$/;
const UNDERLINE_OFF = "\x1b[24m";
/** What a string takes up on the screen: its escape sequences take nothing. */
const visibleLength = (s: string) => s.replace(ANY_ESCAPE, "").length;

export function mountXterm(opts: XtermMountOpts): XtermMount {
  const term = opts.term;
  // What is being typed and has not been entered.
  let buf = "";
  // Lines entered while the far end was not reading. On the screen already;
  // sent one per turn marker.
  const queued: string[] = [];
  // The stream's unfinished last line — everything since the last line feed.
  // The next chunk of output continues it, and typing follows it.
  let tail = "";
  // How many rows above the cursor the repaint region starts. Measured, not
  // counted: every line in the region wraps at the terminal's width.
  let above = 0;
  // The next line sent is shown as stars.
  let noecho = false;
  let enabled = true;
  let disposed = false;
  let held = false;
  // A form feed swallows the line feed right behind it, so a program may
  // print it as a line of its own and still start at the top row.
  let justCleared = false;
  const timers: Timers = opts.timers ?? {
    set: (fn, ms) => setTimeout(fn, ms),
    clear: (h) => clearTimeout(h as ReturnType<typeof setTimeout>),
  };
  let ceiling: unknown = null;
  const stopTimer = () => {
    if (ceiling !== null) timers.clear(ceiling);
    ceiling = null;
  };

  // The start of an escape sequence the last chunk ended in.
  let cut = "";

  const rowsFor = (s: string) => {
    const cols = term.cols > 0 ? term.cols : 80;
    return Math.max(1, Math.ceil(visibleLength(s) / cols));
  };

  /** What `line` looks like on the screen when it is the one being sent. */
  const shown = (line: string) => (noecho ? "*".repeat(line.length) : line);

  /** The rows that are still open: the unfinished line of output, with what
   *  has been typed after it. */
  const region = (): string[] => {
    if (!enabled) return [tail];
    // Lines typed ahead were echoed in the clear as they were typed; the one
    // being typed at a question that asked for no echo is not.
    const typing = held ? buf : shown(buf);
    const typed = [...queued, typing];
    // While the far end is mid-line, what is typed ahead goes on the row
    // below rather than being glued to a word that is still arriving.
    const apart = held && tail !== "" && (queued.length > 0 || buf !== "");
    if (apart) return [tail, ...typed];
    // An underline the output left on does not reach what is typed.
    return [tail + UNDERLINE_OFF + typed[0], ...typed.slice(1)];
  };

  /** Erase the rows painted last time and write them again, optionally
   *  committing finished lines into the scrollback on the way. */
  const paint = (committed: string[] = []) => {
    let out = "\r";
    if (above > 0) out += `\x1b[${above}A`;
    out += "\x1b[J"; // erase from here to the end of the screen
    for (const line of committed) out += `${line}${UNDERLINE_OFF}\r\n`;
    const lines = region();
    out += lines.join(`${UNDERLINE_OFF}\r\n`) + UNDERLINE_OFF;
    let rows = 0;
    for (const line of lines) rows += rowsFor(line);
    above = Math.max(0, rows - 1);
    term.write(out);
  };

  const wipe = () => {
    tail = "";
    above = 0;
    justCleared = true;
    term.write("\x1b[H\x1b[2J");
    paint();
  };

  const appendRaw = (s: string) => {
    // The wire carries \n; a stray \r would put the cursor somewhere this
    // renderer does not model, so normalise before anything else.
    let text = cut + s.replace(/\r\n/g, "\n").replace(/\r/g, "").replace(SHIFT_CODES, "");
    // An escape sequence split across two chunks waits for its end; once
    // whole, only the underline is kept.
    const end = CUT_ESCAPE.exec(text);
    cut = end ? end[0] : "";
    if (end) text = text.slice(0, end.index);
    text = text.replace(ANY_ESCAPE, (seq) => (UNDERLINE.test(seq) ? seq : ""));
    const pages = text.split(FORM_FEED);
    pages.forEach((page, i) => {
      if (i > 0) wipe();
      let chunk = page;
      if (justCleared && chunk !== "") {
        if (chunk.startsWith("\n")) chunk = chunk.slice(1);
        justCleared = false;
      }
      if (chunk === "") return;
      const lines = (tail + chunk).split("\n");
      tail = lines.pop() ?? "";
      paint(lines);
    });
  };

  // The newline is added only when the stream is mid-line, so a notice that
  // already starts a line does not open a blank row above itself.
  const appendText = (s: string) => appendRaw(tail === "" ? s : `\n${s}`);

  /** Commit the line where it stands and hand it over. */
  const deliver = (line: string) => {
    const echo = shown(line);
    const committed = [tail + UNDERLINE_OFF + echo];
    tail = "";
    noecho = false;
    paint(committed);
    opts.onLine(line, echo);
  };

  function release(discard = false) {
    stopTimer();
    if (discard) {
      queued.length = 0;
      buf = "";
    }
    if (!held) {
      if (discard) paint();
      return;
    }
    held = false;
    if (queued.length === 0 || !enabled) {
      paint();
      return;
    }
    // Typed ahead during the answer: it answers the question just asked. The
    // page holds again as it sends each one, so this normally sends exactly
    // one; lines the page keeps for itself (the local machine) all go.
    while (!held && queued.length > 0) deliver(queued.shift()!);
  }

  const data = term.onData((d: string) => {
    if (disposed || !enabled) return;
    for (const ch of d.replace(ESCAPE_SEQUENCE, "")) {
      if (ch === "\x03") {
        opts.onBreak?.();
      } else if (ch === "\r" || ch === "\n") {
        const line = buf;
        buf = "";
        if (held) {
          queued.push(line);
          paint();
        } else {
          deliver(line);
        }
      } else if (ch === "\x7f" || ch === "\b") {
        if (buf !== "") {
          buf = buf.slice(0, -1);
          paint();
        }
      } else if (ch >= " ") {
        buf += ch;
        paint();
      }
    }
  });

  return {
    sinks: { appendRaw, appendText },
    ready: (quiet = false) => {
      noecho = quiet;
      if (held) release();
      else paint();
    },
    setEnabled: (on: boolean) => {
      if (on === enabled) return;
      enabled = on;
      if (!on) {
        // A line that went down takes its unanswered turn with it.
        buf = "";
        queued.length = 0;
        held = false;
        noecho = false;
        stopTimer();
      }
      paint();
    },
    hold: () => {
      if (held || disposed) return;
      held = true;
      ceiling = timers.set(() => release(), CEILING_MS);
      paint();
    },
    release,
    clear: () => appendRaw(FORM_FEED),
    dispose: () => {
      disposed = true;
      stopTimer();
      data.dispose();
    },
  };
}
