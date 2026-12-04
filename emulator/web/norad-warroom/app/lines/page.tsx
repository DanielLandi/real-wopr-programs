"use client";
// /warroom/lines: the line monitor alone, for a room spread over several
// monitors. It hears the stations of its ?room= in any tab of this browser
// (the reports travel on a BroadcastChannel), so it shows traffic only while
// those stations are open somewhere.

import { useEffect, useState } from "react";
import { LineMonitorStrip } from "../LineMonitorStrip";
import { roomParams } from "../room";

export default function Lines() {
  const [room, setRoom] = useState<string | null | undefined>(undefined);
  useEffect(() => setRoom(roomParams(window.location.search).room ?? null), []);
  return (
    <main className="lines-alone">
      {room !== undefined && <LineMonitorStrip room={room} />}
    </main>
  );
}
