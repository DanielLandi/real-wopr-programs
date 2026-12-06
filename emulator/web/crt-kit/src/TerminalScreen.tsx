"use client";
// <TerminalScreen> — the tube with a real terminal inside it (#108 §4).
//
// The two terminal surfaces share one xterm.js terminal driven by
// @real-wopr/terminal's renderer. What is here is the browser-only half that
// renderer deliberately does not have: loading xterm at runtime, sizing it to
// the tube, taking it down again — and the look.
//
// The look is the film's monitor, judged against its frames:
//
//   * a near-4:3 tube with rounded corners in a black cabinet, the glass a
//     dark grey-green rather than black;
//   * the film's own character set, shipped with the page (terminal-font.css),
//     in the cut that keeps the gaps between scan rows, so the raster shows
//     inside every stroke;
//   * ice-blue text with a soft halation — or the same face in green, which is
//     what NORAD's and the silo's terminals are in the film;
//   * small text in the upper-left part of the screen: 80 columns take about
//     two thirds of the tube's width, and most of the glass stays dark;
//   * one solid block cursor, the colour of the text, that does not blink.
//
// The page draws nothing else on the glass. A line of help belongs under the
// tube (`footer`), where it is plainly the page talking and not the machine.

import { useEffect, useRef, type CSSProperties, type ReactNode } from "react";
import "@xterm/xterm/css/xterm.css";
import "./terminal-font.css";
import { PHOSPHOR, type CRTTheme } from "./CRTScreen";
import {
  mountXterm,
  type TerminalLike,
  type XtermMount,
} from "@real-wopr/terminal/render-xterm";

export type { XtermMount };

/** Period-authentic and non-negotiable: an 80-column terminal never reflowed.
 *  Only the row count and the size of the type follow the window. */
const COLUMNS = 80;
const MIN_ROWS = 10;

/** The terminal face, with fallbacks for the moment before it loads and for a
 *  build that has replaced it (fonts/LICENSE.txt). */
export const TERMINAL_FONT_FAMILY =
  '"WarGames Terminal", "VT323", ui-monospace, "Menlo", "Courier New", monospace';

/** The face is a bitmap: an 8x20 cell at 19px. The type is sized so that 80
 *  columns take TEXT_SHARE of the tube's width at any window size: on David's
 *  monitor the maps and the trajectory tables run most of the way across the
 *  glass, and a screen of small type in one corner of it is the first thing
 *  that stops it reading as his. With this share and a 4:3 tube the screen
 *  holds 25 or 26 rows, which the tallest screen the W.O.P.R. draws needs.
 *
 *  A bitmap is crisp only where a font pixel is a whole number of device
 *  pixels, so when such a size lies just under the ideal one (within SNAP) it
 *  is used; otherwise the type is scaled and is a little soft, as the film's
 *  is. Sizing only in whole steps left the type at half the ideal size in an
 *  ordinary laptop window. */
const BITMAP_PX = 19;
const CELL_ASPECT = 8 / BITMAP_PX; // advance width, in ems
const TEXT_SHARE = 0.74;
const SNAP = 0.04;
/** Below this the raster closes up and the type stops being readable; a
 *  window too narrow for it scrolls sideways instead. */
const MIN_FONT_PX = 9.5;
/** What 80 columns of that type take across the glass, and a pixel to spare. */
const MIN_TEXT_PX = Math.ceil(COLUMNS * MIN_FONT_PX * CELL_ASPECT) + 2;

function fontSizeFor(tubeWidth: number, dpr: number): number {
  const ideal = (tubeWidth * TEXT_SHARE) / COLUMNS / CELL_ASPECT;
  const step = BITMAP_PX / Math.max(1, Math.round(dpr));
  const crisp = Math.floor(ideal / step) * step;
  const size = crisp > 0 && ideal - crisp <= ideal * SNAP ? crisp : Math.floor(ideal * 4) / 4;
  return Math.max(MIN_FONT_PX, size);
}

/** The height of a rendered row, read back off the terminal xterm just drew. */
function measureCellHeight(host: HTMLElement, fallback: number): number {
  const rendered = host.querySelector(".xterm-rows")?.firstElementChild;
  const height = rendered?.getBoundingClientRect().height ?? 0;
  return height > 0 ? height : fallback;
}

const css = `
.tty-room {
  position: fixed;
  inset: 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 10px;
  padding: 12px;
  box-sizing: border-box;
  /* The cabinet: black plastic, not a void. */
  background: radial-gradient(ellipse at 50% 40%, #0b0b0c 0%, #020202 75%);
  color: var(--crt-fg);
  font-family: ${TERMINAL_FONT_FAMILY};
  overflow: auto;
  /* Text starts well in from the edge of the glass, as it does on David's.
     The last --tty-margin of that inset is the glass's own padding, so the
     box that clips stands clear of the first row and column. */
  --tty-margin: clamp(12px, 1.4vw, 24px);
  --tty-inset-left: max(0px, calc(9% - var(--tty-margin)));
  --tty-inset-right: max(0px, calc(4% - var(--tty-margin)));
  /* The tube is 4:3 and as tall as the window lets it be. In a window much
     wider than it is tall (a pane of the war room on a laptop) that tube is
     too narrow for 80 columns of the smallest type, and the right-hand
     columns went off the glass. There the tube is as wide as those columns
     need and gives up a little of its 4:3, if the window has the width. */
  --tty-width: min(
    100%,
    max(
      calc((100vh - var(--tty-extra)) * 4 / 3),
      calc(${MIN_TEXT_PX}px + var(--tty-inset-left) + var(--tty-inset-right) + 2 * var(--tty-margin))
    )
  );
}
.tty-chrome {
  width: var(--tty-width);
  font-size: 19px;
  line-height: 1.05;
  text-shadow: 0 0 5px color-mix(in srgb, var(--crt-fg) 60%, transparent);
  flex: none;
}
.tty-tube {
  position: relative;
  flex: none;
  width: var(--tty-width);
  aspect-ratio: 4 / 3;
  max-height: calc(100vh - var(--tty-extra));
  box-sizing: border-box;
  padding:
    max(0px, calc(5.5% - var(--tty-margin)))
    var(--tty-inset-right)
    max(0px, calc(4% - var(--tty-margin)))
    var(--tty-inset-left);
  border-radius: 7% / 9%;
  /* The unlit face of the tube is a dark grey-green; it is lighter towards
     the middle, where the glass bulges at the room. */
  background:
    radial-gradient(ellipse at 50% 45%,
      color-mix(in srgb, var(--crt-bg) 100%, #1c221f 22%) 0%,
      var(--crt-bg) 60%,
      color-mix(in srgb, var(--crt-bg) 55%, #000) 100%);
  box-shadow:
    0 0 0 2px #000,
    0 0 0 10px #0d0d0e,
    0 0 0 11px #1a1a1b,
    inset 0 0 60px rgba(0, 0, 0, 0.75),
    inset 0 0 6px rgba(0, 0, 0, 0.9);
  overflow: hidden;
}
/* A faint reflection of the room on the glass. Over the text, under the eye. */
.tty-tube::after {
  content: "";
  position: absolute;
  inset: 0;
  border-radius: inherit;
  background:
    radial-gradient(ellipse 60% 35% at 30% 8%, rgba(255, 255, 255, 0.035), rgba(255, 255, 255, 0) 70%),
    radial-gradient(ellipse at center, rgba(0, 0, 0, 0) 55%, rgba(0, 0, 0, 0.45) 100%);
  pointer-events: none;
  z-index: 3;
}
.tty-glass {
  position: relative;
  width: 100%;
  height: 100%;
  box-sizing: border-box;
  /* The glass clips (so a window too narrow for 80 columns scrolls sideways),
     and it clips at its padding edge: this margin is what keeps the ink and
     the glow of the first row and column inside it. */
  padding: var(--tty-margin);
  overflow-x: auto;
  overflow-y: hidden;
  scrollbar-width: none;
  /* Halation: the stroke, a tight bloom, and a wide soft one. xterm draws
     with DOM nodes, so this reaches the characters as inherited text-shadow. */
  text-shadow:
    0 0 1px var(--crt-fg),
    0 0 3px color-mix(in srgb, var(--crt-fg) 90%, transparent),
    0 0 9px color-mix(in srgb, var(--crt-fg) 60%, transparent),
    0 0 26px color-mix(in srgb, var(--crt-fg) 34%, transparent);
  z-index: 1;
}
.tty-glass::-webkit-scrollbar { display: none; }
/* xterm clips each row to exactly one cell, which shears the tops of the
   letters and cuts the halation off in a hard band around every line. */
.tty-glass .xterm-rows > div { overflow: visible !important; }
.tty-glass .xterm,
.tty-glass .xterm-screen { height: 100%; }
.tty-glass .xterm-viewport {
  background-color: transparent !important;
  scrollbar-width: none;
}
.tty-glass .xterm-viewport::-webkit-scrollbar { display: none; }
/* A heading's rule (DC2 ... DC4, written as ESC [ 4 m by the renderer): in the film it is a solid line about one
   doubled scan row thick, set clear of the letters, under the whole heading. */
.tty-glass .xterm-underline-1 {
  text-decoration-thickness: 0.11em;
  text-underline-offset: 0.22em;
  text-decoration-skip-ink: none;
}
/* The cursor is a lit block of phosphor like any other: it glows too. */
.tty-glass .xterm-cursor {
  box-shadow:
    0 0 6px color-mix(in srgb, var(--crt-fg) 70%, transparent),
    0 0 18px color-mix(in srgb, var(--crt-fg) 35%, transparent);
}
.tty-footer {
  flex: none;
  font: 12px/1.3 ui-sans-serif, system-ui, -apple-system, "Helvetica Neue", Arial, sans-serif;
  color: #5c6468;
  letter-spacing: 0.01em;
  text-align: center;
}
.tty-footer a { color: #7d898e; text-decoration: underline; text-underline-offset: 2px; }
.tty-footer a:hover { color: #aab6bb; }
`;

export interface TerminalScreenProps {
  /** `film` is David's monitor; `console` the green of NORAD's terminals. */
  theme?: CRTTheme;
  /** A line is being sent, and what it looked like on the screen. */
  onLine: (line: string, echo: string) => void;
  /** Ctrl+C — the period BREAK interrupt. */
  onBreak?: () => void;
  /**
   * While false nothing typed is shown or kept — the NORAD console before its
   * leased line comes up. Defaults to true.
   */
  enabled?: boolean;
  /**
   * Handed the live mount once the terminal is on screen, and null when it
   * goes away. The page keeps it in a ref and feeds its frame handler's sinks
   * through it; the terminal exists only in the browser, so there is no mount
   * to hand over during the static export's prerender.
   */
  onMount: (mount: XtermMount | null) => void;
  /** Fixed chrome above the tube (the NORAD status panel). Not on the glass. */
  children?: ReactNode;
  /** One quiet line under the tube: the page's own voice, never the machine's. */
  footer?: ReactNode;
  /**
   * Text on the glass that types itself when clicked. `find` picks it out of
   * one row of the screen; clicking it sends what `type` returns for it
   * through the keyboard, exactly as if it had been typed — the same echo,
   * the same Return — or nothing, when `type` returns null. Nothing on the
   * glass is drawn differently for it: only the pointer changes over it.
   */
  clickToType?: {
    find: (row: string) => Array<{ start: number; text: string }>;
    type: (text: string) => string | null;
  };
}

export function TerminalScreen(props: TerminalScreenProps) {
  const hostRef = useRef<HTMLDivElement>(null);
  const tubeRef = useRef<HTMLDivElement>(null);
  const mountRef = useRef<XtermMount | null>(null);
  // The effect runs once per mount; callbacks are read through this so a
  // re-render with fresh closures does not tear the terminal down.
  const latest = useRef(props);
  latest.current = props;

  // The terminal arrives asynchronously, so this is applied both here and at
  // mount time — whichever happens second is the one that takes.
  useEffect(() => {
    mountRef.current?.setEnabled(props.enabled ?? true);
  }, [props.enabled]);

  useEffect(() => {
    let gone = false;
    let dispose = () => {};

    void (async () => {
      // xterm touches `window` while it loads, and these surfaces static-
      // export, so it cannot be a static import.
      const { Terminal } = await import("@xterm/xterm");
      // A row measured before the terminal face arrives is the fallback
      // face's height, and every row count derived from it is wrong. Asked
      // for by name: nothing on the page uses the face until xterm does, so
      // `document.fonts.ready` alone would resolve without ever fetching it.
      try {
        await document.fonts?.load(`${BITMAP_PX}px "WarGames Terminal"`);
        await document.fonts?.ready;
      } catch {
        /* the fallback face is still a terminal */
      }
      const host = hostRef.current;
      const tube = tubeRef.current;
      if (gone || !host || !tube) return;

      const phosphor = PHOSPHOR[latest.current.theme ?? "film"];
      const fontSize = () =>
        fontSizeFor(tube.getBoundingClientRect().width, window.devicePixelRatio || 1);
      // The glass's padding is margin, not room for rows.
      const rowsForHost = (cell: number) => {
        const style = getComputedStyle(host);
        const inner =
          host.clientHeight - parseFloat(style.paddingTop) - parseFloat(style.paddingBottom);
        return Math.max(MIN_ROWS, Math.floor(inner / cell));
      };

      const size = fontSize();
      const term = new Terminal({
        cols: COLUMNS,
        rows: rowsForHost(Math.ceil(size * 1.06)),
        fontFamily: TERMINAL_FONT_FAMILY,
        fontSize: size,
        lineHeight: 1,
        // The film's cursor is a solid block of the text colour, and it sits
        // still. It stays a block when the window loses focus, too: a hollow
        // outline is a modern terminal's idiom.
        cursorBlink: false,
        cursorStyle: "block",
        cursorInactiveStyle: "block",
        // Let the tube's own face show through.
        allowTransparency: true,
        theme: {
          background: "rgba(0, 0, 0, 0)",
          foreground: phosphor.fg,
          cursor: phosphor.fg,
          cursorAccent: phosphor.bg,
          selectionBackground: phosphor.dim,
        },
        scrollback: 2000,
      });
      term.open(host);
      // Now that there are rows on screen, size to the height one actually
      // turned out to be: a wrong guess clips the line being typed off the
      // bottom of the tube.
      const fit = () => {
        const next = fontSize();
        if (term.options.fontSize !== next) term.options.fontSize = next;
        term.resize(COLUMNS, rowsForHost(measureCellHeight(host, Math.ceil(next * 1.06))));
      };
      fit();
      term.focus();

      const clickable = term.registerLinkProvider({
        provideLinks: (y, callback) => {
          const spec = latest.current.clickToType;
          const row = term.buffer.active.getLine(y - 1)?.translateToString(true) ?? "";
          if (!spec || row === "") return callback(undefined);
          const found = spec.find(row);
          if (found.length === 0) return callback(undefined);
          callback(found.map(({ start, text }) => ({
            range: { start: { x: start + 1, y }, end: { x: start + text.length, y } },
            text,
            decorations: { pointerCursor: true, underline: false },
            activate: () => {
              const typed = latest.current.clickToType?.type(text);
              if (!typed) return;
              term.focus();
              term.input(typed, true);
            },
          })));
        },
      });

      const mount = mountXterm({
        term: term as unknown as TerminalLike,
        onLine: (line, echo) => latest.current.onLine(line, echo),
        onBreak: () => latest.current.onBreak?.(),
      });
      mountRef.current = mount;
      mount.setEnabled(latest.current.enabled ?? true);
      latest.current.onMount(mount);

      window.addEventListener("resize", fit);

      dispose = () => {
        window.removeEventListener("resize", fit);
        clickable.dispose();
        mount.dispose();
        mountRef.current = null;
        latest.current.onMount(null);
        term.dispose();
      };
      if (gone) dispose();
    })();

    return () => {
      gone = true;
      dispose();
    };
  }, []);

  const c = PHOSPHOR[props.theme ?? "film"];
  const vars = {
    "--crt-fg": c.fg,
    "--crt-dim": c.dim,
    "--crt-bg": c.bg,
    // What the tube has to leave room for: the page's padding, and whatever
    // sits above and below it.
    "--tty-extra": `${24 + (props.footer ? 28 : 0) + (props.children ? 84 : 0)}px`,
  } as CSSProperties;

  return (
    <div className="tty-room" style={vars}>
      <style>{css}</style>
      {props.children ? <div className="tty-chrome">{props.children}</div> : null}
      {/* A click anywhere on the glass puts the caret back. */}
      <div
        ref={tubeRef}
        className="tty-tube"
        onClick={() => hostRef.current?.querySelector("textarea")?.focus()}
      >
        <div ref={hostRef} className="tty-glass" />
      </div>
      {props.footer ? <div className="tty-footer">{props.footer}</div> : null}
    </div>
  );
}
