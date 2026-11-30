# Surface — the W.O.P.R.

> **Work in progress (branch `panel-3d`, stopped 2026-11-29).** The page builds and runs.
>
> **Works:** the 3D machine in its baked room; lamps stepping from the feed's DEFCON; the
> readout (dark idle, box draws on, countdown, the code resolving to `CPE1704TKS`, the
> tic-tac-toe lesson); `RUN DEMO`; drag, wheel and pinch; the still while loading. The
> panel's own tests pass (`node --test wopr-panel/app/*.test.mjs` from `emulator/web`) and
> `npm run build -w @real-wopr/wopr-panel` exports. Seen at 60 fps in headless Chrome on
> an M4 Pro at 1440×900; 53 fps at a 390×844 phone viewport.
>
> **Next:** run the whole workspace's `npm test` and `npm run build`; try it against a live
> exchange (only the demo has been driven); check it on a real phone; shrink `wopr.glb`
> (3 MB of the page's 4 MB: quantise its vertices); the cabinet's light map is blotchy
> close to (bake with more samples); look at it beside the film's frames once more; then
> open the PR. The site repo's copy of `/panel/` is not rebuilt.
>
> **Run it:** `cd emulator/web && npm ci && npm run dev:panel`, open
> `http://localhost:3003/panel/`, press `RUN DEMO`. `next dev` and `next build` currently
> stop once with a notice that Next.js 16.4.3 has a known vulnerability; run the command
> again to continue. `next dev` also writes an `AGENTS.md` here; do not commit it.

The machine itself, in its computer room (film-baseline S11/S13/S14): the cabinet, its
lamps stepping, and the readout in its tower window. No dashboard: the page is the
machine, drawn with three.js from the model built in the site repo (`3d/wopr`).

Observe-only, like the Big Board: on load it opens a session, sends `OBSERVE GTW`, and
follows whatever `GTW-FEED` state the bridge relays ([`app/feed.ts`](./app/feed.ts)).

| The game | The lamps | The readout | The camera |
| --- | --- | --- | --- |
| Nothing running | Sixteen looping patterns, six steps a second | Dark | The film's three-quarter view of the whole machine |
| Running, DEFCON 5 | The same | Lights, its box draws on, then `GAME` / `TIME REMAINING` / the time to first impact | Moves in on the tower |
| DEFCON 4 to 2 | Fill and quicken at each step down | The launch code, ten characters, resolving a few at a time while the rest spin | Stays |
| DEFCON 1 | Twelve steps a second | `CPE1704TKS` | Moves in on the readout |
| `NO-WIN` | Faster again | Tic-tac-toe against itself, nine games, `WINNER: NONE`, `A STRANGE GAME.` | Stays on the readout |

With no live simulation, `RUN DEMO` (bottom left, the page's only control) plays that
whole sequence in about a minute, no backend needed. Drag to look around; the wheel or a
pinch moves in and out.

Lamps are on or off and change in steps, never fades. Everything that looks random derives
from a deterministic hash of position and step (no `Math.random`). The tic-tac-toe games
are real minimax self-play ([`app/selfplay.ts`](./app/selfplay.ts)); every one is a draw,
which is why the readout can only say `WINNER: NONE`.

## Where it departs from the film

- The film never shows where the cabinet's countdown readout sits; here it is in the tower
  window, in place of the LED matrix between the two lamp clusters.
- The film resolves the launch code on the war room's big board. This page shows only the
  machine, so the code resolves on the machine's readout.
- The room is a reconstruction from two wide frames, and it is empty of people.

## How it is drawn

Nothing casts light at run time. The room's light was path-traced when the model was
built: `public/room.glb` carries the room with its lit colour baked in, and
`public/wopr-light.jpg` is the room's light on the cabinet, which `public/wopr.glb`'s
paint multiplies. What moves is cheap: a 32×52 texture with one texel per lamp, a 256×144
texture of readout dots, a bloom pass, and the camera.

| File | What |
| --- | --- |
| [`app/page.tsx`](./app/page.tsx) | The feed, the demo, and what the machine should show for a feed message. |
| [`app/cabinet.ts`](./app/cabinet.ts) | The scene: model, lamps, readout, camera. Browser only. |
| [`app/lamps.ts`](./app/lamps.ts), [`app/lampdata.ts`](./app/lampdata.ts) | Which lamps burn at a step. `lampdata.ts` is generated from the model's lamp atlas. |
| [`app/readout.ts`](./app/readout.ts), [`app/font5x7.ts`](./app/font5x7.ts) | The readout as a grid of dots. |
| [`app/lockin.ts`](./app/lockin.ts) | What the feed means for the code and the lamps. |
| `public/wopr-still.jpg` | A still of the page, shown while the model loads and where WebGL is missing. |

The files in `public/` come from the site repo's `3d/wopr/build_wopr.py` (`--web`); its
README has the rebuild commands. They weigh about 4 MB together.

Dev: `npm run dev -w @real-wopr/wopr-panel` (port 3003). Static export lands in `out/`,
served under `/panel` (deployment.md D3).
