// David's war-dialer: the scan of the exchange the W.O.P.R. is in, and the
// screen it leaves on his monitor.
//
// The film's frames of that screen: a header row, then dense columns of
// numbers in one area code, each column one prefix of the exchange counting
// up by one (`(311) 437-9978`, `(311) 437-9979`, ...), single-spaced, two
// spaces between columns, the third column only part way down. The columns
// take the left of the screen; the header runs most of the way across.
//
// Here each column is a window of consecutive numbers around one that
// answered, so every number on the screen is a line the scan dialled: the
// ones that answered are the numbers a visitor can dial, and are listed
// again on the right under the header's CARRIER TONES DETECTED. The rest are
// the numbers in between, which rang and found nothing.
//
// PURE: no React, no clock. The page (page.tsx) plays the scan by asking for
// the screen with more and more of it dialled.

/** One column of the scan: consecutive numbers in one prefix. */
export interface ScanColumn {
  prefix: string;
  /** The first four-digit line number in the column. */
  first: number;
  count: number;
}

/** The exchange's area code. The film's numbers are all in it. */
export const SCAN_AREA = "311";

/** The columns, left to right, in the order the scan dials them. 399 is the
 *  W.O.P.R.'s prefix (its number is (311) 399-2364); 437 and 767 are the
 *  prefixes of the film's own first two columns, which start at 9978. The
 *  third column is shorter, as the film's is. Every number that answers sits
 *  in one of these windows (wardial.test.mjs). */
export const SCAN_COLUMNS: readonly ScanColumn[] = [
  { prefix: "399", first: 2350, count: 20 },
  { prefix: "437", first: 9978, count: 20 },
  { prefix: "767", first: 9978, count: 11 },
];

/** How far apart the columns start: a number, and two spaces. */
export const COLUMN_PITCH = 16;
/** Where the numbers that answered are listed, clear of the columns. */
export const CARRIER_COLUMN = 56;
export const NUMBER_HEADING = "NUMBER";
export const CARRIER_HEADING = "CARRIER TONES DETECTED";

const digitsOf = (s: string): string => s.replace(/\D/g, "");

export function scanNumber(prefix: string, line: number): string {
  return `(${SCAN_AREA}) ${prefix}-${String(line).padStart(4, "0")}`;
}

/** Every number the scan dials, column by column, in the order it dials them. */
export function scanOrder(): string[] {
  return SCAN_COLUMNS.flatMap((c) =>
    Array.from({ length: c.count }, (_, i) => scanNumber(c.prefix, c.first + i)),
  );
}

/** The scan's screen, with the first `dialled` numbers of `scanOrder()` on it
 *  (all of them by default: the finished scan). `carriers` are the numbers
 *  that answered; each is listed under CARRIER TONES DETECTED once the scan
 *  has reached it. A carrier the scan never dials is not shown. */
export function scanScreen(carriers: readonly string[], dialled = Infinity): string {
  const order = scanOrder();
  const reached = Math.max(0, Math.min(dialled, order.length));
  const answered = new Set(carriers.map(digitsOf));
  const found = order.slice(0, reached).filter((n) => answered.has(digitsOf(n)));

  let header = "";
  SCAN_COLUMNS.forEach((_, c) => {
    header = header.padEnd(c * COLUMN_PITCH) + NUMBER_HEADING;
  });
  header = header.padEnd(CARRIER_COLUMN) + CARRIER_HEADING;

  const starts: number[] = [];
  let at = 0;
  for (const col of SCAN_COLUMNS) {
    starts.push(at);
    at += col.count;
  }
  const height = Math.max(found.length, ...SCAN_COLUMNS.map((c) => c.count));
  const rows: string[] = [];
  for (let r = 0; r < height; r++) {
    let line = "";
    SCAN_COLUMNS.forEach((col, c) => {
      const i = starts[c] + r;
      if (r < col.count && i < reached) line = line.padEnd(c * COLUMN_PITCH) + order[i];
    });
    if (found[r] !== undefined) line = line.padEnd(CARRIER_COLUMN) + found[r];
    rows.push(line);
  }
  // Rows the scan has not reached yet are not printed.
  while (rows.length > 0 && rows[rows.length - 1] === "") rows.pop();
  return `${[header, ...rows, ""].join("\n")}\n`;
}

/** The number on the scan that `typed` names: the whole number in any
 *  punctuation, the seven digits without the area code, or the last four when
 *  only one number on the scan ends that way. */
export function onScan(typed: string): string | undefined {
  const want = digitsOf(typed);
  if (want.length < 4) return undefined;
  const hits = scanOrder().filter((n) => digitsOf(n).endsWith(want));
  return hits.length === 1 ? hits[0] : undefined;
}
