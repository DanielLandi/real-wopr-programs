"use client";
// The W.O.P.R. taken apart. The film never opens the machine; this page does,
// and says once that what it finds is a guess: the cabinet as the film shows
// it, its skins coming away, its assemblies separating into an exploded
// figure in the manner of a maintenance manual of 1983, each part numbered
// and named in a parts list.
//
// One control, whole to apart. Dragging walks round the figure as on the
// cabinet page; the wheel moves the control. Picking a part (on the figure or
// in the list) lights it, turns the figure to the side it is seen from and
// opens its entry. The address carries the
// state (`?explode=0.6&part=main-processor&turn=0.4`), so a view can be
// linked to.
//
// The drawing is in scene.ts (three.js); what the parts are is parts.ts, how
// they come away explode.ts. With `?room=` the page watches the room as the
// cabinet page does and lights whichever assembly is at work (live.ts); with
// nothing to watch it is complete as it stands.

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { HOME, readView, reveal, stageAt, writeView, type ViewState } from "./explode";
import { PARTS, index, partById } from "./parts";
import type { Inside } from "./scene";
import { AT_REST, type Working } from "./working";

const MODEL = "/panel/wopr-skins.glb";

const STAGE_SAYS = {
  whole: "AS THE FILM SHOWS IT",
  skins: "LIDS AND SKINS",
  assemblies: "ASSEMBLIES",
  modules: "CARDS AND COVERS",
} as const;

/** The way back to the machine, keeping the room and the exchange's address. */
function machineHref(): string {
  if (typeof window === "undefined") return "/panel/";
  const q = new URLSearchParams(window.location.search);
  for (const key of ["explode", "part", "turn", "tilt", "zoom"]) q.delete(key);
  const rest = q.toString();
  return rest ? `/panel/?${rest}` : "/panel/";
}

export default function InsideTheMachine() {
  const [view, setView] = useState<ViewState>(HOME);
  const [ready, setReady] = useState(false);
  const [near, setNear] = useState<string | null>(null);
  const [drawn, setDrawn] = useState<"loading" | "drawn" | "failed">("loading");
  const [working, setWorking] = useState<Working>(AT_REST);
  const [back, setBack] = useState("/panel/");
  // One line that says how the figure is moved, until the visitor moves it.
  const [hint, setHint] = useState<"" | "wheel" | "touch">("");

  const canvas = useRef<HTMLCanvasElement | null>(null);
  const overlay = useRef<HTMLDivElement | null>(null);
  const sheet = useRef<HTMLDivElement | null>(null);
  const list = useRef<HTMLElement | null>(null);
  const head = useRef<HTMLElement | null>(null);
  const control = useRef<HTMLDivElement | null>(null);
  const scene = useRef<Inside | null>(null);
  const latest = useRef(view);
  latest.current = view;

  // The address is read once, after mounting (the page is exported as a file).
  useEffect(() => {
    setView(readView(window.location.search));
    setBack(machineHref());
    setReady(true);
    setHint(window.matchMedia("(hover: none)").matches ? "touch" : "wheel");
    const done = () => setHint("");
    const on = ["pointerdown", "wheel", "keydown"] as const;
    for (const what of on) window.addEventListener(what, done, { capture: true, once: true, passive: true });
    return () => {
      for (const what of on) window.removeEventListener(what, done, { capture: true });
    };
  }, []);

  const pick = useCallback((id: string | null) => {
    setView((v) => {
      const part = partById(id);
      if (!part) return { ...v, part: null };
      // a part still shut inside the machine: open it far enough to be seen
      return { ...v, part: part.id, explode: Math.max(v.explode, reveal(part)) };
    });
  }, []);

  // How much of the picture the page's own panels cover.
  const covered = useCallback(() => {
    const wide = window.matchMedia("(min-width: 761px)").matches;
    // the figure may come up beside the heading's last line, never over its first
    const under = head.current?.getBoundingClientRect().bottom ?? 0;
    const top = wide ? Math.max(0, under - 34) : under;
    if (wide) {
      return { right: list.current?.offsetWidth ?? 0, bottom: (control.current?.offsetHeight ?? 0) + 18, top };
    }
    return { right: 0, bottom: sheet.current?.offsetHeight ?? 0, top };
  }, []);

  useEffect(() => {
    if (!ready) return;
    let cancelled = false;
    (async () => {
      try {
        const { mountInside } = await import("./scene");
        if (cancelled || !canvas.current || !overlay.current) return;
        const made = await mountInside(canvas.current, overlay.current, {
          model: MODEL,
          start: latest.current,
          covered,
          onPick: pick,
          onExplode: (explode) => setView((v) => ({ ...v, explode })),
          onView: (to) => setView((v) => ({ ...v, ...to })),
          onHover: setNear,
        });
        if (cancelled) {
          made.dispose();
          return;
        }
        scene.current = made;
        setDrawn("drawn");
      } catch (err) {
        // no WebGL, or the model did not load: the list still stands
        console.error(err);
        if (canvas.current) canvas.current.dataset.error = String(err);
        if (!cancelled) setDrawn("failed");
      }
    })();
    return () => {
      cancelled = true;
      scene.current?.dispose();
      scene.current = null;
    };
  }, [ready, covered, pick]);

  useEffect(() => {
    scene.current?.set({ explode: view.explode, part: view.part, hover: near });
  }, [view.explode, view.part, near, drawn]);
  useEffect(() => {
    scene.current?.work(working);
  }, [working, drawn]);

  // The address follows the state, a moment after it settles.
  useEffect(() => {
    if (!ready) return;
    const t = setTimeout(() => {
      const next = writeView(window.location.search, view);
      if (next !== window.location.search) {
        window.history.replaceState(null, "", `${window.location.pathname}${next}`);
      }
    }, 250);
    return () => clearTimeout(t);
  }, [view, ready]);

  // With a room in the address, watch it as the cabinet page does.
  useEffect(() => {
    if (!ready || !new URLSearchParams(window.location.search).get("room")) return;
    let stop: (() => void) | null = null;
    let cancelled = false;
    void import("./live").then(({ watchRoom }) => {
      if (cancelled) return;
      stop = watchRoom(setWorking);
    });
    return () => {
      cancelled = true;
      stop?.();
    };
  }, [ready]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") pick(null);
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [pick]);

  // A part picked on the figure: bring its entry into the list's view.
  useEffect(() => {
    if (!view.part) return;
    const row = list.current?.querySelector(`[data-part="${view.part}"]`);
    row?.scrollIntoView({ block: "nearest" });
  }, [view.part]);

  const stage = stageAt(view.explode);
  const at = `${Math.round(view.explode * 100)}%`;
  const label = useMemo(() => {
    const p = partById(view.part);
    return `The W.O.P.R. cabinet taken apart: an exploded view of ${PARTS.length} numbered parts.${
      p ? ` Part ${p.no}, ${p.name.toLowerCase()}, is picked.` : ""
    } The parts list names each one.`;
  }, [view.part]);

  return (
    <main className="inside">
      <canvas ref={canvas} role="img" aria-label={label} style={{ opacity: drawn === "drawn" ? 1 : 0 }} />
      <div ref={overlay} className="inside-overlay" />
      {drawn === "failed" && <p className="inside-note">THE FIGURE NEEDS WEBGL. THE PARTS LIST STANDS WITHOUT IT.</p>}

      <header ref={head} className="inside-head">
        <a href={back}>BACK TO THE MACHINE</a>
        <h1>
          <span>FIG. 1</span>W.O.P.R., TAKEN APART
        </h1>
        <p>
          THE FILM NEVER OPENS THE MACHINE. EVERYTHING INSIDE IT HERE IS A GUESS, MADE FROM HARDWARE THAT
          EXISTED IN 1983.
        </p>
      </header>

      <div ref={sheet} className="inside-sheet">
        <div ref={control} className="inside-control">
          <p className="inside-hint" data-gone={hint === ""} aria-hidden={hint === ""}>
            {hint === "touch" ? "DRAG TO TURN. SLIDE TO TAKE APART." : "DRAG TO TURN. SCROLL TO TAKE APART."}
          </p>
          <div className="ends">
            <span>WHOLE</span>
            <b className="stage">{STAGE_SAYS[stage]}</b>
            <span>APART</span>
          </div>
          <input
            type="range"
            min={0}
            max={1000}
            step={1}
            value={Math.round(view.explode * 1000)}
            aria-label="Take the machine apart"
            aria-valuetext={`${at} apart: ${STAGE_SAYS[stage].toLowerCase()}`}
            style={{ ["--at" as string]: at }}
            onChange={(e) => setView((v) => ({ ...v, explode: Number(e.target.value) / 1000 }))}
          />
        </div>

        <nav ref={list} className="inside-list" aria-label="Parts list">
          <h2>
            <span>PARTS LIST</span>
            <span>{PARTS.length} ITEMS</span>
          </h2>
          <ol>
            {PARTS.map((p) => {
              const open = view.part === p.id;
              return (
                <li key={p.id} data-part={p.id} data-picked={open} data-near={near === p.id}>
                  <button
                    type="button"
                    aria-expanded={open}
                    onClick={() => pick(open ? null : p.id)}
                    onPointerEnter={() => setNear(p.id)}
                    onPointerLeave={() => setNear(null)}
                    onFocus={() => setNear(p.id)}
                    onBlur={() => setNear(null)}
                  >
                    <span className="no">{index(p)}</span>
                    <span>{p.name}</span>
                    {working.parts.includes(p.id) && <span className="lamp" role="img" aria-label="working now" />}
                  </button>
                  {open && (
                    <div className="inside-callout">
                      <p className="tech">{p.tech}.</p>
                      {p.made && <p className="made-head">REAL HARDWARE OF THAT KIND:</p>}
                      {p.made && (
                        <ul className="made" aria-label="Real hardware of that kind">
                          {p.made.map((line) => (
                            <li key={line}>{line}</li>
                          ))}
                        </ul>
                      )}
                      {p.text.map((line) => (
                        <p key={line}>{line}</p>
                      ))}
                      {p.tie && <p className="tie">{p.tie}</p>}
                    </div>
                  )}
                </li>
              );
            })}
          </ol>
        </nav>
      </div>
    </main>
  );
}
