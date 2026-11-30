"""The ending, told to the NORAD wall in step with the terminal.

The executive's answer to a finished war (or to tic-tac-toe played by nobody)
is one long animated stream: frames put down at once and held with SYN
(PACK.md, "The screen"). Its FEED block says what is on the screen after how
many character times — ``AT <n> TTT X.O......``, ``AT <n> STRATEGY 7 USSR
CHINA ATTACK``, ``AT <n> VERDICT`` and so on. The executive knows the count;
only the host knows how long a character time is on the line this session is
using, and how long the line takes to start. This module turns the one into
the other and hands the wall a message it can play on its own clock:

    WOPR-SCENE {"type": "scene", "char_ms": 45.45, "lead_ms": 700,
                "events": [{"at": 0, "what": "TTT", "arg": "........."}, ...]}

The rates are the relay's link profiles (emulator/relay/src/config.ts),
restated for the few lines a person sits at. A line the table does not know is
timed as David's. ``COMMS_MODE=fast`` puts every frame down at once, so the
wall is told so and shows the scene's end straight away.
"""

from __future__ import annotations

import json
import os
import re
from typing import Any

SCENE_PREFIX = "WOPR-SCENE "

#: link profile -> (milliseconds per character time, milliseconds before the
#: first character arrives). baud / bits_per_char, and latency_ms.
LINE_PACE: dict[str, tuple[float, float]] = {
    "dialup-220": (1000 / 22, 700),
    "dialup-300": (1000 / 30, 120),
    "dialup-600": (1000 / 60, 120),
    "dialup-1200": (1000 / 120, 120),
    "leased-9600": (1000 / 960, 40),
}


#: The beats a scene may carry, and the shape each one's argument must have.
#: The wall is a screen shared by everyone watching the room (a roomless
#: session shares the one public wall, as the GTW feed always has), so nothing
#: passes through that is not one of these: no free text from a program, and
#: never anything a visitor typed — HELLO says only that the professor
#: answered, and the wall draws the film's word itself.
BEATS: dict[str, re.Pattern[str]] = {
    "TTT": re.compile(r"[.XO]{9}"),
    "STRATEGY": re.compile(r"\d{1,3} [A-Z0-9][A-Z0-9 ./'-]{0,23}"),
    "NONE": re.compile(r"\d{1,3}"),
    "VERDICT": re.compile(r""),
    "DARK": re.compile(r""),
    "GREETING": re.compile(r""),
    "HELLO": re.compile(r""),
}


def parse_events(feed: str) -> list[dict[str, Any]]:
    """The timed beats of a FEED block. Every other line, an unknown beat, or
    a beat whose argument is not the shape it should be is dropped."""
    events: list[dict[str, Any]] = []
    for line in feed.split("\n"):
        parts = line.split(" ", 3)
        if len(parts) < 3 or parts[0] != "AT" or not parts[1].isdigit():
            continue
        what, arg = parts[2], parts[3] if len(parts) > 3 else ""
        shape = BEATS.get(what)
        if shape is None or not shape.fullmatch(arg):
            continue
        events.append({"at": int(parts[1]), "what": what, "arg": arg})
    return events


def scene_line(feed: str, link_profile: str | None) -> str | None:
    """The wall's message for one answer's FEED block, or None if it has no
    timed lines."""
    events = parse_events(feed)
    if not events:
        return None
    char_ms, lead_ms = LINE_PACE.get(link_profile or "", LINE_PACE["dialup-220"])
    if os.environ.get("COMMS_MODE") == "fast":
        char_ms, lead_ms = 0.0, 0.0
    return SCENE_PREFIX + json.dumps({
        "type": "scene", "char_ms": round(char_ms, 3), "lead_ms": lead_ms,
        "events": events,
    })
