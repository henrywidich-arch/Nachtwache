"""Makes the Platzer ("burster"): the small exploding infected. Meshy figure and rig -> assets/models/burster.glb.
  blender --background --factory-startup --python tools/blender_make_burster.py -- <rigged.glb> <out.glb> <review folder>
Nameless end bones and the rig's extra points go to their parents (the game tells limbs apart by the bone tree)."""
import bpy, sys, os
from mathutils import Vector
src, out, rev = sys.argv[-3:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
body = [o for o in bpy.data.objects if o.type == "MESH" and o.find_armature() == arm][0]
for o in list(bpy.data.objects):
    if o not in (arm, body): bpy.data.objects.remove(o)
for pb in arm.pose.bones: pb.custom_shape = None
extra = {b.name: b.parent.name for b in arm.data.bones if b.name in ("headfront",) or b.name.startswith("Bone_") or b.name.endswith("HandMiddle4")}
for name, parent in extra.items():
    g = body.vertex_groups.get(name)
    if g is None: continue
    to = body.vertex_groups.get(parent) or body.vertex_groups.new(name=parent)
    for v in body.data.vertices:
        for w in v.groups:
            if w.group == g.index and w.weight > 0: to.add([v.index], w.weight, "ADD"); break
    body.vertex_groups.remove(g)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
for n in extra: arm.data.edit_bones.remove(arm.data.edit_bones[n])
bpy.ops.object.mode_set(mode="OBJECT")
m = body.data.materials[0]; m.name = "burster"
b = [n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"][0]
b.inputs["Roughness"].default_value = 0.72; b.inputs["Metallic"].default_value = 0.0
body.name = body.data.name = "burster"
for b in arm.data.bones: print("BONE", b.name, [round(x, 3) for x in arm.matrix_world @ b.head_local])
bpy.ops.object.select_all(action="DESELECT"); body.select_set(True); arm.select_set(True); bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_image_format="JPEG", export_jpeg_quality=90, export_animations=False, export_influence_nb=4)
sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 12; sc.cycles.use_denoising = True; sc.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.7, .7, .7, 1)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = "ORTHO"
for tag, at, scale, res in (("front", (0, -4, .85), 1.9, 700), ("side", (4, 0, .85), 1.9, 700), ("face", (0, -4, 1.5), .4, 800), ("faceside", (4, 0, 1.5), .4, 800)):
    cam.location = at; cam.data.ortho_scale = scale; sc.render.resolution_x = sc.render.resolution_y = res
    cam.rotation_euler = (Vector((0, 0, at[2])) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(rev, "burster_%s.png" % tag); bpy.ops.render.render(write_still=True)
# The growths glow: what is orange in the skin, as a map of its own.
import numpy as np
img = [i for i in bpy.data.images if i.size[0] == 2048][0]
a = np.empty(2048 * 2048 * 4, np.float32); img.pixels.foreach_get(a); a = a.reshape(1024, 2, 1024, 2, 4).mean(axis=(1, 3))
r, g, b = a[..., 0], a[..., 1], a[..., 2]
mask = np.clip((r - b - 0.32) / 0.2, 0, 1) * np.clip((r - 0.5) / 0.25, 0, 1)
o = np.ones((1024, 1024, 4), np.float32); o[..., :3] = a[..., :3] * mask[..., None]
n = bpy.data.images.new("glow", 1024, 1024, alpha=False); n.pixels.foreach_set(o.ravel()); n.filepath_raw = out.replace(".glb", "_glow.jpg"); n.file_format = "JPEG"; n.save()
print("GLOW share", float((mask > .5).mean()))
