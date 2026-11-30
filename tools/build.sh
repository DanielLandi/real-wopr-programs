#!/usr/bin/env bash
# Build every program in the pack by running each program's harness/build.sh.
# Each program is self-contained; a missing toolchain fails only that program.
#
# Which directories hold programs is read off pack.json (tools/categories.sh),
# not listed here. Within a category, a harness may sit at any depth the pack
# contract uses: <cat>/harness (joshua, wopr), <cat>/<id>/harness (games,
# systems), <cat>/<id>/<interpretation>/harness (tictactoe). Bounded to the
# declared categories, so a non-program directory like emulator/ is never swept in.
#
#   tools/build.sh                # exit 1 if any program failed to build
#   tools/build.sh --keep-going   # exit 0 anyway: `make up` / `make play` start
#                                 # whatever built (tools/missing.py says what did not)
#
# Without --keep-going it ends with the tools/missing.py report: which programs
# will not answer, which phone numbers that silences, and what to install.
set -uo pipefail
keep_going=""
[ "${1:-}" = "--keep-going" ] && keep_going=1
cd "$(dirname "$0")/.."
cats=()
while IFS= read -r c; do [ -n "$c" ] && cats+=("$c"); done < <(tools/categories.sh)
[ ${#cats[@]} -gt 0 ] || { echo "build: pack.json declares no categories" >&2; exit 2; }
fail=0
shopt -s nullglob
for c in "${cats[@]}"; do
  for h in "$c/harness" "$c"/*/harness "$c"/*/*/harness; do
    [ -x "$h/build.sh" ] || continue
    if ! "$h/build.sh"; then echo "BUILD FAILED: $h/build.sh" >&2; fail=1; fi
  done
done
# --keep-going is how `make up`/`play`/`host` call this; the command that
# follows prints the same report right before it starts, so say it once.
[ -n "$keep_going" ] && exit 0
python3 tools/missing.py
exit $fail
