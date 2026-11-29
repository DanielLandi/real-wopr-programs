# Toolchains

Each program builds with the compiler or interpreter for its language. A missing one fails
only the programs written in it: `make play` and `make up` start everything that built, and
say which programs (and which phone numbers) will not answer and what to install. `make build`
prints the same list and exits non-zero, so CI still catches a program that stopped building.

| Language | Programs | Tool | macOS (Homebrew) | Debian / Ubuntu |
|---|---|---|---|---|
| Fortran | the W.O.P.R. (`wopr/`), every game, `norad/` | `gfortran` | `brew install gcc` | `apt install gfortran` |
| Common Lisp | Joshua (`joshua/`) | `sbcl` | `brew install sbcl` | `apt install sbcl` |
| COBOL | Pan Am (`airline`), `reference`, the bank (`umb`) | `cobc` (GnuCOBOL) | `brew install gnucobol` | `apt install gnucobol` |
| C | Pacific Telephone (`pactel`) | `cc` / `gcc` | `xcode-select --install` | `apt install gcc` |
| 6502 assembly | Protovision (`protovision`) | `cl65` + `sim65` (cc65) | `brew install cc65` | `apt install cc65` |
| BASIC | the Seattle school district (`school*`) | `bwbasic` (Bywater BASIC) | no formula (below) | `apt install bwbasic` |

To reach Joshua you need `gfortran` (the W.O.P.R. is Fortran) and, for the period Joshua,
`sbcl`; without `sbcl` a scripted stand-in answers the back door.

The harness that runs them needs **Node.js 23.6 or newer** (it runs TypeScript directly) and
**Python 3.11 or newer**. `make play` checks both before it starts.

**Bywater BASIC on macOS.** It is packaged for Debian and Ubuntu but has no Homebrew formula.
Only the Seattle school district (`(206) 555-0142`) needs it; everything else, the W.O.P.R. and
Joshua included, runs without it. If you want the school on a Mac, build Bywater BASIC
2.20pl2 from source and put `bwbasic` on your `PATH`, or use the Docker image, which has it.
It stands in for the film-era RSTS/E BASIC-PLUS (a documented dialect approximation).

Everything on one Debian box:

```
sudo apt-get update && sudo apt-get install -y gfortran sbcl gnucobol bwbasic cc65 gcc
```
