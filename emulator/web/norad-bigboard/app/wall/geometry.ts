// Where everything sits on the wall, in design units: the wall is one
// picture 1600 units wide and is only ever scaled as a whole. Proportions
// are measured off the film's wide shot: five large screens over seven
// smaller ones, the lower-centre one wider, a strip of readouts between the
// rows, a DEFCON sign at each end. The real wall curves; this one is flat.
// No imports: checked under bare `node --test`.

export const WALL_W = 1600;
export const WALL_H = 420;

export interface Rect {
  x: number;
  y: number;
  w: number;
  h: number;
}

const SIDE = 116;
const LEFT = SIDE + 12;
const RIGHT = WALL_W - SIDE - 12;
const SPAN = RIGHT - LEFT;

const UPPER_GAP = 24;
const UPPER_W = (SPAN - 4 * UPPER_GAP) / 5;
const UPPER_H = UPPER_W / 1.34;
const UPPER_Y = 18;

const LOWER_GAP = 20;
const LOWER_W = 164;
const LOWER_H = 128;
const CENTRE_W = SPAN - 6 * LOWER_W - 6 * LOWER_GAP;
const CENTRE_H = 116;

export const STRIP: Rect = { x: LEFT, y: UPPER_Y + UPPER_H + 10, w: SPAN, h: 48 };
const LOWER_Y = STRIP.y + STRIP.h + 10;

/** The twelve screens: upper row left to right, then the lower row. */
export const SCREEN_RECTS: Rect[] = (() => {
  const rects: Rect[] = [];
  for (let i = 0; i < 5; i++) {
    rects.push({ x: LEFT + i * (UPPER_W + UPPER_GAP), y: UPPER_Y, w: UPPER_W, h: UPPER_H });
  }
  let x = LEFT;
  for (let i = 0; i < 7; i++) {
    const centre = i === 3;
    rects.push({ x, y: LOWER_Y, w: centre ? CENTRE_W : LOWER_W, h: centre ? CENTRE_H : LOWER_H });
    x += (centre ? CENTRE_W : LOWER_W) + LOWER_GAP;
  }
  return rects;
})();

export const SIDES: { left: Rect; right: Rect } = {
  left: { x: 0, y: 0, w: SIDE, h: WALL_H },
  right: { x: WALL_W - SIDE, y: 0, w: SIDE, h: WALL_H },
};

/** A rect as CSS percentages of the wall. */
export function percent(r: Rect): { left: string; top: string; width: string; height: string } {
  return {
    left: `${(r.x / WALL_W) * 100}%`,
    top: `${(r.y / WALL_H) * 100}%`,
    width: `${(r.w / WALL_W) * 100}%`,
    height: `${(r.h / WALL_H) * 100}%`,
  };
}
