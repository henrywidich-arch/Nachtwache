class_name MonkeyVisual
extends InfectedVisual
## The body of a jungle monkey (Monkey): the small macaque that leaps at one, the one with
## the red face that throws, and the big ape. Until there are real models it is built of
## simple rounded pieces and moved by hand (a gallop on all fours, standing up to strike,
## the leap, falling over); the eyes glow red, they are not healthy animals.
##
## A real model replaces the pieces by itself: put `assets/models/monkeys/<look>.glb`
## (looks: monkey, monkey_red, ape) into the project, with an AnimationPlayer whose clips
## are called idle, walk, run, jump, attack, throw, hit, scream and death - or have such a
## word in their names, as Meshy's do ("Armature|Running"); see _clip_named. Missing ones
## are left out, the nearest one is used. The model faces +Z or -Z (see GLB_FACES), its feet
## stand at its origin, and it is one metre a unit. The game sizes it to the look's
## height (LOOKS.tall).

## How a look is built: its fur, the face, the size (scale of the whole), how long its arms
## are next to the small one's, how much its back leans up at the front, its height in
## the game (metres, for a real model), and the colour of the eyes.
const LOOKS := {
	"monkey": {"fur": Color(0.36, 0.27, 0.19), "belly": Color(0.55, 0.45, 0.33), "face": Color(0.62, 0.42, 0.36), "scale": 1.0, "arms": 1.0, "lean": 0.0, "tall": 0.75, "eye": Color(1.0, 0.18, 0.08), "tail": 1.0},
	"monkey_red": {"fur": Color(0.52, 0.36, 0.2), "belly": Color(0.66, 0.52, 0.34), "face": Color(0.78, 0.2, 0.16), "scale": 1.08, "arms": 1.05, "lean": 0.05, "tall": 0.8, "eye": Color(1.0, 0.55, 0.05), "tail": 0.8},
	"ape": {"fur": Color(0.12, 0.11, 0.11), "belly": Color(0.2, 0.19, 0.19), "face": Color(0.16, 0.14, 0.14), "scale": 1.85, "arms": 1.32, "lean": 0.32, "tall": 1.7, "eye": Color(1.0, 0.1, 0.05), "tail": 0.0, "silver": Color(0.36, 0.36, 0.37)}
}
const GLB_FOLDER := "res://assets/models/monkeys/"
## Which way a real model looks along its own axis: 1 for +Z (Meshy's usual), -1 for -Z.
const GLB_FACES := 1.0

var look: Dictionary
var built := false
var size := 1.0
## The pieces that move.
var body: Node3D
var head: Node3D
var jaw: Node3D
var tail_root: Node3D
var tail_parts: Array[Node3D] = []
var arms: Array = []
var legs: Array = []
var head_ball: MeshInstance3D
var neck_mark: Node3D
var arm_marks: Array[Node3D] = []
## 0 on all fours, 1 standing up.
var upright := 0.0
## The leap: 0 on the ground, 1 stretched out in the air (told by the Monkey).
var stretch := 0.0
## The arm that strikes (0 left, 1 right) and how far the blow is (0..1).
var swing_arm := 0
var swing := -1.0
var swing_length := 0.5
## Something in the hand to throw (shown while it winds up).
var held: MeshInstance3D
var throw_left := 0.0
var fall := 0.0
var fall_side := 1.0
var limp: Array = []
## A real model (see the top): its player and the clip it plays.
var real: Node3D
var real_clip := ""

static var fur_noise: NoiseTexture2D
static var paints: Dictionary = {}

func _ready() -> void:
	look = LOOKS.get(kind, LOOKS.monkey)
	size = float(look.scale)
	holder = Node3D.new()
	holder.name = "Model"
	add_child(holder)
	eyes = Node3D.new()
	add_child(eyes)
	phase = randf() * TAU
	var file := GLB_FOLDER + kind + ".glb"
	if ResourceLoader.exists(file):
		_real_model(file)
	else:
		_build()
	built = true

# ---------------------------------------------------------------- a real model

func _real_model(file: String) -> void:
	real = (load(file) as PackedScene).instantiate() as Node3D
	holder.add_child(real)
	if GLB_FACES > 0.0:
		real.rotation.y = PI
	# Sized to the look's height.
	var found: Array = []
	_bounds(real, Transform3D.IDENTITY, found)
	var box := AABB()
	for i in range(found.size()):
		box = found[i] if i == 0 else box.merge(found[i])
	if box.size.y > 0.01:
		real.scale = Vector3.ONE * float(look.tall) / box.size.y
		real.position.y = -box.position.y * real.scale.y
	_dress_real(real)
	skeleton = _find(real, "Skeleton3D") as Skeleton3D
	player = _find(real, "AnimationPlayer") as AnimationPlayer
	mesh_instance = _find(real, "MeshInstance3D") as MeshInstance3D
	if player != null:
		for clip in ["idle", "walk", "run"]:
			var clip_name := _clip_named(clip)
			if clip_name != "":
				player.get_animation(clip_name).loop_mode = Animation.LOOP_LINEAR
	neck_mark = Node3D.new()
	holder.add_child(neck_mark)
	neck_mark.position = Vector3(0, float(look.tall) * 0.82, -0.2 * size)
	for side in [-1.0, 1.0]:
		var mark := Node3D.new()
		holder.add_child(mark)
		mark.position = Vector3(0.18 * side * size, float(look.tall) * 0.6, -0.1)
		arm_marks.append(mark)
	_play_real("idle")

## The model's own materials (tools/blender_make_monkey.py) by their names: the fur takes the colours
## painted into its vertices with the game's fur over them, the eyes glow, the mouth is dark.
func _dress_real(node: Node) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var part := node as MeshInstance3D
		for i in range(part.mesh.get_surface_count()):
			var had := part.mesh.surface_get_material(i)
			var what := had.resource_name.to_lower() if had != null else ""
			if what.contains("eye"):
				part.set_surface_override_material(i, _glow(look.eye))
			elif what.contains("mouth") or what.contains("tooth"):
				continue
			else:
				part.set_surface_override_material(i, _painted_fur())
	for child in node.get_children():
		_dress_real(child)

static func _painted_fur() -> StandardMaterial3D:
	if paints.has("painted"):
		return paints.painted
	var paint := _fur(Color.WHITE).duplicate() as StandardMaterial3D
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.albedo_color = Color(1.5, 1.5, 1.5)
	paint.uv1_scale = Vector3.ONE * 11.0
	paint.rim = 0.18
	paint.rim_tint = 0.8
	paints["painted"] = paint
	return paint

static func _bounds(node: Node, frame: Transform3D, found: Array) -> void:
	var here := frame
	if node is Node3D:
		here = frame * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		found.append(here * (node as MeshInstance3D).mesh.get_aabb())
	for child in node.get_children():
		_bounds(child, here, found)

func _play_real(clip: String, blend: float = 0.2, rate: float = 1.0) -> void:
	if player == null:
		return
	var choices := {"run": ["run", "walk"], "walk": ["walk", "run"], "jump": ["jump", "run"], "throw": ["throw", "attack"], "hit": ["hit"], "scream": ["scream", "idle"], "death": ["death"], "attack": ["attack"], "idle": ["idle", "walk"]}
	for one in choices.get(clip, [clip]):
		var found := _clip_named(str(one))
		if found != "":
			if found != real_clip or not player.is_playing():
				player.play(found, blend, rate)
				real_clip = found
			player.speed_scale = rate
			return

## The clip of the model for a part ("run"): its own name, or one that has a word for it in
## its name (Meshy calls them "Armature|Running" and the like).
func _clip_named(part: String) -> String:
	if player.has_animation(part):
		return part
	var words: Dictionary = {
		"idle": ["idle", "stand", "breath"], "walk": ["walk"], "run": ["run", "gallop", "sprint"], "jump": ["jump", "leap"],
		"attack": ["attack", "punch", "swipe", "bite", "hit_"], "throw": ["throw"], "hit": ["react", "hurt", "damage", "flinch"],
		"scream": ["roar", "scream", "shout", "chest"], "death": ["death", "die", "dying", "dead"]
	}
	for name in player.get_animation_list():
		var low := str(name).to_lower()
		for word in words.get(part, [part]):
			if low.contains(str(word)):
				return str(name)
	return ""

# ---------------------------------------------------------------- built of pieces

static func _fur(tint: Color) -> StandardMaterial3D:
	var key := tint.to_html()
	if paints.has(key):
		return paints[key]
	if fur_noise == null:
		var noise := FastNoiseLite.new()
		noise.seed = 5
		noise.frequency = 0.09
		noise.fractal_octaves = 3
		fur_noise = NoiseTexture2D.new()
		fur_noise.width = 128
		fur_noise.height = 128
		fur_noise.seamless = true
		fur_noise.noise = noise
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.albedo_texture = fur_noise
	paint.uv1_triplanar = true
	paint.uv1_scale = Vector3.ONE * 4.0
	paint.roughness = 0.96
	paint.rim_enabled = true
	paint.rim = 0.45
	paint.rim_tint = 0.6
	paints[key] = paint
	return paint

static func _glow(tint: Color) -> StandardMaterial3D:
	var key := "glow" + tint.to_html()
	if paints.has(key):
		return paints[key]
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(tint.r * 3.0, tint.g * 3.0, tint.b * 3.0)
	paints[key] = paint
	return paint

func _ball(parent: Node3D, at: Vector3, radii: Vector3, paint: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 12
	mesh.rings = 7
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = paint
	part.position = at
	part.scale = radii * 2.0
	parent.add_child(part)
	return part

## A limb piece hanging down from its joint: `long` metres, `thick` its radius.
func _bone(parent: Node3D, long: float, thick: float, paint: Material) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = thick
	mesh.height = maxf(long + thick * 2.0, thick * 2.01)
	mesh.radial_segments = 8
	mesh.rings = 2
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = paint
	part.position = Vector3(0, -long * 0.5, 0)
	parent.add_child(part)
	return part

func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node

## One limb: a joint, the upper piece, a joint, the lower piece, a hand or a foot.
func _make_limb(parent: Node3D, at: Vector3, upper: float, lower: float, thick: float, paint: Material, hand: Material) -> Dictionary:
	var top := _joint(parent, at)
	_bone(top, upper, thick, paint)
	var mid := _joint(top, Vector3(0, -upper, 0))
	_bone(mid, lower, thick * 0.82, paint)
	var end := _ball(mid, Vector3(0, -lower - thick * 0.3, -thick * 0.6), Vector3(thick * 1.1, thick * 0.6, thick * 1.7), hand)
	return {"top": top, "mid": mid, "end": end, "upper": upper, "lower": lower}

func _build() -> void:
	var fur := _fur(look.fur)
	var belly := _fur(look.belly)
	var face := _fur(look.face)
	var dark := _fur(Color(0.05, 0.04, 0.04))
	var arm_scale := float(look.arms)
	var frame := _joint(holder, Vector3.ZERO)
	frame.scale = Vector3.ONE * size
	# The hips, from where the back runs forward; the body leans up at the front by `lean`.
	body = _joint(frame, Vector3(0, 0.42, 0.08))
	_ball(body, Vector3(0, 0.03, -0.14), Vector3(0.15, 0.15, 0.27), fur)
	_ball(body, Vector3(0, 0.06, -0.33), Vector3(0.17, 0.17, 0.16), fur)
	_ball(body, Vector3(0, -0.05, -0.2), Vector3(0.11, 0.1, 0.2), belly)
	_ball(body, Vector3(0, 0.0, 0.04), Vector3(0.13, 0.13, 0.12), fur)
	if look.has("silver"):
		_ball(body, Vector3(0, 0.07, -0.1), Vector3(0.152, 0.11, 0.24), _fur(look.silver))
	# The head, on the front of the chest.
	head = _joint(body, Vector3(0, 0.15, -0.44))
	head_ball = _ball(head, Vector3(0, 0.02, -0.04), Vector3(0.12, 0.12, 0.12), fur)
	_ball(head, Vector3(0, 0.0, -0.13), Vector3(0.085, 0.09, 0.05), face)
	_ball(head, Vector3(0, -0.05, -0.15), Vector3(0.06, 0.045, 0.055), face)
	# Brow, ears, nostrils.
	_ball(head, Vector3(0, 0.055, -0.135), Vector3(0.09, 0.022, 0.03), dark)
	for side in [-1.0, 1.0]:
		_ball(head, Vector3(0.11 * side, 0.03, -0.02), Vector3(0.025, 0.04, 0.03), face)
		_ball(head, Vector3(0.035 * side, 0.02, -0.17), Vector3(0.018, 0.018, 0.012), _glow(look.eye))
		_ball(head, Vector3(0.012 * side, -0.035, -0.2), Vector3(0.008, 0.008, 0.006), dark)
	jaw = _joint(head, Vector3(0, -0.06, -0.08))
	_ball(jaw, Vector3(0, -0.02, -0.06), Vector3(0.05, 0.025, 0.055), face)
	_ball(jaw, Vector3(0, 0.0, -0.06), Vector3(0.04, 0.012, 0.045), _fur(Color(0.35, 0.05, 0.05)))
	neck_mark = _joint(head, Vector3(0, -0.06, 0.06))
	# The arms, from the shoulders; the legs, from the hips.
	var hand := _fur(look.face.darkened(0.35))
	for side in [-1.0, 1.0]:
		var arm := _make_limb(body, Vector3(0.13 * side, 0.06, -0.36), 0.25 * arm_scale, 0.24 * arm_scale, 0.045, fur, hand)
		arms.append(arm)
		arm_marks.append(arm.top)
		var leg := _make_limb(frame, Vector3(0.1 * side, 0.42, 0.1), 0.22, 0.22, 0.055, fur, hand)
		legs.append(leg)
	# The tail: a chain that curls up behind.
	if float(look.tail) > 0.0:
		tail_root = _joint(body, Vector3(0, 0.05, 0.14))
		var parent := tail_root
		for i in range(6):
			var link := _joint(parent, Vector3(0, -0.075 * float(look.tail), 0) if i > 0 else Vector3.ZERO)
			_bone(link, 0.075 * float(look.tail), 0.022 - i * 0.002, fur)
			tail_parts.append(link)
			parent = link
		tail_root.rotation.x = -2.2
	# The stone in the hand of one that throws.
	held = _ball(arms[1].mid, Vector3(0, -0.28 * arm_scale, -0.02), Vector3(0.06, 0.055, 0.06), _fur(Color(0.42, 0.4, 0.36)))
	held.visible = false

# ---------------------------------------------------------------- moving

func animate(delta: float, speed: float) -> void:
	clock += delta
	flinch = maxf(0.0, flinch - delta * 5.0)
	if dying:
		death_time += delta
	elif busy_left > 0.0:
		busy_left -= delta
		if busy_left <= 0.0:
			state = "move"
	if throw_left > 0.0:
		throw_left -= delta
		if throw_left <= 0.0 and held != null:
			held.visible = false
	if real != null:
		_animate_real(delta, speed)
		return
	if not built or body == null:
		return
	var ground := speed / maxf(0.4, size)
	phase += delta * (2.0 + ground * 2.1)
	var run := clampf(ground / 4.0, 0.0, 1.0)
	var want_up := 0.0
	match state:
		"attack": want_up = 0.75
		"scream": want_up = 1.0
		"stagger": want_up = 0.4
	if state == "move" and speed < 0.3:
		want_up = 0.45 + 0.1 * sin(clock * 0.7)
	if dying:
		want_up = 0.0
	upright = move_toward(upright, want_up, delta * 4.0)
	# The leap stretches it out.
	var lean := float(look.lean)
	body.rotation.x = lean + upright * (1.05 - lean) + sin(phase) * 0.08 * run - stretch * 0.25
	body.rotation.z = flinch * flinch_side * 0.35
	body.position.y = 0.42 + absf(sin(phase)) * 0.045 * run + upright * 0.04
	head.rotation.x = -body.rotation.x * 0.85 + (sin(clock * 1.7) * 0.06 if speed < 0.3 else 0.0) + flinch * 0.3
	head.rotation.y = sin(clock * 0.9) * 0.35 * (1.0 - run) if state == "move" else 0.0
	var mouth := 0.08 + run * 0.15
	if state == "scream" or state == "attack":
		mouth = 0.55
	jaw.rotation.x = lerpf(jaw.rotation.x, mouth + sin(clock * 21.0) * 0.06 * float(state == "scream"), minf(1.0, delta * 12.0))
	# The legs: a bound, the hind pair against the front pair.
	var swing_amount := 0.2 + 0.55 * run
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		var leg: Dictionary = legs[i]
		var step := sin(phase + PI + i * 0.5) * swing_amount * (1.0 - upright * 0.7)
		(leg.top as Node3D).rotation.x = step - 0.2 - stretch * 0.9
		(leg.mid as Node3D).rotation.x = -0.45 - maxf(0.0, cos(phase + PI + i * 0.5)) * 0.6 * run - upright * 0.2 + stretch * 0.6
		(leg.top as Node3D).rotation.z = side * 0.06
		var arm: Dictionary = arms[i]
		var reach := sin(phase + i * 0.5) * swing_amount
		# Standing, the arms hang (and go up in a scream); in the leap they reach ahead.
		var shoulder := reach * (1.0 - upright) - body.rotation.x * (1.0 - upright * 0.4)
		shoulder = lerpf(shoulder, -0.4 + sin(clock * 3.0 + i) * 0.1, upright * 0.6)
		if state == "scream":
			shoulder = -2.6 + sin(clock * 9.0 + i * 2.0) * 0.3
		shoulder = lerpf(shoulder, -2.2, stretch)
		var elbow := 0.25 + maxf(0.0, -cos(phase + i * 0.5)) * 0.5 * run
		if swing >= 0.0 and i == swing_arm:
			# The blow: up and back, then down across the body.
			var t := clampf(swing / swing_length, 0.0, 1.0)
			shoulder = lerpf(-2.7, -0.3, smoothstep(0.35, 0.75, t)) if t > 0.35 else lerpf(shoulder, -2.7, t / 0.35)
			elbow = 0.6 if t < 0.5 else 0.15
		(arm.top as Node3D).rotation.x = shoulder
		(arm.top as Node3D).rotation.z = side * (0.12 + upright * 0.15)
		(arm.mid as Node3D).rotation.x = elbow
	if swing >= 0.0:
		swing += delta
		if swing > swing_length:
			swing = -1.0
	if tail_root != null:
		tail_root.rotation.x = -2.0 - run * 0.5 + upright * 0.6
		for i in range(tail_parts.size()):
			tail_parts[i].rotation.x = 0.22 + sin(clock * 2.3 + i * 0.7) * 0.12
			tail_parts[i].rotation.z = sin(clock * 1.6 + i * 0.5) * 0.15
	if dying:
		_lie(delta)

func _lie(delta: float) -> void:
	fall = minf(1.0, fall + delta * 2.6)
	var eased := 1.0 - pow(1.0 - fall, 3.0)
	holder.rotation.z = fall_side * 1.45 * eased
	holder.position.y = -0.12 * size * eased
	if limp.is_empty():
		for part in [arms[0].top, arms[1].top, legs[0].top, legs[1].top]:
			limp.append([part, randf_range(-1.6, 0.4), randf_range(-0.5, 0.5)])
	for entry in limp:
		var node: Node3D = entry[0]
		node.rotation.x = lerpf(node.rotation.x, float(entry[1]), eased)
		node.rotation.z = lerpf(node.rotation.z, float(entry[2]), eased)
	jaw.rotation.x = 0.4

func _animate_real(delta: float, speed: float) -> void:
	if player == null:
		return
	if not dying:
		match state:
			"attack": _play_real("throw" if throw_left > 0.0 or real_clip.to_lower().contains("throw") and player.is_playing() else "attack", 0.1)
			"scream": _play_real("scream", 0.15)
			"stagger": _play_real("hit", 0.08)
			"leap": _play_real("jump", 0.1)
			_:
				if stretch > 0.3:
					_play_real("jump", 0.1)
				elif speed > 2.6:
					_play_real("run", 0.2, clampf(speed / (4.5 * size), 0.6, 1.6))
				elif speed > 0.3:
					_play_real("walk", 0.2, clampf(speed / (1.4 * size), 0.6, 1.6))
				else:
					_play_real("idle", 0.3)
	player.advance(0.0)
	holder.rotation.z = lerpf(holder.rotation.z, flinch * flinch_side * 0.15, minf(1.0, delta * 10.0))

# ---------------------------------------------------------------- what the Monkey asks of it

func attack(duration: float, _strike_at: float = 0.3, _clip_name: String = "") -> String:
	if dying:
		return ""
	state = "attack"
	busy_left = duration
	swing_arm = randi() % 2
	swing = 0.0
	swing_length = maxf(0.3, duration * 0.85)
	return "swipe"

## Winds up and throws what it holds.
func throw_now(duration: float) -> void:
	if dying:
		return
	state = "attack"
	busy_left = duration
	swing_arm = 1
	swing = 0.0
	swing_length = duration
	throw_left = duration * 0.55
	if held != null:
		held.visible = true
	if real != null:
		_play_real("throw", 0.1)

func pick_attack() -> String:
	return "swipe"

func pick_flinch() -> String:
	return "flinch"

func pick_stumble() -> String:
	return "stumble"

func stagger(heavy: bool, _clip_name: String = "") -> float:
	if dying:
		return 0.0
	state = "stagger"
	busy_left = 0.7 if heavy else 0.35
	flinch = 1.0
	return busy_left

func scream(_clip_name: String = "scream") -> float:
	if dying:
		return 0.0
	state = "scream"
	busy_left = 0.9
	return busy_left

func pick_death(_forward: bool, _headshot: bool = false, side: float = 0.0, _hard: bool = false) -> String:
	fall_side = -1.0 if side < 0.0 else 1.0
	return "death"

func die(_clip_name: String) -> void:
	dying = true
	state = "dead"
	swing = -1.0
	stretch = 0.0
	if held != null:
		held.visible = false
	if real != null:
		_play_real("death", 0.1)
		if player != null and player.current_animation == "":
			holder.rotation.z = fall_side * 1.4

func dissolve() -> void:
	die("death")

func topple(_fling: Vector3, _headshot: bool = false, _after_fall: bool = false) -> bool:
	return false

func set_buffed(_on: bool) -> void:
	pass

func set_shell(_state: String) -> void:
	pass

func dodge(_side: float) -> void:
	pass

func idle_pick() -> String:
	return ""

func idle_act(_clip_name: String, _hold: float) -> void:
	pass

func idle_length(_clip_name: String) -> float:
	return 1.0

func pounce() -> void:
	stretch = 1.0

## The head or an arm comes off (a heavy blow, a shot that takes the head): the piece is
## hidden, the mark where it was is handed back for the blood.
func sever(part: String) -> Node3D:
	if real == null:
		if part == "head" and head != null:
			head.visible = false
		elif part.begins_with("arm") and arms.size() == 2:
			((arms[int(part.right(1))] as Dictionary).top as Node3D).visible = false
	if part == "head":
		return neck_mark if neck_mark != null else self
	var index := clampi(int(part.right(1)), 0, maxi(0, arm_marks.size() - 1))
	return arm_marks[index] if not arm_marks.is_empty() else self

func head_position() -> Vector3:
	if real != null:
		if skeleton != null:
			for bone in range(skeleton.get_bone_count()):
				if skeleton.get_bone_name(bone).to_lower().contains("head"):
					return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
		return neck_mark.global_position + Vector3.UP * 0.12 * size
	if head_ball == null:
		return global_position + Vector3.UP * 0.6 * size
	return head_ball.global_position

func skull_position() -> Vector3:
	return head_position()
