// Builds app/wall/mapdata.json: the coastlines and borders the wall draws,
// cut down from Natural Earth (via world-atlas) and the US Census Bureau's
// cartographic boundaries (via us-atlas). Both are public domain; the npm
// packages that carry them as TopoJSON are ISC (see CREDITS.md).
//
// The output is committed, so the page ships ~200 kB of lines instead of
// 1 MB of atlases and does no topology work in the browser. Rerun after
// changing what a screen shows:
//
//   node scripts/build-maps.mjs
//
// Everything stays in [lon, lat]; projecting is the page's job (d3-geo).

import { writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";
import { geoContains } from "d3-geo";
import { mesh, merge } from "topojson-client";

const require = createRequire(import.meta.url);
const w110 = require("world-atlas/countries-110m.json");
const w50 = require("world-atlas/countries-50m.json");
const usTopo = require("us-atlas/states-10m.json");

// The fifteen republics, by today's ISO 3166-1 numeric ids: merged, their
// outer edge is the 1983 border of the USSR.
const USSR = new Set([
  "643", "804", "112", "233", "428", "440", "498", "268", "051", "031",
  "398", "860", "795", "417", "762",
]);
const USA = "840";
const ANTARCTICA = "010";
// us-atlas FIPS ids that are not the lower 48.
const NOT_CONUS = new Set(["02", "15", "60", "66", "69", "72", "78"]);

const isSu = (g) => USSR.has(g.id);
const isUs = (g) => g.id === USA;

/** Douglas-Peucker in degrees; good enough at the sizes a screen is drawn. */
function simplify(line, tol) {
  if (line.length < 3 || tol <= 0) return line;
  const keep = new Uint8Array(line.length);
  keep[0] = keep[line.length - 1] = 1;
  const stack = [[0, line.length - 1]];
  while (stack.length) {
    const [a, b] = stack.pop();
    const [ax, ay] = line[a];
    const [bx, by] = line[b];
    const dx = bx - ax;
    const dy = by - ay;
    const len2 = dx * dx + dy * dy || 1e-12;
    let worst = -1;
    let worstD = tol * tol;
    for (let i = a + 1; i < b; i++) {
      const [px, py] = line[i];
      const t = Math.max(0, Math.min(1, ((px - ax) * dx + (py - ay) * dy) / len2));
      const ex = px - (ax + t * dx);
      const ey = py - (ay + t * dy);
      const d = ex * ex + ey * ey;
      if (d > worstD) {
        worstD = d;
        worst = i;
      }
    }
    if (worst > 0) {
      keep[worst] = 1;
      stack.push([a, worst], [worst, b]);
    }
  }
  return line.filter((_, i) => keep[i]);
}

/** Natural Earth cuts polygons at the antimeridian; a mesh keeps the cut as
 *  if it were coast. Break lines there so no seam is drawn through Chukotka. */
function dropSeam(lines) {
  const out = [];
  for (const line of lines) {
    let run = [];
    for (let i = 0; i < line.length; i++) {
      const p = line[i];
      const prev = line[i - 1];
      const onSeam = prev && Math.abs(p[0]) > 179.9 && Math.abs(prev[0]) > 179.9;
      if (onSeam) {
        if (run.length > 1) out.push(run);
        run = [];
      }
      run.push(p);
    }
    if (run.length > 1) out.push(run);
  }
  return out;
}

/** Keep the runs of each line that fall inside a lon/lat box. */
function clip(lines, [w, s, e, n]) {
  const inside = ([x, y]) => x >= w && x <= e && y >= s && y <= n;
  const out = [];
  for (const line of lines) {
    let run = [];
    for (const p of line) {
      if (inside(p)) run.push(p);
      else {
        if (run.length > 1) out.push(run);
        run = [];
      }
    }
    if (run.length > 1) out.push(run);
  }
  return out;
}

/** A long straight border (the 49th parallel) is two points in the source.
 *  Give it a point every degree or so, along the parallel, so a projection
 *  draws it as that parallel and not as the great circle between its ends. */
function densify(line) {
  const out = [line[0]];
  for (let i = 1; i < line.length; i++) {
    const [ax, ay] = line[i - 1];
    const [bx, by] = line[i];
    const span = Math.max(Math.abs(bx - ax), Math.abs(by - ay));
    // Short segments are fine as they are; a jump of half the world is the
    // antimeridian, not a line.
    const steps = span > 2.5 && span < 180 ? Math.ceil(span / 1.2) : 1;
    for (let n = 1; n <= steps; n++) out.push([ax + ((bx - ax) * n) / steps, ay + ((by - ay) * n) / steps]);
  }
  return out;
}

const round = (lines) =>
  lines.map((l) => l.map(([x, y]) => [Math.round(x * 100) / 100, Math.round(y * 100) / 100]));

function tidy(multiLine, tol, box) {
  let lines = dropSeam(multiLine.coordinates);
  if (box) lines = clip(lines, box);
  return round(lines.map((l) => densify(simplify(l, tol))).filter((l) => l.length > 1));
}

function countryLayers(topo, tol, box) {
  const all = topo.objects.countries;
  const countries = {
    type: "GeometryCollection",
    geometries: all.geometries.filter((g) => g.id !== ANTARCTICA),
  };
  return {
    // Coast only for everyone else: the stills show no borders inside
    // Europe, Africa or South America.
    other: tidy(mesh(topo, countries, (a, b) => a === b && !isSu(a) && !isUs(a)), tol, box),
    us: tidy(mesh(topo, countries, (a, b) => isUs(a) || isUs(b)), tol, box),
    // The USSR's outer edge: coast, plus every border with a non-member.
    su: tidy(mesh(topo, countries, (a, b) => (a === b ? isSu(a) : isSu(a) !== isSu(b))), tol, box),
  };
}

const world = countryLayers(w110, 0, null);
const eurasia = countryLayers(w50, 0.06, [-12, 8, 180, 84]);
// North America around the lower 48, for the US and west-coast screens. The
// US itself comes from us-atlas below; from here only its neighbours' coast
// and the Alaska panhandle.
const na = countryLayers(w50, 0.04, [-142, 13, -50, 66]);
const alaska = clip(na.us, [-142, 54.5, -128, 66]);

const conus = {
  type: "GeometryCollection",
  geometries: usTopo.objects.states.geometries.filter((g) => !NOT_CONUS.has(g.id)),
};
const usa = {
  nation: tidy(mesh(usTopo, conus, (a, b) => a === b), 0.02, null),
  states: tidy(mesh(usTopo, conus, (a, b) => a !== b), 0.02, null),
};

// Installation dots for the Soviet screens. The stills show a dense scatter
// across the populated south-west thinning out to the east; these are a
// seeded scatter with that density, not real sites.
const ussrShape = merge(w50, w50.objects.countries.geometries.filter(isSu));
let seed = 1983;
const rand = () => {
  seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
  return seed / 4294967296;
};
const scatter = [];
while (scatter.length < 190) {
  const lon = 22 + rand() * 150;
  const lat = 40 + rand() * 32;
  const density = (lat < 60 ? 1 : 0.2) * (lon < 62 ? 1 : lon < 110 ? 0.45 : 0.22);
  if (rand() > density) continue;
  if (!geoContains(ussrShape, [lon, lat])) continue;
  scatter.push([Math.round(lon * 10) / 10, Math.round(lat * 10) / 10]);
}

const data = {
  world,
  eurasia: { other: eurasia.other, su: eurasia.su },
  na: { other: na.other, alaska },
  usa,
  scatter,
};

const out = fileURLToPath(new URL("../app/wall/mapdata.json", import.meta.url));
writeFileSync(out, JSON.stringify(data));
const points = (o) =>
  Array.isArray(o) ? (typeof o[0] === "number" ? 1 : o.reduce((n, x) => n + points(x), 0))
    : Object.values(o).reduce((n, x) => n + points(x), 0);
console.log(`${out}: ${(JSON.stringify(data).length / 1024).toFixed(0)} kB, ${points(data)} points`);
