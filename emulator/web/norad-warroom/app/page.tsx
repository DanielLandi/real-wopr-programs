"use client";
// /warroom: every station on one screen, all live, all following one war.
// The NORAD wall across the top; under it the control panel (how the room is
// played, and what to do next); then the operator's console, the W.O.P.R.
// with the line monitor beneath it, and David's home computer.
// Each pane is the surface's own page in an iframe, in the same ?room=, and
// each has an arrow that opens that surface alone in a new tab, so the room
// can be spread over several monitors. (Until this page, /warroom only
// redirected to the wall.)

import { useEffect, useRef, useState } from "react";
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

function PaneView({
  pane,
  params,
  frame,
}: {
  pane: Pane;
  params: RoomParams;
  frame?: React.Ref<HTMLIFrameElement>;
}) {
  const src = paneSrc(pane.base, params);
  return (
    <section className={`pane pane-${pane.id}`}>
      <header className="pane-label">
        <span>{pane.title}</span>
        <PopOut href={src} what={pane.title} />
      </header>
      <iframe ref={frame} title={pane.title} src={src} allow="autoplay; fullscreen" />
    </section>
  );
}

export default function Page() {
  const [params, setParams] = useState<RoomParams | null>(null);
  // Whether this page made the room it is showing (the control panel then
  // starts it the way the visitor last chose to play).
  const [minted, setMinted] = useState(false);
  const home = useRef<HTMLIFrameElement | null>(null);

  // The room is settled before any pane mounts, so no station dials twice.
  useEffect(() => {
    const p = roomParams(window.location.search);
    if (p.room || p.malformedRoom) {
      setParams(p);
      return;
    }
    // Same origin unless the build or the query names an exchange, as the
    // surfaces themselves do.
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

  // The keyboard belongs to David's terminal: the operator's console takes
  // focus when it loads too, and whichever loaded last would otherwise win.
  useEffect(() => {
    const f = home.current;
    if (!f) return;
    const focus = () => f.contentWindow?.focus();
    f.addEventListener("load", focus);
    return () => f.removeEventListener("load", focus);
  }, [params]);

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
          onHangUp={() => home.current?.contentWindow?.postMessage({ type: "wopr:hangup" }, window.location.origin)}
        />
        <PopOut href={paneSrc(CONTROL_ROUTE, params)} what="THE CONTROL PANEL" />
      </section>
      <PaneView pane={byId("operator")} params={params} />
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
      <PaneView pane={byId("home")} params={params} frame={home} />
    </main>
  );
}
