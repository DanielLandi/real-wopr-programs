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

// The war room makes the room (POST <api>/api/room) and drives it (the control
// strip's polls and commands) at the exchange its ?api= names, so it gates the
// override exactly as its panes do (crt-kit endpointFromQuery): anything else
// is dropped, and the page uses the build's own exchange.
test("an exchange on realwopr.ai, a trunk exchange the hub relays, or a local stack is kept", () => {
  assert.deepEqual(
    roomParams("?api=https://wopr.realwopr.ai/x/ABC234&link=wss://wopr.realwopr.ai/x/ABC234/link"),
    { api: "https://wopr.realwopr.ai/x/ABC234", link: "wss://wopr.realwopr.ai/x/ABC234/link" },
  );
  assert.deepEqual(roomParams("?room=qrs789&api=https://realwopr.ai"), { room: "QRS789", api: "https://realwopr.ai" });
  assert.deepEqual(
    roomParams("?api=https://localhost:8443&link=wss://127.0.0.1:8443/link"),
    { api: "https://localhost:8443", link: "wss://127.0.0.1:8443/link" },
  );
});

test("an exchange on any other host is dropped, so the room is made and driven at the default", () => {
  assert.deepEqual(roomParams("?api=https://evil.example&link=wss://evil.example/link"), {});
  assert.deepEqual(roomParams("?room=QRS789&api=https://evil.example"), { room: "QRS789" });
  for (const api of [
    "https://realwopr.ai.evil.example",
    "https://evilrealwopr.ai",
    "https://evil.example/realwopr.ai",
    "https://evil.example?h=wopr.realwopr.ai",
    "https://evil.example#.realwopr.ai",
  ]) {
    assert.deepEqual(roomParams(`?${new URLSearchParams({ api })}`), {}, api);
  }
});

test("a downgraded scheme, credentials in the URL, or a value that is no URL is dropped", () => {
  assert.deepEqual(roomParams("?api=http://wopr.realwopr.ai&link=ws://wopr.realwopr.ai/link"), {});
  for (const api of [
    "https://user:pw@wopr.realwopr.ai",
    "https://user@wopr.realwopr.ai",
    "https://evil.example@wopr.realwopr.ai",
    "javascript:alert(1)",
    "https://",
    "not a url",
  ]) {
    assert.deepEqual(roomParams(`?${new URLSearchParams({ api })}`), {}, api);
  }
});

test("only the gated exchange reaches the panes and the pop-outs", () => {
  const p = roomParams("?room=QRS789&api=https://evil.example&link=wss://wopr.realwopr.ai/x/ABC234/link");
  assert.equal(
    paneSrc("/terminal/", p),
    "/terminal/?room=QRS789&link=wss%3A%2F%2Fwopr.realwopr.ai%2Fx%2FABC234%2Flink",
  );
});

test("a pane's iframe and its pop-out carry the room and exchange", () => {
  const p = { room: "QRS789", api: "https://a.realwopr.ai" };
  assert.equal(paneSrc("/bigboard/", p), "/bigboard/?room=QRS789&api=https%3A%2F%2Fa.realwopr.ai");
  assert.equal(paneSrc("/bigboard/?plate=none", { room: "QRS789" }), "/bigboard/?plate=none&room=QRS789");
  assert.equal(paneSrc("/norad/", {}), "/norad/");
});
