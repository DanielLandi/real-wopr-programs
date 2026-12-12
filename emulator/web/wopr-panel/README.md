# Surface — the W.O.P.R.

The machine itself, in its computer room (film-baseline S11/S13/S14): the cabinet, its
lamps stepping, and the readout in its tower window. The page is the machine, drawn with
three.js from the model built by [`model/`](./model/). There is no dashboard.

Observe-only, like the Big Board: on load it opens a session, sends `OBSERVE GTW`, and
follows what the bridge relays about the room: the game's `GTW-FEED` state, the
terminal's `WOPR-SCENE` ending, and `WOPR-STATUS`, what the machine is doing
([`app/feed.ts`](./app/feed.ts); `emulator/node/app/machinestatus.py`): the program the
terminal is in, how many period programs have run for the room, and how many run and
wait on the exchange.

With a status, the slot panels step once for every program run (twice a second when none
runs) in four of the sixteen patterns, chosen by the program: the front door, Joshua,
Global Thermonuclear War, or tic-tac-toe and the other games. They fill as the exchange
gets busy. During a war the bars at the tower window's edges are the two arsenals (two
warheads a lamp, the United States on the left), and the two clusters in the window light
for each side's missiles in the air; in the ending the clusters are the board, X on the
left, O on the right, and the lamps step once for each position and strategy played. An
exchange that sends no status gets the table below as it was: sixteen patterns on a timer
and a dark readout between wars.

| In the room | The lamps | The readout | The camera |
| --- | --- | --- | --- |
| Nothing, or a game chosen and not begun | Sixteen looping patterns, six steps a second; with a status, the program's patterns, a step a run | Dark; with a status, the program's name (`FRONT DOOR`, `JOSHUA`, a game's title) | The film's three-quarter view of the whole machine |
| War running, DEFCON 4 to 2 | Fill and quicken at each step down | Lights, its box draws on, then `GAME` / `TIME REMAINING` / the time to first impact, seconds counting | Moves in until the countdown can be read |
| DEFCON 1 | Twelve steps a second | The launch code, ten characters: as many as the game says it has found (`CODE`, nine by now) resolve one every 0.8 s, the last keeps spinning | Moves in on the readout |
| The war is over (`NO-WIN`) | Faster again | The last character falls; `CPE1704TKS` stands until the terminal plays the ending | Back out to the whole machine |
| The ending: tic-tac-toe, the sweep | The same | The board as the terminal plays it; then each `STRATEGY:` and its `WINNER:` `NONE`; then `WINNER:  NONE` alone | In on the readout |
| The screens go dark | Stop where they are | Dark | Stays |
| The professor answers | Idle again | `A STRANGE GAME.` / `THE ONLY` / `WINNING MOVE IS` / `NOT TO PLAY.`, typed on | Stays, then back out |

If nobody is at the terminal to set the ending off within 90 seconds, the machine plays
its own: nine games of real minimax self-play ([`app/selfplay.ts`](./app/selfplay.ts),
every one a draw), a short sweep, the verdict, the dark and the closing lines.

`RUN DEMO` (bottom left, the page's only control) plays a few seconds each at the front
door, with Joshua and in the game, then a war and that ending, in about a minute and a
half with no backend ([`app/demo.ts`](./app/demo.ts)). `?demo=40` starts it forty seconds
in, to look at one part of it.

Dragging (one finger on a phone) walks the camera round the machine, all the way round and
as many times as you like: a drag across the whole picture is half a turn, and up and down
goes from knee height to looking down on the lids. The wheel or a pinch moves in and out,
and the scene still moves the camera in and out by itself as a game goes on, keeping the
visitor's turn. Within a small arc of the scene's own view the camera swings about what
that view looks at, as a head does; past it, it lets go and walks round the cabinet's
middle, far enough out to clear it, coming in (and widening the lens to match) where the
racks, the walls or the ceiling are nearer, and stepping up over the handrail on the right.
[`app/camera.ts`](./app/camera.ts) has the walk; its tests check that for any turn, tilt
and zoom the camera is outside the cabinet and the handrail, inside the room, and never
jumps.

Lamps are on or off and change in steps, never fades. Everything that looks random derives
from a deterministic hash of position and step (no `Math.random`).

## See it

```bash
make play                      # from the pack root; prints the port it took
```

Open `http://localhost:3000/panel/` beside the terminal at `http://localhost:3000/`, dial
`399-2364`, log on as `Joshua` and start Global Thermonuclear War; or type
`new tictactoe`, then `0`. The machine follows the same game the wall at `/bigboard/`
does.

To see the terminal play a war's ending and the machine follow it, put both pages in a
room (`?room=PANEL3` on each). With no room the exchange does not tell the executive that
a war the room's clock finished has ended, the player's next line gets
`NO GAME IN PROGRESS.`, and the machine plays its own ending after its 90 seconds.
Tic-tac-toe with `0` players needs no room.

Without an exchange: `cd emulator/web && npm ci && npm run dev:panel`, open
`http://localhost:3003/panel/`, press `RUN DEMO`. `next dev` writes an `AGENTS.md` here;
do not commit it.

## Where it departs from the film

- The film never shows where the cabinet's countdown readout sits; here it is in the tower
  window, in place of the LED matrix between the two lamp clusters.
- The film resolves the launch code on the war room's big board, in a thin vector face, and
  plays the ending on the wall and on David's screen. This page shows only the machine, so
  all of it is on the machine's readout, in the readout's own dots.
- The exchange's war lasts about a minute and tells the time to impact in whole minutes
  every 2.5 s. The readout counts the seconds off between messages, as the film's does,
  and jumps when the next message comes.
- The lamps stop while the screens are dark. The film does not show the machine then.
- The room is a reconstruction from two wide frames, and it is empty of people.

## What still gives it away

- The picture is in focus from the lamps to the far wall. The film's close shots, and the
  site's renders of this model, have shallow depth of field.
- Nothing moves but the lamps, the readout and the camera. The film's shot of the lamp
  slot is a fast orbit with the lamps streaking in the brushed shelf; here the shelf's
  glow is baked from one lamp pattern and does not follow the lamps.
- The glazed partition and the doors have nothing behind them. The page puts a dim mirror
  in each, so they read as dark glass reflecting the room, but nobody is in the room and
  nothing is beyond it.
- The machine's right end, facing the dark glass, is still baked a little darker than its
  left end (a dim fill in the bake stands in for the room's light sent back onto it), so
  from close and low it is the darkest grey on the cabinet.
- The lamps are flat discs with a glow around them. Close to, the film's are bulbs behind
  lenses.
- The paint's light is baked at 1024 texels for the whole cabinet, about 5 mm a texel:
  soft at the edges of the tower window when the camera is on the readout. It is baked at
  1,024 samples; faint seams a few texels wide remain on the lid fronts close to.

## Not done

- **A real phone.** Only a 390×844 viewport in desktop Chrome has been tried. Frame rate,
  memory (two 2048² maps for the cabinet, two for the room) and touch on an actual phone
  are unknown.
- **The site repo's copy of `/panel/`** is not rebuilt.
- **The light map's UV layout** still spends three quarters of the map on faces that get
  no light at all; leaving them out would give the lit faces three or four times the
  texels. That is a change to `bake_body` in `model/build_wopr.py`, and to all
  three maps together.
- **A real phone** has not run the two glass mirrors: each is one more drawing of the room
  while its pane is in the picture (the partition is, from the scene's own view).

## How it is drawn

Nothing casts light at run time. The room's light was path-traced when the model was
built: `public/room.glb` carries the room with its lit colour baked in, and
`public/wopr-light.webp` is the room's light on the cabinet, which `public/wopr.glb`'s
paint multiplies. What moves is cheap: a 32×52 texture with one texel per lamp, a 256×144
texture of readout dots, a bloom pass, a grade pass (contrast, a little grain, darker
corners) and the camera.

The readout is part of the model. Its module stands in the tower window: a dark bezel held
by four screws, which is the cabinet's own paint and was baked with it, so the room's light
and the bezel's shadow are on it; a field behind it, the node `readout`, which the page
draws the dots on (its UVs run 0 to 1 across it, as wide as 256 dots and as tall as 144);
and a pane of glass in front, the node `readout_glass`, of which the page draws only the
room's reflection. [`app/model.test.mjs`](./app/model.test.mjs) checks that the two nodes
are there, that the field is where the camera looks for it, and that its dots come out
square.

| File | What |
| --- | --- |
| [`app/page.tsx`](./app/page.tsx) | The link to the exchange. |
| [`app/demo.ts`](./app/demo.ts) | The demo: what the exchange would send, by the second. |
| [`app/ending.ts`](./app/ending.ts) | What is going on in the room: idle, a war, a war just ended, the ending beat by beat. |
| [`app/machine.ts`](./app/machine.ts) | What the machine shows for it: lamps, readout, camera. |
| [`app/cabinet.ts`](./app/cabinet.ts) | The scene: model, lamps, readout, camera. Browser only. |
| [`app/camera.ts`](./app/camera.ts) | Where the camera stands: the scene's three stations and the walk round the machine. |
| [`app/lamps.ts`](./app/lamps.ts), [`app/lampdata.ts`](./app/lampdata.ts) | Which lamps burn at a step. `lampdata.ts` is generated from the model's lamp atlas. |
| [`app/readout.ts`](./app/readout.ts), [`app/font5x7.ts`](./app/font5x7.ts) | The readout as a grid of dots. |
| [`app/lockin.ts`](./app/lockin.ts) | What the feed means for the code and the lamps. |
| [`tools/pack-model.mjs`](./tools/pack-model.mjs) | Makes the three model files in `public/` from `model/`'s build. |
| `public/wopr-still.jpg` | A still of the page, shown while the model loads and where WebGL is missing. |

The model files come from [`model/build_wopr.py`](./model/build_wopr.py) (`--web`;
[`model/README.md`](./model/README.md) has the rebuild commands), which writes into
`model/build/` (gitignored), packed for the page:

```bash
(cd model && blender --background --factory-startup --python build_wopr.py -- --web)
node tools/pack-model.mjs              # reads model/build/
```

That gives the two models Meshopt geometry and WebP maps (glTF Transform, fetched by
`npx` the first time) and smooths and pads the light map. `public/` weighs 1.06 MB
(`wopr.glb` 709 KB, `room.glb` 201 KB, the light map 51 KB, the still 75 KB); as Blender
writes them the three model files are 4.0 MB. The light map comes from the 1,024-sample
bake; the smoothing still takes off what grain is left.

Static export lands in `out/`, served under `/panel` (deployment.md D3).

## Inside the machine (`/panel/inside/`)

A second page, reached from `LOOK INSIDE` on the cabinet page (shown, like `RUN DEMO`,
while the machine is idle): the W.O.P.R. taken apart as a maintenance manual's exploded
figure, in three.js. The film never opens the machine, so only part 1 (the enclosure) is
on screen in it. The other fourteen are a reading of what such a machine held, kept to
hardware that was shipping or had been shown in public by the middle of 1983; the page
calls itself a fun fictional exercise and leaves it at that. Where a part's callout ties it to this homage (the 157 strategies,
Joshua's Lisp, the code's ten characters, 311 399 2364 at 600 baud) the tie is a fact
about the programs in this repository.

One control takes it apart, from the cabinet as the film shows it to cards out of their
cages: the slider, or the wheel over the figure. Drag walks round it, as on the cabinet
page. A pinch (two fingers on a phone, a trackpad's pinch, Ctrl or Cmd with the wheel),
the `−` and `+` buttons beside the slider and the `-` and `+` keys zoom: the picture is
enlarged from where the camera stands, up to eight times, about the pointer or the pinch,
or towards the picked part when a button or key does it. Two fingers carried across, or a
drag with Shift held, move a zoomed picture, never off the figure. A wide screen fits the
whole figure at 1 and goes no further out; a phone fits the assemblies and the covers
lifted over them, lets the covers taken off sideways run off its edges, and zooms out to
0.5, where they are all in the picture. One line near the slider says so until the
visitor first moves something. A part is picked on the figure, by its index number, or in
the parts list (the list is the keyboard's way in); `Esc` puts it back. A picked part is
lit and the rest dimmed, and it stays behind whatever stands in front of it. A part that
the opening view hides carries the side it is seen from (`view` in `parts.ts`), and picking
it turns the figure there; letting go turns it back. Sliding the machine fully shut lets
go of a part behind the covers (its entry closes, the view goes back to where the page
opens, the address loses `part=`): a shut machine is the cabinet as the film shows it.
The enclosure, the lamp panels and the display show on the shut machine and stay picked. Fully apart, no cover stands in front of an assembly
from the opening view (`inside.test.mjs` checks the outlines). The page needs no exchange. With `?room=` it also watches the room, as the cabinet page does:
the lamp panels step as the machine's do, the part doing the work is marked in the list,
and the code search unit shows as many characters as the war has found.

The address carries the view, so a picture of any state can be taken:

```
/panel/inside/?explode=0.6&part=code-search&turn=0.4&tilt=0.1&zoom=1.5
```

`explode` 0 to 1; `part` an id from `app/inside/parts.ts` (alone, it opens the machine far
enough to show that part); `turn` and `tilt` in radians from the opening view; `zoom` 1 as
framed, up to 8; `at` the point of the machine a zoomed picture heads for, three numbers
in the cabinet's metres (`at=1.2+0.4+0.9`), written once the visitor has pointed at one
or moved the picture.

| File | What |
| --- | --- |
| [`app/inside/parts.ts`](./app/inside/parts.ts) | The parts list: number, name, the 1983 technology, the callout, where each piece sits in the cabinet and how it comes away. |
| [`app/inside/explode.ts`](./app/inside/explode.ts) | Where every piece is for a position of the control, where the camera stands, and the address. |
| [`app/inside/labels.ts`](./app/inside/labels.ts) | Where the index numbers go. |
| [`app/inside/working.ts`](./app/inside/working.ts), [`app/inside/live.ts`](./app/inside/live.ts) | Which part is at work for what the room says. |
| [`app/inside/innards.ts`](./app/inside/innards.ts), [`app/inside/kit.ts`](./app/inside/kit.ts), [`app/inside/boards.ts`](./app/inside/boards.ts) | Everything behind the skins, built in the browser: frame, cages, cards, drives, bus bars, pipes. The circuit boards are painted on canvases. Nothing is downloaded for them. |
| [`app/inside/scene.ts`](./app/inside/scene.ts) | The scene: skins, insides, light, the picked part lit where it shows, index numbers. Browser only. |
| [`tools/pack-inside.mjs`](./tools/pack-inside.mjs) | Makes `public/wopr-skins.glb` (360 KB) from `model/`'s build. |

The skins are the cabinet page's own model, cut open:
[`model/build_inside.py`](./model/build_inside.py) imports `build_wopr.py`, builds the same cabinet, and writes its
lids, hood, spine, skirts, end caps, lamp panels and window as separate hollow parts with
flat materials. The window carries the readout's module (bezel, screws, dark field) that
`wopr.glb` has there. When the cabinet changes, run both again:

```bash
(cd model && blender --background --factory-startup --python build_inside.py)
node tools/pack-inside.mjs             # reads model/build/
```

Unlike the cabinet page, this one is lit at run time (one key light with a shadow, a rim
light, a studio environment), because the pieces move. The next export has
`trailingSlash` on so that the page is `out/inside/index.html`.
