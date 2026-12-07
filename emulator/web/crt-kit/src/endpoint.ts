// Shared by the three observer surfaces (norad-terminal, norad-bigboard,
// wopr-panel), the home terminal and the war room — see docs/surfaces.md.

/** Hosts a `?api=` / `?link=` override may name: the project's own domain and
 *  its subdomains, plus the loopback names a local stack runs on. Anything
 *  else falls back to the build's own endpoint. */
export function trustedOverrideHost(hostname: string): boolean {
  const h = hostname.toLowerCase().replace(/\.$/, "");
  return (
    h === "realwopr.ai" ||
    h.endsWith(".realwopr.ai") ||
    h === "localhost" ||
    h === "127.0.0.1"
  );
}

/** An `?api=` / `?link=` value as given, when it may override the build's own
 *  endpoint: https:/wss: only (no downgrade), with no credentials in the URL,
 *  on a trusted host (`trustedOverrideHost`). Anything else is the fallback. */
export function trustedOverride(v: string | null | undefined, fallback: string | undefined): string | undefined {
  if (!v) return fallback;
  let u: URL;
  try {
    u = new URL(v);
  } catch {
    return fallback;
  }
  if (u.protocol !== "https:" && u.protocol !== "wss:") return fallback;
  if (u.username || u.password) return fallback;
  return trustedOverrideHost(u.hostname) ? v : fallback;
}

/** War Room `?api=&link=` overrides, so a trunk-dialed station can point at a
 *  different exchange than the build's own env vars without the operator
 *  retyping anything. Gated by `trustedOverride`. */
export function endpointFromQuery(param: "api" | "link", fallback: string | undefined): string | undefined {
  if (typeof window === "undefined") return fallback;
  return trustedOverride(new URLSearchParams(window.location.search).get(param), fallback);
}

/** The origin a comms-layer WebSocket URL resolves to, defaulting the way
 *  WoprLink and WoprSeat do (the page's own host; wss: under https:). */
function socketOrigin(url: string | undefined, path: string): string | undefined {
  try {
    if (url) return new URL(url).origin;
    if (typeof location === "undefined") return undefined;
    return new URL(`${location.protocol === "https:" ? "wss" : "ws"}://${location.host}${path}`).origin;
  } catch {
    return undefined;
  }
}

/** The seat token to present on a /link dial, or undefined. The token is the
 *  hub's credential for this terminal, so it goes only to the comms layer that
 *  issued it (the origin of the /seat socket). A call to an exchange on any
 *  other origin is placed without it: that exchange could not use it anyway —
 *  its own seat registry never issued it. */
export function seatTokenFor(
  linkUrl: string | undefined,
  seatUrl: string | undefined,
  token: string | undefined,
): string | undefined {
  if (!token) return undefined;
  const issuer = socketOrigin(seatUrl, "/seat");
  const callee = socketOrigin(linkUrl, "/link");
  return issuer !== undefined && issuer === callee ? token : undefined;
}

/** The exchange an API base names: its origin and path, trailing slashes
 *  folded. The path matters: the hub relays every trunk exchange under its own
 *  origin, at `/x/<CODE>`, so two exchanges can share an origin. An unset or
 *  empty base is the page's own host, as the surfaces' same-origin fetches
 *  are. Only http(s), with no credentials in it. */
function exchangeOf(api: string | undefined): string | undefined {
  try {
    let u: URL;
    if (api) u = new URL(api);
    else if (typeof location === "undefined") return undefined;
    else u = new URL(`${location.protocol}//${location.host}`);
    if (u.protocol !== "https:" && u.protocol !== "http:") return undefined;
    if (u.username || u.password) return undefined;
    return u.origin + u.pathname.replace(/\/+$/, "");
  } catch {
    return undefined;
  }
}

/** The room code to send with a session request to `apiUrl`, or undefined.
 *  A room lives on the exchange that holds it (`roomApiUrl`: the API the page
 *  was opened against), and the code is what lets anyone join it, so it goes
 *  only there. A session minted on any other exchange, including one the hub
 *  relays at `/x/<CODE>` (the relay forwards the request body to that
 *  exchange as it is), is placed without it: a solo session there. */
export function roomCodeFor(
  apiUrl: string | undefined,
  roomApiUrl: string | undefined,
  code: string | undefined,
): string | undefined {
  if (!code) return undefined;
  const callee = exchangeOf(apiUrl);
  return callee !== undefined && callee === exchangeOf(roomApiUrl) ? code : undefined;
}
