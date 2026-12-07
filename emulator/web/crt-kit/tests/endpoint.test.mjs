import test from "node:test";
import assert from "node:assert/strict";
import { endpointFromQuery, roomCodeFor, seatTokenFor, trustedOverride, trustedOverrideHost } from "../src/endpoint.ts";

/** Point the helper's window check at a fake location. Restored via t.after. */
function withSearch(t, search) {
  globalThis.window = { location: { search } };
  t.after(() => { delete globalThis.window; });
}

/** A fake page location for the same-origin defaults. Restored via t.after. */
function withLocation(t, protocol, host) {
  const had = Object.getOwnPropertyDescriptor(globalThis, "location");
  Object.defineProperty(globalThis, "location", { value: { protocol, host }, configurable: true });
  t.after(() => {
    if (had) Object.defineProperty(globalThis, "location", had);
    else delete globalThis.location;
  });
}

const q = (params) => "?" + new URLSearchParams(params).toString();

test("endpointFromQuery returns the fallback outside a browser", () => {
  assert.equal(endpointFromQuery("api", "https://build.example"), "https://build.example");
  assert.equal(endpointFromQuery("link", undefined), undefined);
});

test("endpointFromQuery returns the fallback when the param is absent", (t) => {
  withSearch(t, "?room=ABC234");
  assert.equal(endpointFromQuery("api", "https://build.example"), "https://build.example");
});

test("endpointFromQuery accepts overrides on realwopr.ai and its subdomains", (t) => {
  withSearch(t, q({ api: "https://realwopr.ai", link: "wss://wopr.realwopr.ai/x/ABC234/link" }));
  assert.equal(endpointFromQuery("api", "https://build.example"), "https://realwopr.ai");
  assert.equal(endpointFromQuery("link", "wss://build.example/link"), "wss://wopr.realwopr.ai/x/ABC234/link");
});

test("endpointFromQuery accepts loopback overrides for a local stack", (t) => {
  withSearch(t, q({ api: "https://localhost:8443", link: "wss://127.0.0.1:8443/link" }));
  assert.equal(endpointFromQuery("api", "https://build.example"), "https://localhost:8443");
  assert.equal(endpointFromQuery("link", "wss://build.example/link"), "wss://127.0.0.1:8443/link");
});

test("endpointFromQuery ignores an override on any other host", (t) => {
  withSearch(t, q({ api: "https://other.example", link: "wss://other.example/link" }));
  assert.equal(endpointFromQuery("api", "https://build.example"), "https://build.example");
  assert.equal(endpointFromQuery("link", "wss://build.example/link"), "wss://build.example/link");
});

test("endpointFromQuery is not fooled by look-alike hosts", (t) => {
  for (const api of [
    "https://realwopr.ai.other.example",
    "https://notrealwopr.ai",
    "https://other.example/realwopr.ai",
    "https://realwopr.ai@other.example",
    "https://user:pw@wopr.realwopr.ai",
    "https://localhost.other.example",
  ]) {
    withSearch(t, q({ api }));
    assert.equal(endpointFromQuery("api", "https://build.example"), "https://build.example", api);
  }
});

test("endpointFromQuery refuses downgraded or bogus schemes", (t) => {
  withSearch(t, q({ api: "http://wopr.realwopr.ai", link: "javascript:alert(1)" }));
  assert.equal(endpointFromQuery("api", "https://build.example"), "https://build.example");
  assert.equal(endpointFromQuery("link", "wss://build.example/link"), "wss://build.example/link");
  withSearch(t, q({ link: "ws://localhost:8080/link" }));
  assert.equal(endpointFromQuery("link", "wss://build.example/link"), "wss://build.example/link");
  withSearch(t, q({ link: "not a url" }));
  assert.equal(endpointFromQuery("link", "wss://build.example/link"), "wss://build.example/link");
});

test("trustedOverride gates a value the page read itself, as endpointFromQuery does", () => {
  const fb = "https://build.example";
  assert.equal(trustedOverride("https://wopr.realwopr.ai/x/ABC234", fb), "https://wopr.realwopr.ai/x/ABC234");
  assert.equal(trustedOverride("https://localhost:8443", undefined), "https://localhost:8443");
  assert.equal(trustedOverride(null, fb), fb);
  assert.equal(trustedOverride("", fb), fb);
  assert.equal(trustedOverride("https://evil.example", fb), fb);
  assert.equal(trustedOverride("https://evil.example", undefined), undefined);
  assert.equal(trustedOverride("http://wopr.realwopr.ai", fb), fb);
  assert.equal(trustedOverride("https://u:p@wopr.realwopr.ai", fb), fb);
  assert.equal(trustedOverride("not a url", fb), fb);
});

test("trustedOverrideHost folds case and a trailing dot", () => {
  assert.equal(trustedOverrideHost("WOPR.RealWopr.AI."), true);
  assert.equal(trustedOverrideHost("realwopr.ai.example"), false);
});

test("seatTokenFor presents the token to the comms layer that issued it", () => {
  assert.equal(
    seatTokenFor("wss://wopr.realwopr.ai/link", "wss://wopr.realwopr.ai/seat", "tok"),
    "tok",
  );
  // A trunk exchange reached through the hub's own /x/<code>/link is the hub.
  assert.equal(
    seatTokenFor("wss://wopr.realwopr.ai/x/ABC234/link", "wss://wopr.realwopr.ai/seat", "tok"),
    "tok",
  );
});

test("seatTokenFor withholds the token from an exchange on another origin", () => {
  assert.equal(seatTokenFor("wss://basement.example/link", "wss://wopr.realwopr.ai/seat", "tok"), undefined);
  assert.equal(seatTokenFor("wss://wopr.realwopr.ai:444/link", "wss://wopr.realwopr.ai/seat", "tok"), undefined);
  assert.equal(seatTokenFor("ws://wopr.realwopr.ai/link", "wss://wopr.realwopr.ai/seat", "tok"), undefined);
  assert.equal(seatTokenFor("not a url", "wss://wopr.realwopr.ai/seat", "tok"), undefined);
});

test("seatTokenFor resolves an unset URL to the page's own host, as the sockets do", (t) => {
  withLocation(t, "https:", "realwopr.ai");
  assert.equal(seatTokenFor(undefined, undefined, "tok"), "tok");
  assert.equal(seatTokenFor("wss://realwopr.ai/link", undefined, "tok"), "tok");
  assert.equal(seatTokenFor("wss://basement.example/link", undefined, "tok"), undefined);
  assert.equal(seatTokenFor(undefined, "wss://basement.example/seat", "tok"), undefined);
});

test("seatTokenFor has nothing to present without a token", () => {
  assert.equal(seatTokenFor("wss://wopr.realwopr.ai/link", "wss://wopr.realwopr.ai/seat", undefined), undefined);
});

const FLAGSHIP = "https://wopr.realwopr.ai";

test("roomCodeFor sends the room code to the exchange that holds the room", () => {
  // The war room on realwopr.ai: David dials (311) 399-2364, the flagship,
  // which is where the room was made. Without the code the wall would not
  // follow his game.
  assert.equal(roomCodeFor(FLAGSHIP, FLAGSHIP, "UXBB6B"), "UXBB6B");
  // The same exchange written another way: a trailing slash, the host's case.
  assert.equal(roomCodeFor("https://WOPR.realwopr.ai/", FLAGSHIP, "UXBB6B"), "UXBB6B");
  // A war room opened on a trunk exchange (?api=…/x/<CODE>) dialling that
  // exchange: the room is there.
  assert.equal(roomCodeFor(`${FLAGSHIP}/x/ABC234`, `${FLAGSHIP}/x/ABC234`, "UXBB6B"), "UXBB6B");
});

test("roomCodeFor withholds the room code from any other exchange", () => {
  assert.equal(roomCodeFor("https://basement.example", FLAGSHIP, "UXBB6B"), undefined);
  assert.equal(roomCodeFor("https://wopr.realwopr.ai:444", FLAGSHIP, "UXBB6B"), undefined);
  assert.equal(roomCodeFor("http://wopr.realwopr.ai", FLAGSHIP, "UXBB6B"), undefined);
  // Another operator's exchange relayed by the hub shares the hub's origin,
  // and the relay hands it the request body as it is.
  assert.equal(roomCodeFor(`${FLAGSHIP}/x/ABC234`, FLAGSHIP, "UXBB6B"), undefined);
  assert.equal(roomCodeFor(FLAGSHIP, `${FLAGSHIP}/x/ABC234`, "UXBB6B"), undefined);
  assert.equal(roomCodeFor(`${FLAGSHIP}/x/ABC234`, `${FLAGSHIP}/x/DEF567`, "UXBB6B"), undefined);
});

test("roomCodeFor withholds the room code when either address is malformed", () => {
  assert.equal(roomCodeFor("not a url", FLAGSHIP, "UXBB6B"), undefined);
  assert.equal(roomCodeFor(FLAGSHIP, "not a url", "UXBB6B"), undefined);
  assert.equal(roomCodeFor("not a url", "not a url", "UXBB6B"), undefined);
  assert.equal(roomCodeFor("javascript:x", "javascript:x", "UXBB6B"), undefined);
  assert.equal(roomCodeFor("https://user:pw@wopr.realwopr.ai", "https://user:pw@wopr.realwopr.ai", "UXBB6B"), undefined);
  // Outside a browser an unset address names no exchange.
  assert.equal(roomCodeFor(undefined, undefined, "UXBB6B"), undefined);
});

test("roomCodeFor resolves an unset address to the page's own host", (t) => {
  withLocation(t, "https:", "wopr.realwopr.ai");
  assert.equal(roomCodeFor("", "", "UXBB6B"), "UXBB6B");
  assert.equal(roomCodeFor(FLAGSHIP, undefined, "UXBB6B"), "UXBB6B");
  assert.equal(roomCodeFor("https://basement.example", "", "UXBB6B"), undefined);
});

test("roomCodeFor has nothing to send without a room", () => {
  assert.equal(roomCodeFor(FLAGSHIP, FLAGSHIP, undefined), undefined);
  assert.equal(roomCodeFor(FLAGSHIP, FLAGSHIP, ""), undefined);
});
