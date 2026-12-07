// The cabinet's countdown to first impact, as a clock that runs. The exchange
// says the time to impact in whole minutes (`27 MIN`, emulator/node/app/
// gtwfeed.py), once for every tick of the war and again every few seconds
// while nothing changes (the room hub repeats its last frame). The clock
// counts between those: down from what was said, at the pace the war is
// going, and never below what the next tick will say. It never goes back
// up while a war lasts, however often the same minutes are said again.
//
// It runs at the game's pace, not the wall clock's: a tick moves the war
// three minutes in a couple of seconds, so the minutes fall steadily and the
// clock reaches zero as the first warheads land. Until the war's own clock
// moves (ZULU 00:00, the targets still being typed and the strike screen
// still drawing) it holds at the time said.
//
// Pure apart from its own state: `now` is seconds on any monotonic clock.

/** Game seconds one tick moves the war (games/gtw: each tick is 3 minutes). */
export const STEP = 180;
/** The host's war clock ticks every 2.5 s (emulator/node/app/warclock.py):
 *  the pace assumed until this war's own ticks have been timed. */
const TICK_S = 2.5;
/** How much faster than the war the clock may run to catch it up. */
const CATCH_UP = 2;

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
  /** What the exchange last said, in seconds, when, and whether the war's
   *  clock was running then. */
  private said: number | null = null;
  private saidAt = 0;
  private saidRunning = false;
  /** Game seconds per second, timed from this war's ticks. */
  private rate = STEP / TICK_S;
  private shown: number | null = null;
  private last = 0;

  /** No war: the next one starts the clock afresh. */
  reset(): void {
    this.said = null;
    this.shown = null;
    this.rate = STEP / TICK_S;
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
    if (this.said !== null && v > this.said && !running) {
      // Back at the start: a new war.
      this.reset();
    }
    if (v !== this.said) {
      if (this.said !== null && v < this.said && this.saidRunning && running && now > this.saidAt) {
        // Two ticks of this war: time it.
        this.rate = Math.min(STEP, Math.max(STEP / 20, (this.said - v) / (now - this.saidAt)));
      }
      this.said = v;
      this.saidAt = now;
      this.saidRunning = running;
    }
    // Where the war is by now, never past what the next tick will say.
    const target = running ? Math.max(0, v - STEP, v - this.rate * (now - this.saidAt)) : v;
    if (this.shown === null) {
      this.shown = target;
    } else if (target < this.shown) {
      this.shown = Math.max(target, this.shown - CATCH_UP * this.rate * Math.max(0, now - this.last));
    }
    this.last = now;
    return Math.floor(this.shown);
  }
}
