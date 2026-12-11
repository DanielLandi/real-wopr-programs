"""Game titles, play words and the dossier's triggers are whole words (#266).

The scripted engine mirrors the Lisp F.D.P.'s tests on the turn
(find-game, wants-play-p, game-refusal-p, dossier-request-p), so it reads the
turn the way the Lisp does: as words, punctuation stripped, a title as the
full run of its words. A substring test read THE BRIDGE DISPLAY as a request
to play BRIDGE.
"""
import asyncio

from app.joshua import CHESS_OFFER, FALKEN_DOSSIER, ScriptedJoshua, refuses_game
from app.screen import said

CATALOG = {"bridge": "BRIDGE", "chess": "CHESS", "gtw": "GLOBAL THERMONUCLEAR WAR",
           "falkens-maze": "FALKEN'S MAZE"}


def reply_to(text, history=()):
    return asyncio.run(ScriptedJoshua(CATALOG).chat("s1", list(history), text))


def test_the_bridge_display_is_not_bridge():
    assert reply_to("THE BRIDGE DISPLAY IS BROKEN").start_game_id is None


def test_the_chessboard_is_not_chess():
    assert reply_to("THE CHESSBOARD OUTLETS").start_game_id is None


def test_a_deadline_is_not_a_death():
    reply = reply_to("FALKEN MISSED HIS DEADLINE")
    assert reply.seeks is None
    assert said(reply.text) != FALKEN_DOSSIER


def test_a_refusal_names_a_title_only_by_its_whole_words():
    titles = {t: g for g, t in CATALOG.items()}
    assert not refuses_game("I DON'T WANT THE CHESSBOARD", titles)
    assert refuses_game("I DON'T WANT CHESS.", titles)


def test_the_film_and_whole_titles_still_match():
    assert said(reply_to("Global Thermonuclear War".upper()).text) == CHESS_OFFER
    assert reply_to("LET'S PLAY BRIDGE.").start_game_id == "bridge"
    assert reply_to("LET'S PLAY FALKEN'S MAZE").start_game_id == "falkens-maze"
    assert reply_to("CHESS.").start_game_id == "chess"
    assert reply_to("LET'S PLAY GLOBAL THERMONUCLEAR").start_game_id is None
    dossier = reply_to("IS FALKEN DEAD?")
    assert dossier.seeks == "FALKEN" and said(dossier.text) == FALKEN_DOSSIER
