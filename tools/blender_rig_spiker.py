"""The Spiker ("Stachler"): the infected with the bony spines out of its back.

Takes Henry's Meshy model (base_basic_pbr.glb: 2 million triangles, 2048 px maps, its own humanoid skeleton of
53 bones with weights, no clips), reduces the mesh, writes the maps the game reads (KINDS "maps" in
infected_visual.gd) and authors its own clips on that skeleton by script. One GLB comes out.

  blender --background --factory-startup --python tools/blender_rig_spiker.py -- \
      --src <base_basic_pbr.glb> --out assets/models/spiker.glb --maps assets/models/spiker_ \
      [--work <folder>]    keeps the reduced model there between runs (spiker_base.blend)
      [--review <folder>]  frame strips of every clip (front and side)
      [--only idle,walk]   only these clips (for looking at them; do not export such a run)
      [--tris 32000] [--no-export] [--fresh]

Clips (all on the spot; the game moves the body). Ground speeds at normal playback (SpikerClips in
infected_visual.gd carries the same numbers): walk 1.0 m/s, run 3.6 m/s.
  idle, walk, run         stance and gaits, hunched like something that hunts
  slash, slash_left       a claw torn down across the body (right, left); the blow lands at 0.42 s
  lunge                   both claws driven forward; lands at 0.52 s
  threat                  a step in, claws shoved at the prey and torn back, then a scream (3.6 s, held at the end)
  watch                   (loop) crouched low, the head cocked, watching its prey and waiting
  death_forward           knees give, it falls on its face (the spines stay up)
  death_side              it twists and falls over on its right side

Blender space throughout: X = the body's left, -Y = forward, Z = up (glTF/Godot: +Z forward).
A pose gives each bone a turn in the frame its parent carries it in (as at rest), so "bend forward" is the same
axis for every bone; the legs reach for the ground by two-bone IK, so a planted foot does not slide.
"""
import bpy, sys, os, math, time
import numpy as np
from mathutils import Vector, Quaternion, Euler, Matrix

T0 = time.time()
FPS = 30
OPT = {"src": None, "out": None, "maps": None, "work": None, "review": None, "only": None, "tris": "32000"}
FLAGS = {"no-export": False, "fresh": False}


def log(*a):
    print("[spiker %6.1fs]" % (time.time() - T0), *a)
    sys.stdout.flush()


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    i = 0
    while i < len(argv):
        key = argv[i][2:]
        if key in FLAGS:
            FLAGS[key] = True
            i += 1
        elif key in OPT:
            OPT[key] = argv[i + 1]
            i += 2
        else:
            raise SystemExit("unknown argument " + argv[i])
    if not OPT["src"]:
        raise SystemExit(__doc__)
    for k in ("work", "review"):
        if OPT[k]:
            os.makedirs(OPT[k], exist_ok=True)


# ------------------------------------------------------------------------------------------------ the model
def prepare():
    """The reduced model (cached in --work), with the maps written for the game."""
    base = os.path.join(OPT["work"], "spiker_base.blend") if OPT["work"] else None
    if base and os.path.exists(base) and not FLAGS["fresh"]:
        bpy.ops.wm.open_mainfile(filepath=base)
        log("reusing", base)
    else:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=os.path.abspath(OPT["src"]))
        obj = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
        if OPT["maps"]:
            write_maps(obj)
        obj.data.calc_loop_triangles()
        before = len(obj.data.loop_triangles)
        target = int(OPT["tris"])
        bpy.context.view_layer.objects.active = obj
        dec = obj.modifiers.new("Reduce", "DECIMATE")
        dec.ratio = target / before
        dec.use_collapse_triangulate = True
        bpy.ops.object.modifier_move_to_index(modifier="Reduce", index=0)
        bpy.ops.object.modifier_apply(modifier="Reduce")
        obj.data.calc_loop_triangles()
        log("reduced", before, "->", len(obj.data.loop_triangles), "triangles")
        # Loose specks left by the reduction would only flicker.
        for p in obj.data.polygons:
            p.use_smooth = True
        obj.data.materials.clear()
        obj.name = "spiker"
        obj.data.name = "spiker"
        for img in list(bpy.data.images):
            bpy.data.images.remove(img)
        if base:
            bpy.ops.wm.save_as_mainfile(filepath=base)
    arm = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]
    obj = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
    bpy.context.scene.render.fps = FPS
    return arm, obj


def write_maps(obj):
    """diffuse.jpg 2048, normal.png 1024, roughness.png and metallic.png 512 (glTF packs both in one map)."""
    prefix = os.path.abspath(OPT["maps"])
    os.makedirs(os.path.dirname(prefix), exist_ok=True)
    images = {img.name: img for img in bpy.data.images}

    def find(word):
        for name, img in images.items():
            if word in name.lower():
                return img
        raise SystemExit("no map with '%s' in %s" % (word, list(images)))

    def save(img, channels, size, path, fmt, non_color):
        w, h = img.size
        px = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        px = px.reshape(h, w, 4)
        f = w // size
        px = px.reshape(size, f, size, f, 4).mean(axis=(1, 3)) if f > 1 else px
        out = np.ones((size, size, 4), dtype=np.float32)
        for i, c in enumerate(channels):
            out[..., i] = px[..., c]
        new = bpy.data.images.new(os.path.basename(path), size, size, alpha=False)
        new.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
        new.pixels.foreach_set(out.reshape(-1))
        new.filepath_raw = path
        new.file_format = fmt
        new.save(quality=90)
        bpy.data.images.remove(new)
        log("map", os.path.basename(path), "%d px" % size)

    diffuse = find("diffuse")
    save(diffuse, (0, 1, 2), 2048, prefix + "diffuse.jpg", "JPEG", False)
    normal = find("normal")
    normal.colorspace_settings.name = "Non-Color"
    save(normal, (0, 1, 2), 1024, prefix + "normal.png", "PNG", True)
    packed = find("rough")
    packed.colorspace_settings.name = "Non-Color"
    save(packed, (1, 1, 1), 512, prefix + "roughness.png", "PNG", True)
    save(packed, (2, 2, 2), 512, prefix + "metallic.png", "PNG", True)


# ------------------------------------------------------------------------------------------------ pose maths
def E(x=0.0, y=0.0, z=0.0):
    """A turn in degrees about the body's axes (X left, Y back, Z up): +x bends forward what is above the joint."""
    return Euler((math.radians(x), math.radians(y), math.radians(z)), "XYZ").to_quaternion()


def lerp(a, b, t):
    return a + (b - a) * t


def clamp(x, a=0.0, b=1.0):
    return max(a, min(b, x))


def smooth(t):
    t = clamp(t)
    return t * t * (3.0 - 2.0 * t)


def ramp(t, a, b):
    """0 before a, 1 after b, eased between."""
    return smooth((t - a) / (b - a)) if b > a else (1.0 if t >= b else 0.0)


def bump(t, a, b, c):
    """0 -> 1 between a and b, back to 0 between b and c."""
    return ramp(t, a, b) * (1.0 - ramp(t, b, c))


def keys(t, pts):
    """Smooth curve through [(time, value), ...]; values may be numbers or Vectors."""
    if t <= pts[0][0]:
        return pts[0][1]
    for (t0, v0), (t1, v1) in zip(pts, pts[1:]):
        if t <= t1:
            s = smooth((t - t0) / (t1 - t0))
            return v0 + (v1 - v0) * s
    return pts[-1][1]


SIDES = {"L": "Left", "R": "Right"}
FINGERS = ["Index", "Middle", "Ring", "Pinky"]


class Rig:
    def __init__(self, arm):
        self.arm = arm
        self.bones = arm.data.bones
        self.rest = {b.name: b.matrix_local.to_quaternion() for b in self.bones}
        self.head = {b.name: b.head_local.copy() for b in self.bones}
        self.order = []
        todo = [b for b in self.bones if b.parent is None]
        while todo:
            b = todo.pop(0)
            self.order.append(b.name)
            todo += list(b.children)
        self.parent = {b.name: (b.parent.name if b.parent else None) for b in self.bones}
        self.leg = {}
        for s, side in SIDES.items():
            up, low, foot = side + "UpLeg", side + "Leg", side + "Foot"
            self.leg[s] = {
                "up": up, "low": low, "foot": foot, "toe": side + "ToeBase",
                "l1": (self.head[low] - self.head[up]).length, "l2": (self.head[foot] - self.head[low]).length,
                "d1": (self.head[low] - self.head[up]).normalized(), "d2": (self.head[foot] - self.head[low]).normalized(),
            }
        self.ankle_z = (self.head["LeftFoot"].z + self.head["RightFoot"].z) * 0.5

    def solve(self, pose):
        """pose: {"turn": {bone: Quaternion}, "hips": Vector offset, "feet": {"L": (ankle Vector, foot Quaternion)}}.
        Returns {bone: local quaternion} and the hips' location for the pose channels."""
        turn = dict(pose.get("turn", {}))
        hips_off = pose.get("hips", Vector())
        G = {}
        for name in self.order:
            p = self.parent[name]
            G[name] = (G[p] if p else Quaternion()) @ turn.get(name, Quaternion())
            if name.endswith("UpLeg") and "feet" in pose:
                s = "L" if name.startswith("Left") else "R"
                if s in pose["feet"]:
                    self._leg(s, pose, turn, G, hips_off)
        local = {}
        for name in self.order:
            d = turn.get(name, Quaternion())
            r = self.rest[name]
            local[name] = r.inverted() @ d @ r
        loc = self.rest["Hips"].inverted() @ hips_off
        return local, loc

    def _leg(self, s, pose, turn, G, hips_off):
        L = self.leg[s]
        ankle, foot_q = pose["feet"][s]
        knee_dir = pose.get("knees", {}).get(s, Vector((0, -1, 0)))
        gh = G["Hips"]
        hips_at = self.head["Hips"] + hips_off
        hip = hips_at + gh @ (self.head[L["up"]] - self.head["Hips"])
        reach = ankle - hip
        d = clamp(reach.length, 0.05, L["l1"] + L["l2"] - 0.002)
        u = reach.normalized()
        a = (L["l1"] ** 2 - L["l2"] ** 2 + d * d) / (2 * d)
        h = math.sqrt(max(0.0, L["l1"] ** 2 - a * a))
        v = knee_dir - u * knee_dir.dot(u)
        v = v.normalized() if v.length > 1e-5 else Vector((0, -1, 0))
        knee = hip + u * a + v * h
        foot_at = hip + u * d
        r1 = (gh @ L["d1"]).rotation_difference((knee - hip).normalized())
        g_up = r1 @ gh
        turn[L["up"]] = gh.inverted() @ g_up
        r2 = (g_up @ L["d2"]).rotation_difference((foot_at - knee).normalized())
        g_low = r2 @ g_up
        turn[L["low"]] = g_up.inverted() @ g_low
        turn[L["foot"]] = g_low.inverted() @ foot_q
        G[L["up"]], G[L["low"]] = g_up, g_low


# ------------------------------------------------------------------------------------------------ building poses
class P:
    """A pose under construction."""

    def __init__(self):
        self.turn = {}
        self.hips = Vector()
        self.feet = {}
        self.knees = {}

    def add(self, bone, q):
        self.turn[bone] = q @ self.turn.get(bone, Quaternion())
        return self

    def spine(self, x=0.0, y=0.0, z=0.0, shares=(0.3, 0.35, 0.35)):
        """Bend the back over its three joints."""
        for bone, s in zip(("Spine", "Spine1", "Spine2"), shares):
            self.add(bone, E(x * s, y * s, z * s))
        return self

    def arm(self, s, clav=(0, 0, 0), upper=(0, 0, 0), fore=(0, 0, 0), hand=(0, 0, 0)):
        """Turns for one arm; for the right side y and z are mirrored, so the same numbers do the same thing on
        both sides: upper (x: -forward/+back, y: -raise sideways/+lower to the body, z: twist)."""
        m = 1.0 if s == "L" else -1.0
        side = SIDES[s]
        for bone, (x, y, z) in ((side + "Shoulder", clav), (side + "Arm", upper), (side + "ForeArm", fore), (side + "Hand", hand)):
            self.add(bone, E(x, y * m, z * m))
        return self

    def claw(self, s, curl=0.5, spread=0.0, thumb=0.3):
        """Fingers: curl 0 straight .. 1 a fist; spread opens them like a claw."""
        side = SIDES[s]
        m = 1.0 if s == "L" else -1.0
        for k, f in enumerate(FINGERS):
            fan = (k - 1.5) * spread * 9.0
            for j in (1, 2, 3):
                bend = curl * (38.0 if j == 1 else 52.0)
                # The fingers hang down and forward from the hand: curling turns them towards the palm (inwards).
                self.add("%sHand%s%d" % (side, f, j), E(-bend * 0.35, bend * m * 0.9, (fan * m) if j == 1 else 0.0))
        for j in (1, 2, 3):
            self.add("%sHandThumb%d" % (side, j), E(-thumb * 25.0, thumb * 20.0 * m, 0))
        return self

    def foot(self, s, at, pitch=0.0, yaw=0.0):
        """Ankle (foot bone head) at `at` in body space; pitch +: toes down."""
        self.feet[s] = (Vector(at), E(pitch, 0, yaw))
        return self

    def build(self):
        return {"turn": self.turn, "hips": self.hips, "feet": self.feet, "knees": self.knees}


REST_X = {"L": 0.23, "R": -0.23}
ANKLE = 0.095
# Where the ankle sits over the sole: the foot bone's head is 0.14 m behind the toes' joint.
FOOT_Y = -0.09


def stance(p, wide=0.2, back=0.0, bend_l=0.0, bend_r=0.0):
    """Both feet flat on the ground a little apart."""
    for s in ("L", "R"):
        x = wide if s == "L" else -wide
        y = FOOT_Y + (back if s == "R" else -back)
        p.foot(s, (x, y, ANKLE), 0.0, 6.0 if s == "L" else -6.0)
        p.knees[s] = Vector((0.15 * (1 if s == "L" else -1), -1, 0))
    return p


def hunch(p, amount=1.0):
    """How the Spiker stands: shoulders forward, head pushed out, the arms hanging heavy and loose."""
    p.spine(18 * amount, 0, 0)
    p.add("Neck", E(-8 * amount, 0, 0)).add("Head", E(-12 * amount, 0, 0))
    for s in ("L", "R"):
        p.arm(s, clav=(-4 * amount, 4, 0), upper=(-6 * amount, 30, 4), fore=(-16 * amount, 0, 0), hand=(0, 0, 0))
        p.claw(s, 0.3, 0.2)
    return p


def gait_foot(u, touchdown, duty, stride, lift, x, toe_off=25.0):
    """One foot of an in-place gait: stance pushes it back under the body, swing carries it forward and up.
    u is the cycle position 0..1. Returns (ankle position, pitch)."""
    t = (u - touchdown) % 1.0
    if t < duty:
        s = t / duty
        y = lerp(-stride * 0.5, stride * 0.5, s)
        heel = smooth((s - 0.7) / 0.3)
        z = ANKLE + 0.07 * heel * toe_off / 30.0
        pitch = heel * toe_off * 0.8
    else:
        s = (t - duty) / (1.0 - duty)
        y = lerp(stride * 0.5, -stride * 0.5, smooth(s))
        z = ANKLE + lift * math.sin(math.pi * s) ** 0.8
        pitch = lerp(toe_off * 0.8, -12.0, smooth(s * 1.6))
    return Vector((x, FOOT_Y + y, z)), pitch


# ------------------------------------------------------------------------------------------------ the clips
# name, length in seconds, loop, function(t in seconds) -> P
def clip_idle(t):
    L = 3.0
    w = 2 * math.pi * t / L
    p = stance(P(), 0.21, 0.06)
    p.hips = Vector((0.02 * math.sin(w), 0, -0.05 + 0.01 * math.sin(2 * w)))
    hunch(p, 1.0)
    p.spine(2.5 * math.sin(2 * w), 0, 3 * math.sin(w))
    p.add("Head", E(3 * math.sin(w + 1), 0, 9 * math.sin(w * 0.5 + 0.3)))
    for s, ph in (("L", 0.0), ("R", 1.7)):
        p.arm(s, upper=(4 * math.sin(w + ph), 0, 0), fore=(-5 * math.sin(w + ph + 0.6), 0, 0))
        p.claw(s, 0.1 * math.sin(2 * w + ph), 0)
    return p


WALK = {"len": 1.4, "duty": 0.64, "stride": 0.0}
WALK["stride"] = 1.0 * WALK["duty"] * WALK["len"]
RUN = {"len": 0.66, "duty": 0.38, "stride": 0.0}
RUN["stride"] = 3.6 * RUN["duty"] * RUN["len"]


def clip_walk(t):
    """A zombie's walk: the upper body hangs forward, the arms dangle and swing loosely behind the legs, the
    weight drops heavily onto each foot."""
    u = t / WALK["len"]
    w = 2 * math.pi * u
    p = P()
    for s, td in (("L", 0.0), ("R", 0.5)):
        at, pitch = gait_foot(u, td, WALK["duty"], WALK["stride"], 0.09, 0.17 if s == "L" else -0.17, 18.0)
        p.foot(s, at, pitch, 7.0 if s == "L" else -7.0)
        p.knees[s] = Vector((0.12 if s == "L" else -0.12, -1, 0))
    # the body drops onto the foot it steps on, and leans over it
    drop = abs(math.cos(w))
    p.hips = Vector((0.045 * math.sin(w), -0.02, -0.06 - 0.03 * (1.0 - drop)))
    p.add("Hips", E(4, -5 * math.sin(w), 8 * math.sin(w)))
    p.spine(22 + 3 * (1.0 - drop), 5 * math.sin(w), -9 * math.sin(w))
    p.add("Neck", E(-10, 0, 0)).add("Head", E(-12 + 5 * (1.0 - drop), 4 * math.sin(w), 6 * math.sin(w + 0.4)))
    for s, ph in (("L", 0.0), ("R", math.pi)):
        swing = math.sin(w + ph - 0.5)          # a little behind the legs: they are carried, not swung
        lag = math.sin(w + ph - 1.3)
        p.arm(s, clav=(-4, 6, 0), upper=(-4 + 14 * swing, 32, 4), fore=(-14 - 8 * lag, 0, 0), hand=(6 * lag, 0, 0))
        p.claw(s, 0.25, 0.15)
    return p


def clip_run(t):
    """Running hunched: the body thrown forward, the arms pumping low beside the hips, the head pushed out."""
    u = t / RUN["len"]
    w = 2 * math.pi * u
    p = P()
    for s, td in (("L", 0.0), ("R", 0.5)):
        at, pitch = gait_foot(u, td, RUN["duty"], RUN["stride"], 0.24, 0.15 if s == "L" else -0.15, 35.0)
        p.foot(s, at, pitch, 3.0 if s == "L" else -3.0)
        p.knees[s] = Vector((0.05 if s == "L" else -0.05, -1, 0))
    p.hips = Vector((0.02 * math.sin(w), -0.06, -0.11 + 0.05 * math.cos(2 * w - 0.6)))
    p.add("Hips", E(12, 0, 9 * math.sin(w)))
    p.spine(24, 4 * math.sin(w), -14 * math.sin(w))
    p.add("Neck", E(-16, 0, 0)).add("Head", E(-18 + 4 * math.cos(2 * w), 0, 5 * math.sin(w)))
    for s, ph in (("L", 0.0), ("R", math.pi)):
        swing = math.sin(w + ph - 0.3)
        p.arm(s, clav=(-4, 6, 0), upper=(-12 + 34 * swing, 26, 6), fore=(-30 - 14 * swing, 0, 0), hand=(8 * swing, 0, 0))
        p.claw(s, 0.4, 0.3)
    return p


def clip_slash(t, s="R"):
    """A step in and a claw swung round from the shoulder, forward and down across the body."""
    o = "L" if s == "R" else "R"
    m = 1.0 if s == "R" else -1.0   # +: the right arm strikes, the body turns to its left
    wind = bump(t, 0.0, 0.3, 0.42)
    hit = ramp(t, 0.32, 0.45) * (1.0 - ramp(t, 0.65, 1.1))
    step = ramp(t, 0.1, 0.4) * (1.0 - ramp(t, 0.75, 1.15))
    # the other foot steps forward into the blow
    p = stance(P(), 0.2, (0.06 + 0.24 * step) * m)
    p.hips = Vector((0.0, 0.03 * wind - 0.12 * hit, -0.07 - 0.06 * step))
    p.add("Hips", E(6 * hit, 0, (-10 * wind + 12 * hit) * m))
    hunch(p, 1.0)
    p.spine(-6 * wind + 22 * hit, 0, (-26 * wind + 32 * hit) * m)
    p.add("Head", E(-10 * hit, 0, (12 * wind - 14 * hit) * m))
    # the striking arm: drawn back at shoulder height, then swung forward and down across
    p.arm(s, clav=(-10 * hit, -12 * wind, 0),
          upper=(40 * wind - 75 * hit, -45 * wind - 15 * hit, 10 * wind),
          fore=(-45 * wind - 20 * hit, 0, 0), hand=(15 * wind - 20 * hit, 0, 0))
    p.add(SIDES[s] + "Arm", E(0, 0, 40 * hit * m))
    p.claw(s, 0.1 * wind + 0.7 * hit, 1.0 * wind + 0.2 * hit)
    # the other arm swings back for balance
    p.arm(o, upper=(20 * wind + 30 * hit, -10 * hit, 0), fore=(-15 - 15 * hit, 0, 0))
    return p


def clip_slash_left(t):
    return clip_slash(t, "L")


def clip_lunge(t):
    """It sinks back and pulls both claws back low, then throws itself forward with a step and grabs."""
    load = bump(t, 0.0, 0.32, 0.46)
    hit = ramp(t, 0.38, 0.54) * (1.0 - ramp(t, 0.8, 1.25))
    p = stance(P(), 0.21, 0.04 + 0.3 * hit)
    p.hips = Vector((0, 0.06 * load - 0.2 * hit, -0.07 - 0.07 * load - 0.08 * hit))
    p.add("Hips", E(6 * load + 10 * hit, 0, 0))
    p.spine(14 * load + 26 * hit, 0, 0)
    p.add("Neck", E(-8 * load - 18 * hit, 0, 0)).add("Head", E(-10 * load - 14 * hit, 0, 0))
    for s in ("L", "R"):
        p.arm(s, clav=(-10 * hit, -10 * hit, 0), upper=(-4 + 35 * load - 80 * hit, 30 - 10 * load - 35 * hit, 4),
              fore=(-16 - 30 * load - 15 * hit, 0, 0), hand=(10 * load - 10 * hit, 0, 0))
        p.claw(s, 0.3 + 0.2 * load + 0.4 * hit, 0.2 + 0.9 * hit)
    return p


THREAT_LEN = 3.6


def clip_threat(t):
    """The display, as Henry described it: a step forward into a crouch, the upper body thrown forward, both claws
    shoved out at its prey, then torn back behind the shoulders - and it screams, the head thrust out, the chest
    and the spines shaking. Then it settles, still crouched over its front leg."""
    step = ramp(t, 0.0, 0.45)
    shove = bump(t, 0.4, 0.85, 1.25)
    tear = ramp(t, 1.05, 1.5) * (1.0 - ramp(t, 2.85, 3.4))
    scream = ramp(t, 1.45, 1.7) * (1.0 - ramp(t, 2.75, 3.25))
    rattle = scream * math.sin(t * 2 * math.pi * 12.0)
    breathe = math.sin(t * 2 * math.pi / 1.8)
    p = stance(P(), 0.22, 0.04 + 0.26 * step)
    p.knees = {"L": Vector((0.25, -1, 0)), "R": Vector((-0.2, -1, 0))}
    p.hips = Vector((0.0, -0.06 * step - 0.06 * shove + 0.03 * scream, -0.05 - 0.13 * step + 0.04 * scream))
    p.add("Hips", E(8 * step + 6 * shove, 0, 0))
    p.spine(20 * step + 14 * shove - 26 * scream + 1.5 * breathe + 2.0 * rattle, 1.5 * rattle, 0)
    p.add("Neck", E(-12 * step - 6 * shove + 22 * scream, 0, 0))
    p.add("Head", E(-10 * step - 10 * shove - 30 * scream + 3 * rattle, 0, 3 * rattle))
    for s in ("L", "R"):
        p.arm(s, clav=(-14 * shove + 14 * tear, -10 * shove - 6 * tear - 3 * rattle, 0),
              upper=(-6 * (1 - shove) - 78 * shove + 62 * tear, 30 - 40 * shove - 12 * tear, 4 + 8 * tear),
              fore=(-16 - 14 * shove - 30 * tear, 0, 0), hand=(-10 * shove + 25 * tear, 0, 0))
        p.claw(s, 0.3 - 0.25 * shove + 0.35 * tear, 0.2 + 0.8 * shove + 0.6 * tear)
    return p


def clip_watch(t):
    """Crouched low, the head cocked one way then the other, one claw twitching."""
    L = 4.4
    w = 2 * math.pi * t / L
    p = stance(P(), 0.27, 0.22)
    p.hips = Vector((0.04 * math.sin(w), 0.03, -0.3 + 0.015 * math.sin(2 * w)))
    p.add("Hips", E(14, 0, 5 * math.sin(w)))
    p.knees = {"L": Vector((0.35, -1, 0)), "R": Vector((-0.35, -1, 0))}
    p.spine(24, 0, 4 * math.sin(w))
    p.add("Neck", E(-18, 0, 0))
    tilt = keys(t % L, [(0.0, 0.0), (0.6, 24.0), (1.8, 24.0), (2.3, -18.0), (3.6, -18.0), (4.4, 0.0)])
    look = keys(t % L, [(0.0, 0.0), (0.7, 14.0), (1.9, 10.0), (2.4, -12.0), (3.7, -8.0), (4.4, 0.0)])
    p.add("Head", E(-22, tilt, look))
    twitch = max(0.0, math.sin(t * 7.0) * math.sin(t * 2.3)) ** 2
    p.arm("L", clav=(-6, 0, 0), upper=(-30, 26, 10), fore=(-40, 0, 0), hand=(10, 0, 0))
    p.claw("L", 0.35 + 0.4 * twitch, 0.6)
    p.arm("R", clav=(-10, 0, 0), upper=(-46, 18, 6), fore=(-30, 0, 0), hand=(-10, 0, 0))
    p.claw("R", 0.55, 0.8)
    return p


def clip_death_forward(t):
    """Knees give, it sags, then it pitches forward onto its face."""
    sag = ramp(t, 0.0, 0.45)
    kneel = ramp(t, 0.15, 0.7)
    fall = ramp(t, 0.6, 1.25)
    bounce = bump(t, 1.2, 1.3, 1.5)
    p = P()
    # feet stay where they stood; the hips drop onto the heels, then the body tips over the knees
    for s in ("L", "R"):
        x = 0.2 if s == "L" else -0.2
        p.foot(s, (x, FOOT_Y + 0.12 * kneel, ANKLE + 0.02 * kneel), -60 * kneel - 20 * fall, 0)
        p.knees[s] = Vector((0.2 if s == "L" else -0.2, -1, 0))
    p.hips = Vector((0.0, 0.05 * kneel - 0.55 * fall, -0.08 * sag - 0.45 * kneel - 0.25 * fall + 0.02 * bounce))
    p.add("Hips", E(10 * sag + 75 * fall, 0, 8 * sag))
    p.spine(25 * sag + 10 * fall - 8 * bounce, 0, 6 * sag)
    p.add("Neck", E(-10 * fall, 0, 0)).add("Head", E(18 * sag - 40 * fall, 0, 30 * fall))
    for s in ("L", "R"):
        p.arm(s, upper=(20 * sag - 60 * fall, 30 * sag - 30 * fall, 0), fore=(-20 * sag - 30 * fall, 0, 0))
        p.claw(s, 0.3 + 0.3 * fall, 0.2)
    return p


def clip_death_side(t):
    """Hit, it twists round to its right and falls over that way, onto its front and right side (the spines stay up)."""
    twist = ramp(t, 0.0, 0.35)
    buckle = ramp(t, 0.2, 0.75)
    fall = ramp(t, 0.55, 1.2)
    p = P()
    # (no IK: lying on its side the legs go with the hips; the ground is found afterwards, see ground())
    p.add("LeftUpLeg", E(-35 * buckle * (1 - fall) + 5 * fall, 0, 0)).add("LeftLeg", E(60 * buckle * (1 - 0.6 * fall), 0, 0)).add("LeftFoot", E(20 * buckle + 50 * fall, 0, 0))
    p.add("RightUpLeg", E(-20 * buckle * (1 - fall) - 10 * fall, 0, 0)).add("RightLeg", E(45 * buckle * (1 - 0.5 * fall), 0, 0)).add("RightFoot", E(15 * buckle + 50 * fall, 0, 0))
    p.hips = Vector((-0.35 * fall, 0.04 * buckle, -0.1 * twist - 0.35 * buckle - 0.37 * fall))
    p.add("Hips", E(10 * buckle + 62 * fall, -42 * fall, -35 * twist))
    p.spine(18 * buckle - 6 * fall, -12 * fall, -20 * twist)
    p.add("Head", E(-10 * twist, -20 * fall, -20 * twist))
    p.arm("L", upper=(-30 * twist - 50 * fall, -35 * fall, 0), fore=(-20 * fall, 0, 0))
    p.arm("R", upper=(20 * twist + 25 * fall, 30 * fall, 0), fore=(-15 * fall, 0, 0))
    p.claw("L", 0.4, 0.3)
    p.claw("R", 0.6, 0.2)
    return p


def ground(arm, obj, rig, act, n):
    """A fall: wherever the body would reach into the floor, the whole of it is lifted (frame by frame, eased)."""
    fcs = [act.fcurve_ensure_for_datablock(arm, 'pose.bones["Hips"].location', index=i) for i in range(3)]
    inv = rig.rest["Hips"].inverted()
    need = []
    for f in range(n):
        show(arm, act, f)
        dg = bpy.context.evaluated_depsgraph_get()
        eo = obj.evaluated_get(dg)
        me = eo.to_mesh()
        co = np.empty(len(me.vertices) * 3, dtype=np.float32)
        me.vertices.foreach_get("co", co)
        eo.to_mesh_clear()
        low = float((co.reshape(-1, 3)[:, 2] + obj.matrix_world.translation.z).min())
        need.append(max(0.0, -low + 0.005))
    # the highest need within three frames either side, then averaged: no jitter, no sinking
    wide = [max(need[max(0, f - 3):f + 4]) for f in range(n)]
    lifts = [sum(wide[max(0, f - 2):f + 3]) / len(wide[max(0, f - 2):f + 3]) for f in range(n)]
    for f, lift in enumerate(lifts):
        d = inv @ Vector((0, 0, lift))
        for i in range(3):
            fcs[i].keyframe_points[f].co.y += d[i]
    lift = lifts[-1]
    for fc in fcs:
        fc.update()
    log("ground", act.name, "lifted %.3f m" % lift)


CLIPS = [
    ("idle", clip_idle, 3.0, True),
    ("walk", clip_walk, WALK["len"], True),
    ("run", clip_run, RUN["len"], True),
    ("slash", clip_slash, 1.2, False),
    ("slash_left", clip_slash_left, 1.2, False),
    ("lunge", clip_lunge, 1.35, False),
    ("threat", clip_threat, THREAT_LEN, False),
    ("watch", clip_watch, 4.4, True),
    ("death_forward", clip_death_forward, 1.8, False),
    ("death_side", clip_death_side, 1.7, False),
]


# ------------------------------------------------------------------------------------------------ baking
def bake(arm, rig, name, fn, length, loop):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    ad = arm.animation_data or arm.animation_data_create()
    ad.action = act
    n = int(round(length * FPS)) + 1
    poses = []
    for f in range(n):
        t = f / FPS
        if loop and f == n - 1:
            t = 0.0
        poses.append(rig.solve(fn(t).build()))
    times = np.arange(n, dtype=np.float64)
    for name_b in rig.order:
        quats = np.zeros((n, 4))
        prev = None
        for f, (local, _) in enumerate(poses):
            q = local[name_b].normalized()
            if prev is not None and q.dot(prev) < 0.0:
                q.negate()
            prev = q
            quats[f] = q[:]
        curves = [('pose.bones["%s"].rotation_quaternion' % name_b, quats, 4)]
        if name_b == "Hips":
            curves.append(('pose.bones["Hips"].location', np.array([loc[:] for _, loc in poses]), 3))
        for path, values, dim in curves:
            for i in range(dim):
                fc = act.fcurve_ensure_for_datablock(arm, path, index=i, group_name=name_b)
                fc.keyframe_points.add(n)
                co = np.empty(n * 2)
                co[0::2] = times
                co[1::2] = values[:, i]
                fc.keyframe_points.foreach_set("co", co)
                for kp in fc.keyframe_points:
                    kp.interpolation = "LINEAR"
                fc.update()
    return act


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
        pb.location = (0, 0, 0)
        pb.rotation_quaternion = (1, 0, 0, 0)


def show(arm, act, frame):
    ad = arm.animation_data
    if ad.action != act:
        ad.action = act
        if getattr(ad, "action_slot", None) is None and len(act.slots):
            ad.action_slot = act.slots[0]
    bpy.context.scene.frame_set(frame)


# ------------------------------------------------------------------------------------------------ review
def review_setup():
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "OBJECT"
    sc.render.resolution_x, sc.render.resolution_y = 300, 400
    sc.render.film_transparent = False
    sc.world = sc.world or bpy.data.worlds.new("w")
    cam = bpy.data.objects.new("review_cam", bpy.data.cameras.new("review_cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 2.3
    floor = bpy.data.objects.new("floor", bpy.data.meshes.new("floor"))
    floor.data.from_pydata([(-3, -3, 0), (3, -3, 0), (3, 3, 0), (-3, 3, 0)], [], [(0, 1, 2, 3)])
    sc.collection.objects.link(floor)
    floor.color = (0.35, 0.4, 0.35, 1)
    return cam


VIEWS = {"front": ((0.6, -6, 1.0), (88, 0, 6)), "side": ((6, -0.4, 1.0), (88, 0, 86))}


def review_clip(cam, arm, act, name, length, loop, out):
    n = int(round(length * FPS))
    picks = [int(round(i * n / 8.0)) for i in range(8)] + ([] if loop else [n])
    rows = []
    for view, (loc, rot) in VIEWS.items():
        cam.location = loc
        cam.rotation_euler = [math.radians(r) for r in rot]
        tiles = []
        for f in picks:
            show(arm, act, f)
            path = os.path.join(out, "_tile.png")
            bpy.context.scene.render.filepath = path
            bpy.ops.render.render(write_still=True)
            img = bpy.data.images.load(path, check_existing=False)
            w, h = img.size
            px = np.empty(w * h * 4, dtype=np.float32)
            img.pixels.foreach_get(px)
            bpy.data.images.remove(img)
            tiles.append(px.reshape(h, w, 4))
        rows.append(np.concatenate(tiles, axis=1))
    sheet = np.concatenate(rows[::-1], axis=0)
    h, w = sheet.shape[:2]
    img = bpy.data.images.new("sheet_" + name, w, h, alpha=False)
    img.pixels.foreach_set(sheet.reshape(-1))
    img.filepath_raw = os.path.join(out, "clip_%s.png" % name)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    log("review", name)


# ------------------------------------------------------------------------------------------------ main
def export(obj, arm, path):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(path), export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
        export_texcoords=True, export_normals=True, export_tangents=False, export_materials="NONE",
        export_skins=True, export_def_bones=False, export_all_influences=False, export_influence_nb=4,
        export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True, export_frame_range=False,
        export_anim_slide_to_zero=True, export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=True,
        export_morph=False, export_cameras=False, export_lights=False,
    )
    log("exported", path, "%.2f MB" % (os.path.getsize(path) / 1e6))


def main():
    parse_args()
    arm, obj = prepare()
    rig = Rig(arm)
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    only = OPT["only"].split(",") if OPT["only"] else None
    cam = review_setup() if OPT["review"] else None
    if cam:
        obj.color = (0.62, 0.55, 0.5, 1)
    actions = []
    for name, fn, length, loop in CLIPS:
        if only and name not in only:
            continue
        act = bake(arm, rig, name, fn, length, loop)
        if name.startswith("death"):
            ground(arm, obj, rig, act, int(round(length * FPS)) + 1)
        actions.append(act)
        if cam:
            review_clip(cam, arm, act, name, length, loop, OPT["review"])
    stash(arm, actions)
    bpy.context.scene.frame_set(0)
    if OPT["out"] and not FLAGS["no-export"] and not only:
        export(obj, arm, OPT["out"])
    log("done:", ", ".join("%s %.2fs" % (a.name, a.frame_range[1] / FPS) for a in actions))


if __name__ == "__main__":
    main()
