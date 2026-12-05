// One end of a machine call that is a program.
//
// A machine answering a machine should not be a special code path: it mints an
// ordinary bridge session and dials an ordinary /link, so it gets the same
// ritual, the same pacing and the same program a visitor's call gets. The only
// thing that differs is who dialled.
//
// Three call sites: the callee tieline (an inbound machine call), the caller
// tieline (a call this host placed), and the hub's own seeded world-1 slots.
// Written once, because the copy nobody runs in a test is the one that rots.

import { WebSocket } from "ws";
import { encodeEnvelope, decodeEnvelope } from "./envelope.ts";
import { TRUNK_MAX_FRAME_BYTES } from "./trunk.ts";

/** How much the far end may say before this leg's own `/link` finishes
 *  dialling. Same size, and the same reason, as the hub's cap on the frames
 *  it holds for an unanswered ring (`SEAT_HELD_MAX_BYTES`, server.ts): this
 *  is a mutual-untrust boundary, and the per-frame cap plus the channel cap
 *  bound the COUNT of frames a peer can push, not the total bytes. The dial
 *  is same-host and quick, so nothing legitimate comes near four frames'
 *  worth — but "bounded in practice" is not bounded, and this buffer grows
 *  with no consumer until it is. */
const HELD_MAX_BYTES = TRUNK_MAX_FRAME_BYTES * 4;

export interface LocalLegOpts {
  bridgeUrl: string;
  commsUrl: string;
  surface: "trunk-call" | "trunk-caller";
  system?: string;
  /** The service-to-service token the bridge requires to mint a TRUNK
   *  surface (#74). Those two surfaces are pre-authenticated — a
   *  `trunk-caller` session is behind the front door the moment it connects
   *  — and unpaced (profile `off`), so the bridge will not mint one for a
   *  caller that cannot prove it is the relay. Visitor surfaces are
   *  untouched: they still mint with no header at all.
   *
   *  Defaults to `process.env.BRIDGE_INTERNAL_TOKEN`, mirroring
   *  `startServer`'s `opts.internalToken ?? process.env… ?? ""` — the hub
   *  passes the value it already resolved, the tieline passes its own
   *  option, and a host that merely exports the variable needs no wiring.
   *  Empty means the header is OMITTED rather than sent blank, so an
   *  unconfigured relay reads as "no header" and not as "wrong token". */
  internalToken?: string;
  /** Who called, as the program will be told: "world 1 slot PANAM" or
   *  "seat <handle>". The ONE way a program learns this, on every path —
   *  including the seeded-slot path, where no OPEN exists to carry a field. */
  origin?: string;
  /** Caller side: whom the call this leg is the machine end of was placed
   *  to, "seat <handle>". Told to the calling program first, as
   *  `CALLED seat <handle>`, so it knows WHICH of the calls it placed this
   *  one is: the handle is the key it placed the call with, and nothing a
   *  far end says can stand in for it (control frames from the far end are
   *  filtered on this side, `filterRitual`). */
  called?: string;
  /** Caller side. The answering end's handshake and control frames travel back
   *  over the trunk (that is how a visitor sees CARRIER DETECT), but a calling
   *  PROGRAM must not be handed them as input: no period program ever had to
   *  answer its own modem. Enforced on the INBOUND path (`deliver`), which is
   *  the direction that carries them; the outbound path is filtered too, where
   *  it keeps a program's own control traffic off the trunk.
   *
   *  Ritual, not conversation: `input` crosses freely (see `forProgram`). What
   *  the far end TYPES is the call. */
  filterRitual?: boolean;
  send: (data: string) => void;
  close: (reason?: string) => void;
}

export interface LocalLeg {
  deliver(data: string): void;
  close(reason?: string): void;
}

export async function openLocalLeg(opts: LocalLegOpts): Promise<LocalLeg | "refused"> {
  let minted: { session_id: string; token: string };
  const internalToken = opts.internalToken ?? process.env.BRIDGE_INTERNAL_TOKEN ?? "";
  try {
    const res = await fetch(`${opts.bridgeUrl}/api/session`, {
      method: "POST",
      headers: internalToken
        ? { "content-type": "application/json", "x-wopr-internal-token": internalToken }
        : { "content-type": "application/json" },
      body: JSON.stringify({ surface: opts.surface, system: opts.system ?? null }),
      signal: AbortSignal.timeout(8_000),
    });
    if (!res.ok) { opts.close("no session"); return "refused"; }
    minted = await res.json() as { session_id: string; token: string };
  } catch {
    opts.close("no session"); return "refused";
  }

  const url = `${opts.commsUrl}/link?surface=${encodeURIComponent(opts.surface)}` +
              `&session=${encodeURIComponent(minted.session_id)}` +
              `&token=${encodeURIComponent(minted.token)}`;
  const local = new WebSocket(url);
  const buffer: string[] = [];
  let bufferedBytes = 0;
  let open = false;

  /** Only what a program should read. Anything that will not decode into a
   *  kind we can classify is not handed to one either.
   *
   *  Three kinds pass, and the line between them and the two that do not is
   *  conversation vs. the modem. `output` and `prompt` are the far end
   *  talking; `input` is the far end's TYPING, which on a machine call is the
   *  person who answered the ring speaking into it. Dropping `input` was what
   *  made an answered callback one-way: the seat's every line reaches here
   *  (server.ts's seatWss -> seats.inboundOf -> Switchboard.clientFrame ->
   *  a FRAME on the trunk -> this leg's `deliver`) and was discarded a single
   *  hop from the program it was addressed to (#71).
   *
   *  `handshake` and `control` stay filtered, and they are the entire reason
   *  `filterRitual` exists: no period program ever had to answer its own
   *  modem, and forwarding line-state words would also let whoever is on the
   *  far end inject NO CARRIER / DIAL into a program's input stream. */
  const forProgram = (text: string): boolean => {
    try {
      const kind = decodeEnvelope(text).kind;
      return kind === "output" || kind === "prompt" || kind === "input";
    } catch {
      return false;
    }
  };

  const push = (data: string) => {
    // INBOUND is where the ritual actually is. The far end's `/link` runs the
    // dial FSM and its DIALING/RINGING/CARRIER DETECT frames travel back over
    // the trunk to here — that is how a visitor sees a modem connect, and it
    // is exactly what a calling PROGRAM must never be handed as input. Filter
    // on the way IN, not only on the way out.
    if (opts.filterRitual && !forProgram(data)) return;
    if (open) { local.send(data); return; }
    // Holding what the far end said while the dial completes is the point;
    // holding an unbounded stream of it is a hole. Hang the call up rather
    // than grow — the reason travels, so the far end learns why.
    bufferedBytes += Buffer.byteLength(data);
    if (bufferedBytes > HELD_MAX_BYTES) {
      buffer.length = 0;
      // The specific reason first: closing the socket fires `drop`, whose
      // own "local leg closed" would otherwise be the one the caller's
      // once-only close guard latches.
      opts.close("greeting exceeds hold capacity");
      try { local.close(); } catch { /* still connecting, or already gone */ }
      return;
    }
    buffer.push(data);
  };

  local.on("open", () => {
    open = true;
    bufferedBytes = 0;
    // The origin goes first, ahead of anything the far end already said. The
    // /link leg forwards a trunk surface's control envelopes straight
    // upstream (a visitor's it does not: server.ts), and buffers them if the
    // bridge socket is not up yet, so this cannot race.
    if (opts.origin !== undefined) {
      local.send(encodeEnvelope({
        v: 1, session: minted.session_id, seq: 0, kind: "control",
        link: opts.surface, payload: `ORIGIN ${opts.origin}`, eom: true,
      }));
    }
    if (opts.called !== undefined) {
      local.send(encodeEnvelope({
        v: 1, session: minted.session_id, seq: 0, kind: "control",
        link: opts.surface, payload: `CALLED ${opts.called}`, eom: true,
      }));
    }
    for (const d of buffer.splice(0)) local.send(d);
  });

  local.on("message", (data) => {
    const text = data.toString();
    // OUTBOUND. The caller's own surface is `trunk-caller` -> profile `off` ->
    // handshake "none", so this direction carries no ritual to drop; kept
    // because it stops a calling program's own control traffic crossing the
    // trunk. The guarantee the comment on `filterRitual` states lives in
    // `push` above.
    if (opts.filterRitual && !forProgram(text)) return;
    opts.send(text);
  });

  const drop = () => opts.close("local leg closed");
  local.on("close", drop);
  local.on("error", drop);

  return {
    deliver: push,
    close: () => { try { local.close(); } catch { /* already closed */ } },
  };
}
