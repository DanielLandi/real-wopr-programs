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

/** Lines the finished screen takes besides its rows of numbers: the header,
 *  the blank row under the scan, and the row NUMBER TO DIAL: is asked on. */
export const SCAN_FRAME_LINES = 3;

/** The columns as they fit `rows` lines of screen (header, numbers, blank
 *  row, question). On a tube tall enough this is SCAN_COLUMNS itself. On a
 *  shorter one each column is cut to the rows there are, and its window slid
 *  along its prefix so that every number in it that answered stays in it,
 *  with a number after it where there is room. Never fewer rows than there
 *  are carriers, so the list on the right stays whole: below that (with the
 *  six carriers of David's list, a tube of eight rows or fewer, which the
 *  terminal never sizes to) the screen scrolls. */
export function scanColumns(carriers: readonly string[] = [], rows = Infinity): ScanColumn[] {
  const answered = new Set(carriers.map(digitsOf));
  const hitsIn = (col: ScanColumn) =>
    Array.from({ length: col.count }, (_, i) => i).filter((i) =>
      answered.has(digitsOf(scanNumber(col.prefix, col.first + i))),
    );
  const carriersOnScan = SCAN_COLUMNS.reduce((n, col) => n + hitsIn(col).length, 0);
  const height = Math.max(carriersOnScan, 1, rows - SCAN_FRAME_LINES);
  return SCAN_COLUMNS.map((col) => {
    if (col.count <= height) return col;
    const hits = hitsIn(col);
    let skip = 0;
    if (hits.length > 0) {
      const last = hits[hits.length - 1];
      skip = Math.min(Math.max(0, last + 2 - height), col.count - height, hits[0]);
    }
    return { prefix: col.prefix, first: col.first + skip, count: height };
  });
}

/** Every number the scan dials, column by column, in the order it dials them
 *  (on a screen of `rows` lines: see scanColumns). */
export function scanOrder(carriers: readonly string[] = [], rows = Infinity): string[] {
  return scanColumns(carriers, rows).flatMap((c) =>
    Array.from({ length: c.count }, (_, i) => scanNumber(c.prefix, c.first + i)),
  );
}

/** The scan's screen, with the first `dialled` numbers of `scanOrder()` on it
 *  (all of them by default: the finished scan), fitted to `rows` lines with
 *  the question on the last (scanColumns). `carriers` are the numbers that
 *  answered; each is listed under CARRIER TONES DETECTED once the scan has
 *  reached it. A carrier the scan never dials is not shown. */
export function scanScreen(carriers: readonly string[], dialled = Infinity, rows = Infinity): string {
  const columns = scanColumns(carriers, rows);
  const order = scanOrder(carriers, rows);
  const reached = Math.max(0, Math.min(dialled, order.length));
  const answered = new Set(carriers.map(digitsOf));
  const found = order.slice(0, reached).filter((n) => answered.has(digitsOf(n)));

  let header = "";
  columns.forEach((_, c) => {
    header = header.padEnd(c * COLUMN_PITCH) + NUMBER_HEADING;
  });
  header = header.padEnd(CARRIER_COLUMN) + CARRIER_HEADING;

  const starts: number[] = [];
  let at = 0;
  for (const col of columns) {
    starts.push(at);
    at += col.count;
  }
  const height = Math.max(found.length, ...columns.map((c) => c.count));
  const lines: string[] = [];
  for (let r = 0; r < height; r++) {
    let line = "";
    columns.forEach((col, c) => {
      const i = starts[c] + r;
      if (r < col.count && i < reached) line = line.padEnd(c * COLUMN_PITCH) + order[i];
    });
    if (found[r] !== undefined) line = line.padEnd(CARRIER_COLUMN) + found[r];
    lines.push(line);
  }
  // Rows the scan has not reached yet are not printed.
  while (lines.length > 0 && lines[lines.length - 1] === "") lines.pop();
  return `${[header, ...lines, ""].join("\n")}\n`;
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
