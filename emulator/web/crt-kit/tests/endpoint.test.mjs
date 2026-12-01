import test from "node:test";
import assert from "node:assert/strict";
import { endpointFromQuery, seatTokenFor, trustedOverrideHost } from "../src/endpoint.ts";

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
