// The machine taken apart, drawn with three.js: the cabinet's own skins (the
// same model the cabinet page shows, cut into the pieces a fitter would lift
// off), the insides built here (innards.ts), the figure's leader lines and
// index numbers, and a camera that keeps whatever is apart in the picture.
//
// Unlike the cabinet page nothing is baked: a key light with shadows, a
// studio's worth of soft light for the metal to mirror, and a dark floor that
// fades into nothing. There is no room.
//
// Browser only (page.tsx imports it dynamically). Where every piece is for a
// position of the control is decided in explode.ts, what the parts are in
// parts.ts, where the numbers go in labels.ts; none of those has a DOM.

import * as THREE from "three";
import { RoomEnvironment } from "three/examples/jsm/environments/RoomEnvironment.js";
import { GLTFLoader } from "three/examples/jsm/loaders/GLTFLoader.js";
import { MeshoptDecoder } from "three/examples/jsm/libs/meshopt_decoder.module.js";
import { EffectComposer } from "three/examples/jsm/postprocessing/EffectComposer.js";
import { OutputPass } from "three/examples/jsm/postprocessing/OutputPass.js";
import { FullScreenQuad, Pass } from "three/examples/jsm/postprocessing/Pass.js";
import { UnrealBloomPass } from "three/examples/jsm/postprocessing/UnrealBloomPass.js";
import { FONT_5X7 } from "../font5x7.ts";
import { LAMP_COLOURS, LAMP_COLS, LAMP_COUNT, LAMP_ROWS } from "../lampdata.ts";
import { START, lampLit, stepMs, tickClock } from "../lamps.ts";
import { CODE, CODE_SLOTS, bits } from "../lockin.ts";
import { paintCharacters, paintLabels } from "./boards.ts";
import {
  TILT_RANGE, anchorOf, bearing, bounds, centre, clamp01, clampZoom, fanOut, frame, heldIn, layAngle, partBox, pieceBox, pieceBoxes,
  innerBoxes, pieceOffset, pulled, sight, solids, spotlight, toModel, toScene, widened, zoomBy,
  type ViewState,
} from "./explode.ts";
import { build, type Kit } from "./innards.ts";
import { labelMaterial, makeMaterials, type Deck, type Materials } from "./kit.ts";
import { place } from "./labels.ts";
import { PARTS, index, partById, type Box, type Part, type Piece, type Vec3 } from "./parts.ts";
import { makeWearMap, placeForWear } from "./wear.ts";
import { AT_REST, type Working } from "./working.ts";

export interface InsideOptions {
  /** Where the skins model is served from. */
  model: string;
  start: ViewState;
  /** How much of the picture the page's own panels cover, pixels. */
  covered(): { right: number; bottom: number; top: number };
  /** The visitor picked a part (or let go of one, null). */
  onPick(id: string | null): void;
  /** The visitor moved the control with the wheel. */
  onExplode(explode: number): void;
  /** The visitor's view came to rest somewhere new. */
  onView(view: Stand): void;
  /** The pointer is over a part (null: none). */
  onHover(id: string | null): void;
}

/** Where the camera stands and what it looks at, as the address keeps it. */
export type Stand = Pick<ViewState, "turn" | "tilt" | "zoom" | "at">;

export interface Inside {
  /** `stand`: the page has moved the view itself (the machine was slid shut). */
  set(next: { explode: number; part: string | null; hover?: string | null; stand?: Stand }): void;
  /** A press of a zoom button or key: `steps` in, or (negative) out. */
  zoom(steps: number): void;
  work(next: Working): void;
  dispose(): void;
}

// A drag across the whole picture turns the camera half-way round the
// machine, as on the cabinet page.
const TURN_PER_WIDTH = Math.PI;
const TILT_PER_HEIGHT = 1.6;

// Linear RGB of each lamp colour (the model's own values; cabinet.ts).
const LAMP_RGB: Record<string, [number, number, number]> = {
  r: [1.0, 0.045, 0.02],
  a: [1.0, 0.33, 0.02],
  w: [1.0, 0.5, 0.1],
  g: [0.05, 1.0, 0.12],
  h: [1.0, 0.88, 0.66],
  d: [0, 0, 0],
};
const LAMP_OFF = 0.012;

function toSrgb8(v: number): number {
  const c = v <= 0.0031308 ? v * 12.92 : 1.055 * Math.pow(v, 1 / 2.4) - 0.055;
  return Math.round(255 * Math.min(1, Math.max(0, c)));
}

/** Everything drawn, then everything dimmed and the picked part drawn again
 *  where it shows: lit, and still behind whatever stands in front of it. A
 *  part shut inside the cabinet is never drawn through the covers (it read as
 *  a part left hanging outside the machine): explode.ts `spotlight` keeps the
 *  dimming off until the covers have come away. */
class FigurePass extends Pass {
  focus = 0;
  private readonly dim: FullScreenQuad;
  private readonly dimMaterial: THREE.MeshBasicMaterial;

  constructor(
    private readonly scene: THREE.Scene,
    private readonly camera: THREE.PerspectiveCamera,
  ) {
    super();
    this.needsSwap = false;
    this.dimMaterial = new THREE.MeshBasicMaterial({ color: 0x020303, transparent: true, opacity: 0, depthTest: false, depthWrite: false });
    this.dim = new FullScreenQuad(this.dimMaterial);
  }

  render(renderer: THREE.WebGLRenderer, _write: THREE.WebGLRenderTarget, read: THREE.WebGLRenderTarget): void {
    renderer.setRenderTarget(this.renderToScreen ? null : read);
    renderer.autoClear = false;
    renderer.clear();
    this.camera.layers.set(0);
    renderer.render(this.scene, this.camera);
    if (this.focus > 0.01) {
      // dimmed, not put out: the rest stays readable as a drawing
      this.dimMaterial.opacity = 0.56 * this.focus;
      this.dim.render(renderer);
      // the shadows drawn for the whole machine still stand
      const auto = renderer.shadowMap.autoUpdate;
      renderer.shadowMap.autoUpdate = false;
      this.camera.layers.set(1);
      renderer.render(this.scene, this.camera);
      this.camera.layers.set(0);
      renderer.shadowMap.autoUpdate = auto;
    }
    renderer.autoClear = true;
  }

  dispose(): void {
    this.dimMaterial.dispose();
    this.dim.dispose();
  }
}

/** A dark floor of two-foot tiles that fades into nothing. */
function makeFloor(): THREE.Mesh {
  const tile = document.createElement("canvas");
  tile.width = tile.height = 128;
  const g = tile.getContext("2d")!;
  g.fillStyle = "#2c2f2f";
  g.fillRect(0, 0, 128, 128);
  g.fillStyle = "#1c1e1e";
  g.fillRect(0, 0, 128, 2);
  g.fillRect(0, 0, 2, 128);
  const map = new THREE.CanvasTexture(tile);
  map.colorSpace = THREE.SRGBColorSpace;
  map.wrapS = map.wrapT = THREE.RepeatWrapping;
  const size = 26;
  map.repeat.set(size / 0.6096, size / 0.6096);
  map.anisotropy = 8;
  const fade = document.createElement("canvas");
  fade.width = fade.height = 256;
  const f = fade.getContext("2d")!;
  const grad = f.createRadialGradient(128, 128, 0, 128, 128, 128);
  grad.addColorStop(0, "#fff");
  grad.addColorStop(0.3, "#bbb");
  grad.addColorStop(0.62, "#333");
  grad.addColorStop(1, "#000");
  f.fillStyle = grad;
  f.fillRect(0, 0, 256, 256);
  const alpha = new THREE.CanvasTexture(fade);
  // matt: a floor that shone would put the rim light's glare under the figure
  const material = new THREE.MeshLambertMaterial({ map, alphaMap: alpha, transparent: true, depthWrite: false });
  const floor = new THREE.Mesh(new THREE.PlaneGeometry(size, size), material);
  floor.rotation.x = -Math.PI / 2;
  floor.receiveShadow = true;
  floor.renderOrder = -1;
  return floor;
}

interface Held {
  piece: Piece;
  part: Part;
  holder: THREE.Group;
  deck?: Deck;
}

export async function mountInside(canvas: HTMLCanvasElement, overlay: HTMLElement, opts: InsideOptions): Promise<Inside> {
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: false, powerPreference: "high-performance" });
  renderer.toneMapping = THREE.AgXToneMapping;
  renderer.toneMappingExposure = 1.0;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  renderer.setClearColor(0x030404, 1);

  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(30, 16 / 9, 0.05, 80);

  const pmrem = new THREE.PMREMGenerator(renderer);
  const env = pmrem.fromScene(new RoomEnvironment(), 0.03);
  scene.environment = env.texture;
  scene.environmentIntensity = 0.26;
  pmrem.dispose();

  // A key from above the front-left corner, where the cabinet page's bright
  // ceiling panel is; a cool rim from behind to lift edges off the dark.
  const key = new THREE.DirectionalLight(0xfff1dc, 2.0);
  key.position.set(-4.5, 8.5, 5.5);
  key.castShadow = true;
  key.shadow.mapSize.set(2048, 2048);
  key.shadow.camera.left = -6.5;
  key.shadow.camera.right = 6.5;
  key.shadow.camera.top = 6.5;
  key.shadow.camera.bottom = -6.5;
  key.shadow.camera.near = 1;
  key.shadow.camera.far = 24;
  key.shadow.bias = -0.0004;
  key.shadow.normalBias = 0.012;
  key.shadow.radius = 5;
  const rim = new THREE.DirectionalLight(0xbfd4ff, 0.7);
  rim.position.set(5, 4, -6);
  for (const light of [key, rim]) {
    light.layers.enableAll();
    scene.add(light);
  }
  // From behind, the key is on the far side and the figure went dark. A fill
  // that stands with the camera comes up as the camera leaves the key's side,
  // so a part reads as well from the back as from the front.
  const fill = new THREE.DirectionalLight(0xe6ecf5, 0);
  fill.layers.enableAll();
  scene.add(fill, fill.target);
  const keyHeading = Math.atan2(key.position.x, key.position.z);
  // A light only the picked part is drawn with (the pass below draws that
  // part a second time, on a layer of its own): it lifts the part a little
  // above its surroundings, which are dimmed.
  const lift = new THREE.HemisphereLight(0xfff6e6, 0x5a5f66, 0);
  lift.layers.set(1);
  scene.add(lift);
  scene.add(makeFloor());

  // The model's own axes (X along the machine, Y front to back, Z up), stood
  // up in the scene as the cabinet page stands them.
  const root = new THREE.Group();
  root.rotation.x = -Math.PI / 2;
  root.position.set(-1.325, 0, 0.76);
  scene.add(root);
  root.updateMatrix();
  const fromScene = root.matrix.clone().invert();

  const anisotropy = Math.min(8, renderer.capabilities.getMaxAnisotropy());
  const wear = makeWearMap(anisotropy);
  const m: Materials = makeMaterials(wear);

  // --- the skins ---------------------------------------------------------
  const loader = new GLTFLoader();
  loader.setMeshoptDecoder(MeshoptDecoder);
  const gltf = await loader.loadAsync(opts.model);

  const lampPixels = new Uint8Array(LAMP_COLS * LAMP_ROWS * 4);
  const lampTexture = new THREE.DataTexture(lampPixels, LAMP_COLS, LAMP_ROWS, THREE.RGBAFormat);
  lampTexture.colorSpace = THREE.SRGBColorSpace;
  lampTexture.magFilter = THREE.NearestFilter;
  lampTexture.minFilter = THREE.NearestFilter;
  const lampOn = new Uint8Array(LAMP_COUNT * 3);
  const lampOff = new Uint8Array(LAMP_COUNT * 3);
  for (let i = 0; i < LAMP_COUNT; i++) {
    const rgb = LAMP_RGB[LAMP_COLOURS[i]] ?? LAMP_RGB.d;
    const gain = 0.5 + (bits(i, 0, 3) % 1000) / 2000;
    for (let k = 0; k < 3; k++) {
      lampOn[i * 3 + k] = toSrgb8(rgb[k] * gain);
      lampOff[i * 3 + k] = toSrgb8(rgb[k] * LAMP_OFF);
    }
  }
  const lampMaterial = new THREE.MeshStandardMaterial({
    color: 0x050303, roughness: 0.25, emissive: 0xffffff, emissiveMap: lampTexture, emissiveIntensity: 3,
  });
  const named: Record<string, THREE.Material> = {
    wopr_paint: m.paint, wopr_plinth: m.plinth, wopr_shelf_aluminium: m.shelf, wopr_panel_face: m.face,
    wopr_label_strip: m.label, wopr_dark: m.dark, wopr_window_panel: m.window, wopr_chrome: m.chrome,
    wopr_lettering: m.letter, wopr_lamps: lampMaterial,
    // the readout's module in the tower window: its bezel, its screws, and
    // the field the readout is drawn on, dark here
    wopr_readout_bezel: m.dark, wopr_readout_screw: m.chrome, wopr_readout_field: m.glass,
  };
  // The tower window's lamps are the same lamps with a material of their own,
  // so that each can be turned down when a part that is not theirs is picked.
  const windowLamps = lampMaterial.clone();
  const owned: { dispose(): void }[] = [lampTexture, lampMaterial, windowLamps, env, wear];
  const skins = new Map<string, THREE.Object3D>();
  for (const node of [...gltf.scene.children]) {
    node.traverse((o) => {
      const mesh = o as THREE.Mesh;
      if (!mesh.isMesh) return;
      const from = mesh.material as THREE.Material;
      mesh.material = named[from.name] ?? m.paint;
      if (mesh.material === lampMaterial && node.name === "window") mesh.material = windowLamps;
      from.dispose();
      owned.push(mesh.geometry);
      mesh.castShadow = mesh.material !== lampMaterial && mesh.material !== windowLamps;
      mesh.receiveShadow = true;
    });
    // A painted cover is a shell: seen from inside it is primed steel.
    const inside: THREE.Mesh[] = [];
    node.traverse((o) => {
      const mesh = o as THREE.Mesh;
      if (mesh.isMesh && mesh.material === m.paint) inside.push(mesh);
    });
    for (const mesh of inside) {
      const back = new THREE.Mesh(mesh.geometry, m.primer);
      back.receiveShadow = true;
      mesh.add(back);
    }
    skins.set(node.name, node);
  }

  // --- the code search unit's characters -----------------------------------
  const charCanvas = document.createElement("canvas");
  charCanvas.width = 640;
  charCanvas.height = 72;
  const characters = new THREE.CanvasTexture(charCanvas);
  characters.colorSpace = THREE.SRGBColorSpace;
  owned.push(characters);

  // --- every piece, in a holder that moves --------------------------------
  const labels = paintLabels(anisotropy);
  const labelled = labelMaterial(labels);
  owned.push(labels, labelled);
  const kit: Kit = { m, anisotropy, characters, boards: new Map(), labels: labelled };
  const curved = new Set<THREE.Material>([m.paint, m.primer, m.plinth, m.shelf]);
  const held: Held[] = [];
  const holders = new Map<string, THREE.Group[]>();
  for (const part of PARTS) {
    for (const piece of part.pieces) {
      const holder = new THREE.Group();
      holder.name = piece.key;
      holder.userData.part = part.id;
      let deck: Deck | undefined;
      const skin = skins.get(piece.key);
      if (skin) {
        // the skins model is already in the scene's axes: turn it back
        const turned = new THREE.Group();
        turned.applyMatrix4(fromScene);
        turned.add(skin);
        holder.add(turned);
      } else {
        const built = build(kit, piece.key, piece.box);
        if (!built) throw new Error(`inside: nothing builds ${piece.key}`);
        holder.add(built.group);
        deck = built.deck;
      }
      root.add(holder);
      if (skin) {
        // a cover's wear is laid over it in the cabinet's own metres
        holder.updateWorldMatrix(true, true);
        const toPiece = holder.matrixWorld.clone().invert();
        skin.traverse((o) => {
          const mesh = o as THREE.Mesh;
          if (mesh.isMesh && curved.has(mesh.material as THREE.Material)) {
            placeForWear(mesh, new THREE.Matrix4().multiplyMatrices(toPiece, mesh.matrixWorld));
          }
        });
      }
      held.push({ piece, part, holder, deck });
      const list = holders.get(part.id) ?? [];
      list.push(holder);
      holders.set(part.id, list);
    }
  }
  // --- what a piece near the floor does to the floor under it ---------------
  // The key light's shadow says where a piece is; a soft dark patch under it
  // says how near the floor it is, so nothing looks pasted on. The frame has
  // one always; the rest gain theirs as they leave the machine.
  const patch = document.createElement("canvas");
  patch.width = patch.height = 64;
  {
    const g = patch.getContext("2d")!;
    const image = g.createImageData(64, 64);
    const soft = (t: number) => {
      const u = clamp01(Math.min(t, 1 - t) / 0.34);
      return u * u * (3 - 2 * u);
    };
    for (let y = 0; y < 64; y++) {
      for (let x = 0; x < 64; x++) {
        const v = Math.round(255 * soft((x + 0.5) / 64) * soft((y + 0.5) / 64));
        image.data.set([v, v, v, 255], (y * 64 + x) * 4);
      }
    }
    g.putImageData(image, 0, 0);
  }
  const patchMap = new THREE.CanvasTexture(patch);
  const patchGeometry = new THREE.PlaneGeometry(1, 1);
  patchGeometry.rotateX(-Math.PI / 2);
  owned.push(patchMap, patchGeometry);
  const patches = held
    .filter((h) => h.part.id !== "frame" || h.piece.key === "frame")
    .map((h) => {
      const material = new THREE.MeshBasicMaterial({ color: 0x000000, alphaMap: patchMap, transparent: true, opacity: 0, depthWrite: false });
      const mesh = new THREE.Mesh(patchGeometry, material);
      mesh.renderOrder = -0.5;
      mesh.visible = false;
      scene.add(mesh);
      owned.push(material);
      return { piece: h.piece, always: h.piece.key === "frame", mesh, material };
    });

  const activity: THREE.InstancedMesh[] = [];
  root.traverse((o) => {
    if (o.name === "activity") activity.push(o as THREE.InstancedMesh);
  });

  // --- the figure's numbers and leader lines --------------------------------
  overlay.replaceChildren();
  const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
  svg.setAttribute("aria-hidden", "true");
  svg.style.cssText = "position:absolute;inset:0;width:100%;height:100%;pointer-events:none;overflow:visible";
  overlay.append(svg);
  const marks = PARTS.map((part) => {
    const line = document.createElementNS("http://www.w3.org/2000/svg", "line");
    const dot = document.createElementNS("http://www.w3.org/2000/svg", "circle");
    dot.setAttribute("r", "2.2");
    svg.append(line, dot);
    const tag = document.createElement("button");
    tag.type = "button";
    tag.tabIndex = -1; // the parts list is the keyboard's way in
    tag.setAttribute("aria-hidden", "true");
    tag.textContent = index(part);
    tag.className = "inside-tag";
    tag.addEventListener("click", () => opts.onPick(picked === part.id ? null : part.id));
    tag.addEventListener("pointerenter", () => opts.onHover(part.id));
    tag.addEventListener("pointerleave", () => opts.onHover(null));
    overlay.append(tag);
    return { part, line, dot, tag };
  });

  // --- drawing ---------------------------------------------------------------
  const composer = new EffectComposer(
    renderer,
    new THREE.WebGLRenderTarget(1, 1, { type: THREE.HalfFloatType, samples: 4 }),
  );
  const figure = new FigurePass(scene, camera);
  composer.addPass(figure);
  const bloom = new UnrealBloomPass(new THREE.Vector2(1, 1), 0.22, 0.5, 1.0);
  composer.addPass(bloom);
  composer.addPass(new OutputPass());

  let explodeTarget = clamp01(opts.start.explode);
  let explode = explodeTarget;
  let picked: string | null = partById(opts.start.part)?.id ?? null;
  let hovered: string | null = null;
  let focus = picked ? spotlight(partById(picked)!, explode) : 0;
  let turnTarget = opts.start.turn;
  let tiltTarget = opts.start.tilt;
  let zoomTarget = opts.start.zoom;
  let turn = turnTarget;
  let tilt = tiltTarget;
  let zoom = zoomTarget;
  let working: Working = AT_REST;
  const still = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  // Zooming enlarges the picture from where the camera stands (it never moves
  // in among the parts), and turns the camera towards a point of the machine:
  // the one the visitor pointed at or moved the picture to (`at`), else the
  // middle of the picked part, else nowhere. `off` is how far the middle of
  // the picture has got from the middle of the figure on its way there.
  let at: Vec3 | null = opts.start.at;
  const off: [number, number, number] = [0, 0, 0];
  let offSet = false; // the first frame puts `off` where it belongs outright
  // The picture as last drawn, for a gesture to work from: the middle of the
  // figure, the picture's own right and up, and how much of the machine half
  // the fitted picture takes in, across and up, where the camera looks.
  const lens = { look: [0, 0, 0] as Vec3, right: [1, 0, 0] as Vec3, up: [0, 1, 0] as Vec3, across: 1, upward: 1, cx: 0, cy: 0, drawn: false };
  /** How far the camera frames every cover as well as the assemblies: 1 on a wide screen. */
  let whole = -1; // not yet known: the first frame sets it outright

  // A part that another hides from the opening view carries the side it is
  // seen from. Picking it turns the camera there; letting go turns it back,
  // unless the visitor has turned the figure in between.
  let stood: { turn: number; tilt: number } | null = null;
  function aim(id: string | null): boolean {
    const to = partById(id)?.view;
    const from = { turn: turnTarget, tilt: tiltTarget };
    if (to) {
      stood ??= from;
      turnTarget = to.turn + 2 * Math.PI * Math.round((turnTarget - to.turn) / (2 * Math.PI));
      tiltTarget = Math.max(TILT_RANGE.min, Math.min(TILT_RANGE.max, to.tilt ?? 0));
    } else if (stood) {
      turnTarget = stood.turn;
      tiltTarget = stood.tilt;
      if (!id) stood = null;
    }
    return turnTarget !== from.turn || tiltTarget !== from.tilt;
  }
  // an address that names a part and no view of its own
  if (picked && turnTarget === 0 && tiltTarget === 0 && aim(picked)) {
    turn = turnTarget;
    tilt = tiltTarget;
  }

  function layer(id: string | null, on: boolean): void {
    if (!id) return;
    for (const holder of holders.get(id) ?? []) {
      holder.traverse((o) => (on ? o.layers.enable(1) : o.layers.disable(1)));
    }
  }
  layer(picked, true);

  let width = 1;
  let height = 1;
  function resize(): void {
    width = canvas.clientWidth || 1;
    height = canvas.clientHeight || 1;
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.setSize(width, height, false);
    composer.setPixelRatio(renderer.getPixelRatio());
    composer.setSize(width, height);
  }
  const observer = new ResizeObserver(resize);
  observer.observe(canvas);
  resize();

  // --- the pointer: drag to walk round, click to pick ----------------------
  const pointers = new Map<number, { x: number; y: number }>();
  let pinch = 0;
  let travelled = 0;
  const ray = new THREE.Raycaster();
  ray.layers.set(0);
  function partAt(clientX: number, clientY: number): string | null {
    const r = canvas.getBoundingClientRect();
    ray.setFromCamera(
      new THREE.Vector2(((clientX - r.left) / r.width) * 2 - 1, -((clientY - r.top) / r.height) * 2 + 1),
      camera,
    );
    for (const hit of ray.intersectObject(root, true)) {
      let o: THREE.Object3D | null = hit.object;
      while (o && o.userData.part === undefined) o = o.parent;
      if (o) return o.userData.part as string;
    }
    return null;
  }
  const narrow = () => width <= 760;
  const tell = () => opts.onView({ turn: turnTarget, tilt: tiltTarget, zoom: zoomTarget, at });
  const add = (a: Vec3, b: Vec3, k = 1): Vec3 => [a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k];
  /** What a zoomed picture heads for (scene metres), with the machine as far apart as `t`. */
  function aimed(t: number): Vec3 | null {
    if (at) return toScene(heldIn(at, bounds(t)));
    const part = partById(picked);
    return part ? toScene(centre(partBox(part, t))) : null;
  }
  /** The middle of the picture at `z`, from the middle of the figure. */
  function offAt(z: number, t: number): Vec3 {
    const to = aimed(t);
    return to ? add([0, 0, 0], add(to, lens.look, -1), pulled(z)) : [0, 0, 0];
  }
  /** Put the middle of the picture `by` (scene metres, from the middle of the
   *  figure) at zoom `z`: as a point of the machine, held to the figure. */
  function lookTowards(by: Vec3, z: number): void {
    const k = pulled(z);
    at = k > 0.001 ? heldIn(toModel(add(lens.look, by, 1 / k)), bounds(explodeTarget)) : null;
  }
  /** A place on the page as a place in the fitted picture, -1 to 1 each way from its middle. */
  function inPicture(clientX: number, clientY: number): [number, number] {
    const r = canvas.getBoundingClientRect();
    return [(clientX - r.left - lens.cx) / (width / 2), -(clientY - r.top - lens.cy) / (height / 2)];
  }
  /** Zoom to `to`, keeping what is under a place on the page under it (with
   *  no place given: towards what the picture already heads for). */
  function zoomAbout(to: number, clientX?: number, clientY?: number): void {
    const from = zoomTarget;
    to = clampZoom(to, narrow());
    if (to === from || !lens.drawn) return;
    if (to <= 1) at = null;
    else if (clientX !== undefined && clientY !== undefined) {
      const [px, py] = inPicture(clientX, clientY);
      // the picture shows 1/zoom of what it showed fitted: as that shrinks, its
      // middle has to come this much nearer to what the pointer is over
      const nearer = 1 / Math.max(1, from) - 1 / to;
      const by = add(add(offAt(from, explodeTarget), lens.right, px * lens.across * nearer), lens.up, py * lens.upward * nearer);
      lookTowards(by, to);
    }
    zoomTarget = to;
  }
  /** Move the picture with the pointer, by pixels: only a zoomed one has anywhere to go. */
  function panBy(dx: number, dy: number): void {
    const z = Math.max(1, zoomTarget);
    if (z <= 1.001 || !lens.drawn) return;
    const by = add(
      add(offAt(z, explodeTarget), lens.right, (-dx / (width / 2)) * (lens.across / z)),
      lens.up, (dy / (height / 2)) * (lens.upward / z),
    );
    lookTowards(by, z);
    // under the finger at once: no easing to catch up with
    const now = offAt(z, explodeTarget);
    off[0] = now[0]; off[1] = now[1]; off[2] = now[2];
  }

  let panning = false; // a drag begun with Shift held moves the picture
  let pinchAt: { x: number; y: number } | null = null;
  // A finger that comes down on one of the figure's numbers is a finger on
  // the picture all the same: it turns the figure, or is half of a pinch. The
  // number keeps its own tap.
  const onNumber = new Set<number>();
  /** Two fingers down: how far apart they are and the point between them. */
  function span(): void {
    const [a, b] = [...pointers.values()];
    pinch = Math.hypot(a.x - b.x, a.y - b.y);
    pinchAt = { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 };
  }
  function onDown(e: PointerEvent): void {
    if (e.currentTarget === canvas) canvas.setPointerCapture(e.pointerId);
    else if (e.pointerType !== "touch") return;
    else onNumber.add(e.pointerId);
    pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
    pinch = 0;
    pinchAt = null;
    if (pointers.size === 1) {
      travelled = 0;
      panning = e.shiftKey;
    } else travelled = Infinity;
    if (pointers.size === 2) span();
    canvas.style.cursor = "grabbing";
  }
  function onMove(e: PointerEvent): void {
    const before = pointers.get(e.pointerId);
    if (!before) {
      if (e.pointerType === "mouse" && e.currentTarget === canvas) hover(partAt(e.clientX, e.clientY));
      return;
    }
    pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (pointers.size === 1) {
      travelled += Math.abs(e.clientX - before.x) + Math.abs(e.clientY - before.y);
      if (panning) {
        panBy(e.clientX - before.x, e.clientY - before.y);
        return;
      }
      if (travelled >= 6) stood = null; // where the visitor has turned it is theirs now
      turnTarget -= ((e.clientX - before.x) / width) * TURN_PER_WIDTH;
      tiltTarget = Math.max(
        TILT_RANGE.min,
        Math.min(TILT_RANGE.max, tiltTarget + ((e.clientY - before.y) / height) * TILT_PER_HEIGHT),
      );
    } else if (pointers.size === 2) {
      // two fingers: spreading them zooms about the point between them, and
      // carrying them across moves the picture
      const was = { apart: pinch, at: pinchAt };
      span();
      if (was.apart > 0 && was.at && pinchAt) {
        zoomAbout(zoomTarget * (pinch / was.apart), pinchAt.x, pinchAt.y);
        panBy(pinchAt.x - was.at.x, pinchAt.y - was.at.y);
      }
    }
  }
  function onUp(e: PointerEvent): void {
    const was = pointers.delete(e.pointerId);
    const number = onNumber.delete(e.pointerId);
    pinch = 0;
    pinchAt = null;
    if (pointers.size === 0) {
      canvas.style.cursor = hovered ? "pointer" : "grab";
      if (number) {
        if (was && travelled >= 6) tell();
      } else if (was && travelled < 6 && e.type === "pointerup") {
        const id = partAt(e.clientX, e.clientY);
        opts.onPick(id === picked ? null : id);
      } else if (was) tell();
      panning = false;
    }
  }
  function hover(id: string | null): void {
    if (id === hovered) return;
    hovered = id;
    canvas.style.cursor = pointers.size ? "grabbing" : id ? "pointer" : "grab";
    opts.onHover(id);
  }
  function onLeave(): void {
    hover(null);
  }
  // The wheel takes the machine apart; with Ctrl or Cmd held (which is also
  // how a trackpad's pinch arrives) it zooms, about where the pointer is.
  // Either way the page itself neither scrolls nor zooms.
  function onWheel(e: WheelEvent): void {
    e.preventDefault();
    if (e.ctrlKey || e.metaKey) {
      // a pinch comes in steps of a few; a wheel's notch is a hundred or so,
      // and is taken for about one press of a zoom button
      const by = Math.max(-35, Math.min(35, e.deltaMode === 1 ? e.deltaY * 33 : e.deltaY));
      zoomAbout(zoomTarget * Math.exp(-by / 100), e.clientX, e.clientY);
      tell();
    } else {
      opts.onExplode(clamp01(explodeTarget + e.deltaY / 1400));
    }
  }
  // Safari says a trackpad's pinch its own way (and a phone's two fingers as
  // well, which the pointers above already follow).
  let gesture = 1;
  function onGesture(e: Event): void {
    e.preventDefault();
    const g = e as Event & { scale?: number; clientX?: number; clientY?: number };
    const scale = g.scale ?? 1;
    if (e.type === "gesturechange" && pointers.size < 2 && scale > 0) zoomAbout(zoomTarget * (scale / gesture), g.clientX, g.clientY);
    gesture = e.type === "gestureend" ? 1 : scale;
    if (e.type === "gestureend") tell();
  }
  const GESTURES = ["gesturestart", "gesturechange", "gestureend"] as const;
  canvas.addEventListener("pointerleave", onLeave);
  // the numbers lie over the picture: a finger or a wheel on one is the picture's too
  for (const el of [canvas, overlay]) {
    el.addEventListener("pointerdown", onDown);
    el.addEventListener("pointermove", onMove);
    el.addEventListener("pointerup", onUp);
    el.addEventListener("pointercancel", onUp);
    el.addEventListener("wheel", onWheel, { passive: false });
    for (const what of GESTURES) el.addEventListener(what, onGesture, { passive: false });
  }

  // --- lamps and the code's characters, as the machine works ---------------
  let clock = START;
  let drawnStep = -1;
  let drawnLamps = "";
  function paintLamps(): void {
    for (let i = 0; i < LAMP_COUNT; i++) {
      const from = lampLit(i, clock.step, working.density, working.lamps) ? lampOn : lampOff;
      lampPixels[i * 4] = from[i * 3];
      lampPixels[i * 4 + 1] = from[i * 3 + 1];
      lampPixels[i * 4 + 2] = from[i * 3 + 2];
      lampPixels[i * 4 + 3] = 255;
    }
    lampTexture.needsUpdate = true;
  }
  // The unit's characters. With a search running they show what the cabinet
  // page's readout shows; picked, with none running, the unit runs one for
  // whoever is looking: a character every 0.8 s, as there. Otherwise dark.
  let drawnCode = "";
  let pickedCodeAt: number | null = null;
  function paintCode(now: number): void {
    const own = picked === "code-search";
    if (!own) pickedCodeAt = null;
    else if (pickedCodeAt === null) pickedCodeAt = now;
    let found: number | null = working.code;
    if (found === null && own) found = still ? CODE.length : Math.min(CODE.length, Math.floor((now - (pickedCodeAt ?? now)) / 800));
    const spin = found === null || still ? 0 : Math.floor(now / 90);
    const sig = `${found}/${found !== null && found < CODE.length ? spin : 0}`;
    if (sig === drawnCode) return;
    drawnCode = sig;
    const alphabet = "ABCDEFGHJKLMNPRSTUVWXYZ0123456789";
    paintCharacters(charCanvas, CODE.length, (cell) => {
      if (found === null) return null;
      const order = CODE_SLOTS.indexOf(cell);
      const ch = order < found ? CODE[cell] : alphabet[bits(cell, spin, 11) % alphabet.length];
      return FONT_5X7[ch] ?? null;
    });
    characters.needsUpdate = true;
    canvas.dataset.code = String(found ?? "");
  }

  // --- where everything is ----------------------------------------------------
  let placed = -1;
  function placeAll(): void {
    if (placed === explode) return;
    placed = explode;
    for (const h of held) {
      const by = pieceOffset(h.piece, explode);
      const lay = h.piece.lay;
      if (lay) {
        // laid down: turned about a line along the machine, where it sat, then carried
        const a = layAngle(h.piece, explode);
        const [py, pz] = lay.pivot;
        h.holder.rotation.x = a;
        h.holder.position.set(
          by[0],
          by[1] + py - (py * Math.cos(a) - pz * Math.sin(a)),
          by[2] + pz - (py * Math.sin(a) + pz * Math.cos(a)),
        );
      } else h.holder.position.set(by[0], by[1], by[2]);
      if (h.deck && h.piece.fan) h.deck.place(h.piece.fan.by, fanOut(h.piece, explode));
    }
    for (const p of patches) {
      const box = pieceBox({ ...p.piece, fan: undefined }, explode);
      const low = 1 - clamp01(box[4] / 0.9);
      const out = p.always ? 1 : clamp01(Math.hypot(...pieceOffset(p.piece, explode)) / 0.5);
      const strength = 0.62 * low * low * out;
      p.mesh.visible = strength > 0.01;
      if (!p.mesh.visible) continue;
      p.material.opacity = strength;
      const margin = 0.1 + 0.7 * box[4];
      const at = toScene([(box[0] + box[1]) / 2, (box[2] + box[3]) / 2, 0.003]);
      p.mesh.position.set(at[0], at[1], at[2]);
      p.mesh.scale.set(box[1] - box[0] + 2 * margin, 1, box[3] - box[2] + 2 * margin);
    }
  }

  const v3 = new THREE.Vector3();
  function project(p: Vec3): { x: number; y: number; behind: boolean } {
    const s = toScene(p);
    v3.set(s[0], s[1], s[2]).project(camera);
    return { x: (v3.x * 0.5 + 0.5) * width, y: (-v3.y * 0.5 + 0.5) * height, behind: v3.z > 1 };
  }
  // What of each part shows from where the camera stands (explode.ts), worked
  // out again only when the camera or the figure has moved. A number's leader
  // ends on a point of its part that can be seen; a part that cannot be seen
  // at all keeps a faint number and no leader, so it points at nothing.
  const sights = PARTS.map((part) => ({ at: anchorOf(part, explode), clear: 1, to: null as Vec3 | null }));
  let sighted = "";
  function look(dt: number): void {
    const eye = toModel([camera.position.x, camera.position.y, camera.position.z]);
    const key = `${explode.toFixed(4)} ${eye.map((v) => v.toFixed(3)).join(" ")}`;
    if (key !== sighted) {
      sighted = key;
      const all = solids(explode);
      PARTS.forEach((part, i) => {
        sights[i].to = sight(part, explode, eye, all).at;
      });
      canvas.dataset.unseen = PARTS.filter((_, i) => !sights[i].to).map(index).join(" ");
    }
    const k = still ? 1 : 1 - Math.exp(-dt / 0.12);
    for (const s of sights) {
      s.clear += ((s.to ? 1 : 0) - s.clear) * k;
      if (!s.to) continue;
      // from nothing in sight to something: start there, do not sweep across the figure
      if (s.clear < 0.05) s.at = s.to;
      else s.at = [s.at[0] + (s.to[0] - s.at[0]) * k, s.at[1] + (s.to[1] - s.at[1]) * k, s.at[2] + (s.to[2] - s.at[2]) * k];
    }
  }
  function drawMarks(cover: { right: number; bottom: number; top: number }, dt: number): void {
    // No numbers on the machine as the film shows it: they come on as it opens.
    const shown = clamp01((explode - 0.06) / 0.14);
    if (shown > 0) look(dt);
    // Zoomed in, most of the figure is off the picture: a part's number goes
    // with it (fading over the last few pixels), instead of piling up with
    // the rest along the edge, pointing at nothing in sight.
    const zoomed = clamp01((zoom - 1) / 0.15);
    const inside = marks.map(() => 1);
    const points = marks.map((_, i) => {
      if (shown <= 0) return null;
      const p = project(sights[i].at);
      if (p.behind) return null;
      const within = Math.min(p.x, width - cover.right - p.x, p.y - cover.top, height - cover.bottom - p.y);
      inside[i] = 1 - zoomed * (1 - clamp01(1 + within / 28));
      return inside[i] > 0.02 ? { x: p.x, y: p.y } : null;
    });
    const mid = project(centre(bounds(explode)));
    // a phone's picture is small: smaller numbers (inside.css), nearer their parts
    const small = width <= 760;
    const tags = place(points, mid, { width, height, keep: small ? [14, cover.top + 14, cover.right + 14, cover.bottom + 14] : [20, cover.top + 20, cover.right + 20, cover.bottom + 20] }, small ? 0.76 : 1);
    marks.forEach(({ part, line, dot, tag }, i) => {
      const p = points[i];
      const t = tags[i];
      if (!p || !t) {
        tag.style.display = "none";
        line.style.display = "none";
        dot.style.display = "none";
        return;
      }
      const mine = part.id === picked;
      const near = part.id === hovered;
      const faded = picked !== null && !mine;
      const clear = sights[i].clear;
      const alpha = shown * (faded ? 0.28 : 1) * (0.3 + 0.7 * clear) * inside[i];
      const colour = mine ? "#ffb000" : near ? "#f2f4f0" : "rgba(214,218,212,0.85)";
      tag.style.display = "";
      tag.style.transform = `translate(${t.x.toFixed(1)}px, ${t.y.toFixed(1)}px) translate(-50%, -50%)`;
      tag.style.opacity = alpha.toFixed(2);
      tag.style.color = colour;
      tag.style.borderColor = colour;
      tag.style.pointerEvents = shown > 0.6 ? "auto" : "none";
      // the line stops at the number's ring
      const dx = t.x - p.x;
      const dy = t.y - p.y;
      const d = Math.hypot(dx, dy) || 1;
      const stop = Math.max(0, d - (small ? 10.5 : 13));
      for (const el of [line, dot]) {
        el.style.display = "";
        el.style.opacity = (alpha * clear * clear * (mine || near ? 1 : 0.7)).toFixed(2);
      }
      line.setAttribute("x1", p.x.toFixed(1));
      line.setAttribute("y1", p.y.toFixed(1));
      line.setAttribute("x2", (p.x + (dx / d) * stop).toFixed(1));
      line.setAttribute("y2", (p.y + (dy / d) * stop).toFixed(1));
      line.setAttribute("stroke", colour);
      line.setAttribute("stroke-width", mine ? "1.2" : "0.8");
      dot.setAttribute("cx", p.x.toFixed(1));
      dot.setAttribute("cy", p.y.toFixed(1));
      dot.setAttribute("fill", colour);
    });
  }

  let last = performance.now();
  let frames = 0;
  let fpsSince = last;
  let raf = 0;
  let alive = true;

  function draw(now: number): void {
    if (!alive) return;
    raf = requestAnimationFrame(draw);
    const dt = Math.min(0.1, (now - last) / 1000);
    last = now;
    const ease = (tau: number) => (still ? 1 : 1 - Math.exp(-dt / tau));

    explode += (explodeTarget - explode) * ease(0.22);
    if (Math.abs(explodeTarget - explode) < 0.0004) explode = explodeTarget;
    const lit = partById(picked);
    focus += ((lit ? spotlight(lit, explode) : 0) - focus) * ease(0.16);
    turn += (turnTarget - turn) * ease(0.18);
    tilt += (tiltTarget - tilt) * ease(0.18);
    zoom += (zoomTarget - zoom) * ease(0.2);
    placeAll();

    // Closed, the machine stands in the low light the film keeps it in; the
    // work light comes up as it opens. The lamps keep their own brightness.
    const open = clamp01(explode / 0.3);
    const exposure = 0.66 + 0.34 * open * open * (3 - 2 * open);
    renderer.toneMappingExposure = exposure;
    // With a part picked, that part is the brightest thing in the picture:
    // lamps that are not its own are turned well down.
    lampMaterial.emissiveIntensity = (3 / exposure) * (1 - (picked === "lamp-panels" ? 0 : 0.8 * focus));
    windowLamps.emissiveIntensity = (3 / exposure) * (1 - (picked === "display" ? 0 : 0.8 * focus));
    bloom.strength = 0.22 + 0.2 * (1 - open);

    clock = tickClock(clock, now, working.pace, stepMs(working.defcon, false), false);
    const lamps = `${working.density} ${JSON.stringify(working.lamps)}`;
    if (clock.step !== drawnStep || lamps !== drawnLamps) {
      drawnStep = clock.step;
      drawnLamps = lamps;
      paintLamps();
    }
    paintCode(now);
    // The processors' lamps: steady at rest, flickering with the lamps' own
    // step when the bank is at work.
    const busy = working.parts.includes("parallel-bank");
    for (const mesh of activity) {
      const mat = mesh.material as THREE.MeshBasicMaterial;
      mat.color.setRGB(busy && clock.step % 2 ? 3.2 : busy ? 1.4 : 0.5, busy ? 0.16 : 0.03, 0.02);
    }

    // The camera keeps the whole of whatever is apart in the picture, picked
    // part or none: a part is found by its light and by the side the figure
    // turns to, and the figure is never cut off by the picture's edge. Only
    // the visitor's own zoom enlarges it, from where the camera already
    // stands, turning towards what they pointed at or picked.
    const cover = opts.covered();
    const part = partById(picked);
    camera.aspect = width / height;
    const tall = camera.aspect < 0.9;
    const fov = tall ? 46 : 30;
    const halfV = Math.tan(THREE.MathUtils.degToRad(fov / 2));
    const halfH = halfV * camera.aspect;
    // room for the numbers round the figure, once they are on
    const pad = Math.min(34, width * 0.05) * clamp01((explode - 0.06) / 0.14);
    const clearW = Math.max(0.3, (width - cover.right - 2 * pad) / width);
    const clearH = Math.max(0.3, (height - cover.bottom - cover.top - 2 * pad) / height);
    const dir = bearing(turn, tilt, explode);
    const view = frame(pieceBoxes(explode), dir, halfH * clearW, halfV * clearH, 1.02);
    // A narrow screen frames the assemblies and lets the covers run off its
    // edges (explode.ts innerBoxes), unless the covers are what was picked,
    // or the visitor has zoomed out to have them in the picture.
    const wide = !narrow() || part?.id === "enclosure" ? 1 : 0;
    whole = whole < 0 ? wide : whole + (wide - whole) * ease(0.3);
    const covers = Math.max(whole, narrow() ? widened(zoom) : 1);
    if (covers < 0.999) {
      const inner = frame(innerBoxes(explode), dir, halfH * clearW, halfV * clearH, 1.02);
      const mix = (a: Vec3, b: Vec3): Vec3 => [a[0] + (b[0] - a[0]) * covers, a[1] + (b[1] - a[1]) * covers, a[2] + (b[2] - a[2]) * covers];
      view.cam = mix(inner.cam, view.cam);
      view.look = mix(inner.look, view.look);
    }
    const reach = Math.hypot(view.cam[0] - view.look[0], view.cam[1] - view.look[1], view.cam[2] - view.look[2]);
    camera.position.set(view.cam[0], Math.max(0.12, view.cam[1]), view.cam[2]);
    camera.lookAt(view.look[0], view.look[1], view.look[2]);
    camera.updateMatrixWorld();
    const e = camera.matrixWorld.elements;
    lens.look = view.look;
    lens.right = [e[0], e[1], e[2]];
    lens.up = [e[4], e[5], e[6]];
    lens.across = halfH * reach;
    lens.upward = halfV * reach;
    // the panels leave the figure a part of the picture: its middle is there
    lens.cx = (width - cover.right) / 2;
    lens.cy = (height - cover.bottom + cover.top) / 2;
    lens.drawn = true;
    const want = offAt(zoom, explode);
    for (let k = 0; k < 3; k++) off[k] = offSet ? off[k] + (want[k] - off[k]) * ease(0.14) : want[k];
    offSet = true;
    const magnify = Math.max(1, zoom);
    camera.fov = THREE.MathUtils.radToDeg(2 * Math.atan(halfV / magnify));
    camera.lookAt(view.look[0] + off[0], view.look[1] + off[1], view.look[2] + off[2]);
    camera.near = Math.max(0.05, reach * 0.05);
    camera.far = reach + 40;
    // keep the figure in the part of the picture the page's panels leave clear
    camera.setViewOffset(width, height, cover.right / 2, (cover.bottom - cover.top) / 2, width, height);
    camera.updateProjectionMatrix();
    camera.updateMatrixWorld();

    figure.focus = focus;
    lift.intensity = 0.7 * focus;
    const away = (1 - Math.cos(Math.atan2(dir[0], dir[2]) - keyHeading)) / 2;
    fill.intensity = 1.8 * away * away;
    fill.position.set(view.look[0] + dir[0] * 9, view.look[1] + dir[1] * 9 + 3, view.look[2] + dir[2] * 9);
    fill.target.position.set(view.look[0], view.look[1], view.look[2]);
    composer.render();
    drawMarks(cover, dt);

    const where = `${explode.toFixed(3)} ${turn.toFixed(3)} ${tilt.toFixed(3)} ${zoom.toFixed(3)}`;
    if (canvas.dataset.view !== where) canvas.dataset.view = where;
    frames++;
    if (now - fpsSince >= 1000) {
      canvas.dataset.fps = String(Math.round((frames * 1000) / (now - fpsSince)));
      frames = 0;
      fpsSince = now;
    }
  }
  raf = requestAnimationFrame(draw);

  return {
    set(next): void {
      explodeTarget = clamp01(next.explode);
      const id = partById(next.part)?.id ?? null;
      if (id !== picked) {
        layer(picked, false);
        picked = id;
        layer(picked, true);
        canvas.dataset.part = picked ?? "";
        // a newly picked part is what a zoomed picture heads for
        if (picked) at = null;
        if (!next.stand && aim(picked)) tell();
      }
      if (next.stand) {
        // the page says where to stand: go the short way round. With nothing
        // picked any longer, where the view was before a part turned it is forgotten
        if (!picked) stood = null;
        turn -= 2 * Math.PI * Math.round((turn - next.stand.turn) / (2 * Math.PI));
        turnTarget = next.stand.turn;
        tiltTarget = next.stand.tilt;
        zoomTarget = clampZoom(next.stand.zoom, narrow());
        at = next.stand.at;
      }
      if (next.hover !== undefined) hovered = next.hover;
    },
    zoom(steps: number): void {
      zoomAbout(zoomBy(zoomTarget, steps, narrow()));
      tell();
    },
    work(next: Working): void {
      working = next;
    },
    dispose(): void {
      alive = false;
      cancelAnimationFrame(raf);
      observer.disconnect();
      canvas.removeEventListener("pointerleave", onLeave);
      for (const el of [canvas, overlay]) {
        el.removeEventListener("pointerdown", onDown);
        el.removeEventListener("pointermove", onMove);
        el.removeEventListener("pointerup", onUp);
        el.removeEventListener("pointercancel", onUp);
        el.removeEventListener("wheel", onWheel);
        for (const what of GESTURES) el.removeEventListener(what, onGesture);
      }
      overlay.replaceChildren();
      figure.dispose();
      composer.dispose();
      root.traverse((o) => {
        const mesh = o as THREE.Mesh;
        if (mesh.isMesh) mesh.geometry.dispose();
      });
      for (const mat of kit.boards.values()) {
        mat.map?.dispose();
        mat.bumpMap?.dispose();
        mat.dispose();
      }
      for (const mat of Object.values(m)) mat.dispose();
      for (const thing of owned) thing.dispose();
      renderer.dispose();
    },
  };
}
