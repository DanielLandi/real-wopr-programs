"use client";
// /warroom/control: the control panel alone, for a room spread over several
// monitors. It talks to the exchange about its ?room=, so it works from any
// machine; hanging up David's line is done at his computer (Control-D).

import { useEffect, useState } from "react";
import { ControlStrip } from "../ControlStrip";
import { roomParams, type RoomParams } from "../room";

export default function Control() {
  const [params, setParams] = useState<RoomParams | null>(null);
  useEffect(() => setParams(roomParams(window.location.search)), []);
  return (
    <main className="control-alone">
      {params !== null && (
        <ControlStrip room={params.room ?? null} api={params.api ?? process.env.NEXT_PUBLIC_API_URL ?? ""} />
      )}
    </main>
  );
}
