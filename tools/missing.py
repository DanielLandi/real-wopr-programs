#!/usr/bin/env python3
"""Say which programs have no binary, what that costs, and what to install.

A missing toolchain fails only the programs written in that language
(tools/build.sh keeps going). This is the report that follows: which programs
will not answer, the phone numbers that will ring out because of it, and the
one tool that would fix each group.

  tools/missing.py           # human report on stdout; silent when nothing is missing
  tools/missing.py --json    # [{id, title, language, numbers, tool, install, dir}]

Exit 0 either way: missing programs are a fact to report, not an error.
"""
import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# language (manifest "language") -> (tool on PATH, how to get it)
TOOLCHAINS = {
    "fortran": ("gfortran", "brew install gcc  |  apt install gfortran"),
    "lisp": ("sbcl", "brew install sbcl  |  apt install sbcl"),
    "cobol": ("cobc", "brew install gnucobol  |  apt install gnucobol"),
    "c": ("cc", "xcode-select --install  |  apt install gcc"),
    "6502-asm": ("cl65 + sim65", "brew install cc65  |  apt install cc65"),
    "basic": ("bwbasic", "apt install bwbasic (no Homebrew formula; see toolchain.md)"),
}

# What a missing program means to someone who came for the film.
CONSEQUENCE = {
    "wopr": "the W.O.P.R. itself: nothing answers (311) 399-2364",
    "joshua": "Joshua falls back to the scripted keyword engine",
}


def categories() -> list[str]:
    seen: list[str] = []
    for prog in json.loads((ROOT / "pack.json").read_text())["programs"]:
        cat = prog["path"].split("/")[0]
        if cat not in seen:
            seen.append(cat)
    return seen


def harnesses():
    for cat in categories():
        base = ROOT / cat
        for pattern in ("harness", "*/harness", "*/*/harness"):
            yield from sorted(base.glob(pattern))


def missing() -> list[dict]:
    out = []
    for h in harnesses():
        man = h / "manifest.json"
        if not man.is_file():
            continue
        m = json.loads(man.read_text())
        binary = h / "bin" / m.get("binary", m["id"])
        if os.access(binary, os.X_OK):
            continue
        lang = m.get("language", "")
        tool, install = TOOLCHAINS.get(lang, (lang or "?", "see toolchain.md"))
        nets = (m.get("node") or {}).get("networks") or {}
        numbers = [a["address"] for n, a in nets.items() if n == "pstn" and "address" in a]
        if m["id"] == "wopr":
            numbers = []  # the terminal dials it as (311) 399-2364; CONSEQUENCE says so
        out.append({
            "id": m["id"], "title": m.get("title", m["id"]), "language": lang,
            "numbers": numbers, "tool": tool, "install": install,
            "dir": str(h.parent.relative_to(ROOT)),
        })
    return out


def report(items: list[dict]) -> str:
    if not items:
        return ""
    lines = ["", "NOT BUILT — these programs will not answer:"]
    by_tool: dict[str, list[dict]] = {}
    for it in items:
        by_tool.setdefault(it["tool"], []).append(it)
    for tool, group in by_tool.items():
        lines.append(f"  missing {tool}  ->  {group[0]['install']}")
        for it in group:
            what = CONSEQUENCE.get(it["id"]) or it["title"]
            nums = f"  {', '.join(it['numbers'])}" if it["numbers"] else ""
            lines.append(f"    {it['dir']:<28} {what}{nums}")
    lines.append("  Everything else runs. Install the tool and run the command again to add them.")
    return "\n".join(lines) + "\n"


def main(argv: list[str]) -> int:
    items = missing()
    if "--json" in argv:
        print(json.dumps(items))
    else:
        sys.stdout.write(report(items))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
