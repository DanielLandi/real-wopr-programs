#!/usr/bin/env bash
# Build the gin-rummy game: fixed-form FORTRAN 77 in three files, ../main.f
# (the frame and the play), ../meld.f (the meld solver and the layoffs) and
# ../cards.f (the card and hand services), with copy members ../GINPRM.INC,
# ../GINCOM.INC and ../MELDCM.INC, linked with the game library
# ../../lib/woprlib.f (copy member ../../lib/WOPRCM.INC). The binary lands in
# bin/. Requires gfortran. (Run from anywhere: it cd's to its own dir.)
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
  -o "bin/gin-rummy" ../main.f ../meld.f ../cards.f ../../lib/woprlib.f
echo "built games/gin-rummy -> harness/bin/gin-rummy"
