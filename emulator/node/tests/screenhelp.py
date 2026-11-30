"""Reading a terminal's side of /ws/session in tests.

One answer is whatever `output` frames arrive, then the turn marker (a
`prompt` frame: the far end is reading a line). `answer` returns the text of
the first and the payload of the second, so a test says what was on the screen
after a turn instead of counting frames.
"""

from __future__ import annotations

import json


def answer(ws) -> tuple[str, str]:
    text = ""
    while True:
        frame = json.loads(ws.receive_text())
        if frame["kind"] == "output":
            text += frame["payload"]
        elif frame["kind"] == "prompt":
            return text, frame["payload"]


def screen(ws) -> str:
    """Just the text of one answer."""
    return answer(ws)[0]


def send(ws, line: str) -> None:
    ws.send_text(json.dumps({"v": 1, "kind": "input", "payload": line, "eom": True}))
