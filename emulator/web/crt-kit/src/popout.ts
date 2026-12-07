// A station moved out of the war room into a window of its own.
//
// David's terminal and the NORAD operator's console each hold their own call:
// a session, a line, a seat. Two copies of one of them in one room are two
// terminals that diverge the moment somebody types, so popping one out of the
// war room MOVES it: the war room's pane steps aside (a placeholder in its
// place) for as long as the window lives, and comes back when the window
// closes or is sent back. A call in progress is not carried across either way;
// the station starts fresh where it lands. (The wall and the W.O.P.R. panel
// only watch the room, so a popped-out copy of them is harmless and they are
// not moved.)
//
// The two pages talk on a BroadcastChannel of the same origin, as the line
// monitor does (traffic.ts). The window says it is there, with the state of its
// line, and holds a Web Lock for as long as it lives, which the browser lets go
// of when the window closes or crashes: a tab left in the background has its
// timers slowed to one a minute, so a heartbeat alone would let a forgotten
// pop-out look closed and its station start a second time. (Where there are no
// locks the heartbeat is all there is.) the war room asks who is out, asks a window to close,
// and passes on HANG UP and ANSWER from its control panel. A window knows it is
// a pop-out by its name, which the war room's link gives it: a station opened
// any other way is not moved, and one inside the war room's iframe never is.
//
// Not the wire contract: the exchange never sees any of this.

export const POPOUT_CHANNEL = "wopr-popout";

/** The stations that move. */
export type MovablePane = "home" | "operator";

/** Joshua's call-back to David, as the war room's control panel needs it:
 *  ringing, answered and up, or neither. */
export type LineState = "idle" | "ringing" | "call";

/** How often a popped-out window says it is still there. */
export const HEARTBEAT_MS = 1000;
/** A window not heard from for this long is gone (closed without a word, or
 *  its tab frozen): the pane comes back. */
export const GONE_AFTER_MS = 3500;
/** A window that says it is going may be reloading. The pane waits this long
 *  for it to say it is back before it returns. */
export const RELOAD_GRACE_MS = 1500;

/** The window name a pop-out is opened under. The same name for the same
 *  station in the same room, so the arrow clicked twice finds the window
 *  already open rather than opening a second, and a reload keeps it. */
export function popoutName(pane: MovablePane, room: string | null): string {
  return `wopr-${pane}-${room ?? "noroom"}`;
}

/** The Web Lock a popped-out window holds while it lives. */
export function popoutLock(pane: MovablePane, room: string | null): string {
  return `wopr-popout:${popoutName(pane, room)}`;
}

interface LockManagerLike {
  request(name: string, cb: () => Promise<void>): Promise<void>;
  query(): Promise<{ held?: Array<{ name?: string }> }>;
}

function lockManager(): LockManagerLike | null {
  const n = (globalThis as { navigator?: { locks?: LockManagerLike } }).navigator;
  return n?.locks ?? null;
}

/** What a popped-out window says. */
export interface PopoutSays {
  v: 1;
  room: string | null;
  pane: MovablePane;
  say: "here" | "gone";
  line?: LineState;
}

/** What the war room asks. `who` goes to every window in the room. */
export interface RoomAsks {
  v: 1;
  room: string | null;
  pane?: MovablePane;
  ask: "who" | "close" | "hangup" | "answer";
}

const isPane = (x: unknown): x is MovablePane => x === "home" || x === "operator";
const isLine = (x: unknown): x is LineState => x === "idle" || x === "ringing" || x === "call";

function openChannel(): BroadcastChannel | null {
  if (typeof BroadcastChannel !== "function") return null;
  const ch = new BroadcastChannel(POPOUT_CHANNEL);
  // Under Node (the tests) a channel with a listener holds the process open.
  (ch as { unref?: () => void }).unref?.();
  return ch;
}

// --- the war room's side ------------------------------------------------------

/** Which stations are out of the war room, and the line of the one that has
 *  one. Pure: the clock is passed in. */
export class PopoutTracker {
  private readonly room: string | null;
  private readonly heard = new Map<MovablePane, { at: number; line: LineState }>();
  /** When the war room last sent a window away, per station: a heartbeat it
   *  had already sent is not a window coming back. */
  private readonly sentAway = new Map<MovablePane, number>();

  constructor(room: string | null) {
    this.room = room;
  }

  /** A message on the channel. True when it was a window of this room. */
  hear(m: unknown, now: number): boolean {
    const s = m as Partial<PopoutSays> | null;
    if (s?.v !== 1 || !isPane(s.pane) || (s.room ?? null) !== this.room) return false;
    if (s.say === "here") {
      const away = this.sentAway.get(s.pane);
      if (away !== undefined && now - away < HEARTBEAT_MS) return true;
      this.heard.set(s.pane, { at: now, line: isLine(s.line) ? s.line : "idle" });
      return true;
    }
    if (s.say === "gone") {
      const was = this.heard.get(s.pane);
      if (!was) return true;
      // Closed, or reloading: either way its call is over. A reload says
      // `here` again within the grace; a closed window never does.
      this.heard.set(s.pane, { at: Math.min(was.at, now - GONE_AFTER_MS + RELOAD_GRACE_MS), line: "idle" });
      return true;
    }
    return false;
  }

  /** The window's lock is held: it is alive, whatever its timers are doing. */
  held(pane: MovablePane, now: number): void {
    const away = this.sentAway.get(pane);
    if (away !== undefined && now - away < HEARTBEAT_MS) return;
    const was = this.heard.get(pane);
    this.heard.set(pane, { at: now, line: was?.line ?? "idle" });
  }

  /** The station is in a window of its own now. */
  out(pane: MovablePane, now: number): boolean {
    const h = this.heard.get(pane);
    return h !== undefined && now - h.at < GONE_AFTER_MS;
  }

  /** The popped-out station's line; idle when it is not out. */
  line(pane: MovablePane, now: number): LineState {
    return this.out(pane, now) ? this.heard.get(pane)!.line : "idle";
  }

  /** Forget a window: the war room has asked it to close. */
  forget(pane: MovablePane, now: number): void {
    this.heard.delete(pane);
    this.sentAway.set(pane, now);
  }
}

export interface PopoutWatch {
  /** Ask a popped-out station to do something: close (come back), hang up,
   *  answer. */
  ask(pane: MovablePane, what: "close" | "hangup" | "answer"): void;
  stop(): void;
}

/** The war room listens for its stations' windows. `onChange` is called with
 *  which are out, and the home line, whenever either changes. Returns null
 *  where there is no BroadcastChannel (nothing can be popped out there that
 *  would be heard). */
export function watchPopouts(
  room: string | null,
  onChange: (out: Record<MovablePane, boolean>, homeLine: LineState) => void,
): PopoutWatch | null {
  const ch = openChannel();
  if (!ch) return null;
  const tracker = new PopoutTracker(room);
  let last = "";
  const report = () => {
    const now = Date.now();
    const out = { home: tracker.out("home", now), operator: tracker.out("operator", now) };
    const line = tracker.line("home", now);
    const key = `${out.home}${out.operator}${line}`;
    if (key === last) return;
    last = key;
    onChange(out, line);
  };
  ch.onmessage = (ev: MessageEvent) => {
    if (tracker.hear(ev.data, Date.now())) report();
  };
  const locks = lockManager();
  const tick = () => {
    if (!locks) return report();
    void locks.query().then((q) => {
      const names = new Set((q.held ?? []).map((l) => l.name));
      const now = Date.now();
      for (const pane of ["home", "operator"] as const) {
        if (names.has(popoutLock(pane, room))) tracker.held(pane, now);
      }
      report();
    }, report);
  };
  const timer = setInterval(tick, HEARTBEAT_MS / 2);
  (timer as { unref?: () => void }).unref?.();
  const post = (m: RoomAsks) => {
    try {
      ch.postMessage(m);
    } catch {
      /* closed */
    }
  };
  post({ v: 1, room, ask: "who" });
  return {
    ask(pane, what) {
      post({ v: 1, room, pane, ask: what });
      if (what === "close") {
        tracker.forget(pane, Date.now());
        report();
      }
    },
    stop() {
      clearInterval(timer);
      ch.close();
    },
  };
}

// --- the popped-out window's side ---------------------------------------------

export interface PopoutHold {
  /** Tell the war room the line changed. */
  line(state: LineState): void;
  stop(): void;
}

/** A station in a window of its own holds its place: it says it is there, on a
 *  heartbeat and whenever the war room asks, and does what the war room asks
 *  of it. Asked to close, it closes its window (it was opened by a link from
 *  the war room, so it may). Returns null where there is no channel. */
export function holdPopout(opts: {
  pane: MovablePane;
  room: string | null;
  /** HANG UP or ANSWER, from the war room's control panel. */
  onAsk?: (what: "hangup" | "answer") => void;
  /** Close this window. */
  close: () => void;
}): PopoutHold | null {
  const ch = openChannel();
  if (!ch) return null;
  const { pane, room } = opts;
  let line: LineState = "idle";
  let stopped = false;
  const say = (what: "here" | "gone") => {
    if (stopped) return;
    try {
      const m: PopoutSays = { v: 1, room, pane, say: what, line };
      ch.postMessage(m);
    } catch {
      /* closed */
    }
  };
  const timer = setInterval(() => say("here"), HEARTBEAT_MS);
  (timer as { unref?: () => void }).unref?.();
  // Held until stop(), or until the browser lets go of it with the window.
  let release: (() => void) | null = null;
  void lockManager()?.request(popoutLock(pane, room), () => new Promise<void>((r) => {
    release = r;
    if (stopped) r();
  }));
  const onHide = () => say("gone");
  if (typeof window !== "undefined") window.addEventListener("pagehide", onHide);
  const stop = () => {
    if (stopped) return;
    clearInterval(timer);
    if (typeof window !== "undefined") window.removeEventListener("pagehide", onHide);
    say("gone");
    stopped = true;
    release?.();
    ch.close();
  };
  ch.onmessage = (ev: MessageEvent) => {
    const m = ev.data as Partial<RoomAsks> | null;
    if (m?.v !== 1 || (m.room ?? null) !== room) return;
    if (m.ask === "who") say("here");
    if (m.pane !== pane) return;
    if (m.ask === "close") {
      stop();
      opts.close();
    } else if (m.ask === "hangup" || m.ask === "answer") {
      opts.onAsk?.(m.ask);
    }
  };
  say("here");
  return {
    line(state) {
      if (state === line) return;
      line = state;
      say("here");
    },
    stop,
  };
}
