"use client";
// /warroom: every station on one screen, all live, all following one war.
// The NORAD wall across the top; under it the control panel (how the room is
// played, and what to do next); then the operator's console, the W.O.P.R.
// with the line monitor beneath it, and David's home computer.
// Each pane is the surface's own page in an iframe, in the same ?room=, and
// each has an arrow that opens that surface alone in a new tab, so the room
// can be spread over several monitors. (Until this page, /warroom only
// redirected to the wall.)
//
// David's terminal and the operator's console MOVE when popped out: each holds
// its own call, and two copies of one would diverge at the first keystroke. So
// while the window lives, its pane here is a placeholder with BRING IT BACK
// (crt-kit popout.ts); the window closing, or being sent back, restores the
// pane, fresh. The wall and the W.O.P.R. only watch the room, so they open as
// copies and stay here too.

import { useCallback, useEffect, useRef, useState } from "react";
import { popoutName, watchPopouts, type LineState, type MovablePane, type PopoutWatch } from "@real-wopr/crt-kit";
import { ControlStrip } from "./ControlStrip";
import { LineMonitorStrip } from "./LineMonitorStrip";
import { PopOut } from "./PopOut";
import { panes, paneSrc, roomParams, ROOM_ALPHABET, type Pane, type RoomParams } from "./room";

const PANES = panes({
  wall: process.env.NEXT_PUBLIC_BIGBOARD_URL,
  operator: process.env.NEXT_PUBLIC_NORAD_URL,
  panel: process.env.NEXT_PUBLIC_PANEL_URL,
  home: process.env.NEXT_PUBLIC_HOME_URL,
});
const byId = (id: Pane["id"]) => PANES.find((p) => p.id === id)!;
/** The line monitor alone, under this page's own basePath. */
const LINES_ROUTE = "/warroom/lines/";
/** The control panel alone. */
const CONTROL_ROUTE = "/warroom/control/";

/** How long a war room opened onto an existing room waits to hear whether its
 *  terminals are out in windows of their own, before it starts them here. A
 *  window answers the roll call at once; this only keeps a reload of the war
 *  room from starting a second copy for the moment before it does. */
const ROLL_CALL_WAIT_MS = 300;

/** A station that moves: the name its window opens under, whether it is out
 *  there now, and the way to call it back. `ready` is false until the war room
 *  knows whether it is out. */
interface Moves {
  name: string;
  out: boolean;
  ready: boolean;
  bringBack: () => void;
}

function PaneView({
  pane,
  params,
  frame,
  moves,
}: {
  pane: Pane;
  params: RoomParams;
  frame?: React.Ref<HTMLIFrameElement>;
  moves?: Moves;
}) {
  const src = paneSrc(pane.base, params);
  const away = moves?.out === true;
  return (
    <section className={`pane pane-${pane.id}`}>
      <header className="pane-label">
        <span>{pane.title}</span>
        {away ? null : <PopOut href={src} what={pane.title} target={moves?.name} />}
      </header>
      {away ? (
        <div className="pane-away">
          <p>IN ITS OWN WINDOW</p>
          <button type="button" onClick={moves.bringBack}>
            BRING IT BACK
          </button>
        </div>
      ) : moves && !moves.ready ? (
        <div className="pane-away" />
      ) : (
        <iframe ref={frame} title={pane.title} src={src} allow="autoplay; fullscreen" />
      )}
    </section>
  );
}

export default function Page() {
  const [params, setParams] = useState<RoomParams | null>(null);
  // Whether this page made the room it is showing (the control panel then
  // starts it the way the visitor last chose to play).
  const [minted, setMinted] = useState(false);
  const home = useRef<HTMLIFrameElement | null>(null);
  // Which stations are out in windows of their own, and the call-back on
  // David's phone as his terminal reports it, from its pane or its window.
  const [out, setOut] = useState<Record<MovablePane, boolean>>({ home: false, operator: false });
  const [heard, setHeard] = useState(false);
  const [paneLine, setPaneLine] = useState<LineState>("idle");
  const [windowLine, setWindowLine] = useState<LineState>("idle");
  const watch = useRef<PopoutWatch | null>(null);

  // The room is settled before any pane mounts, so no station dials twice.
  useEffect(() => {
    const p = roomParams(window.location.search);
    if (p.room || p.malformedRoom) {
      setParams(p);
      return;
    }
    // Same origin unless the build or the query names an exchange, as the
    // surfaces themselves do; a query's exchange counts only on a trusted
    // host (roomParams), so a link cannot send the room elsewhere.
    const apiBase = p.api ?? process.env.NEXT_PUBLIC_API_URL ?? "";
    let cancelled = false;
    (async () => {
      let next = p;
      try {
        const res = await fetch(`${apiBase}/api/room`, { method: "POST" });
        if (res.ok) {
          const code = (await res.json()).room_code as string;
          const q = new URLSearchParams(window.location.search);
          q.set("room", code);
          history.replaceState(null, "", `${window.location.pathname}?${q}`);
          next = { ...p, room: code };
          if (!cancelled) setMinted(true);
        }
      } catch {
        // No room: the stations still follow the exchange's war, without one.
      }
      if (!cancelled) setParams(next);
    })();
    return () => {
      cancelled = true;
    };
  }, []);

  // Listen for the room's stations in windows of their own, once the room is
  // settled. A room this page has just made has none yet.
  useEffect(() => {
    if (params === null || params.malformedRoom !== undefined) return;
    const w = watchPopouts(params.room ?? null, (o, line) => {
      setOut(o);
      setWindowLine(line);
    });
    watch.current = w;
    const t = setTimeout(() => setHeard(true), minted || !w ? 0 : ROLL_CALL_WAIT_MS);
    return () => {
      clearTimeout(t);
      w?.stop();
      watch.current = null;
    };
  }, [params, minted]);

  // David's terminal in its pane says how its phone line stands.
  useEffect(() => {
    const onMessage = (e: MessageEvent) => {
      if (e.origin !== window.location.origin || e.source !== home.current?.contentWindow) return;
      const d = e.data as { type?: unknown; state?: unknown } | null;
      if (d?.type !== "wopr:line") return;
      if (d.state === "idle" || d.state === "ringing" || d.state === "call") setPaneLine(d.state);
    };
    window.addEventListener("message", onMessage);
    return () => window.removeEventListener("message", onMessage);
  }, []);
  // A pane that goes (popped out) takes its call with it.
  useEffect(() => {
    if (out.home) setPaneLine("idle");
  }, [out.home]);

  const line = out.home ? windowLine : paneLine;
  /** HANG UP and ANSWER reach David's terminal wherever it is. */
  const tellHome = useCallback(
    (what: "hangup" | "answer") => {
      if (out.home) watch.current?.ask("home", what);
      else home.current?.contentWindow?.postMessage({ type: `wopr:${what}` }, window.location.origin);
    },
    [out.home],
  );
  const moves = (pane: MovablePane): Moves => ({
    name: popoutName(pane, params?.room ?? null),
    out: out[pane],
    ready: heard,
    bringBack: () => watch.current?.ask(pane, "close"),
  });

  // The keyboard belongs to David's terminal: the operator's console takes
  // focus when it loads too, and whichever loaded last would otherwise win.
  useEffect(() => {
    const f = home.current;
    if (!f) return;
    const focus = () => f.contentWindow?.focus();
    f.addEventListener("load", focus);
    return () => f.removeEventListener("load", focus);
  }, [params, heard, out.home]);

  if (params === null) return <main className="room" aria-busy="true" />;
  if (params.malformedRoom !== undefined) {
    return (
      <main className="room room-fault">
        <p>
          INVALID ROOM CODE &quot;{params.malformedRoom}&quot; — ROOM CODES ARE 6 CHARACTERS FROM{" "}
          {ROOM_ALPHABET}. CORRECT THE ?room= PARAMETER AND RELOAD.
        </p>
      </main>
    );
  }

  return (
    <main className="room">
      <PaneView pane={byId("wall")} params={params} />
      <section className="pane pane-control">
        <ControlStrip
          room={params.room ?? null}
          api={params.api ?? process.env.NEXT_PUBLIC_API_URL ?? ""}
          fresh={minted}
          line={line}
          onHangUp={() => tellHome("hangup")}
          onAnswer={() => tellHome("answer")}
        />
        <PopOut href={paneSrc(CONTROL_ROUTE, params)} what="THE CONTROL PANEL" />
      </section>
      <PaneView pane={byId("operator")} params={params} moves={moves("operator")} />
      <div className="centre">
        <PaneView pane={byId("panel")} params={params} />
        <section className="pane pane-lines">
          <header className="pane-label">
            <span>LINES</span>
            <PopOut href={paneSrc(LINES_ROUTE, params)} what="THE LINE MONITOR" />
          </header>
          <LineMonitorStrip room={params.room ?? null} />
        </section>
      </div>
      <PaneView pane={byId("home")} params={params} frame={home} moves={moves("home")} />
    </main>
  );
}
