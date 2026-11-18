class_name HiveStationWerk
extends RefCounted
## (v0.95, Henry: "build a third station, with its own voice lines, quick as well") The works
## station: on the nights whose old route has "bahnhof" = "werk" (HiveLayout.OLD_STATIONS) the
## stairs from the villa come down to it (HiveMap._lay_station, see HiveStationNord for the
## freight station). The story is the quick one of the other stations (HiveDirector._deal_fast)
## with words of its own (cues ending "_werk").
##
##   A short passage from the stairs opens into a maintenance hall: one long, high hall along
##   the line, warm work lamps, two goods wagons parked on a siding down its middle (cover for
##   both sides), pillars by the edge. The signal box and Nadja's lock lie in the hall's south
##   wall either side of the passage (the box east, behind a long window; the lock west), the
##   depot at the west end - the operators come out of it - and the workshop at the east end.
##
## The car of the train and the foot of the stairs stand where they always stand.

const UNDER := -9.6
const PLATFORM := Rect2(-36, -55, 72, 14)
const TRACK := Rect2(-36, -62, 72, 7)
const GANG := Rect2(-3, -41, 6, 6)
const BOOTH := Rect2(8, -41, 12, 8)
const AIRLOCK := Rect2(-20, -41, 10, 6)
const DEPOT := Rect2(-50, -54, 14, 13)
const WORKSHOP := Rect2(36, -53, 12, 10)
const HALL_TALL := 8.0
## The pillars by the edge (x) on the line PILLAR_Z.
const PILLARS := [-30.0, -18.0, -8.0, 8.0, 18.0, 30.0]
const PILLAR_Z := -51.8
## The siding down the middle of the hall, and the two wagons parked on it (x of their middle).
const SIDING_Z := -47.5
const WAGONS := [-24.0, 24.0]
const WAGON_SIZE := Vector3(10.0, 3.0, 3.0)

## As HiveDirector.FUSES / FUEL / TANK (see HiveStationNord).
const FUSES := [[-18.0, -51.32, 1.0], [5.5, -41.3, -1.0], [30.0, -52.28, -1.0]]
const FUEL := [[-46.0, -44.5], [44.0, -50.0], [-34.0, -53.5], [34.0, -44.0]]
const TANK := [-5.0, -54.2]

static func points() -> Dictionary:
	return {
		"platform": Vector3(0, UNDER, -46.5), "supply_station": Vector3(28.0, UNDER, -44.0),
		"booth": Vector3(16.0, UNDER, -39.6), "radio": Vector3(-27.0, UNDER, -43.5), "depot": Vector3(-43.0, UNDER, -47.5),
		"ops_from": Vector3(-44.0, UNDER, -47.5), "ops_stand": Vector3(-33.0, UNDER, -52.0),
		"nadja_door": Vector3(-15.5, UNDER, -42.5), "nadja_inside": Vector3(-15.5, UNDER, -38.3), "nadja_far": Vector3(-15.5, UNDER, -36.2),
		"car_a": Vector3(0, UNDER, -57.0)
	}

## The station's three weapon caches (HiveCaches.SITES, the same names).
const SITES := {
	"depot": ["depot", "depot", HiveCore.WEST, -48.5, "kaefig", "DEPOT", 1, "station", "station"],
	"depot_kiste": ["depot_kiste", "depot", HiveCore.SOUTH, -45.5, "kiste", "DEPOT", 1, "station", "station"],
	"werkstatt": ["werkstatt", "workshop", HiveCore.EAST, -47.5, "spind", "WERKSTATT", 1, "station", "station"]
}

# ---------------------------------------------------------------- building

static func lay(map: HiveMap) -> void:
	var under := map.under
	map._own_dice(71024)
	map.styles["werk_hall"] = map._with(map.styles["tech"], {"lamp": "none", "core": ["beton", Color(0.46, 0.44, 0.42)]})
	map._begin_zone("train_a", "plant")
	map.area = "station"
	map._room("car_a", under, Rect2(-7, -59, 14, 4), 2.6, "car", {"walls": false, "floor": false, "ceiling": false, "lamps": "none"})
	map._train_car(Vector3(0, UNDER, -57), HiveCore.SOUTH)
	map._end_zone()
	map._begin_zone("station", "plant", ["descent", "train_a"])
	map._room("platform", under, PLATFORM, HALL_TALL, "werk_hall", {"bare": [HiveCore.NORTH], "lamps": "none"})
	map._room("gang_c", under, GANG, 3.4, "concrete")
	map._door("stair_lobby", "gang_c", 0.0, 2.2, {"kind": "gate", "area": "station", "name": "steel"})
	map._door("gang_c", "platform", 0.0, 5.0, {"kind": "join"})
	map._door("car_a", "platform", 0.0, 2.4, {"kind": "script", "name": "car_a", "height": 2.2})
	map._room("track_a", under, TRACK, HALL_TALL, "werk_hall", {"bare": [HiveCore.SOUTH], "nav": false, "floor": false, "lamps": "none"})
	for side in [HiveCore.WEST, HiveCore.EAST]:
		map._opening("track_a", side, -57.0, 5.4, {"kind": "join", "height": 4.6, "nav": false})
	map._room("booth", under, BOOTH, 3.2, "panel", {"lamps": "none"})
	map._door("platform", "booth", 10.0, 2.0, {"kind": "slide"})
	map._pane("platform", HiveCore.SOUTH, 16.0, 5.0, 1.0, 2.4, "glass", "booth")
	map._room("depot", under, DEPOT, 4.5, "concrete")
	map._door("platform", "depot", -47.5, 3.0)
	map._room("workshop", under, WORKSHOP, 4.0, "tech")
	map._door("platform", "workshop", -48.0, 2.4)
	map.area = "nadja"
	map._room("airlock", under, AIRLOCK, 3.0, "panel")
	map._door("platform", "airlock", -15.5, 1.8, {"kind": "script", "name": "nadja"})
	for at in [-18.6, -12.4]:
		map._pane("platform", HiveCore.SOUTH, at, 0.9, 0.9, 2.3, "glass", "airlock")
	map.area = "station"
	map._chunk("Kit", false)
	map._track("track_a", -55.0, 1.0)
	map._train_ends(Vector3(0, UNDER, -57))
	for piece in [[-36.0, -1.4], [1.4, 36.0]]:
		map._add_shape(map.rails, Vector3((float(piece[0]) + float(piece[1])) * 0.5, UNDER + 0.6, -54.9), Vector3(float(piece[1]) - float(piece[0]), 1.2, 0.1))
	_hall(map)
	_siding(map)
	_light(map)
	_signs(map)
	_south_wall(map)
	_booth(map)
	_side_rooms(map)
	map._shared_dice()
	map._end_zone()

## The bones: pillars by the edge, heavy beams over the hall and the line, ribs on the far
## wall, a gallery of pipes high on the south wall.
static func _hall(map: HiveMap) -> void:
	var grey := Color(0.6, 0.58, 0.55)
	for x: float in PILLARS:
		map._pillar(Vector3(x, UNDER, PILLAR_Z), 0.8, HALL_TALL)
		map._part("formwork", Vector3(x, UNDER + HALL_TALL - 0.82, PILLAR_Z), Vector3(1.2, 0.5, 1.2), grey)
		map._wall_sign("W%d" % (PILLARS.find(x) + 1), Vector3(x, UNDER + 2.9, PILLAR_Z + 0.408), 80, Color(0.3, 0.12, 0.08))
	map._hall_ceiling(UNDER, HALL_TALL, -35.8, 35.8, -41.2, -61.8, [PILLAR_Z, -44.0], [-30.0, -18.0, -8.0, 8.0, 18.0, 30.0], Color(0.5, 0.48, 0.46))
	for x in [-24.0, -12.0, 0.0, 12.0, 24.0]:
		map._part("formwork", Vector3(x, UNDER + 3.4, -61.67), Vector3(0.5, 9.0, 0.26), grey)
	# Pipes and a cable tray high on the south wall, over the doors.
	for k in range(3):
		map._pipe(Vector3(-35.8, UNDER + 5.6 + k * 0.32, -41.4), Vector3(35.8, UNDER + 5.6 + k * 0.32, -41.4), 0.09, [Color("5d2f22"), Color("2f4a3a"), Color("3d4347")][k], 8)
	map._part("plate", Vector3(0, UNDER + 6.7, -41.55), Vector3(71.6, 0.06, 0.5), Color("2b2f31"))
	# Chains hanging from the beams over the siding, hooks at their ends.
	for x in [-12.0, -2.0, 12.0]:
		map._pipe(Vector3(x, UNDER + 7.6, SIDING_Z), Vector3(x, UNDER + 4.6, SIDING_Z), 0.025, Color("3b3d3e"), 4)
		map._part("steel", Vector3(x, UNDER + 4.5, SIDING_Z), Vector3(0.18, 0.22, 0.08), Color("8a6a1c"))

## The siding down the middle of the hall: its rails set into the floor, the two goods
## wagons parked on it, buffers at its ends.
static func _siding(map: HiveMap) -> void:
	for rail in [-0.72, 0.72]:
		map._part("steel", Vector3(0, UNDER + 0.012, SIDING_Z + rail), Vector3(64.6, 0.024, 0.08), Color("4a4c4d"))
	for i in range(43):
		map._part("plain", Vector3(-31.5 + i * 1.5, UNDER + 0.006, SIDING_Z), Vector3(0.3, 0.012, 2.1), Color(0.24, 0.22, 0.2))
	for end in [-1.0, 1.0]:
		var at := Vector3(end * 32.0, UNDER, SIDING_Z)
		map._part("plate", at + Vector3(0, 0.5, 0), Vector3(0.5, 1.0, 2.0), Color(0.62, 0.16, 0.1))
		map._hazard(at + Vector3(-end * 0.26, 0.2, -0.9), at + Vector3(-end * 0.26, 0.2, 0.9), Vector3(0.01, 0.3, 0.45), 4)
		map._solid(at + Vector3(0, 0.5, 0), Vector3(0.5, 1.0, 2.0))
	var colours := [Color(0.22, 0.3, 0.36), Color(0.42, 0.2, 0.14)]
	for index in range(WAGONS.size()):
		_wagon(map, Vector3(float(WAGONS[index]), UNDER, SIDING_Z), colours[index], index)

## A goods wagon: a ribbed box on two bogies, a sliding door half open, its number.
static func _wagon(map: HiveMap, at: Vector3, colour: Color, index: int) -> void:
	var s := WAGON_SIZE
	var dark := Color("1b1d1e")
	for bogie in [-s.x * 0.32, s.x * 0.32]:
		map._part("steel", at + Vector3(bogie, 0.42, 0), Vector3(2.2, 0.5, s.z - 0.5), dark)
		for wheel in [-0.7, 0.7]:
			for side in [-1.0, 1.0]:
				map.batch.cylinder(map.mats["steel"], at + Vector3(bogie + wheel, 0.36, side * (s.z * 0.5 - 0.35)), 0.36, 0.36, 0.12, Color("2c2e2f"), 14, Basis(Vector3(1, 0, 0), PI / 2))
	map._part("steel", at + Vector3(0, 0.8, 0), Vector3(s.x, 0.25, s.z - 0.2), dark)
	map._part("plate", at + Vector3(0, 0.92 + s.y * 0.5, 0), Vector3(s.x, s.y, s.z), colour)
	map._part("plate", at + Vector3(0, 0.95 + s.y, 0), Vector3(s.x + 0.1, 0.1, s.z + 0.1), colour.darkened(0.35))
	for i in range(11):
		var x := -s.x * 0.5 + 0.4 + i * (s.x - 0.8) / 10.0
		for side in [-1.0, 1.0]:
			map._part("plate", at + Vector3(x, 0.92 + s.y * 0.5, side * (s.z * 0.5 + 0.03)), Vector3(0.12, s.y - 0.1, 0.06), colour.darkened(0.2))
	# The sliding door on the south side, a gap of dark behind it.
	map._part("plate", at + Vector3(1.4, 0.92 + s.y * 0.5, s.z * 0.5 + 0.09), Vector3(2.4, s.y - 0.2, 0.06), colour.lightened(0.08))
	map._part("plain", at + Vector3(-0.4, 0.92 + s.y * 0.5, s.z * 0.5 + 0.035), Vector3(1.2, s.y - 0.3, 0.02), Color("050505"))
	map._wall_sign("HLX  %d  ·  N" % (31740 + index * 57), at + Vector3(-3.2, 2.9, s.z * 0.5 + 0.08), 60, Color(0.86, 0.84, 0.76))
	map._wall_sign("HLX  %d  ·  N" % (31740 + index * 57), at + Vector3(3.2, 2.9, -s.z * 0.5 - 0.08), 60, Color(0.86, 0.84, 0.76), PI)
	map._solid(at + Vector3(0, 0.92 + s.y * 0.5, 0), Vector3(s.x, s.y + 1.8, s.z))
	# A red lamp at each end of the wagon, the siding is closed.
	for end in [-1.0, 1.0]:
		map._glow_box(at + Vector3(end * (s.x * 0.5 + 0.03), 1.3, 0), Vector3(0.04, 0.16, 0.16), Color("ff3a2a"), 4.0)

## Warm work lamps in two rows over the hall, the light they throw up, small lamps by the edge.
static func _light(map: HiveMap) -> void:
	var warm := Color("ffd2a0")
	for row in [-44.4, -52.6]:
		for i in range(7):
			var x := -30.0 + i * 10.0
			var how: String = (["lit", "lit", "dark", "lit", "lit", "fail", "lit"] if row > -48.0 else ["lit", "fail", "lit", "lit", "dark", "lit", "lit"])[i]
			map._pendant(Vector3(x, UNDER + HALL_TALL - 0.4, row), 1.6, warm, 7.0 if how == "dark" else 15.0, 12.0, 58.0, 0.8 if how == "fail" else 0.03, how != "dark")
	for x in [-24.0, 0.0, 24.0]:
		map._light(Vector3(x, UNDER + 6.0, -48.0), warm, 3.0, 18.0, false, 0.0, 0.25, HiveCore.LAMP_FADE + 12.0)
	for x: float in PILLARS:
		var face := PILLAR_Z - 0.44
		map._part("plate", Vector3(x, UNDER + 3.4, face), Vector3(0.3, 0.16, 0.08), Color("1b1c1b"))
		map._glow_box(Vector3(x, UNDER + 3.4, face - 0.05), Vector3(0.24, 0.1, 0.03), Color("ffc890"), 4.0)
	# An amber warning lamp over each door of the south wall, blinking.
	for x in [-15.5, 10.0]:
		map._part("plate", Vector3(x, UNDER + 2.86, -41.3), Vector3(0.3, 0.08, 0.2), Color("1b1c1b"))
		map._glow_box(Vector3(x, UNDER + 2.98, -41.3), Vector3(0.16, 0.16, 0.16), Color("ffaa30"), 5.0)
		map._light(Vector3(x, UNDER + 2.7, -42.0), Color("ffaa30"), 1.2, 6.0, false, 0.6, 0.4, HiveCore.LAMP_FADE)

static func _signs(map: HiveMap) -> void:
	map._hang_sign(Vector3(-12.0, UNDER + 5.2, -53.4), 0.0, 6.4, "GLEIS 3  ·  WERKBAHNHOF", 2.4, Color("ffcf8a"), 80, 1.0)
	map._hang_sign(Vector3(16.0, UNDER + 5.2, -53.4), 0.0, 6.0, "GLEIS 3  ·  SEKTOR B", 2.4, Color("ffcf8a"), 80, 1.0)
	map._station_clock(Vector3(0, UNDER + 5.0, -43.6), 0.0, 2.6, 2.0, 58.0)
	map._light_box("track_a", HiveCore.NORTH, -26.0, 2.5, 3.4, 1.7, [["HELIX", 170], ["WERK  ·  INSTANDHALTUNG", 34]], Color("ffe2b0"), 0.8)
	map._light_box("track_a", HiveCore.NORTH, -9.0, 2.5, 3.4, 1.7, [["UNFALLFREI", 90], ["SEIT  3  TAGEN", 52]], Color("ffe2b0"), 0.7)
	map._light_box("track_a", HiveCore.NORTH, 9.0, 2.5, 3.4, 1.7, [["LINIE  N-03", 96], ["WERK  –  SEKTOR B", 36]], Color("ffe2b0"), 0.7)
	map._light_box("track_a", HiveCore.NORTH, 26.0, 2.5, 3.4, 1.7, [["SCHUTZBRILLE", 74], ["IST PFLICHT.", 70], ["Helix Arbeitsschutz", 28]], Color("ffe2b0"), 0.8)
	map._stencil("platform", HiveCore.WEST, -51.5, 5.2, "W3", 300, Color(0.62, 0.3, 0.12))
	map._stencil("platform", HiveCore.EAST, -51.5, 5.2, "W3", 300, Color(0.62, 0.3, 0.12))
	map._door_tag("platform", HiveCore.SOUTH, 12.4, "W3-02", "STELLWERK", Color("ffcf8a"))
	map._door_tag("platform", HiveCore.SOUTH, -13.4, "W3-04", "SCHLEUSE 4", Color("ff8a7a"))
	map._door_tag("platform", HiveCore.WEST, -45.4, "W3-01", "DEPOT", Color("ffcf8a"))
	map._door_tag("platform", HiveCore.EAST, -46.2, "W3-05", "WERKSTATT", Color("ffcf8a"))
	map._stencil("platform", HiveCore.SOUTH, 16.0, 3.3, "STELLWERK", 80, Color(0.62, 0.5, 0.2))
	map._floor_text("ABSTELLGLEIS  3", Vector3(0, UNDER, SIDING_Z), 70, Color("c9a227"))
	for x in [-20.0, 20.0]:
		map._floor_text("GLEIS  3", Vector3(x, UNDER, -53.0), 96, Color("c9a227"))
	for x in [-9.0, 9.0]:
		map._floor_text("HINTER  DER  LINIE  BLEIBEN", Vector3(x, UNDER, -53.55), 34, Color("c9a227"))
	map._belt_posts(Vector3(-1.9, UNDER, -51.0), Vector3(-1.9, UNDER, -54.0))
	map._belt_posts(Vector3(1.9, UNDER, -51.0), Vector3(1.9, UNDER, -54.0))

## The south wall of the hall: the passage from the stairs, the radio, the supply point, the
## lockers; what happened here.
static func _south_wall(map: HiveMap) -> void:
	var hall: Dictionary = map.room_of["platform"]
	map._light_box("gang_c", HiveCore.SOUTH, 0.0, 2.85, 2.4, 0.45, [["AUSGANG   ▲   VILLA", 40]], Color("9ff0b8"), 2.6, 1.0)
	map._sign_board("gang_c", HiveCore.WEST, -38.0, 2.0, [["GLEIS 3   ·   WERKHALLE", Color("c9a227")], ["VILLA   ·   ERDGESCHOSS", Color("9ff0b8")]], 2.6, 20)
	map._supply(Vector3(28.0, UNDER, -41.7), Vector3(0, 0, -1), "WERKHALLE", "bench")
	map._face_box(hall, HiveCore.SOUTH, "steel", -28.4, -25.6, 0.0, 2.0, -0.6, 0.0, Color("2c3236"))
	map._model("vintage_radio_transceiver", Vector3(-27.0, UNDER + 2.0, -41.5), PI, {"width": 0.9, "solid": false, "far": 40.0})
	map._solid(Vector3(-27.0, UNDER + 1.0, -41.5), Vector3(2.8, 2.0, 0.6))
	for k in range(5):
		map._led(Vector3(-28.1 + k * 0.5, UNDER + 1.6, -41.81), Vector3(0.06, 0.06, 0.01), [Color("5ee07a"), Color("ffb347"), Color("ff3a2a")][k % 3], 3.0, 0.4 + k * 0.1)
	map._lockers("platform", HiveCore.SOUTH, -35.6, -31.0, Color("5a4a3a"))
	map._tool_board("platform", HiveCore.SOUTH, -23.0, 2.4)
	map._display(Vector3(-11.0, UNDER, -43.8), PI, 2.4, "station", "stele")
	# Drums of oil, a workbench, freight by the west end.
	for spot in [[-33.6, -43.0], [-32.9, -43.6], [-33.7, -44.3], [33.8, -52.6]]:
		map.batch.cylinder(map.mats["steel"], Vector3(float(spot[0]), UNDER, float(spot[1])), 0.3, 0.3, 0.9, Color(0.32, 0.18, 0.12) if spot[1] > -50.0 else Color(0.2, 0.3, 0.36), 14)
		map._solid(Vector3(float(spot[0]), UNDER + 0.45, float(spot[1])), Vector3(0.6, 0.9, 0.6))
	map._blot(Vector3(-32.6, UNDER, -44.8), 1.3, 0.9, Color(0.03, 0.03, 0.03, 0.7))
	map._pallet(Vector3(-11.4, UNDER, -53.1), 0.04, 0, 1.3)
	map._pallet(Vector3(-9.6, UNDER, -53.15), -0.05, 2, 1.0)
	map._trolley(Vector3(4.0, UNDER, -50.2), 2.2, 1)
	map._barricade(Vector3(-4.6, UNDER, -48.6), 0.1, 2.8)
	map._blot(Vector3(-2.0, UNDER, -50.4), 1.2, 0.8)
	map._smear(Vector3(-2.2, UNDER, -50.6), Vector3(-6.0, UNDER, -54.0), 0.3)
	for i in range(2):
		map._covered(Vector3(13.0 + i * 1.3, UNDER, -44.0 + map.random.randf_range(-0.15, 0.15)), PI / 2 + map.random.randf_range(-0.12, 0.12))
	map._luggage(Vector3(2.6, UNDER, -44.2), 3, 0.9)
	map._litter(Vector3(-3.0, UNDER, -45.6), 1.8, 9)
	map._stores(Vector3(-28.0, UNDER, -53.4), 3)

## The signal box in the south wall: the desk under its long window onto the hall, the line
## on its back wall, a desk, lockers.
static func _booth(map: HiveMap) -> void:
	var booth: Dictionary = map.room_of["booth"]
	map._console("booth", HiveCore.NORTH, 13.6, 18.4, [1, 3, 5])
	map._mimic_board("booth", HiveCore.SOUTH, 11.0, 18.0)
	map._lockers("booth", HiveCore.EAST, -38.4, -34.6)
	map._desk(Vector3(10.6, UNDER, -36.6), 0.0, 4)
	map._part("plate", Vector3(15.0, UNDER + 3.165, -37.0), Vector3(1.5, 0.07, 0.5), Color("1d2022"))
	map._glow_box(Vector3(15.0, UNDER + 3.115, -37.0), Vector3(1.36, 0.03, 0.1), Color("ffe2b0"), 4.0)
	map._light(Vector3(15.0, UNDER + 2.7, -37.0), Color("ffd8a8"), 2.2, 10.0, false, 0.04, 0.3, HiveCore.LAMP_FADE)
	map._office_chair(Vector3(18.6, UNDER, -34.4), 0.7, true)
	map._litter(Vector3(14.0, UNDER, -37.6), 1.4, 8)
	map._face_box(booth, HiveCore.WEST, "steel", -36.6, -35.8, 1.15, 1.95, -0.16, -0.04, Color("4a5258"))

## The depot (west end), the workshop (east end) and Nadja's lock.
static func _side_rooms(map: HiveMap) -> void:
	for spot in [[-48.2, -52.0, 0, 1.4], [-46.4, -52.1, 3, 1.1], [-38.0, -52.2, 1, 1.3], [-38.2, -42.8, 0, 1.2], [-40.0, -42.9, 2, 1.0]]:
		map._pallet(Vector3(float(spot[0]), UNDER, float(spot[1])), map.random.randf_range(-0.05, 0.05), int(spot[2]), float(spot[3]))
	map._against("depot", HiveCore.NORTH, -42.0, "steel_frame_shelves_01", {"height": 2.3})
	map._stencil("depot", HiveCore.NORTH, -45.5, 3.3, "DEPOT   ·   W3", 100, Color(0.2, 0.2, 0.2))
	map._floor_text("FRACHT", Vector3(-43.0, UNDER, -47.5), 70, Color("c9a227"), PI / 2)
	map._model("hand_truck", Vector3(-39.2, UNDER, -45.2), 1.9, {"far": 40.0})
	map._stripe(Vector3(-49.8, UNDER, -46.0), Vector3(-36.2, UNDER, -46.0), 0.12, Color("c9a227"))
	map._stripe(Vector3(-49.8, UNDER, -49.0), Vector3(-36.2, UNDER, -49.0), 0.12, Color("c9a227"))
	map._against("workshop", HiveCore.NORTH, 42.0, "metal_tool_chest", {"scale": 1.5})
	map._table(Vector3(41.0, UNDER, -43.75), Vector3(2.6, 0.9, 0.9), Color("3c4246"))
	map._tool_board("workshop", HiveCore.SOUTH, 41.0, 2.6)
	map._house_prop("generator", Vector3(46.4, UNDER, -51.4), 0.4, {"far": 40.0})
	map._house_prop("gas_cylinder", Vector3(37.0, UNDER, -52.2), 0.9, {"far": 40.0})
	map._stencil("workshop", HiveCore.WEST, -50.6, 3.1, "WERKSTATT", 90, Color(0.2, 0.2, 0.2))
	map._pendant(Vector3(41.0, UNDER + 4.0, -44.4), 1.3, Color("ffe2b0"), 12.0, 6.0, 50.0, 0.04)
	var airlock: Dictionary = map.room_of["airlock"]
	if not map._sealed_door("airlock", HiveCore.SOUTH, -15.0):
		map._face_box(airlock, HiveCore.SOUTH, "cladding", -16.0, -14.0, 0.0, 2.3, -0.06, 0.0, Color(0.5, 0.53, 0.55))
		map._face_glow(airlock, HiveCore.SOUTH, -15.2, -14.8, 2.36, 2.42, -0.03, 0.0, Color("ff3a2a"), 3.0)

# ---------------------------------------------------------------- the ways in

static func ways(map: HiveMap) -> void:
	for x in [-26.0, -15.0, 11.0, 22.0, 31.0]:
		map._way_edge("platform", Vector3(float(x), UNDER, -55.0), Vector3(0, 0, 1))
	map._way_duct("platform", HiveCore.SOUTH, -6.5)
	map._way_hole("platform", HiveCore.SOUTH, 22.0)
	map._way_trench("platform", -6.0, -44.0, 2)
	map._way_drop("booth", 15.0, -35.0, 1)
	map._way_drop("depot", -42.0, -51.0, 0)
	map._way_hole("depot", HiveCore.WEST, -44.5)
	map._way_drop("workshop", 41.0, -47.0, 0)
	map._way_hole("workshop", HiveCore.SOUTH, 44.5)
