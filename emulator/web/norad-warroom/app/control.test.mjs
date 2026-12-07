// The control panel, walked through the film without a browser: what it
// says to do next at each point of a room played as the real world.

import test from "node:test";
import assert from "node:assert/strict";
import { act, hint, offers, parseStatus, WOPR_NUMBER } from "./control.ts";

const room = (over = {}) =>
  parseStatus({ type: "room", mode: "real", climax: false, war: "off", strike: false,
                ending: null, home: null, norad: { at: "front-door", program: null }, ...over });

test("the exchange's answer is read strictly, and anything else is no status", () => {
  assert.equal(parseStatus(null), null);
  assert.equal(parseStatus({ mode: "film" }), null);
  assert.equal(parseStatus("<html>"), null, "a static copy of the page");
  const s = parseStatus({ mode: "real", climax: 1, war: "sideways", strike: true, ending: "soon",
                          home: { at: "game", program: "GTW; DROP" }, norad: { at: "lobby" } });
  assert.deepEqual(s, { mode: "real", climax: false, war: "off", held: false, strike: false, ending: null,
                        home: { at: "game", program: null }, norad: null });
  assert.equal(parseStatus({ mode: "real", war: "on", held: true }).held, false, "only a war left is held");
});

test("the real world, in the film's order: each step says where to type and what", () => {
  const quiet = room();
  assert.equal(act(quiet), "quiet");
  assert.deepEqual(hint(quiet), { where: "DAVID'S COMPUTER", what: "DIAL THE W.O.P.R.", keys: WOPR_NUMBER });
  assert.deepEqual(offers(quiet), { jump: true, hangUp: false, answer: false, startOver: false });

  const door = room({ home: { at: "front-door", program: null } });
  assert.equal(hint(door).keys, "Joshua");
  assert.equal(offers(door).hangUp, true);

  const joshua = room({ home: { at: "joshua", program: null } });
  assert.equal(hint(joshua).keys, "Global Thermonuclear War");
  assert.equal(act(joshua), "quiet", "talking to Joshua changes nothing at NORAD");

  const chess = room({ home: { at: "game", program: "chess" } });
  assert.equal(act(chess), "quiet", "nor does any other game");
  assert.equal(hint(chess).keys, "QUIT");

  const choosing = room({ war: "on", home: { at: "game", program: "gtw" } });
  assert.equal(act(choosing), "game");
  assert.equal(hint(choosing).keys, "2  Las Vegas  Seattle");

  const strike = room({ war: "on", strike: true, home: { at: "game", program: "gtw" } });
  assert.equal(hint(strike).where, "THE WALL");
  assert.match(hint(strike).what, /SOVIET FIRST STRIKE.*HANG UP.*JUMP AHEAD/);

  // He hangs up: in the real world the war is held where he left it, not
  // played on, and the exchange says so (`held`).
  const hungUp = room({ war: "left", held: true });
  assert.equal(act(hungUp), "quiet", "the wall is quiet again");
  assert.match(hint(hungUp).what, /HUNG UP\. THE GAME IS HELD IN THERE WHERE HE LEFT IT\. JUMP AHEAD/);
  assert.doesNotMatch(hint(hungUp).what, /STILL RUNNING/);
  assert.deepEqual(offers(hungUp), { jump: true, hangUp: false, answer: false, startOver: true });
  // A war left that is still being played says so.
  assert.match(hint(room({ war: "left" })).what, /STILL RUNNING.*JUMP AHEAD/);
});

test("the last act is played at the NORAD console: Joshua, tic-tac-toe, no players", () => {
  const climax = room({ climax: true, war: "left" });
  assert.equal(act(climax), "climax");
  assert.deepEqual([hint(climax).where, hint(climax).keys], ["NORAD CONSOLE", "Joshua"]);
  assert.deepEqual(offers(climax), { jump: false, hangUp: false, answer: false, startOver: true });
  assert.equal(hint(room({ climax: true, norad: { at: "joshua", program: null } })).keys, "Tic-Tac-Toe");
  assert.equal(hint(room({ climax: true, norad: { at: "game", program: "tictactoe" } })).keys, "0");
  assert.equal(hint(room({ climax: true, norad: { at: "norad-ops", program: null } })).keys, "Joshua");

  const lesson = room({ ending: "playing", norad: { at: "joshua", program: null } });
  assert.equal(act(lesson), "lesson");
  assert.equal(hint(lesson).keys, undefined, "nothing to type: watch");
  assert.equal(hint(room({ ending: "greeting" })).keys, "Hello.");
});

test("the show has no acts and nothing to jump to, and still says how to play", () => {
  const show = parseStatus({ mode: "show", climax: false, war: "off", ending: null, home: null, norad: null });
  assert.equal(act(show), null);
  assert.deepEqual(offers(show), { jump: false, hangUp: false, answer: false, startOver: false });
  assert.match(hint(show).what, /PLAYS THE FILM BY ITSELF/);
  assert.equal(hint(show).keys, WOPR_NUMBER);
  // He hung up mid-war: the machine plays on and the wall goes on showing it.
  assert.match(hint({ ...show, war: "left" }).what, /HUNG UP.*PLAYS ON.*RINGS HIM BACK/);
  // Should it be held all the same, the panel does not say it plays on.
  const held = hint({ ...show, war: "left", held: true }).what;
  assert.match(held, /HUNG UP\. THE GAME IS HELD\. THE MACHINE RINGS HIM BACK/);
  assert.doesNotMatch(held, /PLAYS ON/);
});

// Joshua rings David back after he hangs up on a war. The exchange sees that
// call as the machine's, not David's, so his terminal tells the page; the
// panel offers ANSWER while it rings and HANG UP until it is over, and says
// what to type.
test("the call-back: ANSWER while it rings, HANG UP until it is over", () => {
  for (const mode of ["show", "real"]) {
    const left = room({ mode, war: "left" });
    assert.deepEqual(offers(left, "ringing").answer, true);
    assert.deepEqual(offers(left, "ringing").hangUp, true);
    assert.deepEqual(hint(left, "ringing"), { where: "DAVID'S COMPUTER", what: "THE MACHINE IS CALLING HIM BACK. ANSWER", keys: "Y" });

    assert.equal(offers(left, "call").answer, false);
    assert.equal(offers(left, "call").hangUp, true, "a call-back is up although the exchange shows no home station");
    assert.equal(hint(left, "call").keys, "Are you still playing the game?");
    assert.doesNotMatch(hint(left, "call").what + hint(left, "call").keys, /\bY\b/, "no longer says to type Y");

    assert.equal(offers(left, "idle").hangUp, false);
    assert.equal(offers(left, "idle").answer, false);
  }
});
