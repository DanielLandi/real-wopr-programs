#!/usr/bin/env bash
# Build the Falken Dialogue Processor into a standalone executable. Source is
# ../src/*.lisp, loaded in the order below: the data and the classifier first,
# then the study section (learn -> tictac -> exchange), which plays its games
# as it loads, then the frames (games, self), then the mind
# (reader -> episode -> caller -> goals -> record -> voice -> mind), then the
# wire. DESIGN.md says what each is for. Requires SBCL.
set -euo pipefail
cd "$(dirname "$0")"
command -v sbcl >/dev/null 2>&1 || { echo "build.sh: sbcl not found on PATH" >&2; exit 1; }
mkdir -p bin
sbcl --non-interactive \
     --load ../src/package.lisp \
     --load ../src/corpus.lisp \
     --load ../src/engine.lisp \
     --load ../src/learn.lisp \
     --load ../src/tictac.lisp \
     --load ../src/exchange.lisp \
     --load ../src/games.lisp \
     --load ../src/self.lisp \
     --load ../src/reader.lisp \
     --load ../src/episode.lisp \
     --load ../src/caller.lisp \
     --load ../src/goals.lisp \
     --load ../src/record.lisp \
     --load ../src/voice.lisp \
     --load ../src/mind.lisp \
     --load ../src/main.lisp \
     --eval '(sb-ext:save-lisp-and-die "bin/joshua" :executable t :toplevel (function joshua:main) :compression nil)' \
     > /dev/null
echo "built joshua -> harness/bin/joshua"
# The act-guard/domain-rule invariants are facts about src/corpus.lisp rather
# than about any one turn, so they are checked here, over the source, instead
# of being pinned in a golden fixture (#157). See verify-act-guards.sh.
./verify-act-guards.sh
