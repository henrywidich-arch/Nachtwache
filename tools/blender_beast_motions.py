"""The motions of the zombie bear and of the four-legged bioweapon (BeastVisual), made by hand (2026-12-14): the clips
of Meshy's animal library tipped and crumpled both figures. Here the body is moved and every paw is set where it belongs:
it stands still on the floor while it carries weight, the leg is reckoned from it (two bones and a foot).

  blender --background --factory-startup --python tools/blender_beast_motions.py -- \
      --who bear|beast --file assets/models/<name>.glb --out <name>.glb [--review <folder>]

Replaces all clips in the glb: idle, walk, run, pounce, swipe, roar, death_side. The figures face -Y here.
"""
import bpy, sys, os, math
import numpy as np
from mathutils import Vector, Quaternion, Matrix

args = sys.argv[sys.argv.index("--") + 1:]
OPT = {args[i][2:]: args[i + 1] for i in range(0, len(args), 2)}
WHO = OPT["who"]
FPS = 30
RIG = {
    "bear": {
        "name": "zombie_bear", "root": "root", "bend": ["hips", "spine2"], "neck": ["neck1", "head"], "jaw": "jaw_01", "tail": ["tail4"],
        # clavicle, upper, lower, wrist / hock, ball of the foot
        "legs": {"FL": ["clavicle.L", "frontUpr.L", "frontLwr.L", "frontHorselink.L", "frontToe.L"],
                 "FR": ["clavicle.R", "frontUpr.R", "frontLwr.R", "frontHorselink.R", "frontToe.R"],
                 "HL": [None, "rearLeg.L_01", "rearLwr.L", "rearHorselink.L", "rearToe.L"],
                 "HR": [None, "rearLeg.R_01", "rearLwr.R", "rearHorselink.R", "rearToe.R"]},
        "front": -0.45, "hind": 0.60, "drop": 0.05, "wide": (0.33, 0.33), "lie": 0.34, "weight": 1.0},
    "beast": {
        "name": "bio_beast", "root": "joint_01", "bend": ["joint_12", "joint_11"], "neck": ["joint_27", "joint_26", "joint_25", "joint_24"], "jaw": "joint_51",
        "tail": ["joint_10", "joint_09", "joint_08", "joint_07", "joint_06"],
        "legs": {"FL": ["joint_32", "joint_31", "joint_30", "joint_29", "joint_28"],
                 "FR": ["joint_37", "joint_36", "joint_35", "joint_34", "joint_33"],
                 "HL": [None, "joint_23", "joint_22", "joint_21", "joint_19"],
                 "HR": [None, "joint_18", "joint_17", "joint_16", "joint_14"]},
        "front": -0.50, "hind": 0.24, "drop": 0.05, "wide": (0.28, 0.29), "lie": 0.22, "weight": 0.6},
}[WHO]
RAD = math.pi / 180.0


def ease(t):
    t = min(1.0, max(0.0, t))
    return t * t * (3.0 - 2.0 * t)


def keys(t, points):
    """Through [(second, value)], resting at each."""
    if t <= points[0][0]:
        return points[0][1]
    for (a, u), (b, v) in zip(points, points[1:]):
        if t <= b:
            return u + (v - u) * ease((t - a) / (b - a))
    return points[-1][1]


def rot(pitch=0.0, yaw=0.0, roll=0.0):
    """Degrees. pitch: nose up; yaw: to its left (+X); roll: its left side down."""
    return (Matrix.Rotation(yaw * RAD, 3, "Z") @ Matrix.Rotation(-pitch * RAD, 3, "X") @ Matrix.Rotation(roll * RAD, 3, "Y")).to_quaternion()


class Pose:
    """What a moment of a clip asks for; everything in the figure's own measure and in degrees."""
    def __init__(self):
        self.move = Vector((0, 0, 0)); self.turn = (0.0, 0.0, 0.0)
        self.bend = (0.0, 0.0, 0.0); self.neck = (0.0, 0.0, 0.0); self.jaw = 0.0; self.tail = (0.0, 0.0)
        self.feet = {k: Vector((0, 0, 0)) for k in RIG["legs"]}   # from where each stands at rest
        self.heel = {k: 0.0 for k in RIG["legs"]}                 # the foot rolled over its ball
        self.limp = {k: 0.0 for k in RIG["legs"]}                 # 1: hangs on the body, not on the floor
        self.reach = {k: 0.0 for k in RIG["legs"]}                # the shoulder blade turned forward


class Figure:
    def __init__(self, arm, body):
        self.arm, self.body = arm, body
        self.world = arm.matrix_world.copy()
        self.rest = {b.name: self.world @ b.matrix_local for b in arm.data.bones}
        self.order = sorted(arm.data.bones, key=lambda b: len(b.parent_recursive))
        co = np.empty(len(body.data.vertices) * 3, np.float32)
        body.data.vertices.foreach_get("co", co)
        m = np.array(body.matrix_world)
        co = co.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]
        self.floor = float(np.percentile(co[:, 2], 0.3))
        legs = RIG["legs"]
        self.stand = {}
        for k, chain in legs.items():
            side = 1.0 if k[1] == "L" else -1.0
            ball = self.rest[chain[4]].translation
            self.stand[k] = Vector((side * RIG["wide"][0 if k[0] == "F" else 1], RIG["front"] if k[0] == "F" else RIG["hind"], ball.z))
        self.middle = Vector((0, (self.rest[legs["FL"][1]].translation.y + self.rest[legs["HL"][1]].translation.y) / 2, self.rest[legs["HL"][1]].translation.z))
        self.worst = 0.0

    def solve(self, p):
        root = RIG["root"]
        turns = {}
        for i, b in enumerate(RIG["bend"]):
            turns[b] = rot(*[v / len(RIG["bend"]) for v in p.bend])
        for b in RIG["neck"]:
            turns[b] = rot(*[v / len(RIG["neck"]) for v in p.neck])
        turns[RIG["jaw"]] = rot(-p.jaw)
        for i, b in enumerate(RIG["tail"]):
            turns[b] = rot(-p.tail[0], p.tail[1] * (0.6 + 0.2 * i))
        for k, chain in RIG["legs"].items():
            if chain[0]:
                turns[chain[0]] = rot(0.0, p.reach[k] * (-1.0 if k[1] == "L" else 1.0))
        whole = Matrix.Translation(self.middle + p.move) @ rot(*p.turn).to_matrix().to_4x4() @ Matrix.Translation(-self.middle)
        now = {}

        def lay(only=None):
            for b in self.order:
                if only is not None and b.name not in only:
                    continue
                base = now[b.parent.name] @ self.rest[b.parent.name].inverted() @ self.rest[b.name] if b.parent else whole @ self.rest[b.name]
                if b.name in turns:
                    carried = base.to_quaternion() @ self.rest[b.name].to_quaternion().inverted()
                    d = carried @ turns[b.name] @ carried.inverted()
                    base = Matrix.Translation(base.translation) @ d.to_matrix().to_4x4() @ Matrix.Translation(-base.translation) @ base
                now[b.name] = base
        lay()
        for k, (blade, up, low, hock, ball) in RIG["legs"].items():
            under = [b.name for b in self.arm.data.bones[hock].children_recursive]
            a, knee, h = now[up].translation.copy(), now[low].translation.copy(), now[hock].translation.copy()
            at = self.stand[k] + p.feet[k]
            foot = rot(-p.heel[k])
            goal = at + foot @ (self.rest[hock].translation - self.rest[ball].translation)
            loose = p.limp[k]
            goal = goal.lerp(h, loose)
            l1, l2 = (knee - a).length, (h - knee).length
            way = goal - a
            far = way.length
            most = (l1 + l2) * 0.995
            if far > most:
                self.worst = max(self.worst, far - most)
                way *= most / far
                far = most
            far = max(far, abs(l1 - l2) * 1.05 + 0.001)
            along = way.normalized()
            pole = (knee - a) - (h - a).normalized() * (knee - a).dot((h - a).normalized())
            pole = pole - along * pole.dot(along)
            pole.normalize()
            x = (l1 * l1 - l2 * l2 + far * far) / (2 * far)
            new_knee = a + along * x + pole * math.sqrt(max(0.0, l1 * l1 - x * x))
            new_hock = a + along * far
            for b, old, new in ((up, knee - a, new_knee - a), (low, h - knee, new_hock - new_knee)):
                q = old.rotation_difference(new)
                now[b] = Matrix.LocRotScale(a if b == up else new_knee, q @ now[b].to_quaternion(), None)
            hang = now[hock].to_quaternion()
            stands = foot @ self.rest[hock].to_quaternion()
            if hang.dot(stands) < 0:
                stands.negate()
            now[hock] = Matrix.LocRotScale(new_hock, stands.slerp(hang, loose), None)
            lay(set(under))
        return now

    def bake(self, name, seconds, moment, loop=False):
        n = int(round(seconds * FPS))
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        (self.arm.animation_data or self.arm.animation_data_create()).action = act
        inv = self.world.inverted()
        last = {}
        self.worst = 0.0
        for f in range(n + 1):
            t = f / FPS
            p = moment((t / seconds) % 1.0 if loop else t)
            p.move = p.move + Vector((0, 0, -self.floor))
            for k in p.feet:
                p.feet[k] = p.feet[k] + Vector((0, 0, -self.floor))
            now = self.solve(p)
            for b in self.order:
                m = inv @ now[b.name]
                base = (inv @ now[b.parent.name]) @ b.parent.matrix_local.inverted() @ b.matrix_local if b.parent else b.matrix_local
                local = base.inverted() @ m
                q = local.to_quaternion()
                if b.name in last and q.dot(last[b.name]) < 0:
                    q.negate()
                last[b.name] = q
                pb = self.arm.pose.bones[b.name]
                pb.rotation_quaternion = q
                pb.keyframe_insert("rotation_quaternion", frame=f)
                if b.parent is None:
                    pb.location = local.translation
                    pb.keyframe_insert("location", frame=f)
        print("CLIP %s %.2f s, a leg too short by %.3f at most" % (name, n / FPS, self.worst))
        return act


# ---------------------------------------------------------------- the clips

W = RIG["weight"]
DROP = RIG["drop"]
TAU = math.tau


def step(p, k, phase, duty, length, height, curl):
    """One paw of a gait: on the floor for `duty` of the round, going back with it; then through the air to the front."""
    phase %= 1.0
    if phase < duty:
        u = phase / duty
        p.feet[k].y = length * (u - 0.5)
        p.heel[k] = 26.0 * ease((u - 0.65) / 0.35)
    else:
        u = (phase - duty) / (1.0 - duty)
        p.feet[k].y = length * (0.5 - ease(u))
        p.feet[k].z = height * math.sin(math.pi * u ** 0.85)
        p.heel[k] = 26.0 * (1.0 - ease(u / 0.35)) + curl * math.sin(math.pi * min(1.0, u * 1.15)) - 8.0 * ease((u - 0.7) / 0.3)
    if k[0] == "F":
        p.reach[k] = -p.feet[k].y / max(0.01, length) * 16.0


def idle(t):
    p = Pose()
    s, c = math.sin(TAU * t), math.cos(TAU * t)
    p.move = Vector((0.012 * s, 0, -DROP * 0.7 + 0.008 * math.sin(2 * TAU * t)))
    p.turn = (0.6 * s, 0, 1.0 * s)
    p.bend = (-1.5 + 1.2 * math.sin(2 * TAU * t), 0, 0)
    p.neck = (-6.0 + 3.0 * math.sin(2 * TAU * t + 0.6), 9.0 * s, 3.0 * c)
    p.jaw = 7.0 + 4.0 * math.sin(2 * TAU * t)
    p.tail = (3.0 * c, 9.0 * s)
    return p


WALK_SPEED, WALK_TIME, WALK_DUTY = 0.8, 1.1, 0.64


def walk(t):
    p = Pose()
    length = WALK_SPEED * WALK_TIME * WALK_DUTY
    for k, at in (("HL", 0.0), ("FL", 0.22), ("HR", 0.5), ("FR", 0.72)):
        step(p, k, t - at, WALK_DUTY, length, 0.09, 34.0)
    s, c = math.sin(TAU * t), math.cos(TAU * t)
    p.move = Vector((0.022 * W * s, 0, -DROP - 0.012 + 0.012 * math.cos(2 * TAU * t)))
    p.turn = (1.0 * math.cos(2 * TAU * t), 3.0 * c, 3.2 * W * s)
    p.bend = (-2.0, -6.0 * c, -2.5 * s)
    p.neck = (-9.0 + 3.0 * math.cos(2 * TAU * t + 1.0), 3.5 * c, 0)
    p.jaw = 9.0 + 3.0 * s
    p.tail = (2.0 * c, 10.0 * s)
    return p


RUN_SPEED, RUN_TIME, RUN_DUTY = 4.0, 16 / 30, 0.30


def run(t):
    p = Pose()
    length = RUN_SPEED * RUN_TIME * RUN_DUTY * 0.94
    for k, at in (("HL", 0.0), ("HR", 0.11), ("FR", 0.43), ("FL", 0.55)):
        step(p, k, t - at, RUN_DUTY, length, 0.17 if k[0] == "H" else 0.16, 62.0)
    gather = math.cos(TAU * (t - 0.95))      # 1: the hind paws come forward under the body; -1: stretched out
    p.move = Vector((0.012 * math.sin(TAU * t), 0, -DROP - 0.02 + 0.035 * math.cos(TAU * (t - 0.93))))
    p.turn = (5.5 * math.cos(TAU * (t - 0.2)) + 2.5 * gather, 0, 2.0 * math.sin(TAU * t))
    p.bend = (-7.0 * gather - 1.0, 0, 0)
    # The head stays level while the body rocks under it.
    p.neck = (-4.0 - 0.75 * (p.turn[0] + p.bend[0]), 0, 0)
    p.jaw = 13.0 + 5.0 * math.sin(TAU * t)
    p.tail = (-7.0 + 5.0 * gather, 4.0 * math.sin(TAU * t))
    return p


def swipe(t):
    """It shifts its weight back, lifts the right paw high and to the side, and tears it down across at 0.7 s."""
    p = Pose()
    back = keys(t, [(0, 0), (0.46, 1), (0.70, -1), (0.86, -0.85), (1.27, 0)])
    up = keys(t, [(0, 0), (0.46, 1), (0.56, 1), (0.74, 0), (1.27, 0)])
    p.move = Vector((0.04 * max(0.0, back), 0.07 * back, -DROP - 0.03 * abs(back) + 0.03 * up))
    p.turn = (9.0 * up - 2.0 * max(0.0, -back), -7.0 * back, 4.0 * up)
    p.bend = (9.0 * up - 4.0 * max(0.0, -back), -12.0 * back, 0)
    p.neck = (-4.0 * up - 4.0, 10.0 * back, 4.0 * back)
    p.jaw = keys(t, [(0, 8), (0.4, 24), (0.7, 32), (1.0, 14), (1.27, 8)])
    p.tail = (4.0 * up, 14.0 * back)
    p.feet["FR"] = Vector((keys(t, [(0, 0), (0.46, -0.20), (0.58, -0.16), (0.72, 0.16), (0.86, 0.2), (1.12, 0.0)]),
                           keys(t, [(0, 0), (0.46, -0.12), (0.60, -0.30), (0.74, -0.22), (0.86, -0.1), (1.12, 0.0)]),
                           keys(t, [(0, 0), (0.46, 0.52), (0.58, 0.50), (0.74, 0.07), (0.86, 0.02), (0.98, 0.05), (1.12, 0.0)])))
    p.heel["FR"] = keys(t, [(0, 0), (0.3, 40), (0.5, -38), (0.66, -30), (0.78, 20), (1.0, 8), (1.12, 0)])
    p.reach["FR"] = keys(t, [(0, 0), (0.5, 18), (0.74, 14), (1.12, 0)])
    return p


def pounce(t):
    """Crouched at 0.2 s, off the floor until 0.62 s, stretched out, and down on the forepaws."""
    p = Pose()
    low = keys(t, [(0, 0), (0.2, 1), (0.3, 0.0), (0.6, 0.0), (0.72, 0.75), (1.0, 0)])
    air = keys(t, [(0.2, 0), (0.36, 1), (0.5, 1), (0.64, 0)])
    p.move = Vector((0, 0.07 * low, -DROP - 0.13 * low + 0.16 * air))
    p.turn = (keys(t, [(0, 0), (0.2, -2), (0.34, 12), (0.52, 0), (0.64, -9), (1.0, 0)]), 0, 0)
    p.bend = (keys(t, [(0, 0), (0.2, -9), (0.36, 9), (0.54, 3), (0.7, -7), (1.0, 0)]), 0, 0)
    p.neck = (keys(t, [(0, -5), (0.2, 8), (0.4, 2), (0.64, 8), (1.0, -5)]), 0, 0)
    p.jaw = keys(t, [(0, 8), (0.2, 14), (0.4, 36), (0.62, 32), (1.0, 8)])
    p.tail = (keys(t, [(0, 0), (0.2, 6), (0.4, -10), (0.7, 6), (1.0, 0)]), 0)
    for k, lag in (("FL", 0.0), ("FR", 0.03)):
        p.feet[k] = Vector((0, keys(t - lag, [(0.2, 0), (0.36, -0.3), (0.58, -0.26), (0.66, -0.12), (1.0, 0)]),
                            keys(t - lag, [(0.18, 0), (0.34, 0.34), (0.48, 0.30), (0.62, 0), (1.0, 0)])))
        p.heel[k] = keys(t - lag, [(0.18, 0), (0.28, 35), (0.42, -25), (0.6, -10), (0.7, 0)])
        p.reach[k] = keys(t - lag, [(0.18, 0), (0.36, 20), (0.58, 18), (0.8, 0)])
    for k, lag in (("HL", 0.0), ("HR", 0.03)):
        p.feet[k] = Vector((0, keys(t - lag, [(0.18, 0), (0.28, 0.12), (0.42, 0.26), (0.66, -0.16), (1.0, 0)]),
                            keys(t - lag, [(0.24, 0), (0.42, 0.2), (0.56, 0.16), (0.7, 0), (1.0, 0)])))
        p.heel[k] = keys(t - lag, [(0.14, 0), (0.28, 45), (0.44, 55), (0.62, 10), (0.72, 0)])
    return p


def roar(t):
    """The head goes down and back, then up and out; the whole body shakes with it."""
    p = Pose()
    draw = keys(t, [(0, 0), (0.5, 1), (0.8, 0), (2.6, 0)])
    out = keys(t, [(0.5, 0), (0.85, 1), (1.9, 1), (2.5, 0)])
    shake = out * math.sin(t * 21.0)
    p.move = Vector((0.006 * shake, 0.06 * draw - 0.04 * out, -DROP - 0.05 * draw))
    p.turn = (-2.0 * draw + 7.0 * out, 0, 0.8 * shake)
    p.bend = (-6.0 * draw + 10.0 * out, 1.0 * shake, 0)
    p.neck = (-20.0 * draw + 15.0 * out + 1.0 * shake - 5.0, 3.0 * shake, 2.0 * shake)
    p.jaw = 8.0 + 6.0 * draw + 34.0 * out + 2.0 * shake
    p.tail = (-8.0 * out, 5.0 * shake)
    return p


def death_side(t):
    """The forelegs give way, it sinks, rolls on its side and lies; the legs sag after it."""
    p = Pose()
    sink = keys(t, [(0, 0), (0.45, 1), (2.0, 1)])
    roll = keys(t, [(0.3, 0), (0.95, 84), (1.12, 79), (1.35, 82), (2.0, 82)])
    r = roll / 82.0
    lie = -(FIG.middle.z - FIG.floor) + RIG["lie"]
    p.move = Vector((0.22 * r, 0, -DROP - 0.16 * sink * (1.0 - r) + lie * max(0.0, r) ** 1.4))
    p.turn = (-9.0 * sink * (1.0 - r), 5.0 * r, roll)
    p.bend = (-6.0 * sink, 5.0 * r, 0)
    p.neck = (keys(t, [(0, 0), (0.3, 16), (0.8, -8), (1.15, 4), (1.5, -6), (2.0, -6)]), 0, keys(t, [(0.6, 0), (1.15, 10), (2.0, 8)]))
    p.jaw = keys(t, [(0, 8), (0.3, 34), (1.0, 12), (1.5, 18), (2.0, 18)])
    p.tail = (keys(t, [(0, 0), (0.9, 6), (1.6, 0)]), 0)
    for k in p.limp:
        late = 0.0 if k[1] == "R" else 0.08
        p.limp[k] = keys(t - late, [(0.3, 0), (0.85, 1), (2.0, 1)])
        p.heel[k] = 22.0 * sink
    return p


def review(fig, acts, folder):
    os.makedirs(folder, exist_ok=True)
    sc = bpy.context.scene
    tex = bpy.data.images.load(os.path.abspath(os.path.join("assets/models", RIG["name"] + "_diffuse.jpg")))
    mat = bpy.data.materials.new("look"); mat.use_nodes = True
    node = mat.node_tree.nodes.new("ShaderNodeTexImage"); node.image = tex
    mat.node_tree.links.new(node.outputs[0], mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    mat.node_tree.nodes.active = node
    fig.body.data.materials.clear(); fig.body.data.materials.append(mat)
    for p in fig.body.data.polygons:
        p.material_index = 0
    bpy.ops.mesh.primitive_plane_add(size=8); floor = bpy.context.object
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
    sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.color_type = "TEXTURE"; sc.display.shading.light = "STUDIO"; sc.display.shading.show_shadows = True
    sc.render.resolution_x, sc.render.resolution_y = 480, 320
    sc.render.image_settings.file_format = "JPEG"
    cam.location = Vector((3.0, -1.9, 1.0)); cam.rotation_euler = (Vector((0, 0, 0.5)) - cam.location).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = 46
    for act in acts:
        fig.arm.animation_data.action = act
        fig.arm.animation_data.action_slot = act.slots[0]
        end = act.frame_range[1]
        for i in range(8):
            sc.frame_set(int(round(end * i / (8 if act.name in ("idle", "walk", "run") else 7))))
            sc.render.filepath = os.path.abspath(os.path.join(folder, "%s_%d.jpg" % (act.name, i)))
            bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(floor); bpy.data.objects.remove(cam)
    fig.body.data.materials.clear()


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.fps = FPS
bpy.ops.import_scene.gltf(filepath=os.path.abspath(OPT["file"]))
arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
body = bpy.data.objects[RIG["name"]]
for o in list(bpy.data.objects):
    if o not in (arm, body):
        bpy.data.objects.remove(o)
if arm.animation_data:
    for tr in list(arm.animation_data.nla_tracks):
        arm.animation_data.nla_tracks.remove(tr)
    arm.animation_data.action = None
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
for pb in arm.pose.bones:
    pb.rotation_mode = "QUATERNION"
    pb.custom_shape = None
    pb.matrix_basis = Matrix()
bpy.context.view_layer.update()
FIG = Figure(arm, body)
print("FLOOR %.3f MIDDLE %s" % (FIG.floor, tuple(round(v, 2) for v in FIG.middle)))
acts = [FIG.bake("idle", 4.0, idle, True), FIG.bake("walk", 1.1, walk, True), FIG.bake("run", RUN_TIME, run, True), FIG.bake("pounce", 1.0, pounce),
        FIG.bake("swipe", 1.3, swipe), FIG.bake("roar", 2.6, roar), FIG.bake("death_side", 1.9, death_side)]
if "review" in OPT:
    review(FIG, acts, OPT["review"])
arm.animation_data.action = None
for act in acts:
    tr = arm.animation_data.nla_tracks.new()
    tr.name = act.name
    tr.strips.new(act.name, 0, act).name = act.name
    tr.mute = True
for pb in arm.pose.bones:
    pb.matrix_basis = Matrix()
bpy.context.scene.frame_set(0)
bpy.ops.object.select_all(action="DESELECT")
body.select_set(True)
arm.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(filepath=os.path.abspath(OPT["out"]), export_format="GLB", use_selection=True, export_materials="NONE",
                          export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True, export_frame_range=False,
                          export_influence_nb=4, export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=True)
print("DONE", OPT["out"])
