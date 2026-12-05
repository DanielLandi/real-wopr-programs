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
from collections import deque
from typing import Callable

import httpx

log = logging.getLogger("wopr.callback")

#: A war that was hung up on: the session whose war it is, and its room.
War = tuple[str, "str | None"]

#: How long a call that was placed waits for its own end to come up. The
#: relay mints that end as it places the call, before anybody answers the
#: ring, so this is a few seconds and not the length of the ring.
CALL_LEG_WAIT_S = 20.0

#: How many seats' wars are remembered.
SEATS_KEPT = 256


class WarsLeft:
    """The wars that were hung up on, for the two lines that have to find
    one again without being told which it is.

    The machine end of the call Joshua places is a session the relay mints
    (`trunk-caller`), and it arrives carrying nothing but its surface: it
    takes the war of the oldest call still waiting for its end (`answered`).
    The relay mints it at once, so calls and their ends come up in the same
    order; two calls placed within the same few milliseconds could take each
    other's war, and would each describe a war that is also still running.

    The seat that hung up may also dial in again by itself. A seat is known
    by its handle (`of_seat`).

    Kept in memory, as the wars' clocks are: a restart forgets both.
    """

    def __init__(self, now: Callable[[], float] = time.monotonic) -> None:
        self._now = now
        self._by_seat: dict[str, War] = {}
        self._calls: deque[tuple[float, War]] = deque()

    def left(self, handle: str, war: War) -> None:
        self._by_seat.pop(handle, None)
        self._by_seat[handle] = war
        while len(self._by_seat) > SEATS_KEPT:
            del self._by_seat[next(iter(self._by_seat))]

    def of_seat(self, handle: str) -> War | None:
        return self._by_seat.get(handle)

    def calling(self, war: War) -> tuple[float, War]:
        """A call about `war` is about to be placed."""
        call = (self._now(), war)
        self._calls.append(call)
        return call

    def not_placed(self, call: tuple[float, War]) -> None:
        try:
            self._calls.remove(call)
        except ValueError:
            pass

    def answered(self) -> War | None:
        """The calling end of a call has come up: the war it is about."""
        while self._calls:
            placed_at, war = self._calls.popleft()
            if self._now() - placed_at <= CALL_LEG_WAIT_S:
                return war
        return None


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
