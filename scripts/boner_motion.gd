extends RefCounted
## Per-instance pose pass for the test-room Boner. All coordinates in unscaled skeleton
## space (+Z forward). The imported tracks, gameplay clock and other instances stay intact.
const STRIDE := 1.16
const STANCE := 0.60
var cycle := 0.0
var walking := 0.0
var weight := 0.0
var saved := Vector3.INF
var elapsed := 0.0

func step(body: InfectedVisual, delta: float, speed: float) -> void:
	elapsed += delta
	var moving := body.state == "move" and not body.dying
	weight = move_toward(weight, 1.0 if moving else 0.0, delta * 5.5)
	walking = move_toward(walking, smoothstep(0.08, 0.72, speed) if moving else 0.0, delta * 4.8)
	if moving:
		cycle = fposmod(cycle + maxf(speed, 0.0) * delta / (body.model_scale * STRIDE), 1.0)

func restore(body: InfectedVisual) -> void:
	if saved != Vector3.INF:
		body.skeleton.set_bone_pose_position(body.rig.pelvis.index, saved)
		saved = Vector3.INF

# Set a model-space orientation through the same reversible stack as hit reactions.
func _turn(b: InfectedVisual, bone: int, goal: Quaternion, factor: float) -> void:
	var s := b.skeleton
	if not b.posed.has(bone):
		b.posed[bone] = s.get_bone_pose_rotation(bone)
	var source := s.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	var delta := source.inverse() * source.slerp(goal, factor)
	s.set_bone_pose_rotation(bone, (s.get_bone_pose_rotation(bone) * delta).normalized())

func _aim(b: InfectedVisual, index: int, child: int, direction: Vector3, factor: float) -> void:
	var rest := b.skeleton.get_bone_global_rest(index)
	var axis := b.skeleton.get_bone_global_rest(child).origin - rest.origin
	_turn(b, index, Quaternion(axis.normalized(), direction.normalized()) * rest.basis.get_rotation_quaternion(), factor)

# Plant for 60% of a stride. The swing catches up with zero relative velocity
# at lift-off and landing. Solve knee position from the actual thigh and shin.
func _leg(b: InfectedVisual, leg: Dictionary, side: float, w: float) -> void:
	var s := b.skeleton
	var thigh: int = leg.thigh.index
	var shin: int = leg.shin.index
	var foot: int = leg.foot.index
	var t := fposmod(cycle + (0.5 if side < 0 else 0.0), 1.0)
	var u := clampf((t - STANCE) / (1.0 - STANCE), 0.0, 1.0)
	var lift := sin(PI * u)
	var reach := STRIDE * (STANCE * 0.5 - t + smoothstep(0.0, 1.0, u))
	var ankle := s.get_bone_global_rest(foot).origin
	ankle.x = side * (0.205 + 0.045 * lift * walking)
	ankle.z = lerpf(0.095 * side, reach, walking) - 0.035
	ankle.y += lift * lift * (0.135 if side > 0 else 0.088) * walking
	var hip := s.get_bone_global_pose(thigh).origin
	var a := s.get_bone_rest(shin).origin.length()
	var c := s.get_bone_rest(foot).origin.length()
	var axis := (ankle - hip).normalized()
	var d := clampf(hip.distance_to(ankle), 0.1, a + c - 0.001)
	var along := (a*a - c*c + d*d) / (2.0*d)
	var pole := Vector3(side * 0.28, 0, 1).slide(axis).normalized()
	var knee := axis * along + pole * sqrt(maxf(0, a*a - along*along))
	_aim(b, thigh, shin, knee, w)
	_aim(b, shin, foot, axis * d - knee, w)
	var roll := walking * lift * (0.34 - 0.54 * u)
	_turn(b, foot, Quaternion(Vector3.RIGHT, roll) * s.get_bone_global_rest(foot).basis.get_rotation_quaternion(), w)

func pose(b: InfectedVisual) -> void:
	var w := smoothstep(0.0, 1.0, weight)
	var p := cycle * TAU
	var swing := cos(p - 0.32)
	var transfer := sin(p - 0.15)
	var breath := sin(elapsed * 2.45) * 0.72 + sin(elapsed * 4.9 - 0.6) * 0.28
	var idle := 1.0 - walking
	var load := pow(0.5 + 0.5 * cos(2.0*p - 0.86), 2.0) * walking
	if w > 0.0:
		var hips: int = b.rig.pelvis.index
		saved = b.skeleton.get_bone_pose_position(hips)
		var shift := 0.079 * transfer * walking + idle * (0.046 + 0.017 * breath)
		var height := 1.003 - load * 0.058 - idle * (0.024 + 0.013 * breath)
		b.skeleton.set_bone_pose_position(hips, saved.lerp(Vector3(shift, height, -0.055), w))
		_turn(b, hips, Quaternion.from_euler(Vector3(0.08, -0.18 * swing * walking, -0.075 * transfer * walking)), w)
		for i in 2:
			var side := 1.0 if i == 1 else -1.0
			_leg(b, b.rig.legs[i], side, w)
		var coil := 0.31 * walking * swing - idle * (0.13 + 0.09 * breath)
		var bend := 0.12 + load * 0.14 + 0.085 * breath * idle
		var tilt := -0.12 * transfer * walking + idle * 0.105
		for vertebra in b.rig.spine:
			b._nudge(vertebra.index, Vector3(bend, coil, tilt) * w / b.rig.spine.size())
		# The skull tracks the player while the plated shoulders rotate underneath it.
		b._nudge(b.rig.head.index, Vector3(-bend - 0.09, -coil * 0.68 + 0.12 * sin(elapsed * 1.54) * idle, -tilt * 0.68) * w)
		var skull: int = b.rig.head.index
		var focus := Quaternion.from_euler(Vector3(0.13 + load * 0.09, 0.045 * swing, 0.06 * transfer))
		_turn(b, skull, focus * b.skeleton.get_bone_global_rest(skull).basis.get_rotation_quaternion(), 0.78 * walking * w)
		for i in 2:
			var arm: Dictionary = b.rig.arms[i]
			var side := 1.0 if i == 1 else -1.0
			var arc := -side * cos(p - 0.57) * walking
			var drag := -side * cos(p - 1.04) * walking
			var high := 0.25 if i == 1 else 0.0
			b._nudge(arm.clav.index, Vector3(0, -side * arc * 0.15, side * (high - load * 0.17)) * w)
			_aim(b, arm.upper.index, arm.fore.index, Vector3(side * (0.46 + high), -0.93, arc * 0.62 - 0.18), w)
			_aim(b, arm.fore.index, arm.hand.index, Vector3(-side * 0.19, -0.81 + high, 0.39 + high + drag * 0.56 + breath * idle * 0.14), w)
			b._nudge(arm.hand.index, Vector3(0.2 * drag + 0.1, 0, side * 0.15) * w)
	if b.state == "attack" and b.player.current_animation != "":
		var clip := b.player.current_animation
		var impact := float(b._clip(clip).strike)
		var t := b.player.current_animation_position - impact
		var wind := smoothstep(-0.56, -0.23, t) * (1.0 - smoothstep(-0.23, 0.0, t))
		var follow := smoothstep(-0.09, 0.09, t) * (1.0 - smoothstep(0.09, 0.48, t))
		var heavy := clip == "bon_cleave"
		var twist := (0.16 if heavy else 0.33) * (wind - follow)
		for vertebra in b.rig.spine:
			b._nudge(vertebra.index, Vector3((follow - wind) * (0.29 if heavy else 0.14), twist, -twist * 0.45) / b.rig.spine.size())
		b._nudge(b.rig.head.index, Vector3(0.18 * wind - 0.12 * follow, -twist * 0.65, 0))
	elif b.player.current_animation == "bon_roar":
		var u := b.player.current_animation_position / b.player.current_animation_length
		var swell := sin(PI * u)
		b._nudge(b.rig.head.index, Vector3(-0.31 + sin(42.0*u)*0.043, 0.16*sin(TAU*u), 0.0) * swell)
		for i in 2:
			b._nudge(b.rig.arms[i].upper.index, Vector3(0, 0, (0.38 if i == 1 else -0.38) * swell))
