"""The wall is told the ending in character times; the host says how long one is."""

import json

from app.scenefeed import SCENE_PREFIX, scene_line


def test_the_scene_is_timed_by_the_line_the_relay_gives_the_surface():
    feed = "ZULU 01:09  DEFCON 1\nAT 0 TTT .........\nAT 22 TTT X........\nAT 640 GREETING"
    line = scene_line(feed, "home-terminal")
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
    assert scene_line("ZULU 00:00  DEFCON 5", "home-terminal") is None


def test_only_the_scenes_own_beats_reach_the_shared_wall():
    feed = "\n".join([
        "AT 1 HELLO",                       # that he answered: yes
        "AT 2 HELLO anything a visitor typed",  # what he typed: never
        "AT 3 SAY hello everyone",          # a beat the wall does not know
        "AT 4 TTT <script>....",            # a board that is not a board
        "AT 5 STRATEGY 7 USSR CHINA ATTACK",
        "AT 6 STRATEGY 8 " + "X" * 60,      # longer than any strategy name
        "AT 6 LAUNCH 7",                    # its strike leaves
        "AT 6 LAUNCH MOSCOW",               # a row is a number
        "AT 7 NONE 7",
        "AT 8 CLEAR 8",                     # the maps dark before row 8
        "AT 8 CLEAR EVERYTHING",            # a row is a number
    ])
    events = json.loads(scene_line(feed, "home-terminal")[len(SCENE_PREFIX):])["events"]
    assert [(e["at"], e["what"], e["arg"]) for e in events] == [
        (1, "HELLO", ""), (5, "STRATEGY", "7 USSR CHINA ATTACK"), (6, "LAUNCH", "7"),
        (7, "NONE", "7"), (8, "CLEAR", "8")]


def test_a_strategys_flights_reach_the_wall_and_nothing_else_called_a_flight_does():
    # A flight is its row, where it leaves from, where it is bound (degrees
    # and one decimal) and its character times in the air: numbers, all of it.
    feed = "\n".join([
        "AT 658 LAUNCH 7",
        "AT 658 TRK 7 82.8 52.5 116.4 39.9 21",     # Aleysk to Peking
        "AT 660 TRK 7 -111.2 47.5 37.6 55.8 19",    # west and south are negative
        "AT 661 TRK 7 ALEYSK PEKING",               # a place is not a name
        "AT 661 TRK 7 82.8 52.5 116.4 39.9",        # no time in the air
        "AT 661 TRK 7 82.8 52.5 116.4 39.9 21 <b>", # nothing after it
        "AT 661 TRK 7 82.8 52.5 1e9 39.9 21",       # not a longitude
        "AT 661 TRK 82.8 52.5 116.4 39.9 21",       # no row
        "AT 688 NONE 7",
    ])
    events = json.loads(scene_line(feed, "home-terminal")[len(SCENE_PREFIX):])["events"]
    assert [(e["at"], e["what"], e["arg"]) for e in events] == [
        (658, "LAUNCH", "7"), (658, "TRK", "7 82.8 52.5 116.4 39.9 21"),
        (660, "TRK", "7 -111.2 47.5 37.6 55.8 19"), (688, "NONE", "7")]


def test_the_code_found_lands_among_the_boards_in_the_order_things_happen():
    # The executive lists a game's own beats first and then its own, so CODE
    # (three seconds before the self-play ends) comes after boards it precedes.
    feed = "AT 0 TTT .........\nAT 700 TTT X........\nAT 717 TTT XO.......\nAT 655 CODE\nAT 721 DARK"
    events = json.loads(scene_line(feed, "home-terminal")[len(SCENE_PREFIX):])["events"]
    assert [(e["at"], e["what"]) for e in events] == [
        (0, "TTT"), (655, "CODE"), (700, "TTT"), (717, "TTT"), (721, "DARK")]


def test_line_seconds_follows_the_relay_rule(monkeypatch):
    """What the war's clock waits for: a report typed on David's line takes
    seconds (words typed, the blank runs skipped), the same report on NORAD's
    circuit next to nothing, and fast mode nothing at all."""
    from app.scenefeed import line_seconds

    monkeypatch.delenv("COMMS_MODE", raising=False)
    report = ("\nGAME TIME ELAPSED:          0 HRS  9 MIN   0 SEC\n"
              "ESTIMATED TIME REMAINING:   1 HRS  0 MIN   0 SEC\n")
    david = line_seconds(report, "home-terminal")
    assert 3.0 < david < 5.0, david
    assert line_seconds(report, "norad-terminal") < 0.2
    # Drawn and put-down-at-once text cost less than typed; a SYN holds.
    assert line_seconds("\x0e" + "-" * 100 + "\x0f", "home-terminal") < \
        line_seconds("A" * 100, "home-terminal")
    assert line_seconds("\x16" * 22, "norad-terminal") >= 1.0
    monkeypatch.setenv("COMMS_MODE", "fast")
    assert line_seconds(report, "home-terminal") == 0.0
