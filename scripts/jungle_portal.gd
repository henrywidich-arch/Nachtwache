class_name JunglePortal
extends Node3D
## The way into the secret jungle and out of it (JungleLevel). In the facility (`home`) it
## stands in a frame of old stone that does not belong there, wrapped in vines, with leaves
## on the floor round it and monkey calls coming out of it now and then; in the jungle it
## fills the stone gate in the south. It looks along its -z: whoever comes out of it comes
## out on that side. Stepping into it carries the survivor of this machine (on the host
## also the squad's bots) to the other side.

const WIDE := 2.3
const TALL := 3.1
const COOLDOWN := 2.5

## Until when (ms) nobody goes through again: no going straight back by accident.
static var rest_until := 0

var home := true
var jungle: JungleLevel
## Where the gate's portal sends one back to (the facility's portal, see JungleLevel.enter).
var back_to := Vector3.INF
var back_yaw := 0.0
var light: OmniLight3D
var call_left := 6.0
var voice: AudioStreamPlayer3D
var clock := 0.0
var used := 0

const SWIRL := """shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec3 deep : source_color = vec3(0.05, 0.35, 0.12);
uniform vec3 bright : source_color = vec3(0.95, 0.85, 0.35);
void fragment() {
	vec2 p = (UV - vec2(0.5)) * vec2(1.0, 1.35);
	float r = length(p);
	float a = atan(p.y, p.x);
	float swirl = sin(a * 5.0 + r * 18.0 - TIME * 3.0) * 0.5 + 0.5;
	float rings = sin(r * 40.0 - TIME * 5.0) * 0.5 + 0.5;
	float edge = 1.0 - smoothstep(0.42, 0.5, r);
	float core = 1.0 - smoothstep(0.0, 0.45, r);
	vec3 col = mix(deep, bright, swirl * 0.6 + rings * 0.15 + core * 0.4);
	ALBEDO = col * (0.6 + core * 1.4);
	ALPHA = edge * (0.55 + swirl * 0.3);
}
"""

func _ready() -> void:
	var disc := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(WIDE, TALL)
	disc.mesh = quad
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = SWIRL
	disc.material_override = paint
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position = Vector3(0, TALL * 0.5 + 0.05, 0)
	add_child(disc)
	light = OmniLight3D.new()
	light.light_color = Color(0.55, 1.0, 0.45)
	light.light_energy = 1.6
	light.omni_range = 7.0
	light.position = Vector3(0, 1.6, -0.6)
	add_child(light)
	var motes := CPUParticles3D.new()
	motes.amount = 26
	motes.lifetime = 3.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(WIDE * 0.4, TALL * 0.4, 0.1)
	motes.direction = Vector3(0, 0.2, -1)
	motes.spread = 35.0
	motes.initial_velocity_min = 0.3
	motes.initial_velocity_max = 0.9
	motes.gravity = Vector3(0, -0.15, 0)
	motes.scale_amount_min = 0.03
	motes.scale_amount_max = 0.07
	var mote := SphereMesh.new()
	mote.radius = 0.5
	mote.height = 1.0
	mote.radial_segments = 4
	mote.rings = 2
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.6, 2.2, 0.8)
	mote.material = glow
	motes.mesh = mote
	motes.position = Vector3(0, TALL * 0.5, 0)
	add_child(motes)
	if home:
		_frame()
		voice = AudioStreamPlayer3D.new()
		voice.bus = "Field"
		voice.unit_size = 4.0
		voice.max_distance = 34.0
		voice.position = Vector3(0, 1.6, 0.4)
		add_child(voice)

## Where one comes out of it, on its front side.
func exit_spot() -> Vector3:
	return global_position - global_basis.z * 2.4

func _stone() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	var file := "res://assets/hive/tex/old_stone_wall_diff.jpg"
	if ResourceLoader.exists(file):
		paint.albedo_texture = load(file)
	paint.albedo_color = Color(0.72, 0.72, 0.62)
	paint.uv1_triplanar = true
	paint.uv1_scale = Vector3.ONE * 0.6
	paint.roughness = 0.95
	return paint

func _part(mesh: Mesh, at: Vector3, paint: Material, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = paint
	part.position = at
	part.rotation = turn
	add_child(part)
	return part

## The frame of old stone with vines on it.
func _frame() -> void:
	var stone := _stone()
	var post := BoxMesh.new()
	post.size = Vector3(0.6, TALL + 0.3, 0.7)
	for side in [-1.0, 1.0]:
		_part(post, Vector3(side * (WIDE * 0.5 + 0.3), (TALL + 0.3) * 0.5, 0), stone)
	var lintel := BoxMesh.new()
	lintel.size = Vector3(WIDE + 1.6, 0.6, 0.85)
	_part(lintel, Vector3(0, TALL + 0.55, 0), stone)
	var cap := BoxMesh.new()
	cap.size = Vector3(1.2, 0.45, 0.7)
	_part(cap, Vector3(0, TALL + 1.05, 0), stone)
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.2, 0.36, 0.13)
	green.roughness = 0.8
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	for i in range(7):
		var vine := CylinderMesh.new()
		vine.top_radius = 0.035
		vine.bottom_radius = 0.03
		vine.height = dice.randf_range(1.2, TALL + 0.6)
		vine.radial_segments = 5
		var x := (WIDE * 0.5 + 0.3 + dice.randf_range(-0.32, 0.32)) * (-1.0 if i % 2 == 0 else 1.0)
		_part(vine, Vector3(x, TALL + 0.8 - vine.height * 0.5, -0.38 if i % 3 == 0 else 0.38), green, Vector3(dice.randf_range(-0.1, 0.1), 0, dice.randf_range(-0.12, 0.12)))
	for i in range(6):
		var tuft := SphereMesh.new()
		tuft.radius = dice.randf_range(0.25, 0.45)
		tuft.height = tuft.radius * 1.2
		tuft.radial_segments = 8
		tuft.rings = 4
		_part(tuft, Vector3(dice.randf_range(-WIDE * 0.5 - 0.5, WIDE * 0.5 + 0.5), TALL + 0.85 + dice.randf_range(-0.1, 0.2), dice.randf_range(-0.3, 0.3)), green)

## Jungle on the floor of the lab round it: leaves and a smear of mud.
func leak(_map: Node) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 1234
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	var leaf := QuadMesh.new()
	leaf.size = Vector2(0.2, 0.09)
	many.mesh = leaf
	many.instance_count = 60
	for i in range(60):
		var a := dice.randf() * TAU
		var r := sqrt(dice.randf()) * 3.0
		var at := Vector3(cos(a) * r, 0.015 + i * 0.0002, -absf(sin(a) * r) - 0.2)
		var turn := Basis(Vector3.UP, dice.randf() * TAU) * Basis(Vector3.RIGHT, -PI * 0.5)
		many.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * dice.randf_range(0.7, 1.5)), at))
		many.set_instance_color(i, Color(0.1, 0.2, 0.06).lerp(Color(0.28, 0.2, 0.07), dice.randf() * 0.7))
	var leaves := MultiMeshInstance3D.new()
	leaves.multimesh = many
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 1.0
	paint.metallic_specular = 0.15
	leaves.material_override = paint
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(leaves)
	var mud := MeshInstance3D.new()
	var smear := CylinderMesh.new()
	smear.top_radius = 1.6
	smear.bottom_radius = 1.6
	smear.height = 0.01
	smear.radial_segments = 16
	mud.mesh = smear
	var brown := StandardMaterial3D.new()
	brown.albedo_color = Color(0.18, 0.13, 0.08, 0.7)
	brown.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	brown.roughness = 0.35
	mud.material_override = brown
	mud.position = Vector3(0, 0.008, -1.0)
	mud.scale = Vector3(1.0, 1.0, 0.75)
	add_child(mud)

func _physics_process(delta: float) -> void:
	clock += delta
	if light != null:
		light.light_energy = 1.5 + sin(clock * 2.3) * 0.25 + sin(clock * 5.7) * 0.1
	if jungle == null:
		return
	var game := jungle._game()
	if game == null or not is_instance_valid(game.player):
		return
	var player: Survivor = game.player
	var local := to_local(player.global_position)
	if home and voice != null:
		call_left -= delta
		if call_left <= 0.0:
			call_left = randf_range(9.0, 18.0)
			if local.length() < 32.0:
				voice.stream = MonkeyVoice.pick(["hoo", "chatter", "hoo"].pick_random())
				voice.pitch_scale = randf_range(0.95, 1.1)
				voice.play()
	if Time.get_ticks_msec() < rest_until or player.down:
		return
	if absf(local.z) < 0.55 and absf(local.x) < WIDE * 0.5 and local.y > -0.6 and local.y < TALL:
		rest_until = Time.get_ticks_msec() + int(COOLDOWN * 1000.0)
		used += 1
		if home:
			jungle.enter(self)
		else:
			jungle.leave()
