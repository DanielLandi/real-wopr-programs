"""build_wopr.py - parametric model of the W.O.P.R. cabinet from WarGames (1983).

Builds the whole scene from an empty file: cabinet, lamp panels (one emissive
mesh driven by a tiny generated atlas texture), lettering, a dark computer-room
stage, cameras, and a looping blink animation. Written for Blender 5.x.

    blender --background --factory-startup --python build_wopr.py -- [options]

    Everything it writes goes under build/ (gitignored).

    (no options)          build, save wopr.blend, export wopr.glb
    --render a,b,c        also render the named views (hero, front, side, detail,
                          tower, back, clay, display) to renders/<view>.png; "all"
                          renders all but display
    --samples N           Cycles samples per pixel (default 200)
    --scale P             resolution percentage (default 100 -> 1920x1080)
    --frame N             animation frame to render (default 1)
    --video drift,film    also render renders/drift.mp4 (the looping camera move)
                          and/or renders/film.mp4 (the film's look at the machine
                          as one unbroken move ending on the countdown display,
                          in a dim room: see film_look);
                          "cuts" renders the same look as four separate cuts
    --video-samples N     samples per pixel for video frames (default 96)
    --video-scale P       resolution percentage for video (default 100)
    --film-size WxH       frame size for film.mp4 alone, e.g. 1280x720
    --display readout     fill the tower window with the countdown readout
                          instead of the lamp panel (default: lamps)
    --wear X              scale all procedural wear; 0 is factory fresh (default 1)
    --no-save             skip writing wopr.blend / wopr.glb
    --web                 also bake the room's light for the web page (web/)

Axes: X = length (left to right seen from the front), Y = depth (front face at
Y = 0, back at Y = D), Z = up, floor at Z = 0. Units are metres.

Every dimension below was read off reference photos (see README.md); none is a
measured value of the real prop.
"""

import argparse
import json
import math
import os
import random
import struct
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
# Everything the script writes goes under build/ (gitignored): wopr.blend,
# wopr.glb, textures/, web/ and renders/.
OUT = os.path.join(HERE, "build")

# --------------------------------------------------------------------------
# Parameters
# --------------------------------------------------------------------------
SEED = 1983

# Overall
L = 2.65            # total length
D = 1.52            # total depth: two mirrored halves of 0.76
PLINTH_H = 0.10     # recessed kick plinth height
PLINTH_IN = 0.05    # plinth inset from the body
BASE_Z1 = 0.72      # top of the lower (hatch) body
BASE_R = 0.14       # plan radius of the base's corners

# Tower (right-hand section with the display window and the lettering)
TOWER_X0 = 1.66
TOWER_X1 = 2.40
TOWER_Y0 = 0.02
TOWER_Z1 = 1.42
TOWER_TOP_R = 0.085    # front-elevation radius of the tower's top corners
TOWER_EDGE_R = 0.045   # roll-over of its front and back edges
TOWER_BOX_OUT = 0.045   # how far the tower's hatch box stands forward of the base
TOWER_BOX_Z1 = 0.75

# Right shoulder (low block beside the tower)
SHOULDER_X1 = 2.62
SHOULDER_Z1 = 1.14

# Lid + light slot (left-hand section)
LID_X0 = 0.13
LID_Y0 = 0.07
LID_Y1 = 0.62
SHELF_Z = 0.775     # top of the aluminium shelf = bottom of the slot
SLOT_Z1 = 0.955     # underside of the lid = top of the slot
LID_Z1 = 1.165
LID_R = 0.08        # plan radius of the lid's free (front-left) corner
PANEL_IN = 0.15     # lamp panel set back from the lid outline
PILLAR_W = 0.26     # solid block closing the slot next to the tower

# Spine: the taller band between the front and rear lids, running the length of
# the left section and rolling down to the base at the left end. The rear lid,
# slot and lamp panel mirror the front ones about the middle of the depth.
SPINE_X0 = 0.03
SPINE_Z1 = 1.30
SPINE_R = 0.18      # elevation radius of its top-left corner

# Hatches (x0, x1) on the base front, plus the tower hatch
HATCH_Z0, HATCH_Z1 = 0.19, 0.66
HATCHES = [(0.19, 0.70), (0.75, 1.26)]
RIVET_PLATE = (1.31, 1.59)
TOWER_HATCH = (1.76, 2.30)
HATCH_RECESS = 0.012
LATCH_R = 0.036      # flange radius of the domed latch knob

# Tower display window
WIN_X0, WIN_X1 = 1.76, 2.30
WIN_Z0, WIN_Z1 = 1.00, 1.25
WIN_FRAME = 0.035       # outer bezel step around the opening
WIN_FRAME_DEPTH = 0.028
WIN_DEPTH = 0.085

# Lettering
FONT_CANDIDATES = [
    "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    "/Library/Fonts/Arial Bold.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
]
TITLE = "WOPR"
SUBTITLE = "War Operation Plan Response"   # set in caps and small caps
TITLE_CAP_H = 0.083
TITLE_W = 0.46
SUB_CAP_H = 0.0205
SUB_W = 0.44
TITLE_BASE_Z = 0.838
SUB_BASE_Z = 0.793

# Slot lamp panel
SMALL_PITCH, SMALL_R = 0.0145, 0.0049
BIG_PITCH, BIG_R = 0.0195, 0.0078
SMALL_COLS, BIG_COLS = 12, 4
BANDS = [  # (height, small rows, big rows) from the top of the slot down
    (0.078, 5, 4),
    (0.039, 2, 2),
    (0.039, 2, 2),
]
BAND_TOP_MARGIN = 0.003
LABEL_H = 0.007

# Lamp atlas / animation
TEX_W = 32
N_FRAMES = 16
HOLD = 4                # scene frames each atlas frame is held for
FPS = 24
EMISSION_STRENGTH = 6.0
WEAR = 1.0              # 0 = factory fresh; 1 = the wear described in the README
PAINT_COAT = 0.30       # weight of the lacquer-like coat over the cabinet paint
PAINT_DUST = 0.06       # the even film of dust on the paint's upward faces
SLOT_GLOW_W = 0.12     # watts per render-only fill light inside the slot
SLOT_GLOW_STEP = 0.14   # spacing of those lights along the panel
LAMP_OFF = 0.012        # residual tint of an unlit lens
LAMP_RENDER_LEVELS = 2  # subdivision of the lamp lenses in renders (not in wopr.glb)

COLORS = {              # linear RGB
    "red": (1.0, 0.045, 0.02),
    "amber": (1.0, 0.33, 0.02),
    "warm": (1.0, 0.50, 0.10),
    "green": (0.05, 1.0, 0.12),
    "white": (1.0, 0.88, 0.66),
    "dead": (0.0, 0.0, 0.0),
}

# Tower window content. "lamps" is what every film frame of the window shows.
# "readout" swaps in a dot-matrix panel in the style of the film's countdown
# insert (see README: the film never shows where that display sits).
TOWER_DISPLAY = "lamps"
READOUT_LINES = ["GAME", "TIME REMAINING", "14 HRS", "10 MIN  09 SEC"]
READOUT_DOTS = (240, 112)       # dot field, columns x rows
READOUT_ROWS = (12, 34, 62, 86)  # top dot row of each text line
READOUT_STRENGTH = 1.1
# The same readout as the film shows it, measured on a frame of its insert: a
# coarse field of 131 x 67 separate dots carrying a video picture that does not
# line up with them. A character cell is 7 picture elements, 8 dot columns, so a
# stroke is 1.14 columns wide and lands on one column or straddles two. The
# ruled box is 3 columns and 5 rows in from the edges; the four lines start on
# these dot rows.
DISPLAY_DOTS = (131, 67)
DISPLAY_BOX = (3, 5)
DISPLAY_ROWS = (11, 21, 34, 45)
DISPLAY_CELL = 8.0
DISPLAY_SMEAR = 0.12            # how far a dark stroke spreads sideways, in dot columns
DISPLAY_CURSORS = (20.0, 38.3, 56.6, 74.9, 93.1, 106.9)    # where the cursor block hops
INSERT_COUNT = (14, 10, 9)      # hours, minutes, seconds on the clock when it appears
INSERT_AT = (40.0, 0.0, 1.5)    # where the insert panel stands, far outside the room
# The readout as a display on the machine, for the continuous move (film.mp4).
# No film frame shows where it sits; it takes the place of the LED matrix in the
# middle of the tower window, between the two lamp clusters (see README).
DISPLAY_W = 0.184               # lit field width; height follows the dot field
DISPLAY_ZC = 1.085              # height of the field's centre
DISPLAY_BEZEL = 0.009
DISPLAY_COUNT = (14, 10, 21)    # hours, minutes, seconds on the clock when the move starts
DISPLAY_ON = (0.10, 0.60, 0.76)     # a lit dot's core, linear RGB: the film's light cyan
DISPLAY_OFF = (0.004, 0.050, 0.085)  # an unlit dot: dark teal, not black
DISPLAY_STRENGTH = 1.2
# How the light falls off round a dot: (floor between columns, floor between
# rows), then for each axis (where the dot ends, where its core ends), measured
# from the cell's centre. The film's columns stand apart more than its rows.
DISPLAY_GAPS = (0.10, 0.45)
DISPLAY_DOT = ((0.36, 0.10), (0.50, 0.22))
# The same module in wopr.glb (build_web_display), shaped for the web page's
# readout, which is a grid of 256 x 144 dots (../app/readout.ts COLS, ROWS): as
# wide as the film's, a little taller.
WEB_DISPLAY_DOTS = (256, 144)

# The room: x0, x1, y0, y1, ceiling height. The machine stands at x 0..L, y 0..D.
ROOM = (-3.6, 6.4, -5.6, 5.0, 3.0)
# Ceiling troffers (2 ft x 4 ft): x, y, emission strength. 0 = switched off.
TROFFERS = [
    (-2.3, -4.2, 0.0), (0.3, -4.2, 4.0), (2.9, -4.2, 0.0), (5.3, -4.2, 0.0),
    (-2.3, -1.8, 0.0), (0.3, -1.8, 30.0), (2.9, -1.8, 4.0), (5.3, -1.8, 0.0),
    (-2.3, 0.7, 4.0), (0.3, 0.7, 0.0), (2.9, 0.7, 0.0), (5.3, 0.7, 0.0),
    (-2.3, 3.3, 0.0), (0.3, 3.3, 13.0), (2.9, 3.3, 0.0), (5.3, 3.3, 9.0),
]
# The machine's right end faces the dark glazed partition, where no troffer is
# lit, and was left a near-black slab. A real room's floor and walls would send
# some of the light back onto it: a wide, dim fill standing at the partition
# does that here (watts; centre x, y, z; width along the wall, height). It is
# never seen or mirrored, and film_look switches it off.
ROOM_FILL_W = 24.0
ROOM_FILL = (6.1, 0.76, 1.3, 4.0, 1.6)

# The room as film.mp4 shows it (film_look): dim, the machine in a pool of light
# from one downlight above its front, the war room glowing violet through the
# glazed partition. Strength of each lit troffer by its index in TROFFERS.
FILM_TROFFERS = {1: 0.5, 5: 1.3, 6: 0.8, 8: 0.6, 13: 2.0, 15: 1.2}
FILM_KEY_W = 190.0              # watts of the downlight on the machine's front
FILM_PUSH = (7.8, 12.3, 0.45)   # the stop is opened by this much (third) between these seconds
FILM_GLARE = 0.55               # halation starts at this scene brightness (1.0 elsewhere)
FILM_LENS = (1.2, 0.4)          # a lit lamp's brightness at its centre and at its rim
WARROOM_X = 18.0                # how far beyond the partition the big screens hang
WARROOM_GLOW_W = 20.0           # watts of violet light the war room sends in

# Web export: the cabinet's wear is baked into two square JPEGs of this size
BAKE_SIZE = 2048
BAKE_SAMPLES = 12
BAKE_JPEG_QUALITY = 86
BAKE_ROUGH_SCALE = 0.85
# Web page (--web): the room's light is baked too, because a browser cannot
# trace it. The cabinet gets a light map (light only, no paint colour) and the
# room is exported with its lit colour baked in. Both are stored multiplied by
# a fixed factor so that the brightest surfaces fit in 8 bits; the page divides
# by the same numbers (../app/cabinet.ts).
WEB_LIGHT_SCALE = 0.5
WEB_ROOM_SCALE = 0.5
WEB_BAKE_SAMPLES = 1024         # 128 left the light maps blotchy after denoising
WEB_LIGHT_SIZE = 1024
WEB_ROOM_SIZE = 2048
WEB_JPEG_QUALITY = 82

# Render
RES = (1920, 1080)
EXPOSURE = 0.35         # stops, applied in the view transform

# Camera moves are defined in SHOTS, next to build_shot() further down, and the
# film sequence that cuts four of them together in CUTS.
SHOT_PIVOT = (1.245, 0.45)      # what the orbiting moves circle
SHUTTER = 0.6                   # motion-blur shutter for video, in frames

# --------------------------------------------------------------------------
# Scene helpers
# --------------------------------------------------------------------------


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    return scene


def collection(name, scene):
    c = bpy.data.collections.new(name)
    scene.collection.children.link(c)
    return c


def new_obj(name, mesh, coll, mat=None):
    obj = bpy.data.objects.new(name, mesh)
    coll.objects.link(obj)
    if mat is not None:
        mesh.materials.append(mat)
    return obj


def finish(obj, angle=35.0):
    """Smooth-shade, marking as sharp every edge steeper than `angle` degrees."""
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    lim = math.radians(angle)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        if len(e.link_faces) == 2:
            e.smooth = e.calc_face_angle(0.0) <= lim
        else:
            e.smooth = False
    bm.to_mesh(me)
    bm.free()
    me.update()


def _corner_radii(r):
    if isinstance(r, (int, float)):
        return (r, r, r, r)
    return tuple(r)


def loop_pts(x0, x1, y0, y1, radii, seg):
    """Rounded rectangle, CCW seen from +Z, starting at the front-left corner.
    radii = (front-left, front-right, back-right, back-left)."""
    lim = min(x1 - x0, y1 - y0) / 2.0 - 1e-5
    fl, fr, br, bl = [max(1e-4, min(r, lim)) for r in radii]
    corners = [
        (x0 + fl, y0 + fl, fl, 180.0),
        (x1 - fr, y0 + fr, fr, 270.0),
        (x1 - br, y1 - br, br, 0.0),
        (x0 + bl, y1 - bl, bl, 90.0),
    ]
    pts = []
    for cx, cy, r, a0 in corners:
        for k in range(seg + 1):
            a = math.radians(a0 + 90.0 * k / seg)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def rounded_block(name, x0, x1, y0, y1, z0, z1, coll, mat, r=0.004,
                  r_top=0.0, r_bot=0.0, seg=6, vseg=5, plane="XY"):
    """Box with a rounded-rectangle profile (per-corner radii `r`) extruded along
    the third axis, with filleted end edges (`r_bot` at the low end of the
    extrusion, `r_top` at the high end). Built as stacked rings: all quads plus
    two caps.

    plane="XY": profile in plan, extruded up. Corner order front-left,
                front-right, back-right, back-left.
    plane="XZ": profile in front elevation, extruded front to back. Corner
                order bottom-left, bottom-right, top-right, top-left.
    plane="YZ": profile in side elevation, extruded left to right. Corner
                order bottom-front, bottom-back, top-back, top-front."""
    world = (x0, x1, y0, y1, z0, z1)
    if plane == "XZ":
        x0, x1, y0, y1, z0, z1 = world[0], world[1], world[4], world[5], world[2], world[3]
    elif plane == "YZ":
        x0, x1, y0, y1, z0, z1 = world[2], world[3], world[4], world[5], world[0], world[1]
    radii = _corner_radii(r)
    rings = []  # (inset, z)
    if r_bot > 0:
        for k in range(vseg + 1):
            t = math.radians(90.0 * k / vseg)
            rings.append((r_bot * (1 - math.sin(t)), z0 + r_bot * (1 - math.cos(t))))
    else:
        rings.append((0.0, z0))
    if r_top > 0:
        for k in range(vseg + 1):
            t = math.radians(90.0 * (1 - k / vseg))
            rings.append((r_top * (1 - math.sin(t)), z1 - r_top * (1 - math.cos(t))))
    else:
        rings.append((0.0, z1))

    verts, faces = [], []
    n = 4 * (seg + 1)
    for inset, z in rings:
        rr = [max(rc - inset, 8e-4) for rc in radii]
        for px, py in loop_pts(x0 + inset, x1 - inset, y0 + inset, y1 - inset, rr, seg):
            verts.append((px, py, z))
    for i in range(len(rings) - 1):
        a, b = i * n, (i + 1) * n
        for j in range(n):
            k = (j + 1) % n
            faces.append((a + j, a + k, b + k, b + j))
    faces.append(tuple(reversed(range(n))))                       # bottom cap
    top = (len(rings) - 1) * n
    faces.append(tuple(range(top, top + n)))                      # top cap
    if plane == "XZ":      # (a, b, c) -> (a, c, b): a mirror, so flip the winding
        verts = [(a, c, b) for a, b, c in verts]
        faces = [tuple(reversed(f)) for f in faces]
    elif plane == "YZ":    # (a, b, c) -> (c, a, b)
        verts = [(c, a, b) for a, b, c in verts]
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    obj = new_obj(name, me, coll, mat)
    finish(obj)
    return obj


def box(name, x0, x1, y0, y1, z0, z1, coll, mat):
    v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
         (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    f = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    me = bpy.data.meshes.new(name)
    me.from_pydata(v, [], f)
    return new_obj(name, me, coll, mat)


def cut(obj, x0, x1, y0, y1, z0, z1):
    """Boolean-subtract an axis-aligned box from obj (applied immediately)."""
    tmp = bpy.data.collections.new("_cut")
    bpy.context.scene.collection.children.link(tmp)
    cutter = box("_cutter", x0, x1, y0, y1, z0, z1, tmp, None)
    mod = obj.modifiers.new("cut", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.solver = "EXACT"
    mod.object = cutter
    dg = bpy.context.evaluated_depsgraph_get()
    dg.update()
    new_me = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    old = obj.data
    obj.modifiers.remove(mod)
    obj.data = new_me
    new_me.name = old.name
    bpy.data.meshes.remove(old)
    bpy.data.objects.remove(cutter)
    bpy.data.collections.remove(tmp)
    finish(obj)


def lathe_y(name, cx, y_face, cz, out, profile, coll, mat, seg=28, angle=25):
    """Surface of revolution about a Y axis through (cx, cz). `profile` is a
    list of (radius, distance out from y_face); `out` is -1 when the part faces
    the front (-Y) and +1 when it faces the rear. The last ring is capped."""
    verts, faces = [], []
    for rr, d in profile:
        for k in range(seg):
            a = 2 * math.pi * k / seg
            verts.append((cx + rr * math.cos(a), y_face + out * d, cz + rr * math.sin(a)))
    for i in range(len(profile) - 1):
        for k in range(seg):
            j = (k + 1) % seg
            faces.append((i * seg + k, (i + 1) * seg + k, (i + 1) * seg + j, i * seg + j))
    last = (len(profile) - 1) * seg
    faces.append(tuple(reversed(range(last, last + seg))))
    if out > 0:
        faces = [tuple(reversed(f)) for f in faces]
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    obj = new_obj(name, me, coll, mat)
    finish(obj, angle)
    return obj


def disc_y(name, cx, y_face, cz, r, depth, coll, mat, seg=28, bevel=0.003, out=-1):
    """Short cylinder standing `depth` out of a face, with a chamfered rim."""
    return lathe_y(name, cx, y_face, cz, out,
                   [(r, 0.0), (r, depth - bevel), (r - bevel, depth)], coll, mat, seg)


def knob_y(name, cx, y_face, cz, coll, mat, out=-1):
    """Domed latch knob on a flange, as on the film prop's hatches."""
    r = LATCH_R
    prof = [(r, 0.0), (r, 0.003), (r * 0.90, 0.005), (r * 0.80, 0.0055)]
    for k in range(9):
        t = math.radians(90 * k / 8)
        prof.append((r * 0.78 * math.cos(t) + 0.0005, 0.0055 + 0.017 * math.sin(t)))
    return lathe_y(name, cx, y_face, cz, out, prof, coll, mat, seg=32, angle=40)


# --------------------------------------------------------------------------
# Materials
# --------------------------------------------------------------------------


FLAT = {}   # material name -> (colour, roughness, metallic): the unweathered values


def principled(name, color, rough=0.5, metal=0.0, coat=0.0, emission=None, strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Coat Weight"].default_value = coat
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    mat.diffuse_color = (*color, 1.0)
    FLAT[name] = (tuple(color), rough, metal)
    return mat


class Graph:
    """Small helper for wiring a Principled material procedurally. Methods take
    sockets or plain numbers and return output sockets. Every texture offset
    comes from one seeded generator, so the wear is the same on every build."""

    def __init__(self, name, color, rough, metal=0.0, seed=0):
        self.mat = principled(name, color, rough, metal)
        self.nt = self.mat.node_tree
        self.bsdf = next(n for n in self.nt.nodes if n.type == "BSDF_PRINCIPLED")
        self.rng = random.Random(SEED * 1000 + seed)
        self.P = self.node("ShaderNodeTexCoord").outputs["Object"]   # metres
        geom = self.node("ShaderNodeNewGeometry")
        self.N = geom.outputs["Normal"]
        self.px, self.py, self.pz = self.sep(self.P)
        self.nx, self.ny, self.nz = self.sep(self.N)

    def node(self, kind, **props):
        n = self.nt.nodes.new(kind)
        for k, v in props.items():
            setattr(n, k, v)
        return n

    def put(self, sock, val):
        if isinstance(val, bpy.types.NodeSocket):
            self.nt.links.new(val, sock)
        elif isinstance(val, (tuple, list)) and len(val) == 3 and sock.type == "RGBA":
            sock.default_value = (*val, 1.0)
        else:
            sock.default_value = val

    def math(self, op, a, b=None, c=None, clamp=False):
        n = self.node("ShaderNodeMath", operation=op, use_clamp=clamp)
        for i, v in enumerate((a, b, c)):
            if v is not None:
                self.put(n.inputs[i], v)
        return n.outputs[0]

    def add(self, a, b):
        return self.math("ADD", a, b)

    def mul(self, a, b):
        return self.math("MULTIPLY", a, b)

    def madd(self, x, k, c):          # x * k + c
        return self.math("MULTIPLY_ADD", x, k, c)

    def vmath(self, op, a, b=None, scale=None):
        n = self.node("ShaderNodeVectorMath", operation=op)
        self.put(n.inputs[0], a)
        if b is not None:
            self.put(n.inputs[1], b)
        if scale is not None:
            self.put(n.inputs["Scale"], scale)
        return n.outputs["Value"] if op in ("LENGTH", "DOT_PRODUCT", "DISTANCE") else n.outputs[0]

    def sep(self, vec):
        n = self.node("ShaderNodeSeparateXYZ")
        self.put(n.inputs[0], vec)
        return n.outputs[0], n.outputs[1], n.outputs[2]

    def offset(self):
        return tuple(self.rng.uniform(-40.0, 40.0) for _ in range(3))

    def coords(self, scale=(1, 1, 1), rot=(0, 0, 0)):
        """Position, moved by a seeded offset, optionally stretched/rotated."""
        n = self.node("ShaderNodeMapping")
        self.put(n.inputs["Vector"], self.P)
        n.inputs["Location"].default_value = self.offset()
        n.inputs["Rotation"].default_value = rot
        n.inputs["Scale"].default_value = scale
        return n.outputs[0]

    def noise(self, scale, detail=2.0, rough=0.5, distortion=0.0, stretch=(1, 1, 1),
              rot=(0, 0, 0)):
        n = self.node("ShaderNodeTexNoise")
        self.put(n.inputs["Vector"], self.coords(stretch, rot))
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        n.inputs["Distortion"].default_value = distortion
        return n.outputs[0]

    def step(self, x, lo, hi):
        """Smoothstep from 0 at `lo` to 1 at `hi` (lo may be greater than hi)."""
        n = self.node("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        self.put(n.inputs[0], x)
        n.inputs[1].default_value = lo
        n.inputs[2].default_value = hi
        return n.outputs[0]

    def mix(self, fac, a, b):
        n = self.node("ShaderNodeMix", data_type="RGBA")
        self.put(n.inputs[0], fac)
        self.put(n.inputs[6], a)
        self.put(n.inputs[7], b)
        return n.outputs[2]

    def near(self, point, far, close):
        """1 within `close` metres of a point, falling to 0 at `far`."""
        return self.step(self.vmath("DISTANCE", self.P, tuple(point)), far, close)

    def bump(self, height, distance, strength, normal=None):
        n = self.node("ShaderNodeBump")
        self.put(n.inputs["Height"], height)
        n.inputs["Distance"].default_value = distance
        n.inputs["Strength"].default_value = strength
        if normal is not None:
            self.put(n.inputs["Normal"], normal)
        return n.outputs[0]

    def finish(self, color=None, rough=None, normal=None):
        if color is not None:
            self.put(self.bsdf.inputs["Base Color"], color)
        if rough is not None:
            self.put(self.bsdf.inputs["Roughness"], self.math("ADD", rough, 0.0, clamp=True))
        if normal is not None:
            self.put(self.bsdf.inputs["Normal"], normal)
        return self.mat


def paint_material(name, color, rough, anchors, seed):
    """Satin cabinet paint on a machine that is looked after but used every day.
    A lacquer-like coat over a rougher base gives it a photographic highlight,
    and the wear is meant to be seen: paint
    chipped and burnished on edges, dust that thickens toward the spine, a dull
    scuffed band and dark kick marks low on the body, pale scrapes, and greasy
    shine where hands go, at the latches and around the display window."""
    g = Graph(name, color, rough, seed=seed)
    w = WEAR
    c = Vector(color)

    tone = g.noise(2.1, 3)                                   # slow drift in tone
    fine = g.noise(75.0, 2)                                  # gloss break-up
    wipe = g.noise(1.0, 2, stretch=(24, 24, 1.3))            # vertical wipe marks
    blotch = g.noise(6.5, 3, distortion=0.8)
    upright = g.math("SUBTRACT", 1.0, g.math("ABSOLUTE", g.nz))

    # where the edges are: a normal rounded over 5 mm departs from the true one
    # there. One sample per hit is enough for a mask; the pixel samples average it.
    soft = g.node("ShaderNodeBevel", samples=1)
    soft.inputs["Radius"].default_value = 0.005

    # a faint, even film of dust on faces that look up. The film's cabinet is
    # kept clean: its tops read as the same painted metal as its sides, so
    # there are no drifts or clouds here, only a slightly duller top.
    dust = g.mul(g.step(g.nz, 0.80, 0.985), PAINT_DUST * w)

    # edges: where a widely rounded normal departs from the true one
    on_edge = g.step(g.vmath("DOT_PRODUCT", soft.outputs[0], g.N), 0.996, 0.92)
    chips = g.mul(g.mul(on_edge, g.step(g.noise(24.0, 3, distortion=0.6), 0.36, 0.54)), 1.0 * w)
    burnish = g.mul(on_edge, 0.45 * w)

    # hands: around each latch, and around the display window
    hand = None
    for pt in anchors["latches"]:
        m = g.near(pt, 0.22, 0.04)
        hand = m if hand is None else g.math("MAXIMUM", hand, m)
    wx, wz = anchors["window_center"]
    hx, hz = anchors["window_half"]
    dx = g.math("MAXIMUM", g.math("SUBTRACT", g.math("ABSOLUTE", g.math("SUBTRACT", g.px, wx)), hx), 0.0)
    dz = g.math("MAXIMUM", g.math("SUBTRACT", g.math("ABSOLUTE", g.math("SUBTRACT", g.pz, wz)), hz), 0.0)
    around = g.step(g.math("SQRT", g.add(g.mul(dx, dx), g.mul(dz, dz))), 0.20, 0.03)
    on_front = g.step(g.math("ABSOLUTE", g.math("SUBTRACT", g.py, anchors["window_y"])), 0.05, 0.02)
    hand = g.math("MAXIMUM", hand, g.mul(g.mul(around, on_front), 0.8))
    smear = g.step(g.noise(15.0, 3, distortion=1.6), 0.36, 0.66)
    prints = g.step(g.noise(55.0, 2, distortion=2.5), 0.50, 0.72)
    hand = g.mul(g.mul(hand, g.math("MAXIMUM", smear, g.mul(prints, 0.7))), 0.95 * w)

    # low on the body: a dull band where shoes, trolleys and mops reach, dark
    # rubber kick marks, and pale horizontal scrapes
    band = g.mul(g.mul(g.step(g.pz, 0.42, 0.20), upright), g.madd(g.noise(3.0, 3), 0.6, 0.4))
    kicks = g.math("MAXIMUM",
                   g.step(g.noise(1.0, 1, stretch=(7, 7, 95), rot=(0.35, 0, 0)), 0.70, 0.76),
                   g.step(g.noise(1.0, 1, stretch=(9, 9, 120), rot=(-0.25, 0.3, 0)), 0.71, 0.77))
    kicks = g.mul(g.mul(kicks, g.mul(g.step(g.pz, 0.40, 0.14), upright)),
                  g.mul(g.step(g.noise(1.8, 2), 0.34, 0.58), 1.0 * w))
    lines = g.step(g.noise(1.0, 2, stretch=(2.6, 2.6, 170)), 0.655, 0.72)
    scrape = g.mul(g.mul(lines, g.mul(g.step(g.pz, 0.62, 0.20), upright)),
                   g.mul(g.step(g.noise(2.6, 2), 0.40, 0.60), 0.75 * w))
    dull = g.mul(band, 0.85 * w)

    col = g.mix(tone, tuple(c * (1 - 0.09 * w)), tuple(c * (1 + 0.09 * w)))
    col = g.mix(g.mul(blotch, 0.08 * w), col, tuple(c * 0.88))
    col = g.mix(g.mul(dull, 0.6), col, tuple(c * 1.25 + Vector((0.012, 0.012, 0.010))))
    col = g.mix(g.mul(hand, 0.5), col, tuple(c * 0.86))
    col = g.mix(kicks, col, tuple(c * 0.30))
    col = g.mix(scrape, col, tuple(c * 2.0 + Vector((0.03, 0.03, 0.03))))
    col = g.mix(g.mul(burnish, 0.35), col, tuple(c * 1.35))
    col = g.mix(chips, col, (0.27, 0.28, 0.27))                  # primer showing through
    col = g.mix(dust, col, (0.33, 0.32, 0.29))

    r = g.madd(fine, 0.14 * w, rough - 0.07 * w)
    r = g.add(r, g.madd(tone, 0.10 * w, -0.05 * w))
    r = g.add(r, g.madd(wipe, 0.10 * w, -0.05 * w))
    r = g.add(r, g.mul(dust, 0.9))
    r = g.add(r, g.mul(dull, 0.22))
    r = g.add(r, g.mul(scrape, 0.30))
    r = g.add(r, g.mul(kicks, 0.10))
    r = g.add(r, g.mul(hand, -0.22))
    r = g.add(r, g.mul(burnish, -0.12))

    # the coat: glossier where hands polish it, gone where dust or scuffs cover it
    coat = g.math("SUBTRACT", PAINT_COAT, g.mul(g.add(dust, g.add(dull, chips)), PAINT_COAT),
                  clamp=True)
    coat_r = g.madd(fine, 0.16, 0.14)
    coat_r = g.add(coat_r, g.madd(wipe, 0.12, -0.06))
    coat_r = g.add(coat_r, g.mul(hand, -0.10))
    g.put(g.bsdf.inputs["Coat Weight"], coat)
    g.put(g.bsdf.inputs["Coat Roughness"], g.math("ADD", coat_r, 0.0, clamp=True))

    n = g.bump(g.noise(2.4, 2), 0.004, 0.16 * w)                    # panels are not dead flat
    n = g.bump(g.noise(190.0, 2), 0.00025, 0.30 * w, n)             # brushed-on paint
    n = g.bump(chips, 0.0003, 0.6, n)
    g.put(g.bsdf.inputs["Coat Normal"], n)
    return g.finish(col, r, n)


def metal_material(name, color, rough, seed, grain=0.0, scratches=0.0, smudge=0.0, dust=0.0,
                   metal=1.0):
    """Bare metal: optional brushed grain (grooves along X), stray fine
    scratches, greasy smudges and settled dust."""
    g = Graph(name, color, rough, metal, seed=seed)
    w = WEAR
    c = Vector(color)
    r = g.madd(g.noise(55.0, 2), 0.10 * w, rough - 0.05 * w)
    col = g.mix(g.noise(3.0, 3), tuple(c * (1 - 0.06 * w)), tuple(c))
    n = None
    if grain:
        # brushed along X: stretch highlights along Y, toward someone at the slot
        tan = g.node("ShaderNodeTangent", direction_type="RADIAL", axis="X")
        g.put(g.bsdf.inputs["Tangent"], tan.outputs[0])
        g.bsdf.inputs["Anisotropic"].default_value = 0.75
        n = g.bump(g.noise(1.0, 2, stretch=(5, 900, 5)), 0.00010, grain)
    if scratches:
        marks = None
        for k in range(4):
            ang = g.rng.uniform(-1.3, 1.3)
            m = g.step(g.noise(1.0, 1, stretch=(2.0, 420, 2.0), rot=(0, 0, ang)), 0.70, 0.74)
            marks = m if marks is None else g.math("MAXIMUM", marks, m)
        marks = g.mul(g.mul(marks, g.step(g.noise(5.0, 2), 0.35, 0.6)), scratches * w)
        r = g.add(r, g.mul(marks, 0.35))
        col = g.mix(marks, col, tuple(c * 1.12))
        n = g.bump(marks, 0.00008, 0.6, n)
    if smudge:
        sm = g.mul(g.step(g.noise(42.0, 3, distortion=2.0), 0.42, 0.70), smudge * w)
        r = g.add(r, g.mul(sm, 0.30))
        col = g.mix(sm, col, tuple(c * 0.78))
    if dust:
        d = g.mul(g.mul(g.step(g.nz, 0.8, 0.98), g.madd(g.noise(8.0, 3), 0.7, 0.3)), dust * w)
        r = g.add(r, g.mul(d, 0.8))
        col = g.mix(d, col, (0.33, 0.32, 0.30))
    return g.finish(col, r, n)


def lettering_material(name, color, rough, paint, seed):
    """Applied lettering: crisp in the film, so only a little uneven, with a few
    specks where it has lifted."""
    g = Graph(name, color, rough, seed=seed)
    w = WEAR
    c = Vector(color)
    col = g.mix(g.noise(9.0, 3), tuple(c * (1 - 0.10 * w)), tuple(c))
    chips = g.mul(g.step(g.noise(210.0, 2), 0.73, 0.77), 0.35 * w)
    col = g.mix(chips, col, paint)
    return g.finish(col, g.madd(g.noise(60.0, 2), 0.14 * w, rough - 0.07 * w))


def plain_worn(name, color, rough, seed, metal=0.0, scuff=0.0):
    g = Graph(name, color, rough, metal, seed=seed)
    w = WEAR
    c = Vector(color)
    col = g.mix(g.noise(4.0, 3), tuple(c * (1 - 0.12 * w)), tuple(c * (1 + 0.08 * w)))
    r = g.madd(g.noise(40.0, 2), 0.16 * w, rough - 0.08 * w)
    if scuff:
        marks = g.mul(g.mul(g.step(g.noise(1.0, 2, stretch=(3, 3, 140)), 0.66, 0.74),
                            g.step(g.noise(3.0, 2), 0.4, 0.6)), scuff * w)
        col = g.mix(marks, col, (0.20, 0.20, 0.19))
        r = g.add(r, g.mul(marks, 0.3))
        grit = g.mul(g.step(g.pz, 0.06, 0.0), 0.7 * w)          # dirt gathered at the floor
        col = g.mix(grit, col, (0.12, 0.115, 0.10))
        r = g.add(r, g.mul(grit, 0.3))
    return g.finish(col, r)


def make_materials(anchors):
    m = {}
    # Cabinet: dark grey satin paint with a slight green-blue cast.
    paint = (0.085, 0.099, 0.100)
    m["paint"] = paint_material("wopr_paint", paint, 0.40, anchors, 1)
    m["plinth"] = plain_worn("wopr_plinth", (0.014, 0.015, 0.016), 0.55, 2, scuff=1.0)
    m["shelf"] = metal_material("wopr_shelf_aluminium", (0.72, 0.72, 0.73), 0.24, 3, grain=0.35,
                                scratches=0.8, smudge=0.25, dust=0.25)
    m["face"] = plain_worn("wopr_panel_face", (0.40, 0.40, 0.41), 0.5, 4, metal=0.15)
    m["label"] = plain_worn("wopr_label_strip", (0.62, 0.62, 0.60), 0.45, 5, metal=0.6)
    m["dark"] = principled("wopr_dark", (0.008, 0.008, 0.009), rough=0.5)
    m["window"] = plain_worn("wopr_window_panel", (0.018, 0.018, 0.02), 0.45, 6)
    m["chrome"] = metal_material("wopr_chrome", (0.82, 0.82, 0.83), 0.26, 7, smudge=0.9)
    m["letter"] = lettering_material("wopr_lettering", (0.60, 0.61, 0.60), 0.55, paint, 8)
    return m


def wear_anchors():
    """Where hands go: latch centres and the display window."""
    latches = []
    for face, out in ((0.0, -1), (D, 1)):
        latches += [((x0 + x1) / 2, face, HATCH_Z1 - 0.105) for x0, x1 in HATCHES]
        latches.append(((TOWER_HATCH[0] + TOWER_HATCH[1]) / 2, face + out * TOWER_BOX_OUT,
                        HATCH_Z1 - 0.105))
    return dict(
        latches=latches,
        window_center=((WIN_X0 + WIN_X1) / 2, (WIN_Z0 + WIN_Z1) / 2),
        window_half=((WIN_X1 - WIN_X0) / 2 + WIN_FRAME, (WIN_Z1 - WIN_Z0) / 2 + WIN_FRAME),
        window_y=TOWER_Y0)


def srgb(x):
    x = max(0.0, min(1.0, x))
    return 12.92 * x if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055


# --------------------------------------------------------------------------
# Lamps
# --------------------------------------------------------------------------


class Lamps:
    """Accumulates every lamp into one mesh. Each lamp's faces share a single
    UV point: the centre of that lamp's texel in the atlas, so the lit state of
    the whole machine is one small texture."""

    def __init__(self):
        self.verts, self.faces, self.face_lamp = [], [], []
        self.meta = []   # dicts: i, group, color, plus pattern hints

    def _frame(self, facing):
        """(right, up, outward normal) for a viewer looking at the face."""
        if facing == "front":
            return Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, -1, 0))
        if facing == "back":
            return Vector((-1, 0, 0)), Vector((0, 0, 1)), Vector((0, 1, 0))
        if facing == "left":
            return Vector((0, -1, 0)), Vector((0, 0, 1)), Vector((-1, 0, 0))
        raise ValueError(facing)

    def dome(self, pos, facing, r, seg=8, **meta):
        u, v, n = self._frame(facing)
        p = Vector(pos)
        idx = len(self.meta)
        base = len(self.verts)
        for rr, h in ((r, 0.0), (r * 0.72, r * 0.42)):
            for k in range(seg):
                a = 2 * math.pi * k / seg
                self.verts.append(tuple(p + u * rr * math.cos(a) + v * rr * math.sin(a) + n * h))
        self.verts.append(tuple(p + n * r * 0.62))
        for k in range(seg):
            j = (k + 1) % seg
            self.faces.append((base + k, base + j, base + seg + j, base + seg + k))
            self.face_lamp.append(idx)
            self.faces.append((base + seg + k, base + seg + j, base + 2 * seg))
            self.face_lamp.append(idx)
        self.meta.append(dict(i=idx, **meta))
        return idx

    def bar(self, pos, facing, w, h, **meta):
        u, v, n = self._frame(facing)
        p = Vector(pos) + n * 0.0008
        idx = len(self.meta)
        base = len(self.verts)
        for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            self.verts.append(tuple(p + u * su * w / 2 + v * sv * h / 2))
        self.faces.append((base, base + 1, base + 2, base + 3))
        self.face_lamp.append(idx)
        self.meta.append(dict(i=idx, **meta))
        return idx

    @property
    def rows(self):
        return math.ceil(len(self.meta) / TEX_W)

    def uv(self, idx):
        h = self.rows * N_FRAMES
        return ((idx % TEX_W + 0.5) / TEX_W, 1.0 - (idx // TEX_W + 0.5) / h)

    def build(self, coll, mat):
        me = bpy.data.meshes.new("wopr_lamps")
        me.from_pydata(self.verts, [], self.faces)
        uvl = me.uv_layers.new(name="lamp_atlas")
        for poly in me.polygons:
            uv = self.uv(self.face_lamp[poly.index])
            for li in poly.loop_indices:
                uvl.data[li].uv = uv
            poly.use_smooth = True
        obj = new_obj("wopr_lamps", me, coll, mat)
        # The lenses are 8 to 16 sides round, which shows when the camera is
        # close. Renders subdivide them into smooth domes; the mesh itself, and
        # so wopr.glb, keeps the light version. Bars keep their square corners.
        mod = obj.modifiers.new("round_lenses", "SUBSURF")
        mod.levels = 0
        mod.render_levels = LAMP_RENDER_LEVELS
        mod.boundary_smooth = "PRESERVE_CORNERS"
        return obj


def slot_face_lamps(lamps, facing, origin, run, length, n_full, even, coll, mats, tag):
    """Lay lamp modules along one face of a slot panel, starting at the panel's
    outside corner `origin` and running along the unit direction `run`. A
    module is a block of big lamps then a field of small ones, in three bands
    with a label strip under each. `even` spreads n_full modules over the whole
    length; otherwise they keep their natural width and the remainder gets a
    narrower field of small lamps."""
    ox, oy = origin
    nrm = lamps._frame(facing)[2]

    def at(s, z, proud=0.0):
        return (ox + run[0] * s + nrm.x * proud, oy + run[1] * s + nrm.y * proud, z)

    def strip(name, s0, s1, z0, z1, mat, proud=0.0012):
        a, b = at(s0, z0, proud), at(s1, z1, -0.001)
        box(name, min(a[0], b[0]), max(a[0], b[0]), min(a[1], b[1]), max(a[1], b[1]), z0, z1,
            coll, mat)

    big_w = BIG_COLS * BIG_PITCH
    small_w = SMALL_COLS * SMALL_PITCH
    gap = 0.010
    mod_w = length / n_full if even else big_w + small_w + gap + 0.028
    margin = (mod_w - big_w - small_w - gap) / 2
    modules = [(k * mod_w, SMALL_COLS, True) for k in range(n_full)]
    rest = length - n_full * mod_w
    if rest > 4 * SMALL_PITCH + 0.02:   # partial module: small lamps only
        modules.append((n_full * mod_w, int((rest - 0.02) // SMALL_PITCH), False))

    for mi, (s0, cols, has_big) in enumerate(modules):
        if mi > 0:
            strip(f"panel_seam_{tag}_{mi}", s0 - 0.0008, s0 + 0.0008, SHELF_Z, SLOT_Z1,
                  mats["dark"], 0.0006)
        s_big = s0 + margin
        s_small = s_big + big_w + gap if has_big else s0 + (
            (rest if not has_big else mod_w) - cols * SMALL_PITCH) / 2
        z_top = SLOT_Z1 - BAND_TOP_MARGIN
        for bi, (bh, srows, brows) in enumerate(BANDS):
            zc = z_top - bh / 2
            if has_big:
                for r in range(brows):
                    z = zc + (brows - 1) / 2 * BIG_PITCH - r * BIG_PITCH
                    for c in range(BIG_COLS):
                        lamps.dome(at(s_big + (c + 0.5) * BIG_PITCH, z), facing, BIG_R, seg=12,
                                   group="slot_big", color="red", face=tag, module=mi,
                                   band=bi, row=r, col=c)
            for r in range(srows):
                z = zc + (srows - 1) / 2 * SMALL_PITCH - r * SMALL_PITCH
                for c in range(cols):
                    if bi == 0:
                        color = "red" if c >= cols - 2 else "amber"
                    elif bi == 1:
                        color = "red"
                    else:
                        color = "amber" if r == 0 else "red"
                    lamps.dome(at(s_small + (c + 0.5) * SMALL_PITCH, z), facing, SMALL_R,
                               group="slot_small", color=color, face=tag, module=mi,
                               band=bi, row=r, col=c)
            # label strips under the band
            zl1 = z_top - bh - 0.0015
            zl0 = zl1 - (LABEL_H - 0.0035)
            if has_big:
                strip(f"panel_label_{tag}_{mi}_{bi}_b", s_big, s_big + big_w, zl0, zl1,
                      mats["label"])
            strip(f"panel_label_{tag}_{mi}_{bi}_s", s_small, s_small + cols * SMALL_PITCH,
                  zl0, zl1, mats["label"])
            z_top -= bh + LABEL_H


def tower_face_lamps(lamps, y_face):
    cx = (WIN_X0 + WIN_X1) / 2
    cz = (WIN_Z0 + WIN_Z1) / 2
    # the two 4x4 clusters: amber ring, red centre
    pitch, r = 0.026, 0.0092
    for side, ex in (("l", cx - 0.150), ("r", cx + 0.150)):
        for row in range(4):
            for col in range(4):
                inner = row in (1, 2) and col in (1, 2)
                lamps.dome((ex + (col - 1.5) * pitch, y_face, cz + 0.042 + (1.5 - row) * pitch),
                           "front", r, seg=16, group="eye",
                           color="red" if inner else "warm",
                           side=side, row=row, col=col)
    # the centre LED matrix: red dots with one green row
    mp, mr = 0.0135, 0.0036
    for row in range(8):
        for col in range(10):
            lamps.dome((cx + 0.008 + (col - 4.5) * mp, y_face, cz - 0.038 + (3.5 - row) * mp),
                       "front", mr, seg=6, group="matrix",
                       color="green" if row == 3 else "red", row=row, col=col)
    # bar graphs at the edges of the panel, two per side
    for side, bx in (("l", cx - 0.245), ("r", cx + 0.245)):
        for bi, bz in enumerate((cz + 0.062, cz - 0.028)):
            for s in range(6):
                lamps.bar((bx, y_face, bz + (s - 2.5) * 0.0095), "front", 0.013, 0.0065,
                          group="bar", color="white", side=side, bar=bi, seg=s)
    # a row of small dark indicator holes top centre
    for k in range(5):
        lamps.dome((cx + (k - 2) * 0.026, y_face, WIN_Z1 - 0.024), "front", 0.005, seg=6,
                   group="hole", color="dead")


def lamp_states(meta):
    """Deterministic on/off level per lamp for each of N_FRAMES atlas frames.
    Every lamp's sequence has a period dividing N_FRAMES, so the loop is
    seamless."""
    rng = random.Random(SEED)
    states = [[0.0] * len(meta) for _ in range(N_FRAMES)]

    def periodic(p_on, steady=0.45):
        """A lamp sequence: steady, or a square wave of period 2/4/8/16."""
        if rng.random() < steady:
            on = rng.random() < p_on
            return [1.0 if on else 0.0] * N_FRAMES
        period = rng.choice((2, 4, 4, 8, 8, 16, 16))
        duty = max(1, min(period - 1, round(period * min(0.9, max(0.1, rng.gauss(p_on, 0.2))))))
        phase = rng.randrange(period)
        return [1.0 if (f + phase) % period < duty else 0.0 for f in range(N_FRAMES)]

    # Slot lamps: lit in runs along each row, as on the prop.
    rows = {}
    for m in meta:
        if m["group"] in ("slot_small", "slot_big"):
            rows.setdefault((m["group"], m["face"], m["module"], m["band"], m["row"]), []).append(m)
    for key in sorted(rows):
        group, _face, _mod, band, row = key
        cells = sorted(rows[key], key=lambda m: m["col"])
        if group == "slot_big":
            p = (0.82, 0.5, 0.45)[band]
        else:
            first = cells[0]["color"]
            p = {0: 0.17, 1: 0.33, 2: 0.30 if first == "amber" else 0.44}[band]
        prev = rng.random() < p
        for m in cells:
            stay = 0.72 if group == "slot_small" else 0.6
            on_p = min(0.97, p + stay * (1 - p)) if prev else p * (1 - stay)
            if m["color"] == "red" and group == "slot_small" and band == 0:
                on_p = 0.45
            seq = periodic(on_p, steady=0.5)
            prev = seq[0] > 0
            for f in range(N_FRAMES):
                states[f][m["i"]] = seq[f]

    # Tower display.
    walk = {}
    for m in meta:
        g = m["group"]
        if g == "eye":
            seq = periodic(0.5 if m["color"] == "red" else 0.6, steady=0.35)
            for f in range(N_FRAMES):
                states[f][m["i"]] = seq[f]
        elif g == "matrix" and m["color"] == "green":
            for f in range(N_FRAMES):
                states[f][m["i"]] = 0.85
    # matrix: one red dot per column, hopping rows (looping sequence)
    for col in range(10):
        base = [rng.choice((0, 1, 2, 4, 5, 6, 7)) for _ in range(N_FRAMES // 2)]
        walk[col] = base + base
    for side in "lr":
        for bar_i in range(2):
            half = [rng.randint(1, 6) for _ in range(N_FRAMES // 4)]
            walk[(side, bar_i)] = [half[(f // 2) % len(half)] for f in range(N_FRAMES)]
    for m in meta:
        if m["group"] == "matrix" and m["color"] == "red":
            for f in range(N_FRAMES):
                states[f][m["i"]] = 0.9 if walk[m["col"]][f] == m["row"] else 0.0
        elif m["group"] == "bar":
            for f in range(N_FRAMES):
                states[f][m["i"]] = 0.8 if m["seg"] < walk[(m["side"], m["bar"])][f] else 0.0
    return states


FONT_5X7 = {
    " ": "..... ..... ..... ..... ..... ..... .....",
    "A": ".###. #...# #...# ##### #...# #...# #...#",
    "B": "####. #...# #...# ####. #...# #...# ####.",
    "C": ".###. #...# #.... #.... #.... #...# .###.",
    "D": "####. #...# #...# #...# #...# #...# ####.",
    "E": "##### #.... #.... ####. #.... #.... #####",
    "F": "##### #.... #.... ####. #.... #.... #....",
    "G": ".###. #...# #.... #.### #...# #...# .####",
    "H": "#...# #...# #...# ##### #...# #...# #...#",
    "I": ".###. ..#.. ..#.. ..#.. ..#.. ..#.. .###.",
    "J": "..### ...#. ...#. ...#. ...#. #..#. .##..",
    "K": "#...# #..#. #.#.. ##... #.#.. #..#. #...#",
    "L": "#.... #.... #.... #.... #.... #.... #####",
    "M": "#...# ##.## #.#.# #.#.# #...# #...# #...#",
    "N": "#...# ##..# #.#.# #..## #...# #...# #...#",
    "O": ".###. #...# #...# #...# #...# #...# .###.",
    "P": "####. #...# #...# ####. #.... #.... #....",
    "Q": ".###. #...# #...# #...# #.#.# #..#. .##.#",
    "R": "####. #...# #...# ####. #.#.. #..#. #...#",
    "S": ".#### #.... #.... .###. ....# ....# ####.",
    "T": "##### ..#.. ..#.. ..#.. ..#.. ..#.. ..#..",
    "U": "#...# #...# #...# #...# #...# #...# .###.",
    "V": "#...# #...# #...# #...# #...# .#.#. ..#..",
    "W": "#...# #...# #...# #.#.# #.#.# ##.## #...#",
    "X": "#...# #...# .#.#. ..#.. .#.#. #...# #...#",
    "Y": "#...# #...# .#.#. ..#.. ..#.. ..#.. ..#..",
    "Z": "##### ....# ...#. ..#.. .#... #.... #####",
    "0": ".###. #...# #..## #.#.# ##..# #...# .###.",
    "1": "..#.. .##.. ..#.. ..#.. ..#.. ..#.. .###.",
    "2": ".###. #...# ....# ...#. ..#.. .#... #####",
    "3": "##### ...#. ..#.. ...#. ....# #...# .###.",
    "4": "...#. ..##. .#.#. #..#. ##### ...#. ...#.",
    "5": "##### #.... ####. ....# ....# #...# .###.",
    "6": "..##. .#... #.... ####. #...# #...# .###.",
    "7": "##### ....# ...#. ..#.. .#... .#... .#...",
    "8": ".###. #...# #...# .###. #...# #...# .###.",
    "9": ".###. #...# #...# .#### ....# ...#. .##..",
    ":": "..... .##.. .##.. ..... .##.. .##.. .....",
    ".": "..... ..... ..... ..... ..... .##.. .##..",
}


def readout_grid(cols, rows, tops, lines=(), box=(1.0, 1.0), cursor=None):
    """One state of the readout as rows of booleans (True = lit dot): dark
    double-size 5x7 characters on a lit field, inside a ruled box. `box` is how
    much of the box is drawn yet: (top and bottom rules, left to right; side
    rules, top to bottom). `cursor` is the cursor block's left column."""
    lit = [[True] * cols for _ in range(rows)]
    inset = max(5, cols // 40)
    x_end = inset + int((cols - 2 * inset) * box[0])
    for x in range(inset, x_end):
        for y in (inset, inset + 1, rows - inset - 2, rows - inset - 1):
            lit[y][x] = False
    y_end = inset + int((rows - 2 * inset) * box[1])
    for y in range(inset, y_end):
        for x in (inset, inset + 1, cols - inset - 2, cols - inset - 1):
            lit[y][x] = False
    pitch = 16                                              # 10-dot glyph + 6-dot gap
    for text, top in zip(lines, tops):
        x0 = (cols - (len(text) * pitch - 6)) // 2
        for ci, ch in enumerate(text.upper()):
            glyph = FONT_5X7.get(ch, FONT_5X7[" "]).split()
            for gy, row in enumerate(glyph):
                for gx, bit in enumerate(row):
                    if bit == "#":
                        for dy in (0, 1):
                            for dx in (0, 1):
                                lit[top + gy * 2 + dy][x0 + ci * pitch + gx * 2 + dx] = False
    if cursor is not None:
        for y in range(rows - inset - 7, rows - inset - 4):
            for x in range(cursor, cursor + 4):
                lit[y][x] = False
    return lit


def video_grid(lines=(), box=(1.0, 1.0), cursor=None):
    """One state of the film's readout as rows of dot levels (1 = fully lit):
    dark 5x7 characters on a lit field inside a ruled box, as a video picture
    seen through DISPLAY_DOTS. Each dark stroke covers the dots under it by the
    fraction it overlaps them, so some columns go fully dark and others half.
    `box` is how much of the box is drawn yet: (top and bottom rules, left to
    right; side rules, top to bottom). `cursor` is the cursor block's left edge
    in dot columns."""
    cols, rows = DISPLAY_DOTS
    dark = [[0.0] * cols for _ in range(rows)]
    pw = DISPLAY_CELL / 7.0                     # one picture element, in dot columns

    def rect(xa, xb, ya, yb):
        xa, xb = xa - DISPLAY_SMEAR, xb + DISPLAY_SMEAR
        for y in range(max(0, ya), min(rows, yb)):
            row = dark[y]
            for x in range(max(0, math.floor(xa)), min(cols, math.ceil(xb))):
                cover = min(xb, x + 1) - max(xa, x)
                if cover > 0:
                    row[x] = min(1.0, row[x] + cover)

    ix, iy = DISPLAY_BOX
    if box[0] > 0:
        for y in (iy, rows - 1 - iy):
            rect(ix, ix + (cols - 2 * ix) * box[0], y, y + 1)
    if box[1] > 0:
        y_end = iy + round((rows - 2 * iy) * box[1])
        rect(ix, ix + pw, iy, y_end)
        rect(cols - ix - pw, cols - ix, iy, y_end)
    for text, top in zip(lines, DISPLAY_ROWS):
        x0 = (cols - (len(text) * DISPLAY_CELL - 2 * pw)) / 2
        for ci, ch in enumerate(text.upper()):
            cx = x0 + ci * DISPLAY_CELL
            for gy, row in enumerate(FONT_5X7.get(ch, FONT_5X7[" "]).split()):
                for gx, bit in enumerate(row):
                    if bit == "#":
                        rect(cx + gx * pw, cx + (gx + 1) * pw, top + gy, top + gy + 1)
    if cursor is not None:
        rect(cursor, cursor + 2 * pw, rows - iy - 7, rows - iy - 4)
    return [[1.0 - d for d in row] for row in dark]


def dot_gains(cols, rows):
    """No two dots of a real panel are equally bright: a fixed gain per column
    and per dot, and a field a little dimmer toward its edges."""
    rng = random.Random(SEED + 8)
    col_gain = [rng.uniform(0.88, 1.0) for _ in range(cols)]
    out = []
    for y in range(rows):
        v = (y + 0.5) / rows * 2 - 1
        row = []
        for x in range(cols):
            u = (x + 0.5) / cols * 2 - 1
            row.append(col_gain[x] * rng.uniform(0.90, 1.0) * (1.0 - 0.09 * (u * u + v * v)))
        out.append(row)
    return out


def readout_atlas(name, cols, rows, states, on=(0.20, 0.78, 0.80), off=(0.004, 0.020, 0.025),
                  gains=None):
    """Stack readout states top to bottom in one image, one texel per dot;
    state k is shown by shifting V by -k / len(states), as with the lamps. A
    dot's level (True/False or 0..1) blends `off` to `on`; `gains` scales each
    dot the same way in every state."""
    h = rows * len(states)
    img = bpy.data.images.new(name, cols, h, alpha=False)
    px = [0.0] * (cols * h * 4)
    for k, lit in enumerate(states):
        for y in range(rows):
            base = (h - 1 - (k * rows + y)) * cols * 4
            for x in range(cols):
                lv = float(lit[y][x])
                g = gains[y][x] if gains else 1.0
                o = base + x * 4
                px[o:o + 4] = (srgb((off[0] + (on[0] - off[0]) * lv) * g),
                               srgb((off[1] + (on[1] - off[1]) * lv) * g),
                               srgb((off[2] + (on[2] - off[2]) * lv) * g), 1.0)
    img.pixels.foreach_set(px)
    img.update()
    img.pack()
    return img


def readout_panel(name, corners, img, n_states, cols, rows, coll, strength=None,
                  gaps=(0.45, 0.75), dot=(0.46, 0.30)):
    """A quad showing a readout atlas. Returns (object, Mapping node): move the
    mapping's Y location to -k / n_states to show state k. `gaps` is how far the
    light falls between dot columns and between dot rows (1 = no gap); `dot` is
    where, measured from a cell's centre, a dot's edge ends and begins, either
    one pair for both axes or a pair for each."""
    if not isinstance(dot[0], (tuple, list)):
        dot = (dot, dot)
    me = bpy.data.meshes.new(name)
    me.from_pydata(corners, [], [(0, 1, 2, 3)])
    uvl = me.uv_layers.new(name="lamp_atlas")
    dots = me.uv_layers.new(name="dots")
    v0 = 1.0 - 1.0 / n_states
    loops = me.polygons[0].loop_indices
    for li, uv in zip(loops, ((0, v0), (1, v0), (1, 1), (0, 1))):
        uvl.data[li].uv = uv
    for li, uv in zip(loops, ((0, 0), (cols, 0), (cols, rows), (0, rows))):
        dots.data[li].uv = uv
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.01, 0.012, 0.012, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.2
    uv = nt.nodes.new("ShaderNodeUVMap")
    uv.uv_map = "lamp_atlas"
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.name = "readout_state"
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    tex.extension = "REPEAT"
    nt.links.new(uv.outputs["UV"], mapping.inputs["Vector"])
    nt.links.new(mapping.outputs["Vector"], tex.inputs["Vector"])
    # each dot is a lit cell with a dark gap beside it, more marked between columns
    duv = nt.nodes.new("ShaderNodeUVMap")
    duv.uv_map = "dots"
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(duv.outputs["UV"], sep.inputs[0])
    gain = None
    for axis, lo in ((0, gaps[0]), (1, gaps[1])):
        fr = nt.nodes.new("ShaderNodeMath")
        fr.operation = "FRACT"
        nt.links.new(sep.outputs[axis], fr.inputs[0])
        dist = nt.nodes.new("ShaderNodeMath")
        dist.operation = "ABSOLUTE"
        sub = nt.nodes.new("ShaderNodeMath")
        sub.operation = "SUBTRACT"
        nt.links.new(fr.outputs[0], sub.inputs[0])
        sub.inputs[1].default_value = 0.5
        nt.links.new(sub.outputs[0], dist.inputs[0])
        ramp = nt.nodes.new("ShaderNodeMapRange")
        ramp.interpolation_type = "SMOOTHSTEP"
        nt.links.new(dist.outputs[0], ramp.inputs[0])
        ramp.inputs[1].default_value = dot[axis][0]
        ramp.inputs[2].default_value = dot[axis][1]
        ramp.inputs[3].default_value = lo
        ramp.inputs[4].default_value = 1.0
        if gain is None:
            gain = ramp.outputs[0]
        else:
            mul = nt.nodes.new("ShaderNodeMath")
            mul.operation = "MULTIPLY"
            nt.links.new(gain, mul.inputs[0])
            nt.links.new(ramp.outputs[0], mul.inputs[1])
            gain = mul.outputs[0]
    scale = nt.nodes.new("ShaderNodeMath")
    scale.operation = "MULTIPLY"
    nt.links.new(gain, scale.inputs[0])
    scale.inputs[1].default_value = strength or READOUT_STRENGTH * 1.6
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
    nt.links.new(scale.outputs[0], bsdf.inputs["Emission Strength"])
    return new_obj(name, me, coll, mat), mapping


def build_readout(coll, geo):
    """The readout filling the tower window (--display readout): one state."""
    cols, rows = READOUT_DOTS
    img = readout_atlas("wopr_readout", cols, rows,
                        [readout_grid(cols, rows, READOUT_ROWS, READOUT_LINES, cursor=cols - 54)])
    y = geo["y_panel"] - 0.002
    readout_panel("wopr_readout", [(WIN_X0, y, WIN_Z0), (WIN_X1, y, WIN_Z0), (WIN_X1, y, WIN_Z1),
                                   (WIN_X0, y, WIN_Z1)], img, 1, cols, rows, coll)


def insert_states():
    """The film's readout insert as a list of (frame offset, state): an empty
    lit field; the ruled box drawing on, top and bottom rules first and then
    the sides; the four lines appearing; then the seconds counting down while
    the cursor block hops along the bottom."""
    grid = video_grid
    out = [(0, grid(box=(0.0, 0.0)))]
    for k in range(1, 13):
        out.append((9 + k, grid(box=(k / 12, 0.0))))
    for k in range(1, 7):
        out.append((21 + k, grid(box=(1.0, k / 6))))
    hrs, mins, sec = INSERT_COUNT
    def lines(sec_now):
        return ["GAME", "TIME REMAINING", f"{hrs:02d} HRS", f"{mins:02d} MIN  {sec_now:02d} SEC"]
    for n in range(1, 5):                                   # the lines arrive one by one
        out.append((30 + 3 * n, grid(lines=lines(sec)[:n])))
    rng = random.Random(SEED + 5)
    f = 46
    while f < SHOTS["readout"]["frames"]:
        ticks = (f - 46) // FPS
        out.append((f, grid(lines=lines(sec - ticks), cursor=rng.choice(DISPLAY_CURSORS))))
        f += 6
    return out


def build_insert(coll):
    """The readout as the film shows it: on its own, filling the frame. It
    stands well outside the room, in the dark, with its own camera."""
    cols, rows = DISPLAY_DOTS
    states = insert_states()
    img = readout_atlas("wopr_readout_insert", cols, rows, [g for _f, g in states],
                        on=DISPLAY_ON, off=DISPLAY_OFF, gains=dot_gains(cols, rows))
    cx, cy, cz = INSERT_AT
    w = 1.0
    h = w * rows / cols
    _obj, mapping = readout_panel(
        "insert_readout", [(cx - w / 2, cy, cz - h / 2), (cx + w / 2, cy, cz - h / 2),
                           (cx + w / 2, cy, cz + h / 2), (cx - w / 2, cy, cz + h / 2)],
        img, len(states), cols, rows, coll, strength=DISPLAY_STRENGTH * 1.6, gaps=DISPLAY_GAPS,
        dot=DISPLAY_DOT)
    return mapping, states


def glass_material(name, seed):
    """A pane of glass that passes light straight through and mirrors the room
    by its Fresnel term, with smudges and a film of dust: cheap, and it lets
    the display behind it light its surround."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    for n in [n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"]:
        nt.nodes.remove(n)
    rng = random.Random(SEED * 1000 + seed)
    coord = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Location"].default_value = tuple(rng.uniform(-40, 40) for _ in range(3))
    nt.links.new(coord.outputs["Object"], mapping.inputs["Vector"])
    smudge = nt.nodes.new("ShaderNodeTexNoise")
    smudge.inputs["Scale"].default_value = 26.0
    smudge.inputs["Detail"].default_value = 3.0
    smudge.inputs["Distortion"].default_value = 1.8
    nt.links.new(mapping.outputs[0], smudge.inputs["Vector"])
    rough = nt.nodes.new("ShaderNodeMapRange")
    nt.links.new(smudge.outputs[0], rough.inputs[0])
    rough.inputs[1].default_value, rough.inputs[2].default_value = 0.35, 0.75
    rough.inputs[3].default_value, rough.inputs[4].default_value = 0.015, 0.16 * max(WEAR, 0.2)
    clear = nt.nodes.new("ShaderNodeBsdfTransparent")
    clear.inputs["Color"].default_value = (0.93, 0.96, 0.95, 1.0)
    shine = nt.nodes.new("ShaderNodeBsdfGlossy")
    nt.links.new(rough.outputs[0], shine.inputs["Roughness"])
    fresnel = nt.nodes.new("ShaderNodeFresnel")
    fresnel.inputs["IOR"].default_value = 1.6
    mix = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(fresnel.outputs[0], mix.inputs[0])
    nt.links.new(clear.outputs[0], mix.inputs[1])
    nt.links.new(shine.outputs[0], mix.inputs[2])
    dust = nt.nodes.new("ShaderNodeBsdfDiffuse")
    dust.inputs["Color"].default_value = (0.30, 0.30, 0.28, 1.0)
    hazed = nt.nodes.new("ShaderNodeMixShader")
    hazed.inputs[0].default_value = 0.035 * WEAR
    nt.links.new(mix.outputs[0], hazed.inputs[1])
    nt.links.new(dust.outputs[0], hazed.inputs[2])
    nt.links.new(hazed.outputs[0], out.inputs["Surface"])
    return mat


def display_states(n_frames):
    """The display's states through the move as (frame offset, state): the four
    lines, the seconds counting down once a second, and the cursor block
    hopping along the bottom every quarter second."""
    hrs, mins, sec = DISPLAY_COUNT
    rng = random.Random(SEED + 6)
    out = []
    for f in range(0, n_frames, 6):
        now = sec - f // FPS
        lines = ["GAME", "TIME REMAINING", f"{hrs:02d} HRS", f"{mins:02d} MIN  {now:02d} SEC"]
        out.append((f, video_grid(lines, cursor=rng.choice(DISPLAY_CURSORS))))
    return out


def build_display(coll, geo, n_frames):
    """The readout as a display on the machine: a lit dot-matrix field behind a
    pane of glass in a dark bezel, standing where the LED matrix is in the tower
    window. Hidden unless a render asks for it. Returns (objects, Mapping node,
    states)."""
    cols, rows = DISPLAY_DOTS
    states = display_states(n_frames)
    img = readout_atlas("wopr_display", cols, rows, [g for _f, g in states],
                        on=DISPLAY_ON, off=DISPLAY_OFF, gains=dot_gains(cols, rows))
    cx = (WIN_X0 + WIN_X1) / 2
    w, h = DISPLAY_W, DISPLAY_W * rows / cols
    x0, x1, z0, z1 = cx - w / 2, cx + w / 2, DISPLAY_ZC - h / 2, DISPLAY_ZC + h / 2
    yp = geo["y_panel"]
    field, mapping = readout_panel(
        "display_field", [(x0, yp - 0.007, z0), (x1, yp - 0.007, z0), (x1, yp - 0.007, z1),
                          (x0, yp - 0.007, z1)],
        img, len(states), cols, rows, coll, strength=DISPLAY_STRENGTH, gaps=DISPLAY_GAPS,
        dot=DISPLAY_DOT)
    b = DISPLAY_BEZEL
    bezel = Batch("display_bezel", principled("wopr_display_bezel", (0.012, 0.012, 0.013),
                                              rough=0.38))
    bezel.box(x0 - b, x1 + b, yp - 0.006, yp, z0 - b, z1 + b)                 # back
    bezel.box(x0 - b, x0, yp - 0.015, yp - 0.006, z0 - b, z1 + b)             # rim
    bezel.box(x1, x1 + b, yp - 0.015, yp - 0.006, z0 - b, z1 + b)
    bezel.box(x0, x1, yp - 0.015, yp - 0.006, z0 - b, z0)
    bezel.box(x0, x1, yp - 0.015, yp - 0.006, z1, z1 + b)
    objs = [field, bezel.build(coll),
            box("display_glass", x0, x1, yp - 0.0125, yp - 0.0115, z0, z1, coll,
                glass_material("wopr_display_glass", 50))]
    for o in objs:
        o.hide_render = True
    return objs, mapping, states


def show_display(objs, on):
    """Show the display on the tower (and hide the LED matrix plate it covers),
    or put things back."""
    for o in objs:
        o.hide_render = not on
    plate = bpy.data.objects.get("window_matrix_plate")
    if plate is not None:
        plate.hide_render = on


def build_web_display(coll, geo):
    """The readout module as the web page has it (wopr.glb): the film move's
    display in the middle of the tower window, shaped for the page's grid
    (WEB_DISPLAY_DOTS). Its bezel, held by a screw at each corner, is part of
    the cabinet and is baked with it; the lit field and the glass over it are
    nodes of their own in wopr.glb, `readout` and `readout_glass`, which the
    page draws its live readout on. The field's UVs run 0 to 1 across it, v = 1
    at its top. Hidden in renders, which show the LED matrix. Returns
    {"bezel": [objects], "field": object, "glass": object}."""
    cols, rows = WEB_DISPLAY_DOTS
    cx = (WIN_X0 + WIN_X1) / 2
    w, h = DISPLAY_W, DISPLAY_W * rows / cols
    x0, x1, z0, z1 = cx - w / 2, cx + w / 2, DISPLAY_ZC - h / 2, DISPLAY_ZC + h / 2
    yp = geo["y_panel"]
    b = DISPLAY_BEZEL
    bezel_mat = plain_worn("wopr_readout_bezel", (0.012, 0.012, 0.013), 0.38, 51)
    bezel = Batch("readout_bezel", bezel_mat)
    bezel.box(x0 - b, x1 + b, yp - 0.006, yp, z0 - b, z1 + b)                 # back
    bezel.box(x0 - b, x0, yp - 0.015, yp - 0.006, z0 - b, z1 + b)             # rim
    bezel.box(x1, x1 + b, yp - 0.015, yp - 0.006, z0 - b, z1 + b)
    bezel.box(x0, x1, yp - 0.015, yp - 0.006, z0 - b, z0)
    bezel.box(x0, x1, yp - 0.015, yp - 0.006, z1, z1 + b)
    parts = [bezel.build(coll)]
    screw = principled("wopr_readout_screw", (0.06, 0.06, 0.06), rough=0.45, metal=0.7)
    for k, (sx, sz) in enumerate(((x0 - b / 2, z0 - b / 2), (x1 + b / 2, z0 - b / 2),
                                  (x1 + b / 2, z1 + b / 2), (x0 - b / 2, z1 + b / 2))):
        parts.append(disc_y(f"readout_screw_{k}", sx, yp - 0.015, sz, 0.0026, 0.0012, coll,
                            screw, seg=12, bevel=0.0006))

    def quad(name, y, mat):
        me = bpy.data.meshes.new(name)
        me.from_pydata([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], [], [(0, 1, 2, 3)])
        uvl = me.uv_layers.new(name="lamp_atlas")
        for loop, uv in zip(uvl.data, ((0, 0), (1, 0), (1, 1), (0, 1))):
            loop.uv = uv
        return new_obj(name, me, coll, mat)

    field = quad("display_readout", yp - 0.007,
                 principled("wopr_readout_field", DISPLAY_OFF, rough=0.3))
    glass_mat = principled("wopr_readout_glass", (0.0, 0.0, 0.0), rough=0.08)
    glass_mat.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.25
    glass_mat.surface_render_method = "BLENDED"
    glass = quad("display_readout_glass", yp - 0.012, glass_mat)
    for o in parts + [field, glass]:
        o.hide_render = True
    return {"bezel": parts, "field": field, "glass": glass}


def lamp_atlas(lamps):
    """TEX_W x (rows * N_FRAMES) image: frame f occupies rows [f*rows, (f+1)*rows)
    counted from the top. Texel = lamp colour x level, sRGB-encoded."""
    meta = lamps.meta
    states = lamp_states(meta)
    rows = lamps.rows
    h = rows * N_FRAMES
    img = bpy.data.images.new("wopr_lamp_atlas", TEX_W, h, alpha=False)
    px = [0.0] * (TEX_W * h * 4)
    # no two bulbs are equally bright: a fixed gain per lamp (LEDs vary less)
    rng = random.Random(SEED + 3)
    gain = [rng.uniform(0.85, 1.0) if m["group"] in ("matrix", "bar") else rng.uniform(0.5, 1.0)
            for m in meta]
    for f in range(N_FRAMES):
        for m in meta:
            i = m["i"]
            col, row = i % TEX_W, f * rows + i // TEX_W
            y = h - 1 - row
            level = states[f][i] * gain[i]
            c = COLORS[m["color"]]
            o = (y * TEX_W + col) * 4
            for k in range(3):
                px[o + k] = srgb(c[k] * max(level, LAMP_OFF))
            px[o + 3] = 1.0
    img.pixels.foreach_set(px)
    img.update()
    return img, states


def lamp_material(img):
    mat = bpy.data.materials.new("wopr_lamps")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.02, 0.012, 0.01, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.25
    uv = nt.nodes.new("ShaderNodeUVMap")
    uv.uv_map = "lamp_atlas"
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.name = "lamp_frame"
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    tex.extension = "REPEAT"
    nt.links.new(uv.outputs["UV"], mapping.inputs["Vector"])
    nt.links.new(mapping.outputs["Vector"], tex.inputs["Vector"])
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = EMISSION_STRENGTH
    # 1,649 tiny emitters are costly to sample as lights and add little: the
    # render-only fill lights carry their spill. They still show and reflect.
    mat.cycles.emission_sampling = "NONE"
    return mat, mapping


def action_fcurves(idblock):
    """Every F-curve animating a datablock, whichever action layout this
    Blender version uses."""
    ad = idblock.animation_data
    if not ad or not ad.action:
        return []
    act = ad.action
    try:
        return [fc for layer in act.layers for strip in layer.strips
                for bag in strip.channelbags for fc in bag.fcurves]
    except AttributeError:
        return list(act.fcurves)


def hold_keys(idblock, interpolation="CONSTANT"):
    """Set the interpolation of every key on a datablock. Stepped states (lamp
    frames, readout states) must hold their value between keys: an interpolated
    UV offset would land on other lamps' texels."""
    curves = action_fcurves(idblock)
    for fc in curves:
        for kp in fc.keyframe_points:
            kp.interpolation = interpolation
        fc.update()
    return len(curves)


def animate_lamps(scene, mapping, n_frames):
    """Step the atlas one frame every HOLD scene frames (constant keys), repeated
    for as long as the longest shot. The scene's own range is one loop."""
    scene.render.fps = FPS
    scene.frame_start = 1
    scene.frame_end = N_FRAMES * HOLD
    loc = mapping.inputs["Location"]
    for f in range(math.ceil(max(n_frames, N_FRAMES * HOLD) / HOLD)):
        loc.default_value[1] = -(f % N_FRAMES) / N_FRAMES
        loc.keyframe_insert("default_value", index=1, frame=1 + f * HOLD)
    loc.default_value[1] = 0.0
    assert hold_keys(mapping.id_data) > 0, "lamp keys not found"


# --------------------------------------------------------------------------
# Lettering
# --------------------------------------------------------------------------


def load_font():
    for path in FONT_CANDIDATES:
        if os.path.exists(path):
            try:
                return bpy.data.fonts.load(path), path
            except Exception as exc:
                print("WARN: font", path, "failed:", exc)
    return None, "Blender built-in (Bfont)"


def text_mesh(name, body, font, cap_h, width, coll, mat, small_caps=False):
    """Flat text mesh in the XY plane, centred on X, baseline at Y = 0, fitted to
    `width` by letter-spacing."""
    cu = bpy.data.curves.new(name, "FONT")
    cu.body = body
    if font is not None:
        cu.font = font
    cu.align_x = "CENTER"
    cu.align_y = "BOTTOM_BASELINE"
    cu.size = 1.0
    if small_caps:
        cu.small_caps_scale = 0.8
        for fmt in cu.body_format:
            fmt.use_small_caps = True
    tmp = bpy.data.objects.new(name + "_tmp", cu)
    coll.objects.link(tmp)

    def measure():
        dg = bpy.context.evaluated_depsgraph_get()
        dg.update()
        me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
        xs = [v.co.x for v in me.vertices]
        ys = [v.co.y for v in me.vertices]
        return me, max(xs) - min(xs), max(ys)

    # size from the capital height, then spacing from the target width
    me, _w, top = measure()
    bpy.data.meshes.remove(me)
    cu.size = cap_h / top
    cu.space_character = 1.0
    me, w1, _ = measure()
    bpy.data.meshes.remove(me)
    cu.space_character = 2.0
    me, w2, _ = measure()
    bpy.data.meshes.remove(me)
    cu.space_character = max(0.8, 1.0 + (width - w1) / (w2 - w1))
    print(f"TEXT {name}: cap {cap_h:.4f} m, natural width {w1:.3f} m, target {width:.3f} m, "
          f"letter spacing {cu.space_character:.2f}")
    me, w, _ = measure()
    xs = [v.co.x for v in me.vertices]
    shift = -(max(xs) + min(xs)) / 2
    me.transform(Matrix.Translation((shift, 0, 0)))
    bpy.data.objects.remove(tmp)
    bpy.data.curves.remove(cu)
    me.name = name
    obj = new_obj(name, me, coll, mat)
    return obj


def place_text(obj, facing, x, y, z):
    """Stand a flat text mesh up on a cabinet face. (x, y, z) is the centre of
    its baseline."""
    if facing == "front":
        rot = Matrix.Rotation(math.radians(90), 4, "X")
    else:   # left end, outward normal -X
        rot = Matrix.Rotation(math.radians(-90), 4, "Z") @ Matrix.Rotation(math.radians(90), 4, "X")
    obj.data.transform(Matrix.Translation((x, y, z)) @ rot)
    obj.data.update()


# --------------------------------------------------------------------------
# Cabinet
# --------------------------------------------------------------------------


def hatch(name, x0, x1, y_face, out, coll, mats, body):
    """Recessed square access door with a domed latch knob. `out` is -1 on the
    front of the cabinet and +1 on the rear."""
    def span(d0, d1):               # two depths behind the face -> ordered y range
        ya, yb = y_face - out * d0, y_face - out * d1
        return min(ya, yb), max(ya, yb)

    y0, y1 = span(-0.05, HATCH_RECESS)
    cut(body, x0, x1, y0, y1, HATCH_Z0, HATCH_Z1)
    g = 0.004
    y0, y1 = span(HATCH_RECESS - 0.001, HATCH_RECESS + 0.002)
    box(name + "_gap", x0, x1, y0, y1, HATCH_Z0, HATCH_Z1, coll, mats["dark"])
    y0, y1 = span(HATCH_RECESS - 0.006, HATCH_RECESS + 0.004)
    rounded_block(name + "_door", x0 + g, x1 - g, y0, y1, HATCH_Z0 + g, HATCH_Z1 - g, coll,
                  mats["paint"], r=0.002)
    knob_y(name + "_latch", (x0 + x1) / 2, y_face - out * (HATCH_RECESS - 0.006),
           HATCH_Z1 - 0.105, coll, mats["chrome"], out)


def build_cabinet(coll, mats):
    P = mats["paint"]

    def half(name, x0, x1, y0, y1, z0, z1, mat, rear, r=0.004, **kw):
        """A block of the front half, or its mirror image on the rear half."""
        radii = _corner_radii(r)
        if rear:
            y0, y1 = D - y1, D - y0
            radii = (radii[3], radii[2], radii[1], radii[0])
        return rounded_block(name + ("_rear" if rear else ""), x0, x1, y0, y1, z0, z1, coll, mat,
                             r=radii, **kw)

    rounded_block("plinth", PLINTH_IN, L - PLINTH_IN, PLINTH_IN, D - PLINTH_IN, 0.0,
                  PLINTH_H + 0.01, coll, mats["plinth"], r=BASE_R - PLINTH_IN)

    base = rounded_block("base", 0.0, L, 0.0, D, PLINTH_H, BASE_Z1, coll, P, r=BASE_R,
                         r_top=0.035, r_bot=0.012, seg=10)
    px0, px1 = RIVET_PLATE
    for rear, face, out, tag in ((False, 0.0, -1, ""), (True, D, 1, "_rear")):
        for i, (x0, x1) in enumerate(HATCHES):
            hatch(f"hatch_{i + 1}{tag}", x0, x1, face, out, coll, mats, base)
        # blank riveted plate between the hatches and the tower
        half("rivet_plate", px0, px1, -0.003, 0.004, HATCH_Z0 + 0.02, HATCH_Z1 - 0.02, P, rear,
             r=0.0015)
        for ix, rx in enumerate((px0 + 0.035, px1 - 0.035)):
            for iz, rz in enumerate((HATCH_Z0 + 0.06, HATCH_Z1 - 0.06)):
                disc_y(f"rivet_{ix}{iz}{tag}", rx, face + out * 0.003, rz, 0.008, 0.004, coll, P,
                       seg=12, bevel=0.002, out=out)

    # --- light slots, front and rear: neck, shelf, lamp panel, pillar, lid ----
    lid_r = (LID_R, 0.004, 0.004, 0.004)
    panel_x0, panel_y0 = LID_X0 + PANEL_IN, LID_Y0 + PANEL_IN
    panel_x1 = TOWER_X0 - PILLAR_W
    for rear in (False, True):
        half("slot_neck", LID_X0 + 0.018, TOWER_X0, LID_Y0 + 0.018, LID_Y1, BASE_Z1 - 0.01,
             SHELF_Z - 0.008, P, rear, r=(LID_R - 0.018, 0.004, 0.004, 0.004))
        half("slot_shelf", LID_X0, TOWER_X0, LID_Y0, LID_Y1, SHELF_Z - 0.008, SHELF_Z,
             mats["shelf"], rear, r=lid_r, r_top=0.002, vseg=2)
        half("slot_panel", panel_x0, panel_x1 + 0.01, panel_y0, LID_Y1, SHELF_Z - 0.002,
             SLOT_Z1 + 0.002, mats["face"], rear, r=0.0015)
        half("slot_pillar", panel_x1, TOWER_X0, LID_Y0, LID_Y1, SHELF_Z - 0.004, SLOT_Z1 + 0.004,
             P, rear, r=0.004)
        half("slot_ceiling", LID_X0 + 0.014, TOWER_X0, LID_Y0 + 0.014, LID_Y1, SLOT_Z1 - 0.003,
             SLOT_Z1 + 0.003, mats["shelf"], rear, r=(LID_R - 0.014, 0.004, 0.004, 0.004))
        half("lid", LID_X0, TOWER_X0, LID_Y0, LID_Y1, SLOT_Z1, LID_Z1, P, rear, r=lid_r,
             r_top=0.055, r_bot=0.012, seg=10)
        # raised plate on the lid's top
        half("lid_top_plate", LID_X0 + 0.05, TOWER_X0 - 0.03, LID_Y0 + 0.05, LID_Y1 - 0.04,
             LID_Z1 - 0.004, LID_Z1 + 0.004, P, rear, r=(0.035, 0.01, 0.01, 0.01), r_top=0.003,
             vseg=2)

    # --- spine between the lids, rolling over at the left end ----------------
    rounded_block("spine", SPINE_X0, TOWER_X0, LID_Y1, D - LID_Y1, BASE_Z1 - 0.01, SPINE_Z1, coll,
                  P, r=(0.004, 0.004, 0.004, SPINE_R), r_top=0.02, r_bot=0.02, seg=14, vseg=4,
                  plane="XZ")

    # --- tower: a hoop, with rounded top corners and rolled front/back edges ---
    tower = rounded_block("tower", TOWER_X0, TOWER_X1, TOWER_Y0, D - TOWER_Y0, BASE_Z1 - 0.07,
                          TOWER_Z1, coll, P, r=(0.004, 0.004, TOWER_TOP_R, TOWER_TOP_R),
                          r_top=TOWER_EDGE_R, r_bot=TOWER_EDGE_R, seg=12, vseg=6, plane="XZ")
    f = WIN_FRAME
    cut(tower, WIN_X0 - f, WIN_X1 + f, TOWER_Y0 - 0.05, TOWER_Y0 + WIN_FRAME_DEPTH,
        WIN_Z0 - f, WIN_Z1 + f)
    cut(tower, WIN_X0, WIN_X1, TOWER_Y0 - 0.05, TOWER_Y0 + WIN_DEPTH, WIN_Z0, WIN_Z1)
    y_panel = TOWER_Y0 + WIN_DEPTH - 0.004
    box("window_panel", WIN_X0 - 0.002, WIN_X1 + 0.002, y_panel, y_panel + 0.006, WIN_Z0 - 0.002,
        WIN_Z1 + 0.002, coll, mats["window"])
    # raised sub-panel behind the LED matrix
    cx, cz = (WIN_X0 + WIN_X1) / 2, (WIN_Z0 + WIN_Z1) / 2
    if TOWER_DISPLAY == "lamps":
        box("window_matrix_plate", cx + 0.008 - 0.076, cx + 0.008 + 0.076, y_panel - 0.0015,
            y_panel, cz - 0.038 - 0.062, cz - 0.038 + 0.062, coll, mats["dark"])

    # the tower's hatch box stands proud of the body, front and (assumed) rear
    for rear, face, out, tag in ((False, -TOWER_BOX_OUT, -1, ""), (True, D + TOWER_BOX_OUT, 1,
                                                                   "_rear")):
        tbox = half("tower_box", TOWER_X0 - 0.03, TOWER_X1 + 0.03, -TOWER_BOX_OUT, 0.42, PLINTH_H,
                    TOWER_BOX_Z1, P, rear, r=(0.03, 0.03, 0.004, 0.004), r_top=0.025,
                    r_bot=0.012)
        hatch("hatch_tower" + tag, TOWER_HATCH[0], TOWER_HATCH[1], face, out, coll, mats, tbox)

    rounded_block("shoulder", TOWER_X1 - 0.01, SHOULDER_X1, 0.12, D - 0.12, BASE_Z1 - 0.01,
                  SHOULDER_Z1, coll, P, r=(0.004, 0.08, 0.08, 0.004), r_top=0.075, seg=8, vseg=7)

    return dict(panel_x0=panel_x0, panel_x1=panel_x1, panel_y0=panel_y0, y_panel=y_panel)


def build_lamps(coll, mats, geo):
    lamps = Lamps()
    x0, y0 = geo["panel_x0"], geo["panel_y0"]
    front_len = geo["panel_x1"] - x0
    end_len = LID_Y1 - y0
    slot_face_lamps(lamps, "front", (x0, y0), (1, 0), front_len, 4, True, coll, mats, "front")
    slot_face_lamps(lamps, "left", (x0, y0), (0, 1), end_len, 1, False, coll, mats, "end")
    slot_face_lamps(lamps, "back", (x0, D - y0), (1, 0), front_len, 4, True, coll, mats, "rear")
    slot_face_lamps(lamps, "left", (x0, D - y0), (0, -1), end_len, 1, False, coll, mats,
                    "rear_end")
    if TOWER_DISPLAY == "lamps":
        tower_face_lamps(lamps, geo["y_panel"] - 0.0015)
    else:
        build_readout(coll, geo)
    img, states = lamp_atlas(lamps)
    mat, mapping = lamp_material(img)
    obj = lamps.build(coll, mat)
    return lamps, img, mapping, obj, states


def build_lettering(coll, mats):
    font, used = load_font()
    cx = (WIN_X0 + WIN_X1) / 2
    y = TOWER_Y0 - 0.0012
    t = text_mesh("lettering_front_wopr", TITLE, font, TITLE_CAP_H, TITLE_W, coll, mats["letter"])
    place_text(t, "front", cx, y, TITLE_BASE_Z)
    s = text_mesh("lettering_front_sub", SUBTITLE, font, SUB_CAP_H, SUB_W, coll, mats["letter"],
                  small_caps=True)
    place_text(s, "front", cx, y, SUB_BASE_Z)
    # repeated on the left end of the base
    ey, ez = 0.42, 0.535
    t2 = text_mesh("lettering_end_wopr", TITLE, font, TITLE_CAP_H, TITLE_W, coll, mats["letter"])
    place_text(t2, "left", -0.0012, ey, ez)
    s2 = text_mesh("lettering_end_sub", SUBTITLE, font, SUB_CAP_H, SUB_W, coll, mats["letter"],
                   small_caps=True)
    place_text(s2, "left", -0.0012, ey, ez - (TITLE_BASE_Z - SUB_BASE_Z))
    return used


# --------------------------------------------------------------------------
# Stage, lights, cameras
# --------------------------------------------------------------------------


def floor_material():
    """Raised-floor tiles, 2 ft square, in a room that is cleaned but used: each
    tile a slightly different tone, gloss and tilt; grime gathered along the
    joints; duller, darker traffic paths in front of the machine and round its
    left end; a scatter of dark heel and trolley marks."""
    T = 0.6096
    base = (0.40, 0.385, 0.34)
    g = Graph("stage_floor_tiles", base, 0.30, seed=20)
    w = WEAR
    c = Vector(base)
    cell = g.vmath("SCALE", g.P, scale=1.0 / T)
    wn = g.node("ShaderNodeTexWhiteNoise", noise_dimensions="3D")
    g.put(wn.inputs["Vector"], g.vmath("FLOOR", cell))
    per_tile, tile_vec = wn.outputs["Value"], wn.outputs["Color"]
    fx, fy, _ = g.sep(g.vmath("FRACTION", cell))
    ex = g.math("MINIMUM", fx, g.math("SUBTRACT", 1.0, fx))
    ey = g.math("MINIMUM", fy, g.math("SUBTRACT", 1.0, fy))
    edge = g.mul(g.math("MINIMUM", ex, ey), T)                 # metres to the nearest joint
    joint = g.step(edge, 0.0026, 0.0014)
    grime = g.mul(g.mul(g.step(edge, 0.060, 0.0), g.madd(g.noise(8.0, 3), 0.7, 0.3)), 0.8 * w)

    in_front = g.step(g.math("ABSOLUTE", g.math("SUBTRACT", g.py, -1.15)), 1.05, 0.25)
    round_end = g.mul(g.step(g.math("ABSOLUTE", g.math("SUBTRACT", g.px, -1.05)), 0.95, 0.25),
                      g.step(g.py, 2.6, 1.2))
    path = g.mul(g.mul(g.math("MAXIMUM", in_front, round_end), g.madd(g.noise(1.2, 3), 0.7, 0.3)),
                 w)

    marks = None
    for _ in range(4):
        ang = g.rng.uniform(0.0, 3.14)
        m = g.step(g.noise(1.0, 1, stretch=(1.3, 48, 1.0), rot=(0, 0, ang)), 0.755, 0.79)
        marks = m if marks is None else g.math("MAXIMUM", marks, m)
    marks = g.mul(g.mul(marks, g.step(g.noise(0.7, 2), 0.52, 0.68)), 0.6 * w)

    soil = g.noise(0.5, 4)
    col = g.mix(per_tile, tuple(c * (1 - 0.07 * w)), tuple(c * (1 + 0.06 * w)))
    col = g.mix(g.mul(soil, 0.35 * w), col, tuple(c * 0.72))
    col = g.mix(g.mul(path, 0.30), col, tuple(c * 0.70))
    col = g.mix(g.mul(grime, 0.55), col, (0.07, 0.065, 0.06))
    col = g.mix(marks, col, (0.05, 0.05, 0.05))
    col = g.mix(joint, col, (0.035, 0.035, 0.035))

    r = g.madd(per_tile, 0.16 * w, 0.30 - 0.08 * w)
    r = g.add(r, g.madd(g.noise(2.2, 3), 0.16 * w, -0.08 * w))
    r = g.add(r, g.mul(path, 0.22))
    r = g.add(r, g.mul(grime, 0.30))
    r = g.add(r, g.mul(marks, 0.25))
    r = g.add(r, g.mul(joint, 0.4))

    # each tile sits at a very slightly different tilt
    tilt = g.vmath("SCALE", g.vmath("SUBTRACT", tile_vec, (0.5, 0.5, 0.5)), scale=0.012 * w)
    n = g.vmath("NORMALIZE", g.vmath("ADD", g.N, g.vmath("MULTIPLY", tilt, (1.0, 1.0, 0.0))))
    n = g.bump(g.noise(3.0, 3), 0.0015, 0.15 * w, n)
    n = g.bump(joint, 0.0006, 1.0, n)
    return g.finish(col, r, n)


def wall_material(name, along, base=(0.29, 0.33, 0.31)):
    """Painted wall: slow tone drift, faint vertical streaks, panel joints every
    1.22 m along the wall, and a scuffed band at trolley height."""
    g = Graph(name, base, 0.8, seed=21 + (0 if along == "x" else 1))
    w = WEAR
    c = Vector(base)
    col = g.mix(g.noise(0.55, 4), tuple(c * (1 - 0.14 * w)), tuple(c * (1 + 0.10 * w)))
    streak = g.noise(1.0, 2, stretch=(9, 9, 0.35))
    col = g.mix(g.mul(streak, 0.18 * w), col, tuple(c * 0.8))
    u = g.px if along == "x" else g.py
    f = g.math("FRACT", g.math("DIVIDE", u, 1.22))
    seam = g.step(g.math("MINIMUM", f, g.math("SUBTRACT", 1.0, f)), 0.004, 0.0015)
    col = g.mix(seam, col, tuple(c * 0.25))
    band = g.mul(g.mul(g.step(g.math("ABSOLUTE", g.math("SUBTRACT", g.pz, 0.85)), 0.10, 0.02),
                       g.step(g.noise(2.0, 3), 0.45, 0.7)), 0.5 * w)
    col = g.mix(band, col, tuple(c * 0.72))
    r = g.madd(g.noise(12.0, 2), 0.2 * w, 0.75 - 0.1 * w)
    return g.finish(col, r, g.bump(g.noise(120.0, 2), 0.0004, 0.4))


def rack_material(name, color, seed):
    """Background equipment cabinet: tone drift, dust on top, handling sheen."""
    g = Graph(name, color, 0.45, seed=seed)
    w = WEAR
    c = Vector(color)
    col = g.mix(g.noise(1.4, 3), tuple(c * (1 - 0.18 * w)), tuple(c * (1 + 0.15 * w)))
    dust = g.mul(g.step(g.nz, 0.8, 0.98), 0.35 * w)
    col = g.mix(dust, col, (0.25, 0.25, 0.24))
    low = g.mul(g.mul(g.step(g.pz, 0.45, 0.05), g.step(g.noise(4.0, 3), 0.4, 0.7)), 0.4 * w)
    col = g.mix(low, col, tuple(c * 1.6 + Vector((0.01, 0.01, 0.01))))
    r = g.madd(g.noise(30.0, 2), 0.2 * w, 0.45 - 0.1 * w)
    r = g.add(r, g.mul(dust, 0.9))
    n = g.bump(g.noise(1.8, 2), 0.004, 0.12 * w)
    return g.finish(col, r, n)


class Batch:
    """Many boxes and tubes gathered into one mesh, for room dressing."""

    def __init__(self, name, mat):
        self.name, self.mat = name, mat
        self.verts, self.faces = [], []

    def box(self, x0, x1, y0, y1, z0, z1, turn=0.0, pivot=None):
        """Axis-aligned box, optionally turned `turn` radians about a vertical
        axis through `pivot` (default: its own centre)."""
        px, py = pivot or ((x0 + x1) / 2, (y0 + y1) / 2)
        c, sn = math.cos(turn), math.sin(turn)
        base = len(self.verts)
        for z in (z0, z1):
            for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1)):
                dx, dy = x - px, y - py
                self.verts.append((px + dx * c - dy * sn, py + dx * sn + dy * c, z))
        for f in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6),
                  (3, 0, 4, 7)):
            self.faces.append(tuple(base + i for i in f))

    def tube(self, p0, p1, r, seg=12):
        p0, p1 = Vector(p0), Vector(p1)
        axis = (p1 - p0).normalized()
        side = axis.cross(Vector((0, 0, 1)))
        if side.length < 1e-4:
            side = Vector((1, 0, 0))
        side.normalize()
        up = side.cross(axis)
        base = len(self.verts)
        for p in (p0, p1):
            for k in range(seg):
                a = 2 * math.pi * k / seg
                self.verts.append(tuple(p + (side * math.cos(a) + up * math.sin(a)) * r))
        for k in range(seg):
            j = (k + 1) % seg
            self.faces.append((base + k, base + j, base + seg + j, base + seg + k))
        self.faces.append(tuple(base + k for k in reversed(range(seg))))
        self.faces.append(tuple(base + seg + k for k in range(seg)))

    def build(self, coll, smooth=False):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.verts, [], self.faces)
        obj = new_obj(self.name, me, coll, self.mat)
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        if smooth:
            finish(obj, 40)
        return obj


def emitter(name, color, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.8, 0.8, 0.8, 1.0)
    bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def unlit_emitter(name, color, strength):
    """A glow that is seen and mirrored but not sampled as a light: for small or
    distant things whose own light on the room is stood in for elsewhere."""
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = principled(name, (0.0, 0.0, 0.0), rough=0.6, emission=color, strength=strength)
        mat.cycles.emission_sampling = "NONE"
    return mat


def ceiling_material():
    """Suspended acoustic tiles in a 2 ft grid, a little stained."""
    base = (0.50, 0.50, 0.47)
    g = Graph("stage_ceiling", base, 0.9, seed=40)
    c = Vector(base)
    col = g.mix(g.noise(0.8, 4), tuple(c * 0.86), tuple(c))
    line = None
    for u in (g.px, g.py):
        f = g.math("FRACT", g.math("DIVIDE", u, 0.6096))
        m = g.step(g.math("MINIMUM", f, g.math("SUBTRACT", 1.0, f)), 0.022, 0.012)
        line = m if line is None else g.math("MAXIMUM", line, m)
    col = g.mix(line, col, (0.62, 0.62, 0.60))
    speck = g.step(g.noise(260.0, 1), 0.62, 0.70)
    col = g.mix(g.mul(speck, 0.35), col, tuple(c * 0.55))
    return g.finish(col, None, g.bump(line, 0.004, 1.0))


def paper_material():
    """Fanfold printout: off-white with pale green bars."""
    g = Graph("prop_paper", (0.72, 0.72, 0.66), 0.6, seed=41)
    f = g.math("FRACT", g.math("DIVIDE", g.py, 0.0254))
    bars = g.step(g.math("ABSOLUTE", g.math("SUBTRACT", f, 0.5)), 0.20, 0.25)
    col = g.mix(bars, (0.72, 0.72, 0.66), (0.55, 0.68, 0.56))
    col = g.mix(g.mul(g.noise(14.0, 3), 0.35), col, (0.55, 0.55, 0.50))
    ink = g.step(g.noise(1.0, 1, stretch=(160, 55, 1)), 0.62, 0.70)
    col = g.mix(g.mul(ink, 0.55), col, (0.10, 0.10, 0.12))
    return g.finish(col, None)


def rack_row(coll, tag, length, mats, rng, turn, origin, film=None):
    """A row of equipment cabinets built along local X with their fronts on the
    local -Y side, then turned about Z and moved to `origin`. `film` is the
    collection that takes their indicator lamps, which only film.mp4 shows."""
    blue, grey, trim = mats
    objs = []
    lamp_rng = random.Random(f"{SEED} rack lamps {tag}")     # not `rng`: the room must not move
    lamps = {c: Batch(f"film_rack_lamps_{tag}_{c}", unlit_emitter(f"film_rack_lamp_{c}", col, 9.0))
             for c, col in (("red", (1.0, 0.05, 0.02)), ("amber", (1.0, 0.36, 0.03)),
                            ("green", (0.08, 1.0, 0.18)))} if film else {}
    x = 0.0
    while x < length - 0.6:
        w = rng.choice((0.72, 0.72, 0.9, 1.2))
        hgt = rng.choice((1.75, 1.75, 1.9))
        x1 = x + w - 0.03
        name = f"stage_rack_{tag}_{len(objs)}"
        objs.append(rounded_block(name, x, x1, 0.0, 0.8, 0.06, hgt, coll,
                                  blue if rng.random() < 0.7 else grey, r=0.02, r_top=0.02))
        # kick space, a door joint and a vent slot, so the cabinets are not blank boxes
        objs.append(box(name + "_kick", x + 0.03, x1 - 0.03, 0.03, 0.77, 0.0, 0.07, coll, trim))
        seam = x + (x1 - x) * (0.5 if w > 0.8 else rng.choice((0.0, 0.5)))
        if seam > x:
            objs.append(box(name + "_joint", seam - 0.003, seam + 0.003, -0.002, 0.01, 0.12,
                            hgt - 0.06, coll, trim))
        objs.append(box(name + "_vent", x + 0.12, x1 - 0.12, -0.002, 0.01, hgt - 0.24,
                        hgt - 0.17, coll, trim))
        if lamps and lamp_rng.random() < 0.65:      # a short row of indicators under the vent
            lz = hgt - lamp_rng.choice((0.33, 0.33, 0.47))
            lx = x + 0.14
            for _ in range(lamp_rng.randint(3, 9)):
                c = lamp_rng.choice(("red", "red", "amber", "amber", "green"))
                if lamp_rng.random() < 0.7 and lx < x1 - 0.14:
                    lamps[c].box(lx, lx + 0.014, -0.007, 0.004, lz, lz + 0.014)
                lx += 0.034
        x += w
    for b in lamps.values():
        if b.verts:
            ob = b.build(film)
            ob.hide_render = True
            objs.append(ob)
    m = Matrix.Translation(origin) @ Matrix.Rotation(turn, 4, "Z")
    for o in objs:
        o.data.transform(m)
        o.data.update()


def build_stage(scene, coll, film):
    """A computer room around the machine, after the film's walk-around: pale
    tiled floor, painted walls close by, a suspended ceiling with fluorescent
    troffers, equipment cabinets, a bookcase of binders, glazed doors, a glazed
    partition and a tubular handrail. Only some troffers are lit, so the light
    falls off across the room. `film` takes what only film.mp4 shows."""
    X0, X1, Y0, Y1, H = ROOM
    rng = random.Random(SEED + 7)
    box("stage_floor", X0 - 0.3, X1 + 0.3, Y0 - 0.3, Y1 + 0.3, -0.02, 0.0, coll, floor_material())
    wall_x = wall_material("stage_wall_x", "x")
    wall_y = wall_material("stage_wall_y", "y")
    box("stage_wall_back", X0, X1, Y1, Y1 + 0.15, 0, H, coll, wall_x)
    box("stage_wall_front", X0, X1, Y0 - 0.15, Y0, 0, H, coll, wall_x)
    box("stage_wall_left", X0 - 0.15, X0, Y0, Y1, 0, H, coll, wall_y)
    # right side: a dado wall, glazing above it, and a dark space beyond
    box("stage_wall_right_low", X1, X1 + 0.15, Y0, Y1, 0, 0.95, coll, wall_y)
    box("stage_wall_right_high", X1, X1 + 0.15, Y0, Y1, 2.35, H, coll, wall_y)
    box("stage_beyond_right", X1 + 1.6, X1 + 1.7, Y0, Y1, 0, H, coll,
        principled("stage_beyond", (0.02, 0.022, 0.025), rough=0.9))

    trim = principled("stage_trim_dark", (0.012, 0.012, 0.013), rough=0.5)
    frame = principled("stage_frame_metal", (0.10, 0.10, 0.11), rough=0.35, metal=0.9)
    glass = principled("stage_glass", (0.006, 0.008, 0.008), rough=0.03)
    rail = principled("stage_rail_white", (0.62, 0.62, 0.60), rough=0.32)
    shelf = principled("stage_bookcase", (0.035, 0.036, 0.04), rough=0.5, metal=0.3)

    skirt = Batch("stage_skirting", trim)
    skirt.box(X0, X1, Y1 - 0.012, Y1, 0, 0.10)
    skirt.box(X0, X1, Y0, Y0 + 0.012, 0, 0.10)
    skirt.box(X0, X0 + 0.012, Y0, Y1, 0, 0.10)
    skirt.box(X1 - 0.012, X1, Y0, Y1, 0, 0.10)
    skirt.build(coll)

    # glazed partition on the right wall
    fr, gl = Batch("stage_partition_frame", frame), Batch("stage_partition_glass", glass)
    gld = Batch("stage_door_glass", glass)
    y = Y0 + 0.4
    while y < Y1 - 0.4:
        fr.box(X1 - 0.03, X1 + 0.05, y - 0.025, y + 0.025, 0.95, 2.35)
        gl.box(X1 + 0.005, X1 + 0.012, y, y + 1.2, 0.95, 2.35)
        y += 1.2
    fr.box(X1 - 0.03, X1 + 0.05, Y0, Y1, 0.93, 0.98)
    fr.box(X1 - 0.03, X1 + 0.05, Y0, Y1, 2.32, 2.37)

    # double glazed door in the back wall
    dx0, dx1 = 3.55, 5.15
    fr.box(dx0 - 0.06, dx0, Y1 - 0.05, Y1 + 0.02, 0, 2.16)
    fr.box(dx1, dx1 + 0.06, Y1 - 0.05, Y1 + 0.02, 0, 2.16)
    fr.box(dx0 - 0.06, dx1 + 0.06, Y1 - 0.05, Y1 + 0.02, 2.10, 2.16)
    mid = (dx0 + dx1) / 2
    for a, b in ((dx0, mid - 0.004), (mid + 0.004, dx1)):
        fr.box(a, b, Y1 - 0.035, Y1 - 0.005, 0.0, 0.22)
        fr.box(a, b, Y1 - 0.035, Y1 - 0.005, 2.02, 2.10)
        fr.box(a, a + 0.07, Y1 - 0.035, Y1 - 0.005, 0.22, 2.02)
        fr.box(b - 0.07, b, Y1 - 0.035, Y1 - 0.005, 0.22, 2.02)
        gld.box(a + 0.07, b - 0.07, Y1 - 0.024, Y1 - 0.016, 0.22, 2.02)
    fr.box(mid - 0.05, mid - 0.02, Y1 - 0.075, Y1 - 0.035, 0.95, 1.25)      # pull handles
    fr.box(mid + 0.02, mid + 0.05, Y1 - 0.075, Y1 - 0.035, 0.95, 1.25)
    fr.build(coll)
    gl.build(coll)
    gld.build(coll)

    # bookcase of binders against the back wall
    bx0, bx1, by0 = 0.45, 2.35, Y1 - 0.34
    case = Batch("stage_bookcase", shelf)
    case.box(bx0, bx0 + 0.02, by0, Y1 - 0.01, 0, 2.02)
    case.box(bx1 - 0.02, bx1, by0, Y1 - 0.01, 0, 2.02)
    case.box(bx0, bx1, Y1 - 0.03, Y1 - 0.01, 0, 2.02)
    levels = [0.06 + 0.39 * k for k in range(6)]
    for z in levels:
        case.box(bx0, bx1, by0, Y1 - 0.01, z - 0.02, z)
    case.build(coll)
    white = Batch("stage_binders_white", principled("stage_binder_white", (0.62, 0.62, 0.58),
                                                    rough=0.45))
    darkb = Batch("stage_binders_dark", principled("stage_binder_dark", (0.03, 0.04, 0.07),
                                                   rough=0.4))
    label = Batch("stage_binder_labels", principled("stage_binder_label", (0.08, 0.08, 0.09),
                                                    rough=0.6))
    for z in levels[:-1]:
        x = bx0 + 0.03
        while x < bx1 - 0.10:
            if rng.random() < 0.08:              # a gap where one is out
                x += rng.uniform(0.05, 0.14)
                continue
            wdt = rng.choice((0.045, 0.06, 0.075, 0.075))
            hgt = rng.uniform(0.29, 0.325)
            lean = rng.uniform(-0.02, 0.02)
            front = by0 + 0.02 + rng.uniform(0.0, 0.025)
            b = darkb if rng.random() < 0.15 else white
            b.box(x, x + wdt - 0.003, front, front + 0.27, z, z + hgt, turn=lean)
            if b is white:
                label.box(x + 0.008, x + wdt - 0.011, front - 0.001, front + 0.002,
                          z + hgt * 0.55, z + hgt * 0.80, turn=lean,
                          pivot=(x + wdt / 2, front + 0.135))
            x += wdt
    white.build(coll)
    darkb.build(coll)
    label.build(coll)

    # equipment cabinets: along the back wall left of the bookcase, and the left wall
    rack_mats = (rack_material("stage_rack_blue", (0.035, 0.075, 0.15), 30),
                 rack_material("stage_rack_grey", (0.11, 0.12, 0.125), 31),
                 principled("stage_rack_trim", (0.006, 0.006, 0.007), rough=0.6))
    rack_row(coll, "back", 3.55, rack_mats, rng, 0.0, (X0 + 0.15, Y1 - 0.83, 0.0), film)
    rack_row(coll, "left", 5.4, rack_mats, rng, math.radians(90), (X0 + 0.83, -1.9, 0.0), film)

    # tubular handrail on the right, as in the film's room
    rails = Batch("stage_handrail", rail)
    rx, ry0, ry1 = 4.45, -2.9, 1.3
    n = 5
    for k in range(n):
        yk = ry0 + (ry1 - ry0) * k / (n - 1)
        rails.tube((rx, yk, 0.0), (rx, yk, 1.02), 0.021)
    for z in (0.55, 1.02):
        rails.tube((rx, ry0, z), (rx, ry1, z), 0.021)
    rails.tube((rx, ry1, 1.02), (rx + 1.2, ry1, 1.02), 0.021)
    rails.tube((rx, ry1, 0.55), (rx + 1.2, ry1, 0.55), 0.021)
    rails.tube((rx + 1.2, ry1, 0.0), (rx + 1.2, ry1, 1.02), 0.021)
    rails.build(coll, smooth=True)

    # suspended ceiling and troffers; strength 0 is a fixture that is switched off
    box("stage_ceiling", X0, X1, Y0, Y1, H, H + 0.1, coll, ceiling_material())
    off = Batch("stage_troffers_off", principled("stage_troffer_off", (0.42, 0.43, 0.42),
                                                 rough=0.35))
    for i, (tx, ty, strength) in enumerate(TROFFERS):
        if strength <= 0:
            off.box(tx - 0.29, tx + 0.29, ty - 0.59, ty + 0.59, H - 0.012, H + 0.01)
            continue
        box(f"stage_troffer_{i}", tx - 0.29, tx + 0.29, ty - 0.59, ty + 0.59, H - 0.012, H + 0.01,
            coll, emitter(f"stage_troffer_lit_{i}", (0.90, 1.0, 0.93), strength))
    off.build(coll)

    # the room's light sent back onto the machine's right end (ROOM_FILL)
    fx, fy, fz, fw, fh = ROOM_FILL
    ld = bpy.data.lights.new("stage_room_fill", "AREA")
    ld.shape = "RECTANGLE"
    ld.size, ld.size_y = fh, fw                     # its X is turned to stand upright
    ld.energy = ROOM_FILL_W
    ld.color = (0.90, 1.0, 0.93)
    fill = bpy.data.objects.new("stage_room_fill", ld)
    fill.location = (fx, fy, fz)
    fill.rotation_euler = (0.0, math.radians(90), 0.0)      # facing -X, toward the machine
    fill.visible_camera = False
    fill.visible_glossy = False
    coll.objects.link(fill)

    world = bpy.data.worlds.new("stage_world")
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.01, 0.012, 0.015, 1)
    bg.inputs["Strength"].default_value = 1.0
    scene.world = world


def screen_material(name, seed, field, mark, strength):
    """A big-board screen seen from far off: a dim violet field with pale discs
    gathered in parts of it, as the film's wall has while the game runs. Not
    sampled as a light."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.0, 0.0, 0.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.6
    rng = random.Random(SEED * 1000 + seed)
    coord = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Location"].default_value = tuple(rng.uniform(-40, 40) for _ in range(3))
    nt.links.new(coord.outputs["Object"], mapping.inputs["Vector"])

    def ranged(src, a, b, lo=0.0, hi=1.0):
        node = nt.nodes.new("ShaderNodeMapRange")
        node.interpolation_type = "SMOOTHSTEP"
        nt.links.new(src, node.inputs[0])
        node.inputs[1].default_value, node.inputs[2].default_value = a, b
        node.inputs[3].default_value, node.inputs[4].default_value = lo, hi
        return node.outputs[0]

    def times(a, b):
        node = nt.nodes.new("ShaderNodeMath")
        node.operation = "MULTIPLY"
        nt.links.new(a, node.inputs[0])
        nt.links.new(b, node.inputs[1])
        return node.outputs[0]

    cells = nt.nodes.new("ShaderNodeTexVoronoi")
    cells.inputs["Scale"].default_value = rng.uniform(1.5, 2.4)
    nt.links.new(mapping.outputs[0], cells.inputs["Vector"])
    where = nt.nodes.new("ShaderNodeTexNoise")
    where.inputs["Scale"].default_value = 0.45
    nt.links.new(mapping.outputs[0], where.inputs["Vector"])
    discs = times(ranged(cells.outputs["Distance"], 0.42, 0.20),
                  ranged(where.outputs[0], 0.48, 0.58))
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["A"].default_value = (*field, 1.0)
    mix.inputs["B"].default_value = (*mark, 1.0)
    nt.links.new(discs, mix.inputs["Factor"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = strength
    mat.cycles.emission_sampling = "NONE"
    return mat


def build_film_room(coll):
    """What film.mp4's room has that the plain stage does not: the war room next
    door, seen through the glazed partition as the film's violet-dark hall lit
    by its big screens and the green tubes of its consoles, and the violet
    light it sends in. Everything here is hidden until film_look() shows it.
    The hall is glows only (nothing in it is lit or lights anything); one area
    light at the partition stands in for what it sends into this room."""
    X0, X1, Y0, Y1, H = ROOM
    xw = X1 + WARROOM_X
    rng = random.Random(SEED + 12)
    dark = Batch("film_warroom_dark", unlit_emitter("film_warroom_dark", (0.020, 0.012, 0.050), 1.0))
    dark.box(xw, xw + 0.2, Y0 - 9, Y1 + 9, -3.0, 9.0)                   # the far wall
    dark.box(X1 + 0.5, xw, Y0 - 9, Y0 - 8.8, -3.0, 9.0)                 # its side walls
    dark.box(X1 + 0.5, xw, Y1 + 8.8, Y1 + 9, -3.0, 9.0)
    dark.box(X1 + 0.5, xw, Y0 - 9, Y1 + 9, 9.0, 9.2)                    # ceiling
    dark.box(X1 + 0.5, xw, Y0 - 9, Y1 + 9, -3.2, -3.0)                  # floor, a storey down
    dark.build(coll)
    # the big board: two rows of six screens, each in a thin pale frame
    w, h, gap, t = 3.3, 2.45, 0.45, 0.035
    frames = Batch("film_screen_frames", unlit_emitter("film_screen_frame", (0.62, 0.60, 1.0), 1.5))
    for row, z0 in enumerate((1.25, 1.25 + h + gap)):
        for k in range(6):
            y0 = (Y0 + Y1) / 2 + (k - 3) * (w + gap) + gap / 2
            field, mark = rng.choice((((0.030, 0.026, 0.120), (0.62, 0.62, 1.0)),
                                      ((0.040, 0.024, 0.110), (0.70, 0.62, 1.0)),
                                      ((0.022, 0.030, 0.105), (0.60, 0.72, 1.0))))
            box(f"film_screen_{row}{k}", xw - 0.12, xw - 0.02, y0, y0 + w, z0, z0 + h, coll,
                screen_material(f"film_screen_{row}{k}", 60 + row * 6 + k, field, mark,
                                rng.uniform(0.6, 1.0)))
            frames.box(xw - 0.14, xw - 0.12, y0 - t, y0 + w + t, z0 - t, z0)
            frames.box(xw - 0.14, xw - 0.12, y0 - t, y0 + w + t, z0 + h, z0 + h + t)
            frames.box(xw - 0.14, xw - 0.12, y0 - t, y0, z0, z0 + h)
            frames.box(xw - 0.14, xw - 0.12, y0 + w, y0 + w + t, z0, z0 + h)
    frames.build(coll)
    # console tubes on the floor of the hall, in two ranks
    green = Batch("film_console_tubes", unlit_emitter("film_console_tube", (0.10, 0.85, 0.42), 2.2))
    amber = Batch("film_console_lamps", unlit_emitter("film_console_lamp", (1.0, 0.45, 0.08), 3.0))
    for rank, (cx, cz) in enumerate(((X1 + 4.2, 0.55), (X1 + 7.0, 0.15))):
        y = Y0 - 5.0 + rank * 0.6
        while y < Y1 + 5.0:
            if rng.random() < 0.8:
                green.box(cx, cx + 0.05, y, y + 0.34, cz, cz + 0.26)
            if rng.random() < 0.5:
                amber.box(cx, cx + 0.05, y + 0.42, y + 0.54, cz + 0.02, cz + 0.07)
            y += 1.25
    green.build(coll)
    amber.build(coll)
    # what the hall sends through the glazing
    ld = bpy.data.lights.new("film_warroom_glow", "AREA")
    ld.shape = "RECTANGLE"
    ld.size, ld.size_y = 1.3, Y1 - Y0 - 0.8                    # its X is turned to stand upright
    ld.energy = WARROOM_GLOW_W
    ld.color = (0.40, 0.34, 1.0)
    glow = bpy.data.objects.new("film_warroom_glow", ld)
    glow.location = (X1 - 0.03, (Y0 + Y1) / 2, 1.65)
    glow.rotation_euler = (0.0, math.radians(90), 0.0)         # facing -X, into the room
    glow.visible_camera = False
    glow.visible_glossy = False
    coll.objects.link(glow)
    # the pool of light the machine stands in: one downlight above its front,
    # with a cone that leaves the floor in front of it to the dim troffers
    kd = bpy.data.lights.new("film_key", "SPOT")
    kd.energy = FILM_KEY_W
    kd.color = (0.90, 1.0, 0.93)
    kd.spot_size = math.radians(62)
    kd.spot_blend = 0.7
    kd.shadow_soft_size = 0.22
    key = bpy.data.objects.new("film_key", kd)
    key.location = (1.25, -1.0, H - 0.06)
    key.rotation_euler = (Vector((1.25, 0.2, 0.8)) - Vector(key.location)).to_track_quat(
        "-Z", "Y").to_euler()
    key.visible_camera = False
    coll.objects.link(key)
    clear = glass_material("film_partition_glass", 51)
    for ob in coll.objects:
        ob.hide_render = True
    return clear


def film_look(scene, film, clear, on):
    """Turn the room into the one film.mp4 is shot in, or back: the troffers
    down to FILM_TROFFERS, the partition's glazing clear with the war room
    beyond it, the racks' indicator lamps lit. Everything else (the stills,
    drift.mp4, the web bake) keeps the plain stage."""
    for i, (_tx, _ty, strength) in enumerate(TROFFERS):
        mat = bpy.data.materials.get(f"stage_troffer_lit_{i}")
        if mat is not None:
            bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            bsdf.inputs["Emission Strength"].default_value = (
                FILM_TROFFERS.get(i, strength) if on else strength)
    for ob in film.objects:
        ob.hide_render = not on
    bpy.data.objects["stage_beyond_right"].hide_render = on
    bpy.data.objects["stage_room_fill"].hide_render = on
    pane =bpy.data.objects["stage_partition_glass"]
    pane.data.materials[0] = clear if on else bpy.data.materials["stage_glass"]
    tree = scene.compositing_node_group
    for node in tree.nodes if tree else ():
        if node.type == "GLARE" and "Threshold" in node.inputs:
            node.inputs["Threshold"].default_value = FILM_GLARE if on else 1.0
    # A lit lens is hottest over its bulb and falls off toward its rim. Only
    # here: wopr.glb's lamp material has to stay a plain emission.
    nt = bpy.data.materials["wopr_lamps"].node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    for n in [n for n in nt.nodes if n.name.startswith("film_lens")]:
        nt.nodes.remove(n)
    bsdf.inputs["Emission Strength"].default_value = EMISSION_STRENGTH
    if on:
        facing = nt.nodes.new("ShaderNodeLayerWeight")
        facing.name = "film_lens_facing"
        facing.inputs["Blend"].default_value = 0.5
        gain = nt.nodes.new("ShaderNodeMapRange")
        gain.name = "film_lens_gain"
        gain.interpolation_type = "SMOOTHSTEP"
        nt.links.new(facing.outputs["Facing"], gain.inputs[0])
        gain.inputs[1].default_value, gain.inputs[2].default_value = 0.05, 0.85
        gain.inputs[3].default_value = EMISSION_STRENGTH * FILM_LENS[0]
        gain.inputs[4].default_value = EMISSION_STRENGTH * FILM_LENS[1]
        nt.links.new(gain.outputs[0], bsdf.inputs["Emission Strength"])


def build_props(coll, mats):
    """Loose things the film shows lying on the lid: a stack of fanfold
    printout, a loose sheet and a clipboard."""
    paper = paper_material()
    z = LID_Z1 + 0.0045
    stack = Batch("prop_printout", paper)
    for k, (turn, dx, dy) in enumerate(((0.06, 0.0, 0.0), (0.10, 0.012, -0.006),
                                        (0.03, -0.008, 0.01), (0.14, 0.02, 0.004))):
        stack.box(1.02 + dx, 1.40 + dx, 0.17 + dy, 0.45 + dy, z + k * 0.006, z + (k + 1) * 0.006,
                  turn=turn)
    stack.box(0.70, 0.98, 0.20, 0.415, z, z + 0.0012, turn=-0.35)       # one sheet on its own
    stack.build(coll)
    board = Batch("prop_clipboard", principled("prop_clipboard", (0.07, 0.045, 0.03), rough=0.45))
    board.box(0.36, 0.59, 0.24, 0.56, z, z + 0.004, turn=0.22)
    board.build(coll)
    clip = Batch("prop_clipboard_sheet", paper)
    clip.box(0.372, 0.578, 0.25, 0.535, z + 0.004, z + 0.0055, turn=0.22,
             pivot=(0.475, 0.40))
    clip.build(coll)
    metal = Batch("prop_clipboard_clip", mats["chrome"])
    metal.box(0.42, 0.53, 0.525, 0.55, z + 0.0055, z + 0.012, turn=0.22, pivot=(0.475, 0.40))
    metal.build(coll)


def build_slot_glow(coll, geo):
    """Soft red fill inside the slot and the display window. The lamps are tiny
    emitters, so on their own they light the panel plate, shelf and lid underside
    weakly and noisily; these render-only point lights stand in for the spill of
    a few hundred real bulbs. They are invisible to camera and reflection rays
    and are not exported."""
    def glow(name, loc, power, color=(1.0, 0.13, 0.03), radius=0.02):
        ld = bpy.data.lights.new(name, "POINT")
        ld.shadow_soft_size = radius
        ld.energy = power
        ld.color = color
        ob = bpy.data.objects.new(name, ld)
        ob.location = loc
        ob.visible_camera = False
        ob.visible_glossy = False
        coll.objects.link(ob)

    zc = (SHELF_Z + SLOT_Z1) / 2
    x0, x1, y0 = geo["panel_x0"], geo["panel_x1"], geo["panel_y0"]
    off = 0.055
    for tag, my in (("front", lambda y: y), ("rear", lambda y: D - y)):
        n = max(2, round((x1 - x0) / SLOT_GLOW_STEP))
        for k in range(n):
            glow(f"glow_slot_{tag}_{k}", (x0 + (k + 0.5) * (x1 - x0) / n, my(y0 - off), zc),
                 SLOT_GLOW_W)
        n = max(2, round((LID_Y1 - y0) / SLOT_GLOW_STEP))
        for k in range(n):
            glow(f"glow_slot_{tag}_end_{k}",
                 (x0 - off, my(y0 + (k + 0.5) * (LID_Y1 - y0) / n), zc), SLOT_GLOW_W)
    cx, cz = (WIN_X0 + WIN_X1) / 2, (WIN_Z0 + WIN_Z1) / 2
    for k, dx in enumerate((-0.15, 0.15) if TOWER_DISPLAY == "lamps" else ()):
        glow(f"glow_window_{k}", (cx + dx, geo["y_panel"] - 0.04, cz + 0.03), SLOT_GLOW_W * 0.35,
             (1.0, 0.40, 0.10))


def add_camera(coll, name, loc, target, lens):
    cd = bpy.data.cameras.new(name)
    cd.lens = lens
    cd.sensor_width = 36.0
    cd.clip_start = 0.05
    cd.clip_end = 100.0
    ob = bpy.data.objects.new(name, cd)
    ob.location = loc
    ob.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    coll.objects.link(ob)
    return ob


def build_cameras(coll):
    cams = {}

    def still(view, loc, target, lens, fstop, focus=None):
        cam = add_camera(coll, "cam_" + view, loc, target, lens)
        cam.data.dof.use_dof = True
        cam.data.dof.aperture_fstop = fstop
        aim = (Vector(target) - Vector(loc)).normalized()
        cam.data.dof.focus_distance = (Vector(focus or target) - Vector(loc)).dot(aim)
        cams[view] = cam

    still("hero", (-1.30, -2.95, 1.30), (1.22, 0.35, 0.70), 32, 4.0, (1.2, 0.0, 0.8))
    still("front", (L / 2, -4.9, 1.05), (L / 2, 0.0, 0.70), 50, 5.6, (L / 2, 0.0, 0.8))
    still("side", (-2.62, D / 2, 1.0), (0.0, D / 2, 0.74), 30, 5.6, (0.0, D / 2, 0.8))
    still("detail", (-0.42, -0.55, 0.85), (0.55, 0.40, 0.865), 30, 2.8, (0.28, 0.22, 0.865))
    still("back", (-0.95, D + 2.45, 1.50), (1.22, D - 0.35, 0.72), 24, 4.0, (1.2, D, 0.8))
    # low and close on the tower, as in the film's close-in on the window and lettering
    still("tower", (1.38, -0.98, 0.66), (2.03, 0.02, 1.00), 35, 2.8, (2.03, 0.02, 0.95))
    # where the continuous move ends: on the display in the tower window
    end = SHOTS["film"]["waypoints"][-1]
    still("display", end[1], end[2], end[3], 2.8)
    cams["clay"] = cams["hero"]
    return cams


def _spline(pts, u):
    """Catmull-Rom through pts = [(t, value-tuple), ...] at parameter u."""
    if u <= pts[0][0]:
        return pts[0][1]
    if u >= pts[-1][0]:
        return pts[-1][1]
    i = max(k for k in range(len(pts) - 1) if pts[k][0] <= u)
    p0, p1 = pts[max(i - 1, 0)][1], pts[i][1]
    p2, p3 = pts[i + 1][1], pts[min(i + 2, len(pts) - 1)][1]
    t = (u - pts[i][0]) / (pts[i + 1][0] - pts[i][0])
    return tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                        + (3 * b - a - 3 * c + d) * t ** 3)
                 for a, b, c, d in zip(p0, p1, p2, p3))


def _pchip(ts, ps, u):
    """Shape-preserving cubic through waypoints at times ts: no overshoot, so
    the camera eases into every turn and settles at the end without bouncing.
    It starts already moving and ends at rest."""
    n = len(ts)
    i = max(0, min(n - 2, max(k for k in range(n) if ts[k] <= u) if u >= ts[0] else 0))
    h = [ts[k + 1] - ts[k] for k in range(n - 1)]
    out = []
    for c in range(len(ps[0])):
        d = [(ps[k + 1][c] - ps[k][c]) / h[k] for k in range(n - 1)]
        m = [0.0] * n
        m[0] = d[0]
        for k in range(1, n - 1):
            if d[k - 1] * d[k] > 0:
                w1, w2 = 2 * h[k] + h[k - 1], h[k] + 2 * h[k - 1]
                m[k] = (w1 + w2) / (w1 / d[k - 1] + w2 / d[k])
        t = min(1.0, max(0.0, (u - ts[i]) / h[i]))
        h00 = (1 + 2 * t) * (1 - t) ** 2
        h10 = t * (1 - t) ** 2
        h01 = t * t * (3 - 2 * t)
        h11 = t * t * (t - 1)
        out.append(h00 * ps[i][c] + h10 * h[i] * m[i] + h01 * ps[i + 1][c]
                   + h11 * h[i] * m[i + 1])
    return tuple(out)


_WANDER = [[(0.19, 0.3, 1.0), (0.43, 2.1, 0.55), (0.71, 4.4, 0.3)],
           [(0.23, 1.7, 1.0), (0.37, 5.2, 0.6), (0.83, 0.9, 0.25)],
           [(0.17, 3.9, 1.0), (0.51, 0.4, 0.5), (0.67, 2.8, 0.3)],
           [(0.21, 5.5, 1.0), (0.47, 1.2, 0.5), (0.79, 3.3, 0.3)],
           [(0.15, 2.4, 1.0), (0.41, 4.7, 0.55), (0.73, 0.2, 0.3)],
           [(0.25, 0.8, 1.0), (0.39, 3.1, 0.5), (0.61, 5.9, 0.3)]]


def wander(seconds):
    """Six smooth, slow, repeatable offsets in -1..1: the small drift of a
    camera held by a person (three for the camera, three for where it looks)."""
    return [sum(w * math.sin(2 * math.pi * fr * seconds + ph) for fr, ph, w in terms) / 1.85
            for terms in _WANDER]


def orbit(az, dist, h):
    """A camera position by azimuth (degrees; -90 is straight in front of the
    cabinet, -180 off its left end) and distance from SHOT_PIVOT."""
    a = math.radians(az)
    return (SHOT_PIVOT[0] + dist * math.cos(a), SHOT_PIVOT[1] + dist * math.sin(a), h)


def drift_path(t):
    """A small closed loop round the three-quarter hero position: the camera
    sways about 6 degrees either way while easing in and out by a quarter of a
    metre, a quarter-turn out of phase, so it never stops and frame N+1 is
    frame 1."""
    w = 2 * math.pi * t
    cam = orbit(-126.5 + 6.0 * math.sin(w), 4.22 - 0.26 * math.cos(w),
                1.31 + 0.07 * math.sin(w + 1.0))
    look = (1.23 + 0.05 * math.sin(w), 0.34, 0.72 + 0.02 * math.cos(w))
    return cam, look, 32.0


# Camera moves. A shot is either a closed `path(t)` (loops) or a list of
# waypoints (time 0..1, camera position, look-at point, lens mm) smoothed with a
# Catmull-Rom spline. `ease` blends linear time (0) with ease-in/ease-out (1).
# Every shot is baked to one key per frame on its own camera.
_RY = D - (LID_Y0 + PANEL_IN)          # the rear lamp face
SHOTS = {
    # the landing-page loop: 8 s, three turns of the 64-frame lamp loop
    "drift": dict(frames=192, fstop=2.8, focus=(1.50, 0.05, 0.95), path=drift_path),
    # the film's low orbit: from the rear-left corner of the lamp panel along
    # the rear slot to its closed end by the tower, at slot height
    "slot_orbit": dict(frames=60, fstop=2.8, ease=0.25, waypoints=[
        (0.00, (-0.24, _RY + 0.34, 0.872), (0.30, _RY - 0.02, 0.865), 18.0),
        (0.45, (0.36, _RY + 0.38, 0.872), (0.86, _RY, 0.865), 18.0),
        (1.00, (1.06, _RY + 0.36, 0.876), (1.44, _RY, 0.862), 18.0),
    ]),
    # the film's walk-around: high, tight on the tower from its right front,
    # arcing to centre front and pulling back to show the machine in its room
    "walk_around": dict(frames=84, fstop=4.0, ease=0.5, focus=(2.0, 0.0, 1.0), waypoints=[
        (0.0, (3.25, -1.55, 1.95), (2.05, 0.05, 1.02), 32.0),
        (0.5, (2.75, -3.00, 2.12), (1.65, 0.15, 0.85), 30.0),
        (1.0, (1.75, -4.35, 2.25), (1.30, 0.30, 0.72), 28.0),
    ]),
    # the film's close-in on the tower: low, from the lower left, drifting sideways
    "tower_close": dict(frames=60, fstop=2.8, ease=0.3, focus=(2.03, 0.02, 0.95), waypoints=[
        (0.0, (1.18, -0.92, 0.60), (1.98, 0.02, 1.02), 35.0),
        (1.0, (1.54, -1.02, 0.68), (2.06, 0.02, 0.99), 35.0),
    ]),
    # the film's readout insert: the display alone, filling the frame
    "readout": dict(frames=96, fstop=None, ease=0.0, waypoints=[
        (0.0, (INSERT_AT[0], INSERT_AT[1] - 1.42, INSERT_AT[2]), INSERT_AT, 50.0),
        (1.0, (INSERT_AT[0], INSERT_AT[1] - 1.38, INSERT_AT[2]), INSERT_AT, 50.0),
    ]),
}
# The film's look at the machine as four separate cuts, in the order its
# sources cut it (cuts.mp4). It lives on the same timeline as everything else,
# from frame CUTS_START.
CUTS = ("slot_orbit", "walk_around", "tower_close", "readout")
CUTS_START = 1001

# The same look as one unbroken move (film.mp4), from frame MOVE_START: open low
# at the front-left corner of the lamp panel and run along the slot with the
# lamps streaking; rise and pull back until the whole machine stands in its
# room; then go in on the display in the tower window and hold on it. Waypoint
# times are in seconds; `wander` adds a hand-held drift on top.
_FY = LID_Y0 + PANEL_IN                 # the front lamp face
_DZ = DISPLAY_ZC                        # display centre height
_DISPLAY = ((WIN_X0 + WIN_X1) / 2, TOWER_Y0 + WIN_DEPTH - 0.011, _DZ)
SHOTS["film"] = dict(frames=336, fstop=2.8, interp="pchip", wander=1.0, waypoints=[
    (0.0, (-0.26, _FY - 0.34, 0.872), (0.30, _FY + 0.02, 0.865), 18.0),
    (1.2, (0.36, _FY - 0.38, 0.872), (0.86, _FY, 0.865), 18.0),
    (2.6, (1.02, _FY - 0.38, 0.878), (1.42, _FY, 0.862), 18.0),
    (4.4, (1.45, -1.20, 1.25), (1.50, 0.15, 0.88), 22.0),
    (6.8, (1.55, -3.55, 1.72), (1.32, 0.25, 0.74), 28.0),
    (7.8, (1.60, -3.50, 1.70), (1.36, 0.22, 0.76), 28.0),
    (10.4, (1.90, -1.30, 1.30), (_DISPLAY[0] - 0.01, 0.08, _DZ - 0.01), 32.0),
    # arrive a little low and to the right, looking up at the glass: from here it
    # mirrors a ceiling troffer, whose reflection slides onto the display
    (12.3, (_DISPLAY[0] + 0.036, _DISPLAY[1] - 0.275, _DZ - 0.040), _DISPLAY, 35.0),
    (14.0, (_DISPLAY[0] + 0.032, _DISPLAY[1] - 0.218, _DZ - 0.042), _DISPLAY, 35.0),
])
MOVE_START = 2001


def shot_pose(shot, f):
    """Camera position, look-at point and lens at frame index f of a shot."""
    n = shot["frames"]
    if "path" in shot:
        return shot["path"](f / n)
    t = f / (n - 1)
    pts = [(wt, (*cam, *look, lens)) for wt, cam, look, lens in shot["waypoints"]]
    if shot.get("interp") == "pchip":
        v = _pchip([p[0] for p in pts], [p[1] for p in pts], t * pts[-1][0])
    else:
        smooth = t * t * t * (t * (6 * t - 15) + 10)
        u = (1 - shot["ease"]) * t + shot["ease"] * smooth
        v = _spline(pts, u)
    cam, look, lens = list(v[0:3]), list(v[3:6]), v[6]
    if shot.get("wander"):
        # a hand-held drift, larger the further the camera is from its subject
        dist = (Vector(cam) - Vector(look)).length
        w = wander(f / FPS)
        for k in range(3):
            cam[k] += w[k] * shot["wander"] * (0.0025 + 0.004 * dist)
            look[k] += w[3 + k] * shot["wander"] * 0.004 * dist
    return tuple(cam), tuple(look), lens


def build_shot(coll, name, frame0=1, prefix="cam_shot_"):
    """A camera animated along SHOTS[name], one linear key per frame, starting
    at scene frame `frame0`."""
    shot = SHOTS[name]
    cam = add_camera(coll, prefix + name, (0, -5, 1), (0, 0, 1), 35.0)
    if shot.get("fstop"):
        cam.data.dof.use_dof = True
        cam.data.dof.aperture_fstop = shot["fstop"]
    prev = None
    for f in range(shot["frames"]):
        pos, look, lens = shot_pose(shot, f)
        loc = Vector(pos)
        quat = (Vector(look) - loc).to_track_quat("-Z", "Y")
        rot = quat.to_euler("XYZ", prev) if prev is not None else quat.to_euler("XYZ")
        prev = rot
        cam.location = loc
        cam.rotation_euler = rot
        cam.data.lens = lens
        # focus plane distance = depth of the focus point along the view axis
        focus = Vector(shot.get("focus") or look)
        cam.data.dof.focus_distance = (focus - loc).dot(quat @ Vector((0, 0, -1)))
        frame = frame0 + f
        cam.keyframe_insert("location", frame=frame)
        cam.keyframe_insert("rotation_euler", frame=frame)
        cam.data.keyframe_insert("lens", frame=frame)
        cam.data.dof.keyframe_insert("focus_distance", frame=frame)
    hold_keys(cam, "LINEAR")
    hold_keys(cam.data, "LINEAR")
    return cam


def cuts_frames():
    return sum(SHOTS[name]["frames"] for name in CUTS)


def build_cuts(scene, cam_coll, insert_mapping, insert_states_list):
    """The shots in CUTS back to back from frame CUTS_START of the same
    timeline, each on its own camera, with the readout's states keyed inside
    its shot. Returns the cuts as (frame, shot name, camera)."""
    cuts = []
    frame = CUTS_START
    for name in CUTS:
        cam = build_shot(cam_coll, name, frame, prefix="cam_film_")
        cuts.append((frame, name, cam))
        if name == "readout":
            loc = insert_mapping.inputs["Location"]
            for k, (offset, _grid) in enumerate(insert_states_list):
                loc.default_value[1] = -k / len(insert_states_list)
                loc.keyframe_insert("default_value", index=1, frame=frame + offset)
            loc.default_value[1] = 0.0
            assert hold_keys(insert_mapping.id_data) > 0, "readout keys not found"
        frame += SHOTS[name]["frames"]
    return cuts


def cut_markers(scene, cuts, on):
    """Bind a timeline marker to each film camera at its cut, or remove them.
    They exist only while the film renders: Blender gives any frame before the
    first camera marker that marker's camera, which would hijack the stills."""
    for m in list(scene.timeline_markers):
        scene.timeline_markers.remove(m)
    if on:
        for frame, name, cam in cuts:
            scene.timeline_markers.new(name, frame=frame).camera = cam


# --------------------------------------------------------------------------
# Render / export
# --------------------------------------------------------------------------


def setup_render(scene, samples, scale):
    scene.render.engine = "CYCLES"
    scene.render.resolution_x, scene.render.resolution_y = RES
    scene.render.resolution_percentage = scale
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.image_settings.compression = 100
    scene.render.film_transparent = False
    cy = scene.cycles
    cy.samples = samples
    cy.use_adaptive_sampling = True
    cy.adaptive_threshold = 0.02
    cy.use_denoising = True
    cy.max_bounces = 4
    cy.diffuse_bounces = 2
    cy.glossy_bounces = 3
    cy.transmission_bounces = 0
    cy.sample_clamp_indirect = 4.0
    cy.caustics_reflective = False
    cy.caustics_refractive = False
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "METAL"
        prefs.get_devices()
        for d in prefs.devices:
            d.use = d.type == "METAL"
        cy.device = "GPU"
    except Exception as exc:
        print("WARN: GPU unavailable, rendering on CPU:", exc)
        cy.device = "CPU"
    try:
        scene.view_settings.view_transform = "AgX"
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception as exc:
        print("WARN: colour management:", exc)
    scene.view_settings.exposure = EXPOSURE


def setup_glare(scene):
    """A little lamp halation in the compositor. Purely cosmetic; skipped if this
    Blender build's compositor API differs."""
    try:
        tree = bpy.data.node_groups.new("wopr_compositing", "CompositorNodeTree")
        tree.interface.new_socket(name="Image", in_out="OUTPUT", socket_type="NodeSocketColor")
        rl = tree.nodes.new("CompositorNodeRLayers")
        glare = tree.nodes.new("CompositorNodeGlare")
        out = tree.nodes.new("NodeGroupOutput")
        for key, val in (("Type", "Bloom"), ("Threshold", 1.0), ("Strength", 0.30),
                         ("Size", 0.30), ("Saturation", 1.0)):
            if key in glare.inputs:
                try:
                    glare.inputs[key].default_value = val
                except Exception as exc:
                    print("WARN: glare input", key, exc)
        tree.links.new(rl.outputs["Image"], glare.inputs["Image"])
        tree.links.new(glare.outputs["Image"], out.inputs["Image"])
        scene.compositing_node_group = tree
        scene.render.use_compositing = True
        return tree
    except Exception as exc:
        print("WARN: compositor glare skipped:", exc)
        return None


def clay_material():
    mat = bpy.data.materials.new("clay_wire")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    wire = nt.nodes.new("ShaderNodeWireframe")
    wire.use_pixel_size = True
    wire.inputs["Size"].default_value = 0.55
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["A"].default_value = (0.36, 0.35, 0.33, 1)
    mix.inputs["B"].default_value = (0.04, 0.05, 0.07, 1)
    nt.links.new(wire.outputs["Fac"], mix.inputs["Factor"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.7
    return mat


def render_view(scene, view, cams, stage_coll, out_dir, display=()):
    scene.camera = cams[view]
    if view == "display":
        show_display(display, True)
    vl = bpy.context.view_layer
    world_bg = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    saved = (world_bg.inputs["Color"].default_value[:], world_bg.inputs["Strength"].default_value)
    hidden = []
    if view == "clay":
        vl.material_override = clay_material()
        world_bg.inputs["Color"].default_value = (0.75, 0.78, 0.82, 1)
        world_bg.inputs["Strength"].default_value = 0.9
        scene.render.use_compositing = False
        for ob in list(stage_coll.objects) + list(bpy.data.collections["Props"].objects):
            if ob.name != "stage_floor":        # open sky over a bare floor
                ob.hide_render = True
                hidden.append(ob)
    scene.render.filepath = os.path.join(out_dir, f"{view}.png")
    bpy.ops.render.render(write_still=True)
    if view == "clay":
        vl.material_override = None
        world_bg.inputs["Color"].default_value = saved[0]
        world_bg.inputs["Strength"].default_value = saved[1]
        for ob in hidden:
            ob.hide_render = False
        scene.render.use_compositing = True
    if view == "display":
        show_display(display, False)
    print("RENDERED", scene.render.filepath)


def render_video(scene, path, samples, scale, frames, camera=None, size=None):
    """Render a frame range of `scene` to an H.264 file with motion blur.
    `size` = (width, height) overrides the frame size."""
    r = scene.render
    saved = (scene.camera, r.resolution_percentage, scene.cycles.samples, scene.frame_start,
             scene.frame_end, r.use_motion_blur, scene.cycles.adaptive_threshold)
    saved_size = (r.resolution_x, r.resolution_y)
    if camera is not None:
        scene.camera = camera
    r.resolution_percentage = scale
    if size:
        r.resolution_x, r.resolution_y = size
    scene.cycles.samples = samples
    scene.cycles.adaptive_threshold = 0.03
    scene.frame_start, scene.frame_end = frames
    r.use_motion_blur = True
    r.motion_blur_shutter = SHUTTER
    r.use_persistent_data = True        # static scene: keep it loaded between frames
    r.fps = FPS
    try:
        r.image_settings.media_type = "VIDEO"
    except Exception:
        pass
    r.image_settings.file_format = "FFMPEG"
    r.ffmpeg.format = "MPEG4"
    r.ffmpeg.codec = "H264"
    r.ffmpeg.constant_rate_factor = "HIGH"
    r.ffmpeg.ffmpeg_preset = "GOOD"
    r.ffmpeg.gopsize = 12
    r.ffmpeg.audio_codec = "NONE"
    r.filepath = path
    bpy.ops.render.render(animation=True)
    try:
        r.image_settings.media_type = "IMAGE"
    except Exception:
        pass
    r.image_settings.file_format = "PNG"
    (scene.camera, r.resolution_percentage, scene.cycles.samples, scene.frame_start,
     scene.frame_end, r.use_motion_blur, scene.cycles.adaptive_threshold) = saved
    r.resolution_x, r.resolution_y = saved_size
    print("RENDERED", path)


def joined_copy(objects, scene, name, recentre=(0.0, 0.0, 0.0)):
    """One mesh holding the given objects' geometry, with one material slot per
    distinct material and a single UV layer."""
    shift = Vector(recentre)
    bm = bmesh.new()
    mats = []
    uv_name = "lamp_atlas"
    uv_layer = bm.loops.layers.uv.new(uv_name)
    for ob in sorted(objects, key=lambda o: o.name):
        if ob.type != "MESH":
            continue
        me = ob.data
        src = bmesh.new()
        src.from_mesh(me)
        src_uv = src.loops.layers.uv.get(uv_name)
        slot = {}
        for i, mat in enumerate(me.materials):
            if mat is None:         # empty slot left behind by a boolean cutter
                continue
            if mat not in mats:
                mats.append(mat)
            slot[i] = mats.index(mat)
        vmap = {v: bm.verts.new(ob.matrix_world @ v.co + shift) for v in src.verts}
        for f in src.faces:
            nf = bm.faces.new([vmap[v] for v in f.verts])
            nf.smooth = f.smooth
            nf.material_index = slot.get(f.material_index, 0)
            for l_new, l_old in zip(nf.loops, f.loops):
                l_new[uv_layer].uv = l_old[src_uv].uv if src_uv else (0.0, 0.0)
        bm.edges.index_update()
        for e in src.edges:
            ne = bm.edges.get((vmap[e.verts[0]], vmap[e.verts[1]]))
            if ne is not None:
                ne.smooth = e.smooth
        src.free()
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for mat in mats:
        me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    return ob


def write_jpeg(path, rgb, quality=WEB_JPEG_QUALITY):
    """Save linear RGB (rows bottom to top, as Blender holds them) as an sRGB JPEG."""
    import numpy as np
    h, w = rgb.shape[:2]
    img = bpy.data.images.new("wopr_jpeg", w, h, alpha=False)
    img.colorspace_settings.name = "sRGB"       # before the pixels: changing it clears them
    lin = np.clip(rgb, 0.0, 1.0)
    out = np.ones((h, w, 4), dtype=np.float32)
    out[:, :, :3] = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055)
    img.pixels.foreach_set(out.ravel())
    img.update()
    img.filepath_raw = path
    img.file_format = "JPEG"
    img.save(quality=quality)
    bpy.data.images.remove(img)


def bake_light(scene, ob, size, bake_type, passes, hide=()):
    """Path-trace light onto `ob`'s texture: `passes` picks what is gathered
    (a DIFFUSE bake of DIRECT and INDIRECT is the light alone, without the
    surface's colour). Objects in `hide` are kept out of the way; a baked copy
    lies exactly on its originals, which would otherwise shadow it. Returns
    linear RGB, size x size."""
    import numpy as np
    vl = bpy.context.view_layer
    for o in vl.objects:
        o.select_set(False)
    ob.select_set(True)
    vl.objects.active = ob
    target = bpy.data.images.new("wopr_light_bake", size, size, alpha=False, float_buffer=True)
    target.colorspace_settings.name = "Non-Color"
    nodes = []
    for mat in ob.data.materials:
        node = mat.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = target
        mat.node_tree.nodes.active = node
        nodes.append((mat, node))
    cy = scene.cycles
    saved = (cy.samples, cy.use_denoising, cy.use_adaptive_sampling)
    cy.samples, cy.use_denoising, cy.use_adaptive_sampling = WEB_BAKE_SAMPLES, True, False
    scene.render.bake.margin = 8
    was = [(o, o.hide_render) for o in hide]
    for o in hide:
        o.hide_render = True
    bpy.ops.object.bake(type=bake_type, pass_filter=set(passes))
    for o, state in was:
        o.hide_render = state
    cy.samples, cy.use_denoising, cy.use_adaptive_sampling = saved
    px = np.empty(size * size * 4, dtype=np.float32)
    target.pixels.foreach_get(px)
    for mat, node in nodes:
        mat.node_tree.nodes.remove(node)
    bpy.data.images.remove(target)
    return px.reshape(size, size, 4)[:, :, :3].copy()


def bake_body(scene, body, tex_dir, light=None):
    """Bake the cabinet's procedural colour, roughness and metalness into two
    JPEGs, so the web model carries the wear: wopr_body_color.jpg, and
    wopr_body_orm.jpg in glTF's layout (G = roughness, B = metallic). The body
    is unwrapped automatically; texture coordinates are world positions while
    baking, so the wear lands exactly where the renders show it."""
    import numpy as np
    vl = bpy.context.view_layer
    for o in vl.objects:
        o.select_set(False)
    body.select_set(True)
    vl.objects.active = body
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.002)
    bpy.ops.object.mode_set(mode="OBJECT")

    size = BAKE_SIZE
    if light:
        # The room's light on the cabinet, for the web page: where the ceiling
        # panels reach, the shade under the lid, the lamps' red in the slot.
        lit = bake_light(scene, body, size, "DIFFUSE", ("DIRECT", "INDIRECT"), light["hide"])
        k = size // WEB_LIGHT_SIZE
        lit = lit.reshape(WEB_LIGHT_SIZE, k, WEB_LIGHT_SIZE, k, 3).mean(axis=(1, 3))
        print(f"WEB: cabinet light mean {lit.mean():.3f}, 99th percentile "
              f"{np.percentile(lit, 99):.3f}, max {lit.max():.3f} (stored x{WEB_LIGHT_SCALE})")
        write_jpeg(light["path"], lit * WEB_LIGHT_SCALE)
    target = bpy.data.images.new("wopr_bake", size, size, alpha=False, float_buffer=True)
    target.colorspace_settings.name = "Non-Color"
    nodes = []
    for mat in body.data.materials:
        node = mat.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = target
        mat.node_tree.nodes.active = node
        nodes.append((mat, node))

    cy = scene.cycles
    saved = (cy.samples, cy.use_denoising, cy.use_adaptive_sampling, scene.render.use_compositing)
    cy.samples, cy.use_denoising, cy.use_adaptive_sampling = BAKE_SAMPLES, False, False
    scene.render.bake.margin = 6

    def grab():
        px = np.empty(size * size * 4, dtype=np.float32)
        target.pixels.foreach_get(px)
        return px.reshape(size, size, 4)[:, :, :3].copy()

    def principled_of(mat):
        return next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")

    # Base colour is baked by emitting it: a diffuse-colour pass would come out
    # black for the metal parts, which have no diffuse.
    temp_links = []
    for mat, _node in nodes:
        bsdf = principled_of(mat)
        base = bsdf.inputs["Base Color"]
        if base.is_linked:
            temp_links.append((mat, mat.node_tree.links.new(base.links[0].from_socket,
                                                              bsdf.inputs["Emission Color"])))
        else:
            bsdf.inputs["Emission Color"].default_value = base.default_value[:]
        bsdf.inputs["Emission Strength"].default_value = 1.0
    bpy.ops.object.bake(type="EMIT")
    color = grab()
    for mat, link in temp_links:
        mat.node_tree.links.remove(link)
    bpy.ops.object.bake(type="ROUGHNESS")
    rough = grab()[:, :, 0]
    # metalness has no bake pass of its own either: emit it for one pass
    for mat, _node in nodes:
        m = FLAT.get(mat.name, ((0, 0, 0), 0.5, 0.0))[2]
        principled_of(mat).inputs["Emission Color"].default_value = (m, m, m, 1.0)
    bpy.ops.object.bake(type="EMIT")
    metal = grab()[:, :, 0]
    for mat, node in nodes:
        bsdf = principled_of(mat)
        bsdf.inputs["Emission Color"].default_value = (1, 1, 1, 1)
        bsdf.inputs["Emission Strength"].default_value = 0.0
        mat.node_tree.nodes.remove(node)
    cy.samples, cy.use_denoising, cy.use_adaptive_sampling, scene.render.use_compositing = saved
    bpy.data.images.remove(target)

    # The renders' gloss comes partly from the paint's coat, which glTF's core
    # material does not have: fold a little of it into the roughness instead.
    rough = np.clip(rough * BAKE_ROUGH_SCALE, 0.04, 1.0)
    orm = np.stack([np.ones_like(rough), rough, np.clip(metal, 0.0, 1.0)], axis=2)
    print(f"BAKE: colour mean {color.mean():.3f}, roughness mean {rough.mean():.3f}, "
          f"metal mean {metal.mean():.3f}")

    def save(name, rgb, colorspace):
        img = bpy.data.images.new(name, size, size, alpha=False)
        img.colorspace_settings.name = colorspace   # before the pixels: changing it clears them
        out = np.ones((size, size, 4), dtype=np.float32)
        if colorspace == "sRGB":        # the bake is linear; image bytes are sRGB
            lin = np.clip(rgb, 0.0, 1.0)
            rgb = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055)
        out[:, :, :3] = rgb
        img.pixels.foreach_set(out.ravel())
        img.update()
        path = os.path.join(tex_dir, name + ".jpg")
        img.filepath_raw = path
        img.file_format = "JPEG"
        img.save(quality=BAKE_JPEG_QUALITY)
        bpy.data.images.remove(img)
        loaded = bpy.data.images.load(path)
        loaded.colorspace_settings.name = colorspace
        return loaded

    color_img = save("wopr_body_color", color, "sRGB")
    orm_img = save("wopr_body_orm", orm, "Non-Color")

    mat = bpy.data.materials.new("wopr_body")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    uv = nt.nodes.new("ShaderNodeUVMap")
    uv.uv_map = "lamp_atlas"
    ct = nt.nodes.new("ShaderNodeTexImage")
    ct.image = color_img
    ot = nt.nodes.new("ShaderNodeTexImage")
    ot.image = orm_img
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    for t in (ct, ot):
        nt.links.new(uv.outputs["UV"], t.inputs["Vector"])
    nt.links.new(ct.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(ot.outputs["Color"], sep.inputs[0])
    nt.links.new(sep.outputs[1], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs[2], bsdf.inputs["Metallic"])
    body.data.materials.clear()
    body.data.materials.append(mat)
    for poly in body.data.polygons:
        poly.material_index = 0
    return mat, (color_img, orm_img)


def patch_glb_samplers(path):
    """Force nearest filtering without mipmaps on every sampler: each lamp is one
    texel of the atlas, so any interpolation would bleed neighbouring lamps."""
    with open(path, "rb") as fh:
        data = fh.read()
    magic, version, _length = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF" and version == 2
    jlen, jtype = struct.unpack_from("<I4s", data, 12)
    assert jtype == b"JSON"
    doc = json.loads(data[20:20 + jlen])
    rest = data[20 + jlen:]
    # the lamp atlas (and a readout) must be sampled nearest; the baked maps not
    images = doc.get("images", [])
    textures = doc.get("textures", [])
    samplers = doc.setdefault("samplers", [])
    nearest = {"magFilter": 9728, "minFilter": 9728, "wrapS": 10497, "wrapT": 10497}
    smooth = {"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}
    samplers[:] = [nearest, smooth]
    for tex in textures:
        name = images[tex["source"]].get("name", "")
        tex["sampler"] = 1 if name.startswith("wopr_body") else 0
    doc.setdefault("extras", {})["wopr"] = {
        "lampAtlas": {"width": TEX_W, "frames": N_FRAMES,
                      "note": "frame f = emissive UV offset v - f/frames"}}
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    out = struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + len(rest))
    out += struct.pack("<I4s", len(js), b"JSON") + js + rest
    with open(path, "wb") as fh:
        fh.write(out)


def export_glb(scene, coll, path, tex_dir, light_path=None, display=None):
    """The cabinet for the web: one mesh with two materials. `wopr_body` is the
    whole cabinet with its wear baked into a colour map and a roughness/metal
    map; `wopr_lamps` is every lamp, lit from the atlas. Procedural shaders
    cannot be carried by glTF, which is why the body is baked. With `display`
    (build_web_display), the readout module stands in the tower window: its
    bezel joins the body and is baked with it, the LED matrix plate it covers
    is left out, and its field and glass are nodes of their own, `readout` and
    `readout_glass`."""
    scene.frame_set(1)
    lit = [o for o in coll.objects if o.name.startswith(("wopr_lamps", "wopr_readout"))]
    covered = [o for o in coll.objects if display and o.name == "window_matrix_plate"]
    parts = [o for o in coll.objects if o not in lit and o not in covered]
    if display:
        parts += display["bezel"]
    body = joined_copy(parts, scene, "WOPR_body")
    mat, images = bake_body(scene, body, tex_dir,
                            {"path": light_path, "hide": parts + covered} if light_path else None)
    centre = (-L / 2, -D / 2, 0.0)
    ob = joined_copy([body] + lit, scene, "WOPR", recentre=centre)
    nodes = [ob]
    if display:
        nodes += [joined_copy([display["field"]], scene, "readout", recentre=centre),
                  joined_copy([display["glass"]], scene, "readout_glass", recentre=centre)]
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in nodes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True, export_apply=True,
        export_yup=True, export_cameras=False, export_lights=False, export_animations=False,
        export_materials="EXPORT", export_texcoords=True, export_normals=True,
        export_image_format="AUTO")
    for o in nodes + [body]:
        me = o.data
        bpy.data.objects.remove(o)
        bpy.data.meshes.remove(me)
    bpy.data.materials.remove(mat)
    for img in images:
        bpy.data.images.remove(img)
    patch_glb_samplers(path)


def export_room(scene, stage, props, path):
    """The room for the web page: its geometry with the light already on it.
    Three materials: `room_floor` and `room` carry baked colour (light times
    surface, stored x WEB_ROOM_SCALE), to be drawn as they are, unlit;
    `room_light` is the lit ceiling panels."""
    import numpy as np
    scene.frame_set(1)
    X0, X1, Y0, Y1, _H = ROOM
    passes = ("DIRECT", "INDIRECT", "DIFFUSE", "EMIT")      # no mirror-like reflections
    vl = bpy.context.view_layer

    floor_src = stage.objects["stage_floor"]
    me = bpy.data.meshes.new("room_floor")
    me.from_pydata([(X0, Y0, 0.0), (X1, Y0, 0.0), (X1, Y1, 0.0), (X0, Y1, 0.0)], [], [(0, 1, 2, 3)])
    uvl = me.uv_layers.new(name="lamp_atlas")
    for loop, uv in zip(uvl.data, ((0, 0), (1, 0), (1, 1), (0, 1))):
        loop.uv = uv
    me.materials.append(floor_src.data.materials[0])
    floor = bpy.data.objects.new("room_floor", me)
    scene.collection.objects.link(floor)
    floor_rgb = bake_light(scene, floor, WEB_ROOM_SIZE, "COMBINED", passes, [floor_src])
    floor.hide_render = True

    others = [o for o in list(stage.objects) + list(props.objects)
              if o.type == "MESH" and o is not floor_src]
    room = joined_copy(others, scene, "room")
    for o in vl.objects:
        o.select_set(False)
    room.select_set(True)
    vl.objects.active = room
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    room_rgb = bake_light(scene, room, WEB_ROOM_SIZE, "COMBINED", passes, others)
    floor.hide_render = False
    for name, rgb in (("floor", floor_rgb), ("room", room_rgb)):
        print(f"WEB: {name} mean {rgb.mean():.3f}, 99th percentile {np.percentile(rgb, 99):.3f}, "
              f"max {rgb.max():.3f} (stored x{WEB_ROOM_SCALE})")

    tmp = os.path.join(os.path.dirname(path), "_room_tmp")
    os.makedirs(tmp, exist_ok=True)
    made = []

    def baked(name, rgb):
        file = os.path.join(tmp, name + ".jpg")
        write_jpeg(file, rgb * WEB_ROOM_SCALE)
        img = bpy.data.images.load(file)
        img.pack()
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Roughness"].default_value = 1.0
        uv = nt.nodes.new("ShaderNodeUVMap")
        uv.uv_map = "lamp_atlas"
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        nt.links.new(uv.outputs["UV"], tex.inputs["Vector"])
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        made.append((mat, img, file))
        return mat

    lit_slots = {i for i, m in enumerate(room.data.materials)
                 if m.name.startswith("stage_troffer_lit")}
    room_mat = baked("room", room_rgb)
    light_mat = principled("room_light", (1.0, 1.0, 1.0), rough=1.0)
    lit_faces = [p.material_index in lit_slots for p in room.data.polygons]
    room.data.materials.clear()
    room.data.materials.append(room_mat)
    room.data.materials.append(light_mat)
    for poly, is_lit in zip(room.data.polygons, lit_faces):
        poly.material_index = 1 if is_lit else 0
    floor.data.materials.clear()
    floor.data.materials.append(baked("room_floor", floor_rgb))

    ob = joined_copy([floor, room], scene, "ROOM", recentre=(-L / 2, -D / 2, 0.0))
    for o in vl.objects:
        o.select_set(False)
    ob.select_set(True)
    vl.objects.active = ob
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True, export_apply=True,
        export_yup=True, export_cameras=False, export_lights=False, export_animations=False,
        export_materials="EXPORT", export_texcoords=True, export_normals=True,
        export_image_format="AUTO")
    for o in (ob, room, floor):
        me = o.data
        bpy.data.objects.remove(o)
        bpy.data.meshes.remove(me)
    bpy.data.materials.remove(light_mat)
    for mat, img, file in made:
        bpy.data.materials.remove(mat)
        bpy.data.images.remove(img)
        os.remove(file)
    os.rmdir(tmp)


# --------------------------------------------------------------------------
# Main
# --------------------------------------------------------------------------


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(prog="build_wopr.py")
    ap.add_argument("--render", default="")
    ap.add_argument("--samples", type=int, default=200)
    ap.add_argument("--scale", type=int, default=100)
    ap.add_argument("--frame", type=int, default=1)
    ap.add_argument("--no-save", action="store_true")
    ap.add_argument("--video", default="", help="drift, film and/or cuts, comma-separated")
    ap.add_argument("--video-samples", type=int, default=96)
    ap.add_argument("--video-scale", type=int, default=100)
    ap.add_argument("--film-size", default="", help="frame size for film/cuts, e.g. 1280x720")
    ap.add_argument("--video-range", default="", help="first,last frame (for tests)")
    ap.add_argument("--film-stills", default="", help="frames of film.mp4 to render as PNGs")
    ap.add_argument("--display", choices=("lamps", "readout"), default=TOWER_DISPLAY)
    ap.add_argument("--wear", type=float, default=WEAR)
    ap.add_argument("--web", action="store_true",
                    help="also bake the room's light for the web page (web/)")
    ap.add_argument("--web-samples", type=int, default=WEB_BAKE_SAMPLES,
                    help="samples a texel for those bakes (fewer while trying things out)")
    ap.add_argument("--out", default=os.path.join(OUT, "renders"))
    return ap.parse_args(argv)


def main():
    global TOWER_DISPLAY, WEAR, WEB_BAKE_SAMPLES
    args = parse_args()
    TOWER_DISPLAY, WEAR, WEB_BAKE_SAMPLES = args.display, args.wear, args.web_samples
    scene = reset()
    wopr = collection("WOPR", scene)
    stage = collection("Stage", scene)
    cam_coll = collection("Cameras", scene)

    mats = make_materials(wear_anchors())
    geo = build_cabinet(wopr, mats)
    lamps, img, mapping, _lamp_obj, states = build_lamps(wopr, mats, geo)
    font_used = build_lettering(wopr, mats)
    film_room = collection("FilmRoom", scene)
    build_stage(scene, stage, film_room)
    film_glass = build_film_room(film_room)
    build_props(collection("Props", scene), mats)
    build_slot_glow(stage, geo)
    cams = build_cameras(cam_coll)
    drift_cam = build_shot(cam_coll, "drift")
    insert_mapping, insert_list = build_insert(collection("Insert", scene))
    cuts = build_cuts(scene, cam_coll, insert_mapping, insert_list)
    move_frames = SHOTS["film"]["frames"]
    move_cam = build_shot(cam_coll, "film", MOVE_START)
    display, display_mapping, display_list = build_display(collection("Display", scene), geo,
                                                           move_frames)
    web_display = (build_web_display(collection("WebDisplay", scene), geo)
                   if TOWER_DISPLAY == "lamps" else None)
    loc = display_mapping.inputs["Location"]
    for k, (offset, _grid) in enumerate(display_list):
        loc.default_value[1] = -k / len(display_list)
        loc.keyframe_insert("default_value", index=1, frame=MOVE_START + offset)
    loc.default_value[1] = 0.0
    assert hold_keys(display_mapping.id_data) > 0, "display keys not found"
    # As the move goes in on the display the stop is opened a little, as an
    # operator would for a dim subject; the film exposes its insert for the
    # display alone. Every frame before the push keeps EXPOSURE.
    t0, t1, stops = FILM_PUSH
    for t, value in ((t0, EXPOSURE), (t1, EXPOSURE + stops)):
        scene.view_settings.exposure = value
        scene.keyframe_insert("view_settings.exposure", frame=MOVE_START + round(t * FPS))
    scene.view_settings.exposure = EXPOSURE
    scene.camera = cams["hero"]
    animate_lamps(scene, mapping, MOVE_START + move_frames)
    setup_render(scene, args.samples, args.scale)
    setup_glare(scene)

    tris = sum(len(p.vertices) - 2 for o in wopr.objects if o.type == "MESH"
               for p in o.data.polygons)
    lit = sum(1 for s in states[0] if s > 0)
    print(f"WOPR: {len(wopr.objects)} parts, {tris} triangles, {len(lamps.meta)} lamps "
          f"({lit} lit in frame 0), atlas {TEX_W}x{lamps.rows * N_FRAMES}, font: {font_used}")

    if not args.no_save:
        tex_dir = os.path.join(OUT, "textures")
        os.makedirs(tex_dir, exist_ok=True)
        img.filepath_raw = os.path.join(tex_dir, "lamp_atlas.png")
        img.file_format = "PNG"
        img.save()
        with open(os.path.join(tex_dir, "lamp_atlas.json"), "w") as fh:
            json.dump({
                "width": TEX_W, "rows_per_frame": lamps.rows, "frames": N_FRAMES,
                "hold_scene_frames": HOLD, "fps": FPS, "seed": SEED,
                "colors": COLORS,
                "lamps": [[m["i"], m["group"], m["color"]] for m in lamps.meta],
            }, fh, separators=(",", ":"))
        img.pack()
        web = os.path.join(OUT, "web")
        if args.web:
            os.makedirs(web, exist_ok=True)
        export_glb(scene, wopr, os.path.join(OUT, "wopr.glb"), tex_dir,
                   os.path.join(web, "wopr-light.jpg") if args.web else None, web_display)
        if args.web:
            export_room(scene, stage, bpy.data.collections["Props"], os.path.join(web, "room.glb"))
            print("SAVED web/wopr-light.jpg, web/room.glb")
        bpy.context.preferences.filepaths.save_version = 0      # no wopr.blend1
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "wopr.blend"), compress=True)
        print("SAVED wopr.blend, wopr.glb")

    views = [v for v in args.render.split(",") if v]
    if "all" in views:
        views = ["hero", "front", "side", "detail", "tower", "back", "clay"]
    if views:
        os.makedirs(args.out, exist_ok=True)
        scene.frame_set(args.frame)
        for v in views:
            if v == "display":      # the display's last state: the end of the move
                scene.frame_set(MOVE_START + move_frames - 1)
                film_look(scene, film_room, film_glass, True)
            render_view(scene, v, cams, stage, args.out, display)
            film_look(scene, film_room, film_glass, False)
            scene.frame_set(args.frame)
    for f in [int(v) for v in args.film_stills.split(",") if v]:
        os.makedirs(args.out, exist_ok=True)
        scene.frame_set(MOVE_START + f - 1)
        scene.camera = move_cam
        show_display(display, True)
        film_look(scene, film_room, film_glass, True)
        scene.render.filepath = os.path.join(args.out, f"film_{f:04d}.png")
        bpy.ops.render.render(write_still=True)
        print("RENDERED", scene.render.filepath)
        film_look(scene, film_room, film_glass, False)
        show_display(display, False)
        scene.camera = cams["hero"]
        scene.frame_set(1)
    for name in [v for v in args.video.split(",") if v]:
        os.makedirs(args.out, exist_ok=True)
        span = tuple(int(v) for v in args.video_range.split(",")) if args.video_range else None
        path = os.path.join(args.out, f"{name}.mp4")
        if name == "drift":
            render_video(scene, path, args.video_samples, args.video_scale,
                         span or (1, SHOTS["drift"]["frames"]), drift_cam)
        elif name == "film":
            a, b = span or (1, move_frames)
            size = tuple(int(v) for v in args.film_size.lower().split("x")) if args.film_size else None
            show_display(display, True)
            film_look(scene, film_room, film_glass, True)
            render_video(scene, path, args.video_samples, args.video_scale,
                         (MOVE_START + a - 1, MOVE_START + b - 1), move_cam, size=size)
            film_look(scene, film_room, film_glass, False)
            show_display(display, False)
            scene.frame_set(1)
        elif name == "cuts":
            a, b = span or (1, cuts_frames())
            cut_markers(scene, cuts, True)
            size = tuple(int(v) for v in args.film_size.lower().split("x")) if args.film_size else None
            render_video(scene, path, args.video_samples, args.video_scale,
                         (CUTS_START + a - 1, CUTS_START + b - 1), size=size)
            cut_markers(scene, cuts, False)
            scene.frame_set(1)
        else:
            raise SystemExit(f"unknown video {name!r}: use drift, film or cuts")


if __name__ == "__main__":
    main()
