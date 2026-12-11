"""Joshua placing a call.

In the film David hangs up in the middle of Global Thermonuclear War, the
machine goes on playing, and later his telephone rings: it is Joshua, still
playing the game David started. So the call is placed when a line goes with
a war under way (main.py's `finally`), to the seat that hung up, and for no
other reason (real-wopr-programs#214).

`place_seat_call` is the one place the bridge asks the relay for something.
Everything else between these two services runs the other way.

This function never raises. It is called from ws_session's `finally`, during
teardown, where the surrounding task may already be cancelled — so a failure
here must be a callback that does not happen, never a session that fails to
close.
"""
from __future__ import annotations

import logging
import time
from typing import Callable

import httpx

log = logging.getLogger("wopr.callback")

#: A war that was hung up on: the session whose war it is, and its room.
War = tuple[str, "str | None"]

#: How long a seat's war is remembered. Long enough for the ring to be
#: answered and for the seat to dial in again by itself; a call nobody
#: answered leaves nothing behind after it.
WAR_KEPT_S = 600.0

#: How many seats' wars are remembered.
SEATS_KEPT = 256


class WarsLeft:
    """The wars that were hung up on, each under the handle of the seat that
    hung up on it.

    The handle is the key the call is placed with, and the relay says it
    again on the machine end of that call (`CALLED seat <handle>`, on the
    `trunk-caller` session it mints): so a call finds its own war, whatever
    else was placed or answered around it. The seat may also dial in again
    by itself, and is known by the same handle (`ORIGIN seat <handle>`).
    Only the relay says either, and nobody learns a war from a handle that
    was not theirs to present.

    Beside each war, the Lisp Joshua's record of the call it was left on
    (the lines of his MEMORY block, unread): the call about the war, and the
    seat dialling in again, start with it, because they are the same visit.

    An entry goes when the relay refuses the call (`forget`), when the war
    is over (`over`), and after WAR_KEPT_S in any case. Kept in memory, as
    the wars' clocks are: a restart forgets both.
    """

    def __init__(self, now: Callable[[], float] = time.monotonic) -> None:
        self._now = now
        self._by_seat: dict[str, tuple[War, float, tuple[str, ...] | None]] = {}

    def left(self, handle: str, war: War, memory: list[str] | None = None) -> None:
        now = self._now()
        for old in [h for h, (_, at, _) in self._by_seat.items() if now - at > WAR_KEPT_S]:
            del self._by_seat[old]
        self._by_seat.pop(handle, None)
        self._by_seat[handle] = (war, now, None if memory is None else tuple(memory))
        while len(self._by_seat) > SEATS_KEPT:
            del self._by_seat[next(iter(self._by_seat))]

    def _entry(self, handle: str):
        entry = self._by_seat.get(handle)
        if entry is None:
            return None
        if self._now() - entry[1] > WAR_KEPT_S:
            del self._by_seat[handle]
            return None
        return entry

    def of_seat(self, handle: str) -> War | None:
        entry = self._entry(handle)
        return None if entry is None else entry[0]

    def memory_of(self, handle: str) -> list[str] | None:
        """The record of the call kept beside this seat's war, if any."""
        entry = self._entry(handle)
        return None if entry is None or entry[2] is None else list(entry[2])

    def kept(self, handle: str, war: War, memory: list[str] | None) -> None:
        """A line that was about this seat's war has gone (the call about
        it, or the seat dialling in again): its record is the one kept
        beside the war now, if that war is still the one left there. The
        war is not kept any longer for it (WAR_KEPT_S runs from the hang-up)."""
        entry = self._entry(handle)
        if entry is not None and entry[0] == war and memory is not None:
            self._by_seat[handle] = (war, entry[1], tuple(memory))

    def forget(self, handle: str) -> None:
        """The call to this seat was not placed."""
        self._by_seat.pop(handle, None)

    def over(self, war: War) -> None:
        """That war has been played to its end."""
        for handle in [h for h, (w, _, _) in self._by_seat.items() if w == war]:
            del self._by_seat[handle]


async def place_seat_call(trunk_url: str, internal_token: str, handle: str,
                          *, timeout_s: float = 5.0) -> str:
    """Ask the hub to ring `handle` on behalf of the flagship's own line.

    Returns "placed", or a refusal reason. Never raises.
    """
    if not trunk_url:
        # A monolith or a dev box with no relay to ask. Not fatal — a machine
        # with no trunk cannot call anyone, and that is a supported way to run
        # a clone. But it is not silent either: reaching this line means Joshua
        # formed the intention AND held a live handle, so a callback the film
        # depends on was dropped, and until real-wopr-programs#75 that fact
        # existed in no log anywhere. `make host` derives this setting now;
        # only a hand-wired stack can still arrive here.
        log.warning(
            "callback: BRIDGE_TRUNK_URL is unset — Joshua wanted to ring the "
            "visitor back and had nowhere to place the call")
        return "no hub"
    try:
        async with httpx.AsyncClient(timeout=timeout_s) as client:
            # `seat` alone. The hub reads `want.seat !== undefined ? {seat}
            # : {slot, world}` and derives the placing end from its own
            # homeSlot, which is the entire reason this route exists.
            resp = await client.post(
                f"{trunk_url.rstrip('/')}/trunk/place",
                json={"seat": handle},
                headers={"x-wopr-internal-token": internal_token},
            )
    except Exception as exc:                      # noqa: BLE001 — see docstring
        log.warning("callback: could not reach the hub: %r", exc)
        return "unreachable"

    if resp.status_code == 201:
        return "placed"
    try:
        refused = str(resp.json().get("refused", "")) or f"http {resp.status_code}"
    except Exception:                             # noqa: BLE001
        refused = f"http {resp.status_code}"
    log.info("callback: the hub refused the call: %s", refused)
    return refused
