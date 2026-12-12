# Henry's architect book for the farm: a hardcover from his cover picture.
#   blender --background --python tools/blender_farm_book.py -- <cover.png> <spine.png> <out.glb>
# Stands upright, the cover towards local +z in Godot, the foot at the origin.
import bpy, sys
import numpy as np
cover, spine, out = sys.argv[sys.argv.index("--") + 1:][:3]
bpy.ops.wm.read_factory_settings(use_empty=True)
def px(path):
    i = bpy.data.images.load(path); a = np.array(i.pixels, dtype=np.float32).reshape(i.size[1], i.size[0], 4); return a
c, s = px(cover), px(spine)
# One sheet of 1600 x 1000: front 680, spine 120, back 680 (dark), pages 120.
sheet = np.ones((1000, 1600, 4), np.float32)
rng = np.random.default_rng(3)
sheet[:, :680] = c; sheet[:, 680:800] = s
sheet[:, 800:1480, :3] = np.array([.062, .055, .045]) + rng.normal(0, .006, (1000, 680, 1))
sheet[:, 1480:, :3] = np.array([.62, .55, .40]) * (1 + rng.normal(0, .09, (1, 120, 1)))
img = bpy.data.images.new("architect", 1600, 1000); img.pixels.foreach_set(np.clip(sheet, 0, 1).ravel()); img.update(); img.pack()
W, H, D = .25, .368, .045
t = .004
verts, faces, uvs = [], [], []
def quad(p, r):
    n = len(verts); verts.extend(p); faces.append((n, n+1, n+2, n+3)); u0, u1 = r; uvs.extend([(u0, 0), (u1, 0), (u1, 1), (u0, 1)])
F, S, B, P = (0, .425), (.4255, .4995), (.501, .924), (.927, .998)
def box(x0, x1, y0, y1, z0, z1, front, right, back, left, cap):
    quad([(x0,y0,z0),(x1,y0,z0),(x1,y0,z1),(x0,y0,z1)], front)
    quad([(x1,y0,z0),(x1,y1,z0),(x1,y1,z1),(x1,y0,z1)], right)
    quad([(x1,y1,z0),(x0,y1,z0),(x0,y1,z1),(x1,y1,z1)], back)
    quad([(x0,y1,z0),(x0,y0,z0),(x0,y0,z1),(x0,y1,z1)], left)
    quad([(x0,y0,z1),(x1,y0,z1),(x1,y1,z1),(x0,y1,z1)], cap)
    quad([(x0,y1,z0),(x1,y1,z0),(x1,y0,z0),(x0,y0,z0)], cap)
d = (.51, .52)
h, w = D / 2, W / 2
box(-w, w, -h, -h + t, 0, H, F, d, d, d, d)
box(-w, w, h - t, h, 0, H, d, d, B, d, d)
box(-w, -w + t, -h, h, 0, H, d, d, d, S, d)
box(-w + t, w - .007, -h + t, h - t, .006, H - .006, P, P, P, P, P)
m = bpy.data.meshes.new("architect"); m.from_pydata(verts, [], faces)
l = m.uv_layers.new(name="UVMap"); l.data.foreach_set("uv", np.array(uvs, np.float32).ravel())
mat = bpy.data.materials.new("architect"); mat.use_nodes = True
b = mat.node_tree.nodes["Principled BSDF"]; tex = mat.node_tree.nodes.new("ShaderNodeTexImage"); tex.image = img
mat.node_tree.links.new(tex.outputs["Color"], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = .6; b.inputs["Metallic"].default_value = 0
m.materials.append(mat); o = bpy.data.objects.new("architect", m); bpy.context.scene.collection.objects.link(o); o.select_set(True)
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', use_selection=True, export_image_format='JPEG', export_jpeg_quality=92)
print("BOOK ok")
