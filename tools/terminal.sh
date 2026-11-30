#!/usr/bin/env bash
# Build David's home terminal (emulator/web/home-terminal) as a static export
# for `make play`, which serves it on one origin with the bridge's /api and the
# relay's /link — so the export is built with NO NEXT_PUBLIC_* URLs and talks
# same-origin, the way the flagship's ingress serves it.
#
# Skips the build when out/ is newer than every source it is made from.
#   tools/terminal.sh            # build if stale
#   tools/terminal.sh --force    # always rebuild
set -euo pipefail
cd "$(dirname "$0")/.."
web=emulator/web
out=$web/home-terminal/out/index.html

if [ "${1:-}" != "--force" ] && [ -f "$out" ] && \
   [ -z "$(find $web/home-terminal/app $web/crt-kit emulator/terminal/src \
              $web/home-terminal/next.config.ts $web/package-lock.json \
              -newer "$out" -type f -not -path '*/node_modules/*' 2>/dev/null | head -1)" ]; then
  exit 0
fi

if [ ! -d "$web/node_modules" ]; then
  echo "terminal: installing the web surfaces (first run only, ~400 MB)"
  (cd "$web" && npm ci --silent --no-fund --no-audit)
fi

mkdir -p .wopr
echo "terminal: building the home terminal"
build() {
  (cd "$web" && env -u NEXT_PUBLIC_API_URL -u NEXT_PUBLIC_COMMS_URL -u WOPR_BASE_PATH \
     NEXT_TELEMETRY_DISABLED=1 npm run build --silent -w @real-wopr/home-terminal) \
     > .wopr/terminal-build.log 2>&1
}
# `next build` can stop once after printing an upgrade notice and succeed when
# run again; one retry, then show the log.
if ! build && ! build; then
  cat .wopr/terminal-build.log >&2
  echo "terminal: the home terminal did not build (log above)" >&2
  exit 1
fi
echo "terminal: ready"
