class_name HiveMap
extends HiveCore
## The map of the second mission. A villa in a walled park, where the helicopter sets the
## squad down; behind a mirror in its dining room a concrete stairwell leads down to a
## hidden railway station; a train runs from there to the terminal of a research facility
## deep under the ground - offices, a canteen, a central hall, laboratories, the plant
## rooms, a containment hall. (HiveCore has the machinery, HiveDirector runs the mission.)
##
## North is -z. The park and the villa lie around the origin on the floor `ground`, the
## station under them on `under`; the facility, 260 m further north, has the floors `deep`
## and `deck` (its galleries). Rooms are declared and furnished zone by zone; _compile
## then builds them.

## Walking height of the station and of the facility, and of the facility's galleries.
const UNDER := -9.6
const DECK := -5.4
## Height of the villa's rooms and of its eaves.
const STOREY_VILLA := 4.4
const EAVES := 9.6
const OCHRE := Color(0.82, 0.63, 0.36)
const TRIM := Color(0.9, 0.87, 0.8)
## How far the train travels: the terminal's car stands this far north of the station's.
const RIDE := Vector3(0, 0, -260)

var ground := 0
var upper := 0
var under := 0
var deep := 0
var deck := 0
## The simulation hall east of the terminal (TokyoHall), and the floor of its footbridge.
## Its middle: the lock in its west wall lies on the line of the passage from the terminal.
const TOKYO_AT := Vector3(142.0, UNDER, -333.4)
var tokyo_deck := 0
var tokyo: TokyoHall
## The reactor hall at the end of the night, its floor and that of its roof (BossArena).
var boss_arena: BossArena
var boss_level := -1
var boss_roof_level := -1
## The secret jungle and its floor, on a night that has it (HiveLayout.jungle_of, JungleLevel).
var jungle: JungleLevel
var jungle_level := -1
## What passes the windows of the car while the train runs (see ride).
var ride_lamps: Array[MeshInstance3D] = []
var riding := false
var ride_speed := 0.0
var ride_way := 0.0
## What draws the plan of the Hive for the displays (a HiveDisplay).
const PLAN_SCRIPT := preload("res://scripts/hive_display.gd")
var plan: Node
## What the places sound like (see HiveSound and _sounds).
const SOUND_SCRIPT := preload("res://scripts/hive_sound.gd")
var sound: Node3D
## What drips and what sparks share their looks.
var drip_look: StandardMaterial3D
var drip_mesh: QuadMesh
var spark_look: StandardMaterial3D
var spark_mesh: QuadMesh
var spark_fade: GradientTexture1D
## The red light of the lockdown in the canteen (see set_alarm).
var alarm_node: Node3D
var alarm_lamps: Array[OmniLight3D] = []
var alarm_on := false
## Keeps the red light on whatever happens (the pictures of a check: --hive-alarm).
var alarm_hold := false
## The places where a weapon cache can stand (built and run by HiveCaches).
var caches: Array[Dictionary] = []
## How far each of the house's props has to be turned so that its front looks along +z.
const PROP_TURN := {}
## The night this map is built for (HiveLayout): the random part after the station, or
## {"classic": true} for the facility as it always was. Set before the map enters the
## tree; a map is built for one night's layout (HiveLayout key) and built anew for another.
var night: Dictionary = {}
var layout_key := "classic"
## What the random part has (see HiveAreale): its named places (merged into `points`),
## the floor of each of its heights, the kit of each piece, its basins, the words over
## its ways out, the tunnels of its rides.
var areal_points: Dictionary = {}
var areal_facings: Dictionary = {}
var area_floors: Dictionary = {}
var areal_kits: Dictionary = {}
var waters: Array = []
var water_time := 0.0
var water_told := 0.0
var water_bodies: Dictionary = {}
var areal_signs: Dictionary = {}
var areal_rides: Dictionary = {}
## Piece -> the water its sharks swim in (SharkWater; see AreaKit.shark_water).
var shark_waters: Dictionary = {}
## The lamps that run past the windows while the train runs (the classic ride's or a
## ride of the random part's).
var ride_set: Array = []
## (v0.89) How the old route after the ride is laid out this night (HiveLayout.old_route):
## the room of the lockdown desk, a caved-in stretch of the corridor, the way to the canteen,
## the place the facility's gate is opened from.
var old_route: Dictionary = {}
## Where the desks of this night stand (merged into `points` as "security" and "control").
var old_spots: Dictionary = {}
const DESK_ROOMS := {
	"security": "der Sicherheitszentrale", "archive": "dem Archiv", "server": "dem Serverraum", "staff": "dem Personalraum"
}

func _ready() -> void:
	var began := Time.get_ticks_msec()
	if night.is_empty():
		night = HiveAreale.wanted_from_args()
		if "--tokyo" in OS.get_cmdline_user_args():
			night = HiveLayout.with_tokyo(night, true)
		if "--jungle" in OS.get_cmdline_user_args():
			night = HiveLayout.with_jungle(night, true)
	layout_key = str(night.get("key", "classic"))
	if old_route.is_empty():
		old_route = HiveLayout.old_route(night)
	# (The simulation hall only on a night that has it: HiveLayout.tokyo_of.)
	var hall := bool(night.get("tokyo", false))
	_begin_build()
	_build_environment()
	_build_styles()
	ground = _floor("ground", "", 0.0, Rect2(-72, -34, 144, 130))
	upper = _floor("gallery", "GALERIE", STOREY_VILLA, Rect2(-8, 7, 16, 16))
	under = _floor("station", "BAHNHOF", UNDER, Rect2(-66, -76, 132, 52))
	# (With the simulation hall the facility's floor reaches east over it: one grid with the
	# terminal. Its footbridge is a floor of its own.)
	var facility := Rect2(-60, -644, 132, 340)
	# (v0.94) A chain of areas walked into from the terminal lies beside the facility, on its
	# floor (HiveLayout.DOORS): the floor reaches over it.
	for piece: Dictionary in night.get("pieces", []):
		if HiveLayout.walked_chains(night).has(int(piece.get("chain", -1))) and (piece.heights as Array).has(snappedf(UNDER, 0.01)):
			for part: Rect2 in piece.parts:
				facility = facility.merge(part.grow(3.0))
	deep = _floor("facility", "ANLAGE", UNDER, facility.merge(TokyoHall.plan_of(TOKYO_AT)) if hall else facility)
	deck = _floor("deck", "GALERIE", DECK, Rect2(-60, -644, 132, 340))
	tokyo_deck = _floor("tokyo_deck", "BRÜCKE", UNDER + TokyoHall.TK_DECK, TokyoHall.deck_plan(TOKYO_AT)) if hall else -1
	HiveAreale.declare_floors(self)
	boss_level = _floor("boss", "REAKTOR  U9", BossArena.AT.y, BossArena.plan())
	boss_roof_level = _floor("boss_roof", "DACH", BossArena.ROOF.y, BossArena.roof_plan())
	if bool(night.get("jungle", false)):
		jungle_level = JungleLevel.declare(self)
	areas =["descent", "station", "nadja", "admin", "cafe", "atrium", "decon", "research", "hall"]
	var shop_sign := Label3D.new()
	shop_sign.name = "WeaponShopLabel"
	add_child(shop_sign)
	plan = PLAN_SCRIPT.new()
	add_child(plan)
	build_times["setup"] = Time.get_ticks_msec() - began
	for part in [_lay_grounds, _lay_villa, _lay_descent, _lay_station, _lay_terminal, _lay_tokyo, _lay_admin, _lay_tokyo_breach, _lay_canteen, _lay_atrium, _lay_research, _lay_entries]:
		var from := Time.get_ticks_msec()
		(part as Callable).call()
		build_times[str((part as Callable).get_method())] = Time.get_ticks_msec() - from
	# The random part of the night, after everything else (its dice are its own).
	var laid := Time.get_ticks_msec()
	_lay_seam_lifts()
	HiveAreale.lay(self)
	_lay_walk_ins()
	# The end of every night: the last corridor, the reactor hall, the roof (BossArena).
	boss_arena = BossArena.build(self, boss_level, boss_roof_level)
	# The secret jungle, far off in the south-west (JungleLevel).
	if jungle_level >= 0:
		var grown := Time.get_ticks_msec()
		jungle = JungleLevel.build(self, jungle_level)
		build_times["jungle"] = Time.get_ticks_msec() - grown
	build_times["areale"] = Time.get_ticks_msec() - laid
	# The furniture of the weapon caches, in the rooms off the way (see HiveCaches).
	HiveCaches.furnish(self)
	HiveCaches.furnish(self, HiveAreale.cache_sites(self))
	# The workbenches and equipment stations between the supply points (see HiveStations).
	HiveStations.furnish(self)
	HiveStations.furnish(self, HiveAreale.station_sites(self))
	var mark := Time.get_ticks_msec()
	_compile()
	build_times["compile"] = Time.get_ticks_msec() - mark
	mark = Time.get_ticks_msec()
	_commit()
	build_times["commit"] = Time.get_ticks_msec() - mark
	_after_build()
	# Its portal in a room of the facility, now that the rooms are furnished.
	if jungle != null:
		jungle.place_portal()
	# This night's pictures on the villa's walls (from the night's seed: the same on both sides
	# of a co-op night).
	if pictures != null:
		pictures.hang(int(night.get("seed", 0)))
	build_times["all"] = Time.get_ticks_msec() - began

func _build_styles() -> void:
	var plaster := Color(0.84, 0.81, 0.74)
	styles = {
		"none": {"family": "villa", "dress": "", "floor": ["plain", Color.WHITE], "ceiling": ["plain", Color.WHITE], "core": ["plain", Color.WHITE], "lamp": "none"},
		"hall": {
			"family": "villa", "dress": "hall", "floor": ["checker", Color(0.92, 0.92, 0.9)], "ceiling": ["plaster", plaster], "core": ["plaster", Color(0.88, 0.85, 0.77)],
			"lamp": "chandelier", "lamp_gap": 14.0, "lamp_model": "Chandelier_03", "lamp_size": 2.4, "lamp_drop": 1.4, "light": Color("ffd7a3"), "energy": 2.7, "reach": 16.0
		},
		"wood": {
			"family": "villa", "dress": "wood", "floor": ["parquet", Color(0.82, 0.76, 0.7)], "ceiling": ["plaster", plaster], "core": ["wallpaper", Color(0.66, 0.28, 0.23)], "wood": Color(0.82, 0.74, 0.66),
			"lamp": "chandelier", "lamp_gap": 12.0, "lamp_size": 1.3, "lamp_drop": 0.5, "light": Color("ffcd96"), "energy": 2.5, "reach": 12.5
		},
		"scullery": {
			"family": "villa", "dress": "tiles", "floor": ["tiles", Color(0.62, 0.62, 0.6)], "ceiling": ["plaster", plaster], "core": ["plaster", Color(0.8, 0.78, 0.72)],
			"lamp": "cage", "lamp_gap": 6.0, "light": Color("ffe2b8"), "energy": 1.7, "reach": 9.0
		},
		"concrete": {
			"family": "bunker", "dress": "concrete", "floor": ["betonfloor", Color(0.72, 0.72, 0.72)], "ceiling": ["beton", Color(0.58, 0.58, 0.58)], "core": ["formwork", Color(0.76, 0.76, 0.74)],
			"lamp": "cage", "lamp_gap": 5.5, "light": Color("ffe7c0"), "energy": 2.1, "reach": 9.5
		},
		# The facility: cream panels in dark steel over a dark lower row, a polished dark floor
		# that the lamps stand in. (Of the tubes of a room only every second one is a light.)
		"panel": {
			"family": "tech", "dress": "panel", "floor": ["gloss", Color(0.62, 0.64, 0.68)], "ceiling": ["plate", Color("25282b")], "core": ["plate", Color("1f2326")], "panel": Color(0.82, 0.8, 0.74),
			"lamp": "tube", "lamp_gap": 4.8, "lamp_every": 2, "light": Color("d6e8ff"), "energy": 2.6, "reach": 10.5
		},
		"office": {
			"family": "tech", "dress": "panel", "floor": ["darkfloor", Color(0.46, 0.52, 0.64)], "ceiling": ["cladding", Color(0.44, 0.46, 0.47)], "core": ["plate", Color("23272a")], "panel": Color(0.8, 0.79, 0.74), "wainscot": Color(0.3, 0.33, 0.37), "strip": false,
			"lamp": "tube", "lamp_gap": 4.8, "lamp_every": 2, "light": Color("e6ecf2"), "energy": 2.5, "reach": 10.5
		},
		"lab": {
			"family": "tech", "dress": "panel", "floor": ["gloss", Color(0.66, 0.72, 0.72)], "ceiling": ["cladding", Color(0.42, 0.45, 0.47)], "core": ["plate", Color("1f2326")], "panel": Color(0.84, 0.88, 0.86), "wainscot": Color(0.22, 0.3, 0.3), "stripe": Color("2f8f8a"), "strip_color": Color("9fe8e0"),
			"lamp": "tube", "lamp_gap": 4.8, "lamp_every": 2, "light": Color("d6f5e6"), "energy": 2.5, "reach": 10.5
		},
		"canteen": {
			"family": "tech", "dress": "tiles", "floor": ["tiles", Color(0.7, 0.72, 0.72)], "ceiling": ["cladding", Color(0.4, 0.42, 0.43)], "core": ["cladding", Color(0.72, 0.74, 0.74)], "tile": Color(0.9, 0.92, 0.9),
			"lamp": "tube", "lamp_gap": 5.0, "lamp_every": 3, "light": Color("eaf0f2"), "energy": 3.0, "reach": 13.0
		},
		"tech": {
			"family": "bunker", "dress": "tech", "floor": ["darkfloor", Color(0.56, 0.56, 0.56)], "ceiling": ["beton", Color(0.36, 0.36, 0.36)], "core": ["beton", Color(0.5, 0.5, 0.5)],
			"lamp": "cage", "lamp_gap": 5.5, "light": Color("ffb36b"), "energy": 3.0, "reach": 11.0
		},
		"station": {
			"family": "bunker", "dress": "concrete", "floor": ["betonfloor", Color(0.7, 0.7, 0.7)], "ceiling": ["beton", Color(0.46, 0.46, 0.46)], "core": ["formwork", Color(0.74, 0.74, 0.72)], "stripe": Color("b8961e"),
			"lamp": "hang", "lamp_gap": 9.0, "lamp_every": 2, "lamp_height": 5.6, "light": Color("ffbf70"), "energy": 2.3, "reach": 16.0
		},
		"bighall": {
			"family": "tech", "dress": "panel", "floor": ["gloss", Color(0.56, 0.58, 0.62)], "ceiling": ["plate", Color("202326")], "core": ["plate", Color("1f2326")], "panel": Color(0.8, 0.79, 0.74),
			"lamp": "hang", "lamp_gap": 10.0, "lamp_every": 2, "lamp_height": 6.4, "light": Color("dfeaff"), "energy": 2.3, "reach": 18.0
		},
		"car": {"family": "tech", "dress": "", "floor": ["tread", Color.WHITE], "ceiling": ["plate", Color.WHITE], "core": ["plate", Color.WHITE], "lamp": "none"}
	}

func _with(base: Dictionary, extra: Dictionary) -> Dictionary:
	var out := base.duplicate()
	out.merge(extra, true)
	return out

# ---------------------------------------------------------------- pieces of the kit

## Yaw of a model (their fronts look along +z) that stands with its back to a side.
func _model_yaw(side: int) -> float:
	return _face_yaw(side) + PI

## A model with its back against a side of a room, `a` along that wall. `gap` is the
## room left behind it.
func _against(room_id: String, side: int, a: float, id: String, options: Dictionary = {}, gap: float = 0.04) -> Node3D:
	var room: Dictionary = room_of[room_id]
	var entry := _model_entry(id)
	var bounds: AABB = entry.bounds
	var factor := float(options.get("scale", 1.0))
	if options.has("height"):
		factor = float(options.height) / maxf(0.001, bounds.size.y)
	elif options.has("width"):
		factor = float(options.width) / maxf(0.001, maxf(bounds.size.x, bounds.size.z))
	var deep_half := bounds.size.z * factor * 0.5
	return _model(id, _face_point(room, side, a, 0.0, -(deep_half + gap)), _model_yaw(side), options)

var interaction_devices: Dictionary = {}
## The pictures on the villa's walls (VillaPictures): their places, and what hangs there in
## this night.
var pictures: VillaPictures
## A place for a picture on a wall of a room: at most `wide` metres wide (and a little more
## than that tall), its middle `high` above the floor. What hangs there is chosen every night
## (VillaPictures.hang), each in a frame made for it (VillaFrames). `spot` names the place;
## the one over the salon's fire is Noah's photograph's.
func _painting(room_id: String, side: int, a: float, wide: float = 1.3, high: float = 2.1, spot: String = "", off: float = 0.01) -> void:
	var room: Dictionary = room_of[room_id]
	if pictures == null:
		pictures = VillaPictures.new(self)
		add_child(pictures)
	var side_name: String = ["n", "o", "s", "w"][side]
	pictures.spots.append({
		"id": spot if spot != "" else "%s_%s_%d" % [room_id, side_name, roundi(a * 10.0)],
		# (The back of the frame `off` in front of the face of the wall: a centimetre, or more
		# where something stands out of the wall there.)
		"at": _face_point(room, side, a, high, -off), "yaw": _model_yaw(side),
		"wide": wide, "tall": minf(wide * 1.3, high * 2.0 - 0.4), "zone": str(room.zone), "floor": float(room.y), "off": off
	})

## A stone plinth with something on it (a bust, a vase, a statue).
func _plinth(pos: Vector3, tall: float, id: String, model_tall: float, yaw: float = 0.0, wide: float = 0.5) -> void:
	_part("marble", pos + Vector3(0, tall * 0.5, 0), Vector3(wide, tall, wide), Color(0.8, 0.79, 0.76))
	_part("marble", pos + Vector3(0, 0.04, 0), Vector3(wide + 0.12, 0.08, wide + 0.12), Color(0.7, 0.69, 0.66))
	_part("marble", pos + Vector3(0, tall - 0.025, 0), Vector3(wide + 0.08, 0.07, wide + 0.08), Color(0.74, 0.73, 0.7))
	_solid(pos + Vector3(0, tall * 0.5, 0), Vector3(wide, tall, wide))
	if id != "":
		_model(id, pos + Vector3(0, tall, 0), yaw, {"height": model_tall, "solid": false})

## A carpet: cloth on the floor of a room, nothing to stumble over.
func _carpet(centre: Vector3, size: Vector2, color: Color) -> void:
	_part("velvet", centre + Vector3(0, 0.008, 0), Vector3(size.x, 0.016, size.y), color)
	_part("velvet", centre + Vector3(0, 0.006, 0), Vector3(size.x + 0.16, 0.012, size.y + 0.16), color.darkened(0.45))

## Bookcases along a side of a room from `a` to `b`, full of books.
func _bookcase(room_id: String, side: int, a: float, b: float, tall: float = 2.9) -> void:
	var room: Dictionary = room_of[room_id]
	var wood := Color(0.3, 0.23, 0.18)
	var count := maxi(1, roundi((b - a) / 1.4))
	var wide := (b - a) / count
	var spines := [Color("5a1f1c"), Color("23382c"), Color("2a2f4a"), Color("6a5a34"), Color("3d2a1c"), Color("1e1e20"), Color("6d4a2a")]
	for i in range(count):
		var from := a + i * wide
		var to := from + wide
		# (The back of the case, at the wall: it used to stand before the books and hide them.)
		_face_box(room, side, "panelwood", from + 0.012, to - 0.012, 0.0, tall, -0.075, 0.01, wood.darkened(0.3))
		_face_box(room, side, "panelwood", from, from + 0.05, 0.0, tall, -0.36, 0.0, wood)
		_face_box(room, side, "panelwood", to - 0.05, to, 0.0, tall, -0.36, 0.0, wood)
		_face_box(room, side, "panelwood", from, to, tall - 0.07, tall + 0.05, -0.44, 0.0, wood)
		var shelves := 6
		for row in range(shelves):
			var y := 0.12 + row * (tall - 0.2) / shelves
			_face_box(room, side, "panelwood", from, to, y - 0.04, y, -0.36, 0.0, wood)
			var at := from + 0.07
			while at < to - 0.14:
				var thick := random.randf_range(0.05, 0.2)
				if at + thick > to - 0.07:
					break
				if random.randf() < 0.9:
					var high := random.randf_range(0.24, 0.36)
					_face_box(room, side, "plain", at, at + thick - 0.008, y, y + high, -0.33 + random.randf_range(0.0, 0.05), -0.08, _vary(spines[random.randi() % spines.size()], 0.03))
				at += thick
	var centre := _face_centre(room, side, a, b, 0.0, tall, -0.44, 0.0)
	_solid(centre, _face_size(side, a, b, 0.0, tall, -0.44, 0.0))

## A counter with a top along a side of a room.
func _counter(room_id: String, side: int, a: float, b: float, base: Color, top: Color, deep_m: float = 0.65) -> void:
	var room: Dictionary = room_of[room_id]
	_face_box(room, side, "panelwood", a, b, 0.0, 0.86, -deep_m + 0.04, 0.0, base)
	_face_box(room, side, "marble", a - 0.02, b + 0.02, 0.86, 0.92, -deep_m, 0.0, top)
	var count := maxi(1, roundi((b - a) / 0.7))
	for i in range(count):
		_face_box(room, side, "plain", a + (i + 0.5) * (b - a) / count - 0.06, a + (i + 0.5) * (b - a) / count + 0.06, 0.6, 0.63, -deep_m + 0.02, -deep_m + 0.04, Color("8a8478"))
	_solid(_face_centre(room, side, a, b, 0.0, 0.92, -deep_m, 0.0), _face_size(side, a, b, 0.0, 0.92, -deep_m, 0.0))

## A fireplace on a side of a room, with embers that glow.
func _fireplace(room_id: String, side: int, a: float) -> void:
	var room: Dictionary = room_of[room_id]
	var stone := Color(0.78, 0.76, 0.72)
	_face_box(room, side, "marble", a - 1.25, a - 0.75, 0.0, 1.5, -0.42, 0.0, stone)
	_face_box(room, side, "marble", a + 0.75, a + 1.25, 0.0, 1.5, -0.42, 0.0, stone)
	_face_box(room, side, "marble", a - 1.4, a + 1.4, 1.5, 1.72, -0.5, 0.0, stone)
	_face_box(room, side, "plain", a - 0.75, a + 0.75, 0.0, 1.5, -0.12, 0.0, Color("0b0a09"))
	_face_box(room, side, "marble", a - 1.3, a + 1.3, 1.72, float(room.height) - 0.25, -0.2, 0.0, Color(0.84, 0.81, 0.74))
	_face_glow(room, side, a - 0.4, a + 0.4, 0.05, 0.16, -0.3, -0.14, Color("ff7a2a"), 3.2)
	_face_box(room, side, "plain", a - 0.55, a + 0.55, 0.0, 0.1, -0.36, -0.12, Color("17120e"))
	var ember := _light(_face_point(room, side, a, 0.5, -0.7), Color("ff8a3c"), 2.4, 7.5, false, 0.4, 0.6, LAMP_FADE)
	ember.omni_attenuation = 1.6
	_solid(_face_centre(room, side, a - 1.4, a + 1.4, 0.0, 1.72, -0.5, 0.0), _face_size(side, a - 1.4, a + 1.4, 0.0, 1.72, -0.5, 0.0))
	_model("mantel_clock_01", _face_point(room, side, a, 1.72, -0.25), _model_yaw(side), {"height": 0.3, "solid": false, "far": 30.0})

## A door of the facility that stays shut (the user's model: two wings in a frame), with
## its back against a side of a room, and a red lamp over it. False if the model is not
## there.
func _sealed_door(room_id: String, side: int, a: float) -> bool:
	if not ResourceLoader.exists("res://assets/hive/user/door.glb"):
		return false
	var room: Dictionary = room_of[room_id]
	_against(room_id, side, a, "hive/user/door.glb", {"far": 60.0}, 0.0)
	_face_glow(room, side, a - 0.2, a + 0.2, 2.34, 2.4, -0.33, -0.3, Color("ff3a2a"), 3.0)
	return true

## A hedge over a rectangle of the park.
func _hedge(plan: Rect2, tall: float = 1.25) -> void:
	var centre := Vector3(plan.get_center().x, tall * 0.5, plan.get_center().y)
	_part("lawn", centre, Vector3(plan.size.x, tall, plan.size.y), Color(0.2, 0.3, 0.19))
	_solid(centre, Vector3(plan.size.x, tall, plan.size.y))

## A lantern on an iron post.
func _park_lamp(pos: Vector3, energy: float = 2.6) -> void:
	batch.cylinder(mats["metal"], pos, 0.09, 0.06, 3.5, Color("15171a"), 8)
	batch.cylinder(mats["metal"], pos, 0.18, 0.12, 0.4, Color("15171a"), 8)
	_part("metal", pos + Vector3(0, 3.92, 0), Vector3(0.44, 0.06, 0.44), Color("15171a"))
	_glow_box(pos + Vector3(0, 3.7, 0), Vector3(0.28, 0.38, 0.28), Color("ffd08a"), 5.0)
	_light(pos + Vector3(0, 3.6, 0), Color("ffc884"), energy, 14.0, false, 0.04, 1.4, 90.0)
	_round_solid(pos, 0.14, 3.6)

## A stretch of the park's wall along x or z, with `gaps` ([from, to] along it) left open.
func _park_wall(from: Vector2, to: Vector2, gaps: Array = []) -> void:
	var along_x := absf(to.x - from.x) > absf(to.y - from.y)
	var start := from.x if along_x else from.y
	var finish := to.x if along_x else to.y
	var fixed := from.y if along_x else from.x
	var edges: Array = [start]
	for gap in gaps:
		edges.append(float(gap[0]))
		edges.append(float(gap[1]))
	edges.append(finish)
	for i in range(0, edges.size(), 2):
		var a := float(edges[i])
		var b := float(edges[i + 1])
		if b - a < 0.2:
			continue
		var mid := (a + b) * 0.5
		var centre := Vector3(mid, 1.6, fixed) if along_x else Vector3(fixed, 1.6, mid)
		var size := Vector3(b - a, 3.2, 0.6) if along_x else Vector3(0.6, 3.2, b - a)
		_part("stonewall", centre, size, Color(0.62, 0.62, 0.6))
		_part("stonewall", centre + Vector3(0, 1.68, 0), size * Vector3(1, 0, 1) + Vector3(0.16, 0.16, 0.16), Color(0.5, 0.5, 0.48))
		_solid(centre, size)
	# Where the wall has come down: rubble that is in nobody's way.
	for gap in gaps:
		if bool(gap[2]) if gap.size() > 2 else true:
			var mid := (float(gap[0]) + float(gap[1])) * 0.5
			for k in range(7):
				var off := random.randf_range(-2.4, 2.4)
				var out := random.randf_range(-1.6, 1.6)
				var spot := Vector3(mid + off, 0.12, fixed + out) if along_x else Vector3(fixed + out, 0.12, mid + off)
				_part("stonewall", spot, Vector3(random.randf_range(0.4, 0.9), random.randf_range(0.2, 0.4), random.randf_range(0.4, 0.8)), _vary(Color(0.55, 0.55, 0.53), 0.04), Vector3(random.randf_range(-12, 12), random.randf_range(0, 180), random.randf_range(-12, 12)))
			# The broken ends of the wall beside it (they reach a little into the standing wall),
			# and slabs of it that lie in the grass.
			for end in [[float(gap[0]), 1.0], [float(gap[1]), -1.0]]:
				var at := float(end[0]) + float(end[1]) * 0.26
				var tall := random.randf_range(1.2, 2.1)
				var stub := Vector3(at, tall * 0.5, fixed) if along_x else Vector3(fixed, tall * 0.5, at)
				var stub_size := Vector3(0.72, tall, 0.58) if along_x else Vector3(0.58, tall, 0.72)
				_part("stonewall", stub, stub_size, Color(0.56, 0.56, 0.54))
				_solid(stub, stub_size)
				var out := random.randf_range(1.0, 1.5) * (1.0 if random.randf() < 0.5 else -1.0)
				var lying := float(end[0]) + float(end[1]) * random.randf_range(0.3, 0.9)
				var slab := Vector3(lying, 0.2, fixed + out) if along_x else Vector3(fixed + out, 0.2, lying)
				_part("stonewall", slab, Vector3(1.5, 0.32, 1.0), _vary(Color(0.52, 0.52, 0.5), 0.03), Vector3(random.randf_range(5, 14), random.randf_range(0, 180), random.randf_range(-6, 6)))

## A tree of the farm's kinds; in the park it has a trunk to bump into.
func _tree(pos: Vector3, tall: float, trunk: bool = true) -> void:
	var id: String = TREE_MODELS[random.randi() % TREE_MODELS.size()]
	_model(id, pos, random.randf() * TAU, {"height": tall, "solid": false, "tint": TREE_TINT, "far": 170.0, "shadows": trunk})
	if trunk:
		_round_solid(pos, 0.3, 3.0)

## A round column from a floor up.
func _column(base: Vector3, radius: float, tall: float, material: String, color: Color, solid: bool = true) -> void:
	batch.cylinder(mats[material], base, radius, radius * 0.88, tall, color, 14)
	batch.cylinder(mats[material], base, radius * 1.3, radius * 1.2, 0.22, color.darkened(0.08), 14)
	_part(material, base + Vector3(0, tall - 0.1, 0), Vector3(radius * 2.5, 0.2, radius * 2.5), color.darkened(0.05))
	if solid:
		_round_solid(base, radius * 1.15, tall)

## The four things a supply point offers, side by side, looking the way `facing` points:
## ammunition, first aid, a workbench and a weapon locker. The workbench is one of the two
## upgrade models (HiveStations.LOOKS: "bay" or "bench"); it is wider than a counter, and
## the row grows by that much, half to each side.
func _supply(centre: Vector3, facing: Vector3, title: String, bench: String = "bay") -> void:
	var yaw := atan2(-facing.z, facing.x)
	var along := Vector3(-facing.z, 0, facing.x)
	var wide := HiveStations.wide(self, bench)
	var shift := maxf(0.0, wide - 1.45) * 0.5
	_station("ammo", "MUNITION", "60", centre + along * (-3.3 - shift), yaw, Color("84d4c2"))
	_station("health", "ERSTE HILFE", "100", centre + along * (-1.1 - shift), yaw, Color("f5b68e"))
	HiveStations.put(self, bench, centre + along * (0.375 - shift + wide * 0.5) - facing * 0.39, facing)
	var at := centre + along * (3.4 + shift)
	var frame := Transform3D(Basis(Vector3.UP, yaw), at)
	_placed(frame, "steel", Vector3(-0.1, 1.05, 0), Vector3(0.6, 2.1, 1.7), Color("2c3236"))
	_placed(frame, "plain", Vector3(0.21, 1.1, 0), Vector3(0.02, 1.8, 0.02), Color("0d0f10"))
	for row in range(3):
		_placed(frame, "plain", Vector3(0.21, 0.5 + row * 0.6, 0), Vector3(0.02, 0.04, 1.5), Color("0d0f10"))
	_glow_box(frame * Vector3(0.22, 2.0, 0), Vector3(0.02, 0.05, 1.5), Color("e8bd79"), 2.2, frame.basis)
	var label := lettering("WAFFENSCHRANK", frame * Vector3(0.25, 2.35, 0), 30, Color("e8bd79"))
	label.rotation.y = yaw + PI / 2
	_solid(at + Vector3(0, 1.05, 0) + frame.basis * Vector3(-0.1, 0, 0), Vector3(0.6, 2.1, 1.7), true, yaw)
	stations.append({"kind": "shop", "title": "WAFFENSCHRANK", "pos": at, "view": {"position": at + facing * 2.3 + Vector3(0, 1.55, 0), "target": at + Vector3(0, 1.2, 0)}})
	# (The name of the place, clear of the word over the workbench.)
	var head := lettering(title, centre + Vector3(0, maxf(2.75, HiveStations.tall(self, bench) + 0.8), 0) - facing * 0.2, 44, Color("cfe6ff"))
	head.rotation.y = yaw + PI / 2
	_light(centre + facing * 1.4 + Vector3(0, 2.6, 0), Color("dff0ff"), 1.3, 8.0, false, 0.0, 0.4, 60.0)

# ---------------------------------------------------------------- the park

func _lay_grounds() -> void:
	_begin_zone("park", "out")
	area = ""
	_own_dice(71001)
	_room("grounds", ground, Rect2(-70, -32, 140, 126), 0.0, "none", {"outdoor": true, "seed": Vector2(0, 66)})
	_chunk("Ground", false)
	# The lawn, open where the stairs of the annex go down behind the villa.
	for tile in _tiles(Rect2(-70, -32, 140, 126), [Rect2(-2.5, -9, 5, 5), Rect2(-1.6, -15.2, 3.2, 6.2), Rect2(-24, -4, 48, 26)]):
		_part("lawn", Vector3(tile.get_center().x, -0.25, tile.get_center().y), Vector3(tile.size.x, 0.5, tile.size.y), Color(0.4, 0.48, 0.35))
		for piece in _split(tile, 15.0):
			_solid(Vector3(piece.get_center().x, -0.25, piece.get_center().y), Vector3(piece.size.x, 0.5, piece.size.y), false)
	# The dark land beyond, and limits nobody sees.
	# (Open over the stairs too: seen from the park it used to lie across the way down.)
	for tile in _tiles(Rect2(-280, -250, 560, 560), [Rect2(-2.5, -9, 5, 5), Rect2(-1.6, -15.2, 3.2, 6.2)]):
		_part("ground", Vector3(tile.get_center().x, -0.34, tile.get_center().y), Vector3(tile.size.x, 0.5, tile.size.y), Color("12160f"))
	for edge in [[Vector3(-70.3, 3, 31), Vector3(0.6, 8, 127)], [Vector3(70.3, 3, 31), Vector3(0.6, 8, 127)], [Vector3(0, 3, -32.3), Vector3(141, 8, 0.6)], [Vector3(0, 3, 94.3), Vector3(141, 8, 0.6)]]:
		_add_shape(body, edge[0], edge[1])
	# --- gravel: the drive from the gate, the landing ground, the round before the house
	_part("gravel", Vector3(0, -0.035, 74), Vector3(7, 0.1, 30), Color(0.62, 0.6, 0.56))
	batch.cylinder(mats["gravel"], Vector3(0, -0.084, 68), 10.5, 10.5, 0.1, Color(0.62, 0.6, 0.56), 28)
	batch.cylinder(mats["gravel"], Vector3(0, -0.083, 44), 12.5, 12.5, 0.1, Color(0.62, 0.6, 0.56), 32)
	_part("gravel", Vector3(0, -0.034, 31), Vector3(16, 0.1, 6), Color(0.62, 0.6, 0.56))
	_part("gravel", Vector3(38, -0.036, 31), Vector3(40, 0.1, 3.2), Color(0.58, 0.56, 0.52))
	_part("gravel", Vector3(-30, -0.036, 31), Vector3(28, 0.1, 3.2), Color(0.58, 0.56, 0.52))
	# --- the fountain in the round
	var basin := Vector3(0, 0, 44)
	batch.cylinder(mats["marble"], basin, 3.5, 3.4, 0.7, Color(0.7, 0.69, 0.66), 24)
	batch.cylinder(mats["water"], basin + Vector3(0, 0.56, 0), 3.15, 3.15, 0.02, Color.WHITE, 24)
	batch.cylinder(mats["marble"], basin, 0.7, 0.55, 1.7, Color(0.74, 0.73, 0.7), 12)
	batch.cylinder(mats["marble"], basin + Vector3(0, 1.7, 0), 1.3, 0.2, 0.3, Color(0.74, 0.73, 0.7), 16)
	_model("horse_statue_01", basin + Vector3(0, 2.0, 0), PI, {"height": 1.7, "solid": false, "far": 120.0, "tint": Color(0.55, 0.6, 0.56)})
	_round_solid(basin, 3.5, 0.9)
	_light(basin + Vector3(0, 1.2, 2.2), Color("9fd0e8"), 1.0, 7.0, false, 0.1, 0.8, 80.0)
	# --- the wall around the park, the gate, and where the wall has come down
	_park_wall(Vector2(-62, -26), Vector2(62, -26))
	_park_wall(Vector2(-62, 88), Vector2(62, 88), [[-38.0, -33.0], [-4.9, 4.9, false], [28.0, 33.0]])
	_park_wall(Vector2(-62, -26), Vector2(-62, 88), [[-2.0, 3.0], [38.0, 43.0]])
	_park_wall(Vector2(62, -26), Vector2(62, 88), [[2.0, 7.0], [50.0, 55.0]])
	for side in [-1.0, 1.0]:
		_part("stonewall", Vector3(side * 4.9, 2.0, 88), Vector3(1.0, 4.0, 1.0), Color(0.6, 0.6, 0.58))
		_part("stonewall", Vector3(side * 4.9, 4.1, 88), Vector3(1.3, 0.2, 1.3), Color(0.5, 0.5, 0.48))
		_glow_box(Vector3(side * 4.9, 4.45, 88), Vector3(0.3, 0.4, 0.3), Color("ffd08a"), 4.5)
		_light(Vector3(side * 4.9, 4.4, 87.2), Color("ffc884"), 2.0, 11.0, false, 0.05, 1.3, 90.0)
		_solid(Vector3(side * 4.9, 2.0, 88), Vector3(1.0, 4.0, 1.0))
	for i in range(23):
		var x := -4.2 + i * 0.38
		_part("metal", Vector3(x, 1.5, 88), Vector3(0.05, 3.0, 0.05), Color("101214"))
	for y in [0.35, 2.7]:
		_part("metal", Vector3(0, y, 88), Vector3(8.8, 0.07, 0.07), Color("101214"))
	_rail_solid(Vector3(0, 1.5, 88), Vector3(8.8, 3.0, 0.2))
	# --- lanterns
	for spot in [Vector2(-11.5, 84), Vector2(11.5, 84), Vector2(-12.5, 58), Vector2(12.5, 58), Vector2(-14, 38), Vector2(14, 38), Vector2(-34, 34), Vector2(34, 34), Vector2(-48, 60), Vector2(48, 60), Vector2(-48, 12), Vector2(50, 10)]:
		_park_lamp(Vector3(spot.x, 0, spot.y))
	# --- hedges: two gardens beside the drive, each a frame with ways in
	for side in [-1.0, 1.0]:
		_hedge(_span(side * 16 - 0.5, 54, side * 16 + 0.5, 82))
		_hedge(_span(minf(side * 16, side * 44), 82, maxf(side * 16, side * 44), 83))
		_hedge(_span(minf(side * 22, side * 44), 54, maxf(side * 22, side * 44), 55))
		_hedge(_span(side * 44 - 0.5, 62, side * 44 + 0.5, 76))
		_hedge(_span(minf(side * 24, side * 36), 67.5, maxf(side * 24, side * 36), 68.5), 1.0)
		_plinth(Vector3(side * 30, 0, 61), 1.2, "marble_bust_01", 0.8, PI if side > 0 else PI)
		_plinth(Vector3(side * 30, 0, 75), 1.2, "antique_ceramic_vase_01", 0.7)
	# --- trees: along the wall inside the park, and the dark wood outside it
	for spot in [
		Vector2(-55, 82), Vector2(-50, 70), Vector2(-56, 56), Vector2(-54, 46), Vector2(-56, 30), Vector2(-52, 20), Vector2(-56, 8), Vector2(-50, -8), Vector2(-56, -18), Vector2(-40, -20),
		Vector2(-28, -21), Vector2(-14, -20), Vector2(16, -21), Vector2(30, -20), Vector2(44, -19), Vector2(56, -16), Vector2(55, -2), Vector2(56, 18), Vector2(54, 32), Vector2(56, 44),
		Vector2(55, 64), Vector2(54, 78), Vector2(42, 84), Vector2(22, 85), Vector2(-22, 85), Vector2(-44, 84), Vector2(-40, 44), Vector2(40, 46), Vector2(-36, 8), Vector2(38, -6)
	]:
		_tree(Vector3(spot.x + random.randf_range(-1.5, 1.5), 0, spot.y + random.randf_range(-1.5, 1.5)), random.randf_range(11.0, 16.0))
	for i in range(64):
		var turn := TAU * i / 64.0 + random.randf_range(-0.04, 0.04)
		var far := random.randf_range(0.0, 1.0)
		var spot := Vector2(cos(turn) * (76 + far * 34), 28 + sin(turn) * (72 + far * 34))
		_tree(Vector3(spot.x, 0, spot.y), random.randf_range(13.0, 19.0), false)
	_dress_grounds(basin)
	# --- the supply drop beside the landing ground
	# (v0.94) The helicopter does not always come down on the drive: on some nights on the
	# lawn west or east of the villa (old_route "landing"); the squad comes at the house from
	# the side then, a shorter way, and the drop lies beside that pad.
	var pad := LANDING_PADS[str(old_route.get("landing", "south"))] as Vector3
	if pad.z < 60.0:
		# (Its top a hair over every other gravel and paving of the park, so that nothing lies
		# at the same height under it and flickers through.)
		batch.cylinder(mats["gravel"], pad + Vector3(0, -0.077, 0), 8.0, 8.0, 0.1, Color(0.6, 0.58, 0.54), 24)
		var toward := 1.0 if pad.x < 0.0 else -1.0
		# The drop lies on the side away from the house's front: south of the west pad (on
		# the path), north of the east one (south of it stands the pergola).
		var aside := 1.0 if pad.x < 0.0 else -1.0
		old_spots["landing"] = pad
		old_spots["landing_out"] = pad + Vector3(toward * 6.5, 0, 0)
		old_spots["supply_lz"] = pad + Vector3(-toward * 2.0, 0, aside * 9.0)
		old_facings["landing"] = -PI / 2 * toward
		old_facings["landing_out"] = -PI / 2 * toward
		_supply(pad + Vector3(-toward * 2.0, 0, aside * 10.5), Vector3(0, 0, -aside), "ABWURFZONE")
	else:
		_supply(Vector3(-13.5, 0, 70), Vector3(1, 0, 0), "ABWURFZONE")
	for spot in [Vector3(7.5, 0, 7.5), Vector3(-7.5, 0, 7.5), Vector3(7.5, 0, -7.5), Vector3(-7.5, 0, -7.5)]:
		var lamp: Vector3 = pad + (spot as Vector3) * (0.75 if pad.z < 60.0 else 1.0)
		_glow_ball(lamp + Vector3(0, 0.08, 0), 0.09, Color("ff4a2a"), 5.0)
		_light(lamp + Vector3(0, 0.4, 0), Color("ff5030"), 0.7, 4.0, false, 0.3, 1.5, 80.0)
	_shared_dice()
	_end_zone()

# ---------------------------------------------------------------- the villa

func _lay_villa() -> void:
	_begin_zone("house", "villa", ["park"])
	area = ""
	_own_dice(71002)
	var shell := {"skin_top": EAVES, "skin_tint": OCHRE, "skin_depth": 0.25}
	_room("hall", ground, Rect2(-7, 8, 14, 14), 8.6, "hall", _with(shell, {"skin": [SOUTH]}))
	_room("salon", ground, Rect2(-24, 8, 17, 14), STOREY_VILLA, "wood", _with(shell, {"skin": [SOUTH, WEST]}))
	_room("galerie", ground, Rect2(7, 8, 17, 14), STOREY_VILLA, "wood", _with(shell, {"skin": [SOUTH, EAST], "look": {"core": ["plaster", Color(0.34, 0.5, 0.42)]}}))
	_room("dining", ground, Rect2(-10, -4, 20, 12), STOREY_VILLA, "wood", _with(shell, {"skin": [NORTH], "skin_skip": [[-2.5, 2.5]], "look": {"core": ["wallpaper", Color(0.56, 0.2, 0.18)], "wood": Color(0.7, 0.62, 0.56)}}))
	_room("library", ground, Rect2(-24, -4, 14, 12), STOREY_VILLA, "wood", _with(shell, {"skin": [NORTH, WEST], "look": {"core": ["plaster", Color(0.4, 0.42, 0.6)]}}))
	_room("kitchen", ground, Rect2(10, -4, 14, 12), STOREY_VILLA, "scullery", _with(shell, {"skin": [NORTH, EAST]}))
	# The gallery over the north end of the hall.
	_room("gallery", upper, Rect2(-7, 8, 14, 3.8), 4.0, "hall", {"walls": false, "floor": false, "ceiling": false, "lamps": "none"})
	# --- ways through the house
	_opening("hall", SOUTH, 0.0, 2.6, {"height": 3.2, "wings": false})
	# (v0.94) On some nights the guards barricaded the door to the dining room: the way to the
	# mirror goes round through the west or the east wing (old_route "villa").
	if str(old_route.get("villa", "hall")) == "hall":
		_door("hall", "dining", 0.0, 2.4, {"height": 3.0})
	else:
		_door("hall", "dining", 0.0, 2.4, {"height": 3.0, "kind": "script", "name": "villa_dining_wedged", "leaf": "panel"})
	_door("hall", "salon", 20.5, 1.8)
	_door("hall", "galerie", 20.5, 1.8)
	_door("salon", "library", -17.0, 1.8)
	_door("dining", "library", 2.0, 1.8)
	_door("dining", "kitchen", 2.0, 1.8)
	_door("galerie", "kitchen", 17.0, 1.8)
	for at in [-19.5, -12.0]:
		_opening("salon", SOUTH, at, 1.8, {"height": 3.0, "wings": false})
	for at in [12.0, 19.5]:
		_opening("galerie", SOUTH, at, 1.8, {"height": 3.0, "wings": false})
	_opening("library", NORTH, -17.0, 1.6, {"wings": false})
	_opening("kitchen", EAST, 2.0, 1.6, {"wings": false})
	# --- windows
	for at in [-4.3, 4.3]:
		_pane("hall", SOUTH, at, 1.4, 0.9, 3.4, "window")
		_pane("hall", SOUTH, at, 1.4, 5.2, 7.8, "window")
	_pane("hall", SOUTH, 0.0, 2.0, 5.2, 7.8, "window")
	_pane("salon", WEST, 11.5, 1.5, 0.9, 3.4, "window")
	for at in [-1.0, 5.0]:
		_pane("library", WEST, at, 1.5, 0.9, 3.4, "window")
	for at in [-21.0, -13.0]:
		_pane("library", NORTH, at, 1.5, 0.9, 3.4, "window")
	for at in [-6.5, 6.5]:
		_pane("dining", NORTH, at, 1.5, 0.9, 3.4, "window")
	for at in [14.0, 20.0]:
		_pane("kitchen", NORTH, at, 1.5, 1.1, 3.2, "window")
	_pane("kitchen", EAST, 5.6, 1.4, 1.1, 3.2, "window")
	for at in [12.0, 18.0]:
		_pane("galerie", EAST, at, 1.5, 0.9, 3.4, "window")
	_villa_outside()
	_villa_hall()
	# Two guests who wander about the gallery (scripts/villa_guests.gd).
	add_child(VillaGuests.new())
	_villa_rooms()
	if str(old_route.get("villa", "hall")) != "hall":
		_villa_barricade(str(old_route.get("villa", "hall")))
	_shared_dice()
	_end_zone()

## (v0.94) The barricaded door to the dining room (old_route "villa"): furniture heaped
## before it in the hall. (No words on it: the heap says enough. Henry, Nov 2026.)
func _villa_barricade(_way: String) -> void:
	_chunk("Kit", false)
	_barricade(Vector3(0, 0, 9.2), 0.0, 3.6)
	_barricade(Vector3(0.2, 0, 10.4), 0.12, 2.6)

## A window of the upper storey, which nobody can enter: dark or lit glass in a frame on
## the outside of a wall.
func _upper_window(room_id: String, side: int, at: float, lit: bool) -> void:
	var room: Dictionary = room_of[room_id]
	var depth := HALF + 0.25
	_face_box(room, side, "plaster", at - 0.95, at + 0.95, 5.3, 8.1, depth, depth + 0.06, TRIM)
	_face_box(room, side, "plaster", at - 1.1, at + 1.1, 8.1, 8.3, depth, depth + 0.14, TRIM)
	_face_box(room, side, "plaster", at - 1.05, at + 1.05, 5.15, 5.3, depth, depth + 0.16, TRIM)
	if lit:
		_face_glow(room, side, at - 0.7, at + 0.7, 5.5, 7.9, depth + 0.06, depth + 0.075, Color("ffcf8f"), 1.3)
	else:
		_face_box(room, side, "plain", at - 0.7, at + 0.7, 5.5, 7.9, depth + 0.06, depth + 0.075, Color("0a0d12"))
	_face_box(room, side, "panelwood", at - 0.03, at + 0.03, 5.5, 7.9, depth + 0.075, depth + 0.1, Color(0.3, 0.24, 0.2))
	_face_box(room, side, "panelwood", at - 0.7, at + 0.7, 6.9, 6.96, depth + 0.075, depth + 0.1, Color(0.3, 0.24, 0.2))
	# Shutters folded back against the wall.
	var shutter := Color(0.13, 0.2, 0.17)
	for edge in [-1.0, 1.0]:
		var mid: float = at + float(edge) * 1.03
		_face_box(room, side, "plain", mid - 0.3, mid + 0.3, 5.42, 7.98, depth + 0.07, depth + 0.11, shutter)
		for k in range(8):
			_face_box(room, side, "plain", mid - 0.25, mid + 0.25, 5.56 + k * 0.3, 5.63 + k * 0.3, depth + 0.1, depth + 0.125, shutter.darkened(0.4))

func _villa_outside() -> void:
	_chunk("Outside")
	# The roof, the cornice under it and a parapet around it.
	_part("slate", Vector3(0, EAVES + 0.15, 9), Vector3(49.4, 0.3, 27.4), Color(0.42, 0.44, 0.46))
	for edge in [[Vector3(0, EAVES - 0.15, 22.75), Vector3(50.2, 0.5, 0.9)], [Vector3(0, EAVES - 0.15, -4.75), Vector3(50.2, 0.5, 0.9)], [Vector3(-24.75, EAVES - 0.15, 9), Vector3(0.9, 0.5, 27.4)], [Vector3(24.75, EAVES - 0.15, 9), Vector3(0.9, 0.5, 27.4)]]:
		var cornice: Vector3 = edge[1]
		_part("plaster", edge[0], cornice, TRIM)
		var parapet := Vector3(cornice.x - 0.5, 0.9, 0.35) if cornice.x > 2.0 else Vector3(0.35, 0.9, cornice.z - 0.5)
		_part("plaster", (edge[0] as Vector3) + Vector3(0, 0.7, 0), parapet, TRIM.darkened(0.06))
	# A band between the storeys and pilasters on the corners.
	for wall in [["salon", SOUTH, -24.4, -7.0], ["hall", SOUTH, -7.0, 7.0], ["galerie", SOUTH, 7.0, 24.4], ["salon", WEST, 8.0, 22.4], ["library", WEST, -4.4, 8.0], ["library", NORTH, -24.4, -10.0], ["dining", NORTH, -10.0, 10.0], ["kitchen", NORTH, 10.0, 24.4], ["kitchen", EAST, -4.4, 8.0], ["galerie", EAST, 8.0, 22.4]]:
		var room: Dictionary = room_of[wall[0]]
		# (They follow the wall: the plinth stops at every door and where the annex stands,
		# instead of running on through the doorways.)
		_face_run(room, int(wall[1]), "plaster", float(wall[2]), float(wall[3]), 4.55, 4.85, HALF + 0.25, HALF + 0.37, TRIM, true)
		_face_run(room, int(wall[1]), "plaster", float(wall[2]), float(wall[3]), 0.0, 0.7, HALF + 0.25, HALF + 0.33, TRIM.darkened(0.2), true)
		# A frieze under the cornice and a row of dentils in it.
		_face_run(room, int(wall[1]), "plaster", float(wall[2]), float(wall[3]), EAVES - 1.0, EAVES - 0.39, HALF + 0.22, HALF + 0.3, TRIM.darkened(0.05), true)
		var teeth := maxi(1, roundi((float(wall[3]) - float(wall[2])) / 0.5))
		for i in range(teeth):
			var tooth := float(wall[2]) + (i + 0.5) * (float(wall[3]) - float(wall[2])) / teeth
			_face_box(room, int(wall[1]), "plaster", tooth - 0.11, tooth + 0.11, EAVES - 0.63, EAVES - 0.395, HALF + 0.22, HALF + 0.45, TRIM)
	for corner in [["salon", SOUTH, -24.3, -23.5], ["galerie", SOUTH, 23.5, 24.3], ["hall", SOUTH, -7.4, -6.6], ["hall", SOUTH, 6.6, 7.4], ["library", NORTH, -24.3, -23.5], ["kitchen", NORTH, 23.5, 24.3], ["salon", WEST, 21.5, 22.3], ["library", WEST, -4.3, -3.5], ["galerie", EAST, 21.5, 22.3], ["kitchen", EAST, -4.3, -3.5]]:
		_face_box(room_of[corner[0]], int(corner[1]), "plaster", float(corner[2]), float(corner[3]), 0.7, EAVES - 0.4, HALF + 0.25, HALF + 0.34, TRIM)
	# The upper storey: nobody gets up there, but somebody has left lamps burning.
	for entry in [["salon", SOUTH, -19.5, true], ["salon", SOUTH, -12.0, false], ["galerie", SOUTH, 12.0, false], ["galerie", SOUTH, 19.5, true], ["salon", WEST, 11.5, false], ["library", WEST, -1.0, true], ["library", WEST, 5.0, false], ["library", NORTH, -21.0, false], ["library", NORTH, -13.0, false], ["dining", NORTH, -6.5, false], ["dining", NORTH, 6.5, true], ["kitchen", NORTH, 14.0, false], ["kitchen", NORTH, 20.0, false], ["kitchen", EAST, 0.0, false], ["kitchen", EAST, 5.6, true], ["galerie", EAST, 12.0, false], ["galerie", EAST, 18.0, false]]:
		_upper_window(str(entry[0]), int(entry[1]), float(entry[2]), bool(entry[3]))
	# --- the terrace before the house with its balustrade, and the porch
	_part("cobble", Vector3(0, -0.03, 25.5), Vector3(53, 0.1, 6.1), Color(0.7, 0.68, 0.64))
	for piece in [[-26.0, -16.0], [-12.0, -4.5], [4.5, 12.0], [16.0, 26.0]]:
		var mid := (float(piece[0]) + float(piece[1])) * 0.5
		var long := float(piece[1]) - float(piece[0])
		_balustrade(Vector3(mid - long * 0.5, 0, 28.6), Vector3(mid + long * 0.5, 0, 28.6))
	for x in [-3.9, -1.8, 1.8, 3.9]:
		_column(Vector3(x, 0, 24.9), 0.3, 4.4, "marble", Color(0.84, 0.82, 0.78))
	_part("plaster", Vector3(0, 4.65, 23.75), Vector3(9.2, 0.5, 3.0), TRIM)
	_front_dress()
	# Light on the front: lanterns beside the doors and a wash from below.
	for x in [-22.0, -15.7, -8.6, 8.6, 15.7, 22.0]:
		var at := Vector3(x, 3.0, 22.52)
		_model("street_lamp_02", at + Vector3(0, -1.2, 0), 0.0, {"height": 1.3, "solid": false, "far": 90.0})
		_light(at + Vector3(0, 0.1, 0.9), Color("ffc27a"), 2.0, 9.5, false, 0.05, 1.2, 100.0)
	for x in [-21.0, -15.0, -9.0, 9.0, 15.0, 21.0]:
		_spot(Vector3(x, 0.3, 27.4), Vector3(0, 1.0, -0.62), Color("ffd9a8"), 9.0, 18.0, 50.0, 0.0, 0.3, 140.0)
	# --- the pergola along the east end of the terrace
	_part("cobble", Vector3(41.25, -0.032, 25), Vector3(29.5, 0.1, 5.2), Color(0.66, 0.64, 0.6))
	for i in range(8):
		for z in [23.1, 26.9]:
			_column(Vector3(28.5 + i * 3.7, 0, z), 0.24, 3.7, "plaster", TRIM)
	for z in [23.1, 26.9]:
		_part("panelwood", Vector3(41.4, 3.82, z), Vector3(27.6, 0.24, 0.3), Color(0.36, 0.29, 0.23))
	for i in range(15):
		_part("panelwood", Vector3(28.0 + i * 1.9, 4.0, 25), Vector3(0.16, 0.14, 4.6), Color(0.33, 0.27, 0.21))
	_park_lamp(Vector3(57, 0, 25))
	# --- the tower on the west corner: a drum, a look-out with columns, a copper dome
	var foot := Vector3(-28.5, 0, 18.2)
	batch.cylinder(mats["plaster"], foot, 4.1, 4.0, 13.0, OCHRE, 24)
	batch.cylinder(mats["plaster"], foot, 4.3, 4.2, 0.8, TRIM.darkened(0.2), 24)
	for y in [4.6, 9.2, 12.7]:
		batch.cylinder(mats["plaster"], foot + Vector3(0, y, 0), 4.22, 4.22, 0.3, TRIM, 24)
	batch.cylinder(mats["plaster"], foot + Vector3(0, 13.0, 0), 4.5, 4.4, 0.3, TRIM, 24)
	for i in range(8):
		var turn := TAU * i / 8.0
		_column(foot + Vector3(cos(turn) * 3.7, 13.3, sin(turn) * 3.7), 0.22, 3.0, "plaster", TRIM, false)
	batch.cylinder(mats["plaster"], foot + Vector3(0, 16.3, 0), 4.3, 4.3, 0.45, TRIM, 24)
	batch.ellipsoid(mats["metal"], foot + Vector3(0, 16.7, 0), Vector3(3.9, 2.6, 3.9), Color(0.24, 0.42, 0.36), Basis.IDENTITY, 20, 8)
	batch.cylinder(mats["metal"], foot + Vector3(0, 19.2, 0), 0.12, 0.04, 1.6, Color(0.24, 0.42, 0.36), 6)
	for entry in [[0.6, 3.0], [2.2, 7.2], [3.9, 10.8], [5.3, 6.4]]:
		var turn := float(entry[0])
		var at := foot + Vector3(cos(turn) * 4.07, float(entry[1]), sin(turn) * 4.07)
		_glow_box(at, Vector3(0.5, 1.3, 0.12), Color("ffcf8f"), 1.2, Basis(Vector3.UP, PI / 2 - turn))
	_light(foot + Vector3(0, 14.6, 0), Color("ffd29a"), 1.6, 8.0, false, 0.0, 0.6, 160.0)
	_round_solid(foot, 4.1, 14.0)
	# --- behind the house: the concrete annex over the hidden stairs
	_part("gravel", Vector3(-17, -0.035, -6), Vector3(4, 0.1, 3), Color(0.58, 0.56, 0.52))
	_part("gravel", Vector3(27, -0.035, 2), Vector3(5, 0.1, 3), Color(0.58, 0.56, 0.52))
	# Two floodlights of the guards on the terrace: their beams stand in the haze of the park.
	_floodlight(Vector3(-13.6, 0, 27.3), Vector3(-3.0, 0.5, 54.0))
	_floodlight(Vector3(13.6, 0, 27.3), Vector3(3.0, 0.5, 54.0))

func _villa_hall() -> void:
	var hall: Dictionary = room_of["hall"]
	_chunk("Hall")
	var marble := Color(0.86, 0.84, 0.8)
	# The gallery: a floor on four columns, a balustrade, two flights up to it.
	_part("marble", Vector3(0, STOREY_VILLA - 0.15, 9.9), Vector3(13.6, 0.3, 3.4), marble)
	_part("parquet", Vector3(0, STOREY_VILLA + 0.006, 9.9), Vector3(13.6, 0.012, 3.4), Color(0.8, 0.74, 0.68))
	_solid(Vector3(0, STOREY_VILLA - 0.15, 9.9), Vector3(13.6, 0.3, 3.4), false)
	for x in [-4.4, -1.9, 1.9, 4.4]:
		_column(Vector3(x, 0, 11.35), 0.22, STOREY_VILLA - 0.3, "marble", marble)
	_guard_rail(Vector3(-4.5, STOREY_VILLA, 11.5), Vector3(4.5, STOREY_VILLA, 11.5), Color(0.3, 0.24, 0.2))
	for side in [-1.0, 1.0]:
		var foot := Vector3(side * 5.6, 0, 19.2)
		var head := Vector3(side * 5.6, STOREY_VILLA, 11.6)
		_steps(foot, head, 2.0, "marble", marble, 0.0)
		_handrail(foot, head, -side * 0.97, Color(0.3, 0.24, 0.2))
		_register(Vector3(side * 5.6, 1.0, 15.4), Vector3(2.0, 2.0, 7.6))
		_link(PackedVector3Array([Vector3(side * 5.5, 0, 20.0), Vector3(side * 5.5, 0, 19.2), Vector3(side * 5.5, STOREY_VILLA, 11.6), Vector3(side * 5.5, STOREY_VILLA, 11.0)]), 2.0, ground, upper)
		# Doors up there that stay shut.
		_part("panelwood", Vector3(side * 3.2, STOREY_VILLA + 1.2, 8.24), Vector3(1.1, 2.4, 0.08), Color(0.36, 0.28, 0.22))
		_part("panelwood", Vector3(side * 3.2, STOREY_VILLA + 2.5, 8.25), Vector3(1.4, 0.16, 0.1), Color(0.3, 0.23, 0.18))
		# Beside the way in: a console with a vase, a bust on a plinth.
		_against("hall", EAST if side > 0 else WEST, 15.0, "ClassicConsole_01", {"solid": true})
		_model("antique_ceramic_vase_01", _face_point(hall, EAST if side > 0 else WEST, 15.0, 0.95, -0.34), 0.0, {"height": 0.55, "solid": false, "far": 30.0})
		_plinth(Vector3(side * 2.4, 0, 9.0), 1.2, "marble_bust_01", 0.75, 0.0)
		# (No picture over the console: the flight up to the gallery runs in front of it.)
	_carpet(Vector3(0, 0, 15.2), Vector2(2.4, 12.6), Color(0.42, 0.08, 0.08))
	_painting("hall", NORTH, 0.0, 2.6, 6.4)
	_light(Vector3(0, 3.4, 9.6), Color("ffd7a3"), 1.2, 7.0, false, 0.0, 0.3, LAMP_FADE)
	_light(Vector3(0, STOREY_VILLA + 2.6, 9.8), Color("ffd7a3"), 1.2, 8.0, false, 0.0, 0.3, LAMP_FADE)

func _villa_rooms() -> void:
	_chunk("Rooms")
	var salon: Dictionary = room_of["salon"]
	var dining: Dictionary = room_of["dining"]
	var kitchen: Dictionary = room_of["kitchen"]
	# --- the salon: seats around the fire
	_fireplace("salon", WEST, 16.0)
	_carpet(Vector3(-19.4, 0, 16.0), Vector2(6.4, 5.0), Color(0.2, 0.26, 0.3))
	_model("sofa_03", Vector3(-17.2, 0, 16.0), -PI / 2, {})
	_model("sofa_02", Vector3(-20.4, 0, 19.3), PI, {})
	_model("ArmChair_01", Vector3(-20.6, 0, 12.8), 0.0, {})
	_model("WoodenTable_02", Vector3(-20.4, 0, 16.0), 0.0, {"height": 0.5})
	_against("salon", NORTH, -21.6, "GothicCabinet_01")
	_against("salon", NORTH, -11.0, "ClassicConsole_01")
	_model("brass_candleholders", _face_point(salon, NORTH, -11.0, 0.95, -0.34), 0.0, {"width": 0.8, "solid": false, "far": 30.0})
	_painting("salon", NORTH, -11.0, 1.6, 2.5)
	# (On the chimney breast over the fire, which stands 0.2 m out of the wall.)
	_painting("salon", WEST, 16.0, 1.5, 3.2, VillaPictures.BOYS_SPOT, 0.21)
	_painting("salon", EAST, 13.0, 2.0, 2.4)
	# --- the gallery of pictures
	for at in [9.5, 12.5, 20.5, 22.6]:
		_painting("galerie", NORTH, at, 1.5, 2.3)
	_painting("galerie", EAST, 15.0, 1.9, 2.4)
	for at in [15.75]:
		_painting("galerie", SOUTH, at, 1.7, 2.4)
	_painting("galerie", WEST, 12.0, 2.2, 2.4)
	for spot in [Vector3(11.5, 0, 15.0), Vector3(19.5, 0, 15.0)]:
		_plinth(spot, 1.15, "marble_bust_01", 0.75, PI / 2)
	_plinth(Vector3(15.5, 0, 15.0), 0.9, "horse_statue_01", 1.3, 0.0, 1.1)
	_carpet(Vector3(15.5, 0, 15.0), Vector2(11.0, 3.4), Color(0.18, 0.22, 0.18))
	_against("galerie", EAST, 20.6, "vintage_cabinet_01")
	_against("galerie", SOUTH, 15.75, "sofa_02", {"solid": "low"}, 0.1)
	# --- the library
	_bookcase("library", WEST, 0.4, 3.6)
	_bookcase("library", WEST, 6.2, 7.6)
	_bookcase("library", WEST, -3.6, -2.2)
	_bookcase("library", NORTH, -11.9, -10.4)
	_bookcase("library", SOUTH, -23.3, -18.2)
	_bookcase("library", SOUTH, -15.8, -10.4)
	_carpet(Vector3(-17.5, 0, 2.2), Vector2(6.0, 4.4), Color(0.3, 0.12, 0.1))
	_table(Vector3(-17.5, 0, 2.2), Vector3(2.6, 0.78, 1.2), Color(0.3, 0.22, 0.17))
	_model("dining_chair_02", Vector3(-17.5, 0, 3.3), PI, {"solid": false})
	_model("ArmChair_01", Vector3(-21.8, 0, 5.4), PI * 0.75, {})
	_model("desk_lamp_arm_01", Vector3(-18.3, 0.78, 2.1), 1.0, {"height": 0.6, "solid": false, "far": 25.0})
	_light(Vector3(-18.0, 1.5, 2.2), Color("ffd29a"), 0.9, 4.5, false, 0.0, 0.4, LAMP_FADE)
	# --- the dining room: the long table, and the mirror on the north wall
	_carpet(Vector3(0, 0, 2.4), Vector2(11.0, 5.2), Color(0.28, 0.1, 0.1))
	_part("panelwood", Vector3(0, 0.76, 2.4), Vector3(8.4, 0.08, 1.6), Color(0.34, 0.25, 0.19))
	for x in [-3.6, 0.0, 3.6]:
		_part("panelwood", Vector3(x, 0.36, 2.4), Vector3(0.5, 0.72, 0.9), Color(0.28, 0.2, 0.15))
	for x in [-3.2, -1.6, 0.0, 1.6, 3.2]:
		_model("dining_chair_02", Vector3(x, 0, 1.25), 0.0, {"solid": false, "far": 40.0})
		_model("dining_chair_02", Vector3(x, 0, 3.55), PI, {"solid": false, "far": 40.0})
	_solid(Vector3(0, 0.45, 2.4), Vector3(8.6, 0.9, 3.1))
	for x in [-2.2, 2.2]:
		_model("brass_candleholders", Vector3(x, 0.8, 2.4), 0.0, {"width": 0.7, "solid": false, "far": 30.0})
		_light(Vector3(x, 1.5, 2.4), Color("ffbd75"), 0.8, 4.0, false, 0.25, 0.4, LAMP_FADE)
	_against("dining", SOUTH, -6.0, "GothicCommode_01")
	_against("dining", SOUTH, 6.0, "GothicCommode_01")
	_painting("dining", SOUTH, -6.0, 1.6, 2.5)
	_painting("dining", SOUTH, 6.0, 1.6, 2.5)
	_painting("dining", WEST, 5.6, 1.8, 2.4)
	_painting("dining", EAST, 5.6, 1.8, 2.4)
	# The lock that opens the mirror: a small panel beside it.
	_face_box(dining, NORTH, "plate", 1.55, 1.85, 1.2, 1.6, -0.04, 0.0, Color("16191b"))
	_face_glow(dining, NORTH, 1.6, 1.8, 1.42, 1.55, -0.046, -0.04, Color("ff5a3c"), 2.4)
	# --- the kitchen
	_counter("kitchen", NORTH, 10.6, 23.4, Color(0.42, 0.36, 0.3), Color(0.7, 0.69, 0.66))
	_counter("kitchen", WEST, 4.2, 7.4, Color(0.42, 0.36, 0.3), Color(0.7, 0.69, 0.66))
	_table(Vector3(17.0, 0, 2.0), Vector3(3.4, 0.86, 1.3), Color(0.36, 0.3, 0.24))
	_against("kitchen", SOUTH, 21.5, "steel_frame_shelves_01", {"height": 2.1})
	_against("kitchen", SOUTH, 12.6, "Shelf_01")
	_model("Barrel_01", Vector3(22.6, 0, -2.6), 0.4, {})
	_model("barrel_03", Vector3(22.7, 0, -1.6), 1.3, {})
	_model("plastic_crate_02", Vector3(21.6, 0, -3.0), 0.2, {"scale": 1.4})
	_face_box(kitchen, NORTH, "steel", 16.2, 17.8, 0.92, 0.98, -0.6, -0.05, Color("3a3d3f"))
	_face_box(kitchen, NORTH, "plain", 16.4, 17.6, 2.0, 2.5, -0.5, 0.0, Color("2a2c2d"))
	_dress_villa()

## Curtains drawn back at a window of a room, under a wooden pelmet.
func _curtains(room_id: String, side: int, at: float, wide: float, head: float, cloth: Color) -> void:
	var room: Dictionary = room_of[room_id]
	for edge in [-1.0, 1.0]:
		var a: float = at + edge * (wide * 0.5 + 0.22)
		_face_box(room, side, "velvet", a - 0.24, a + 0.24, 0.06, head + 0.22, -0.16, -0.07, _vary(cloth, 0.02))
		_face_box(room, side, "velvet", a - 0.15, a + 0.15, 0.4, head, -0.2, -0.16, cloth.darkened(0.14))
	_face_box(room, side, "panelwood", at - wide * 0.5 - 0.56, at + wide * 0.5 + 0.56, head + 0.2, head + 0.4, -0.22, 0.0, Color(0.3, 0.23, 0.18))

## A lamp on a wall of the house: a brass arm, a shade that glows, a little warm light.
func _sconce(room_id: String, side: int, a: float, high: float = 2.3) -> void:
	var room: Dictionary = room_of[room_id]
	_face_box(room, side, "metal", a - 0.045, a + 0.045, high - 0.18, high + 0.02, -0.13, 0.0, Color(0.5, 0.4, 0.2))
	_face_glow(room, side, a - 0.075, a + 0.075, high + 0.02, high + 0.2, -0.21, -0.07, Color("ffcf8f"), 4.4)
	var lamp := _light(_face_point(room, side, a, high + 0.1, -0.55), Color("ffc27a"), 1.5, 6.2, false, 0.08, 0.5, LAMP_FADE)
	lamp.omni_attenuation = 1.4

## A floodlight on a stand, aimed at `target`: its beam stands in the haze of the park.
func _floodlight(pos: Vector3, target: Vector3) -> void:
	var head := pos + Vector3(0, 2.5, 0)
	for k in range(3):
		var turn := TAU * k / 3.0 + 0.4
		_pipe(pos + Vector3(cos(turn) * 0.6, 0, sin(turn) * 0.6), pos + Vector3(0, 1.5, 0), 0.025, Color("15171a"), 6)
	_pipe(pos + Vector3(0, 1.5, 0), head, 0.03, Color("15171a"), 6)
	var aim := (target - head).normalized()
	var turn_to := Basis.looking_at(aim, Vector3.UP)
	batch.box(mats["metal"], head, Vector3(0.5, 0.36, 0.24), Color("17191b"), turn_to)
	batch.box(mats["glow"], head + aim * 0.125, Vector3(0.42, 0.28, 0.012), Color(1.0, 0.95, 0.84), turn_to)
	_spot(head + aim * 0.2, aim, Color("fff1d6"), 16.0, 52.0, 24.0, 0.03, 2.4, 160.0)
	_round_solid(pos, 0.3, 2.6)

## What makes the house a house somebody lived in, and one the guards held until tonight.
func _dress_villa() -> void:
	var red := Color(0.36, 0.08, 0.08)
	var green := Color(0.1, 0.24, 0.17)
	for at in [-4.3, 4.3]:
		_curtains("hall", SOUTH, at, 1.4, 3.4, red)
	_curtains("salon", WEST, 11.5, 1.5, 3.4, green)
	for at in [-6.5, 6.5]:
		_curtains("dining", NORTH, at, 1.5, 3.4, red)
	for at in [12.0, 18.0]:
		_curtains("galerie", EAST, at, 1.5, 3.4, green)
	for entry in [["hall", EAST, 18.2, 2.5], ["hall", WEST, 18.2, 2.5], ["hall", SOUTH, -2.45, 2.5], ["hall", SOUTH, 2.45, 2.5], ["salon", NORTH, -14.4, 2.3], ["salon", SOUTH, -15.75, 2.3], ["salon", EAST, 17.0, 2.3],
			["galerie", NORTH, 15.0, 2.3], ["galerie", NORTH, 18.7, 2.3], ["galerie", WEST, 16.6, 2.3], ["library", NORTH, -15.0, 2.3], ["dining", SOUTH, -3.2, 2.3], ["dining", SOUTH, 3.2, 2.3], ["dining", NORTH, -4.4, 2.3]]:
		_sconce(str(entry[0]), int(entry[1]), float(entry[2]), float(entry[3]))
	_fireplace("library", EAST, 5.6)
	# --- more places to sit: a second round in the salon, two chairs at the library's fire,
	# benches before the pictures
	_carpet(Vector3(-11.6, 0, 13.6), Vector2(5.4, 4.6), Color(0.3, 0.1, 0.1))
	_model("sofa_02", Vector3(-11.6, 0, 11.7), 0.0, {})
	_model("ArmChair_01", Vector3(-13.8, 0, 14.2), PI / 2, {})
	_model("ArmChair_01", Vector3(-9.4, 0, 14.2), -PI / 2, {})
	_model("WoodenTable_02", Vector3(-11.6, 0, 13.9), 0.0, {"height": 0.5})
	_model("antique_ceramic_vase_01", Vector3(-11.6, 0.5, 13.9), 0.0, {"height": 0.4, "solid": false, "far": 30.0})
	_against("salon", EAST, 10.4, "GothicCommode_01")
	_plant(Vector3(-23.0, 0, 21.0), 1.6)
	_plant(Vector3(-8.0, 0, 9.0), 1.5)
	_model("ArmChair_01", Vector3(-12.6, 0, 4.2), PI / 2, {})
	_model("ArmChair_01", Vector3(-12.6, 0, 6.6), PI / 2, {})
	_model("WoodenTable_02", Vector3(-13.2, 0, 5.4), 0.0, {"height": 0.5})
	_model("sofa_02", Vector3(11.0, 0, 11.4), PI, {})
	_model("sofa_02", Vector3(20.4, 0, 11.4), PI, {})
	_plant(Vector3(8.0, 0, 18.4), 1.6)
	_plant(Vector3(23.0, 0, 9.0), 1.6)
	# --- the post of the guards under the gallery: a table with their radio, what they had left
	_table(Vector3(-5.2, 0, 9.4), Vector3(1.8, 0.78, 0.8), Color(0.24, 0.26, 0.2))
	_model("vintage_radio_transceiver", Vector3(-5.6, 0.78, 9.3), 0.2, {"width": 0.6, "solid": false, "far": 30.0})
	_papers(Transform3D(Basis(Vector3.UP, 0.3), Vector3(-4.8, 0.79, 9.45)), Vector3.ZERO, 5, 0.3)
	_glow_box(Vector3(-4.5, 0.86, 9.2), Vector3(0.08, 0.14, 0.08), Color("ffd08a"), 4.5)
	_light(Vector3(-4.5, 1.1, 9.4), Color("ffc884"), 0.9, 4.5, false, 0.1, 0.5, LAMP_FADE)
	_crate(Vector3(5.0, 0, 9.3), Vector3(1.1, 0.7, 0.8), Color("4d5a46"), 0.1)
	_crate(Vector3(5.1, 0.72, 9.3), Vector3(0.7, 0.45, 0.6), Color("56624a"), 0.4, false)
	_crate(Vector3(6.1, 0, 10.1), Vector3(0.8, 0.55, 0.6), Color("5a4a36"), 1.0)
	for k in range(3):
		_model("ammo_box", Vector3(4.2 + k * 0.24, 0, 10.4 + k * 0.1), 0.4 * k, {"scale": 1.6, "solid": false, "far": 25.0})
	# --- what happened here
	_blot(Vector3(-11.0, 0, 18.6), 1.0, 0.7)
	_smear(Vector3(-10.6, 0, 18.9), Vector3(-7.6, 0, 20.4), 0.28)
	_blot(Vector3(13.0, 0, 20.2), 0.9, 0.6)
	_blot(Vector3(2.4, 0, -1.5), 0.8, 0.6)
	_chair(Vector3(4.6, 0, 4.6), 2.2, Color(0.3, 0.22, 0.17), true)
	_litter(Vector3(-16.4, 0.016, 3.6), 1.2, 9)
	_litter(Vector3(4.2, 0, 17.2), 0.9, 6)
	_villa_rich()

# ---------------------------------------------------------------- the rooms, second pass

## Beams under the ceiling of a room, crossing one another: coffers.
func _coffers(room_id: String, gap: float = 2.8, deep: float = 0.22, wide: float = 0.24, material: String = "panelwood", color: Color = Color(0.3, 0.23, 0.18)) -> void:
	var room: Dictionary = room_of[room_id]
	var inner: Rect2 = room.inner
	var top := float(room.y) + float(room.height)
	var nx := maxi(1, roundi(inner.size.x / gap))
	var nz := maxi(1, roundi(inner.size.y / gap))
	for i in range(1, nx):
		_part(material, Vector3(inner.position.x + i * inner.size.x / nx, top - deep * 0.5 + 0.01, inner.get_center().y), Vector3(wide, deep + 0.02, inner.size.y + 0.04), color)
	for k in range(1, nz):
		_part(material, Vector3(inner.get_center().x, top - deep * 0.5 + 0.016, inner.position.y + k * inner.size.y / nz), Vector3(inner.size.x + 0.04, deep + 0.012, wide - 0.03), color.darkened(0.08))

## Raised panels in the wainscot of a wooden room, on every wall; left out at its doors
## and windows and where `skip` says ([side, from, to]: e.g. a door that is cut later).
func _wainscot_panels(room_id: String, skip: Array = []) -> void:
	var room: Dictionary = room_of[room_id]
	var inner: Rect2 = room.inner
	var wood: Color = (_look(room).get("wood", Color(0.62, 0.56, 0.5)) as Color).darkened(0.34)
	for which in [NORTH, EAST, SOUTH, WEST]:
		var side: int = which
		var along_x := side == NORTH or side == SOUTH
		var from := inner.position.x if along_x else inner.position.y
		var to := inner.end.x if along_x else inner.end.y
		var cuts: Array = []
		for gap in room.open[side]:
			if float(gap[2]) < 1.2:
				cuts.append([float(gap[0]) - 0.24, float(gap[1]) + 0.24])
		for entry in skip:
			if int(entry[0]) == side:
				cuts.append([float(entry[1]), float(entry[2])])
		cuts.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
		cuts.append([to - 0.1, to + 1.0])
		var cursor := from + 0.1
		for cut in cuts:
			var end := minf(float(cut[0]), to - 0.1)
			if end - cursor > 0.7:
				var count := maxi(1, roundi((end - cursor) / 1.25))
				var wide := (end - cursor) / count
				for i in range(count):
					var a := cursor + i * wide + 0.12
					var b := cursor + (i + 1) * wide - 0.12
					_face_box(room, side, "panelwood", a, a + 0.035, 0.28, 1.12, -0.047, 0.01, wood)
					_face_box(room, side, "panelwood", b - 0.035, b, 0.28, 1.12, -0.047, 0.01, wood)
					_face_box(room, side, "panelwood", a + 0.035, b - 0.035, 0.28, 0.315, -0.045, 0.01, wood)
					_face_box(room, side, "panelwood", a + 0.035, b - 0.035, 1.085, 1.12, -0.045, 0.01, wood)
			cursor = maxf(cursor, float(cut[1]))

## A carved head over a door, on the face of the wall that looks into a room.
func _overdoor(room_id: String, side: int, at: float, wide: float, tall: float = DOOR_TALL) -> void:
	var room: Dictionary = room_of[room_id]
	var wood := Color(0.3, 0.23, 0.18)
	var half := wide * 0.5 + 0.27
	_face_box(room, side, "panelwood", at - half, at + half, tall + 0.2, tall + 0.6, -0.06, 0.01, wood)
	_face_box(room, side, "panelwood", at - half + 0.1, at + half - 0.1, tall + 0.27, tall + 0.53, -0.075, -0.05, wood.lightened(0.14))
	_face_box(room, side, "panelwood", at - half - 0.1, at + half + 0.1, tall + 0.58, tall + 0.7, -0.17, 0.01, wood.darkened(0.1))

## The moon through a window of the house: a cold pool on the floor before it, and its
## shaft in the dust.
func _moon_pool(room_id: String, side: int, at: float, high: float = 3.0) -> void:
	var room: Dictionary = room_of[room_id]
	var out: Vector2 = OUT[side]
	_spot(_face_point(room, side, at, high, -0.3), Vector3(-out.x, -1.1, -out.y), Color("7fa8ff"), 7.5, 8.5, 26.0, 0.0, 2.2, LAMP_FADE)

## Planks nailed across a window from the inside: somebody tried to hold the house.
func _boarded(room_id: String, side: int, at: float, wide: float, sill: float, head: float) -> void:
	var room: Dictionary = room_of[room_id]
	var count := maxi(3, roundi((head - sill) / 0.55))
	var a := at - wide * 0.5 - 0.3
	var b := at + wide * 0.5 + 0.3
	for i in range(count):
		var y := sill + (i + 0.5) * (head - sill) / count + random.randf_range(-0.07, 0.07)
		var front := -0.092 - i * 0.004
		var tilt := random.randf_range(-7.0, 7.0)
		_part("panelwood", _face_centre(room, side, a, b, y - 0.09, y + 0.09, front, front + 0.032), _face_size(side, a, b, y - 0.09, y + 0.09, front, front + 0.032), _vary(Color(0.52, 0.44, 0.36), 0.04), Vector3(0, 0, tilt) if (side == NORTH or side == SOUTH) else Vector3(tilt, 0, 0))

## A table thrown on its side as cover: its top towards local +z, its legs behind it.
func _toppled_table(pos: Vector3, yaw: float, long: float = 1.9) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	var wood := Color(0.34, 0.25, 0.19)
	_placed(frame, "panelwood", Vector3(0, 0.47, 0.0), Vector3(long, 0.94, 0.06), wood, Vector3(-8, 0, 0))
	for x in [-1.0, 1.0]:
		for y in [0.16, 0.8]:
			_placed(frame, "panelwood", Vector3(float(x) * (long * 0.5 - 0.12), float(y), -0.38), Vector3(0.07, 0.07, 0.72), wood.darkened(0.2), Vector3(-8, 0, 0))
	_solid(pos + Vector3(0, 0.47, 0) + frame.basis * Vector3(0, 0, -0.2), Vector3(long, 0.94, 0.8), true, yaw)

## The house inside, second pass: ceilings, panelling, heads over the doors, the moon in
## the windows, and more of what happened here.
func _villa_rich() -> void:
	var hall: Dictionary = room_of["hall"]
	var stone := Color(0.86, 0.84, 0.8)
	# --- ceilings: dark coffers in the rooms, white ones high over the hall
	for id in ["salon", "galerie", "dining", "library"]:
		_coffers(str(id))
	_coffers("hall", 3.4, 0.34, 0.36, "plaster", Color(0.8, 0.77, 0.7))
	# --- panels in the wainscot, heads over the doors
	_wainscot_panels("salon")
	_wainscot_panels("galerie")
	_wainscot_panels("library")
	_wainscot_panels("dining", [[NORTH, -1.6, 1.6]])
	for entry in [["hall", NORTH, 0.0, 2.4, 3.0], ["dining", SOUTH, 0.0, 2.4, 3.0], ["hall", WEST, 20.5, 1.8, DOOR_TALL], ["salon", EAST, 20.5, 1.8, DOOR_TALL], ["hall", EAST, 20.5, 1.8, DOOR_TALL], ["galerie", WEST, 20.5, 1.8, DOOR_TALL],
			["salon", NORTH, -17.0, 1.8, DOOR_TALL], ["library", SOUTH, -17.0, 1.8, DOOR_TALL], ["dining", WEST, 2.0, 1.8, DOOR_TALL], ["library", EAST, 2.0, 1.8, DOOR_TALL], ["dining", EAST, 2.0, 1.8, DOOR_TALL],
			["galerie", NORTH, 17.0, 1.8, DOOR_TALL]]:
		_overdoor(str(entry[0]), int(entry[1]), float(entry[2]), float(entry[3]), float(entry[4]))
	# --- the hall: pilasters and a string course on its long walls, pictures high up
	for which in [EAST, WEST]:
		var side: int = which
		for z in [11.9, 17.2, 21.3]:
			var at: float = z
			_face_box(hall, side, "marble", at - 0.24, at + 0.24, 4.5, 8.19, -0.06, 0.02, stone.darkened(0.05))
			_face_box(hall, side, "marble", at - 0.3, at + 0.3, 7.9, 8.17, -0.11, 0.02, stone)
			_face_box(hall, side, "marble", at - 0.29, at + 0.29, 4.5, 4.72, -0.1, 0.02, stone)
		_face_box(hall, side, "marble", 11.62, 21.78, 4.36, 4.51, -0.085, 0.02, stone.darkened(0.1))
		_painting("hall", side, 14.55, 2.8, 6.3)
	_face_box(hall, SOUTH, "marble", -6.7, 6.7, 4.366, 4.504, -0.085, 0.02, stone.darkened(0.1))
	# --- the moon in the windows
	for entry in [["salon", WEST, 11.5], ["library", WEST, -1.0], ["library", WEST, 5.0], ["library", NORTH, -13.0], ["dining", NORTH, -6.5], ["dining", NORTH, 6.5], ["galerie", EAST, 12.0], ["galerie", EAST, 18.0]]:
		_moon_pool(str(entry[0]), int(entry[1]), float(entry[2]))
	for x in [-4.3, 4.3]:
		_moon_pool("hall", SOUTH, float(x))
	# --- the hall: its second chandelier has come down, and still burns
	var wreck := Vector3(3.4, 0, 15.0)
	var fallen := _model("Chandelier_01", wreck + Vector3(-0.5, 0.42, 0), 0.6, {"height": 1.2, "solid": false, "far": 40.0})
	fallen.rotation.z = deg_to_rad(-68.0)
	_solid(wreck + Vector3(0, 0.4, 0), Vector3(1.5, 0.8, 1.3))
	batch.cylinder(mats["metal"], wreck + Vector3(0, 6.9, 0), 0.02, 0.02, 1.4, Color("15171a"), 6)
	for k in range(28):
		var turn := random.randf() * TAU
		var far := random.randf_range(0.5, 1.9)
		_part("plain", wreck + Vector3(cos(turn) * far, 0.012, sin(turn) * far), Vector3(random.randf_range(0.03, 0.09), 0.012, random.randf_range(0.02, 0.06)), Color(0.78, 0.82, 0.84), Vector3(0, random.randf_range(0, 180), 0))
	_light(wreck + Vector3(0, 0.7, 0), Color("ffc27a"), 1.3, 5.0, false, 0.55, 0.6, LAMP_FADE)
	_blot(wreck + Vector3(-1.3, 0, 1.5), 0.8, 0.55)
	# --- the dining room: the table was laid for ten, and nobody cleared it
	_part("velvet", Vector3(0, 0.803, 2.4), Vector3(8.0, 0.018, 0.5), Color(0.34, 0.07, 0.07))
	for x in [-3.2, -1.6, 0.0, 1.6, 3.2]:
		for z in [1.92, 2.88]:
			var seat := Vector3(float(x), 0.795, float(z))
			batch.cylinder(mats["marble"], seat, 0.14, 0.15, 0.022, Color(0.86, 0.85, 0.82), 12)
			batch.cylinder(mats["plain"], seat + Vector3(0.24, 0, 0.06 if float(z) < 2.4 else -0.06), 0.03, 0.036, 0.15, Color(0.56, 0.62, 0.66), 6)
	_blot(Vector3(0.8, 0.806, 2.45), 0.42, 0.2)
	_smear(Vector3(1.4, 0, 5.3), Vector3(0.5, 0, 7.5), 0.24)
	_chair(Vector3(-4.6, 0, 4.9), 0.9, Color(0.3, 0.22, 0.17), true)
	# --- the library: a ladder at the shelves, books on the floor
	var rail := Color(0.34, 0.26, 0.2)
	for z in [1.55, 2.05]:
		_pipe(Vector3(-22.55, 0.0, float(z)), Vector3(-23.3, 2.96, float(z)), 0.025, rail, 6)
	for k in range(8):
		var up := (k + 0.6) / 8.6
		_pipe(Vector3(-22.55, 0.0, 1.55).lerp(Vector3(-23.3, 2.96, 1.55), up), Vector3(-22.55, 0.0, 2.05).lerp(Vector3(-23.3, 2.96, 2.05), up), 0.016, rail, 6)
	_solid(Vector3(-22.95, 1.0, 1.8), Vector3(0.8, 2.0, 0.6))
	var spines := [Color("5a1f1c"), Color("23382c"), Color("2a2f4a"), Color("6a5a34"), Color("3d2a1c")]
	for stack in [Vector3(-19.6, 0, 4.4), Vector3(-15.2, 0, 0.6), Vector3(-21.6, 0, -1.2)]:
		var foot: Vector3 = stack
		for k in range(3 + random.randi() % 4):
			_part("plain", foot + Vector3(random.randf_range(-0.02, 0.02), 0.024 + k * 0.042, random.randf_range(-0.02, 0.02)), Vector3(0.24, 0.04, 0.17), _vary(spines[random.randi() % spines.size()], 0.03), Vector3(0, random.randf_range(-25, 25), 0))
	# --- the kitchen: white beams, pans over the table, and what was cut up on it last
	_coffers("kitchen", 2.3, 0.18, 0.2, "plaster", Color(0.7, 0.68, 0.62))
	_part("metal", Vector3(17.0, 2.5, 2.0), Vector3(2.9, 0.04, 0.06), Color("1b1c1b"))
	for x in [-1.3, 1.3]:
		batch.cylinder(mats["metal"], Vector3(17.0 + float(x), 2.5, 2.0), 0.015, 0.015, 1.92, Color("1b1c1b"), 6)
	for k in range(6):
		var pan := Vector3(15.85 + k * 0.46, 0, 2.0)
		batch.cylinder(mats["metal"], pan + Vector3(0, 2.2, 0), 0.008, 0.008, 0.3, Color("1b1c1b"), 4)
		batch.cylinder(mats["metal"], pan + Vector3(0, 2.1 - (k % 3) * 0.03, 0), 0.11 + (k % 2) * 0.03, 0.14 + (k % 2) * 0.03, 0.17, Color(0.62, 0.36, 0.22) if k % 3 != 1 else Color(0.3, 0.3, 0.31), 10)
	_part("panelwood", Vector3(17.5, 0.878, 2.05), Vector3(0.6, 0.03, 0.4), Color(0.6, 0.5, 0.38), Vector3(0, 12, 0))
	_blot(Vector3(16.6, 0.86, 2.0), 0.4, 0.24)
	_blot(Vector3(18.1, 0, 3.4), 0.7, 0.5)
	_smear(Vector3(18.4, 0, 3.8), Vector3(20.6, 0, 5.2), 0.26)
	# --- more books in the library
	_bookcase("library", NORTH, -19.85, -18.3)
	_bookcase("library", EAST, -3.3, 0.6)
	# --- the salon: somebody held the garden door from behind a table
	_toppled_table(Vector3(-12.0, 0, 19.8), 0.0)
	for k in range(24):
		_part("metal", Vector3(-12.3 + random.randf_range(-1.3, 1.3), 0.012, 18.8 + random.randf_range(-0.7, 0.7)), Vector3(0.045, 0.014, 0.014), Color(0.78, 0.6, 0.25), Vector3(0, random.randf_range(0, 180), 0))
	# --- the gallery of pictures: a plinth has gone over, its bust lies beside it
	_part("marble", Vector3(17.6, 0.262, 17.6), Vector3(1.15, 0.5, 0.5), Color(0.8, 0.79, 0.76), Vector3(0, 28, 0))
	_solid(Vector3(17.6, 0.26, 17.6), Vector3(1.15, 0.5, 0.5), true, deg_to_rad(28.0))
	var bust := _model("marble_bust_01", Vector3(18.7, 0.2, 17.1), 0.5, {"height": 0.75, "solid": false, "far": 40.0})
	bust.rotation.x = -PI / 2
	for k in range(9):
		_part("marble", Vector3(18.4 + random.randf_range(-0.6, 0.6), 0.03, 17.3 + random.randf_range(-0.5, 0.5)), Vector3(random.randf_range(0.04, 0.12), 0.04, random.randf_range(0.04, 0.1)), Color(0.8, 0.79, 0.76), Vector3(random.randf_range(-20, 20), random.randf_range(0, 180), 0))
	_blot(Vector3(16.6, 0, 18.3), 0.7, 0.45)
	# --- windows somebody boarded up
	_boarded("kitchen", NORTH, 14.0, 1.5, 1.1, 3.2)
	_boarded("kitchen", NORTH, 20.0, 1.5, 1.1, 3.2)
	_boarded("library", NORTH, -21.0, 1.5, 0.9, 3.4)
	# --- more that is heavy: cabinets against the flanks of the stairs, a commode between the
	# garden doors of the salon, plinths in the gallery
	_model("GothicCabinet_01", Vector3(-4.28, 0, 15.4), PI / 2, {})
	# --- two horses of stone beside the way in, where the moon falls on them
	for edge in [-1.0, 1.0]:
		_plinth(Vector3(float(edge) * 3.1, 0, 20.9), 1.0, "horse_statue_01", 1.3, PI, 0.9)
	# --- up on the gallery: a runner, a console with candles between the doors that stay shut
	_carpet(Vector3(0, STOREY_VILLA + 0.018, 10.2), Vector2(10.4, 1.5), Color(0.42, 0.08, 0.08))
	_against("gallery", NORTH, 0.0, "ClassicConsole_01")
	_model("brass_candleholders", _face_point(room_of["gallery"], NORTH, 0.0, 0.95, -0.34), 0.0, {"width": 0.8, "solid": false, "far": 30.0})
	_model("vintage_cabinet_01", Vector3(4.28, 0, 12.6), -PI / 2, {})
	_against("salon", SOUTH, -15.75, "GothicCommode_01")
	for spot in [Vector3(13.6, 0, 21.1), Vector3(17.9, 0, 21.1)]:
		_plinth(spot, 1.1, "antique_ceramic_vase_01", 0.7, 0.0, 0.55)

# ---------------------------------------------------------------- the park and the front, second pass

## A clipped cone of yew on a short stem, in a stone tub if `tub`: the dark shapes before
## the lit front.
func _topiary(pos: Vector3, tall: float = 3.0, radius: float = 0.8, tub: bool = false) -> void:
	var foot := pos
	if tub:
		_part("marble", pos + Vector3(0, 0.27, 0), Vector3(0.86, 0.58, 0.86), Color(0.6, 0.59, 0.56))
		_part("marble", pos + Vector3(0, 0.56, 0), Vector3(0.96, 0.08, 0.96), Color(0.68, 0.67, 0.64))
		_solid(pos + Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 0.9))
		foot = pos + Vector3(0, 0.55, 0)
	else:
		_round_solid(pos, radius * 0.6, 2.0)
	batch.cylinder(mats["panelwood"], foot, 0.07, 0.07, 0.5, Color(0.3, 0.24, 0.2), 6)
	batch.cylinder(mats["lawn"], foot + Vector3(0, 0.35, 0), radius, 0.05, tall - 0.35, Color(0.15, 0.23, 0.15), 12)

## A bench of the park: wooden slats on iron ends. The seat faces local +z.
func _park_bench(pos: Vector3, yaw: float) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	var iron := Color("15171a")
	var wood := Color(0.44, 0.36, 0.28)
	for edge in [-1.0, 1.0]:
		var x: float = float(edge) * 0.82
		_placed(frame, "metal", Vector3(x, 0.21, 0.0), Vector3(0.06, 0.46, 0.5), iron)
		_placed(frame, "metal", Vector3(x, 0.66, -0.24), Vector3(0.05, 0.5, 0.05), iron)
		_placed(frame, "metal", Vector3(x, 0.62, 0.02), Vector3(0.07, 0.04, 0.5), iron)
	for k in range(4):
		_placed(frame, "panelwood", Vector3(0, 0.45, -0.17 + k * 0.125), Vector3(1.8, 0.035, 0.1), wood)
	for k in range(3):
		_placed(frame, "panelwood", Vector3(0, 0.58 + k * 0.13, -0.225), Vector3(1.8, 0.1, 0.03), wood)
	_solid(pos + Vector3(0, 0.45, 0), Vector3(1.8, 0.9, 0.5), true, yaw)

## A stone balustrade from one spot to another (along x or along z): piers, balusters and a
## rail. `first` and `last` say whether a pier stands at either end.
func _balustrade(from: Vector3, to: Vector3, solid: bool = true, first: bool = true, last: bool = true) -> void:
	var stone := Color(0.76, 0.75, 0.72)
	var span := to - from
	var long := span.length()
	var dir := span / long
	var mid := (from + to) * 0.5
	var along := Vector3(absf(dir.x), 0, absf(dir.z))
	var across := Vector3(absf(dir.z), 0, absf(dir.x))
	_part("marble", mid + Vector3(0, 0.08, 0), along * long + across * 0.34 + Vector3(0, 0.2, 0), stone.darkened(0.1))
	_part("marble", mid + Vector3(0, 0.9, 0), along * (long + 0.08) + across * 0.42 + Vector3(0, 0.12, 0), stone)
	var bays := maxi(1, roundi(long / 3.4))
	var piers: Array[float] = []
	for i in range(bays + 1):
		if (i == 0 and not first) or (i == bays and not last):
			continue
		piers.append(long * i / bays)
		var at := from + dir * (long * i / bays)
		_part("marble", at + Vector3(0, 0.49, 0), Vector3(0.4, 1.02, 0.4), stone.darkened(0.04))
		_part("marble", at + Vector3(0, 1.03, 0), Vector3(0.5, 0.08, 0.5), stone)
	var count := maxi(1, roundi(long / 0.3))
	for i in range(count):
		var way := long * (i + 0.5) / count
		var free := true
		for pier in piers:
			if absf(pier - way) < 0.3:
				free = false
		if free:
			_part("marble", from + dir * way + Vector3(0, 0.51, 0), Vector3(0.12, 0.68, 0.12), stone)
	if solid:
		_solid(mid + Vector3(0, 0.5, 0), along * long + across * 0.36 + Vector3(0, 1.0, 0))

## What a window of the house has on its outside: a stone surround with a sill and a small
## cornice, and shutters folded back. (Everything reaches a little into the wall, so that
## no back lies in the wall's own plane.)
func _window_dress(room_id: String, side: int, at: float, wide: float, sill: float, head: float, shutters: bool = true) -> void:
	var room: Dictionary = room_of[room_id]
	var skin := HALF + 0.25
	var back := skin - 0.03
	var half := wide * 0.5
	var green := Color(0.13, 0.2, 0.17)
	for edge in [-1.0, 1.0]:
		var e: float = edge
		var a0: float = at + e * (half + 0.03)
		var a1: float = at + e * (half + 0.3)
		_face_box(room, side, "plaster", minf(a0, a1), maxf(a0, a1), sill - 0.1, head + 0.12, back, skin + 0.1, TRIM)
		if shutters:
			var mid: float = at + e * (half + 0.63)
			_face_box(room, side, "plain", mid - 0.3, mid + 0.3, sill - 0.02, head + 0.02, skin + 0.012, skin + 0.05, green)
			var slats := maxi(2, roundi((head - sill) / 0.3))
			for k in range(slats):
				var y: float = sill + 0.1 + k * (head - sill - 0.2) / slats
				_face_box(room, side, "plain", mid - 0.25, mid + 0.25, y, y + 0.07, skin + 0.04, skin + 0.065, green.darkened(0.4))
	_face_box(room, side, "plaster", at - half - 0.31, at + half + 0.31, head + 0.03, head + 0.34, back, skin + 0.11, TRIM)
	_face_box(room, side, "plaster", at - half - 0.44, at + half + 0.44, head + 0.32, head + 0.46, back, skin + 0.24, TRIM.darkened(0.04))
	_face_box(room, side, "plaster", at - half - 0.44, at + half + 0.44, sill - 0.19, sill - 0.03, back, skin + 0.16, TRIM.darkened(0.04))

## The same for a door of the house: pilaster strips beside it, a frieze and a cornice.
func _door_dress(room_id: String, side: int, at: float, wide: float, head: float) -> void:
	var room: Dictionary = room_of[room_id]
	var skin := HALF + 0.25
	var back := skin - 0.03
	var half := wide * 0.5
	for edge in [-1.0, 1.0]:
		var e: float = edge
		var a0: float = at + e * (half + 0.1)
		var a1: float = at + e * (half + 0.42)
		_face_box(room, side, "plaster", minf(a0, a1), maxf(a0, a1), -0.05, head + 0.14, back, skin + 0.1, TRIM)
	_face_box(room, side, "plaster", at - half - 0.43, at + half + 0.43, head + 0.1, head + 0.38, back, skin + 0.11, TRIM)
	_face_box(room, side, "plaster", at - half - 0.58, at + half + 0.58, head + 0.36, head + 0.52, back, skin + 0.28, TRIM.darkened(0.04))

## The front of the house, second pass: the balcony over the porch, a gable with a lit
## round window, chimneys, and stone around every window and door.
func _front_dress() -> void:
	# --- the balcony on the porch: a balustrade, urns on its corners, a lantern under it
	_balustrade(Vector3(-4.36, 4.9, 25.0), Vector3(4.36, 4.9, 25.0), false)
	for x in [-4.36, 4.36]:
		_balustrade(Vector3(float(x), 4.9, 22.3), Vector3(float(x), 4.9, 25.0), false, false, false)
		batch.ellipsoid(mats["marble"], Vector3(float(x), 6.22, 25.0), Vector3(0.27, 0.27, 0.27), Color(0.78, 0.77, 0.74), Basis.IDENTITY, 12, 8)
	batch.cylinder(mats["metal"], Vector3(0, 3.75, 24.0), 0.02, 0.02, 0.66, Color("15171a"), 6)
	_part("metal", Vector3(0, 3.74, 24.0), Vector3(0.36, 0.05, 0.36), Color("15171a"))
	_glow_box(Vector3(0, 3.5, 24.0), Vector3(0.26, 0.42, 0.26), Color("ffd08a"), 5.5)
	_part("metal", Vector3(0, 3.262, 24.0), Vector3(0.32, 0.04, 0.32), Color("15171a"))
	_light(Vector3(0, 3.3, 24.2), Color("ffc884"), 2.2, 9.0, false, 0.04, 1.0, 110.0)
	# --- the gable over the middle of the front, with a round window somebody has left lit
	var plaster: Material = mats["plaster"]
	var low := EAVES + 0.1
	var rise := 2.7
	var reach := 7.8
	var face := 22.96
	batch.quad(plaster, Vector3(-reach, low, face), Vector3(reach, low, face), Vector3(0, low + rise, face), Vector3(0, low + rise, face), OCHRE)
	batch.quad(plaster, Vector3(reach, low, face - 0.44), Vector3(-reach, low, face - 0.44), Vector3(0, low + rise, face - 0.44), Vector3(0, low + rise, face - 0.44), OCHRE.darkened(0.4))
	var slope := atan2(rise, reach)
	var rake := Vector2(reach, rise).length() + 0.7
	for edge in [-1.0, 1.0]:
		var e: float = edge
		_part("plaster", Vector3(e * reach * 0.5, low + rise * 0.5 + 0.12, 22.9 + e * 0.006), Vector3(rake, 0.3, 0.84), TRIM, Vector3(0, 0, -e * rad_to_deg(slope)))
	var window := Vector3(0, low + 1.05, 0)
	var turned := Basis(Vector3.RIGHT, PI / 2)
	batch.cylinder(plaster, window + Vector3(0, 0, 22.9), 0.84, 0.84, 0.075, TRIM, 20, turned)
	batch.cylinder(mats[glow_key], window + Vector3(0, 0, 22.9), 0.64, 0.64, 0.09, Color(0.52, 0.42, 0.29), 20, turned)
	_part("plain", window + Vector3(0, 0, 23.006), Vector3(1.3, 0.05, 0.02), Color(0.2, 0.16, 0.13))
	_part("plain", window + Vector3(0, 0, 23.008), Vector3(0.05, 1.3, 0.02), Color(0.2, 0.16, 0.13))
	# --- chimneys over the fireplaces
	for spot in [Vector3(-22.4, 0, 16.0), Vector3(22.4, 0, 16.0), Vector3(-10.6, 0, 5.6), Vector3(10.6, 0, 5.6)]:
		var at: Vector3 = spot
		_part("plaster", at + Vector3(0, EAVES + 1.65, 0), Vector3(1.0, 3.2, 1.6), OCHRE.darkened(0.15))
		_part("plaster", at + Vector3(0, EAVES + 3.3, 0), Vector3(1.24, 0.2, 1.84), TRIM.darkened(0.1))
		for z in [-0.42, 0.42]:
			batch.cylinder(mats["metal"], at + Vector3(0, EAVES + 3.38, float(z)), 0.17, 0.14, 0.5, Color(0.3, 0.2, 0.16), 8)
	# --- stone around the windows and the doors of the ground floor, and shutters
	for entry in [["hall", SOUTH, -4.3, 1.4, 0.9, 3.4], ["hall", SOUTH, 4.3, 1.4, 0.9, 3.4], ["salon", WEST, 11.5, 1.5, 0.9, 3.4], ["library", WEST, -1.0, 1.5, 0.9, 3.4], ["library", WEST, 5.0, 1.5, 0.9, 3.4],
			["library", NORTH, -21.0, 1.5, 0.9, 3.4], ["library", NORTH, -13.0, 1.5, 0.9, 3.4], ["dining", NORTH, -6.5, 1.5, 0.9, 3.4], ["dining", NORTH, 6.5, 1.5, 0.9, 3.4], ["kitchen", NORTH, 14.0, 1.5, 1.1, 3.2],
			["kitchen", NORTH, 20.0, 1.5, 1.1, 3.2], ["kitchen", EAST, 5.6, 1.4, 1.1, 3.2], ["galerie", EAST, 12.0, 1.5, 0.9, 3.4], ["galerie", EAST, 18.0, 1.5, 0.9, 3.4]]:
		_window_dress(str(entry[0]), int(entry[1]), float(entry[2]), float(entry[3]), float(entry[4]), float(entry[5]))
	for entry in [["hall", SOUTH, -4.3, 1.4], ["hall", SOUTH, 4.3, 1.4], ["hall", SOUTH, 0.0, 2.0]]:
		_window_dress(str(entry[0]), int(entry[1]), float(entry[2]), float(entry[3]), 5.2, 7.8, false)
	for entry in [["hall", SOUTH, 0.0, 2.6, 3.2], ["salon", SOUTH, -19.5, 1.8, 3.0], ["salon", SOUTH, -12.0, 1.8, 3.0], ["galerie", SOUTH, 12.0, 1.8, 3.0], ["galerie", SOUTH, 19.5, 1.8, 3.0],
			["library", NORTH, -17.0, 1.6, DOOR_TALL], ["kitchen", EAST, 2.0, 1.6, DOOR_TALL]]:
		_door_dress(str(entry[0]), int(entry[1]), float(entry[2]), float(entry[3]), float(entry[4]))
	# --- the light of the rooms falls out of two garden doors on to the terrace
	for x in [-12.0, 12.0]:
		_spot(Vector3(float(x), 2.7, 21.95), Vector3(0, -0.75, 1.0), Color("ffc27a"), 5.0, 9.0, 30.0, 0.0, 1.6, 110.0)
	# --- yew in stone tubs on the terrace
	for x in [-18.0, -6.2, 6.2, 18.0]:
		_topiary(Vector3(float(x), 0.02, 27.9), 2.9, 0.62, true)

## A clipped hedge along an arc around a spot of the park (degrees: 0 is east, 90 south).
func _hedge_arc(centre: Vector3, radius: float, from_deg: float, to_deg: float, tall: float = 0.95, thick: float = 0.9) -> void:
	var count := maxi(1, roundi(absf(to_deg - from_deg) / 11.0))
	var step := deg_to_rad(to_deg - from_deg) / count
	var long := 2.0 * (radius + thick * 0.5) * tan(absf(step) * 0.5) + 0.04
	for i in range(count):
		var turn := deg_to_rad(from_deg) + step * (i + 0.5)
		var high := tall + (0.014 if i % 2 == 1 else 0.0)
		var at := centre + Vector3(cos(turn) * radius, high * 0.5 - 0.02, sin(turn) * radius)
		var yaw := atan2(-cos(turn), -sin(turn))
		batch.box(mats["lawn"], at, Vector3(long, high, thick), Color(0.2, 0.3, 0.19), Basis(Vector3.UP, yaw))
		_solid(at, Vector3(long, high, thick), true, yaw)

## The post of the guards at the gate: a hut with its lamp on, a barrier that stands open,
## sandbags, and nobody.
func _guard_post(at: Vector3) -> void:
	var wall := Color(0.62, 0.63, 0.6)
	var dark := Color("1b1e20")
	_part("plaster", at + Vector3(0, 0.49, 0), Vector3(2.6, 1.02, 3.0), wall)
	_part("plaster", at + Vector3(0, 2.25, 0), Vector3(2.6, 0.52, 3.0), wall)
	_glow_box(at + Vector3(0, 1.5, 0), Vector3(2.5, 1.04, 2.9), Color("ffcf8f"), 1.5)
	for x in [-1.24, 1.24]:
		for z in [-1.44, 0.0, 1.44]:
			_part("plain", at + Vector3(float(x), 1.5, float(z)), Vector3(0.14, 1.02, 0.14), dark)
	for z in [-1.44, 1.44]:
		_part("plain", at + Vector3(0, 1.5, float(z)), Vector3(0.12, 1.02, 0.14), dark)
	_part("slate", at + Vector3(-0.3, 2.57, 0), Vector3(3.8, 0.14, 3.6), Color(0.3, 0.31, 0.33))
	_part("plain", at + Vector3(-1.31, 0.985, 0.72), Vector3(0.04, 2.0, 0.9), Color("23282b"))
	_glow_box(at + Vector3(-1.33, 1.55, 0.72), Vector3(0.02, 0.5, 0.5), Color("ffcf8f"), 2.2)
	var label := lettering("WACHE", at + Vector3(-1.32, 2.27, -0.3), 34, Color("d8dde0"))
	label.rotation.y = -PI / 2
	_solid(at + Vector3(0, 1.3, 0), Vector3(2.6, 2.6, 3.0))
	_glow_box(at + Vector3(-1.9, 2.46, 0), Vector3(0.5, 0.06, 0.16), Color("fff1d6"), 6.0)
	_light(at + Vector3(-2.1, 2.2, 0), Color("ffe2b8"), 2.0, 9.0, false, 0.03, 1.2, 100.0)
	# The barrier: its post beside the drive, the boom up.
	var pivot := at + Vector3(-4.0, 1.0, -0.6)
	_part("metal", pivot + Vector3(0, -0.47, 0), Vector3(0.26, 1.1, 0.26), Color("2a2e31"))
	_solid(pivot + Vector3(0, -0.45, 0), Vector3(0.26, 1.1, 0.26))
	var lean := deg_to_rad(112.0)
	for k in range(5):
		var along := 0.2 + k * 0.92
		_part("plain", pivot + Vector3(cos(lean) * along, sin(lean) * along, 0.14), Vector3(0.92, 0.1, 0.08), Color(0.8, 0.12, 0.1) if k % 2 == 0 else Color(0.86, 0.86, 0.82), Vector3(0, 0, 112.0))
	# Sandbags towards the house, a crate of theirs, and what is left of one of them.
	var bags := at + Vector3(-1.6, 0, -3.0)
	for row in range(3):
		for k in range(4 - row % 2):
			_part("cloth", bags + Vector3(-0.9 + k * 0.6 + (0.3 if row % 2 == 1 else 0.0), 0.11 + row * 0.19, random.randf_range(-0.02, 0.02)), Vector3(0.57, 0.2, 0.34), _vary(Color(0.42, 0.39, 0.3), 0.03), Vector3(0, random.randf_range(-5, 5), 0))
	_solid(bags + Vector3(0, 0.3, 0), Vector3(2.4, 0.6, 0.36))
	_crate(at + Vector3(0.6, 0, -2.3), Vector3(0.9, 0.6, 0.6), Color("4d5a46"), 0.3)
	_blot(at + Vector3(-2.6, 0, 1.6), 0.9, 0.6)
	_smear(at + Vector3(-2.4, 0, 1.9), at + Vector3(-1.2, 0, 3.4), 0.26)
	_litter(at + Vector3(-2.4, 0.004, -1.2), 0.8, 5)

## The park, second pass: the landing ground marked and lit, the round with its hedge and
## benches, statues, the guards' post at the gate.
func _dress_grounds(basin: Vector3) -> void:
	# --- the landing ground: a broken ring and an H in paint, lamps in the gravel, a floodlight
	var pad := Vector3(0, 0, 68)
	var paint := Color(0.8, 0.78, 0.7)
	for i in range(24):
		var turn := TAU * (i + 0.5) / 24.0
		_part("plain", pad + Vector3(cos(turn) * 8.8, 0.034, sin(turn) * 8.8), Vector3(1.4, 0.012, 0.24), paint, Vector3(0, rad_to_deg(atan2(-cos(turn), -sin(turn))), 0))
	for x in [-1.2, 1.2]:
		_part("plain", pad + Vector3(float(x), 0.034, 0), Vector3(0.5, 0.012, 3.6), paint)
	_part("plain", pad + Vector3(0, 0.034, 0), Vector3(1.88, 0.012, 0.5), paint)
	for i in range(8):
		var turn := TAU * i / 8.0 + PI / 8.0
		_glow_box(pad + Vector3(cos(turn) * 9.9, 0.056, sin(turn) * 9.9), Vector3(0.2, 0.07, 0.2), Color("ffb04a"), 5.5)
	_floodlight(Vector3(10.6, 0, 77.4), Vector3(0, 0.3, 68))
	# --- the round: a step around the basin, a low hedge in two arcs, urns where they end,
	# benches that look at the water
	batch.cylinder(mats["marble"], basin + Vector3(0, -0.02, 0), 4.5, 4.5, 0.14, Color(0.6, 0.59, 0.56), 28)
	_hedge_arc(basin, 13.7, -52.0, 52.0)
	_hedge_arc(basin, 13.7, 128.0, 232.0)
	for deg in [-58.0, 58.0, 122.0, 238.0]:
		var turn := deg_to_rad(float(deg))
		_plinth(basin + Vector3(cos(turn) * 13.7, 0, sin(turn) * 13.7), 1.1, "", 0.0, 0.0, 0.62)
		batch.ellipsoid(mats["marble"], basin + Vector3(cos(turn) * 13.7, 1.44, sin(turn) * 13.7), Vector3(0.33, 0.33, 0.33), Color(0.78, 0.77, 0.74), Basis.IDENTITY, 12, 8)
	for deg in [-30.0, 30.0, 150.0, 210.0]:
		var turn := deg_to_rad(float(deg))
		_park_bench(basin + Vector3(cos(turn) * 11.4, 0, sin(turn) * 11.4), atan2(-cos(turn), -sin(turn)))
	for side in [-1.0, 1.0]:
		_plinth(Vector3(float(side) * 19.5, 0, 41.0), 1.5, "marble_bust_01", 1.1, -float(side) * PI / 2, 0.7)
	# --- small lamps at the foot of the hedge around the round: a chain of lights in the fog
	for arc in [[-45.0, 45.0], [135.0, 225.0]]:
		for i in range(7):
			var turn := deg_to_rad(lerpf(float(arc[0]), float(arc[1]), i / 6.0))
			var foot := basin + Vector3(cos(turn) * 12.85, 0, sin(turn) * 12.85)
			batch.cylinder(mats["metal"], foot + Vector3(0, -0.01, 0), 0.05, 0.04, 0.4, Color("15171a"), 6)
			_glow_box(foot + Vector3(0, 0.43, 0), Vector3(0.11, 0.1, 0.11), Color("ffd08a"), 5.5)
			_round_solid(foot, 0.07, 0.5)
	# --- yew along the drive between the gate and the landing ground
	# (None at (-5.2, 80): it would stand in the picture of the camera that watches the landing.)
	_topiary(Vector3(-5.2, 0, 84.5), 3.4, 0.9)
	_topiary(Vector3(5.2, 0, 80.0), 3.4, 0.9)
	_guard_post(Vector3(8.4, 0, 84.8))
	# --- flares the guards threw where the wall came down: two still burn with a light, the
	# others only glow
	for spot in [Vector3(-35.5, 0, 85.6), Vector3(30.5, 0, 85.6)]:
		var flare: Vector3 = spot
		_glow_box(flare + Vector3(0, 0.05, 0), Vector3(0.24, 0.05, 0.05), Color("ff3a1a"), 6.5, Basis(Vector3.UP, 0.7))
		_light(flare + Vector3(0, 0.5, 0), Color("ff4020"), 1.6, 8.0, false, 0.5, 2.2, 90.0)
	for spot in [Vector3(-59.6, 0, 0.5), Vector3(-59.6, 0, 40.5), Vector3(59.6, 0, 4.5), Vector3(59.6, 0, 52.5)]:
		_glow_box((spot as Vector3) + Vector3(0, 0.05, 0), Vector3(0.24, 0.05, 0.05), Color("ff3a1a"), 6.5, Basis(Vector3.UP, 1.9))

# ---------------------------------------------------------------- more of the kit

## A square concrete pillar with a warning band at its foot.
func _pillar(base: Vector3, wide: float, tall: float, color: Color = Color(0.72, 0.72, 0.7)) -> void:
	_part("formwork", base + Vector3(0, tall * 0.5, 0), Vector3(wide, tall, wide), color)
	_hazard(base + Vector3(-wide * 0.5 - 0.004, 0.0, 0), base + Vector3(-wide * 0.5 - 0.004, 1.2, 0), Vector3(0.008, 0.3, wide), 4)
	_hazard(base + Vector3(wide * 0.5 + 0.004, 0.0, 0), base + Vector3(wide * 0.5 + 0.004, 1.2, 0), Vector3(0.008, 0.3, wide), 4)
	_hazard(base + Vector3(0, 0.0, -wide * 0.5 - 0.004), base + Vector3(0, 1.2, -wide * 0.5 - 0.004), Vector3(wide, 0.3, 0.008), 4)
	_hazard(base + Vector3(0, 0.0, wide * 0.5 + 0.004), base + Vector3(0, 1.2, wide * 0.5 + 0.004), Vector3(wide, 0.3, 0.008), 4)
	_solid(base + Vector3(0, tall * 0.5, 0), Vector3(wide, tall, wide))

## A strip of paint on a floor between two points (along x or along z).
func _stripe(from: Vector3, to: Vector3, wide: float, color: Color) -> void:
	var span := (to - from).abs()
	_part("plain", (from + to) * 0.5 + Vector3(0, 0.004, 0), Vector3(maxf(span.x, wide), 0.008, maxf(span.z, wide)), color)

## A desk with a screen on it and a chair before it; its user looks along `yaw` (the
## front of a node, -z).
func _desk(pos: Vector3, yaw: float, picture: int = 1) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	_placed(frame, "steel", Vector3(0, 0.74, -0.2), Vector3(1.6, 0.05, 0.8), Color("5d6468"))
	_placed(frame, "steel", Vector3(-0.72, 0.36, -0.2), Vector3(0.06, 0.72, 0.74), Color("3a4044"))
	_placed(frame, "steel", Vector3(0.72, 0.36, -0.2), Vector3(0.06, 0.72, 0.74), Color("3a4044"))
	_placed(frame, "steel", Vector3(0.42, 0.4, -0.2), Vector3(0.5, 0.6, 0.7), Color("454b4f"))
	_monitor(frame, Vector3(-0.1, 0.765, -0.4), picture, 0.0)
	_placed(frame, "plain", Vector3(-0.1, 0.775, -0.08), Vector3(0.42, 0.02, 0.15), Color("15181a"))
	_placed(frame, "cloth", Vector3(0, 0.46, 0.55), Vector3(0.48, 0.08, 0.46), Color("23292d"))
	_placed(frame, "cloth", Vector3(0, 0.78, 0.76), Vector3(0.46, 0.56, 0.07), Color("23292d"))
	_placed(frame, "plain", Vector3(0, 0.22, 0.55), Vector3(0.06, 0.44, 0.06), Color("15181a"))
	_solid(frame * Vector3(0, 0.4, 0.0), Vector3(1.6, 0.8, 1.5), true, yaw)

## A control desk along a side of a room from `a` to `b`: a slanted board of screens and
## lamps over a steel foot.
## (v0.89) `device`: the key the console is used by ("" none; "?" the rule of old: the
## booth, the control room and the security centre have their consoles used).
func _console(room_id: String, side: int, a: float, b: float, pictures: Array = [1, 3, 5], device: String = "?") -> void:
	var room: Dictionary = room_of[room_id]
	var previous_batch := batch
	if device == "?":
		device = room_id if room_id in ["booth", "control", "security"] else ""
	var interactive := device != ""
	if interactive:
		batch = MeshBatch.new()
	_face_box(room, side, "steel", a, b, 0.0, 0.8, -0.7, 0.0, Color("2f3539"))
	_face_box(room, side, "plain", a, b, 0.0, 0.1, -0.74, 0.0, Color("0d0f10"))
	_face_box(room, side, "steel", a, b, 0.8, 0.86, -0.76, 0.0, Color("454c51"))
	_face_box(room, side, "steel", a, b, 0.86, 1.36, -0.22, 0.0, Color("272c30"))
	var count := maxi(1, roundi((b - a) / 0.9))
	var yaw := _face_yaw(side)
	for i in range(count):
		var at := a + (i + 0.5) * (b - a) / count
		var frame := Transform3D(Basis(Vector3.UP, yaw + PI), _face_point(room, side, at, 1.1, -0.23))
		_screen(frame, Vector3(0, 0, 0.006), Vector2(0.66, 0.4), int(pictures[i % pictures.size()]))
		for k in range(4):
			_led(_face_point(room, side, at - 0.24 + k * 0.16, 0.875, -0.5), Vector3(0.05, 0.012, 0.05), [Color("5ee07a"), Color("ffb347"), Color("5ee07a"), Color("ff3a2a")][k], 3.0, [1.0, 0.7, 1.0, 0.4][k])
	_solid(_face_centre(room, side, a, b, 0.0, 1.36, -0.76, 0.0), _face_size(side, a, b, 0.0, 1.36, -0.76, 0.0))
	if interactive:
		var node := Node3D.new()
		node.name = "Console_" + device
		add_child(node)
		batch.commit(node, "Control", true)
		interaction_devices[device] = node
		batch = previous_batch

## (v0.89) A desk that stands free in a room (see HiveLayout.old_route): a steel body with
## a sloped panel of screens and lamps, an upright screen behind it, a warning lamp and its
## name over it. `face` points from it to whoever uses it; `device` is the key it is used by
## (see _console). Returns where one stands to use it.
func _pult(pos: Vector3, face: Vector3, device: String, title: String, tint: Color) -> Vector3:
	var previous_batch := batch
	batch = MeshBatch.new()
	var yaw := atan2(face.x, face.z)
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	_placed(frame, "steel", Vector3(0, 0.45, 0), Vector3(1.8, 0.9, 0.7), Color("2f3539"))
	_placed(frame, "plain", Vector3(0, 0.05, 0.02), Vector3(1.82, 0.1, 0.72), Color("0d0f10"))
	_placed(frame, "steel", Vector3(0, 0.97, -0.02), Vector3(1.84, 0.06, 0.7), Color("454c51"), Vector3(25, 0, 0))
	for i in range(3):
		_screen(frame, Vector3(-0.58 + i * 0.58, 1.02, 0.0), Vector2(0.48, 0.3), [3, 1, 5][i], -1.0, 65.0)
	_placed(frame, "steel", Vector3(0, 1.5, -0.31), Vector3(1.8, 0.9, 0.08), Color("272c30"))
	_screen(frame, Vector3(0, 1.52, -0.265), Vector2(1.5, 0.7), 4)
	for k in range(6):
		_led(frame * Vector3(-0.5 + k * 0.2, 0.74, 0.356), Vector3(0.06, 0.05, 0.012), [Color("5ee07a"), Color("ffb347"), Color("ff3a2a")][k % 3], 3.0, [1.0, 0.7, 0.4][k % 3], frame.basis)
	_glow_box(frame * Vector3(0.78, 2.03, -0.31), Vector3(0.14, 0.14, 0.14), tint, 5.0)
	_solid(pos + Vector3(0, 0.95, 0), Vector3(1.8, 1.9, 0.75), true, yaw)
	var node := Node3D.new()
	node.name = "Console_" + device
	add_child(node)
	batch.commit(node, "Control", true)
	interaction_devices[device] = node
	batch = previous_batch
	var name_plate := lettering(title, frame * Vector3(0, 2.12, -0.3), 34, tint)
	name_plate.rotation.y = yaw
	name_plate.outline_size = 0
	_light(frame * Vector3(0, 1.9, 0.9), tint.lerp(Color.WHITE, 0.6), 0.9, 5.0, false, 0.0, 0.4, LAMP_FADE)
	return pos + face.normalized() * 1.2

## (v0.89) Where the ceiling of a corridor running east-west has come down (HiveLayout
## old_route "block"): slabs leaning from the ceiling, rubble, bent rebar, a dead lamp,
## dust, tape on the floor on both sides - wall to wall and up to the ceiling, so that the
## way goes round through the rooms beside it. `z0`, `z1`: the corridor's walls.
func _cave_in(x: float, z0: float, z1: float, tall: float) -> void:
	var mid := (z0 + z1) * 0.5
	var wide := absf(z1 - z0)
	var frame := Transform3D(Basis.IDENTITY, Vector3(x, UNDER, mid))
	var grey := Color(0.46, 0.46, 0.44)
	# Two slabs of the ceiling, broken off and leaning from either side.
	_placed(frame, "beton", Vector3(-0.55, tall * 0.5, -wide * 0.22), Vector3(0.35, tall * 1.08, wide * 0.5), _vary(grey, 0.04), Vector3(4, 0, 24))
	_placed(frame, "beton", Vector3(0.6, tall * 0.48, wide * 0.24), Vector3(0.32, tall * 1.06, wide * 0.48), _vary(grey, 0.04), Vector3(-6, 0, -27))
	_placed(frame, "beton", Vector3(0.0, tall - 0.25, 0.0), Vector3(1.6, 0.4, wide), grey.darkened(0.2))
	# Rubble, heaped in the middle, spilling out to both sides.
	for i in range(26):
		var size := Vector3(random.randf_range(0.25, 0.9), random.randf_range(0.2, 0.6), random.randf_range(0.25, 0.9))
		var spread := random.randf_range(-1.0, 1.0)
		var at := Vector3(spread * 1.9, size.y * 0.5 + (1.0 - absf(spread)) * random.randf_range(0.0, 1.3), random.randf_range(-wide * 0.47, wide * 0.47))
		_placed(frame, "beton", at, size, _vary(grey, 0.06), Vector3(random.randf_range(-25, 25), random.randf_range(0, 90), random.randf_range(-25, 25)))
	for i in range(7):
		var from := frame * Vector3(random.randf_range(-0.6, 0.6), tall - 0.3, random.randf_range(-wide * 0.4, wide * 0.4))
		_pipe(from, from + Vector3(random.randf_range(-0.9, 0.9), -random.randf_range(0.9, 2.0), random.randf_range(-0.5, 0.5)), 0.018, Color("3a2a22"), 5)
	# The lamp that hung here, on the heap.
	_placed(frame, "plate", Vector3(1.1, 0.35, -0.6), Vector3(1.2, 0.08, 0.3), Color("2a2e31"), Vector3(0, 30, 18))
	for side in [-1.0, 1.0]:
		_stripe(Vector3(x + side * 2.4, UNDER, z0 + 0.3), Vector3(x + side * 2.4, UNDER, z1 - 0.3), 0.22, Color("c9a227"))
	_haze(Vector3(x, UNDER + 1.4, mid), Vector3(6.0, 2.8, wide), 0.05, Color(0.7, 0.68, 0.64))
	_blot(Vector3(x - 2.0, UNDER, mid + 1.0), 1.6, 1.2, Color(0.3, 0.3, 0.28, 0.5))
	_blot(Vector3(x + 2.1, UNDER, mid - 1.4), 1.4, 1.0, Color(0.3, 0.3, 0.28, 0.5))
	_solid(Vector3(x, UNDER + tall * 0.5, mid), Vector3(2.6, tall, wide))

## (v0.94) The same across a corridor running north-south, at `z`; `x0`, `x1`: its walls
## (the laboratory corridor on a night it has caved in: old_route "labs").
func _cave_in_ns(z: float, x0: float, x1: float, tall: float) -> void:
	var mid := (x0 + x1) * 0.5
	var wide := absf(x1 - x0)
	# (Turned a quarter: its local x runs along the corridor, its local z across it.)
	var frame := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(mid, UNDER, z))
	var grey := Color(0.46, 0.46, 0.44)
	_placed(frame, "beton", Vector3(-0.55, tall * 0.5, -wide * 0.22), Vector3(0.35, tall * 1.08, wide * 0.5), _vary(grey, 0.04), Vector3(4, 0, 24))
	_placed(frame, "beton", Vector3(0.6, tall * 0.48, wide * 0.24), Vector3(0.32, tall * 1.06, wide * 0.48), _vary(grey, 0.04), Vector3(-6, 0, -27))
	_placed(frame, "beton", Vector3(0.0, tall - 0.25, 0.0), Vector3(1.6, 0.4, wide), grey.darkened(0.2))
	for i in range(26):
		var size := Vector3(random.randf_range(0.25, 0.9), random.randf_range(0.2, 0.6), random.randf_range(0.25, 0.9))
		var spread := random.randf_range(-1.0, 1.0)
		var at := Vector3(spread * 1.9, size.y * 0.5 + (1.0 - absf(spread)) * random.randf_range(0.0, 1.3), random.randf_range(-wide * 0.47, wide * 0.47))
		_placed(frame, "beton", at, size, _vary(grey, 0.06), Vector3(random.randf_range(-25, 25), random.randf_range(0, 90), random.randf_range(-25, 25)))
	for i in range(7):
		var from := frame * Vector3(random.randf_range(-0.6, 0.6), tall - 0.3, random.randf_range(-wide * 0.4, wide * 0.4))
		_pipe(from, from + Vector3(random.randf_range(-0.5, 0.5), -random.randf_range(0.9, 2.0), random.randf_range(-0.9, 0.9)), 0.018, Color("3a2a22"), 5)
	_placed(frame, "plate", Vector3(1.1, 0.35, -0.6), Vector3(1.2, 0.08, 0.3), Color("2a2e31"), Vector3(0, 30, 18))
	for side in [-1.0, 1.0]:
		_stripe(frame * Vector3(side * 2.4, 0, -wide * 0.5 + 0.3), frame * Vector3(side * 2.4, 0, wide * 0.5 - 0.3), 0.22, Color("c9a227"))
	_haze(Vector3(mid, UNDER + 1.4, z), Vector3(wide, 2.8, 6.0), 0.05, Color(0.7, 0.68, 0.64))
	_blot(frame * Vector3(-2.0, 0, 1.0), 1.6, 1.2, Color(0.3, 0.3, 0.28, 0.5))
	_blot(frame * Vector3(2.1, 0, -1.4), 1.4, 1.0, Color(0.3, 0.3, 0.28, 0.5))
	_solid(Vector3(mid, UNDER + tall * 0.5, z), Vector3(wide, tall, 2.6))

## Steel lockers along a side of a room.
func _lockers(room_id: String, side: int, a: float, b: float, color: Color = Color("4a5a66")) -> void:
	var room: Dictionary = room_of[room_id]
	var count := maxi(1, roundi((b - a) / 0.45))
	var wide := (b - a) / count
	for i in range(count):
		_face_box(room, side, "steel", a + i * wide + 0.01, a + (i + 1) * wide - 0.01, 0.06, 1.96, -0.5, 0.0, _vary(color, 0.02))
		_face_box(room, side, "plain", a + i * wide + 0.08, a + (i + 1) * wide - 0.08, 1.6, 1.74, -0.506, -0.5, Color("15181a"))
	_solid(_face_centre(room, side, a, b, 0.0, 1.96, -0.5, 0.0), _face_size(side, a, b, 0.0, 1.96, -0.5, 0.0))

## A canteen table with a bench on either side, along x.
func _mess_table(pos: Vector3, long: float = 2.4) -> void:
	_part("steel", pos + Vector3(0, 0.74, 0), Vector3(long, 0.05, 0.8), Color("8a8f8c"))
	for x in [-long * 0.5 + 0.2, long * 0.5 - 0.2]:
		_part("steel", pos + Vector3(x, 0.36, 0), Vector3(0.08, 0.72, 0.7), Color("3f4548"))
	for z in [-0.72, 0.72]:
		_part("cloth", pos + Vector3(0, 0.44, z), Vector3(long - 0.2, 0.06, 0.34), Color("27343c"))
		_part("steel", pos + Vector3(0, 0.2, z), Vector3(long - 0.4, 0.4, 0.06), Color("3f4548"))
	_solid(pos + Vector3(0, 0.4, 0), Vector3(long, 0.8, 1.8))

## Crates and drums stood together; nothing two of them have in common.
func _stores(pos: Vector3, count: int = 4) -> void:
	for i in range(count):
		var at := pos + Vector3(random.randf_range(-1.1, 1.1), 0, random.randf_range(-1.1, 1.1))
		var pick := random.randi() % 4
		if pick == 0:
			_model("Barrel_01", at, random.randf() * TAU, {"far": 45.0})
		elif pick == 1:
			_model("barrel_03", at, random.randf() * TAU, {"far": 45.0})
		else:
			var size := Vector3(random.randf_range(0.7, 1.2), random.randf_range(0.6, 1.0), random.randf_range(0.7, 1.1))
			_crate(at, size, _vary(Color("4d5a46") if pick == 2 else Color("5a4a36"), 0.04), random.randf() * 0.6)

## (v0.95) Down here freight comes in painted steel transport cases, not in the wooden
## crates of the farm (whose grain read as hay in the dark): a body in olive or rust
## brown, ribs round it, steel corners, two catches and a stencil plate on the front.
func _crate(pos: Vector3, size: Vector3, color: Color, yaw: float = 0.0, solid: bool = true) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	var paint := color.lightened(0.18)
	_placed(frame, "plate", Vector3(0, size.y * 0.5, 0), size, paint)
	# The lid seam and two ribs round the body.
	_placed(frame, "plate", Vector3(0, size.y * 0.8, 0), Vector3(size.x + 0.02, 0.035, size.z + 0.02), paint.darkened(0.35))
	for x in [-size.x * 0.3, size.x * 0.3]:
		_placed(frame, "plate", Vector3(x, size.y * 0.5, 0), Vector3(0.06, size.y + 0.012, size.z + 0.024), paint.darkened(0.25))
	# Steel corners top and bottom.
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			for cy in [0.04, size.y - 0.04]:
				_placed(frame, "steel", Vector3(cx * (size.x * 0.5 - 0.035), cy, cz * (size.z * 0.5 - 0.035)), Vector3(0.09, 0.09, 0.09), Color("5d6468"))
	for face in [-1.0, 1.0]:
		var z: float = face * (size.z * 0.5 + 0.014)
		for x in [-size.x * 0.15, size.x * 0.15]:
			_placed(frame, "steel", Vector3(x, size.y * 0.8, z), Vector3(0.08, 0.07, 0.02), Color("6d7478"))
		# A pale stencil plate.
		_placed(frame, "plain", Vector3(0, size.y * 0.45, z), Vector3(minf(size.x * 0.32, 0.36), minf(size.y * 0.22, 0.16), 0.006), Color(0.38, 0.37, 0.33))
	if solid:
		_firm_solid(pos + Vector3(0, size.y * 0.5, 0), size, true, yaw)

## A great tank of a containment hall: steel, glass and something that glows in it.
func _vessel(base: Vector3, radius: float, tall: float, glow: Color) -> void:
	batch.cylinder(mats["steel"], base, radius + 0.5, radius + 0.4, 1.1, Color("2c3236"), 24)
	batch.cylinder(mats["steel"], base + Vector3(0, tall - 1.2, 0), radius + 0.4, radius + 0.5, 1.2, Color("2c3236"), 24)
	batch.cylinder(mats["steel"], base + Vector3(0, 1.1, 0), radius * 0.36, radius * 0.3, tall - 2.3, Color("15181a"), 12)
	for ring in range(5):
		batch.cylinder(mats["steady"], base + Vector3(0, 1.6 + ring * (tall - 3.4) / 4.0, 0), radius * 0.62, radius * 0.62, 0.16, Color(glow.r * 0.6, glow.g * 0.6, glow.b * 0.6), 16)
	_chunk("Glass", false)
	batch.cylinder(mats["pane"], base + Vector3(0, 1.1, 0), radius, radius, tall - 2.3, Color.WHITE, 24, Basis.IDENTITY, false)
	_chunk("Kit")
	for y in [1.1, tall * 0.5, tall - 1.2]:
		batch.cylinder(mats["steel"], base + Vector3(0, y - 0.08, 0), radius + 0.12, radius + 0.12, 0.16, Color("1c2023"), 24)
	for i in range(6):
		var turn := TAU * i / 6.0
		_pipe(base + Vector3(cos(turn) * (radius + 0.3), 0.0, sin(turn) * (radius + 0.3)), base + Vector3(cos(turn) * (radius + 0.3), tall, sin(turn) * (radius + 0.3)), 0.09, Color("3d4347"), 8, "steel")
	_light(base + Vector3(0, tall * 0.5, radius + 1.6), glow, 2.2, radius * 3.2, false, 0.12, 0.8, LAMP_FADE + 14.0)
	_light(base + Vector3(0, tall * 0.5, -radius - 1.6), glow, 2.2, radius * 3.2, false, 0.12, 0.8, LAMP_FADE + 14.0)
	_round_solid(base, radius + 0.5, tall)

## A gallery floor at `y` over a plan rectangle, on posts, with a railing along the given
## sides ([side, from, to] along that side).
func _deck_floor(plan: Rect2, y: float, _floor_y: float, rails_at: Array) -> void:
	var middle := plan.get_center()
	_part("tread", Vector3(middle.x, y - 0.1, middle.y), Vector3(plan.size.x, 0.2, plan.size.y), Color(0.42, 0.44, 0.46))
	_part("plate", Vector3(middle.x, y - 0.26, middle.y), Vector3(plan.size.x, 0.12, plan.size.y), Color("1d2124"))
	for tile in _split(plan, 15.0):
		_solid(Vector3(tile.get_center().x, y - 0.16, tile.get_center().y), Vector3(tile.size.x, 0.32, tile.size.y), false)
	for entry in rails_at:
		var side := int(entry[0])
		var a := float(entry[1])
		var b := float(entry[2])
		match side:
			NORTH:
				_guard_rail(Vector3(a, y, plan.position.y + 0.08), Vector3(b, y, plan.position.y + 0.08))
			SOUTH:
				_guard_rail(Vector3(a, y, plan.end.y - 0.08), Vector3(b, y, plan.end.y - 0.08))
			WEST:
				_guard_rail(Vector3(plan.position.x + 0.08, y, a), Vector3(plan.position.x + 0.08, y, b))
			EAST:
				_guard_rail(Vector3(plan.end.x - 0.08, y, a), Vector3(plan.end.x - 0.08, y, b))

## A steel flight from a floor up to a gallery, with rails, and the path over it.
func _deck_stairs(foot: Vector3, head: Vector3, low: int, high: int, land_low: Vector3, land_high: Vector3) -> void:
	_steps(foot, head, 2.0, "tread", Color(0.42, 0.44, 0.46))
	_handrail(foot, head, 0.98)
	_handrail(foot, head, -0.98)
	var run := Vector2(head.x - foot.x, head.z - foot.z)
	# Nobody walks through under its lower half.
	var low_half := foot.lerp(head, 0.25)
	_register(Vector3(low_half.x, foot.y + 1.0, low_half.z), Vector3(2.0 if absf(run.y) > absf(run.x) else absf(run.x) * 0.5, 2.0, absf(run.y) * 0.5 if absf(run.y) > absf(run.x) else 2.0))
	_link(PackedVector3Array([land_low, foot, head, land_high]), 2.0, low, high)

## The pit of a railway line through a room that is `long` metres along x: its floor, the
## rails, the wall under the platform's edge (which lies at `edge_z`, the platform on the
## side `toward` of it: +1 south, -1 north), and a stub of dark tunnel at either end.
func _track(room_id: String, edge_z: float, toward: float) -> void:
	var room: Dictionary = room_of[room_id]
	var outer: Rect2 = room.outer
	var y := float(room.y)
	var pit := y - 1.1
	var mid_z := outer.get_center().y
	_part("darkfloor", Vector3(0, pit - 0.15, mid_z), Vector3(outer.size.x + 30.0, 0.3, outer.size.y), Color(0.5, 0.5, 0.5))
	_solid(Vector3(0, pit - 0.25, mid_z), Vector3(outer.size.x, 0.5, outer.size.y), false)
	# Under the platform's edge, and under the far wall.
	_part("formwork", Vector3(0, y - 0.55, edge_z + toward * 0.1), Vector3(outer.size.x, 1.1, 0.2), Color(0.6, 0.6, 0.58))
	var far_z := outer.position.y if toward > 0.0 else outer.end.y
	_part("formwork", Vector3(0, y - 0.55, far_z + toward * 0.1), Vector3(outer.size.x, 1.1, 0.2), Color(0.6, 0.6, 0.58))
	# The line the car stands on runs 2 m from the platform's edge.
	var line := edge_z - toward * 2.0
	for rail in [-0.75, 0.75]:
		_part("steel", Vector3(0, pit + 0.09, line + rail), Vector3(outer.size.x + 30.0, 0.18, 0.09), Color("3b3d3e"))
	for i in range(int((outer.size.x + 30.0) / 1.5)):
		_part("formwork", Vector3(-outer.size.x * 0.5 - 15.0 + i * 1.5 + 0.75, pit + 0.04, line), Vector3(0.34, 0.08, 2.5), Color(0.42, 0.42, 0.4))
	# The yellow line along the edge of the platform.
	_stripe(Vector3(outer.position.x, y, edge_z + toward * 0.75), Vector3(outer.end.x, y, edge_z + toward * 0.75), 0.18, Color("c9a227"))
	# The tunnel at either end: black after a few metres.
	for end in [-1.0, 1.0]:
		var x: float = end * (outer.size.x * 0.5 + 7.5)
		_part("beton", Vector3(x, y + 4.75, line), Vector3(15.0, 0.3, 5.6), Color(0.3, 0.3, 0.3))
		for wall in [-1.0, 1.0]:
			_part("beton", Vector3(x, y + 1.75, line + wall * 2.65), Vector3(15.0, 5.9, 0.3), Color(0.34, 0.34, 0.34))
		_part("plain", Vector3(end * (outer.size.x * 0.5 + 15.0), y + 1.75, line), Vector3(0.2, 6.0, 5.6), Color("030303"))
		_glow_box(Vector3(end * (outer.size.x * 0.5 + 9.0), y + 3.2, line + 2.4), Vector3(0.16, 0.16, 0.05), Color("ff3a2a"), 4.0)
		_light(Vector3(end * (outer.size.x * 0.5 + 8.0), y + 3.0, line + 1.8), Color("ff4030"), 1.2, 7.0, false, 0.0, 0.8, 70.0)
		_add_shape(body, Vector3(end * (outer.size.x * 0.5 + 0.2), y + 2.0, line), Vector3(0.3, 6.5, 6.0))
		# The mouth: warning colours around it, its name over it, a signal beside the line
		# that shows red, and lamps that get lost in the dark behind.
		var face: float = end * (outer.size.x * 0.5 - HALF - 0.035)
		var near_z := line + toward * 2.25
		var jamb_z := line - toward * 2.95
		_hazard(Vector3(face, y + 4.86, line - toward * 2.7), Vector3(face, y + 4.86, line + toward * 2.0), Vector3(0.06, 0.5, 0.47), 10)
		_hazard(Vector3(face, y, jamb_z), Vector3(face, y + 4.6, jamb_z), Vector3(0.06, 0.46, 0.5), 10)
		_hazard(Vector3(face, y, near_z), Vector3(face, y + 4.6, near_z), Vector3(0.06, 0.46, 0.5), 10)
		_part("plate", Vector3(face, y + 5.62, line - toward * 0.35), Vector3(0.06, 0.7, 4.6), Color("121416"))
		var title := lettering("N-01   ·   STRECKE" if end > 0.0 else "N-01   ·   ABSTELLGLEIS", Vector3(face - end * 0.04, y + 5.62, line - toward * 0.35), 46, Color("e8d9a0"))
		title.rotation.y = -end * PI / 2
		title.outline_size = 0
		var mast := Vector3(end * (outer.size.x * 0.5 - 2.2), pit, line - toward * 2.45)
		_part("plate", mast + Vector3(0, 1.95, 0), Vector3(0.12, 3.9, 0.12), Color("1c2023"))
		_part("plate", mast + Vector3(0, 4.1, 0), Vector3(0.3, 1.0, 0.34), Color("0e1012"))
		_glow_box(mast + Vector3(-end * 0.156, 4.34, 0), Vector3(0.012, 0.22, 0.22), Color("ff3a2a"), 6.0)
		_part("plain", mast + Vector3(-end * 0.154, 3.86, 0), Vector3(0.008, 0.22, 0.22), Color("0b2a14"))
		for k in range(4):
			_glow_box(Vector3(end * (outer.size.x * 0.5 + 2.4 + k * 3.4), y + 2.7, line - toward * 2.46), Vector3(0.3, 0.1, 0.05), Color("ffd9a0"), 3.6 - k * 0.8)

## A car of the train, 14 m long and 4 m wide, around `centre` on its floor: its body
## with windows, benches, grab rails and lamps. `open` is the side its doors work on (the
## other one stays shut); the doorways themselves are declared with the room.
func _train_car(centre: Vector3, open: int) -> void:
	var yellow := Color(0.78, 0.6, 0.12)
	var dark := Color("17191b")
	_chunk("Car")
	_part("tread", centre + Vector3(0, -0.1, 0), Vector3(14.0, 0.2, 4.0), Color(0.36, 0.38, 0.4))
	_solid(centre + Vector3(0, -0.25, 0), Vector3(14.0, 0.5, 4.0), false)
	_part("plate", centre + Vector3(0, 2.7, 0), Vector3(14.2, 0.2, 4.1), dark)
	_add_shape(body, centre + Vector3(0, 2.7, 0), Vector3(14.2, 0.2, 4.1))
	_part("plate", centre + Vector3(0, -0.75, 0), Vector3(13.0, 0.7, 2.6), dark)
	for x in [-4.6, -3.4, 3.4, 4.6]:
		for z in [-0.75, 0.75]:
			batch.cylinder(mats["steel"], centre + Vector3(x, -0.72, z - 0.07), 0.42, 0.42, 0.14, Color("26282a"), 14, Basis(Vector3.RIGHT, PI / 2))
	for side in [-1.0, 1.0]:
		var z: float = side * 1.93
		# Between the doorway and each end: a sill, a band of windows, a band above.
		for half in [-1.0, 1.0]:
			var x0 := 1.2 if half > 0.0 else -7.0
			var x1 := 7.0 if half > 0.0 else -1.2
			var mid := (x0 + x1) * 0.5
			var long := x1 - x0
			_part("plate", centre + Vector3(mid, 0.5, z), Vector3(long, 1.0, 0.14), yellow)
			_part("plain", centre + Vector3(mid, 0.14, z + side * 0.072), Vector3(long, 0.2, 0.004), dark)
			_part("plate", centre + Vector3(mid, 2.3, z), Vector3(long, 0.6, 0.14), yellow.darkened(0.1))
			for post in range(4):
				# (The one beside the doorway stands behind its frame and not in it. The end of the
				# pane stays inside the post.)
				var post_x := x0 + post * long / 3.0
				if absf(post_x) < 1.25:
					post_x += half * 0.06
				_part("plate", centre + Vector3(post_x, 1.5, z), Vector3(0.14, 1.0, 0.14), dark)
			_chunk("Glass", false)
			batch.box(mats["pane"], centre + Vector3(mid, 1.5, z), Vector3(long, 1.0, 0.03), Color.WHITE)
			_chunk("Car")
			_add_shape(body, centre + Vector3(mid, 1.3, z), Vector3(long, 2.6, 0.16))
			# A bench under the windows.
			_part("cloth", centre + Vector3(mid, 0.46, z - side * 0.3), Vector3(long - 0.5, 0.08, 0.44), Color("2c3a44"))
			_part("steel", centre + Vector3(mid, 0.22, z - side * 0.3), Vector3(long - 0.7, 0.44, 0.06), Color("3a3f43"))
			_add_shape(body, centre + Vector3(mid, 0.25, z - side * 0.3), Vector3(long - 0.5, 0.5, 0.44))
		# The side whose doors do not work: two wings, shut.
		var shut: bool = (side < 0.0) == (open == SOUTH)
		if shut:
			for wing in [-1.0, 1.0]:
				_part("cladding", centre + Vector3(wing * 0.6, 1.1, z), Vector3(1.18, 2.2, 0.09), Color(0.5, 0.53, 0.55))
				_part("plain", centre + Vector3(wing * 0.6, 1.4, z), Vector3(0.5, 0.42, 0.1), Color("0d1114"))
			_part("plate", centre + Vector3(0, 2.4, z), Vector3(2.4, 0.4, 0.14), yellow.darkened(0.1))
			_add_shape(body, centre + Vector3(0, 1.3, z), Vector3(2.4, 2.6, 0.16))
		else:
			_part("plate", centre + Vector3(0, 2.4, z), Vector3(2.4, 0.4, 0.14), yellow.darkened(0.1))
		_pipe(centre + Vector3(-6.6, 2.1, side * 1.2), centre + Vector3(6.6, 2.1, side * 1.2), 0.025, Color("9a9c98"), 6, "steel")
	for end in [-1.0, 1.0]:
		_part("plate", centre + Vector3(end * 6.93, 0.5, 0), Vector3(0.14, 1.0, 3.8), yellow)
		_part("plate", centre + Vector3(end * 6.93, 2.3, 0), Vector3(0.14, 0.6, 3.8), yellow.darkened(0.1))
		for post in [-1.86, 0.0, 1.86]:
			_part("plate", centre + Vector3(end * 6.93, 1.5, post), Vector3(0.14, 1.0, 0.14), dark)
		_chunk("Glass", false)
		batch.box(mats["pane"], centre + Vector3(end * 6.93, 1.5, 0), Vector3(0.03, 1.0, 3.7), Color.WHITE)
		_chunk("Car")
		_add_shape(body, centre + Vector3(end * 6.93, 1.3, 0), Vector3(0.16, 2.6, 3.8))
		_hazard(centre + Vector3(end * 7.004, 0.25, -1.9), centre + Vector3(end * 7.004, 0.25, 1.9), Vector3(0.008, 0.3, 0.475), 8)
	for x in [-4.2, 4.2]:
		_part("plate", centre + Vector3(x, 2.57, 0), Vector3(1.3, 0.06, 0.3), dark)
		_glow_box(centre + Vector3(x, 2.53, 0), Vector3(1.2, 0.03, 0.22), Color("dfeaff"), 5.0)
		_light(centre + Vector3(x, 2.1, 0), Color("dfeaff"), 2.0, 7.0, false, 0.05, 0.3, 60.0)
	# Bands of light over its windows, and what falls out of them and out of its doors
	# on the platform it stands at.
	var out := 1.0 if open == SOUTH else -1.0
	for side in [-1.0, 1.0]:
		for half in [-1.0, 1.0]:
			_glow_box(centre + Vector3(half * 3.95, 1.94, side * 1.8), Vector3(5.3, 0.05, 0.08), Color("dfeaff"), 3.2)
	for x in [-4.4, 0.0, 4.4]:
		_light(centre + Vector3(x, 1.5, out * (3.0 if x == 0.0 else 2.7)), Color("dfeaff"), 1.5 if x == 0.0 else 0.9, 7.0 if x == 0.0 else 5.5, false, 0.03, 0.5, 60.0)
	_stripe(centre + Vector3(-1.2, 0.0, -1.7), centre + Vector3(1.2, 0.0, -1.7), 0.14, Color("c9a227"))
	_stripe(centre + Vector3(-1.2, 0.0, 1.7), centre + Vector3(1.2, 0.0, 1.7), 0.14, Color("c9a227"))

## The locomotive at the east end of the train and a flat car with freight at the west
## end, standing on the same line as the car around `centre`.
func _train_ends(centre: Vector3) -> void:
	var yellow := Color(0.78, 0.6, 0.12)
	var dark := Color("17191b")
	_chunk("Train")
	var loco := centre + Vector3(13.2, 0, 0)
	_part("plate", loco + Vector3(0, 1.2, 0), Vector3(11.0, 2.6, 3.6), yellow)
	_part("plate", loco + Vector3(-1.0, 2.9, 0), Vector3(7.5, 0.8, 3.2), dark)
	_part("plate", loco + Vector3(4.2, 2.75, 0), Vector3(2.4, 0.5, 3.4), yellow.darkened(0.15))
	_part("plate", loco + Vector3(0, -0.6, 0), Vector3(10.4, 1.0, 2.6), dark)
	_hazard(loco + Vector3(-5.5, 0.4, 1.81), loco + Vector3(5.5, 0.4, 1.81), Vector3(0.6875, 0.5, 0.01), 16)
	_hazard(loco + Vector3(-5.5, 0.4, -1.81), loco + Vector3(5.5, 0.4, -1.81), Vector3(0.6875, 0.5, 0.01), 16)
	_glow_box(loco + Vector3(4.2, 2.15, 1.82), Vector3(1.6, 0.6, 0.02), Color("ffd9a0"), 1.6)
	_glow_box(loco + Vector3(4.2, 2.15, -1.82), Vector3(1.6, 0.6, 0.02), Color("ffd9a0"), 1.6)
	for z in [-1.1, 1.1]:
		_glow_box(loco + Vector3(5.52, 0.9, z), Vector3(0.03, 0.3, 0.3), Color("fff2cf"), 6.0)
	_spot(loco + Vector3(5.7, 0.9, 0), Vector3(1, -0.08, 0), Color("fff2cf"), 6.0, 26.0, 34.0, 0.0, 1.5, 70.0)
	var name_south := lettering("N-01", loco + Vector3(-2.6, 2.0, 1.83), 110, Color("15171a"))
	name_south.outline_size = 0
	var name_north := lettering("N-01", loco + Vector3(-2.6, 2.0, -1.83), 110, Color("15171a"))
	name_north.rotation.y = PI
	name_north.outline_size = 0
	_add_shape(body, loco + Vector3(0, 1.3, 0), Vector3(11.0, 4.0, 3.6))
	var flat := centre + Vector3(-12.6, 0, 0)
	_part("plate", flat + Vector3(0, -0.2, 0), Vector3(10.6, 0.4, 3.4), dark)
	_part("tread", flat + Vector3(0, 0.02, 0), Vector3(10.6, 0.05, 3.4), Color(0.34, 0.36, 0.38))
	for spot in [Vector3(-3.4, 0.05, 0.4), Vector3(-1.2, 0.05, -0.5), Vector3(1.4, 0.05, 0.3), Vector3(3.6, 0.05, -0.2)]:
		_crate(flat + spot, Vector3(random.randf_range(1.2, 1.8), random.randf_range(1.0, 1.5), random.randf_range(1.2, 1.7)), _vary(Color("56624a"), 0.05), random.randf() * 0.3, false)
	_add_shape(body, flat + Vector3(0, 0.8, 0), Vector3(10.6, 2.4, 3.4))

# ---------------------------------------------------------------- passages and signs

## The colours that lead through the facility: lines on the floor, bands on the walls and
## the cells of the plan on the displays (see HiveDisplay) agree on them.
const GUIDE := {
	"terminal": Color("c9a227"), "admin": Color("2f6fb0"), "security": Color("b8452f"), "cafe": Color("d8b13a"), "core": Color("cfe6ff"),
	"med": Color("3fb8c8"), "tech": Color("d9772a"), "research": Color("2f8f8a"), "hall": Color("a8322c"), "flood": Color("3a8fd0")
}

## True if nothing is cut into a side of a room between two places along it.
func _wall_free(room: Dictionary, side: int, a: float, b: float) -> bool:
	for gap in room.open[side]:
		if b > float(gap[0]) - 0.12 and a < float(gap[1]) + 0.12:
			return false
	return true

## Gives a passage its rhythm: ribs on both walls with a beam under the ceiling between
## its bays, a light coffer in every bay, lines on the floor and a tray of cables under
## the ceiling. Options: step (the length of a bay), light / energy / reach / flicker (of
## its lamps), lit (every so many coffers one is a lamp that lights; the others only
## glow), dead (the bays whose coffer is dark), fail (the bays whose lamp is giving up),
## lines ([place across the passage, colour, width]), tray (the side its cables run
## along; -1 for none), ribs (false for none), glow (the name of a lamp glass of its own).
func _passage(room_id: String, options: Dictionary = {}) -> void:
	var room: Dictionary = room_of[room_id]
	var inner: Rect2 = room.inner
	var along_x := inner.size.x >= inner.size.y
	var from := inner.position.x if along_x else inner.position.y
	var to := inner.end.x if along_x else inner.end.y
	var wide := inner.size.y if along_x else inner.size.x
	var mid := inner.get_center().y if along_x else inner.get_center().x
	var y := float(room.y)
	var tall := float(room.height)
	var count := maxi(1, roundi((to - from) / float(options.get("step", 6.0))))
	var bay := (to - from) / count
	var steel := Color("1c2023")
	var sides := [NORTH, SOUTH] if along_x else [WEST, EAST]
	# A place in the passage: along it, across it (from its middle), above its floor.
	var spot := func(along: float, across: float, height: float) -> Vector3:
		return Vector3(along, y + height, mid + across) if along_x else Vector3(mid + across, y + height, along)
	var box := func(long: float, high: float, across: float) -> Vector3:
		return Vector3(long, high, across) if along_x else Vector3(across, high, long)
	if bool(options.get("ribs", true)):
		for i in range(1, count):
			var at := from + i * bay
			# (The ribs themselves are set when the room is built, where its walls are whole
			# then: a room declared later may still cut a door into them. See HiveCore._build_room.)
			if not room.has("ribs"):
				room["ribs"] = []
			for side in sides:
				(room.ribs as Array).append([side, at])
			_part("plate", spot.call(at, 0.0, tall - 0.16), box.call(0.3, 0.32, wide), steel)
	var color: Color = options.get("light", Color("d6e8ff"))
	var energy := float(options.get("energy", 2.4))
	var reach := float(options.get("reach", maxf(9.0, bay * 1.6)))
	var lit := maxi(1, int(options.get("lit", 1)))
	var dead: Array = options.get("dead", [])
	var fail: Array = options.get("fail", [])
	var long := minf(2.4, bay - 1.4)
	var across := clampf(wide * 0.3, 1.0, 2.4)
	var kept := glow_key
	if options.has("glow"):
		_own_glow(str(options.glow))
		glow_key = str(options.glow)
	for i in range(count):
		var at := from + (i + 0.5) * bay
		_part("plate", spot.call(at, 0.0, tall - 0.05), box.call(long + 0.24, 0.1, across + 0.24), Color("0e1012"))
		for edge in [-1.0, 1.0]:
			var tube: Vector3 = spot.call(at, edge * across * 0.28, tall - 0.115)
			if dead.has(i):
				_part("plain", tube, box.call(long, 0.03, 0.14), Color("34383a"))
			else:
				_glow_box(tube, box.call(long, 0.03, 0.14), color, 2.4 if fail.has(i) else 5.5)
		if not dead.has(i) and (i % lit == 0 or fail.has(i)):
			var lamp := _light(spot.call(at, 0.0, tall - minf(1.0, tall * 0.2)), color, energy * (0.75 if fail.has(i) else 1.0), reach, false, 0.8 if fail.has(i) else float(options.get("flicker", 0.0)), 0.35, LAMP_FADE)
			lamp.omni_attenuation = 0.9
	glow_key = kept
	for line in options.get("lines", []):
		_stripe(spot.call(from + 0.1, float(line[0]), 0.0), spot.call(to - 0.1, float(line[0]), 0.0), float(line[2]) if line.size() > 2 else 0.12, line[1])
	var tray := int(options.get("tray", sides[0]))
	if tray >= 0:
		var off := (1.0 if tray == sides[1] else -1.0) * (wide * 0.5 - 0.55)
		_part("plate", spot.call((from + to) * 0.5, off, tall - 0.63), box.call(to - from, 0.05, 0.46), Color("2b2f31"))
		for k in range(3):
			_pipe(spot.call(from, off + (k - 1) * 0.13, tall - 0.56), spot.call(to, off + (k - 1) * 0.13, tall - 0.56), 0.035, [Color("17191b"), Color("5d2f22"), Color("2b3a4a")][k], 6)
		for i in range(count):
			_part("plate", spot.call(from + (i + 0.5) * bay + long * 0.5 + 0.5, off, tall - 0.33), box.call(0.04, 0.55, 0.5), Color("2b2f31"))

## Big stencilled lettering on a side of a room, its middle `high` above the floor.
func _stencil(room_id: String, side: int, a: float, high: float, text: String, size: int = 150, color: Color = Color(0.11, 0.13, 0.14)) -> Label3D:
	return _wall_sign(text, _face_point(room_of[room_id], side, a, high, -0.058), size, color, _model_yaw(side))

## Lettering painted on a floor; `yaw` 0 is read by somebody who looks north.
func _floor_text(text: String, pos: Vector3, size: int, color: Color, yaw: float = 0.0) -> Label3D:
	var label := lettering(text, pos + Vector3(0, 0.012, 0), size, color)
	label.rotation = Vector3(-PI / 2, yaw, 0)
	label.shaded = true
	label.outline_size = 0
	return label

## An arrow of paint on a floor, pointing along `yaw` (0 points north).
func _floor_arrow(pos: Vector3, yaw: float, color: Color, long: float = 1.1) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, 0.004, 0))
	_placed(frame, "plain", Vector3(0, 0, long * 0.12), Vector3(0.16, 0.008, long * 0.76), color)
	for edge in [-1.0, 1.0]:
		_placed(frame, "plain", Vector3(edge * 0.2, 0, -long * 0.28), Vector3(0.16, 0.008, 0.62), color, Vector3(0, edge * 42.0, 0))

## A plate beside a doorway that says what lies behind it: a number and a name.
func _door_tag(room_id: String, side: int, at: float, code: String, title: String, color: Color = Color("cfe6ff")) -> void:
	var room: Dictionary = room_of[room_id]
	_face_box(room, side, "plate", at - 0.36, at + 0.36, 1.46, 1.94, -0.052, -0.04, Color("121416"))
	_face_box(room, side, "plain", at - 0.36, at + 0.36, 1.9, 1.94, -0.058, -0.052, color.darkened(0.2))
	var number := _wall_sign(code, _face_point(room, side, at, 1.74, -0.06), 26, color, _model_yaw(side))
	number.name = "DoorTag"
	_wall_sign(title, _face_point(room, side, at, 1.56, -0.06), 13, Color(0.75, 0.78, 0.8), _model_yaw(side))

## Corner posts where a passage runs into another without a wall between them: the walls
## of the two meet in a point there, and behind it is nothing.
func _corner_post(pos: Vector3, tall: float) -> void:
	_part("plate", pos + Vector3(0, tall * 0.5, 0), Vector3(0.56, tall, 0.56), Color("1c2023"))
	# (The paths know it: a body sent past it would hang on its corner.)
	_solid(pos + Vector3(0, tall * 0.5, 0), Vector3(0.56, tall, 0.56))

## A display with the plan of the Hive (see HiveDisplay), `wide` metres across, on which
## the cell `here` is marked. Kinds: "wall" (`pos` is the middle of the screen on the face
## of a wall, which looks along `yaw`), "stele" (`pos` is where it stands on a floor) and
## "hang" (`pos` is the middle of the screen, hung `drop` metres under a ceiling; it can be
## read from both sides).
func _display(pos: Vector3, yaw: float, wide: float, here: String, kind: String = "wall", drop: float = 0.5) -> void:
	var tall := wide * 9.0 / 16.0
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	var steel := Color("14171a")
	var front := 0.096
	match kind:
		"stele":
			frame = Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, 1.05 + tall * 0.5, 0))
			front = 0.106
			_placed(frame, "plate", Vector3.ZERO, Vector3(wide + 0.2, tall + 0.2, 0.2), steel)
			for edge in [-1.0, 1.0]:
				_placed(frame, "plate", Vector3(edge * wide * 0.36, -(tall * 0.5 + 0.575), 0), Vector3(0.14, 0.95, 0.14), steel)
			_placed(frame, "plate", Vector3(0, -(tall * 0.5 + 1.02), 0), Vector3(wide * 0.9, 0.06, 0.7), steel)
			_solid(pos + Vector3(0, (1.15 + tall) * 0.5, 0), Vector3(wide + 0.2, 1.15 + tall, 0.3), true, yaw)
		"hang":
			front = 0.106
			_placed(frame, "plate", Vector3.ZERO, Vector3(wide + 0.2, tall + 0.2, 0.2), steel)
			for edge in [-1.0, 1.0]:
				_placed(frame, "plate", Vector3(edge * wide * 0.4, tall * 0.5 + 0.1 + drop * 0.5, 0), Vector3(0.06, drop, 0.06), steel)
		_:
			_placed(frame, "plate", Vector3(0, 0, 0.045), Vector3(wide + 0.16, tall + 0.16, 0.09), steel)
	var faces := [0.0, PI] if kind == "hang" else [0.0]
	for turn in faces:
		var side := frame * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
		var screen: MeshInstance3D = plan.call("screen", here, wide)
		screen.transform = side * Transform3D(Basis.IDENTITY, Vector3(0, 0, front))
		add_child(screen)
		_glow_box(side * Vector3(0, -(tall * 0.5 + 0.05), front - 0.003), Vector3(wide * 0.6, 0.014, 0.012), Color("59d8e6"), 2.2, side.basis)
		_light(side * Vector3(0, 0, front + 0.8), Color("6fd0e2"), 0.22 * wide, 2.6 + wide, false, 0.0, 0.2, LAMP_FADE)

## A board of directions on a side of a room: dark, one line for every way, each with a
## chip in the colour that leads there ([text, colour]).
func _sign_board(room_id: String, side: int, a: float, high: float, lines: Array, wide: float = 3.6, size: int = 30) -> void:
	var room: Dictionary = room_of[room_id]
	var row := size * 0.0125
	var tall := lines.size() * row + 0.14
	# (Along a south or a west wall the numbers grow to the reader's left.)
	var left := 1.0 if side == SOUTH or side == WEST else -1.0
	_face_box(room, side, "plate", a - wide * 0.5, a + wide * 0.5, high - tall * 0.5, high + tall * 0.5, -0.06, -0.04, Color("101214"))
	for i in range(lines.size()):
		var y := high + tall * 0.5 - 0.07 - (i + 0.5) * row
		var chip := a + left * (wide * 0.5 - 0.15)
		_face_box(room, side, "plain", chip - 0.06, chip + 0.06, y - row * 0.32, y + row * 0.32, -0.066, -0.06, lines[i][1])
		_wall_sign(str(lines[i][0]), _face_point(room, side, a - left * 0.1, y, -0.068), size, Color(0.86, 0.9, 0.94), _model_yaw(side))

## A cubicle wall between two points of a floor.
func _partition(from: Vector3, to: Vector3, tall: float = 1.3, cloth: Color = Color(0.36, 0.4, 0.45)) -> void:
	var span := to - from
	var long := span.length()
	var yaw := atan2(-span.z, span.x)
	var frame := Transform3D(Basis(Vector3.UP, yaw), (from + to) * 0.5)
	_placed(frame, "cloth", Vector3(0, tall * 0.5 + 0.03, 0), Vector3(long, tall - 0.06, 0.05), _vary(cloth, 0.02))
	_placed(frame, "steel", Vector3(0, tall + 0.015, 0), Vector3(long + 0.02, 0.03, 0.07), Color("8a9094"))
	for edge in [-1.0, 1.0]:
		_placed(frame, "steel", Vector3(edge * (long * 0.5 - 0.03), 0.03, 0), Vector3(0.06, 0.06, 0.4), Color("2a2e31"))
	_solid((from + to) * 0.5 + Vector3(0, tall * 0.5, 0), Vector3(long, tall, 0.08), true, yaw)

## Paper strewn over a floor around a spot.
func _litter(centre: Vector3, spread: float, count: int) -> void:
	_papers(Transform3D(Basis(Vector3.UP, random.randf() * TAU), centre + Vector3(0, 0.005, 0)), Vector3.ZERO, count, spread)

## A blot on a floor: old blood, soot. `long` and `wide` are its half axes, along `yaw`.
func _blot(pos: Vector3, long: float, wide: float, color: Color = Color(0.2, 0.015, 0.012, 0.76), yaw: float = 0.0) -> void:
	var kept := batch
	_chunk("Stains", false)
	batch.ellipsoid(mats["stain"], pos + Vector3(0, 0.012, 0), Vector3(long, 0.002, wide), color, Basis(Vector3.UP, yaw), 12, 3)
	for i in range(3):
		var turn := random.randf() * TAU
		var off := Vector3(cos(turn) * long * random.randf_range(0.5, 1.2), 0.013 + i * 0.002, sin(turn) * wide * random.randf_range(0.5, 1.2))
		batch.ellipsoid(mats["stain"], pos + Basis(Vector3.UP, yaw) * off, Vector3(long, 0.002, wide) * random.randf_range(0.2, 0.45), Color(color.r, color.g, color.b, color.a * 0.8), Basis(Vector3.UP, random.randf() * TAU), 10, 3)
	batch = kept

## Old blood dragged over a floor from one spot to another.
func _smear(from: Vector3, to: Vector3, wide: float = 0.3) -> void:
	var span := to - from
	var yaw := atan2(-span.z, span.x)
	var steps := maxi(2, roundi(span.length() / 0.9))
	for i in range(steps):
		var at := from.lerp(to, (i + 0.5) / steps) + Vector3(random.randf_range(-0.12, 0.12), 0, random.randf_range(-0.12, 0.12))
		_blot(at, span.length() / steps * random.randf_range(0.5, 0.75), wide * random.randf_range(0.6, 1.1), Color(0.2, 0.015, 0.012, random.randf_range(0.45, 0.75)), yaw)

## A steel bench whose seat faces local +z.
func _bench(pos: Vector3, yaw: float, long: float = 1.8) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	_placed(frame, "steel", Vector3(0, 0.44, 0), Vector3(long, 0.05, 0.42), Color("7d8488"))
	_placed(frame, "steel", Vector3(0, 0.8, -0.2), Vector3(long, 0.3, 0.04), Color("7d8488"))
	for edge in [-1.0, 1.0]:
		_placed(frame, "steel", Vector3(edge * (long * 0.5 - 0.12), 0.2075, 0), Vector3(0.05, 0.415, 0.4), Color("2a2e31"))
		_placed(frame, "steel", Vector3(edge * (long * 0.5 - 0.12), 0.56, -0.228), Vector3(0.05, 0.7, 0.03), Color("2a2e31"))
	_solid(pos + Vector3(0, 0.45, 0), Vector3(long, 0.9, 0.46), true, yaw)

## Furniture thrown together to stop something: `long` metres of it around a spot.
func _barricade(centre: Vector3, yaw: float, long: float) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), centre)
	var count := maxi(2, roundi(long / 1.5))
	for i in range(count):
		var x := -long * 0.5 + (i + 0.5) * long / count
		match i % 3:
			0:
				# A table on its edge, its legs towards whoever built this.
				_placed(frame, "steel", Vector3(x, 0.41, 0.1), Vector3(1.45, 0.8, 0.06), _vary(Color("5d6468"), 0.03), Vector3(random.randf_range(-7, 7), random.randf_range(-6, 6), 0))
				for leg in [-0.6, 0.6]:
					_placed(frame, "steel", Vector3(x + leg, 0.42, -0.25), Vector3(0.05, 0.05, 0.7), Color("3a4044"))
			1:
				# A cabinet on its back, another thing on top.
				_placed(frame, "steel", Vector3(x, 0.27, 0), Vector3(1.4, 0.52, 0.56), _vary(Color("4a5a66"), 0.03), Vector3(0, random.randf_range(-9, 9), 0))
				_placed(frame, "cloth", Vector3(x + 0.1, 0.72, 0.02), Vector3(0.9, 0.36, 0.44), _vary(Color("5a4a36"), 0.04), Vector3(0, random.randf_range(-20, 20), random.randf_range(-6, 6)))
			_:
				_placed(frame, "siding", Vector3(x, 0.36, -0.05), Vector3(1.0, 0.72, 0.8), _vary(Color("4d5a46"), 0.04), Vector3(0, random.randf_range(-14, 14), 0))
				_placed(frame, "steel", Vector3(x - 0.1, 0.95, 0.0), Vector3(0.5, 0.45, 0.5), _vary(Color("3c4246"), 0.03), Vector3(random.randf_range(-12, 12), random.randf_range(-30, 30), 0))
	_solid(centre + Vector3(0, 0.55, 0), Vector3(long, 1.1, 0.8), true, yaw)

## A plant in a pot (somebody watered them until a few days ago).
func _plant(pos: Vector3, tall: float = 1.3) -> void:
	_model("potted_plant_04" if random.randf() < 0.6 else "potted_plant_02", pos, random.randf() * TAU, {"height": tall, "solid": false, "far": 40.0})
	_round_solid(pos, 0.22, 0.8)

## An office machine against a side of a room: a copier, a printer, a water cooler.
func _machine(room_id: String, side: int, a: float, kind: String = "copier") -> void:
	var room: Dictionary = room_of[room_id]
	match kind:
		"cooler":
			_face_box(room, side, "plain", a - 0.18, a + 0.18, 0.0, 1.0, -0.42, -0.06, Color("c9ccc8"))
			_face_box(room, side, "plain", a - 0.13, a + 0.13, 1.0, 1.42, -0.37, -0.11, Color(0.5, 0.68, 0.8))
			_face_box(room, side, "plain", a - 0.08, a + 0.08, 0.62, 0.74, -0.44, -0.42, Color("1b1d1f"))
			_solid(_face_centre(room, side, a - 0.2, a + 0.2, 0.0, 1.4, -0.44, 0.0), _face_size(side, a - 0.2, a + 0.2, 0.0, 1.4, -0.44, 0.0))
		_:
			_face_box(room, side, "plain", a - 0.5, a + 0.5, 0.0, 0.96, -0.72, -0.06, Color("b9bcb6"))
			_face_box(room, side, "plain", a - 0.53, a + 0.53, 0.96, 1.06, -0.76, -0.04, Color("2a2d30"))
			_face_box(room, side, "plain", a - 0.44, a + 0.3, 0.3, 0.42, -0.9, -0.72, Color("a8aba5"))
			_face_glow(room, side, a + 0.1, a + 0.42, 1.062, 1.068, -0.6, -0.5, Color("7fe0a0"), 2.6)
			_solid(_face_centre(room, side, a - 0.53, a + 0.53, 0.0, 1.06, -0.76, 0.0), _face_size(side, a - 0.53, a + 0.53, 0.0, 1.06, -0.76, 0.0))

## A board on a side of a room: white with what was written on it last, or cork.
func _board(room_id: String, side: int, a: float, wide: float = 2.4, cork: bool = false) -> void:
	var room: Dictionary = room_of[room_id]
	_face_box(room, side, "steel", a - wide * 0.5 - 0.04, a + wide * 0.5 + 0.04, 0.96, 2.24, -0.058, -0.04, Color("8a9094"))
	_face_box(room, side, "plain", a - wide * 0.5, a + wide * 0.5, 1.0, 2.2, -0.066, -0.058, Color(0.52, 0.4, 0.26) if cork else Color(0.9, 0.91, 0.9))
	var slots := 5 if cork else 3
	for i in range(slots):
		var at := a - wide * 0.42 + (i + 0.5) * wide * 0.84 / slots
		var y := random.randf_range(1.3, 1.9) if cork else 1.3 + i * 0.28
		if cork:
			_face_box(room, side, "plain", at - 0.105, at + 0.105, y - 0.148, y + 0.148, -0.072, -0.066, _vary(Color("d8d5c8"), 0.06))
		else:
			_face_box(room, side, "plain", at - random.randf_range(0.1, 0.3), at + 0.3, y - 0.012, y + 0.012, -0.072, -0.066, [Color("1c3f8a"), Color("a02a22"), Color("1b1d1f")][i % 3])

# ---------------------------------------------------------------- the kit of the stations

## A pallet with freight on it, `tall` metres of it: wrapped in foil (0), crates (1),
## drums (2) or cartons (3); -1 lets the dice decide.
func _pallet(pos: Vector3, yaw: float = 0.0, kind: int = -1, tall: float = 1.2) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	var wood := _vary(Color("7a6244"), 0.04)
	for z in [-0.42, 0.0, 0.42]:
		_placed(frame, "plank_v", Vector3(0, 0.05, z), Vector3(1.2, 0.1, 0.1), wood.darkened(0.25))
	for i in range(5):
		_placed(frame, "plank_v", Vector3(-0.52 + i * 0.26, 0.115, 0), Vector3(0.2, 0.03, 1.0), wood)
	if kind < 0:
		kind = random.randi() % 4
	match kind:
		0:
			_placed(frame, "steel", Vector3(0, 0.13 + tall * 0.5, 0), Vector3(1.12, tall, 0.92), _vary(Color(0.7, 0.73, 0.76), 0.03))
			for y in [0.3, 0.66]:
				_placed(frame, "plain", Vector3(0, 0.13 + tall * y, 0), Vector3(1.134, 0.04, 0.934), Color("1b1d1f"))
			_placed(frame, "plain", Vector3(0.2, 0.13 + tall * 0.82, 0.464), Vector3(0.3, 0.2, 0.008), Color("d8d5c8"))
			_placed(frame, "plain", Vector3(-0.25, 0.13 + tall * 0.82, 0.464), Vector3(0.16, 0.16, 0.008), Color("c9a227"))
		1:
			_crate(frame * Vector3(-0.29, 0.13, 0), Vector3(0.56, tall * 0.55, 0.9), _vary(Color("4d5a46"), 0.04), yaw, false)
			_crate(frame * Vector3(0.3, 0.13, 0.02), Vector3(0.54, tall * 0.48, 0.86), _vary(Color("5a4a36"), 0.04), yaw, false)
			_crate(frame * Vector3(0.02, 0.13 + tall * 0.55 + 0.03, 0), Vector3(0.8, tall * 0.4, 0.7), _vary(Color("4d5a46"), 0.05), yaw + 0.12, false)
		2:
			for spot in [Vector2(-0.29, -0.23), Vector2(0.29, -0.23), Vector2(-0.29, 0.23), Vector2(0.29, 0.23)]:
				var hue: Color = _vary([Color("2f4a66"), Color("4d5a46"), Color("8a6a1c")][random.randi() % 3], 0.04)
				batch.cylinder(mats["metal"], frame * Vector3(spot.x, 0.13, spot.y), 0.27, 0.27, 0.88, hue, 10)
				for ring in [0.3, 0.6]:
					batch.cylinder(mats["metal"], frame * Vector3(spot.x, 0.13 + ring, spot.y), 0.283, 0.283, 0.04, Color("1f1c19"), 10, Basis.IDENTITY, false)
		_:
			for layer in range(2):
				for i in range(3):
					for k in range(2):
						if layer == 1 and random.randf() < 0.35:
							continue
						var high := tall * 0.5 - 0.01
						_placed(frame, "plain", Vector3(-0.38 + i * 0.38, 0.13 + layer * tall * 0.5 + high * 0.5, -0.24 + k * 0.48), Vector3(0.36, high, 0.46), _vary(Color(0.6, 0.47, 0.31), 0.04), Vector3(0, random.randf_range(-4, 4), 0))
	_solid(pos + Vector3(0, (0.13 + tall) * 0.5, 0), Vector3(1.2, 0.13 + tall, 1.0), true, yaw)

## Suitcases and bags somebody let go of, around a spot. (Nobody stumbles over them.)
func _luggage(centre: Vector3, count: int, spread: float = 1.2) -> void:
	for i in range(count):
		var at := centre + Vector3(random.randf_range(-spread, spread), 0, random.randf_range(-spread, spread))
		var frame := Transform3D(Basis(Vector3.UP, random.randf() * TAU), at)
		var hide: Color = _vary([Color("5a3a22"), Color("23292d"), Color("6a2a24"), Color("3d4a3a"), Color("8a7a5a")][random.randi() % 5], 0.03)
		var long := random.randf_range(0.5, 0.75)
		if random.randf() < 0.4:
			_placed(frame, "cloth", Vector3(0, long * 0.36, 0), Vector3(long, long * 0.72, 0.22), hide)
			_placed(frame, "plain", Vector3(0, long * 0.72 + 0.03, 0), Vector3(0.16, 0.025, 0.03), Color("15171a"))
		else:
			_placed(frame, "cloth", Vector3(0, 0.11, 0), Vector3(long, 0.22, long * 0.7), hide)
			_placed(frame, "plain", Vector3(long * 0.5 + 0.02, 0.11, 0), Vector3(0.025, 0.03, 0.16), Color("15171a"))
			if random.randf() < 0.45:
				# Burst open: its lid stands up, what was in it lies about.
				_placed(frame, "cloth", Vector3(0, 0.3, -long * 0.42), Vector3(long, 0.03, long * 0.66), hide.darkened(0.2), Vector3(68, 0, 0))
				_placed(frame, "cloth", Vector3(0.05, 0.235, 0.02), Vector3(long * 0.7, 0.03, long * 0.45), _vary(Color(0.74, 0.72, 0.68), 0.08))
				_placed(frame, "cloth", Vector3(long * 0.3, 0.02, long * 0.75), Vector3(0.4, 0.03, 0.3), _vary(Color(0.5, 0.56, 0.66), 0.1), Vector3(0, random.randf_range(0, 90), 0))

## A trolley of the platform for luggage and freight, its push bar at local -x. `cargo`:
## 0 empty, 1 suitcases, 2 crates.
func _trolley(pos: Vector3, yaw: float, cargo: int = 0) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	var steel := Color("3a4044")
	_placed(frame, "steel", Vector3(0, 0.3, 0), Vector3(1.7, 0.06, 0.9), Color("5d6468"))
	_placed(frame, "plain", Vector3(0, 0.245, 0), Vector3(1.6, 0.05, 0.8), Color("1b1d1f"))
	for x in [-0.65, 0.65]:
		for z in [-0.36, 0.36]:
			batch.cylinder(mats["plain"], frame * Vector3(x, 0.11, z - 0.03), 0.11, 0.11, 0.06, Color("101010"), 10, frame.basis * Basis(Vector3.RIGHT, PI / 2))
	for z in [-0.4, 0.4]:
		_placed(frame, "steel", Vector3(-0.83, 0.69, z), Vector3(0.04, 0.72, 0.04), steel)
	_placed(frame, "steel", Vector3(-0.83, 1.07, 0), Vector3(0.04, 0.04, 0.84), steel)
	_placed(frame, "steel", Vector3(-0.83, 0.7, 0), Vector3(0.03, 0.03, 0.76), steel)
	match cargo:
		1:
			for i in range(4):
				var hide: Color = _vary([Color("5a3a22"), Color("23292d"), Color("6a2a24"), Color("8a7a5a")][i], 0.03)
				_placed(frame, "cloth", Vector3(-0.4 + (i % 2) * 0.72, 0.44 + (i / 2) * 0.23, random.randf_range(-0.06, 0.06)), Vector3(0.66, 0.22, 0.5), hide, Vector3(0, random.randf_range(-12, 12), 0))
		2:
			_crate(frame * Vector3(-0.3, 0.33, 0), Vector3(0.7, 0.6, 0.74), _vary(Color("4d5a46"), 0.04), yaw, false)
			_crate(frame * Vector3(0.46, 0.33, 0.04), Vector3(0.6, 0.44, 0.6), _vary(Color("5a4a36"), 0.04), yaw + 0.2, false)
	_solid(pos + Vector3(0, 0.55, 0), Vector3(1.7, 1.1, 0.9), true, yaw)

## A sign hung `drop` metres under a ceiling, read from both sides (which look along
## local +z and -z): dark, its lettering lit, a seam of light under it.
func _hang_sign(pos: Vector3, yaw: float, wide: float, text: String, drop: float, color: Color = Color("e8d9a0"), size: int = 56, tall: float = 0.8) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	_placed(frame, "plate", Vector3.ZERO, Vector3(wide, tall, 0.16), Color("121416"))
	_glow_box(frame * Vector3(0, -tall * 0.5 - 0.02, 0), Vector3(wide - 0.2, 0.03, 0.08), color, 3.2, frame.basis)
	for edge in [-1.0, 1.0]:
		_placed(frame, "plain", Vector3(edge * (wide * 0.5 - 0.3), tall * 0.5 + drop * 0.5, 0), Vector3(0.04, drop, 0.04), Color("101010"))
	for face in [0.0, PI]:
		var label := lettering(text, frame * (Basis(Vector3.UP, face) * Vector3(0, 0, 0.086)), size, color)
		label.rotation.y = yaw + face
		label.outline_size = 0

## A station clock with a face on either side (they look along local +z and -z), hung
## `drop` metres under a ceiling. Its hands stand where they stopped.
func _station_clock(pos: Vector3, yaw: float, drop: float, hour: float = 3.0, minute: float = 12.0) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	batch.cylinder(mats["plate"], frame * Vector3(0, 0, -0.11), 0.56, 0.56, 0.22, Color("15181a"), 20, frame.basis * Basis(Vector3.RIGHT, PI / 2))
	_placed(frame, "plain", Vector3(0, 0.56 + drop * 0.5, 0), Vector3(0.05, drop, 0.05), Color("101010"))
	var factor := pow(2.4 / 7.0, 1.0 / 2.2)
	var black := Color("0c0c0c")
	for face in [0.0, PI]:
		var side := frame * Transform3D(Basis(Vector3.UP, face), Vector3.ZERO)
		batch.cylinder(mats[glow_key], side * Vector3(0, 0, 0.104), 0.5, 0.5, 0.012, Color(factor, 0.93 * factor, 0.78 * factor), 20, side.basis * Basis(Vector3.RIGHT, PI / 2))
		for tick in range(12):
			var turn := TAU * tick / 12.0
			_placed(side, "plain", Vector3(sin(turn) * 0.42, cos(turn) * 0.42, 0.125), Vector3(0.03, 0.1 if tick % 3 == 0 else 0.05, 0.01), black, Vector3(0, 0, -rad_to_deg(turn)))
		var small := TAU * (hour + minute / 60.0) / 12.0
		var big := TAU * minute / 60.0
		_placed(side, "plain", Vector3(sin(small) * 0.12, cos(small) * 0.12, 0.134), Vector3(0.05, 0.28, 0.006), black, Vector3(0, 0, -rad_to_deg(small)))
		_placed(side, "plain", Vector3(sin(big) * 0.18, cos(big) * 0.18, 0.142), Vector3(0.032, 0.42, 0.006), black, Vector3(0, 0, -rad_to_deg(big)))

## A lamp on a rod of `drop` metres under a ceiling at `top`, which throws a cone of
## light down: a pool on the floor and dark around it. An unlit one is only its shade.
func _pendant(top: Vector3, drop: float, color: Color, energy: float, reach: float, angle: float = 54.0, flicker: float = 0.0, lit: bool = true) -> SpotLight3D:
	_part("plain", top - Vector3(0, drop * 0.5, 0), Vector3(0.04, drop, 0.04), Color("101010"))
	batch.cylinder(mats["plate"], top - Vector3(0, drop + 0.34, 0), 0.52, 0.12, 0.34, Color("1c2124"), 14)
	if not lit:
		_part("plain", top - Vector3(0, drop + 0.35, 0), Vector3(0.5, 0.02, 0.5), Color("2c3032"))
		return null
	_glow_box(top - Vector3(0, drop + 0.35, 0), Vector3(0.5, 0.02, 0.5), color, 3.0 if flicker > 0.5 else 6.5)
	var lamp := _spot(top - Vector3(0, drop + 0.4, 0), Vector3.DOWN, color, energy, reach, angle, flicker, 1.8, LAMP_FADE + 16.0)
	lamp.spot_attenuation = 0.6
	lamp.spot_angle_attenuation = 1.6
	return lamp

## Posts with a belt between them, from one spot of a floor to another: where people
## were to wait in line.
func _belt_posts(from: Vector3, to: Vector3, belt: Color = Color("8f1d18")) -> void:
	var span := to - from
	var count := maxi(1, roundi(span.length() / 1.6))
	for i in range(count + 1):
		var at := from.lerp(to, float(i) / count)
		batch.cylinder(mats["steel"], at, 0.16, 0.16, 0.03, Color("2a2e31"), 10)
		batch.cylinder(mats["steel"], at + Vector3(0, 0.03, 0), 0.03, 0.03, 0.92, Color("8a9094"), 8)
	var yaw := atan2(-span.z, span.x)
	# (Nobody hangs on a belt: one walks through it.)
	_part("plain", (from + to) * 0.5 + Vector3(0, 0.86, 0), Vector3(span.length(), 0.05, 0.012), belt, Vector3(0, rad_to_deg(yaw), 0))

## Somebody under a sheet.
func _covered(pos: Vector3, yaw: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var sheet := _vary(Color(0.7, 0.68, 0.62), 0.03)
	batch.ellipsoid(mats["cloth"], pos + Vector3(0, 0.1, 0), Vector3(0.95, 0.17, 0.36), sheet, turn, 10, 5)
	batch.ellipsoid(mats["cloth"], pos + turn * Vector3(-0.74, 0.13, 0), Vector3(0.2, 0.17, 0.2), sheet, turn, 8, 5)
	batch.ellipsoid(mats["cloth"], pos + turn * Vector3(0.8, 0.12, 0), Vector3(0.16, 0.2, 0.26), sheet, turn, 8, 5)
	_blot(pos + turn * Vector3(random.randf_range(-0.4, 0.2), 0, random.randf_range(-0.3, 0.3)), 0.7, 0.45, Color(0.2, 0.015, 0.012, 0.6), yaw)

## A box of light on a side of a room with something written in it ([text, size] for
## every line): what the firm wants read by those who wait.
func _light_box(room_id: String, side: int, a: float, high: float, wide: float, tall: float, lines: Array, tint: Color = Color("cfe6ff"), strength: float = 1.5, lamp: float = 0.9) -> void:
	var room: Dictionary = room_of[room_id]
	_face_box(room, side, "plate", a - wide * 0.5 - 0.08, a + wide * 0.5 + 0.08, high - tall * 0.5 - 0.08, high + tall * 0.5 + 0.08, -0.16, -0.05, Color("121416"))
	_face_glow(room, side, a - wide * 0.5, a + wide * 0.5, high - tall * 0.5, high + tall * 0.5, -0.17, -0.16, tint, strength)
	for i in range(lines.size()):
		var y := high + tall * 0.5 - (i + 0.75) * tall / (lines.size() + 0.5)
		var label := _wall_sign(str(lines[i][0]), _face_point(room, side, a, y, -0.178), int(lines[i][1]), Color(0.04, 0.06, 0.08), _model_yaw(side))
		label.shaded = false
	if lamp > 0.0:
		_light(_face_point(room, side, a, high, -1.3), tint, lamp, 6.5, false, 0.0, 0.5, LAMP_FADE + 10.0)

## The plan of the line on a side of a room: its stops as lamps on a band of light, the
## one where the reader stands marked, the far end shut.
func _line_plan(room_id: String, side: int, a: float, high: float, wide: float = 6.0) -> void:
	var room: Dictionary = room_of[room_id]
	var left := 1.0 if side == SOUTH or side == WEST else -1.0
	var yaw := _model_yaw(side)
	_face_box(room, side, "plate", a - wide * 0.5, a + wide * 0.5, high - 0.8, high + 0.8, -0.07, -0.04, Color("101214"))
	_face_box(room, side, "plain", a - wide * 0.5, a + wide * 0.5, high + 0.74, high + 0.8, -0.076, -0.07, Color("c9a227"))
	_wall_sign("HELIX  TRANSIT     ·     LINIE  N", _face_point(room, side, a, high + 0.5, -0.078), 34, Color(0.92, 0.88, 0.72), yaw).shaded = false
	_face_glow(room, side, a - wide * 0.42, a + wide * 0.42, high - 0.03, high + 0.03, -0.078, -0.07, Color("ffbf70"), 3.0)
	var stops := [["VILLA", "U1"], ["SCHLEUSE 1", "N1"], ["TIEFTUNNEL", "N2"], ["SEKTOR B", "HIVE"]]
	for i in range(stops.size()):
		var at := a + left * wide * (0.42 - 0.84 * i / (stops.size() - 1))
		var last := i == stops.size() - 1
		_face_glow(room, side, at - 0.08, at + 0.08, high - 0.08, high + 0.08, -0.086, -0.078, Color("ff3a2a") if last else Color("fff2cf"), 5.5)
		_wall_sign(str(stops[i][0]), _face_point(room, side, at, high - 0.32, -0.078), 22, Color(0.86, 0.9, 0.94), yaw).shaded = false
		_wall_sign(str(stops[i][1]), _face_point(room, side, at, high + 0.22, -0.078), 18, Color(0.6, 0.64, 0.68), yaw).shaded = false
	var here := a + left * wide * 0.42
	_face_box(room, side, "plain", here - 0.14, here + 0.14, high - 0.14, high + 0.14, -0.072, -0.07, Color("c9a227"))
	_wall_sign("STANDORT", _face_point(room, side, here, high - 0.52, -0.078), 16, Color("c9a227"), yaw).shaded = false
	_wall_sign("GESPERRT", _face_point(room, side, a - left * wide * 0.42, high - 0.52, -0.078), 16, Color("ff3a2a"), yaw).shaded = false

## The picture of the line in a signal box, on a north or a south side of a room from `a`
## to `b`: the track as bands of light block by block, the ones that are shut in red, a
## lamp for every signal, and the hour at which everything stopped.
func _mimic_board(room_id: String, side: int, a: float, b: float) -> void:
	var room: Dictionary = room_of[room_id]
	var left := 1.0 if side == SOUTH or side == WEST else -1.0
	var yaw := _model_yaw(side)
	var mid := (a + b) * 0.5
	var wide := b - a
	_face_box(room, side, "plate", a, b, 1.15, 2.65, -0.09, -0.04, Color("0e1113"))
	for y in [1.11, 2.65]:
		_face_box(room, side, "steel", a - 0.04, b + 0.04, y, y + 0.04, -0.1, -0.04, Color("3a4044"))
	_wall_sign("STRECKENBILD   N-01", _face_point(room, side, mid + left * wide * 0.3, 2.5, -0.096), 20, Color(0.75, 0.8, 0.82), yaw).shaded = false
	_wall_sign("03:12:47", _face_point(room, side, mid - left * wide * 0.38, 2.47, -0.096), 30, Color("ff3a2a"), yaw).shaded = false
	var blocks := 6
	for i in range(blocks):
		var x0 := mid + left * wide * (0.44 - 0.88 * i / blocks)
		var x1 := mid + left * wide * (0.44 - 0.88 * (i + 1) / blocks) + left * 0.03
		var shut := i >= blocks - 2
		_face_glow(room, side, minf(x0, x1), maxf(x0, x1), 1.93, 1.97, -0.098, -0.09, Color("ff3a2a") if shut else Color("ffbf70"), 4.5 if shut else 3.0)
		_led(_face_point(room, side, x0, 2.1, -0.096), Vector3(0.05, 0.05, 0.012), Color("ff3a2a") if shut else Color("5ee07a"), 4.5, 0.35 if i == blocks - 2 else 1.0)
	# The spur to the depot under the first blocks, and what the lamps of the desk repeat.
	var s0 := mid + left * wide * 0.3
	var s1 := mid + left * wide * 0.06
	_face_glow(room, side, minf(s0, s1), maxf(s0, s1), 1.61, 1.65, -0.098, -0.09, Color("ffbf70"), 2.2)
	for at in [s0, s1]:
		_face_glow(room, side, at - 0.02, at + 0.02, 1.65, 1.93, -0.098, -0.09, Color("ffbf70"), 2.2)
	_wall_sign("VILLA  U1", _face_point(room, side, mid + left * wide * 0.4, 1.78, -0.096), 16, Color(0.86, 0.9, 0.94), yaw).shaded = false
	_wall_sign("SEKTOR  B", _face_point(room, side, mid - left * wide * 0.4, 1.78, -0.096), 16, Color(0.86, 0.9, 0.94), yaw).shaded = false
	_wall_sign("DEPOT", _face_point(room, side, (s0 + s1) * 0.5, 1.5, -0.096), 14, Color(0.6, 0.64, 0.68), yaw).shaded = false
	for k in range(14):
		_led(_face_point(room, side, a + (k + 0.5) * wide / 14.0, 1.28, -0.096), Vector3(0.06, 0.03, 0.012), [Color("5ee07a"), Color("ffb347"), Color("ff3a2a"), Color("5ee07a")][k % 4], 3.5, [1.0, 0.7, 0.3, 1.0, 0.45][k % 5])

## A board of tools over a bench, on a side of a room: what hangs there, and the marks
## of what was taken.
func _tool_board(room_id: String, side: int, a: float, wide: float = 2.6) -> void:
	var room: Dictionary = room_of[room_id]
	_face_box(room, side, "plain", a - wide * 0.5, a + wide * 0.5, 1.15, 2.25, -0.06, -0.04, Color(0.56, 0.5, 0.4))
	var count := roundi(wide / 0.32)
	for i in range(count):
		var at := a - wide * 0.5 + (i + 0.5) * wide / count
		var long := random.randf_range(0.28, 0.6)
		var top := random.randf_range(1.85, 2.15)
		if random.randf() < 0.25:
			_face_box(room, side, "plain", at - 0.05, at + 0.05, top - long, top, -0.066, -0.06, Color(0.4, 0.35, 0.27))
			continue
		_face_box(room, side, "steel", at - 0.022, at + 0.022, top - long, top, -0.085, -0.06, _vary(Color("6a7074"), 0.05))
		_face_box(room, side, "plain", at - 0.05, at + 0.05, top - long * 0.38, top - 0.008, -0.095, -0.06, [Color("a02a22"), Color("1b1d1f"), Color("c9a227")][i % 3])

## The ceiling of a hall of pillars: a beam across it over every pair of them, a girder
## along every row, a head on every pillar. (`rows` are the z of the rows, `places` the x
## of the pillars; the hall runs along x from `from` to `to` and across from z0 to z1.)
func _hall_ceiling(y: float, tall: float, from: float, to: float, z0: float, z1: float, rows: Array, places: Array, tint: Color, material: String = "formwork") -> void:
	for x in places:
		var at: float = x
		_part(material, Vector3(at, y + tall - 0.28, (z0 + z1) * 0.5), Vector3(0.5, 0.6, absf(z1 - z0)), tint)
	for row in rows:
		var z: float = row
		_part(material, Vector3((from + to) * 0.5, y + tall - 0.18, z), Vector3(to - from, 0.4, 0.4), tint.darkened(0.06))

## A round duct under a ceiling, `long` metres along x from `from` (its axis): collars
## every few metres, rods that hold it.
func _round_duct(from: Vector3, long: float, radius: float, tint: Color, ceiling: float) -> void:
	var along := Basis(Vector3(0, 0, 1), -PI / 2)
	batch.cylinder(mats["cladding"], from, radius, radius, long, tint, 14, along, false)
	for i in range(int(long / 5.0) + 1):
		var x := minf(i * 5.0 + 0.4, long - 0.2)
		batch.cylinder(mats["plate"], from + Vector3(x - 0.06, 0, 0), radius + 0.05, radius + 0.05, 0.12, Color("1c2023"), 14, along, false)
		if i % 2 == 1:
			_part("plain", Vector3(from.x + x, (from.y + radius + ceiling) * 0.5, from.z), Vector3(0.04, ceiling - from.y - radius, 0.04), Color("101010"))

## A board of arrivals and departures hung `drop` metres under a ceiling, read from the
## side it looks to (local +z): nothing runs any more.
func _arrival_board(pos: Vector3, yaw: float, drop: float) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	_placed(frame, "plate", Vector3.ZERO, Vector3(7.6, 2.5, 0.22), Color("0e1012"))
	_placed(frame, "plain", Vector3(0, 0.74, 0.114), Vector3(7.3, 0.03, 0.008), Color("c9a227"))
	_glow_box(frame * Vector3(0, -1.28, 0), Vector3(7.2, 0.04, 0.1), Color("cfe6ff"), 3.4, frame.basis)
	for edge in [-1.0, 1.0]:
		_placed(frame, "plain", Vector3(edge * 3.2, 1.25 + drop * 0.5, 0), Vector3(0.06, drop, 0.06), Color("101010"))
	var write := func(text: String, at: Vector3, size: int, color: Color) -> void:
		var label := lettering(text, frame * at, size, color)
		label.rotation.y = yaw
		label.outline_size = 0
	write.call("ANKUNFT   ·   ABFAHRT", Vector3(-1.3, 0.98, 0.118), 50, Color("cfe6ff"))
	write.call("03:12", Vector3(3.0, 0.98, 0.118), 58, Color("ff3a2a"))
	var rows := [["N-01", "VILLA  U1", "GESPERRT", Color("ff3a2a")], ["N-02", "FRACHT  OST", "AUSGEFALLEN", Color("ffb347")], ["N-03", "WARTUNG", "–  –  –", Color("8a9094")], ["N-04", "SEKTOR  C", "GESPERRT", Color("ff3a2a")]]
	for i in range(rows.size()):
		var y := 0.42 - i * 0.44
		write.call(str(rows[i][0]), Vector3(-3.1, y, 0.118), 42, Color("e8d9a0"))
		write.call(str(rows[i][1]), Vector3(-0.9, y, 0.118), 42, Color("e8d9a0"))
		write.call(str(rows[i][2]), Vector3(2.5, y, 0.118), 42, rows[i][3])

## A desk to ask at: five sides of counter around a place to stand, the sixth open
## (towards -z, turned by `turn`), and a ring of light over it that says what it is.
func _info_desk(pos: Vector3, turn: float = 0.0) -> void:
	for i in range(6):
		var yaw := TAU * i / 6.0 + turn
		var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
		var ring := Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, 3.0, 0))
		_placed(ring, "plate", Vector3(0, 0, 1.5), Vector3(1.78, 0.36, 0.1), Color("121416"))
		_glow_box(ring * Vector3(0, -0.2, 1.5), Vector3(1.7, 0.03, 0.08), Color("59d8e6"), 3.2, ring.basis)
		if i % 2 == 0:
			var label := lettering("INFORMATION", ring * Vector3(0, 0, 1.556), 34, Color("cfe6ff"))
			label.rotation.y = yaw
			label.outline_size = 0
			_placed(ring, "plain", Vector3(0.86, 3.4, 1.5), Vector3(0.03, 6.5, 0.03), Color("101010"))
		if i == 3:
			continue
		_placed(frame, "steel", Vector3(0, 0.52, 1.5), Vector3(1.78, 1.04, 0.36), Color("2c3236"))
		_placed(frame, "plain", Vector3(0, 1.065, 1.5), Vector3(1.9, 0.05, 0.5), Color("d8dcda"))
		_glow_box(frame * Vector3(0, 0.5, 1.69), Vector3(1.5, 0.05, 0.02), Color("59d8e6"), 3.0, frame.basis)
		_solid(frame * Vector3(0, 0.55, 1.5), Vector3(1.8, 1.1, 0.4), true, yaw)
	var inside := Transform3D(Basis(Vector3.UP, turn + PI), pos)
	_monitor(inside, Vector3(0.3, 1.09, -1.45), 2, 0.0)
	_monitor(inside, Vector3(-0.5, 1.09, -1.45), 4, 0.0)
	_papers(inside, Vector3(0.9, 1.095, -1.2), 4, 0.3)
	_light(pos + Vector3(0, 2.4, 0), Color("9fe8f0"), 1.4, 7.0, false, 0.0, 0.3, LAMP_FADE + 10.0)

## The gate of a security check across a lane that runs along z: two posts, a beam over
## them that says what it is (read from +z), red light in it. `wide` is the clear width.
func _scan_portal(pos: Vector3, wide: float, text: String) -> void:
	for edge in [-1.0, 1.0]:
		var post: Vector3 = pos + Vector3(edge * (wide * 0.5 + 0.2), 0, 0)
		_part("plate", post + Vector3(0, 1.525, 0), Vector3(0.4, 3.05, 0.46), Color("1c2023"))
		_solid(post + Vector3(0, 1.525, 0), Vector3(0.4, 3.05, 0.46))
		_hazard(post + Vector3(0, 0.0, 0.236), post + Vector3(0, 1.2, 0.236), Vector3(0.4, 0.3, 0.012), 4)
		_glow_box(pos + Vector3(edge * (wide * 0.5 - 0.005), 1.5, 0), Vector3(0.012, 0.5, 0.2), Color("ff3a2a"), 4.0)
	_part("plate", pos + Vector3(0, 3.3, 0), Vector3(wide + 0.8, 0.5, 0.5), Color("14171a"))
	_glow_box(pos + Vector3(0, 3.04, 0), Vector3(wide - 0.2, 0.03, 0.3), Color("ff3a2a"), 3.0)
	var label := lettering(text, pos + Vector3(0, 3.3, 0.256), 40, Color("cfe6ff"))
	label.outline_size = 0
	_light(pos + Vector3(0, 2.6, 0.8), Color("ff5a48"), 1.2, 6.0, false, 0.0, 0.4, LAMP_FADE)

# ---------------------------------------------------------------- the way down

func _lay_descent() -> void:
	_begin_zone("descent", "under", ["house"])
	area = "descent"
	_own_dice(71003)
	_room("vestibule", ground, Rect2(-2.5, -9, 5, 5), 3.2, "concrete")
	_door("dining", "vestibule", 0.0, 2.0, {"kind": "gate", "area": "descent", "name": "mirror", "leaf": "panel", "height": 2.6})
	_opening("vestibule", NORTH, 0.0, 2.4, {"kind": "join", "height": 2.9, "nav": false})
	_room("stair_lobby", under, Rect2(-3, -35, 6, 6.2), 3.2, "concrete")
	_opening("stair_lobby", SOUTH, 0.0, 2.4, {"kind": "join", "height": 2.9, "nav": false})
	_chunk("Stairs", false)
	var top := Vector3(0, 0, -9.4)
	var rest_a := Vector3(0, UNDER * 0.5, -17.7)
	var rest_b := Vector3(0, UNDER * 0.5, -20.3)
	var bottom := Vector3(0, UNDER, -28.6)
	var grey := Color(0.7, 0.7, 0.68)
	var wall := Color(0.62, 0.62, 0.6)
	_steps(rest_a, top, 2.4, "betonfloor", grey)
	_steps(bottom, rest_b, 2.4, "betonfloor", grey)
	_part("betonfloor", Vector3(0, UNDER * 0.5 - 0.3, -19.0), Vector3(2.4, 0.6, 2.6), grey)
	_solid(Vector3(0, UNDER * 0.5 - 0.3, -19.0), Vector3(2.4, 0.6, 2.6), false)
	# The floors of the two rooms reach the first and the last step - and no further: the
	# upper one, laid over the top step, stood as an edge over it.
	for sill in [Vector3(0, -0.15, -9.15), Vector3(0, UNDER - 0.15, -28.625)]:
		_part("betonfloor", sill, Vector3(2.4, 0.3, 0.5 if sill.y > -1.0 else 0.35), grey)
		_solid(sill, Vector3(2.4, 0.3, 0.5), false)
	for side in [-1.0, 1.0]:
		# Above the ground the annex behind the house; below it the shaft.
		_part("formwork", Vector3(side * 1.4, 0.05, -12.1), Vector3(0.4, 6.5, 6.2), wall)
		_solid(Vector3(side * 1.4, 0.05, -12.1), Vector3(0.4, 6.5, 6.2), false)
		_part("formwork", Vector3(side * 1.4, -5.35, -22.0), Vector3(0.4, 10.1, 13.6), wall)
		_solid(Vector3(side * 1.4, -5.35, -22.0), Vector3(0.4, 10.1, 13.6), false)
		_handrail(rest_a, top, side * 1.05)
		_handrail(bottom, rest_b, side * 1.05)
		_register(Vector3(side * 1.4, 1.5, -12.1), Vector3(0.4, 3.0, 6.2))
	# Nobody walks over the stairwell on the lawn.
	_register(Vector3(0, 0.5, -12.2), Vector3(2.4, 1.0, 6.0))
	_part("formwork", Vector3(0, 1.5, -15.35), Vector3(3.2, 3.6, 0.3), wall)
	_solid(Vector3(0, 1.5, -15.35), Vector3(3.2, 3.6, 0.3))
	_part("beton", Vector3(0, 3.4, -12.1), Vector3(3.5, 0.2, 6.6), Color(0.5, 0.5, 0.5))
	# The ceilings follow the flights.
	for flight in [[rest_a, top], [bottom, rest_b]]:
		var low: Vector3 = flight[0]
		var high: Vector3 = flight[1]
		var slope := _slope_basis(low, high)
		batch.box(mats["beton"], (low + high) * 0.5 + Vector3(0, 2.75, 0), Vector3(3.2, 0.3, low.distance_to(high) + 0.7), Color(0.5, 0.5, 0.5), slope)
		_add_shape(body, (low + high) * 0.5 + Vector3(0, 2.75, 0), Vector3(3.2, 0.3, low.distance_to(high) + 0.7), slope)
	_part("beton", Vector3(0, UNDER * 0.5 + 2.75, -19.0), Vector3(3.2, 0.3, 3.4), Color(0.5, 0.5, 0.5))
	for spot in [[Vector3(1.16, 0.55, -11.6), 0.0], [Vector3(-1.16, -1.3, -14.2), 0.0], [Vector3(-1.16, -2.6, -16.6), 0.0], [Vector3(1.16, -2.8, -19.0), 0.25], [Vector3(-1.16, -5.6, -23.0), 0.0], [Vector3(1.16, -7.6, -27.0), 0.0]]:
		var at: Vector3 = spot[0]
		_part("plate", at, Vector3(0.1, 0.24, 0.2), Color("1b1c1b"))
		_glow_box(at - Vector3(signf(at.x) * 0.07, 0, 0), Vector3(0.06, 0.16, 0.12), Color("ffe2b0"), 4.5)
		_light(at - Vector3(signf(at.x) * 0.5, 0, 0), Color("ffe2b0"), 1.3, 7.0, false, float(spot[1]), 0.5, LAMP_FADE)
	# Whose stairs these are: the name on the wall, where they lead, and the cables that
	# run down with them.
	_wall_sign("HELIX", Vector3(-1.192, -0.45, -13.0), 120, Color(0.17, 0.18, 0.19), PI / 2)
	_wall_sign("▼   BAHNHOF  U1", Vector3(-1.192, -5.55, -24.4), 84, Color(0.5, 0.4, 0.1), PI / 2)
	for run in [[0.0, Color("17191b"), 0.035], [0.11, Color("5d2f22"), 0.025]]:
		var lift := Vector3(1.13, 2.25 + float(run[0]), 0)
		for leg in [[top, rest_a], [rest_a, rest_b], [rest_b, bottom]]:
			_pipe((leg[0] as Vector3) + lift, (leg[1] as Vector3) + lift, float(run[2]), run[1], 6)
	_link(PackedVector3Array([Vector3(0, UNDER, -29.5), bottom, rest_b, rest_a, top, Vector3(0, 0, -8.0)]), 2.4, under, ground, "descent")
	_wall_sign("HELIX  ·  ZUTRITT NUR MIT FREIGABE", Vector3(0, 3.04, -8.78), 14, Color("c9a227"))
	var plate := _wall_sign("EBENE  U1  ·  BAHNHOF", Vector3(0, UNDER + 2.88, -34.78), 16, Color("c9a227"))
	plate.name = "LevelSign"
	# The foot of the stairs: a bench, where the ways lead, a reader beside the gate, an eye
	# in the corner, and what somebody let fall.
	var lobby: Dictionary = room_of["stair_lobby"]
	_bench(Vector3(-2.52, UNDER, -31.8), PI / 2, 2.0)
	_sign_board("stair_lobby", EAST, -31.8, 2.0, [["GLEIS 1   ·   BAHNHOF  U1", Color("c9a227")], ["VILLA   ·   ERDGESCHOSS", Color("9ff0b8")]], 2.8, 22)
	_hazard(Vector3(-1.1, UNDER + 0.009, -34.45), Vector3(1.1, UNDER + 0.009, -34.45), Vector3(0.275, 0.018, 0.3), 8)
	_face_box(lobby, NORTH, "steel", 1.45, 1.75, 1.1, 1.5, -0.1, -0.02, Color("2c3236"))
	_face_glow(lobby, NORTH, 1.54, 1.66, 1.36, 1.42, -0.106, -0.1, Color("ff3a2a"), 4.0)
	_part("plate", Vector3(2.5, UNDER + 2.85, -34.45), Vector3(0.14, 0.12, 0.3), Color("15181a"), Vector3(18, -40, 0))
	_luggage(Vector3(1.9, UNDER, -31.0), 2, 0.5)
	_shared_dice()
	_end_zone()

# ---------------------------------------------------------------- the station

## (v0.95) Whether the stairs come down to the freight station tonight (HiveStationNord,
## HiveLayout.OLD_STATIONS) instead of the old hall.
func station_nord() -> bool:
	return str(old_route.get("bahnhof", "u1")) == "nord"

## (v0.95) The station the stairs come down to tonight: "u1" (the old hall), "nord" (the
## freight station), "werk" (the works station, HiveStationWerk).
func station_look() -> String:
	return str(old_route.get("bahnhof", "u1"))

## The script that builds and describes tonight's station when it is not the old hall
## (lay, ways, points, FUSES, FUEL, TANK, site), else null.
func station_kit() -> Script:
	match station_look():
		"nord":
			return HiveStationNord
		"werk":
			return HiveStationWerk
	return null

## A constant of tonight's station's script (FUSES, FUEL, TANK), or `fallback` (the old hall's).
func station_data(key: String, fallback: Array) -> Array:
	var kit := station_kit()
	if kit == null:
		return fallback
	return kit.get_script_constant_map().get(key, fallback)

## (v0.95) A weapon cache of the old station (HiveCaches.SITES) as tonight's station has it:
## the same name, in a room of its own (its script's SITES), or as it was.
func station_site(spec: Array) -> Array:
	var kit := station_kit()
	if kit == null:
		return spec
	return kit.get_script_constant_map().get("SITES", {}).get(str(spec[0]), spec)

func _lay_station() -> void:
	if station_kit() != null:
		station_kit().call("lay", self)
		return
	_own_dice(71004)
	_begin_zone("train_a", "sodium")
	area = "station"
	_room("car_a", under, Rect2(-7, -59, 14, 4), 2.6, "car", {"walls": false, "floor": false, "ceiling": false, "lamps": "none"})
	_train_car(Vector3(0, UNDER, -57), SOUTH)
	_end_zone()
	_begin_zone("station", "sodium", ["descent", "train_a"])
	_room("platform", under, Rect2(-40, -55, 80, 20), 7.5, "station", {"bare": [NORTH], "lamps": "none"})
	_door("stair_lobby", "platform", 0.0, 2.2, {"kind": "gate", "area": "station", "name": "steel"})
	_door("car_a", "platform", 0.0, 2.4, {"kind": "script", "name": "car_a", "height": 2.2})
	_room("track_a", under, Rect2(-40, -62, 80, 7), 7.5, "station", {"bare": [SOUTH], "nav": false, "floor": false, "lamps": "none"})
	for side in [WEST, EAST]:
		_opening("track_a", side, -57.0, 5.4, {"kind": "join", "height": 4.6, "nav": false})
	_room("booth", under, Rect2(24, -35, 12, 7), 3.2, "panel", {"lamps": "none"})
	_door("platform", "booth", 26.5, 2.0, {"kind": "slide"})
	_pane("platform", SOUTH, 31.5, 6.0, 1.0, 2.4, "glass", "booth")
	_room("depot", under, Rect2(40, -55, 14, 14), 4.5, "concrete")
	_door("platform", "depot", -48.0, 3.0)
	_room("workshop", under, Rect2(-54, -45, 14, 10), 4.0, "concrete")
	_door("platform", "workshop", -40.0, 2.4)
	area = "nadja"
	_room("airlock", under, Rect2(-54, -52, 14, 5), 3.0, "panel")
	_door("platform", "airlock", -49.5, 1.8, {"kind": "script", "name": "nadja"})
	for at in [-51.3, -47.7]:
		_pane("platform", WEST, at, 0.9, 0.9, 2.3, "glass", "airlock")
	area = "station"
	_chunk("Kit", false)
	_track("track_a", -55.0, 1.0)
	_train_ends(Vector3(0, UNDER, -57))
	# The edge of the platform stops everybody but where the car's doors are.
	for piece in [[-40.0, -1.4], [1.4, 40.0]]:
		_add_shape(rails, Vector3((float(piece[0]) + float(piece[1])) * 0.5, UNDER + 0.6, -54.9), Vector3(float(piece[1]) - float(piece[0]), 1.2, 0.1))
	for row in [-41.0, -49.0]:
		for i in range(9):
			var x := -32.0 + i * 8.0
			if absf(x) < 3.0 and row > -45.0:
				continue
			_pillar(Vector3(x, UNDER, row), 0.8, 7.5)
			_part("formwork", Vector3(x, UNDER + 6.68, row), Vector3(1.2, 0.5, 1.2), Color(0.75, 0.75, 0.73))
	_hall_ceiling(UNDER, 7.5, -39.8, 39.8, -35.2, -61.8, [-41.0, -49.0], [-32.0, -24.0, -16.0, -8.0, 0.0, 8.0, 16.0, 24.0, 32.0], Color(0.66, 0.66, 0.64))
	for i in range(9):
		var x := -32.0 + i * 8.0
		for face in [[-41.0, -1.0], [-49.0, 1.0]]:
			if absf(x) < 3.0 and float(face[0]) > -45.0:
				continue
			var z := float(face[0]) + float(face[1]) * 0.44
			_part("plate", Vector3(x, UNDER + 3.6, z), Vector3(0.3, 0.16, 0.08), Color("1b1c1b"))
			_glow_box(Vector3(x, UNDER + 3.6, z + float(face[1]) * 0.05), Vector3(0.24, 0.1, 0.03), Color("ffbf70"), 4.5)
	# Ribs on the long walls under the beams, where nothing hangs or opens.
	for x in [-32.0, -24.0, -8.0, 16.0, 24.0]:
		_part("formwork", Vector3(x, UNDER + 3.46, -35.33), Vector3(0.5, 6.92, 0.26), Color(0.7, 0.7, 0.68))
		_solid(Vector3(x, UNDER + 3.46, -35.33), Vector3(0.5, 6.92, 0.26), false)
	for x in [-16.0, -8.0, 0.0, 8.0, 16.0]:
		_part("formwork", Vector3(x, UNDER + 2.91, -61.67), Vector3(0.5, 8.02, 0.26), Color(0.7, 0.7, 0.68))
	var platform: Dictionary = room_of["platform"]
	var sodium := Color("ffbf70")
	# --- light: lamps on a rail down the middle of the hall, each with its pool and dark
	# between them; the one at the west end is giving up. Small ones on the pillars for
	# the edge of the platform and on the south wall for what hangs there.
	_part("plate", Vector3(0, UNDER + 6.86, -45.0), Vector3(79.6, 0.08, 0.3), Color("1c2023"))
	for i in range(10):
		var how: String = ["fail", "dark", "lit", "dark", "lit", "lit", "lit", "dark", "lit", "dark"][i]
		_pendant(Vector3(-36.0 + i * 8.0, UNDER + 6.82, -45.0), 1.5, sodium, 9.0 if how == "fail" else (6.0 if how == "dark" else 17.0), 10.5, 56.0, 0.85 if how == "fail" else 0.03)
	# (What the lamps throw up at the beams and the walls: without it nobody could fight here.)
	for x in [-32.0, -16.0, 0.0, 16.0, 32.0]:
		_light(Vector3(x, UNDER + 5.4, -45.0), sodium, 3.4, 18.0, false, 0.0, 0.25, LAMP_FADE + 12.0)
	for x in [-32.0, -16.0, 16.0, 32.0]:
		_part("plate", Vector3(x, UNDER + 3.1, -49.44), Vector3(0.3, 0.16, 0.08), Color("1b1c1b"))
		_glow_box(Vector3(x, UNDER + 3.1, -49.49), Vector3(0.24, 0.1, 0.03), sodium, 5.0)
		_light(Vector3(x, UNDER + 2.9, -50.4), sodium, 1.1, 7.5, false, 0.0, 0.4, LAMP_FADE)
	for x in [-36.6, -29.5, 9.5]:
		_part("plate", Vector3(x, UNDER + 3.5, -35.25), Vector3(0.5, 0.14, 0.1), Color("1b1c1b"))
		_glow_box(Vector3(x, UNDER + 3.44, -35.33), Vector3(0.44, 0.04, 0.1), sodium, 5.0)
		_light(Vector3(x, UNDER + 3.1, -36.6), sodium, 1.3, 7.0, false, 0.0, 0.4, LAMP_FADE)
	# --- signs: three over the edge of the platform, two across the hall, and the clock
	# that stopped when the line was shut.
	_hang_sign(Vector3(-22.0, UNDER + 5.0, -50.0), 0.0, 6.0, "GLEIS 1  ·  FRACHT", 2.0, Color("e8d9a0"), 84, 1.0)
	_hang_sign(Vector3(22.0, UNDER + 5.0, -50.0), 0.0, 6.0, "GLEIS 1  ·  SEKTOR B", 2.0, Color("e8d9a0"), 80, 1.0)
	_hang_sign(Vector3(0.0, UNDER + 5.9, -47.6), 0.0, 6.4, "HELIX  TRANSIT", 1.1, Color("e8d9a0"), 110, 1.0)
	_hang_sign(Vector3(-14.0, UNDER + 4.4, -45.0), PI / 2, 4.4, "WERKSTATT · SCHLEUSE 2", 2.75, Color("e8d9a0"), 52, 0.7)
	_hang_sign(Vector3(14.0, UNDER + 4.4, -45.0), PI / 2, 4.4, "DEPOT · STELLWERK", 2.75, Color("e8d9a0"), 60, 0.7)
	_station_clock(Vector3(0, UNDER + 3.7, -44.0), 0.0, 2.66)
	# --- the south wall from west to east: cables under the ceiling, lockers, notices,
	# the way out, the plan of the line.
	_part("plate", Vector3(0, UNDER + 4.55, -35.5), Vector3(79.2, 0.05, 0.5), Color("2b2f31"))
	for k in range(3):
		_pipe(Vector3(-39.6, UNDER + 4.63, -35.36 - k * 0.13), Vector3(39.6, UNDER + 4.63, -35.36 - k * 0.13), 0.04, [Color("17191b"), Color("5d2f22"), Color("2b3a4a")][k], 6)
	for i in range(20):
		_part("plate", Vector3(-38.0 + i * 4.0, UNDER + 4.39, -35.5), Vector3(0.05, 0.3, 0.48), Color("2b2f31"))
	for x in [-9.2, 21.0, 27.95]:
		_pipe(Vector3(x, UNDER + 2.0, -35.27), Vector3(x, UNDER + 4.55, -35.27), 0.03, Color("17191b"), 6)
	_face_box(platform, SOUTH, "steel", 27.8, 28.1, 1.2, 1.6, -0.14, -0.04, Color("3a4044"))
	_lockers("platform", SOUTH, -39.4, -34.9, Color("4a5258"))
	_face_box(platform, SOUTH, "plain", -34.3, -33.7, 0.6, 1.5, -0.26, -0.04, Color("8f1d18"))
	_face_box(platform, SOUTH, "plain", -34.2, -33.8, 1.62, 1.82, -0.05, -0.04, Color("d8d5c8"))
	_board("platform", SOUTH, -29.5, 2.4, true)
	_model("metal_trash_can", Vector3(-27.6, UNDER, -35.75), 0.0, {"far": 35.0})
	_sign_board("platform", SOUTH, -3.0, 2.1, [["AUSGANG   ·   VILLA", Color("5ee07a")], ["GLEIS 1   ·   SEKTOR B", Color("c9a227")], ["DEPOT   ·   STELLWERK", Color("2f6fb0")], ["WERKSTATT   ·   SCHLEUSE 2", Color("b8452f")]], 2.7, 22)
	_light_box("platform", SOUTH, 0.0, 3.05, 2.6, 0.5, [["AUSGANG   ▲   VILLA", 44]], Color("9ff0b8"), 2.6, 1.1)
	_line_plan("platform", SOUTH, 9.5, 2.0, 6.4)
	_stencil("platform", SOUTH, 31.5, 2.95, "STELLWERK", 80, Color(0.62, 0.5, 0.2))
	_door_tag("platform", SOUTH, 24.9, "U1-02", "STELLWERK", Color("ffcf8a"))
	_stencil("platform", WEST, -44.2, 3.4, "U1", 420, Color(0.62, 0.5, 0.2))
	_stencil("platform", EAST, -41.0, 3.4, "U1", 420, Color(0.62, 0.5, 0.2))
	_door_tag("platform", WEST, -46.6, "U1-05", "SCHLEUSE 2", Color("ff8a7a"))
	_door_tag("platform", WEST, -38.2, "U1-04", "WERKSTATT", Color("ffcf8a"))
	_door_tag("platform", EAST, -45.9, "U1-03", "DEPOT  ·  FRACHT", Color("ffcf8a"))
	# --- across the line: what the firm tells those who wait, a duct, pipes.
	_light_box("track_a", NORTH, -33.6, 2.5, 3.4, 1.7, [["HELIX", 170], ["WIR FORSCHEN.  SIE LEBEN.", 38]], Color("d6e8ff"), 0.8)
	_light_box("track_a", NORTH, -25.4, 2.5, 3.4, 1.7, [["SICHERHEIT", 84], ["IST KEIN ZUFALL.", 56], ["Ausweis sichtbar tragen.", 30]], Color("ffe2b0"), 0.7)
	_light_box("track_a", NORTH, 25.4, 2.5, 3.4, 1.7, [["LINIE  N-01", 96], ["VILLA  –  SEKTOR B  ·  7 MIN", 36]], Color("ffe2b0"), 0.7)
	_light_box("track_a", NORTH, 33.6, 2.5, 3.4, 1.7, [["WAS SIE HIER SEHEN,", 48], ["BLEIBT HIER.", 78], ["Helix Sicherheitsdienst", 28]], Color("d6e8ff"), 0.8)
	_part("cladding", Vector3(0, UNDER + 5.7, -61.34), Vector3(79.6, 0.6, 0.9), Color(0.46, 0.48, 0.5))
	for i in range(20):
		_part("plate", Vector3(-38.0 + i * 4.0, UNDER + 5.7, -61.34), Vector3(0.08, 0.66, 0.96), Color("1c2023"))
	for k in range(3):
		_pipe(Vector3(-39.8, UNDER + 4.3 + k * 0.24, -61.66), Vector3(39.8, UNDER + 4.3 + k * 0.24, -61.66), 0.07, [Color("5d2f22"), Color("2b3a4a"), Color("3d4347")][k], 8)
	# --- waiting: benches back to back at the pillars, the lane to the car's doors.
	for x in [-12.0, 12.0]:
		_bench(Vector3(x, UNDER, -40.74), 0.0, 2.4)
		_bench(Vector3(x, UNDER, -41.26), PI, 2.4)
	_belt_posts(Vector3(-1.9, UNDER, -51.0), Vector3(-1.9, UNDER, -54.0))
	for x in [-9.0, 9.0]:
		_floor_text("HINTER  DER  LINIE  BLEIBEN", Vector3(x, UNDER, -53.55), 34, Color("c9a227"))
	_belt_posts(Vector3(1.9, UNDER, -51.0), Vector3(1.9, UNDER, -54.0))
	# --- freight: beside the flat car, along the east wall, in the corner by the signal box.
	_pallet(Vector3(-16.6, UNDER, -53.0), 0.04, 0, 1.3)
	_pallet(Vector3(-14.9, UNDER, -53.05), -0.06, 1, 1.2)
	_pallet(Vector3(-13.1, UNDER, -52.95), 0.02, 0, 1.0)
	_trolley(Vector3(-10.6, UNDER, -52.6), 0.3, 2)
	for spot in [[38.7, -51.6, 0, 1.4], [38.7, -53.1, 3, 1.1], [37.0, -53.5, 2, 1.0], [38.8, -36.5, 0, 1.5], [38.8, -38.0, 1, 1.2], [37.3, -36.2, 3, 1.1], [38.8, -39.6, 2, 1.0]]:
		_pallet(Vector3(float(spot[0]), UNDER, float(spot[1])), PI / 2 + random.randf_range(-0.06, 0.06), int(spot[2]), float(spot[3]))
	_hazard(Vector3(35.9, UNDER + 0.009, -50.5), Vector3(39.7, UNDER + 0.009, -50.5), Vector3(0.38, 0.018, 0.14), 10)
	_hazard(Vector3(35.9, UNDER + 0.009, -50.6), Vector3(35.9, UNDER + 0.009, -54.0), Vector3(0.14, 0.018, 0.34), 10)
	_model("hand_truck", Vector3(30.8, UNDER, -52.2), 0.6, {"far": 40.0})
	# --- what happened here: a barricade against the west end, those who did not get
	# away, what was dropped on the way to the stairs, the lane to the lock.
	_barricade(Vector3(-20.5, UNDER, -45.3), -PI / 2, 4.2)
	_blot(Vector3(-18.7, UNDER, -44.2), 0.9, 0.6)
	_smear(Vector3(-18.9, UNDER, -44.5), Vector3(-13.4, UNDER, -42.2), 0.3)
	_blot(Vector3(-23.6, UNDER, -47.4), 1.3, 0.8)
	for i in range(3):
		_covered(Vector3(-34.6 + random.randf_range(-0.15, 0.15), UNDER, -42.5 - i * 1.25), random.randf_range(-0.12, 0.12))
	_luggage(Vector3(2.8, UNDER, -48.6), 5, 1.3)
	_luggage(Vector3(-2.9, UNDER, -39.6), 4, 0.9)
	_trolley(Vector3(5.4, UNDER, -51.6), 2.5, 1)
	_luggage(Vector3(6.6, UNDER, -50.0), 3, 0.7)
	_model("wheelchair_01", Vector3(-6.4, UNDER, -47.0), 2.2, {"far": 40.0})
	_litter(Vector3(-17.0, UNDER, -46.4), 1.8, 10)
	_litter(Vector3(1.0, UNDER, -38.6), 1.6, 8)
	_belt_posts(Vector3(-39.4, UNDER, -50.75), Vector3(-36.6, UNDER, -50.75), Color("b8961e"))
	_belt_posts(Vector3(-39.4, UNDER, -48.25), Vector3(-36.6, UNDER, -48.25), Color("b8961e"))
	_hazard(Vector3(-36.4, UNDER + 0.009, -50.6), Vector3(-36.4, UNDER + 0.009, -48.4), Vector3(0.3, 0.018, 0.275), 8)
	_floor_text("SCHLEUSE  2", Vector3(-35.2, UNDER, -49.5), 54, Color("b8452f"), PI / 2)
	_supply(Vector3(-14.0, UNDER, -35.7), Vector3(0, 0, -1), "DEPOT  ·  BAHNSTEIG", "bench")
	# The radio set of the station, beside the control room.
	_face_box(platform, SOUTH, "steel", 19.6, 22.4, 0.0, 2.0, -0.6, 0.0, Color("2c3236"))
	_model("vintage_radio_transceiver", Vector3(21.0, UNDER + 2.0, -35.5), PI, {"width": 0.9, "solid": false, "far": 40.0})
	_solid(Vector3(21.0, UNDER + 1.0, -35.5), Vector3(2.8, 2.0, 0.6))
	for k in range(5):
		_led(Vector3(19.9 + k * 0.5, UNDER + 1.6, -35.81), Vector3(0.06, 0.06, 0.01), [Color("5ee07a"), Color("ffb347"), Color("ff3a2a")][k % 3], 3.0, 0.4 + k * 0.1)
	_display(Vector3(5.2, UNDER, -40.4), 0.0, 2.4, "station", "stele")
	_stores(Vector3(-37.4, UNDER, -52.9), 4)
	_stores(Vector3(17.2, UNDER, -38.4), 4)
	_model("industrial_storage_cart", Vector3(-24.0, UNDER, -46.0), 0.3, {"far": 50.0})
	_dress_station()
	# --- the signal box: the desk that brings the train up, the picture of the line
	# behind it, and hardly any light but theirs.
	var booth: Dictionary = room_of["booth"]
	_console("booth", NORTH, 28.6, 34.4, [1, 3, 5])
	_lockers("booth", EAST, -33.6, -29.2)
	_desk(Vector3(27.0, UNDER, -29.4), 0.0, 4)
	_mimic_board("booth", SOUTH, 28.9, 35.0)
	_part("plate", Vector3(30.5, UNDER + 3.165, -32.2), Vector3(1.5, 0.07, 0.5), Color("1d2022"))
	_glow_box(Vector3(30.5, UNDER + 3.115, -32.2), Vector3(1.36, 0.03, 0.1), Color("bfe0ff"), 4.5)
	_light(Vector3(30.5, UNDER + 2.7, -32.2), Color("bfe0ff"), 2.4, 10.0, false, 0.04, 0.3, LAMP_FADE)
	_light(Vector3(32.0, UNDER + 2.2, -29.6), Color("ffc890"), 1.6, 7.5, false, 0.0, 0.3, LAMP_FADE)
	_model("desk_lamp_arm_01", Vector3(26.45, UNDER + 0.765, -29.75), 2.4, {"height": 0.5, "solid": false, "far": 25.0})
	_light(Vector3(26.6, UNDER + 1.25, -29.5), Color("ffcf8a"), 0.9, 3.6, false, 0.0, 0.3, LAMP_FADE)
	_office_chair(Vector3(33.4, UNDER, -31.4), 0.7, true)
	_litter(Vector3(29.6, UNDER, -31.2), 1.5, 9)
	_face_box(booth, WEST, "steel", -32.6, -31.8, 1.15, 1.95, -0.16, -0.04, Color("4a5258"))
	_face_box(booth, WEST, "plain", -31.2, -30.9, 1.3, 1.7, -0.12, -0.04, Color("8f1d18"))
	# --- the depot: freight on pallets either side of a lane, shelves, what it is.
	for spot in [[42.3, -53.6, 0, 1.5], [44.0, -53.65, 3, 1.2], [51.0, -53.6, 0, 1.2], [52.6, -53.55, 1, 1.3], [42.3, -42.4, 1, 1.2], [44.0, -42.35, 0, 1.6], [45.7, -42.4, 2, 1.0], [42.3, -44.0, 0, 1.1]]:
		_pallet(Vector3(float(spot[0]), UNDER, float(spot[1])), random.randf_range(-0.05, 0.05), int(spot[2]), float(spot[3]))
	_stores(Vector3(51.0, UNDER, -50.4), 4)
	_against("depot", EAST, -47.0, "steel_frame_shelves_01", {"height": 2.3})
	_against("depot", EAST, -43.6, "steel_frame_shelves_01", {"height": 2.3})
	_stripe(Vector3(40.4, UNDER, -49.75), Vector3(48.5, UNDER, -49.75), 0.12, Color("c9a227"))
	_stripe(Vector3(40.4, UNDER, -46.25), Vector3(48.5, UNDER, -46.25), 0.12, Color("c9a227"))
	_stencil("depot", NORTH, 47.0, 3.3, "DEPOT   ·   FRACHT", 100, Color(0.2, 0.2, 0.2))
	_stencil("depot", SOUTH, 47.5, 3.2, "D-1", 220, Color(0.62, 0.5, 0.2))
	_floor_text("FRACHT", Vector3(44.6, UNDER, -48.0), 70, Color("c9a227"), -PI / 2)
	_model("hand_truck", Vector3(41.3, UNDER, -44.6), 1.9, {"far": 40.0})
	# --- the workshop: a bench under its tools, a wheelset nobody finished.
	_against("workshop", WEST, -40.0, "steel_frame_shelves_01", {"height": 2.3})
	_against("workshop", NORTH, -47.0, "metal_tool_chest", {"scale": 1.5})
	_table(Vector3(-46.0, UNDER, -35.75), Vector3(2.6, 0.9, 0.9), Color("3c4246"))
	_tool_board("workshop", SOUTH, -46.0, 2.6)
	_part("steel", Vector3(-45.1, UNDER + 1.0, -35.9), Vector3(0.22, 0.2, 0.3), Color("2f4a66"))
	_part("steel", Vector3(-45.1, UNDER + 1.13, -36.08), Vector3(0.1, 0.06, 0.34), Color("8a9094"))
	_pendant(Vector3(-46.0, UNDER + 4.0, -36.3), 1.3, Color("ffe2b0"), 12.0, 6.0, 50.0, 0.04)
	var axle := Vector3(-47.4, UNDER + 0.78, -41.0)
	for end in [-1.0, 1.0]:
		batch.cylinder(mats["steel"], axle + Vector3(end * 0.75 - 0.07, 0, 0), 0.46, 0.46, 0.14, Color("3b3d3e"), 16, Basis(Vector3(0, 0, 1), -PI / 2))
		_part("plate", axle + Vector3(end * 0.45, -0.43, 0), Vector3(0.16, 0.7, 0.7), Color("8a6a1c"))
	batch.cylinder(mats["steel"], axle + Vector3(-1.0, 0, 0), 0.08, 0.08, 2.0, Color("5d6468"), 10, Basis(Vector3(0, 0, 1), -PI / 2))
	_solid(axle + Vector3(0, -0.3, 0), Vector3(2.0, 0.96, 0.95))
	_blot(Vector3(-47.2, UNDER, -41.9), 1.0, 0.7, Color(0.03, 0.03, 0.03, 0.7))
	_stencil("workshop", NORTH, -47.0, 3.1, "WERKSTATT", 100, Color(0.2, 0.2, 0.2))
	_stores(Vector3(-50.5, UNDER, -42.5), 3)
	var airlock: Dictionary = room_of["airlock"]
	if not _sealed_door("airlock", WEST, -49.5):
		_face_box(airlock, WEST, "cladding", -50.5, -48.5, 0.0, 2.3, -0.06, 0.0, Color(0.5, 0.53, 0.55))
		_face_glow(airlock, WEST, -49.7, -49.3, 2.36, 2.42, -0.03, 0.0, Color("ff3a2a"), 3.0)
	_shared_dice()
	_end_zone()

# ---------------------------------------------------------------- the terminal

func _lay_terminal() -> void:
	_own_dice(71005)
	_begin_zone("train_b", "cold")
	area = ""
	# (On a night with a crash the train never comes in here: no car at the platform.)
	var train_in := not bool(night.get("crash", false)) and not bool(night.get("hub", false))
	if train_in:
		_room("car_b", deep, Rect2(-7, -319, 14, 4), 2.6, "car", {"walls": false, "floor": false, "ceiling": false, "lamps": "none"})
		_train_car(Vector3(0, UNDER, -317), NORTH)
	_end_zone()
	_begin_zone("terminal", "cold", ["train_b"])
	_room("terminal", deep, Rect2(-40, -345, 80, 26), 9.5, "bighall", {"bare": [SOUTH]})
	if train_in:
		_door("car_b", "terminal", 0.0, 2.4, {"kind": "script", "name": "car_b", "height": 2.2})
	_room("track_b", deep, Rect2(-40, -319, 80, 7), 9.5, "bighall", {"bare": [NORTH], "nav": false, "floor": false, "lamps": "none"})
	for side in [WEST, EAST]:
		_opening("track_b", side, -317.0, 5.4, {"kind": "join", "height": 4.6, "nav": false})
	_room("term_deck", deck, Rect2(-40, -345, 62, 4), 4.0, "bighall", {"walls": false, "floor": false, "ceiling": false, "lamps": "none"})
	_room("control", deck, Rect2(22, -345, 18, 6), 3.0, "panel", {"bare": [NORTH, EAST], "lamps": "none"})
	_door("term_deck", "control", -343.0, 1.6, {"kind": "slide"})
	_pane("control", SOUTH, 31.0, 15.0, 0.9, 2.5, "glass")
	_chunk("Kit", false)
	_track("track_b", -319.0, -1.0)
	if train_in:
		_train_ends(Vector3(0, UNDER, -317))
	for piece in [[-40.0, -1.4], [1.4, 40.0]]:
		_add_shape(rails, Vector3((float(piece[0]) + float(piece[1])) * 0.5, UNDER + 0.6, -319.1), Vector3(float(piece[1]) - float(piece[0]), 1.2, 0.1))
	_deck_floor(Rect2(-39.8, -344.8, 61.8, 3.8), DECK, UNDER, [[SOUTH, -39.8, -27.1], [SOUTH, -24.9, 22.0]])
	for x in [-36.0, -18.0, -8.0, 8.0, 18.0]:
		_part("plate", Vector3(x, UNDER + 1.95, -341.2), Vector3(0.24, 3.9, 0.24), Color("1d2124"))
		_solid(Vector3(x, UNDER + 1.95, -341.2), Vector3(0.24, 3.9, 0.24))
	for x in [24.0, 38.0]:
		_part("plate", Vector3(x, UNDER + 1.95, -339.3), Vector3(0.3, 3.9, 0.3), Color("1d2124"))
		_solid(Vector3(x, UNDER + 1.95, -339.3), Vector3(0.3, 3.9, 0.3))
	_deck_stairs(Vector3(-26, UNDER, -333.7), Vector3(-26, DECK, -341.0), deep, deck, Vector3(-26, UNDER, -333.0), Vector3(-26, DECK, -342.0))
	# (v0.89) On some nights the console of the control room is dead and the gate of the
	# facility is opened from an emergency desk on the floor of the hall (old_route).
	var control_at := str(old_route.get("control", "deck"))
	_console("control", SOUTH, 25.0, 37.0, [3, 1, 5, 4], "control" if control_at == "deck" else "")
	if control_at in ["west", "east"]:
		var desk_at := Vector3(-22.0, UNDER, -337.0) if control_at == "west" else Vector3(22.0, UNDER, -330.0)
		old_spots["control"] = _pult(desk_at, Vector3(0, 0, 1), "control", "NOTSTEUERUNG  ·  TOR ANLAGE", Color("ffb347"))
	_desk(Vector3(36.5, DECK, -343.0), PI / 2, 2)
	for row in [-326.0, -334.0]:
		for x in [-30.0, -15.0, 15.0, 30.0]:
			_pillar(Vector3(x, UNDER, row), 0.9, 9.5)
	_stores(Vector3(-33.0, UNDER, -324.0), 5)
	_stores(Vector3(34.0, UNDER, -336.0), 4)
	_stores(Vector3(-10.0, UNDER, -338.0), 3)
	_display(Vector3(-5.6, UNDER, -336.0), 0.0, 3.0, "terminal", "stele")
	_dress_terminal()
	_arrive_terminal()
	_model("industrial_storage_cart", Vector3(9.0, UNDER, -330.0), 1.2, {"far": 50.0})
	_part("plate", Vector3(0, UNDER + 4.6, -344.6), Vector3(10.0, 1.1, 0.12), Color("15181a"))
	var head := lettering("FORSCHUNGSTERMINAL  ·  SEKTOR  B", Vector3(0, UNDER + 4.6, -344.52), 54, Color("cfe6ff"))
	head.outline_size = 0
	_stripe(Vector3(-3.0, UNDER, -344.0), Vector3(-3.0, UNDER, -322.0), 0.16, Color("c9a227"))
	_stripe(Vector3(3.0, UNDER, -344.0), Vector3(3.0, UNDER, -322.0), 0.16, Color("c9a227"))
	_shared_dice()
	_end_zone()
	# --- what passes the windows on the way: a tunnel that is only there during the ride
	_begin_zone("tunnel", "under")
	_chunk("Tube", false)
	for wall in [-1.0, 1.0]:
		_part("beton", Vector3(0, UNDER + 1.4, -317.0 + wall * 3.0), Vector3(70.0, 5.2, 0.3), Color(0.2, 0.2, 0.2))
	_part("beton", Vector3(0, UNDER + 4.1, -317.0), Vector3(70.0, 0.3, 6.4), Color(0.18, 0.18, 0.18))
	for index in range(8):
		var bar := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.5, 1.4, 0.06)
		bar.mesh = mesh
		bar.material_override = _glow_material(Color("ffd9a0"), 5.0)
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bar.position = Vector3(-35.0 + index * 8.75, UNDER + 1.9, -317.0 + (2.8 if index % 2 == 0 else -2.8))
		var glow := OmniLight3D.new()
		glow.light_color = Color("ffd9a0")
		glow.light_energy = 2.4
		glow.omni_range = 7.0
		glow.position = Vector3(0, 0, -0.4 if index % 2 == 0 else 0.4)
		bar.add_child(glow)
		add_child(bar)
		ride_lamps.append(bar)
	_end_zone()

# ---------------------------------------------------------------- the simulation hall

## East of the terminal: a passage from its east wall (between the second freight lift and
## the duct) to the lock in the west wall of the simulation hall (TokyoHall). Nothing has to
## be opened for it: whoever has come in by train can walk over. The hall is only drawn
## from the passage on (TokyoHall._process). Only on a night that has the hall (its
## "tokyo", see HiveLayout.tokyo_of): otherwise nothing of it is built and the terminal's
## east wall stays whole.
func _lay_tokyo() -> void:
	if not bool(night.get("tokyo", false)):
		return
	var z := TOKYO_AT.z
	var lock_x := TOKYO_AT.x - TokyoHall.TK_HALL - 1.2
	_own_dice(71031)
	_begin_zone("tokyo_gang", "cold", ["terminal"])
	area = ""
	_room("tokyo_gang", deep, Rect2(40.0, z - 1.8, lock_x - 40.0, 3.6), 3.2, "panel", {"look": {"stripe": Color("c9a227")}})
	_door("terminal", "tokyo_gang", z, 2.2, {"kind": "frame", "height": 2.5})
	_chunk("Kit", false)
	# Signs: over the way in, in the terminal, and along the passage.
	_part("plate", Vector3(39.75, UNDER + 3.1, z), Vector3(0.12, 0.6, 3.4), Color("15181a"))
	var sign := lettering("SIMULATIONSHALLE B  ·  TOKIO  →", Vector3(39.68, UNDER + 3.1, z), 40, Color("9fe8ff"))
	sign.rotation.y = -PI / 2
	sign.outline_size = 0
	_glow_box(Vector3(39.7, UNDER + 2.62, z), Vector3(0.03, 0.05, 2.6), Color("ffb84d"), 3.0)
	for k in range(1, int((lock_x - 40.0) / 6.0)):
		var x := 40.0 + k * 6.0
		_glow_box(Vector3(x, UNDER + 0.02, z), Vector3(1.6, 0.02, 0.12), Color("2ff3ff"), 3.0, Basis(Vector3.UP, 0.0))
		_glow_box(Vector3(x + 0.95, UNDER + 0.02, z - 0.35), Vector3(0.5, 0.02, 0.1), Color("2ff3ff"), 3.0, Basis(Vector3.UP, 0.6))
		_glow_box(Vector3(x + 0.95, UNDER + 0.02, z + 0.35), Vector3(0.5, 0.02, 0.1), Color("2ff3ff"), 3.0, Basis(Vector3.UP, -0.6))
	_shared_dice()
	_end_zone()
	# (v0.91) In the night of the rocket launcher (TokyoConvoy) the hall has a second, barred
	# way out in its west wall: see _lay_tokyo_breach.
	var breach := TokyoConvoy.DOOR_Z if TokyoTasks.job_of(night) == TokyoTasks.CONVOY else INF
	tokyo = TokyoHall.build(self, TOKYO_AT, deep, tokyo_deck, true, breach)
	_zones_see("tokyo_gang", TokyoHall.ZONE)
	# (v0.89) An open doorway, not a sliding door: from the passage one looks into the hall and
	# from the hall back into the passage (the closed leaves were a black wall from both sides).
	_door("tokyo_gang", "tk_streets", z, 2.6, {"kind": "frame", "height": 2.9, "name": "tokyo_lock"})

## (v0.91) The night of the rocket launcher: behind the steel door in the hall's west wall
## (at the end of its north side street, TokyoConvoy.DOOR_Z) a lock chamber, and from it a
## service passage west to the guard room of the checkpoint. The door is barred (a script
## door that only the rocket opens); the guard room's end of the passage opens with it.
## (v0.93) When the night has a chain of areas after the terminal (seam s1), the passage is
## the way into it: it ends in a bay with freight lift T-2 (HiveLayout.BREACH_LIFT, built by
## _lay_seam_lifts), not at the guard room, and the terminal has no lift T-2 that night.
const BREACH_Z := -358.8
const BREACH_BAY := Rect2(28.0, -357.0, 6.0, 5.6)
## (v0.94) The south wall of the administration's corridor (ring_s), and where the passage's
## door into it lies along it.
const RING_SOUTH := -361.0
const BREACH_RING_X := 24.0
func _lay_tokyo_breach() -> void:
	if tokyo == null or not is_finite(tokyo.breach_z):
		return
	var door_z := TOKYO_AT.z + tokyo.breach_z
	var z := BREACH_Z
	var lock_x := TOKYO_AT.x - TokyoHall.TK_HALL - 1.2
	var to_lift := HiveLayout.breach_lift(night)
	# (v0.94) Without the lift the passage ends in the administration's corridor (ring_s),
	# through a door in its north wall: the guard room's door was behind its weapon cabinet.
	var west := BREACH_BAY.position.x if to_lift else 20.0
	var chamber_x := lock_x - 8.0
	_own_dice(71032)
	_begin_zone("tokyo_breach", "cold", ["admin"])
	area = ""
	# (v0.92) The chamber behind the door, from the door's line to the passage's.
	var low := minf(door_z, z) - 2.0
	var high := maxf(door_z, z) + 1.8
	_room("tokyo_breach_lock", deep, Rect2(chamber_x, low, 8.0, high - low), 4.0, "panel", {"look": {"stripe": Color("c9a227")}})
	var lane := Rect2(west, z - 1.8, chamber_x - west, 3.6) if to_lift else Rect2(west, RING_SOUTH, chamber_x - west, z + 1.8 - RING_SOUTH)
	_room("tokyo_breach", deep, lane, 3.4, "panel", {"look": {"stripe": Color("c9a227")}})
	_door("tokyo_breach", "tokyo_breach_lock", z, 3.0, {"kind": "frame", "height": 3.0})
	if to_lift:
		# The bay south of the passage's west end; the lift's cabin lies east of it.
		_room("tokyo_breach_bay", deep, BREACH_BAY, 3.4, "panel", {"look": {"stripe": Color("c9a227")}})
		_door("tokyo_breach", "tokyo_breach_bay", BREACH_BAY.get_center().x, 3.0, {"kind": "frame", "height": 3.0})
	else:
		_door("ring_s", "tokyo_breach", BREACH_RING_X, 2.4, {"kind": "script", "name": "tk_breach_guard", "height": 2.6})
	_chunk("Kit", false)
	var lift_title := str(HiveLayout.lift_spec(night, HiveLayout.breach_out(night)).get("title", "")) if to_lift else ""
	_sign_board("tokyo_breach_lock", HiveCore.WEST, z, 3.0, [["◄   " + lift_title if to_lift else "◄   VERWALTUNG", Color("ffcf8a")]], 3.0, 30)
	if to_lift:
		_sign_board("tokyo_breach", HiveCore.WEST, z, 3.0, [[lift_title + "   ◄", Color("ffcf8a")]], 2.6, 30)
	for k in range(1, int((chamber_x - west) / 6.0)):
		var x := west + k * 6.0
		_glow_box(Vector3(x, UNDER + 0.02, z), Vector3(1.6, 0.02, 0.12), Color("ffb84d"), 3.0, Basis(Vector3.UP, 0.0))
		_glow_box(Vector3(x - 0.95, UNDER + 0.02, z - 0.35), Vector3(0.5, 0.02, 0.1), Color("ffb84d"), 3.0, Basis(Vector3.UP, -0.6))
		_glow_box(Vector3(x - 0.95, UNDER + 0.02, z + 0.35), Vector3(0.5, 0.02, 0.1), Color("ffb84d"), 3.0, Basis(Vector3.UP, 0.6))
	_shared_dice()
	_end_zone()
	_zones_see("tokyo_breach", TokyoHall.ZONE)
	_door("tokyo_breach_lock", "tk_streets", door_z, 3.4, {"kind": "script", "name": TokyoConvoy.DOOR, "height": 3.2, "leaf": "shutter"})

# ---------------------------------------------------------------- offices and corridors

func _lay_admin() -> void:
	_own_dice(71006)
	_begin_zone("admin", "cold", ["terminal"])
	area = "admin"
	var blue: Color = GUIDE.admin
	var red: Color = GUIDE.security
	var gold: Color = GUIDE.cafe
	_room("checkpoint", deep, Rect2(-6, -361, 12, 16), 5.0, "panel", {"lamps": "none", "look": {"stripe": GUIDE.terminal}})
	# (v0.94) On some nights the big gate is wedged and the way in is the service passage off
	# the terminal's west wall (old_route "entry", see _lay_service_west).
	var entry := str(old_route.get("entry", "gate"))
	# (v0.94) Where the west gate leads straight into a chain of areas, the big gate stays
	# shut: that way is the night's (see _lay_walk_ins).
	if entry == "west" or uses_walk("terminal_w"):
		_door("terminal", "checkpoint", 0.0, 6.0, {"kind": "script", "height": 3.6, "name": "gate_admin_wedged"})
	else:
		_door("terminal", "checkpoint", 0.0, 6.0, {"kind": "gate", "area": "admin", "height": 3.6, "name": "gate_admin"})
	_room("guard", deep, Rect2(6, -361, 9, 12), 3.4, "panel", {"look": {"stripe": red}})
	_door("checkpoint", "guard", -358.5, 1.6, {"kind": "slide"})
	_pane("checkpoint", EAST, -353.5, 5.0, 1.0, 2.4, "glass", "guard")
	_room("scanner", deep, Rect2(-15, -361, 9, 12), 3.4, "panel", {"look": {"stripe": GUIDE.terminal}})
	_door("checkpoint", "scanner", -355.0, 2.0, {"kind": "slide"})
	# The ring: the main street of the administration, eight metres wide.
	_room("ring_s", deep, Rect2(-44, -369, 88, 8), 4.6, "panel", {"lamps": "none", "look": {"stripe": blue}})
	_door("checkpoint", "ring_s", 0.0, 4.0, {"kind": "slide", "leaf": "double"})
	_room("office", deep, Rect2(-44, -393, 28, 24), 3.6, "office", {"look": {"dead": 0.2, "stripe": blue}})
	_door("ring_s", "office", -38.0, 2.0, {"kind": "slide"})
	_door("ring_s", "office", -22.0, 2.0, {"kind": "slide"})
	_room("meeting", deep, Rect2(-16, -381, 12, 12), 3.6, "office", {"look": {"stripe": blue}})
	_door("ring_s", "meeting", -12.0, 2.0, {"kind": "slide"})
	_pane("ring_s", NORTH, -7.5, 4.0, 1.0, 2.4, "glass", "meeting")
	_room("copy", deep, Rect2(4, -385, 8, 16), 3.6, "office", {"look": {"stripe": red}})
	_door("ring_s", "copy", 8.0, 2.0, {"kind": "slide"})
	_room("security", deep, Rect2(12, -385, 18, 16), 3.8, "panel", {"look": {"light": Color("bcd2ff"), "energy": 1.1, "strip_color": Color("7fb0ff"), "stripe": red, "panel": Color(0.5, 0.53, 0.57)}})
	_door("ring_s", "security", 21.0, 2.0, {"kind": "slide"})
	_room("server", deep, Rect2(30, -393, 14, 24), 3.8, "panel", {"look": {"light": Color("7fb2ff"), "energy": 1.0, "floor": ["darkfloor", Color(0.5, 0.52, 0.56)], "stripe": red, "panel": Color(0.42, 0.45, 0.5), "strip_color": Color("5a9cff"), "strip_glow": 3.0}})
	_door("ring_s", "server", 37.0, 2.0, {"kind": "slide"})
	_door("security", "server", -377.0, 2.0, {"kind": "slide"})
	# (v0.89) Where a stretch of the corridor has caved in, a way round through the rooms
	# beside it (old_route): the post room and the security centre, or the meeting room and
	# the open office.
	var block := str(old_route.get("block", ""))
	var desk_room := str(old_route.get("desk", "security"))
	var cafe_way := str(old_route.get("cafe", "ring"))
	if block == "east":
		_door("copy", "security", -382.3, 1.6, {"kind": "slide"})
	elif block == "west":
		_door("meeting", "office", -379.0, 1.6, {"kind": "slide"})
	_room("archive", deep, Rect2(-44, -409, 20, 16), 3.6, "office", {"look": {"energy": 1.0, "dead": 0.34, "flicker": 0.25, "stripe": blue}})
	_door("office", "archive", -34.0, 2.0, {"kind": "slide"})
	_room("staff", deep, Rect2(-24, -405, 20, 12), 3.6, "office", {"look": {"stripe": blue}})
	_door("office", "staff", -20.0, 2.0, {"kind": "slide"})
	area = "cafe"
	_room("spine", deep, Rect2(-4, -405, 8, 36), 5.0, "panel", {"lamps": "none", "look": {"stripe": gold}})
	if cafe_way == "staff":
		# (v0.89) The gate off the corridor is jammed; the one from the staff room opens.
		_door("ring_s", "spine", 0.0, 4.0, {"kind": "script", "name": "gate_jammed", "height": 3.0})
		_door("staff", "spine", -396.2, 1.8, {"kind": "gate", "area": "cafe", "name": "gate_cafe", "height": 2.5})
	else:
		_door("ring_s", "spine", 0.0, 4.0, {"kind": "gate", "area": "cafe", "name": "gate_cafe", "height": 3.0})
	area = "admin"
	if entry == "west":
		_room("service_w_hatch", deep, SERVICE_W_HATCH, 3.2, "panel", {"look": {"stripe": GUIDE.terminal}})
		_door("terminal", "service_w_hatch", -339.0, 2.6, {"kind": "gate", "area": "admin", "height": 2.8, "name": "gate_admin"})
		_room("service_w", deep, SERVICE_W, 3.4, "tech", {"look": {"light": Color("ffd2a0"), "energy": 2.4}})
		_door("service_w_hatch", "service_w", -339.0, 2.4, {"height": 2.8})
		_room("service_w_end", deep, SERVICE_W_END, 3.2, "panel", {"look": {"stripe": GUIDE.admin}})
		_door("service_w", "service_w_end", -389.5, 2.2, {"height": 2.8})
		_door("service_w_end", "office", -389.5, 2.0, {"kind": "slide"})
	_chunk("Kit", false)
	# --- the way in: two lanes through scanner arches, a booth between them, a belt for
	# what people carried at either wall
	_passage("checkpoint", {"step": 5.2, "ribs": false, "tray": -1, "energy": 3.2, "reach": 11.0})
	for lane in [-2.9, 2.9]:
		for edge in [-1.4, 1.4]:
			var post := Vector3(lane + edge, UNDER, -350.0)
			_part("plate", post + Vector3(0, 1.25, 0), Vector3(0.3, 2.5, 0.9), Color("23282b"))
			_solid(post + Vector3(0, 1.25, 0), Vector3(0.3, 2.5, 0.9))
			_glow_box(post + Vector3(-signf(edge) * 0.155, 1.3, 0), Vector3(0.012, 1.7, 0.04), Color("7fe0a0"), 1.1)
		_part("plate", Vector3(lane, UNDER + 2.62, -350.0), Vector3(3.1, 0.26, 0.9), Color("23282b"))
		_glow_box(Vector3(lane, UNDER + 2.48, -350.0), Vector3(2.3, 0.03, 0.2), Color("7fe0a0"), 3.0)
		_floor_arrow(Vector3(lane, UNDER, -347.9), 0.0, Color("c9a227"))
	_desk(Vector3(0, UNDER, -350.3), PI, 4)
	for side in [-1.0, 1.0]:
		var belt := Vector3(side * 5.15, UNDER, -349.4)
		_part("steel", belt + Vector3(0, 0.42, 0), Vector3(0.9, 0.84, 3.2), Color("3a4146"))
		_part("plain", belt + Vector3(0, 0.85, 0), Vector3(0.74, 0.02, 3.1), Color("0e0f10"))
		_part("steel", belt + Vector3(0, 1.3, 0), Vector3(0.96, 0.9, 1.3), Color("4a5258"))
		for end in [-1.0, 1.0]:
			_part("plain", belt + Vector3(0, 1.17, end * 0.656), Vector3(0.7, 0.6, 0.012), Color("050606"))
		_led(belt + Vector3(-side * 0.485, 1.6, 0.4), Vector3(0.012, 0.05, 0.05), Color("5ee07a"), 3.0, 0.4)
		_solid(belt + Vector3(0, 0.9, 0), Vector3(0.96, 1.8, 3.2))
		_model("plastic_crate_02", belt + Vector3(0, 0.86, 1.15), 0.3 * side, {"scale": 1.1, "solid": false, "far": 30.0})
	_stripe(Vector3(-5.6, UNDER, -347.0), Vector3(5.6, UNDER, -347.0), 0.3, Color("c9a227"))
	_floor_text("KONTROLLE", Vector3(0, UNDER, -346.15), 110, Color("c9a227"))
	_sign_board("checkpoint", WEST, -348.4, 3.5, [["KONTROLLE  ·  AUSWEIS  BEREITHALTEN", GUIDE.terminal], ["VERWALTUNG  ·  KANTINE   ►", blue]], 4.8, 28)
	_stencil("checkpoint", EAST, -353.5, 3.75, "KONTROLLE", 120)
	_display(_face_point(room_of["checkpoint"], WEST, -352.4, 1.85, 0.0), _model_yaw(WEST), 2.0, "checkpoint")
	_model("cardboard_box_01", Vector3(-3.4, UNDER, -354.6), 0.7, {"scale": 1.3, "far": 30.0})
	_litter(Vector3(1.6, UNDER, -353.4), 1.3, 9)
	_smear(Vector3(2.9, UNDER, -352.0), Vector3(1.2, UNDER, -359.0), 0.3)
	# --- the guard room with the second supply point, and the room where bags were searched
	_supply(Vector3(14.3, UNDER, -355.0), Vector3(-1, 0, 0), "WACHRAUM")
	_desk(Vector3(8.0, UNDER, -352.4), -PI / 2, 4)
	_lockers("guard", NORTH, 9.0, 12.2, Color("3d4a54"))
	_lockers("scanner", WEST, -360.4, -356.0)
	_table(Vector3(-10.5, UNDER, -352.0), Vector3(3.0, 0.9, 1.0), Color("3c4246"))
	_model("plastic_crate_02", Vector3(-10.9, UNDER + 0.9, -352.0), 0.3, {"scale": 1.3, "solid": false, "far": 30.0})
	_model("plastic_crate_02", Vector3(-9.9, UNDER + 0.9, -352.1), 1.1, {"scale": 1.3, "solid": false, "far": 30.0})
	_shelf(Vector3(-10.6, UNDER, -360.5), 0.0, 4.0, 0.5, 2.0, 4, Color("4a5258"), 0.8)
	# --- the ring: a coffer of light in every bay, a line on the floor to every wing, a
	# plate at every door
	_passage("ring_s", {"step": 5.84, "energy": 2.3, "reach": 10.0, "dead": [3, 11], "fail": [12], "tray": SOUTH})
	for x in [-0.9, 0.9]:
		_stripe(Vector3(x, UNDER, -368.9), Vector3(x, UNDER, -361.1), 0.12, gold)
	_stripe(Vector3(-1.7, UNDER, -366.9), Vector3(-1.7, UNDER, -361.1), 0.12, blue)
	_stripe(Vector3(-42.5, UNDER, -366.9), Vector3(-1.7, UNDER, -366.9), 0.12, blue)
	_stripe(Vector3(1.7, UNDER, -366.9), Vector3(1.7, UNDER, -361.1), 0.12, red)
	_stripe(Vector3(1.7, UNDER, -366.9), Vector3(42.5, UNDER, -366.9), 0.12, red)
	for stub in [[-38.0, blue, "A-01", "BÜRO  WEST", 1.0], [-22.0, blue, "A-02", "BÜRO  OST", -1.0], [-12.0, blue, "A-03", "BESPRECHUNG", 1.0], [8.0, red, "A-04", "POSTSTELLE", 1.0], [21.0, red, "S-01", "SICHERHEIT", 1.0], [37.0, red, "S-02", "SERVER", 1.0]]:
		var door_x := float(stub[0])
		var tone: Color = stub[1]
		_stripe(Vector3(door_x, UNDER, -368.7), Vector3(door_x, UNDER, -366.9), 0.12, tone)
		_door_tag("ring_s", NORTH, door_x + 1.55 * float(stub[4]), str(stub[2]), str(stub[3]), tone.lightened(0.45))
	_sign_board("ring_s", NORTH, 0.0, 3.62, [["▲   KANTINE  ·  ZENTRALRAUM  B2", gold], ["◄   BÜROS  ·  ARCHIV  ·  PERSONAL", blue], ["SICHERHEIT  ·  SERVER   ►", red]], 5.4, 30)
	_stencil("ring_s", SOUTH, -11.7, 3.25, "B2", 220)
	_stencil("ring_s", SOUTH, 11.7, 3.25, "VERWALTUNG", 104)
	_floor_arrow(Vector3(-20.0, UNDER, -365.2), PI / 2, blue)
	_floor_arrow(Vector3(20.0, UNDER, -365.2), -PI / 2, red)
	# (Where a freight lift of the night stands instead, see _lay_seam_lifts.)
	if not uses_lift("admin_w") and not uses_walk("ring_w"):
		_sealed_door("ring_s", WEST, -365.0)
	if not uses_lift("admin_o"):
		_sealed_door("ring_s", EAST, -365.0)
	_model("wheelchair_01", Vector3(-28.0, UNDER, -363.4), 2.2, {"far": 40.0})
	_model("metal_trash_can", Vector3(27.0, UNDER, -361.9), 0.0, {"height": 0.9, "far": 40.0})
	_plant(Vector3(-3.3, UNDER, -361.75), 1.3)
	_plant(Vector3(3.3, UNDER, -361.75), 1.3)
	if block != "west":
		_bench(Vector3(-17.5, UNDER, -361.55), PI, 2.4)
	if block != "east":
		_bench(Vector3(17.5, UNDER, -361.55), PI, 2.4)
	if block == "east":
		_cave_in(16.0, -369.0, -361.0, 4.6)
	elif block == "west":
		_cave_in(-17.0, -369.0, -361.0, 4.6)
	if cafe_way == "staff":
		# (The jammed gate's lamp red; nothing written before it.)
		_glow_box(Vector3(0, UNDER + 3.45, -368.75), Vector3(2.0, 0.08, 0.06), Color("ff3a2a"), 4.0)
	# Somebody tried to hold the east wing.
	_barricade(Vector3(30.5, UNDER, -366.3), PI / 2, 4.6)
	_blot(Vector3(28.6, UNDER, -364.2), 1.0, 0.7)
	_smear(Vector3(28.4, UNDER, -364.0), Vector3(22.4, UNDER, -367.6), 0.3)
	_blot(Vector3(32.2, UNDER, -366.0), 1.3, 0.9, Color(0.02, 0.02, 0.02, 0.7))
	_litter(Vector3(-9.0, UNDER, -364.5), 1.6, 8)
	_litter(Vector3(33.0, UNDER, -363.4), 1.4, 7)
	# --- the open office: desks in bays of cloth walls, some of them pushed over
	var office: Dictionary = room_of["office"]
	for row in range(3):
		var z := -374.0 - row * 6.0
		var away := 1.0 if row != 1 else -1.0
		for piece in [[-43.0, -32.6], [-29.9, -19.4]]:
			_partition(Vector3(float(piece[0]), UNDER, z + away * 0.72), Vector3(float(piece[1]), UNDER, z + away * 0.72))
		for wing in [-37.3, -24.5]:
			_partition(Vector3(wing, UNDER, z + away * 0.69), Vector3(wing, UNDER, z - away * 0.9), 1.2)
		for column in range(4):
			var at := Vector3(-40.5 + column * 6.4, UNDER, z)
			if (row * 4 + column) % 5 == 3:
				_table(at + Vector3(0.3, 0, -away * 0.5), Vector3(1.6, 0.76, 0.8), Color("5d6468"), 0.5)
				_office_chair(at + Vector3(-0.7, 0, -away * 1.7), 2.1 + column, true)
				_litter(at + Vector3(0.6, 0, -away * 1.5), 0.9, 7)
			else:
				_desk(at, PI if row != 1 else 0.0, 1 + (row + column) % 3)
	if entry == "west":
		# (The door from the service passage is where the first of them stood.)
		_lockers("office", WEST, -387.6, -385.0, Color("5d6468"))
	else:
		_lockers("office", WEST, -391.5, -385.0, Color("5d6468"))
	_model("modern_arm_chair_01", Vector3(-18.5, UNDER, -390.5), -0.8, {"far": 40.0})
	_machine("office", SOUTH, -30.0, "cooler")
	_machine("office", EAST, -374.5)
	_board("office", EAST, -388.0, 2.6)
	_board("office", WEST, -378.0, 2.2, true)
	_door_tag("office", NORTH, -32.45, "A-05", "ARCHIV", blue.lightened(0.45))
	_door_tag("office", NORTH, -21.55, "A-06", "PERSONAL", blue.lightened(0.45))
	_face_box(office, WEST, "plate", -372.6, -369.9, 1.25, 2.55, -0.06, -0.04, Color("0c0e0f"))
	_screen(Transform3D(Basis(Vector3.UP, PI / 2), _face_point(office, WEST, -371.25, 1.9, -0.066)), Vector3.ZERO, Vector2(2.5, 1.1), 2, 0.4)
	_plant(Vector3(-17.0, UNDER, -370.1), 1.4)
	_plant(Vector3(-43.0, UNDER, -392.0), 1.5)
	_office_chair(Vector3(-31.4, UNDER, -378.4), 0.6, true)
	_litter(Vector3(-31.2, UNDER, -376.0), 1.2, 9)
	_litter(Vector3(-22.0, UNDER, -389.5), 1.4, 9)
	_blot(Vector3(-27.5, UNDER, -390.2), 0.9, 0.6)
	_smear(Vector3(-28.4, UNDER, -390.4), Vector3(-33.4, UNDER, -392.2), 0.28)
	# --- the meeting room
	_carpet(Vector3(-10.0, UNDER, -375.5), Vector2(8.6, 4.8), Color(0.14, 0.18, 0.28))
	_table(Vector3(-10.0, UNDER, -375.5), Vector3(6.0, 0.76, 1.8), Color("3a3f44"))
	for i in range(4):
		_chair(Vector3(-12.3 + i * 1.5, UNDER, -374.2), PI, Color("23292d"))
		_chair(Vector3(-12.3 + i * 1.5, UNDER, -376.8), 0.0, Color("23292d"), i == 2)
	var meeting: Dictionary = room_of["meeting"]
	_face_box(meeting, NORTH, "plate", -11.45, -8.55, 1.12, 2.68, -0.054, -0.04, Color("0c0e0f"))
	_screen(Transform3D(Basis(Vector3.UP, 0.0), _face_point(meeting, NORTH, -10.0, 1.9, -0.06)), Vector3.ZERO, Vector2(2.6, 1.4), 8, 0.3)
	_board("meeting", WEST, -376.0, 2.6)
	_counter("meeting", EAST, -379.8, -377.2, Color(0.3, 0.33, 0.36), Color(0.6, 0.62, 0.63), 0.5)
	if block != "west":
		_plant(Vector3(-15.0, UNDER, -380.0), 1.5)
	_litter(Vector3(-10.0, UNDER + 0.77, -375.5), 0.8, 8)
	# --- the post room: copiers, pigeonholes, parcels nobody fetched
	_against("copy", EAST, -372.0, "steel_frame_shelves_01", {"height": 2.2})
	_against("copy", EAST, -375.0, "steel_frame_shelves_01", {"height": 2.2})
	_machine("copy", WEST, -372.4)
	_machine("copy", WEST, -374.6)
	_table(Vector3(8.0, UNDER, -380.4), Vector3(2.6, 0.95, 1.2), Color("787d80"))
	_shelf(Vector3(8.0, UNDER, -384.5), 0.0, 5.2, 0.5, 2.1, 5, Color("5d6468"), 0.9)
	_model("cardboard_box_01", Vector3(9.3, UNDER, -382.6), 0.4, {"scale": 1.4, "far": 30.0})
	_model("cardboard_box_01", Vector3(7.6, UNDER + 0.95, -380.3), 1.3, {"scale": 1.2, "solid": false, "far": 30.0})
	_litter(Vector3(6.6, UNDER, -376.8), 1.2, 10)
	# --- the security centre: a wall of screens and the desk that lifts the lockdown
	var security: Dictionary = room_of["security"]
	for row in range(2):
		for column in range(6):
			_screen(Transform3D(Basis(Vector3.UP, 0.0), _face_point(security, NORTH, 14.5 + column * 2.6, 1.75 + row * 0.85, -0.07)), Vector3.ZERO, Vector2(1.3, 0.75), [4, 1, 9, 5, 3, 8][(row * 2 + column) % 6], -1.0)
	_face_box(security, NORTH, "plate", 13.4, 28.6, 1.3, 3.1, -0.06, 0.0, Color("101214"))
	_console("security", NORTH, 16.0, 26.0, [5, 3, 1, 4], "security" if desk_room == "security" else "")
	_desk(Vector3(15.0, UNDER, -374.0), PI / 2, 4)
	_desk(Vector3(27.0, UNDER, -374.0), -PI / 2, 5)
	if block == "east":
		_lockers("security", WEST, -380.6, -378.4, Color("3d4a54"))
	else:
		_lockers("security", WEST, -384.0, -380.0, Color("3d4a54"))
	_lockers("security", EAST, -383.8, -380.2, Color("2c3236"))
	_door_tag("security", EAST, -375.45, "S-02", "SERVER", red.lightened(0.45))
	_display(_face_point(security, WEST, -374.4, 1.98, 0.0), _model_yaw(WEST), 2.6, "security")
	_office_chair(Vector3(22.6, UNDER, -379.6), 1.1, true)
	_blot(Vector3(19.6, UNDER, -379.0), 1.0, 0.7)
	_litter(Vector3(24.0, UNDER, -377.4), 1.2, 8)
	# --- the servers: two rows of racks under a cold light, the cooling at the far end
	for row in range(2):
		for i in range(8):
			_server_rack(Vector3(33.5 + row * 6.0, UNDER, -374.0 - i * 2.1), PI / 2 if row == 0 else -PI / 2, ["compute", "storage", "network"][(i + row) % 3], "S-%02d" % (row * 8 + i + 1))
	_chunk("Kit", false)
	var server: Dictionary = room_of["server"]
	for x in [35.0, 38.0]:
		_glow_box(Vector3(x, UNDER + 0.012, -381.35), Vector3(0.05, 0.012, 17.4), Color("3f8cff"), 3.2)
	for x in [33.4, 39.6]:
		_part("plate", Vector3(x, UNDER + 2.9, -381.35), Vector3(0.5, 0.05, 17.4), Color("2b2f31"))
		_pipe(Vector3(x - 0.12, UNDER + 2.96, -390.0), Vector3(x - 0.12, UNDER + 2.96, -372.7), 0.04, Color("17191b"), 6)
		_pipe(Vector3(x + 0.1, UNDER + 2.96, -390.0), Vector3(x + 0.1, UNDER + 2.96, -372.7), 0.03, Color("2b3a4a"), 6)
	_face_box(server, NORTH, "steel", 32.6, 41.4, 0.0, 2.5, -0.9, 0.0, Color("59626a"))
	for k in range(4):
		_face_box(server, NORTH, "plain", 33.0 + k * 2.15, 34.75 + k * 2.15, 0.5, 2.0, -0.912, -0.9, Color("15181a"))
		_led(_face_point(server, NORTH, 33.2 + k * 2.15, 2.25, -0.906), Vector3(0.08, 0.05, 0.012), Color("5ee07a") if k != 2 else Color("ff3a2a"), 3.0, 1.0 if k != 2 else 0.4)
	_solid(_face_centre(server, NORTH, 32.6, 41.4, 0.0, 2.5, -0.9, 0.0), _face_size(NORTH, 32.6, 41.4, 0.0, 2.5, -0.9, 0.0))
	_desk(Vector3(42.0, UNDER, -371.4), -PI / 2, 5)
	# --- the archive: shelves of files, half in the dark
	for i in range(4):
		_shelf(Vector3(-40.0 + i * 4.2, UNDER, -401.5), PI / 2, 9.0, 0.6, 2.4, 5, Color("4a5258"), 0.85)
	_chunk("Kit", false)
	_model("cardboard_box_01", Vector3(-27.0, UNDER, -396.0), 1.0, {"scale": 1.5, "far": 30.0})
	_model("cardboard_box_01", Vector3(-33.6, UNDER, -407.6), 0.2, {"scale": 1.5, "far": 30.0})
	_model("hand_truck", Vector3(-26.0, UNDER, -406.0), 2.4, {"far": 40.0})
	_desk(Vector3(-25.6, UNDER, -395.0), -PI / 2, 0)
	_litter(Vector3(-33.8, UNDER, -398.0), 1.3, 12)
	_litter(Vector3(-37.8, UNDER, -404.0), 1.0, 9)
	_office_chair(Vector3(-29.6, UNDER, -404.6), 2.6, true)
	# --- the staff room: lockers, a kitchenette, a place to sit
	_lockers("staff", NORTH, -22.6, -14.0)
	_sofa(Vector3(-8.5, UNDER, -394.1), PI, Color("2a3a46"), 2.4)
	_table(Vector3(-8.5, UNDER, -395.9), Vector3(1.4, 0.5, 0.8), Color("3c4246"))
	_counter("staff", EAST, -403.6, -399.4, Color(0.3, 0.33, 0.36), Color(0.6, 0.62, 0.63))
	var staff: Dictionary = room_of["staff"]
	_face_box(staff, EAST, "plain", -403.2, -402.6, 0.92, 1.24, -0.5, -0.1, Color("d8d8d2"))
	_face_box(staff, EAST, "plain", -400.6, -400.2, 0.92, 1.3, -0.42, -0.14, Color("1b1d1f"))
	_face_box(staff, EAST, "steel", -398.9, -398.1, 0.0, 1.9, -0.72, -0.05, Color("c4c8c4"))
	_solid(_face_centre(staff, EAST, -398.9, -398.1, 0.0, 1.9, -0.72, 0.0), _face_size(EAST, -398.9, -398.1, 0.0, 1.9, -0.72, 0.0))
	_mess_table(Vector3(-17.0, UNDER, -399.2))
	_mess_table(Vector3(-11.6, UNDER, -401.4))
	_board("staff", SOUTH, -13.0, 2.2, true)
	if cafe_way != "staff":
		_plant(Vector3(-5.0, UNDER, -394.0), 1.3)
	_litter(Vector3(-14.0, UNDER, -396.4), 1.0, 6)
	# --- the spine to the canteen: somebody built a barricade here, and it did not hold
	_passage("spine", {"step": 5.93, "energy": 2.4, "reach": 10.0, "lines": [[-0.9, gold], [0.9, gold]], "tray": WEST, "fail": [3]})
	_stencil("spine", WEST, -384.05, 3.1, "KANTINE", 170)
	_stencil("spine", EAST, -389.97, 3.1, "B2  ▲", 170)
	_display(_face_point(room_of["spine"], EAST, -378.1, 1.98, 0.0), _model_yaw(EAST), 2.6, "admin")
	for z in [-374.0, -386.5, -401.5]:
		_floor_arrow(Vector3(0, UNDER, z), 0.0, gold)
	_bench(Vector3(3.3, UNDER, -372.2), -PI / 2, 2.2)
	_barricade(Vector3(-1.5, UNDER, -401.0 if cafe_way == "staff" else -397.4), 0.0, 4.2)
	# (v0.89) The desk that lifts the lockdown, where this night has it (old_route).
	var red_tint := Color("ff5a3a")
	match desk_room:
		"archive":
			old_spots["security"] = _pult(Vector3(-24.75, UNDER, -401.0), Vector3(-1, 0, 0), "security", "SPERRSTEUERUNG", red_tint)
		"server":
			old_spots["security"] = _pult(Vector3(43.25, UNDER, -379.5), Vector3(-1, 0, 0), "security", "SPERRSTEUERUNG", red_tint)
		"staff":
			old_spots["security"] = _pult(Vector3(-11.5, UNDER, -404.25), Vector3(0, 0, 1), "security", "SPERRSTEUERUNG", red_tint)
	_stores(Vector3(-2.4, UNDER, -399.6), 2)
	_blot(Vector3(2.0, UNDER, -396.4), 1.1, 0.8)
	_smear(Vector3(2.1, UNDER, -396.8), Vector3(1.5, UNDER, -403.6), 0.3)
	_blot(Vector3(-0.6, UNDER, -395.6), 1.5, 1.0, Color(0.02, 0.02, 0.02, 0.66))
	_litter(Vector3(1.4, UNDER, -392.5), 1.2, 7)
	if entry == "west":
		_lay_service_west()
	_shared_dice()
	_end_zone()

## (v0.94) The forks of the old route further on (HiveLayout.old_route): the rooms they add.
## The service passage west of the terminal (entry "west"): a hatch off the terminal's west
## wall, a long passage north beside the administration, its end into the open office.
const SERVICE_W_HATCH := Rect2(-53, -341, 13, 4)
const SERVICE_W := Rect2(-58, -392, 5, 55)
const SERVICE_W_END := Rect2(-53, -391.5, 9, 4)
## The supply passage from the canteen's store to the sick bay (exit "west").
const SUPPLY_W := Rect2(-36, -459, 5, 34)
## The plant passage from the kitchen to the plant rooms (exit "east").
const PLANT_E := Rect2(33.5, -449, 4, 26)
const PLANT_E_LINK := Rect2(37.5, -449, 2.5, 4)
## The distribution room behind the sick bay (power "west").
const PLANT_W := Rect2(-48, -459, 10, 12)
## The cooling passage from the cold store to the flooded laboratory (labs "east").
const COLD_STUB := Rect2(28, -541, 4, 4)
const COLD_GANG := Rect2(32, -575, 4, 38)
const COLD_LINK := Rect2(30, -575, 2, 4)
## The locks beside the middle one (lock "west": into laboratory A, "east": into C).
const DECON_W := Rect2(-20, -501, 8, 12)
const DECON_E := Rect2(17, -501, 6, 12)
## Where the laboratory corridor has caved in on a night that has it (labs "west"/"east").
const LAB_BLOCK_Z := -538.5
## Where the helicopter comes down (old_route "landing"): on the drive as ever, or on the
## lawn west or east of the villa.
## (The east one lies north of the pergola: at z 18 its gravel lay over the pergola's
## paving and two rows of its columns stood on the pad.)
const LANDING_PADS := {"south": Vector3(0, 0, 68), "west": Vector3(-40, 0, 21), "east": Vector3(40, 0, 13)}
## Facings of the places old_spots moves (merged over `facings`).
var old_facings: Dictionary = {}
## The rooms of the administration (the stage "admin" ends in one of them).
const ADMIN_INNER := ["ring_s", "office", "meeting", "copy", "security", "server", "archive", "staff", "checkpoint"]

## (v0.94) The gates of the old map that lead straight into a chain of areas, on a night
## that has one (HiveLayout.DOORS): the doorway from the old room into the passage at the
## chain's head. It is a gate of the area that the terminal's control opens ("admin").
func _lay_walk_ins() -> void:
	var chains: Array = night.get("chains", [])
	for index in HiveLayout.walked_chains(night):
		var chain: Dictionary = chains[index]
		var gate: Dictionary = HiveLayout.DOORS[str(chain.out)]
		var head := str(chain.first)
		var inside := "%s_gang" % head
		if not room_of.has(inside) or not room_of.has(str(gate.room)):
			push_error("HiveMap: no room for the walk-in gate %s" % str(chain.out))
			continue
		var mouth: Vector2 = gate.mouth
		var along := mouth.y if int(gate.side) in [WEST, EAST] else mouth.x
		_begin_zone(str(room_of[str(gate.room)].zone))
		# (Opened when the chain's stage begins: HiveAreaRun.enter.)
		_door(str(gate.room), inside, along, 3.0, {"kind": "script", "height": 3.4, "name": "walk_%s" % str(chain.out)})
		_chunk("Kit", false)
		# Over the gate, on the old room's side, the facility's own plate: what lies behind it.
		var tall := float(room_of[str(gate.room)].height)
		_sign_board(str(gate.room), int(gate.side), along, minf(3.9, tall - 0.5), [["SEKTOR  " + HiveAreaRun.sector({"chain": index}) + "  ·  " + str(gate.title), Color("ffcf8a")]], 4.4, 28)
		_end_zone()
		areal_points["walk_%s" % str(chain.out)] = Vector3(mouth.x - HiveCore.OUT[int(gate.toward)].x * 1.5, UNDER, mouth.y - HiveCore.OUT[int(gate.toward)].y * 1.5)
		if str(chain.out) == "terminal_w":
			old_spots["gate_admin"] = areal_points["walk_terminal_w"]

## Whether a gate of the old map leads into a chain of areas this night (HiveLayout.DOORS).
func uses_walk(id: String) -> bool:
	for chain: Dictionary in night.get("chains", []):
		if str(chain.get("out", "")) == id:
			return true
	return false

## The rooms of the old map that this night's forks lead the squad through or to (no weapon
## cache stands in them: HiveCaches.furnish).
func fork_rooms() -> Array:
	var out: Array = []
	if str(old_route.get("entry", "gate")) == "west" or str(old_route.get("block", "")) == "west":
		out.append("office")
	match str(old_route.get("block", "")):
		"west":
			out.append("meeting")
		"east":
			out.append_array(["copy", "security"])
	# (The forks of v0.89 too: the room of the lockdown desk, the staff room the jammed gate
	# sends the squad through.)
	var desk := str(old_route.get("desk", "security"))
	if desk != "security":
		out.append(desk)
	if str(old_route.get("cafe", "ring")) == "staff" and not out.has("staff"):
		out.append("staff")
	match str(old_route.get("exit", "north")):
		"west":
			out.append_array(["cafe_store", "med"])
		"east":
			out.append("kitchen_f")
	match str(old_route.get("power", "generator")):
		"pump":
			out.append("pump")
		"west":
			out.append("med")
	match str(old_route.get("labs", "corridor")):
		"west":
			out.append_array(["lab_b", "quarantine"])
		"east":
			# (The wet laboratory's cache stands at the wall the cooling passage runs behind.)
			out.append_array(["cryo", "flooded"])
	match str(old_route.get("lock", "middle")):
		"west":
			out.append("lab_a")
		"east":
			out.append("lab_c")
	return out

## What a stage of the old route says this night where its route forks: {goal, marker}
## (the name of a point), or {} where it is as it always was.
func old_way(stage_id: String) -> Dictionary:
	match stage_id:
		"decon":
			match str(old_route.get("lock", "middle")):
				"west":
					return {"goal": "Die Schleuse klemmt: durch die Schleuse West ins Labor A", "marker": "decon_side"}
				"east":
					return {"goal": "Die Schleuse klemmt: durch die Schleuse Ost ins Labor C", "marker": "decon_side"}
		"villa":
			match str(old_route.get("villa", "hall")):
				"west":
					return {"goal": "Die Tür zum Speisesaal ist verbarrikadiert: über Salon und Bibliothek hinein"}
				"east":
					return {"goal": "Die Tür zum Speisesaal ist verbarrikadiert: über Galerie und Küche hinein"}
		"admin":
			if str(old_route.get("entry", "gate")) == "west":
				return {"goal": "Das Tor klemmt: durch den Versorgungsgang West in die Verwaltung", "marker": "service_w_end"}
		"atrium":
			match str(old_route.get("exit", "north")):
				"west":
					return {"goal": "Das Nordtor klemmt: über Lager und Krankenstation zum Zentralraum", "marker": "med"}
				"east":
					return {"goal": "Das Nordtor klemmt: durch die Küche und den Technikgang zum Generatorraum", "marker": "generator"}
		"generator":
			match str(old_route.get("power", "generator")):
				"pump":
					return {"goal": "Im Pumpenraum den Notstrom der Schleuse einschalten", "marker": "power"}
				"west":
					return {"goal": "Im Notstromverteiler hinter der Krankenstation den Notstrom einschalten", "marker": "power"}
		"labs":
			match str(old_route.get("labs", "corridor")):
				"west":
					return {"goal": "Der Laborgang ist verschüttet: durch Labor B und die Quarantäne zur Eindämmung"}
				"east":
					return {"goal": "Der Laborgang ist verschüttet: durchs Kryolager und den Kühlgang zur Kreuzung"}
	return {}

## The service passage west of the terminal, furnished (entry "west").
func _lay_service_west() -> void:
	_chunk("Kit", false)
	old_spots["service_w_end"] = Vector3(-48.5, UNDER, -389.5)
	old_spots["gate_admin"] = Vector3(-38.6, UNDER, -339.0)
	var amber := Color("c9a227")
	var term: Dictionary = room_of["terminal"]
	# The big gate is wedged: a beam across it, its lamp red, words on the floor before it.
	_part("steel", Vector3(0, UNDER + 1.4, -344.2), Vector3(7.4, 0.36, 0.36), Color("5a4a2a"), Vector3(0, 0, 9))
	_part("steel", Vector3(-2.6, UNDER + 0.9, -343.9), Vector3(0.3, 1.8, 0.3), Color("3a3d40"), Vector3(0, 0, -14))
	_glow_box(Vector3(0, UNDER + 3.95, -344.75), Vector3(2.0, 0.08, 0.06), Color("ff3a2a"), 4.0)
	_sign_board("terminal", WEST, -339.0, 3.4, [["VERSORGUNGSGANG  W  ·  VERWALTUNG   ▲", amber]], 4.4, 28)
	_face_glow(term, WEST, -340.4, -337.6, 2.95, 3.0, -0.08, -0.04, Color("ffb347"), 3.0)
	# The passage: pipes along its wall, cable trays, crates of what was brought this way.
	var gang: Dictionary = room_of["service_w"]
	_passage("service_w", {"step": 5.6, "light": Color("ffd2a0"), "energy": 2.0, "reach": 9.0, "dead": [2, 6], "fail": [4], "lines": [[0.0, amber, 0.14]], "tray": WEST})
	for y in [2.5, 2.8]:
		_pipe(_face_point(gang, WEST, -340.0, y, -0.25), _face_point(gang, WEST, -390.0, y, -0.25), 0.07, Color("4a5a50") if y < 2.6 else Color("6a4a2a"), 8, "steel")
	for z in [-346.0, -362.0, -378.0]:
		_floor_arrow(Vector3(-55.5, UNDER, z), 0.0, amber)
	_stores(Vector3(-56.4, UNDER, -352.0), 2)
	_stores(Vector3(-56.4, UNDER, -371.0), 2)
	_litter(Vector3(-55.0, UNDER, -360.0), 1.0, 6)
	_blot(Vector3(-55.2, UNDER, -383.0), 1.1, 0.8)
	_smear(Vector3(-55.4, UNDER, -383.4), Vector3(-55.6, UNDER, -389.0), 0.28)
	_stencil("service_w", EAST, -350.0, 2.2, "V-W", 150, Color(0.78, 0.6, 0.2))
	_stencil("service_w", EAST, -374.0, 2.2, "VERWALTUNG  ▲", 90, Color(0.78, 0.6, 0.2))
	_sign_board("service_w_end", NORTH, -48.5, 2.6, [["BÜROS  ·  VERWALTUNG   ►", GUIDE.admin]], 3.0, 26)
	_floor_arrow(Vector3(-48.5, UNDER, -389.5), -PI / 2, GUIDE.admin)

## Where the north gate of the canteen stays wedged (exit "west" or "east"): its lamp red,
## words on the floor, arrows to the way that opens instead.
func _wedged_north(way: String) -> void:
	# (Only its lamp red: no words or arrows that tell the squad where to go.)
	_glow_box(Vector3(0, UNDER + 3.45, -434.75), Vector3(2.0, 0.08, 0.06), Color("ff3a2a"), 4.0)

## The supply passage from the store to the sick bay (exit "west").
func _lay_supply_west() -> void:
	_chunk("Kit", false)
	_wedged_north("west")
	var cyan: Color = GUIDE.med
	var gang: Dictionary = room_of["supply_w"]
	_passage("supply_w", {"step": 5.6, "light": Color("e8f2ff"), "energy": 2.0, "reach": 9.0, "dead": [3], "fail": [1], "lines": [[0.0, cyan, 0.14]], "tray": EAST})
	for z in [-430.0, -442.0, -453.0]:
		_floor_arrow(Vector3(-33.5, UNDER, z), 0.0, cyan)
	_pipe(_face_point(gang, WEST, -426.0, 2.7, -0.22), _face_point(gang, WEST, -458.0, 2.7, -0.22), 0.06, Color("8fa9a6"), 8, "steel")
	_stencil("supply_w", WEST, -436.0, 2.1, "VERSORGUNG", 110, Color(0.3, 0.55, 0.6))
	_stencil("supply_w", EAST, -449.0, 2.1, "KRANKENSTATION  ▲", 80, Color(0.3, 0.55, 0.6))
	_model("hand_truck", Vector3(-35.0, UNDER, -437.5), 0.4, {"far": 40.0})
	_stores(Vector3(-34.9, UNDER, -446.0), 2)
	_model("medical_box", Vector3(-32.0, UNDER, -451.5), 1.1, {"scale": 1.3, "far": 30.0})
	_litter(Vector3(-33.5, UNDER, -441.0), 1.0, 6)
	_blot(Vector3(-33.2, UNDER, -455.5), 1.0, 0.7)
	_sign_board("cafe_store", NORTH, -33.5, 2.95, [["▲   KRANKENSTATION  ·  ZENTRALRAUM", cyan]], 3.4, 24)

## The distribution room behind the sick bay (power "west"): switch cabinets, cables, the
## desk that switches the lock's power on. Returns where one stands to use it.
func _lay_plant_west() -> Vector3:
	_chunk("Kit", false)
	var room: Dictionary = room_of["plant_w"]
	var orange: Color = GUIDE.tech
	for k in range(5):
		var a := -457.6 + k * 1.2
		_face_box(room, WEST, "steel", a - 0.55, a + 0.55, 0.0, 2.2, -0.6, 0.0, Color("2c3236"))
		_face_box(room, WEST, "plain", a - 0.45, a + 0.45, 0.4, 2.0, -0.612, -0.6, Color("1b1f22"))
		_led(_face_point(room, WEST, a, 2.05, -0.61), Vector3(0.012, 0.07, 0.07), Color("ff3a2a") if k % 2 == 0 else Color("ffb347"), 3.0, 0.4 + k * 0.1)
	_solid(_face_centre(room, WEST, -458.2, -452.2, 0.0, 2.2, -0.6, 0.0), _face_size(WEST, -458.2, -452.2, 0.0, 2.2, -0.6, 0.0))
	for y in [2.9, 3.15]:
		_pipe(_face_point(room, EAST, -458.4, y, -0.2), _face_point(room, EAST, -447.6, y, -0.2), 0.05, Color("1b1b1b"), 6)
	_wall_sign("NOTSTROMVERTEILER  WEST", _face_point(room, SOUTH, -43.0, 2.85, -0.05), 22, Color("c9a227"), PI)
	_floor_text("NOTSTROM", Vector3(-43.0, UNDER, -452.0), 70, orange, PI)
	_house_prop("gas_cylinder", Vector3(-39.0, UNDER, -448.2), 0.7, {"far": 40.0})
	_stores(Vector3(-46.8, UNDER, -448.4), 2)
	_blot(Vector3(-42.0, UNDER, -455.0), 1.2, 0.8, Color(0.03, 0.03, 0.025, 0.7))
	_wall_sign("NOTSTROM", _face_point(room_of["med"], SOUTH, -41.5, 2.75, -0.05), 20, Color("c9a227"), PI)
	return _pult(Vector3(-42.0, UNDER, -449.0), Vector3(0, 0, -1), "generator", "NOTSTROM  ·  SCHLEUSE", Color("ffb347"))

## The plant passage from the kitchen to the plant rooms (exit "east").
func _lay_plant_east() -> void:
	_chunk("Kit", false)
	_wedged_north("east")
	var orange: Color = GUIDE.tech
	var gang: Dictionary = room_of["plant_e"]
	_passage("plant_e", {"step": 5.2, "light": Color("ffc890"), "energy": 2.0, "reach": 9.0, "dead": [2], "lines": [[0.0, orange, 0.14]], "tray": WEST})
	for z in [-428.0, -436.0, -443.0]:
		_floor_arrow(Vector3(35.5, UNDER, z), 0.0, orange)
	_floor_arrow(Vector3(36.6, UNDER, -447.0), -PI / 2, orange)
	for y in [2.6, 2.9]:
		_pipe(_face_point(gang, WEST, -424.0, y, -0.22), _face_point(gang, WEST, -448.0, y, -0.22), 0.08, Color("6a4a2a") if y < 2.7 else Color("4a5a50"), 8, "steel")
	_stencil("plant_e", EAST, -432.0, 2.1, "TECHNIK  ▲", 100, Color(0.78, 0.6, 0.2))
	_wall_sign("GENERATOR  ►", _face_point(gang, NORTH, 35.5, 2.6, -0.05), 22, Color("c9a227"))
	_stores(Vector3(34.6, UNDER, -440.0), 1)
	_litter(Vector3(35.5, UNDER, -433.0), 0.9, 6)
	_blot(Vector3(35.6, UNDER, -444.0), 1.0, 0.7, Color(0.03, 0.03, 0.025, 0.7))
	_sign_board("kitchen_f", NORTH, 35.5, 2.95, [["▲   TECHNIK", orange]], 2.2, 24)

## The lock beside the jammed middle one (lock "west" or "east"): its nozzles and grating,
## the middle one's lamp red, words and arrows in the central hall.
func _lay_side_lock(way: String) -> void:
	var rect := DECON_W if way == "west" else DECON_E
	var mid := rect.get_center()
	old_spots["decon_side"] = Vector3(mid.x, UNDER, mid.y)
	for z in [-492.0, -495.0, -498.0]:
		for x in [rect.position.x + 0.7, rect.end.x - 0.7]:
			_part("steel", Vector3(x, UNDER + 2.4, z), Vector3(0.2, 0.2, 0.2), Color("7d8284"))
			_pipe(Vector3(x, UNDER + 2.4, z), Vector3(x, UNDER + 3.6, z), 0.04, Color("7d8284"), 6, "steel")
	_part("tread", Vector3(mid.x, UNDER + 0.006, mid.y), Vector3(rect.size.x - 3.0, 0.012, 9.0), Color(0.3, 0.32, 0.34))
	_stencil("decon_side", WEST if way == "west" else EAST, -495.0, 2.6, "SCHLEUSE  " + ("W" if way == "west" else "O"), 120, Color(0.2, 0.5, 0.55))
	# In the central hall: the middle lock's lamp red, the way to the other one.
	_glow_box(Vector3(0, UNDER + 3.35, -488.75), Vector3(2.0, 0.08, 0.06), Color("ff3a2a"), 4.0)

## The laboratory corridor caved in (labs "west" or "east") and the way round, marked.
func _lay_lab_detour(way: String) -> void:
	_chunk("Kit", false)
	var teal: Color = GUIDE.research
	_cave_in_ns(LAB_BLOCK_Z, -4.0, 4.0, 5.0)
	if way == "west":
		var lab_b: Dictionary = room_of["lab_b"]
		_wall_sign("QUARANTÄNE  ▲", _face_point(lab_b, NORTH, -7.0, 2.75, -0.05), 20, Color("ff8a7a"))
	else:
		var cryo: Dictionary = room_of["cryo"]
		_wall_sign("KÜHLGANG  ►", _face_point(cryo, EAST, -539.5, 2.75, -0.05), 20, Color("9fd8ff"), -PI / 2)
		var gang: Dictionary = room_of["cold_gang"]
		for z in [-542.0, -552.0, -562.0]:
			_floor_arrow(Vector3(34.0, UNDER, z), 0.0, Color("9fd8ff"))
		_floor_arrow(Vector3(33.4, UNDER, -573.0), PI / 2, Color("9fd8ff"))
		for y in [2.5, 2.8]:
			_pipe(_face_point(gang, EAST, -538.0, y, -0.2), _face_point(gang, EAST, -574.0, y, -0.2), 0.07, Color("c8d6dc"), 8, "steel")
		_stencil("cold_gang", EAST, -548.0, 2.0, "K-02", 140, Color(0.3, 0.45, 0.6))
		_stencil("cold_gang", EAST, -566.0, 2.0, "EINDÄMMUNG  ◄", 80, Color(0.5, 0.12, 0.1))
		_blot(Vector3(34.2, UNDER, -556.0), 1.2, 0.8, Color(0.5, 0.6, 0.62, 0.22))
		_flood(Rect2(32.2, -568.8, 3.6, 8.0), UNDER, 0.05, SOUTH)
		_haze(Vector3(30.0, UNDER + 1.0, -539.0), Vector3(3.4, 2.0, 3.4), 0.05, Color(0.8, 0.9, 1.0))

## A switchboard that is dead this night (its switch is elsewhere): red over it.
func _dead_board(room_id: String, side: int, a: float) -> void:
	# (Dark and scorched, no words on it: Henry wants nothing written at the ways.)
	var room: Dictionary = room_of[room_id]
	_face_box(room, side, "plain", a - 3.3, a + 3.3, 0.45, 2.15, -0.53, -0.515, Color("0a0a0a"))
	_face_box(room, side, "plain", a - 1.2, a + 0.9, 1.4, 2.6, -0.06, -0.045, Color(0.05, 0.04, 0.035))

## (v0.89) What the squad is told to do where the lockdown is lifted, and where the gate
## of the facility is opened, this night (old_route).
func lock_goal() -> String:
	var room := str(old_route.get("desk", "security"))
	return "In %s die Sperre aufheben" % str(DESK_ROOMS.get(room, DESK_ROOMS.security))

func control_goal() -> String:
	if str(old_route.get("control", "deck")) == "deck":
		return "Im Leitstand das Tor zur Anlage öffnen"
	return "Der Leitstand ist tot: am Notpult in der Halle das Tor zur Anlage öffnen"

## An office chair on wheels; one that has fallen over lies in the way.
func _office_chair(pos: Vector3, yaw: float, fallen: bool = false) -> void:
	_lab_chair(pos, yaw, fallen)
	if fallen:
		_solid(pos + Vector3(0, 0.25, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.4), Vector3(0.56, 0.5, 0.95), true, yaw)
	else:
		_solid(pos + Vector3(0, 0.45, 0), Vector3(0.5, 0.9, 0.5), true, yaw)

# ---------------------------------------------------------------- the canteen

func _lay_canteen() -> void:
	_own_dice(71007)
	_begin_zone("cafe", "cold", ["admin"])
	area = "cafe"
	# (The glass of the canteen's lamps is its own: it goes dark when the facility locks down.)
	_room("cafeteria", deep, Rect2(-24, -435, 48, 30), 6.0, "canteen", {"glow": "glow_cafe"})
	_door("spine", "cafeteria", 0.0, 4.0)
	_room("kitchen_f", deep, Rect2(24, -423, 14, 18), 3.6, "canteen", {"glow": "glow_cafe"})
	_door("cafeteria", "kitchen_f", -409.0, 2.0, {"kind": "slide"})
	_pane("cafeteria", EAST, -416.5, 7.0, 1.0, 2.3, "hatch", "kitchen_f")
	_room("cafe_store", deep, Rect2(-38, -425, 14, 16), 3.6, "concrete")
	_door("cafeteria", "cafe_store", -417.0, 2.4)
	area = "atrium"
	_room("north_link", deep, Rect2(-4, -445, 8, 10), 5.0, "panel", {"lamps": "none", "look": {"stripe": GUIDE.core}})
	# (v0.94) On some nights the gate north stays wedged after the lockdown and the way on is
	# through the store or the kitchen (old_route "exit"; their passages: _lay_atrium).
	var exit_way := str(old_route.get("exit", "north"))
	if exit_way == "north":
		_door("cafeteria", "north_link", 0.0, 4.0, {"kind": "gate", "area": "atrium", "name": "gate_atrium", "height": 3.0})
	else:
		_door("cafeteria", "north_link", 0.0, 4.0, {"kind": "script", "name": "gate_atrium_wedged", "height": 3.0})
	area = "cafe"
	_chunk("Kit", false)
	var white: Color = GUIDE.core
	_passage("north_link", {"step": 4.8, "ribs": false, "tray": -1, "energy": 2.4, "reach": 10.0, "lines": [[-0.9, white], [0.9, white]]})
	_stencil("north_link", WEST, -440.0, 3.2, "B2", 200)
	_stencil("north_link", EAST, -440.0, 3.2, "ZENTRALRAUM", 84)
	var cafe: Dictionary = room_of["cafeteria"]
	# --- tables in rows, the way through the middle kept free; near the gate somebody
	# turned tables into cover
	for x in [-0.9, 0.9]:
		_stripe(Vector3(x, UNDER, -434.7), Vector3(x, UNDER, -405.3), 0.12, white)
	for z in [-410.0, -420.5, -430.0]:
		_floor_arrow(Vector3(0, UNDER, z), 0.0, white)
	for row in range(3):
		for column in range(5):
			if column == 2 or (row == 2 and (column == 1 or column == 3)):
				continue
			var table := Vector3(-18.0 + column * 9.0, UNDER, -412.0 - row * 7.0)
			_mess_table(table, 3.2)
			# What was left on it.
			for k in range(4):
				if random.randf() < 0.45:
					continue
				var tray := table + Vector3(-1.2 + k * 0.8 + random.randf_range(-0.12, 0.12), 0.77, random.randf_range(-0.2, 0.2))
				_part("plain", tray, Vector3(0.42, 0.016, 0.3), _vary(Color("8a7f6a"), 0.05), Vector3(0, random.randf_range(-20, 20), 0))
				_part("plain", tray + Vector3(0.05, 0.03, 0.02), Vector3(0.2, 0.04, 0.2), _vary(Color("d6d3c8"), 0.04), Vector3(0, random.randf_range(0, 90), 0))
	_barricade(Vector3(-8.4, UNDER, -428.4), 0.12, 6.0)
	_barricade(Vector3(8.6, UNDER, -428.8), -0.1, 6.0)
	_bench(Vector3(-13.0, UNDER, -431.5), 0.4, 2.4)
	_blot(Vector3(-5.0, UNDER, -430.0), 1.3, 0.9)
	_blot(Vector3(6.2, UNDER, -431.4), 1.0, 0.8)
	_smear(Vector3(6.0, UNDER, -431.0), Vector3(1.6, UNDER, -434.2), 0.3)
	_blot(Vector3(3.0, UNDER, -426.6), 1.6, 1.1, Color(0.02, 0.02, 0.02, 0.6))
	_litter(Vector3(-3.0, UNDER, -424.0), 1.6, 8)
	_litter(Vector3(12.0, UNDER, -421.5), 1.4, 7)
	for x in [-12.0, 12.0]:
		for z in [-414.0, -426.0]:
			_pillar(Vector3(x, UNDER, z + 0.5), 0.7, 6.0, Color(0.8, 0.8, 0.78))
	# --- the counter: a rail for the trays, glass over the food, lamps that keep it warm
	_face_box(cafe, EAST, "steel", -420.0, -413.0, 0.0, 0.92, -1.0, -0.25, Color("6c7275"))
	_face_box(cafe, EAST, "plain", -419.98, -413.02, 0.0, 0.1, -1.04, -0.3, Color("0d0f10"))
	for k in range(6):
		_face_box(cafe, EAST, "plain", -419.6 + k * 1.14, -418.7 + k * 1.14, 0.92, 0.932, -0.9, -0.42, Color("151515") if k % 2 == 0 else Color("3b2a1c"))
	for rail in [-1.16, -1.26, -1.36]:
		_pipe(_face_point(cafe, EAST, -420.0, 0.84, rail), _face_point(cafe, EAST, -413.0, 0.84, rail), 0.018, Color("9aa0a3"), 6, "steel")
	for bracket in [-419.8, -416.5, -413.2]:
		_face_box(cafe, EAST, "steel", bracket - 0.02, bracket + 0.02, 0.78, 0.82, -1.4, -1.0, Color("3f4548"))
		_face_box(cafe, EAST, "steel", bracket - 0.015, bracket + 0.015, 0.92, 1.56, -0.97, -0.94, Color("3f4548"))
	_chunk("Glass", false)
	batch.box(mats["pane"], _face_centre(cafe, EAST, -420.0, -413.0, 1.12, 1.52, -0.965, -0.945), _face_size(EAST, -420.0, -413.0, 1.12, 1.52, -0.965, -0.945), Color.WHITE)
	_chunk("Kit", false)
	_face_box(cafe, EAST, "steel", -420.0, -413.0, 1.56, 1.62, -1.0, -0.3, Color("3f4548"))
	_face_glow(cafe, EAST, -419.7, -413.3, 1.545, 1.56, -0.86, -0.5, Color("ffb066"), 3.4)
	_light(_face_point(cafe, EAST, -416.5, 1.3, -0.7), Color("ffb066"), 1.0, 5.0, false, 0.0, 0.4, LAMP_FADE)
	_solid(_face_centre(cafe, EAST, -420.0, -413.0, 0.0, 0.92, -1.4, -0.25), _face_size(EAST, -420.0, -413.0, 0.0, 0.92, -1.4, -0.25))
	_face_box(cafe, EAST, "plate", -420.2, -412.8, 2.62, 3.6, -0.06, -0.04, Color("101214"))
	for k in range(3):
		_screen(Transform3D(Basis(Vector3.UP, -PI / 2), _face_point(cafe, EAST, -418.8 + k * 2.3, 3.11, -0.066)), Vector3.ZERO, Vector2(2.1, 0.82), 0 if k != 1 else 2, 0.2 + k * 0.3)
	_wall_sign("AUSGABE", _face_point(cafe, EAST, -416.5, 4.0, -0.05), 40, Color("1c555b"), -PI / 2)
	_sign_board("cafeteria", NORTH, 0.0, 4.15, [["▲   ZENTRALRAUM  B2  ·  FORSCHUNG", white], ["◄   LAGER", GUIDE.cafe], ["KÜCHE  ·  AUSGABE   ►", GUIDE.cafe]], 5.6, 30)
	_display(_face_point(cafe, NORTH, -7.0, 2.0, 0.0), _model_yaw(NORTH), 3.2, "cafe")
	_stencil("cafeteria", SOUTH, -12.0, 3.6, "KANTINE", 200)
	_door_tag("cafeteria", EAST, -407.45, "K-01", "KÜCHE", Color("f0d68a"))
	_door_tag("cafeteria", WEST, -415.2, "K-02", "LAGER", Color("f0d68a"))
	_stencil("cafeteria", SOUTH, 12.5, 3.6, "B2 · 04", 200)
	# --- machines along the west wall, a bucket somebody left
	for z in [-426.4, -428.4, -430.4]:
		_house_prop("vending_machine", _face_point(cafe, WEST, z, 0.0, -0.62), PI / 2, {"far": 50.0})
	_face_box(cafe, WEST, "steel", -424.9, -423.9, 0.0, 1.95, -0.7, -0.04, Color("2c3236"))
	_face_glow(cafe, WEST, -424.8, -424.0, 0.3, 1.8, -0.71, -0.7, Color("9fe0ff"), 2.4)
	_solid(_face_centre(cafe, WEST, -424.9, -423.9, 0.0, 1.95, -0.7, 0.0), _face_size(WEST, -424.9, -423.9, 0.0, 1.95, -0.7, 0.0))
	_light(_face_point(cafe, WEST, -427.0, 1.4, -1.6), Color("bfe8ff"), 0.9, 6.0, false, 0.1, 0.4, LAMP_FADE)
	_model("metal_trash_can", Vector3(-22.0, UNDER, -407.0), PI / 2, {"height": 0.9, "far": 40.0})
	_house_prop("mop_trolley", Vector3(-15.6, UNDER, -407.6), 0.7, {"far": 40.0})
	_blot(Vector3(-14.6, UNDER, -408.4), 1.1, 0.8, Color(0.5, 0.6, 0.62, 0.22))
	for lean in [-1.0, 1.0]:
		_part("plain", Vector3(-13.4, UNDER + 0.3, -409.6 + lean * 0.11), Vector3(0.3, 0.62, 0.02), Color("d2b21e"), Vector3(lean * 20.0, 0, 0))
	_plant(Vector3(21.5, UNDER, -433.0), 1.4)
	_plant(Vector3(-21.5, UNDER, -433.0), 1.4)
	_plant(Vector3(21.8, UNDER, -406.6), 1.3)
	# --- the kitchen: a stove under a hood, cold stores, the hatch to the counter
	var kitchen: Dictionary = room_of["kitchen_f"]
	if exit_way == "east":
		# (The door to the plant passage is at the east end of where the counter ran.)
		_counter("kitchen_f", NORTH, 25.0, 34.2, Color(0.34, 0.36, 0.38), Color(0.66, 0.68, 0.69))
	else:
		_counter("kitchen_f", NORTH, 25.0, 37.0, Color(0.34, 0.36, 0.38), Color(0.66, 0.68, 0.69))
	_counter("kitchen_f", EAST, -420.0, -408.0, Color(0.34, 0.36, 0.38), Color(0.66, 0.68, 0.69))
	_table(Vector3(29.6, UNDER, -412.4), Vector3(3.0, 0.9, 1.2), Color("787d80"))
	var stove := Vector3(31.0, UNDER, -418.0)
	_part("steel", stove + Vector3(0, 0.45, 0), Vector3(3.2, 0.9, 1.2), Color("5a6064"))
	for k in range(4):
		batch.cylinder(mats["plain"], stove + Vector3(-1.2 + k * 0.8, 0.9, 0.0), 0.2, 0.2, 0.02, Color("101010"), 12)
	_part("plain", stove + Vector3(0, 0.6, 0.606), Vector3(2.9, 0.08, 0.012), Color("151515"))
	_part("steel", stove + Vector3(0, 2.4, 0), Vector3(3.4, 0.5, 1.4), Color("7d8488"))
	_pipe(stove + Vector3(0, 2.65, 0), stove + Vector3(0, 3.6, 0), 0.22, Color("6d7276"), 10, "steel")
	_solid(stove + Vector3(0, 0.45, 0), Vector3(3.2, 0.9, 1.2))
	for k in range(2):
		_face_box(kitchen, SOUTH, "steel", 29.0 + k * 2.6, 31.4 + k * 2.6, 0.0, 2.05, -0.8, -0.04, Color("c4c8c4"))
		_face_box(kitchen, SOUTH, "plain", 30.16 + k * 2.6, 30.24 + k * 2.6, 0.1, 1.95, -0.812, -0.8, Color("2a2d30"))
		_face_box(kitchen, SOUTH, "steel", 30.0 + k * 2.6, 30.06 + k * 2.6, 0.9, 1.3, -0.85, -0.8, Color("3a3d40"))
	_solid(_face_centre(kitchen, SOUTH, 29.0, 34.0, 0.0, 2.05, -0.8, 0.0), _face_size(SOUTH, 29.0, 34.0, 0.0, 2.05, -0.8, 0.0))
	_house_prop("gas_cylinder", Vector3(25.2, UNDER, -406.2), 0.5, {"far": 35.0})
	_blot(Vector3(27.6, UNDER, -409.6), 1.0, 0.7)
	_smear(Vector3(27.0, UNDER, -409.4), Vector3(24.6, UNDER, -409.0), 0.3)
	# --- the store
	_stores(Vector3(-33.0, UNDER, -414.0), 5)
	# (v0.94: where freight lift K-3 stands this night, its door is there.)
	if not uses_lift("cafe_w") and not uses_walk("store_w"):
		_against("cafe_store", WEST, -417.0, "steel_frame_shelves_01", {"height": 2.3})
	_shelf(Vector3(-31.0, UNDER, -409.55), PI, 9.0, 0.5, 2.2, 4, Color("4a5258"), 0.8)
	if exit_way == "west":
		# (The back door of the store to the supply passage: the shelf beside it, the crates
		# that stood before it pushed aside.)
		_shelf(Vector3(-28.0, UNDER, -424.45), 0.0, 6.0, 0.5, 2.2, 4, Color("4a5258"), 0.75)
		_stores(Vector3(-36.6, UNDER, -413.4), 2)
	else:
		_stores(Vector3(-34.0, UNDER, -421.0), 5)
		_shelf(Vector3(-31.0, UNDER, -424.45), 0.0, 9.0, 0.5, 2.2, 4, Color("4a5258"), 0.75)
	_model("hand_truck", Vector3(-26.4, UNDER, -421.6), 1.1, {"far": 40.0})
	# --- what the lockdown switches on: red lamps that beat, turning nothing else
	alarm_node = Node3D.new()
	alarm_node.name = "Alarm"
	alarm_node.visible = false
	add_child(alarm_node)
	var red := _glow_material(Color("ff2a1a"), 6.0)
	for spot in [Vector3(-23.6, 4.3, -413.0), Vector3(-23.6, 4.3, -428.0), Vector3(23.6, 4.3, -411.0), Vector3(23.6, 4.3, -428.0), Vector3(-9.0, 4.6, -434.6), Vector3(9.0, 4.6, -434.6), Vector3(-9.0, 4.6, -405.4), Vector3(9.0, 4.6, -405.4), Vector3(-11.48, 4.6, -413.5), Vector3(11.48, 4.6, -413.5), Vector3(-11.48, 4.6, -425.5), Vector3(11.48, 4.6, -425.5)]:
		var bulb := MeshInstance3D.new()
		var shape := BoxMesh.new()
		shape.size = Vector3(0.36, 0.2, 0.36)
		bulb.mesh = shape
		bulb.material_override = red
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulb.position = Vector3(spot.x, UNDER + spot.y, spot.z)
		alarm_node.add_child(bulb)
	for spot in [Vector3(-14.0, 4.6, -413.0), Vector3(14.0, 4.6, -413.0), Vector3(0.0, 5.0, -420.0), Vector3(-14.0, 4.6, -428.0), Vector3(14.0, 4.6, -428.0), Vector3(0.0, 4.2, -432.5), Vector3(31.0, 2.9, -414.0)]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("ff3222")
		lamp.light_energy = 3.2
		lamp.omni_range = 16.0
		lamp.omni_attenuation = 1.0
		lamp.shadow_enabled = false
		lamp.light_volumetric_fog_energy = 1.6
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = LAMP_FADE + 10.0
		lamp.distance_fade_length = 14.0
		lamp.position = Vector3(spot.x, UNDER + spot.y, spot.z)
		alarm_node.add_child(lamp)
		alarm_lamps.append(lamp)
	_shared_dice()
	_end_zone()

## A prop of the house (the user's models in assets/hive/user), if it is there: standing
## at `pos`, its front looking along `yaw` as a model's does.
func _house_prop(id: String, pos: Vector3, yaw: float = 0.0, options: Dictionary = {}) -> Node3D:
	var path := "res://assets/hive/user/%s.glb" % id
	if not ResourceLoader.exists(path):
		return null
	return _model("hive/user/%s.glb" % id, pos, yaw + float(PROP_TURN.get(id, 0.0)), options)

## Switches the lockdown's light in the canteen on or off: its lamps go nearly dark, red
## ones beat, the air turns red.
func set_alarm(on: bool) -> void:
	if alarm_on == on or alarm_node == null or (alarm_hold and not on):
		return
	alarm_on = on
	alarm_node.visible = on
	if sound != null:
		sound.call("alarm", on)
	set_zone_mood("cafe", "alarm" if on else "cold")
	if mats.has("glow_cafe"):
		var dim := 0.15 if on else 1.0
		(mats["glow_cafe"] as StandardMaterial3D).albedo_color = Color(2.42 * dim, 2.42 * dim, 2.42 * dim)
	for id in ["cafeteria", "kitchen_f"]:
		var span: Array = room_of[id].get("lights", [0, 0])
		for index in range(int(span[0]), int(span[1])):
			var entry: Dictionary = flickers[index]
			if not entry.has("full"):
				entry["full"] = float(entry.energy)
			entry.energy = float(entry.full) * (0.24 if on else 1.0)
			(entry.light as Light3D).light_energy = float(entry.energy)

## --hive-figures (pictures only): bodies of infected, standing still, in the two places
## whose light is hard to fight in - the canteen under the lockdown and the flooded
## stretch of the laboratory corridor - to judge whether one can see what one shoots at.
func _figures() -> void:
	var scene := load("res://assets/models/mauler_female.glb") as PackedScene
	if scene == null:
		return
	for at in [Vector3(-3.0, 0, -418.0), Vector3(3.5, 0, -420.5), Vector3(7.0, 0, -416.0), Vector3(-7.0, 0, -422.0), Vector3(-12.0, 0, -414.0), Vector3(12.0, 0, -426.0), Vector3(0.3, 0, -545.0), Vector3(-1.5, 0, -558.0), Vector3(1.6, 0, -562.5), Vector3(-0.5, 0, -521.0), Vector3(1.0, 0, -530.0)]:
		var body := scene.instantiate() as Node3D
		add_child(body)
		body.position = Vector3(at.x, UNDER, at.z)
		body.rotation.y = at.x * 0.7

## The voices of the place (see HiveSound). They belong to no zone: what is heard does not
## stop at a door. Sparks and drips where the laboratory corridor stands under water, a
## hum in the server room and in the plant rooms, the horn of the lockdown in the canteen
## (see set_alarm), gusts in the trees of the park.
func _sounds() -> void:
	sound = SOUND_SCRIPT.new()
	add_child(sound)
	for at in [Vector3(4.7, UNDER + 2.68, -558.8), Vector3(-1.7, UNDER + 3.48, -549.0)]:
		sound.call("now_and_then", "spark", at, -10.0, 2.2, 5.5, 24.0, 0.18)
	for at in [Vector3(0.9, UNDER + 0.3, -553.2), Vector3(-2.1, UNDER + 0.3, -562.2), Vector3(1.6, UNDER + 0.3, -566.6), Vector3(10.0, UNDER + 0.3, -563.4), Vector3(18.0, UNDER + 0.3, -568.0), Vector3(3.4, UNDER + 0.3, -573.2), Vector3(3.74, UNDER + 0.4, -545.2)]:
		sound.call("now_and_then", "drip", at, -13.0, 0.5, 2.6, 16.0, 0.3)
	sound.call("loop", "hum", Vector3(37.0, UNDER + 1.6, -381.0), -14.0, 24.0)
	sound.call("loop", "plant", Vector3(50.0, UNDER + 1.4, -446.7), -10.0, 28.0)
	sound.call("loop", "plant", Vector3(50.0, UNDER + 1.4, -481.0), -14.0, 24.0, 0.84)
	sound.call("horn", Vector3(0, UNDER + 4.4, -420.0), -15.0, 46.0)
	for at in [Vector3(-44, 7, 58), Vector3(40, 7, 30), Vector3(6, 9, 92), Vector3(-30, 8, 8)]:
		sound.call("now_and_then", "gust", at, -7.0, 9.0, 24.0, 60.0, 0.1)
	_hall_voices()

func lock(id: String, instant: bool = false) -> void:
	var was_open := locked.has(id) and not bool(locked[id])
	super.lock(id, instant)
	# The canteen is shut behind the squad once: that is the lockdown.
	if id == "cafe" and was_open:
		set_alarm(true)

func unlock(id: String, instant: bool = false) -> void:
	super.unlock(id, instant)
	if id == "cafe":
		set_alarm(false)

func lock_all() -> void:
	super.lock_all()
	set_alarm(false)

# ---------------------------------------------------------------- the central hall and the plant rooms

func _lay_atrium() -> void:
	_own_dice(71008)
	_begin_zone("atrium", "core", ["cafe"])
	area = "atrium"
	_room("atrium", deep, Rect2(-24, -489, 48, 44), 12.0, "bighall")
	_door("north_link", "atrium", 0.0, 4.0, {"height": 3.2})
	_room("atrium_deck", deck, Rect2(-24, -489, 48, 44), 5.0, "bighall", {
		"walls": false, "floor": false, "ceiling": false, "lamps": "none",
		"walk": [Rect2(-23.3, -448.4, 46.6, 2.75), Rect2(-23.3, -488.3, 46.6, 2.75), Rect2(-23.3, -488.3, 2.75, 42.6), Rect2(20.55, -488.3, 2.75, 42.6)]
	})
	_room("med", deep, Rect2(-48, -479, 24, 20), 3.6, "canteen", {"look": {"trim": Color("2f6f8a")}})
	_door("atrium", "med", -469.0, 2.0, {"kind": "slide"})
	# (v0.94) The forks of the old route by the sick bay (old_route "exit" and "power").
	var exit_way := str(old_route.get("exit", "north"))
	var power_at := str(old_route.get("power", "generator"))
	if exit_way == "west":
		_room("supply_w", deep, SUPPLY_W, 3.4, "concrete", {"look": {"light": Color("e8f2ff"), "energy": 1.9}})
		_door("cafe_store", "supply_w", -33.5, 2.2, {"kind": "gate", "area": "atrium", "name": "gate_atrium", "height": 2.7})
		_door("supply_w", "med", -33.5, 2.2, {"kind": "slide"})
	if power_at == "west":
		_room("plant_w", deep, PLANT_W, 3.6, "tech", {"look": {"light": Color("ffb36b"), "energy": 2.6}})
		_door("med", "plant_w", -41.5, 1.8, {"kind": "slide"})
	_chunk("Kit", false)
	# The gallery around the hall, on posts, and two flights up to it.
	_deck_floor(Rect2(-23.8, -449.0, 47.6, 3.8), DECK, UNDER, [[NORTH, -23.8, 13.0], [NORTH, 15.0, 23.8]])
	_deck_floor(Rect2(-23.8, -488.8, 47.6, 3.8), DECK, UNDER, [[SOUTH, -20.0, 20.0]])
	_deck_floor(Rect2(-23.8, -485.0, 3.8, 36.0), DECK, UNDER, [[EAST, -485.0, -449.0]])
	_deck_floor(Rect2(20.0, -485.0, 3.8, 36.0), DECK, UNDER, [[WEST, -485.0, -449.0]])
	for x in [-20.2, -10.0, 10.0, 20.2]:
		for z in [-449.2, -484.8]:
			_part("plate", Vector3(x, UNDER + 1.95, z), Vector3(0.26, 3.9, 0.26), Color("1d2124"))
			_solid(Vector3(x, UNDER + 1.95, z), Vector3(0.26, 3.9, 0.26))
	for z in [-461.0, -473.0]:
		for x in [-20.2, 20.2]:
			_part("plate", Vector3(x, UNDER + 1.95, z), Vector3(0.26, 3.9, 0.26), Color("1d2124"))
			_solid(Vector3(x, UNDER + 1.95, z), Vector3(0.26, 3.9, 0.26))
	_deck_stairs(Vector3(14, UNDER, -456.3), Vector3(14, DECK, -449.0), deep, deck, Vector3(14, UNDER, -457.0), Vector3(14, DECK, -447.5))
	# The core of the hall: a shaft of glass and light through every storey.
	_vessel(Vector3(0, UNDER, -467.0), 3.2, 12.0, Color(0.5, 0.86, 1.0))
	for turn_index in range(8):
		var turn := TAU * turn_index / 8.0
		_stripe(Vector3(cos(turn) * 4.4, UNDER, -467.0 + sin(turn) * 4.4), Vector3(cos(turn) * 4.4 + 0.01, UNDER, -467.0 + sin(turn) * 4.4 + 0.01), 0.5, Color("c9a227"))
	var hall: Dictionary = room_of["atrium"]
	_wall_sign("ZENTRALRAUM  B2", _face_point(hall, NORTH, 0.0, 10.8, -0.05), 64, Color("cfe6ff"))
	_display(_face_point(hall, NORTH, 0.0, 7.6, 0.0), _model_yaw(NORTH), 8.0, "core")
	_display(Vector3(5.4, UNDER, -451.4), 0.0, 2.6, "core", "stele")
	_wall_sign("FORSCHUNG  ▲", _face_point(hall, NORTH, 0.0, 3.4, -0.05), 26, Color("c9a227"))
	_wall_sign("◄  KRANKENSTATION", _face_point(hall, WEST, -469.0, 3.0, -0.05), 22, Color("1c555b"), PI / 2)
	_wall_sign("TECHNIK  ►", _face_point(hall, EAST, -469.0, 3.0, -0.05), 22, Color("1c555b"), -PI / 2)
	_supply(Vector3(-12.0, UNDER, -445.7), Vector3(0, 0, -1), "ZENTRALRAUM  B2", "bench")
	for spot in [Vector3(-14, UNDER, -476), Vector3(14, UNDER, -478), Vector3(-14.0, UNDER, -462.0), Vector3(10, UNDER, -482)]:
		_stores(spot, 3)
	for spot in [Vector3(-8.5, UNDER, -453.0), Vector3(8.5, UNDER, -453.0)]:
		_model("modern_arm_chair_01", spot, 0.4, {"far": 40.0})
	# --- the sick bay: beds behind curtains, and first aid for whoever needs it
	for i in range(4):
		_bed(Vector3(-44.5, UNDER, -476.0 + i * 4.4), 0.0, Color("9fb4b8"))
		_part("cloth", Vector3(-43.6, UNDER + 1.2, -473.9 + i * 4.4), Vector3(3.2, 2.0, 0.03), Color("8fa9a6"))
	_station("health", "KRANKENSTATION", "100", Vector3(-25.0, UNDER, -463.0), PI, Color("f5b68e"))
	_model("wheelchair_01", Vector3(-31.0, UNDER, -474.0), 0.9, {"far": 40.0})
	_lockers("med", NORTH, -40.0, -34.0, Color("9aa6a8"))
	_table(Vector3(-32.0, UNDER, -462.0), Vector3(2.4, 0.9, 0.9), Color("8a9092"))
	_model("medical_box", Vector3(-32.0, UNDER + 0.9, -462.0), 0.3, {"scale": 1.2, "solid": false, "far": 25.0})
	_dress_atrium()
	_dress_med()
	old_spots["med"] = Vector3(-37.0, UNDER, -466.0)
	if exit_way == "west":
		_lay_supply_west()
	if power_at == "west":
		old_spots["plant_w"] = Vector3(-43.0, UNDER, -453.0)
		old_spots["power"] = _lay_plant_west()
	_shared_dice()
	_end_zone()
	# --- the plant rooms east of the hall
	_own_dice(71009)
	_begin_zone("tech", "plant", ["atrium"])
	_room("maint", deep, Rect2(24, -472, 36, 6), 4.2, "tech", {"lamps": "none"})
	_door("atrium", "maint", -469.0, 3.0, {"kind": "slide"})
	_room("generator", deep, Rect2(40, -466, 20, 21), 6.0, "tech")
	_door("maint", "generator", 50.0, 3.0)
	_room("pump", deep, Rect2(40, -491, 20, 19), 6.0, "tech", {"look": {"light": Color("9fd0c0"), "energy": 3.2}})
	_door("maint", "pump", 50.0, 3.0)
	if exit_way == "east":
		# (v0.94) The plant passage from the canteen's kitchen (old_route "exit").
		_room("plant_e", deep, PLANT_E, 3.4, "tech", {"look": {"light": Color("ffc890"), "energy": 2.3}})
		_door("kitchen_f", "plant_e", 35.5, 2.0, {"kind": "gate", "area": "atrium", "name": "gate_atrium", "height": 2.7})
		# (At its end a short way east straight into the generator room: the shortcut.)
		_room("plant_e_link", deep, PLANT_E_LINK, 3.2, "tech", {"look": {"light": Color("ffc890"), "energy": 2.0}})
		_door("plant_e", "plant_e_link", -447.0, 2.0, {"height": 2.7})
		_door("plant_e_link", "generator", -447.0, 1.8, {"kind": "slide"})
	_chunk("Kit", false)
	# The generators: two sets on plinths, the switchboard on the south wall.
	for x in [45.0, 55.0]:
		var set_at := Vector3(x, UNDER, -457.0)
		_part("formwork", set_at + Vector3(0, 0.15, 0), Vector3(3.4, 0.3, 7.0), Color(0.5, 0.5, 0.48))
		_part("steel", set_at + Vector3(0, 1.3, 0.6), Vector3(2.6, 2.0, 4.6), Color("36505a"))
		batch.cylinder(mats["steel"], set_at + Vector3(0, 1.3, -2.9), 0.9, 0.9, 1.6, Color("2c3236"), 16, Basis(Vector3.RIGHT, PI / 2))
		_pipe(set_at + Vector3(0.8, 2.3, 1.6), set_at + Vector3(0.8, 5.9, 1.6), 0.18, Color("5a5d5e"), 10, "steel")
		_hazard(set_at + Vector3(-1.7, 0.31, -3.5), set_at + Vector3(1.7, 0.31, -3.5), Vector3(0.425, 0.01, 0.2), 8)
		_solid(set_at + Vector3(0, 1.2, 0), Vector3(3.4, 2.4, 7.0))
		_light(set_at + Vector3(0, 3.6, 0), Color("ffb36b"), 1.2, 8.0, false, 0.2, 0.6, LAMP_FADE)
	var generator: Dictionary = room_of["generator"]
	var previous_batch := batch
	batch = MeshBatch.new()
	_face_box(generator, SOUTH, "steel", 46.5, 53.5, 0.0, 2.3, -0.5, 0.0, Color("2c3236"))
	for k in range(6):
		_face_box(generator, SOUTH, "plain", 46.9 + k * 1.1, 47.7 + k * 1.1, 0.5, 1.9, -0.51, -0.5, Color("1b1f22"))
		_led(_face_point(generator, SOUTH, 47.3 + k * 1.1, 2.05, -0.51), Vector3(0.08, 0.08, 0.01), Color("ff3a2a") if k < 4 else Color("ffb347"), 3.0, 0.4)
	_solid(_face_centre(generator, SOUTH, 46.5, 53.5, 0.0, 2.3, -0.5, 0.0), _face_size(SOUTH, 46.5, 53.5, 0.0, 2.3, -0.5, 0.0))
	var device := Node3D.new()
	device.name = "GeneratorControl"
	add_child(device)
	batch.commit(device, "Control", true)
	# (v0.94: not where the desk of the distribution room west has been built before it.)
	if not interaction_devices.has("generator"):
		interaction_devices["generator"] = device
	batch = previous_batch
	_wall_sign("NOTSTROM  ·  SCHLEUSE", _face_point(generator, SOUTH, 50.0, 2.75, -0.05), 24, Color("c9a227"), PI)
	# (v0.94: on a night with the plant passage its door is where these stood.)
	_stores(Vector3(57.0, UNDER, -461.5) if str(old_route.get("exit", "north")) == "east" else Vector3(43.0, UNDER, -448.5), 3)
	# The pumps: tanks, pipes, water on the floor.
	for x in [44.5, 55.5]:
		for z in [-476.5, -486.0]:
			var tank_at := Vector3(x, UNDER, z)
			batch.cylinder(mats["steel"], tank_at, 1.5, 1.5, 3.6, Color("3d5a56"), 18)
			batch.cylinder(mats["steel"], tank_at + Vector3(0, 3.6, 0), 1.5, 0.5, 0.6, Color("35504c"), 18)
			_pipe(tank_at + Vector3(0, 4.2, 0), tank_at + Vector3(0, 5.9, 0), 0.16, Color("6d6f6c"), 10, "steel")
			_round_solid(tank_at, 1.5, 3.8)
	for z in [-476.5, -486.0]:
		_pipe(Vector3(44.5, UNDER + 1.2, z), Vector3(55.5, UNDER + 1.2, z), 0.14, Color("8a5a2c"), 10, "steel")
	_pipe(Vector3(50.0, UNDER + 1.2, -486.0), Vector3(50.0, UNDER + 1.2, -476.5), 0.14, Color("8a5a2c"), 10, "steel")
	_solid(Vector3(50.0, UNDER + 0.7, -481.25), Vector3(0.4, 1.4, 9.5))
	_passage("maint", {"step": 5.93, "light": Color("ffb36b"), "energy": 2.1, "reach": 9.5, "dead": [1], "fail": [4], "lines": [[0.0, GUIDE.tech, 0.16]], "tray": NORTH})
	_sign_board("maint", NORTH, 44.5, 2.2, [["▲   PUMPEN  ·  WASSER", GUIDE.tech], ["▼   GENERATOR  ·  NOTSTROM", GUIDE.tech]], 4.2, 26)
	_stencil("maint", SOUTH, 32.9, 2.4, "TECHNIK", 150, Color(0.78, 0.6, 0.2))
	_display(_face_point(room_of["maint"], SOUTH, 27.2, 1.75, 0.0), _model_yaw(SOUTH), 2.0, "tech")
	# The end of the passage: the house's own steel door, shut for good.
	# (v0.94: on a night it leads into a chain of areas, it is a gate: HiveLayout.DOORS.)
	if not uses_walk("maint_e"):
		if _house_prop("steel_door", _face_point(room_of["maint"], EAST, -469.0, 0.0, -0.56), _model_yaw(EAST), {"far": 60.0}) == null:
			_sealed_door("maint", EAST, -469.0)
		_face_glow(room_of["maint"], EAST, -469.3, -468.7, 2.5, 2.56, -0.2, -0.17, Color("ff3a2a"), 3.0)
	_stores(Vector3(33.0, UNDER, -470.8), 2)
	_blot(Vector3(38.0, UNDER, -468.6), 1.4, 0.9, Color(0.03, 0.03, 0.025, 0.7))
	_dress_tech()
	if exit_way == "east":
		_lay_plant_east()
	if power_at == "pump":
		# (v0.94) The switch of the lock's power is in the pump room this night: a desk by its
		# south wall; the board in the generator room is dead.
		old_spots["power"] = _pult(Vector3(52.8, UNDER, -489.6), Vector3(0, 0, 1), "generator", "NOTSTROM  ·  SCHLEUSE", Color("ffb347"))
	if power_at != "generator":
		_dead_board("generator", SOUTH, 50.0)
	_shared_dice()
	_end_zone()

# ---------------------------------------------------------------- the research wing

func _lay_research() -> void:
	_own_dice(71010)
	_begin_zone("research", "sick", ["atrium"])
	area = "decon"
	_room("decon", deep, Rect2(-4, -501, 8, 12), 4.2, "lab", {"look": {"light": Color("bfe8ff"), "strip_color": Color("7fe0ff")}})
	# (In a night with a random part the squad comes into the lock from its twin at the end
	# of that part, and the gate to the central hall stays shut: it belongs to the hall.)
	# (v0.94) On some nights the middle lock is jammed and one beside it leads into a
	# laboratory (old_route "lock", see below).
	var lock_way := str(old_route.get("lock", "middle"))
	if lock_way == "middle":
		_door("atrium", "decon", 0.0, 3.0, {"kind": "gate", "area": "decon", "name": "gate_decon"})
	else:
		_door("atrium", "decon", 0.0, 3.0, {"kind": "script", "name": "gate_decon_wedged"})
	area = "research"
	_room("lab_corridor", deep, Rect2(-4, -569, 8, 68), 5.0, "lab", {"lamps": "none", "look": {"tide": 1.6, "tide_sides": [EAST, WEST], "tide_span": [-569.0, -539.5]}})
	_door("decon", "lab_corridor", 0.0, 3.0, {"kind": "gate", "area": "research", "name": "gate_research"})
	_room("lab_a", deep, Rect2(-28, -519, 24, 18), 3.8, "lab")
	_room("lab_b", deep, Rect2(-28, -537, 24, 18), 3.8, "lab")
	_room("quarantine", deep, Rect2(-28, -565, 24, 28), 4.6, "lab", {"look": {"stripe": Color("b8452f"), "light": Color("ffd9c8")}})
	_room("lab_c", deep, Rect2(4, -519, 24, 18), 3.8, "lab")
	if lock_way != "middle":
		# The lock beside the jammed one: from the central hall into laboratory A or C.
		var side_rect := DECON_W if lock_way == "west" else DECON_E
		var side_lab := "lab_a" if lock_way == "west" else "lab_c"
		var side_x := side_rect.get_center().x
		area = "decon"
		_room("decon_side", deep, side_rect, 4.2, "lab", {"look": {"light": Color("bfe8ff"), "strip_color": Color("7fe0ff"), "stripe": Color("c9a227")}})
		_door("atrium", "decon_side", side_x, 2.6, {"kind": "gate", "area": "decon", "name": "gate_decon"})
		area = "research"
		_door("decon_side", side_lab, side_x, 2.4, {"kind": "gate", "area": "research", "name": "gate_research_side"})
	_room("cryo", deep, Rect2(4, -541, 24, 22), 3.8, "lab", {"look": {"light": Color("a8d8ff"), "energy": 1.2, "stripe": Color("2f6fb0")}})
	# North of the cold store the wing stands under water: one laboratory is still full
	# behind its glass, the glass of the next has burst into the corridor.
	_room("sunken", deep, Rect2(4, -555, 28, 14), 4.6, "lab", {"nav": false, "lamps": "none", "look": {"panel": Color(0.56, 0.64, 0.62), "strip": false}})
	_room("flooded", deep, Rect2(4, -569, 28, 14), 4.6, "lab", {"look": {"light": Color("9fd8cc"), "energy": 2.4, "flicker": 0.4, "dead": 0.3, "tide": 1.6, "panel": Color(0.66, 0.72, 0.68), "strip": false, "stripe": GUIDE.flood}})
	for entry in [["lab_a", -510.0], ["lab_b", -528.0], ["quarantine", -551.0], ["lab_c", -510.0], ["cryo", -530.0]]:
		_door("lab_corridor", str(entry[0]), float(entry[1]), 2.0, {"kind": "slide"})
	_door("lab_corridor", "flooded", -562.0, 9.0, {"kind": "join"})
	# (v0.94) On some nights the corridor has caved in half-way (old_route "labs"): the way
	# round goes through laboratory B into quarantine, or through the cold store and a
	# cooling passage into the flooded laboratory.
	var labs_way := str(old_route.get("labs", "corridor"))
	if labs_way == "west":
		_door("lab_b", "quarantine", -7.0, 1.8, {"kind": "slide"})
	elif labs_way == "east":
		_room("cold_stub", deep, COLD_STUB, 3.4, "lab", {"look": {"light": Color("a8d8ff"), "energy": 1.4, "stripe": Color("2f6fb0")}})
		_door("cryo", "cold_stub", -539.5, 1.8, {"kind": "slide"})
		_room("cold_gang", deep, COLD_GANG, 3.4, "lab", {"look": {"light": Color("a8d8ff"), "energy": 1.5, "flicker": 0.2, "stripe": Color("2f6fb0")}})
		_door("cold_stub", "cold_gang", -539.0, 1.8, {"height": 2.6})
	for at in [-551.5, -544.5]:
		_pane("lab_corridor", EAST, at, 6.0, 0.6, 3.4, "glass", "sunken")
	for entry in [["lab_a", WEST, -504.5, 5.0], ["lab_a", WEST, -515.0, 6.0], ["lab_b", WEST, -522.5, 5.0], ["lab_b", WEST, -533.0, 6.0], ["quarantine", WEST, -543.0, 8.0], ["quarantine", WEST, -559.0, 8.0], ["lab_c", EAST, -504.5, 5.0], ["lab_c", EAST, -515.0, 6.0], ["cryo", EAST, -524.0, 6.0], ["cryo", EAST, -536.0, 6.0]]:
		_pane("lab_corridor", int(entry[1]), float(entry[2]), float(entry[3]), 0.9, 2.6, "glass", str(entry[0]))
	# The corridor runs into the crossing without a wall between them.
	_room("cross", deep, Rect2(-30, -577, 60, 8), 5.0, "panel", {"lamps": "none", "look": {"stripe": GUIDE.hall, "panel": Color(0.62, 0.62, 0.6), "tide": 1.6, "tide_span": [-10.0, 10.0]}})
	_door("lab_corridor", "cross", 0.0, 8.0, {"kind": "join"})
	if labs_way == "east":
		# (The end of the cooling passage: a short lock into the crossing's east end.)
		_room("cold_link", deep, COLD_LINK, 3.0, "lab", {"look": {"light": Color("a8d8ff"), "energy": 1.4}})
		_door("cold_gang", "cold_link", -573.0, 1.8, {"height": 2.6})
		_door("cold_link", "cross", -573.0, 1.8, {"kind": "slide"})
	_chunk("Kit", false)
	# The sluice: nozzles and a grating.
	for z in [-492.0, -495.0, -498.0]:
		for x in [-3.3, 3.3]:
			_part("steel", Vector3(x, UNDER + 2.4, z), Vector3(0.2, 0.2, 0.2), Color("7d8284"))
			_pipe(Vector3(x, UNDER + 2.4, z), Vector3(x, UNDER + 3.6, z), 0.04, Color("7d8284"), 6, "steel")
	_part("tread", Vector3(0, UNDER + 0.006, -495.0), Vector3(5.0, 0.012, 9.0), Color(0.3, 0.32, 0.34))
	if lock_way != "middle":
		_lay_side_lock(lock_way)
	var corridor: Dictionary = room_of["lab_corridor"]
	_wall_sign("FORSCHUNGSTRAKT  ·  SCHUTZSTUFE  3", _face_point(corridor, WEST, -503.0, 3.3, -0.05), 20, Color("b8452f"), PI / 2)
	# (Its bays are counted from the north: the first five stand in the water.)
	_passage("lab_corridor", {"step": 5.63, "light": Color("d6f5e6"), "energy": 2.3, "reach": 10.0, "dead": [3], "fail": [0, 2, 4, 8], "lines": [[-0.9, GUIDE.research], [0.9, GUIDE.research]], "tray": -1})
	for z in [-506.0, -524.0]:
		_floor_arrow(Vector3(0, UNDER, z), 0.0, GUIDE.research)
	if labs_way != "corridor":
		_lay_lab_detour(labs_way)
	_display(Vector3(0, UNDER + 3.55, -512.47), 0.0, 3.0, "research", "hang", 0.3)
	# (The tag of laboratory A is on the other side of its door: an equipment station
	# stands in the pier on this side, see HiveStations.)
	for tag in [[WEST, -510.0, "L-01", "LABOR  A", -1.55], [EAST, -510.0, "L-03", "LABOR  C"], [WEST, -528.0, "L-02", "LABOR  B"], [EAST, -530.0, "L-04", "KRYOLAGER"], [WEST, -551.0, "Q-01", "QUARANTÄNE"]]:
		_door_tag("lab_corridor", int(tag[0]), float(tag[1]) + (float(tag[4]) if tag.size() > 4 else 1.55), str(tag[2]), str(tag[3]), Color("9fe8e0") if str(tag[2]) != "Q-01" else Color("ff8a7a"))
	for entry in [[-510.0, "LABOR  A", "LABOR  C"], [-528.0, "LABOR  B", "KRYOLAGER"], [-553.0, "QUARANTÄNE", ""]]:
		_wall_sign(str(entry[1]), _face_point(corridor, WEST, float(entry[0]) + 2.0, 3.1, -0.058), 18, Color("1c555b"), PI / 2)
		if str(entry[2]) != "":
			_wall_sign(str(entry[2]), _face_point(corridor, EAST, float(entry[0]) + 2.0, 3.1, -0.058), 18, Color("1c555b"), -PI / 2)
	# --- the laboratories: benches in rows, the tables and microscopes of the house
	for lab in [["lab_a", -17.0, -510.0], ["lab_b", -17.0, -528.0], ["lab_c", 15.0, -510.0]]:
		var mid := Vector3(float(lab[1]), UNDER, float(lab[2]))
		# The house's own furniture (the user's models): two benches with a canopy stand free
		# in the middle of each laboratory, back to back, and two long work places along the
		# wall opposite the corridor.
		var own := ResourceLoader.exists("res://assets/hive/user/lab_table_a.glb") and ResourceLoader.exists("res://assets/hive/user/lab_table_b.glb")
		if own:
			for offset in [-4.6, 4.6]:
				_against(str(lab[0]), WEST if mid.x < 0.0 else EAST, mid.z + float(offset), "hive/user/lab_table_b.glb", {"far": 45.0})
		for row in range(3):
			var at := mid + Vector3(0, 0, -5.0 + row * 5.0)
			if own and row == 1:
				_model("hive/user/lab_table_a.glb", at + Vector3(-3.2, 0, 0), 0.0, {"far": 45.0})
				_model("hive/user/lab_table_a.glb", at + Vector3(3.2, 0, 0), PI, {"far": 45.0})
			else:
				_lab_bench(at + Vector3(-4.0, 0, 0), 5.0, 0.0, row)
				_lab_bench(at + Vector3(4.0, 0, 0), 5.0, 0.0, row + 2)
		_lockers(str(lab[0]), NORTH if str(lab[0]) != "lab_b" else SOUTH, float(lab[1]) - 9.0, float(lab[1]) - 4.0, Color("c2c8c6"))
	if ResourceLoader.exists("res://assets/hive/user/microscope_a.glb"):
		for spot in [Vector3(-21.6, UNDER + 1.05, -515.0), Vector3(-12.4, UNDER + 1.05, -505.0), Vector3(11.0, UNDER + 1.05, -515.0)]:
			_model("hive/user/microscope_a.glb", spot, random.randf() * TAU, {"solid": false, "far": 25.0})
		for spot in [Vector3(-20.0, UNDER + 1.05, -533.0), Vector3(19.4, UNDER + 1.05, -505.0)]:
			_model("hive/user/microscope_b.glb", spot, random.randf() * TAU, {"solid": false, "far": 25.0})
	# --- quarantine: a cell of glass in the middle of the room, tanks along the wall
	for i in range(5):
		_tank(Vector3(-26.4, UNDER, -541.0 - i * 5.0), "Q-%02d" % (i + 1), ["leech", "striker", "normalzombie", "stalker", "striker"][i], ["curled", "reaching", "adrift", "adrift", "curled"][i], 90.0 + i * 11.0, [0.6, 1.0, 0.45, 0.5, 0.8][i], i == 1, 0.1 + 0.1 * (i % 2))
	_burst_tank(Vector3(-26.4, UNDER, -563.0), "Q-06")
	for side_x in [-20.0, -10.0]:
		_part("plate", Vector3(side_x, UNDER + 1.6, -551.0), Vector3(0.12, 3.2, 0.12), Color("1c2023"))
	_chunk("Glass", false)
	for wall in [[Vector3(-15.0, UNDER + 1.6, -546.0), Vector3(10.0, 3.2, 0.06)], [Vector3(-15.0, UNDER + 1.6, -556.0), Vector3(10.0, 3.2, 0.06)], [Vector3(-20.0, UNDER + 1.6, -551.0), Vector3(0.06, 3.2, 10.0)]]:
		batch.box(mats["pane"], wall[0], wall[1], Color.WHITE)
		_solid(wall[0], wall[1])
	_chunk("Kit", false)
	_bed(Vector3(-15.0, UNDER, -551.0), 0.0, Color("b8c2c0"))
	_light(Vector3(-15.0, UNDER + 3.0, -551.0), Color("ff5a4a"), 1.4, 7.0, false, 0.3, 0.8, LAMP_FADE)
	# --- the cold store
	for i in range(12):
		_cold_store(Vector3(27.45, UNDER, -522.0 - i * 0.9), -PI / 2, i)
	for i in range(8):
		_cold_store(Vector3(8.0 + i * 0.9, UNDER, -540.45), 0.0, i + 12)
	_stores(Vector3(14.0, UNDER, -528.0), 3)
	_lay_flood()
	_dress_labs()
	_chunk("Kit", false)
	# --- the crossing before the containment hall
	_passage("cross", {"step": 5.96, "light": Color("ffd9c8"), "energy": 2.0, "reach": 10.0, "dead": [2, 7], "fail": [4], "tray": SOUTH})
	for x in [-4.0, 4.0]:
		_corner_post(Vector3(x, UNDER, -569.0), 5.0)
	_sign_board("cross", NORTH, 0.0, 4.15, [["EINDÄMMUNG  ·  NUR  MIT  SCHUTZAUSRÜSTUNG", GUIDE.hall]], 6.4, 30)
	_stencil("cross", NORTH, -10.0, 3.2, "E-01", 200, Color(0.5, 0.12, 0.1))
	_stencil("cross", NORTH, 10.0, 3.2, "STUFE  4", 130, Color(0.5, 0.12, 0.1))
	_hazard(Vector3(-4.0, UNDER + 0.008, -576.2), Vector3(4.0, UNDER + 0.008, -576.2), Vector3(0.5, 0.016, 0.4), 16)
	_sealed_door("cross", WEST, -573.0)
	# (v0.94: on a night with the cooling passage its end opens here instead.)
	if str(old_route.get("labs", "corridor")) != "east":
		_sealed_door("cross", EAST, -573.0)
	_stores(Vector3(-22.0, UNDER, -574.0), 3)
	_stores(Vector3(22.0, UNDER, -574.6), 3)
	_shared_dice()
	_end_zone()
	# --- the containment hall is the tower hall (see _lay_hall); with it come the terminals
	# in the walls of the facility
	_lay_hall()
	_lay_terminals()

## A sheet of standing water over a rectangle of a floor at `y`, `depth` metres deep. With
## `shore` (a side) it runs out to nothing along that edge of the rectangle, as on a
## beach. It is only there to be seen: everybody walks on the floor under it.
func _flood(plan: Rect2, y: float, depth: float, shore: int = -1) -> void:
	var kept := batch
	_chunk("Water", false)
	var high := y + depth
	var low := y - 0.02
	var north_west := Vector3(plan.position.x, low if shore == NORTH or shore == WEST else high, plan.position.y)
	var south_west := Vector3(plan.position.x, low if shore == SOUTH or shore == WEST else high, plan.end.y)
	var south_east := Vector3(plan.end.x, low if shore == SOUTH or shore == EAST else high, plan.end.y)
	var north_east := Vector3(plan.end.x, low if shore == NORTH or shore == EAST else high, plan.position.y)
	batch.quad(mats["flood"], north_west, south_west, south_east, north_east, Color.WHITE)
	batch = kept

## Water that drips from `pos` and falls `fall` metres.
func _drips(pos: Vector3, fall: float, amount: int = 5) -> void:
	if drip_look == null:
		drip_look = StandardMaterial3D.new()
		drip_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		drip_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		drip_look.albedo_color = Color(0.72, 0.9, 0.95, 0.5)
		drip_mesh = QuadMesh.new()
		drip_mesh.size = Vector2(0.014, 0.16)
		drip_mesh.material = drip_look
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(0.1, 0.0, 0.1)
	process.direction = Vector3.DOWN
	process.spread = 2.0
	process.initial_velocity_min = 0.2
	process.initial_velocity_max = 0.6
	process.gravity = Vector3(0, -9.8, 0)
	var drops := GPUParticles3D.new()
	drops.name = "Drips"
	drops.amount = amount
	drops.lifetime = sqrt(2.0 * fall / 9.8)
	drops.randomness = 1.0
	drops.process_material = process
	drops.draw_pass_1 = drip_mesh
	drops.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.visibility_aabb = AABB(Vector3(-0.6, -fall - 0.4, -0.6), Vector3(1.2, fall + 0.8, 1.2))
	drops.visibility_range_end = 45.0
	drops.position = pos
	add_child(drops)

## Sparks from something that is still live: a burst of them every `every` seconds, and
## a light that jumps.
func _sparks(pos: Vector3, every: float = 2.7) -> void:
	if spark_look == null:
		spark_look = StandardMaterial3D.new()
		spark_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		spark_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		spark_look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		spark_look.vertex_color_use_as_albedo = true
		spark_look.albedo_color = Color(3.0, 2.2, 1.0)
		spark_mesh = QuadMesh.new()
		spark_mesh.size = Vector2(0.022, 0.07)
		spark_mesh.material = spark_look
		# A spark is gone long before the next burst.
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.16, 0.3, 1.0])
		fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 0.8, 0.45, 1), Color(1, 0.4, 0.1, 0), Color(1, 0.4, 0.1, 0)])
		spark_fade = GradientTexture1D.new()
		spark_fade.gradient = fade
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0, -0.4, 0)
	process.spread = 75.0
	process.initial_velocity_min = 1.2
	process.initial_velocity_max = 3.6
	process.gravity = Vector3(0, -9.8, 0)
	process.color_ramp = spark_fade
	var sparks := GPUParticles3D.new()
	sparks.name = "Sparks"
	sparks.amount = 16
	sparks.lifetime = every
	sparks.explosiveness = 0.93
	sparks.randomness = 0.6
	sparks.process_material = process
	sparks.draw_pass_1 = spark_mesh
	sparks.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.visibility_aabb = AABB(Vector3(-2.5, -4.5, -2.5), Vector3(5, 5.5, 5))
	sparks.visibility_range_end = 45.0
	sparks.position = pos
	add_child(sparks)
	_light(pos + Vector3(0, -0.2, 0), Color(1.0, 0.72, 0.4), 1.5, 5.0, false, 1.0, 0.6, LAMP_FADE)

## The flooded end of the research wing: water in the corridor from the cold store on, a
## laboratory whose glass front has burst into it, and one that still stands full behind
## its glass. (Built in the zone of the research wing, after its rooms.)
func _lay_flood() -> void:
	var depth := 0.3
	var surface := UNDER + depth
	var corridor: Dictionary = room_of["lab_corridor"]
	# --- the water: it runs out on the floor of the corridor like on a beach, stands in
	# the burst laboratory and in the crossing, and creeps under two doors
	_flood(Rect2(-3.8, -547.0, 7.6, 9.0), UNDER, depth, SOUTH)
	_flood(Rect2(-3.8, -568.8, 7.6, 21.8), UNDER, depth)
	_flood(Rect2(3.8, -568.8, 28.0, 13.6), UNDER, depth)
	_flood(Rect2(-8.0, -576.8, 16.0, 8.0), UNDER, depth)
	_flood(Rect2(-17.0, -576.8, 9.0, 7.6), UNDER, depth, WEST)
	_flood(Rect2(8.0, -576.8, 9.0, 7.6), UNDER, depth, EAST)
	_flood(Rect2(-2.5, -577.25, 5.0, 0.45), UNDER, depth)
	_flood(Rect2(-6.0, -585.0, 12.0, 7.75), UNDER, depth, NORTH)
	_flood(Rect2(-4.25, -552.0, 0.45, 2.0), UNDER, depth)
	_flood(Rect2(-8.5, -553.5, 4.25, 5.0), UNDER, depth, WEST)
	# --- the burst front: two posts, a rail under the lintel, and what is left of the glass
	for z in [-563.5, -560.5]:
		_part("plate", Vector3(4.0, UNDER + 2.18, z), Vector3(0.3, 4.36, 0.14), Color("1c2023"))
		_solid(Vector3(4.0, UNDER + 2.18, z), Vector3(0.3, 4.36, 0.14))
	_part("plate", Vector3(4.0, UNDER + 4.48, -562.0), Vector3(0.36, 0.24, 9.0), Color("1c2023"))
	_chunk("Shards", false)
	for i in range(15):
		var along := -566.3 + i * 0.62 + random.randf_range(-0.1, 0.1)
		var long := random.randf_range(0.2, 1.1)
		batch.triangle(mats["shard"], Vector3(4.0, UNDER + 4.36, along - 0.26), Vector3(4.0, UNDER + 4.36, along + 0.26), Vector3(4.0 + random.randf_range(-0.04, 0.04), UNDER + 4.36 - long, along + random.randf_range(-0.2, 0.2)))
	for foot in [-566.4, -563.7, -563.3, -560.7, -560.3, -557.6]:
		var lean := random.randf_range(-0.45, 0.45)
		batch.triangle(mats["shard"], Vector3(4.0, surface - 0.05, foot - 0.3), Vector3(4.0, surface - 0.05, foot + 0.3), Vector3(4.0, surface + random.randf_range(0.3, 1.0), foot + lean))
	_chunk("Kit", false)
	# --- the laboratory the water came out of: benches standing in it, what floats
	_lab_bench(Vector3(12.0, UNDER, -560.2), 5.0, 0.0, 1)
	_lab_bench(Vector3(22.5, UNDER, -564.6), 5.0, 0.0, 2)
	_lab_bench(Vector3(23.5, UNDER, -558.4), 5.0, 0.0, 3)
	_burst_tank(Vector3(30.2, UNDER, -560.4), "N-11")
	_burst_tank(Vector3(30.2, UNDER, -564.6), "N-12")
	_chunk("Kit", false)
	_lockers("flooded", NORTH, 6.0, 9.6, Color("9aa6a8"))
	for spot in [Vector3(7.5, 0, -561.5), Vector3(1.2, 0, -563.0), Vector3(-1.6, 0, -556.0), Vector3(15.5, 0, -557.4), Vector3(2.0, 0, -572.5), Vector3(-5.0, 0, -574.0), Vector3(19.0, 0, -566.8), Vector3(0.6, 0, -549.5)]:
		_papers(Transform3D(Basis(Vector3.UP, random.randf() * TAU), Vector3(spot.x, surface + 0.005, spot.z)), Vector3.ZERO, 6, 0.9)
	for entry in [[Vector3(9.0, 0, -565.0), 0.4], [Vector3(-2.3, 0, -560.6), 1.9], [Vector3(17.2, 0, -561.8), 2.7], [Vector3(3.2, 0, -574.6), 0.9]]:
		var at: Vector3 = entry[0]
		_model("cardboard_box_01", Vector3(at.x, surface - 0.2, at.z), float(entry[1]), {"scale": 1.5, "solid": false, "far": 35.0})
	for entry in [[Vector3(5.6, 0, -566.0), 0.3], [Vector3(-0.4, 0, -570.4), 2.2], [Vector3(27.0, 0, -561.5), 1.2]]:
		var at: Vector3 = entry[0]
		_model("plastic_crate_02", Vector3(at.x, surface - 0.13, at.z), float(entry[1]), {"scale": 1.5, "solid": false, "far": 35.0})
	_office_chair(Vector3(6.4, UNDER, -558.4), 0.8, true)
	_office_chair(Vector3(16.5, UNDER, -565.6), 2.4, true)
	_stool(Vector3(14.2, UNDER, -562.9), 1.2, true)
	_stool(Vector3(-0.8, UNDER, -566.2), 2.5, true)
	# Two chem lights somebody threw in.
	for entry in [[Vector3(10.6, 0, -557.2), 0.7], [Vector3(-1.8, 0, -571.6), 2.0]]:
		var at: Vector3 = entry[0]
		_glow_box(Vector3(at.x, surface + 0.02, at.z), Vector3(0.17, 0.026, 0.026), Color("7dff9a"), 4.6, Basis(Vector3.UP, float(entry[1])))
		_light(Vector3(at.x, surface + 0.4, at.z), Color(0.45, 1.0, 0.6), 1.6, 7.0, false, 0.0, 0.8, LAMP_FADE)
	# What still has power, and what comes through the ceiling.
	_hose(Vector3(4.3, UNDER + 4.36, -558.4), Vector3(4.7, UNDER + 2.7, -558.8), 0.02, Color("0d0d0d"), 0.35)
	_sparks(Vector3(4.7, UNDER + 2.68, -558.8))
	_hose(Vector3(-1.4, UNDER + 4.86, -549.4), Vector3(-1.7, UNDER + 3.5, -549.0), 0.02, Color("0d0d0d"), 0.3)
	_sparks(Vector3(-1.7, UNDER + 3.48, -549.0), 3.4)
	for entry in [[Vector3(0.9, 4.95, -553.2), 5], [Vector3(-2.1, 4.95, -562.2), 6], [Vector3(1.6, 4.95, -566.6), 4], [Vector3(10.0, 4.55, -563.4), 6], [Vector3(21.0, 4.55, -559.6), 5], [Vector3(3.4, 4.95, -573.2), 5]]:
		var at: Vector3 = entry[0]
		_drips(Vector3(at.x, UNDER + at.y, at.z), at.y - depth, int(entry[1]))
	# A pipe that has come apart in the north wall still runs.
	_pipe(Vector3(18.0, UNDER + 3.5, -568.75), Vector3(18.0, UNDER + 3.5, -568.1), 0.1, Color("6d6f6c"), 10, "steel")
	_drips(Vector3(18.0, UNDER + 3.42, -568.05), 3.1, 26)
	_blot(Vector3(18.0, surface - 0.006, -567.6), 0.7, 0.5, Color(0.7, 0.85, 0.85, 0.22))
	# --- the laboratory that is still full: water to above one's head behind the glass
	var level := 2.5
	_chunk("Glass", false)
	for at in [-551.5, -544.5]:
		_face_box(corridor, EAST, "stain", at - 2.95, at + 2.95, 0.62, level, 0.25, 0.27, Color(0.07, 0.5, 0.45, 0.2))
		_face_glow(corridor, EAST, at - 2.95, at + 2.95, level - 0.012, level + 0.012, 0.24, 0.28, Color("bff5ec"), 2.6)
	batch.quad(mats["skin"], Vector3(4.4, UNDER + level, -554.8), Vector3(4.4, UNDER + level, -541.2), Vector3(31.8, UNDER + level, -541.2), Vector3(31.8, UNDER + level, -554.8), Color.WHITE)
	# A crack in the southern pane, and what comes through it.
	for k in range(6):
		var turn := k * 1.05 + random.randf_range(-0.3, 0.3)
		var long := random.randf_range(0.25, 0.7)
		batch.box(mats["shard"], Vector3(3.97, UNDER + 1.9 + sin(turn) * long * 0.5, -545.2 + cos(turn) * long * 0.5), Vector3(0.004, 0.012, long), Color.WHITE, Basis(Vector3.RIGHT, -turn))
	_chunk("Kit", false)
	_face_box(corridor, EAST, "stain", -545.5, -544.9, 0.3, 0.6, -0.066, -0.064, Color(0.05, 0.2, 0.18, 0.5))
	_drips(Vector3(3.74, UNDER + 1.86, -545.2), 1.5, 7)
	var murk := FogVolume.new()
	murk.name = "Murk"
	murk.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	murk.size = Vector3(27.2, level, 13.2)
	var haze := FogMaterial.new()
	haze.density = 0.15
	haze.albedo = Color(0.25, 0.78, 0.72)
	haze.emission = Color(0.008, 0.06, 0.055)
	haze.edge_fade = 0.02
	murk.material = haze
	murk.position = Vector3(18.0, UNDER + level * 0.5, -548.0)
	add_child(murk)
	for x in [9.0, 18.5, 27.5]:
		_light(Vector3(x, UNDER + 1.3, -548.0), Color(0.3, 0.95, 0.85), 2.4, 9.5, false, 0.12, 2.0, LAMP_FADE + 8.0)
	_light(Vector3(14.0, UNDER + 4.0, -548.0), Color("cfe8e0"), 1.2, 8.0, false, 0.7, 0.5, LAMP_FADE)
	_lab_bench(Vector3(10.5, UNDER, -550.6), 5.0, 0.0, 1)
	_lab_bench(Vector3(20.0, UNDER, -545.4), 5.0, 0.0, 2)
	_lab_bench(Vector3(26.5, UNDER, -551.0), 5.0, 0.0, 3)
	_chunk("Kit", false)
	_shelf(Vector3(16.0, UNDER, -541.5), PI, 6.0, 0.5, 2.2, 4, Color("5d6468"), 0.5)
	# What the water carries: chairs that hang in it, boxes under its skin, a body.
	_stool(Vector3(13.0, UNDER + 1.2, -548.6), 0.6, true)
	_stool(Vector3(22.4, UNDER + 0.7, -550.2), 2.0, true)
	_lab_chair(Vector3(7.4, UNDER + 1.5, -545.6), 1.3, true)
	_lab_chair(Vector3(24.0, UNDER + 1.7, -546.4), 2.9, true)
	for entry in [[Vector3(6.6, level - 0.24, -552.4), 0.5], [Vector3(11.8, level - 0.24, -544.4), 1.8], [Vector3(19.6, level - 0.24, -551.6), 2.6]]:
		var at: Vector3 = entry[0]
		_model("cardboard_box_01", Vector3(at.x, UNDER + at.y, at.z), float(entry[1]), {"scale": 1.5, "solid": false, "far": 35.0})
	for entry in [[Vector3(8.0, 1.9, -547.0), 20.0], [Vector3(15.0, 1.1, -551.0), -35.0], [Vector3(17.5, 2.1, -545.0), 60.0], [Vector3(23.0, 1.4, -549.0), 15.0], [Vector3(11.0, 0.8, -546.5), -70.0]]:
		var at: Vector3 = entry[0]
		_papers(Transform3D(Basis.from_euler(Vector3(deg_to_rad(float(entry[1])), random.randf() * TAU, deg_to_rad(float(entry[1]) * 0.5))), Vector3(at.x, UNDER + at.y, at.z)), Vector3.ZERO, 4, 0.7)
	if not Engine.is_editor_hint():
		var body := LabSpecimen.create("normalzombie", "adrift", 0.9, 2.2, 0.0, 3.1)
		body.position = Vector3(7.6, UNDER + 0.3, -549.2)
		body.rotation.y = deg_to_rad(80.0)
		add_child(body)
	_sign_board("lab_corridor", EAST, -556.0, 3.6, [["NASSLABOR  ·  WASSEREINBRUCH", GUIDE.flood]], 2.9, 22)

# ---------------------------------------------------------------- what stands in the rooms

## A patch of haze in the air: mist over a floor, a halo around something that shines.
func _haze(centre: Vector3, size: Vector3, density: float, tint: Color = Color(0.78, 0.86, 0.95), drum: bool = false) -> void:
	var cloud := FogVolume.new()
	cloud.name = "Haze"
	cloud.shape = RenderingServer.FOG_VOLUME_SHAPE_CYLINDER if drum else RenderingServer.FOG_VOLUME_SHAPE_BOX
	cloud.size = size
	var mist := FogMaterial.new()
	mist.density = density
	mist.albedo = tint
	mist.edge_fade = 0.25
	cloud.material = mist
	cloud.position = centre
	add_child(cloud)

## The terminal: numbers on its pillars, a place to wait, freight nobody fetched.
func _dress_terminal() -> void:
	_chunk("Kit", false)
	var hall: Dictionary = room_of["terminal"]
	var gold := Color("c9a227")
	var number := 1
	for row in [-326.0, -334.0]:
		for x in [-30.0, -15.0, 15.0, 30.0]:
			_wall_sign("B%d" % number, Vector3(x, UNDER + 3.3, row + 0.458), 150, Color(0.13, 0.14, 0.15))
			number += 1
	_floor_text("SEKTOR  B", Vector3(0, UNDER, -325.4), 76, gold)
	for z in [-329.5, -337.0]:
		_floor_arrow(Vector3(0, UNDER, z), 0.0, gold, 1.4)
	for z in [-332.6, -329.4]:
		_bench(Vector3(-39.3, UNDER, z), PI / 2, 2.4)
	_house_prop("vending_machine", _face_point(hall, WEST, -336.4, 0.0, -0.62), PI / 2, {"far": 55.0})
	_light(_face_point(hall, WEST, -336.4, 1.5, -1.7), Color("bfe8ff"), 0.8, 5.0, false, 0.15, 0.4, LAMP_FADE)
	_plant(Vector3(-39.0, UNDER, -327.4), 1.5)
	_house_prop("generator", Vector3(18.5, UNDER, -338.4), 0.3, {"far": 45.0})
	_hose(Vector3(18.9, UNDER + 0.3, -338.7), Vector3(23.6, UNDER + 0.04, -339.3), 0.02, Color("0d0d0d"), 0.12)
	_house_prop("mop_trolley", Vector3(37.6, UNDER, -322.6), 2.2, {"far": 40.0})
	_barricade(Vector3(11.0, UNDER, -339.4), 0.15, 5.0)
	_blot(Vector3(8.0, UNDER, -337.6), 1.2, 0.8)
	_smear(Vector3(7.6, UNDER, -337.8), Vector3(2.4, UNDER, -343.6), 0.3)
	_litter(Vector3(-4.6, UNDER, -328.0), 1.8, 9)

## What makes the terminal the way into the Hive: its height (steel under the ceiling,
## ducts, the plan of the facility over the gate, the board of a line that no longer
## runs), the check before the gate, a desk to ask at, a place to wait, freight - and the
## control room over it all, lit by its screens.
func _arrive_terminal() -> void:
	_chunk("Kit", false)
	var cool := Color("dfeaff")
	var steel := Color("202428")
	_hall_ceiling(UNDER, 9.5, -39.8, 39.8, -344.8, -312.2, [-326.0, -334.0], [-30.0, -15.0, 15.0, 30.0], steel, "plate")
	_round_duct(Vector3(-39.8, UNDER + 8.3, -328.9), 79.6, 0.55, Color(0.5, 0.52, 0.55), UNDER + 9.5)
	_round_duct(Vector3(-39.8, UNDER + 8.3, -336.2), 79.6, 0.55, Color(0.5, 0.52, 0.55), UNDER + 9.5)
	# (Air one can see under the ceiling: the lamps hang in it, and the hall gets its height.)
	_haze(Vector3(0, UNDER + 6.9, -331.5), Vector3(78.0, 4.6, 24.0), 0.016, Color(0.72, 0.82, 0.95))
	for row in [-326.0, -334.0]:
		for x in [-30.0, -15.0, 15.0, 30.0]:
			for face in [-1.0, 1.0]:
				_part("plate", Vector3(x, UNDER + 4.9, row + face * 0.47), Vector3(0.34, 0.6, 0.05), Color("14171a"))
				_glow_box(Vector3(x, UNDER + 4.9, row + face * 0.5), Vector3(0.24, 0.5, 0.03), cool, 4.5)
	# --- over the gate: the plan of the facility, as large as the wall allows.
	_display(Vector3(0, UNDER + 7.3, -344.74), 0.0, 6.4, "terminal", "wall")
	for x in [-3.7, 3.7]:
		_glow_box(Vector3(x, UNDER + 3.5, -344.7), Vector3(0.22, 0.22, 0.1), Color("ffb347"), 5.5)
	_light(Vector3(0, UNDER + 3.2, -343.4), Color("ffb347"), 1.3, 7.0, false, 0.45, 0.4, LAMP_FADE)
	# --- what hangs in the hall: the board of the line, two signs.
	_arrival_board(Vector3(0, UNDER + 6.2, -327.0), 0.0, 2.05)
	_hang_sign(Vector3(-15.0, UNDER + 5.0, -325.0), 0.0, 7.4, "INFORMATION  ·  WARTEBEREICH", 4.0, Color("cfe6ff"), 64, 1.0)
	_hang_sign(Vector3(15.0, UNDER + 5.0, -325.0), 0.0, 6.4, "FRACHT  ·  LEITSTAND", 4.0, Color("cfe6ff"), 72, 1.0)
	# --- the check before the gate: a portal across the lane, belts that lead to it, the
	# desk of whoever looked at the passes.
	_scan_portal(Vector3(0, UNDER, -338.6), 6.2, "SICHERHEITSKONTROLLE")
	_belt_posts(Vector3(3.3, UNDER, -331.5), Vector3(3.3, UNDER, -334.2), Color("2f6fb0"))
	_belt_posts(Vector3(3.3, UNDER, -335.8), Vector3(3.3, UNDER, -338.2), Color("2f6fb0"))
	_belt_posts(Vector3(-3.3, UNDER, -331.5), Vector3(-3.3, UNDER, -334.7), Color("2f6fb0"))
	_desk(Vector3(5.7, UNDER, -336.4), PI / 2, 2)
	_floor_text("AUSWEIS  BEREITHALTEN", Vector3(0, UNDER, -333.6), 54, Color("c9a227"))
	# --- under the gallery: light, lockers, where the ways lead.
	for x in [-34.0, -18.0, -10.0, 10.0, 18.0]:
		_part("plate", Vector3(x, UNDER + 3.86, -343.0), Vector3(1.5, 0.05, 0.3), Color("1d2022"))
		_glow_box(Vector3(x, UNDER + 3.83, -343.0), Vector3(1.36, 0.03, 0.12), cool, 5.0)
	for x in [-30.0, -11.0, 11.0]:
		_light(Vector3(x, UNDER + 3.2, -343.0), cool, 1.5, 8.0, false, 0.0, 0.3, LAMP_FADE)
	_lockers("terminal", NORTH, -22.0, -13.0, Color("3d4a56"))
	_sign_board("terminal", NORTH, 5.6, 2.3, [["VERWALTUNG", GUIDE.admin], ["SICHERHEIT", GUIDE.security], ["KANTINE", GUIDE.cafe], ["ZENTRALRAUM", GUIDE.core]], 3.0, 24)
	_light_box("terminal", NORTH, -6.0, 2.2, 3.2, 1.2, [["ZUTRITT NUR MIT FREIGABE", 40], ["Stufe 2 und höher  ·  Kontrolle am Checkpoint", 20]], Color("ffe2b0"), 0.8, 0.7)
	# --- to ask and to wait
	_info_desk(Vector3(-11.5, UNDER, -328.6))
	_office_chair(Vector3(-11.3, UNDER, -328.9), 2.6)
	_carpet(Vector3(-37.0, UNDER, -331.0), Vector2(5.4, 6.4), Color(0.14, 0.18, 0.26))
	for z in [-332.6, -329.4]:
		_bench(Vector3(-34.9, UNDER, z), -PI / 2, 2.4)
	_table(Vector3(-37.1, UNDER, -331.0), Vector3(0.7, 0.42, 1.6), Color("23292d"))
	_plant(Vector3(-34.6, UNDER, -327.2), 1.6)
	_plant(Vector3(-39.0, UNDER, -334.6), 1.4)
	_luggage(Vector3(-36.9, UNDER, -330.2), 4, 0.9)
	_stencil("terminal", WEST, -331.0, 3.3, "WARTEBEREICH", 100, Color(0.16, 0.18, 0.2))
	_light_box("terminal", WEST, -333.4, 2.1, 1.7, 1.0, [["HELIX", 80], ["Forschung für morgen.", 22]], Color("d6e8ff"), 0.6, 0.0)
	_light_box("terminal", WEST, -328.6, 2.1, 1.7, 1.0, [["SEKTOR B", 56], ["Ihr Arbeitsplatz. Ihr Zuhause.", 18]], Color("ffe2b0"), 0.6, 0.6)
	# --- the gallery: where it leads, what was left on it, and who was dragged along it.
	_wall_sign("LEITSTAND", Vector3(-14.0, DECK + 2.3, -344.74), 90, Color(0.16, 0.18, 0.2))
	_bench(Vector3(-8.0, DECK, -344.42), 0.0, 2.4)
	_crate(Vector3(-37.6, DECK, -343.6), Vector3(1.0, 0.8, 0.9), Color("4d5a46"), 0.2)
	_crate(Vector3(-36.4, DECK, -344.1), Vector3(0.8, 0.6, 0.8), Color("5a4a36"), -0.1)
	_smear(Vector3(6.0, DECK, -343.4), Vector3(20.6, DECK, -343.0), 0.3)
	_blot(Vector3(21.2, DECK, -343.0), 0.8, 0.5)
	_office_chair(Vector3(12.4, DECK, -344.0), 1.3, true)
	# --- freight: what came off the flat car, and the store by the east end of the line.
	_pallet(Vector3(-16.4, UNDER, -321.4), 0.03, 1, 1.2)
	_pallet(Vector3(-14.7, UNDER, -321.35), -0.04, 0, 1.5)
	_pallet(Vector3(-12.4, UNDER, -321.45), 0.05, 0, 1.1)
	_trolley(Vector3(-9.9, UNDER, -321.8), -0.25, 2)
	for spot in [[21.0, -321.6, 0, 1.6], [22.6, -321.65, 0, 1.2], [24.2, -321.6, 1, 1.2], [33.4, -321.6, 3, 1.1], [35.0, -321.65, 0, 1.8], [21.0, -324.2, 2, 1.0], [22.6, -324.15, 0, 1.4], [34.2, -324.2, 1, 1.2], [36.2, -324.3, 0, 1.0]]:
		_pallet(Vector3(float(spot[0]), UNDER, float(spot[1])), random.randf_range(-0.05, 0.05), int(spot[2]), float(spot[3]))
	_hazard(Vector3(19.0, UNDER + 0.009, -327.6), Vector3(39.6, UNDER + 0.009, -327.6), Vector3(0.515, 0.018, 0.14), 40)
	_hazard(Vector3(19.0, UNDER + 0.009, -327.4), Vector3(19.0, UNDER + 0.009, -320.4), Vector3(0.14, 0.018, 0.35), 20)
	_floor_text("FRACHT", Vector3(28.0, UNDER, -326.2), 84, Color("c9a227"))
	_house_prop("gas_cylinder", Vector3(26.4, UNDER, -321.3), 0.5, {"far": 45.0})
	_house_prop("gas_cylinder", Vector3(27.3, UNDER, -321.9), 1.4, {"far": 45.0})
	_light_box("track_b", SOUTH, -30.0, 2.6, 3.4, 1.7, [["HELIX", 170], ["SEKTOR B  ·  FORSCHUNG", 36]], Color("d6e8ff"), 0.5)
	_light_box("track_b", SOUTH, 30.0, 2.6, 3.4, 1.7, [["SIE SIND", 62], ["ANGEKOMMEN.", 76], ["Bitte Ausweis bereithalten.", 28]], Color("d6e8ff"), 0.5)
	# --- the control room: a wall of screens around the plan, desks before it, racks,
	# and no light but what they give.
	_part("plate", Vector3(30.0, DECK + 1.95, -344.7), Vector3(11.8, 2.0, 0.1), Color("0e1113"))
	_display(Vector3(30.0, DECK + 1.95, -344.64), 0.0, 3.2, "terminal", "wall")
	for i in range(8):
		var x := [24.9, 26.6, 33.4, 35.1][i % 4] as float
		var y := 2.42 if i < 4 else 1.5
		_screen(Transform3D(Basis.IDENTITY, Vector3(x, DECK + y, -344.644)), Vector3.ZERO, Vector2(1.5, 0.8), [1, 3, 5, 2, 4, 1, 5, 3][i])
	for x in [26.0, 34.2]:
		_light(Vector3(x, DECK + 2.1, -343.0), Color("7fe0e8"), 1.6, 8.5, false, 0.03, 0.3, LAMP_FADE)
	_part("plate", Vector3(23.8, DECK + 2.965, -341.4), Vector3(0.5, 0.07, 1.5), Color("1d2022"))
	_glow_box(Vector3(23.8, DECK + 2.915, -341.4), Vector3(0.1, 0.03, 1.36), cool, 3.5)
	_light(Vector3(23.8, DECK + 2.5, -341.4), cool, 1.3, 7.0, false, 0.0, 0.3, LAMP_FADE)
	_desk(Vector3(26.2, DECK, -342.6), 0.0, 3)
	_desk(Vector3(32.6, DECK, -342.6), 0.0, 5)
	for i in range(4):
		var rack := Vector3(39.44, DECK + 1.0, -344.3 + i * 0.76)
		_part("steel", rack, Vector3(0.6, 2.0, 0.72), Color("23272a"))
		for k in range(5):
			_led(rack + Vector3(-0.306, 0.7 - k * 0.3, -0.2 + (k % 3) * 0.16), Vector3(0.012, 0.04, 0.06), [Color("5ee07a"), Color("ffb347"), Color("5ee07a"), Color("ff3a2a"), Color("59d8e6")][k], 3.5, [1.0, 0.7, 0.4, 0.3, 0.8][(i + k) % 5])
	_solid(Vector3(39.44, DECK + 1.0, -343.16), Vector3(0.6, 2.0, 3.0))
	_litter(Vector3(29.0, DECK, -341.2), 1.6, 8)

## The station: benches, a machine that still glows, numbers on the pillars.
func _dress_station() -> void:
	_chunk("Kit", false)
	var platform: Dictionary = room_of["platform"]
	for x in [-25.5, -6.0]:
		_bench(Vector3(x, UNDER, -35.66), PI, 2.4)
	_house_prop("vending_machine", _face_point(platform, SOUTH, -21.8, 0.0, -0.62), PI, {"far": 55.0})
	_light(_face_point(platform, SOUTH, -21.8, 1.5, -1.7), Color("ffe2b0"), 0.9, 5.0, false, 0.2, 0.5, LAMP_FADE)
	_house_prop("mop_trolley", Vector3(23.7, UNDER, -36.3), 0.9, {"far": 40.0})
	for x in [-27.0, 24.0]:
		_floor_text("GLEIS  1", Vector3(x, UNDER, -52.7), 96, Color("c9a227"))
	for i in range(9):
		if i % 2 == 0:
			_wall_sign("A%d" % (i / 2 + 1), Vector3(-32.0 + i * 8.0, UNDER + 2.7, -48.592), 130, Color(0.13, 0.13, 0.12))
	_house_prop("generator", Vector3(-51.6, UNDER, -36.9), 0.4, {"far": 40.0})
	_house_prop("gas_cylinder", Vector3(-52.9, UNDER, -44.2), 0.9, {"far": 40.0})
	_litter(Vector3(4.0, UNDER, -46.0), 2.0, 8)
	_blot(Vector3(-3.0, UNDER, -44.4), 1.2, 0.8)
	_smear(Vector3(-3.4, UNDER, -44.8), Vector3(-8.6, UNDER, -53.6), 0.3)

## The central hall: lines on the floor to the three ways out, a desk before the core,
## plants and benches under the gallery, a halo around the shaft of light.
func _dress_atrium() -> void:
	_chunk("Kit", false)
	var teal: Color = GUIDE.research
	var cyan: Color = GUIDE.med
	var orange: Color = GUIDE.tech
	var routes := [
		[teal, [Vector2(-1.2, -445.4), Vector2(-1.2, -458.0), Vector2(-7.0, -458.0), Vector2(-7.0, -478.0), Vector2(-1.2, -478.0), Vector2(-1.2, -488.6)]],
		[cyan, [Vector2(-2.4, -445.4), Vector2(-2.4, -456.6), Vector2(-8.4, -456.6), Vector2(-8.4, -469.0), Vector2(-23.6, -469.0)]],
		[orange, [Vector2(1.2, -445.4), Vector2(1.2, -458.0), Vector2(8.4, -458.0), Vector2(8.4, -469.0), Vector2(23.6, -469.0)]]
	]
	for route in routes:
		var points: Array = route[1]
		for i in range(points.size() - 1):
			var a: Vector2 = points[i]
			var b: Vector2 = points[i + 1]
			_stripe(Vector3(a.x, UNDER, a.y), Vector3(b.x, UNDER, b.y), 0.14, route[0])
	_floor_arrow(Vector3(-1.2, UNDER, -486.6), 0.0, teal)
	_floor_text("FORSCHUNG", Vector3(-3.6, UNDER, -486.4), 56, teal)
	_floor_arrow(Vector3(-21.6, UNDER, -469.0), PI / 2, cyan)
	_floor_text("KRANKENSTATION", Vector3(-17.4, UNDER, -468.2), 50, cyan)
	_floor_arrow(Vector3(21.6, UNDER, -469.0), -PI / 2, orange)
	_floor_text("TECHNIK", Vector3(18.4, UNDER, -468.2), 56, orange)
	# The desk before the core.
	var desk := Vector3(0, UNDER, -460.4)
	_part("steel", desk + Vector3(0, 0.52, 0), Vector3(5.2, 1.04, 0.7), Color("3a4146"))
	_part("plain", desk + Vector3(0, 1.065, 0), Vector3(5.4, 0.05, 0.9), Color("c9ccc8"))
	_part("plain", desk + Vector3(0, 0.6, 0.356), Vector3(5.0, 0.5, 0.012), Color("0d1114"))
	_glow_box(desk + Vector3(0, 0.1, 0.356), Vector3(5.0, 0.03, 0.014), Color("9fe0ff"), 2.6)
	_solid(desk + Vector3(0, 0.53, 0), Vector3(5.2, 1.06, 0.9))
	_wall_sign("INFORMATION", desk + Vector3(0, 0.6, 0.372), 34, Color("cfe6ff"))
	_monitor(Transform3D(Basis(Vector3.UP, PI), desk), Vector3(1.4, 1.09, 0.0), 8)
	_house_prop("crt_computer", desk + Vector3(1.5, 1.09, 0.05), PI, {"solid": false, "far": 30.0})
	_office_chair(desk + Vector3(0.7, 0, -1.2), 0.3, true)
	_litter(desk + Vector3(-1.6, 0, 1.6), 1.4, 8)
	for spot in [Vector2(-22.4, -455.0), Vector2(22.4, -455.0), Vector2(-22.4, -481.0), Vector2(22.4, -481.0)]:
		var at := Vector3(spot.x, UNDER, spot.y)
		_part("plate", at + Vector3(0, 0.3, 0), Vector3(1.0, 0.6, 3.0), Color("23282b"))
		_part("plain", at + Vector3(0, 0.585, 0), Vector3(0.84, 0.05, 2.84), Color("2a2118"))
		_solid(at + Vector3(0, 0.3, 0), Vector3(1.0, 0.6, 3.0))
		for k in [-0.7, 0.7]:
			_model("potted_plant_04", at + Vector3(0, 0.4, k), random.randf() * TAU, {"height": 1.2, "solid": false, "far": 40.0})
		_bench(at + Vector3(-signf(spot.x) * 1.0, 0, 0), -signf(spot.x) * PI / 2, 2.4)
	_door_tag("atrium", WEST, -467.45, "M-01", "KRANKENSTATION", cyan.lightened(0.3))
	_door_tag("atrium", EAST, -466.9, "T-01", "TECHNIK", orange.lightened(0.3))
	# Cover the C.R.U. left behind when it took the hall.
	_barricade(Vector3(-9.6, UNDER, -464.4), PI / 2, 4.0)
	_barricade(Vector3(10.6, UNDER, -473.8), PI / 2, 4.0)
	_blot(Vector3(-11.0, UNDER, -466.0), 1.1, 0.8)
	_blot(Vector3(4.0, UNDER, -474.0), 1.4, 1.0, Color(0.02, 0.02, 0.02, 0.66))
	_stencil("atrium", WEST, -467.0, 8.6, "B2", 400)
	_stencil("atrium", EAST, -467.0, 8.6, "B2", 400)
	_haze(Vector3(0, UNDER + 6.0, -467.0), Vector3(13.0, 12.0, 13.0), 0.03, Color(0.7, 0.88, 1.0), true)

## The sick bay: a screen at every bed, most of them a flat line; a table under a lamp.
func _dress_med() -> void:
	_chunk("Kit", false)
	for i in range(4):
		var z := -476.0 + i * 4.4
		var stand := Vector3(-47.1, UNDER, z - 0.85)
		_pipe(stand, stand + Vector3(0, 1.45, 0), 0.02, Color("9aa0a3"), 6, "steel")
		batch.cylinder(mats["steel"], stand, 0.18, 0.16, 0.04, Color("3a3f42"), 10)
		_part("plain", stand + Vector3(0.02, 1.5, 0), Vector3(0.06, 0.34, 0.46), Color("0c0e0f"))
		_screen(Transform3D(Basis(Vector3.UP, PI / 2), stand + Vector3(0.056, 1.5, 0)), Vector3.ZERO, Vector2(0.4, 0.28), 1, 0.2 if i == 2 else 0.6 + i * 0.1)
		var drip := Vector3(-46.9, UNDER, z + 0.75)
		_pipe(drip, drip + Vector3(0, 1.9, 0), 0.015, Color("9aa0a3"), 6, "steel")
		_part("plain", drip + Vector3(0.08, 1.7, 0), Vector3(0.1, 0.24, 0.14), Color(0.75, 0.82, 0.8))
	_bed(Vector3(-35.0, UNDER, -470.6), PI / 2, Color("b8c2c0"))
	_blot(Vector3(-35.0, UNDER, -469.0), 0.9, 0.7)
	_smear(Vector3(-34.2, UNDER, -468.8), Vector3(-25.4, UNDER, -468.9), 0.3)
	batch.cylinder(mats["steel"], Vector3(-35.0, UNDER + 2.9, -470.6), 0.5, 0.42, 0.14, Color("c4c8c4"), 14)
	_pipe(Vector3(-35.0, UNDER + 3.04, -470.6), Vector3(-35.0, UNDER + 3.6, -470.6), 0.03, Color("9aa0a3"), 6, "steel")
	_glow_box(Vector3(-35.0, UNDER + 2.895, -470.6), Vector3(0.6, 0.012, 0.6), Color("f2fbff"), 5.0)
	_spot(Vector3(-35.0, UNDER + 2.85, -470.6), Vector3.DOWN, Color("f2fbff"), 6.0, 5.0, 50.0, 0.25, 0.9, LAMP_FADE)
	_lockers("med", SOUTH, -40.0, -36.0, Color("d0d6d4"))
	_table(Vector3(-25.4, UNDER, -474.6), Vector3(0.9, 0.78, 2.2), Color("8a9092"))
	_house_prop("crt_computer", Vector3(-25.3, UNDER + 0.78, -474.9), -PI / 2, {"solid": false, "far": 30.0})
	_office_chair(Vector3(-26.7, UNDER, -474.4), PI / 2)
	_house_prop("mop_trolley", Vector3(-29.0, UNDER, -460.6), 1.9, {"far": 40.0})
	_litter(Vector3(-37.0, UNDER, -464.0), 1.4, 7)
	# (v0.94: not where freight lift M-1 opens this night.)
	if not uses_lift("med"):
		_board("med", NORTH, -29.0, 2.2)

## The plant rooms: valves, a small generator somebody carried in, water under the pumps.
func _dress_tech() -> void:
	_chunk("Kit", false)
	var orange: Color = GUIDE.tech
	_house_prop("pipe_valve", Vector3(40.75, UNDER, -449.6), PI / 2, {"far": 40.0})
	_house_prop("pipe_valve", Vector3(59.25, UNDER, -462.0), -PI / 2, {"far": 40.0})
	_house_prop("generator", Vector3(53.2, UNDER, -448.4), 2.6, {"far": 40.0})
	_hose(Vector3(52.8, UNDER + 0.35, -448.1), Vector3(51.6, UNDER + 0.9, -445.8), 0.022, Color("0d0d0d"), 0.25)
	for k in range(2):
		_part("plain", Vector3(54.6 + k * 0.5, UNDER + 0.2, -447.0), Vector3(0.3, 0.4, 0.2), Color("a02a22"), Vector3(0, 20.0 + k * 35.0, 0))
	_house_prop("gas_cylinder", Vector3(41.1, UNDER, -463.6), 0.4, {"far": 40.0})
	_house_prop("gas_cylinder", Vector3(42.1, UNDER, -464.6), 1.9, {"far": 40.0})
	_part("plate", Vector3(50.0, UNDER + 5.3, -451.0), Vector3(19.4, 0.5, 1.1), Color("3a3f42"))
	for x in [42.0, 50.0, 58.0]:
		_part("plate", Vector3(x, UNDER + 5.775, -451.0), Vector3(0.08, 0.45, 1.2), Color("1d2124"))
	_floor_text("NOTSTROM", Vector3(50.0, UNDER, -450.6), 80, orange)
	_stencil("generator", WEST, -456.0, 3.4, "G-01", 180, Color(0.8, 0.62, 0.2))
	_stencil("generator", EAST, -456.0, 3.4, "G-02", 180, Color(0.8, 0.62, 0.2))
	_blot(Vector3(47.6, UNDER, -451.8), 1.4, 1.0, Color(0.03, 0.03, 0.02, 0.72))
	# The pump room: the water that stands in it runs out at the door.
	_flood(Rect2(40.2, -475.2, 19.6, 3.0), UNDER, 0.08, SOUTH)
	_flood(Rect2(40.2, -490.8, 19.6, 15.6), UNDER, 0.08)
	_house_prop("pipe_valve", Vector3(50.0, UNDER, -490.2), 0.0, {"far": 40.0})
	_house_prop("pipe_valve", Vector3(59.25, UNDER, -481.2), -PI / 2, {"far": 40.0})
	_stencil("pump", WEST, -481.2, 3.4, "P-01", 180, Color(0.5, 0.75, 0.68))
	_drips(Vector3(47.2, UNDER + 5.9, -480.4), 5.8, 6)
	_drips(Vector3(54.0, UNDER + 5.9, -484.4), 5.8, 5)
	var pump: Dictionary = room_of["pump"]
	_face_box(pump, EAST, "steel", -476.8, -474.6, 0.0, 2.0, -0.4, 0.0, Color("2c3236"))
	for k in range(4):
		_face_box(pump, EAST, "plain", -476.6 + k * 0.5, -476.3 + k * 0.5, 0.9, 1.7, -0.412, -0.4, Color("1b1f22"))
		_led(_face_point(pump, EAST, -476.45 + k * 0.5, 1.85, -0.406), Vector3(0.012, 0.07, 0.07), Color("5ee07a") if k % 2 == 0 else Color("ffb347"), 3.0, 0.4 + k * 0.15)
	_solid(_face_centre(pump, EAST, -476.8, -474.6, 0.0, 2.0, -0.4, 0.0), _face_size(EAST, -476.8, -474.6, 0.0, 2.0, -0.4, 0.0))

## The laboratories: a fume hood in each, the house's own computers and microscopes,
## two more tanks; frost in the cold store; warning paint in quarantine and sluice.
func _dress_labs() -> void:
	_chunk("Kit", false)
	for lab in [["lab_a", -17.0, -510.0, WEST], ["lab_b", -17.0, -528.0, WEST], ["lab_c", 15.0, -510.0, EAST]]:
		var room: Dictionary = room_of[lab[0]]
		var mid := Vector3(float(lab[1]), UNDER, float(lab[2]))
		var side: int = lab[3]
		var out := 1.0 if side == WEST else -1.0
		_face_box(room, side, "steel", mid.z - 1.1, mid.z + 1.1, 0.0, 0.92, -0.85, -0.05, Color("c6cac3"))
		_face_box(room, side, "steel", mid.z - 1.1, mid.z + 1.1, 2.0, 2.5, -0.85, -0.05, Color("c6cac3"))
		for edge in [-1.0, 1.0]:
			_face_box(room, side, "steel", mid.z + edge * 1.05 - 0.05, mid.z + edge * 1.05 + 0.05, 0.92, 2.0, -0.85, -0.05, Color("b4b9b4"))
		_face_box(room, side, "plain", mid.z - 1.0, mid.z + 1.0, 0.92, 2.0, -0.1, -0.05, Color("1a1d1f"))
		_face_glow(room, side, mid.z - 0.9, mid.z + 0.9, 1.97, 2.0, -0.7, -0.3, Color("c8ffe0"), 3.4)
		_chunk("Glass", false)
		batch.box(mats["pane"], _face_centre(room, side, mid.z - 1.0, mid.z + 1.0, 1.35, 2.0, -0.83, -0.81), _face_size(side, mid.z - 1.0, mid.z + 1.0, 1.35, 2.0, -0.83, -0.81), Color.WHITE)
		_chunk("Kit", false)
		_solid(_face_centre(room, side, mid.z - 1.1, mid.z + 1.1, 0.0, 2.5, -0.85, 0.0), _face_size(side, mid.z - 1.1, mid.z + 1.1, 0.0, 2.5, -0.85, 0.0))
		_light(_face_point(room, side, mid.z, 1.6, -0.6), Color(0.7, 1.0, 0.85), 0.8, 4.0, false, 0.0, 0.4, LAMP_FADE)
		_house_prop("crt_computer", mid + Vector3(-5.6, 1.05, -5.0), 0.0, {"solid": false, "far": 30.0})
		_house_prop("microscope_c", mid + Vector3(2.6, 1.05, 5.0), 2.1, {"solid": false, "far": 25.0})
		_house_prop("gas_cylinder", mid + Vector3(10.2 * out, 0, 8.2), 0.6, {"far": 35.0})
		_stool(mid + Vector3(-1.2, 0, -3.4), 0.7, true)
		_litter(mid + Vector3(0.6, 0, 2.4), 1.2, 7)
	_blot(Vector3(-10.6, UNDER, -512.6), 1.0, 0.7)
	_smear(Vector3(-10.0, UNDER, -512.2), Vector3(-5.0, UNDER, -510.2), 0.3)
	_tank(Vector3(-14.0, UNDER, -535.8), "B-01", "striker", "curled", 40.0, 0.5, false, 0.15)
	_tank(Vector3(-11.2, UNDER, -535.8), "B-02", "leech", "adrift", 200.0, 0.7, true, 0.1)
	_chunk("Kit", false)
	# --- the cold store: frost over the floor, a light along the cabinets, vessels of nitrogen
	_haze(Vector3(16.0, UNDER + 0.45, -530.0), Vector3(23.4, 0.9, 21.4), 0.09, Color(0.8, 0.92, 1.0))
	_glow_box(Vector3(26.9, UNDER + 0.012, -526.95), Vector3(0.05, 0.012, 10.7), Color("7fd0ff"), 3.0)
	_glow_box(Vector3(11.15, UNDER + 0.012, -539.9), Vector3(7.1, 0.012, 0.05), Color("7fd0ff"), 3.0)
	for spot in [Vector2(18.4, -539.3), Vector2(19.6, -539.6), Vector2(21.0, -539.2), Vector2(5.2, -522.4)]:
		var base := Vector3(spot.x, UNDER, spot.y)
		batch.cylinder(mats["steel"], base, 0.3, 0.3, 0.86, Color("c4c8c4"), 14)
		batch.cylinder(mats["steel"], base + Vector3(0, 0.86, 0), 0.3, 0.12, 0.14, Color("b4b9b4"), 14)
		batch.cylinder(mats["plain"], base + Vector3(0, 1.0, 0), 0.12, 0.12, 0.08, Color("23282b"), 10)
		_round_solid(base, 0.3, 1.0)
	_house_prop("gas_cylinder", Vector3(5.1, UNDER, -520.3), 0.9, {"far": 35.0})
	_stencil("cryo", NORTH, 20.4, 3.0, "-196 °C", 150, Color(0.2, 0.42, 0.62))
	# --- quarantine: paint around the cell
	_hazard(Vector3(-20.6, UNDER + 0.008, -545.45), Vector3(-9.6, UNDER + 0.008, -545.45), Vector3(0.5, 0.016, 0.3), 22)
	_hazard(Vector3(-20.6, UNDER + 0.008, -556.55), Vector3(-9.6, UNDER + 0.008, -556.55), Vector3(0.5, 0.016, 0.3), 22)
	_hazard(Vector3(-20.6, UNDER + 0.008, -556.2), Vector3(-20.6, UNDER + 0.008, -545.8), Vector3(0.3, 0.016, 0.47), 22)
	_stencil("quarantine", NORTH, -16.0, 3.5, "QUARANTÄNE", 150, Color(0.5, 0.12, 0.1))
	# --- the sluice: light that kills, haze, a word on the wall
	var decon: Dictionary = room_of["decon"]
	for side in [WEST, EAST]:
		for high in [0.5, 2.2]:
			_face_glow(decon, side, -500.4, -489.6, high, high + 0.04, -0.06, -0.047, Color("b08cff"), 3.0)
	_stencil("decon", WEST, -495.0, 3.25, "DEKONTAMINATION", 76, Color(0.2, 0.42, 0.44))
	_stencil("decon", EAST, -495.0, 3.25, "SCHLEUSE  B2 · 06", 76, Color(0.2, 0.42, 0.44))
	_haze(Vector3(0, UNDER + 1.4, -495.0), Vector3(7.4, 2.8, 11.4), 0.04, Color(0.8, 0.82, 1.0))

# ---------------------------------------------------------------- the tower hall

## The containment hall: sixty metres square under a ceiling of fourteen. Ranks of the
## house's containment towers (the user's models) stand on either side of a nave that
## runs from the gate to the freight lift; in its middle a clearing with the desk they
## were watched from. Helix grew here what hunts in the facility now: one tower stands
## torn open from inside, and the tracks lead away from it, towards the gate.
const HALL_PLAN := Rect2(-30, -637, 60, 60)
const HALL_TALL := 14.0
## How far the three files of towers stand from the axis of the hall, and where its five
## ranks stand (z). The nave is ten metres wide and the lanes more than four: room enough
## for the Prowler, which does not pass anything narrower than two and a half.
const HALL_FILES := [7.2, 15.6, 24.0]
const HALL_RANKS := [-586.5, -595.0, -603.5, -612.0, -620.5]
## The middle of the clearing, and where the freight lift stands.
const HALL_MIDDLE := Vector3(0, UNDER, -603.5)
const HALL_LIFT := Vector3(0, UNDER, -632.0)
## What stands where: for every rank the three places west of the nave and the three east
## of it, each from the nave outwards. "" is open ground, "units" a pump with its stores.
## (":" and what follows is what the frosted pane high on a tower's front shows: see SIGHT.)
const HALL_RANKS_WEST := [
	["shaft", "cage:adrift", "tank"],
	["cage:reaching", "tank", "units"],
	["", "burst", "cage:curled"],
	["cage:beast", "tank", "tank"],
	["shaft", "cage:empty", "units"]
]
const HALL_RANKS_EAST := [
	["shaft", "cage:curled", "tank"],
	["cage:adrift", "tank", "cage:dark"],
	["", "tank", "units"],
	["cage:broken", "tank", "cage:reaching"],
	["shaft", "cage:beast", "tank"]
]
## The towers by kind: the model, how tall it stands, how far before the middle of its
## footprint its front lies and how high on that front its display sits, what the plate
## on it says, and the boxes one bumps into ([centre, size], its front towards +z).
const TOWERS := {
	"shaft": {
		"model": "tower_shaft", "tall": 11.5, "front": 1.68, "display": 6.3, "letter": "S", "plate": "NÄHRLÖSUNG  ·  HOCHDRUCK",
		"boxes": [[Vector3(0, 0.4, 0), Vector3(5.9, 0.8, 6.0)], [Vector3(0.05, 1.55, 0.22), Vector3(4.9, 1.5, 5.2)], [Vector3(-0.4, 4.0, 0.42), Vector3(3.5, 3.5, 3.6)], [Vector3(-0.42, 8.6, 0.45), Vector3(2.5, 5.8, 2.45)]]
	},
	"cage": {
		"model": "tower_cage", "tall": 6.4, "front": 1.4, "display": 2.75, "letter": "T", "plate": "BRUTTURM  ·  STUFE 4",
		"boxes": [[Vector3(0, 0.8, 0), Vector3(4.1, 1.6, 4.0)], [Vector3(0.02, 4.0, -0.18), Vector3(2.95, 4.8, 3.3)]]
	},
	"tank": {
		"model": "tower_tank", "tall": 5.6, "front": 1.5, "display": 2.55, "letter": "K", "plate": "KRYOSTASE  ·  −80 °C",
		"boxes": [[Vector3(0, 0.7, 0), Vector3(3.9, 1.4, 3.9)], [Vector3(0, 3.5, -0.07), Vector3(3.36, 4.2, 3.15)]]
	},
	"burst": {
		"model": "tower_tank_burst", "tall": 5.6, "front": 1.5, "display": 2.55, "letter": "K", "plate": "PROBE  P-01  ·  PROWLER",
		"boxes": [[Vector3(0, 0.7, 0), Vector3(3.9, 1.4, 3.9)], [Vector3(0, 3.5, -0.07), Vector3(3.36, 4.2, 3.15)]]
	},
	"unit": {
		"model": "tower_unit", "tall": 1.5, "front": 1.2, "display": 0.9, "letter": "P", "plate": "",
		"boxes": [[Vector3(0, 0.75, -0.05), Vector3(3.0, 1.5, 2.3)]]
	}
}
## What a frosted pane shows, by name (the number the programme SIGHT reads).
const SHAPES := {"empty": 0, "adrift": 1, "reaching": 2, "curled": 3, "beast": 4}
## A frosted pane with something behind it. The four corners of a pane carry, as their
## colour, where they are on it (red and green: 0,0 is its upper left corner), what is
## behind it (blue, in eighths: see SHAPES; from 5 on the same shapes in a failing light)
## and a number that makes it differ from the others (alpha). What is behind the glass is
## only ever a blur - except where it touches it.
const SIGHT := """shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float power = 1.0;
uniform vec3 mist : source_color = vec3(0.3, 0.7, 0.58);
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float cloud(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}
// Distance to a limb: a line from a to b, r thick.
float limb(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)) - r;
}
void fragment() {
	vec2 uv = COLOR.rg;
	float kind = floor(COLOR.b * 8.0 + 0.5);
	float failing = step(4.5, kind);
	kind -= failing * 5.0;
	float seed = COLOR.a;
	// A space in which the pane is 0.65 wide and 1 tall, its middle on x = 0. The glass is
	// not even: what is behind it is bent a little, differently on every pane.
	vec2 p = vec2((uv.x - 0.5) * 0.65, uv.y);
	p += 0.022 * (vec2(cloud(uv * 4.6 + seed * 13.0), cloud(uv * 4.6 + 7.3 + seed * 5.0)) - 0.5);
	// Nothing hangs straight.
	float lean = (seed - 0.5) * 0.3;
	p = vec2(p.x * cos(lean) - (p.y - 0.45) * sin(lean), p.x * sin(lean) + (p.y - 0.45) * cos(lean) + 0.45);
	float slow = TIME * 0.31 + seed * 40.0;
	// Now and then whatever it is moves all at once.
	float beat = fract(TIME * (0.05 + 0.04 * seed) + seed * 7.0);
	float jerk = step(0.4, seed) * smoothstep(0.0, 0.012, beat) * (1.0 - smoothstep(0.012, 0.09, beat));
	vec2 sway = vec2(0.014 * sin(slow) + 0.02 * jerk, 0.008 * sin(slow * 0.7 + 1.0));
	float far = 1.0;
	float near = 1.0;
	if (kind > 0.5 && kind < 1.5) {
		// Adrift: it hangs there, head low, arms down.
		vec2 q = p - sway;
		far = min(far, length(q - vec2(0.012, 0.21)) - 0.066);
		far = min(far, limb(q, vec2(-0.095, 0.325), vec2(0.095, 0.325), 0.05));
		far = min(far, limb(q, vec2(0.0, 0.34), vec2(0.0, 0.62), 0.1));
		far = min(far, limb(q, vec2(-0.14, 0.34), vec2(-0.165, 0.6), 0.034));
		far = min(far, limb(q, vec2(-0.165, 0.6), vec2(-0.15, 0.83), 0.028));
		far = min(far, limb(q, vec2(0.14, 0.34), vec2(0.17, 0.6), 0.034));
		far = min(far, limb(q, vec2(0.17, 0.6), vec2(0.16, 0.82), 0.028));
		far = min(far, limb(q, vec2(-0.058, 0.64), vec2(-0.07, 1.1), 0.052));
		far = min(far, limb(q, vec2(0.058, 0.64), vec2(0.075, 1.1), 0.052));
	} else if (kind > 1.5 && kind < 2.5) {
		// Reaching: one hand flat on the glass, the face close behind it.
		vec2 q = p - sway * 0.6;
		far = min(far, length(q - vec2(-0.03, 0.27)) - 0.078);
		far = min(far, limb(q, vec2(-0.13, 0.4), vec2(0.08, 0.4), 0.055));
		far = min(far, limb(q, vec2(-0.03, 0.42), vec2(-0.04, 0.72), 0.108));
		far = min(far, limb(q, vec2(-0.17, 0.42), vec2(-0.2, 0.7), 0.036));
		far = min(far, limb(q, vec2(-0.2, 0.7), vec2(-0.17, 0.94), 0.03));
		far = min(far, limb(q, vec2(0.12, 0.41), vec2(0.21, 0.31), 0.036));
		far = min(far, limb(q, vec2(0.21, 0.31), vec2(0.185, 0.17), 0.03));
		far = min(far, limb(q, vec2(-0.09, 0.74), vec2(-0.1, 1.1), 0.055));
		far = min(far, limb(q, vec2(0.03, 0.74), vec2(0.05, 1.1), 0.055));
		// The hand: on the glass, and sharp.
		vec2 hand = vec2(0.18, 0.115) + sway * 0.25;
		near = min(near, length((p - hand) * vec2(1.0, 0.82)) - 0.034);
		for (int finger = 0; finger < 4; finger++) {
			float turn = (float(finger) - 1.5) * 0.3;
			vec2 tip = hand + vec2(sin(turn), -cos(turn)) * 0.082;
			near = min(near, limb(p, hand + vec2(sin(turn), -cos(turn)) * 0.03, tip, 0.0085));
		}
		near = min(near, limb(p, hand + vec2(-0.028, 0.0), hand + vec2(-0.062, -0.022), 0.0095));
	} else if (kind > 2.5 && kind < 3.5) {
		// Curled up at the bottom of the pane.
		vec2 q = p - sway * 0.4;
		far = min(far, length((q - vec2(0.02, 0.8)) * vec2(1.0, 1.25)) - 0.19);
		far = min(far, length(q - vec2(-0.13, 0.63)) - 0.068);
		far = min(far, limb(q, vec2(0.12, 0.72), vec2(0.2, 0.93), 0.045));
		far = min(far, limb(q, vec2(-0.1, 0.9), vec2(0.1, 0.96), 0.05));
	} else if (kind > 3.5) {
		// Not a man any more: a back too broad, a head too low, arms too long - and claws on the glass.
		vec2 q = p - sway * 0.8;
		far = min(far, length((q - vec2(0.0, 0.5)) * vec2(0.8, 1.0)) - 0.2);
		far = min(far, length(q - vec2(0.05, 0.34)) - 0.062);
		far = min(far, limb(q, vec2(-0.2, 0.38), vec2(0.16, 0.36), 0.07));
		far = min(far, limb(q, vec2(-0.22, 0.4), vec2(-0.3, 0.72), 0.04));
		far = min(far, limb(q, vec2(-0.3, 0.72), vec2(-0.23, 1.02), 0.032));
		far = min(far, limb(q, vec2(0.2, 0.38), vec2(0.27, 0.2), 0.04));
		far = min(far, limb(q, vec2(-0.08, 0.66), vec2(-0.1, 1.1), 0.06));
		far = min(far, limb(q, vec2(0.08, 0.66), vec2(0.1, 1.1), 0.06));
		for (int claw = 0; claw < 3; claw++) {
			float turn = (float(claw) - 1.0) * 0.34 + 0.25;
			vec2 root = vec2(0.275, 0.165) + sway * 0.3;
			near = min(near, limb(p, root, root + vec2(sin(turn), -cos(turn)) * 0.1, 0.0075));
		}
	}
	// The fluid behind the glass: brightest where the lamps of the tower stand, in slow clouds.
	float depth = 0.4 + 0.6 * smoothstep(1.1, 0.0, uv.y) * (1.0 - 0.9 * abs(uv.x - 0.5));
	float veil = cloud(vec2(uv.x * 2.4 + seed * 9.0, uv.y * 3.2 - TIME * 0.035)) * 0.6 + cloud(vec2(uv.x * 6.0 - TIME * 0.02, uv.y * 7.0 + seed * 3.0)) * 0.4;
	vec3 glow = mist * (0.3 + 0.6 * veil) * depth;
	// What is behind it: a soft dark, no outline - only where it touches the glass is it sharp.
	float shade = 1.0 - smoothstep(-0.1, 0.085, far + 0.03 * (veil - 0.5));
	glow *= 1.0 - 0.74 * shade;
	float touch = 1.0 - smoothstep(-0.004, 0.009, near);
	glow *= 1.0 - 0.9 * touch;
	// Rime that grows in from the edges, and water that runs down the pane.
	float rim = min(min(uv.x, 1.0 - uv.x) * 0.65, min(uv.y, 1.0 - uv.y));
	float rime = smoothstep(0.23, 0.0, rim + 0.13 * cloud(uv * vec2(8.0, 12.0) + seed * 20.0) - 0.04) * (0.5 + 0.5 * hash(floor(uv * vec2(80.0, 124.0))));
	float runs = smoothstep(0.93, 1.0, cloud(vec2(uv.x * 40.0 + seed * 11.0, uv.y * 1.6 - TIME * 0.045 * (0.5 + hash(vec2(floor(uv.x * 40.0), seed))))));
	glow = mix(glow, vec3(0.5, 0.64, 0.66) * (0.2 + 0.26 * depth), rime * 0.9);
	glow += vec3(0.5, 0.75, 0.7) * runs * 0.1 * (1.0 - shade);
	float light = mix(1.0, 0.2 + 0.8 * step(0.35, cloud(vec2(TIME * 7.0, seed * 50.0))) * (0.7 + 0.3 * sin(TIME * 31.0)), failing);
	ALBEDO = glow * power * light * 0.92;
}
"""
## The mist over the floor of the hall: thick at the ankles, gone at the chest, drifting.
const GROUND_MIST := """shader_type fog;
uniform sampler3D wisps : repeat_enable, filter_linear;
uniform float density = 0.5;
uniform float floor_y = -9.6;
uniform float deep = 1.5;
uniform vec3 tint : source_color = vec3(0.62, 0.72, 0.82);
void fog() {
	float high = clamp(1.0 - (WORLD_POSITION.y - floor_y) / deep, 0.0, 1.0);
	vec3 at = WORLD_POSITION * vec3(0.05, 0.16, 0.05) + vec3(TIME * 0.011, TIME * 0.004, TIME * 0.007);
	float wisp = texture(wisps, at).r * 0.65 + texture(wisps, at * 2.7 + vec3(0.37, TIME * 0.006, 0.11)).r * 0.35;
	DENSITY = density * high * high * smoothstep(0.3, 0.72, wisp);
	ALBEDO = tint;
}
"""

## The surfaces of the towers as the hall wants them: [kind][dead] -> what a mesh of that
## kind wears. Their displays and lamps glow more than they came (a dead one's are out).
var tower_looks: Dictionary = {}
## What moves in the hall (a HiveHall): the beacons of the lift.
const HALL_SCRIPT := preload("res://scripts/hive_hall.gd")
var hall_life: Node3D
## How many towers stand in the hall, by kind (for the checks).
var tower_count: Dictionary = {}
## The screens of the terminals in the walls (a HiveTerminal).
const TERMINAL_SCRIPT := preload("res://scripts/hive_terminal.gd")
var terminals: Node3D
## Where the terminals are: [room, side, where along that wall, loop].
var terminal_places: Array = []
## While true, a wall is built into nothing (see _build_side).
var wall_ghost := false

func _lay_hall() -> void:
	# (The screens of the terminals belong to no zone: one film may be seen in several.)
	terminals = TERMINAL_SCRIPT.new()
	add_child(terminals)
	_own_dice(71011)
	_begin_zone("hall", "deep", ["research"])
	area = "hall"
	_room("containment", deep, HALL_PLAN, HALL_TALL, "bighall", {"lamps": "none", "look": {
		"dress": "concrete", "floor": ["darkfloor", Color(0.44, 0.46, 0.5)], "ceiling": ["beton", Color(0.2, 0.2, 0.22)], "core": ["formwork", Color(0.46, 0.47, 0.5)], "stripe": GUIDE.hall
	}})
	_door("cross", "containment", 0.0, 5.0, {"kind": "gate", "area": "hall", "name": "gate_hall", "height": 3.6})
	_chunk("Kit", false)
	var hall: Dictionary = room_of["containment"]
	mats["sight"] = _programme(SIGHT)
	lone_glows.append(mats["sight"])
	# The fluid of the tanks where it has been trodden about: the same glow, much fainter.
	var faint := (mats["wet"] as ShaderMaterial).duplicate() as ShaderMaterial
	faint.set_shader_parameter("low", UNDER + TANK_LOW)
	faint.set_shader_parameter("power", 0.36)
	mats["tracks"] = faint
	lone_glows.append(faint)
	hall_life = HALL_SCRIPT.new()
	add_child(hall_life)
	_hall_frame(hall)
	_hall_towers()
	_hall_clearing()
	_hall_lift(hall)
	_hall_light()
	_hall_floor()
	_hall_air()
	# Inside the gate: the plan of the Hive, the name of the place, stores nobody fetched.
	_display(Vector3(-5.2, UNDER, -580.4), 0.0, 2.6, "hall", "stele")
	_wall_sign("EINDÄMMUNGSHALLE", _face_point(hall, SOUTH, 0.0, 6.2, -0.05), 56, Color("cfe6ff"), PI)
	_stencil("containment", SOUTH, -15.0, 3.4, "E-01", 220, Color(0.5, 0.12, 0.1))
	_stencil("containment", SOUTH, 15.5, 3.1, "BIOGEFAHR  ·  STUFE  4", 110, Color(0.5, 0.12, 0.1))
	for spot: Vector3 in [Vector3(-13.5, UNDER, -580.2), Vector3(12.6, UNDER, -579.8), Vector3(22.0, UNDER, -580.6), Vector3(-26.4, UNDER, -629.5), Vector3(13.4, UNDER, -628.6)]:
		_stores(spot, 3)
	_pallet(Vector3(-21.5, UNDER, -580.0), 0.2)
	_pallet(Vector3(24.6, UNDER, -629.6), -0.3, -1, 1.5)
	if "--hive-figures" in OS.get_cmdline_user_args():
		_hall_figures()
	_shared_dice()
	_end_zone()

## A material drawn by a programme of its own.
func _programme(code: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

## The bones of the hall: pilasters and beams at every rank, a girder along either side of
## the nave, a service gallery along both side walls and a bridge between them before the
## lift (nobody gets up there), pipes along the walls.
func _hall_frame(hall: Dictionary) -> void:
	var steel := Color("1c2023")
	var concrete := Color(0.5, 0.5, 0.52)
	var top := UNDER + HALL_TALL
	for z: float in HALL_RANKS:
		_part("plate", Vector3(0, top - 0.4, z), Vector3(59.3, 1.0, 0.5), steel)
		for side: int in [WEST, EAST]:
			_face_box(hall, side, "formwork", z - 0.5, z + 0.5, -0.1, HALL_TALL + 0.1, -0.55, 0.1, concrete)
			_hazard(_face_point(hall, side, z, 0.15, -0.556), _face_point(hall, side, z, 1.35, -0.556), Vector3(0.012, 0.3, 1.0), 4)
			_face_glow(hall, side, z - 0.1, z + 0.1, 4.0, 4.5, -0.562, -0.55, Color("ff3a2a"), 3.2)
	for x: float in [-5.4, 5.4]:
		_part("plate", Vector3(x, top - 0.25, HALL_PLAN.get_center().y), Vector3(0.4, 0.7, 59.3), steel)
	# The gallery, at the height of the towers' roofs.
	var deck_y := 7.6
	for side: int in [WEST, EAST]:
		_face_box(hall, side, "tread", -635.6, -578.4, deck_y - 0.12, deck_y, -1.9, 0.05, Color(0.34, 0.36, 0.38))
		_face_box(hall, side, "plate", -635.6, -578.4, deck_y - 0.3, deck_y - 0.12, -1.86, -1.74, steel)
		_face_box(hall, side, "plate", -635.6, -578.4, deck_y + 1.0, deck_y + 1.05, -1.88, -1.83, steel)
		_face_box(hall, side, "plate", -635.6, -578.4, deck_y + 0.5, deck_y + 0.535, -1.875, -1.84, steel)
		for i in range(21):
			var z := -635.4 + i * 2.84
			_face_box(hall, side, "plate", z - 0.025, z + 0.025, deck_y, deck_y + 1.0, -1.88, -1.83, steel)
		for z: float in HALL_RANKS:
			_face_box(hall, side, "plate", z - 0.08, z + 0.08, deck_y - 0.75, deck_y - 0.12, -1.8, -0.5, steel)
		# Pipes and a tray of cables along the wall under it, and a thicker main over it.
		for run: Array in [[6.7, 0.11, Color("4d5357")], [6.35, 0.07, Color("6d4a2c")], [6.05, 0.05, Color("3a3f42")]]:
			_pipe(_face_point(hall, side, -635.9, float(run[0]), -0.75), _face_point(hall, side, -578.1, float(run[0]), -0.75), float(run[1]), run[2], 8, "steel")
		_pipe(_face_point(hall, side, -635.9, 10.6, -0.5), _face_point(hall, side, -578.1, 10.6, -0.5), 0.2, Color("31373b"), 10, "steel")
	# The bridge between the two galleries, before the lift.
	var across := -625.6
	_part("tread", Vector3(0, UNDER + deck_y - 0.06, across), Vector3(55.8, 0.12, 1.5), Color(0.34, 0.36, 0.38))
	for edge: float in [-1.0, 1.0]:
		_part("plate", Vector3(0, UNDER + deck_y - 0.21, across + edge * 0.69), Vector3(55.8, 0.18, 0.12), steel)
		_part("plate", Vector3(0, UNDER + deck_y + 1.02, across + edge * 0.72), Vector3(55.8, 0.05, 0.05), steel)
		_part("plate", Vector3(0, UNDER + deck_y + 0.52, across + edge * 0.72), Vector3(55.8, 0.035, 0.035), steel)
		for i in range(12):
			var x := -27.5 + i * 5.0
			_part("plate", Vector3(x, UNDER + deck_y + 0.5, across + edge * 0.72), Vector3(0.05, 1.0, 0.05), steel)
			_part("plate", Vector3(x, UNDER + (deck_y + 1.0 + HALL_TALL) * 0.5, across + edge * 0.72), Vector3(0.045, HALL_TALL - deck_y - 0.9, 0.045), steel)
	# Doors to the stores in both side walls, shut for good.
	for side: int in [WEST, EAST]:
		if _house_prop("steel_door", _face_point(hall, side, -590.75, 0.0, -0.56), _model_yaw(side), {"far": 70.0}) != null:
			_face_glow(hall, side, -591.05, -590.45, 2.5, 2.56, -0.2, -0.17, Color("ff3a2a"), 3.0)
			_stencil("containment", side, -590.75, 3.5, "LAGER  U3", 96, Color(0.5, 0.12, 0.1))
		_stencil("containment", side, -607.75, 3.3, "TÜRME  NICHT  ÖFFNEN", 100, Color(0.5, 0.12, 0.1))
		_stencil("containment", side, -616.25, 4.6, "KRYOGENE  GASE", 120, Color(0.2, 0.42, 0.62))

## Every tower of the hall, and what stands with the pumps.
func _hall_towers() -> void:
	var number := 0
	for rank in range(HALL_RANKS.size()):
		for way: float in [-1.0, 1.0]:
			var row: Array = HALL_RANKS_WEST[rank] if way < 0.0 else HALL_RANKS_EAST[rank]
			for file in range(HALL_FILES.size()):
				var what := str(row[file])
				if what == "":
					continue
				var kind := what.get_slice(":", 0)
				var pos := Vector3(way * float(HALL_FILES[file]), UNDER, float(HALL_RANKS[rank]))
				# Everything looks at the nave.
				var yaw := -way * PI / 2
				if kind == "units":
					_hall_pump(pos, yaw, way)
					continue
				number += 1
				if kind == "shaft":
					# The four tall ones stand a little nearer to the nave and frame the gate and the lift.
					pos += Vector3(-way * 0.2, 0, 0.6 if rank == 0 else -0.6)
				var options := {"tag": "%s-%02d" % [str(TOWERS[kind].letter), number]}
				if what.contains(":"):
					options["window"] = what.get_slice(":", 1)
				if kind == "tank":
					options["frost"] = true
				# (One in three has lost its desk, or never had one.)
				if kind != "shaft" and (rank * 3 + file + (0 if way < 0.0 else 1)) % 3 != 1:
					options["desk"] = true
				_tower(kind, pos, yaw, options)

## The surface a mesh of a tower wears: the model's own, glowing as the hall wants it. A
## dead tower's displays and lamps are out. (The torn tower has no pictures of its own:
## its skin is the intact tank's.)
func _tower_look(kind: String, own: Material, dead: bool) -> Material:
	var key := "%s %s" % [kind, str(dead)]
	if tower_looks.has(key):
		return tower_looks[key]
	var source := own
	if kind == "burst":
		source = null
		var whole := load("res://assets/hive/user/tower_tank.glb") as PackedScene
		if whole != null:
			var probe := whole.instantiate()
			for part in probe.find_children("*", "MeshInstance3D", true, false):
				source = (part as MeshInstance3D).mesh.surface_get_material(0)
			probe.free()
	var look: Material = source
	if source is BaseMaterial3D:
		var copy := source.duplicate() as BaseMaterial3D
		copy.emission_enabled = not dead
		copy.emission_energy_multiplier = 3.4
		look = copy
	tower_looks[key] = look
	return look

## One of the towers on the floor at `pos`, its front (displays) looking along `yaw` (0
## looks south). Options: tag (its number: on the plate on its front and on the floor
## before it), window (what the frosted pane high on its front shows: a name of SHAPES,
## "dark" for one whose light is failing, "broken" for one that has burst), dead (nothing
## on it glows any more), frost (rime and cold air around its foot), desk (a desk that
## watches it stands before it).
func _tower(kind: String, pos: Vector3, yaw: float, options: Dictionary = {}) -> void:
	var data: Dictionary = TOWERS[kind]
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	var tall := float(data.tall)
	var front := float(data.front)
	var dead := bool(options.get("dead", false)) or str(options.get("window", "")) == "broken"
	tower_count[kind] = int(tower_count.get(kind, 0)) + 1
	var holder := _house_prop(str(data.model), pos, yaw, {"solid": false, "far": 95.0, "shadows": true})
	if holder == null:
		# (Without the model: steel of its size.)
		for box: Array in data.boxes:
			_placed(frame, "plate", box[0], box[1], Color("23282b"))
	else:
		for part in holder.find_children("*", "MeshInstance3D", true, false):
			var piece := part as MeshInstance3D
			for surface in range(piece.mesh.get_surface_count()):
				var own := piece.mesh.surface_get_material(surface)
				if own != null and not str(own.resource_name).ends_with("_inside"):
					piece.set_surface_override_material(surface, _tower_look(kind, own, dead))
	for box: Array in data.boxes:
		_solid(frame * (box[0] as Vector3), box[1], true, yaw)
	if kind == "unit":
		if not dead:
			_light(frame * Vector3(1.9, 1.0, 0.3), Color("7fe8dc"), 0.5, 3.4, false, 0.05, 0.5, LAMP_FADE + 6.0)
		return
	# Its light: the cold of its displays, and the amber of the lamps at its foot.
	if not dead:
		_light(frame * Vector3(0.1, float(data.display) + 0.1, front + 1.0), Color("7fe8dc"), 0.95, 5.6, false, 0.08, 0.6, LAMP_FADE + 10.0)
		_light(frame * Vector3(0.0, 0.9, front + 1.5), Color("ffa64d"), 0.55, 4.2, false, 0.0, 0.5, LAMP_FADE + 4.0)
	# Pipes and a bundle of cables from its roof up into the ceiling.
	var axis := Vector3(-0.42, 0, 0.45) if kind == "shaft" else Vector3(0, 0, -0.15)
	var roof := HALL_TALL + 0.05
	_pipe(frame * (axis + Vector3(-0.45, tall - 0.15, -0.3)), frame * (axis + Vector3(-0.45, roof, -0.3)), 0.16, Color("2b3034"), 8, "steel")
	_pipe(frame * (axis + Vector3(0.4, tall - 0.15, -0.5)), frame * (axis + Vector3(0.4, roof, -0.5)), 0.09, Color("3d2a20"), 6, "steel")
	_pipe(frame * (axis + Vector3(0.1, tall - 0.15, 0.45)), frame * (axis + Vector3(0.1, roof, 0.45)), 0.05, Color("14171a"), 6, "plain")
	batch.cylinder(mats["steel"], frame * (axis + Vector3(-0.45, tall + 0.9, -0.3)), 0.24, 0.24, 0.16, Color("1c2023"), 10)
	# Its number: on a plate on its front, and on the floor before it.
	var tag := str(options.get("tag", ""))
	if tag != "":
		var half := (data.boxes[0][1] as Vector3).z * 0.5
		_floor_text(tag, frame * Vector3(0, 0, half + 1.5), 100, Color(0.72, 0.58, 0.16), yaw)
		var plate_at := Vector3(-0.82, 2.05, front + 0.03) if kind != "shaft" else Vector3(-1.3, 2.75, 2.3)
		_placed(frame, "plate", plate_at, Vector3(0.9, 0.42, 0.03), Color("0d0f10"))
		_placed(frame, "plain", plate_at + Vector3(0, 0.17, 0.006), Vector3(0.88, 0.05, 0.03), Color("a8322c") if kind == "burst" else Color("c9a227"))
		var first := _wall_sign(tag, frame * (plate_at + Vector3(0, 0.04, 0.02)), 30, Color(0.88, 0.9, 0.92), yaw)
		first.name = "TowerTag"
		_wall_sign(str(data.plate), frame * (plate_at + Vector3(0, -0.12, 0.02)), 11, Color(0.74, 0.77, 0.8), yaw)
	# The frosted pane high on its front.
	var window := str(options.get("window", ""))
	if window == "broken":
		_broken_sight(frame, Vector3(0.02, 4.5, front + 0.02), Vector2(1.0, 1.55))
	elif window != "":
		var failing := window == "dark"
		_sight(frame, Vector3(0.02, 4.5, front + 0.02), Vector2(1.0, 1.55), int(SHAPES.get(window, 1)) + (5 if failing else 0))
		_light(frame * Vector3(0.02, 4.4, front + 1.3), Color("6fe0b4"), 0.25 if failing else 0.55, 4.6, false, 0.5 if failing else 0.1, 0.6, LAMP_FADE + 10.0)
	if bool(options.get("frost", false)):
		_frost(frame, (data.boxes[0][1] as Vector3).x * 0.5)
	if bool(options.get("desk", false)):
		_watch_desk(frame * Vector3(1.75, 0, (data.boxes[0][1] as Vector3).z * 0.5 + 0.9), yaw, frame * Vector3(1.2, 0.3, (data.boxes[0][1] as Vector3).z * 0.5 - 0.1), dead)
	# The torn tower: no light of its own but what is left of its fluid.
	if kind == "burst":
		_light(frame * Vector3(0.3, 2.6, front + 0.4), Color(0.42, 1.0, 0.5), 0.9, 4.5, false, 0.35, 0.8, LAMP_FADE + 10.0)

## A frosted pane on a tower, in the frame of the tower: its middle at `at`, `size` metres,
## seen from +z. `shape` is what is behind it (see SIGHT).
func _sight(frame: Transform3D, at: Vector3, size: Vector2, shape: int) -> void:
	var steel := Color("14171a")
	var half := size * 0.5
	_placed(frame, "plate", at + Vector3(0, 0, 0.02), Vector3(size.x + 0.26, size.y + 0.26, 0.1), steel)
	_placed(frame, "plain", at + Vector3(0, 0, 0.074), Vector3(size.x + 0.04, size.y + 0.04, 0.008), Color("050607"))
	for edge: float in [-1.0, 1.0]:
		_placed(frame, "plate", at + Vector3(edge * (half.x + 0.07), 0, 0.11), Vector3(0.1, size.y + 0.24, 0.1), steel)
		_placed(frame, "plate", at + Vector3(0, edge * (half.y + 0.07), 0.11), Vector3(size.x + 0.04, 0.1, 0.1), steel)
		for k in range(3):
			_placed(frame, "steel", at + Vector3(edge * (half.x + 0.07), (k - 1) * size.y * 0.36, 0.165), Vector3(0.05, 0.05, 0.02), Color("3a4044"))
	var plane := frame * Transform3D(Basis.IDENTITY, at + Vector3(0, 0, 0.086))
	var number := random.randf()
	var code := shape / 8.0
	batch.quad_tinted(mats["sight"], plane * Vector3(-half.x, -half.y, 0), plane * Vector3(half.x, -half.y, 0), plane * Vector3(half.x, half.y, 0), plane * Vector3(-half.x, half.y, 0), [Color(0, 1, code, number), Color(1, 1, code, number), Color(1, 0, code, number), Color(0, 0, code, number)])

## The same pane, burst from inside: teeth of glass in the frame, the dark behind them,
## what ran out of it on the floor.
func _broken_sight(frame: Transform3D, at: Vector3, size: Vector2) -> void:
	var steel := Color("14171a")
	var half := size * 0.5
	_placed(frame, "plate", at + Vector3(0, 0, 0.02), Vector3(size.x + 0.26, size.y + 0.26, 0.1), steel)
	_placed(frame, "plain", at + Vector3(0, 0, 0.074), Vector3(size.x + 0.04, size.y + 0.04, 0.008), Color("020303"))
	for edge: float in [-1.0, 1.0]:
		_placed(frame, "plate", at + Vector3(edge * (half.x + 0.07), 0, 0.11), Vector3(0.1, size.y + 0.24, 0.1), steel, Vector3(0, 0, edge * 2.0))
		_placed(frame, "plate", at + Vector3(0, edge * (half.y + 0.07), 0.11), Vector3(size.x + 0.04, 0.1, 0.1), steel)
	var kept := batch
	_chunk("Glass", false)
	var plane := frame * Transform3D(Basis.IDENTITY, at + Vector3(0, 0, 0.1))
	var teeth := 22
	for i in range(teeth):
		# Around the frame: the foot of a tooth on its edge, its point towards the middle.
		var t := float(i) / teeth * 4.0
		var side := int(t)
		var along := (t - side) * 2.0 - 1.0
		var foot := Vector3(along * half.x, half.y, 0) if side == 0 else (Vector3(half.x, -along * half.y, 0) if side == 1 else (Vector3(-along * half.x, -half.y, 0) if side == 2 else Vector3(-half.x, along * half.y, 0)))
		var inward := -foot.normalized()
		var wide := random.randf_range(0.05, 0.13)
		var long := random.randf_range(0.08, 0.5 if side == 2 else 0.3)
		var across := Vector3(-inward.y, inward.x, 0)
		batch.triangle(mats["shard"], plane * (foot - across * wide), plane * (foot + across * wide), plane * (foot + inward * long + Vector3(0, 0, random.randf_range(0.0, 0.07))))
	batch = kept
	# What ran out of it.
	var low := frame * Vector3(at.x, 0, at.z + 0.9)
	_blot(low, 0.9, 0.6, Color(0.05, 0.16, 0.09, 0.7), frame.basis.get_euler().y)

## Rime on the floor around the foot of a tower.
func _frost(frame: Transform3D, half: float) -> void:
	var turn := frame.basis.get_euler().y
	for i in range(7):
		var angle := random.randf() * TAU
		var far := half + random.randf_range(-0.3, 0.7)
		_blot(frame * Vector3(cos(angle) * far, 0, sin(angle) * far), random.randf_range(0.4, 1.0), random.randf_range(0.3, 0.6), Color(0.72, 0.84, 0.9, random.randf_range(0.05, 0.12)), turn + angle)

## A desk that watches a tower: a slanted screen and lamps on a steel foot, a hose to the
## tower's foot. Its screen looks along `face` (as the front of a model does), at whoever
## stands before it.
func _watch_desk(pos: Vector3, face: float, hose_to: Vector3, dead: bool = false) -> void:
	var frame := Transform3D(Basis(Vector3.UP, face), pos)
	_placed(frame, "steel", Vector3(0, 0.5, 0), Vector3(0.8, 1.0, 0.44), Color("2a3034"))
	_placed(frame, "steel", Vector3(0, 1.06, 0.0), Vector3(0.84, 0.12, 0.48), Color("3f464b"))
	_placed(frame, "plain", Vector3(0, 1.2215, 0.0102), Vector3(0.68, 0.42, 0.03), Color("0c0e0f"), Vector3(-62, 0, 0))
	if not dead:
		_screen(frame, Vector3(0, 1.24, 0.02), Vector2(0.62, 0.36), [1, 9, 2, 1][random.randi() % 4], random.randf(), 62.0)
	for k in range(4):
		_led(frame * Vector3(-0.27 + k * 0.18, 0.84, 0.226), Vector3(0.05, 0.05, 0.012), [Color("5ee07a"), Color("ffb347"), Color("ff3a2a"), Color("5ee07a")][k], 3.0, 0.1 if dead else [1.0, 0.7, 0.4, 0.3][k], frame.basis)
	_solid(pos + Vector3(0, 0.55, 0), Vector3(0.84, 1.1, 0.5), true, face)
	_hose(pos + Vector3(0, 0.07, 0) + frame.basis * Vector3(0.2, 0, -0.3), hose_to, 0.045, Color("121416"), 0.0, frame.basis * Vector3(0.5, 0, 0), 6)

## A pump of the hall with what belongs to it: the unit, a desk, stores, thick hoses to
## the towers on either side of it. (`way` is the side of the hall: -1 west.)
func _hall_pump(pos: Vector3, yaw: float, way: float) -> void:
	_tower("unit", pos + Vector3(way * 0.5, 0, 0.9), yaw)
	_tower("unit", pos + Vector3(way * 0.9, 0, -2.1), yaw + PI / 2)
	_stores(pos + Vector3(-way * 1.7, 0, -1.6), 3)
	_watch_desk(pos + Vector3(-way * 1.6, 0, 2.0), yaw, pos + Vector3(way * 0.2, 0.3, 1.2))
	for target: float in [-8.5, 8.5]:
		_floor_hose(pos + Vector3(-way * 0.75, 0, 0.9 + signf(target) * 0.9), pos + Vector3(-way * 0.3, 0, target * 0.76), 0.13, Vector3(-way * 1.3, 0, 0))

## A thick hose that lies on a floor from one spot to another, bent aside by `bow`.
func _floor_hose(from: Vector3, to: Vector3, radius: float, bow: Vector3, tint: Color = Color("101214")) -> void:
	var up := Vector3(0, radius, 0)
	_hose(from + up, to + up, radius, tint, 0.0, bow, 9)
	for end: Vector3 in [from, to]:
		batch.cylinder(mats["steel"], end + Vector3(0, 0.0, 0), radius + 0.05, radius + 0.05, radius * 2.0 + 0.04, Color("2a2f33"), 8)

## The clearing in the middle of the hall: the desk the towers were watched from, with the
## wall of screens it looks at; the tower that is torn open, and what came out of it.
func _hall_clearing() -> void:
	var steel := Color("16191b")
	# --- the watch: a wall with the great screen on it, a long desk before it
	var wall_x := 12.9
	var mid := HALL_MIDDLE.z
	for z: float in [mid - 2.2, mid + 2.2]:
		_part("plate", Vector3(wall_x + 0.12, UNDER + 2.0, z), Vector3(0.16, 4.0, 0.16), steel)
		_solid(Vector3(wall_x + 0.12, UNDER + 2.0, z), Vector3(0.2, 4.0, 0.2))
	_part("plate", Vector3(wall_x + 0.1, UNDER + 2.62, mid), Vector3(0.1, 2.5, 4.3), Color("0b0d0e"))
	_part("plate", Vector3(wall_x + 0.12, UNDER + 4.0, mid), Vector3(0.2, 0.14, 4.7), steel)
	_part("plate", Vector3(wall_x + 0.12, UNDER + 1.3, mid), Vector3(0.2, 0.14, 4.7), steel)
	var great: MeshInstance3D = terminals.call("screen", "specimen", Vector2(3.6, 2.025))
	great.transform = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(wall_x + 0.04, UNDER + 2.72, mid))
	add_child(great)
	terminal_places.append(["containment", -1, mid, "specimen"])
	_glow_box(Vector3(wall_x + 0.042, UNDER + 1.56, mid), Vector3(0.012, 0.03, 3.4), Color("59d8e6"), 2.4)
	_wall_sign("PROBENÜBERWACHUNG  ·  HALLE  E-01", Vector3(wall_x + 0.012, UNDER + 4.0, mid), 18, Color(0.75, 0.8, 0.84), -PI / 2)
	_light(Vector3(wall_x - 1.6, UNDER + 2.4, mid), Color("6fd0e2"), 1.1, 6.5, false, 0.03, 0.4, LAMP_FADE + 10.0)
	# The desk: a slanted board of screens over a steel foot, open towards the middle of the hall.
	var desk_x := 10.5
	_part("steel", Vector3(desk_x, UNDER + 0.4, mid), Vector3(0.7, 0.8, 4.4), Color("2f3539"))
	_part("plain", Vector3(desk_x, UNDER + 0.05, mid), Vector3(0.74, 0.1, 4.44), Color("0d0f10"))
	_part("steel", Vector3(desk_x, UNDER + 0.83, mid), Vector3(0.78, 0.06, 4.48), Color("454c51"))
	_part("steel", Vector3(desk_x + 0.26, UNDER + 1.1, mid), Vector3(0.22, 0.5, 4.4), Color("272c30"))
	for i in range(5):
		var z := mid - 1.76 + i * 0.88
		_screen(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(desk_x + 0.144, UNDER + 1.1, z)), Vector3.ZERO, Vector2(0.7, 0.4), [9, 1, 2, 1, 3][i], 0.11 + i * 0.17)
		for k in range(4):
			_led(Vector3(desk_x - 0.1, UNDER + 0.866, z - 0.24 + k * 0.16), Vector3(0.05, 0.012, 0.05), [Color("5ee07a"), Color("ffb347"), Color("5ee07a"), Color("ff3a2a")][k], 3.0, [1.0, 0.7, 1.0, 0.4][k])
	_solid(Vector3(desk_x + 0.02, UNDER + 0.68, mid), Vector3(0.82, 1.36, 4.5))
	_lab_chair(Vector3(9.5, UNDER, mid - 1.2), PI / 2 + 0.22)
	_lab_chair(Vector3(9.2, UNDER, mid + 1.5), 2.3, true)
	_litter(Vector3(9.0, UNDER, mid + 0.4), 1.6, 9)
	_floor_text("LEITSTAND", Vector3(8.2, UNDER, mid), 90, Color(0.72, 0.58, 0.16), -PI / 2)
	# --- pumps at two corners of the clearing: something to stand behind
	_tower("unit", Vector3(-8.2, UNDER, mid + 4.6), PI)
	_tower("unit", Vector3(6.4, UNDER, mid - 4.4), 0.0)
	# --- the torn tower stands at the west side of the clearing and looks into it
	var hole := Vector3(-13.4, UNDER, mid - 0.3)
	_chunk("Glass", false)
	for i in range(26):
		var angle := random.randf_range(-1.2, 1.2)
		var at := hole + Vector3(cos(angle), 0, sin(angle)) * random.randf_range(0.2, 3.4) + Vector3(0, 0.01, 0)
		var turn := Basis(Vector3.UP, random.randf() * TAU)
		var size := random.randf_range(0.05, 0.16)
		batch.triangle(mats["shard"], at + turn * Vector3(-size, 0, 0), at + turn * Vector3(size * 0.6, 0, -size * 0.5), at + turn * Vector3(size * 0.2, random.randf_range(0.0, 0.04), size))
	# What is left of its fluid, and where that ran.
	for pool: Array in [[Vector3(0.9, 0, 0.2), 1.1], [Vector3(2.3, 0, -0.5), 0.7], [Vector3(1.7, 0, 1.2), 0.55], [Vector3(3.3, 0, 0.5), 0.4], [Vector3(0.4, 0, -1.3), 0.45]]:
		batch.cylinder(mats["wet"], hole + (pool[0] as Vector3) + Vector3(0, 0.005, 0), float(pool[1]), float(pool[1]), 0.003, Color.WHITE, 20)
	_chunk("Kit", false)
	# Steel it threw out, hoses it tore off.
	for piece: Array in [[Vector3(1.6, 0.05, -1.4), Vector3(1.1, 0.06, 0.5), 24.0], [Vector3(2.9, 0.04, 1.3), Vector3(0.8, 0.05, 0.36), -51.0], [Vector3(4.2, 0.04, -0.2), Vector3(0.5, 0.05, 0.3), 12.0]]:
		_part("plate", hole + (piece[0] as Vector3), piece[1], Color("191c1e"), Vector3(4.0, float(piece[2]), 3.0))
	_hose(hole + Vector3(-0.5, 3.4, 0.9), hole + Vector3(0.8, 0.12, 1.9), 0.09, Color("101214"), 0.4, Vector3(0.5, 0, 0.3), 8)
	_hose(hole + Vector3(-0.5, 2.2, -1.0), hole + Vector3(1.5, 0.1, -2.2), 0.07, Color("101214"), 0.3, Vector3(0.2, 0, -0.4), 7)
	_haze(hole + Vector3(0.6, 0.8, 0), Vector3(6.0, 1.6, 6.0), 0.16, Color(0.6, 0.95, 0.72), true)
	# The tracks: out of the tower, across the clearing and down the nave to the gate.
	_chunk("Glass", false)
	_paw_tracks([hole + Vector3(0.6, 0, 0.2), Vector3(-7.0, UNDER, mid + 1.6), Vector3(-2.2, UNDER, mid + 6.5), Vector3(-0.6, UNDER, -588.5), Vector3(0.8, UNDER, -583.0)])
	_chunk("Kit", false)
	_smear(hole + Vector3(0.8, 0, 0.1), hole + Vector3(4.6, 0, 1.0), 0.5)

## The tracks of something four-legged and heavy, in the fluid of a tank, from point to
## point: pads with claws before them, in pairs, fainter with every stride. (They are
## drawn in the fluid's own material and glow like it; the batch is the caller's.)
func _paw_tracks(route: Array) -> void:
	var strides := 0.0
	var whole := 0.0
	for i in range(1, route.size()):
		whole += (route[i] as Vector3).distance_to(route[i - 1])
	var done := 0.0
	for i in range(1, route.size()):
		var from: Vector3 = route[i - 1]
		var to: Vector3 = route[i]
		var heading := (to - from).normalized()
		var across := heading.cross(Vector3.UP)
		var turn := Basis(Vector3.UP, atan2(heading.x, heading.z))
		var leg := from.distance_to(to)
		while strides < leg:
			var fade := 1.0 - 0.8 * (done + strides) / whole
			var at := from + heading * strides
			# Hind feet land where the fore feet were: two pairs to a stride.
			for pair: Array in [[0.0, 0.42], [0.95, 0.34]]:
				for side: float in [-1.0, 1.0]:
					var spot := at + heading * (float(pair[0]) + side * 0.12 + random.randf_range(-0.12, 0.12)) + across * (side * float(pair[1]) + random.randf_range(-0.06, 0.06)) + Vector3(0, 0.005, 0)
					var skew := turn * Basis(Vector3.UP, random.randf_range(-0.3, 0.3))
					batch.ellipsoid(mats["tracks"], spot, Vector3(random.randf_range(0.09, 0.13), 0.002, random.randf_range(0.11, 0.17)) * fade, Color.WHITE, skew, 8, 3)
					for claw in range(4):
						var out := (claw - 1.5) * 0.06
						batch.ellipsoid(mats["tracks"], spot + skew * Vector3(out, 0, 0.2 - absf(out) * 0.35) * fade, Vector3(0.02, 0.002, random.randf_range(0.04, 0.09)) * fade, Color.WHITE, skew * Basis(Vector3.UP, -out * 4.0), 6, 3)
					# What dripped off it between two steps.
					if random.randf() < 0.5:
						batch.ellipsoid(mats["tracks"], spot - heading * random.randf_range(0.3, 0.9) + across * random.randf_range(-0.15, 0.15), Vector3(random.randf_range(0.02, 0.05), 0.002, random.randf_range(0.03, 0.12)) * fade, Color.WHITE, skew, 6, 3)
			strides += 2.5
		strides -= leg
		done += leg

## The freight lift at the far end: a platform in a frame under two beacons that turn, the
## shaft doors behind it, a row of early tanks on either side, and the terminal that shows
## how deep it goes.
func _hall_lift(hall: Dictionary) -> void:
	var lift := HALL_LIFT
	_part("tread", lift + Vector3(0, 0.03, 0), Vector3(6.0, 0.06, 6.0), Color(0.4, 0.42, 0.44))
	_hazard(lift + Vector3(-3.0, 0.065, 3.0), lift + Vector3(3.0, 0.065, 3.0), Vector3(0.5, 0.01, 0.3), 12)
	_hazard(Vector3(-6.0, UNDER + 0.008, lift.z + 4.4), Vector3(6.0, UNDER + 0.008, lift.z + 4.4), Vector3(0.5, 0.016, 0.3), 24)
	for corner: Vector3 in [Vector3(-3.1, 0, -3.1), Vector3(3.1, 0, -3.1), Vector3(-3.1, 0, 3.1), Vector3(3.1, 0, 3.1)]:
		_part("plate", lift + corner + Vector3(0, 3.0, 0), Vector3(0.3, 6.0, 0.3), Color("c9a227"))
		# (A post: the rule of small things says whether it is solid - it is not.)
		_solid(lift + corner + Vector3(0, 3.0, 0), Vector3(0.3, 6.0, 0.3), false)
	_part("plate", lift + Vector3(0, 6.1, 0), Vector3(6.62, 0.3, 6.62), Color("1c2023"))
	# The doors of the shaft in the wall behind it, with their stripes.
	_face_box(hall, NORTH, "shutter", -2.9, 2.9, 0.0, 5.4, -0.09, 0.03, Color(0.36, 0.38, 0.4))
	_hazard(_face_point(hall, NORTH, -2.9, 0.4, -0.1), _face_point(hall, NORTH, 2.9, 0.4, -0.1), Vector3(0.48, 0.5, 0.012), 12)
	_face_box(hall, NORTH, "plate", -0.04, 0.04, 0.0, 5.4, -0.12, -0.09, Color("15181a"))
	for x: float in [-2.6, 2.6]:
		_glow_box(lift + Vector3(x, 5.9, 3.1), Vector3(0.3, 0.2, 0.3), Color("ffb347"), 5.0)
		_light(lift + Vector3(x, 5.4, 3.3), Color("ffb347"), 1.5, 9.0, false, 0.4, 1.0, 76.0)
		_beacon(lift + Vector3(x * 1.19, 6.25, 3.1), Color("ff9a3a"), 1.25 * signf(x))
	_wall_sign("FRACHTAUFZUG  ·  EBENE  U3", _face_point(hall, NORTH, 0.0, 7.4, -0.05), 48, Color("c9a227"))
	_floor_text("FRACHTAUFZUG", lift + Vector3(0, 0, 5.4), 110, Color(0.72, 0.58, 0.16), 0.0)
	# The early steps: specimen tanks in a row on either side of the lift, their hoses to a main on the wall.
	var kinds := ["leech", "striker", "normalzombie", "stalker", "striker", "leech"]
	var poses := ["curled", "adrift", "reaching", "adrift", "curled", "reaching"]
	var slot := 0
	var first := specimens.size()
	for way: float in [-1.0, 1.0]:
		for i in range(3):
			_tank(Vector3(way * (11.4 + i * 2.1), UNDER, -635.85), "E-%02d" % (slot + 1), kinds[slot], poses[slot], 150.0 + slot * 23.0, [0.5, 1.0, 0.4, 0.8, 0.6, 0.3][slot], slot % 2 == 1, 0.1 + 0.08 * (slot % 3))
			slot += 1
		_chunk("Kit", false)
		_pipe(_face_point(hall, NORTH, way * 9.6, 8.78, -0.2), _face_point(hall, NORTH, way * 17.6, 8.78, -0.2), 0.12, Color("5c6a6e"), 8, "steel")
		_stencil("containment", NORTH, way * 13.5, 3.5, "VORSTUFEN", 80, Color(0.2, 0.42, 0.44))
	# (What floats in them is not drawn from across the hall: nobody could make it out
	# from there, and a body is as heavy as six towers.)
	for index in range(first, specimens.size()):
		for part in specimens[index].find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).visibility_range_end = 30.0
	_terminal("containment", NORTH, -6.0, "crucible", "E-02", "AUFZUG  ·  LAGEPLAN")

## A beacon: a lamp in a cage and a beam that turns, `speed` radians a second.
func _beacon(pos: Vector3, tint: Color, speed: float) -> void:
	batch.cylinder(mats["plate"], pos, 0.16, 0.16, 0.06, Color("15181a"), 10)
	batch.cylinder(mats[glow_key], pos + Vector3(0, 0.06, 0), 0.11, 0.09, 0.2, Color(tint.r * 0.9, tint.g * 0.9, tint.b * 0.9), 10)
	batch.cylinder(mats["plate"], pos + Vector3(0, 0.26, 0), 0.13, 0.13, 0.03, Color("15181a"), 10)
	var pivot := Node3D.new()
	pivot.name = "Beacon"
	pivot.position = pos + Vector3(0, 0.16, 0)
	add_child(pivot)
	var beam := SpotLight3D.new()
	beam.basis = Basis.looking_at(Vector3(0, -0.2, -1).normalized(), Vector3.UP)
	beam.light_color = tint
	beam.light_energy = 3.4
	beam.spot_range = 40.0
	beam.spot_angle = 15.0
	beam.spot_attenuation = 0.8
	beam.spot_angle_attenuation = 1.4
	beam.shadow_enabled = true
	beam.shadow_bias = 0.1
	beam.light_volumetric_fog_energy = 1.2
	beam.distance_fade_enabled = true
	beam.distance_fade_begin = 80.0
	beam.distance_fade_length = 14.0
	beam.distance_fade_shadow = 70.0
	pivot.add_child(beam)
	hall_life.call("beacon", pivot, speed)

## The light of the hall: lamps on long cords over the nave and the lanes, most of them
## dead, a few with a beam one sees in the mist and shadows behind everything it meets.
func _hall_light() -> void:
	var top := Vector3(0, UNDER + HALL_TALL, 0)
	var cold := Color("cfe2ff")
	# [x, z, what]: "beam" throws shadows, "pool" does not, "weak" is giving up, "dead" is dark.
	var lamps := [
		[0.0, -581.6, "beam"], [0.0, -590.75, "dead"], [0.0, -599.25, "weak"], [-4.6, -603.5, "beam"], [4.6, -603.5, "pool"],
		[0.0, -607.75, "dead"], [0.0, -616.25, "beam"], [0.0, -627.0, "pool"],
		[-11.4, -590.75, "pool"], [11.4, -590.75, "dead"], [-19.8, -599.25, "dead"], [19.8, -599.25, "weak"],
		[-11.4, -607.75, "dead"], [11.4, -607.75, "dead"], [-19.8, -616.25, "pool"], [19.8, -616.25, "dead"],
		[-19.8, -582.0, "dead"], [19.8, -582.0, "pool"], [-11.4, -624.0, "dead"], [11.4, -624.0, "weak"]
	]
	for entry: Array in lamps:
		var what := str(entry[2])
		var at := top + Vector3(float(entry[0]), 0, float(entry[1]))
		var lamp := _pendant(at, 4.6, cold, 5.0 if what == "weak" else 8.0, 15.0, 52.0, 0.9 if what == "weak" else 0.04, what != "dead")
		if lamp == null:
			continue
		lamp.light_volumetric_fog_energy = 1.5
		if what == "beam":
			lamp.shadow_enabled = true
			lamp.shadow_bias = 0.12
			lamp.shadow_blur = 1.6
			lamp.distance_fade_shadow = 60.0
	# Red on the walls, as everywhere in the facility where something went wrong.
	var hall: Dictionary = room_of["containment"]
	for side: int in [WEST, EAST]:
		for z: float in [-586.5, -603.5, -620.5]:
			_light(_face_point(hall, side, z, 4.2, -1.4), Color("ff3a2a"), 0.9, 7.5, false, 0.2, 0.7, LAMP_FADE + 6.0)
		# Under the galleries a cold lamp between every two pilasters: enough to see who comes
		# along the wall, and the backs of the towers that stand there.
		for z: float in [-582.0, -590.75, -599.25, -607.75, -616.25, -626.0]:
			_face_box(hall, side, "plate", z - 0.3, z + 0.3, 7.38, 7.48, -1.5, -0.9, Color("1b1c1b"))
			var failing := is_equal_approx(z, -607.75) if side == WEST else is_equal_approx(z, -590.75)
			_face_glow(hall, side, z - 0.24, z + 0.24, 7.35, 7.38, -1.4, -1.0, cold, 2.4 if failing else 5.0)
			var under := _light(_face_point(hall, side, z, 6.6, -1.5), cold, 0.8 if failing else 1.5, 11.5, false, 0.85 if failing else 0.05, 0.9, LAMP_FADE + 8.0)
			under.omni_attenuation = 1.0

## What lies on the floor of the hall: gratings over the cable trenches along the nave,
## drains, and the hoses from the trenches to the towers.
func _hall_floor() -> void:
	for x: float in [-4.55, 4.55]:
		_part("tread", Vector3(x, UNDER + 0.008, -602.3), Vector3(0.9, 0.016, 46.0), Color(0.3, 0.32, 0.34))
	for z: float in [-590.75, -599.25, -607.75, -616.25]:
		for x: float in [-11.4, 11.4, -19.8, 19.8]:
			_part("tread", Vector3(x, UNDER + 0.008, z), Vector3(0.7, 0.016, 0.7), Color(0.2, 0.21, 0.22))
			_part("plain", Vector3(x, UNDER + 0.019, z), Vector3(0.5, 0.006, 0.5), Color("070808"))
	# Hoses: from the trench along the nave to every tower beside it, and between the files.
	for rank in range(HALL_RANKS.size()):
		var z: float = HALL_RANKS[rank]
		for way: float in [-1.0, 1.0]:
			var row: Array = HALL_RANKS_WEST[rank] if way < 0.0 else HALL_RANKS_EAST[rank]
			if str(row[0]) != "":
				_floor_hose(Vector3(way * 4.6, UNDER, z + 1.2), Vector3(way * 5.4, UNDER, z + 0.5), 0.11, Vector3(0, 0, 0.5))
				_floor_hose(Vector3(way * 4.6, UNDER, z - 1.5), Vector3(way * 5.5, UNDER, z - 0.8), 0.08, Vector3(0, 0, -0.4), Color("1c1410"))
			if str(row[1]) != "" and str(row[1]) != "units" and str(row[0]) != "":
				_floor_hose(Vector3(way * 9.3, UNDER, z + 0.9), Vector3(way * 13.6, UNDER, z + 1.3), 0.1, Vector3(0, 0, 0.9))
			if str(row[2]) != "" and str(row[2]) != "units" and str(row[1]) != "" and str(row[1]) != "units":
				_floor_hose(Vector3(way * 17.7, UNDER, z - 1.0), Vector3(way * 22.0, UNDER, z - 1.4), 0.1, Vector3(0, 0, -0.9))

## The air of the hall: a mist over the whole floor that one wades through, thicker
## around the lift, and the sounds are HiveMap._hall_voices'.
func _hall_air() -> void:
	var grain := FastNoiseLite.new()
	grain.seed = 71011
	grain.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	grain.frequency = 0.06
	grain.fractal_octaves = 2
	var wisps := NoiseTexture3D.new()
	wisps.width = 48
	wisps.height = 48
	wisps.depth = 48
	wisps.seamless = true
	wisps.noise = grain
	var mist := _programme(GROUND_MIST)
	mist.set_shader_parameter("wisps", wisps)
	mist.set_shader_parameter("floor_y", UNDER)
	var cloud := FogVolume.new()
	cloud.name = "GroundMist"
	cloud.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	cloud.size = Vector3(59.2, 2.2, 59.2)
	cloud.material = mist
	cloud.position = Vector3(HALL_PLAN.get_center().x, UNDER + 1.0, HALL_PLAN.get_center().y)
	add_child(cloud)
	_haze(HALL_LIFT + Vector3(0, 2.6, 1.0), Vector3(14.0, 5.2, 9.0), 0.035, Color(0.9, 0.78, 0.6))

## --hive-figures (pictures only): bodies of infected standing still in the hall, ten to
## fifteen metres from where the pictures are taken, to judge whether one sees what one
## shoots at.
func _hall_figures() -> void:
	var scene := load("res://assets/models/mauler_female.glb") as PackedScene
	if scene == null:
		return
	for at: Vector3 in [Vector3(-1.5, 0, -591.5), Vector3(2.2, 0, -594.0), Vector3(-3.0, 0, -611.0), Vector3(3.5, 0, -614.5), Vector3(-11.4, 0, -612.0), Vector3(1.0, 0, -620.0), Vector3(-20.0, 0, -603.0), Vector3(11.4, 0, -596.0)]:
		var figure := scene.instantiate() as Node3D
		add_child(figure)
		figure.position = Vector3(at.x, UNDER, at.z)
		figure.rotation.y = at.x * 0.7

## What the hall sounds like (see HiveSound): a deep hum from everywhere, valves that let
## off pressure, and now and then something that knocks from inside a tower.
func _hall_voices() -> void:
	sound.call("loop", "deep", HALL_MIDDLE + Vector3(0, 6.0, 0), -8.0, 52.0)
	sound.call("loop", "deep", HALL_LIFT + Vector3(0, 3.0, 0), -12.0, 30.0, 1.5)
	for at: Vector3 in [Vector3(-24.0, UNDER + 1.2, -594.0), Vector3(24.5, UNDER + 1.2, -603.0), Vector3(-7.4, UNDER + 5.0, -612.0), Vector3(15.6, UNDER + 4.6, -586.5)]:
		sound.call("now_and_then", "hiss", at, -11.0, 6.0, 17.0, 26.0, 0.18)
	for at: Vector3 in [Vector3(-7.2, UNDER + 3.2, -595.0), Vector3(24.0, UNDER + 3.2, -612.0)]:
		sound.call("now_and_then", "knock", at, -6.0, 9.0, 26.0, 24.0, 0.07)

## The ways in of the tower hall. The hold is in its middle, with towers all around: they
## come out of the foot of the outer walls on three sides, down from the galleries and
## from the bridge, up out of the cable trenches beside the nave - and out of the tower
## that is torn open already. (Called by _lay_entries; the kinds are HiveEntries'.)
func _hall_ways() -> void:
	# Six holes at the foot of the outer walls, between the pilasters.
	_way_hole("containment", WEST, -600.0)
	_way_hole("containment", WEST, -608.0, "vent")
	_way_hole("containment", EAST, -599.25, "vent")
	_way_hole("containment", EAST, -614.0)
	_way_hole("containment", NORTH, -18.0)
	_way_hole("containment", NORTH, 20.0, "vent")
	# Over the railing of a gallery, and off the bridge before the lift.
	var deck_y := UNDER + 7.6
	_hall_way_drop(Vector3(-27.9, deck_y, -614.0), Vector3(1, 0, 0))
	_hall_way_drop(Vector3(27.9, deck_y, -588.6), Vector3(-1, 0, 0))
	_hall_way_drop(Vector3(11.5, deck_y, -624.85), Vector3(0, 0, 1))
	_hall_way_drop(Vector3(-12.0, deck_y, -624.85), Vector3(0, 0, 1))
	# Up out of the cable trenches at two corners of the clearing.
	_hall_way_hatch(-4.55, -609.0, 1)
	_hall_way_hatch(4.55, -598.3, 3)
	# Out of the torn tower: over the lip of its foot, as the first one did.
	_begin_zone("hall")
	_chunk("Ways", false)
	var wall := Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-13.57, UNDER, HALL_MIDDLE.z - 0.3))
	var sheet := _way_flap(Transform3D(wall.basis * Basis(Vector3.UP, PI), wall * Vector3(0, 1.4, -0.05)), 0.9, 0.8, Color("1c2023"), 0, random.randf_range(70.0, 84.0))
	_way("duct", "containment", wall * Vector3(0, 1.5, 0), -wall.basis.z, wall * Vector3(0, 0, -2.0), {"node": sheet, "deep": 0.9})
	_end_zone()

## A way down from a gallery of the hall or from its bridge: over the rim of its floor at
## `edge`, `into` the hall, down on to the floor below. A length of grating hangs loose
## under the rim and rattles before somebody comes.
func _hall_way_drop(edge: Vector3, into: Vector3) -> void:
	_begin_zone("hall")
	_chunk("Ways", false)
	var at := edge + into * 0.35 + Vector3(0, 1.15, 0)
	var land := Vector3(at.x + into.x * 0.4, UNDER, at.z + into.z * 0.4)
	var grille := _way_flap(Transform3D(Basis(Vector3.UP, atan2(into.x, into.z)), edge + into * 0.02 + Vector3(0, -0.14, 0)), 1.3, 0.9, Color("2a2d2f"), 5, random.randf_range(62.0, 80.0))
	_blot(land + Vector3(random.randf_range(-0.3, 0.3), 0, random.randf_range(-0.3, 0.3)), random.randf_range(0.4, 0.6), random.randf_range(0.26, 0.4))
	_way("drop", "containment", at, Vector3.ZERO, land, {"node": grille, "fixed": true})
	_end_zone()

## A way up out of a cable trench of the hall: a length of its grating thrown open over
## the dark, a steel rim around it that nobody walks over. `turn` (0..3) is the side they
## climb out to (1 east, 3 west).
func _hall_way_hatch(x: float, z: float, turn: int) -> void:
	_begin_zone("hall")
	_chunk("Ways", false)
	var facing := Basis(Vector3.UP, turn * PI / 2)
	var frame := Transform3D(facing, Vector3(x, UNDER, z))
	var wide := 1.0
	var rim := 0.14
	var half := wide * 0.5
	for k in range(4):
		var side := Basis(Vector3.UP, k * PI / 2)
		batch.box(mats["plate"], frame * (side * Vector3(0, rim * 0.5, half - 0.04)), Vector3(wide if k % 2 == 0 else wide - 0.16, rim, 0.08), Color("23282b"), facing * side)
	_glow_box(frame * Vector3(0, rim - 0.05, 0), Vector3(wide - 0.16, 0.004, wide - 0.16), Color.BLACK, 0.0, facing)
	# (Low as it is, nobody walks over the mouth of a way in.)
	_firm_solid(Vector3(x, UNDER + 0.2, z), Vector3(wide, 0.4, wide), true, turn * PI / 2)
	var lid := _way_flap(Transform3D(facing, frame * Vector3(0, rim + 0.02, -(half - 0.02))), wide, wide, Color("3a3f42"), 6, -random.randf_range(100.0, 112.0))
	_smear(frame * Vector3(0, 0, half + 0.1), frame * Vector3(random.randf_range(-0.4, 0.4), 0, half + 1.7), 0.3)
	_way("cellar", "containment", frame * Vector3(0, rim, half), facing.z, frame * Vector3(0, 0, half + 0.8), {"node": lid, "deep": 1.5})
	_end_zone()

# ---------------------------------------------------------------- terminals in the walls

## A terminal let into a wall of a room, `a` along that wall: a niche with a steel collar,
## in it a screen that plays one of the two loops (see HiveTerminal), under the screen a
## ledge with keys, over the niche a plate with its number and what it is for, and the
## glow of the screen on whoever stands before it. Call it while the zone of the room is
## being built and before the map is compiled: the niche is cut into the wall then.
## Returns false where a doorway or a pane is in the way.
func _terminal(room_id: String, side: int, a: float, loop: String, code: String, title: String) -> bool:
	var room: Dictionary = room_of[room_id]
	var a0 := a - 0.62
	var a1 := a + 0.62
	var sill := 0.96
	var head := 2.08
	if not _wall_free(room, side, a0 - 0.3, a1 + 0.3):
		push_warning("HiveMap._terminal: no free wall in '%s' at %.1f" % [room_id, a])
		return false
	(room.open[side] as Array).append([a0, a1, sill, head, "niche"])
	var kept := batch
	_chunk("Kit", false)
	var steel := Color("16191b")
	var look := _look(room)
	# The collar: it stands a little proud of the wall, reaches back to the end of the niche
	# and covers the edges of what was cut.
	_face_box(room, side, "plate", a0 - 0.07, a1 + 0.07, head - 0.03, head + 0.07, -0.066, 0.17, steel)
	_face_box(room, side, "plate", a0 - 0.07, a1 + 0.07, sill - 0.07, sill + 0.03, -0.066, 0.17, steel)
	_face_box(room, side, "plate", a0 - 0.07, a0 + 0.03, sill + 0.02, head - 0.02, -0.066, 0.17, steel)
	_face_box(room, side, "plate", a1 - 0.03, a1 + 0.07, sill + 0.02, head - 0.02, -0.066, 0.17, steel)
	# The back of the niche; nothing gets through it.
	_face_box(room, side, "plain", a0 - 0.02, a1 + 0.02, sill - 0.02, head + 0.02, 0.15, 0.195, Color("0b0d0e"))
	_part_shape(_face_centre(room, side, a0, a1, sill, head, 0.14, 0.2), _face_size(side, a0, a1, sill, head, 0.14, 0.2))
	# The screen in its bezel, a line of light under it.
	var wide := 0.96
	var tall := 0.54
	var middle := head - 0.11 - tall * 0.5
	_face_box(room, side, "plain", a - wide * 0.5 - 0.05, a + wide * 0.5 + 0.05, middle - tall * 0.5 - 0.05, middle + tall * 0.5 + 0.05, 0.085, 0.15, Color("050607"))
	var pane: MeshInstance3D = terminals.call("screen", loop, Vector2(wide, tall))
	pane.transform = Transform3D(Basis(Vector3.UP, _model_yaw(side)), _face_point(room, side, a, middle, 0.079))
	add_child(pane)
	terminal_places.append([room_id, side, a, loop])
	var glow := Color("6fd8e2") if loop == "specimen" else Color("5cc0e8")
	_face_glow(room, side, a - 0.4, a + 0.4, middle - tall * 0.5 - 0.035, middle - tall * 0.5 - 0.02, 0.078, 0.09, glow, 2.0)
	# The ledge under it: keys, a slot, three lamps.
	_face_box(room, side, "steel", a0 + 0.04, a1 - 0.04, sill + 0.14, sill + 0.19, -0.13, 0.15, Color("2a2f33"))
	_face_box(room, side, "plate", a0 + 0.04, a1 - 0.04, sill + 0.03, sill + 0.14, -0.02, 0.15, Color("1d2124"))
	_face_box(room, side, "plain", a - 0.4, a - 0.02, sill + 0.19, sill + 0.202, -0.1, 0.05, Color("0b0d0e"))
	for row in range(3):
		for column in range(6):
			_face_box(room, side, "plain", a - 0.385 + column * 0.06, a - 0.34 + column * 0.06, sill + 0.202, sill + 0.21, -0.088 + row * 0.045, -0.055 + row * 0.045, Color("3b4246"))
	_face_box(room, side, "plain", a + 0.1, a + 0.34, sill + 0.19, sill + 0.2, -0.06, -0.035, Color("050607"))
	for k in range(3):
		var along := a + 0.14 + k * 0.08
		_led(_face_point(room, side, along, sill + 0.196, 0.02), Vector3(0.03, 0.012, 0.03), [Color("5ee07a"), Color("ffb347"), Color("5ee07a")][k], 3.0, [1.0, 0.7, 0.35][k])
	# Its number, over the niche.
	_face_box(room, side, "plate", a - 0.4, a + 0.4, head + 0.13, head + 0.4, -0.052, 0.0, Color("101214"))
	_face_box(room, side, "plain", a - 0.4, a + 0.4, head + 0.37, head + 0.4, -0.058, -0.052, glow.darkened(0.25))
	var number := _wall_sign(code, _face_point(room, side, a, head + 0.285, -0.06), 22, Color(0.82, 0.9, 0.94), _model_yaw(side))
	number.name = "TerminalTag"
	_wall_sign(title, _face_point(room, side, a, head + 0.185, -0.06), 10, Color(0.7, 0.74, 0.78), _model_yaw(side))
	# What the wall has above the niche goes on over it.
	var room_tall := float(room.height)
	match str(look.get("dress", "")):
		"panel":
			if room_tall > 3.1 and bool(look.get("strip", true)):
				_face_glow(room, side, a0, a1, 2.72, 2.76, -0.014, 0.0, look.get("strip_color", Color("bfe0ff")), float(look.get("strip_glow", 2.0)))
		"tech":
			for run: Array in [[0.5, 0.07, Color("6d6f6c")], [0.74, 0.05, Color("8a5a2c")], [0.94, 0.04, Color("4d5357")]]:
				_pipe(_face_point(room, side, a0, room_tall - float(run[0]), -0.16), _face_point(room, side, a1, room_tall - float(run[0]), -0.16), float(run[1]), run[2], 8)
			_face_box(room, side, "plate", a0, a1, room_tall - 1.34, room_tall - 1.26, -0.3, 0.0, Color("2b2f31"))
	# The glow of the screen on the floor and on whoever stands before it: no lamp, a glimmer.
	_light(_face_point(room, side, a, 0.75, -0.95), glow, 0.42, 2.3, false, 0.05, 0.25, LAMP_FADE)
	batch = kept
	return true

## A wall with a niche in it is built twice: first as it was without the niche, into
## nothing - so that the dice of the map are rolled exactly as often as before and no room
## that is built later changes - and then with the niche, with dice of its own.
func _build_side(room: Dictionary, side: int, look: Dictionary) -> void:
	var gaps: Array = room.open[side]
	var plain: Array = gaps.filter(func(gap: Array) -> bool: return gap.size() < 5 or str(gap[4]) != "niche")
	if plain.size() == gaps.size():
		super._build_side(room, side, look)
		return
	var real := batch
	batch = MeshBatch.new()
	wall_ghost = true
	room.open[side] = plain
	super._build_side(room, side, look)
	room.open[side] = gaps
	wall_ghost = false
	batch = real
	var after := random.state
	random.seed = hash(str(room.id)) + side * 7919
	super._build_side(room, side, look)
	random.state = after

func _part_shape(centre: Vector3, size: Vector3) -> void:
	if not wall_ghost:
		super._part_shape(centre, size)

## The terminals in the walls of the facility, zone by zone: where the staff looked up
## where it was (the loop "crucible": the facility in the earth), and where the laboratory
## watched what it kept (the loop "specimen"). The two of the tower hall are built with it.
func _lay_terminals() -> void:
	_own_dice(71012)
	# [room, side, where along that wall, loop, number, what it is for]
	var places := [
		["terminal", NORTH, 11.5, "crucible", "A-01", "ANLAGE  ·  LAGEPLAN"],
		["checkpoint", NORTH, 4.0, "crucible", "A-02", "ANLAGE  ·  LAGEPLAN"],
		["ring_s", SOUTH, 5.8, "crucible", "A-03", "ANLAGE  ·  LAGEPLAN"],
		["security", SOUTH, 25.6, "crucible", "S-03", "SICHERHEIT  ·  SEKTOREN"],
		["spine", WEST, -386.8 if str(old_route.get("cafe", "ring")) == "staff" else -396.0, "crucible", "A-04", "ANLAGE  ·  LAGEPLAN"],
		["north_link", WEST, -442.6, "crucible", "B-01", "ZENTRALRAUM  ·  LAGEPLAN"],
		["atrium", SOUTH, 6.5, "crucible", "B-02", "ANLAGE  ·  LAGEPLAN"],
		["maint", NORTH, 33.0, "crucible", "T-02", "TECHNIK  ·  SCHÄCHTE"],
		["lab_corridor", WEST, -537.5, "specimen", "L-05", "PROBENÜBERWACHUNG"],
		["lab_a", SOUTH, -14.0, "specimen", "L-06", "PROBE  ·  ANALYSE"],
		["cryo", SOUTH, 17.0, "specimen", "L-07", "KRYOLAGER  ·  PROBEN"],
		["quarantine", SOUTH, -12.0, "specimen", "Q-07", "QUARANTÄNE  ·  PROBEN"],
		["cross", NORTH, 4.2, "specimen", "E-00", "EINDÄMMUNG  ·  STATUS"]
	]
	var by_zone := {}
	for entry: Array in places:
		if not room_of.has(str(entry[0])):
			continue
		var zone_id := str(room_of[str(entry[0])].zone)
		if not by_zone.has(zone_id):
			by_zone[zone_id] = []
		(by_zone[zone_id] as Array).append(entry)
	for zone_id: String in by_zone:
		_begin_zone(zone_id)
		for entry: Array in by_zone[zone_id]:
			_terminal(str(entry[0]), int(entry[1]), float(entry[2]), str(entry[3]), str(entry[4]), str(entry[5]))
		_end_zone()
	_shared_dice()

# ---------------------------------------------------------------- ways in

## The ways in of the infected: where the map lets them come out of a ceiling, out of a
## wall, through a window or up over an edge, to get at a squad that holds a passage or
## has dug itself in. (HiveEntries chooses among them and runs whoever comes through.)
## Each: {id, kind, room, zone, at, out, wish, land, level, deep, node, rest, ...}.
##   drop    a hole in a ceiling with a dark shaft above it; `at` is its middle, at the
##           height of the ceiling
##   hole    a hole at the foot of a wall with a dark space behind it; `at` lies on the
##           floor in the face of the wall, `out` looks into the room
##   duct    the mouth of an air duct high in a wall; `at` is the middle of its sill
##   window  a window of the house, whose sash breaks; `at` is the middle of its sill
##   cellar  a hatch that stands in a room, and
##   edge    the edge of a platform over the track: `at` is the rim they climb, `deep`
##           how far below it they start
##   walk    a place they come out of on foot: along `path` (points of the map, the first
##           out of sight) to where they come out, at `pace` metres a second
## So that it does not always look the same, a way in has a `look` of its own where the
## map has room for one (its kind says how a body comes through, its look what stands
## there):
##   breach  a wall torn open into a dark cavity one can step a few metres into; they
##           come round a slab at its back and walk out of the dark (walk)
##   gate    the door of a lift or a service shaft, forced half open (walk)
##   fall    a ceiling come down: they drop out of it on to the rubble and run down it (walk)
##   trench  a trench in the floor, its gratings thrown aside (cellar)
## and a hole at the foot of a wall can be a pipe chase that burst open (the skin "pipes").
## `land` is the free ground they come down on (`wish` moved to the path grid by
## _settle_ways), `node` what hangs loose there and rattles before somebody comes, `rest`
## how it hangs.
var entries: Array[Dictionary] = []

func _way(kind: String, room_id: String, at: Vector3, out: Vector3, wish: Vector3, more: Dictionary = {}) -> void:
	var entry := {
		"id": "%s_%s_%d" % [room_id, str(more.get("look", kind)), entries.size()], "kind": kind, "room": room_id, "zone": zone, "at": at, "out": out,
		"wish": wish, "land": Vector3.INF, "level": 0, "deep": 0.0, "node": null, "rest": Transform3D.IDENTITY
	}
	entry.merge(more, true)
	if entry.node != null:
		entry.rest = (entry.node as Node3D).transform
	entries.append(entry)

## What the ways in of a room are made of: steel and grilles as its walls are - clean in
## the facility, rusty in the station and the plant rooms -, and what lies about.
func _way_tones(room: Dictionary) -> Dictionary:
	var look := {} if room.is_empty() else _look(room)
	if room.is_empty() or str(look.get("family", "tech")) == "bunker":
		return {"family": "bunker", "steel": Color("3a322a"), "grille": Color("57493a"), "trunk": Color("4a443c"), "dark": Color("060606"), "rubble": "beton", "chip": Color(0.5, 0.5, 0.48)}
	return {"family": "tech", "steel": Color("1c2023"), "grille": Color("6a7074"), "trunk": Color("70777b"), "dark": Color("050607"), "rubble": "cladding", "chip": look.get("panel", Color(0.8, 0.8, 0.76))}

## How far the finish of a room's walls stands out from their face.
func _wall_front(room: Dictionary) -> float:
	match str(_look(room).get("dress", "")):
		"panel", "hall":
			return 0.035
		"tiles":
			return 0.02
		"wood":
			return 0.055
		"concrete":
			return 0.006
	return 0.0

## What hangs loose at a way in and rattles before somebody comes: a grille (with
## `slats`) or a torn sheet, `wide` by `long`, as a node of its own. It hangs at its hinge
## - the local x axis of `frame` - and reaches along local z; `rest` swings it down
## (degrees).
func _way_flap(frame: Transform3D, wide: float, long: float, tint: Color, slats: int, rest: float, material: String = "plate", thick: float = 0.014) -> Node3D:
	var node := Node3D.new()
	node.name = "Flap"
	node.transform = frame * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(rest)), Vector3.ZERO)
	add_child(node)
	var pieces := MeshBatch.new()
	var stuff: Material = mats[material]
	if slats <= 0:
		pieces.box(stuff, Vector3(0, 0, long * 0.5), Vector3(wide, thick, long), tint)
		pieces.box(stuff, Vector3(0, thick, long * 0.25), Vector3(wide, thick, 0.07), tint.darkened(0.25))
		pieces.box(stuff, Vector3(0, thick, long * 0.78), Vector3(wide, thick, 0.07), tint.darkened(0.25))
	else:
		for edge in [0.025, long - 0.025]:
			pieces.box(stuff, Vector3(0, 0, float(edge)), Vector3(wide, 0.03, 0.05), tint)
		for edge in [-1.0, 1.0]:
			pieces.box(stuff, Vector3(float(edge) * (wide * 0.5 - 0.025), 0, long * 0.5), Vector3(0.05, 0.03, long - 0.1), tint)
		var pitch := (long - 0.1) / slats
		for i in range(slats):
			pieces.box(stuff, Vector3(0, 0, 0.05 + (i + 0.5) * pitch), Vector3(wide - 0.1, 0.01, minf(0.09, pitch * 0.72)), tint.darkened(0.14), Basis(Vector3.RIGHT, deg_to_rad(32.0)))
	for made in pieces.commit(node, "Flap", false):
		made.visibility_range_end = 60.0
	return node

## Small pieces of what a way in was broken out of, on the floor around a spot.
func _way_chips(tones: Dictionary, centre: Vector3, spread: float, count: int, big: float = 0.16) -> void:
	for k in range(count):
		var turn := random.randf() * TAU
		var far := random.randf_range(0.2, 1.0) * spread
		var size := Vector3(random.randf_range(0.05, big), random.randf_range(0.02, big * 0.45), random.randf_range(0.04, big * 0.8))
		_part(str(tones.rubble), centre + Vector3(cos(turn) * far, size.y * 0.5 + 0.002, sin(turn) * far), size, _vary(tones.chip, 0.05), Vector3(0, random.randf_range(1.0, 179.0), 0))

## A dark smear on a wall, in the local frame of a way in (x along the wall, y up).
func _way_stain(frame: Transform3D, front: float, x: float, y: float, wide: float, high: float, color: Color) -> void:
	var kept := batch
	_chunk("Stains", false)
	batch.ellipsoid(mats["stain"], frame * Vector3(x, y, -(front + 0.006)), Vector3(wide, high, 0.002), color, frame.basis, 10, 3)
	batch = kept

## The mouth of a way in from above, hanging at `at` under a ceiling: the dark shaft (or,
## with `real` false, a housing under a ceiling that cannot be opened, black inside), its
## frame, cables that hang out of it, and its grille on one hinge. `turn` (0..3) is the
## edge the grille hangs at. Returns the grille.
func _way_mouth(at: Vector3, turn: int, shaft: float, tones: Dictionary, real: bool) -> Node3D:
	var wide := 1.2
	var half := wide * 0.5
	var steel: Color = tones.steel
	var facing := Basis(Vector3.UP, turn * PI / 2)
	var frame := Transform3D(facing, at)
	var hang := 0.0
	if real:
		# Its rim, as thick as the ceiling, catches the light of the room; above that four
		# walls and a lid that no light reaches (they are black whatever shines below).
		for k in range(4):
			var side := Basis(Vector3.UP, k * PI / 2)
			var long := wide if k % 2 == 0 else wide - 0.08
			batch.box(mats["plain"], at + side * Vector3(0, 0.13, half - 0.02), Vector3(long, 0.34, 0.04), Color("0f1011"), side)
			_glow_box(at + side * Vector3(0, 0.3 + (shaft - 0.3) * 0.5, half - 0.02), Vector3(long, shaft - 0.3, 0.04), Color.BLACK, 0.0, side)
			batch.box(mats["plate"], at + side * Vector3(0, -0.015, half + 0.045), Vector3(wide + 0.18 if k % 2 == 0 else wide, 0.03, 0.09), steel, side)
		_glow_box(at + Vector3(0, shaft + 0.03, 0), Vector3(wide, 0.06, wide), Color.BLACK, 0.0)
		_part_shape(at + Vector3(0, shaft + 0.1, 0), Vector3(wide, 0.2, wide))
		_glow_box(frame * Vector3(half - 0.047, minf(1.05, shaft * 0.55), 0.18), Vector3(0.012, 0.045, 0.15), Color("ff2814"), 1.5, facing)
		# The service light on its frame still burns: what the eye finds in a dark ceiling.
		_glow_box(frame * Vector3(0, -0.037, half + 0.045), Vector3(0.26, 0.014, 0.05), Color("ff2814"), 3.2, facing)
	else:
		hang = 0.34
		for k in range(4):
			var side := Basis(Vector3.UP, k * PI / 2)
			batch.box(mats["plate"], at + side * Vector3(0, -hang * 0.5, half - 0.02), Vector3(wide if k % 2 == 0 else wide - 0.08, hang, 0.04), steel, side)
			batch.box(mats["plate"], at + side * Vector3(0, -hang + 0.02, half + 0.02), Vector3(wide + 0.08 if k % 2 == 0 else wide, 0.04, 0.04), steel.darkened(0.2), side)
		_glow_box(at + Vector3(0, -0.012, 0), Vector3(wide - 0.08, 0.004, wide - 0.08), Color.BLACK, 0.0)
		_glow_box(frame * Vector3(half - 0.047, -0.14, 0.18), Vector3(0.012, 0.04, 0.15), Color("ff2814"), 1.5, facing)
	# Cables that somebody pulled out with the grille.
	for k in range(3):
		var foot := frame * Vector3(-0.34 + k * 0.12, -hang - 0.4 - k * 0.2 - random.randf() * 0.15, 0.34 - k * 0.09)
		_hose(frame * Vector3(-0.42 + k * 0.1, (0.5 if real else -0.04), 0.4), foot, 0.013, [Color("101214"), Color("5d2f22"), Color("2b3a4a")][k], 0.0, facing * Vector3(0.12, 0, -0.05), 4)
	return _way_flap(Transform3D(facing, frame * Vector3(0, -hang - 0.05, -(half - 0.06))), wide - 0.16, wide - 0.16, tones.grille, 6, random.randf_range(80.0, 88.0))

## A hole in the ceiling of a room with a dark shaft above it. Options: shaft (its height),
## land (how far above the room's floor the ground lies they come down on: a gallery).
func _way_drop(room_id: String, x: float, z: float, turn: int = 0, options: Dictionary = {}) -> void:
	var room: Dictionary = room_of[room_id]
	_begin_zone(str(room.zone))
	_chunk("Ways", false)
	var tones := _way_tones(room)
	var floor_y := float(room.y)
	var top := floor_y + float(room.height)
	if not room.has("shafts"):
		room["shafts"] = []
	(room.shafts as Array).append(Rect2(x - 0.6, z - 0.6, 1.2, 1.2))
	var flap := _way_mouth(Vector3(x, top, z), turn, float(options.get("shaft", 1.9)), tones, true)
	# What came down with the first of them.
	var ground := Vector3(x, floor_y + float(options.get("land", 0.0)), z)
	_blot(ground + Vector3(random.randf_range(-0.3, 0.3), 0, random.randf_range(-0.3, 0.3)), random.randf_range(0.4, 0.6), random.randf_range(0.26, 0.4))
	_way_chips(tones, ground, 1.1, 7)
	_part("plate", ground + Vector3(random.randf_range(-0.6, 0.6), 0.008, random.randf_range(-0.6, 0.6)), Vector3(0.9, 0.012, 0.07), tones.grille, Vector3(0, random.randf_range(1.0, 179.0), 0))
	_way("drop", room_id, Vector3(x, top, z), Vector3.ZERO, ground, {"node": flap})
	_end_zone()

## The same where no room has a ceiling to open (the stairs): a housing under whatever is
## overhead at `at`, black inside. They come down on `land`; `view` is where a picture
## of it is taken from.
func _way_hang(zone_id: String, at: Vector3, land: Vector3, turn: int, view: Vector3) -> void:
	_begin_zone(zone_id)
	_chunk("Ways", false)
	var tones := _way_tones({})
	var flap := _way_mouth(at, turn, 0.0, tones, false)
	_blot(land + Vector3(0.2, 0, -0.2), 0.45, 0.3)
	_way_chips(tones, land, 0.8, 5, 0.1)
	_way("drop", "stairs", at, Vector3.ZERO, land, {"node": flap, "fixed": true, "view": view})
	_end_zone()

## A hole at the foot of a wall with a dark space behind it: panels that burst or
## concrete that broke ("breach"), or the mouth of an air duct whose grille hangs off
## ("vent"). Only where nothing lies behind the wall.
func _way_hole(room_id: String, side: int, a: float, skin: String = "breach") -> void:
	var room: Dictionary = room_of[room_id]
	_begin_zone(str(room.zone))
	_chunk("Ways", false)
	var tones := _way_tones(room)
	var bunker := str(tones.family) == "bunker"
	var wide := 1.2
	var tall := 1.4
	var deep := 1.25
	var half := wide * 0.5
	var front := _wall_front(room)
	(room.open[side] as Array).append([a - half, a + half, 0.0, tall, "way"])
	# In its frame x runs along the wall, y up and z into the wall: the room lies at -z.
	var frame := Transform3D(Basis(Vector3.UP, _face_yaw(side)), _face_point(room, side, a, 0.0, 0.0))
	var dark: Color = tones.dark
	var back := HALF + deep
	var shell := [
		[Vector3(0, -0.15, HALF + deep * 0.5 + 0.04), Vector3(wide + 0.16, 0.3, deep + 0.08)],
		[Vector3(0, tall + 0.04, HALF + deep * 0.5 + 0.04), Vector3(wide + 0.16, 0.08, deep + 0.08)],
		[Vector3(-half - 0.04, tall * 0.5, HALF + deep * 0.5), Vector3(0.08, tall, deep)],
		[Vector3(half + 0.04, tall * 0.5, HALF + deep * 0.5), Vector3(0.08, tall, deep)],
		[Vector3(0, tall * 0.5, back + 0.04), Vector3(wide + 0.16, tall, 0.08)]
	]
	for piece: Array in shell:
		_placed(frame, "plain", piece[0], piece[1], dark)
		_add_shape(body, frame * (piece[0] as Vector3), piece[1], frame.basis)
	_glow_box(frame * Vector3(half - 0.24, tall - 0.22, back - 0.008), Vector3(0.16, 0.04, 0.012), Color("ff2814"), 1.5, frame.basis)
	# What is left of the wall stands into the hole here and there.
	var core: Array = _look(room).core
	for k in range(7):
		var along := random.randf_range(0.06, 0.2)
		var into := random.randf_range(0.05, 0.16)
		var where := random.randf()
		var tooth := Vector3(-half + into * 0.5, where * (tall - 0.2) + 0.1, HALF * 0.5 + 0.01)
		var size := Vector3(into, along, HALF - 0.04)
		if k % 3 == 1:
			tooth.x = half - into * 0.5
		elif k % 3 == 2:
			tooth = Vector3((where - 0.5) * (wide - 0.2), tall - into * 0.5, HALF * 0.5 + 0.01)
			size = Vector3(along, into, HALF - 0.04)
		_placed(frame, str(core[0]), tooth, size, (core[1] as Color).darkened(0.25))
	if str(_look(room).get("dress", "")) == "tech":
		# (The pipes of a plant room run on over it: its wall is in two pieces now.)
		var up := float(room.height)
		for run in [[0.5, 0.07, Color("6d6f6c")], [0.74, 0.05, Color("8a5a2c")], [0.94, 0.04, Color("4d5357")]]:
			_pipe(frame * Vector3(-half, up - float(run[0]), -0.16), frame * Vector3(half, up - float(run[0]), -0.16), float(run[1]), run[2], 8)
		_placed(frame, "plate", Vector3(0, up - 1.3, -0.15), Vector3(wide, 0.08, 0.3), Color("2b2f31"))
	# Nobody but they gets in there: bodies stop at its mouth, shots do not.
	_add_shape(rails, frame * Vector3(0, tall * 0.5, 0.12), Vector3(wide, tall, 0.12), frame.basis)
	var flap: Node3D
	var hinge := Transform3D(frame.basis * Basis(Vector3.UP, PI), frame * Vector3(0, tall - 0.03, -(front + 0.03)))
	if skin == "vent":
		# A collar of steel around the mouth, half of its grille on the floor before it.
		# (Its posts reach a little into the mouth: flush with the cut ends of the wall's
		# finish they would lie in one plane with them, and that flickers.)
		for edge in [-1.0, 1.0]:
			_placed(frame, "plate", Vector3(float(edge) * (half + 0.0425), (tall + 0.1) * 0.5, -0.05), Vector3(0.115, tall + 0.1, 0.1), tones.steel)
		_placed(frame, "plate", Vector3(0, tall + 0.05, -0.05), Vector3(wide, 0.1, 0.1), tones.steel)
		_hazard(frame * Vector3(-half, tall + 0.05, -0.104), frame * Vector3(half, tall + 0.05, -0.104), Vector3(wide / 8.0, 0.07, 0.006) if side == NORTH or side == SOUTH else Vector3(0.006, 0.07, wide / 8.0), 8)
		flap = _way_flap(hinge.translated_local(Vector3(0, 0, 0.08)), wide - 0.08, 0.66, tones.grille, 4, random.randf_range(52.0, 66.0))
		var lying := Transform3D(frame.basis * Basis(Vector3.UP, deg_to_rad(random.randf_range(-35.0, 35.0))), frame * Vector3(random.randf_range(-0.3, 0.3), 0.02, -1.0))
		for edge in [-1.0, 1.0]:
			_placed(lying, "plate", Vector3(0, 0, float(edge) * 0.3), Vector3(wide - 0.08, 0.03, 0.05), tones.grille)
			_placed(lying, "plate", Vector3(float(edge) * (half - 0.065), 0, 0), Vector3(0.05, 0.03, 0.55), tones.grille)
		for i in range(4):
			_placed(lying, "plate", Vector3(0, 0, -0.21 + i * 0.14), Vector3(wide - 0.18, 0.012, 0.09), (tones.grille as Color).darkened(0.14), Vector3(28, 0, 0))
		_way_chips(tones, frame * Vector3(0, 0, -0.7), 0.8, 4, 0.1)
	elif skin == "pipes":
		# A pipe chase up the wall that burst open at its foot: its cheeks, its cover torn
		# off below, the pipes bare above the hole and their ends bent into the room.
		var up := float(room.height)
		var casing: Color = tones.trunk
		for edge in [-1.0, 1.0]:
			_placed(frame, "plate", Vector3(float(edge) * (half + 0.05), tall + (up - tall) * 0.5, -0.17), Vector3(0.1, up - tall, 0.34), casing)
			_placed(frame, "plate", Vector3(float(edge) * (half + 0.05), tall * 0.5, -0.12), Vector3(0.1, tall, 0.24), casing.darkened(0.12), Vector3(0, 0, float(edge) * -3.0))
		var cover := tall + random.randf_range(0.7, 1.0)
		if up - cover > 0.2:
			_placed(frame, "plate", Vector3(0, (up + cover) * 0.5, -0.325), Vector3(wide, up - cover, 0.03), casing)
			_placed(frame, "plate", Vector3(0, cover + 0.04, -0.345), Vector3(wide + 0.2, 0.07, 0.04), casing.darkened(0.3))
		for k in range(4):
			var px := -0.42 + k * 0.28
			var radius: float = [0.07, 0.05, 0.085, 0.045][k]
			var tint: Color = [Color("6d6f6c"), Color("8a5a2c"), Color("5a6468"), Color("7a3a2a")][k]
			var cut := tall + random.randf_range(-0.3, 0.15)
			_pipe(frame * Vector3(px, cut, -0.16), frame * Vector3(px, up - 0.02, -0.16), radius, tint, 8)
			_pipe(frame * Vector3(px, cut + 0.02, -0.16), frame * Vector3(px + random.randf_range(-0.14, 0.14), cut - random.randf_range(0.16, 0.32), -0.2 - random.randf_range(0.2, 0.42)), radius, tint.darkened(0.2), 8)
		_placed(frame, "plate", Vector3(random.randf_range(-0.3, 0.3), 0.02, -random.randf_range(1.05, 1.3)), Vector3(wide - 0.1, 0.03, 0.8), casing, Vector3(3, random.randf_range(-30, 30), 0))
		_blot(frame * Vector3(random.randf_range(-0.2, 0.2), 0, -0.9), 1.5, 1.0, Color(0.03, 0.035, 0.04, 0.55))
		_way_chips(tones, frame * Vector3(0, 0, -0.8), 0.9, 5, 0.1)
		flap = _way_flap(Transform3D(frame.basis * Basis(Vector3.UP, PI), frame * Vector3(0, cover - 0.02, -0.35)), wide - 0.14, 0.72, casing.darkened(0.08), 0, random.randf_range(54.0, 70.0))
	else:
		if bunker:
			# Broken out of the concrete: what is left of it lies at its foot, the iron sticks out.
			for edge in [-1.0, 1.0]:
				for k in range(4):
					var size := Vector3(random.randf_range(0.14, 0.34), random.randf_range(0.1, 0.26), random.randf_range(0.12, 0.3))
					_placed(frame, "beton", Vector3(float(edge) * (half + random.randf_range(-0.12, 0.34)), size.y * 0.5 + k * 0.02, -random.randf_range(0.1, 0.42)), size, _vary(tones.chip, 0.05), Vector3(random.randf_range(-14, 14), random.randf_range(1, 89), random.randf_range(-14, 14)))
				for k in range(2):
					var size := Vector3(random.randf_range(0.1, 0.22), random.randf_range(0.1, 0.2), 0.1)
					_placed(frame, "beton", Vector3(float(edge) * (half + 0.02), random.randf_range(0.5, tall - 0.1), -0.02), size, _vary(tones.chip, 0.05), Vector3(0, 0, random.randf_range(-25, 25)))
			for k in range(3):
				var root := frame * Vector3(-0.4 + k * 0.38 + random.randf_range(-0.06, 0.06), tall + 0.02, 0.08)
				_pipe(root, root + frame.basis * Vector3(random.randf_range(-0.1, 0.1), -random.randf_range(0.2, 0.42), -random.randf_range(0.2, 0.38)), 0.011, Color("3a2a22"), 5)
			_way_chips(tones, frame * Vector3(0, 0, -0.9), 1.1, 8, 0.2)
		else:
			# The panels of the wall, torn outwards on either side; one lies before it.
			var panel: Color = tones.chip
			for edge in [-1.0, 1.0]:
				var bend := random.randf_range(38.0, 64.0)
				var long := random.randf_range(0.28, 0.4)
				var high := random.randf_range(0.8, 1.15)
				var root := Vector3(float(edge) * half, high * 0.5 + 0.12, -(front + 0.012))
				_placed(frame, "cladding", root + Vector3(float(edge) * long * 0.5 * cos(deg_to_rad(bend)), 0, -long * 0.5 * sin(deg_to_rad(bend))), Vector3(long, high, 0.02), _vary(panel, 0.03), Vector3(0, float(edge) * bend, random.randf_range(-5.0, 5.0)))
			_placed(frame, "cladding", Vector3(random.randf_range(-0.3, 0.3), 0.014, -random.randf_range(0.75, 1.0)), Vector3(0.72, 0.02, 0.46), _vary(panel, 0.03), Vector3(0, random.randf_range(-40, 40), 0))
			_way_chips(tones, frame * Vector3(0, 0, -0.8), 0.9, 6, 0.12)
		flap = _way_flap(hinge, wide - 0.16, random.randf_range(0.46, 0.6), (tones.grille as Color) if bunker else (tones.chip as Color).darkened(0.1), 0, random.randf_range(62.0, 74.0))
	# Their marks: claws on the wall beside it, blood where they came out.
	var mark := -1.0 if random.randf() < 0.5 else 1.0
	for k in range(4):
		_placed(frame, "plain", Vector3(mark * (half + 0.3 + k * 0.075), 1.0 + k * 0.05, -(front + 0.007)), Vector3(0.014, random.randf_range(0.34, 0.5), 0.004), Color("0c0c0c"), Vector3(0, 0, mark * -17.0))
	_way_stain(frame, front, -mark * (half + 0.34), 1.16, 0.13, 0.2, Color(0.2, 0.015, 0.012, 0.7))
	_way_stain(frame, front, -mark * (half + 0.4), 0.82, 0.06, 0.3, Color(0.2, 0.015, 0.012, 0.55))
	_smear(frame * Vector3(0, 0, 0.3), frame * Vector3(random.randf_range(-0.5, 0.5), 0, -random.randf_range(1.6, 2.3)), 0.28)
	_way("hole", room_id, frame.origin, -frame.basis.z, frame * Vector3(0, 0, -1.2), {"node": flap, "deep": 0.85, "skin": skin})
	_end_zone()

## The mouth of an air duct high in a wall, its trunk running up the wall above it, its
## grille hanging down under it. Options: sill (its lower edge over the floor; left out,
## by the height of the room), trunk (how high its trunk reaches; left out, to the
## ceiling), floor (how far above the room's floor the ground lies they come down on: a
## gallery along that wall). Only where nothing lies behind the wall.
func _way_duct(room_id: String, side: int, a: float, options: Dictionary = {}) -> void:
	var room: Dictionary = room_of[room_id]
	_begin_zone(str(room.zone))
	_chunk("Ways", false)
	var tones := _way_tones(room)
	var ceiling := float(room.height)
	var wide := 1.1
	var high := 0.9
	var deep := 1.1
	var half := wide * 0.5
	var sill := float(options.get("sill", clampf(ceiling - 1.45, 2.15, 2.6)))
	var head := sill + high
	var front := _wall_front(room)
	(room.open[side] as Array).append([a - half, a + half, sill, head, "way"])
	var frame := Transform3D(Basis(Vector3.UP, _face_yaw(side)), _face_point(room, side, a, 0.0, 0.0))
	var dark: Color = tones.dark
	var back := HALF + deep
	var mid := sill + high * 0.5
	var shell := [
		[Vector3(0, sill - 0.04, HALF + deep * 0.5 + 0.04), Vector3(wide + 0.16, 0.08, deep + 0.08)],
		[Vector3(0, head + 0.04, HALF + deep * 0.5 + 0.04), Vector3(wide + 0.16, 0.08, deep + 0.08)],
		[Vector3(-half - 0.04, mid, HALF + deep * 0.5), Vector3(0.08, high, deep)],
		[Vector3(half + 0.04, mid, HALF + deep * 0.5), Vector3(0.08, high, deep)],
		[Vector3(0, mid, back + 0.04), Vector3(wide + 0.16, high, 0.08)]
	]
	for piece: Array in shell:
		_placed(frame, "plain", piece[0], piece[1], dark)
	_add_shape(body, frame * Vector3(0, sill - 0.04, HALF + deep * 0.5 + 0.04), Vector3(wide + 0.16, 0.08, deep + 0.08), frame.basis)
	_add_shape(body, frame * Vector3(0, mid, back + 0.04), Vector3(wide + 0.16, high, 0.08), frame.basis)
	_glow_box(frame * Vector3(half - 0.24, head - 0.16, back - 0.008), Vector3(0.16, 0.04, 0.012), Color("ff2814"), 1.5, frame.basis)
	# The collar around its mouth, and the trunk that comes down the wall to it.
	var steel: Color = tones.steel
	for edge in [-1.0, 1.0]:
		_placed(frame, "plate", Vector3(float(edge) * (half + 0.0325), mid, -0.06), Vector3(0.095, high + 0.16, 0.12), steel)
	_placed(frame, "plate", Vector3(0, head + 0.04, -0.06), Vector3(wide, 0.08, 0.12), steel)
	_placed(frame, "plate", Vector3(0, sill - 0.04, -0.06), Vector3(wide, 0.08, 0.12), steel)
	var trunk_low := head + 0.08
	var trunk_high := minf(ceiling - 0.02, float(options.get("trunk", 99.0)))
	if trunk_high - trunk_low > 0.12:
		_placed(frame, "plate", Vector3(0, (trunk_low + trunk_high) * 0.5, -0.13), Vector3(wide + 0.24, trunk_high - trunk_low, 0.26), tones.trunk)
		var bands := maxi(1, roundi((trunk_high - trunk_low) / 0.9))
		for i in range(bands):
			_placed(frame, "plate", Vector3(0, trunk_low + (i + 0.5) * (trunk_high - trunk_low) / bands, -0.145), Vector3(wide + 0.3, 0.05, 0.3), (tones.trunk as Color).darkened(0.3))
	var flap := _way_flap(Transform3D(frame.basis * Basis(Vector3.UP, PI), frame * Vector3(0, sill - 0.09, -0.14)), wide - 0.06, high - 0.08, tones.grille, 5, random.randf_range(74.0, 86.0))
	# What ran down the wall under it, and lies on the floor.
	for k in range(3):
		_way_stain(frame, front, -0.36 + k * 0.33 + random.randf_range(-0.05, 0.05), sill - 0.16 - random.randf_range(0.3, 0.6), random.randf_range(0.04, 0.08), random.randf_range(0.35, 0.7), Color(0.03, 0.03, 0.03, 0.5) if k != 1 else Color(0.2, 0.015, 0.012, 0.6))
	var ground := float(options.get("floor", 0.0))
	_blot(frame * Vector3(random.randf_range(-0.3, 0.3), ground, -random.randf_range(0.7, 1.2)), 0.5, 0.32)
	_way_chips(tones, frame * Vector3(0, ground, -0.9), 0.8, 5, 0.1)
	_way("duct", room_id, frame * Vector3(0, sill, 0), -frame.basis.z, frame * Vector3(0, ground, -1.5), {"node": flap, "deep": 0.55})
	_end_zone()

## A window of the house as a way in: its sash - glass and glazing bars - is a node of its
## own that breaks when the first of them comes through, and what is left of it shows.
func _way_window(room_id: String, side: int, at: float) -> void:
	var room: Dictionary = room_of[room_id]
	var found := {}
	for pane in panes:
		if str((pane.room as Dictionary).id) == room_id and int(pane.side) == side and str(pane.kind) == "window" and absf(float(pane.at) - at) < 0.05 and float(pane.sill) < 2.0:
			found = pane
	if found.is_empty():
		push_error("HiveMap._way_window: no window at %s %d %.1f" % [room_id, side, at])
		return
	_begin_zone(str(room.zone))
	found["bare"] = true
	var wide := float(found.width)
	var sill := float(found.sill)
	var high := float(found.head) - sill
	var depth := HALF + _skin_of(room, side)
	var frame := Transform3D(Basis(Vector3.UP, _face_yaw(side)), _face_point(room, side, at, sill, depth * 0.5))
	var trim := Color(0.34, 0.27, 0.21)
	var bars := maxi(1, roundi(high / 0.9))
	var sash := Node3D.new()
	sash.name = "Sash"
	sash.transform = frame
	add_child(sash)
	var whole := MeshBatch.new()
	whole.box(mats["pane"], Vector3(0, high * 0.5, 0), Vector3(wide, high, 0.016), Color.WHITE)
	whole.box(mats["panelwood"], Vector3(0, high * 0.5, 0), Vector3(0.05, high, 0.06), trim)
	for i in range(1, bars):
		whole.box(mats["panelwood"], Vector3(0, i * high / bars, 0), Vector3(wide, 0.04, 0.062), trim)
	whole.commit(sash, "Sash", false)
	# What is left when it has burst: stumps of the bars, splinters in the corners.
	var wreck := Node3D.new()
	wreck.name = "Wreck"
	wreck.transform = frame
	add_child(wreck)
	var left := MeshBatch.new()
	left.box(mats["panelwood"], Vector3(0, high - 0.16, 0), Vector3(0.05, 0.32, 0.06), trim)
	left.box(mats["panelwood"], Vector3(0.03, 0.1, 0), Vector3(0.05, 0.2, 0.06), trim, Basis(Vector3.BACK, deg_to_rad(-16.0)))
	for i in range(1, bars):
		for edge in [-1.0, 1.0]:
			left.box(mats["panelwood"], Vector3(float(edge) * (wide * 0.5 - 0.1), i * high / bars, 0), Vector3(0.2, 0.04, 0.062), trim, Basis(Vector3.BACK, deg_to_rad(8.0 * float(edge))))
	for corner in [[-1.0, 0.0, 28.0, 0.15], [1.0, 0.0, -40.0, 0.1], [-1.0, 1.0, -30.0, 0.1], [1.0, 1.0, 35.0, 0.16]]:
		left.box(mats["shard"], Vector3(float(corner[0]) * (wide * 0.5 - 0.07), 0.09 + float(corner[1]) * (high - 0.18), 0), Vector3(float(corner[3]), float(corner[3]) * 1.5, 0.006), Color.WHITE, Basis(Vector3.BACK, deg_to_rad(float(corner[2]))))
	left.commit(wreck, "Wreck", false)
	wreck.hide()
	var into := -frame.basis.z
	var face := _face_point(room, side, at, sill, 0.0)
	_way("window", room_id, face, into, Vector3(face.x, float(room.y), face.z) + into * 1.35, {"deep": depth + 0.7, "node": sash, "sash": sash, "wreck": wreck})
	_end_zone()

## The hatch of a cellar that stands in a room: a curb of planks, black inside, its lid
## thrown open. Nobody walks over it. `turn` (0..3) is the side its lid stands at.
func _way_cellar(room_id: String, x: float, z: float, turn: int = 0) -> void:
	var room: Dictionary = room_of[room_id]
	_begin_zone(str(room.zone))
	_chunk("Ways", false)
	var floor_y := float(room.y)
	var facing := Basis(Vector3.UP, turn * PI / 2)
	var frame := Transform3D(facing, Vector3(x, floor_y, z))
	var wood := Color(0.36, 0.28, 0.2)
	var wide := 1.2
	var rim := 0.5
	var half := wide * 0.5
	for k in range(4):
		var side := Basis(Vector3.UP, k * PI / 2)
		batch.box(mats["panelwood"], frame * (side * Vector3(0, rim * 0.5, half - 0.03)), Vector3(wide if k % 2 == 0 else wide - 0.12, rim, 0.06), _vary(wood, 0.03), facing * side)
		batch.box(mats["plate"], frame * (side * Vector3(0, rim - 0.1, half + 0.004)), Vector3(wide + 0.02 if k % 2 == 0 else wide, 0.05, 0.012), Color("1b1c1b"), facing * side)
	_glow_box(frame * Vector3(0, rim - 0.12, 0), Vector3(wide - 0.12, 0.004, wide - 0.12), Color.BLACK, 0.0, facing)
	# The top of the ladder that leads down.
	for edge in [-1.0, 1.0]:
		_placed(frame, "panelwood", Vector3(float(edge) * 0.2, rim - 0.02, -half + 0.12), Vector3(0.05, 0.3, 0.05), wood.darkened(0.2))
	_placed(frame, "panelwood", Vector3(0, rim - 0.02, -half + 0.12), Vector3(0.36, 0.035, 0.035), wood.darkened(0.2))
	# (Low as it is, nobody walks over the mouth of a way in.)
	_firm_solid(Vector3(x, floor_y + rim * 0.5, z), Vector3(wide, rim, wide), true, turn * PI / 2)
	var lid := _way_flap(Transform3D(facing, frame * Vector3(0, rim + 0.03, -(half - 0.02))), wide, wide, wood, 0, -random.randf_range(96.0, 104.0), "panelwood", 0.045)
	_smear(frame * Vector3(0, 0, half + 0.1), frame * Vector3(random.randf_range(-0.4, 0.4), 0, half + 1.9), 0.3)
	_way("cellar", room_id, frame * Vector3(0, rim, half), facing.z, frame * Vector3(0, 0, half + 0.8), {"node": lid, "deep": 1.5})
	_end_zone()

## The edge of a platform as a way in: they climb up out of the track. `at` lies on the
## edge, `into` looks on to the platform; the track lies `drop` below.
func _way_edge(room_id: String, at: Vector3, into: Vector3, drop: float = 1.1) -> void:
	var room: Dictionary = room_of[room_id]
	_begin_zone(str(room.zone))
	_chunk("Ways", false)
	var across := into.cross(Vector3.UP)
	_smear(at + into * 0.3, at + into * random.randf_range(1.7, 2.3) + across * random.randf_range(-0.6, 0.6), 0.3)
	_blot(at + into * 0.45 + across * random.randf_range(-0.3, 0.3), 0.42, 0.28)
	# Claws over the edge.
	for k in range(4):
		var from := at + across * ((k - 1.5) * 0.1 + random.randf_range(-0.02, 0.02)) + into * (0.2 + random.randf_range(0.0, 0.06))
		_part("plain", from + Vector3(0, 0.014, 0), (into.abs() * 0.34 + across.abs() * 0.018) + Vector3(0, 0.006, 0), Color("0c0c0c"))
	_way("edge", room_id, at, into, at + into * 1.3, {"deep": drop})
	_end_zone()

## Broken pieces of what a way in was torn out of, in its frame: `count` of them over the
## rectangle x0..x1, z0..z1 on the floor, as big as `big` at the most, `shade` darker
## than what lies in the light.
func _way_rubble(frame: Transform3D, tones: Dictionary, x0: float, x1: float, z0: float, z1: float, count: int, big: float, shade: float = 0.0) -> void:
	for k in range(count):
		var size := Vector3(random.randf_range(0.12, big), random.randf_range(0.06, big * 0.5), random.randf_range(0.1, big * 0.8))
		_placed(frame, str(tones.rubble), Vector3(random.randf_range(x0, x1), size.y * 0.42, random.randf_range(z0, z1)), size, _vary((tones.chip as Color).darkened(shade), 0.05), Vector3(random.randf_range(-12, 12), random.randf_range(1, 179), random.randf_range(-12, 12)))

## The rectangle of the map between two corners given in the frame of a way in.
func _way_rect(frame: Transform3D, x0: float, x1: float, z0: float, z1: float) -> Rect2:
	var a := frame * Vector3(x0, 0, z0)
	var b := frame * Vector3(x1, 0, z1)
	return Rect2(minf(a.x, b.x), minf(a.z, b.z), absf(a.x - b.x), absf(a.z - b.z))

## A grating that lies or stands somewhere: its frame and its slats, `wide` by `long`,
## flat in the given frame.
func _way_grate(lying: Transform3D, wide: float, long: float, tint: Color) -> void:
	for edge in [-1.0, 1.0]:
		_placed(lying, "plate", Vector3(0, 0, float(edge) * (long * 0.5 - 0.025)), Vector3(wide, 0.03, 0.05), tint)
		_placed(lying, "plate", Vector3(float(edge) * (wide * 0.5 - 0.025), 0, 0), Vector3(0.05, 0.03, long - 0.1), tint)
	var slats := maxi(3, roundi((long - 0.1) / 0.16))
	for i in range(slats):
		_placed(lying, "plate", Vector3(0, 0, -long * 0.5 + 0.05 + (i + 0.5) * (long - 0.1) / slats), Vector3(wide - 0.1, 0.012, 0.09), tint.darkened(0.14), Vector3(28, 0, 0))

## A wall torn open into a dark cavity: one can step a few metres into it, over rubble,
## as far as a slab that stands across it. They wait behind that slab, out of sight, come
## round its end and walk out of the dark. `turn` (-1 or 1): the end they come round.
## Only where nothing lies behind the wall for six metres.
func _way_breach(room_id: String, side: int, a: float, turn: float = 1.0) -> void:
	var room: Dictionary = room_of[room_id]
	_begin_zone(str(room.zone))
	_chunk("Ways", false)
	var tones := _way_tones(room)
	var bunker := str(tones.family) == "bunker"
	var wide := 2.3
	var half := wide * 0.5
	var tall := minf(2.5, float(room.height) - 0.5)
	var span := 1.9
	var deep := 5.2
	var high := tall + 0.4
	var slab := 2.9
	var gap := 1.35
	var front := _wall_front(room)
	(room.open[side] as Array).append([a - half, a + half, 0.0, tall, "way"])
	var frame := Transform3D(Basis(Vector3.UP, _face_yaw(side)), _face_point(room, side, a, 0.0, 0.0))
	var dark: Color = tones.dark
	var rock := Color(0.13, 0.125, 0.12) if bunker else Color(0.1, 0.105, 0.11)
	# The cavity: black all round, only the ground of its first steps catches some light.
	var shell := [
		[Vector3(0, -0.15, HALF + 0.9), Vector3(span * 2.0 + 0.4, 0.3, 1.8), rock, "beton"],
		[Vector3(0, -0.15, HALF + 1.8 + (deep - 1.8) * 0.5 + 0.1), Vector3(span * 2.0 + 0.4, 0.3, deep - 1.8 + 0.2), dark, "plain"],
		[Vector3(0, high + 0.1, HALF + deep * 0.5 + 0.1), Vector3(span * 2.0 + 0.4, 0.2, deep + 0.2), dark, "plain"],
		[Vector3(-span - 0.1, high * 0.5, HALF + deep * 0.5 + 0.1), Vector3(0.2, high, deep + 0.2), dark, "plain"],
		[Vector3(span + 0.1, high * 0.5, HALF + deep * 0.5 + 0.1), Vector3(0.2, high, deep + 0.2), dark, "plain"],
		[Vector3(0, high * 0.5, HALF + deep + 0.1), Vector3(span * 2.0, high, 0.2), dark, "plain"],
		# the slab across it
		[Vector3(-turn * gap * 0.5, high * 0.5, HALF + slab), Vector3(span * 2.0 - gap, high, 0.22), dark, "plain"]
	]
	for piece: Array in shell:
		_placed(frame, str(piece[3]), piece[0], piece[1], piece[2])
		_add_shape(body, frame * (piece[0] as Vector3), piece[1], frame.basis)
	# Nobody but they gets round the slab: bodies stop at its end, shots do not.
	_add_shape(rails, frame * Vector3(turn * (span - gap * 0.5), high * 0.5, HALF + slab), Vector3(gap, high, 0.14), frame.basis)
	_glow_box(frame * Vector3(-turn * 0.9, 1.95, HALF + slab - 0.116), Vector3(0.16, 0.04, 0.012), Color("ff2814"), 1.5, frame.basis)
	# What is left of the wall stands into the tear, and cracks run on from its corners.
	var core: Array = _look(room).core
	for k in range(13):
		var along := random.randf_range(0.1, 0.36)
		var into := random.randf_range(0.06, 0.26)
		var where := random.randf()
		var tooth := Vector3(-half + into * 0.5, where * (tall - 0.3) + 0.15, HALF * 0.5 + 0.01)
		var size := Vector3(into, along, HALF - 0.04)
		if k % 3 == 1:
			tooth.x = half - into * 0.5
		elif k % 3 == 2:
			tooth = Vector3((where - 0.5) * (wide - 0.3), tall - into * 0.5, HALF * 0.5 + 0.01)
			size = Vector3(along, into, HALF - 0.04)
		_placed(frame, str(core[0]), tooth, size, (core[1] as Color).darkened(0.25))
	for crack in [[-half - 0.04, tall - 0.1, 0.7, 52.0], [half + 0.05, tall - 0.2, 0.9, -40.0], [-half - 0.06, 1.1, 0.5, 74.0], [half + 0.04, 0.8, 0.6, -68.0], [0.2, tall + 0.03, 0.55, 8.0]]:
		var long := float(crack[2]) * random.randf_range(0.8, 1.2)
		var lean := deg_to_rad(float(crack[3]))
		_placed(frame, "plain", Vector3(float(crack[0]) - sin(lean) * long * 0.5, float(crack[1]) + cos(lean) * long * 0.5, -(front + 0.007)), Vector3(0.016, long, 0.004), Color("0b0b0b"), Vector3(0, 0, float(crack[3])))
	if bunker:
		# Concrete: its iron hangs out of the edge above, what broke off lies before it.
		for k in range(5):
			var root := frame * Vector3(-0.9 + k * 0.45 + random.randf_range(-0.08, 0.08), tall + 0.02, 0.08)
			_pipe(root, root + frame.basis * Vector3(random.randf_range(-0.12, 0.12), -random.randf_range(0.25, 0.6), -random.randf_range(0.15, 0.4)), 0.012, Color("3a2a22"), 5)
		for edge in [-1.0, 1.0]:
			for k in range(3):
				var size := Vector3(random.randf_range(0.24, 0.5), random.randf_range(0.16, 0.34), random.randf_range(0.2, 0.42))
				_placed(frame, "beton", Vector3(float(edge) * (half + random.randf_range(-0.2, 0.4)), size.y * 0.5 + k * 0.03, -random.randf_range(0.15, 0.7)), size, _vary(tones.chip, 0.05), Vector3(random.randf_range(-14, 14), random.randf_range(1, 89), random.randf_range(-14, 14)))
	else:
		# Panels: torn outwards on either side, one hangs by a corner over the tear.
		var panel: Color = tones.chip
		for edge in [-1.0, 1.0]:
			var bend := random.randf_range(34.0, 60.0)
			var long := random.randf_range(0.4, 0.6)
			var up := random.randf_range(1.5, 2.0)
			var root := Vector3(float(edge) * half, up * 0.5 + 0.14, -(front + 0.012))
			_placed(frame, "cladding", root + Vector3(float(edge) * long * 0.5 * cos(deg_to_rad(bend)), 0, -long * 0.5 * sin(deg_to_rad(bend))), Vector3(long, up, 0.02), _vary(panel, 0.03), Vector3(0, float(edge) * bend, random.randf_range(-6.0, 6.0)))
		_placed(frame, "cladding", Vector3(random.randf_range(-0.5, 0.5), 0.016, -random.randf_range(1.1, 1.5)), Vector3(0.9, 0.02, 0.6), _vary(panel, 0.03), Vector3(0, random.randf_range(-40, 40), 0))
	# Rubble: before it, under foot inside, and two slabs that lean in the dark.
	_way_rubble(frame, tones, -1.4, 1.4, -1.9, 0.2, 10, 0.34)
	_way_rubble(frame, tones, -1.6, 1.6, HALF + 0.1, HALF + 2.5, 11, 0.42, 0.5)
	_placed(frame, "beton", Vector3(-turn * 1.45, 0.62, HALF + 1.5), Vector3(0.16, 1.4, 1.0), rock.lightened(0.05), Vector3(0, 8, turn * 22.0))
	_placed(frame, "beton", Vector3(turn * 1.6, 0.4, HALF + 0.8), Vector3(0.9, 0.14, 0.7), rock.lightened(0.08), Vector3(24, 30, 0))
	var flap := _way_flap(Transform3D(frame.basis * Basis(Vector3.UP, PI), frame * Vector3(-turn * 0.55, tall - 0.03, -(front + 0.03))), 0.7, random.randf_range(0.6, 0.85), (tones.grille as Color) if bunker else (tones.chip as Color).darkened(0.1), 0, random.randf_range(60.0, 76.0))
	# Their marks: what they dragged out of it.
	_smear(frame * Vector3(turn * 0.4, 0, HALF + 1.2), frame * Vector3(random.randf_range(-0.6, 0.6), 0, -random.randf_range(2.0, 2.8)), 0.34)
	_way_stain(frame, front, turn * (half + 0.4), 1.2, 0.14, 0.24, Color(0.2, 0.015, 0.012, 0.7))
	if not room.has("nooks"):
		room["nooks"] = []
	(room.nooks as Array).append(_way_rect(frame, -span, span, HALF, HALF + slab))
	# As far as the slab it is ground like any other - for the squad, and for whoever is
	# after somebody who stands in it: nobody is safe in there. (Painted into the path
	# grid by _settle_ways: the tear through the wall, and the floor behind it.)
	var ground := [_way_rect(frame, -half + 0.4, half - 0.4, -0.7, HALF + 0.5), _way_rect(frame, -span + 0.45, span - 0.45, HALF + 0.3, HALF + slab - 0.56)]
	var path := PackedVector3Array([
		frame * Vector3(-turn * 0.7, 0, HALF + slab + 1.25), frame * Vector3(turn * (span - gap * 0.5), 0, HALF + slab + 0.95),
		frame * Vector3(turn * (span - gap * 0.5 - 0.05), 0, HALF + slab - 0.75), frame * Vector3(turn * 0.25, 0, 0.1)
	])
	_way("walk", room_id, frame.origin, -frame.basis.z, frame * Vector3(0, 0, -1.7), {"node": flap, "look": "breach", "path": path, "pace": 4.4, "pocket": [span + 0.3, deep + 0.6], "mouth": [half + 0.1, tall], "ground": ground})
	_end_zone()

## The door of a lift or of a service shaft in a wall, forced half open: one leaf jammed
## in its pocket, the other bent into the shaft, black behind them. They squeeze out
## between the two. `title`: what stands over it. Only where nothing lies behind the wall.
func _way_gate(room_id: String, side: int, a: float, title: String = "AUFZUG") -> void:
	var room: Dictionary = room_of[room_id]
	_begin_zone(str(room.zone))
	_chunk("Ways", false)
	var tones := _way_tones(room)
	var bunker := str(tones.family) == "bunker"
	var wide := 1.8
	var half := wide * 0.5
	var tall := minf(2.25, float(room.height) - 0.75)
	var deep := 2.0
	var front := _wall_front(room)
	(room.open[side] as Array).append([a - half, a + half, 0.0, tall, "way"])
	var frame := Transform3D(Basis(Vector3.UP, _face_yaw(side)), _face_point(room, side, a, 0.0, 0.0))
	var dark: Color = tones.dark
	var steel: Color = tones.steel
	var leaf_tint := Color("5b4a3a") if bunker else Color("8d9498")
	var back := HALF + deep
	var shell := [
		[Vector3(0, -0.15, HALF + deep * 0.5 + 0.04), Vector3(wide + 0.16, 0.3, deep + 0.08)],
		[Vector3(0, tall + 0.44, HALF + deep * 0.5 + 0.04), Vector3(wide + 0.16, 0.08, deep + 0.08)],
		[Vector3(-half - 0.04, tall * 0.5 + 0.2, HALF + deep * 0.5), Vector3(0.08, tall + 0.4, deep)],
		[Vector3(half + 0.04, tall * 0.5 + 0.2, HALF + deep * 0.5), Vector3(0.08, tall + 0.4, deep)],
		[Vector3(0, tall * 0.5 + 0.2, back + 0.04), Vector3(wide + 0.16, tall + 0.4, 0.08)]
	]
	for piece: Array in shell:
		_placed(frame, "plain", piece[0], piece[1], dark)
		_add_shape(body, frame * (piece[0] as Vector3), piece[1], frame.basis)
	_glow_box(frame * Vector3(-half + 0.3, tall - 0.1, back - 0.008), Vector3(0.16, 0.04, 0.012), Color("ff2814"), 1.5, frame.basis)
	# Its ropes hang in the dark.
	for k in range(2):
		_pipe(frame * Vector3(-0.2 + k * 0.5, 0.0, HALF + 1.2 + k * 0.2), frame * Vector3(-0.2 + k * 0.5, tall + 0.38, HALF + 1.2 + k * 0.2), 0.016, Color("26282a"), 5)
	# The frame of the door, a warning stripe over it, and what it says.
	# (Its posts and its head reach a little into the opening: flush with the cut ends of
	# the wall they would lie in one plane with them, and that flickers.)
	for edge in [-1.0, 1.0]:
		_placed(frame, "plate", Vector3(float(edge) * (half + 0.055), (tall + 0.16) * 0.5, -0.05), Vector3(0.14, tall + 0.16, 0.14), steel)
	_placed(frame, "plate", Vector3(0, tall + 0.065, -0.05), Vector3(wide - 0.03, 0.16, 0.14), steel)
	_hazard(frame * Vector3(-half, tall + 0.08, -0.124), frame * Vector3(half, tall + 0.08, -0.124), Vector3(wide / 8.0, 0.1, 0.006) if side == NORTH or side == SOUTH else Vector3(0.006, 0.1, wide / 8.0), 8)
	if float(room.height) - tall > 1.0:
		_placed(frame, "plate", Vector3(0, tall + 0.42, -0.03), Vector3(1.3, 0.3, 0.04), Color("101214"))
		_wall_sign(title, frame * Vector3(0, tall + 0.42, -0.056), 26, Color("ffb066"), _face_yaw(side) + PI)
	# The call button beside it: dead, but for its red lamp.
	_placed(frame, "plate", Vector3(-half - 0.42, 1.2, -(front + 0.02)), Vector3(0.14, 0.26, 0.04), Color("17191b"))
	_glow_box(frame * Vector3(-half - 0.42, 1.27, -(front + 0.043)), Vector3(0.04, 0.04, 0.008), Color("ff2814"), 2.6, frame.basis)
	# The leaf that jammed in its pocket, dented, with their marks on it.
	_placed(frame, "plate", Vector3(-half + 0.28, tall * 0.5 - 0.01, 0.09), Vector3(0.52, tall - 0.04, 0.05), leaf_tint)
	_placed(frame, "plate", Vector3(-half + 0.5, tall * 0.5, 0.06), Vector3(0.05, tall, 0.03), leaf_tint.darkened(0.3))
	for k in range(4):
		_placed(frame, "plain", Vector3(-half + 0.14 + k * 0.07, 1.25 + k * 0.05, 0.062), Vector3(0.014, random.randf_range(0.3, 0.46), 0.004), Color("0c0c0c"), Vector3(0, 0, 15.0))
	# Nobody but they gets in there: bodies stop at its mouth, shots do not.
	_add_shape(rails, frame * Vector3(0, tall * 0.5, 0.12), Vector3(wide, tall, 0.12), frame.basis)
	# The other leaf hangs at its outer edge, bent into the shaft: it is what rattles.
	var leaf := _way_flap(Transform3D(Basis(Vector3.UP, -frame.basis.z, -frame.basis.x), frame * Vector3(half - 0.02, tall * 0.5, 0.09)), tall - 0.02, 0.86, leaf_tint, 0, random.randf_range(44.0, 54.0), "plate", 0.05)
	_smear(frame * Vector3(0, 0, 0.5), frame * Vector3(random.randf_range(-0.5, 0.5), 0, -random.randf_range(1.6, 2.4)), 0.3)
	_blot(frame * Vector3(random.randf_range(-0.3, 0.2), 0, -0.6), 0.5, 0.34)
	_way_chips(tones, frame * Vector3(0, 0, -0.7), 0.8, 4, 0.09)
	var path := PackedVector3Array([frame * Vector3(0.2, 0, HALF + 1.3), frame * Vector3(-0.05, 0, 0.35)])
	_way("walk", room_id, frame.origin, -frame.basis.z, frame * Vector3(0, 0, -1.5), {"node": leaf, "look": "gate", "path": path, "pace": 3.2, "duck": 0.3, "swing": [2.5, 12.0], "pocket": [half + 0.2, deep + 0.3], "mouth": [half + 0.2, tall]})
	_end_zone()

## A ceiling come down along a wall: a tear in it with the dark above, and what fell lies
## under it as a ramp of rubble against the wall. They drop out of the dark on to it and
## run down it into the room. (The squad's paths go round the rubble.)
func _way_fall(room_id: String, side: int, a: float) -> void:
	var room: Dictionary = room_of[room_id]
	_begin_zone(str(room.zone))
	_chunk("Ways", false)
	var tones := _way_tones(room)
	var ceiling := float(room.height)
	var frame := Transform3D(Basis(Vector3.UP, _face_yaw(side)), _face_point(room, side, a, 0.0, 0.0))
	var basis := frame.basis
	# The tear: 2.4 m along the wall, from 0.2 to 2.0 m out of it.
	var x1 := 1.2
	var z0 := -0.2
	var z1 := -2.0
	var shaft := 1.7
	if not room.has("shafts"):
		room["shafts"] = []
	(room.shafts as Array).append(_way_rect(frame, -x1, x1, z1, z0))
	var mid := (z0 + z1) * 0.5
	for edge in [-1.0, 1.0]:
		_glow_box(frame * Vector3(float(edge) * (x1 - 0.02), ceiling + shaft * 0.5, mid), Vector3(0.04, shaft, z0 - z1), Color.BLACK, 0.0, basis)
	for z in [z0 - 0.02, z1 + 0.02]:
		_glow_box(frame * Vector3(0, ceiling + shaft * 0.5, float(z)), Vector3(x1 * 2.0, shaft, 0.04), Color.BLACK, 0.0, basis)
	_glow_box(frame * Vector3(0, ceiling + shaft + 0.03, mid), Vector3(x1 * 2.0, 0.06, z0 - z1), Color.BLACK, 0.0, basis)
	_add_shape(body, frame * Vector3(0, ceiling + shaft + 0.1, mid), Vector3(x1 * 2.0, 0.2, z0 - z1), basis)
	_glow_box(frame * Vector3(x1 - 0.047, ceiling + 0.9, mid + 0.3), Vector3(0.012, 0.045, 0.15), Color("ff2814"), 1.5, basis)
	# What still hangs at its edges: pieces of the ceiling by their iron.
	var chip: Color = tones.chip
	for piece in [[-0.75, z1 + 0.1, 0.9, 0.75, -52.0], [0.6, z1 + 0.05, 0.7, 0.5, -68.0], [-x1 + 0.05, mid, 0.6, 0.9, 0.0], [x1 - 0.1, mid - 0.3, 0.5, 0.7, 0.0]]:
		var tilt := float(piece[4])
		var hung := Vector3(float(piece[0]), ceiling - 0.28, float(piece[1]))
		_placed(frame, str(tones.rubble), hung, Vector3(float(piece[2]), 0.1, float(piece[3])), _vary(chip.darkened(0.2), 0.04), Vector3(tilt, random.randf_range(-12, 12), 0.0 if tilt != 0.0 else (58.0 if float(piece[0]) < 0.0 else -58.0)))
		_pipe(frame * (hung + Vector3(0, 0.3, 0)), frame * (hung + Vector3(random.randf_range(-0.1, 0.1), -0.25, random.randf_range(-0.1, 0.1))), 0.011, Color("3a2a22"), 5)
	for k in range(4):
		_hose(frame * Vector3(-0.8 + k * 0.5, ceiling + 0.5, mid + 0.4), frame * Vector3(-0.7 + k * 0.45 + random.randf_range(-0.15, 0.15), ceiling - 0.5 - random.randf() * 0.7, mid + random.randf_range(-0.5, 0.4)), 0.013, [Color("101214"), Color("5d2f22"), Color("2b3a4a"), Color("101214")][k], 0.0, basis * Vector3(0.1, 0, -0.05), 4)
	# The ramp: the big slab that came down in one piece, leaning on what lies under it.
	var top := 1.7
	var foot := -3.3
	var head := -0.25
	var run := head - foot
	var slope := atan2(top, run)
	var long := sqrt(run * run + top * top)
	var lean := Basis(Vector3.RIGHT, -slope)
	var centre := Vector3(0, top * 0.5, (head + foot) * 0.5) - lean * Vector3(0, 0.11, 0)
	# (Concrete, whatever the room is clad in: what came down is its roof.)
	var slab_tint := Color(0.5, 0.49, 0.47)
	batch.box(mats["beton"], frame * centre, Vector3(2.0, 0.22, long), slab_tint, basis * lean)
	_add_shape(body, frame * centre, Vector3(2.0, 0.22, long), basis * lean)
	for step in [[-0.7, 0.9, 1.18], [-1.6, 0.9, 0.68], [-2.45, 0.8, 0.24]]:
		var block := Vector3(0, float(step[2]) * 0.5, float(step[0]))
		var size := Vector3(2.15, float(step[2]), float(step[1]))
		_placed(frame, "beton", block, size, _vary(slab_tint.darkened(0.3), 0.04), Vector3(0, random.randf_range(-3, 3), 0))
		# (The steps of the heap they come down by stand firm, the lowest too.)
		snag_firm += 1
		_add_shape(body, frame * block, size, basis)
		snag_firm -= 1
	# What it carried down with it lies on it: pieces of the finish of the ceiling, cracks.
	for k in range(5):
		var along := random.randf_range(0.12, 0.9)
		var spot := Vector3(random.randf_range(-0.8, 0.8), top * along, foot + run * along)
		batch.box(mats[str(tones.rubble)], frame * (spot + lean * Vector3(0, 0.035, 0)), Vector3(random.randf_range(0.2, 0.5), 0.03, random.randf_range(0.18, 0.4)), _vary(chip.darkened(0.15), 0.05), basis * lean * Basis(Vector3.UP, random.randf() * PI))
	for k in range(3):
		var along := 0.2 + k * 0.28
		batch.box(mats["plain"], frame * (Vector3(random.randf_range(-0.5, 0.5), top * along, foot + run * along) + lean * Vector3(0, 0.004, 0)), Vector3(random.randf_range(0.9, 1.6), 0.004, 0.018), Color("121212"), basis * lean * Basis(Vector3.UP, random.randf_range(-0.5, 0.5)))
	_placed(frame, "beton", Vector3(1.05, 0.42, -1.9), Vector3(0.9, 0.16, 1.5), _vary(slab_tint.darkened(0.1), 0.04), Vector3(-22, 18, 14))
	_placed(frame, "beton", Vector3(-1.1, 0.3, -1.3), Vector3(0.7, 0.14, 1.1), _vary(slab_tint.darkened(0.18), 0.04), Vector3(-18, -24, -16))
	_way_rubble(frame, tones, -1.7, 1.7, -4.0, -0.3, 16, 0.42, 0.1)
	_register(frame * Vector3(0, 0.6, -1.75), Vector3(2.5, 1.2, 3.3), _face_yaw(side))
	_blot(frame * Vector3(random.randf_range(-0.4, 0.4), 0, -4.0), 0.6, 0.4)
	var flap := _way_flap(Transform3D(basis, frame * Vector3(0.35, ceiling - 0.04, z1 + 0.03)), 1.0, 0.9, tones.grille, 5, random.randf_range(76.0, 88.0))
	var path := PackedVector3Array([frame * Vector3(0, ceiling + 0.5, -0.95), frame * Vector3(0, 1.42, -0.8), frame * Vector3(0, 0.08, foot - 0.1)])
	_way("walk", room_id, frame * Vector3(0, ceiling, mid), -basis.z, frame * Vector3(0, 0, -4.3), {"node": flap, "look": "fall", "path": path, "pace": 5.2, "duck": 0.3, "swing": [7.0, 30.0], "heap": _way_rect(frame, -1.3, 1.3, -3.5, -0.1)})
	_end_zone()

## A trench in the floor of a room - pipes run in it -, its gratings thrown aside: one
## still lies in its frame, one stands tipped up (it rattles), one lies beside it. They
## climb out of it. `turn` (0..3): the way it runs and the side they climb out on.
## Nobody walks over it.
func _way_trench(room_id: String, x: float, z: float, turn: int = 0) -> void:
	var room: Dictionary = room_of[room_id]
	_begin_zone(str(room.zone))
	_chunk("Ways", false)
	var tones := _way_tones(room)
	var floor_y := float(room.y)
	var long := 2.7
	var wide := 1.0
	var deep := 1.05
	var facing := Basis(Vector3.UP, turn * PI / 2)
	var frame := Transform3D(facing, Vector3(x, floor_y, z))
	var pit := _way_rect(frame, -long * 0.5, long * 0.5, -wide * 0.5, wide * 0.5)
	if not room.has("pits"):
		room["pits"] = []
	(room.pits as Array).append(pit)
	# Its walls under the floor and its bottom: black. Two pipes and a cable run in it.
	for edge in [-1.0, 1.0]:
		_placed(frame, "plain", Vector3(0, -(deep + 0.3) * 0.5, float(edge) * (wide * 0.5 + 0.03)), Vector3(long + 0.12, deep - 0.3, 0.06), Color(0.05, 0.05, 0.05))
		_placed(frame, "plain", Vector3(float(edge) * (long * 0.5 + 0.03), -(deep + 0.3) * 0.5, 0), Vector3(0.06, deep - 0.3, wide), Color(0.05, 0.05, 0.05))
	_glow_box(frame * Vector3(0, -deep - 0.03, 0), Vector3(long + 0.12, 0.06, wide + 0.12), Color.BLACK, 0.0, facing)
	_add_shape(body, frame * Vector3(0, -deep - 0.1, 0), Vector3(long, 0.2, wide), facing)
	_pipe(frame * Vector3(-long * 0.5, -deep + 0.22, -0.24), frame * Vector3(long * 0.5, -deep + 0.22, -0.24), 0.08, Color("6a5a40"), 8)
	_pipe(frame * Vector3(-long * 0.5, -deep + 0.16, 0.05), frame * Vector3(long * 0.5, -deep + 0.16, 0.05), 0.05, Color("4d5357"), 8)
	_pipe(frame * Vector3(-long * 0.5, -deep + 0.4, 0.3), frame * Vector3(long * 0.5, -deep + 0.34, 0.3), 0.018, Color("5d2f22"), 5)
	_glow_box(frame * Vector3(long * 0.5 - 0.3, -0.5, -wide * 0.5 + 0.004), Vector3(0.14, 0.04, 0.008), Color("ff2814"), 1.5, facing)
	# The steel of its rim.
	var steel: Color = tones.steel
	for edge in [-1.0, 1.0]:
		_placed(frame, "plate", Vector3(0, 0.007, float(edge) * (wide * 0.5 + 0.035)), Vector3(long + 0.14, 0.014, 0.07), steel)
		_placed(frame, "plate", Vector3(float(edge) * (long * 0.5 + 0.035), 0.007, 0), Vector3(0.07, 0.014, wide), steel)
	# Its three gratings.
	var part := long / 3.0
	var grille: Color = tones.grille
	_way_grate(Transform3D(facing * Basis(Vector3.UP, PI / 2), frame * Vector3(-part, -0.012, 0)), wide - 0.03, part - 0.03, grille)
	var flap := _way_flap(Transform3D(facing, frame * Vector3(0, 0.02, -wide * 0.5 + 0.02)), part - 0.04, wide - 0.05, grille, 5, -random.randf_range(58.0, 70.0))
	_way_grate(Transform3D(facing * Basis(Vector3.UP, deg_to_rad(random.randf_range(18.0, 50.0))), frame * Vector3(long * 0.5 + random.randf_range(0.7, 0.9), 0.02, random.randf_range(-0.1, 0.35))), wide - 0.03, part - 0.03, grille)
	# Nobody walks over it or falls into it; shots go in.
	_add_shape(rails, frame * Vector3(0, 0.65, 0), Vector3(long, 1.3, wide), facing)
	_register(frame * Vector3(0, 0.4, 0), Vector3(long, 0.6, wide), turn * PI / 2)
	var rim := frame * Vector3(part, 0, wide * 0.5)
	_smear(rim + facing.z * 0.25, rim + facing.z * random.randf_range(1.6, 2.2) + facing.x * random.randf_range(-0.5, 0.5), 0.3)
	_blot(rim + facing.z * 0.5, 0.45, 0.3)
	_way_chips(tones, rim + facing.z * 0.7, 0.8, 5, 0.09)
	_way("cellar", room_id, rim, facing.z, rim + facing.z * 0.95, {"node": flap, "deep": deep, "look": "trench", "swing": [5.0, -14.0], "pit": pit})
	_end_zone()

## Moves every way in's landing place to free ground of the path grid. (Before that, what
## a way in adds to the ground one can walk on is opened in the grid: see _way_breach.)
func _settle_ways() -> void:
	for entry in entries:
		for rect: Rect2 in entry.get("ground", []):
			_paint(level_of((entry.at as Vector3) + Vector3(0, 0.3, 0)), rect, false)
	for entry in entries:
		var wish: Vector3 = entry.wish
		if bool(entry.get("fixed", false)):
			entry.land = wish
			continue
		var level := level_of(wish + Vector3(0, 0.3, 0))
		var cell := _free_near(level, Vector2(wish.x, wish.z), 3)
		entry.level = level
		entry.land = Vector3(cell.x * CELL, level_height(level), cell.y * CELL) if cell.x < 99999 else Vector3.INF
		# (A way in of the simulation hall lands where it was laid or not at all: moved, it
		# would come down on the far side of a house.)
		if bool(entry.get("tight", false)) and entry.land != Vector3.INF and Vector2(entry.land.x - wish.x, entry.land.z - wish.z).length() > 1.0:
			entry.land = Vector3.INF

## Where they are. Along every long passage, in the halls that are held, and above all
## where a squad could sit tight: rooms with one door, dead ends, the supply points.
## (v0.90, Henry: too few infected in the simulation hall.) Its ways in: off the roofs and
## the fire escapes, out of back doors and out of the gates in its walls (TokyoHall.tk_ways).
func _lay_tokyo_ways() -> void:
	if tokyo == null:
		return
	_begin_zone(TokyoHall.ZONE)
	var at0 := tokyo.origin
	for way: Dictionary in tokyo.tk_ways:
		var more := {"tight": true}
		if way.has("look"):
			more["look"] = way.look
		if way.has("path"):
			var points := PackedVector3Array()
			for point: Vector3 in way.path:
				points.append(point + at0)
			more["path"] = points
			more["pace"] = 3.6
		_way(str(way.kind), "tk_streets", (way.at as Vector3) + at0, way.get("out", Vector3.ZERO), (way.land as Vector3) + at0, more)
	_end_zone()

## Whether a place lies in the simulation hall (its streets are under the open sky of the
## simulation, yet they have ways in of their own).
func in_tokyo(pos: Vector3) -> bool:
	if tokyo == null:
		return false
	return TokyoHall.plan_of(tokyo.origin).has_point(Vector2(pos.x, pos.z)) and pos.y > tokyo.origin.y - 4.0 and pos.y < tokyo.origin.y + TokyoHall.TK_CEILING

func _lay_entries() -> void:
	# (--hive-no-ways: the map without them, to compare pictures and frame rates.)
	if "--hive-no-ways" in OS.get_cmdline_user_args():
		return
	_own_dice(71090)
	_lay_tokyo_ways()
	# --- the house: its windows (those nobody boarded up), and the hatch of the cellar in
	# the kitchen. (Nothing is cut into its walls or ceilings: they are seen from outside.)
	for at in [-4.3, 4.3]:
		_way_window("hall", SOUTH, float(at))
	_way_window("salon", WEST, 11.5)
	_way_window("library", WEST, -1.0)
	_way_window("library", WEST, 5.0)
	_way_window("library", NORTH, -13.0)
	_way_window("dining", NORTH, -6.5)
	_way_window("dining", NORTH, 6.5)
	_way_window("kitchen", EAST, 5.6)
	_way_window("galerie", EAST, 12.0)
	_way_window("galerie", EAST, 18.0)
	_way_cellar("kitchen", 11.3, -1.6, 1)
	# --- the stairs: over the landing half-way down, and in the lobby at their foot
	_way_hang("descent", Vector3(-0.3, UNDER * 0.5 + 2.6, -19.0), Vector3(0, UNDER * 0.5, -19.0), 3, Vector3(0, -7.23, -24.5))
	_way_drop("stair_lobby", -1.4, -31.0, 1)
	# --- the station: up out of the track on either side of the car, out of the south wall
	# of the platform, and into each of the rooms off it
	# (v0.95: the freight station has ways of its own.)
	if station_kit() != null:
		station_kit().call("ways", self)
	for x in ([] if station_kit() != null else [-30.0, -22.0, 10.5, 19.5, 27.5]):
		_way_edge("platform", Vector3(float(x), UNDER, -55.0), Vector3(0, 0, 1))
	if station_kit() == null:
		_way_duct("platform", SOUTH, -26.4, {"sill": 2.6, "trunk": 4.5})
		_way_hole("platform", SOUTH, 4.4)
		_way_breach("platform", SOUTH, 14.2, -1.0)
		_way_trench("platform", -12.0, -37.0, 2)
		_way_duct("platform", SOUTH, 18.3, {"sill": 2.6, "trunk": 4.5})
		_way_drop("booth", 26.5, -32.0, 1)
		_way_drop("depot", 46.5, -48.0, 0)
		_way_hole("depot", SOUTH, 49.8)
		_way_drop("workshop", -46.5, -39.5, 0)
		_way_hole("workshop", NORTH, -43.4, "pipes")
	# --- the terminal: the track again, ducts high in its end walls, holes under the
	# gallery, and the control room up there
	for x in [-24.0, 12.0, 26.0]:
		_way_edge("terminal", Vector3(float(x), UNDER, -319.0), Vector3(0, 0, -1))
	_way_duct("terminal", WEST, -323.4, {"sill": 2.6, "trunk": 5.4})
	_way_duct("terminal", EAST, -330.0, {"sill": 2.6, "trunk": 5.4})
	_way_breach("terminal", NORTH, -30.0)
	_way_gate("terminal", NORTH, 22.0, "WARTUNG")
	_way_drop("control", 24.0, -343.5, 0, {"shaft": 2.2})
	# (and what the gallery and its stairs were missing: out of the roof of the hall on to
	# the gallery, ducts in the wall along it, and down on to the floor at the foot of the
	# stairs and in the middle)
	var up := DECK - UNDER
	for x in [-14.0, 3.0, 18.6]:
		_way_drop("terminal", float(x), -343.0, 2, {"land": up})
	_way_duct("terminal", NORTH, -21.0, {"floor": up, "sill": up + 1.9, "trunk": 9.0})
	_way_duct("terminal", NORTH, 11.0, {"floor": up, "sill": up + 1.9, "trunk": 9.0})
	_way_drop("terminal", -22.0, -330.0, 1)
	_way_drop("terminal", 6.5, -330.8, 3)
	# --- the administration: the checkpoint and its two rooms, the ring from end to end,
	# every office off it, the spine to the canteen
	_way_drop("checkpoint", -3.6, -352.0, 1)
	_way_drop("checkpoint", 3.4, -358.0, 3)
	_way_hole("guard", SOUTH, 9.0, "vent")
	_way_drop("guard", 10.9, -358.0, 0)
	_way_hole("scanner", SOUTH, -10.5)
	_way_drop("ring_s", -41.0, -367.5, 0)
	_way_hole("ring_s", SOUTH, -35.2, "vent")
	_way_drop("ring_s", -29.0, -367.5, 0)
	_way_duct("ring_s", SOUTH, -23.0)
	_way_fall("ring_s", NORTH, -17.5)
	_way_drop("ring_s", 6.0, -367.5, 0)
	_way_duct("ring_s", SOUTH, 17.3)
	_way_drop("ring_s", 23.0, -367.5, 0)
	# (Its dark cavity reaches south across where the passage from the simulation hall's blown
	# steel door runs on the rocket launcher's night: it was the black wall at that passage's
	# end. Not on that night.)
	if tokyo == null or not is_finite(tokyo.breach_z):
		_way_breach("ring_s", SOUTH, 30.0, -1.0)
	_way_drop("ring_s", 41.0, -367.5, 0)
	_way_drop("office", -28.0, -383.5, 0)
	_way_breach("office", WEST, -382.9)
	_way_drop("meeting", -10.0, -373.5, 2)
	_way_drop("copy", 8.0, -374.0, 0)
	_way_drop("security", 16.4, -375.5, 0)
	_way_hole("server", EAST, -382.0, "vent")
	_way_hole("archive", WEST, -401.0, "pipes")
	_way_drop("staff", -13.5, -398.5, 0)
	_way_gate("spine", EAST, -401.0, "TECHNIK")
	_way_duct("spine", EAST, -395.9)
	_way_drop("spine", 2.5, -389.9, 3)
	_way_hole("spine", WEST, -384.2, "vent")
	_way_drop("spine", 2.5, -377.9, 3)
	# --- the canteen: all four walls and the ceiling of the hall that is held, its kitchen,
	# its store, the way north
	_way_breach("cafeteria", NORTH, -15.0)
	_way_fall("cafeteria", WEST, -409.5)
	_way_duct("cafeteria", NORTH, 8.0)
	_way_hole("cafeteria", EAST, -428.0, "vent")
	_way_duct("cafeteria", WEST, -432.9)
	if not uses_lift("cafe_s"):
		_way_gate("cafeteria", SOUTH, 12.0, "LASTENAUFZUG")
	_way_duct("cafeteria", SOUTH, 18.0)
	_way_drop("cafeteria", -12.0, -420.5, 0)
	_way_drop("cafeteria", 10.0, -415.5, 2)
	# (the hall that is held is a siege: its ceiling opens all over)
	_way_drop("cafeteria", -4.5, -410.0, 1)
	_way_drop("cafeteria", 4.5, -422.5, 3)
	_way_drop("cafeteria", -20.5, -415.5, 0)
	_way_drop("cafeteria", 19.5, -430.5, 2)
	_way_drop("cafeteria", -4.0, -431.5, 1)
	_way_drop("cafeteria", 14.0, -408.4, 0)
	_way_drop("kitchen_f", 31.0, -414.0, 0)
	_way_duct("kitchen_f", NORTH, 31.0)
	_way_hole("cafe_store", WEST, -422.6, "pipes")
	_way_hole("north_link", WEST, -440.0, "vent")
	_way_drop("north_link", 2.5, -438.5, 3)
	# --- the central hall: its walls under the gallery, beside the supply point too; the
	# infirmary
	_way_hole("atrium", SOUTH, -20.0, "pipes")
	_way_duct("atrium", SOUTH, 12.0, {"sill": 2.6, "trunk": 4.0})
	# (v0.94: clear of the side locks into the research wing, on a night that has one.)
	var side_lock := str(old_route.get("lock", "middle"))
	_way_hole("atrium", NORTH, -22.0 if side_lock == "west" else -14.0, "vent")
	if not uses_lift("atrium"):
		_way_gate("atrium", NORTH, 14.0, "AUFZUG  B3")
	_way_breach("atrium", EAST, -485.5, -1.0)
	_way_duct("atrium", EAST, -452.0, {"sill": 2.6, "trunk": 4.0})
	_way_hole("atrium", WEST, -484.0, "vent")
	_way_duct("atrium", WEST, -452.0, {"sill": 2.6, "trunk": 4.0})
	_way_gate("med", NORTH, -43.9, "AUFZUG")
	_way_drop("med", -36.0, -468.5, 0)
	# (v0.94) The distribution room behind the sick bay, on a night that has it.
	if room_of.has("plant_w"):
		_way_drop("plant_w", -45.5, -452.5, 1)
	# --- the plant rooms: the passage and the two rooms at its end
	_way_hole("maint", NORTH, 27.1, "pipes")
	_way_hole("maint", SOUTH, 33.1, "vent")
	_way_trench("maint", 45.0, -467.3, 2)
	_way_drop("maint", 56.9, -467.25, 2)
	_way_hole("generator", EAST, -449.5 if uses_lift("generator") else -456.0, "pipes")
	_way_trench("generator", 46.0, -446.5, 2)
	_way_duct("generator", WEST, -452.0)
	_way_hole("pump", NORTH, 45.0, "pipes")
	_way_duct("pump", WEST, -486.0)
	# --- the research wing: the lock, the corridor from end to end, every laboratory, the
	# crossing, and the hall at the end
	_way_drop("decon", -2.5, -499.5, 0)
	_way_drop("lab_corridor", 2.5, -509.5, 3)
	_way_trench("lab_corridor", -2.9, -520.5, 1)
	_way_drop("lab_corridor", 2.5, -532.0, 3)
	_way_drop("lab_corridor", -2.5, -543.5, 1)
	_way_trench("lab_corridor", 2.9, -554.5, 3)
	_way_drop("lab_corridor", -2.5, -565.5, 1)
	_way_breach("lab_a", SOUTH, -25.0 if side_lock == "west" else -18.0)
	_way_drop("lab_a", -14.0, -513.5, 0)
	_way_hole("lab_b", WEST, -535.6, "vent")
	_way_drop("lab_b", -14.0, -531.5, 0)
	_way_hole("quarantine", NORTH, -15.0)
	_way_breach("quarantine", WEST, -558.4, -1.0)
	_way_drop("quarantine", -18.0, -551.0, 0)
	_way_hole("lab_c", SOUTH, 9.0 if side_lock == "east" else 16.0, "vent")
	_way_drop("lab_c", 18.0, -513.5, 0)
	_way_hole("cryo", EAST, -533.6 if str(old_route.get("labs", "corridor")) == "east" else -536.5, "pipes")
	_way_drop("cryo", 16.0, -524.0, 0)
	if str(old_route.get("labs", "corridor")) != "east":
		_way_duct("flooded", EAST, -562.4)
	_way_drop("flooded", 16.0, -563.5, 0)
	_way_gate("cross", SOUTH, -26.9, "AUFZUG")
	_way_trench("cross", 16.0, -570.5, 2)
	_way_hole("cross", SOUTH, -14.9, "vent")
	_way_drop("cross", -7.9, -575.5, 0)
	_way_drop("cross", 7.9, -575.5, 0)
	_way_drop("cross", 27.0, -575.5, 0)
	_hall_ways()
	_shared_dice()

# ---------------------------------------------------------------- after the build

## Views for the pictures of a check: [name, where the survivor stands, what he looks at],
## or with a fourth entry true: seen from a free camera at the second place.
func tour() -> Array:
	return [
		["01_park_from_lz", Vector3(0, 0, 80), Vector3(0, 6, 22)],
		["02_park_air", Vector3(52, 46, 112), Vector3(0, 0, 30), true],
		["03_forecourt", Vector3(6, 0, 36), Vector3(-4, 5, 22)],
		["04_terrace_east", Vector3(22, 0, 31), Vector3(44, 2, 25)],
		["05_tower", Vector3(-22, 0, 38), Vector3(-28, 9, 18)],
		["06_hall_in", Vector3(0, 0, 20.5), Vector3(0, 3.2, 9)],
		["07_hall_back", Vector3(0, 0, 10.5), Vector3(0, 2.5, 22)],
		["08_gallery", Vector3(0, STOREY_VILLA, 10), Vector3(0, 1.5, 20)],
		["09_salon", Vector3(-8.6, 0, 18.0), Vector3(-22, 1.2, 13.4)],
		["10_galerie", Vector3(9, 0, 20.5), Vector3(22, 1.4, 12)],
		["11_library", Vector3(-11.4, 0, 0.2), Vector3(-22, 1.3, 5.5)],
		["12_dining", Vector3(-8, 0, 6.6), Vector3(6, 1.2, -3.5)],
		["13_dining_mirror", Vector3(0, 0, 6.5), Vector3(0, 1.6, -3.8)],
		["14_kitchen", Vector3(11.5, 0, 6.5), Vector3(22, 1.2, -3)],
		["15_rear", Vector3(-12, 0, -16), Vector3(0, 3, -4)],
		["16_supply", Vector3(-7, 0, 66), Vector3(-13.5, 1.2, 70)],
		["16b_gate_post", Vector3(-3.5, 0, 76.5), Vector3(7.5, 1.6, 85.5)],
		["16c_round", Vector3(-8.5, 0, 55.5), Vector3(5, 1.0, 40)],
		["16d_porch", Vector3(6.5, 0, 31.5), Vector3(-1, 4.6, 22)],
		["16e_breach", Vector3(-27, 0, 78), Vector3(-36, 0.8, 88)],
		["16f_hall_wreck", Vector3(-1.8, 0, 18.6), Vector3(3.4, 0.5, 15.0)],
		["16g_library_books", Vector3(-14.8, 0, 3.4), Vector3(-23.5, 1.5, 1.6)],
		["16h_salon_door", Vector3(-15.5, 0, 15.5), Vector3(-12.0, 0.8, 20.5)],
		["16i_gallery_up", Vector3(-5.6, STOREY_VILLA, 10.4), Vector3(3.5, STOREY_VILLA + 0.9, 8.6)],
		["16j_kitchen_table", Vector3(13.0, 0, 5.6), Vector3(18.0, 1.2, 1.5)],
		["20_vestibule", Vector3(0, 0, -5.0), Vector3(0, -3.0, -18.0)],
		["20b_stairs_top", Vector3(0, -1.2, -11.5), Vector3(0, -4.4, -17.6)],
		["20c_stairs_upper", Vector3(0, -3.3, -15.1), Vector3(0, -4.2, -19.5)],
		["21_stairs_down", Vector3(0, UNDER * 0.5, -19.0), Vector3(0, UNDER + 1.2, -34.0)],
		["22_stairs_up", Vector3(0, UNDER, -31.5), Vector3(0, -3.0, -17.0)],
		["23_platform_in", Vector3(0, UNDER, -37.5), Vector3(4, UNDER + 2.0, -57.0)],
		["24_platform_east", Vector3(-30, UNDER, -44.0), Vector3(30, UNDER + 2.4, -50.0)],
		["25_platform_west", Vector3(32, UNDER, -46.0), Vector3(-30, UNDER + 2.0, -48.0)],
		["26_train", Vector3(-9, UNDER, -47.0), Vector3(8, UNDER + 1.4, -57.0)],
		["27_car_inside", Vector3(-5.5, UNDER, -57.0), Vector3(6.5, UNDER + 1.4, -57.2)],
		["28_booth", Vector3(26.5, UNDER, -30.0), Vector3(33.0, UNDER + 1.2, -35.0)],
		["29_supply_station", Vector3(-12, UNDER, -42.0), Vector3(-14, UNDER + 1.2, -35.5)],
		["30_airlock", Vector3(-34, UNDER, -46.5), Vector3(-41, UNDER + 1.4, -49.5)],
		["31_depot", Vector3(42, UNDER, -53.0), Vector3(52, UNDER + 1.2, -44.0)],
		["23b_clock", Vector3(0.6, UNDER, -36.4), Vector3(-1.0, UNDER + 3.4, -50.0)],
		["24b_barricade", Vector3(-12.5, UNDER, -44.0), Vector3(-30.0, UNDER + 1.2, -46.0)],
		["25b_tunnel", Vector3(24.0, UNDER, -51.5), Vector3(40.0, UNDER + 2.4, -58.0)],
		["26b_freight", Vector3(-9.0, UNDER, -49.5), Vector3(-18.0, UNDER + 0.9, -55.0)],
		["28b_signal_box", Vector3(31.0, UNDER, -38.6), Vector3(32.0, UNDER + 1.7, -29.0)],
		["29b_line_plan", Vector3(8.0, UNDER, -39.6), Vector3(10.0, UNDER + 1.8, -35.2)],
		["29c_workshop", Vector3(-41.5, UNDER, -40.0), Vector3(-50.0, UNDER + 1.0, -38.0)],
		["29d_lobby", Vector3(0, UNDER, -29.6), Vector3(0.6, UNDER + 1.4, -35.0)],
		["40_terminal_arrive", Vector3(0, UNDER, -320.5), Vector3(0, UNDER + 3.0, -345.0)],
		["41_terminal_west", Vector3(30, UNDER, -324.0), Vector3(-25, UNDER + 3.0, -340.0)],
		["42_terminal_deck", Vector3(-10, DECK, -343.0), Vector3(20, UNDER + 1.0, -322.0)],
		["43_control", Vector3(24.0, DECK, -343.0), Vector3(36.0, DECK + 1.2, -339.5)],
		["40c_step_out", Vector3(-1.5, UNDER, -321.5), Vector3(6.0, UNDER + 5.5, -345.0)],
		["41b_info", Vector3(-3.5, UNDER, -324.0), Vector3(-13.0, UNDER + 1.6, -329.5)],
		["41c_wait", Vector3(-29.0, UNDER, -327.5), Vector3(-39.0, UNDER + 1.0, -332.0)],
		["42b_security", Vector3(0, UNDER, -332.0), Vector3(0, UNDER + 2.4, -345.0)],
		["42c_freight", Vector3(16.0, UNDER, -330.5), Vector3(30.0, UNDER + 1.2, -321.0)],
		["43b_control_wall", Vector3(30.6, DECK, -340.4), Vector3(30.0, DECK + 1.8, -345.0)],
		["43c_control_below", Vector3(9.0, UNDER, -329.5), Vector3(31.0, DECK + 1.6, -341.0)],
		["90_door_front", Vector3(0.9, 0, 25.6), Vector3(0.0, 0.7, 22.2)],
		["91_door_salon_a", Vector3(-10.2, 0, 25.0), Vector3(-12.0, 0.8, 22.0)],
		["92_door_salon_b", Vector3(-17.6, 0, 25.2), Vector3(-19.5, 0.8, 22.0)],
		["93_door_galerie_a", Vector3(10.2, 0, 25.0), Vector3(12.0, 0.8, 22.0)],
		["94_door_galerie_b", Vector3(17.6, 0, 25.2), Vector3(19.5, 0.8, 22.0)],
		["95_door_library", Vector3(-15.4, 0, -7.4), Vector3(-17.0, 0.8, -4.0)],
		["96_door_kitchen", Vector3(27.4, 0, 3.4), Vector3(24.0, 0.8, 2.0)],
		["97_door_mirror_back", Vector3(1.2, 0, -7.6), Vector3(0.0, 0.6, -4.2)],
		["98_door_from_salon", Vector3(-12.0, 0, 19.0), Vector3(-12.0, 0.5, 22.6)],
		["99_door_gate_hall", Vector3(2.2, UNDER, -572.0), Vector3(0.0, UNDER + 1.6, -577.0)],
		["99b_door_hall_galerie", Vector3(4.0, 0, 20.5), Vector3(9.0, 1.0, 20.7)],
		["99c_door_car", Vector3(-2.4, UNDER, -52.6), Vector3(0.6, UNDER + 1.5, -55.0)],
		["44_checkpoint", Vector3(0, UNDER, -346.5), Vector3(0, UNDER + 1.6, -366.0)],
		["45_guard", Vector3(7.5, UNDER, -358.5), Vector3(14.0, UNDER + 1.2, -353.0)],
		["46_ring_east", Vector3(-40, UNDER, -365.0), Vector3(40, UNDER + 1.6, -365.0)],
		["46b_ring_junction", Vector3(-9, UNDER, -362.5), Vector3(4, UNDER + 2.2, -369.0)],
		["47_office", Vector3(-31.2, UNDER, -370.4), Vector3(-37.0, UNDER + 0.7, -389.0)],
		["48_meeting", Vector3(-14.5, UNDER, -370.5), Vector3(-6, UNDER + 1.2, -380.0)],
		["49_security", Vector3(14, UNDER, -371.0), Vector3(22, UNDER + 1.8, -385.0)],
		["50_server", Vector3(36.5, UNDER, -370.5), Vector3(36.5, UNDER + 1.4, -392.0)],
		["51_archive", Vector3(-25.5, UNDER, -394.5), Vector3(-42, UNDER + 1.2, -407.0)],
		["52_staff", Vector3(-6, UNDER, -394.5), Vector3(-20, UNDER + 1.0, -404.0)],
		["53_spine", Vector3(0, UNDER, -371.0), Vector3(0, UNDER + 1.6, -405.0)],
		["54_canteen", Vector3(0, UNDER, -406.5), Vector3(8, UNDER + 1.6, -434.0)],
		["55_canteen_back", Vector3(-19.5, UNDER, -431.5), Vector3(20, UNDER + 1.4, -408.0)],
		["56_kitchen", Vector3(25.5, UNDER, -409.0), Vector3(36, UNDER + 1.0, -421.0)],
		["57_atrium_in", Vector3(0, UNDER, -447.0), Vector3(0, UNDER + 4.5, -470.0)],
		["58_atrium_deck", Vector3(-21.5, DECK, -447.2), Vector3(6, UNDER + 2.0, -470.0)],
		["59_atrium_supply", Vector3(-10, UNDER, -451.0), Vector3(-12, UNDER + 1.2, -445.5)],
		["60_med", Vector3(-26, UNDER, -469.0), Vector3(-45, UNDER + 1.0, -474.0)],
		["61_maint", Vector3(26, UNDER, -469.0), Vector3(58, UNDER + 1.6, -469.0)],
		["62_generator", Vector3(50, UNDER, -464.0), Vector3(48, UNDER + 1.6, -446.0)],
		["63_pump", Vector3(50, UNDER, -474.0), Vector3(52, UNDER + 1.6, -490.0)],
		["64_decon", Vector3(0, UNDER, -490.5), Vector3(0, UNDER + 1.6, -501.0)],
		["65_lab_corridor", Vector3(0, UNDER, -502.5), Vector3(0, UNDER + 1.6, -569.0)],
		["66_lab_a", Vector3(-6, UNDER, -510.0), Vector3(-24, UNDER + 1.0, -512.0)],
		["67_lab_glass", Vector3(1.5, UNDER, -520.0), Vector3(-18, UNDER + 1.2, -529.0)],
		["68_quarantine", Vector3(-6, UNDER, -551.0), Vector3(-26, UNDER + 1.4, -548.0)],
		["69_cryo", Vector3(6, UNDER, -530.0), Vector3(26, UNDER + 1.2, -527.0)],
		["70_flooded", Vector3(0.6, UNDER, -548.5), Vector3(3.2, UNDER + 1.0, -566.0)],
		["70b_sunken", Vector3(-2.7, UNDER, -547.0), Vector3(12.0, UNDER + 1.6, -548.6)],
		["70c_wet_lab", Vector3(5.6, UNDER, -562.0), Vector3(28.0, UNDER + 1.2, -562.6)],
		["70d_shore", Vector3(0, UNDER, -532.5), Vector3(0, UNDER + 0.9, -560.0)],
		["70e_front", Vector3(-2.8, UNDER, -565.5), Vector3(8.0, UNDER + 1.5, -560.0)],
		["71_cross", Vector3(0, UNDER, -566.0), Vector3(0, UNDER + 1.8, -577.0)],
		["71b_cross_east", Vector3(-20, UNDER, -573.0), Vector3(20, UNDER + 1.8, -573.4)],
		["72_hall_in", Vector3(0, UNDER, -578.6), Vector3(0, UNDER + 4.5, -620.0)],
		["72b_hall_pylon", Vector3(2.0, UNDER, -580.5), Vector3(-12.0, UNDER + 5.0, -590.0)],
		["72c_hall_nave", Vector3(0, UNDER, -590.0), Vector3(0, UNDER + 3.0, -632.0)],
		["72d_hall_clearing", Vector3(-2.5, UNDER, -597.5), Vector3(11.0, UNDER + 2.2, -603.5)],
		["72e_hall_burst", Vector3(-4.0, UNDER, -601.0), Vector3(-15.6, UNDER + 2.6, -603.8)],
		["72f_hall_tracks", Vector3(0.5, UNDER, -586.0), Vector3(-6.0, UNDER + 0.2, -600.0)],
		["72g_hall_window", Vector3(-1.5, UNDER, -593.0), Vector3(-5.8, UNDER + 4.6, -595.0)],
		["72h_hall_lane", Vector3(-11.4, UNDER, -586.0), Vector3(-11.4, UNDER + 2.5, -625.0)],
		["72i_hall_aisle", Vector3(-27.8, UNDER, -583.0), Vector3(-27.0, UNDER + 4.0, -630.0)],
		["72j_hall_lift", Vector3(0, UNDER, -617.5), Vector3(0, UNDER + 3.0, -634.0)],
		["72k_hall_tanks", Vector3(5.0, UNDER, -629.5), Vector3(13.5, UNDER + 1.4, -636.0)],
		["72l_hall_terminal", Vector3(-4.0, UNDER, -631.5), Vector3(-6.0, UNDER + 1.6, -637.0)],
		["72m_hall_back", Vector3(0, UNDER, -627.0), Vector3(0, UNDER + 4.0, -580.0)],
		["72n_hall_watch", Vector3(8.6, UNDER, -603.5), Vector3(13.0, UNDER + 2.4, -603.5)],
		["72o_hall_across", Vector3(20.0, UNDER, -599.25), Vector3(-20.0, UNDER + 3.0, -599.25)],
		["72p_hall_air", Vector3(0.0, UNDER + 9.6, -578.2), Vector3(0.0, UNDER + 0.5, -612.0), true],
		["72q_hall_hatch", Vector3(-1.2, UNDER, -605.6), Vector3(-4.55, UNDER + 0.3, -609.0)],
		["72r_hall_gallery", Vector3(-22.0, UNDER, -607.6), Vector3(-27.9, UNDER + 7.0, -614.0)],
		["75_lab_tables", Vector3(-9.0, UNDER, -514.5), Vector3(-22.0, UNDER + 1.0, -508.5)],
		["76_work_place", Vector3(-21.0, UNDER, -511.5), Vector3(-27.4, UNDER + 1.1, -514.6)],
		["77_microscope", Vector3(-20.7, UNDER, -513.5), Vector3(-21.6, UNDER + 1.2, -515.0)],
		["78_sealed_door", Vector3(37.5, UNDER, -365.0), Vector3(44.0, UNDER + 1.2, -365.0)],
		["80_plan_terminal", Vector3(-5.6, UNDER, -331.6), Vector3(-5.6, UNDER + 1.9, -336.0)],
		["81_plan_atrium", Vector3(0, UNDER, -474.0), Vector3(0, UNDER + 7.4, -489.0)],
		["82_plan_labs", Vector3(0, UNDER, -505.0), Vector3(0, UNDER + 3.4, -512.5)],
		["83_plan_spine", Vector3(-2.2, UNDER, -379.4), Vector3(3.8, UNDER + 1.9, -378.1)],
		["84_plan_station", Vector3(2.0, UNDER, -37.0), Vector3(5.2, UNDER + 1.7, -40.4)],
		["85_terminal_wait", Vector3(-30.0, UNDER, -331.0), Vector3(-40.0, UNDER + 1.0, -333.5)],
		["86_reception", Vector3(-3.5, UNDER, -453.0), Vector3(1.0, UNDER + 1.0, -462.0)],
		["term_01_terminal", Vector3(10.5, UNDER, -341.6), Vector3(11.5, UNDER + 1.6, -344.8)],
		["term_02_checkpoint", Vector3(2.4, UNDER, -356.6), Vector3(4.0, UNDER + 1.6, -360.8)],
		["term_03_ring", Vector3(4.6, UNDER, -364.5), Vector3(5.8, UNDER + 1.6, -361.2)],
		["term_04_security", Vector3(23.5, UNDER, -372.5), Vector3(25.6, UNDER + 1.6, -369.2)],
		["term_05_spine", Vector3(-0.5, UNDER, -394.5), Vector3(-3.8, UNDER + 1.6, -396.0)],
		["term_06_link", Vector3(-0.6, UNDER, -441.0), Vector3(-3.8, UNDER + 1.6, -442.6)],
		["term_07_atrium", Vector3(5.0, UNDER, -448.6), Vector3(6.5, UNDER + 1.6, -445.2)],
		["term_08_maint", Vector3(31.6, UNDER, -468.2), Vector3(33.0, UNDER + 1.6, -471.8)],
		["term_09_labs", Vector3(0.5, UNDER, -535.5), Vector3(-3.8, UNDER + 1.6, -537.5)],
		["term_10_lab_a", Vector3(-12.0, UNDER, -504.0), Vector3(-14.0, UNDER + 1.6, -501.2)],
		["term_11_cryo", Vector3(15.4, UNDER, -522.4), Vector3(17.0, UNDER + 1.6, -519.2)],
		["term_12_quarantine", Vector3(-10.2, UNDER, -540.5), Vector3(-12.0, UNDER + 1.6, -537.2)],
		["term_13_cross", Vector3(1.6, UNDER, -573.2), Vector3(4.2, UNDER + 1.6, -576.8)],
		["term_14_far", Vector3(0.6, UNDER, -522.0), Vector3(-3.8, UNDER + 1.6, -537.5)],
		["88_cold_frost", Vector3(6.5, UNDER, -527.0), Vector3(22.0, UNDER + 0.8, -536.0)],
		["89_hood", Vector3(-12.0, UNDER, -506.5), Vector3(-27.5, UNDER + 1.3, -510.0)],
		["17_post", Vector3(-1.0, 0, 14.5), Vector3(-5.2, 0.9, 9.4)],
		["18_beams", Vector3(0, 0, 62.0), Vector3(0, 3.0, 26.0)],
		["90_way_ceiling", Vector3(-9.5, UNDER, -510.0), Vector3(-14.0, UNDER + 3.2, -513.5)],
		["91_way_breach", Vector3(-11.5, UNDER, -560.0), Vector3(-15.0, UNDER + 0.8, -564.8)],
		["92_way_duct", Vector3(4.5, UNDER, -429.5), Vector3(8.0, UNDER + 2.9, -434.8)],
		["93_way_vent", Vector3(57.4, UNDER, -451.4), Vector3(59.8, UNDER + 0.8, -456.0)],
		["94_way_ring", Vector3(-31.0, UNDER, -366.6), Vector3(-35.2, UNDER + 0.9, -361.2)],
		["95_way_track", Vector3(-17.0, UNDER, -50.5), Vector3(-23.0, UNDER + 0.2, -55.0)],
		["96_way_window", Vector3(-1.5, 0, 3.5), Vector3(-6.5, 1.9, -3.8)]
	]

## Starts or ends what is seen from the car while the train runs: the terminal is not
## drawn, a tunnel with lamps is, and the lamps pass by.
func ride(on: bool) -> void:
	riding = on
	ride_set = ride_lamps
	ride_speed = 26.0 if on else 0.0
	force_zone("tunnel", "show" if on else "")
	force_zone("terminal", "hide" if on else "")

## The same for a ride that ends in the random part: the tunnel around the car of the
## piece `id` is drawn, and the piece itself is not, while the train runs.
func ride_areal(id: String, on: bool) -> void:
	if not areal_rides.has(id):
		return
	riding = on
	ride_set = areal_rides[id].lamps
	ride_speed = 26.0 if on else 0.0
	force_zone(str(areal_rides[id].zone), "show" if on else "hide")
	force_zone(id, "hide" if on else "")

## Whether the night uses a freight lift of the old map (HiveLayout.LIFTS).
func uses_lift(id: String) -> bool:
	return (night.get("lifts", []) as Array).has(id)

## Where the freight lifts of the night stand (for the map in the corner): the real ones in
## the rooms of the old route and their twins at the chains' ends.
func lift_marks() -> Array:
	var out: Array = []
	for id: String in night.get("lifts", []):
		if points.has("lift_%s_mid" % id):
			out.append(points["lift_%s_mid" % id])
	for piece: Dictionary in night.get("pieces", []):
		if str(piece.get("kind", "")) == "lift" and points.has("%s_mid" % piece.id):
			out.append(points["%s_mid" % piece.id])
	return out

## The freight lifts of the old map that the night's seams use (HiveLayout.SEAMS): each a
## cabin off a room of the old route, its door a gate that the night opens (door "lift_<id>").
func _lay_seam_lifts() -> void:
	for id: String in night.get("lifts", []):
		if not HiveLayout.LIFTS.has(id):
			continue
		var spec: Dictionary = HiveLayout.lift_spec(night, id)
		var old: Dictionary = room_of[str(spec.room)]
		_begin_zone(str(old.zone))
		# (Of the area of its room: a way leads into it from there while that area is closed off,
		# as the canteen is during and after its lockdown.)
		area = str(old.area)
		HiveAreale.lift_cabin(self, "lift_" + id, spec.rect, int(spec.door), deep, str(spec.title))
		_door("lift_" + id, str(spec.room), HiveAreale.lift_door_at(spec.rect, int(spec.door)), AreaKit.PORT_WIDE, {"kind": "script", "name": "lift_" + id})
		_end_zone()
		areal_points["lift_%s_mid" % id] = Vector3(spec.rect.get_center().x, UNDER, spec.rect.get_center().y)

## The piece of the random part a position lies in ({} for none; see HiveAreale).
func piece_at(pos: Vector3) -> Dictionary:
	return HiveAreale.piece_at(self, pos)

## Opens or shuts a way of the random part, and what is written over it.
func set_port(id: String, open: bool, instant: bool = false) -> void:
	HiveAreale.set_port(self, id, open, instant)

## The floor of the random part a height of a piece stands on (see HiveAreale).
func area_floor(height: float, piece: Dictionary) -> int:
	return HiveAreale.area_floor(self, height, piece)

func _areal_water(rect: Rect2, surface: float, bottom: float, deep_water: bool, sharks: bool = false) -> void:
	HiveAreale.water(self, rect, surface, bottom, deep_water, sharks)

## A thin sheet of water over a floor (`top` its surface, `floor_y` the floor under it).
func _areal_wet(rect: Rect2, top: float, floor_y: float) -> void:
	HiveAreale.wet(self, rect, top, floor_y)

## Where somebody in deep water climbs out with a jump (INF: nowhere near).
func climb_out(pos: Vector3) -> Vector3:
	return HiveAreale.climb_out(self, pos)

## (v0.95) The surface of the water over `pos` (the eye under water), INF if it is not under water.
func water_over(pos: Vector3) -> float:
	return HiveAreale.water_over(self, pos)

## (v0.95) Water thrown up where somebody goes in or comes up.
func splash(pos: Vector3) -> void:
	HiveAreale.splash(self, pos)

func reset() -> void:
	super.reset()
	riding = false
	set_alarm(false)
	water_bodies.clear()
	water_time = 0.0
	for id in areal_rides:
		force_zone(str(areal_rides[id].zone), "hide")
	for id in areal_signs:
		set_port(str(id), door_open(str(id)), true)

func _physics_process(delta: float) -> void:
	HiveAreale.run_waters(self, delta)

func _process(delta: float) -> void:
	super._process(delta)
	if alarm_on:
		var beat := 0.7 + 0.3 * sin(clock * 5.4)
		for lamp in alarm_lamps:
			lamp.light_energy = 3.4 * beat
	if riding:
		ride_way += ride_speed * delta
		for index in range(ride_set.size()):
			(ride_set[index] as Node3D).position.x = 35.0 - fposmod(index * 8.75 + ride_way, 70.0)

func _after_build() -> void:
	# The fluid of the tanks stands on the floor of the facility here, not of a cellar.
	(mats["fluid"] as ShaderMaterial).set_shader_parameter("low", UNDER + TANK_LOW)
	(mats["wet"] as ShaderMaterial).set_shader_parameter("low", UNDER + TANK_LOW)
	# The mirror hangs on the piece of wall that slides aside.
	if door_of.has("mirror") and not (door_of["mirror"].leaves as Array).is_empty():
		var leaf: Node3D = door_of["mirror"].leaves[0]
		var mirror := _model("ornate_mirror_01", Vector3.ZERO, 0.0, {"height": 2.3, "solid": false, "far": 40.0})
		mirror.get_parent().remove_child(mirror)
		leaf.add_child(mirror)
		mirror.position = Vector3(0, 0.25, HALF + 0.13)
	points = {
		"landing": Vector3(0, 0, 68), "landing_out": Vector3(0, 0, 61.5), "supply_lz": Vector3(-11.5, 0, 70), "forecourt": Vector3(0, 0, 32), "front_door": Vector3(0, 0, 23.6),
		"hall": Vector3(0, 0, 16), "gallery": Vector3(0, STOREY_VILLA, 10), "salon": Vector3(-14, 0, 14), "galerie": Vector3(15.5, 0, 12),
		"library": Vector3(-14, 0, 5.5), "kitchen": Vector3(17, 0, 5), "dining": Vector3(0, 0, 5.6), "mirror": Vector3(0, 0, -2.4), "keypad": Vector3(2.4, 0, -2.6),
		"vestibule": Vector3(0, 0, -6.5), "lobby": Vector3(0, UNDER, -32.0), "platform": Vector3(0, UNDER, -45.0), "supply_station": Vector3(-14, UNDER, -38.0),
		"booth": Vector3(31.5, UNDER, -33.6), "radio": Vector3(21.0, UNDER, -37.0), "depot": Vector3(47.0, UNDER, -48.0), "ops_from": Vector3(43.5, UNDER, -48.0), "ops_stand": Vector3(30.0, UNDER, -44.0),
		"nadja_door": Vector3(-38.5, UNDER, -49.5), "nadja_inside": Vector3(-43.5, UNDER, -49.5), "nadja_far": Vector3(-52.0, UNDER, -49.5), "car_a": Vector3(0, UNDER, -57.0),
		"car_b": Vector3(0, UNDER, -317.0), "terminal": Vector3(0, UNDER, -330.0), "control": Vector3(31.0, DECK, -340.4), "gate_admin": Vector3(0, UNDER, -343.0),
		"checkpoint": Vector3(0, UNDER, -354.0), "supply_checkpoint": Vector3(12.0, UNDER, -355.0), "junction": Vector3(0, UNDER, -365.0), "office": Vector3(-31.2, UNDER, -382.6),
		"security": Vector3(21.0, UNDER, -383.3), "server": Vector3(37.0, UNDER, -381.0), "spine": Vector3(0, UNDER, -387.0), "cafeteria": Vector3(0, UNDER, -420.0),
		"atrium_south": Vector3(0, UNDER, -448.5), "atrium": Vector3(0, UNDER, -457.0), "supply_atrium": Vector3(-12.0, UNDER, -448.0), "maint": Vector3(30.0, UNDER, -469.0),
		"pump": Vector3(50.0, UNDER, -481.0), "generator": Vector3(50.0, UNDER, -446.7), "decon": Vector3(0, UNDER, -495.0), "labs_south": Vector3(0, UNDER, -505.0),
		"labs": Vector3(0, UNDER, -535.0), "cross": Vector3(0, UNDER, -573.0), "hall_end": HALL_MIDDLE, "lift": HALL_LIFT
	}
	points.merge(old_spots, true)
	# (v0.95) The freight station's own places (its signal box, Nadja's door, the depot ...).
	if station_kit() != null:
		points.merge(station_kit().call("points"), true)
	facings = {"landing": 0.0, "landing_out": 0.0}
	facings.merge(old_facings, true)
	points.merge(areal_points, true)
	if tokyo != null:
		points.merge(tokyo.places, true)
	if boss_arena != null:
		points.merge(boss_arena.places, true)
	if jungle != null:
		points.merge(jungle.map_points(), true)
	facings.merge(areal_facings, true)
	# The tunnels of the rides of the random part are only there while the train runs.
	for id in areal_rides:
		force_zone(str(areal_rides[id].zone), "hide")
	_settle_ways()
	player_start = Vector3(0, 0.05, 61.5)
	_sounds()
	if "--hive-figures" in OS.get_cmdline_user_args():
		_figures()
	if "--hive-alarm" in OS.get_cmdline_user_args():
		set_alarm(true)
		alarm_hold = true
	spawn_points = [
		Vector3(-66, 0, 0.5), Vector3(-66, 0, 40.5), Vector3(66, 0, 4.5), Vector3(66, 0, 52.5), Vector3(-35.5, 0, 91.5), Vector3(30.5, 0, 91.5)
	]
	shop_view = {"position": Vector3(-9.2, 1.55, 73.4), "target": Vector3(-13.5, 1.2, 73.4)}

## The gas of the reactor hall's nozzles (BossArena) is the only gas of this map.
func is_toxic(pos: Vector3) -> bool:
	return boss_arena != null and boss_arena.toxic_at(pos)
