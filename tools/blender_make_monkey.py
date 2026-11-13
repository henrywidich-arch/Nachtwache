"""The monkeys of the secret jungle (JungleLevel, Monkey): one GLB per look, each with its body, its skeleton,
its weights and the clips the game plays (MonkeyVisual._clip_named): idle, walk, run, jump, attack, throw, hit,
scream, death.

  blender --background --factory-startup --python tools/blender_make_monkey.py -- \\
      --look monkey|monkey_red|ape --out assets/models/monkeys/<look>.glb [--review <folder>]

The body is grown out of a skeleton of points with radii (a skin modifier, then smoothed twice), the ears, eyes
and fangs are put on, the colours of the fur, the face, the hands and the belly are painted into the vertices
(the game lays its fur over them), and every vertex is weighed between the bones it lies nearest to. The clips
are made here, pose by pose, and baked frame by frame.

The animal stands on all fours and looks along -Y in Blender (+Z in the game's file), its left is +X, up is +Z;
its feet stand on z = 0.
"""
import bpy, sys, os, math, random
import numpy as np
from mathutils import Vector, Quaternion, Matrix, Euler

FPS = 30
OPT = {"look": "monkey", "out": None, "review": None}


def log(*a):
    print("[monkey]", *a)


def parse():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    i = 0
    while i < len(args):
        key = args[i].lstrip("-")
        OPT[key] = args[i + 1]
        i += 2


# ------------------------------------------------------------------------------------------------ the looks
# node: name -> (x, y, z, radius) for the left side and the middle; "*L" nodes are mirrored to "*R".
SMALL = {
    "pelvis": (0, 0.11, 0.43, 0.118), "belly": (0, -0.03, 0.455, 0.14), "chest": (0, -0.18, 0.48, 0.148),
    "neck": (0, -0.285, 0.54, 0.075), "head": (0, -0.355, 0.6, 0.112), "crown": (0, -0.34, 0.655, 0.082),
    "brow": (0, -0.43, 0.63, 0.048), "muzzle": (0, -0.47, 0.56, 0.055), "chin": (0, -0.435, 0.525, 0.047),
    "shoulderL": (0.115, -0.225, 0.48, 0.064), "elbowL": (0.135, -0.255, 0.26, 0.047), "wristL": (0.125, -0.285, 0.075, 0.037),
    "handL": (0.125, -0.335, 0.03, 0.042), "fingerL": (0.125, -0.38, 0.022, 0.028),
    "hipL": (0.085, 0.12, 0.41, 0.078), "kneeL": (0.115, 0.0, 0.235, 0.058), "ankleL": (0.105, 0.125, 0.075, 0.041),
    "footL": (0.105, 0.05, 0.03, 0.042), "toeL": (0.105, -0.0, 0.022, 0.029),
    "tail1": (0, 0.21, 0.44, 0.03), "tail2": (0, 0.32, 0.47, 0.025), "tail3": (0, 0.42, 0.53, 0.021),
    "tail4": (0, 0.49, 0.62, 0.017), "tail5": (0, 0.5, 0.72, 0.013), "tail6": (0, 0.46, 0.79, 0.01),
}
SMALL_EDGES = [
    ("pelvis", "belly"), ("belly", "chest"), ("chest", "neck"), ("neck", "head"), ("head", "crown"), ("head", "brow"),
    ("head", "muzzle"), ("head", "chin"),
    ("chest", "shoulderL"), ("shoulderL", "elbowL"), ("elbowL", "wristL"), ("wristL", "handL"), ("handL", "fingerL"),
    ("pelvis", "hipL"), ("hipL", "kneeL"), ("kneeL", "ankleL"), ("ankleL", "footL"), ("footL", "toeL"),
    ("pelvis", "tail1"), ("tail1", "tail2"), ("tail2", "tail3"), ("tail3", "tail4"), ("tail4", "tail5"), ("tail5", "tail6"),
]
APE = {
    "pelvis": (0, 0.24, 0.74, 0.19), "belly": (0, 0.02, 0.86, 0.27), "chest": (0, -0.24, 1.0, 0.3),
    "neck": (0, -0.44, 1.12, 0.17), "head": (0, -0.58, 1.2, 0.2), "crown": (0, -0.47, 1.3, 0.1),
    "brow": (0, -0.62, 1.22, 0.085), "muzzle": (0, -0.67, 1.09, 0.1), "chin": (0, -0.6, 1.02, 0.09),
    "shoulderL": (0.29, -0.34, 1.08, 0.13), "elbowL": (0.37, -0.38, 0.62, 0.1), "wristL": (0.36, -0.42, 0.18, 0.078),
    "handL": (0.36, -0.47, 0.07, 0.088), "fingerL": (0.36, -0.53, 0.05, 0.06),
    "hipL": (0.16, 0.25, 0.68, 0.13), "kneeL": (0.23, 0.1, 0.4, 0.11), "ankleL": (0.21, 0.3, 0.1, 0.08),
    "footL": (0.21, 0.17, 0.05, 0.085), "toeL": (0.21, 0.07, 0.04, 0.06),
}
APE_EDGES = [e for e in SMALL_EDGES if not e[0].startswith("tail") and not e[1].startswith("tail")]

# bone: (head node or point, tail node or point, parent)
def bones_of(nodes):
    out = [
        ("hips", "pelvis", "belly", None), ("spine", "belly", "chest", "hips"), ("neck", "chest", "neck", "spine"),
        ("head", "neck", "brow", "neck"),
    ]
    for s in "LR":
        out += [
            ("upperarm." + s, "shoulder" + s, "elbow" + s, "spine"), ("forearm." + s, "elbow" + s, "wrist" + s, "upperarm." + s),
            ("hand." + s, "wrist" + s, "finger" + s, "forearm." + s),
            ("thigh." + s, "hip" + s, "knee" + s, "hips"), ("shin." + s, "knee" + s, "ankle" + s, "thigh." + s),
            ("foot." + s, "ankle" + s, "toe" + s, "shin." + s),
        ]
    parent = "hips"
    for i in range(1, 7):
        a, b = "tail%d" % i, "tail%d" % (i + 1)
        if a in nodes and b in nodes:
            out.append(("tail%d" % i, a, b, parent))
            parent = "tail%d" % i
    return out

LOOKS = {
    "monkey": {"nodes": SMALL, "edges": SMALL_EDGES, "scale": 1.0,
               "fur": (0.36, 0.27, 0.19), "belly": (0.58, 0.47, 0.34), "face": (0.66, 0.46, 0.4), "skin": (0.3, 0.22, 0.2),
               "back": None, "ear": 1.0, "fangs": 0.022, "tail": True, "sores": 5},
    "monkey_red": {"nodes": SMALL, "edges": SMALL_EDGES, "scale": 1.06,
                   "fur": (0.55, 0.36, 0.19), "belly": (0.7, 0.55, 0.36), "face": (0.82, 0.18, 0.14), "skin": (0.45, 0.16, 0.14),
                   "back": (0.42, 0.26, 0.14), "ear": 0.8, "fangs": 0.026, "tail": True, "sores": 7,
                   "tweak": {"muzzle": (0, -0.47, 0.545, 0.052), "crown": (0, -0.35, 0.645, 0.075)}},
    "ape": {"nodes": APE, "edges": APE_EDGES, "scale": 1.0,
            "fur": (0.1, 0.095, 0.095), "belly": (0.17, 0.16, 0.16), "face": (0.13, 0.115, 0.115), "skin": (0.08, 0.07, 0.07),
            "back": (0.42, 0.42, 0.43), "ear": 1.2, "fangs": 0.075, "tail": False, "sores": 4},
}


def full_nodes(look):
    nodes = dict(look["nodes"])
    nodes.update(look.get("tweak", {}))
    out = {}
    for name, (x, y, z, r) in nodes.items():
        s = look["scale"]
        if name.endswith("L"):
            out[name] = (Vector((x, y, z)) * s, r * s)
            out[name[:-1] + "R"] = (Vector((-x, y, z)) * s, r * s)
        else:
            out[name] = (Vector((x, y, z)) * s, r * s)
    return out


def full_edges(look):
    out = []
    for a, b in look["edges"]:
        if a.endswith("L") or b.endswith("L"):
            out.append((a, b))
            out.append((a[:-1] + "R" if a.endswith("L") else a, b[:-1] + "R" if b.endswith("L") else b))
        else:
            out.append((a, b))
    return out


# ------------------------------------------------------------------------------------------------ the body
def apply_all(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    for mod in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)


## How far a metaball's surface lies from its middle, as a share of its radius (threshold 0.6, stiffness 2).
REACH = 0.62


def face_frame(look, nodes):
    """The points of the head, from its middle (head) and radius: brow, muzzle, cheeks, jaw, the eye sockets,
    the eyes, the mouth, the fangs and the ears."""
    h, hr = nodes["head"]
    ape = look is LOOKS["ape"]
    snout = 0.85 if ape else 1.0
    F = {
        "cranium": (h + Vector((0, hr * 0.12, hr * 0.18)), Vector((0.95, 1.0, 0.92)) * hr),
        "brow": (h + Vector((0, -hr * 0.72, hr * 0.36)), Vector((0.9, 0.3, 0.26 if not ape else 0.32)) * hr),
        "muzzle": (h + Vector((0, -hr * 0.92 * snout, -hr * 0.32)), Vector((0.5, 0.52 * snout, 0.44)) * hr * (1.15 if ape else 1.0)),
        "jaw": (h + Vector((0, -hr * 0.72, -hr * 0.68)), Vector((0.42, 0.42, 0.28)) * hr),
        "cheekL": (h + Vector((hr * 0.46, -hr * 0.5, -hr * 0.18)), Vector((0.36, 0.36, 0.36)) * hr),
        "cheekR": (h + Vector((-hr * 0.46, -hr * 0.5, -hr * 0.18)), Vector((0.36, 0.36, 0.36)) * hr),
        "socketL": (h + Vector((hr * 0.32, -hr * 0.86, hr * 0.12)), Vector((0.2, 0.2, 0.2)) * hr),
        "socketR": (h + Vector((-hr * 0.32, -hr * 0.86, hr * 0.12)), Vector((0.2, 0.2, 0.2)) * hr),
    }
    if ape:
        F["crest"] = (h + Vector((0, hr * 0.15, hr * 0.85)), Vector((0.3, 0.7, 0.45)) * hr)
    return F


def body(look, nodes):
    """The body as metaballs - a capsule along every bone of the skeleton, the head of several rounded
    pieces with the eye sockets pressed in - turned into a mesh and thinned out."""
    s = look["scale"]
    mb = bpy.data.metaballs.new("monkey")
    mb.resolution = 0.0085 * s * (2.0 if look is LOOKS["ape"] else 1.0)
    mb.render_resolution = mb.resolution
    mb.threshold = 0.6
    skip = {"crown", "brow", "muzzle", "chin"}
    for a, b in full_edges(look):
        if a in skip or b in skip:
            continue
        pa, ra = nodes[a]
        pb, rb = nodes[b]
        steps = max(1, int((pb - pa).length / (min(ra, rb) * 0.9)))
        # A row of balls from one end to the other (tapering as the radii do): smooth limbs.
        for i in range(steps + 1):
            t = i / steps
            e = mb.elements.new(type="BALL")
            e.co = pa.lerp(pb, t)
            e.radius = (ra + (rb - ra) * t) / REACH
            e.stiffness = 2.0
    # The trunk a little wider than deep: ellipsoids over it.
    for n in ("pelvis", "belly", "chest"):
        p, r = nodes[n]
        e = mb.elements.new(type="ELLIPSOID")
        e.co = p
        e.radius = r * 0.86 / REACH
        e.size_x, e.size_y, e.size_z = 1.05, 1.15, 0.92
        e.stiffness = 2.0
    for key, (p, radii) in face_frame(look, nodes).items():
        e = mb.elements.new(type="ELLIPSOID")
        e.co = p
        big = max(radii)
        e.radius = big / REACH
        e.size_x, e.size_y, e.size_z = radii.x / big, radii.y / big, radii.z / big
        e.stiffness = 2.0
        if key.startswith("socket"):
            e.use_negative = True
            e.stiffness = 4.0
    holder = bpy.data.objects.new("MonkeyBalls", mb)
    bpy.context.scene.collection.objects.link(holder)
    deps = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(holder.evaluated_get(deps))
    bpy.data.objects.remove(holder)
    obj = bpy.data.objects.new("Monkey", me)
    bpy.context.scene.collection.objects.link(obj)
    log("balls: %d vertices" % len(me.vertices))
    # Thinned out to what a game wants, then smoothed.
    dec = obj.modifiers.new("thin", "DECIMATE")
    dec.ratio = min(1.0, 9000.0 / max(1, len(me.polygons)))
    sm = obj.modifiers.new("smooth", "SMOOTH")
    sm.factor = 0.5
    sm.iterations = 2
    apply_all(obj)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def ball(name, at, radii, segments=16, rings=10):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1.0, location=at)
    o = bpy.context.active_object
    o.name = name
    o.scale = radii
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return o


def cone(name, at, radius, depth, tilt):
    bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=radius, radius2=0.0, depth=depth, location=at)
    o = bpy.context.active_object
    o.name = name
    o.rotation_euler = tilt
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    return o


def mat(name, color, rough=0.9):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if name == "fur":
        attr = m.node_tree.nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Col"
        m.node_tree.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    return m


def parts(look, nodes, obj):
    s = look["scale"]
    head, hr = nodes["head"]
    brow, _ = nodes["brow"]
    muzzle, mr = nodes["muzzle"]
    F = face_frame(look, nodes)
    extra = []
    # Ears: flat round shells at the sides of the head, a little behind the eyes.
    for side in (1, -1):
        e = ball("ear", head + Vector((side * hr * 0.97, hr * 0.12, hr * 0.15)), Vector((hr * 0.11, hr * 0.34, hr * 0.42)) * look["ear"])
        extra.append(e)
    # Eyes: in their sockets under the brow.
    eye_r = hr * 0.15
    eyes = []
    for key in ("socketL", "socketR"):
        at = F[key][0] + Vector((0, hr * 0.05, 0))
        eyes.append(ball("eye", at, Vector((eye_r, eye_r, eye_r)), 12, 8))
    # A mouth that stands a little open under the muzzle, and fangs out of the upper lip.
    mc, mrad = F["muzzle"]
    teeth = []
    f = look["fangs"]
    for side in (1, -1):
        at = mc + Vector((side * mrad.x * 0.38, -mrad.y * 0.78, -mrad.z * 0.62))
        teeth.append(cone("fang", at, f * 0.3, f, (math.radians(180 - 10), 0, 0)))
    mouth = ball("mouth", mc + Vector((0, -mrad.y * 0.8, -mrad.z * 0.5)), Vector((mrad.x * 0.62, mrad.y * 0.2, mrad.z * 0.16)), 14, 6)
    # Materials: the fur (its colours are in the vertices), the eyes, the mouth, the teeth.
    fur, eye_m, mouth_m, tooth_m = mat("fur", (1, 1, 1)), mat("eye", (1.0, 0.12, 0.05), 0.2), mat("mouth", (0.18, 0.03, 0.03), 0.5), mat("tooth", (0.85, 0.8, 0.66), 0.4)
    obj.data.materials.append(fur)
    for e in extra:
        e.data.materials.append(fur)
    for e in eyes:
        e.data.materials.append(eye_m)
    for t in teeth:
        t.data.materials.append(tooth_m)
    mouth.data.materials.append(mouth_m)
    bpy.ops.object.select_all(action="DESELECT")
    for o in extra + eyes + teeth + [mouth]:
        o.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.join()
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def paint(look, nodes, obj):
    me = obj.data
    col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    head, hr = nodes["head"]
    muzzle, mr = nodes["muzzle"]
    chest, cr = nodes["chest"]
    belly, br = nodes["belly"]
    rnd = random.Random(7)
    sores = [Vector((rnd.uniform(-0.15, 0.15), rnd.uniform(-0.25, 0.2), rnd.uniform(0.3, 0.55))) * look["scale"] for i in range(look["sores"])]
    if look is LOOKS["ape"]:
        sores = [Vector((rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), rnd.uniform(0.6, 1.0))) for i in range(look["sores"])]
    fur, bellyc, face, skin = Vector(look["fur"]), Vector(look["belly"]), Vector(look["face"]), Vector(look["skin"])
    hands = [nodes[n][0] for n in nodes if n[:-1] in ("hand", "finger", "foot", "toe")]
    vcol = []
    for v in me.vertices:
        p, n = v.co, v.normal
        c = fur.copy()
        # A little darker on the back, lighter below.
        if look["back"] is not None and p.z > chest.z - cr * 0.1 and p.y > chest.y - cr * 0.2 and p.y < nodes["pelvis"][0].y + 0.05 and n.z > 0.25 and (p - head).length > hr * 1.2:
            c = c.lerp(Vector(look["back"]), min(1.0, (n.z - 0.25) * 2.5))
        if n.z < -0.2 and p.z < belly.z + br * 0.2 and abs(p.x) < br * 0.9 and (p - head).length > hr * 1.3:
            c = c.lerp(bellyc, min(1.0, (-n.z - 0.2) * 2.0))
        # The face: the front of the head round the eyes and the muzzle, bare.
        d_face = (p - (muzzle * 0.6 + head * 0.4)).length
        if p.y < head.y - hr * 0.25 and d_face < hr * 1.05:
            c = c.lerp(face, min(1.0, (hr * 1.05 - d_face) / (hr * 0.35)))
        if (p - muzzle).length < mr * 1.4:
            c = c.lerp(face * 0.85, 0.6)
        # Hands and feet: bare, dark.
        for h in hands:
            if (p - h).length < hr * 0.5:
                c = c.lerp(skin, 0.8)
        # Sores of the sickness: bald, raw.
        for s in sores:
            d = (p - s).length
            if d < 0.05 * look["scale"] * (2.4 if look is LOOKS["ape"] else 1.0):
                c = c.lerp(Vector((0.45, 0.12, 0.1)), 0.75)
        # A little noise in the fur.
        k = 0.9 + 0.2 * rnd.random()
        vcol.append((c.x * k, c.y * k, c.z * k))
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            r, g, b = vcol[vi]
            col.data[li].color = (min(r, 1), min(g, 1), min(b, 1), 1.0)
    me.color_attributes.active_color = col


# ------------------------------------------------------------------------------------------------ the skeleton
def point(nodes, key):
    return nodes[key][0].copy() if isinstance(key, str) else Vector(key)


def rig(look, nodes, obj):
    data = bpy.data.armatures.new("MonkeyRig")
    arm = bpy.data.objects.new("MonkeyRig", data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    made = bones_of(nodes)
    for name, a, b, parent in made:
        eb = data.edit_bones.new(name)
        eb.head, eb.tail = point(nodes, a), point(nodes, b)
        eb.roll = 0.0
        if parent:
            eb.parent = data.edit_bones[parent]
            eb.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    # The weights: every vertex between the two or three bones it lies nearest to (the body was grown round
    # them). The ears, eyes, teeth and mouth go with the head alone.
    me = obj.data
    segs = [(name, point(nodes, a), point(nodes, b)) for name, a, b, parent in made]
    groups = {name: obj.vertex_groups.new(name=name) for name, a, b, p in made}
    head_c, hr = nodes["head"]
    face_mats = {i for i, m in enumerate(me.materials) if m.name.split(".")[0] in ("eye", "tooth", "mouth")}
    on_head = set()
    for poly in me.polygons:
        if poly.material_index in face_mats:
            on_head.update(poly.vertices)
    for v in me.vertices:
        p = v.co
        if v.index in on_head or ((p - head_c).length < hr * 1.25 and p.y < nodes["neck"][0].y - hr * 0.2):
            groups["head"].add([v.index], 1.0, "REPLACE")
            continue
        found = []
        for name, a, b in segs:
            ab = b - a
            t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
            d = (p - (a + ab * t)).length
            found.append((d, name))
        found.sort()
        best = found[:3]
        near = best[0][0]
        ws = [(1.0 / max(d - near + 0.012 * look["scale"], 1e-4) ** 3, name) for d, name in best]
        total = sum(w for w, n in ws)
        for w, name in ws:
            if w / total > 0.03:
                groups[name].add([v.index], w / total, "REPLACE")
    obj.parent = arm
    m = obj.modifiers.new("rig", "ARMATURE")
    m.object = arm
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return arm


# ------------------------------------------------------------------------------------------------ the clips
def q(axis, degrees):
    return Quaternion(axis, math.radians(degrees))


X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


class Pose:
    """Turns of the bones about the axes of the body (degrees): pitch about X (+ swings a hanging limb back,
    tips the front of the trunk down), yaw about Z, roll about Y; and how far the hips rise or fall."""
    def __init__(self):
        self.r = {}
        self.lift = 0.0
        self.shift = Vector((0, 0, 0))

    def add(self, bone, pitch=0.0, yaw=0.0, roll=0.0):
        p, y_, r = self.r.get(bone, (0.0, 0.0, 0.0))
        self.r[bone] = (p + pitch, y_ + yaw, r + roll)


def wave(t, phase=0.0):
    return math.sin(2 * math.pi * (t + phase))


def ease(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def key(t, frames):
    """Linear blend through [(time, value)...] at t."""
    if t <= frames[0][0]:
        return frames[0][1]
    for (t0, v0), (t1, v1) in zip(frames, frames[1:]):
        if t <= t1:
            k = ease((t - t0) / max(t1 - t0, 1e-6))
            return v0 + (v1 - v0) * k
    return frames[-1][1]


def legs(P, t, gait, amount, bend, ape):
    # gait: phase of each leg in the cycle (front left, front right, hind left, hind right)
    for i, (limb, s) in enumerate((("arm", "L"), ("arm", "R"), ("leg", "L"), ("leg", "R"))):
        ph = gait[i]
        sw = wave(t, ph)
        lift = max(0.0, wave(t, ph + 0.25))
        if limb == "arm":
            P.add("upperarm." + s, -amount * sw)
            P.add("forearm." + s, bend * lift * (0.7 if ape else 1.0))
            P.add("hand." + s, -bend * 0.5 * lift + amount * 0.3 * sw)
        else:
            P.add("thigh." + s, -amount * sw)
            P.add("shin." + s, -bend * lift)
            P.add("foot." + s, bend * 0.6 * lift + amount * 0.4 * sw)


def tail(P, t, swing, up=0.0):
    for i in range(1, 7):
        P.add("tail%d" % i, -up + 6.0 * wave(t, i * 0.08) * swing, 10.0 * wave(t * 0.7, i * 0.12) * swing)


def rear(P, k, ape):
    """Stands up on the hind legs by k (0..1): the trunk turns up about the hips, the legs stay under it."""
    up = (58.0 if not ape else 50.0) * k
    P.add("hips", -up)
    for s in "LR":
        P.add("thigh." + s, up * 0.9)
        P.add("shin." + s, -12 * k)
        P.add("foot." + s, 8 * k)
        P.add("upperarm." + s, up * 0.55)
    P.add("neck", up * 0.45)
    P.add("head", up * 0.35)
    P.lift += 0.04 * k


def clip_idle(P, t, ape):
    P.add("spine", 2.0 * wave(t * 2))
    P.add("neck", 3.0 * wave(t, 0.2))
    P.add("head", 6.0 * wave(t * 2, 0.1), 28.0 * key(t, [(0, 0), (0.2, 1), (0.45, 1), (0.6, -1), (0.85, -1), (1.0, 0)]))
    for s in "LR":
        P.add("upperarm." + s, 2.0 * wave(t * 2))
    tail(P, t, 1.0, 5.0)
    P.lift += 0.005 * wave(t * 2)


def clip_walk(P, t, ape):
    legs(P, t, (0.0, 0.5, 0.75, 0.25), 24.0 if not ape else 20.0, 34.0, ape)
    P.add("hips", 3.0 * wave(t * 2), 4.0 * wave(t), 3.0 * wave(t, 0.25))
    P.add("spine", -2.0 * wave(t * 2))
    P.add("head", -3.0 * wave(t * 2), -3.0 * wave(t))
    tail(P, t, 1.3)
    P.lift += 0.012 * abs(wave(t * 2)) * (2.0 if ape else 1.0)


def clip_run(P, t, ape):
    # A bound: the front pair together, the hind pair together, the back curling and stretching.
    legs(P, t, (0.0, 0.08, 0.5, 0.58), 40.0 if not ape else 30.0, 50.0, ape)
    flex = wave(t, 0.25)
    P.add("hips", 9.0 * flex)
    P.add("spine", -10.0 * flex)
    P.add("neck", 6.0 * flex)
    P.add("head", -8.0 * flex)
    tail(P, t, 2.0, -15.0)
    P.lift += 0.05 * max(0.0, wave(t, 0.1)) * (1.6 if ape else 1.0)


def clip_jump(P, t, ape):
    # crouch, push off, stretched out in the air, legs drawn in, landing (0.7 s).
    crouch = key(t, [(0, 0), (0.15, 1), (0.25, 0), (0.6, 0), (0.7, 0.5)])
    stretch = key(t, [(0, 0), (0.15, 0), (0.28, 1), (0.45, 1), (0.6, 0)])
    tuck = key(t, [(0.4, 0), (0.55, 1), (0.65, 0)])
    for s in "LR":
        P.add("thigh." + s, -25 * crouch + 55 * stretch - 40 * tuck)
        P.add("shin." + s, -60 * crouch + 20 * stretch + 50 * tuck * -1)
        P.add("foot." + s, 40 * crouch + 25 * stretch)
        P.add("upperarm." + s, 30 * crouch - 95 * stretch + 30 * tuck)
        P.add("forearm." + s, 20 * crouch - 10 * stretch)
    P.add("hips", 10 * crouch - 12 * stretch)
    P.add("head", -8 * crouch + 18 * stretch)
    P.lift += -0.08 * crouch + 0.04 * stretch
    tail(P, t, 0.5, 20 * stretch)


def clip_attack(P, t, ape, arm="R"):
    # Up on the hind legs, a swipe of one arm from high and wide down across (0.55 s; the blow lands at 0.25).
    up = key(t, [(0, 0), (0.12, 1), (0.42, 1), (0.55, 0)])
    rear(P, up * 0.75, ape)
    raise_ = key(t, [(0, 0), (0.14, 1), (0.26, -0.2), (0.42, -0.2), (0.55, 0)])
    other = "L" if arm == "R" else "R"
    side = -1 if arm == "R" else 1
    P.add("upperarm." + arm, -150 * max(0.0, raise_) + 30 * max(0.0, -raise_) * 2, side * 30 * max(0.0, raise_))
    P.add("forearm." + arm, 40 * max(0.0, raise_))
    P.add("upperarm." + other, -40 * up)
    P.add("forearm." + other, 30 * up)
    P.add("spine", 0, side * -25 * key(t, [(0.1, -0.5), (0.3, 1), (0.5, 0)]))
    P.add("head", -15 * up)


def clip_throw(P, t, ape):
    # Up, the right arm far back, then over the shoulder and forwards; the stone leaves at 0.45 s (0.8 s).
    up = key(t, [(0, 0), (0.15, 1), (0.6, 1), (0.8, 0)])
    rear(P, up * 0.8, ape)
    back = key(t, [(0, 0), (0.3, 1), (0.42, -1), (0.6, -0.4), (0.8, 0)])
    P.add("upperarm.R", -160 * max(0.0, back) - 70 * max(0.0, -back) + 0, -20 * max(0.0, back))
    P.add("forearm.R", 70 * max(0.0, back))
    P.add("spine", 0, 30 * back)
    P.add("upperarm.L", -50 * up)
    P.add("head", -10 * up)


def clip_hit(P, t, ape):
    k = key(t, [(0, 0), (0.06, 1), (0.35, 0)])
    P.add("hips", 6 * k, 0, 8 * k)
    P.add("spine", -14 * k, 10 * k, 6 * k)
    P.add("neck", -10 * k)
    P.add("head", -22 * k, -12 * k)
    for s in "LR":
        P.add("upperarm." + s, -25 * k)


def clip_scream(P, t, ape):
    up = key(t, [(0, 0), (0.25, 1), (1.15, 1), (1.4, 0)])
    rear(P, up, ape)
    P.add("neck", -25 * up)
    P.add("head", -35 * up + 4 * math.sin(t * 40) * up)
    if ape:
        # Beats its chest with both fists in turn.
        for i, s in enumerate("LR"):
            beat = max(0.0, math.sin(t * 14 + i * math.pi)) * key(t, [(0.25, 0), (0.35, 1), (1.05, 1), (1.2, 0)])
            P.add("upperarm." + s, -70 * up - 25 * beat, (20 if s == "L" else -20) * up)
            P.add("forearm." + s, -110 * up + 40 * beat)
    else:
        for i, s in enumerate("LR"):
            P.add("upperarm." + s, -150 * up + 10 * math.sin(t * 18 + i), (-35 if s == "L" else 35) * up)
            P.add("forearm." + s, 30 * up)
    tail(P, t * 3, up, 25 * up)


def clip_death(P, t, ape):
    # Thrown back, then over on its side, the legs go slack (1.1 s, it stays lying).
    k = key(t, [(0, 0), (0.15, 0.3), (0.7, 1)])
    jerk = key(t, [(0, 0), (0.1, 1), (0.3, 0)])
    P.add("hips", -15 * jerk, 0, 85 * k)
    P.add("spine", 10 * k)
    P.add("neck", 15 * k)
    P.add("head", -25 * jerk + 30 * k, 20 * k)
    for s in "LR":
        sgn = 1 if s == "L" else -1
        P.add("upperarm." + s, -40 * k * sgn, 0, 20 * k)
        P.add("thigh." + s, -30 * k * sgn, 0, 15 * k)
        P.add("shin." + s, -30 * k)
    P.lift += -0.22 * k * (2.2 if ape else 1.0) + 0.02 * jerk
    tail(P, t, 1.0 - k, -10 * k)


CLIPS = [
    ("idle", clip_idle, 3.0, True), ("walk", clip_walk, 1.0, True), ("run", clip_run, 0.5, True),
    ("jump", clip_jump, 0.7, False), ("attack", clip_attack, 0.55, False), ("throw", clip_throw, 0.8, False),
    ("hit", clip_hit, 0.35, False), ("scream", clip_scream, 1.4, False), ("death", clip_death, 1.1, False),
]


def bake(arm, name, fn, seconds, loop, ape):
    n = int(round(seconds * FPS))
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    ad = arm.animation_data or arm.animation_data_create()
    ad.action = act
    rest = {b.name: b.matrix_local.to_quaternion() for b in arm.data.bones}
    hips_rest = arm.data.bones["hips"].matrix_local.to_3x3()
    rows = {b.name: [] for b in arm.data.bones}
    lifts = []
    prev = {}
    for f in range(n + 1):
        P = Pose()
        t = (f % n) / float(n) if loop else f / float(FPS)
        fn(P, t if loop else t, ape)
        for b in arm.data.bones:
            pitch, yaw, roll = P.r.get(b.name, (0.0, 0.0, 0.0))
            d = q(Z, yaw) @ q(X, pitch) @ q(Y, roll)
            r = rest[b.name]
            local = r.inverted() @ d @ r
            if b.name in prev and local.dot(prev[b.name]) < 0:
                local.negate()
            prev[b.name] = local
            rows[b.name].append(local[:])
        lifts.append((hips_rest.inverted() @ Vector((0, 0, P.lift)))[:])
    frames = np.arange(n + 1, dtype=np.float64)
    for b, values in rows.items():
        values = np.array(values)
        for i in range(4):
            fc = act.fcurve_ensure_for_datablock(arm, 'pose.bones["%s"].rotation_quaternion' % b, index=i, group_name=b)
            fc.keyframe_points.add(n + 1)
            k = np.empty((n + 1) * 2)
            k[0::2] = frames
            k[1::2] = values[:, i]
            fc.keyframe_points.foreach_set("co", k)
            for kp in fc.keyframe_points:
                kp.interpolation = "LINEAR"
            fc.update()
    lifts = np.array(lifts)
    for i in range(3):
        fc = act.fcurve_ensure_for_datablock(arm, 'pose.bones["hips"].location', index=i, group_name="hips")
        fc.keyframe_points.add(n + 1)
        k = np.empty((n + 1) * 2)
        k[0::2] = frames
        k[1::2] = lifts[:, i]
        fc.keyframe_points.foreach_set("co", k)
        for kp in fc.keyframe_points:
            kp.interpolation = "LINEAR"
        fc.update()
    log("clip %-7s %.2f s" % (name, seconds))
    return act, n


def stash(arm, actions):
    ad = arm.animation_data
    ad.action = None
    for act in actions:
        track = ad.nla_tracks.new()
        track.name = act.name
        strip = track.strips.new(act.name, 0, act)
        strip.name = act.name
        track.mute = True
    for pb in arm.pose.bones:
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)


# ------------------------------------------------------------------------------------------------ review
def review(arm, obj, actions, size, folder, name):
    os.makedirs(folder, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.view_settings.view_transform = "Standard"
    if scene.world is None:
        scene.world = bpy.data.worlds.new("w")
    scene.world.color = (0.16, 0.17, 0.2)
    sh = scene.display.shading
    sh.light = "STUDIO"
    sh.color_type = "VERTEX"
    sh.show_cavity = True
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    W, H = 360, 280
    scene.render.resolution_x, scene.render.resolution_y = W, H
    tmp = os.path.join(folder, "_tmp.png")
    rows = []
    mid = Vector((0, 0, size * 0.45))
    portrait = True

    def shot(pos, target, ortho):
        pos, target = Vector(pos), Vector(target)
        fwd = (target - pos).normalized()
        up = Vector((0, 0, 1))
        right = fwd.cross(up).normalized()
        upv = right.cross(fwd).normalized()
        m = Matrix((right, upv, -fwd)).transposed().to_4x4()
        m.translation = pos
        cam.matrix_world = m
        cam.data.type = "ORTHO" if ortho else "PERSP"
        cam.data.ortho_scale = ortho or 1.0
        cam.data.lens = 40
        cam.data.clip_end = 100
        scene.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(tmp)
        a = np.empty(W * H * 4, dtype=np.float32)
        img.pixels.foreach_get(a)
        bpy.data.images.remove(img)
        return a.reshape(H, W, 4)
    # A big picture of it standing, from the front and a little to the side.
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.rotation_quaternion = (1, 0, 0, 0)
    scene.render.resolution_x, scene.render.resolution_y = 900, 700
    scene.render.filepath = os.path.join(folder, "%s_portrait.png" % name)
    shot_cam = (mid + Vector((size * 0.9, -size * 1.4, size * 0.35)), mid + Vector((0, -size * 0.25, size * 0.1)))
    pos, target = shot_cam
    fwd = (target - pos).normalized()
    right = fwd.cross(Vector((0, 0, 1))).normalized()
    m = Matrix((right, right.cross(fwd).normalized(), -fwd)).transposed().to_4x4()
    m.translation = pos
    cam.matrix_world = m
    cam.data.type = "PERSP"
    cam.data.lens = 50
    bpy.ops.render.render(write_still=True)
    scene.render.resolution_x, scene.render.resolution_y = W, H
    for act, n, loop in actions:
        arm.animation_data.action = act
        if getattr(arm.animation_data, "action_slot", None) is None and len(act.slots):
            arm.animation_data.action_slot = act.slots[0]
        picks = [int(round(k * n / (6.0 if loop else 5.0))) for k in range(6)]
        side, front = [], []
        for f in picks:
            scene.frame_set(f)
            side.append(shot(mid + Vector((size * 3.0, 0, 0)), mid, size * 1.9))
            front.append(shot(mid + Vector((size * 1.3, -size * 1.9, size * 0.7)), mid, None))
        rows.append((act.name, side, front))
    pad = 4
    out = np.zeros((len(rows) * 2 * (H + pad) + pad, 6 * (W + pad) + pad, 4), dtype=np.float32)
    out[..., 3] = 1
    for g, (nm, side, front) in enumerate(rows):
        for r, tiles in enumerate((side, front)):
            for c, tile in enumerate(tiles):
                y = pad + (g * 2 + r) * (H + pad)
                x = pad + c * (W + pad)
                out[out.shape[0] - y - H:out.shape[0] - y, x:x + W] = tile
    img = bpy.data.images.new("sheet", out.shape[1], out.shape[0], alpha=True)
    img.pixels.foreach_set(out.reshape(-1))
    img.filepath_raw = os.path.join(folder, "%s_clips.png" % name)
    img.file_format = "PNG"
    img.save()
    if os.path.exists(tmp):
        os.remove(tmp)
    log("review:", img.filepath_raw)


def main():
    parse()
    name = OPT["look"]
    look = LOOKS[name]
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    nodes = full_nodes(look)
    mc, mrad = face_frame(look, nodes)["muzzle"]
    nodes["muzzle"] = (mc, max(mrad))
    obj = body(look, nodes)
    obj = parts(look, nodes, obj)
    paint(look, nodes, obj)
    log("body: %d vertices, %d faces" % (len(obj.data.vertices), len(obj.data.polygons)))
    arm = rig(look, nodes, obj)
    bpy.context.scene.render.fps = FPS
    ape = name == "ape"
    made = []
    for clip, fn, seconds, loop in CLIPS:
        act, n = bake(arm, clip, fn, seconds, loop, ape)
        made.append((act, n, loop))
    size = max(v.co.z for v in obj.data.vertices)
    if OPT["review"]:
        review(arm, obj, made, size, OPT["review"], name)
    stash(arm, [m[0] for m in made])
    bpy.context.scene.frame_set(0)
    if OPT["out"]:
        out = os.path.abspath(OPT["out"])
        os.makedirs(os.path.dirname(out), exist_ok=True)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        arm.select_set(True)
        bpy.context.view_layer.objects.active = arm
        params = dict(
            filepath=out, export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
            export_texcoords=False, export_normals=True, export_materials="EXPORT",
            export_skins=True, export_def_bones=False, export_all_influences=False, export_influence_nb=4,
            export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True, export_frame_range=False,
            export_anim_slide_to_zero=True, export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=True,
            export_morph=False, export_cameras=False, export_lights=False)
        try:
            bpy.ops.export_scene.gltf(export_vertex_color="ACTIVE", **params)
        except TypeError:
            bpy.ops.export_scene.gltf(export_colors=True, **params)
        log("exported", out, "%.2f MB" % (os.path.getsize(out) / 1e6))
    log("MONKEY_DONE")


if __name__ == "__main__":
    main()
