#!/usr/bin/env bash
# Build the school district's records store. Source is ../school-db.bas; BASIC
# is interpreted, so bin/school-db is a wrapper that runs it under bwBASIC,
# strips the signon banner and prompt, and exits non-zero on a PROTOCOL ERROR
# or on a bwBASIC runtime abort (empty *or* truncated output) — so *error*
# fixtures fail as the golden runner expects, and a crash never masquerades as
# a clean response. Requires the Bywater BASIC interpreter. build.sh also runs
# verify-crash-guard.sh.
set -euo pipefail
cd "$(dirname "$0")"
command -v bwbasic >/dev/null 2>&1 || { echo "build.sh: bwbasic not found on PATH" >&2; exit 1; }
mkdir -p bin
cat > bin/school-db <<'WRAP'
#!/usr/bin/env bash
set -uo pipefail
# chdir to the program's folder so the BASIC's relative OPEN of its
# data/*.dat files resolves no matter where the host spawned us from.
cd "$(cd "$(dirname "$0")/../.." && pwd)"
out="$(bwbasic "school-db.bas" 2>/dev/null | sed -n '/^SYSTEM\/1 /,/^END$/p')"
# A bwBASIC runtime abort prints nothing matching the SYSTEM/1 range and
# exits 0 on its own, silently turning a crash into an empty, well-formed-
# looking frame — and an abort *after* some PRINT has run leaves the sed
# range open (it never saw its matching /^END$/) and prints everything
# through EOF, a truncated frame. The store's two sibling programs
# (school-mon, school-ada) already guard both; school-db did not. A
# well-formed response is non-empty and ends in "END"; require both, so a
# crash never masquerades as a clean response.
if [ -z "$out" ]; then
  echo "school-db: bwbasic produced no SYSTEM/1 response (a runtime abort?)" >&2
  exit 1
fi
case "$out" in
  *$'\n'END) ;;
  END) ;;
  *)
    echo "school-db: bwbasic response did not end in END (a runtime abort mid-response?)" >&2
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
chmod +x bin/school-db
echo "built systems/school-db -> harness/bin/school-db"

# Crash guard gate: a bwBASIC abort mid-response must not exit 0 (the empty
# and END checks folded into the wrapper above). verify-crash-guard.sh beside
# this script reproduces one and confirms the guard catches it; it is not a
# golden fixture because the shipped school-db.bas never itself aborts on a
# well-formed request, so there is nothing legitimate for a diff fixture to
# point at.
./verify-crash-guard.sh
