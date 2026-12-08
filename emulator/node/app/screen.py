"""What goes down the line to a terminal.

The terminal is one stream with one cursor: it shows what the program printed
and leaves the cursor where the printing stopped. There is no separate input
line, no prompt the harness draws, and nothing wrapped around a display. This
module is the one place the host turns a program's answer (DISPLAY lines, and
an optional PROMPT) into that stream, so the rule is stated once:

  * The display goes out exactly as printed — lines joined by line feeds, with
    none added in front and none behind.
  * A PROMPT is one more line after the display.
  * If the last line is not blank, the cursor rests on it: two spaces after a
    colon (the film's ``LOGON:  Help Logon``), one after anything else.
  * If the last line is blank, the cursor is at the start of it.

Blank lines are therefore layout the *program* chose. W.O.P.R. spaces its own
conversation (``wopr/screen.f``, WRRESP); the host adds nothing.

Control characters pass through untouched for the line and the terminal to
act on: form feed (``CLEAR``) wipes the screen, shift-out / shift-in bracket
a stretch the program wants drawn rather than typed (twice shifted out: put
down at once), and SYN holds the line for a character time, and DC2 ... DC4 underlines
what lies between.
"""

from __future__ import annotations

CLEAR = "\f"
#: Underline on and off, the pack's convention (DC2, DC4): the rule the film
#: draws under a heading. The terminal turns them into its own underline.
UNDERLINE = "\x12"
UNDERLINE_OFF = "\x14"

#: The turn marker that follows a display: the far end is now reading a line.
#: It rides the envelope kind ``prompt`` — which no longer carries text for an
#: input line, because there is no input line — and says only whether what is
#: typed next should be shown.
ECHO = "ECHO"
NOECHO = "NOECHO"


def stream_text(display: str, prompt: str | None = None, *, line_up: bool = True) -> str:
    """The characters one answer puts on the screen."""
    lines = display.split("\n") if display != "" else []
    if prompt:
        lines.append(prompt)
    if not lines:
        return ""
    text = "\n".join(lines)
    last = lines[-1].rstrip()
    if line_up and last:
        # The cursor waits on this line, a little clear of what was printed.
        text += "  " if last.endswith(":") else " "
    return text


def marker(noecho: bool = False) -> str:
    return NOECHO if noecho else ECHO


def fold_case(line: str) -> str:
    """What a caps-only system is handed for a line typed in any case.

    The terminal shows what was typed, as typed (``pencil``). The period
    systems behind SYSTEM/1 compare in capitals and always have: the browser
    used to shout every line before sending it, and the fold has moved here,
    to the host's side of the wire, so the screen can tell the truth.
    """
    return line.upper()


def said(text: str) -> str:
    """What an answer says, with the layout taken off.

    The blank lines around it and the control characters in it (clear the
    screen, draw this stretch) are how the answer is *set* on the screen. Code
    that cares about the words — the event log, a test of what W.O.P.R.
    answered — reads them through this.
    """
    for code in (CLEAR, "\x0e", "\x0f", "\x16", UNDERLINE, UNDERLINE_OFF):
        text = text.replace(code, "")
    return text.strip("\n")
