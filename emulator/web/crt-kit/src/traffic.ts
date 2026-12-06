// What a line carries, told to the other pages of this site in the browser.
//
// Every WoprLink reports here as it opens, closes, sends a frame and receives
// one. The reports go out on a BroadcastChannel, so any page of the same origin
// can listen: the war room's line monitor (norad-warroom) does, and lights its
// lamps from them. A report is made only when a frame really crosses the
// socket, so a lamp that lights is a character that moved. Nothing here is
// sent to the exchange, and a page nobody listens to costs one postMessage
// per frame.
//
// Not the wire contract: the relay never sees these. A page with no
// BroadcastChannel (or outside a browser) reports nothing.

export const TRAFFIC_CHANNEL = "wopr-traffic";

export type TrafficEvent = "open" | "close" | "rx" | "tx";

/** What a monitor posts when it starts listening: every page answers with an
 *  `open` report for each line it holds, so a monitor opened after the lines
 *  still knows which have carrier. */
export const ROLL_CALL = { v: 1, ask: "lines" } as const;

export interface TrafficReport {
  v: 1;
  /** One id per WoprLink, so two pages on one surface are two lines. */
  line: string;
  /** The surface the link was opened for (home-terminal, norad-bigboard…). */
  surface: string;
  /** The page's `?room=`, upper-cased, or null when it has none. */
  room: string | null;
  event: TrafficEvent;
  /** The frame's kind, for rx/tx. */
  kind?: string;
  /** Characters of payload the frame carried, for rx/tx. */
  chars?: number;
  /** The link profile the relay named on the frame (`dialup-220`…), for rx. */
  profile?: string;
}

/** The room a page is in, as the surfaces read it: `?room=`, upper-cased. */
export function roomOf(search: string): string | null {
  const raw = new URLSearchParams(search).get("room");
  const code = raw?.trim().toUpperCase();
  return code ? code : null;
}

let channel: BroadcastChannel | null | undefined;

function shared(): BroadcastChannel | null {
  if (channel === undefined) {
    channel = typeof BroadcastChannel === "function" ? new BroadcastChannel(TRAFFIC_CHANNEL) : null;
    if (channel) {
      const ch = channel;
      // Under Node (the tests) a channel with a listener holds the process
      // open, and nothing ever closes this one: it lives as long as the page.
      // A browser has no unref and needs none.
      (ch as { unref?: () => void }).unref?.();
      ch.onmessage = (ev: MessageEvent) => {
        const m = ev.data as { v?: number; ask?: string } | null;
        if (m?.v !== 1 || m.ask !== ROLL_CALL.ask) return;
        for (const r of holding.values()) {
          try {
            ch.postMessage(r);
          } catch {
            /* the next frame says it instead */
          }
        }
      };
    }
  }
  return channel;
}

let lines = 0;

/** Reports of the lines this page holds open, to close if the page goes. */
const holding = new Map<string, TrafficReport>();
let watchingPagehide = false;

/** A tab closed with its line up never runs the socket's onclose, and a
 *  monitor in another tab would keep that line's carrier lit for good. */
function closeOnPagehide(): void {
  if (watchingPagehide || typeof addEventListener !== "function") return;
  watchingPagehide = true;
  addEventListener("pagehide", () => {
    const ch = shared();
    for (const r of holding.values()) {
      try {
        ch?.postMessage({ ...r, event: "close" });
      } catch {
        /* the page is going either way */
      }
    }
    holding.clear();
  });
}

/** A reporter for one link: call it with each event the link sees. */
export function trafficReporter(surface: string): (
  event: TrafficEvent,
  frame?: { kind: string; payload: string; link?: string },
) => void {
  const line = `${surface}:${globalThis.crypto?.randomUUID?.() ?? `${Date.now().toString(36)}.${lines}`}`;
  lines++;
  const room = typeof location === "undefined" ? null : roomOf(location.search);
  return (event, frame) => {
    const ch = shared();
    if (!ch) return;
    const report: TrafficReport = { v: 1, line, surface, room, event };
    if (event === "open") {
      holding.set(line, report);
      closeOnPagehide();
    } else if (event === "close") {
      holding.delete(line);
    }
    if (frame) {
      report.kind = frame.kind;
      report.chars = frame.payload.length;
      if (event === "rx" && frame.link) report.profile = frame.link;
    }
    try {
      ch.postMessage(report);
    } catch {
      /* a closed channel loses a lamp, never the line */
    }
  };
}
