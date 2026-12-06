// The wall tells the exchange what DEFCON it is showing, so the operator's
// console in the same room reads the same number on its status line and in
// SITREP (emulator/node/app/main.py `operator_defcon`). Most of what the wall
// shows exists only in this page: the loop it plays by itself, and the last
// act it plays when the room jumps ahead. Only a wall in a room says it, and
// only to an exchange that gave it a session.
//
// It says it when the number changes and again every few seconds while the
// wall is drawing, because the exchange believes it only for a while
// (roomstage.py `WALL_FRESH_S`): a wall that is closed, or whose tab stopped
// drawing, stops holding the console's number.

/** How often a wall says its DEFCON again when it has not changed. */
export const SAY_AGAIN_SECONDS = 5;

/** Where a room's wall says it, on the exchange at `api`. */
export function wallUrl(api: string, room: string): string {
  return `${api}/api/room/${room}/wall`;
}

/** Decides, frame by frame, when the wall says its DEFCON. */
export class DefconReport {
  private said: number | null = null;
  private at = -Infinity;

  /** The DEFCON to tell the exchange now, or null when there is nothing to
   *  say: the one on the wall when it changed, or when it was last said
   *  `SAY_AGAIN_SECONDS` ago. `now` is seconds on any monotonic clock. */
  due(defcon: number, now: number): number | null {
    if (!Number.isInteger(defcon) || defcon < 1 || defcon > 5) return null;
    if (defcon === this.said && now - this.at < SAY_AGAIN_SECONDS) return null;
    this.said = defcon;
    this.at = now;
    return defcon;
  }
}
