// The machine in its room, drawn with three.js: the cabinet model, its lamps
// stepping, the readout in the tower window, and a camera that drifts a little
// at the film's three-quarter view and can be dragged all the way round the
// machine (camera.ts says where it stands).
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
import { Reflector } from "three/examples/jsm/objects/Reflector.js";
import { DISPLAY, DISPLAY_CENTRE as DISPLAY_AT, DISPLAY_H, TILT, at as sceneAt, view } from "./camera.ts";
import { LAMP_COLOURS, LAMP_COLS, LAMP_COUNT, LAMP_ROWS } from "./lampdata.ts";
import { START, lampLit, stepMs, tickClock, type LampMeaning, type Pace } from "./lamps.ts";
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
  /** What the lamps that mean something show (lamps.ts). */
  lamps: LampMeaning;
  /** What the lamps step on; null, a timer by DEFCON (lamps.ts `tickClock`). */
  pace: Pace | null;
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

// The room's glass, in scene metres (x0, x1, y0, y1, z0, z1): the partition
// along the right wall, between its rails, and the double door in the back
// wall. Each pane stands on the room's side of the model's own glass and
// behind its frames (stage_partition_glass and stage_door_glass in the site
// repo's build_wopr.py). The partition's runs on to the front wall, where the
// model leaves the last 0.4 m unglazed and open to the dark.
const GLAZING = [
  [5.06, 5.06, 0.98, 2.32, -4.24, 6.36],
  [2.295, 3.755, 0.22, 2.02, -4.209, -4.209],
];
// How much of the room a pane mirrors seen square-on. Clear glass gives 4 %;
// the model's is dark glass in front of a dark space, and reads as a mirror.
const GLAZING_MIRROR = 0.3;
const GLAZING_SHADER = {
  name: "GlazingShader",
  uniforms: { color: { value: null }, tDiffuse: { value: null }, textureMatrix: { value: null } },
  vertexShader: `
    uniform mat4 textureMatrix;
    varying vec4 vUv;
    varying vec3 vAt;
    varying vec3 vFacing;
    void main() {
      vUv = textureMatrix * vec4(position, 1.0);
      vAt = (modelMatrix * vec4(position, 1.0)).xyz;
      vFacing = normalize(mat3(modelMatrix) * normal);
      gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
    }`,
  fragmentShader: `
    uniform vec3 color;
    uniform sampler2D tDiffuse;
    varying vec4 vUv;
    varying vec3 vAt;
    varying vec3 vFacing;
    void main() {
      vec3 room = texture2DProj(tDiffuse, vUv).rgb;
      // glass mirrors more the more it is seen edge-on
      float edgeOn = 1.0 - abs(dot(normalize(cameraPosition - vAt), vFacing));
      float mirror = ${GLAZING_MIRROR.toFixed(2)} + ${(1 - GLAZING_MIRROR).toFixed(2)} * pow(edgeOn, 5.0);
      gl_FragColor = vec4(room * color * mirror, 1.0);
    }`,
};

/** A model position (camera.ts `at`) as a scene vector. */
function at(x: number, y: number, z: number): THREE.Vector3 {
  return new THREE.Vector3(...sceneAt(x, y, z));
}
const DISPLAY_CENTRE = new THREE.Vector3(...DISPLAY_AT);

// A drag across the whole picture turns the camera half-way round the
// machine, and one from top to bottom tilts it most of the way it can go.
const TURN_PER_WIDTH = Math.PI;
const TILT_PER_HEIGHT = 1.6;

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

  // The room's glazing is baked black: dark glass with nothing behind it.
  // Glass like that mirrors the lit room it is in, so a pane that shows the
  // room's reflection, dimly, stands just in front of each. A pane costs one
  // more drawing of the room, and only while it is in the picture: in one
  // pane's reflection the other is left as the dark glass it was.
  const panes: Reflector[] = [];
  for (const [x0, x1, y0, y1, z0, z1] of GLAZING) {
    const pane = new Reflector(new THREE.PlaneGeometry(x0 === x1 ? z1 - z0 : x1 - x0, y1 - y0), {
      color: 0xdfe8e4, // a little green, as thick glass is
      textureWidth: 1024,
      textureHeight: 512,
      clipBias: 0.003,
      multisample: 0,
      shader: GLAZING_SHADER,
    });
    pane.position.set((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2);
    if (x0 === x1) pane.rotation.y = -Math.PI / 2; // on the right wall, facing into the room
    const reflect = pane.onBeforeRender;
    pane.onBeforeRender = function (...args) {
      const others = panes.filter((other) => other !== pane && other.visible);
      for (const other of others) other.visible = false;
      reflect.apply(pane, args);
      for (const other of others) other.visible = true;
    };
    panes.push(pane);
    owned.push(pane, pane.geometry);
    scene.add(pane);
  }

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
    lamps: { family: null, arsenal: null, eyes: null },
    pace: null,
  };
  let zoom = 0; // where the camera is between the stations
  let zoomChosen: number | null = null; // the visitor's own choice, until the scene changes
  // The visitor's turn round the machine and tilt, kept when the scene moves
  // the camera in or out. The turn has no stop: it counts every time round.
  let turn = 0;
  let tilt = 0;
  let turnTarget = 0;
  let tiltTarget = 0;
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

  // Dragging walks round the machine; the wheel or a pinch moves in and out.
  const pointers = new Map<number, { x: number; y: number }>();
  let pinch = 0;
  function onDown(e: PointerEvent): void {
    canvas.setPointerCapture(e.pointerId);
    pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
    pinch = 0;
    canvas.style.cursor = "grabbing";
  }
  function onMove(e: PointerEvent): void {
    const before = pointers.get(e.pointerId);
    if (!before) return;
    pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (pointers.size === 1) {
      turnTarget -= ((e.clientX - before.x) / canvas.clientWidth) * TURN_PER_WIDTH;
      tiltTarget = Math.max(
        TILT.min,
        Math.min(TILT.max, tiltTarget + ((e.clientY - before.y) / canvas.clientHeight) * TILT_PER_HEIGHT),
      );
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
    if (pointers.size === 0) canvas.style.cursor = "grab";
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

  let clock = START;
  let drawnStep = -1;
  let drawnLamps = "";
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
      const on = lampLit(i, clock.step, state.density, state.lamps);
      if (on) lit++;
      const from = on ? lampOn : lampOff;
      lampPixels[i * 4] = from[i * 3];
      lampPixels[i * 4 + 1] = from[i * 3 + 1];
      lampPixels[i * 4 + 2] = from[i * 3 + 2];
      lampPixels[i * 4 + 3] = 255;
    }
    lampTexture.needsUpdate = true;
    canvas.dataset.step = String(clock.step);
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

    clock = tickClock(clock, now, state.pace, stepMs(state.defcon, state.aborted), state.still);
    const lamps = `${state.density} ${JSON.stringify(state.lamps)}`;
    if (clock.step !== drawnStep || lamps !== drawnLamps) {
      drawnStep = clock.step;
      drawnLamps = lamps;
      paintLamps();
      // what the lamps were told, for whoever is checking the page
      canvas.dataset.lamps = lamps;
    }
    paintReadout(now);

    // Ease toward where the scene, or the visitor, wants the camera. On a
    // tall screen the middle view leaves the readout too small to read, so a
    // running game is watched from closer.
    const tall = camera.aspect < 0.8 && state.view > 0 && state.view < 1;
    const want = zoomChosen ?? (tall ? 0.85 : state.view);
    zoom += (want - zoom) * (1 - Math.exp(-dt / 0.9));
    turn += (turnTarget - turn) * (1 - Math.exp(-dt / 0.18));
    tilt += (tiltTarget - tilt) * (1 - Math.exp(-dt / 0.18));
    const s = view(zoom, turn, tilt);
    const reach = Math.hypot(s.cam[0] - s.look[0], s.cam[1] - s.look[1], s.cam[2] - s.look[2]);
    const seconds = still ? 0 : now / 1000;
    const sway = 0.004 + 0.006 * reach; // a few centimetres: well inside the room camera.ts keeps clear
    camera.position.set(
      s.cam[0] + wander(0, seconds) * sway,
      s.cam[1] + wander(1, seconds) * sway * 0.6,
      s.cam[2] + wander(2, seconds) * sway,
    );
    camera.lookAt(s.look[0], s.look[1], s.look[2]);
    // where the camera is, for whoever is checking the page: zoom, turn, tilt
    const where = `${zoom.toFixed(3)} ${turn.toFixed(3)} ${tilt.toFixed(3)}`;
    if (canvas.dataset.camera !== where) canvas.dataset.camera = where;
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
