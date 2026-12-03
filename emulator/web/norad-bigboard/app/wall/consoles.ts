// The consoles in front of the wall can be put away, leaving only the
// screens. Whether they show, and where the wall sits in the window either
// way. No imports: checked under bare `node --test`.

/** Where the visitor's choice is kept between visits. */
export const CONSOLES_KEY = "norad-bigboard.consoles";

/** `?consoles=off|on` wins over the stored choice; the consoles show by default. */
export function consolesShown(param: string | null, stored: string | null): boolean {
  if (param === "off" || param === "on") return param === "on";
  return stored !== "off";
}

/** The value kept in storage for a choice. */
export function consolesValue(shown: boolean): "on" | "off" {
  return shown ? "on" : "off";
}

/** The wall's design size and the lit room below it, in design units. */
const WALL_W = 1600;
const WALL_H = 420;
const LIT_ROOM = 940;
/** The screens span x 128..1472 (geometry.ts); keep a sliver of wall past them. */
const SCREENS_W = 1344 + 2 * 14;

export interface WallBox {
  /** The wall's width and height in CSS pixels. */
  w: number;
  h: number;
  /** How far the wall sits from the top of the window. */
  top: number;
}

/**
 * The wall in a window of `vw` x `vh` CSS pixels. With the consoles, the wall
 * takes at most 92% of the height and sits, with the lit room under it, a
 * little above the middle (globals.css lays this out; the branch here is the
 * same arithmetic, to compare against). Without them only the screens are
 * left: the wall grows until its twelve screens span the width or it takes
 * 96% of the height, centred both ways. The DEFCON signs and the wall's ends
 * run off the sides of a narrow window (the camera has moved in); every
 * screen stays whole.
 */
export function wallBox(vw: number, vh: number, shown: boolean): WallBox {
  const ratio = WALL_W / WALL_H;
  if (shown) {
    const w = Math.min(vw, 0.92 * vh * ratio);
    const top = Math.max(0.03 * vh, (vh - (w / WALL_W) * LIT_ROOM) * 0.42);
    return { w, h: w / ratio, top };
  }
  const w = Math.min(vw * (WALL_W / SCREENS_W), 0.96 * vh * ratio);
  const h = w / ratio;
  return { w, h, top: (vh - h) / 2 };
}

/** How much of the wall's width a window shows: the screens' span in pixels. */
export function screensWidth(box: WallBox): number {
  return (box.w / WALL_W) * 1344;
}
