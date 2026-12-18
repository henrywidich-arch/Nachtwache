class_name HarvesterVisual
extends InfectedVisual
## The body of the combine harvester (Harvester), put together from single parts
## (tools/blender_harvester.py): the body with seat, console, steering column and unloading
## pipe, the feeder with the cutting header, the reel and the auger that turn in it, four
## wheels and the rear axle - and the infected farmer in the cab, who steers with one hand
## and fires a grenade launcher with the other.
##
## It moves as something of twelve tonnes does: the body stands on four springs (ride), so
## it squats when it pulls away, dives when it brakes, leans out of a bend and rocks over
## whatever it runs over; the header hangs on a spring of its own, the pipe and the exhaust
## lag behind, and the driver is thrown about in his seat.
## The model looks along -Z; it stands on the ground at its origin, between the axles.

const SCENE := "res://assets/models/harvester.glb"
const DRIVER := "res://assets/models/harvester_driver.glb"
const LAUNCHER := "res://assets/models/harvester_launcher.glb"
## Where the axles are (metres behind the origin), half the track and the radius.
const FRONT := {"z": -0.78, "x": 1.38, "radius": 0.85}
const REAR := {"z": 1.38, "x": 1.02, "radius": 0.55}
## The middle of mass over the ground, and the springs: how often a second the body bobs
## by itself, and how soon that dies down (1: at once).
const MASS_HEIGHT := 1.55
const BOB := 1.35
const DAMPING := 0.24
## How far the body may move on its springs.
const TRAVEL := 0.17
const PITCH_MOST := 0.075
const ROLL_MOST := 0.085
## The driver: his size, where he sits, and his bones as Mixamo calls them.
const DRIVER_SIZE := 0.9
const SEAT := Vector3(0.08, 2.15, -1.53)
const BONE := "mixamorig_%s"
## Reel: turns a second at work and at full charge.
const REEL_WORK := 0.55
const REEL_CHARGE := 1.7
const EXHAUST := Vector3(-0.5, 4.2, 1.5)

var chassis: Node3D
var parts: Dictionary = {}
var wheels: Array = []
var rear_axle: Node3D
var feeder: Node3D
var reel: Node3D
var auger: Node3D
var pipe: Node3D
var pipe_rest := Transform3D.IDENTITY
var feeder_rest := Transform3D.IDENTITY
var rim: Node3D
var rim_rest := Transform3D.IDENTITY
var launcher: Node3D
var launcher_muzzle: Node3D
var lamps: Array[Light3D] = []
## The glasses of the two headlights, each with a paint of its own, and which are shot out.
var lamp_glass: Array[StandardMaterial3D] = []
var lamp_bulbs: Array[MeshInstance3D] = []
var lamp_dead: Array[bool] = [false, false]
var lamps_on := true
var smoke: CPUParticles3D
var chaff: CPUParticles3D
var dust: Array[CPUParticles3D] = []

## The ride: height, pitch (nose up) and roll (right side up) and how fast each changes.
var heave := 0.0
var heave_speed := 0.0
var pitch := 0.0
var pitch_speed := 0.0
var roll := 0.0
var roll_speed := 0.0
## Whatever it runs over lifts a wheel for a moment: one number for each wheel.
var bumps := [0.0, 0.0, 0.0, 0.0]
var header_dip := 0.0
var header_speed := 0.0
var pipe_swing := Vector2.ZERO
var pipe_rate := Vector2.ZERO
var jolt := Vector2.ZERO
var jolt_rate := Vector2.ZERO
var steer := 0.0
var speed_now := 0.0
var pull := 0.0
var lateral := 0.0
var reel_rate := 0.0
var reel_want := REEL_WORK
var rolled := 0.0
## The driver: where he aims (the world; INF: ahead), the kick of the last shot, and how
## long the launcher stays up.
var aim_at := Vector3.INF
var aim_up := 0.0
var kick := 0.0
var aim_dir := Vector3(0, 0.3, -1).normalized()
var slump := 0.0
var bones: Dictionary = {}
var rests: Dictionary = {}
var blood := 0.0
var reel_paint: Array[BaseMaterial3D] = []
var wrecked := false
var body_parts: Array[MeshInstance3D] = []

func _ready() -> void:
	chassis = Node3D.new()
	chassis.name = "Chassis"
	add_child(chassis)
	holder = chassis
	eyes = Node3D.new()
	add_child(eyes)
	phase = randf() * TAU
	var scene := (load(SCENE) as PackedScene).instantiate() as Node3D
	add_child(scene)
	for title in ["Body", "Feeder", "Header", "Reel", "Auger", "Pipe", "SteeringWheel", "Wheel", "RearAxle", "FrontAxle"]:
		parts[title] = scene.find_child(title, true, false)
	# (Seen at a flat angle most of the time: its textures stay sharp there as well.)
	for part in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := (part as MeshInstance3D).mesh
		for i in range(mesh.get_surface_count()):
			(mesh.surface_get_material(i) as BaseMaterial3D).texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for title in ["Body", "Feeder"]:
		_move(parts[title], chassis)
	feeder = parts.Feeder
	feeder_rest = feeder.transform
	reel = parts.Reel
	auger = parts.Auger
	pipe = parts.Pipe
	pipe_rest = pipe.transform
	rim = parts.SteeringWheel
	rim_rest = rim.transform
	rear_axle = parts.RearAxle
	_move(rear_axle, self)
	_move(parts.FrontAxle, self)
	var wheel := parts.Wheel as Node3D
	wheel.owner = null
	wheel.get_parent().remove_child(wheel)
	for i in range(4):
		var axle: Dictionary = FRONT if i < 2 else REAR
		var side := -1.0 if i % 2 == 0 else 1.0
		var hub := Node3D.new()
		hub.name = "Hub%d" % i
		hub.position = Vector3(side * float(axle.x), axle.radius, axle.z)
		add_child(hub)
		var spin := Node3D.new()
		hub.add_child(spin)
		var tyre := (wheel if i == 0 else wheel.duplicate()) as Node3D
		tyre.position = Vector3.ZERO
		# (The rim looks outwards on both sides; the rear ones are narrower.)
		var turn := Basis.IDENTITY if side < 0.0 else Basis(Vector3.UP, PI)
		tyre.basis = turn * Basis.from_scale(Vector3(1.0 if i < 2 else 0.7, axle.radius, axle.radius))
		spin.add_child(tyre)
		wheels.append({"hub": hub, "spin": spin, "radius": float(axle.radius), "x": side * float(axle.x), "z": float(axle.z), "turn": randf() * TAU, "lift": 0.0})
	scene.queue_free()
	for node in find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		part.extra_cull_margin = 1.0
		body_parts.append(part)
	_stain()
	_build_driver()
	_build_lamps()
	_build_dust()

static func _move(node: Node, parent: Node) -> void:
	node.owner = null
	for child in node.find_children("*", "", true, false):
		child.owner = null
	node.get_parent().remove_child(node)
	parent.add_child(node)

## The reel and the auger wear paint of their own, which turns red with what they catch.
func _stain() -> void:
	for piece in [reel, auger]:
		var part := piece as MeshInstance3D
		for i in range(part.mesh.get_surface_count()):
			var paint := part.mesh.surface_get_material(i).duplicate() as BaseMaterial3D
			part.set_surface_override_material(i, paint)
			reel_paint.append(paint)

func _build_lamps() -> void:
	var glass := BoxMesh.new()
	glass.size = Vector3(0.27, 0.11, 0.02)
	for side in [-1.0, 1.0]:
		var bulb := MeshInstance3D.new()
		bulb.mesh = glass
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = Color(2.6, 2.3, 1.7)
		bulb.material_override = paint
		lamp_glass.append(paint)
		lamp_bulbs.append(bulb)
		bulb.position = Vector3(side * 0.62, 3.1, -2.83)
		bulb.rotation.x = -0.12
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chassis.add_child(bulb)
		var beam := SpotLight3D.new()
		beam.position = Vector3(side * 0.62, 3.08, -2.95)
		beam.rotation = Vector3(-0.2, -side * 0.05, 0)
		beam.light_color = Color(1.0, 0.9, 0.68)
		beam.light_energy = 7.0
		beam.spot_range = 30.0
		beam.spot_angle = 30.0
		beam.light_volumetric_fog_energy = 1.3
		beam.shadow_enabled = side > 0.0
		beam.distance_fade_enabled = true
		beam.distance_fade_begin = 70.0
		beam.distance_fade_length = 20.0
		chassis.add_child(beam)
		lamps.append(beam)
	# A dim lamp in the cab shows who drives.
	var cab := OmniLight3D.new()
	cab.position = Vector3(0.0, 2.95, -2.15)
	cab.light_color = Color(1.0, 0.72, 0.42)
	cab.light_energy = 0.9
	cab.omni_range = 2.2
	chassis.add_child(cab)
	lamps.append(cab)

func _puffs(amount: int, lifetime: float, small: float, large: float, tint: Color) -> CPUParticles3D:
	var sheet := QuadMesh.new()
	var paint := StandardMaterial3D.new()
	var game: Node = get_parent().get("game") if get_parent() != null else null
	if game != null:
		paint.albedo_texture = game.fx.puff_textures[0]
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.billboard_keep_scale = true
	paint.vertex_color_use_as_albedo = true
	paint.proximity_fade_enabled = true
	paint.proximity_fade_distance = 0.4
	sheet.material = paint
	var cloud := CPUParticles3D.new()
	cloud.mesh = sheet
	cloud.amount = amount
	cloud.lifetime = lifetime
	cloud.local_coords = false
	cloud.angle_max = 360.0
	cloud.scale_amount_min = small
	cloud.scale_amount_max = large
	var widen := Curve.new()
	widen.add_point(Vector2(0.0, 0.35))
	widen.add_point(Vector2(1.0, 1.0))
	cloud.scale_amount_curve = widen
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.colors = PackedColorArray([Color(tint, 0.0), tint, Color(tint, 0.0)])
	cloud.color_ramp = fade
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.emitting = false
	return cloud

func _build_dust() -> void:
	smoke = _puffs(46, 2.4, 0.7, 1.7, Color(0.09, 0.085, 0.08, 0.55))
	smoke.position = EXHAUST
	smoke.direction = Vector3(0, 1, 0.35)
	smoke.spread = 9.0
	smoke.gravity = Vector3(0.3, 0.7, 0.2)
	smoke.initial_velocity_min = 1.4
	smoke.initial_velocity_max = 2.6
	smoke.damping_min = 0.6
	smoke.damping_max = 1.2
	chassis.add_child(smoke)
	smoke.emitting = true
	for side in [-1.0, 1.0]:
		var cloud := _puffs(26, 1.5, 0.6, 1.5, Color(0.3, 0.26, 0.2, 0.3))
		cloud.position = Vector3(side * 1.35, 0.15, 0.2)
		cloud.direction = Vector3(0, 0.6, 1)
		cloud.spread = 35.0
		cloud.gravity = Vector3(0, 0.1, 0)
		cloud.initial_velocity_min = 0.6
		cloud.initial_velocity_max = 2.0
		add_child(cloud)
		dust.append(cloud)
	# Straw whirled up by the reel.
	chaff = CPUParticles3D.new()
	var blade := BoxMesh.new()
	blade.size = Vector3(0.012, 0.012, 0.16)
	var straw := StandardMaterial3D.new()
	straw.albedo_color = Color(0.62, 0.5, 0.26)
	straw.roughness = 1.0
	blade.material = straw
	chaff.mesh = blade
	chaff.amount = 60
	chaff.lifetime = 1.1
	chaff.local_coords = false
	chaff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	chaff.emission_box_extents = Vector3(1.9, 0.25, 0.4)
	chaff.direction = Vector3(0, 1, 0.5)
	chaff.spread = 50.0
	chaff.initial_velocity_min = 1.2
	chaff.initial_velocity_max = 3.6
	chaff.angular_velocity_min = -400.0
	chaff.angular_velocity_max = 400.0
	chaff.angle_max = 360.0
	chaff.particle_flag_rotate_y = true
	chaff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chaff.position = Vector3(0, 0.7, -4.2)
	chaff.emitting = false
	add_child(chaff)

# ---------------------------------------------------------------- the driver

func _build_driver() -> void:
	var figure := (load(DRIVER) as PackedScene).instantiate() as Node3D
	var seat := Node3D.new()
	seat.name = "Driver"
	seat.rotation.y = PI
	seat.scale = Vector3.ONE * DRIVER_SIZE
	chassis.add_child(seat)
	seat.add_child(figure)
	skeleton = _find(figure, "Skeleton3D") as Skeleton3D
	mesh_instance = _find(figure, "MeshInstance3D") as MeshInstance3D
	mesh_instance.extra_cull_margin = 1.5
	for title in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]:
		var index := skeleton.find_bone(BONE % title)
		bones[title] = index
		if index >= 0:
			rests[title] = skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
	# His hips go into the seat.
	var hips := chassis.global_transform.affine_inverse() * (skeleton.global_transform * skeleton.get_bone_global_rest(bones.Hips)).origin
	seat.position += SEAT - hips
	launcher = (load(LAUNCHER) as PackedScene).instantiate() as Node3D
	chassis.add_child(launcher)
	launcher_muzzle = Node3D.new()
	launcher_muzzle.position = Vector3(0, 0.08, -0.4)
	launcher.add_child(launcher_muzzle)
	_pose_driver(0.016)

## Turns a bone so that the next one lies in direction `way` (the chassis' space).
func _aim_bone(title: String, next: String, way: Vector3) -> void:
	var bone: int = bones[title]
	var tip: int = bones[next]
	if bone < 0 or tip < 0 or way.length() < 0.001:
		return
	var frame := (chassis.global_transform.affine_inverse() * skeleton.global_transform).basis.orthonormalized()
	var pose := skeleton.get_bone_global_pose(bone)
	var now := (skeleton.get_bone_global_pose(tip).origin - pose.origin).normalized()
	var want := (frame.inverse() * way).normalized()
	_turn_bone(bone, Quaternion(now, want))

## Turns a bone by `by`, given in the skeleton's space.
func _turn_bone(bone: int, by: Quaternion) -> void:
	var pose := skeleton.get_bone_global_pose(bone).basis.orthonormalized()
	var parent := skeleton.get_bone_parent(bone)
	var above := skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	skeleton.set_bone_pose_rotation(bone, (above.inverse() * Basis(by) * pose).get_rotation_quaternion())

func _bone_spot(title: String) -> Vector3:
	return chassis.global_transform.affine_inverse() * (skeleton.global_transform * skeleton.get_bone_global_pose(bones[title]).origin)

## Two bones reach for a point: the elbow bends towards `hint`.
func _reach(upper: String, lower: String, hand: String, goal: Vector3, hint: Vector3) -> void:
	var from := _bone_spot(upper)
	var mid := _bone_spot(lower)
	var tip := _bone_spot(hand)
	var a := from.distance_to(mid)
	var b := mid.distance_to(tip)
	var to := goal - from
	var gap := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.005)
	var along := to.normalized()
	var side := (hint - along * hint.dot(along)).normalized()
	var x := (a * a - b * b + gap * gap) / (2.0 * gap)
	var y := sqrt(maxf(0.0, a * a - x * x))
	_aim_bone(upper, lower, along * x + side * y)
	_aim_bone(lower, hand, from + along * gap - _bone_spot(lower))

func _pose_driver(delta: float) -> void:
	for title in rests:
		skeleton.set_bone_pose_rotation(bones[title], rests[title])
	# What the ride does to him: he lags behind the body that moves under him.
	var sway := jolt
	var breath := sin(clock * 1.7) * 0.02
	var fall := ease(slump, 2.0)
	var back := Vector3(sway.x * 0.6 + sin(clock * 0.9) * 0.02, 1.0, -0.3 + sway.y * 0.7 + breath - fall * 1.5)
	_aim_bone("Hips", "Spine", back.lerp(Vector3.UP, 0.5))
	_aim_bone("Spine", "Spine1", back)
	_aim_bone("Spine1", "Spine2", back + Vector3(sway.x * 0.3, 0, -0.05 - fall))
	_aim_bone("Spine2", "Neck", back + Vector3(sway.x * 0.5, 0, -0.14 - fall))
	# The head hangs a little forward, jerks, and looks where he fires.
	var nod := Vector3(sway.x * 1.3 + 0.12 * sin(clock * 2.3) * sin(clock * 0.7), 1.0, -0.22 + sway.y * 1.2 - fall * 1.6)
	_aim_bone("Neck", "Head", nod)
	if slump < 0.1 and bones.Head >= 0:
		var look := clampf(atan2(-aim_dir.x, -aim_dir.z), -1.1, 1.1) * maxf(aim_up, 0.35)
		_turn_bone(bones.Head, Quaternion(Vector3.UP, look + sin(clock * 3.1) * 0.06))
	# Seated: thighs ahead, shins down, feet flat.
	for side in ["Left", "Right"]:
		# (He faces along -Z: his left is at -X.)
		var out := -1.0 if side == "Left" else 1.0
		_aim_bone(side + "UpLeg", side + "Leg", Vector3(out * 0.3 + sway.x * 0.15, -0.16, -1.0))
		_aim_bone(side + "Leg", side + "Foot", Vector3(out * 0.04, -1.0, -0.12))
		_aim_bone(side + "Foot", side + "ToeBase", Vector3(out * 0.15, -0.2, -1.0))
	# The left hand on the wheel, going round with it as far as an arm does.
	var ring := rim.global_transform
	var grip := chassis.global_transform.affine_inverse() * (ring * (Basis(Vector3.UP, 0.9 + clampf(-steer * 1.4, -0.9, 0.9)) * Vector3(0, 0.02, -0.24)))
	if slump < 0.15:
		_reach("LeftArm", "LeftForeArm", "LeftHand", grip + Vector3(0, 0.05, 0.05), Vector3(-0.7, -1.0, 0.3))
	else:
		_aim_bone("LeftArm", "LeftForeArm", Vector3(-0.35, -1.0, -0.4))
		_aim_bone("LeftForeArm", "LeftHand", Vector3(-0.1, -1.0, -0.3))
	# The right hand holds the launcher: beside him at rest, out towards the target to fire.
	var shoulder := _bone_spot("RightArm")
	var level := aim_dir
	var ready := ease(aim_up, -1.8)
	var rest_dir := Vector3(0.25, 0.75, -0.75).normalized()
	var held := rest_dir.slerp(level, ready).normalized()
	held = (held + Vector3(0, kick * 0.5, 0)).normalized()
	var hold := shoulder + Vector3(0.16, -0.3, -0.26).lerp(Vector3(0.3, -0.34, -0.06) + level * 0.24, ready) - held * kick * 0.12
	if slump < 0.15:
		_reach("RightArm", "RightForeArm", "RightHand", hold, Vector3(0.8, -1.0, 0.25))
		var fist := _bone_spot("RightHand")
		_aim_bone("RightHand", "RightHand", Vector3.ZERO)
		launcher.position = fist + (fist - _bone_spot("RightForeArm")).normalized() * 0.07
		launcher.basis = Basis.looking_at(held, Vector3.UP if absf(held.y) < 0.95 else Vector3.BACK)
	else:
		_aim_bone("RightArm", "RightForeArm", Vector3(0.45, -1.0, -0.3))
		_aim_bone("RightForeArm", "RightHand", Vector3(0.2, -1.0, -0.2))
	kick = move_toward(kick, 0.0, delta * 2.6)

func muzzle_position() -> Vector3:
	return launcher_muzzle.global_position if launcher_muzzle != null else global_position + Vector3.UP * 3.0

# ---------------------------------------------------------------- the ride

## The ground under a wheel: ruts and stones of the yard, the same for everybody.
static func ground(at: Vector3) -> float:
	return 0.035 * sin(at.x * 1.9 + at.z * 0.7) * sin(at.z * 1.3) + 0.02 * sin(at.x * 4.7 - at.z * 3.9)

## One step of the ride. `speed` along its nose (m/s), `pulled` its acceleration, `turning`
## its turn (radians a second, to the left), `wheel` the angle of the rear wheels.
func ride(delta: float, speed: float, pulled: float, turning: float, wheel: float) -> void:
	clock += delta
	speed_now = speed
	pull = lerpf(pull, clampf(pulled, -9.0, 9.0), minf(1.0, delta * 9.0))
	lateral = lerpf(lateral, clampf(speed * turning, -6.0, 6.0), minf(1.0, delta * 7.0))
	steer = wheel
	if dying and not wrecked:
		slump = minf(1.0, slump + delta * 2.2)
	# Wheels: where the ground holds each.
	var stiff := pow(TAU * BOB, 2.0)
	var drag := 2.0 * DAMPING * TAU * BOB
	for i in range(4):
		var wheel_now: Dictionary = wheels[i]
		bumps[i] = move_toward(lerpf(bumps[i], 0.0, minf(1.0, delta * 6.0)), 0.0, delta * 0.05)
		var spot := global_transform * Vector3(wheel_now.x, 0, wheel_now.z)
		# (A big tyre swallows the small stones.)
		wheel_now.lift = lerpf(float(wheel_now.lift), ground(spot) * (1.0 if i < 2 else 1.2) + float(bumps[i]), minf(1.0, delta * 14.0))
	# The body on its springs, in small steps so that it stays calm at any frame rate.
	var steps := clampi(int(ceil(delta / 0.009)), 1, 6)
	var dt := delta / steps
	for s in range(steps):
		var lift := 0.0
		var tip := 0.0
		var lean := 0.0
		for i in range(4):
			var w: Dictionary = wheels[i]
			# How far the spring of this wheel is pressed in, and how fast.
			var ahead := -float(w.z)
			var beside := float(w.x)
			var press := float(w.lift) - (heave + pitch * ahead + roll * beside)
			var rate := -(heave_speed + pitch_speed * ahead + roll_speed * beside)
			var force := stiff * press + drag * rate
			lift += force * 0.25
			tip += force * ahead * 0.25 / 1.5
			lean += force * beside * 0.25 / 1.15
		heave_speed += lift * dt
		# It squats when it pulls away, dives when it brakes and leans out of a bend.
		pitch_speed += (tip + pull * MASS_HEIGHT * 0.42) * dt
		roll_speed += (lean + lateral * MASS_HEIGHT * 0.5) * dt
		heave = clampf(heave + heave_speed * dt, -TRAVEL, TRAVEL)
		pitch = clampf(pitch + pitch_speed * dt, -PITCH_MOST, PITCH_MOST)
		roll = clampf(roll + roll_speed * dt, -ROLL_MOST, ROLL_MOST)
		if absf(heave) >= TRAVEL:
			heave_speed *= -0.3
		if absf(pitch) >= PITCH_MOST:
			pitch_speed *= -0.3
		if absf(roll) >= ROLL_MOST:
			roll_speed *= -0.3
		# The header floats on its own hydraulics behind what the body does.
		var sag := pitch * 2.2 + heave
		header_speed += ((-sag - header_dip) * 95.0 - header_speed * 5.5) * dt
		header_dip += header_speed * dt
		# The pipe and the man in the seat lag behind.
		var shove := Vector2(-lateral * 0.018 - roll_speed * 0.16, pull * 0.022 + pitch_speed * 0.2 + heave_speed * 0.1)
		pipe_rate += ((shove * 0.6 - pipe_swing) * 120.0 - pipe_rate * 3.2) * dt
		pipe_swing += pipe_rate * dt
		jolt_rate += ((shove * 1.9 - jolt) * 85.0 - jolt_rate * 8.0) * dt
		jolt += jolt_rate * dt
	jolt = jolt.limit_length(0.45)
	pipe_swing = pipe_swing.limit_length(0.12)
	# The engine shakes the whole of it.
	var shiver := 0.0 if wrecked or dying else 0.0035 * (1.0 + absf(pull) * 0.2)
	chassis.position = Vector3(sin(clock * 71.0) * shiver, heave + sin(clock * 83.0) * shiver, 0)
	chassis.transform.basis = Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	_place_parts(delta)

func _place_parts(delta: float) -> void:
	rolled += speed_now * delta
	for i in range(4):
		var w: Dictionary = wheels[i]
		if w.get("gone", false):
			continue
		w.turn = fmod(float(w.turn) - speed_now * delta / float(w.radius), TAU)
		(w.spin as Node3D).rotation.x = w.turn
		var hub := w.hub as Node3D
		hub.position.y = float(w.radius) + float(w.lift)
		if i >= 2:
			hub.rotation.y = -steer
	if not wrecked:
		var tilt := atan2(float(wheels[3].lift) - float(wheels[2].lift), REAR.x * 2.0)
		rear_axle.position.y = REAR.radius + (float(wheels[2].lift) + float(wheels[3].lift)) * 0.5
		rear_axle.rotation.z = tilt
		# (The nose of the header never digs into the ground.)
		var low := clampf(header_dip, -0.12, 0.16)
		feeder.transform = feeder_rest * Transform3D(Basis(Vector3.RIGHT, low * 0.42), Vector3.ZERO)
		pipe.transform = pipe_rest * Transform3D(Basis(Vector3.UP, pipe_swing.x) * Basis(Vector3.RIGHT, pipe_swing.y), Vector3.ZERO)
		rim.transform = rim_rest * Transform3D(Basis(Vector3.UP, steer * 5.0), Vector3.ZERO)
	var goal := reel_want if not dying else 0.0
	reel_rate = move_toward(reel_rate, goal, delta * (0.9 if goal > reel_rate else 0.5))
	if not wrecked:
		reel.rotation.x = fmod(reel.rotation.x - reel_rate * TAU * delta, TAU)
		auger.rotation.x = fmod(auger.rotation.x - reel_rate * TAU * 1.7 * delta, TAU)
	chaff.emitting = not wrecked and reel_rate > 0.3 and speed_now > 0.5
	# (Black when it pulls, a thin haze when it idles.)
	smoke.color.a = move_toward(smoke.color.a, 1.0 if wrecked or pull > 1.0 else 0.4, delta * 1.5)
	for cloud in dust:
		cloud.emitting = not wrecked and absf(speed_now) > 2.0
	if not wrecked:
		var target := Vector3(0, 0.18, -1)
		if aim_at != Vector3.INF:
			target = chassis.global_transform.affine_inverse() * aim_at - _bone_spot("RightArm")
			# (A lob, not a straight shot; and he does not aim through the wall behind him.)
			var flat := Vector2(target.x, target.z).length()
			var turn := clampf(atan2(-target.x, -target.z), -1.9, 1.5)
			target = Vector3(-sin(turn), 0.3 if flat > 4.0 else 0.1, -cos(turn))
			aim_up = minf(1.0, aim_up + delta * 2.4)
		else:
			aim_up = maxf(0.0, aim_up - delta * 1.3)
		aim_dir = aim_dir.slerp(target.normalized(), minf(1.0, delta * 5.0)).normalized()
		_pose_driver(delta)

## A wheel (or the whole front: -1) strikes something: how hard, 0 to 1.
func bump(side: float, strength: float) -> void:
	for i in range(4):
		var share := 1.0 if i < 2 else 0.4
		if side == 0.0 or signf(float(wheels[i].x)) == signf(side):
			bumps[i] = minf(0.2, float(bumps[i]) + 0.17 * strength * share)
	pitch_speed -= 0.35 * strength
	header_speed += 2.2 * strength
	jolt_rate.y -= 3.0 * strength

func fired() -> void:
	kick = 1.0
	jolt_rate.y += 1.2

func caught() -> void:
	blood = minf(1.0, blood + 0.22)
	for paint in reel_paint:
		paint.albedo_color = Color.WHITE.lerp(Color(0.62, 0.1, 0.07), blood)

func set_lamps(on: bool) -> void:
	lamps_on = on
	for i in range(lamps.size()):
		lamps[i].visible = on and not (i < lamp_dead.size() and lamp_dead[i])
	for i in range(lamp_glass.size()):
		lamp_glass[i].albedo_color = Color(0.03, 0.03, 0.03) if lamp_dead[i] else (Color(2.6, 2.3, 1.7) if on else Color(0.2, 0.2, 0.18))

## Where the headlight's glass is in the world (0 and 1).
func lamp_position(index: int) -> Vector3:
	return lamp_bulbs[index].global_position

## One of its headlights is shot out: it flickers once and stays dark. False when it was
## out already.
func break_lamp(index: int) -> bool:
	if index < 0 or index >= lamp_bulbs.size() or lamp_dead[index]:
		return false
	lamp_dead[index] = true
	# The other one throws the shadows from now on.
	for i in range(2):
		(lamps[i] as SpotLight3D).shadow_enabled = not lamp_dead[i]
	set_lamps(lamps_on)
	return true

## It has blown up: charred, the driver gone, and some of its parts fly off. Returns what
## flies: [part, offset of its middle, half its size].
func wreck() -> Array:
	wrecked = true
	set_lamps(false)
	var loose: Array = []
	if launcher != null:
		launcher.hide()
	var seat := chassis.get_node_or_null("Driver") as Node3D
	if seat != null:
		seat.hide()
	var char_paint: Dictionary = {}
	for part in body_parts:
		if not is_instance_valid(part):
			continue
		for i in range(part.mesh.get_surface_count()):
			var had := part.get_active_material(i) as BaseMaterial3D
			if had == null:
				continue
			if not char_paint.has(had):
				var burnt := had.duplicate() as BaseMaterial3D
				burnt.albedo_color = Color(0.2, 0.17, 0.15)
				burnt.roughness = 0.95
				char_paint[had] = burnt
			part.set_surface_override_material(i, char_paint[had])
	for item in [reel, pipe]:
		loose.append(item)
	for i in [0, 3]:
		wheels[i]["gone"] = true
		loose.append(wheels[i].spin)
	smoke.position = Vector3(0, 2.6, 0.6)
	smoke.scale_amount_max = 3.6
	smoke.scale_amount_min = 1.4
	return loose

# ---------------------------------------------------------------- what Infected asks for

func animate(delta: float, speed: float) -> void:
	# (Frozen in the test room: it stands with its engine running.)
	ride(delta, speed, 0.0, 0.0, 0.0)

func attack(duration: float, _strike_at: float = 0.5, _clip_name: String = "") -> String:
	busy_left = duration
	return ""

func pick_attack() -> String:
	return ""

func pick_flinch() -> String:
	return ""

func hit(from_side: float, strength: float = 1.0) -> void:
	jolt_rate += Vector2(from_side * 2.0, -1.0) * clampf(strength * 3.0, 0.1, 1.0)

func stagger(_heavy: bool, _clip_name: String = "") -> float:
	return 0.0

func scream(_clip_name: String = "scream") -> float:
	return 0.0

func menace(_clip_name: String, _hold: float) -> void:
	pass

func idle_act(_clip_name: String, _hold: float) -> void:
	pass

func wake() -> void:
	pass

func pick_death(_forward: bool, _headshot: bool = false, _side: float = 0.0, _hard: bool = false) -> String:
	return "death"

func die(_clip_name: String) -> void:
	dying = true

func topple(_fling: Vector3, _headshot: bool = false, _after_fall: bool = false) -> bool:
	return true

func dissolve() -> void:
	pass

func sever(_part: String) -> Node3D:
	return null

func set_buffed(_on: bool) -> void:
	pass

func set_shell(_state: String) -> void:
	pass

func head_position() -> Vector3:
	if skeleton == null or int(bones.get("Head", -1)) < 0:
		return global_position + Vector3.UP * 2.8
	return skeleton.global_transform * (skeleton.get_bone_global_pose(bones.Head) * Vector3.ZERO) + Vector3.UP * 0.1

func skull_position() -> Vector3:
	return head_position()

func chest_position() -> Vector3:
	if skeleton == null or int(bones.get("Spine2", -1)) < 0:
		return global_position + Vector3.UP * 2.4
	return skeleton.global_transform * skeleton.get_bone_global_pose(bones.Spine2).origin
