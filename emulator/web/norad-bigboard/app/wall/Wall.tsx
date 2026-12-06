"use client";
// The NORAD wall: twelve framed screens, the strip of readouts between the
// rows and a DEFCON sign at each end, laid out once and scaled to the
// viewport as one picture. It plays the film's arc by itself and follows a
// live game when the room has one (show.ts decides which). A room played as
// the real world keeps it quiet until David's terminal starts a war, and
// brings on the last act only when the room asks for it.
//
// Three query parameters exist for looking at a moment next to a film
// frame: `?t=<seconds>` holds the loop at that second, `?from=<seconds>`
// starts it there and lets it run, `?screen=<0-11>` opens a screen large.
//
// The room in front of the wall is a photograph when the build has one
// (public/plates/room.webp, see next.config.ts) and is drawn in code when it
// has not, or when the file does not load. `?plate=<name>` shows
// plates/<name>.webp instead, to compare candidates; `?plate=none` shows the
// drawn room.
//
// A tab on the seam between the wall and the room puts the consoles away and
// brings them back. It shows while the pointer moves and fades after a few
// seconds, so it is not on the picture while the wall plays. The choice is
// kept in localStorage; `?consoles=off|on` overrides it.
//
// The DEFCON it shows is told to the exchange (report.ts), so the operator's
// console in the same room shows the same one.

import { useEffect, useRef, useState, type CSSProperties } from "react";
import { ROOM_ALPHABET, useGtwFeed } from "../useGtwFeed";
import { CONSOLES_KEY, consolesShown, consolesValue, wallBox } from "./consoles";
import { drawRoom, drawRoomPlate, drawScreen, drawSide, drawStrip } from "./draw";
import { SCREEN_RECTS, SIDES, STRIP, WALL_H, WALL_W, percent } from "./geometry";
import { DefconReport } from "./report";
import { Director, demoShow, programs, type Prog } from "./show";

type Ctx = CanvasRenderingContext2D;

/** The plate the build found in public/plates/, by name; empty when none. */
const BUILT_PLATE = process.env.NEXT_PUBLIC_ROOM_PLATE ?? "";

/** Size a canvas to its box in device pixels; null while it has no box. */
function fit(canvas: HTMLCanvasElement | null): { ctx: Ctx; w: number; h: number } | null {
  if (!canvas) return null;
  const dpr = Math.min(window.devicePixelRatio || 1, 3);
  const w = Math.round(canvas.clientWidth * dpr);
  const h = Math.round(canvas.clientHeight * dpr);
  if (w < 2 || h < 2) return null;
  if (canvas.width !== w || canvas.height !== h) {
    canvas.width = w;
    canvas.height = h;
  }
  const ctx = canvas.getContext("2d");
  return ctx ? { ctx, w, h } : null;
}

export default function Wall() {
  // The director outlives renders: it holds the only state the wall has.
  const director = useRef<Director | null>(null);
  const { feed, roomFault, reportTo } = useGtwFeed(
    (scene) => director.current?.scene(scene, performance.now() / 1000),
    (stage) => director.current?.played(stage, performance.now() / 1000),
  );
  const reportUrl = useRef<string | null>(null);
  reportUrl.current = reportTo;
  const live = useRef<{ feed: typeof feed; at: number }>({ feed: null, at: 0 });
  const screens = useRef<(HTMLCanvasElement | null)[]>([]);
  const strip = useRef<HTMLCanvasElement | null>(null);
  const left = useRef<HTMLCanvasElement | null>(null);
  const right = useRef<HTMLCanvasElement | null>(null);
  const large = useRef<HTMLCanvasElement | null>(null);
  const floor = useRef<HTMLCanvasElement | null>(null);
  const [focus, setFocus] = useState<number | null>(null);
  const focusRef = useRef<number | null>(null);
  focusRef.current = focus;
  const [consoles, setConsoles] = useState(true);
  const [awake, setAwake] = useState(false);
  const [view, setView] = useState({ w: 0, h: 0 });

  // The consoles: the URL first, then the visitor's last choice.
  useEffect(() => {
    let stored: string | null = null;
    try {
      stored = window.localStorage.getItem(CONSOLES_KEY);
    } catch {
      // Storage refused (private window): the consoles show.
    }
    setConsoles(consolesShown(new URLSearchParams(window.location.search).get("consoles"), stored));
  }, []);

  const toggleConsoles = () => {
    const next = !consoles;
    setConsoles(next);
    try {
      window.localStorage.setItem(CONSOLES_KEY, consolesValue(next));
    } catch {
      // Not kept; still toggled for this visit.
    }
  };

  // The window's size, for laying out the wall without its consoles.
  useEffect(() => {
    const measure = () => setView({ w: window.innerWidth, h: window.innerHeight });
    measure();
    window.addEventListener("resize", measure);
    return () => window.removeEventListener("resize", measure);
  }, []);

  // The tab wakes when the pointer moves or the screen is touched, and
  // sleeps after three still seconds.
  useEffect(() => {
    let timer = 0;
    const wake = () => {
      setAwake(true);
      window.clearTimeout(timer);
      timer = window.setTimeout(() => setAwake(false), 3000);
    };
    window.addEventListener("pointermove", wake);
    window.addEventListener("pointerdown", wake);
    return () => {
      window.removeEventListener("pointermove", wake);
      window.removeEventListener("pointerdown", wake);
      window.clearTimeout(timer);
    };
  }, []);

  useEffect(() => {
    live.current = { feed, at: performance.now() / 1000 };
  }, [feed]);

  useEffect(() => {
    const query = new URLSearchParams(window.location.search);
    const held = query.has("t") ? Number(query.get("t")) : null;
    const open = Number(query.get("screen") ?? NaN);
    if (Number.isInteger(open) && open >= 0 && open < SCREEN_RECTS.length) setFocus(open);

    // The room: "drawn" until a plate is wanted, then dark while it loads,
    // so the drawn consoles never flash up before the photograph.
    const asked = query.get("plate");
    const plateName = asked !== null && /^[a-z0-9-]{1,40}$/.test(asked) ? asked : BUILT_PLATE;
    let plate: HTMLImageElement | "loading" | null = null;
    if (plateName !== "" && plateName !== "none") {
      const image = new Image();
      plate = "loading";
      image.onload = () => (plate = image);
      image.onerror = () => (plate = null);
      image.src = new URL(`plates/${plateName}.webp`, window.location.href).href;
    }

    const calm = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    const from = Number(query.get("from") ?? 0);
    const d = new Director(Number.isFinite(from) ? from : 0);
    director.current = d;
    // What each canvas last drew, so a screen that has not changed (most of
    // them, most of the time) costs nothing.
    const drawn = new Map<HTMLCanvasElement, string>();
    const paint = (canvas: HTMLCanvasElement | null, key: string, draw: (c: Ctx, w: number, h: number) => void) => {
      const target = fit(canvas);
      if (!canvas || !target) return;
      const signature = `${target.w}x${target.h}|${key}`;
      if (drawn.get(canvas) === signature) return;
      drawn.set(canvas, signature);
      draw(target.ctx, target.w, target.h);
    };
    const screen = (canvas: HTMLCanvasElement | null, prog: Prog) =>
      paint(canvas, JSON.stringify(prog), (c, w, h) => drawScreen(c, w, h, prog));

    // Said from the frame loop, not a timer: a tab that stops drawing stops
    // saying it, and the console goes back to what the exchange knows.
    const report = new DefconReport();
    const say = (defcon: number, now: number) => {
      const url = reportUrl.current;
      const level = url === null ? null : report.due(defcon, now);
      if (url === null || level === null) return;
      void fetch(url, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ defcon: level }),
      }).catch(() => {});
    };

    let frame = 0;
    let last = 0;
    const tick = (ms: number) => {
      frame = requestAnimationFrame(tick);
      if (ms - last < 32) return;
      last = ms;
      const now = ms / 1000;
      const show =
        held !== null && Number.isFinite(held)
          ? demoShow(held, calm)
          : d.show(now, live.current.feed, now - live.current.at, calm);
      say(show.defcon, now);
      const progs = programs(show);
      progs.forEach((prog, i) => screen(screens.current[i], prog));
      if (focusRef.current !== null) screen(large.current, progs[focusRef.current]);
      // The strip's readouts change every few seconds: a coarse clock is
      // enough to notice.
      const beat = Math.floor(show.clock * 4);
      paint(strip.current, `${beat}|${show.defcon}`, (c, w, h) => drawStrip(c, w, h, show.clock, show.defcon));
      paint(left.current, `${beat}|${show.defcon}`, (c, w, h) => drawSide(c, w, h, "left", show.defcon, show.clock));
      paint(right.current, `${show.defcon}`, (c, w, h) => drawSide(c, w, h, "right", show.defcon, show.clock));
      const room = plate;
      if (room === null) paint(floor.current, "drawn", (c, w, h) => drawRoom(c, w, h, w / WALL_W));
      else if (room !== "loading") paint(floor.current, "plate", (c, w, h) => drawRoomPlate(c, w, h, room));
    };
    frame = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(frame);
  }, []);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") setFocus(null);
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  const focused = focus === null ? null : SCREEN_RECTS[focus];
  // Without the consoles the wall is laid out here; with them, globals.css
  // lays it out exactly as before.
  const bare = !consoles && view.w > 0 ? wallBox(view.w, view.h, false) : null;
  const roomStyle: CSSProperties | undefined = bare
    ? ({ "--wall-w": `${bare.w}px`, "--u": `${bare.w / WALL_W}px`, paddingTop: `${bare.top}px` } as CSSProperties)
    : undefined;

  return (
    <main className={consoles ? "room" : "room bare"} style={roomStyle}>
      <div
        className="wall"
        style={{ aspectRatio: `${WALL_W} / ${WALL_H}` }}
        role="group"
        aria-label="NORAD war room wall"
      >
        <canvas className="side" style={percent(SIDES.left)} ref={left} aria-hidden />
        <canvas className="side" style={percent(SIDES.right)} ref={right} aria-hidden />
        <canvas className="strip" style={percent(STRIP)} ref={strip} aria-hidden />
        {SCREEN_RECTS.map((rect, i) => (
          <button
            key={i}
            type="button"
            className="screen"
            style={percent(rect)}
            aria-label={`Screen ${i + 1} of ${SCREEN_RECTS.length}: enlarge`}
            onClick={() => setFocus(i)}
          >
            <canvas
              ref={(el) => {
                screens.current[i] = el;
              }}
            />
          </button>
        ))}
      </div>
      <div className="seam">
        <button
          type="button"
          className={awake ? "consoles awake" : "consoles"}
          aria-label="Hide the consoles"
          aria-pressed={!consoles}
          onClick={toggleConsoles}
        >
          {consoles ? "\u25BC CONSOLES" : "\u25B2 CONSOLES"}
        </button>
      </div>
      <canvas className="floor" ref={floor} aria-hidden />
      {focused && (
        <div className="large" onClick={() => setFocus(null)}>
          <button
            type="button"
            className="screen"
            style={{ aspectRatio: `${focused.w} / ${focused.h}`, ["--ratio" as string]: focused.w / focused.h }}
            aria-label="Back to the wall"
            autoFocus
          >
            <canvas ref={large} />
          </button>
        </div>
      )}
      {roomFault !== null && (
        <p className="fault">
          INVALID ROOM CODE &quot;{roomFault}&quot;: ROOM CODES ARE 6 CHARACTERS FROM {ROOM_ALPHABET}
        </p>
      )}
    </main>
  );
}
