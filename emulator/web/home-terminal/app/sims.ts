// Dial-in easter eggs (film-baseline S2/S9 and Rung 1/2/3 systems): the
// *other* numbers on David's paper list.
//
// Every dial target here is a real SYSTEM/1 system reached through the
// bridge (DialSystem / DIAL_SYSTEMS below), the same path WOPR itself dials.
// PACIFIC TELEPHONE was the last browser-sim placeholder (see git history
// for the old DialSim/LocalSimLink in-page surface); it and its siblings
// have all been promoted to real federated systems under systems/.

/** A real remote system reachable through the bridge's SYSTEM/1 path — the
 *  same session/link machinery WOPR itself uses (Rung 2/3). */
export interface DialSystem {
  kind: "system";
  id: string;
  name: string; // directory label
  number: string; // the system's own number (its manifest's)
  /** The number David's scan found it on, when it is on the scan. */
  scan?: string;
  systemId: string; // the bridge system id (POST /api/session { system })
}

export function isSystem(t: unknown): t is DialSystem {
  return !!t && (t as DialSystem).kind === "system";
}

import { DIALABLE_SYSTEMS } from "./dial-systems.generated.ts";

/** Editorial choices about the phone book — the only place a human writes a
 *  system id, and every one is checked against the generated list below.
 *
 *  `name` is the directory label. It need not match the manifest `title`
 *  verbatim — school-mon's title is already the short "SEATTLE SCHOOL
 *  DISTRICT"; the longer "SEATTLE PUBLIC SCHOOL DISTRICT DATANET" is the
 *  runtime connect banner (login.bas), not the title. Order here is the order
 *  the directory prints.
 *
 *  `scan` is the number David's scan found the system on, in the W.O.P.R.'s
 *  exchange (wardial.ts). The film's numbers are all in one area code, and
 *  David is war-dialing for Protovision when he finds the W.O.P.R., so every
 *  system on his list answers on a (311) number on the scan; the manifest's
 *  own number is untouched and still dials. It is this terminal's alias: the
 *  node host and the relay route on the manifest's number only.
 *
 *  Each sits in one of the scan's columns, near the other carrier there, so a
 *  short tube still shows it in its column (wardial.ts scanColumns). The 399
 *  and the 437 ones end in four digits no other number on the scan ends in, so
 *  the last four alone dial them; the 767 column shares its last fours with
 *  the 437 column, as the film's two columns do. */
const LISTED: ReadonlyArray<{ systemId: string; name: string; scan?: string }> = [
  { systemId: "airline", name: "PAN AM / PANAMAC", scan: "(311) 767-9986" },
  // The monitor, not the records program: school-mon owns the number and the
  // password prompt and hands the terminal to `school` (systems.md §2.6).
  { systemId: "school-mon", name: "SEATTLE SCHOOL DISTRICT", scan: "(311) 437-9983" },
  { systemId: "protovision", name: "PROTOVISION", scan: "(311) 399-2361" },
  { systemId: "pactel", name: "PACIFIC TELEPHONE", scan: "(311) 437-9989" },
  { systemId: "umb", name: "UNION MARINE BANK", scan: "(311) 767-9984" },
];

/** Dialable, but deliberately absent from the film's list of numbers. Stated
 *  so it reads as a decision rather than an omission. */
const UNLISTED: Readonly<Record<string, string>> = {
  reference: "the SYSTEM/1 reference implementation — not a system in the film",
};

const BY_ID = new Map(DIALABLE_SYSTEMS.map((s) => [s.systemId, s]));

for (const { systemId } of LISTED) {
  if (!BY_ID.has(systemId)) {
    throw new Error(
      `sims.ts lists "${systemId}", which is not a dialable system. ` +
        `Dialable ids come from systems/<id>/harness/manifest.json (a manifest ` +
        `with a "number"). Did a system get renamed or lose its number?`,
    );
  }
}
for (const systemId of Object.keys(UNLISTED)) {
  if (!BY_ID.has(systemId)) {
    throw new Error(`sims.ts excludes "${systemId}", which is not a dialable system.`);
  }
}
// The direction the two loops above don't check: every dialable system must
// be accounted for here, one way or the other. Without this, a newly added
// system with a manifest "number" regenerates cleanly, passes --check, and
// appears in neither the phone book nor the dialer with no signal
// anywhere — the same silent-rot failure this whole design exists to
// eliminate, just running in the opposite direction.
const LISTED_IDS = new Set(LISTED.map((entry) => entry.systemId));
const UNLISTED_IDS = new Set(Object.keys(UNLISTED));
for (const { systemId } of DIALABLE_SYSTEMS) {
  if (!LISTED_IDS.has(systemId) && !UNLISTED_IDS.has(systemId)) {
    throw new Error(
      `sims.ts does not mention "${systemId}", which is dialable ` +
        `(systems/${systemId}/harness/manifest.json declares a "number"). ` +
        `List it in LISTED to put it in the phone book, or exclude it in ` +
        `UNLISTED with a reason if it belongs off the film's list on purpose.`,
    );
  }
}

export const DIAL_SYSTEMS: DialSystem[] = LISTED.map(({ systemId, name, scan }) => ({
  kind: "system",
  id: `sys-${systemId}`,
  name,
  number: BY_ID.get(systemId)!.number,
  ...(scan ? { scan } : {}),
  systemId,
}));
