"""New motions for both looks of the Spiker ("Stachler"), 2026-12-13 (Henry: better animations for the two).

Takes the figure out of the file the game already has and puts recorded motions on it instead of the scripted ones:
Mixamo's recordings of a mutant and of zombies, and the Meshy motions of the second look. Then it works on them:
blows are timed so that the claw lands when the game deals the damage, with a slow wind-up and a fast strike; feet on
the ground stay where they are (or go back at one even speed in a gait, which is printed: SPIKER_CLIPS "speed" in
scripts/infected_visual.gd); claws spread before a blow and close in it; the scream shakes the whole body.

  blender --background --factory-startup --python tools/blender_spiker_motions.py -- --look spiker|spiker2 \
      --src <old .glb with figure and clips> --mixamo <Nachtwache-Mixamo> --motions <stachler2/motions> \
      --out <new .glb> [--review <folder>]
"""
import bpy, sys, os, re, math
import numpy as np
from mathutils import Vector, Quaternion, Matrix

FPS = 30
ARGS = sys.argv[sys.argv.index("--") + 1:]
OPT = {ARGS[i][2:]: ARGS[i + 1] for i in range(0, len(ARGS), 2)}
LIMBS = {"LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "RightArm": "RightForeArm", "RightForeArm": "RightHand",
         "LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "RightUpLeg": "RightLeg", "RightLeg": "RightFoot",
         "LeftFoot": "LeftToeBase", "RightFoot": "RightToeBase"}
FINGERS = ["Index", "Middle", "Ring", "Pinky"]
MIX, MOT, OWN = "mixamo", "motions", "own"
# from: where the recording lies. times: (frame in it, second in the clip). strike: when the claw lands. mirror: left
# and right swapped. way: how much of its travel over the ground is kept (the game moves the body). home: ends in the
# first pose of idle. reach: metres the hips are thrown further ahead in the blow. rate: plays a gait faster.
LOOKS = {
    "spiker": {
        "idle": {"from": (MIX, "Zombie Idle"), "stance": (MIX, "phase3/Mutant Swiping"), "loop": True},
        "walk": {"from": (MIX, "phase3/Mutant Walking"), "gait": True, "loop": True},
        "run": {"from": (MIX, "phase3/Mutant Run"), "gait": True, "loop": True},
        "slash": {"from": (MIX, "phase3/Mutant Punch"), "times": [(0, 0.0), (4.6, 0.25), (8.4, 0.42), (12, 0.56), (20, 0.86), (33, 1.3)],
                  "strike": 0.42, "claws": "R", "reach": 0.16, "home": True},
        "slash_left": {"from": (MIX, "phase3/Mutant Swiping"), "times": [(12, 0.0), (27, 0.2), (38.6, 0.42), (45, 0.62), (54, 0.88), (72, 1.4)],
                       "strike": 0.42, "claws": "L", "way": 0.5, "home": True},
        "lunge": {"from": (MIX, "Zombie Attack (1)"), "times": [(5, 0.0), (13, 0.13), (27, 0.31), (34, 0.39), (43.6, 0.52), (50, 0.67), (62, 0.95), (90, 1.45)],
                  "strike": 0.52, "claws": "LR", "reach": 0.26, "home": True},
        "threat": {"from": (MOT, "threat"), "mirror": True, "times": [(0, 0.0), (15, 0.5), (57, 0.9), (84, 1.8), (105, 3.2), (119, 3.7)], "scream": (1.4, 2.95), "home": True},
        "watch": {"from": (MOT, "watch"), "mirror": True, "loop": True, "cut": 60},
        "death_forward": {"from": (MIX, "phase6/Standing Death Forward 01"), "times": [(4, 0.0), (38, 0.75), (58, 1.2), (70, 1.55), (95, 2.3)], "fall": True},
        "death_side": {"from": (MIX, "phase6/Falling Forward Death"), "times": [(0, 0.0), (28, 0.95), (77, 2.4)], "fall": True},
    },
    "spiker2": {
        "idle": {"from": (MOT, "idle"), "loop": True, "cut": 60, "chin": 13},
        "walk": {"from": (MOT, "walk"), "gait": True, "loop": True, "cut": 24, "rate": 1.45, "chin": 6},
        "run": {"from": (OWN, "run"), "gait": True, "loop": True},
        "slash": {"from": (MIX, "Zombie Attack"), "times": [(4, 0.0), (20, 0.24), (30.6, 0.42), (36, 0.56), (46, 0.86), (56, 1.3)],
                  "strike": 0.42, "claws": "R", "reach": 0.2, "home": True},
        "slash_left": {"from": (MIX, "phase3/Mutant Punch"), "mirror": True, "times": [(0, 0.0), (4.6, 0.25), (8.4, 0.42), (12, 0.56), (20, 0.86), (33, 1.3)],
                       "strike": 0.42, "claws": "L", "reach": 0.16, "home": True},
        "lunge": {"from": (MIX, "phase3/Mutant Swiping"), "mirror": True, "times": [(10, 0.0), (27, 0.28), (38.6, 0.52), (45, 0.72), (54, 0.98), (72, 1.5)],
                  "strike": 0.52, "claws": "R", "way": 0.55, "home": True},
        "threat": {"from": (MOT, "threat"), "times": [(0, 0.0), (15, 0.5), (57, 0.9), (84, 1.8), (105, 3.2), (119, 3.7)], "scream": (1.4, 2.95)},
        "watch": {"from": (MOT, "watch"), "loop": True, "cut": 60},
        "death_forward": {"from": (MOT, "death_forward"), "times": [(0, 0.0), (12, 0.25), (33, 0.55), (87, 2.35)], "fall": True},
        "death_side": {"from": (MOT, "death_side"), "times": [(0, 0.0), (24, 0.5), (78, 2.3)], "fall": True},
        "flinch": {"from": (MOT, "flinch"), "times": [(0, 0.0), (24, 0.6), (45, 1.0)], "home": True},
    },
}


def log(*a):
    print("[spikers]", *a, flush=True)


def plain(name):
    return re.sub(r"^mixamorig\d*[:_]?", "", name.split(":")[-1])


def soft(x):
    x = min(1.0, max(0.0, x))
    return x * x * (3 - 2 * x)


def load(path):
    had, acts = set(bpy.data.objects), set(bpy.data.actions)
    bpy.context.scene.render.fps = FPS
    if path.lower().endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=path)
    else:
        bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in had]
    arm = [o for o in new if o.type == "ARMATURE"][0]
    body = [o for o in new if o.type == "MESH" and o.find_armature() == arm][:1]
    for o in new:
        if o != arm and o not in body:
            bpy.data.objects.remove(o)
    return arm, body[0] if body else None, [a for a in bpy.data.actions if a not in acts]


def rest_of(arm):
    return {plain(b.name): (arm.matrix_world @ b.matrix_local) for b in arm.data.bones}


def use(arm, act):
    ad = arm.animation_data or arm.animation_data_create()
    for tr in ad.nla_tracks:
        tr.mute = True
    ad.action = act
    ad.action_slot = act.slots[0]


class Figure:
    """The skeleton in the world: how it rests, and where its joints are in a pose."""

    def __init__(self, arm):
        self.rest = rest_of(arm)
        bones = sorted(arm.data.bones, key=lambda b: len(b.parent_recursive))
        self.order = [plain(b.name) for b in bones]
        self.parent = {plain(b.name): (plain(b.parent.name) if b.parent else None) for b in bones}
        self.turn = {b: self.rest[b].to_quaternion() for b in self.order}
        self.at = {b: self.rest[b].translation.copy() for b in self.order}
        self.off = {b: self.turn[p].inverted() @ (self.at[b] - self.at[p]) for b, p in self.parent.items() if p}
        self.local = {b: self.turn[p].inverted() @ self.turn[b] for b, p in self.parent.items() if p}

    def fill(self, turns):
        out = {}
        for b in self.order:
            out[b] = turns[b].copy() if b in turns else (out[self.parent[b]] @ self.local[b] if self.parent[b] else self.turn[b].copy())
        return out

    def joints(self, turns, hips):
        p = {}
        for b in self.order:
            up = self.parent[b]
            p[b] = p[up] + turns[up] @ self.off[b] if up else hips.copy()
        return p

    def leg_to(self, turns, hips, side, ankle):
        """Bends one leg so that its ankle is at `ankle`; knee plane and foot stay as they are."""
        p = self.joints(turns, hips)
        up, low, foot = side + "UpLeg", side + "Leg", side + "Foot"
        a, b, c = p[up], p[low], p[foot]
        l1, l2 = (b - a).length, (c - b).length
        reach = ankle - a
        d = min(max(reach.length, abs(l1 - l2) + 0.01), (l1 + l2) * 0.998)
        u = reach.normalized()
        knee = (b - a) - u * (b - a).dot(u)
        knee = knee.normalized() if knee.length > 0.004 else (turns["Hips"] @ self.turn["Hips"].inverted() @ Vector((0, -1, 0)))
        along = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
        high = math.sqrt(max(0.0, l1 * l1 - along * along))
        b2 = a + u * along + knee * high
        c2 = a + u * d
        turns[up] = (b - a).rotation_difference(b2 - a) @ turns[up]
        turns[low] = (c - b).rotation_difference(c2 - b2) @ turns[low]


def sample(arm, act):
    use(arm, act)
    out = []
    first, last = act.frame_range
    for f in range(int(round(last - first)) + 1):
        bpy.context.scene.frame_set(int(first) + f)
        turns = {plain(pb.name): (arm.matrix_world @ pb.matrix).to_quaternion() for pb in arm.pose.bones}
        hips = [pb for pb in arm.pose.bones if plain(pb.name) == "Hips"][0]
        out.append((turns, arm.matrix_world @ hips.head))
    arm.animation_data.action = None
    return out


def carry(frames, src, dst):
    """The poses of one skeleton on another with the same bone names (as in blender_make_spiker2.py)."""
    fix = {}
    for b in dst:
        if b not in src:
            continue
        fix[b] = Quaternion()
        if b in LIMBS and LIMBS[b] in src:
            fix[b] = (dst[LIMBS[b]].translation - dst[b].translation).rotation_difference(src[LIMBS[b]].translation - src[b].translation)
    for side in ("Left", "Right"):
        fix[side + "Hand"] = fix[side + "ForeArm"]

    def leg(r):
        return (r["LeftUpLeg"].translation - r["LeftLeg"].translation).length + (r["LeftLeg"].translation - r["LeftFoot"].translation).length

    k = leg(dst) / leg(src)
    s0, d0 = src["Hips"].translation, dst["Hips"].translation
    body = [b for b in fix if not re.search(r"Hand.+", b)]   # (fingers are posed by claws())
    return [({b: turns[b] @ src[b].to_quaternion().inverted() @ fix[b] @ dst[b].to_quaternion() for b in body}, d0 + (hips - s0) * k)
            for turns, hips in frames]


def mirror(frames, rest):
    def other(b):
        return "Right" + b[4:] if b.startswith("Left") else "Left" + b[5:] if b.startswith("Right") else b

    mid = rest["Hips"].translation.x
    out = []
    for turns, hips in frames:
        new = {}
        for b, q in turns.items():
            d = q @ rest[b].to_quaternion().inverted()
            new[other(b)] = Quaternion((d.w, d.x, -d.y, -d.z)) @ rest[other(b)].to_quaternion()
        out.append((new, Vector((2 * mid - hips.x, hips.y, hips.z))))
    return out


def curve(points):
    """A smooth, never turning curve through (frame, second): second -> frame (monotone cubic)."""
    x = [p[1] for p in points]
    y = [p[0] for p in points]
    n = len(x)
    d = [(y[i + 1] - y[i]) / (x[i + 1] - x[i]) for i in range(n - 1)]
    m = [d[0]] + [0.0 if d[i - 1] * d[i] <= 0 else 2 * d[i - 1] * d[i] / (d[i - 1] + d[i]) for i in range(1, n - 1)] + [d[-1]]

    def at(t):
        t = min(max(t, x[0]), x[-1])
        i = min(max(0, sum(1 for v in x if v <= t) - 1), n - 2)
        h = x[i + 1] - x[i]
        s = (t - x[i]) / h
        return (2 * s ** 3 - 3 * s * s + 1) * y[i] + (s ** 3 - 2 * s * s + s) * h * m[i] + (3 * s * s - 2 * s ** 3) * y[i + 1] + (s ** 3 - s * s) * h * m[i + 1]

    return at


def mix(a, b, w):
    out = {}
    for k in a[0]:
        q = b[0][k].copy()
        if q.dot(a[0][k]) < 0:
            q.negate()
        out[k] = a[0][k].slerp(q, w)
    return out, a[1].lerp(b[1], w)


def retime(frames, points):
    at = curve(points)
    out = []
    for i in range(int(round(points[-1][1] * FPS)) + 1):
        f = min(max(at(i / FPS), 0.0), len(frames) - 1.0)
        a = int(f)
        out.append(mix(frames[a], frames[min(a + 1, len(frames) - 1)], f - a))
    return out


def on_the_spot(frames, rest):
    n = len(frames) - 1
    way = frames[-1][1] - frames[0][1]
    way.z = 0.0
    if way.length * FPS / n < 0.3:
        return frames
    turn = Vector((way.x, way.y, 0)).rotation_difference(Vector((0, -1, 0)))
    start, home = frames[0][1].copy(), rest["Hips"].translation
    out = []
    for i, (turns, hips) in enumerate(frames):
        p = turn @ (hips - start - way * (i / n))
        out.append(({b: turn @ q for b, q in turns.items()}, Vector((home.x + p.x, home.y + p.y, hips.z))))
    mid = sum((p for _, p in out), Vector()) / len(out)
    return [(t, Vector((p.x + home.x - mid.x, p.y + home.y - mid.y, p.z))) for t, p in out]


def loop_cut(frames, shortest):
    """The stretch whose two ends are most alike in pose and in movement."""
    n = len(frames)
    keys = [k for k in frames[0][0]]
    best = None

    def unlike(i, j):
        return sum(frames[i][0][k].rotation_difference(frames[j][0][k]).angle for k in keys) + 4.0 * (frames[i][1] - frames[j][1]).length

    for a in range(0, max(1, n - shortest)):
        for b in range(a + shortest, n):
            cost = unlike(a, b) + (unlike(a + 1, b + 1) if b + 1 < n else unlike(a, b))
            cost /= 1.0 + 0.15 * (b - a) / shortest
            if best is None or cost < best[0]:
                best = (cost, a, b)
    log("  loop: frames %d-%d of %d, rest %.2f" % (best[1], best[2], n, best[0]))
    return frames[best[1]:best[2] + 1]


def close_loop(frames, ease):
    """What is left between the two ends is taken out bit by bit over the last frames."""
    n = len(frames) - 1
    ease = min(ease, n // 2)
    first, last = frames[0], frames[-1]
    out = []
    for i, (turns, hips) in enumerate(frames):
        w = soft((i - (n - ease)) / ease)
        new = {}
        for k, q in turns.items():
            off = first[0][k] @ last[0][k].inverted()
            if off.w < 0:
                off.negate()
            new[k] = Quaternion().slerp(off, w) @ q
        out.append((new, hips + (first[1] - last[1]) * w))
    return out


def feet(fig, frames, loop, gait, way=1.0):
    """Feet that stand stay where they stand: the ball of the foot is held, the leg reaches for it. In a gait they go
    back under the body at one speed, which is returned. way: shortens the travel of the whole body over the ground."""
    n = len(frames)
    frames = [(fig.fill(t), h.copy()) for t, h in frames]
    joints = [fig.joints(t, h) for t, h in frames]
    ankle = {s: [p[s + "Foot"].copy() for p in joints] for s in ("Left", "Right")}
    ball = {s: [p[s + "ToeBase"].copy() for p in joints] for s in ("Left", "Right")}
    if way != 1.0:
        hy, fy = frames[0][1].y, {s: ball[s][0].y for s in ball}
        for i in range(n):
            frames[i][1].y = hy + (frames[i][1].y - hy) * way
            for s in ball:
                dy = (ball[s][i].y - fy[s]) * (way - 1.0)
                ball[s][i].y += dy
                ankle[s][i].y += dy
    span = n - 1 if loop else n
    floor = {s: float(np.percentile([b.z for b in ball[s]], 10)) for s in ball}

    def pace(s, i):
        if loop:
            a, b = (i - 1) % span, (i + 1) % span
        else:
            a, b = max(0, i - 1), min(n - 1, i + 1)
        d = (ball[s][b] - ball[s][a]) * FPS / (2 if loop or 0 < i < n - 1 else 1)
        d.z = 0
        return d

    speed = 0.0
    if gait:
        back = [pace(s, i).y for s in ball for i in range(span) if ball[s][i].z < floor[s] + 0.03 and pace(s, i).y > 0.1]
        speed = float(np.median(back))
    most = 0.0
    for s in ball:
        stands = []
        for i in range(span):
            off = pace(s, i) - Vector((0, speed, 0))
            stands.append(ball[s][i].z < floor[s] + (0.05 if gait else 0.04) and off.length < (0.5 * speed + 0.25 if gait else 0.7))
        around = 3 if loop else 1       # (a loop is worked on three times over, the middle one counts)
        total = span * around
        want = [None] * total
        i = 0
        while i < total:
            if not stands[i % span]:
                i += 1
                continue
            j = i
            while j + 1 < total and stands[(j + 1) % span]:
                j += 1
            if j - i >= 2:
                base = sum((ball[s][k % span] - Vector((0, speed * (k - i) / FPS, 0)) for k in range(i, j + 1)), Vector()) / (j - i + 1)
                if not gait and loop and j - i + 1 >= total:
                    base = sum((ball[s][k] for k in range(span)), Vector()) / span
                for k in range(i, j + 1):
                    d = base + Vector((0, speed * (k - i) / FPS, 0)) - ball[s][k % span]
                    d.z = 0
                    want[k] = d
            i = j + 1
        known = [k for k in range(total) if want[k] is not None]
        if not known:
            continue
        xs = np.arange(total)
        dx = np.interp(xs, known, [want[k].x for k in known])
        dy = np.interp(xs, known, [want[k].y for k in known])
        for i in range(n):
            k = (i % span) + (span if loop else 0)
            d = Vector((dx[k], dy[k], 0))
            most = max(most, d.length)
            fig.leg_to(frames[i][0], frames[i][1], s, ankle[s][i] + d)
    log("  feet: moved by at most %.3f m%s" % (most, ", ground speed %.2f m/s" % speed if gait else ""))
    return frames, speed


def claws(fig, frames, spec):
    """Fingers: half curled and never quite still; spread wide before a blow, closed in it."""
    n = len(frames)
    hit = spec.get("strike")
    for side, shift in (("Left", 0.0), ("Right", 2.0)):
        hand = side + "Hand"
        if hand + "Middle1" not in fig.rest:
            continue
        across = (fig.at[hand + "Index1"] - fig.at[hand + "Pinky1"]).normalized()
        along = (fig.at[hand + "Middle2"] - fig.at[hand + "Middle1"]).normalized()
        palm = along.cross(across).normalized()
        if palm.dot(fig.at[hand + "Thumb3"] - fig.at[hand + "Middle1"]) < 0:
            palm = -palm
        bend = along.cross(palm).normalized()   # turning about it takes a finger towards the palm
        # A finger is fanned out towards its own side of the hand.
        out = 1.0 if (Quaternion(palm, 0.1) @ along).dot(across) < 0 else -1.0
        for i, (turns, _) in enumerate(frames):
            t = i / FPS
            w = 2 * math.pi * i / max(1, n - 1)
            curl, spread = 0.32, 0.25
            if hit and side[0] in spec["claws"]:
                wide = soft(t / (hit * 0.6)) * (1.0 - soft((t - hit + 0.04) / 0.1))
                shut = soft((t - hit + 0.02) / 0.1) * (1.0 - soft((t - hit - 0.3) / 0.45))
                curl += -0.22 * wide + 0.42 * shut
                spread += 0.85 * wide
            elif "scream" in spec:
                tense = soft((t - 0.3) / 0.3) * (1.0 - soft((t - spec["scream"][1]) / 0.4))
                curl += 0.12 * tense
                spread += 0.8 * tense
            base = turns[hand] @ fig.turn[hand].inverted()
            for k, f in enumerate(FINGERS):
                alive = 0.07 * math.sin(2 * w + k * 1.1 + shift)
                for j in (1, 2, 3):
                    b = "%s%s%d" % (hand, f, j)
                    if b not in fig.rest:
                        continue
                    angle = math.radians((curl + alive) * (30.0 + 45.0 * (j - 1)))
                    fan = Quaternion(palm, math.radians((k - 1.5) * spread * 9.0) * out)
                    turns[b] = base @ fan @ Quaternion(bend, angle) @ fig.turn[b]
            for j in (1, 2, 3):
                b = "%sThumb%d" % (hand, j)
                if b in fig.rest:
                    turns[b] = base @ fig.turn[b]


def scream(fig, frames, a, b):
    """The scream goes through the whole body: chest, shoulders and head shake, strongest at its start."""
    below = {}
    for bone in ("Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "RightShoulder"):
        below[bone] = [bone]
        for c in fig.order:
            if fig.parent[c] in below[bone]:
                below[bone].append(c)
    for i, (turns, hips) in enumerate(frames):
        t = i / FPS
        e = soft((t - a) / 0.15) * (1.0 - soft((t - b + 0.5) / 0.6)) * (1.0 - 0.45 * soft((t - a) / (b - a)))
        if e < 0.001:
            continue
        x, y, z = math.sin(t * 59.0), math.sin(t * 47.0 + 1.0), math.sin(t * 71.0 + 2.0)
        for bone, k in (("Spine1", 0.9), ("Spine2", 1.1), ("Neck", 0.8), ("Head", 1.8), ("LeftShoulder", 1.2), ("RightShoulder", -1.2)):
            q = Quaternion((1, 0, 0), math.radians(1.5 * k * e * x)) @ Quaternion((0, 1, 0), math.radians(k * e * y)) @ Quaternion((0, 0, 1), math.radians(1.2 * k * e * z))
            for c in below[bone]:
                turns[c] = q @ turns[c]


def write(arm, name, frames):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    ad = arm.animation_data or arm.animation_data_create()
    ad.action = act
    inv = arm.matrix_world.inverted()
    turn = inv.to_quaternion()
    bones = sorted(arm.pose.bones, key=lambda pb: len(pb.parent_recursive))
    last = {}
    for f, (turns, hips) in enumerate(frames):
        done = {}
        for pb in bones:
            b = plain(pb.name)
            rest = pb.bone.matrix_local
            base = done[pb.parent.name] @ (pb.parent.bone.matrix_local.inverted() @ rest) if pb.parent else rest.copy()
            now = Matrix.LocRotScale(inv @ hips if b == "Hips" else base.translation, turn @ turns[b], None)
            done[pb.name] = now
            local = base.inverted() @ now
            q = local.to_quaternion()
            if pb.name in last and q.dot(last[pb.name]) < 0:
                q.negate()
            last[pb.name] = q
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=f)
            if b == "Hips":
                pb.location = local.translation
                pb.keyframe_insert("location", frame=f)
    return act


def settle(arm, body, spec, frames):
    """Puts the body on the floor: a fall frame by frame, everything else by one common height."""
    act = write(arm, "raw", frames)
    use(arm, act)
    low = []
    for f in range(len(frames)):
        bpy.context.scene.frame_set(f)
        eo = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
        me = eo.to_mesh()
        co = np.empty(len(me.vertices) * 3, dtype=np.float32)
        me.vertices.foreach_get("co", co)
        m = np.array(eo.matrix_world)
        low.append(float((co.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3])[:, 2].min()))
        eo.to_mesh_clear()
    arm.animation_data.action = None
    bpy.data.actions.remove(act)
    n = len(low)
    if spec.get("fall"):
        wide = [max(-min(low[max(0, f - 3):f + 4]), -low[f]) for f in range(n)]
        lift = [sum(wide[max(0, f - 2):f + 3]) / len(wide[max(0, f - 2):f + 3]) for f in range(n)]
    else:
        lift = [-float(np.percentile(low, 20))] * n
    log("  floor: lowest %.3f, lifted %.3f" % (min(low), max(lift, key=abs)))
    return [(t, h + Vector((0, 0, lift[i] + 0.003))) for i, (t, h) in enumerate(frames)]


def review(arm, body, made):
    """Two strips of ten frames for every clip, from the front and from the side (a blow: its first 0.9 s)."""
    out = os.path.abspath(OPT["review"])
    os.makedirs(out, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.color_type = "OBJECT"
    sc.display.shading.show_cavity = True
    w, h = 300, 330
    sc.render.resolution_x, sc.render.resolution_y = w, h
    body.color = (0.65, 0.57, 0.5, 1)
    floor = bpy.data.objects.new("floor", bpy.data.meshes.new("floor"))
    floor.data.from_pydata([(-3, -3, 0), (3, -3, 0), (3, 3, 0), (-3, 3, 0)], [], [(0, 1, 2, 3)])
    floor.color = (0.3, 0.36, 0.32, 1)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    for o in (floor, cam):
        sc.collection.objects.link(o)
    cam.data.type, cam.data.ortho_scale = "ORTHO", 2.6
    sc.camera = cam
    for act, spec in made:
        use(arm, act)
        until = int(act.frame_range[1])
        if spec.get("strike"):
            until = min(until, 27)
        rows = []
        for place in ((2.2, -5.5, 1.5), (5.5, -1.2, 1.3)):
            cam.location = place
            cam.rotation_euler = (Vector((0, 0, 0.95)) - cam.location).to_track_quat("-Z", "Y").to_euler()
            row = []
            for i in range(10):
                sc.frame_set(round(until * i / 9))
                sc.render.filepath = os.path.join(out, "_f.png")
                bpy.ops.render.render(write_still=True)
                img = bpy.data.images.load(sc.render.filepath, check_existing=False)
                px = np.empty(w * h * 4, dtype=np.float32)
                img.pixels.foreach_get(px)
                row.append(px.reshape(h, w, 4))
                bpy.data.images.remove(img)
            rows.append(np.concatenate(row, axis=1))
        sheet = np.concatenate(rows, axis=0)
        img = bpy.data.images.new("sheet", sheet.shape[1], sheet.shape[0])
        img.pixels.foreach_set(sheet.reshape(-1))
        img.filepath_raw, img.file_format = os.path.join(out, act.name + ".png"), "PNG"
        img.save()
        bpy.data.images.remove(img)
    bpy.data.objects.remove(cam)
    bpy.data.objects.remove(floor)


def main():
    look = OPT["look"]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    arm, body, own = load(os.path.abspath(OPT["src"]))
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    fig = Figure(arm)
    taken = {}

    def motion(source):
        if source not in taken:
            kind, name = source
            if kind == OWN:
                act = [a for a in own if re.split(r"_spiker|\.", a.name)[0] == name][0]
                taken[source] = [({b: q for b, q in t.items() if not re.search(r"Hand.+", b)}, h) for t, h in sample(arm, act)]
            else:
                path = os.path.join(OPT["mixamo"], name + ".fbx") if kind == MIX else os.path.join(OPT["motions"], name + ".glb")
                m_arm, m_body, acts = load(os.path.abspath(path))
                act = max(acts, key=lambda a: a.frame_range[1] - a.frame_range[0])
                taken[source] = carry(sample(m_arm, act), rest_of(m_arm), fig.rest)
                for o in (m_arm, m_body):
                    if o:
                        bpy.data.objects.remove(o)
        return [({b: q.copy() for b, q in t.items()}, h.copy()) for t, h in taken[source]]

    stand = None
    made, speeds = [], {}
    for name, spec in LOOKS[look].items():
        frames = motion(spec["from"])
        log(name, "from", spec["from"][1], len(frames), "frames")
        if spec.get("stance"):
            # The life of one recording on the stance of another.
            base, first = motion(spec["stance"])[0], frames[0]
            frames = [({b: q @ first[0][b].inverted() @ base[0][b] for b, q in turns.items()}, base[1] + (hips - first[1])) for turns, hips in frames]
        if spec.get("chin"):
            # degrees by which neck and head are each raised
            for turns, _ in frames:
                for b, k in (("Neck", 1), ("Head", 2)):
                    turns[b] = Quaternion((1, 0, 0), -math.radians(spec["chin"] * k)) @ turns[b]
        if spec.get("mirror"):
            frames = mirror(frames, fig.rest)
        if spec.get("times"):
            frames = retime(frames, spec["times"])
        if spec.get("gait"):
            frames = on_the_spot(frames, fig.rest)
        if spec.get("cut"):
            frames = loop_cut(frames, spec["cut"])
        if spec.get("rate"):
            frames = retime(frames, [(0, 0.0), (len(frames) - 1, round((len(frames) - 1) / spec["rate"]) / FPS)])
        if spec.get("loop"):
            frames = close_loop(frames, 8 if spec.get("gait") else 18)
        if spec.get("reach"):
            hit = spec["strike"]
            for i, (_, hips) in enumerate(frames):
                t = i / FPS
                hips.y += 0.05 * soft(t / (hit * 0.6)) * (1 - soft((t - hit * 0.6) / (hit * 0.4)))
                hips.y -= spec["reach"] * soft((t - hit * 0.6) / (hit * 0.4 + 0.03)) * (1 - soft((t - hit - 0.2) / 0.5))
        if spec.get("fall"):
            frames = [(fig.fill(t), h) for t, h in frames]
        else:
            frames, speed = feet(fig, frames, bool(spec.get("loop")), bool(spec.get("gait")), spec.get("way", 1.0))
            if spec.get("gait"):
                speeds[name] = round(speed, 2)
        if stand is None:
            stand = frames[0]
        if spec.get("home"):
            n = len(frames) - 1
            frames = [mix(f, stand, soft((i - (n - 13)) / 13)) for i, f in enumerate(frames)]
        if spec.get("scream"):
            scream(fig, frames, *spec["scream"])
        claws(fig, frames, spec)
        frames = settle(arm, body, spec, frames)
        if spec.get("strike"):
            at = int(round(spec["strike"] * FPS))
            for side in ("Left", "Right"):
                path = [fig.joints(*f)[side + "Hand"] for f in frames]
                pace = [(path[i + 1] - path[i]).length * FPS for i in range(len(path) - 1)]
                log("  %s hand: fastest %.1f m/s at %.2f s, at the strike %.2f m ahead, %.2f m high" % (side, max(pace), pace.index(max(pace)) / FPS, -path[at].y, path[at].z))
        made.append((write(arm, "new_" + name, frames), spec, name))
    keep = {a for a, _, _ in made}
    arm.animation_data.action = None
    for tr in list(arm.animation_data.nla_tracks):
        arm.animation_data.nla_tracks.remove(tr)
    for a in list(bpy.data.actions):
        if a not in keep:
            bpy.data.actions.remove(a)
    for a, _, name in made:
        a.name = name
    if OPT.get("review"):
        review(arm, body, [(a, s) for a, s, _ in made])
    arm.animation_data.action = None
    for act, _, name in made:
        tr = arm.animation_data.nla_tracks.new()
        tr.name = name
        tr.strips.new(name, 0, act).name = name
        tr.mute = True
    for pb in arm.pose.bones:
        pb.location, pb.rotation_quaternion = (0, 0, 0), (1, 0, 0, 0)
    bpy.context.scene.frame_set(0)
    body.data.materials.clear()
    body.name = body.data.name = look
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    out = os.path.abspath(OPT["out"])
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_materials="NONE",
                              export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True, export_frame_range=False,
                              export_influence_nb=4, export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=True)
    log("done", ", ".join("%s %.2fs" % (a.name, a.frame_range[1] / FPS) for a, _, _ in made), "| speeds", speeds, "| %.2f MB" % (os.path.getsize(out) / 1e6))


main()
