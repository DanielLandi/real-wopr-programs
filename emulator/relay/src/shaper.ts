// The constraint shaper for one direction of one link (docs/comms-protocol.md §3).
// Applies framing (fixed-width chunks), baud throttling (token bucket), and
// latency ± jitter to every envelope passed through it. It never inspects the
// payload. In `fast` mode the caller resolves the profile to `off`, which
// delivers immediately but STILL applies framing and envelopes, so behavior
// (not timing) is identical (§6).

import { TokenBucket } from "./bucket.ts";
import { chunkPayload, byteLength, type Envelope, type FrameKind } from "./envelope.ts";
import type { LinkProfile } from "./config.ts";

export interface ShaperOpts {
  rng?: () => number;
  now?: () => number;
}

export interface OutboundMessage {
  kind: FrameKind;
  payload: string;
  /** Marks the end of the application message; defaults to true. */
  eom?: boolean;
}

/** What each character of a display costs on a `typed` line, in character
 *  times at the line's rate.
 *
 *  The film's terminal does not run at one speed (config.ts has the frame
 *  counts). Words are typed: a letter, a digit, the single space between two
 *  words, the full stop on the end of a sentence, a line feed — one each.
 *  A run of blanks is skipped, the way a cursor is moved rather than spaced
 *  along. And what is drawn rather than written — a rule, a board's edge, the
 *  strokes of a coastline — goes down about two and a half times as fast.
 *  A mark counts as writing when it touches a letter or a digit (IT'S, 6/23/73)
 *  and as drawing when it does not (____/'--\__).
 *
 *  A program can also say so outright: everything between SO (ASCII 14) and
 *  SI (ASCII 15) is drawn. That is how W.O.P.R. sets out a map.
 *
 *  Two more conventions let a program animate rather than type:
 *
 *  - A second SO before the SI ("shifted out twice") puts down what follows
 *    at once: it costs no line time at all, the way a frame lands on a screen
 *    driven straight from the machine. SI ends both shifts.
 *  - SYN (ASCII 22), the line's idle character, costs one character time of
 *    David's line (HOLD_RATE) and puts nothing on the screen. It is how a
 *    program holds a picture: a board drawn at once and then twenty-two SYN
 *    stays up for a second. That is so on every line, so the ending takes as
 *    long on NORAD's 9600-baud circuit as on David's; a real SYN idles one
 *    character time of its own line, which on NORAD's would put the whole
 *    ending by in a few seconds.
 *
 *  Tic-tac-toe playing itself and the scenario sweep are written this way:
 *  frames at once, holds between them, the holds getting shorter.
 *
 *  An escape sequence (ESC [ 4 m, underline on; ESC [ 24 m, off) changes how
 *  the text after it looks and costs nothing: it rides with the next
 *  character. */
export const DRAWN = 0.4;
export const SO = "\x0e";
export const SI = "\x0f";
export const SYN = "\x16";
export const ESC = "\x1b";
/** Holds a second: David's line, the film's screen. */
export const HOLD_RATE = 22;
/** `level` is how far the line is shifted out: 0 typed, 1 drawn, 2 at once.
 *  `hold` is what a SYN costs in this line's character times. */
export function costs(chars: string[], level = 0, hold = 1): { cost: number[]; level: number } {
  const alnum = (c: string | undefined) => c !== undefined && /[A-Za-z0-9]/.test(c);
  const blank = (c: string | undefined) => c === undefined || c === " " || c === "\n" || c === "\f";
  const cost: number[] = [];
  for (let i = 0; i < chars.length; i++) {
    const c = chars[i];
    if (c === ESC) {
      // ESC [ parameters final-byte, or ESC and one more character.
      cost.push(0);
      if (chars[i + 1] === "[") {
        cost.push(0);
        i++;
        while (i + 1 < chars.length) {
          i++;
          cost.push(0);
          if (/[@-~]/.test(chars[i])) break;
        }
      } else if (i + 1 < chars.length) {
        cost.push(0);
        i++;
      }
      continue;
    }
    if (c === SO) { level = Math.min(2, level + 1); cost.push(0); continue; }
    if (c === SI) { level = 0; cost.push(0); continue; }
    if (c === SYN) { cost.push(hold); continue; }
    if (level >= 2 || c === "\f" || c === "\r") { cost.push(0); continue; }
    const drawing = level === 1;
    if (c === " ") {
      const single = !blank(chars[i - 1]) && !blank(chars[i + 1]);
      cost.push(single ? (drawing ? DRAWN : 1) : 0);
      continue;
    }
    if (drawing) { cost.push(DRAWN); continue; }
    if (c === "\n" || alnum(c)) { cost.push(1); continue; }
    cost.push(alnum(chars[i - 1]) || alnum(chars[i + 1]) ? 1 : DRAWN);
  }
  return { cost, level };
}

/** What each character costs on a line that is not `typed`: a byte each, as
 *  on any serial line, except that what is put down at once costs nothing
 *  and a SYN holds the line for `hold` (as in `costs`). The animated screens
 *  then play at the same pace on every line. */
export function flatCosts(chars: string[], level = 0, hold = 1): { cost: number[]; level: number } {
  const cost: number[] = [];
  for (const c of chars) {
    if (c === SO) { level = Math.min(2, level + 1); cost.push(0); continue; }
    if (c === SI) { level = 0; cost.push(0); continue; }
    if (c === SYN) { cost.push(hold); continue; }
    cost.push(level >= 2 ? 0 : 1);
  }
  return { cost, level };
}

export class LinkShaper {
  private readonly profile: LinkProfile;
  private readonly linkName: string;
  private readonly session: string;
  private readonly deliver: (e: Envelope) => void;
  private readonly bucket: TokenBucket;
  private readonly rng: () => number;
  private readonly now: () => number;
  private queue: OutboundMessage[] = [];
  private pumping = false;
  private closed = false;
  private seq = 0;
  private lastDeliverAt = 0;
  private outbox: Array<{ at: number; frame: Envelope }> = [];
  private outboxTimer: ReturnType<typeof setTimeout> | null = null;
  private drainWaiters: Array<() => void> = [];
  /** How far the line is shifted out (costs, `level`). Carried across
   *  messages, because a display may arrive in more than one. */
  private level = 0;
  /** A SYN's cost in this line's character times: one of David's. */
  private readonly hold: number;

  constructor(
    profile: LinkProfile,
    linkName: string,
    session: string,
    deliver: (e: Envelope) => void,
    opts: ShaperOpts = {},
  ) {
    this.profile = profile;
    this.linkName = linkName;
    this.session = session;
    this.deliver = deliver;
    const rate = profile.baud > 0 ? profile.baud / profile.bits_per_char : 0;
    this.hold = rate > 0 ? rate / HOLD_RATE : 0;
    this.now = opts.now ?? (() => performance.now());
    // Capacity = ONE emission quantum, not one second: a serial line has no
    // credit — it never bursts after idle, it just runs at line rate. (This
    // deliberately tightens §3.1's bucket to match the physics the spec's
    // "visible-typing cadence" promise actually requires.)
    this.bucket = new TokenBucket(rate, this.quantumBytesFor(rate), this.now);
    this.rng = opts.rng ?? Math.random;
  }

  private quantumBytesFor(rate: number): number {
    if (rate <= 0) return this.profile.frame_bytes;
    if (this.profile.quantum_bytes) return Math.max(1, this.profile.quantum_bytes);
    return Math.max(1, Math.min(this.profile.frame_bytes, Math.floor(rate / 15)));
  }

  /** Enqueue one application message; it will be framed, timed, and delivered. */
  send(msg: OutboundMessage): void {
    if (this.closed) return;
    this.queue.push(msg);
    void this.pump();
  }

  /** Deliver one complete envelope RIGHT NOW, bypassing baud pacing and the
   *  latency/jitter outbox. A modem's carrier-drop (NO CARRIER) is a line-state
   *  transition, not paced serial data — so the terminal control frame must
   *  reach the surface even though close() is about to discard everything still
   *  queued (issue #88). Still routes through the shaper's own seq counter and
   *  the shared deliver/encode path, so per-direction sequence stays monotonic
   *  (§5) and no frame is ever hand-built outside the codec. Intended only for
   *  the short terminal control frame issued immediately before teardown. */
  sendImmediate(msg: OutboundMessage): void {
    if (this.closed) return;
    const frame: Envelope = {
      v: 1,
      session: this.session,
      seq: this.seq++,
      kind: msg.kind,
      link: this.linkName,
      payload: msg.payload,
      eom: msg.eom ?? true,
    };
    this.deliver(frame);
  }

  /** Resolves once everything already enqueued has left the shaper: the paced
   *  queue is empty, the pump is idle, and the latency outbox has flushed. A
   *  closed shaper resolves at once — close() discards, it does not deliver.
   *  Anything sent while a drain is pending is part of that drain.
   *
   *  This is what lets a caller play the line out before dropping carrier
   *  instead of closing over the top of it (issue #62). `timeoutMs` bounds the
   *  wait: it resolves on the deadline whatever is left, because a queue that
   *  needs minutes at line rate must not hold a socket open for them. The
   *  deadline is the caller's to set — how long a drop may wait is a policy
   *  about that link, not about shaping — and a drain with no deadline waits
   *  for the line however long it takes. */
  drain(timeoutMs?: number): Promise<void> {
    if (this.idle()) return Promise.resolve();
    return new Promise<void>((resolve) => {
      let timer: ReturnType<typeof setTimeout> | null = null;
      // Self-removing, so a drain released by its deadline leaves nothing
      // behind for a later settle to call.
      const waiter = () => {
        if (timer !== null) clearTimeout(timer);
        const i = this.drainWaiters.indexOf(waiter);
        if (i >= 0) this.drainWaiters.splice(i, 1);
        resolve();
      };
      this.drainWaiters.push(waiter);
      if (timeoutMs !== undefined) timer = setTimeout(waiter, timeoutMs);
    });
  }

  private idle(): boolean {
    return this.closed
      || (this.queue.length === 0 && !this.pumping && this.outbox.length === 0);
  }

  private settleDrain(): void {
    if (!this.idle()) return;
    for (const resolve of this.drainWaiters.splice(0)) resolve();
  }

  /** Emission quantum: ~1/15 s of line rate per envelope, so the surface sees
   *  character-level trickle at 300 baud instead of 64-byte bursts. Uncapped
   *  links emit whole frames. */
  private quantumBytes(): number {
    const rate = this.profile.baud > 0 ? this.profile.baud / this.profile.bits_per_char : 0;
    return this.quantumBytesFor(rate);
  }

  /** One message on a `typed` line: a frame per character, each waiting for
   *  what that character costs. Characters that cost nothing (skipped blanks)
   *  ride in the frame of the next one that does. Only display text is paced
   *  this way — a prompt marker or a control word is a signal about the line,
   *  not something written on the screen, so it follows the text in order and
   *  costs no time of its own. */
  private async pumpTyped(msg: OutboundMessage): Promise<void> {
    const eom = msg.eom ?? true;
    const emit = (payload: string, last: boolean) => {
      this.schedule({
        v: 1, session: this.session, seq: this.seq++, kind: msg.kind,
        link: this.linkName, payload, eom: last ? eom : false,
      });
    };
    if (msg.kind !== "output") {
      emit(msg.payload, true);
      return;
    }
    const chars = [...msg.payload];
    const price = costs(chars, this.level, this.hold);
    this.level = price.level;
    let free = "";
    for (let i = 0; i < chars.length; i++) {
      if (price.cost[i] === 0 && i < chars.length - 1) {
        free += chars[i];
        continue;
      }
      await this.bucket.take(price.cost[i]);
      if (this.closed) return;
      emit(free + chars[i], i === chars.length - 1);
      free = "";
    }
    if (chars.length === 0) emit("", true);
  }

  /** An animated display on a line that is not `typed` (flatCosts): sent a
   *  quantum at a time, and never past a SYN, so each frame is on the screen
   *  for its whole hold before the next one lands. */
  private async pumpAnimated(msg: OutboundMessage): Promise<void> {
    const eom = msg.eom ?? true;
    const chars = [...msg.payload];
    const price = flatCosts(chars, this.level, this.hold);
    this.level = price.level;
    const quantum = this.quantumBytes();
    let buf = "";
    let owed = 0;
    if (chars.length === 0) {
      this.schedule({
        v: 1, session: this.session, seq: this.seq++, kind: msg.kind,
        link: this.linkName, payload: "", eom,
      });
      return;
    }
    for (let i = 0; i < chars.length; i++) {
      buf += chars[i];
      owed += price.cost[i];
      const last = i === chars.length - 1;
      if (!last && chars[i] !== SYN && owed < quantum) continue;
      await this.bucket.take(owed);
      if (this.closed) return;
      this.schedule({
        v: 1, session: this.session, seq: this.seq++, kind: msg.kind,
        link: this.linkName, payload: buf, eom: last ? eom : false,
      });
      buf = "";
      owed = 0;
    }
  }

  private async pump(): Promise<void> {
    if (this.pumping) return;
    this.pumping = true;
    try {
      while (this.queue.length > 0 && !this.closed) {
        const msg = this.queue.shift()!;
        if (this.profile.typed && this.profile.baud > 0) {
          await this.pumpTyped(msg);
          continue;
        }
        if (this.profile.baud > 0 && msg.kind === "output"
            && (this.level > 0 || /[\x0e\x16]/.test(msg.payload))) {
          await this.pumpAnimated(msg);
          continue;
        }
        const chunks = chunkPayload(msg.payload, this.profile.frame_bytes);
        const eom = msg.eom ?? true;
        for (let i = 0; i < chunks.length; i++) {
          const quanta = chunkPayload(chunks[i], this.quantumBytes());
          for (let q = 0; q < quanta.length; q++) {
            await this.bucket.take(byteLength(quanta[q]));
            if (this.closed) return;
            const last = i === chunks.length - 1 && q === quanta.length - 1;
            const frame: Envelope = {
              v: 1,
              session: this.session,
              seq: this.seq++,
              kind: msg.kind,
              link: this.linkName,
              payload: quanta[q],
              eom: last ? eom : false,
            };
            this.schedule(frame);
          }
        }
      }
    } finally {
      this.pumping = false;
      this.settleDrain();
    }
  }

  /** Latency ± jitter, applied once per frame — clamped so frames never
   *  reorder (a period serial line does not reorder bytes). Delivery runs
   *  through a single FIFO outbox with one timer chain: independent timers
   *  cannot guarantee ordering under rounding drift, a queue can. */
  private schedule(frame: Envelope): void {
    const jitter = this.profile.jitter_ms * (2 * this.rng() - 1);
    const delay = Math.max(0, this.profile.latency_ms + jitter);
    const at = Math.max(this.now() + delay, this.lastDeliverAt);
    this.lastDeliverAt = at;
    this.outbox.push({ at, frame });
    this.drainOutbox();
  }

  private drainOutbox(): void {
    if (this.closed || this.outboxTimer !== null) return;
    while (this.outbox.length > 0 && this.outbox[0].at <= this.now()) {
      this.deliver(this.outbox.shift()!.frame);
    }
    if (this.outbox.length > 0) {
      const wait = Math.max(1, this.outbox[0].at - this.now());
      this.outboxTimer = setTimeout(() => {
        this.outboxTimer = null;
        if (!this.closed) this.drainOutbox();
      }, wait);
    } else {
      this.settleDrain();
    }
  }

  close(): void {
    this.closed = true;
    this.queue = [];
    this.outbox = [];
    if (this.outboxTimer !== null) clearTimeout(this.outboxTimer);
    this.outboxTimer = null;
    this.settleDrain();
  }
}
