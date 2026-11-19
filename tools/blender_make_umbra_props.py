# Builds the furniture of UMBRA BIOSYSTEMS for Nachtwache (v0.95, Henry: more and more
# detailed assets for the new rooms - the lobby, the transit hub, the research cascade):
# things that Poly Haven has nothing like, modelled here from bevelled parts with plain
# materials (colour, roughness, metal, light) and written as one GLB each into
# assets/hive/umbra/models/<name>.glb. The game puts them in with UmbraProps.prop().
#
#   blender --background --factory-startup --python tools/blender_make_umbra_props.py -- [--only vending,kiosk]
#           [--render <folder>] [--gpu]
#
# Modelling space: x = right, y = forward (the side one stands before), z = up, metres; the
# origin on the floor under the middle. glTF turns +y forward into Godot's +z (the front of
# a model looks along +z there, as UmbraProps expects).
import bpy, bmesh, sys, os, math
from mathutils import Vector, Matrix

ARGV = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def arg(name, default=None):
    if name in ARGV and ARGV.index(name) + 1 < len(ARGV):
        return ARGV[ARGV.index(name) + 1]
    return default


HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "hive", "umbra", "models")
ONLY = [x for x in (arg("--only", "") or "").split(",") if x]
RENDER = arg("--render")
GPU = "--gpu" in ARGV
MATS = {}


# ------------------------------------------------------------------ shapes
def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()


def mat(name, colour, rough=0.5, metal=0.0, emit=0.0, alpha=1.0):
    key = name
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*colour, 1.0)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if emit > 0.0:
        p.inputs["Emission Color"].default_value = (*colour, 1.0)
        p.inputs["Emission Strength"].default_value = emit
    if alpha < 1.0:
        p.inputs["Alpha"].default_value = alpha
        if hasattr(m, "surface_render_method"):
            m.surface_render_method = "BLENDED"
        if hasattr(m, "blend_method"):
            m.blend_method = "BLEND"
    MATS[key] = m
    return m


def obj_from(name, bm, material):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    o = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(material)
    return o


def bevel(o, width, segments=2):
    if width <= 0.0:
        return o
    mod = o.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(35.0)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return o


def box(name, low, high, material, round_=0.0, segments=2):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    low, high = Vector(low), Vector(high)
    bmesh.ops.scale(bm, vec=high - low, verts=bm.verts)
    bmesh.ops.translate(bm, vec=(high + low) * 0.5, verts=bm.verts)
    return bevel(obj_from(name, bm, material), round_, segments)


def cut(o, cutter):
    """Takes the box `cutter` out of `o` (a hollow to see into) and throws the cutter away."""
    mod = o.modifiers.new("Cut", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cutter
    mod.solver = "EXACT"
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter, do_unlink=True)
    return o


def cyl(name, start, end, radius, material, segments=24, radius2=None, round_=0.0):
    start, end = Vector(start), Vector(end)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments, radius1=radius,
                          radius2=radius if radius2 is None else radius2, depth=(end - start).length)
    rot = Vector((0, 0, 1)).rotation_difference((end - start).normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation((start + end) * 0.5) @ rot, verts=bm.verts)
    return bevel(obj_from(name, bm, material), round_, 2)


def torus(name, centre, axis, major, minor, material, segments=32):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=segments, minor_segments=8, location=centre)
    o = bpy.context.active_object
    o.name = name
    o.rotation_euler = Vector((0, 0, 1)).rotation_difference(Vector(axis)).to_euler()
    o.data.materials.append(material)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return o


def text(name, words, at, size, material, facing=(0, -1, 0)):
    """Flat lettering standing up, read from the side `facing` looks to."""
    curve = bpy.data.curves.new(name, "FONT")
    curve.body = words
    curve.size = size
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.extrude = 0.0008
    o = bpy.data.objects.new(name, curve)
    bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.object.convert(target="MESH")
    o = bpy.context.view_layer.objects.active
    yaw = math.atan2(facing[0], -facing[1])
    o.data.transform(Matrix.Translation(at) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "X"))
    o.data.materials.clear()
    o.data.materials.append(material)
    return o


def mark(prefix, at, size, facing=(0, -1, 0)):
    """The company's eclipse: a white ring, a dark disc a little off its middle, a red
    crescent, on a face looking `facing` (-y: the front)."""
    out = Vector(facing)
    ring = torus(prefix + "Ring", Vector(at) + out * 0.002, out, size * 0.42, size * 0.06, MATS["white"])
    disc = cyl(prefix + "Disc", Vector(at) + out * 0.001, Vector(at) + out * 0.006, size * 0.36, MATS["ink"], 24)
    disc.location += Vector((-size * 0.06, 0, 0)) if abs(out.y) > 0.5 else Vector((0, -size * 0.06, 0))
    glow = torus(prefix + "Corona", Vector(at) + out * 0.004 + (Vector((size * 0.1, 0, 0)) if abs(out.y) > 0.5 else Vector((0, size * 0.1, 0))), out, size * 0.4, size * 0.03, MATS["red_light"])
    return [ring, disc, glow]


def finish(name, parts):
    """Joins the parts into one object named `name`, smooths it, writes the GLB."""
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    bpy.ops.object.shade_auto_smooth(angle=math.radians(35.0)) if hasattr(bpy.ops.object, "shade_auto_smooth") else None
    os.makedirs(OUT, exist_ok=True)
    path = os.path.abspath(os.path.join(OUT, name + ".glb"))
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_materials="EXPORT", export_animations=False)
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    print("BUILT", name, "triangles", tris, os.path.getsize(path), "bytes")
    return o


def materials():
    mat("navy", (0.03, 0.05, 0.11), 0.45, 0.2)
    mat("steel", (0.62, 0.64, 0.66), 0.32, 1.0)
    mat("dark", (0.02, 0.022, 0.025), 0.6, 0.3)
    mat("white", (0.86, 0.87, 0.88), 0.4, 0.0)
    mat("ink", (0.012, 0.012, 0.014), 0.5, 0.0)
    mat("rubber", (0.015, 0.015, 0.016), 0.9, 0.0)
    mat("glass", (0.2, 0.26, 0.3), 0.05, 0.0, alpha=0.14)
    mat("red_light", (1.0, 0.12, 0.08), 0.5, 0.0, emit=6.0)
    mat("blue_light", (0.3, 0.65, 1.0), 0.5, 0.0, emit=5.0)
    mat("white_light", (1.0, 0.97, 0.92), 0.5, 0.0, emit=5.0)
    mat("green_light", (0.25, 1.0, 0.45), 0.5, 0.0, emit=5.0)
    mat("screen", (0.15, 0.55, 0.9), 0.3, 0.0, emit=2.5)
    mat("can_red", (0.7, 0.06, 0.06), 0.35, 0.6)
    mat("can_blue", (0.06, 0.2, 0.7), 0.35, 0.6)
    mat("can_green", (0.1, 0.5, 0.15), 0.35, 0.6)
    mat("snack_yellow", (0.85, 0.65, 0.1), 0.6, 0.0)
    mat("snack_orange", (0.85, 0.35, 0.08), 0.6, 0.0)
    mat("water", (0.35, 0.65, 0.95), 0.05, 0.0, alpha=0.45)
    mat("smoke", (0.03, 0.035, 0.04), 0.05, 0.3, alpha=0.6)
    mat("tube", (0.55, 0.57, 0.6), 0.35, 1.0)


# ------------------------------------------------------------------ the things
def vending():
    """A drinks and snacks machine of the company: navy body, a lit window with five
    shelves of coils and goods, the keypad and screen beside it, the mark on its side."""
    p = []
    w, d, h = 0.92, 0.82, 1.86
    gx0, gx1, gz0, gz1 = -w / 2 + 0.05, w / 2 - 0.26, 0.42, h - 0.12
    body = box("Body", (-w / 2, -d / 2 + 0.02, 0.06), (w / 2, d / 2, h), MATS["navy"], 0.012)
    # The window: a hollow behind the glass with a lit back, shelves with coils, goods on them.
    cut(body, box("hollow", (gx0, -d / 2, gz0), (gx1, -d / 2 + 0.31, gz1), MATS["navy"]))
    p.append(body)
    p.append(box("Foot", (-w / 2 + 0.03, -d / 2 + 0.05, 0.0), (w / 2 - 0.03, d / 2 - 0.03, 0.07), MATS["rubber"], 0.006))
    p.append(box("BackLight", (gx0 + 0.01, -d / 2 + 0.3, gz0 + 0.01), (gx1 - 0.01, -d / 2 + 0.31, gz1 - 0.01), MATS["white_light"]))
    goods = ["can_red", "can_blue", "snack_yellow", "can_green", "snack_orange"]
    for row in range(5):
        z = gz0 + 0.06 + row * (gz1 - gz0 - 0.1) / 5.0
        p.append(box("Shelf%d" % row, (gx0 + 0.01, -d / 2 + 0.05, z - 0.008), (gx1 - 0.01, -d / 2 + 0.3, z), MATS["steel"]))
        cols = 5
        for c in range(cols):
            x = gx0 + 0.06 + c * (gx1 - gx0 - 0.1) / (cols - 1)
            p.append(torus("Coil", (x, -d / 2 + 0.16, z + 0.04), (0, 1, 0), 0.035, 0.004, MATS["steel"], 16))
            g = goods[(row + c) % len(goods)]
            if g.startswith("can"):
                p.append(cyl("Can", (x, -d / 2 + 0.09, z), (x, -d / 2 + 0.09, z + 0.12), 0.03, MATS[g], 14))
            else:
                p.append(box("Snack", (x - 0.04, -d / 2 + 0.07, z), (x + 0.04, -d / 2 + 0.1, z + 0.13), MATS[g], 0.004))
    p.append(box("Glass", (gx0, -d / 2 + 0.005, gz0), (gx1, -d / 2 + 0.02, gz1), MATS["glass"]))
    for z in (gz0 - 0.015, gz1 + 0.015):
        p.append(box("Trim", (gx0 - 0.02, -d / 2, z - 0.015), (gx1 + 0.02, -d / 2 + 0.03, z + 0.015), MATS["steel"], 0.004))
    # The panel: screen, keypad, coin slot, card reader.
    px = w / 2 - 0.13
    p.append(box("Panel", (px - 0.1, -d / 2 + 0.005, 0.5), (px + 0.1, -d / 2 + 0.025, h - 0.14), MATS["dark"], 0.004))
    p.append(box("Screen", (px - 0.075, -d / 2, 1.3), (px + 0.075, -d / 2 + 0.006, 1.42), MATS["screen"]))
    for r in range(4):
        for c in range(3):
            p.append(box("Key", (px - 0.06 + c * 0.045 - 0.016, -d / 2 - 0.004, 1.05 + r * 0.05 - 0.016), (px - 0.06 + c * 0.045 + 0.016, -d / 2 + 0.006, 1.05 + r * 0.05 + 0.016), MATS["steel"], 0.003))
    p.append(box("Coin", (px - 0.01, -d / 2 - 0.004, 0.95), (px + 0.01, -d / 2 + 0.006, 0.99), MATS["ink"]))
    p.append(box("Reader", (px - 0.05, -d / 2 - 0.008, 0.82), (px + 0.05, -d / 2 + 0.006, 0.9), MATS["ink"], 0.004))
    p.append(box("ReaderLed", (px - 0.03, -d / 2 - 0.01, 0.885), (px + 0.03, -d / 2 - 0.006, 0.892), MATS["green_light"]))
    # The flap where it falls out.
    p.append(box("Flap", (gx0 + 0.04, -d / 2 - 0.01, 0.16), (gx1 - 0.04, -d / 2 + 0.03, 0.34), MATS["dark"], 0.01))
    p.append(box("FlapBar", (gx0 + 0.08, -d / 2 - 0.02, 0.3), (gx1 - 0.08, -d / 2 - 0.005, 0.32), MATS["steel"], 0.004))
    # The lit sign on top and the mark on its side.
    p.append(box("Sign", (-w / 2 + 0.02, -d / 2 - 0.005, h - 0.11), (w / 2 - 0.02, -d / 2 + 0.02, h - 0.02), MATS["blue_light"]))
    p.append(text("Name", "UMBRA  REFRESH", Vector((0, -d / 2 - 0.007, h - 0.065)), 0.05, MATS["white"]))
    p += mark("Mark", (w / 2 + 0.001, 0.0, 1.2), 0.38, (1, 0, 0))
    return finish("vending", p)


def kiosk():
    """A touch terminal on a pedestal: a slanted screen with the hub's map, a card reader,
    the mark under the screen."""
    p = []
    p.append(box("Base", (-0.28, -0.22, 0.0), (0.28, 0.22, 0.04), MATS["steel"], 0.01))
    p.append(box("Post", (-0.12, -0.08, 0.04), (0.12, 0.08, 1.0), MATS["navy"], 0.02, 3))
    head = [box("Head", (-0.32, -0.04, -0.24), (0.32, 0.04, 0.24), MATS["navy"], 0.015)]
    head.append(box("Bezel", (-0.3, -0.046, -0.22), (0.3, -0.04, 0.22), MATS["ink"]))
    head.append(box("Map", (-0.27, -0.05, -0.19), (0.27, -0.046, 0.19), MATS["screen"]))
    for k in range(5):
        head.append(box("Line", (-0.24 + k * 0.1, -0.052, -0.15 + (k % 2) * 0.12), (-0.18 + k * 0.1, -0.05, 0.12 - (k % 3) * 0.05), MATS["white_light"]))
    for o in head:
        o.data.transform(Matrix.Translation((0, 0, 1.18)) @ Matrix.Rotation(math.radians(-28.0), 4, "X"))
    p += head
    p.append(box("Reader", (0.06, -0.1, 0.84), (0.11, -0.08, 0.92), MATS["ink"]))
    p.append(box("ReaderLed", (0.07, -0.103, 0.905), (0.1, -0.1, 0.91), MATS["green_light"]))
    p += mark("Mark", (0.0, -0.081, 0.6), 0.16, (0, -1, 0))
    return finish("kiosk", p)


def scanner():
    """A walk-through scanner (as at a gate): two pillars of white with a strip of light,
    a lintel with its lamp, mats on the floor between them."""
    p = []
    inner, deep, tall = 0.9, 0.5, 2.15
    for side in (-1.0, 1.0):
        x0 = side * inner / 2
        x1 = side * (inner / 2 + 0.16)
        lo, hi = min(x0, x1), max(x0, x1)
        p.append(box("Pillar", (lo, -deep / 2, 0.0), (hi, deep / 2, tall), MATS["white"], 0.02, 3))
        p.append(box("Strip", (lo + 0.02 if side < 0 else lo - 0.002, -deep / 2 + 0.06, 0.2), (hi + 0.002 if side < 0 else hi - 0.02, deep / 2 - 0.06, tall - 0.2), MATS["blue_light"]))
        p.append(box("Foot", (lo - 0.02, -deep / 2 - 0.02, 0.0), (hi + 0.02, deep / 2 + 0.02, 0.06), MATS["dark"], 0.01))
    p.append(box("Lintel", (-inner / 2 - 0.16, -deep / 2, tall), (inner / 2 + 0.16, deep / 2, tall + 0.2), MATS["white"], 0.02, 3))
    p.append(box("Display", (-0.2, -deep / 2 - 0.006, tall + 0.05), (0.2, -deep / 2 + 0.01, tall + 0.15), MATS["ink"]))
    p.append(box("Lamp", (-0.16, -deep / 2 - 0.01, tall + 0.07), (0.16, -deep / 2, tall + 0.13), MATS["green_light"]))
    p.append(box("Mat", (-inner / 2, -0.6, 0.0), (inner / 2, 0.6, 0.012), MATS["rubber"]))
    return finish("scanner", p)


def trolley():
    """A luggage trolley of tubes: a deck with a lip, a bent handle, two big wheels, a
    case on it."""
    p = []
    p.append(box("Deck", (-0.3, -0.25, 0.12), (0.3, 0.45, 0.15), MATS["steel"], 0.008))
    p.append(box("Lip", (-0.3, -0.27, 0.12), (0.3, -0.24, 0.24), MATS["steel"], 0.006))
    for side in (-0.28, 0.28):
        p.append(cyl("Upright", (side, 0.45, 0.14), (side, 0.42, 1.05), 0.016, MATS["tube"], 12))
        p.append(cyl("Wheel", (side + (0.03 if side > 0 else -0.03), 0.38, 0.13), (side + (0.07 if side > 0 else -0.07), 0.38, 0.13), 0.13, MATS["rubber"], 20))
        p.append(cyl("Hub", (side + (0.07 if side > 0 else -0.07), 0.38, 0.13), (side + (0.08 if side > 0 else -0.08), 0.38, 0.13), 0.05, MATS["steel"], 16))
        p.append(cyl("Caster", (side, -0.2, 0.05), (side, -0.2, 0.12), 0.012, MATS["tube"], 8))
        p.append(cyl("SmallWheel", (side - 0.015, -0.2, 0.045), (side + 0.015, -0.2, 0.045), 0.045, MATS["rubber"], 14))
    p.append(cyl("Handle", (-0.3, 0.42, 1.05), (0.3, 0.42, 1.05), 0.02, MATS["rubber"], 12))
    p.append(cyl("Cross", (-0.28, 0.43, 0.6), (0.28, 0.43, 0.6), 0.012, MATS["tube"], 10))
    p.append(box("Case", (-0.24, -0.2, 0.15), (0.24, 0.38, 0.42), MATS["navy"], 0.03, 3))
    p.append(box("CaseBand", (-0.245, 0.05, 0.15), (0.245, 0.09, 0.425), MATS["dark"], 0.01))
    p.append(cyl("CaseGrip", (-0.06, 0.07, 0.43), (0.06, 0.07, 0.43), 0.012, MATS["dark"], 10))
    p.append(box("Bag", (-0.2, -0.12, 0.42), (0.18, 0.3, 0.58), MATS["can_red"], 0.04, 3))
    return finish("trolley", p)


def fridge():
    """A laboratory fridge: white, a glass door with a steel frame, shelves with racks of
    sample tubes, lit inside, a display and a warning sticker."""
    p = []
    w, d, h = 0.7, 0.7, 1.9
    body = box("Body", (-w / 2, -d / 2 + 0.03, 0.05), (w / 2, d / 2, h), MATS["white"], 0.015, 3)
    cut(body, box("hollow", (-w / 2 + 0.04, -d / 2, 0.15), (w / 2 - 0.04, d / 2 - 0.1, h - 0.2), MATS["white"]))
    p.append(body)
    p.append(box("Plinth", (-w / 2 + 0.02, -d / 2 + 0.05, 0.0), (w / 2 - 0.02, d / 2 - 0.02, 0.06), MATS["dark"]))
    p.append(box("Inside", (-w / 2 + 0.04, d / 2 - 0.105, 0.15), (w / 2 - 0.04, d / 2 - 0.1, h - 0.2), MATS["dark"]))
    p.append(box("InsideLight", (-w / 2 + 0.05, d / 2 - 0.12, 0.16), (w / 2 - 0.05, d / 2 - 0.11, h - 0.21), MATS["blue_light"]))
    for k in range(5):
        z = 0.25 + k * 0.32
        p.append(box("Shelf", (-w / 2 + 0.05, -d / 2 + 0.05, z), (w / 2 - 0.05, d / 2 - 0.12, z + 0.01), MATS["steel"]))
        for c in range(7):
            x = -w / 2 + 0.09 + c * 0.075
            colour = ["can_red", "can_blue", "can_green", "snack_yellow"][(c + k) % 4]
            p.append(cyl("Tube", (x, -d / 2 + 0.2, z + 0.01), (x, -d / 2 + 0.2, z + 0.12), 0.012, MATS["glass"], 8))
            p.append(cyl("Cap", (x, -d / 2 + 0.2, z + 0.12), (x, -d / 2 + 0.2, z + 0.14), 0.013, MATS[colour], 8))
    p.append(box("Door", (-w / 2 + 0.01, -d / 2, 0.12), (w / 2 - 0.01, -d / 2 + 0.03, h - 0.15), MATS["glass"]))
    for z in (0.12, h - 0.17):
        p.append(box("Frame", (-w / 2 + 0.01, -d / 2 - 0.004, z), (w / 2 - 0.01, -d / 2 + 0.03, z + 0.03), MATS["steel"], 0.004))
    for x in (-w / 2 + 0.01, w / 2 - 0.04):
        p.append(box("FrameSide", (x, -d / 2 - 0.004, 0.12), (x + 0.03, -d / 2 + 0.03, h - 0.15), MATS["steel"], 0.004))
    p.append(cyl("Handle", (w / 2 - 0.07, -d / 2 - 0.04, 0.8), (w / 2 - 0.07, -d / 2 - 0.04, 1.3), 0.012, MATS["steel"], 10))
    p.append(box("Display", (-0.12, -d / 2 - 0.005, h - 0.12), (0.12, -d / 2 + 0.01, h - 0.04), MATS["ink"]))
    p.append(box("Digits", (-0.09, -d / 2 - 0.008, h - 0.105), (0.03, -d / 2 - 0.004, h - 0.055), MATS["red_light"]))
    p.append(text("Temp", "4 °C", Vector((0.075, -d / 2 - 0.009, h - 0.08)), 0.03, MATS["white"]))
    p += mark("Mark", (w / 2 + 0.001, 0.0, 1.5), 0.2, (1, 0, 0))
    return finish("fridge", p)


def cooler():
    """A water cooler: a white cabinet, a blue bottle upside down on it, two taps, a cup
    holder at its side."""
    p = []
    p.append(box("Cabinet", (-0.16, -0.16, 0.0), (0.16, 0.16, 0.95), MATS["white"], 0.02, 3))
    p.append(box("Recess", (-0.1, -0.165, 0.55), (0.1, -0.12, 0.8), MATS["dark"], 0.01))
    p.append(box("Drip", (-0.09, -0.18, 0.55), (0.09, -0.12, 0.57), MATS["steel"], 0.004))
    for x, m in ((-0.04, "blue_light"), (0.04, "red_light")):
        p.append(box("Tap", (x - 0.015, -0.17, 0.72), (x + 0.015, -0.13, 0.76), MATS[m]))
    p.append(cyl("Neck", (0, 0, 0.95), (0, 0, 1.0), 0.05, MATS["water"], 16))
    p.append(cyl("Bottle", (0, 0, 1.0), (0, 0, 1.38), 0.13, MATS["water"], 24, round_=0.02))
    p.append(cyl("Cups", (0.17, 0.0, 0.5), (0.17, 0.0, 0.8), 0.04, MATS["white"], 12))
    return finish("cooler", p)


def rack():
    """A server cabinet with a perforated door: blades behind it with lights that blink,
    a label at the top."""
    p = []
    w, d, h = 0.62, 1.0, 2.05
    p.append(box("Cabinet", (-w / 2, -d / 2 + 0.02, 0.0), (w / 2, d / 2, h), MATS["ink"], 0.01))
    for k in range(14):
        z = 0.15 + k * 0.125
        p.append(box("Blade", (-w / 2 + 0.04, -d / 2 + 0.05, z), (w / 2 - 0.04, -d / 2 + 0.07, z + 0.1), MATS["dark"], 0.004))
        for j in range(4):
            colour = "green_light" if (k + j) % 5 else "blue_light"
            p.append(box("Led", (-w / 2 + 0.08 + j * 0.03, -d / 2 + 0.045, z + 0.06), (-w / 2 + 0.095 + j * 0.03, -d / 2 + 0.05, z + 0.075), MATS[colour]))
        p.append(box("Slot", (0.0, -d / 2 + 0.046, z + 0.03), (w / 2 - 0.08, -d / 2 + 0.05, z + 0.07), MATS["ink"]))
    # The door: a frame and bars (a mesh one sees through).
    p.append(box("DoorTop", (-w / 2, -d / 2, h - 0.12), (w / 2, -d / 2 + 0.02, h - 0.02), MATS["navy"], 0.004))
    p.append(box("DoorFoot", (-w / 2, -d / 2, 0.02), (w / 2, -d / 2 + 0.02, 0.12), MATS["navy"], 0.004))
    for x in (-w / 2, w / 2 - 0.03):
        p.append(box("DoorSide", (x, -d / 2, 0.02), (x + 0.03, -d / 2 + 0.02, h - 0.02), MATS["navy"], 0.004))
    for k in range(30):
        z = 0.14 + k * 0.061
        p.append(box("Bar", (-w / 2 + 0.03, -d / 2 + 0.005, z), (w / 2 - 0.03, -d / 2 + 0.012, z + 0.012), MATS["navy"]))
    p.append(box("Label", (-0.12, -d / 2 - 0.004, h - 0.1), (0.12, -d / 2 + 0.001, h - 0.04), MATS["white"]))
    p.append(cyl("Handle", (w / 2 - 0.06, -d / 2 - 0.03, 0.9), (w / 2 - 0.06, -d / 2 - 0.03, 1.2), 0.01, MATS["steel"], 8))
    return finish("rack", p)


BUILDERS = {"vending": vending, "kiosk": kiosk, "scanner": scanner, "trolley": trolley, "fridge": fridge, "cooler": cooler, "rack": rack}


def train():
    """The research train's head car, as it stands at the transit hub: a silver body with
    a long sloping nose, a band of dark windows, a red line along its foot, lamps in its
    face, the mark on its side, doors drawn on it, the bogies under it. Only seen (it
    stands in the track beside the platform)."""
    p = []
    silver = mat("silver", (0.72, 0.74, 0.76), 0.28, 0.85)
    # The body: length along y (the nose at +y), width x.
    p.append(box("Body", (-1.45, 0.0, 0.45), (1.45, 10.0, 3.55), silver, 0.4, 4))
    # The nose: a side profile (y, z) carried across the width, its edges rounded.
    profile = [(9.0, 0.45), (13.15, 0.45), (13.45, 0.85), (13.35, 1.55), (12.3, 2.55), (10.3, 3.35), (9.0, 3.55)]
    bm = bmesh.new()
    left = [bm.verts.new((-1.45, y, z)) for y, z in profile]
    right = [bm.verts.new((1.45, y, z)) for y, z in profile]
    bm.faces.new(left)
    bm.faces.new(list(reversed(right)))
    for i in range(len(profile)):
        j = (i + 1) % len(profile)
        bm.faces.new((left[i], left[j], right[j], right[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.append(bevel(obj_from("Nose", bm, silver), 0.3, 4))
    # The windscreen on the slope, a hand above it.
    a, b = Vector((0, 12.15, 2.62)), Vector((0, 10.45, 3.33))
    normal = Vector((0, (b - a).z, -(b - a).y)).normalized() * -1.0
    bm = bmesh.new()
    pts = [a + Vector((-1.2, 0, 0)) + normal * 0.03, a + Vector((1.2, 0, 0)) + normal * 0.03, b + Vector((1.2, 0, 0)) + normal * 0.03, b + Vector((-1.2, 0, 0)) + normal * 0.03]
    bm.faces.new([bm.verts.new(v) for v in pts])
    p.append(obj_from("Shield", bm, MATS["ink"]))
    for side in (-1.0, 1.0):
        x0 = side * 1.47
        p.append(box("Band", (min(x0, x0 + side * 0.03), 0.6, 2.0), (max(x0, x0 + side * 0.03), 9.6, 2.95), MATS["ink"], 0.02))
        p.append(box("Red", (min(x0, x0 + side * 0.03), 0.3, 0.75), (max(x0, x0 + side * 0.03), 12.6, 0.85), MATS["red_light"]))
        for y in (2.4, 7.0):
            p.append(box("Door", (min(x0, x0 + side * 0.02), y, 0.6), (max(x0, x0 + side * 0.02), y + 1.4, 2.95), MATS["dark"], 0.02))
            p.append(box("DoorGlass", (min(x0, x0 + side * 0.03), y + 0.15, 1.7), (max(x0, x0 + side * 0.03), y + 1.25, 2.8), MATS["ink"]))
        p += mark("Mark%d" % int(side), (x0 + side * 0.035, 5.0, 1.45), 0.8, (side, 0, 0))
    # The face: two lamps, a red one under each, the name in the middle.
    for side in (-1.0, 1.0):
        p.append(box("Lamp", (side * 0.9 - 0.22, 13.25, 1.15), (side * 0.9 + 0.22, 13.42, 1.35), MATS["white_light"], 0.02))
        p.append(box("Tail", (side * 0.9 - 0.2, 13.2, 0.9), (side * 0.9 + 0.2, 13.4, 1.0), MATS["red_light"]))
    # Under it: the skirt, two bogies with wheels.
    p.append(box("Skirt", (-1.35, 0.4, 0.15), (1.35, 12.8, 0.5), MATS["dark"], 0.05))
    for y in (2.0, 9.5):
        for side in (-0.75, 0.75):
            for dy in (-0.7, 0.7):
                p.append(cyl("Wheel", (side - 0.08, y + dy, 0.42), (side + 0.08, y + dy, 0.42), 0.42, MATS["dark"], 18))
    return finish("train", p)


BUILDERS["train"] = train


def turnstile():
    """A turnstile of brushed steel: a rounded cabinet with a dark top and its lit arrow, a
    reader on its face, glass wings folded open (the gate stands open), a green strip."""
    p = []
    body = box("Cabinet", (-0.11, -0.45, 0.0), (0.11, 0.45, 1.0), MATS["steel"], 0.06, 5)
    p.append(body)
    p.append(box("Top", (-0.115, -0.455, 0.98), (0.115, 0.455, 1.02), MATS["ink"], 0.02))
    p.append(box("Arrow", (-0.03, -0.25, 1.021), (0.03, -0.1, 1.024), MATS["green_light"]))
    p.append(box("ArrowHead", (-0.06, -0.1, 1.021), (0.06, -0.05, 1.024), MATS["green_light"]))
    p.append(box("Reader", (-0.08, -0.35, 1.024), (0.08, -0.2, 1.03), MATS["ink"]))
    p.append(box("Strip", (0.111, -0.4, 0.3), (0.115, 0.4, 0.33), MATS["green_light"]))
    p.append(box("Strip2", (-0.115, -0.4, 0.3), (-0.111, 0.4, 0.33), MATS["green_light"]))
    for side in (-1.0, 1.0):
        wing = box("Wing", (side * 0.11, -0.05, 0.45), (side * 0.11 + side * 0.012, 0.42, 0.98), MATS["glass"])
        wing.data.transform(Matrix.Translation((side * 0.11, -0.05, 0)) @ Matrix.Rotation(side * math.radians(-80.0), 4, "Z") @ Matrix.Translation((-side * 0.11, 0.05, 0)))
        p.append(wing)
    p.append(box("Plinth", (-0.13, -0.47, 0.0), (0.13, 0.47, 0.03), MATS["dark"], 0.01))
    return finish("turnstile", p)


def labbench():
    """A laboratory bench: a white top with an upturned edge on cabinets with drawers and
    handles, a sink with a tap, a shelf on posts with bottles and boxes, a lamp under it."""
    p = []
    L, D = 2.4, 0.8
    for k in range(4):
        x0 = -L / 2 + k * L / 4 + 0.01
        x1 = x0 + L / 4 - 0.02
        p.append(box("Cabinet", (x0, -D / 2 + 0.05, 0.08), (x1, D / 2, 0.86), MATS["white"], 0.008))
        for r in range(3 if k % 2 == 0 else 1):
            z0 = 0.12 + r * 0.25 if k % 2 == 0 else 0.12
            z1 = z0 + (0.22 if k % 2 == 0 else 0.7)
            p.append(box("Front", (x0 + 0.01, -D / 2 + 0.04, z0), (x1 - 0.01, -D / 2 + 0.05, z1), MATS["white"], 0.004))
            p.append(box("Handle", ((x0 + x1) / 2 - 0.06, -D / 2 + 0.02, z1 - 0.05), ((x0 + x1) / 2 + 0.06, -D / 2 + 0.04, z1 - 0.035), MATS["steel"], 0.003))
    p.append(box("Kick", (-L / 2, -D / 2 + 0.07, 0.0), (L / 2, D / 2 - 0.02, 0.08), MATS["dark"]))
    top = box("Top", (-L / 2 - 0.02, -D / 2, 0.86), (L / 2 + 0.02, D / 2 + 0.02, 0.9), MATS["ink"], 0.006)
    cut(top, box("sinkhole", (0.5, -0.25, 0.8), (0.95, 0.15, 0.95), MATS["ink"]))
    p.append(top)
    p.append(box("Sink", (0.5, -0.25, 0.7), (0.95, 0.15, 0.86), MATS["steel"], 0.01))
    p.append(cyl("Tap", (0.72, 0.28, 0.9), (0.72, 0.28, 1.25), 0.015, MATS["steel"], 10))
    p.append(cyl("Spout", (0.72, 0.28, 1.25), (0.72, 0.05, 1.22), 0.013, MATS["steel"], 10))
    p.append(box("Upstand", (-L / 2 - 0.02, D / 2 - 0.02, 0.9), (L / 2 + 0.02, D / 2 + 0.02, 1.0), MATS["ink"]))
    for x in (-L / 2 + 0.05, L / 2 - 0.05):
        p.append(cyl("Post", (x, D / 2 - 0.08, 0.9), (x, D / 2 - 0.08, 1.75), 0.015, MATS["steel"], 10))
    p.append(box("Shelf", (-L / 2 + 0.02, D / 2 - 0.3, 1.5), (L / 2 - 0.02, D / 2 - 0.02, 1.52), MATS["steel"], 0.004))
    p.append(box("Lamp", (-L / 2 + 0.1, D / 2 - 0.25, 1.47), (L / 2 - 0.1, D / 2 - 0.2, 1.495), MATS["white_light"]))
    colours = ["can_blue", "can_red", "glass", "can_green", "glass", "snack_yellow"]
    for k in range(12):
        x = -L / 2 + 0.15 + k * 0.19
        c = colours[k % len(colours)]
        if k % 3 == 2:
            p.append(box("Box", (x - 0.07, D / 2 - 0.25, 1.52), (x + 0.07, D / 2 - 0.05, 1.68), MATS["white"], 0.004))
        else:
            p.append(cyl("Bottle", (x, D / 2 - 0.15, 1.52), (x, D / 2 - 0.15, 1.7), 0.035, MATS[c], 12))
            p.append(cyl("Neck", (x, D / 2 - 0.15, 1.7), (x, D / 2 - 0.15, 1.75), 0.012, MATS[c], 8))
    # On the top: a rack of tubes and two flasks.
    p.append(box("Rack", (-0.8, -0.15, 0.9), (-0.45, 0.0, 0.96), MATS["white"], 0.004))
    for k in range(6):
        x = -0.77 + k * 0.055
        p.append(cyl("Tube", (x, -0.075, 0.92), (x, -0.075, 1.06), 0.01, MATS["glass"], 8))
        p.append(cyl("Liquid", (x, -0.075, 0.92), (x, -0.075, 0.98), 0.009, MATS["green_light"] if k % 2 else MATS["blue_light"], 8))
    for x in (-0.2, 0.05):
        p.append(cyl("Flask", (x, -0.05, 0.9), (x, -0.05, 1.02), 0.06, MATS["glass"], 14, radius2=0.02))
    return finish("labbench", p)


def monstera():
    """A big plant in a pot of white stone: broad split leaves on long stems."""
    p = []
    pot = cyl("Pot", (0, 0, 0), (0, 0, 0.55), 0.3, mat("pot_stone", (0.55, 0.54, 0.52), 0.6, 0.0), 28, radius2=0.36, round_=0.02)
    p.append(cut(pot, cyl("hole", (0, 0, 0.47), (0, 0, 0.7), 0.32, MATS["rubber"], 28)))
    p.append(cyl("Soil", (0, 0, 0.45), (0, 0, 0.5), 0.33, mat("bark", (0.09, 0.05, 0.03), 0.9, 0.0), 24))
    leaf_dark, leaf_mid, _pale, stem = leaf_mats()
    import random
    rnd = random.Random(7)
    for k in range(15):
        turn = k * 2.4
        lean = 0.3 + rnd.random() * 0.6
        length = 0.45 + rnd.random() * 0.5
        base = Vector((math.cos(turn) * 0.05, math.sin(turn) * 0.05, 0.52))
        tip = base + Vector((math.cos(turn) * math.sin(lean), math.sin(turn) * math.sin(lean), math.cos(lean))) * length
        p.append(cyl("Stem", base, tip, 0.012, stem, 6))
        # (Round four: a broad glossy leaf with a fold and a sag, from the tip of its stem.)
        p.append(leaf("Leaf", tip, turn - math.pi / 2, math.radians(-25.0 + rnd.random() * 40.0), 0.45 + rnd.random() * 0.2,
                      0.38 + rnd.random() * 0.16, 0.08 + rnd.random() * 0.08, leaf_dark if k % 3 else leaf_mid, 10, 0.16, True))
    return finish("monstera", p)


BUILDERS["turnstile"] = turnstile
BUILDERS["labbench"] = labbench
BUILDERS["monstera"] = monstera


def camera():
    """A dome camera on a wall arm (its back plate on the wall, y = 0 is the wall face,
    it looks out along -y): plate with four bolts, a bent arm, a white housing, the smoked
    dome, the lens inside, a red lamp."""
    p = []
    p.append(box("Plate", (-0.07, -0.02, -0.1), (0.07, 0.0, 0.1), MATS["white"], 0.008))
    for x in (-0.045, 0.045):
        for z in (-0.07, 0.07):
            p.append(cyl("Bolt", (x, -0.02, z), (x, -0.026, z), 0.007, MATS["steel"], 8))
    p.append(cyl("Arm", (0, -0.02, 0.0), (0, -0.22, 0.05), 0.022, MATS["white"], 14))
    p.append(cyl("Arm2", (0, -0.22, 0.05), (0, -0.3, 0.05), 0.022, MATS["white"], 14))
    p.append(cyl("Cap", (0, -0.36, 0.08), (0, -0.36, 0.0), 0.1, MATS["white"], 32, radius2=0.11))
    p.append(cyl("Ring", (0, -0.36, 0.0), (0, -0.36, -0.012), 0.112, MATS["dark"], 32))
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.095, segments=28, ring_count=14, location=(0, -0.36, -0.012))
    dome = bpy.context.active_object
    bm = bmesh.new()
    bm.from_mesh(dome.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > 0.001], context="VERTS")
    bm.to_mesh(dome.data)
    bm.free()
    dome.data.materials.append(MATS["smoke"])
    p.append(dome)
    p.append(cyl("Lens", (0, -0.36, -0.05), (0.0, -0.42, -0.075), 0.025, MATS["ink"], 16))
    p.append(cyl("Glass", (0.0, -0.42, -0.075), (0.0, -0.425, -0.077), 0.018, MATS["blue_light"], 16))
    p.append(cyl("Led", (0.05, -0.43, -0.02), (0.05, -0.44, -0.02), 0.005, MATS["red_light"], 8))
    return finish("camera", p)


def monitor():
    """A flat monitor on a foot: a thin bezel, the picture (a lit screen with rows and
    bars), the neck, a round foot, a light in its chin. Its screen looks along -y."""
    p = []
    p.append(cyl("Foot", (0, 0.04, 0.0), (0, 0.04, 0.012), 0.11, MATS["steel"], 32))
    p.append(box("Neck", (-0.025, 0.04, 0.012), (0.025, 0.06, 0.26), MATS["steel"], 0.006))
    p.append(box("Back", (-0.29, 0.02, 0.1), (0.29, 0.045, 0.44), MATS["dark"], 0.012))
    p.append(box("Bezel", (-0.3, 0.0, 0.09), (0.3, 0.02, 0.45), MATS["ink"], 0.006))
    p.append(box("Screen", (-0.285, -0.002, 0.11), (0.285, 0.0, 0.44), MATS["screen"]))
    for k in range(6):
        p.append(box("Row", (-0.26, -0.004, 0.38 - k * 0.045), (-0.02 - (k % 3) * 0.05, -0.002, 0.39 - k * 0.045), MATS["white_light"]))
    for k in range(5):
        h = 0.04 + (k * 37 % 5) * 0.03
        p.append(box("Bar", (0.04 + k * 0.045, -0.004, 0.14), (0.07 + k * 0.045, -0.002, 0.14 + h), MATS["green_light"]))
    p.append(box("Chin", (-0.3, -0.002, 0.09), (0.3, 0.02, 0.11), MATS["steel"], 0.004))
    p.append(box("Led", (0.25, -0.004, 0.097), (0.26, -0.002, 0.102), MATS["green_light"]))
    return finish("monitor", p)


def binders():
    """Five lever-arch binders in a row (spines to -y): board covers, a label pocket with a
    name, a finger hole ringed with metal."""
    p = []
    colours = ["white", "white", "navy", "white", "can_red"]
    labels = ["PROBEN", "PROTOKOLL", "KASKADE", "BSL-4", "PERSONAL"]
    for k in range(5):
        x = -0.17 + k * 0.083
        c = MATS[colours[k]]
        p.append(box("Spine", (x - 0.038, -0.14, 0.0), (x + 0.038, 0.14, 0.32), c, 0.006))
        p.append(box("Pocket", (x - 0.027, -0.142, 0.15), (x + 0.027, -0.139, 0.28), MATS["glass"]))
        p.append(box("Label", (x - 0.024, -0.1405, 0.155), (x + 0.024, -0.1395, 0.275), MATS["white"]))
        p.append(cyl("Hole", (x, -0.143, 0.075), (x, -0.13, 0.075), 0.015, MATS["ink"], 16))
        p.append(torus("HoleRing", (x, -0.142, 0.075), (0, 1, 0), 0.016, 0.0025, MATS["steel"], 16))
    return finish("binders", p)


def poster():
    """A tall frame with a lit print of a double helix over a cell (for the lobby)."""
    p = []
    p.append(box("Frame", (-0.42, -0.04, 0.0), (0.42, 0.0, 1.6), MATS["steel"], 0.006))
    p.append(box("Back", (-0.39, -0.043, 0.03), (0.39, -0.041, 1.57), MATS["ink"]))
    for k in range(26):
        t = k / 25.0
        z = 0.55 + t * 0.95
        s = math.sin(t * math.tau * 1.8) * 0.2
        p.append(cyl("A", (s, -0.046, z), (s, -0.05, z), 0.018, MATS["white_light"], 10))
        p.append(cyl("B", (-s, -0.046, z), (-s, -0.05, z), 0.018, MATS["red_light"], 10))
        if k % 2 == 0 and abs(s) > 0.02:
            p.append(box("Rung", (-abs(s), -0.047, z - 0.003), (abs(s), -0.045, z + 0.003), MATS["steel"]))
    p.append(cyl("Cell", (0.0, -0.045, 0.28), (0.0, -0.05, 0.28), 0.17, MATS["can_red"], 28))
    for k in range(10):
        a = math.tau * k / 10
        p.append(box("Spike", (math.cos(a) * 0.2 - 0.008, -0.05, 0.28 + math.sin(a) * 0.2 - 0.03), (math.cos(a) * 0.2 + 0.008, -0.046, 0.28 + math.sin(a) * 0.2 + 0.03), MATS["red_light"]))
    p.append(box("Glass", (-0.39, -0.054, 0.03), (0.39, -0.052, 1.57), MATS["glass"]))
    return finish("poster", p)


def desk():
    """An office desk of the company: a white top on a dark steel frame, a drawer unit,
    a privacy panel at the back, a cable tray. One sits on its -y side."""
    p = []
    L, D = 1.6, 0.8
    p.append(box("Top", (-L / 2, -D / 2, 0.72), (L / 2, D / 2, 0.75), MATS["white"], 0.008))
    p.append(box("Edge", (-L / 2, -D / 2 - 0.002, 0.72), (L / 2, -D / 2 + 0.01, 0.75), MATS["steel"], 0.003))
    for side in (-1.0, 1.0):
        x = side * (L / 2 - 0.08)
        for y in (-D / 2 + 0.06, D / 2 - 0.06):
            p.append(cyl("Leg", (x, y, 0.0), (x, y * 0.9, 0.72), 0.022, MATS["dark"], 12))
        p.append(box("Rail", (x - 0.02, -D / 2 + 0.06, 0.66), (x + 0.02, D / 2 - 0.06, 0.7), MATS["dark"], 0.004))
    p.append(box("Panel", (-L / 2 + 0.1, D / 2 - 0.04, 0.3), (L / 2 - 0.1, D / 2 - 0.02, 0.7), MATS["navy"], 0.004))
    p.append(box("Tray", (-L / 2 + 0.2, D / 2 - 0.2, 0.6), (L / 2 - 0.2, D / 2 - 0.05, 0.64), MATS["dark"]))
    p.append(box("Drawers", (L / 2 - 0.5, -D / 2 + 0.08, 0.02), (L / 2 - 0.08, D / 2 - 0.1, 0.62), MATS["white"], 0.008))
    for k in range(3):
        z = 0.08 + k * 0.18
        p.append(box("DrawerFront", (L / 2 - 0.49, -D / 2 + 0.07, z), (L / 2 - 0.09, -D / 2 + 0.08, z + 0.16), MATS["white"], 0.004))
        p.append(box("Pull", (L / 2 - 0.36, -D / 2 + 0.06, z + 0.12), (L / 2 - 0.22, -D / 2 + 0.07, z + 0.135), MATS["steel"], 0.003))
    return finish("desk", p)


BUILDERS["camera"] = camera
BUILDERS["monitor"] = monitor
BUILDERS["binders"] = binders
BUILDERS["poster"] = poster
BUILDERS["desk"] = desk


def leaf(name, base, yaw, rise, length, width, droop, material, segments=10, fold=0.18, round_tip=False):
    """One leaf grown from `base`: it leaves at `rise` radians over the level towards `yaw`,
    `length` long and `width` wide at its widest, sagging by `droop` towards the tip, folded
    a little along its midrib (both sides lift by `fold` of the half width). A strip of quads,
    thickened a hair so it shows from both sides."""
    bm = bmesh.new()
    rows = []
    for i in range(segments + 1):
        t = i / segments
        # Broadest a third of the way out; a heart-shaped leaf stays broad to near its tip.
        shape = math.sin(math.pi * min(1.0, t * (0.85 if round_tip else 1.0))) ** (0.6 if round_tip else 0.9)
        half = width * 0.5 * max(0.04, shape) if i < segments else 0.002
        along = t * length
        sag = droop * t * t
        row = []
        for side in (-1.0, 0.0, 1.0):
            row.append(bm.verts.new((side * half, along, -sag + abs(side) * half * fold)))
        rows.append(row)
    for i in range(segments):
        for j in range(2):
            bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
    o = obj_from(name, bm, material)
    o.data.transform(Matrix.Translation(Vector(base)) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(rise, 4, "X"))
    sol = o.modifiers.new("Thick", "SOLIDIFY")
    sol.thickness = 0.004
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=sol.name)
    return o


def leaf_mats():
    return (mat("leaf_dark", (0.02, 0.09, 0.03), 0.45, 0.0), mat("leaf_mid", (0.05, 0.2, 0.05), 0.5, 0.0),
            mat("leaf_pale", (0.18, 0.32, 0.08), 0.55, 0.0), mat("stem", (0.12, 0.38, 0.12), 0.6, 0.0))


def potplant():
    """An anthurium in a pot of dark ceramic: broad glossy leaves on long stems all round,
    a few red spathes with their pale spikes, the soil under a layer of bark."""
    import random
    rnd = random.Random(11)
    p = []
    ceramic = mat("ceramic", (0.08, 0.085, 0.09), 0.25, 0.0)
    p.append(cyl("Pot", (0, 0, 0), (0, 0, 0.42), 0.17, ceramic, 32, radius2=0.22, round_=0.01))
    rim = cyl("Rim", (0, 0, 0.4), (0, 0, 0.44), 0.225, ceramic, 32, round_=0.008)
    p.append(cut(rim, cyl("hole", (0, 0, 0.3), (0, 0, 0.6), 0.19, ceramic, 32)))
    p.append(cyl("Foot", (0, 0, 0), (0, 0, 0.02), 0.16, MATS["rubber"], 24))
    p.append(cyl("Soil", (0, 0, 0.38), (0, 0, 0.41), 0.205, mat("bark", (0.09, 0.05, 0.03), 0.9, 0.0), 24))
    dark, mid, pale, stem = leaf_mats()
    red = mat("spathe", (0.55, 0.02, 0.03), 0.2, 0.0)
    for k in range(16):
        yaw = k * 2.399 + rnd.uniform(-0.2, 0.2)
        lean = rnd.uniform(0.2, 0.75)
        tall = rnd.uniform(0.35, 0.62)
        base = Vector((math.cos(yaw) * 0.04, math.sin(yaw) * 0.04, 0.4))
        out = Vector((-math.sin(yaw), math.cos(yaw), 0.0))
        tip = base + out * math.sin(lean) * tall + Vector((0, 0, math.cos(lean) * tall))
        p.append(cyl("Stem", base, tip, 0.006, stem, 6))
        p.append(leaf("Leaf", tip, yaw, rnd.uniform(-0.5, 0.15), rnd.uniform(0.26, 0.36), rnd.uniform(0.15, 0.2),
                      rnd.uniform(0.04, 0.1), dark if k % 3 else mid, 9, 0.22, True))
    for k in range(3):
        yaw = k * 2.1 + 0.6
        base = Vector((0, 0, 0.4))
        out = Vector((-math.sin(yaw), math.cos(yaw), 0.0))
        tip = base + out * 0.16 + Vector((0, 0, 0.62 + k * 0.05))
        p.append(cyl("FlowerStem", base, tip, 0.004, stem, 6))
        p.append(leaf("Spathe", tip, yaw, 0.35, 0.12, 0.1, 0.01, red, 6, 0.1, True))
        p.append(cyl("Spike", tip, tip + out * 0.02 + Vector((0, 0, 0.07)), 0.007, mat("spike", (0.85, 0.8, 0.55), 0.6, 0.0), 6, radius2=0.003))
    return finish("potplant", p)


def planting(p, rnd, z):
    """The plants of a trough 1.5 m long and 0.4 deep, their roots at height `z`."""
    dark, mid, pale, stem = leaf_mats()
    banded = mat("snake", (0.06, 0.16, 0.06), 0.4, 0.0)
    # Snake plants: clumps of stiff upright blades along the middle.
    for cx in (-0.48, 0.0, 0.48):
        for k in range(9):
            yaw = rnd.uniform(0, math.tau)
            at = Vector((cx + rnd.uniform(-0.08, 0.08), rnd.uniform(-0.05, 0.05), z - 0.01))
            p.append(leaf("Blade", at, yaw, math.radians(rnd.uniform(72, 86)), rnd.uniform(0.45, 0.8), rnd.uniform(0.05, 0.075),
                          -0.02, banded if k % 2 else mid, 8, 0.35))
    # Broad leaves round the edge, hanging out over the lip.
    for k in range(26):
        side = -1.0 if k % 2 else 1.0
        x = -0.68 + 1.36 * (k // 2) / 12.0 + rnd.uniform(-0.03, 0.03)
        at = Vector((x, side * rnd.uniform(0.08, 0.15), z))
        yaw = (0.0 if side > 0 else math.pi) + rnd.uniform(-0.7, 0.7)
        p.append(leaf("Leaf", at, yaw, math.radians(rnd.uniform(20, 55)), rnd.uniform(0.28, 0.4), rnd.uniform(0.12, 0.17),
                      rnd.uniform(0.12, 0.2), dark if k % 3 else mid, 9, 0.2, True))
    for x in (-0.76, 0.76):
        at = Vector((x * 0.9, 0.0, z))
        for k in range(3):
            yaw = (-math.pi / 2 if x > 0 else math.pi / 2) + rnd.uniform(-0.6, 0.6)
            p.append(leaf("EndLeaf", at, yaw, math.radians(rnd.uniform(25, 50)), 0.32, 0.15, 0.16, mid, 9, 0.2, True))


def planter():
    """A long trough of grey concrete with a steel lip, full of plants: snake plants standing
    up in the middle, broad leaves round them that hang over the edge."""
    import random
    rnd = random.Random(5)
    p = []
    concrete = mat("concrete", (0.17, 0.175, 0.175), 0.85, 0.0)
    body = box("Trough", (-0.8, -0.25, 0.0), (0.8, 0.25, 0.48), concrete, 0.02, 3)
    cut(body, box("hollow", (-0.74, -0.19, 0.38), (0.74, 0.19, 0.6), concrete))
    p.append(body)
    p.append(box("Soil", (-0.74, -0.19, 0.36), (0.74, 0.19, 0.43), mat("bark", (0.09, 0.05, 0.03), 0.9, 0.0)))
    lip = box("Lip", (-0.81, -0.26, 0.47), (0.81, 0.26, 0.49), MATS["steel"], 0.004)
    p.append(cut(lip, box("open", (-0.75, -0.2, 0.4), (0.75, 0.2, 0.6), MATS["steel"])))
    p.append(box("Foot", (-0.76, -0.21, 0.0), (0.76, 0.21, 0.04), MATS["dark"]))
    planting(p, rnd, 0.43)
    return finish("planter", p)


BUILDERS["planter"] = planter
BUILDERS["potplant"] = potplant


def bed():
    """Only the plants of a planter (1.5 m by 0.4, their roots at the foot): the game sets
    them in a row into planters of its own size."""
    import random
    rnd = random.Random(9)
    p = []
    p.append(box("Soil", (-0.75, -0.2, 0.0), (0.75, 0.2, 0.02), mat("bark", (0.09, 0.05, 0.03), 0.9, 0.0)))
    planting(p, rnd, 0.01)
    return finish("bed", p)


BUILDERS["bed"] = bed


def greenwall():
    """A panel of a living wall, 3 m wide and 3.3 m high: a steel frame on the wall (its
    back at y = 0), dark felt in it, and planted over thickly with leaves of several kinds
    that stand out of it and hang down; a few trailing strands at the foot."""
    import random
    rnd = random.Random(23)
    p = []
    frame = box("Frame", (-1.5, -0.08, 0.0), (1.5, 0.0, 3.3), MATS["dark"], 0.01)
    cut(frame, box("in", (-1.42, -0.2, 0.08), (1.42, -0.03, 3.22), MATS["dark"]))
    p.append(frame)
    p.append(box("Felt", (-1.42, -0.05, 0.08), (1.42, -0.03, 3.22), mat("felt", (0.012, 0.035, 0.014), 0.95, 0.0)))
    dark, mid, pale, stem = leaf_mats()
    deep = mat("leaf_deep", (0.015, 0.06, 0.02), 0.5, 0.0)
    kinds = [dark, mid, deep, dark, pale]
    for i in range(230):
        x = rnd.uniform(-1.36, 1.36)
        z = rnd.uniform(0.16, 3.16)
        base = Vector((x, -0.05, z))
        yaw = math.pi + rnd.uniform(-1.1, 1.1)
        kind = rnd.random()
        if kind < 0.55:
            # Broad heart-shaped leaves.
            p.append(leaf("Leaf", base, yaw, rnd.uniform(-0.7, 0.4), rnd.uniform(0.24, 0.4), rnd.uniform(0.15, 0.25),
                          rnd.uniform(0.04, 0.12), kinds[i % 5], 5, 0.2, True))
        elif kind < 0.85:
            # Narrow fern-like fronds.
            p.append(leaf("Frond", base, yaw, rnd.uniform(-0.9, 0.2), rnd.uniform(0.4, 0.6), rnd.uniform(0.07, 0.11),
                          rnd.uniform(0.15, 0.28), mid if i % 2 else dark, 6, 0.3))
        else:
            # Small round leaves close to the felt.
            p.append(leaf("Small", base, yaw, rnd.uniform(-0.3, 0.3), 0.14, 0.12, 0.01, deep, 4, 0.1, True))
    # Strands hanging out at the foot.
    for k in range(9):
        x = -1.25 + k * 0.31 + rnd.uniform(-0.08, 0.08)
        top = Vector((x, -0.08, 0.35))
        bottom = top + Vector((rnd.uniform(-0.05, 0.05), -0.04, -rnd.uniform(0.35, 0.7)))
        p.append(cyl("Strand", top, bottom, 0.006, stem, 5))
        for j in range(4):
            t = (j + 0.5) / 4
            at = top.lerp(bottom, t)
            p.append(leaf("Hang", at, math.pi + rnd.uniform(-0.8, 0.8), rnd.uniform(-1.2, -0.6), 0.1, 0.07, 0.02, mid, 4, 0.1, True))
    return finish("greenwall", p)


BUILDERS["greenwall"] = greenwall


def render(folder, name):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 32
    if GPU:
        try:
            prefs = bpy.context.preferences.addons["cycles"].preferences
            prefs.compute_device_type = "OPTIX"
            prefs.get_devices()
            for dev in prefs.devices:
                dev.use = True
            scene.cycles.device = "GPU"
        except Exception:
            pass
    scene.render.resolution_x, scene.render.resolution_y = 900, 900
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.08, 0.09, 0.1, 1.0)
    scene.world = world
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in scene.objects:
        if o.type == "MESH":
            for c in o.bound_box:
                w = o.matrix_world @ Vector(c)
                lo = Vector((min(lo.x, w.x), min(lo.y, w.y), min(lo.z, w.z)))
                hi = Vector((max(hi.x, w.x), max(hi.y, w.y), max(hi.z, w.z)))
    target = (lo + hi) * 0.5
    size = (hi - lo).length
    pos = target + Vector((0.55, -1.0, 0.45)).normalized() * size * 1.3
    direction = (target - pos).normalized()
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    cam.location = pos
    for loc, energy in (((-2, -3, 3), 900.0), ((3, -1, 2), 300.0)):
        light = bpy.data.objects.new("l", bpy.data.lights.new("l", "AREA"))
        light.data.energy = energy
        light.data.size = 2.0
        light.location = loc
        light.rotation_euler = (Vector((0, 0, 0.9)) - Vector(loc)).normalized().to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(light)
    scene.render.filepath = os.path.join(folder, name + ".png")
    bpy.ops.render.render(write_still=True)


def main():
    for name, build in BUILDERS.items():
        if ONLY and name not in ONLY:
            continue
        clear()
        materials()
        build()
        if RENDER:
            os.makedirs(RENDER, exist_ok=True)
            render(RENDER, name)


main()
