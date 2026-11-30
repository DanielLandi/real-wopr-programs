import test from "node:test";
import assert from "node:assert/strict";
import { clearanceFromText, wallUrl } from "./logon.ts";

test("clearanceFromText parses the banner, last one wins", () => {
  const text = "CLEARANCE ACCEPTED - NORAD-3 LEVEL 3\nDEFCON 5. READY.\n" +
    "CLEARANCE ACCEPTED - NORAD-1 LEVEL 1\nDEFCON 5. READY.\n";
  assert.deepEqual(clearanceFromText(text), { callsign: "NORAD-1", level: 1 });
  assert.equal(clearanceFromText("LOGON:  HELLO\n"), null);
});

test("wallUrl appends the room only when present", () => {
  assert.equal(wallUrl("https://x.example/warroom/"), "https://x.example/warroom/");
  assert.equal(wallUrl("https://x.example/warroom/", "ABCDEF"),
    "https://x.example/warroom/?room=ABCDEF");
});
