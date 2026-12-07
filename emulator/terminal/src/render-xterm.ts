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
// there, as you type it (David types `Help Logon`; the machine answers in
// capitals). `LOGON:` and the name typed at it share a line.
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
// dropped here. DC2 and DC4 underline what lies between them (the film's
// headings have a rule drawn under them); this renderer turns them into the
// terminal's own underline. Nothing else that is not a printable character,
// a line feed or a form feed reaches the terminal: output comes from programs
// and from other people's exchanges, and an escape sequence passed through
// could move the cursor this renderer models, or worse. `ScreenFilter` is
// that allowlist.
//
// There is no import of @xterm/xterm here. The terminal arrives as a
// structural TerminalLike, which keeps this file loadable under bare
// `node --test` and lets the tests drive the real emulator core through
// @xterm/headless.

/** The slice of the xterm API this renderer uses. Both `@xterm/xterm` and
 *  `@xterm/headless` Terminals satisfy it structurally. */
export interface TerminalLike {
  readonly cols: number;
  readonly rows?: number;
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
  /** How many rows the screen shows: what fits without scrolling. */
  rows(): number;
  dispose(): void;
}

/** How long a hold may last with nothing heard from the far end. Past the
 *  dialogue processor's own timeout (JOSHUA_TIMEOUT_S, 15s). */
const CEILING_MS = 30000;

// Escape sequences a modern keyboard emits for keys a 1983 line editor does
// not have: arrows, function keys, Home/End. Dropped rather than typed.
const ESCAPE_SEQUENCE = /\x1b(?:[[O][0-?]*[ -/]*[@-~]|.)?/g;

// ---- the screen filter ----------------------------------------------------
// The gate between a line and a screen, shared with render-tty.ts (it lives
// here because the web surfaces import this file as source and cannot follow
// a relative import of another .ts file). Output reaches a terminal from
// programs and from other people's exchanges, so nothing in it may reach the
// terminal as a control: only printable characters, line feeds and form
// feeds, and the pack's underline (DC2 ... DC4, PACK.md), written as the
// terminal's own ESC [ 4 m / ESC [ 24 m here and nowhere else.

export const FORM_FEED = "\f";
// The pack's underline (PACK.md): DC2 on, DC4 off. The renderer writes the
// terminal's own sequences for them; nothing else it is sent can.
export const UNDERLINE_CODE = "\x12";
export const UNDERLINE_OFF_CODE = "\x14";
export const UNDERLINE_ON = "\x1b[4m";
export const UNDERLINE_OFF = "\x1b[24m";
/** What a string takes up on the screen: the underline takes nothing. */
export const visibleLength = (s: string) => s.split(UNDERLINE_ON).join("").split(UNDERLINE_OFF).join("").length;

/** Longest control sequence, and longest control string (OSC and its kin),
 *  the filter will follow before giving up on it. */
const MAX_ESCAPE = 32;
const MAX_STRING = 256;
/** What follows ESC to open a control string (DCS, SOS, OSC, PM, APC), and
 *  the same five as single C1 characters. */
const STRING_OPENERS = "PX]^_";
const C1_STRING_OPENERS = [0x90, 0x98, 0x9d, 0x9e, 0x9f];

/** The allowlist between the wire and the terminal. Keeps printable
 *  characters, line feeds and form feeds, and turns DC2/DC4 into the
 *  underline. Drops every other C0 control (SO, SI and SYN pace the line
 *  and are nothing on the screen), DEL and the C1 controls, and swallows
 *  escape sequences whole -- ESC-introduced or C1 CSI, complete or not --
 *  and control strings whole (OSC and its kin, up to BEL or ST), so no part
 *  of one is ever printed or obeyed. Its state carries from one
 *  chunk to the next, because a line delivers a character at a time, and
 *  is bounded: a sequence longer than MAX_ESCAPE is abandoned. */
export class ScreenFilter {
  /** 0 text, 1 after ESC, 2 inside a control sequence, 3 inside a control
   *  string. */
  private state = 0;
  private length = 0;

  reset(): void {
    this.state = 0;
    this.length = 0;
  }

  push(s: string): string {
    let out = "";
    for (const ch of s) {
      const c = ch.codePointAt(0)!;
      if (this.state === 3) {
        // A control string ends at BEL or ST (C1, or ESC \, which the
        // two-character escape below swallows).
        if (c === 0x07 || c === 0x9c) {
          this.state = 0;
        } else if (ch === "\x1b") {
          this.state = 1;
        } else if (++this.length > MAX_STRING) {
          this.state = 0;
        }
        continue;
      }
      if (this.state === 1) {
        this.state = 0;
        if (ch === "[") {
          this.state = 2;
          this.length = 0;
          continue;
        }
        if (STRING_OPENERS.includes(ch)) {
          this.state = 3;
          this.length = 0;
          continue;
        }
        // A two-character escape: its second character goes with it.
        if (c >= 0x20 && c <= 0x7e) continue;
      } else if (this.state === 2) {
        if (c >= 0x20 && c <= 0x3f) {
          if (++this.length > MAX_ESCAPE) this.state = 0;
          continue;
        }
        this.state = 0;
        if (c >= 0x40 && c <= 0x7e) continue;
        // Anything else ends the sequence unfinished and is read as itself.
      }
      if (ch === "\x1b") {
        this.state = 1;
      } else if (c === 0x9b) {
        this.state = 2;
        this.length = 0;
      } else if (C1_STRING_OPENERS.includes(c)) {
        this.state = 3;
        this.length = 0;
      } else if (ch === "\n" || ch === FORM_FEED) {
        out += ch;
      } else if (ch === UNDERLINE_CODE) {
        out += UNDERLINE_ON;
      } else if (ch === UNDERLINE_OFF_CODE) {
        out += UNDERLINE_OFF;
      } else if (c >= 0x20 && c !== 0x7f && !(c >= 0x80 && c <= 0x9f)) {
        out += ch;
      }
    }
    return out;
  }
}


/** A value that came from another machine (who is calling, an exchange's
 *  name), made fit to go into one of the local machine's notices: every
 *  control character taken out, line feeds and form feeds included, so it
 *  stays one run of text and cannot open a sequence that would swallow the
 *  rest of the notice. */
export function printable(s: string): string {
  return s.replace(/[\x00-\x1f\x7f-\x9f]/g, "");
}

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

  // What the far end sends goes through this before it reaches the screen.
  const filter = new ScreenFilter();
  // The local machine's notices go through a gate of their own. Sharing the
  // line's would let a sequence the far end left open (a dropped line mid-
  // string) swallow NO CARRIER and the dial prompt that follow it.
  const localFilter = new ScreenFilter();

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

  const append = (s: string, gate: ScreenFilter) => {
    // The wire carries \n; a stray \r would put the cursor somewhere this
    // renderer does not model, so normalise before anything else.
    const text = gate.push(s.replace(/\r\n/g, "\n").replace(/\r/g, ""));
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

  const appendRaw = (s: string) => append(s, filter);

  // The newline is added only when the stream is mid-line, so a notice that
  // already starts a line does not open a blank row above itself.
  // Each notice is whole on its own: nothing one leaves open carries into
  // the next.
  const appendText = (s: string) => {
    localFilter.reset();
    append(tail === "" ? s : `\n${s}`, localFilter);
  };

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
      } else if (ch >= " " && !(ch >= "\x80" && ch <= "\x9f")) {
        // Shown and sent as typed: the film's typed lines are mixed case
        // (`Help Logon`, `Las Vegas`) and only the machine's replies are all
        // capitals. The programs fold case themselves where it matters.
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
        filter.reset();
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
    clear: () => {
      // A new call: nothing half-read from the last one carries over.
      filter.reset();
      appendRaw(FORM_FEED);
    },
    rows: () => (term.rows && term.rows > 0 ? term.rows : 24),
    dispose: () => {
      disposed = true;
      stopTimer();
      data.dispose();
    },
  };
}
