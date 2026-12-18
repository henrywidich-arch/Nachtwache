@tool
class_name CabinMap
extends Node3D
## Procedural night map: a large two-storey farmhouse with a double-height hall, plus a
## barn, a workshop, a guest cabin and a tool shed in a fenced yard, ringed by toxic gas
## and forest. X/Z form the navigation plane; the ground is Y=0, the upper floor Y=STOREY.
## The infected enter the house through the front door (south), the back door (north),
## the breach in the kitchen wall (west) and the side door (east); two staircases lead up.
##
## Under the house and the north yard lies the Helix laboratory (Y=CELLAR): stairs go
## down behind a security door under the interior staircase, a service tunnel leads from
## the far end of the laboratory up into a bunker in the yard. Five areas can be closed
## and opened again while the game runs: see AREAS, lock_all and unlock.

signal thunder(delay: float)

const RainFx := preload("res://scripts/rain_fx.gd")
const HX := 13.0          # farmhouse half width (X)
const HZ := 9.0           # farmhouse half depth (Z)
const STOREY := 3.3       # walking height of the upper floor
const CEILING := 3.1      # underside of the upper floor
const CELLAR := -3.6      # walking height of the basement
const CELLAR_TOP := -0.6  # underside of the basement's ceiling
const UPPER_TOP := 6.2    # top of the upper storey walls
const RIDGE := 10.8
const YARD := Rect2(-44, -40, 88, 88)
## Whether the split-rail fence around the yard stands. Without it the infected reach the
## house from every side instead of through its gaps.
const OUTER_FENCE := false
## Trees that are models instead of the forest's simple pines: the files (each a tree with
## its foot at the origin; whatever its size, it is fitted to TREE_MODEL_HEIGHT metres),
## how far out from the yard such trees stand, which share of the trees there they are,
## and how much darker than their daylight paint they are drawn.
## Built by tools/make_trees.py out of Poly Haven's twig, leaf and bark textures (CC0, see
## assets/models/forest/LIZENZ_Forest.txt): three firs, two pines, a birch and an oak,
## and two dead trees (DeadTree: the yard's dead ones are picked by that name).
const TREE_MODELS := [
	"res://assets/models/forest/Fir_1.gltf", "res://assets/models/forest/Fir_2.gltf", "res://assets/models/forest/Fir_3.gltf",
	"res://assets/models/forest/Pine_A.gltf", "res://assets/models/forest/Pine_B.gltf",
	"res://assets/models/forest/Birch_A.gltf", "res://assets/models/forest/Oak_B.gltf",
	"res://assets/models/forest/DeadTree_A.gltf", "res://assets/models/forest/DeadTree_B.gltf"
]
const TREE_MODEL_HEIGHT := 12.0
const TREE_MODEL_REACH := 52.0
const TREE_MODEL_SHARE := 1.0
## Beyond this distance a grove of model trees gives way to drawn firs.
const TREE_MODEL_FAR := 70.0
const TREE_TINT := Color(0.42, 0.46, 0.44)
const GAS_MARGIN := 1.6
## Sides of the yard that gas can drift across for a round. The buildings stay safe.
const GAS_ZONES := {
	"north": {"label": "NORDSEITE", "rect": Rect2(-44, -40, 88, 27)},
	"south": {"label": "SÜDSEITE", "rect": Rect2(-44, 15, 88, 33)},
	"east": {"label": "OSTSEITE", "rect": Rect2(17, -40, 27, 88)},
	"west": {"label": "WESTSEITE", "rect": Rect2(-44, -40, 27, 88)}
}
const MOONLIGHT := 0.68
## Where the moon stands, seen from the farm: high in the north-north-west, over the house.
const MOON_DIRECTION := Vector3(-0.24, 0.82, -0.52)
const NIGHT_AMBIENT_ENERGY := 0.42
## Colour of the light that is everywhere: the night sky's above the ground, a dim grey
## below it.
const NIGHT_AMBIENT := Color(0.36, 0.47, 0.62)
const CELLAR_AMBIENT := Color(0.47, 0.5, 0.5)
const CELL := 0.5
## Distance the navigation keeps from every obstacle.
const NAV_MARGIN := 0.45
## Navigation cells of the ground (x -58..58, z -54..62), of the upper floor and of the
## basement (x -15..10, z -33..-6).
const GROUND_REGION := Rect2i(-116, -108, 233, 233)
const UPPER_REGION := Rect2i(-28, -20, 63, 41)
const CELLAR_REGION := Rect2i(-30, -66, 74, 55)
## A cell on every level from which the whole level can be walked: the hall, the dormitory
## upstairs, the middle of the laboratory.
const HUBS := [Vector2i(0, 7), Vector2i(-8, 6), Vector2i(0, -39)]
## Railings, fences and window openings sit on this physics layer: bodies stop, bullets pass.
const RAIL_LAYER := 16
## The open part of the great hall and the well of the interior staircase.
const HALL_VOID := Rect2(-3, 0, 6, 6.5)
const STAIRWELL := Rect2(-2.4, -8.85, 5.4, 1.9)
const BALCONY := Rect2(13.15, -3.2, 2.85, 4.8)
const BARN := Rect2(23, -28, 12, 16)
const GARAGE := Rect2(-36, -26, 10, 7)
const GUEST := Rect2(-34, 20, 8, 6.5)
const SHED := Rect2(25, 22, 4.5, 3.6)
const GRASS_ORIGIN := Vector2(-62, -58)
const GRASS_CELLS := 248
## The map of the yard's paths (see _dirt_path): where it lies, how big, how fine.
const PATH_ORIGIN := Vector2(-64, -64)
const PATH_SIZE := Vector2(128, 128)
const PATH_PIXELS := 1024
## The basement. LAB is the main hall of the laboratory and LAB_ROOM the containment room
## on its west side (both without their walls); the stairs from the house come down under
## the interior staircase, the stairs of the service tunnel end in the bunker in the yard.
const LAB := Rect2(-8, -25, 16, 11)
const LAB_ROOM := Rect2(-13.3, -22.5, 5.0, 6.0)
const CELLAR_STAIRS := Rect2(-2.4, -8.85, 5.7, 1.9)
const TUNNEL_STAIRS := Rect2(-6.8, -31.1, 5.7, 2.2)
const BUNKER := Rect2(-9.4, -31.5, 8.1, 3.0)
## Walkable rooms of the basement and the passages between them, walls not included.
const EAST_LAB := Rect2(8.4, -26, 11.6, 17.4)
const CELLAR_ROOMS := [
	EAST_LAB, Rect2(4.5, -12.1, 5.2, 2.1), Rect2(6.6, -16.12, 3.2, 2.08),
	Rect2(-8, -25, 16, 11), Rect2(-13.3, -22.5, 5.0, 6.0), Rect2(-9.2, -18.35, 2.1, 1.8),
	Rect2(3.55, -14.9, 1.9, 7.95), Rect2(3.3, -8.85, 2.15, 1.9), Rect2(-1.1, -31.1, 2.2, 7.0),
	Rect2(-1.55, -31.1, 1.0, 2.2)
]
## Parts of the map that can be closed: the upper floor with the balcony, the lounge in
## the east wing, the basement behind the security door, the containment room in the
## laboratory, and the service tunnel between the laboratory and the bunker in the yard.
const AREAS := ["upper", "wing", "cellar", "lab_room", "tunnel"]
## Where the areas lie that are not a whole storey. A barrier stands on the edge of its
## area, so the cells in a doorway belong to the area behind it.
const WING_AREA := Rect2(4.99, -3.01, 8.02, 12.02)
const LAB_ROOM_AREA := Rect2(-13.8, -23.0, 5.65, 7.0)
const TUNNEL_AREA := Rect2(-1.6, -31.6, 3.2, 6.4)
const BUNKER_AREA := Rect2(-9.4, -31.5, 8.1, 2.75)
## Clear ground around points.landing where the helicopter comes down.
const LANDING_RADIUS := 9.0
const MAST_HEIGHT := 14.0

## One grid per level: [ground, upper floor, basement].
var navigation: Array[AStarGrid2D] = []
var obstacles: Array[Array] = [[], [], []]
## Flights of stairs linking two grids; see _add_stair.
var stairs: Array[Dictionary] = []
var stations: Array[Dictionary] = []
var spawn_points: Array[Vector3] = [
	Vector3(-28, 0, -47.5), Vector3(0, 0, -47.5), Vector3(27, 0, -47.5), Vector3(50, 0, -46),
	Vector3(51.5, 0, -34), Vector3(51.5, 0, 2), Vector3(51.5, 0, 30),
	Vector3(25, 0, 55.5), Vector3(0, 0, 56.5), Vector3(-27, 0, 55.5), Vector3(-50, 0, 54),
	Vector3(-51.5, 0, 33), Vector3(-51.5, 0, 5), Vector3(-51.5, 0, -25)
]
var player_start := Vector3(0, 0.05, 2.5)
var shop_view := {"position": Vector3(0, 1.6, 0.35), "target": Vector3(0, 1.4, -2.55)}
## Named places for tests and cameras; y is the height of the floor there.
var points: Dictionary = {}
## Yaw (rotation.y of a node whose front is -Z) that goes with some of the places.
var facings: Dictionary = {}
## Area -> true while it is closed. Change it with lock_all and unlock only.
var locked: Dictionary = {}
## Area -> true while a walker can get into it from the yard (the basement has two ways in).
var area_open: Dictionary = {}
## Area -> the navigation cells [level, cell] that are closed together with it.
var area_cells: Dictionary = {}
## Area -> its barriers {node, body, shut, open, vanish}, and the lamps {lamp, light} on them.
var gates: Dictionary = {}
var gate_lamps: Dictionary = {}
var gate_tweens: Dictionary = {}
## Meshes, lamps and signs of the basement: hidden for as long as every way down is closed.
var lab_parts: Array[Node3D] = []
## Those of them that belong to the hall of the laboratory and the containment room.
## Nobody sees these from above the ground, so they are only drawn (and their lamps only
## burn) while the viewer is below it.
var hall_parts: Array[Node3D] = []
## The three lamps down there that cast shadows; they are part of the hall.
var lab_shadow_lamps: Array[Light3D] = []
## Materials of the laboratory that shine by themselves (see _lab_shader and lab_glow),
## and the bodies in its specimen tanks (LabSpecimen).
var lab_shaders: Array[ShaderMaterial] = []
var specimens: Array[Node3D] = []
## The server racks of the laboratory whose drives can be pulled. They are furniture: they
## stand there from the start, whether a task asks for them or not. Each is {"pos": the
## spot on the floor in front of it, "yaw": the way somebody looks who stands there and
## faces it (rotation.y of a node whose front is -z), "bay": the middle of the front of
## its drive bay, "out": the direction a drive comes out of it, "drive": the caddy that
## sits in the bay (a node: it can be slid out along `out` and taken away), "home": where
## that caddy sits while it is in}.
var servers: Array[Dictionary] = []
## 0 above ground, 1 once the viewer's eyes are well below it.
var below := 0.0
var beacon_on := false
var beacon_lamp: MeshInstance3D
var beacon_light: OmniLight3D
## Lamp glass goes into mats[glow_key]: "glow" hangs on the farm's power, "steady" does not.
var glow_key := "glow"
var dice_states: Array[int] = []
var route_cache: Dictionary = {}
var shop_open := true
## Off during a blackout: every wired lamp is dark.
var powered := true
## Side of the yard that lies under gas right now ("" = none), and the cloud that shows it.
var gas_zone := ""
var gas_cloud: FogVolume
## True while the stall was last opened or closed without a transition (a new night).
var shop_at_once := true
## The lights of the stall, how bright they are right now (0 to 1), the work light's glass.
var shop_lights: Array[OmniLight3D] = []
var shop_bright := 1.0
var shop_glass: StandardMaterial3D
var shop_lamp: MeshInstance3D
var shop_glow: OmniLight3D
var shop_label: Label3D
var shop_tween: Tween
var random := RandomNumberGenerator.new()
## Geometry is collected per region so that culling and shadow passes stay cheap.
var chunks: Dictionary = {}
var chunk_shadows: Dictionary = {}
var batch: MeshBatch = MeshBatch.new()
## How many trees of the forest are models (see TREE_MODELS), and of how many kinds.
var model_trees := 0
var tree_kinds := 0
## Trees of the yard: [foot, height, dead]; _build_forest plants models there.
var yard_trees: Array = []
var body: StaticBody3D
var rails: StaticBody3D
var mats: Dictionary = {}
var flickers: Array[Dictionary] = []
var flicker_noise := FastNoiseLite.new()
var grass_mask := PackedByteArray()
## Where the forest's trees stand, the fences (from, to) and the poles: what ground cover grows by.
var forest_trees: Array[Vector3] = []
var fence_lines: Array = []
## [harvester] The fences piece by piece, post to post: {from, to, line (number in fence_lines), nodes}.
## Each is a mesh of its own, so that the harvester can break it (FarmWreckage).
var fence_sections: Array = []
var pole_spots: Array[Vector3] = []
var grass_clumps := 0
var foliage_plants := 0
var path_image: Image
var environment: Environment
var moon: DirectionalLight3D
var night_cycle: Node3D
var wind_materials: Array[ShaderMaterial] = []
var rain: GPUParticles3D
var clock := 0.0
var storm_left := 14.0
var flash_left := 0.0
var brownout_left := 0.0
var brownout_wait := 30.0

func _ready() -> void:
	random.seed = 84517
	flicker_noise.frequency = 0.9
	grass_mask.resize(GRASS_CELLS * GRASS_CELLS)
	body = StaticBody3D.new()
	body.name = "World"
	add_child(body)
	rails = StaticBody3D.new()
	rails.name = "Railings"
	rails.collision_layer = RAIL_LAYER
	rails.collision_mask = 0
	add_child(rails)
	_build_points()
	_build_materials()
	_build_farm_materials()
	_build_environment()
	_build_ground()
	_build_house()
	_build_ground_floor()
	_build_upper_floor()
	_build_stations()
	_build_barn()
	_build_garage()
	_build_guest_cabin()
	_build_shed()
	_build_upper_station()
	_build_yard()
	_build_cellar()
	_build_lab()
	_build_tunnel()
	_build_landing_zone()
	_build_mast()
	_build_barriers()
	for id in chunks:
		for instance in (chunks[id] as MeshBatch).commit(self, id, chunk_shadows[id]):
			if id == "WestRoof":
				west_roof.append(instance)
			elif id == "WestGable":
				west_gable.append(instance)
			# Lamp glass must not throw a shadow of its own light, nor does anything else
			# that shines by itself.
			if instance.mesh.surface_get_material(0) in [mats["glow"], mats["steady"], mats["blink"], mats["screen"]]:
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if String(id).begins_with("Cellar") or String(id).begins_with("Lab"):
				lab_parts.append(instance)
			if String(id).begins_with("Lab"):
				hall_parts.append(instance)
	_finish_bays()
	# Only the two windows on either end are targeted. The middle fails with the gable.
	if upper_bays.size() == 4:
		west_middle = upper_bays.pop_at(2)
	_commit_bales()
	_finish_paths()
	_build_forest()
	_build_grass()
	_build_gas()
	_build_weather()
	_build_navigation()
	# The map starts with every area open; a mission closes them with lock_all.
	for area in AREAS:
		locked[area] = false
		_move_gates(area, false, true)
	_apply_locks()

## Height of the floor on a navigation level: 0 ground, 1 upper floor, 2 basement.
func level_height(level: int) -> float:
	match level:
		1:
			return STOREY
		2:
			return CELLAR
	return 0.0

## Below this height a body has fallen out of the world.
func abyss() -> float:
	return -10.0

func _build_points() -> void:
	points = {
		"menu_camera": Vector3(9.0, 2.2, 25.0), "menu_target": Vector3(-1.0, 3.8, 9.0),
		"hall": Vector3(0, 0, 3.5), "lounge": Vector3(8.0, 0, 0.5), "kitchen": Vector3(-7.5, 0, -3.5),
		"dining": Vector3(-7.0, 0, 1.0), "supply": Vector3(9.0, 0, -5.5), "stair_hall": Vector3(0, 0, -5.0),
		"gallery": Vector3(-4.0, STOREY, 3.0), "upper_landing": Vector3(-1.0, STOREY, -4.5),
		"upper_west": Vector3(-9.0, STOREY, 3.0), "upper_east": Vector3(9.0, STOREY, 2.0),
		"upper_northwest": Vector3(-9.0, STOREY, -5.0), "upper_northeast": Vector3(9.0, STOREY, -6.0),
		"balcony": Vector3(14.5, STOREY, -1.0),
		"barn": Vector3(29.0, 0, -20.0), "garage": Vector3(-31.0, 0, -22.0),
		"guest_cabin": Vector3(-30.0, 0, 24.5), "shed": Vector3(27.5, 0, 23.5),
		"yard_south": Vector3(0, 0, 22.0), "yard_north": Vector3(2.0, 0, -26.0), "gas": Vector3(12.0, 0, 56.0),
		"porch": Vector3(0, 0, 10.4), "shop": Vector3(0, 0, -0.55),
		"front_door_out": Vector3(0, 0, 11.0), "front_door_in": Vector3(0, 0, 7.0),
		"back_door_out": Vector3(-3.5, 0, -11.0), "back_door_in": Vector3(-3.5, 0, -7.0),
		"breach_out": Vector3(-15.0, 0, -4.75), "breach_in": Vector3(-11.0, 0, -4.75),
		"side_door_out": Vector3(15.0, 0, -1.5), "side_door_in": Vector3(11.0, 0, -1.5),
		"window_in": Vector3(-11.5, 0, 2.0), "window_out": Vector3(-16.5, 0, 2.0),
		"wall_in": Vector3(-8.8, 0, 8.45), "wall_out": Vector3(-8.8, 0, 9.55),
		"stairs_bottom": Vector3(3.5, 0, -8.0), "stairs_top": Vector3(-3.0, STOREY, -8.0),
		"outer_stairs_bottom": Vector3(14.0, 0, -9.5), "outer_stairs_top": Vector3(14.0, STOREY, -2.5),
		# The Helix story: the security door under the stairs and the place of the hacking
		# device beside it, the laboratory, the containment room, the service tunnel, the
		# helicopter's landing zone, the radio mast, and a spot in front of each barricade.
		"cellar_door": Vector3(-3.5, 0, -8.0), "cellar_hack": Vector3(-2.0, 0, -6.84),
		"lab_entry": Vector3(4.5, CELLAR, -8.0), "lab": Vector3(0, CELLAR, -19.5),
		"lab_glass": Vector3(-6.5, CELLAR, -20.5), "nadja": Vector3(-9.8, CELLAR, -20.5),
		"nadja_door": Vector3(-6.5, CELLAR, -17.5), "nadja_hack": Vector3(-7.88, CELLAR, -15.8),
		"tunnel_door": Vector3(0, CELLAR, -23.5), "tunnel_in": Vector3(0, CELLAR, -26.5),
		"tunnel_out": Vector3(-8.0, 0, -27.0),
		"landing": Vector3(-16.0, 0, 31.0), "antenna": Vector3(31.0, 0, 33.0),
		"upper_gate": Vector3(4.0, 0, -8.0), "outer_gate": Vector3(14.0, 0, -10.0),
		"wing": Vector3(7.0, 0, 3.0)
	}
	# The devices hang on a wall and look away from it; Nadja looks through the glass, the
	# helicopter's nose points at the front door, and whoever stands at the mast's control
	# box looks at it.
	var approach: Vector3 = points.front_door_out - points.landing
	facings = {
		"cellar_hack": PI, "nadja_hack": -PI / 2, "nadja": -PI / 2,
		"landing": atan2(-approach.x, -approach.z), "antenna": -PI / 2
	}

# ---------------------------------------------------------------- helpers

func _noise_material(key: String, seed_value: int, frequency: float, tiling: Vector3, roughness: float, bump: float, dark: float = 0.55, metallic: float = 0.0) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = frequency
	noise.fractal_octaves = 4
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(dark, dark, dark), Color.WHITE])
	var albedo := NoiseTexture2D.new()
	albedo.width = 256
	albedo.height = 256
	albedo.seamless = true
	albedo.noise = noise
	albedo.color_ramp = ramp
	var relief := NoiseTexture2D.new()
	relief.width = 256
	relief.height = 256
	relief.seamless = true
	relief.noise = noise
	relief.as_normal_map = true
	relief.bump_strength = bump
	var result := StandardMaterial3D.new()
	result.vertex_color_use_as_albedo = true
	result.vertex_color_is_srgb = true
	result.albedo_texture = albedo
	result.normal_enabled = true
	result.normal_texture = relief
	result.uv1_triplanar = true
	result.uv1_world_triplanar = true
	result.uv1_scale = tiling
	result.roughness = roughness
	result.metallic = metallic
	mats[key] = result
	return result

func _glow_material(color: Color, energy: float) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.emission_enabled = true
	result.emission = color
	result.emission_energy_multiplier = energy
	return result

func _build_materials() -> void:
	# Architectural wood and the yard retain their original, restrained finish.
	_noise_material("siding", 11, 0.02, Vector3(0.3, 3.6, 0.3), 0.92, 5.0)
	_noise_material("plank_v", 12, 0.02, Vector3(3.6, 0.3, 3.6), 0.92, 5.0)
	_noise_material("floor", 13, 0.02, Vector3(0.3, 1.0, 3.6), 0.8, 4.0)
	_noise_material("stone", 14, 0.035, Vector3(0.9, 0.9, 0.9), 0.95, 9.0, 0.45)
	_noise_material("roof", 15, 0.03, Vector3(0.7, 0.7, 0.7), 0.85, 6.0, 0.5)
	_noise_material("metal", 16, 0.03, Vector3(0.8, 0.8, 0.8), 0.6, 3.0, 0.5, 0.55)
	_noise_material("ground", 17, 0.012, Vector3(0.22, 0.22, 0.22), 1.0, 7.0, 0.45)
	_noise_material("cloth", 18, 0.05, Vector3(1.4, 1.4, 1.4), 1.0, 2.0, 0.7)
	var plain := StandardMaterial3D.new()
	plain.vertex_color_use_as_albedo = true
	plain.vertex_color_is_srgb = true
	plain.roughness = 0.9
	mats["plain"] = plain
	# Lamp glass, lenses and signal stripes: unlit, the vertex colour sets the brightness.
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.vertex_color_is_srgb = true
	glow.albedo_color = Color(2.42, 2.42, 2.42)
	mats["glow"] = glow
	# The same for everything that does not hang on the farm's power: the laboratory with
	# its own emergency supply, chem lights, the radio mast. A blackout leaves it alone.
	mats["steady"] = glow.duplicate()
	# Poured concrete and the sealed floor of the laboratory.
	_noise_material("epoxy", 20, 0.03, Vector3(0.4, 0.4, 0.4), 0.5, 0.35, 0.86)
	# Machined steel for security doors and laboratory equipment: smoother than "metal".
	_noise_material("steel", 21, 0.02, Vector3(0.5, 0.5, 0.5), 0.48, 1.2, 0.8, 0.7)
	_surface_material("furniture_wood", "wood", Vector3.ONE * 0.7, 2.1, 0.85)
	_surface_material("concrete", "concrete", Vector3.ONE * 0.65, 1.45, 1.0)
	# Reuse the same concrete textures with distinct finishes: warm walls, cooler/darker
	# floor slabs and lighter worn stair treads. No additional texture sets or lights.
	(mats.concrete as StandardMaterial3D).albedo_color = Color(1.48, 1.45, 1.38)
	var concrete_floor := (mats.concrete as StandardMaterial3D).duplicate() as StandardMaterial3D
	concrete_floor.albedo_color = Color(1.12, 1.18, 1.21)
	concrete_floor.normal_scale = 0.65
	concrete_floor.roughness = 0.88
	concrete_floor.uv1_scale = Vector3.ONE * 0.52
	mats["concrete_floor"] = concrete_floor
	var concrete_steps := (mats.concrete as StandardMaterial3D).duplicate() as StandardMaterial3D
	concrete_steps.albedo_color = Color(1.65, 1.62, 1.51)
	concrete_steps.normal_scale = 0.55
	concrete_steps.roughness = 0.92
	concrete_steps.uv1_scale = Vector3.ONE * 0.8
	mats["concrete_steps"] = concrete_steps
	# Bulletproof glass, and the fluid in the specimen tanks that glows by itself.
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.6, 0.85, 0.82, 0.07)
	glass.roughness = 0.05
	glass.metallic_specular = 0.8
	mats["glass"] = glass
	# What is left of a pane that has burst.
	var shard := StandardMaterial3D.new()
	shard.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shard.albedo_color = Color(0.72, 0.95, 0.88, 0.3)
	shard.roughness = 0.08
	shard.metallic_specular = 1.0
	shard.cull_mode = BaseMaterial3D.CULL_DISABLED
	shard.render_priority = 2
	mats["shard"] = shard
	# What shines by itself in the laboratory and moves while it does: the fluid of the
	# tanks and the bubbles in it, status lights that blink, screens with something on
	# them. Each is drawn by a small programme of its own (see LAB_FLUID and the others).
	# Among see-through things the fluid is drawn first, then its bubbles, then the glass.
	var fluid := _lab_shader("fluid", LAB_FLUID, 0)
	fluid.set_shader_parameter("low", CELLAR + TANK_LOW)
	fluid.set_shader_parameter("tall", TANK_TALL)
	var wet := _lab_shader("wet", LAB_FLUID, 0)
	wet.set_shader_parameter("low", CELLAR + TANK_LOW)
	wet.set_shader_parameter("thin", 1.0)
	_lab_shader("bubbles", LAB_BUBBLES, 1)
	glass.render_priority = 2
	_lab_shader("blink", LAB_BLINK, 0)
	_lab_shader("screen", LAB_SCREEN, 0)
	# Tracks, hay and vehicles have their own surfaces on the farm (_build_farm_materials).
	mats["dirt"] = mats["ground"]
	mats["straw"] = mats["cloth"]
	mats["paint"] = mats["metal"]
	mats["rubber"] = mats["plain"]
	mats["chrome"] = mats["steel"]
	mats["car_glass"] = mats["glass"]

## The farm's own surfaces (scripts/farm_surface.gdshader with the textures of
## assets/surfaces/farm, made by tools/make_farm_surfaces.py) take the place of the plain
## noise of the shared materials. Mission two keeps those: it never calls this.
const FARM_SURFACE := preload("res://scripts/farm_surface.gdshader")
var farm_materials: Array[ShaderMaterial] = []
## How large a shadowing lamp is (soft shadows); only the farm sets it.
var bulb_size := 0.0
## The farm furnishes with models (assets/models/polyhaven) where mission two keeps boxes.
var use_models := false
var model_scenes: Dictionary = {}
## Lit glass of model lamps on the farm's circuit: [material, energy].
var lamp_glass: Array = []
## Their materials as drawn here: painted for daylight, so a little darker (see TREE_TINT).
var model_paints: Dictionary = {}
const MODEL_TINT := Color(0.74, 0.72, 0.7)

func _build_farm_materials() -> void:
	bulb_size = 0.09
	use_models = true
	# Insides of the buildings, where no rain gets: [low corner, high corner].
	var dry := [
		[Vector3(-HX, -1.0, -HZ), Vector3(HX, UPPER_TOP + 0.1, HZ)],
		[Vector3(-7.2, -1.0, HZ + 0.15), Vector3(7.2, 2.66, 11.95)],
		[Vector3(BARN.position.x + 0.08, -1.0, BARN.position.y + 0.08), Vector3(BARN.end.x - 0.08, 3.95, BARN.end.y - 0.08)],
		[Vector3(GARAGE.position.x + 0.06, -1.0, GARAGE.position.y + 0.06), Vector3(GARAGE.end.x - 0.06, 2.88, GARAGE.end.y + 0.25)],
		[Vector3(GUEST.position.x + 0.13, -1.0, GUEST.position.y + 0.13), Vector3(GUEST.end.x - 0.13, 2.75, GUEST.end.y - 0.13)],
		[Vector3(SHED.position.x + 0.06, -1.0, SHED.position.y + 0.06), Vector3(SHED.end.x - 0.06, 2.15, SHED.end.y - 0.06)],
		[Vector3(BUNKER.position.x, -1.0, BUNKER.position.y), Vector3(BUNKER.end.x, 3.0, BUNKER.end.y)]
	]
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for box in dry:
		low.append(box[0])
		high.append(box[1])
	var macro: Texture2D = load("res://assets/surfaces/farm/macro.png")
	var farm := func(key: String, surface: String, metres: float, brightness: float, extra: Dictionary = {}) -> ShaderMaterial:
		var material := ShaderMaterial.new()
		material.shader = FARM_SURFACE
		var base := "res://assets/surfaces/farm/" + surface
		material.set_shader_parameter("albedo_map", load(base + "_albedo.jpg"))
		material.set_shader_parameter("normal_map", load(base + "_normal.jpg"))
		material.set_shader_parameter("roughness_map", load(base + "_roughness.jpg"))
		material.set_shader_parameter("macro_map", macro)
		material.set_shader_parameter("metres", metres)
		material.set_shader_parameter("brightness", brightness)
		material.set_shader_parameter("dry_low", low)
		material.set_shader_parameter("dry_high", high)
		material.set_shader_parameter("dry_count", low.size())
		material.set_shader_parameter("weathered", 1.0)
		for name in extra:
			if String(name).ends_with("_b") and extra[name] is String:
				material.set_shader_parameter(name, load("res://assets/surfaces/farm/" + String(extra[name]) + "_" + String(name).trim_suffix("_b") + ".jpg"))
			else:
				material.set_shader_parameter(name, extra[name])
		mats[key] = material
		farm_materials.append(material)
		return material
	# Indoors the boards of the walls show their inner face: oiled, never rained on.
	farm.call("siding", "siding", 1.7, 2.3, {"board_shift": 1.0, "tint_saturation": 0.75, "normal_depth": 1.1, "wet_gloss": 0.28, "specular": 0.32, "roughness_add": 0.05, "albedo_b": "panel", "normal_b": "panel", "roughness_b": "panel", "dry_b": 1.0, "metres_b": 1.8, "brightness_b": 2.5})
	farm.call("plank_v", "planks", 1.7, 2.5, {"board_shift": 1.0, "tint_saturation": 0.8, "normal_depth": 1.1, "wet_gloss": 0.28, "specular": 0.32, "roughness_add": 0.05})
	farm.call("floor", "floor", 1.9, 2.4, {"board_shift": 1.0, "tint_saturation": 0.55, "normal_depth": 0.9, "macro_strength": 0.12, "wet_gloss": 0.35, "specular": 0.38, "roughness_add": 0.12})
	farm.call("fracture", "stone", 5.7, 4.7, {"normal_depth":0.34, "wet_gloss":0.12, "specular":0.23, "roughness_add":0.21, "tint_saturation":0.91})
	farm.call("splinter", "planks", 2.4, 3.2, {"normal_depth":0.68, "wet_gloss":0.17, "specular":0.25, "roughness_add":0.15})
	farm.call("stone", "stone", 1.5, 3.4, {"tint_saturation": 0.5, "normal_depth": 1.2})
	farm.call("roof", "shingle", 2.2, 2.6, {"tint_saturation": 0.6, "splash": 0.0, "wet_gloss": 0.5, "macro_strength": 0.3, "board_shift": 1.0})
	farm.call("metal", "metal", 1.3, 1.25, {"metallic": 0.45, "roughness_scale": 0.95, "normal_depth": 0.8, "splash": 0.6})
	farm.call("ground", "meadow", 3.2, 5.2, {"tint_saturation": 0.45, "albedo_b": "dirt", "normal_b": "dirt", "roughness_b": "dirt", "blend_b": 0.65, "metres_b": 2.6, "brightness_b": 3.6, "puddles": 0.95, "path_puddles": 1.1, "wet_gloss": 0.4, "splash": 0.0, "macro_strength": 0.25})
	farm.call("dirt", "dirt", 2.6, 3.6, {"tint_saturation": 0.5, "puddles": 1.15, "wet_gloss": 0.55, "splash": 0.0, "macro_strength": 0.22})
	farm.call("cloth", "fabric", 0.55, 0.85, {"normal_depth": 0.7, "splash": 0.0, "wet_gloss": 0.25})
	# Vehicles: paint over the rusty sheet, chrome, tyres and tinted glass.
	farm.call("paint", "carpaint", 1.4, 0.82, {"metallic": 0.25, "normal_depth": 0.6, "splash": 0.8, "macro_strength": 0.1})
	var chrome := StandardMaterial3D.new()
	chrome.vertex_color_use_as_albedo = true
	chrome.vertex_color_is_srgb = true
	chrome.metallic = 0.85
	chrome.roughness = 0.36
	chrome.albedo_color = Color(0.8, 0.8, 0.8)
	mats["chrome"] = chrome
	var rubber := StandardMaterial3D.new()
	rubber.vertex_color_use_as_albedo = true
	rubber.vertex_color_is_srgb = true
	rubber.roughness = 0.72
	rubber.metallic_specular = 0.35
	mats["rubber"] = rubber
	var pane := StandardMaterial3D.new()
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.albedo_color = Color(0.05, 0.065, 0.07, 0.5)
	pane.roughness = 0.04
	pane.metallic_specular = 1.0
	mats["car_glass"] = pane
	farm.call("straw", "straw", 1.1, 2.6, {"board_shift": 1.0, "tint_saturation": 0.35, "normal_depth": 1.2, "splash": 0.0, "wet_gloss": 0.3})

## A material of the laboratory that is drawn by its own programme. All of them have a
## value `power`: how brightly they shine (see lab_glow).
func _surface_material(key: String, family: String, tiling: Vector3, brightness: float, relief: float) -> void:
	var base := "res://assets/surfaces/" + family
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.albedo_color = Color(brightness, brightness, brightness)
	material.albedo_texture = load(base + "_albedo.png")
	material.normal_enabled = true
	material.normal_texture = load(base + "_normal.png")
	material.normal_scale = relief
	material.roughness_texture = load(base + "_roughness.png")
	material.roughness = 1.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = tiling
	mats[key] = material

func _lab_shader(key: String, code: String, priority: int) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var material := ShaderMaterial.new()
	material.shader = shader
	material.render_priority = priority
	mats[key] = material
	lab_shaders.append(material)
	return material

## Dims everything in the basement that shines by itself, apart from its lamps: lamp
## glass, signal lights, screens, the fluid in the tanks and what floats in it. 1 is how
## it is built, 0 is dark. (Pictures that look for light leaking in from outside use it.)
func lab_glow(share: float) -> void:
	(mats["steady"] as StandardMaterial3D).albedo_color = Color(2.42 * share, 2.42 * share, 2.42 * share)
	for material in lab_shaders:
		material.set_shader_parameter("power", share)
	for specimen in specimens:
		specimen.call("set_power", share)

## Slides the drive of server `index` (see `servers`) `out` metres out of its bay. With
## `there` false it is gone altogether: somebody has pulled it.
func set_drive(index: int, out: float, there: bool = true) -> void:
	if index < 0 or index >= servers.size():
		return
	var server: Dictionary = servers[index]
	var drive: Node3D = server.drive
	drive.visible = there
	drive.position = (server.home as Vector3) + (server.out as Vector3) * out

## Lets the following part of the map roll its own dice, so that adding to it never
## changes the looks of what is built after it; _shared_dice hands the old ones back.
func _own_dice(seed_value: int) -> void:
	dice_states.append(random.state)
	random.seed = seed_value

func _shared_dice() -> void:
	random.state = dice_states.pop_back()

## Builds something into a batch that is thrown away. Used where a part of the old map
## is gone: its dice are still rolled, and everything after it stays as it was.
func _ghost(build: Callable) -> void:
	var real := batch
	batch = MeshBatch.new()
	build.call()
	batch = real

func _vary(color: Color, amount: float) -> Color:
	var shift := random.randf_range(-amount, amount)
	return Color(clampf(color.r + shift, 0, 1), clampf(color.g + shift * 0.95, 0, 1), clampf(color.b + shift * 0.9, 0, 1))

## Selects the mesh chunk that the following geometry goes into.
func _chunk(id: String, shadows: bool = true) -> void:
	if not chunks.has(id):
		chunks[id] = MeshBatch.new()
		chunk_shadows[id] = shadows
	batch = chunks[id]

## Yard props are grouped in 30 m tiles.
func _yard_chunk(pos: Vector3) -> void:
	_chunk("Yard_%d_%d" % [int(floor((pos.x + 60.0) / 30.0)), int(floor((pos.z + 60.0) / 30.0))])

func _part(material: String, center: Vector3, size: Vector3, color: Color, degrees: Vector3 = Vector3.ZERO) -> void:
	var orientation := Basis.IDENTITY
	if degrees != Vector3.ZERO:
		orientation = Basis.from_euler(degrees * (PI / 180.0))
	batch.box(mats[material], center, size, color, orientation)

## Places a box in the local frame of `frame`, e.g. for a parked vehicle or turned furniture.
func _placed(frame: Transform3D, material: String, local: Vector3, size: Vector3, color: Color, degrees: Vector3 = Vector3.ZERO) -> void:
	batch.box(mats[material], frame * local, size, color, frame.basis * Basis.from_euler(degrees * (PI / 180.0)))

## Emissive box or ball; `strength` up to 7 is the brightness relative to white.
func _glow_box(center: Vector3, size: Vector3, color: Color, strength: float, orientation: Basis = Basis.IDENTITY) -> void:
	var factor := pow(clampf(strength / 7.0, 0.0, 1.0), 1.0 / 2.2)
	batch.box(mats[glow_key], center, size, Color(color.r * factor, color.g * factor, color.b * factor), orientation)

func _glow_ball(center: Vector3, radius: float, color: Color, strength: float) -> void:
	var factor := pow(clampf(strength / 7.0, 0.0, 1.0), 1.0 / 2.2)
	batch.ellipsoid(mats[glow_key], center, Vector3.ONE * radius, Color(color.r * factor, color.g * factor, color.b * factor), Basis.IDENTITY, 8, 5)

func _add_shape(owner_body: StaticBody3D, center: Vector3, size: Vector3, orientation: Basis = Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = Transform3D(orientation, center)
	if snag_firm > 0:
		collision.set_meta("firm", true)
	owner_body.add_child(collision)

# --- what one gets stuck on

## Small things on a floor are not solid: nobody should hang on a pot plant, a post, a
## fallen chair. `_solid` and `_round_solid` ask snag_kind and build nothing for what it
## calls small - no shape, no cap, no place in the paths; its look stays. (Off: a map as
## it was built before the rule, for tools/snag_check.gd.)
var snag_rule := true
## The kinds of small thing the rule lets go on this map. On the farm posts stay: they
## carry its porches and roofs, and its walls are built of narrow pieces. The map of
## mission two lets all three go (HiveCore).
var snag_goes: Array = ["low", "small"]
## While above zero, what is made solid stays solid whatever its size, and is marked so:
## for a builder that wants a small thing to stand firm (see _firm_solid).
var snag_firm := 0
## How many colliders the rule has let go, by kind.
var snag_dropped := {"low": 0, "thin": 0, "small": 0}
## Below this the top of a thing is under one's knee.
const SNAG_LOW := 0.59
## A low thing longer than this is no prop but a bench, a cot, a kerb, a row of sandbags.
const SNAG_LONG := 1.7
## A post: no wider than SNAG_THIN across and no longer than SNAG_SHORT along.
const SNAG_THIN := 0.3
const SNAG_SHORT := 0.6
## A small thing: no wider than SNAG_SMALL either way, its top below one's hip.
const SNAG_SMALL := 0.7
const SNAG_HIP := 0.85

## The floors a spot of the map can stand on (their numbers).
func _snag_levels(_flat: Vector2) -> Array:
	return [0, 1, 2]

## The floor a box stands on and how far its top is over it: [number of the floor, metres],
## or [] for what is part of a floor (its top no higher than a step) or hangs clear of
## one's knee.
func _snag_floor(center: Vector3, size: Vector3) -> Array:
	var top := center.y + size.y * 0.5
	var bottom := center.y - size.y * 0.5
	for level in _snag_levels(Vector2(center.x, center.z)):
		var floor_y := level_height(level)
		# (Not what comes up through it from the storey below: a wall, a shaft.)
		if top > floor_y + 0.12 and bottom < floor_y + 0.5 and bottom > floor_y - 0.6:
			return [level, top - floor_y]
	return []

## What makes a box on a floor a thing nobody should hang on: "low" (its top under one's
## knee), "thin" (a post) or "small" (a pot plant, a bin) - or "" for what stands firm:
## furniture, crates from hip height, walls, pillars, railings, anything long. `size` is
## the thing's own size, before it is turned.
func snag_kind(center: Vector3, size: Vector3) -> String:
	var stands := _snag_floor(center, size)
	if stands.is_empty():
		return ""
	var wide := maxf(size.x, size.z)
	var narrow := minf(size.x, size.z)
	var over := float(stands[1])
	# (A millimetre of grace: a shape keeps its size less exactly than a script does.)
	if over < SNAG_LOW and wide <= SNAG_LONG + 0.001:
		return "low"
	if narrow <= SNAG_THIN + 0.001 and wide <= SNAG_SHORT + 0.001:
		return "thin"
	if wide <= SNAG_SMALL + 0.001 and over <= SNAG_HIP + 0.001:
		return "small"
	return ""

## Whether the builders let a box go: a small thing of a kind this map lets go.
func _snag_goes(center: Vector3, size: Vector3) -> String:
	var small := snag_kind(center, size)
	return small if snag_goes.has(small) else ""

## A solid box that stays solid whatever its size (see snag_rule): something small that
## is meant to stop a body - the foot of a thing one must not walk through.
func _firm_solid(center: Vector3, size: Vector3, blocks_path: bool = true, yaw: float = 0.0) -> void:
	snag_firm += 1
	_solid(center, size, blocks_path, yaw)
	snag_firm -= 1

## Every collider of the map that stands on a floor, upright (what leans is a ramp), as
## {shape, at, size, low, high, wide, narrow, level, over, kind, firm}: `kind` is what
## snag_kind says of it, `firm` whether a builder wanted it solid all the same.
func floor_solids() -> Array:
	var found: Array = []
	for owner_body in [body, rails]:
		for child in owner_body.get_children():
			var node := child as CollisionShape3D
			if node == null:
				continue
			var size := Vector3.ZERO
			if node.shape is BoxShape3D:
				size = (node.shape as BoxShape3D).size
			elif node.shape is CylinderShape3D:
				var drum := node.shape as CylinderShape3D
				size = Vector3(drum.radius * 2.0, drum.height, drum.radius * 2.0)
			else:
				continue
			var turn := node.transform.basis
			if absf(turn.y.y) < 0.999:
				continue
			var at := node.transform.origin
			var stands := _snag_floor(at, size)
			if stands.is_empty():
				continue
			var half := (turn.x.abs() * size.x + turn.y.abs() * size.y + turn.z.abs() * size.z) * 0.5
			found.append({
				"shape": node, "at": at, "size": size, "low": at - half, "high": at + half, "wide": maxf(size.x, size.z), "narrow": minf(size.x, size.z),
				"level": int(stands[0]), "over": float(stands[1]), "kind": snag_kind(at, size), "firm": node.has_meta("firm")
			})
	return found

## The colliders that should not be there: small things on a floor (snag_kind) that are
## solid without a builder having wanted it (see _firm_solid). The builders let them go
## by themselves, so this lists what was made solid past them.
func snags() -> Array:
	var found: Array = []
	for entry in floor_solids():
		if snag_goes.has(str(entry.kind)) and not bool(entry.firm):
			found.append(entry)
	return found

## Records a box as an obstacle on every storey whose walking space it reaches into.
func _register(center: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var extent := Vector2(size.x, size.z)
	if yaw != 0.0:
		var c := absf(cos(yaw))
		var s := absf(sin(yaw))
		extent = Vector2(size.x * c + size.z * s, size.x * s + size.z * c)
	var rect := Rect2(Vector2(center.x, center.z) - extent * 0.5, extent).grow(NAV_MARGIN)
	var bottom := center.y - size.y * 0.5
	var top := center.y + size.y * 0.5
	for level in range(3):
		var floor_y := level_height(level)
		if top > floor_y + 0.12 and bottom < floor_y + 1.9:
			obstacles[level].append(rect)

## Solid box on the world layer. With `blocks_path` it also blocks navigation on the
## storey it stands on. Collision ends at the visible top so low props can be jumped on.
func _solid(center: Vector3, size: Vector3, blocks_path: bool = true, yaw: float = 0.0) -> void:
	# (A small thing on a floor is not solid at all: see snag_kind.)
	if snag_rule and snag_firm == 0:
		var small := _snag_goes(center, size)
		if small != "":
			snag_dropped[small] += 1
			return
	_add_shape(body, center, size, Basis(Vector3.UP, yaw))
	if not blocks_path:
		return
	_register(center, size, yaw)

## Box that stops bodies but lets bullets through (railings, fences, window openings).
func _rail_solid(center: Vector3, size: Vector3, blocks_path: bool = true, yaw: float = 0.0) -> void:
	_add_shape(rails, center, size, Basis(Vector3.UP, yaw))
	if blocks_path:
		_register(center, size, yaw)

## Upright round obstacle such as a silo or a tank.
func _round_solid(base: Vector3, radius: float, height: float) -> void:
	if snag_rule and snag_firm == 0:
		var small := _snag_goes(base + Vector3(0, height * 0.5, 0), Vector3(radius * 2.0, height, radius * 2.0))
		if small != "":
			snag_dropped[small] += 1
			return
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = base + Vector3(0, height * 0.5, 0)
	if snag_firm > 0:
		collision.set_meta("firm", true)
	body.add_child(collision)
	_register(base + Vector3(0, height * 0.5, 0), Vector3(radius * 1.8, height, radius * 1.8))

func _prop(material: String, center: Vector3, size: Vector3, color: Color, solid: bool = true) -> void:
	_part(material, center, size, color)
	if solid:
		_solid(center, size)

func lettering(text: String, pos: Vector3, size: int, color: Color, billboard: bool = false) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = size
	label.pixel_size = 0.006
	label.modulate = color
	label.outline_size = 5
	label.outline_modulate = Color(0, 0, 0, 0.8)
	label.double_sided = false
	label.position = pos
	if billboard:
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)
	return label

## `fade` is the distance at which the lamp starts to fade out for a far-away viewer.
func _light(pos: Vector3, color: Color, energy: float, reach: float, shadows: bool, flicker: float, fog: float = 1.0, fade: float = 62.0) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = pos
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.3
	lamp.shadow_enabled = shadows
	lamp.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	# A bulb is not a point: shadows grow soft away from what casts them.
	lamp.light_size = bulb_size if shadows else 0.0
	lamp.shadow_bias = 0.08
	lamp.light_volumetric_fog_energy = fog
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = fade
	lamp.distance_fade_length = 14.0
	lamp.distance_fade_shadow = minf(fade, 46.0)
	add_child(lamp)
	flickers.append({"light": lamp, "energy": energy, "amount": flicker, "offset": random.randf() * 100.0, "wired": true})
	return lamp

## Lamp that shines in a wide cone and casts no shadows. Aimed downwards it cannot leak
## through a ceiling into the storey above, which a shadowless omni light would do.
func _spot(pos: Vector3, aim: Vector3, color: Color, energy: float, reach: float, angle: float, flicker: float, fog: float = 1.0, fade: float = 62.0) -> SpotLight3D:
	var lamp := SpotLight3D.new()
	var direction := aim.normalized()
	lamp.position = pos
	lamp.basis = Basis.looking_at(direction, Vector3.RIGHT if absf(direction.y) > 0.9 else Vector3.UP)
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.spot_range = reach
	lamp.spot_angle = angle
	lamp.spot_attenuation = 1.2
	lamp.spot_angle_attenuation = 2.5
	lamp.shadow_enabled = false
	lamp.light_volumetric_fog_energy = fog
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = fade
	lamp.distance_fade_length = 14.0
	add_child(lamp)
	flickers.append({"light": lamp, "energy": energy, "amount": flicker, "offset": random.randf() * 100.0, "wired": true})
	return lamp

## Lamp hanging on a cord from a ceiling at height `ceiling`: a bare bulb that casts
## shadows, or a bulb under a tin shade that only lights what is below it.
func _bulb(pos: Vector3, energy: float, reach: float, flicker: float, ceiling: float = CEILING, shadows: bool = false) -> Light3D:
	var drop := ceiling - pos.y
	_part("plain", pos + Vector3(0, drop * 0.5 + 0.06, 0), Vector3(0.012, drop, 0.012), Color("0c0c0c"))
	_part("plain", pos + Vector3(0, 0.085, 0), Vector3(0.05, 0.07, 0.05), Color("2b2a26"))
	_glow_ball(pos, 0.05, Color("ffcf8a"), 5.0)
	if shadows:
		return _light(pos - Vector3(0, 0.1, 0), Color("ffbd75"), energy, reach, true, flicker, 0.6)
	batch.cylinder(mats["metal"], pos + Vector3(0, 0.02, 0), 0.19, 0.03, 0.12, Color("23221f"), 10)
	# A faint glow with a short reach keeps the ceiling above the shade from going black.
	_light(pos + Vector3(0, 0.12, 0), Color("ffbd75"), energy * 0.4, minf(3.0, drop + 2.0), false, flicker, 0.2)
	return _spot(pos - Vector3(0, 0.03, 0), Vector3.DOWN, Color("ffbd75"), energy * 1.3, reach, 82.0, flicker, 0.6)

## Caged lamp on an outside wall, shining down and outwards; `out` points away from the wall.
func _wall_lamp(pos: Vector3, out: Vector3, color: Color, energy: float, reach: float, flicker: float) -> SpotLight3D:
	if use_models:
		_haven_model("industrial_wall_lamp", pos + Vector3(0, -0.08, 0) - out * 0.1, atan2(out.x, out.z), 1.0, Basis.IDENTITY, {"industrial_wall_lamp_glass": [color, 2.6, true]})
	else:
		_part("metal", pos, Vector3(0.2, 0.1, 0.2), Color("1b1b1a"))
		_part("metal", pos + out * 0.06 + Vector3(0, -0.1, 0), Vector3(0.14, 0.16, 0.14), Color("23221f"))
		_glow_box(pos + out * 0.08 + Vector3(0, -0.11, 0), Vector3(0.09, 0.11, 0.09), color, 4.5)
	return _spot(pos + out * 0.3 + Vector3(0, -0.12, 0), Vector3.DOWN + out * 0.55, color, energy * 2.2, reach + 1.5, 74.0, flicker, 1.3, 52.0)

# ---------------------------------------------------------------- lighting

func _build_environment() -> void:
	var world := WorldEnvironment.new()
	world.name = "Night"
	environment = Environment.new()
	var sky := Sky.new()
	var sky_shader := Shader.new()
	sky_shader.code = NIGHT_SKY
	var sky_material := ShaderMaterial.new()
	sky_material.shader = sky_shader
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = NIGHT_AMBIENT
	environment.ambient_light_energy = NIGHT_AMBIENT_ENERGY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.10
	environment.tonemap_white = 6.0
	environment.ssao_enabled = true
	environment.ssao_radius = 1.2
	environment.ssao_intensity = 2.4
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_bloom = 0.06
	environment.glow_hdr_threshold = 0.95
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.15, 0.18, 0.23)
	environment.fog_light_energy = 1.0
	environment.fog_density = 0.024
	environment.fog_sky_affect = 0.85
	environment.fog_sun_scatter = 0.0
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.03
	environment.volumetric_fog_albedo = Color(0.78, 0.84, 0.9)
	environment.volumetric_fog_emission = Color(0.032, 0.043, 0.06)
	environment.volumetric_fog_emission_energy = 1.0
	environment.volumetric_fog_anisotropy = 0.55
	environment.volumetric_fog_length = 72.0
	environment.volumetric_fog_detail_spread = 2.2
	environment.volumetric_fog_ambient_inject = 0.35
	environment.volumetric_fog_sky_affect = 0.9
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 0.88
	environment.adjustment_contrast = 1.06
	# A filmic curve: the shadows lean cold, the lamplight warm.
	var grade := Gradient.new()
	grade.offsets = PackedFloat32Array([0.0, 0.18, 0.55, 1.0])
	grade.colors = PackedColorArray([Color(0.0, 0.008, 0.02), Color(0.16, 0.18, 0.205), Color(0.56, 0.55, 0.53), Color(1.0, 0.975, 0.93)])
	var curve := GradientTexture1D.new()
	curve.gradient = grade
	curve.width = 256
	environment.adjustment_color_correction = curve
	# Light that bounces off what it falls on, and what wet surfaces mirror (both can be
	# switched off with the 3D resolution, see set_rich_light).
	environment.ssil_radius = 3.0
	environment.ssil_intensity = 1.3
	environment.ssil_sharpness = 0.98
	environment.ssil_normal_rejection = 1.0
	environment.ssr_max_steps = 48
	environment.ssr_fade_in = 0.12
	environment.ssr_fade_out = 2.0
	environment.ssr_depth_tolerance = 0.3
	set_rich_light(true)
	world.environment = environment
	add_child(world)
	_build_lens()
	moon = DirectionalLight3D.new()
	moon.name = "Moonlight"
	moon.light_color = Color(0.56, 0.69, 0.92)
	moon.light_energy = MOONLIGHT
	moon.basis = Basis.looking_at(-MOON_DIRECTION.normalized(), Vector3.UP)
	moon.shadow_enabled = true
	moon.shadow_bias = 0.05
	moon.shadow_normal_bias = 1.4
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 60
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	moon.light_angular_distance = 0.5
	moon.light_volumetric_fog_energy = 0.9
	add_child(moon)

## The night sky: dark blue towards the top, the moon (the light that lights the farm)
## with its seas and a halo, ragged rain clouds that leave gaps for it. Nothing in it
## moves, so its reflections are worked out once.
const NIGHT_SKY := """shader_type sky;
uniform vec3 top_color : source_color = vec3(0.014, 0.02, 0.032);
uniform vec3 horizon_color : source_color = vec3(0.06, 0.075, 0.095);
uniform vec3 ground_color : source_color = vec3(0.01, 0.013, 0.017);
uniform vec3 moon_color : source_color = vec3(0.86, 0.9, 1.0);
uniform float moon_size = 0.04;
uniform float moon_energy = 26.0;
uniform float dawn = 0.0;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += noise(p) * amp;
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		amp *= 0.5;
	}
	return sum;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = dir.y;
	vec3 colour = up > 0.0 ? mix(horizon_color, top_color, pow(clamp(up, 0.0, 1.0), 0.45)) : mix(horizon_color, ground_color, pow(clamp(-up, 0.0, 1.0), 0.4));
	vec3 moon = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION) : normalize(vec3(-0.24, 0.82, -0.52));
	float angle = acos(clamp(dot(dir, moon), -1.0, 1.0));
	// Clouds over the sky, thinner near the top: a ceiling with holes.
	vec2 spread = dir.xz / max(up + 0.25, 0.05);
	float cloud = smoothstep(0.42, 0.72, fbm(vec3(spread * 0.9, 2.0)));
	cloud *= smoothstep(-0.05, 0.25, up);
	// The halo around the moon, broad and faint, then tight around the disc.
	float halo = exp(-angle * 9.0) * 0.6 + exp(-angle * 40.0) * 1.4;
	// (Bright enough to come through the haze that lies over the sky.)
	colour += moon_color * halo * 0.45 * (1.0 - cloud * 0.4);
	// Clouds take the moonlight on their edges near it.
	vec3 cloud_colour = mix(vec3(0.02, 0.025, 0.03), moon_color * 0.25, clamp(halo * 0.5, 0.0, 1.0));
	colour = mix(colour, cloud_colour, cloud * 0.85);
	// The disc: dimmer at its rim, with darker seas.
	if (angle < moon_size * 1.05) {
		vec3 side = normalize(cross(moon, vec3(0.0, 1.0, 0.0)));
		vec3 rise = cross(side, moon);
		vec2 face = vec2(dot(dir - moon, side), dot(dir - moon, rise)) / moon_size;
		float r = length(face);
		float limb = sqrt(clamp(1.0 - r * r, 0.0, 1.0));
		float seas = smoothstep(0.45, 0.62, fbm(vec3(face * 2.2, 7.0)));
		float craters = fbm(vec3(face * 9.0, 3.0));
		vec3 surface = moon_color * (0.55 + 0.45 * limb) * (1.0 - seas * 0.35) * (0.9 + craters * 0.2);
		float edge = smoothstep(1.0, 0.94, r);
		float veil = 1.0 - cloud * 0.8;
		colour = mix(colour, surface * moon_energy * veil, edge);
	}
	float east = pow(max(0.0, dot(dir, normalize(vec3(0.63, 0.08, -0.78)))), 5.0);
	vec3 sunrise = mix(vec3(0.82, 0.39, 0.21), vec3(0.09, 0.19, 0.39), smoothstep(0.0, 0.48, up));
	sunrise *= (0.36 + east * 1.1) * (1.0 - 0.52 * cloud);
	COLOR = mix(colour, sunrise, dawn * smoothstep(-0.2, 0.02, up));
}
"""

## Bounced light (SSIL) and reflections (SSR) cost a few milliseconds a frame; the game
## switches them off with a small 3D resolution (Game.set_render_scale).
func set_rich_light(on: bool) -> void:
	environment.ssil_enabled = on
	environment.ssr_enabled = on

const LENS := """shader_type canvas_item;
uniform float vignette = 0.38;
uniform float grain = 0.03;
void fragment() {
	vec2 centred = SCREEN_UV - 0.5;
	float edge = smoothstep(0.32, 0.86, length(centred * vec2(1.0, 0.78))) * vignette;
	float noise = fract(sin(dot(floor(FRAGCOORD.xy) + floor(TIME * 24.0) * vec2(17.0, 59.0), vec2(12.9898, 78.233))) * 43758.5453);
	float amount = edge + grain;
	COLOR = vec4(vec3(noise * grain / max(amount, 0.0001)), amount);
}
"""

## A darker rim and fine film grain over the picture, under the HUD and the menus.
func _build_lens() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Lens"
	layer.layer = -5
	var veil := ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = LENS
	var paint := ShaderMaterial.new()
	paint.shader = shader
	veil.material = paint
	layer.add_child(veil)
	add_child(layer)

# ---------------------------------------------------------------- terrain

## Keeps grass off an area: 1 thins it out (tracks), 2 removes it completely (floors).
func _mask_rect(rect: Rect2, value: int = 1) -> void:
	var x0 := clampi(int(floor((rect.position.x - GRASS_ORIGIN.x) * 2.0)), 0, GRASS_CELLS - 1)
	var x1 := clampi(int(floor((rect.end.x - GRASS_ORIGIN.x) * 2.0)), 0, GRASS_CELLS - 1)
	var z0 := clampi(int(floor((rect.position.y - GRASS_ORIGIN.y) * 2.0)), 0, GRASS_CELLS - 1)
	var z1 := clampi(int(floor((rect.end.y - GRASS_ORIGIN.y) * 2.0)), 0, GRASS_CELLS - 1)
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			grass_mask[z * GRASS_CELLS + x] = maxi(value, grass_mask[z * GRASS_CELLS + x])

func _grass_blocked(point: Vector2) -> bool:
	var x := int(floor((point.x - GRASS_ORIGIN.x) * 2.0))
	var z := int(floor((point.y - GRASS_ORIGIN.y) * 2.0))
	if x < 0 or z < 0 or x >= GRASS_CELLS or z >= GRASS_CELLS:
		return false
	var value := grass_mask[z * GRASS_CELLS + x]
	return value == 2 or (value == 1 and random.randf() < 0.93)

## Gravel track along a line of points, painted into the ground (PATH_* and
## farm_surface.gdshader): its corners rounded, its width breathing a little, two ruts
## pressed into the wider ones by wheels. Grass stays off it.
func _dirt_path(route: Array, width: float) -> void:
	# The dice are thrown as when the track was laid in pieces, so that everything built
	# after it stays where it was.
	for i in range(route.size() - 1):
		var pieces := maxi(1, int(ceil((route[i] as Vector2).distance_to(route[i + 1]) / 2.6)))
		for piece in range(pieces):
			random.randf_range(-0.2, 0.2)
			random.randf_range(-0.2, 0.2)
			random.randf_range(0.85, 1.15)
			_vary(Color("3a3024"), 0.03)
			random.randf_range(-7, 7)
	var line: Array = route.duplicate()
	for round in range(3):
		var softer: Array = [line[0]]
		for i in range(line.size() - 1):
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			softer.append(a.lerp(b, 0.25))
			softer.append(a.lerp(b, 0.75))
		softer.append(line[-1])
		line = softer
	if path_image == null:
		path_image = Image.create(PATH_PIXELS, PATH_PIXELS, false, Image.FORMAT_RG8)
	var per_metre := PATH_PIXELS / PATH_SIZE.x
	var soft := 0.9
	var ruts := width >= 2.1
	for i in range(line.size() - 1):
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var reach := width * 0.5 * 1.15 + soft
		var low := (Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * reach - PATH_ORIGIN) * per_metre
		var high := (Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * reach - PATH_ORIGIN) * per_metre
		var along := b - a
		var span := maxf(along.length_squared(), 1e-6)
		for py in range(maxi(int(low.y), 0), mini(int(high.y) + 1, PATH_PIXELS)):
			for px in range(maxi(int(low.x), 0), mini(int(high.x) + 1, PATH_PIXELS)):
				var p := PATH_ORIGIN + (Vector2(px, py) + Vector2(0.5, 0.5)) / per_metre
				var t := clampf((p - a).dot(along) / span, 0.0, 1.0)
				var nearest := a + along * t
				var d := p.distance_to(nearest)
				# The track is not equally wide everywhere.
				var half := width * 0.5 * (1.0 + 0.12 * sin(nearest.x * 0.37 + nearest.y * 0.23) + 0.06 * sin(nearest.x * 1.3 - nearest.y * 0.9))
				var cover := clampf((half + soft * 0.5 - d) / soft, 0.0, 1.0)
				if cover <= 0.0:
					continue
				cover = cover * cover * (3.0 - 2.0 * cover)
				var groove := 0.0
				if ruts:
					var off := absf(d - width * 0.27)
					groove = clampf(1.0 - off / 0.22, 0.0, 1.0) * clampf((half - d) / 0.4, 0.0, 1.0)
				var was := path_image.get_pixel(px, py)
				path_image.set_pixel(px, py, Color(maxf(was.r, cover), maxf(was.g, groove), 0))
	for i in range(route.size() - 1):
		var a: Vector2 = route[i]
		var b: Vector2 = route[i + 1]
		var marks := int(ceil(a.distance_to(b) / 0.5)) + 1
		for mark in range(marks + 1):
			var p := a.lerp(b, float(mark) / marks)
			_mask_rect(Rect2(p - Vector2.ONE * width * 0.42, Vector2.ONE * width * 0.84))

## Hands the painted paths to the ground.
func _finish_paths() -> void:
	if path_image == null or not mats.has("ground") or not (mats["ground"] is ShaderMaterial):
		return
	var ground := mats["ground"] as ShaderMaterial
	if ground.shader != FARM_SURFACE:
		return
	var base := "res://assets/surfaces/farm/gravel"
	ground.set_shader_parameter("path_map", ImageTexture.create_from_image(path_image))
	ground.set_shader_parameter("albedo_c", load(base + "_albedo.jpg"))
	ground.set_shader_parameter("normal_c", load(base + "_normal.jpg"))
	ground.set_shader_parameter("roughness_c", load(base + "_roughness.jpg"))
	ground.set_shader_parameter("path_origin", PATH_ORIGIN)
	ground.set_shader_parameter("path_size", PATH_SIZE)
	ground.set_shader_parameter("paths", 1.0)

func _span(x0: float, z0: float, x1: float, z1: float) -> Rect2:
	return Rect2(x0, z0, x1 - x0, z1 - z0)

## Rectangles that cover `area` and leave the `holes` open.
func _tiles(area: Rect2, holes: Array) -> Array[Rect2]:
	var edges: Array[float] = [area.position.y, area.end.y]
	for hole in holes:
		var gap: Rect2 = hole
		edges.append(clampf(gap.position.y, area.position.y, area.end.y))
		edges.append(clampf(gap.end.y, area.position.y, area.end.y))
	edges.sort()
	var tiles: Array[Rect2] = []
	for i in range(edges.size() - 1):
		var z0 := edges[i]
		var z1 := edges[i + 1]
		if z1 - z0 < 0.001:
			continue
		var cuts: Array = []
		for hole in holes:
			var gap: Rect2 = hole
			if (z0 + z1) * 0.5 > gap.position.y and (z0 + z1) * 0.5 < gap.end.y:
				cuts.append([gap.position.x, gap.end.x])
		cuts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var x := area.position.x
		for cut in cuts:
			if float(cut[0]) - x > 0.001:
				tiles.append(_span(x, z0, cut[0], z1))
			x = maxf(x, cut[1])
		if area.end.x - x > 0.001:
			tiles.append(_span(x, z0, area.end.x, z1))
	return tiles

## Box over a plan rectangle between two heights, with a collider. It never blocks paths
## by itself: the walkable rooms of the basement are laid out in _build_navigation.
func _block(material: String, plan: Rect2, y0: float, y1: float, color: Color, collide: bool = true) -> void:
	var centre := Vector3(plan.get_center().x, (y0 + y1) * 0.5, plan.get_center().y)
	var size := Vector3(plan.size.x, y1 - y0, plan.size.y)
	_part(material, centre, size, color)
	if collide:
		_solid(centre, size, false)

func _build_ground() -> void:
	_chunk("Ground", false)
	# One slab with two holes: the stairwell of the cellar under the interior staircase,
	# and the bunker over the stairs of the service tunnel.
	var holes := [_span(-2.45, -8.9, 2.75, -6.9), BUNKER]
	for tile in _tiles(Rect2(-190, -186, 380, 380), holes):
		_block("ground", tile, -0.5, 0.0, Color("23291c"), false)
	# Its colliders are tiles of about 15 m wherever somebody can walk. On one huge box
	# the physics engine loses precision: a body that is set down on it (a respawn, a
	# test) sinks in by up to 20 cm for a frame. The seams lie under the long walls of
	# the house and clear of the middle of the hall.
	var seams_x := [-67.5, -52.5, -37.5, -22.5, -7.5, 7.5, 22.5, 37.5, 52.5, 67.5]
	var seams_z := [-69.0, -54.0, -39.0, -24.0, -HZ, HZ, 24.0, 39.0, 54.0, 69.0]
	var tiles := _tiles(Rect2(-190, -186, 380, 380), [_span(seams_x[0], seams_z[0], seams_x[-1], seams_z[-1])])
	for column in range(seams_x.size() - 1):
		for row in range(seams_z.size() - 1):
			tiles.append_array(_tiles(_span(seams_x[column], seams_z[row], seams_x[column + 1], seams_z[row + 1]), holes))
	for tile in tiles:
		_solid(Vector3(tile.get_center().x, -0.25, tile.get_center().y), Vector3(tile.size.x, 0.5, tile.size.y), false)
	# Invisible limits keep everything on the navigation grid.
	for side in [-1.0, 1.0]:
		_solid(Vector3(side * 58.3, 3, 4), Vector3(0.4, 6, 117), false)
		_solid(Vector3(0, 3, 4 + side * 58.3), Vector3(117, 6, 0.4), false)
	# The road from the gate, a trampled loop around the house and tracks to every building.
	_dirt_path([Vector2(0, 52), Vector2(0.4, 40), Vector2(-0.3, 30), Vector2(0, 20), Vector2(0, 12.4)], 3.6)
	_dirt_path([Vector2(0, 14.2), Vector2(-8, 14.2), Vector2(-16.5, 11), Vector2(-17.5, 0), Vector2(-16.5, -5), Vector2(-15, -12.5), Vector2(-4, -13.5), Vector2(8, -13.5), Vector2(16.8, -12), Vector2(18, -1.5), Vector2(16.8, 10.5), Vector2(8, 14.2), Vector2(0, 14.2)], 2.3)
	_dirt_path([Vector2(-8, 14.2), Vector2(-18, 19.5), Vector2(-24.6, 23.5)], 1.9)
	_dirt_path([Vector2(8, 14.2), Vector2(19, 18.5), Vector2(27.5, 20.8)], 1.9)
	_dirt_path([Vector2(-15, -12.5), Vector2(-22, -15.5), Vector2(-31, -17.2)], 2.6)
	_dirt_path([Vector2(16.8, -12), Vector2(21.8, -20)], 2.2)
	_dirt_path([Vector2(18, -1.5), Vector2(24.5, -7.5), Vector2(29, -10.6)], 2.6)
	_dirt_path([Vector2(29, -29.4), Vector2(28, -35), Vector2(27, -42)], 2.6)
	_dirt_path([Vector2(-31.5, 18.6), Vector2(-25, 6), Vector2(-17.5, 0)], 1.7)
	_dirt_path([Vector2(-3.5, -10), Vector2(-3.8, -13.5)], 2.2)
	_dirt_path([Vector2(-13.6, -4.75), Vector2(-16.5, -5)], 2.6)
	_dirt_path([Vector2(14.2, -10.2), Vector2(16.8, -12)], 2.0)
	_dirt_path([Vector2(13.6, -1.5), Vector2(18, -1.5)], 2.2)
	_dirt_path([Vector2(-31, -17.2), Vector2(-29, -30), Vector2(-28, -42)], 2.2)
	for rect in [Rect2(-13.3, -9.3, 26.6, 18.6), Rect2(-7.2, 9.0, 14.4, 3.0), Rect2(13.0, -9.2, 3.2, 11.0), BARN.grow(0.2), GARAGE.grow(0.2), GUEST.grow(0.2), SHED.grow(0.2), Rect2(-36, -19, 10, 2.2), BUNKER.grow(0.25)]:
		_mask_rect(rect, 2)

# ---------------------------------------------------------------- walls

func _wall_board(from: Vector2, direction: Vector2, along_x: bool, s0: float, s1: float, y0: float, y1: float, thickness: float, color: Color, material: String) -> void:
	if not bays_here.is_empty() and (y0 + y1) * 0.5 < bay_cut:
		var had := bays_here
		for part in _cut_bays(s0, s1):
			var kept := batch
			if part[2] != null:
				batch = part[2].batch
			bays_here = []
			_wall_board(from, direction, along_x, part[0], part[1], y0, y1, thickness, color, material)
			bays_here = had
			batch = kept
		return
	var mid := from + direction * ((s0 + s1) * 0.5)
	var size := Vector3(s1 - s0 - 0.004, y1 - y0 - 0.006, thickness)
	if not along_x:
		size = Vector3(thickness, y1 - y0 - 0.006, s1 - s0 - 0.004)
	batch.box(mats[material], Vector3(mid.x, (y0 + y1) * 0.5, mid.y), size, color)

func _wall_block(from: Vector2, direction: Vector2, along_x: bool, s0: float, s1: float, y0: float, y1: float, thickness: float, collide: bool) -> void:
	if not bays_here.is_empty() and y0 < bay_cut - 0.01:
		var had := bays_here
		for part in _cut_bays(s0, s1):
			bays_here = []
			if part[2] == null:
				_wall_block(from, direction, along_x, part[0], part[1], y0, y1, thickness, collide)
			else:
				_into_bay(part[2], _wall_block.bind(from, direction, along_x, part[0], part[1], y0, minf(y1, bay_cut), thickness, collide))
				if y1 > bay_cut + 0.01:
					_wall_block(from, direction, along_x, part[0], part[1], bay_cut, y1, thickness, collide)
			bays_here = had
		return
	var mid := from + direction * ((s0 + s1) * 0.5)
	var centre := Vector3(mid.x, (y0 + y1) * 0.5, mid.y)
	var size := Vector3(s1 - s0, y1 - y0, thickness) if along_x else Vector3(thickness, y1 - y0, s1 - s0)
	# A dark core behind the boards closes the gaps between them.
	var core := size
	if along_x:
		core.z = maxf(0.02, thickness - 0.09)
	else:
		core.x = maxf(0.02, thickness - 0.09)
	batch.box(mats["plain"], centre, core, Color("0b0a09"))
	if collide:
		_solid(centre, size)

## Cores and colliders of a wall: the columns between the openings, the sills and lintels.
## A window (an opening that starts above the floor) is closed for bodies only.
func _wall_blocks(from: Vector2, direction: Vector2, along_x: bool, length: float, y0: float, y1: float, thickness: float, sorted: Array, collide: bool) -> void:
	var column := 0.0
	for index in range(sorted.size() + 1):
		var next_start: float = length if index == sorted.size() else float(sorted[index][0])
		if next_start - column > 0.01:
			_wall_block(from, direction, along_x, column, next_start, y0, y1, thickness, collide)
		if index < sorted.size():
			var opening: Array = sorted[index]
			if opening[2] - y0 > 0.05:
				_wall_block(from, direction, along_x, opening[0], opening[1], y0, opening[2], thickness, collide)
			if y1 - opening[3] > 0.05:
				_wall_block(from, direction, along_x, opening[0], opening[1], opening[3], y1, thickness, collide)
			if collide and opening[2] - y0 > 0.3:
				var mid := from + direction * ((float(opening[0]) + float(opening[1])) * 0.5)
				var span: float = float(opening[1]) - float(opening[0])
				var rise: float = float(opening[3]) - float(opening[2])
				var pane := _rail_solid.bind(Vector3(mid.x, (float(opening[2]) + float(opening[3])) * 0.5, mid.y), Vector3(span, rise, 0.1) if along_x else Vector3(0.1, rise, span), false)
				var bay: Variant = _bay_at((float(opening[0]) + float(opening[1])) * 0.5)
				if bay != null:
					_into_bay(bay, pane)
				else:
					pane.call()
			column = opening[1]

# --- the stretches of the farmhouse's walls that the combine harvester can ram in

## [start, end] along each outer wall of the ground floor (measured like its openings), where
## neither furniture inside nor the porch outside is in the way. Each is built as a mesh of
## its own with colliders of its own, cut out of the very same boards; FarmWreckage breaks it.
var west_middle: Dictionary = {}
var west_roof: Array = []
var west_gable: Array = []
var upper_bays: Array = []
var bay_cut := 2.52
const HOUSE_BAYS := {"loft_w": [[1.65, 4.78], [13.88, 16.9], [4.78, 13.88]], "loft_e": [[14.98, 17.89]], "south": [[1.6, 4.7], [22.4, 25.2]], "west": [[8.7, 11.95], [14.0, 17.1]], "east": [[15.1, 17.7]]}
const BAY_TOP := 2.52
## {from, along, s0, s1, batch, shapes, rects, nodes, wreck, centre, out, half, area}
var wall_bays: Array = []
var bays_here: Array = []

func _use_bays(side: String, from: Vector2, to: Vector2) -> void:
	var loft := side.begins_with("loft_")
	bay_cut = UPPER_TOP if loft else BAY_TOP
	var storage := upper_bays if loft else wall_bays
	bays_here = storage.filter(func(bay: Dictionary) -> bool: return bay.side == side)
	if side == "" or not bays_here.is_empty() or not HOUSE_BAYS.has(side):
		return
	var along := (to - from).normalized()
	for pair in HOUSE_BAYS[side]:
		var middle := from + along * ((float(pair[0]) + float(pair[1])) * 0.5)
		var out := Vector2(signf(from.x), 0) if absf(along.x) < 0.5 else Vector2(0, signf(from.y))
		var wide := (float(pair[1]) - float(pair[0])) * 0.5
		var bay := {"side": side, "from": from, "along": along, "s0": float(pair[0]), "s1": float(pair[1]), "batch": MeshBatch.new(), "shapes": [], "rects": [], "nodes": [], "wreck": [],
			"centre": Vector3(middle.x, 0, middle.y), "out": Vector3(out.x, 0, out.y), "half": Vector2(wide, 0.15) if absf(along.x) > 0.5 else Vector2(0.15, wide),
			"area": "wing" if WING_AREA.has_point(middle - out) else ""}
		if loft:
			bay.centre.y = STOREY
		storage.append(bay)
		bays_here.append(bay)

## Cuts a stretch of the wall at the edges of its bays: [[start, end, bay or null]].
func _cut_bays(s0: float, s1: float) -> Array:
	var edges: Array = [s0, s1]
	for bay in bays_here:
		for edge in [bay.s0, bay.s1]:
			if edge > s0 + 0.001 and edge < s1 - 0.001 and not edges.has(edge):
				edges.append(edge)
	edges.sort()
	var cut: Array = []
	for i in range(edges.size() - 1):
		cut.append([edges[i], edges[i + 1], _bay_at((float(edges[i]) + float(edges[i + 1])) * 0.5)])
	return cut

func _bay_at(s: float) -> Variant:
	for bay in bays_here:
		if s > bay.s0 and s < bay.s1:
			return bay
	return null

## Runs a builder whose colliders and obstacles belong to a bay.
func _into_bay(bay: Dictionary, builder: Callable) -> void:
	var level := 1 if bay.centre.y > 1.0 else 0
	var had_batch := batch
	var counts := [body.get_child_count(), rails.get_child_count(), obstacles[level].size()]
	batch = bay.batch
	snag_firm += 1
	builder.call()
	snag_firm -= 1
	batch = had_batch
	for i in range(int(counts[0]), body.get_child_count()):
		(bay.shapes as Array).append(body.get_child(i))
	for i in range(int(counts[1]), rails.get_child_count()):
		(bay.shapes as Array).append(rails.get_child(i))
	for i in range(int(counts[2]), obstacles[level].size()):
		(bay.rects as Array).append(obstacles[level][i])

## What a bay looks like once it is broken in: jagged ends, boards hanging from the lintel,
## planks and stones on both sides. (Dice of its own: the map stays as it was.)
func _finish_bays() -> void:
	var roll := RandomNumberGenerator.new()
	roll.seed = 4711
	var bays := wall_bays + upper_bays
	for k in range(bays.size()):
		var bay: Dictionary = bays[k]
		var loft := k >= wall_bays.size()
		bay.nodes = (bay.batch as MeshBatch).commit(self, "Bay%d_" % k)
		var ruin := MeshBatch.new()
		var along := Vector3((bay.along as Vector2).x, 0, (bay.along as Vector2).y)
		var out: Vector3 = bay.out
		var wide := (float(bay.s1) - float(bay.s0)) * 0.5
		var frame := Basis(along, Vector3.UP, along.cross(Vector3.UP))
		var wood := func() -> Color: return Color("4c4337").lightened(roll.randf_range(-0.0, 0.1)).darkened(roll.randf_range(0.0, 0.12))
		for side in [-1.0, 1.0]:
			for i in range(14 if loft else 12):
				var reach := roll.randf_range(0.06, 0.5)
				ruin.box(mats["siding"], bay.centre + along * side * (wide - reach * 0.5) + Vector3.UP * (0.12 + i * 0.21), Vector3(reach, 0.19, 0.27), wood.call(), frame * Basis(Vector3.BACK, roll.randf_range(-0.14, 0.14)))
		var s := -wide + 0.1
		while s < wide - 0.1:
			var drop := roll.randf_range(0.06, 0.42)
			ruin.box(mats["siding"], bay.centre + along * s + Vector3.UP * ((UPPER_TOP - STOREY if loft else BAY_TOP) - drop * 0.5 + 0.02), Vector3(0.2, drop, 0.26), wood.call(), frame * Basis(Vector3.BACK, roll.randf_range(-0.12, 0.12)))
			s += 0.23
		for i in range(22):
			var off := roll.randf_range(-2.6, -0.2) if i < 14 else roll.randf_range(0.3, 2.4)
			ruin.box(mats["siding"], bay.centre + out * off + along * roll.randf_range(-wide, wide) + Vector3.UP * (0.04 + i * 0.008 - (STOREY if loft and off > 0 else 0.0)), Vector3(roll.randf_range(0.5, 1.6), 0.035, 0.19), wood.call(), Basis(Vector3.UP, roll.randf() * TAU) * Basis(Vector3.BACK, roll.randf_range(-0.06, 0.06)))
		for i in range(12):
			var big := roll.randf_range(0.08, 0.24)
			ruin.box(mats["stone"], bay.centre + out * roll.randf_range(-1.2, -0.1 if loft else 1.0) + along * roll.randf_range(-wide, wide) + Vector3.UP * big * 0.35, Vector3(big, big * 0.8, big * 1.2), Color("575550"), Basis.from_euler(Vector3(roll.randf(), roll.randf() * TAU, roll.randf())))
		bay.wreck = ruin.commit(self, "BayWreck%d_" % k)
		for node in bay.wreck:
			(node as Node3D).hide()

## Axis-aligned wall of horizontal boards. Openings are [start, end, bottom, top], measured
## along the wall from `from`; bottom and top are heights. Doors stay walkable.
func _wall(from: Vector2, to: Vector2, y0: float, y1: float, thickness: float, openings: Array, tint: Color, collide: bool = true) -> void:
	var length := from.distance_to(to)
	var direction := (to - from) / length
	var along_x := absf(direction.x) > 0.5
	var sorted := openings.duplicate()
	sorted.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# Board rows; the edges of every opening become row edges, so the holes are cut cleanly.
	var levels: Array[float] = [y0]
	var y := y0
	while y < y1 - 0.01:
		y = minf(y + 0.21, y1)
		levels.append(y)
	for opening in sorted:
		for edge in [float(opening[2]), float(opening[3])]:
			if edge > y0 + 0.02 and edge < y1 - 0.02:
				levels.append(edge)
	levels.sort()
	for row in range(levels.size() - 1):
		var bottom := levels[row]
		var top := levels[row + 1]
		if top - bottom < 0.02:
			continue
		var mid := (bottom + top) * 0.5
		var cursor := 0.0
		for index in range(sorted.size() + 1):
			var gap_start := length
			var gap_end := length
			if index < sorted.size():
				var opening: Array = sorted[index]
				if mid <= opening[2] or mid >= opening[3]:
					continue
				gap_start = opening[0]
				gap_end = opening[1]
			var s := cursor
			while gap_start - s > 0.02:
				var e := minf(gap_start, s + random.randf_range(2.2, 4.6))
				if gap_start - e < 0.6:
					e = gap_start
				_wall_board(from, direction, along_x, s, e, bottom, top, thickness + random.randf_range(-0.014, 0.014), _vary(tint, 0.055), "siding")
				s = e
			cursor = gap_end
	_wall_blocks(from, direction, along_x, length, y0, y1, thickness, sorted, collide)

## Wall of upright planks (barn, sheds) or of ribbed sheet metal. `top_at` gives the
## height of the planks at a distance along the wall, for gables and sloping roofs.
func _plank_wall(from: Vector2, to: Vector2, y0: float, y1: float, thickness: float, openings: Array, tint: Color, material: String = "plank_v", top_at: Callable = Callable(), board: float = 0.3, collide: bool = true) -> void:
	var length := from.distance_to(to)
	var direction := (to - from) / length
	var along_x := absf(direction.x) > 0.5
	var sorted := openings.duplicate()
	sorted.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var edges: Array[float] = [0.0, length]
	for opening in sorted:
		edges.append(float(opening[0]))
		edges.append(float(opening[1]))
	edges.sort()
	for index in range(edges.size() - 1):
		var a := edges[index]
		var b := edges[index + 1]
		if b - a < 0.02:
			continue
		var count := maxi(1, roundi((b - a) / board))
		var cuts: Array[float] = [a]
		for k in range(1, count):
			cuts.append(a + (b - a) * (k + random.randf_range(-0.2, 0.2)) / count)
		cuts.append(b)
		for k in range(count):
			var s0 := cuts[k]
			var s1 := cuts[k + 1]
			var mid_s := (s0 + s1) * 0.5
			var top := y1
			if top_at.is_valid():
				top = float(top_at.call(mid_s))
			var spans := [[y0, top]]
			for opening in sorted:
				if mid_s > opening[0] and mid_s < opening[1]:
					var cut := []
					for span in spans:
						if opening[2] > span[0] + 0.02:
							cut.append([span[0], minf(span[1], opening[2])])
						if opening[3] < span[1] - 0.02:
							cut.append([maxf(span[0], opening[3]), span[1]])
					spans = cut
			for span in spans:
				if span[1] - span[0] < 0.03:
					continue
				var mid := from + direction * mid_s
				var depth := thickness + random.randf_range(-0.012, 0.012)
				var size := Vector3(s1 - s0 - 0.008, float(span[1]) - float(span[0]), depth) if along_x else Vector3(depth, float(span[1]) - float(span[0]), s1 - s0 - 0.008)
				batch.box(mats[material], Vector3(mid.x, (float(span[0]) + float(span[1])) * 0.5, mid.y), size, _vary(tint, 0.045))
	_wall_blocks(from, direction, along_x, length, y0, y1, thickness, sorted, collide)

func _trim(from: Vector2, to: Vector2, opening: Array, thickness: float, color: Color) -> void:
	var direction := (to - from).normalized()
	var along_x := absf(direction.x) > 0.5
	var depth := thickness + 0.07
	for s in [float(opening[0]) - 0.03, float(opening[1]) + 0.03]:
		_wall_board(from, direction, along_x, s - 0.055, s + 0.055, opening[2], float(opening[3]) + 0.1, depth, _vary(color, 0.03), "plank_v")
	_wall_board(from, direction, along_x, float(opening[0]) - 0.12, float(opening[1]) + 0.12, opening[3], float(opening[3]) + 0.11, depth, _vary(color, 0.03), "siding")
	if opening[2] > 0.3 and fmod(float(opening[2]), STOREY) > 0.3:
		_wall_board(from, direction, along_x, float(opening[0]) - 0.14, float(opening[1]) + 0.14, float(opening[2]) - 0.07, opening[2], depth + 0.1, _vary(color, 0.03), "siding")

## Loose planks nailed across a window; they leave a firing slit and do not block shots.
## The windows of the farmhouse, for whoever climbs in through them (Mutant, the Stitchborn):
## at: the middle of the sill, out: the way out of the house, foot and inside: where one
## stands before and behind it, level, boards: how many are nailed across.
var windows: Array = []

func _note_window(from: Vector2, to: Vector2, opening: Array, side: float, count: int) -> void:
	var along := (to - from).normalized()
	var mid := from + along * ((float(opening[0]) + float(opening[1])) * 0.5)
	var out := Vector3(0, 0, -side) if absf(along.x) > 0.5 else Vector3(-side, 0, 0)
	var upper := float(opening[2]) > STOREY
	var sill := Vector3(mid.x, float(opening[2]), mid.y)
	windows.append({"at": sill, "out": out, "foot": Vector3(mid.x, 0, mid.y) + out * 1.0, "inside": Vector3(mid.x, STOREY if upper else 0.0, mid.y) - out * 1.0, "level": 1 if upper else 0, "boards": count})

func _window_boards(from: Vector2, to: Vector2, opening: Array, side: float, count: int, offset: float = 0.19) -> void:
	if offset == 0.19:
		# (The guest house nails them nearer: its windows are not climbed.)
		_note_window(from, to, opening, side, count)
	var direction := (to - from).normalized()
	var along_x := absf(direction.x) > 0.5
	var mid := from + direction * ((float(opening[0]) + float(opening[1])) * 0.5)
	var width: float = float(opening[1]) - float(opening[0]) + 0.5
	var heights := [float(opening[3]) - 0.17, float(opening[2]) + 0.13, float(opening[3]) - 0.42]
	var had_batch := batch
	var bay: Variant = _bay_at((float(opening[0]) + float(opening[1])) * 0.5)
	if bay != null:
		batch = bay.batch
	for i in range(count):
		var tilt := random.randf_range(-7.0, 7.0)
		var color := _vary(Color("57493a"), 0.05)
		if along_x:
			_part("siding", Vector3(mid.x, heights[i], mid.y + side * offset), Vector3(width, 0.15, 0.03), color, Vector3(0, 0, tilt))
		else:
			_part("siding", Vector3(mid.x + side * offset, heights[i], mid.y), Vector3(0.03, 0.15, width), color, Vector3(tilt, 0, 0))
	batch = had_batch

## Triangular gable of siding rows above a wall; `from`/`to` are its base corners.
func _gable(from: Vector2, to: Vector2, base: float, apex: float, thickness: float, tint: Color) -> void:
	var length := from.distance_to(to)
	var direction := (to - from) / length
	var along_x := absf(direction.x) > 0.5
	var y := base
	while y < apex - 0.05:
		var top := minf(y + 0.21, apex)
		var half := length * 0.5 * (1.0 - ((y + top) * 0.5 - base) / (apex - base))
		_wall_board(from, direction, along_x, length * 0.5 - half, length * 0.5 + half, y, top, thickness, _vary(tint, 0.05), "siding")
		y = top

## Floorboards running east-west in random lengths; `holes` are left open. `sawn` is cut
## out of the finished floor afterwards, which leaves every other board where it was.
func _floorboards(area: Rect2, y: float, holes: Array, tint: Color, sawn: Rect2 = Rect2()) -> void:
	var rows := maxi(1, roundi(area.size.y / 0.24))
	var depth := area.size.y / rows
	for row in range(rows):
		var z := area.position.y + (row + 0.5) * depth
		var spans := [[area.position.x, area.end.x]]
		for hole in holes:
			var gap: Rect2 = hole
			if z > gap.position.y and z < gap.end.y:
				var cut := []
				for span in spans:
					if gap.position.x > span[0] + 0.05:
						cut.append([span[0], minf(span[1], gap.position.x)])
					if gap.end.x < span[1] - 0.05:
						cut.append([maxf(span[0], gap.end.x), span[1]])
				spans = cut
		for span in spans:
			var x: float = span[0]
			var end: float = span[1]
			while x < end - 0.05:
				var length := minf(random.randf_range(2.4, 5.2), end - x)
				if end - (x + length) < 0.9:
					length = end - x
				var color := _vary(tint, 0.045)
				var pieces := [[x, x + length]]
				if sawn.size.x > 0.0 and z > sawn.position.y and z < sawn.end.y:
					pieces = []
					if sawn.position.x > x + 0.01:
						pieces.append([x, minf(x + length, sawn.position.x)])
					if sawn.end.x < x + length - 0.01:
						pieces.append([maxf(x, sawn.end.x), x + length])
				for piece in pieces:
					var a: float = piece[0]
					var b: float = piece[1]
					_part("floor", Vector3((a + b) * 0.5, y, z), Vector3(b - a - 0.006, 0.03, depth - 0.006), color)
				x += length

## Sloping roof plane from its lower edge (`eave_a`..`eave_b`) up to `top_a`, which lies
## above `eave_a`; covered with overlapping rows.
func _roof_plane(eave_a: Vector3, eave_b: Vector3, top_a: Vector3, rows: int, deck: Color, cover: Color, material: String = "roof", split_west := false) -> void:
	var along := (eave_b - eave_a).normalized()
	var up_slope := top_a - eave_a
	var slope_length := up_slope.length()
	up_slope /= slope_length
	var normal := along.cross(up_slope)
	if normal.y < 0.0:
		along = -along
		normal = -normal
	var tilt := Basis(along, normal, -up_slope)
	var width := eave_a.distance_to(eave_b)
	var eave_mid := (eave_a + eave_b) * 0.5
	var deck_mid := eave_mid + up_slope * (slope_length * 0.5) - normal * 0.07
	if split_west:
		var cut := width*0.5-8.45
		batch.box(mats[material],deck_mid+Vector3.RIGHT*cut*0.5,Vector3(width-cut,0.12,slope_length),deck,tilt)
		_chunk("WestRoof")
		batch.box(mats[material],deck_mid+Vector3.LEFT*(width-cut)*0.5,Vector3(cut,0.12,slope_length),deck,tilt)
		_chunk("Roof")
	else:
		batch.box(mats[material],deck_mid,Vector3(width,0.12,slope_length),deck,tilt)
	# Every course is laid in lengths of its own: shingles faded by the sun or replaced
	# darker, a few that slipped, a few missing so the deck shows, moss on the old ones.
	var tones: Array[Color] = []
	for row in range(rows):
		tones.append(_vary(cover, 0.02))
	_own_dice(int(eave_a.x * 73.0 + eave_a.z * 131.0 + eave_a.y * 17.0) + rows)
	var sheet := material == "metal"
	var course := slope_length / rows
	for row in range(rows):
		var at := (row + 0.5) * course
		var start := -width * 0.5 - 0.05
		while start < width * 0.5 + 0.04:
			var length := minf(random.randf_range(0.8, 1.0) if sheet else random.randf_range(0.6, 2.4), width * 0.5 + 0.05 - start)
			if width * 0.5 + 0.05 - (start + length) < 0.3:
				length = width * 0.5 + 0.05 - start
			var centre := eave_mid + along * (start + length * 0.5) + up_slope * at + normal * 0.03
			var roll := random.randf()
			var tone: Color = tones[row]
			var shade := random.randf_range(-0.1, 0.12)
			tone = tone.lightened(shade) if shade > 0.0 else tone.darkened(-shade)
			var lift := -0.045
			if roll < 0.035 and row > 0 and row < rows - 1:
				start += length
				continue
			elif roll < 0.1:
				# Replaced: newer and darker, or with a cast of rust on a sheet.
				tone = tone.darkened(0.25) if not sheet else tone.lerp(Color("4a2c1e"), 0.45)
			elif roll < 0.16:
				lift -= random.randf_range(0.03, 0.08)
				centre -= up_slope * random.randf_range(0.02, 0.06)
			elif roll < 0.3:
				tone = tone.lerp(Color("6b6a62"), 0.25)
			var spin := Basis(Vector3(0, 1, 0), random.randf_range(-0.012, 0.012))
			if split_west:
				_chunk("WestRoof" if centre.x < -8.45 else "Roof")
			batch.box(mats[material], centre, Vector3(length - 0.012, 0.06, course + 0.09), tone, tilt * spin * Basis(Vector3.RIGHT, lift))
			# Moss in the shade of the courses, mostly low on the slope.
			if not sheet and random.randf() < 0.12 * (1.0 - float(row) / rows) + 0.02:
				var spot := centre + along * random.randf_range(-length * 0.4, length * 0.4) - up_slope * course * 0.3 + normal * 0.05
				batch.ellipsoid(mats["cloth"], spot, Vector3(random.randf_range(0.12, 0.4), 0.025, random.randf_range(0.08, 0.22)), _vary(Color("2c3320"), 0.03), tilt, 7, 3)
			start += length
	if split_west:
		_chunk("Roof")
	_shared_dice()

# ---------------------------------------------------------------- stairs and railings

## Frame of a flight: x across (to the right when walking up), y the surface normal,
## z up the slope.
func _slope_basis(foot: Vector3, head: Vector3) -> Basis:
	var along := (head - foot).normalized()
	var side := Vector3(along.x, 0, along.z).normalized().cross(Vector3.UP)
	return Basis(-side, side.cross(along), along)

## Straight flight of wooden steps over a smooth ramp collider. `foot` is where the ramp
## leaves the lower floor and `head` where it meets the upper one; the line between them
## runs through the edges of the steps.
func _flight(foot: Vector3, head: Vector3, width: float, steps: int, wood: Color, dark: Color) -> void:
	var run := Vector3(head.x - foot.x, 0, head.z - foot.z)
	var forward := run.normalized()
	var side := forward.cross(Vector3.UP)
	var tread := run.length() / steps
	var riser := (head.y - foot.y) / steps
	var turn := Basis(side, Vector3.UP, -forward)
	for k in range(1, steps + 1):
		var top := foot.y + k * riser
		var front := foot + forward * (k * tread)
		batch.box(mats["siding"], Vector3(front.x, top - riser * 0.5 - 0.02, front.z), Vector3(width, riser, 0.03), _vary(dark, 0.02), turn)
		if k < steps:
			var centre := foot + forward * ((k + 0.5) * tread - 0.015)
			batch.box(mats["floor"], Vector3(centre.x, top - 0.02, centre.z), Vector3(width, 0.04, tread + 0.03), _vary(wood, 0.035), turn)
	var slope := _slope_basis(foot, head)
	var normal := slope.y
	var length := foot.distance_to(head)
	for edge in [-1.0, 1.0]:
		var offset: Vector3 = side * (edge * (width * 0.5 - 0.03))
		batch.box(mats["siding"], (foot + head) * 0.5 + offset - normal * 0.19, Vector3(0.06, 0.36, length + 0.3), _vary(dark, 0.02), slope)
	_add_shape(body, (foot + head) * 0.5 - normal * 0.15, Vector3(width, 0.3, length), slope)

## Handrail along a flight, `offset` metres to the side of its centre line.
func _stair_rail(foot: Vector3, head: Vector3, offset: float, steps: int, tint: Color) -> void:
	var slope := _slope_basis(foot, head)
	var side := -slope.x
	var length := foot.distance_to(head)
	var shift := side * offset
	var mid := (foot + head) * 0.5 + shift
	batch.box(mats["furniture_wood"], mid + Vector3.UP * 1.06, Vector3(0.07, 0.08, length + 0.25), _vary(tint, 0.03), slope)
	batch.box(mats["furniture_wood"], mid + Vector3.UP * 0.5, Vector3(0.05, 0.06, length), _vary(tint, 0.03), slope)
	for k in range(steps + 1):
		var at := foot.lerp(head, float(k) / steps) + shift
		var post := k == 0 or k == steps
		if post:
			_part("furniture_wood", at + Vector3(0, 0.6, 0), Vector3(0.11, 1.2, 0.11), _vary(tint, 0.03))
		elif k % 2 == 0:
			_part("furniture_wood", at + Vector3(0, 0.53, 0), Vector3(0.045, 1.06, 0.045), _vary(tint, 0.04))
	# Upright collider pieces that step up with the flight: nothing overhangs, so a body
	# cannot wedge itself under the rail at the foot of the stairs.
	var forward := Vector3(slope.z.x, 0, slope.z.z).normalized()
	var pieces := maxi(1, roundi(Vector2(head.x - foot.x, head.z - foot.z).length() / 0.6))
	for i in range(pieces):
		var low := foot.lerp(head, float(i) / pieces) + shift
		var high := foot.lerp(head, float(i + 1) / pieces) + shift
		var bottom := low.y - 0.25
		var top := high.y + 1.1
		snag_firm += 1
		_add_shape(rails, Vector3((low.x + high.x) * 0.5, (bottom + top) * 0.5, (low.z + high.z) * 0.5), Vector3(0.08, top - bottom, Vector2(high.x - low.x, high.z - low.z).length()), Basis(-side, Vector3.UP, forward))
		snag_firm -= 1
	# Paths keep a little more distance from the newel post at the foot.
	_register(foot + shift + Vector3(0, 0.6, 0), Vector3(0.3, 1.2, 0.3))

## Level wooden railing between two points at floor height; stops bodies, not bullets.
func _railing(from: Vector3, to: Vector3, tint: Color, height: float = 1.1) -> void:
	var span := to - from
	var length := span.length()
	var yaw := atan2(-span.z, span.x)
	var turn := Basis(Vector3.UP, yaw)
	var mid := (from + to) * 0.5
	batch.box(mats["furniture_wood"], mid + Vector3(0, height - 0.04, 0), Vector3(length + 0.1, 0.08, 0.11), _vary(tint, 0.03), turn)
	batch.box(mats["furniture_wood"], mid + Vector3(0, 0.16, 0), Vector3(length, 0.07, 0.07), _vary(tint, 0.03), turn)
	var count := maxi(2, roundi(length / 0.2))
	for i in range(1, count):
		if random.randf() < 0.05:
			continue
		batch.box(mats["furniture_wood"], from.lerp(to, float(i) / count) + Vector3(0, height * 0.5 + 0.04, 0), Vector3(0.045, height - 0.3, 0.045), _vary(tint, 0.04), turn)
	for end in [from, to]:
		var post: Vector3 = end
		batch.box(mats["furniture_wood"], post + Vector3(0, (height + 0.06) * 0.5, 0), Vector3(0.11, height + 0.06, 0.11), _vary(tint, 0.03), turn)
	_rail_solid(mid + Vector3(0, height * 0.5, 0), Vector3(length, height, 0.1), true, yaw)

## Makes a flight usable for path finding. `bottom` and `top` are the navigation cells
## in front of the first and behind the last step, on the line the infected walk along;
## `low` and `high` are the levels those two cells lie on. The flight is closed together
## with `area`, by a barrier at its "foot", at its "head" or at "both" ends. `pit` says
## that the flight lies in the ground, so that nobody walks across it on the ground level.
func _add_stair(foot: Vector3, head: Vector3, footprint: Rect2, bottom: Vector2i, top: Vector2i, low: int, high: int, area: String, gate: String, pit: bool = true) -> void:
	var from := Vector3(bottom.x * CELL, foot.y, bottom.y * CELL)
	var to := Vector3(top.x * CELL, head.y, top.y * CELL)
	var count := roundi(Vector2(to.x - from.x, to.z - from.z).length() / CELL)
	var run := Vector2(head.x - foot.x, head.z - foot.z)
	var samples := PackedVector3Array()
	for i in range(1, count):
		var p := from.lerp(to, float(i) / count)
		var t := clampf(Vector2(p.x - foot.x, p.z - foot.z).dot(run) / run.length_squared(), 0.0, 1.0)
		samples.append(Vector3(p.x, lerpf(foot.y, head.y, t), p.z))
	stairs.append({"foot": foot, "head": head, "rect": footprint, "bottom": bottom, "top": top, "points": samples, "length": count * CELL * 1.15, "low": low, "high": high, "area": area, "gate": gate, "pit": pit})

## Solid flight of concrete steps over a smooth ramp collider; `foot` and `head` as in
## _flight. The mass under the steps reaches well below them.
func _concrete_flight(foot: Vector3, head: Vector3, width: float, steps: int, tint: Color) -> void:
	var run := Vector3(head.x - foot.x, 0, head.z - foot.z)
	var forward := run.normalized()
	var side := forward.cross(Vector3.UP)
	var tread := run.length() / steps
	var riser := (head.y - foot.y) / steps
	var turn := Basis(side, Vector3.UP, -forward)
	for k in range(1, steps):
		var top := foot.y + k * riser
		var centre := foot + forward * ((k + 0.5) * tread)
		var step_tint := _vary(tint, 0.012)
		batch.box(mats["concrete_floor"], Vector3(centre.x, top - 0.515, centre.z), Vector3(width, 1.0, tread), step_tint.darkened(0.08), turn)
		batch.box(mats["concrete_steps"], Vector3(centre.x, top - 0.012, centre.z), Vector3(width, 0.024, tread), step_tint, turn)
		# The worn, darker edge of every step.
		var edge := foot + forward * (k * tread + 0.035)
		batch.box(mats["plain"], Vector3(edge.x, top + 0.002, edge.z), Vector3(width - 0.02, 0.006, 0.07), Color("2c2d2c"), turn)
	var slope := _slope_basis(foot, head)
	_add_shape(body, (foot + head) * 0.5 - slope.y * 0.15, Vector3(width, 0.3, foot.distance_to(head)), slope)

# ---------------------------------------------------------------- furniture

func _table(pos: Vector3, size: Vector3, color: Color, yaw: float = 0.0) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	_placed(frame, "furniture_wood", Vector3(0, size.y - 0.035, 0), Vector3(size.x, 0.07, size.z), color)
	# The apron under the top, and turned legs.
	for side in [-1.0, 1.0]:
		_placed(frame, "furniture_wood", Vector3(side * (size.x * 0.5 - 0.09), size.y - 0.13, 0), Vector3(0.03, 0.12, size.z - 0.22), color.darkened(0.2))
		_placed(frame, "furniture_wood", Vector3(0, size.y - 0.13, side * (size.z * 0.5 - 0.09)), Vector3(size.x - 0.22, 0.12, 0.03), color.darkened(0.2))
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at: Vector2 = corner
		var foot := Vector3(at.x * (size.x * 0.5 - 0.09), 0, at.y * (size.z * 0.5 - 0.09))
		batch.cylinder(mats["furniture_wood"], frame * foot, 0.028, 0.04, size.y - 0.07, color.darkened(0.3), 8, frame.basis)
		batch.ellipsoid(mats["furniture_wood"], frame * (foot + Vector3(0, size.y * 0.45, 0)), Vector3(0.05, 0.035, 0.05), color.darkened(0.25), frame.basis, 8, 4)
	_solid(pos + Vector3(0, size.y * 0.5, 0), size, true, yaw)

## Wooden chair whose seat faces local +z; a fallen one lies on its back.
func _chair(pos: Vector3, yaw: float, color: Color, fallen: bool = false) -> void:
	if use_models:
		if fallen:
			_haven_model("painted_wooden_chair_01", pos + Vector3(0, 0.3, 0), yaw, 1.0, Basis(Vector3.RIGHT, -PI * 0.5))
			_solid(pos + Vector3(0, 0.22, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.45), Vector3(0.5, 0.44, 1.0), true, yaw)
		else:
			_haven_model("painted_wooden_chair_01", pos, yaw)
			_solid(pos + Vector3(0, 0.5, 0), Vector3(0.46, 1.0, 0.46), true, yaw)
		return
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	if fallen:
		frame = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI * 0.5), pos + Vector3(0, 0.22, 0))
	_placed(frame, "furniture_wood", Vector3(0, 0.45, 0.01), Vector3(0.44, 0.045, 0.42), color)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at: Vector2 = corner
		var tall := 0.43 if at.y > 0 else 0.98
		batch.cylinder(mats["furniture_wood"], frame * Vector3(at.x * 0.19, 0, at.y * 0.18), 0.022, 0.018 if at.y > 0 else 0.016, tall, color.darkened(0.25), 7, frame.basis)
	# Stretchers between the legs, spindles and a curved top rail in the back.
	for side in [-1.0, 1.0]:
		_placed(frame, "furniture_wood", Vector3(side * 0.19, 0.16, 0), Vector3(0.025, 0.025, 0.36), color.darkened(0.25))
	_placed(frame, "furniture_wood", Vector3(0, 0.2, 0.18), Vector3(0.36, 0.025, 0.025), color.darkened(0.25))
	for k in range(4):
		batch.cylinder(mats["furniture_wood"], frame * Vector3(-0.105 + k * 0.07, 0.47, -0.18), 0.011, 0.011, 0.38, color, 6, frame.basis)
	_placed(frame, "furniture_wood", Vector3(0, 0.88, -0.19), Vector3(0.44, 0.09, 0.035), color, Vector3(-6, 0, 0))
	_placed(frame, "furniture_wood", Vector3(0, 0.62, -0.18), Vector3(0.38, 0.04, 0.03), color.darkened(0.1))
	if fallen:
		_solid(pos + Vector3(0, 0.22, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.45), Vector3(0.5, 0.44, 1.0), true, yaw)
	else:
		_solid(pos + Vector3(0, 0.5, 0), Vector3(0.46, 1.0, 0.46), true, yaw)

## Bed with its head at local -x: a turned head- and footboard, a mattress, the sheet
## turned down over a quilt, pillows.
func _bed(pos: Vector3, yaw: float, blanket: Color, wide: float = 1.0) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	var skew := random.randf_range(-3, 3)
	var pillow_turn := random.randf_range(-8, 8)
	var wood := Color("3a2e23")
	for side in [-1.0, 1.0]:
		_placed(frame, "furniture_wood", Vector3(0, 0.3, side * (wide * 0.5 - 0.03)), Vector3(1.96, 0.16, 0.05), wood)
	for end in [-1.0, 1.0]:
		var x: float = end * 1.02
		var tall := 1.05 if end < 0 else 0.68
		for side in [-1.0, 1.0]:
			batch.cylinder(mats["furniture_wood"], frame * Vector3(x, 0, side * (wide * 0.5 - 0.03)), 0.04, 0.035, tall, wood.darkened(0.1), 8, frame.basis)
			batch.ellipsoid(mats["furniture_wood"], frame * Vector3(x, tall + 0.03, side * (wide * 0.5 - 0.03)), Vector3(0.05, 0.045, 0.05), wood, frame.basis, 8, 5)
		_placed(frame, "furniture_wood", Vector3(x, tall - 0.08, 0), Vector3(0.05, 0.1, wide - 0.06), wood)
		_placed(frame, "furniture_wood", Vector3(x, 0.38, 0), Vector3(0.04, 0.08, wide - 0.06), wood)
		var slats := maxi(3, int(wide / 0.16))
		for k in range(slats):
			var z := -(wide - 0.2) * 0.5 + (k + 0.5) * (wide - 0.2) / slats
			_placed(frame, "furniture_wood", Vector3(x, (tall + 0.38) * 0.5, z), Vector3(0.025, tall - 0.46, 0.04), wood.lightened(0.04))
	_placed(frame, "cloth", Vector3(0.02, 0.45, 0), Vector3(1.94, 0.2, wide - 0.1), Color("6a6558"))
	# Quilt over the foot end, hanging down at the sides; the sheet folded back over it.
	var quilt_at := Vector3(0.3, 0.565, 0)
	_placed(frame, "cloth", quilt_at, Vector3(1.32, 0.04, wide - 0.04), blanket, Vector3(0, skew, 0))
	for side in [-1.0, 1.0]:
		_placed(frame, "cloth", quilt_at + Vector3(0, -0.13, side * (wide * 0.5 - 0.015)), Vector3(1.3, 0.26, 0.025), blanket.darkened(0.1), Vector3(0, skew, 0))
	_placed(frame, "cloth", quilt_at + Vector3(-0.6, 0.025, 0), Vector3(0.22, 0.03, wide - 0.06), Color("8c8576"), Vector3(0, skew, 0))
	var pillows := 2 if wide > 1.3 else 1
	for i in range(pillows):
		var z := 0.0 if pillows == 1 else (i - 0.5) * wide * 0.48
		batch.ellipsoid(mats["cloth"], frame * Vector3(-0.72, 0.6, z), Vector3(0.2, 0.07, wide * 0.3 / pillows + 0.08), Color("8a8578"), frame.basis * Basis(Vector3.UP, deg_to_rad(pillow_turn)), 10, 6)
	_solid(pos + Vector3(0, 0.3, 0), Vector3(2.08, 0.6, wide), true, yaw)

## Sofa or armchair whose seat faces local +z: a plinth on turned feet, rolled arms,
## loose seat and back cushions, a pillow or two.
func _sofa(pos: Vector3, yaw: float, color: Color, length: float = 2.0) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	var wood := Color("2c2119")
	var dark := color.darkened(0.12)
	_placed(frame, "furniture_wood", Vector3(0, 0.13, 0.02), Vector3(length - 0.04, 0.1, 0.78), wood)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at: Vector2 = corner
		batch.cylinder(mats["furniture_wood"], frame * Vector3(at.x * (length * 0.5 - 0.1), 0, at.y * 0.33), 0.03, 0.04, 0.08, wood, 8, frame.basis)
	_placed(frame, "cloth", Vector3(0, 0.27, 0.03), Vector3(length - 0.06, 0.2, 0.76), dark)
	_placed(frame, "cloth", Vector3(0, 0.62, -0.31), Vector3(length - 0.06, 0.56, 0.2), dark, Vector3(-6, 0, 0))
	var roll_x := frame.basis * Basis(Vector3.BACK, -PI / 2)
	batch.cylinder(mats["cloth"], frame * Vector3(-(length - 0.06) * 0.5, 0.9, -0.34), 0.1, 0.1, length - 0.06, dark, 12, roll_x)
	for side in [-1.0, 1.0]:
		var x: float = side * (length * 0.5 - 0.1)
		_placed(frame, "cloth", Vector3(x, 0.42, 0.03), Vector3(0.18, 0.38, 0.74), color.darkened(0.15))
		batch.cylinder(mats["cloth"], frame * Vector3(x, 0.63, -0.35), 0.11, 0.11, 0.74, color.darkened(0.15), 12, frame.basis * Basis(Vector3.RIGHT, PI / 2))
	var seats := maxi(1, roundi((length - 0.34) / 0.85))
	var span := (length - 0.4) / seats
	for seat in range(seats):
		var x := -(length - 0.4) * 0.5 + (seat + 0.5) * span
		_placed(frame, "cloth", Vector3(x, 0.44, 0.06), Vector3(span - 0.03, 0.13, 0.6), color.lightened(0.04))
		batch.cylinder(mats["cloth"], frame * Vector3(x - (span - 0.03) * 0.5, 0.44, 0.36), 0.065, 0.065, span - 0.03, color.lightened(0.04), 10, roll_x)
		_placed(frame, "cloth", Vector3(x, 0.72, -0.17), Vector3(span - 0.04, 0.42, 0.14), color.lightened(0.02), Vector3(-12, 0, 0))
	# Pillows of another cloth against the arms.
	var hue := absf(sin(pos.x * 12.9 + pos.z * 78.2))
	var pillow := Color("6e5226") if hue < 0.5 else Color("5a2a26")
	for side in ([-1.0, 1.0] if length > 1.4 else [1.0]):
		batch.ellipsoid(mats["cloth"], frame * Vector3(side * (length * 0.5 - 0.36), 0.66, -0.06), Vector3(0.2, 0.18, 0.07), pillow, frame.basis * Basis(Vector3.FORWARD, side * 0.35) * Basis(Vector3.RIGHT, -0.3), 10, 6)
	_solid(pos + Vector3(0, 0.48, 0), Vector3(length, 0.96, 0.86), true, yaw)

## (v0.98) Models from Meshy, the crate stretched to the size asked for. `color` is what the
## old boxes wore; it still rolls the barrel's dice.
func _crate(pos: Vector3, size: Vector3, _color: Color, yaw: float = 0.0, solid: bool = true) -> void:
	_farm_prop("crate", pos, yaw, 60.0, size + Vector3(0.02, 0.025, 0.02))
	if solid:
		_firm_solid(pos + Vector3(0, size.y * 0.5, 0), size, true, yaw)

func _barrel(pos: Vector3, color: Color = Color("4a3a2c")) -> void:
	_vary(color, 0.04)
	_farm_prop("barrel", pos, pos.x * 3.7 + pos.z * 5.3)
	_solid(pos + Vector3(0, 0.46, 0), Vector3(0.6, 0.92, 0.6))

## Open shelving with its back against local -z, filled with tins, jars and boxes.
func _shelf(pos: Vector3, yaw: float, width: float, depth: float, height: float, levels: int, color: Color, filled: float = 0.7, goods_kind: String = "") -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	# (The back stands a little inside the uprights and the boards end in front of it: faces
	# in one plane flicker.)
	_placed(frame, "furniture_wood", Vector3(0, height * 0.5, -depth * 0.5 + 0.021), Vector3(width - 0.01, height, 0.03), color.darkened(0.25))
	for edge in [-1.0, 1.0]:
		var x: float = edge * (width * 0.5 - 0.02)
		_placed(frame, "furniture_wood", Vector3(x, height * 0.5, 0), Vector3(0.04, height, depth), color)
	# (v0.98) With `goods_kind` models stand on the boards; the boxes still roll their dice.
	var real := batch
	var goods := [Color("4d5a45"), Color("6b5a3c"), Color("5a4a44"), Color("3f4a52"), Color("70654b"), Color("4b3f33")]
	for level in range(levels + 1):
		var y := 0.08 + level * (height - 0.12) / levels
		_placed(frame, "furniture_wood", Vector3(0, y, 0.018), Vector3(width - 0.04, 0.035, depth - 0.036), color.lightened(0.05))
		if level == levels:
			continue
		if goods_kind != "":
			_shelf_goods(frame, goods_kind, width, y + 0.018, level, filled)
			batch = MeshBatch.new()
		var slots := maxi(1, int(width / 0.42))
		for slot in range(slots):
			if random.randf() > filled:
				continue
			var item := Vector3(random.randf_range(0.16, 0.32), random.randf_range(0.12, minf(0.34, (height - 0.12) / levels - 0.08)), depth * random.randf_range(0.45, 0.7))
			var tone: Color = goods[random.randi() % goods.size()]
			_placed(frame, "plain", Vector3(-width * 0.5 + 0.26 + slot * (width - 0.52) / maxf(1.0, slots - 1.0) + random.randf_range(-0.03, 0.03), y + 0.02 + item.y * 0.5, random.randf_range(-0.03, 0.04)), item, _vary(tone, 0.05), Vector3(0, random.randf_range(-12, 12), 0))
		batch = real
	_solid(pos + Vector3(0, height * 0.5, 0), Vector3(width, height, depth), true, yaw)

## What stands on the shelves: the models of a kind and how wide each is.
const SHELF_GOODS := {
	"books": [["books", 0.84], ["books", 0.84], ["books2", 0.56]],
	"stores": [["jars", 0.84], ["jars", 0.84], ["jars", 0.84], ["boxes", 1.0]],
	"boxes": [["boxes", 1.0], ["boxes", 1.0], ["jars", 0.84]]
}

## Fills one board of a shelf from left to right. It has dice of its own, seeded by the
## place, so that a shelf looks the same in every run and moves nothing built after it.
func _shelf_goods(frame: Transform3D, kind: String, width: float, y: float, level: int, filled: float) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(Vector3i((frame.origin * 10.0).round())) + level * 977
	var kinds: Array = SHELF_GOODS[kind]
	var x := -width * 0.5 + 0.06
	var pick := dice.randi() % kinds.size()
	if width < 1.9 and kind != "books":
		# Room for one piece alone: not always at the left end.
		x += dice.randf_range(0.0, width - 1.15)
	while true:
		# The widest piece that still fits, beginning with another one each time.
		var piece: Array = []
		for k in range(kinds.size()):
			var offer: Array = kinds[(pick + k) % kinds.size()]
			if x + float(offer[1]) <= width * 0.5 - 0.04:
				piece = offer
				break
		if piece.is_empty():
			return
		pick += 1 + dice.randi() % kinds.size()
		var wide := float(piece[1])
		if dice.randf() > filled:
			x += wide * dice.randf_range(0.3, 0.6)
			continue
		var at := frame * Vector3(x + wide * 0.5, y, dice.randf_range(-0.02, 0.03))
		_farm_prop(str(piece[0]), at, frame.basis.get_euler().y + dice.randf_range(-0.03, 0.03), 15.0)
		x += wide + dice.randf_range(0.01, 0.08)

func _rug(center: Vector3, size: Vector2, color: Color) -> void:
	_part("cloth", center + Vector3(0, 0.022, 0), Vector3(size.x, 0.012, size.y), color.darkened(0.15))
	_part("cloth", center + Vector3(0, 0.026, 0), Vector3(size.x - 0.5, 0.012, size.y - 0.5), color)

func _bale(pos: Vector3, yaw: float = 0.0, solid: bool = true) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	var tint := _vary(Color("5b4d2c"), 0.035)
	if not _bale_model(frame, tint):
		_placed(frame, "straw", Vector3(0, 0.36, 0), Vector3(0.9, 0.72, 1.2), tint)
		for band in [-0.32, 0.32]:
			_placed(frame, "plain", Vector3(0, 0.36, band), Vector3(0.915, 0.735, 0.025), Color("2b2416"))
	if solid:
		_solid(pos + Vector3(0, 0.36, 0), Vector3(0.9, 0.72, 1.2), true, yaw)

## (v0.91) The square bales are a model now (tools/blender_make_vehicles.py: three
## variants, straws standing out all over and fanned at the cut ends, two strings along and
## two across). _bale_model gathers them, _commit_bales draws them as one MultiMesh per
## variant and 30 m tile, on the farm's straw surface, tinted as the boxes were. `frame`
## is the bale's foot. False when the model is missing (then the box stays).
const HAY_BALE := "res://assets/models/hay_bale.glb"
var bale_meshes: Array[Mesh] = []
var bale_tried := false
var bale_places: Dictionary = {}

func _bale_model(frame: Transform3D, tint: Color) -> bool:
	if not bale_tried:
		bale_tried = true
		if not "--no-bale-model" in OS.get_cmdline_user_args() and ResourceLoader.exists(HAY_BALE):
			var scene := (load(HAY_BALE) as PackedScene).instantiate()
			var found := scene.find_children("*", "MeshInstance3D", true, false)
			found.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
			for node in found:
				var mesh := (node as MeshInstance3D).mesh.duplicate() as Mesh
				for s in range(mesh.get_surface_count()):
					var look := mesh.surface_get_material(s)
					var name := look.resource_name if look != null else ""
					if name == "Straw" or name == "Strands":
						mesh.surface_set_material(s, mats["straw"])
					elif look is BaseMaterial3D:
						# The twine: a little faded and dirty, as out in the rain.
						var twine := look.duplicate() as BaseMaterial3D
						twine.albedo_color = twine.albedo_color.darkened(0.25)
						twine.roughness = 0.85
						mesh.surface_set_material(s, twine)
				bale_meshes.append(mesh)
			scene.free()
	if bale_meshes.is_empty():
		return false
	var at := frame.origin
	var variant := posmod(int(floor(at.x * 7.3 + at.z * 3.1 + at.y * 5.0)), bale_meshes.size())
	var key := "%d|%d_%d" % [variant, int(floor((at.x + 60.0) / 30.0)), int(floor((at.z + 60.0) / 30.0))]
	if not bale_places.has(key):
		bale_places[key] = []
	(bale_places[key] as Array).append([frame, tint])
	return true

func _commit_bales() -> void:
	for key in bale_places:
		var list: Array = bale_places[key]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = bale_meshes[int(str(key).get_slice("|", 0))]
		many.instance_count = list.size()
		for i in range(list.size()):
			many.set_instance_transform(i, list[i][0])
			many.set_instance_color(i, list[i][1])
		var node := MultiMeshInstance3D.new()
		node.name = "Bales_" + str(key).replace("|", "_")
		node.set_meta("frames", list.map(func(entry: Array) -> Transform3D: return entry[0]))
		node.multimesh = many
		node.visibility_range_end = 110.0
		node.visibility_range_end_margin = 10.0
		add_child(node)
	bale_places.clear()

## Big round bale lying on its side; its axis points along local x.
func _round_bale(pos: Vector3, yaw: float) -> void:
	_vary(Color("5b4d2c"), 0.03)
	_farm_prop("roundbale", pos, yaw, 110.0)
	_solid(pos + Vector3(0, 0.75, 0), Vector3(1.2, 1.5, 1.4), true, yaw)

## Stacked firewood; the logs point along local x, the pile runs along local z.
func _woodpile(pos: Vector3, yaw: float, logs: int, rows: int) -> void:
	var turn := Basis(Vector3.UP, yaw)
	# (The old logs are still built, into a batch that is thrown away: they roll dice.)
	var real := batch
	batch = MeshBatch.new()
	for row in range(rows):
		for i in range(logs - row):
			batch.cylinder(mats["plank_v"], pos + turn * Vector3(0.65, 0.16 + row * 0.27, (i - (logs - row - 1) * 0.5) * 0.3), 0.15, 0.14, 1.3, _vary(Color("3b2f24"), 0.04), 7, turn * Basis(Vector3.BACK, PI / 2))
	batch = real
	_farm_prop("woodpile", pos, yaw + PI / 2, 80.0)
	_solid(pos + Vector3(0, rows * 0.135 + 0.05, 0), Vector3(1.3, maxf(0.9, rows * 0.27 + 0.1), logs * 0.3 + 0.1), true, yaw)

# ---------------------------------------------------------------- farmhouse

## Ground floor (26 x 18 m): great hall in the middle (x -5..5, z -3..9) with the stair
## hall north of it, kitchen and dining room in the west wing, supply room and lounge in
## the east wing. Upper floor: landing and gallery around the open hall, big rooms in
## both wings, a balcony with outside stairs on the east wall.
func _build_house() -> void:
	var siding := Color("5a5348")
	var trim := Color("3d362d")
	var inner := Color("69614f")
	# SW, SE, NW, NE.
	var corners := [Vector2(-HX, HZ), Vector2(HX, HZ), Vector2(-HX, -HZ), Vector2(HX, -HZ)]
	_chunk("HouseLow")
	# Under the interior staircase the floor is open: there the cellar stairs go down.
	_floorboards(Rect2(-HX, -HZ, HX * 2, HZ * 2), 0.0, [], Color("4a3a2b"), _span(-2.4, -8.85, 2.7, -6.97))
	# [start, end, bottom, top] openings along each outer wall of the ground floor.
	var south := [[1.8, 3.4, 0.95, 2.2], [5.0, 6.6, 0.95, 2.2], [9.1, 10.5, 0.95, 2.2], [12.0, 14.0, 0.0, 2.4], [15.5, 16.9, 0.95, 2.2], [19.4, 21.0, 0.95, 2.2], [22.6, 24.2, 0.95, 2.2]]
	var north := [[2.0, 3.6, 0.95, 2.2], [5.4, 7.0, 0.95, 2.2], [8.5, 10.5, 0.0, 2.35], [21.2, 22.6, 0.95, 2.2]]
	var west := [[3.0, 5.5, 0.0, 2.5], [10.2, 11.8, 0.95, 2.2], [14.2, 15.8, 0.95, 2.2]]
	var east := [[6.5, 8.5, 0.0, 2.35], [10.8, 12.2, 0.95, 2.2], [15.9, 17.3, 0.95, 2.2]]
	_use_bays("south", corners[0], corners[1])
	_wall(corners[0], corners[1], 0, 3.2, 0.3, south, siding)
	_use_bays("", Vector2.ZERO, Vector2.ZERO)
	_wall(corners[2], corners[3], 0, 3.2, 0.3, north, siding)
	_use_bays("west", corners[2], corners[0])
	_wall(corners[2], corners[0], 0, 3.2, 0.3, west, siding)
	_use_bays("east", corners[3], corners[1])
	_wall(corners[3], corners[1], 0, 3.2, 0.3, east, siding)
	var nailed := [2, 1, 2, 0, 1, 2, 3]
	_use_bays("south", corners[0], corners[1])
	for i in range(south.size()):
		_trim(corners[0], corners[1], south[i], 0.3, trim)
		if south[i][2] > 0.3:
			_window_boards(corners[0], corners[1], south[i], -1.0, nailed[i])
	_use_bays("", Vector2.ZERO, Vector2.ZERO)
	nailed = [2, 2, 0, 3]
	for i in range(north.size()):
		_trim(corners[2], corners[3], north[i], 0.3, trim)
		if north[i][2] > 0.3:
			_window_boards(corners[2], corners[3], north[i], 1.0, nailed[i])
	_use_bays("west", corners[2], corners[0])
	for i in range(1, west.size()):
		_trim(corners[2], corners[0], west[i], 0.3, trim)
		_window_boards(corners[2], corners[0], west[i], 1.0, i)
	_use_bays("east", corners[3], corners[1])
	nailed = [0, 2, 1]
	for i in range(east.size()):
		_trim(corners[3], corners[1], east[i], 0.3, trim)
		if east[i][2] > 0.3:
			_window_boards(corners[3], corners[1], east[i], -1.0, nailed[i])
	_use_bays("", Vector2.ZERO, Vector2.ZERO)
	# Splintered boards around the breach in the kitchen wall, debris on both sides.
	for i in range(17):
		var y := 0.15 + i * 0.15
		for edge in [-6.0, -3.5]:
			var reach := random.randf_range(0.08, 0.5)
			var inward := 1.0 if edge < -5.0 else -1.0
			_part("siding", Vector3(-HX, y, edge + inward * reach * 0.5), Vector3(0.28, 0.13, reach), _vary(Color("4c4337"), 0.05), Vector3(random.randf_range(-9, 9), 0, 0))
	for i in range(9):
		var drop := random.randf_range(0.1, 0.45)
		_part("siding", Vector3(-HX, 2.5 - drop * 0.5, -5.85 + i * 0.27), Vector3(0.28, drop, 0.2), _vary(Color("4c4337"), 0.05), Vector3(0, 0, random.randf_range(-6, 6)))
	for i in range(14):
		var out := -random.randf_range(0.5, 2.8) if i < 9 else random.randf_range(0.5, 1.9)
		_part("siding", Vector3(-HX + out, 0.05 + i * 0.012, random.randf_range(-6.4, -3.1)), Vector3(random.randf_range(0.7, 1.7), 0.035, 0.19), _vary(Color("4c4337"), 0.05), Vector3(0, random.randf_range(0, 180), random.randf_range(-4, 4)))
	# Interior partitions with wide archways.
	var partitions := [
		[Vector2(-5, -HZ), Vector2(-5, HZ), [[2.5, 4.5, 0.0, 2.4], [10.5, 14.0, 0.0, 2.55]]],
		[Vector2(5, -HZ), Vector2(5, HZ), [[2.5, 4.5, 0.0, 2.4], [10.5, 14.0, 0.0, 2.55]]],
		[Vector2(-5, -3), Vector2(5, -3), [[0.5, 3.0, 0.0, 2.5], [7.0, 9.5, 0.0, 2.5]]],
		[Vector2(-HX, -1), Vector2(-5, -1), [[2.5, 5.5, 0.0, 2.5]]],
		[Vector2(5, -3), Vector2(HX, -3), [[2.5, 5.0, 0.0, 2.4]]]
	]
	for partition in partitions:
		_wall(partition[0], partition[1], 0, CEILING, 0.18, partition[2], inner)
		for opening in partition[2]:
			_trim(partition[0], partition[1], opening, 0.18, trim)
	for corner in corners:
		_part("plank_v", Vector3(corner.x, UPPER_TOP * 0.5, corner.y), Vector3(0.38, UPPER_TOP, 0.38), _vary(trim, 0.02))
	# Upper floor slab with exposed joists; the hall and the stairwell stay open.
	var slab := Color("2f2820")
	for piece in [Rect2(-13, -9, 8, 18), Rect2(5, -9, 8, 18), Rect2(-5, -6.95, 10, 6.95), Rect2(-5, -9, 2.6, 2.05), Rect2(3, -9, 2, 2.05), Rect2(-5, 0, 2, 9), Rect2(3, 0, 2, 9), Rect2(-3, 6.5, 6, 2.5)]:
		var area: Rect2 = piece
		_part("floor", Vector3(area.get_center().x, 3.185, area.get_center().y), Vector3(area.size.x, 0.17, area.size.y), slab)
	for piece in [Rect2(-13.15, -9.15, 10.15, 18.3), Rect2(3, -9.15, 10.15, 18.3), Rect2(-5, -6.95, 10, 6.95), Rect2(-5, 6.5, 10, 2.65), Rect2(-5, -9.15, 2.6, 2.7)]:
		var area: Rect2 = piece
		_solid(Vector3(area.get_center().x, 3.2, area.get_center().y), Vector3(area.size.x, 0.2, area.size.y), false)
	for x in [-12.2, -10.9, -9.6, -8.3, -7.0, -5.7, -4.3, -3.4, 3.4, 4.3, 5.7, 7.0, 8.3, 9.6, 10.9, 12.2]:
		_part("furniture_wood", Vector3(x, 2.99, 0), Vector3(0.14, 0.2, 17.7), _vary(Color("2a231c"), 0.02))
	for x in [-1.8, -0.6, 0.6, 1.8]:
		_part("furniture_wood", Vector3(x, 2.99, -3.47), Vector3(0.14, 0.2, 6.95), _vary(Color("2a231c"), 0.02))
		_part("furniture_wood", Vector3(x, 2.99, 7.67), Vector3(0.14, 0.2, 2.35), _vary(Color("2a231c"), 0.02))
	for z in [0.0, 6.5]:
		_part("furniture_wood", Vector3(0, 2.94, z), Vector3(10.0, 0.3, 0.22), _vary(Color("272019"), 0.02))
		_part("furniture_wood", Vector3(0, 3.17, z + (0.03 if z < 1.0 else -0.03)), Vector3(6.0, 0.36, 0.05), _vary(trim, 0.02))
	for x in [-3.0, 3.0]:
		_part("furniture_wood", Vector3(x, 2.94, 3.25), Vector3(0.22, 0.3, 6.5), _vary(Color("272019"), 0.02))
		_part("furniture_wood", Vector3(x * 0.99, 3.17, 3.25), Vector3(0.05, 0.36, 6.5), _vary(trim, 0.02))
	_part("furniture_wood", Vector3(0.3, 3.17, -6.98), Vector3(5.4, 0.36, 0.05), _vary(trim, 0.02))
	_part("furniture_wood", Vector3(2.97, 3.17, -7.9), Vector3(0.05, 0.36, 1.9), _vary(trim, 0.02))
	# Timber posts carry the gallery at the corners of the open hall.
	for corner in [Vector2(-3, 0), Vector2(3, 0), Vector2(-3, 6.5), Vector2(3, 6.5)]:
		_prop("furniture_wood", Vector3(corner.x, UPPER_TOP * 0.5, corner.y), Vector3(0.24, UPPER_TOP, 0.24), _vary(trim, 0.02))
	_build_stairs(trim)
	_build_porch(trim)
	# Front doors swung wide open; the back door lies torn off in the yard, the side door hangs open.
	_part("plank_v", Vector3(-1.62, 1.19, 9.23), Vector3(1.04, 2.34, 0.05), Color("3f3327"), Vector3(0, -5, 0))
	_part("plank_v", Vector3(1.66, 1.17, 9.27), Vector3(1.04, 2.34, 0.05), Color("3b3025"), Vector3(0, 8, 1.5))
	for x in [-1.2, 1.25]:
		_part("metal", Vector3(x, 1.1, 9.3), Vector3(0.05, 0.12, 0.03), Color("1f1d1b"))
	_part("plank_v", Vector3(-4.9, 0.06, -11.6), Vector3(0.95, 0.05, 2.25), Color("3b3026"), Vector3(3, 24, 2))
	_part("plank_v", Vector3(13.25, 1.16, 0.04), Vector3(0.05, 2.3, 1.02), Color("3b3025"), Vector3(0, 7, 0))
	_wall_lamp(Vector3(-3.5, 2.62, -9.27), Vector3(0, 0, -1), Color("d8e3ff"), 1.1, 7.0, 0.5)
	# Slanted cellar doors on the west side; the basement stays sealed.
	batch.box(mats["siding"], Vector3(-HX - 0.75, 0.32, -1.6), Vector3(1.3, 0.07, 1.8), Color("372f26"), Basis(Vector3.BACK, 0.42))
	_part("stone", Vector3(-HX - 0.72, 0.2, -1.6), Vector3(1.2, 0.4, 1.9), Color("3f3e3b"))
	_part("metal", Vector3(-HX - 0.75, 0.37, -1.6), Vector3(0.9, 0.03, 0.05), Color("1b1a19"), Vector3(0, 0, 24))
	_solid(Vector3(-HX - 0.7, 0.35, -1.6), Vector3(1.3, 0.7, 1.9))
	lettering("KELLER", Vector3(-HX - 0.2, 1.3, -1.6), 26, Color("8f8468")).rotation.y = -PI / 2
	# Upper storey.
	_chunk("HouseUp")
	_floorboards(Rect2(-HX, -HZ, HX * 2, HZ * 2), STOREY - 0.015, [Rect2(-3, -0.1, 6, 6.7), Rect2(-2.4, -9.1, 5.4, 2.15)], Color("463729"))
	var up_south := [[1.8, 3.4, 4.25, 5.5], [5.0, 6.6, 4.25, 5.5], [9.1, 10.5, 4.25, 5.5], [12.2, 13.8, 4.25, 5.5], [15.5, 16.9, 4.25, 5.5], [19.4, 21.0, 4.25, 5.5], [22.6, 24.2, 4.25, 5.5]]
	var up_north := [[2.0, 3.6, 4.25, 5.5], [5.4, 7.0, 4.25, 5.5], [8.6, 10.0, 4.25, 5.5], [16.3, 17.7, 4.25, 5.5], [19.4, 21.0, 4.25, 5.5], [22.6, 24.2, 4.25, 5.5]]
	var up_west := [[2.4, 4.0, 4.25, 5.5], [10.2, 11.8, 4.25, 5.5], [14.2, 15.8, 4.25, 5.5]]
	var up_east := [[1.6, 3.2, 4.25, 5.5], [7.0, 9.0, STOREY, 5.65], [10.8, 12.2, 4.25, 5.5], [15.9, 17.3, 4.25, 5.5]]
	_wall(corners[0], corners[1], 3.2, UPPER_TOP, 0.3, up_south, siding)
	_wall(corners[2], corners[3], 3.2, UPPER_TOP, 0.3, up_north, siding)
	_use_bays("loft_w", corners[2], corners[0])
	_wall(corners[2], corners[0], 3.2, UPPER_TOP, 0.3, up_west, siding)
	_use_bays("loft_e", corners[3], corners[1])
	_wall(corners[3], corners[1], 3.2, UPPER_TOP, 0.3, up_east, siding)
	_use_bays("", Vector2.ZERO, Vector2.ZERO)
	for opening in up_south:
		_trim(corners[0], corners[1], opening, 0.3, trim)
		_window_boards(corners[0], corners[1], opening, -1.0, random.randi_range(0, 2))
	for opening in up_north:
		_trim(corners[2], corners[3], opening, 0.3, trim)
		_window_boards(corners[2], corners[3], opening, 1.0, random.randi_range(0, 2))
	_use_bays("loft_w", corners[2], corners[0])
	for opening in up_west:
		_trim(corners[2], corners[0], opening, 0.3, trim)
		_window_boards(corners[2], corners[0], opening, 1.0, random.randi_range(0, 2))
	_use_bays("loft_e", corners[3], corners[1])
	for opening in up_east:
		_trim(corners[3], corners[1], opening, 0.3, trim)
		if opening[2] > STOREY + 0.3:
			_window_boards(corners[3], corners[1], opening, -1.0, random.randi_range(0, 2))
	_use_bays("", Vector2.ZERO, Vector2.ZERO)
	var upper := [
		[Vector2(-5, -HZ), Vector2(-5, HZ), [[2.5, 5.0, STOREY, 5.7], [11.0, 13.5, STOREY, 5.7]]],
		[Vector2(5, -HZ), Vector2(5, HZ), [[2.5, 5.0, STOREY, 5.7], [11.0, 13.5, STOREY, 5.7]]],
		[Vector2(-HX, -1), Vector2(-5, -1), [[2.5, 5.5, STOREY, 5.7]]],
		[Vector2(5, -3), Vector2(HX, -3), [[2.5, 5.5, STOREY, 5.7]]]
	]
	for partition in upper:
		_wall(partition[0], partition[1], STOREY, UPPER_TOP, 0.18, partition[2], inner)
		for opening in partition[2]:
			_trim(partition[0], partition[1], opening, 0.18, trim)
	# Railings around the open hall and the stairwell.
	_railing(Vector3(-3, STOREY, 0), Vector3(3, STOREY, 0), trim)
	_railing(Vector3(-3, STOREY, 6.5), Vector3(3, STOREY, 6.5), trim)
	_railing(Vector3(-3, STOREY, 0), Vector3(-3, STOREY, 6.5), trim)
	_railing(Vector3(3, STOREY, 0), Vector3(3, STOREY, 6.5), trim)
	_railing(Vector3(-2.4, STOREY, -6.95), Vector3(3.0, STOREY, -6.95), trim)
	_railing(Vector3(3.0, STOREY, -6.95), Vector3(3.0, STOREY, -8.85), trim)
	_part("siding", Vector3(0, STOREY + 0.025, -0.05), Vector3(6.2, 0.05, 0.18), _vary(trim, 0.02))
	_part("siding", Vector3(0, STOREY + 0.025, 6.55), Vector3(6.2, 0.05, 0.18), _vary(trim, 0.02))
	_part("siding", Vector3(0.3, STOREY + 0.025, -6.9), Vector3(5.5, 0.05, 0.18), _vary(trim, 0.02))
	for x in [-3.0, 3.0]:
		_part("siding", Vector3(x, STOREY + 0.025, 3.25), Vector3(0.16, 0.05, 6.5), _vary(trim, 0.02))
	# Ceiling under the attic with its tie beams.
	_part("floor", Vector3(0, UPPER_TOP + 0.06, 0), Vector3(26.2, 0.12, 18.2), Color("241e18"))
	_solid(Vector3(0, UPPER_TOP + 0.1, 0), Vector3(26.3, 0.2, 18.3), false)
	for i in range(10):
		_part("furniture_wood", Vector3(-11.7 + i * 2.6, UPPER_TOP - 0.11, 0), Vector3(0.16, 0.22, 17.7), _vary(Color("2a231c"), 0.02))
	_part("furniture_wood", Vector3(0, UPPER_TOP - 0.15, 3.25), Vector3(10.0, 0.3, 0.24), _vary(Color("272019"), 0.02))
	# Belt board between the storeys.
	for side in [-1.0, 1.0]:
		_part("siding", Vector3(0, 3.2, side * (HZ + 0.16)), Vector3(26.5, 0.2, 0.05), _vary(trim, 0.02))
		_part("siding", Vector3(side * (HX + 0.16), 3.2, 0), Vector3(0.05, 0.2, 18.5), _vary(trim, 0.02))
	_build_balcony(trim)
	_build_roof(siding, trim)
	_build_skirt()
	_clear_air(Vector3(0, 3.1, 0), Vector3(25.6, 6.1, 17.6))

## What a farmhouse stands on and drains with: a low plinth of fieldstone at the foot of
## the outer walls (not under the porch, the doors, the cellar hatch, the chimney and the
## outside stairs), gutters under both eaves and the downpipes at the corners. Only for
## the eye: the walls' colliders already reach as far.
func _build_skirt() -> void:
	_chunk("HouseLow")
	var face := 0.06
	var tall := 0.42
	var stone := Color("575550")
	# [axis "x" or "z", the fixed coordinate, start, end] of every stretch of plinth.
	var runs := [
		["x", HZ, -HX - 0.21, -7.25], ["x", HZ, 7.25, HX + 0.21],
		["x", -HZ, -HX - 0.21, -4.6], ["x", -HZ, -2.4, HX + 0.21],
		["z", -HX, -HZ - 0.21, -6.1], ["z", -HX, -3.4, -2.6], ["z", -HX, -0.6, HZ + 0.21],
		["z", HX, -0.4, 4.4], ["z", HX, 5.8, HZ + 0.21]
	]
	# (Where the wall can be rammed in, the plinth goes with it.)
	var pieces: Array = []
	for run in runs:
		var cuts: Array = [float(run[2]), float(run[3])]
		var near: Array = []
		for bay in wall_bays:
			var lies_x: bool = absf((bay.along as Vector2).x) > 0.5
			var axis: float = bay.centre.x if lies_x else bay.centre.z
			if lies_x == (run[0] == "x") and is_equal_approx(bay.centre.z if lies_x else bay.centre.x, float(run[1])):
				var reach: float = (float(bay.s1) - float(bay.s0)) * 0.5
				near.append([axis - reach, axis + reach, bay])
				for edge in [axis - reach, axis + reach]:
					if edge > cuts[0] and edge < run[3]:
						cuts.append(edge)
		cuts.sort()
		for i in range(cuts.size() - 1):
			var whose: Variant = null
			for other in near:
				if (cuts[i] + cuts[i + 1]) * 0.5 > other[0] and (cuts[i] + cuts[i + 1]) * 0.5 < other[1]:
					whose = other[2]
			pieces.append([run[0], run[1], cuts[i], cuts[i + 1], whose])
	var house := batch
	for run in pieces:
		batch = house if run[4] == null else run[4].batch
		var fixed: float = run[1]
		var out := signf(fixed) * (absf(fixed) + 0.15 + face * 0.5)
		var mid := (float(run[2]) + float(run[3])) * 0.5
		var length := float(run[3]) - float(run[2])
		if run[0] == "x":
			_part("stone", Vector3(mid, tall * 0.5, out), Vector3(length, tall, face), stone)
			_part("concrete", Vector3(mid, tall + 0.012, out - signf(fixed) * 0.01), Vector3(length, 0.024, face + 0.03), Color("4c4a45"))
		else:
			_part("stone", Vector3(out, tall * 0.5, mid), Vector3(face, tall, length), stone)
			_part("concrete", Vector3(out - signf(fixed) * 0.01, tall + 0.012, mid), Vector3(face + 0.03, 0.024, length), Color("4c4a45"))
	batch = house
	_chunk("Roof")
	var tin := Color("3b3d3b")
	var eave_z := HZ + 0.9
	for side in [-1.0, 1.0]:
		var z: float = side * (eave_z + 0.07)
		# The gutter: a trough with a lip, held by brackets.
		_part("metal", Vector3(0, 5.86, z), Vector3(27.5, 0.04, 0.14), tin)
		_part("metal", Vector3(0, 5.92, z + side * 0.07), Vector3(27.5, 0.13, 0.025), tin)
		_part("metal", Vector3(0, 5.9, z - side * 0.065), Vector3(27.5, 0.09, 0.015), tin)
		for k in range(12):
			_part("metal", Vector3(-13.2 + k * 2.4, 5.91, z), Vector3(0.03, 0.025, 0.17), Color("232421"))
		# Downpipes near both corners: back under the eave to the wall, then down.
		for x in [-12.55, 12.55]:
			var wall_z: float = side * (HZ + 0.25)
			var top := Vector3(x, 5.86, z)
			var bend := Vector3(x, 5.2, wall_z)
			batch.cylinder(mats["metal"], top, 0.05, 0.05, 0.12, tin, 8, Basis(Vector3.RIGHT, PI))
			var along := bend - top
			batch.cylinder(mats["metal"], top, 0.045, 0.045, along.length(), tin, 8, Basis.looking_at(along, Vector3.UP if absf(along.normalized().y) < 0.98 else Vector3.BACK) * Basis(Vector3.RIGHT, -PI / 2))
			batch.cylinder(mats["metal"], Vector3(x, 0.32, wall_z), 0.045, 0.045, 4.88, tin, 8)
			for y in [1.2, 2.6, 4.0]:
				_part("metal", Vector3(x, y, wall_z - side * 0.04), Vector3(0.12, 0.04, 0.06), Color("232421"))
			# The shoe at the foot turns the water away from the wall.
			batch.cylinder(mats["metal"], Vector3(x, 0.32, wall_z), 0.045, 0.05, 0.26, tin, 8, Basis(Vector3.RIGHT, side * deg_to_rad(125)))

func _build_roof(siding: Color, trim: Color) -> void:
	_chunk("Roof")
	var eave_z := HZ + 0.9
	var eave_y := 5.95
	var slope_length := Vector2(eave_z, RIDGE - eave_y).length()
	var pitch := atan2(RIDGE - eave_y, eave_z)
	for side in [-1.0, 1.0]:
		var z: float = side * eave_z
		_roof_plane(Vector3(-HX - 0.8, eave_y, z), Vector3(HX + 0.8, eave_y, z), Vector3(-HX - 0.8, RIDGE, 0), 26, Color("15171a"), Color("22252a"), "roof", true)
		_part("siding", Vector3(0, eave_y + 0.02, side * (eave_z - 0.03)), Vector3(27.5, 0.2, 0.05), _vary(trim, 0.02))
		_part("siding", Vector3(0, UPPER_TOP + 0.08, side * (HZ + 0.17)), Vector3(26.4, 0.36, 0.05), _vary(trim, 0.02))
	_part("roof", Vector3(2.725, RIDGE + 0.05, 0), Vector3(22.35, 0.12, 0.34), Color("1a1c20"))
	_chunk("WestRoof")
	_part("roof", Vector3(-11.175, RIDGE + 0.05, 0), Vector3(5.45, 0.12, 0.34), Color("1a1c20"))
	# Gable ends above both side walls, with bargeboards and a louvred attic vent.
	for side in [-1.0, 1.0]:
		_chunk("WestGable" if side < 0 else "Roof")
		var x: float = side * HX
		_gable(Vector2(x, -HZ - 0.15), Vector2(x, HZ + 0.15), UPPER_TOP - 0.02, RIDGE - 0.2, 0.3, siding)
		for half in [-1.0, 1.0]:
			batch.box(mats["siding"], Vector3(side * (HX + 0.78), (RIDGE + eave_y) * 0.5 + 0.02, half * eave_z * 0.5), Vector3(0.05, 0.24, slope_length), _vary(trim, 0.02), Basis(Vector3.RIGHT, half * pitch))
		_part("plain", Vector3(side * (HX + 0.16), 8.6, 0), Vector3(0.06, 0.9, 0.7), Color("0a0a0a"))
		for slat in range(6):
			_part("siding", Vector3(side * (HX + 0.2), 8.25 + slat * 0.15, 0), Vector3(0.05, 0.05, 0.76), _vary(trim, 0.02), Vector3(0, 0, side * 25))
	# Fieldstone chimney on the east wall.
	_part("stone", Vector3(HX + 0.62, 5.2, 5.1), Vector3(0.95, 10.4, 1.3), Color("4b4a47"))
	_part("stone", Vector3(HX + 0.62, 10.5, 5.1), Vector3(1.1, 0.22, 1.45), Color("3d3c3a"))
	_solid(Vector3(HX + 0.62, 2.0, 5.1), Vector3(0.95, 4.0, 1.3))

func _build_porch(trim: Color) -> void:
	_floorboards(Rect2(-7, 9.15, 14, 2.64), 0.012, [], Color("43372b"))
	for x in [-6.9, -3.6, -1.5, 1.5, 3.6, 6.9]:
		_part("plank_v", Vector3(x, 1.38, 11.6), Vector3(0.16, 2.76, 0.16), _vary(trim, 0.03))
		_solid(Vector3(x, 1.35, 11.6), Vector3(0.18, 2.7, 0.18))
	_part("siding", Vector3(0, 2.68, 11.6), Vector3(14.0, 0.2, 0.18), _vary(trim, 0.02))
	for x in [-6.9, -1.5, 1.5, 6.9]:
		_part("siding", Vector3(x, 2.84, 10.4), Vector3(0.12, 0.16, 2.5), _vary(trim, 0.02), Vector3(10.8, 0, 0))
	_roof_plane(Vector3(-7.4, 2.72, 12.1), Vector3(7.4, 2.72, 12.1), Vector3(-7.4, 3.28, 9.17), 6, Color("15171a"), Color("22252a"))
	# Railings on the front; the middle bay and both ends stay open.
	for span in [[-6.9, -3.6], [-3.6, -1.5], [1.5, 3.6], [3.6, 6.9]]:
		_railing(Vector3(span[0], 0, 11.6), Vector3(span[1], 0, 11.6), trim, 1.05)
	# Lantern hanging in front of the door.
	_part("plain", Vector3(0, 2.72, 10.3), Vector3(0.012, 0.42, 0.012), Color("0c0c0c"))
	_part("metal", Vector3(0, 2.5, 10.3), Vector3(0.16, 0.05, 0.16), Color("1b1b1a"))
	_part("metal", Vector3(0, 2.26, 10.3), Vector3(0.14, 0.04, 0.14), Color("1b1b1a"))
	_glow_box(Vector3(0, 2.38, 10.3), Vector3(0.1, 0.2, 0.1), Color("ffb768"), 4.0)
	_light(Vector3(0, 2.3, 10.45), Color("ffa758"), 2.0, 9.0, true, 0.22, 1.4)
	# A rain barrel and a bench on the porch.
	_barrel(Vector3(-6.3, 0, 9.62))
	_prop("siding", Vector3(4.9, 0.24, 9.55), Vector3(1.9, 0.48, 0.5), Color("43372b"))

## Interior staircase along the north wall of the stair hall, with a closet underneath.
func _build_stairs(trim: Color) -> void:
	var foot := Vector3(3.0, 0, -7.9)
	var head := Vector3(-2.4, STOREY, -7.9)
	_flight(foot, head, 1.9, 18, Color("453628"), Color("2c241c"))
	_stair_rail(foot, head, -0.92, 18, trim)
	var under := func(s: float) -> float: return maxf(0.06, STOREY * (5.4 - s) / 5.4 - 0.4)
	_plank_wall(Vector2(-2.4, -6.98), Vector2(2.2, -6.98), 0, CEILING, 0.05, [], Color("4a3f31"), "plank_v", under, 0.28, false)
	# The end wall of the old closet under the stairs made way for the security door of
	# the cellar (_build_cellar). Its planks are still rolled, so that everything built
	# after them keeps its looks.
	_ghost(func() -> void: _plank_wall(Vector2(-2.45, -8.85), Vector2(-2.45, -6.95), 0, CEILING, 0.06, [], Color("4a3f31"), "plank_v", Callable(), 0.28, false))
	# The side of the closet is a thin wall: behind it the cellar stairs go down.
	for i in range(12):
		var high := -2.4 + i * 0.425
		var room := STOREY * (3.0 - (high + 0.425)) / 5.4 - 0.32
		if room > 0.1:
			_firm_solid(Vector3(high + 0.2125, room * 0.5, -6.98), Vector3(0.425, room, 0.08), false)
	_add_stair(Vector3(3.0, 0, -8.0), Vector3(-2.4, STOREY, -8.0), STAIRWELL, Vector2i(7, -16), Vector2i(-5, -16), 0, 1, "upper", "foot")

## Balcony on the east wall with wooden stairs down to the yard: the second way up.
func _build_balcony(trim: Color) -> void:
	_floorboards(BALCONY, STOREY - 0.015, [], Color("43372b"))
	for z in [-3.1, -0.8, 1.5]:
		_part("siding", Vector3(14.57, 3.17, z), Vector3(2.85, 0.2, 0.14), _vary(trim, 0.02))
	for x in [13.3, 15.9]:
		_part("siding", Vector3(x, 3.15, -0.8), Vector3(0.14, 0.24, 4.8), _vary(trim, 0.02))
	_solid(Vector3(14.45, 3.2, -0.8), Vector3(3.1, 0.2, 4.8), false)
	for z in [-3.08, -0.8, 1.48]:
		_prop("plank_v", Vector3(15.88, 1.55, z), Vector3(0.18, 3.1, 0.18), _vary(trim, 0.03))
	_railing(Vector3(15.92, STOREY, -3.14), Vector3(15.92, STOREY, 1.54), trim)
	_railing(Vector3(15.92, STOREY, 1.54), Vector3(13.2, STOREY, 1.54), trim)
	_railing(Vector3(15.92, STOREY, -3.14), Vector3(15.1, STOREY, -3.14), trim)
	var foot := Vector3(14.1, 0, -8.6)
	var head := Vector3(14.1, STOREY, -3.2)
	_flight(foot, head, 1.9, 18, Color("453628"), Color("2c241c"))
	_stair_rail(foot, head, -0.9, 18, trim)
	for post in [Vector3(14.97, 0.72, -5.9), Vector3(13.3, 0.72, -5.9), Vector3(14.97, 1.5, -3.35), Vector3(13.3, 1.5, -3.35)]:
		var at: Vector3 = post
		_part("plank_v", at, Vector3(0.14, at.y * 2.0, 0.14), _vary(trim, 0.03))
		_solid(at, Vector3(0.16, at.y * 2.0, 0.16), false)
	_crate(Vector3(14.1, 0, -4.1), Vector3(1.0, 0.9, 0.9), Color("4f4636"), 0.2)
	_add_stair(Vector3(14.0, 0, -8.6), Vector3(14.0, STOREY, -3.2), Rect2(13.15, -8.6, 1.9, 5.4), Vector2i(28, -19), Vector2i(28, -6), 0, 1, "upper", "foot")
	# One lamp under the balcony for the side door, one above the balcony door.
	_wall_lamp(Vector3(13.3, 2.75, 0.6), Vector3(1, 0, 0), Color("ffc27c"), 1.1, 7.0, 0.3)
	_wall_lamp(Vector3(13.3, 5.85, 0.6), Vector3(1, 0, 0), Color("ffc27c"), 0.9, 6.5, 0.18)
	_wall_lamp(Vector3(13.27, 2.75, -8.92), Vector3(1, 0, 0), Color("d8e3ff"), 0.8, 6.5, 0.35)

## A weaker fog indoors so the rooms stay readable.
func _clear_air(center: Vector3, size: Vector3) -> void:
	var volume := FogVolume.new()
	volume.name = "IndoorAir"
	volume.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	volume.size = size
	volume.position = center
	var air := FogMaterial.new()
	air.density = -0.02
	air.edge_fade = 0.02
	volume.material = air
	add_child(volume)

# ---------------------------------------------------------------- interior

## Fieldstone fireplace on the east wall of the lounge, centred on z = `at`.
func _build_fireplace(at: float) -> void:
	for jamb in [-1.05, 1.05]:
		_part("stone", Vector3(12.5, 1.55, at + jamb), Vector3(0.7, 3.1, 0.5), Color("55534f"))
	_part("stone", Vector3(12.5, 2.2, at), Vector3(0.7, 1.8, 1.6), Color("504e4a"))
	_part("stone", Vector3(12.73, 0.65, at), Vector3(0.24, 1.3, 1.6), Color("171615"))
	_part("stone", Vector3(12.25, 0.06, at), Vector3(1.3, 0.12, 2.5), Color("47453f"))
	_part("siding", Vector3(12.1, 1.42, at), Vector3(0.34, 0.14, 2.7), Color("33281e"))
	_solid(Vector3(12.5, 1.55, at), Vector3(0.7, 3.1, 2.6))
	for i in range(3):
		batch.cylinder(mats["plank_v"], Vector3(12.25 + i * 0.07, 0.2 + i * 0.06, at - 0.38), 0.07, 0.065, 0.76, Color("1c1510"), 6, Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.FORWARD, 0.25 * (i - 1)))
	var fire := CPUParticles3D.new()
	fire.name = "Fire"
	fire.position = Vector3(12.33, 0.24, at)
	fire.amount = 26
	fire.lifetime = 0.75
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fire.emission_box_extents = Vector3(0.1, 0.03, 0.3)
	fire.direction = Vector3.UP
	fire.spread = 12
	fire.gravity = Vector3(0, 1.4, 0)
	fire.initial_velocity_min = 0.35
	fire.initial_velocity_max = 0.8
	fire.scale_amount_min = 0.7
	fire.scale_amount_max = 1.3
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.6))
	shrink.add_point(Vector2(0.3, 1.0))
	shrink.add_point(Vector2(1, 0.0))
	fire.scale_amount_curve = shrink
	var heat := Gradient.new()
	heat.colors = PackedColorArray([Color(1.0, 0.85, 0.4), Color(1.0, 0.42, 0.08), Color(0.5, 0.08, 0.02, 0.0)])
	heat.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	fire.color_ramp = heat
	var flame := QuadMesh.new()
	flame.size = Vector2(0.26, 0.34)
	var flame_material := StandardMaterial3D.new()
	flame_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flame_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	flame_material.vertex_color_use_as_albedo = true
	flame_material.albedo_color = Color(2.2, 1.6, 1.0)
	var soft := GradientTexture2D.new()
	var soft_ramp := Gradient.new()
	soft_ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	soft.gradient = soft_ramp
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	flame_material.albedo_texture = soft
	flame.material = flame_material
	fire.mesh = flame
	if FireLook.on():
		fire.free()
		fire = FireLook.flames(9, 0.42)
		fire.name = "Fire"
		fire.position = Vector3(12.36, 0.22, at)
		fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		fire.emission_box_extents = Vector3(0.1, 0.03, 0.36)
		var sparks := FireLook.embers(5, 0.2, 0.3)
		sparks.lifetime = 1.0
		sparks.position.y = 0.15
		sparks.gravity = Vector3(0, 0.6, 0)
		fire.add_child(sparks)
	add_child(fire)
	if FireLook.on():
		# (Switched on inside the tree: before, the engine complains.)
		fire.emitting = true
		(fire.get_node("Embers") as CPUParticles3D).emitting = true
	var fire_light := _light(Vector3(11.7, 0.75, at), Color("ff8a3a"), 3.2, 10.0, true, 0.32, 1.0)
	flickers[flickers.size() - 1]["wired"] = false
	fire_light.name = "FireLight"

func _build_ground_floor() -> void:
	_chunk("HouseLow")
	var wood := Color("4b3b2b")
	# --- Great hall: kept open, with a chandelier under the roof beams.
	_persian_rug(Vector3(0, 0, 3.4), Vector2(4.6, 3.75), "rug_red")
	_prop("furniture_wood", Vector3(-4.62, 0.24, 7.2), Vector3(0.5, 0.48, 2.0), Color("43372b"))
	_table(Vector3(-4.4, 0, -0.9), Vector3(0.9, 0.84, 1.3), Color("3f3327"))
	_farm_prop("radio", Vector3(-4.45, 0.84, -0.9), PI / 2, 24.0)
	_glow_box(Vector3(-4.315, 1.165, -0.86), Vector3(0.008, 0.035, 0.14), Color("7fe0a4"), 2.2)
	_part("metal", Vector3(-4.5, 1.57, -0.66), Vector3(0.015, 0.75, 0.015), Color("8d9088"))
	_barrel(Vector3(4.45, 0, -0.4))
	_barrel(Vector3(4.4, 0, -1.2))
	_crate(Vector3(4.3, 0, 7.5), Vector3(1.0, 0.9, 1.0), Color("4f4636"), 0.1)
	_crate(Vector3(4.35, 0.92, 7.5), Vector3(0.7, 0.6, 0.7), Color("463d30"), -0.25)
	var hub := Vector3(0, 4.6, 3.25)
	for i in range(8):
		var angle := TAU * i / 8.0
		batch.box(mats["siding"], hub + Vector3(cos(angle), 0, sin(angle)) * 0.78, Vector3(0.66, 0.07, 0.09), Color("2a231c"), Basis(Vector3.UP, -angle - PI / 2))
	for i in range(2):
		batch.box(mats["siding"], hub, Vector3(1.56, 0.05, 0.07), Color("2a231c"), Basis(Vector3.UP, i * PI / 2 + PI / 4))
	for i in range(4):
		var angle := TAU * i / 4.0 + PI / 4
		var rim := hub + Vector3(cos(angle), 0, sin(angle)) * 0.78
		var hook := Vector3(0, UPPER_TOP - 0.3, 3.25)
		batch.box(mats["plain"], (rim + hook) * 0.5, Vector3(0.014, 0.014, rim.distance_to(hook)), Color("0c0c0c"), Basis.looking_at((hook - rim).normalized(), Vector3.RIGHT))
		_part("plain", rim + Vector3(0, 0.07, 0), Vector3(0.05, 0.07, 0.05), Color("2b2a26"))
		_glow_ball(rim + Vector3(0, 0.15, 0), 0.05, Color("ffcf8a"), 5.0)
	_light(hub - Vector3(0, 0.35, 0), Color("ffbd75"), 4.4, 15.0, true, 0.08, 0.7)
	_fixture("globe", Vector3(-3.3, 2.5, -1.4), 1.9, 6.0, 0.14)
	_fixture("globe", Vector3(3.3, 2.5, -1.4), 1.9, 6.0, 0.2)
	_fixture("lantern", Vector3(0, 2.4, 7.7), 2.0, 6.5, 0.12)
	# --- Lounge: sofas around the fireplace, books, a piano.
	_build_fireplace(5.1)
	_persian_rug(Vector3(10.3, 0, 5.1), Vector2(5.4, 4.6), "rug_blue", PI / 2)
	_ghost(func() -> void: _sofa(Vector3(8.9, 0, 5.1), PI / 2, Color("3c3f33"), 2.2))
	_haven_model("painted_wooden_sofa", Vector3(8.9, 0, 5.1), PI / 2, 0.9)
	_farm_prop("sofa", Vector3(10.4, 0, 1.9), 0.0)
	_solid(Vector3(10.4, 0.48, 1.9), Vector3(2.0, 0.96, 0.86))
	_ghost(func() -> void: _sofa(Vector3(10.0, 0, 7.7), PI, Color("453a30"), 1.0))
	_haven_model("ArmChair_01", Vector3(10.0, 0, 7.7), PI)
	_table(Vector3(10.6, 0, 5.1), Vector3(0.7, 0.42, 1.2), Color("3f3327"))
	_shelf(Vector3(5.3, 0, 7.0), PI / 2, 2.6, 0.4, 2.2, 5, Color("3f352a"), 0.85, "books")
	_farm_prop("piano", Vector3(5.48, 0, -0.8), PI / 2)
	_solid(Vector3(5.45, 0.72, -0.8), Vector3(0.7, 1.45, 1.5))
	_farm_prop("stool", Vector3(6.25, 0, -0.8), PI / 2, 24.0)
	_solid(Vector3(6.25, 0.24, -0.8), Vector3(0.4, 0.48, 0.7))
	_farm_prop("clock", Vector3(6.4, 0, -2.66), 0.0)
	_solid(Vector3(6.4, 1.05, -2.62), Vector3(0.6, 2.1, 0.4))
	_crate(Vector3(8.8, 0, 8.45), Vector3(1.1, 0.5, 0.55), Color("3f3327"))
	_fixture("drum", Vector3(9.0, 2.5, -0.6), 2.0, 6.5, 0.16)
	# --- Kitchen: counter under the windows, an island, the breach in the west wall.
	# (v0.98) The counter ends at the cooker, which stands between it and the fridge.
	_part("furniture_wood", Vector3(-9.845, 0.45, -8.53), Vector3(5.71, 0.9, 0.62), Color("4a4233"))
	_solid(Vector3(-9.45, 0.45, -8.53), Vector3(6.5, 0.9, 0.62))
	_part("stone", Vector3(-9.87, 0.92, -8.53), Vector3(5.76, 0.05, 0.68), Color("605c53"))
	_part("metal", Vector3(-10.2, 0.93, -8.53), Vector3(0.7, 0.06, 0.45), Color("7a7d7c"))
	_farm_prop("cooker", Vector3(-6.58, 0, -8.5), 0.0)
	for x in [-11.95, -8.5]:
		_part("furniture_wood", Vector3(x, 2.4, -8.68), Vector3(1.3, 0.7, 0.34), Color("463e30"))
	_farm_prop("fridge", Vector3(-5.5, 0, -8.45), 0.0)
	_solid(Vector3(-5.5, 0.9, -8.45), Vector3(0.7, 1.8, 0.72))
	_prop("furniture_wood", Vector3(-8.8, 0.45, -5.0), Vector3(2.0, 0.9, 1.1), Color("463e30"))
	_part("furniture_wood", Vector3(-8.8, 0.93, -5.0), Vector3(2.15, 0.06, 1.25), Color("5a4b38"))
	_part("metal", Vector3(-8.3, 1.03, -5.1), Vector3(0.34, 0.14, 0.34), Color("2a2a28"))
	_shelf(Vector3(-11.9, 0, -1.3), PI, 1.8, 0.4, 2.0, 4, Color("463e30"), 0.8, "stores")
	_table(Vector3(-6.3, 0, -1.9), Vector3(1.0, 0.76, 0.9), wood)
	_chair(Vector3(-7.15, 0, -1.9), PI / 2, wood)
	_chair(Vector3(-6.3, 0, -2.75), 0.0, wood, true)
	_fixture("enamel", Vector3(-9.0, 2.45, -4.6), 2.1, 8.5, 0.24, CEILING, true)
	# --- Dining room: the long table, sideboard and china cabinet.
	_persian_rug(Vector3(-9.4, 0, 4.6), Vector2(5.2, 3.4), "rug_red", PI / 2)
	_table(Vector3(-9.4, 0, 4.6), Vector3(1.3, 0.78, 3.6), wood)
	for z in [3.4, 4.6, 5.8]:
		_chair(Vector3(-10.42, 0, z), PI / 2, wood)
		_chair(Vector3(-8.38, 0, z), -PI / 2, wood, z < 3.5)
	_chair(Vector3(-9.4, 0, 2.42), 0.0, wood)
	_chair(Vector3(-9.2, 0, 6.8), PI + 0.3, wood)
	for i in range(4):
		var plate := Vector3(-9.4 + random.randf_range(-0.3, 0.3), 0.785, 3.3 + i * 0.85)
		batch.cylinder(mats["plain"], plate, 0.1, 0.13, 0.018, _vary(Color("b5ae9a"), 0.04), 18)
	_ghost(func() -> void: _part("furniture_wood", Vector3(-12.57, 0.48, 4.0), Vector3(0.5, 0.95, 1.7), Color("3f3327")))
	_solid(Vector3(-12.57, 0.48, 4.0), Vector3(0.5, 0.95, 1.7))
	_haven_model("painted_wooden_cabinet", Vector3(-12.53, 0, 4.0), PI / 2)
	_shelf(Vector3(-12.0, 0, -0.68), 0.0, 1.6, 0.42, 2.1, 4, Color("3f352a"), 0.75, "books")
	_farm_prop("china", Vector3(-5.37, 0, 7.2), -PI / 2)
	_solid(Vector3(-5.37, 1.0, 7.2), Vector3(0.5, 2.0, 1.5))
	_ghost(func() -> void: _fixture("candles", Vector3(-9.4, 2.35, 4.6), 2.2, 9.0, 0.1, CEILING, true))
	_haven_model("Chandelier_01", Vector3(-9.4, CEILING, 4.6), 0.3, 1.05, Basis.IDENTITY, {"lamps_classic_chandelier_1": [Color("ffc483"), 1.6, true]})
	# --- Supply room: shelves, crates and barrels around the two stations.
	_shelf(Vector3(6.7, 0, -8.63), 0.0, 2.2, 0.42, 2.1, 4, Color("3f352a"), 0.85, "stores")
	_shelf(Vector3(10.6, 0, -8.63), 0.0, 1.6, 0.42, 2.1, 4, Color("3f352a"), 0.85, "stores")
	_crate(Vector3(5.75, 0, -3.62), Vector3(1.0, 0.9, 0.9), Color("4f4636"))
	_crate(Vector3(5.8, 0.92, -3.6), Vector3(0.72, 0.62, 0.72), Color("463d30"), 0.3)
	_crate(Vector3(6.85, 0, -3.58), Vector3(0.9, 0.9, 0.8), Color("4a4133"), -0.1)
	_barrel(Vector3(12.35, 0, -3.5))
	_barrel(Vector3(11.65, 0, -3.45), Color("3d4438"))
	_fixture("enamel", Vector3(9.0, 2.5, -6.0), 2.2, 6.5, 0.1)
	# --- Stair hall: the wardrobe behind the shop wall and a bench by the back door.
	_farm_prop("wardrobe", Vector3(0, 0, -3.4), PI, 60.0, Vector3(1.3, 1, 1))
	_solid(Vector3(0, 1.0, -3.4), Vector3(2.2, 2.0, 0.55))
	_fixture("lantern", Vector3(0.5, 2.45, -5.0), 2.0, 8.5, 0.12, CEILING, true)
	_dress_ground_floor()

func _build_upper_floor() -> void:
	_chunk("HouseUp")
	var floor_y := STOREY
	var wood := Color("4b3b2b")
	# --- Landing and gallery.
	_crate(Vector3(4.1, floor_y, -8.2), Vector3(1.2, 0.9, 1.0), Color("4f4636"))
	_crate(Vector3(4.15, floor_y + 0.92, -8.25), Vector3(0.8, 0.7, 0.8), Color("463d30"), 0.2)
	_shelf(Vector3(-4.7, floor_y, -1.6), PI / 2, 2.0, 0.4, 2.0, 4, Color("3f352a"), 0.75, "books")
	_crate(Vector3(4.5, floor_y, -1.6), Vector3(0.7, 0.9, 1.6), Color("3f3327"))
	_crate(Vector3(-4.4, floor_y, 8.3), Vector3(0.9, 0.9, 0.9), Color("4a4133"), 0.15)
	_fixture("globe", Vector3(0.4, 5.45, -4.2), 2.3, 10.0, 0.12, UPPER_TOP, true)
	_fixture("dome", Vector3(0, 5.5, 7.8), 1.8, 6.5, 0.1, UPPER_TOP)
	# --- West wing: a bedroom in the north, a dormitory in the south.
	_bed(Vector3(-11.7, floor_y, -1.75), 0.0, Color("4a3f37"))
	_bed(Vector3(-5.65, floor_y, -7.8), PI / 2, Color("3c4438"))
	_farm_prop("wardrobe", Vector3(-5.4, floor_y, -2.6), -PI / 2)
	_solid(Vector3(-5.4, floor_y + 1.0, -2.6), Vector3(0.55, 2.0, 1.6))
	_farm_prop("dresser", Vector3(-12.57, floor_y, -3.9), PI / 2)
	_solid(Vector3(-12.57, floor_y + 0.5, -3.9), Vector3(0.5, 1.0, 1.3))
	_persian_rug(Vector3(-9.0, floor_y, -5.0), Vector2(3.0, 2.4), "rug_blue")
	_fixture("drum", Vector3(-9.0, 5.5, -5.0), 1.9, 8.0, 0.2, UPPER_TOP, true)
	_bed(Vector3(-11.7, floor_y, 3.95), 0.0, Color("3c4438"))
	_bed(Vector3(-11.7, floor_y, 0.0), 0.0, Color("4a3f37"))
	_table(Vector3(-5.75, floor_y, 8.3), Vector3(1.2, 0.76, 0.7), wood)
	_chair(Vector3(-5.75, floor_y, 7.55), PI, wood)
	_crate(Vector3(-12.3, floor_y, 8.2), Vector3(0.9, 0.9, 0.9), Color("4f4636"), 0.2)
	_table(Vector3(-8.6, floor_y, 5.6), Vector3(1.4, 0.76, 0.9), wood)
	for i in range(3):
		_vary(Color("4e5a3c"), 0.03)
		_farm_prop("ammobox", Vector3(-9.04 + i * 0.44, floor_y + 0.76, 5.6), PI + deg_to_rad(random.randf_range(-15, 15)), 20.0)
	_fixture("dome", Vector3(-9.0, 5.55, 4.0), 2.1, 9.0, 0.1, UPPER_TOP, true)
	# --- East wing: a store loft in the north, the master bedroom with the balcony door.
	_shelf(Vector3(5.3, floor_y, -7.8), PI / 2, 1.8, 0.4, 2.0, 4, Color("3f352a"), 0.8, "boxes")
	_crate(Vector3(8.8, floor_y, -8.3), Vector3(1.1, 0.9, 0.9), Color("4f4636"))
	_crate(Vector3(12.2, floor_y, -8.3), Vector3(1.0, 0.9, 0.9), Color("4a4133"), 0.1)
	_crate(Vector3(12.2, floor_y + 0.92, -8.3), Vector3(0.7, 0.6, 0.7), Color("463d30"), -0.3)
	_crate(Vector3(6.2, floor_y, -3.52), Vector3(1.3, 0.9, 0.7), Color("3f3327"))
	_fixture("enamel", Vector3(9.0, 5.5, -6.0), 1.8, 7.5, 0.26, UPPER_TOP, true)
	_bed(Vector3(6.15, floor_y, 6.2), 0.0, Color("4d3a34"), 1.7)
	_farm_prop("wardrobe", Vector3(6.2, floor_y, -2.6), 0.0, 60.0, Vector3(1.1, 1, 1))
	_solid(Vector3(6.2, floor_y + 1.0, -2.6), Vector3(1.8, 2.0, 0.55))
	_prop("stone", Vector3(12.6, floor_y + 1.45, 5.1), Vector3(0.5, 2.9, 1.6), Color("504e4a"))
	_farm_prop("dresser", Vector3(8.8, floor_y, 8.55), PI)
	_solid(Vector3(8.8, floor_y + 0.5, 8.55), Vector3(1.2, 1.0, 0.5))
	_persian_rug(Vector3(9.5, floor_y, 3.4), Vector2(3.4, 2.6), "rug_red")
	_fixture("globe", Vector3(9.2, 5.45, 3.0), 2.1, 9.0, 0.14, UPPER_TOP, true)
	_dress_upper_floor()

# ---------------------------------------------------------------- lamps and furnishings

## Emissive cylinder (lamp shades seen lit, flames in glass). `inside` turns its faces
## inwards, so that a shade shows its lit inner side from below.
func _glow_cylinder(base: Vector3, bottom: float, top: float, height: float, color: Color, strength: float, sides: int = 14, basis: Basis = Basis.IDENTITY, inside: bool = false) -> void:
	var factor := pow(clampf(strength / 7.0, 0.0, 1.0), 1.0 / 2.2)
	var turn := basis * (Basis.from_scale(Vector3(-1, 1, 1)) if inside else Basis.IDENTITY)
	batch.cylinder(mats[glow_key], base, bottom, top, height, Color(color.r * factor, color.g * factor, color.b * factor), sides, turn, false)

func _glow_egg(center: Vector3, radii: Vector3, color: Color, strength: float) -> void:
	var factor := pow(clampf(strength / 7.0, 0.0, 1.0), 1.0 / 2.2)
	batch.ellipsoid(mats[glow_key], center, radii, Color(color.r * factor, color.g * factor, color.b * factor), Basis.IDENTITY, 14, 8)

## A short chain of links between two heights.
func _lamp_chain(x: float, z: float, y0: float, y1: float, color: Color) -> void:
	var links := maxi(2, int((y1 - y0) / 0.05))
	for i in range(links):
		var y := y0 + (i + 0.5) * (y1 - y0) / links
		batch.box(mats["chrome"], Vector3(x, y, z), Vector3(0.022, 0.05, 0.008), color, Basis(Vector3.UP, (i % 2) * PI / 2))

## A ceiling lamp of one of several kinds, lit as _bulb lights it (and rolling the same
## dice): "enamel" (a farmhouse pendant), "globe" (milk glass on a chain), "dome" (flat
## against the ceiling), "lantern", "drum" (a fabric shade), "candles" (a ring of candle
## bulbs, the dining room's), "tube" (a workshop's fluorescent strip).
func _fixture(style: String, pos: Vector3, energy: float, reach: float, flicker: float, ceiling: float = CEILING, shadows: bool = false) -> Light3D:
	var drop := ceiling - pos.y
	var brass := Color("7a5c2c")
	var iron := Color("1b1b1a")
	var warm := Color("ffcf8a")
	var light_at := pos
	match style:
		"enamel":
			batch.cylinder(mats["metal"], Vector3(pos.x, ceiling - 0.03, pos.z), 0.07, 0.07, 0.03, iron, 10)
			_part("plain", pos + Vector3(0, drop * 0.5 + 0.1, 0), Vector3(0.012, drop - 0.1, 0.012), Color("0c0c0c"))
			batch.cylinder(mats["metal"], pos + Vector3(0, 0.12, 0), 0.045, 0.04, 0.08, iron, 10)
			batch.cylinder(mats["paint"], pos + Vector3(0, -0.06, 0), 0.27, 0.05, 0.19, Color("2e4a3b"), 18)
			batch.cylinder(mats["metal"], pos + Vector3(0, -0.07, 0), 0.275, 0.275, 0.014, iron, 18)
			_glow_cylinder(pos + Vector3(0, -0.055, 0), 0.262, 0.047, 0.18, Color("ffeccc"), 2.6, 18, Basis.IDENTITY, true)
			_glow_ball(pos + Vector3(0, -0.02, 0), 0.055, warm, 6.0)
		"globe":
			batch.cylinder(mats["chrome"], Vector3(pos.x, ceiling - 0.04, pos.z), 0.09, 0.06, 0.04, brass, 12)
			_lamp_chain(pos.x, pos.z, pos.y + 0.22, ceiling - 0.04, brass)
			batch.cylinder(mats["chrome"], pos + Vector3(0, 0.14, 0), 0.07, 0.04, 0.08, brass, 12)
			_glow_egg(pos, Vector3(0.17, 0.16, 0.17), Color("ffd4a0"), 2.6)
		"dome":
			light_at = Vector3(pos.x, ceiling - 0.3, pos.z)
			batch.cylinder(mats["chrome"], Vector3(pos.x, ceiling - 0.045, pos.z), 0.27, 0.27, 0.03, brass, 18)
			_glow_egg(Vector3(pos.x, ceiling - 0.05, pos.z), Vector3(0.25, 0.12, 0.25), Color("ffd6a4"), 2.6)
			batch.ellipsoid(mats["chrome"], Vector3(pos.x, ceiling - 0.18, pos.z), Vector3(0.025, 0.03, 0.025), brass)
		"lantern":
			_lamp_chain(pos.x, pos.z, pos.y + 0.3, ceiling - 0.02, iron)
			batch.cylinder(mats["metal"], pos + Vector3(0, 0.17, 0), 0.17, 0.03, 0.14, iron, 4, Basis(Vector3.UP, PI / 4))
			batch.cylinder(mats["metal"], pos + Vector3(0, -0.22, 0), 0.13, 0.15, 0.04, iron, 4, Basis(Vector3.UP, PI / 4))
			for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var at: Vector2 = corner
				_part("metal", pos + Vector3(at.x * 0.095, -0.03, at.y * 0.095), Vector3(0.018, 0.38, 0.018), iron)
			for side in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				var face: Vector3 = side
				_part("glass", pos + face * 0.094 + Vector3(0, -0.03, 0), Vector3(0.18, 0.34, 0.18) * (Vector3.ONE - face.abs()) + face.abs() * 0.006, Color.WHITE)
			_glow_egg(pos + Vector3(0, -0.04, 0), Vector3(0.035, 0.07, 0.035), warm, 6.0)
		"drum":
			batch.cylinder(mats["metal"], Vector3(pos.x, ceiling - 0.03, pos.z), 0.06, 0.06, 0.03, iron, 10)
			_part("plain", pos + Vector3(0, drop * 0.5 + 0.12, 0), Vector3(0.01, drop - 0.12, 0.01), Color("0c0c0c"))
			_glow_cylinder(pos + Vector3(0, -0.12, 0), 0.28, 0.28, 0.26, Color("a8642e"), 0.9, 20)
			_glow_cylinder(pos + Vector3(0, -0.118, 0), 0.275, 0.275, 0.256, Color("ffbb70"), 2.2, 20, Basis.IDENTITY, true)
			for y in [-0.12, 0.14]:
				batch.cylinder(mats["chrome"], pos + Vector3(0, y - 0.006, 0), 0.284, 0.284, 0.012, brass, 20, Basis.IDENTITY, false)
			_glow_ball(pos + Vector3(0, -0.02, 0), 0.05, warm, 6.0)
		"candles":
			_lamp_chain(pos.x, pos.z, pos.y + 0.2, ceiling - 0.02, brass)
			batch.cylinder(mats["chrome"], pos + Vector3(0, -0.15, 0), 0.03, 0.05, 0.36, brass, 10)
			batch.ellipsoid(mats["chrome"], pos + Vector3(0, -0.17, 0), Vector3(0.07, 0.05, 0.07), brass)
			for i in range(6):
				var angle := TAU * i / 6.0
				var out := Vector3(cos(angle), 0, sin(angle))
				_beam(Transform3D.IDENTITY, "chrome", pos + Vector3(0, -0.1, 0), pos + out * 0.42 + Vector3(0, 0.0, 0), Vector2(0.018, 0.018), brass)
				var cup := pos + out * 0.42
				batch.cylinder(mats["chrome"], cup, 0.04, 0.05, 0.03, brass, 10)
				batch.cylinder(mats["plain"], cup + Vector3(0, 0.03, 0), 0.016, 0.016, 0.11, Color("d8d0b8"), 8)
				_glow_egg(cup + Vector3(0, 0.17, 0), Vector3(0.022, 0.04, 0.022), warm, 6.5)
		"tube":
			for x in [-0.5, 0.5]:
				_part("plain", Vector3(pos.x + x, (pos.y + ceiling) * 0.5 + 0.03, pos.z), Vector3(0.008, ceiling - pos.y - 0.06, 0.008), Color("0c0c0c"))
			_part("metal", pos + Vector3(0, 0.03, 0), Vector3(1.3, 0.05, 0.16), Color("4a4c4a"))
			_glow_box(pos + Vector3(0, -0.005, 0), Vector3(1.22, 0.035, 0.045), Color("e8f0ff"), 6.0)
	if shadows:
		return _light(light_at - Vector3(0, 0.1, 0), Color("ffbd75"), energy, reach, true, flicker, 0.6)
	_light(light_at + Vector3(0, 0.12, 0), Color("ffbd75"), energy * 0.4, minf(3.0, drop + 2.0), false, flicker, 0.2)
	return _spot(light_at - Vector3(0, 0.03, 0), Vector3.DOWN, Color("dfe8ff") if style == "tube" else Color("ffbd75"), energy * 1.3, reach, 82.0, flicker, 0.6)

## A brass wall lamp with a small fabric shade, its plate on the wall, looking along `out`.
func _brass_sconce(pos: Vector3, out: Vector3, energy: float) -> void:
	var brass := Color("7a5c2c")
	_part("chrome", pos - out * 0.01, Vector3(0.1, 0.18, 0.1) * (Vector3.ONE - out.abs()) + out.abs() * 0.02, brass)
	_beam(Transform3D.IDENTITY, "chrome", pos, pos + out * 0.17 + Vector3(0, 0.08, 0), Vector2(0.016, 0.016), brass)
	var shade := pos + out * 0.19 + Vector3(0, 0.1, 0)
	_glow_cylinder(shade, 0.09, 0.065, 0.14, Color("c47f42"), 1.3, 14)
	_glow_cylinder(shade + Vector3(0, 0.002, 0), 0.087, 0.063, 0.136, Color("ffc888"), 2.8, 14, Basis.IDENTITY, true)
	_light(shade + Vector3(0, 0.05, 0) + out * 0.08, Color("ffb46a"), energy, 4.2, false, 0.08, 0.0, 22.0)

## Standing lamp with a fabric shade.
func _floor_lamp(pos: Vector3, energy: float) -> void:
	var brass := Color("6e5228")
	batch.cylinder(mats["chrome"], pos, 0.17, 0.15, 0.03, brass, 16)
	batch.cylinder(mats["chrome"], pos + Vector3(0, 0.03, 0), 0.016, 0.014, 1.42, brass, 8)
	var shade := pos + Vector3(0, 1.38, 0)
	_glow_cylinder(shade, 0.26, 0.18, 0.3, Color("b87a44"), 1.3, 18)
	_glow_cylinder(shade + Vector3(0, 0.003, 0), 0.256, 0.177, 0.294, Color("ffc888"), 2.8, 18, Basis.IDENTITY, true)
	_light(shade + Vector3(0, 0.12, 0), Color("ffb066"), energy, 4.8, false, 0.06, 0.0, 22.0)

## Table lamp: a glazed foot and a cone shade.
func _table_lamp(pos: Vector3, foot: Color, energy: float) -> void:
	batch.ellipsoid(mats["chrome"], pos + Vector3(0, 0.1, 0), Vector3(0.075, 0.1, 0.075), foot, Basis.IDENTITY, 12, 8)
	batch.cylinder(mats["chrome"], pos + Vector3(0, 0.19, 0), 0.015, 0.012, 0.1, Color("6e5228"), 8)
	var shade := pos + Vector3(0, 0.24, 0)
	_glow_cylinder(shade, 0.16, 0.1, 0.17, Color("bf8248"), 1.4, 16)
	_glow_cylinder(shade + Vector3(0, 0.002, 0), 0.157, 0.098, 0.166, Color("ffc888"), 2.8, 16, Basis.IDENTITY, true)
	_light(shade + Vector3(0, 0.07, 0), Color("ffb066"), energy, 3.4, false, 0.06, 0.0, 22.0)

## Candles that burn on whatever happens to the farm's power.
func _candles(pos: Vector3, count: int, spread: float, energy: float = 0.7) -> void:
	var before := glow_key
	glow_key = "steady"
	for i in range(count):
		var angle := TAU * i / maxf(1.0, count) + random.randf_range(-0.4, 0.4)
		var at := pos + Vector3(cos(angle), 0, sin(angle)) * (spread if count > 1 else 0.0)
		var tall := random.randf_range(0.08, 0.2)
		batch.cylinder(mats["chrome"], at, 0.04, 0.035, 0.015, Color("6e5228"), 10)
		batch.cylinder(mats["plain"], at + Vector3(0, 0.015, 0), 0.017, 0.017, tall, Color("ddd5bd"), 8)
		_glow_egg(at + Vector3(0, tall + 0.04, 0), Vector3(0.012, 0.028, 0.012), Color("ffc06a"), 6.8)
	glow_key = before
	_light(pos + Vector3(0, 0.3, 0), Color("ff9b4a"), energy, 3.6, false, 0.32, 0.0, 22.0)
	flickers[flickers.size() - 1]["wired"] = false

## Paraffin lamp with a glass chimney, also off the farm's circuit.
func _oil_lamp(pos: Vector3, energy: float = 0.9) -> void:
	if use_models:
		_haven_model("vintage_oil_lamp", pos, random.randf() * TAU, 0.55, Basis.IDENTITY, {"vintage_oil_lamp_flame": [Color("ffb055"), 6.0, false], "vintage_oil_lamp_glass": [Color("ffcf8a"), 0.6, false]})
	else:
		var brass := Color("7a5c2c")
		batch.cylinder(mats["chrome"], pos, 0.08, 0.06, 0.03, brass, 12)
		batch.ellipsoid(mats["chrome"], pos + Vector3(0, 0.09, 0), Vector3(0.075, 0.065, 0.075), brass, Basis.IDENTITY, 12, 8)
		batch.cylinder(mats["chrome"], pos + Vector3(0, 0.15, 0), 0.035, 0.035, 0.03, brass, 10)
		batch.cylinder(mats["glass"], pos + Vector3(0, 0.18, 0), 0.04, 0.03, 0.2, Color.WHITE, 12)
		var before := glow_key
		glow_key = "steady"
		_glow_egg(pos + Vector3(0, 0.23, 0), Vector3(0.012, 0.03, 0.012), Color("ffbe6a"), 6.8)
		glow_key = before
	_light(pos + Vector3(0, 0.3, 0), Color("ffa04f"), energy, 4.4, false, 0.22, 0.0, 22.0)
	flickers[flickers.size() - 1]["wired"] = false

## Places a model from assets/models/polyhaven (its front is local +z, its foot at the
## origin). `glow` names surfaces that shine: material name -> [colour, energy, wired].
func _haven_model(id: String, pos: Vector3, yaw: float, size: float = 1.0, tilt: Basis = Basis.IDENTITY, glow: Dictionary = {}) -> Node3D:
	if not model_scenes.has(id):
		model_scenes[id] = load("res://assets/models/polyhaven/%s/%s_1k.gltf" % [id, id])
	var piece: Node3D = (model_scenes[id] as PackedScene).instantiate()
	piece.name = id
	piece.transform = Transform3D(Basis(Vector3.UP, yaw) * tilt * Basis.from_scale(Vector3.ONE * size), pos)
	for part in piece.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		for surface in range(mesh.mesh.get_surface_count()):
			var paint := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if paint == null:
				continue
			if not glow.has(paint.resource_name):
				if not model_paints.has(paint):
					var dim := paint.duplicate() as BaseMaterial3D
					dim.albedo_color = paint.albedo_color * MODEL_TINT
					model_paints[paint] = dim
				mesh.set_surface_override_material(surface, model_paints[paint])
				continue
			var lit: Array = glow[paint.resource_name]
			var own := paint.duplicate() as BaseMaterial3D
			own.emission_enabled = true
			own.emission = lit[0]
			own.emission_energy_multiplier = float(lit[1])
			if own.albedo_texture != null:
				own.emission_texture = own.albedo_texture
			mesh.set_surface_override_material(surface, own)
			if bool(lit[2]):
				lamp_glass.append([own, float(lit[1])])
	add_child(piece)
	return piece

## A rug with a picture on it (rug_red, rug_blue in assets/surfaces/farm), fringes at its
## ends. `size` is across (x) and along (z) before `yaw` turns it.
func _persian_rug(center: Vector3, size: Vector2, picture: String, yaw: float = 0.0) -> void:
	var rug := MeshInstance3D.new()
	rug.name = "Rug"
	var plane := PlaneMesh.new()
	plane.size = size
	rug.mesh = plane
	var weave := StandardMaterial3D.new()
	weave.albedo_texture = load("res://assets/surfaces/farm/%s_albedo.jpg" % picture)
	weave.normal_enabled = true
	weave.normal_texture = load("res://assets/surfaces/farm/%s_normal.jpg" % picture)
	weave.normal_scale = 0.8
	weave.roughness = 1.0
	weave.metallic_specular = 0.2
	# Old wool in a dim house: dark and dusty, never brighter than the boards around it.
	weave.albedo_color = Color(0.43, 0.4, 0.38)
	weave.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	rug.material_override = weave
	rug.position = center + Vector3(0, 0.03, 0)
	rug.rotation.y = yaw
	rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rug)
	var turn := Basis(Vector3.UP, yaw)
	for end in [-1.0, 1.0]:
		for k in range(int(size.y / 0.03)):
			var at := Vector3(-size.x * 0.5 * end - end * 0.045, 0.031, -size.y * 0.5 + (k + 0.5) * size.y / int(size.y / 0.03))
			batch.box(mats["plain"], center + turn * at, Vector3(0.09, 0.006, 0.012), Color("4e4636"), turn * Basis(Vector3.UP, (k % 3 - 1) * 0.12))

## A framed painting (painting_* in assets/surfaces/farm) on a wall facing `out`.
func _oil_painting(pos: Vector3, out: Vector3, size: Vector2, picture: String) -> void:
	var canvas := MeshInstance3D.new()
	canvas.name = "Painting"
	var quad := QuadMesh.new()
	quad.size = size
	canvas.mesh = quad
	var oil := StandardMaterial3D.new()
	oil.albedo_texture = load("res://assets/surfaces/farm/%s_albedo.jpg" % picture)
	oil.roughness = 0.55
	oil.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	canvas.material_override = oil
	canvas.transform = Transform3D(Basis.looking_at(-out, Vector3.UP), pos + out * 0.035)
	canvas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(canvas)
	var across := Vector3.UP.cross(out).normalized()
	var gilt := Color("6b5126")
	var depth := out.abs() * 0.05 + (Vector3.ONE - out.abs()) * 0.0
	for side in [-1.0, 1.0]:
		var flat: Vector3 = (Vector3.ONE - out.abs())
		_part("furniture_wood", pos + out * 0.03 + across * side * (size.x * 0.5 + 0.035), (across.abs() * 0.07 + Vector3.UP * (size.y + 0.14)) * flat + depth, gilt)
		_part("furniture_wood", pos + out * 0.03 + Vector3.UP * side * (size.y * 0.5 + 0.035), (across.abs() * (size.x + 0.14) + Vector3.UP * 0.07) * flat + depth, gilt)
	_part("plain", pos + out * 0.008, (across.abs() * size.x + Vector3.UP * size.y) * (Vector3.ONE - out.abs()) + out.abs() * 0.016, Color("1a140e"))

## Panels, drawers, handles, a cornice and a plinth on the front of a piece of furniture
## that is a plain box (`centre`, `size`) facing `out`. `layout`: "doors", "drawers",
## "chest" (drawers over doors), "kitchen" (a row of drawers over doors along a counter),
## "glass" (glazed doors with plates behind).
func _front(centre: Vector3, size: Vector3, out: Vector3, layout: String, color: Color) -> void:
	var along_x := absf(out.z) > 0.5
	var width := size.x if along_x else size.z
	var depth := size.z if along_x else size.x
	var across := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
	var face := centre + out * (depth * 0.5)
	var low := centre.y - size.y * 0.5
	var high := centre.y + size.y * 0.5
	var brass := Color("8a6a34")
	var panel := func(u0: float, u1: float, v0: float, v1: float, knob: Vector2, glazed: bool = false) -> void:
		var mid := face + across * ((u0 + u1) * 0.5) + Vector3(0, (v0 + v1) * 0.5 - centre.y, 0) + out * 0.008
		var extent := across * (u1 - u0 - 0.03) + Vector3(0, v1 - v0 - 0.03, 0) + out * 0.016
		_part("furniture_wood", mid, extent.abs(), color.lightened(0.12))
		if glazed:
			_part("plain", mid + out * 0.009, (across * (u1 - u0 - 0.13) + Vector3(0, v1 - v0 - 0.13, 0)).abs() + out.abs() * 0.004, Color("120e0b"))
			for k in range(3):
				var shelf_y := v0 + 0.12 + k * (v1 - v0 - 0.2) / 3.0
				for plate in range(2):
					var at := face + across * (u0 + (u1 - u0) * (0.3 + plate * 0.4)) + Vector3(0, shelf_y + 0.11 - centre.y, 0) + out * 0.004
					batch.cylinder(mats["chrome"], at, 0.095, 0.095, 0.008, Color("c9c3b0"), 14, Basis.looking_at(out, Vector3.UP) * Basis(Vector3.RIGHT, PI / 2))
			_part("glass", mid + out * 0.012, (across * (u1 - u0 - 0.12) + Vector3(0, v1 - v0 - 0.12, 0)).abs() + out.abs() * 0.004, Color.WHITE)
		else:
			_part("furniture_wood", mid + out * 0.009, (across * (u1 - u0 - 0.12) + Vector3(0, v1 - v0 - 0.12, 0)).abs() + out.abs() * 0.006, color.darkened(0.08))
		var at := face + across * (u0 + (u1 - u0) * knob.x) + Vector3(0, v0 + (v1 - v0) * knob.y - centre.y, 0) + out * 0.03
		batch.ellipsoid(mats["chrome"], at, Vector3(0.018, 0.018, 0.018), brass, Basis.IDENTITY, 8, 5)
	var u_left := -width * 0.5
	var u_right := width * 0.5
	match layout:
		"doors", "glass":
			var leaves := 2 if width > 0.7 else 1
			for i in range(leaves):
				var u0 := u_left + i * width / leaves
				panel.call(u0, u0 + width / leaves, low + 0.1, high - 0.06, Vector2(0.88 if i == 0 and leaves == 2 else 0.12, 0.5), layout == "glass")
		"drawers":
			var count := clampi(int(size.y / 0.25), 2, 5)
			for i in range(count):
				var v0 := low + 0.1 + i * (size.y - 0.16) / count
				panel.call(u_left, u_right, v0, v0 + (size.y - 0.16) / count, Vector2(0.5, 0.5))
		"chest":
			var split := low + size.y * 0.62
			for i in range(2):
				panel.call(u_left + i * width * 0.5, u_left + (i + 1) * width * 0.5, split, high - 0.05, Vector2(0.5, 0.55))
			panel.call(u_left, 0.0, low + 0.1, split, Vector2(0.85, 0.5))
			panel.call(0.0, u_right, low + 0.1, split, Vector2(0.15, 0.5))
		"kitchen":
			var bays := maxi(1, roundi(width / 0.6))
			for i in range(bays):
				var u0 := u_left + i * width / bays
				var u1 := u0 + width / bays
				panel.call(u0, u1, high - 0.2, high - 0.02, Vector2(0.5, 0.5))
				panel.call(u0, u1, low + 0.1, high - 0.2, Vector2(0.85 if i % 2 == 0 else 0.15, 0.82))
	# Cornice and plinth.
	_part("furniture_wood", Vector3(centre.x, high + 0.025, centre.z) + out * 0.015, (across * (width + 0.05) + Vector3(0, 0.05, 0)).abs() + out.abs() * (depth + 0.03), color.darkened(0.15))
	_part("furniture_wood", Vector3(centre.x, low + 0.045, centre.z) + out * 0.012, (across * (width + 0.01) + Vector3(0, 0.09, 0)).abs() + out.abs() * (depth + 0.024), color.darkened(0.3))

## Small bedside cupboard with a drawer.
func _nightstand(pos: Vector3, out: Vector3, color: Color) -> float:
	if use_models:
		_haven_model("painted_wooden_nightstand", pos, atan2(out.x, out.z))
		_solid(pos + Vector3(0, 0.31, 0), Vector3(0.5, 0.62, 0.5), true)
		return 0.62
	var size := Vector3(0.45, 0.55, 0.4) if absf(out.z) > 0.5 else Vector3(0.4, 0.55, 0.45)
	_part("furniture_wood", pos + Vector3(0, size.y * 0.5, 0), size, color)
	_front(pos + Vector3(0, size.y * 0.5, 0), size, out, "drawers", color)
	_solid(pos + Vector3(0, size.y * 0.5, 0), size, true)
	return size.y

## What makes the rooms of the ground floor lived in: lamps on the walls and tables,
## candles that burn through a blackout, fronts on the cupboards, pictures, a kitchen with
## its pots, the trophy over the fire. All of it rolls dice of its own.
func _dress_ground_floor() -> void:
	_chunk("HouseLow")
	_own_dice(30711)
	var wood := Color("3f3327")
	# Hall: sconces beside a painting over the bench, a coat rack, the door mat.
	_oil_painting(Vector3(-4.91, 1.95, 7.2), Vector3(1, 0, 0), Vector2(1.15, 0.85), "painting_lake")
	_brass_sconce(Vector3(-4.91, 1.95, 6.25), Vector3(1, 0, 0), 0.8)
	_brass_sconce(Vector3(-4.91, 1.95, 8.15), Vector3(1, 0, 0), 0.8)
	_brass_sconce(Vector3(4.91, 1.95, 6.3), Vector3(-1, 0, 0), 0.8)
	_front(Vector3(-4.62, 0.24, 7.2), Vector3(0.5, 0.48, 2.0), Vector3(1, 0, 0), "drawers", Color("43372b"))
	var rack := Vector3(-2.35, 0, 8.55)
	_farm_prop("coatrack", rack, PI * 0.75)
	_part("cloth", Vector3(0, 0.022, 8.45), Vector3(1.5, 0.014, 0.75), Color("5e4a2e"))
	# Lounge: a standing lamp by the sofa, a lamp on the chest, things on the mantel,
	# antlers over it, a painting, a basket of logs, a candle on the piano.
	_floor_lamp(Vector3(8.75, 0, 3.55), 1.1)
	_table_lamp(Vector3(8.8, 0.54, 8.45), Color("4a5a52"), 0.9)
	_candles(Vector3(12.1, 1.49, 4.3), 1, 0.0, 0.5)
	_candles(Vector3(12.1, 1.49, 5.95), 2, 0.07, 0.5)
	_part("furniture_wood", Vector3(12.12, 1.6, 5.1), Vector3(0.12, 0.22, 0.3), Color("2a1f17"))
	_part("plain", Vector3(12.055, 1.62, 5.1), Vector3(0.005, 0.12, 0.12), Color("c9c1a6"))
	_haven_model("bull_head", Vector3(12.15 - 0.17 * 1.5, 2.05, 5.1), -PI / 2, 1.5)
	# A rocking chair by the fire with a small table beside the armchair.
	_haven_model("Rockingchair_01", Vector3(12.15, 0, 2.75), -0.64)
	_solid(Vector3(12.15, 0.5, 2.75), Vector3(0.7, 1.0, 0.8), true, -0.64)
	_haven_model("WoodenTable_02", Vector3(10.78, 0, 8.3), 0.4, 1.25)
	_candles(Vector3(10.78, 0.525, 8.3), 1, 0.0, 0.35)
	_oil_painting(Vector3(11.5, 1.9, -2.91), Vector3(0, 0, 1), Vector2(1.3, 0.95), "painting_moon")
	batch.cylinder(mats["straw"], Vector3(12.35, 0, 6.85), 0.26, 0.3, 0.38, Color("5b4d2c"), 14)
	for k in range(4):
		batch.cylinder(mats["plank_v"], Vector3(12.25 + k * 0.06, 0.38, 6.75 + (k % 2) * 0.12), 0.055, 0.05, 0.5, Color("3b2f24"), 7, Basis(Vector3.BACK, PI / 2) * Basis(Vector3.RIGHT, 0.2 * k))
	_candles(Vector3(5.32, 1.455, -0.3), 3, 0.06, 0.5)
	# Kitchen: drawers and doors along the counter, wall cupboards, burners and a kettle
	# on the stove, the tap, a rack of pans over the island, a paraffin lamp.
	_front(Vector3(-9.845, 0.45, -8.53), Vector3(5.71, 0.9, 0.62), Vector3(0, 0, 1), "kitchen", Color("4a4233"))
	for x in [-11.95, -8.5]:
		_front(Vector3(x, 2.4, -8.68), Vector3(1.3, 0.7, 0.34), Vector3(0, 0, 1), "doors", Color("463e30"))
	batch.cylinder(mats["chrome"], Vector3(-6.76, 0.975, -8.38), 0.1, 0.11, 0.17, Color("3a3d3c"), 14)
	_beam(Transform3D.IDENTITY, "chrome", Vector3(-6.66, 1.075, -8.38), Vector3(-6.56, 1.135, -8.38), Vector2(0.02, 0.02), Color("3a3d3c"))
	_haven_model("pot_enamel_01", Vector3(-6.4, 0.975, -8.64), 0.6, 1.25)
	_beam(Transform3D.IDENTITY, "chrome", Vector3(-10.2, 0.96, -8.74), Vector3(-10.2, 1.22, -8.74), Vector2(0.025, 0.025), Color("9a9c98"))
	_beam(Transform3D.IDENTITY, "chrome", Vector3(-10.2, 1.22, -8.74), Vector3(-10.2, 1.2, -8.54), Vector2(0.022, 0.022), Color("9a9c98"))
	var rail := Vector3(-8.8, 2.25, -5.0)
	_part("furniture_wood", rail, Vector3(1.6, 0.06, 0.06), Color("2c2119"))
	for x in [-0.75, 0.75]:
		_part("plain", rail + Vector3(x, 0.42, 0), Vector3(0.01, 0.8, 0.01), Color("0c0c0c"))
	for k in range(5):
		var hook := rail + Vector3(-0.6 + k * 0.3, -0.05, 0)
		_part("metal", hook + Vector3(0, -0.04, 0), Vector3(0.008, 0.08, 0.008), Color("1b1b1a"))
		var radius := random.randf_range(0.1, 0.16)
		var pan := hook + Vector3(0, -0.12 - radius, 0)
		batch.cylinder(mats["chrome"], pan, radius, radius, 0.05, Color("3a3532") if k % 2 == 0 else Color("6a4a2c"), 14, Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, 0.0))
		_part("metal", hook + Vector3(0, -0.1, 0.0), Vector3(0.02, 0.12, 0.02), Color("1b1b1a"))
	_oil_lamp(Vector3(-9.35, 0.96, -4.85), 0.9)
	for k in range(3):
		batch.cylinder(mats["chrome"], Vector3(-6.45 + k * 0.17, 0.76, -1.75 - k * 0.08), 0.04, 0.035, 0.09, Color("b8b2a0"), 10)
	batch.cylinder(mats["chrome"], Vector3(-6.1, 0.76, -2.05), 0.13, 0.13, 0.015, Color("c9c3b0"), 14)
	batch.ellipsoid(mats["plain"], Vector3(-6.1, 0.82, -2.05), Vector3(0.11, 0.05, 0.07), Color("8a6a3e"))
	# Dining room: the blue rug, candles down the table, sconces and a painting over the
	# sideboard.
	_candles(Vector3(-9.4, 0.78, 4.0), 3, 0.08, 0.55)
	_candles(Vector3(-9.4, 0.78, 5.3), 2, 0.07, 0.45)
	_oil_painting(Vector3(-12.85, 1.85, 4.0), Vector3(1, 0, 0), Vector2(1.2, 0.85), "painting_storm")
	_brass_sconce(Vector3(-12.85, 1.95, 3.05), Vector3(1, 0, 0), 0.7)
	_brass_sconce(Vector3(-12.85, 1.95, 4.95), Vector3(1, 0, 0), 0.7)
	# Henry's own finds (v0.98): the bobblehead by the radio, the wizard on the kitchen
	# island, the sewn doll on the sofa, the architect's book against the wall on the piano.
	_farm_prop("bobblehead", Vector3(-4.28, 0.84, -0.42), PI / 2 - 0.25, 24.0)
	_farm_prop("wizard", Vector3(-8.75, 0.96, -4.72), 0.45, 24.0)
	_farm_prop("doll", Vector3(10.42, 0.47, 2.0), 0.12, 24.0)
	_farm_prop("architect", Vector3(5.27, 1.452, -1.1), PI / 2 - 0.12, 24.0).rotate_object_local(Vector3.RIGHT, -0.16)
	_shared_dice()

func _dress_upper_floor() -> void:
	_chunk("HouseUp")
	_own_dice(30713)
	var floor_y := STOREY
	var wood := Color("3f3327")
	# North-west bedroom: a nightstand with its lamp.
	var top := _nightstand(Vector3(-12.55, floor_y, -2.55), Vector3(1, 0, 0), wood)
	_table_lamp(Vector3(-12.55, floor_y + top, -2.55), Color("6a3a2a"), 0.8)
	_candles(Vector3(-12.5, floor_y + 1.0, -3.6), 1, 0.0, 0.35)
	# Dormitory: a nightstand between the beds, candles on the writing table.
	top = _nightstand(Vector3(-12.55, floor_y, 0.85), Vector3(1, 0, 0), wood)
	_oil_lamp(Vector3(-12.55, floor_y + top, 0.85), 0.7)
	_candles(Vector3(-5.9, floor_y + 0.76, 8.35), 2, 0.06, 0.45)
	# Master bedroom: nightstands with lamps, a painting over the bed, an armchair in the
	# corner.
	for z in [5.05, 7.35]:
		top = _nightstand(Vector3(5.36, floor_y, z), Vector3(1, 0, 0), wood)
		_table_lamp(Vector3(5.36, floor_y + top, z), Color("c8bfa6"), 0.7)
	_oil_painting(Vector3(5.09, floor_y + 1.75, 6.2), Vector3(1, 0, 0), Vector2(1.05, 0.72), "painting_lake")
	_ghost(func() -> void: _sofa(Vector3(11.75, floor_y, 7.85), -2.3, Color("4a3a30"), 1.0))
	_haven_model("ArmChair_01", Vector3(11.75, floor_y, 7.85), -2.3)
	_candles(Vector3(8.4, floor_y + 1.0, 8.6), 2, 0.05, 0.35)
	# Henry's purple monster on the dresser.
	_farm_prop("purple", Vector3(9.08, floor_y + 1.0, 8.58), PI - 0.2, 24.0)
	_shared_dice()

## The workshop beside the workbench: tools on the board, a vise, a strip light, gas
## bottles, shelving, oil on the floor and a chain hoist over the open engine.
func _dress_garage() -> void:
	_chunk("Garage")
	_own_dice(30717)
	var iron := Color("1b1b1a")
	# Tools on the board behind the bench.
	var board := -25.86
	var handle := Color("5a3a22")
	_part("furniture_wood", Vector3(-31.25, 1.82, board), Vector3(0.03, 0.26, 0.02), handle, Vector3(0, 0, 8))
	_part("metal", Vector3(-31.23, 1.97, board + 0.005), Vector3(0.14, 0.05, 0.03), iron, Vector3(0, 0, 8))
	for k in range(3):
		_part("chrome", Vector3(-30.95 + k * 0.08, 1.7 - k * 0.04, board), Vector3(0.025, 0.24 + k * 0.05, 0.01), Color("8e918f"))
		batch.cylinder(mats["chrome"], Vector3(-30.95 + k * 0.08, 1.83 + k * 0.0, board), 0.025, 0.025, 0.01, Color("8e918f"), 10, Basis(Vector3.RIGHT, PI / 2))
	_part("chrome", Vector3(-30.45, 1.6, board), Vector3(0.36, 0.14, 0.006), Color("9a9c98"), Vector3(0, 0, -4))
	_part("furniture_wood", Vector3(-30.22, 1.62, board), Vector3(0.1, 0.12, 0.03), handle)
	for k in range(4):
		batch.cylinder(mats["chrome"], Vector3(-30.15 + k * 0.06, 1.9, board), 0.006, 0.006, 0.12, Color("8e918f"), 6)
		batch.cylinder(mats["plain"], Vector3(-30.15 + k * 0.06, 2.02, board), 0.014, 0.012, 0.1, [Color("7a1e14"), Color("2c4a7a"), Color("c99a1c"), Color("2a2a28")][k], 8)
	# Vise and clutter on the bench, a strip light over it.
	_haven_model("bench_vice_01", Vector3(-27.98, 0.98 + 0.09, -25.45), PI / 2)
	_haven_model("metal_tool_chest", Vector3(-30.6, 0, -25.55), 0.0)
	_solid(Vector3(-30.6, 0.33, -25.55), Vector3(0.7, 0.66, 0.42))
	batch.cylinder(mats["paint"], Vector3(-28.9, 0.98, -25.6), 0.06, 0.06, 0.12, Color("6a5a2a"), 10)
	batch.cylinder(mats["paint"], Vector3(-28.75, 0.98, -25.7), 0.05, 0.05, 0.09, Color("3a5a3a"), 10)
	_part("cloth", Vector3(-29.15, 0.995, -25.35), Vector3(0.3, 0.02, 0.22), Color("6a4a3a"), Vector3(0, 25, 0))
	_fixture("tube", Vector3(-28.6, 2.55, -25.35), 1.0, 5.5, 0.12, 3.05)
	# Gas bottles on a little cart by the barrels.
	for k in range(2):
		var bottle := Vector3(-27.3 - k * 0.27, 0.06, -25.62)
		batch.cylinder(mats["paint"], bottle, 0.12, 0.12, 1.18, [Color("2a3a2c"), Color("6a2a20")][k], 14)
		batch.ellipsoid(mats["paint"], bottle + Vector3(0, 1.18, 0), Vector3(0.12, 0.07, 0.12), [Color("2a3a2c"), Color("6a2a20")][k])
		batch.cylinder(mats["chrome"], bottle + Vector3(0, 1.22, 0), 0.03, 0.03, 0.1, Color("8a6a34"), 8)
	_part("metal", Vector3(-27.43, 0.04, -25.6), Vector3(0.62, 0.04, 0.32), iron)
	_hose(Vector3(-27.3, 1.38, -25.62), Vector3(-27.9, 0.99, -25.4), 0.012, Color("2a1a14"), 0.35)
	_hose(Vector3(-27.57, 1.38, -25.62), Vector3(-27.85, 0.99, -25.5), 0.012, Color("142a14"), 0.3)
	# Shelving by the front with cans and boxes; jerrycans and a battery.
	_ghost(func() -> void: _shelf(Vector3(-26.32, 0, -20.3), -PI / 2, 1.6, 0.42, 2.0, 4, Color("3a3a36"), 0.95))
	_haven_model("steel_frame_shelves_01", Vector3(-26.32, 0, -20.3), -PI / 2, 0.1)
	for k in range(3):
		_haven_model("metal_jerrycan_green", Vector3(-26.32, 0, -24.15 + k * 0.24), -PI / 2 + random.randf_range(-0.15, 0.15))
	_solid(Vector3(-26.32, 0.25, -23.9), Vector3(0.4, 0.5, 0.75))
	_haven_model("sledgehammer_01", Vector3(-26.2, 0.74, -19.45), 0.3, 1.0, Basis(Vector3.BACK, -0.18))
	_haven_model("Barrel_02", Vector3(-27.1, 0, -24.5), 0.8)
	_solid(Vector3(-27.1, 0.44, -24.5), Vector3(0.5, 0.88, 0.5))
	_part("plain", Vector3(-27.1, 0.11, -23.2), Vector3(0.32, 0.22, 0.18), Color("141414"))
	for x in [-27.2, -27.0]:
		batch.cylinder(mats["chrome"], Vector3(x, 0.22, -23.2), 0.015, 0.015, 0.02, Color("8a6a34"), 8)
	# Oil on the floor under the engine, a creeper beside the truck, a chain hoist.
	batch.ellipsoid(mats["chrome"], Vector3(-34.6, 0.021, -21.2), Vector3(0.55, 0.003, 0.32), Color("0b0b0a"), Basis(Vector3.UP, 0.4), 14, 3)
	batch.ellipsoid(mats["chrome"], Vector3(-34.2, 0.022, -21.75), Vector3(0.2, 0.003, 0.14), Color("0b0b0a"), Basis(Vector3.UP, 1.1), 10, 3)
	var creeper := Transform3D(Basis(Vector3.UP, 0.3), Vector3(-33.1, 0, -22.4))
	_placed(creeper, "furniture_wood", Vector3(0, 0.09, 0), Vector3(0.45, 0.03, 1.0), Color("6a2a20"))
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at: Vector2 = corner
		batch.ellipsoid(mats["rubber"], creeper * Vector3(at.x * 0.18, 0.035, at.y * 0.42), Vector3(0.035, 0.035, 0.035), Color("161616"))
	_part("chrome", Vector3(-34.5, 3.05 - 0.6, -21.2), Vector3(0.012, 1.2, 0.012), Color("4a4c4a"))
	_part("metal", Vector3(-34.5, 2.4, -21.2), Vector3(0.18, 0.22, 0.12), Color("6a5a1a"))
	_lamp_chain(-34.42, -21.2, 1.75, 2.3, Color("4a4c4a"))
	_beam(Transform3D.IDENTITY, "metal", Vector3(-34.42, 1.75, -21.2), Vector3(-34.42, 1.66, -21.12), Vector2(0.025, 0.025), iron)
	_shared_dice()

## Inside the barn: a lantern, the wheelbarrow, milk cans, feed sacks, tack on the
## stalls, tools against the posts, loose hay; outside a hay hoist under the gable.
func _dress_barn() -> void:
	_chunk("Barn")
	_own_dice(30719)
	var iron := Color("1b1b1a")
	var timber := Color("2f2820")
	_fixture("lantern", Vector3(27.15, 2.2, -20.13), 0.9, 6.0, 0.25, 2.62)
	_farm_prop("barrow", Vector3(26.0, 0, -17.4), 0.5 + PI)
	for k in range(3):
		var can := Vector3([26.62, 27.02, 26.78][k], 0, [-27.45, -27.3, -26.98][k] + 0.2)
		_farm_prop("milkcan", can, k * 2.1)
	_solid(Vector3(26.8, 0.3, -27.0), Vector3(0.75, 0.6, 0.75))
	for k in range(5):
		# (The old sacks' dice.)
		_vary(Color("7a6a4a"), 0.04)
		random.randf_range(-0.3, 0.3)
	_farm_prop("sacks", Vector3(26.4, 0, -24.6), PI / 2)
	_solid(Vector3(26.3, 0.35, -24.6), Vector3(0.6, 0.7, 1.2))
	# Tack hung on the stalls, buckets, a pitchfork and a rake against the posts.
	_farm_prop("saddle", Vector3(32.4, 0.85, -20.0), 0.0)
	for k in range(3):
		_part("cloth", Vector3(31.13, 2.0 - k * 0.12, -16.1 + k * 0.03), Vector3(0.02, 0.06, 0.5 - k * 0.1), Color("2a1a12"))
	for spot in [Vector3(34.5, 0, -17.3), Vector3(34.4, 0, -25.0), Vector3(34.6, 0, -13.4)]:
		_haven_model("wooden_bucket_01", spot, random.randf() * TAU, 0.85)
	for k in range(3):
		_haven_model("wooden_crate_01", Vector3(26.25, k * 0.35, -23.55), PI / 2 + random.randf_range(-0.08, 0.08))
	_solid(Vector3(26.25, 0.52, -23.55), Vector3(0.45, 1.05, 0.85))
	_haven_model("sledgehammer_01", Vector3(27.13, 0.74, -16.12), -0.3, 1.0, Basis(Vector3.RIGHT, 0.16))
	for tool in [[Vector3(27.15, 0, -23.75), "fork"], [Vector3(30.85, 0, -16.25), "rake"]]:
		var foot: Vector3 = tool[0]
		var top := foot + Vector3(0.05, 1.55, 0.18)
		_beam(Transform3D.IDENTITY, "furniture_wood", foot + Vector3(0, 0.3, 0), top, Vector2(0.03, 0.03), Color("6a5236"))
		var head := foot + Vector3(-0.01, 0.3, -0.03)
		_part("metal", head, Vector3(0.28 if tool[1] == "rake" else 0.2, 0.03, 0.03), iron)
		for k in range(4 if tool[1] == "fork" else 8):
			var x := -0.09 + k * (0.06 if tool[1] == "fork" else 0.035)
			_beam(Transform3D.IDENTITY, "metal", head + Vector3(x, 0, 0), head + Vector3(x, -0.28 if tool[1] == "fork" else -0.08, -0.02), Vector2(0.01, 0.01), iron)
	for k in range(14):
		var at := Vector3(random.randf_range(27.2, 30.8), 0.02, random.randf_range(-27.5, -12.6))
		batch.ellipsoid(mats["straw"], at, Vector3(random.randf_range(0.2, 0.6), 0.04, random.randf_range(0.15, 0.45)), _vary(Color("5b4d2c"), 0.04), Basis(Vector3.UP, random.randf() * TAU), 9, 4)
	for k in range(6):
		var at := Vector3(31.1, 2.83, random.randf_range(-27.0, -13.0))
		batch.ellipsoid(mats["straw"], at, Vector3(0.12, random.randf_range(0.12, 0.28), random.randf_range(0.3, 0.6)), _vary(Color("5b4d2c"), 0.04), Basis.IDENTITY, 9, 5)
	# Hay hoist under the south gable: the beam, a pulley, a rope with its hook, the loft door.
	var z1 := BARN.end.y
	_part("plank_v", Vector3(29.0, 6.75, z1 + 0.6), Vector3(0.2, 0.2, 1.4), timber)
	batch.cylinder(mats["metal"], Vector3(28.96, 6.5, z1 + 1.15), 0.12, 0.12, 0.08, iron, 14, Basis(Vector3.BACK, -PI / 2))
	_part("plain", Vector3(29.0, 5.45, z1 + 1.27), Vector3(0.025, 2.1, 0.025), Color("6a5a3e"))
	_beam(Transform3D.IDENTITY, "metal", Vector3(29.0, 4.4, z1 + 1.27), Vector3(29.0, 4.28, z1 + 1.2), Vector2(0.03, 0.03), iron)
	_part("plank_v", Vector3(29.0, 5.3, z1 + 0.09), Vector3(1.4, 1.5, 0.05), Color("2f201b"))
	for tilt in [-45.0, 45.0]:
		_part("siding", Vector3(29.0, 5.3, z1 + 0.125), Vector3(1.9, 0.12, 0.03), Color("493a31"), Vector3(0, 0, tilt))
	_shared_dice()

## Guest cabin: a fire in the stove, the kettle on it, logs beside it, candles on the table.
func _dress_guest() -> void:
	_chunk("Guest")
	_own_dice(30723)
	var stove := Vector3(-26.6, 0, 20.6)
	var before := glow_key
	glow_key = "steady"
	_glow_box(stove + Vector3(-0.213, 0.575, 0), Vector3(0.004, 0.2, 0.34), Color("ff7a2a"), 4.2)
	glow_key = before
	for k in range(4):
		_part("metal", stove + Vector3(-0.219, 0.575, -0.12 + k * 0.08), Vector3(0.008, 0.21, 0.012), Color("161514"))
	_light(stove + Vector3(-0.6, 0.55, 0), Color("ff8a3a"), 1.3, 4.2, false, 0.35, 0.0, 22.0)
	flickers[flickers.size() - 1]["wired"] = false
	batch.cylinder(mats["chrome"], stove + Vector3(-0.1, 0.87, 0.12), 0.1, 0.08, 0.16, Color("3a3d3c"), 14)
	_beam(Transform3D.IDENTITY, "chrome", stove + Vector3(-0.19, 0.97, 0.12), stove + Vector3(-0.28, 1.03, 0.12), Vector2(0.02, 0.02), Color("3a3d3c"))
	for k in range(5):
		batch.cylinder(mats["plank_v"], stove + Vector3(-0.2, 0.06 + int(k / 3) * 0.11, 0.55 + (k % 3) * 0.12), 0.055, 0.05, 0.55, Color("3b2f24"), 7, Basis(Vector3.BACK, PI / 2))
	_candles(Vector3(-30.2, 0.76, 22.6), 2, 0.06, 0.5)
	_shared_dice()

## Tool shed: tools on the wall, a ladder, paint tins.
func _dress_shed() -> void:
	_chunk("Shed")
	_own_dice(30729)
	var iron := Color("1b1b1a")
	var wall := SHED.position.x + 0.07
	_beam(Transform3D.IDENTITY, "furniture_wood", Vector3(wall, 0.9, 22.5), Vector3(wall, 1.6, 22.5), Vector2(0.03, 0.03), Color("6a5236"))
	_part("metal", Vector3(wall, 1.62, 22.5), Vector3(0.02, 0.12, 0.2), iron)
	_part("chrome", Vector3(wall + 0.01, 1.4, 24.85), Vector3(0.006, 0.18, 0.5), Color("8e918f"))
	_part("furniture_wood", Vector3(wall + 0.02, 1.4, 25.15), Vector3(0.03, 0.12, 0.1), Color("5a3a22"))
	batch.cylinder(mats["cloth"], Vector3(wall + 0.06, 1.15, 22.95), 0.14, 0.14, 0.06, Color("7a6a4a"), 12, Basis(Vector3.BACK, PI / 2))
	for side in [-1.0, 1.0]:
		_beam(Transform3D.IDENTITY, "furniture_wood", Vector3(29.25, 0, 22.4 + side * 0.2), Vector3(29.4, 2.1, 22.45 + side * 0.2), Vector2(0.05, 0.03), Color("4a3a2a"))
	for k in range(6):
		_part("furniture_wood", Vector3(29.27 + k * 0.022, 0.3 + k * 0.32, 22.45), Vector3(0.03, 0.03, 0.4), Color("4a3a2a"))
	for k in range(3):
		batch.cylinder(mats["paint"], Vector3(25.45 + k * 0.22, 0, 22.35), 0.09, 0.09, 0.2, [Color("6a6a5a"), Color("3a4a6a"), Color("6a2a20")][k], 12)
	_shared_dice()

# ---------------------------------------------------------------- stations

## The look of the counters that sell first aid and ammunition (made with
## tools/blender_shop_prop.py: the middle of their foot at the origin, their front +z):
## the table, and what stands on it.
const SHOP_TABLE := "res://assets/models/shop/shop_table.glb"
const SHOP_GOODS := {"health": "res://assets/models/shop/shop_medkit.glb", "ammo": "res://assets/models/shop/shop_ammo.glb"}
## The table's size: deep (local x of a station), high, wide (local z).
const SHOP_TABLE_SIZE := Vector3(0.78, 0.9, 1.55)

## A model of the counters in the frame of a station (whose front is local +x): its foot
## on `local`, turned by `turn` from looking out of the front.
func _shop_model(path: String, frame: Transform3D, local: Vector3, turn: float = 0.0) -> Node3D:
	if not model_scenes.has(path):
		model_scenes[path] = load(path)
	var piece: Node3D = (model_scenes[path] as PackedScene).instantiate()
	piece.name = path.get_file().get_basename()
	piece.transform = Transform3D(frame.basis * Basis(Vector3.UP, PI / 2 + turn), frame * local)
	for part in piece.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		mesh.visibility_range_end = 70.0
		mesh.visibility_range_end_margin = 6.0
	add_child(piece)
	return piece

## Supply counter whose front faces local +x.
func _station(kind: String, title: String, detail: String, pos: Vector3, yaw: float, color: Color) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	if SHOP_GOODS.has(kind) and ResourceLoader.exists(SHOP_TABLE) and ResourceLoader.exists(str(SHOP_GOODS[kind])):
		_shop_station(kind, title, detail, pos, yaw, color, frame)
		return
	_placed(frame, "siding", Vector3(0, 0.46, 0), Vector3(0.78, 0.92, 1.45), Color("38443c"))
	_placed(frame, "siding", Vector3(0.02, 0.95, 0), Vector3(0.86, 0.06, 1.55), Color("6b5a43"))
	_glow_box(frame * Vector3(0.4, 0.78, 0), Vector3(0.02, 0.05, 1.25), color, 1.8, frame.basis)
	var label := lettering(title + "\n" + detail + " ◈", frame * Vector3(0.1, 1.85, 0), 30, color)
	label.rotation.y = yaw + PI / 2
	match kind:
		"health":
			_placed(frame, "plain", Vector3(0, 1.2, 0), Vector3(0.45, 0.44, 0.66), Color("b9b8a0"))
			_placed(frame, "plain", Vector3(0.235, 1.2, 0), Vector3(0.02, 0.09, 0.3), Color("a3392c"))
			_placed(frame, "plain", Vector3(0.236, 1.2, 0), Vector3(0.02, 0.3, 0.09), Color("a3392c"))
		"ammo":
			for i in range(3):
				_placed(frame, "metal", Vector3(0, 1.1, -0.45 + i * 0.45), Vector3(0.5, 0.24, 0.32), _vary(Color("4e5a3c"), 0.03))
		_:
			_placed(frame, "metal", Vector3(0, 1.08, 0.35), Vector3(0.3, 0.2, 0.36), Color("3a3d40"))
			_placed(frame, "metal", Vector3(0.1, 1.02, -0.3), Vector3(0.08, 0.06, 0.5), Color("7d7f7c"))
	_solid(pos + Vector3(0, 0.46, 0), Vector3(0.78, 0.92, 1.45), true, yaw)
	stations.append({"kind": kind, "title": title, "detail": detail, "pos": pos, "color": color, "label": label})

## First aid or ammunition: the sci-fi table, its light bar in the station's colour, and on it the medkit or two ammunition crates.
func _shop_station(kind: String, title: String, detail: String, pos: Vector3, yaw: float, color: Color, frame: Transform3D) -> void:
	var size := SHOP_TABLE_SIZE
	_shop_model(SHOP_TABLE, frame, Vector3.ZERO)
	# (Over the light bar of the table's front, which then shines in the station's colour.)
	_glow_box(frame * Vector3(size.x * 0.5 - 0.02, 0.66, 0), Vector3(0.05, 0.035, 1.1), color, 1.8, frame.basis)
	var label := lettering(title + "\n" + detail + " ◈", frame * Vector3(0.1, 1.85, 0), 30, color)
	label.rotation.y = yaw + PI / 2
	var goods := str(SHOP_GOODS[kind])
	if kind == "ammo":
		# (The three draws the old crates took of the dice, so that what follows is placed as before.)
		var turns := [random.randf_range(-0.12, 0.12), random.randf_range(-0.12, 0.12), random.randf()]
		_shop_model(goods, frame, Vector3(0.02, size.y, -0.36), float(turns[0]))
		_shop_model(goods, frame, Vector3(-0.02, size.y, 0.36), float(turns[1]))
	else:
		_shop_model(goods, frame, Vector3(0.04, size.y, 0), -0.12)
	_solid(pos + Vector3(0, size.y * 0.5, 0), size, true, yaw)
	stations.append({"kind": kind, "title": title, "detail": detail, "pos": pos, "color": color, "label": label})

## A second ammunition cabinet in the house, up in the store loft: whoever holds the upper
## floor (while gas stands on the ground floor, say) does not run dry. It is built after
## the outbuildings so that the stations keep their order.
func _build_upper_station() -> void:
	var before := batch
	_own_dice(90417)
	_chunk("HouseUp")
	_station("ammo", "MUNITION", "60", Vector3(12.42, STOREY, -6.2), PI, Color("84d4c2"))
	_shared_dice()
	batch = before

func _build_stations() -> void:
	_chunk("HouseLow")
	_station("ammo", "MUNITION", "60", Vector3(12.42, 0, -7.4), PI, Color("84d4c2"))
	_station("health", "ERSTE HILFE", "100", Vector3(12.42, 0, -4.9), PI, Color("f5b68e"))
	_build_weapon_stall()

## Where the counter of the weapon stall stands, and how high its top is.
const STALL := Vector3(0, 0, -1.62)
const STALL_TOP := 1.0

## (v0.99) The weapon stall in the great hall, between the two archways to the stair hall,
## after Henry's picture "Befestigte Barrikade": a counter of planks between timber posts,
## weapons on wire panels behind it, a camouflage net over it, sandbags and a work light in
## front. The shopkeeper stands behind the counter (KEEPER) and hides under it for as long
## as the infected attack; nobody else gets in there.
const KEEPER := Vector3(0, 0, -2.22)
func _build_weapon_stall() -> void:
	_own_dice(99120)
	var timber := Color("3b2e22")
	var wall := -2.91
	var front := STALL.z + 0.33
	_farm_prop("shopbar", STALL, 0.0)
	_firm_solid(STALL + Vector3(0, STALL_TOP * 0.5, 0), Vector3(3.06, STALL_TOP, 0.66))
	# Posts, the beams on them, and planks that close the sides.
	for side in [-1.0, 1.0]:
		for z in [front - 0.08, wall + 0.08]:
			_part("furniture_wood", Vector3(side * 1.76, 1.24, z), Vector3(0.15, 2.48, 0.15), _vary(timber, 0.03))
		_part("furniture_wood", Vector3(side * 1.76, 2.54, (front + wall) * 0.5), Vector3(0.13, 0.13, front - wall + 0.1), _vary(timber, 0.03))
		_part("furniture_wood", Vector3(side * 1.62, 2.26, front - 0.06), Vector3(0.09, 0.5, 0.09), _vary(timber, 0.03), Vector3(0, 0, side * -45.0))
		for k in range(6):
			_part("siding", Vector3(side * 1.79, 0.12 + k * 0.2, (front + wall) * 0.5), Vector3(0.035, 0.185, front - wall - 0.12), _vary(Color("463828"), 0.05))
		# (A hand short of the front, so that the way past the stall stays open to everybody.)
		_solid(Vector3(side * 1.78, 0.62, (front - 0.2 + wall) * 0.5), Vector3(0.16, 1.24, front - 0.2 - wall))
		_rail_solid(Vector3(side * 1.78, 1.9, (front + wall) * 0.5), Vector3(0.16, 1.4, front - wall), false)
	_part("furniture_wood", Vector3(0, 2.54, front - 0.08), Vector3(3.9, 0.17, 0.15), _vary(timber, 0.03))
	_rail_solid(Vector3(0, 1.8, STALL.z - 0.1), Vector3(3.4, 1.6, 0.3), false)
	# The back of the stall: dark boards, and on them two frames of wire for the weapons.
	for k in range(13):
		_part("plank_v", Vector3(-1.62 + k * 0.27, 1.22, wall + 0.02), Vector3(0.255, 2.44, 0.03), _vary(Color("2a231c"), 0.06))
	var panel := Vector2(1.42, 1.16)
	for side in [-1.0, 1.0]:
		var mid := Vector3(side * 0.92, 1.72, wall + 0.075)
		for edge in [-1.0, 1.0]:
			_part("metal", mid + Vector3(0, edge * panel.y * 0.5, 0), Vector3(panel.x + 0.04, 0.04, 0.035), Color("2b2e2c"))
			_part("metal", mid + Vector3(edge * panel.x * 0.5, 0, 0), Vector3(0.04, panel.y, 0.035), Color("2b2e2c"))
		for k in range(1, 15):
			_part("metal", mid + Vector3(-panel.x * 0.5 + k * panel.x / 15.0, 0, 0), Vector3(0.007, panel.y, 0.007), Color("6d716c"))
		for k in range(1, 12):
			_part("metal", mid + Vector3(0, -panel.y * 0.5 + k * panel.y / 12.0, 0.007), Vector3(panel.x, 0.007, 0.007), Color("6d716c"))
	_stall_weapons(wall + 0.125)
	# On the counter: ammunition chests on the right, boxes with candles on the left.
	_farm_prop("ammochests", Vector3(1.22, STALL_TOP, STALL.z - 0.02), -0.12, 30.0)
	_farm_prop("ammobox", Vector3(-1.32, STALL_TOP, STALL.z - 0.06), 0.2, 20.0)
	_farm_prop("ammobox", Vector3(-0.9, STALL_TOP, STALL.z - 0.1), -0.3, 20.0)
	_part("cloth", Vector3(-0.42, STALL_TOP + 0.004, STALL.z + 0.12), Vector3(0.5, 0.008, 0.3), Color("3c4232"), Vector3(0, 6, 0))
	_candles(Vector3(-1.18, STALL_TOP, STALL.z + 0.16), 2, 0.07, 0.5)
	# In front of it: sandbags on both sides of the sign, and beside the
	# pillar a work light. Both leave the passages left and right of the stall free.
	for side in [-1.0, 1.0]:
		var bags := Vector3(side * 1.05, 0, front + 0.34)
		_farm_prop("sandbags", bags, side * -0.08 + (PI if side > 0.0 else 0.0))
		_firm_solid(bags + Vector3(0, 0.36, 0), Vector3(0.94, 0.72, 0.6))
	var stand := Vector3(-2.64, 0, 0.38)
	var aim := Vector3(0.82, 0, -0.57).normalized()
	_farm_prop("worklight", stand, atan2(aim.x, aim.z), 60.0)
	_firm_solid(stand + Vector3(0, 0.92, 0), Vector3(0.32, 1.84, 0.32))
	_stall_net(wall, front)
	_stall_lights(stand, aim)
	shop_label = lettering("WAFFENSHOP", Vector3(0, 2.52, front + 0.6), 26, Color("e8bd79"), true)
	shop_label.name = "WeaponShopLabel"
	stations.append({"kind": "shop", "title": "WAFFENSHOP", "pos": STALL + Vector3(0, 0, 0.27)})
	_shared_dice()
	set_shop_open(true, true)

## The weapons on the wire panels and on the counter: the game's own models. Hanging there
## they throw no shadow worth drawing them again for every lamp in the hall.
func _stall_weapons(z: float) -> void:
	var shown: Array = []
	var badger := BadgerVisual.create()
	shown.append([badger, Vector3(-0.92, 1.62, z), PI / 2, 0.0])
	var p90 := P90Visual.create()
	p90.scale = Vector3.ONE * 0.9
	shown.append([p90, Vector3(0.62, 1.26, z), PI / 2, 0.0])
	# These are built by a game script: the editor's preview of the map goes without them.
	if not Engine.is_editor_hint():
		var scatter: Node3D = WeaponView.shotgun_model(false)
		(scatter.find_child("Shell", true, false) as Node3D).hide()
		shown.append([scatter, Vector3(-0.9, 1.28, z), PI / 2, 0.0])
		shown.append([WeaponView.model_scene("m14", false), Vector3(-0.86, 1.98, z), PI / 2, 0.0])
		shown.append([WeaponView.model_scene("svd", false), Vector3(0.98, 1.98, z), PI / 2, 0.0])
		shown.append([WeaponView.model_scene("autoshotgun", false), Vector3(0.96, 1.6, z), PI / 2, 0.0])
		shown.append([WeaponView.model_scene("deagle", false), Vector3(-0.5, STALL_TOP + 0.028, STALL.z + 0.14), 1.9, PI / 2])
		shown.append([WeaponView.model_scene("revolver", false), Vector3(-0.26, STALL_TOP + 0.028, STALL.z + 0.1), 1.2, PI / 2])
	for entry in shown:
		var model: Node3D = entry[0]
		var size := model.scale
		model.transform = Transform3D(Basis(Vector3.UP, entry[2]) * Basis(Vector3.BACK, entry[3]) * Basis.from_scale(size), entry[1])
		add_child(model)
		for node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.visibility_range_end = 28.0
		if float(entry[3]) == 0.0:
			for x in [-0.16, 0.16]:
				_part("metal", (entry[1] as Vector3) + Vector3(x, 0.02, -0.04), Vector3(0.018, 0.018, 0.09), Color("8d8468"))

## The camouflage net: from the wall over the front beam, sagging between them, and a
## ragged edge that hangs down in front, deeper at the posts.
func _stall_net(wall: float, front: float) -> void:
	var cloth := StandardMaterial3D.new()
	cloth.albedo_texture = load("res://assets/textures/camo_net.png")
	cloth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	cloth.alpha_scissor_threshold = 0.5
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.roughness = 0.95
	var across := 28
	var along := 14
	var half := 2.06
	var points_of := func(i: int, j: int) -> Vector3:
		var u := float(i) / across
		var v := float(j) / along
		var x := lerpf(-half, half, u)
		var ripple := sin(u * 23.0) * 0.5 + sin(u * 11.0 + 1.3) * 0.5
		if v <= 0.6:
			var t := v / 0.6
			return Vector3(x, lerpf(2.74, 2.66, t) - sin(t * PI) * (0.1 + 0.03 * ripple), lerpf(wall + 0.03, front + 0.02, t))
		var down := (v - 0.6) / 0.4
		var edge := absf(u * 2.0 - 1.0)
		var depth := 0.2 + 0.62 * pow(edge, 3.0) + 0.05 * ripple
		return Vector3(x, 2.66 - down * depth, front + 0.05 + sin(down * PI * 0.5) * 0.05 + ripple * 0.03 * down)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(along + 1):
		for i in range(across + 1):
			var at: Vector3 = points_of.call(i, j)
			tool.set_uv(Vector2(at.x / 1.5, (at.z if j <= along * 0.6 else front + 2.66 - at.y) / 1.5))
			tool.add_vertex(at)
	for j in range(along):
		for i in range(across):
			var k := j * (across + 1) + i
			for corner in [k, k + 1, k + across + 1, k + 1, k + across + 2, k + across + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	tool.set_material(cloth)
	var net := MeshInstance3D.new()
	net.name = "StallNet"
	net.mesh = tool.commit()
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	net.visibility_range_end = 60.0
	add_child(net)

## The lights of the stall: the work light (its glass and its beam), two bulbs under the net
## over the weapons, and the small lamp on the beam, green or red.
func _stall_lights(stand: Vector3, aim: Vector3) -> void:
	var across := Vector3(aim.z, 0, -aim.x)
	shop_glass = _glow_material(Color("ffe2b0"), 3.0)
	for side in [-1.0, 1.0]:
		var glass := MeshInstance3D.new()
		var plate := BoxMesh.new()
		plate.size = Vector3(0.21, 0.18, 0.012)
		glass.mesh = plate
		glass.material_override = shop_glass
		glass.position = stand + Vector3(0, 1.72, 0) + across * side * 0.21 + aim * 0.13
		glass.rotation.y = atan2(aim.x, aim.z)
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glass)
	var bulbs: Array[OmniLight3D] = []
	for side in [-1.0, 1.0]:
		var bulb := OmniLight3D.new()
		bulb.position = Vector3(side * 0.95, 2.2, STALL.z - 0.5)
		bulb.light_color = Color("ffd29c")
		bulb.omni_range = 2.9
		bulb.light_volumetric_fog_energy = 0.15
		bulbs.append(bulb)
		# The bulb itself hangs on a wire from the beam over the panel.
		_part("plain", bulb.position + Vector3(0, 0.2, 0), Vector3(0.01, 0.32, 0.01), Color("0c0c0c"))
		var glow := MeshInstance3D.new()
		var drop := SphereMesh.new()
		drop.radius = 0.035
		drop.height = 0.09
		drop.radial_segments = 10
		drop.rings = 5
		glow.mesh = drop
		glow.material_override = shop_glass
		glow.position = bulb.position
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glow)
	var beam := OmniLight3D.new()
	beam.position = stand + Vector3(0, 1.75, 0) + aim * 0.45
	beam.light_color = Color("ffe0ae")
	beam.omni_range = 3.8
	beam.light_volumetric_fog_energy = 0.4
	for lamp: OmniLight3D in [bulbs[0], bulbs[1], beam]:
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 26.0
		lamp.distance_fade_length = 6.0
		add_child(lamp)
		shop_lights.append(lamp)
	shop_lamp = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.05
	ball.height = 0.1
	ball.radial_segments = 10
	ball.rings = 5
	shop_lamp.mesh = ball
	shop_lamp.material_override = _glow_material(Color("5ee07a"), 4.0)
	shop_lamp.position = Vector3(1.76, 2.22, STALL.z + 0.36)
	shop_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shop_lamp)
	shop_glow = OmniLight3D.new()
	shop_glow.position = shop_lamp.position + Vector3(0, 0, 0.3)
	shop_glow.omni_range = 2.6
	shop_glow.light_energy = 0.4
	shop_glow.light_volumetric_fog_energy = 0.3
	add_child(shop_glow)

## Cuts or restores the farm's power: lamps on the generator circuit and their glass.
func set_power(on: bool) -> void:
	powered = on
	(mats["glow"] as StandardMaterial3D).albedo_color = Color(2.42, 2.42, 2.42) if on else Color(0.1, 0.1, 0.1)
	for entry in lamp_glass:
		(entry[0] as BaseMaterial3D).emission_energy_multiplier = float(entry[1]) if on else 0.0
	_show_shop_lights(1.0 if shop_open else 0.0)

## Opens or closes the weapon stall: its lights go on or out, its lamp turns green or red.
## The shopkeeper watches shop_open and hides or comes up by herself (NpcVisual).
func set_shop_open(open: bool, instant: bool = false) -> void:
	shop_open = open
	shop_at_once = instant
	var tint := Color("5ee07a") if open else Color("e2503c")
	shop_label.text = "WAFFENSHOP\n" + ("GEÖFFNET" if open else "GESCHLOSSEN")
	shop_label.modulate = Color("a8e59a") if open else Color("e8806c")
	var lamp := shop_lamp.material_override as StandardMaterial3D
	lamp.albedo_color = tint
	lamp.emission = tint
	shop_glow.light_color = tint
	var target := 1.0 if open else 0.0
	if shop_tween != null and shop_tween.is_valid():
		shop_tween.kill()
	if instant or not is_inside_tree():
		_show_shop_lights(target)
	else:
		shop_tween = create_tween()
		shop_tween.tween_method(_show_shop_lights, shop_bright, target, 0.9 if open else 0.25)

func _show_shop_lights(bright: float) -> void:
	shop_bright = bright
	if shop_glass == null:
		return
	var now := bright if powered else 0.0
	shop_glass.emission_energy_multiplier = 3.0 * now
	shop_glass.albedo_color = Color("ffe2b0").lerp(Color("39413f"), 1.0 - now)
	for k in range(shop_lights.size()):
		shop_lights[k].visible = now > 0.01
		shop_lights[k].light_energy = [1.7, 1.7, 1.2][k] * now

# ---------------------------------------------------------------- outbuildings

## Big barn in the north-east: wide doors in both gable ends, a side door towards the
## house, hay on the west side, stalls under a loft on the east side.
func _build_barn() -> void:
	_chunk("Barn")
	var red := Color("3a2620")
	var timber := Color("2f2820")
	var x0 := BARN.position.x
	var x1 := BARN.end.x
	var z0 := BARN.position.y
	var z1 := BARN.end.y
	var mid_x := (x0 + x1) * 0.5
	_part("ground", Vector3(mid_x, 0.008, -20), Vector3(11.8, 0.016, 15.8), Color("3b3226"))
	for i in range(24):
		_part("cloth", Vector3(random.randf_range(x0 + 0.8, x1 - 0.8), 0.02 + i * 0.0006, random.randf_range(z0 + 0.8, z1 - 0.8)), Vector3(random.randf_range(0.8, 2.2), 0.02, random.randf_range(0.6, 1.6)), _vary(Color("453a22"), 0.03), Vector3(0, random.randf_range(0, 180), 0))
	# Gambrel roof: eaves at 3.9 m, knees at 6.6 m, ridge at 7.9 m.
	var profile := func(s: float) -> float:
		var u := absf(s - 6.0)
		if u > 3.3:
			return 3.75 + (6.3 - u) * 0.9
		return 6.45 + (3.3 - u) * 0.394
	var big := [[4.0, 8.0, 0.0, 3.4]]
	_plank_wall(Vector2(x0, z1), Vector2(x1, z1), 0, 4.0, 0.14, big, red, "plank_v", profile)
	_plank_wall(Vector2(x0, z0), Vector2(x1, z0), 0, 4.0, 0.14, big, red, "plank_v", profile)
	_plank_wall(Vector2(x0, z0), Vector2(x0, z1), 0, 4.0, 0.14, [[2.6, 3.8, 1.1, 2.1], [7.0, 9.0, 0.0, 2.35], [11.0, 12.2, 1.1, 2.1]], red)
	_plank_wall(Vector2(x1, z0), Vector2(x1, z1), 0, 4.0, 0.14, [[1.4, 2.6, 1.1, 2.1], [5.4, 6.6, 1.1, 2.1], [9.4, 10.6, 1.1, 2.1], [13.4, 14.6, 1.1, 2.1]], red)
	for corner in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1)]:
		_part("plank_v", Vector3(corner.x, 2.0, corner.y), Vector3(0.24, 4.0, 0.24), _vary(timber, 0.02))
	for side in [-1.0, 1.0]:
		var eave: float = mid_x + side * 6.3
		var knee: float = mid_x + side * 3.3
		_roof_plane(Vector3(eave, 3.9, z0 - 0.6), Vector3(eave, 3.9, z1 + 0.6), Vector3(knee, 6.6, z0 - 0.6), 6, Color("1b1a19"), Color("3b322b"), "metal")
		_roof_plane(Vector3(knee, 6.6, z0 - 0.6), Vector3(knee, 6.6, z1 + 0.6), Vector3(mid_x, 7.9, z0 - 0.6), 5, Color("1b1a19"), Color("3b322b"), "metal")
	_part("metal", Vector3(mid_x, 7.95, -20), Vector3(0.4, 0.1, 17.3), Color("2a2623"))
	# Sliding doors pushed open on their rails, timber frames around the openings.
	for z in [z1 + 0.13, z0 - 0.13]:
		var outward := 1.0 if z > -20.0 else -1.0
		for leaf in [-3.05, 3.05]:
			_part("plank_v", Vector3(mid_x + leaf, 1.72, z), Vector3(2.0, 3.4, 0.07), _vary(Color("2f201b"), 0.02))
			for tilt in [-59.5, 59.5]:
				_part("siding", Vector3(mid_x + leaf, 1.72, z + outward * 0.045), Vector3(3.8, 0.14, 0.03), Color("493a31"), Vector3(0, 0, tilt))
		_part("metal", Vector3(mid_x, 3.52, z), Vector3(8.4, 0.08, 0.1), Color("1b1b1a"))
		for jamb in [-2.1, 2.1]:
			_part("plank_v", Vector3(mid_x + jamb, 1.75, z - outward * 0.13), Vector3(0.2, 3.5, 0.2), _vary(timber, 0.02))
	_part("plank_v", Vector3(x0 - 0.12, 1.16, -18.45), Vector3(0.06, 2.3, 1.0), Color("2f201b"), Vector3(0, -8, 0))
	# Posts and tie beams along the aisle.
	for z in [-24.0, -20.0, -16.0]:
		for x in [mid_x - 2.0, mid_x + 2.0]:
			_prop("plank_v", Vector3(x, 3.45, z), Vector3(0.2, 6.9, 0.2), _vary(timber, 0.02))
		_part("siding", Vector3(mid_x, 3.95, z), Vector3(11.8, 0.22, 0.16), _vary(timber, 0.02))
		# Stall partitions on the east side.
		_plank_wall(Vector2(mid_x + 2.1, z), Vector2(x1 - 0.07, z), 0, 1.35, 0.08, [], Color("453a2e"))
		_part("siding", Vector3(mid_x + 4.0, 1.39, z), Vector3(3.84, 0.08, 0.14), _vary(timber, 0.02))
	for i in range(4):
		_part("cloth", Vector3(33.0, 0.05, -26.0 + i * 4.0), Vector3(3.2, 0.08, 2.8), _vary(Color("5b4d2c"), 0.03), Vector3(0, random.randf_range(-8, 8), 0))
	_prop("siding", Vector3(34.45, 0.3, -22.0), Vector3(0.6, 0.6, 1.7), Color("3a2e23"))
	_barrel(Vector3(34.4, 0, -12.6))
	_barrel(Vector3(33.7, 0, -12.55), Color("3d4438"))
	# Hay loft over the stalls, out of reach.
	_part("floor", Vector3(32.95, 2.82, -20), Vector3(3.9, 0.08, 15.8), Color("3a2e23"))
	_solid(Vector3(32.95, 2.82, -20), Vector3(3.9, 0.08, 15.8), false)
	_part("siding", Vector3(31.0, 2.7, -20), Vector3(0.16, 0.2, 15.8), _vary(timber, 0.02))
	for i in range(8):
		_bale(Vector3(32.3 + (i % 2) * 1.5, 2.86, -27.0 + i * 2.0), random.randf_range(-0.2, 0.2), false)
	for rail in [-0.22, 0.22]:
		_part("plank_v", Vector3(30.72, 1.45, -18.0 + rail), Vector3(0.05, 3.0, 0.05), timber, Vector3(0, 0, -6))
	for rung in range(9):
		_part("plank_v", Vector3(30.6 + rung * 0.032, 0.3 + rung * 0.3, -18.0), Vector3(0.04, 0.04, 0.5), timber)
	# Hay bales stacked on the west side.
	for column in range(3):
		for row in range(4):
			var tall := 3 if (column + row) % 3 == 0 else 2
			for level in range(tall):
				_bale(Vector3(x0 + 0.62 + column * 0.93, level * 0.73, z0 + 1.0 + row * 1.24), random.randf_range(-0.05, 0.05), false)
	_solid(Vector3(x0 + 1.55, 0.73, z0 + 2.86), Vector3(2.8, 1.46, 5.0))
	_station("ammo", "MUNITION", "60", Vector3(23.62, 0, -14.0), 0.0, Color("84d4c2"))
	_crate(Vector3(23.7, 0, -12.7), Vector3(0.9, 0.9, 0.9), Color("4f4636"), 0.1)
	_barrel(Vector3(25.0, 0, -12.6))
	_fixture("enamel", Vector3(mid_x, 3.2, -20), 3.4, 13.0, 0.15, 3.84, true)
	_fixture("lantern", Vector3(mid_x, 3.2, -14.6), 2.2, 7.0, 0.3, 6.9)
	_wall_lamp(Vector3(mid_x, 3.85, z1 + 0.2), Vector3(0, 0, 1), Color("ffc27c"), 1.7, 9.5, 0.3)
	_wall_lamp(Vector3(mid_x, 3.85, z0 - 0.2), Vector3(0, 0, -1), Color("d8e3ff"), 1.2, 8.0, 0.45)
	_wall_lamp(Vector3(x0 - 0.2, 2.65, -21.5), Vector3(-1, 0, 0), Color("ffc27c"), 0.9, 6.0, 0.2)
	_dress_barn()
	_clear_air(Vector3(mid_x, 2.5, -20), Vector3(11.6, 5.0, 15.6))

## A box from `a` to `b` in the frame (a strut, a pillar, a rail); `size` is its cross
## section, x across and y up as far as the direction allows.
func _beam(frame: Transform3D, material: String, a: Vector3, b: Vector3, size: Vector2, color: Color, up: Vector3 = Vector3.UP) -> void:
	var along := b - a
	if absf(along.normalized().dot(up)) > 0.98:
		up = Vector3.BACK
	var turn := Basis.looking_at(along, up)
	batch.box(mats[material], frame * ((a + b) * 0.5), Vector3(size.x, size.y, along.length()), color, frame.basis * turn)

## A wheel with its axle along local x: the tyre, the rim with its hub and nuts and, for
## tractors, the lugs of the tread. `steer` turns it about the upright.
func _wheel(frame: Transform3D, at: Vector3, radius: float, width: float, rim: Color, steer: float = 0.0, lugs: int = 0) -> void:
	var hub := frame * Transform3D(Basis(Vector3.UP, steer), at)
	var axle := hub.basis * Basis(Vector3.BACK, -PI / 2)
	var rubber := Color("161616")
	batch.cylinder(mats["rubber"], hub * Vector3(-width * 0.5, 0, 0), radius * 0.96, radius * 0.96, width, rubber, 20, axle)
	batch.cylinder(mats["rubber"], hub * Vector3(-width * 0.42, 0, 0), radius, radius, width * 0.84, rubber, 20, axle, false)
	for face in [-1.0, 1.0]:
		var side: float = face
		var wall := Vector3(side * width * 0.5, 0, 0)
		var outward := axle if side > 0 else hub.basis * Basis(Vector3.BACK, PI / 2)
		batch.cylinder(mats["rubber"], hub * wall, radius * 0.86, radius * 0.66, 0.012, Color("1d1d1c"), 18, outward)
		batch.cylinder(mats["chrome"], hub * (wall - Vector3(side * 0.02, 0, 0)), radius * 0.6, radius * 0.56, 0.035, rim, 18, outward)
		batch.cylinder(mats["chrome"], hub * (wall + Vector3(side * 0.01, 0, 0)), radius * 0.22, radius * 0.17, 0.035, rim.lightened(0.15), 12, outward)
		for nut in range(5):
			var angle := TAU * nut / 5.0
			var spot := wall + Vector3(side * 0.03, sin(angle) * radius * 0.32, cos(angle) * radius * 0.32)
			batch.box(mats["chrome"], hub * spot, Vector3(0.025, 0.03, 0.03), Color("9a9c98"), hub.basis)
	for lug in range(lugs):
		var angle := TAU * lug / float(lugs)
		for half in [-1.0, 1.0]:
			var spin := Basis(Vector3.RIGHT, angle)
			var spot: Vector3 = spin * Vector3(half * width * 0.24, radius + 0.025, 0)
			batch.box(mats["rubber"], hub * spot, Vector3(width * 0.5, 0.06, 0.09), rubber, hub.basis * spin * Basis(Vector3.UP, half * 0.55))

## Arched lip of a wheel arch on the side `x` of a body, around a wheel at `centre` (y, z).
func _arch(frame: Transform3D, material: String, x: float, centre: Vector2, radius: float, color: Color) -> void:
	for i in range(8):
		var a := deg_to_rad(8.0 + i * 164.0 / 7.0)
		var local := Vector3(x, centre.x + sin(a) * radius, centre.y - cos(a) * radius)
		_placed(frame, material, local, Vector3(0.07, 0.045, radius * 0.42), color, Vector3(rad_to_deg(a) - 90.0, 0, 0))

## Pickup truck with its bonnet towards local -z, wheels on the ground at `pos`. A wreck
## stands on blocks without wheels and with its bonnet up; otherwise it is the truck that
## came off the road: nose bent, the driver's door open, the windscreen cracked.
func _pickup(pos: Vector3, yaw: float, paint: Color, wreck: bool) -> void:
	# The boxes of the old truck rolled seven dice for their paint; they are still rolled,
	# so that everything built after a truck keeps its looks.
	for i in range(7):
		random.randf()
	_own_dice(int(pos.x * 131.0 + pos.z * 17.0) + (5 if wreck else 0))
	var truck := Transform3D(Basis(Vector3.UP, yaw), pos)
	var coat := _vary(paint, 0.012)
	var faded := coat.lightened(0.06)
	var dark := Color("141516")
	var chrome := Color("8e918f")
	var black := Color("1a1b1c")
	# Frame, axles, tank and exhaust underneath.
	for x in [-0.46, 0.46]:
		_placed(truck, "metal", Vector3(x, 0.44, -0.15), Vector3(0.09, 0.16, 4.95), dark)
	for z in [-1.75, 1.55]:
		batch.cylinder(mats["metal"], truck * Vector3(-0.72, 0.4, z), 0.045, 0.045, 1.44, dark, 8, truck.basis * Basis(Vector3.BACK, -PI / 2))
	batch.ellipsoid(mats["metal"], truck * Vector3(0.1, 0.4, 1.55), Vector3(0.17, 0.15, 0.15), dark)
	_placed(truck, "metal", Vector3(-0.62, 0.55, 0.75), Vector3(0.32, 0.22, 0.75), Color("232421"))
	batch.cylinder(mats["metal"], truck * Vector3(0.36, 0.33, -0.9), 0.035, 0.035, 3.45, Color("2c2722"), 8, truck.basis * Basis(Vector3.RIGHT, PI / 2))
	# Front clip: fenders over the front wheels, the valance below the grille.
	for side in [-1.0, 1.0]:
		var x: float = side * 0.89
		_placed(truck, "paint", Vector3(x, 0.98, -2.0), Vector3(0.1, 0.24, 1.42), coat)
		_placed(truck, "paint", Vector3(x, 0.68, -2.47), Vector3(0.1, 0.36, 0.5), coat)
		_placed(truck, "paint", Vector3(x, 0.71, -1.27), Vector3(0.1, 0.32, 0.06), coat)
		_arch(truck, "paint", side * 0.93, Vector2(0.4, -1.75), 0.47, coat.darkened(0.08))
		_arch(truck, "paint", side * 0.93, Vector2(0.4, 1.55), 0.47, coat.darkened(0.08))
	_placed(truck, "paint", Vector3(0, 0.63, -2.68), Vector3(1.7, 0.18, 0.1), coat.darkened(0.05))
	# Grille: a chrome surround, dark slots, three bars; round headlamps beside it.
	var nose := -2.74
	_placed(truck, "plain", Vector3(0, 0.93, nose + 0.03), Vector3(1.62, 0.3, 0.05), Color("08090a"))
	for y in [0.79, 1.07]:
		_placed(truck, "chrome", Vector3(0, y, nose), Vector3(1.66, 0.035, 0.04), chrome)
	for x in [-0.83, -0.42, 0.42, 0.83]:
		_placed(truck, "chrome", Vector3(x, 0.93, nose), Vector3(0.035, 0.3, 0.04), chrome)
	for y in [0.86, 0.93, 1.0]:
		_placed(truck, "chrome", Vector3(0, y, nose - 0.005), Vector3(0.82, 0.018, 0.03), chrome.darkened(0.1))
	var forward := truck.basis * Basis(Vector3.RIGHT, -PI / 2)
	for side in [-1.0, 1.0]:
		var lamp := Vector3(side * 0.62, 0.98, nose + 0.02)
		batch.cylinder(mats["chrome"], truck * lamp, 0.115, 0.11, 0.05, chrome, 16, forward)
		var lens := Color("cfd2c8") if side < 0 else Color("1f2224")
		batch.cylinder(mats["chrome"], truck * (lamp + Vector3(0, 0, -0.045)), 0.09, 0.085, 0.012, lens, 16, forward)
		_placed(truck, "plain", Vector3(side * 0.62, 0.745, nose - 0.012), Vector3(0.14, 0.05, 0.03), Color("7a4410"))
	# Bumper with its wrap-round ends; on the truck that crashed it is bent back on one side.
	var bent := 0.0 if wreck else 7.0
	_placed(truck, "chrome", Vector3(0.05, 0.66, nose - 0.11), Vector3(1.9, 0.16, 0.1), chrome, Vector3(0, bent, 0))
	for side in [-1.0, 1.0]:
		_placed(truck, "chrome", Vector3(side * 0.98, 0.66, nose - 0.02 + (0.12 if side > 0 and not wreck else 0.0)), Vector3(0.1, 0.16, 0.24), chrome, Vector3(0, side * 20.0, 0))
	_placed(truck, "plain", Vector3(0.0, 0.66, nose - 0.17), Vector3(0.34, 0.11, 0.01), Color("bdb8a4"), Vector3(0, bent, 0))
	# Bonnet: up on the wreck, so the engine shows; buckled on the crashed truck.
	if wreck:
		var hinge := Vector3(0, 1.1, -1.32)
		var lift := deg_to_rad(52)
		_placed(truck, "paint", hinge + Vector3(0, 0.71 * sin(lift), -0.71 * cos(lift)), Vector3(1.66, 0.05, 1.42), faded, Vector3(52, 0, 0))
		_beam(truck, "metal", Vector3(0.7, 0.98, -2.55), hinge + Vector3(0.7, 1.3 * sin(lift), -1.3 * cos(lift)), Vector2(0.02, 0.02), dark)
		_placed(truck, "metal", Vector3(0, 0.82, -1.95), Vector3(0.62, 0.42, 0.8), Color("2a2b29"))
		for x in [-0.2, 0.2]:
			_placed(truck, "paint", Vector3(x, 1.06, -1.95), Vector3(0.16, 0.08, 0.72), Color("6a2a1c"))
		batch.cylinder(mats["chrome"], truck * Vector3(0, 1.08, -1.95), 0.2, 0.2, 0.08, Color("5a5d5a"), 16, truck.basis)
		_placed(truck, "metal", Vector3(0, 0.9, -2.58), Vector3(1.3, 0.44, 0.08), Color("191a1a"))
		_placed(truck, "plain", Vector3(0.58, 0.92, -2.25), Vector3(0.24, 0.2, 0.18), Color("101112"))
		_hose(truck * Vector3(0.18, 1.0, -2.5), truck * Vector3(0.2, 0.95, -2.2), 0.03, Color("101010"), 0.06)
		_hose(truck * Vector3(-0.3, 0.75, -2.5), truck * Vector3(-0.25, 0.7, -2.15), 0.03, Color("101010"), 0.05)
	else:
		_placed(truck, "paint", Vector3(0, 1.1, -1.66), Vector3(1.66, 0.05, 0.72), coat)
		_placed(truck, "paint", Vector3(0.02, 1.16, -2.24), Vector3(1.62, 0.05, 0.5), coat, Vector3(-12, 3, 2))
		_placed(truck, "paint", Vector3(0.05, 1.13, -2.6), Vector3(1.56, 0.05, 0.3), coat.darkened(0.04), Vector3(16, 4, -2))
	# Cab: doors, cowl, back wall, pillars and roof; glass between.
	for side in [-1.0, 1.0]:
		var x: float = side * 0.9
		if side < 0 and not wreck:
			continue
		_placed(truck, "paint", Vector3(x, 0.84, -0.55), Vector3(0.08, 0.58, 1.44), coat)
		_placed(truck, "plain", Vector3(x + side * 0.041, 0.84, -1.24), Vector3(0.004, 0.56, 0.008), Color("08090a"))
		_placed(truck, "chrome", Vector3(x + side * 0.05, 1.04, -0.02), Vector3(0.02, 0.025, 0.12), chrome)
		_placed(truck, "car_glass", Vector3(x, 1.38, -0.45), Vector3(0.012, 0.46, 1.1), Color.WHITE)
	if not wreck:
		# The driver's door stands open on its hinges at the front of the cab.
		var door := Transform3D(truck.basis * Basis(Vector3.UP, deg_to_rad(-62)), truck * Vector3(-0.9, 0, -1.25))
		_placed(door, "paint", Vector3(0, 0.84, 0.72), Vector3(0.08, 0.58, 1.44), coat)
		_placed(door, "car_glass", Vector3(0, 1.38, 0.82), Vector3(0.012, 0.46, 1.0), Color.WHITE)
		_beam(door, "paint", Vector3(0, 1.13, 0.06), Vector3(0, 1.62, 0.36), Vector2(0.05, 0.05), coat)
		_placed(door, "paint", Vector3(0, 1.63, 0.9), Vector3(0.05, 0.05, 1.08), coat)
		_placed(door, "paint", Vector3(0, 1.38, 1.42), Vector3(0.05, 0.5, 0.05), coat)
		_placed(door, "cloth", Vector3(0.05, 0.86, 0.72), Vector3(0.02, 0.5, 1.3), Color("3a3530"))
	_placed(truck, "paint", Vector3(0, 1.12, -1.17), Vector3(1.8, 0.05, 0.28), coat)
	_placed(truck, "paint", Vector3(0, 0.955, 0.17), Vector3(1.86, 0.81, 0.06), coat)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.87
		_beam(truck, "paint", Vector3(x, 1.13, -1.27), Vector3(side * 0.82, 1.65, -0.9), Vector2(0.06, 0.06), coat)
		_placed(truck, "paint", Vector3(side * 0.85, 1.39, 0.15), Vector3(0.12, 0.55, 0.07), coat)
	_placed(truck, "paint", Vector3(0, 1.39, 0.17), Vector3(1.6, 0.06, 0.06), coat, Vector3(0, 0, 0))
	_placed(truck, "paint", Vector3(0, 1.645, 0.17), Vector3(1.8, 0.06, 0.07), coat)
	_placed(truck, "car_glass", Vector3(0, 1.52, 0.17), Vector3(1.56, 0.2, 0.012), Color.WHITE)
	_placed(truck, "paint", Vector3(0, 1.69, -0.37), Vector3(1.72, 0.06, 1.12), faded)
	var shield_low := Vector3(0, 1.14, -1.24)
	var shield_high := Vector3(0, 1.64, -0.9)
	_beam(truck, "car_glass", shield_low, shield_high, Vector2(1.62, 0.012), Color.WHITE, Vector3.UP)
	if not wreck:
		# Cracks running out from where a head struck the windscreen.
		var strike := shield_low.lerp(shield_high, 0.55) + Vector3(-0.38, 0, 0)
		for i in range(9):
			var angle := TAU * i / 9.0 + random.randf_range(-0.2, 0.2)
			var reach := random.randf_range(0.18, 0.42)
			var tip := strike + Vector3(cos(angle) * reach, sin(angle) * reach * 0.55, sin(angle) * reach * 0.38)
			_beam(truck, "plain", strike + Vector3(0, 0.003, -0.006), tip + Vector3(0, 0.003, -0.006), Vector2(0.003, 0.003), Color("4d5457"))
	# Inside: bench seat, dashboard, steering wheel, mirrors outside.
	_placed(truck, "cloth", Vector3(0, 0.82, -0.2), Vector3(1.6, 0.18, 0.52), Color("3e3328"))
	_placed(truck, "cloth", Vector3(0, 1.14, 0.05), Vector3(1.6, 0.5, 0.13), Color("3a2f25"), Vector3(-10, 0, 0))
	_placed(truck, "plain", Vector3(0, 1.04, -1.08), Vector3(1.7, 0.2, 0.3), black)
	_placed(truck, "plain", Vector3(-0.42, 1.12, -0.95), Vector3(0.36, 0.1, 0.05), Color("2a2b27"))
	var wheel_at := Vector3(-0.42, 1.24, -0.82)
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(-62))
	for i in range(12):
		var angle := TAU * i / 12.0
		var spot := wheel_at + tilt * Vector3(cos(angle) * 0.18, 0, sin(angle) * 0.18)
		batch.box(mats["plain"], truck * spot, Vector3(0.1, 0.025, 0.025), black, truck.basis * tilt * Basis(Vector3.UP, -angle + PI / 2))
	_beam(truck, "plain", wheel_at, Vector3(-0.42, 1.05, -1.05), Vector2(0.04, 0.04), black)
	for side in [-1.0, 1.0]:
		_beam(truck, "chrome", Vector3(side * 0.9, 1.22, -1.15), Vector3(side * 1.08, 1.32, -1.12), Vector2(0.02, 0.02), chrome)
		_placed(truck, "plain", Vector3(side * 1.1, 1.36, -1.12), Vector3(0.05, 0.22, 0.14), black)
	# Bed: floor, sides with rail caps, wheel tubs, front wall, tailgate, lamps, bumper.
	_placed(truck, "metal", Vector3(0, 0.84, 1.36), Vector3(1.7, 0.04, 2.14), Color("2b2a27"))
	for side in [-1.0, 1.0]:
		var x: float = side * 0.9
		_placed(truck, "paint", Vector3(x, 1.1, 1.35), Vector3(0.08, 0.5, 2.18), coat)
		_placed(truck, "paint", Vector3(x, 0.7, 0.67), Vector3(0.08, 0.3, 0.78), coat)
		_placed(truck, "paint", Vector3(x, 0.7, 2.27), Vector3(0.08, 0.3, 0.36), coat)
		_placed(truck, "paint", Vector3(side * 0.88, 1.365, 1.35), Vector3(0.14, 0.03, 2.2), faded)
		_placed(truck, "metal", Vector3(side * 0.72, 0.96, 1.55), Vector3(0.26, 0.24, 0.92), coat.darkened(0.2))
		_placed(truck, "plain", Vector3(side * 0.86, 1.1, 2.465), Vector3(0.12, 0.22, 0.04), Color("4a0f0c"))
	_placed(truck, "paint", Vector3(0, 1.1, 0.28), Vector3(1.72, 0.5, 0.06), coat)
	if wreck:
		_placed(truck, "paint", Vector3(0, 1.1, 2.45), Vector3(1.7, 0.48, 0.06), coat)
		_placed(truck, "chrome", Vector3(0, 1.26, 2.485), Vector3(0.22, 0.04, 0.02), chrome)
	else:
		var drop := deg_to_rad(68)
		_placed(truck, "paint", Vector3(0, 0.86 + 0.24 * cos(drop), 2.45 + 0.24 * sin(drop)), Vector3(1.7, 0.48, 0.06), coat, Vector3(68, 0, 0))
		for side in [-1.0, 1.0]:
			_beam(truck, "metal", Vector3(side * 0.82, 1.3, 2.42), Vector3(side * 0.82, 0.86 + 0.46 * cos(drop), 2.45 + 0.46 * sin(drop)), Vector2(0.01, 0.01), dark)
	_placed(truck, "chrome", Vector3(0, 0.66, 2.56), Vector3(1.88, 0.13, 0.12), chrome.darkened(0.15))
	# What lies in the bed.
	if wreck:
		_placed(truck, "metal", Vector3(0.35, 0.97, 0.9), Vector3(0.6, 0.22, 0.3), Color("5a1f1a"), Vector3(0, 12, 0))
		_placed(truck, "furniture_wood", Vector3(-0.3, 0.93, 1.6), Vector3(0.9, 0.14, 0.32), Color("4a3a2a"), Vector3(0, -24, 0))
	else:
		_wheel(Transform3D(truck.basis * Basis(Vector3.BACK, PI / 2), truck * Vector3(0.2, 0.98, 1.65)), Vector3.ZERO, 0.38, 0.22, Color("50534f"))
		_placed(truck, "paint", Vector3(-0.52, 1.08, 0.75), Vector3(0.18, 0.44, 0.34), Color("3f4a2c"), Vector3(0, 18, 0))
		_placed(truck, "cloth", Vector3(-0.3, 0.92, 2.0), Vector3(1.0, 0.12, 0.7), Color("2c3a33"), Vector3(4, -20, 6))
	# Wheels, or the blocks it stands on.
	if wreck:
		for spot in [Vector3(-0.46, 0.11, -1.75), Vector3(0.46, 0.11, -1.75), Vector3(-0.46, 0.11, 1.55), Vector3(0.46, 0.11, 1.55)]:
			_placed(truck, "concrete", spot, Vector3(0.39, 0.62, 0.2), Color("6e6c66"), Vector3(0, random.randf_range(-6, 6), 0))
		for spot in [Vector3(-0.8, 0.4, -1.75), Vector3(0.8, 0.4, -1.75), Vector3(-0.8, 0.4, 1.55), Vector3(0.8, 0.4, 1.55)]:
			var at: Vector3 = spot
			batch.cylinder(mats["metal"], truck * (at - Vector3(0.03, 0, 0)), 0.17, 0.17, 0.06, Color("4a3b30"), 14, truck.basis * Basis(Vector3.BACK, -PI / 2))
	else:
		_wheel(truck, Vector3(-0.83, 0.4, -1.75), 0.4, 0.24, Color("767974"), deg_to_rad(24))
		_wheel(truck, Vector3(0.83, 0.4, -1.75), 0.4, 0.24, Color("767974"), deg_to_rad(24))
		_wheel(truck, Vector3(-0.83, 0.4, 1.55), 0.4, 0.24, Color("767974"))
		_wheel(truck, Vector3(0.83, 0.4, 1.55), 0.4, 0.24, Color("767974"))
	_shared_dice()
	_solid(truck * Vector3(0, 0.95, 0), Vector3(2.0, 1.9, 5.3), true, yaw)

## Workshop in the north-west with an open front to the south and a side door.
func _build_garage() -> void:
	_chunk("Garage")
	var tin := Color("4a4d48")
	var timber := Color("2f2820")
	var x0 := GARAGE.position.x
	var x1 := GARAGE.end.x
	var z0 := GARAGE.position.y
	var z1 := GARAGE.end.y
	_part("concrete_floor", Vector3(-31, 0.01, -22.3), Vector3(9.9, 0.02, 7.6), Color("5a5853"))
	var slope := func(s: float) -> float: return 2.9 + 0.6 * s / 7.0
	_plank_wall(Vector2(x0, z0), Vector2(x1, z0), 0, 2.9, 0.1, [[2.0, 3.4, 1.1, 2.1], [6.6, 8.0, 1.1, 2.1]], tin, "metal", Callable(), 0.45)
	_plank_wall(Vector2(x0, z0), Vector2(x0, z1), 0, 2.9, 0.1, [], tin, "metal", slope, 0.45)
	_plank_wall(Vector2(x1, z0), Vector2(x1, z1), 0, 2.9, 0.1, [[2.5, 4.5, 0.0, 2.35]], tin, "metal", slope, 0.45)
	for x in [x0, -31.0, x1]:
		_prop("plank_v", Vector3(x, 1.72, z1), Vector3(0.22, 3.45, 0.22), _vary(timber, 0.02))
	_part("siding", Vector3(-31, 3.32, z1), Vector3(10.2, 0.3, 0.2), _vary(timber, 0.02))
	for x in [x0, x1]:
		_part("plank_v", Vector3(x, 1.45, z0), Vector3(0.2, 2.9, 0.2), _vary(timber, 0.02))
	_roof_plane(Vector3(x0 - 0.3, 2.95, z0 - 0.4), Vector3(x1 + 0.3, 2.95, z0 - 0.4), Vector3(x0 - 0.3, 3.68, z1 + 0.6), 8, Color("1b1a19"), Color("3a3b38"), "metal")
	for x in [-34.5, -32.75, -29.25, -27.5]:
		_part("siding", Vector3(x, 3.12, -22.5), Vector3(0.1, 0.16, 7.0), _vary(timber, 0.02), Vector3(-5.2, 0, 0))
	# Workbench with a tool board, a red tool cabinet, a wreck on blocks.
	_station("upgrade", "WERKBANK", "250", Vector3(-28.6, 0, -25.5), -PI / 2, Color("dfce85"))
	_part("siding", Vector3(-30.75, 1.6, -25.9), Vector3(1.5, 1.0, 0.04), Color("4a4133"))
	for i in range(5):
		_part("metal", Vector3(-31.35 + i * 0.3, 1.6 + random.randf_range(-0.2, 0.2), -25.86), Vector3(0.05, random.randf_range(0.3, 0.6), 0.03), Color("6f716c"), Vector3(0, 0, random.randf_range(-20, 20)))
	_farm_prop("toolcab", Vector3(-32.0, 0, -25.6), 0.0)
	_solid(Vector3(-32.0, 0.95, -25.6), Vector3(0.9, 1.9, 0.5))
	_pickup(Vector3(-34.7, 0.2, -23.15), PI, Color("4d5560"), true)
	for i in range(3):
		_haven_model("old_tyre", Vector3(-33.05, 0.11 + i * 0.21, -25.4), i * 0.7, 1.3, Basis(Vector3.RIGHT, PI / 2))
	_solid(Vector3(-33.05, 0.45, -25.4), Vector3(0.8, 0.9, 0.8))
	_barrel(Vector3(-26.55, 0, -25.4), Color("2f4a4a"))
	_barrel(Vector3(-26.55, 0, -24.65), Color("5a3a2a"))
	_fixture("enamel", Vector3(-29.5, 2.45, -22.5), 2.2, 10.0, 0.12, 3.2, true)
	_wall_lamp(Vector3(-31, 3.2, z1 + 0.2), Vector3(0, 0, 1), Color("d8e3ff"), 1.2, 8.5, 0.4)
	lettering("WERKSTATT", Vector3(-28.5, 3.32, z1 + 0.12), 30, Color("b9a36f"))
	_dress_garage()
	_clear_air(Vector3(-31, 1.6, -22.5), Vector3(9.6, 3.0, 6.6))
	# Diesel tank on a steel stand beside the workshop.
	var tank := Vector3(-23.3, 0, -25.0)
	# (v0.98) Henry's model (3.14 x 2.22 x 1.23 m), its lettering is in the texture.
	_farm_model("farm_diesel_tank", tank, 0.0)
	_solid(tank + Vector3(0.1, 1.0, 0), Vector3(2.9, 2.0, 1.22), false)
	_register(tank + Vector3(0, 1.27, 0), Vector3(2.6, 2.54, 1.5))

## Guest cabin in the south-west: one room, a door to the east and one to the north.
func _build_guest_cabin() -> void:
	_chunk("Guest")
	var siding := Color("4f5248")
	var trim := Color("34352e")
	var wood := Color("4b3b2b")
	var x0 := GUEST.position.x
	var x1 := GUEST.end.x
	var z0 := GUEST.position.y
	var z1 := GUEST.end.y
	_floorboards(GUEST, 0.0, [], Color("4a3a2b"))
	var walls := [
		[Vector2(x0, z0), Vector2(x1, z0), [[1.5, 3.5, 0.0, 2.35], [4.6, 6.0, 0.95, 2.2]], 1.0],
		[Vector2(x0, z1), Vector2(x1, z1), [[1.4, 2.8, 0.95, 2.2]], -1.0],
		[Vector2(x0, z0), Vector2(x0, z1), [[2.6, 4.0, 0.95, 2.2]], 1.0],
		[Vector2(x1, z0), Vector2(x1, z1), [[2.5, 4.5, 0.0, 2.35]], -1.0]
	]
	for wall in walls:
		_wall(wall[0], wall[1], 0, 2.8, 0.24, wall[2], siding)
		for opening in wall[2]:
			_trim(wall[0], wall[1], opening, 0.24, trim)
			if opening[2] > 0.3:
				_window_boards(wall[0], wall[1], opening, wall[3], random.randi_range(1, 2), 0.16)
	for corner in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1)]:
		_part("plank_v", Vector3(corner.x, 1.4, corner.y), Vector3(0.3, 2.8, 0.3), _vary(trim, 0.02))
	_part("floor", Vector3(-30, 2.85, 23.25), Vector3(7.9, 0.1, 6.4), Color("241e18"))
	for side in [-1.0, 1.0]:
		var z: float = 23.25 + side * 3.8
		_roof_plane(Vector3(x0 - 0.5, 2.72, z), Vector3(x1 + 0.5, 2.72, z), Vector3(x0 - 0.5, 4.5, 23.25), 9, Color("15171a"), Color("22252a"))
	_part("roof", Vector3(-30, 4.55, 23.25), Vector3(9.2, 0.1, 0.3), Color("1a1c20"))
	for x in [x0, x1]:
		_gable(Vector2(x, z0 - 0.1), Vector2(x, z1 + 0.1), 2.78, 4.38, 0.24, siding)
	_part("stone", Vector3(x1 + 0.7, 0.03, 23.5), Vector3(1.2, 0.06, 2.6), Color("47453f"))
	_station("health", "ERSTE HILFE", "100", Vector3(-28.6, 0, 25.98), PI / 2, Color("f5b68e"))
	_shelf(Vector3(-26.85, 0, 26.19), PI, 1.2, 0.36, 1.9, 4, Color("3f352a"), 0.8, "stores")
	_bed(Vector3(-33.32, 0, 25.2), PI / 2, Color("4a3f37"))
	_table(Vector3(-30.2, 0, 22.6), Vector3(1.1, 0.76, 0.8), wood)
	_chair(Vector3(-30.2, 0, 21.85), 0.0, wood)
	_chair(Vector3(-31.1, 0, 22.6), PI / 2, wood)
	_farm_prop("stove", Vector3(-26.6, 0, 20.6), -PI / 2)
	_solid(Vector3(-26.6, 0.45, 20.6), Vector3(0.6, 0.9, 0.6))
	batch.cylinder(mats["metal"], Vector3(-26.45, 0.9, 20.6), 0.07, 0.07, 4.2, Color("1b1b1a"), 6)
	_farm_prop("wardrobe", Vector3(-33.6, 0, 21.2), PI / 2, 60.0, Vector3(0.88, 1, 1))
	_solid(Vector3(-33.6, 1.0, 21.2), Vector3(0.55, 2.0, 1.4))
	_persian_rug(Vector3(-30.2, 0, 24.2), Vector2(2.6, 1.8), "rug_red")
	_fixture("lantern", Vector3(-30.0, 2.25, 23.4), 2.6, 6.5, 0.15, 2.8)
	_wall_lamp(Vector3(x1 + 0.2, 2.5, 25.0), Vector3(1, 0, 0), Color("ffc27c"), 1.2, 7.0, 0.25)
	_dress_guest()
	_clear_air(Vector3(-30, 1.4, 23.25), Vector3(7.6, 2.7, 6.1))

## Tool shed in the south-east with its door towards the house.
func _build_shed() -> void:
	_chunk("Shed")
	var planks := Color("3d3830")
	var x0 := SHED.position.x
	var x1 := SHED.end.x
	var z0 := SHED.position.y
	var z1 := SHED.end.y
	_floorboards(SHED, 0.0, [], Color("43372b"))
	var slope := func(s: float) -> float: return 2.65 - 0.45 * s / 3.6
	_plank_wall(Vector2(x0, z0), Vector2(x1, z0), 0, 2.65, 0.1, [[1.5, 3.5, 0.0, 2.35]], planks)
	_plank_wall(Vector2(x0, z1), Vector2(x1, z1), 0, 2.2, 0.1, [], planks)
	_plank_wall(Vector2(x0, z0), Vector2(x0, z1), 0, 2.2, 0.1, [[1.2, 2.4, 1.0, 2.0]], planks, "plank_v", slope)
	_plank_wall(Vector2(x1, z0), Vector2(x1, z1), 0, 2.2, 0.1, [], planks, "plank_v", slope)
	_roof_plane(Vector3(x0 - 0.3, 2.22, z1 + 0.4), Vector3(x1 + 0.3, 2.22, z1 + 0.4), Vector3(x0 - 0.3, 2.78, z0 - 0.5), 5, Color("1b1a19"), Color("3b322b"), "metal")
	_shelf(Vector3(27.25, 0, 25.34), PI, 3.6, 0.4, 1.8, 3, Color("3f352a"), 0.75, "boxes")
	_farm_prop("gardentools", Vector3(29.1, 0, 23.35), -PI / 2).rotate_z(-0.13)
	_fixture("enamel", Vector3(27.2, 1.95, 23.7), 1.5, 4.5, 0.3, 2.4)
	_wall_lamp(Vector3(27.5, 2.5, z0 - 0.17), Vector3(0, 0, -1), Color("ffc27c"), 1.0, 6.5, 0.3)
	_dress_shed()
	_clear_air(Vector3(27.25, 1.2, 23.8), Vector3(4.2, 2.3, 3.3))
	_woodpile(Vector3(30.5, 0, 23.8), 0.0, 6, 4)
	_farm_prop("stump", Vector3(24.0, 0, 20.4), 0.7)
	_solid(Vector3(24.0, 0.25, 20.4), Vector3(0.6, 0.5, 0.6))

# ---------------------------------------------------------------- yard

## Split-rail fence; it stops bodies, shots pass between the rails.
## A fence that is not `standing` is worked out but not built. That is what became of the
## fence around the yard, which was taken away so that the infected can come in from
## everywhere: everything random that is built after it stays exactly where it was.
func _fence(from: Vector2, to: Vector2, standing: bool = true) -> void:
	if standing:
		_yard_chunk(Vector3((from.x + to.x) * 0.5, 0, (from.y + to.y) * 0.5))
		fence_lines.append([from, to])
	var length := from.distance_to(to)
	var direction := (to - from) / length
	var along_x := absf(direction.x) > 0.5
	var count := int(ceil(length / 2.4))
	var pieces: Array[MeshBatch] = []
	for i in range(count):
		pieces.append(MeshBatch.new())
	for i in range(count + 1):
		var p := from + direction * (length * i / count)
		var paint := _vary(Color("3b362f"), 0.04)
		var lean := Basis.from_euler(Vector3(deg_to_rad(random.randf_range(-5, 5)), 0, deg_to_rad(random.randf_range(-5, 5))))
		if standing:
			pieces[mini(i, count - 1)].box(mats["plank_v"], Vector3(p.x, 0.62, p.y), Vector3(0.12, 1.3, 0.12), paint, lean)
	for height in [0.42, 0.98]:
		for i in range(count):
			if random.randf() < 0.13:
				continue
			var a := from + direction * (length * i / count)
			var b := from + direction * (length * (i + 1) / count)
			var mid := (a + b) * 0.5
			var span := a.distance_to(b) + 0.12
			var sag := deg_to_rad(random.randf_range(-2.5, 2.5))
			var lift := random.randf_range(-0.03, 0.03)
			var tint := _vary(Color("464037"), 0.05)
			if not standing:
				continue
			if along_x:
				pieces[i].box(mats["siding"], Vector3(mid.x, height + lift, mid.y), Vector3(span, 0.11, 0.035), tint, Basis(Vector3.BACK, sag))
			else:
				pieces[i].box(mats["siding"], Vector3(mid.x, height + lift, mid.y), Vector3(0.035, 0.11, span), tint, Basis(Vector3.RIGHT, sag))
	if not standing:
		return
	for i in range(count):
		var parts := pieces[i].commit(self, "Fence_%d_%d_" % [fence_lines.size(), i])
		for part in parts:
			part.visibility_range_end = 90.0
			part.visibility_range_end_margin = 8.0
		fence_sections.append({"from": from + direction * (length * i / count), "to": from + direction * (length * (i + 1) / count), "line": fence_lines.size() - 1, "nodes": parts})
	var centre := (from + to) * 0.5
	_rail_solid(Vector3(centre.x, 0.65, centre.y), Vector3(length, 1.3, 0.14) if along_x else Vector3(0.14, 1.3, length))

## A dead tree in the yard. It is planted as a model in _build_forest; the branches of
## the old drawn one still roll their dice, so that everything after it stays as it was.
func _dead_tree(pos: Vector3, height: float) -> void:
	_ghost(func() -> void:
		var bark := _vary(Color("211d19"), 0.02)
		var lean := Basis.from_euler(Vector3(deg_to_rad(random.randf_range(-6, 6)), random.randf() * TAU, deg_to_rad(random.randf_range(-6, 6))))
		batch.cylinder(mats["plank_v"], pos, 0.34, 0.11, height, bark, 8, lean)
		for i in range(8):
			var start := pos + lean * Vector3(0, height * random.randf_range(0.42, 0.97), 0)
			var yaw := random.randf() * TAU
			var tilt := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(random.randf_range(38, 72)))
			var length := random.randf_range(1.3, 3.0)
			batch.cylinder(mats["plank_v"], start, 0.085, 0.03, length, bark, 5, tilt, false)
			var tip := start + tilt * Vector3(0, length * 0.62, 0)
			for twig in range(2):
				var twig_tilt := Basis(Vector3.UP, yaw + random.randf_range(-1.1, 1.1)) * Basis(Vector3.RIGHT, deg_to_rad(random.randf_range(20, 60)))
				batch.cylinder(mats["plank_v"], tip, 0.035, 0.008, length * random.randf_range(0.4, 0.7), bark, 4, twig_tilt, false)
	)
	yard_trees.append([pos, height, true])
	_solid(pos + Vector3(0, 1.5, 0), Vector3(0.55, 3.0, 0.55))

## A fir in the yard, planted as a model like the dead trees.
func _conifer(pos: Vector3, height: float) -> void:
	_ghost(func() -> void:
		batch.cylinder(mats["plank_v"], pos, 0.28, 0.1, height * 0.85, Color("16120f"), 6)
		for tier in range(4):
			var width := height * (0.25 - tier * 0.05)
			batch.cylinder(mats["plain"], pos + Vector3(0, height * (0.2 + tier * 0.17), 0), width, 0.0, height * 0.36, _vary(Color("0c1711"), 0.01), 7, Basis(Vector3.UP, random.randf() * TAU))
	)
	yard_trees.append([pos, height, false])
	_solid(pos + Vector3(0, 1.5, 0), Vector3(0.6, 3.0, 0.6))

func _pole(pos: Vector3) -> Vector3:
	_yard_chunk(pos)
	pole_spots.append(pos)
	batch.cylinder(mats["plank_v"], pos, 0.15, 0.11, 8.2, Color("27221d"), 7, Basis(Vector3.BACK, deg_to_rad(random.randf_range(-2.5, 2.5))))
	_part("siding", pos + Vector3(0, 7.6, 0), Vector3(1.7, 0.12, 0.1), Color("27221d"))
	for x in [-0.7, 0.7]:
		_part("plain", pos + Vector3(x, 7.72, 0), Vector3(0.06, 0.12, 0.06), Color("6b7069"))
	_solid(pos + Vector3(0, 2.0, 0), Vector3(0.34, 4.0, 0.34))
	return pos + Vector3(0, 7.75, 0)

func _wire(from: Vector3, to: Vector3, sag: float) -> void:
	var previous := from
	for i in range(1, 9):
		var t := i / 8.0
		var point := from.lerp(to, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var span := point - previous
		batch.box(mats["plain"], (point + previous) * 0.5, Vector3(0.018, 0.018, span.length() + 0.01), Color("050505"), Basis.looking_at(span.normalized(), Vector3.UP))
		previous = point

## Street lamp on an arm of a power pole.
func _pole_lamp(pos: Vector3, toward: Vector3, color: Color, energy: float, flicker: float) -> void:
	_yard_chunk(pos)
	var out := toward.normalized()
	batch.box(mats["metal"], pos + Vector3(0, 6.3, 0) + out * 0.6, Vector3(0.06, 0.06, 1.2), Color("1b1b1a"), Basis.looking_at(out, Vector3.UP))
	_part("metal", pos + Vector3(0, 6.24, 0) + out * 1.15, Vector3(0.34, 0.1, 0.34), Color("1b1b1a"))
	_glow_box(pos + Vector3(0, 6.17, 0) + out * 1.15, Vector3(0.2, 0.05, 0.2), color, 5.0)
	_spot(pos + Vector3(0, 6.1, 0) + out * 1.15, Vector3.DOWN, color, energy * 1.8, 15.0, 66.0, flicker, 1.5, 55.0)

## Old red farm tractor with its bonnet towards local -z: big lugged tyres at the back,
## rounded bonnet, a roll bar with a canopy, a hitch at the rear.
func _tractor(pos: Vector3, yaw: float) -> void:
	_yard_chunk(pos)
	# The old tractor rolled five dice for its paint; they are still rolled.
	for i in range(5):
		random.randf()
	# (v0.98) Henry's model (2.3 x 2.5 x 3.7 m), bonnet towards local -z.
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	_farm_model("farm_tractor", frame * Vector3(0, 0, -0.2), yaw)
	_solid(frame * Vector3(0, 0.72, -1.15), Vector3(1.8, 1.44, 1.8), false, yaw)
	_solid(frame * Vector3(0, 1.25, 0.7), Vector3(2.3, 2.5, 1.9), false, yaw)
	_register(frame * Vector3(0, 1.0, -0.2), Vector3(2.1, 2.0, 3.6), yaw)

## A single model of the farm from assets/models, its foot at the origin.
func _farm_model(id: String, pos: Vector3, yaw: float) -> Node3D:
	var piece: Node3D = (load("res://assets/models/%s.glb" % id) as PackedScene).instantiate()
	piece.name = id
	piece.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	add_child(piece)
	return piece

## A piece of furniture or a small thing from Meshy (tools/blender_farm_props.py: the
## middle of its foot at the origin, its front local +z). `reach` is how far it is drawn.
## `stretch` scales it, e.g. where an older box had another size.
func _farm_prop(id: String, pos: Vector3, yaw: float, reach: float = 60.0, stretch: Vector3 = Vector3.ONE) -> Node3D:
	var path := "res://assets/models/farm/farm_%s.glb" % id
	if not model_scenes.has(path):
		model_scenes[path] = load(path)
	var piece: Node3D = (model_scenes[path] as PackedScene).instantiate()
	piece.name = "farm_" + id
	piece.set_meta("prop", id)
	piece.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(stretch), pos)
	for part in piece.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		mesh.visibility_range_end = reach
		mesh.visibility_range_end_margin = 4.0
		if reach < 30.0:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece

func _trailer(pos: Vector3, yaw: float) -> void:
	_yard_chunk(pos)
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	# (Its drawbar points to local -z; the bed lies behind the middle of the model.)
	_farm_prop("trailer", frame * Vector3(0, 0, -0.62), yaw + PI, 110.0, Vector3(1, 1, 1.1))
	for i in range(6):
		var bale := frame * Vector3(-0.47 + (i % 2) * 0.94, 0.95, -1.1 + floori(i * 0.5) * 1.22)
		var tint := _vary(Color("5b4d2c"), 0.035)
		var turn := frame.basis * Basis(Vector3.UP, random.randf_range(-0.08, 0.08))
		if not _bale_model(Transform3D(turn, bale), tint):
			batch.box(mats["straw"], bale + Vector3(0, 0.36, 0), Vector3(0.9, 0.72, 1.2), tint, turn)
	var top_tint := _vary(Color("5b4d2c"), 0.035)
	if not _bale_model(Transform3D(frame.basis * Basis(Vector3.UP, 0.5), frame * Vector3(0.1, 1.67, -0.3)), top_tint):
		batch.box(mats["straw"], frame * Vector3(0.1, 2.0, -0.3), Vector3(0.9, 0.72, 1.2), top_tint, frame.basis * Basis(Vector3.UP, 0.5))
	_solid(frame * Vector3(0, 1.0, 0), Vector3(2.2, 2.0, 3.7), true, yaw)

func _build_yard() -> void:
	# Where the fence around the yard used to stand. It is gone (see _fence): the yard lies
	# open to the forest, and the infected come in wherever they like.
	var x0 := YARD.position.x
	var x1 := YARD.end.x
	var z0 := YARD.position.y
	var z1 := YARD.end.y
	for span in [[-44, -30], [-26, -14], [-14, -2], [2, 14], [14, 25], [29, 44]]:
		_fence(Vector2(span[0], z0), Vector2(span[1], z0), OUTER_FENCE)
	for span in [[-44, -29], [-25, -14], [-14, -3], [3, 13], [13, 23], [27, 44]]:
		_fence(Vector2(span[0], z1), Vector2(span[1], z1), OUTER_FENCE)
	for span in [[-40, -27], [-23, -10], [-10, 3], [7, 19], [19, 31], [35, 48]]:
		_fence(Vector2(x0, span[0]), Vector2(x0, span[1]), OUTER_FENCE)
	for span in [[-40, -36], [-32, -16], [-16, 0], [4, 16], [16, 28], [32, 48]]:
		_fence(Vector2(x1, span[0]), Vector2(x1, span[1]), OUTER_FENCE)
	# Gate over the road with the farm sign; the broken gate lies beside it.
	_yard_chunk(Vector3(0, 0, 48))
	for x in [-3.2, 3.2]:
		_prop("plank_v", Vector3(x, 1.8, 48), Vector3(0.26, 3.6, 0.26), Color("2f2820"))
	_part("siding", Vector3(0, 3.5, 48), Vector3(6.9, 0.24, 0.2), Color("2f2820"))
	_part("siding", Vector3(0, 2.92, 48), Vector3(2.7, 0.72, 0.05), Color("4b4335"), Vector3(0, 0, -3))
	for x in [-1.1, 1.1]:
		_part("plain", Vector3(x, 3.32, 48), Vector3(0.015, 0.2, 0.015), Color("0c0c0c"))
	var farm_sign := lettering("HOF 19\nSPERRZONE", Vector3(0, 2.92, 47.96), 26, Color("b9a36f"))
	farm_sign.rotation = Vector3(0, PI, deg_to_rad(3))
	_part("siding", Vector3(-2.4, 0.08, 49.6), Vector3(2.8, 0.06, 1.1), Color("403a32"), Vector3(4, 28, 0))
	# Crashed pickup on the road; one headlight still burns towards the house.
	var crash := Vector3(2.8, 0, 28.0)
	_yard_chunk(crash)
	_ghost(func() -> void: _pickup(crash, deg_to_rad(11), Color("3c4a48"), false))
	_farm_prop("pickup", crash, deg_to_rad(11) + PI, 110.0)
	var truck := Transform3D(Basis(Vector3.UP, deg_to_rad(11)), crash)
	_glow_ball(truck * Vector3(-0.84, 0.82, -2.42), 0.09, Color("fff1cf"), 7.0)
	var beam := SpotLight3D.new()
	beam.name = "Headlight"
	beam.transform = truck * Transform3D(Basis.from_euler(Vector3(deg_to_rad(-2), 0, 0)), Vector3(-0.84, 0.84, -2.6))
	beam.light_color = Color("f3ecd6")
	beam.light_energy = 4.5
	beam.spot_range = 24
	beam.spot_angle = 26
	beam.spot_attenuation = 1.1
	beam.shadow_enabled = true
	beam.shadow_bias = 0.06
	beam.light_volumetric_fog_energy = 0.8
	beam.distance_fade_enabled = true
	beam.distance_fade_begin = 60.0
	beam.distance_fade_length = 14.0
	beam.distance_fade_shadow = 46.0
	add_child(beam)
	flickers.append({"light": beam, "energy": 4.5, "amount": 0.2, "offset": 41.0, "wired": false})
	# Power line along the road, with branches to the barn and to the workshop.
	var spots := {"a1": Vector3(-5.0, 0, 46.5), "a2": Vector3(-5.3, 0, 33.5), "a3": Vector3(-5.6, 0, 20.5), "b1": Vector3(15.5, 0, 17.5), "b2": Vector3(20.5, 0, -9.0), "c1": Vector3(-20.5, 0, 17.0), "c2": Vector3(-21.5, 0, -10.0)}
	var tops := {}
	for key in spots:
		tops[key] = _pole(spots[key])
	_yard_chunk(Vector3(0, 0, 30))
	for offset in [-0.7, 0.7]:
		var shift := Vector3(offset, 0, 0)
		_wire(tops["a1"] + shift, tops["a2"] + shift, 0.7)
		_wire(tops["a2"] + shift, tops["a3"] + shift, 0.7)
		_wire(tops["a1"] + shift, tops["a1"] + shift + Vector3(0, -0.4, 14), 0.9)
		_wire(tops["b1"] + shift, tops["b2"] + shift, 1.0)
		_wire(tops["c1"] + shift, tops["c2"] + shift, 1.0)
	_wire(tops["a3"], tops["b1"], 0.9)
	_wire(tops["a3"], tops["c1"], 0.8)
	_wire(tops["a3"], Vector3(-12.9, 6.0, 9.4), 0.5)
	_wire(tops["b2"], Vector3(23.2, 4.3, -12.3), 0.3)
	_wire(tops["c1"], Vector3(-26.1, 4.2, 23.25), 0.3)
	_wire(tops["c2"], Vector3(-26.2, 3.5, -19.2), 0.4)
	_pole_lamp(spots["a2"], Vector3(1, 0, 0), Color("d8e3ff"), 2.4, 0.5)
	_pole_lamp(spots["b1"], Vector3(-1, 0, -0.4), Color("ffc27c"), 2.2, 0.15)
	_pole_lamp(spots["b2"], Vector3(-1, 0, 0.5), Color("ffc27c"), 2.2, 0.2)
	_pole_lamp(spots["c2"], Vector3(-0.6, 0, -1), Color("d8e3ff"), 2.0, 0.4)
	# Trees inside the yard break up the long sight lines. They keep clear of the
	# helicopter's landing zone in the south-west and of the bunker in the north yard.
	for tree in [[-22.5, -6.5, 8.0], [17.0, 27.0, 6.5], [-13.0, -23.0, 7.5], [9.0, -30.5, 7.0], [31.0, 2.5, 7.0], [-38.0, 15.0, 8.0], [7.5, 43.0, 6.5], [-11.0, 43.5, 7.0]]:
		_dead_tree(Vector3(tree[0], 0, tree[1]), tree[2])
	for tree in [[-29.0, 33.0, 11.0], [15.5, 23.5, 10.0], [-39.0, 2.0, 12.0], [-37.0, -12.0, 13.0], [-13.5, -33.5, 12.0], [16.0, -33.0, 11.0], [40.0, 21.0, 12.0], [36.0, 41.0, 13.0], [-17.0, 43.0, 12.0], [-39.0, 40.0, 11.0], [8.0, 36.5, 10.0], [-12.5, -17.5, 11.0], [38.0, -36.0, 12.0], [-26.0, 36.0, 12.0]]:
		_conifer(Vector3(tree[0], 0, tree[1]), tree[2])
	# Stone well with a bench.
	var well := Vector3(-19.0, 0, 13.0)
	_yard_chunk(well)
	_farm_prop("well", well, 0.35, 110.0)
	_solid(well + Vector3(0, 0.5, 0), Vector3(1.9, 1.0, 1.9))
	_prop("siding", well + Vector3(2.4, 0.24, 1.2), Vector3(0.5, 0.48, 1.8), Color("43372b"))
	# Outhouse west of the house.
	var outhouse := Vector3(-24.5, 0, -4.0)
	_yard_chunk(outhouse)
	_farm_prop("outhouse", outhouse, PI / 2, 110.0)
	_solid(outhouse + Vector3(0, 1.1, 0), Vector3(1.2, 2.2, 1.2))
	# Vegetable patch with pumpkins and the scarecrow.
	var crow := Vector3(17.5, 0, 37.2)
	_yard_chunk(crow)
	_mask_rect(Rect2(12, 32.2, 11.5, 9.2), 2)
	for i in range(6):
		_part("ground", Vector3(17.6 + random.randf_range(-0.3, 0.3), 0.05, 33.0 + i * 1.5), Vector3(10.4, 0.14, 0.75), _vary(Color("332a20"), 0.02), Vector3(0, random.randf_range(-1.5, 1.5), 0))
	for i in range(8):
		var radius := random.randf_range(0.16, 0.27)
		var spot := Vector3(random.randf_range(13.0, 22.5), 0.05, 33.0 + (i % 6) * 1.5 + random.randf_range(-0.2, 0.2))
		_vary(Color("7a4a1c"), 0.04)
		_farm_prop("pumpkin", spot, i * 2.4, 60.0, Vector3.ONE * radius * 4.0)
	_farm_prop("scarecrow", crow - Vector3(0, 0.04, 0), PI + 0.15, 110.0)
	_solid(crow + Vector3(0, 1.0, 0), Vector3(0.3, 2.0, 0.3))
	# Paddock east of the house with a trough and round bales.
	_fence(Vector2(23, -5.5), Vector2(30, -5.5))
	_fence(Vector2(33, -5.5), Vector2(41, -5.5))
	_fence(Vector2(23, -5.5), Vector2(23, -1))
	_fence(Vector2(23, 3), Vector2(23, 9))
	_fence(Vector2(23, 9), Vector2(41, 9))
	_fence(Vector2(41, -5.5), Vector2(41, 9))
	_yard_chunk(Vector3(36, 0, 2))
	_farm_prop("trough", Vector3(39.6, 0, 1.0), PI / 2, 80.0)
	_solid(Vector3(39.6, 0.3, 1.0), Vector3(0.7, 0.6, 2.4))
	_round_bale(Vector3(35.5, 0, 4.5), 0.4)
	_round_bale(Vector3(33.0, 0, 6.3), 1.3)
	_round_bale(Vector3(36.8, 0, -2.6), -0.5)
	# Silo beside the barn.
	var silo := Vector3(38.9, 0, -24.5)
	_yard_chunk(silo)
	batch.cylinder(mats["metal"], silo, 2.2, 2.2, 10.0, Color("4b4e4c"), 18)
	for band in range(6):
		batch.cylinder(mats["metal"], silo + Vector3(0, 0.8 + band * 1.7, 0), 2.24, 2.24, 0.1, Color("2c2d2b"), 18, Basis.IDENTITY, false)
	batch.cylinder(mats["metal"], silo + Vector3(0, 10.0, 0), 2.3, 0.25, 1.6, Color("35312c"), 18)
	for rail in [-0.2, 0.2]:
		_part("metal", silo + Vector3(-2.27, 5.0, rail), Vector3(0.04, 10.0, 0.04), Color("1b1b1a"))
	for rung in range(24):
		_part("metal", silo + Vector3(-2.27, 0.4 + rung * 0.4, 0), Vector3(0.03, 0.03, 0.4), Color("1b1b1a"))
	_round_solid(silo, 2.2, 10.0)
	# Water tower behind the workshop.
	var tower := Vector3(-38.5, 0, -33.0)
	_yard_chunk(tower)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at: Vector2 = corner
		_part("plank_v", tower + Vector3(at.x * 1.75, 3.5, at.y * 1.75), Vector3(0.2, 7.1, 0.2), Color("2f2820"), Vector3(at.y * 3.0, 0, -at.x * 3.0))
		_solid(tower + Vector3(at.x * 1.85, 1.5, at.y * 1.85), Vector3(0.3, 3.0, 0.3))
	for height in [2.4, 4.9]:
		for side in [-1.0, 1.0]:
			var reach: float = 1.85 - height * 0.05
			_part("siding", tower + Vector3(0, height, side * reach), Vector3(reach * 2.0, 0.12, 0.08), Color("2a231c"))
			_part("siding", tower + Vector3(side * reach, height, 0), Vector3(0.08, 0.12, reach * 2.0), Color("2a231c"))
	_part("siding", tower + Vector3(0, 7.05, 0), Vector3(4.3, 0.14, 4.3), Color("2a231c"))
	batch.cylinder(mats["plank_v"], tower + Vector3(0, 7.12, 0), 2.0, 2.0, 2.8, Color("3a3128"), 14)
	for band in [7.5, 8.5, 9.5]:
		batch.cylinder(mats["metal"], tower + Vector3(0, band, 0), 2.03, 2.03, 0.08, Color("1b1b1a"), 14, Basis.IDENTITY, false)
	batch.cylinder(mats["roof"], tower + Vector3(0, 9.92, 0), 2.25, 0.1, 1.3, Color("22252a"), 14)
	_part("metal", tower + Vector3(0, 3.5, 0), Vector3(0.14, 7.0, 0.14), Color("23221f"))
	# Tractor with a loaded hay trailer in the north yard.
	_tractor(Vector3(11.0, 0, -21.0), -PI / 2)
	_trailer(Vector3(6.2, 0, -21.2), -PI / 2 + 0.12)
	# Hay, firewood, crates and barrels as cover between the buildings.
	_yard_chunk(Vector3(25, 0, -10))
	_bale(Vector3(24.6, 0, -9.8), 0.1)
	_bale(Vector3(25.7, 0, -9.9), -0.08)
	_bale(Vector3(25.15, 0.73, -9.85), 0.3, false)
	_bale(Vector3(33.4, 0, -10.3), 1.5)
	_bale(Vector3(33.5, 0, -9.1), 1.62)
	_yard_chunk(Vector3(-6.5, 0, 25))
	_bale(Vector3(-6.5, 0, 25.0), 0.3)
	_bale(Vector3(-5.5, 0, 25.4), 0.22)
	_bale(Vector3(-6.0, 0.73, 25.2), 0.6, false)
	_bale(Vector3(-7.1, 0, 26.4), 1.4)
	_round_bale(Vector3(-27.0, 0, 9.0), 0.8)
	_round_bale(Vector3(-28.6, 0, 10.6), 0.2)
	_yard_chunk(Vector3(-14, 0, 8))
	_woodpile(Vector3(-14.0, 0, 7.95), 0.0, 6, 4)
	_barrel(Vector3(-13.6, 0, 9.75))
	_yard_chunk(Vector3(0, 0, -10))
	_crate(Vector3(-0.8, 0, -10.0), Vector3(1.0, 0.9, 1.0), Color("4f4636"), 0.2)
	_barrel(Vector3(0.35, 0, -9.75))
	_barrel(Vector3(-18.5, 0, -9.2), Color("3d4438"))
	_barrel(Vector3(-19.2, 0, -8.7))
	_crate(Vector3(-24.2, 0, -17.5), Vector3(1.1, 0.9, 1.1), Color("4a4133"), 0.4)
	# Old cart in the south yard and the doghouse by the porch.
	var cart := Transform3D(Basis(Vector3.UP, 0.5), Vector3(10.0, 0, 28.5))
	_yard_chunk(cart.origin)
	_farm_prop("cart", cart * Vector3(0, 0, -0.3), 0.5 + PI, 90.0)
	_solid(cart * Vector3(0, 0.65, 0), Vector3(2.0, 1.3, 2.7), true, 0.5)
	_yard_chunk(Vector3(8.8, 0, 9.8))
	_farm_prop("doghouse", Vector3(8.8, 0, 9.9), 0.0)
	_solid(Vector3(8.8, 0.4, 9.8), Vector3(0.9, 0.8, 1.1))

# ---------------------------------------------------------------- basement

## The fluid of a specimen tank: thin where one looks straight into it, so that what
## floats in it can be made out, and dense and bright towards its edge and towards the
## lamp rings in foot and cap. `low` and `tall` are the column in the world; `thin` is
## 1 for what has run out over a floor and lies there as a film.
const LAB_FLUID := """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.16, 0.85, 0.26);
uniform float power = 1.0;
uniform float low = -3.18;
uniform float tall = 2.0;
uniform float thin = 0.0;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.6);
	float level = clamp((world.y - low) / tall, 0.0, 1.0);
	float ends = pow(abs(level * 2.0 - 1.0), 3.0);
	float veil = 0.5 + 0.5 * sin(world.y * 6.0 - TIME * 0.6 + 2.0 * sin(world.x * 3.1 + world.z * 2.7 + TIME * 0.23));
	ALBEDO = tint * (0.62 + 0.75 * ends + 0.55 * edge + 0.07 * veil) * power * (1.0 - 0.4 * thin);
	ALPHA = clamp(0.2 + 0.42 * edge + 0.14 * ends, 0.0, 1.0) * (1.0 - 0.55 * thin);
}
"""
## Strings of bubbles that rise through the fluid, drawn on a tube inside it. `radius`
## is that of the tube: with it every tank is told from its neighbours.
const LAB_BUBBLES := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float power = 1.0;
uniform float radius = 0.34;
varying vec3 world;
varying vec3 outward;
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	outward = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 out_now = normalize(outward);
	float tank = hash(floor((world.xz - out_now.xz * radius) * 2.0 + 0.5));
	float around = (atan(out_now.x, out_now.z) / 6.2831853 + 0.5) * 12.0;
	float column = floor(around);
	float seed = hash(vec2(column, tank * 31.0));
	float y = world.y * 9.0 - TIME * mix(2.2, 4.0, fract(seed * 13.0)) + seed * 10.0;
	float cell = floor(y);
	float size = mix(0.07, 0.19, hash(vec2(cell * 3.1, column + tank)));
	float sway = 0.5 + 0.22 * sin(cell * 1.7 + TIME * 1.6);
	float bubble = smoothstep(size, size * 0.4, length(vec2((fract(around) - sway) * 1.6, fract(y) - 0.5)));
	float there = step(0.76, seed) * step(0.45, hash(vec2(cell, column + tank * 17.0)));
	ALBEDO = vec3(0.7, 1.0, 0.78) * bubble * there * 0.4 * power;
}
"""
## Signal lights. The colour of a vertex is the light's colour, and its alpha says how it
## blinks: 1 burns steadily, above 0.5 it flickers like a busy drive, above 0.25 it blinks
## evenly, below that it is dark and flashes now and then. (See _led.)
const LAB_BLINK := """shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float power = 1.0;
void fragment() {
	float code = COLOR.a;
	float seed = fract(code * 91.7);
	float on = 1.0;
	if (code < 0.985) {
		if (code > 0.5) {
			float tick = floor(TIME * mix(6.0, 20.0, seed) + seed * 40.0);
			on = step(0.42, fract(sin(tick * 12.9898 + seed * 78.233) * 43758.5453));
		} else if (code > 0.25) {
			on = step(0.5, fract(TIME * mix(0.6, 1.6, seed) + seed));
		} else {
			on = step(0.86, fract(TIME * mix(0.25, 0.6, seed) + seed * 3.0));
		}
	}
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * 2.42 * (0.05 + 0.95 * on) * power;
}
"""
## What the screens show. The four corners of a screen carry, as their colour, where they
## are on it (red and green: 0,0 is its upper left corner), which picture it shows (blue,
## in fifteenths) and a number that makes it differ from others of its kind (alpha).
## (See _screen.) The pictures: 0 lines of text that scroll, 1 a heartbeat (a flat line
## from 0.5 on), 2 a bar chart, 3 a turning double helix, 4 a warning, 5 the servers being
## wiped, 6 snow, 7 a camera without a signal, 8 a board of sectors, 9 the lanes of a
## sequencer. (A warning whose number is below 0.2 has no lines of writing in it: its
## words are put there as lettering.)
const LAB_SCREEN := """shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float power = 1.0;
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float box(vec2 uv, vec2 low, vec2 high) {
	vec2 inside = step(low, uv) * step(uv, high);
	return inside.x * inside.y;
}
// Lines of something like writing. `fine` is 1 where a line is big enough to be made out
// and falls to 0 where it would only flicker: there it turns into an even grey.
float writing(vec2 at, float rows, float letters, float seed, float fine) {
	float line = floor(at.y * rows);
	float along = fract(at.y * rows);
	float reach = 0.3 + 0.65 * hash(vec2(line, seed));
	float ink = step(0.24, hash(vec2(floor(at.x * letters), line + seed * 9.0))) * step(0.14, fract(at.x * letters));
	float sharp = step(0.3, along) * step(along, 0.74) * ink * step(at.x, reach) * step(0.0, at.x);
	return mix(0.12, sharp, fine);
}
float heartbeat(float x) {
	float p = 0.1 * exp(-pow((x - 0.18) * 28.0, 2.0));
	p -= 0.12 * exp(-pow((x - 0.3) * 70.0, 2.0));
	p += 0.75 * exp(-pow((x - 0.33) * 60.0, 2.0));
	p -= 0.22 * exp(-pow((x - 0.37) * 60.0, 2.0));
	p += 0.16 * exp(-pow((x - 0.58) * 16.0, 2.0));
	return p;
}
void fragment() {
	vec2 uv = COLOR.rg;
	int style = int(round(COLOR.b * 15.0));
	float seed = COLOR.a;
	float fine = 1.0 - clamp(max(fwidth(uv.x), fwidth(uv.y)) * 45.0 - 0.25, 0.0, 1.0);
	vec3 teal = vec3(0.3, 1.0, 0.72);
	vec3 cold = vec3(0.6, 0.9, 1.0);
	vec3 lit = vec3(0.0);
	if (style == 0) {
		float head = box(uv, vec2(0.0), vec2(1.0, 0.1));
		float text = writing(vec2((uv.x - 0.05) / 0.9, uv.y + floor(TIME * (0.7 + seed)) / 13.0), 13.0, 42.0, seed, fine) * box(uv, vec2(0.05, 0.14), vec2(0.95, 0.9));
		float cursor = box(uv, vec2(0.05, 0.91), vec2(0.08, 0.96)) * step(0.5, fract(TIME * 1.3));
		lit = teal * (head * 0.2 + box(uv, vec2(0.03, 0.03), vec2(0.3, 0.07)) * 0.5 + text * 0.85 + cursor);
	} else if (style == 1) {
		bool dead = seed >= 0.5;
		vec3 ink = dead ? vec3(1.0, 0.25, 0.18) : vec3(0.35, 1.0, 0.5);
		float x = uv.x / 0.74;
		float beat = dead ? 0.0 : heartbeat(fract(x * 2.5 + seed * 5.0));
		// The line fades behind the point that draws it.
		float age = mix(1.0, 0.12, fract(TIME * 0.22 + seed - x)) * step(x, 1.0);
		float trace = smoothstep(0.024, 0.007, abs(uv.y - (0.42 - beat * 0.3))) * age;
		float breath = smoothstep(0.02, 0.006, abs(uv.y - (0.8 - (dead ? 0.0 : 0.05 * sin(x * 9.0 + seed * 3.0))))) * age * 0.5;
		float rule = (step(0.96, fract(uv.x * 12.0)) + step(0.96, fract(uv.y * 8.0))) * 0.06 * step(x, 1.0) * fine;
		float digits = box(uv, vec2(0.79, 0.12), vec2(0.96, 0.4)) * step(0.3, hash(floor(uv * vec2(22.0, 9.0)) + floor(TIME * (dead ? 0.0 : 1.0)) + seed));
		float notes = writing(vec2((uv.x - 0.79) / 0.19, (uv.y - 0.5) / 0.4), 5.0, 9.0, seed, fine) * box(uv, vec2(0.79, 0.5), vec2(0.98, 0.9));
		float alarm = dead ? step(0.5, fract(TIME * 1.4)) : 1.0;
		lit = ink * (rule + trace * 1.3 + breath + (digits * 0.9 + notes * 0.5) * alarm);
	} else if (style == 2) {
		float bar = floor(uv.x * 12.0);
		float level = 0.15 + 0.7 * hash(vec2(bar, seed * 50.0)) * (0.75 + 0.25 * sin(TIME * (0.5 + hash(vec2(bar, 3.0))) + bar));
		float fill = step(1.0 - level, (uv.y - 0.12) / 0.8) * step(0.18, fract(uv.x * 12.0)) * box(uv, vec2(0.02, 0.12), vec2(0.98, 0.92));
		float rule = step(0.94, fract(uv.y * 6.0)) * 0.08 * fine;
		lit = vec3(1.0, 0.72, 0.25) * (fill * 0.8 + rule) + teal * box(uv, vec2(0.03, 0.03), vec2(0.4, 0.07)) * 0.5;
	} else if (style == 3) {
		float along = uv.y * 9.0 + TIME * 0.8;
		float a = 0.3 + 0.16 * sin(along);
		float b = 0.3 - 0.16 * sin(along);
		float front = 0.5 + 0.5 * cos(along);
		float strand = smoothstep(0.034, 0.012, abs(uv.x - a)) * (0.45 + 0.55 * front) + smoothstep(0.034, 0.012, abs(uv.x - b)) * (1.0 - 0.55 * front);
		float rung = step(min(a, b), uv.x) * step(uv.x, max(a, b)) * step(0.78, fract(along * 0.95493)) * 0.4 * fine;
		float text = writing(vec2((uv.x - 0.56) / 0.4, uv.y), 11.0, 18.0, seed, fine) * box(uv, vec2(0.56, 0.1), vec2(0.96, 0.9));
		lit = vec3(0.25, 0.9, 1.0) * (strand + rung + text * 0.6);
	} else if (style == 4) {
		float beat = 0.35 + 0.65 * step(0.5, fract(TIME * 1.1 + seed));
		float edge = 1.0 - box(uv, vec2(0.03, 0.05), vec2(0.97, 0.95));
		float outer = step(0.25, uv.y) * step(uv.y, 0.75) * step(abs(uv.x - 0.24), (uv.y - 0.25) * 0.36);
		float inner = step(0.33, uv.y) * step(uv.y, 0.72) * step(abs(uv.x - 0.24), (uv.y - 0.33) * 0.36 - 0.012);
		float mark = box(uv, vec2(0.224, 0.45), vec2(0.256, 0.6)) + box(uv, vec2(0.224, 0.635), vec2(0.256, 0.685));
		float text = writing(vec2((uv.x - 0.46) / 0.48, uv.y), 8.0, 16.0, seed, fine) * box(uv, vec2(0.46, 0.22), vec2(0.94, 0.8)) * step(0.2, seed);
		lit = vec3(1.0, 0.16, 0.1) * ((edge + outer - inner + mark) * beat + text * 0.8);
	} else if (style == 5) {
		// Six volumes one below the other: the upper ones are gone, one is being wiped,
		// the rest are waiting for it. It creeps on over ten minutes.
		float done = 2.2 + fract(TIME / 600.0 + seed) * 3.7;
		float row = floor((uv.y - 0.2) / 0.11);
		vec2 at = vec2(uv.x, fract((uv.y - 0.2) / 0.11));
		float rows = step(0.2, uv.y) * step(uv.y, 0.86);
		float slot = box(at, vec2(0.3, 0.25), vec2(0.95, 0.75));
		float fill = slot * step((uv.x - 0.3) / 0.65, clamp(done - row, 0.0, 1.0));
		float busy = step(row, done) * step(done, row + 1.0);
		float beat = 0.55 + 0.45 * step(0.5, fract(TIME * 1.6));
		float name = box(at, vec2(0.04, 0.3), vec2(0.14 + 0.12 * hash(vec2(row, seed)), 0.7));
		lit = vec3(1.0, 0.2, 0.1) * rows * ((slot - box(at, vec2(0.306, 0.33), vec2(0.944, 0.67))) * 0.6 + fill * (0.45 + 0.55 * busy * beat)) + vec3(1.0, 0.75, 0.55) * (rows * name * 0.5 + box(uv, vec2(0.04, 0.05), vec2(0.62, 0.13)) * beat * 0.8);
	} else if (style == 6) {
		float snow = mix(0.5, hash(floor(uv * vec2(90.0, 60.0)) + floor(TIME * 24.0)), fine);
		lit = vec3(0.6, 0.7, 0.75) * snow * (0.2 + 0.5 * step(0.82, fract(uv.y * 0.9 + TIME * 0.3)));
	} else if (style == 7) {
		float snow = mix(0.5, hash(floor(uv * vec2(120.0, 80.0)) + floor(TIME * 18.0)), fine);
		float label = box(uv, vec2(0.3, 0.42), vec2(0.7, 0.58));
		float words = writing(vec2((uv.x - 0.33) / 0.34, (uv.y - 0.44) / 0.1201), 1.0, 12.0, 0.9, fine);
		float stamp = writing(vec2((uv.x - 0.6) / 0.36, (uv.y - 0.86) / 0.0801), 1.0, 16.0, 0.95, fine) * box(uv, vec2(0.6, 0.86), vec2(0.96, 0.94));
		float rec = box(uv, vec2(0.05, 0.06), vec2(0.09, 0.13)) * step(0.5, fract(TIME * 0.9 + seed));
		lit = vec3(0.35, 0.45, 0.55) * snow * 0.22 * (1.0 - label) + vec3(0.9, 0.95, 1.0) * (label * words * 0.9 + stamp * 0.6) + vec3(1.0, 0.1, 0.05) * rec;
	} else if (style == 8) {
		vec2 grid = vec2(uv.x * 8.0, (uv.y - 0.16) / 0.8 * 4.0);
		float state = hash(floor(grid) + seed * 20.0);
		float tile = box(fract(grid), vec2(0.1, 0.12), vec2(0.9, 0.88)) * step(0.16, uv.y) * step(uv.y, 0.96);
		vec3 tone = state > 0.82 ? vec3(1.0, 0.15, 0.1) * (0.4 + 0.6 * step(0.5, fract(TIME * (0.8 + state)))) : (state > 0.62 ? vec3(1.0, 0.7, 0.2) : vec3(0.25, 0.9, 0.55) * 0.55);
		lit = tone * tile * 0.8 * (0.7 + 0.3 * step(0.5, fract(grid.y))) + cold * box(uv, vec2(0.02, 0.04), vec2(0.5, 0.11)) * 0.6;
	} else {
		float lane = floor(uv.x * 16.0);
		float y = uv.y * 26.0 + TIME * 0.6 * (0.6 + hash(vec2(lane, 1.0)));
		float pick = hash(vec2(lane, floor(y) + seed * 13.0));
		vec3 base = pick < 0.25 ? vec3(0.3, 1.0, 0.4) : (pick < 0.5 ? vec3(0.3, 0.6, 1.0) : (pick < 0.75 ? vec3(1.0, 0.85, 0.3) : vec3(1.0, 0.35, 0.3)));
		float band = step(0.3, hash(vec2(floor(y), lane * 7.0 + seed))) * step(0.2, fract(y)) * step(fract(y), 0.8) * step(0.2, fract(uv.x * 16.0)) * step(fract(uv.x * 16.0), 0.8);
		lit = base * mix(0.25, band, fine) * 0.8 * box(uv, vec2(0.02, 0.1), vec2(0.98, 0.97)) + cold * box(uv, vec2(0.03, 0.02), vec2(0.35, 0.07)) * 0.6;
	}
	float shade = 1.0 - 0.4 * pow(length(uv - 0.5) * 1.25, 2.0);
	ALBEDO = (lit * shade + vec3(0.004, 0.008, 0.008)) * 1.5 * power;
}
"""

## A lamp of the basement. It runs on the laboratory's own supply, so a blackout of the
## farm does not touch it, and it is only there while a way down is open.
func _lab_lamp(lamp: Light3D) -> Light3D:
	flickers[flickers.size() - 1]["wired"] = false
	lamp.distance_fade_begin = 36.0
	lamp.distance_fade_length = 8.0
	lamp.distance_fade_shadow = 46.0
	lab_parts.append(lamp)
	return lamp

## Lamp panel under a basement ceiling: cold white, shining straight down. A lamp that
## only shines downwards cannot show through the ground in the yard above.
func _panel_lamp(pos: Vector3, energy: float, reach: float, flicker: float, along_x: bool = true, angle: float = 76.0) -> Light3D:
	var size := Vector3(1.1, 0.04, 0.26) if along_x else Vector3(0.26, 0.04, 1.1)
	_part("metal", pos + Vector3(0, -0.03, 0), size + Vector3(0.08, 0.02, 0.08), Color("2a2d2e"))
	var warm := pos.z < -25.4 or (pos.x > 8.0 and pos.z < -22.0)
	var cold := pos.x > 8.0 or pos.z < -13.6
	var hue := Color("ffbf7e") if warm else (Color("aedfeb") if cold else Color("ebd6b3"))
	var along := Vector3.RIGHT if along_x else Vector3.BACK
	var across := Vector3.BACK if along_x else Vector3.RIGHT
	for side in [-1,1]:
		_glow_box(pos + Vector3.DOWN*0.058 + across*side*0.066, along*1.04 + across*0.078 + Vector3.UP*0.02, hue, 4.7)
	for i in [-2,-1,0,1,2]:
		_part("steel",pos + along*i*0.24 + Vector3.DOWN*0.078,along*0.013 + across*0.33 + Vector3.UP*0.016, Color("212b32"))
	var lamp := _spot(pos + Vector3(0, -0.1, 0), Vector3.DOWN, hue, energy, reach, angle, flicker, 0.5)
	lamp.spot_angle_attenuation = 0.7
	return _lab_lamp(lamp)

## Red emergency lamp on a basement wall; `out` points away from the wall.
func _alarm_lamp(pos: Vector3, out: Vector3) -> void:
	_part("metal", pos + out * 0.04, Vector3(0.16, 0.1, 0.16), Color("1b1b1a"))
	_glow_box(pos + out * 0.09 + Vector3(0, -0.03, 0), Vector3(0.1, 0.12, 0.1), Color("ff3a2a"), 4.2)
	_lab_lamp(_spot(pos + out * 0.22 + Vector3(0, -0.08, 0), Vector3.DOWN + out * 0.6, Color("ff3b2e"), 1.5, 5.5, 62.0, 0.4, 1.2))

## Pipe, strut or cable between two points.
func _pipe(from: Vector3, to: Vector3, radius: float, color: Color, sides: int = 8, material: String = "metal") -> void:
	# (Built from its lower end: there is no shortest turn from straight up to straight down.)
	if to.y < from.y:
		var upper := from
		from = to
		to = upper
	var span := to - from
	batch.cylinder(mats[material], from, radius, radius, span.length(), color, sides, Basis(Quaternion(Vector3.UP, span.normalized())), false)

## A hose or a cable that hangs in a curve between two points: `sag` pulls its middle
## down (metres), `bow` pushes it aside.
func _hose(from: Vector3, to: Vector3, radius: float, color: Color, sag: float = 0.2, bow: Vector3 = Vector3.ZERO, pieces: int = 6, material: String = "plain") -> void:
	var last := from
	for i in range(1, pieces + 1):
		var t := float(i) / pieces
		var point := from.lerp(to, t) + (Vector3(0, -sag, 0) + bow) * (4.0 * t * (1.0 - t))
		_pipe(last, point, radius, color, 6, material)
		last = point

## A signal light of the laboratory (see LAB_BLINK). `code` says how it blinks: 1 burns
## steadily, between 0.5 and 1 it flickers like a busy drive, between 0.25 and 0.5 it
## blinks evenly, below that it is dark and only flashes now and then.
func _led(center: Vector3, size: Vector3, color: Color, strength: float, code: float = 1.0, orientation: Basis = Basis.IDENTITY) -> void:
	var factor := pow(clampf(strength / 7.0, 0.0, 1.0), 1.0 / 2.2)
	batch.box(mats["blink"], center, size, Color(color.r * factor, color.g * factor, color.b * factor, code), orientation)

## A screen that shows something (see LAB_SCREEN for the pictures). It lies in the local
## x/y plane of `frame` around `local` and is seen from local +z; `tilt` leans it back and
## `turn` turns it to the side (degrees). `number` makes it differ from others that show
## the same (0..1; left out, the dice decide).
func _screen(frame: Transform3D, local: Vector3, size: Vector2, picture: int, number: float = -1.0, tilt: float = 0.0, turn: float = 0.0) -> void:
	var plane := frame * Transform3D(Basis.from_euler(Vector3(deg_to_rad(-tilt), deg_to_rad(turn), 0)), local)
	var half := size * 0.5
	if number < 0.0:
		number = random.randf()
	var blue := picture / 15.0
	batch.quad_tinted(mats["screen"], plane * Vector3(-half.x, -half.y, 0), plane * Vector3(half.x, -half.y, 0), plane * Vector3(half.x, half.y, 0), plane * Vector3(-half.x, half.y, 0), [Color(0, 1, blue, number), Color(1, 1, blue, number), Color(1, 0, blue, number), Color(0, 0, blue, number)])

# Only the cellar uses these finishes. World projection keeps adjacent sections aligned.
func _cellar_finish(key: String, surface: String, repeat_m: float, roughness_scale: float, relief: float) -> void:
	var prefix := "res://assets/hive/tex/" + surface
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.albedo_texture = load(prefix + "_diff.jpg")
	mat.normal_enabled = true
	mat.normal_texture = load(prefix + "_nor.jpg")
	mat.normal_scale = relief
	mat.roughness_texture = load(prefix + "_arm.jpg")
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.roughness = roughness_scale
	mat.ao_enabled = true
	mat.ao_texture = mat.roughness_texture
	mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_triplanar_sharpness = 6.0
	mat.uv1_scale = Vector3.ONE / repeat_m
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mats[key] = mat

func _cellar_prop(id: String, frame: Transform3D) -> bool:
	var path := "res://assets/hive/user/" + id + ".glb"
	if not ResourceLoader.exists(path):
		return false
	var prop := (load(path) as PackedScene).instantiate() as Node3D
	prop.transform = frame
	add_child(prop)
	for child in prop.find_children("*", "MeshInstance3D", true, false):
		child.visibility_range_end = 26.0
		child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lab_parts.append(prop)
	return true

# Stainless drainage channels with slotted covers, just below the floor paint.
func _lab_drain(pos: Vector3, yaw: float) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	_placed(frame, "steel", Vector3.ZERO, Vector3(1.48,0.005,0.185), Color("77878a"))
	_placed(frame, "plain", Vector3(0,0.003,0), Vector3(1.44,0.001,0.14), Color("0d161a"))
	for i in 32:
		_placed(frame, "steel", Vector3((i-15.5)*0.045,0.004,0), Vector3(0.026,0.003,0.14), Color("65767a"))

func _lab_vent(pos: Vector3, yaw: float) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	_placed(frame, "steel", Vector3(0,0,0.035),Vector3(1.32,0.48,0.07),Color("48575c"))
	_placed(frame, "plain", Vector3(0,0,0.073),Vector3(1.24,0.4,0.012),Color("090e12"))
	for i in 8:
		_placed(frame, "metal", Vector3(0,(i-3.5)*0.048,0.09),Vector3(1.22,0.024,0.045),Color("879495"),Vector3(22,0,0))
	for x in [-0.46,0.0,0.46]:
		_placed(frame, "steel", Vector3(x,0,0.117),Vector3(0.018,0.4,0.01),Color("303a40"))

func _cellar_wall(plan: Rect2, y0: float = CELLAR - 0.05, y1: float = CELLAR_TOP + 0.05, color: Color = Color("74766f")) -> void:
	_block("cast_wall", plan, y0, y1, color.lightened(0.48))

## Yellow and black warning blocks in a row from `from` to `to`; `size` is one block.
func _hazard(from: Vector3, to: Vector3, size: Vector3, count: int) -> void:
	for i in range(count):
		_part("plain", from.lerp(to, (i + 0.5) / count), size, Color("c9a227") if i % 2 == 0 else Color("141414"))

## The way down: a Helix security door in the end of the old closet under the interior
## staircase, concrete stairs right below the wooden flight, and a corridor that leaves
## the house northwards, towards the laboratory under the yard.
func _build_cellar() -> void:
	_own_dice(51001)
	_cellar_finish("cast_wall","concrete_wall_008",3.1,0.96,1.05)
	_cellar_finish("enamel","painted_plaster_wall",1.65,0.76,0.68)
	_cellar_finish("lab_floor","concrete_floor_worn_001",3.6,0.56,0.78)
	_cellar_finish("walkway","metal_plate_02",2.0,0.85,0.9)
	glow_key = "steady"
	var f := CELLAR
	var steel := Color("3b4145")
	var dark := Color("23272a")
	# --- On the ground floor: the steel portal around the door ...
	_chunk("HouseLow")
	for z in [-8.775, -7.025]:
		var at: float = z
		_block("steel", Rect2(-2.62, at - 0.075, 0.24, 0.15), 0.0, 2.7, steel)
		_hazard(Vector3(-2.626, 0.0, at), Vector3(-2.626, 2.7, at), Vector3(0.012, 0.3, 0.13), 9)
	_block("steel", _span(-2.62, -8.85, -2.38, -6.95), 2.7, 3.1, steel)
	_part("metal", Vector3(-2.5, 0.01, -7.9), Vector3(0.3, 0.02, 1.6), dark)
	_part("plain", Vector3(-2.41, 0.022, -7.9), Vector3(0.05, 0.006, 1.6), Color("c9a227"))
	_part("plain", Vector3(-2.627, 2.9, -8.05), Vector3(0.012, 0.24, 1.2), Color("14171a"))
	lettering("HELIX  ·  SEKTOR B", Vector3(-2.636, 2.9, -8.05), 17, Color("cfdfe2")).rotation.y = -PI / 2
	_gate_lamp("cellar", Vector3(-2.63, 2.9, -7.2), Vector3(-1, 0, 0), false)
	# ... and the control panel round the corner, on the side of the closet. The hacking
	# device is hung onto the dark plate left of the keypad.
	_part("steel", Vector3(-1.85, 1.3, -6.936), Vector3(1.1, 2.0, 0.028), steel)
	for x in [-2.375, -1.325]:
		var at: float = x
		_part("metal", Vector3(at, 1.3, -6.917), Vector3(0.05, 2.04, 0.03), dark)
	_hazard(Vector3(-2.35, 0.4, -6.92), Vector3(-1.35, 0.4, -6.92), Vector3(0.125, 0.1, 0.006), 8)
	_part("plain", Vector3(-2.0, 1.15, -6.918), Vector3(0.56, 0.42, 0.012), Color("14171a"))
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at: Vector2 = corner
		_part("metal", Vector3(-2.0 + at.x * 0.24, 1.15 + at.y * 0.17, -6.908), Vector3(0.03, 0.03, 0.012), Color("7d8082"))
	_part("metal", Vector3(-1.55, 1.32, -6.9), Vector3(0.24, 0.36, 0.05), dark)
	_glow_box(Vector3(-1.55, 1.455, -6.873), Vector3(0.17, 0.04, 0.006), Color("ff5a3c"), 2.2)
	for row in range(4):
		for column in range(3):
			_glow_box(Vector3(-1.61 + column * 0.06, 1.385 - row * 0.055, -6.873), Vector3(0.036, 0.032, 0.006), Color("9fd8c8"), 0.8)
	_part("metal", Vector3(-1.55, 2.1, -6.905), Vector3(0.045, 1.2, 0.04), dark)
	_part("metal", Vector3(-1.95, 2.68, -6.905), Vector3(0.85, 0.045, 0.04), dark)
	_part("plain", Vector3(-2.0, 2.08, -6.918), Vector3(0.62, 0.3, 0.012), Color("14171a"))
	lettering("HELIX CORP.\nSICHERHEITSBEREICH", Vector3(-2.0, 2.08, -6.909), 12, Color("cfdfe2"))
	_gate_lamp("cellar", Vector3(-1.55, 1.78, -6.9), Vector3(0, 0, 1), false)
	# --- Below ground: floor and ceiling of the whole basement. The ceiling lies inside
	# the ground; it and the walls throw the shadow that keeps moonlight and lightning out.
	_chunk("Cellar")
	for zone in [[_span(-14.3, -25.4, 8.4, -13.6), "lab_floor", Color("bbced0")], [_span(-14.3, -13.6, 8.4, -6.4), "walkway", Color("b4c6cf")], [_span(-14.3, -32.0, 8.4, -25.4), "walkway", Color("b4c6cf")]]:
		_block(zone[1], zone[0], f - 0.4, f, zone[2], false)
	# (Four colliders rather than one, for the same reason as on the ground.)
	for quarter in [_span(-14.3, -32.0, -2.65, -19.2), _span(-2.65, -32.0, 9.0, -19.2), _span(-14.3, -19.2, -2.65, -6.4), _span(-2.65, -19.2, 9.0, -6.4)]:
		_solid(Vector3(quarter.get_center().x, f - 0.2, quarter.get_center().y), Vector3(quarter.size.x, 0.4, quarter.size.y), false)
	for tile in _tiles(_span(-14.3, -32.0, 9.0, -6.4), [_span(-2.6, -9.05, 2.7, -6.75), _span(-7.0, -31.3, -1.7, -28.7)]):
		_block("concrete", tile, CELLAR_TOP, CELLAR_TOP + 0.3, Color("6c6e69"))
	# Stairwell, landing and corridor. The stairwell is open up to the wooden flight; where
	# the floor of the house begins again a lintel closes the gap above the ceiling.
	_cellar_wall(_span(-2.4, -9.25, 3.15, -8.85), f - 0.05, 0.0)
	_cellar_wall(_span(-2.4, -6.95, 5.45, -6.55), f - 0.05, 0.0)
	_cellar_wall(_span(-2.8, -9.25, -2.4, -6.55), f - 0.05, 0.0)
	_cellar_wall(_span(3.15, -13.6, 3.55, -8.85))
	_cellar_wall(_span(5.45, -13.6, 5.85, -12.1))
	_cellar_wall(_span(5.45, -10.0, 5.85, -6.55))
	_cellar_wall(_span(2.7, -8.85, 3.0, -6.95), CELLAR_TOP + 0.3, 0.0)
	_concrete_flight(Vector3(3.3, f, -7.9), Vector3(-2.4, 0, -7.9), 1.9, 18, Color("6a6c67"))
	_add_stair(Vector3(3.3, f, -8.0), Vector3(-2.4, 0, -8.0), CELLAR_STAIRS, Vector2i(8, -16), Vector2i(-6, -16), 2, 0, "cellar", "head", false)
	_pipe(Vector3(3.25, f + 0.95, -8.79), Vector3(-2.3, 0.95, -8.79), 0.022, Color("8a8d8a"), 6)
	for i in range(5):
		var hold := Vector3(3.25, f + 0.95, -8.82).lerp(Vector3(-2.3, 0.95, -8.82), (i + 0.5) / 5.0)
		_part("metal", hold, Vector3(0.03, 0.03, 0.07), dark)
	_part("plain", Vector3(3.44, f + 0.003, -7.9), Vector3(0.1, 0.006, 1.86), Color("b8962a"))
	_alarm_lamp(Vector3(0.7, -1.0, -8.85), Vector3(0, 0, 1))
	_panel_lamp(Vector3(4.45, CELLAR_TOP, -7.9), 2.0, 6.5, 0.05, false)
	var way := lettering("LABOR 02\nSEKTOR B", Vector3(5.44, f + 1.95, -7.9), 30, Color("cfdfe2"))
	way.rotation.y = -PI / 2
	lab_parts.append(way)
	# Pipes and a cable tray follow the corridor into the laboratory.
	for i in range(2):
		var x := 5.3 - i * 0.17
		var y := CELLAR_TOP - 0.2 - i * 0.04
		_pipe(Vector3(x, y, -6.97), Vector3(x, y, -13.98), 0.05 + i * 0.02, Color("5c6a6e") if i == 0 else Color("7a4a3a"))
		for k in range(4):
			_part("metal", Vector3(x, y + 0.1, -7.9 - k * 1.8), Vector3(0.05, 0.2, 0.04), dark)
	_part("metal", Vector3(3.85, CELLAR_TOP - 0.3, -11.3), Vector3(0.34, 0.04, 5.2), Color("2a2d2e"))
	for k in range(3):
		_part("plain", Vector3(3.76 + k * 0.09, CELLAR_TOP - 0.27, -11.3), Vector3(0.035, 0.03, 5.2), Color("0e0e0e") if k != 1 else Color("5a2a22"))
		_part("metal", Vector3(3.85, CELLAR_TOP - 0.15, -9.2 - k * 2.0), Vector3(0.02, 0.3, 0.02), dark)
	_lab_vent(Vector3(3.55,f+1.75,-11.5),PI/2)
	_lab_drain(Vector3(4.5,f,-12.97),0.0)
	_panel_lamp(Vector3(4.5, CELLAR_TOP, -11.4), 1.8, 6.0, 0.22, false)
	# The doorway into the laboratory: a steel frame with a header above it.
	_cellar_wall(_span(3.55, -14.0, 5.45, -13.6), f + 2.6)
	for x in [3.6, 5.4]:
		var at: float = x
		_block("steel", Rect2(at - 0.05, -14.02, 0.1, 0.44), f, f + 2.6, steel)
	_part("steel", Vector3(4.5, f + 2.55, -13.8), Vector3(1.7, 0.1, 0.44), steel)
	_hazard(Vector3(3.65, f + 2.72, -13.595), Vector3(5.35, f + 2.72, -13.595), Vector3(0.17, 0.12, 0.008), 10)
	_alarm_lamp(Vector3(4.5, CELLAR_TOP - 0.1, -13.6), Vector3(0, 0, 1))
	glow_key = "glow"
	_shared_dice()

## A board that lies flat against a wall of the laboratory, between the points `a` and `b`
## on the floor line of the wall's face: `lift` above the floor, `tall` high and `thick`
## proud of the wall. `out` points away from the wall, along x or along z.
func _lab_board(a: Vector3, b: Vector3, out: Vector3, lift: float, tall: float, thick: float, material: String, color: Color) -> void:
	var long := a.distance_to(b)
	var size := Vector3(long, tall, thick) if absf(out.z) > 0.5 else Vector3(thick, tall, long)
	_part(material, (a + b) * 0.5 + out * (thick * 0.5) + Vector3(0, lift + tall * 0.5, 0), size, color)

## Cladding on a wall of the laboratory, from the floor up to 2.36 m: pale panels with a
## joint every 1.2 m or so, a dark rail at the foot, the teal band of Helix at chest
## height and a rail on top, with a strip of light under it if `strip` is set. `a` and `b`
## are the ends of the run on the floor line of the wall's face; `out` points into the room.
func _clad(a: Vector3, b: Vector3, out: Vector3, strip: bool = true, tone: Color = Color("a3aaa7")) -> void:
	var long := a.distance_to(b)
	var along := (b - a) / long
	_lab_board(a, b, out, 0.1, 2.2, 0.012, "enamel", tone.lightened(0.18))
	_lab_board(a, b, out, 0.1, 0.72, 0.018, "enamel", Color("445a63"))
	_lab_board(a, b, out, 0.82, 0.055, 0.04, "steel", Color("222e35"))
	_lab_board(a, b, out, 0.875, 0.014, 0.038, "metal", Color("9ba9ac"))
	_lab_board(a, b, out, 1.19, 0.018, 0.016, "enamel", Color("46858b"))
	_lab_board(a, b, out, 0.0, 0.1, 0.024, "plain", Color("1b1f21"))
	_lab_board(a, b, out, 1.24, 0.11, 0.016, "enamel", Color("2c6a70"))
	_lab_board(a, b, out, 2.3, 0.06, 0.034, "metal", Color("2a2f33"))
	var joints := int(long / 1.2)
	for i in range(1, joints + 1):
		var at := a + along * (long * i / (joints + 1.0))
		_lab_board(at - along * 0.006, at + along * 0.006, out, 0.1, 2.2, 0.019, "plain", tone.darkened(0.63))
		for lift in [0.19,2.21]:
			_lab_board(at-along*0.036,at+along*0.036,out,lift,0.026,0.024,"steel",Color("394647"))
	if strip:
		var size := Vector3(long - 0.06, 0.016, 0.012) if absf(out.z) > 0.5 else Vector3(0.012, 0.016, long - 0.06)
		_glow_box((a + b) * 0.5 + out * 0.022 + Vector3(0, 2.288, 0), size, Color("bfe8e4"), 2.0)

## Turns what has been drawn since _begin_gate into a small thing of its own that can be
## moved while the game runs, without shadows. It is returned; its place is `pivot`. (It
## hangs in a holder that is hidden and shown with the laboratory, so that whoever moves
## or hides the thing itself does not get in the way of that.)
func _lab_piece(outer: MeshBatch, pivot: Vector3, title: String) -> Node3D:
	var holder := Node3D.new()
	holder.name = title
	add_child(holder)
	var piece := Node3D.new()
	piece.position = pivot
	holder.add_child(piece)
	for instance in batch.commit(piece, "Part", false):
		instance.position = -pivot
	batch = outer
	lab_parts.append(holder)
	return piece

## One height unit of a rack, and the height above the floor at which its units begin.
const RACK_UNIT := 0.0445
const RACK_LOW := 0.14
## What the racks are filled with from the bottom up, as [kind, height in units]; each
## adds up to 41 units. "bay" is a shelf of drives at chest height whose third drive from
## the left can be pulled.
const RACKS := {
	"compute": [["ups", 4], ["blank", 1], ["node2", 2], ["node2", 2], ["node2", 2], ["node2", 2], ["node2", 2], ["node2", 2], ["node1", 1], ["node1", 1], ["node1", 1], ["node1", 1], ["bay", 4], ["blank", 1], ["node2", 2], ["node2", 2], ["node2", 2], ["node2", 2], ["node2", 2], ["node1", 1], ["node1", 1], ["patch", 1], ["switch", 1], ["blank", 1]],
	"storage": [["ups", 4], ["drives", 4], ["node2", 2], ["node2", 2], ["node2", 2], ["node2", 2], ["blank", 1], ["node1", 1], ["node1", 1], ["node1", 1], ["node1", 1], ["bay", 4], ["drives", 4], ["node2", 2], ["node2", 2], ["node2", 2], ["node2", 2], ["blank", 1], ["patch", 1], ["switch", 1], ["blank", 1]],
	"network": [["ups", 4], ["blank", 2], ["node2", 2], ["node2", 2], ["node2", 2], ["node2", 2], ["node2", 2], ["node1", 1], ["node1", 1], ["node1", 1], ["node1", 1], ["desk", 1], ["blank", 4], ["node2", 2], ["node2", 2], ["node2", 2], ["node2", 2], ["blank", 2], ["patch", 1], ["switch", 1], ["patch", 1], ["switch", 1], ["blank", 2]]
}

## A drive in its carrier, as it sits in the shelf of a rack. `at` is its middle, in the
## space of `frame`; its handle is on local +z.
func _caddy(frame: Transform3D, at: Vector3, tall: float) -> void:
	_placed(frame, "plain", at, Vector3(0.1, tall, 0.3), Color("2b3136"))
	_placed(frame, "plain", at + Vector3(0.014, 0, 0.151), Vector3(0.058, tall * 0.74, 0.004), Color("0f1113"))
	_placed(frame, "plain", at + Vector3(-0.034, 0, 0.155), Vector3(0.014, tall * 0.8, 0.012), Color("a1a8ac"))

## One unit of a rack: `low` is where it begins above the floor, `tall` how high it is.
## The shelf with the bay returns where its drive can be pulled: the middle of the front
## of the empty place, in the world. Everything else returns Vector3.INF.
func _rack_unit(frame: Transform3D, kind: String, low: float, tall: float) -> Vector3:
	var y := low + tall * 0.5
	var face := 0.388
	var green := Color("5ee07a")
	var blue := Color("58c8ff")
	var amber := Color("ffb347")
	var found := Vector3.INF
	match kind:
		"blank":
			_placed(frame, "plain", Vector3(0, y, 0.153), Vector3(0.66, tall - 0.005, 0.466), Color("1b1f22"))
		"node1", "node2":
			var two := kind == "node2"
			_placed(frame, "plain", Vector3(0, y, 0.153), Vector3(0.66, tall - 0.005, 0.466), Color("272c31") if two else Color("22272b"))
			_placed(frame, "plain", Vector3(-0.115 if two else -0.05, y, face), Vector3(0.36 if two else 0.48, tall * 0.58, 0.004), Color("07090a"))
			for edge in [-1.0, 1.0]:
				_placed(frame, "plain", Vector3(edge * 0.316, y, face + 0.004), Vector3(0.012, tall * 0.7, 0.012), Color("8b9296"))
			if two:
				for tray in range(2):
					_placed(frame, "plain", Vector3(0.12 + tray * 0.08, y - tall * 0.12, face), Vector3(0.068, tall * 0.46, 0.005), Color("353c42"))
					_led(frame * Vector3(0.12 + tray * 0.08, y + tall * 0.3, face), Vector3(0.012, 0.008, 0.004), blue, 2.6, random.randf_range(0.55, 0.97), frame.basis)
			# Most of them run; a few show a fault, a few are off.
			var state := random.randf()
			if state > 0.08:
				_led(frame * Vector3(0.27, y, face), Vector3(0.012, 0.009, 0.004), amber if state > 0.88 else green, 2.6, 0.4 if state > 0.88 else 1.0, frame.basis)
				_led(frame * Vector3(0.29, y, face), Vector3(0.012, 0.009, 0.004), blue, 2.6, random.randf_range(0.55, 0.97), frame.basis)
		"drives", "bay":
			for lip in [low + 0.005, low + tall - 0.007]:
				var at: float = lip
				_placed(frame, "plain", Vector3(0, at, 0.153), Vector3(0.66, 0.008, 0.466), Color("14171a"))
			for slot in range(6):
				var x := -0.275 + slot * 0.11
				if kind == "bay" and slot == 2:
					found = frame * Vector3(x, y, face)
					continue
				_caddy(frame, Vector3(x, y, face - 0.152), tall - 0.026)
				var busy := random.randf()
				_led(frame * Vector3(x + 0.03, y + tall * 0.5 - 0.03, face + 0.001), Vector3(0.012, 0.012, 0.004), amber if busy > 0.9 else (blue if busy > 0.45 else green), 2.6, random.randf_range(0.55, 0.97) if busy > 0.25 else 1.0, frame.basis)
		"switch", "patch":
			var live := kind == "switch"
			_placed(frame, "plain", Vector3(0, y, 0.153), Vector3(0.66, tall - 0.005, 0.466), Color("1d2226") if live else Color("2c3136"))
			var ports := 12 if live else 16
			for i in range(ports):
				var x := -0.29 + i * 0.5 / (ports - 1)
				_placed(frame, "plain", Vector3(x, y - 0.004, face), Vector3(0.022, 0.016, 0.004), Color("040506"))
				if live and random.randf() < 0.75:
					_led(frame * Vector3(x, y + 0.013, face), Vector3(0.009, 0.005, 0.004), green if random.randf() < 0.8 else amber, 2.6, random.randf_range(0.55, 0.97), frame.basis)
				if random.randf() < (0.5 if live else 0.6):
					# A patch cable: out of its port and over to the side of the rack, where
					# the bundle runs down.
					var side := 1.0 if live else -1.0
					var tone: Color = [Color("c9a227"), Color("2f6fb0"), Color("9aa0a3"), Color("b8452f"), Color("3f9a58")][random.randi() % 5]
					_hose(frame * Vector3(x, y - 0.004, face + 0.003), frame * Vector3(side * 0.34, y - random.randf_range(0.03, 0.09), 0.412), 0.0055, tone, 0.02, frame.basis * Vector3(0, 0, 0.045), 4)
			_placed(frame, "plain", Vector3(0.28, y, face), Vector3(0.07, 0.012, 0.004), Color("a9b0ad"))
		"ups":
			_placed(frame, "plain", Vector3(0, y, 0.153), Vector3(0.66, tall - 0.005, 0.466), Color("16191c"))
			_placed(frame, "plain", Vector3(0.09, y, face), Vector3(0.4, tall * 0.72, 0.004), Color("060708"))
			for i in range(4):
				_placed(frame, "plain", Vector3(0.09, low + tall * (0.24 + i * 0.17), face + 0.003), Vector3(0.4, 0.007, 0.004), Color("2c3136"))
			_placed(frame, "plain", Vector3(-0.22, y, face), Vector3(0.15, 0.09, 0.006), Color("040506"))
			_screen(frame, Vector3(-0.22, y, face + 0.004), Vector2(0.13, 0.07), 2)
			_led(frame * Vector3(-0.3, low + tall - 0.026, face), Vector3(0.014, 0.01, 0.004), green, 2.8, 1.0, frame.basis)
		"desk":
			# A keyboard drawer that somebody has left pulled out, its screen folded up.
			_placed(frame, "plain", Vector3(0, y, 0.153), Vector3(0.66, tall - 0.005, 0.466), Color("1b1f22"))
			_placed(frame, "metal", Vector3(0, y, 0.55), Vector3(0.6, 0.024, 0.32), Color("2c3136"))
			_placed(frame, "plain", Vector3(-0.04, y + 0.018, 0.59), Vector3(0.4, 0.012, 0.15), Color("0c0e0f"))
			_placed(frame, "plain", Vector3(-0.04, y + 0.025, 0.59), Vector3(0.37, 0.004, 0.12), Color("2a2f33"))
			_placed(frame, "plain", Vector3(0.23, y + 0.016, 0.6), Vector3(0.09, 0.006, 0.07), Color("15181a"))
			var lid := frame * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-12.0)), Vector3(0, y + 0.012, 0.42))
			_placed(lid, "plain", Vector3(0, 0.17, 0), Vector3(0.56, 0.34, 0.02), Color("101214"))
			_screen(lid, Vector3(0, 0.17, 0.011), Vector2(0.5, 0.29), 0, 0.4)
	return found

## A server rack, 0.86 m wide and 2.1 m high, its open front towards local +z, filled as
## RACKS[`filling`] says. `title` is the number on its head. Returns where its drive can
## be pulled (see _rack_unit), or Vector3.INF if it has no such bay.
func _server_rack(pos: Vector3, yaw: float, filling: String, title: String) -> Vector3:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	var shell := Color("1a1d20")
	var edge := Color("282d31")
	var bay := Vector3.INF
	_chunk("Lab")
	_placed(frame, "plain", Vector3(0, 0.04, 0), Vector3(0.8, 0.08, 0.8), Color("0b0d0e"))
	# The cabinet: its back, its sides, its cap, and a frame round the open front.
	_placed(frame, "steel", Vector3(0, 1.08, -0.25), Vector3(0.76, 2.0, 0.34), shell)
	for side in [-1.0, 1.0]:
		_placed(frame, "steel", Vector3(side * 0.405, 1.08, 0.0), Vector3(0.05, 2.0, 0.84), edge)
	_placed(frame, "steel", Vector3(0, 2.09, 0.0), Vector3(0.86, 0.04, 0.86), Color("15181a"))
	_placed(frame, "steel", Vector3(0, 2.02, 0.39), Vector3(0.76, 0.1, 0.06), edge)
	_placed(frame, "steel", Vector3(0, 0.11, 0.39), Vector3(0.76, 0.06, 0.06), edge)
	_chunk("LabTrim", false)
	for side in [-1.0, 1.0]:
		_placed(frame, "metal", Vector3(side * 0.352, 1.06, 0.4), Vector3(0.022, 1.84, 0.012), Color("596066"))
	var low := RACK_LOW
	for entry in RACKS[filling]:
		var tall: float = int(entry[1]) * RACK_UNIT
		var found := _rack_unit(frame, str(entry[0]), low, tall)
		if found != Vector3.INF:
			bay = found
		low += tall
	# On its head: its number, and three lamps for power, traffic and trouble.
	_placed(frame, "plain", Vector3(-0.13, 2.02, 0.421), Vector3(0.34, 0.06, 0.004), Color("08090a"))
	var plate := lettering(title, frame * Vector3(-0.13, 2.02, 0.426), 11, Color("bfd2d6"))
	plate.rotation.y = yaw
	lab_parts.append(plate)
	for i in range(3):
		_led(frame * Vector3(0.14 + i * 0.055, 2.02, 0.421), Vector3(0.024, 0.014, 0.004), [Color("5ee07a"), Color("58c8ff"), Color("ff3a2a")][i], 2.8, [1.0, 0.8, 0.1][i], frame.basis)
	# The bundles of patch cables run down either side of the front, tied to the rails.
	for side in [-1.0, 1.0]:
		var x: float = side * 0.34
		batch.cylinder(mats["plain"], frame * Vector3(x, 0.2, 0.415), 0.016, 0.016, 1.66, Color("101214"), 6, frame.basis, false)
		for strand in range(3):
			batch.cylinder(mats["plain"], frame * Vector3(x + (strand - 1) * 0.011, 0.5 + strand * 0.2, 0.428), 0.006, 0.006, 1.34 - strand * 0.3, [Color("c9a227"), Color("2f6fb0"), Color("b8452f")][(strand + int(side + 1.0)) % 3], 5, frame.basis, false)
		for tie in range(5):
			_placed(frame, "plain", Vector3(x, 0.4 + tie * 0.34, 0.42), Vector3(0.05, 0.012, 0.04), Color("d9dcd6"))
	# Cables leave through the cap.
	for i in range(3):
		batch.cylinder(mats["plain"], frame * Vector3(-0.2 + i * 0.2, 2.11, -0.26), 0.03, 0.03, 0.34, [Color("0c0d0e"), Color("14202c"), Color("0c0d0e")][i], 6)
	_chunk("Lab")
	return bay

## Laboratory bench, 1.05 m high and good as cover: cupboards and drawers under a pale
## worktop, its long side along local x. `kit` picks what stands on it.
func _lab_bench(pos: Vector3, length: float, yaw: float, kit: int) -> void:
	# Hive maps also build these benches without loading the farm cellar.
	var cabinet := "enamel" if mats.has("enamel") else "plain"
	var worktop := "enamel" if mats.has("enamel") else "epoxy"
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	_chunk("Lab")
	_placed(frame, "plain", Vector3(0, 0.05, 0), Vector3(length - 0.16, 0.1, 0.74), Color("111314"))
	_placed(frame, "steel", Vector3(0, 0.53, 0), Vector3(length - 0.06, 0.86, 0.84), Color("3f484e"))
	_placed(frame, worktop, Vector3(0, 1.005, 0), Vector3(length, 0.09, 0.94), Color("c6cac3"))
	_chunk("LabTrim", false)
	var doors := maxi(2, roundi((length - 0.06) / 0.55))
	var wide := (length - 0.06) / doors
	var open := random.randi() % doors
	for i in range(doors):
		var x := -(length - 0.06) * 0.5 + (i + 0.5) * wide
		for face in [-1.0, 1.0]:
			var z: float = face * 0.423
			_placed(frame, cabinet, Vector3(x, 0.44, z), Vector3(wide - 0.03, 0.62, 0.008), Color("56626a"))
			_placed(frame, "metal", Vector3(x + wide * 0.32 * face, 0.6, z + face * 0.014), Vector3(0.018, 0.16, 0.02), Color("a4a8a6"))
			# One drawer of every bench was left open.
			var pulled := 0.2 if i == open and face > 0.0 else 0.0
			_placed(frame, cabinet, Vector3(x, 0.855, z + face * pulled * 0.5), Vector3(wide - 0.03, 0.15, 0.008 + pulled), Color("5f6b73"))
			_placed(frame, "metal", Vector3(x, 0.875, z + face * (0.014 + pulled)), Vector3(0.14, 0.018, 0.02), Color("a4a8a6"))
			if pulled > 0.0:
				_placed(frame, "plain", Vector3(x, 0.932, z + face * pulled * 0.5), Vector3(wide - 0.07, 0.004, pulled - 0.02), Color("101213"))
				_placed(frame, "plain", Vector3(x + 0.04, 0.938, z + face * pulled * 0.6), Vector3(0.2, 0.004, 0.14), Color("cfccbf"), Vector3(0, 14, 0))
	for face in [-1.0, 1.0]:
		_placed(frame, "plain", Vector3(0, 1.005, face * 0.471), Vector3(length, 0.09, 0.004), Color("8f9590"))
	var top := 1.05
	match kit:
		0:
			# Two screens that are still on, a keyboard, binders, a mug, paper.
			_monitor(frame, Vector3(-length * 0.3, top, -0.14), 0, 8.0)
			_monitor(frame, Vector3(-length * 0.3 + 0.62, top, -0.16), 3, -10.0)
			_keyboard(frame, Vector3(-length * 0.3 + 0.2, top, 0.2), 4.0)
			_mug(frame, Vector3(-length * 0.3 - 0.36, top, 0.22))
			for i in range(4):
				_placed(frame, "plain", Vector3(length * 0.2 + i * 0.025, top + 0.03 + i * 0.058, -0.12), Vector3(0.31, 0.055, 0.25), _vary(Color("35505a"), 0.06), Vector3(0, random.randf_range(-12, 12), 0))
			_papers(frame, Vector3(length * 0.02, top, 0.12), 5, 0.3)
			_desk_lamp(frame, Vector3(length * 0.4, top, -0.24), -150.0)
			_sample_box(frame, Vector3(length * 0.38, top, 0.18), 25.0)
		1:
			# Microscopes, sample tubes, glass dishes and a screen that shows the lanes of a run.
			_microscope(frame, Vector3(-length * 0.32, top, 0.05), 180.0)
			_microscope(frame, Vector3(-length * 0.08, top, -0.02), 160.0)
			_tube_rack(frame, Vector3(-length * 0.2, top, -0.28), 8, 0.0)
			_tube_rack(frame, Vector3(length * 0.09, top, 0.24), 6, 90.0)
			for i in range(5):
				batch.cylinder(mats["plain"], frame * Vector3(-length * 0.43, top + i * 0.016, 0.26), 0.055, 0.055, 0.014, Color("b9c4c1") if i % 2 == 0 else Color("8fa39c"), 10)
			_monitor(frame, Vector3(length * 0.24, top, 0.12), 9, 172.0)
			_keyboard(frame, Vector3(length * 0.24, top, -0.22), 176.0)
			_papers(frame, Vector3(length * 0.4, top, -0.1), 4, 0.22)
			_basin(frame, Vector3(length * 0.5 - 0.42, top, 0.0))
		2:
			# A centrifuge, bottles and flasks, a shelf of reagents down the middle.
			_centrifuge(frame, Vector3(-length * 0.36, top, 0.02))
			_placed(frame, "metal", Vector3(length * 0.14, top + 0.2, 0), Vector3(length * 0.42, 0.02, 0.26), Color("8d9391"))
			_placed(frame, "metal", Vector3(length * 0.14, top + 0.44, 0), Vector3(length * 0.42, 0.02, 0.26), Color("8d9391"))
			for edge in [-1.0, 1.0]:
				_placed(frame, "metal", Vector3(length * 0.14 + edge * length * 0.21, top + 0.23, 0), Vector3(0.02, 0.46, 0.26), Color("7d8482"))
			for shelf in range(3):
				var count := 6 if shelf > 0 else 4
				for i in range(count):
					_flask(frame, Vector3(length * 0.14 - length * 0.19 + (i + random.randf_range(0.1, 0.9)) * length * 0.38 / count, top + [0.0, 0.21, 0.45][shelf], random.randf_range(-0.07, 0.07)), random.randf_range(0.03, 0.05), random.randf_range(0.12, 0.2), random.randi() % 6)
			for i in range(3):
				_flask(frame, Vector3(-length * 0.14 + i * 0.13, top, random.randf_range(0.1, 0.3)), 0.055, 0.2, [5, 1, 5][i])
			_tube_rack(frame, Vector3(-length * 0.1, top, -0.26), 10, 0.0)
			_papers(frame, Vector3(length * 0.43, top, 0.2), 3, 0.16)
		_:
			# An analyser, a sealed sample case and a screen with a warning on it.
			_analyser(frame, Vector3(-length * 0.5 + 0.4, top, -0.1))
			_monitor(frame, Vector3(length * 0.5 - 0.38, top, -0.08), 4, 14.0, Vector2(0.48, 0.3))
			_keyboard(frame, Vector3(length * 0.5 - 0.4, top, 0.26), 10.0)
			_sample_box(frame, Vector3(0.14, top, -0.18), -8.0)
	_chunk("Lab")
	_solid(pos + Vector3(0, 0.525, 0), Vector3(length, 1.05, 0.92), true, yaw)

## A flat screen on a stand. `at` is the middle of its foot, in the space of `frame`; it
## looks along local +z, turned by `turn` degrees, and shows `picture` (see _screen).
func _monitor(frame: Transform3D, at: Vector3, picture: int, turn: float = 0.0, size: Vector2 = Vector2(0.54, 0.33)) -> void:
	var stand := frame * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	_placed(stand, "plain", Vector3(0, 0.008, 0), Vector3(0.24, 0.016, 0.17), Color("15181a"))
	_placed(stand, "plain", Vector3(0, 0.14, -0.045), Vector3(0.045, 0.27, 0.03), Color("15181a"))
	_placed(stand, "plain", Vector3(0, 0.1 + size.y * 0.5, -0.012), Vector3(size.x + 0.03, size.y + 0.03, 0.03), Color("0c0e0f"), Vector3(-5, 0, 0))
	_screen(stand, Vector3(0, 0.1 + size.y * 0.5, 0.005), size, picture, -1.0, 5.0)

func _keyboard(frame: Transform3D, at: Vector3, turn: float = 0.0) -> void:
	var base := frame * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	_placed(base, "plain", Vector3(0, 0.01, 0), Vector3(0.44, 0.02, 0.15), Color("16191b"))
	_placed(base, "plain", Vector3(-0.015, 0.022, 0), Vector3(0.38, 0.004, 0.12), Color("2c3135"))
	_placed(base, "plain", Vector3(0.31, 0.013, 0.01), Vector3(0.06, 0.026, 0.1), Color("1d2022"))

func _mug(frame: Transform3D, at: Vector3) -> void:
	batch.cylinder(mats["plain"], frame * at, 0.04, 0.042, 0.095, _vary(Color("b9b4a6"), 0.1), 9)
	batch.cylinder(mats["plain"], frame * (at + Vector3(0, 0.086, 0)), 0.034, 0.034, 0.01, Color("1c1410"), 9)
	_placed(frame, "plain", at + Vector3(0.052, 0.05, 0), Vector3(0.022, 0.05, 0.012), Color("b9b4a6"))

## Sheets of paper, strewn about `at`.
func _papers(frame: Transform3D, at: Vector3, count: int, spread: float) -> void:
	for i in range(count):
		_placed(frame, "plain", at + Vector3(random.randf_range(-spread, spread), 0.002 + i * 0.0014, random.randf_range(-spread, spread) * 0.6), Vector3(0.21, 0.0012, 0.297), _vary(Color("bdbab0"), 0.05), Vector3(0, random.randf_range(-70, 70), 0))

## A desk lamp that still burns; `turn` is where its head points (degrees).
func _desk_lamp(frame: Transform3D, at: Vector3, turn: float) -> void:
	var base := frame * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	batch.cylinder(mats["plain"], base.origin, 0.075, 0.075, 0.018, Color("15181a"), 10)
	_pipe(base * Vector3(0, 0.018, 0), base * Vector3(0, 0.3, -0.1), 0.01, Color("3a3f42"), 6)
	_pipe(base * Vector3(0, 0.3, -0.1), base * Vector3(0, 0.36, 0.14), 0.01, Color("3a3f42"), 6)
	_placed(base, "plain", Vector3(0, 0.36, 0.19), Vector3(0.09, 0.04, 0.16), Color("15181a"), Vector3(18, 0, 0))
	_glow_box(base * Vector3(0, 0.338, 0.195), Vector3(0.07, 0.008, 0.13), Color("ffe2b0"), 4.5, base.basis * Basis(Vector3.RIGHT, deg_to_rad(18.0)))

## A hard case for samples, yellow with a black band; `turn` in degrees.
func _sample_box(frame: Transform3D, at: Vector3, turn: float) -> void:
	var base := frame * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	_placed(base, "plain", Vector3(0, 0.1, 0), Vector3(0.48, 0.2, 0.32), Color("a88c26"))
	_placed(base, "plain", Vector3(0, 0.11, 0), Vector3(0.486, 0.022, 0.326), Color("0f1011"))
	_placed(base, "plain", Vector3(0, 0.1, 0.162), Vector3(0.18, 0.11, 0.004), Color("111213"))
	_placed(base, "plain", Vector3(0, 0.1, 0.165), Vector3(0.07, 0.07, 0.004), Color("c9a227"))
	for edge in [-1.0, 1.0]:
		_placed(base, "metal", Vector3(edge * 0.16, 0.115, 0.166), Vector3(0.04, 0.05, 0.012), Color("9aa0a3"))
	_placed(base, "plain", Vector3(0, 0.215, 0), Vector3(0.16, 0.03, 0.03), Color("0d0e0f"))

func _microscope(frame: Transform3D, at: Vector3, turn: float) -> void:
	var base := frame * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	if mats.has("enamel") and _cellar_prop("microscope_b" if turn > 170.0 else "microscope_c", base):
		return
	_placed(base, "epoxy", Vector3(0, 0.02, 0), Vector3(0.2, 0.04, 0.28), Color("d5d8d4"))
	_placed(base, "epoxy", Vector3(0, 0.19, -0.1), Vector3(0.06, 0.34, 0.07), Color("d5d8d4"))
	_placed(base, "plain", Vector3(0, 0.125, 0.02), Vector3(0.15, 0.012, 0.15), Color("17191a"))
	batch.cylinder(mats["metal"], base * Vector3(0, 0.16, 0.02), 0.02, 0.03, 0.13, Color("2a2d2e"), 8)
	_placed(base, "epoxy", Vector3(0, 0.34, -0.03), Vector3(0.1, 0.09, 0.2), Color("d5d8d4"))
	for side in [-1.0, 1.0]:
		batch.cylinder(mats["plain"], base * Vector3(side * 0.03, 0.37, 0.05), 0.016, 0.016, 0.11, Color("15181a"), 6, base.basis * Basis(Vector3.RIGHT, deg_to_rad(42.0)))
	_glow_box(base * Vector3(0, 0.05, 0.02), Vector3(0.05, 0.012, 0.05), Color("fff3c9"), 3.0, base.basis)

## A rack of sample tubes; some of what is in them glows faintly.
func _tube_rack(frame: Transform3D, at: Vector3, tubes: int, turn: float) -> void:
	var base := frame * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	var long := 0.06 + tubes * 0.045
	_placed(base, "plain", Vector3(0, 0.05, 0), Vector3(long, 0.1, 0.12), Color("d9d4c4"))
	_placed(base, "plain", Vector3(0, 0.102, 0), Vector3(long - 0.03, 0.004, 0.09), Color("a39f92"))
	for i in range(tubes):
		var x := -long * 0.5 + 0.052 + i * 0.045
		var pick := random.randi() % 5
		if pick == 0:
			batch.cylinder(mats["steady"], base * Vector3(x, 0.06, 0), 0.012, 0.012, 0.1, Color(0.16, 0.5, 0.2), 5, base.basis)
		else:
			batch.cylinder(mats["plain"], base * Vector3(x, 0.06, 0), 0.012, 0.012, 0.1, [Color("7fbf8a"), Color("b84a3a"), Color("c7b56a"), Color("8fa6b3")][pick - 1], 5, base.basis)
		batch.cylinder(mats["plain"], base * Vector3(x, 0.16, 0), 0.014, 0.014, 0.014, Color("2b4f8a"), 5, base.basis)

## A bottle or a flask. `filling` picks what is in it; 5 is the green fluid of the tanks.
func _flask(frame: Transform3D, at: Vector3, radius: float, tall: float, filling: int) -> void:
	var tones := [Color("6f4a2a"), Color("8fa6b3"), Color("b9b08a"), Color("35505a"), Color("7a3a34"), Color(0.14, 0.46, 0.18)]
	var body := tall * 0.62
	batch.cylinder(mats["steady"] if filling == 5 else mats["plain"], frame * at, radius, radius, body, tones[filling], 8)
	batch.cylinder(mats["plain"], frame * (at + Vector3(0, body, 0)), radius, radius * 0.38, tall * 0.2, (tones[filling] as Color).lightened(0.25) if filling != 5 else Color("9fb5aa"), 8)
	batch.cylinder(mats["plain"], frame * (at + Vector3(0, body + tall * 0.2, 0)), radius * 0.38, radius * 0.38, tall * 0.12, Color("c5cfca"), 6)
	batch.cylinder(mats["plain"], frame * (at + Vector3(0, body + tall * 0.32, 0)), radius * 0.46, radius * 0.46, tall * 0.06, Color("1d2022"), 6)

func _centrifuge(frame: Transform3D, at: Vector3) -> void:
	batch.cylinder(mats["epoxy"], frame * at, 0.23, 0.23, 0.27, Color("c4c8c3"), 14)
	batch.cylinder(mats["plain"], frame * (at + Vector3(0, 0.27, 0)), 0.22, 0.18, 0.05, Color("25292c"), 14)
	batch.cylinder(mats["plain"], frame * (at + Vector3(0, 0.32, 0)), 0.07, 0.07, 0.012, Color("0d0f10"), 8)
	_placed(frame, "plain", at + Vector3(0, 0.12, 0.225), Vector3(0.2, 0.1, 0.03), Color("15181a"))
	_screen(frame, at + Vector3(-0.035, 0.12, 0.242), Vector2(0.1, 0.06), 2)
	_led(frame * (at + Vector3(0.065, 0.135, 0.241)), Vector3(0.018, 0.018, 0.004), Color("ffb347"), 2.8, 0.4, frame.basis)

## A table-top analyser with a screen that shows the lanes of its last run.
func _analyser(frame: Transform3D, at: Vector3) -> void:
	_placed(frame, "epoxy", at + Vector3(0, 0.22, 0), Vector3(0.62, 0.44, 0.5), Color("c4c8c3"))
	_placed(frame, "plain", at + Vector3(0, 0.26, 0.252), Vector3(0.56, 0.3, 0.006), Color("15181a"))
	_screen(frame, at + Vector3(-0.1, 0.27, 0.257), Vector2(0.3, 0.22), 9)
	_placed(frame, "plain", at + Vector3(0.17, 0.2, 0.258), Vector3(0.16, 0.035, 0.006), Color("050607"))
	for i in range(3):
		_led(frame * (at + Vector3(0.12 + i * 0.05, 0.32, 0.257)), Vector3(0.022, 0.022, 0.004), [Color("5ee07a"), Color("58c8ff"), Color("ffb347")][i], 2.8, [1.0, 0.7, 0.4][i], frame.basis)
	_placed(frame, "plain", at + Vector3(0, 0.02, 0), Vector3(0.58, 0.04, 0.46), Color("1b1e20"))
	_placed(frame, "plain", at + Vector3(0.1, 0.445, -0.05), Vector3(0.3, 0.012, 0.3), Color("9da3a0"))

## A steel basin let into a worktop, with its tap.
func _basin(frame: Transform3D, at: Vector3) -> void:
	_placed(frame, "metal", at + Vector3(0, 0.004, 0), Vector3(0.52, 0.008, 0.46), Color("8f9593"))
	_placed(frame, "plain", at + Vector3(0, 0.009, 0.03), Vector3(0.42, 0.004, 0.32), Color("1d2123"))
	_pipe(frame * (at + Vector3(0, 0.0, -0.18)), frame * (at + Vector3(0, 0.28, -0.18)), 0.016, Color("b6bab8"), 6)
	_pipe(frame * (at + Vector3(0, 0.28, -0.18)), frame * (at + Vector3(0, 0.3, -0.02)), 0.014, Color("b6bab8"), 6)
	_placed(frame, "metal", at + Vector3(0.07, 0.03, -0.18), Vector3(0.05, 0.02, 0.02), Color("b6bab8"))

## A stool with a round seat on a star of five feet. A fallen one lies on its side.
func _stool(pos: Vector3, yaw: float, fallen: bool = false) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	if fallen:
		frame = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, PI * 0.5), pos + Vector3(0, 0.2, 0))
	batch.cylinder(mats["plain"], frame * Vector3(0, 0.58, 0), 0.17, 0.17, 0.05, Color("1c1f21"), 12, frame.basis)
	batch.cylinder(mats["metal"], frame * Vector3(0, 0.06, 0), 0.022, 0.022, 0.52, Color("9aa0a3"), 6, frame.basis, false)
	batch.cylinder(mats["metal"], frame * Vector3(0, 0.26, 0), 0.15, 0.15, 0.014, Color("9aa0a3"), 12, frame.basis, false)
	for spoke in range(5):
		_placed(frame, "metal", Basis(Vector3.UP, spoke * TAU / 5.0) * Vector3(0.14, 0.05, 0), Vector3(0.28, 0.03, 0.04), Color("2a2d2e"), Vector3(0, spoke * 72.0, 0))

## A specimen tank: the radius of its glass, the height above the floor at which the
## glass begins, and how tall the glass is.
const TANK_GLASS := 0.55
const TANK_LOW := 0.42
const TANK_TALL := 2.0

## The steel of a specimen tank, its front towards +z: foot and cap with a lamp ring
## each, four struts between them, hoses to the pipes under the ceiling, and on the foot
## a control box with a screen. `tag` is the number on its cap. `picture` and `number`
## are what the screen shows (see _screen), `tint` the colour of the lamp rings (black:
## they are out).
func _tank_frame(pos: Vector3, tag: String, picture: int, number: float, tint: Color) -> void:
	_chunk("Lab")
	var steel := Color("2c3134")
	var pale := Color("5b6469")
	var top := TANK_LOW + TANK_TALL
	batch.cylinder(mats["metal"], pos, 0.74, 0.74, 0.05, Color("17191b"), 20)
	batch.cylinder(mats["steel"], pos + Vector3(0, 0.05, 0), 0.68, 0.63, 0.3, steel, 20)
	batch.cylinder(mats["steel"], pos + Vector3(0, 0.35, 0), 0.6, 0.58, TANK_LOW - 0.35, pale, 20)
	batch.cylinder(mats["steel"], pos + Vector3(0, top, 0), 0.58, 0.6, 0.07, pale, 20)
	batch.cylinder(mats["steel"], pos + Vector3(0, top + 0.07, 0), 0.63, 0.68, 0.27, steel, 20)
	batch.cylinder(mats["metal"], pos + Vector3(0, top + 0.34, 0), 0.36, 0.32, 0.1, Color("202427"), 14)
	for angle in [52.0, 128.0, 232.0, 308.0]:
		var around := Vector3(sin(deg_to_rad(angle)), 0, cos(deg_to_rad(angle)))
		batch.cylinder(mats["metal"], pos + around * 0.615 + Vector3(0, 0.35, 0), 0.02, 0.02, top - 0.28, Color("8d9498"), 6, Basis.IDENTITY, false)
		for clamp_y in [TANK_LOW + 0.02, top - 0.06]:
			var y: float = clamp_y
			_part("metal", pos + around * 0.6 + Vector3(0, y, 0), Vector3(0.07, 0.04, 0.07), Color("3a4044"), Vector3(0, angle, 0))
	if tint != Color.BLACK:
		for ring in [TANK_LOW - 0.04, top + 0.018]:
			var y: float = ring
			batch.cylinder(mats["steady"], pos + Vector3(0, y, 0), 0.606, 0.606, 0.016, tint, 20, Basis.IDENTITY, false)
	# Hoses run from the pump head on the cap back to the pipes along the wall.
	for side in [-1.0, 1.0]:
		var x: float = side * 0.17
		_hose(pos + Vector3(x, top + 0.42, -0.2), Vector3(pos.x + x * 1.6, CELLAR_TOP - 0.24, pos.z - 0.64), 0.045, Color("16181a"), 0.05, Vector3.ZERO, 5)
		batch.cylinder(mats["metal"], pos + Vector3(x, top + 0.4, -0.2), 0.06, 0.06, 0.06, Color("6f767a"), 8)
	_pipe(pos + Vector3(0, top + 0.44, 0.12), Vector3(pos.x, CELLAR_TOP, pos.z + 0.12), 0.03, Color("5c6a6e"), 6)
	# The number, up on the cap where it is read from across the hall.
	_part("plain", pos + Vector3(0, top + 0.2, 0.66), Vector3(0.5, 0.17, 0.03), Color("0d1011"))
	lab_parts.append(lettering(tag, pos + Vector3(0, top + 0.2, 0.677), 15, Color("cfdfe2")))
	# The control box on the foot, its face leaning back towards whoever stands before it.
	var box := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-24.0)), pos + Vector3(0, 0.24, 0.7))
	_placed(box, "metal", Vector3(0, 0, -0.05), Vector3(0.5, 0.26, 0.1), Color("1b1f22"))
	_placed(box, "plain", Vector3(-0.08, 0, 0.001), Vector3(0.3, 0.2, 0.004), Color("07090a"))
	_screen(box, Vector3(-0.08, 0, 0.005), Vector2(0.27, 0.17), picture, number)
	for i in range(3):
		var lamp: Color = [Color("5ee07a"), Color("ffb347"), Color("ff3a2a")][i] if picture != 4 else Color("ff3a2a")
		var code: float = [1.0, 0.7, 0.1][i] if picture != 4 else 0.4
		_led(box * Vector3(0.15 + (i % 2) * 0.06, 0.05 - (0.07 if i == 2 else 0.0), 0.003), Vector3(0.028, 0.028, 0.006), lamp, 3.0, code, box.basis)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.3
		_pipe(pos + Vector3(x, 0.2, -0.6), Vector3(pos.x + x, pos.y + 0.2, pos.z - 0.79), 0.045, Color("5c6a6e"), 6)
	_round_solid(pos, 0.62, top + 0.44)

## Specimen tank: a column of fluid that glows a sickly green between a steel foot and
## cap, bubbles rising in it, and adrift in it one of the infected: `kind` is its build
## (InfectedVisual.KINDS), `pose` how it hangs there (LabSpecimen.POSES), `turn` how far it
## is turned away from the room (degrees), `eyes` how brightly its eyes still shine and
## `beats` whether the screen on the foot still shows a pulse.
func _tank(pos: Vector3, tag: String, kind: String, pose: String, turn: float, eyes: float, beats: bool, flicker: float) -> void:
	_tank_frame(pos, tag, 1, random.randf() * 0.45 + (0.0 if beats else 0.5), Color(0.5, 1.0, 0.62) * 0.9)
	var top := TANK_LOW + TANK_TALL
	_chunk("LabTanks" + ("West" if pos.x < 0.0 else "East"), false)
	batch.cylinder(mats["fluid"], pos + Vector3(0, TANK_LOW, 0), TANK_GLASS - 0.035, TANK_GLASS - 0.035, TANK_TALL, Color.WHITE, 24)
	batch.cylinder(mats["bubbles"], pos + Vector3(0, TANK_LOW, 0), 0.34, 0.34, TANK_TALL, Color.WHITE, 16, Basis.IDENTITY, false)
	batch.cylinder(mats["glass"], pos + Vector3(0, TANK_LOW, 0), TANK_GLASS, TANK_GLASS, TANK_TALL, Color.WHITE, 24, Basis.IDENTITY, false)
	_chunk("Lab")
	_lab_lamp(_light(pos + Vector3(0, 1.4, 0.1), Color(0.42, 1.0, 0.5), 1.3, 2.6, false, flicker, 0.9))
	# The models are not there for the editor: it only shows the room.
	if Engine.is_editor_hint():
		return
	var body := LabSpecimen.create(kind, pose, TANK_GLASS - 0.05, TANK_TALL, eyes, pos.x * 1.7)
	body.position = pos + Vector3(0, TANK_LOW, 0)
	body.rotation.y = deg_to_rad(turn)
	add_child(body)
	lab_parts.append(body)
	specimens.append(body)
	# It hangs on a line from the cap, and a tube runs down its back.
	var hook := body.position + body.basis * body.nape
	_hose(pos + Vector3(0, top, -0.08), hook, 0.018, Color("0b0d0d"), -0.02, Vector3(0, 0, -0.08), 5)
	_hose(pos + Vector3(0.12, top, -0.2), hook + Vector3(0.03, -0.25, -0.02), 0.012, Color("1c2a22"), 0.0, Vector3(0.1, 0, -0.1), 6)

## A tank whose glass has burst from the inside. What it held is gone: jagged glass is
## left in foot and cap, a rest of the fluid stands in the foot and has run out over the
## floor, the lamp rings are dead and the screen on the foot shows a warning.
func _burst_tank(pos: Vector3, tag: String) -> void:
	_tank_frame(pos, tag, 4, 0.3, Color.BLACK)
	var top := TANK_LOW + TANK_TALL
	_chunk("LabTanksEast", false)
	# The glass broke towards the room: little is left of it in front, more at the back.
	var sides := 28
	for edge in [0, 1]:
		var heights: Array = []
		for i in range(sides + 1):
			var behind := 0.5 - 0.5 * cos(TAU * i / sides)
			heights.append(random.randf_range(0.03, 0.16) + behind * random.randf_range(0.15, 0.75 if edge == 0 else 0.4))
		heights[sides] = heights[0]
		for i in range(sides):
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var p0 := pos + Vector3(sin(a0), 0, cos(a0)) * TANK_GLASS
			var p1 := pos + Vector3(sin(a1), 0, cos(a1)) * TANK_GLASS
			if edge == 0:
				batch.quad(mats["shard"], p0 + Vector3(0, TANK_LOW, 0), p1 + Vector3(0, TANK_LOW, 0), p1 + Vector3(0, TANK_LOW + float(heights[i + 1]), 0), p0 + Vector3(0, TANK_LOW + float(heights[i]), 0))
			else:
				batch.quad(mats["shard"], p0 + Vector3(0, top - float(heights[i]), 0), p1 + Vector3(0, top - float(heights[i + 1]), 0), p1 + Vector3(0, top, 0), p0 + Vector3(0, top, 0))
	# Splinters on the floor in front of it.
	for i in range(14):
		var angle := random.randf_range(-1.1, 1.1)
		var at := pos + Vector3(sin(angle), 0, cos(angle)) * random.randf_range(0.8, 1.9) + Vector3(0, 0.009, 0)
		var turn := Basis(Vector3.UP, random.randf() * TAU)
		var size := random.randf_range(0.03, 0.09)
		batch.triangle(mats["shard"], at + turn * Vector3(-size, 0, 0), at + turn * Vector3(size * 0.6, 0, -size * 0.5), at + turn * Vector3(size * 0.2, random.randf_range(0.0, 0.03), size))
	# What is left of the fluid: a hand's breadth in the foot, and what ran out.
	batch.cylinder(mats["fluid"], pos + Vector3(0, TANK_LOW, 0), TANK_GLASS - 0.035, TANK_GLASS - 0.035, 0.09, Color.WHITE, 24)
	for pool in [[Vector3(0.05, 0, 0.9), 0.56], [Vector3(-0.38, 0, 1.28), 0.36], [Vector3(0.42, 0, 1.3), 0.3], [Vector3(-0.12, 0, 1.62), 0.24], [Vector3(-0.72, 0, 0.92), 0.2]]:
		batch.cylinder(mats["wet"], pos + (pool[0] as Vector3) + Vector3(0, 0.004, 0), float(pool[1]), float(pool[1]), 0.003, Color.WHITE, 24)
	_chunk("Lab")
	# The line it hung on, and the tube from its back: torn off.
	_hose(pos + Vector3(0, top, -0.08), pos + Vector3(0.1, top - 0.75, 0.05), 0.018, Color("0b0d0d"), 0.0, Vector3(0.06, 0, 0.05), 5)
	_hose(pos + Vector3(0.12, top, -0.2), pos + Vector3(-0.16, top - 1.15, -0.1), 0.012, Color("1c2a22"), 0.0, Vector3(-0.12, 0, 0.1), 6)
	_lab_lamp(_light(pos + Vector3(0, 0.6, 0.5), Color(0.42, 1.0, 0.5), 0.6, 2.2, false, 0.5, 0.9))

## Wet prints of bare feet in the fluid of the tanks, from `from` to `to`: they fade as
## they go. (They are drawn in the fluid's own material and glow like it.)
func _wet_prints(from: Vector3, to: Vector3, steps: int, bow: float) -> void:
	var last := from
	for i in range(steps):
		var t := (i + 1.0) / steps
		var across := (to - from).cross(Vector3.UP).normalized()
		var at := from.lerp(to, t) + across * (bow * 4.0 * t * (1.0 - t))
		var heading := (at - last).normalized()
		var side := heading.cross(Vector3.UP) * (0.14 if i % 2 == 0 else -0.14)
		var turn := Basis(Vector3.UP, atan2(heading.x, heading.z))
		var fade := 1.0 - 0.55 * t
		var spot := at + side + Vector3(0, 0.004, 0)
		batch.ellipsoid(mats["wet"], spot, Vector3(0.055, 0.002, 0.125) * fade, Color.WHITE, turn, 8, 3)
		batch.ellipsoid(mats["wet"], spot + turn * Vector3(0, 0, 0.16) * fade, Vector3(0.062, 0.002, 0.055) * fade, Color.WHITE, turn, 8, 3)
		for toe in range(4):
			batch.ellipsoid(mats["wet"], spot + turn * Vector3(-0.055 + toe * 0.037, 0, 0.25 - absf(toe - 1.5) * 0.015) * fade, Vector3(0.015, 0.002, 0.02) * fade, Color.WHITE, turn, 6, 3)
		last = at

## The specimen tanks along the north wall and what belongs to them: the pump in the
## corner, the desk from which they were watched, and the way the one that got out took.
func _lab_tanks(f: float) -> void:
	_tank(Vector3(-6.85, f, -24.2), "P-01", "leech", "curled", 24.0, 0.6, false, 0.1)
	_tank(Vector3(-5.35, f, -24.2), "P-02", "striker", "reaching", 8.0, 1.0, true, 0.45)
	_tank(Vector3(-3.85, f, -24.2), "P-03", "normalzombie", "adrift", -12.0, 0.45, false, 0.07)
	_burst_tank(Vector3(4.6, f, -24.2), "P-06")
	_tank(Vector3(6.3, f, -24.2), "P-07", "stalker", "adrift", -9.0, 0.5, false, 0.08)
	# Paint on the floor round them: a yellow line, and inside it a darker coat.
	_chunk("LabTrim", false)
	for x in [-6.85, -5.35, -3.85, 4.6, 6.3]:
		var at: float = x
		batch.cylinder(mats["plain"], Vector3(at, f + 0.001, -24.2), 1.02, 1.02, 0.002, Color("c9a227"), 28)
	for x in [-6.85, -5.35, -3.85, 4.6, 6.3]:
		var at: float = x
		batch.cylinder(mats["epoxy"], Vector3(at, f + 0.002, -24.2), 0.95, 0.95, 0.002, Color("4a514c"), 28)
	for x in [-6.1, -4.6, 5.45]:
		var at: float = x
		_part("metal", Vector3(at, f + 0.006, -23.42), Vector3(0.34, 0.006, 0.18), Color("1b1e20"))
		for i in range(5):
			_part("plain", Vector3(at - 0.12 + i * 0.06, f + 0.01, -23.42), Vector3(0.02, 0.004, 0.14), Color("050607"))
	# A pipe along the foot of the wall feeds them, from the pump in the corner.
	_chunk("Lab")
	_pipe(Vector3(-7.6, f + 0.2, -24.93), Vector3(-3.2, f + 0.2, -24.93), 0.05, Color("5c6a6e"))
	_pipe(Vector3(3.9, f + 0.2, -24.93), Vector3(7.1, f + 0.2, -24.93), 0.05, Color("5c6a6e"))
	_part("steel", Vector3(5.45, f + 0.5, -24.72), Vector3(0.5, 1.0, 0.56), Color("3a4146"))
	_solid(Vector3(5.45, f + 0.5, -24.72), Vector3(0.5, 1.0, 0.56))
	for i in range(2):
		batch.cylinder(mats["plain"], Vector3(5.33 + i * 0.24, f + 0.72, -24.436), 0.075, 0.075, 0.02, Color("a8281c") if i == 0 else Color("2f6fb0"), 12, Basis(Vector3.RIGHT, PI / 2), false)
		_part("plain", Vector3(5.33 + i * 0.24, f + 0.72, -24.425), Vector3(0.15, 0.018, 0.012), Color("a8281c") if i == 0 else Color("2f6fb0"), Vector3(0, 0, 40))
		_pipe(Vector3(5.33 + i * 0.24, f + 1.0, -24.7), Vector3(5.33 + i * 0.24, CELLAR_TOP - 0.24 - i * 0.2, -24.84), 0.035, Color("5c6a6e") if i == 0 else Color("7a4a3a"), 6)
	_part("plain", Vector3(5.45, f + 0.36, -24.437), Vector3(0.36, 0.14, 0.006), Color("c9a227"))
	_part("steel", Vector3(-7.8, f + 0.75, -24.225), Vector3(0.4, 1.5, 1.55), Color("3a4146"))
	_solid(Vector3(-7.8, f + 0.75, -24.225), Vector3(0.4, 1.5, 1.55))
	_chunk("LabTrim", false)
	_part("plain", Vector3(-7.8, f + 1.0, -23.447), Vector3(0.34, 0.8, 0.006), Color("242a2e"))
	for i in range(2):
		batch.cylinder(mats["plain"], Vector3(-7.88 + i * 0.16, f + 1.22, -23.444), 0.06, 0.06, 0.016, Color("d9dcd6"), 12, Basis(Vector3.RIGHT, PI / 2))
		_part("plain", Vector3(-7.88 + i * 0.16 + 0.015, f + 1.235, -23.426), Vector3(0.006, 0.05, 0.003), Color("b02a1e"), Vector3(0, 0, -35.0 + i * 80.0))
	batch.cylinder(mats["plain"], Vector3(-7.8, f + 0.86, -23.444), 0.1, 0.1, 0.02, Color("a8281c"), 14, Basis(Vector3.RIGHT, PI / 2), false)
	for spoke in range(2):
		_part("plain", Vector3(-7.8, f + 0.86, -23.43), Vector3(0.2, 0.02, 0.012), Color("a8281c"), Vector3(0, 0, spoke * 90.0))
	_led(Vector3(-7.92, f + 1.36, -23.444), Vector3(0.03, 0.03, 0.006), Color("5ee07a"), 3.0, 0.4)
	_part("plain", Vector3(-7.76, f + 1.36, -23.445), Vector3(0.2, 0.05, 0.004), Color("c9a227"))
	_hose(Vector3(-7.75, f + 1.5, -24.6), Vector3(-7.4, CELLAR_TOP - 0.24, -24.84), 0.04, Color("16181a"), -0.1, Vector3.ZERO, 5)
	_lab_tank_desk(f)
	# --- The one from P-06 went through the air shaft: its grille lies torn off on the
	# floor, and its wet prints lead from the tank to the hole.
	_part("plain", Vector3(2.15, f + 0.44, -24.987), Vector3(0.86, 0.62, 0.006), Color("020303"))
	for bar in [[Vector3(2.15, f + 0.78, -24.98), Vector3(0.98, 0.06, 0.03)], [Vector3(2.15, f + 0.1, -24.98), Vector3(0.98, 0.06, 0.03)], [Vector3(1.69, f + 0.44, -24.98), Vector3(0.06, 0.74, 0.03)], [Vector3(2.61, f + 0.44, -24.98), Vector3(0.06, 0.74, 0.03)]]:
		_part("metal", bar[0], bar[1], Color("4a5156"))
	var grille := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-84.0), deg_to_rad(28.0), deg_to_rad(6.0))), Vector3(2.75, f + 0.05, -23.95))
	_placed(grille, "metal", Vector3.ZERO, Vector3(0.9, 0.66, 0.02), Color("3a4045"))
	for i in range(7):
		_placed(grille, "plain", Vector3(0, -0.27 + i * 0.09, 0.012), Vector3(0.8, 0.04, 0.008), Color("0a0c0d"), Vector3(18, 0, 0))
	for i in range(4):
		_part("plain", Vector3(2.75 + i * 0.07, f + 1.05 - i * 0.04, -24.984), Vector3(0.012, 0.36, 0.004), Color("c9d2cd"), Vector3(0, 0, -24.0 - i * 3.0))
	_chunk("LabTanksEast", false)
	_wet_prints(Vector3(4.45, f, -23.2), Vector3(2.4, f, -24.5), 7, -0.45)
	_chunk("Lab")

## The desk from which the tanks were watched: it stands against the west wall between
## the window of the containment room and the pump, a screen for every tank in its
## sloping top, and over it the board that says what happened.
func _lab_tank_desk(f: float) -> void:
	_chunk("Lab")
	var desk := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-7.69, f, -22.9))
	_placed(desk, "steel", Vector3(0, 0.45, -0.04), Vector3(1.0, 0.9, 0.54), Color("353c41"))
	_placed(desk, "plain", Vector3(0, 0.05, 0.02), Vector3(0.9, 0.1, 0.5), Color("101213"))
	var slope := desk * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-58.0)), Vector3(0, 1.08, 0.0))
	_placed(slope, "steel", Vector3(0, 0, -0.03), Vector3(1.0, 0.56, 0.06), Color("2b3136"))
	_placed(desk, "epoxy", Vector3(0, 0.915, 0.22), Vector3(1.0, 0.03, 0.2), Color("b9beb8"))
	_solid(Vector3(-7.69, f + 0.65, -22.9), Vector3(1.0, 1.3, 0.62), true, PI / 2)
	_chunk("LabTrim", false)
	for i in range(3):
		_placed(slope, "plain", Vector3(-0.325 + i * 0.325, 0.03, 0.002), Vector3(0.3, 0.26, 0.004), Color("050607"))
		_screen(slope, Vector3(-0.325 + i * 0.325, 0.03, 0.006), Vector2(0.27, 0.23), 1, [0.6, 0.16, 0.72][i])
		for k in range(4):
			_led(slope * Vector3(-0.42 + i * 0.325 + k * 0.045, -0.17, 0.003), Vector3(0.024, 0.022, 0.006), [Color("5ee07a"), Color("ffb347"), Color("58c8ff"), Color("ff3a2a")][k], 2.8, [1.0, 0.7, 0.85, 0.1][k], slope.basis)
	_keyboard(desk, Vector3(-0.08, 0.93, 0.22), 3.0)
	_papers(desk, Vector3(0.36, 0.931, 0.22), 3, 0.05)
	# The board on the wall above: one tank is empty.
	_part("plain", Vector3(-7.96, f + 1.92, -22.9), Vector3(0.05, 0.6, 1.0), Color("0c0e0f"))
	_screen(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-7.932, f + 1.92, -22.9)), Vector3.ZERO, Vector2(0.94, 0.52), 4, 0.1)
	var alert := lettering("P-06\nEINDÄMMUNG VERLOREN", Vector3(-7.925, f + 1.93, -23.08), 13, Color("ff5a44"))
	alert.rotation.y = PI / 2
	lab_parts.append(alert)
	_stool(Vector3(-7.05, f, -22.55), 1.0, true)
	_chunk("Lab")

## A swivel chair, its seat towards local +z. A fallen one lies on its back.
func _lab_chair(pos: Vector3, yaw: float, fallen: bool = false) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	if fallen:
		frame = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI * 0.5), pos + Vector3(0, 0.26, 0))
	for spoke in range(5):
		_placed(frame, "plain", Basis(Vector3.UP, spoke * TAU / 5.0) * Vector3(0.15, 0.05, 0), Vector3(0.3, 0.035, 0.05), Color("15181a"), Vector3(0, spoke * 72.0, 0))
	batch.cylinder(mats["metal"], frame * Vector3(0, 0.06, 0), 0.025, 0.025, 0.36, Color("8d9498"), 6, frame.basis, false)
	_placed(frame, "cloth", Vector3(0, 0.46, 0), Vector3(0.46, 0.08, 0.44), Color("23292d"))
	_placed(frame, "cloth", Vector3(0, 0.8, -0.2), Vector3(0.42, 0.5, 0.07), Color("23292d"), Vector3(-6, 0, 0))
	_placed(frame, "plain", Vector3(0, 0.52, -0.2), Vector3(0.06, 0.16, 0.04), Color("15181a"))

## The servers along the east wall: six racks in a row under a cable ladder, the cooling
## at the north end of the row and the power cabinet at its south end, with the board
## that shows what is being done to the archive. Five of the racks have a drive that can
## be pulled (see `servers`).
func _lab_servers(f: float) -> void:
	var row := ["compute", "storage", "compute", "storage", "network", "compute"]
	var turn := Basis(Vector3.UP, -PI / 2)
	for i in range(6):
		var at := Vector3(7.58, f, -22.15 + i * 0.9)
		var bay := _server_rack(at, -PI / 2, row[i], "B-%02d" % (i + 1))
		if bay == Vector3.INF:
			continue
		# The drive in the bay is a thing of its own: it can be slid out and taken away.
		var home := bay + turn * Vector3(0, 0, -0.152)
		var outer := _begin_gate()
		_caddy(Transform3D(turn, home), Vector3.ZERO, 4 * RACK_UNIT - 0.026)
		var drive := _lab_piece(outer, home, "Drive%d" % servers.size())
		servers.append({"pos": Vector3(6.5, f, at.z), "yaw": -PI / 2, "bay": bay, "out": turn * Vector3(0, 0, 1), "drive": drive, "home": home})
	_solid(Vector3(7.58, f + 1.05, -19.9), Vector3(0.84, 2.1, 5.4))
	# --- North of the row: the cooling unit, and in the corner the chiller that feeds
	# it and the tanks.
	_chunk("Lab")
	var cooler := Transform3D(turn, Vector3(7.58, f, -23.07))
	_placed(cooler, "steel", Vector3(0, 1.05, 0), Vector3(0.9, 2.1, 0.84), Color("2f363b"))
	_part("steel", Vector3(7.53, f + 0.7, -24.26), Vector3(0.94, 1.4, 1.48), Color("3a4146"))
	_solid(Vector3(7.53, f + 1.05, -23.81), Vector3(0.94, 2.1, 2.38))
	_chunk("LabTrim", false)
	_placed(cooler, "plain", Vector3(0, 1.3, 0.421), Vector3(0.74, 1.3, 0.006), Color("0a0c0d"))
	for i in range(13):
		_placed(cooler, "metal", Vector3(0, 0.72 + i * 0.097, 0.426), Vector3(0.72, 0.03, 0.01), Color("4a5257"), Vector3(24, 0, 0))
	_placed(cooler, "plain", Vector3(0, 0.36, 0.421), Vector3(0.74, 0.4, 0.006), Color("1d2225"))
	_screen(cooler, Vector3(-0.16, 0.42, 0.426), Vector2(0.26, 0.16), 2, 0.7)
	for i in range(3):
		_led(cooler * Vector3(0.1 + i * 0.07, 0.44, 0.425), Vector3(0.03, 0.02, 0.006), [Color("58c8ff"), Color("5ee07a"), Color("ffb347")][i], 2.8, [1.0, 1.0, 0.4][i], cooler.basis)
	var cool_plate := lettering("KÜHLUNG  B", cooler * Vector3(0, 2.0, 0.425), 11, Color("bfd2d6"))
	cool_plate.rotation.y = -PI / 2
	lab_parts.append(cool_plate)
	_part("plain", Vector3(7.057, f + 0.9, -24.26), Vector3(0.006, 0.7, 1.1), Color("242a2e"))
	for i in range(3):
		batch.cylinder(mats["plain"], Vector3(7.054, f + 1.05, -24.62 + i * 0.36), 0.08, 0.08, 0.016, Color("d9dcd6"), 12, Basis(Vector3.BACK, PI / 2))
	_chunk("Lab")
	for i in range(2):
		_pipe(Vector3(7.3 + i * 0.3, f + 1.4, -24.5), Vector3(7.3 + i * 0.3, CELLAR_TOP, -24.5), 0.07, Color("5c6a6e") if i == 0 else Color("7a4a3a"))
	# --- South of the row: the power cabinet. The board on its end is what one sees first
	# from the door.
	var power := Transform3D(turn, Vector3(7.58, f, -16.74))
	_placed(power, "steel", Vector3(0, 1.05, 0), Vector3(0.88, 2.1, 0.84), Color("353c41"))
	_solid(Vector3(7.58, f + 1.05, -16.74), Vector3(0.84, 2.1, 0.88))
	_chunk("LabTrim", false)
	_placed(power, "plain", Vector3(0, 1.1, 0.421), Vector3(0.74, 1.7, 0.006), Color("2a3035"))
	_placed(power, "metal", Vector3(0.3, 1.1, 0.43), Vector3(0.03, 0.2, 0.02), Color("a4a8a6"))
	for i in range(8):
		_placed(power, "plain", Vector3(-0.22 + (i % 4) * 0.12, 1.55 - int(i >= 4) * 0.16, 0.426), Vector3(0.08, 0.11, 0.008), Color("0f1113"))
		_led(power * Vector3(-0.22 + (i % 4) * 0.12, 1.59 - int(i >= 4) * 0.16, 0.432), Vector3(0.02, 0.014, 0.004), Color("5ee07a") if i != 5 else Color("ff3a2a"), 2.8, 1.0 if i != 5 else 0.4, power.basis)
	_hazard(power * Vector3(-0.36, 0.3, 0.426), power * Vector3(0.36, 0.3, 0.426), Vector3(0.006, 0.08, 0.09), 8)
	_part("plain", Vector3(7.58, f + 1.52, -16.29), Vector3(0.74, 0.62, 0.03), Color("0a0c0d"))
	_screen(Transform3D(Basis.IDENTITY, Vector3(7.58, f + 1.52, -16.272)), Vector3.ZERO, Vector2(0.68, 0.56), 5, 0.12)
	lab_parts.append(lettering("ARCHIV B\nLÖSCHUNG LÄUFT", Vector3(7.58, f + 1.98, -16.29), 12, Color("ff8c6e")))
	_part("plain", Vector3(7.58, f + 1.02, -16.24), Vector3(0.6, 0.03, 0.16), Color("1d2022"))
	_keyboard(Transform3D(Basis.IDENTITY, Vector3(7.56, f + 1.035, -16.23)), Vector3.ZERO, 0.0)
	# --- The cable ladder over the racks: hung from the ceiling, cables dropping from it
	# into every rack, and a trunk that climbs into the trays that cross the hall.
	for side in [7.38, 7.78]:
		var x: float = side
		_part("metal", Vector3(x, f + 2.44, -19.85), Vector3(0.03, 0.05, 6.5), Color("3a4045"))
	for i in range(14):
		_part("metal", Vector3(7.58, f + 2.43, -22.95 + i * 0.48), Vector3(0.4, 0.02, 0.03), Color("3a4045"))
	for i in range(4):
		for side in [7.38, 7.78]:
			var x: float = side
			_part("metal", Vector3(x, f + 2.73, -22.6 + i * 1.84), Vector3(0.016, 0.54, 0.016), Color("23272a"))
	for i in range(5):
		_part("plain", Vector3(7.44 + i * 0.07, f + 2.465, -19.85), Vector3(0.045, 0.035, 6.4), [Color("0c0d0e"), Color("14202c"), Color("0c0d0e"), Color("8a4a1c"), Color("0c0d0e")][i])
	for z in [-22.6, -17.4]:
		var at: float = z
		_hose(Vector3(7.5, f + 2.48, at + 0.25), Vector3(7.3, CELLAR_TOP - 0.3, at), 0.035, Color("0c0d0e"), -0.04, Vector3.ZERO, 4)
	# A sign over the aisle, hung from the ceiling.
	_part("plain", Vector3(6.45, CELLAR_TOP - 0.26, -16.95), Vector3(1.5, 0.26, 0.03), Color("0d1011"))
	for side in [-0.6, 0.6]:
		var x: float = side
		_part("metal", Vector3(6.45 + x, CELLAR_TOP - 0.065, -16.95), Vector3(0.02, 0.13, 0.02), Color("23272a"))
	lab_parts.append(lettering("SERVER  ·  ARCHIV B", Vector3(6.45, CELLAR_TOP - 0.26, -16.93), 20, Color("8fd0ff")))
	_chunk("Lab")

## Along the south wall of the hall: the cabinets for dangerous goods, the shower for
## whoever has been splashed, cold stores full of samples, the status board with the
## firm's name over it, protective suits on their hooks, a crate, gas bottles.
func _lab_stores(f: float) -> void:
	_chunk("Lab")
	# --- Three cabinets in the south-west corner: one for dangerous goods, two lockers.
	for i in range(3):
		var x := -7.2 + i * 0.96
		_part("steel", Vector3(x, f + 1.0, -14.27), Vector3(0.92, 2.0, 0.5), Color("a8902c") if i == 0 else Color("59626a"))
	_solid(Vector3(-6.24, f + 1.0, -14.27), Vector3(2.88, 2.0, 0.5))
	_chunk("LabTrim", false)
	for i in range(3):
		var x := -7.2 + i * 0.96
		_part("plain", Vector3(x, f + 1.0, -14.523), Vector3(0.012, 1.86, 0.006), Color("1d2022"))
		for side in [-1.0, 1.0]:
			_part("metal", Vector3(x + side * 0.06, f + 1.05, -14.53), Vector3(0.02, 0.16, 0.014), Color("9a9d9a"))
		if i == 0:
			_part("plain", Vector3(x, f + 1.5, -14.523), Vector3(0.5, 0.36, 0.006), Color("131415"))
			_hazard(Vector3(x - 0.4, f + 0.16, -14.523), Vector3(x + 0.4, f + 0.16, -14.523), Vector3(0.1, 0.1, 0.006), 8)
			lab_parts.append(_wall_sign("GEFAHR\nSTOFFE", Vector3(x, f + 1.5, -14.53), 13, Color("e2b93a"), PI))
		else:
			for k in range(4):
				_part("plain", Vector3(x, f + 1.72 - k * 0.05, -14.524), Vector3(0.5, 0.016, 0.006), Color("23282c"))
	# A locker door stands open: a coat inside.
	var locker := Transform3D(Basis(Vector3.UP, deg_to_rad(-112.0)), Vector3(-4.82, f, -14.52))
	_placed(locker, "steel", Vector3(-0.22, 1.0, 0), Vector3(0.44, 1.86, 0.02), Color("59626a"))
	_part("plain", Vector3(-5.04, f + 1.0, -14.526), Vector3(0.42, 1.84, 0.006), Color("0d0f10"))
	_part("plain", Vector3(-5.04, f + 1.25, -14.54), Vector3(0.34, 0.9, 0.02), Color("b9bbb3"))
	_part("plain", Vector3(-5.04, f + 1.3, -14.552), Vector3(0.012, 0.8, 0.004), Color("7d8082"))
	_part("plain", Vector3(-5.04, f + 1.74, -14.54), Vector3(0.36, 0.03, 0.03), Color("6f767a"))
	# --- The emergency shower: a yellow pipe up the wall, a head over the floor grate.
	_pipe(Vector3(-4.3, f, -14.1), Vector3(-4.3, f + 2.25, -14.1), 0.03, Color("c9a227"))
	_pipe(Vector3(-4.3, f + 2.25, -14.1), Vector3(-4.3, f + 2.25, -14.62), 0.03, Color("c9a227"))
	batch.cylinder(mats["metal"], Vector3(-4.3, f + 2.15, -14.62), 0.13, 0.05, 0.1, Color("c9a227"), 12)
	_pipe(Vector3(-4.12, f + 1.3, -14.4), Vector3(-4.12, f + 2.25, -14.4), 0.008, Color("8a8d8a"), 5)
	_part("plain", Vector3(-4.12, f + 1.24, -14.4), Vector3(0.14, 0.12, 0.014), Color("c9a227"), Vector3(0, 0, 45))
	batch.cylinder(mats["metal"], Vector3(-4.52, f + 1.0, -14.2), 0.11, 0.07, 0.07, Color("c9a227"), 10)
	_pipe(Vector3(-4.3, f + 0.95, -14.1), Vector3(-4.52, f + 0.98, -14.2), 0.02, Color("c9a227"), 6)
	_part("metal", Vector3(-4.3, f + 0.005, -14.62), Vector3(0.5, 0.008, 0.5), Color("1b1e20"))
	for i in range(6):
		_part("plain", Vector3(-4.5 + i * 0.08, f + 0.01, -14.62), Vector3(0.03, 0.004, 0.42), Color("050607"))
	_part("plain", Vector3(-4.3, f + 1.9, -14.016), Vector3(0.34, 0.34, 0.006), Color("1f7a45"))
	_part("plain", Vector3(-4.3, f + 1.93, -14.02), Vector3(0.05, 0.16, 0.006), Color("e8efe9"))
	_part("plain", Vector3(-4.3, f + 1.93, -14.021), Vector3(0.16, 0.05, 0.006), Color("e8efe9"))
	# --- Two cold stores with glass doors: the light in them still burns.
	for i in range(2):
		_cold_store(Vector3(-3.35 + i * 0.86, f, -14.35), PI, i)
	# --- The status board, and over it the name of the firm.
	_part("plain", Vector3(-0.75, f + 1.5, -14.04), Vector3(1.56, 0.94, 0.05), Color("0c0e0f"))
	_screen(Transform3D(Basis(Vector3.UP, PI), Vector3(-0.75, f + 1.5, -14.068)), Vector3.ZERO, Vector2(1.46, 0.84), 8, 0.37)
	_part("plain", Vector3(-0.75, f + 0.98, -14.05), Vector3(0.3, 0.05, 0.06), Color("15181a"))
	lab_parts.append(_wall_sign("HELIX CORPORATION  ·  BIOLABOR 02", Vector3(-0.75, f + 2.14, -14.03), 22, Color("1c555b"), PI))
	# --- Protective suits on their hooks, boots under them.
	_part("metal", Vector3(1.3, f + 1.86, -14.04), Vector3(1.3, 0.05, 0.04), Color("6f767a"))
	for i in range(3):
		var x := 0.85 + i * 0.45
		if i == 1:
			# One is gone: somebody left in it.
			_part("metal", Vector3(x, f + 1.8, -14.08), Vector3(0.02, 0.06, 0.08), Color("6f767a"))
			continue
		_part("metal", Vector3(x, f + 1.8, -14.08), Vector3(0.02, 0.06, 0.08), Color("6f767a"))
		var suit := _vary(Color("b3962c"), 0.03)
		_part("plain", Vector3(x, f + 1.4, -14.085), Vector3(0.38, 0.62, 0.1), suit)
		_part("plain", Vector3(x, f + 1.4, -14.137), Vector3(0.012, 0.6, 0.004), Color("2a2618"))
		_part("plain", Vector3(x, f + 1.52, -14.137), Vector3(0.38, 0.035, 0.004), Color("c9cdc6"))
		_part("plain", Vector3(x, f + 1.82, -14.1), Vector3(0.25, 0.25, 0.15), suit.darkened(0.08))
		_part("plain", Vector3(x, f + 1.83, -14.178), Vector3(0.18, 0.12, 0.006), Color("0e1113"))
		for side in [-1.0, 1.0]:
			var lean: float = side * 5.0
			_part("plain", Vector3(x + side * 0.255, f + 1.38, -14.085), Vector3(0.11, 0.64, 0.09), suit.darkened(0.05), Vector3(0, 0, lean))
			_part("plain", Vector3(x + side * 0.28, f + 1.04, -14.085), Vector3(0.1, 0.1, 0.08), Color("23211c"))
			_part("plain", Vector3(x + side * 0.1, f + 0.76, -14.085), Vector3(0.165, 0.7, 0.09), suit, Vector3(0, 0, lean * 0.4))
			_part("plain", Vector3(x + side * 0.1, f + 0.48, -14.132), Vector3(0.165, 0.035, 0.004), Color("c9cdc6"))
			_part("plain", Vector3(x + side * 0.1, f + 0.16, -14.14), Vector3(0.13, 0.32, 0.26), Color("16181a"))
	_chunk("Lab")
	# --- A transport crate, the extinguisher by the door, gas bottles and a drum.
	_prop("metal", Vector3(2.75, f + 0.4, -14.5), Vector3(1.1, 0.8, 0.8), Color("48524a"))
	_part("plain", Vector3(2.75, f + 0.5, -14.903), Vector3(0.5, 0.2, 0.006), Color("c9a227"))
	_part("plain", Vector3(2.75, f + 0.82, -14.5), Vector3(1.14, 0.04, 0.84), Color("3a433c"))
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at: Vector2 = corner
		_part("metal", Vector3(2.75 + at.x * 0.53, f + 0.4, -14.5 + at.y * 0.38), Vector3(0.06, 0.82, 0.06), Color("23272a"))
	batch.cylinder(mats["plain"], Vector3(3.3, f + 0.9, -14.12), 0.075, 0.075, 0.46, Color("a8281c"), 9)
	batch.cylinder(mats["metal"], Vector3(3.3, f + 1.36, -14.12), 0.03, 0.03, 0.08, Color("1b1e20"), 6)
	_part("plain", Vector3(3.3, f + 1.72, -14.016), Vector3(0.22, 0.22, 0.006), Color("a8281c"))
	for i in range(3):
		var x := 7.0 + i * 0.36
		batch.cylinder(mats["metal"], Vector3(x, f, -14.3), 0.13, 0.13, 1.35, _vary(Color("4d6a8a"), 0.04) if i != 2 else Color("8a5a2a"), 9)
		batch.cylinder(mats["metal"], Vector3(x, f + 1.35, -14.3), 0.13, 0.05, 0.1, _vary(Color("4d6a8a"), 0.04) if i != 2 else Color("8a5a2a"), 9)
		batch.cylinder(mats["metal"], Vector3(x, f + 1.45, -14.3), 0.05, 0.03, 0.12, Color("8a8d8a"), 6)
	_part("metal", Vector3(7.36, f + 0.95, -14.14), Vector3(1.1, 0.03, 0.02), Color("8a8d8a"))
	_part("metal", Vector3(7.36, f + 0.5, -14.14), Vector3(1.1, 0.03, 0.02), Color("8a8d8a"))
	_solid(Vector3(7.36, f + 0.7, -14.3), Vector3(1.1, 1.4, 0.36))
	_barrel(Vector3(6.3, f, -14.42), Color("8a7a2a"))

## A cold store for samples: a tall cabinet with a glass door towards local +z. The lamp
## inside is on, racks of tubes and jars stand on its shelves. `number` tells two apart.
func _cold_store(pos: Vector3, yaw: float, number: int) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	_chunk("Lab")
	_placed(frame, "steel", Vector3(0, 0.99, -0.3), Vector3(0.8, 1.98, 0.04), Color("d0d4cf"))
	for side in [-1.0, 1.0]:
		_placed(frame, "steel", Vector3(side * 0.38, 0.99, 0), Vector3(0.04, 1.98, 0.64), Color("d0d4cf"))
	_placed(frame, "steel", Vector3(0, 1.94, 0), Vector3(0.8, 0.08, 0.64), Color("d0d4cf"))
	_placed(frame, "steel", Vector3(0, 0.15, 0), Vector3(0.8, 0.3, 0.64), Color("b4b9b4"))
	_solid(pos + Vector3(0, 0.99, 0), Vector3(0.8, 1.98, 0.64), true, yaw)
	_chunk("LabTrim", false)
	_placed(frame, "plain", Vector3(0, 1.1, -0.275), Vector3(0.72, 1.6, 0.006), Color("dfe8ea"))
	_glow_box(frame * Vector3(0, 1.86, -0.05), Vector3(0.6, 0.02, 0.3), Color("d6f0ff"), 4.2, frame.basis)
	for shelf in range(4):
		var y := 0.34 + shelf * 0.38
		_placed(frame, "metal", Vector3(0, y, -0.02), Vector3(0.72, 0.012, 0.5), Color("aab0ad"))
		for item in range(3):
			var x := -0.24 + item * 0.24 + random.randf_range(-0.03, 0.03)
			var pick := random.randi() % 4
			if pick == 0:
				_tube_rack(frame, Vector3(x, y + 0.006, -0.12), 4, 90.0)
			elif pick == 1:
				_flask(frame, Vector3(x, y + 0.006, 0.0), 0.05, 0.2, 5)
			elif pick == 2:
				_placed(frame, "plain", Vector3(x, y + 0.07, -0.02), Vector3(0.18, 0.13, 0.24), _vary(Color("d9dcd3"), 0.05))
			else:
				for k in range(2):
					_flask(frame, Vector3(x - 0.04 + k * 0.08, y + 0.006, -0.06 + k * 0.1), 0.03, 0.14, [1, 4, 2, 5][random.randi() % 4])
	_placed(frame, "plain", Vector3(0, 0.2, 0.322), Vector3(0.6, 0.12, 0.006), Color("15181a"))
	_led(frame * Vector3(-0.22, 0.2, 0.326), Vector3(0.04, 0.03, 0.004), Color("58c8ff"), 2.8, 1.0, frame.basis)
	_screen(frame, Vector3(0.1, 0.2, 0.327), Vector2(0.24, 0.07), 2, 0.2 + number * 0.4)
	_placed(frame, "metal", Vector3(0.31, 1.15, 0.345), Vector3(0.03, 0.5, 0.03), Color("9aa0a3"))
	for bar in [[Vector3(0, 1.88, 0.32), Vector3(0.72, 0.05, 0.03)], [Vector3(0, 0.33, 0.32), Vector3(0.72, 0.05, 0.03)], [Vector3(-0.345, 1.1, 0.32), Vector3(0.03, 1.52, 0.03)], [Vector3(0.345, 1.1, 0.32), Vector3(0.03, 1.52, 0.03)]]:
		_placed(frame, "metal", bar[0], bar[1], Color("c2c7c2"))
	_chunk("LabGlass", false)
	batch.box(mats["glass"], frame * Vector3(0, 1.1, 0.318), Vector3(0.68, 1.52, 0.012), Color.WHITE, frame.basis)
	_chunk("Lab")

## Lettering painted on a wall or a plate: it takes the light of the room like paint,
## instead of shining. `yaw` turns it (0: it is read from +z).
func _wall_sign(text: String, pos: Vector3, size: int, color: Color, yaw: float = 0.0) -> Label3D:
	var label := lettering(text, pos, size, color)
	label.rotation.y = yaw
	label.shaded = true
	label.outline_size = 0
	return label

## A line of paint on the floor of the laboratory, from point to point (each leg along x
## or along z), and at its end what it leads to.
func _floor_line(points: Array, color: Color, text: String) -> void:
	for i in range(points.size() - 1):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var span := (b - a).abs()
		_part("plain", (a + b) * 0.5 + Vector3(0, 0.002, 0), Vector3(span.x + 0.06, 0.004, span.z + 0.06), color)
	var end: Vector3 = points[points.size() - 1]
	var label := lettering(text, end + Vector3(0, 0.006, -0.34), 20, color.lightened(0.25))
	label.rotation.x = -PI / 2
	label.shaded = true
	label.outline_size = 0
	lab_parts.append(label)

## What makes the hall a room: the cladding of its walls, a dark ceiling, and the paint
## on its floor that leads to its three parts.
func _lab_shell(f: float) -> void:
	_chunk("LabTrim", false)
	_clad(Vector3(-8.0, f, -14.0), Vector3(3.5, f, -14.0), Vector3(0, 0, -1))
	_clad(Vector3(5.5, f, -14.0), Vector3(8.0, f, -14.0), Vector3(0, 0, -1))
	_clad(Vector3(-8.0, f, -25.0), Vector3(-1.3, f, -25.0), Vector3(0, 0, 1))
	_clad(Vector3(1.3, f, -25.0), Vector3(8.0, f, -25.0), Vector3(0, 0, 1))
	_clad(Vector3(8.0, f, -17.1), Vector3(8.0, f, -16.12), Vector3(-1, 0, 0))
	_clad(Vector3(-8.0, f, -25.0), Vector3(-8.0, f, -22.3), Vector3(1, 0, 0))
	_clad(Vector3(-8.0, f, -16.5), Vector3(-8.0, f, -14.0), Vector3(1, 0, 0))
	_clad(Vector3(-8.0, f, -18.75), Vector3(-8.0, f, -18.4), Vector3(1, 0, 0), false)
	_lab_board(Vector3(-8.0, f, -22.3), Vector3(-8.0, f, -18.75), Vector3(1, 0, 0), 0.0, 0.5, 0.014, "steel", Color("3b4145"))
	# Above the cladding the walls are painted dark, like the ceiling: a plain coat over
	# the concrete, with a grid of rails under it that carries nothing any more.
	for run in [[Vector3(-8.0, f, -14.0), Vector3(3.5, f, -14.0), Vector3(0, 0, -1)], [Vector3(5.5, f, -14.0), Vector3(8.0, f, -14.0), Vector3(0, 0, -1)], [Vector3(-8.0, f, -25.0), Vector3(-1.24, f, -25.0), Vector3(0, 0, 1)], [Vector3(1.24, f, -25.0), Vector3(8.0, f, -25.0), Vector3(0, 0, 1)], [Vector3(8.0, f, -25.0), Vector3(8.0, f, -14.0), Vector3(-1, 0, 0)], [Vector3(-8.0, f, -25.0), Vector3(-8.0, f, -22.3), Vector3(1, 0, 0)], [Vector3(-8.0, f, -18.75), Vector3(-8.0, f, -14.0), Vector3(1, 0, 0)]]:
		_lab_board(run[0], run[1], run[2], 2.36, 0.64, 0.006, "plain", Color("1c2022"))
	_lab_board(Vector3(-8.0, f, -22.3), Vector3(-8.0, f, -18.75), Vector3(1, 0, 0), 2.7, 0.3, 0.006, "plain", Color("1c2022"))
	_part("plain", Vector3(0, CELLAR_TOP - 0.012, -19.5), Vector3(15.98, 0.024, 10.98), Color("14171a"))
	for i in range(1, 10):
		_part("metal", Vector3(-8.0 + i * 1.6, CELLAR_TOP - 0.03, -19.5), Vector3(0.03, 0.014, 10.98), Color("2c3135"))
	for i in range(1, 7):
		_part("metal", Vector3(0, CELLAR_TOP - 0.03, -25.0 + i * 11.0 / 7.0), Vector3(15.98, 0.014, 0.03), Color("2c3135"))
	_lab_drain(Vector3(4.5,f,-14.62),0.0)
	_lab_drain(Vector3(-6.48,f,-20.3),PI/2)
	_lab_vent(Vector3(-3.1,f+1.85,-14.0),PI)
	_lab_vent(Vector3(1.7,f+1.85,-14.0),PI)
	# Three lines lead from the door: blue to the servers, green to the tanks and the
	# tunnel behind them, teal to the isolation room.
	_floor_line([Vector3(4.9, f, -14.1), Vector3(4.9, f, -15.3), Vector3(6.5, f, -15.3), Vector3(6.5, f, -16.2)], Color("2f6fb0"), "SERVER")
	_floor_line([Vector3(4.5, f, -14.1), Vector3(4.5, f, -15.6), Vector3(0.35, f, -15.6), Vector3(0.35, f, -22.4)], Color("3f9a58"), "PROBEN  ·  T3")
	_floor_line([Vector3(4.1, f, -14.1), Vector3(4.1, f, -15.45), Vector3(-6.6, f, -15.45), Vector3(-6.6, f, -16.3)], Color("2c8a8f"), "ISOLATION")
	_hazard(Vector3(-1.1, f + 0.003, -24.86), Vector3(1.1, f + 0.003, -24.86), Vector3(0.22, 0.006, 0.16), 10)
	_hazard(Vector3(-7.9, f + 0.003, -18.35), Vector3(-7.9, f + 0.003, -16.55), Vector3(0.16, 0.006, 0.18), 10)
	_chunk("Lab")

## Inside the containment room: a cell for one, watched from the hall. A cot with straps,
## a desk whose terminal has been wired into the wall behind an opened panel, a shelf, a
## washstand, and what somebody leaves who has been locked in for days.
func _lab_cell(f: float) -> void:
	var dark := Color("23272a")
	var white := Color("b3b9b5")
	_chunk("LabTrim", false)
	_clad(Vector3(-13.3, f, -22.5), Vector3(-13.3, f, -16.5), Vector3(1, 0, 0), true, white)
	_clad(Vector3(-13.3, f, -22.5), Vector3(-8.3, f, -22.5), Vector3(0, 0, 1), false, white)
	_clad(Vector3(-13.3, f, -16.5), Vector3(-8.3, f, -16.5), Vector3(0, 0, -1), false, white)
	_lab_board(Vector3(-8.3, f, -22.3), Vector3(-8.3, f, -18.75), Vector3(-1, 0, 0), 0.0, 0.5, 0.014, "steel", Color("3b4145"))
	_part("plain", Vector3(-10.8, CELLAR_TOP - 0.012, -19.5), Vector3(4.98, 0.024, 5.98), Color("171a1d"))
	_part("metal", Vector3(-10.8, f + 0.004, -19.4), Vector3(0.3, 0.008, 0.3), Color("1b1e20"))
	for i in range(4):
		_part("plain", Vector3(-10.9 + i * 0.07, f + 0.009, -19.4), Vector3(0.025, 0.004, 0.24), Color("050607"))
	_part("metal", Vector3(-12.2, CELLAR_TOP - 0.03, -17.6), Vector3(0.5, 0.02, 0.5), Color("2c3135"))
	for i in range(5):
		_part("plain", Vector3(-12.2, CELLAR_TOP - 0.042, -17.8 + i * 0.1), Vector3(0.44, 0.006, 0.03), Color("08090a"))
	# --- The cot, with the straps it came with.
	_chunk("Lab")
	var cot := Transform3D(Basis.IDENTITY, Vector3(-11.9, f, -21.97))
	_placed(cot, "metal", Vector3(0, 0.2, 0), Vector3(2.0, 0.06, 0.9), Color("6f7578"))
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at: Vector2 = corner
		_placed(cot, "metal", Vector3(at.x * 0.96, 0.22, at.y * 0.42), Vector3(0.05, 0.44, 0.05), Color("6f7578"))
	_placed(cot, "cloth", Vector3(0, 0.3, 0), Vector3(1.92, 0.14, 0.84), Color("a9aba3"))
	_placed(cot, "cloth", Vector3(0.3, 0.385, 0), Vector3(1.25, 0.04, 0.86), Color("3f6a6c"), Vector3(0, 2, 0))
	batch.ellipsoid(mats["cloth"],cot*Vector3(-0.72,0.41,0),Vector3(0.235,0.097,0.34),Color("c3c5bd"),Basis(Vector3.UP,-0.15),14,7)
	for i in 5:
		var fold := cot*Vector3(-0.22+i*0.24,0.403,0.03)
		batch.ellipsoid(mats["cloth"],fold,Vector3(0.065,0.022+0.013*(i%2),0.38),Color("3f6869"),Basis(Vector3.UP,sin(i*3.8)*0.22),10,5)
	for side in [-1,1]:
		var post := cot*Vector3(side*0.96,0.39,0)
		for z in [-0.42,0.42]:
			_pipe(post+Vector3(0,0,z),post+Vector3(0,0.26,z),0.021,white)
		_pipe(post+Vector3(0,0.26,-0.42),post+Vector3(0,0.26,0.42),0.022,white)
		_pipe(post+Vector3(0,0.12,-0.42),post+Vector3(0,0.12,0.42),0.013,dark)
	# Patient service rail above the bed, with call button and coiled lead.
	_part("steel",Vector3(-12.0,f+1.6,-22.43),Vector3(1.86,0.24,0.09),dark)
	_part("enamel",Vector3(-12.0,f+1.6,-22.375),Vector3(1.79,0.19,0.024),white)
	for i in 4:
		var outlet := Vector3(-12.68+i*0.12,f+1.6,-22.35)
		_part("steel",outlet,Vector3(0.09,0.11,0.04),dark)
		_glow_box(outlet+Vector3.BACK*0.021,Vector3(0.035,0.035,0.01),Color("f1ac51") if i==0 else Color("69c1b2"),1.15)
	_hose(Vector3(-12.68,f+1.6,-22.32),Vector3(-12.87,f+0.64,-21.94),0.009,dark,0.28,Vector3(-0.24,0,0.05),12)
	_lab_vent(Vector3(-9.8,f+1.93,-22.5),0)
	for x in [-0.25, 0.62]:
		var at: float = x
		_placed(cot, "plain", Vector3(at, 0.3, 0.44), Vector3(0.07, 0.3, 0.012), Color("1b1d1e"), Vector3(0, 0, 8))
		_placed(cot, "metal", Vector3(at + 0.02, 0.14, 0.45), Vector3(0.08, 0.05, 0.016), Color("9aa0a3"))
	_solid(Vector3(-11.9, f + 0.22, -21.97), Vector3(2.02, 0.44, 0.92))
	# --- The desk. She has taken a panel off the wall and wired the terminal into what
	# lies behind it: that is how she got onto the squad's radio.
	_table(Vector3(-12.87, f, -18.7), Vector3(0.7, 0.76, 1.5), Color("8d9391"))
	var desk := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-12.9, f + 0.76, -18.7))
	_monitor(desk, Vector3(0, 0, -0.14), 0, 0.0, Vector2(0.5, 0.31))
	_keyboard(desk, Vector3(0.05, 0, 0.16), -6.0)
	_papers(desk, Vector3(-0.5, 0, 0.12), 4, 0.1)
	_mug(desk, Vector3(0.46, 0, 0.2))
	_chunk("LabTrim", false)
	_part("plain", Vector3(-13.285, f + 1.5, -17.75), Vector3(0.006, 0.5, 0.62), Color("030404"))
	for edge in [[Vector3(-13.28, f + 1.76, -17.75), Vector3(0.012, 0.03, 0.66)], [Vector3(-13.28, f + 1.24, -17.75), Vector3(0.012, 0.03, 0.66)], [Vector3(-13.28, f + 1.5, -17.43), Vector3(0.012, 0.52, 0.03)], [Vector3(-13.28, f + 1.5, -18.07), Vector3(0.012, 0.52, 0.03)]]:
		_part("metal", edge[0], edge[1], Color("4a5156"))
	for i in range(5):
		_part("plain", Vector3(-13.278, f + 1.34 + i * 0.08, -17.75 + (i % 2) * 0.1 - 0.05), Vector3(0.008, 0.05, 0.3), Color("1d2a22") if i % 2 == 0 else Color("2a2018"))
		_led(Vector3(-13.274, f + 1.34 + i * 0.08, -17.56), Vector3(0.006, 0.014, 0.014), Color("5ee07a") if i != 3 else Color("ffb347"), 2.6, [0.8, 1.0, 0.7, 0.4, 0.9][i])
	for i in range(4):
		_hose(Vector3(-13.27, f + 1.3 + i * 0.07, -17.9 + i * 0.07), Vector3(-13.0, f + 0.95 + i * 0.03, -18.52 - i * 0.05), 0.007, [Color("b8452f"), Color("c9a227"), Color("2f6fb0"), Color("0c0d0e")][i], 0.16, Vector3(0.1, 0, 0), 6)
	var cover := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-14.0), PI / 2, 0)), Vector3(-12.38, f + 0.262, -17.0))
	_placed(cover, "epoxy", Vector3.ZERO, Vector3(0.62, 0.52, 0.012), white)
	_chunk("Lab")
	# (A locker for what the cell needs fills the corner: nobody gets stuck behind the desk.)
	_part("steel", Vector3(-12.87, f + 0.45, -17.02), Vector3(0.84, 0.9, 0.92), Color("59626a"))
	_solid(Vector3(-12.87, f + 0.45, -17.02), Vector3(0.84, 0.9, 0.92))
	_part("plain", Vector3(-12.447, f + 0.45, -17.02), Vector3(0.006, 0.8, 0.012), Color("1d2022"))
	for side in [-1.0, 1.0]:
		_part("metal", Vector3(-12.44, f + 0.5, -17.02 + side * 0.07), Vector3(0.014, 0.16, 0.02), Color("9a9d9a"))
	_part("plain", Vector3(-12.87, f + 0.93, -17.0), Vector3(0.5, 0.06, 0.36), Color("c3c5bd"))
	_part("cloth", Vector3(-12.9, f + 0.99, -17.2), Vector3(0.4, 0.07, 0.3), Color("3f6a6c"), Vector3(0, 12, 0))
	_lab_chair(Vector3(-12.05, f, -18.75), -PI / 2 + 0.3)
	_solid(Vector3(-12.05, f + 0.5, -18.75), Vector3(0.46, 1.0, 0.46))
	_shelf(Vector3(-11.3, f, -16.69), PI, 1.5, 0.36, 1.8, 4, Color("6d7472"), 0.55)
	# --- The washstand, with a steel mirror over it.
	_solid(Vector3(-12.98,f+0.42,-20.55),Vector3(0.6,0.84,0.5))
	_part("enamel",Vector3(-12.98,f+0.76,-20.55),Vector3(0.6,0.16,0.5),white)
	_part("metal",Vector3(-13.282,f+1.5,-20.55),Vector3(0.011,0.55,0.45),dark)
	_pipe(Vector3(-12.97,f+0.41,-20.55),Vector3(-12.97,f+0.71,-20.55),0.042,white)
	_pipe(Vector3(-13.3,f+0.41,-20.55),Vector3(-12.97,f+0.41,-20.55),0.042,white)
	for z in [-20.72,-20.38]:
		_pipe(Vector3(-13.29,f+0.38,z),Vector3(-12.78,f+0.69,z),0.017,dark)
	_pipe(Vector3(-13.26,f+0.795,-20.27),Vector3(-12.82,f+0.795,-20.27),0.012,white)
	_part("plain", Vector3(-12.98, f + 0.845, -20.55), Vector3(0.44, 0.012, 0.34), Color("2a2d2e"))
	_pipe(Vector3(-13.2, f + 0.84, -20.55), Vector3(-13.2, f + 1.02, -20.55), 0.014, Color("b6bab8"), 6)
	_pipe(Vector3(-13.2, f + 1.02, -20.55), Vector3(-13.05, f + 1.0, -20.55), 0.012, Color("b6bab8"), 6)
	_part("steel", Vector3(-13.28, f + 1.5, -20.55), Vector3(0.012, 0.5, 0.4), Color("c9d0cd"))
	_part("cloth", Vector3(-13.05, f + 0.6, -20.28), Vector3(0.3, 0.42, 0.03), Color("8fa6a3"))
	# --- The camera in the corner still runs.
	_part("metal", Vector3(-9.2, f + 2.75, -22.42), Vector3(0.14, 0.1, 0.16), dark)
	_led(Vector3(-9.2, f + 2.72, -22.335), Vector3(0.02, 0.02, 0.006), Color("ff3a2a"), 3.0, 0.4)
	# --- Days in here: marks scratched into the wall over the cot, empty bottles and tins.
	_chunk("LabTrim", false)
	for i in range(13):
		var group := int(i / 5.0)
		if i % 5 == 4:
			_part("plain", Vector3(-11.36 + group * 0.32, f + 1.2, -22.486), Vector3(0.22, 0.007, 0.002), Color("e2e5df"), Vector3(0, 0, 24))
		else:
			_part("plain", Vector3(-11.45 + group * 0.32 + (i % 5) * 0.05, f + 1.2 + random.randf_range(-0.01, 0.01), -22.486), Vector3(0.007, random.randf_range(0.1, 0.13), 0.002), Color("e2e5df"), Vector3(0, 0, random.randf_range(-6, 6)))
	for i in range(5):
		var at := Vector3(-10.7 + random.randf_range(0, 0.6), f, -21.3 + random.randf_range(0, 0.4))
		if i < 3:
			batch.cylinder(mats["plain"], at + Vector3(0, 0.036 if i == 1 else 0.0, 0), 0.035, 0.035, 0.2, Color("7f9fb3"), 7, Basis(Vector3.UP, random.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2 if i == 1 else 0.0))
		else:
			batch.cylinder(mats["metal"], at, 0.04, 0.04, 0.09, Color("7a7d74"), 8)
	# --- The intercom: a box on either side of the wall between window and door.
	for side in [-1.0, 1.0]:
		var x: float = -8.15 + side * 0.165
		_part("metal", Vector3(x, f + 1.4, -18.55), Vector3(0.04, 0.26, 0.2), dark)
		for i in range(4):
			_part("plain", Vector3(x + side * 0.021, f + 1.46 - i * 0.025, -18.55), Vector3(0.004, 0.012, 0.14), Color("060708"))
		_led(Vector3(x + side * 0.021, f + 1.32, -18.5), Vector3(0.006, 0.022, 0.022), Color("5ee07a"), 3.0, 0.4)
		_part("plain", Vector3(x + side * 0.021, f + 1.32, -18.59), Vector3(0.006, 0.03, 0.05), Color("b9beb8"))
	_chunk("Lab")
	_part("metal", Vector3(-10.8, CELLAR_TOP - 0.03, -19.6), Vector3(1.28, 0.06, 0.42), Color("2a2d2e"))
	_glow_box(Vector3(-10.8, CELLAR_TOP - 0.068, -19.6), Vector3(1.16, 0.016, 0.3), Color("d4eef2"), 3.2)
	for i in 5:
		_part("steel",Vector3(-11.3+i*0.25,CELLAR_TOP-0.09,-19.6),Vector3(0.022,0.036,0.42),dark)
	var lamp := _lab_lamp(_light(Vector3(-10.8, f + 2.5, -19.6), Color("c2dfe6"), 2.05, 7.1, true, 0.02, 0.3))
	lamp.shadow_caster_mask = 0xFFFFF & ~LabSpecimen.NO_LAMP_SHADOW
	lab_shadow_lamps.append(lamp)

## The laboratory: the main hall with benches, server racks and specimen tanks, and on its
## west side the containment room behind a front of bulletproof glass.
## The stair landing and the server aisle both open into C. Keep the two
## approaches independent of the service tunnel and the isolation gate.
func _east_lab(f: float) -> void:
	var steel := Color("36444a")
	var amber := Color("e4a449")
	var ice := Color("65cbe0")
	_chunk("Cellar")
	var extension := _span(9, -26.4, 20.4, -8.2)
	_block("lab_floor", _span(8.4,-26.4,20.4,-8.2), f - 0.4, f, Color("adc6d0"), false)
	_solid(Vector3(extension.get_center().x,f-0.2,extension.get_center().y),Vector3(extension.size.x,0.4,extension.size.y),false)
	_block("concrete", extension, CELLAR_TOP, CELLAR_TOP + 0.3, steel)
	for wall in [_span(8,-26.4,20.4,-26), _span(20,-26,20.4,-8.2), _span(8,-8.6,20,-8.2),
			_span(8,-26,8.4,-25), _span(8,-13.6,8.4,-12.1), _span(5.85,-12.5,8,-12.1),
			_span(5.85,-10,8.4,-9.6), _span(8,-9.6,8.4,-8.6)]:
		_cellar_wall(wall)
	# Walls with openings have separate walkable rectangles. Interior
	# dividers also register as obstacles for the pathfinder.
	_chunk("LabEast")
	for entry in [Vector3(5.65,f,-11.05), Vector3(8.2,f,-15.08)]:
		_block("steel", Rect2(entry.x-0.2,entry.z-1.04,0.4,2.08), f+2.35,CELLAR_TOP,steel)
		for side in [-1,1]:
			_part("metal",entry+Vector3(0,1.18,side*0.99),Vector3(0.45,2.36,0.065),steel)
			_glow_box(entry+Vector3(-0.233,1.8,side*0.99),Vector3(0.018,0.78,0.03),ice,2.0)
		var sign := lettering("C   /   KRYOLABOR",entry+Vector3(-0.214,2.62,0),17,ice)
		sign.rotation.y = -PI/2
		lab_parts.append(sign)
		_hazard(entry+Vector3(0,0.006,-0.94),entry+Vector3(0,0.006,0.94),Vector3(0.17,0.009,0.156),12)
	for run in [[Vector3(8.4,f,-26),Vector3(20,f,-26),Vector3.BACK],
			[Vector3(20,f,-26),Vector3(20,f,-8.6),Vector3.LEFT],
			[Vector3(8.4,f,-8.6),Vector3(20,f,-8.6),Vector3.FORWARD],
			[Vector3(8.4,f,-26),Vector3(8.4,f,-16.13),Vector3.RIGHT]]:
		_clad(run[0],run[1],run[2],false,Color("748389"))
	_part("plain",Vector3(14.2,CELLAR_TOP-0.012,-17.3),Vector3(11.6,0.024,17.4),Color("151d22"))
	for x in [9.25,9.52,18.55,18.85]:
		_pipe(Vector3(x,f+2.68,-25.94),Vector3(x,f+2.68,-8.65),0.08,steel if x < 18.8 else amber)
	for z in [-10.8,-13.8,-16.8,-19.8,-22.8,-25.3]:
		_part("metal",Vector3(14.2,f+2.83,z),Vector3(11.58,0.14,0.085),steel)
	_lab_vent(Vector3(14.1,f+1.86,-21.29),0.0)
	_lab_vent(Vector3(20,f+1.88,-18.1),-PI/2)
	_lab_vent(Vector3(8.4,f+1.88,-20.3),PI/2)
	_lab_drain(Vector3(14,f,-14.25),0)
	_lab_drain(Vector3(16.93,f,-17.1),PI/2)
	_lab_drain(Vector3(18.64,f,-23.28),PI/2)
	# Compressed gas against the back wall. Keep the two archive approaches free.
	for i in 2:
		var bottle := Vector3(16.16+i*0.79,f,-25.58)
		if _cellar_prop("gas_cylinder",Transform3D(Basis(Vector3.UP,0.12-i*0.34),bottle)):
			_solid(bottle+Vector3.UP*0.72,Vector3(0.75,1.44,0.6))
	# Glass specimen island. A low steel plinth and full-height collision
	# make the sight line through the glass distinct from a firing lane.
	var middle := Vector3(14,f,-17)
	_solid(middle+Vector3.UP*1.48,Vector3(4.5,2.96,4.2))
	_part("steel",middle+Vector3.UP*0.24,Vector3(4.5,0.48,4.2),steel)
	_part("steel",middle+Vector3.UP*2.7,Vector3(4.5,0.59,4.2),steel)
	for side in [-1,1]:
		batch.box(mats["glass"],middle+Vector3(0,1.44,side*2.08),Vector3(4.45,1.93,0.024))
		batch.box(mats["glass"],middle+Vector3(side*2.23,1.44,0),Vector3(0.024,1.93,4.16))
		_part("steel",middle+Vector3(0,1.44,side*2.08),Vector3(0.06,1.94,0.065),steel)
		_part("steel",middle+Vector3(side*2.23,1.44,0),Vector3(0.065,1.94,0.06),steel)
		for other in [-1,1]:
			_part("steel",middle+Vector3(side*2.21,1.48,other*2.05),Vector3(0.1,2.96,0.1),steel)
		_glow_box(middle+Vector3(0,0.41,side*2.11),Vector3(4.38,0.035,0.015),ice,2.4)
		_glow_box(middle+Vector3(side*2.26,0.41,0),Vector3(0.015,0.035,4.08),ice,2.4)
		var label := lettering("C 03   /   QUARANTÄNE",middle+Vector3(side*2.265,2.61,0),23,ice)
		label.rotation.y = side*PI/2
		lab_parts.append(label)
	_tank(Vector3(13.13,f,-17.25),"C-11","striker","reaching",-38,0.95,true,0.12)
	_tank(Vector3(14.88,f,-17.25),"C-12","leech","curled",18,0.4,false,0.05)
	_chunk("LabEast")
	# Archive behind a partition, accessible from both ends.
	_solid(Vector3(14.1,f+1.5,-21.4),Vector3(5.8,3,0.22))
	_part("steel",Vector3(14.1,f+1.5,-21.4),Vector3(5.8,3,0.22),steel)
	_clad(Vector3(11.2,f,-21.29),Vector3(17,f,-21.29),Vector3.BACK,false)
	_clad(Vector3(11.2,f,-21.51),Vector3(17,f,-21.51),Vector3.FORWARD,false)
	lab_parts.append(lettering("←   C 04    ARCHIV   →",Vector3(14.1,f+2.56,-21.275),25,amber))
	for i in 4:
		_server_rack(Vector3(12.4+i*0.92,f,-25.5),0.0,"storage","C-%02d" % (i+1))
	_solid(Vector3(13.78,f+1.05,-25.5),Vector3(3.64,2.1,0.86))
	# Overhead cable return and amber service boundary along the racks.
	_part("steel",Vector3(13.78,f+2.36,-25.5),Vector3(4.1,0.22,0.83),steel)
	for x in [11.84,15.72]:
		_part("metal",Vector3(x,f+2.7,-25.5),Vector3(0.07,0.6,0.62),steel)
	_glow_box(Vector3(13.78,f+2.28,-25.07),Vector3(4.04,0.025,0.02),amber,2.2)
	lab_parts.append(lettering("C 04    /    KALTARCHIV",Vector3(13.78,f+2.39,-25.07),19,amber))
	_hazard(Vector3(11.8,f+0.006,-24.86),Vector3(15.76,f+0.006,-24.86),Vector3(0.165,0.009,0.12),24)
	# Insulated drawers opposite the recorder, clear of the serum pickup.
	_solid(Vector3(19.64,f+1.12,-23.36),Vector3(0.68,2.24,3.54))
	_part("steel",Vector3(19.64,f+1.12,-23.36),Vector3(0.68,2.24,3.54),steel)
	for col in 4:
		var z := -24.68 + col*0.88
		for row in 3:
			var door := Vector3(19.29,f+0.42+row*0.68,z)
			_part("enamel",door,Vector3(0.055,0.64,0.84),Color("81949a"))
			_part("steel",door+Vector3(-0.06,0.19,0),Vector3(0.09,0.055,0.38),steel)
			_glow_box(door+Vector3(-0.033,-0.23,0.29),Vector3(0.012,0.04,0.095),amber if row==1 and col==1 else ice,2.0)
	var storage := lettering("SERUM    /    −80 °C",Vector3(19.28,f+2.14,-23.36),18,ice)
	storage.rotation.y = -PI/2
	lab_parts.append(storage)
	for y in [0.26,0.47]:
		_pipe(Vector3(17.2+y,f+y,-25.83),Vector3(19.65,f+y,-25.83),0.065,steel)
		_pipe(Vector3(17.2+y,f+y,-25.83),Vector3(17.2+y,f+2.94,-25.83),0.065,steel)
	_lab_bench(Vector3(14.2,f,-10.65),3.7,PI,1)
	_lab_bench(Vector3(19.32,f,-15),3.5,-PI/2,0)
	_lab_chair(Vector3(13.6,f,-11.55),2.7,true)
	_papers(Transform3D(Basis.IDENTITY, Vector3(12.4,f,-12.2)), Vector3.ZERO, 6, 0.7)
	for point in [Vector3(10.2,CELLAR_TOP,-15),Vector3(17.6,CELLAR_TOP,-12.5),Vector3(18,CELLAR_TOP,-19),Vector3(10,CELLAR_TOP,-21.8),Vector3(14,CELLAR_TOP,-24)]:
		_panel_lamp(point,2.1 if point.z < -22.0 else 1.65,6.6,0.04,true,63.0)
	_panel_lamp(Vector3(7.1,CELLAR_TOP,-11.05),1.2,4.0,0.0)
	_floor_line([Vector3(5.9,f,-11),Vector3(10.9,f,-11),Vector3(10.9,f,-20.3),Vector3(10.2,f,-20.3),Vector3(10.2,f,-22)],amber,"ARCHIV")
	_floor_line([Vector3(8.5,f,-15.2),Vector3(10.5,f,-15.2),Vector3(10.5,f,-13.45),Vector3(17.9,f,-13.45)],ice,"KRYO")
	_chunk("Lab")

func _build_lab() -> void:
	_own_dice(51002)
	glow_key = "steady"
	var f := CELLAR
	var steel := Color("3b4145")
	var dark := Color("23272a")
	var first_part := lab_parts.size()
	# --- Walls of the hall and of the containment room. The opening in the north wall is
	# closed by the blast door of the service tunnel, the one in the west wall by the
	# sliding door of the containment room (both are barriers, see _build_barriers).
	_chunk("Cellar")
	for wall in [_span(-8.4, -14.0, 3.55, -13.6), _span(5.45, -14.0, 8.4, -13.6), _span(-8.4, -25.4, -1.1, -25.0), _span(1.1, -25.4, 8.4, -25.0), _span(8.0, -25.0, 8.4, -16.12), _span(8.0, -14.04, 8.4, -14.0), _span(-8.4, -25.0, -8.0, -22.5), _span(-8.4, -16.55, -8.0, -14.0)]:
		_cellar_wall(wall)
	_cellar_wall(_span(-1.1, -25.4, 1.1, -25.0), f + 2.5)
	for wall in [_span(-13.7, -22.9, -13.3, -16.1), _span(-13.3, -22.9, -8.4, -22.5), _span(-13.3, -16.5, -8.4, -16.1), _span(-8.3, -22.5, -8.0, -22.3), _span(-8.3, -18.75, -8.0, -18.35)]:
		_cellar_wall(wall)
	_cellar_wall(_span(-8.3, -22.3, -8.0, -18.75), f - 0.05, f + 0.5)
	_cellar_wall(_span(-8.3, -22.3, -8.0, -18.75), f + 2.7)
	_cellar_wall(_span(-8.3, -18.35, -8.0, -16.55), f + 2.4)
	# --- The front of bulletproof glass: it stops bodies and bullets alike.
	_chunk("LabGlass", false)
	batch.box(mats["glass"], Vector3(-8.15, f + 1.6, -20.525), Vector3(0.05, 2.2, 3.55))
	_solid(Vector3(-8.15, f + 1.6, -20.525), Vector3(0.12, 2.2, 3.55), false)
	_chunk("Lab")
	for z in [-22.27, -21.11, -19.94, -18.78]:
		var at: float = z
		_part("metal", Vector3(-8.15, f + 1.6, at), Vector3(0.1, 2.2, 0.06), steel)
	for y in [0.53, 2.67]:
		var at: float = y
		_part("metal", Vector3(-8.15, f + at, -20.525), Vector3(0.1, 0.06, 3.55), steel)
	_part("metal", Vector3(-7.96, f + 0.5, -20.525), Vector3(0.1, 0.03, 3.6), Color("8a8d8a"))
	_part("plain", Vector3(-7.99, f + 2.86, -20.525), Vector3(0.02, 0.24, 1.9), Color("0d1011"))
	var cell_sign := lettering("ISOLATION 01", Vector3(-7.975, f + 2.86, -20.525), 26, Color("cfdfe2"))
	cell_sign.rotation.y = PI / 2
	lab_parts.append(cell_sign)
	# Frame of the sliding door, and beside it the keypad and the plate for the hacking
	# device. (Both sit on the cladding, which stands 12 mm proud of the wall.)
	for z in [-18.37, -16.53]:
		var at: float = z
		_part("metal", Vector3(-7.975, f + 1.2, at), Vector3(0.05, 2.4, 0.08), steel)
	_part("metal", Vector3(-7.975, f + 2.43, -17.45), Vector3(0.05, 0.08, 1.92), steel)
	_hazard(Vector3(-7.99, f + 2.54, -18.35), Vector3(-7.99, f + 2.54, -16.55), Vector3(0.008, 0.1, 0.18), 10)
	_part("plain", Vector3(-7.978, f + 1.15, -15.8), Vector3(0.012, 0.42, 0.56), Color("14171a"))
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at: Vector2 = corner
		_part("metal", Vector3(-7.968, f + 1.15 + at.y * 0.17, -15.8 + at.x * 0.24), Vector3(0.012, 0.03, 0.03), Color("7d8082"))
	_part("metal", Vector3(-7.958, f + 1.32, -16.28), Vector3(0.05, 0.36, 0.24), dark)
	_glow_box(Vector3(-7.931, f + 1.455, -16.28), Vector3(0.006, 0.04, 0.17), Color("ff5a3c"), 2.2)
	for row in range(4):
		for column in range(3):
			_glow_box(Vector3(-7.931, f + 1.385 - row * 0.055, -16.34 + column * 0.06), Vector3(0.006, 0.032, 0.036), Color("9fd8c8"), 0.8)
	_gate_lamp("lab_room", Vector3(-7.958, f + 1.8, -16.28), Vector3(1, 0, 0), true)
	_lab_shell(f)
	_lab_cell(f)
	# --- The hall. Two big panels over the middle throw the shadows; smaller ones fill
	# the corners. (A lamp that hangs on a rod would put the shadow of its own shade on
	# the ceiling, so these lie flat against it.) Bodies in the tanks are left out of the
	# shadows of all of them (see LabSpecimen.NO_LAMP_SHADOW).
	_chunk("Lab")
	for i in range(2):
		var spot: Vector3 = [Vector3(-2.6, CELLAR_TOP, -19.4), Vector3(3.6, CELLAR_TOP, -19.6)][i]
		_part("metal", spot + Vector3(0, -0.03, 0), Vector3(1.7, 0.06, 0.6), Color("2a2d2e"))
		for tube in [-0.15, 0.15]:
			var z: float = tube
			_glow_box(spot + Vector3(0, -0.068, z), Vector3(1.56, 0.016, 0.16), Color("e4f3ff"), 6.2)
		var lamp := _lab_lamp(_light(spot + Vector3(0, -0.5, 0), Color("c2dbe5") if i == 0 else Color("d2e0fa"), 2.85, 10.5, true, 0.03 if i == 0 else 0.14, 0.5))
		lamp.shadow_caster_mask = 0xFFFFF & ~LabSpecimen.NO_LAMP_SHADOW
		lab_shadow_lamps.append(lamp)
	for spot in [Vector3(-5.6, CELLAR_TOP, -16.0), Vector3(5.6, CELLAR_TOP, -16.2), Vector3(-5.4, CELLAR_TOP, -23.2), Vector3(5.2, CELLAR_TOP, -23.0)]:
		_panel_lamp(spot, 1.3, 6.0, 0.06)
	_lab_tanks(f)
	_lab_servers(f)
	_lab_stores(f)
	# --- Benches stand across the hall, between the two ways in: cover from either side.
	_lab_bench(Vector3(-3.0, f, -16.7), 4.4, 0.0, 0)
	_lab_bench(Vector3(3.3, f, -18.3), 4.2, 0.0, 1)
	_lab_bench(Vector3(-2.7, f, -21.3), 4.4, 0.0, 2)
	_lab_bench(Vector3(5.2, f, -21.35), 2.2, PI / 2, 3)
	# Whoever worked here left in a hurry: stools pushed back or knocked over, paper on
	# the floor.
	_chunk("LabTrim", false)
	_stool(Vector3(-3.6, f, -16.0), 0.4)
	_stool(Vector3(-1.9, f, -16.02), 2.1, true)
	_stool(Vector3(2.4, f, -19.0), 1.2)
	_stool(Vector3(4.3, f, -18.98), 0.3, true)
	_stool(Vector3(-3.4, f, -20.62), 4.0)
	_papers(Transform3D(Basis.IDENTITY, Vector3(-0.6, f, -17.6)), Vector3.ZERO, 7, 0.7)
	_papers(Transform3D(Basis.IDENTITY, Vector3(1.6, f, -20.2)), Vector3.ZERO, 5, 0.5)
	_papers(Transform3D(Basis.IDENTITY, Vector3(-5.9, f, -19.0)), Vector3.ZERO, 4, 0.4)
	_sample_box(Transform3D(Basis.IDENTITY, Vector3(1.9, f, -17.52)), Vector3.ZERO, 62.0)
	# --- Under the ceiling: two cable trays across the hall, pipes along the north wall
	# and an air duct along the south wall.
	_chunk("Lab")
	for z in [-17.4, -22.6]:
		var at: float = z
		_part("plain", Vector3(0, CELLAR_TOP - 0.34, at), Vector3(15.6, 0.03, 0.36), Color("1d2124"))
		for edge in [-0.18, 0.18]:
			var offset: float = edge
			_part("plain", Vector3(0, CELLAR_TOP - 0.315, at + offset), Vector3(15.6, 0.07, 0.012), Color("2c3135"))
		for k in range(3):
			_part("plain", Vector3(0, CELLAR_TOP - 0.31, at - 0.1 + k * 0.1), Vector3(15.6, 0.03, 0.04), Color("0e0e0e") if k != 1 else Color("23406a"))
		for k in range(8):
			_part("metal", Vector3(-7.0 + k * 2.0, CELLAR_TOP - 0.17, at), Vector3(0.02, 0.34, 0.02), dark)
	for i in range(2):
		var y := CELLAR_TOP - 0.22 - i * 0.2
		_pipe(Vector3(-7.98, y, -24.84), Vector3(7.98, y, -24.84), 0.05 + i * 0.025, Color("5c6a6e") if i == 0 else Color("7a4a3a"))
		for k in range(8):
			_part("metal", Vector3(-7.0 + k * 2.0, y + 0.1, -24.9), Vector3(0.05, 0.3, 0.14), dark)
	_part("steel", Vector3(-2.0, CELLAR_TOP - 0.2, -14.3), Vector3(11.0, 0.36, 0.5), Color("394045"))
	for k in range(4):
		_part("plain", Vector3(-6.0 + k * 2.6, CELLAR_TOP - 0.384, -14.3), Vector3(0.7, 0.008, 0.3), Color("1d2022"))
		_part("metal", Vector3(-6.9 + k * 2.6, CELLAR_TOP - 0.2, -14.3), Vector3(0.05, 0.38, 0.52), Color("3f4549"))
	# A sprinkler main down the middle of the hall.
	_pipe(Vector3(-7.9, CELLAR_TOP - 0.12, -20.3), Vector3(7.9, CELLAR_TOP - 0.12, -20.3), 0.03, Color("8a2a20"), 6)
	for i in range(5):
		batch.cylinder(mats["metal"], Vector3(-6.4 + i * 3.2, CELLAR_TOP - 0.24, -20.3), 0.03, 0.012, 0.1, Color("b6bab8"), 6)
	# The blast door of the service tunnel: its frame, a warning lamp and a sign above it.
	for x in [-1.17, 1.17]:
		var at: float = x
		_hazard(Vector3(at, f, -24.975), Vector3(at, f + 2.5, -24.975), Vector3(0.14, 0.25, 0.05), 10)
	_hazard(Vector3(-1.24, f + 2.57, -24.975), Vector3(1.24, f + 2.57, -24.975), Vector3(0.248, 0.14, 0.05), 10)
	# The sign hangs from the ceiling, in front of the pipes.
	_part("plain", Vector3(0, CELLAR_TOP - 0.2, -24.7), Vector3(2.2, 0.28, 0.03), Color("14171a"))
	for x in [-0.9, 0.9]:
		var at: float = x
		_part("metal", Vector3(at, CELLAR_TOP - 0.03, -24.7), Vector3(0.02, 0.06, 0.02), dark)
	var tunnel_sign := lettering("SERVICETUNNEL  ·  T3", Vector3(0, CELLAR_TOP - 0.2, -24.68), 22, Color("cfdfe2"))
	lab_parts.append(tunnel_sign)
	_gate_lamp("tunnel", Vector3(1.55, f + 1.6, -24.968), Vector3(0, 0, 1), true)
	_alarm_lamp(Vector3(-1.75, f + 2.75, -25.0), Vector3(0, 0, 1))
	_alarm_lamp(Vector3(4.5, f + 2.75, -14.0), Vector3(0, 0, -1))
	_east_lab(f)
	# Every lamp and sign made here belongs to the hall, and every body in a tank.
	for i in range(first_part, lab_parts.size()):
		hall_parts.append(lab_parts[i])
	glow_key = "glow"
	_shared_dice()

## The service tunnel: from the blast door in the laboratory's north wall to the stairs
## that climb westwards into a concrete bunker in the north yard. The bunker's door looks
## south, at the back of the house.
func _build_tunnel() -> void:
	_own_dice(51003)
	glow_key = "steady"
	var f := CELLAR
	var dark := Color("23272a")
	var weathered := Color("5f615b")
	# --- Below ground.
	_chunk("Cellar")
	_cellar_wall(_span(-1.5, -28.9, -1.1, -25.4))
	_cellar_wall(_span(1.1, -31.5, 1.5, -25.4))
	_cellar_wall(_span(-1.7, -31.5, 1.1, -31.1))
	_cellar_wall(_span(-1.7, -28.9, -1.5, -28.5))
	_concrete_flight(Vector3(-1.1, f, -30.0), Vector3(-6.8, 0, -30.0), 2.2, 18, Color("666863"))
	_add_stair(Vector3(-1.1, f, -30.0), Vector3(-6.8, 0, -30.0), TUNNEL_STAIRS, Vector2i(-2, -60), Vector2i(-15, -60), 2, 0, "tunnel", "both")
	for i in range(2):
		var x := -0.98 + i * 0.16
		var y := CELLAR_TOP - 0.2 - i * 0.05
		_pipe(Vector3(x, y, -25.42), Vector3(x, y, -28.88), 0.05 + i * 0.02, Color("5c6a6e") if i == 0 else Color("7a4a3a"))
	_part("metal", Vector3(0.82, CELLAR_TOP - 0.3, -28.2), Vector3(0.34, 0.04, 5.6), Color("2a2d2e"))
	for k in range(3):
		_part("plain", Vector3(0.73 + k * 0.09, CELLAR_TOP - 0.27, -28.2), Vector3(0.035, 0.03, 5.6), Color("0e0e0e") if k != 1 else Color("5a2a22"))
		_part("metal", Vector3(0.82, CELLAR_TOP - 0.15, -26.2 - k * 2.0), Vector3(0.02, 0.3, 0.02), dark)
	# Pipe drops into the west wall before the turn up to the yard.
	for i in 2:
		var p := Vector3(-0.98+i*0.16,CELLAR_TOP-0.2-i*0.05,-28.88)
		_pipe(p,p+Vector3.DOWN*0.46,0.05+i*0.02,Color("586872"))
		_pipe(p+Vector3.DOWN*0.46,Vector3(-1.16,p.y-0.46,p.z),0.05+i*0.02,Color("586872"))
	# Surface-mounted distribution box and conduits on the end wall.
	var panel := Vector3(0.38,f+1.15,-31.0)
	_part("steel",panel,Vector3(0.73,0.89,0.2),dark)
	_part("enamel",panel+Vector3.BACK*0.109,Vector3(0.69,0.84,0.025),Color("657372"))
	_part("steel",panel+Vector3(0.26,0,0.14),Vector3(0.045,0.24,0.04),dark)
	for i in 5:
		_part("plain",panel+Vector3(-0.08,-0.27+0.033*i,0.124),Vector3(0.38,0.017,0.007),dark)
	for i in 3:
		var p := panel+Vector3(-0.22+i*0.09,-0.44,0)
		_pipe(p,p+Vector3.DOWN*0.71,0.02,Color("697682"))
		_glow_box(panel+Vector3(-0.22+i*0.09,0.27,0.13),Vector3(0.045,0.03,0.02),Color("eca84e") if i==0 else Color("74bcb4"),1.5)
	for x in [-1.1,1.1]:
		var end := -28.85 if x < 0 else -31.0
		for h in [0.14,0.85]:
			_lab_board(Vector3(x,f,-25.4),Vector3(x,f,end),Vector3.LEFT*signf(x),h,0.065,0.035,"metal",Color("785238"))
	_lab_drain(Vector3(0,f,-26.0),0.0)
	_lab_vent(Vector3(1.1,f+1.65,-28.4),-PI/2)
	_panel_lamp(Vector3(0, CELLAR_TOP, -27.3), 1.95, 5.5, 0.3, false)
	_alarm_lamp(Vector3(0.2, f + 2.7, -31.1), Vector3(0, 0, 1))
	# On the end wall, in the face of whoever comes from the laboratory: the way out is up
	# the stairs to the left.
	_part("plain", Vector3(0.0, f + 2.05, -31.09), Vector3(1.7, 0.3, 0.02), Color("101614"))
	var exit_sign := lettering("AUSGANG  ·  HOF", Vector3(0.2, f + 2.05, -31.075), 22, Color("7fe0a4"))
	lab_parts.append(exit_sign)
	_glow_box(Vector3(-0.6, f + 2.05, -31.078), Vector3(0.24, 0.035, 0.01), Color("7fe0a4"), 2.0)
	for side in [-1.0, 1.0]:
		var tilt: float = side
		_glow_box(Vector3(-0.67, f + 2.05 + tilt * 0.04, -31.078), Vector3(0.14, 0.035, 0.01), Color("7fe0a4"), 2.0, Basis(Vector3.BACK, tilt * deg_to_rad(38.0)))
	# --- The bunker: a high part over the door and the head of the stairs, a low part
	# over the rest of them. Its walls go down to the foot of the stairs.
	_chunk("Bunker")
	_block("concrete", _span(-9.4, -31.5, -4.3, -31.1), f - 0.05, 2.75, weathered)
	_block("concrete", _span(-4.3, -31.5, -1.7, -31.1), f - 0.05, 1.3, weathered)
	_block("concrete", _span(-9.4, -28.9, -8.9, -28.5), -0.6, 2.75, weathered)
	_block("concrete", _span(-8.9, -28.9, -6.9, -28.5), -0.6, 0.0, Color("555752"))
	_block("concrete", _span(-8.9, -28.9, -6.9, -28.5), 2.4, 2.75, weathered)
	_block("concrete", _span(-6.9, -28.9, -4.3, -28.5), f - 0.05, 2.75, weathered)
	_block("concrete", _span(-4.3, -28.9, -1.7, -28.5), f - 0.05, 1.3, weathered)
	_block("concrete", _span(-9.4, -31.1, -9.0, -28.9), -0.6, 2.75, weathered)
	_block("concrete", _span(-1.7, -31.5, -1.3, -28.5), CELLAR_TOP + 0.3, 1.3, weathered)
	_block("concrete", _span(-4.6, -31.1, -4.3, -28.9), 1.3, 2.75, weathered)
	_block("concrete", _span(-9.55, -31.65, -4.3, -28.35), 2.75, 3.0, Color("565852"))
	_block("concrete", _span(-4.3, -31.5, -1.3, -28.5), 1.3, 1.55, Color("565852"))
	_block("concrete", _span(-9.0, -31.1, -6.8, -28.9), -0.4, 0.0, Color("555752"))
	# What of it stands above the ground is in the way of everybody in the yard.
	_register(Vector3(-5.35, 1.5, -31.3), Vector3(8.1, 3.0, 0.4))
	_register(Vector3(-9.15, 1.5, -28.7), Vector3(0.5, 3.0, 0.4))
	_register(Vector3(-4.1, 1.5, -28.7), Vector3(5.6, 3.0, 0.4))
	_register(Vector3(-9.2, 1.5, -30.0), Vector3(0.4, 3.0, 3.0))
	_register(Vector3(-1.5, 0.8, -30.0), Vector3(0.4, 1.55, 3.0))
	# Door frame with warning stripes, a sign, an air pipe on the roof, a slab in front.
	for x in [-8.96, -6.84]:
		var at: float = x
		_hazard(Vector3(at, 0.0, -28.49), Vector3(at, 2.4, -28.49), Vector3(0.12, 0.24, 0.02), 10)
	_hazard(Vector3(-9.02, 2.45, -28.49), Vector3(-6.78, 2.45, -28.49), Vector3(0.224, 0.1, 0.02), 10)
	_part("plain", Vector3(-7.9, 2.63, -28.49), Vector3(1.7, 0.2, 0.02), Color("14171a"))
	lettering("HELIX  ·  TECHNIK 3\nKEIN ZUTRITT", Vector3(-7.9, 2.63, -28.475), 12, Color("cfdfe2"))
	_gate_lamp("tunnel", Vector3(-6.45, 2.5, -28.5), Vector3(0, 0, 1), false)
	batch.cylinder(mats["metal"], Vector3(-5.4, 3.0, -30.4), 0.14, 0.14, 0.7, Color("3a3d3c"), 10)
	batch.cylinder(mats["metal"], Vector3(-5.4, 3.7, -30.4), 0.24, 0.1, 0.16, Color("2f3231"), 10)
	_part("concrete", Vector3(-7.9, 0.012, -27.55), Vector3(3.0, 0.024, 1.9), Color("4c4e4a"))
	# Inside: a lamp over the landing, and a red one in the pit of the stairs. The first
	# reaches no further than the walls, the second hangs below the level of the yard.
	_part("metal", Vector3(-7.9, 2.72, -30.0), Vector3(0.3, 0.06, 0.3), dark)
	_glow_box(Vector3(-7.9, 2.68, -30.0), Vector3(0.2, 0.03, 0.2), Color("dff2ff"), 4.5)
	_lab_lamp(_light(Vector3(-7.9, 2.3, -30.0), Color("cfe6ff"), 0.9, 2.7, false, 0.25, 0.3))
	for lamp in [[Vector3(-5.7, 2.72, -30.0), 20.0], [Vector3(-3.0, 1.27, -30.0), 38.0]]:
		var at: Vector3 = lamp[0]
		_part("metal", at + Vector3(0, 0.0, 0), Vector3(0.24, 0.05, 0.24), dark)
		_glow_box(at + Vector3(0, -0.035, 0), Vector3(0.16, 0.02, 0.16), Color("dff2ff"), 4.5)
		_lab_lamp(_spot(at + Vector3(0, -0.06, 0), Vector3.DOWN, Color("cfe6ff"), 1.7, 6.5, lamp[1], 0.12, 0.4))
	_chunk("Cellar")
	_alarm_lamp(Vector3(-2.6, -0.3, -31.1), Vector3(0, 0, 1))
	# A trodden path leads from the back of the house to the bunker's door.
	_chunk("Ground", false)
	_mask_rect(_span(-9.5, -28.6, -6.3, -26.5), 2)
	_dirt_path([Vector2(-4.0, -13.5), Vector2(-6.2, -20.0), Vector2(-7.7, -26.4)], 1.5)
	glow_key = "glow"
	_shared_dice()

## Open ground for the helicopter, south-west of the house: nothing stands within
## LANDING_RADIUS of points.landing, and four chem lights mark it.
func _build_landing_zone() -> void:
	_own_dice(51004)
	glow_key = "steady"
	var centre: Vector3 = points.landing
	_yard_chunk(centre)
	for i in range(4):
		var angle := PI / 4 + i * PI / 2
		var at := centre + Vector3(cos(angle), 0, sin(angle)) * 6.0
		# Each stick lies on a patch without grass, or nobody would see it.
		_mask_rect(Rect2(at.x - 0.7, at.z - 0.7, 1.4, 1.4), 2)
		_glow_box(at + Vector3(0, 0.02, 0), Vector3(0.16, 0.024, 0.024), Color("7dff8e"), 3.2, Basis(Vector3.UP, random.randf() * TAU))
		_light(at + Vector3(0, 0.3, 0), Color(0.4, 1.0, 0.5), 0.3, 2.4, false, 0.04, 0.5, 50.0)
		flickers[flickers.size() - 1]["wired"] = false
	glow_key = "glow"
	_shared_dice()

## Lattice mast for the radio in the south-east of the yard, with its control box at the
## foot and a red beacon on top that stays dark until set_beacon is called.
func _build_mast() -> void:
	_own_dice(51005)
	glow_key = "steady"
	var base := Vector3(34.0, 0, 33.0)
	var paint := Color("6a4a42")
	_chunk("Ground", false)
	_dirt_path([Vector2(27.5, 20.8), Vector2(31.7, 21.3), Vector2(32.2, 27.0), Vector2(31.3, 32.2)], 1.4)
	_mask_rect(Rect2(base.x - 1.6, base.z - 1.6, 3.2, 3.2), 2)
	_yard_chunk(base)
	# (Its foot is no step to hang on: one walks over it. The legs of the mast stand firm.)
	_prop("concrete", base + Vector3(0, 0.12, 0), Vector3(2.4, 0.24, 2.4), Color("5a5c57"), false)
	# Four legs that lean together, braced on every side.
	var levels := 10
	var rings: Array = []
	for k in range(levels + 1):
		var half := lerpf(0.8, 0.2, float(k) / levels)
		var y := lerpf(0.24, MAST_HEIGHT, float(k) / levels)
		rings.append([base + Vector3(-half, y, -half), base + Vector3(half, y, -half), base + Vector3(half, y, half), base + Vector3(-half, y, half)])
	for k in range(levels):
		for i in range(4):
			var low: Vector3 = rings[k][i]
			var high: Vector3 = rings[k + 1][i]
			var beside: Vector3 = rings[k + 1][(i + 1) % 4]
			var across: Vector3 = rings[k + 1 if (k + i) % 2 == 0 else k][(i + 1) % 4]
			var start: Vector3 = low if (k + i) % 2 == 0 else high
			_pipe(low, high, 0.04, paint if k % 4 < 2 else Color("9a9d98"), 5)
			_pipe(high, beside, 0.022, paint, 4)
			_pipe(start, across, 0.018, paint, 4)
	var top := base + Vector3(0, MAST_HEIGHT, 0)
	_pipe(top, top + Vector3(0, 1.3, 0), 0.03, Color("8a8d8a"), 5)
	for y in [-1.4, -2.3]:
		var at: float = y
		_pipe(top + Vector3(-0.8, at, 0), top + Vector3(0.8, at, 0), 0.025, Color("8a8d8a"), 5)
		_pipe(top + Vector3(0, at - 0.45, -0.7), top + Vector3(0, at - 0.45, 0.7), 0.025, Color("8a8d8a"), 5)
	batch.cylinder(mats["metal"], top + Vector3(0.38, -3.6, 0), 0.34, 0.34, 0.12, Color("b9bcb8"), 12, Basis(Vector3.BACK, -PI / 2))
	_part("metal", top + Vector3(0, 1.32, 0), Vector3(0.16, 0.06, 0.16), Color("1b1b1a"))
	# Bodies cannot walk through the lattice; shots pass between the struts.
	_rail_solid(base + Vector3(0, 1.8, 0), Vector3(1.5, 3.6, 1.5))
	# The control box stands west of the mast and opens towards the house.
	var box := base + Vector3(-1.9, 0, 0)
	_prop("metal", box + Vector3(0, 0.75, 0), Vector3(0.5, 1.5, 0.8), Color("4c5458"))
	_part("metal", box + Vector3(0, 1.53, 0), Vector3(0.6, 0.06, 0.9), Color("3a3f42"))
	_part("plain", box + Vector3(-0.253, 0.95, 0), Vector3(0.008, 0.8, 0.62), Color("3d4448"))
	_part("metal", box + Vector3(-0.27, 0.66, 0.18), Vector3(0.04, 0.22, 0.05), Color("9a2a22"))
	_glow_box(box + Vector3(-0.258, 1.22, -0.18), Vector3(0.006, 0.04, 0.04), Color("ffb347"), 3.0)
	_glow_box(box + Vector3(-0.258, 1.22, -0.08), Vector3(0.006, 0.04, 0.04), Color("5ee07a"), 1.2)
	_pipe(box + Vector3(0.2, 0.2, 0), base + Vector3(-0.8, 0.3, 0), 0.03, Color("1b1b1a"), 5)
	var plate := lettering("FUNKMAST\nSTEUERUNG", box + Vector3(-0.262, 1.02, 0), 12, Color("cfdfe2"))
	plate.rotation.y = -PI / 2
	_light(box + Vector3(-0.6, 1.3, -0.18), Color("ffb347"), 0.35, 2.2, false, 0.05, 0.4, 50.0)
	flickers[flickers.size() - 1]["wired"] = false
	# The beacon: a lamp and a light of their own, switched by set_beacon.
	beacon_lamp = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.11
	ball.height = 0.22
	ball.radial_segments = 10
	ball.rings = 5
	beacon_lamp.mesh = ball
	beacon_lamp.material_override = _glow_material(Color("ff2a1c"), 6.0)
	beacon_lamp.position = top + Vector3(0, 1.45, 0)
	beacon_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beacon_lamp)
	beacon_light = OmniLight3D.new()
	beacon_light.name = "Beacon"
	beacon_light.position = top + Vector3(0, 1.5, 0)
	beacon_light.light_color = Color("ff3a28")
	beacon_light.omni_range = 16.0
	beacon_light.omni_attenuation = 1.1
	beacon_light.light_volumetric_fog_energy = 3.0
	add_child(beacon_light)
	set_beacon(false)
	glow_key = "glow"
	_shared_dice()

## Switches the red beacon on top of the radio mast; while it is on, it flashes.
func set_beacon(on: bool) -> void:
	beacon_on = on
	var paint := beacon_lamp.material_override as StandardMaterial3D
	paint.albedo_color = Color("ff2a1c") if on else Color("2a0d0b")
	paint.emission_enabled = on
	beacon_light.visible = on

# ---------------------------------------------------------------- barriers

## The boards of the barrier that is being built (_planks), apart from the rest of it.
var gate_boards: MeshBatch

## Starts a barrier: everything built until _end_gate becomes a node of its own. Returns
## the batch that was being filled before.
func _begin_gate() -> MeshBatch:
	var outer := batch
	batch = MeshBatch.new()
	gate_boards = null
	return outer

## Finishes a barrier of `area`. It turns and moves around `pivot`; `swing` is where it
## ends up when the area is opened, relative to its closed place. `boxes` are the
## colliders [centre, size] that stand in the way while it is closed. A barrier that is
## to `vanish` is gone once it has swung out of the way.
func _end_gate(area: String, outer: MeshBatch, pivot: Vector3, swing: Transform3D, boxes: Array, vanish: bool) -> Node3D:
	if not gates.has(area):
		gates[area] = []
	var node := Node3D.new()
	node.name = "Lock_%s_%d" % [area, (gates[area] as Array).size()]
	node.position = pivot
	add_child(node)
	for instance in batch.commit(node, "Part", true):
		instance.position = -pivot
		if instance.mesh.surface_get_material(0) in [mats["glow"], mats["steady"]]:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# (v1.01) The boards of a barrier hang in a node of their own: FarmBoards takes their
	# place with boards that come off one by one.
	var nailed: Node3D = null
	if gate_boards != null:
		nailed = Node3D.new()
		nailed.name = "Boards"
		node.add_child(nailed)
		for instance in gate_boards.commit(nailed, "Board", true):
			instance.position = -pivot
		gate_boards = null
	batch = outer
	var blocker := StaticBody3D.new()
	blocker.name = String(node.name) + "_Body"
	add_child(blocker)
	for box in boxes:
		_add_shape(blocker, box[0], box[1])
	(gates[area] as Array).append({"node": node, "body": blocker, "shut": Transform3D(Basis.IDENTITY, pivot), "open": Transform3D(swing.basis, pivot + swing.origin), "vanish": vanish, "boards": nailed})
	return node

## Lettering that moves with a barrier.
func _gate_label(node: Node3D, text: String, pos: Vector3, size: int, color: Color, yaw: float) -> void:
	var label := lettering(text, pos, size, color)
	remove_child(label)
	node.add_child(label)
	label.position = pos - node.position
	label.rotation.y = yaw

## Lamp at a barrier: red while its area is closed, green once it is open. `out` points
## away from the wall it sits on.
func _gate_lamp(area: String, pos: Vector3, out: Vector3, below_ground: bool) -> void:
	_part("metal", pos - out * 0.02, Vector3(0.14, 0.14, 0.14) - out.abs() * 0.08, Color("1b1b1a"))
	var lamp := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.055
	ball.height = 0.11
	ball.radial_segments = 10
	ball.rings = 5
	lamp.mesh = ball
	lamp.material_override = _glow_material(Color("e2503c"), 4.0)
	lamp.position = pos + out * 0.04
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lamp)
	var light := OmniLight3D.new()
	light.position = pos + out * 0.3
	# Down in the laboratory its glow must not reach up through the ground.
	light.omni_range = 1.9 if below_ground else 2.4
	light.omni_attenuation = 1.3
	light.light_energy = 0.8
	light.light_volumetric_fog_energy = 0.5
	light.distance_fade_enabled = true
	light.distance_fade_begin = 40.0
	light.distance_fade_length = 10.0
	add_child(light)
	if not gate_lamps.has(area):
		gate_lamps[area] = []
	(gate_lamps[area] as Array).append({"lamp": lamp, "light": light})
	if below_ground:
		lab_parts.append(lamp)
		lab_parts.append(light)

## Planks nailed across an opening `width` wide and `height` high. `frame` puts the
## middle of its threshold in the world; the boards face local +z.
func _planks(frame: Transform3D, width: float, height: float, rows: int, over: float = 0.3) -> void:
	var rest := batch
	gate_boards = MeshBatch.new()
	batch = gate_boards
	for i in range(rows):
		var y := 0.28 + (height - 0.5) * i / maxf(1.0, rows - 1.0) + random.randf_range(-0.05, 0.05)
		var reach := random.randf_range(0.1, over)
		var tall := random.randf_range(0.14, 0.2)
		_placed(frame, "siding", Vector3(0, y, random.randf_range(-0.004, 0.004)), Vector3(width + reach * 2.0, tall, 0.032), _vary(Color("5a4a39"), 0.06), Vector3(0, 0, random.randf_range(-3.5, 3.5)))
		for edge in [-1.0, 1.0]:
			var x: float = edge * (width * 0.5 + reach * 0.5)
			_placed(frame, "metal", Vector3(x, y + 0.03, 0.02), Vector3(0.02, 0.02, 0.012), Color("1c1b1a"))
			_placed(frame, "metal", Vector3(x, y - 0.03, 0.02), Vector3(0.02, 0.02, 0.012), Color("1c1b1a"))
	for tilt in [1.0, -1.0]:
		var lean: float = tilt * rad_to_deg(atan2(height - 0.7, width))
		_placed(frame, "siding", Vector3(0, height * 0.5, 0.036), Vector3(Vector2(width, height - 0.7).length() + 0.1, 0.16, 0.03), _vary(Color("4f4133"), 0.05), Vector3(0, 0, lean))
	batch = rest

## Warning stripes that slant across a steel door; `face` is the side of the door they
## are painted on (-1 or 1 along the door's thickness), which lies along x or along z.
func _door_stripes(centre: Vector3, width: float, y: float, face: float, along_x: bool) -> void:
	var count := maxi(4, roundi(width / 0.21))
	for i in range(count):
		var offset := -width * 0.5 + (i + 0.5) * width / count
		var color := Color("c9a227") if i % 2 == 0 else Color("141414")
		if along_x:
			_part("plain", centre + Vector3(offset, y, face), Vector3(width / count * 0.74, 0.3, 0.008), color, Vector3(0, 0, 30))
		else:
			_part("plain", centre + Vector3(face, y, offset), Vector3(0.008, 0.3, width / count * 0.74), color, Vector3(30, 0, 0))

## The barriers of the lockable areas. Each is a node of its own that swings, slides or
## falls out of the way, with a collider on the world layer for as long as it is closed.
func _build_barriers() -> void:
	_own_dice(51006)
	glow_key = "steady"
	var f := CELLAR
	var steel := Color("4b5257")
	var dark := Color("1f2224")
	# --- "cellar": the security door under the stairs. It drops into the floor.
	var outer := _begin_gate()
	_part("steel", Vector3(-2.5, 1.36, -7.9), Vector3(0.12, 2.72, 1.66), steel)
	for side in [-1.0, 1.0]:
		var face: float = side * 0.064
		_door_stripes(Vector3(-2.5, 0, -7.9), 1.6, 0.24, face, false)
		_door_stripes(Vector3(-2.5, 0, -7.9), 1.6, 2.5, face, false)
		for y in [0.62, 1.3, 2.1]:
			var at: float = y
			_part("metal", Vector3(-2.5 + side * 0.07, at, -7.9), Vector3(0.03, 0.09, 1.6), Color("3a4045"))
	batch.cylinder(mats["metal"], Vector3(-2.6, 0.96, -7.9), 0.2, 0.2, 0.05, Color("8a8d8a"), 12, Basis(Vector3.BACK, PI / 2))
	for spoke in range(3):
		_part("metal", Vector3(-2.64, 0.96, -7.9), Vector3(0.02, 0.44, 0.035), Color("2a2d2e"), Vector3(spoke * 60.0, 0, 0))
	# (Sunk, it stands inside the wall of the stairwell where nobody sees it: no need to
	# keep drawing it.)
	var door := _end_gate("cellar", outer, Vector3(-2.5, 0, -7.9), Transform3D(Basis.IDENTITY, Vector3(0, -2.74, 0)), [[Vector3(-2.5, 1.35, -7.9), Vector3(0.2, 2.7, 1.6)]], true)
	_gate_label(door, "HELIX", Vector3(-2.566, 1.7, -7.9), 40, Color("c8d4d6"), -PI / 2)
	# --- "lab_room": the sliding door of the containment room. It runs into the wall.
	outer = _begin_gate()
	_part("steel", Vector3(-8.15, f + 1.22, -17.45), Vector3(0.1, 2.44, 1.9), Color("5a6369"))
	for side in [-1.0, 1.0]:
		var face: float = side * 0.054
		_door_stripes(Vector3(-8.15, f, -17.45), 1.8, 0.22, face, false)
		_part("metal", Vector3(-8.15 + side * 0.058, f + 1.2, -17.45), Vector3(0.02, 0.1, 1.8), Color("3a4045"))
		_part("plain", Vector3(-8.15 + side * 0.052, f + 1.72, -17.45), Vector3(0.008, 0.34, 0.5), Color("101314"))
	door = _end_gate("lab_room", outer, Vector3(-8.15, f, -17.45), Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.86)), [[Vector3(-8.15, f + 1.2, -17.45), Vector3(0.2, 2.4, 1.8)]], false)
	_gate_label(door, "ISO-01", Vector3(-8.09, f + 2.02, -17.45), 30, Color("c8d4d6"), PI / 2)
	lab_parts.append(door)
	hall_parts.append(door)
	# --- "tunnel": the blast door in the laboratory. When it goes, it is thrown round
	# against the wall and hangs there, its sooty back to the room ...
	outer = _begin_gate()
	_part("steel", Vector3(0, f + 1.2475, -25.1), Vector3(2.19, 2.495, 0.16), steel)
	_door_stripes(Vector3(0, f, -25.1), 2.1, 0.26, 0.084, true)
	_door_stripes(Vector3(0, f, -25.1), 2.1, 2.24, 0.084, true)
	for y in [0.7, 1.25, 1.8]:
		var at: float = y
		_part("metal", Vector3(0, f + at, -25.01), Vector3(2.1, 0.1, 0.03), Color("3a4045"))
	_part("metal", Vector3(0, f + 1.25, -25.0), Vector3(0.5, 0.26, 0.05), Color("2a2d2e"))
	for i in range(16):
		var soot := random.randf_range(0.02, 0.07)
		_part("plain", Vector3(random.randf_range(-0.85, 0.85), f + random.randf_range(0.45, 2.1), -25.183 - i * 0.0006), Vector3(random.randf_range(0.25, 0.75), random.randf_range(0.2, 0.6), 0.006), Color(soot, soot, soot), Vector3(0, 0, random.randf_range(-70, 70)))
	door = _end_gate("tunnel", outer, Vector3(-1.095, f, -25.02), Transform3D(Basis(Vector3.UP, deg_to_rad(-172)) * Basis(Vector3.BACK, deg_to_rad(3)), Vector3.ZERO), [[Vector3(0, f + 1.25, -25.15), Vector3(2.2, 2.5, 0.3)]], false)
	_gate_label(door, "T3", Vector3(0, f + 1.25, -24.97), 40, Color("c8d4d6"), 0.0)
	lab_parts.append(door)
	hall_parts.append(door)
	# ... and the bunker's door in the yard bursts: the west leaf is thrown inwards against
	# the wall of the landing, the east one is torn off and lies on the slab in front, its
	# sooty side up. (An open leaf has no collider. These two are out of everybody's way:
	# one flat on a wall, one flat on the ground.)
	for side in [-1.0, 1.0]:
		var hinge: float = -7.9 + side * 1.0
		outer = _begin_gate()
		_part("steel", Vector3(-7.9 + side * 0.5, 1.2, -28.56), Vector3(0.99, 2.4, 0.08), Color("454c50"))
		_door_stripes(Vector3(-7.9 + side * 0.5, 0, -28.56), 0.95, 0.24, 0.044, true)
		_part("metal", Vector3(-7.9 + side * 0.5, 1.3, -28.515), Vector3(0.9, 0.08, 0.02), Color("33393d"))
		_part("metal", Vector3(-7.9 + side * 0.14, 1.1, -28.5), Vector3(0.05, 0.3, 0.04), dark)
		for i in range(9):
			var soot := random.randf_range(0.02, 0.07)
			_part("plain", Vector3(-7.9 + side * random.randf_range(0.18, 0.82), random.randf_range(0.4, 2.0), -28.603 - i * 0.0006), Vector3(random.randf_range(0.2, 0.45), random.randf_range(0.2, 0.5), 0.006), Color(soot, soot, soot), Vector3(0, 0, random.randf_range(-70, 70)))
		var flung := Basis(Vector3.UP, deg_to_rad(88)) if side < 0.0 else Basis(Vector3.UP, deg_to_rad(-7)) * Basis(Vector3.RIGHT, deg_to_rad(89))
		_end_gate("tunnel", outer, Vector3(hinge, 0, -28.52), Transform3D(flung, Vector3.ZERO), [[Vector3(-7.9 + side * 0.5, 1.2, -28.7), Vector3(1.0, 2.4, 0.4)]], false)
	# --- "upper": boards and furniture across the foot of the interior staircase ...
	outer = _begin_gate()
	_planks(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(3.04, 0, -7.9)), 1.84, 2.2, 6, 0.22)
	batch.box(mats["siding"], Vector3(2.32, 0.84, -7.95), Vector3(0.55, 1.0, 1.5), Color("3d3227"), Basis.from_euler(Vector3(0.06, 0.1, 0.42)))
	batch.box(mats["plank_v"], Vector3(2.58, 0.9, -7.95), Vector3(0.02, 0.8, 1.3), Color("2a211a"), Basis.from_euler(Vector3(0.06, 0.1, 0.42)))
	batch.box(mats["cloth"], Vector3(2.42, 1.62, -7.72), Vector3(0.22, 1.3, 0.9), Color("6a6558"), Basis.from_euler(Vector3(-0.1, 0.05, 0.32)))
	_end_gate("upper", outer, Vector3(3.0, 0, -7.9), Transform3D(Basis(Vector3.BACK, deg_to_rad(80)), Vector3(-0.2, -0.25, 0)), [[Vector3(2.8, 1.15, -7.9), Vector3(0.4, 2.3, 1.9)]], true)
	# ... and a barred gate with a chain at the foot of the outer stairs.
	outer = _begin_gate()
	for x in [13.25, 15.05]:
		var at: float = x
		_part("metal", Vector3(at, 1.05, -8.74), Vector3(0.06, 2.1, 0.06), dark)
	for y in [0.12, 1.08, 2.07]:
		var at: float = y
		_part("metal", Vector3(14.15, at, -8.74), Vector3(1.8, 0.06, 0.05), dark)
	for i in range(11):
		_part("metal", Vector3(13.4 + i * 0.15, 1.1, -8.74), Vector3(0.028, 1.94, 0.028), Color("2a2d2e"))
	for i in range(6):
		_part("metal", Vector3(14.99 + (i % 2) * 0.05, 1.3 - i * 0.07, -8.7 + (i % 3) * 0.04), Vector3(0.08, 0.05, 0.03), Color("6f716c"), Vector3(0, i * 40.0, 30))
	_part("metal", Vector3(15.0, 0.88, -8.78), Vector3(0.09, 0.12, 0.04), Color("8a7a3a"))
	# (Opened, it falls flat on the ground in front of the stairs: a gate that stood open
	# would be in somebody's way, and an open barrier has no collider.)
	_end_gate("upper", outer, Vector3(13.25, 0, -8.74), Transform3D(Basis(Vector3.UP, deg_to_rad(4)) * Basis(Vector3.RIGHT, deg_to_rad(-88)), Vector3(0, 0.04, 0)), [[Vector3(14.15, 1.05, -8.74), Vector3(1.9, 2.1, 0.16)]], false)
	# --- "wing": the lounge. Planks across both archways, and across the side door from outside.
	outer = _begin_gate()
	_planks(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(4.85, 0, 3.25)), 3.5, 2.5, 7)
	_end_gate("wing", outer, Vector3(4.9, 0, 3.25), Transform3D(Basis(Vector3.BACK, deg_to_rad(-82)), Vector3(0.1, -0.1, 0)), [[Vector3(5.0, 1.275, 3.25), Vector3(0.3, 2.55, 3.5)]], true)
	outer = _begin_gate()
	_planks(Transform3D(Basis(Vector3.UP, PI), Vector3(8.75, 0, -3.15)), 2.5, 2.35, 6)
	_end_gate("wing", outer, Vector3(8.75, 0, -3.1), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(82)), Vector3(0, -0.1, 0.1)), [[Vector3(8.75, 1.2, -3.0), Vector3(2.5, 2.4, 0.3)]], true)
	outer = _begin_gate()
	_planks(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(13.22, 0, -1.62)), 1.9, 2.3, 6, 0.2)
	_end_gate("wing", outer, Vector3(13.2, 0, -1.5), Transform3D(Basis(Vector3.BACK, deg_to_rad(-82)), Vector3(0.1, -0.1, 0)), [[Vector3(13.0, 1.175, -1.5), Vector3(0.3, 2.35, 2.0)]], true)
	glow_key = "glow"
	_shared_dice()

## Opens or closes the barriers of an area and switches their lamps. `only`: just this one
## of them (the others keep their place, but let go of who stands before them).
func _move_gates(area: String, shut: bool, instant: bool, only: int = -1) -> void:
	if gate_tweens.has(area) and (gate_tweens[area] as Tween).is_valid():
		(gate_tweens[area] as Tween).kill()
	gate_tweens.erase(area)
	var tint := Color("e2503c") if shut else Color("5ee07a")
	for entry in gate_lamps.get(area, []):
		var paint := (entry.lamp as MeshInstance3D).material_override as StandardMaterial3D
		paint.albedo_color = tint
		paint.emission = tint
		(entry.light as OmniLight3D).light_color = tint
	var tween: Tween = null
	for index in range((gates.get(area, []) as Array).size()):
		var gate: Dictionary = gates[area][index]
		var node: Node3D = gate.node
		(gate.body as StaticBody3D).collision_layer = 1 if shut else 0
		if only >= 0 and index != only:
			continue
		var target: Transform3D = gate.shut if shut else gate.open
		if shut or instant or not is_inside_tree():
			node.transform = target
			node.visible = shut or not bool(gate.vanish)
			continue
		node.visible = true
		if tween == null:
			tween = create_tween().set_parallel(true)
			gate_tweens[area] = tween
		tween.tween_property(node, "transform", target, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if bool(gate.vanish):
			tween.tween_callback(node.hide).set_delay(0.6)

## Closes or opens the navigation cells of every area as the locks stand, and shows the
## basement only while there is a way into it.
func _apply_locks() -> void:
	var way_down: bool = not bool(locked.cellar) or not bool(locked.tunnel)
	area_open = {
		"upper": not bool(locked.upper), "wing": not bool(locked.wing), "tunnel": not bool(locked.tunnel),
		"cellar": way_down, "lab_room": way_down and not bool(locked.lab_room)
	}
	for area in AREAS:
		var solid: bool = not bool(area_open[area])
		for entry in area_cells.get(area, []):
			navigation[int(entry[0])].set_point_solid(entry[1], solid)
	for part in lab_parts:
		part.visible = way_down
	_show_hall()

## Shows the hall of the laboratory to a viewer who is below ground, and to nobody else.
func _show_hall() -> void:
	var seen: bool = bool(area_open.get("cellar", true)) and (below > 0.0 or Engine.is_editor_hint())
	for part in hall_parts:
		part.visible = seen

## Closes every area again: all barriers back in place, nothing behind them reachable.
## Meant for the start of a mission; it can be called at any time and any number of times.
func lock_all() -> void:
	for area in AREAS:
		locked[area] = true
		_move_gates(area, true, true)
	_apply_locks()

## Opens an area: its barriers get out of the way (within 0.6 s, or at once) and the
## navigation behind them is open from this moment on.
func unlock(area: String, instant: bool = false) -> void:
	if not locked.has(area):
		push_warning("CabinMap.unlock: there is no area '%s'" % area)
		return
	if not bool(locked[area]):
		if instant:
			_move_gates(area, false, true)
			_show_hall()
		return
	locked[area] = false
	_move_gates(area, false, instant)
	_apply_locks()

## (v1.01) Opens an area by one of its barriers alone (its index in `gates`): the others
## stay where they are, and FarmBoards keeps them shut from now on.
func open_part(area: String, index: int) -> void:
	locked[area] = false
	_move_gates(area, false, false, index)
	_apply_locks()

## Drops one barrier of an area that is open already.
func drop_gate(area: String, index: int) -> void:
	_move_gates(area, false, false, index)

func is_locked(area: String) -> bool:
	return bool(locked.get(area, false))

## The area a position lies in, whether it is locked or not; "" for everywhere else.
func area_of(pos: Vector3) -> String:
	var flat := Vector2(pos.x, pos.z)
	for stair in stairs:
		if (stair.rect as Rect2).has_point(flat) and absf(pos.y - _stair_height(stair, flat)) < 0.9:
			return stair.area
	match level_of(pos):
		2:
			if LAB_ROOM_AREA.has_point(flat):
				return "lab_room"
			return "tunnel" if TUNNEL_AREA.has_point(flat) else "cellar"
		1:
			return "upper"
	if WING_AREA.has_point(flat):
		return "wing"
	return "tunnel" if BUNKER_AREA.has_point(flat) else ""

## True on ground that has to stay clear: the landing zone, the way to the bunker's door
## and the spot at the radio mast. Nothing should be put down there by a mission.
func is_reserved(pos: Vector3) -> bool:
	var flat := Vector2(pos.x, pos.z)
	var landing: Vector3 = points.landing
	if flat.distance_to(Vector2(landing.x, landing.z)) < LANDING_RADIUS + 1.0:
		return true
	if BUNKER.grow(3.5).has_point(flat):
		return true
	var mast: Vector3 = points.antenna
	return flat.distance_to(Vector2(mast.x, mast.z)) < 3.0

# ---------------------------------------------------------------- surroundings

func _build_forest() -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.3
	trunk.height = 1.0
	trunk.radial_segments = 6
	trunk.rings = 1
	var trunk_material := StandardMaterial3D.new()
	trunk_material.albedo_color = Color("16120f")
	trunk_material.roughness = 1.0
	trunk.material = trunk_material
	var cone := _pine_skirt()
	var trunks: Array[Transform3D] = []
	var cones: Array[Transform3D] = []
	# Stand-ins for the model trees where they are too far away to be told apart.
	var far_trunks: Array[Transform3D] = []
	var far_cones: Array[Transform3D] = []
	var clearing := YARD.grow(3.5)
	# Near the yard a share of the trees are models; each kind: its meshes (each with where
	# it sits inside its file, brought to the common height), and the places it is planted
	# at. Which tree becomes one is decided by dice of its own, so that every other tree
	# stays as it was.
	var kinds: Array = []
	for path in TREE_MODELS:
		if not ResourceLoader.exists(path):
			continue
		var scene: Node = (load(path) as PackedScene).instantiate()
		var meshes: Array = []
		var top := 0.0
		for part in scene.find_children("*", "MeshInstance3D", true, false):
			var inside := Transform3D.IDENTITY
			var node: Node = part
			while node != scene:
				inside = (node as Node3D).transform * inside
				node = node.get_parent()
			var box: AABB = inside * (part as MeshInstance3D).mesh.get_aabb()
			top = maxf(top, box.end.y)
			meshes.append([_night_tree((part as MeshInstance3D).mesh), inside])
		scene.free()
		if meshes.is_empty() or top <= 0.1:
			continue
		var fit := Transform3D(Basis.from_scale(Vector3.ONE * (TREE_MODEL_HEIGHT / top)), Vector3.ZERO)
		for entry in meshes:
			entry[1] = fit * (entry[1] as Transform3D)
		kinds.append([meshes, path, []])
	var chooser := RandomNumberGenerator.new()
	chooser.seed = 1907
	# The trees of the yard: dead ones become dead models, firs living ones.
	var yard_dice := RandomNumberGenerator.new()
	yard_dice.seed = 2213
	for tree in yard_trees:
		var fitting: Array = []
		for index in range(kinds.size()):
			if String(kinds[index][1]).contains("DeadTree") == bool(tree[2]):
				fitting.append(index)
		if fitting.is_empty():
			continue
		var pick: int = fitting[yard_dice.randi() % fitting.size()]
		var grown: float = float(tree[1]) * (1.25 if bool(tree[2]) else 1.0)
		(kinds[pick][2] as Array).append(Transform3D(Basis(Vector3.UP, yard_dice.randf() * TAU).scaled(Vector3.ONE * (grown / TREE_MODEL_HEIGHT)), tree[0]))
	var near := YARD.grow(3.5 + TREE_MODEL_REACH)
	for i in range(1050):
		var pos := Vector3(random.randf_range(-128, 128), 0, random.randf_range(-124, 132))
		if clearing.has_point(Vector2(pos.x, pos.z)) or (absf(pos.x) < 4.5 and pos.z > 46.0):
			continue
		var near_spawn := false
		for spawn in spawn_points:
			if spawn.distance_to(pos) < 4.5:
				near_spawn = true
		if near_spawn:
			continue
		forest_trees.append(pos)
		var height := random.randf_range(9.0, 18.0)
		var model := -1
		if not kinds.is_empty() and near.has_point(Vector2(pos.x, pos.z)) and chooser.randf() < TREE_MODEL_SHARE:
			model = chooser.randi() % kinds.size()
			(kinds[model][2] as Array).append(Transform3D(Basis(Vector3.UP, chooser.randf() * TAU).scaled(Vector3.ONE * (height / TREE_MODEL_HEIGHT)), pos))
		var trunk_at := Transform3D(Basis.from_scale(Vector3(1.0, height * 0.85, 1.0)), pos + Vector3(0, height * 0.42, 0))
		if model < 0:
			trunks.append(trunk_at)
		else:
			far_trunks.append(trunk_at)
		for tier in range(4):
			var width := height * (0.25 - tier * 0.05)
			var turn := random.randf() * TAU
			var tier_at := Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(width, height * 0.36, width)), pos + Vector3(0, height * (0.38 + tier * 0.17), 0))
			if model < 0:
				cones.append(tier_at)
			else:
				far_cones.append(tier_at)
	for kind in kinds:
		var places: Array = kind[2]
		if places.is_empty():
			continue
		# In groves of 40 m, so that those behind the viewer are not drawn.
		var groves: Dictionary = {}
		for place in places:
			var at: Vector3 = (place as Transform3D).origin
			var key := Vector2i(floori(at.x / 40.0), floori(at.z / 40.0))
			if not groves.has(key):
				groves[key] = []
			(groves[key] as Array).append(place)
		for key in groves:
			var trees: Array = groves[key]
			for entry in kind[0]:
				var many := MultiMesh.new()
				many.transform_format = MultiMesh.TRANSFORM_3D
				many.mesh = entry[0]
				many.instance_count = trees.size()
				for i in range(trees.size()):
					many.set_instance_transform(i, (trees[i] as Transform3D) * (entry[1] as Transform3D))
				var grove := MultiMeshInstance3D.new()
				grove.name = "ModelTrees"
				grove.set_meta("wind_grove", true)
				grove.multimesh = many
				grove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				# Out in the fog the stand-ins take over (except in the yard itself).
				if not YARD.has_point(Vector2((float(key.x) + 0.5) * 40.0, (float(key.y) + 0.5) * 40.0)):
					grove.visibility_range_end = TREE_MODEL_FAR
				add_child(grove)
		model_trees += places.size()
		tree_kinds += 1
	for group in [[trunk, trunks, "Trunks", 0.0], [cone, cones, "Needles", 0.0], [trunk, far_trunks, "FarTrunks", TREE_MODEL_FAR], [cone, far_cones, "FarNeedles", TREE_MODEL_FAR]]:
		var transforms: Array = group[1]
		if transforms.is_empty():
			continue
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = group[0]
		multimesh.instance_count = transforms.size()
		for i in range(transforms.size()):
			multimesh.set_instance_transform(i, transforms[i])
		var instance := MultiMeshInstance3D.new()
		instance.name = group[2]
		instance.multimesh = multimesh
		instance.visibility_range_begin = group[3]
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)

## One tier of a fir far out in the forest, in the frame of a unit cone (tip at y 0.5,
## foot a ring of radius 1 at y -0.5): branches of uneven length hang from it, lighter
## at their tips, and its underside is closed and dark.
func _pine_skirt() -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5113
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spokes := 16
	var tip := Vector3(0, 0.5, 0)
	var mids: Array[Vector3] = []
	var ends: Array[Vector3] = []
	for i in range(spokes):
		var angle := TAU * (i + dice.randf_range(-0.2, 0.2)) / spokes
		var reach := (1.0 if i % 2 == 0 else 0.74) * dice.randf_range(0.88, 1.08)
		var around := Vector3(cos(angle), 0, sin(angle))
		mids.append(around * reach * 0.52 + Vector3(0, 0.02, 0))
		ends.append(around * reach + Vector3(0, -0.5 + (1.0 - reach) * 0.35 + dice.randf_range(-0.04, 0.04), 0))
	var inner := Color("182a1b")
	var middle := Color("12201a")
	var outer := Color("21352a")
	var under := Color("060b08")
	var add := func(point: Vector3, colour: Color, normal: Vector3) -> void:
		tool.set_color(colour)
		tool.set_normal(normal)
		tool.add_vertex(point)
	for i in range(spokes):
		var j := (i + 1) % spokes
		var lean_i := (Vector3(mids[i].x, 0, mids[i].z).normalized() + Vector3(0, 0.7, 0)).normalized()
		var lean_j := (Vector3(mids[j].x, 0, mids[j].z).normalized() + Vector3(0, 0.7, 0)).normalized()
		# Triangles wind clockwise as seen from outside.
		add.call(tip, inner, Vector3.UP)
		add.call(mids[i], middle, lean_i)
		add.call(mids[j], middle, lean_j)
		add.call(mids[i], middle, lean_i)
		add.call(ends[i], outer, lean_i)
		add.call(ends[j], outer, lean_j)
		add.call(mids[i], middle, lean_i)
		add.call(ends[j], outer, lean_j)
		add.call(mids[j], middle, lean_j)
		add.call(Vector3(0, -0.32, 0), under, Vector3.DOWN)
		add.call(ends[j], under, Vector3.DOWN)
		add.call(ends[i], under, Vector3.DOWN)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.95
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(paint)
	return tool.commit()

## A copy of a tree's mesh as it stands in the forest at night: the files are painted for
## daylight, so every surface is drawn darker; leaves that are cut out of a texture are cut
## with a hard edge (no blending, which a few hundred trees could not afford) and are seen
## from both sides.
func _night_tree(mesh: Mesh) -> Mesh:
	var own: Mesh = mesh.duplicate()
	for surface in range(own.get_surface_count()):
		var paint := own.surface_get_material(surface) as BaseMaterial3D
		if paint == null:
			continue
		paint = paint.duplicate() as BaseMaterial3D
		paint.albedo_color = Color(paint.albedo_color.r * TREE_TINT.r, paint.albedo_color.g * TREE_TINT.g, paint.albedo_color.b * TREE_TINT.b, paint.albedo_color.a)
		if paint.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			paint.alpha_scissor_threshold = 0.5
			paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		own.surface_set_material(surface, paint)
	return own

## Ground cover of the open ground, all of it dice of its own (so that nothing built after it
## moves): grass in clumps of crossed cards cut out of photographs (assets/foliage), tall at
## the forest's edge; ferns, small leafy bushes, weeds, clover and flowers of Poly Haven
## (CC0) by the buildings, fences, poles and under the trees; fallen leaves and dead
## branches under the trees. Paths and floors keep it off (grass_mask); the rain's wind
## moves it and it dwindles with distance (foliage.gdshader). Placement is in 31 m tiles of
## MultiMeshes, so that what is behind the viewer or far away is not drawn.
func _build_grass() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7311
	var patches := FastNoiseLite.new()
	patches.seed = 31
	patches.frequency = 0.045
	patches.fractal_octaves = 2
	var dryness := FastNoiseLite.new()
	dryness.seed = 77
	dryness.frequency = 0.03
	var solid := _foliage_solids()
	_grass_clumps(dice, patches, dryness)
	_foliage_plants(dice, solid, patches)
	_ground_litter(dice, solid)

## How far a point lies outside the yard (0 inside it).
func _yard_distance(point: Vector2) -> float:
	var dx := maxf(maxf(YARD.position.x - point.x, point.x - YARD.end.x), 0.0)
	var dz := maxf(maxf(YARD.position.y - point.y, point.y - YARD.end.y), 0.0)
	return Vector2(dx, dz).length()

## True where ground cover may stand: inside the grass' area and off every path and floor.
func _foliage_free(point: Vector2, strict: bool) -> bool:
	var x := int(floor((point.x - GRASS_ORIGIN.x) * 2.0))
	var z := int(floor((point.y - GRASS_ORIGIN.y) * 2.0))
	if x < 0 or z < 0 or x >= GRASS_CELLS or z >= GRASS_CELLS:
		return false
	var value := grass_mask[z * GRASS_CELLS + x]
	return value == 0 or (not strict and value == 1)

## The ground a plant must not grow through: every obstacle on the ground floor, as cells of
## the grass' mask.
func _foliage_solids() -> PackedByteArray:
	var cells := PackedByteArray()
	cells.resize(GRASS_CELLS * GRASS_CELLS)
	for rect in obstacles[0]:
		var r: Rect2 = rect
		var x0 := clampi(int(floor((r.position.x - GRASS_ORIGIN.x) * 2.0)), 0, GRASS_CELLS - 1)
		var x1 := clampi(int(floor((r.end.x - GRASS_ORIGIN.x) * 2.0)), 0, GRASS_CELLS - 1)
		var z0 := clampi(int(floor((r.position.y - GRASS_ORIGIN.y) * 2.0)), 0, GRASS_CELLS - 1)
		var z1 := clampi(int(floor((r.end.y - GRASS_ORIGIN.y) * 2.0)), 0, GRASS_CELLS - 1)
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				cells[z * GRASS_CELLS + x] = 1
	return cells

func _foliage_solid(solid: PackedByteArray, point: Vector2) -> bool:
	var x := int(floor((point.x - GRASS_ORIGIN.x) * 2.0))
	var z := int(floor((point.y - GRASS_ORIGIN.y) * 2.0))
	if x < 0 or z < 0 or x >= GRASS_CELLS or z >= GRASS_CELLS:
		return true
	return solid[z * GRASS_CELLS + x] != 0

## Three cards of 0.7 x 1 m crossed at 60 degrees (the low growth has two, crossed square),
## each in rows so that a blade bends along its whole length. Their picture is a column of the grass atlas (see the shader).
func _grass_clump_mesh(cards: int = 3, rows: int = 3) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for card in range(cards):
		var turn := PI * card / cards
		var across := Vector3(cos(turn), 0, sin(turn)) * 0.35
		var base := vertices.size()
		for row in range(rows + 1):
			var t := float(row) / rows
			for side in [-1.0, 1.0]:
				vertices.append(across * side + Vector3(0, t, 0))
				normals.append(Vector3.UP)
				uvs.append(Vector2(0.5 + side * 0.5, 1.0 - t))
		for row in range(rows):
			var a := base + row * 2
			indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var clump := ArrayMesh.new()
	clump.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	clump.custom_aabb = AABB(Vector3(-0.7, 0, -0.7), Vector3(1.4, 1.3, 1.4))
	return clump

func _foliage_paint(texture: String, columns: float, params: Dictionary) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://scripts/foliage.gdshader")
	wind_materials.append(paint)
	paint.set_shader_parameter("cutout", load(texture))
	paint.set_shader_parameter("columns", columns)
	for key in params:
		paint.set_shader_parameter(key, params[key])
	return paint

## Sets the places of one kind of ground cover ([transform, custom data] each) into
## MultiMeshes of `tile` metres, which are drawn out to `reach` metres.
func _foliage_commit(label: String, mesh: Mesh, paint: Material, places: Array, tile: float, reach: float) -> void:
	var tiles: Dictionary = {}
	for place in places:
		var at: Vector3 = (place[0] as Transform3D).origin
		var key := Vector2i(floori((at.x - GRASS_ORIGIN.x) / tile), floori((at.z - GRASS_ORIGIN.y) / tile))
		if not tiles.has(key):
			tiles[key] = []
		(tiles[key] as Array).append(place)
	for key in tiles:
		var group: Array = tiles[key]
		var centre := Vector3(GRASS_ORIGIN.x + (key.x + 0.5) * tile, 0, GRASS_ORIGIN.y + (key.y + 0.5) * tile)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = mesh
		many.instance_count = group.size()
		for i in range(group.size()):
			var at: Transform3D = group[i][0]
			at.origin -= centre
			many.set_instance_transform(i, at)
			many.set_instance_custom_data(i, group[i][1])
		var instance := MultiMeshInstance3D.new()
		instance.name = "%s_%d_%d" % [label, key.x, key.y]
		instance.multimesh = many
		instance.material_override = paint
		instance.position = centre
		instance.extra_cull_margin = 1.5
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.visibility_range_end = reach
		add_child(instance)

## One clump of grass at `point`, or null. `edge`: at the forest's edge, where it is tall.
func _grass_clump_at(point: Vector2, dice: RandomNumberGenerator, patches: FastNoiseLite, dryness: FastNoiseLite, edge: bool, small: bool = false) -> Variant:
	if not _foliage_free(point, false):
		return null
	var masked := grass_mask[int(floor((point.y - GRASS_ORIGIN.y) * 2.0)) * GRASS_CELLS + int(floor((point.x - GRASS_ORIGIN.x) * 2.0))]
	if masked == 1 and dice.randf() < 0.93:
		return null
	var out := _yard_distance(point)
	var lush := patches.get_noise_2d(point.x, point.y) * 0.5 + 0.5
	var keep := lerpf(0.6, 1.0, lush)
	if out > 0.0:
		keep *= lerpf(0.9, 0.35, clampf(out / 18.0, 0.0, 1.0))
	if dice.randf() > keep:
		return null
	var dry := clampf((dryness.get_noise_2d(point.x, point.y) * 0.5 + 0.5 - 0.5) / 0.25, 0.0, 1.0)
	var column := 0
	var roll := dice.randf()
	var tall_chance := 0.1 + (0.55 if (edge or out > 0.0 and out < 9.0) else 0.0)
	if roll < tall_chance:
		column = 2
	elif dice.randf() < dry * 0.9:
		column = 3
	elif dice.randf() > lush:
		column = 1
	var grow := dice.randf_range(0.55, 1.15)
	if small:
		# The low growth between the clumps, near enough to be seen.
		column = 3 if column == 3 else (column & 1)
		grow = dice.randf_range(0.26, 0.5)
	match column:
		2:
			grow *= 1.2
		3:
			grow *= 0.9
	if small:
		pass
	elif edge or out > 0.0 and out < 9.0:
		grow *= 1.3
	elif YARD.has_point(point):
		grow *= 0.85
	var thick := dice.randf_range(0.8, 1.3)
	var tint := dice.randf()
	var straw := dry * 0.5 if column < 2 else 0.0
	var turn := Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(thick * grow ** 0.5, grow, thick * grow ** 0.5))
	return [Transform3D(turn, Vector3(point.x, 0, point.y)), Color((column + 0.5) / 4.0, tint, straw, dice.randf())]

func _grass_clumps(dice: RandomNumberGenerator, patches: FastNoiseLite, dryness: FastNoiseLite) -> void:
	var places: Array = []
	var tiles := 8
	var tile_size := GRASS_CELLS * 0.5 / tiles
	for tile_z in range(tiles):
		for tile_x in range(tiles):
			var origin := GRASS_ORIGIN + Vector2(tile_x, tile_z) * tile_size
			for i in range(900):
				var point := origin + Vector2(dice.randf(), dice.randf()) * tile_size
				var place: Variant = _grass_clump_at(point, dice, patches, dryness, false)
				if place != null:
					places.append(place)
	var low: Array = []
	for tile_z in range(tiles):
		for tile_x in range(tiles):
			var origin := GRASS_ORIGIN + Vector2(tile_x, tile_z) * tile_size
			for i in range(1500):
				var point := origin + Vector2(dice.randf(), dice.randf()) * tile_size
				var place: Variant = _grass_clump_at(point, dice, patches, dryness, false, true)
				if place != null:
					low.append(place)
	var low_paint := _foliage_paint("res://assets/foliage/grass_cards.png", 4.0, {"blades": 1.0, "height": 1.0, "sway": 0.12, "fade_near": 20.0, "fade_far": 30.0, "root_dark": 0.4, "gloss": 0.5})
	_foliage_commit("LowGrass", _grass_clump_mesh(2, 2), low_paint, low, GRASS_CELLS * 0.5 / 8.0, 32.0)
	# Along the edge of the forest the grass grows thick and high.
	var area := Rect2(GRASS_ORIGIN, Vector2.ONE * GRASS_CELLS * 0.5)
	var band := YARD.grow(9.0)
	for i in range(int(band.get_area() - YARD.get_area()) * 2):
		var point := band.position + Vector2(dice.randf(), dice.randf()) * band.size
		if YARD.has_point(point) or not area.has_point(point):
			continue
		var place: Variant = _grass_clump_at(point, dice, patches, dryness, true)
		if place != null:
			places.append(place)
	var paint := _foliage_paint("res://assets/foliage/grass_cards.png", 4.0, {"blades": 1.0, "height": 1.0, "sway": 0.16, "fade_near": 34.0, "fade_far": 54.0, "root_dark": 0.4, "gloss": 0.5})
	_foliage_commit("Grass", _grass_clump_mesh(), paint, places, GRASS_CELLS * 0.5 / 8.0, 56.0)
	grass_clumps = places.size()

## The meshes of a Poly Haven plant by their names in its file.
func _foliage_parts(id: String, names: Array) -> Array:
	var scene: Node = (load("res://assets/models/polyhaven/%s/%s_1k.gltf" % [id, id]) as PackedScene).instantiate()
	var found: Array = []
	for name in names:
		var part := scene.find_child(name, true, false) as MeshInstance3D
		found.append(part.mesh if part != null else null)
	scene.free()
	return found

func _foliage_plants(dice: RandomNumberGenerator, solid: PackedByteArray, patches: FastNoiseLite) -> void:
	# kind: [file, parts, size range, how high it is (for the wind), reach, wind]
	var kinds := {
		"fern": ["fern_02", ["fern_02_a", "fern_02_d", "fern_02_a", "fern_02_d", "fern_02_b", "fern_02_c"], Vector2(1.5, 2.6), 0.45, 48.0, 0.07],
		"weed": ["weed_plant_02", ["weed_plant_02_a_LOD0", "weed_plant_02_b_LOD0", "weed_plant_02_c_LOD0", "weed_plant_02_d_LOD0", "weed_plant_02_e_LOD0"], Vector2(2.4, 4.0), 0.06, 34.0, 0.02],
		"sapling": ["shrub_03", ["shrub_03_a", "shrub_03_b", "shrub_03_c", "shrub_03_d"], Vector2(1.5, 2.8), 0.4, 46.0, 0.08],
		"bush": ["shrub_02", ["shrub_02_a", "shrub_02_b", "shrub_02_d"], Vector2(0.75, 1.25), 1.1, 62.0, 0.03],
		"clover": ["celandine_01", ["celandine_01_a_LOD0", "celandine_01_b_LOD0", "celandine_01_e_LOD0"], Vector2(2.2, 3.6), 0.15, 30.0, 0.02],
		"dandelion": ["dandelion_01", ["dandelion_01_c_LOD0", "dandelion_01_d_LOD0", "dandelion_01_e_LOD0"], Vector2(2.8, 4.2), 0.1, 28.0, 0.03],
		"sorrel": ["shrub_sorrel_01", ["shrub_sorrel_01_b", "shrub_sorrel_01_d", "shrub_sorrel_01_a"], Vector2(3.0, 5.0), 0.06, 28.0, 0.04]
	}
	var store: Dictionary = {}
	var put := func(kind: String, point: Vector2, shade: float = 1.0) -> void:
		if not _foliage_free(point, true) or _foliage_solid(solid, point):
			return
		var spec: Array = kinds[kind]
		var parts: Array = spec[1]
		var which := dice.randi() % parts.size()
		var size: float = dice.randf_range((spec[2] as Vector2).x, (spec[2] as Vector2).y)
		var turn := Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * size)
		if kind != "bush":
			turn = Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_euler(Vector3(dice.randf_range(-0.12, 0.12), 0, dice.randf_range(-0.12, 0.12))).scaled(Vector3.ONE * size)
		var key := "%s:%d" % [kind, which]
		if not store.has(key):
			store[key] = []
		var dry := clampf((patches.get_noise_2d(point.y * 1.3, point.x * 1.3) - 0.3) * 1.2, 0.0, 0.5) if kind != "fern" else 0.0
		(store[key] as Array).append([Transform3D(turn, Vector3(point.x, 0, point.y)), Color(0.0, dice.randf() * shade, dry, dice.randf())])
	var area := Rect2(GRASS_ORIGIN, Vector2.ONE * GRASS_CELLS * 0.5)
	# Round every tree: ferns and a few saplings, sorrel in the light of its crown.
	var trees: Array[Vector3] = forest_trees.duplicate()
	for tree in yard_trees:
		trees.append(tree[0])
	for tree in trees:
		var at := Vector2(tree.x, tree.z)
		if not area.grow(6.0).has_point(at):
			continue
		for i in range(dice.randi_range(1, 4)):
			var angle := dice.randf() * TAU
			put.call("fern", at + Vector2(cos(angle), sin(angle)) * dice.randf_range(1.3, 4.2))
		if dice.randf() < 0.45:
			var angle := dice.randf() * TAU
			put.call("sapling", at + Vector2(cos(angle), sin(angle)) * dice.randf_range(2.0, 5.0))
	# Along the walls of the buildings: weeds, saplings, clover, now and then a bush.
	for house in [Rect2(-13.3, -9.3, 26.6, 18.6), BARN, GARAGE, GUEST, SHED]:
		var ring: Rect2 = (house as Rect2).grow(0.9)
		var length := (ring.size.x + ring.size.y) * 2.0
		var step := 0.55
		var walked := 0.0
		while walked < length:
			var along := walked
			var point := ring.position
			if along < ring.size.x:
				point += Vector2(along, 0)
			elif along < ring.size.x + ring.size.y:
				point += Vector2(ring.size.x, along - ring.size.x)
			elif along < ring.size.x * 2.0 + ring.size.y:
				point += Vector2(ring.size.x - (along - ring.size.x - ring.size.y), ring.size.y)
			else:
				point += Vector2(0, ring.size.y - (along - ring.size.x * 2.0 - ring.size.y))
			point += Vector2(dice.randf_range(-0.4, 0.4), dice.randf_range(-0.4, 0.4))
			var roll := dice.randf()
			if roll < 0.2:
				put.call("sapling", point)
			elif roll < 0.4:
				put.call("weed", point)
			elif roll < 0.6:
				for k in range(3):
					put.call("clover", point + Vector2(dice.randf_range(-0.45, 0.45), dice.randf_range(-0.45, 0.45)))
			elif roll < 0.67:
				put.call("fern", point)
			elif roll < 0.7:
				put.call("bush", point + Vector2(dice.randf_range(-0.5, 0.5), dice.randf_range(-0.5, 0.5)))
			walked += step * dice.randf_range(0.7, 1.6)
	# Along fences and at the poles.
	for line in fence_lines:
		var from: Vector2 = line[0]
		var to: Vector2 = line[1]
		var along := (to - from).normalized()
		var side := Vector2(-along.y, along.x)
		var length := from.distance_to(to)
		var walked := 0.0
		while walked < length:
			var point := from + along * walked + side * dice.randf_range(-0.9, 0.9)
			var roll := dice.randf()
			if roll < 0.3:
				put.call("weed", point)
			elif roll < 0.55:
				put.call("sapling", point)
			elif roll < 0.8:
				for k in range(3):
					put.call("clover", point + Vector2(dice.randf_range(-0.4, 0.4), dice.randf_range(-0.4, 0.4)))
			else:
				put.call("sorrel", point)
			walked += dice.randf_range(0.5, 1.4)
	for pole in pole_spots:
		for i in range(5):
			var angle := dice.randf() * TAU
			var point := Vector2(pole.x, pole.z) + Vector2(cos(angle), sin(angle)) * dice.randf_range(0.4, 1.2)
			put.call("weed" if i % 2 == 0 else "sapling", point)
	# The forest's edge: saplings, ferns and bushes in the tall grass.
	var band := YARD.grow(14.0)
	var strip_area := band.get_area() - YARD.get_area()
	for i in range(int(strip_area * 0.05)):
		var point := band.position + Vector2(dice.randf(), dice.randf()) * band.size
		if YARD.has_point(point):
			continue
		put.call("sapling" if dice.randf() < 0.55 else "fern", point)
	var bushes := 0
	var spots: Array[Vector2] = []
	for i in range(400):
		if bushes >= 34:
			break
		var point := band.position + Vector2(dice.randf(), dice.randf()) * band.size
		var out := _yard_distance(point)
		if out < 0.5 or out > 12.0:
			continue
		var crowded := false
		for other in spots:
			if other.distance_to(point) < 7.0:
				crowded = true
		if crowded:
			continue
		spots.append(point)
		bushes += 1
		put.call("bush", point)
	# Over the yard itself: weeds, patches of clover, flowers and sorrel.
	for i in range(420):
		var point := YARD.position + Vector2(dice.randf(), dice.randf()) * YARD.size
		put.call("weed", point, 0.8)
	for i in range(70):
		var centre := YARD.position + Vector2(dice.randf(), dice.randf()) * YARD.size
		var kind: String = ["clover", "clover", "sorrel", "dandelion"][dice.randi() % 4]
		for k in range(dice.randi_range(3, 8)):
			put.call(kind, centre + Vector2(dice.randf_range(-1.2, 1.2), dice.randf_range(-1.2, 1.2)))
	for key in store:
		var kind := String(key).get_slice(":", 0)
		var which := int(String(key).get_slice(":", 1))
		var spec: Array = kinds[kind]
		var mesh: Mesh = _foliage_parts(spec[0], [(spec[1] as Array)[which]])[0]
		if mesh == null:
			continue
		var folder := "res://assets/models/polyhaven/%s/textures/%s_cutout_1k.png" % [spec[0], spec[0]]
		var paint := _foliage_paint(folder, 1.0, {"blades": 0.0, "height": float(spec[3]), "sway": float(spec[5]) / float(spec[3]) * 0.5, "fade_near": float(spec[4]) - 18.0, "fade_far": float(spec[4]), "root_dark": 0.55, "gloss": 0.4})
		_foliage_commit("Plants_" + String(key).replace(":", "_"), mesh, paint, store[key], 31.0, float(spec[4]) + 2.0)
		foliage_plants += (store[key] as Array).size()
	_dead_branches(dice, solid, trees)

## Dead branches lie under the trees and along the forest's edge.
func _dead_branches(dice: RandomNumberGenerator, solid: PackedByteArray, trees: Array[Vector3]) -> void:
	var names := ["dry_branches_medium_01_a", "dry_branches_medium_01_b", "dry_branches_medium_01_c"]
	var meshes := _foliage_parts("dry_branches_medium_01", names)
	var folder := "res://assets/models/polyhaven/dry_branches_medium_01/textures/dry_branches_medium_01_%s_1k.%s"
	var bark := StandardMaterial3D.new()
	bark.albedo_texture = load(folder % ["diff", "jpg"])
	bark.albedo_color = Color(0.5, 0.46, 0.42)
	bark.normal_enabled = true
	bark.normal_texture = load(folder % ["nor_gl", "jpg"])
	bark.roughness = 0.75
	bark.cull_mode = BaseMaterial3D.CULL_DISABLED
	var area := Rect2(GRASS_ORIGIN, Vector2.ONE * GRASS_CELLS * 0.5)
	var store: Array = [[], [], []]
	for tree in trees:
		var at := Vector2(tree.x, tree.z)
		if not area.has_point(at):
			continue
		for i in range(dice.randi_range(1, 3)):
			var angle := dice.randf() * TAU
			var point := at + Vector2(cos(angle), sin(angle)) * dice.randf_range(1.0, 5.0)
			if not _foliage_free(point, true) or _foliage_solid(solid, point):
				continue
			var size := dice.randf_range(0.7, 1.5)
			var lie := Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_euler(Vector3(dice.randf_range(-0.06, 0.06), 0, dice.randf_range(-0.06, 0.06))).scaled(Vector3.ONE * size)
			(store[dice.randi() % 3] as Array).append([Transform3D(lie, Vector3(point.x, 0.07 * size, point.y)), Color(0, 0, 0, 0)])
	for i in range(3):
		if meshes[i] != null and not (store[i] as Array).is_empty():
			_foliage_commit("Branches_%d" % i, meshes[i], bark, store[i], 31.0, 40.0)

## Fallen leaves in patches under the trees, along the walls of the buildings and here and
## there in the forest's edge.
func _ground_litter(dice: RandomNumberGenerator, solid: PackedByteArray) -> void:
	var square := PlaneMesh.new()
	square.size = Vector2.ONE
	var paint := ShaderMaterial.new()
	paint.shader = load("res://scripts/litter.gdshader")
	paint.set_shader_parameter("litter", load("res://assets/foliage/leaf_litter.png"))
	var places: Array = []
	var area := Rect2(GRASS_ORIGIN, Vector2.ONE * GRASS_CELLS * 0.5)
	var lay := func(point: Vector2, size: float) -> void:
		if not _foliage_free(point, true):
			return
		var turn := Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(size, 1.0, size))
		places.append([Transform3D(turn, Vector3(point.x, 0.02, point.y)), Color(dice.randf(), dice.randf(), dice.randf(), 0.0)])
	var trees: Array[Vector3] = forest_trees.duplicate()
	for tree in yard_trees:
		trees.append(tree[0])
	for tree in trees:
		var at := Vector2(tree.x, tree.z)
		if not area.has_point(at):
			continue
		for i in range(7):
			var angle := dice.randf() * TAU
			lay.call(at + Vector2(cos(angle), sin(angle)) * dice.randf_range(0.4, 4.5) * dice.randf_range(0.6, 1.0), dice.randf_range(1.5, 2.8))
	for i in range(360):
		lay.call(YARD.grow(14.0).position + Vector2(dice.randf(), dice.randf()) * YARD.grow(14.0).size, dice.randf_range(1.2, 2.2))
	for house in [Rect2(-13.3, -9.3, 26.6, 18.6), BARN, GARAGE, GUEST, SHED]:
		var ring: Rect2 = (house as Rect2).grow(0.7)
		for i in range(int(ring.size.x + ring.size.y) * 2):
			var side := dice.randi() % 4
			var point := ring.position
			match side:
				0:
					point += Vector2(dice.randf() * ring.size.x, 0)
				1:
					point += Vector2(dice.randf() * ring.size.x, ring.size.y)
				2:
					point += Vector2(0, dice.randf() * ring.size.y)
				_:
					point += Vector2(ring.size.x, dice.randf() * ring.size.y)
			lay.call(point + Vector2(dice.randf_range(-0.5, 0.5), dice.randf_range(-0.5, 0.5)), dice.randf_range(0.8, 1.6))
	if places.is_empty():
		return
	_foliage_commit("Litter", square, paint, places, 31.0, 46.0)

## Banks of gas beyond the fence mark the edge of the survivable area: the same pale haze
## as the gas in the yard, only thicker, so that the edge can be made out.
func _build_gas() -> void:
	var gas := GasField.haze(0.3, 0.22, false)
	gas.set_shader_parameter("amount", 1.0)
	var safe := YARD.grow(GAS_MARGIN)
	var bands := [
		[Vector3(safe.get_center().x, 2.5, safe.position.y - 7.0), Vector3(safe.size.x + 28.0, 6, 14)],
		[Vector3(safe.get_center().x, 2.5, safe.end.y + 7.0), Vector3(safe.size.x + 28.0, 6, 14)],
		[Vector3(safe.position.x - 7.0, 2.5, safe.get_center().y), Vector3(14, 6, safe.size.y)],
		[Vector3(safe.end.x + 7.0, 2.5, safe.get_center().y), Vector3(14, 6, safe.size.y)]
	]
	for band in bands:
		var volume := FogVolume.new()
		volume.name = "ToxicGas"
		volume.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		volume.size = band[1]
		volume.position = band[0]
		volume.material = gas
		add_child(volume)

func _build_weather() -> void:
	# (v0.91) RainFx: lit streaks of their own lengths, a far layer for depth, splashes and
	# rings where the drops hit (roofs, the yard, the zombies), veils of spray in the open.
	# The drops move in 60 steps a second. With the usual 30, each sinks up to a metre and
	# a half into a roof before it is taken away, and shows as a streak under the ceiling.
	rain = RainFx.make({"name": "Rain", "amount": 3000, "lifetime": 0.85, "half": 17.0, "speed": [16.0, 20.0],
		"gravity": 5.0, "fall": Vector3(0.1, -1, 0.04), "width": 0.011, "length": 0.45, "colour": Color(0.64, 0.72, 0.84, 0.2),
		"glow": 1.1, "far_amount": 800, "splash_amount": 1300, "mist_amount": 22, "mist_colour": Color(0.5, 0.56, 0.66, 0.05),
		"ground_y": 0.0, "top": 15.0, "fixed_fps": 60})
	rain.position = Vector3(0, 13, 0)
	add_child(rain)
	# Roofs stop the rain. A drop is taken away up to two steps of the particles after it
	# has entered one of these boxes (see fixed_fps above), so the two over the bunker
	# reach a metre above its low ceilings. The last two keep the basement dry: a flat one
	# on the ground over the foot of the tunnel stairs (seen from the bunker), and one in
	# the earth around everything else. (Twelve boxes work as well as eight did: counted
	# with red rain, the old buildings let through just as little with either number.)
	var covers := [
		[Vector3(0, 3.3, 0), Vector3(27.6, 6.6, 19.8)], [Vector3(0, 8.6, 0), Vector3(27.6, 4.2, 10.4)],
		[Vector3(0, 1.6, 10.6), Vector3(14.8, 3.2, 3.0)],
		[Vector3(29, 2.5, -20), Vector3(13.2, 5.0, 17.2)], [Vector3(29, 6.5, -20), Vector3(9.0, 3.0, 17.2)],
		[Vector3(-31, 1.7, -22.4), Vector3(10.6, 3.4, 8.0)], [Vector3(-30, 1.9, 23.25), Vector3(9.0, 3.8, 7.6)],
		[Vector3(27.25, 1.3, 23.8), Vector3(5.1, 2.6, 4.5)],
		[Vector3(-6.9, 1.925, -30.0), Vector3(5.5, 3.95, 3.5)], [Vector3(-2.8, 1.2, -30.0), Vector3(3.1, 2.4, 3.1)],
		[Vector3(-0.05, 0.0, -29.55), Vector3(2.5, 0.9, 3.3)], [Vector3(-2.6, -2.05, -19.0), Vector3(22.0, 3.3, 25.0)]
	]
	for cover in covers:
		var shelter := GPUParticlesCollisionBox3D.new()
		shelter.position = cover[0]
		shelter.size = cover[1]
		add_child(shelter)

# ---------------------------------------------------------------- runtime

func is_toxic(pos: Vector3) -> bool:
	var flat := Vector2(pos.x, pos.z)
	if not YARD.grow(GAS_MARGIN).has_point(flat):
		return true
	if gas_zone == "lab":
		return pos.y < CELLAR * 0.5 and LAB.has_point(flat)
	return gas_zone != "" and (GAS_ZONES[gas_zone].rect as Rect2).has_point(flat) and not is_indoors(pos)

## Lets gas drift across one side of the yard, or clears it again with "".
func set_gas(zone: String) -> void:
	gas_zone = zone if zone == "lab" or GAS_ZONES.has(zone) else ""
	if gas_cloud == null:
		var gas := GasField.haze(0.2, 0.15, false)
		gas.set_shader_parameter("amount", 1.0)
		gas_cloud = FogVolume.new()
		gas_cloud.name = "DriftingGas"
		gas_cloud.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		gas_cloud.material = gas
		add_child(gas_cloud)
	gas_cloud.visible = gas_zone != ""
	if gas_zone == "lab":
		gas_cloud.size = Vector3(LAB.size.x, 3.2, LAB.size.y)
		gas_cloud.position = Vector3(LAB.get_center().x, CELLAR + 1.5, LAB.get_center().y)
	elif gas_zone != "":
		# The cloud lies on the ground and does not reach into it: the basement stays clear.
		var area: Rect2 = GAS_ZONES[gas_zone].rect
		gas_cloud.size = Vector3(area.size.x, 3.6, area.size.y)
		gas_cloud.position = Vector3(area.get_center().x, 1.55, area.get_center().y)

## True inside any building, on any storey, in the bunker and everywhere in the basement.
func is_indoors(pos: Vector3) -> bool:
	if pos.y < CELLAR * 0.5:
		return true
	if absf(pos.x) < HX and absf(pos.z) < HZ:
		return true
	var flat := Vector2(pos.x, pos.z)
	return BARN.has_point(flat) or GARAGE.has_point(flat) or GUEST.has_point(flat) or SHED.has_point(flat) or BUNKER.has_point(flat)

## Level a position belongs to: 0 is the ground, 1 the upper floor of the farmhouse
## including its balcony, 2 the basement (from half-way down its stairs).
func level_of(pos: Vector3) -> int:
	if pos.y < CELLAR * 0.5:
		return 2
	if pos.y > STOREY - 1.3 and pos.x > -HX - 0.6 and pos.x < 16.6 and absf(pos.z) < HZ + 0.6:
		return 1
	return 0

## Sets everything that depends on how far the viewer's eyes are below the ground (0 at
## the surface, 1 from 1.4 m down): the rain stops, the night's haze thins out, the pale
## blue light of the night sky gives way to a dim grey, and the hall of the laboratory
## is drawn.
## The light of day, for the test room: no fog, no rain, no storm, an even brightness and
## a sun - to look at things. Switched off, the night is back as it was.
const DAY_AMBIENT := Color(0.8, 0.84, 0.9)
const DAY_SKY := 1.0
const DAY_SKY_COLOUR := Color(0.3, 0.4, 0.55)
var daylight := false
var sun: DirectionalLight3D

func set_daylight(bright: bool) -> void:
	daylight = bright
	environment.fog_enabled = not bright
	environment.volumetric_fog_enabled = not bright
	# A plain pale sky instead of the night's.
	environment.background_mode = Environment.BG_COLOR if bright else Environment.BG_SKY
	environment.background_color = DAY_SKY_COLOUR
	if bright and sun == null:
		sun = DirectionalLight3D.new()
		sun.name = "Sun"
		sun.light_color = Color(1.0, 0.97, 0.9)
		sun.light_energy = 1.15
		sun.rotation_degrees = Vector3(-56, 34, 0)
		sun.shadow_enabled = true
		add_child(sun)
	if sun != null:
		sun.visible = bright
	_sink(below)

func _sink(depth: float) -> void:
	var surfaced := below <= 0.0 or depth <= 0.0
	below = depth
	rain.visible = below <= 0.0 and not daylight
	environment.fog_density = lerpf(0.024, 0.007, below)
	environment.volumetric_fog_density = lerpf(0.03, 0.012, below)
	environment.volumetric_fog_emission_energy = lerpf(1.0, 0.15, below)
	environment.ambient_light_color = DAY_AMBIENT if daylight else NIGHT_AMBIENT.lerp(CELLAR_AMBIENT, below)
	environment.ambient_light_energy = lerpf(0.95, 0.7, below) if daylight else lerpf(NIGHT_AMBIENT_ENERGY, 0.18, below)
	if surfaced:
		_show_hall()

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	clock += delta
	# The generator stutters now and then: every wired lamp dips together.
	brownout_wait -= delta
	if brownout_wait <= 0:
		brownout_wait = random.randf_range(22, 55)
		brownout_left = random.randf_range(0.25, 1.1)
	brownout_left = maxf(0, brownout_left - delta)
	for entry in flickers:
		var light: Light3D = entry.light
		var wobble := flicker_noise.get_noise_1d(clock * 9.0 + float(entry.offset))
		var energy: float = float(entry.energy) * (1.0 + wobble * float(entry.amount))
		if entry.wired and brownout_left > 0:
			energy *= 0.12 + 0.5 * absf(flicker_noise.get_noise_1d(clock * 40.0))
		if entry.wired and not powered:
			energy = 0.0
		light.light_energy = energy
	# How far the viewer's eyes are below the ground: nothing of the weather reaches down
	# there. The rain stops, lightning is not seen, and the night's haze thins out.
	var viewer := get_viewport().get_camera_3d()
	var depth := 0.0
	if viewer != null:
		depth = clampf((-0.3 - viewer.global_position.y) / 1.4, 0.0, 1.0)
	if depth != below:
		_sink(depth)
	if beacon_on:
		# Two short flashes, then a pause.
		var beat := fmod(clock, 1.6)
		var flash := 1.0 if beat < 0.12 or (beat > 0.28 and beat < 0.4) else 0.12
		beacon_light.light_energy = 4.0 * flash
		(beacon_lamp.material_override as StandardMaterial3D).emission_energy_multiplier = 0.6 + 7.0 * flash
	if night_cycle != null:
		night_cycle.advance(delta, viewer)
		if viewer != null:
			rain.position = Vector3(viewer.global_position.x, 13, viewer.global_position.z)
		return
	# Distant lightning.
	storm_left -= delta
	if storm_left <= 0 and daylight:
		storm_left = 5.0
	if storm_left <= 0:
		storm_left = random.randf_range(16, 42)
		flash_left = random.randf_range(0.35, 0.7)
		thunder.emit(random.randf_range(0.6, 2.8))
	if flash_left > 0:
		flash_left -= delta
	if flash_left > 0 and below <= 0.0:
		var strike := 1.0 if fmod(flash_left * 13.0, 1.0) > 0.45 else 0.15
		moon.light_energy = MOONLIGHT + 1.6 * strike * minf(1.0, flash_left * 6.0)
		environment.background_energy_multiplier = 1.0 + 9.0 * strike
	else:
		moon.light_energy = MOONLIGHT
		environment.background_energy_multiplier = DAY_SKY if daylight else 1.0
	if viewer != null:
		rain.position = Vector3(viewer.global_position.x, 13, viewer.global_position.z)

# ---------------------------------------------------------------- navigation

func _grid(region: Rect2i) -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	grid.region = region
	grid.cell_size = Vector2(CELL, CELL)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	return grid

## Marks every cell whose centre lies inside `rect`.
func _fill(grid: AStarGrid2D, rect: Rect2, solid: bool) -> void:
	var region := grid.region
	var first := Vector2i(maxi(ceili(rect.position.x / CELL - 0.001), region.position.x), maxi(ceili(rect.position.y / CELL - 0.001), region.position.y))
	var last := Vector2i(mini(floori(rect.end.x / CELL + 0.001), region.end.x - 1), mini(floori(rect.end.y / CELL + 0.001), region.end.y - 1))
	if last.x >= first.x and last.y >= first.y:
		grid.fill_solid_region(Rect2i(first, last - first + Vector2i.ONE), solid)

func _build_navigation() -> void:
	var ground := _grid(GROUND_REGION)
	var upper := _grid(UPPER_REGION)
	var cellar := _grid(CELLAR_REGION)
	# Upstairs only the floor of the house and of the balcony can be walked on.
	upper.fill_solid_region(UPPER_REGION, true)
	_fill(upper, Rect2(-HX, -HZ, HX * 2, HZ * 2), false)
	_fill(upper, BALCONY, false)
	_fill(upper, HALL_VOID.grow(-0.01), true)
	_fill(upper, STAIRWELL.grow(-0.01), true)
	# In the basement only its rooms and passages, each kept clear of its walls.
	cellar.fill_solid_region(CELLAR_REGION, true)
	for room in CELLAR_ROOMS:
		_fill(cellar, (room as Rect2).grow(-NAV_MARGIN), false)
	for obstacle in obstacles[0]:
		_fill(ground, obstacle, true)
	for obstacle in obstacles[1]:
		_fill(upper, obstacle, true)
	for obstacle in obstacles[2]:
		_fill(cellar, obstacle, true)
	# A flight is entered at its foot and its head only, never from the side. (The cellar
	# stairs lie under the floor of the house and are in nobody's way up there.)
	for stair in stairs:
		if stair.pit:
			_fill(ground, (stair.rect as Rect2).grow(NAV_MARGIN), true)
	_close_islands(ground, HUBS[0])
	_close_islands(upper, HUBS[1])
	_close_islands(cellar, HUBS[2])
	navigation = [ground, upper, cellar]
	# The cells that are closed together with each area. In the basement everything that
	# is neither the containment room nor the tunnel belongs to "cellar".
	for area in AREAS:
		area_cells[area] = []
	var everywhere := Rect2(-200, -200, 400, 400)
	_claim_cells("upper", 1, everywhere)
	_claim_cells("wing", 0, WING_AREA)
	_claim_cells("tunnel", 0, BUNKER_AREA)
	_claim_cells("lab_room", 2, LAB_ROOM_AREA)
	_claim_cells("tunnel", 2, TUNNEL_AREA)
	_claim_cells("cellar", 2, everywhere)

## Hands the free cells of a level inside `rect` to an area, unless another area has them.
func _claim_cells(area: String, level: int, rect: Rect2) -> void:
	var grid := navigation[level]
	var region := grid.region
	var taken := {}
	for other in area_cells:
		for entry in area_cells[other]:
			if entry[0] == level:
				taken[entry[1]] = true
	for z in range(maxi(region.position.y, ceili(rect.position.y / CELL)), mini(region.end.y, floori(rect.end.y / CELL - 0.0001) + 1)):
		for x in range(maxi(region.position.x, ceili(rect.position.x / CELL)), mini(region.end.x, floori(rect.end.x / CELL - 0.0001) + 1)):
			var cell := Vector2i(x, z)
			if not grid.is_point_solid(cell) and not taken.has(cell):
				(area_cells[area] as Array).append([level, cell])

## Closes every free cell that cannot be reached from `hub`, so that no path ever
## starts or ends on a cut-off patch between obstacles.
func _close_islands(grid: AStarGrid2D, hub: Vector2i) -> void:
	var region := grid.region
	var width := region.size.x
	var total := width * region.size.y
	var state := PackedByteArray()
	state.resize(total)
	for index in range(total):
		if grid.is_point_solid(region.position + Vector2i(index % width, index / width)):
			state[index] = 2
	var queue := PackedInt32Array()
	queue.resize(total)
	var start := (hub.y - region.position.y) * width + hub.x - region.position.x
	queue[0] = start
	state[start] = 1
	var head := 0
	var tail := 1
	while head < tail:
		var index := queue[head]
		head += 1
		var x := index % width
		for next in [index - 1 if x > 0 else -1, index + 1 if x < width - 1 else -1, index - width, index + width]:
			if next >= 0 and next < total and state[next] == 0:
				state[next] = 1
				queue[tail] = next
				tail += 1
	for index in range(total):
		if state[index] == 0:
			grid.set_point_solid(region.position + Vector2i(index % width, index / width), true)

## True when nothing solid stands between a spot and the centre of a navigation cell.
func _reachable(pos: Vector3, cell: Vector2i, level: int) -> bool:
	if not is_inside_tree():
		return true
	var height := level_height(level) + 0.4
	var query := PhysicsRayQueryParameters3D.create(Vector3(pos.x, height, pos.z), Vector3(cell.x * CELL, height, cell.y * CELL), 1 | RAIL_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

## The free navigation cell closest to a position on the given level (-1: decide by height).
## A cell behind a wall or a railing is only taken when no other one is near. The cells of
## a closed area are not free, so this never leads into one.
func nearest_cell(pos: Vector3, level: int = -1) -> Vector2i:
	if level < 0:
		level = level_of(pos)
	var grid := navigation[level]
	var region := grid.region
	var cell := Vector2i(clampi(roundi(pos.x / CELL), region.position.x, region.end.x - 1), clampi(roundi(pos.z / CELL), region.position.y, region.end.y - 1))
	if not grid.is_point_solid(cell):
		return cell
	var hidden := cell
	var hidden_distance := INF
	for radius in range(1, 11):
		var best := cell
		var best_distance := INF
		for dx in range(-radius, radius + 1):
			for dz in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dz)) != radius:
					continue
				var nearby := cell + Vector2i(dx, dz)
				if not grid.is_in_boundsv(nearby) or grid.is_point_solid(nearby):
					continue
				var distance := Vector2(nearby.x * CELL - pos.x, nearby.y * CELL - pos.z).length_squared()
				if distance >= best_distance:
					continue
				if _reachable(pos, nearby, level):
					best_distance = distance
					best = nearby
				elif distance < hidden_distance:
					hidden_distance = distance
					hidden = nearby
		if best_distance < INF:
			return best
	if hidden_distance < INF:
		return hidden
	return HUBS[level]

## (v1.02) True where somebody stands shut in: no way leads off from there (the hollow beside
## a flight of stairs, for one). A horde that hunts him would queue up before the wall.
func walled_in(pos: Vector3) -> bool:
	if on_stairs(pos):
		return false
	var level := level_of(pos)
	return not _reachable(pos, nearest_cell(pos, level), level)

func _stair_height(stair: Dictionary, flat: Vector2) -> float:
	var foot: Vector3 = stair.foot
	var head: Vector3 = stair.head
	var run := Vector2(head.x - foot.x, head.z - foot.z)
	var t := clampf((flat - Vector2(foot.x, foot.z)).dot(run) / run.length_squared(), 0.0, 1.0)
	return lerpf(foot.y, head.y, t)

## True on a flight of stairs.
func on_stairs(pos: Vector3) -> bool:
	var flat := Vector2(pos.x, pos.z)
	for stair in stairs:
		if (stair.rect as Rect2).has_point(flat) and absf(pos.y - _stair_height(stair, flat)) < 0.9:
			return true
	return false

## Where a position is: on a flight of stairs (with the nearest point of its centre
## line) or on one of the levels (with the nearest free cell).
func _locate(pos: Vector3) -> Dictionary:
	var flat := Vector2(pos.x, pos.z)
	for i in range(stairs.size()):
		var stair: Dictionary = stairs[i]
		if (stair.rect as Rect2).has_point(flat) and absf(pos.y - _stair_height(stair, flat)) < 0.9:
			var samples: PackedVector3Array = stair.points
			var nearest := 0
			var gap := INF
			for k in range(samples.size()):
				var distance := Vector2(samples[k].x - pos.x, samples[k].z - pos.z).length_squared()
				if distance < gap:
					gap = distance
					nearest = k
			return {"stair": i, "index": nearest, "level": 0, "cell": Vector2i.ZERO}
	var level := level_of(pos)
	return {"stair": -1, "index": 0, "level": level, "cell": nearest_cell(pos, level)}

## True while the barrier of a flight's area stands: nobody gets on or off it at that end.
func _stair_shut(stair: Dictionary) -> bool:
	return bool(locked.get(stair.area, false)) or float(stair.get("bar", 0.0)) == INF

## Ways to leave (or reach) a located place: on a floor there is just its cell, on a
## flight one way down to the foot and one way up to the head, unless a barrier stands
## at that end.
func _approaches(place: Dictionary) -> Array:
	if place.stair < 0:
		return [{"level": place.level, "cell": place.cell, "cost": 0.0, "lead": PackedVector3Array()}]
	var stair: Dictionary = stairs[place.stair]
	var samples: PackedVector3Array = stair.points
	var shut := _stair_shut(stair)
	# (Boards across it: a way round of so many metres is taken rather than through them.)
	var bar := float(stair.get("bar", 0.0))
	var ways: Array = []
	if not (shut and stair.gate in ["foot", "both"]):
		var down := PackedVector3Array()
		for i in range(place.index, -1, -1):
			down.append(samples[i])
		ways.append({"level": stair.low, "cell": stair.bottom, "cost": down.size() * CELL + (bar if stair.gate in ["foot", "both"] else 0.0), "lead": down})
	if not (shut and stair.gate in ["head", "both"]):
		var up := PackedVector3Array()
		for i in range(place.index, samples.size()):
			up.append(samples[i])
		ways.append({"level": stair.high, "cell": stair.top, "cost": up.size() * CELL * 1.15 + (bar if stair.gate in ["head", "both"] else 0.0), "lead": up})
	return ways

## Chains of one or two flights that lead from one level to another, as lists of indices
## into `stairs`: the basement and the upper floor are linked over the ground floor.
func _routes(from_level: int, to_level: int) -> Array:
	var key := from_level * 3 + to_level
	if not route_cache.has(key):
		var found: Array = []
		for i in range(stairs.size()):
			var first: Dictionary = stairs[i]
			if first.low != from_level and first.high != from_level:
				continue
			var between: int = first.high if first.low == from_level else first.low
			if between == to_level:
				found.append([i])
				continue
			for k in range(stairs.size()):
				var second: Dictionary = stairs[k]
				if (second.low == between and second.high == to_level) or (second.high == between and second.low == to_level):
					found.append([i, k])
		route_cache[key] = found
	return route_cache[key]

func _grid_path(level: int, from: Vector2i, to: Vector2i) -> PackedVector3Array:
	var route := PackedVector3Array()
	var height := level_height(level)
	if from == to:
		route.append(Vector3(from.x * CELL, height, from.y * CELL))
		return route
	for point in navigation[level].get_point_path(from, to):
		route.append(Vector3(point.x, height, point.y))
	return route

func _length(route: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, route.size()):
		total += route[i - 1].distance_to(route[i])
	return total

## Shortest possible way between two cells, as a lower bound for a route.
func _gap(a: Vector2i, b: Vector2i) -> float:
	var dx := absi(a.x - b.x)
	var dz := absi(a.y - b.y)
	return (maxi(dx, dz) + mini(dx, dz) * 0.4142) * CELL

## Waypoints from one place to another, about half a metre apart; each carries the
## height of the floor it lies on (interpolated on stairs). Works between any two places
## on any of the three levels and takes whichever stairs make the shorter way. It is empty
## when there is no way: when either place lies in an area that is closed.
func path_between(from: Vector3, to: Vector3) -> PackedVector3Array:
	for place in [from, to]:
		var area := area_of(place)
		if area != "" and not bool(area_open.get(area, true)):
			return PackedVector3Array()
	var a := _locate(from)
	var b := _locate(to)
	if a.stair >= 0 and a.stair == b.stair:
		var samples: PackedVector3Array = stairs[a.stair].points
		var direct := PackedVector3Array()
		var step := 1 if b.index >= a.index else -1
		for i in range(a.index, b.index + step, step):
			direct.append(samples[i])
		return direct
	var best := PackedVector3Array()
	var best_cost := INF
	for start in _approaches(a):
		for goal in _approaches(b):
			var lead: PackedVector3Array = start.lead
			var tail: PackedVector3Array = (goal.lead as PackedVector3Array).duplicate()
			tail.reverse()
			var base: float = float(start.cost) + float(goal.cost)
			var start_cell: Vector2i = start.cell
			var goal_cell: Vector2i = goal.cell
			if start.level == goal.level:
				if base + _gap(start_cell, goal_cell) >= best_cost:
					continue
				var route := _grid_path(start.level, start_cell, goal_cell)
				if route.is_empty():
					continue
				var cost := base + _length(route)
				if cost < best_cost:
					best_cost = cost
					best = lead + route + tail
				continue
			# Different levels: try every chain of open flights, the most promising first.
			var options: Array = []
			for chain in _routes(start.level, goal.level):
				var bound := base
				var at := start_cell
				var level: int = start.level
				for index in chain:
					var stair: Dictionary = stairs[index]
					if _stair_shut(stair):
						bound = INF
						break
					var up: bool = stair.low == level
					bound += float(stair.length) + float(stair.get("bar", 0.0)) + _gap(at, stair.bottom if up else stair.top)
					at = stair.top if up else stair.bottom
					level = stair.high if up else stair.low
				if bound < INF:
					options.append([bound + _gap(at, goal_cell), chain])
			options.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
			for option in options:
				if float(option[0]) >= best_cost:
					break
				var route := lead.duplicate()
				var cost := base
				var at := start_cell
				var level: int = start.level
				for index in option[1]:
					var stair: Dictionary = stairs[index]
					var up: bool = stair.low == level
					var leg := _grid_path(level, at, stair.bottom if up else stair.top)
					cost += _length(leg) + float(stair.length) + float(stair.get("bar", 0.0))
					if leg.is_empty() or cost >= best_cost:
						cost = INF
						break
					var steps: PackedVector3Array = (stair.points as PackedVector3Array).duplicate()
					if not up:
						steps.reverse()
					route += leg + steps
					at = stair.top if up else stair.bottom
					level = stair.high if up else stair.low
				if cost == INF:
					continue
				var last := _grid_path(level, at, goal_cell)
				if last.is_empty():
					continue
				cost += _length(last)
				if cost < best_cost:
					best_cost = cost
					best = route + last + tail
	return best
