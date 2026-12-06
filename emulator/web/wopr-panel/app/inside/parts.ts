// The parts of the machine as this page takes it apart: what each is called,
// what it would have been built from in 1983, where it sits in the cabinet,
// and how it comes away.
//
// The film never opens the W.O.P.R. Only part 1, the enclosure, is on screen;
// everything else is a reading of what a machine like it would have held,
// kept to hardware that was shipping or had been shown in public by the
// middle of 1983. Where a line ties a part to what this homage runs, the tie
// is a fact about the programs in this repository (wopr/, joshua/, games/).
//
// Positions are the cabinet model's own metres (the site repo's
// build_wopr.py): X along the machine from its left end, Y from the front
// face to the back, Z up from the floor.
//
// Pure data: no three.js and no DOM, so it can be checked under `node --test`.

export type Vec3 = readonly [number, number, number];
/** x0, x1, y0, y1, z0, z1 */
export type Box = readonly [number, number, number, number, number, number];

/** One straight move of a piece: `by` metres, begun and finished at these
 *  points of the page's one control (0 assembled, 1 fully apart). */
export interface Move {
  by: Vec3;
  from: number;
  to: number;
}

/** Cards that slide out of a cage after the cage has moved: the last `count`
 *  rise in a staircase, the furthest by `by`. */
export interface Fan {
  by: Vec3;
  from: number;
  to: number;
}

/** A cover laid down on the floor once it is off: a turn about the machine's
 *  long axis, through the line at `pivot` (Y, Z), by `angle` radians (positive
 *  takes its top towards the front). It turns where it sat; the moves carry it. */
export interface Lay {
  pivot: readonly [number, number];
  angle: number;
  from: number;
  to: number;
}

export interface Piece {
  /** A node of the skins model, or the name of a builder in innards.ts. */
  key: string;
  /** Where it sits when the machine is whole. */
  box: Box;
  moves: readonly Move[];
  fan?: Fan;
  lay?: Lay;
}

export interface Part {
  /** Its name in the page's address (`?part=`). */
  id: string;
  /** Index number, as on the figure. */
  no: number;
  name: string;
  /** The 1983 technology it is read as. */
  tech: string;
  /** Real hardware of that kind, by maker and model, each with the year it
   *  shipped or was shown: nothing later than 1983. The film names none of it. */
  made?: readonly string[];
  /** Two or three short lines. */
  text: readonly string[];
  /** What it has to do with this homage, where something true can be said. */
  tie?: string;
  pieces: readonly Piece[];
  /** Where the figure's leader line touches it: fractions of a piece's box
   *  along X, Y and Z (top centre when not given), and which piece (the
   *  first when not given). */
  anchor?: Vec3;
  anchorPiece?: number;
  /** Where to stand to see it once it is picked: a turn round the machine
   *  from the opening view, and a tilt, radians. The opening view when not given. */
  view?: { turn: number; tilt?: number };
  /** Seen on the machine as it stands shut: the covers themselves, and what
   *  shows through their openings. Everything else is behind the covers. */
  shows?: true;
}

// The cabinet (build_wopr.py's constants, the ones the insides are fitted to).
export const CABINET = {
  length: 2.65,
  depth: 1.52,
  baseTop: 0.72,
  shelf: 0.775,
  slotTop: 0.955,
  lidTop: 1.165,
  spineTop: 1.3,
  towerX: [1.66, 2.4] as const,
  towerTop: 1.42,
};

// The control's three stages overlap a little, so that nothing waits for
// something else to stop.
export const STAGES = {
  skins: [0.0, 0.34] as const,
  assemblies: [0.3, 0.64] as const,
  modules: [0.64, 1.0] as const,
};

const [S0, S1] = STAGES.skins;
const [A0, A1] = STAGES.assemblies;
const [M0, M1] = STAGES.modules;

/** A move in the skins' stage, started `late` of the way into it. */
function skin(by: Vec3, late = 0): Move {
  const span = (S1 - S0) * 0.72;
  const from = S0 + (S1 - S0 - span) * late;
  return { by, from, to: from + span };
}
/** A cover's second move, out of the way of what is behind it: all through
 *  the assemblies' stage. */
function clear(by: Vec3): Move {
  return { by, from: A0, to: A1 };
}
// How far the top of the enclosure ends above where it sat.
const TOP = 1.9;
function assembly(by: Vec3, late = 0): Move {
  const span = (A1 - A0) * 0.76;
  const from = A0 + (A1 - A0 - span) * late;
  return { by, from, to: from + span };
}
function modules(by: Vec3, late = 0): Fan {
  const span = (M1 - M0) * 0.8;
  const from = M0 + (M1 - M0 - span) * late;
  return { by, from, to: from + span };
}

export const PARTS: readonly Part[] = [
  {
    id: "enclosure",
    shows: true,
    anchor: [0.75, 0.3, 1],
    anchorPiece: 3,
    no: 1,
    name: "ENCLOSURE",
    tech: "PAINTED STEEL COVERS ON A WELDED FRAME",
    text: [
      "THE ONLY PART THE FILM SHOWS.",
      "TWO LIDS OVER THE LAMP SLOTS, A HOOD WITH THE WINDOW, HATCHED SKIRTS ROUND THE BASE.",
    ],
    pieces: [
      // The top comes off first and hangs just above; once the insides start
      // to move it goes right up, clear of everything, still in one piece.
      { key: "lid_front", box: [0.13, 1.66, 0.07, 0.62, 0.955, 1.17], moves: [skin([0, 0, 0.72], 0), clear([0, 0, TOP - 0.72])] },
      { key: "lid_rear", box: [0.13, 1.66, 0.9, 1.45, 0.955, 1.17], moves: [skin([0, 0, 1.02], 0.1), clear([0, 0, TOP - 1.02])] },
      { key: "spine", box: [0.03, 1.66, 0.62, 0.9, 0.71, 1.3], moves: [skin([0, 0, 1.36], 0.2), clear([0, 0, TOP - 1.36])] },
      { key: "hood", box: [1.66, 2.4, 0.02, 1.5, 0.65, 1.42], moves: [skin([0, 0, 1.25], 0.15), clear([0, 0, TOP - 1.25])] },
      { key: "end_left", box: [0.0, 0.165, 0.0, 1.52, 0.1, 0.72], moves: [skin([-0.75, 0, 0], 0.5), clear([-0.25, 0, 0])] },
      { key: "end_right", box: [2.39, 2.65, 0.0, 1.52, 0.1, 1.14], moves: [skin([1.2, 0, 0], 0.5), clear([1.8, 0, 0])] },
      // The long skirts stand off, and are laid on the floor, outside up, as soon
      // as they are far enough out to go down without touching the base: a
      // skirt left standing hides the very drawers it came off.
      {
        key: "skirt_front",
        box: [0.165, 2.445, -0.05, 0.15, 0.1, 0.75],
        moves: [skin([0, -1.5, 0], 0.6), clear([0, -0.7, -0.09])],
        lay: { pivot: [0.15, 0.1], angle: -Math.PI / 2, from: S0 + 0.14, to: S1 - 0.03 },
      },
      {
        key: "skirt_rear",
        box: [0.165, 2.445, 1.37, 1.57, 0.1, 0.75],
        moves: [skin([0, 1.5, 0], 0.6), clear([0, 0.7, -0.09])],
        lay: { pivot: [1.37, 0.1], angle: Math.PI / 2, from: S0 + 0.14, to: S1 - 0.03 },
      },
    ],
  },
  {
    id: "lamp-panels",
    shows: true,
    anchor: [0.88, 0, 0.5],
    no: 2,
    name: "LAMP PANELS",
    tech: "INCANDESCENT INDICATOR LAMPS ON DRIVER BOARDS",
    made: [
      "TYPE 327 LAMPS, AS CHICAGO MINIATURE MADE THEM: 28 VOLTS, 40 MILLIAMPERES, MIDGET FLANGE BASE",
      "SPRAGUE ULN-2003A DARLINGTON DRIVERS, SEVEN LAMPS TO A CHIP (BY 1976)",
    ],
    text: [
      "754 LAMPS ON EACH SIDE OF THE MACHINE.",
      "ON LARGE COMPUTERS OF THE 1960S AND 1970S A PANEL LIKE THIS SHOWED REGISTERS AND STATUS, ONE BIT A LAMP.",
    ],
    tie: "ON THE MACHINE'S OWN PAGE THEY STEP EACH TIME ONE OF ITS PROGRAMS RUNS.",
    pieces: [
      // a panel comes away with its driver boards behind it, then leaves them
      {
        key: "panel_front",
        box: [0.28, 1.41, 0.215, 0.62, 0.773, 0.957],
        moves: [assembly([0, -0.95, 0], 0), { by: [0, -0.24, 0], from: M0, to: M0 + 0.2 }],
      },
      {
        key: "panel_rear",
        box: [0.28, 1.41, 0.9, 1.305, 0.773, 0.957],
        moves: [assembly([0, 0.95, 0], 0), { by: [0, 0.24, 0], from: M0, to: M0 + 0.2 }],
      },
      {
        key: "drivers_front",
        box: [0.3, 1.39, 0.235, 0.262, 0.78, 0.95],
        moves: [assembly([0, -0.95, 0], 0)],
      },
      {
        key: "drivers_rear",
        box: [0.3, 1.39, 1.258, 1.285, 0.78, 0.95],
        moves: [assembly([0, 0.95, 0], 0)],
      },
    ],
  },
  {
    id: "display",
    shows: true,
    view: { turn: 0.45 },
    anchor: [0.9, 0, 0.5],
    no: 3,
    name: "DISPLAY MODULE",
    tech: "LAMP CLUSTERS, BAR GRAPHS AND A FLUORESCENT DOT PANEL",
    made: [
      "ISE ELECTRONICS ITRON DOT MATRIX FLUORESCENT DISPLAY: 256 BY 256 DOTS, SHOWN IN 1982",
      "HEWLETT-PACKARD HDSP-4820 TEN-ELEMENT LED BAR GRAPH ARRAYS, IN HP'S CATALOG OF JANUARY 1983",
      "TYPE 327 LAMPS IN THE CLUSTERS, AS ON THE PANELS",
    ],
    text: [
      "THE TOWER WINDOW: TWO CLUSTERS OF SIXTEEN LAMPS, FOUR BAR GRAPHS, AND A READOUT BETWEEN THEM.",
    ],
    tie: "ON THE MACHINE'S OWN PAGE THE READOUT COUNTS DOWN TO FIRST IMPACT, THEN SHOWS THE CODE.",
    pieces: [
      {
        key: "window",
        box: [1.758, 2.302, 0.09, 0.108, 0.998, 1.252],
        moves: [assembly([0, -1.22, 0], 0), { by: [0, -0.2, 0], from: M0, to: M0 + 0.2 }],
      },
      {
        key: "display_back",
        box: [1.76, 2.3, 0.108, 0.15, 1.0, 1.25],
        moves: [assembly([0, -1.22, 0], 0)],
      },
    ],
  },
  {
    id: "main-processor",
    anchor: [0.04, 0.2, 1],
    no: 4,
    name: "MAIN PROCESSOR",
    tech: "ECL LOGIC ON REFRIGERATED COLD PLATES. HAND-WIRED TWISTED-PAIR BACKPLANE",
    made: [
      "CRAY RESEARCH CRAY-1 (1976): FAIRCHILD ECL GATES AND MEMORY CHIPS ON COPPER PLATES, COOLED BY FREON",
      "CRAY X-MP (1982): ECL GATE ARRAYS, 16 GATES TO A CHIP",
      "MOTOROLA MECL 10K (1971), THE ECL FAMILY BUILT FOR GATE DELAYS OF ABOUT 2 NANOSECONDS",
    ],
    text: [
      "THE FASTEST LOGIC OF THE DAY RAN HOT. EACH PAIR OF BOARDS IS CLAMPED TO A COPPER PLATE, AND THE PLATES TO A CHILLED WALL.",
      "THE BACKPLANE BEHIND THEM IS WIRED BY HAND IN TWISTED PAIRS, EACH CUT TO LENGTH FOR ITS DELAY.",
    ],
    tie: "THE GAME EXECUTIVE RUNS HERE. OURS IS FORTRAN: IT ANSWERS LOGON: AND PLAYS THE WARS.",
    pieces: [
      {
        key: "main_processor",
        box: [0.3, 1.39, 0.272, 0.61, 0.78, 1.15],
        moves: [],
        fan: modules([0, 0, 0.28], 0),
      },
    ],
  },
  {
    id: "symbolic-processor",
    anchor: [0.04, 0.6, 1],
    no: 5,
    name: "SYMBOLIC PROCESSOR",
    tech: "TAGGED LISP PROCESSOR, BUILT FROM TTL",
    made: [
      "SYMBOLICS 3600 (1983): 36-BIT WORDS",
      "MIT CADR (DESCRIBED IN 1979), SOLD AS THE SYMBOLICS LM-2 (1981)",
    ],
    text: [
      "EVERY WORD CARRIES A TAG THAT SAYS WHAT IT HOLDS, AND THE HARDWARE READS THE TAG AS IT WORKS.",
      "AIR COOLED, ON LARGER BOARDS THAN ITS NEIGHBOUR.",
    ],
    tie: "JOSHUA RUNS HERE. OURS IS A LISP PROGRAM WITH GOALS, A BELIEF ABOUT WHO IS CALLING, AND TABLES IT LEARNED IN 20,000 GAMES OF TIC-TAC-TOE AND 20,000 SMALL WARS.",
    pieces: [
      {
        key: "symbolic_processor",
        box: [0.3, 1.39, 0.91, 1.25, 0.78, 1.15],
        moves: [assembly([0, 0, 0.5], 0.3)],
        fan: modules([0, 0, 0.28], 0.15),
      },
    ],
  },
  {
    id: "parallel-bank",
    anchor: [0.3, 0.6, 1],
    no: 6,
    name: "PARALLEL BANK",
    tech: "24 BIT-SLICE PROCESSORS. MACHINES WITH MANY PROCESSORS WERE STILL RARE IN 1983",
    made: [
      "ADVANCED MICRO DEVICES AM2901 FOUR-BIT SLICE (1975), WITH THE AM2910 MICROPROGRAM CONTROLLER",
      "ICL DISTRIBUTED ARRAY PROCESSOR (1979): 4,096 ONE-BIT PROCESSORS TAKING EACH STEP TOGETHER",
      "GOODYEAR MPP, DELIVERED TO NASA GODDARD IN MAY 1983: 16,384 ONE-BIT PROCESSORS ON THE SAME PLAN",
    ],
    text: [
      "EACH CARD IS A SMALL COMPUTER OF ITS OWN.",
      "TOGETHER THEY PLAY MANY GAMES AT ONCE, EACH FROM A DIFFERENT OPENING.",
    ],
    tie: "IN THE ENDING THE MACHINE PLAYS EVERY STRATEGY IT HAS. OURS HAS 157, AND EACH ENDS WINNER: NONE.",
    pieces: [
      {
        key: "parallel_bank",
        box: [1.71, 2.35, 0.34, 0.9, 0.78, 1.35],
        moves: [],
        fan: modules([0, 0, 0.46], 0.3),
      },
    ],
  },
  {
    id: "code-search",
    anchor: [0.95, 0, 0.8],
    no: 7,
    name: "CODE SEARCH UNIT",
    tech: "HARDWIRED COUNTERS AND COMPARATORS",
    made: [
      "TEXAS INSTRUMENTS 74S163 COUNTERS AND 74S85 COMPARATORS, SCHOTTKY TTL",
      "MONOLITHIC MEMORIES PAL PROGRAMMABLE LOGIC (1978)",
      "DIFFIE AND HELLMAN DESCRIBED A SPECIAL-PURPOSE KEY SEARCH MACHINE IN PRINT IN 1977",
    ],
    text: [
      "TEN CARDS, ONE FOR EACH CHARACTER OF THE LAUNCH CODE.",
      "EACH TRIES VALUES FOR ITS POSITION AND HOLDS THE ONE THAT ANSWERS.",
    ],
    tie: "ON THE MACHINE'S OWN PAGE THE CODE RESOLVES A CHARACTER AT A TIME AT DEFCON 1: NINE WHILE THE WAR RUNS, THE TENTH WHEN IT IS OVER.",
    pieces: [
      {
        key: "code_search",
        box: [1.72, 2.34, 0.14, 0.3, 0.8, 1.35],
        moves: [assembly([0, -0.56, 0], 0.4)],
        fan: modules([0, 0, 0.2], 0.5),
      },
    ],
  },
  {
    id: "memory",
    view: { turn: 2.9 },
    anchor: [0.5, 0, 0.15],
    no: 8,
    name: "MAIN MEMORY",
    tech: "64K DYNAMIC RAM ON ARRAY CARDS, WITH ERROR CORRECTION",
    made: [
      "HITACHI HM4864 AND MOTOROLA MCM6665 64K CHIPS, FIRST AND SECOND IN A 1981 COUNT OF 64K MAKERS",
      "ADVANCED MICRO DEVICES AM2960 ERROR DETECTION AND CORRECTION UNIT (BY 1981)",
    ],
    text: [
      "ROWS OF 64-KILOBIT CHIPS, THE COMMON LARGE MEMORY CHIP OF 1983.",
      "EXTRA BITS ON EVERY WORD LET THE MACHINE CORRECT ONE WRONG BIT AND NOTICE TWO.",
    ],
    pieces: [
      {
        key: "memory",
        box: [1.71, 2.35, 0.94, 1.46, 0.78, 1.35],
        moves: [assembly([0, 0, 0.62], 0.5)],
        fan: modules([0, 0.3, 0], 0.6),
      },
    ],
  },
  {
    id: "bubble-store",
    view: { turn: 2.9 },
    anchor: [0.15, 0.2, 1],
    no: 9,
    name: "BUBBLE STORE",
    tech: "MAGNETIC BUBBLE MEMORY, ONE MEGABIT A MODULE",
    made: [
      "INTEL MAGNETICS 7110 (1979), THE FIRST ONE-MEGABIT BUBBLE MEMORY ON SALE",
      "TEXAS INSTRUMENTS TBM0103 (1977), 92 KILOBITS",
    ],
    text: [
      "NO MOVING PARTS, AND IT KEEPS WHAT IT HOLDS WITH THE POWER OFF.",
      "SLOWER THAN THE MAIN MEMORY, AND SUITED TO MILITARY EQUIPMENT: IT HOLDS WHAT MUST NOT BE LOST.",
    ],
    pieces: [
      {
        key: "bubble_store",
        box: [1.71, 2.35, 0.82, 1.47, 0.14, 0.69],
        // Out of the back, then lifted: on the floor behind the machine it
        // would stand hidden from where the page opens.
        moves: [
          { by: [0, 1.3, 0], from: A0 + 0.06, to: A0 + 0.26 },
          { by: [0, 0, 0.9], from: A0 + 0.2, to: A1 },
        ],
        fan: modules([0, 0, 0.26], 0.8),
      },
    ],
  },
  {
    id: "disks",
    anchor: [0.2, 0.25, 1],
    anchorPiece: 1,
    no: 10,
    name: "DISK ASSEMBLIES",
    tech: "SEALED WINCHESTER HEAD-DISK ASSEMBLIES, A FEW HUNDRED MEGABYTES EACH",
    made: [
      "FUJITSU M2351 EAGLE (1982): 474 MEGABYTES ON 10.5-INCH PLATTERS, IN A 19-INCH RACK",
    ],
    text: [
      "FOUR DRIVES. PLATTERS AND HEADS ARE SEALED IN TOGETHER, SO DUST CANNOT REACH THEM.",
    ],
    tie: "THE LIBRARY OF SCENARIOS: THE LIST OF GAMES, AND THE 157 STRATEGIES FROM USSR FIRST STRIKE TO CASPIAN DEFENCE.",
    pieces: [
      {
        key: "disks_upper",
        box: [0.2, 1.25, 0.06, 0.7, 0.42, 0.68],
        moves: [assembly([0, -0.66, 0], 0.6)],
        fan: modules([0, 0, 0.085], 0.7),
      },
      {
        key: "disks_lower",
        box: [0.2, 1.25, 0.06, 0.7, 0.14, 0.4],
        moves: [assembly([0, -1.3, 0], 0.6)],
        fan: modules([0, 0, 0.13], 0.7),
      },
    ],
  },
  {
    id: "communications",
    view: { turn: 0.45 },
    anchor: [0.95, 0.3, 1],
    no: 11,
    name: "COMMUNICATIONS",
    tech: "RACK MODEMS WITH AUTO-ANSWER. KEY GENERATORS ON THE LEASED CIRCUITS",
    made: [
      "WESTERN ELECTRIC DATA SET 212A (1976): 1200 OR 300 BITS A SECOND, AND IT ANSWERS BY ITSELF",
      "WESTERN ELECTRIC 103-TYPE DATA SETS FOR 300 BITS A SECOND",
      "KG-13 KEY GENERATORS, IN SERVICE SINCE ABOUT 1963, FEEDING 2400 BIT A SECOND MODEMS",
    ],
    text: [
      "TWELVE LINES. ELEVEN ARE LEASED CIRCUITS BEHIND ENCRYPTORS, OUT TO THE MISSILE FIELDS.",
      "ONE IS A DIAL-UP LINE SET TO ANSWER, AND NOBODY CLOSED IT.",
    ],
    tie: "IT ANSWERS ON 311 399 2364, AT 600 BAUD.",
    pieces: [
      {
        key: "communications",
        box: [1.71, 2.35, 0.0, 0.7, 0.14, 0.69],
        moves: [assembly([0, -0.86, 0], 0.7)],
        fan: modules([0, -0.2, 0], 0.9),
      },
    ],
  },
  {
    id: "power",
    view: { turn: -1.9 },
    anchor: [0.08, 0.8, 1],
    no: 12,
    name: "POWER CONVERTERS",
    tech: "400 HZ SUPPLY, TRANSFORMER-RECTIFIERS, LOW VOLTAGE AT HIGH CURRENT",
    made: [
      "THE CRAY-1 (1976) TOOK 115 KILOWATTS AT 208 VOLTS, 400 HZ",
    ],
    text: [
      "LARGE MACHINES TOOK 400 HZ POWER FROM A MOTOR-GENERATOR, WHICH KEEPS TRANSFORMERS AND FILTERS SMALL.",
      "ECL LOGIC WANTS -5.2 AND -2 VOLTS AT HUNDREDS OF AMPERES.",
    ],
    pieces: [
      { key: "power", box: [0.2, 1.25, 0.82, 1.46, 0.14, 0.69], moves: [assembly([0, 1.0, 0], 0.8)] },
    ],
  },
  {
    id: "spine",
    view: { turn: -0.6, tilt: 0.25 },
    anchor: [0.03, 0.5, 0.9],
    no: 13,
    name: "SPINE",
    tech: "COPPER BUS BARS, REFRIGERANT MANIFOLD, LACED CABLE LOOMS",
    text: [
      "THE TALL BAND BETWEEN THE LIDS.",
      "CURRENT, COOLANT AND SIGNALS RUN ALONG IT TO BOTH PROCESSORS.",
    ],
    pieces: [{ key: "spine_run", box: [0.1, 1.66, 0.645, 0.875, 0.74, 1.26], moves: [] }],
  },
  {
    id: "cooling",
    // from its own end, and from high enough to see it over the end cover that came off it
    view: { turn: 1.9, tilt: 0.3 },
    anchor: [1, 0.6, 1],
    no: 14,
    name: "COOLING",
    tech: "REFRIGERANT TO THE COLD PLATES. BLOWERS FOR THE AIR-COOLED CAGES",
    made: [
      "FREON THROUGH STAINLESS STEEL TUBES IN THE COLD BARS, AS IN THE CRAY-1 (1976)",
      "ROTRON MUFFIN FANS AND BLOWERS",
    ],
    text: [
      "THE COMPRESSORS STAND IN ANOTHER ROOM.",
      "THEIR LINES COME UP THROUGH THE FLOOR TO THE VALVES AND THE EXCHANGER HERE.",
    ],
    pieces: [
      { key: "cooling", box: [2.42, 2.6, 0.16, 1.36, 0.14, 1.1], moves: [assembly([1.2, 0, 0], 0.4)] },
    ],
  },
  {
    id: "frame",
    anchor: [0.008, 0.01, 0.45],
    no: 15,
    name: "FRAME",
    tech: "WELDED STEEL FRAME, CARD CAGES, CABLE DROP TO THE RAISED FLOOR",
    text: [
      "EVERYTHING ELSE BOLTS TO IT.",
      "POWER AND SIGNAL CABLES LEAVE THROUGH THE PLINTH INTO THE RAISED FLOOR, AS IN ANY COMPUTER ROOM OF THE TIME.",
    ],
    pieces: [
      { key: "frame", box: [0.05, 2.6, 0.05, 1.47, 0.0, 1.39], moves: [] },
      { key: "plinth", box: [0.05, 2.6, 0.05, 1.47, 0.0, 0.11], moves: [] },
      { key: "tray_front", box: [0.13, 1.66, 0.07, 0.62, 0.71, 0.96], moves: [] },
      { key: "tray_rear", box: [0.13, 1.66, 0.9, 1.45, 0.71, 0.96], moves: [] },
    ],
  },
];

export function partById(id: string | null | undefined): Part | null {
  if (!id) return null;
  return PARTS.find((p) => p.id === id) ?? null;
}

export function partByNo(no: number): Part | null {
  return PARTS.find((p) => p.no === no) ?? null;
}

/** "07" */
export function index(part: Part): string {
  return String(part.no).padStart(2, "0");
}
