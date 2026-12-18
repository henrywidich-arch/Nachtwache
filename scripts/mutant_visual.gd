class_name MutantVisual
extends InfectedVisual
## The bodies of the six mutants (Mutant): InfectedVisual with their own acts, the
## Aberration's arm that stretches, and the Riplasher's veil.

## What each act and each roar plays: [clip, seconds it lasts].
const ACTS := {"lash": "abr_lash", "spit": "ama_spit", "cast": "spo_cast"}
const ROARS := {"boner": "bon_roar", "amalgam": "ama_roar", "riplasher": "rip_roar"}
## The stretching arm (1: the body's left): seconds until it is out, how long it stays out,
## and until it is back; how much of its thickness it keeps.
const ARM := 1
const OUT := 0.3
const STAYS := 0.16
const BACK := 0.55
## What is left to be seen of the veiled one.
const VEIL := 0.9

# Only assigned to the alternate specimen in the test room.
const AlternateMotion = preload("res://scripts/boner_motion.gd")
var comparison: AlternateMotion
var rush_blend := 0.0
var focus := 0.0
var ground_speed := 0.0
var gait_weight := 0.0
var foot_phase := 0.0
var foot_weight := 0.0
var sneak := 0.0
var contact_left := 0.0
var recovery_rate := 1.0

func attack(duration: float, strike_at: float = 0.36, clip_name: String = "") -> String:
	var clip := super(duration, strike_at, clip_name)
	if clip != "" and comparison == null:
		contact_left = strike_at
		# Keep the follow-through moving until the next blend, even on the short jab.
		var remaining := player.current_animation_length - float(_clip(clip).strike)
		recovery_rate = remaining / (maxf(0.1, duration - strike_at) * maxf(0.1, player.get_playing_speed()))
		if kind != "amalgam":
			# Avoid holding the last frame or speeding a short recoil into a snap.
			recovery_rate = clampf(recovery_rate,0.65,1.35)
	return clip

func _stride(speed: float, delta: float) -> void:
	if kind == "amalgam":
		# Use actual ground speed on both peers. Hysteresis keeps a single
		# uneven step from restarting the heavy walk during a burst.
		moves.run = "run" if speed > (3.85 if gait == "run" else 4.45) else "ama_walk"
	super(speed, delta)
	foot_weight = move_toward(foot_weight, move, delta * 6.5)
	if gait != "" and player.current_animation_length > 0.0:
		foot_phase = TAU * player.current_animation_position / player.current_animation_length

func _amalgam_pose() -> void:
	var spine: Array = rig.spine
	if rush_blend > 0.01:
		for bone in spine:
			_nudge(bone.index, Vector3(0.30 * rush_blend / spine.size(), 0, 0))
		_nudge(rig.neck.index, Vector3(-0.22 * rush_blend, 0, 0))
	if focus <= 0.01:
		return
	if travel_clip == "ama_slash":
		# Ease the very deep backswing out before the hand crosses the target.
		var counter := 0.78 * focus * smoothstep(0.0, 0.14, contact_left)
		for bone in spine:
			_nudge(bone.index, Vector3(0, counter / spine.size(), 0))
	elif travel_clip == "ama_smash":
		# Bring the descending fist in from the side toward the centre line.
		var inward := -0.46 * focus * (1.0 - smoothstep(0.0, 0.24, contact_left))
		for bone in spine:
			_nudge(bone.index, Vector3(0, inward / spine.size(), 0))
	# Counter the clip's wind-up in skeleton space (+Z forward). Let the
	# shoulders keep most of their twist while the neck follows the prey.
	var head: int = rig.head.index
	var pose := skeleton.get_bone_global_pose(head).basis.orthonormalized()
	var rest := skeleton.get_bone_global_rest(head).basis.orthonormalized()
	var forward := pose * (rest.inverse() * Vector3.BACK)
	# A near-vertical head at the top of the smash makes yaw alone unstable.
	# Rotate around one shared axis toward the survivor below eye level.
	var target := Vector3(0, -0.18, 1).normalized()
	for bone in spine:
		_focus_bone(bone.index, forward, target, 0.32 / spine.size())
	_focus_bone(rig.neck.index, forward, target, 0.36)
	_focus_bone(head, forward, target, 0.24)

func _focus_bone(index: int, forward: Vector3, target: Vector3, share: float) -> void:
	if not posed.has(index):
		posed[index] = skeleton.get_bone_pose_rotation(index)
	_point(index, forward, target, share * focus)

func _life() -> void:
	if comparison == null or dying or loose_body:
		super()
		if dying or loose_body or skeleton == null or not rig.has("spine"):
			return
		if kind == "amalgam":
			_amalgam_pose()
		elif gait_weight > 0.001:
			_creature_pose()
	else:
		comparison.pose(self)

# Additive rotations in skeleton space. Follow the actual foot cycle, not a second
# free-running animation. The base class restores every offset before sampling.
func _creature_pose() -> void:
	var step := sin(foot_phase) * foot_weight
	var load_step := cos(2.0 * foot_phase) * foot_weight
	var breath := sin(clock * 1.65)
	var trunk := Vector3.ZERO
	var head := Vector3.ZERO
	var left := Vector3.ZERO
	var right := Vector3.ZERO
	match kind:
		"riplasher":
			# Hips stay over planted feet. Lower the chest, keep the gaze level
			# and draw the claws in while veiled, then uncoil before contact.
			var stalk := 0.38 + 0.62 * sneak
			trunk = Vector3(0.39 + 0.025 * load_step, step * 0.11, -step * 0.065) * stalk
			head = Vector3(-trunk.x * 0.86, -trunk.y + 0.065 * sin(clock * 1.2), -trunk.z)
			left = Vector3(-0.2 - 0.10 * step, -0.13, 0.12) * stalk
			right = Vector3(-0.2 + 0.10 * step, 0.13, -0.12) * stalk
		"boner":
			trunk = Vector3(0.12 + load_step * 0.055, step * 0.15, step * 0.095)
			head = Vector3(-0.08, -step * 0.10, -trunk.z * 0.5)
			left.x = step * 0.18
			right.x = -step * 0.18
		"stitchborn":
			trunk = Vector3(0.21 * foot_weight, -0.12 * step, 0.11 + 0.05 * step)
			head = Vector3(-trunk.x * 0.65, 0.07 * step, -0.15)
			left = Vector3(-0.27, 0, 0.14)
			right = Vector3(0.14 + 0.21 * step, 0, -0.07)
		"sporehost":
			trunk = Vector3(0.17 + breath * 0.07, 0.04 * step, 0.09 * sin(clock * 1.1))
			head = Vector3(-0.08 - breath * 0.08, 0, -trunk.z * 0.6)
			left.z = 0.12 + breath * 0.10
			right.z = -left.z
		"aberration":
			trunk = Vector3(0.11, 0.13 + step * 0.08, 0.13 + step * 0.055)
			head = Vector3(-0.06, -trunk.y, -0.11)
			left = Vector3(-0.16 + 0.16 * step, -0.14, 0.19)
			right = Vector3(0.18 - step * 0.12, 0, -0.09)
	var spine: Array = rig.spine
	for bone in spine:
		_nudge(bone.index, trunk * gait_weight / spine.size())
	_nudge(rig.head.index, head * gait_weight)
	_nudge(rig.arms[ARM].upper.index, left * gait_weight)
	_nudge(rig.arms[1-ARM].upper.index, right * gait_weight)

func _unnudge() -> void:
	if comparison != null:
		comparison.restore(self)
	super()

var reach_to := Vector3.ZERO
var reach_clock := -1.0
var stretched: Array[int] = []
var veil_goal := 0.0
var veil_now := 0.0

static func knows(look: String) -> bool:
	return look in Mutant.KINDS

func perform(what: String, seconds: float) -> void:
	if dying or not ACTS.has(what):
		return
	_begin(str(ACTS[what]), 0.18, 1.0, 0.0, seconds, "scream")

func roar() -> void:
	if dying or not ROARS.has(kind):
		return
	_begin(str(ROARS[kind]), 0.2, 1.2, 0.0, player.get_animation(str(ROARS[kind])).length / 1.2 - 0.1, "scream")

## On the wall, for as long as it takes; off it again.
func hang(on: bool) -> void:
	if dying:
		return
	if on:
		_begin("sti_climb", 0.15, 1.5, 0.0, 60.0, "scream")
	else:
		wake()

## Head first over the sill: the body lies down into the window and comes up behind it.
func crawl(seconds: float) -> void:
	var tip := create_tween()
	tip.tween_property(self, "rotation:x", -1.25, seconds * 0.4).set_trans(Tween.TRANS_SINE)
	tip.tween_property(self, "rotation:x", 0.0, seconds * 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func die(clip_name: String) -> void:
	reach_clock = -1.0
	_relax()
	super(clip_name)

func reach(to: Vector3) -> void:
	reach_to = to
	reach_clock = 0.0

func veil(on: bool) -> void:
	veil_goal = VEIL if on else 0.0
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func animate(delta: float, speed: float) -> void:
	_relax()
	ground_speed = lerpf(ground_speed, speed, 1.0 - exp(-delta * 14.0))
	speed = ground_speed
	gait_weight = move_toward(gait_weight, 1.0 if state == "move" else 0.0, delta * (5.0 if state == "move" else 9.0))
	sneak = move_toward(sneak, 1.0 if veil_goal > 0.0 else 0.0, delta * 3.2)
	if state == "attack" and comparison == null:
		if contact_left <= 0.0:
			player.speed_scale = lerpf(player.speed_scale, recovery_rate, 1.0 - exp(-delta * 20.0))
		contact_left -= delta
	if kind == "amalgam":
		rush_blend = move_toward(rush_blend, smoothstep(3.9, 5.4, speed) if state == "move" else 0.0, delta * 5.0)
		focus = move_toward(focus, 1.0 if state == "attack" and contact_left >= -0.035 else 0.0, delta * 8.0)
	if comparison != null:
		comparison.step(self, delta, speed)
	super(delta, speed)
	if not is_equal_approx(veil_now, veil_goal):
		veil_now = move_toward(veil_now, veil_goal, delta * (1.6 if veil_goal > veil_now else 6.0))
		mesh_instance.transparency = veil_now
	if reach_clock >= 0.0:
		reach_clock += delta
		if reach_clock > OUT + STAYS + BACK or dying or loose_body:
			reach_clock = -1.0
		else:
			_stretch(_out())

func _out() -> float:
	if reach_clock < OUT:
		return smoothstep(0.0,1.0,pow(reach_clock / OUT,1.65))
	return 1.0 - smoothstep(0.0, 1.0, (reach_clock - OUT - STAYS) / BACK)

## The joints that were drawn apart go back to where they belong before the clip moves on:
## no clip writes their place.
func _relax() -> void:
	for bone in stretched:
		skeleton.set_bone_pose_position(bone, skeleton.get_bone_rest(bone).origin)
	stretched.clear()

## Turns the arm towards the place it strikes at and draws it as long as it takes.
func _stretch(weight: float) -> void:
	if weight <= 0.001:
		return
	var arm: Dictionary = rig.arms[ARM]
	var upper := int(arm.upper.index)
	var fore := int(arm.fore.index)
	var hand := int(arm.hand.index)
	var place := func(bone: int) -> Vector3: return skeleton.get_bone_global_pose(bone).origin
	var shoulder: Vector3 = place.call(upper)
	var goal: Vector3 = (place.call(hand) as Vector3).lerp(skeleton.global_transform.affine_inverse() * reach_to, weight)
	for bone in [upper, fore]:
		if not posed.has(bone):
			posed[bone] = skeleton.get_bone_pose_rotation(bone)
	_point(upper, place.call(fore) - shoulder, goal - shoulder, weight)
	var elbow: Vector3 = place.call(fore)
	_point(fore, place.call(hand) - elbow, goal - elbow, weight)
	var long := shoulder.distance_to(place.call(fore)) + (place.call(fore) as Vector3).distance_to(place.call(hand))
	var factor := maxf(1.0, shoulder.distance_to(goal) / maxf(0.05, long))
	for bone in [fore, hand]:
		skeleton.set_bone_pose_position(bone, skeleton.get_bone_rest(bone).origin * factor)
		stretched.append(bone)

## How far the hand is from the shoulder, as a share of the arm at rest (for the checks).
func arm_share() -> float:
	var arm: Dictionary = rig.arms[ARM]
	var now := skeleton.get_bone_global_pose(int(arm.upper.index)).origin.distance_to(skeleton.get_bone_global_pose(int(arm.hand.index)).origin)
	var rest := skeleton.get_bone_global_rest(int(arm.upper.index)).origin.distance_to(skeleton.get_bone_global_rest(int(arm.hand.index)).origin)
	return now / rest
