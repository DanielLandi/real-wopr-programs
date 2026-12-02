# Surface: the NORAD wall (`/bigboard`)

The war room's wall of screens, as one picture: twelve framed screens in two rows (five
large over seven smaller, the lower-centre one wider), the strip of bar lamps and orange
LED readouts between the rows, a DEFCON sign at each end, and the room's consoles in the
dark in front of it. Click a screen to see it large; click again, or Escape, to go back.

It is judged by looking at it next to the film's frames. Keep stills out of the repo.

## What it shows

- **By itself** it plays the film's arc on a loop of about three and a half minutes
  (`app/wall/show.ts`): a quiet wall at DEFCON 5, sub-launch and launch detection, the
  attack with DEFCON falling, the launch code locking in on the lower-centre screen
  through the tic-tac-toe, the found code blinking, a dark second, the strategies played
  out on the maps (the first ones slowly enough to watch each strike fly and land, then
  faster and faster) ending in `WINNER:  NONE`, the closing lines on navy.
- **With a live game in the room** it follows the game instead: DEFCON, missile tracks,
  impacts, ships and aircraft come from the `GTW-FEED` the room hub relays, and the code
  locks by DEFCON with the same table as the cabinet panel. When the game reaches NO-WIN
  the wall plays the sweep and the closing lines, then goes back to its loop. A finished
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
- The consoles in front of the wall are set dressing: shapes, not the film's consoles.
- The order the code's characters lock in is ours, chosen so that the film's one legible
  mid-crack frame (`CP_1_04___`) is a state the wall passes through.

Dev: `npm run dev -w @real-wopr/norad-bigboard` (port 3002). The static export lands in
`out/` and is served under `/bigboard`.
