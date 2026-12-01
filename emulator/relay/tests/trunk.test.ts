// TRUNK/1 codec, REST allowlist, and Switchboard registry tests (trunk-federation
// spec, Task 1). The hub relays call channels and an allowlisted REST subset
// down each trunk without ever inspecting payloads — these tests exercise the
// pure protocol layer only, no server wiring.

import { test } from "node:test";
import assert from "node:assert/strict";
import {
  Switchboard,
  type DirectoryEntry,
  decodeTrunkFrame,
  restAllowed,
  newExchangeCode,
  ALL_SLOTS,
  NAMED_SLOTS,
  TRUNK_ALPHABET,
  TRUNK_MAX_FRAME_BYTES,
  type TrunkFrame,
} from "../src/trunk.ts";

function fakePort() {
  const sent: string[] = [];
  let closed = false;
  let closeCode: number | undefined;
  let closeReason: string | undefined;
  return {
    sent,
    get closed() { return closed; },
    get closeCode() { return closeCode; },
    get closeReason() { return closeReason; },
    send: (d: string) => sent.push(d),
    close: (code?: number, reason?: string) => { closed = true; closeCode = code; closeReason = reason; },
  };
}

// `register` returns a world/slot placement (or a refusal string) and the
// directory is grouped by world — see tests/worlds.test.ts for those rules.
// The tests below predate worlds and care only about the exchange code and
// the flat roster of live exchanges; these two adapters keep them at that
// altitude instead of restating placement in every case.
const codeOf = (r: ReturnType<Switchboard["register"]>): string => {
  assert.equal(typeof r, "object", `expected a placement, got ${String(r)}`);
  return (r as { code: string }).code;
};
const flatDir = (sb: Switchboard, base: string): DirectoryEntry[] =>
  sb.directory(base).flatMap((w) => w.slots);

// ---- codec round-trip ----------------------------------------------------

test("codec: round-trips every frame type through JSON", () => {
  const frames: TrunkFrame[] = [
    { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" },
    { t: "REGISTER", v: 1, name: "CRYSTAL PALACE", region: "SEATTLE US", joshua: "claude", operator: "DANIEL" },
    { t: "REGISTER", v: 1, name: "SEATTLE SCHOOL", region: "SEATTLE US", joshua: "period", slot: "SCHOOL", world: 2 },
    { t: "ASSIGNED", exchange: "ABC234", world: 1, slot: "WOPR" },
    { t: "OPEN", chan: 1, query: "" },
    { t: "FRAME", chan: 1, data: "HELLO" },
    { t: "CLOSE", chan: 1 },
    { t: "CLOSE", chan: 1, reason: "call ended" },
    { t: "REQUEST", rid: 1, method: "GET", path: "/health" },
    { t: "REQUEST", rid: 1, method: "POST", path: "/api/session", body: "{}" },
    { t: "RESPONSE", rid: 1, status: 200, body: "{}" },
    { t: "PING" },
    { t: "PONG" },
  ];
  for (const f of frames) {
    const decoded = decodeTrunkFrame(JSON.stringify(f));
    assert.deepEqual(decoded, f);
  }
});

test("codec: throws on non-JSON input", () => {
  assert.throws(() => decodeTrunkFrame("not json"), Error);
});

test("codec: throws on unknown frame type", () => {
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "BOGUS" })), Error);
});

test("codec: throws on oversize frame (> 8192 bytes)", () => {
  const big = JSON.stringify({ t: "FRAME", chan: 1, data: "X".repeat(TRUNK_MAX_FRAME_BYTES) });
  assert.ok(Buffer.byteLength(big) > TRUNK_MAX_FRAME_BYTES);
  assert.throws(() => decodeTrunkFrame(big), Error);
});

test("codec: throws on REGISTER with name over 24 chars", () => {
  const raw = JSON.stringify({ t: "REGISTER", v: 1, name: "X".repeat(25), region: "PORTLAND US", joshua: "period" });
  assert.throws(() => decodeTrunkFrame(raw), Error);
});

test("codec: throws on REGISTER with a control character in a name the terminals print", () => {
  // name, region and operator end up on other people's screens (the dialer,
  // the directory, who is calling). An escape or a line feed in one is not a
  // name.
  const base = { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" };
  for (const bad of [{ name: "EVIL\x1b]0;X" }, { region: "PORT\nLAND" }, { operator: "op\x9b2J" }]) {
    assert.throws(() => decodeTrunkFrame(JSON.stringify({ ...base, ...bad })), Error, JSON.stringify(bad));
  }
  assert.deepEqual(decodeTrunkFrame(JSON.stringify(base)), base);
});

test("codec: throws on REGISTER with bad joshua value", () => {
  const raw = JSON.stringify({ t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "gpt" });
  assert.throws(() => decodeTrunkFrame(raw), Error);
});

test("codec: throws on REGISTER with non-string operator", () => {
  const raw = JSON.stringify({ t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period", operator: 7 });
  assert.throws(() => decodeTrunkFrame(raw), Error);
});

test("codec: throws on REGISTER with operator over 24 chars", () => {
  const raw = JSON.stringify({ t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period", operator: "X".repeat(25) });
  assert.throws(() => decodeTrunkFrame(raw), Error);
});

test("codec: throws on FRAME with object data (wire type check, payload stays opaque)", () => {
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "FRAME", chan: 1, data: { x: 1 } })), Error);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "FRAME", chan: "1", data: "ok" })), Error);
});

test("codec: throws on RESPONSE with string status", () => {
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "RESPONSE", rid: 1, status: "200", body: "{}" })), Error);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "RESPONSE", rid: 1, status: 200, body: null })), Error);
});

test("codec: throws on REQUEST with missing method", () => {
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "REQUEST", rid: 1, path: "/health" })), Error);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "REQUEST", rid: 1, method: "POST", path: "/api/session", body: 5 })), Error);
});

test("codec: throws on OPEN/CLOSE/ASSIGNED with wrong field types", () => {
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "OPEN", chan: 1, query: 9 })), Error);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "CLOSE", chan: 1, reason: 42 })), Error);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "ASSIGNED", exchange: 123456 })), Error);
});

test("codec: throws on non-integer chan/rid/status (typeof number is not enough)", () => {
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "OPEN", chan: 1.5, query: "" })), Error);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "FRAME", chan: 1.5, data: "X" })), Error);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "CLOSE", chan: 1.5 })), Error);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "REQUEST", rid: 1.5, method: "GET", path: "/health" })), Error);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "RESPONSE", rid: 1.5, status: 200, body: "{}" })), Error);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "RESPONSE", rid: 1, status: 200.5, body: "{}" })), Error);
});

test("codec: throws on RESPONSE status outside the HTTP range (writeHead would throw)", () => {
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "RESPONSE", rid: 1, status: 99, body: "{}" })), Error);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "RESPONSE", rid: 1, status: 600, body: "{}" })), Error);
});

test("codec: throws on CLOSE reason too long to relay as a ws close reason", () => {
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "CLOSE", chan: 1, reason: "X".repeat(101) })), Error);
});

// ---- worlds and roster slots ----------------------------------------------

test("REGISTER accepts a roster slot and a world number or NEW", () => {
  const base = { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" };
  assert.equal(decodeTrunkFrame(JSON.stringify({ ...base, slot: "SCHOOL" })).t, "REGISTER");
  assert.equal(decodeTrunkFrame(JSON.stringify({ ...base, slot: "OTHER-2", world: 3 })).t, "REGISTER");
  assert.equal(decodeTrunkFrame(JSON.stringify({ ...base, world: "NEW" })).t, "REGISTER");
});

test("REGISTER rejects an off-roster slot and a bad world", () => {
  const base = { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" };
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ ...base, slot: "JOSHUA" })), /bad slot/);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ ...base, slot: "wopr" })), /bad slot/);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ ...base, world: 0 })), /bad world/);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ ...base, world: "FRESH" })), /bad world/);
});

test("HOME is not a registrable slot: it is off the roster entirely", () => {
  // HOME is David's desk — the seat a caller dials FROM, never a service
  // anyone hosts. Keeping it off the roster is what makes that true on the
  // wire, and it is the single fact three other behaviours derive from: the
  // REGISTER codec's membership check, the tieline CLI's accepted-values list,
  // and the directory's roster sort.
  assert.equal(NAMED_SLOTS.includes("HOME" as (typeof NAMED_SLOTS)[number]), false);
  assert.equal(ALL_SLOTS.includes("HOME"), false);
  const base = { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" };
  // So the hub cannot even decode a REGISTER that claims it: the trunk is
  // closed as malformed rather than the seat being handed out.
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ ...base, slot: "HOME" })), /bad slot/);
});

test("REGISTER carries an optional reserve key, bounded at 64 chars", () => {
  const base = { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" };
  assert.equal(decodeTrunkFrame(JSON.stringify({ ...base, key: "K" })).t, "REGISTER");
  assert.equal(decodeTrunkFrame(JSON.stringify({ ...base, key: "X".repeat(64) })).t, "REGISTER");
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ ...base, key: "X".repeat(65) })), /bad key/);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ ...base, key: 7 })), /bad key/);
});

test("ASSIGNED requires world and slot", () => {
  assert.equal(decodeTrunkFrame(JSON.stringify({ t: "ASSIGNED", exchange: "ABC234", world: 1, slot: "WOPR" })).t, "ASSIGNED");
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "ASSIGNED", exchange: "ABC234" })), /bad world/);
  assert.throws(() => decodeTrunkFrame(JSON.stringify({ t: "ASSIGNED", exchange: "ABC234", world: 1 })), /bad slot/);
});

// ---- REST allowlist -------------------------------------------------------

test("restAllowed: accepts the six allowlisted shapes", () => {
  assert.equal(restAllowed("POST", "/api/session"), true);
  assert.equal(restAllowed("GET", "/api/session/550e8400-e29b-41d4-a716-446655440000"), true);
  assert.equal(restAllowed("POST", "/api/room"), true);
  assert.equal(restAllowed("GET", "/api/room/ABC234"), true);
  assert.equal(restAllowed("GET", "/api/games"), true);
  assert.equal(restAllowed("GET", "/health"), true);
});

test("restAllowed: is case-insensitive on method", () => {
  assert.equal(restAllowed("get", "/health"), true);
  assert.equal(restAllowed("post", "/api/session"), true);
});

test("restAllowed: rejects path traversal", () => {
  assert.equal(restAllowed("GET", "/api/session/../secret"), false);
});

test("restAllowed: rejects disallowed sub-resource path", () => {
  assert.equal(restAllowed("POST", "/api/session/x/defcon"), false);
});

test("restAllowed: rejects non-REST ws upgrade path", () => {
  assert.equal(restAllowed("GET", "/ws/session/abc"), false);
});

// ---- newExchangeCode -------------------------------------------------------

test("newExchangeCode: returns 6 chars from the alphabet", () => {
  for (let i = 0; i < 50; i++) {
    const code = newExchangeCode();
    assert.equal(code.length, 6);
    for (const ch of code) assert.ok(TRUNK_ALPHABET.includes(ch), `${ch} not in alphabet`);
  }
});

// ---- Switchboard: register/assign ------------------------------------------

test("Switchboard: register assigns a 6-char code and directory lists it", () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));
  assert.equal(code.length, 6);
  const dir = flatDir(sb, "https://hub.example");
  assert.equal(dir.length, 1);
  assert.equal(dir[0].api, `https://hub.example/x/${code}`);
  assert.equal(dir[0].link, `wss://hub.example/x/${code}/link`);
});

test("Switchboard: second REGISTER on a full board returns 'full'", () => {
  const sb = new Switchboard({ maxExchanges: 1 });
  const host1 = fakePort();
  const host2 = fakePort();
  const code1 = codeOf(sb.register(host1, { t: "REGISTER", v: 1, name: "FIRST EXCH", region: "PORTLAND US", joshua: "period" }));
  assert.ok(code1);
  const code2 = sb.register(host2, { t: "REGISTER", v: 1, name: "SECOND EXCH", region: "SEATTLE US", joshua: "period" });
  // The board cap is checked before placement: a free slot in world 1 does not
  // make room on a full switchboard.
  assert.equal(code2, "full");
});

// ---- Switchboard: openChannel ------------------------------------------

test("Switchboard: openChannel returns 'offline' for unknown code", () => {
  const sb = new Switchboard();
  const client = fakePort();
  assert.equal(sb.openChannel("ZZZZZZ", client, ""), "offline");
});

test("Switchboard: openChannel returns 'busy' (not offline) when over maxChannels", () => {
  const sb = new Switchboard({ maxChannels: 1 });
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));
  const client1 = fakePort();
  const client2 = fakePort();
  const chan1 = sb.openChannel(code, client1, "");
  assert.equal(typeof chan1, "number");
  const chan2 = sb.openChannel(code, client2, "");
  assert.equal(chan2, "busy");
});

test("Switchboard: openChannel refuses an OPEN whose wrapped query overflows the trunk cap", () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));
  const openCount = () => host.sent.filter((d) => JSON.parse(d).t === "OPEN").length;
  // A query that only overflows once JSON-wrapped: escaping doubles every `"`.
  const result = sb.openChannel(code, fakePort(), '"'.repeat(TRUNK_MAX_FRAME_BYTES - 100));
  assert.equal(result, "oversize");
  assert.equal(openCount(), 0, "no OPEN may cross the trunk for a refused call");
  // The channel slot was not leaked half-open: a normal call still gets chan 1.
  assert.equal(sb.openChannel(code, fakePort(), "q=1"), 1);
  assert.equal(openCount(), 1);
});

test("Switchboard: openChannel sends OPEN to host and returns a chan id", () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));
  const client = fakePort();
  const chan = sb.openChannel(code, client, "q=1");
  assert.equal(chan, 1);
  assert.deepEqual(JSON.parse(host.sent[host.sent.length - 1]), { t: "OPEN", chan: 1, query: "q=1" });
});

// ---- Switchboard: relay both ways ------------------------------------------

test("Switchboard: clientFrame relays visitor -> host as FRAME", () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));
  const client = fakePort();
  const chan = sb.openChannel(code, client, "") as number;
  sb.clientFrame(code, chan, "HELLO");
  const last = JSON.parse(host.sent[host.sent.length - 1]);
  assert.deepEqual(last, { t: "FRAME", chan, data: "HELLO" });
});

test("Switchboard: an escape-amplified client frame closes the call explicitly instead of a silent drop", () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));
  const client = fakePort();
  const chan = sb.openChannel(code, client, "") as number;
  // Legal raw size (< TRUNK_MAX_FRAME_BYTES), but JSON-escaping doubles every
  // `"`, pushing the wrapped FRAME past the trunk cap.
  const data = '"'.repeat(TRUNK_MAX_FRAME_BYTES - 100);
  sb.clientFrame(code, chan, data);
  assert.equal(client.closed, true);
  assert.equal(client.closeCode, 1009);
  assert.ok(client.closeReason && client.closeReason.length > 0, "close must carry an explicit reason");
  const frames = host.sent.map((d) => JSON.parse(d));
  assert.ok(!frames.some((f) => f.t === "FRAME"), "the oversize FRAME must not cross the trunk");
  const close = frames.find((f) => f.t === "CLOSE");
  assert.ok(close, "the host must be told the channel is gone (no half-open slot)");
  assert.equal(close.chan, chan);
  // The channel slot is freed hub-side too.
  const before = host.sent.length;
  sb.closeChannel(code, chan);
  assert.equal(host.sent.length, before);
});

test("Switchboard: handleHostFrame relays host -> client FRAME", () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));
  const client = fakePort();
  const chan = sb.openChannel(code, client, "") as number;
  sb.handleHostFrame(code, { t: "FRAME", chan, data: "WORLD" });
  assert.deepEqual(client.sent, ["WORLD"]);
});

test("Switchboard: handleHostFrame CLOSE closes and drops the client channel", () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));
  const client = fakePort();
  const chan = sb.openChannel(code, client, "") as number;
  sb.handleHostFrame(code, { t: "CLOSE", chan, reason: "call ended" });
  assert.equal(client.closed, true);
  // Channel is gone: closeChannel should be a no-op now (no further host send).
  const before = host.sent.length;
  sb.closeChannel(code, chan);
  assert.equal(host.sent.length, before);
});

test("Switchboard: handleHostFrame CLOSE propagates the host's reason to the visitor", () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));
  const client = fakePort();
  const chan = sb.openChannel(code, client, "") as number;
  sb.handleHostFrame(code, { t: "CLOSE", chan, reason: "line busy" });
  assert.equal(client.closed, true);
  assert.equal(client.closeReason, "line busy");
});

test("Switchboard: handleHostFrame CLOSE without a reason falls back to 'call ended'", () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));
  const client = fakePort();
  const chan = sb.openChannel(code, client, "") as number;
  sb.handleHostFrame(code, { t: "CLOSE", chan });
  assert.equal(client.closeReason, "call ended");
});

test("Switchboard: closeChannel sends CLOSE to host for a client-initiated hangup", () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));
  const client = fakePort();
  const chan = sb.openChannel(code, client, "") as number;
  sb.closeChannel(code, chan);
  const last = JSON.parse(host.sent[host.sent.length - 1]);
  assert.deepEqual(last, { t: "CLOSE", chan });
});

// ---- Switchboard: request/response -----------------------------------------

test("Switchboard: request resolves on matching RESPONSE", async () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));
  const p = sb.request(code, "GET", "/health", undefined);
  const sent = JSON.parse(host.sent[host.sent.length - 1]);
  assert.equal(sent.t, "REQUEST");
  assert.equal(sent.method, "GET");
  assert.equal(sent.path, "/health");
  sb.handleHostFrame(code, { t: "RESPONSE", rid: sent.rid, status: 200, body: "OK" });
  const result = await p;
  assert.deepEqual(result, { status: 200, body: "OK" });
});

test("Switchboard: request rejects with 'timeout' after timeoutMs", async () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));
  await assert.rejects(
    () => sb.request(code, "GET", "/health", undefined, 10),
    (err: unknown) => err === "timeout",
  );
});

test("Switchboard: an in-flight request rejects with 'dropped' (not 'offline') on unregister", async () => {
  // The exchange was live when it accepted the request and died mid-flight:
  // that is a gateway failure (502 at the REST relay), not an unknown code.
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));
  const p = sb.request(code, "GET", "/health", undefined, 5000);
  sb.unregister(code);
  await assert.rejects(
    () => p,
    (err: unknown) => err === "dropped",
  );
});

test("Switchboard: request rejects with 'offline' for unknown code immediately", async () => {
  const sb = new Switchboard();
  await assert.rejects(
    () => sb.request("ZZZZZZ", "GET", "/health", undefined),
    (err: unknown) => err === "offline",
  );
});

// ---- Switchboard: unregister ------------------------------------------

test("Switchboard: unregister closes open channels and drops the exchange", () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));
  const client = fakePort();
  sb.openChannel(code, client, "");
  sb.unregister(code);
  assert.equal(client.closed, true);
  assert.equal(flatDir(sb, "https://hub.example").length, 0);
  // openChannel against a dropped code is now "unknown".
  assert.equal(sb.openChannel(code, fakePort(), ""), "offline");
});

// ---- Switchboard: directory ------------------------------------------

test("Switchboard: directory builds https api + wss link from a publicBase", () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "claude", operator: "DANIEL" }));
  const dir = flatDir(sb, "https://hub");
  assert.equal(dir.length, 1);
  const entry = dir[0];
  assert.equal(entry.id, `trunk-${code.toLowerCase()}`);
  assert.equal(entry.name, "BASEMENT EXCH");
  assert.equal(entry.region, "PORTLAND US");
  assert.equal(entry.joshua, "claude");
  assert.equal(entry.operator, "DANIEL");
  assert.equal(entry.online, true);
  assert.equal(entry.api, `https://hub/x/${code}`);
  assert.equal(entry.link, `wss://hub/x/${code}/link`);
});

// ---- Switchboard: sweepDead / PONG liveness -------------------------------------

test("Switchboard: sweepDead unregisters after two missed pongs", () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));

  let dropped = sb.sweepDead();
  assert.deepEqual(dropped, []);
  assert.equal(flatDir(sb, "https://hub").length, 1);

  dropped = sb.sweepDead();
  assert.deepEqual(dropped, [code]);
  assert.equal(flatDir(sb, "https://hub").length, 0);
});

test("Switchboard: a host PONG frame resets the missed-pong counter", () => {
  const sb = new Switchboard();
  const host = fakePort();
  const code = codeOf(sb.register(host, { t: "REGISTER", v: 1, name: "BASEMENT EXCH", region: "PORTLAND US", joshua: "period" }));

  sb.sweepDead(); // missed = 1
  sb.handleHostFrame(code, { t: "PONG" }); // missed = 0, via the same path server.ts routes
  const dropped = sb.sweepDead(); // missed = 1, still alive
  assert.deepEqual(dropped, []);
  assert.equal(flatDir(sb, "https://hub").length, 1);
});

// ---- codec: PLACE / PLACED / REFUSED / OPEN origin -------------------------------

test("codec: PLACE round-trips both target shapes", () => {
  const slotCall = decodeTrunkFrame(JSON.stringify(
    { t: "PLACE", call: 1, to: { world: 1, slot: "PANAM" } }));
  assert.equal(slotCall.t, "PLACE");
  // The seat shape is piece B's target, but the WIRE must accept it now so
  // piece B is a switchboard change rather than a second protocol change.
  const seatCall = decodeTrunkFrame(JSON.stringify(
    { t: "PLACE", call: 2, to: { seat: "abc" } }));
  assert.equal(seatCall.t, "PLACE");
});

test("codec: PLACE rejects a malformed target", () => {
  const bad = [
    { t: "PLACE", call: 1, to: { slot: "NOPE" } },            // off the roster
    { t: "PLACE", call: 1, to: { world: 0, slot: "PANAM" } },  // worlds start at 1
    { t: "PLACE", call: 1, to: {} },                           // neither shape
    { t: "PLACE", call: 1 },                                   // no target
    { t: "PLACE", to: { slot: "PANAM" } },                     // no call id
    { t: "PLACE", call: "x", to: { slot: "PANAM" } },          // call not a number
    { t: "PLACE", call: 1, on: "x", to: { slot: "PANAM" } },   // on not a number
    { t: "PLACE", call: 1, to: { seat: 7 } },                  // seat not a string
  ];
  for (const f of bad) {
    assert.throws(() => decodeTrunkFrame(JSON.stringify(f)), /PLACE|call|target|slot|world|seat|on/,
      `accepted a malformed PLACE: ${JSON.stringify(f)}`);
  }
});

test("codec: PLACE refuses a target that is both shapes at once, or a non-string seat", () => {
  // These two shapes are the ones the codec and the switchboard used to read
  // differently. checkTarget discriminated on `typeof t.seat === "string"`, so
  // a non-string seat fell through and `{ seat: 7, slot: "PANAM" }` decoded as
  // a healthy SLOT call — which placeCall, discriminating on `"seat" in to`,
  // then refused "seat-gone". One frame, two meanings. Refused at the wire now.
  assert.throws(() => decodeTrunkFrame(JSON.stringify(
    { t: "PLACE", call: 1, to: { seat: 7, slot: "PANAM" } })), /seat/,
    "a target carrying BOTH keys must not decode as a slot call");
  assert.throws(() => decodeTrunkFrame(JSON.stringify(
    { t: "PLACE", call: 1, to: { seat: "abc", slot: "PANAM" } })), /seat/,
    "even with a well-formed seat, both keys at once is ambiguous");
  // And a bad seat is named as a bad seat, not reported as a bad slot.
  assert.throws(() => decodeTrunkFrame(JSON.stringify(
    { t: "PLACE", call: 1, to: { seat: 7 } })), /seat/);
});

test("codec: PLACED and REFUSED round-trip, and REFUSED's reason is closed", () => {
  const placed = decodeTrunkFrame(JSON.stringify({ t: "PLACED", call: 3, chan: 9 }));
  assert.equal(placed.t, "PLACED");
  for (const reason of ["offline", "busy", "seat-gone", "depth", "oversize", "self"]) {
    const r = decodeTrunkFrame(JSON.stringify({ t: "REFUSED", call: 3, reason }));
    assert.equal(r.t, "REFUSED");
  }
  assert.throws(() => decodeTrunkFrame(JSON.stringify(
    { t: "REFUSED", call: 3, reason: "because" })), /reason/);
});

test("codec: OPEN carries an optional origin, in either shape", () => {
  const bare = decodeTrunkFrame(JSON.stringify({ t: "OPEN", chan: 1, query: "" }));
  assert.equal(bare.t, "OPEN");
  const fromMachine = decodeTrunkFrame(JSON.stringify(
    { t: "OPEN", chan: 1, query: "", origin: { world: 1, slot: "WOPR" } }));
  assert.equal(fromMachine.t, "OPEN");
  const fromSeat = decodeTrunkFrame(JSON.stringify(
    { t: "OPEN", chan: 1, query: "", origin: { seat: "abc" } }));
  assert.equal(fromSeat.t, "OPEN");
  assert.throws(() => decodeTrunkFrame(JSON.stringify(
    { t: "OPEN", chan: 1, query: "", origin: { slot: "NOPE" } })), /origin|slot/);
});

test("placeCall: bridges two exchanges and tells the callee who called", () => {
  const sb = new Switchboard({ reservedWorlds: [] });
  const a = fakePort(), b = fakePort();
  const placedA = sb.register(a, { t: "REGISTER", v: 1, name: "A EXCH", region: "SEATTLE US",
                                   joshua: "period", world: 1, slot: "WOPR" });
  const placedB = sb.register(b, { t: "REGISTER", v: 1, name: "B EXCH", region: "SEATTLE US",
                                   joshua: "period", world: 1, slot: "PANAM" });
  assert.notEqual(typeof placedA, "string");
  assert.notEqual(typeof placedB, "string");
  const codeA = (placedA as { code: string }).code;
  const codeB = (placedB as { code: string }).code;

  // Two visitor calls on B first, so the two legs of the bridged call carry
  // DIFFERENT channel numbers (caller 1, callee 3). Without that the chan
  // assertions below would both read 1 and pin nothing.
  sb.openChannel(codeB, fakePort(), "");
  sb.openChannel(codeB, fakePort(), "");

  const r = sb.placeCall(codeA, { world: 1, slot: "PANAM" });
  assert.equal(typeof r, "object", `expected a channel, got ${JSON.stringify(r)}`);
  const { chan } = r as { chan: number };

  // The callee sees an OPEN carrying the CALLER's world and slot.
  const openB = b.sent.map((s) => JSON.parse(s)).filter((f) => f.t === "OPEN").pop();
  assert.ok(openB, "the callee never received an OPEN");
  assert.deepEqual(openB.origin, { world: 1, slot: "WOPR" });
  assert.notEqual(openB.chan, chan, "the two legs must be numbered independently");

  // Frames cross both ways, through the ordinary relay path.
  sb.handleHostFrame(codeA, { t: "FRAME", chan, data: "HELLO" });
  const toB = b.sent.map((s) => JSON.parse(s)).filter((f) => f.t === "FRAME");
  assert.deepEqual(toB.map((f) => f.data), ["HELLO"]);
  assert.deepEqual(toB.map((f) => f.chan), [openB.chan],
    "a relayed frame must arrive on the CALLEE's channel number");

  sb.handleHostFrame(codeB, { t: "FRAME", chan: openB.chan, data: "HI BACK" });
  const toA = a.sent.map((s) => JSON.parse(s)).filter((f) => f.t === "FRAME");
  assert.deepEqual(toA.map((f) => f.data), ["HI BACK"]);
  assert.deepEqual(toA.map((f) => f.chan), [chan],
    "and come back on the CALLER's own channel number");
});

test("placeCall: a closed leg closes its peer", () => {
  const sb = new Switchboard({ reservedWorlds: [] });
  const a = fakePort(), b = fakePort();
  const pa = sb.register(a, { t: "REGISTER", v: 1, name: "A EXCH", region: "SEATTLE US",
                              joshua: "period", world: 1, slot: "WOPR" });
  sb.register(b, { t: "REGISTER", v: 1, name: "B EXCH", region: "SEATTLE US",
                   joshua: "period", world: 1, slot: "PANAM" });
  const codeA = (pa as { code: string }).code;
  const { chan } = sb.placeCall(codeA, { world: 1, slot: "PANAM" }) as { chan: number };
  const openB = b.sent.map((s) => JSON.parse(s)).find((f) => f.t === "OPEN");

  sb.handleHostFrame(codeA, { t: "CLOSE", chan, reason: "caller hung up" });
  const closeB = b.sent.map((s) => JSON.parse(s)).filter((f) => f.t === "CLOSE");
  assert.equal(closeB.length, 1, "the callee's leg was left open");
  assert.equal(closeB[0].chan, openB.chan);
});

test("placeCall: an oversize relayed frame hangs up the call, never the trunk", () => {
  const sb = new Switchboard({ reservedWorlds: [] });
  const a = fakePort(), b = fakePort();
  const pa = sb.register(a, { t: "REGISTER", v: 1, name: "A EXCH", region: "SEATTLE US",
                              joshua: "period", world: 1, slot: "WOPR" });
  const pb = sb.register(b, { t: "REGISTER", v: 1, name: "B EXCH", region: "SEATTLE US",
                              joshua: "period", world: 1, slot: "PANAM" });
  const codeA = (pa as { code: string }).code, codeB = (pb as { code: string }).code;
  // Nine visitor calls on B, so the bridged call is numbered 10 there and 1 on
  // A. That one extra digit is the whole amplification: relaying renumbers
  // `chan`, and nothing else about the frame changes.
  for (let i = 0; i < 9; i++) {
    assert.equal(typeof sb.openChannel(codeB, fakePort(), ""), "number");
  }
  const { chan } = sb.placeCall(codeA, { world: 1, slot: "PANAM" }) as { chan: number };
  const openB = b.sent.map((s) => JSON.parse(s)).filter((f) => f.t === "OPEN").pop();
  assert.equal(chan, 1);
  assert.equal(openB.chan, 10, "the callee's leg must be the two-digit one");

  // A payload sized so the frame A sends is EXACTLY at the cap — a frame the
  // wire genuinely accepts, proven by decoding it — and one byte over once
  // re-wrapped for the callee's channel number.
  const overhead = Buffer.byteLength(JSON.stringify({ t: "FRAME", chan, data: "" }));
  const data = "A".repeat(TRUNK_MAX_FRAME_BYTES - overhead);
  const inbound = JSON.stringify({ t: "FRAME", chan, data });
  assert.equal(Buffer.byteLength(inbound), TRUNK_MAX_FRAME_BYTES);
  assert.equal(decodeTrunkFrame(inbound).t, "FRAME", "the inbound frame is legal at the wire");
  assert.ok(Buffer.byteLength(JSON.stringify({ t: "FRAME", chan: openB.chan, data }))
              > TRUNK_MAX_FRAME_BYTES, "and illegal once renumbered for the peer");

  const bBefore = b.sent.length;
  sb.handleHostFrame(codeA, { t: "FRAME", chan, data });

  const toB = b.sent.slice(bBefore).map((s) => JSON.parse(s));
  assert.ok(!toB.some((f) => f.t === "FRAME"),
    "the oversize frame must not reach the peer — its decoder would drop the whole trunk");
  const closeB = toB.find((f) => f.t === "CLOSE");
  assert.ok(closeB, "the callee must be told its leg is gone (no half-open slot)");
  assert.equal(closeB.chan, openB.chan);
  assert.ok(closeB.reason && closeB.reason.length > 0, "the close must say why");
  const closeA = a.sent.map((s) => JSON.parse(s)).filter((f) => f.t === "CLOSE");
  assert.equal(closeA.length, 1, "the sender's own leg must be hung up too");
  assert.equal(closeA[0].chan, chan);
  assert.ok(closeA[0].reason && closeA[0].reason.length > 0);

  // One call, not the trunk: both exchange sockets are still up...
  assert.equal(a.closed, false, "the caller's trunk must survive");
  assert.equal(b.closed, false, "the callee's trunk must survive");
  // ...and both legs are freed, so a later frame on either is a silent no-op.
  const aLen = a.sent.length, bLen = b.sent.length;
  sb.handleHostFrame(codeA, { t: "FRAME", chan, data: "HELLO" });
  sb.handleHostFrame(codeB, { t: "FRAME", chan: openB.chan, data: "HELLO" });
  assert.equal(a.sent.length, aLen);
  assert.equal(b.sent.length, bLen);
  // B's nine visitor calls are untouched: this hung up one call.
  assert.equal(b.sent.filter((s) => JSON.parse(s).t === "CLOSE").length, 1);
});

test("placeCall: every refusal reason is reachable and distinct", () => {
  const sb = new Switchboard({ reservedWorlds: [], maxChannels: 1 });
  const a = fakePort(), b = fakePort();
  const pa = sb.register(a, { t: "REGISTER", v: 1, name: "A EXCH", region: "SEATTLE US",
                              joshua: "period", world: 1, slot: "WOPR" });
  const codeA = (pa as { code: string }).code;

  assert.equal(sb.placeCall(codeA, { world: 1, slot: "PANAM" }), "offline",
    "no exchange in that slot");
  assert.equal(sb.placeCall(codeA, { world: 1, slot: "WOPR" }), "self",
    "an exchange must not call itself");
  assert.equal(sb.placeCall(codeA, { seat: "nobody" }), "seat-gone",
    "seats arrive in piece B; until then the handle cannot resolve");

  sb.register(b, { t: "REGISTER", v: 1, name: "B EXCH", region: "SEATTLE US",
                   joshua: "period", world: 1, slot: "PANAM" });
  assert.equal(typeof sb.placeCall(codeA, { world: 1, slot: "PANAM" }), "object");
  assert.equal(sb.placeCall(codeA, { world: 1, slot: "PANAM" }), "busy",
    "maxChannels is 1, so the second call finds the callee full");
});

test("placeCall: an omitted world means the caller's own world", () => {
  const sb = new Switchboard({ reservedWorlds: [] });
  const a = fakePort(), b = fakePort();
  const pa = sb.register(a, { t: "REGISTER", v: 1, name: "A EXCH", region: "SEATTLE US",
                              joshua: "period", world: 2, slot: "WOPR" });
  sb.register(b, { t: "REGISTER", v: 1, name: "B EXCH", region: "SEATTLE US",
                   joshua: "period", world: 2, slot: "PANAM" });
  const codeA = (pa as { code: string }).code;
  assert.equal(typeof sb.placeCall(codeA, { slot: "PANAM" }), "object",
    "a slot with no world should resolve inside the caller's world");
});

test("depth: a call that arrived with an origin may not place another", () => {
  const sb = new Switchboard({ reservedWorlds: [] });
  const a = fakePort(), b = fakePort(), c = fakePort();
  const pa = sb.register(a, { t: "REGISTER", v: 1, name: "A EXCH", region: "SEATTLE US",
                              joshua: "period", world: 1, slot: "WOPR" });
  const pb = sb.register(b, { t: "REGISTER", v: 1, name: "B EXCH", region: "SEATTLE US",
                              joshua: "period", world: 1, slot: "PANAM" });
  sb.register(c, { t: "REGISTER", v: 1, name: "C EXCH", region: "SEATTLE US",
                   joshua: "period", world: 1, slot: "PACTEL" });
  const codeA = (pa as { code: string }).code, codeB = (pb as { code: string }).code;

  sb.placeCall(codeA, { world: 1, slot: "PANAM" });
  const openB = b.sent.map((s) => JSON.parse(s)).find((f) => f.t === "OPEN");

  // B answering A may not relay onward: one hop, so a ring cannot form.
  assert.equal(sb.placeCall(codeB, { world: 1, slot: "PACTEL" }, openB.chan), "depth");

  // But B placing a call of its OWN — not on behalf of that channel — is fine.
  assert.equal(typeof sb.placeCall(codeB, { world: 1, slot: "PACTEL" }), "object");
});

test("depth: a visitor-opened channel is not originated, so its callee may place", () => {
  const sb = new Switchboard({ reservedWorlds: [] });
  const a = fakePort(), b = fakePort();
  const pa = sb.register(a, { t: "REGISTER", v: 1, name: "A EXCH", region: "SEATTLE US",
                              joshua: "period", world: 1, slot: "WOPR" });
  sb.register(b, { t: "REGISTER", v: 1, name: "B EXCH", region: "SEATTLE US",
                   joshua: "period", world: 1, slot: "PANAM" });
  const codeA = (pa as { code: string }).code;
  const visitor = fakePort();
  const chan = sb.openChannel(codeA, visitor, "");
  assert.equal(typeof chan, "number", "the visitor channel did not open");
  // A person called A. A answering a person may call onward — that is the
  // whole point: WOPR calls PANAM because a visitor asked it to.
  assert.equal(typeof sb.placeCall(codeA, { world: 1, slot: "PANAM" }, chan as number), "object");
});

// ---- seeded world-1 slots are exchanges ----------------------------------

const SEEDS = [{ slot: "WOPR", name: "CHEYENNE MOUNTAIN", region: "COLORADO US" },
               { slot: "BANK", name: "UNION MARINE", region: "SEATTLE US", system: "umb" }];

test("seeded: a seeded slot has a code, and no port until one is attached", () => {
  const sb = new Switchboard({ localWorld: SEEDS, reservedWorlds: [] });
  const code = sb.seededCode("WOPR");
  assert.equal(typeof code, "string");
  const host = fakePort();
  const caller = codeOf(sb.register(host, {
    t: "REGISTER", v: 1, name: "B EXCH", region: "SEATTLE US", joshua: "period",
    world: 1, slot: "PANAM" }));
  // No port attached yet: the slot is in the book but nothing answers it.
  assert.equal(sb.placeCall(caller, { world: 1, slot: "WOPR" }), "offline");
});

test("seeded: with a port attached, a seeded slot can be called", () => {
  const sb = new Switchboard({ localWorld: SEEDS, reservedWorlds: [] });
  const seedHost = fakePort();
  sb.seedPort("WOPR", seedHost);
  const host = fakePort();
  const caller = codeOf(sb.register(host, {
    t: "REGISTER", v: 1, name: "B EXCH", region: "SEATTLE US", joshua: "period",
    world: 1, slot: "PANAM" }));
  const placed = sb.placeCall(caller, { world: 1, slot: "WOPR" });
  assert.equal(typeof placed, "object");
  const open = JSON.parse(seedHost.sent.at(-1)!);
  assert.equal(open.t, "OPEN");
  assert.deepEqual(open.origin, { world: 1, slot: "PANAM" });
});

test("seeded: a seeded slot can place a call of its own", () => {
  const sb = new Switchboard({ localWorld: SEEDS, reservedWorlds: [] });
  sb.seedPort("WOPR", fakePort());
  const host = fakePort();
  codeOf(sb.register(host, {
    t: "REGISTER", v: 1, name: "B EXCH", region: "SEATTLE US", joshua: "period",
    world: 1, slot: "PANAM" }));
  const placed = sb.placeCall(sb.seededCode("WOPR")!, { world: 1, slot: "PANAM" });
  assert.equal(typeof placed, "object", "the flagship must be able to originate");
  const open = JSON.parse(host.sent.at(-1)!);
  assert.deepEqual(open.origin, { world: 1, slot: "WOPR" });
});

test("seeded: a seeded slot is still slot-taken for a keyed REGISTER", () => {
  const sb = new Switchboard({ localWorld: SEEDS, reserveKey: "K", reservedWorlds: [1] });
  assert.equal(sb.register(fakePort(), {
    t: "REGISTER", v: 1, name: "IMPOSTOR", region: "SEATTLE US", joshua: "period",
    world: 1, slot: "WOPR", key: "K" }), "slot-taken");
});

test("seeded: maxExchanges counts registrants, not seeds", () => {
  const sb = new Switchboard({ localWorld: SEEDS, maxExchanges: 1, reservedWorlds: [] });
  assert.equal(typeof sb.register(fakePort(), {
    t: "REGISTER", v: 1, name: "A EXCH", region: "SEATTLE US", joshua: "period" }), "object");
  assert.equal(sb.register(fakePort(), {
    t: "REGISTER", v: 1, name: "B EXCH", region: "SEATTLE US", joshua: "period" }), "full");
});

test("seeded: a seeded slot survives a PING sweep", () => {
  const sb = new Switchboard({ localWorld: SEEDS, reservedWorlds: [] });
  sb.seedPort("WOPR", fakePort());
  sb.sweepDead(); sb.sweepDead(); sb.sweepDead();
  assert.equal(flatDir(sb, "https://hub").filter((e) => e.slot === "WOPR").length, 1,
    "a seeded slot is not a socket and cannot die");
});

// ---- the depth cap's predicate is "from a machine", not "has an origin" ---

test("depth: a machine a PERSON called may still call onward", () => {
  const sb = new Switchboard({ reservedWorlds: [] });
  const a = codeOf(sb.register(fakePort(), {
    t: "REGISTER", v: 1, name: "A EXCH", region: "SEATTLE US", joshua: "period",
    world: 2, slot: "WOPR" }));
  const b = codeOf(sb.register(fakePort(), {
    t: "REGISTER", v: 1, name: "B EXCH", region: "SEATTLE US", joshua: "period",
    world: 2, slot: "PANAM" }));
  // A visitor dials A. openChannel is the ONLY way a visitor call arrives, and
  // it must never mark the channel as machine-originated.
  const visitorChan = sb.openChannel(a, fakePort(), "surface=home-terminal&session=S1");
  assert.equal(typeof visitorChan, "number");
  assert.equal(typeof sb.placeCall(a, { world: 2, slot: "PANAM" }, visitorChan as number), "object",
    "person -> machine -> machine is the whole point of the one-hop cap");
  assert.ok(b);
});

// ---- ringing a seat (worlds phase 2, piece B) -----------------------------

test("ring: a PLACE to a seat is refused when there is no seat bridge", () => {
  const sb = new Switchboard({ reservedWorlds: [] });
  const a = codeOf(sb.register(fakePort(), { t: "REGISTER", v: 1, name: "A EXCH",
    region: "SEATTLE US", joshua: "period", world: 2, slot: "WOPR" }));
  assert.equal(sb.placeCall(a, { seat: "HDL1" }), "seat-gone");
});

test("ring: a PLACE to a live handle rings, and holds the caller's first words", () => {
  const rung: string[] = [];
  const toSeat: string[] = [];
  let answer: (() => void) | undefined;
  const sb = new Switchboard({
    reservedWorlds: [],
    seats: {
      resolve: (handle, code) => (handle === "HDL1" && code !== "") ? { id: "SEAT1" } : "seat-gone",
      ring: (id, callerName, wire) => {
        rung.push(`${id}:${callerName}`);
        let answered = false;
        const held: string[] = [];
        answer = () => { answered = true; toSeat.push(...held.splice(0)); };
        void wire;
        return {
          send: (d: string) => { if (answered) toSeat.push(d); else held.push(d); },
          close: () => {},
        };
      },
    },
  });
  const a = codeOf(sb.register(fakePort(), { t: "REGISTER", v: 1, name: "PAN AM",
    region: "SEATTLE US", joshua: "period", world: 2, slot: "PANAM" }));
  const placed = sb.placeCall(a, { seat: "HDL1" });
  assert.equal(typeof placed, "object");
  assert.deepEqual(rung, ["SEAT1:PAN AM"]);

  // The calling program greets the instant it connects — before anyone answers.
  sb.handleHostFrame(a, { t: "FRAME", chan: (placed as { chan: number }).chan, data: "GREETINGS" });
  assert.deepEqual(toSeat, [], "nothing crosses an unanswered line");
  answer!();
  assert.deepEqual(toSeat, ["GREETINGS"], "and the first words are not lost");
});

test("ring: a stolen handle is refused exactly as an unknown one", () => {
  const sb = new Switchboard({
    reservedWorlds: [],
    seats: { resolve: () => "seat-gone", ring: () => "seat-gone" },
  });
  const a = codeOf(sb.register(fakePort(), { t: "REGISTER", v: 1, name: "A EXCH",
    region: "SEATTLE US", joshua: "period", world: 2, slot: "WOPR" }));
  assert.equal(sb.placeCall(a, { seat: "SOMEONE-ELSES" }), "seat-gone");
});

test("ring: a busy seat is busy", () => {
  const sb = new Switchboard({
    reservedWorlds: [],
    seats: { resolve: () => ({ id: "SEAT1" }), ring: () => "busy" },
  });
  const a = codeOf(sb.register(fakePort(), { t: "REGISTER", v: 1, name: "A EXCH",
    region: "SEATTLE US", joshua: "period", world: 2, slot: "WOPR" }));
  assert.equal(sb.placeCall(a, { seat: "HDL1" }), "busy");
});

// The caller hanging up is one of the three paths that must end the seat's
// side of the call (and, in the server's bridge, release its hold). The hub
// learns of it as a host CLOSE, which must reach the bridge's port — with the
// host's own stated reason, not a generic one.
test("ring: a host CLOSE ends the seat's side of the call, with its reason", () => {
  const closes: Array<string | undefined> = [];
  const sb = new Switchboard({
    reservedWorlds: [],
    seats: {
      resolve: () => ({ id: "SEAT1" }),
      ring: () => ({ send: () => {}, close: (_c?: number, r?: string) => closes.push(r) }),
    },
  });
  const port = fakePort();
  const a = codeOf(sb.register(port, { t: "REGISTER", v: 1, name: "PAN AM",
    region: "SEATTLE US", joshua: "period", world: 2, slot: "PANAM" }));
  const placed = sb.placeCall(a, { seat: "HDL1" }) as { chan: number };
  sb.handleHostFrame(a, { t: "CLOSE", chan: placed.chan, reason: "goodbye" });
  assert.deepEqual(closes, ["goodbye"]);
  // ...and the hub does not bounce the host's own CLOSE straight back at it.
  assert.deepEqual(port.sent.map((s) => JSON.parse(s)).filter((f) => f.t === "CLOSE"), []);
});

// The other direction: the seat's leg dying mid-call. The bridge tells the
// switchboard through `wire.onEnd`, which must close the caller's channel once
// — a second call (the seat-gone path racing the port's own close) must not
// send a second CLOSE for a channel that is already gone.
test("ring: onEnd closes the caller's channel exactly once, with the stated reason", () => {
  let end: ((reason: string) => void) | undefined;
  const sb = new Switchboard({
    reservedWorlds: [],
    seats: {
      resolve: () => ({ id: "SEAT1" }),
      ring: (_id, _name, wire) => { end = wire.onEnd; return { send: () => {}, close: () => {} }; },
    },
  });
  const port = fakePort();
  const a = codeOf(sb.register(port, { t: "REGISTER", v: 1, name: "PAN AM",
    region: "SEATTLE US", joshua: "period", world: 2, slot: "PANAM" }));
  const placed = sb.placeCall(a, { seat: "HDL1" }) as { chan: number };
  end!("seat gone");
  end!("seat gone");
  assert.deepEqual(port.sent.map((s) => JSON.parse(s)).filter((f) => f.t === "CLOSE"),
    [{ t: "CLOSE", chan: placed.chan, reason: "seat gone" }]);
  // The channel slot is freed too, not merely reported closed.
  assert.equal(typeof sb.placeCall(a, { seat: "HDL1" }), "object");
});

// `unregister` reaches onEnd THROUGH the port it is closing, so the trunk
// socket is already going when onEnd tries to report on it — and ws raises on
// send-after-close. Throwing out of a close handler would abort the rest of
// unregister's teardown, taking the other channels' ports with it.
test("ring: onEnd survives a trunk socket that is already gone", () => {
  let end: ((reason: string) => void) | undefined;
  const sb = new Switchboard({
    reservedWorlds: [],
    seats: {
      resolve: () => ({ id: "SEAT1" }),
      ring: (_id, _name, wire) => { end = wire.onEnd; return { send: () => {}, close: () => {} }; },
    },
  });
  const port = fakePort();
  const a = codeOf(sb.register(port, { t: "REGISTER", v: 1, name: "PAN AM",
    region: "SEATTLE US", joshua: "period", world: 2, slot: "PANAM" }));
  assert.equal(typeof sb.placeCall(a, { seat: "HDL1" }), "object");
  const dead = { send: () => { throw new Error("WebSocket is not open"); },
                 close: () => {} };
  (sb as unknown as { exchanges: Map<string, { port: unknown }> })
    .exchanges.get(a)!.port = dead;
  assert.doesNotThrow(() => end!("trunk dropped"));
});
