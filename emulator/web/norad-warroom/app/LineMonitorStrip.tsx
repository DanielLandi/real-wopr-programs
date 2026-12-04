"use client";
// The line monitor: the three lines into the W.O.P.R., each with a lamp at
// either end that lights when that end sends a frame, a meter of characters
// per second, and the line's speed as the relay names it. Everything it shows
// comes from the surfaces' traffic reports (lines.ts); when nothing moves,
// nothing lights.

import { useEffect, useState } from "react";
import { ROLL_CALL, TRAFFIC_CHANNEL, type TrafficReport } from "@real-wopr/crt-kit/src/traffic.ts";
import { LINES, LineMonitor, type LineId, type LineState } from "./lines.ts";

function idle(): Record<LineId, LineState> {
  return new LineMonitor(null).read(0);
}

export function LineMonitorStrip({ room }: { room: string | null }) {
  const [state, setState] = useState<Record<LineId, LineState>>(idle);

  useEffect(() => {
    if (typeof BroadcastChannel !== "function") return;
    const monitor = new LineMonitor(room);
    const ch = new BroadcastChannel(TRAFFIC_CHANNEL);
    ch.onmessage = (ev: MessageEvent<TrafficReport>) => {
      monitor.hear(ev.data, performance.now());
    };
    // Lines opened before this monitor say so now.
    ch.postMessage(ROLL_CALL);
    // Redrawn only when what it shows changes. setInterval, not
    // requestAnimationFrame: a monitor on a second screen, behind another
    // window, still keeps its meters honest.
    let last = "";
    const tick = () => {
      const now = monitor.read(performance.now());
      const key = JSON.stringify(now);
      if (key !== last) {
        last = key;
        setState(now);
      }
    };
    const timer = setInterval(tick, 20);
    return () => {
      clearInterval(timer);
      ch.close();
    };
  }, [room]);

  return (
    <div className="lines" role="img" aria-label={describe(state)}>
      {LINES.map((spec, i) => {
        const s = state[spec.id];
        return (
          <div className={`line line-${spec.id}${s.carrier ? " carrier" : ""}`} key={spec.id}>
            <span className="line-end">{spec.end}</span>
            <span className="line-meter" title="CHARACTERS PER SECOND">
              {String(Math.min(s.cps, 9999)).padStart(4, "0")}
            </span>
            <span className={`lamp${s.fromEnd ? " lit" : ""}`} />
            <span className="wire">
              <span className="wire-name">
                {/* A narrow monitor drops the line's name and keeps its speed. */}
                <span className={s.profile ? "wire-kind" : undefined}>{spec.name}</span>
                {s.profile && s.profile !== spec.name ? <span className="wire-speed"> {s.profile}</span> : null}
              </span>
            </span>
            <span className={`lamp${s.fromWopr ? " lit" : ""}`} />
            {i === 0 && <span className="line-wopr">W.O.P.R.</span>}
          </div>
        );
      })}
    </div>
  );
}

function describe(state: Record<LineId, LineState>): string {
  return LINES.map((spec) => {
    const s = state[spec.id];
    return `${spec.end}: ${s.carrier ? `carrier, ${s.cps} characters a second` : "no carrier"}`;
  }).join(". ");
}
