#!/usr/bin/env bash
# Build the W.O.P.R. executive: ../main.f, ../monitor.f, ../resume.f,
# ../clock.f, ../ending.f and ../screen.f (fixed-form FORTRAN 77, split by
# function: the turn and the request, the monitor's decision, being resumed
# with an answer, the war that runs on and the line clock, the film's ending,
# the answer written; copy members ../*.INC, the strategy and theatre tables
# among them) linked with the SYSTEM/1 service library ../lib/sys1lib.f
# (copy members ../lib/S1EIB.INC and ../lib/S1CTL.INC) and with
# ../lib/chrlib.f, the character routines that library shares with the game
# library (NXTTOK ITOA LENTRM UPCASE). The binary lands in bin/. Requires
# gfortran. (Run from anywhere: it cd's to its own dir.)
#
# -std=f95 refuses anything newer than Fortran 95. Declarations are spelled
# CHARACTER NAME*n, which Fortran 95 does not mark obsolescent, so the build
# prints no warning at all: any warning is new and should be fixed.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p bin
gfortran -std=f95 -ffixed-form -fimplicit-none -Wall -O2 -I.. -I../lib \
  -o "bin/wopr" ../main.f ../monitor.f ../resume.f ../clock.f ../ending.f \
  ../screen.f ../lib/sys1lib.f ../lib/chrlib.f
echo "built wopr -> harness/bin/wopr"
