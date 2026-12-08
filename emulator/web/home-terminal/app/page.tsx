"use client";
// Home Terminal — David Lightman's bedroom (docs/surfaces.md §1).
// One tube, the film's blue on near-black, and a keyboard: an IMSAI 8080 has no
// mouse. (Two concessions: a number on the scan that answered can be clicked,
// which types it and Return, exactly as if typed; and while a call-back rings
// or is up, ANSWER and HANG UP sit quietly under the tube, beside Y, N and
// Control-D, which still work.) The screen is one stream
// with one cursor. Before a call it belongs to the local machine's dialer
// (app/console.ts): David's scan of the W.O.P.R.'s exchange (app/wardial.ts),
// and NUMBER TO DIAL: with the cursor after it. When a call connects the screen is
// cleared and belongs to the far end until the line drops — everything typed
// goes there, and nothing local is drawn over it. Output renders at line
// speed: the comms layer owns the cadence, this page only appends what
// arrives.
//
// The terminal itself is not here. Screen and keyboard belong to the shared
// xterm renderer in @real-wopr/terminal, and the arriving frames belong to the
// shared handler beside it (#108 §4); what is left in this file is this
// surface's own machinery — the phone book, the war-dialer, the modem
// speaker, the voice, and the dial ritual that ties them together.
//
// Phone-book mode: if an exchange directory (phonebook.json) is served next
// to this export, the terminal lists community-run exchanges and can war-dial
// them. Without a directory it dials the same-origin/default exchange (D3).

import { useCallback, useEffect, useRef, useState } from "react";
import {
  JoshuaVoice,
  ModemAudio,
  WoprLink,
  WoprSeat,
  endpointFromQuery,
  holdPopout,
  popoutName,
  roomCodeFor,
  seatTokenFor,
  type LineState,
  type LinkEvent,
  type PopoutHold,
  type SeatEvent,
} from "@real-wopr/crt-kit";
// By path, not through the barrel: the barrel is shared with the feed surfaces,
// which must not pull xterm in behind it.
import { TerminalScreen, type XtermMount } from "@real-wopr/crt-kit/src/TerminalScreen";
import { loadExchanges, probe, type Exchange } from "./exchanges";
import { isSystem, DIAL_SYSTEMS } from "./sims";
import { scanOrder } from "./wardial";
import { hangUpMove, lineButtons, lineState, seatFrameWanted } from "./line";
import {
  parse,
  scanText,
  scanCarriers,
  sessionBody,
  DIAL_PROMPT,
  DEFAULT_WOPR_NUMBER,
  type DialTarget,
  type ConsoleContext,
} from "./console";
import { HomeFrameHandler, type Phase } from "@real-wopr/terminal/frames";
import { printable } from "@real-wopr/terminal/render-xterm";

/** The phone book comes from other machines (a directory, a trunk hub), and
 *  its names go into the local machine's own notices: the list, the scan,
 *  DIALING. Made printable once, here, where the book arrives. */
function printableBook(list: Exchange[] | null): Exchange[] | null {
  if (list === null) return null;
  return list.map((e) => ({
    ...e,
    name: printable(e.name),
    region: printable(e.region),
    ...(typeof e.slot === "string" ? { slot: printable(e.slot) } : {}),
    world: typeof e.world === "number" ? e.world : undefined,
  }));
}

const ROOM_ALPHABET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

/** Parse `?room=` against the bridge's room-code shape (exactly 6 characters
 *  from ROOM_ALPHABET — see normalize_room_code in the bridge). A malformed
 *  code is reported on-page instead of being forwarded to POST /api/session
 *  as an opaque 400. Deliberate per-surface duplicate: surface apps stay
 *  self-contained and share only the wire contract. */
function roomCodeFromLocation(): { code?: string; malformed?: string } {
  if (typeof window === "undefined") return {};
  const raw = new URLSearchParams(window.location.search).get("room");
  if (!raw) return {};
  const code = raw.trim().toUpperCase();
  const valid = code.length === 6 && [...code].every((ch) => ROOM_ALPHABET.includes(ch));
  return valid ? { code } : { malformed: code.slice(0, 24) };
}

/** `?joshua=` — which reconstruction of Joshua should answer this session.
 *
 *  An experiment parameter, set before the run by whoever is running it, in the
 *  same layer as ?room= and ?link=. Deliberately NOT a prompt, a menu or a
 *  console verb: this terminal is a 1983 machine, and a processor selector in
 *  its grammar would be a modern concept living inside the period device.
 *
 *  Not validated here — see sessionBody(). An exchange that cannot serve the
 *  named processor refuses the session, and the reason is logged to the browser
 *  console where a developer passing this parameter will look. */
function joshuaFromLocation(): string | undefined {
  if (typeof window === "undefined") return undefined;
  const raw = new URLSearchParams(window.location.search).get("joshua");
  const name = raw?.trim().toLowerCase();
  return name ? name.slice(0, 32) : undefined;
}

/** Where the one line of chrome under the tube points. Outside the stream on
 *  purpose: it is the page talking, not the machine. */
/** The hub's /seat socket: the comms layer this build is built against, or
 *  the page's own host when unset (WoprSeat's default). Its origin is the only
 *  one a dial presents the seat token to (crt-kit seatTokenFor). */
const SEAT_URL = process.env.NEXT_PUBLIC_COMMS_URL?.replace(/\/link$/, "/seat") || undefined;

/** One number dialled per step: the 51 numbers of the scan in under three
 *  seconds. */
const SCAN_STEP_MS = 55;

const CHEAT_SHEET_URL =
  process.env.NEXT_PUBLIC_CHEAT_SHEET_URL ?? "https://realwopr.ai/war-room.html#codes";

export default function HomeTerminal() {
  const [exchanges, setExchanges] = useState<Exchange[] | null>(null);
  // The same phone book for the handlers that run outside render.
  const book = useRef<Exchange[] | null>(null);
  const link = useRef<WoprLink | null>(null);
  // ONE seat for the life of the terminal, not one per call. This is the
  // whole reason a callback can arrive after the visitor hangs up: the call
  // ends, the seat does not (spec §2).
  const seat = useRef<WoprSeat | null>(null);
  // Unsubscribe for the current link's event listener. Detaching before a
  // deliberate hangup keeps that self-inflicted close from printing NO CARRIER.
  const detach = useRef<(() => void) | null>(null);
  const active = useRef<DialTarget | null>(null);
  // The number as it was dialled, for the DIALING line and for REDIAL.
  const dialled = useRef<string | undefined>(undefined);
  // Who has the keyboard: the local dialer (idle, no-carrier), nobody yet
  // (dialing, scanning), or the far end (connected). A ref, not state: nothing
  // is drawn from it — the screen itself says where you are — and every
  // reader is an event handler that needs the value as of this instant, not
  // as of the last render. A line typed ahead is sent the moment the far end
  // asks for one, which can be the same tick the call connected in.
  const phaseRef = useRef<Phase>("idle");
  // The call that is up was a ring David answered (Joshua calling back), not
  // one he dialled: it rides the seat, and hanging up goes there.
  const onCallback = useRef(false);
  // ANSWER / HANG UP under the tube while a call-back is on (line.ts). The one
  // piece of the line that is drawn, so the one piece kept as state.
  const [buttons, setButtons] = useState("");
  // What the war room was last told of the line: the page this terminal is a
  // pane of, or — when it is in a window of its own — over the pop-out channel.
  const toldLine = useRef<LineState>("idle");
  const popout = useRef<PopoutHold | null>(null);
  const setPhase = useCallback((p: Phase | ((prev: Phase) => Phase)) => {
    phaseRef.current = typeof p === "function" ? p(phaseRef.current) : p;
    // A call-back is over the moment the line is anything but up.
    if (phaseRef.current !== "connected") onCallback.current = false;
    setButtons(lineButtons(phaseRef.current, onCallback.current).join(" "));
    const line = lineState(phaseRef.current, onCallback.current);
    if (line === toldLine.current) return;
    toldLine.current = line;
    if (typeof window !== "undefined" && window.parent !== window) {
      window.parent.postMessage({ type: "wopr:line", state: line }, window.location.origin);
    }
    popout.current?.line(line);
  }, []);
  const sweepTimer = useRef<ReturnType<typeof setTimeout> | null>(null);
  const modem = useRef<ModemAudio | null>(null);
  // S10 — the machine speaks: completed output lines are fed to Web Speech
  // when VOICE is ON (crt-kit JoshuaVoice, fidelity-notes.md §5).
  const voice = useRef<JoshuaVoice | null>(null);
  const booted = useRef(false);
  // Set on unmount so an in-flight session mint / retry abandons silently
  // instead of touching state on a torn-down component.
  const disposed = useRef(false);

  // The screen. xterm exists only in the browser, so during the static
  // export's prerender — and for the moment between first paint and the
  // terminal loading — there is nothing to write to; anything written in that
  // window waits here and lands in order once there is. The boot banner is
  // usually the first thing through.
  const screen = useRef<XtermMount | null>(null);
  const pending = useRef<Array<(m: XtermMount) => void>>([]);
  const write = useCallback((fn: (m: XtermMount) => void) => {
    if (screen.current) fn(screen.current);
    else pending.current.push(fn);
  }, []);
  const onScreen = useCallback((m: XtermMount | null) => {
    screen.current = m;
    if (!m) return;
    const queued = pending.current;
    pending.current = [];
    for (const fn of queued) fn(m);
  }, []);

  /** Print something of the local machine's own, starting on a fresh line:
   *  the dialer's answers, the state of a call, the scan. Never the far end's
   *  output, which is a stream and continues the line it is on. */
  const appendText = useCallback(
    (s: string) => write((m) => m.sinks.appendText(s)),
    [write],
  );

  /** The local machine asks for a number. The question is printed without a
   *  line feed, so the cursor waits after it and the number is typed there —
   *  the same idiom as the far end's LOGON:, and plainly not the far end:
   *  nothing remote ever asks this. */
  const askNumber = useCallback(() => {
    appendText(`${DIAL_PROMPT}  `);
  }, [appendText]);

  /** The keyboard comes back to the local machine: a call ended, or never
   *  came up. Whatever was typed ahead for the far end is thrown away — there
   *  is nobody to send it to, and the dialer must not be handed a line that
   *  was meant for LOGON:. */
  const lineDown = useCallback(() => {
    write((m) => m.release(true));
    // The call cleared the screen when it connected, so the scan is put back,
    // finished: the numbers under a lost carrier are what says, without a
    // word of explanation, that this is the dialer again and the far end is
    // gone.
    // Fitted to the rows the tube has now, so a window resized since the last
    // scan gets a screen that fits it.
    const ctx: ConsoleContext = { exchanges: book.current, systems: DIAL_SYSTEMS };
    write((m) => m.sinks.appendText(`\n${scanText(ctx, undefined, m.rows())}`));
    askNumber();
  }, [write, askNumber]);

  /** David hangs up: the far end is told, and the keyboard comes back to the
   *  dialer with nothing said (he did it; no carrier was lost). In the film
   *  he pulls the plug. Here it is Control-D, the HANG UP under the tube while
   *  a call-back is on, or the war room's control panel asking for it (a
   *  message from the page this terminal is a pane of, or over the pop-out
   *  channel when it is in a window of its own). A call-back still ringing is
   *  declined; one answered is ended on the seat it rides. Nothing happens
   *  when no call is up. */
  const hangUp = useCallback(() => {
    const move = hangUpMove(phaseRef.current, onCallback.current, link.current !== null);
    if (move === null) return;
    if (move === "decline") {
      seat.current?.reject();
      setPhase("idle");
      appendText("\n");
      askNumber();
      return;
    }
    if (move === "end-callback") {
      // The hub plays nothing out for a call the visitor ended, and whatever
      // the machine had already sent is dropped on arrival (seatFrameWanted):
      // the scan comes back once, with no NO CARRIER over it.
      seat.current?.hangup();
      setPhase("idle");
      lineDown();
      return;
    }
    detach.current?.();
    detach.current = null;
    link.current?.hangup();
    link.current = null;
    active.current = null;
    setPhase("idle");
    lineDown();
  }, [lineDown, setPhase, appendText, askNumber]);

  // The DOM-free frame-handling core (@real-wopr/terminal) — it owns the
  // reassembly buffers and the carrier-loss bookkeeping; this page only
  // wires its sinks onto the screen and the audio/speech peripherals.
  // Built once: every sink closes over stable setters and refs.
  const frames = useRef<HomeFrameHandler | null>(null);
  if (frames.current === null) {
    frames.current = new HomeFrameHandler({
      getPhase: () => phaseRef.current,
      setPhase,
      appendText,
      appendRaw: (s) => write((m) => m.sinks.appendRaw(s)),
      ready: (noecho) => write((m) => m.ready(noecho)),
      clearScreen: () => write((m) => m.clear()),
      lineDown,
      playModem: (state) => {
        if (!modem.current) modem.current = new ModemAudio();
        modem.current.play(state);
      },
      speakLine: (l) => voice.current?.speak(l),
    });
  }

  /** Pick up the phone: Y at ANSWER (Y/N):, the ANSWER under the tube, or the
   *  war room's. The screen is the caller's from here. */
  const answerRing = useCallback(() => {
    if (phaseRef.current !== "ringing") return;
    // A call-back is a call: nothing left over from the last one (a NO CARRIER
    // already seen, half a prompt) may speak for this one.
    frames.current?.resetCall();
    seat.current?.answer();
    onCallback.current = true;
    setPhase("connected");
    write((m) => { m.clear(); m.hold(); });
  }, [setPhase, write]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (!e.ctrlKey || e.metaKey || e.altKey || e.key.toLowerCase() !== "d") return;
      if (hangUpMove(phaseRef.current, onCallback.current, link.current !== null) === null) return;
      e.preventDefault();
      e.stopPropagation();
      hangUp();
    };
    const onMessage = (e: MessageEvent) => {
      if (e.origin !== window.location.origin) return;
      const type = (e.data as { type?: unknown } | null)?.type;
      if (type === "wopr:hangup") hangUp();
      else if (type === "wopr:answer") answerRing();
    };
    window.addEventListener("keydown", onKey, true);
    window.addEventListener("message", onMessage);
    return () => {
      window.removeEventListener("keydown", onKey, true);
      window.removeEventListener("message", onMessage);
    };
  }, [hangUp, answerRing]);

  // In a window of its own, popped out of the war room: the war room's pane
  // steps aside while this window lives (crt-kit popout.ts), and its HANG UP
  // and ANSWER arrive here. The window's name says it was opened that way; a
  // terminal opened any other way, or inside the war room, holds nothing.
  const hangUpRef = useRef(hangUp);
  hangUpRef.current = hangUp;
  const answerRef = useRef(answerRing);
  answerRef.current = answerRing;
  useEffect(() => {
    if (window.top !== window) return;
    const room = roomCodeFromLocation().code ?? null;
    if (window.name !== popoutName("home", room)) return;
    const hold = holdPopout({
      pane: "home",
      room,
      onAsk: (what) => (what === "hangup" ? hangUpRef.current() : answerRef.current()),
      close: () => window.close(),
    });
    popout.current = hold;
    hold?.line(toldLine.current);
    return () => {
      hold?.stop();
      popout.current = null;
    };
  }, []);

  // The scan itself: David's war-dialer working through the exchange, a
  // number at a time down each column, the ones that answer going up under
  // CARRIER TONES DETECTED as it reaches them. A few seconds, not the film's
  // night, and then the question. It plays on arrival and when WARDIAL is
  // typed; a call that ends puts the finished screen back (lineDown).
  //
  // The screen is fitted to the rows the tube has (wardial.ts scanColumns):
  // on a short one the columns are cut down, every number that answered kept
  // in its column. Each step redraws it from the top, so if even the fitted
  // screen would scroll (a copy of every step would be left in the
  // scrollback), or the visitor has asked for reduced motion, the finished
  // screen is printed at once. A number typed while it plays is kept, and dialled when
  // it finishes.
  const playScan = useCallback((list: Exchange[] | null) => {
    if (sweepTimer.current) clearTimeout(sweepTimer.current);
    sweepTimer.current = null;
    const ctx: ConsoleContext = { exchanges: list, systems: DIAL_SYSTEMS };
    setPhase("scanning");
    write((m) => m.hold());
    const finish = () => {
      sweepTimer.current = null;
      setPhase("idle");
      askNumber();
      write((m) => m.release());
    };
    write((m) => {
      const still = typeof window !== "undefined"
        && window.matchMedia?.("(prefers-reduced-motion: reduce)").matches;
      const rows = m.rows();
      const finished = scanText(ctx, undefined, rows);
      const total = scanOrder(scanCarriers(ctx), rows).length;
      // The header, the numbers, a blank row and the question.
      const fits = rows >= finished.split("\n").length;
      if (still || !fits) {
        m.clear();
        m.sinks.appendText(finished);
        finish();
        return;
      }
      let dialled = 0;
      const step = () => {
        // A ring or a dial took the screen: the scan stops where it is.
        if (phaseRef.current !== "scanning") {
          sweepTimer.current = null;
          return;
        }
        dialled += 1;
        const partial = scanText(ctx, dialled, rows);
        write((now) => {
          now.clear();
          now.sinks.appendText(partial);
        });
        if (dialled >= total) finish();
        else sweepTimer.current = setTimeout(step, SCAN_STEP_MS);
      };
      step();
    });
  }, [askNumber, setPhase, write]);

  useEffect(() => {
    void loadExchanges().then((loaded) => {
      const list = printableBook(loaded);
      setExchanges(list);
      book.current = list;
      if (booted.current) return;
      booted.current = true;
      // First paint: David's scan, playing out, and then the question. Which
      // of the numbers that answered is the W.O.P.R. is for the caller to find.
      playScan(list);
    });
  }, [playScan]);

  const onLinkEvent = useCallback((e: LinkEvent) => {
    frames.current?.onEvent(e);
  }, []);

  const onSeatEvent = useCallback((e: SeatEvent) => {
    if (e.type === "ring") {
      // A ring can arrive while the scan is still playing: it stops there,
      // and the keyboard is the ring's.
      if (sweepTimer.current) {
        clearTimeout(sweepTimer.current);
        sweepTimer.current = null;
        write((m) => m.release(true));
      }
      // A ring can only arrive at the command prompt: a terminal on a call
      // holds its own seat, and the hub refuses to ring a held seat as busy
      // (relay/src/seats.ts:187). No guard is needed for "ringing mid-call",
      // and adding one would imply it can happen.
      appendText(`\n\nRING\n${printable(e.from)} IS CALLING.\nANSWER (Y/N):  `);
      setPhase("ringing");
      return;
    }
    if (e.type === "ring-ended") {
      // The ring ended without becoming a call: declined, or the 30-second
      // timeout, or the caller gave up. Nothing is printed — a phone that
      // stops ringing announces nothing, the RING lines are already in the
      // scrollback as the record that it rang, and a decliner's own `N`
      // (recorded by the terminal on Enter) is the record of what they did.
      // The phase is all that changes, and it goes to `idle` rather than
      // `no-carrier`: nothing carried.
      // Guarded on `ringing` because a decline has already set `idle` here,
      // and because this must never disturb a dialled call.
      if (phaseRef.current === "ringing") {
        setPhase("idle");
        appendText("\n");
        askNumber();
      }
      return;
    }
    if (e.type === "frame") {
      // An answered seat delivers ordinary paced envelopes — including a
      // control NO CARRIER when the call ends, the only signal that it did
      // (seat.ts). Forwarding every frame, unfiltered, into the same handler
      // the dial path uses is what makes that work. Only while the call-back
      // is up: after David hangs up, what was already on its way is dropped.
      if (!seatFrameWanted(phaseRef.current, onCallback.current)) return;
      frames.current?.onEvent({ type: "frame", frame: e.frame });
      return;
    }
    if (e.type === "close") {
      // The seat socket went away. That only owns the screen in two states —
      // a ring waiting for Y/N, and a call that was ANSWERED rather than
      // dialled (which has no WoprLink; that is exactly how `submit` tells
      // the two apart). In any other state the screen belongs to a dialled
      // call or to the local interpreter, and resetting the phase here would
      // silently drop David out of a live conversation on /link and back to
      // the command prompt with nothing said about it. A seat can drop for
      // its own reasons — it is a separate socket with a separate lifetime,
      // which is the whole point of a seat — so this is not a rare case.
      //
      // `phaseRef` rather than `phase`: this callback is memoised on
      // [appendText] and runs outside render, so the captured `phase` would
      // be whatever it was when the seat was constructed.
      const owned = phaseRef.current === "ringing"
        || (phaseRef.current === "connected" && !link.current?.isOpen());
      if (owned) {
        setPhase("idle");
        lineDown();
      }
    }
  }, [appendText, askNumber, lineDown, setPhase, write]);

  // ONE seat, constructed once for the life of the page — not inside the
  // dial effect, which runs per call.
  useEffect(() => {
    if (seat.current) return;
    const s = new WoprSeat({
      // Same comms layer the dial reaches, different endpoint. `surface`
      // decides the profile an answered ring is paced at, so this is also
      // what makes a callback arrive at the home terminal's own 600 baud.
      url: SEAT_URL,
      surface: "home-terminal",
    });
    s.onEvent(onSeatEvent);
    s.connect();
    seat.current = s;
    return () => { s.close(); seat.current = null; };
  }, [onSeatEvent]);

  // Mint a session token, absorbing one transient failure. During an exchange
  // redeploy the tunnel 502s for a few seconds; without this a dial that lands
  // in that window prints ...UNREACHABLE instantly. So on a failed mint (bad
  // status or a thrown fetch) we announce LINE BUSY - RETRYING and try once
  // more after a short wait. Returns the session, or null when it should be
  // abandoned — both attempts failed, OR a newer dial superseded us / we
  // unmounted while waiting (the caller distinguishes these via the same
  // still-ours guard, staying silent on supersession). The two call sites POST
  // different bodies, so the body is parameterised. (#93)
  const mintSession = useCallback(
    async (
      apiBase: string,
      body: Record<string, unknown>,
      target: DialTarget | null,
    ): Promise<{ session_id: string; token: string } | null> => {
      const stillOurs = () => !disposed.current && active.current?.id === target?.id;
      const once = async () => {
        const res = await fetch(`${apiBase}/api/session`, {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify(body),
        });
        if (!res.ok) {
          // The terminal can only answer NO CARRIER — it has no 1983 vocabulary
          // for "this exchange cannot serve ?joshua=claude". The bridge's reason
          // goes to the browser console instead, which is where someone passing
          // that parameter is already looking.
          console.warn("[wopr] session refused", res.status, await res.text());
          throw new Error(String(res.status));
        }
        return (await res.json()) as { session_id: string; token: string };
      };
      try {
        return await once();
      } catch (err) {
        // A 4xx is deterministic (unknown system, malformed request) — retrying
        // only stalls the terminal, so fail fast. Reserve the one retry for a
        // transient failure (a 5xx or a network/tunnel error, e.g. the brief
        // 502 window while an exchange redeploys).
        const status = Number((err as Error)?.message);
        const permanent = status >= 400 && status < 500;
        if (permanent || !stillOurs()) return null;
        appendText("LINE BUSY - RETRYING\n");
        await new Promise((r) => setTimeout(r, 2500));
        if (!stillOurs()) return null;
        try {
          return await once();
        } catch {
          return null;
        }
      }
    },
    [appendText],
  );

  const dial = useCallback((target: DialTarget | null, number?: string) => {
    const room = roomCodeFromLocation();
    if (room.malformed !== undefined) {
      // Refuse to dial with a bad ?room= — connecting roomless would silently
      // strand the caller outside the room they asked for.
      appendText(
        `INVALID ROOM CODE "${printable(room.malformed)}"\n` +
          `ROOM CODES ARE 6 CHARACTERS FROM ${ROOM_ALPHABET}\n` +
          "CORRECT THE ?room= PARAMETER AND REDIAL\n",
      );
      setPhase("no-carrier");
      lineDown();
      return;
    }
    setPhase("dialing");
    // Nobody is reading the keyboard while the call goes through. The hold
    // lasts until the far end asks for a line — or the call fails — and not a
    // moment less: a dial has whole seconds of silence in it, and a hold that
    // gave up on silence handed LOGON:'s answer to the dialer. What is typed
    // meanwhile is echoed, kept, and sent to whoever answers.
    write((m) => m.hold());
    // A fresh dial clears any pending carrier-loss notice from a prior line,
    // and any prompt or handshake fragment stranded by a drop between a
    // message's first and last chunk on the old line — otherwise it
    // prefixes the new line's first one (self-correcting on the next turn,
    // but wrong until then). The buffers live in the frame handler.
    frames.current?.resetCall();
    voice.current?.cancel();
    dialled.current = number;
    appendText(`\nDIALING ${number ?? (target ? target.name : DEFAULT_WOPR_NUMBER)}\n`);
    // Only a line that is still up can be retried on. Testing that a WoprLink
    // merely exists stranded every redial of the system you had just hung up
    // from: the object outlived its socket, so the control frame went into a
    // closed WebSocket and was discarded, and the terminal sat at DIALING
    // (#27). A dead link falls through to the normal mint-and-connect path.
    if (link.current?.isOpen() && active.current?.id === target?.id) {
      link.current.sendControl("DIAL"); // retry on the same line
      return;
    }
    // Detach before hanging up the old line: this close is deliberate and must
    // not print NO CARRIER (#88).
    detach.current?.();
    detach.current = null;
    link.current?.hangup();
    link.current = null;
    active.current = target;
    // When the export is mis-built without NEXT_PUBLIC_API_URL, degrade to the
    // phone book's first exchange instead of POSTing same-origin (405).
    const fallback = exchanges && exchanges.length > 0 ? exchanges[0] : null;
    // The room lives on the exchange this page was opened against (the war
    // room's ?api=, else the build's own), and its code is what lets anyone
    // join it. It goes only there: a call to any other exchange, a trunk one
    // the hub relays included, is placed without it (roomCodeFor).
    const roomApi = endpointFromQuery("api", process.env.NEXT_PUBLIC_API_URL) ?? "";
    if (isSystem(target)) {
      // A real remote system on the default bridge (SYSTEM/1) — same path as WOPR.
      void (async () => {
        const apiBase = process.env.NEXT_PUBLIC_API_URL || fallback?.api || "";
        const s = await mintSession(
          apiBase,
          sessionBody("home-terminal", roomCodeFor(apiBase, roomApi, room.code), target.systemId),
          target,
        );
        if (!s) {
          // A newer dial / unmount abandons silently; a real failure speaks.
          if (!disposed.current && active.current?.id === target?.id) {
            appendText("NO ANSWER\n");
            setPhase("no-carrier");
            lineDown();
          }
          return;
        }
        if (disposed.current || active.current?.id !== target?.id) return;
        const url = process.env.NEXT_PUBLIC_COMMS_URL || fallback?.link;
        link.current = new WoprLink({
          url,
          surface: "home-terminal",
          session: s.session_id,
          token: s.token,
          // Same as the exchange branch below, and for the same reason: the
          // seat token is what lets the hub HOLD this seat for the duration
          // of the call (relay/src/seats.ts's `hold`), and a held seat is
          // refused `busy` rather than rung. Without it a ring could land
          // mid-call — which is precisely what the comment on the ring
          // handler above says cannot happen.
          // Absent until the seat handshake lands — and absent again from a
          // seat drop until it re-seats, which is deliberate: the seat clears
          // its token on the way down (crt-kit seat.ts), so a dial in that
          // window is honestly one that cannot be rung back rather than one
          // presenting a credential the hub has already reaped. And only to
          // the hub that issued it (seatTokenFor).
          seat: seatTokenFor(url, SEAT_URL, seat.current?.token),
        });
        detach.current = link.current.onEvent(onLinkEvent);
        link.current.connect();
      })();
      return;
    }
    const exchange = target;
    void (async () => {
      // The bridge issues the session + HMAC token (api-contract.md §2, D4).
      const apiBase = exchange?.api ?? process.env.NEXT_PUBLIC_API_URL ?? "";
      // A directory entry can name a bridge system: the hub seeds world 1 with
      // the flagship's own slots, and a period system there (the school, PAN
      // AM) is dialled as a system session, not as a WOPR line. sessionBody
      // drops the room and the processor for those — see its note. Another
      // exchange gets no room code either: the room is not there.
      const s = await mintSession(
        apiBase,
        sessionBody(
          "home-terminal",
          roomCodeFor(apiBase, roomApi, room.code),
          exchange?.system ?? null,
          joshuaFromLocation(),
        ),
        target,
      );
      if (!s) {
        if (!disposed.current && active.current?.id === target?.id) {
          appendText("NO ANSWER\n");
          setPhase("no-carrier");
          lineDown();
        }
        return;
      }
      if (disposed.current || active.current?.id !== target?.id) return;
      const url = exchange?.link ?? process.env.NEXT_PUBLIC_COMMS_URL; // default: same-origin /link (D3)
      link.current = new WoprLink({
        url,
        surface: "home-terminal",
        session: s.session_id,
        token: s.token,
        // Absent until the seat handshake lands, and after a drop. Presented
        // only to the hub that issued it: an exchange the phone book lists on
        // another host is dialled without it (seatTokenFor).
        seat: seatTokenFor(url, SEAT_URL, seat.current?.token),
      });
      detach.current = link.current.onEvent(onLinkEvent);
      link.current.connect();
    })();
  }, [onLinkEvent, exchanges, appendText, mintSession, write, lineDown, setPhase]);

  // The war-dialer: probe each registered exchange in order, connect to the
  // first carrier. Output here is local to the "modem", not link-shaped.
  const doScan = useCallback(() => {
    if (!exchanges || exchanges.length === 0) {
      appendText("NO EXCHANGES REGISTERED - NOTHING TO SCAN.\n\n");
      askNumber();
      return;
    }
    setPhase("scanning");
    write((m) => m.hold());
    appendText("\nSCANNING FOR CARRIERS...\n\n");
    void (async () => {
      for (const e of exchanges) {
        const up = await probe(e);
        // No region: it is not shown to a visitor anywhere any more, and the
        // DIRECTORY this line echoes does not print one either.
        appendText(`${e.name} ... ${up ? "CARRIER" : "NO CARRIER"}\n`);
        if (up) {
          dial(e);
          return;
        }
      }
      appendText("\nSCAN COMPLETE. NO CARRIERS AVAILABLE.\n");
      setPhase("no-carrier");
      lineDown();
    })();
  }, [exchanges, dial, appendText, askNumber, write, lineDown, setPhase]);

  useEffect(() => {
    // Set again on every mount, not only cleared on unmount: React's Strict
    // Mode (which `next dev` turns on) mounts, unmounts and mounts again, and
    // a flag that only ever went to true left the dev server's terminal
    // "disposed" for good — every dial minted a session and then silently
    // abandoned it.
    disposed.current = false;
    return () => {
      disposed.current = true;
      detach.current?.();
      detach.current = null;
      link.current?.hangup();
      link.current = null;
      voice.current?.cancel();
      modem.current?.close();
      modem.current = null;
      if (sweepTimer.current) clearTimeout(sweepTimer.current);
    };
  }, []);

  // The Enter keypress is the user gesture speech synthesis needs — create the
  // JoshuaVoice lazily on the first VOICE command.
  const applyVoice = (on: boolean) => {
    if (!voice.current) voice.current = new JoshuaVoice();
    voice.current.enabled = on;
    if (!on) voice.current.cancel();
    appendText(`VOICE ${on ? "ON" : "OFF"}\n`);
  };

  // What was typed is already on the screen, on the line the dialer asked
  // on. Anything that does not start a call is answered and asked again.
  const runLocalCommand = (line: string) => {
    // LIST's scan is printed after a blank row and followed by one more before
    // the question, so it is fitted to two rows fewer than the tube has.
    const rows = screen.current ? screen.current.rows() - 2 : undefined;
    const ctx: ConsoleContext = { exchanges, systems: DIAL_SYSTEMS, rows };
    const action = parse(line, ctx);
    switch (action.kind) {
      case "dial":
        dial(action.target, action.number);
        return;
      case "scan":
        doScan();
        return;
      case "wardial":
        playScan(exchanges);
        return;
      case "redial":
        dial(active.current, dialled.current);
        return;
      case "voice":
        applyVoice(action.on);
        break;
      default:
        if (action.text !== "") appendText(`\n${action.text}`);
    }
    appendText("\n");
    askNumber();
  };

  const submit = (line: string) => {
    const phase = phaseRef.current;
    // A ring owns the line until it is answered or declined — console.ts has
    // no vocabulary for Y/N, so this is handled here rather than by widening
    // the local-command grammar for a prompt that only exists mid-ring.
    if (phase === "ringing") {
      const cmd = line.trim().toUpperCase();
      if (cmd === "Y") {
        answerRing();
      } else if (cmd === "N") {
        seat.current?.reject();
        setPhase("idle");
        appendText("\n");
        askNumber();
      }
      // Anything else, or nothing at all, is ignored: the hub's 30-second
      // ring timeout ends it on its own, which is a supported outcome, not a
      // leak.
      return;
    }
    // A call is going through and nobody is reading yet. The terminal keeps
    // what is typed until the far end asks, so a line only arrives here in
    // this state if that wait gave up — and it is dropped, never handed to
    // the dialer: it was typed for whoever answers.
    if (phase === "dialing" || phase === "scanning") return;
    // Once a carrier is up the line passes straight through to the exchange,
    // as typed (mixed case, as in the film); the executive, the games and
    // Joshua fold case themselves, and the host folds it for the period systems.
    //
    // `isOpen()`, not mere existence: a hung-up or carrier-lost WoprLink
    // outlives its socket. Testing truthiness sent every line of an ANSWERED
    // CALLBACK into that corpse, where `sendEnvelope` drops it silently
    // against a closed socket, and the seat branch below was unreachable for
    // anyone who had dialled even once. Which is everyone: Joshua only rings
    // back a visitor he has already spoken to.
    if (phase === "connected" && link.current?.isOpen()) {
      link.current.sendInput(line);
      // Held until the far end asks for the next line; typing is still echoed.
      write((m) => m.hold());
      return;
    }
    // The other way "connected" happens: a ring was answered rather than
    // dialled, so there is no live WoprLink — the conversation rides the seat's
    // own socket instead (relay/src/server.ts routes it to the machine byte
    // for byte). A live link is what tells the two apart; a ring can only be
    // answered from the dialer, and a terminal on a dialled call holds its
    // own seat (which the hub then refuses to ring, busy), so this can never
    // coincide with a dialled call in progress.
    if (phase === "connected" && seat.current) {
      seat.current.send(line);
      write((m) => m.hold());
      return;
    }
    runLocalCommand(line);
  };

  // The terminal is mounted once and keeps its keystroke handler for the life
  // of the page, so it reads the submit closure through a ref rather than
  // capturing the render it was created in — otherwise a command typed after
  // the phone book loads would still be judged against an empty one.
  const submitRef = useRef(submit);
  submitRef.current = submit;

  // A number that answered, clicked on the glass, is typed at the dialer:
  // whatever was half typed is rubbed out first, then the number and Return.
  // Only while the dialer has the keyboard (or the scan is still playing, when
  // it is kept like anything else typed); mid-call a click types nothing.
  const carriers = scanCarriers({ exchanges, systems: DIAL_SYSTEMS });
  const clickToType = {
    find: (row: string) => carriers.flatMap((text) => {
      const out: Array<{ start: number; text: string }> = [];
      for (let at = row.indexOf(text); at !== -1; at = row.indexOf(text, at + 1)) {
        out.push({ start: at, text });
      }
      return out;
    }),
    type: (text: string) => {
      const p = phaseRef.current;
      if (p !== "idle" && p !== "no-carrier" && p !== "scanning") return null;
      return `${"\b".repeat(80)}${text}\r`;
    },
  };

  return (
    <TerminalScreen
      theme="film"
      onLine={(line) => submitRef.current(line)}
      onBreak={() => link.current?.sendControl("BREAK")}
      onMount={onScreen}
      clickToType={clickToType}
      footer={
        buttons ? (
          // Pressing one must not take the keyboard from the tube.
          <span className="line-keys" onMouseDown={(e) => e.preventDefault()}>
            {buttons.includes("answer") ? (
              <>
                <button type="button" onClick={answerRing}>Answer</button>
                {" · "}
              </>
            ) : null}
            <button type="button" onClick={hangUp}>Hang up</button>
          </span>
        ) : (
          <>
            David&rsquo;s terminal. Dial a number from the list; Return sends a line.{" "}
            <a href={CHEAT_SHEET_URL} target="_blank" rel="noreferrer">
              Cheat sheet
            </a>
          </>
        )
      }
      turnHint={<>&#x21bb; Turn your phone sideways for bigger type</>}
    />
  );
}
