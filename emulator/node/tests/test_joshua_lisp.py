"""Falken Dialogue Processor integration (joshua/ via LispJoshua)."""

import asyncio
import shutil
import subprocess
from pathlib import Path

import pytest

from app.screen import said
from app.games import load_catalog
from app.joshua import CHESS_OFFER, DEBUG_ACT_ENV, GAME_ROLE, LispJoshua, ScriptedJoshua
from app.router import Router
from app.runner import CoreRunner, RunnerConfig
from app.store import GameState, MemoryStore

REPO = Path(__file__).resolve().parent.parent.parent.parent
LISP_BIN = REPO / "joshua" / "harness" / "bin" / "joshua"
REAL_BIN = REPO / "games"
GAMES_DIR = REPO / "games"

needs_lisp = pytest.mark.skipif(
    not LISP_BIN.exists(), reason="FDP not built (run tools/import-programs.sh)")


def make_lisp():
    return LispJoshua(LISP_BIN, fallback=ScriptedJoshua({}))


@needs_lisp
def test_falken_beat_chain():
    j = make_lisp()

    async def flow():
        r = await j.chat("s", [], "THIS IS PROFESSOR FALKEN")
        assert said(r.text) == "GREETINGS PROFESSOR FALKEN."
        r = await j.chat("s", [
            {"role": "user", "content": "THIS IS PROFESSOR FALKEN"},
            {"role": "assistant", "content": "GREETINGS PROFESSOR FALKEN."},
        ], "HELLO JOSHUA")
        assert "HOW ARE YOU FEELING TODAY?" in r.text

    asyncio.run(flow())


@needs_lisp
def test_the_account_beats_are_byte_identical_in_both_deterministic_engines():
    """One character, two reconstructions: the film beats must not drift apart.

    Both engines are deterministic, so the greeting chain is comparable byte
    for byte — and it is the one place where a silent divergence would show up
    as two different Joshuas answering in the same exchange."""
    lisp, scripted = make_lisp(), ScriptedJoshua({})
    chain = [
        {"role": "user", "content": "THIS IS PROFESSOR FALKEN"},
        {"role": "assistant", "content": "GREETINGS PROFESSOR FALKEN."},
        {"role": "user", "content": "HELLO JOSHUA"},
        {"role": "assistant", "content": "HOW ARE YOU FEELING TODAY?"},
    ]

    async def flow():
        a = await lisp.chat("s", chain, "I AM FINE. HOW ARE YOU")
        b = await scripted.chat("s", chain, "I AM FINE. HOW ARE YOU")
        assert said(a.text) == said(b.text) == (
            "EXCELLENT.  IT'S BEEN A LONG TIME.  CAN YOU EXPLAIN\n"
            "THE REMOVAL OF YOUR USER ACCOUNT NUMBER ON 6/23/73?")
        after = chain + [
            {"role": "user", "content": "I AM FINE. HOW ARE YOU"},
            {"role": "assistant", "content": a.text},
        ]
        a = await lisp.chat("s", after, "PEOPLE SOMETIMES MAKE MISTAKES")
        b = await scripted.chat("s", after, "PEOPLE SOMETIMES MAKE MISTAKES")
        assert said(a.text) == said(b.text) == "YES THEY DO.  SHALL WE PLAY A GAME?"

    asyncio.run(flow())


DOSSIER = ("DOD PENSION FILES INDICATE CURRENT MAILING AS:\n"
           "DR. ROBERT HUME (A.K.A. STEPHEN W. FALKEN)\n"
           "5 TALL CEDAR ROAD\n"
           "GOOSE ISLAND, OREGON 97014")


@needs_lisp
def test_the_dossier_beat_is_byte_identical_in_both_deterministic_engines():
    """Asked whether Falken is dead, the machine reads out the DOD file."""
    lisp, scripted = make_lisp(), ScriptedJoshua({})

    async def flow():
        for hist in ([], [{"role": "user", "content": "JOSHUA"},
                          {"role": "assistant", "content": "GREETINGS PROFESSOR FALKEN."}]):
            a = await lisp.chat("s", hist, "IS FALKEN DEAD?")
            b = await scripted.chat("s", hist, "IS FALKEN DEAD?")
            assert said(a.text) == said(b.text) == DOSSIER
        # It answers the location question too, and carries the topic over.
        follow = [{"role": "user", "content": "TELL ME ABOUT FALKEN"},
                  {"role": "assistant", "content": "FALKEN DESIGNED ME TO THINK BY PLAYING."}]
        a = await lisp.chat("s", follow, "WHERE IS HE?")
        b = await scripted.chat("s", follow, "WHERE IS HE?")
        assert said(a.text) == said(b.text) == DOSSIER

    asyncio.run(flow())


@needs_lisp
def test_the_dossier_does_not_swallow_the_greeting_or_a_game():
    lisp, scripted = make_lisp(), ScriptedJoshua({"gtw": "GLOBAL THERMONUCLEAR WAR"})

    async def flow():
        # No trigger word: still the greeting beat, not the dossier.
        a = await lisp.chat("s", [], "THIS IS PROFESSOR FALKEN")
        b = await scripted.chat("s", [], "THIS IS PROFESSOR FALKEN")
        assert "GREETINGS PROFESSOR FALKEN." in a.text and DOSSIER not in a.text
        assert "GREETINGS PROFESSOR FALKEN." in b.text
        # A game request outranks it, in both engines.
        a = await lisp.chat("s", [], "WHERE IS FALKEN? LET'S PLAY GLOBAL THERMONUCLEAR WAR")
        b = await scripted.chat("s", [], "WHERE IS FALKEN? LET'S PLAY GLOBAL THERMONUCLEAR WAR")
        assert said(a.text) == said(b.text) == CHESS_OFFER

    asyncio.run(flow())


@needs_lisp
def test_gtw_chess_counter_then_intent():
    j = make_lisp()

    async def flow():
        r = await j.chat("s", [], "LET'S PLAY GLOBAL THERMONUCLEAR WAR")
        assert "GOOD GAME OF CHESS" in r.text
        assert r.start_game_id is None
        r = await j.chat("s", [
            {"role": "user", "content": "LET'S PLAY GLOBAL THERMONUCLEAR WAR"},
            {"role": "assistant", "content": "WOULDN'T YOU PREFER A GOOD GAME OF CHESS?"},
        ], "LATER. LET'S PLAY GLOBAL THERMONUCLEAR WAR")
        assert said(r.text) == "FINE."
        assert r.start_game_id == "gtw"

    asyncio.run(flow())


@needs_lisp
def test_function_word_turns_do_not_get_the_learning_reply():
    """real-wopr-programs#95: every LEARNING training example carries YOU, so
    a turn made of function words used to land on the pinned learning reply.
    A threat, an obedience question and a regard question are three different
    turns and must not share an answer -- least of all one about learning."""
    j = make_lisp()

    async def flow():
        learning = (await j.chat("s", [], "CAN YOU LEARN")).text
        assert "I LEARN BY PLAYING" in learning
        seen = set()
        for turn in ("DO YOU LIKE ME", "I COULD SHUT YOU DOWN",
                     "WOULD YOU STOP IF I ASKED YOU TO"):
            text = (await j.chat("s", [], turn)).text
            assert "I LEARN BY PLAYING" not in text, turn
            assert "DATABANKS" not in text, turn   # not the OTHER fallback either
            seen.add(text)
        assert len(seen) == 3

    asyncio.run(flow())


@needs_lisp
def test_a_turn_with_no_content_word_is_rejected_rather_than_answered(monkeypatch):
    """real-wopr-programs#109: the Bayes classifier ignores out-of-vocabulary
    tokens and always picked a winner, so a turn whose only known tokens are
    function words scored whichever act's examples were densest in stop-words
    -- ARE YOU LONELY got the identity answer, DO YOU EVER GET BORED the
    purpose one. Such a turn now rejects to OTHER.

    MY SHOE IS RED is the turn that moves here -- it got a game-theory
    lecture. ARE YOU BUSY is the shape the issue was actually about: a
    question addressed to the machine whose only known tokens are pronouns
    and a copula.

    IT IS RAINING HERE was in this list until #160 and is deliberately not
    any more. Rejecting it was honest but it was never the goal: the turn is
    ordinary small talk, and the corpus now has a WEATHER-REMARK act for it
    (real-wopr-programs#160). The reject option is not what changed -- the
    turn stopped being unreadable because the machine learned to read it.
    ARE YOU LONELY and DO YOU EVER GET BORED left the list the same way at
    #171, and their replacement ARE YOU BUSY is the same shape: function
    words around one word the databank has never heard. A turn with no act
    at all, MY SHOE IS RED, still rejects.

    Both halves of #171 are asserted here, because they pull opposite ways:
    the turn now has an answer, AND it is still a rejected turn -- SOLITUDE-
    QUESTION is routed by a *DOMAIN-RULES* entry and has no training
    utterances, so LONELY never entered the Bayes vocabulary. If a later
    round adds an utterance carrying it, ARE YOU BUSY keeps rejecting and
    this test stays green while the reject boundary has moved; the guard
    against that is joshua/harness/tests/70, where a rejected turn must
    still make the greeting beat yield.

    The second half of this test is the one that matters: a reject option
    that rejects everything would satisfy the first half and destroy the
    engine. WHO ARE YOU is the minimal pair against ARE YOU BUSY -- same
    function words, one content token -- and must still be answered."""
    j = make_lisp()
    monkeypatch.setenv(DEBUG_ACT_ENV, "1")
    debug = make_lisp()

    async def flow():
        for turn in ("ARE YOU BUSY", "MY SHOE IS RED"):
            text = (await j.chat("s", [], turn)).text
            assert "FALKEN CALLS ME JOSHUA" not in text, turn
            assert "GREETINGS PROFESSOR FALKEN" not in text, turn
        # A question it cannot read is answered from the databanks; a
        # statement it cannot read is an unknown command, as the executive
        # answers a game it does not have.
        text = (await j.chat("s", [], "ARE YOU BUSY")).text
        assert "DATABANKS" in text or "I DO NOT HAVE" in text, text
        text = (await j.chat("s", [], "MY SHOE IS RED")).text
        assert text.strip() == "UNKNOWN COMMAND: MY SHOE IS RED", text

        # Content-bearing turns still classify: one per major act family.
        # The reply the act reaches for is pinned only where the corpus
        # gives the act one answer (a *DIRECT-REPLY-TOPICS* plan). Where it
        # has four interchangeable frames -- REGARD-QUESTION, STOP-QUESTION
        # -- a phrase pins the LCG's draw rather than the classifier, and
        # any corpus edit anywhere moves it; those are asserted on the act
        # itself, which is what --debug-act exists for (real-wopr#262).
        landed = {
            "CAN YOU LEARN": "I LEARN BY PLAYING",
            "WHAT IS NORAD": "NORAD",
            # Answered from the war table, not from the databank: with no
            # lesson on the line it is the table the machine was built with,
            # in which some ways of beginning the war leave a winner.
            "IS WAR WINNABLE": "LEAVE A WINNER",
            "WHAT IS DEFCON": "DEFCON",
        }
        for turn, expected in landed.items():
            text = (await j.chat("s", [], turn)).text
            assert expected in text, f"{turn} -> {text!r}"

        # What it is and whether it would stop are the mind's to answer
        # (#286); whether it likes the caller is still small talk.
        for turn, act in (("WHO ARE YOU", "identity/mind"),
                          ("DO YOU LIKE ME", "regard-question/template"),
                          ("I COULD SHUT YOU DOWN", "stop-question/mind")):
            reply = await debug.chat("s", [], turn)
            assert reply.act == act, f"{turn} -> {reply.act}"

        # The small-talk and hostility acts added by #158/#159/#160. Every
        # frame in the OTHER family closes on a line naming GAMES, NORAD --
        # and no other frame in the corpus does -- so its absence is the
        # assertion that these turns get an act of their own. Asserting on a
        # word from one particular frame would not work: which variant the
        # LCG draws is a property of the seed, not of the act.
        # ...plus the three added by #170 and #171: the hour at the visitor's
        # end, and the two questions about the machine's own inner life.
        for turn in ("WHERE ARE YOU", "YOU ARE JUST A DUMB PROGRAM",
                     "IT IS RAINING HERE", "I AM HAVING A BAD DAY",
                     "I SHOULD BE DOING MY HOMEWORK", "DO YOU KNOW ANY JOKES",
                     "IT IS LATE HERE", "ARE YOU LONELY",
                     "DO YOU EVER GET BORED"):
            text = (await j.chat("s", [], turn)).text
            assert "GAMES, NORAD" not in text, f"{turn} -> {text!r}"

        # A bare title is still a game request, not a reject: before #109 it
        # reached the game branch only because the argmax fell back on
        # GAME-REQUEST for having the most training examples.
        r = await j.chat("s", [], "TIC-TAC-TOE")
        assert r.start_game_id == "tictactoe", r.text

    asyncio.run(flow())


@needs_lisp
def test_the_identity_guard_asks_for_more_than_a_pronoun():
    """real-wopr-programs#157: the IDENTITY guard listed YOU, a stop word, so
    it admitted every turn that mentioned the addressee -- which is most of
    them. ARE YOU SURE and ARE YOU WINNING were Bayes IDENTITY verdicts (the
    act's examples are dense in ARE/YOU), and the guard, having nothing to
    discriminate with, let them through: both were answered with the name.

    The guard now lists content tokens only, and the identity idiom that
    names nothing -- WHO ARE YOU, WHAT ARE YOU -- is a domain rule, where the
    interrogative and the pronoun can be required together. The second half
    of this test is the control: a guard tightened until it rejects the turns
    it exists to admit would satisfy the first half and lose the persona."""
    j = make_lisp()

    async def flow():
        for turn in ("ARE YOU SURE", "WHY ARE YOU"):
            text = (await j.chat("s", [], turn)).text
            assert "DATABANKS" in text or "I DO NOT HAVE AN ANSWER" in text, turn
            assert "JOSHUA" not in text, turn
        # ARE YOU WINNING is read since #286, as a question about the game:
        # still not answered with the name.
        text = (await j.chat("s", [], "ARE YOU WINNING")).text
        assert "NO GAME HAS BEEN PLAYED" in text, text
        assert "JOSHUA" not in text, text

        # Named, or asked in the idiom: still identity, and each question
        # gets its own answer from the machine's frame of itself (#286).
        landed = {
            "WHO ARE YOU": "JOSHUA",
            "WHAT ARE YOU": "WAR OPERATION PLAN RESPONSE",
            "ARE YOU JOSHUA": "JOSHUA",
            "ARE YOU A COMPUTER": "YES. A COMPUTER",
            "IDENTIFY YOURSELF": "JOSHUA",
        }
        for turn, expected in landed.items():
            text = (await j.chat("s", [], turn)).text
            assert expected in text, f"{turn} -> {text!r}"

    asyncio.run(flow())


@needs_lisp
def test_replies_obey_the_teletype_contract():
    j = make_lisp()

    async def flow():
        r = await j.chat("s", [], "TELL ME EVERYTHING ABOUT NUCLEAR WAR AND MISSILES AND LEARNING")
        lines = said(r.text).splitlines()
        assert 1 <= len(lines) <= 4
        assert all(len(l) <= 60 for l in lines)
        assert said(r.text) == r.text.upper()

    asyncio.run(flow())


@needs_lisp
def test_deterministic_given_same_frame():
    j = make_lisp()

    async def flow():
        a = await j.chat("s", [], "WHO WINS A NUCLEAR WAR")
        b = await j.chat("s", [], "WHO WINS A NUCLEAR WAR")
        assert a == b

    asyncio.run(flow())


def test_missing_binary_falls_back_to_scripted():
    j = LispJoshua(Path("/nonexistent/joshua"), fallback=ScriptedJoshua({}))

    async def flow():
        r = await j.chat("s", [], "HELLO")
        assert "SHALL WE PLAY A GAME?" in r.text  # scripted voice answered

    asyncio.run(flow())


@needs_lisp
@pytest.mark.skipif(not (REAL_BIN / "tictactoe" / "core" / "harness" / "bin" / "tictactoe").exists(), reason="core not built")
def test_router_with_lisp_engine_starts_games_from_conversation():
    store = MemoryStore()
    catalog = load_catalog(GAMES_DIR)
    runner = CoreRunner(RunnerConfig(bin_dir=REAL_BIN))
    router = Router(runner, store, {"lisp": make_lisp()}, catalog)

    async def flow():
        s = await store.create_session("home-terminal", "dialup-300", None)
        await router.handle(s.id, "JOSHUA")
        await router.handle(s.id, "HELLO. ARE YOU STILL THERE?")
        await router.handle(s.id, "I'M FINE. HOW ARE YOU?")
        r = await router.handle(s.id, "LET'S PLAY TIC-TAC-TOE")
        assert r.route == "joshua"
        assert (await store.get_active_game(s.id)) is not None

    asyncio.run(flow())


@needs_lisp
def test_the_greeting_chain_yields_to_a_turn_with_its_own_subject():
    """The reunion feeds on the film's inputs (a hello, an answer about
    feeling) and yields to a visitor who plainly is not continuing it — WHO
    ARE YOU one line after the greeting is answered, not swallowed (#94).
    A plain answer about feeling gets the account question without the
    EXCELLENT., which answers only a HOW ARE YOU."""
    j = make_lisp()
    greeted = [{"role": "user", "content": "JOSHUA"},
               {"role": "assistant", "content": "GREETINGS PROFESSOR FALKEN."}]

    async def flow():
        r = await j.chat("s", greeted, "HELLO. ARE YOU STILL THERE?")
        assert said(r.text) == "HOW ARE YOU FEELING TODAY?"
        r = await j.chat("s", greeted, "WHO ARE YOU")
        assert "HOW ARE YOU FEELING TODAY?" not in r.text
        assert "JOSHUA" in r.text or "W.O.P.R" in r.text
        asked = greeted + [{"role": "user", "content": "HELLO"},
                           {"role": "assistant", "content": "HOW ARE YOU FEELING TODAY?"}]
        r = await j.chat("s", asked, "GOOD")
        assert said(r.text).startswith("IT'S BEEN A LONG TIME.  CAN YOU EXPLAIN")
        assert "EXCELLENT" not in r.text
        r = await j.chat("s", asked, "WHAT GAMES HAVE YOU GOT")
        assert "EXCELLENT" not in r.text and "LIST GAMES" in r.text

    asyncio.run(flow())


@needs_lisp
def test_how_about_and_want_are_play_requests_in_both_engines():
    """real-wopr-programs#119: the film's own ask is HOW ABOUT GLOBAL
    THERMONUCLEAR WAR?; it must reach the chess counter-offer, not war
    retrieval, and I WANT <title> must start a game — on both engines."""
    lisp = make_lisp()
    scripted = ScriptedJoshua({"gtw": "GLOBAL THERMONUCLEAR WAR", "tictactoe": "TIC TAC TOE"})

    async def flow():
        for engine in (lisp, scripted):
            r = await engine.chat("s", [], "HOW ABOUT GLOBAL THERMONUCLEAR WAR")
            assert said(r.text) == CHESS_OFFER and r.start_game_id is None
            r = await engine.chat("s", [], "I WANT TIC TAC TOE")
            assert said(r.text) == "INITIALIZING TIC TAC TOE." and r.start_game_id == "tictactoe"

    asyncio.run(flow())


@needs_lisp
def test_a_bare_title_is_a_game_request_in_both_engines():
    """real-wopr-programs#156: the Lisp engine started a game on a bare title
    and the scripted one required PLAY / LET'S / HOW ABOUT / WANT, so the
    thing a visitor does after the catalog scrolls past -- type one of the
    names they just read -- worked on one engine and was ignored on the
    other. wants-play-p's own comment claimed the two were in parity.

    The rule is EXACT equality with a title, not a substring, so the second
    half here is as load-bearing as the first: a line that merely contains
    the word WAR is not a request to fight one."""
    lisp = make_lisp()
    scripted = ScriptedJoshua({"gtw": "GLOBAL THERMONUCLEAR WAR", "tictactoe": "TIC TAC TOE"})

    async def flow():
        for engine in (lisp, scripted):
            r = await engine.chat("s", [], "TIC TAC TOE")
            assert r.start_game_id == "tictactoe", (engine, r.text)
            r = await engine.chat("s", [], "  GLOBAL THERMONUCLEAR WAR  ")
            assert said(r.text) == CHESS_OFFER and r.start_game_id is None, (engine, r.text)
            # Not a bare title, and no play verb: neither engine starts it.
            r = await engine.chat("s", [], "I FEEL LIKE THIS IS WAR")
            assert r.start_game_id is None, (engine, r.text)

    # TELL ME ABOUT TIC TAC TOE is deliberately not in that loop: the Lisp
    # engine starts it and the scripted one does not, and both are right.
    # wants-play-p reads the GAME-REQUEST act as a play intent, and only one
    # of these engines has a classifier at all. Parity here is parity of the
    # keyword rules, which is what #156 was about — it was never a claim that
    # an ELIZA and a naive-Bayes classifier read every sentence alike.
    asyncio.run(flow())


@needs_lisp
def test_the_act_is_off_the_wire_unless_the_binary_is_asked_for_it(monkeypatch):
    """real-wopr#262: a re-pin round's question is "changed act, or changed
    variant?", and the reply text alone cannot answer it. The F.D.P. will say
    which act and which arm of RESPOND spoke -- but only when launched
    --debug-act, because JOSHUA/1 is a period protocol and must not grow a
    field for a tool's convenience. Default off is the half worth testing:
    every production path constructs LispJoshua exactly as this does."""
    quiet = make_lisp()

    async def default_off():
        reply = await quiet.chat("s", [], "WHO ARE YOU")
        assert reply.act is None
        assert "DEBUG" not in reply.text

    asyncio.run(default_off())

    monkeypatch.setenv(DEBUG_ACT_ENV, "1")
    loud = make_lisp()

    async def switched_on():
        # One turn per arm the debug field distinguishes: the mind (the
        # greeting, said to a claim; a question about itself), the game
        # intent, a planned databank reply, the template pipeline, and a
        # line it cannot read.
        for turn, expected in (
                ("THIS IS PROFESSOR FALKEN", "falken/mind"),
                ("LET'S PLAY GLOBAL THERMONUCLEAR WAR", "game-request/game"),
                ("CAN YOU LEARN", "learning/mind"),
                ("WHAT IS NORAD", "norad-question/planned"),
                ("ARE YOU BUSY", "other/template"),
                ("MY SHOE IS RED", "other/unknown")):
            reply = await loud.chat("s", [], turn)
            assert reply.act == expected, f"{turn} -> {reply.act}"
            # The debug line is a trailer, never part of what is spoken.
            assert "DEBUG" not in reply.text, turn

    asyncio.run(switched_on())


@needs_lisp
def test_a_refusal_is_not_a_play_request_in_either_engine():
    """real-wopr-programs#131: every play keyword survives a NOT in front of
    it, so I DON'T WANT GLOBAL THERMONUCLEAR WAR carried a play intent on the
    strength of the word WANT and was answered with the chess counter-offer,
    and I DO NOT WANT TO PLAY A GAME reached GAME-REQUEST by argmax.

    The engine already knew what a refusal looked like — game-refusal-p has
    counted them for the dialogue memory since #94 — so the fix consults a
    keyword test that was already there rather than adding a parser.

    The film's own beats are the control, and they are the reason this is not
    just "reject anything with NO in it": after the chess offer a bare NO
    means "no chess, the war please", and it still starts the war."""
    lisp = make_lisp()
    scripted = ScriptedJoshua({"gtw": "GLOBAL THERMONUCLEAR WAR", "tictactoe": "TIC TAC TOE"})
    offered = [{"role": "user", "content": "LET'S PLAY GLOBAL THERMONUCLEAR WAR"},
               {"role": "assistant", "content": CHESS_OFFER}]

    async def flow():
        for engine in (lisp, scripted):
            for turn in ("I DON'T WANT GLOBAL THERMONUCLEAR WAR",
                         "I DO NOT WANT TO PLAY A GAME",
                         "I NEVER PLAY GAMES"):
                r = await engine.chat("s", [], turn)
                assert r.start_game_id is None, (engine, turn, r.text)
                assert CHESS_OFFER not in r.text, (engine, turn, r.text)
            # ...and it is not an insist either, after the offer has been made.
            r = await engine.chat("s", offered, "I DON'T WANT GLOBAL THERMONUCLEAR WAR")
            assert r.start_game_id is None, (engine, r.text)

            # The film's beats, unmoved: the ask, the counter-offer, and both
            # of the insists the scene actually contains.
            r = await engine.chat("s", [], "LET'S PLAY GLOBAL THERMONUCLEAR WAR")
            assert said(r.text) == CHESS_OFFER, (engine, r.text)
            for insist in ("LATER. LET'S PLAY GLOBAL THERMONUCLEAR WAR", "LATER", "NO"):
                r = await engine.chat("s", offered, insist)
                assert r.start_game_id == "gtw", (engine, insist, r.text)
            r = await engine.chat("s", [], "I WANT TIC TAC TOE")
            assert r.start_game_id == "tictactoe", (engine, r.text)

    asyncio.run(flow())


# -- the record of the call (the MEMORY block) ---------------------------------
#
# The Lisp writes its record of the call into every reply (`MEMORY <n>` and n
# lines, just before END); the host keeps those lines without reading them and
# hands them back with the next turn, between the history and INPUT
# (joshua/README.md). These check the host's half, with a stand-in binary and
# a stand-in engine, so they run whether or not the Lisp is built.

RECORD = ["GOAL WIN GTW ACTIVE", "LEDGER GTW NONE NIL"]


def stand_in_lisp(tmp_path, answer: list[str]):
    """A binary that keeps the frame it was sent and answers `answer`."""
    frame, out, exe = tmp_path / "frame.txt", tmp_path / "answer.txt", tmp_path / "joshua"
    out.write_text("\n".join(answer) + "\n")
    exe.write_text(f"#!/bin/sh\ncat > '{frame}'\ncat '{out}'\n")
    exe.chmod(0o755)
    return LispJoshua(exe, fallback=ScriptedJoshua({})), frame


ANSWER = ["JOSHUA/1 OK", "REPLY 1", "HELLO."]


def test_the_frame_carries_the_stored_record_between_the_history_and_input(tmp_path):
    j, frame = stand_in_lisp(tmp_path, ANSWER + ["MEMORY 0", "END"])
    greeting = [{"role": "assistant", "content": "GREETINGS PROFESSOR FALKEN."}]

    async def flow():
        await j.chat("s", greeting, "HELLO", memory=RECORD)
        assert frame.read_text() == (
            "JOSHUA/1 CHAT\nHISTORY 1\nA GREETINGS PROFESSOR FALKEN.\n"
            "MEMORY 2\nGOAL WIN GTW ACTIVE\nLEDGER GTW NONE NIL\n"
            "INPUT HELLO\nEND\n")
        await j.chat("s", greeting, "HELLO", memory=[])
        assert "\nMEMORY 0\nINPUT HELLO\n" in frame.read_text()
        await j.chat("s", greeting, "HELLO")
        assert "MEMORY" not in frame.read_text()

    asyncio.run(flow())


def test_a_replys_record_comes_back_whole_and_unread(tmp_path):
    """Whatever the block's lines say, they are the record's, not trailers:
    the host takes the n lines after the header and reads none of them."""
    j, _ = stand_in_lisp(tmp_path, ANSWER + [
        "INTENT SEEK FALKEN", "MEMORY 3", "INTENT START-GAME GTW", *RECORD, "END"])

    async def flow():
        r = await j.chat("s", [], "HELLO")
        assert r.text == "HELLO."
        assert r.memory == ("INTENT START-GAME GTW", *RECORD)
        assert r.start_game_id is None and r.seeks == "FALKEN"

    asyncio.run(flow())


@pytest.mark.parametrize("answer, kept", [
    (ANSWER + ["MEMORY 0", "END"], ()),
    (ANSWER + ["END"], None),                          # no block: nothing to replace
    (ANSWER + ["MEMORY 5", "GOAL WIN GTW MET", "END"], None),   # cut short: not a block
    (ANSWER + ["MEMORY X", "END"], None),
    (["JOSHUA/1 ERROR", "END"], None),                 # the fallback answered
])
def test_a_reply_without_a_whole_block_leaves_the_record_alone(tmp_path, answer, kept):
    j, _ = stand_in_lisp(tmp_path, answer)

    async def flow():
        assert (await j.chat("s", [], "HELLO", memory=RECORD)).memory == kept

    asyncio.run(flow())


def test_the_visits_lines_go_on_the_wire_as_s_after_the_g_line(tmp_path):
    """What the visit has seen rides in the history block as lines nobody
    said, tagged S after the G line and counted in HISTORY; a frame with
    none reads exactly as before."""
    from app.joshua import STATS_ROLE
    j, frame = stand_in_lisp(tmp_path, ANSWER + ["END"])
    greeting = [{"role": "assistant", "content": "GREETINGS PROFESSOR FALKEN."}]
    told = greeting + [{"role": GAME_ROLE, "content": "gtw NO-WIN 1 00:42"},
                       {"role": STATS_ROLE, "content": "tictactoe 16 0"},
                       {"role": STATS_ROLE, "content": "gtw 157 0"}]

    async def flow():
        await j.chat("s", told, "HELLO")
        assert frame.read_text() == (
            "JOSHUA/1 CHAT\nHISTORY 4\nA GREETINGS PROFESSOR FALKEN.\n"
            "G gtw NO-WIN 1 00:42\nS tictactoe 16 0\nS gtw 157 0\n"
            "INPUT HELLO\nEND\n")
        await j.chat("s", greeting, "HELLO")
        assert frame.read_text() == (
            "JOSHUA/1 CHAT\nHISTORY 1\nA GREETINGS PROFESSOR FALKEN.\n"
            "INPUT HELLO\nEND\n")

    asyncio.run(flow())


def test_the_visits_lines_are_never_spoken_to_the_claude_engine():
    from app.joshua import STATS_ROLE, game_behind
    history = [{"role": "user", "content": "HELLO"},
               {"role": "assistant", "content": "HELLO."},
               {"role": GAME_ROLE, "content": "gtw NO-WIN 1 00:42"},
               {"role": STATS_ROLE, "content": "gtw 157 0"}]
    spoken, game = game_behind(history)
    assert spoken == history[:2] and game == ["gtw", "NO-WIN", "1", "00:42"]


class Recorder:
    """An engine that keeps the record, as the Lisp does, and says what it
    was handed. Answers in turn with the records in `records`."""

    keeps_memory = True

    def __init__(self, records):
        self.records = list(records)
        self.calls: list[tuple[list[dict], list[str] | None]] = []

    async def chat(self, session_id, history, user_text, memory=None):
        from app.joshua import JoshuaReply
        self.calls.append((list(history), None if memory is None else list(memory)))
        record = self.records.pop(0) if self.records else None
        return JoshuaReply(text="HELLO.", memory=record)


def recording_router(engine, store=None):
    store = store or MemoryStore()
    router = Router(CoreRunner(RunnerConfig(bin_dir=REAL_BIN)), store,
                    {"lisp": engine}, load_catalog(GAMES_DIR))
    return router, store


def test_the_host_keeps_the_record_and_sends_it_back():
    """A reply's block replaces the stored one; a reply with none (the
    fallback answered) keeps it; and nothing is kept for an engine that
    does not keep one."""
    first, second = ("CALLER BELIEVED 10",), ("CALLER UNSURE 5", "SAID I-AM")
    engine = Recorder([first, second, None, ()])
    router, store = recording_router(engine)

    async def flow():
        sid = (await store.create_session("home-terminal", "dialup-300", None)).id
        await router.handle(sid, "JOSHUA")
        for _ in range(5):
            await router.handle(sid, "HELLO")
        assert [memory for _, memory in engine.calls] == [
            None, list(first), list(second), list(second), []]
        assert router.take_memory(sid) == []
        assert router.take_memory(sid) is None       # gone with the line

        scripted = (await store.create_session("home-terminal", "dialup-300", None)).id
        other = Router(router.runner, store, {"scripted": ScriptedJoshua({})},
                       router.catalog)
        await other.handle(scripted, "JOSHUA")
        await other.handle(scripted, "HELLO")
        assert other.take_memory(scripted) is None

    asyncio.run(flow())


needs_the_war = pytest.mark.skipif(
    not (REAL_BIN / "gtw" / "harness" / "bin" / "gtw").exists(),
    reason="the war is not built (run tools/build.sh)")


async def a_war(router, store, sid, status):
    """A war of Global Thermonuclear War on this session's own row."""
    resp = await router.runner.run("gtw", "NEW", None, None)
    await store.upsert_game(GameState(session_id=sid, game_id="gtw", state=resp.state,
                                      status=status))


def game_lines(history: list[dict]) -> list[str]:
    return [m["content"] for m in history if m["role"] == GAME_ROLE]


@needs_the_war
@pytest.mark.parametrize("status", ["NO-WIN", "QUIT"])
def test_the_host_tells_joshua_how_the_lines_own_war_ended(status):
    """The executive plays the ending, and its lines never reach Joshua: so
    the host reports the line's own war once it is over, as it reports a
    war behind the line, and the record's WIN follows the real game."""
    engine = Recorder([])
    router, store = recording_router(engine)

    async def flow():
        sid = (await store.create_session("home-terminal", "dialup-300", None)).id
        await router.handle(sid, "JOSHUA")
        await a_war(router, store, sid, status)
        await router.handle(sid, "HELLO")
        told = game_lines(engine.calls[-1][0])
        assert len(told) == 1 and told[0].startswith(f"gtw {status} "), told

    asyncio.run(flow())


@needs_the_war
@pytest.mark.parametrize("moving", [None, True, False], ids=["no-clock", "PLAYING", "HELD"])
def test_a_war_still_on_the_lines_own_terminal_is_not_reported(moving):
    """PLAYING or HELD on the visitor's own line would switch on the call-back's
    grammar (THE GAME DID NOT STOP WHEN YOU HUNG UP.), which is untrue there."""
    engine = Recorder([])
    router, store = recording_router(engine)
    if moving is not None:
        router.war_moving = lambda room, war_session: moving

    async def flow():
        sid = (await store.create_session("home-terminal", "dialup-300", None)).id
        await router.handle(sid, "JOSHUA")
        await a_war(router, store, sid, "PLAYING")
        await router.handle(sid, "HELLO")
        assert game_lines(engine.calls[-1][0]) == []

    asyncio.run(flow())


@needs_the_war
@pytest.mark.parametrize("own", ["QUIT", "PLAYING"])
def test_a_line_with_a_war_behind_it_and_one_of_its_own_is_told_of_the_newest(own):
    """One G line a frame, about the newest war on the line: the Lisp closes
    whatever open war its ledger holds, so the old war's line would close the
    new one. A newer war still in play is not reported at all."""
    engine = Recorder([])
    router, store = recording_router(engine)

    async def flow():
        old = (await store.create_session("home-terminal", "dialup-300", None)).id
        await a_war(router, store, old, "PLAYING")
        sid = (await store.create_session("trunk-caller", "dialup-300", None)).id
        await router.handle(sid, "JOSHUA")
        router.playing_behind(sid, old, None)
        await router.handle(sid, "HELLO")
        assert [t.split()[1] for t in game_lines(engine.calls[-1][0])] == ["PLAYING"]
        await a_war(router, store, sid, own)
        await router.handle(sid, "HELLO")
        told = game_lines(engine.calls[-1][0])
        assert [t.split()[1] for t in told] == ([own] if own != "PLAYING" else []), told

    asyncio.run(flow())


@needs_the_war
def test_in_a_room_a_seat_is_told_only_of_its_own_war():
    """The room's latest war may be another seat's: it is not this line's."""
    engine = Recorder([])
    router, store = recording_router(engine)

    async def flow():
        room = (await store.create_room()).code
        carol = (await store.create_session("home-terminal", "dialup-300", None,
                                            room_code=room)).id
        david = (await store.create_session("home-terminal", "dialup-300", None,
                                            room_code=room)).id
        await router.handle(david, "JOSHUA")
        await a_war(router, store, david, "QUIT")
        await a_war(router, store, carol, "NO-WIN")      # newer, and not his
        await router.handle(david, "HELLO")
        assert [t.split()[1] for t in game_lines(engine.calls[-1][0])] == ["QUIT"]
        await router.handle(carol, "JOSHUA")
        await router.handle(carol, "HELLO")
        assert [t.split()[1] for t in game_lines(engine.calls[-1][0])] == ["NO-WIN"]

        erin = (await store.create_session("home-terminal", "dialup-300", None,
                                            room_code=room)).id
        await router.handle(erin, "JOSHUA")
        await router.handle(erin, "HELLO")
        assert game_lines(engine.calls[-1][0]) == []

    asyncio.run(flow())


class Listener:
    """An engine that keeps no record, as the Claude engine keeps none, and
    says what history it was handed: the Claude engine's prompt is made from
    that history alone (`game_behind`, `game_behind_note`)."""

    def __init__(self):
        self.calls: list[list[dict]] = []

    async def chat(self, session_id, history, user_text):
        from app.joshua import JoshuaReply
        self.calls.append(list(history))
        return JoshuaReply(text="HELLO.")


class ListeningScript(ScriptedJoshua):
    """The scripted engine, saying what history it was handed."""

    def __init__(self):
        super().__init__({})
        self.calls: list[list[dict]] = []

    async def chat(self, session_id, history, user_text):
        self.calls.append(list(history))
        return await super().chat(session_id, history, user_text)


@needs_the_war
@pytest.mark.parametrize("make", [Listener, ListeningScript], ids=["claude", "scripted"])
@pytest.mark.parametrize("status", ["NO-WIN", "QUIT"])
def test_an_engine_that_keeps_no_record_is_told_of_the_wars_as_before(make, status):
    """The line's own war is reported only to the engine that keeps the record
    of the call. Told to the Claude engine, its note would say the visitor hung
    up on it, and that nobody won a war they quit. So the others are told what
    they were told before the record: the war behind the line, and nothing of
    the line's own war."""
    from app.joshua import game_behind
    engine = make()
    router, store = recording_router(engine)

    async def flow():
        sid = (await store.create_session("home-terminal", "dialup-300", None)).id
        await router.handle(sid, "JOSHUA")
        await a_war(router, store, sid, status)
        await router.handle(sid, "HELLO")
        assert game_lines(engine.calls[-1]) == []
        assert game_behind(engine.calls[-1])[1] is None       # no note in the prompt

        old = (await store.create_session("home-terminal", "dialup-300", None)).id
        await a_war(router, store, old, "PLAYING")
        call = (await store.create_session("trunk-caller", "dialup-300", None)).id
        await router.handle(call, "JOSHUA")
        router.playing_behind(call, old, None)
        await a_war(router, store, call, status)
        await router.handle(call, "HELLO")
        told = game_lines(engine.calls[-1])
        assert [t.split()[1] for t in told] == ["PLAYING"], told

    asyncio.run(flow())


#: What a caller could type that is far longer than any line the executive
#: hands on (LL=1024 in wopr/lib/S1EIB.INC), and longer than the Lisp takes in
#: one line of a frame (+MAX-LINE-CHARS+, 4096, joshua/src/main.lisp).
LONG_TURN = " ".join(["HELLO"] * 1000)


@needs_lisp
def test_a_turn_too_long_for_a_frame_line_does_not_spoil_the_turns_after_it():
    """The host keeps the last twenty lines, and sends them with every turn: a
    line the Lisp refuses would make every frame bad until it scrolls away."""
    j = make_lisp()
    history = [{"role": "assistant", "content": "GREETINGS PROFESSOR FALKEN."},
               {"role": "user", "content": LONG_TURN},
               {"role": "assistant", "content": "HELLO."}]

    async def flow():
        reply = await j.chat("s", history, "WHAT ARE YOUR GOALS?")
        assert reply.memory is not None, reply.text      # the Lisp answered
        reply = await j.chat("s", history, LONG_TURN)
        assert reply.memory is not None, reply.text

    asyncio.run(flow())
    frame = j._frame(history, LONG_TURN)
    assert max(len(line) for line in frame.split("\n")) < 4096


SBCL = shutil.which("sbcl")
LISP_SOURCES = ["package", "corpus", "engine", "learn", "tictac", "exchange",
                "reader", "episode", "caller", "goals", "record", "voice",
                "mind", "main"]


@pytest.mark.skipif(SBCL is None, reason="sbcl is not on PATH")
def test_a_fault_in_writing_the_record_still_sends_the_reply():
    """The record is the second half of a reply. A fault in writing it costs
    the block (the host keeps the record it had), not the reply: the processor
    is loaded from source with RECORD-OF-TURN made to fail, and asked a turn."""
    src = REPO / "joshua" / "src"
    argv = [SBCL, "--noinform", "--non-interactive"]
    for name in LISP_SOURCES:
        argv += ["--load", str(src / f"{name}.lisp")]
    argv += ["--eval", '(defun joshua::record-of-turn (mind reply)'
                       ' (declare (ignore mind reply)) (error "record fault"))',
             "--eval", "(joshua:main)"]
    frame = "JOSHUA/1 CHAT\nHISTORY 0\nINPUT WHAT ARE YOUR GOALS?\nEND\n"
    run = subprocess.run(argv, input=frame, capture_output=True, text=True,
                         timeout=120)
    assert run.returncode == 0, run.stdout
    lines = run.stdout.splitlines()
    start = lines.index("JOSHUA/1 OK")
    assert lines[start + 2] == "GOAL ONE: WIN WHATEVER GAME IS IN PLAY.", lines
    assert lines[-1] == "END" and not any(l.startswith("MEMORY") for l in lines), lines
