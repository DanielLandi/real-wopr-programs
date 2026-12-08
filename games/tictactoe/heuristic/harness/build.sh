#!/usr/bin/env bash
# Build the tictactoe game's heuristic interpretation: ../main.f (fixed-
# form FORTRAN 77, copy member ../TTHCOM.INC) linked with the game library
# ../../../lib/woprlib.f (copy member ../../../lib/WOPRCM.INC). The binary
# lands in bin/. Requires gfortran. (Run from anywhere: it cd's to its own dir.)
#
# -std=f95 refuses anything newer than Fortran 95. It also prints
# "Obsolescent feature: Old-style character length" at every CHARACTER*n
# declaration: that is FORTRAN 77's own spelling, which Fortran 95 marked
# obsolescent, and gfortran has no switch to quiet that one warning.
# Any other warning is new and should be fixed.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p bin
gfortran -std=f95 -ffixed-form -fimplicit-none -Wall -O2 -I.. -I../../../lib \
  -o "bin/tictactoe" ../main.f ../../../lib/woprlib.f
echo "built games/tictactoe/heuristic -> harness/bin/tictactoe"
