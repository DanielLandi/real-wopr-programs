"use client";
// The control panel: how the room is played, which act it is in, and what
// there is to do next. It is the one part of the war room that is not in the
// film: the director's desk, under the wall.
//
// It asks the exchange for the room's status every second and a half
// (`GET /api/room/<code>/stage`) and tells it what was chosen
// (`POST`, the same address). The stations hear the change on their own
// lines; this page tells none of them anything, except David's terminal to
// hang up or to answer the machine calling him back, which is a message to
// his terminal wherever it is (its pane, or its own window: the page decides).

import { useCallback, useEffect, useRef, useState } from "react";
import { ACTS, act, hint, offers, parseStatus, type Line, type RoomStatus } from "./control";

const POLL_MS = 1500;
/** Where the visitor's last choice of mode is kept, for the next room. */
export const MODE_KEY = "wopr.warroom.mode";

export function ControlStrip({
  room,
  api,
  fresh = false,
  line = "idle",
  onHangUp,
  onAnswer,
}: {
  /** The room's code; null when the page has none (no exchange answered). */
  room: string | null;
  /** The exchange, as the page resolved it ("" is this origin). */
  api: string;
  /** This page minted the room just now: it starts as the visitor last chose. */
  fresh?: boolean;
  /** The machine's call-back on David's phone, as his terminal reports it. */
  line?: Line;
  /** Hang up David's line, when this page holds his terminal. */
  onHangUp?: () => void;
  /** Answer the call-back ringing on it. */
  onAnswer?: () => void;
}) {
  const [status, setStatus] = useState<RoomStatus | null>(null);
  const url = room ? `${api}/api/room/${room}/stage` : null;
  // A change is shown as soon as the exchange confirms it; a poll already in
  // flight when it was asked for must not put the old answer back.
  const asked = useRef(0);

  const ask = useCallback(
    async (change: { mode?: "show" | "real"; climax?: boolean }) => {
      if (!url) return;
      const mine = ++asked.current;
      const res = await fetch(url, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify(change),
      }).catch(() => null);
      if (!res?.ok || mine !== asked.current) return;
      setStatus(parseStatus(await res.json().catch(() => null)));
    },
    [url],
  );

  useEffect(() => {
    if (!url) return;
    let stopped = false;
    const read = async () => {
      const mine = asked.current;
      const res = await fetch(url).catch(() => null);
      if (stopped || mine !== asked.current || !res?.ok) return;
      setStatus(parseStatus(await res.json().catch(() => null)));
    };
    void (async () => {
      // A room this page has just made starts the way the last one was played.
      let kept: string | null = null;
      try {
        kept = window.localStorage.getItem(MODE_KEY);
      } catch {
        // Storage refused: the show.
      }
      if (fresh && kept === "real") await ask({ mode: "real" });
      else await read();
    })();
    const timer = setInterval(read, POLL_MS);
    return () => {
      stopped = true;
      clearInterval(timer);
    };
  }, [url, fresh, ask]);

  const choose = (mode: "show" | "real") => {
    try {
      window.localStorage.setItem(MODE_KEY, mode);
    } catch {
      // Not kept; still chosen for this room.
    }
    void ask({ mode });
  };

  if (status === null) {
    return (
      <div className="control control-off" role="group" aria-label="Control panel">
        <span className="control-next">
          <b>CONTROL</b> {room ? "WAITING FOR THE EXCHANGE" : "NO ROOM: THE STATIONS PLAY BY THEMSELVES"}
        </span>
      </div>
    );
  }

  const now = act(status);
  const next = hint(status, line);
  const can = offers(status, line);
  return (
    <div className="control" role="group" aria-label="Control panel">
      <div className="control-mode" role="radiogroup" aria-label="How the room is played">
        <button
          type="button"
          role="radio"
          aria-checked={status.mode === "show"}
          className={status.mode === "show" ? "on" : undefined}
          title="THE WALL PLAYS THE FILM BY ITSELF, AND FOLLOWS A WAR WHEN YOU START ONE"
          onClick={() => choose("show")}
        >
          PLAYS BY ITSELF
        </button>
        <button
          type="button"
          role="radio"
          aria-checked={status.mode === "real"}
          className={status.mode === "real" ? "on" : undefined}
          title="NOTHING HAPPENS AT NORAD THAT DAVID'S COMPUTER DID NOT CAUSE"
          onClick={() => choose("real")}
        >
          REAL WORLD
        </button>
      </div>

      {now !== null && (
        <ol className="control-acts" aria-label="Where the story is">
          {ACTS.map((a) => (
            <li key={a.id} className={a.id === now ? "now" : undefined} aria-current={a.id === now ? "step" : undefined}>
              <span className="lamp" />
              {a.label}
            </li>
          ))}
        </ol>
      )}

      <p className="control-next" aria-live="polite">
        <b>{next.where}</b> {next.what}
        {next.keys ? <kbd>{next.keys}</kbd> : null}
      </p>

      <div className="control-do">
        {can.answer && onAnswer && (
          <button type="button" className="go" onClick={onAnswer} title="DAVID PICKS UP (Y ON HIS COMPUTER)">
            ANSWER
          </button>
        )}
        {can.hangUp && onHangUp && (
          <button type="button" onClick={onHangUp} title="DAVID PULLS THE PLUG (CONTROL-D ON HIS COMPUTER)">
            HANG UP
          </button>
        )}
        {can.jump && (
          <button
            type="button"
            className="go"
            onClick={() => void ask({ climax: true })}
            title="DAYS LATER: THE MACHINE IS STILL PLAYING, AND WANTS THE LAUNCH CODE"
          >
            JUMP AHEAD
          </button>
        )}
        {can.startOver && (
          <button type="button" onClick={() => void ask({ mode: "real", climax: false })} title="BACK TO A QUIET DAY">
            START OVER
          </button>
        )}
      </div>
    </div>
  );
}
