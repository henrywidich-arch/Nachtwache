"""(v0.95, Henry) The new shark of the shark pool: his Meshy model with its own skeleton and swimming clips
(base.glb: 1 million faces, no pictures) and the same model with its pictures (base_basic_pbr.glb, no skeleton).
This takes the rigged one, gives it the pictures of the other (both share their UVs), reduces it to a body the game
can carry, renames the bones the game looks for (head, jaw, spine1..3), keeps the clips that fit and names them as
SharkVisual plays them, and makes in Blender what Meshy did not give: the attacks (bite, lunge) and the death.

  blender --background --factory-startup --python tools/blender_prepare_shark3.py -- \\
      --rig <dir>/base.glb --skin <dir>/base_basic_pbr.glb --out assets/models/shark3.glb [--faces 26000] [--length 3.8]

The animal looks along -Y in Blender (+Z in the game's file), its left is +X, up +Z. The finished model's origin lies
on the body's axis (the game holds it at the depth it swims at).
"""
import bpy, sys, math
from mathutils import Vector, Euler, Quaternion

OPT = {"rig": None, "skin": None, "out": None, "faces": "26000", "length": "3.8", "review": None}
FPS = 30
# Meshy's clips -> what the game calls them (measured: tail beats, jaw, root motion).
KEEP = {"fish_000000": "swim", "fish_000004": "swim_fast", "fish_000003": "turn_l", "fish_000010": "thrash"}
RENAME = {"Head": "head", "Jaw": "jaw", "Spine1": "spine1", "Spine2": "spine2", "Spine3": "spine3", "Hips": "root"}


def log(*a):
    print("[shark3]", *a)
    sys.stdout.flush()


def parse():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for i in range(0, len(argv) - 1):
        k = argv[i].lstrip("-")
        if k in OPT:
            OPT[k] = argv[i + 1]


def fcurves_of(action):
    """Every F-curve of an action (layered actions of Blender 4.4+ and old ones)."""
    out = []
    if hasattr(action, "layers"):
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    out.extend(bag.fcurves)
    if hasattr(action, "fcurves"):
        out.extend(action.fcurves)
    return out


def main():
    parse()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=OPT["rig"])
    arm = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"][0]
    body = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.parent == arm][0]
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH" and o != body:
            bpy.data.objects.remove(o, do_unlink=True)
    log("rig", len(body.data.polygons), "faces, uv layers", len(body.data.uv_layers))
    # --- the pictures of the other file
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=OPT["skin"])
    skin_objs = [o for o in bpy.data.objects if o not in before]
    skin_mesh = [o for o in skin_objs if o.type == "MESH"][0]
    skin = skin_mesh.data.materials[0]
    body.data.materials.clear()
    body.data.materials.append(skin)
    for o in skin_objs:
        bpy.data.objects.remove(o, do_unlink=True)
    for node in skin.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image:
            img = node.image
            size = 1024 if "diffuse" in img.name or "normal" in img.name else 512
            if img.size[0] > size:
                img.scale(size, size)
            log("picture", img.name, img.size[:])
    # --- fewer faces (the decimation keeps UVs and weights)
    ratio = min(1.0, float(OPT["faces"]) / max(1, len(body.data.polygons)))
    bpy.context.view_layer.objects.active = body
    dec = body.modifiers.new("dec", "DECIMATE")
    dec.ratio = ratio
    while body.modifiers.find("dec") > 0:
        bpy.ops.object.modifier_move_up(modifier="dec")
    bpy.ops.object.modifier_apply(modifier="dec")
    log("reduced to", len(body.data.polygons), "faces")
    # --- the bones the game looks for (and the clips' paths with them)
    for action in bpy.data.actions:
        for curve in fcurves_of(action):
            for old, new in RENAME.items():
                key = 'pose.bones["%s"]' % old
                if key in curve.data_path:
                    curve.data_path = curve.data_path.replace(key, 'pose.bones["%s"]' % new)
    for old, new in RENAME.items():
        if old in arm.data.bones:
            arm.data.bones[old].name = new
    for group in body.vertex_groups:
        if group.name in RENAME:
            group.name = RENAME[group.name]
    # --- size and origin: as long as the game wants, its axis on the origin
    bpy.context.view_layer.update()
    corners = [body.matrix_world @ Vector(c) for c in body.bound_box]
    long = max(c.y for c in corners) - min(c.y for c in corners)
    axis_z = (arm.matrix_world @ arm.data.bones["root"].head_local).z
    scale = float(OPT["length"]) / long
    arm.scale = (scale, scale, scale)
    arm.location = (0, 0, -axis_z * scale)
    log("length %.2f m -> %.2f m (x%.3f), axis at %.3f" % (long, long * scale, scale, axis_z))
    # --- the clips: keep and name those that fit, root motion of the thrash taken out
    for action in list(bpy.data.actions):
        if action.name in KEEP:
            action.name = KEEP[action.name]
            if action.name == "thrash":
                for curve in fcurves_of(action):
                    if curve.data_path == 'pose.bones["root"].location':
                        first = curve.keyframe_points[0].co[1] if len(curve.keyframe_points) else 0.0
                        for point in curve.keyframe_points:
                            point.co[1] = first
                            point.handle_left[1] = first
                            point.handle_right[1] = first
        else:
            bpy.data.actions.remove(action)
    turn = bpy.data.actions["turn_l"].copy()
    turn.name = "turn_r"
    _authored(arm)
    # --- every clip as a track of its own, so that all of them are written
    arm.animation_data_create()
    arm.animation_data.action = None
    for action in bpy.data.actions:
        track = arm.animation_data.nla_tracks.new()
        track.name = action.name
        track.strips.new(action.name, int(action.frame_range[0]), action)
        track.mute = True
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=OPT["out"], export_format="GLB", use_selection=True, export_animations=True,
                              export_animation_mode="NLA_TRACKS", export_image_format="JPEG", export_jpeg_quality=86,
                              export_apply=False, export_skins=True, export_yup=True)
    log("written", OPT["out"], [a.name for a in bpy.data.actions])


def _sign(arm, bone, axis, probe, want_down):
    """Which way to turn `bone` about its own `axis` so that the tail of `probe` goes down (or up)."""
    pose = arm.pose.bones[bone]
    pose.rotation_mode = "XYZ"
    base = (arm.matrix_world @ arm.pose.bones[probe].tail).z
    rot = [0.0, 0.0, 0.0]
    rot[axis] = 0.3
    pose.rotation_euler = rot
    bpy.context.view_layer.update()
    moved = (arm.matrix_world @ arm.pose.bones[probe].tail).z - base
    pose.rotation_euler = (0, 0, 0)
    bpy.context.view_layer.update()
    return 1.0 if (moved < 0) == want_down else -1.0


def _authored(arm):
    """The clips Meshy did not make: bite, lunge and death, keyed on the pose bones by hand."""
    bpy.context.view_layer.objects.active = arm
    for pose in arm.pose.bones:
        pose.rotation_mode = "XYZ"
    jaw = _sign(arm, "jaw", 0, "jaw", True)
    lift = _sign(arm, "head", 0, "head", False)
    tails = [b for b in ["Tail1", "Tail2", "Tail3", "Tail4", "Tail5", "Tail6"] if b in arm.pose.bones]
    spines = [b for b in ["spine1", "spine2", "spine3"] if b in arm.pose.bones]

    def clip(name, keys, length):
        # keys: {frame: {bone: (x, y, z) in degrees}}; bones not named in a key are at rest.
        action = bpy.data.actions.new(name)
        arm.animation_data_create()
        arm.animation_data.action = action
        bones = sorted({b for pose in keys.values() for b in pose})
        for frame in sorted(keys):
            for b in bones:
                angle = keys[frame].get(b, (0, 0, 0))
                pose = arm.pose.bones[b]
                pose.rotation_euler = Euler([math.radians(v) for v in angle], "XYZ")
                pose.keyframe_insert("rotation_euler", frame=frame)
        action.frame_range = (0, length)
        arm.animation_data.action = None
        return action

    # The bite: the head comes up, the jaws gape, snap shut; the tail kicks once (0.6 s).
    def bite_pose(open_deg, lift_deg, kick):
        pose = {"jaw": (jaw * open_deg, 0, 0), "head": (lift * lift_deg, 0, 0)}
        for i, t in enumerate(tails):
            pose[t] = (0, 0, kick * (i + 1) * 4.0)
        for s in spines:
            pose[s] = (lift * lift_deg * 0.25, 0, 0)
        return pose
    clip("bite", {0: bite_pose(4, 0, 0), 6: bite_pose(38, 14, 1.0), 10: bite_pose(42, 16, -0.6), 13: bite_pose(2, 4, -1.0), 18: bite_pose(4, 0, 0)}, 18)
    # The lunge: up out of the water, the body arched, jaws wide, snap at the top (1.1 s).
    def lunge_pose(open_deg, arch, kick):
        pose = {"jaw": (jaw * open_deg, 0, 0), "head": (lift * arch * 0.8, 0, 0)}
        for s in spines:
            pose[s] = (lift * arch * 0.35, 0, 0)
        for i, t in enumerate(tails):
            pose[t] = (-lift * arch * 0.18, 0, kick * (i + 1) * 3.5)
        return pose
    clip("lunge", {0: lunge_pose(6, 0, 0), 8: lunge_pose(30, 18, 1.0), 16: lunge_pose(46, 26, -1.0), 21: lunge_pose(46, 24, 1.0), 24: lunge_pose(0, 16, 0), 33: lunge_pose(6, 0, 0)}, 33)
    # The death: it rolls over on its back, the jaw sags, the tail goes slack (2 s; it stays there).
    rolls = {}
    for frame, roll, sag in [(0, 0, 4), (15, 70, 14), (30, 150, 20), (45, 178, 22), (60, 180, 22)]:
        pose = {"root": (0, roll, 0), "jaw": (jaw * sag, 0, 0)}
        for i, t in enumerate(tails):
            pose[t] = (0, 0, (i + 1) * 3.0 * (1.0 - frame / 60.0) * (1 if frame % 30 == 0 else -1))
        rolls[frame] = pose
    clip("death", rolls, 60)


main()
