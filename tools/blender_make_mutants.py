"""The six mutants of the late rounds (2026-12-14): Boner, Aberration, Stitchborn, Sporehost and the two bioweapons
Amalgam and Riplasher. Meshy figures after Henry's pictures, Meshy rigs, attacks and gaits from Meshy's text to motion.
The sources lie beside the project in Nachtwache-Modelle/mutanten; idles, falls and roars are taken from the
figures before them (farm_events, stachler2).

  blender --background --factory-startup --python tools/blender_make_mutants.py -- \
      --who boner|aberration|stitchborn|sporehost|amalgam|riplasher --from <Nachtwache-Modelle> --out <folder> \
      [--review <folder>] [--raw 1]

Writes <name>.glb (clips, no materials) and its maps, with the steps of tools/blender_make_spiker2.py. Meshy's rig knows
two arms: Amalgam and Riplasher get bones of their own for the others (EXTRA), and those get a motion out of the
first arms' (late and weaker). --raw leaves the clips untimed and prints the frames on the review strips.
"""
import bpy, sys, os, math
import numpy as np
from mathutils import Vector, Quaternion, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
events = open(os.path.join(os.environ.get("NW_TOOLS", HERE), "blender_make_event_figures.py"), encoding="utf-8").read()
head = events[:events.index("WHO = OPT")].replace('os.path.dirname(os.path.abspath(__file__))', 'os.environ.get("NW_TOOLS", HERE)')
exec(head, globals())
WHO = NAME = OPT["who"]
BASE = OPT["from"]
SRC = os.path.join(BASE, "mutanten", WHO)
OUT = os.path.join(OPT["out"], NAME)
TRIS = {"boner": 22000, "aberration": 24000, "stitchborn": 22000, "sporehost": 26000, "amalgam": 32000, "riplasher": 30000}[WHO]
for part in ("def drop_bones", "def slim", "def glow"):
    at = events.index(part)
    exec(events[at:events.index("\n\n\n", at)], globals())
OWN_, EV, ST = "mutanten/" + WHO + "/", "farm_events/", "stachler2/motions/"
# clip: (file, [(frame at 30 a second, second in the game)] or None, home from this second or None)
CLIPS_OF = {
    "boner": {"idle": (ST + "idle", None, None), "walk": (OWN_ + "walk", [(0, 0.0), (76, 76 / 30)], None),
              "slash": (OWN_ + "slash", [(3, 0.0), (27, 0.55), (34, 0.72), (43, 0.9), (58, 1.4), (67, 1.7)], 0.9), "cleave": (OWN_ + "cleave", [(0, 0.0), (16, 0.55), (28, 1.0), (40, 1.2), (57, 1.7), (89, 2.4)], 1.2),
              "roar": (EV + "biped/roar", [(0, 0.0), (104, 2.6)], 0.4),
              "death_forward": (ST + "death_forward", [(0, 0.0), (12, 0.25), (33, 0.55), (87, 2.35)], None),
              "death_side": (ST + "death_side", [(0, 0.0), (24, 0.5), (78, 2.3)], None)},
    "aberration": {"idle": (EV + "biped/idle", None, None), "walk": (OWN_ + "walk", None, None),
                   "lash": (OWN_ + "lash", [(0, 0.0), (16, 0.35), (24, 0.7), (32, 0.95), (49, 1.4), (65, 1.85), (80, 2.2)], 1.4), "smash": (OWN_ + "smash", [(0, 0.0), (16, 0.5), (24, 0.8), (32, 1.0), (49, 1.4), (73, 2.1)], 1.0),
                   "death_forward": (ST + "death_forward", [(0, 0.0), (12, 0.25), (33, 0.55), (87, 2.35)], None)},
    "stitchborn": {"idle": (EV + "fire/idle", None, None), "walk": (EV + "fire/walk", None, None), "run": (EV + "fire/run", None, None),
                   "slash": (EV + "fire/attack", [(0, 0.0), (16, 0.34), (45, 0.85), (74, 1.3)], 0.4),
                   "grab": (OWN_ + "slash", [(0, 0.0), (13, 0.35), (40, 1.0)], 0.4), "climb": (OWN_ + "climb", None, None),
                   "death_forward": (EV + "fire/death", [(0, 0.0), (20, 0.4), (40, 0.8), (54, 1.0), (66, 1.35), (80, 1.8), (100, 2.3)], None),
                   "death_side": (ST + "death_side", [(0, 0.0), (24, 0.5), (78, 2.3)], None)},
    "sporehost": {"idle": (ST + "idle", None, None), "walk": (OWN_ + "walk", None, None),
                  "slash": (OWN_ + "slash", [(0, 0.0), (13, 0.3), (20, 0.5), (27, 0.65), (47, 1.1), (67, 1.6)], 0.6), "cast": (OWN_ + "cast", [(0, 0.0), (9, 0.35), (28, 0.9), (38, 1.15), (76, 1.9), (104, 2.6)], 1.2),
                  "death_forward": (EV + "fire/death", [(0, 0.0), (20, 0.4), (40, 0.8), (54, 1.0), (66, 1.35), (80, 1.8), (100, 2.3)], None),
                  "death_side": (ST + "death_side", [(0, 0.0), (24, 0.5), (78, 2.3)], None)},
    "amalgam": {"idle": (EV + "biped/idle", None, None), "walk": (OWN_ + "walk", None, None),
                "slash": (EV + "biped/slash", [(0, 0.0), (16, 0.36), (41, 0.95), (74, 1.5)], 0.4),
                "smash": (EV + "biped/smash", [(0, 0.0), (10, 0.35), (20, 0.7), (30, 0.95), (55, 1.4), (89, 2.1)], 0.5),
                "spit": (OWN_ + "spit", [(0, 0.0), (9, 0.6), (19, 0.85), (38, 1.3), (60, 1.8), (76, 2.2)], 0.9),
                "roar": (EV + "biped/roar", [(0, 0.0), (104, 2.9)], 0.4),
                "death_forward": (ST + "death_forward", [(0, 0.0), (12, 0.3), (33, 0.65), (87, 2.5)], None)},
    "riplasher": {"idle": (ST + "watch", None, None), "walk": (OWN_ + "stalk", None, None), "run": (OWN_ + "run", None, None),
                  "slash": (OWN_ + "flurry", [(0, 0.0), (45, 1.3)], 0.9),
                  "roar": (EV + "biped/roar", [(0, 0.0), (104, 2.4)], 0.4),
                  "death_forward": (ST + "death_forward", [(0, 0.0), (12, 0.25), (33, 0.55), (87, 2.35)], None)},
}[WHO]
# The borrowed and the written motions bow low: (degrees the trunk comes up, degrees more for the head).
LEAN = {"boner": {"idle": (12, 30), "walk": (12, 35), "cleave": (0, 10)},
        "aberration": {"idle": (18, 12)},
        "stitchborn": {"idle": (10, 15), "run": (8, 22)},
        "sporehost": {"idle": (15, 30)},
        "amalgam": {"idle": (15, 12), "walk": (10, 12)},
        "riplasher": {"idle": (28, 18), "walk": (24, 18), "run": (42, 16)}}[WHO]
GAITS = {"walk", "run"}
LOOPS = {"idle", "walk", "run", "climb"}
# Arms Meshy's rig does not know: shoulder, elbow, wrist, tip as (x, z) seen from the front; y is looked up in the
# mesh unless given. radius: what still belongs to it. The chest carries them.
EXTRA = {
    "amalgam": {"L": ([(0.30, 1.53), (0.52, 1.28), (0.45, 1.06), (0.40, 0.89)], 0.15, "Left", 0.4),
                "R": ([(-0.32, 1.50), (-0.54, 1.27), (-0.41, 1.04), (-0.32, 0.86)], 0.15, "Right", 0.4)},
    "riplasher": {"L": ([(0.21, 1.56), (0.35, 1.28), (0.52, 1.07), (0.45, 0.53)], 0.13, "Left", 0.75),
                  "R": ([(-0.25, 1.59), (-0.50, 1.35), (-0.53, 1.06), (-0.31, 0.54)], 0.13, "Right", 0.75)},
}.get(WHO, {})
# Riplasher's own arm joints came out between its two pairs of arms: they go to the upper pair.
JOINTS = {"riplasher": {"Left": [(0.27, 0.13, 1.74), (0.55, 1.50), (0.73, 1.30), (0.80, 0.69)],
                        "Right": [(-0.27, 0.02, 1.77), (-0.60, 1.59), (-0.75, 1.31), (-0.77, 0.71)]}}.get(WHO, {})


def shine(body):
    """What glows by itself: the Sporehost's blisters, the Amalgam's veins of acid."""
    tree = body.data.materials[0].node_tree
    node = [x for x in tree.nodes if x.type == "BSDF_PRINCIPLED"][0]
    img = node.inputs["Base Color"].links[0].from_node
    while img.type != "TEX_IMAGE":
        img = [l.from_node for s in img.inputs for l in s.links][0]
    img = img.image
    n = img.size[0] // 1024
    px = np.empty(img.size[0] * img.size[1] * 4, np.float32)
    img.pixels.foreach_get(px)
    px = px.reshape(1024, n, 1024, n, 4).mean(axis=(1, 3))
    r, g, b = px[..., 0], px[..., 1], px[..., 2]
    if WHO == "sporehost":
        mask = np.clip((np.minimum(r, g) - 1.35 * b - 0.05) / 0.12, 0, 1) * np.clip((g - 0.3) / 0.2, 0, 1) * np.clip((g - 0.72 * r) / 0.1, 0, 1)
        tint = np.array([1.0, 0.95, 0.6])
    else:
        mask = np.clip((g - 1.04 * r) / 0.06, 0, 1) * np.clip((g - 1.2 * b - 0.02) / 0.08, 0, 1) * np.clip((g - 0.22) / 0.15, 0, 1)
        tint = np.array([0.75, 1.0, 0.4])
    out = np.ones((1024, 1024, 4), np.float32)
    out[..., :3] = np.clip(px[..., :3] * tint * mask[..., None] * 1.4, 0, 1)
    new = bpy.data.images.new("glow", 1024, 1024, alpha=False)
    new.pixels.foreach_set(out.ravel())
    new.filepath_raw, new.file_format = OUT + "_glow.jpg", "JPEG"
    new.save()
    log("glow share %.4f" % float((mask > 0.5).mean()))


def weld(body):
    """glTF splits the mesh along every seam of the texture; one skin thins out cleaner and hangs together."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(body.data)
    had = len(bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.00002)
    bm.to_mesh(body.data)
    log("welded", had, "->", len(bm.verts))
    bm.free()
    if body.data.has_custom_normals:
        bpy.context.view_layer.objects.active = body
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    body.data.shade_smooth()


def points_of(body):
    co = np.empty(len(body.data.vertices) * 3, np.float32)
    body.data.vertices.foreach_get("co", co)
    m = np.array(body.matrix_world)
    return co.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]


def in_depth(co, line, taken=None):
    out = []
    for point in line:
        if len(point) == 3:
            out.append(Vector(point))
            continue
        x, z = point
        d = np.hypot(co[:, 0] - x, co[:, 2] - z)
        near = co[d < 0.045] if (d < 0.045).sum() > 20 else co[np.argsort(d)[:40]]
        ys = np.sort(near[:, 1])
        # the limb nearest the viewer's side where several lie behind each other
        cut = ys[0]
        for a, b in zip(ys, ys[1:]):
            if b - a > 0.07:
                break
            cut = b
        out.append(Vector((x, (ys[0] + cut) / 2, z)))
    return out


def along(co, line):
    """Per vertex: distance to the line, place on it (0..3)."""
    best = np.full(len(co), 9.0)
    at = np.zeros(len(co))
    for i in range(len(line) - 1):
        a, b = np.array(line[i]), np.array(line[i + 1])
        t = np.clip(((co - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
        d = np.linalg.norm(co - (a + t[:, None] * (b - a)), axis=1)
        closer = d < best
        best[closer], at[closer] = d[closer], i + t[closer]
    return best, at


def soft(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def more_arms(arm, body):
    if not EXTRA:
        return
    prefix = arm.data.bones[0].name.split(":")[0] + ":"
    co = points_of(body)
    mains = {}
    for side in ("Left", "Right"):
        if side in JOINTS:
            mains[side] = in_depth(co, JOINTS[side])
        else:
            mains[side] = [arm.matrix_world @ arm.data.bones[prefix + side + b].head_local for b in ("Arm", "ForeArm", "Hand")]
            mains[side].append(mains[side][2] + (mains[side][2] - mains[side][1]) * 1.0)
    extras = {k: in_depth(co, v[0]) for k, v in EXTRA.items()}
    log("main", {k: [tuple(round(c, 2) for c in p) for p in v] for k, v in mains.items()})
    log("more", {k: [tuple(round(c, 2) for c in p) for p in v] for k, v in extras.items()})
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    inv = arm.matrix_world.inverted()
    eb = arm.data.edit_bones
    for side in JOINTS:
        for b, p in zip(("Arm", "ForeArm", "Hand"), mains[side]):
            e = eb[prefix + side + b]
            span = e.tail - e.head
            e.use_connect = False
            e.head = inv @ p
            e.tail = e.head + span
    for k, line in extras.items():
        parent = eb[prefix + "Spine2"]
        for i, b in enumerate(("Arm", "Fore", "Hand")):
            e = eb.new("More" + b + k)
            e.head, e.tail = inv @ line[i], inv @ line[i + 1]
            e.parent = parent
            parent = e
    bpy.ops.object.mode_set(mode="OBJECT")
    # weights as a table
    names = [g.name for g in body.vertex_groups]
    for k in extras:
        for b in ("Arm", "Fore", "Hand"):
            names.append("More" + b + k)
            body.vertex_groups.new(name=names[-1])
    w = np.zeros((len(co), len(names)), np.float32)
    for v in body.data.vertices:
        for g in v.groups:
            w[v.index, g.group] = g.weight
    col = {n: i for i, n in enumerate(names)}
    chest, waist = col[prefix + "Spine2"], col[prefix + "Spine1"]
    limbs = {}
    for k, line in extras.items():
        limbs[k] = along(co, line)
    for side, line in mains.items():
        limbs[side] = along(co, line)
    for k, (line_, radius, side, _) in EXTRA.items():
        d, t = limbs[k]
        inside = (d < radius) & (d < limbs[side][0])
        # only what hangs together with the elbow
        inside &= grown(body, inside, int(np.argmin(d + 9.0 * (np.abs(t - 1.5) > 0.4))))
        own = np.zeros((len(co), 3), np.float32)
        arm_in = soft(t, 0.05, 0.45)
        own[:, 2] = soft(t, 1.85, 2.1)
        own[:, 1] = soft(t, 0.8, 1.2) * (1 - own[:, 2])
        own[:, 0] = arm_in * (1 - own[:, 1] - own[:, 2])
        w[inside] = 0.0
        for i, b in enumerate(("Arm", "Fore", "Hand")):
            w[inside, col["More" + b + k]] = own[inside, i]
        w[inside, chest] = (1 - own.sum(1))[inside]
        log("arm", k, int(inside.sum()), "vertices")
        limbs[k] = (d, t, inside)
    for side in JOINTS:
        k = side[0]
        d, t = limbs[side]
        other = limbs[k][2]
        inside = (d < 0.17) & ~other & (t > 0.0)
        inside &= grown(body, inside, int(np.argmin(d + 9.0 * (np.abs(t - 1.5) > 0.4))))
        hand = soft(t, 1.85, 2.1)
        fore = soft(t, 0.8, 1.2) * (1 - hand)
        into = soft(t, 0.0, 0.35)
        w[inside] *= (1 - into)[inside, None]
        for n, share in (("Arm", (1 - hand - fore) * into), ("ForeArm", fore * into), ("Hand", hand * into)):
            w[inside, col[prefix + side + n]] += share[inside]
        log("main arm", side, int(inside.sum()))
        # nothing of the trunk hangs on fore arm or hand
        rest_ = ~inside & ~other
        # rags and straps that hang from an arm go with the place they hang from
        hung = rest_ & (np.sign(co[:, 0]) == (1 if side == "Left" else -1)) & (np.abs(co[:, 0]) > 0.31)
        hung &= sum(w[:, col[prefix + side + n]] for n in ("Arm", "ForeArm", "Hand")) > 0.3
        to_more = limbs[k][0] < d
        for line_, names_ in ((limbs[k][1], ["More" + b + k for b in ("Arm", "Fore", "Hand")]), (t, [prefix + side + b for b in ("Arm", "ForeArm", "Hand")])):
            which = hung & (to_more if names_[0].startswith("More") else ~to_more)
            w[which] = 0.0
            h_ = soft(line_, 1.85, 2.1)
            f_ = soft(line_, 0.8, 1.2) * (1 - h_)
            for n, share in zip(names_, (1 - h_ - f_, f_, h_)):
                w[which, col[n]] = share[which]
        rest_ &= ~hung
        high = soft(co[:, 2], 1.36, 1.58)
        for n in ("Arm", "ForeArm", "Hand", "Shoulder"):
            c = col[prefix + side + n]
            part = w[:, c] * rest_
            if n == "Shoulder":
                part *= 1 - soft(co[:, 2], 1.55, 1.7)
            w[:, chest] += part * high
            w[:, waist] += part * (1 - high)
            w[:, c] -= part
    if WHO == "amalgam":
        # the lower arms had hung on shoulders and thighs: the flank under the armpit belongs to the trunk
        for side in ("Left", "Right"):
            for n in ("Shoulder", "Arm"):
                c = col[prefix + side + n]
                flank = (np.abs(co[:, 0]) < 0.5) & (co[:, 2] < 1.6) & (limbs[side][0] > 0.16)
                part = w[:, c] * flank * soft(-co[:, 2], -1.6, -1.45)
                w[:, waist] += part
                w[:, c] -= part
    w /= np.maximum(w.sum(1, keepdims=True), 1e-6)
    body.vertex_groups.clear()
    for n, i in col.items():
        g = body.vertex_groups.new(name=n)
        for v in np.nonzero(w[:, i] > 0.002)[0]:
            g.add([int(v)], float(w[v, i]), "REPLACE")


def grown(body, allowed, seed):
    """The vertices of `allowed` that hang together with the seed."""
    edges = np.empty(len(body.data.edges) * 2, np.int64)
    body.data.edges.foreach_get("vertices", edges)
    edges = edges.reshape(-1, 2)
    edges = edges[allowed[edges[:, 0]] & allowed[edges[:, 1]]]
    inside = np.zeros(len(allowed), bool)
    inside[seed] = True
    while True:
        new = inside.copy()
        new[edges[inside[edges[:, 0]], 1]] = True
        new[edges[inside[edges[:, 1]], 0]] = True
        if new.sum() == inside.sum():
            return inside
        inside = new


def move_more(frames, rest, loop):
    """The extra arms follow the first ones of their side, late and weaker, and stir a little by themselves."""
    if not EXTRA:
        return frames
    n = len(frames)
    late = 4

    def local(i, b, over):
        t = frames[i][0]
        a = t[over] @ rest[over].to_quaternion().inverted()
        return a.inverted() @ (t[b] @ rest[b].to_quaternion().inverted())

    out = []
    for i, (turns, hips) in enumerate(frames):
        new = dict(turns)
        j = (i - late) % (n - 1) if loop and n > late else max(0, i - late)
        for k, (_, _, side, share) in EXTRA.items():
            base = turns["Spine2"] @ rest["Spine2"].to_quaternion().inverted()
            beat = math.tau * i / (n - 1) * max(1, round((n - 1) / 45)) + (1.3 if k == "L" else 0.0)
            stir = Quaternion((1, 0, 0), 0.07 * math.sin(beat)) @ Quaternion((0, 1, 0), 0.05 * math.cos(beat))
            for b, main, over in (("Arm", "Arm", "Spine2"), ("Fore", "ForeArm", side + "Arm"), ("Hand", "Hand", side + "ForeArm")):
                d = local(j, side + main, over)
                if d.w < 0:
                    d.negate()
                base = base @ (Quaternion().slerp(d, share) @ stir)
                new["More" + b + k] = base @ rest["More" + b + k].to_quaternion()
        out.append((new, hips))
    return out


def rise(frames, trunk, more):
    out = []
    for turns, hips in frames:
        new = {}
        for b, q in turns.items():
            part = {"Spine": 0.34, "Spine1": 0.68, "Spine2": 1.0, "Neck": 1.0}.get(b)
            angle = 0.0
            if part:
                angle = trunk * part + (more * 0.4 if b == "Neck" else 0.0)
            elif b.startswith("Head"):
                angle = trunk + more
            elif "Shoulder" in b:
                angle = trunk
            elif "Arm" in b or "Hand" in b:
                angle = trunk * 0.5
            new[b] = Quaternion((1, 0, 0), math.radians(-angle)) @ q if angle else q
        out.append((new, hips))
    return out


def clips(arm, body):
    rest = rest_of(arm)
    made = []
    for name, (file, times, home) in CLIPS_OF.items():
        m_arm, _, acts = load(os.path.join(BASE, file + ".glb"))
        frames = carry(sample(m_arm, acts[0]), rest_of(m_arm), {k: v for k, v in rest.items() if not k.startswith("More")})
        if OPT.get("raw"):
            log(name, len(frames), "raw frames")
        else:
            if times:
                frames = retime(frames, times)
            if home is not None:
                frames = bring_home(frames, home)
            if name in GAITS:
                frames, speed = on_the_spot(frames, rest)
                frames = loop_cut(frames, 14 if name == "run" else 24)
                log(name, "ground speed %.2f m/s" % speed)
            elif name == "climb":
                # it hangs on one spot of the wall, the game moves it up
                mid = sum((h for _, h in frames), Vector()) / len(frames)
                frames = [(t, Vector((rest["Hips"].translation.x, rest["Hips"].translation.y, rest["Hips"].translation.z))) for t, h in frames]
                frames = loop_cut(frames, 20)
            elif name in LOOPS:
                frames = loop_cut(frames, 60)
        if name in LEAN:
            frames = rise(frames, *LEAN[name])
        frames = move_more(frames, rest, name in LOOPS)
        raw = write(arm, name + "_raw", frames)
        if home is not None:
            lift = -float(np.percentile(heights(arm, body, raw, len(frames)), 75))
            frames = [(t, h + Vector((0, 0, lift))) for t, h in frames]
        elif name != "climb":
            frames = settle(arm, body, name, frames, raw)
        bpy.data.actions.remove(raw)
        made.append((write(arm, "new_" + name, frames), name))
        for o in list(bpy.data.objects):
            if o not in (arm, body):
                bpy.data.objects.remove(o)
    return made


def strips(arm, body, acts):
    out = os.path.abspath(OPT["review"])
    os.makedirs(out, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.color_type = "SINGLE"
    sc.display.shading.single_color = (0.75, 0.75, 0.75)
    sc.render.resolution_x, sc.render.resolution_y = 240, 260
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.type, cam.data.ortho_scale = "ORTHO", 3.0
    sc.camera = cam
    count = 12
    rows = []
    for act in acts:
        arm.animation_data.action = act
        arm.animation_data.action_slot = act.slots[0]
        n = int(act.frame_range[1])
        row = []
        seen = [round(n * i / (count if act.name in LOOPS else count - 1)) for i in range(count)]
        for f in seen:
            sc.frame_set(f)
            h = [pb for pb in arm.pose.bones if plain(pb.name) == "Hips"][0].head
            at = arm.matrix_world @ h
            cam.location = (at.x + 4, at.y - 4.5, 1.15)
            cam.rotation_euler = (Vector((at.x, at.y, 1.1)) - cam.location).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = os.path.join(out, "_f.png")
            bpy.ops.render.render(write_still=True)
            img = bpy.data.images.load(sc.render.filepath)
            px = np.empty(240 * 260 * 4, np.float32)
            img.pixels.foreach_get(px)
            row.append(px.reshape(260, 240, 4))
            bpy.data.images.remove(img)
        log("strip", act.name, seen)
        rows.append(np.concatenate(row, 1))
    sheet = np.concatenate(rows[::-1], 0)
    sheet[..., 3] = 1
    img = bpy.data.images.new("strip", sheet.shape[1], sheet.shape[0])
    img.pixels.foreach_set(sheet.ravel())
    img.filepath_raw, img.file_format = os.path.join(out, WHO + ".png"), "PNG"
    img.save()
    os.remove(os.path.join(out, "_f.png"))
    bpy.data.objects.remove(cam)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    arm, body, _ = load(os.path.join(SRC, "rig.glb"))
    if arm.animation_data:
        arm.animation_data.action = None
    OPT["maps"] = OUT + "_"
    if not OPT.get("raw"):
        maps(body)
        if WHO in ("sporehost", "amalgam"):
            shine(body)
    drop_bones(arm, body)
    weld(body)
    slim(body)
    more_arms(arm, body)
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    made = clips(arm, body)
    keep = {a for a, _ in made}
    for a in list(bpy.data.actions):
        if a not in keep:
            bpy.data.actions.remove(a)
    for a, name in made:
        a.name = name
    if OPT.get("review"):
        strips(arm, body, [a for a, _ in made])
    if OPT.get("raw"):
        return
    ad = arm.animation_data
    for tr in list(ad.nla_tracks):
        ad.nla_tracks.remove(tr)
    ad.action = None
    for act, _ in made:
        tr = ad.nla_tracks.new()
        tr.name = act.name
        tr.strips.new(act.name, 0, act).name = act.name
        tr.mute = True
    for pb in arm.pose.bones:
        pb.location, pb.rotation_quaternion = (0, 0, 0), (1, 0, 0, 0)
    bpy.context.scene.frame_set(0)
    body.data.materials.clear()
    body.name = body.data.name = NAME
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(OUT + ".glb"), export_format="GLB", use_selection=True, export_materials="NONE",
                              export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True, export_frame_range=False,
                              export_influence_nb=4, export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=True)
    log("done", ", ".join("%s %.2fs" % (a.name, a.frame_range[1] / FPS) for a, _ in made), "%.2f MB" % (os.path.getsize(OUT + ".glb") / 1e6))


build()
