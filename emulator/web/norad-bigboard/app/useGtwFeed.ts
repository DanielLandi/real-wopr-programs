// Session + observer-link plumbing shared by the board and the tracks
// monitor: mint a norad-bigboard session, OBSERVE GTW, parse GTW-FEED.
"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { WoprLink, endpointFromQuery, type LinkEvent } from "@real-wopr/crt-kit";
import { FeedAssembler, type GtwFeed, type RoomStage, type Scene } from "./feed";
import { wallUrl } from "./wall/report";

export const ROOM_ALPHABET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

/** After the exchange goes away, the first try to reach it again, and the
 *  longest wait between tries. */
const RETRY_FIRST_MS = 1000;
const RETRY_MAX_MS = 15000;

/** Parse `?room=` against the bridge's room-code shape (exactly 6 characters
 *  from ROOM_ALPHABET — see normalize_room_code in the bridge). A malformed
 *  code is reported on-page instead of being forwarded to POST /api/session
 *  as an opaque 400. Deliberate per-surface duplicate: surface apps stay
 *  self-contained and share only the wire contract. */
export function roomCodeFromLocation(): { code?: string; malformed?: string } {
  if (typeof window === "undefined") return {};
  const raw = new URLSearchParams(window.location.search).get("room");
  if (!raw) return {};
  const code = raw.trim().toUpperCase();
  const valid = code.length === 6 && [...code].every((ch) => ROOM_ALPHABET.includes(ch));
  return valid ? { code } : { malformed: code.slice(0, 24) };
}

export function useGtwFeed(
  onScene?: (scene: Scene) => void,
  onStage?: (stage: RoomStage) => void,
): {
  feed: GtwFeed | null;
  linkUp: boolean;
  roomFault: string | null;
  /** Where the wall says what DEFCON it shows (wall/report.ts): set once an
   *  exchange has given this page a session in a room; null otherwise. */
  reportTo: string | null;
} {
  const [feed, setFeed] = useState<GtwFeed | null>(null);
  // How the room is played is handed over as it lands too: the wall's
  // director keeps it, and nothing is drawn from it by React.
  const stageSink = useRef(onStage);
  stageSink.current = onStage;
  // A scene is an event, not a state: it is handed over the moment it lands.
  const sceneSink = useRef(onScene);
  sceneSink.current = onScene;
  const [linkUp, setLinkUp] = useState(false);
  const [roomFault, setRoomFault] = useState<string | null>(null);
  const [reportTo, setReportTo] = useState<string | null>(null);
  // The DOM-free accumulate-until-eom core (app/feed.ts): only a complete
  // message may reach parseFeed().
  const assembler = useRef<FeedAssembler | null>(null);
  if (assembler.current === null) assembler.current = new FeedAssembler();

  const onLinkEvent = useCallback((e: LinkEvent) => {
    if (e.type === "close") {
      setLinkUp(false);
      return;
    }
    if (e.type === "open") {
      setLinkUp(true);
      return;
    }
    if (e.type !== "frame") return;
    const parsed = assembler.current?.pushAny(e.frame) ?? null;
    if (parsed?.type === "scene") sceneSink.current?.(parsed);
    else if (parsed?.type === "room") stageSink.current?.(parsed);
    else if (parsed) setFeed(parsed);
  }, []);

  useEffect(() => {
    let link: WoprLink | null = null;
    let cancelled = false;
    let retry: ReturnType<typeof setTimeout> | null = null;
    // How long to wait before trying again; doubled each time, reset once a
    // link is up.
    let wait = RETRY_FIRST_MS;
    // The exchange went away (it restarted, or the line dropped): mint a new
    // session and connect again. The old session died with the bridge that
    // issued it, so the link cannot simply be reopened.
    const again = () => {
      if (cancelled || retry !== null) return;
      retry = setTimeout(() => {
        retry = null;
        void start();
      }, wait);
      wait = Math.min(wait * 2, RETRY_MAX_MS);
    };
    const start = async () => {
      const room = roomCodeFromLocation();
      if (room.malformed !== undefined) {
        // Don't connect roomless when a room was asked for — surface the
        // bad code instead of an opaque 400 from the bridge.
        setRoomFault(room.malformed);
        return;
      }
      const apiBase = endpointFromQuery("api", process.env.NEXT_PUBLIC_API_URL) ?? "";
      // No exchange to talk to is not an error here: the wall plays by
      // itself. Nothing answering at all (the exchange is down or
      // restarting) is worth trying again; an answer that is not a session
      // (a static copy of the page) is not.
      const res = await fetch(`${apiBase}/api/session`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ surface: "norad-bigboard", room_code: room.code }),
      }).catch(() => null);
      if (cancelled) return;
      if (!res) {
        again();
        return;
      }
      if (!res.ok) return;
      const s = (await res.json()) as { session_id: string; token: string };
      if (cancelled) return;
      if (room.code !== undefined) setReportTo(wallUrl(apiBase, room.code));
      // A drop between a feed message's first and last chunk strands a
      // fragment that would otherwise prefix the next connection's first
      // message — here that corrupts a JSON parseFeed() call, not just a
      // cosmetic prefix, so it must not survive a reconnect.
      assembler.current?.reset();
      const l = new WoprLink({
        url: endpointFromQuery("link", process.env.NEXT_PUBLIC_COMMS_URL),
        surface: "norad-bigboard",
        session: s.session_id,
        token: s.token,
      });
      link = l;
      l.onEvent((e) => {
        // Announce what this console watches once the socket is actually
        // open (internal-bus has no handshake frames to wait for); the
        // bridge then relays the active GTW simulation (T5).
        if (e.type === "open") {
          wait = RETRY_FIRST_MS;
          l.sendInput("OBSERVE GTW");
        }
        onLinkEvent(e);
        if (e.type === "close" && link === l) again();
      });
      l.connect();
    };
    void start();
    return () => {
      cancelled = true;
      if (retry !== null) clearTimeout(retry);
      link?.hangup();
    };
  }, [onLinkEvent]);

  return { feed, linkUp, roomFault, reportTo };
}
