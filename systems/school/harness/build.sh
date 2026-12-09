#!/usr/bin/env bash
# Build the school system. Source is ../records.bas; BASIC is interpreted, so
# bin/school is a wrapper that runs it under bwBASIC, strips the signon banner
# and prompt, and exits non-zero on a PROTOCOL ERROR or on a bwBASIC runtime
# abort (empty *or* truncated output) — so *error* fixtures fail as the golden
# runner expects, and a crash never masquerades as a clean response. Requires
# the Bywater BASIC interpreter. build.sh also runs verify-crash-guard.sh.
set -euo pipefail
cd "$(dirname "$0")"
command -v bwbasic >/dev/null 2>&1 || { echo "build.sh: bwbasic not found on PATH" >&2; exit 1; }
mkdir -p bin
cat > bin/school <<'WRAP'
#!/usr/bin/env bash
set -uo pipefail
# chdir to the program's folder so the BASIC's relative OPEN of its
# data/*.dat files resolves no matter where the host spawned us from.
cd "$(cd "$(dirname "$0")/../.." && pwd)"
out="$(bwbasic "records.bas" 2>/dev/null | sed -n '/^SYSTEM\/1 /,/^END$/p')"
# A bwBASIC runtime abort (e.g. "Line number N not found") prints nothing
# matching the SYSTEM/1 range and exits 0 on its own — silently turning a
# crash into an empty, well-formed-looking frame. Treat empty output as a
# failure too, not just an explicit PROTOCOL ERROR.
if [ -z "$out" ]; then
  echo "school: bwbasic produced no SYSTEM/1 response (a runtime abort?)" >&2
  exit 1
fi
# The empty-output guard alone is not enough (school-mon's harness/build.sh
# made the same point): an abort *after* some PRINT has already run leaves
# `out` non-empty, but the sed range above opened on /^SYSTEM\/1 / and never
# saw its matching /^END$/, so it printed everything through EOF — a
# truncated, non-END-terminated frame that slipped past the empty check with
# exit 0. A well-formed response always ends in "END"; require that too.
case "$out" in
  *$'\n'END) ;;
  END) ;;
  *)
    echo "school: bwbasic response did not end in END (a runtime abort mid-response?)" >&2
    printf '%s\n' "$out" >&2
    exit 1
    ;;
esac
printf '%s\n' "$out"
case "$out" in
  *"PROTOCOL ERROR"*) exit 1 ;;
esac
exit 0
WRAP
chmod +x bin/school
echo "built systems/school -> harness/bin/school"

# Crash guard gate: a bwBASIC abort mid-response must not exit 0 (the
# END-check folded into the wrapper above). verify-crash-guard.sh beside
# this script reproduces one and confirms the guard catches it; it is not a
# golden fixture because the shipped records.bas never itself aborts on a
# well-formed request, so there is nothing legitimate for a diff fixture to
# point at.
./verify-crash-guard.sh
