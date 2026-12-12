# W.O.P.R. cabinet — 3D model

The source of the cabinet `/panel/` draws: a model of the W.O.P.R. prop from
*WarGames* (1983), generated entirely by Blender Python. Nothing is traced or
scanned, and no film frame or reference photo is stored in this repository.

| File | What it is |
| --- | --- |
| `build_wopr.py` | The generator. Builds the whole scene from an empty file: cabinet, room, lights, cameras, the lamp and readout animation. The dimensions are constants at the top. |
| `build_inside.py` | The same cabinet cut into the skins a fitter would lift off, for `/panel/inside/`. Imports `build_wopr.py`. |
| `build/` | Everything the two scripts write. Gitignored. |

What `build/` gets:

| File | What it is |
| --- | --- |
| `wopr.blend` | The built scene. |
| `wopr.glb` | The cabinet alone for the web, origin at the centre of the footprint on the floor, front facing +Z, wear baked in. See "Web model". |
| `textures/` | `lamp_atlas.png` and `lamp_atlas.json` (the lamp states and their layout), `wopr_body_color.jpg` and `wopr_body_orm.jpg` (the baked maps). All are also embedded in `wopr.glb`. |
| `web/` | With `--web`: `room.glb` and `wopr-light.jpg`, the room's light baked for the page. `build_inside.py` writes `wopr-skins.glb` here. |
| `renders/` | Stills and video, when asked for (below). |

## Rebuild

Written for Blender 5.3 (`blender --version`), Cycles on the GPU (Metal). The
page's three model files and the skins, from this folder:

```bash
blender --background --factory-startup --python build_wopr.py -- --web   # about 15 minutes
blender --background --factory-startup --python build_inside.py          # a few seconds
cd .. && node tools/pack-model.mjs && node tools/pack-inside.mjs          # into public/
```

`--web` bakes the room's light for the page: `web/room.glb` is the room with
its lit colour baked in, and `web/wopr-light.jpg` is the room's light on the
cabinet, laid out like `wopr.glb`'s own textures. Both are stored at half
brightness (`WEB_ROOM_SCALE`, `WEB_LIGHT_SCALE`); the page divides by the same
numbers. The bakes take 1,024 samples a texel (128 left the light blotchy once
denoised); `--web-samples 32` bakes in about a minute, blotchy, to try
something out. `tools/pack-model.mjs` gives the models Meshopt geometry and
WebP maps and smooths the light map; `tools/pack-inside.mjs` packs the skins.

Without `--web` the build writes `wopr.blend` and `wopr.glb` in under a
minute. `--no-save` writes neither; `--wear X` scales all the wear (0 is
factory fresh).

### Stills and video

Nothing rendered is kept. To look at the model outside the page, render
stills into `build/renders/` (`--out DIR` sends them elsewhere):

```bash
blender --background --factory-startup --python build_wopr.py -- --no-save --render hero
blender --background --factory-startup --python build_wopr.py -- --no-save --render all       # seven views, about 5 minutes
blender --background --factory-startup --python build_wopr.py -- --no-save --render hero,front --samples 64 --scale 50
```

The views are `hero`, `front`, `side`, `detail`, `tower`, `back`, `clay` and
`display` (the readout at the end of the film move; not in `all`). `--video
drift` renders an eight-second loop round the hero position and `--video film`
a fourteen-second move that runs along the lamp slot, pulls back to the whole
machine in a dim room and goes in on the readout; each takes most of an hour.
`--film-stills 1,62,187,336` renders single frames of that move. The first
render after a Blender install or update spends up to ten more minutes
compiling GPU kernels.

### What comes out the same

The build is seeded (`SEED = 1983`). The geometry, the lamp atlas, the baked
colour map, the cabinet's light map and the skins come out byte-identical from
one run to the next. The baked roughness map does not quite (its edge mask is
ray-traced), nor does the room's bake, so packed `wopr.glb` and `room.glb`
differ from run to run by well under one level of 255 on average. Nor is
`wopr.blend` (timestamps).

The lettering is set in Arial Bold from the macOS system fonts and converted
to mesh. Without it the script falls back to Liberation Sans Bold, DejaVu Sans
Bold, then Blender's built-in font, and the letter shapes change.

## What it is based on

The film's frames are the authority; photos of the surviving prop (a 2012
auction) and of fan replicas fill in what the frames do not show. Where they
disagree the model follows the film: the lid is thicker than the slot, and the
prop reads `Operation`. The rear half mirrors the front (lid, slot, lamp
panel, hatches), as frames of the film's low orbit of the slot show; the rear
tower face and the hatch box under it are assumed. The countdown readout is a
separate display in the film and its place on the cabinet is never shown:
here it stands in the tower window, where the film has a small LED matrix.

## Dimensions

Derived from proportions in the references, anchored on a standing adult.
None is a measurement of the prop. Axes: X = length (left to right seen from
the front), Y = depth (front face at Y = 0), Z = up, floor at Z = 0, metres.

| | Value | Basis |
| --- | --- | --- |
| Tower height | 1.42 m | shoulder height of the airman standing at it |
| Length | 2.65 m | 1.83–1.91 × height in two front views |
| Depth | 1.52 m | two mirrored halves of 0.76 m; the auctioned front half is 0.7–0.8 m deep |
| Lower body top | 0.72 m | half the tower height in the front views |
| Slot | 0.775–0.955 m | 0.18 m tall |
| Lid top | 1.165 m | 0.80–0.83 of tower height; lid 0.21 m thick |
| Tall band behind lid | 1.30 m | about 0.14 m above the lid in the film frame |
| Left section : tower : right block | 1.66 : 0.74 : 0.25 m | 61–62 % / 28–30 % / 10–12 % of the length |
| Hatch | 0.51 × 0.47 m (0.54 m wide under the tower) | 0.19–0.20 of the length |
| Tower window | 0.54 × 0.25 m | front photo of the prop |
| `WOPR` capital height | 0.083 m, 0.46 m wide | close-up photo of the prop |
| Plinth | 0.10 m high, 0.05 m inset | replica photos |
| Lamps | 9.8 mm and 15.6 mm lenses at 14.5 mm and 19.5 mm pitch | sized to fit the slot |

There are 1,649 lamps: 754 in each slot and 141 in the tower window.

## Lamps

Every lamp is part of one mesh and one material. Each lamp's faces all map to
the centre of one texel of `lamp_atlas.png`, and that texel is the lamp's
emission colour, so the lit state of the machine is a 32-pixel-wide image.

- The atlas is 32 × 832: 16 frames of 52 rows stacked top to bottom. Lamp `i`
  in frame `f` is at column `i % 32`, row `f * 52 + i // 32`.
- Frame `f` is shown by shifting the emission UV by `-f / 16` in V. Every
  lamp's sequence has a period of 1, 2, 4, 8 or 16 frames, so the loop has no
  seam. `lamp_atlas.json` gives each lamp's group and colour;
  `app/lampdata.ts` is generated from it.
- The atlas must be sampled nearest, without mipmaps; the `.glb`'s sampler
  says so. The emission strength is `KHR_materials_emissive_strength` (6).

## Web model

`wopr.glb` has three nodes. `WOPR` is the cabinet, with two materials:
`wopr_lamps` is every lamp, lit from the atlas, and `wopr_body` is the rest
with its wear baked into two 2048 × 2048 JPEGs: colour, and roughness in green
with metalness in blue (glTF's layout).

- The tower window carries the readout's module (`build_web_display`), sized
  so its field holds the page's grid of 256 × 144 dots (`WEB_DISPLAY_DOTS`).
  Its bezel and four screws are part of `wopr_body` and baked with it; the LED
  matrix plate behind it is left out. The field is the node `readout`, a quad
  with UVs 0 to 1 across it and a plain dark material: the page draws the
  readout on it. `readout_glass`, 5 mm in front, is the pane over it.
- The body is unwrapped automatically and baked in Cycles from the procedural
  materials the renders use, so the chips, scrapes and dust are where the
  renders show them. glTF has no coat, so the baked roughness is scaled by
  0.85 to stand in for it; the shelf's anisotropy is not carried.
- The room, the papers on the lid and the fill lights are not in the file.

The light map still spends most of its texels on faces no light reaches; a UV
layout that left those out would sharpen it and has not been done.

## Skins

`build_inside.py` writes `web/wopr-skins.glb`: the cabinet cut into named,
hollow parts with flat materials and no textures (`lid_front`, `lid_rear`,
`spine`, `hood`, `end_left`, `end_right`, `skirt_front`, `skirt_rear`,
`tray_front`, `tray_rear`, `panel_front`, `panel_rear`, `window`, `plinth`).
The page finds them by name. Lamp faces carry one UV per lamp, the texel of the
page's 32 × 52 lamp texture. The window carries the readout's module, as in
`wopr.glb`.

## Known gaps

- The rear tower face and the rear hatch box are assumed. The right end has
  no detail. No louvred box on top, no seams on the tower's sides.
- The tower window is a stepped recess; the prop's has sloped reveals and a
  projecting sill.
- Slot label strips are blank. The lamp layout matches the references in kind
  (bands, blocks, colours), not lamp for lamp, and the blink pattern is
  invented.
- Arial Bold stands in for the prop's typeface.
- The paint colour is judged from dim film frames and sunlit photos of a
  weathered prop, which do not agree closely.

## Sources

Reference images were viewed from a scratch folder outside the repository.

- The RPF, "WOPR: War Games" (film frames, a fan CAD reconstruction):
  <https://www.therpf.com/forums/threads/wopr-war-games.353494/>
- The RPF, "Rebuilding W.O.P.R." (size estimates):
  <https://www.therpf.com/forums/threads/rebuilding-w-o-p-r.249116/>
- Premiere Props auction lot, 2012:
  <https://www.icollector.com/War-Games-Original-WOPR-Computer_i13855776>
- Raspberry Pi, "We made our own WOPR for Pi Towers":
  <https://www.raspberrypi.com/news/we-made-our-own-wopr-for-pi-towers/>
- Hackaday.io, "Wargames WOPR prop PCB":
  <https://hackaday.io/project/188198-wargames-wopr-prop-pcb>
- "WarGames (1983) | Behind the Scenes", the 2007 DVD featurettes:
  <https://archive.org/details/youtube-5g4EdnMcDzg>
- WarGames trailer, 1080p: <https://archive.org/details/wargames_202108>
