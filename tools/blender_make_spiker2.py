"""The second look of the Spiker ("Stachler"): Henry's Meshy figure of 2026-12-12 with spines all over the body.

Takes his rigged file (10,000 triangles, Mixamo bone names, clips Running / Walking / Zombie_run), writes the maps
the game reads and one GLB with the clips the Spiker needs (SPIKER_CLIPS in scripts/infected_visual.gd, there with
the prefix "spk2_").

  blender --background --factory-startup --python tools/blender_make_spiker2.py -- \
      --src <rigged.glb> --old assets/models/spiker.glb --out assets/models/spiker2.glb \
      --maps assets/models/spiker2_ [--motions <folder>] [--review <folder>]

Where a clip comes from, first match wins:
  1. <motions>/<clip>.glb   a clip on any skeleton with the same bone names (Meshy text to motion)
  2. OWN                    a clip in his file
  3. the first Spiker's clip of that name, carried over (tools/blender_rig_spiker.py made it)
Gaits are put on the spot and cut to a loop; a fall is lifted wherever it would reach into the floor.
"""
import bpy, sys, os
import numpy as np
from mathutils import Vector, Quaternion, Matrix

FPS = 30
OWN = {"run": "Zombie_run"}
CLIPS = ["idle", "walk", "run", "slash", "slash_left", "lunge", "threat", "watch", "death_forward", "death_side", "flinch"]
LOOPS = {"idle", "walk", "run", "watch"}
GAITS = {"walk", "run"}
# Meshy's motions take their time. (frame in the motion, second in the clip): what lies between is played faster or
# slower, what lies outside is left out. HOME: from this second on the body is brought back to where it stood.
TIMES = {
    "slash": [(3, 0.0), (51, 1.6)],
    "lunge": [(0, 0.0), (33, 1.1)],
    "threat": [(0, 0.0), (15, 0.5), (57, 0.9), (84, 1.8), (105, 3.2), (119, 3.7)],
    "death_forward": [(0, 0.0), (12, 0.25), (33, 0.55), (87, 2.35)],
    "death_side": [(0, 0.0), (24, 0.5), (78, 2.3)],
    "flinch": [(0, 0.0), (24, 0.6), (45, 1.0)],
}
HOME = {"slash": 0.5, "lunge": 0.35, "flinch": 0.2}
# The left slash of text to motion spun him round with his back to his prey: the right one mirrored is used.
MIRRORED = {"slash_left": "slash"}
ARGS = sys.argv[sys.argv.index("--") + 1:]
OPT = {ARGS[i][2:]: ARGS[i + 1] for i in range(0, len(ARGS), 2)}
LIMBS = {"LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "RightArm": "RightForeArm", "RightForeArm": "RightHand",
         "LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "RightUpLeg": "RightLeg", "RightLeg": "RightFoot",
         "LeftFoot": "LeftToeBase", "RightFoot": "RightToeBase"}


def log(*a):
    print("[spiker2]", *a, flush=True)


def plain(name):
    return name.split(":")[-1]


def load(path):
    """Imports a GLB; returns its armature, its figure and its new actions."""
    had, had_acts = set(bpy.data.objects), set(bpy.data.actions)
    bpy.context.scene.render.fps = FPS
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(path))
    new = [o for o in bpy.data.objects if o not in had]
    arm = [o for o in new if o.type == "ARMATURE"][0]
    body = [o for o in new if o.type == "MESH" and o.find_armature() == arm]
    for o in new:
        if o != arm and o not in body:
            bpy.data.objects.remove(o)
    return arm, body[0] if body else None, [a for a in bpy.data.actions if a not in had_acts]


def drop_extras(arm, body):
    """Meshy's rig has nameless end bones (Bone_000 ...) besides the Mixamo ones. The game tells limbs apart by the
    shape of the bone tree and would take one for the spine: their weights go to the parent, the bones go."""
    extra = {b.name: b.parent.name for b in arm.data.bones if plain(b.name).startswith("Bone_")}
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
    log("extra bones dropped:", len(extra))


def rest_of(arm):
    return {plain(b.name): (arm.matrix_world @ b.matrix_local) for b in arm.data.bones}


def sample(arm, act):
    """Per frame: {bone: world turn}, place of the hips."""
    ad = arm.animation_data or arm.animation_data_create()
    for tr in ad.nla_tracks:
        tr.mute = True
    ad.action = act
    ad.action_slot = act.slots[0]
    out = []
    first, last = act.frame_range
    for f in range(int(round(last - first)) + 1):
        bpy.context.scene.frame_set(int(first) + f)
        turns = {plain(pb.name): (arm.matrix_world @ pb.matrix).to_quaternion() for pb in arm.pose.bones}
        hips = [pb for pb in arm.pose.bones if plain(pb.name) == "Hips"][0]
        out.append((turns, arm.matrix_world @ hips.head))
    ad.action = None
    return out


def carry(frames, src_rest, dst_rest):
    """The poses of one skeleton on another with the same bone names: each bone turns in the world as its model does,
    after its limb has been brought from its own rest direction to the model's."""
    fix = {}
    for b in dst_rest:
        if b not in src_rest:
            continue
        fix[b] = Quaternion()
        if b in LIMBS:
            a = (dst_rest[LIMBS[b]].translation - dst_rest[b].translation).normalized()
            c = (src_rest[LIMBS[b]].translation - src_rest[b].translation).normalized()
            fix[b] = a.rotation_difference(c)
    for side in ("Left", "Right"):
        for b in fix:
            if b.startswith(side + "Hand"):
                fix[b] = fix[side + "ForeArm"]

    def leg(r):
        return (r["LeftUpLeg"].translation - r["LeftLeg"].translation).length + (r["LeftLeg"].translation - r["LeftFoot"].translation).length

    scale = leg(dst_rest) / leg(src_rest)
    h_src, h_dst = src_rest["Hips"].translation, dst_rest["Hips"].translation
    out = []
    for turns, hips in frames:
        new = {}
        for b in fix:
            new[b] = turns[b] @ src_rest[b].to_quaternion().inverted() @ fix[b] @ dst_rest[b].to_quaternion()
        out.append((new, h_dst + (hips - h_src) * scale))
    log("  leg scale %.3f" % scale)
    return out


def on_the_spot(frames, dst_rest):
    """Takes the even travel out of a gait, turned so that it runs to -Y."""
    n = len(frames) - 1
    way = frames[-1][1] - frames[0][1]
    way.z = 0.0
    speed = way.length * FPS / n
    if speed < 0.3:
        return frames, 0.0
    turn = Vector((way.x, way.y, 0)).rotation_difference(Vector((0, -1, 0)))
    start, home = frames[0][1].copy(), dst_rest["Hips"].translation
    out = []
    for i, (turns, hips) in enumerate(frames):
        p = turn @ (hips - start - way * (i / n))
        out.append(({b: turn @ q for b, q in turns.items()}, Vector((home.x + p.x, home.y + p.y, hips.z))))
    mid = sum((p for _, p in out), Vector()) / len(out)
    for _, p in out:
        p.x += home.x - mid.x
        p.y += home.y - mid.y
    return out, speed


def loop_cut(frames, shortest):
    """The stretch whose two ends are most alike, its end eased into its start."""
    n = len(frames)
    keys = [k for k in frames[0][0] if "Hand" not in k]
    best = None
    for a in range(0, max(1, n - shortest)):
        for b in range(a + shortest, n):
            cost = sum(frames[a][0][k].rotation_difference(frames[b][0][k]).angle for k in keys)
            cost += 4.0 * (frames[a][1] - frames[b][1]).length
            # the way into it has to fit as well, not only the pose
            if b + 1 < n:
                cost += sum(frames[a + 1][0][k].rotation_difference(frames[b + 1][0][k]).angle for k in keys)
            else:
                cost *= 2.0
            cost /= 1.0 + 0.15 * (b - a) / shortest
            if best is None or cost < best[0]:
                best = (cost, a, b)
    cost, a, b = best
    part = frames[a:b + 1]
    ease = min(6, (b - a) // 3)
    out = []
    for i, (turns, hips) in enumerate(part):
        w = max(0.0, (i - (b - a - ease)) / ease)
        w = w * w * (3 - 2 * w)
        # What is left over between the ends is taken out bit by bit over the last frames.
        fixed = {}
        for k, q in turns.items():
            off = part[0][0][k] @ part[-1][0][k].inverted()
            if off.w < 0:
                off.negate()
            fixed[k] = Quaternion().slerp(off, w) @ q
        out.append((fixed, hips + (part[0][1] - part[-1][1]) * w))
    log("  loop: frames %d-%d, rest %.2f" % (a, b, cost))
    return out


def retime(frames, points):
    out = []
    for i in range(int(round(points[-1][1] * FPS)) + 1):
        t = i / FPS
        at = float(np.interp(t, [p[1] for p in points], [p[0] for p in points]))
        a = min(int(at), len(frames) - 1)
        b, w = min(a + 1, len(frames) - 1), at - int(at)
        out.append(({k: q.slerp(frames[b][0][k], w) for k, q in frames[a][0].items()}, frames[a][1].lerp(frames[b][1], w)))
    return out


def bring_home(frames, since):
    """Starts over its own place and is back there at the end, in a soft run from `since` on."""
    start, n = frames[0][1].copy(), len(frames) - 1
    way = frames[-1][1] - start
    out = []
    for i, (turns, hips) in enumerate(frames):
        w = min(1.0, max(0.0, (i / FPS - since) / (n / FPS - since)))
        w = w * w * (3 - 2 * w)
        out.append((turns, Vector((hips.x - way.x * w, hips.y - way.y * w, hips.z))))
    return out


def mirror(frames, rest):
    def other(b):
        return "Right" + b[4:] if b.startswith("Left") else "Left" + b[5:] if b.startswith("Right") else b

    out = []
    for turns, hips in frames:
        new = {}
        for b, q in turns.items():
            d = q @ rest[b].to_quaternion().inverted()
            new[other(b)] = Quaternion((d.w, d.x, -d.y, -d.z)) @ rest[other(b)].to_quaternion()
        out.append((new, Vector((2 * rest["Hips"].translation.x - hips.x, hips.y, hips.z))))
    return out


def write(arm, name, frames):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    ad = arm.animation_data or arm.animation_data_create()
    ad.action = act
    inv = arm.matrix_world.inverted()
    bones = sorted(arm.pose.bones, key=lambda pb: len(pb.parent_recursive))
    last = {}
    for f, (turns, hips) in enumerate(frames):
        done = {}
        for pb in bones:
            b = plain(pb.name)
            rest = pb.bone.matrix_local
            if pb.parent:
                base = done[pb.parent.name] @ (pb.parent.bone.matrix_local.inverted() @ rest)
            else:
                base = rest.copy()
            if b in turns:
                q = inv.to_quaternion() @ turns[b]
                at = inv @ hips if b == "Hips" else base.translation
                now = Matrix.LocRotScale(at, q, None)
            else:
                now = base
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


def heights(arm, body, act, n):
    arm.animation_data.action = act
    arm.animation_data.action_slot = act.slots[0]
    low = []
    for f in range(n):
        bpy.context.scene.frame_set(f)
        eo = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
        me = eo.to_mesh()
        co = np.empty(len(me.vertices) * 3, dtype=np.float32)
        me.vertices.foreach_get("co", co)
        m = np.array(eo.matrix_world)
        low.append(float((co.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3])[:, 2].min()))
        eo.to_mesh_clear()
    return low


def settle(arm, body, name, frames, act):
    """Puts the body on the floor: a fall frame by frame, everything else by one common height."""
    low = heights(arm, body, act, len(frames))
    n = len(low)
    if name.startswith("death"):
        wide = [max(-min(low[max(0, f - 3):f + 4]), -low[f]) for f in range(n)]
        lift = [sum(wide[max(0, f - 2):f + 3]) / len(wide[max(0, f - 2):f + 3]) for f in range(n)]
    else:
        lift = [-float(np.percentile(low, 20))] * n
    log("  floor: lowest %.3f, highest lift %.3f" % (min(low), max(lift, key=abs)))
    return [(t, h + Vector((0, 0, lift[i] + 0.003))) for i, (t, h) in enumerate(frames)]


def maps(body):
    """diffuse.jpg 2048, normal.png 1024, roughness.png and metallic.png 512 (glTF packs both in one map)."""
    prefix = os.path.abspath(OPT["maps"])
    tree = body.data.materials[0].node_tree

    def source(socket_name):
        node = [x for x in tree.nodes if x.type == "BSDF_PRINCIPLED"][0]
        stack = [node.inputs[socket_name]]
        while stack:
            s = stack.pop()
            for l in s.links:
                if l.from_node.type == "TEX_IMAGE":
                    return l.from_node.image
                stack += list(l.from_node.inputs)
        raise SystemExit("no map for " + socket_name)

    def save(img, channels, size, path, fmt, data):
        w, h = img.size
        img.colorspace_settings.name = "Non-Color" if data else "sRGB"
        px = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        f = max(1, w // size)
        size = w // f
        px = px.reshape(size, f, size, f, 4).mean(axis=(1, 3))
        out = np.ones((size, size, 4), dtype=np.float32)
        for i, c in enumerate(channels):
            out[..., i] = px[..., c]
        new = bpy.data.images.new("out", size, size, alpha=False)
        new.colorspace_settings.name = "Non-Color" if data else "sRGB"
        new.pixels.foreach_set(out.reshape(-1))
        new.filepath_raw, new.file_format = path, fmt
        new.save(quality=90)
        bpy.data.images.remove(new)
        log("map", os.path.basename(path), size)

    save(source("Base Color"), (0, 1, 2), 2048, prefix + "diffuse.jpg", "JPEG", False)
    save(source("Normal"), (0, 1, 2), 1024, prefix + "normal.png", "PNG", True)
    save(source("Roughness"), (1, 1, 1), 512, prefix + "roughness.png", "PNG", True)
    save(source("Metallic"), (2, 2, 2), 512, prefix + "metallic.png", "PNG", True)


def review(arm, body, acts):
    """One strip of eight frames for every clip."""
    out = os.path.abspath(OPT["review"])
    os.makedirs(out, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.render.resolution_x, sc.render.resolution_y = 300, 340
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.type, cam.data.ortho_scale = "ORTHO", 2.5
    sc.camera = cam
    cam.location = (5, -3.2, 1.0)
    cam.rotation_euler = (Vector((0, 0, 0.95)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    for act in acts:
        arm.animation_data.action = act
        arm.animation_data.action_slot = act.slots[0]
        n = int(act.frame_range[1])
        row = []
        for i in range(8):
            sc.frame_set(round(n * i / (8 if act.name in LOOPS else 7)))
            sc.render.filepath = os.path.join(out, "_f.png")
            bpy.ops.render.render(write_still=True)
            img = bpy.data.images.load(sc.render.filepath)
            px = np.empty(300 * 340 * 4, dtype=np.float32)
            img.pixels.foreach_get(px)
            row.append(px.reshape(340, 300, 4))
            bpy.data.images.remove(img)
        strip = np.concatenate(row, axis=1)
        img = bpy.data.images.new("strip", 2400, 340)
        img.pixels.foreach_set(strip.reshape(-1))
        img.filepath_raw, img.file_format = os.path.join(out, act.name + ".png"), "PNG"
        img.save()
        bpy.data.images.remove(img)
    os.remove(os.path.join(out, "_f.png"))
    bpy.data.objects.remove(cam)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    arm, body, own = load(OPT["src"])
    if OPT.get("maps"):
        maps(body)
    drop_extras(arm, body)
    rest = rest_of(arm)
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    old_arm, _, old = load(OPT["old"])
    old_rest = rest_of(old_arm)
    made = []
    for name in CLIPS:
        motion = os.path.join(OPT["motions"], MIRRORED.get(name, name) + ".glb") if OPT.get("motions") else ""
        if motion and os.path.exists(motion):
            m_arm, _, m_acts = load(motion)
            frames = carry(sample(m_arm, m_acts[0]), rest_of(m_arm), rest)
            where = "motion"
            source = MIRRORED.get(name, name)
            if source in TIMES:
                frames = retime(frames, TIMES[source])
            if source in HOME:
                frames = bring_home(frames, HOME[source])
            if name in MIRRORED:
                frames = mirror(frames, rest)
        elif name in OWN:
            frames = carry(sample(arm, [a for a in own if a.name.startswith(OWN[name])][0]), rest, rest)
            where = "his file"
        else:
            found = [a for a in old if a.name.split(".")[0] == name]
            if not found:
                continue
            frames = carry(sample(old_arm, found[0]), old_rest, rest)
            where = "first Spiker"
        log(name, "from", where, len(frames), "frames")
        if name in GAITS and where != "first Spiker":
            frames, speed = on_the_spot(frames, rest)
            frames = loop_cut(frames, 12 if name == "run" else 24)
            log("  ground speed %.2f m/s" % speed)
        elif name in LOOPS and where != "first Spiker":
            frames = loop_cut(frames, 60)
        raw = write(arm, name + "_raw", frames)
        frames = settle(arm, body, name, frames, raw)
        bpy.data.actions.remove(raw)
        made.append((write(arm, "new_" + name, frames), name))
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
    body.name = body.data.name = "spiker2"
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(OPT["out"]), export_format="GLB", use_selection=True, export_materials="NONE",
                              export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True, export_frame_range=False,
                              export_influence_nb=4, export_optimize_animation_size=True, export_optimize_animation_keep_anim_armature=True)
    log("done", ", ".join("%s %.2fs" % (a.name, a.frame_range[1] / FPS) for a, _ in made), "%.2f MB" % (os.path.getsize(OPT["out"]) / 1e6))


main()
