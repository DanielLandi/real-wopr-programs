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
