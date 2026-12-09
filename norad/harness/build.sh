#!/usr/bin/env bash
# Build the NORAD operations console: ../main.f and ../readout.f (fixed-form
# FORTRAN 77, split by function: the turn, the line typed and the response;
# the instruments, SITREP and the answers to the console's calls; copy members
# ../NOR*.INC) linked with the SYSTEM/1 service library it shares with the
# executive, ../../wopr/lib/sys1lib.f (copy members ../../wopr/lib/S1EIB.INC
# and S1CTL.INC), and with ../../wopr/lib/chrlib.f, the character routines
# that library shares with the game library (NXTTOK ITOA LENTRM UPCASE). The
# binary lands in bin/. Requires gfortran. (Run from anywhere: it cd's to its
# own dir.)
#
# -std=f95 refuses anything newer than Fortran 95. Declarations are spelled
# CHARACTER NAME*n, which Fortran 95 does not mark obsolescent, so the build
# prints no warning at all: any warning is new and should be fixed.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p bin
gfortran -std=f95 -ffixed-form -fimplicit-none -Wall -O2 -I.. -I../../wopr/lib \
  -o "bin/norad" ../main.f ../readout.f ../../wopr/lib/sys1lib.f \
  ../../wopr/lib/chrlib.f
echo "built norad -> harness/bin/norad"
