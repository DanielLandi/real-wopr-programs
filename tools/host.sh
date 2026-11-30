#!/usr/bin/env bash
# make host — run this machine as a hosted exchange: `make play`'s stack with
# the relay's tie line to the hub kept. Ctrl-C hangs up the slot and stops it.
#
# The tie line used to be a third process. It now runs INSIDE the relay, so
# that a callback Joshua wants to place can go out over the trunk instead of
# into a switchboard that has never heard of the visitor's handle
# (real-wopr-programs#75). `npm run tieline` still works for a stack you wired
# yourself; this script no longer uses it. One consequence worth knowing: a
# terminal refusal (LINE REFUSED, a taken slot) used to end the tieline process
# and take the whole stack down with it. Now it prints LINE REFUSED, then
# TIE LINE HUNG UP FOR GOOD ... SERVING LOCAL CALLS ONLY, and the relay keeps
# serving locally. That is a decision the relay's entrypoint makes (#86), and a
# test pins it — read the output, do not assume a quiet stack is a connected one.
#
# The hub is only a switchboard. Every game, session and transcript stays on
# this machine; the hub lists your number and relays calls while the tie line
# is up, and the slot opens again the moment you hang up.
set -euo pipefail
cd "$(dirname "$0")/.."

# A `.env` at the pack root is the file host.html tells operators to write, and
# nothing else in the pack reads one — config.py sees the environment and only
# the environment. Read it here, before the guards, so what it sets is checked
# like anything else. `set -a` exports every assignment, so both `KEY=val` and
# `export KEY=val` lines work.
#
# The command line wins. host.html hands operators a one-line
# `TIELINE_SLOT=... make host`, and the README suggests a .env for the same
# variables; if the file quietly beat the line the operator just typed, they
# would watch the wrong slot go up with nothing to explain it. So snapshot
# whatever the surrounding shell already set, source the file, put the
# snapshot back. (bash 3.2: no associative arrays, no `${!name}` games beyond
# eval on these fixed identifiers.)
# TIELINE_RESERVE_KEY is snapshotted like the rest but never validated: it is
# opaque here — only the hub can say whether it is the right key.
HOST_ENV_VARS="TIELINE_SLOT TIELINE_WORLD TIELINE_NAME TIELINE_REGION
TIELINE_JOSHUA TIELINE_OPERATOR TIELINE_RESERVE_KEY TRUNK_HUB_URL
BRIDGE_TRUNK_URL BRIDGE_LOGON_BANNER WOPR_OPERATORS JOSHUA_ENGINE COMMS_MODE
DATABASE_URL"
if [ -f .env ]; then
  host_preset=""
  for v in $HOST_ENV_VARS; do
    if eval "[ -n \"\${$v+x}\" ]"; then
      eval "host_preset_$v=\$$v"
      host_preset="$host_preset $v"
    fi
  done
  set -a; . ./.env; set +a
  for v in $host_preset; do
    eval "$v=\$host_preset_$v"
    export "$v"
  done
fi

die() { echo "host: $*" >&2; exit 1; }
upper() { printf '%s' "$1" | tr '[:lower:]' '[:upper:]'; }

# --- what the hub will accept -----------------------------------------------
# A malformed REGISTER is refused with a *non-terminal* close, so the tieline
# redials it forever. Every check the hub makes on the fields we send is made
# here first, where a typo is still a one-line error the operator can read.

# No HOME: that is the caller's own seat, not a service anyone hosts. The hub's
# roster leaves it out too, so a REGISTER claiming it would not even decode.
SLOTS="WOPR SCHOOL PANAM PROTOVISION PACTEL BANK OTHER-1 OTHER-2"

if [ -n "${TIELINE_SLOT:-}" ]; then
  TIELINE_SLOT=$(upper "$TIELINE_SLOT")
  case " $SLOTS " in
    *" $TIELINE_SLOT "*) ;;
    *) die "TIELINE_SLOT must be one of: $SLOTS" ;;
  esac
  export TIELINE_SLOT
fi

if [ -n "${TIELINE_WORLD:-}" ]; then
  TIELINE_WORLD=$(upper "$TIELINE_WORLD")
  case "$TIELINE_WORLD" in
    NEW) ;;
    *[!0-9]*) die "TIELINE_WORLD must be a world number or NEW" ;;
    *) [ "$TIELINE_WORLD" -ge 1 ] || die "TIELINE_WORLD must be a world number (1 or greater) or NEW" ;;
  esac
  export TIELINE_WORLD
fi

case "${TIELINE_JOSHUA:-period}" in
  period|claude) ;;
  *) die "TIELINE_JOSHUA must be period or claude" ;;
esac

check_len() { # name value min max
  [ "${#2}" -ge "$3" ] && [ "${#2}" -le "$4" ] ||
    die "$1 must be $3-$4 characters — the phone book prints it (got ${#2})"
}
check_len TIELINE_NAME "${TIELINE_NAME:-UNNAMED EXCH}" 2 24
check_len TIELINE_REGION "${TIELINE_REGION:-SOMEWHERE}" 2 24
check_len TIELINE_OPERATOR "${TIELINE_OPERATOR:-}" 0 24

# --- dependencies ------------------------------------------------------------
# Idempotent, and the subset of tools/deps.sh this path needs, so that
# `tools/host.sh` on its own works as well as `make host` does.
[ -d emulator/node/.venv ] || python3 -m venv emulator/node/.venv
emulator/node/.venv/bin/python -c "import app" >/dev/null 2>&1 || \
  emulator/node/.venv/bin/pip install -q --disable-pip-version-check -e "emulator/node[dev]"
[ -d emulator/relay/node_modules ] || (cd emulator/relay && npm install --no-fund --no-audit)

: "${JOSHUA_ENGINE:=lisp}"
: "${COMMS_MODE:=authentic}"
export JOSHUA_ENGINE COMMS_MODE

# The LLM flavour: the Claude engine is registered only when ANTHROPIC_API_KEY
# is set, and its client is the `prod` extra, which the line above does not
# install. Without both, the phone book would advertise an LLM Joshua that the
# exchange then answers with the period one.
if [ "$JOSHUA_ENGINE" = "claude" ] || [ "${TIELINE_JOSHUA:-period}" = "claude" ]; then
  [ -n "${ANTHROPIC_API_KEY:-}" ] || die "the LLM Joshua needs ANTHROPIC_API_KEY (your own key; usage is billed to you)"
  emulator/node/.venv/bin/python -c "import anthropic" >/dev/null 2>&1 || \
    emulator/node/.venv/bin/pip install -q --disable-pip-version-check -e "emulator/node[dev,prod]"
fi

# The relay dials out as a peer when TRUNK_HUB_URL is set, so set it — the
# default is the documented one, and `make host` means "be a hosted exchange".
# A relay with a seeded world 1 (TRUNK_LOCAL_WORLD) refuses to hold a tie line
# regardless: a hub is never a peer.
: "${TRUNK_HUB_URL:=wss://wopr.realwopr.ai/trunk}"
export TRUNK_HUB_URL

if [ "$JOSHUA_ENGINE" = "lisp" ] && [ ! -x joshua/harness/bin/joshua ]; then
  echo "note: joshua binary missing — run 'make build' for the Lisp engine (falling back to scripted)"
fi

# --- the stack ---------------------------------------------------------------
# The same code path as `make play` (emulator/cli/src/play.ts): the node host
# under uvicorn, the relay holding the tie line, and the home terminal on one
# local port, all on free ports unless BRIDGE_PORT / COMMS_PORT / PORT are set.
# BRIDGE_INTERNAL_TOKEN, BRIDGE_SESSION_SECRET and BRIDGE_TRUNK_URL (the
# relay's own loopback address) are generated there when unset. A terminal
# refusal from the hub prints LINE REFUSED, then TIE LINE HUNG UP FOR GOOD ...
# SERVING LOCAL CALLS ONLY, and the stack keeps serving locally (#86). Ctrl-C
# hangs up the slot and stops everything.
exec node emulator/cli/src/main.ts host --pack .
