// The gate between a line and a screen. Output reaches a terminal from
// programs and from other people's exchanges, so nothing in it may reach the
// terminal as a control: only printable characters, line feeds and form
// feeds, and the pack's underline (DC2 ... DC4, PACK.md), which is written as
// the terminal's own ESC [ 4 m / ESC [ 24 m here and nowhere else. Both
// renderers use it: render-xterm.ts in the browser, render-tty.ts on a real
// terminal for `wopr dial`.

const FORM_FEED = "\f";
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

