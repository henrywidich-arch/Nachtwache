"""The four figures of the farm's random events (FarmEvents, 2026-12-13): the fire zombie, the zombie bear and the two
bioweapons. Meshy figures after Henry's pictures, Meshy rigs, clips from Meshy (text to motion for the two on two legs,
its animal library for the bear). The sources lie beside the project in Nachtwache-Modelle/farm_events.

  blender --background --factory-startup --python tools/blender_make_event_figures.py -- \
      --who fire|biped|bear|quad --from <farm_events> --out <folder> [--review <folder>]

Writes <name>.glb (clips, no materials) and <name>_diffuse.jpg, _normal.png, _roughness.png, _metallic.png, _glow.jpg
(what shines of it). The two on two legs take the steps of tools/blender_make_spiker2.py. Meshy's animal library did not
take the four-legged bioweapon's skeleton: it gets the bear's clips here, bone by bone (QUAD_FROM_BEAR).
(2026-12-14: for the two on four legs these clips looked crumpled; run tools/blender_beast_motions.py on the glb after
this, it replaces them all.)
"""
import bpy, sys, os, math
import numpy as np
from mathutils import Vector, Quaternion, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
source = open(os.path.join(HERE, "blender_make_spiker2.py"), encoding="utf-8").read()
exec(source[:source.rindex("\nmain()")], globals())
WHO = OPT["who"]
NAME = {"fire": "fire_zombie", "biped": "bio_brute", "bear": "zombie_bear", "quad": "bio_beast"}[WHO]
TRIS = {"fire": 14000, "biped": 28000, "bear": 32000, "quad": 28000}[WHO]
SRC = os.path.join(OPT["from"], WHO)
OUT = os.path.join(OPT["out"], NAME)
# clip -> [(frame at 30 a second in Meshy's motion, second in the game)]; none: as it is.
TWO_LEGS = {
    "fire": {"idle": None, "walk": None, "run": None,
             "attack": [(0, 0.0), (16, 0.34), (45, 0.85), (74, 1.3)],
             "death_forward": [(0, 0.0), (20, 0.4), (40, 0.8), (54, 1.0), (66, 1.35), (80, 1.8), (100, 2.3)]},
    "biped": {"idle": None, "walk": None, "run": None,
              "slash": [(0, 0.0), (16, 0.36), (41, 0.95), (74, 1.5)],
              "smash": [(0, 0.0), (10, 0.35), (20, 0.7), (30, 0.95), (55, 1.4), (89, 2.1)],
              "roar": [(0, 0.0), (104, 2.9)],
              "death_forward": [(0, 0.0), (40, 0.7), (66, 1.3), (80, 1.7), (110, 2.4)]},
}
BACK = {"attack": 0.4, "slash": 0.4, "smash": 0.5, "roar": 0.4}
# The bioweapon's bone <- the bear's. Limbs are brought into the bear's line first, the trunk only turns as much.
TRUNK = {"joint_01": "root", "joint_02": "spine_06", "joint_04": "spine_07", "joint_03": "hips", "joint_13": "hips",
         "joint_12": "spine2", "joint_11": "spine_03", "joint_27": "neck1", "joint_26": "neck1", "joint_25": "neck1",
         "joint_24": "head", "joint_51": "jaw_01", "joint_50": "jaw_01"}
LEGS = {"L": (["joint_32", "joint_31", "joint_30", "joint_29", "joint_28"], ["clavicle.L", "frontUpr.L", "frontLwr.L", "frontHorselink.L", "frontToe.L"]),
        "R": (["joint_37", "joint_36", "joint_35", "joint_34", "joint_33"], ["clavicle.R", "frontUpr.R", "frontLwr.R", "frontHorselink.R", "frontToe.R"]),
        "l": (["joint_23", "joint_22", "joint_21", "joint_20", "joint_19"], ["rearLeg.L_01", "rearLwr.L", "rearHorselink.L", "rearFoot.L", "rearToe.L"]),
        "r": (["joint_18", "joint_17", "joint_16", "joint_15", "joint_14"], ["rearLeg.R_01", "rearLwr.R", "rearHorselink.R", "rearFoot.R", "rearToe.R"])}
TAIL = ["joint_10", "joint_09", "joint_08", "joint_07", "joint_06", "joint_05"]


def drop_bones(arm, body):
    extra = {b.name: b.parent.name for b in arm.data.bones
             if plain(b.name) == "headfront" or plain(b.name).startswith("Bone_") or plain(b.name).endswith("HandMiddle4")}
    for name, parent in extra.items():
        group = body.vertex_groups.get(name)
        if group is None:
            continue
        to = body.vertex_groups.get(parent) or body.vertex_groups.new(name=parent)
        for v in body.data.vertices:
            for g in v.groups:
                if g.group == group.index and g.weight > 0.0:
                    to.add([v.index], g.weight, "ADD")
                    break
        body.vertex_groups.remove(group)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name in extra:
        arm.data.edit_bones.remove(arm.data.edit_bones[name])
    bpy.ops.object.mode_set(mode="OBJECT")


def slim(body):
    have = sum(len(p.vertices) - 2 for p in body.data.polygons)
    mod = body.modifiers.new("slim", "DECIMATE")
    mod.ratio = min(1.0, TRIS / have)
    while body.modifiers[0] != mod:
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.modifier_move_up(modifier="slim")
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.modifier_apply(modifier="slim")
    log("triangles", have, "->", sum(len(p.vertices) - 2 for p in body.data.polygons))


def glow(body):
    """Embers (fire zombie) and blisters (bioweapons) as a map of their own, taken from the colours of the skin."""
    if WHO == "bear":
        return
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
    if WHO == "fire":
        mask = np.clip((r - b - 0.1) / 0.2, 0, 1) * np.clip((r - 1.25 * g) / 0.1, 0, 1)
    else:
        mask = np.clip((np.minimum(r, g) - 1.5 * b - 0.06) / 0.18, 0, 1) * np.clip((g - 0.22) / 0.2, 0, 1) * np.clip((g - 0.72 * r) / 0.1, 0, 1)
    out = np.ones((1024, 1024, 4), np.float32)
    out[..., :3] = np.clip(px[..., :3] * mask[..., None] * 1.3, 0, 1)
    new = bpy.data.images.new("glow", 1024, 1024, alpha=False)
    new.pixels.foreach_set(out.ravel())
    new.filepath_raw, new.file_format = OUT + "_glow.jpg", "JPEG"
    new.save()
    log("glow share %.4f" % float((mask > 0.5).mean()))


# ---------------------------------------------------------------- four legs

def poses(arm, act):
    """Per frame {bone: matrix in the world}."""
    ad = arm.animation_data or arm.animation_data_create()
    for tr in ad.nla_tracks:
        tr.mute = True
    ad.action = act
    ad.action_slot = act.slots[0]
    out = []
    first, last = act.frame_range
    for i in range(int(round(last - first)) + 1):
        bpy.context.scene.frame_set(int(first) + i)
        out.append({pb.name: arm.matrix_world @ pb.matrix for pb in arm.pose.bones})
    ad.action = None
    return out


def blend(a, b, w):
    return {k: Matrix.LocRotScale(a[k].translation.lerp(b[k].translation, w), a[k].to_quaternion().slerp(b[k].to_quaternion(), w), None) for k in a}


def timed(frames, points):
    out = []
    for i in range(int(round(points[-1][1] * FPS)) + 1):
        at = float(np.interp(i / FPS, [p[1] for p in points], [p[0] for p in points]))
        a = min(int(at), len(frames) - 1)
        out.append(blend(frames[a], frames[min(a + 1, len(frames) - 1)], at - int(at)))
    return out


def still(frames, bone, whole):
    """Keeps it over its place (the game moves it): the run and the walk lose their even way, a blow all of it."""
    n = len(frames) - 1
    way = frames[-1][bone].translation - frames[0][bone].translation
    way.z = 0.0
    speed = way.length * FPS / max(1, n)
    for i, f in enumerate(frames):
        off = way * (i / n)
        if whole:
            off = f[bone].translation - frames[0][bone].translation
            off.z = 0.0
        for k in f:
            f[k].translation -= off
    return speed


def to_quad(frames, bear_rest, rest, name):
    """The bear's poses on the bioweapon's bones; the tail swings by itself."""
    fix = {}
    for own, theirs in LEGS.values():
        for i, b in enumerate(own):
            fix[b] = Quaternion()
            if 0 < i < 4:
                a = (rest[own[i + 1]].translation - rest[b].translation).normalized()
                c = (bear_rest[theirs[i + 1]].translation - bear_rest[theirs[i]].translation).normalized()
                fix[b] = Quaternion().slerp(a.rotation_difference(c), 0.6)
    pairs = dict(TRUNK)
    for own, theirs in LEGS.values():
        pairs.update(zip(own, theirs))
    out = []
    n = len(frames) - 1
    for f, pose in enumerate(frames):
        turns = {}
        for b, theirs in pairs.items():
            turns[b] = pose[theirs].to_quaternion() @ bear_rest[theirs].to_quaternion().inverted() @ fix.get(b, Quaternion()) @ rest[b].to_quaternion()
        beat = f / n * math.tau * {"idle": 1, "walk": 1, "run": 1}.get(name, 2)
        for i, b in enumerate(TAIL):
            swing = Quaternion((0, 0, 1), math.sin(beat - i * 0.7) * (0.05 + 0.05 * i)) @ Quaternion((1, 0, 0), math.cos(beat * 2 - i * 0.5) * 0.03 * (1 + i))
            turns[b] = swing @ turns["joint_02"] @ rest["joint_02"].to_quaternion().inverted() @ rest[b].to_quaternion()
        at = rest["joint_01"].translation + (pose["root"].translation - bear_rest["root"].translation) * 0.95
        out.append((turns, at))
    return out


def put(arm, name, frames, root):
    """frames: [({bone: turn in the world}, place of the root bone)] or, for the bear, [{bone: matrix}]."""
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    (arm.animation_data or arm.animation_data_create()).action = act
    inv = arm.matrix_world.inverted()
    bones = sorted(arm.pose.bones, key=lambda pb: len(pb.parent_recursive))
    last = {}
    for f, frame in enumerate(frames):
        done = {}
        full = isinstance(frame, dict)
        for pb in bones:
            b, rest = pb.name, pb.bone.matrix_local
            base = done[pb.parent.name] @ (pb.parent.bone.matrix_local.inverted() @ rest) if pb.parent else rest.copy()
            if full:
                now = inv @ frame[b]
                now = Matrix.LocRotScale(now.translation, now.to_quaternion(), None)
            elif b in frame[0]:
                now = Matrix.LocRotScale(inv @ frame[1] if b == root else base.translation, inv.to_quaternion() @ frame[0][b], None)
            else:
                now = base
            done[b] = now
            local = base.inverted() @ now
            q = local.to_quaternion()
            if b in last and q.dot(last[b]) < 0:
                q.negate()
            last[b] = q
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=f)
            if full or b == root:
                pb.location = local.translation
                pb.keyframe_insert("location", frame=f)
    return act


def soles(arm, body, act, n):
    """Per frame the lowest point of the front half and of the back half, and where those are."""
    arm.animation_data.action = act
    arm.animation_data.action_slot = act.slots[0]
    out = []
    for f in range(n):
        bpy.context.scene.frame_set(f)
        eo = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
        me = eo.to_mesh()
        co = np.empty(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get("co", co)
        m = np.array(eo.matrix_world)
        co = co.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]
        eo.to_mesh_clear()
        mid = 0.12
        front, back = co[co[:, 1] < mid], co[co[:, 1] >= mid]
        a, b = front[front[:, 2].argmin()], back[back[:, 2].argmin()]
        out.append((a[1], a[2], b[1], b[2]))
    return np.array(out)


def on_floor(arm, body, frames, act, name, root):
    """Tilts the whole figure until fore and hind paws stand on one floor, and puts them there."""
    s = soles(arm, body, act, len(frames))
    n = len(s)
    fall = name.startswith("death")
    pitch, lift = np.zeros(n), np.zeros(n)
    if not fall:
        # the low points over the clip are its steps
        fy, fz = s[:, 0].mean(), np.percentile(s[:, 1], 15)
        by, bz = s[:, 2].mean(), np.percentile(s[:, 3], 15)
        # (in a gallop the halves share paws: only so much is trusted)
        pitch[:] = np.clip(math.atan2(fz - bz, by - fy), -0.07, 0.07)
        if name in ("swipe", "pounce", "roar"):
            pitch[:] = 0.0
            low = np.minimum(s[:, 1], s[:, 3])
            lift[:] = [-low[max(0, i - 3):i + 4].mean() for i in range(n)]
        log("  %s: front %.3f back %.3f pitch %.1f deg" % (name, fz, bz, math.degrees(pitch[0])))
    else:
        low = np.minimum(s[:, 1], s[:, 3])
        lift[:] = [max(-low[max(0, i - 2):i + 3].min() * 0.5 - low[i] * 0.5, -low[i]) for i in range(n)]
    out = []
    for i, frame in enumerate(frames):
        turn = Matrix.Translation(Vector((0, 0, lift[i]))) @ Matrix.Translation(Vector((0, 0.12, 0))) @ Matrix.Rotation(pitch[i], 4, "X") @ Matrix.Translation(Vector((0, -0.12, 0)))
        if isinstance(frame, dict):
            out.append({k: turn @ m for k, m in frame.items()})
        else:
            out.append(({k: turn.to_quaternion() @ q for k, q in frame[0].items()}, turn @ frame[1]))
    if not fall and pitch[0] != 0.0:
        raw = put(arm, name + "_tilt", out, root)
        t = soles(arm, body, raw, n)
        bpy.data.actions.remove(raw)
        up = -float(np.percentile(np.minimum(t[:, 1], t[:, 3]), 15))
        for frame in out:
            if isinstance(frame, dict):
                for m in frame.values():
                    m.translation.z += up
        if not isinstance(out[0], dict):
            out = [(q, h + Vector((0, 0, up))) for q, h in out]
    return out


def four_legs(arm, body):
    bear_arm = arm
    if WHO == "quad":
        bear_arm, _, _ = load(os.path.join(OPT["from"], "bear", "rig.glb"))
    bear_rest = {b.name: bear_arm.matrix_world @ b.matrix_local for b in bear_arm.data.bones}
    rest = {b.name: arm.matrix_world @ b.matrix_local for b in arm.data.bones}
    root = "joint_01" if WHO == "quad" else "root"

    def clips(file):
        m_arm, _, acts = load(os.path.join(OPT["from"], "bear", file + ".glb"))
        return {a.name.split("leopard_")[-1].split("_purebind")[0].split(".")[0]: poses(m_arm, a) for a in acts}

    raw = {}
    for file in ("idle", "walk", "run", "pounce", "death", "roar"):
        found = clips(file)
        log(file, {k: len(v) for k, v in found.items()})
        if file == "roar":
            part = {k: v for k, v in found.items()}
            start = [v for k, v in part.items() if "start" in k][0]
            loop = [v for k, v in part.items() if "loop" in k][0]
            end = [v for k, v in part.items() if "end" in k][0]
            # it rears up and brings the paw down
            whole = start + end[1:]
            raw["swipe"] = timed(whole, [(0, 0.0), (7, 0.22), (len(start) - 1, 0.6), (len(whole) - 1, 1.25)])
            whole = start + loop[1:] + end[1:]
            raw["roar"] = timed(whole, [(0, 0.0), (len(start), 0.8), (len(start) + len(loop) - 1, 1.9), (len(whole) - 1, 2.6)])
        elif file == "pounce":
            first = list(found.values())[0]
            raw["pounce"] = timed(first[:30], [(0, 0.0), (9, 0.35), (25, 0.85)])
        elif file == "death":
            raw["death_side"] = list(found.values())[0]
        else:
            raw[file] = list(found.values())[0]
    made = []
    for name, frames in raw.items():
        bone = "root"
        if name in ("walk", "run", "swipe", "pounce", "roar"):
            speed = still(frames, bone, name not in ("walk", "run"))
            log(name, len(frames), "frames, own speed %.2f" % speed)
        if WHO == "quad":
            frames = to_quad(frames, bear_rest, rest, name)
        tmp = put(arm, name + "_raw", frames, root)
        frames = on_floor(arm, body, frames, tmp, name, root)
        bpy.data.actions.remove(tmp)
        made.append((put(arm, "new_" + name, frames, root), name))
    return made


def two_legs(arm, body):
    rest = rest_of(arm)
    made = []
    for name, times in TWO_LEGS[WHO].items():
        m_arm, _, acts = load(os.path.join(SRC, name.replace("_forward", "") + ".glb"))
        frames = carry(sample(m_arm, acts[0]), rest_of(m_arm), rest)
        if times:
            frames = retime(frames, times)
        if name in BACK:
            frames = bring_home(frames, BACK[name])
        if name in GAITS:
            frames, speed = on_the_spot(frames, rest)
            frames = loop_cut(frames, 14 if name == "run" else 24)
            log(name, "ground speed %.2f m/s" % speed)
        elif name in LOOPS:
            frames = loop_cut(frames, 60)
        raw = write(arm, name + "_raw", frames)
        # (A blow that reaches into the ground must not lift the feet off it.)
        if name in BACK:
            lift = -float(np.percentile(heights(arm, body, raw, len(frames)), 75))
            frames = [(t, h + Vector((0, 0, lift))) for t, h in frames]
        else:
            frames = settle(arm, body, name, frames, raw)
        bpy.data.actions.remove(raw)
        made.append((write(arm, "new_" + name, frames), name))
    return made


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    arm, body, _ = load(os.path.join(SRC, "rig1.glb" if WHO == "quad" else "rig.glb"))
    OPT["maps"] = OUT + "_"
    maps(body)
    glow(body)
    if WHO in ("fire", "biped"):
        drop_bones(arm, body)
    slim(body)
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    made = two_legs(arm, body) if WHO in ("fire", "biped") else four_legs(arm, body)
    keep = {a for a, _ in made}
    for o in list(bpy.data.objects):
        if o not in (arm, body):
            bpy.data.objects.remove(o)
    for a in list(bpy.data.actions):
        if a not in keep:
            bpy.data.actions.remove(a)
    for a, name in made:
        a.name = name
    if OPT.get("review"):
        review(arm, body, [a for a, _ in made])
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
