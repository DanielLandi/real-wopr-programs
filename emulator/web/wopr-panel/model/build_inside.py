"""The W.O.P.R. cabinet's skins as separate parts, for the page that takes the
machine apart (/panel/inside/).

    blender --background --factory-startup --python build_inside.py
    blender --background --factory-startup --python build_inside.py -- --out /some/dir

Writes build/web/wopr-skins.glb: the same cabinet build_wopr.py builds (it is imported
from there, so the proportions, the lamp positions and the lettering are the
same), cut into the pieces a fitter would lift off, each a named node:

    lid_front, lid_rear     the two lids, with the brushed ceiling of each slot
    spine                   the cover of the taller band between them
    hood                    the tower, its window cut right through, the lettering
    end_right               the low block right of the tower and the base's right end
    end_left                the base's left end, with its lettering
    skirt_front, skirt_rear the base's long sides: hatches, latches, rivet plates
    tray_front, tray_rear   the neck, the brushed shelf and the block that closes each slot
    panel_front, panel_rear the lamp face plates of the slots, with their lamps
    window                  the tower window's panel, its lamp clusters and bar graphs,
                            and the readout's module (bezel, screws, dark field)
    plinth

Every block of the cabinet is a closed solid in build_wopr.py. Here each is
opened into a shell (its underside taken off, and for the tower the back of
the window recess), because the page shows the insides. Nothing is baked: the
materials are flat and named, and the page lights them itself.

Each lamp's faces map to one texel of a 32 x 52 image, lamp i at column i % 32,
row i // 32, the row counted from the top: the layout the page's lamp code
(lamps.ts, lampdata.ts) already uses. The tower window's LED matrix is left
out: the readout's module stands there, as in wopr.glb.

Axes and origin as wopr.glb: Y up, front facing +Z, origin at the centre of
the footprint on the floor.
"""

import argparse
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_wopr as W  # noqa: E402

LAMP_ROWS = 52

# Where the base's wrap-round skin is cut into its four pieces.
CUT_LEFT = 0.165
CUT_RIGHT = W.TOWER_X1 + 0.05
CUT_MID = W.D / 2
# The opening in the base's top (x0, x1, y0, y1): inside the outline of
# everything that stands on it, so the flange round it is all that shows.
FLANGE = 0.15
TOP_HOLE = (0.2, W.TOWER_X1 + 0.05, FLANGE, W.D - FLANGE)


def flat_materials():
    """build_wopr.py's materials without their procedural wear, which glTF
    cannot carry. Same names, same base values."""
    p = W.principled
    return {
        "paint": p("wopr_paint", (0.085, 0.099, 0.100), rough=0.40),
        "plinth": p("wopr_plinth", (0.014, 0.015, 0.016), rough=0.55),
        "shelf": p("wopr_shelf_aluminium", (0.72, 0.72, 0.73), rough=0.24, metal=1.0),
        "face": p("wopr_panel_face", (0.40, 0.40, 0.41), rough=0.5, metal=0.15),
        "label": p("wopr_label_strip", (0.62, 0.62, 0.60), rough=0.45, metal=0.6),
        "dark": p("wopr_dark", (0.008, 0.008, 0.009), rough=0.5),
        "window": p("wopr_window_panel", (0.018, 0.018, 0.02), rough=0.45),
        "chrome": p("wopr_chrome", (0.82, 0.82, 0.83), rough=0.26, metal=1.0),
        "letter": p("wopr_lettering", (0.60, 0.61, 0.60), rough=0.55),
        "bezel": p("wopr_readout_bezel", (0.012, 0.012, 0.013), rough=0.38),
        "screw": p("wopr_readout_screw", (0.06, 0.06, 0.06), rough=0.45, metal=0.7),
        "field": p("wopr_readout_field", (0.004, 0.004, 0.005), rough=0.3),
    }


def edit(obj, fn):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    fn(bm)
    bm.normal_update()
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def drop_faces(obj, test):
    """Delete the faces `test(face)` picks."""
    def go(bm):
        gone = [f for f in bm.faces if test(f)]
        bmesh.ops.delete(bm, geom=gone, context="FACES")
    edit(obj, go)


def keep_side(obj, point, normal, keep_positive):
    """Cut the mesh with a plane and keep one side of it."""
    def go(bm):
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=Vector(point), plane_no=Vector(normal),
                               clear_inner=keep_positive, clear_outer=not keep_positive)
    edit(obj, go)


def copy_of(obj, name, coll):
    dup = obj.copy()
    dup.data = obj.data.copy()
    dup.name = name
    coll.objects.link(dup)
    return dup


def open_underneath(obj, limit=-0.5):
    drop_faces(obj, lambda f: f.normal.z < limit)


def lamp_mesh(lamps, name, pick, coll, mat):
    """The lamps `pick(meta)` chooses, as one mesh, with the page's UVs."""
    verts, faces, uvs, remap = [], [], [], {}
    for face, li in zip(lamps.faces, lamps.face_lamp):
        if not pick(lamps.meta[li]):
            continue
        out = []
        for vi in face:
            if vi not in remap:
                remap[vi] = len(verts)
                verts.append(lamps.verts[vi])
            out.append(remap[vi])
        faces.append(out)
        uvs.append(((li % W.TEX_W + 0.5) / W.TEX_W, 1.0 - (li // W.TEX_W + 0.5) / LAMP_ROWS))
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    layer = me.uv_layers.new(name="lamp_atlas")
    for poly in me.polygons:
        for li in poly.loop_indices:
            layer.data[li].uv = uvs[poly.index]
        poly.use_smooth = True
    return W.new_obj(name, me, coll, mat)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(W.OUT, "web"))
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    args = ap.parse_args(argv)

    W.TOWER_DISPLAY = "lamps"
    scene = W.reset()
    coll = W.collection("WOPR", scene)
    mats = flat_materials()
    geo = W.build_cabinet(coll, mats)
    lamps, _img, _mapping, lamp_obj, _states = W.build_lamps(coll, mats, geo)
    lamp_mat = lamp_obj.data.materials[0]
    bpy.data.objects.remove(lamp_obj)
    W.build_lettering(coll, mats)
    assert lamps.rows == LAMP_ROWS, lamps.rows
    # The readout's module in the tower window, as wopr.glb has it: its bezel
    # and screws, and the field the page's readout is drawn on. Flat materials.
    display = W.build_web_display(coll, geo)
    for o in display["bezel"]:
        o.data.materials.clear()
        o.data.materials.append(mats["screw" if "screw" in o.name else "bezel"])
    display["field"].data.materials.clear()
    display["field"].data.materials.append(mats["field"])
    bpy.data.objects.remove(display["glass"])

    ob = {o.name: o for o in coll.objects}

    # --- open every solid into a shell --------------------------------------
    for name in ("lid", "lid_rear", "spine", "shoulder"):
        open_underneath(ob[name])
    # The tower: its underside, and the back of the window recess, so that the
    # window is a hole and the lamp panel can be a part of its own.
    open_underneath(ob["tower"])
    y_back = W.TOWER_Y0 + W.WIN_DEPTH
    drop_faces(ob["tower"], lambda f: f.normal.y < -0.9
               and abs(f.calc_center_median().y - y_back) < 0.004)
    # the low block's face against the tower
    drop_faces(ob["shoulder"], lambda f: f.normal.x < -0.9)
    # The base is a skin all the way round, with a flange along its top that
    # the lids' necks, the spine and the tower stand on: no underside, and its
    # top cut out inside the flange.
    W.cut(ob["base"], TOP_HOLE[0], TOP_HOLE[1], TOP_HOLE[2], TOP_HOLE[3], W.BASE_Z1 - 0.06,
          W.BASE_Z1 + 0.05)
    drop_faces(ob["base"], lambda f: f.normal.z < -0.9
               or (f.normal.z > 0.9 and f.calc_center_median().z < W.BASE_Z1 - 0.03))
    # The slot's lamp block: only the faces the lamps are on.
    for name, out in (("slot_panel", -1.0), ("slot_panel_rear", 1.0)):
        drop_faces(ob[name], lambda f, out=out: not (f.normal.y * out > 0.9 or f.normal.x < -0.9))
    # The tower's hatch boxes: only what stands forward of the base.
    keep_side(ob["tower_box"], (0, 0.002, 0), (0, -1, 0), True)
    keep_side(ob["tower_box_rear"], (0, W.D - 0.002, 0), (0, 1, 0), True)
    for name in ("tower_box", "tower_box_rear"):
        drop_faces(ob[name], lambda f: abs(f.normal.z) > 0.9)
    # the slots' necks and closing blocks stand on the frame: open below
    for name in ("slot_neck", "slot_neck_rear", "slot_pillar", "slot_pillar_rear"):
        open_underneath(ob[name], -0.9)

    # --- the base's skin in four pieces ---------------------------------------
    base = ob.pop("base")
    pieces = {}
    left = copy_of(base, "base_left", coll)
    keep_side(left, (CUT_LEFT, 0, 0), (-1, 0, 0), True)
    pieces["end_left"] = left
    right = copy_of(base, "base_right", coll)
    keep_side(right, (CUT_RIGHT, 0, 0), (1, 0, 0), True)
    pieces["end_right"] = right
    for name, normal in (("skirt_front", (0, -1, 0)), ("skirt_rear", (0, 1, 0))):
        part = copy_of(base, "base_" + name, coll)
        keep_side(part, (CUT_LEFT, 0, 0), (1, 0, 0), True)
        keep_side(part, (CUT_RIGHT, 0, 0), (-1, 0, 0), True)
        keep_side(part, (0, CUT_MID, 0), normal, True)
        # of the base's top, a skirt keeps only the flange along its own face
        # (the strips along the ends would hang from it when it is laid down)
        edge = FLANGE if normal[1] < 0 else W.D - FLANGE
        keep_side(part, (0, edge, 0), normal, True)
        pieces[name] = part
    bpy.data.objects.remove(base)

    # --- lamps, one mesh a part ------------------------------------------------
    lamp_parts = {
        "panel_front": lamp_mesh(lamps, "lamps_front", lambda m: m.get("face") in ("front", "end"),
                                 coll, lamp_mat),
        "panel_rear": lamp_mesh(lamps, "lamps_rear",
                                lambda m: m.get("face") in ("rear", "rear_end"), coll, lamp_mat),
        "window": lamp_mesh(lamps, "lamps_window",
                            lambda m: m["group"] in ("eye", "bar", "hole"), coll, lamp_mat),
    }

    # --- which object goes to which node -------------------------------------
    def node_of(name):
        rear = name.endswith("_rear") or "_rear_" in name
        side = "rear" if rear else "front"
        if name == "plinth":
            return "plinth"
        if name.startswith("lid") or name.startswith("slot_ceiling"):
            return "lid_" + side
        if name == "spine":
            return "spine"
        if name == "tower" or name.startswith("lettering_front"):
            return "hood"
        if name == "shoulder":
            return "end_right"
        if name.startswith("lettering_end"):
            return "end_left"
        if name.startswith(("hatch_", "rivet", "tower_box")):
            return "skirt_" + side
        if name.startswith(("slot_neck", "slot_shelf", "slot_pillar")):
            return "tray_" + side
        if name.startswith("slot_panel"):
            return "panel_" + side
        if name.startswith("panel_"):          # label strips and seams of the lamp faces
            return "panel_rear" if "_rear" in name else "panel_front"
        if name.startswith("window_panel"):
            return "window"
        if name.startswith("window_matrix"):
            return None                        # the readout's module covers it
        if name.startswith(("readout_", "display_readout")):
            return "window"
        raise SystemExit(f"build_inside: no part for {name!r}")

    groups = {}
    for name, o in ob.items():
        node = node_of(name)
        if node is None:
            continue
        groups.setdefault(node, []).append(o)
    for node, o in list(pieces.items()) + list(lamp_parts.items()):
        groups.setdefault(node, []).append(o)

    # the nodes take the names; what they are made from gives them up
    for members in groups.values():
        for o in members:
            o.name = "src_" + o.name
    centre = (-W.L / 2, -W.D / 2, 0.0)
    nodes = []
    for node in sorted(groups):
        joined = W.joined_copy(groups[node], scene, node, recentre=centre)
        nodes.append(joined)
        tris = sum(len(p.vertices) - 2 for p in joined.data.polygons)
        print(f"INSIDE {node}: {len(groups[node])} objects, {tris} triangles")

    os.makedirs(args.out, exist_ok=True)
    path = os.path.join(args.out, "wopr-skins.glb")
    bpy.context.view_layer.update()
    for o in scene.objects:
        o.select_set(False)
    for o in nodes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = nodes[0]
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True, export_apply=True,
        export_yup=True, export_cameras=False, export_lights=False, export_animations=False,
        export_materials="EXPORT", export_texcoords=True, export_normals=True,
        export_image_format="NONE")
    print(f"INSIDE wrote {path}: {os.path.getsize(path)} bytes")


if __name__ == "__main__":
    main()
