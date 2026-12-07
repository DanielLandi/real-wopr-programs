/** The up-right arrow on each pane: open that station alone in a new tab, to
 *  run it full screen on another monitor. `target` names the window: a station
 *  that moves (crt-kit popout.ts) opens under its own name, which is how the
 *  window knows it was popped out, and the arrow clicked again finds it. */
export function PopOut({ href, what, target }: { href: string; what: string; target?: string }) {
  return (
    <a
      className="popout"
      href={href}
      target={target ?? "_blank"}
      // A named window keeps its opener, so it may close itself when the war
      // room asks for it back. Same origin either way.
      rel={target ? undefined : "noopener"}
      title={`OPEN ${what} ALONE IN A NEW TAB`}
      aria-label={`Open ${what.toLowerCase()} alone in a new tab`}
    >
      <svg viewBox="0 0 16 16" width="14" height="14" aria-hidden="true">
        <path d="M5.5 2.5h8v8M13.5 2.5L2.5 13.5" fill="none" stroke="currentColor" strokeWidth="1.8" />
      </svg>
    </a>
  );
}
