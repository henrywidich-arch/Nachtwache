# Puts the combine harvester together out of its single parts (Meshy models made from
# Henry's pictures of 2026-12-13) and builds the reel, the auger and the rear axle itself.
#   blender --background --factory-startup --python tools/blender_harvester.py -- <folder with the parts> <folder with the part pictures> <out folder>
# Writes harvester.glb (every moving part an object of its own, its origin where it turns),
# harvester_driver.glb and harvester_launcher.glb. Forward is +y here, -z in Godot.
import bpy, sys, os, math
from mathutils import Vector, Matrix

parts, pictures, out = sys.argv[sys.argv.index('--') + 1:][:3]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def bounds(o):
    c = [v.co for v in o.data.vertices]
    return Vector([min(v[i] for v in c) for i in range(3)]), Vector([max(v[i] for v in c) for i in range(3)])


def shrink(o, size):
    for slot in o.material_slots:
        for node in slot.material.node_tree.nodes:
            if node.type == 'TEX_IMAGE' and node.image and max(node.image.size) > size:
                node.image.scale(size, size)


def load(name, turn=0.0, scale=(1, 1, 1), texture=2048):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(parts, name + '.glb'))
    o = [x for x in bpy.data.objects if x not in before and x.type == 'MESH'][0]
    world = o.matrix_world.copy()
    o.parent = None
    o.matrix_world = Matrix()
    o.data.transform(Matrix.Diagonal((*scale, 1)) @ Matrix.Rotation(math.radians(turn), 4, 'Z') @ world)
    for x in [x for x in bpy.data.objects if x not in before and x != o]:
        bpy.data.objects.remove(x)
    shrink(o, texture)
    for slot in o.material_slots:
        slot.material.name = 'Harvester_' + name
        slot.material.use_backface_culling = False
    return o


def name(o, title, at=(0, 0, 0), parent=None):
    o.name = o.data.name = title
    o.location = at
    if parent:
        o.parent = parent
    return o


def shift(o, by):
    o.data.transform(Matrix.Translation(by))


# ---------------------------------------------------------------- the body
S = 6.0
TALL = 1.2
body = load('body', 90, (S, S, S * TALL), 4096)
name(body, 'Body')
shift(body, (0, 0, 2.27))          # its foot 0.35 m over the ground, the deck at 1.62
DECK = 1.64
# The model closes the cab with sheets where the picture had no glass: out with them.
gone = set()
for i in range(13):
    for k in range(12):
        z = 1.88 + k * 0.1
        rays = [((-0.66 + i * 0.11, 6, z), (0, -1, 0)), ((0, 1.55 + i * 0.07, z), (1, 0, 0)), ((0, 1.55 + i * 0.07, z), (-1, 0, 0))]
        for start, way in rays:
            at, way = Vector(start), Vector(way)
            for hop in range(8):
                hit, where, n, face = body.ray_cast(at, way)
                if not hit or (way.y and where.y < 1.36) or (way.x and abs(where.x) > 1.2):
                    break
                if body.data.polygons[face].area > 0.035:
                    gone.add(face)
                at = where + way * 0.004
print('CAB sheets', len(gone), [(round(body.data.polygons[g].area, 2), [round(c, 2) for c in body.data.polygons[g].center]) for g in gone])
import bmesh
bm = bmesh.new()
bm.from_mesh(body.data)
bm.faces.ensure_lookup_table()
bmesh.ops.delete(bm, geom=[bm.faces[i] for i in gone], context='FACES')
bm.to_mesh(body.data)
bm.free()

# ---------------------------------------------------------------- wheels
# The wheel's outer face looks to -y in its file; it becomes the left wheel (outwards -x).
wheel = load('wheel', -90, (1, 1, 1))
low, high = bounds(wheel)
shift(wheel, -(low + high) / 2)
r = (high.z - low.z) / 2
w = high.x - low.x
wheel.data.transform(Matrix.Diagonal((0.62 / w, 1 / r, 1 / r, 1)))   # radius 1, 0.62 m wide
name(wheel, 'Wheel')

# ---------------------------------------------------------------- cab
seat = load('seat', 180, (0.95, 0.95, 0.95), 512)
low, high = bounds(seat)
shift(seat, (0, 0, -low.z))
name(seat, 'Seat', (0.08, 1.56, DECK), body)
console = load('console', 0, (0.85, 0.85, 0.85), 1024)
low, high = bounds(console)
shift(console, (0, 0, -low.z))
name(console, 'Console', (-0.52, 2.12, DECK), body)
column = load('steering', 0, (0.92, 0.92, 0.92), 1024)
low, high = bounds(column)
shift(column, (0, 0, -low.z))
# The rim: the plane through its outermost points, everything above a hand under it turns.
import numpy as np
pts = np.array([v.co[:] for v in column.data.vertices])
top = pts[pts[:, 2] > pts[:, 2].max() * 0.74]
mid = top.mean(axis=0)
far = top[np.linalg.norm(top - mid, axis=1) > 0.19]
mid = (far.min(axis=0) + far.max(axis=0)) / 2
normal = Vector(np.linalg.svd(far - far.mean(axis=0))[2][2])
if normal.z < 0:
    normal = -normal
print('STEERING centre', mid, 'normal', normal)
import bmesh
bm = bmesh.new()
bm.from_mesh(column.data)
turns = [f for f in bm.faces if (f.calc_center_median() - Vector(mid)).dot(normal) > -0.085]
rim_mesh = column.data.copy()
bmesh.ops.delete(bm, geom=turns, context='FACES')
bm.to_mesh(column.data)
bm.free()
bm = bmesh.new()
bm.from_mesh(rim_mesh)
stays = [f for f in bm.faces if not (f.calc_center_median() - Vector(mid)).dot(normal) > -0.085]
bmesh.ops.delete(bm, geom=stays, context='FACES')
bm.to_mesh(rim_mesh)
bm.free()
rim = bpy.data.objects.new('SteeringWheel', rim_mesh)
scene.collection.objects.link(rim)
# Its own z is the axle it turns about.
axle = normal.to_track_quat('Z', 'Y').to_matrix().to_4x4()
rim_mesh.transform(axle.inverted() @ Matrix.Translation(-Vector(mid)))
name(column, 'Column', (0.08, 2.06, DECK), body)
rim.parent = column
rim.matrix_local = Matrix.Translation(Vector(mid)) @ axle

# ---------------------------------------------------------------- pipe, ladder
pipe = load('pipe', -90, (3.3, 3.3, 3.3))
low, high = bounds(pipe)
shift(pipe, (0, -high.y, -(low.z + 0.45)))
name(pipe, 'Pipe', (-0.92, 0.35, 2.98), body)
ladder = load('ladder', -90, (1.6, 1.6, 1.6), 1024)
low, high = bounds(ladder)
shift(ladder, (-high.x, 0, -low.z))
name(ladder, 'Ladder', (-1.2, 2.12, 0.34), body)

# ---------------------------------------------------------------- the front
feeder = load('feeder', 180, (1.7, 1.75, 1.7))
low, high = bounds(feeder)
shift(feeder, (0, -low.y, -high.z * 0.6))
name(feeder, 'Feeder', (0, 1.75, 1.15))
header = load('header', 180, (4.63, 4.63, 5.9))
low, high = bounds(header)
shift(header, (0, -low.y, -low.z))
low, high = bounds(header)
print('HEADER', low, high)
name(header, 'Header', (0, 1.25, -0.97), feeder)


# ---------------------------------------------------------------- built here: reel, auger, axle
def paint(title, picture, box):
    """A tile of paint cut out of one of the header's texture (lack_rot.png, stahl.png)."""
    img = bpy.data.images.load(os.path.join(pictures, picture))
    W, H = img.size
    x0, y0, x1, y1 = box
    px = np.array(img.pixels[:]).reshape(H, W, 4)[H - y1:H - y0, x0:x1]
    # Mirrored both ways, so that it repeats without a seam.
    px = np.concatenate([px, px[:, ::-1]], axis=1)
    px = np.concatenate([px, px[::-1]], axis=0)
    tile = bpy.data.images.new(title, px.shape[1], px.shape[0])
    tile.pixels = px.flatten().tolist()
    tile.scale(1024, 512)
    tile.pack()
    m = bpy.data.materials.new('Harvester_' + title)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    t = m.node_tree.nodes.new('ShaderNodeTexImage')
    t.image = tile
    m.node_tree.links.new(t.outputs[0], b.inputs['Base Color'])
    b.inputs['Roughness'].default_value = 0.62
    b.inputs['Metallic'].default_value = 0.35
    return m


red = paint('paint', 'lack_rot.png', (0, 0, 900, 216))
steel = paint('steel', 'stahl.png', (0, 0, 1100, 330))


class Build:
    def __init__(self):
        self.v, self.f, self.uv, self.m, self.s = [], [], [], [], []

    def face(self, pts, uv, mat, smooth=False):
        n = len(self.v)
        self.v += [tuple(p) for p in pts]
        self.f.append(list(range(n, n + len(pts))))
        self.uv += uv
        self.m.append(mat)
        self.s.append(smooth)

    def tube(self, a, b, ra, rb, sides, mat, caps=True):
        a, b = Vector(a), Vector(b)
        d = (b - a)
        q = d.to_track_quat('Z', 'Y')
        ring = [q @ Vector((math.cos(t), math.sin(t), 0)) for t in [math.tau * i / sides for i in range(sides)]]
        L = d.length
        for i in range(sides):
            p, n = ring[i], ring[(i + 1) % sides]
            u0, u1 = i / sides, (i + 1) / sides
            self.face([a + p * ra, a + n * ra, b + n * rb, b + p * rb], [(0, u0), (0, u1), (L, u1), (L, u0)], mat, sides > 6)
        if caps:
            for c, rr, flip in ((a, ra, True), (b, rb, False)):
                if rr > 0.004:
                    loop = [c + p * rr for p in ring]
                    if flip:
                        loop.reverse()
                    self.face(loop, [(v.y * .5, v.z * .5) for v in loop], mat)

    def bar(self, a, b, wide, thick, mat):
        """A flat bar between two points in a plane of constant x; `thick` along x."""
        a, b = Vector(a), Vector(b)
        d = (b - a)
        side = Vector((1, 0, 0)).cross(d).normalized() * wide / 2
        x = Vector((thick / 2, 0, 0))
        L = d.length
        c = [a - side - x, a + side - x, b + side - x, b - side - x, a - side + x, a + side + x, b + side + x, b - side + x]
        for q, w_ in (((0, 3, 2, 1), wide), ((4, 5, 6, 7), wide), ((0, 4, 7, 3), thick), ((1, 2, 6, 5), thick), ((0, 1, 5, 4), thick), ((3, 7, 6, 2), thick)):
            uv = [(0, 0), (L, 0), (L, w_), (0, w_)]
            self.face([c[i] for i in q], uv, mat)

    def make(self, title, mats, at, parent):
        me = bpy.data.meshes.new(title)
        me.from_pydata(self.v, [], self.f)
        layer = me.uv_layers.new(name='UVMap')
        for i, uv in enumerate(self.uv):
            layer.data[i].uv = uv
        for m in mats:
            me.materials.append(m)
        for p, m, s in zip(me.polygons, self.m, self.s):
            p.material_index = m
            p.use_smooth = s
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0002)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new(title, me)
        scene.collection.objects.link(o)
        o.location = at
        o.parent = parent
        return o


# The reel: three six-armed stars on a shaft, six bars with steel tines.
HALF = 2.0
R = 0.58
reel = Build()
reel.tube((-HALF - 0.12, 0, 0), (HALF + 0.12, 0, 0), 0.085, 0.085, 12, 0)
for x in (-HALF, 0.0, HALF):
    corners = [Vector((x, math.cos(math.tau * k / 6) * R, math.sin(math.tau * k / 6) * R)) for k in range(6)]
    for k in range(6):
        reel.bar((x, 0, 0), corners[k], 0.075, 0.035, 0)
        reel.bar(corners[k], corners[(k + 1) % 6], 0.07, 0.03, 0)
        reel.tube(corners[k] - Vector((0.04, 0, 0)), corners[k] + Vector((0.04, 0, 0)), 0.055, 0.055, 8, 1)
    reel.tube((x - 0.06, 0, 0), (x + 0.06, 0, 0), 0.15, 0.15, 12, 1)
for k in range(6):
    t = math.tau * k / 6
    at = Vector((0, math.cos(t) * R, math.sin(t) * R))
    reel.tube(at - Vector((HALF, 0, 0)), at + Vector((HALF, 0, 0)), 0.03, 0.03, 8, 0, False)
    # Dragged a little behind the turn (which goes over the top to the front and down).
    lean = t + 0.35
    way = Vector((0, math.cos(lean), math.sin(lean)))
    n = 17
    for i in range(n):
        x = -HALF + (i + 0.5) * 2 * HALF / n
        root = at + Vector((x, 0, 0))
        reel.tube(root - Vector((0.03, 0, 0)), root + Vector((0.03, 0, 0)), 0.043, 0.043, 6, 1)
        reel.tube(root, root + way * 0.2, 0.018, 0.003, 5, 1, False)
reel.make('Reel', [red, steel], (0, 1.22, 0.86), header)

# What carries it: an arm on either side, from the header's rear wall to the shaft.
arms = Build()
for x in (-2.1, 2.1):
    arms.bar((x, 0.12, 0.98), (x, 1.3, 0.86), 0.12, 0.05, 0)
    arms.bar((x, 0.2, 0.62), (x, 0.75, 0.9), 0.05, 0.05, 1)
    arms.tube((x - 0.05, 1.22, 0.86), (x + 0.05, 1.22, 0.86), 0.12, 0.12, 12, 1)
arms.make('Arms', [red, steel], (0, 0, 0), header)

# The auger: a shaft whose two screws carry towards the middle.
auger = Build()
auger.tube((-2.05, 0, 0), (2.05, 0, 0), 0.15, 0.15, 14, 0)
for side in (-1, 1):
    steps = 88
    turns_ = 4.0
    last = None
    for i in range(steps + 1):
        s = i / steps
        x = side * (2.02 - s * 1.75)
        t = side * s * turns_ * math.tau
        d = Vector((0, math.cos(t), math.sin(t)))
        now = (Vector((x, 0, 0)) + d * 0.14, Vector((x, 0, 0)) + d * 0.33)
        if last:
            u = s * turns_ * 1.4
            du = turns_ * 1.4 / steps
            auger.face([last[0], last[1], now[1], now[0]], [(u - du, 0), (u - du, .25), (u, .25), (u, 0)], 0, True)
        last = now
auger.make('Auger', [red], (0, 0.62, 0.42), header)
red.use_backface_culling = False

# The rear axle swings about its middle.
axle_ = Build()
axle_.tube((-0.82, 0, 0), (0.82, 0, 0), 0.09, 0.09, 10, 0)
for x0, x1, r0, r1 in ((-0.32, -0.16, 0.1, 0.2), (-0.16, 0.16, 0.2, 0.2), (0.16, 0.32, 0.2, 0.1), (-0.86, -0.76, 0.17, 0.17), (0.76, 0.86, 0.17, 0.17)):
    axle_.tube((x0, 0, 0), (x1, 0, 0), r0, r1, 12, 0)
axle_.tube((0, 0, 0.1), (0, 0, 0.6), 0.1, 0.12, 10, 0)
axle_.make('RearAxle', [steel], (0, -1.38, 0.55), None)
# A wall behind the seat, where the cab of the model runs back into the dark.
wall = Build()
wall.face([(-0.76, 0.72, 1.7), (0.76, 0.72, 1.7), (0.76, 0.72, 3.1), (-0.76, 0.72, 3.1)], [(0, 0), (1.5, 0), (1.5, 1.4), (0, 1.4)], 0)
wall.make('CabWall', [steel], (0, 0, 0), body)
front = Build()
front.tube((-1.15, 0, 0), (1.15, 0, 0), 0.13, 0.13, 10, 0)
for x0, x1 in ((-1.18, -0.95), (0.95, 1.18)):
    front.tube((x0, 0, 0), (x1, 0, 0), 0.24, 0.24, 12, 0)
front.make('FrontAxle', [steel], (0, 0.78, 0.85), None)


def export(roots, title):
    bpy.ops.object.select_all(action='DESELECT')
    for o in roots:
        o.select_set(True)
        for c in o.children_recursive:
            c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, title + '.glb'), export_format='GLB', use_selection=True, export_image_format='JPEG', export_image_quality=93, export_animations=False)


roots = [o for o in bpy.data.objects if o.parent is None]
export(roots, 'harvester')
for o in bpy.data.objects:
    if o.type == 'MESH':
        print('PART', o.name, len(o.data.polygons), [round(v, 2) for v in o.dimensions])

# ---------------------------------------------------------------- the driver and his launcher
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete()
launcher = load('launcher', -90, (0.46, 0.46, 0.46), 2048)   # the barrel looked to -x, now to +y
low, high = bounds(launcher)
# The origin where the hand holds it.
shift(launcher, (0, -(low.y + 0.1), -(low.z + 0.12)))
name(launcher, 'Launcher')
print('LAUNCHER', *bounds(launcher))
export([launcher], 'harvester_launcher')
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete()
bpy.ops.import_scene.gltf(filepath=os.path.join(parts, 'farmer.glb'))
for o in list(bpy.data.objects):
    if o.name.startswith('Icosphere'):
        bpy.data.objects.remove(o)
for o in bpy.data.objects:
    if o.type == 'MESH':
        o.name = o.data.name = 'Farmer'
        shrink(o, 2048)
        o.material_slots[0].material.name = 'Harvester_farmer'
export([o for o in bpy.data.objects if o.parent is None], 'harvester_driver')
