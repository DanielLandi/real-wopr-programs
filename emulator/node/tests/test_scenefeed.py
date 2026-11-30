"""The wall is told the ending in character times; the host says how long one is."""

import json

from app.scenefeed import SCENE_PREFIX, scene_line


def test_the_scene_is_timed_by_the_line_the_session_is_on():
    feed = "ZULU 01:09  DEFCON 1\nAT 0 TTT .........\nAT 22 TTT X........\nAT 640 GREETING"
    line = scene_line(feed, "dialup-220")
    assert line is not None and line.startswith(SCENE_PREFIX)
    scene = json.loads(line[len(SCENE_PREFIX):])
    assert scene["char_ms"] == round(1000 / 22, 3) and scene["lead_ms"] == 700
    # Only the timed lines: the rest of a game's feed is for the radar.
    assert scene["events"] == [
        {"at": 0, "what": "TTT", "arg": "........."},
        {"at": 22, "what": "TTT", "arg": "X........"},
        {"at": 640, "what": "GREETING", "arg": ""},
    ]


def test_a_feed_with_nothing_timed_tells_the_wall_nothing():
    assert scene_line("ZULU 00:00  DEFCON 5", "dialup-220") is None
