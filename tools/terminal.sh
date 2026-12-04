#!/usr/bin/env bash
# Build David's home terminal (emulator/web/home-terminal), the NORAD wall
# (emulator/web/norad-bigboard, served at /bigboard/) and the W.O.P.R. cabinet
# (emulator/web/wopr-panel, served at /panel/), the operator's console
# (emulator/web/norad-terminal, /norad/) and the war room that puts them all on
# one screen (emulator/web/norad-warroom, /warroom/) as static exports for
# `make play`, which serves them on one origin with the bridge's /api and the
# relay's /link — so the exports are built with NO NEXT_PUBLIC_* URLs and talk
# same-origin, the way the flagship's ingress serves them.
#
# Skips a build when its out/ is newer than every source it is made from.
#   tools/terminal.sh            # build if stale
#   tools/terminal.sh --force    # always rebuild
set -euo pipefail
cd "$(dirname "$0")/.."
web=emulator/web
# fresh <app> -> true when <app>/out is newer than everything it is built from.
fresh() {
  local out="$web/$1/out/index.html" public="$web/$1/public"
  [ -d "$public" ] || public=""
  [ "${force:-}" != 1 ] && [ -f "$out" ] && \
  [ -z "$(find "$web/$1/app" $public $web/crt-kit emulator/terminal/src \
             "$web/$1"/next.config.* $web/package-lock.json \
             -newer "$out" -type f -not -path '*/node_modules/*' 2>/dev/null | head -1)" ]
}
force=""
[ "${1:-}" = "--force" ] && force=1
fresh home-terminal && fresh norad-bigboard && fresh wopr-panel && \
  fresh norad-terminal && fresh norad-warroom && exit 0

if [ ! -d "$web/node_modules" ]; then
  echo "terminal: installing the web surfaces (first run only, ~400 MB)"
  (cd "$web" && npm ci --silent --no-fund --no-audit)
fi

mkdir -p .wopr
# `next build` can stop once after printing an upgrade notice and succeed when
# run again; one retry, then show the log.
build() {
  local ws="$1" name="$2" log=".wopr/$2-build.log"
  shift 2
  local extra=("$@")   # NAME=value settings for this build only
  run() {
    (cd "$web" && env -u NEXT_PUBLIC_API_URL -u NEXT_PUBLIC_COMMS_URL -u WOPR_BASE_PATH \
       NEXT_TELEMETRY_DISABLED=1 ${extra[@]+"${extra[@]}"} npm run build --silent -w "$ws") > "$log" 2>&1
  }
  if ! run && ! run; then
    cat "$log" >&2
    echo "terminal: $name did not build (log above)" >&2
    exit 1
  fi
}
if ! fresh home-terminal; then
  echo "terminal: building the home terminal"
  build @real-wopr/home-terminal terminal
fi
if ! fresh norad-bigboard; then
  echo "terminal: building the NORAD wall"
  build @real-wopr/norad-bigboard wall
fi
if ! fresh wopr-panel; then
  echo "terminal: building the W.O.P.R. panel"
  build @real-wopr/wopr-panel panel
fi
if ! fresh norad-terminal; then
  echo "terminal: building the NORAD operator's console"
  build @real-wopr/norad-terminal norad
fi
if ! fresh norad-warroom; then
  echo "terminal: building the war room"
  # `play` serves the home terminal at the root, not at /terminal/.
  build @real-wopr/norad-warroom warroom NEXT_PUBLIC_HOME_URL=/
fi
echo "terminal: ready"
