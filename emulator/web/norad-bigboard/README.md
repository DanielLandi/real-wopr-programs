# Surface: the NORAD wall (`/bigboard`)

The war room's wall of screens, as one picture: twelve framed screens in two rows (five
large over seven smaller, the lower-centre one wider), the strip of bar lamps and orange
LED readouts between the rows, a DEFCON sign at each end, and the room's consoles in the
dark in front of it. Click a screen to see it large; click again, or Escape, to go back.

It is judged by looking at it next to the film's frames. Keep stills out of the repo.

## What it shows

- **By itself** it plays the film's arc on a loop of a little under four minutes
  (`app/wall/show.ts`): a quiet wall at DEFCON 5, sub-launch and launch detection, the
  attack with DEFCON falling, the launch code locking in on the lower-centre screen
  through the tic-tac-toe, the found code blinking, a dark second, the strategies played
  out on the maps (the first ones slowly enough to watch each strike fly and land, then
  faster and faster) ending in `WINNER:  NONE`, the closing lines on navy.
- **With a live game in the room** it follows the game instead: DEFCON, missile tracks,
  impacts, ships and aircraft come from the `GTW-FEED` the room hub relays, and so does how
  much of the code is found (the game's `CODE`: never all ten until the war is over, the
  same count the cabinet panel reads). When the game reaches NO-WIN
  the wall plays the terminal's ending (the tic-tac-toe, when the terminal plays it first,
  then the sweep and the closing lines), then goes back to its loop. A finished
  game keeps being relayed for ever, so NO-WIN on its own never takes the wall over.

Wire path, unchanged: `app/useGtwFeed.ts` opens a `norad-bigboard` session, sends
`OBSERVE GTW` and hands complete messages to `app/feed.ts`, the one module that knows the
feed's shape. `liveShow()` in `app/wall/show.ts` is the only reader of a parsed feed.

`/bigboard/tracks/` is the older tabular readout of the same feed, left as it was.

## How it is drawn

| File | What it is |
| --- | --- |
| `app/wall/geometry.ts` | Where the screens, strip and signs sit; the wall scales as one picture |
| `app/wall/show.ts` | The loop, the live mapping, and what each of the twelve screens shows |
| `app/wall/draw.ts` | Canvas drawing: maps, tracks, blooms, lettering, strip, signs, the room |
| `public/plates/room.webp` | Optional photograph of the room in front of the wall (below) |
| `app/wall/strokefont.ts` | The lettering: a monoline stroke font on a 4 x 6 grid, drawn here |
| `app/wall/places.ts` | Installations and cities, by longitude and latitude |
| `app/wall/mapdata.json` | Coastlines and borders, built by `scripts/build-maps.mjs` |

Maps are real: Natural Earth coastlines and borders, US Census state lines, projected in
the browser with `d3-geo`. The film's maps are cylindrical (a Mercator here) except the
polar one (azimuthal equidistant on the North Pole). The USSR is the merged outline of the
fifteen republics. Rebuild the data with `node scripts/build-maps.mjs` after changing what
a screen needs; the output is committed. Credits and licences: `CREDITS.md` at the repo
root.

To look at one moment: `?t=<seconds>` holds the loop there, `?from=<seconds>` starts it
there, `?screen=<0-11>` opens a screen large (0-4 the upper row, 5-11 the lower).

## The room in front of the wall

The consoles, desks and chairs under the wall are a picture when there is one and code
when there is not.

- **With `public/plates/room.webp`** the build sets the page to load it, and the wall hangs
  it from its foot at the wall's width (`drawRoomPlate`). The plate is one wide image
  (about 3:1; 4000 pixels wide covers a 2000-pixel window at 2x) of the console rows seen
  from behind, with nothing above the consoles, and alpha fading its top and bottom edges
  into the page's dark. It replaces everything `drawRoom` draws.
- **Without it**, or if it fails to load, `drawRoom` draws the room as before: dark console
  shapes with green CRTs, lamp panels and a few seated figures. Nothing in either version
  follows the feed; the room is set dressing.

`?plate=<name>` shows `public/plates/<name>.webp` instead, to compare candidates, and
`?plate=none` shows the drawn room. Only `public/plates/room.webp` is committed; other
candidates in that folder are ignored by git. `make play` rebuilds the wall when a plate is
added or replaced; after removing one, run `tools/terminal.sh --force`.

The committed `room.webp` (chosen by the owner, 2026-12-02) is an original picture: an
empty early-1980s command post, generated with an image model from the written
description in `room-plate.md` alone. No film frame, crop or earlier plate was given to the
model. A plate derived from the film's frames is never committed.

## Where it is not the film

The film's wall was 16 mm film of HP vector displays, shot through colour filters and
rear-projected. This is a browser canvas.

- The real wall curves; this one is flat and seen square-on.
- Glow is a canvas shadow, not film halation; blooms are flat discs without film grain.
- The lower-row text screens were raster video; here they use the stroke font, recoloured.
- The lettering was drawn from the frames. Proportions follow them; individual glyphs are
  our reading of small, soft images.
- The status lines are the film's where a frame is legible and in the same dialect where
  it is not. NORAD sector boundaries and the strip's labels are read off stills.
- Installation dots on the Soviet screens are a seeded scatter, not real sites. Named
  bases, missile fields and rocket divisions are at their real places.
- The film's regional screens carry rivers and roads; these carry coast, state lines and
  bases only.
- The consoles in front of the wall are set dressing: a picture of consoles like the
  film's when a plate is present, drawn shapes when it is not. Neither is a film frame.
- The order the code's characters lock in is ours, chosen so that the film's one legible
  mid-crack frame (`CP_1_04___`) is a state the wall passes through.

Dev: `npm run dev -w @real-wopr/norad-bigboard` (port 3002). The static export lands in
`out/` and is served under `/bigboard`.
