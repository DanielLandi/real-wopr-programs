// The cabinet's countdown to first impact, as a clock that runs. The exchange
// says the time to impact in whole minutes (`27 MIN`, emulator/node/app/
// gtwfeed.py), once for every tick of the war and again every few seconds
// while nothing changes (the room hub repeats its last frame). The clock
// counts between those, one second every real second.
//
// Until the war's own clock moves (ZULU 00:00, the targets still being typed
// and the strike screen still drawing) it holds at the time said. Then it
// counts down from there; when the war says a time lower than the one shown
// it drops to it and counts on from that. It never goes back up while a war
// lasts (a time said higher, or the same minutes said again, change nothing)
// and never below 00:00. A new war starts it afresh at that war's time.
//
// Pure apart from its own state: `now` is seconds on any monotonic clock.

/** Seconds to impact in what the exchange said (`27 MIN`), or in the demo's
 *  `MM:SS`; null for nothing or anything else. */
export function impactSeconds(impact: string | null): number | null {
  if (impact === null) return null;
  const text = impact.trim().toUpperCase();
  const m = /^(\d{1,3}):(\d{2})$/.exec(text) ?? /^(\d{1,4}) MIN()$/.exec(text);
  return m ? Number(m[1]) * 60 + Number(m[2] || 0) : null;
}

/** Seconds as the readout's `MM:SS` (timeLines reads it). */
export function clockText(seconds: number): string {
  const s = Math.max(0, Math.floor(seconds));
  return `${String(Math.floor(s / 60)).padStart(2, "0")}:${String(s % 60).padStart(2, "0")}`;
}

/** Has the war's clock (`hh:mm`) moved off zero? */
function started(clock: string | undefined): boolean {
  const m = /^(\d+):(\d{2})$/.exec(clock ?? "");
  return m !== null && Number(m[1]) * 60 + Number(m[2]) > 0;
}

export class Countdown {
  /** What the exchange last said, in seconds. */
  private said: number | null = null;
  /** The clock: `value` seconds at `at`, counting down from then while
   *  `ticking` (the war's clock has moved). */
  private value: number | null = null;
  private at = 0;
  private ticking = false;

  /** No war: the next one starts the clock afresh. */
  reset(): void {
    this.said = null;
    this.value = null;
    this.ticking = false;
  }

  /** The seconds to show at `now`, unrounded. */
  private left(now: number): number {
    const value = this.value ?? 0;
    return this.ticking ? Math.max(0, value - Math.max(0, now - this.at)) : value;
  }

  /** The seconds to show at `now` for a feed saying `impact` with the war's
   *  clock at `clock`; null when there is nothing to count down to. */
  read(impact: string | null, clock: string | undefined, now: number): number | null {
    const v = impactSeconds(impact);
    if (v === null) {
      this.reset();
      return null;
    }
    const running = started(clock);
    if (this.said !== null && !running && (v > this.said || this.ticking)) {
      // Back at ZULU 00:00: a new war.
      this.reset();
    }
    this.said = v;
    if (this.value === null) {
      this.value = v;
      this.at = now;
    }
    if (running && !this.ticking) {
      // The war's clock has moved: count from here.
      this.value = this.left(now);
      this.at = now;
      this.ticking = true;
    }
    if (v < this.left(now)) {
      // The war says less time than is shown: down to it, and on from there.
      this.value = v;
      this.at = now;
    }
    // Whole seconds, rounded up: the time just said shows for a full second
    // (less a hair, so float noise in `now` cannot hold a second back).
    return Math.max(0, Math.ceil(this.left(now) - 1e-6));
  }
}
