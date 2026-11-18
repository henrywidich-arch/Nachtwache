# Makes the Striker's explosive growth (Effects.drop_growths) from a generated textured .glb
# (Henry 2026-11-18: the Meshy "Organic Flesh Bud", so that the balls look like the buds of
# the plant infected). Reduces it to a few thousand triangles, centres it on the origin,
# scales it to a diameter of 1 m (the game sizes it) and shrinks its textures.
#   blender --background --factory-startup --python tools/blender_prepare_bud.py -- <in.glb> <out.glb> [triangles 2400] [texture 512]
import bpy, sys
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
source, out = args[0], args[1]
target = int(args[2]) if len(args) > 2 else 2400
size = int(args[3]) if len(args) > 3 else 512

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=source)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
model = bpy.context.view_layer.objects.active
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for o in list(bpy.context.scene.objects):
    if o != model:
        bpy.data.objects.remove(o, do_unlink=True)
mesh = model.data
mesh.calc_loop_triangles()
before = len(mesh.loop_triangles)
if before > target:
    mod = model.modifiers.new("decimate", "DECIMATE")
    mod.ratio = target / before
    bpy.ops.object.modifier_apply(modifier=mod.name)
mesh.calc_loop_triangles()
# Centred, one metre across at its widest.
low = Vector((min(v.co[i] for v in mesh.vertices) for i in range(3)))
high = Vector((max(v.co[i] for v in mesh.vertices) for i in range(3)))
centre = (low + high) * 0.5
scale = 1.0 / max(high - low)
for v in mesh.vertices:
    v.co = (v.co - centre) * scale
model.name = "Bud"
mesh.name = "Bud"
for poly in mesh.polygons:
    poly.use_smooth = True
for image in bpy.data.images:
    if image.size[0] > size:
        image.scale(size, size)
print("BUD triangles", before, "->", len(mesh.loop_triangles), "textures", size)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_normals=True,
                          export_materials="EXPORT", export_animations=False,
                          export_image_format="JPEG", export_image_quality=88)
print("EXPORTED", out)
