// Pure helpers for the operator logon flow (spec 2026-07-20). The string
// matched here is wire contract (docs/api-contract.md §4): the CLEARANCE
// ACCEPTED banner — surfaces share only the contract. Whether the access code
// is echoed is not read off any wording: W.O.P.R. marks that prompt NOECHO.

const BANNER = /^CLEARANCE ACCEPTED - (\S+) LEVEL ([1-5])$/gm;

export interface Clearance {
  callsign: string;
  level: number;
}

/** The most recent CLEARANCE ACCEPTED banner in the transcript (re-logon
 *  under a different callsign supersedes), or null before any logon. */
export function clearanceFromText(text: string): Clearance | null {
  let last: Clearance | null = null;
  for (const m of text.matchAll(BANNER)) {
    last = { callsign: m[1], level: Number(m[2]) };
  }
  return last;
}

/** The WALL handoff target: screen-wall base + this console's room, if any. */
export function wallUrl(base: string, room?: string): string {
  return room ? `${base}?room=${room}` : base;
}
