"use client";
// /warroom used to frame four surfaces as monitors. The wall of screens is
// now the Big Board itself (norad-bigboard), so this route only sends its
// visitors there, keeping the room and exchange they asked for.

import { useEffect } from "react";

const WALL = process.env.NEXT_PUBLIC_BIGBOARD_URL ?? "/bigboard/";

export default function Page() {
  useEffect(() => {
    window.location.replace(WALL + window.location.search);
  }, []);
  return (
    <main>
      <a href={WALL}>NORAD</a>
    </main>
  );
}
