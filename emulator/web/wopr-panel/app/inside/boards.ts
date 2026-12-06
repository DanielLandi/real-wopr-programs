// The printed circuit boards, the wire-wrapped backplanes and the other
// flat things inside the machine, painted on canvases when the page loads:
// nothing here is downloaded. Each board is laid out in millimetres from its
// bottom-left corner, the edge connector along the bottom, and painted twice:
// once in colour and once as heights, so that light catches the chips.
//
// Browser only (innards.ts uses it). Everything that looks random comes from
// a seeded generator, so the boards are the same on every visit.

import * as THREE from "three";

/** A small seeded generator (mulberry32). */
export function seeded(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export type Kind =
  | "dip" // black plastic dual in-line
  | "cer" // ceramic dual in-line with a gold lid
  | "prom" // a DIP with a paper label
  | "flat" // small ceramic flat pack
  | "sip" // resistor network
  | "can" // metal can: an oscillator, a bubble module's shield
  | "xfmr" // line transformer
  | "relay"
  | "cap" // electrolytic, seen end on
  | "hdr" // pin header for a ribbon cable
  | "to220" // power transistor on its tab
  | "res" // a row of axial resistors
  | "pad"; // a lamp socket's solder joints

export interface Chip {
  k: Kind;
  /** Millimetres from the board's left edge and its bottom edge. */
  x: number;
  y: number;
  w: number;
  h: number;
}

export interface BoardSpec {
  /** Millimetres. */
  w: number;
  h: number;
  /** Solder mask, as a CSS colour, and the lighter colour of copper under it. */
  mask: string;
  trace: string;
  chips: Chip[];
  /** Gold edge fingers along the bottom, as runs (x0, x1) in millimetres. */
  fingers?: [number, number][];
  /** A copper border: the cold plate a board is clamped to, showing round it. */
  plate?: number;
  seed: number;
  /** Canvas pixels along the longer side. */
  px?: number;
}

export interface Painted {
  map: THREE.CanvasTexture;
  bump: THREE.CanvasTexture;
}

/** `rows` by `cols` of one component, on a pitch. */
export function grid(
  k: Kind, x: number, y: number, w: number, h: number,
  cols: number, rows: number, px: number, py: number,
): Chip[] {
  const out: Chip[] = [];
  for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) out.push({ k, x: x + c * px, y: y + r * py, w, h });
  return out;
}

const HEIGHT: Record<Kind, number> = {
  dip: 150, cer: 170, prom: 160, flat: 90, sip: 140, can: 255, xfmr: 255, relay: 230, cap: 255, hdr: 200,
  to220: 220, res: 80, pad: 60,
};

function canvas(w: number, h: number): [HTMLCanvasElement, CanvasRenderingContext2D] {
  const c = document.createElement("canvas");
  c.width = w;
  c.height = h;
  const g = c.getContext("2d");
  if (!g) throw new Error("no 2d canvas");
  return [c, g];
}

function texture(c: HTMLCanvasElement, colour: boolean, anisotropy: number): THREE.CanvasTexture {
  const t = new THREE.CanvasTexture(c);
  if (colour) t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = anisotropy;
  t.generateMipmaps = true;
  t.minFilter = THREE.LinearMipmapLinearFilter;
  return t;
}

/** Paint a board. `anisotropy` is the renderer's limit: boards are mostly
 *  seen at a slant. */
export function paintBoard(spec: BoardSpec, anisotropy: number): Painted {
  const long = spec.px ?? 1024;
  const s = long / Math.max(spec.w, spec.h); // pixels a millimetre
  const W = Math.round(spec.w * s);
  const H = Math.round(spec.h * s);
  const [cc, g] = canvas(W, H);
  const [bc, b] = canvas(Math.round(W / 2), Math.round(H / 2));
  const rnd = seeded(spec.seed);
  // millimetres from the bottom-left to canvas pixels
  const X = (mm: number) => mm * s;
  const Y = (mm: number) => H - mm * s;
  b.scale(0.5, 0.5);
  b.fillStyle = "#000";
  b.fillRect(0, 0, W, H);

  // --- the bare board ----------------------------------------------------
  g.fillStyle = spec.mask;
  g.fillRect(0, 0, W, H);
  // mottle, so no board is one flat colour
  for (let i = 0; i < 140; i++) {
    g.fillStyle = `rgba(${rnd() < 0.5 ? "0,0,0" : "255,255,255"},${0.012 + rnd() * 0.02})`;
    const w = 20 + rnd() * 180;
    g.fillRect(rnd() * W, rnd() * H, w, 8 + rnd() * 60);
  }
  // traces: bundles running across and down, lighter where copper lies under the mask
  g.strokeStyle = spec.trace;
  g.lineWidth = Math.max(1, s * 0.35);
  for (let i = 0; i < 46; i++) {
    const across = rnd() < 0.5;
    const n = 3 + Math.floor(rnd() * 9);
    const pitch = s * 1.1;
    const a0 = rnd() * (across ? W : H) * 0.8;
    const a1 = a0 + (0.1 + rnd() * 0.5) * (across ? W : H);
    const c0 = rnd() * (across ? H : W);
    const jog = (rnd() - 0.5) * s * 30;
    const mid = a0 + (a1 - a0) * (0.3 + rnd() * 0.4);
    g.beginPath();
    for (let k = 0; k < n; k++) {
      const c = c0 + k * pitch;
      if (across) {
        g.moveTo(a0, c);
        g.lineTo(mid, c);
        g.lineTo(mid + Math.abs(jog), c + jog);
        g.lineTo(a1, c + jog);
      } else {
        g.moveTo(c, a0);
        g.lineTo(c, mid);
        g.lineTo(c + jog, mid + Math.abs(jog));
        g.lineTo(c + jog, a1);
      }
    }
    g.stroke();
  }
  // vias
  g.fillStyle = "rgba(205,205,190,0.75)";
  for (let i = 0; i < 520; i++) {
    g.beginPath();
    g.arc(rnd() * W, rnd() * H, Math.max(0.8, s * 0.45), 0, 7);
    g.fill();
  }
  if (spec.plate) {
    const p = spec.plate * s;
    const grad = g.createLinearGradient(0, 0, W, H);
    grad.addColorStop(0, "#c98556");
    grad.addColorStop(0.5, "#a9643a");
    grad.addColorStop(1, "#c07a4a");
    g.fillStyle = grad;
    g.fillRect(0, 0, W, p);
    g.fillRect(0, H - p, W, p);
    g.fillRect(0, 0, p, H);
    g.fillRect(W - p, 0, p, H);
    g.fillStyle = "rgba(0,0,0,0.35)";
    g.fillRect(p, p, W - 2 * p, s * 0.6);
    g.fillRect(p, p, s * 0.6, H - 2 * p);
    // the board stands proud of its plate
    b.fillStyle = "rgb(40,40,40)";
    b.fillRect(p, p, W - 2 * p, H - 2 * p);
  }
  // edge fingers
  for (const [x0, x1] of spec.fingers ?? []) {
    const depth = 9;
    g.fillStyle = spec.mask;
    g.fillRect(X(x0) - 2, Y(depth) - 2, X(x1) - X(x0) + 4, depth * s + 2);
    for (let x = x0; x < x1 - 1.6; x += 2.54) {
      const grad = g.createLinearGradient(0, Y(depth), 0, Y(0));
      grad.addColorStop(0, "#b8923a");
      grad.addColorStop(0.5, "#e9c766");
      grad.addColorStop(1, "#c9a548");
      g.fillStyle = grad;
      g.fillRect(X(x), Y(depth), s * 1.7, depth * s);
    }
  }

  // --- the components -------------------------------------------------------
  const rect = (x: number, y: number, w: number, h: number) => [X(x), Y(y + h), w * s, h * s] as const;
  for (const c of spec.chips) {
    const [x, y, w, h] = rect(c.x, c.y, c.w, c.h);
    const tall = h > w; // pins on the long sides
    // a soft shadow below and to the right
    g.fillStyle = "rgba(0,0,0,0.33)";
    g.fillRect(x + s * 0.9, y + s * 0.9, w, h);
    b.fillStyle = `rgb(${HEIGHT[c.k]},${HEIGHT[c.k]},${HEIGHT[c.k]})`;
    b.fillRect(x, y, w, h);
    const pins = (colour: string, pitch = 2.54, reach = 1.5) => {
      g.fillStyle = colour;
      const n = Math.max(2, Math.round((tall ? c.h : c.w) / pitch));
      for (let k = 0; k < n; k++) {
        const at = (k + 0.5) / n;
        if (tall) {
          g.fillRect(x - reach * s, y + at * h - s * 0.45, w + 2 * reach * s, s * 0.9);
        } else {
          g.fillRect(x + at * w - s * 0.45, y - reach * s, s * 0.9, h + 2 * reach * s);
        }
      }
    };
    const body = (top: string, bottom: string) => {
      const grad = tall ? g.createLinearGradient(x, 0, x + w, 0) : g.createLinearGradient(0, y, 0, y + h);
      grad.addColorStop(0, top);
      grad.addColorStop(1, bottom);
      g.fillStyle = grad;
      g.fillRect(x, y, w, h);
    };
    const print = (alpha: number) => {
      // two lines of marking, too small to read
      g.fillStyle = `rgba(215,215,205,${alpha})`;
      if (tall) {
        g.fillRect(x + w * 0.3, y + h * 0.22, w * 0.12, h * 0.5);
        g.fillRect(x + w * 0.55, y + h * 0.22, w * 0.12, h * 0.36);
      } else {
        g.fillRect(x + w * 0.22, y + h * 0.3, w * 0.5, h * 0.12);
        g.fillRect(x + w * 0.22, y + h * 0.55, w * 0.36, h * 0.12);
      }
    };
    switch (c.k) {
      case "dip":
        pins("#b9bcc0");
        body("#1d1d1f", "#0e0e10");
        g.fillStyle = "rgba(255,255,255,0.10)";
        g.fillRect(x, y, w, Math.max(1, s * 0.4));
        // the notch
        g.fillStyle = "#050505";
        g.beginPath();
        if (tall) g.arc(x + w / 2, y, w * 0.16, 0, Math.PI);
        else g.arc(x, y + h / 2, h * 0.16, -Math.PI / 2, Math.PI / 2);
        g.fill();
        print(0.34);
        break;
      case "cer": {
        pins("#cdb060");
        body("#5a4c62", "#43384b");
        const lw = tall ? w * 0.62 : Math.min(w * 0.42, h * 1.5);
        const lh = tall ? Math.min(h * 0.42, w * 1.5) : h * 0.62;
        const grad = g.createLinearGradient(x, y, x + w, y + h);
        grad.addColorStop(0, "#f0d27a");
        grad.addColorStop(0.5, "#b8923c");
        grad.addColorStop(1, "#e2c060");
        g.fillStyle = grad;
        g.fillRect(x + (w - lw) / 2, y + (h - lh) / 2, lw, lh);
        g.strokeStyle = "rgba(0,0,0,0.4)";
        g.lineWidth = 1;
        g.strokeRect(x + (w - lw) / 2, y + (h - lh) / 2, lw, lh);
        break;
      }
      case "prom":
        pins("#b9bcc0");
        body("#1d1d1f", "#0e0e10");
        g.fillStyle = "#e6e2d2";
        if (tall) g.fillRect(x + w * 0.12, y + h * 0.16, w * 0.76, h * 0.6);
        else g.fillRect(x + w * 0.16, y + h * 0.12, w * 0.6, h * 0.76);
        g.fillStyle = "rgba(30,40,90,0.7)";
        if (tall) g.fillRect(x + w * 0.42, y + h * 0.24, w * 0.14, h * 0.4);
        else g.fillRect(x + w * 0.24, y + h * 0.42, w * 0.4, h * 0.14);
        break;
      case "flat":
        pins("#d3b864", 1.27, 2.2);
        body("#d8d6d0", "#aeaaa2");
        g.fillStyle = "rgba(60,60,60,0.5)";
        g.fillRect(x + w * 0.2, y + h * 0.35, w * 0.6, h * 0.14);
        break;
      case "sip":
        body(rnd() < 0.5 ? "#c9a227" : "#1b1b1c", rnd() < 0.5 ? "#a8851b" : "#111");
        break;
      case "can": {
        const grad = g.createLinearGradient(x, y, x + w, y + h);
        grad.addColorStop(0, "#e4e6e8");
        grad.addColorStop(0.45, "#9a9da1");
        grad.addColorStop(1, "#cfd2d5");
        g.fillStyle = grad;
        g.fillRect(x, y, w, h);
        g.strokeStyle = "rgba(0,0,0,0.45)";
        g.lineWidth = Math.max(1, s * 0.4);
        g.strokeRect(x + s, y + s, w - 2 * s, h - 2 * s);
        g.fillStyle = "rgba(20,20,20,0.6)";
        g.fillRect(x + w * 0.2, y + h * 0.38, w * 0.6, h * 0.07);
        g.fillRect(x + w * 0.2, y + h * 0.52, w * 0.4, h * 0.07);
        break;
      }
      case "xfmr":
        body("#151515", "#0a0a0a");
        g.fillStyle = "#c8a41c";
        g.fillRect(x + w * 0.16, y + h * 0.1, w * 0.68, h * 0.8);
        g.fillStyle = "rgba(0,0,0,0.25)";
        for (let k = 1; k < 5; k++) g.fillRect(x + w * 0.16, y + h * (0.1 + 0.16 * k), w * 0.68, 1);
        break;
      case "relay":
        body("#3f6d9c", "#2b4f76");
        g.fillStyle = "rgba(255,255,255,0.25)";
        g.fillRect(x + w * 0.1, y + h * 0.12, w * 0.8, h * 0.18);
        break;
      case "cap": {
        const r = Math.min(w, h) / 2;
        g.fillStyle = "#16306a";
        g.beginPath();
        g.arc(x + w / 2, y + h / 2, r, 0, 7);
        g.fill();
        g.fillStyle = "#b9bdc2";
        g.beginPath();
        g.arc(x + w / 2, y + h / 2, r * 0.72, 0, 7);
        g.fill();
        g.strokeStyle = "rgba(0,0,0,0.5)";
        g.beginPath();
        g.moveTo(x + w / 2 - r * 0.5, y + h / 2);
        g.lineTo(x + w / 2 + r * 0.5, y + h / 2);
        g.stroke();
        break;
      }
      case "hdr":
        body("#111", "#0a0a0a");
        g.fillStyle = "#d0b25a";
        for (let k = 0; k < Math.round((tall ? c.h : c.w) / 2.54); k++) {
          const at = (k + 0.5) * 2.54 * s;
          if (tall) {
            g.fillRect(x + w * 0.22, y + at - 1, 2, 2);
            g.fillRect(x + w * 0.68, y + at - 1, 2, 2);
          } else {
            g.fillRect(x + at - 1, y + h * 0.22, 2, 2);
            g.fillRect(x + at - 1, y + h * 0.68, 2, 2);
          }
        }
        break;
      case "to220":
        g.fillStyle = "#b8bbbf";
        g.fillRect(x, y, w, h * 0.45);
        g.fillStyle = "#0d0d0e";
        g.fillRect(x, y + h * 0.4, w, h * 0.6);
        g.fillStyle = "#1a1a1a";
        g.beginPath();
        g.arc(x + w / 2, y + h * 0.2, w * 0.14, 0, 7);
        g.fill();
        break;
      case "res": {
        const n = Math.max(1, Math.round((tall ? c.h : c.w) / 3.2));
        for (let k = 0; k < n; k++) {
          const hue = ["#b98a56", "#a8794a", "#c39a66"][Math.floor(rnd() * 3)];
          g.fillStyle = hue;
          if (tall) g.fillRect(x + w * 0.15, y + (k + 0.2) * (h / n), w * 0.7, (h / n) * 0.6);
          else g.fillRect(x + (k + 0.2) * (w / n), y + h * 0.15, (w / n) * 0.6, h * 0.7);
          g.fillStyle = ["#7a1d12", "#2a2a80", "#111", "#b88a00"][Math.floor(rnd() * 4)];
          if (tall) g.fillRect(x + w * 0.35, y + (k + 0.2) * (h / n), w * 0.1, (h / n) * 0.6);
          else g.fillRect(x + (k + 0.2) * (w / n), y + h * 0.35, (w / n) * 0.6, h * 0.1);
        }
        break;
      }
      case "pad":
        g.fillStyle = "#c9ccd0";
        g.beginPath();
        g.arc(x + w * 0.3, y + h / 2, Math.min(w, h) * 0.2, 0, 7);
        g.arc(x + w * 0.7, y + h / 2, Math.min(w, h) * 0.2, 0, 7);
        g.fill();
        break;
    }
  }
  return { map: texture(cc, true, anisotropy), bump: texture(bc, false, anisotropy) };
}

/** A wire-wrapped backplane seen from its wiring side: rows of gold posts and
 *  a mat of thin wire laid point to point. */
export function paintWireWrap(wMm: number, hMm: number, seed: number, anisotropy: number): Painted {
  const s = 1024 / Math.max(wMm, hMm);
  const W = Math.round(wMm * s);
  const H = Math.round(hMm * s);
  const [cc, g] = canvas(W, H);
  const [bc, b] = canvas(Math.round(W / 2), Math.round(H / 2));
  const rnd = seeded(seed);
  b.scale(0.5, 0.5);
  b.fillStyle = "#000";
  b.fillRect(0, 0, W, H);
  g.fillStyle = "#23301f";
  g.fillRect(0, 0, W, H);
  // posts, in connector blocks
  const pitch = 3.2 * s;
  const cols = Math.floor(W / pitch) - 2;
  const rows = Math.floor(H / pitch) - 2;
  const post = (c: number, r: number) => [(c + 1.5) * pitch, (r + 1.5) * pitch] as const;
  const live = (c: number) => c % 14 < 12;
  for (let r = 0; r < rows; r++) {
    for (let c = 0; c < cols; c++) {
      if (!live(c)) continue;
      const [x, y] = post(c, r);
      g.fillStyle = "#8a7a3c";
      g.fillRect(x - s * 0.55, y - s * 0.55, s * 1.1, s * 1.1);
      g.fillStyle = "#e3c96e";
      g.fillRect(x - s * 0.3, y - s * 0.3, s * 0.6, s * 0.6);
    }
  }
  // the mat: most wires one colour, a few of others, each a dog-leg between two posts
  const colours = ["#2d55b8", "#2d55b8", "#2d55b8", "#3a66cc", "#d9c21f", "#d8d8d0", "#b3261a", "#2d55b8", "#e07a10"];
  g.lineCap = "round";
  for (let i = 0; i < 2600; i++) {
    let c0 = Math.floor(rnd() * cols);
    let c1 = Math.min(cols - 1, Math.max(0, c0 + Math.round((rnd() - 0.5) * cols * (rnd() < 0.2 ? 1.2 : 0.3))));
    if (!live(c0)) c0 = Math.max(0, c0 - 2);
    if (!live(c1)) c1 = Math.max(0, c1 - 2);
    const r0 = Math.floor(rnd() * rows);
    const r1 = Math.min(rows - 1, Math.max(0, r0 + Math.round((rnd() - 0.5) * rows * 0.5)));
    const [x0, y0] = post(c0, r0);
    const [x1, y1] = post(c1, r1);
    const sag = (rnd() - 0.5) * pitch * 2;
    g.strokeStyle = colours[Math.floor(rnd() * colours.length)];
    g.globalAlpha = 0.75 + rnd() * 0.25;
    g.lineWidth = Math.max(1, s * 0.34);
    g.beginPath();
    g.moveTo(x0, y0);
    g.quadraticCurveTo((x0 + x1) / 2 + sag, (y0 + y1) / 2 - sag, x1, y1);
    g.stroke();
    b.strokeStyle = `rgba(255,255,255,${0.25 + rnd() * 0.3})`;
    b.lineWidth = Math.max(1, s * 0.5);
    b.beginPath();
    b.moveTo(x0, y0);
    b.quadraticCurveTo((x0 + x1) / 2 + sag, (y0 + y1) / 2 - sag, x1, y1);
    b.stroke();
  }
  g.globalAlpha = 1;
  return { map: texture(cc, true, anisotropy), bump: texture(bc, false, anisotropy) };
}

/** A flat ribbon cable: grey, ribbed along its length, one edge marked red.
 *  The length runs along U. */
export function paintRibbon(): THREE.CanvasTexture {
  const [c, g] = canvas(8, 64);
  for (let y = 0; y < 64; y++) {
    const ridge = y % 2 === 0 ? 150 : 122;
    g.fillStyle = y < 3 ? "#a3271c" : `rgb(${ridge},${ridge + 3},${ridge + 6})`;
    g.fillRect(0, y, 8, 1);
  }
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

/** A row of lit characters, for the code search unit: `cells` 5 by 7 dot
 *  characters side by side. `dots(cell)` gives a character's rows, "#" lit. */
export function paintCharacters(
  target: HTMLCanvasElement, cells: number, dots: (cell: number) => readonly string[] | null,
): void {
  const g = target.getContext("2d");
  if (!g) return;
  const cw = target.width / cells;
  const ch = target.height;
  g.fillStyle = "#0b0605";
  g.fillRect(0, 0, target.width, ch);
  const d = Math.min(cw / 8.5, ch / 10);
  for (let cell = 0; cell < cells; cell++) {
    const rows = dots(cell);
    const x0 = cell * cw + (cw - 5 * d) / 2;
    const y0 = (ch - 7 * d) / 2;
    for (let r = 0; r < 7; r++) {
      for (let c = 0; c < 5; c++) {
        const on = rows ? rows[r][c] === "#" : false;
        g.fillStyle = on ? "#ff3a1c" : "#2a0d08";
        g.beginPath();
        g.arc(x0 + (c + 0.5) * d, y0 + (r + 0.5) * d, d * (on ? 0.42 : 0.3), 0, 7);
        g.fill();
      }
    }
  }
}
