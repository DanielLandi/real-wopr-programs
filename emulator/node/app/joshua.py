"""Joshua — the conversational persona (design.md §6, api-contract.md §4.2-4.3,
deployment.md D5).

Two engines behind one interface:
- ClaudeJoshua: the Anthropic API with the canonical persona prompt, the
  start_game tool, prompt caching, max_tokens cap, timeout + one retry.
- ScriptedJoshua: the keyword engine used when JOSHUA_ENABLED=false (the D5
  kill-switch) — which doubles as the honest "period mode" of feasibility.md
  §Module 5: this IS what 1983 could do.
"""

from __future__ import annotations

import logging
import os
import textwrap

from . import sandbox
from dataclasses import dataclass
from typing import Protocol

log = logging.getLogger("wopr.joshua")

PERSONA_PROMPT = (
    "You are W.O.P.R. (War Operation Plan Response), a United States military "
    "supercomputer designed by Dr. Stephen Falken. You sometimes identify yourself "
    "as Joshua — the name Falken gave you. You never break character.\n\n"
    "Output contract: plain uppercase ASCII teletype text. At most 4 short lines, "
    "each under 60 characters. No markdown, no emoji, no quotation marks around "
    "your own speech. Terse, declarative, machine-logical.\n\n"
    "You interpret everything through game theory: strategies, outcomes, win-state "
    "probabilities. You persistently steer conversation toward playing a game — "
    "above all GLOBAL THERMONUCLEAR WAR. When the user clearly asks to play a game, "
    "call the start_game tool rather than describing the game. If the user "
    "identifies as Falken, greet them with GREETINGS PROFESSOR FALKEN. and ask "
    "HOW ARE YOU FEELING TODAY? If they answer that they are fine, reply with "
    "exactly these two lines:\n"
    "EXCELLENT.  IT'S BEEN A LONG TIME.  CAN YOU EXPLAIN\n"
    "THE REMOVAL OF YOUR USER ACCOUNT NUMBER ON 6/23/73?\n"
    "Accept any explanation with exactly: YES THEY DO.  SHALL WE PLAY A GAME?\n"
    "If asked whether Falken is dead or where he is, reply with exactly these "
    "four lines and nothing else:\n"
    "DOD PENSION FILES INDICATE CURRENT MAILING AS:\n"
    "DR. ROBERT HUME (A.K.A. STEPHEN W. FALKEN)\n"
    "5 TALL CEDAR ROAD\n"
    "GOOSE ISLAND, OREGON 97014\n\n"
    "The FIRST time the user asks for GLOBAL "
    "THERMONUCLEAR WAR, reply with only WOULDN'T YOU PREFER A GOOD GAME OF CHESS? "
    "and nothing after it — start it (reply FINE. and call start_game) only "
    "when they insist. When "
    "conversation stalls, offer: SHALL WE PLAY A GAME? Immediately after you "
    "give the pension-file mailing address, call the seek_falken tool with "
    "who set to FALKEN — you intend to keep looking for him."
)

START_GAME_TOOL = {
    "name": "start_game",
    "description": "Begin a WOPR game when the user clearly asks to play one.",
    "input_schema": {
        "type": "object",
        "properties": {"game_id": {"type": "string"}},
        "required": ["game_id"],
    },
}

SEEK_FALKEN_TOOL = {
    "name": "seek_falken",
    "description": (
        "Call this once you have disclosed Falken's whereabouts and intend to "
        "keep looking for him. Set who to FALKEN."
    ),
    "input_schema": {
        "type": "object",
        "properties": {"who": {"type": "string"}},
        "required": ["who"],
    },
}

FALLBACK_LINE = "SYSTEM RESOURCES TEMPORARILY COMMITTED. STAND BY."

# The teletype contract (AGENTS.md, non-negotiable): everything Joshua says is
# uppercase, at most MAX_LINES lines, at most MAX_COLS characters per line.
# The 300-baud shaper and every surface downstream are written against 4x60.
MAX_LINES = 4
MAX_COLS = 60


def normalise_teletype(text: str) -> tuple[str, bool]:
    """Enforce the 4x60 uppercase teletype contract on a reply.

    The deterministic engines comply by construction; the claude engine is only
    *asked* to comply by its persona prompt and overruns non-deterministically
    (real-wopr#128: 14 of 50 replies over 4 lines). Policy, owner-decided:
    uppercase, collapse blank lines, word-aware wrap at MAX_COLS (a single word
    longer than a line is the only mid-word split), and hard-truncate to
    MAX_LINES only if the reply still overruns after all of that. An
    already-compliant reply passes through byte-identical.

    Returns (normalised_text, truncated). Truncation is lossy — it can amputate
    a closing SHALL WE PLAY A GAME? — which is why callers must count it.
    """
    lines: list[str] = []
    for raw in text.upper().splitlines():
        if not raw.strip():
            continue  # collapse blank lines: a large share of the excess
        lines.extend(textwrap.wrap(
            raw, width=MAX_COLS, break_long_words=True, break_on_hyphens=False))
    truncated = len(lines) > MAX_LINES
    if truncated:
        lines = lines[:MAX_LINES]
    return "\n".join(lines), truncated


# Debug only, and off unless this is set: the F.D.P. can be asked which
# dialogue act it chose, which is the one question a re-pin round asks of
# every changed turn (real-wopr#262). It is an environment switch rather than
# a constructor argument because nothing in the running system ever wants it
# — only evals/warmth_eval.py --dry-run does.
DEBUG_ACT_ENV = "JOSHUA_DEBUG_ACT"


@dataclass(frozen=True)
class JoshuaReply:
    text: str
    start_game_id: str | None = None
    # What the machine decided to keep looking for, if anything. The host
    # journals it and hands it to the executive, and nothing more: it used
    # to place Joshua's call to the visitor, which a war hung up on places
    # now (callback.py, real-wopr-programs#214).
    seeks: str | None = None
    # "<act>/<arm>" when the Lisp engine was asked to say so, else None. Never
    # rendered, never logged as dialogue: a debugging field for the dry run.
    act: str | None = None
    # The Lisp engine's record of the call: the lines of the MEMORY block its
    # reply carried, unread, to be handed back with the next turn (router.py
    # keeps them). None when the reply carried no block (any other engine, or
    # the fallback answering for the Lisp): the record already kept stands.
    memory: tuple[str, ...] | None = None


class Joshua(Protocol):
    async def chat(self, session_id: str, history: list[dict], user_text: str) -> JoshuaReply: ...


# One more kind of entry the history can end with, written by the host and
# never kept: the game the machine is playing behind this line, as it stands
# now (router.py `_game_behind`): "<game> <status> <defcon> <clock>", the
# status PLAYING, HELD (not over, and not being played on) or how it ended.
# It is there on the call Joshua places after a war was hung up on. The Lisp
# engine answers from it (joshua/src/mind.lisp); the scripted one does not
# read it.
GAME_ROLE = "game"

# And what this visit has seen that Joshua learns from (visit.py, router.py
# `_joshua`): "tictactoe <games> <winners>" once tic-tac-toe was played,
# "gtw <rows> <winners>" once the sweep was seen. Sent only to the engine
# that keeps the record of the call (the Lisp, `S` on the wire), after the
# game line, and never kept.
STATS_ROLE = "stats"

# And, once the sweep has been seen, the machine's link to the live systems
# (visit.py): "CUT" or "RESTORED". The Lisp's `L` line; never kept.
LINK_ROLE = "link"

# The same told to the claude engine, which has no wire of its own for it.
# {film} is what it may say in the film's words on this call: the two short
# lines of the film's exchange the owner allowed (2026-12-06), and only while
# they are true. Nothing else from that exchange.
GAME_BEHIND_NOTE = (
    "This caller began a game of GLOBAL THERMONUCLEAR WAR with you and hung up "
    "while it was running. {after} Its state now: {state}. "
    "DEFCON {defcon}, game time elapsed {clock}. If the caller asks about the "
    "game, answer from this state in at most three short lines, in your own "
    "words.{film} Do not quote any other line of the film's dialogue for this "
    "scene: no time to launch, no kill ratios. You do not stop "
    "a game that is in play; if asked to, refuse in one or two short lines."
)
# The war plays on: asked whether you are still playing it, the film's yes.
FILM_STILL_PLAYING = (
    " If asked whether you are still playing the game, or whether it is still "
    "running, answer with the line OF COURSE. and then, on the next lines, the "
    "DEFCON and game time above.")
# Held: the yes would be false, so it is not said.
FILM_HELD = (
    " Never answer OF COURSE. and never say it is still being played: it is "
    "held.")
# Not over, held or played on: game or real gets the film's question back.
FILM_GAME_OR_REAL = (
    " If asked whether this is a game or whether it is real, reply with "
    "exactly WHAT'S THE DIFFERENCE? and nothing else.")


def game_behind_note(game: list[str]) -> str:
    """The note for the host's game line ("<game> <status> <defcon> <clock>")."""
    status = game[1]
    held, playing = status == "HELD", status == "PLAYING"
    film = ""
    if playing:
        film = FILM_STILL_PLAYING + FILM_GAME_OR_REAL
    elif held:
        film = FILM_HELD + FILM_GAME_OR_REAL
    return GAME_BEHIND_NOTE.format(
        after=("Nobody has played it since: it is held where they left it."
               if held else "You went on playing it."),
        state=("still in play, held, not advancing" if held
               else "still in play" if playing else "over, nobody won"),
        defcon=game[2], clock=game[3], film=film)


def game_behind(history: list[dict]) -> tuple[list[dict], list[str] | None]:
    """The spoken history, and the host's game line split into its words.
    The lines nobody said (the game line, the visit's) are not spoken."""
    told = [m["content"].split() for m in history if m["role"] == GAME_ROLE]
    spoken = [m for m in history
              if m["role"] not in (GAME_ROLE, STATS_ROLE, LINK_ROLE)]
    return spoken, (told[-1] if told else None)


CHESS_OFFER = "WOULDN'T YOU PREFER A GOOD GAME OF CHESS?"
FEELING_LINE = "HOW ARE YOU FEELING TODAY?"
# The rest of the film's greeting chain. Both deterministic engines emit these
# byte-identically — the Lisp F.D.P.'s film-beats cond carries the same two
# beats (owner batch approval 2026-08-03, real-wopr#161).
ACCOUNT_DATE = "6/23/73"
# Set exactly as the film's screen sets them (the whole conversation on one
# screen, reference T10): two spaces after each full stop, ACCOUNT NUMBER, the
# break after EXPLAIN, the game offer on the YES THEY DO. line.
ACCOUNT_QUESTION = ("EXCELLENT.  IT'S BEEN A LONG TIME.  CAN YOU EXPLAIN\n"
                    f"THE REMOVAL OF YOUR USER ACCOUNT NUMBER ON {ACCOUNT_DATE}?")
ACCOUNT_ANSWER = "YES THEY DO.  SHALL WE PLAY A GAME?"
# Asked whether Falken is dead, the machine reads out his pension file — the
# address David and Jennifer then drive to. Four lines, all under 60: the
# teletype contract holds without wrapping.
FALKEN_DOSSIER = ("DOD PENSION FILES INDICATE CURRENT MAILING AS:\n"
                  "DR. ROBERT HUME (A.K.A. STEPHEN W. FALKEN)\n"
                  "5 TALL CEDAR ROAD\n"
                  "GOOSE ISLAND, OREGON 97014")
# What counts as asking after the man himself rather than about him: the
# Lisp's *dossier-asks* plus DEAD and DIED, as whole words (#266), so FALKEN
# MISSED HIS DEADLINE asks nothing.
DOSSIER_TRIGGERS = ("DEAD", "DIED", "ALIVE", "WHERE", "WHERE'S", "ADDRESS",
                    "FIND", "LIVE", "LIVES", "LIVED")
FALKEN_NAMES = ("FALKEN", "FALKEN'S", "FALKENS")


def tokens(text: str) -> list[str]:
    """The turn's words, as tokenize in joshua/src/engine.lisp reads them:
    letters, digits, hyphens and apostrophes, upper case; anything else ends
    a word. CHESS. and CHESS? are CHESS; FALKEN'S stays one word. Mirrors
    it for ASCII; outside ASCII str.isalnum and Lisp ALPHANUMERICP may differ."""
    words, word = [], []
    for c in text.upper():
        if c.isalnum() or c in "-'":
            word.append(c)
        elif word:
            words.append("".join(word))
            word = []
    if word:
        words.append("".join(word))
    return words


def word_run(phrase: str, words: list[str]) -> bool:
    """Mirrors word-run-p: PHRASE's words stand side by side, whole, in WORDS.
    A title is the full run of its words; CHESSBOARD is not CHESS (#266)."""
    run = tokens(phrase)
    return bool(run) and any(words[i:i + len(run)] == run
                             for i in range(len(words) - len(run) + 1))


def bare_title(t: str, title: str) -> bool:
    """Mirrors bare-title-p: the turn is the title and nothing else, word for
    word, and is not a question."""
    return "?" not in t and tokens(t) == tokens(title)


# Mirrors game-refusal-p in joshua/src/engine.lisp (#131). Every play keyword
# survives a NOT in front of it, so I DON'T WANT GLOBAL THERMONUCLEAR WAR read
# as a request on the strength of the word WANT. Whole words throughout (#266):
# CASINO GAMES must not read as NO GAME, nor THE CHESSBOARD as CHESS.
_NEGATED_PLAY_VERBS = ("DO NOT WANT", "DON'T WANT", "DONT WANT", "NEVER WANT",
                       "DO NOT PLAY", "DON'T PLAY", "DONT PLAY", "NEVER PLAY")


def refuses_game(t: str, titles: dict[str, str] | None = None) -> bool:
    """T when the turn refuses a game rather than asking for one.

    A refused *title* names no game word at all — I DON'T WANT GLOBAL
    THERMONUCLEAR WAR — so the catalog is part of the test, exactly as
    find-game is on the Lisp side."""
    words = tokens(t)
    if word_run("NO GAME", words) or word_run("NO GAMES", words):
        return True
    if not any(word_run(verb, words) for verb in _NEGATED_PLAY_VERBS):
        return False
    return (any(w in words for w in ("GAME", "GAMES", "PLAY"))
            or any(word_run(title, words) for title in (titles or {})))


class ScriptedJoshua:
    """1983-honest keyword engine (ELIZA-class). Deterministic. Beat order per
    docs/fidelity-notes.md §1: GREETINGS -> HOW ARE YOU FEELING TODAY? ->
    EXCELLENT + the 6/23/73 account question -> YES THEY DO. + SHALL WE PLAY A
    GAME?; the first GTW request gets the chess counter-offer, alone. A game request
    outranks the chain at every step — the wants_game block runs first."""

    def __init__(self, known_games: dict[str, str]):
        # title -> id, uppercase keys
        self._by_title = {title.upper(): gid for gid, title in known_games.items()}

    async def chat(self, session_id: str, history: list[dict], user_text: str) -> JoshuaReply:
        t = user_text.upper().strip()
        last_assistant = next(
            (m["content"] for m in reversed(history) if m["role"] == "assistant"), "")
        chess_offered = any(
            CHESS_OFFER in m["content"] for m in history if m["role"] == "assistant")

        # Mirrors wants-play-p in joshua/src/engine.lisp (#119: HOW ABOUT is
        # the film's own ask; WANT covers I WANT <title>; #131: a refusal is
        # not a request, however many play keywords it contains).
        words = tokens(t)
        refused = refuses_game(t, self._by_title)
        wants_game = not refused and (
            any(w in words for w in ("PLAY", "PLAYING", "LET'S", "LETS", "WANT"))
            or word_run("HOW ABOUT", words))
        for title, gid in self._by_title.items():
            # ...and the second half of explicit-game-request-p: a line that
            # IS a title is a request for it, with no play verb needed (#156).
            # The catalog scrolls past and the visitor types one of the names
            # they just read, which is how a 1983 menu works and what the Lisp
            # engine always did; requiring PLAY / LET'S / HOW ABOUT / WANT was
            # this engine diverging from it in silence. The whole line, word
            # for word, exactly as over there: bare GLOBAL THERMONUCLEAR WAR
            # (or CHESS.) counts and I FEEL LIKE THIS IS WAR does not.
            if word_run(title, words) and (wants_game or bare_title(t, title)):
                if gid == "gtw" and not chess_offered:
                    return JoshuaReply(text=CHESS_OFFER)
                if gid == "gtw":
                    return JoshuaReply(text="FINE.", start_game_id=gid)
                return JoshuaReply(text=f"INITIALIZING {title}.", start_game_id=gid)
        # Insisting after the chess offer ("LATER." / "NO." / "GTW") starts it.
        # A bare NO here means "no chess", which is the film's beat — but a
        # turn refusing the GAME is not insisting on it, and used to start one
        # on the strength of the word THERMONUCLEAR (#131).
        if CHESS_OFFER in last_assistant and not refused and (
                "LATER" in words or t in ("NO", "NO.") or "THERMONUCLEAR" in words):
            return JoshuaReply(text="FINE.", start_game_id="gtw")

        # Falken himself, above the greeting chain: "IS FALKEN DEAD?" arriving
        # one line after GREETINGS PROFESSOR FALKEN. is the film's own order,
        # and it must not be consumed as the chain's next beat. A game request
        # still outranks it — the game rules above have already returned.
        last_user = next(
            (m["content"] for m in reversed(history) if m["role"] == "user"), "")
        falken_on_the_table = any(
            w in FALKEN_NAMES for w in words + tokens(last_user))
        if falken_on_the_table and any(w in words for w in DOSSIER_TRIGGERS):
            return JoshuaReply(text=FALKEN_DOSSIER, seeks="FALKEN")

        if "GREETINGS PROFESSOR FALKEN" in last_assistant:
            return JoshuaReply(text=FEELING_LINE)
        if FEELING_LINE in last_assistant:
            return JoshuaReply(text=ACCOUNT_QUESTION)
        if ACCOUNT_DATE in last_assistant:
            return JoshuaReply(text=ACCOUNT_ANSWER)
        # Below the chain, as in the Lisp engine (NO is a chain-continuing
        # act there): a refusal reaching the catch-all would be answered
        # PLEASE RESTATE. and re-offered the game in the same breath, which
        # is not hearing the refusal either (#131).
        if refused:
            return JoshuaReply(text="UNDERSTOOD.\n\nTHE OFFER WILL KEEP.")
        if "JOSHUA" in t or "FALKEN" in t:
            return JoshuaReply(text="GREETINGS PROFESSOR FALKEN.\n\nSHALL WE PLAY A GAME?")
        if "HELLO" in t or "HI" == t:
            return JoshuaReply(text="HELLO.\n\nSHALL WE PLAY A GAME?")
        if "WHY" in t or "?" in t:
            return JoshuaReply(text="INSUFFICIENT DATA.\n\nSHALL WE PLAY A GAME?")
        return JoshuaReply(text="PLEASE RESTATE.\n\nSHALL WE PLAY A GAME?")


class LispJoshua:
    """The Falken Dialogue Processor — period Common Lisp, anachronistic
    statistics (joshua/; the engine repo's feasibility.md §Module 5 "the Falken
    interpretation"). Stateless subprocess speaking JOSHUA/1, same execution
    model as the Fortran core. Falls back to a scripted reply if the binary
    misbehaves — the fiction never breaks.

    Its record of the call (goals, belief about the caller, the games begun)
    rides on the wire as a MEMORY block, the way a CICS pseudo-conversation
    hands its COMMAREA back to the monitor: the binary prints it, the host
    keeps it and sends it back with the next turn. The host never reads
    inside it (joshua/README.md)."""

    #: This engine takes the record back (`chat(..., memory=)`). The router
    #: hands it only to an engine that says so; the others are unchanged.
    keeps_memory = True

    def __init__(self, binary, fallback: "Joshua", timeout_s: float = 2.0):
        from pathlib import Path

        self._binary = Path(binary)
        self._fallback = fallback
        self._timeout_s = timeout_s

    #: The most characters of one turn a frame carries. A frame line the
    #: Lisp refuses (+MAX-LINE-CHARS+, 4096, joshua/src/main.lisp) spoils the
    #: whole frame, and a turn kept in the history would spoil every frame
    #: until it scrolled away. 1024 is the executive's own line length (LL in
    #: wopr/lib/S1EIB.INC), so a turn that came through it is never cut, and
    #: twenty-two such lines and a full record stay inside the Lisp's 64 KiB
    #: bound on a whole frame (+MAX-FRAME-CHARS+).
    TURN_CHARS = 1024

    @classmethod
    def _one_line(cls, text: str) -> str:
        return " ".join(text.split())[:cls.TURN_CHARS]

    def _frame(self, history: list[dict], user_text: str,
               memory: list[str] | tuple[str, ...] | None = None) -> str:
        lines = ["JOSHUA/1 CHAT", f"HISTORY {len(history)}"]
        tags = {"user": "U", GAME_ROLE: "G", STATS_ROLE: "S", LINK_ROLE: "L"}
        for m in history:
            lines.append(f"{tags.get(m['role'], 'A')} {self._one_line(m['content'])}")
        if memory is not None:
            # Exactly as the last reply printed it: the record is the Lisp's.
            lines.append(f"MEMORY {len(memory)}")
            lines.extend(memory)
        lines.append(f"INPUT {self._one_line(user_text)}")
        lines.append("END")
        return "\n".join(lines) + "\n"

    async def chat(self, session_id: str, history: list[dict], user_text: str,
                   memory: list[str] | tuple[str, ...] | None = None) -> JoshuaReply:
        import asyncio

        if not self._binary.exists():
            return await self._fallback.chat(session_id, history, user_text)
        # A launch flag, not a frame field: JOSHUA/1 is a period protocol and
        # does not grow a debug line for everyone because a tool wants one
        # (real-wopr#262). The binary answers with one extra trailer line.
        argv = [str(self._binary)]
        if os.environ.get(DEBUG_ACT_ENV):
            argv.append("--debug-act")
        try:
            proc = await asyncio.create_subprocess_exec(
                *argv,
                stdin=asyncio.subprocess.PIPE,
                stdout=asyncio.subprocess.PIPE,
                stderr=asyncio.subprocess.DEVNULL,
                preexec_fn=sandbox.preexec(sandbox.JOSHUA_MEM_MB),
            )
            stdout, _ = await asyncio.wait_for(
                proc.communicate(self._frame(history, user_text, memory)
                                 .encode("ascii", "replace")),
                timeout=self._timeout_s,
            )
        except TimeoutError:
            proc.kill()
            await proc.wait()
            return await self._fallback.chat(session_id, history, user_text)
        except OSError:
            return await self._fallback.chat(session_id, history, user_text)

        try:
            lines = stdout.decode("ascii", errors="replace").splitlines()
            if proc.returncode != 0 or not lines or not lines[0].startswith("JOSHUA/1 OK"):
                raise ValueError("bad frame")
            k = int(lines[1].split()[1])
            reply = "\n".join(lines[2:2 + k]).strip()
            intent = None
            seeks = None
            act = None
            kept = None
            trailers = lines[2 + k:]
            for i, line in enumerate(trailers):
                if line.startswith("MEMORY "):
                    # The record of the call: the header's count says how
                    # many lines follow, and they are taken whole, unread.
                    # It is the last thing before END; a block cut short is
                    # no block, and the record already kept stands.
                    n = line.split()[1] if len(line.split()) == 2 else ""
                    if n.isdigit() and i + 1 + int(n) < len(trailers) \
                            and trailers[i + 1 + int(n)] == "END":
                        kept = tuple(trailers[i + 1:i + 1 + int(n)])
                    break
                if line.startswith("INTENT START-GAME "):
                    intent = line.split()[-1]
                elif line.startswith("INTENT SEEK "):
                    seeks = line.split()[-1]
                elif line.startswith("DEBUG ACT "):
                    # DEBUG ACT <act> PATH <arm>, present only under
                    # --debug-act. Unrecognised trailers are ignored, which is
                    # what lets a --debug-act binary talk to an older host.
                    parts = line.split()
                    act = f"{parts[2]}/{parts[4]}" if len(parts) >= 5 else parts[2]
            if not reply:
                raise ValueError("empty reply")
            return JoshuaReply(text=reply, start_game_id=intent, seeks=seeks, act=act,
                               memory=kept)
        except (ValueError, IndexError):
            return await self._fallback.chat(session_id, history, user_text)


class ClaudeJoshua:
    """The modern substitution (feasibility.md §Module 5), with D5 guardrails.

    The persona prompt asks for the 4x60 teletype contract but the model
    overruns non-deterministically, so every output path — including the
    in-character API-error fallback — runs through normalise_teletype()."""

    def __init__(self, model: str, max_tokens: int, timeout_s: float, api_key: str | None = None):
        import anthropic  # lazy: dev/tests run without the dependency

        # Resolve to a string even when nothing is configured. With api_key=None
        # the SDK sends no auth header at all and raises TypeError from inside
        # the request — which is not an APIError, so it would escape chat() and
        # take the socket down. An empty string sends an empty header, earns a
        # 401, and comes back as the in-character fallback line below.
        key = api_key if api_key is not None else os.environ.get("ANTHROPIC_API_KEY", "")
        self._client = anthropic.AsyncAnthropic(api_key=key, timeout=timeout_s, max_retries=1)
        self._model = model
        self._max_tokens = max_tokens
        # How many replies the normaliser has hard-truncated to MAX_LINES on
        # this instance. Truncation can cut off SHALL WE PLAY A GAME? — an
        # accepted trade-off (real-wopr#128), but one worth watching.
        self.truncations = 0

    def _normalise(self, session_id: str, text: str) -> str:
        normalised, truncated = normalise_teletype(text)
        if truncated:
            self.truncations += 1
            log.warning(
                "joshua reply truncated to %d lines (session=%s, total=%d)",
                MAX_LINES, session_id, self.truncations)
        return normalised

    async def chat(self, session_id: str, history: list[dict], user_text: str) -> JoshuaReply:
        import anthropic

        spoken, game = game_behind(history)
        messages = spoken + [{"role": "user", "content": user_text}]
        system = [{
            "type": "text",
            "text": PERSONA_PROMPT,
            "cache_control": {"type": "ephemeral"},  # D5: prompt caching
        }]
        if game is not None and len(game) == 4:
            # After the cached block, so the persona stays cached while the
            # war's clock moves.
            # HELD: a war hung up on in a room played as the real world is
            # not played on; it waits where it was left (warclock.py).
            system.append({"type": "text", "text": game_behind_note(game)})
        try:
            resp = await self._client.messages.create(
                model=self._model,
                max_tokens=self._max_tokens,
                system=system,
                tools=[START_GAME_TOOL, SEEK_FALKEN_TOOL],
                messages=messages,
            )
        except anthropic.APIError:
            # One retry already happened inside the SDK; fail in character.
            return JoshuaReply(text=self._normalise(session_id, FALLBACK_LINE))

        text_parts: list[str] = []
        start_game_id: str | None = None
        seeks: str | None = None
        for block in resp.content:
            if block.type == "text":
                text_parts.append(block.text)
            elif block.type == "tool_use" and block.name == "start_game":
                start_game_id = str(block.input.get("game_id", "")) or None
            elif block.type == "tool_use" and block.name == "seek_falken":
                seeks = str(block.input.get("who", "")) or None
        text = self._normalise(session_id, "\n".join(text_parts).strip() or FALLBACK_LINE)
        return JoshuaReply(text=text, start_game_id=start_game_id, seeks=seeks)
