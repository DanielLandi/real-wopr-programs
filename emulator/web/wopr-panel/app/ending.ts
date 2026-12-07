// What the machine does when a game is over (film-baseline S14): tic-tac-toe
// played against itself, every strategy it knows ending WINNER: NONE, a dark
// screen, and then what it learned.
//
// The player's terminal plays that ending, and the exchange tells everyone
// watching the room when each beat lands on the terminal's screen (a
// `WOPR-SCENE` message, feed.ts `Scene`). The machine follows it beat for
// beat. If nobody is at the terminal to set it off, and in the demo, the
// machine plays the same ending by itself (`ownEnding`).
//
// Pure module: no clock of its own (`now` is seconds on any monotonic clock),
// no DOM. `ending.test.mjs` walks it with a scene recorded off a live stack.

import { Countdown } from "./countdown.ts";
import type { GtwFeed, RoomStage, Scene } from "./feed.ts";
import { GAMES, type Board } from "./selfplay.ts";

export interface Cue {
  /** Seconds after the ending began. */
  t: number;
  what: string; // TTT | CODE | STRATEGY | NONE | VERDICT | DARK | GREETING | HELLO | END
  arg: string;
}

/** A scene message as cues, `offset` seconds into the ending. */
export function cues(scene: Scene, offset = 0): Cue[] {
  return scene.events.map((e) => ({ t: offset + (e.at * scene.char_ms) / 1000, what: e.what, arg: e.arg }));
}

/** The film's last words on the subject, as the readout sets them: four lines,
 *  like its countdown. */
export const CLOSING_LINES = ["A STRANGE GAME.", "THE ONLY", "WINNING MOVE IS", "NOT TO PLAY."] as const;
/** The line's typing speed, characters a second (the relay's David line). */
const TYPED_CPS = 22;
/** How long the closing lines stay up once typed. */
export const CLOSING_HOLD = 40;

export type Ending =
  /** Tic-tac-toe against itself: the position on the terminal now. */
  | { stage: "ttt"; board: Board }
  /** The launch code is found, all of it. */
  | { stage: "code" }
  /** The sweep: the strategy being played, and whether it has been decided. */
  | { stage: "sweep"; name: string; none: boolean }
  /** WINNER: NONE, alone. */
  | { stage: "verdict" }
  /** The screens go dark. */
  | { stage: "dark" }
  /** What it learned, as much of each line as has been typed. */
  | { stage: "closing"; lines: string[] };

/** The beats the machine acts on. */
const MINE = new Set(["TTT", "CODE", "STRATEGY", "NONE", "VERDICT", "DARK", "GREETING", "HELLO", "END"]);

function boardOf(arg: string): Board {
  return [...arg.padEnd(9, ".").slice(0, 9)].map((c) => (c === "X" || c === "O" ? c : " "));
}

/** What the machine shows `s` seconds into an ending, or null when it shows
 *  nothing of it: before the first beat, once the professor has been greeted
 *  (the machine waits in silence, as the terminal does), and after the
 *  closing lines have had their time. */
export function endingAt(cs: readonly Cue[], s: number): Ending | null {
  // The scene also carries beats that are the wall's alone (a strategy's
  // strike leaving, its maps going dark): the machine stays on what it was
  // showing through those.
  const past = cs.filter((c) => c.t <= s && MINE.has(c.what));
  const last = past[past.length - 1];
  if (!last) return null;
  switch (last.what) {
    case "TTT":
      return { stage: "ttt", board: boardOf(last.arg) };
    case "CODE":
      return { stage: "code" };
    case "STRATEGY":
      return { stage: "sweep", name: last.arg.replace(/^\d+ /, ""), none: false };
    case "NONE": {
      const play = past.filter((c) => c.what === "STRATEGY").pop();
      return { stage: "sweep", name: play ? play.arg.replace(/^\d+ /, "") : "", none: true };
    }
    case "VERDICT":
      return { stage: "verdict" };
    case "DARK":
      return { stage: "dark" };
    case "HELLO": {
      const lines: string[] = [];
      let typed = Math.floor((s - last.t) * TYPED_CPS);
      for (const text of CLOSING_LINES) {
        if (typed <= 0) break;
        lines.push(text.slice(0, typed));
        typed -= text.length + 1; // and the line feed after it
      }
      const whole = CLOSING_LINES.reduce((n, text) => n + text.length + 1, 0) / TYPED_CPS;
      return s > last.t + whole + CLOSING_HOLD ? null : { stage: "closing", lines };
    }
    default:
      return null; // GREETING, END
  }
}

/** The beats of the machine's own play `s` seconds into an ending: every
 *  position of tic-tac-toe and every strategy swept. Its lamps step once on
 *  each, so they race at the pace the executive set the ending at. */
export function beatsAt(cs: readonly Cue[], s: number): number {
  return cs.filter((c) => c.t <= s && (c.what === "TTT" || c.what === "STRATEGY")).length;
}

/** The strategies the machine sweeps when it plays the ending alone: the
 *  first of the executive's table (wopr/scenarios.inc), in its order. */
const OWN_STRATEGIES = [
  "USSR FIRST STRIKE", "U.S. FIRST STRIKE", "NATO / WARSAW PACT", "FAR EAST STRATEGY",
  "US USSR ESCALATION", "MIDDLE EAST WAR", "USSR CHINA ATTACK", "INDIA PAKISTAN WAR",
  "MEDITERRANEAN WAR", "HONGKONG VARIANT", "SEATO DECAPITATING", "CUBAN PROVOCATION",
  "INADVERTENT INCIDENT", "U.S. DOMESTIC", "ATLANTIC HEAVY", "CUBAN PARAMILITARY",
];

/** The ending the machine plays with nobody at the terminal: the nine
 *  self-played games (selfplay.ts: real minimax, every one a draw) faster and
 *  faster, a short sweep, the verdict, the dark, and what it learned, with no
 *  greeting to wait on. About fifty seconds. */
export function ownEnding(): Cue[] {
  const out: Cue[] = [];
  let t = 0;
  GAMES.forEach((game, g) => {
    const beat = Math.max(0.07, 0.5 * Math.pow(0.62, g));
    for (const board of game) {
      out.push({ t, what: "TTT", arg: board.map((c) => (c === " " ? "." : c)).join("") });
      t += beat;
    }
    t += 2 * beat; // the eye lands on the draw
  });
  OWN_STRATEGIES.forEach((name, i) => {
    const hold = i < 4 ? 0.55 : i < 10 ? 0.22 : 0.08;
    out.push({ t, what: "STRATEGY", arg: `${i + 1} ${name}` });
    out.push({ t: t + hold, what: "NONE", arg: String(i + 1) });
    t += 2 * hold;
  });
  out.push({ t, what: "VERDICT", arg: "" });
  out.push({ t: t + 4, what: "DARK", arg: "" });
  out.push({ t: t + 7, what: "HELLO", arg: "" });
  out.push({ t: t + 7 + 14, what: "END", arg: "" });
  return out;
}

/** How long a war that reached NO-WIN holds the machine as it stood, waiting
 *  for the player's terminal to play the ending (it does on the player's next
 *  line), before the machine plays the ending by itself. */
export const ENDING_WAIT = 90;
/** The room hub repeats the feed every 2.5 s while it has one; older than
 *  this and the game is no longer being relayed. */
export const FRESH = 12;

export type Show =
  | { mode: "idle" }
  /** A game is in the room: follow its feed, which arrived `age` seconds ago.
   *  `left`: the seconds to first impact the countdown shows (countdown.ts),
   *  when the room's director is counting them. */
  | { mode: "war"; feed: GtwFeed; age: number; left?: number | null }
  /** The war ended at NO-WIN; the ending has not started yet. */
  | { mode: "held"; feed: GtwFeed }
  /** The last act of a room played as the real world: the machine is after
   *  the launch code, and has half of it. */
  | { mode: "climax" }
  /** `beats`: how many beats of its own play the ending has had (beatsAt). */
  | { mode: "ending"; ending: Ending; beats?: number };

/** Chooses between idling, a live game, and the ending a game earns. Holds
 *  the only state the page has about the room. In a room played as the real
 *  world (feed.ts `RoomStage`) the machine follows only a war a terminal is
 *  on, shows the last act when the room jumps ahead to it, and plays no
 *  ending of its own. */
export class Director {
  private live = false;
  private ending: { start: number; cues: Cue[] } | null = null;
  private heldUntil: number | null = null;
  private room: RoomStage | null = null;
  /** The last act is on; and, once the room has put it behind it, whether an
   *  ending is still on its way here to take over from it. */
  private climax = false;
  private climaxOver = false;
  /** The countdown to first impact of the war being followed. */
  private countdown = new Countdown();

  /** The exchange said how the room is played. */
  played(room: RoomStage): void {
    if (room.mode !== (this.room?.mode ?? "show")) {
      this.live = false;
      this.heldUntil = null;
      this.climax = false;
    }
    this.room = room;
    if (room.mode === "real" && room.climax) {
      this.climax = true;
      this.climaxOver = false;
    } else if (this.climax) {
      if (this.ending) this.climaxOver = true;
      else this.climax = false;
    }
  }

  /** A scene message from the terminal, arrived at `now`. It starts when the
   *  line's lead has passed; until then the machine stays as it was. */
  scene(scene: Scene, now: number): void {
    this.ending = { start: now + scene.lead_ms / 1000, cues: cues(scene) };
  }

  /** `feed` is the last complete feed message, `feedAge` how many seconds ago
   *  it arrived. A finished war keeps being relayed (its last frame, for
   *  ever), so NO-WIN alone is not a game: only a war seen being played
   *  earns the ending. */
  show(now: number, feed: GtwFeed | null, feedAge: number): Show {
    const fresh = feed !== null && feedAge < FRESH;
    const real = this.room?.mode === "real";
    const playing = fresh && feed.status !== "NO-WIN" && (!real || this.room?.war === "on");
    if (!playing) this.countdown.reset();
    if (this.ending) {
      const s = now - this.ending.start;
      if (this.ending.cues.length === 0 || s >= this.ending.cues[0].t) {
        this.live = false;
        this.heldUntil = null;
        if (this.climaxOver) this.climax = this.climaxOver = false;
        const shown = endingAt(this.ending.cues, s);
        // A new game in the room outranks the closing lines, never the rest.
        if (shown && !(playing && shown.stage === "closing")) {
          return { mode: "ending", ending: shown, beats: beatsAt(this.ending.cues, s) };
        }
        this.ending = null;
      }
    }
    if (real && this.climax) {
      this.live = false;
      this.heldUntil = null;
      return { mode: "climax" };
    }
    if (playing) {
      this.live = true;
      this.heldUntil = null;
      return { mode: "war", feed, age: feedAge, left: this.countdown.read(feed.impact, feed.clock, now) };
    }
    if (this.live) {
      this.live = false;
      // In the real world a war that stops being relayed was hung up on:
      // there is nothing to hold, and no ending to play for it here.
      if (fresh && !real) this.heldUntil = now + ENDING_WAIT;
    }
    if (this.heldUntil !== null) {
      if (!fresh) {
        this.heldUntil = null; // the room has moved on
      } else if (now < this.heldUntil || this.ending) {
        return { mode: "held", feed };
      } else {
        // Nobody played the ending: the machine plays its own.
        this.heldUntil = null;
        this.ending = { start: now, cues: ownEnding() };
        return this.show(now, feed, feedAge);
      }
    }
    return { mode: "idle" };
  }
}
