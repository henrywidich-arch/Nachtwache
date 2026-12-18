class_name FireLook
extends RefCounted
## (v1.02, Henry) How fire looks: flames, smoke and embers out of films of real simulated fire
## (assets/fire, Unity Labs, CC0) in place of the soft glowing sheets there were before.
##
## THE OLD FIRE IS STILL THERE: set NEW to false and everything that burns looks as it did up
## to v1.01. `--old-fire` after the `--` does the same for one start.
const NEW := true

const FLAME_SHADER := preload("res://scripts/fire_flame.gdshader")
const SMOKE_SHADER := preload("res://scripts/fire_smoke.gdshader")

static var asked := -1
static var sheets: Dictionary = {}

static func on() -> bool:
	if asked < 0:
		asked = 1 if NEW and not "--old-fire" in OS.get_cmdline_user_args() else 0
	return asked == 1

## The sheets fire is drawn with, one of each kind for the whole game.
##   flame  a tongue that stands on its particle, 1 m wide and 2 m tall
##   blaze  the same for big fires: every second one a broad, soft body of fire
##   jet    a ball of fire that tumbles, for streams and bursts
##   smoke  a cloud; ember a glowing speck
static func sheet(kind: String) -> QuadMesh:
	if sheets.has(kind):
		return sheets[kind]
	var quad := QuadMesh.new()
	match kind:
		"flame", "blaze":
			quad.size = Vector2(1.0, 2.0)
			quad.center_offset = Vector3(0, 0.88, 0)
			var paint := ShaderMaterial.new()
			paint.shader = FLAME_SHADER
			paint.set_shader_parameter("film_a", load("res://assets/fire/flame_small.png"))
			paint.set_shader_parameter("film_b", load("res://assets/fire/flame_big.png"))
			paint.set_shader_parameter("share_b", 0.45 if kind == "blaze" else 0.0)
			quad.material = paint
		"jet":
			quad.size = Vector2(1.5, 1.5)
			var paint := ShaderMaterial.new()
			paint.shader = FLAME_SHADER
			paint.set_shader_parameter("film_a", load("res://assets/fire/fireball.png"))
			paint.set_shader_parameter("film_b", load("res://assets/fire/flame_small.png"))
			paint.set_shader_parameter("grid_a", Vector2(8, 8))
			paint.set_shader_parameter("grid_b", Vector2(15, 4))
			# Tongues torn off and tumbling give the stream its threads, the balls its body.
			paint.set_shader_parameter("share_b", 0.85)
			paint.set_shader_parameter("run", 20.0)
			paint.set_shader_parameter("upright", false)
			paint.set_shader_parameter("power", 0.5)
			paint.set_shader_parameter("power_b", 1.5)
			paint.set_shader_parameter("body", 0.3)
			paint.set_shader_parameter("tint", Color(1.0, 0.78, 0.52))
			quad.material = paint
		"smoke":
			quad.size = Vector2(1.6, 1.6)
			var paint := ShaderMaterial.new()
			paint.shader = SMOKE_SHADER
			paint.set_shader_parameter("film", load("res://assets/fire/smoke.png"))
			quad.material = paint
			# Behind the flames it rises from, whatever the order of their centres.
			paint.render_priority = -1
		"ember":
			quad.size = Vector2(1.0, 1.0)
			var paint := StandardMaterial3D.new()
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			paint.billboard_keep_scale = true
			paint.vertex_color_use_as_albedo = true
			paint.albedo_color = Color(3.4, 1.5, 0.45)
			var dot := GradientTexture2D.new()
			var fall := Gradient.new()
			fall.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
			dot.gradient = fall
			dot.width = 16
			dot.height = 16
			dot.fill = GradientTexture2D.FILL_RADIAL
			dot.fill_from = Vector2(0.5, 0.5)
			dot.fill_to = Vector2(0.5, 0.0)
			paint.albedo_texture = dot
			quad.material = paint
	sheets[kind] = quad
	return quad

static func _ramp(offsets: Array, colors: Array) -> Gradient:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array(offsets)
	ramp.colors = PackedColorArray(colors)
	return ramp

## Flames that stand where they are born and play their film; off until switched on.
## `size`: 1 is a tongue about a metre and a half tall.
static func flames(amount: int, size: float, kind: String = "flame") -> CPUParticles3D:
	var fire := CPUParticles3D.new()
	fire.mesh = sheet(kind)
	fire.amount = maxi(1, amount)
	fire.lifetime = 1.3
	fire.lifetime_randomness = 0.25
	fire.local_coords = false
	fire.direction = Vector3.UP
	fire.spread = 20.0
	fire.gravity = Vector3.ZERO
	fire.initial_velocity_min = 0.0
	fire.initial_velocity_max = 0.18 * size
	fire.anim_offset_max = 1.0
	fire.scale_amount_min = 0.6 * size
	fire.scale_amount_max = 1.1 * size
	fire.scale_amount_curve = _curve([Vector2(0.0, 0.6), Vector2(0.35, 1.0), Vector2(1.0, 0.8)])
	fire.color_ramp = _ramp([0.0, 0.2, 0.65, 1.0], [Color(1, 1, 1, 0), Color(1, 1, 1, 0.95), Color(1, 0.9, 0.8, 0.8), Color(1, 0.6, 0.4, 0)])
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.emitting = false
	return fire

## Balls of fire that fly: streams, bursts, the trail of a bullet.
static func jet(amount: int, lifetime: float) -> CPUParticles3D:
	var fire := CPUParticles3D.new()
	fire.mesh = sheet("jet")
	fire.amount = amount
	fire.lifetime = lifetime
	fire.lifetime_randomness = 0.3
	fire.local_coords = false
	fire.direction = Vector3.UP
	fire.angle_max = 360.0
	fire.angular_velocity_min = -90.0
	fire.angular_velocity_max = 90.0
	fire.anim_offset_max = 1.0
	fire.color_ramp = _ramp([0.0, 0.1, 0.5, 1.0], [Color(1, 1, 1, 0), Color(1, 0.97, 0.88, 0.85), Color(1, 0.82, 0.6, 0.75), Color(0.85, 0.42, 0.2, 0)])
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.emitting = false
	return fire

## Dark smoke that rolls up from a fire this wide; its underside glows while it is young.
static func smoke(amount: int, radius: float, size: float) -> CPUParticles3D:
	var cloud := CPUParticles3D.new()
	cloud.mesh = sheet("smoke")
	cloud.amount = amount
	cloud.lifetime = 2.6 + size
	cloud.lifetime_randomness = 0.2
	cloud.local_coords = false
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cloud.emission_sphere_radius = radius * 0.45
	cloud.position.y = 1.1 * size
	cloud.direction = Vector3.UP
	cloud.spread = 14.0
	cloud.gravity = Vector3(0.22, 0.35, 0.1)
	cloud.initial_velocity_min = 0.8 * sqrt(size)
	cloud.initial_velocity_max = 1.5 * sqrt(size)
	cloud.angle_max = 360.0
	cloud.angular_velocity_min = -14.0
	cloud.angular_velocity_max = 14.0
	cloud.anim_offset_max = 1.0
	cloud.scale_amount_min = 1.1 * size
	cloud.scale_amount_max = 1.8 * size
	cloud.scale_amount_curve = _curve([Vector2(0.0, 0.45), Vector2(0.4, 1.0), Vector2(1.0, 1.9)])
	cloud.color_ramp = _ramp([0.0, 0.14, 0.4, 1.0], [Color(0.28, 0.1, 0.03, 0), Color(0.16, 0.07, 0.035, 0.6), Color(0.045, 0.042, 0.04, 0.6), Color(0.08, 0.08, 0.08, 0)])
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.emitting = false
	return cloud

## Glowing specks that are carried up and drift away.
static func embers(amount: int, radius: float, size: float) -> CPUParticles3D:
	var sparks := CPUParticles3D.new()
	sparks.name = "Embers"
	sparks.mesh = sheet("ember")
	sparks.amount = amount
	sparks.lifetime = 2.2
	sparks.lifetime_randomness = 0.5
	sparks.local_coords = false
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = radius * 0.7
	sparks.position.y = 0.5 * size
	sparks.direction = Vector3.UP
	sparks.spread = 35.0
	sparks.gravity = Vector3(0.3, 0.7, 0.15)
	sparks.initial_velocity_min = 0.5
	sparks.initial_velocity_max = 2.2 * sqrt(size)
	sparks.scale_amount_min = 0.012
	sparks.scale_amount_max = 0.032
	sparks.color_ramp = _ramp([0.0, 0.1, 0.6, 1.0], [Color(1, 1, 1, 0), Color.WHITE, Color(0.8, 0.45, 0.3, 0.9), Color(0.4, 0.06, 0.02, 0)])
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.emitting = false
	return sparks

## The unrest of firelight, about 1: it breathes and now and then jumps, where a new number
## every frame would only buzz. `seed`: so that two fires do not beat together.
static func flicker(seed: float) -> float:
	var t := Time.get_ticks_msec() * 0.001 + seed * 17.0
	return 1.0 + 0.13 * sin(t * 7.3) + 0.09 * sin(t * 12.7 + 1.3) + 0.07 * sin(t * 23.1 + seed) * sin(t * 2.1)

## Flames on a burning body (see Effects.body_flames). They stay with it; `trailing` ones
## are left behind as it runs.
static func on_body(height: float, girth: float) -> CPUParticles3D:
	var size := clampf(height / 1.8, 0.45, 1.6)
	var fire := flames(11, 0.5 * size)
	fire.local_coords = true
	fire.lifetime = 0.95
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fire.emission_box_extents = Vector3(girth * 0.65, height * 0.3, girth * 0.65)
	fire.position.y = height * 0.4
	return fire

## A fire on the ground (see Effects.fire_pool). `size`: how big its flames are.
static func pool(holder: Node3D, radius: float, size: float) -> Dictionary:
	var fire := flames(int(6.0 + radius * radius * 4.0), size * 0.95, "blaze" if size > 1.2 else "flame")
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	fire.emission_ring_axis = Vector3.UP
	fire.emission_ring_height = 0.02
	fire.emission_ring_radius = radius * 0.86
	fire.emission_ring_inner_radius = 0.0
	holder.add_child(fire)
	var cloud := smoke(12, radius, size)
	holder.add_child(cloud)
	var sparks := embers(int(8.0 + 6.0 * size), radius, size)
	holder.add_child(sparks)
	for part: CPUParticles3D in [fire, cloud, sparks]:
		part.emitting = true
	return {"flames": fire, "smoke": cloud, "embers": sparks}

static func _curve(points: Array) -> Curve:
	var curve := Curve.new()
	for point: Vector2 in points:
		curve.add_point(point)
	return curve
