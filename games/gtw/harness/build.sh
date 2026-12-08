#!/usr/bin/env bash
# Build the gtw game: ../main.f, ../war.f and ../screen.f (fixed-form
# FORTRAN 77, split by concern: the turn and the frame, the typed lines and
# the war, the display and the feed; copy members ../GTWCOM.INC and
# ../GTWTBL.INC) linked with the game library ../../lib/woprlib.f (copy
# member ../../lib/WOPRCM.INC). The binary lands in bin/. Requires gfortran.
# (Run from anywhere: it cd's to its own dir.)
#
# -std=f95 refuses anything newer than Fortran 95. It also prints
# "Obsolescent feature: Old-style character length" at every CHARACTER*n
# declaration: that is FORTRAN 77's own spelling, which Fortran 95 marked
# obsolescent, and gfortran has no switch to quiet that one warning.
# Any other warning is new and should be fixed.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p bin
gfortran -std=f95 -ffixed-form -fimplicit-none -Wall -O2 -I.. -I../../lib \
  -o "bin/gtw" ../main.f ../war.f ../screen.f ../../lib/woprlib.f
echo "built games/gtw -> harness/bin/gtw"
