class_name BeastVisual
extends RipperVisual
## The big ones on four legs from the farm's events (FarmEvents): the zombie bear and the
## four-legged bioweapon. Their figures came out of Meshy after Henry's pictures, each with a
## skeleton of its own; the clips (idle, walk, run, pounce, swipe, roar, death_side) were
## made by tools/blender_beast_motions.py. They are RipperVisuals so that
## everything that asks "has it arms to lose?" answers as it does for the hound.

## size: scale of the figure. walk, run: ground speed in m/s the clips are made for, before
## that scale. strike: when the paw lands in "swipe". body: [bone, radius] of the hit zones.
const LOOKS := {
	"zombie_bear": {
		"scene": "res://assets/models/zombie_bear.glb", "maps": "res://assets/models/zombie_bear_", "glow": 0.0, "size": 1.5,
		"walk": 0.8, "run": 4.0, "strike": 0.7, "head": "head", "spine": ["spine_06", "spine2", "chest"],
		"body": [["chest", 0.5], ["hips", 0.48]]
	},
	"bio_beast": {
		"scene": "res://assets/models/bio_beast.glb", "maps": "res://assets/models/bio_beast_", "glow": 2.2, "size": 1.35,
		"walk": 0.8, "run": 4.0, "strike": 0.7, "head": "joint_24", "spine": ["joint_12", "joint_13", "joint_11"],
		"body": [["joint_11", 0.4], ["joint_01", 0.38]]
	}
}

static var figures: Dictionary = {}
static var skins: Dictionary = {}

var look: Dictionary
var body_bones: Array[int] = []

static func figure(which: String) -> PackedScene:
	if not figures.has(which):
		figures[which] = load(str(LOOKS[which].scene))
	return figures[which]

static func skin(which: String) -> StandardMaterial3D:
	if skins.has(which):
		return skins[which]
	var prefix: String = LOOKS[which].maps
	var made := StandardMaterial3D.new()
	made.albedo_texture = load(prefix + "diffuse.jpg")
	made.normal_enabled = true
	made.normal_texture = load(prefix + "normal.png")
	made.roughness_texture = load(prefix + "roughness.png")
	made.metallic = 0.1
	made.metallic_texture = load(prefix + "metallic.png")
	if float(LOOKS[which].glow) > 0.0:
		made.emission_enabled = true
		made.emission = Color.BLACK
		made.emission_texture = load(prefix + "glow.jpg")
		made.emission_energy_multiplier = float(LOOKS[which].glow)
	skins[which] = made
	return made

func _ready() -> void:
	look = LOOKS[kind]
	holder = Node3D.new()
	holder.name = "Model"
	# The figure faces +Z; characters in this game face -Z.
	holder.rotation.y = PI
	holder.scale = Vector3.ONE * float(look.size)
	add_child(holder)
	var imported := figure(kind).instantiate() as Node3D
	holder.add_child(imported)
	skeleton = _find(imported, "Skeleton3D") as Skeleton3D
	mesh_instance = _find(imported, "MeshInstance3D") as MeshInstance3D
	mesh_instance.material_override = skin(kind)
	# (The clips carry the body out of the box it was measured in.)
	mesh_instance.extra_cull_margin = 2.0
	player = _find(imported, "AnimationPlayer") as AnimationPlayer
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in ["idle", "walk", "run"]:
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	head_bone = skeleton.find_bone(str(look.head))
	for bone_name: String in look.spine:
		spine_bones.append(skeleton.find_bone(bone_name))
	for part: Array in look.body:
		body_bones.append(skeleton.find_bone(str(part[0])))
	eyes = Node3D.new()
	add_child(eyes)
	phase = randf() * TAU
	player.play("idle")
	player.seek(randf() * player.current_animation_length, true)

## The hit zones of chest and haunches: how wide they are, and where they are now.
func body_radii() -> Array:
	return (look.body as Array).map(func(part: Array) -> float: return float(part[1]))

func body_point(index: int) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(body_bones[index]).origin

func animate(delta: float, speed: float) -> void:
	clock += delta
	flinch = maxf(0.0, flinch - delta * 5.0)
	travel = 0.0
	if dying:
		death_time += delta
	elif busy_left > 0.0:
		busy_left -= delta
		if busy_left <= 0.0:
			state = "move"
			gait = ""
	if state == "move" and not dying:
		var paced := speed / float(look.size)
		var wanted := "idle"
		var rate := 1.0
		if paced > 1.6:
			wanted = "run"
			rate = clampf(paced / float(look.run), 0.55, 1.5)
		elif paced > 0.12:
			wanted = "walk"
			rate = clampf(paced / float(look.walk), 0.6, 2.2)
		if wanted != gait:
			gait = wanted
			player.play(wanted, 0.18)
		player.speed_scale = rate
		phase += TAU * rate * delta / maxf(0.1, player.current_animation_length)
	_unnudge()
	player.advance(delta)
	if flinch > 0.01:
		# A bullet knocks the body sideways for a moment (much less than the hound's).
		for bone in spine_bones:
			_nudge(bone, Vector3(0.05 * flinch, flinch_side * 0.14 * flinch, flinch_side * 0.05 * flinch) / spine_bones.size())

func pick_attack() -> String:
	return "swipe"

## The paw lands when the blow does.
func attack(duration: float, strike_at: float = 0.6, _clip_name: String = "") -> String:
	if dying:
		return ""
	_begin("swipe", 0.1, float(look.strike) / maxf(0.1, strike_at), 0.0, duration, "attack")
	return "swipe"

## Nothing knocks them off their feet: they only flinch.
func stagger(_heavy: bool, _clip_name: String = "") -> float:
	flinch = 1.0
	return 0.0

func scream(_clip_name: String = "roar") -> float:
	if dying:
		return 0.0
	_begin("roar", 0.18, 1.25, 0.0, 1.95, "scream")
	return busy_left

func pick_death(_forward: bool, _headshot: bool = false, _side: float = 0.0, _hard: bool = false) -> String:
	return "death_side"
