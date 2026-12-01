// Shared by the three observer surfaces (norad-terminal, norad-bigboard,
// wopr-panel) and the home terminal — see docs/surfaces.md.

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

/** War Room `?api=&link=` overrides, so a trunk-dialed station can point at a
 *  different exchange than the build's own env vars without the operator
 *  retyping anything. Accepted only as https:/wss: (no downgrade), with no
 *  credentials in the URL, on a trusted host (`trustedOverrideHost`). */
export function endpointFromQuery(param: "api" | "link", fallback: string | undefined): string | undefined {
  if (typeof window === "undefined") return fallback;
  const v = new URLSearchParams(window.location.search).get(param);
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
