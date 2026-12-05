# The whole machine in one image: every period program, the bridge, the relay
# and David's home terminal, served on one port. Nothing to install.
#
#   docker build -t real-wopr .
#   docker run --rm -p 3000:3000 real-wopr
#   open http://localhost:3000, type 06, and at LOGON: type JOSHUA
#
# The default command is `make play`'s: local only, never contacts the hub,
# in-memory store, the period Lisp Joshua. (The flagship deploys the separate
# node and relay images in emulator/node and emulator/relay instead.)

# --- 1. the programs, built and golden-tested from source -------------------
FROM debian:bookworm-slim AS programs
RUN apt-get update && apt-get install -y --no-install-recommends \
      make gfortran sbcl gnucobol bwbasic cc65 gcc python3 \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /src
COPY tools ./tools
COPY pack.json ./
# One COPY per category pack.json declares (emulator/node/tests/
# test_dockerfile_pack.py keeps that list honest for the node image).
COPY games ./games
COPY systems ./systems
COPY joshua ./joshua
COPY wopr ./wopr
COPY norad ./norad
RUN tools/build.sh && tools/test.sh

# --- 2. the home terminal, the wall and the cabinet, as same-origin static exports
FROM node:24-bookworm-slim AS terminal
WORKDIR /src
COPY tools/terminal.sh ./tools/
COPY emulator/terminal ./emulator/terminal
COPY emulator/web ./emulator/web
RUN tools/terminal.sh --force

# --- 3. the runtime: language runtimes, the harness, the built pack ---------
FROM node:24-bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
      python3 python3-venv libgfortran5 gnucobol bwbasic cc65 \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /opt/wopr

# The pack with its binaries, in place: the bridge finds every program
# relative to its own source (config.py's pack root), so the layout is the
# repository's own.
COPY --from=programs /src ./
COPY emulator/node ./emulator/node
COPY emulator/relay ./emulator/relay
COPY emulator/cli ./emulator/cli
COPY tools/missing.py tools/dial-smoke.mjs ./tools/
COPY --from=terminal /src/emulator/web/home-terminal/out ./emulator/web/home-terminal/out
# The surfaces `play` serves beside the terminal: the wall at /bigboard/, the
# cabinet at /panel/.
COPY --from=terminal /src/emulator/web/norad-bigboard/out ./emulator/web/norad-bigboard/out
COPY --from=terminal /src/emulator/web/wopr-panel/out ./emulator/web/wopr-panel/out
# The operator's console at /norad/, and the war room at /warroom/.
COPY --from=terminal /src/emulator/web/norad-terminal/out ./emulator/web/norad-terminal/out
COPY --from=terminal /src/emulator/web/norad-warroom/out ./emulator/web/norad-warroom/out

RUN python3 -m venv emulator/node/.venv \
    && emulator/node/.venv/bin/pip install --no-cache-dir --quiet -e emulator/node \
    && cd emulator/relay && npm ci --omit=dev --no-fund --no-audit

ENV COMMS_MODE=authentic
EXPOSE 3000
CMD ["node", "emulator/cli/src/main.ts", "play", "--pack", ".", "--bind", "0.0.0.0", "--port", "3000"]
