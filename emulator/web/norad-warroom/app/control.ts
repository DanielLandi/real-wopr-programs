// The control panel's model: how the room is being played, which act it is
// in, and what there is to do next.
//
// Its input is the room's status as the exchange keeps it
// (emulator/node/app/roomstage.py, `GET /api/room/<code>/stage`): the mode,
// whether the last act has been asked for, whether a terminal is on a war,
// and where each terminal has got to (the front door, Joshua, a game). Modes
// and program ids only: the exchange never says what anybody typed, so
// neither does the panel. Besides that, one thing the exchange does not see
// as David's: the machine calling him back (its leg is the machine's, not his
// terminal's), which his terminal tells the page itself (`Line`).
//
// Pure: no DOM, no clock. `control.test.mjs` walks the film through it.

/** Where a terminal is: the executive's own word for it, and the game. */
export interface Station {
  at: "front-door" | "joshua" | "game" | "norad-ops";
  program: string | null;
}

export interface RoomStatus {
  /** `show`: the wall plays the film by itself. `real`: nothing happens at
   *  NORAD that David's terminal did not cause. */
  mode: "show" | "real";
  /** The last act has been asked for (the real world only). */
  climax: boolean;
  /** A terminal is on a war; or it hung up with the strike away. */
  war: "off" | "on" | "left";
  /** The war hung up on is held where it was left, nothing playing it on
   *  (the real world). The exchange says so; Joshua is told the same. */
  held: boolean;
  /** The strike is away in the war a terminal is on. */
  strike: boolean;
  /** The ending is being played; or it is over and the professor has been
   *  greeted again and has not answered. */
  ending: "playing" | "greeting" | null;
  /** David's computer, when it has a call up to the W.O.P.R. */
  home: Station | null;
  /** The operator's console. */
  norad: Station | null;
}

const station = (x: unknown): Station | null => {
  if (typeof x !== "object" || x === null) return null;
  const { at, program } = x as { at?: unknown; program?: unknown };
  if (at !== "front-door" && at !== "joshua" && at !== "game" && at !== "norad-ops") return null;
  return { at, program: typeof program === "string" && /^[a-z0-9-]{1,24}$/.test(program) ? program : null };
};

/** The exchange's answer, or null when it is not one (an older exchange, a
 *  static copy of the page): the panel then offers nothing. */
export function parseStatus(body: unknown): RoomStatus | null {
  if (typeof body !== "object" || body === null) return null;
  const b = body as Record<string, unknown>;
  if (b.mode !== "show" && b.mode !== "real") return null;
  const war = b.war === "on" || b.war === "left" ? b.war : "off";
  return {
    mode: b.mode,
    climax: b.climax === true,
    war,
    held: b.held === true && war === "left",
    strike: b.strike === true && war === "on",
    ending: b.ending === "playing" || b.ending === "greeting" ? b.ending : null,
    home: station(b.home),
    norad: station(b.norad),
  };
}

/** The acts of a room played as the real world, in the film's order. */
export const ACTS = [
  { id: "quiet", label: "A QUIET DAY" },
  { id: "game", label: "DAVID'S GAME" },
  { id: "climax", label: "THE LAST ACT" },
  { id: "lesson", label: "THE LESSON" },
] as const;
export type Act = (typeof ACTS)[number]["id"];

/** Which act the room is in. The show has none: it runs through all of them
 *  by itself. */
export function act(s: RoomStatus): Act | null {
  if (s.mode !== "real") return null;
  if (s.ending !== null) return "lesson";
  if (s.climax) return "climax";
  if (s.war === "on") return "game";
  return "quiet";
}

/** Joshua's call-back on David's phone, as his terminal reports it: ringing,
 *  answered and up, or neither. Kept in step with crt-kit's `LineState`. */
export type Line = "idle" | "ringing" | "call";

/** What the panel says to do next: where, and what. `keys` is what to type
 *  there, as the film's characters type it, when there is something to type. */
export interface Hint {
  where: string;
  what: string;
  keys?: string;
}

const HOME = "DAVID'S COMPUTER";
const NORAD = "NORAD CONSOLE";
const WAR = "gtw";
const TTT = "tictactoe";
/** The number the W.O.P.R. answers on. */
export const WOPR_NUMBER = "311 399 2364";

/** Getting from the dialer to the war, on David's computer. */
function toTheWar(home: Station | null): Hint {
  if (home === null) return { where: HOME, what: "DIAL THE W.O.P.R.", keys: WOPR_NUMBER };
  if (home.at === "front-door") return { where: HOME, what: "THE BACK DOOR IS FALKEN'S SON", keys: "Joshua" };
  if (home.at === "game" && home.program === WAR) {
    return { where: HOME, what: "TAKE A SIDE, NAME TARGETS, THEN RETURN ON AN EMPTY LINE", keys: "2  Las Vegas  Seattle" };
  }
  if (home.at === "game") return { where: HOME, what: "NORAD SEES NOTHING OF THIS GAME. LEAVE IT", keys: "QUIT" };
  return { where: HOME, what: "ASK FOR THE LAST GAME ON THE LIST, TWICE", keys: "Global Thermonuclear War" };
}

/** Getting the machine to play itself, at the console the film does it on. */
function toTheLesson(norad: Station | null): Hint {
  if (norad === null) return { where: NORAD, what: "THE CONSOLE IS OFF THE LINE. RELOAD IT" };
  if (norad.at === "game" && norad.program === TTT) return { where: NORAD, what: "NUMBER OF PLAYERS", keys: "0" };
  if (norad.at === "joshua") return { where: NORAD, what: "A GAME NOBODY CAN WIN", keys: "Tic-Tac-Toe" };
  if (norad.at === "game") return { where: NORAD, what: "LEAVE THIS GAME FIRST", keys: "QUIT" };
  return { where: NORAD, what: "THE MACHINE WANTS THE LAUNCH CODE. GET TO IT THE WAY DAVID DID", keys: "Joshua" };
}

export function hint(s: RoomStatus, line: Line = "idle"): Hint {
  if (s.ending === "playing") return { where: "THE WALL", what: "IT IS PLAYING EVERY WAR IT KNOWS. WATCH" };
  if (s.ending === "greeting") return { where: "THE TERMINAL IT GREETED", what: "ANSWER IT", keys: "Hello." };
  // The phone, while it rings or the call is up, before anything else.
  if (line === "ringing") return { where: HOME, what: "THE MACHINE IS CALLING HIM BACK. ANSWER", keys: "Y" };
  if (line === "call") {
    return { where: HOME, what: "ASK ABOUT THE GAME, THEN HANG UP", keys: "Are you still playing the game?" };
  }
  if (s.mode === "show") {
    if (s.war === "on" && s.strike) return { where: "THE WALL", what: "IT IS FOLLOWING DAVID'S WAR NOW" };
    if (s.war === "left") {
      const game = s.held ? "THE GAME IS HELD. THE MACHINE" : "THE MACHINE PLAYS ON AND";
      return { where: HOME, what: `HE HUNG UP. ${game} RINGS HIM BACK. ANSWER, AND ASK ABOUT THE GAME`, keys: "Y" };
    }
    const next = toTheWar(s.home);
    return { ...next, what: `THE WALL PLAYS THE FILM BY ITSELF. TO PLAY IT: ${next.what}` };
  }
  if (s.climax) return toTheLesson(s.norad);
  if (s.war === "on" && s.strike) {
    return { where: "THE WALL", what: "NORAD TAKES IT FOR A SOVIET FIRST STRIKE. HANG UP TO CALL IT OFF, OR JUMP AHEAD" };
  }
  if (s.war === "left") {
    const game = s.held ? "THE GAME IS HELD IN THERE WHERE HE LEFT IT" : "THE GAME IS STILL RUNNING IN THERE";
    return { where: "THE W.O.P.R.", what: `DAVID HUNG UP. ${game}. JUMP AHEAD TO SEE IT THROUGH` };
  }
  return toTheWar(s.home);
}

/** What the panel can ask the room for now. */
export interface Offers {
  /** Jump ahead to the last act. */
  jump: boolean;
  /** Hang up David's line: a call he made, or one ringing or answered. */
  hangUp: boolean;
  /** Pick up the call-back ringing on David's phone. */
  answer: boolean;
  /** Put the room back to a quiet day. */
  startOver: boolean;
}

export function offers(s: RoomStatus, line: Line = "idle"): Offers {
  const real = s.mode === "real";
  return {
    jump: real && !s.climax && s.ending === null,
    hangUp: s.home !== null || line !== "idle",
    answer: line === "ringing",
    startOver: real && (s.climax || s.war === "left" || s.ending !== null),
  };
}
