class_name JungleLevel
extends Node3D
## The secret jungle of the second mission. On some nights (HiveLayout.jungle_of) a portal
## glows in a corner of one of the facility's rooms - jungle leaking into the lab: leaves on
## the floor, monkey calls out of it. Whoever steps into it stands in a tropical valley in
## the light of the late afternoon, far from everything else of the map: a muddy river,
## a lagoon with a village of houses on stilts and plank walkways, rice terraces under water,
## bamboo, palms and great trees with vines, and in the north a stepped temple of brick and
## stone with a shrine on top. The monkeys that live there are not well (Monkey): they come
## in three waves out of the trees; when the last has fallen the shrine opens, and its
## treasure is the reward. The old stone gate in the south leads back through the portal.
##
## Built into the map of the second mission like the reactor hall (HiveMap -> declare, then
## build): its own floor and zone ("jungle", with the mood "jungle"), its own ground (a
## height field). The test room visits it (Sandbox.JUNGLE_VISIT).

## Where its middle is, on the floor. Far from everything else of the map.
const AT := Vector3(-700.0, 0.0, 500.0)
const HALF := 80.0
const ZONE := "jungle"
const WATER_Y := -0.32
const RIVER_HALF := 5.0
const LAGOON := Vector2(40.0, 14.0)
const LAGOON_R := 17.0
const TEMPLE := Vector2(0.0, -44.0)
const TIER_H := 1.8
const TIERS := [30.0, 24.0, 18.0, 12.0]
const GATE := Vector2(0.0, 62.0)
const PADDIES := Rect2(-70.0, 18.0, 34.0, 32.0)
const DECK_Y := 1.6
## Where one arrives (local) and which way one looks.
const ARRIVE := Vector3(0.0, 0.2, 57.0)
## The paths, local [x, z] points.
const PATHS := [
	[Vector2(0, 60), Vector2(0, 34), Vector2(0, 18), Vector2(0, 0), Vector2(0, -16), Vector2(0, -21)],
	[Vector2(0, 32), Vector2(10, 29), Vector2(18, 24), Vector2(22, 21)],
	[Vector2(0, 34), Vector2(-14, 33), Vector2(-26, 31), Vector2(-36, 30)],
	[Vector2(-4, -22), Vector2(-16, -24), Vector2(-28, -27)],
	[Vector2(4, -22), Vector2(17, -26), Vector2(28, -29)]
]
## The waves: how many of each kind.
const WAVES := [
	{"monkey": 5, "monkey_thrower": 2},
	{"monkey": 7, "monkey_thrower": 3},
	{"monkey": 6, "monkey_thrower": 3, "ape": 1}
]
const TREASURE := 1500
## The light of the place (the map's moon becomes the sun while one is here).
const SUN_COLOR := Color(1.0, 0.78, 0.52)
const SUN_TURN := Vector3(-24.0, -112.0, 0.0)
const SKY_TOP := Color(0.24, 0.42, 0.64)
const SKY_HORIZON := Color(0.96, 0.7, 0.44)
const SKY_GROUND := Color(0.12, 0.14, 0.09)

var map: HiveMap
var game: Node3D
var level := 0
var noise := FastNoiseLite.new()
var dice := RandomNumberGenerator.new()
## Named places, in the map's coordinates.
var places: Dictionary = {}
## Spots where monkeys come from (map coordinates), with how far above they drop in.
var perches: Array = []
## What stands in the way (local rectangles), so trees keep off it.
var taken: Array[Rect2] = []
var trunks: Array[Vector2] = []
var lamps: Array = []
var materials: Dictionary = {}
## How much of each thing was built (for the checks).
var counts: Dictionary = {}
var chest_lid: Node3D
var chest_light: OmniLight3D
var shrine_glow: StandardMaterial3D
## The fight: "asleep", "waking", "wave", "pause", "cleared".
var stage := "asleep"
var stage_left := 0.0
var wave_index := -1
var monkeys: Array = []
var monkeys_seen := 0
var taken_treasure := false
var clock := 0.0
var here := 0.0
var kept_light: Dictionary = {}
var told_way := false
## The portal in the facility and the gate's way back (JunglePortal).
var portal: JunglePortal
var gate_portal: JunglePortal
## The room of the facility the portal stands in (its id).
var portal_room := ""

static func plan() -> Rect2:
	return Rect2(AT.x - HALF, AT.z - HALF, HALF * 2.0, HALF * 2.0)

## Its floor; called while the map declares its floors.
static func declare(into: HiveMap) -> int:
	return into._floor(ZONE, "DSCHUNGEL", AT.y, plan())

static func build(into: HiveMap, at_level: int) -> JungleLevel:
	var jungle := JungleLevel.new()
	jungle.name = "JungleLevel"
	jungle.map = into
	jungle.level = at_level
	into.add_child(jungle)
	jungle._build()
	return jungle

func w(x: float, y: float, z: float) -> Vector3:
	return AT + Vector3(x, y, z)

# ---------------------------------------------------------------- the ground

func river_z(x: float) -> float:
	return 8.0 + sin(x * 0.045) * 10.0 + sin(x * 0.11) * 3.0

## How far a spot lies from the water (negative in it).
func wet(x: float, z: float) -> float:
	var river := absf(z - river_z(x)) - RIVER_HALF
	var lagoon := Vector2(x, z).distance_to(LAGOON) - LAGOON_R
	return minf(river, lagoon)

func paddy_level(x: float, _z: float) -> float:
	return 0.25 + floorf(clampf((PADDIES.end.x - x) / (PADDIES.size.x / 3.0), 0.0, 2.99)) * 0.55

## The height of the ground at a local spot.
func height(x: float, z: float) -> float:
	var h := maxf(0.04, 0.16 + noise.get_noise_2d(x, z) * 0.32)
	# Flat where something was built: the temple, the gate, the paths.
	var flat := 0.0
	flat = maxf(flat, 1.0 - smoothstep(22.0, 30.0, Vector2(x, z).distance_to(TEMPLE)))
	flat = maxf(flat, 1.0 - smoothstep(7.0, 12.0, Vector2(x, z).distance_to(GATE)))
	flat = maxf(flat, 1.0 - smoothstep(1.5, 3.5, path_distance(x, z)))
	h = lerpf(h, 0.14, flat)
	# The rice terraces: flat fields, a step between them, low dykes round each.
	var inside := PADDIES.grow(-0.01)
	var gap := maxf(maxf(inside.position.x - x, x - inside.end.x), maxf(inside.position.y - z, z - inside.end.y))
	if gap < 4.0:
		var field := paddy_level(clampf(x, PADDIES.position.x, PADDIES.end.x), z)
		var third := PADDIES.size.x / 3.0
		var along := fposmod(PADDIES.end.x - x, third)
		var across := fposmod(z - PADDIES.position.y, PADDIES.size.y * 0.5)
		var dyke := minf(minf(along, third - along), minf(across, PADDIES.size.y * 0.5 - across))
		if gap <= 0.0 and dyke < 0.45:
			field += 0.28
		h = lerpf(field, h, smoothstep(0.0, 4.0, gap))
	# The river and the lagoon: a muddy bed under the water.
	var water := wet(x, z)
	if water < 3.5:
		var bed := -0.78 - clampf(-water / 6.0, 0.0, 1.0) * 0.18
		h = lerpf(bed, h, smoothstep(-1.2, 3.5, water))
	# The hills round the valley.
	var edge := maxf(absf(x), absf(z))
	if edge > 60.0:
		h += pow((edge - 60.0) / 20.0, 1.5) * 11.0 + noise.get_noise_2d(x * 2.0, z * 2.0) * 1.2 * smoothstep(60.0, 70.0, edge)
	return h

func path_distance(x: float, z: float) -> float:
	var best := INF
	var p := Vector2(x, z)
	for line: Array in PATHS:
		for i in range(line.size() - 1):
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var t := clampf((p - a).dot(b - a) / maxf((b - a).length_squared(), 0.001), 0.0, 1.0)
			best = minf(best, p.distance_to(a + (b - a) * t))
	return best

func ground_at(x: float, z: float) -> Vector3:
	return w(x, height(x, z), z)

# ---------------------------------------------------------------- building

func _build() -> void:
	noise.seed = 4711
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	dice.seed = 99173
	_materials()
	map._begin_zone(ZONE, "jungle")
	# The open ground of the valley: the floor the paths and the map in the corner know.
	map._room("jungle_valley", level, Rect2(AT.x - 62.0, AT.z - 62.0, 124.0, 124.0), 14.0, "none", {"outdoor": true})
	_ground()
	_water()
	_bridge()
	_village()
	_temple()
	_brick_tower(Vector2(-30.0, -30.0), 0.2, false)
	_brick_tower(Vector2(30.0, -33.0), -0.15, true)
	_gate()
	_paddies()
	_ruins()
	_trees()
	_ground_cover()
	_lights()
	map._end_zone()
	places["arrive"] = w(ARRIVE.x, ARRIVE.y, ARRIVE.z)
	places["temple_top"] = w(TEMPLE.x, TIER_H * TIERS.size() + 0.1, TEMPLE.y)

## Its named places for the map's `points` (HiveMap._after_build).
func map_points() -> Dictionary:
	return {
		"jungle_arrive": places.arrive, "jungle_temple": places.temple_top, "jungle_treasure": places.get("treasure", places.temple_top),
		"jungle_village": w(LAGOON.x, DECK_Y + 0.1, LAGOON.y), "jungle_paddies": ground_at(-50.0, 30.0)
	}

func _tex(albedo: String, normal: String, metres: float, tint: Color = Color.WHITE, roughness: float = 0.9) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	if ResourceLoader.exists(albedo):
		paint.albedo_texture = load(albedo)
	if normal != "" and ResourceLoader.exists(normal):
		paint.normal_enabled = true
		paint.normal_texture = load(normal)
	paint.albedo_color = tint
	paint.roughness = roughness
	paint.uv1_triplanar = true
	paint.uv1_world_triplanar = true
	paint.uv1_triplanar_sharpness = 5.0
	paint.uv1_scale = Vector3.ONE / metres
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return paint

func _materials() -> void:
	var farm := "res://assets/surfaces/farm/"
	var tex := "res://assets/hive/tex/"
	materials["stone"] = _tex(tex + "old_stone_wall_diff.jpg", tex + "old_stone_wall_nor.jpg", 2.4, Color(0.95, 0.95, 0.9))
	materials["brick"] = _tex(tex + "old_stone_wall_diff.jpg", tex + "old_stone_wall_nor.jpg", 1.4, Color(1.25, 0.72, 0.55))
	materials["cobble"] = _tex(tex + "cobblestone_floor_04_diff.jpg", tex + "cobblestone_floor_04_nor.jpg", 2.0)
	materials["wood"] = _tex(farm + "planks_albedo.jpg", farm + "planks_normal.jpg", 2.0, Color(0.95, 0.85, 0.72), 0.85)
	materials["thatch"] = _tex(farm + "straw_albedo.jpg", farm + "straw_normal.jpg", 1.6, Color(0.95, 0.85, 0.62), 1.0)
	materials["bark"] = _tex(farm + "dirt_albedo.jpg", farm + "dirt_normal.jpg", 1.2, Color(0.75, 0.65, 0.55), 1.0)
	var leaf := StandardMaterial3D.new()
	leaf.vertex_color_use_as_albedo = true
	leaf.vertex_color_is_srgb = true
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf.roughness = 0.75
	leaf.backlight_enabled = true
	leaf.backlight = Color(0.35, 0.45, 0.12)
	materials["leaf"] = leaf
	var crown := _tex(farm + "forest_floor_albedo.jpg", "", 1.6, Color(0.85, 1.35, 0.55), 0.85)
	crown.backlight_enabled = true
	crown.backlight = Color(0.25, 0.35, 0.08)
	materials["crown"] = crown
	var plain := StandardMaterial3D.new()
	plain.vertex_color_use_as_albedo = true
	plain.vertex_color_is_srgb = true
	plain.roughness = 0.85
	materials["plain"] = plain
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.vertex_color_is_srgb = true
	glow.albedo_color = Color(2.6, 2.6, 2.6)
	materials["glow"] = glow
	shrine_glow = glow.duplicate() as StandardMaterial3D
	shrine_glow.albedo_color = Color(0.4, 0.4, 0.4)
	materials["shrine"] = shrine_glow
	var gold := StandardMaterial3D.new()
	gold.vertex_color_use_as_albedo = true
	gold.vertex_color_is_srgb = true
	gold.metallic = 0.95
	gold.roughness = 0.28
	materials["gold"] = gold

func _box(material: String, centre: Vector3, size: Vector3, tint: Color = Color.WHITE, yaw: float = 0.0, solid: bool = true, blocks: bool = true) -> void:
	var turn := Basis(Vector3.UP, yaw)
	map.batch.box(materials[material], centre, size, tint, turn)
	if solid:
		map._add_shape(map.body, centre, size, turn)
		if blocks:
			map._register(centre, size, yaw)

## A slope to walk up, from `foot` to `head` (map coordinates), `wide` metres across.
func _ramp(foot: Vector3, head: Vector3, wide: float, thick: float = 0.3) -> void:
	var run := head - foot
	var flat := Vector2(run.x, run.z)
	var yaw := atan2(-flat.x, -flat.y)
	var pitch := atan2(run.y, flat.length())
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var centre := (foot + head) * 0.5 - turn * Vector3(0, thick * 0.5, 0)
	map._add_shape(map.body, centre, Vector3(wide, thick, run.length()), turn)

func _ground() -> void:
	# The height field, a metre a cell: the shape the bodies stand on, and the mesh.
	var cells := int(HALF * 2.0)
	var heights := PackedFloat32Array()
	heights.resize((cells + 1) * (cells + 1))
	for iz in range(cells + 1):
		for ix in range(cells + 1):
			heights[iz * (cells + 1) + ix] = height(ix - HALF, iz - HALF)
	var field := HeightMapShape3D.new()
	field.map_width = cells + 1
	field.map_depth = cells + 1
	field.map_data = heights
	var holder := StaticBody3D.new()
	holder.name = "JungleGround"
	holder.collision_layer = map.body.collision_layer
	holder.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = field
	holder.add_child(shape)
	holder.position = AT
	# (Not in the zone's node: the ground holds whether it is drawn or not.)
	map.add_child.call_deferred(holder)
	# The mesh, with what the ground is made of in its colours: r mud, g grass, b moss.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(cells + 1):
		for ix in range(cells + 1):
			var x := ix - HALF
			var z := iz - HALF
			var water := wet(x, z)
			var mud := 1.0 - smoothstep(0.5, 4.5, water)
			mud = maxf(mud, 1.0 - smoothstep(0.8, 2.4, path_distance(x, z)))
			if PADDIES.grow(1.0).has_point(Vector2(x, z)):
				mud = maxf(mud, 0.8)
			var grass := clampf(noise.get_noise_2d(x * 1.7 + 40.0, z * 1.7) * 1.8 + 0.4, 0.0, 1.0) * (1.0 - mud)
			grass = maxf(grass, (1.0 - smoothstep(6.0, 12.0, Vector2(x, z).distance_to(GATE))) * 0.6)
			var moss := clampf(noise.get_noise_2d(x * 3.1, z * 3.1 - 20.0) + 0.3, 0.0, 1.0)
			tool.set_color(Color(mud, grass, moss))
			tool.set_uv(Vector2(x, z))
			tool.add_vertex(Vector3(x, heights[iz * (cells + 1) + ix], z))
	for iz in range(cells):
		for ix in range(cells):
			var a := iz * (cells + 1) + ix
			var b := a + 1
			var c := a + cells + 1
			var d := c + 1
			tool.add_index(a)
			tool.add_index(b)
			tool.add_index(c)
			tool.add_index(b)
			tool.add_index(d)
			tool.add_index(c)
	tool.generate_normals()
	var mesh := tool.commit()
	var ground := MeshInstance3D.new()
	ground.name = "JungleGroundMesh"
	ground.mesh = mesh
	ground.position = AT
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = GROUND_SHADER
	var farm := "res://assets/surfaces/farm/"
	paint.set_shader_parameter("floor_tex", load(farm + "forest_floor_albedo.jpg"))
	paint.set_shader_parameter("grass_tex", load("res://assets/hive/tex/leafy_grass_diff.jpg"))
	paint.set_shader_parameter("mud_tex", load(farm + "dirt_albedo.jpg"))
	paint.set_shader_parameter("cliff_tex", load(farm + "cliff_albedo.jpg"))
	ground.material_override = paint
	map.add_child(ground)
	# Nobody walks out of the valley: walls up on the hills.
	for side in [Vector3(HALF - 4.0, 0, 0), Vector3(-HALF + 4.0, 0, 0), Vector3(0, 0, HALF - 4.0), Vector3(0, 0, -HALF + 4.0)]:
		var along_x: bool = absf(side.z) > 1.0
		var size := Vector3(HALF * 2.0, 40.0, 1.0) if along_x else Vector3(1.0, 40.0, HALF * 2.0)
		map._add_shape(map.body, AT + side + Vector3(0, 12.0, 0), size)

const GROUND_SHADER := """shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D floor_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cliff_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_normal;
void vertex() {
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
void fragment() {
	vec2 uv = UV;
	vec3 forest = texture(floor_tex, uv / 2.2).rgb * vec3(0.78, 0.86, 0.62);
	vec3 grass = texture(grass_tex, uv / 2.6).rgb * vec3(0.9, 1.05, 0.78);
	vec3 mud = texture(mud_tex, uv / 2.0).rgb * vec3(0.72, 0.6, 0.48);
	vec3 col = mix(forest, grass, COLOR.g);
	col = mix(col, col * vec3(0.7, 0.9, 0.6), COLOR.b * 0.4);
	col = mix(col, mud, COLOR.r);
	float steep = 1.0 - smoothstep(0.55, 0.8, normalize(world_normal).y);
	vec3 cliff = texture(cliff_tex, uv / 3.0 + vec2(world_normal.x, world_normal.z) * 0.1).rgb * vec3(0.7, 0.75, 0.6);
	col = mix(col, cliff, steep);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.55, COLOR.r * 0.6);
	SPECULAR = 0.3;
}
"""

const WATER_SHADER := """shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec3 murk : source_color = vec3(0.2, 0.24, 0.12);
uniform sampler2D ripples : hint_normal, repeat_enable;
void fragment() {
	vec2 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec3 n1 = texture(ripples, at * 0.06 + vec2(TIME * 0.012, TIME * 0.008)).rgb;
	vec3 n2 = texture(ripples, at * 0.11 - vec2(TIME * 0.01, -TIME * 0.015)).rgb;
	NORMAL_MAP = mix(n1, n2, 0.5);
	NORMAL_MAP_DEPTH = 0.6;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = murk;
	ALPHA = mix(0.95, 0.78, facing);
	ROUGHNESS = 0.14;
	METALLIC = 0.0;
	SPECULAR = 0.35;
}
"""

func _water() -> void:
	var swell := FastNoiseLite.new()
	swell.seed = 31
	swell.frequency = 0.02
	swell.fractal_octaves = 3
	var ripples := NoiseTexture2D.new()
	ripples.width = 256
	ripples.height = 256
	ripples.seamless = true
	ripples.noise = swell
	ripples.as_normal_map = true
	ripples.bump_strength = 4.0
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = WATER_SHADER
	paint.set_shader_parameter("ripples", ripples)
	materials["water"] = paint
	# One sheet over the whole valley: the ground stands above it everywhere but in the
	# river, the lagoon and the fields.
	var plane := PlaneMesh.new()
	plane.size = Vector2(HALF * 2.0 - 10.0, HALF * 2.0 - 10.0)
	plane.subdivide_width = 8
	plane.subdivide_depth = 8
	var sheet := MeshInstance3D.new()
	sheet.name = "JungleWater"
	sheet.mesh = plane
	sheet.material_override = paint
	sheet.position = w(0, WATER_Y, 0)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map.add_child(sheet)
	# Reeds and lily pads along the banks.
	map._chunk("JungleReeds", false)
	for i in range(420):
		var x := dice.randf_range(-62.0, 62.0)
		var z := dice.randf_range(-62.0, 62.0)
		var water := wet(x, z)
		if water < -2.5 or water > 1.0:
			continue
		if water < -0.6 and dice.randf() < 0.6:
			var pad := w(x, WATER_Y + 0.02, z)
			map.batch.cylinder(materials.leaf, pad, 0.35, 0.35, 0.01, Color(0.22, 0.4, 0.14), 7)
			if dice.randf() < 0.15:
				map.batch.ellipsoid(materials.glow, pad + Vector3(0.1, 0.08, 0), Vector3(0.08, 0.06, 0.08), Color(0.5, 0.28, 0.35))
			continue
		var base := ground_at(x, z)
		for k in range(dice.randi_range(4, 8)):
			var lean := Basis(Vector3(dice.randf_range(-1, 1), 0, dice.randf_range(-1, 1)).normalized(), dice.randf_range(0.0, 0.25))
			var at := base + Vector3(dice.randf_range(-0.4, 0.4), -0.1, dice.randf_range(-0.4, 0.4))
			map.batch.cylinder(materials.leaf, at, 0.025, 0.004, dice.randf_range(1.2, 2.2), Color(0.38, 0.48, 0.2).darkened(dice.randf() * 0.3), 4, lean, false)

# ---------------------------------------------------------------- the bridge

func _bridge() -> void:
	map._chunk("JungleWood")
	var z0 := river_z(0.0) - RIVER_HALF - 3.5
	var z1 := river_z(0.0) + RIVER_HALF + 3.5
	var top := 0.95
	var foot0 := ground_at(0.0, z0)
	var foot1 := ground_at(0.0, z1)
	var mid0 := w(0.0, top, z0 + 4.0)
	var mid1 := w(0.0, top, z1 - 4.0)
	_ramp(foot0, mid0, 2.6)
	_ramp(mid1, foot1, 2.6)
	_box("wood", (mid0 + mid1) * 0.5 - Vector3(0, 0.12, 0), Vector3(2.6, 0.24, absf(mid1.z - mid0.z)), Color(0.8, 0.7, 0.58), 0.0, true, false)
	# The planks of the slopes and the deck, the posts and the rails.
	var count := int((z1 - z0) / 0.45)
	for i in range(count):
		var z := z0 + (i + 0.5) * (z1 - z0) / count
		var y := 0.0
		if z < z0 + 4.0:
			y = lerpf(foot0.y - AT.y, top, (z - z0) / 4.0)
		elif z > z1 - 4.0:
			y = lerpf(top, foot1.y - AT.y, (z - (z1 - 4.0)) / 4.0)
		else:
			y = top
		map.batch.box(materials.wood, w(0.0, y - 0.05, z), Vector3(2.7, 0.08, 0.4), Color(0.85, 0.74, 0.6).darkened(dice.randf() * 0.25))
	for z in [z0 + 4.0, (z0 + z1) * 0.5, z1 - 4.0]:
		for side in [-1.3, 1.3]:
			map.batch.cylinder(materials.wood, w(side, -0.9, z), 0.12, 0.1, top + 2.0, Color(0.6, 0.5, 0.4), 6)
	for side in [-1.32, 1.32]:
		map.batch.box(materials.wood, w(side, top + 0.95, (z0 + z1) * 0.5), Vector3(0.08, 0.08, z1 - z0 - 7.0), Color(0.7, 0.6, 0.48))
	taken.append(Rect2(-2.0, z0, 4.0, z1 - z0))

# ---------------------------------------------------------------- the village on stilts

const HOUSES := [
	[Vector2(30.0, 5.0), 0.25], [Vector2(53.0, 9.0), -0.3], [Vector2(32.0, 25.0), -0.2], [Vector2(50.0, 24.0), 0.35]
]

func _village() -> void:
	map._chunk("JungleWood")
	var centre := Vector3(LAGOON.x, DECK_Y, LAGOON.y)
	# The platform in the middle, with its lantern pole.
	_deck(Vector2(LAGOON.x, LAGOON.y), Vector2(7.0, 7.0), 0.0)
	map.batch.cylinder(materials.wood, w(LAGOON.x, DECK_Y, LAGOON.y), 0.12, 0.09, 4.6, Color(0.55, 0.4, 0.3), 6)
	for k in range(3):
		var a := k * TAU / 3.0
		var at := w(LAGOON.x + cos(a) * 0.9, DECK_Y + 3.6, LAGOON.y + sin(a) * 0.9)
		map.batch.box(materials.wood, w(LAGOON.x + cos(a) * 0.45, DECK_Y + 4.3, LAGOON.y + sin(a) * 0.45), Vector3(0.9, 0.05, 0.05), Color(0.5, 0.38, 0.28), Basis(Vector3.UP, -a))
		_lantern(at, Color(1.0, 0.25, 0.12), k == 0)
	# The way down to the shore, in the west.
	var shore := Vector2(LAGOON.x - LAGOON_R - 5.5, LAGOON.y + 4.0)
	var shore_end := Vector2(LAGOON.x - LAGOON_R + 2.5, LAGOON.y + 4.0)
	var foot := ground_at(shore.x, shore.y)
	_ramp(foot, w(shore_end.x, DECK_Y, shore_end.y), 1.6)
	_planks(Vector2(shore.x, shore.y), shore_end, foot.y - AT.y, DECK_Y)
	_walk(shore_end, Vector2(LAGOON.x - 3.5, LAGOON.y + 1.0))
	for house in HOUSES:
		var spot: Vector2 = house[0]
		var yaw: float = house[1]
		_stilt_house(spot, yaw)
		# The walkway from the middle to its porch (the porch faces the middle).
		var front := spot + (Vector2(LAGOON.x, LAGOON.y) - spot).normalized() * 4.2
		var from := Vector2(LAGOON.x, LAGOON.y) + (spot - Vector2(LAGOON.x, LAGOON.y)).normalized() * 3.4
		_walk(from, front)
	# Boats in the reeds.
	for at in [Vector2(24.0, 12.0), Vector2(46.0, 30.0), Vector2(57.0, 16.0)]:
		_boat(at, dice.randf() * TAU)
	places["village"] = centre

## A deck of planks at DECK_Y on stilts, `size` metres, turned by `yaw`.
func _deck(at: Vector2, size: Vector2, yaw: float) -> void:
	var centre := w(at.x, DECK_Y - 0.12, at.y)
	_box("wood", centre, Vector3(size.x, 0.24, size.y), Color(0.78, 0.66, 0.52), yaw, true, false)
	var turn := Basis(Vector3.UP, yaw)
	for i in range(int(size.y / 0.5)):
		var local := Vector3(0, 0.13, -size.y * 0.5 + (i + 0.5) * 0.5)
		map.batch.box(materials.wood, centre + turn * local, Vector3(size.x + 0.1, 0.03, 0.46), Color(0.82, 0.7, 0.55).darkened(dice.randf() * 0.3), turn)
	for sx in [-0.5, 0.0, 0.5]:
		for sz in [-0.5, 0.0, 0.5]:
			var post := centre + turn * Vector3(sx * (size.x - 0.4), 0, sz * (size.y - 0.4))
			map.batch.cylinder(materials.wood, Vector3(post.x, AT.y - 1.0, post.z), 0.13, 0.11, DECK_Y + 0.9, Color(0.5, 0.4, 0.32), 6)
	taken.append(Rect2(at - size * 0.75, size * 1.5))

## A plank walkway at DECK_Y between two spots, on posts, with rope rails.
func _walk(a: Vector2, b: Vector2) -> void:
	var run := b - a
	var long := run.length()
	var yaw := atan2(-run.x, -run.y)
	var centre := Vector2(a + b) * 0.5
	_box("wood", w(centre.x, DECK_Y - 0.1, centre.y), Vector3(1.5, 0.2, long + 0.3), Color(0.75, 0.62, 0.48), yaw, true, false)
	_planks(a, b, DECK_Y, DECK_Y)
	var turn := Basis(Vector3.UP, yaw)
	var steps := maxi(1, int(long / 2.5))
	for i in range(steps + 1):
		var at := a + run * (float(i) / steps)
		for side in [-0.7, 0.7]:
			var post := w(at.x, 0, at.y) + turn * Vector3(side, 0, 0)
			map.batch.cylinder(materials.wood, Vector3(post.x, AT.y - 1.0, post.z), 0.08, 0.07, DECK_Y + 2.0, Color(0.5, 0.4, 0.32), 5)
	for side in [-0.7, 0.7]:
		var mid := w(centre.x, DECK_Y + 0.85, centre.y) + turn * Vector3(side, 0, 0)
		map.batch.box(materials.plain, mid, Vector3(0.04, 0.04, long), Color(0.55, 0.45, 0.3), turn)
	for i in range(int(long) + 1):
		taken.append(Rect2(a + run * (float(i) / maxf(1.0, long)) - Vector2(1.5, 1.5), Vector2(3.0, 3.0)))

func _planks(a: Vector2, b: Vector2, y0: float, y1: float) -> void:
	var run := b - a
	var long := run.length()
	var turn := Basis(Vector3.UP, atan2(-run.x, -run.y))
	var pitch := atan2(y1 - y0, long)
	for i in range(int(long / 0.42)):
		var t := (i + 0.5) / (long / 0.42)
		var at := a + run * t
		map.batch.box(materials.wood, w(at.x, lerpf(y0, y1, t) + 0.02, at.y), Vector3(1.55, 0.06, 0.38), Color(0.82, 0.7, 0.55).darkened(dice.randf() * 0.3), turn * Basis(Vector3.RIGHT, pitch))

func _stilt_house(at: Vector2, yaw: float) -> void:
	# It looks towards the middle of the lagoon: its porch is on that side.
	var face := (Vector2(LAGOON.x, LAGOON.y) - at).normalized()
	yaw = atan2(-face.x, -face.y) + yaw * 0.2
	var turn := Basis(Vector3.UP, yaw)
	var base := w(at.x, DECK_Y, at.y)
	_deck(at, Vector2(7.0, 8.0), yaw)
	var wall := Color(0.78, 0.66, 0.5)
	var tall := 2.4
	# The room: 6 wide, 5 deep, behind a porch of 2.5 (the front is -z of the house).
	var back := 4.0 - 0.5
	var front := -1.5
	var span := 6.0
	var put := func(local: Vector3, size: Vector3, material: String, tint: Color, solid: bool) -> void:
		var centre := base + turn * local
		map.batch.box(materials[material], centre, size, tint, turn)
		if solid:
			map._add_shape(map.body, centre, size, turn)
	# Back and side walls; the front wall has a door in its middle and a window to each side.
	put.call(Vector3(0, tall * 0.5, back), Vector3(span, tall, 0.12), "wood", wall, true)
	for side in [-1.0, 1.0]:
		put.call(Vector3(side * span * 0.5, tall * 0.5, (back + front) * 0.5), Vector3(0.12, tall, back - front), "wood", wall, true)
		put.call(Vector3(side * 1.95, tall * 0.5, front), Vector3(2.1, tall, 0.12), "wood", wall, true)
		# The window: a hole with a frame (a box above and below it).
		put.call(Vector3(side * 1.95, 1.6, front - 0.02), Vector3(1.0, 0.7, 0.14), "plain", Color(0.08, 0.06, 0.05), false)
	put.call(Vector3(0, tall - 0.25, front), Vector3(1.8, 0.5, 0.12), "wood", wall, true)
	# The roof: two steep halves of thatch over the room and the porch, and its gables.
	var ridge := tall + 2.1
	var depth := back - front + 4.0
	for side in [-1.0, 1.0]:
		var slope := atan2(ridge - tall + 0.3, span * 0.5 + 0.9)
		var half_w := Vector2(span * 0.5 + 0.9, ridge - tall + 0.3).length()
		var local := Vector3(side * (span * 0.5 + 0.9) * 0.5, (ridge + tall - 0.3) * 0.5, (back + front) * 0.5 - 1.2)
		var tilt := turn * Basis(Vector3.BACK, -side * slope)
		var centre := base + turn * local
		map.batch.box(materials.thatch, centre, Vector3(half_w + 0.1, 0.22, depth), Color(0.9, 0.8, 0.6), tilt)
		map._add_shape(map.body, centre, Vector3(half_w + 0.1, 0.22, depth), tilt)
	for end in [back, front - 2.0]:
		var a := base + turn * Vector3(-span * 0.5, tall, end)
		var b := base + turn * Vector3(span * 0.5, tall, end)
		var c := base + turn * Vector3(0, ridge, end)
		map.batch.triangle(materials.leaf, a, b, c, Color(0.42, 0.33, 0.24))
		map.batch.triangle(materials.leaf, b, a, c, Color(0.42, 0.33, 0.24))
	# Posts of the porch roof, a ladder of bamboo, mats and a pot inside.
	for side in [-1.0, 1.0]:
		put.call(Vector3(side * 2.8, tall * 0.5, front - 2.2), Vector3(0.14, tall, 0.14), "wood", Color(0.5, 0.4, 0.3), true)
	put.call(Vector3(0, 0.02, 1.4), Vector3(2.4, 0.03, 1.8), "plain", Color(0.62, 0.5, 0.3), false)
	put.call(Vector3(-1.8, 0.25, 2.8), Vector3(0.5, 0.5, 0.5), "plain", Color(0.35, 0.22, 0.15), false)
	_lantern(base + turn * Vector3(0, tall - 0.2, front - 2.3), Color(1.0, 0.45, 0.15), true)
	perches.append([base + turn * Vector3(0, ridge, 1.0), 0.0])

func _boat(at: Vector2, yaw: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var c := w(at.x, WATER_Y + 0.1, at.y)
	map.batch.ellipsoid(materials.wood, c, Vector3(0.6, 0.25, 2.2), Color(0.5, 0.36, 0.26), turn, 10, 5)
	map.batch.ellipsoid(materials.plain, c + Vector3(0, 0.12, 0), Vector3(0.48, 0.12, 2.0), Color(0.18, 0.12, 0.08), turn, 10, 4)

# ---------------------------------------------------------------- the temple

func _temple() -> void:
	map._chunk("JungleStone")
	var stone := Color(0.78, 0.76, 0.66)
	for i in range(TIERS.size()):
		var size: float = TIERS[i]
		var y := i * TIER_H
		var centre := w(TEMPLE.x, y + TIER_H * 0.5, TEMPLE.y)
		var shade := stone.darkened(i * 0.04)
		_box("stone", centre, Vector3(size, TIER_H, size), shade)
		# A cornice round the top of each tier, and moss creeping over its edge.
		map.batch.box(materials.stone, centre + Vector3(0, TIER_H * 0.5 - 0.1, 0), Vector3(size + 0.4, 0.22, size + 0.4), shade.lightened(0.08))
		# Creepers hanging down the faces of the tier.
		for k in range(14):
			var a := dice.randf() * TAU
			var r := size * 0.5 + 0.22
			var edge := Vector3(clampf(cos(a) * r * 1.5, -r, r), y + TIER_H, clampf(sin(a) * r * 1.5, -r, r))
			if absf(edge.x) < 3.0 and edge.z > 0.0:
				continue
			var out := Vector3(signf(edge.x) if absf(edge.x) >= r - 0.01 else 0.0, 0, signf(edge.z) if absf(edge.z) >= r - 0.01 else 0.0)
			var top_at := w(TEMPLE.x + edge.x, edge.y + 0.05, TEMPLE.y + edge.z)
			var across := Vector3(-out.z, 0, out.x) * dice.randf_range(0.4, 1.0)
			var hang := dice.randf_range(0.8, TIER_H)
			map.batch.quad(materials.leaf, top_at - across, top_at + across, top_at + across * 0.6 - Vector3(0, hang, 0), top_at - across * 0.6 - Vector3(0, hang * 0.8, 0), Color(0.36, 0.52, 0.2).darkened(dice.randf() * 0.25))
		# Small towers on the corners of the second and third tier.
		if i == 1 or i == 2:
			var next: float = TIERS[i + 1]
			for cx in [-1.0, 1.0]:
				for cz in [-1.0, 1.0]:
					var spot := Vector2(TEMPLE.x + cx * (size + next) * 0.25, TEMPLE.y + cz * (size + next) * 0.25)
					_shrine_tower(w(spot.x, y + TIER_H, spot.y), 1.6, 3.2, materials.brick)
					perches.append([w(spot.x, y + TIER_H + 0.1, spot.y), 0.0])
	# The stairs up the south face: a flight that stands out of the tiers, solid beneath.
	var top := TIERS.size() * TIER_H
	var foot_z := TEMPLE.y + float(TIERS[0]) * 0.5 + 7.0
	var head_z := TEMPLE.y + float(TIERS[TIERS.size() - 1]) * 0.5
	_ramp(w(0, 0.1, foot_z), w(0, top, head_z), 4.6)
	var steps := int(top / 0.3)
	var tread := (foot_z - head_z) / steps
	for i in range(steps):
		var t := (i + 0.5) / steps
		var z := lerpf(foot_z, head_z, t)
		var y := lerpf(0.0, top, (i + 1.0) / steps)
		map.batch.box(materials.stone, w(0, y * 0.5, z), Vector3(4.4, y, tread + 0.02), stone.darkened(0.06 + dice.randf() * 0.1))
		map.batch.box(materials.stone, w(0, y - 0.03, z + tread * 0.08), Vector3(4.5, 0.08, tread + 0.06), stone.lightened(0.06))
	for side in [-1.0, 1.0]:
		var a := w(side * 2.55, 0.0, foot_z)
		var b := w(side * 2.55, top, head_z)
		var run := b - a
		var turn := Basis(Vector3.RIGHT, atan2(run.y, absf(run.z)))
		map.batch.box(materials.stone, (a + b) * 0.5 + Vector3(0, 0.3, 0), Vector3(0.7, 0.9, run.length()), stone.darkened(0.15), turn)
		for i in range(5):
			var at := a.lerp(b, (i + 0.5) / 5.0)
			map.batch.box(materials.stone, Vector3(at.x, (at.y - AT.y) * 0.5 + AT.y, at.z), Vector3(0.7, at.y - AT.y, run.length() / 5.0 + 0.05), stone.darkened(0.18))
		# Stone lions at the foot of the stairs.
		var lion := w(side * 3.6, 0.0, foot_z + 1.0)
		_box("stone", lion + Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.8), stone.darkened(0.2))
		map.batch.ellipsoid(materials.stone, lion + Vector3(0, 1.4, -0.5), Vector3(0.5, 0.55, 0.5), stone.darkened(0.15))
		map.batch.ellipsoid(materials.stone, lion + Vector3(0, 1.25, -0.95), Vector3(0.28, 0.22, 0.25), stone.darkened(0.2))
		_lantern(lion + Vector3(0, 2.6, 0.6), Color(1.0, 0.55, 0.18), true)
	taken.append(Rect2(TEMPLE.x - 20.0, TEMPLE.y - 20.0, 40.0, 44.0))
	# The shrine on top: a tower of brick with a door to the south and the treasure inside.
	var base := w(TEMPLE.x, top, TEMPLE.y)
	var brick := Color(0.86, 0.5, 0.38)
	var room := 4.6
	var thick := 0.7
	var tall := 4.2
	var outer := room + thick * 2.0
	_box("brick", base + Vector3(0, tall * 0.5, -outer * 0.5 + thick * 0.5), Vector3(outer, tall, thick), brick)
	for side in [-1.0, 1.0]:
		_box("brick", base + Vector3(side * (outer - thick) * 0.5, tall * 0.5, 0), Vector3(thick, tall, outer), brick)
		_box("brick", base + Vector3(side * (outer * 0.5 - (outer - 2.0) * 0.25), tall * 0.5, outer * 0.5 - thick * 0.5), Vector3((outer - 2.0) * 0.5, tall, thick), brick)
	_box("brick", base + Vector3(0, tall - 0.5, outer * 0.5 - thick * 0.5), Vector3(2.0, 1.0, thick), brick)
	_box("brick", base + Vector3(0, tall + 0.2, 0), Vector3(outer, 0.4, outer), brick.darkened(0.1))
	_shrine_tower(base + Vector3(0, tall + 0.4, 0), outer - 0.6, 6.5, materials.brick)
	# The door's frame of stone and two torches.
	map.batch.box(materials.stone, base + Vector3(0, 2.9, outer * 0.5 + 0.05), Vector3(2.6, 0.4, 0.3), stone)
	for side in [-1.0, 1.0]:
		map.batch.box(materials.stone, base + Vector3(side * 1.15, 1.45, outer * 0.5 + 0.05), Vector3(0.35, 2.9, 0.3), stone)
		_lantern(base + Vector3(side * 1.8, 2.2, outer * 0.5 + 0.4), Color(1.0, 0.5, 0.15), true)
	# The treasure: a chest of gold on an altar, in a glow that wakes when the monkeys are gone.
	map.batch.box(materials.stone, base + Vector3(0, 0.45, -1.1), Vector3(2.0, 0.9, 1.2), stone.darkened(0.1))
	map.batch.box(materials.gold, base + Vector3(0, 1.15, -1.1), Vector3(1.1, 0.5, 0.7), Color(1.0, 0.78, 0.3))
	map.batch.ellipsoid(materials.shrine, base + Vector3(0, 2.2, -2.2), Vector3(0.9, 1.1, 0.1), Color(1.0, 0.8, 0.35))
	chest_lid = Node3D.new()
	chest_lid.name = "TreasureLid"
	var lid := MeshInstance3D.new()
	var lid_mesh := BoxMesh.new()
	lid_mesh.size = Vector3(1.14, 0.18, 0.74)
	lid.mesh = lid_mesh
	var lid_paint := StandardMaterial3D.new()
	lid_paint.albedo_color = Color(1.0, 0.78, 0.3)
	lid_paint.metallic = 0.95
	lid_paint.roughness = 0.25
	lid.material_override = lid_paint
	lid.position = Vector3(0, 0.09, 0.37)
	chest_lid.add_child(lid)
	add_child(chest_lid)
	chest_lid.global_position = base + Vector3(0, 1.4, -1.1 - 0.37)
	chest_light = OmniLight3D.new()
	chest_light.light_color = Color(1.0, 0.75, 0.35)
	chest_light.light_energy = 0.0
	chest_light.omni_range = 6.0
	add_child(chest_light)
	chest_light.global_position = base + Vector3(0, 2.0, -0.6)
	places["treasure"] = base + Vector3(0, 0.1, -0.2)
	perches.append([base + Vector3(0, tall + 0.6, 0), 0.0])

## A stepped tower top, as the brick towers of the old temples have it: shrinking storeys.
func _shrine_tower(base: Vector3, wide: float, tall: float, material: Material) -> void:
	var y := 0.0
	var size := wide
	var storeys := 5
	for i in range(storeys):
		var high := tall / storeys * (1.15 - i * 0.07)
		map.batch.box(material, base + Vector3(0, y + high * 0.5, 0), Vector3(size, high, size), Color(0.86, 0.5, 0.38).darkened(i * 0.03))
		map.batch.box(material, base + Vector3(0, y + high - 0.08, 0), Vector3(size + 0.25, 0.16, size + 0.25), Color(0.8, 0.46, 0.35))
		y += high
		size *= 0.76
	map.batch.ellipsoid(material, base + Vector3(0, y + size * 0.5, 0), Vector3(size * 0.5, size * 0.8, size * 0.5), Color(0.8, 0.5, 0.36))

func _brick_tower(at: Vector2, yaw: float, fallen: bool) -> void:
	map._chunk("JungleStone")
	var base := ground_at(at.x, at.y)
	base.y = AT.y + 0.1
	var turn := Basis(Vector3.UP, yaw)
	var wide := 5.0
	var body := 6.0
	_box("brick", base + Vector3(0, 0.4, 0), Vector3(wide + 1.6, 0.8, wide + 1.6), Color(0.7, 0.66, 0.58), yaw)
	_box("brick", base + Vector3(0, 0.8 + body * 0.5, 0), Vector3(wide, body, wide), Color(0.86, 0.5, 0.38), yaw)
	# A false door in each face, with pilasters.
	for k in range(4):
		var face := turn * Basis(Vector3.UP, k * PI * 0.5)
		map.batch.box(materials.brick, base + face * Vector3(0, 2.6, wide * 0.5 + 0.08), Vector3(1.4, 3.0, 0.2), Color(0.7, 0.38, 0.28), face)
		map.batch.box(materials.plain, base + face * Vector3(0, 2.4, wide * 0.5 + 0.12), Vector3(0.9, 2.4, 0.1), Color(0.12, 0.07, 0.05), face)
		for side in [-1.8, 1.8]:
			map.batch.box(materials.brick, base + face * Vector3(side, 0.8 + body * 0.5, wide * 0.5 + 0.05), Vector3(0.4, body, 0.14), Color(0.8, 0.46, 0.34), face)
	if fallen:
		# Its top has come down: brick lies about its foot, a tree grows out of it.
		for i in range(14):
			var spot := Vector2(dice.randf_range(-6.0, 6.0), dice.randf_range(-6.0, 6.0))
			if absf(spot.x) < 3.4 and absf(spot.y) < 3.4:
				continue
			var size := Vector3(dice.randf_range(0.4, 1.2), dice.randf_range(0.3, 0.7), dice.randf_range(0.4, 1.0))
			_box("brick", base + Vector3(spot.x, size.y * 0.5, spot.y), size, Color(0.8, 0.46, 0.34).darkened(dice.randf() * 0.2), dice.randf() * TAU, true, false)
		map.batch.cylinder(materials.bark, base + Vector3(0, 6.6, 0), 0.5, 0.3, 4.0, Color(0.55, 0.5, 0.42), 7)
		_crown(base + Vector3(0, 10.4, 0), 3.6)
	else:
		_shrine_tower(base + Vector3(0, 0.8 + body, 0), wide, 5.5, materials.brick)
	perches.append([base + Vector3(0, 0.8 + body + 0.1, 0), 0.0])
	taken.append(Rect2(at - Vector2(5.0, 5.0), Vector2(10.0, 10.0)))

# ---------------------------------------------------------------- the gate in the south

func _gate() -> void:
	map._chunk("JungleStone")
	var base := w(GATE.x, 0.1, GATE.y)
	var stone := Color(0.7, 0.7, 0.62)
	for side in [-1.0, 1.0]:
		_box("stone", base + Vector3(side * 2.4, 2.2, 0), Vector3(1.2, 4.4, 1.2), stone)
		map.batch.box(materials.stone, base + Vector3(side * 2.4, 4.55, 0), Vector3(1.5, 0.3, 1.5), stone.lightened(0.05))
		# Vines down the pillars.
		for k in range(3):
			map.batch.cylinder(materials.leaf, base + Vector3(side * 2.4 + dice.randf_range(-0.6, 0.6), 0.0, 0.62), 0.04, 0.03, 4.6, Color(0.2, 0.36, 0.12), 4)
		_lantern(base + Vector3(side * 3.4, 2.4, 0.9), Color(1.0, 0.5, 0.18), side > 0.0)
	_box("stone", base + Vector3(0, 5.0, 0), Vector3(6.6, 1.0, 1.5), stone.darkened(0.05))
	map.batch.box(materials.stone, base + Vector3(0, 5.75, 0), Vector3(3.0, 0.5, 1.2), stone.darkened(0.1))
	# Fallen blocks round it.
	for i in range(8):
		var spot := Vector2(dice.randf_range(-7.0, 7.0), dice.randf_range(-6.0, 4.0))
		if absf(spot.x) < 4.0 and absf(spot.y) < 2.0:
			continue
		var size := Vector3(dice.randf_range(0.6, 1.4), dice.randf_range(0.4, 0.9), dice.randf_range(0.6, 1.4))
		_box("stone", base + Vector3(spot.x, size.y * 0.4, spot.y), size, stone.darkened(dice.randf() * 0.25), dice.randf() * TAU, true, false)
	taken.append(Rect2(GATE - Vector2(9.0, 7.0), Vector2(18.0, 14.0)))
	# The way back: the portal under the gate (JunglePortal), facing north into the valley.
	gate_portal = JunglePortal.new()
	gate_portal.name = "GatePortal"
	gate_portal.home = false
	gate_portal.jungle = self
	add_child(gate_portal)
	gate_portal.global_position = base + Vector3(0, 0.0, 0.3)
	gate_portal.rotation.y = 0.0

# ---------------------------------------------------------------- the rice terraces

func _paddies() -> void:
	map._chunk("JungleWater", false)
	var third := PADDIES.size.x / 3.0
	var half := PADDIES.size.y * 0.5
	var rice: Array = []
	for i in range(3):
		for k in range(2):
			var x0 := PADDIES.end.x - (i + 1) * third + 0.5
			var z0 := PADDIES.position.y + k * half + 0.5
			var y := AT.y + paddy_level(x0 + 1.0, z0) + 0.1
			map.batch.quad(materials.water, Vector3(AT.x + x0, y, AT.z + z0), Vector3(AT.x + x0, y, AT.z + z0 + half - 1.0), Vector3(AT.x + x0 + third - 1.0, y, AT.z + z0 + half - 1.0), Vector3(AT.x + x0 + third - 1.0, y, AT.z + z0))
			# The rice in rows.
			var row := 0.7
			var x := x0 + 0.6
			while x < x0 + third - 1.4:
				var z := z0 + 0.6
				while z < z0 + half - 1.4:
					if dice.randf() < 0.85:
						var at := Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * dice.randf_range(0.5, 0.75)), Vector3(AT.x + x + dice.randf_range(-0.1, 0.1), y - 0.08, AT.z + z + dice.randf_range(-0.1, 0.1)))
						rice.append([at, Color(dice.randf(), dice.randf_range(0.5, 1.0), 0.1, dice.randf())])
					z += row
				x += row
	counts["rice"] = rice.size()
	var paint := map._foliage_paint("res://assets/foliage/grass_cards.png", 4.0, {"blades": 1.0, "height": 1.0, "sway": 0.1, "fade_near": 26.0, "fade_far": 40.0, "root_dark": 0.5, "gloss": 0.4, "night": Vector3(0.75, 1.0, 0.45), "saturation": 1.0})
	map._foliage_commit("JungleRice", map._grass_clump_mesh(2, 2), paint, rice, 12.0, 42.0)
	taken.append(PADDIES.grow(2.0))
	# A field hut with a little roof on stilts at the top terrace.
	map._chunk("JungleWood")
	var hut := w(PADDIES.position.x + 4.0, paddy_level(PADDIES.position.x + 4.0, 0.0), PADDIES.position.y + 3.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			map.batch.cylinder(materials.wood, hut + Vector3(sx * 1.2, 0, sz * 1.2), 0.08, 0.07, 2.6, Color(0.5, 0.4, 0.3), 5)
	map.batch.cylinder(materials.thatch, hut + Vector3(0, 2.5, 0), 2.3, 0.05, 1.6, Color(0.9, 0.8, 0.6), 4, Basis(Vector3.UP, PI * 0.25))
	_box("wood", hut + Vector3(0, 0.6, 0), Vector3(2.4, 0.12, 2.4), Color(0.7, 0.58, 0.45), 0.0, true, false)
	perches.append([hut + Vector3(0, 4.0, 0), 0.0])

# ---------------------------------------------------------------- ruins along the ways

func _ruins() -> void:
	map._chunk("JungleStone")
	var stone := Color(0.68, 0.68, 0.6)
	# Broken columns and stone lanterns beside the main path, a fallen one across the grass.
	for z in [44.0, 26.0, -8.0, -20.0]:
		for side in [-1.0, 1.0]:
			var spot := Vector2(side * 3.4, z)
			var base := ground_at(spot.x, spot.y)
			var tall := dice.randf_range(1.0, 3.2)
			_box("stone", base + Vector3(0, tall * 0.5, 0), Vector3(0.7, tall, 0.7), stone.darkened(dice.randf() * 0.2), dice.randf_range(-0.1, 0.1))
			map.batch.ellipsoid(materials.crown, base + Vector3(0, tall, 0), Vector3(0.5, 0.15, 0.5), Color(0.4, 0.55, 0.28))
	var log_at := ground_at(-14.0, 12.0)
	map.batch.cylinder(materials.stone, log_at + Vector3(0, 0.35, 0), 0.4, 0.4, 4.2, stone.darkened(0.15), 8, Basis(Vector3.FORWARD, PI * 0.5) * Basis(Vector3.RIGHT, 0.3))
	map._add_shape(map.body, log_at + Vector3(-2.0, 0.35, 0.3), Vector3(4.2, 0.8, 0.8), Basis(Vector3.UP, -0.3))
	# A great stone face in the west, half sunk into the ground under a tree.
	var face_at := ground_at(-24.0, -6.0)
	_box("stone", face_at + Vector3(0, 1.6, 0), Vector3(3.0, 3.2, 2.4), stone.darkened(0.1), 0.6)
	var turn := Basis(Vector3.UP, 0.6)
	for side in [-0.6, 0.6]:
		map.batch.ellipsoid(materials.stone, face_at + turn * Vector3(side, 2.1, 1.22), Vector3(0.35, 0.16, 0.08), stone.darkened(0.35), turn)
	map.batch.box(materials.stone, face_at + turn * Vector3(0, 1.6, 1.3), Vector3(0.35, 0.8, 0.3), stone.darkened(0.05), turn)
	map.batch.box(materials.stone, face_at + turn * Vector3(0, 0.95, 1.25), Vector3(1.1, 0.14, 0.12), stone.darkened(0.4), turn)
	map.batch.ellipsoid(materials.crown, face_at + Vector3(0, 3.3, 0), Vector3(1.8, 0.5, 1.5), Color(0.38, 0.52, 0.25))
	taken.append(Rect2(-28.0, -10.0, 8.0, 8.0))

# ---------------------------------------------------------------- trees

func _free(x: float, z: float, room: float) -> bool:
	if absf(x) > 76.0 or absf(z) > 76.0:
		return false
	var spot := Vector2(x, z)
	for rect in taken:
		if rect.grow(room * 0.5).has_point(spot):
			return false
	if path_distance(x, z) < 2.4 + room * 0.3:
		return false
	for other in trunks:
		if other.distance_to(spot) < room:
			return false
	return true

func _trees() -> void:
	map._chunk("JungleTrees")
	# Great trees first, far apart; palms by the water and in the village; bamboo in groves;
	# banana plants by the paths. Thicker towards the hills, so the valley is closed.
	var great := 0
	for i in range(900):
		var x := dice.randf_range(-74.0, 74.0)
		var z := dice.randf_range(-74.0, 74.0)
		var edge := maxf(absf(x), absf(z))
		if wet(x, z) < 1.5 or not _free(x, z, 9.0 if edge < 58.0 else 6.0):
			continue
		_great_tree(x, z)
		great += 1
		if great >= 70:
			break
	var palms := 0
	for i in range(900):
		var x := dice.randf_range(-70.0, 70.0)
		var z := dice.randf_range(-70.0, 70.0)
		var water := wet(x, z)
		if water < 0.6 or water > 9.0 or not _free(x, z, 3.5):
			continue
		_palm(x, z)
		palms += 1
		if palms >= 55:
			break
	for grove in [Vector2(-50.0, -30.0), Vector2(-44.0, -48.0), Vector2(56.0, -18.0), Vector2(-60.0, 56.0), Vector2(48.0, 50.0), Vector2(20.0, 46.0)]:
		for i in range(26):
			var x: float = grove.x + dice.randf_range(-6.0, 6.0)
			var z: float = grove.y + dice.randf_range(-6.0, 6.0)
			if wet(x, z) < 1.0 or not _free(x, z, 1.1):
				continue
			_bamboo(x, z)
	var bananas := 0
	for i in range(600):
		var x := dice.randf_range(-60.0, 60.0)
		var z := dice.randf_range(-60.0, 60.0)
		if wet(x, z) < 1.0 or path_distance(x, z) > 9.0 or not _free(x, z, 3.0):
			continue
		_banana(x, z)
		bananas += 1
		if bananas >= 40:
			break
	counts["great"] = great
	counts["palms"] = palms
	counts["bananas"] = bananas

func _great_tree(x: float, z: float) -> void:
	var base := ground_at(x, z) - Vector3(0, 0.3, 0)
	var tall := dice.randf_range(13.0, 20.0)
	var thick := dice.randf_range(0.6, 1.1)
	var bark := Color(0.62, 0.56, 0.48).darkened(dice.randf() * 0.25)
	map.batch.cylinder(materials.bark, base, thick * 1.25, thick * 0.6, tall, bark, 9)
	# Buttress roots, like walls round the foot.
	for k in range(dice.randi_range(3, 5)):
		var a := dice.randf() * TAU
		var turn := Basis(Vector3.UP, a)
		map.batch.box(materials.bark, base + turn * Vector3(thick * 1.4, 1.0, 0), Vector3(thick * 2.6, 2.4, 0.25), bark.darkened(0.1), turn * Basis(Vector3.BACK, 0.45))
	map._add_shape(map.body, base + Vector3(0, tall * 0.5, 0), Vector3(thick * 1.6, tall, thick * 1.6))
	map._register(base + Vector3(0, 1.0, 0), Vector3(thick * 2.0, 2.0, thick * 2.0))
	trunks.append(Vector2(x, z))
	# Branches and a broad crown in clumps.
	var top := base + Vector3(0, tall, 0)
	_crown(top, dice.randf_range(4.5, 7.0))
	for k in range(3):
		var a := dice.randf() * TAU
		var arm := Vector3(cos(a), 0, sin(a)) * dice.randf_range(3.0, 5.0)
		var from := base + Vector3(0, tall * dice.randf_range(0.6, 0.8), 0)
		var dir := (arm + Vector3(0, 2.2, 0)).normalized()
		map.batch.cylinder(materials.bark, from, thick * 0.35, thick * 0.15, arm.length() + 1.5, bark, 6, Basis(Vector3.UP.cross(dir).normalized(), Vector3.UP.angle_to(dir)) if Vector3.UP.cross(dir).length() > 0.01 else Basis.IDENTITY)
		_crown(from + dir * (arm.length() + 1.5), dice.randf_range(2.4, 3.6))
		# A monkey's perch on that branch.
		perches.append([from + dir * (arm.length() * 0.7), 0.0])
	# Vines hanging from the crown.
	for k in range(dice.randi_range(3, 7)):
		var hang := top + Vector3(dice.randf_range(-4.0, 4.0), -dice.randf_range(0.5, 2.0), dice.randf_range(-4.0, 4.0))
		var long := dice.randf_range(4.0, tall - 3.0)
		map.batch.cylinder(materials.leaf, hang - Vector3(0, long, 0), 0.035, 0.05, long, Color(0.22, 0.34, 0.12).darkened(dice.randf() * 0.3), 4, Basis.IDENTITY, false)

func _crown(at: Vector3, size: float) -> void:
	for k in range(dice.randi_range(5, 8)):
		var offset := Vector3(dice.randf_range(-1.0, 1.0), dice.randf_range(-0.35, 0.4), dice.randf_range(-1.0, 1.0)) * size * 0.7
		var radii := Vector3(size * dice.randf_range(0.45, 0.7), size * dice.randf_range(0.28, 0.42), size * dice.randf_range(0.45, 0.7))
		map.batch.ellipsoid(materials.crown, at + offset, radii, Color(0.62, 0.82, 0.4).darkened(dice.randf() * 0.25).lerp(Color(0.75, 0.8, 0.32), dice.randf() * 0.3), Basis(Vector3.UP, dice.randf() * TAU), 9, 6)

func _palm(x: float, z: float) -> void:
	var base := ground_at(x, z) - Vector3(0, 0.2, 0)
	var tall := dice.randf_range(6.0, 10.0)
	var lean := Vector3(dice.randf_range(-1.0, 1.0), 0, dice.randf_range(-1.0, 1.0)).normalized() * dice.randf_range(0.1, 0.35)
	var bark := Color(0.62, 0.55, 0.44).darkened(dice.randf() * 0.2)
	# The trunk bends: five pieces, each leaning a little more.
	var at := base
	var pieces := 6
	for i in range(pieces):
		var dir := (Vector3.UP + lean * (float(i) / pieces) * 2.0).normalized()
		var long := tall / pieces
		var turn := Basis(Vector3.UP.cross(dir).normalized(), Vector3.UP.angle_to(dir)) if Vector3.UP.cross(dir).length() > 0.001 else Basis.IDENTITY
		map.batch.cylinder(materials.bark, at, 0.22 - i * 0.015, 0.2 - i * 0.015, long + 0.05, bark.darkened(0.08 * (i % 2)), 7, turn)
		at += dir * long
	map._add_shape(map.body, base + Vector3(0, 1.2, 0), Vector3(0.4, 2.4, 0.4))
	trunks.append(Vector2(x, z))
	# Coconuts and the fronds.
	for k in range(3):
		map.batch.ellipsoid(materials.plain, at + Vector3(cos(k * 2.1) * 0.25, -0.25, sin(k * 2.1) * 0.25), Vector3(0.15, 0.17, 0.15), Color(0.35, 0.3, 0.14))
	var fronds := dice.randi_range(8, 11)
	for k in range(fronds):
		var a := k * TAU / fronds + dice.randf_range(-0.2, 0.2)
		_frond(at, Vector3(cos(a), 0, sin(a)), dice.randf_range(3.0, 4.2), Color(0.3, 0.48, 0.16).lerp(Color(0.5, 0.52, 0.18), dice.randf() * 0.5))
	perches.append([at - Vector3(0, 0.5, 0), 0.0])

## A palm frond: a midrib that arches out and droops, with leaflets on both sides.
func _frond(root: Vector3, out: Vector3, long: float, tint: Color) -> void:
	var across := Vector3(-out.z, 0, out.x)
	var steps := 7
	var prev := root
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var point := root + out * long * t + Vector3.UP * (0.9 * t - 2.2 * t * t)
		var wide := 0.75 * sin(t * PI) + 0.1
		var droop := Vector3(0, -0.35 * wide, 0)
		map.batch.triangle(materials.leaf, prev, point, (prev + point) * 0.5 + across * wide + droop, tint)
		map.batch.triangle(materials.leaf, point, prev, (prev + point) * 0.5 - across * wide + droop, tint.darkened(0.08))
		prev = point

func _bamboo(x: float, z: float) -> void:
	var base := ground_at(x, z) - Vector3(0, 0.1, 0)
	var tall := dice.randf_range(6.0, 11.0)
	var lean := Basis(Vector3(dice.randf_range(-1, 1), 0, dice.randf_range(-1, 1)).normalized(), dice.randf_range(0.02, 0.12))
	var tint := Color(0.55, 0.62, 0.25).lerp(Color(0.7, 0.66, 0.3), dice.randf())
	map.batch.cylinder(materials.plain, base, 0.07, 0.05, tall, tint, 6, lean, false)
	for k in range(int(tall / 0.6)):
		map.batch.cylinder(materials.plain, base + lean * Vector3(0, k * 0.6 + 0.5, 0), 0.08, 0.08, 0.04, tint.darkened(0.25), 6, lean)
	for k in range(5):
		var at := base + lean * Vector3(0, tall * dice.randf_range(0.55, 1.0), 0)
		var a := dice.randf() * TAU
		var out := Vector3(cos(a), -0.4, sin(a)).normalized() * 0.8
		var across := Vector3(-sin(a), 0, cos(a)) * 0.12
		map.batch.triangle(materials.leaf, at, at + out + across, at + out * 1.6, Color(0.4, 0.55, 0.2))
	map._add_shape(map.body, base + Vector3(0, 1.0, 0), Vector3(0.16, 2.0, 0.16))
	trunks.append(Vector2(x, z))

func _banana(x: float, z: float) -> void:
	var base := ground_at(x, z) - Vector3(0, 0.1, 0)
	var tall := dice.randf_range(1.6, 2.6)
	map.batch.cylinder(materials.plain, base, 0.16, 0.11, tall, Color(0.45, 0.48, 0.28), 6)
	var top := base + Vector3(0, tall, 0)
	for k in range(dice.randi_range(5, 7)):
		var a := dice.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var across := Vector3(-out.z, 0, out.x)
		var long := dice.randf_range(1.6, 2.4)
		var lift := dice.randf_range(0.3, 1.0)
		var tip := top + out * long + Vector3(0, lift - long * 0.45, 0)
		var mid := top + out * long * 0.5 + Vector3(0, lift * 0.8, 0)
		var tint := Color(0.32, 0.52, 0.16).lerp(Color(0.5, 0.55, 0.2), dice.randf() * 0.4)
		map.batch.quad(materials.leaf, top, mid + across * 0.35, tip, mid - across * 0.35, tint)
	trunks.append(Vector2(x, z))

func _ground_cover() -> void:
	# Ferns and shrubs of the farm, greener and brighter here, under the trees and by the ways.
	var kinds := {
		"fern": ["fern_02", ["fern_02_a", "fern_02_d", "fern_02_b", "fern_02_c"], Vector2(1.6, 2.8), 0.45, 50.0, 0.07, 900],
		"bush": ["shrub_02", ["shrub_02_a", "shrub_02_b", "shrub_02_d"], Vector2(0.9, 1.5), 1.1, 64.0, 0.03, 260],
		"sapling": ["shrub_03", ["shrub_03_a", "shrub_03_b", "shrub_03_c"], Vector2(1.6, 2.9), 0.4, 48.0, 0.08, 300]
	}
	for kind in kinds:
		var spec: Array = kinds[kind]
		var parts: Array = spec[1]
		var store: Dictionary = {}
		for i in range(int(spec[6])):
			var x := dice.randf_range(-70.0, 70.0)
			var z := dice.randf_range(-70.0, 70.0)
			if wet(x, z) < 0.4 or path_distance(x, z) < 1.4:
				continue
			var blocked := false
			for rect in taken:
				if rect.has_point(Vector2(x, z)):
					blocked = true
					break
			if blocked:
				continue
			var size := dice.randf_range((spec[2] as Vector2).x, (spec[2] as Vector2).y)
			var at := Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * size), ground_at(x, z) - Vector3(0, 0.05, 0))
			var which := dice.randi() % parts.size()
			if not store.has(which):
				store[which] = []
			(store[which] as Array).append([at, Color(0.0, dice.randf_range(0.6, 1.0), 0.0, dice.randf())])
		for which in store:
			var mesh: Mesh = map._foliage_parts(str(spec[0]), [parts[which]])[0]
			if mesh == null:
				continue
			var folder := "res://assets/models/polyhaven/%s/textures/%s_cutout_1k.png" % [spec[0], spec[0]]
			if not ResourceLoader.exists(folder):
				continue
			var paint := map._foliage_paint(folder, 1.0, {"blades": 0.0, "height": float(spec[3]), "sway": float(spec[5]) / float(spec[3]) * 0.5, "fade_near": float(spec[4]) - 18.0, "fade_far": float(spec[4]), "root_dark": 0.55, "gloss": 0.4, "night": Vector3(0.72, 0.95, 0.5), "saturation": 1.05})
			map._foliage_commit("Jungle_%s_%d" % [kind, which], mesh, paint, store[which], 24.0, float(spec[4]) + 2.0)

# ---------------------------------------------------------------- light

## A paper lantern: a glowing ball under a little cap, and (`lit`) a lamp in it.
func _lantern(at: Vector3, tint: Color, lit: bool) -> void:
	map.batch.ellipsoid(materials.glow, at, Vector3(0.22, 0.3, 0.22), tint)
	map.batch.cylinder(materials.plain, at + Vector3(0, 0.26, 0), 0.12, 0.05, 0.1, Color(0.15, 0.1, 0.06), 6)
	map.batch.cylinder(materials.plain, at - Vector3(0, 0.34, 0), 0.1, 0.12, 0.06, Color(0.15, 0.1, 0.06), 6)
	if lit:
		var lamp := OmniLight3D.new()
		lamp.light_color = tint.lerp(Color(1.0, 0.75, 0.45), 0.4)
		lamp.light_energy = 1.3
		lamp.omni_range = 7.5
		lamp.shadow_enabled = false
		map.add_child(lamp)
		lamp.global_position = at - Vector3(0, 0.1, 0)
		lamps.append([lamp, dice.randf() * 10.0])

func _lights() -> void:
	# A warm glow that fills the shade under the trees a little.
	for spot in [Vector2(0.0, 20.0), Vector2(-30.0, 10.0), Vector2(30.0, -10.0), Vector2(-20.0, -40.0)]:
		var fill := OmniLight3D.new()
		fill.light_color = Color(0.95, 0.82, 0.55)
		fill.light_energy = 0.35
		fill.omni_range = 34.0
		fill.omni_attenuation = 0.6
		map.add_child(fill)
		fill.global_position = w(spot.x, 9.0, spot.y)

# ---------------------------------------------------------------- running

func _ready() -> void:
	set_process(true)
	set_physics_process(true)

func _game() -> Node3D:
	if game == null:
		game = map.get_parent() as Node3D
	return game

func _sun(weight: float) -> void:
	var moon: DirectionalLight3D = map.moon
	var sky := map.environment.sky.sky_material as ProceduralSkyMaterial
	if kept_light.is_empty():
		kept_light = {"color": moon.light_color, "turn": moon.rotation_degrees, "top": sky.sky_top_color, "horizon": sky.sky_horizon_color, "ground": sky.ground_bottom_color, "low": sky.ground_horizon_color, "shadow": moon.directional_shadow_max_distance, "fog_sky": map.environment.fog_sky_affect, "haze_sky": map.environment.volumetric_fog_sky_affect}
	# (The sky shows through the haze here.)
	map.environment.fog_sky_affect = lerpf(float(kept_light.fog_sky), 0.25, weight)
	map.environment.volumetric_fog_sky_affect = lerpf(float(kept_light.haze_sky), 0.35, weight)
	moon.light_color = (kept_light.color as Color).lerp(SUN_COLOR, weight)
	moon.rotation_degrees = (kept_light.turn as Vector3).lerp(SUN_TURN, weight)
	moon.directional_shadow_max_distance = lerpf(float(kept_light.shadow), 90.0, weight)
	sky.sky_top_color = (kept_light.top as Color).lerp(SKY_TOP, weight)
	sky.sky_horizon_color = (kept_light.horizon as Color).lerp(SKY_HORIZON, weight)
	sky.ground_horizon_color = (kept_light.low as Color).lerp(SKY_HORIZON, weight)
	sky.ground_bottom_color = (kept_light.ground as Color).lerp(SKY_GROUND, weight)

func inside(pos: Vector3) -> bool:
	return absf(pos.x - AT.x) < HALF and absf(pos.z - AT.z) < HALF and pos.y > AT.y - 20.0 and pos.y < AT.y + 60.0

func _process(delta: float) -> void:
	clock += delta
	var g := _game()
	if g == null or not ("player" in g) or not is_instance_valid(g.player):
		return
	var want := 1.0 if map.here_zone == ZONE else 0.0
	if want > 0.0 or here > 0.0:
		here = move_toward(here, want, delta * 0.8)
		_sun(here)
	if here <= 0.0 and want <= 0.0:
		return
	for entry in lamps:
		var lamp: OmniLight3D = entry[0]
		lamp.light_energy = 1.3 + sin(clock * 7.0 + float(entry[1])) * 0.08 + sin(clock * 13.0 + float(entry[1]) * 2.0) * 0.05
	if chest_light != null:
		var open := stage == "cleared" and not taken_treasure
		chest_light.light_energy = move_toward(chest_light.light_energy, (2.2 + sin(clock * 3.0) * 0.4) if open else 0.0, delta * 2.0)
		shrine_glow.albedo_color = Color.WHITE * (0.4 + chest_light.light_energy * 0.9)

func _physics_process(delta: float) -> void:
	var g := _game()
	if g == null or not ("player" in g) or not is_instance_valid(g.player):
		return
	var player: Survivor = g.player
	var in_here := inside(player.global_position)
	# Wading: slower in the river and the lagoon.
	if in_here and player.global_position.y < AT.y + WATER_Y - 0.05 and wet(player.global_position.x - AT.x, player.global_position.z - AT.z) < 0.0:
		player.wade = minf(player.wade, 0.78)
	if in_here and not told_way:
		told_way = true
		g.hud.announce("EIN VERGESSENER DSCHUNGEL", "Feuchte Hitze, Vogelrufe – und etwas beobachtet dich aus den Bäumen. Das Steintor im Süden führt zurück.", 6)
	_run_fight(delta, in_here)
	_run_treasure(in_here)

func _hosting() -> bool:
	var g := _game()
	return not (g.net.joined and not g.net.hosting)

## The waves (host or alone): asleep until somebody stands in the valley, then three waves
## out of the trees, the next when one is (all but) gone.
func _run_fight(delta: float, local_in: bool) -> void:
	var g := _game()
	_prune()
	if not _hosting():
		# A guest counts what he sees, for the treasure.
		monkeys_seen = maxi(monkeys_seen, _alive())
		return
	var anyone := local_in
	if not anyone:
		for body in g.survivors:
			if is_instance_valid(body) and inside((body as Node3D).global_position) and (body as Node3D) != g.player and not body is Teammate:
				anyone = true
	stage_left -= delta
	match stage:
		"asleep":
			if anyone:
				stage = "waking"
				stage_left = 6.0
				_shriek_all()
		"waking":
			if stage_left <= 0.0:
				_next_wave()
		"wave":
			if _alive() <= 1 and stage_left <= 0.0:
				if wave_index >= WAVES.size() - 1:
					if _alive() == 0:
						stage = "cleared"
						g.hud.announce("DER DSCHUNGEL SCHWEIGT", "Oben im Tempel glüht der Schrein. Hol dir, was dort liegt.", 6)
				else:
					stage = "pause"
					stage_left = 5.0
		"pause":
			if stage_left <= 0.0:
				_next_wave()

func _prune() -> void:
	for i in range(monkeys.size() - 1, -1, -1):
		var one: Monkey = monkeys[i] as Monkey if is_instance_valid(monkeys[i]) else null
		if one == null or one.dead:
			monkeys.remove_at(i)

func _alive() -> int:
	if _hosting():
		return monkeys.size()
	var count := 0
	for node in get_tree().get_nodes_in_group("infected"):
		var one := node as Infected
		if one != null and not one.dead and Monkey.is_monkey(one.kind) and inside(one.global_position):
			count += 1
	return count

func _shriek_all() -> void:
	var g := _game()
	g.hud.announce("DER DSCHUNGEL ERWACHT", "Aus den Baumkronen kreischt es von allen Seiten.", 4)
	var call := MonkeyVoice.pick("screech")
	for i in range(3):
		var voice := AudioStreamPlayer3D.new()
		voice.bus = "Field"
		voice.stream = call
		voice.unit_size = 12.0
		voice.pitch_scale = 0.9 + i * 0.12
		add_child(voice)
		voice.global_position = (g.player as Node3D).global_position + Vector3(cos(i * 2.1) * 20.0, 8.0, sin(i * 2.1) * 20.0)
		voice.play()
		voice.finished.connect(voice.queue_free)

func _next_wave() -> void:
	var g := _game()
	wave_index += 1
	stage = "wave"
	stage_left = 4.0
	var plan: Dictionary = WAVES[wave_index]
	var who: Array = []
	for kind in plan:
		for i in range(int(plan[kind])):
			who.append(str(kind))
	who.shuffle()
	var focus: Vector3 = (g.player as Node3D).global_position if inside((g.player as Node3D).global_position) else places.arrive
	for kind in who:
		var at := _spawn_spot(focus, kind == "ape")
		var monkey := Monkey.spawn_at(g, str(kind), at[0], at[1])
		if monkey != null:
			monkeys.append(monkey)
			monkeys_seen += 1
	var names := ["ERSTE WELLE", "ZWEITE WELLE", "LETZTE WELLE"]
	g.hud.announce("AFFEN  ·  " + names[mini(wave_index, 2)], "Ein Silberrücken ist dabei – halt Abstand von seinen Fäusten!" if plan.has("ape") else "Sie springen aus den Bäumen. Nicht stehen bleiben.", 4)

## Where one comes from: a perch in a tree, on a roof or on the temple, not too near and
## not too far from `focus`; the ape on the ground at the edge of the valley.
func _spawn_spot(focus: Vector3, ground: bool) -> Array:
	var best: Array = []
	for attempt in range(40):
		if ground or perches.is_empty():
			var a := dice.randf() * TAU
			var r := dice.randf_range(22.0, 34.0)
			var x := clampf(focus.x - AT.x + cos(a) * r, -56.0, 56.0)
			var z := clampf(focus.z - AT.z + sin(a) * r, -56.0, 56.0)
			if wet(x, z) < 0.5:
				continue
			return [ground_at(x, z), 0.0]
		var perch: Array = perches[dice.randi() % perches.size()]
		var spot: Vector3 = perch[0]
		var gap := Vector2(spot.x - focus.x, spot.z - focus.z).length()
		if gap > 14.0 and gap < 40.0:
			# From a high branch it drops to the ground below.
			var floor_y := ground_at(spot.x - AT.x, spot.z - AT.z).y
			if spot.y - floor_y > 2.5 and spot.y - floor_y < 14.0:
				return [Vector3(spot.x, floor_y, spot.z) + Vector3(dice.randf_range(-0.8, 0.8), 0, dice.randf_range(-0.8, 0.8)), spot.y - floor_y]
			return [spot, 0.0]
		best = [spot, 0.0]
	return best if not best.is_empty() else [places.arrive + Vector3(0, 0, -20.0), 0.0]

## The treasure in the shrine, for whoever reaches it once the monkeys are gone.
func _run_treasure(local_in: bool) -> void:
	if taken_treasure or not local_in or not places.has("treasure"):
		return
	var g := _game()
	var open := stage == "cleared" if _hosting() else (monkeys_seen > 0 and _alive() == 0)
	if not open:
		return
	var player: Survivor = g.player
	if player.global_position.distance_to(places.treasure) > 2.2:
		return
	taken_treasure = true
	stage = "cleared"
	g.earn_tokens(TREASURE)
	player.health = maxf(player.health, 100.0)
	var tween := create_tween()
	tween.tween_property(chest_lid, "rotation:x", -1.9, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	g.sounds.play_at("pickup", places.treasure + Vector3.UP, 4.0)
	g.hud.announce("SCHATZ DES TEMPELS", "+%d ◈  ·  Gesundheit voll. Das Steintor im Süden bringt dich zurück." % TREASURE, 6)

# ---------------------------------------------------------------- the way in and out

## Into the jungle (a survivor of this machine; on the host also the squad's bots).
func enter(from_portal: JunglePortal) -> void:
	var g := _game()
	if from_portal != null:
		gate_portal.back_to = from_portal.exit_spot()
		gate_portal.back_yaw = from_portal.global_rotation.y
	_carry(g, places.arrive, PI * 0.0)

## Back to the portal in the facility (or to the start of the night without one).
func leave() -> void:
	var g := _game()
	var spot: Vector3 = gate_portal.back_to
	var yaw := gate_portal.back_yaw
	if spot == Vector3.INF:
		if portal != null:
			spot = portal.exit_spot()
			yaw = portal.global_rotation.y
		else:
			spot = map.points.get("tokyo_start", map.points.get("hall", places.arrive))
	_carry(g, spot, yaw)

func _carry(g: Node3D, spot: Vector3, yaw: float) -> void:
	var player: Survivor = g.player
	player.global_position = spot + Vector3(0, 0.1, 0)
	player.velocity = Vector3.ZERO
	player.rotation.y = yaw
	player.camera.rotation.x = 0.0
	g.hud.flash(Color(0.55, 1.0, 0.6), 0.6)
	g.sounds.play_at("wind", spot + Vector3.UP, 6.0, 1.4)
	if _hosting():
		var i := 0
		for mate in g.team:
			if not is_instance_valid(mate):
				continue
			i += 1
			var beside := Vector3(cos(yaw + PI * 0.5) * (1.4 * i), 0, -sin(yaw + PI * 0.5) * (1.4 * i))
			mate.global_position = spot + beside + Vector3(0, 0.1, 0)
			mate.velocity = Vector3.ZERO

# ---------------------------------------------------------------- the portal in the facility

## Puts the portal into a room of the facility (chosen by the night's seed, so that both
## machines of a co-op night have it in the same place). Called after the map is built.
func place_portal() -> void:
	var picker := RandomNumberGenerator.new()
	picker.seed = hash("dschungel-portal-%d" % int(map.night.get("seed", 0)))
	var choices: Array = []
	for room in map.rooms:
		if bool(room.outdoor) or float(room.y) > -5.0:
			continue
		var zone_id := str(room.zone)
		if zone_id.begins_with("boss") or zone_id.begins_with("tokyo") or zone_id == ZONE:
			continue
		# (v0.95) Not in the terminal on a night that skips it.
		if HiveLayout.skips(map.night) and zone_id in ["terminal", "train_b"]:
			continue
		var inner: Rect2 = room.inner
		if inner.size.x < 7.0 or inner.size.y < 7.0 or float(room.height) < 3.0:
			continue
		for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			var spot := inner.position + Vector2(1.4 + corner.x * (inner.size.x - 2.8), 1.4 + corner.y * (inner.size.y - 2.8))
			if _corner_free(room, spot):
				choices.append([room, spot])
	if choices.is_empty():
		return
	var pick: Array = choices[picker.randi() % choices.size()]
	var room: Dictionary = pick[0]
	var spot: Vector2 = pick[1]
	var middle: Vector2 = (room.inner as Rect2).get_center()
	map._begin_zone(str(room.zone))
	portal = JunglePortal.new()
	portal.name = "JunglePortal"
	portal.home = true
	portal.jungle = self
	map.add_child(portal)
	portal.global_position = Vector3(spot.x, float(room.y), spot.y)
	# It looks into the room.
	portal.rotation.y = atan2(-(middle.x - spot.x), -(middle.y - spot.y))
	portal.leak(map)
	map._end_zone()
	map.points["jungle_portal"] = portal.exit_spot()
	portal_room = str(room.id)

func _corner_free(room: Dictionary, spot: Vector2) -> bool:
	var level := int(room.level)
	for door in map.doors:
		if int(door.level) == level and (door.strip as Rect2).grow(3.0).has_point(spot):
			return false
	for rect: Rect2 in map.obstacles[level]:
		if rect.grow(0.9).has_point(spot):
			return false
	return true
