// Where the figure's index numbers go. Each part has a point on it where its
// leader line ends; its number stands a short way off, out from the middle
// of the figure, as on a maintenance manual's exploded view, and numbers
// that would sit on top of one another are eased apart.
//
// No DOM: the scene projects the points and draws what this returns.

export interface Dot {
  x: number;
  y: number;
}

export interface Sheet {
  /** The picture's size, pixels. */
  width: number;
  height: number;
  /** How far in from each edge a number must stay: left, top, right, bottom. */
  keep: readonly [number, number, number, number];
}

/** How far from its point a number stands, and how close two may come. */
export const REACH = 52;
export const APART = 34;

/** A place for each number. `points` are the leaders' ends on the picture
 *  (null: that part is not shown); `middle` is the middle of the figure. */
export function place(points: readonly (Dot | null)[], middle: Dot, sheet: Sheet, scale = 1): (Dot | null)[] {
  // on a small picture the numbers are smaller, and stand nearer their parts and each other
  const reach = REACH * scale;
  const apart = APART * scale;
  const out: (Dot | null)[] = points.map((p) => {
    if (!p) return null;
    let dx = p.x - middle.x;
    let dy = p.y - middle.y;
    const far = Math.hypot(dx, dy);
    if (far < 1) {
      dx = 0;
      dy = -1;
    } else {
      dx /= far;
      dy /= far;
    }
    // lean upward: a number above its part reads better than one beneath it
    dy -= 0.3;
    const n = Math.hypot(dx, dy) || 1;
    return { x: p.x + (dx / n) * reach, y: p.y + (dy / n) * reach };
  });
  const [left, top, right, bottom] = sheet.keep;
  const hold = (d: Dot) => {
    d.x = Math.min(sheet.width - right, Math.max(left, d.x));
    d.y = Math.min(sheet.height - bottom, Math.max(top, d.y));
  };
  for (const d of out) if (d) hold(d);
  for (let pass = 0; pass < 24; pass++) {
    let moved = false;
    for (let i = 0; i < out.length; i++) {
      const a = out[i];
      if (!a) continue;
      for (let j = i + 1; j < out.length; j++) {
        const b = out[j];
        if (!b) continue;
        let dx = b.x - a.x;
        let dy = b.y - a.y;
        let d = Math.hypot(dx, dy);
        if (d >= apart) continue;
        if (d < 0.01) {
          // exactly on top of each other: part them along a fixed slant, by index
          dx = 0.8;
          dy = j % 2 === 0 ? 0.6 : -0.6;
          d = 1;
        }
        const push = (apart - d) / 2 + 0.01;
        a.x -= (dx / d) * push;
        a.y -= (dy / d) * push;
        b.x += (dx / d) * push;
        b.y += (dy / d) * push;
        moved = true;
      }
    }
    for (const d of out) if (d) hold(d);
    if (!moved) break;
  }
  return out;
}
