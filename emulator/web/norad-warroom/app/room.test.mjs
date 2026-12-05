import test from "node:test";
import assert from "node:assert/strict";
import { panes, paneSrc, roomParams } from "./room.ts";

test("the four stations, at the routes the site and make play serve", () => {
  assert.deepEqual(panes().map((p) => [p.id, p.base]), [
    ["wall", "/bigboard/"],
    ["operator", "/norad/"],
    ["panel", "/panel/"],
    ["home", "/terminal/"],
  ]);
  assert.equal(panes({ home: "/" }).find((p) => p.id === "home").base, "/");
  assert.equal(panes({ home: "" }).find((p) => p.id === "home").base, "/terminal/");
});

test("a room is read as the bridge writes it, and a bad one is not passed on", () => {
  assert.deepEqual(roomParams("?room=qrs789"), { room: "QRS789" });
  assert.deepEqual(roomParams("?room=QRS78"), { malformedRoom: "QRS78" });
  assert.deepEqual(roomParams("?room=QRS781"), { malformedRoom: "QRS781" }, "1 is not in the alphabet");
  assert.deepEqual(roomParams(""), {});
});

test("an exchange override is passed on only over https/wss", () => {
  assert.deepEqual(
    roomParams("?api=https://a.realwopr.ai&link=wss://a.realwopr.ai/link"),
    { api: "https://a.realwopr.ai", link: "wss://a.realwopr.ai/link" },
  );
  assert.deepEqual(roomParams("?api=http://a.realwopr.ai&link=ws://a/link"), {});
});

test("a pane's iframe and its pop-out carry the room and exchange", () => {
  const p = { room: "QRS789", api: "https://a.realwopr.ai" };
  assert.equal(paneSrc("/bigboard/", p), "/bigboard/?room=QRS789&api=https%3A%2F%2Fa.realwopr.ai");
  assert.equal(paneSrc("/bigboard/?plate=none", { room: "QRS789" }), "/bigboard/?plate=none&room=QRS789");
  assert.equal(paneSrc("/norad/", {}), "/norad/");
});
