// The scan's screen, described from the film's frames of it: a header row
// over dense columns of numbers in one area code, each column counting up by
// one, single-spaced, two spaces between columns, the third column shorter;
// the columns on the left of the screen.
import test from "node:test";
import assert from "node:assert/strict";
import {
  scanScreen,
  scanOrder,
  scanColumns,
  onScan,
  SCAN_COLUMNS,
  COLUMN_PITCH,
  CARRIER_COLUMN,
  CARRIER_HEADING,
} from "./wardial.ts";
import { DEFAULT_WOPR_NUMBER } from "./console.ts";

// The W.O.P.R. and every system on David's list (sims.ts), as the scan finds
// them: Protovision, Pacific Telephone, the school, Union Marine Bank, Pan Am.
const CARRIERS = [
  "(311) 399-2361",
  DEFAULT_WOPR_NUMBER,
  "(311) 437-9983",
  "(311) 437-9989",
  "(311) 767-9984",
  "(311) 767-9986",
];
const NUMBER = /\(\d{3}\) \d{3}-\d{4}/g;
const IS_NUMBER = /\(\d{3}\) \d{3}-\d{4}/;

/** The numbers on a row, with the column each starts in. */
function numbersOn(line) {
  return [...line.matchAll(NUMBER)].map((m) => ({ at: m.index, number: m[0] }));
}

const lineOf = (n) => Number(n.slice(-4));
const prefixOf = (n) => n.slice(6, 9);

test("one area code, the W.O.P.R.'s", () => {
  for (const n of scanOrder()) assert.ok(n.startsWith("(311) "), n);
  assert.ok(scanOrder().includes(DEFAULT_WOPR_NUMBER));
});

test("each column counts up by one, single-spaced, under a one-row header", () => {
  const rows = scanScreen(CARRIERS).split("\n");
  assert.ok(!IS_NUMBER.test(rows[0]), "the first row is the header");
  const columns = new Map();
  for (const row of rows.slice(1)) {
    for (const { at, number } of numbersOn(row)) {
      if (at >= CARRIER_COLUMN) continue;
      columns.set(at, [...(columns.get(at) ?? []), number]);
    }
  }
  assert.equal(columns.size, SCAN_COLUMNS.length);
  for (const [at, numbers] of columns) {
    const prefixes = new Set(numbers.map(prefixOf));
    assert.equal(prefixes.size, 1, `column at ${at} mixes prefixes`);
    numbers.forEach((n, i) => {
      if (i > 0) assert.equal(lineOf(n), lineOf(numbers[i - 1]) + 1, `column at ${at} skips at ${n}`);
    });
  }
  // No blank row between the header and the last number.
  const last = rows.findLastIndex((r) => IS_NUMBER.test(r));
  for (const row of rows.slice(1, last + 1)) assert.notEqual(row.trim(), "", "a blank row inside the scan");
});

test("the columns are a number and two spaces apart, and the film's own prefixes", () => {
  const first = numbersOn(scanScreen(CARRIERS).split("\n")[1]);
  const starts = first.filter((n) => n.at < CARRIER_COLUMN).map((n) => n.at);
  assert.deepEqual(starts, SCAN_COLUMNS.map((_, c) => c * COLUMN_PITCH));
  assert.equal(COLUMN_PITCH, "(311) 437-9978".length + 2);
  // The film's first two columns start at (311) 437-9978 and (311) 767-9978.
  const tops = first.map((n) => n.number);
  assert.ok(tops.includes("(311) 437-9978"));
  assert.ok(tops.includes("(311) 767-9978"));
});

test("the columns fill the left of the screen; the last is shorter; nothing passes 80", () => {
  const rows = scanScreen(CARRIERS).split("\n");
  for (const row of rows) assert.ok(row.length <= 80, `over 80: ${JSON.stringify(row)}`);
  const counts = SCAN_COLUMNS.map((c) => c.count);
  assert.ok(counts[counts.length - 1] < counts[0], "the third column is the film's part-way one");
  const right = (SCAN_COLUMNS.length - 1) * COLUMN_PITCH + "(311) 437-9978".length;
  assert.ok(right <= 80 * 2 / 3, `the columns end at ${right}, past two thirds of the line`);
});

test("the numbers that answered are listed again under CARRIER TONES DETECTED", () => {
  const rows = scanScreen(CARRIERS).split("\n");
  assert.equal(rows[0].indexOf(CARRIER_HEADING), CARRIER_COLUMN);
  const listed = rows.slice(1).flatMap(numbersOn).filter((n) => n.at === CARRIER_COLUMN).map((n) => n.number);
  assert.deepEqual(listed, [...CARRIERS].sort());
  // ... and only those: a number the scan never dialled is not invented.
  assert.ok(!scanScreen(["(206) 555-0142"]).includes("555-0142"));
});

test("played out, the scan fills a column at a time and lists a carrier as it reaches it", () => {
  const finished = scanScreen(CARRIERS);
  assert.equal(scanScreen(CARRIERS, scanOrder().length), finished);
  // Nothing dialled yet: the header alone.
  assert.equal(scanScreen(CARRIERS, 0).split("\n").filter((r) => r !== "").length, 1);
  const wopr = scanOrder().indexOf(DEFAULT_WOPR_NUMBER);
  const before = scanScreen(CARRIERS, wopr);
  const after = scanScreen(CARRIERS, wopr + 1);
  assert.equal(before.split(DEFAULT_WOPR_NUMBER).length - 1, 0);
  assert.equal(after.split(DEFAULT_WOPR_NUMBER).length - 1, 2, "in its column, and under the heading");
  // While the first column fills, the second has not started.
  assert.ok(!before.includes("(311) 437-"));
});

test("a number is found on the scan the way it is read off it", () => {
  assert.equal(onScan("(311) 399-2351"), "(311) 399-2351");
  assert.equal(onScan("399-2351"), "(311) 399-2351");
  assert.equal(onScan("2351"), "(311) 399-2351");
  assert.equal(onScan("2361"), "(311) 399-2361");
  assert.equal(onScan("9989"), "(311) 437-9989");
  // two columns end in 9978: the last four alone do not say which
  assert.equal(onScan("9978"), undefined);
  assert.equal(onScan("(311) 555-0100"), undefined);
});

// --- a shorter tube ----------------------------------------------------------
// On a laptop-sized window (the war room's pane) the terminal has fewer rows
// than the full scan. The screen is fitted to them: nothing scrolls off, and
// every number that answered is still in its column and in the list.

// Ten rows is the shortest tube on which every carrier fits in its column: the
// 437 column's two (9983 and 9989) are seven numbers apart.
for (const rows of [10, 14, 18, 23, 40]) {
  test(`on a tube of ${rows} rows the whole scan shows, every carrier in its column and the list`, () => {
    const lines = scanScreen(CARRIERS, Infinity, rows).split("\n");
    // The last line is where NUMBER TO DIAL: is asked.
    assert.ok(lines.length <= rows, `${lines.length} lines on a ${rows}-row tube`);
    assert.equal(lines[lines.length - 1], "", "the question's row is free");
    assert.ok(lines[0].includes(CARRIER_HEADING), "the header is on the screen");
    const numbers = lines.slice(1).flatMap(numbersOn);
    for (const n of CARRIERS) {
      assert.ok(numbers.some((x) => x.number === n && x.at < CARRIER_COLUMN), `${n} is not in its column`);
      assert.ok(numbers.some((x) => x.number === n && x.at === CARRIER_COLUMN), `${n} is not in the list`);
    }
    // Still the film's columns: one prefix each, counting up by one.
    for (const col of scanColumns(CARRIERS, rows)) {
      const down = numbers.filter((x) => x.number.slice(6, 9) === col.prefix && x.at < CARRIER_COLUMN);
      down.forEach((x, i) => {
        if (i > 0) assert.equal(lineOf(x.number), lineOf(down[i - 1].number) + 1);
      });
    }
    // Played out on the same tube, every step fits too.
    const total = scanOrder(CARRIERS, rows).length;
    for (let d = 0; d <= total; d++) {
      assert.ok(scanScreen(CARRIERS, d, rows).split("\n").length <= rows);
    }
  });
}

test("the full scan is kept whenever the tube holds it", () => {
  const full = scanScreen(CARRIERS);
  const needs = full.split("\n").length;
  assert.equal(needs, 23, "header, twenty rows, a blank row and the question");
  assert.equal(scanScreen(CARRIERS, Infinity, needs), full);
  assert.equal(scanScreen(CARRIERS, Infinity, 40), full);
  assert.notEqual(scanScreen(CARRIERS, Infinity, needs - 1), full);
});
