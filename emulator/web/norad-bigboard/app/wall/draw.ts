// Draws one wall screen onto a 2D canvas, in the film's style: outline-only
// maps on black, a colour per power, pale lettering in the stroke font,
// white dashed tracks, filled pale blooms. Sizes are fractions of the
// screen's width, so the same code draws a 220-pixel screen on the wall and
// the same screen enlarged.
//
// The film's wall was 16 mm film of HP vector displays, shot through colour
// filters and rear-projected. What is approximated here: the glow is a
// canvas shadow, not film halation; the lower-row text screens were raster
// video and are drawn in the same stroke font, recoloured.

import {
  geoAzimuthalEquidistant,
  geoInterpolate,
  geoMercator,
  geoPath,
  type GeoProjection,
} from "d3-geo";
import mapdata from "./mapdata.json";
import {
  AIR_BASES,
  MISSILE_FIELDS,
  NAVAL_BASES,
  NORAD,
  SECTOR_LINES,
  SECTOR_NUMBERS,
  SOVIET_CITIES,
  SOVIET_LAUNCH_SITES,
  SOVIET_REGIONS,
  US_CITIES,
  WEST_COAST_SITES,
  WORLD_DOTS,
  type LonLat,
} from "./places.ts";
import { bits, type Bloom, type MapId, type Mark, type Prog, type TextBlock, type Track } from "./show.ts";
import { textPath, textWidth } from "./strokefont.ts";

type Ctx = CanvasRenderingContext2D;
type Lines = number[][][];
const DATA = mapdata as unknown as {
  world: { other: Lines; us: Lines; su: Lines };
  eurasia: { other: Lines; su: Lines };
  na: { other: Lines; alaska: Lines };
  usa: { nation: Lines; states: Lines };
  scatter: LonLat[];
};

// Colours, from the reference frames. The transfers disagree (teal-green
// land on DVD, yellow-green in the 4K scan, a violet cast on every white in
// the HDR grabs); these follow the neutral HD trailer.
export const INK = {
  screen: "#03050b",
  navy: "#03032c",
  us: "#38bdf0",
  su: "#f4543c",
  land: "#3fd47e",
  graticule: "#2c63c8",
  label: "#cfe2ff",
  caption: "#d6d2c4",
  captionCool: "#cdd8f8",
  track: "#b9f7ff",
  trackHalo: "#22c8ff",
  arc: "#eceeff",
  arcHalo: "#6d84ff",
  dot: "#d5e3ff",
  city: "#f3d768",
  bloom: "#eef1ff",
  bloomHalo: "#7f90ff",
  green: "#63e6a4",
  orange: "#ff7a42",
  blue: "#9fc4ff",
  board: "#cbd8ff",
  led: "#ff7d1e",
} as const;

// ------------------------------------------------------------ projections

const merc = (lat: number) => Math.log(Math.tan(Math.PI / 4 + (lat * Math.PI) / 360));

/** A Mercator view of a lon/lat box. The film's maps are all cylindrical
 *  (straight parallels, Greenland enormous) except the polar one. */
function boxed(
  w: number,
  h: number,
  [west, south, east, north]: [number, number, number, number],
  fit: "contain" | "cover",
  ay = 0.5,
): GeoProjection {
  const centre = (west + east) / 2;
  const spanX = ((east - west) * Math.PI) / 180;
  const spanY = merc(north) - merc(south);
  const k = fit === "contain" ? Math.min(w / spanX, h / spanY) : Math.max(w / spanX, h / spanY);
  const midY = (merc(north) + merc(south)) / 2;
  const slack = h - k * spanY;
  return geoMercator()
    .rotate([-centre, 0])
    .scale(k)
    .translate([w / 2, h / 2 + k * midY + (ay - 0.5) * slack])
    .precision(0.3);
}

export function projectionFor(map: MapId, w: number, h: number): GeoProjection {
  switch (map) {
    case "world": {
      // Centred near 11 E so the cut falls in the Bering Strait, cropped
      // from about 84 N; the bottom is left for the status lines.
      const k = (w * 0.985) / (2 * Math.PI);
      return geoMercator()
        .rotate([-11, 0])
        .scale(k)
        .translate([w / 2, h * 0.035 + k * merc(84)])
        .precision(0.3);
    }
    case "polar":
      return geoAzimuthalEquidistant()
        .rotate([8, -90])
        .scale(w * 0.46)
        .translate([w * 0.46, h * 0.5])
        .clipAngle(88)
        .precision(0.3);
    case "usa":
      return boxed(w, h, [-128.5, 23.5, -64.5, 51], "contain", 0.62);
    case "ussr":
      return boxed(w, h, [2, 13, 190, 81], "contain", 0.5);
    case "westcoast":
      return boxed(w, h, [-127, 32, -112.5, 42.4], "cover");
    case "northwest":
      return boxed(w, h, [-128.5, 45.3, -116.5, 50.3], "cover");
    case "asia":
      return boxed(w, h, [50, 27, 128, 61], "cover");
    case "neusa":
      return boxed(w, h, [-89, 35.5, -66, 47.5], "cover");
    case "europe":
      return boxed(w, h, [10, 35, 80, 68], "cover");
  }
}

/** Points every degree or so along a straight lon/lat line, so a projection
 *  draws it straight on a cylindrical map and curved on the polar one. */
function densify(line: number[][]): number[][] {
  const out = [line[0]];
  for (let i = 1; i < line.length; i++) {
    const [ax, ay] = line[i - 1];
    const [bx, by] = line[i];
    const steps = Math.ceil(Math.max(Math.abs(bx - ax), Math.abs(by - ay)));
    for (let n = 1; n <= steps; n++) out.push([ax + ((bx - ax) * n) / steps, ay + ((by - ay) * n) / steps]);
  }
  return out;
}
const SECTORS: Lines = SECTOR_LINES.map(densify);

// ------------------------------------------------------------- pen styles

/** A stroke with a phosphor halo and a hot core. For things drawn once. */
function glow(ctx: Ctx, color: string, lw: number, build: () => void, halo = 1): void {
  ctx.save();
  ctx.lineJoin = "round";
  ctx.lineCap = "round";
  ctx.strokeStyle = color;
  ctx.lineWidth = lw;
  ctx.shadowColor = color;
  ctx.shadowBlur = lw * 3.2 * halo;
  ctx.beginPath();
  build();
  ctx.stroke();
  ctx.shadowBlur = 0;
  ctx.globalAlpha = 0.45;
  ctx.strokeStyle = "#ffffff";
  ctx.lineWidth = Math.max(0.5, lw * 0.34);
  ctx.stroke();
  ctx.restore();
}

/** Dashed tracks: one stroke for every track on the screen, so its halo is
 *  one blur however many there are. */
function tracer(ctx: Ctx, color: string, haloColor: string, lw: number, build: () => void): void {
  ctx.save();
  ctx.lineJoin = "round";
  ctx.lineCap = "butt";
  ctx.strokeStyle = color;
  ctx.lineWidth = lw;
  ctx.shadowColor = haloColor;
  ctx.shadowBlur = lw * 3.5;
  ctx.beginPath();
  build();
  ctx.stroke();
  ctx.restore();
}

/** Add a path under a horizontal squeeze. The transform is undone before the
 *  caller strokes, so the pen stays round: only the letterforms narrow. */
function squeezed(ctx: Ctx, x: number, xScale: number, build: () => void): void {
  ctx.save();
  ctx.translate(x, 0);
  ctx.scale(xScale, 1);
  build();
  ctx.restore();
}

/** Tracking that sets `text` to `width` at `capH`, within sane limits. */
function fitTracking(text: string, capH: number, width: number, xScale: number): number {
  const u = (capH / 6) * xScale;
  const chars = Math.max(2, text.length);
  const t = (width / u - 4) / ((chars - 1) * 5.6);
  return Math.max(0.78, Math.min(1.25, t));
}

// ---------------------------------------------------------------- symbols

function dotsPath(ctx: Ctx, proj: GeoProjection, places: LonLat[], r: number): void {
  for (const at of places) {
    const p = proj(at);
    if (!p) continue;
    ctx.moveTo(p[0] + r, p[1]);
    ctx.arc(p[0], p[1], r, 0, Math.PI * 2);
  }
}

function fillDots(ctx: Ctx, proj: GeoProjection, places: LonLat[], r: number, color: string): void {
  ctx.save();
  ctx.fillStyle = color;
  ctx.shadowColor = color;
  ctx.shadowBlur = r * 2.5;
  ctx.beginPath();
  dotsPath(ctx, proj, places, r);
  ctx.fill();
  ctx.restore();
}

function polygon(ctx: Ctx, x: number, y: number, r: number, sides: number, turn = -Math.PI / 2): void {
  for (let i = 0; i <= sides; i++) {
    const a = turn + (i * 2 * Math.PI) / sides;
    const px = x + r * Math.cos(a);
    const py = y + r * Math.sin(a);
    if (i === 0) ctx.moveTo(px, py);
    else ctx.lineTo(px, py);
  }
}

function star(ctx: Ctx, x: number, y: number, r: number): void {
  for (let i = 0; i <= 5; i++) {
    const a = -Math.PI / 2 + (i * 4 * Math.PI) / 5;
    const px = x + r * Math.cos(a);
    const py = y + r * Math.sin(a);
    if (i === 0) ctx.moveTo(px, py);
    else ctx.lineTo(px, py);
  }
}

/** The film's submarine: a long hull with a conning-tower bump. */
function subGlyph(ctx: Ctx, x: number, y: number, s: number): void {
  ctx.moveTo(x - s, y);
  ctx.lineTo(x - s * 0.7, y - s * 0.24);
  ctx.lineTo(x - s * 0.15, y - s * 0.24);
  ctx.lineTo(x - s * 0.15, y - s * 0.52);
  ctx.lineTo(x + s * 0.2, y - s * 0.52);
  ctx.lineTo(x + s * 0.2, y - s * 0.24);
  ctx.lineTo(x + s * 0.75, y - s * 0.24);
  ctx.lineTo(x + s, y);
  ctx.lineTo(x + s * 0.75, y + s * 0.22);
  ctx.lineTo(x - s * 0.7, y + s * 0.22);
  ctx.closePath();
}

// ------------------------------------------------------- the static layer

function geoLines(ctx: Ctx, proj: GeoProjection, lines: Lines): void {
  geoPath(proj, ctx)({ type: "MultiLineString", coordinates: lines });
}

function drawBase(ctx: Ctx, map: MapId, w: number, h: number): void {
  const proj = projectionFor(map, w, h).clipExtent([
    [-w * 0.2, -h * 0.2],
    [w * 1.2, h * 1.2],
  ]);
  const lw = Math.max(1, w * 0.0036);
  const line = (color: string, lines: Lines, weight = 1) =>
    glow(ctx, color, lw * weight, () => geoLines(ctx, proj, lines));
  const number = (name: string, at: LonLat, color: string, capH: number) => {
    const p = proj(at);
    if (!p) return;
    const tw = textWidth(name, capH);
    glow(ctx, color, lw * 0.9, () => textPath(ctx, name, p[0] - tw / 2, p[1] - capH / 2, capH));
  };

  if (map === "world" || map === "polar") {
    if (map === "polar") {
      // Meridians from the pole and circles of latitude, in dark blue.
      const pole = proj([0, 90]) as [number, number];
      glow(ctx, INK.graticule, lw * 0.8, () => {
        for (let lon = 0; lon < 360; lon += 30) {
          const from = proj([lon, 80]);
          const to = proj([lon, 4]);
          if (from && to) {
            ctx.moveTo(from[0], from[1]);
            ctx.lineTo(to[0], to[1]);
          }
        }
        for (let lon = 0; lon < 360; lon += 30) {
          const to = proj([lon, 80]);
          if (lon % 60 === 0 && to) {
            ctx.moveTo(pole[0], pole[1]);
            ctx.lineTo(to[0], to[1]);
          }
        }
        for (const lat of [80, 62, 44, 26]) {
          const edge = proj([0, lat]) as [number, number];
          const r = Math.hypot(edge[0] - pole[0], edge[1] - pole[1]);
          ctx.moveTo(pole[0] + r, pole[1]);
          ctx.arc(pole[0], pole[1], r, 0, Math.PI * 2);
        }
      });
    }
    line(INK.land, DATA.world.other);
    line(INK.su, DATA.world.su);
    line(INK.us, DATA.world.us);
    const r = Math.max(0.9, w * 0.0026);
    fillDots(
      ctx,
      proj,
      [...WORLD_DOTS, ...US_CITIES.map((c) => c.at), ...SOVIET_CITIES.map((c) => c.at), ...SOVIET_LAUNCH_SITES],
      r,
      INK.dot,
    );
    return;
  }

  if (map === "usa" || map === "westcoast" || map === "northwest" || map === "neusa") {
    const regional = map === "westcoast" || map === "northwest";
    line(INK.land, DATA.na.other);
    line(INK.us, DATA.na.alaska);
    if (regional) line(INK.us, DATA.usa.states, 0.55);
    line(INK.us, DATA.usa.nation);
    if (!regional) {
      // Sector boundaries: fine dotted lines, as on the film's US screen.
      ctx.save();
      ctx.setLineDash([lw * 1.2, lw * 1.6]);
      glow(ctx, INK.us, lw * 0.6, () => geoLines(ctx, proj, SECTORS));
      ctx.restore();
      for (const s of SECTOR_NUMBERS) number(s.name, s.at, INK.us, w * (map === "usa" ? 0.03 : 0.055));
    }
    const s = w * (map === "usa" ? 0.0075 : map === "northwest" ? 0.018 : 0.014);
    // Missile fields: clusters of short bars under a cap line.
    glow(ctx, INK.us, lw * 1.7, () => {
      for (const at of MISSILE_FIELDS) {
        const p = proj(at);
        if (!p) continue;
        for (let i = 0; i < 4; i++) {
          const x = p[0] + (i - 1.5) * s * 0.62;
          ctx.moveTo(x, p[1] - s);
          ctx.lineTo(x, p[1] + s);
        }
      }
    });
    glow(ctx, INK.us, lw * 0.75, () => {
      for (const at of AIR_BASES) {
        const p = proj(at);
        if (p) polygon(ctx, p[0], p[1], s * 1.15, 3);
      }
      for (const b of NAVAL_BASES) {
        const p = proj(b.at);
        if (p) polygon(ctx, p[0], p[1], s * (b.hex ? 1.15 : 0.9), b.hex ? 6 : 4, b.hex ? 0 : Math.PI / 4);
      }
      const n = proj(NORAD);
      if (n) star(ctx, n[0], n[1], s * 1.7);
    });
    const n = proj(NORAD);
    if (n) {
      const capH = w * (map === "usa" ? 0.014 : 0.026);
      glow(ctx, INK.us, lw * 0.7, () =>
        textPath(ctx, "NORAD", n[0] - textWidth("NORAD", capH) - s * 3, n[1] - capH / 2, capH),
      );
    }
    fillDots(ctx, proj, US_CITIES.map((c) => c.at), Math.max(0.9, s * 0.42), INK.city);
    if (regional) {
      // The regional screens mark every installation, as small pale boxes.
      glow(ctx, INK.label, lw * 0.6, () => {
        for (const at of WEST_COAST_SITES) {
          const p = proj(at);
          if (p) ctx.rect(p[0] - s * 0.45, p[1] - s * 0.45, s * 0.9, s * 0.9);
        }
      });
    }
    return;
  }

  // The Soviet screens.
  line(INK.land, DATA.eurasia.other);
  line(INK.su, DATA.eurasia.su);
  const r = Math.max(0.8, w * (map === "ussr" ? 0.0022 : 0.0042));
  const tint = (i: number) => bits(i, 5, 14) % 5;
  fillDots(ctx, proj, DATA.scatter.filter((_, i) => tint(i) < 2), r, INK.su);
  fillDots(ctx, proj, DATA.scatter.filter((_, i) => tint(i) >= 2 && tint(i) < 4), r, INK.dot);
  fillDots(ctx, proj, DATA.scatter.filter((_, i) => tint(i) === 4), r, INK.city);
  fillDots(ctx, proj, SOVIET_CITIES.map((c) => c.at), r * 1.1, INK.dot);
  // Rocket divisions: small red squares.
  const sq = w * (map === "ussr" ? 0.006 : 0.012);
  glow(ctx, INK.su, lw * 0.8, () => {
    for (const at of SOVIET_LAUNCH_SITES) {
      const p = proj(at);
      if (p) ctx.rect(p[0] - sq, p[1] - sq, sq * 2, sq * 2);
    }
  });
  for (const region of SOVIET_REGIONS) {
    number(region.name, region.at, INK.su, w * (map === "ussr" ? 0.026 : 0.05));
  }
}

const BASES = new Map<string, HTMLCanvasElement>();

/** The part of a map screen that never changes, drawn once per size. */
function baseLayer(map: MapId, w: number, h: number): HTMLCanvasElement {
  const key = `${map}|${w}|${h}`;
  let layer = BASES.get(key);
  if (!layer) {
    if (BASES.size > 48) BASES.clear();
    layer = document.createElement("canvas");
    layer.width = w;
    layer.height = h;
    drawBase(layer.getContext("2d") as Ctx, map, w, h);
    BASES.set(key, layer);
  }
  return layer;
}

// ----------------------------------------------------------------- tracks

/** Screen-space polylines for one salvo, drawn as far as it has flown. */
function trackLanes(proj: GeoProjection, map: MapId, w: number, t: Track, lw: number): number[][][] {
  const lanes: number[][][] = [];
  if (t.p <= 0) return lanes;
  const jitter = (bits(t.k, 3, 9) % 1000) / 1000;
  if (map === "world") {
    // The film draws the exchange as tall dashed arcs over the top of the
    // cylindrical map, not as great circles.
    const p0 = proj(t.a);
    const p1 = proj(t.b);
    if (!p0 || !p1) return lanes;
    const span = Math.hypot(p1[0] - p0[0], p1[1] - p0[1]);
    for (let lane = 0; lane < t.n; lane++) {
      // A salvo fans out: each of its arcs leaves a little apart and climbs
      // a little higher. Apex a fifth to four fifths of the span up.
      const shift = (lane - (t.n - 1) / 2) * lw * 5;
      const lift = span * (0.2 + 0.6 * jitter) * (1 + (lane - (t.n - 1) / 2) * 0.1);
      const cx = (p0[0] + p1[0]) / 2;
      const cy = (p0[1] + p1[1]) / 2 - lift * 2;
      const pts: number[][] = [];
      const steps = 44;
      for (let i = 0; i <= steps; i++) {
        const u = (i / steps) * t.p;
        const v = 1 - u;
        pts.push([
          v * v * (p0[0] + shift) + 2 * v * u * cx + u * u * (p1[0] + shift),
          v * v * p0[1] + 2 * v * u * cy + u * u * p1[1],
        ]);
      }
      lanes.push(pts);
    }
    return lanes;
  }
  // Everywhere else a track is its great circle, which is what brings the
  // bundles in over the pole and down across Canada.
  const along = geoInterpolate(t.a, t.b);
  const centre: number[][] = [];
  const steps = 56;
  for (let i = 0; i <= steps; i++) {
    const p = proj(along((i / steps) * t.p));
    if (!p || !Number.isFinite(p[0]) || !Number.isFinite(p[1])) continue;
    const prev = centre[centre.length - 1];
    // A Mercator screen wraps at its antimeridian: drop what is behind it.
    if (prev && Math.abs(p[0] - prev[0]) > w * 1.5) centre.length = 0;
    centre.push(p);
  }
  if (centre.length < 2) return lanes;
  const gap = lw * 2.3;
  for (let lane = 0; lane < t.n; lane++) {
    const off = (lane - (t.n - 1) / 2) * gap;
    lanes.push(
      centre.map((p, i) => {
        const a = centre[Math.max(0, i - 1)];
        const b = centre[Math.min(centre.length - 1, i + 1)];
        const len = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1;
        return [p[0] - ((b[1] - a[1]) / len) * off, p[1] + ((b[0] - a[0]) / len) * off];
      }),
    );
  }
  return lanes;
}

function drawTracks(ctx: Ctx, proj: GeoProjection, map: MapId, w: number, tracks: Track[]): void {
  if (tracks.length === 0) return;
  const arcs = map === "world";
  const lw = Math.max(1, w * (arcs ? 0.003 : 0.005));
  // Only the world screen carries the whole exchange. A regional screen
  // shows the bundles and a third of the single tracks, and the polar one
  // the big bundles alone, or they are all dashes.
  const shown = (t: Track) =>
    arcs || (map === "polar" ? t.n >= 3 : t.n > 1 || bits(t.k, 1, 2) % 3 === 0);
  ctx.save();
  ctx.setLineDash(arcs ? [lw * 6, lw * 2.6] : [lw * 3.8, lw * 1.6]);
  tracer(ctx, arcs ? INK.arc : INK.track, arcs ? INK.arcHalo : INK.trackHalo, lw, () => {
    for (const t of tracks) {
      if (!shown(t)) continue;
      for (const lane of trackLanes(proj, map, w, t, lw)) {
        ctx.moveTo(lane[0][0], lane[0][1]);
        for (let i = 1; i < lane.length; i++) ctx.lineTo(lane[i][0], lane[i][1]);
      }
    }
  });
  ctx.restore();
}

// ------------------------------------------------------------ map screens

function drawBlooms(ctx: Ctx, proj: GeoProjection, w: number, blooms: Bloom[]): void {
  if (blooms.length === 0) return;
  // A detonation is the same size on the ground everywhere, so it is small
  // on the world screen and fills a regional one.
  const full = Math.max(w * 0.021, Math.min(proj.scale() * 0.135, w * 0.095));
  ctx.save();
  ctx.fillStyle = INK.bloom;
  ctx.shadowColor = INK.bloomHalo;
  ctx.shadowBlur = full * 0.7;
  ctx.beginPath();
  for (const b of blooms) {
    const p = proj(b.at);
    if (!p) continue;
    const r = full * b.r;
    ctx.moveTo(p[0] + r, p[1]);
    ctx.arc(p[0], p[1], r, 0, Math.PI * 2);
  }
  ctx.fill();
  ctx.restore();
}

function drawMarks(ctx: Ctx, proj: GeoProjection, w: number, marks: Mark[]): void {
  const lw = Math.max(1, w * 0.0036);
  const s = w * 0.013;
  const of = (kinds: Mark["kind"][]) =>
    marks.filter((m) => kinds.includes(m.kind)).map((m) => proj(m.at)).filter((p) => p !== null);
  // Hulls are Soviet red unless a feed says the ship is one of ours.
  for (const ours of [false, true]) {
    const hulls = marks
      .filter((m) => ["sub", "ringsub", "ship"].includes(m.kind) && (m.tone === "us") === ours)
      .map((m) => proj(m.at))
      .filter((p) => p !== null);
    if (hulls.length === 0) continue;
    ctx.save();
    ctx.fillStyle = ours ? INK.us : INK.su;
    ctx.shadowColor = ctx.fillStyle;
    ctx.shadowBlur = lw * 3;
    ctx.beginPath();
    for (const p of hulls) subGlyph(ctx, p[0], p[1], s);
    ctx.fill();
    ctx.restore();
  }
  const rings = of(["ringsub", "ring"]);
  if (rings.length) {
    glow(ctx, "#f4f6ff", lw * 1.1, () => {
      for (const p of rings) {
        ctx.moveTo(p[0] + s * 1.9, p[1]);
        ctx.arc(p[0], p[1], s * 1.9, 0, Math.PI * 2);
      }
    });
  }
  const zones = of(["zone"]);
  if (zones.length) {
    glow(ctx, "#f4f6ff", lw * 1.2, () => {
      for (const p of zones) {
        ctx.moveTo(p[0] + w * 0.17 * Math.cos(-0.5), p[1] + w * 0.17 * Math.sin(-0.5));
        ctx.ellipse(p[0], p[1], w * 0.17, w * 0.1, -0.5, 0, Math.PI * 2);
      }
    });
  }
  const hexes = of(["hex"]);
  if (hexes.length) glow(ctx, INK.label, lw, () => hexes.forEach((p) => polygon(ctx, p[0], p[1], s * 1.2, 6, 0)));
  const planes = of(["plane"]);
  if (planes.length) glow(ctx, INK.label, lw, () => planes.forEach((p) => polygon(ctx, p[0], p[1], s * 0.9, 3)));
  const targets = of(["target"]);
  if (targets.length) {
    glow(ctx, INK.city, lw, () => {
      for (const p of targets) {
        ctx.moveTo(p[0] + s, p[1]);
        ctx.arc(p[0], p[1], s, 0, Math.PI * 2);
      }
    });
  }
  const labelled = marks.filter((m) => m.label);
  if (labelled.length) {
    const capH = w * 0.016;
    glow(ctx, INK.label, lw * 0.75, () => {
      for (const m of labelled) {
        const p = proj(m.at);
        if (p) textPath(ctx, m.label as string, p[0] + s * 1.4, p[1] - capH / 2, capH);
      }
    });
  }
}

function drawTextBlock(ctx: Ctx, proj: GeoProjection, w: number, h: number, block: TextBlock): void {
  const lw = Math.max(1, w * 0.0036);
  const longest = Math.max(...block.lines.map((l) => l.length), 1);
  const room = block.at === "bc" ? w * 0.6 : w * 0.92;
  const capH = Math.min(w * 0.0196, room / (longest * 0.94));
  const pitch = capH * 1.72;
  const height = (block.lines.length - 1) * pitch + capH;
  let x = w * 0.04;
  let y = h * 0.055;
  if (block.pin) {
    const p = proj(block.pin);
    if (!p) return;
    x = p[0] - textWidth(block.lines[0], capH) * 0.5;
    y = p[1] - height - capH * 2;
  } else if (block.at === "bl") y = h * 0.955 - height;
  else if (block.at === "bc") {
    x = w * 0.34;
    y = h * 0.95 - height;
  }
  glow(ctx, INK.label, lw * 0.78, () => {
    block.lines.forEach((text, i) => {
      const lx = block.at === "tr" ? w * 0.96 - textWidth(text, capH) : x;
      textPath(ctx, text, lx, y + i * pitch, capH);
    });
  });
}

function drawCaption(ctx: Ctx, w: number, h: number, text: string, at: "top" | "bottom"): void {
  const lw = Math.max(1, w * 0.0036);
  // Tall, narrow capitals: the film's captions are about a twentieth of the
  // screen high and are squeezed to fit.
  const capH = w * 0.052;
  const xScale = 0.86;
  const target = Math.min(w * 0.82, text.length * capH * 0.98);
  const tracking = fitTracking(text, capH, target, xScale);
  const width = textWidth(text, capH * xScale, tracking);
  const x = (w - width) / 2;
  const y = at === "top" ? h * 0.07 : h * 0.955 - capH;
  glow(ctx, at === "top" ? INK.captionCool : INK.caption, lw * 0.95, () =>
    squeezed(ctx, x, xScale, () => textPath(ctx, text, 0, y, capH, tracking)),
  );
}

function drawMap(ctx: Ctx, w: number, h: number, prog: Extract<Prog, { k: "map" }>): void {
  const proj = projectionFor(prog.map, w, h);
  if (prog.wash) {
    ctx.fillStyle = `rgba(52, 62, 205, ${0.55 * prog.wash})`;
    ctx.fillRect(0, 0, w, h);
  }
  ctx.drawImage(baseLayer(prog.map, w, h), 0, 0);
  if (prog.marks?.length) drawMarks(ctx, proj, w, prog.marks);
  if (prog.names?.length) {
    const lw = Math.max(1, w * 0.0036);
    const capH = w * (prog.map === "neusa" ? 0.026 : 0.02);
    const r = w * 0.011;
    glow(ctx, INK.city, lw * 0.9, () => {
      for (const n of prog.names ?? []) {
        const p = proj(n.at);
        if (!p) continue;
        ctx.moveTo(p[0] + r, p[1]);
        ctx.arc(p[0], p[1], r, 0, Math.PI * 2);
      }
    });
    glow(ctx, INK.label, lw * 0.8, () => {
      for (const n of prog.names ?? []) {
        const p = proj(n.at);
        if (!p) continue;
        const tw = textWidth(n.name, capH);
        const x = p[0] - tw - r * 1.6 < w * 0.03 ? p[0] + r * 1.8 : p[0] - tw - r * 1.6;
        textPath(ctx, n.name, x, p[1] + r * 0.9, capH);
      }
    });
  }
  drawTracks(ctx, proj, prog.map, w, prog.tracks ?? []);
  drawBlooms(ctx, proj, w, prog.blooms ?? []);
  for (const block of prog.text ?? []) drawTextBlock(ctx, proj, w, h, block);
  if (prog.caption) drawCaption(ctx, w, h, prog.caption.text, prog.caption.at);
}

// ---------------------------------------------------------- other screens

function drawText(ctx: Ctx, w: number, h: number, prog: Extract<Prog, { k: "text" }>): void {
  const lw = Math.max(1, w * 0.0036);
  const color = prog.tone === "green" ? INK.green : prog.tone === "orange" ? INK.orange : INK.blue;
  const longest = Math.max(...prog.lines.map((l) => l.length), 1);
  const capH = Math.min(h * (prog.small ? 0.024 : 0.036), (w * 0.84) / (longest * 0.94));
  const pitch = capH * (prog.small ? 2 : 1.62);
  let left = prog.chars;
  glow(ctx, color, lw * (prog.small ? 0.7 : 0.85), () => {
    prog.lines.forEach((text, i) => {
      if (left <= 0) return;
      textPath(ctx, text.slice(0, left), w * 0.07, h * 0.12 + i * pitch, capH);
      left -= text.length + 1;
    });
  });
}

function drawCode(ctx: Ctx, w: number, h: number, text: string): void {
  // Ten characters across 85% of the screen, thin and tall.
  const capH = Math.min(w * 0.11, h * 0.34);
  const xScale = 0.86;
  const tracking = fitTracking(text, capH, w * 0.85, xScale);
  const width = textWidth(text, capH * xScale, tracking);
  glow(ctx, "#eef6ff", Math.max(1, w * 0.0058), () =>
    squeezed(ctx, (w - width) / 2, xScale, () => textPath(ctx, text, 0, (h - capH) / 2, capH, tracking)),
  );
}

function drawBoard(ctx: Ctx, w: number, h: number, cells: string, hollow: boolean): void {
  ctx.fillStyle = "rgba(20, 30, 96, 0.5)";
  ctx.fillRect(0, 0, w, h);
  const size = h * 0.86;
  const cell = size / 3;
  const x0 = (w - size) / 2;
  const y0 = (h - size) / 2;
  const bar = Math.max(1.5, w * 0.012);
  glow(ctx, INK.board, bar, () => {
    for (const i of [1, 2]) {
      ctx.moveTo(x0 + i * cell, y0);
      ctx.lineTo(x0 + i * cell, y0 + size);
      ctx.moveTo(x0, y0 + i * cell);
      ctx.lineTo(x0 + size, y0 + i * cell);
    }
  });
  const marks = () => {
    for (let i = 0; i < 9; i++) {
      const cx = x0 + ((i % 3) + 0.5) * cell;
      const cy = y0 + (Math.floor(i / 3) + 0.5) * cell;
      const r = cell * 0.34;
      if (cells[i] === "X") {
        ctx.moveTo(cx - r, cy - r);
        ctx.lineTo(cx + r, cy + r);
        ctx.moveTo(cx + r, cy - r);
        ctx.lineTo(cx - r, cy + r);
      } else if (cells[i] === "O") {
        ctx.moveTo(cx + r, cy);
        ctx.arc(cx, cy, r, 0, Math.PI * 2);
      }
    }
  };
  if (!hollow) {
    glow(ctx, INK.board, bar * 0.9, marks);
    return;
  }
  // The finished board: fat marks with a dark centre line, the double-line
  // glyphs of the film's last frame.
  glow(ctx, INK.board, bar * 2.2, marks);
  ctx.save();
  ctx.lineCap = "butt";
  ctx.strokeStyle = "#0b1238";
  ctx.lineWidth = bar * 0.8;
  ctx.beginPath();
  marks();
  ctx.stroke();
  ctx.restore();
}

function drawTable(ctx: Ctx, w: number, h: number, rows: { name: string; winner: boolean }[]): void {
  const lw = Math.max(1, w * 0.0042);
  const capH = h * 0.058;
  const pitch = h * 0.112;
  const xScale = 0.7;
  const right = (text: string) => w * 0.93 - textWidth(text, capH * xScale);
  glow(ctx, "#dcdcff", lw, () => {
    const put = (text: string, x: number, y: number) =>
      squeezed(ctx, x, xScale, () => textPath(ctx, text, 0, y, capH));
    put("STRATEGY:", w * 0.08, h * 0.13);
    put("WINNER:", right("WINNER:"), h * 0.13);
    rows.forEach((row, i) => {
      const y = h * 0.13 + (i + 1) * pitch;
      put(row.name, w * 0.08, y);
      if (row.winner) put("NONE", right("NONE"), y);
    });
  });
}

function drawClosing(ctx: Ctx, w: number, h: number, lines: string[]): void {
  ctx.fillStyle = INK.navy;
  ctx.fillRect(0, 0, w, h);
  const capH = w * 0.043;
  const pitch = capH * 1.66;
  const xScale = 0.72;
  glow(ctx, "#e2edfb", Math.max(1, w * 0.0052), () =>
    squeezed(ctx, w * 0.07, xScale, () => {
      lines.forEach((text, i) => textPath(ctx, text, 0, h * 0.12 + i * pitch, capH));
    }),
  );
}

/** Draw one screen. `w` and `h` are the canvas's device pixels. */
export function drawScreen(ctx: Ctx, w: number, h: number, prog: Prog): void {
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.fillStyle = INK.screen;
  ctx.fillRect(0, 0, w, h);
  switch (prog.k) {
    case "off":
      return;
    case "map":
      return drawMap(ctx, w, h, prog);
    case "text":
      return drawText(ctx, w, h, prog);
    case "code":
      return drawCode(ctx, w, h, prog.text);
    case "ttt":
      return drawBoard(ctx, w, h, prog.cells, prog.hollow);
    case "table":
      return drawTable(ctx, w, h, prog.rows);
    case "closing":
      return drawClosing(ctx, w, h, prog.lines);
  }
}

// ------------------------------------------------- strip and DEFCON signs

const BAR = {
  red: "#ff4636",
  white: "#f3f1e8",
  yellow: "#f6d94c",
  blue: "#3f8cff",
  green: "#86e04e",
  orange: "#ff9a30",
} as const;
type BarColor = keyof typeof BAR;

const SEGMENTS: Record<string, string> = {
  "0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc",
  "5": "afgcd", "6": "afgecd", "7": "abc", "8": "abcdefg", "9": "abfgcd",
};

/** Orange seven-segment digits, x/y the top-left of the first digit. */
function sevenSegment(ctx: Ctx, text: string, x: number, y: number, hgt: number): void {
  const wd = hgt * 0.52;
  const t = hgt * 0.13;
  ctx.save();
  ctx.fillStyle = INK.led;
  ctx.shadowColor = INK.led;
  ctx.shadowBlur = hgt * 0.5;
  ctx.beginPath();
  [...text].forEach((ch, i) => {
    const ox = x + i * wd * 1.42;
    const on = SEGMENTS[ch] ?? "";
    const seg: Record<string, [number, number, number, number]> = {
      a: [ox + t, y, wd - 2 * t, t],
      g: [ox + t, y + hgt / 2 - t / 2, wd - 2 * t, t],
      d: [ox + t, y + hgt - t, wd - 2 * t, t],
      f: [ox, y + t, t, hgt / 2 - t * 1.5],
      b: [ox + wd - t, y + t, t, hgt / 2 - t * 1.5],
      e: [ox, y + hgt / 2 + t / 2, t, hgt / 2 - t * 1.5],
      c: [ox + wd - t, y + hgt / 2 + t / 2, t, hgt / 2 - t * 1.5],
    };
    for (const s of on) ctx.rect(...seg[s]);
  });
  ctx.fill();
  ctx.restore();
}

function bar(ctx: Ctx, color: BarColor, x: number, y: number, bw: number, bh: number): void {
  ctx.save();
  ctx.fillStyle = BAR[color];
  ctx.shadowColor = BAR[color];
  ctx.shadowBlur = bh * 1.4;
  ctx.fillRect(x, y, bw, bh);
  ctx.restore();
}

const TRIPLES: { x: number; names: string[]; bars: BarColor[] }[] = [
  { x: 0.07, names: ["SHEMYA", "CLEAR", "OTIS"], bars: ["red", "white", "green"] },
  { x: 0.128, names: ["BEALE", "ROBINS", "EGLIN"], bars: ["red", "blue", "green"] },
  { x: 0.186, names: ["ANADYR", "KOLA-PE", "MALAKO"], bars: ["white", "red", "orange"] },
  { x: 0.782, names: ["COLD LK", "BAR MTN", "MARGATE"], bars: ["yellow", "yellow", "blue"] },
  { x: 0.829, names: ["EDWARDS", "WH SNDS", "PILSBRY"], bars: ["red", "blue", "white"] },
];
const SITES: { x: number; name: string; value: string; bars: BarColor[] }[] = [
  { x: 0.292, name: "CLEAR", value: "381", bars: ["blue", "green"] },
  { x: 0.329, name: "THULE", value: "656", bars: ["blue", "red"] },
  { x: 0.366, name: "FYLING", value: "614", bars: ["yellow", "green"] },
  { x: 0.912, name: "WOODBRIDGE", value: "381", bars: ["red", "white"] },
  { x: 0.951, name: "ANKARA", value: "656", bars: ["yellow", "blue"] },
  { x: 0.986, name: "KUNSAN", value: "614", bars: ["green", "red"] },
];
const READOUTS: { x: number; name: string; digits: number }[] = [
  { x: 0.415, name: "COM STS", digits: 4 },
  { x: 0.47, name: "GRN STS", digits: 3 },
  { x: 0.525, name: "RPL STS", digits: 4 },
  { x: 0.58, name: "EDT STS", digits: 3 },
  { x: 0.635, name: "PAC STS", digits: 4 },
  { x: 0.69, name: "ADL STS", digits: 4 },
];

/** A readout's digits at `clock`: each changes every few seconds, faster as
 *  DEFCON falls. */
export function readout(index: number, digits: number, clock: number, defcon: number): string {
  const period = (2.6 + index * 0.7) * (0.4 + defcon * 0.12);
  const value = bits(index, Math.floor(clock / period), 311) % 10 ** digits;
  return String(value).padStart(digits, "0");
}

/** The black strip between the rows: tiny labels, short coloured bars and
 *  orange LED readouts. The names are the ones legible in the stills where
 *  there are any; the rest are in keeping. */
export function drawStrip(ctx: Ctx, w: number, h: number, clock: number, defcon: number): void {
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.clearRect(0, 0, w, h);
  const lw = Math.max(0.7, h * 0.02);
  const capH = h * 0.1;
  const tiny = capH * 0.78;
  const white = "#eef0f4";
  const bw = w * 0.017;
  const bh = h * 0.115;
  const label = (build: () => void) => glow(ctx, white, lw, build, 0.4);
  const centred = (text: string, x: number, y: number, size = capH) =>
    textPath(ctx, text, w * x - textWidth(text, size) / 2, h * y, size);
  label(() => {
    centred("SECTOR", 0.022, 0.36);
    centred("05", 0.022, 0.56);
    centred("TRACK BLOCK", 0.733, 0.3);
    centred("05", 0.733, 0.5);
    for (const edge of [0.268, 0.888]) {
      ["THREAT VALUE", "OPERATIONAL", "CAPABILITY", "E.C.M."].forEach((text, i) => {
        textPath(ctx, text, w * edge - textWidth(text, tiny), h * (0.25 + i * 0.17), tiny);
      });
    }
    for (const t of TRIPLES) {
      t.names.forEach((text, i) => {
        textPath(ctx, text, w * t.x - textWidth(text, tiny) - bw * 0.25, h * (0.265 + i * 0.2), tiny);
      });
    }
    for (const s of SITES) {
      centred(s.name, s.x, 0.14);
      centred(s.value, s.x, 0.32);
    }
    for (const r of READOUTS) centred(r.name, r.x, 0.2);
  });
  for (const t of TRIPLES) t.bars.forEach((color, i) => bar(ctx, color, w * t.x, h * (0.25 + i * 0.2), bw, bh));
  for (const s of SITES) {
    s.bars.forEach((color, i) => bar(ctx, color, w * s.x - bw * 0.55, h * (0.52 + i * 0.2), bw * 1.1, bh));
  }
  READOUTS.forEach((r, i) => {
    const text = readout(i, r.digits, clock, defcon);
    const hgt = h * 0.33;
    sevenSegment(ctx, text, w * r.x - (text.length * hgt * 0.52 * 1.42) / 2, h * 0.45, hgt);
  });
}

/** Lamp colour of each DEFCON level, from the film's indicator column and
 *  its full-frame numerals: 5 blue, 4 green, 3 yellow, 2 red, 1 white. */
export const DEFCON_COLOR: Record<number, string> = {
  5: "#2f6bff",
  4: "#3fd16a",
  3: "#f2d23c",
  2: "#ff3d6e",
  1: "#f4f8ff",
};

/** One end of the wall: the lit DEFCON sign and its numeral box, and on the
 *  left the orange dot-matrix panels below it. */
export function drawSide(
  ctx: Ctx,
  w: number,
  h: number,
  side: "left" | "right",
  defcon: number,
  clock: number,
): void {
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.clearRect(0, 0, w, h);
  const lw = Math.max(1, w * 0.016);
  // The sign: white letters on a blue-lit box.
  const sw = w * 0.5;
  const sh = sw * 0.3;
  const sx = side === "left" ? w * 0.4 : w * 0.3;
  const sy = h * 0.1;
  ctx.save();
  ctx.fillStyle = "#16307e";
  ctx.shadowColor = "#3f74ff";
  ctx.shadowBlur = sh * 0.8;
  ctx.fillRect(sx, sy, sw, sh);
  ctx.restore();
  const capH = sh * 0.48;
  const tracking = fitTracking("DEFCON", capH, sw * 0.8, 1);
  glow(ctx, "#f6f9ff", lw * 1.25, () =>
    textPath(ctx, "DEFCON", sx + (sw - textWidth("DEFCON", capH, tracking)) / 2, sy + (sh - capH) / 2, capH, tracking),
  );
  // The numeral box, below and to the left, lit in the level's colour.
  const nb = sw * 0.36;
  const nx = sx - nb * 1.05;
  const ny = sy + sh * 0.8;
  const color = DEFCON_COLOR[defcon] ?? DEFCON_COLOR[5];
  ctx.save();
  ctx.fillStyle = color;
  ctx.globalAlpha = defcon === 1 ? 0.3 : 0.55;
  ctx.shadowColor = color;
  ctx.shadowBlur = nb * 0.9;
  ctx.fillRect(nx, ny, nb, nb);
  ctx.restore();
  glow(ctx, color, lw, () => ctx.rect(nx, ny, nb, nb));
  const numH = nb * 0.56;
  glow(ctx, "#ffffff", lw * 1.5, () =>
    textPath(ctx, String(defcon), nx + (nb - textWidth("0", numH)) / 2, ny + (nb - numH) / 2, numH),
  );
  if (side !== "left") return;
  // Dot-matrix panels: three white labels beside three rows of orange figures.
  const panels = [
    ["INTERLEAVE", "VELCODE", "ALTERNATE"],
    ["COM RELAY", "GNDREF", "NET CHECK"],
  ];
  const lab = w * 0.034;
  const rowH = lab * 2.2;
  panels.forEach((labels, pi) => {
    const top = h * (0.5 + pi * 0.17);
    labels.forEach((text, i) => {
      glow(ctx, "#eef0f4", lw * 0.55, () =>
        textPath(ctx, text, w * 0.4 - textWidth(text, lab), top + i * rowH, lab), 0.4);
      const digits = String(bits(pi * 3 + i, Math.floor(clock / (3 + i + pi)), 97) % 10 ** 8).padStart(8, "0");
      const figures = `${digits.slice(0, 2)}/${digits.slice(2, 5)}/${digits.slice(5)}`;
      glow(ctx, INK.led, lw * 0.6, () => textPath(ctx, figures, w * 0.46, top + i * rowH, lab), 1.4);
    });
  });
}

// ---------------------------------------------------------------- the room

function roundRect(ctx: Ctx, x: number, y: number, w: number, h: number, r: number): void {
  ctx.moveTo(x + r, y);
  ctx.arcTo(x + w, y, x + w, y + h, r);
  ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r);
  ctx.arcTo(x, y, x + w, y, r);
}

/** How far in front of the wall the room is drawn, in design units. */
export const ROOM_DEPTH = 520;

/** The floor in front of the wall: rows of consoles seen from behind the
 *  operators, dark shapes with small green CRTs and amber lamp panels, lit
 *  only by the wall. Set dressing, drawn once; `u` is one wall design unit
 *  in device pixels, so the room keeps the wall's scale. This is what the
 *  wall shows when it has no photograph of the room (drawRoomPlate). */
export function drawRoom(ctx: Ctx, w: number, h: number, u: number): void {
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.clearRect(0, 0, w, h);
  // The wall's light on a polished floor.
  const spill = ctx.createLinearGradient(0, 0, 0, 200 * u);
  spill.addColorStop(0, "rgba(70, 96, 230, 0.22)");
  spill.addColorStop(1, "rgba(70, 96, 230, 0)");
  ctx.fillStyle = spill;
  ctx.fillRect(0, 0, w, 200 * u);

  let y = 30 * u;
  for (let row = 0; y < Math.min(h, ROOM_DEPTH * u); row++) {
    const s = u * (0.6 + row * 0.22);
    const unit = 172 * s;
    const aisle = 20 * s;
    const count = Math.ceil(w / (unit + aisle)) + 1;
    const offset = -((row * 61) % 100) * s;
    // Rows nearer the viewer are farther from the wall, and darker.
    const lit = Math.max(0, 1 - y / (ROOM_DEPTH * u));
    for (let i = 0; i < count; i++) {
      // Aisles: now and then a console is missing from the row.
      if (bits(row, i, 51) % 6 === 0) continue;
      const x = offset + i * (unit + aisle);
      const hgt = 44 * s;
      // The cabinet: a sloped panel over a desk, the wall catching its edges.
      ctx.fillStyle = "#06080e";
      ctx.fillRect(x, y, unit, hgt + 70 * s);
      ctx.fillStyle = "#0e121d";
      ctx.fillRect(x, y, unit, hgt);
      ctx.fillStyle = `rgba(150, 172, 255, ${0.1 + 0.3 * lit})`;
      ctx.fillRect(x, y, unit, Math.max(1, 1.3 * s));
      ctx.fillStyle = `rgba(96, 116, 200, ${0.05 + 0.16 * lit})`;
      ctx.fillRect(x, y + hgt, unit, 7 * s);
      // Two CRTs and a lamp panel, in an order that varies.
      const lamps = bits(row, i, 52) % 3;
      for (let slot = 0; slot < 3; slot++) {
        const sx = x + unit * (0.06 + slot * 0.31);
        const sw = unit * 0.26;
        const sy = y + 9 * s;
        const sh = hgt - 17 * s;
        if (slot === lamps) {
          for (let c = 0; c < 7; c++) {
            for (let r = 0; r < 4; r++) {
              const roll = bits(row * 40 + i, c * 4 + r, 53) % 10;
              if (roll < 4) continue;
              ctx.fillStyle = roll < 8 ? "#f5a742" : roll < 9 ? "#fff1d0" : "#ff5a40";
              ctx.globalAlpha = 0.75;
              ctx.beginPath();
              ctx.arc(sx + ((c + 0.5) * sw) / 7, sy + ((r + 0.5) * sh) / 4, sw / 26, 0, Math.PI * 2);
              ctx.fill();
            }
          }
          ctx.globalAlpha = 1;
          continue;
        }
        ctx.save();
        ctx.fillStyle = "#0b3524";
        ctx.shadowColor = "#2fd884";
        ctx.shadowBlur = 8 * s;
        ctx.beginPath();
        roundRect(ctx, sx, sy, sw, sh, sh * 0.16);
        ctx.fill();
        ctx.restore();
        ctx.fillStyle = "#6fe9a9";
        ctx.globalAlpha = 0.7;
        const lines = 2 + (bits(row, i * 3 + slot, 54) % 4);
        for (let n = 0; n < lines; n++) {
          const part = 0.3 + (bits(row * 9 + i, slot * 7 + n, 55) % 60) / 100;
          ctx.fillRect(sx + sw * 0.12, sy + sh * (0.16 + n * 0.15), sw * part * 0.8, Math.max(1, sh * 0.055));
        }
        ctx.globalAlpha = 1;
      }
      // Some seats are taken: a head and shoulders against the console,
      // with the wall's light along the top of them.
      if (bits(row, i, 56) % 5 < 2) {
        const px = x + unit * (0.3 + (bits(row, i, 57) % 40) / 100);
        const py = y + hgt + 4 * s;
        const head = 9.5 * s;
        ctx.fillStyle = "#020308";
        ctx.beginPath();
        ctx.arc(px, py, head, 0, Math.PI * 2);
        ctx.moveTo(px - head * 2.5, py + head * 4.2);
        ctx.quadraticCurveTo(px - head * 2.4, py + head * 1.1, px, py + head * 0.9);
        ctx.quadraticCurveTo(px + head * 2.4, py + head * 1.1, px + head * 2.5, py + head * 4.2);
        ctx.fill();
        ctx.strokeStyle = `rgba(160, 180, 255, ${0.12 + 0.3 * lit})`;
        ctx.lineWidth = Math.max(1, s);
        ctx.beginPath();
        ctx.arc(px, py, head, Math.PI * 1.15, Math.PI * 1.85);
        ctx.stroke();
      }
    }
    y += (54 + row * 20) * u;
  }
  // Away from the wall the room falls into the dark.
  const dark = ctx.createLinearGradient(0, 0, 0, ROOM_DEPTH * u);
  dark.addColorStop(0, "rgba(1, 2, 5, 0.1)");
  dark.addColorStop(0.55, "rgba(1, 2, 5, 0.35)");
  dark.addColorStop(1, "rgba(1, 2, 5, 1)");
  ctx.fillStyle = dark;
  ctx.fillRect(0, 0, w, h);
}

/** The room as a photograph instead: a plate as wide as the wall, hung from
 *  the wall's foot at its own proportions, so the consoles keep the wall's
 *  scale in any window. A short window cuts the nearest row off; a tall one
 *  leaves the dark below it. The plate carries its own light and its own
 *  fade at the top and bottom edges (alpha), so nothing is drawn over it. */
export function drawRoomPlate(ctx: Ctx, w: number, h: number, plate: HTMLImageElement): void {
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.clearRect(0, 0, w, h);
  ctx.imageSmoothingQuality = "high";
  ctx.drawImage(plate, 0, 0, w, (w * plate.naturalHeight) / plate.naturalWidth);
}
