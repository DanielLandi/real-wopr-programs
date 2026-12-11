#!/usr/bin/env python3
"""Rewrite the game catalog in the executive's fixture inputs from the real one.

Every WOPR/1 frame the host sends carries the catalog in FACTS: one GAME line a
slot, with its ABBREV, SYNTAX, SELFRES and INTERP lines. The hand-written inputs
under wopr/harness/tests/ copy that block, so when a game is built (its status
goes PLACEHOLDER -> IMPLEMENTED) or a manifest changes, they go stale. This
replaces each copy with what emulator/node/app/games.py builds from games/*,
the same lines the router sends. Run it, then tools/test.sh wopr, and
regenerate and read any .out that changes.

    python3 tools/fixture-catalog.py
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO / "emulator" / "node"))

from app.games import catalog_fact_lines, load_catalog  # noqa: E402

# A catalog line. GAMEROW and the war's "GAME TIME ELAPSED" report are not.
CATALOG_LINE = re.compile(
    r"^(GAME \S+ (IMPLEMENTED|PLACEHOLDER) |ABBREV |SYNTAX |SELFRES |INTERP )")


def refresh(text: str, block: list[str]) -> str:
    """Swap each run of catalog lines for `block`, and keep the count on the
    FACTS line above it true: the executive reads exactly that many lines."""
    out: list[str] = []
    facts_at = None  # index in `out` of the FACTS <n> line we are inside
    run = 0          # catalog lines dropped from the current run
    for line in text.split("\n"):
        if CATALOG_LINE.match(line):
            if run == 0:
                out += block
            run += 1
            continue
        if run:
            n = int(out[facts_at].split()[1]) + len(block) - run
            out[facts_at] = f"FACTS {n}"
            run = 0
        if line.startswith("FACTS "):
            facts_at = len(out)
        out.append(line)
    return "\n".join(out)


def main() -> int:
    block = catalog_fact_lines(load_catalog(REPO / "games"))
    for fin in sorted((REPO / "wopr" / "harness" / "tests").glob("*.in")):
        old = fin.read_text()
        new = refresh(old, block)
        if new != old:
            fin.write_text(new)
            print("rewrote", fin.name)
    return 0


if __name__ == "__main__":
    sys.exit(main())
