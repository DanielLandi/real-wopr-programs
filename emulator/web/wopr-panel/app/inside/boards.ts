// The printed circuit boards, the hand-wired backplanes, the stickers and
// the other flat things inside the machine, painted on canvases when the page loads:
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
  /** What the silkscreen calls the board. */
  legend?: string;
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

// Type numbers as chips of the time carried them: generic numbers, no maker's mark.
const TYPES = ["10101", "10105", "10131", "10181", "74S00", "74S74", "74S151", "74S163", "74S181", "74S85", "2901", "2909", "4164", "82S129", "9401"];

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
      // two lines of marking: a type number and a date code (year and week, none after 1983)
      g.fillStyle = `rgba(215,215,205,${alpha})`;
      const size = (tall ? w : h) * 0.36;
      if (size >= 4.5) {
        const type = TYPES[Math.floor(rnd() * TYPES.length)];
        const date = `${79 + Math.floor(rnd() * 5)}${String(1 + Math.floor(rnd() * 26)).padStart(2, "0")}`;
        g.save();
        g.translate(x + w / 2, y + h / 2);
        if (tall) g.rotate(-Math.PI / 2);
        g.font = `${size.toFixed(1)}px ui-monospace, Menlo, monospace`;
        g.textAlign = "center";
        g.textBaseline = "middle";
        g.fillText(type, 0, -size * 0.55);
        g.fillText(date, 0, size * 0.55);
        g.restore();
        return;
      }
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
  // --- what makes it a board somebody built -------------------------------
  // silkscreen: a designator by each of the larger parts, and the board's own name
  g.fillStyle = "rgba(236,236,224,0.78)";
  g.textBaseline = "alphabetic";
  g.textAlign = "left";
  const small = Math.max(5, s * 1.9);
  g.font = `${small.toFixed(1)}px ui-monospace, Menlo, monospace`;
  let u = 0;
  for (const c of spec.chips) {
    if (c.k === "pad" || c.k === "sip" || c.k === "res" || Math.max(c.w, c.h) < 18) continue;
    u++;
    const letter = c.k === "can" ? "Y" : c.k === "xfmr" ? "T" : c.k === "relay" ? "K" : c.k === "cap" ? "C" : c.k === "hdr" ? "J" : c.k === "to220" ? "Q" : "U";
    g.fillText(`${letter}${u}`, X(c.x), Y(c.y + c.h) - s * 0.5);
    // the corner mark that says which way round the part goes
    g.fillRect(X(c.x) - s * 1.4, Y(c.y) - s * 0.2, s * 0.9, s * 0.9);
  }
  if (spec.legend) {
    const big = Math.max(7, s * 3.2);
    g.font = `bold ${big.toFixed(1)}px Helvetica, Arial, sans-serif`;
    const top = spec.h - (spec.plate ?? 0) - 4;
    g.fillText(`${spec.legend}  ASSY 1162-${String(spec.seed * 37 + 104).padStart(4, "0")}  REV ${"BCDE"[spec.seed % 4]}`, X((spec.plate ?? 0) + 6), Y(top) + big);
    // a paper label with the board's serial number, a little crooked
    const lw = 26 * s;
    const lh = 8 * s;
    g.save();
    g.translate(X(spec.w - (spec.plate ?? 0) - 36), Y(top) + lh * 0.2);
    g.rotate((rnd() - 0.5) * 0.06);
    g.fillStyle = "#e9e5d4";
    g.fillRect(0, 0, lw, lh);
    g.fillStyle = "#1a1a1a";
    g.font = `${(lh * 0.6).toFixed(1)}px ui-monospace, Menlo, monospace`;
    g.textBaseline = "middle";
    g.fillText(`S/N ${String(1000 + Math.floor(rnd() * 8000))}`, lh * 0.25, lh * 0.55);
    g.restore();
    b.fillStyle = "rgb(30,30,30)";
    b.fillRect(X(spec.w - (spec.plate ?? 0) - 36), Y(top) + lh * 0.2, lw, lh);
  }
  // rework: a few wires added by hand after the board was made, tacked down with a spot of glue
  const wires = 2 + Math.floor(rnd() * 3);
  for (let i = 0; i < wires; i++) {
    const x0 = (0.12 + rnd() * 0.76) * W;
    const y0 = (0.12 + rnd() * 0.7) * H;
    const x1 = Math.min(W * 0.94, Math.max(W * 0.06, x0 + (rnd() - 0.5) * W * 0.5));
    const y1 = Math.min(H * 0.86, Math.max(H * 0.08, y0 + (rnd() - 0.5) * H * 0.4));
    const mx = (x0 + x1) / 2 + (rnd() - 0.5) * s * 22;
    const my = (y0 + y1) / 2 + (rnd() - 0.5) * s * 22;
    for (const [ctx, colour, width] of [[b, "rgb(120,120,120)", s * 0.7], [g, ["#2f5fd0", "#d8d4c4", "#c9b21c", "#b8321f"][Math.floor(rnd() * 4)], Math.max(1.2, s * 0.42)]] as const) {
      ctx.strokeStyle = colour;
      ctx.lineWidth = width;
      ctx.lineCap = "round";
      ctx.beginPath();
      ctx.moveTo(x0, y0);
      ctx.quadraticCurveTo(mx, my, x1, y1);
      ctx.stroke();
    }
    g.fillStyle = "rgba(196,170,96,0.85)";
    for (const [px, py] of [[x0, y0], [x1, y1]]) {
      g.beginPath();
      g.arc(px, py, s * 0.8, 0, 7);
      g.fill();
    }
    g.fillStyle = "rgba(230,225,200,0.5)";
    g.beginPath();
    g.arc(mx * 0.5 + (x0 + x1) * 0.25, my * 0.5 + (y0 + y1) * 0.25, s * 1.3, 0, 7);
    g.fill();
  }
  // the fingers are scraped where they have gone into the connector, time after time
  for (const [x0, x1] of spec.fingers ?? []) {
    g.fillStyle = "rgba(70,52,20,0.28)";
    g.fillRect(X(x0), Y(4.2), X(x1) - X(x0), 4.2 * s);
    g.strokeStyle = "rgba(255,240,190,0.5)";
    g.lineWidth = 1;
    for (let x = x0; x < x1 - 1.6; x += 2.54) {
      if (rnd() < 0.45) continue;
      const fx = X(x) + s * (0.3 + rnd() * 1.1);
      g.beginPath();
      g.moveTo(fx, Y(0.4));
      g.lineTo(fx + (rnd() - 0.5) * s * 0.3, Y(2 + rnd() * 4));
      g.stroke();
    }
  }
  // dust and handling: a fine speckle, so the mask is not one printed colour
  for (let i = 0; i < 900; i++) {
    g.fillStyle = `rgba(${rnd() < 0.6 ? "255,255,245" : "0,0,0"},${(0.03 + rnd() * 0.06).toFixed(3)})`;
    g.fillRect(rnd() * W, rnd() * H, 1 + rnd() * 2, 1 + rnd() * 2);
  }
  return { map: texture(cc, true, anisotropy), bump: texture(bc, false, anisotropy) };
}

/** The main processor's backplane seen from its wiring side: a connector for
 *  each module, and between them a mat of twisted pairs laid by hand, each
 *  cut to length for the time its signal has to take. */
export function paintTwistedPairs(wMm: number, hMm: number, connectors: number, seed: number, anisotropy: number): Painted {
  const s = 1024 / Math.max(wMm, hMm);
  const W = Math.round(wMm * s);
  const H = Math.round(hMm * s);
  const [cc, g] = canvas(W, H);
  const [bc, b] = canvas(Math.round(W / 2), Math.round(H / 2));
  const rnd = seeded(seed);
  b.scale(0.5, 0.5);
  b.fillStyle = "#000";
  b.fillRect(0, 0, W, H);
  g.fillStyle = "#1c2a20";
  g.fillRect(0, 0, W, H);
  // the connectors: an ivory body, two rows of gold pins
  const pitch = W / (connectors + 1);
  const top = 14 * s;
  const bottom = H - 14 * s;
  const at = (c: number) => (c + 1) * pitch;
  for (let c = 0; c < connectors; c++) {
    const x = at(c);
    g.fillStyle = "#cfc6a4";
    g.fillRect(x - 3.2 * s, top, 6.4 * s, bottom - top);
    g.fillStyle = "rgba(0,0,0,0.25)";
    g.fillRect(x - 3.2 * s, top, 0.8 * s, bottom - top);
    b.fillStyle = "rgb(90,90,90)";
    b.fillRect(x - 3.2 * s, top, 6.4 * s, bottom - top);
    g.fillStyle = "#d9b95a";
    for (let y = top + 2 * s; y < bottom - s; y += 2.54 * s) {
      g.fillRect(x - 2 * s, y, 1.1 * s, 1.1 * s);
      g.fillRect(x + 0.9 * s, y, 1.1 * s, 1.1 * s);
    }
  }
  // the pairs: one wire pale, its mate a colour, twisted, so the colour comes
  // and goes along it. A pair is cut to a length, not to the distance, so
  // the spare hangs: short runs in shallow loops, long ones deep.
  const pale = ["#d8d4c4", "#cfd2d4", "#c2cad8", "#e3e0d2", "#b9bdc0"];
  const mates = ["#2a55c0", "#2a55c0", "#2a55c0", "#2a55c0", "#c8651b", "#2f8a3f", "#7a4a26", "#b02a1e"];
  g.lineCap = "butt";
  const width = Math.max(1.3, s * 1.0);
  for (let i = 0; i < 2300; i++) {
    const c0 = Math.floor(rnd() * connectors);
    const reach = rnd() < 0.22 ? connectors * 0.8 : 7;
    const c1 = Math.min(connectors - 1, Math.max(0, c0 + Math.round((rnd() - 0.5) * 2 * reach)));
    if (c1 === c0) continue;
    const x0 = at(c0) + (rnd() < 0.5 ? -1.5 : 1.5) * s;
    const x1 = at(c1) + (rnd() < 0.5 ? -1.5 : 1.5) * s;
    const y0 = top + rnd() * (bottom - top);
    const y1 = Math.min(bottom, Math.max(top, y0 + (rnd() - 0.5) * (bottom - top) * 0.5));
    const hang = 4 * s + Math.abs(x1 - x0) * (0.12 + rnd() * rnd() * 0.5);
    const mx = (x0 + x1) / 2 + (rnd() - 0.5) * 10 * s;
    const my = Math.min(H - 3 * s, Math.max(y0, y1) + hang);
    const path = (ctx: CanvasRenderingContext2D) => {
      ctx.beginPath();
      ctx.moveTo(x0, y0);
      ctx.quadraticCurveTo(mx, my, x1, y1);
      ctx.stroke();
    };
    g.setLineDash([]);
    g.strokeStyle = "rgba(0,0,0,0.3)";
    g.lineWidth = width + 1.2;
    path(g);
    g.strokeStyle = pale[Math.floor(rnd() * pale.length)];
    g.lineWidth = width;
    path(g);
    g.strokeStyle = mates[Math.floor(rnd() * mates.length)];
    g.setLineDash([width * 1.4, width * 1.6]);
    g.lineDashOffset = rnd() * 8;
    path(g);
    b.setLineDash([]);
    b.strokeStyle = `rgba(255,255,255,${(0.3 + rnd() * 0.35).toFixed(2)})`;
    b.lineWidth = width + 0.6;
    path(b);
  }
  g.setLineDash([]);
  return { map: texture(cc, true, anisotropy), bump: texture(bc, false, anisotropy) };
}

// ---------------------------------------------------------------------------
// The stickers, tags and stencilled numbers equipment collects in service.
// All of it is made up: no maker's name or mark, and no date after 1983.

/** Where each label is on the sheet: x, y, width, height in pixels. */
export const LABELS = {
  asset: [0, 0, 256, 96],
  inspected: [256, 0, 160, 96],
  calibrated: [416, 0, 224, 96],
  caution: [640, 0, 384, 96],
  sealed: [0, 96, 288, 128],
  encryptor: [288, 96, 288, 112],
  meter: [576, 96, 224, 176],
  serial: [800, 96, 224, 80],
  drive0: [0, 224, 256, 64],
  drive1: [256, 224, 256, 64],
  drive2: [0, 288, 256, 64],
  drive3: [256, 288, 256, 64],
  supply1: [800, 176, 224, 64],
  supply2: [800, 240, 224, 64],
  lines: [0, 352, 576, 40],
  rating: [0, 400, 288, 112],
  refrigerant: [288, 400, 256, 72],
  bay1: [576, 304, 112, 48],
  bay2: [688, 304, 112, 48],
  bay3: [576, 352, 112, 48],
  lift: [688, 352, 112, 48],
  w1: [576, 400, 104, 44],
  w2: [680, 400, 104, 44],
  w3: [784, 400, 104, 44],
  w4: [888, 400, 104, 44],
} as const;
export type Label = keyof typeof LABELS;
const SHEET = [1024, 512] as const;

/** A label's place on the sheet as texture coordinates: u0, v0, u1, v1. */
export function labelUv(name: Label): [number, number, number, number] {
  const [x, y, w, h] = LABELS[name];
  // a little inside its own rectangle, so a neighbour never shows along an edge
  const i = 4;
  return [(x + i) / SHEET[0], 1 - (y + h - i) / SHEET[1], (x + w - i) / SHEET[0], 1 - (y + i) / SHEET[1]];
}

export function paintLabels(anisotropy: number): THREE.CanvasTexture {
  const [c, g] = canvas(SHEET[0], SHEET[1]);
  const rnd = seeded(83);
  const sans = (px: number, bold = true) => `${bold ? "bold " : ""}${px}px Helvetica, Arial, sans-serif`;
  const mono = (px: number) => `${px}px ui-monospace, Menlo, monospace`;
  const at = (name: Label, draw: (w: number, h: number) => void) => {
    const [x, y, w, h] = LABELS[name];
    g.save();
    g.translate(x, y);
    g.beginPath();
    g.rect(0, 0, w, h);
    g.clip();
    g.textBaseline = "middle";
    g.textAlign = "left";
    draw(w, h);
    g.restore();
  };
  // a metal-foil property tag
  at("asset", (w, h) => {
    const foil = g.createLinearGradient(0, 0, w, h);
    foil.addColorStop(0, "#c9ccce");
    foil.addColorStop(0.5, "#eceeef");
    foil.addColorStop(1, "#b4b8ba");
    g.fillStyle = foil;
    g.fillRect(0, 0, w, h);
    g.strokeStyle = "#16181a";
    g.lineWidth = 4;
    g.strokeRect(5, 5, w - 10, h - 10);
    g.fillStyle = "#16181a";
    g.font = sans(19);
    g.fillText("PROPERTY U.S. GOVT", 16, 28);
    g.font = mono(30);
    g.fillText("NO. 073 144", 16, 64);
  });
  at("inspected", (w, h) => {
    g.fillStyle = "#dfe9d6";
    g.fillRect(0, 0, w, h);
    g.fillStyle = "#2d6a35";
    g.fillRect(0, 0, w, 26);
    g.fillStyle = "#f2f5ee";
    g.font = sans(17);
    g.fillText("INSPECTED", 10, 14);
    g.fillStyle = "#20242a";
    g.font = mono(20);
    g.fillText("14 MAR 83", 10, 48);
    g.fillText("QA 7   JRM", 10, 76);
  });
  at("calibrated", (w, h) => {
    g.fillStyle = "#ecebe2";
    g.fillRect(0, 0, w, h);
    g.fillStyle = "#a3261b";
    g.fillRect(0, 0, w, 26);
    g.fillStyle = "#f5f1ea";
    g.font = sans(17);
    g.fillText("CALIBRATED", 10, 14);
    g.fillStyle = "#20242a";
    g.font = mono(19);
    g.fillText("DATE 02 FEB 83", 10, 48);
    g.fillText("DUE  02 AUG 83", 10, 76);
  });
  at("caution", (w, h) => {
    g.fillStyle = "#d6a81c";
    g.fillRect(0, 0, w, h);
    g.fillStyle = "#151515";
    for (let x = -h; x < w; x += 44) {
      g.beginPath();
      g.moveTo(x, h);
      g.lineTo(x + 22, h);
      g.lineTo(x + 22 + 18, h - 18);
      g.lineTo(x + 18, h - 18);
      g.fill();
    }
    g.font = sans(26);
    g.fillText("CAUTION", 14, 24);
    g.font = sans(19);
    g.fillText("400 HZ  208 V  3 PHASE", 14, 56);
  });
  at("sealed", (w, h) => {
    g.fillStyle = "#e8e4d6";
    g.fillRect(0, 0, w, h);
    g.strokeStyle = "#a3261b";
    g.lineWidth = 5;
    g.strokeRect(6, 6, w - 12, h - 12);
    g.fillStyle = "#a3261b";
    g.font = sans(24);
    g.fillText("SEALED ASSEMBLY", 18, 32);
    g.fillStyle = "#20242a";
    g.font = sans(17, false);
    g.fillText("DO NOT OPEN OUTSIDE", 18, 62);
    g.fillText("A CLEAN ROOM", 18, 84);
    g.font = mono(18);
    g.fillText("SER 30418", 18, 110);
  });
  // an engraved plate: silver letters cut through black
  at("encryptor", (w, h) => {
    g.fillStyle = "#101214";
    g.fillRect(0, 0, w, h);
    g.strokeStyle = "#b9bcc0";
    g.lineWidth = 2;
    g.strokeRect(6, 6, w - 12, h - 12);
    g.fillStyle = "#c9ccd0";
    g.font = sans(22);
    g.fillText("LINK ENCRYPTOR", 18, 30);
    g.font = sans(15, false);
    g.fillText("CONTROLLED ITEM", 18, 58);
    g.font = mono(17);
    g.fillText("MOD 2   SER 0191", 18, 86);
  });
  at("meter", (w, h) => {
    g.fillStyle = "#eeeadb";
    g.fillRect(0, 0, w, h);
    g.strokeStyle = "#1b1b1b";
    g.fillStyle = "#1b1b1b";
    g.lineWidth = 2.5;
    const cx = w / 2;
    const cy = h * 1.02;
    const r = h * 0.78;
    g.beginPath();
    g.arc(cx, cy, r, Math.PI * 1.22, Math.PI * 1.78);
    g.stroke();
    for (let i = 0; i <= 10; i++) {
      const a = Math.PI * (1.22 + (0.56 * i) / 10);
      const long = i % 5 === 0;
      g.beginPath();
      g.moveTo(cx + Math.cos(a) * r, cy + Math.sin(a) * r);
      g.lineTo(cx + Math.cos(a) * (r - (long ? 18 : 10)), cy + Math.sin(a) * (r - (long ? 18 : 10)));
      g.stroke();
    }
    g.font = sans(15);
    g.textAlign = "center";
    g.fillText("0", cx - r * 0.62, h * 0.52);
    g.fillText("300", cx, h * 0.38);
    g.fillText("600", cx + r * 0.62, h * 0.52);
    g.fillText("D.C. AMPERES", cx, h * 0.84);
    // the needle, at a little over half scale
    g.strokeStyle = "#a3261b";
    g.lineWidth = 3;
    const a = Math.PI * 1.55;
    g.beginPath();
    g.moveTo(cx, cy);
    g.lineTo(cx + Math.cos(a) * (r - 6), cy + Math.sin(a) * (r - 6));
    g.stroke();
  });
  at("serial", (w, h) => {
    g.fillStyle = "#e9e5d4";
    g.fillRect(0, 0, w, h);
    g.fillStyle = "#20242a";
    g.font = mono(21);
    g.fillText("ASSY 1162-0407", 10, 24);
    g.fillText("SER  0042", 10, 56);
  });
  // stencilled straight onto the paint: letters only, nothing behind them
  const stencil = (name: Label, text: string, colour: string, px: number) =>
    at(name, (_w, h) => {
      g.fillStyle = colour;
      g.font = sans(px);
      g.fillText(text, 6, h / 2 + 2);
      // the bridges a stencil leaves, and paint that did not quite take
      g.globalCompositeOperation = "destination-out";
      for (let i = 0; i < 26; i++) {
        g.fillStyle = `rgba(0,0,0,${(0.25 + rnd() * 0.5).toFixed(2)})`;
        g.fillRect(rnd() * 250, rnd() * h, 2 + rnd() * 9, 1 + rnd() * 3);
      }
      g.globalCompositeOperation = "source-over";
    });
  stencil("drive0", "DRIVE 0", "#e6e3d6", 44);
  stencil("drive1", "DRIVE 1", "#e6e3d6", 44);
  stencil("drive2", "DRIVE 2", "#e6e3d6", 44);
  stencil("drive3", "DRIVE 3", "#e6e3d6", 44);
  stencil("supply1", "PS 1", "#e6e3d6", 46);
  stencil("supply2", "PS 2", "#e6e3d6", 46);
  at("lines", (w, h) => {
    g.fillStyle = "#e6e3d6";
    g.fillRect(0, 0, w, h);
    g.fillStyle = "#20242a";
    g.font = mono(22);
    g.textAlign = "center";
    for (let i = 0; i < 12; i++) g.fillText(String(i + 1), (i + 0.5) * (w / 12), h / 2 + 1);
  });
  // a maker's plate with no maker on it: stamped aluminium
  at("rating", (w, h) => {
    const foil = g.createLinearGradient(0, 0, w, h);
    foil.addColorStop(0, "#b9bdbf");
    foil.addColorStop(0.6, "#dfe1e2");
    foil.addColorStop(1, "#a9adb0");
    g.fillStyle = foil;
    g.fillRect(0, 0, w, h);
    g.fillStyle = "#17191b";
    g.fillRect(0, 0, w, 30);
    g.fillStyle = "#dfe1e2";
    g.font = sans(17);
    g.fillText("CENTRIFUGAL BLOWER", 12, 16);
    g.fillStyle = "#17191b";
    g.font = mono(17);
    g.fillText("115 V  400 HZ  3 PH", 12, 48);
    g.fillText("0.9 A   3600 RPM", 12, 70);
    g.fillText("SER 22-0871   1981", 12, 92);
    for (const [x, y] of [[w - 12, 12], [w - 12, h - 12], [10, h - 10]]) {
      g.beginPath();
      g.arc(x, y, 4, 0, 7);
      g.fill();
    }
  });
  // a tie-on tag on the refrigerant valves
  at("refrigerant", (w, h) => {
    g.fillStyle = "#d9cfa6";
    g.fillRect(0, 0, w, h);
    g.strokeStyle = "#20242a";
    g.lineWidth = 3;
    g.strokeRect(5, 5, w - 10, h - 10);
    g.fillStyle = "#20242a";
    g.font = sans(20);
    g.fillText("REFRIGERANT R-12", 14, 24);
    g.font = mono(17);
    g.fillText("CHARGED 09 NOV 82", 14, 50);
  });
  stencil("bay1", "BAY 1", "#d9d6c8", 34);
  stencil("bay2", "BAY 2", "#d9d6c8", 34);
  stencil("bay3", "BAY 3", "#d9d6c8", 34);
  stencil("lift", "LIFT", "#c9a21c", 36);
  // cable markers: a number on a white flag
  for (const [name, text] of [["w1", "W101"], ["w2", "W102"], ["w3", "W214"], ["w4", "W215"]] as const) {
    at(name, (w, h) => {
      g.fillStyle = "#e9e6d8";
      g.fillRect(0, 0, w, h);
      g.fillStyle = "#17191b";
      g.font = mono(28);
      g.textAlign = "center";
      g.fillText(text, w / 2, h / 2 + 1);
    });
  }
  // a thumb, a cloth, a corner that has started to lift: nothing stays as printed
  g.globalCompositeOperation = "source-atop";
  for (let i = 0; i < 260; i++) {
    g.fillStyle = `rgba(${rnd() < 0.5 ? "40,34,24" : "255,250,235"},${(0.02 + rnd() * 0.07).toFixed(3)})`;
    g.beginPath();
    g.ellipse(rnd() * SHEET[0], rnd() * SHEET[1], 4 + rnd() * 40, 2 + rnd() * 10, rnd() * 3, 0, 7);
    g.fill();
  }
  g.globalCompositeOperation = "source-over";
  return texture(c, true, anisotropy);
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
