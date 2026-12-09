#!/usr/bin/env bash
# Build the gtw game: ../main.f, ../war.f and ../screen.f (fixed-form
# FORTRAN 77, split by concern: the turn and the frame, the typed lines and
# the war, the display and the feed; copy members ../GTWCOM.INC and
# ../GTWTBL.INC) linked with the game library ../../lib/woprlib.f (copy
# member ../../lib/WOPRCM.INC). The binary lands in bin/. Requires gfortran.
# (Run from anywhere: it cd's to its own dir.)
# The character routines the game library shares with the SYSTEM/1 library
# (NXTTOK ITOA LENTRM UPCASE) come from ../../../wopr/lib/chrlib.f.
#
# -std=f95 refuses anything newer than Fortran 95. The build is silent:
# character lengths are written on the names (CHARACTER S*8), FORTRAN 77's
# other spelling, because gfortran warns "Old-style character length" at
# every CHARACTER*8 S and has no switch to quiet that one warning. Any
# warning is new and should be fixed.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p bin
gfortran -std=f95 -ffixed-form -fimplicit-none -Wall -O2 -I.. -I../../lib \
  -o "bin/gtw" ../main.f ../war.f ../screen.f ../../lib/woprlib.f \
  ../../../wopr/lib/chrlib.f
echo "built games/gtw -> harness/bin/gtw"
