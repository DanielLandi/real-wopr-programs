# Credits

Interpretations per catalog slot — several reconstructions of one title
(the engine's docs/games.md §8; see CONTRIBUTING.md "Reinterpret an
existing game"). One line per interpretation, so a new contribution is
one added row.

| Slot | Interpretation | Author |
| --- | --- | --- |
| tictactoe | core | core |
| tictactoe | heuristic | daniel |

Every slot not listed has a single `core` implementation by core.

## Attestation

Sometimes an on-screen line is corroborated by outside documentation before
we build the system behind it. Cited as evidence the line was shown, not as
a design source — see each system's own README for the fidelity boundary.

| System | Line | Source |
| --- | --- | --- |
| umb | `UNION MARINE BANK - SOUTHWEST REGIONAL DATA CENTER` | `mw.rat.bz/wgterm`; Andy Glenn's zompiexx recreation |

## Typeface

The terminal surfaces are set in **WarGames Terminal** (the *Raster* cut), by Michael
Walden: the character set of the film's terminals, transcribed from the film glyph by
glyph, with the fourteen characters the film never shows drawn by him.
<https://mw.rat.bz/wgterm/>

It is licensed **CC BY-NC-SA 4.0**, not under this repository's licence: free to copy,
redistribute and adapt for non-commercial use, with credit and under the same terms. The
file is his own, unmodified (`emulator/web/crt-kit/src/fonts/`, with the notice beside
it). A commercial use of this repository has to replace it; any monospaced face works.

## Map data and libraries

The NORAD wall (`emulator/web/norad-bigboard`) draws real coastlines and borders. The data
is cut down into `app/wall/mapdata.json` by `scripts/build-maps.mjs` and served with the
page; nothing is fetched from a map or font service at run time.

| What | Source | Licence |
| --- | --- | --- |
| World coastlines and country borders (1:110m, 1:50m) | [Natural Earth](https://www.naturalearthdata.com/), via the [`world-atlas`](https://github.com/topojson/world-atlas) package | Public domain (data); ISC (package) |
| US outline and state lines (1:10m) | US Census Bureau cartographic boundary files, via the [`us-atlas`](https://github.com/topojson/us-atlas) package | Public domain (data); ISC (package) |
| Map projections | [`d3-geo`](https://github.com/d3/d3-geo) (and its dependencies `d3-array`, `internmap`) | ISC |
| Building the data file | [`topojson-client`](https://github.com/topojson/topojson-client) (build time only) | ISC |

The wall's lettering is not a font file: it is a stroke font drawn in
`app/wall/strokefont.ts` from the film's frames, under this repository's licence.
