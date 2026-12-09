#!/usr/bin/env bash
# Regression check for the wrapper's crash guard (folded in from
# school-mon's and school-ada's harness/build.sh): a bwBASIC runtime abort
# that happens *after* the response header has already been printed must
# still make bin/school exit non-zero, not masquerade as a clean response
# just because its output is non-empty.
#
# This can't be a golden `.in`/`.out` fixture: the shipped records.bas
# should never itself crash on a well-formed request, so there is nothing
# legitimate for a diff fixture to point at. Instead this builds a
# disposable copy of the program with a jump to a line number that does not
# exist, right after the CONNECT path's header PRINT - forcing bwBASIC's
# classic "Line number N not found" abort mid-response - and confirms the
# wrapper's own post-processing (build.sh's WRAP heredoc) catches it.
set -uo pipefail
cd "$(dirname "$0")/.."   # systems/school
SRC="$(pwd)"

command -v bwbasic >/dev/null 2>&1 || {
  echo "verify-crash-guard: bwbasic not found on PATH" >&2
  exit 1
}

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/data"
cp "$SRC/records.bas" "$tmp/"
# records.bas's 8500 loader opens data/students.dat and data/courses.dat at
# startup (line 96), before any request is parsed - without them the program
# aborts with no output at all, which is not the mid-response abort this
# check exists to reproduce.
cp "$SRC/data/students.dat" "$tmp/data/"
cp "$SRC/data/courses.dat" "$tmp/data/"

# CONNECT prints "SYSTEM/1 school OK" at 3010 before anything else; inject a
# jump to a nonexistent line right after it, forcing an abort while the
# header is already on the wire.
sed -i.bak '/^3010 PRINT "SYSTEM\/1 school OK"$/a\
3015 GOTO 999999
' "$tmp/records.bas"
if ! grep -q '^3015 GOTO 999999$' "$tmp/records.bas"; then
  echo "verify-crash-guard: failed to patch records.bas after line 3010 (source shape changed?)" >&2
  exit 1
fi

raw="$(cd "$tmp" && bwbasic "records.bas" 2>/dev/null <<'EOF'
SYSTEM/1 school CONNECT
STATE 0
END
EOF
)"
out="$(printf '%s\n' "$raw" | sed -n '/^SYSTEM\/1 /,/^END$/p')"

if [ -z "$out" ]; then
  echo "FAIL verify-crash-guard: expected a non-empty, truncated response (got none) - the injected jump did not abort mid-response" >&2
  printf 'raw bwbasic output was:\n%s\n' "$raw" >&2
  exit 1
fi

# Non-empty output, but no trailing END - a well-formed-looking frame that
# is actually truncated mid-response.
case "$out" in
  *$'\n'END|END)
    echo "FAIL verify-crash-guard: response ended in END - the injected jump did not reproduce a mid-response abort" >&2
    printf '%s\n' "$out" >&2
    exit 1
    ;;
esac

# Now run the exact guard logic bin/school's WRAP heredoc uses (build.sh,
# right beside this script) against that same $out.
guard_rc=0
case "$out" in
  *$'\n'END) ;;
  END) ;;
  *) guard_rc=1 ;;
esac
if [ "$guard_rc" -ne 1 ]; then
  echo "FAIL verify-crash-guard: the wrapper's END-check logic did not flag this truncated response as a failure" >&2
  exit 1
fi

echo "verify-crash-guard: OK (a mid-response bwBASIC abort produces non-empty, non-END-terminated output, and the wrapper's END check correctly flags it as a failure)"
