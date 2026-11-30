"""The one rule for what an answer puts on a terminal's screen (app/screen.py).

The terminal is one stream with one cursor. These pin where the cursor is left
— which is the whole interface between a program and the screen — against the
film's own lines.
"""

import pytest

from app.screen import fold_case, marker, said, stream_text
from app.systemwire import SystemWireError, parse_system_response
from app.wire import parse_response


def test_a_prompt_is_one_more_line_and_the_cursor_waits_two_spaces_after_its_colon():
    # LOGON:  Help Logon — typed on the line the machine asked on.
    assert stream_text("", "LOGON:") == "LOGON:  "
    assert stream_text("\nHELP NOT AVAILABLE\n\n", "LOGON:") == "\nHELP NOT AVAILABLE\n\n\nLOGON:  "


def test_a_display_whose_last_line_asks_leaves_the_cursor_on_it():
    # PLEASE CHOOSE ONE:  2 — no PROMPT needed; the last line is the question.
    assert stream_text("WHICH SIDE DO YOU WANT?\n\nPLEASE CHOOSE ONE:") == \
        "WHICH SIDE DO YOU WANT?\n\nPLEASE CHOOSE ONE:  "
    # Anything else that does not end its line gets one space of air.
    assert stream_text("BANNER", "Ready") == "BANNER\nReady "


def test_a_display_that_ends_on_a_blank_line_leaves_the_cursor_at_its_start():
    # GREETINGS PROFESSOR FALKEN. / a blank line / the cursor.
    assert stream_text("GREETINGS PROFESSOR FALKEN.\n\n") == "GREETINGS PROFESSOR FALKEN.\n\n"


def test_nothing_is_wrapped_around_a_display_and_nothing_is_invented():
    assert stream_text("ONE\nTWO\n") == "ONE\nTWO\n"
    assert stream_text("") == ""
    assert stream_text("", None) == ""


def test_a_dropped_line_gets_no_cursor_room():
    assert stream_text("\n--CONNECTION TERMINATED--", None, line_up=False) == \
        "\n--CONNECTION TERMINATED--"


def test_the_marker_says_only_whether_to_echo():
    assert marker() == "ECHO"
    assert marker(noecho=True) == "NOECHO"


def test_said_takes_the_layout_off():
    assert said("\fGREETINGS PROFESSOR FALKEN.\n\n") == "GREETINGS PROFESSOR FALKEN."
    assert said("\n\n\x0eA\nB\x0f\n\n") == "A\nB"
    assert said("\x1b[4mAWAITING FIRST STRIKE COMMAND\x1b[24m\n") == "AWAITING FIRST STRIKE COMMAND"


def test_a_caps_only_system_is_handed_capitals():
    assert fold_case("pencil") == "PENCIL"


# -- the wire carries what the rule needs ------------------------------------

def _system(*body: str) -> str:
    return "\n".join(["SYSTEM/1 wopr OK", "STATE 0", *body, "END"]) + "\n"


def test_noecho_is_an_attribute_the_program_sets_on_its_prompt():
    asked = parse_system_response(
        _system("DISPLAY 0", "PROMPT ACCESS CODE:", "NOECHO", "LINE UP"), "wopr")
    assert (asked.prompt, asked.noecho) == ("ACCESS CODE:", True)
    plain = parse_system_response(_system("DISPLAY 0", "PROMPT LOGON:", "LINE UP"), "wopr")
    assert (plain.prompt, plain.noecho) == ("LOGON:", False)
    # NOECHO describes a prompt; on its own it is not a line of the protocol.
    with pytest.raises(SystemWireError):
        parse_system_response(_system("DISPLAY 0", "NOECHO", "LINE UP"), "wopr")


def test_a_form_feed_survives_inside_a_display_line():
    # str.splitlines breaks on \f, which would cut the line in two and put the
    # block's count off by one. A program clears the screen by printing one.
    resp = parse_system_response(
        _system("DISPLAY 2", "\fGREETINGS PROFESSOR FALKEN.", "", "LINE UP"), "wopr")
    assert resp.display == "\fGREETINGS PROFESSOR FALKEN.\n"
    game = parse_response(
        "WOPR/1 gtw OK\nSTATE 1\nS\nDISPLAY 2\n\fAWAITING FIRST STRIKE COMMAND\n\n"
        "STATUS PLAYING\nEND\n", "gtw")
    assert game.display == "\fAWAITING FIRST STRIKE COMMAND\n"
