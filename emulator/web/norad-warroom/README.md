# Surface: the war room (`/warroom`)

Every station on one screen, live, in one room: the NORAD wall across the top; under it
the control panel, one row; then the operator's console on the left, the W.O.P.R. in the
middle with the line monitor beneath it, and David's home computer on the right. The page fills the window; under
900 px wide the panes stack and the page scrolls.

Each pane is the surface's own page in an iframe (`/bigboard/`, `/norad/`, `/panel/`,
`/terminal/`), all given the same `?room=` (minted with `POST /api/room` when the page has
none), so they follow the same war. The arrow on a pane opens that surface alone in a new
tab, in the same room, for running the stations on several monitors. David's terminal
and the operator's console move rather than copy, since each holds its own call: while
the window is open their pane says `IN ITS OWN WINDOW`, and `BRING IT BACK` (or closing
the window) puts the station back in the pane, starting fresh. The two pages talk on a
`BroadcastChannel` (crt-kit `popout.ts`).

## The control panel

The one part of the page that is not in the film: how the room is played, which act it is
in, and what to do next.

| Mode | What NORAD does |
| --- | --- |
| **PLAYS BY ITSELF** | The wall runs the film's arc in a loop and follows a war when somebody starts one. What a room starts as. |
| **REAL WORLD** | Nothing happens that David's computer did not cause. The wall is quiet while he dials other numbers, talks to Joshua or plays another game. When he starts Global Thermonuclear War and sends his strike, the wall shows it, slowly, and no warhead lands. When he hangs up or quits, the wall is quiet again. |

In the real world the film's last act does not come by itself. **JUMP AHEAD** asks for it:
the full attack, DEFCON 1, the launch code half found. It holds there until somebody at a
terminal has the machine play tic-tac-toe with no players; the ending then runs on every
station. The hint line says where to type and what, one step at a time, from where the
room's terminals are. **HANG UP** drops David's line (Control-D on his computer does the
same), including the machine's call back to him, which **ANSWER** picks up while it rings
(Y on his computer); **START OVER** puts the room back to a quiet day.

The exchange keeps the room's state (`emulator/node/app/roomstage.py`): the panel reads
`GET /api/room/<code>/stage` every second and a half and posts `{mode}` or `{climax}` to
the same address. The stations hear a change on their own lines. The wall posts the DEFCON
it is showing to `/api/room/<code>/wall`, so the operator's console under it shows the same
number. `/warroom/control/` is the panel alone. The last mode chosen is kept in the
browser and given to the next room this page makes.

## The line monitor

Three lines into the W.O.P.R.: the wall, the operator's console, David's phone line. Each
has a lamp at either end that lights when that end sends a frame, a meter of characters a
second, and the line's speed as the relay names it on its frames (`dialup-220` reads
`220 BAUD`). A solid wire is a line with carrier; a broken one has none.

Its feed is the surfaces' own traffic: every `WoprLink` (crt-kit `link.ts`, and calls on a
`WoprSeat`) reports each frame it sends or receives on a `BroadcastChannel`
(crt-kit `traffic.ts`). The reports stay in the browser and never reach the exchange. The
monitor hears every page of the same origin in the same room, panes and popped-out tabs
alike; `/warroom/lines/` is the monitor alone. Nothing lights without a report.

The cabinet's own observe link is not drawn: it is the machine watching itself.

## Builds

`NEXT_PUBLIC_API_URL` names the exchange for minting a room (same origin without it).
`NEXT_PUBLIC_HOME_URL`, `NEXT_PUBLIC_BIGBOARD_URL`, `NEXT_PUBLIC_NORAD_URL` and
`NEXT_PUBLIC_PANEL_URL` move a pane's surface; the home terminal defaults to `/terminal/`,
as realwopr.ai serves it, and `make play` builds this page with `NEXT_PUBLIC_HOME_URL=/`.

Dev: `npm run dev:warroom` (port 3004). The panes need the other surfaces on the same
origin, so look at it under `make play`: `http://localhost:3000/warroom/`.
