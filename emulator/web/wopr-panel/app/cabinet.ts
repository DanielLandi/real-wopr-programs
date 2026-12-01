// The machine in its room, drawn with three.js: the cabinet model, its lamps
// stepping, the readout in the tower window, and a camera that drifts a little
// at the film's three-quarter view and can be dragged to look around.
//
// Nothing here casts light at run time. The room's light was path-traced when
// the model was built and is carried in textures: the room arrives with its
// lit colour baked in, and the cabinet with a light map (light only) that its
// paint multiplies. What moves is cheap: the lamps, the readout, the camera.
//
// Browser only (page.tsx imports it dynamically). What the lamps and the
// readout show is decided by the pure modules beside this one (lamps.ts,
// readout.ts); this file puts their answers on the model.

import * as THREE from "three";
import { EffectComposer } from "three/examples/jsm/postprocessing/EffectComposer.js";
import { OutputPass } from "three/examples/jsm/postprocessing/OutputPass.js";
import { RenderPass } from "three/examples/jsm/postprocessing/RenderPass.js";
import { ShaderPass } from "three/examples/jsm/postprocessing/ShaderPass.js";
import { UnrealBloomPass } from "three/examples/jsm/postprocessing/UnrealBloomPass.js";
import { GLTFLoader } from "three/examples/jsm/loaders/GLTFLoader.js";
import { MeshoptDecoder } from "three/examples/jsm/libs/meshopt_decoder.module.js";
import { LAMP_COLOURS, LAMP_COLS, LAMP_COUNT, LAMP_ROWS } from "./lampdata.ts";
import { lampLit, stepMs } from "./lamps.ts";
import { bits } from "./lockin.ts";
import { COLS, ROWS, draw, lit as readoutLit, resolved, type Readout } from "./readout.ts";

/** What the page tells the machine to show. */
export interface CabinetState {
  defcon: number;
  aborted: boolean;
  /** Lamp agitation, percent (lockin.ts `agitation`). */
  density: number;
  /** The lamps hold the step they are on. */
  still: boolean;
  /** What the readout shows, without the fast-changing parts. */
  readout: Exclude<Readout, { view: "code" }> | { view: "code"; locked: number };
  /** 0 the whole machine, 1 the readout filling the frame. */
  view: number;
}

/** Where the model's files are served from. */
export interface CabinetFiles {
  /** The cabinet: body and lamps (wopr.glb). */
  model: string;
  /** The room around it, lit colour baked in (room.glb). */
  room: string;
  /** The room's light on the cabinet (wopr-light.webp). */
  light: string;
}

// The baked textures are stored at half their brightness so that the brightest
// surfaces fit in 8 bits (WEB_ROOM_SCALE, WEB_LIGHT_SCALE in build_wopr.py).
// A lit ceiling panel is far brighter than a screen can show. Mirrored in the
// cabinet's paint it keeps that brightness; seen directly it is held down so
// its glow does not veil the room.
const PANEL_MIRRORED = 14;
const PANEL_SEEN = 2.5;
const ROOM_GAIN = 1 / 0.5;
const LIGHT_GAIN = 1 / 0.5;
// The renders' exposure (+0.35 stops), so the page matches them.
const EXPOSURE = Math.pow(2, 0.35);
// The renders are graded with Blender's "AgX - Medium High Contrast" look,
// which three.js does not carry. A power curve on the finished picture comes
// close: measured against the renders, it puts walls, floor and paint within
// a few levels of them.
const GRADE = 1.26;
// And a film print is never as clean as a render: a little grain that changes
// every frame, and the corners of the frame a little darker than its middle.
const GRAIN = 0.022;
const VIGNETTE = 0.16;
const GRADE_PASS = {
  uniforms: { tDiffuse: { value: null }, power: { value: GRADE }, frame: { value: 0 } },
  vertexShader: `
    varying vec2 vUv;
    void main() {
      vUv = uv;
      gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
    }`,
  fragmentShader: `
    uniform sampler2D tDiffuse;
    uniform float power;
    uniform float frame;
    varying vec2 vUv;
    float hash(vec2 p) {
      vec3 q = fract(vec3(p.xyx) * 0.1031);
      q += dot(q, q.yzx + 33.33);
      return fract((q.x + q.y) * q.z);
    }
    void main() {
      vec4 c = texture2D(tDiffuse, vUv);
      vec3 graded = pow(max(c.rgb, 0.0), vec3(power));
      vec2 off = vUv - 0.5;
      graded *= 1.0 - ${VIGNETTE.toFixed(2)} * smoothstep(0.25, 0.85, length(off) * 1.25);
      // grain shows in the mid-tones and leaves black black
      float luma = dot(graded, vec3(0.299, 0.587, 0.114));
      float grain = hash(gl_FragCoord.xy + vec2(frame * 37.0, frame * 91.0)) - 0.5;
      graded += grain * ${GRAIN.toFixed(3)} * (0.25 + 1.5 * luma * (1.0 - luma));
      gl_FragColor = vec4(graded, c.a);
    }`,
};

export interface Cabinet {
  set(state: CabinetState): void;
  dispose(): void;
}

// The model is built in metres with X along the machine, Y front to back and
// Z up, its front-left foot at the origin. glTF turns that to Y up and
// centres it; `at` converts a model position to the scene.
const HALF_LENGTH = 1.325;
const HALF_DEPTH = 0.76;
export function at(x: number, y: number, z: number): THREE.Vector3 {
  return new THREE.Vector3(x - HALF_LENGTH, z, HALF_DEPTH - y);
}

// The readout stands in the tower window where the model has its LED matrix.
const DISPLAY = { x: 2.03, y: 0.094, z0: 1.0285, w: 0.184 };
const DISPLAY_H = (DISPLAY.w * ROWS) / COLS;
const DISPLAY_CENTRE = at(DISPLAY.x, DISPLAY.y, DISPLAY.z0 + DISPLAY_H / 2);

// Linear RGB of each lamp colour (the model's own values).
const LAMP_RGB: Record<string, [number, number, number]> = {
  r: [1.0, 0.045, 0.02],
  a: [1.0, 0.33, 0.02],
  w: [1.0, 0.5, 0.1],
  g: [0.05, 1.0, 0.12],
  h: [1.0, 0.88, 0.66],
  d: [0, 0, 0],
};
const LAMP_OFF = 0.012; // the tint of an unlit lens
const BOX_MS = 1250; // the readout's box takes this long to draw on
const DISPLAY_STRENGTH = 2.3;

function toSrgb8(v: number): number {
  const c = v <= 0.0031308 ? v * 12.92 : 1.055 * Math.pow(v, 1 / 2.4) - 0.055;
  return Math.round(255 * Math.min(1, Math.max(0, c)));
}

// Camera stations, as (camera, look-at, horizontal field of view in degrees):
// the film's three-quarter view of the whole machine, a closer view of the
// tower with the end of the lamp slot still in frame, and the readout.
const STATIONS = [
  { z: 0.0, cam: at(-1.3, -2.95, 1.3), look: at(1.22, 0.35, 0.7), hfov: 58.7 },
  { z: 0.55, cam: at(1.25, -0.95, 1.12), look: at(1.9, 0.08, 1.05), hfov: 54.4 },
  // aimed a little above the readout, so the lamp clusters beside it are whole
  { z: 1.0, cam: at(2.0, -0.33, 1.12), look: DISPLAY_CENTRE.clone().add(new THREE.Vector3(0, 0.03, 0)), hfov: 54.4 },
];

function smooth(t: number): number {
  return t * t * (3 - 2 * t);
}

function station(z: number): { cam: THREE.Vector3; look: THREE.Vector3; hfov: number } {
  const k = z <= STATIONS[1].z ? 0 : 1;
  const a = STATIONS[k];
  const b = STATIONS[k + 1];
  const t = smooth(Math.min(1, Math.max(0, (z - a.z) / (b.z - a.z))));
  return {
    cam: a.cam.clone().lerp(b.cam, t),
    look: a.look.clone().lerp(b.look, t),
    hfov: a.hfov + (b.hfov - a.hfov) * t,
  };
}

// A hand-held camera never quite holds still: three slow sines per axis.
const WANDER = [
  [[0.19, 0.3, 1.0], [0.43, 2.1, 0.55], [0.71, 4.4, 0.3]],
  [[0.23, 1.7, 1.0], [0.37, 5.2, 0.6], [0.83, 0.9, 0.25]],
  [[0.17, 3.9, 1.0], [0.51, 0.4, 0.5], [0.67, 2.8, 0.3]],
];
function wander(axis: number, seconds: number): number {
  let v = 0;
  for (const [f, phase, w] of WANDER[axis]) v += w * Math.sin(2 * Math.PI * f * 0.35 * seconds + phase);
  return v / 1.85;
}

const DISPLAY_VERTEX = `
varying vec2 vUv;
void main() {
  vUv = uv;
  gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
}`;

// A lit dot per cell with a darker gap around it. Where a dot is less than
// about three pixels across the grid cannot be drawn without beating against
// the screen's own, so the gaps average out instead: a flat field, no moire.
const DISPLAY_FRAGMENT = `
uniform sampler2D dots;
uniform vec3 lit;
uniform vec3 dark;
uniform float strength;
varying vec2 vUv;
void main() {
  vec2 at = vec2(vUv.x, 1.0 - vUv.y); // the grid's first row is the top one
  vec2 cell = at * vec2(${COLS}.0, ${ROWS}.0);
  vec2 f = abs(fract(cell) - 0.5);
  float ink = texture2D(dots, at).r;
  vec3 colour = mix(lit, dark, ink);
  float mx = mix(1.0, 0.10, smoothstep(0.17, 0.42, f.x));
  float my = mix(1.0, 0.14, smoothstep(0.17, 0.42, f.y));
  float blur = smoothstep(0.16, 0.36, max(fwidth(cell.x), fwidth(cell.y)));
  float mask = mix(mx * my, 0.34, blur);
  gl_FragColor = vec4(colour * mask * strength, 1.0);
}`;

export async function mountCabinet(canvas: HTMLCanvasElement, files: CabinetFiles): Promise<Cabinet> {
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: false, powerPreference: "high-performance" });
  renderer.toneMapping = THREE.AgXToneMapping;
  renderer.toneMappingExposure = EXPOSURE;

  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x030404);
  const camera = new THREE.PerspectiveCamera(35, 16 / 9, 0.05, 40);

  // The models are packed (tools/pack-model.mjs): Meshopt geometry, WebP maps.
  const loader = new GLTFLoader();
  loader.setMeshoptDecoder(MeshoptDecoder);
  const [gltf, roomGltf, lightMap] = await Promise.all([
    loader.loadAsync(files.model),
    loader.loadAsync(files.room),
    new THREE.TextureLoader().loadAsync(files.light),
  ]);

  // The room is drawn as it was baked: no lights act on it.
  const owned: { dispose(): void }[] = [];
  const panels: THREE.MeshBasicMaterial[] = [];
  const room = roomGltf.scene;
  room.traverse((node) => {
    const mesh = node as THREE.Mesh;
    if (!mesh.isMesh) return;
    const from = mesh.material as THREE.MeshStandardMaterial;
    let material: THREE.MeshBasicMaterial;
    if (from.name === "room_light") {
      // a lit ceiling panel: bright enough to bloom, and to mirror in the paint
      material = new THREE.MeshBasicMaterial({ color: new THREE.Color().setRGB(0.9, 1.0, 0.93).multiplyScalar(PANEL_MIRRORED) });
      panels.push(material);
    } else {
      material = new THREE.MeshBasicMaterial({ map: from.map, color: new THREE.Color().setScalar(ROOM_GAIN) });
      if (from.map) from.map.anisotropy = renderer.capabilities.getMaxAnisotropy();
    }
    mesh.material = material;
    owned.push(material, mesh.geometry);
    if (from.map) owned.push(from.map);
    from.dispose();
  });
  scene.add(room);

  // The cabinet's gloss mirrors the room: its lit ceiling panels are what the
  // paint and the brushed shelf pick up.
  const pmrem = new THREE.PMREMGenerator(renderer);
  const env = pmrem.fromScene(scene, 0.02, 0.1, 30, { position: at(1.3, 0.7, 1.0) });
  scene.environment = env.texture;
  pmrem.dispose();
  for (const panel of panels) panel.color.multiplyScalar(PANEL_SEEN / PANEL_MIRRORED);

  const model = gltf.scene;
  scene.add(model);
  lightMap.flipY = false; // laid out like the model's own textures
  lightMap.colorSpace = THREE.SRGBColorSpace;
  lightMap.channel = 0;

  // --- lamps: one texel each, rewritten at every step -------------------
  const lampPixels = new Uint8Array(LAMP_COLS * LAMP_ROWS * 4);
  const lampTexture = new THREE.DataTexture(lampPixels, LAMP_COLS, LAMP_ROWS, THREE.RGBAFormat);
  lampTexture.colorSpace = THREE.SRGBColorSpace;
  lampTexture.magFilter = THREE.NearestFilter;
  lampTexture.minFilter = THREE.NearestFilter;
  const lampOn = new Uint8Array(LAMP_COUNT * 3);
  const lampOff = new Uint8Array(LAMP_COUNT * 3);
  for (let i = 0; i < LAMP_COUNT; i++) {
    const rgb = LAMP_RGB[LAMP_COLOURS[i]] ?? LAMP_RGB.d;
    const gain = 0.5 + (bits(i, 0, 3) % 1000) / 2000; // no two bulbs equally bright
    for (let k = 0; k < 3; k++) {
      lampOn[i * 3 + k] = toSrgb8(rgb[k] * gain);
      lampOff[i * 3 + k] = toSrgb8(rgb[k] * LAMP_OFF);
    }
  }

  model.traverse((node) => {
    const mesh = node as THREE.Mesh;
    if (!mesh.isMesh) return;
    const material = mesh.material as THREE.MeshStandardMaterial;
    if (material.name === "wopr_lamps") {
      // The model stacks sixteen lamp patterns down its lamp texture. The page
      // draws its own single pattern, so stretch the lookup to that one.
      const atlas = material.emissiveMap;
      if (atlas) {
        lampTexture.offset.set(atlas.offset.x, atlas.offset.y * 16);
        lampTexture.repeat.set(atlas.repeat.x, atlas.repeat.y * 16);
        atlas.dispose();
      } else {
        lampTexture.repeat.set(1, 16);
      }
      material.emissiveMap = lampTexture;
      material.emissive.setRGB(1, 1, 1);
      material.emissiveIntensity = 4.0;
      material.needsUpdate = true;
    } else {
      // The light map is the diffuse light; the room's reflection supplies
      // only the gloss, so its own diffuse light is switched off.
      material.lightMap = lightMap;
      material.lightMapIntensity = Math.PI * LIGHT_GAIN;
      material.onBeforeCompile = (shader) => {
        shader.fragmentShader = shader.fragmentShader.replace(
          "#include <lights_fragment_maps>",
          THREE.ShaderChunk.lights_fragment_maps.replace(
            "iblIrradiance += getIBLIrradiance( geometryNormal );",
            "",
          ),
        );
      };
      material.needsUpdate = true;
    }
  });

  // --- the readout ------------------------------------------------------
  const dots = new Uint8Array(COLS * ROWS);
  const dotTexture = new THREE.DataTexture(dots, COLS, ROWS, THREE.RedFormat);
  dotTexture.magFilter = THREE.NearestFilter;
  dotTexture.minFilter = THREE.LinearMipmapLinearFilter;
  dotTexture.generateMipmaps = true;
  const displayMaterial = new THREE.ShaderMaterial({
    uniforms: {
      dots: { value: dotTexture },
      lit: { value: new THREE.Vector3(0.07, 0.58, 0.74) },
      dark: { value: new THREE.Vector3(0.003, 0.03, 0.048) },
      strength: { value: 0 },
    },
    vertexShader: DISPLAY_VERTEX,
    fragmentShader: DISPLAY_FRAGMENT,
  });
  const display = new THREE.Group();
  const field = new THREE.Mesh(new THREE.PlaneGeometry(DISPLAY.w, DISPLAY_H), displayMaterial);
  display.add(field);
  const bezelMaterial = new THREE.MeshStandardMaterial({ color: 0x0b0b0c, roughness: 0.4 });
  const rim = 0.009;
  const depth = 0.015;
  for (const [w, h, x, y] of [
    [DISPLAY.w + 2 * rim, rim, 0, DISPLAY_H / 2 + rim / 2],
    [DISPLAY.w + 2 * rim, rim, 0, -DISPLAY_H / 2 - rim / 2],
    [rim, DISPLAY_H, -DISPLAY.w / 2 - rim / 2, 0],
    [rim, DISPLAY_H, DISPLAY.w / 2 + rim / 2, 0],
  ]) {
    const bar = new THREE.Mesh(new THREE.BoxGeometry(w, h, depth), bezelMaterial);
    bar.position.set(x, y, 0.001);
    display.add(bar);
  }
  const back = new THREE.Mesh(
    new THREE.BoxGeometry(DISPLAY.w + 2 * rim, DISPLAY_H + 2 * rim, 0.004),
    bezelMaterial,
  );
  back.position.z = -0.003;
  display.add(back);
  // The pane of glass over it: only its reflection of the room is drawn.
  const glass = new THREE.Mesh(
    new THREE.PlaneGeometry(DISPLAY.w, DISPLAY_H),
    new THREE.MeshStandardMaterial({
      color: 0x000000,
      roughness: 0.45,
      metalness: 0,
      transparent: true,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
      envMapIntensity: 0.8,
    }),
  );
  glass.position.z = 0.005;
  display.add(glass);
  display.position.copy(DISPLAY_CENTRE);
  scene.add(display);
  const displaySpill = new THREE.PointLight(new THREE.Color().setRGB(0.1, 0.6, 0.75), 0.012, 0.5, 2);
  displaySpill.position.copy(at(DISPLAY.x, DISPLAY.y - 0.06, DISPLAY.z0 + DISPLAY_H / 2));
  scene.add(displaySpill);

  // --- drawing ----------------------------------------------------------
  const composer = new EffectComposer(
    renderer,
    new THREE.WebGLRenderTarget(1, 1, { type: THREE.HalfFloatType, samples: 4 }),
  );
  composer.addPass(new RenderPass(scene, camera));
  const bloom = new UnrealBloomPass(new THREE.Vector2(1, 1), 0.42, 0.55, 1.0);
  composer.addPass(bloom);
  composer.addPass(new OutputPass());
  const grade = new ShaderPass(GRADE_PASS);
  composer.addPass(grade);

  let state: CabinetState = {
    defcon: 5,
    aborted: false,
    density: 16,
    still: false,
    readout: { view: "idle" },
    view: 0,
  };
  let zoom = 0; // where the camera is between the stations
  let zoomChosen: number | null = null; // the visitor's own choice, until the scene changes
  let yaw = 0;
  let pitch = 0;
  let yawTarget = 0;
  let pitchTarget = 0;
  const still = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  function resize(): void {
    const w = canvas.clientWidth || 1;
    const h = canvas.clientHeight || 1;
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.setSize(w, h, false);
    composer.setPixelRatio(renderer.getPixelRatio());
    composer.setSize(w, h);
    camera.aspect = w / h;
  }
  const observer = new ResizeObserver(resize);
  observer.observe(canvas);
  resize();

  // Dragging looks around; the wheel or a pinch moves in and out.
  const pointers = new Map<number, { x: number; y: number }>();
  let pinch = 0;
  function onDown(e: PointerEvent): void {
    canvas.setPointerCapture(e.pointerId);
    pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
    pinch = 0;
  }
  function onMove(e: PointerEvent): void {
    const before = pointers.get(e.pointerId);
    if (!before) return;
    pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (pointers.size === 1) {
      const reach = 0.55 - 0.3 * zoom; // less room to swing when close
      yawTarget = Math.max(-reach, Math.min(reach, yawTarget - ((e.clientX - before.x) / canvas.clientWidth) * 1.6));
      pitchTarget = Math.max(-0.1, Math.min(0.3, pitchTarget + ((e.clientY - before.y) / canvas.clientHeight) * 1.0));
    } else if (pointers.size === 2) {
      const [a, b] = [...pointers.values()];
      const apart = Math.hypot(a.x - b.x, a.y - b.y);
      if (pinch > 0) zoomChosen = Math.max(0, Math.min(1, (zoomChosen ?? zoom) + (apart - pinch) / 300));
      pinch = apart;
    }
  }
  function onUp(e: PointerEvent): void {
    pointers.delete(e.pointerId);
    pinch = 0;
  }
  function onWheel(e: WheelEvent): void {
    e.preventDefault();
    zoomChosen = Math.max(0, Math.min(1, (zoomChosen ?? zoom) - e.deltaY / 900));
  }
  canvas.addEventListener("pointerdown", onDown);
  canvas.addEventListener("pointermove", onMove);
  canvas.addEventListener("pointerup", onUp);
  canvas.addEventListener("pointercancel", onUp);
  canvas.addEventListener("wheel", onWheel, { passive: false });

  let step = 0;
  let stepDue = 0;
  let drawnStep = -1;
  let drawnDensity = -1;
  let drawnReadout = "";
  let litSince: number | null = null;
  let codeSince: number | null = null;
  let last = performance.now();
  let frames = 0;
  let fpsSince = last;
  let raf = 0;
  let alive = true;

  function paintLamps(): void {
    let lit = 0;
    for (let i = 0; i < LAMP_COUNT; i++) {
      const on = lampLit(i, step, state.density);
      if (on) lit++;
      const from = on ? lampOn : lampOff;
      lampPixels[i * 4] = from[i * 3];
      lampPixels[i * 4 + 1] = from[i * 3 + 1];
      lampPixels[i * 4 + 2] = from[i * 3 + 2];
      lampPixels[i * 4 + 3] = 255;
    }
    lampTexture.needsUpdate = true;
    canvas.dataset.step = String(step);
    canvas.dataset.lit = String(lit);
  }

  function paintReadout(now: number): void {
    const r = state.readout;
    const on = readoutLit(r);
    if (on && litSince === null) litSince = now;
    if (!on) litSince = null;
    // The box takes a second and a quarter to draw on, in twenty steps.
    const drawn = litSince === null ? 0 : Math.min(1, Math.floor((now - litSince) / (BOX_MS / 20)) / 20);
    const cursor = Math.floor(now / 250);
    // The code resolves a character at a time from when it comes up (after
    // the box, if the readout was dark), up to as many as the feed says.
    if (r.view !== "code") codeSince = null;
    else if (codeSince === null) codeSince = Math.max(now, (litSince ?? now) + BOX_MS);
    const full: Readout =
      r.view === "code"
        ? { ...r, locked: resolved(r.locked, now - (codeSince ?? now)), epoch: Math.floor(now / 50) }
        : r;
    const key = JSON.stringify(full) + cursor + "/" + drawn;
    if (key === drawnReadout) return;
    drawnReadout = key;
    dots.set(draw(full, cursor, drawn));
    for (let i = 0; i < dots.length; i++) dots[i] *= 255;
    dotTexture.needsUpdate = true;
    displayMaterial.uniforms.strength.value = on ? DISPLAY_STRENGTH : 0;
    displaySpill.intensity = on ? 0.012 : 0;
    canvas.dataset.readout = r.view;
    canvas.dataset.locked = full.view === "code" ? String(full.locked) : "";
  }

  function frame(now: number): void {
    if (!alive) return;
    raf = requestAnimationFrame(frame);
    const dt = Math.min(0.1, (now - last) / 1000);
    last = now;

    if (state.still) {
      stepDue = now + stepMs(state.defcon, state.aborted); // and start again from here
    } else if (now >= stepDue) {
      step++;
      // A tab left in the background catches up in one step, not hundreds.
      stepDue = Math.max(stepDue, now - 1000) + stepMs(state.defcon, state.aborted);
    }
    if (step !== drawnStep || state.density !== drawnDensity) {
      drawnStep = step;
      drawnDensity = state.density;
      paintLamps();
    }
    paintReadout(now);

    // Ease toward where the scene, or the visitor, wants the camera. On a
    // tall screen the middle view leaves the readout too small to read, so a
    // running game is watched from closer.
    const tall = camera.aspect < 0.8 && state.view > 0 && state.view < 1;
    const want = zoomChosen ?? (tall ? 0.85 : state.view);
    zoom += (want - zoom) * (1 - Math.exp(-dt / 0.9));
    yaw += (yawTarget - yaw) * (1 - Math.exp(-dt / 0.18));
    pitch += (pitchTarget - pitch) * (1 - Math.exp(-dt / 0.18));
    const s = station(zoom);
    const offset = s.cam.clone().sub(s.look);
    const reach = offset.length();
    const spherical = new THREE.Spherical().setFromVector3(offset);
    spherical.theta += yaw;
    spherical.phi = Math.max(0.35, Math.min(1.5, spherical.phi - pitch));
    const seconds = still ? 0 : now / 1000;
    const sway = 0.004 + 0.006 * reach;
    const cam = new THREE.Vector3().setFromSpherical(spherical).add(s.look);
    cam.x += wander(0, seconds) * sway;
    cam.y += wander(1, seconds) * sway * 0.6;
    cam.z += wander(2, seconds) * sway;
    cam.y = Math.max(0.25, cam.y);
    camera.position.copy(cam);
    camera.lookAt(s.look);
    // Keep the lens's horizontal view on narrow screens, within reason.
    const half = Math.tan(THREE.MathUtils.degToRad(s.hfov / 2));
    const vertical = 2 * Math.atan(half / Math.min(camera.aspect, 16 / 9));
    camera.fov = Math.min(74, THREE.MathUtils.radToDeg(vertical));
    camera.updateProjectionMatrix();
    // Close to, a lamp fills more of the picture and needs less glow.
    bloom.strength = 0.42 - 0.24 * zoom;

    // the grain moves 24 times a second, like the frames it stands in for
    grade.uniforms.frame.value = still ? 0 : Math.floor((now / 1000) * 24) % 1024;
    composer.render();

    frames++;
    if (now - fpsSince >= 1000) {
      canvas.dataset.fps = String(Math.round((frames * 1000) / (now - fpsSince)));
      frames = 0;
      fpsSince = now;
    }
  }
  raf = requestAnimationFrame(frame);

  return {
    set(next: CabinetState): void {
      // A new scene takes the camera back from the visitor.
      if (next.view !== state.view) zoomChosen = null;
      state = next;
    },
    dispose(): void {
      alive = false;
      cancelAnimationFrame(raf);
      observer.disconnect();
      canvas.removeEventListener("pointerdown", onDown);
      canvas.removeEventListener("pointermove", onMove);
      canvas.removeEventListener("pointerup", onUp);
      canvas.removeEventListener("pointercancel", onUp);
      canvas.removeEventListener("wheel", onWheel);
      composer.dispose();
      env.dispose();
      lampTexture.dispose();
      dotTexture.dispose();
      lightMap.dispose();
      for (const thing of owned) thing.dispose();
      renderer.dispose();
    },
  };
}
