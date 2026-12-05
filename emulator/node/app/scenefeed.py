"""The ending, told to the NORAD wall in step with the terminal.

The executive's answer to a finished war (or to tic-tac-toe played by nobody)
is one long animated stream: frames put down at once and held with SYN
(PACK.md, "The screen"). Its FEED block says what is on the screen after how
many character times — ``AT <n> TTT X.O......``, ``AT <n> CODE`` (the launch
code is found), ``AT <n> STRATEGY 7 USSR CHINA ATTACK``, ``AT <n> LAUNCH 7``
and ``AT <n> NONE 7`` (its strike leaves, and lands), ``AT <n> TRK 7 82.8 52.5
116.4 39.9 21`` (one flight of the war the executive played for that strategy:
from where, for where, in degrees, and how many character times in the air),
``AT <n> CLEAR 8`` (the maps go dark before the next), ``AT <n> VERDICT`` and
so on. The executive knows the count;
only the host knows how long a character time is on the line this session is
using, and how long the line takes to start. This module turns the one into
the other and hands the wall a message it can play on its own clock:

    WOPR-SCENE {"type": "scene", "char_ms": 45.45, "lead_ms": 700,
                "events": [{"at": 0, "what": "TTT", "arg": "........."}, ...]}

An ending is frames put down at once and the holds between them, and the
relay holds a SYN for one of David's character times on every line
(emulator/relay/src/shaper.ts, HOLD_RATE), so a character time here is his
on every surface. Only how long the line takes to start differs: the relay
paces a line by the surface at its end (`surface_links` in
emulator/relay/src/config.ts), whatever the session row's own link_profile
says, so the table here is keyed the same way. A surface the table does not
know is timed as David's. ``COMMS_MODE=fast`` puts every frame down at once,
so the wall is told so and shows the scene's end straight away.
"""

from __future__ import annotations

import json
import os
import re
from typing import Any

SCENE_PREFIX = "WOPR-SCENE "

#: surface -> (milliseconds per character time, milliseconds before the first
#: character arrives): a hold, the same on every line, and its relay link's
#: latency_ms.
HOLD_MS = 1000 / 22
LINE_PACE: dict[str, tuple[float, float]] = {
    "home-terminal": (HOLD_MS, 700),        # dialup-220, David's line
    "norad-terminal": (HOLD_MS, 40),        # leased-9600
    "trunk-call": (HOLD_MS, 120),           # dialup-1200
}


#: The beats a scene may carry, and the shape each one's argument must have.
#: The wall is a screen shared by everyone watching the room (a roomless
#: session shares the one public wall, as the GTW feed always has), so nothing
#: passes through that is not one of these: no free text from a program, and
#: never anything a visitor typed — HELLO says only that the professor
#: answered, and the wall draws the film's word itself.
BEATS: dict[str, re.Pattern[str]] = {
    "TTT": re.compile(r"[.XO]{9}"),
    "CODE": re.compile(r""),
    "STRATEGY": re.compile(r"\d{1,3} [A-Z0-9][A-Z0-9 ./'-]{0,23}"),
    "LAUNCH": re.compile(r"\d{1,3}"),
    # A flight: its row, longitude and latitude it leaves from and is bound
    # for (degrees and one decimal), character times in the air.
    "TRK": re.compile(r"\d{1,3}( -?\d{1,3}\.\d){4} \d{1,4}"),
    "NONE": re.compile(r"\d{1,3}"),
    "CLEAR": re.compile(r"\d{1,3}"),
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
    # In the order they happen: the executive lists a game's own beats before
    # its own, and CODE lands among the last boards.
    events.sort(key=lambda e: e["at"])
    return events


def scene_line(feed: str, surface: str | None) -> str | None:
    """The wall's message for one answer's FEED block, or None if it has no
    timed lines."""
    events = parse_events(feed)
    if not events:
        return None
    char_ms, lead_ms = LINE_PACE.get(surface or "", LINE_PACE["home-terminal"])
    if os.environ.get("COMMS_MODE") == "fast":
        char_ms, lead_ms = 0.0, 0.0
    # Packed tight: an ending with the watched strategies' flights is some
    # 1,100 events (about 60 KB), sent once.
    return SCENE_PREFIX + json.dumps({
        "type": "scene", "char_ms": round(char_ms, 3), "lead_ms": lead_ms,
        "events": events,
    }, separators=(",", ":"))


#: surface -> (milliseconds a character takes on its line, and whether the
#: line is `typed`: words typed, blank runs skipped, drawing faster). The
#: relay's profiles (emulator/relay/src/config.ts, `surface_links`): David's
#: line is dialup-220 and typed; NORAD's is leased-9600; a trunk call is
#: dialup-1200. A surface the table does not know is timed as David's.
LINE_RATE: dict[str, tuple[float, bool]] = {
    "home-terminal": (1000 / 22, True),
    "norad-terminal": (1000 / 960, False),
    "trunk-call": (1000 / 120, False),
}

_SO, _SI, _SYN, _UL, _UL_OFF = "\x0e", "\x0f", "\x16", "\x12", "\x14"
_DRAWN = 0.4


def line_seconds(text: str, surface: str | None) -> float:
    """About how long the relay takes to put `text` on this surface's
    screen: the relay's own rule (shaper.ts, `costs` / `flatCosts`) at the
    line's rate, with the line's start-up latency. The war's clock waits for
    it (warclock.py), so the clock never runs ahead of what the terminal has
    typed and the wall stays in step. An estimate: the relay's framing and
    jitter are left out."""
    if os.environ.get("COMMS_MODE") == "fast" or not text:
        return 0.0
    char_ms, typed = LINE_RATE.get(surface or "", LINE_RATE["home-terminal"])
    lead_ms = LINE_PACE.get(surface or "", LINE_PACE["home-terminal"])[1]
    level = 0
    units = 0.0      # in the line's character times
    holds = 0        # in David's character times (a SYN, on every line)

    def blank(c: str | None) -> bool:
        return c is None or c in " \n\f"

    def alnum(c: str | None) -> bool:
        return c is not None and c.isascii() and c.isalnum()

    for i, c in enumerate(text):
        if c in (_UL, _UL_OFF):
            continue
        if c == _SO:
            level = min(2, level + 1)
            continue
        if c == _SI:
            level = 0
            continue
        if c == _SYN:
            holds += 1
            continue
        if level >= 2 or c in "\f\r":
            continue
        if not typed:
            units += 1
            continue
        drawing = level == 1
        prev = text[i - 1] if i > 0 else None
        nxt = text[i + 1] if i + 1 < len(text) else None
        if c == " ":
            if not blank(prev) and not blank(nxt):
                units += _DRAWN if drawing else 1
            continue
        if drawing:
            units += _DRAWN
        elif c == "\n" or alnum(c):
            units += 1
        else:
            units += 1 if (alnum(prev) or alnum(nxt)) else _DRAWN
    return (units * char_ms + holds * HOLD_MS + lead_ms) / 1000
