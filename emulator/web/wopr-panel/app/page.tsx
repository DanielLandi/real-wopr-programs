"use client";
// The W.O.P.R. itself (film-baseline S11/S13): the cabinet in its computer
// room, its lamps stepping, and the readout in its tower window.
//
// An observe-only surface like the Big Board: it follows whatever GTW state the
// bridge relays. Idle, the machine runs its lamp patterns and the readout is
// dark. As a game runs the lamps quicken and fill, the readout lights and
// counts down to first impact, then the launch code resolves on it one
// character at a time (S13), and at NO-WIN it plays tic-tac-toe against itself
// (S14). With no live simulation, RUN DEMO plays a self-contained escalation.
//
// The drawing is in cabinet.ts (three.js); what the lamps and the readout show
// is derived in lamps.ts, lockin.ts, readout.ts and selfplay.ts, which have no
// DOM and are checked under `node --test`.

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { WoprLink, endpointFromQuery, type LinkEvent } from "@real-wopr/crt-kit";
import type { Cabinet, CabinetState } from "./cabinet";
import { FeedAssembler, type GtwFeed } from "./feed";
import { CODE_SLOTS, agitation, lockin } from "./lockin";
import { spoken } from "./readout";
import { boardAt, GAMES } from "./selfplay";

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

const TICK_MS = 300;

// Served from public/ under the app's base path (next.config.ts).
const FILES = {
  model: "/panel/wopr.glb",
  room: "/panel/room.glb",
  light: "/panel/wopr-light.webp",
};
const STILL_URL = "/panel/wopr-still.jpg";

// Demo escalation timeline, in ticks (300 ms each): DEFCON steps every 8 s,
// NO-WIN after 8 s at DEFCON 1, then two steps of the S14 lesson before the
// machine returns to idle. The lesson gets 16 s because it is the point of
// the scene, not a transition out of it.
const DEMO_STEP = Math.round(8000 / TICK_MS);

function demoFeed(t: number): GtwFeed | null {
  const phase = Math.floor(t / DEMO_STEP);
  if (phase >= 7) return null; // demo over — back to idle
  const defcon = Math.max(1, 5 - phase);
  const noWin = phase >= 5;
  const secondsLeft = Math.max(0, Math.round(((5 - phase) * DEMO_STEP - (t % DEMO_STEP)) * (TICK_MS / 1000)));
  return {
    type: "gtw_state",
    defcon,
    clock: "--:--",
    targets: noWin ? 0 : (5 - defcon) * 12,
    impact: noWin ? null : `${String(Math.floor(secondsLeft / 60)).padStart(2, "0")}:${String(secondsLeft % 60).padStart(2, "0")}`,
    status: noWin ? "NO-WIN" : "EXERCISE",
    scenario: "EXERCISE — SELF PLAY",
    missiles: [],
  };
}

/** What the machine shows for a feed message (null = nothing running). */
function cabinetState(feed: GtwFeed | null, tick: number, lessonTick: number): CabinetState {
  const lock = lockin(feed);
  const { density } = agitation(lock, tick);
  const base = { defcon: lock.defcon, aborted: lock.aborted, density };
  // The bridge relays a state before a game has started; that is still idle.
  if (!feed || feed.phase === "idle" || feed.phase === "selecting") {
    return { ...base, readout: { view: "idle" }, view: 0 };
  }
  if (lock.aborted) {
    const boards = GAMES.map((_, g) => boardAt(g, lessonTick));
    return { ...base, readout: { view: "lesson", boards }, view: 1 };
  }
  if (lock.locked > 0) {
    // The camera goes in on the readout once the whole code stands on it.
    const done = lock.locked >= CODE_SLOTS.length;
    return { ...base, readout: { view: "code", locked: lock.locked }, view: done ? 1 : 0.55 };
  }
  return { ...base, readout: { view: "time", impact: feed.impact }, view: 0.55 };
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
  const [live, setLive] = useState<GtwFeed | null>(null);
  const [roomFault, setRoomFault] = useState<string | null>(null);
  const [tick, setTick] = useState(0);
  const [demoStart, setDemoStart] = useState<number | null>(null);
  const [lessonStart, setLessonStart] = useState<number | null>(null);
  // The DOM-free accumulate-until-eom core (app/feed.ts): only a complete
  // message may reach parseFeed().
  const assembler = useRef<FeedAssembler | null>(null);
  if (assembler.current === null) assembler.current = new FeedAssembler();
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
    const parsed = assembler.current?.push(e.frame) ?? null;
    if (parsed) setLive(parsed);
  }, []);

  useEffect(() => {
    let link: WoprLink | null = null;
    let cancelled = false;
    (async () => {
      try {
        const room = roomCodeFromLocation();
        if (room.malformed !== undefined) {
          // Don't connect roomless when a room was asked for — surface the
          // bad code instead of an opaque 400 from the bridge.
          setRoomFault(room.malformed);
          return;
        }
        const apiBase = endpointFromQuery("api", process.env.NEXT_PUBLIC_API_URL) ?? "";
        const res = await fetch(`${apiBase}/api/session`, {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify({ surface: "wopr-panel", room_code: room.code }),
        });
        if (!res.ok || cancelled) return;
        const s = (await res.json()) as { session_id: string; token: string };
        // A drop between a feed message's first and last chunk strands a
        // fragment that would otherwise prefix the next connection's first
        // message — here that corrupts a JSON parseFeed() call, not just a
        // cosmetic prefix, so it must not survive a reconnect.
        assembler.current?.reset();
        link = new WoprLink({
          url: endpointFromQuery("link", process.env.NEXT_PUBLIC_COMMS_URL),
          surface: "wopr-panel",
          session: s.session_id,
          token: s.token,
        });
        const l = link;
        link.onEvent((e) => {
          if (e.type === "open") l.sendInput("OBSERVE GTW");
          onLinkEvent(e);
        });
        link.connect();
      } catch {
        /* no exchange reachable — the machine idles; the demo still works */
      }
    })();
    return () => {
      cancelled = true;
      link?.hangup();
    };
  }, [onLinkEvent]);

  // A live simulation always outranks the demo.
  const demo = !live && demoStart !== null ? demoFeed(tick - demoStart) : null;
  if (demoStart !== null && !live && demo === null) setDemoStart(null);
  const feed = live ?? demo;
  const { aborted } = lockin(feed);

  // The lesson starts from the moment the routine reached NO-WIN, not from
  // page load, so a visitor who arrives mid-crisis still sees it begin.
  useEffect(() => {
    setLessonStart((previous) => (aborted ? previous ?? tick : null));
  }, [aborted, tick]);

  const state = useMemo(
    () => cabinetState(feed, tick, tick - (lessonStart ?? tick)),
    [feed, tick, lessonStart],
  );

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
      {!live && demoStart === null && (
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
