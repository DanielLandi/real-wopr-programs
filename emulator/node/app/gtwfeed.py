"""GTW -> Big Board feed adapter (games.md §6 "Big Board hook";
deployment.md impact #3: realtime is bridge-relayed).

Converts the telemetry lines of the GTW response's FEED block (PACK.md) into
the GTW-FEED json the Big Board renders (emulator/web/norad-bigboard/app/feed.ts):

    ZULU 00:12  DEFCON 2
    UNITED STATES  ARSENAL 20  CITIES LOST 1
    SOVIET UNION   ARSENAL 19  CITIES LOST 2
    SCENARIO USSR FIRST STRIKE
    CODE 8
    AC B-52-01 US -100 42 37 56 0.10
    SHIP CVN-01 US -160 25 -145 42 0.20
    TRK KOZELSK LASVEGAS 36 54 -115 36 0.40
    HIT LENINGRAD SU 30 60

The FEED block is the game's channel to the instruments; David's terminal
prints DISPLAY and never sees it. The Fortran core stays line-oriented.
Everything in the feed comes from those lines -- the scenario, the code the
machine has found, the bombers and ships -- except the shapes the displays
want: target states (one per city hit), event lines, the time to impact, and
`aimed`: the targets the player typed, while their warheads are in the air.
The player's strike is the one launched at ZULU 00:00 (the clock only moves
once a warhead is away, and the answer goes a tick later), so a TRK whose
progress puts its launch at minute 0 is one of the player's.
"""

from __future__ import annotations

import json
import math
import re
from typing import Any

FEED_PREFIX = "GTW-FEED "
FLIGHT_MIN = 30

_ZULU = re.compile(r"^ZULU (\d{2}:\d{2})\s+DEFCON (\d)")
_ARSENAL = re.compile(r"^(UNITED STATES|SOVIET UNION)\s+ARSENAL (\d+)")
_LOST = re.compile(r"CITIES LOST (\d+)")
_SCENARIO = re.compile(r"^SCENARIO (\S.*?)\s*$")
# CODE n: how many of the launch code's ten characters the machine has found.
_CODE = re.compile(r"^CODE (\d+)$")
# AC|SHIP <id> <US|SU> <lon> <lat> <lon> <lat> <progress>: a bomber or a
# ship, from where it started to where it is bound.
_UNIT = re.compile(
    r"^(AC|SHIP) (\S+) (US|SU) (-?\d+) (-?\d+) (-?\d+) (-?\d+) ([0-9.]+)$"
)
_TRK = re.compile(
    r"^TRK (\S+) (\S+) (-?\d+) (-?\d+) (-?\d+) (-?\d+) ([0-9.]+)$"
)
# HIT <city> <US|SU> <lon> <lat>: the game says where the city is, so the
# adapter keeps no copy of the target file. A bare HIT <city> is still an
# event, just one the board cannot place.
_HIT = re.compile(r"^HIT (\S+)(?: (US|SU) (-?\d+) (-?\d+))?$")


def _phase(status: str, defcon: int, missiles: list[dict[str, Any]]) -> str:
    if status == "NO-WIN":
        return "no-win"
    if missiles:
        return "running"
    if defcon < 5:
        return "selecting"
    return "idle"


def display_to_feed(telemetry: str, status: str) -> dict[str, Any]:
    """The feed from a GTW response's FEED block (CoreResponse.feed)."""
    defcon = 5
    clock = "--:--"
    targets = 0
    scenario: str | None = None
    code = 0
    arsenal: dict[str, int] = {}
    missiles: list[dict[str, Any]] = []
    aircraft: list[dict[str, Any]] = []
    ships: list[dict[str, Any]] = []
    target_states: list[dict[str, Any]] = []
    hit_cities: set[str] = set()
    # (target, [lon, lat], progress) for every TRK, to find the player's.
    flights: list[tuple[str, list[int], float]] = []
    events: list[str] = []

    for line in telemetry.split("\n"):
        m = _ZULU.match(line)
        if m:
            clock = m.group(1)
            defcon = int(m.group(2))
            continue
        m = _ARSENAL.match(line)
        if m:
            arsenal["us" if m.group(1) == "UNITED STATES" else "su"] = int(m.group(2))
        m = _LOST.search(line)
        if m:
            targets += int(m.group(1))
            continue
        m = _SCENARIO.match(line)
        if m:
            scenario = m.group(1)
            continue
        m = _CODE.match(line)
        if m:
            code = min(int(m.group(1)), 10)
            continue
        m = _UNIT.match(line)
        if m:
            (aircraft if m.group(1) == "AC" else ships).append({
                "id": m.group(2),
                "side": m.group(3),
                "from": [int(m.group(4)), int(m.group(5))],
                "to": [int(m.group(6)), int(m.group(7))],
                "progress": float(m.group(8)),
            })
            continue
        m = _TRK.match(line)
        if m:
            flights.append((m.group(2), [int(m.group(5)), int(m.group(6))], float(m.group(7))))
            missiles.append({
                "from": [int(m.group(3)), int(m.group(4))],
                "to": [int(m.group(5)), int(m.group(6))],
                "progress": float(m.group(7)),
            })
            continue
        m = _HIT.match(line)
        if m:
            name = m.group(1)
            events.append(f"HIT {name}")
            # One targetStates entry per city: two missiles on one target are
            # two HIT lines, but the Big Board keys its markers by
            # `<name>-<status>`, so duplicates collide as React keys. The
            # events list keeps every impact line.
            if m.group(2) and name not in hit_cities:
                hit_cities.add(name)
                target_states.append({
                    "name": name,
                    "side": m.group(2),
                    "position": [int(m.group(3)), int(m.group(4))],
                    "status": "hit",
                })
            continue
        if line.startswith(("EXCHANGE ", "WINNER:", "ESTIMATED ")):
            events.append(line)

    if missiles:
        soonest = min(1.0 - mi["progress"] for mi in missiles)
        impact = f"{math.ceil(soonest * FLIGHT_MIN):02d} MIN"
    else:
        impact = None

    hh, _, mm = clock.partition(":")
    minute = int(hh) * 60 + int(mm) if hh.isdigit() and mm.isdigit() else 0
    aimed: list[dict[str, Any]] = []
    for name, at, progress in flights:
        launched = minute - progress * FLIGHT_MIN
        if abs(launched) < 1 and all(a["name"] != name for a in aimed):
            aimed.append({"name": name, "position": at})

    return {
        "type": "gtw_state",
        "phase": _phase(status, defcon, missiles),
        "defcon": defcon,
        "clock": clock,
        "targets": targets,
        "impact": impact,
        "status": status,
        "scenario": scenario,
        "code": code,
        "arsenal": arsenal if len(arsenal) == 2 else None,
        "missiles": missiles,
        "aircraft": aircraft,
        "ships": ships,
        "targetStates": target_states,
        "aimed": aimed,
        "events": events,
    }


def feed_line(telemetry: str, status: str) -> str:
    return FEED_PREFIX + json.dumps(display_to_feed(telemetry, status))


def _track_row(tid: str, typ: str, side: str, frm: list[int], to: list[int],
               progress: float) -> str:
    def pos(p: list[int]) -> str:
        return f"{p[0]} {p[1]}"
    return (f"{tid:<10}{typ:<5}{side:<5}"
            f"{pos(frm):<10}{pos(to):<10}{progress:.2f}")


def tracks_text(feed: dict[str, Any]) -> str:
    """Operator TRACKS readout (router tier, spec 2026-07-20): the same feed
    the Big Board renders, as a fixed-width teleprinter table."""
    lines = [
        f"TACTICAL TRACKS  ZULU {feed['clock']}  DEFCON {feed['defcon']}",
        f"{'ID':<10}{'TYP':<5}{'SIDE':<5}{'FROM':<10}{'TO':<10}PROG",
    ]
    for t in feed.get("aircraft") or []:
        lines.append(_track_row(t["id"], "AC", t["side"], t["from"], t["to"], t["progress"]))
    for t in feed.get("ships") or []:
        lines.append(_track_row(t["id"], "SHIP", t["side"], t["from"], t["to"], t["progress"]))
    for i, m in enumerate(feed.get("missiles") or [], 1):
        lines.append(_track_row(f"MSL-{i:02d}", "MSL", "", m["from"], m["to"], m["progress"]))
    if len(lines) == 2:
        lines.append("NO TRACKS AIRBORNE")
    targets = feed.get("targetStates") or []
    if targets:
        lines.append("TARGETS: " + "  ".join(
            f"{t['name']} {t['status'].upper()}" for t in targets))
    lines.extend((feed.get("events") or [])[-3:])
    return "\n".join(lines)
