"""ClaudeJoshua's misconfiguration behaviour (deployment.md D5).

The engine only runs when JOSHUA_ENGINE=claude, and it is the one engine that
needs a secret. What happens when the secret is missing is a connection-level
concern: the Anthropic SDK raises TypeError from inside the request when no
auth header can be built, and TypeError is not an APIError, so it would escape
chat() and drop the socket instead of failing in character.
"""

from __future__ import annotations

import pytest

pytest.importorskip("anthropic", reason="anthropic not installed (pip install -e '.[prod]')")

from app.joshua import ClaudeJoshua  # noqa: E402


def _engine() -> ClaudeJoshua:
    return ClaudeJoshua("claude-haiku-4-5-20251001", 300, 15.0)


def test_missing_key_still_sends_an_auth_header(monkeypatch):
    """No key configured at all -> an empty header, which earns a 401 the
    engine answers with FALLBACK_LINE. Not a headerless request, which raises."""
    monkeypatch.delenv("ANTHROPIC_API_KEY", raising=False)

    client = _engine()._client

    assert client.api_key == ""
    # SDK 1.x sends the key as X-Api-Key, 2.x as Authorization: Bearer.
    assert client.auth_headers.keys() & {"X-Api-Key", "Authorization"}


def test_configured_key_is_used(monkeypatch):
    monkeypatch.setenv("ANTHROPIC_API_KEY", "sk-ant-test")

    assert _engine()._client.api_key == "sk-ant-test"


def test_explicit_key_beats_the_environment(monkeypatch):
    monkeypatch.setenv("ANTHROPIC_API_KEY", "sk-ant-env")

    engine = ClaudeJoshua("claude-haiku-4-5-20251001", 300, 15.0, api_key="sk-ant-explicit")

    assert engine._client.api_key == "sk-ant-explicit"


# -- the call Joshua places after a war was hung up on -------------------------

def _note_sent(status: str) -> str:
    """What the engine adds to the system prompt on the call-back, for a war
    the host says is <status>: the request is caught before it leaves."""
    import asyncio
    from types import SimpleNamespace

    from app.joshua import GAME_ROLE

    engine = _engine()
    sent: dict = {}

    async def create(**kwargs):
        sent.update(kwargs)
        return SimpleNamespace(content=[SimpleNamespace(type="text", text="OK.")])
    engine._client.messages.create = create
    history = [{"role": "assistant", "content": "GREETINGS PROFESSOR FALKEN."},
               {"role": GAME_ROLE, "content": f"gtw {status} 3 00:27"}]
    asyncio.run(engine.chat("s1", history, "Hello, are you still playing the game?"))
    return " ".join(block["text"] for block in sent["system"][1:])


def test_a_war_played_on_gets_the_films_two_lines_and_no_more():
    """The owner's 2026-12-06 decision: on the call-back the film's yes opens
    the answer to whether the game is still being played, then our figures;
    game or real is answered with the film's question. The rest of the
    film's exchange (a time to launch, kill ratios) is not said."""
    note = _note_sent("PLAYING")
    assert "OF COURSE." in note and "WHAT'S THE DIFFERENCE?" in note
    assert "DEFCON 3" in note and "00:27" in note
    assert "no time to launch, no kill ratios" in note


def test_a_held_war_is_never_said_to_be_still_played():
    """In the real world a war hung up on is held: the film's yes would be
    false. Game or real is still the film's question."""
    note = _note_sent("HELD")
    assert "Never answer OF COURSE." in note
    assert "held" in note and "WHAT'S THE DIFFERENCE?" in note
    assert "answer with the line OF COURSE." not in note


def test_a_war_that_is_over_gets_neither_line():
    note = _note_sent("NO-WIN")
    assert "over, nobody won" in note
    assert "OF COURSE." not in note and "WHAT'S THE DIFFERENCE?" not in note
