extends HiveCore
## The third map: the edge of Appenweier (Baden) along the Sander Straße, from the house
## Sander Straße 13a and the gate works beside it, past the fire station, the market and
## the garden centre, to the roundabout on the B 3. Streets, buildings, fields, trees and
## lamps come from OpenStreetMap (data/appenweier.json, made by tools/make_appenweier.js;
## (c) OpenStreetMap contributors, ODbL); every business has a made-up name.
##
## The map is turned so that 13a stands square to the axes: x runs along the street
## (east), z away from it (the street lies at z = 43, the house at the origin). The house
## can be walked through on its ground floor - the rooms after the owner's video: the
## checkered hall with the spiral stair, the kitchen, the bath, the office, the study, the
## blue music room to the garden, the annex with its rooms, and through the painted door
## the rustic room and the hall of the gate works. Nothing else can be entered.
##
## The rounds are those of the farm (plain waves, no tasks): see game.gd, start_run.
## No class_name: the game reaches it by its path (see enter), so that it runs without an
## editor having scanned the project first.

const SELF_PATH := "res://scripts/appenweier_map.gd"
const DATA := "res://data/appenweier.json"
const OPENING := "Appenweier, Sander Straße. Haltet das Haus 13a und den Torbau – sie kommen über die Felder, die Straße und vom Kreisverkehr."
## Top of the house's walls, the walls of the works, where its flat roof lies.
const EAVES := 4.3
const WORKS_TOP := 6.8
const HOUSE := Rect2(-10, -10.5, 20, 21)
const WORKS := Rect2(-30, -12.6, 20, 23.2)
const ROOM_TALL := 2.6
const PITCH := 30.0
## (v0.96) The roof of 13a: low, the ridge east-west (Henry's photos of 2026-09-29).
const HOUSE_PITCH := 20.0
## How far the outside walls of 13a stand beyond the edges of its rooms (the skin's depth;
## measured with tools/wall_probe.gd).
const FACE := 0.25
const WALL_COLORS := [Color(0.86, 0.83, 0.74), Color(0.9, 0.9, 0.88), Color(0.82, 0.76, 0.62), Color(0.74, 0.75, 0.74), Color(0.88, 0.8, 0.7)]
const ROOF_COLORS := [Color(0.42, 0.2, 0.15), Color(0.3, 0.17, 0.13), Color(0.2, 0.21, 0.23), Color(0.5, 0.26, 0.18)]

var town: Dictionary = {}
var ground := 0
## Footprints of the buildings nobody enters: closed on the ground's grid (see _close_pockets).
var footprints: Array[PackedVector2Array] = []
var map_bounds := Rect2()

## Whether the game holds the map already (built the first time it is played).
static func built(game: Node) -> bool:
	return game.has_meta("appenweier") and is_instance_valid(game.get_meta("appenweier"))

## Puts the map into the world in place of the one there (game.use_map takes the farm
## back when the menu is shown again).
static func enter(game: Node, survey: bool = false) -> void:
	var key := "appenweier_terrain" if survey else "appenweier"
	var map: Node3D = game.get_meta(key) if game.has_meta(key) else null
	if not is_instance_valid(map):
		var script := "res://scripts/appenweier_terrain.gd" if survey else SELF_PATH
		map = (load(script) as GDScript).new()
		map.name = "Appenweier_Terrain" if survey else "Appenweier"
		game.set_meta(key,map)
	var current: Node3D = game.cabin
	if current != map or not map.is_inside_tree():
		if current.is_inside_tree():
			game.remove_child(current)
		game.cabin = map
		game.add_child(map)
		game.move_child(map, 0)
	map.call("reset")
	game.shopkeeper.visible = false
	game.call("_aim_shop_camera", map.get("shop_view"))

func _ready() -> void:
	var began := Time.get_ticks_msec()
	var text := FileAccess.get_file_as_string(DATA)
	town = JSON.parse_string(text) if text != "" else {}
	if town == null or town.is_empty():
		push_error("AppenweierMap: no map data at " + DATA)
		town = {"bounds": [-95, -55, 395, 180]}
	var b: Array = town.bounds
	map_bounds = Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3]))
	# (v0.96) Westwards past the railway bridge, which the street passes under.
	map_bounds = map_bounds.merge(Rect2(WEST_EDGE, map_bounds.position.y, 1.0, map_bounds.size.y))
	_begin_build()
	_noise_material("asphalt", 5150, 0.8, Vector3.ONE * 0.3, 0.86, 0.7, 0.62)
	_build_environment()
	_build_styles()
	ground = _floor("ground", "APPENWEIER", 0.0, map_bounds)
	var shop_sign := Label3D.new()
	shop_sign.name = "WeaponShopLabel"
	add_child(shop_sign)
	_lay_town()
	_lay_house()
	_lay_works()
	# The doors of the house and the works stand open without wings folded against the wall.
	for door in doors:
		door["wings"] = false
	_compile()
	_commit()
	_after_build()
	build_times["all"] = Time.get_ticks_msec() - began

func _build_styles() -> void:
	var plaster := Color(0.9, 0.88, 0.84)
	var light := Color("ffd9a8")
	styles = {
		"none": {"family": "villa", "dress": "", "floor": ["plain", Color.WHITE], "ceiling": ["plain", Color.WHITE], "core": ["plain", Color.WHITE], "lamp": "none"},
		# The hall: black and white tiles, a painted sky above.
		"entry": {"family": "villa", "dress": "", "floor": ["checker", Color(0.95, 0.95, 0.95)], "ceiling": ["plaster", Color(0.42, 0.6, 0.86)], "core": ["plaster", Color(0.95, 0.94, 0.9)], "lamp": "cage", "light": light, "energy": 1.8, "reach": 9.0, "lamp_gap": 4.0},
		"parquet": {"family": "villa", "dress": "", "floor": ["parquet", Color(0.86, 0.74, 0.6)], "ceiling": ["plaster", plaster], "core": ["plaster", Color(0.94, 0.93, 0.9)], "lamp": "cage", "light": light, "energy": 1.4, "reach": 7.0, "lamp_gap": 4.5},
		"study": {"family": "villa", "dress": "", "floor": ["parquet", Color(0.8, 0.68, 0.55)], "ceiling": ["plaster", plaster], "core": ["plaster", Color(0.86, 0.8, 0.68)], "lamp": "cage", "light": light, "energy": 1.4, "reach": 7.0, "lamp_gap": 4.0},
		"kitchen": {"family": "villa", "dress": "tiles", "floor": ["tiles", Color(0.9, 0.9, 0.88)], "ceiling": ["plaster", plaster], "core": ["plaster", Color(0.93, 0.89, 0.78)], "tile": Color(0.93, 0.92, 0.88), "trim": Color(0.7, 0.68, 0.62), "lamp": "cage", "light": Color("fff0d8"), "energy": 1.6, "reach": 8.0, "lamp_gap": 4.0},
		"bath": {"family": "villa", "dress": "tiles", "floor": ["tiles", Color(0.6, 0.58, 0.55)], "ceiling": ["plaster", plaster], "core": ["plaster", Color(0.95, 0.95, 0.93)], "tile": Color(0.96, 0.96, 0.95), "trim": Color(0.8, 0.8, 0.78), "lamp": "cage", "light": Color("fff4e4"), "energy": 1.5, "reach": 7.0, "lamp_gap": 4.0},
		"office": {"family": "villa", "dress": "", "floor": ["parquet", Color(0.7, 0.55, 0.42)], "ceiling": ["plaster", plaster], "core": ["wallpaper", Color(0.78, 0.7, 0.58)], "lamp": "cage", "light": light, "energy": 1.4, "reach": 7.0, "lamp_gap": 4.0},
		"music": {"family": "villa", "dress": "", "floor": ["parquet", Color(0.82, 0.7, 0.56)], "ceiling": ["plaster", plaster], "core": ["plaster", Color(0.28, 0.66, 0.68)], "lamp": "chandelier", "lamp_model": "Chandelier_01", "lamp_size": 0.9, "lamp_drop": 0.3, "light": light, "energy": 1.9, "reach": 10.0, "lamp_gap": 6.0},
		# The annex: speckled linoleum, plain white walls.
		"annex": {"family": "villa", "dress": "", "floor": ["granite", Color(0.86, 0.8, 0.68)], "ceiling": ["plaster", plaster], "core": ["plaster", Color(0.92, 0.92, 0.9)], "lamp": "tube", "light": Color("eef2f4"), "energy": 1.3, "reach": 7.0, "lamp_gap": 4.5},
		"green": {"family": "villa", "dress": "", "floor": ["granite", Color(0.86, 0.8, 0.68)], "ceiling": ["plaster", plaster], "core": ["plaster", Color(0.46, 0.68, 0.42)], "lamp": "tube", "light": Color("eef2f4"), "energy": 1.3, "reach": 7.0, "lamp_gap": 4.0},
		"yellow": {"family": "villa", "dress": "", "floor": ["parquet", Color(0.84, 0.72, 0.58)], "ceiling": ["plaster", plaster], "core": ["plaster", Color(0.95, 0.82, 0.48)], "lamp": "cage", "light": light, "energy": 1.4, "reach": 7.5, "lamp_gap": 4.5},
		"stube": {"family": "villa", "dress": "", "floor": ["tiles", Color(0.78, 0.42, 0.28)], "ceiling": ["panelwood", Color(0.38, 0.28, 0.2)], "core": ["plaster", Color(0.9, 0.85, 0.74)], "lamp": "cage", "light": Color("ffc88a"), "energy": 1.6, "reach": 8.0, "lamp_gap": 4.0, "flicker": 0.04},
		"works": {"family": "bunker", "dress": "concrete", "floor": ["betonfloor", Color(0.75, 0.75, 0.74)], "ceiling": ["beton", Color(0.66, 0.66, 0.66)], "core": ["plaster", Color(0.9, 0.9, 0.88)], "lamp": "hang", "lamp_height": 4.6, "light": Color("ffe7c0"), "energy": 1.6, "reach": 12.0, "lamp_gap": 7.0},
		"store": {"family": "bunker", "dress": "", "floor": ["betonfloor", Color(0.72, 0.72, 0.72)], "ceiling": ["beton", Color(0.62, 0.62, 0.62)], "core": ["plaster", Color(0.86, 0.86, 0.84)], "lamp": "cage", "light": Color("ffe7c0"), "energy": 1.3, "reach": 7.0, "lamp_gap": 4.0},
	}

## The village is not as dark as the farm in the wood: street lamps, windows, the glow
## of the town over the fields.
func _apply_mood() -> void:
	super._apply_mood()
	if Sandbox.holding_flat or environment == null:
		return
	environment.ambient_light_energy = float(mood_now.energy) * 1.45
	moon.light_energy = float(mood_now.moon) * 1.25
	if day_kept.size() > 0:
		_daylight_look()

var day_sun: DirectionalLight3D
## What the night's environment was before daylight was switched on (empty: it is night).
var day_kept: Dictionary = {}

## (v0.96) Daylight in the test room (F1, WELT, TAGESLICHT): a clear sky and the low sun of
## the late-September morning of Henry's photos, no haze. Off: the night as it was.
func set_daylight(bright: bool) -> void:
	if environment == null:
		return
	if bright and day_kept.is_empty():
		day_kept = {"mode": environment.background_mode, "sky": environment.sky, "colour": environment.background_color, "energy": environment.background_energy_multiplier,
			"source": environment.ambient_light_source, "ambient": environment.ambient_light_color, "ambient_energy": environment.ambient_light_energy,
			"fog": environment.fog_enabled, "haze": environment.volumetric_fog_enabled, "moon": moon.visible if moon != null else false}
		_daylight_look()
	elif not bright and not day_kept.is_empty():
		environment.background_mode = int(day_kept.mode)
		environment.sky = day_kept.sky
		environment.background_color = day_kept.colour
		environment.background_energy_multiplier = float(day_kept.energy)
		environment.ambient_light_source = int(day_kept.source)
		environment.ambient_light_color = day_kept.ambient
		environment.ambient_light_energy = float(day_kept.ambient_energy)
		environment.fog_enabled = bool(day_kept.fog)
		environment.volumetric_fog_enabled = bool(day_kept.haze)
		if moon != null:
			moon.visible = bool(day_kept.moon)
		day_kept = {}
		if day_sun != null:
			day_sun.visible = false

func _daylight_look() -> void:
	var sky := Sky.new()
	var look := ProceduralSkyMaterial.new()
	look.sky_top_color = Color(0.36, 0.55, 0.82)
	look.sky_horizon_color = Color(0.74, 0.8, 0.86)
	look.ground_horizon_color = Color(0.6, 0.62, 0.6)
	look.ground_bottom_color = Color(0.3, 0.3, 0.28)
	sky.sky_material = look
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.background_energy_multiplier = 1.0
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.7, 0.74, 0.8)
	environment.ambient_light_energy = 0.75
	environment.fog_enabled = false
	environment.volumetric_fog_enabled = false
	if moon != null:
		moon.visible = false
	if day_sun == null:
		day_sun = DirectionalLight3D.new()
		day_sun.name = "Sun"
		day_sun.light_color = Color(1.0, 0.95, 0.86)
		day_sun.light_energy = 1.25
		day_sun.rotation_degrees = Vector3(-38, 128, 0)
		day_sun.shadow_enabled = true
		day_sun.directional_shadow_max_distance = 140.0
		add_child(day_sun)
	day_sun.visible = true

# ---------------------------------------------------------------- helpers

func _v2(point: Variant) -> Vector2:
	return Vector2(float(point[0]), float(point[1]))

func _poly(points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point in points:
		out.append(_v2(point))
	return out

func _centroid(poly: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for point in poly:
		sum += point
	return sum / maxf(1.0, poly.size())

## The 40 m tile of the town a spot belongs to (culling and shadows stay cheap).
func _town_chunk(at: Vector2, kind: String = "T") -> void:
	_chunk("%s_%d_%d" % [kind, floori(at.x / 40.0), floori(at.y / 40.0)])

## A flat polygon lying on the ground, its top at `top`.
func _flat(poly: PackedVector2Array, top: float, material: String, color: Color) -> void:
	var indices := Geometry2D.triangulate_polygon(poly)
	for i in range(0, indices.size(), 3):
		var a := Vector3(poly[indices[i]].x, top, poly[indices[i]].y)
		var b := Vector3(poly[indices[i + 1]].x, top, poly[indices[i + 1]].y)
		var c := Vector3(poly[indices[i + 2]].x, top, poly[indices[i + 2]].y)
		if (b - a).cross(c - a).y < 0.0:
			batch.triangle(mats[material], a, c, b, color)
		else:
			batch.triangle(mats[material], a, b, c, color)

## A face of a wall from `p` to `q` (plan), between two heights, seen from the side `out`.
func _face(p: Vector2, q: Vector2, y0: float, y1: float, out: Vector2, material: String, color: Color) -> void:
	var a := Vector3(p.x, y0, p.y)
	var b := Vector3(q.x, y0, q.y)
	var c := Vector3(q.x, y1, q.y)
	var d := Vector3(p.x, y1, p.y)
	if (b - a).cross(d - a).dot(Vector3(out.x, 0, out.y)) < 0.0:
		batch.quad(mats[material], a, d, c, b, color)
	else:
		batch.quad(mats[material], a, b, c, d, color)

## Which way the side from poly[i] to poly[i + 1] looks out of the polygon.
func _outward(poly: PackedVector2Array, i: int) -> Vector2:
	var p := poly[i]
	var q := poly[(i + 1) % poly.size()]
	var normal := Vector2(q.y - p.y, p.x - q.x).normalized()
	if Geometry2D.is_point_in_polygon((p + q) * 0.5 + normal * 0.05, poly):
		normal = -normal
	return normal

## A box lying along a line in the plan (a stretch of road, a wall, a hedge).
func _along(material: String, p: Vector2, q: Vector2, wide: float, y0: float, y1: float, color: Color, solid: bool = false) -> void:
	var span := q - p
	var long := span.length()
	if long < 0.01:
		return
	var yaw := atan2(-span.y, span.x)
	var mid := (p + q) * 0.5
	var centre := Vector3(mid.x, (y0 + y1) * 0.5, mid.y)
	var size := Vector3(long, y1 - y0, wide)
	batch.box(mats[material], centre, size, color, Basis(Vector3.UP, yaw))
	if solid:
		_solid(centre, size, true, yaw)

## Collision for a building that nobody enters: its footprint cut into convex pieces.
func _solid_footprint(poly: PackedVector2Array, tall: float) -> void:
	for piece in Geometry2D.decompose_polygon_in_convex(poly):
		var points := PackedVector3Array()
		for point in piece:
			points.append(Vector3(point.x, 0.0, point.y))
			points.append(Vector3(point.x, tall, point.y))
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
	footprints.append(poly)

## Before the open ground is searched for pockets nobody reaches, the footprints of the
## buildings are closed on it (they are no rectangles, so _register cannot do it).
func _close_pockets(room: Dictionary) -> void:
	if str(room.id) == "town":
		_paint_footprints()
	super._close_pockets(room)

func _paint_footprints() -> void:
	var grid := navigation[ground]
	var region: Rect2i = grid.region
	for poly in footprints:
		var grown: Array = Geometry2D.offset_polygon(poly, NAV_MARGIN)
		for shape: PackedVector2Array in grown:
			var box := Rect2(shape[0], Vector2.ZERO)
			for point in shape:
				box = box.expand(point)
			var cells := _cells(ground, box)
			for x in range(cells.position.x, cells.end.x):
				for z in range(cells.position.y, cells.end.y):
					if Geometry2D.is_point_in_polygon(Vector2(x * CELL, z * CELL), shape):
						grid.set_point_solid(Vector2i(x, z), true)
						plan_pictures[ground].set_pixelv(Vector2i(x, z) - region.position, Color(1, 0, 0))

# ---------------------------------------------------------------- the town

func _lay_town() -> void:
	_begin_zone("town", "out")
	area = ""
	_own_dice(30813)
	_room("town", ground, map_bounds, 0.0, "none", {"outdoor": true, "seed": Vector2(0, 30)})
	_lay_ground()
	_lay_areas()
	_lay_roads()
	_lay_buildings()
	_lay_walls()
	_lay_trees()
	_lay_lamps()
	_lay_rails()
	_lay_yard()
	_lay_fire_station()
	_lay_neighbours()
	_lay_street_trees()
	_lay_street_furniture()
	_lay_works_yard()
	_lay_cars()
	_plant_maize()
	_shared_dice()
	_end_zone()

func _lay_ground() -> void:
	_chunk("Ground", false)
	var holes := [HOUSE, WORKS]
	for tile in _tiles(map_bounds, holes):
		for piece in _split(tile, 20.0):
			_part("lawn", Vector3(piece.get_center().x, -0.25, piece.get_center().y), Vector3(piece.size.x, 0.5, piece.size.y), Color(0.36, 0.42, 0.3))
			_solid(Vector3(piece.get_center().x, -0.25, piece.get_center().y), Vector3(piece.size.x, 0.5, piece.size.y), false)
	# The land beyond, dark, and the limits nobody sees.
	for tile in _tiles(map_bounds.grow(260.0), [map_bounds]):
		_part("ground", Vector3(tile.get_center().x, -0.3, tile.get_center().y), Vector3(tile.size.x, 0.5, tile.size.y), Color("1a1f15"))
	var r := map_bounds
	for edge in [
		[Vector3(r.position.x - 0.3, 4, r.get_center().y), Vector3(0.6, 8, r.size.y + 1)], [Vector3(r.end.x + 0.3, 4, r.get_center().y), Vector3(0.6, 8, r.size.y + 1)],
		[Vector3(r.get_center().x, 4, r.position.y - 0.3), Vector3(r.size.x + 1, 8, 0.6)], [Vector3(r.get_center().x, 4, r.end.y + 0.3), Vector3(r.size.x + 1, 8, 0.6)]
	]:
		_add_shape(body, edge[0], edge[1])
	# A wood around it all, out of reach.
	for i in range(80):
		var side := i % 4
		var along := random.randf()
		var off := random.randf_range(6.0, 34.0)
		var spot: Vector2
		match side:
			0:
				spot = Vector2(lerpf(r.position.x, r.end.x, along), r.position.y - off)
			1:
				spot = Vector2(r.end.x + off, lerpf(r.position.y, r.end.y, along))
			2:
				spot = Vector2(lerpf(r.position.x, r.end.x, along), r.end.y + off)
			_:
				spot = Vector2(r.position.x - off, lerpf(r.position.y, r.end.y, along))
		_tree(Vector3(spot.x, 0, spot.y), random.randf_range(10.0, 17.0), false)

func _lay_areas() -> void:
	for entry in town.get("areas", []):
		var poly := _poly(entry.points)
		if poly.size() < 3:
			continue
		_town_chunk(_centroid(poly), "A")
		match str(entry.kind):
			"grass", "garden", "meadow", "orchard":
				_flat(poly, 0.012, "lawn", Color(0.33, 0.44, 0.27) if str(entry.kind) != "meadow" else Color(0.42, 0.44, 0.28))
			"scrub", "wood":
				_flat(poly, 0.012, "lawn", Color(0.26, 0.33, 0.21))
				_scrub(poly)
			"farmland":
				_flat(poly, 0.016, "ground", Color(0.46, 0.38, 0.27))
				_maize(poly)
			"flowerbed":
				_flat(poly, 0.02, "ground", Color(0.3, 0.23, 0.17))
			"parking":
				_flat(poly, 0.03, "asphalt", Color(0.34, 0.34, 0.35))
				# (v0.96) The bays painted on it: rows of white lines, a lane between rows.
				var box := Rect2(poly[0], Vector2.ZERO)
				for point in poly:
					box = box.expand(point)
				var row := box.position.y + 1.0
				while row + 5.0 < box.end.y:
					var x := box.position.x + 1.0
					while x < box.end.x - 1.0:
						if Geometry2D.is_point_in_polygon(Vector2(x, row), poly) and Geometry2D.is_point_in_polygon(Vector2(x, row + 5.0), poly):
							_part("plain", Vector3(x, 0.036, row + 2.5), Vector3(0.12, 0.008, 5.0), Color(0.82, 0.82, 0.8))
						x += 2.6
					row += 11.5
			"area_highway_footway", "area_highway_path":
				_flat(poly, 0.034, "cobble", Color(0.62, 0.6, 0.57))

## Maize, as the fields stood in late September: rows of dry stalks one walks through.
func _maize(poly: PackedVector2Array) -> void:
	var box := Rect2(poly[0], Vector2.ZERO)
	for point in poly:
		box = box.expand(point)
	var row := box.position.y + 0.6
	while row < box.end.y:
		var crossings: Array[float] = []
		for i in range(poly.size()):
			var p := poly[i]
			var q := poly[(i + 1) % poly.size()]
			if (p.y <= row and q.y > row) or (q.y <= row and p.y > row):
				crossings.append(p.x + (row - p.y) / (q.y - p.y) * (q.x - p.x))
		crossings.sort()
		for k in range(0, crossings.size() - 1, 2):
			# (v0.96) Single plants now, as in Henry's photos: a stalk with its hanging dry
			# leaves, a cob, the tassel; a low dark band of leaves below them keeps the row
			# dense from afar. The plants are instances of a few made meshes (MultiMesh).
			var x := crossings[k] + 0.3
			if crossings[k + 1] - x > 1.0:
				_town_chunk(Vector2((x + crossings[k + 1]) * 0.5, row), "M")
				_part("lawn", Vector3((x + crossings[k + 1] - 0.3) * 0.5, 0.35, row), Vector3(crossings[k + 1] - 0.3 - x, 0.7, 0.3), _vary(Color(0.5, 0.42, 0.26), 0.03))
			while x < crossings[k + 1] - 0.3:
				var tile := Vector2i(floori(x / 40.0), floori(row / 40.0))
				if not maize_plants.has(tile):
					maize_plants[tile] = []
				var turn := random.randf() * TAU
				var high := random.randf_range(0.88, 1.12)
				var place := Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(random.randf_range(0.9, 1.1), high, random.randf_range(0.9, 1.1))), Vector3(x, 0, row + random.randf_range(-0.07, 0.07)))
				(maize_plants[tile] as Array).append(place)
				x += random.randf_range(0.2, 0.32)
		row += 0.78
	# (v0.96, the photos) A seam of weeds and grass along the field's edges, greener and
	# lower than the maize, with a few thistles and goldenrod in it.
	for i in range(poly.size()):
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		var long := p.distance_to(q)
		var inward := -_outward(poly, i)
		var at := 0.4
		while at < long:
			var spot := p.lerp(q, at / long) + inward * random.randf_range(-0.2, 0.3)
			_town_chunk(spot, "M")
			var tall := random.randf_range(0.5, 1.1)
			# A tuft: a few blades of tall grass leaning out from one spot.
			for blade in range(4):
				var lean := Basis(Vector3.UP, random.randf() * TAU) * Basis(Vector3.RIGHT, random.randf_range(0.1, 0.45))
				batch.ellipsoid(mats["lawn"], Vector3(spot.x, 0.0, spot.y) + lean * Vector3(0, tall * 0.5, 0), Vector3(0.06, tall * 0.5, 0.06), _vary(Color(0.58, 0.58, 0.32), 0.06), lean, 5, 3)
			if random.randf() < 0.12:
				_glow_ball(Vector3(spot.x, tall + 0.1, spot.y), 0.08, Color(0.9, 0.78, 0.2) if random.randf() < 0.6 else Color(0.6, 0.3, 0.6), 0.25)
			at += random.randf_range(0.6, 1.1)

## The maize of the map, by 40 m tiles: transforms of single plants (see _maize, _plant_maize).
var maize_plants: Dictionary = {}

## One maize plant of late September, 2.3 m tall: the stalk, eleven dry leaves hanging from
## it, a cob in its husk, the tassel; `seed_value` turns the leaves another way.
func _maize_mesh(seed_value: int) -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stalk := Color(0.64, 0.53, 0.32)
	var tall := 2.3
	# The stalk: four sides, tapering.
	for k in range(4):
		var a0 := TAU * k / 4.0
		var a1 := TAU * (k + 1) / 4.0
		var b0 := Vector3(cos(a0), 0, sin(a0)) * 0.022
		var b1 := Vector3(cos(a1), 0, sin(a1)) * 0.022
		var t0 := Vector3(cos(a0), 0, sin(a0)) * 0.01 + Vector3(0, tall, 0)
		var t1 := Vector3(cos(a1), 0, sin(a1)) * 0.01 + Vector3(0, tall, 0)
		_mesh_quad(tool, b0, b1, t1, t0, stalk)
	# Leaves: each a strip of three pieces, rising then hanging, narrowing to the tip.
	for k in range(11):
		var y := 0.25 + k * 0.15 + dice.randf_range(-0.04, 0.04)
		var turn := k * 2.4 + dice.randf_range(-0.4, 0.4)
		var out := Vector3(cos(turn), 0, sin(turn))
		var side := Vector3(-out.z, 0, out.x)
		var long := dice.randf_range(0.55, 0.85) * (1.0 - absf(k - 4.0) * 0.06)
		var rise := dice.randf_range(0.12, 0.3)
		var droop := dice.randf_range(0.25, 0.55)
		var tint := Color(0.72, 0.6, 0.38).lerp(Color(0.55, 0.42, 0.25), dice.randf()) if dice.randf() < 0.85 else Color(0.5, 0.52, 0.3)
		var points := [Vector3(0, y, 0), out * long * 0.35 + Vector3(0, y + rise, 0), out * long * 0.7 + Vector3(0, y + rise * 0.6 - droop * 0.3, 0), out * long + Vector3(0, y - droop, 0)]
		var widths := [0.05, 0.06, 0.04, 0.0]
		for i in range(3):
			var p: Vector3 = points[i]
			var q: Vector3 = points[i + 1]
			var wp: float = widths[i]
			var wq: float = widths[i + 1]
			_mesh_quad(tool, p - side * wp, p + side * wp, q + side * wq, q - side * wq, tint.darkened(0.05 * i))
	# The cob in its husk, leaning off the stalk, and the tassel at the top.
	var cob_turn := dice.randf() * TAU
	var lean := Vector3(cos(cob_turn), 0, sin(cob_turn)) * 0.05
	for k in range(4):
		var a0 := TAU * k / 4.0
		var a1 := TAU * (k + 1) / 4.0
		var low := Vector3(0, 1.05, 0) + lean * 0.4
		var high := Vector3(0, 1.3, 0) + lean * 1.4
		_mesh_quad(tool, low + Vector3(cos(a0), 0, sin(a0)) * 0.035, low + Vector3(cos(a1), 0, sin(a1)) * 0.035, high + Vector3(cos(a1), 0, sin(a1)) * 0.02, high + Vector3(cos(a0), 0, sin(a0)) * 0.02, Color(0.66, 0.55, 0.36))
	for k in range(5):
		var turn := TAU * k / 5.0 + dice.randf() * 0.5
		var tip := Vector3(cos(turn) * 0.16, tall + dice.randf_range(0.12, 0.26), sin(turn) * 0.16)
		var side := Vector3(-sin(turn), 0, cos(turn)) * 0.012
		_mesh_quad(tool, Vector3(0, tall - 0.05, 0) - side, Vector3(0, tall - 0.05, 0) + side, tip + side, tip - side, Color(0.8, 0.7, 0.45))
	tool.generate_normals()
	var mesh := tool.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.92
	mesh.surface_set_material(0, material)
	return mesh

func _mesh_quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	for point in [a, b, c, a, c, d]:
		tool.set_color(color)
		tool.add_vertex(point)

## The plants of the fields, as one MultiMesh per tile and kind, seen up to 150 m.
func _plant_maize() -> void:
	var kinds: Array[ArrayMesh] = [_maize_mesh(1), _maize_mesh(2), _maize_mesh(3)]
	for tile: Vector2i in maize_plants:
		var places: Array = maize_plants[tile]
		for kind in range(kinds.size()):
			var mine: Array = []
			for i in range(kind, places.size(), kinds.size()):
				mine.append(places[i])
			if mine.is_empty():
				continue
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.mesh = kinds[kind]
			many.instance_count = mine.size()
			for i in range(mine.size()):
				many.set_instance_transform(i, mine[i])
			var node := MultiMeshInstance3D.new()
			node.name = "Maize_%d_%d_%d" % [tile.x, tile.y, kind]
			node.multimesh = many
			node.visibility_range_end = 220.0
			node.visibility_range_end_margin = 20.0
			# (Their shadows only up close: a copy of the nearer tiles casts them, see below.)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
			var shade := MultiMeshInstance3D.new()
			shade.multimesh = many
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			shade.visibility_range_end = 70.0
			add_child(shade)

func _scrub(poly: PackedVector2Array) -> void:
	var box := Rect2(poly[0], Vector2.ZERO)
	for point in poly:
		box = box.expand(point)
	var count := mini(60, int(box.get_area() / 30.0))
	for i in range(count):
		var spot := Vector2(random.randf_range(box.position.x, box.end.x), random.randf_range(box.position.y, box.end.y))
		if not Geometry2D.is_point_in_polygon(spot, poly):
			continue
		var wide := random.randf_range(0.8, 1.8)
		batch.ellipsoid(mats["lawn"], Vector3(spot.x, wide * 0.4, spot.y), Vector3(wide, wide * 0.7, wide), _vary(Color(0.24, 0.32, 0.19), 0.04), Basis.IDENTITY, 7, 4)

## (v0.96) The red cycle lanes of the Sander Straße begin at the lights by the fire station.
const RED_LANES_FROM := -39.0
const ROAD_TOP := {"primary": 0.05, "unclassified": 0.046, "residential": 0.044, "service": 0.04, "track": 0.038, "footway": 0.036, "path": 0.036}

func _lay_roads() -> void:
	for road in town.get("roads", []):
		var kind := str(road.type)
		var top := float(ROAD_TOP.get(kind, 0.04))
		var wide := float(road.width)
		var material := "asphalt"
		var color := Color(0.3, 0.3, 0.31)
		if kind == "track":
			material = "gravel"
			color = Color(0.6, 0.57, 0.52)
		elif kind in ["footway", "path"]:
			material = "cobble"
			color = Color(0.58, 0.56, 0.53)
			wide = minf(wide, 2.2)
		var points: Array = road.points
		# (v0.96) The Sander Straße goes on west, under the railway bridge.
		if str(road.name) == "Sander Straße" and _v2(points[points.size() - 1]).is_equal_approx(Vector2(-107.9, 47.6)):
			points = points + [[-130.0, 49.0], [-160.0, 50.0], [-230.0, 51.5]]
			# (Where the red lanes end, at the lights by the fire station.)
			for i in range(points.size() - 1):
				if _v2(points[i]).x > RED_LANES_FROM and _v2(points[i + 1]).x < RED_LANES_FROM:
					var cut := _v2(points[i]).lerp(_v2(points[i + 1]), (_v2(points[i]).x - RED_LANES_FROM) / (_v2(points[i]).x - _v2(points[i + 1]).x))
					points.insert(i + 1, [cut.x, cut.y])
					break
		# (v0.96) The service way from the works' yard ran on through 13c's garden to the drive:
		# it ends before the works now and turns down to the street.
		if kind == "service" and points.size() > 3 and _v2(points[0]).is_equal_approx(Vector2(-62.4, 26.3)):
			points = [points[0], points[1], [-19.8, 33.5], [-20.2, 40.0]]
		for i in range(points.size() - 1):
			var p := _v2(points[i])
			var q := _v2(points[i + 1])
			_town_chunk((p + q) * 0.5, "R")
			_along(material, p, q, wide, top - 0.08, top, color)
			batch.cylinder(mats[material], Vector3(q.x, top - 0.08, q.y), wide * 0.5, wide * 0.5, 0.08, color, 14)
			if i == 0:
				batch.cylinder(mats[material], Vector3(p.x, top - 0.08, p.y), wide * 0.5, wide * 0.5, 0.08, color, 14)
			# The street's markings: a dashed middle line, and the red cycle lanes of the
			# Sander Straße.
			if kind in ["primary", "unclassified"] and not bool(road.ring) and wide >= 5.5:
				_dashes(p, q, top)
				if str(road.name) == "Sander Straße" and minf(p.x, q.x) < RED_LANES_FROM - 0.5:
					# (v0.96, Street View) West of the fire station's lights the street has no red
					# lanes, only dashed white lines along its edges (the cycle path runs apart).
					var edge := Vector2(-(q - p).y, (q - p).x).normalized() * (wide * 0.5 - 0.35)
					for s in [-1.0, 1.0]:
						var long_edge := p.distance_to(q)
						var step_edge := (q - p) / long_edge
						var at_edge := 0.5
						while at_edge + 1.5 < long_edge:
							_along("plain", p + step_edge * at_edge + edge * s, p + step_edge * (at_edge + 1.5) + edge * s, 0.12, top - 0.01, top + 0.006, Color(0.85, 0.85, 0.8))
							at_edge += 3.0
				elif str(road.name) == "Sander Straße":
					var side := Vector2(-(q - p).y, (q - p).x).normalized() * (wide * 0.5 - 0.9)
					for s in [-1.0, 1.0]:
						_along("asphalt", p + side * s, q + side * s, 1.2, top - 0.02, top + 0.004, Color(0.55, 0.16, 0.13))
						# (v0.96) The white bicycles painted on the lanes, every 45 m or so.
						var long := p.distance_to(q)
						var at := 12.0
						while at < long - 2.0:
							_bike_sign(p.lerp(q, at / long) + side * s, (q - p).normalized() * s, top + 0.012)
							at += 45.0
	# (v0.96, the photos from the drive) The old asphalt of the Sander Straße: cracks sealed
	# with black bitumen, a few patches of newer grey.
	var cracks := RandomNumberGenerator.new()
	cracks.seed = 4413
	for k in range(34):
		var at := Vector2(cracks.randf_range(-45.0, 90.0), cracks.randf_range(39.6, 45.6))
		_town_chunk(at, "R")
		var heading := cracks.randf() * TAU
		for s in range(cracks.randi_range(3, 7)):
			heading += cracks.randf_range(-0.7, 0.7)
			var next := at + Vector2(cos(heading), sin(heading)) * cracks.randf_range(0.5, 1.3)
			if next.y < 39.4 or next.y > 45.8:
				break
			_along("plain", at, next, 0.05, 0.051, 0.0575, Color(0.13, 0.13, 0.14))
			at = next
	for k in range(7):
		var at := Vector2(cracks.randf_range(-40.0, 85.0), cracks.randf_range(40.5, 44.5))
		_part("asphalt", Vector3(at.x, 0.052, at.y), Vector3(cracks.randf_range(1.2, 3.5), 0.006, cracks.randf_range(0.8, 1.8)), Color(0.24, 0.24, 0.25), Vector3(0, cracks.randf_range(-20, 20), 0))
	var ring: Dictionary = town.get("roundabout", {})
	if not ring.is_empty():
		var centre := _v2(ring.centre)
		var radius := float(ring.radius)
		_town_chunk(centre, "R")
		batch.cylinder(mats["asphalt"], Vector3(centre.x, -0.02, centre.y), radius + 4.2, radius + 4.2, 0.072, Color(0.3, 0.3, 0.31), 40)
		batch.cylinder(mats["granite"], Vector3(centre.x, 0, centre.y), radius - 3.4, radius - 3.4, 0.22, Color(0.7, 0.7, 0.68), 36)
		batch.cylinder(mats["lawn"], Vector3(centre.x, 0, centre.y), radius - 3.8, radius - 3.8, 0.26, Color(0.32, 0.42, 0.26), 36)
		# What stands in the middle: a big stone and three young trees.
		batch.ellipsoid(mats["stonewall"], Vector3(centre.x, 1.1, centre.y), Vector3(1.3, 1.15, 0.9), Color(0.6, 0.58, 0.54), Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.1), 12, 8)
		for k in range(3):
			var turn := TAU * k / 3.0 + 0.4
			_tree(Vector3(centre.x + cos(turn) * 7.0, 0.26, centre.y + sin(turn) * 7.0), random.randf_range(7.0, 9.0))
		_round_solid(Vector3(centre.x, 0, centre.y), radius - 3.4, 0.6)
		# (v0.96) Low shrubs and a ring of autumn flowers round the stone.
		for k in range(14):
			var turn := TAU * k / 14.0
			var at := Vector3(centre.x + cos(turn) * (radius - 5.2), 0.26, centre.y + sin(turn) * (radius - 5.2))
			batch.ellipsoid(mats["lawn"], at + Vector3(0, 0.35, 0), Vector3(0.7, 0.4, 0.7), _vary(Color(0.24, 0.36, 0.2), 0.04), Basis.IDENTITY, 8, 5)
			for f in range(3):
				var bloom := at + Vector3(random.randf_range(-0.9, 0.9), 0.15, random.randf_range(-0.9, 0.9))
				batch.ellipsoid(mats["plain"], bloom, Vector3(0.12, 0.08, 0.12), [Color(0.85, 0.3, 0.15), Color(0.9, 0.75, 0.2), Color(0.6, 0.2, 0.5)][(k + f) % 3], Basis.IDENTITY, 6, 4)

## A bicycle painted on a cycle lane: two wheels and the frame, `way` along the lane.
func _bike_sign(at: Vector2, way: Vector2, top: float) -> void:
	var white := Color(0.88, 0.88, 0.85)
	var red := Color(0.55, 0.16, 0.13)
	for k in [-1.0, 1.0]:
		var wheel: Vector2 = at + way * float(k) * 0.42
		batch.cylinder(mats["plain"], Vector3(wheel.x, top - 0.004, wheel.y), 0.24, 0.24, 0.004, white, 16)
		batch.cylinder(mats["plain"], Vector3(wheel.x, top - 0.002, wheel.y), 0.19, 0.19, 0.004, red, 16)
	for bar in [[Vector2(-0.42, 0.0), Vector2(0.0, 0.18)], [Vector2(0.0, 0.18), Vector2(0.42, 0.0)], [Vector2(-0.1, 0.24), Vector2(0.18, 0.24)], [Vector2(0.0, 0.18), Vector2(-0.12, 0.3)]]:
		var a: Vector2 = bar[0]
		var b: Vector2 = bar[1]
		var side := Vector2(-way.y, way.x)
		var pa := at + way * a.x + side * a.y
		var pb := at + way * b.x + side * b.y
		_along("plain", pa, pb, 0.05, top - 0.002, top + 0.003, white)

func _dashes(p: Vector2, q: Vector2, top: float) -> void:
	var span := q - p
	var long := span.length()
	if long < 4.0:
		return
	var step := span / long
	var at := 1.0
	while at + 3.0 < long:
		_along("plain", p + step * at, p + step * (at + 3.0), 0.12, top - 0.01, top + 0.006, Color(0.85, 0.85, 0.8))
		at += 9.0

# ---------------------------------------------------------------- buildings

func _lay_buildings(only_id: String = "") -> void:
	var index := 0
	for entry in town.get("buildings", []):
		index += 1
		if only_id != "" and str(entry.id) != only_id:
			continue
		var role := str(entry.role)
		if role in ["house", "works"]:
			continue
		# (v0.96) 13c (filed as 13d) and No. 13 are built after the photos: _lay_neighbours.
		if str(entry.street) == "Sander Straße" and str(entry.number) in ["13", "13d"]:
			continue
		var poly := _poly(entry.points)
		if poly.size() < 3:
			continue
		var kind := str(entry.kind)
		var levels := int(entry.levels)
		var number := str(entry.number)
		# (v0.96, aerial photo) The big unnamed buildings by the works are its halls: grey
		# ribbed metal, sectional doors, rows of solar panels on the flat roofs.
		var area := absf(_poly_area(poly))
		if kind == "yes" and str(entry.name) == "" and (number == "13b" or (number == "" and area > 300.0)) and _centroid(poly).x < 0.0:
			_town_chunk(_centroid(poly), "B")
			_hall_shell(poly, 6.6 if area > 600.0 else (4.9 if number == "13b" else 5.4))
			if number == "13b":
				_house_number(poly, number)
				_office_front(poly)
			continue
		var wall_color: Color = WALL_COLORS[index % WALL_COLORS.size()]
		var roof_color: Color = ROOF_COLORS[index % ROOF_COLORS.size()]
		var tall := 6.0
		var roof := "gable"
		match kind:
			"retail":
				tall = 5.2
				roof = "flat"
				wall_color = Color(0.78, 0.78, 0.76)
			"fire_station":
				tall = 7.0
				roof = "flat"
				wall_color = Color(0.93, 0.93, 0.91)
			"apartments":
				tall = 3.0 * maxi(levels, 3) + 0.6
				roof = "flat"
			"garage":
				tall = 2.8
				roof = "flat"
			"roof":
				roof = "canopy"
			_:
				if levels > 0:
					tall = 2.9 * levels + 0.4
		if number == "13b":
			# (v0.96) The Bergheimers' older hall: grey, like the works.
			wall_color = Color(0.76, 0.78, 0.8)
		if number == "13d":
			# The double garage before 13a, flat-roofed and white.
			tall = 2.9
			roof = "flat"
			wall_color = Color(0.92, 0.92, 0.9)
		if poly.size() != 4 and roof == "gable":
			roof = "flat"
		_town_chunk(_centroid(poly), "B")
		if roof == "canopy":
			_canopy(poly)
			continue
		# (v0.96) The fire station after the photos: low, white, a hipped roof (_fire_station).
		if kind == "fire_station":
			fire_poly = poly
			continue
		# (v0.96) The shops of the street: a glass front to the car park, a canopy over the
		# door, a band in the shop's colour; the garden centre has glasshouses (aerial photo).
		if kind == "retail":
			_shop_shell(poly, tall, str(entry.name))
			if str(entry.name) != "":
				_sign(poly, str(entry.name).to_upper(), tall)
			continue
		_house_shell(poly, tall, roof, wall_color, roof_color, kind in ["retail", "fire_station"] or str(entry.name) != "")
		if number == "13d":
			_garage_doors(poly)
		if str(entry.name) != "" and kind != "fire_station":
			_sign(poly, str(entry.name).to_upper(), tall)
		elif number != "" and str(entry.street) != "":
			_house_number(poly, number)

func _poly_area(poly: PackedVector2Array) -> float:
	var sum := 0.0
	for i in range(poly.size()):
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		sum += p.x * q.y - q.x * p.y
	return sum * 0.5

## A hall of the gate maker: grey ribbed metal, a blue band under the roof edge, sectional
## doors in blue-grey on the side to the street, a few windows high up, solar panels in rows.
func _hall_shell(poly: PackedVector2Array, tall: float) -> void:
	var n := poly.size()
	var front := _street_side(poly)
	for i in range(n):
		var p := poly[i]
		var q := poly[(i + 1) % n]
		var out := _outward(poly, i)
		var long := p.distance_to(q)
		_face(p, q, 0.0, tall, out, "cladding", _vary(Color(0.78, 0.8, 0.82), 0.012))
		_face(p + out * 0.03, q + out * 0.03, 0.0, 0.35, out, "beton", Color(0.5, 0.5, 0.5))
		_face(p + out * 0.04, q + out * 0.04, tall - 0.4, tall - 0.2, out, "plain", Color(0.18, 0.32, 0.55))
		if long < 5.0:
			continue
		var step := (q - p) / long
		var yaw := atan2(-step.y, step.x)
		var count := floori(long / 6.0)
		for k in range(count):
			var at := p + step * ((k + 0.5) * long / count) + out * 0.05
			if i == front and k % 2 == 0 and tall > 5.0:
				batch.box(mats["shutter"], Vector3(at.x, 2.0, at.y), Vector3(4.0, 4.0, 0.06), Color(0.42, 0.45, 0.62), Basis(Vector3.UP, yaw))
			else:
				batch.box(mats["plain"], Vector3(at.x, tall - 1.4, at.y), Vector3(2.2, 0.8, 0.05), Color(0.12, 0.16, 0.2), Basis(Vector3.UP, yaw))
	_flat(poly, tall + 0.02, "beton", Color(0.48, 0.48, 0.48))
	# Solar panels in rows over the roof (inside the footprint only).
	var box := Rect2(poly[0], Vector2.ZERO)
	for point in poly:
		box = box.expand(point)
	var z := box.position.y + 2.0
	while z < box.end.y - 2.0:
		var x := box.position.x + 1.5
		while x < box.end.x - 1.5:
			if Geometry2D.is_point_in_polygon(Vector2(x, z), poly) and Geometry2D.is_point_in_polygon(Vector2(x + 1.0, z + 1.2), poly):
				_part("plate", Vector3(x + 0.5, tall + 0.35, z + 0.6), Vector3(1.0, 0.04, 1.7), Color(0.1, 0.13, 0.24), Vector3(-15, 0, 0))
			x += 1.1
		z += 3.2
	_solid_footprint(poly, tall + 0.5)

## (Street View) The works' office towards the street: two storeys of windows framed in
## blue, two big banners of gates between them, a glass door.
func _office_front(poly: PackedVector2Array) -> void:
	var i := _street_side(poly)
	var p := poly[i]
	var q := poly[(i + 1) % poly.size()]
	var out := _outward(poly, i)
	var long := p.distance_to(q)
	var step := (q - p) / long
	var turn := Basis(Vector3.UP, atan2(-step.y, step.x))
	var o3 := Vector3(out.x, 0, out.y)
	for k in range(4):
		var at := p + step * (long * (0.15 + k * 0.23)) + out * 0.06
		for y: float in [1.5, 3.9]:
			batch.box(mats["plain"], Vector3(at.x, y, at.y), Vector3(1.9, 1.5, 0.04), Color(0.2, 0.32, 0.6), turn)
			batch.box(mats["plain"], Vector3(at.x, y, at.y) + o3 * 0.02, Vector3(1.7, 1.3, 0.03), Color(0.12, 0.15, 0.2), turn)
	for k in range(2):
		var at := p + step * (long * (0.26 + k * 0.46)) + out * 0.1
		batch.box(mats["plain"], Vector3(at.x, 2.9, at.y), Vector3(1.6, 2.6, 0.03), Color(0.95, 0.93, 0.9), turn)
		batch.box(mats["plain"], Vector3(at.x, 3.85, at.y) + o3 * 0.02, Vector3(1.4, 0.5, 0.02), Color(0.75, 0.15, 0.12), turn)
		batch.box(mats["plain"], Vector3(at.x, 2.5, at.y) + o3 * 0.02, Vector3(1.3, 1.2, 0.02), Color(0.55, 0.5, 0.45), turn)
	var door := p + step * (long * 0.5) + out * 0.06
	_glow_box(Vector3(door.x, 1.1, door.y), Vector3(1.6, 2.2, 0.03), Color("cfe0ef"), 1.0, turn)

## The colour band of each shop (made-up names, see tools/make_appenweier.js).
const SHOP_COLOURS := {"Drogerie Hellwig": Color(0.1, 0.45, 0.6), "Frischmarkt Krone": Color(0.95, 0.75, 0.1), "Gärtnerei Lindenhof": Color(0.2, 0.5, 0.25)}

## A shop nobody enters: walls of grey metal panels, a dark attic band in its colour, on
## the side to the street (or the car park) a glass front with mullions and a canopy, lit
## from within at night; flat roof with plant on it. The garden centre gets glasshouses.
func _shop_shell(poly: PackedVector2Array, tall: float, title: String) -> void:
	var n := poly.size()
	var colour: Color = SHOP_COLOURS.get(title, Color(0.6, 0.15, 0.12))
	var front := _street_side(poly)
	for i in range(n):
		var p := poly[i]
		var q := poly[(i + 1) % n]
		var out := _outward(poly, i)
		var long := p.distance_to(q)
		_face(p, q, 0.0, tall, out, "cladding", _vary(Color(0.8, 0.81, 0.82), 0.01))
		_face(p + out * 0.03, q + out * 0.03, 0.0, 0.4, out, "beton", Color(0.5, 0.5, 0.5))
		_face(p + out * 0.04, q + out * 0.04, tall - 0.7, tall + 0.5, out, "plain", Color(0.24, 0.25, 0.27))
		_face(p + out * 0.05, q + out * 0.05, tall - 0.55, tall - 0.3, out, "plain", colour)
		if i != front or long < 6.0:
			# A service door now and then.
			if long > 12.0:
				var door := p.lerp(q, 0.8) + out * 0.04
				var yaw := atan2(-(q - p).y, (q - p).x)
				batch.box(mats["plate"], Vector3(door.x, 1.1, door.y), Vector3(1.2, 2.2, 0.05), Color(0.5, 0.52, 0.54), Basis(Vector3.UP, yaw))
			continue
		# The glass front over the middle of the side, its mullions, the canopy.
		var a := p.lerp(q, 0.18) + out * 0.05
		var b := p.lerp(q, 0.82) + out * 0.05
		var step := (b - a).normalized()
		var yaw := atan2(-step.y, step.x)
		var glass_long := a.distance_to(b)
		var mid := (a + b) * 0.5
		_glow_box(Vector3(mid.x, 1.6, mid.y), Vector3(glass_long, 2.9, 0.04), Color("dfeeff"), 1.6, Basis(Vector3.UP, yaw))
		for k in range(int(glass_long / 1.6) + 1):
			var at := a + step * k * glass_long / int(glass_long / 1.6) + out * 0.03
			batch.box(mats["metal"], Vector3(at.x, 1.6, at.y), Vector3(0.08, 3.0, 0.08), Color(0.3, 0.32, 0.34), Basis(Vector3.UP, yaw))
		batch.box(mats["metal"], Vector3(mid.x, 3.1, mid.y) + Vector3(out.x, 0, out.y) * 0.03, Vector3(glass_long, 0.1, 0.1), Color(0.3, 0.32, 0.34), Basis(Vector3.UP, yaw))
		var porch := mid + out * 1.6
		batch.box(mats["plate"], Vector3(porch.x, 3.3, porch.y), Vector3(6.0, 0.2, 3.2), Color(0.85, 0.86, 0.86), Basis(Vector3.UP, yaw))
		batch.box(mats["plain"], Vector3(porch.x, 3.18, porch.y), Vector3(6.0, 0.04, 3.2), colour, Basis(Vector3.UP, yaw))
		for s in [-1.0, 1.0]:
			var post: Vector2 = porch + step * s * 2.8 + out * 1.4
			batch.cylinder(mats["metal"], Vector3(post.x, 0, post.y), 0.08, 0.08, 3.2, Color(0.35, 0.36, 0.38), 8)
			_round_solid(Vector3(post.x, 0, post.y), 0.1, 3.2)
		_light(Vector3(porch.x, 3.0, porch.y), Color("eef4ff"), 1.2, 10.0, false, 0.0, 0.5, 90.0)
	_flat(poly, tall + 0.02, "beton", Color(0.4, 0.4, 0.41))
	# Plant on the roof.
	var middle := _centroid(poly)
	_part("metal", Vector3(middle.x, tall + 0.6, middle.y), Vector3(3.0, 1.2, 1.8), Color(0.6, 0.62, 0.62))
	_part("metal", Vector3(middle.x + 4.0, tall + 0.4, middle.y + 2.0), Vector3(1.4, 0.8, 1.4), Color(0.55, 0.57, 0.58))
	_solid_footprint(poly, tall + 0.5)
	if title.begins_with("Gärtnerei"):
		_glasshouses(poly, tall)

## Rows of glasshouses beside the garden centre (white frames, glass ridges).
func _glasshouses(poly: PackedVector2Array, tall: float) -> void:
	var box := Rect2(poly[0], Vector2.ZERO)
	for point in poly:
		box = box.expand(point)
	var glass := Color(0.75, 0.85, 0.85)
	# (East of the shop, between it and the track.)
	var x := box.end.x + 3.0
	var row := 0
	while row < 4:
		var z0 := box.position.y + 6.0
		var z1 := box.end.y - 2.0
		var span := 7.0
		for s in [0.0, span]:
			_part("plain", Vector3(x + s, 1.3, (z0 + z1) * 0.5), Vector3(0.06, 2.6, z1 - z0), Color(0.92, 0.92, 0.9))
		batch.quad(mats["pane"], Vector3(x, 2.6, z0), Vector3(x, 2.6, z1), Vector3(x + span * 0.5, 3.9, z1), Vector3(x + span * 0.5, 3.9, z0), glass)
		batch.quad(mats["pane"], Vector3(x + span, 2.6, z1), Vector3(x + span, 2.6, z0), Vector3(x + span * 0.5, 3.9, z0), Vector3(x + span * 0.5, 3.9, z1), glass)
		_part("plain", Vector3(x + span * 0.5, 3.92, (z0 + z1) * 0.5), Vector3(0.08, 0.08, z1 - z0), Color(0.92, 0.92, 0.9))
		for z in range(int(z0), int(z1), 3):
			_part("plain", Vector3(x + span * 0.5, 2.6, z), Vector3(span, 0.05, 0.05), Color(0.92, 0.92, 0.9))
		_part("pane", Vector3(x + span * 0.5, 1.3, z0), Vector3(span, 2.6, 0.02), glass)
		_solid(Vector3(x + span * 0.5, 1.6, (z0 + z1) * 0.5), Vector3(span, 3.2, z1 - z0))
		x += span + 0.6
		row += 1

## Walls, windows, a roof and a body for a building nobody enters.
func _house_shell(poly: PackedVector2Array, tall: float, roof: String, wall_color: Color, roof_color: Color, shop: bool) -> void:
	var n := poly.size()
	for i in range(n):
		var p := poly[i]
		var q := poly[(i + 1) % n]
		var out := _outward(poly, i)
		_face(p, q, 0.0, tall, out, "plaster", _vary(wall_color, 0.015))
		# A plinth, and the windows of every storey.
		_face(p + out * 0.03, q + out * 0.03, 0.0, 0.45, out, "beton", wall_color.darkened(0.35))
		var long := p.distance_to(q)
		# (A garage has no windows.)
		if long < 2.5 or tall < 3.2:
			continue
		var step := (q - p) / long
		var storeys := maxi(1, floori((tall - 0.6) / 2.9))
		var count := floori(long / (5.0 if shop else 3.2))
		for k in range(count):
			var at := (k + 0.5) * long / count
			for s in range(storeys):
				var base := 0.9 + s * 2.9
				var mid := p + step * at + out * 0.04
				var yaw := atan2(-step.y, step.x)
				var wide := 2.8 if shop and s == 0 else 1.15
				var high := 2.2 if shop and s == 0 else 1.3
				if shop and s == 0:
					base = 0.5
				var centre := Vector3(mid.x, base + high * 0.5, mid.y)
				if random.randf() < (0.22 if shop else 0.12):
					_glow_box(centre, Vector3(wide, high, 0.05), Color("ffcf8f") if not shop else Color("dff0ff"), 2.2 if not shop else 3.0, Basis(Vector3.UP, yaw))
				else:
					batch.box(mats["plain"], centre, Vector3(wide, high, 0.05), Color(0.06, 0.07, 0.09), Basis(Vector3.UP, yaw))
				# Shutters half down on the houses.
				if not shop and random.randf() < 0.5:
					batch.box(mats["plain"], centre + Vector3(0, high * 0.3, 0) + Vector3(out.x, 0, out.y) * 0.02, Vector3(wide, high * 0.4, 0.05), Color(0.55, 0.55, 0.53), Basis(Vector3.UP, yaw))
	match roof:
		"gable":
			_gable_roof(poly, tall, wall_color, roof_color)
			# (v0.96) A chimney through the roof, and the front door under a small canopy on
			# the side to the street: the houses of the village, not boxes.
			if not shop:
				var middle := _centroid(poly)
				var short_side := minf(poly[0].distance_to(poly[1]), poly[1].distance_to(poly[2]))
				var rise := short_side * 0.5 * tan(deg_to_rad(PITCH))
				_part("plaster", Vector3(middle.x + 1.2, tall + rise * 0.75, middle.y + 0.8), Vector3(0.6, rise * 0.9, 0.6), Color(0.55, 0.52, 0.5))
				_part("metal", Vector3(middle.x + 1.2, tall + rise * 1.2 + 0.05, middle.y + 0.8), Vector3(0.7, 0.08, 0.7), Color(0.3, 0.3, 0.3))
				var front := _street_side(poly)
				var fp := poly[front]
				var fq := poly[(front + 1) % n]
				var fout := _outward(poly, front)
				var door := fp.lerp(fq, 0.5) + fout * 0.04
				var dyaw := atan2(-(fq - fp).y, (fq - fp).x)
				batch.box(mats["panelwood"], Vector3(door.x, 1.05, door.y), Vector3(1.0, 2.1, 0.05), Color(0.38, 0.27, 0.18), Basis(Vector3.UP, dyaw))
				batch.box(mats["plate"], Vector3(door.x + fout.x * 0.5, 2.4, door.y + fout.y * 0.5), Vector3(1.6, 0.06, 1.0), Color(0.8, 0.8, 0.78), Basis(Vector3.UP, dyaw))
				_glow_ball(Vector3(door.x + fout.x * 0.12 + (fq - fp).normalized().x * 0.8, 1.9, door.y + fout.y * 0.12 + (fq - fp).normalized().y * 0.8), 0.09, Color("ffe0a8"), 3.0)
		_:
			_flat(poly, tall + 0.02, "beton", Color(0.36, 0.36, 0.37))
			for i in range(n):
				var out := _outward(poly, i)
				_face(poly[i], poly[(i + 1) % n], tall, tall + 0.5, out, "plaster", wall_color.darkened(0.08))
				_face(poly[i] - out * 0.25, poly[(i + 1) % n] - out * 0.25, tall, tall + 0.5, -out, "plaster", wall_color.darkened(0.2))
	_solid_footprint(poly, tall + 0.5)

## A saddle roof over four corners: the ridge along the longer sides.
func _gable_roof(poly: PackedVector2Array, tall: float, wall_color: Color, roof_color: Color) -> void:
	var start := 0 if poly[0].distance_to(poly[1]) >= poly[1].distance_to(poly[2]) else 1
	var a := poly[start]
	var b := poly[(start + 1) % 4]
	var c := poly[(start + 2) % 4]
	var d := poly[(start + 3) % 4]
	var m1 := (a + d) * 0.5
	var m2 := (b + c) * 0.5
	var rise := a.distance_to(d) * 0.5 * tan(deg_to_rad(PITCH))
	_roof(a, b, m2, m1, tall, rise, roof_color)
	_roof(c, d, m1, m2, tall, rise, roof_color)
	for gable in [[a, d, m1], [b, c, m2]]:
		var p: Vector2 = gable[0]
		var q: Vector2 = gable[1]
		var top: Vector2 = gable[2]
		var out := (top - ((m1 if top == m2 else m2))).normalized()
		var pa := Vector3(p.x, tall, p.y)
		var pb := Vector3(q.x, tall, q.y)
		var pt := Vector3(top.x, tall + rise, top.y)
		if (pb - pa).cross(pt - pa).dot(Vector3(out.x, 0, out.y)) < 0.0:
			batch.triangle(mats["plaster"], pa, pt, pb, wall_color)
		else:
			batch.triangle(mats["plaster"], pa, pb, pt, wall_color)

## One plane of a saddle roof from its eave (p, q) up to the ridge (r_q, r_p), a little
## beyond the walls all round, as a slab with an underside.
func _roof(p: Vector2, q: Vector2, r_q: Vector2, r_p: Vector2, tall: float, rise: float, color: Color) -> void:
	var down := (p - r_p).normalized()
	var along := (q - p).normalized()
	var over := 0.45
	var e0 := Vector3(p.x, tall, p.y) + Vector3(down.x, 0, down.y) * over - Vector3(along.x, 0, along.y) * 0.3 - Vector3(0, over * tan(deg_to_rad(PITCH)), 0)
	var e1 := Vector3(q.x, tall, q.y) + Vector3(down.x, 0, down.y) * over + Vector3(along.x, 0, along.y) * 0.3 - Vector3(0, over * tan(deg_to_rad(PITCH)), 0)
	var t1 := Vector3(r_q.x, tall + rise, r_q.y) + Vector3(along.x, 0, along.y) * 0.3
	var t0 := Vector3(r_p.x, tall + rise, r_p.y) - Vector3(along.x, 0, along.y) * 0.3
	var up := (e1 - e0).cross(t0 - e0)
	if up.y < 0.0:
		batch.quad(mats["slate"], e0, t0, t1, e1, color)
		batch.quad(mats["slate"], e0 - Vector3(0, 0.12, 0), e1 - Vector3(0, 0.12, 0), t1 - Vector3(0, 0.12, 0), t0 - Vector3(0, 0.12, 0), color.darkened(0.4))
	else:
		batch.quad(mats["slate"], e0, e1, t1, t0, color)
		batch.quad(mats["slate"], e0 - Vector3(0, 0.12, 0), t0 - Vector3(0, 0.12, 0), t1 - Vector3(0, 0.12, 0), e1 - Vector3(0, 0.12, 0), color.darkened(0.4))
	# The red-brown board along the eave.
	_along("panelwood", Vector2(e0.x, e0.z), Vector2(e1.x, e1.z), 0.06, e0.y - 0.22, e0.y + 0.02, Color(0.45, 0.16, 0.12))

## A roof on posts (over the trolleys of the market).
func _canopy(poly: PackedVector2Array) -> void:
	_flat(poly, 3.6, "plate", Color(0.5, 0.52, 0.54))
	var under := poly.duplicate()
	under.reverse()
	_flat(under, 3.5, "plate", Color(0.3, 0.32, 0.33))
	for point in poly:
		var inward := (_centroid(poly) - point).normalized() * 0.3
		batch.cylinder(mats["metal"], Vector3(point.x + inward.x, 0, point.y + inward.y), 0.08, 0.08, 3.5, Color(0.25, 0.27, 0.28), 8)
		_round_solid(Vector3(point.x + inward.x, 0, point.y + inward.y), 0.1, 3.5)

func _street_side(poly: PackedVector2Array) -> int:
	# The side that looks most towards the Sander Straße.
	var middle := _centroid(poly)
	var want := Vector2(0, 1) if middle.y < 43.0 else Vector2(0, -1)
	var best := 0
	var score := -INF
	for i in range(poly.size()):
		var long := poly[i].distance_to(poly[(i + 1) % poly.size()])
		var value := _outward(poly, i).dot(want) * 2.0 + minf(long, 20.0) * 0.05
		if value > score:
			score = value
			best = i
	return best

func _sign(poly: PackedVector2Array, title: String, tall: float) -> void:
	var i := _street_side(poly)
	var out := _outward(poly, i)
	var mid := (poly[i] + poly[(i + 1) % poly.size()]) * 0.5 + out * 0.12
	var plate_yaw := atan2(-(poly[(i + 1) % poly.size()] - poly[i]).y, (poly[(i + 1) % poly.size()] - poly[i]).x)
	var high := minf(tall - 0.7, 4.2)
	batch.box(mats["plain"], Vector3(mid.x, high, mid.y), Vector3(minf(title.length() * 0.42 + 0.8, 14.0), 0.9, 0.06), Color(0.12, 0.14, 0.16), Basis(Vector3.UP, plate_yaw))
	var label := lettering(title, Vector3(mid.x + out.x * 0.05, high, mid.y + out.y * 0.05), 96, Color("f2e6c4"))
	label.rotation.y = atan2(out.x, out.y)
	_light(Vector3(mid.x + out.x * 1.2, high + 0.6, mid.y + out.y * 1.2), Color("ffe2b0"), 0.9, 6.0, false, 0.0, 0.4, 80.0)

func _house_number(poly: PackedVector2Array, number: String) -> void:
	var i := _street_side(poly)
	var out := _outward(poly, i)
	var mid := (poly[i] + poly[(i + 1) % poly.size()]) * 0.5 + out * 0.08
	var label := lettering(number, Vector3(mid.x, 2.4, mid.y), 60, Color("e8e2d0"))
	label.rotation.y = atan2(out.x, out.y)

func _garage_doors(poly: PackedVector2Array) -> void:
	# Two up-and-over doors on the side towards the house.
	var best := 0
	var score := -INF
	for i in range(4):
		var value := _outward(poly, i).dot(Vector2(0, -1))
		if value > score:
			score = value
			best = i
	var p := poly[best]
	var q := poly[(best + 1) % 4]
	var out := _outward(poly, best)
	for k in range(2):
		var a := p.lerp(q, 0.08 + k * 0.47)
		var b := p.lerp(q, 0.47 + k * 0.47)
		_face(a + out * 0.03, b + out * 0.03, 0.0, 2.2, out, "shutter", Color(0.86, 0.86, 0.84))

func _lay_walls() -> void:
	for entry in town.get("walls", []):
		var points: Array = entry.points
		for i in range(points.size() - 1):
			var p := _v2(points[i])
			var q := _v2(points[i + 1])
			_town_chunk((p + q) * 0.5, "W")
			match str(entry.kind):
				"hedge":
					_along("lawn", p, q, 0.9, 0.0, 1.7, Color(0.2, 0.3, 0.18), true)
				"tree_row":
					var long := p.distance_to(q)
					for k in range(maxi(1, floori(long / 8.0))):
						var spot := p.lerp(q, (k + 0.5) / maxf(1.0, floorf(long / 8.0)))
						_tree(Vector3(spot.x, 0, spot.y), random.randf_range(9.0, 13.0))
				_:
					_along("stonewall", p, q, 0.35, 0.0, 1.3, Color(0.66, 0.64, 0.6), true)

func _tree(pos: Vector3, tall: float, trunk: bool = true) -> void:
	# (Not the dead ones: these are the trees of a village street.)
	var id: String = TREE_MODELS[random.randi() % 7]
	_model(id, pos, random.randf() * TAU, {"height": tall, "solid": false, "tint": TREE_TINT, "far": 170.0, "shadows": trunk})
	if trunk:
		_round_solid(pos, 0.3, 3.0)

func _lay_trees() -> void:
	for point in town.get("trees", []):
		var spot := _v2(point)
		if HOUSE.grow(1.0).has_point(spot) or WORKS.grow(1.0).has_point(spot):
			continue
		_tree(Vector3(spot.x, 0, spot.y), random.randf_range(9.0, 14.0))

## The street lamps of the map, and more of them along the Sander Straße.
func _lay_lamps() -> void:
	var spots: Array[Vector2] = []
	for point in town.get("lamps", []):
		spots.append(_v2(point))
	# (One stands right beside the drive, as in the photos.)
	var x := DRIVE_X + 3.4
	while x - 34.0 > map_bounds.position.x + 8.0:
		x -= 34.0
	while x < 225.0:
		spots.append(Vector2(x, 38.6))
		x += 34.0
	for spot in spots:
		# (None under the railway bridge.)
		if absf(spot.x - RAIL_CROSSING.x) < 14.0:
			continue
		_town_chunk(spot, "L")
		_street_lamp(Vector3(spot.x, 0, spot.y))

func _street_lamp(pos: Vector3) -> void:
	batch.cylinder(mats["metal"], pos, 0.1, 0.07, 6.2, Color("4a4f52"), 8)
	_part("metal", pos + Vector3(0.6, 6.15, 0), Vector3(1.3, 0.1, 0.18), Color("4a4f52"))
	_part("metal", pos + Vector3(1.2, 6.05, 0), Vector3(0.55, 0.12, 0.26), Color("2c3033"))
	# (v0.96) The lamps along the Sander Straße are LED panels: a cooler, whiter light.
	_glow_box(pos + Vector3(1.2, 5.98, 0), Vector3(0.45, 0.03, 0.2), Color("fff1dc"), 5.0)
	var lamp := _spot(pos + Vector3(1.2, 5.9, 0), Vector3.DOWN, Color("ffe4c4"), 9.0, 15.0, 70.0, 0.02, 1.4, 110.0)
	lamp.spot_attenuation = 0.8
	_round_solid(pos, 0.14, 6.2)

## (v0.96) The railway west of the works: four tracks on a grassy embankment, which carries
## them over the Sander Straße on a concrete bridge (Street View, Henry's photos). For now
## it runs out of the map at both ends, long enough to be seen going.
const RAIL_LINE := [Vector2(-121.0, -160.0), Vector2(-110.5, -22.0), Vector2(-101.9, 37.7), Vector2(-99.1, 60.0), Vector2(-93.6, 101.2), Vector2(-82.3, 184.0), Vector2(-74.0, 290.0)]
## Where it crosses the street, and the opening under it (along the line, z from - to).
const RAIL_CROSSING := Vector2(-101.0, 44.4)
const RAIL_OPEN := Vector2(33.6, 55.2)
const RAIL_TOP := 6.3
const RAIL_CREST := 9.6
const TRACKS := [-6.9, -2.3, 2.3, 6.9]
const WEST_EDGE := -150.0

func _quad_out(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, material: String, color: Color) -> void:
	if (b - a).cross(d - a).dot(out) < 0.0:
		batch.quad(mats[material], a, d, c, b, color)
	else:
		batch.quad(mats[material], a, b, c, d, color)

func _lay_rails() -> void:
	_chunk("Railway")
	var slope := 1.45
	var base := RAIL_CREST + RAIL_TOP * slope
	var mast := 0.0
	for i in range(RAIL_LINE.size() - 1):
		var p: Vector2 = RAIL_LINE[i]
		var q: Vector2 = RAIL_LINE[i + 1]
		var count := maxi(1, ceili(p.distance_to(q) / 10.0))
		for k in range(count):
			var a := p.lerp(q, float(k) / count)
			var b := p.lerp(q, float(k + 1) / count)
			var way := (b - a).normalized()
			var side := Vector2(-way.y, way.x)
			# The street passes under it: the bridge there, the embankment ends in abutments.
			var open_a := a.y > RAIL_OPEN.x and a.y < RAIL_OPEN.y
			var open_b := b.y > RAIL_OPEN.x and b.y < RAIL_OPEN.y
			if a.y < RAIL_OPEN.x and b.y > RAIL_OPEN.x:
				b = a.lerp(b, (RAIL_OPEN.x - a.y) / (b.y - a.y))
				open_b = false
			elif a.y < RAIL_OPEN.y and b.y > RAIL_OPEN.y:
				a = a.lerp(b, (RAIL_OPEN.y - a.y) / (b.y - a.y))
				open_a = false
			if open_a or open_b:
				continue
			_town_chunk((a + b) * 0.5, "E")
			var a3 := Vector3(a.x, 0, a.y)
			var b3 := Vector3(b.x, 0, b.y)
			var s3 := Vector3(side.x, 0, side.y)
			var top := Vector3(0, RAIL_TOP, 0)
			var grass := Color(0.36, 0.4, 0.26)
			_quad_out(a3 + top - s3 * RAIL_CREST, b3 + top - s3 * RAIL_CREST, b3 + top + s3 * RAIL_CREST, a3 + top + s3 * RAIL_CREST, Vector3.UP, "gravel", Color(0.5, 0.48, 0.45))
			for s in [-1.0, 1.0]:
				_quad_out(a3 + top + s3 * s * RAIL_CREST, b3 + top + s3 * s * RAIL_CREST, b3 + s3 * s * base, a3 + s3 * s * base, s3 * s + Vector3.UP * 0.5, "lawn", grass)
			# Where it meets the street: a concrete abutment across the embankment's end.
			for end in [[a3, a.y >= RAIL_OPEN.y - 0.01 and a.y <= RAIL_OPEN.y + 0.01], [b3, b.y >= RAIL_OPEN.x - 0.01 and b.y <= RAIL_OPEN.x + 0.01]]:
				if not bool(end[1]):
					continue
				var at: Vector3 = end[0]
				var face := Vector3(way.x, 0, way.y) * (1.0 if at == a3 else -1.0) * -1.0
				_quad_out(at - s3 * base, at + s3 * base, at + top + s3 * RAIL_CREST, at + top - s3 * RAIL_CREST, face, "beton", Color(0.66, 0.65, 0.62))
				# Wing walls along the street on either side.
				for s in [-1.0, 1.0]:
					_rod(at + s3 * s * (RAIL_CREST + 0.2) + Vector3(0, 0.55, 0), at + s3 * s * (base + 1.0) + Vector3(0, 0.55, 0), Vector2(0.4, 1.1), Color(0.62, 0.61, 0.58), "beton")
			# A body nobody climbs.
			var mid := (a3 + b3) * 0.5
			_solid(mid + Vector3(0, RAIL_TOP * 0.5, 0), Vector3((base + RAIL_CREST) * 1.0, RAIL_TOP, a.distance_to(b) + 0.2), true, atan2(-way.y, way.x) + PI / 2)
			# The tracks: ballast, sleepers seen as a dark band, the rails.
			for t in TRACKS:
				var off := s3 * float(t)
				_rod(a3 + top + off + Vector3(0, 0.18, 0), b3 + top + off + Vector3(0, 0.18, 0), Vector2(3.0, 0.36), Color(0.46, 0.44, 0.42), "gravel")
				_rod(a3 + top + off + Vector3(0, 0.39, 0), b3 + top + off + Vector3(0, 0.39, 0), Vector2(2.5, 0.06), Color(0.24, 0.2, 0.17), "panelwood")
				for r in [-0.72, 0.72]:
					_rod(a3 + top + off + s3 * r + Vector3(0, 0.5, 0), b3 + top + off + s3 * r + Vector3(0, 0.5, 0), Vector2(0.08, 0.16), Color(0.5, 0.47, 0.44), "metal")
			# The overhead line: masts every 60 m on both sides, the wire over each track.
			mast += a.distance_to(b)
			if mast >= 60.0:
				mast = 0.0
				for s in [-1.0, 1.0]:
					var foot: Vector3 = a3 + top + s3 * s * (RAIL_CREST - 0.5)
					_part("metal", foot + Vector3(0, 4.0, 0), Vector3(0.28, 8.0, 0.28), Color(0.5, 0.52, 0.5))
					_rod(foot + Vector3(0, 6.6, 0), foot - s3 * s * 8.5 + Vector3(0, 6.6, 0), Vector2(0.1, 0.12), Color(0.5, 0.52, 0.5), "metal")
			for t in TRACKS:
				_rod(a3 + top + s3 * float(t) + Vector3(0, 5.9, 0), b3 + top + s3 * float(t) + Vector3(0, 5.9, 0), Vector2(0.03, 0.03), Color(0.2, 0.2, 0.2), "metal")
	_lay_bridge(base)
	_dress_embankment(base)

## (v0.96, Street View) The embankment's slopes near the street are overgrown: bushes and
## young trees on the lower half, tall dry grass, more of it the nearer the bridge.
func _dress_embankment(base: float) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 9071
	for k in range(110):
		var z := dice.randf_range(-10.0, 105.0) if k < 80 else dice.randf_range(-40.0, 140.0)
		if z > RAIL_OPEN.x - 2.0 and z < RAIL_OPEN.y + 2.0:
			continue
		var centre := _rail_at(z)
		var line_a := _rail_at(z - 1.0)
		var line_b := _rail_at(z + 1.0)
		var way := (line_b - line_a).normalized()
		var side := Vector2(-way.y, way.x) * (1.0 if k % 2 == 0 else -1.0)
		# On the lower part of the slope, where it is 0 to 3 m high.
		var off := dice.randf_range(base - 4.5, base - 0.5)
		var spot := centre + side * off
		var high := RAIL_TOP * clampf((base - off) / (base - RAIL_CREST), 0.0, 1.0)
		var near := absf(z - RAIL_CROSSING.y) < 45.0
		if dice.randf() < (0.35 if near else 0.15):
			_named_tree("Birch_A", Vector3(spot.x, high - 0.2, spot.y), dice.randf_range(4.0, 7.0), Color(0.5, 0.56, 0.42), 0.0)
		else:
			_bush(Vector3(spot.x, high - 0.3, spot.y), dice.randf_range(2.2, 3.6), Color(0.28, 0.38, 0.2), -1.0, false)

## The bridge over the Sander Straße: a deep concrete deck on the two abutments, a light
## edge beam with a railing, dark and stained underneath.
func _lay_bridge(base: float) -> void:
	var a := _rail_at(RAIL_OPEN.x)
	var b := _rail_at(RAIL_OPEN.y)
	var way := (b - a).normalized()
	var yaw := atan2(-way.y, way.x) + PI / 2
	var mid := (a + b) * 0.5
	var long := a.distance_to(b) + 1.6
	var frame := Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, 0, mid.y))
	_town_chunk(mid, "E")
	var wide := RAIL_CREST * 2.0 + 1.2
	_placed(frame, "beton", Vector3(0, RAIL_TOP - 0.7, 0), Vector3(wide, 1.4, long), Color(0.64, 0.63, 0.6))
	_placed(frame, "beton", Vector3(0, RAIL_TOP - 1.42, 0), Vector3(wide - 0.4, 0.06, long - 0.2), Color(0.3, 0.3, 0.29))
	for s in [-1.0, 1.0]:
		_placed(frame, "beton", Vector3(s * (wide * 0.5 + 0.2), RAIL_TOP - 0.55, 0), Vector3(0.4, 1.7, long + 0.6), Color(0.78, 0.77, 0.74))
		_placed(frame, "metal", Vector3(s * (wide * 0.5 + 0.2), RAIL_TOP + 0.9, 0), Vector3(0.06, 0.06, long + 0.6), Color(0.4, 0.42, 0.42))
		for k in range(int(long / 1.5) + 1):
			_placed(frame, "metal", Vector3(s * (wide * 0.5 + 0.2), RAIL_TOP + 0.6, -long * 0.5 + k * 1.5), Vector3(0.05, 0.6, 0.05), Color(0.4, 0.42, 0.42))
		# Rust and water stains down the face.
		for k in range(6):
			_placed(frame, "plain", Vector3(s * (wide * 0.5 + 0.41), RAIL_TOP - 1.0, -long * 0.4 + k * long * 0.16), Vector3(0.01, 0.6, 0.5), Color(0.45, 0.38, 0.3, 1.0))
	# The tracks over it.
	for t in TRACKS:
		_placed(frame, "gravel", Vector3(float(t), RAIL_TOP + 0.18, 0), Vector3(3.0, 0.36, long), Color(0.46, 0.44, 0.42))
		for r in [-0.72, 0.72]:
			_placed(frame, "metal", Vector3(float(t) + r, RAIL_TOP + 0.5, 0), Vector3(0.08, 0.16, long), Color(0.5, 0.47, 0.44))
		_placed(frame, "metal", Vector3(float(t), RAIL_TOP + 5.9, 0), Vector3(0.03, 0.03, long), Color(0.2, 0.2, 0.2))
	# A lamp under it, the warning stripes on the abutments, the height sign.
	_light(Vector3(mid.x, RAIL_TOP - 1.8, mid.y), Color("ffe6c0"), 1.0, 12.0, false, 0.05, 0.6, 90.0)
	var sign := lettering("4,0 m", Vector3(mid.x + way.x * 0.0, RAIL_TOP - 1.05, mid.y) + Vector3(wide * 0.5 + 0.45, 0, 0), 60, Color("f4f4f4"))
	sign.rotation.y = PI / 2
	_part_shape(Vector3(mid.x, RAIL_TOP - 0.7, mid.y), Vector3(wide, 1.4, long))

## The point of the railway's line where it is `z` along the map.
func _rail_at(z: float) -> Vector2:
	for i in range(RAIL_LINE.size() - 1):
		var p: Vector2 = RAIL_LINE[i]
		var q: Vector2 = RAIL_LINE[i + 1]
		if z >= p.y and z <= q.y:
			return p.lerp(q, (z - p.y) / (q.y - p.y))
	return RAIL_LINE[0]

## Cars: before the house as in the owner's photos, in the car parks, one left in the street.
func _lay_cars() -> void:
	# (v0.96, Henry's photos) The grey hatchback before the painted gable, the black estate
	# and the red camper van in the lane by 13c; the works' cars before the works.
	_car(Vector3(13.4, 0, 8.0), PI / 2 + 0.06, Color(0.36, 0.38, 0.41), 4.1)
	_car(Vector3(1.0, 0, 12.6), 0.02, Color(0.06, 0.07, 0.09), 4.8)
	_car(Vector3(-5.6, 0, 12.7), 0.0, Color(0.68, 0.1, 0.08), 5.9, 2.6)
	_car(Vector3(-16.0, 0, 17.5), PI / 2, Color(0.82, 0.82, 0.8), 4.6)
	_car(Vector3(-23.5, 0, 18.5), PI / 2 - 0.08, Color(0.5, 0.06, 0.06), 4.4)
	# (Street View) More cars of the works' staff and customers before its halls.
	_car(Vector3(-26.0, 0, 23.5), PI / 2 + 0.04, Color(0.55, 0.57, 0.6), 4.5)
	_car(Vector3(-13.6, 0, 22.0), PI / 2 - 0.05, Color(0.9, 0.9, 0.88), 4.6)
	_car(Vector3(-11.2, 0, 22.3), PI / 2, Color(0.12, 0.13, 0.16), 4.4)
	_car(Vector3(38.0, 0, 44.5), 0.35, Color(0.18, 0.28, 0.6))
	# (v0.96) The small white car parked in Im See by the hedge (Street View), and the
	# lamps along that street.
	_car(Vector3(56.3, 0, -1.1), 0.81, Color(0.92, 0.92, 0.9), 3.6)
	for spot in [Vector3(52.4, 0, 11.3), Vector3(67.2, 0, -4.2)]:
		_town_chunk(Vector2(spot.x, spot.z), "L")
		_street_lamp(spot)
	_car(Vector3(118.0, 0, 41.0), PI + 0.2, Color(0.7, 0.7, 0.68))
	var placed := 0
	for entry in town.get("areas", []):
		if str(entry.kind) != "parking" or placed >= 10:
			continue
		var poly := _poly(entry.points)
		var middle := _centroid(poly)
		for k in range(2):
			var spot := middle + Vector2(k * 3.0 - 1.5, 0)
			if Geometry2D.is_point_in_polygon(spot, poly):
				_car(Vector3(spot.x, 0, spot.y), PI / 2 if k == 0 else PI / 2 + 0.05, [Color(0.5, 0.5, 0.5), Color(0.15, 0.2, 0.3), Color(0.75, 0.74, 0.7), Color(0.3, 0.06, 0.06)][placed % 4])
				placed += 1

func _car(pos: Vector3, yaw: float, paint: Color, long: float = 4.3, high: float = 1.45) -> void:
	_town_chunk(Vector2(pos.x, pos.z), "C")
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	# (v0.96) A real car where the model is there (the saloon of the Tokyo hall), the
	# camper vans and the like still built of boxes.
	if high < 2.0 and VEHICLES.has("sedan"):
		var size: Vector3 = VEHICLES.SIZES["sedan"]
		var model := Transform3D(Basis(Vector3.UP, yaw + PI / 2).scaled(Vector3.ONE * (long / size.z)), pos)
		VEHICLES.place(self, "sedan", model, paint, false)
		_solid(pos + Vector3(0, 0.75, 0), Vector3(long, 1.5, 1.8), true, yaw)
		return
	_placed(frame, "metal", Vector3(0, 0.6, 0), Vector3(long, 0.62, 1.8), paint)
	_placed(frame, "metal", Vector3(-0.15 if high < 2.0 else 0.2, 0.9 + high * 0.28, 0), Vector3(long * (0.55 if high < 2.0 else 0.8), high * 0.5, 1.62), paint.darkened(0.05))
	_placed(frame, "plain", Vector3(-0.15 if high < 2.0 else 0.2, 0.9 + high * 0.3, 0), Vector3(long * (0.55 if high < 2.0 else 0.8) + 0.02, high * 0.34, 1.64), Color(0.05, 0.07, 0.09))
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			batch.cylinder(mats["metal"], frame * Vector3(x * long * 0.32, 0.33, z * 0.92 - z * 0.1), 0.33, 0.33, 0.22, Color(0.06, 0.06, 0.06), 12, frame.basis * Basis(Vector3.RIGHT, PI / 2))
	_glow_box(frame * Vector3(-long * 0.5, 0.72, 0.6), Vector3(0.04, 0.1, 0.25), Color("ff3020"), 1.0, frame.basis)
	_glow_box(frame * Vector3(-long * 0.5, 0.72, -0.6), Vector3(0.04, 0.1, 0.25), Color("ff3020"), 1.0, frame.basis)
	_solid(pos + Vector3(0, 0.8, 0), Vector3(long, 1.6, 1.8), true, yaw)

# ---------------------------------------------------------------- the yard of 13a

## The gravel before the house, the garden behind it: terrace, pergola, fountain, shed.
func _lay_yard() -> void:
	_chunk("Yard")
	# (v0.96) Gravel only before the works now (the Bergheimers' yard); the lane, 13c and the
	# drive are laid by _lay_drive.
	_part("gravel", Vector3(-18.5, 0.01, 21.15), Vector3(17.0, 0.04, 20.7), Color(0.62, 0.6, 0.55))
	# (v0.96, after the owner's video) The garden north of the music room, closed in: the
	# covered terrace on grey pavers with the table under its blue cloth, the steel grill,
	# the banana in its blue pot and a dark screen; the lawn with the stone trough on its
	# ring of stones; the weathered picket fence at the back (the lane runs behind it), the
	# wall with its band of painted tiles to the east; lanterns and geraniums by the house.
	_part("lawn", Vector3(3.0, 0.014, -17.0), Vector3(24, 0.03, 12.4), Color(0.36, 0.46, 0.26))
	_part("betonfloor", Vector3(4.6, 0.03, -13.3), Vector3(10.8, 0.05, 5.0), Color(0.6, 0.6, 0.58))
	for x in range(-9, 0):
		_part("betonfloor", Vector3(x + 0.5, 0.035, -11.5), Vector3(0.96, 0.05, 1.3), Color(0.62, 0.62, 0.6))
	var wood := Color(0.5, 0.36, 0.22)
	for x in [-0.4, 4.6, 9.6]:
		_part("panelwood", Vector3(x, 1.25, -15.6), Vector3(0.16, 2.5, 0.16), wood)
		_solid(Vector3(x, 1.25, -15.6), Vector3(0.16, 2.5, 0.16))
	_part("panelwood", Vector3(4.6, 2.55, -15.6), Vector3(10.4, 0.18, 0.14), wood)
	for x in range(7):
		_rod(Vector3(-0.4 + x * 1.67, 2.95, -10.8), Vector3(-0.4 + x * 1.67, 2.6, -15.9), Vector2(0.08, 0.14), wood)
	_rod(Vector3(4.6, 3.02, -10.8), Vector3(4.6, 2.68, -15.9), Vector2(10.6, 0.04), Color(0.42, 0.4, 0.38), "plate")
	# The table with its blue cloth and the dark chairs; the grill; the banana; the screen.
	_table(Vector3(6.4, 0, -12.9), Vector3(2.0, 0.76, 1.0), Color(0.3, 0.3, 0.32))
	_part("cloth", Vector3(6.4, 0.79, -12.9), Vector3(2.1, 0.02, 1.1), Color(0.2, 0.36, 0.62))
	for x in [5.7, 7.1]:
		_chair(Vector3(x, 0, -12.1), PI, Color(0.12, 0.12, 0.13))
		_chair(Vector3(x, 0, -13.7), 0.0, Color(0.12, 0.12, 0.13))
	_part("steel", Vector3(2.2, 0.48, -13.6), Vector3(1.5, 0.96, 0.65), Color(0.68, 0.7, 0.72))
	_part("steel", Vector3(2.2, 1.12, -13.75), Vector3(1.3, 0.34, 0.55), Color(0.6, 0.62, 0.64), Vector3(-15, 0, 0))
	_part("metal", Vector3(1.4, 0.95, -13.6), Vector3(0.6, 0.04, 0.5), Color(0.2, 0.2, 0.2))
	_solid(Vector3(2.2, 0.6, -13.6), Vector3(1.5, 1.2, 0.7))
	_prop("plate", Vector3(10.3, 0.9, -13.2), Vector3(0.06, 1.8, 3.6), Color(0.22, 0.24, 0.26))
	var pot := Vector3(9.0, 0, -15.0)
	batch.cylinder(mats["plain"], pot, 0.3, 0.38, 0.55, Color(0.12, 0.26, 0.6), 14)
	_round_solid(pot, 0.4, 0.6)
	batch.cylinder(mats["lawn"], pot + Vector3(0, 0.55, 0), 0.07, 0.05, 1.1, Color(0.4, 0.5, 0.25), 8)
	for k in range(6):
		var turn := k * TAU / 6.0
		batch.ellipsoid(mats["lawn"], pot + Vector3(cos(turn) * 0.55, 1.75 + (k % 2) * 0.2, sin(turn) * 0.55), Vector3(0.65, 0.04, 0.2), Color(0.35, 0.6, 0.25), Basis(Vector3.UP, -turn) * Basis(Vector3(0, 0, 1), 0.5), 8, 3)
	# The stone trough on its ring of stones in the lawn.
	batch.cylinder(mats["gravel"], Vector3(4.0, 0.0, -19.6), 2.2, 2.2, 0.05, Color(0.62, 0.6, 0.56), 20)
	for k in range(16):
		var turn := k * TAU / 16.0
		batch.ellipsoid(mats["stonewall"], Vector3(4.0 + cos(turn) * 2.2, 0.06, -19.6 + sin(turn) * 2.2), Vector3(0.2, 0.09, 0.16), _vary(Color(0.66, 0.64, 0.6), 0.05), Basis.IDENTITY, 6, 4)
	batch.ellipsoid(mats["stonewall"], Vector3(4.0, 0.45, -19.6), Vector3(1.1, 0.55, 0.6), Color(0.58, 0.52, 0.46), Basis(Vector3.UP, 0.4), 12, 8)
	batch.ellipsoid(mats["water"], Vector3(4.0, 0.92, -19.6), Vector3(0.75, 0.04, 0.35), Color.WHITE, Basis(Vector3.UP, 0.4), 10, 3)
	_round_solid(Vector3(4.0, 0, -19.6), 1.1, 0.9)
	_part("panelwood", Vector3(-3.0, 0.45, -22.4), Vector3(2.0, 0.08, 0.5), Color(0.62, 0.52, 0.38))
	_part("panelwood", Vector3(-3.0, 0.8, -22.62), Vector3(2.0, 0.5, 0.06), Color(0.62, 0.52, 0.38))
	for x in [-3.9, -2.1]:
		_part("panelwood", Vector3(x, 0.22, -22.4), Vector3(0.08, 0.44, 0.45), Color(0.55, 0.46, 0.34))
	_solid(Vector3(-3.0, 0.45, -22.4), Vector3(2.0, 0.9, 0.6))
	# The weathered picket fence at the back.
	var picket := Color(0.62, 0.58, 0.52)
	for x in range(-9, 15):
		for k in range(3):
			_part("panelwood", Vector3(x + 0.17 + k * 0.33, 0.55 + (k % 2) * 0.05, -23.2), Vector3(0.08, 1.1 + (k % 2) * 0.1, 0.03), _vary(picket, 0.04))
	for y in [0.3, 0.85]:
		_part("panelwood", Vector3(3.0, y, -23.24), Vector3(24.0, 0.07, 0.04), picket.darkened(0.2))
	_solid(Vector3(3.0, 0.6, -23.2), Vector3(24.0, 1.2, 0.1))
	# The east wall: dark below, white above with its band of painted tiles, a grey cap.
	var wall_x := 15.2
	_part("plaster", Vector3(wall_x, 0.5, -17.8), Vector3(0.25, 1.0, 10.8), Color(0.28, 0.31, 0.34))
	_part("plaster", Vector3(wall_x, 1.35, -17.8), Vector3(0.25, 0.7, 10.8), Color(0.94, 0.94, 0.92))
	for k in range(26):
		_part("plain", Vector3(wall_x - 0.135, 1.4, -12.7 - k * 0.4), Vector3(0.01, 0.3, 0.32), [Color(0.2, 0.35, 0.65), Color(0.95, 0.85, 0.3), Color(0.3, 0.55, 0.4)][k % 3])
	_part("plain", Vector3(wall_x, 1.74, -17.8), Vector3(0.32, 0.08, 10.9), Color(0.3, 0.4, 0.5))
	_solid(Vector3(wall_x, 0.9, -17.8), Vector3(0.25, 1.8, 10.8))
	# A small white garden shed in the corner.
	_prop("plaster", Vector3(12.8, 1.15, -21.2), Vector3(2.6, 2.3, 2.4), Color(0.93, 0.93, 0.9))
	_part("slate", Vector3(12.8, 2.38, -21.2), Vector3(3.0, 0.16, 2.8), Color(0.3, 0.28, 0.26))
	_part("plain", Vector3(12.8, 1.0, -19.98), Vector3(0.85, 1.95, 0.04), Color(0.95, 0.95, 0.95))
	# Garden lanterns along the house, red geraniums in pots beside them.
	for x in [-6.0, -1.5, 8.6]:
		_part("metal", Vector3(x, 0.45, -11.2), Vector3(0.12, 0.9, 0.12), Color(0.1, 0.1, 0.1))
		_glow_box(Vector3(x, 0.95, -11.2), Vector3(0.16, 0.2, 0.16), Color("ffd08a"), 4.0)
		batch.cylinder(mats["plain"], Vector3(x + 0.5, 0, -11.25), 0.18, 0.22, 0.3, Color(0.55, 0.3, 0.2), 10)
		for f in range(5):
			_glow_ball(Vector3(x + 0.5 + random.randf_range(-0.15, 0.15), 0.42 + random.randf_range(0.0, 0.12), -11.25 + random.randf_range(-0.15, 0.15)), 0.06, Color(0.85, 0.12, 0.12), 0.3)
	_light(Vector3(4.6, 2.3, -13.0), Color("ffcf90"), 1.2, 9.0, false, 0.05, 0.6, 80.0)
	# (The front door and its canopy: _dress_gable.) Lamps on the walls over the gravel: the yard is where the night is fought.
	for spot in [Vector3(-5.0, 2.9, 10.98), Vector3(1.5, 2.9, 10.98), Vector3(-25.0, 3.4, 10.95)]:
		_wall_lamp(spot, Vector3(0, 0, 1), Color("ffd29a"), 1.4, 10.0, 0.02)

## The fire station: red gates on the side of the street, the tower for the hoses, and the
## supply of the map on the forecourt.
## (v0.96, after Henry's photos and Street View) Low and white under a hipped roof of dark
## tiles, the red gates with their window grid between white piers, closed grey shutters in
## the other walls; the slim tower with the red band and 112 under a pyramid roof; before it
## lawn with lime trees, the drive round it and the apron before the gates.
var fire_poly := PackedVector2Array()
const FIRE_GATES := [Vector2(-20.5, 77.0), Vector2(-45.4, 79.6)]

func _lay_fire_station() -> void:
	_chunk("Fire")
	if fire_poly.size() >= 3:
		_fire_station_shell(fire_poly, 4.4)
	# The apron before the gates and the ways to it from the drive.
	_flat(PackedVector2Array([Vector2(-46.5, 80.4), Vector2(-46.5, 72.0), Vector2(-20.2, 70.6), Vector2(-20.2, 77.4)]), 0.045, "asphalt", Color(0.36, 0.36, 0.37))
	_flat(PackedVector2Array([Vector2(-46.5, 72.5), Vector2(-46.5, 51.5), Vector2(-39.5, 51.5), Vector2(-39.5, 72.5)]), 0.044, "asphalt", Color(0.36, 0.36, 0.37))
	_flat(PackedVector2Array([Vector2(-24.5, 71.0), Vector2(-24.5, 51.5), Vector2(-20.2, 51.5), Vector2(-20.2, 71.0)]), 0.044, "asphalt", Color(0.36, 0.36, 0.37))
	# The lawns: the island between the ways, the green before the white wing.
	_flat(PackedVector2Array([Vector2(-39.5, 71.8), Vector2(-39.5, 54.4), Vector2(-24.5, 54.4), Vector2(-24.5, 71.0)]), 0.03, "lawn", Color(0.42, 0.45, 0.28))
	_flat(PackedVector2Array([Vector2(-20.2, 54.4), Vector2(-3.0, 54.4), Vector2(-3.6, 66.4), Vector2(-20.2, 66.8)]), 0.03, "lawn", Color(0.42, 0.45, 0.28))
	_hedge(Vector2(-38.0, 70.6), Vector2(-26.0, 70.0), 0.8, 0.9, Color(0.22, 0.32, 0.18))
	_hedge(Vector2(-19.0, 65.6), Vector2(-5.0, 65.2), 0.8, 0.9, Color(0.22, 0.32, 0.18))
	for spot in [Vector2(-35.5, 59.0), Vector2(-29.0, 64.5), Vector2(-31.0, 56.8), Vector2(-17.0, 59.5), Vector2(-9.5, 61.0), Vector2(-12.5, 56.5)]:
		_lime(Vector3(spot.x, 0, spot.y), random.randf_range(9.0, 12.0))
	# A big stone on the island (as in the photos), and the flag of the flea market.
	batch.ellipsoid(mats["stonewall"], Vector3(-33.0, 0.45, 68.6), Vector3(0.95, 0.6, 0.7), Color(0.6, 0.58, 0.55), Basis(Vector3.UP, 0.35), 10, 7)
	batch.ellipsoid(mats["stonewall"], Vector3(-32.4, 0.3, 69.0), Vector3(0.5, 0.35, 0.45), Color(0.56, 0.54, 0.5), Basis(Vector3.UP, 1.2), 8, 5)
	_solid(Vector3(-33.0, 0.5, 68.6), Vector3(1.6, 1.0, 1.1))
	# The gates in the long side towards the street.
	var p: Vector2 = FIRE_GATES[0]
	var q: Vector2 = FIRE_GATES[1]
	var out := Vector2(-(q - p).y, (q - p).x).normalized()
	if out.y > 0.0:
		out = -out
	var step := (q - p).normalized()
	var yaw := atan2(-step.y, step.x)
	for k in range(5):
		var a := p.lerp(q, 0.04 + k * 0.193)
		var b := p.lerp(q, 0.19 + k * 0.193)
		_face(a + out * 0.05, b + out * 0.05, 0.0, 3.9, out, "shutter", Color(0.72, 0.08, 0.07))
		# The window grid in the upper half of each gate.
		var mid := (a + b) * 0.5 + out * 0.07
		for row in range(2):
			for col in range(4):
				var at := a.lerp(b, (col + 0.5) / 4.0) + out * 0.07
				batch.box(mats["plain"], Vector3(at.x, 2.55 + row * 0.62, at.y), Vector3(a.distance_to(b) / 4.0 - 0.14, 0.48, 0.03), Color(0.62, 0.68, 0.74), Basis(Vector3.UP, yaw))
		batch.box(mats["plain"], Vector3(mid.x, 0.08, mid.y), Vector3(a.distance_to(b), 0.16, 0.04), Color(0.55, 0.06, 0.05), Basis(Vector3.UP, yaw))
		_light(Vector3(mid.x + out.x * 1.5, 4.6, mid.y + out.y * 1.5), Color("fff0d0"), 1.0, 8.0, false, 0.0, 0.5, 90.0)
	# White piers between the gates.
	for k in range(6):
		var at := p.lerp(q, 0.02 + k * 0.193) + out * 0.12
		batch.box(mats["plaster"], Vector3(at.x, 2.0, at.y), Vector3(0.7, 4.0, 0.28), Color(0.95, 0.95, 0.93), Basis(Vector3.UP, yaw))
	var over := lettering("FEUERWEHR", Vector3(-33.0, 4.15, 78.3) + Vector3(out.x, 0, out.y) * 0.3, 100, Color("c21a12"))
	over.rotation.y = atan2(out.x, out.y)
	# The tower: slim, white, the red band with 112, a pyramid of dark tiles, the aerial.
	var foot := Vector3(-16.0, 0, 70.5)
	var high := 12.6
	_part("plaster", foot + Vector3(0, high * 0.5, 0), Vector3(3.2, high, 3.2), Color(0.95, 0.95, 0.93))
	_part("plain", foot + Vector3(0, high - 2.3, 0), Vector3(3.26, 0.7, 3.26), Color(0.78, 0.12, 0.1))
	for face in [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1)]:
		var tag := lettering("112", foot + Vector3(0, high - 2.3, 0) + face * 1.65, 70, Color("f6f6f6"))
		tag.rotation.y = atan2(face.x, face.z)
		_part("plain", foot + Vector3(0, high - 0.9, 0) + face * 1.6, Vector3(1.2 if face.x == 0.0 else 0.05, 0.9, 1.2 if face.z == 0.0 else 0.05), Color(0.08, 0.09, 0.1))
		_part("plain", foot + Vector3(0, high - 5.0, 0) + face * 1.6, Vector3(0.5 if face.x == 0.0 else 0.05, 0.9, 0.5 if face.z == 0.0 else 0.05), Color(0.08, 0.09, 0.1))
	var tip := foot + Vector3(0, high + 2.0, 0)
	var corners := [foot + Vector3(-2.0, high, -2.0), foot + Vector3(2.0, high, -2.0), foot + Vector3(2.0, high, 2.0), foot + Vector3(-2.0, high, 2.0)]
	for k in range(4):
		var a: Vector3 = corners[k]
		var b: Vector3 = corners[(k + 1) % 4]
		var middle := (a + b) * 0.5
		if (b - a).cross(tip - a).dot(middle - foot) < 0.0:
			batch.triangle(mats["slate"], a, tip, b, Color(0.4, 0.22, 0.17))
		else:
			batch.triangle(mats["slate"], a, b, tip, Color(0.4, 0.22, 0.17))
	_part("plain", foot + Vector3(0, high - 0.08, 0), Vector3(4.0, 0.16, 4.0), Color(0.4, 0.22, 0.17))
	_part("metal", tip + Vector3(0, 1.4, 0), Vector3(0.05, 2.8, 0.05), Color(0.5, 0.5, 0.5))
	_part("metal", tip + Vector3(0, 2.2, 0), Vector3(0.9, 0.04, 0.04), Color(0.5, 0.5, 0.5))
	_glow_ball(tip + Vector3(0, 2.85, 0), 0.12, Color("ff2a1a"), 6.0)
	_solid(foot + Vector3(0, high * 0.5, 0), Vector3(3.2, high, 3.2))
	# The supply of the map: ammunition and first aid on the apron, by the gates.
	_station("ammo", "MUNITION", "60", Vector3(-43.0, 0, 74.5), PI / 2, Color("84d4c2"))
	_station("health", "ERSTE HILFE", "100", Vector3(-39.5, 0, 74.3), PI / 2, Color("f5b68e"))
	_light(Vector3(-41.2, 3.0, 73.5), Color("dff0ff"), 1.4, 9.0, false, 0.0, 0.5, 90.0)

## The fire station's walls, windows with their shutters down, and its hipped roof (an
## eave all round rising to a flat top that nobody sees from the ground).
func _fire_station_shell(poly: PackedVector2Array, tall: float) -> void:
	var white := Color(0.95, 0.95, 0.93)
	var n := poly.size()
	var gates_a: Vector2 = FIRE_GATES[0]
	var gates_b: Vector2 = FIRE_GATES[1]
	for i in range(n):
		var p := poly[i]
		var q := poly[(i + 1) % n]
		var out := _outward(poly, i)
		_face(p, q, 0.0, tall, out, "plaster", _vary(white, 0.01))
		_face(p + out * 0.03, q + out * 0.03, 0.0, 0.4, out, "beton", Color(0.6, 0.6, 0.58))
		var long := p.distance_to(q)
		var gate_side := Geometry2D.get_closest_point_to_segment(gates_a, p, q).distance_to(gates_a) < 1.5 and Geometry2D.get_closest_point_to_segment(gates_b, p, q).distance_to(gates_b) < 1.5
		if gate_side or long < 3.0:
			continue
		var step := (q - p) / long
		var yaw := atan2(-step.y, step.x)
		var count := floori(long / 3.8)
		for k in range(count):
			var at := p + step * ((k + 0.5) * long / count) + out * 0.04
			batch.box(mats["shutter"], Vector3(at.x, 1.75, at.y), Vector3(1.3, 1.45, 0.05), Color(0.82, 0.82, 0.8), Basis(Vector3.UP, yaw))
			batch.box(mats["plain"], Vector3(at.x, 2.52, at.y) + Vector3(out.x, 0, out.y) * 0.02, Vector3(1.4, 0.12, 0.08), Color(0.9, 0.9, 0.88), Basis(Vector3.UP, yaw))
			batch.box(mats["plain"], Vector3(at.x, 0.98, at.y) + Vector3(out.x, 0, out.y) * 0.05, Vector3(1.45, 0.06, 0.14), Color(0.8, 0.8, 0.78), Basis(Vector3.UP, yaw))
	# The roof: from an eave 0.7 m out, rising 1.6 m over 3 m in from every wall.
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in range(n):
		var before := _outward(poly, (i - 1 + n) % n)
		var after := _outward(poly, i)
		var bisect := (before + after).normalized()
		var reach := 1.0 / maxf(0.45, bisect.dot(after))
		outer.append(poly[i] + bisect * reach * 0.7)
		inner.append(poly[i] - bisect * reach * 3.0)
	var color := Color(0.4, 0.22, 0.17)
	for i in range(n):
		var j := (i + 1) % n
		var a := Vector3(outer[i].x, tall - 0.25, outer[i].y)
		var b := Vector3(outer[j].x, tall - 0.25, outer[j].y)
		var c := Vector3(inner[j].x, tall + 1.6, inner[j].y)
		var d := Vector3(inner[i].x, tall + 1.6, inner[i].y)
		var up := Vector3(_outward(poly, i).x, 2.0, _outward(poly, i).y)
		_quad_out(a, b, c, d, up, "slate", color)
		_quad_out(a, b, Vector3(poly[j].x, tall, poly[j].y), Vector3(poly[i].x, tall, poly[i].y), Vector3.DOWN, "plain", Color(0.35, 0.3, 0.27))
		_rod(a, b, Vector2(0.05, 0.25), Color(0.38, 0.22, 0.14))
	if Geometry2D.triangulate_polygon(inner).size() > 0:
		_flat(inner, tall + 1.6, "slate", color.darkened(0.1))
	_solid_footprint(poly, tall + 1.6)

# ---------------------------------------------------------------- around 13a (v0.96)
# After Henry's photos of 2026-09-29, Street View and his markers in planung/appenweier.json:
# from the Sander Straße a gravel drive runs north between the garden of 13c (left) and the
# Bergheimers' garden (right) to the cobbled yard before the painted east gable of 13a, the
# double garage across its end, the spruce and the house No. 13 beside it.

## Where the drive runs (its middle), the double garage, the house No. 13 and its wings.
const DRIVE_X := 17.4
const GARAGE_13A := Rect2(10.7, -12.2, 8.6, 7.4)
const NEIGHBOUR := Rect2(21.6, -12.8, 12.4, 12.2)
const NEIGHBOUR_WING := Rect2(34.0, -12.8, 7.3, 16.7)
const NEIGHBOUR_ANNEX := Rect2(27.8, -0.6, 6.2, 4.5)
## 13c, the white bungalow between 13a and the street (OSM files it as 13d).
const BUNGALOW := [Vector2(-3.2, 14.8), Vector2(-2.8, 25.7), Vector2(4.4, 25.4), Vector2(4.0, 14.5)]
## The line of the street fence before 13c, and of the sidewalk.
const FENCE_Z := 33.2
const WALK_Z := Vector2(35.4, 38.5)
const FOREST := "res://assets/models/forest/"
const VEHICLES := preload("res://scripts/vehicle_kit.gd")

var photos := {}

## A picture cut from Henry's photos (assets/appenweier, read as it is: no import needed).
func _photo(file: String) -> Texture2D:
	if photos.has(file):
		return photos[file]
	var path := ProjectSettings.globalize_path("res://assets/appenweier/" + file)
	var texture: Texture2D = null
	if FileAccess.file_exists(path):
		var image := Image.load_from_file(path)
		if image != null and not image.is_empty():
			image.generate_mipmaps()
			texture = ImageTexture.create_from_image(image)
	photos[file] = texture
	return texture

func _photo_material(texture: Texture2D, repeat: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.9
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = repeat
	return material

## A picture on a wall: `normal` looks out of the wall.
func _picture(file: String, centre: Vector3, size: Vector2, normal: Vector3) -> void:
	var texture := _photo(file)
	if texture == null:
		return
	var mesh := QuadMesh.new()
	mesh.size = size
	var quad := MeshInstance3D.new()
	quad.mesh = mesh
	quad.material_override = _photo_material(texture)
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.transform = Transform3D(Basis(Vector3.UP.cross(normal).normalized(), Vector3.UP, normal), centre)
	add_child(quad)

## A band of a picture from `a` to `b` (left to right as seen from outside), `tile` metres a repeat.
func _strip(file: String, a: Vector3, b: Vector3, high: float, normal: Vector3, tile: float) -> void:
	var texture := _photo(file)
	if texture == null:
		return
	var along := (b - a).normalized()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(a.distance_to(b), high)
	var quad := MeshInstance3D.new()
	quad.mesh = mesh
	quad.material_override = _photo_material(texture, Vector3(maxf(1.0, roundf(a.distance_to(b) / tile)), 1, 1))
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.transform = Transform3D(Basis(along, normal.cross(along), normal), (a + b) * 0.5)
	add_child(quad)

## A beam from `a` to `b` at any slope: `section` is its width (level, across) and height.
func _rod(a: Vector3, b: Vector3, section: Vector2, color: Color, material: String = "panelwood") -> void:
	var way := b - a
	if way.length() < 0.01:
		return
	var up := Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT
	batch.box(mats[material], (a + b) * 0.5, Vector3(section.x, section.y, way.length()), color, Basis.looking_at(way, up))

## A bush: a few leafy lumps around `pos`, `size` across.
func _bush(pos: Vector3, size: float, color: Color, high: float = -1.0, solid: bool = true) -> void:
	var tall := size * 0.8 if high < 0.0 else high
	# Many small leafy lumps make a ragged outline; lighter on top where the sun falls.
	var base := color.lightened(0.18)
	for k in range(8):
		var off := Vector3(random.randf_range(-0.32, 0.32) * size, 0, random.randf_range(-0.32, 0.32) * size)
		var wide := size * random.randf_range(0.3, 0.45)
		var up := random.randf_range(0.35, 0.75)
		batch.ellipsoid(mats["lawn"], pos + off + Vector3(0, tall * up, 0), Vector3(wide, tall * random.randf_range(0.25, 0.35), wide * random.randf_range(0.8, 1.1)), _vary(base.lightened(up * 0.15), 0.04), Basis(Vector3.UP, random.randf() * TAU), 8, 5)
	if solid:
		_round_solid(pos, size * 0.4, tall)

## An arborvitae: a slim dark column of foliage, pointed at the top.
func _thuja(pos: Vector3, tall: float) -> void:
	var color := Color(0.14, 0.24, 0.12)
	var count := 11
	for k in range(count):
		var t := (k + 0.5) / count
		var wide := lerpf(0.8, 0.15, t * t) * (1.0 + random.randf_range(-0.06, 0.06))
		batch.ellipsoid(mats["lawn"], pos + Vector3(random.randf_range(-0.05, 0.05), tall * t, random.randf_range(-0.05, 0.05)), Vector3(wide, tall / count * 1.6, wide), _vary(color.lightened(t * 0.08), 0.02), Basis(Vector3.UP, random.randf() * TAU), 9, 5)
	_round_solid(pos, 0.5, tall)

## A clipped hedge from `p` to `q`: green, a little uneven along its top.
func _hedge(p: Vector2, q: Vector2, wide: float, high: float, color: Color) -> void:
	var long := p.distance_to(q)
	var count := maxi(1, ceili(long / 1.6))
	for k in range(count):
		var a := p.lerp(q, float(k) / count)
		var b := p.lerp(q, float(k + 1) / count)
		var top := high + random.randf_range(-0.12, 0.12)
		_along("lawn", a, b, wide + random.randf_range(-0.08, 0.08), 0.0, top, _vary(color, 0.025))
		var mid := (a + b) * 0.5
		batch.ellipsoid(mats["lawn"], Vector3(mid.x, top - 0.05, mid.y), Vector3(long / count * 0.62, 0.22, wide * 0.55), _vary(color.lightened(0.05), 0.03), Basis(Vector3.UP, atan2(-(q - p).y, (q - p).x)), 8, 4)
	_solid(Vector3((p.x + q.x) * 0.5, high * 0.5, (p.y + q.y) * 0.5), Vector3(long, high, wide), true, atan2(-(q - p).y, (q - p).x))

## A tree of the forest models by name: `look` Fir_1..3, Pine_A/B, Birch_A, Oak_B.
func _named_tree(look: String, pos: Vector3, tall: float, tint: Color = TREE_TINT, trunk: float = 0.3) -> void:
	_model(FOREST + look + ".gltf", pos, random.randf() * TAU, {"height": tall, "solid": false, "tint": tint, "far": 220.0, "shadows": true})
	if trunk > 0.0:
		_round_solid(pos, trunk, 3.0)

## A lime tree: the oak model twice, turned against itself, for a fuller crown.
func _lime(pos: Vector3, tall: float) -> void:
	_named_tree("Oak_B", pos, tall, Color(0.56, 0.62, 0.4), 0.3)
	_named_tree("Oak_B", pos, tall * 0.9, Color(0.52, 0.6, 0.38), 0.0)

## Everything around 13a that the photos show (see the head of this section).
func _lay_neighbours() -> void:
	_chunk("Neighbours")
	_lay_drive()
	_lay_bungalow()
	_lay_garage()
	_lay_number_13()
	_lay_neighbours_garden()
	_lay_street_side()

## The ground: the sidewalk along the street, the gravel drive, the cobbled yard before the
## gable and the garage, the gravel lane between 13a and 13c, the lawn of 13c.
func _lay_drive() -> void:
	# The sidewalk on the north side of the street, wide and grey (the cycle lanes are red).
	_part("asphalt", Vector3(5.0, 0.03, (WALK_Z.x + WALK_Z.y) * 0.5), Vector3(140.0, 0.05, WALK_Z.y - WALK_Z.x), Color(0.45, 0.45, 0.45))
	for x in range(-64, 75, 2):
		_part("plain", Vector3(x + 1.0, 0.058, WALK_Z.y), Vector3(1.96, 0.015, 0.08), Color(0.36, 0.36, 0.36))
	# The kerb between sidewalk and street.
	_part("granite", Vector3(5.0, 0.07, WALK_Z.y + 0.12), Vector3(140.0, 0.1, 0.22), Color(0.62, 0.62, 0.6))
	# A strip of dry grass between the fence and the sidewalk.
	_part("lawn", Vector3(5.0, 0.02, (FENCE_Z + WALK_Z.x) * 0.5), Vector3(140.0, 0.03, WALK_Z.x - FENCE_Z), Color(0.48, 0.47, 0.32))
	# The drive: gravel with two worn tracks, from the street to the yard.
	_part("gravel", Vector3(DRIVE_X, 0.035, 21.75), Vector3(3.6, 0.05, 24.5), Color(0.74, 0.72, 0.68))
	for side in [-0.75, 0.75]:
		_part("gravel", Vector3(DRIVE_X + side, 0.062, 21.75), Vector3(0.45, 0.01, 24.5), Color(0.62, 0.6, 0.56))
	# Where it meets the street it widens like a funnel.
	_flat(PackedVector2Array([Vector2(DRIVE_X - 1.9, 34.0), Vector2(DRIVE_X + 1.9, 34.0), Vector2(DRIVE_X + 3.4, 38.7), Vector2(DRIVE_X - 3.2, 38.7)]), 0.06, "asphalt", Color(0.4, 0.4, 0.4))
	# The yard: hexagonal grey pavers before the gable and the garage.
	# (Pavers before the garage and the door; gravel where the cars stand by the gable.)
	_part("cobble", Vector3(15.6, 0.04, 0.2), Vector3(10.6, 0.05, 10.0), Color(0.5, 0.5, 0.49))
	_part("gravel", Vector3(15.6, 0.038, 7.4), Vector3(10.6, 0.05, 4.4), Color(0.66, 0.64, 0.6))
	# The lane between 13a and 13c (where the cars stand), and the lawn of 13c.
	_part("gravel", Vector3(2.7, 0.03, 12.55), Vector3(25.4, 0.05, 4.1), Color(0.62, 0.6, 0.55))
	_part("lawn", Vector3(2.5, 0.016, 23.9), Vector3(25.6, 0.03, 18.6), Color(0.38, 0.44, 0.27))
	# Pebbles along the foot of the painted gable and the south wall.
	for k in range(90):
		var along := random.randf()
		var spot := Vector3(HOUSE.end.x + FACE + 0.2, 0.05, lerpf(HOUSE.position.y, HOUSE.end.y + 0.3, along)) if k < 45 else Vector3(lerpf(HOUSE.position.x + 0.5, HOUSE.end.x + 0.4, along), 0.05, HOUSE.end.y + FACE + 0.2)
		if k < 45 and absf(spot.z - 4.3) < 0.9:
			continue
		var size := random.randf_range(0.1, 0.2)
		batch.ellipsoid(mats["stonewall"], spot, Vector3(size, size * 0.6, size * 0.85), _vary(Color(0.72, 0.7, 0.66), 0.06), Basis(Vector3.UP, random.randf() * TAU), 6, 4)

## 13c: a white bungalow clad in boards, a low roof of red tiles, the blue door with its
## star on the side to the drive, the number on the gable to the lane; before it the lawn
## with the big walnut tree and a young fruit tree.
func _lay_bungalow() -> void:
	var poly := PackedVector2Array(BUNGALOW)
	var tall := 2.75
	var white := Color(0.93, 0.93, 0.91)
	for i in range(poly.size()):
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		var out := _outward(poly, i)
		# The gables are clad in upright, faintly blue boards; the long sides in white ones.
		var gable := p.distance_to(q) < 8.0
		_face(p, q, 0.0, tall, out, "cladding", Color(0.86, 0.89, 0.93) if gable else white)
		_face(p + out * 0.03, q + out * 0.03, 0.0, 0.3, out, "beton", Color(0.55, 0.55, 0.53))
		# Corner boards.
		_rod(Vector3(p.x + out.x * 0.04, 0.0, p.y + out.y * 0.04), Vector3(p.x + out.x * 0.04, tall, p.y + out.y * 0.04), Vector2(0.14, 0.14), Color(0.96, 0.96, 0.95), "plain")
	_gable_roof(poly, tall, white, Color(0.78, 0.44, 0.26))
	_solid_footprint(poly, tall + 1.8)
	# The side to the drive (east): the blue door with the white star, its little roof, a
	# window with its shutter half down, the window of the gable to the lane.
	var p := poly[2]
	var q := poly[3]
	var out := _outward(poly, 2)
	var step := (q - p).normalized()
	var yaw := atan2(-step.y, step.x)
	var door := p.lerp(q, 0.36) + out * 0.04
	batch.box(mats["plaster"], Vector3(door.x, 1.05, door.y), Vector3(1.0, 2.1, 0.05), Color(0.2, 0.36, 0.72), Basis(Vector3.UP, yaw))
	var star := lettering("✶", Vector3(door.x + out.x * 0.03, 1.35, door.y + out.y * 0.03), 120, Color("f0f0f0"))
	star.rotation.y = atan2(out.x, out.y)
	_part("plate", Vector3(door.x + out.x * 0.35, 2.35, door.y + out.y * 0.35), Vector3(1.5, 0.06, 0.8), Color(0.85, 0.85, 0.84), Vector3(0, rad_to_deg(yaw), -8))
	_part("stonewall", Vector3(door.x + out.x * 0.45, 0.08, door.y + out.y * 0.45), Vector3(1.2, 0.16, 0.8), Color(0.62, 0.6, 0.57), Vector3(0, rad_to_deg(yaw), 0))
	for at in [0.62, 0.86]:
		var spot := p.lerp(q, at) + out * 0.04
		# (The window beside the door is lit: somebody is at home.)
		if at < 0.7:
			_glow_box(Vector3(spot.x, 1.45, spot.y), Vector3(1.1, 1.1, 0.05), Color("ffd59a"), 1.3, Basis(Vector3.UP, yaw))
		else:
			batch.box(mats["plain"], Vector3(spot.x, 1.45, spot.y), Vector3(1.1, 1.1, 0.05), Color(0.06, 0.07, 0.09), Basis(Vector3.UP, yaw))
		batch.box(mats["shutter"], Vector3(spot.x + out.x * 0.02, 1.8, spot.y + out.y * 0.02), Vector3(1.1, 0.45, 0.05), Color(0.8, 0.8, 0.78), Basis(Vector3.UP, yaw))
		batch.box(mats["plain"], Vector3(spot.x, 0.88, spot.y) + Vector3(out.x, 0, out.y) * 0.06, Vector3(1.2, 0.05, 0.12), Color(0.9, 0.9, 0.9), Basis(Vector3.UP, yaw))
	# The gable to the lane (north): a small window framed in blue, the number between tiles.
	var north_p := poly[3]
	var north_q := poly[0]
	var north_out := _outward(poly, 3)
	var n_step := (north_q - north_p).normalized()
	var n_yaw := atan2(-n_step.y, n_step.x)
	var window := north_p.lerp(north_q, 0.3) + north_out * 0.05
	batch.box(mats["plate"], Vector3(window.x, 1.5, window.y), Vector3(0.9, 0.9, 0.05), Color(0.15, 0.3, 0.6), Basis(Vector3.UP, n_yaw))
	batch.box(mats["plain"], Vector3(window.x, 1.5, window.y) + Vector3(north_out.x, 0, north_out.y) * 0.01, Vector3(0.7, 0.7, 0.05), Color(0.06, 0.07, 0.09), Basis(Vector3.UP, n_yaw))
	var sign := north_p.lerp(north_q, 0.52) + north_out * 0.06
	var number := lettering("13c", Vector3(sign.x, 2.0, sign.y), 44, Color("3a3a3a"))
	number.outline_size = 0
	number.rotation.y = atan2(north_out.x, north_out.y)
	batch.box(mats["plain"], Vector3(sign.x, 2.0, sign.y) - Vector3(north_out.x, 0, north_out.y) * 0.02, Vector3(0.62, 0.22, 0.03), Color(0.95, 0.92, 0.82), Basis(Vector3.UP, n_yaw))
	# The lawn before it: the walnut tree, a young fruit tree, shrubs along the fence.
	# (The walnut has a big, full crown: two of the models turned against each other.)
	_lime(Vector3(10.0, 0, 21.5), 12.0)
	_named_tree("Birch_A", Vector3(7.4, 0, 18.2), 5.5, Color(0.52, 0.56, 0.44), 0.12)
	for spot in [Vector3(-8.0, 0, 31.5), Vector3(-4.0, 0, 31.8), Vector3(5.5, 0, 31.4), Vector3(12.5, 0, 30.8), Vector3(8.8, 0, 26.5)]:
		_bush(spot, random.randf_range(1.6, 2.4), Color(0.3, 0.4, 0.22))
	# Garden edging of the bed before the door, round the young tree.
	batch.cylinder(mats["ground"], Vector3(7.4, 0.0, 18.2), 1.4, 1.4, 0.05, Color(0.3, 0.24, 0.18), 16)
	# The narrow path of slabs from the drive to the door, and the bed along the house
	# with its edging stones (photo from the drive).
	var from := Vector2(4.9, 21.5)
	var to := Vector2(DRIVE_X - 1.9, 19.0)
	var steps := int(from.distance_to(to) / 0.75)
	for k in range(steps + 1):
		var at := from.lerp(to, float(k) / steps) + Vector2(0, sin(k * 0.5) * 0.4)
		batch.box(mats["beton"], Vector3(at.x, 0.03, at.y), Vector3(0.62, 0.05, 0.5), Color(0.66, 0.65, 0.62), Basis(Vector3.UP, random.randf_range(-0.12, 0.12)))
	_part("ground", Vector3(5.1, 0.02, 17.6), Vector3(0.9, 0.04, 5.6), Color(0.28, 0.22, 0.16))
	for k in range(14):
		batch.ellipsoid(mats["stonewall"], Vector3(5.6, 0.06, 15.0 + k * 0.4), Vector3(0.14, 0.08, 0.12), _vary(Color(0.66, 0.64, 0.6), 0.05), Basis.IDENTITY, 6, 4)

## The street fence of 13c and the Bergheimers: anthracite double-bar mats with green
## screening strips, the white board with the names at the drive.
func _street_fence(p: Vector2, q: Vector2, high: float, screened: bool) -> void:
	var long := p.distance_to(q)
	var count := maxi(1, ceili(long / 2.5))
	var post := Color(0.2, 0.22, 0.23)
	for k in range(count + 1):
		var at := p.lerp(q, float(k) / count)
		_part("metal", Vector3(at.x, high * 0.5, at.y), Vector3(0.07, high, 0.07), post)
	for row in range(5):
		var y := 0.1 + row * (high - 0.15) / 4.0
		_along("metal", p, q, 0.05, y, y + 0.05, post)
	if screened:
		# The green strips are woven through the mesh; a band of bare mesh above them.
		for band in range(4):
			var y0 := 0.12 + band * (high - 0.5) / 4.0
			_along("plaster", p, q, 0.025, y0, y0 + (high - 0.5) / 4.0 - 0.05, Color(0.2, 0.45, 0.38) if band % 2 == 0 else Color(0.17, 0.41, 0.34))
	# The upright wires of the double-bar mats, every 20 cm.
	var wires := int(long / 0.2)
	var offset := Vector2(-(q - p).y, (q - p).x).normalized() * 0.03
	for k in range(wires):
		var at := p.lerp(q, (k + 0.5) / wires) + offset
		_part("metal", Vector3(at.x, high * 0.5, at.y), Vector3(0.018, high - 0.1, 0.018), post)
	_solid(Vector3((p.x + q.x) * 0.5, high * 0.5, (p.y + q.y) * 0.5), Vector3(long, high, 0.08), true, atan2(-(q - p).y, (q - p).x))

## The double garage across the end of the yard: white, a flat roof with a red edge and
## panels on it, the open single box on the left, the grey sectional door on the right, the
## painted dog between them; a carport of dark wood at its side.
func _lay_garage() -> void:
	var g := GARAGE_13A
	var tall := 2.75
	var white := Color(0.94, 0.94, 0.93)
	var front := g.end.y
	_part("plaster", Vector3(g.get_center().x, tall * 0.5, g.position.y + 0.12), Vector3(g.size.x, tall, 0.24), white)
	_part("plaster", Vector3(g.position.x + 0.12, tall * 0.5, g.get_center().y), Vector3(0.24, tall, g.size.y), white)
	_part("plaster", Vector3(g.end.x - 0.12, tall * 0.5, g.get_center().y), Vector3(0.24, tall, g.size.y), white)
	# The front: piers and lintel round the two doors.
	_part("plaster", Vector3(g.position.x + 0.3, tall * 0.5, front - 0.12), Vector3(0.6, tall, 0.24), white)
	_part("plaster", Vector3(13.95, tall * 0.5, front - 0.12), Vector3(0.9, tall, 0.24), white)
	_part("plaster", Vector3(g.end.x - 0.25, tall * 0.5, front - 0.12), Vector3(0.5, tall, 0.24), white)
	_part("plaster", Vector3(g.get_center().x, 2.45, front - 0.12), Vector3(g.size.x, 0.6, 0.24), white)
	# Left: the open box, dark inside, the door up under the ceiling.
	_part("plain", Vector3(12.25, 1.1, g.get_center().y), Vector3(2.4, 2.2, g.size.y - 0.6), Color(0.08, 0.08, 0.08))
	_part("shutter", Vector3(12.25, 2.12, front - 1.2), Vector3(2.3, 0.05, 2.2), Color(0.85, 0.85, 0.84))
	_part("betonfloor", Vector3(12.25, 0.02, g.get_center().y), Vector3(2.4, 0.04, g.size.y - 0.4), Color(0.55, 0.55, 0.53))
	# Right: the sectional door.
	_part("shutter", Vector3(16.85, 1.08, front - 0.2), Vector3(4.5, 2.16, 0.06), Color(0.82, 0.83, 0.82))
	for k in range(4):
		_part("plain", Vector3(16.85, 0.54 * (k + 1), front - 0.16), Vector3(4.5, 0.025, 0.02), Color(0.62, 0.63, 0.62))
	_part("metal", Vector3(18.7, 1.0, front - 0.15), Vector3(0.05, 0.12, 0.04), Color(0.2, 0.2, 0.2))
	_picture("garage_hund.png", Vector3(13.95, 0.62, front + 0.005), Vector2(0.42, 0.68), Vector3(0, 0, 1))
	# The roof: a red edge all round, the panels on the right.
	_part("beton", Vector3(g.get_center().x, tall + 0.05, g.get_center().y), Vector3(g.size.x + 0.3, 0.1, g.size.y + 0.3), Color(0.4, 0.4, 0.4))
	for side in [[Vector3(g.get_center().x, tall + 0.12, front + 0.15), Vector3(g.size.x + 0.4, 0.34, 0.06)], [Vector3(g.get_center().x, tall + 0.12, g.position.y - 0.15), Vector3(g.size.x + 0.4, 0.34, 0.06)],
			[Vector3(g.position.x - 0.15, tall + 0.12, g.get_center().y), Vector3(0.06, 0.34, g.size.y + 0.4)], [Vector3(g.end.x + 0.15, tall + 0.12, g.get_center().y), Vector3(0.06, 0.34, g.size.y + 0.4)]]:
		_part("plain", side[0], side[1], Color(0.55, 0.13, 0.12))
	for k in range(4):
		var at := Vector3(15.6 + k * 1.05, tall + 0.45, g.get_center().y - 1.0)
		_part("plate", at, Vector3(1.0, 0.04, 1.7), Color(0.1, 0.13, 0.22), Vector3(-18, 0, 0))
		_part("metal", at - Vector3(0, 0.25, 0.6), Vector3(0.05, 0.45, 0.05), Color(0.5, 0.5, 0.5))
	_wall_lamp(Vector3(g.end.x - 0.6, 2.35, front + 0.08), Vector3(0, 0, 1), Color("ffd29a"), 1.2, 9.0, 0.02)
	_solid(Vector3(g.get_center().x, tall * 0.5, g.get_center().y), Vector3(g.size.x, tall, g.size.y))
	# The carport beside it: posts, a beam and a dark roof.
	var wood := Color(0.24, 0.17, 0.12)
	for z in [g.position.y + 0.2, g.end.y - 0.2]:
		_part("panelwood", Vector3(g.end.x + 1.4, 1.2, z), Vector3(0.14, 2.4, 0.14), wood)
		_solid(Vector3(g.end.x + 1.4, 1.2, z), Vector3(0.16, 2.4, 0.16))
	_part("panelwood", Vector3(g.end.x + 1.4, 2.45, g.get_center().y), Vector3(0.18, 0.22, g.size.y), wood)
	_part("panelwood", Vector3(g.end.x + 0.75, 2.62, g.get_center().y), Vector3(1.6, 0.1, g.size.y + 0.2), wood.darkened(0.2), Vector3(0, 0, -4))
	# Paving slabs and boxes stacked by the gable corner, as in the photos.
	_part("cobble", Vector3(10.9, 0.3, -1.6), Vector3(0.9, 0.6, 1.1), Color(0.6, 0.58, 0.55))
	_prop("plain", Vector3(11.0, 0.35, -0.4), Vector3(0.7, 0.7, 0.9), Color(0.13, 0.13, 0.13))

## No. 13, the Bergheimers' house: two storeys under a steep dark roof, the gable with the
## balcony towards the yard, the garage under it, the arch in the garden wall; a low wing to
## the east. Before it the tall blue spruce, a pine behind, laurel and rhododendron.
func _lay_number_13() -> void:
	var white := Color(0.94, 0.93, 0.9)
	var roof := Color(0.29, 0.2, 0.16)
	var main := NEIGHBOUR
	var tall := 5.6
	_rough_block(main, tall, white)
	var poly := PackedVector2Array([main.position, Vector2(main.end.x, main.position.y), main.end, Vector2(main.position.x, main.end.y)])
	var keep_pitch := 38.0
	var rise := main.size.y * 0.5 * tan(deg_to_rad(keep_pitch))
	# Ridge east-west, gables to the yard (west) and to the wing (east).
	_steep_roof(main, tall, rise, roof, white)
	_part("beton", Vector3(main.get_center().x + 2.5, tall + rise - 0.2, main.get_center().y - 1.0), Vector3(0.7, 2.2, 0.7), Color(0.55, 0.55, 0.56))
	_solid_footprint(poly, tall + 1.0)
	var west := main.position.x - 0.03
	# The garage under the house, brown; the window above; the balcony on the gable.
	_part("shutter", Vector3(west, 1.05, -10.0), Vector3(0.06, 2.1, 2.6), Color(0.38, 0.24, 0.16))
	_part("plain", Vector3(west, 2.2, -10.0), Vector3(0.08, 0.12, 2.9), Color(0.85, 0.85, 0.83))
	for spec in [[-9.8, 3.4, 1.4], [-4.0, 3.4, 1.2], [-6.6, 1.3, 1.0]]:
		_part("plain", Vector3(west, spec[1], spec[0]), Vector3(0.05, 1.2, spec[2]), Color(0.07, 0.08, 0.1))
		_part("plain", Vector3(west - 0.01, spec[1] - 0.66, spec[0]), Vector3(0.1, 0.06, spec[2] + 0.15), Color(0.9, 0.9, 0.9))
	var deck := 5.85
	_part("beton", Vector3(west - 0.7, deck, -7.6), Vector3(1.4, 0.18, 6.4), Color(0.75, 0.75, 0.74))
	_part("cladding", Vector3(west - 1.38, deck + 0.55, -7.6), Vector3(0.06, 0.95, 6.4), Color(0.62, 0.65, 0.68))
	for z in [-10.78, -4.42]:
		_part("cladding", Vector3(west - 0.7, deck + 0.55, z), Vector3(1.36, 0.95, 0.06), Color(0.62, 0.65, 0.68))
	_part("plain", Vector3(west, deck + 1.2, -8.6), Vector3(0.05, 2.1, 1.0), Color(0.07, 0.08, 0.1))
	_part("plain", Vector3(west, deck + 1.0, -6.4), Vector3(0.05, 1.3, 1.4), Color(0.07, 0.08, 0.1))
	# The way up to the door on the south side: steps and a lamp.
	for k in range(4):
		_part("granite", Vector3(main.position.x + 2.6, 0.09 + k * 0.17, main.end.y + 1.6 - k * 0.3), Vector3(1.4, 0.18, 0.3), Color(0.58, 0.56, 0.54))
	_solid(Vector3(main.position.x + 2.6, 0.35, main.end.y + 1.15), Vector3(1.4, 0.7, 1.2))
	_part("plate", Vector3(main.position.x + 2.6, 1.0, main.end.y + 0.02), Vector3(1.0, 2.0, 0.05), Color(0.32, 0.22, 0.15))
	_glow_box(Vector3(main.position.x + 3.6, 2.0, main.end.y + 0.1), Vector3(0.18, 0.26, 0.12), Color("ffe0a8"), 3.5)
	_light(Vector3(main.position.x + 3.6, 2.0, main.end.y + 0.6), Color("ffd8a0"), 0.9, 6.0, false, 0.02, 0.5, 70.0)
	# The arched garden wall at the north-west corner, with its brown gate.
	_part("plaster", Vector3(main.position.x - 2.4, 1.2, main.position.y + 0.12), Vector3(4.8, 2.4, 0.3), white)
	_part("plain", Vector3(main.position.x - 2.6, 1.0, main.position.y + 0.3), Vector3(1.1, 2.0, 0.05), Color(0.35, 0.22, 0.14))
	batch.cylinder(mats["plaster"], Vector3(main.position.x - 2.6, 2.0, main.position.y + 0.12), 0.62, 0.62, 0.3, white, 12, Basis(Vector3.RIGHT, PI / 2))
	_solid(Vector3(main.position.x - 2.4, 1.2, main.position.y + 0.12), Vector3(4.8, 2.4, 0.3))
	# The wing to the east (a lower roof) and the flat annex towards the garden.
	_rough_block(NEIGHBOUR_WING, 3.0, white)
	var wing := NEIGHBOUR_WING
	_gable_roof(PackedVector2Array([wing.position, Vector2(wing.end.x, wing.position.y), wing.end, Vector2(wing.position.x, wing.end.y)]), 3.0, white, roof)
	_solid(Vector3(wing.get_center().x, 2.0, wing.get_center().y), Vector3(wing.size.x, 4.0, wing.size.y))
	var annex := NEIGHBOUR_ANNEX
	_rough_block(annex, 2.8, white)
	_part("beton", Vector3(annex.get_center().x, 2.85, annex.get_center().y), Vector3(annex.size.x + 0.3, 0.12, annex.size.y + 0.3), Color(0.42, 0.42, 0.42))
	_solid(Vector3(annex.get_center().x, 1.45, annex.get_center().y), Vector3(annex.size.x, 2.9, annex.size.y))
	for x in [29.5, 32.3]:
		_house_window(Vector3(x, 1.5, annex.end.y), Vector3(0, 0, 1), 1.2, 1.2)
	# Windows all round the house and the wing: white frames, the shutters part way down.
	for x in [23.6, 27.0, 30.4]:
		for y in [1.4, 3.6]:
			_house_window(Vector3(x, y, main.position.y), Vector3(0, 0, -1), 1.1, 1.2)
	for x in [24.0, 32.0]:
		_house_window(Vector3(x, 3.6, main.end.y), Vector3(0, 0, 1), 1.1, 1.2)
	for z in [-10.5, -7.0, -3.5]:
		_house_window(Vector3(wing.end.x, 1.5, z), Vector3(1, 0, 0), 1.1, 1.2)
	for z in [-2.0, 1.8]:
		_house_window(Vector3(wing.end.x, 1.5, z), Vector3(1, 0, 0), 1.1, 1.2)
	# Its trees: the blue spruce at the corner of the yard (Henry's marker), a pine, a
	# thuja, the big laurel and rhododendron along the path.
	_named_tree("Fir_2", Vector3(21.4, 0, 0.9), 15.0, Color(0.34, 0.44, 0.46), 0.45)
	_named_tree("Pine_B", Vector3(25.5, 0, -15.0), 12.0, Color(0.4, 0.46, 0.4), 0.35)
	_named_tree("Fir_1", Vector3(17.0, 0, -13.8), 10.0, Color(0.32, 0.4, 0.34), 0.3)
	for spot in [Vector3(24.2, 0, 2.4), Vector3(26.8, 0, 3.0), Vector3(22.6, 0, -1.6)]:
		_bush(spot, random.randf_range(2.0, 2.8), Color(0.18, 0.3, 0.16))
	# Ivy round the foot of the spruce.
	batch.cylinder(mats["lawn"], Vector3(20.8, 0.0, 1.4), 2.4, 2.2, 0.12, Color(0.2, 0.32, 0.16), 14)

## (v0.96) What stands along the street in the photos: the traffic lights where the fire
## station's drive comes out (masts with arms over the lanes, the crossing), the danger sign
## "slippery when wet" by the drive of 13a, red-and-white posts and give-way signs on the
## islands of the fire station's drive, manhole covers in the sidewalk.
func _lay_street_furniture() -> void:
	_chunk("Street")
	var grey := Color(0.58, 0.6, 0.6)
	# The crossing at the fire station's west drive (x about -37): lights on both sides.
	var at := -37.5
	for side in [[38.6, 1.0], [46.0, -1.0]]:
		var reach: float = side[1]
		var foot := Vector3(at + (2.0 if reach > 0.0 else -2.0), 0, float(side[0]))
		batch.cylinder(mats["metal"], foot, 0.11, 0.09, 6.0, grey, 10)
		_round_solid(foot, 0.14, 6.0)
		_rod(foot + Vector3(0, 5.6, 0), foot + Vector3(0, 6.1, reach * 4.6), Vector2(0.1, 0.1), grey, "metal")
		for head: Vector3 in [foot + Vector3(0, 5.3, reach * 4.4), foot + Vector3(0.0, 3.0, reach * 0.2)]:
			_part("plain", head, Vector3(0.32, 0.95, 0.3), Color(0.08, 0.08, 0.09))
			_glow_ball(head + Vector3(0.0, -0.3, -reach * 0.16), 0.09, Color("39ff7a"), 4.0)
			_glow_ball(head + Vector3(0.0, 0.3, -reach * 0.16), 0.08, Color(0.25, 0.05, 0.05), 0.6)
		_part("plate", foot + Vector3(0, 1.1, 0), Vector3(0.25, 0.35, 0.2), Color(0.85, 0.82, 0.2))
	# The dashed crossing for cycles and walkers, the stop lines.
	for k in range(7):
		_part("plain", Vector3(at - 1.2, 0.058, 39.6 + k * 0.85), Vector3(0.5, 0.01, 0.5), Color(0.86, 0.86, 0.82))
		_part("plain", Vector3(at + 1.2, 0.058, 39.6 + k * 0.85), Vector3(0.5, 0.01, 0.5), Color(0.86, 0.86, 0.82))
	_part("plain", Vector3(at + 3.6, 0.058, 40.6), Vector3(0.35, 0.01, 2.8), Color(0.86, 0.86, 0.82))
	_part("plain", Vector3(at - 3.6, 0.058, 44.2), Vector3(0.35, 0.01, 2.8), Color(0.86, 0.86, 0.82))
	# The danger sign by the drive, with its plate below.
	var sign_foot := Vector3(DRIVE_X - 5.0, 0, WALK_Z.y - 0.4)
	batch.cylinder(mats["metal"], sign_foot, 0.04, 0.04, 2.9, grey, 8)
	_round_solid(sign_foot, 0.06, 2.9)
	var top := sign_foot + Vector3(0, 2.75, 0.05)
	_quad_out(top + Vector3(-0.45, -0.38, 0), top + Vector3(0.45, -0.38, 0), top + Vector3(0.0, 0.4, 0), top + Vector3(0.0, 0.4, 0), Vector3(0, 0, 1), "plain", Color(0.75, 0.1, 0.08))
	_quad_out(top + Vector3(-0.32, -0.29, 0.01), top + Vector3(0.32, -0.29, 0.01), top + Vector3(0.0, 0.26, 0.01), top + Vector3(0.0, 0.26, 0.01), Vector3(0, 0, 1), "plain", Color(0.96, 0.96, 0.95))
	var mark := lettering("!", top + Vector3(0, -0.08, 0.03), 60, Color("111111"))
	mark.outline_size = 0
	_part("plain", sign_foot + Vector3(0, 2.05, 0.04), Vector3(0.55, 0.3, 0.02), Color(0.96, 0.96, 0.95))
	var words := lettering("bei Nässe\nRutschgefahr", sign_foot + Vector3(0, 2.05, 0.06), 12, Color("111111"))
	words.outline_size = 0
	# Red-and-white posts and give-way signs on the noses of the fire station's islands.
	for spot: Vector3 in [Vector3(-38.6, 0, 50.2), Vector3(-25.6, 0, 50.4), Vector3(-19.2, 0, 50.0)]:
		batch.cylinder(mats["plain"], spot, 0.09, 0.09, 1.1, Color(0.95, 0.95, 0.95), 10)
		for k in range(3):
			batch.cylinder(mats["plain"], spot + Vector3(0, 0.12 + k * 0.32, 0), 0.095, 0.095, 0.14, Color(0.8, 0.1, 0.08), 10)
		_round_solid(spot, 0.12, 1.1)
		var post := spot + Vector3(0.4, 0, 0.0)
		batch.cylinder(mats["metal"], post, 0.035, 0.035, 2.3, grey, 8)
		var head := post + Vector3(0, 2.2, 0.05)
		_quad_out(head + Vector3(-0.4, 0.3, 0), head + Vector3(0.4, 0.3, 0), head + Vector3(0, -0.4, 0), head + Vector3(0, -0.4, 0), Vector3(0, 0, 1), "plain", Color(0.8, 0.1, 0.08))
		_quad_out(head + Vector3(-0.27, 0.21, 0.01), head + Vector3(0.27, 0.21, 0.01), head + Vector3(0, -0.26, 0.01), head + Vector3(0, -0.26, 0.01), Vector3(0, 0, 1), "plain", Color(0.96, 0.96, 0.95))
	# No stopping at the fire station's drive, with the plate "Feuerwehrzufahrt".
	for spot: Vector3 in [Vector3(-23.6, 0, 52.2), Vector3(-40.4, 0, 52.4)]:
		batch.cylinder(mats["metal"], spot, 0.035, 0.035, 2.6, grey, 8)
		_round_solid(spot, 0.06, 2.6)
		var disc := Basis(Vector3.RIGHT, PI / 2)
		batch.cylinder(mats["plain"], spot + Vector3(0, 2.35, -0.03), 0.32, 0.32, 0.02, Color(0.8, 0.1, 0.08), 18, disc)
		batch.cylinder(mats["plain"], spot + Vector3(0, 2.35, -0.045), 0.25, 0.25, 0.02, Color(0.12, 0.3, 0.65), 18, disc)
		for turn in [PI / 4, -PI / 4]:
			batch.box(mats["plain"], spot + Vector3(0, 2.35, -0.06), Vector3(0.5, 0.06, 0.01), Color(0.8, 0.1, 0.08), Basis(Vector3(0, 0, 1), turn))
		_part("plain", spot + Vector3(0, 1.9, -0.04), Vector3(0.5, 0.22, 0.02), Color(0.96, 0.96, 0.95))
		var plate := lettering("Feuerwehr-\nzufahrt", spot + Vector3(0, 1.9, -0.06), 10, Color("111111"))
		plate.rotation.y = PI
		plate.outline_size = 0
	# Manhole covers in the sidewalk and in the drive's mouth.
	for spot: Vector3 in [Vector3(DRIVE_X - 1.0, 0.06, 37.4), Vector3(DRIVE_X + 2.6, 0.065, 38.2), Vector3(-6.0, 0.058, 36.8), Vector3(30.0, 0.058, 37.0)]:
		batch.cylinder(mats["metal"], spot, 0.32, 0.32, 0.015, Color(0.2, 0.2, 0.2), 14)
	# West of the fire station the path for cycles and walkers leaves the street and runs
	# on its own under the railway bridge, a strip of grass and a hedge between (Street View).
	var path := [Vector2(-46.0, 47.6), Vector2(-60.0, 51.0), Vector2(-100.0, 53.0), Vector2(-150.0, 55.2)]
	for i in range(path.size() - 1):
		var p: Vector2 = path[i]
		var q: Vector2 = path[i + 1]
		_along("asphalt", p, q, 2.6, 0.0, 0.05, Color(0.4, 0.4, 0.41))
		if i > 0 and absf((p.x + q.x) * 0.5 - RAIL_CROSSING.x) > 30.0:
			_hedge(p + Vector2(0, -1.8), q + Vector2(0, -1.8), 0.8, 1.1, Color(0.22, 0.33, 0.18))
	for spot: Vector3 in [Vector3(-60.5, 0, 51.0), Vector3(-88.0, 0, 52.4)]:
		batch.cylinder(mats["plain"], spot, 0.09, 0.09, 1.1, Color(0.95, 0.95, 0.95), 10)
		for k in range(3):
			batch.cylinder(mats["plain"], spot + Vector3(0, 0.12 + k * 0.32, 0), 0.095, 0.095, 0.14, Color(0.8, 0.1, 0.08), 10)
		_round_solid(spot, 0.12, 1.1)
	# The banner of the flea market on the fire station's lawn.
	var banner := Vector3(-9.0, 0, 63.0)
	for x in [-1.6, 1.6]:
		_part("metal", banner + Vector3(x, 0.9, 0), Vector3(0.06, 1.8, 0.06), Color(0.7, 0.7, 0.7))
	_part("plain", banner + Vector3(0, 1.15, 0), Vector3(3.2, 1.3, 0.03), Color(0.95, 0.93, 0.86))
	_part("plain", banner + Vector3(-0.8, 1.15, -0.02), Vector3(1.4, 1.1, 0.01), Color(0.72, 0.45, 0.25))
	var fair := lettering("FLOHMARKT\nSa · 8–14 Uhr", banner + Vector3(0.65, 1.2, -0.04), 30, Color("8a1a12"))
	fair.rotation.y = PI
	fair.outline_size = 0
	_solid(banner + Vector3(0, 1.0, 0), Vector3(3.3, 2.0, 0.1))
	# Maize west of the fire station too, between the drive and the railway.
	# (Set back behind a row of trees along the cycle path, as on Street View.)
	for k in range(5):
		_lime(Vector3(-56.0 - k * 8.5, 0, 58.2 + random.randf_range(-0.6, 0.6)), random.randf_range(8.5, 11.0))
	# Behind them rough meadow with a few trees (Street View shows no field here).
	for k in range(7):
		_named_tree(["Oak_B", "Birch_A"][k % 2], Vector3(-58.0 - random.randf_range(0, 22), 0, 68.0 + random.randf_range(0, 30)), random.randf_range(8.0, 12.0), Color(0.48, 0.55, 0.4), 0.3)

## (v0.96, the aerial photo) Behind the works, towards the railway, the gate maker's yard:
## gravel, stacks of gate panels under tarpaulins, pallets, containers, and the yellow tower
## crane that is seen from the whole street.
func _lay_works_yard() -> void:
	_chunk("WorksYard")
	_flat(PackedVector2Array([Vector2(-88.0, -17.0), Vector2(-31.0, -17.0), Vector2(-31.0, -24.0), Vector2(-88.0, -24.5)]), 0.03, "gravel", Color(0.6, 0.58, 0.53))
	_flat(PackedVector2Array([Vector2(-88.0, -27.5), Vector2(-40.0, -27.0), Vector2(-40.0, -44.0), Vector2(-86.0, -44.0)]), 0.03, "gravel", Color(0.58, 0.56, 0.51))
	for k in range(7):
		var at := Vector3(-80.0 + k * 5.5, 0, -31.0 + (k % 2) * 6.0)
		var high := random.randf_range(0.8, 1.6)
		_prop("shutter", at + Vector3(0, high * 0.5, 0), Vector3(4.2, high, 1.3), [Color(0.85, 0.85, 0.83), Color(0.35, 0.37, 0.4), Color(0.55, 0.36, 0.22)][k % 3])
		_part("cloth", at + Vector3(0, high + 0.05, 0), Vector3(4.3, 0.1, 1.4), Color(0.2, 0.32, 0.5))
	for k in range(5):
		_prop("panelwood", Vector3(-58.0 + k * 1.4, 0.4, -40.0), Vector3(1.2, 0.8, 1.0), Color(0.6, 0.48, 0.32))
	_prop("plate", Vector3(-46.0, 1.3, -38.0), Vector3(6.0, 2.6, 2.4), Color(0.2, 0.36, 0.55))
	_prop("plate", Vector3(-46.0, 1.3, -34.6), Vector3(6.0, 2.6, 2.4), Color(0.62, 0.22, 0.16))
	# Solar panels on the works' roof too (aerial photo).
	var row := WORKS.position.y + 1.5
	while row < WORKS.end.y - 2.0:
		var col := WORKS.position.x + 1.0
		while col < WORKS.end.x - 2.0:
			_part("plate", Vector3(col + 0.5, WORKS_TOP + 0.6, row + 0.6), Vector3(1.0, 0.04, 1.7), Color(0.1, 0.13, 0.24), Vector3(-15, 0, 0))
			col += 1.1
		row += 3.2
	# The tower crane: a lattice mast, the cab, the jib over the yard, its counterweight.
	var foot := Vector3(-78.0, 0, -38.0)
	var yellow := Color(0.92, 0.72, 0.12)
	var high := 24.0
	_prop("beton", foot + Vector3(0, 0.5, 0), Vector3(4.0, 1.0, 4.0), Color(0.6, 0.6, 0.58))
	var corners := [Vector3(-0.8, 0, -0.8), Vector3(0.8, 0, -0.8), Vector3(0.8, 0, 0.8), Vector3(-0.8, 0, 0.8)]
	for c: Vector3 in corners:
		_part("metal", foot + c + Vector3(0, high * 0.5, 0), Vector3(0.12, high, 0.12), yellow)
	var y := 1.0
	while y < high:
		for i in range(4):
			var a: Vector3 = corners[i]
			var b: Vector3 = corners[(i + 1) % 4]
			_rod(foot + a + Vector3(0, y, 0), foot + b + Vector3(0, y + 2.0, 0), Vector2(0.06, 0.06), yellow, "metal")
		y += 2.0
	_solid(foot + Vector3(0, high * 0.5, 0), Vector3(1.8, high, 1.8))
	_part("plate", foot + Vector3(1.4, high + 0.9, 0), Vector3(1.8, 1.8, 1.6), Color(0.85, 0.85, 0.82))
	var jib := Vector3(0.8, 0, 0.6).normalized()
	_rod(foot + Vector3(0, high + 2.2, 0) - jib * 8.0, foot + Vector3(0, high + 2.2, 0) + jib * 28.0, Vector2(1.0, 1.0), yellow, "metal")
	_part("beton", foot + Vector3(0, high + 1.3, 0) - jib * 7.0, Vector3(2.0, 1.6, 2.0), Color(0.55, 0.55, 0.55))
	_part("metal", foot + Vector3(0, high + 4.2, 0), Vector3(0.5, 4.0, 0.5), yellow)
	for end in [jib * 20.0, -jib * 7.0]:
		_rod(foot + Vector3(0, high + 6.0, 0), foot + Vector3(0, high + 2.7, 0) + end, Vector2(0.05, 0.05), Color(0.3, 0.3, 0.3), "metal")
	var hook := foot + jib * 18.0
	_rod(hook + Vector3(0, high + 1.7, 0), hook + Vector3(0, 9.0, 0), Vector2(0.03, 0.03), Color(0.25, 0.25, 0.25), "metal")
	_part("metal", hook + Vector3(0, 8.8, 0), Vector3(0.5, 0.5, 0.3), Color(0.9, 0.6, 0.1))
	_glow_ball(foot + Vector3(0, high + 6.3, 0), 0.14, Color("ff3020"), 5.0)

## (v0.96) The lime trees between the street and the maize on the south side (Henry's
## photos from the drive), and on the green before the fire station.
func _lay_street_trees() -> void:
	var x := 9.5
	while x < 80.0:
		_lime(Vector3(x + random.randf_range(-1.0, 1.0), 0, 50.2 + random.randf_range(-0.4, 0.4)), random.randf_range(9.5, 11.5))
		x += random.randf_range(10.0, 13.0)
	# Along the railway embankment by the bridge, both sides of the street.
	for spot in [Vector2(-82.0, 30.0), Vector2(-86.0, 24.0), Vector2(-84.0, 58.0), Vector2(-88.0, 64.0), Vector2(-118.0, 28.0), Vector2(-121.0, 60.0)]:
		_named_tree(["Oak_B", "Birch_A"][random.randi() % 2], Vector3(spot.x, 0, spot.y), random.randf_range(9.0, 13.0), Color(0.48, 0.55, 0.4), 0.3)

## A window in a wall that looks along `out`: dark glass, a white frame and sill, the grey
## roller shutter part way down.
func _house_window(at: Vector3, out: Vector3, wide: float, high: float) -> void:
	var yaw := atan2(out.x, out.z)
	var turn := Basis(Vector3.UP, yaw)
	batch.box(mats["plain"], at + out * 0.02, Vector3(wide + 0.16, high + 0.16, 0.04), Color(0.93, 0.93, 0.92), turn)
	# (Now and then a room behind it with the light still on.)
	if random.randf() < 0.25:
		_glow_box(at + out * 0.04, Vector3(wide, high, 0.03), Color("ffcf8f"), 2.0, turn)
	else:
		batch.box(mats["plain"], at + out * 0.04, Vector3(wide, high, 0.03), Color(0.07, 0.08, 0.1), turn)
	var down := random.randf_range(0.15, 0.6)
	batch.box(mats["shutter"], at + out * 0.06 + Vector3(0, high * 0.5 - high * down * 0.5, 0), Vector3(wide, high * down, 0.03), Color(0.62, 0.6, 0.56), turn)
	batch.box(mats["plain"], at + out * 0.08 + Vector3(0, -high * 0.5 - 0.06, 0), Vector3(wide + 0.2, 0.05, 0.14), Color(0.85, 0.85, 0.84), turn)

## Walls in rough white plaster, a dark plinth.
func _rough_block(box: Rect2, tall: float, color: Color) -> void:
	_part("plaster", Vector3(box.get_center().x, tall * 0.5, box.get_center().y), Vector3(box.size.x, tall, box.size.y), color)
	_part("beton", Vector3(box.get_center().x, 0.2, box.get_center().y), Vector3(box.size.x + 0.06, 0.4, box.size.y + 0.06), color.darkened(0.4))

## A steep saddle roof over `box`, its ridge along x, with white gables and red-brown boards.
func _steep_roof(box: Rect2, tall: float, rise: float, color: Color, wall: Color) -> void:
	var half := box.size.y * 0.5
	var mid := box.get_center().y
	var over := 0.6
	for side in [-1.0, 1.0]:
		var eave: float = mid + side * (half + over)
		var drop := over * rise / half
		var a := Vector3(box.position.x - 0.5, tall - drop, eave)
		var b := Vector3(box.end.x + 0.5, tall - drop, eave)
		var c := Vector3(box.end.x + 0.5, tall + rise, mid)
		var d := Vector3(box.position.x - 0.5, tall + rise, mid)
		if (b - a).cross(d - a).y < 0.0:
			batch.quad(mats["slate"], a, d, c, b, color)
			batch.quad(mats["slate"], a - Vector3(0, 0.12, 0), b - Vector3(0, 0.12, 0), c - Vector3(0, 0.12, 0), d - Vector3(0, 0.12, 0), color.darkened(0.4))
		else:
			batch.quad(mats["slate"], a, b, c, d, color)
			batch.quad(mats["slate"], a - Vector3(0, 0.12, 0), d - Vector3(0, 0.12, 0), c - Vector3(0, 0.12, 0), b - Vector3(0, 0.12, 0), color.darkened(0.4))
		_rod(a, b, Vector2(0.06, 0.22), Color(0.4, 0.2, 0.13))
		for x in [box.position.x - 0.5, box.end.x + 0.5]:
			_rod(Vector3(x, tall - drop, eave), Vector3(x, tall + rise, mid), Vector2(0.06, 0.24), Color(0.4, 0.2, 0.13))
	for x in [box.position.x, box.end.x]:
		var out := -1.0 if x < box.get_center().x else 1.0
		var a := Vector3(x, tall, mid - half)
		var b := Vector3(x, tall, mid + half)
		var top := Vector3(x, tall + rise, mid)
		if (b - a).cross(top - a).x * out < 0.0:
			batch.triangle(mats["plaster"], a, top, b, wall)
		else:
			batch.triangle(mats["plaster"], a, b, top, wall)

## The Bergheimers' garden between the drive and Im See as it is seen from the street and
## the drive: rough lawn, the beds with kale and stakes, the white frame for the beans,
## hazel, laurel and lilac bushes along the drive, the stone wall with the hedge along Im
## See that screens the garden behind (Henry's markers 5, 6 and 7).
func _lay_neighbours_garden() -> void:
	var meadow := PackedVector2Array([Vector2(19.6, 4.4), Vector2(41.5, 4.4), Vector2(43.0, 15.5), Vector2(26.4, 29.3), Vector2(19.6, 33.0)])
	_flat(meadow, 0.018, "lawn", Color(0.48, 0.47, 0.3))
	# Three beds of kale and leeks, stakes between them.
	for k in range(3):
		var bed := Vector3(27.5 + k * 2.6, 0.0, 12.0)
		_part("ground", bed + Vector3(0, 0.08, 0), Vector3(1.4, 0.16, 5.0), Color(0.3, 0.23, 0.17))
		for row in range(6):
			batch.ellipsoid(mats["lawn"], bed + Vector3(random.randf_range(-0.3, 0.3), 0.3, -2.1 + row * 0.85), Vector3(0.2, 0.15, 0.2), _vary(Color(0.3, 0.4, 0.34), 0.04), Basis.IDENTITY, 7, 4)
		_part("panelwood", bed + Vector3(0.75, 0.6, 2.2), Vector3(0.04, 1.2, 0.04), Color(0.6, 0.5, 0.34))
	# The white frame (a bean arch) as in the photo from the yard.
	var frame := Vector3(26.5, 0, 7.5)
	for x in [-1.3, 1.3]:
		for z in [-1.0, 1.0]:
			_part("plain", frame + Vector3(x, 1.0, z), Vector3(0.06, 2.0, 0.06), Color(0.9, 0.9, 0.88))
	for z in [-1.0, 1.0]:
		_part("plain", frame + Vector3(0, 2.0, z), Vector3(2.7, 0.06, 0.06), Color(0.9, 0.9, 0.88))
	# Hazel and lilac in a loose row along the drive (its east side), laurel at the street.
	var z := 6.0
	while z < 31.0:
		# (Hazel grows as a bunch of thin stems: the small birch model stands in for it.)
		if random.randf() < 0.45:
			_named_tree("Birch_A", Vector3(DRIVE_X + 3.2 + random.randf_range(-0.4, 0.6), 0, z), random.randf_range(3.6, 5.2), Color(0.5, 0.58, 0.4), 0.15)
		else:
			_bush(Vector3(DRIVE_X + 3.0 + random.randf_range(-0.4, 0.6), 0, z), random.randf_range(2.4, 3.4), Color(0.27, 0.38, 0.2), random.randf_range(2.6, 3.6))
		z += random.randf_range(3.0, 4.2)
	# The big cherry laurel at the corner by the street (photo along the sidewalk).
	_hedge(Vector2(20.6, 34.2), Vector2(26.5, 32.4), 1.6, 2.7, Color(0.13, 0.26, 0.11))
	# Dark arborvitae beside the drive near the street (the photo from the gate).
	for spot in [Vector3(19.9, 0, 31.6), Vector3(20.4, 0, 28.9), Vector3(20.1, 0, 25.8)]:
		_thuja(spot, random.randf_range(4.2, 5.6))
	_bush(Vector3(24.5, 0, 31.2), 2.6, Color(0.2, 0.32, 0.16), 2.4)
	for spot in [Vector3(33.0, 0, 7.2), Vector3(38.5, 0, 9.0), Vector3(36.0, 0, 14.5)]:
		_bush(spot, random.randf_range(2.4, 3.2), Color(0.28, 0.38, 0.22), random.randf_range(2.6, 3.4))
	_named_tree("Birch_A", Vector3(31.5, 0, 17.5), 8.0, Color(0.5, 0.55, 0.42), 0.2)
	# (After the photos from the drive the garden is much fuller:) more hazel, lilac and
	# fruit bushes all over it, the kitchen garden fenced with posts and two wires.
	var dense := RandomNumberGenerator.new()
	dense.seed = 1313
	var placed := 0
	var tries := 0
	while placed < 22 and tries < 400:
		tries += 1
		var spot := Vector2(dense.randf_range(21.5, 42.0), dense.randf_range(5.0, 31.0))
		if not Geometry2D.is_point_in_polygon(spot, meadow):
			continue
		if Rect2(24.8, 5.8, 10.6, 10.6).has_point(spot):
			continue
		if dense.randf() < 0.35:
			_named_tree(["Birch_A", "Oak_B"][dense.randi() % 2], Vector3(spot.x, 0, spot.y), dense.randf_range(3.8, 6.5), Color(0.48, 0.56, 0.4), 0.15)
		else:
			_bush(Vector3(spot.x, 0, spot.y), dense.randf_range(2.0, 3.4), Color(0.27, 0.37, 0.2), dense.randf_range(2.2, 3.6))
		placed += 1
	var posts := [Vector2(25.2, 6.2), Vector2(35.0, 6.2), Vector2(35.0, 16.0), Vector2(25.2, 16.0)]
	for i in range(4):
		var p0: Vector2 = posts[i]
		var p1: Vector2 = posts[(i + 1) % 4]
		var count := int(p0.distance_to(p1) / 2.4)
		for k in range(count):
			var at := p0.lerp(p1, float(k) / count)
			_part("panelwood", Vector3(at.x, 0.65, at.y), Vector3(0.08, 1.3, 0.08), Color(0.5, 0.42, 0.3))
		if i == 3:
			continue
		for y in [0.5, 1.1]:
			_along("metal", p0, p1, 0.015, y, y + 0.015, Color(0.55, 0.55, 0.55))
	# The stone wall with the clipped hedge along Im See (from the house to the north).
	var p := Vector2(44.2, 9.0)
	var q := Vector2(66.2, -18.3)
	var across := Vector2(-(q - p).y, (q - p).x).normalized()
	if across.x > 0.0:
		across = -across
	_along("beton", p, q, 0.32, 0.0, 0.55, Color(0.72, 0.72, 0.7), true)
	_along("granite", p, q, 0.38, 0.55, 0.6, Color(0.66, 0.66, 0.64))
	_hedge(p + across * 0.75, q + across * 0.75, 1.1, 2.3, Color(0.2, 0.33, 0.17))
	for k in range(5):
		var spot := p.lerp(q, (k + 0.5) / 5.0) + across * random.randf_range(3.0, 6.0)
		_named_tree(["Birch_A", "Oak_B", "Fir_3"][k % 3], Vector3(spot.x, 0, spot.y), random.randf_range(8.0, 12.0), Color(0.42, 0.5, 0.4), 0.25)

## By the street: the fence of 13c with its screening, the board with the names at the
## drive, the grey and the green cabinet on the other side of it, the gate of the works.
func _lay_street_side() -> void:
	_street_fence(Vector2(-10.0, FENCE_Z), Vector2(DRIVE_X - 2.1, FENCE_Z), 1.75, true)
	# The board at the drive.
	var board := Vector3(DRIVE_X - 2.6, 1.35, FENCE_Z + 0.06)
	_part("plain", board, Vector3(0.9, 1.15, 0.03), Color(0.95, 0.95, 0.94))
	var names := lettering("Sanderstraße\n13 · 13a · 13c", board + Vector3(0, 0.1, 0.03), 26, Color("33475a"))
	names.outline_size = 0
	# The letterboxes on their post beside the board, one for each house.
	var boxes := Vector3(DRIVE_X - 1.6, 0, FENCE_Z + 0.4)
	_part("metal", boxes + Vector3(0, 0.6, 0), Vector3(0.08, 1.2, 0.08), Color(0.3, 0.3, 0.32))
	for k in range(3):
		_part("metal", boxes + Vector3(-0.42 + k * 0.42, 1.25, 0), Vector3(0.38, 0.32, 0.26), [Color(0.2, 0.22, 0.24), Color(0.85, 0.85, 0.83), Color(0.2, 0.22, 0.24)][k])
		_part("plain", boxes + Vector3(-0.42 + k * 0.42, 1.32, 0.135), Vector3(0.26, 0.02, 0.01), Color(0.05, 0.05, 0.05))
	_solid(boxes + Vector3(0, 0.7, 0), Vector3(1.3, 1.4, 0.3))
	# The bins of 13c by its gable to the lane, a stack of tyres beside them.
	for k in range(4):
		var bin := Vector3(-2.4 + k * 0.75, 0, 14.15)
		var colour: Color = [Color(0.08, 0.08, 0.09), Color(0.15, 0.3, 0.6), Color(0.85, 0.7, 0.12), Color(0.35, 0.22, 0.12)][k]
		_part("plain", bin + Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 0.7), colour)
		_part("plain", bin + Vector3(0, 1.03, -0.02), Vector3(0.64, 0.06, 0.76), colour.darkened(0.15))
		_solid(bin + Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 0.7))
	for k in range(4):
		batch.cylinder(mats["rubber"], Vector3(2.6, 0.02 + k * 0.22, 14.3), 0.34, 0.34, 0.2, Color(0.06, 0.06, 0.06), 14)
	_round_solid(Vector3(2.6, 0, 14.3), 0.35, 0.9)
	# The cabinets right of the drive.
	_prop("plaster", Vector3(DRIVE_X + 3.6, 0.65, 35.2), Vector3(1.5, 1.3, 0.55), Color(0.58, 0.63, 0.54))
	for k in range(5):
		_part("plain", Vector3(DRIVE_X + 3.0 + k * 0.26, 0.7 + sin(k * 1.7) * 0.2, 35.49), Vector3(0.18, 0.05, 0.01), [Color(0.1, 0.1, 0.1), Color(0.8, 0.82, 0.86), Color(0.55, 0.1, 0.5)][k % 3], Vector3(0, 0, k * 25.0))
	_prop("plaster", Vector3(DRIVE_X + 2.0, 0.6, 34.6), Vector3(0.55, 1.2, 0.35), Color(0.8, 0.8, 0.78))
	# The Bergheimers' fence along the street (plain mats, no screening) and their gate.
	_street_fence(Vector2(-58.0, FENCE_Z - 1.5), Vector2(-23.0, FENCE_Z - 1.0), 1.6, false)
	_street_fence(Vector2(-16.5, FENCE_Z - 1.0), Vector2(-10.0, FENCE_Z), 1.6, false)
	for spot in [Vector3(-52.0, 0, 30.5), Vector3(-41.0, 0, 30.8), Vector3(-30.0, 0, 31.0), Vector3(-13.5, 0, 31.4)]:
		_bush(spot, random.randf_range(1.6, 2.2), Color(0.3, 0.42, 0.2))
	# The works' board on two posts behind the fence, as at the real gate maker's.
	var sign_at := Vector3(-27.5, 0, FENCE_Z - 2.2)
	for x in [-0.75, 0.75]:
		_part("metal", sign_at + Vector3(x, 1.3, 0), Vector3(0.1, 2.6, 0.1), Color(0.75, 0.76, 0.76))
	_part("plain", sign_at + Vector3(0, 1.75, 0), Vector3(1.4, 1.7, 0.05), Color(0.95, 0.95, 0.94))
	_part("plain", sign_at + Vector3(0, 2.38, 0.03), Vector3(1.3, 0.34, 0.02), Color(0.16, 0.3, 0.55))
	var words := lettering("BRETTNER\nTORBAU", sign_at + Vector3(0, 2.38, 0.06), 30, Color("f4f4f4"))
	words.outline_size = 0
	var list := lettering("Industrietore\nGaragentore\nAntriebe\nService", sign_at + Vector3(0, 1.55, 0.04), 20, Color("2c3e55"))
	list.outline_size = 0
	_solid(sign_at + Vector3(0, 1.3, 0), Vector3(1.6, 2.6, 0.12))
	# Banners on the front of the works, a window band framed in blue.
	for spec in [[-28.4, Color(0.94, 0.94, 0.93), Color(0.75, 0.12, 0.1), "TORE"], [-19.8, Color(0.95, 0.93, 0.9), Color(0.55, 0.2, 0.18), "ANTRIEBE"]]:
		var spot := Vector3(float(spec[0]), 4.0, WORKS.end.y + 0.27)
		_part("plain", spot, Vector3(2.2, 2.6, 0.03), spec[1])
		_part("plain", spot + Vector3(0, 0.95, 0.02), Vector3(2.0, 0.5, 0.02), spec[2])
		var banner := lettering(str(spec[3]), spot + Vector3(0, 0.95, 0.05), 40, Color("f4f4f4"))
		banner.outline_size = 0
	for x in [-17.2, -14.6, -12.0]:
		_part("plain", Vector3(x, 4.6, WORKS.end.y + 0.27), Vector3(1.9, 1.5, 0.04), Color(0.22, 0.3, 0.55))
		_part("plain", Vector3(x, 4.6, WORKS.end.y + 0.29), Vector3(1.7, 1.3, 0.03), Color(0.1, 0.13, 0.17))

# ---------------------------------------------------------------- the house 13a

## The ground floor after the owner's video: the front (south) to the street, the garden
## behind the music room (north), the annex to the west, through it into the works.
func _lay_house() -> void:
	_begin_zone("house", "villa", ["town"])
	area = ""
	_own_dice(41313)
	var t := ROOM_TALL
	var skin := {"skin_top": EAVES, "skin_mat": "plaster", "skin_tint": Color(0.93, 0.89, 0.76)}
	_room("hall", ground, Rect2(3, 3, 7, 7.5), t, "entry", _with(skin, {"skin": [EAST, SOUTH]}))
	_room("kitchen", ground, Rect2(-3.5, 4.8, 6.5, 5.7), t, "kitchen", _with(skin, {"skin": [SOUTH]}))
	_room("utility", ground, Rect2(-10, 4.8, 6.5, 5.7), t, "store", _with(skin, {"skin": [SOUTH]}))
	_room("side_hall", ground, Rect2(-10, 3, 13, 1.8), t, "parquet")
	_room("corridor", ground, Rect2(5, -4, 1.8, 7), t, "parquet")
	_room("study", ground, Rect2(6.8, -4, 3.2, 7), t, "study", _with(skin, {"skin": [EAST]}))
	_room("bath", ground, Rect2(-0.5, -1, 5.5, 4), t, "bath")
	_room("office", ground, Rect2(-5, -1, 4.5, 4), t, "office")
	_room("dogroom", ground, Rect2(-8.2, -1, 3.2, 4), t, "green")
	_room("annex", ground, Rect2(-10, -10.5, 1.8, 13.5), t, "annex", _with(skin, {"skin": [NORTH]}))
	_room("bedroom", ground, Rect2(-8.2, -5.5, 7.7, 4.5), t, "yellow")
	_room("pc", ground, Rect2(-8.2, -10.5, 4.7, 5), t, "parquet", _with(skin, {"skin": [NORTH]}))
	_room("storage", ground, Rect2(-3.5, -10.5, 3, 5), t, "green", _with(skin, {"skin": [NORTH]}))
	_room("pantry", ground, Rect2(-0.5, -4, 5.5, 3), t, "store")
	_room("music", ground, Rect2(-0.5, -10.5, 10.5, 6.5), t, "music", _with(skin, {"skin": [NORTH, EAST]}))
	# Ways out: the front door under its canopy, the garden door with its iron grille.
	# (v0.96, Henry's photos) The front door lies in the painted east gable, under the blue canopy.
	_opening("hall", EAST, 4.3, 1.3)
	_opening("music", NORTH, 4.5, 1.3)
	_door("side_hall", "hall", 3.9, 1.2)
	_door("hall", "corridor", 5.9, 1.2)
	_door("side_hall", "kitchen", 0.0, 1.1)
	_door("side_hall", "utility", -6.5, 1.0)
	_door("bath", "side_hall", 1.8, 1.0)
	_door("office", "side_hall", -2.8, 1.0)
	_door("annex", "side_hall", -9.1, 1.1)
	_door("corridor", "study", 0.0, 1.0)
	_door("music", "corridor", 5.9, 1.2)
	_door("pantry", "corridor", -2.5, 1.0)
	_door("annex", "dogroom", 1.0, 1.0)
	_door("annex", "bedroom", -3.2, 1.0)
	_door("annex", "pc", -8.0, 1.0)
	_door("pc", "storage", -8.0, 1.0)
	_door("dogroom", "bedroom", -6.6, 1.0)
	for spec in [
		["hall", SOUTH, 4.6], ["hall", SOUTH, 7.6], ["hall", EAST, 8.2], ["kitchen", SOUTH, -1.6], ["kitchen", SOUTH, 1.4], ["utility", SOUTH, -7.0],
		["study", EAST, -0.5], ["music", NORTH, 0.8], ["music", NORTH, 8.2], ["music", EAST, -5.4], ["pc", NORTH, -6.0], ["storage", NORTH, -2.0]
	]:
		_pane(str(spec[0]), int(spec[1]), float(spec[2]), 1.2, 0.95, 2.15, "window")
	_dress_house()
	_house_roof()
	_shared_dice()
	_end_zone()

## (v0.96) The east gable of 13a as in Henry's photos: three of its murals (cut from the
## photos), the golden frieze under the rakes and the eaves, the front door under its blue
## canopy with the sun, the blue tiles beside it, the house's name on its banner with the
## saint's tile, a painted plate; downpipes at the corners.
func _dress_gable() -> void:
	var wall := HOUSE.end.x + FACE + 0.012
	var east := Vector3(1, 0, 0)
	var slope := tan(deg_to_rad(HOUSE_PITCH))
	var half := HOUSE.size.y * 0.5 + FACE
	_picture("wandbild_mitte.png", Vector3(wall, 3.98, 4.2), Vector2(4.4, 2.07), east)
	_picture("wandbild_ziegen.png", Vector3(wall, 3.3, 8.4), Vector2(4.0, 1.54), east)
	_picture("wandbild_rechts.png", Vector3(wall, 3.6, -6.6), Vector2(2.2, 2.5), east)
	# The round window high in the gable, with its painted ring.
	var oculus := Vector3(wall, EAVES + half * slope * 0.72, 0.0)
	batch.cylinder(mats["plaster"], oculus, 0.42, 0.42, 0.03, Color(0.78, 0.64, 0.42), 20, Basis(Vector3(0, 0, 1), -PI / 2))
	batch.cylinder(mats["plain"], oculus + Vector3(0.01, 0, 0), 0.3, 0.3, 0.03, Color(0.1, 0.11, 0.13), 20, Basis(Vector3(0, 0, 1), -PI / 2))
	_picture("schild_13a.png", Vector3(wall, 1.75, 9.72), Vector2(0.95, 0.9), east)
	# The frieze along both rakes (left of the ridge as seen from the yard is south) and
	# under the eaves of the south wall.
	var low := EAVES - 0.32
	_strip("fries.png", Vector3(wall + 0.005, low, half - 0.25), Vector3(wall + 0.005, low + (half - 0.6) * slope, 0.35), 0.34, east, 4.0)
	_strip("fries.png", Vector3(wall + 0.005, low + (half - 0.6) * slope, -0.35), Vector3(wall + 0.005, low, -half + 0.25), 0.34, east, 4.0)
	_strip("fries.png", Vector3(HOUSE.position.x + 0.4, EAVES - 0.3, HOUSE.end.y + FACE + 0.012), Vector3(HOUSE.end.x + 0.2, EAVES - 0.3, HOUSE.end.y + FACE + 0.012), 0.3, Vector3(0, 0, 1), 4.0)
	# The front door: a blue-grey frame, the canopy of blue panels in a flat arch, the sun.
	var door := 4.3
	for z in [door - 0.7, door + 0.7]:
		_part("metal", Vector3(wall + 0.04, 1.12, z), Vector3(0.08, 2.24, 0.1), Color(0.35, 0.42, 0.52))
	_part("metal", Vector3(wall + 0.04, 2.28, door), Vector3(0.08, 0.1, 1.5), Color(0.35, 0.42, 0.52))
	var base := 2.42
	var panels := 10
	for k in range(panels):
		var a0 := PI * k / panels
		var a1 := PI * (k + 1) / panels
		var p0 := Vector3(wall + 0.5, base + sin(a0) * 0.55, door + cos(a0) * 1.1)
		var p1 := Vector3(wall + 0.5, base + sin(a1) * 0.55, door + cos(a1) * 1.1)
		_rod(p0, p1, Vector2(1.0, 0.035), Color(0.14, 0.26, 0.58), "plate")
		_rod(p0 + Vector3(0.5, 0, 0), p1 + Vector3(0.5, 0, 0), Vector2(0.05, 0.07), Color(0.82, 0.84, 0.86), "metal")
	_rod(Vector3(wall + 1.0, base, door - 1.1), Vector3(wall + 1.0, base, door + 1.1), Vector2(0.05, 0.05), Color(0.82, 0.84, 0.86), "metal")
	for k in range(9):
		var turn := PI * (k + 0.5) / 9.0
		_rod(Vector3(wall + 0.98, base + 0.05, door), Vector3(wall + 0.98, base + 0.05 + sin(turn) * 0.42, door + cos(turn) * 0.7), Vector2(0.02, 0.05), Color(0.85, 0.66, 0.2), "plate")
	_glow_ball(Vector3(wall + 0.99, base + 0.06, door), 0.16, Color("ffcf5a"), 2.5)
	_light(Vector3(wall + 1.3, 2.25, door), Color("ffd29a"), 1.6, 9.0, false, 0.03, 0.8, 90.0)
	# The globe lamp and the blue tile panels either side of the door.
	_glow_ball(Vector3(wall + 0.16, 1.85, door - 1.05), 0.13, Color("fff0d0"), 3.0)
	for z in [door - 1.45, door + 1.1]:
		_part("plain", Vector3(wall + 0.015, 1.25, z), Vector3(0.02, 1.2, 0.4), Color(0.93, 0.93, 0.95))
		for k in range(4):
			_part("plain", Vector3(wall + 0.03, 0.8 + k * 0.3, z), Vector3(0.01, 0.16, 0.26), Color(0.2, 0.33, 0.66))
	# Roses below the right-hand window, a ladder at the wall.
	_bush(Vector3(wall + 0.5, 0, 6.3), 0.9, Color(0.3, 0.38, 0.22), 1.0, false)
	for k in range(5):
		_glow_ball(Vector3(wall + 0.5 + random.randf_range(-0.3, 0.3), 0.7 + random.randf_range(0.0, 0.35), 6.3 + random.randf_range(-0.35, 0.35)), 0.06, Color(0.85, 0.15, 0.12), 0.3)
	_part("metal", Vector3(wall + 0.35, 0.55, 8.8), Vector3(0.45, 0.06, 1.9), Color(0.72, 0.72, 0.72), Vector3(0, 0, 62))
	# A painted plate high on the right.
	batch.cylinder(mats["plain"], Vector3(wall, 4.85, -7.6), 0.45, 0.45, 0.05, Color(0.55, 0.7, 0.85), 18, Basis(Vector3(0, 0, 1), -PI / 2))
	batch.cylinder(mats["plain"], Vector3(wall + 0.01, 4.85, -7.6), 0.33, 0.33, 0.05, Color(0.92, 0.92, 0.9), 18, Basis(Vector3(0, 0, 1), -PI / 2))
	# Downpipes at the corners.
	for z in [half + 0.08, -half - 0.08]:
		batch.cylinder(mats["metal"], Vector3(wall + 0.1, 0.0, z), 0.05, 0.05, EAVES - 0.1, Color(0.78, 0.79, 0.8), 8)
	batch.cylinder(mats["metal"], Vector3(-2.0, 0.0, half + 0.1), 0.05, 0.05, EAVES - 0.1, Color(0.78, 0.79, 0.8), 8)
	# The painted surrounds of the windows (a salmon-brown band, as in the photos) and the
	# shutter boxes over them, on the gable and the south wall.
	var south := HOUSE.end.y + FACE + 0.012
	for z in [8.2, -0.5, -5.4]:
		_window_surround(Vector3(wall, 0, z), east)
	# (The long south wall has plain white frames: only the shutter boxes.)
	for x in [4.6, 7.6, -1.6, 1.4, -7.0]:
		_part("shutter", Vector3(x, 2.05, south + 0.035), Vector3(1.18, 0.2, 0.05), Color(0.75, 0.72, 0.66))
		_part("plain", Vector3(x, 0.84, south + 0.04), Vector3(1.4, 0.06, 0.12), Color(0.9, 0.9, 0.88))

## A painted band round a window of 13a (1.2 m wide, from 0.95 to 2.15 m) and its shutter box.
func _window_surround(at: Vector3, out: Vector3) -> void:
	var turn := Basis(Vector3.UP, atan2(out.x, out.z))
	var band := Color(0.74, 0.5, 0.42)
	var side := Vector3.UP.cross(out).normalized()
	for s in [-1.0, 1.0]:
		batch.box(mats["plaster"], at + side * s * 0.68 + Vector3(0, 1.55, 0) + out * 0.015, Vector3(0.14, 1.5, 0.03), band, turn)
	batch.box(mats["plaster"], at + Vector3(0, 2.29, 0) + out * 0.015, Vector3(1.5, 0.14, 0.03), band, turn)
	batch.box(mats["plaster"], at + Vector3(0, 0.84, 0) + out * 0.04, Vector3(1.5, 0.08, 0.12), Color(0.82, 0.8, 0.76), turn)
	batch.box(mats["shutter"], at + Vector3(0, 2.05, 0) + out * 0.035, Vector3(1.18, 0.2, 0.05), Color(0.75, 0.72, 0.66), turn)

func _with(base: Dictionary, extra: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	out.merge(extra, true)
	return out

## The roof of 13a: a saddle with the gables to the street and to the garden, the
## murals' frieze under the eaves.
func _house_roof() -> void:
	_chunk("Roof")
	# (v0.96, after Henry's photos) The ridge runs east-west: the broad gable with the murals
	# and the front door looks east onto the yard and the garage, the other one leans on the
	# works. A low roof of dark tiles, red boards along every edge, white tin on the rakes.
	var slope := tan(deg_to_rad(HOUSE_PITCH))
	# (The outside walls stand FACE beyond the rooms' edges: see HiveCore, the skin.)
	var half := HOUSE.size.y * 0.5 + FACE
	var rise := half * slope
	var color := Color(0.27, 0.25, 0.24)
	var cream := Color(0.95, 0.9, 0.74)
	var x0 := HOUSE.position.x
	var x1 := HOUSE.end.x + FACE + 0.35
	_roof(Vector2(x1, half), Vector2(x0, half), Vector2(x0, 0), Vector2(x1, 0), EAVES, rise, color)
	_roof(Vector2(x0, -half), Vector2(x1, -half), Vector2(x1, 0), Vector2(x0, 0), EAVES, rise, color)
	for x in [HOUSE.end.x + FACE, HOUSE.position.x]:
		var out := 1.0 if x > 0.0 else -1.0
		var a := Vector3(x, EAVES, -half)
		var b := Vector3(x, EAVES, half)
		var top := Vector3(x, EAVES + rise, 0)
		if (b - a).cross(top - a).x * out < 0.0:
			batch.triangle(mats["plaster"], a, top, b, cream)
		else:
			batch.triangle(mats["plaster"], a, b, top, cream)
	# The rakes of the east gable: a red board, white tin over it.
	for side in [-1.0, 1.0]:
		var low := Vector3(x1 + 0.02, EAVES - 0.45 * slope - 0.05, side * (half + 0.5))
		var high := Vector3(x1 + 0.02, EAVES + rise + 0.05, 0)
		_rod(low, high, Vector2(0.06, 0.3), Color(0.55, 0.14, 0.12), "panelwood")
		_rod(low + Vector3(0, 0.17, 0), high + Vector3(0, 0.17, 0), Vector2(0.08, 0.06), Color(0.86, 0.87, 0.86), "metal")
	_dress_gable()
	# The attic floor seen from nowhere, and a body for the roof.
	_part_shape(Vector3(0, EAVES + 0.1, 0), Vector3(HOUSE.size.x, 0.2, HOUSE.size.y))

func _dress_house() -> void:
	_chunk("Rooms")
	# --- the hall: the spiral stair by the front door, the sofas, the cabinet between the
	# green columns, the weapon locker, ammunition and first aid.
	var stair := Vector3(4.2, 0, 9.6)
	batch.cylinder(mats["chrome"], stair, 0.06, 0.06, ROOM_TALL, Color(0.92, 0.92, 0.92), 10)
	for k in range(14):
		var turn := k * 0.42
		var step := stair + Vector3(cos(turn) * 0.42, 0.18 * (k + 1), sin(turn) * 0.42)
		batch.box(mats["parquet"], step, Vector3(0.8, 0.04, 0.32), Color(0.85, 0.72, 0.52), Basis(Vector3.UP, -turn))
	_round_solid(stair, 0.85, ROOM_TALL)
	_sofa(Vector3(6.5, 0, 8.2), PI, Color(0.42, 0.48, 0.58), 1.8)
	_rug(Vector3(6.5, 0.012, 6.8), Vector2(2.6, 1.8), Color(0.72, 0.2, 0.18))
	for z in [6.0, 8.2]:
		batch.cylinder(mats["marble"], Vector3(3.35, 0, z), 0.16, 0.14, ROOM_TALL, Color(0.16, 0.36, 0.26), 12)
		_part("plaster", Vector3(3.35, ROOM_TALL - 0.12, z), Vector3(0.42, 0.18, 0.42), Color(0.8, 0.66, 0.3))
	_model("GothicCabinet_01", Vector3(3.5, 0, 7.1), PI / 2, {"height": 2.0})
	_part("plaster", Vector3(6.5, ROOM_TALL - 0.02, 6.75), Vector3(1.2, 0.02, 1.2), Color(0.9, 0.75, 0.3))
	_glow_ball(Vector3(6.5, ROOM_TALL - 0.08, 6.75), 0.18, Color("ffd060"), 4.0)
	_locker(Vector3(8.4, 0, 3.55), Vector3(0, 0, 1))
	_station("ammo", "MUNITION", "60", Vector3(9.42, 0, 6.4), PI, Color("84d4c2"))
	_station("health", "ERSTE HILFE", "100", Vector3(9.42, 0, 9.6), PI, Color("f5b68e"))
	# --- the kitchen: white units along the window wall, the fridge, table and chairs.
	for x in [-2.6, -1.0, 0.6, 2.2]:
		_prop("plain", Vector3(x, 0.45, 9.8), Vector3(1.55, 0.9, 0.62), Color(0.94, 0.94, 0.93))
	_part("granite", Vector3(-0.2, 0.93, 9.8), Vector3(6.3, 0.05, 0.66), Color(0.3, 0.3, 0.31))
	_prop("steel", Vector3(-2.85, 0.95, 5.45), Vector3(0.75, 1.9, 0.75), Color(0.7, 0.72, 0.74))
	_prop("plain", Vector3(2.45, 1.1, 5.5), Vector3(0.6, 2.2, 0.62), Color(0.94, 0.94, 0.93))
	_table(Vector3(0.0, 0, 7.2), Vector3(1.6, 0.76, 0.9), Color(0.55, 0.4, 0.28))
	for x in [-0.45, 0.45]:
		_chair(Vector3(x, 0, 6.4), 0.0, Color(0.5, 0.5, 0.52))
		_chair(Vector3(x, 0, 8.0), PI, Color(0.5, 0.5, 0.52))
	# --- the utility room: washing machine, shelves, boots.
	_prop("plain", Vector3(-9.3, 0.45, 9.8), Vector3(0.6, 0.9, 0.6), Color(0.92, 0.92, 0.92))
	_model("steel_frame_shelves_01", Vector3(-5.0, 0, 9.9), PI, {"height": 2.0})
	# --- the bath: the tub in the corner, the shower, the basin, the WC.
	batch.ellipsoid(mats["plain"], Vector3(3.8, 0.35, 0.0), Vector3(0.85, 0.35, 0.45), Color(0.96, 0.96, 0.95), Basis.IDENTITY, 10, 5)
	_solid(Vector3(3.8, 0.3, 0.0), Vector3(1.7, 0.6, 0.9))
	_part("pane", Vector3(2.4, 1.1, -0.2), Vector3(0.02, 2.0, 1.2), Color.WHITE)
	_prop("panelwood", Vector3(-0.05, 0.42, 1.0), Vector3(0.5, 0.84, 1.2), Color(0.72, 0.58, 0.4))
	batch.cylinder(mats["plain"], Vector3(-0.05, 0.86, 1.0), 0.2, 0.17, 0.14, Color(0.97, 0.97, 0.97), 12)
	_model("ornate_mirror_01", Vector3(-0.27, 1.1, 1.0), PI / 2, {"height": 1.0, "solid": false})
	_part("plain", Vector3(-0.05, 0.22, -0.5), Vector3(0.5, 0.4, 0.38), Color(0.96, 0.96, 0.96))
	# --- the office: the long desk with printers, the globe, the red rug.
	_model("metal_office_desk", Vector3(-2.8, 0, -0.45), 0.0, {"width": 1.6})
	_model("modern_arm_chair_01", Vector3(-2.8, 0, 0.5), PI, {"height": 0.9})
	batch.ellipsoid(mats["plain"], Vector3(-4.4, 1.0, 2.4), Vector3.ONE * 0.28, Color(0.35, 0.5, 0.6), Basis.IDENTITY, 10, 6)
	_part("metal", Vector3(-4.4, 0.36, 2.4), Vector3(0.08, 0.72, 0.08), Color(0.3, 0.24, 0.16))
	_rug(Vector3(-2.8, 0.012, 1.4), Vector2(2.4, 1.6), Color(0.62, 0.14, 0.12))
	# --- the study: book wall, desk, the television, the treadmill.
	for z in [-3.3, -2.3]:
		_model("Shelf_01", Vector3(9.55, 0, z), -PI / 2, {"height": 2.2})
	_model("WoodenTable_02", Vector3(8.6, 0, 2.2), 0.0, {"width": 1.4})
	_model("Television_01", Vector3(7.25, 0.6, -2.4), PI / 2, {"width": 1.0, "solid": false})
	_prop("plain", Vector3(7.3, 0.3, -2.4), Vector3(0.45, 0.6, 1.4), Color(0.2, 0.17, 0.15))
	_prop("metal", Vector3(8.5, 0.2, 0.2), Vector3(0.8, 0.4, 1.7), Color(0.12, 0.12, 0.13))
	_part("metal", Vector3(8.5, 0.9, -0.55), Vector3(0.7, 1.0, 0.08), Color(0.18, 0.18, 0.2))
	# --- the pantry: shelves of jars.
	_model("steel_frame_shelves_01", Vector3(2.2, 0, -3.6), 0.0, {"height": 2.0})
	# --- the music room: the navy shelf wall, the piano, the red rug, the ladder up.
	_part("panelwood", Vector3(-0.09, 1.25, -7.6), Vector3(0.42, 2.5, 5.0), Color(0.12, 0.16, 0.3))
	_solid(Vector3(-0.09, 1.25, -7.6), Vector3(0.42, 2.5, 5.0))
	for k in range(4):
		_part("plain", Vector3(0.13, 0.5 + k * 0.55, -7.6), Vector3(0.02, 0.04, 4.8), Color(0.7, 0.6, 0.4))
	_prop("plain", Vector3(0.75, 0.65, -7.6), Vector3(0.6, 1.3, 1.5), Color(0.04, 0.04, 0.05))
	_part("plain", Vector3(1.1, 0.75, -7.6), Vector3(0.25, 0.06, 1.4), Color(0.92, 0.92, 0.9))
	_rug(Vector3(4.5, 0.012, -7.0), Vector2(3.4, 2.4), Color(0.68, 0.12, 0.12))
	_model("modern_arm_chair_01", Vector3(2.2, 0, -7.2), PI / 2, {"height": 0.85})
	for k in range(8):
		_part("panelwood", Vector3(9.4, 0.3 + k * 0.3, -9.0 + k * 0.18), Vector3(0.7, 0.04, 0.2), Color(0.55, 0.4, 0.26))
	for z in [-9.0, -7.6]:
		_part("panelwood", Vector3(9.4, 1.25, z), Vector3(0.06, 2.5, 0.06), Color(0.5, 0.36, 0.24))
	_solid(Vector3(9.4, 1.25, -8.3), Vector3(0.8, 2.5, 1.6))
	# --- the green room: the dog's pen, desks with a computer.
	for k in range(6):
		_part("metal", Vector3(-7.9 + k * 0.28, 0.45, 1.8), Vector3(0.02, 0.9, 0.02), Color(0.3, 0.3, 0.32))
	_part("metal", Vector3(-7.2, 0.9, 1.8), Vector3(1.5, 0.03, 0.03), Color(0.3, 0.3, 0.32))
	_part("cloth", Vector3(-7.2, 0.03, 2.4), Vector3(1.4, 0.06, 1.0), Color(0.2, 0.3, 0.6))
	_prop("plain", Vector3(-5.55, 0.37, 1.2), Vector3(0.7, 0.74, 1.6), Color(0.9, 0.9, 0.88))
	_part("plain", Vector3(-5.4, 0.95, 1.2), Vector3(0.05, 0.4, 0.6), Color(0.05, 0.05, 0.06))
	# --- the bedroom: the bed, the mirrored wardrobe, the case of figures.
	_bed(Vector3(-4.0, 0, -3.3), PI / 2, Color(0.55, 0.56, 0.6), 1.6)
	_prop("plain", Vector3(-7.3, 1.05, -5.0), Vector3(1.6, 2.1, 0.6), Color(0.94, 0.94, 0.92))
	_part("pane", Vector3(-7.3, 1.1, -4.69), Vector3(0.6, 1.6, 0.02), Color.WHITE)
	_prop("plain", Vector3(-1.0, 0.9, -5.1), Vector3(0.8, 1.8, 0.4), Color(0.06, 0.06, 0.07))
	# --- the young man's room: shelves as walls, the desk with the computer, a bed.
	_model("Shelf_01", Vector3(-5.8, 0, -5.95), PI, {"height": 1.8})
	_prop("plain", Vector3(-4.3, 0.37, -9.9), Vector3(1.4, 0.74, 0.7), Color(0.3, 0.22, 0.16))
	_part("plain", Vector3(-4.3, 1.0, -10.05), Vector3(0.7, 0.42, 0.05), Color(0.05, 0.06, 0.08))
	_glow_box(Vector3(-4.3, 1.0, -10.02), Vector3(0.64, 0.36, 0.01), Color("7fb0ff"), 1.2)
	_bed(Vector3(-7.2, 0, -9.3), 0.0, Color(0.28, 0.3, 0.36), 1.0)
	# --- the store room: ladder and shelves.
	_model("steel_frame_shelves_01", Vector3(-2.0, 0, -10.0), 0.0, {"height": 2.0})
	_part("metal", Vector3(-1.0, 1.0, -6.3), Vector3(0.45, 2.0, 0.06), Color(0.7, 0.72, 0.72), Vector3(-12, 0, 0))
	# --- the side corridor: the dresser, the soldier beside the annex door.
	_prop("plain", Vector3(-6.5, 0.45, 3.42), Vector3(1.2, 0.9, 0.42), Color(0.9, 0.86, 0.74))
	_part("plain", Vector3(-8.0, 0.9, 3.4), Vector3(0.4, 1.8, 0.3), Color(0.28, 0.32, 0.22))
	batch.ellipsoid(mats["plain"], Vector3(-8.0, 1.92, 3.4), Vector3(0.12, 0.14, 0.12), Color(0.8, 0.66, 0.54), Basis.IDENTITY, 8, 5)
	# --- the annex: cork board, pictures.
	_part("panelwood", Vector3(-9.78, 1.5, -6.5), Vector3(0.04, 0.9, 1.4), Color(0.62, 0.46, 0.3))
	# The painted door into the works: a red curtain, and its words.
	for z in [-4.0, -2.0]:
		_part("velvet", Vector3(-9.78, 1.25, z), Vector3(0.03, 2.3, 0.4), Color(0.6, 0.06, 0.06))
	var words := lettering("Der Vorhang\nhat sich geöffnet!", Vector3(-9.76, 1.6, -5.0), 22, Color("f0d890"))
	words.rotation.y = PI / 2

## The weapon locker of the map, looking the way `facing` points (see HiveMap._supply).
func _locker(at: Vector3, facing: Vector3) -> void:
	var yaw := atan2(-facing.z, facing.x)
	var frame := Transform3D(Basis(Vector3.UP, yaw), at)
	_placed(frame, "steel", Vector3(-0.1, 1.05, 0), Vector3(0.6, 2.1, 1.7), Color("2c3236"))
	_placed(frame, "plain", Vector3(0.21, 1.1, 0), Vector3(0.02, 1.8, 0.02), Color("0d0f10"))
	for row in range(3):
		_placed(frame, "plain", Vector3(0.21, 0.5 + row * 0.6, 0), Vector3(0.02, 0.04, 1.5), Color("0d0f10"))
	_glow_box(frame * Vector3(0.22, 2.0, 0), Vector3(0.02, 0.05, 1.5), Color("e8bd79"), 2.2, frame.basis)
	var label := lettering("WAFFENSCHRANK", frame * Vector3(0.25, 2.3, 0), 30, Color("e8bd79"))
	label.rotation.y = yaw + PI / 2
	_solid(at + Vector3(0, 1.05, 0) + frame.basis * Vector3(-0.1, 0, 0), Vector3(0.6, 2.1, 1.7), true, yaw)
	stations.append({"kind": "shop", "title": "WAFFENSCHRANK", "pos": at, "view": {"position": at + facing * 2.3 + Vector3(0, 1.55, 0), "target": at + Vector3(0, 1.2, 0)}})
	shop_view = {"position": at + facing * 2.3 + Vector3(0, 1.55, 0), "target": at + Vector3(0, 1.2, 0)}
	points["shop"] = at + facing * 0.9

# ---------------------------------------------------------------- the gate works

## The works beside the house (a gate maker, made-up): the rustic room behind the
## painted door, the store, the office with the way in from the yard, and the hall.
func _lay_works() -> void:
	_begin_zone("works", "plant", ["town", "house"])
	area = ""
	_own_dice(41314)
	# (v0.96) Clad in grey ribbed metal, as the Bergheimers' halls are.
	var skin := {"skin_top": WORKS_TOP, "skin_mat": "cladding", "skin_tint": Color(0.8, 0.82, 0.84)}
	_room("stube", ground, Rect2(-17, -6.5, 7, 7), 2.8, "stube")
	_room("lager", ground, Rect2(-17, -12.6, 7, 6.1), 3.0, "store", _with(skin, {"skin": [NORTH]}))
	_room("torbuero", ground, Rect2(-17, 0.5, 7, 10.1), 2.8, "annex", _with(skin, {"skin": [SOUTH]}))
	_room("werkhalle", ground, Rect2(-30, -12.6, 13, 23.2), 6.5, "works", _with(skin, {"skin": [NORTH, WEST, SOUTH]}))
	_door("stube", "annex", -3.0, 1.1)
	_door("werkhalle", "stube", -3.0, 1.3)
	_door("lager", "stube", -13.5, 1.0)
	_door("werkhalle", "lager", -9.5, 1.3)
	_door("stube", "torbuero", -13.5, 1.0)
	_door("werkhalle", "torbuero", 5.0, 1.3)
	_opening("torbuero", SOUTH, -12.5, 1.2)
	_opening("werkhalle", SOUTH, -23.5, 4.4, {"height": 4.2})
	_opening("werkhalle", WEST, 0.0, 1.2)
	_opening("werkhalle", NORTH, -25.5, 1.2)
	for x in [-28.0, -21.5, -19.0]:
		_pane("werkhalle", NORTH, x, 2.2, 4.3, 5.6, "glass")
	for z in [-8.0, -3.0, 5.0]:
		_pane("werkhalle", WEST, z, 2.2, 4.3, 5.6, "glass")
	_pane("torbuero", SOUTH, -15.3, 1.4, 0.95, 2.15, "window")
	_dress_works()
	_works_roof()
	_shared_dice()
	_end_zone()

func _works_roof() -> void:
	_chunk("Roof")
	_part("beton", Vector3(WORKS.get_center().x, WORKS_TOP + 0.15, WORKS.get_center().y), Vector3(WORKS.size.x + 0.5, 0.3, WORKS.size.y + 0.5), Color(0.35, 0.35, 0.36))
	_part_shape(Vector3(WORKS.get_center().x, WORKS_TOP + 0.15, WORKS.get_center().y), Vector3(WORKS.size.x + 0.5, 0.3, WORKS.size.y + 0.5))
	# The wall of the works above the roof of the house.
	_part("plaster", Vector3(WORKS.end.x + 0.12, (ROOM_TALL + WORKS_TOP) * 0.5, WORKS.get_center().y), Vector3(0.24, WORKS_TOP - ROOM_TALL, WORKS.size.y + 0.4), Color(0.88, 0.88, 0.86))
	# Above the low rooms the works' walls go on up to the roof (inside nobody sees it).
	_part("plaster", Vector3(-13.5, 4.8, WORKS.position.y - 0.12), Vector3(7.4, 4.0, 0.24), Color(0.88, 0.88, 0.86))
	_part("plaster", Vector3(-13.5, 4.8, WORKS.end.y + 0.12), Vector3(7.4, 4.0, 0.24), Color(0.88, 0.88, 0.86))
	var plate := lettering("BRETTNER TORBAU", Vector3(-20.0, 5.6, WORKS.end.y + 0.3), 150, Color("e7eef3"))
	plate.rotation.y = 0.0
	_part("plain", Vector3(-20.0, 5.6, WORKS.end.y + 0.27), Vector3(9.5, 1.1, 0.05), Color(0.12, 0.24, 0.42))
	_light(Vector3(-23.5, 4.8, WORKS.end.y + 1.2), Color("fff0d0"), 1.4, 10.0, false, 0.0, 0.5, 90.0)

func _dress_works() -> void:
	_chunk("Rooms")
	# --- the rustic room: the stone wall, the round table, the counter, the lantern.
	for z in [-5.0, -1.0]:
		_part("stonewall", Vector3(-16.75, 1.4, z), Vector3(0.12, 2.8, 2.6), Color(0.7, 0.66, 0.6))
	batch.cylinder(mats["furniture_wood"], Vector3(-13.5, 0, -3.2), 0.08, 0.08, 0.72, Color(0.4, 0.28, 0.18), 8)
	batch.cylinder(mats["furniture_wood"], Vector3(-13.5, 0.72, -3.2), 0.65, 0.65, 0.05, Color(0.5, 0.34, 0.2), 18)
	_round_solid(Vector3(-13.5, 0, -3.2), 0.65, 0.78)
	for k in range(4):
		var turn := TAU * k / 4.0
		_chair(Vector3(-13.5 + cos(turn) * 1.0, 0, -3.2 + sin(turn) * 1.0), -turn + PI / 2, Color(0.45, 0.32, 0.2))
	_prop("panelwood", Vector3(-10.9, 0.55, -5.4), Vector3(1.2, 1.1, 1.6), Color(0.4, 0.28, 0.18))
	for x in [-15.5, -12.5]:
		_part("panelwood", Vector3(x, 2.7, -3.0), Vector3(0.2, 0.18, 7.0), Color(0.3, 0.2, 0.13))
	# --- the store: shelves and boxes.
	for x in [-15.8, -13.4]:
		_model("steel_frame_shelves_01", Vector3(x, 0, -12.1), 0.0, {"height": 2.2})
	_model("cardboard_box_01", Vector3(-11.2, 0, -8.0), 0.3, {"width": 0.6})
	# --- the office of the works: the counter, a desk, the samples.
	_prop("panelwood", Vector3(-13.5, 0.55, 4.8), Vector3(3.2, 1.1, 0.6), Color(0.3, 0.32, 0.36))
	_model("metal_office_desk", Vector3(-15.0, 0, 2.0), PI / 2, {"width": 1.5})
	_model("modern_arm_chair_01", Vector3(-14.0, 0, 2.0), -PI / 2, {"height": 0.9})
	for k in range(3):
		_part("shutter", Vector3(-10.35, 1.2, 6.0 + k * 1.3), Vector3(0.05, 2.0, 1.1), [Color(0.85, 0.85, 0.83), Color(0.32, 0.34, 0.36), Color(0.55, 0.36, 0.22)][k])
	var title := lettering("BRETTNER TORBAU\nTore · Antriebe · Service", Vector3(-13.5, 1.95, 0.75), 34, Color("cfe0f0"))
	title.rotation.y = 0.0
	# --- the hall: shelves along the walls, the scaffold, gate panels, the gallery shelf.
	for z in [-11.0, -7.5, -4.0]:
		_model("steel_frame_shelves_01", Vector3(-29.3, 0, z), PI / 2, {"height": 2.4})
	for x in [-27.5, -24.0]:
		_model("steel_frame_shelves_01", Vector3(x, 0, -12.0), 0.0, {"height": 2.4})
	for k in range(6):
		_part("shutter", Vector3(-19.0, 1.4, 2.0 + k * 0.18), Vector3(3.2, 2.6, 0.05), [Color(0.85, 0.85, 0.83), Color(0.32, 0.34, 0.36)][k % 2], Vector3(0, 0, 4))
	_solid(Vector3(-19.0, 1.4, 2.45), Vector3(3.3, 2.8, 1.2))
	# The scaffold tower.
	var foot := Vector3(-24.5, 0, -4.5)
	for x in [-0.7, 0.7]:
		for z in [-0.7, 0.7]:
			_part("metal", foot + Vector3(x, 1.9, z), Vector3(0.05, 3.8, 0.05), Color(0.6, 0.62, 0.64))
	for y in [1.2, 2.4, 3.6]:
		_part("panelwood", foot + Vector3(0, y, 0), Vector3(1.5, 0.05, 1.5), Color(0.55, 0.42, 0.28))
	_solid(foot + Vector3(0, 1.9, 0), Vector3(1.5, 3.8, 1.5))
	# The gallery shelf along the north wall, on posts, with paintings and boxes on it.
	_part("panelwood", Vector3(-23.5, 3.0, -11.6), Vector3(12.6, 0.12, 1.6), Color(0.5, 0.38, 0.26))
	for x in [-29.4, -23.5, -20.5, -17.6]:
		_part("metal", Vector3(x, 1.5, -10.9), Vector3(0.1, 3.0, 0.1), Color(0.3, 0.3, 0.32))
		_solid(Vector3(x, 1.5, -10.9), Vector3(0.14, 3.0, 0.14))
	for x in [-28.0, -23.0, -19.5]:
		_model("cardboard_box_01", Vector3(x, 3.06, -11.7), 0.2, {"width": 0.7, "solid": false})
	_model("hand_truck", Vector3(-21.0, 0, -2.0), 0.6, {"height": 1.2})
	_model("barrel_03", Vector3(-28.6, 0, 8.6), 0.0, {"height": 0.95})
	# Ammunition and first aid for whoever holds the hall.
	_station("ammo", "MUNITION", "60", Vector3(-29.4, 0, 2.4), 0.0, Color("84d4c2"))
	_station("health", "ERSTE HILFE", "100", Vector3(-29.4, 0, 5.4), 0.0, Color("f5b68e"))
	# (v0.96, Street View) The hall's gate: a blue-violet sectional door, half up, in a frame.
	var face := WORKS.end.y + 0.27
	_part("shutter", Vector3(-23.5, 3.75, face), Vector3(4.4, 0.9, 0.06), Color(0.4, 0.42, 0.68))
	for x in [-25.75, -21.25]:
		_part("metal", Vector3(x, 2.1, face), Vector3(0.12, 4.3, 0.08), Color(0.36, 0.38, 0.4))
	_part("metal", Vector3(-23.5, 4.28, face), Vector3(4.6, 0.12, 0.08), Color(0.36, 0.38, 0.4))
	# And the blue side door of 13a by the works, with its little roof and step.
	var wall := HOUSE.end.y + FACE + 0.012
	_part("plate", Vector3(-9.2, 1.05, wall), Vector3(0.95, 2.1, 0.03), Color(0.16, 0.3, 0.62))
	_part("metal", Vector3(-8.9, 1.0, wall + 0.03), Vector3(0.05, 0.12, 0.04), Color(0.75, 0.75, 0.72))
	_part("plate", Vector3(-9.2, 2.35, wall + 0.4), Vector3(1.4, 0.06, 0.8), Color(0.8, 0.8, 0.8), Vector3(8, 0, 0))
	_part("granite", Vector3(-9.2, 0.08, wall + 0.4), Vector3(1.3, 0.16, 0.7), Color(0.6, 0.58, 0.56))

# ---------------------------------------------------------------- after the build

func _after_build() -> void:
	points.merge({
		"menu_camera": Vector3(16.0, 2.2, 30.0), "menu_target": Vector3(0.0, 3.0, 6.0),
		"yard_south": Vector3(-5.3, 0, 18.0), "hall": Vector3(6.5, 0, 7.0), "street": Vector3(0, 0, 43.0),
		"fire_station": Vector3(-28.0, 0, 56.0), "works": Vector3(-23.5, 0, 0.0), "garden": Vector3(4.0, 0, -17.0),
		"roundabout": Vector3(272.0, 0, 50.0), "market": Vector3(150.0, 0, 25.0)
	}, false)
	player_start = Vector3(6.5, 0.05, 7.0)
	# Where the infected come from: the fields north and south, the ends of the street (in the
	# west from under the railway bridge),
	# the roundabout, and nearer, the yards around the house.
	var wanted := [
		Vector2(-135, 46), Vector2(-80, -40), Vector2(-40, -50), Vector2(30, -50), Vector2(100, -45), Vector2(170, -50),
		Vector2(295, -30), Vector2(295, 50), Vector2(290, 115), Vector2(200, 118), Vector2(110, 118), Vector2(40, 118),
		Vector2(-60, 115), Vector2(-70, 92), Vector2(-60, -25), Vector2(40, 25), Vector2(-55, 40), Vector2(25, -30)
	]
	spawn_points.clear()
	for spot: Vector2 in wanted:
		var cell := _free_near(ground, spot, 12)
		if cell.x < 999999:
			spawn_points.append(Vector3(cell.x * CELL, 0, cell.y * CELL))
	if spawn_points.is_empty():
		push_error("AppenweierMap: no free spawn point")
		spawn_points.append(Vector3(0, 0, 30))
