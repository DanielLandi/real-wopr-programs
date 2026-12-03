// The web renderer, driven the way the link drives it.
//
// A real xterm — @xterm/headless is the same emulator core the browser build
// uses, minus the canvas — so these read the actual screen the visitor would
// see, not a mock's call log. No DOM, no jsdom: bare `node --test`.
//
// The property this file exists to hold: the screen is ONE stream with ONE
// cursor, the way David's is. The far end prints; the cursor stays where the
// printing stopped; what is typed appears there, in capitals. `LOGON:` and the
// name typed at it share a line. Chunks arrive a character at a time on a
// dial-up line, so "erase the line, write the chunk" — the obvious
// implementation — would leave the last character alone on the row.

import { test } from "node:test";
import assert from "node:assert/strict";
// @xterm/headless ships CommonJS; take the class off the default export.
import xterm from "@xterm/headless";
const { Terminal } = xterm;
type Terminal = InstanceType<typeof Terminal>;
import { mountXterm, printable, type TerminalLike, type Timers } from "../src/render-xterm.ts";

function term(cols = 40, rows = 12): Terminal {
  return new Terminal({ cols, rows, allowProposedApi: true });
}

/** xterm parses asynchronously; park until the queue drains. */
function flush(t: Terminal): Promise<void> {
  return new Promise((r) => t.write("", () => r()));
}

/** One row of the live screen, as displayed (trailing blanks trimmed). */
function row(t: Terminal, y: number): string {
  return (t.buffer.active.getLine(y)?.translateToString(true) ?? "").trimEnd();
}

/** Where the one cursor is: [row, column]. */
function cursor(t: Terminal): [number, number] {
  return [t.buffer.active.cursorY, t.buffer.active.cursorX];
}

/** The screen from the top down to the cursor's row. */
function screen(t: Terminal): string[] {
  const out: string[] = [];
  for (let y = 0; y <= t.buffer.active.cursorY; y++) out.push(row(t, y));
  return out;
}

/** Type at the terminal the way a person does; xterm routes it to onData. */
function type(t: Terminal, s: string): void {
  t.input(s);
}

/** Feed text the way a dial-up line does: one character per frame. */
function trickle(m: { sinks: { appendRaw(s: string): void } }, s: string): void {
  for (const ch of s) m.sinks.appendRaw(ch);
}

/** Hand-cranked timers: a test decides when the fallback fires. */
function fakeTimers() {
  let next = 1;
  const armed = new Map<number, { fn: () => void; ms: number }>();
  const timers: Timers = {
    set: (fn, ms) => { const id = next++; armed.set(id, { fn, ms }); return id; },
    clear: (id) => { armed.delete(id as number); },
  };
  /** Fire every armed timer of this length. */
  const fire = (ms: number) => {
    for (const [id, a] of [...armed]) if (a.ms === ms) { armed.delete(id); a.fn(); }
  };
  return { timers, fire, armed };
}

test("nothing is drawn until something is printed: no prompt, no sigil", async () => {
  const t = term();
  mountXterm({ term: t as TerminalLike, onLine: () => {} });
  await flush(t);
  assert.equal(row(t, 0), "");
  assert.deepEqual(cursor(t), [0, 0]);
});

test("the film's front door: LOGON: and the name typed at it share a line", async () => {
  const t = term();
  const lines: string[] = [];
  const m = mountXterm({ term: t as TerminalLike, onLine: (l) => lines.push(l) });

  // What the host sends for PROMPT LOGON: — the word, the colon, two spaces,
  // and no line feed. The cursor waits right there.
  trickle(m, "LOGON:  ");
  await flush(t);
  assert.equal(row(t, 0), "LOGON:");
  assert.deepEqual(cursor(t), [0, 8], "the cursor rests where the printing stopped");

  // Typed in mixed case, as David types it; the terminal shows capitals.
  type(t, "Help Logon");
  await flush(t);
  assert.equal(row(t, 0), "LOGON:  HELP LOGON");
  assert.deepEqual(cursor(t), [0, 18]);

  // RETURN commits the line HERE: the cursor is on the next line at once,
  // not parked after the last letter until the answer's first byte arrives.
  type(t, "\r");
  await flush(t);
  assert.deepEqual(lines, ["HELP LOGON"]);
  assert.deepEqual(cursor(t), [1, 0]);

  // The answer as the executive lays it out, and the door asking again.
  trickle(m, "\nHELP NOT AVAILABLE\n\n\nLOGON:  ");
  await flush(t);
  assert.deepEqual(screen(t), [
    "LOGON:  HELP LOGON",
    "",
    "HELP NOT AVAILABLE",
    "",
    "",
    "LOGON:",
  ]);
  assert.deepEqual(cursor(t), [5, 8]);
});

test("every letter typed is a capital, on the screen and in the line sent", async () => {
  // The owner's choice (2026-12-02): the keyboard is all capitals, whatever
  // case the visitor types in. Digits, punctuation and spaces are untouched.
  const t = term();
  const seen: Array<[string, string]> = [];
  const m = mountXterm({ term: t as TerminalLike, onLine: (l, echo) => seen.push([l, echo]) });
  m.sinks.appendRaw("LOGON:  ");
  type(t, "joshua");
  await flush(t);
  assert.equal(row(t, 0), "LOGON:  JOSHUA", "echoed in capitals as it is typed");
  type(t, "\r");
  type(t, "Las Vegas\r");
  type(t, "help games, 399-2364? ok.\r");
  await flush(t);
  assert.deepEqual(seen, [
    ["JOSHUA", "JOSHUA"],
    ["LAS VEGAS", "LAS VEGAS"],
    ["HELP GAMES, 399-2364? OK.", "HELP GAMES, 399-2364? OK."],
  ]);
  assert.equal(row(t, 1), "LAS VEGAS");

  // Typed ahead during a hold: capitals too, and sent as capitals.
  m.hold();
  type(t, "seattle\r");
  await flush(t);
  assert.equal(row(t, 3), "SEATTLE");
  m.ready();
  assert.deepEqual(seen.at(-1), ["SEATTLE", "SEATTLE"]);

  // A masked answer is still stars, and what is sent is in capitals.
  m.sinks.appendRaw("ACCESS CODE:  ");
  m.ready(true);
  type(t, "cpe1704tks\r");
  await flush(t);
  assert.deepEqual(seen.at(-1), ["CPE1704TKS", "**********"]);
});

test("a display that ends on a blank line leaves the cursor at its start", async () => {
  // GREETINGS PROFESSOR FALKEN. / a blank line / the cursor: the conversation
  // is typed on bare lines, with no question mark of the harness's own.
  const t = term();
  const m = mountXterm({ term: t as TerminalLike, onLine: () => {} });
  trickle(m, "GREETINGS PROFESSOR FALKEN.\n\n");
  await flush(t);
  assert.deepEqual(screen(t), ["GREETINGS PROFESSOR FALKEN.", "", ""]);
  assert.deepEqual(cursor(t), [2, 0]);

  type(t, "Hello.\r");
  trickle(m, "\n\nHOW ARE YOU FEELING TODAY?\n\n");
  await flush(t);
  assert.deepEqual(screen(t), [
    "GREETINGS PROFESSOR FALKEN.",
    "",
    "HELLO.",
    "",
    "",
    "HOW ARE YOU FEELING TODAY?",
    "",
    "",
  ]);
});

test("streamed characters continue the line they are on", async () => {
  const t = term();
  const m = mountXterm({ term: t as TerminalLike, onLine: () => {} });
  m.sinks.appendRaw("WO");
  await flush(t);
  assert.equal(row(t, 0), "WO");
  // The discriminating step: a renderer that erased the row before each chunk
  // would show "UL" here instead of "WOUL".
  m.sinks.appendRaw("UL");
  await flush(t);
  assert.equal(row(t, 0), "WOUL");
  assert.deepEqual(cursor(t), [0, 4], "the cursor rides the end of the stream");
});

test("Backspace edits what is typed and never eats what was printed", async () => {
  const t = term();
  const lines: string[] = [];
  const m = mountXterm({ term: t as TerminalLike, onLine: (l) => lines.push(l) });
  m.sinks.appendRaw("LOGON:  ");
  type(t, "Josx\x7fhua"); // \x7f is DEL — the key marked Backspace
  await flush(t);
  assert.equal(row(t, 0), "LOGON:  JOSHUA");
  type(t, "\x7f".repeat(20));
  await flush(t);
  assert.equal(row(t, 0), "LOGON:", "the question survives any amount of Backspace");
  assert.deepEqual(cursor(t), [0, 8]);
  type(t, "\r");
  await flush(t);
  assert.deepEqual(lines, [""]);
});

test("the echo handed to the page is what the line looked like", async () => {
  const t = term();
  const seen: Array<[string, string]> = [];
  const m = mountXterm({ term: t as TerminalLike, onLine: (l, echo) => seen.push([l, echo]) });
  m.sinks.appendRaw("SELECT:  ");
  type(t, "list\r");
  await flush(t);
  assert.deepEqual(seen, [["LIST", "LIST"]]);
  assert.equal(row(t, 0), "SELECT:  LIST");
});

test("an unechoed line is stars on the screen, and only when the far end says so", async () => {
  // NOECHO is the program's to ask for (W.O.P.R.'s ACCESS CODE:). Nothing
  // here reads it off a prompt's wording — the school's password, which the
  // film shows typed in the clear, stays in the clear.
  const t = term();
  const seen: Array<[string, string]> = [];
  const m = mountXterm({ term: t as TerminalLike, onLine: (l, echo) => seen.push([l, echo]) });

  m.sinks.appendRaw("PLEASE LOGON WITH USER PASSWORD:  ");
  m.ready(false);
  type(t, "pencil");
  await flush(t);
  assert.equal(row(t, 0), "PLEASE LOGON WITH USER PASSWORD:  PENCIL");
  type(t, "\r");

  m.sinks.appendRaw("ACCESS CODE:  ");
  m.ready(true);
  type(t, "TIGERTEAM");
  await flush(t);
  assert.equal(row(t, 1), "ACCESS CODE:  *********");
  type(t, "\r");
  await flush(t);
  assert.deepEqual(seen, [["PENCIL", "PENCIL"], ["TIGERTEAM", "*********"]]);
  assert.equal(row(t, 1), "ACCESS CODE:  *********", "and it stays stars in the scrollback");

  // One line only: what is typed next is shown again.
  type(t, "SITREP");
  await flush(t);
  assert.equal(row(t, 2), "SITREP");
});

test("typed ahead: echoed at once, sent when the far end asks", async () => {
  // The answer is still coming. What is typed shows immediately; RETURN
  // commits it on the screen; the SEND waits for the turn marker.
  const t = term();
  const lines: string[] = [];
  const { timers } = fakeTimers();
  const m = mountXterm({ term: t as TerminalLike, timers, onLine: (l) => { lines.push(l); m.hold(); } });
  m.sinks.appendRaw("LOGON:  ");
  type(t, "Joshua\r");
  await flush(t);
  assert.deepEqual(lines, ["JOSHUA"]);

  // Held now (the page holds as it sends). The greeting starts to arrive.
  trickle(m, "GREETINGS PROF");
  type(t, "Hel");
  await flush(t);
  assert.equal(row(t, 1), "GREETINGS PROF", "the word still arriving is not glued to");
  assert.equal(row(t, 2), "HEL", "what is typed ahead shows at once, on the row below");

  type(t, "lo.\r");
  trickle(m, "ESSOR FALKEN.\n\n");
  await flush(t);
  assert.deepEqual(lines, ["JOSHUA"], "entered, but not sent: nobody has asked yet");
  assert.deepEqual(screen(t), ["LOGON:  JOSHUA", "GREETINGS PROFESSOR FALKEN.", "", "HELLO.", ""]);

  // The marker: the far end is reading. The line goes now, and only now.
  m.ready(false);
  await flush(t);
  assert.deepEqual(lines, ["JOSHUA", "HELLO."]);
  assert.deepEqual(screen(t), ["LOGON:  JOSHUA", "GREETINGS PROFESSOR FALKEN.", "", "HELLO.", ""]);
});

test("several lines typed ahead go one per turn, in order", async () => {
  const t = term();
  const lines: string[] = [];
  const { timers } = fakeTimers();
  const m = mountXterm({ term: t as TerminalLike, timers, onLine: (l) => { lines.push(l); m.hold(); } });
  m.hold();
  type(t, "one\rtwo\rthree");
  await flush(t);
  assert.deepEqual(lines, []);
  assert.deepEqual(screen(t), ["ONE", "TWO", "THREE"]);
  m.ready();
  assert.deepEqual(lines, ["ONE"]);
  m.ready();
  assert.deepEqual(lines, ["ONE", "TWO"]);
  m.ready();
  assert.deepEqual(lines, ["ONE", "TWO"], "the third is still being typed");
  type(t, "\r");
  assert.deepEqual(lines, ["ONE", "TWO", "THREE"]);
});

test("a hold does not end because the line went quiet", async () => {
  // A dial has seconds of silence in it by design. The old hold gave up after
  // 1.5 s of it, and LOGON:'s answer, typed during the ritual, was handed to
  // the local machine. Only the marker, a release, or the long ceiling ends
  // a hold.
  const t = term();
  const lines: string[] = [];
  const { timers, fire, armed } = fakeTimers();
  const m = mountXterm({ term: t as TerminalLike, timers, onLine: (l) => lines.push(l) });
  m.hold();
  m.sinks.appendText("DIALING (311) 399-2364\n");
  type(t, "Joshua\r");
  await flush(t);
  assert.deepEqual([...armed.values()].map((a) => a.ms), [30000], "one timer, and it is the ceiling");
  assert.deepEqual(lines, []);

  // The ceiling: a marker that never comes cannot leave the keyboard dead.
  fire(30000);
  assert.deepEqual(lines, ["JOSHUA"]);
});

test("release(discard) throws away what was typed for a call that never came up", async () => {
  const t = term();
  const lines: string[] = [];
  const { timers } = fakeTimers();
  const m = mountXterm({ term: t as TerminalLike, timers, onLine: (l) => lines.push(l) });
  m.hold();
  m.sinks.appendText("DIALING\n");
  type(t, "Joshua\rHel");
  m.sinks.appendText("NO CARRIER\n");
  m.release(true);
  m.sinks.appendText("NUMBER TO DIAL:  ");
  await flush(t);
  assert.deepEqual(lines, [], "nothing meant for the far end reaches the local machine");
  assert.deepEqual(screen(t), ["DIALING", "NO CARRIER", "NUMBER TO DIAL:"]);
  assert.deepEqual(cursor(t), [2, 17]);
});

test("a form feed clears the tube and the next character lands top left", async () => {
  const t = term();
  const m = mountXterm({ term: t as TerminalLike, onLine: () => {} });
  m.sinks.appendRaw("LOGON:  ");
  type(t, "Joshua\r");
  trickle(m, "\fGREETINGS PROFESSOR FALKEN.\n\n");
  await flush(t);
  assert.deepEqual(screen(t), ["GREETINGS PROFESSOR FALKEN.", "", ""]);
  assert.deepEqual(cursor(t), [2, 0]);

  // Printed as a line of its own, the line feed behind it is swallowed, so a
  // program that thinks in lines still starts at the top row.
  m.sinks.appendRaw("\f");
  m.sinks.appendRaw("\n");
  m.sinks.appendRaw("AWAITING FIRST STRIKE COMMAND");
  await flush(t);
  assert.equal(row(t, 0), "AWAITING FIRST STRIKE COMMAND");
  assert.equal(row(t, 1), "");
});

test("clear() wipes the screen and keeps what is being typed", async () => {
  // The call connects while the visitor is mid-word: the dialer's screen goes,
  // the word does not.
  const t = term();
  const { timers } = fakeTimers();
  const m = mountXterm({ term: t as TerminalLike, timers, onLine: () => {} });
  m.sinks.appendText("NUMBERS\n(311) 399-2364\nDIALING\n");
  m.hold();
  type(t, "Jos");
  m.clear();
  await flush(t);
  assert.deepEqual(screen(t), ["JOS"]);
  m.sinks.appendRaw("LOGON:  ");
  m.ready();
  await flush(t);
  assert.deepEqual(screen(t), ["LOGON:  JOS"]);
});

test("shift-out and shift-in are for the line's pacing, not for the screen", async () => {
  const t = term();
  const m = mountXterm({ term: t as TerminalLike, onLine: () => {} });
  m.sinks.appendRaw("\x0eU.S. FIRST STRIKE\nCASPIAN DEFENCE\x0f\n");
  await flush(t);
  assert.deepEqual(screen(t), ["U.S. FIRST STRIKE", "CASPIAN DEFENCE", ""]);
});

test("a heading is underlined, a character at a time, and what is typed after it is not", async () => {
  const t = term();
  const m = mountXterm({ term: t as TerminalLike, onLine: () => {} });
  const underlined = (y: number, x: number) => t.buffer.active.getLine(y)!.getCell(x)!.isUnderline() !== 0;
  // DC2 ... DC4: the pack's underline (PACK.md).
  trickle(m, "\x12AWAITING\x14\nCITY:  ");
  m.ready();
  type(t, "Reno");
  await flush(t);
  assert.deepEqual(screen(t), ["AWAITING", "CITY:  RENO"]);
  assert.ok(underlined(0, 0) && underlined(0, 7), "the heading is underlined");
  assert.ok(!underlined(1, 0) && !underlined(1, 9), "the next line is not");
});

// Output comes from programs and from other people's exchanges: nothing in it
// may reach the terminal as a control. Each of these got through the regex
// filter this replaced.
const bold = (t: Terminal, y: number, x: number) => t.buffer.active.getLine(y)!.getCell(x)!.isBold() !== 0;

test("an escape sequence is never obeyed, even raw ESC [ 4 m", async () => {
  const t = term();
  const m = mountXterm({ term: t as TerminalLike, onLine: () => {} });
  m.sinks.appendRaw("KEEP\n\x1b[2J\x1b[1mX\x1b[4mY\x1b]0;title\x07Z\n");
  await flush(t);
  assert.deepEqual(screen(t), ["KEEP", "XYZ", ""]);
  assert.ok(!bold(t, 1, 0) && t.buffer.active.getLine(1)!.getCell(1)!.isUnderline() === 0);
});

test("an escape split across two chunks is dropped whole", async () => {
  const t = term();
  const m = mountXterm({ term: t as TerminalLike, onLine: () => {} });
  m.sinks.appendRaw("KEEP\n\x1b[2");
  m.sinks.appendRaw("\x1b[1mJAFTER\n");
  await flush(t);
  assert.equal(row(t, 0), "KEEP", "the screen was not cleared");
  assert.equal(row(t, 1), "JAFTER");
  assert.ok(!bold(t, 1, 0));
});

test("an escape hidden inside another does not reassemble once the outer one goes", async () => {
  const t = term();
  const m = mountXterm({ term: t as TerminalLike, onLine: () => {} });
  m.sinks.appendRaw("KEEP\n\x1b[2\x1b[1mJ\x1b\x1b[2JB\n");
  await flush(t);
  assert.equal(row(t, 0), "KEEP", "the screen was not cleared");
  assert.equal(row(t, 1), "JB");
});

test("a C1 control sequence introducer is not ESC [ in disguise", async () => {
  const t = term();
  const m = mountXterm({ term: t as TerminalLike, onLine: () => {} });
  m.sinks.appendRaw("KEEP\n\u009b2J\u009b1mX\u0085Y\x7f\x00\x07Z\n");
  await flush(t);
  assert.equal(row(t, 0), "KEEP", "the screen was not cleared");
  assert.equal(row(t, 1), "XYZ");
  assert.ok(!bold(t, 1, 0));
});

test("a sequence that never ends is given up on, and a new call starts clean", async () => {
  const t = term();
  const m = mountXterm({ term: t as TerminalLike, onLine: () => {} });
  m.sinks.appendRaw("\x1b[" + "1;".repeat(40) + "AB\n");
  m.sinks.appendRaw("\x1b[");
  m.clear();
  m.sinks.appendRaw("2JNEXT");
  await flush(t);
  assert.ok(screen(t).includes("2JNEXT"), "what follows the cut-off sequence is text again");
});

test("appendText starts a notice on a line of its own", async () => {
  const t = term();
  const m = mountXterm({ term: t as TerminalLike, onLine: () => {} });
  m.sinks.appendRaw("--CONNECTION TERMINATED--");
  m.sinks.appendText("\nNO CARRIER\n");
  m.sinks.appendText("NUMBER TO DIAL:  ");
  await flush(t);
  assert.deepEqual(screen(t), ["--CONNECTION TERMINATED--", "", "NO CARRIER", "NUMBER TO DIAL:"]);
});

test("a sequence the line left open does not eat the local machine's notices", async () => {
  // The far end opens an operating-system command and the line drops before
  // it ends. What the page prints next is its own: NO CARRIER and the dial
  // prompt must reach the screen, not be swallowed as the rest of the string.
  const t = term();
  const m = mountXterm({ term: t as TerminalLike, onLine: () => {} });
  m.sinks.appendRaw("HELLO\n");
  m.sinks.appendRaw("\x1b]");
  m.sinks.appendText("\nNO CARRIER\n");
  m.sinks.appendText("NUMBER TO DIAL:  ");
  await flush(t);
  assert.deepEqual(screen(t), ["HELLO", "", "NO CARRIER", "NUMBER TO DIAL:"]);
  // ...and the line's own text is still filtered as before: the open
  // string goes on swallowing what the far end sends after it.
  m.sinks.appendRaw("0;TITLE\x07");
  await flush(t);
  assert.ok(!screen(t).join("\n").includes("TITLE"));
});

test("a notice that leaves a sequence open does not eat the next notice", async () => {
  const t = term();
  const m = mountXterm({ term: t as TerminalLike, onLine: () => {} });
  m.sinks.appendText("SCANNING \x1b]\n");
  m.sinks.appendText("NO CARRIER\n");
  m.sinks.appendText("NUMBER TO DIAL:  ");
  await flush(t);
  assert.deepEqual(screen(t), ["SCANNING", "NO CARRIER", "NUMBER TO DIAL:"]);
});

test("a name from afar is made printable before it goes into a notice", async () => {
  // Who is calling, and the exchanges' names, come from other machines. An
  // opening sequence in one would swallow the rest of the notice it is in.
  const t = term();
  const m = mountXterm({ term: t as TerminalLike, onLine: () => {} });
  const from = "BASEMENT\x1b]0;\x9b2J\x07\n\fEXCH";
  assert.equal(printable(from), "BASEMENT]0;2JEXCH");
  m.sinks.appendText(`RING\n${printable(from)} IS CALLING.\nANSWER (Y/N):  `);
  await flush(t);
  assert.deepEqual(screen(t), ["RING", "BASEMENT]0;2JEXCH IS CALLING.", "ANSWER (Y/N):"]);
});

test("a long line wraps and typing after it still lands in the right place", async () => {
  const t = term(20, 10);
  const lines: string[] = [];
  const m = mountXterm({ term: t as TerminalLike, onLine: (l) => lines.push(l) });
  m.sinks.appendRaw("PLEASE LIST PRIMARY TARGETS:  ");
  type(t, "Las Vegas");
  await flush(t);
  assert.equal(row(t, 0), "PLEASE LIST PRIMARY");
  assert.equal(row(t, 1), "TARGETS:  LAS VEGAS");
  type(t, "\x7f\x7f\x7f\x7f\x7fSeattle and more\r");
  m.sinks.appendRaw("OK\n");
  await flush(t);
  assert.equal(row(t, 0), "PLEASE LIST PRIMARY");
  assert.equal(row(t, 1), "TARGETS:  LAS SEATTL");
  assert.equal(row(t, 2), "E AND MORE");
  assert.equal(row(t, 3), "OK");
  assert.deepEqual(lines, ["LAS SEATTLE AND MORE"]);
});

test("keys a 1983 line editor does not have are dropped, Ctrl+C is BREAK", async () => {
  const t = term();
  let breaks = 0;
  mountXterm({ term: t as TerminalLike, onLine: () => {}, onBreak: () => { breaks += 1; } });
  type(t, "A\x1b[AB\x1b[3~C\x1bOP\x03");
  await flush(t);
  assert.equal(row(t, 0), "ABC");
  assert.equal(breaks, 1);
});

test("disabled: nothing typed is shown or kept, and what was printed stays", async () => {
  const t = term();
  const lines: string[] = [];
  const m = mountXterm({ term: t as TerminalLike, onLine: (l) => lines.push(l) });
  m.setEnabled(false);
  m.sinks.appendText("LINK INTERRUPT - RESYNCHRONIZING\n");
  type(t, "SITREP\r");
  await flush(t);
  assert.deepEqual(lines, []);
  assert.equal(row(t, 0), "LINK INTERRUPT - RESYNCHRONIZING");
  assert.equal(row(t, 1), "");
  m.setEnabled(true);
  type(t, "SITREP\r");
  await flush(t);
  assert.deepEqual(lines, ["SITREP"]);
});

test("dispose stops listening to the keyboard", async () => {
  const t = term();
  const lines: string[] = [];
  const m = mountXterm({ term: t as TerminalLike, onLine: (l) => lines.push(l) });
  m.dispose();
  type(t, "X\r");
  await flush(t);
  assert.deepEqual(lines, []);
});
