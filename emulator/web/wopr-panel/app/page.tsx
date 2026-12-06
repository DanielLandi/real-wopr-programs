"use client";
// The W.O.P.R. itself (film-baseline S11/S13): the cabinet in its computer
// room, its lamps stepping, and the readout in its tower window.
//
// An observe-only surface like the Big Board: it follows whatever the bridge
// relays about the room. Idle, the machine runs its lamp patterns and the
// readout is dark. As a game runs the lamps quicken and fill, the readout
// lights and counts down to first impact, then the launch code resolves on it
// one character at a time (S13). When the game is over the machine follows
// the ending the player's terminal plays (S14): tic-tac-toe against itself,
// every strategy ending WINNER: NONE, the dark, and what it learned. With
// nothing live, RUN DEMO plays the whole of it with no backend.
//
// The drawing is in cabinet.ts (three.js). What is going on in the room is
// decided in ending.ts, and what the machine shows for it in machine.ts,
// lamps.ts, lockin.ts and readout.ts; none of those has a DOM, and all are
// checked under `node --test`.

import { useCallback, useEffect, useRef, useState } from "react";
import { WoprLink, endpointFromQuery, type LinkEvent } from "@real-wopr/crt-kit";
import type { Cabinet } from "./cabinet";
import { Director, endingAt, ownEnding, type Show } from "./ending";
import { FeedAssembler, type GtwFeed } from "./feed";
import { machineState, watching } from "./machine";
import { spoken } from "./readout";

const ROOM_ALPHABET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

/** Parse `?room=` against the bridge's room-code shape (exactly 6 characters
 *  from ROOM_ALPHABET — see normalize_room_code in the bridge). A malformed
 *  code is reported on-page instead of being forwarded to POST /api/session
 *  as an opaque 400. Deliberate per-surface duplicate: surface apps stay
 *  self-contained and share only the wire contract. */
function roomCodeFromLocation(): { code?: string; malformed?: string } {
  if (typeof window === "undefined") return {};
  const raw = new URLSearchParams(window.location.search).get("room");
  if (!raw) return {};
  const code = raw.trim().toUpperCase();
  const valid = code.length === 6 && [...code].every((ch) => ROOM_ALPHABET.includes(ch));
  return valid ? { code } : { malformed: code.slice(0, 24) };
}

/** After the exchange goes away, the first try to reach it again, and the
 *  longest wait between tries. */
const RETRY_FIRST_MS = 1000;
const RETRY_MAX_MS = 15000;

// How often the page asks what the machine should show. The ending's boards
// come many a second.
const TICK_MS = 100;

// Served from public/ under the app's base path (next.config.ts).
const FILES = {
  model: "/panel/wopr.glb",
  room: "/panel/room.glb",
  light: "/panel/wopr-light.webp",
};
const STILL_URL = "/panel/wopr-still.jpg";

// The demo: a war in the exchange's own feed shape, then the ending the
// machine plays by itself. DEFCON steps down every six seconds while the
// countdown runs to first impact, and the code is found as the war goes, nine
// characters by its end; at DEFCON 1 the code comes up and has fourteen
// seconds to resolve and be read; then the war is over, the last character
// falls, and the machine is seen whole for a few seconds before the ending.
const DEMO_STEP = 6;
const DEMO_WAR = 4 * DEMO_STEP + 14;
const DEMO_HELD = 6;
const DEMO_ENDING = ownEnding();

function demoFeed(s: number): GtwFeed {
  const defcon = Math.max(1, 5 - Math.floor(s / DEMO_STEP));
  const left = Math.max(0, Math.ceil(4 * DEMO_STEP - s));
  return {
    type: "gtw_state",
    phase: "running",
    defcon,
    clock: "--:--",
    targets: defcon === 1 ? Math.floor(s - 4 * DEMO_STEP) * 3 : 0,
    impact: defcon === 1 ? null : `${String(Math.floor(left / 60)).padStart(2, "0")}:${String(left % 60).padStart(2, "0")}`,
    status: "PLAYING",
    scenario: "EXERCISE",
    code: Math.min(9, Math.floor((s / DEMO_WAR) * 10)),
    missiles: [],
  };
}

/** What the demo shows `s` seconds in (null: it is over). */
function demoShow(s: number): Show | null {
  if (s < DEMO_WAR) return { mode: "war", feed: demoFeed(s), age: 0 };
  if (s < DEMO_WAR + DEMO_HELD) {
    return { mode: "held", feed: { ...demoFeed(DEMO_WAR), phase: "no-win", status: "NO-WIN", impact: null } };
  }
  const ending = endingAt(DEMO_ENDING, s - DEMO_WAR - DEMO_HELD);
  return ending ? { mode: "ending", ending } : null;
}

// The only words on the page that are not on the machine.
const noteStyle = {
  position: "absolute",
  margin: 0,
  background: "transparent",
  border: "none",
  color: "rgba(200, 204, 200, 0.55)",
  font: "12px/1.4 ui-monospace, Menlo, Consolas, monospace",
  letterSpacing: "0.18em",
  padding: "0.4em 0.2em",
} as const;

export default function WoprPanel() {
  // The last feed message and when it arrived (seconds, performance clock).
  const [live, setLive] = useState<{ feed: GtwFeed; at: number } | null>(null);
  const [roomFault, setRoomFault] = useState<string | null>(null);
  const [tick, setTick] = useState(0);
  const [demoStart, setDemoStart] = useState<number | null>(null);
  // The DOM-free accumulate-until-eom core (app/feed.ts): only a complete
  // message may reach the parsers.
  const assembler = useRef<FeedAssembler | null>(null);
  if (assembler.current === null) assembler.current = new FeedAssembler();
  const director = useRef<Director | null>(null);
  if (director.current === null) director.current = new Director();
  const mounted = useRef(0);

  // Ticks are derived from elapsed time, not counted interval fires, so the
  // page keeps true pace even when the browser throttles background tabs.
  useEffect(() => {
    mounted.current = performance.now();
    const t = setInterval(
      () => setTick(Math.floor((performance.now() - mounted.current) / TICK_MS)),
      TICK_MS,
    );
    return () => clearInterval(t);
  }, []);

  const onLinkEvent = useCallback((e: LinkEvent) => {
    if (e.type !== "frame") return;
    const parsed = assembler.current?.pushAny(e.frame) ?? null;
    const now = performance.now() / 1000;
    // A scene is an event, not a state: the director takes it as it lands.
    if (parsed?.type === "scene") director.current?.scene(parsed, now);
    else if (parsed?.type === "room") director.current?.played(parsed);
    else if (parsed) setLive({ feed: parsed, at: now });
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
      // No exchange to talk to is not an error here: the machine idles and
      // the demo still works. Nothing answering at all (the exchange is down
      // or restarting) is worth trying again; an answer that is not a session
      // (a static copy of the page) is not.
      const res = await fetch(`${apiBase}/api/session`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ surface: "wopr-panel", room_code: room.code }),
      }).catch(() => null);
      if (cancelled) return;
      if (!res) {
        again();
        return;
      }
      if (!res.ok) return;
      const s = (await res.json().catch(() => null)) as { session_id: string; token: string } | null;
      if (cancelled || !s) return;
      // A drop between a feed message's first and last chunk strands a
      // fragment that would otherwise prefix the next connection's first
      // message — here that corrupts a JSON parse, not just a cosmetic
      // prefix, so it must not survive a reconnect.
      assembler.current?.reset();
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

  // What is going on in the room, asked again at every tick; anything live
  // outranks the demo.
  const now = mounted.current / 1000 + (tick * TICK_MS) / 1000;
  const room: Show = director.current.show(now, live?.feed ?? null, live ? now - live.at : 0);
  const busy = watching(room);
  const demo = !busy && demoStart !== null ? demoShow(((tick - demoStart) * TICK_MS) / 1000) : null;
  if (demoStart !== null && (busy || demo === null)) setDemoStart(null);
  const show = busy ? room : demo ?? room;

  const state = machineState(show, tick);

  // The scene is drawn outside React: mount it once, then hand it each state.
  const canvas = useRef<HTMLCanvasElement | null>(null);
  const cabinet = useRef<Cabinet | null>(null);
  const [drawn, setDrawn] = useState(false);
  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const { mountCabinet } = await import("./cabinet");
        if (cancelled || !canvas.current) return;
        const made = await mountCabinet(canvas.current, FILES);
        if (cancelled) {
          made.dispose();
          return;
        }
        cabinet.current = made;
        setDrawn(true);
      } catch {
        /* no WebGL, or the model did not load: the still stays */
      }
    })();
    return () => {
      cancelled = true;
      cabinet.current?.dispose();
      cabinet.current = null;
    };
  }, []);
  useEffect(() => {
    cabinet.current?.set(state);
  }, [state, drawn]);

  const says = spoken(
    state.readout.view === "code" ? { ...state.readout, epoch: 0 } : state.readout,
  );

  return (
    <main style={{ position: "fixed", inset: 0, background: "#030404", overflow: "hidden" }}>
      {/* The still shows while the model loads, and stays where WebGL is missing. */}
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img
        src={STILL_URL}
        alt=""
        style={{ position: "absolute", inset: 0, width: "100%", height: "100%", objectFit: "cover" }}
      />
      <canvas
        ref={canvas}
        role="img"
        aria-label={`The W.O.P.R. in its computer room, lamps blinking.${says ? ` Its readout says: ${says}` : ""}`}
        style={{
          position: "absolute",
          inset: 0,
          width: "100%",
          height: "100%",
          display: "block",
          touchAction: "none",
          cursor: "grab",
          opacity: drawn ? 1 : 0,
          transition: "opacity 0.8s ease",
        }}
      />
      {roomFault !== null && (
        <p style={{ ...noteStyle, top: "1em", left: "1em", right: "1em", color: "#ffb000" }}>
          INVALID ROOM CODE &quot;{roomFault}&quot; — ROOM CODES ARE 6 CHARACTERS FROM {ROOM_ALPHABET}.
          CORRECT THE ?room= PARAMETER AND RELOAD.
        </p>
      )}
      {!busy && demoStart === null && (
        <button
          style={{ ...noteStyle, bottom: "1.2em", left: "1.2em", cursor: "pointer" }}
          onClick={() => setDemoStart(tick)}
        >
          RUN DEMO
        </button>
      )}
    </main>
  );
}
