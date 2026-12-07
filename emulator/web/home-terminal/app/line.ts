// David's phone line: what putting the phone down does, and what the war room
// is told about it.
//
// Two kinds of call reach this terminal. One David dialled rides a WoprLink;
// one that rang and was answered (Joshua calling back) rides the seat. Hanging
// up has to end whichever is up — or decline the ring, if it is still ringing.
//
// PURE: the page (page.tsx) asks, and does what it is told.

import type { Phase } from "@real-wopr/terminal/frames";
import type { LineState } from "@real-wopr/crt-kit";

/** What hanging up does now.
 *  - `decline`: a call-back is ringing; it is turned away (the seat's REJECT).
 *  - `end-callback`: an answered call-back is up; the seat hangs up on it.
 *  - `end-dialled`: a call David placed; its link hangs up.
 *  - null: there is nothing to put down. */
export type HangUpMove = "decline" | "end-callback" | "end-dialled" | null;

export function hangUpMove(phase: Phase, onCallback: boolean, hasLink: boolean): HangUpMove {
  if (phase === "ringing") return "decline";
  if (onCallback && phase === "connected") return "end-callback";
  if (hasLink) return "end-dialled";
  return null;
}

/** The call-back as the war room's control panel sees it: ringing (it offers
 *  ANSWER and HANG UP), answered and up (HANG UP), or neither. A call David
 *  dialled is not reported here: the panel already sees it in the room's
 *  status, from the exchange. */
export function lineState(phase: Phase, onCallback: boolean): LineState {
  if (phase === "ringing") return "ringing";
  if (onCallback && phase === "connected") return "call";
  return "idle";
}

/** Whether a frame arriving on the seat belongs on the screen: only while an
 *  answered call-back is up. Anything the machine had already sent when David
 *  hung up is still on its way, and must not draw over the dialer (nor say NO
 *  CARRIER for a line he put down himself). */
export function seatFrameWanted(phase: Phase, onCallback: boolean): boolean {
  return onCallback && phase === "connected";
}

/** The buttons under the tube while a call-back is on: ANSWER and HANG UP while
 *  it rings, HANG UP once it is answered. None otherwise — this is a keyboard
 *  terminal, and a call David dialled is put down with Control-D, as ever. */
export function lineButtons(phase: Phase, onCallback: boolean): Array<"answer" | "hangup"> {
  if (phase === "ringing") return ["answer", "hangup"];
  if (onCallback && phase === "connected") return ["hangup"];
  return [];
}
