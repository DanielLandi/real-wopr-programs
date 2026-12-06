// Watching a room, as the cabinet page does (page.tsx there): open a session
// in the room the address names, ask to observe the game, and say what the
// machine is doing each time the exchange says something new. Nothing here is
// needed for the page to be complete: with no room, or no exchange, it is
// never called or quietly gives up.
//
// Browser only.

import { WoprLink, endpointFromQuery } from "@real-wopr/crt-kit";
import { FeedAssembler, type GtwFeed, type MachineStatus } from "../feed";
import { workingFor, type Working } from "./working";

const ROOM_ALPHABET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
const RETRY_FIRST_MS = 1000;
const RETRY_MAX_MS = 15000;

function roomCode(): string | null {
  const raw = new URLSearchParams(window.location.search).get("room");
  if (!raw) return null;
  const code = raw.trim().toUpperCase();
  return code.length === 6 && [...code].every((ch) => ROOM_ALPHABET.includes(ch)) ? code : null;
}

/** Tell `say` what the machine is doing for as long as the page stands.
 *  Returns how to stop. */
export function watchRoom(say: (w: Working) => void): () => void {
  const room = roomCode();
  if (!room) return () => {};
  const assembler = new FeedAssembler();
  let status: MachineStatus | null = null;
  let feed: GtwFeed | null = null;
  let link: WoprLink | null = null;
  let cancelled = false;
  let retry: ReturnType<typeof setTimeout> | null = null;
  let wait = RETRY_FIRST_MS;
  let tick = 0;
  // the lamps' density breathes with the page's own clock, as on the cabinet page
  const beat = setInterval(() => {
    tick++;
    if (feed) say(workingFor(status, feed, tick));
  }, 100);

  const again = () => {
    if (cancelled || retry !== null) return;
    retry = setTimeout(() => {
      retry = null;
      void start();
    }, wait);
    wait = Math.min(wait * 2, RETRY_MAX_MS);
  };
  const start = async () => {
    const apiBase = endpointFromQuery("api", process.env.NEXT_PUBLIC_API_URL) ?? "";
    const res = await fetch(`${apiBase}/api/session`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ surface: "wopr-panel", room_code: room }),
    }).catch(() => null);
    if (cancelled) return;
    if (!res) return again();
    if (!res.ok) return;
    const s = (await res.json().catch(() => null)) as { session_id: string; token: string } | null;
    if (cancelled || !s) return;
    assembler.reset();
    const l = new WoprLink({
      url: endpointFromQuery("link", process.env.NEXT_PUBLIC_COMMS_URL),
      surface: "wopr-panel",
      session: s.session_id,
      token: s.token,
    });
    link = l;
    l.onEvent((e) => {
      if (e.type === "open") {
        wait = RETRY_FIRST_MS;
        l.sendInput("OBSERVE GTW");
      }
      if (e.type === "frame") {
        const parsed = assembler.pushAny(e.frame);
        if (parsed?.type === "status") status = parsed;
        else if (parsed?.type === "gtw_state") feed = parsed;
        if (parsed) say(workingFor(status, feed, tick));
      }
      if (e.type === "close" && link === l) again();
    });
    l.connect();
  };
  void start();
  return () => {
    cancelled = true;
    clearInterval(beat);
    if (retry !== null) clearTimeout(retry);
    link?.hangup();
  };
}
