# Furniture and props of the farm from Meshy (smart topology, 2k base colour) made ready
# for the game: real size in metres, the middle of the foot at the origin, the front
# towards local +z in Godot, one mesh, one material, JPEG texture.
#   blender --background --python tools/blender_farm_props.py -- <downloads> <out> [name ...]
# <downloads> holds <name>.glb; the results are written to <out>/farm_<name>.glb and a
# picture of the front and of the corner to <out>/<name>_a.png, _b.png.
import bpy, sys, os, math
from mathutils import Vector, Matrix

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[0], args[1]

# name: (wide, high, deep) in metres, None keeps the proportion; turn about the upright
# axis in degrees, so that the front looks towards +z.
SPEC = {
    "vest": ((None, 0.52, None), 0),
    "gearcrate": ((0.95, None, None), 0),
    "boots": ((None, 0.3, None), 0),
    "gloves": ((0.3, None, None), 0),
    "harness": ((None, 0.55, None), 0),
    "helmet": ((None, 0.27, None), 0),
    "gasmask": ((None, 0.32, None), 0),
    "backpack": ((None, 0.52, None), 0),
    "intel": ((0.36, None, None), 0),
    "piano": ((1.5, None, None), 0),
    "clock": ((None, 2.2, None), 0),
    "books": ((0.84, 0.29, 0.24), 0),
    "books2": ((0.56, 0.27, 0.24), 0),
    "jars": ((0.84, None, None), 0),
    "boxes": ((1.0, 0.26, 0.3), 0),
    "fridge": ((0.72, 1.75, 0.7), 0),
    "cooker": ((0.75, 0.98, 0.66), 0),
    "china": ((1.5, 2.1, 0.5), 0),
    "wardrobe": ((1.6, 2.05, 0.58), 0),
    "dresser": ((1.25, 1.0, 0.52), 0),
    "sofa": ((2.05, 0.95, 0.95), 0),
    "radio": ((0.66, None, None), 0),
    "coatrack": ((None, 1.85, None), 0),
    "ammobox": ((0.38, None, None), 0),
    "stool": ((0.75, 0.5, 0.4), 0),
    "stove": ((0.68, 0.95, 0.62), 0),
    "crate": ((1.0, 1.0, 1.0), 0),
    "barrel": ((0.6, 0.92, 0.6), 0),
    "toolcab": ((0.9, 1.9, 0.52), 0),
    "barrow": ((None, 0.75, None), 90),
    "milkcan": ((None, 0.68, None), 0),
    "sacks": ((0.95, 0.8, 0.85), 0),
    "saddle": ((None, 0.8, None), 0),
    "gardentools": ((None, 1.5, None), 0),
    "scarecrow": ((None, 2.5, None), 0),
    "pumpkin": ((0.5, None, None), 0),
    "well": ((1.9, None, None), 0),
    "outhouse": ((1.3, 2.35, 1.3), 0),
    "doghouse": ((1.05, None, None), 0),
    "pickup": ((2.05, 1.85, 5.2), 90),
    "trailer": ((2.1, 1.35, 4.9), 90),
    "cart": ((None, 1.5, None), 90),
    "roundbale": ((1.25, 1.5, 1.5), 0),
    "trough": ((2.4, None, None), 0),
    "woodpile": ((2.0, None, None), 0),
    "stump": ((0.6, None, None), 0),
    # Henry's own finds for the house (his pictures of 2026-12-12).
    "bobblehead": ((None, 0.34, None), 0),
    "wizard": ((None, 0.36, None), 0),
    "purple": ((None, 0.32, None), 0),
    "doll": ((None, 0.46, None), 0),
    # The weapon stall in the hall, after his picture "Befestigte Barrikade".
    "shopbar": ((3.3, 1.0, 0.66), 0),
    "sandbags": ((1.0, 0.72, 0.62), 0),
    "worklight": ((None, 1.85, None), 0),
    "ammochests": ((0.72, None, None), 0),
}
# Small things carry their texture at 1k.
SMALL = ("vest", "gasmask", "backpack", "boots", "gloves", "harness", "helmet", "intel", "jars", "boxes", "stool", "ammobox", "milkcan", "pumpkin", "gardentools", "stump", "barrel", "bobblehead", "wizard", "purple", "doll", "ammochests")
# Taken down to the tones of the farm at night; white enamel and china glare otherwise.
TONE = {"china": 0.6, "cooker": 0.72, "fridge": 0.72, "outhouse": 0.55, "cart": 0.6, "roundbale": 0.5, "milkcan": 0.55, "sacks": 0.6,
    "pickup": 0.75, "scarecrow": 0.75, "well": 0.7, "trough": 0.7, "trailer": 0.75, "doghouse": 0.75, "woodpile": 0.7, "stump": 0.7, "pumpkin": 0.7, "crate": 0.8, "sandbags": 0.75, "ammochests": 0.8}
wanted = args[2:] or [n for n in SPEC if os.path.exists(os.path.join(src, n + ".glb"))]

def bounds(o):
    c = [v.co for v in o.data.vertices]
    return (Vector([min(v[i] for v in c) for i in range(3)]), Vector([max(v[i] for v in c) for i in range(3)]))

for name in wanted:
    size, turn = SPEC[name]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(src, name + ".glb"))
    parts = [x for x in bpy.data.objects if x.type == 'MESH']
    for p in parts:
        m = p.matrix_world.copy(); p.parent = None; p.matrix_world = m
    bpy.ops.object.select_all(action='DESELECT')
    for p in parts: p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.data.transform(Matrix.Rotation(math.radians(turn), 4, 'Z') @ o.matrix_world); o.matrix_world = Matrix()
    lo, hi = bounds(o); now = hi - lo
    # Godot's wide, high, deep are Blender's x, z, y.
    want = [size[0], size[2], size[1]]
    given = [want[i] / now[i] for i in range(3) if want[i]]
    factors = [want[i] / now[i] if want[i] else given[0] for i in range(3)]
    mid = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    o.data.transform(Matrix.Diagonal((*factors, 1)) @ Matrix.Translation(-mid))
    o.name = o.data.name = name
    for m in o.data.materials:
        m.name = name
        b = [n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'][0]
        if not b.inputs['Roughness'].links: b.inputs['Roughness'].default_value = 0.75
        if not b.inputs['Metallic'].links: b.inputs['Metallic'].default_value = 0.0
    lo, hi = bounds(o); s = hi - lo
    if name in TONE:
        import numpy as np
        for i in bpy.data.images:
            if i.size[0]:
                a = np.empty(len(i.pixels), dtype=np.float32); i.pixels.foreach_get(a)
                a = a.reshape(-1, 4); a[:, :3] *= TONE[name]; i.pixels.foreach_set(a.ravel()); i.update(); i.pack()
    if name in SMALL:
        for i in bpy.data.images:
            if i.size[0] > 1024: i.scale(1024, 1024)
    pics = [(i.name, tuple(i.size)) for i in bpy.data.images if i.size[0]]
    print("PROP %s: %.2f wide %.2f high %.2f deep, %d faces, %d materials, %s" % (name, s.x, s.z, s.y, len(o.data.polygons), len(o.data.materials), pics))
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, name + ".glb"), export_format='GLB', use_selection=True, export_image_format='JPEG', export_jpeg_quality=90, export_animations=False)
    # Pictures.
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 16; sc.cycles.use_denoising = True
    sc.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.6, .6, .6, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 1.1
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 2; sun.rotation_euler = (.8, .3, .4); sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
    sc.render.resolution_x = 480; sc.render.resolution_y = 400
    reach = s.length * 1.55
    for tag, d in (("a", (0, -1, .12)), ("b", (.75, -1, .5)), ("c", (-.6, 1, .5))):
        d = Vector(d).normalized()
        cam.location = Vector((0, 0, s.z / 2)) + d * reach
        cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = os.path.join(out, name + "_" + tag + ".png")
        bpy.ops.render.render(write_still=True)
