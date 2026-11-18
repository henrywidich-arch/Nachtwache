class_name HiveStationNord
extends RefCounted
## (v0.95, Henry: "a second station where they come down after the villa - the same in
## principle, but otherwise") The freight station: on the nights whose old route has
## "bahnhof" = "nord" (HiveLayout.OLD_STATIONS) the stairs from the villa come down to it
## instead of the old hall (HiveMap._lay_station). The story there is the same - the guards
## on the platform, Nadja's door, the operators, the signal box, the fuses or the fuel, the
## train - but everything stands elsewhere:
##
##   the stairs come into a low concourse (tiled, a departure board, the supply point and the
##   station's radio), which opens through three arches onto a narrow platform; a gantry
##   crane stands over the line, a container waits at the west end.
##   The signal box lies at the WEST end of the platform, behind a glass front; Nadja's lock
##   at the EAST end. The workshop and the depot lie south of the platform, either side of the
##   concourse, each with a door onto the platform and one into the concourse; the operators
##   come out of the depot.
##
## The car of the train stands where it always stands (its ride and the terminal's car are
## the same), and so does the foot of the stairs. Everything the director needs from the
## station - its named places, the fuse boxes, the canisters and the tank - comes from here
## (HiveMap.station_points, HiveDirector.fuse_specs / fuel_specs / tank_spec), and so do its
## weapon caches (site) and the ways the infected come in (ways).

const UNDER := -9.6
## The rooms (the middle lines of their walls).
const PLATFORM := Rect2(-34, -55, 68, 9)
const TRACK := Rect2(-34, -62, 68, 7)
const CONCOURSE := Rect2(-20, -46, 40, 11)
const BOOTH := Rect2(-48, -54, 14, 8)
const AIRLOCK := Rect2(34, -53, 14, 5)
const WORKSHOP := Rect2(-36, -46, 16, 11)
const DEPOT := Rect2(20, -46, 16, 11)
const PLATFORM_TALL := 7.0
const CONCOURSE_TALL := 4.6
## The pillars down the middle of the platform (x), on the line PILLAR_Z.
const PILLARS := [-30.0, -22.0, -14.0, -6.0, 6.0, 14.0, 22.0, 30.0]
const PILLAR_Z := -50.5
## The arches from the concourse onto the platform (x of their middle) and their width.
const ARCHES := [-12.0, 0.0, 12.0]
const ARCH_WIDE := 5.0
## The container at the west end of the platform (its middle on the floor, its size).
const CONTAINER := Vector3(-26.0, UNDER, -53.35)
const CONTAINER_SIZE := Vector3(6.0, 2.6, 2.3)
## The gantry crane over the line (x of its frame).
const CRANE_X := -18.0

## The fuse boxes (as HiveDirector.FUSES: x, z of the box, which way along z it faces): on a
## pillar in the west, on the south wall of the concourse, on a pillar in the east.
const FUSES := [[-22.0, -50.02, 1.0], [17.0, -35.3, -1.0], [30.0, -50.98, -1.0]]
## The canisters (as HiveDirector.FUEL): the workshop, the depot, both ends of the platform.
const FUEL := [[-31.0, -39.5], [31.5, -38.5], [-32.2, -53.2], [32.0, -53.6]]
## Where one stands to fill the train: east of the car's door this time.
const TANK := [5.0, -54.2]

## The named places of the station (merged over HiveMap.points).
static func points() -> Dictionary:
	return {
		"platform": Vector3(0, UNDER, -46.5), "supply_station": Vector3(-12, UNDER, -38.0),
		"booth": Vector3(-35.9, UNDER, -51.6), "radio": Vector3(11.0, UNDER, -37.0), "depot": Vector3(28.0, UNDER, -40.5),
		"ops_from": Vector3(30.0, UNDER, -40.5), "ops_stand": Vector3(24.0, UNDER, -49.5),
		"nadja_door": Vector3(32.4, UNDER, -50.5), "nadja_inside": Vector3(37.5, UNDER, -50.5), "nadja_far": Vector3(46.0, UNDER, -50.5),
		"car_a": Vector3(0, UNDER, -57.0)
	}

## The weapon caches of the station: the same three as in the old hall (HiveCaches.SITES,
## the same names, so that what is in them is dealt as ever), at walls of these rooms.
const SITES := {
	"depot": ["depot", "depot", HiveCore.EAST, -42.6, "kaefig", "DEPOT", 1, "station", "station"],
	"depot_kiste": ["depot_kiste", "depot", HiveCore.SOUTH, 24.5, "kiste", "DEPOT", 1, "station", "station"],
	"werkstatt": ["werkstatt", "workshop", HiveCore.SOUTH, -32.0, "spind", "WERKSTATT", 1, "station", "station"]
}

static func site(map: HiveMap, spec: Array) -> Array:
	if map == null or not map.station_nord() or not SITES.has(str(spec[0])):
		return spec
	return SITES[str(spec[0])]

# ---------------------------------------------------------------- building

static func lay(map: HiveMap) -> void:
	var under := map.under
	map._own_dice(71014)
	# The looks of its rooms: the platform's walls tiled green-grey to above a man's head,
	# concrete over them; the concourse tiled the same, cold tubes under its ceiling.
	map.styles["nord_platform"] = map._with(map.styles["station"], {"dress": "tiles", "tile": Color(0.5, 0.62, 0.56), "trim": Color("24463c"), "core": ["formwork", Color(0.66, 0.68, 0.66)], "lamp": "none"})
	map.styles["nord_hall"] = map._with(map.styles["canteen"], {"floor": ["betonfloor", Color(0.62, 0.64, 0.62)], "tile": Color(0.56, 0.7, 0.62), "trim": Color("1f4a3e"), "ceiling": ["beton", Color(0.44, 0.46, 0.46)], "core": ["cladding", Color(0.62, 0.66, 0.64)], "light": Color("e4fff2"), "energy": 2.4, "lamp_every": 2})
	map._begin_zone("train_a", "cold")
	map.area = "station"
	map._room("car_a", under, Rect2(-7, -59, 14, 4), 2.6, "car", {"walls": false, "floor": false, "ceiling": false, "lamps": "none"})
	map._train_car(Vector3(0, UNDER, -57), HiveCore.SOUTH)
	map._end_zone()
	map._begin_zone("station", "cold", ["descent", "train_a"])
	map._room("platform", under, PLATFORM, PLATFORM_TALL, "nord_platform", {"bare": [HiveCore.NORTH], "lamps": "none"})
	map._room("concourse", under, CONCOURSE, CONCOURSE_TALL, "nord_hall")
	map._door("stair_lobby", "concourse", 0.0, 2.2, {"kind": "gate", "area": "station", "name": "steel"})
	for x: float in ARCHES:
		map._door("concourse", "platform", x, ARCH_WIDE, {"kind": "join"})
	map._door("car_a", "platform", 0.0, 2.4, {"kind": "script", "name": "car_a", "height": 2.2})
	map._room("track_a", under, TRACK, PLATFORM_TALL, "nord_platform", {"bare": [HiveCore.SOUTH], "nav": false, "floor": false, "lamps": "none"})
	for side in [HiveCore.WEST, HiveCore.EAST]:
		map._opening("track_a", side, -57.0, 5.4, {"kind": "join", "height": 4.6, "nav": false})
	map._room("booth", under, BOOTH, 3.2, "panel", {"lamps": "none"})
	map._door("platform", "booth", -48.4, 2.0, {"kind": "slide"})
	map._pane("platform", HiveCore.WEST, -51.7, 3.6, 1.0, 2.4, "glass", "booth")
	map._room("workshop", under, WORKSHOP, 4.0, "concrete")
	map._door("concourse", "workshop", -40.5, 2.4)
	map._door("platform", "workshop", -27.0, 2.4)
	map._room("depot", under, DEPOT, 4.5, "concrete")
	map._door("concourse", "depot", -40.5, 3.0)
	map._door("platform", "depot", 27.0, 3.0)
	map.area = "nadja"
	map._room("airlock", under, AIRLOCK, 3.0, "panel")
	map._door("platform", "airlock", -50.5, 1.8, {"kind": "script", "name": "nadja"})
	for at in [-52.3, -48.7]:
		map._pane("platform", HiveCore.EAST, at, 0.9, 0.9, 2.3, "glass", "airlock")
	map.area = "station"
	map._chunk("Kit", false)
	map._track("track_a", -55.0, 1.0)
	map._train_ends(Vector3(0, UNDER, -57))
	# The edge of the platform stops everybody but where the car's doors are.
	for piece in [[-34.0, -1.4], [1.4, 34.0]]:
		map._add_shape(map.rails, Vector3((float(piece[0]) + float(piece[1])) * 0.5, UNDER + 0.6, -54.9), Vector3(float(piece[1]) - float(piece[0]), 1.2, 0.1))
	_hall(map)
	_light(map)
	_signs(map)
	_concourse(map)
	_crane(map)
	_platform_things(map)
	_booth(map)
	_side_rooms(map)
	map._shared_dice()
	map._end_zone()

## The bones of the hall: one row of pillars down the platform, the beams over it and the
## track, ribs on the far wall.
static func _hall(map: HiveMap) -> void:
	var grey := Color(0.7, 0.72, 0.7)
	for x: float in PILLARS:
		map._pillar(Vector3(x, UNDER, PILLAR_Z), 0.8, PLATFORM_TALL)
		map._part("formwork", Vector3(x, UNDER + PLATFORM_TALL - 0.82, PILLAR_Z), Vector3(1.2, 0.5, 1.2), grey)
		# A number on each, where the fuse boxes are looked for.
		map._wall_sign("N%d" % (PILLARS.find(x) + 1), Vector3(x, UNDER + 2.9, PILLAR_Z + 0.408), 80, Color(0.12, 0.2, 0.17))
	map._hall_ceiling(UNDER, PLATFORM_TALL, -33.8, 33.8, -46.2, -61.8, [PILLAR_Z], [-30.0, -22.0, -14.0, -6.0, 6.0, 14.0, 22.0, 30.0], Color(0.62, 0.64, 0.62))
	for x in [-26.0, -10.0, 2.0, 18.0, 26.0]:
		map._part("formwork", Vector3(x, UNDER + 2.91, -61.67), Vector3(0.5, 8.02, 0.26), grey)
	# Over the arches: the wall of the platform above the concourse's ceiling wears a band.
	map._part("plate", Vector3(0, UNDER + CONCOURSE_TALL + 0.18, -46.26), Vector3(40.0, 0.16, 0.12), Color("24463c"))

## Cold light: tubes in rows under the platform's ceiling (some dead, one flickering), the
## light they throw up at the beams, small lamps on the pillars for the edge.
static func _light(map: HiveMap) -> void:
	var cold := Color("dff8ee")
	var rows := [-48.4, -53.0]
	for row: float in rows:
		map._part("plate", Vector3(0, UNDER + 6.0, row), Vector3(67.0, 0.06, 0.24), Color("1c2023"))
		for i in range(8):
			var x := -28.0 + i * 8.0
			var how: String = (["lit", "dark", "lit", "lit", "fail", "lit", "dark", "lit"] if row > -50.0 else ["dark", "lit", "lit", "dark", "lit", "lit", "lit", "fail"])[i]
			map._part("plate", Vector3(x, UNDER + 5.92, row), Vector3(3.0, 0.1, 0.32), Color("23282b"))
			if how == "dark":
				map._part("plain", Vector3(x, UNDER + 5.86, row), Vector3(2.8, 0.04, 0.12), Color("3a4044"))
				continue
			map._glow_box(Vector3(x, UNDER + 5.86, row), Vector3(2.8, 0.04, 0.12), cold, 4.2 if how == "lit" else 2.0)
			if i % 2 == (0 if row > -50.0 else 1):
				map._light(Vector3(x, UNDER + 5.3, row), cold, 4.2 if how == "lit" else 2.6, 15.0, false, 0.85 if how == "fail" else 0.02, 0.3, HiveCore.LAMP_FADE + 10.0)
	# (What the tubes throw up at the beams and the far wall: without it nobody could fight here.)
	for x in [-24.0, 0.0, 24.0]:
		map._light(Vector3(x, UNDER + 4.6, -56.0), cold, 2.6, 18.0, false, 0.0, 0.25, HiveCore.LAMP_FADE + 12.0)
	for x: float in PILLARS:
		var face := PILLAR_Z - 0.44
		map._part("plate", Vector3(x, UNDER + 3.4, face), Vector3(0.3, 0.16, 0.08), Color("1b1c1b"))
		map._glow_box(Vector3(x, UNDER + 3.4, face - 0.05), Vector3(0.24, 0.1, 0.03), Color("bff0ff"), 4.0)
	# The red of the line's signals at both mouths of the tunnel comes with the track; a warm
	# lamp over the container, the only warm light here.
	map._light(CONTAINER + Vector3(0, 4.2, 0.6), Color("ffc070"), 1.6, 9.0, false, 0.0, 0.4, HiveCore.LAMP_FADE)

## What hangs over the platform and stands across the line.
static func _signs(map: HiveMap) -> void:
	map._hang_sign(Vector3(-12.0, UNDER + 4.8, -52.6), 0.0, 6.0, "GLEIS 2  ·  GÜTERBAHNHOF", 2.1, Color("cfeee0"), 80, 1.0)
	map._hang_sign(Vector3(16.0, UNDER + 4.8, -52.6), 0.0, 6.0, "GLEIS 2  ·  SEKTOR B", 2.1, Color("cfeee0"), 80, 1.0)
	map._hang_sign(Vector3(-28.0, UNDER + 4.2, -48.2), PI / 2, 3.6, "STELLWERK", 2.0, Color("ffcf8a"), 56, 0.7)
	map._hang_sign(Vector3(28.0, UNDER + 4.2, -48.2), -PI / 2, 3.6, "SCHLEUSE 3", 2.0, Color("ff8a7a"), 56, 0.7)
	map._station_clock(Vector3(0, UNDER + 4.2, -47.4), 0.0, 1.6, 3.0, 41.0)
	map._light_box("track_a", HiveCore.NORTH, -30.0, 2.5, 3.4, 1.7, [["HELIX", 170], ["FRACHT  ·  LOGISTIK", 38]], Color("d6ffe8"), 0.8)
	map._light_box("track_a", HiveCore.NORTH, -14.0, 2.5, 3.4, 1.7, [["LADUNG", 96], ["VOR PERSONEN.", 60], ["Vorrang hat, was gekühlt fährt.", 26]], Color("e8fff4"), 0.7)
	map._light_box("track_a", HiveCore.NORTH, 14.0, 2.5, 3.4, 1.7, [["LINIE  N-02", 96], ["GÜTERBAHNHOF  –  SEKTOR B", 32]], Color("e8fff4"), 0.7)
	map._light_box("track_a", HiveCore.NORTH, 30.0, 2.5, 3.4, 1.7, [["KEINE FRAGEN", 70], ["KEINE FRACHTPAPIERE", 44], ["Helix Sicherheitsdienst", 28]], Color("d6ffe8"), 0.8)
	map._part("cladding", Vector3(0, UNDER + 5.4, -61.34), Vector3(67.6, 0.6, 0.9), Color(0.44, 0.5, 0.48))
	for k in range(3):
		map._pipe(Vector3(-33.8, UNDER + 4.0 + k * 0.24, -61.66), Vector3(33.8, UNDER + 4.0 + k * 0.24, -61.66), 0.07, [Color("2b3a4a"), Color("5d2f22"), Color("3d4347")][k], 8)
	map._stencil("platform", HiveCore.WEST, -46.9, 4.6, "N2", 300, Color(0.3, 0.55, 0.45))
	map._stencil("platform", HiveCore.EAST, -54.0, 4.6, "N2", 300, Color(0.3, 0.55, 0.45))
	map._door_tag("platform", HiveCore.WEST, -46.9, "N2-01", "STELLWERK", Color("ffcf8a"))
	map._door_tag("platform", HiveCore.EAST, -48.9, "N2-05", "SCHLEUSE 3", Color("ff8a7a"))
	map._door_tag("platform", HiveCore.SOUTH, -24.9, "N2-02", "WERKSTATT", Color("ffcf8a"))
	map._door_tag("platform", HiveCore.SOUTH, 29.4, "N2-03", "DEPOT", Color("ffcf8a"))
	for x in [-20.0, 20.0]:
		map._floor_text("GLEIS  2", Vector3(x, UNDER, -53.0), 96, Color("c9a227"))
	for x in [-9.0, 9.0]:
		map._floor_text("HINTER  DER  LINIE  BLEIBEN", Vector3(x, UNDER, -53.55), 34, Color("c9a227"))
	map._belt_posts(Vector3(-1.9, UNDER, -51.6), Vector3(-1.9, UNDER, -54.0))
	map._belt_posts(Vector3(1.9, UNDER, -51.6), Vector3(1.9, UNDER, -54.0))

## The concourse: where the stairs come in. Its counters, the board of departures, benches
## back to back, the supply point, the station's radio, notices, lockers.
static func _concourse(map: HiveMap) -> void:
	var hall: Dictionary = map.room_of["concourse"]
	map._hang_sign(Vector3(0, UNDER + 3.3, -41.4), 0.0, 6.4, "GLEIS 2   ·   ABFAHRT 03:52   ·   SEKTOR B", 1.3, Color("ffcf5a"), 64, 0.8)
	map._sign_board("concourse", HiveCore.SOUTH, -4.6, 2.3, [["AUSGANG   ·   VILLA", Color("5ee07a")], ["GLEIS 2   ·   SEKTOR B", Color("c9a227")]], 2.6, 22)
	map._sign_board("concourse", HiveCore.SOUTH, 4.6, 2.3, [["◄  WERKSTATT  ·  STELLWERK", Color("ffcf8a")], ["DEPOT  ·  SCHLEUSE 3  ►", Color("ff8a7a")]], 2.6, 22)
	map._light_box("concourse", HiveCore.SOUTH, 0.0, 3.2, 2.6, 0.5, [["AUSGANG   ▲   VILLA", 44]], Color("9ff0b8"), 2.6, 1.1)
	map._line_plan("concourse", HiveCore.NORTH, -17.0, 2.0, 4.6)
	map._supply(Vector3(-12, UNDER, -35.7), Vector3(0, 0, -1), "GÜTERHALLE  ·  NORD", "bench")
	# The radio set of the station, by the east wall.
	map._face_box(hall, HiveCore.SOUTH, "steel", 9.6, 12.4, 0.0, 2.0, -0.6, 0.0, Color("2c3236"))
	map._model("vintage_radio_transceiver", Vector3(11.0, UNDER + 2.0, -35.5), PI, {"width": 0.9, "solid": false, "far": 40.0})
	map._solid(Vector3(11.0, UNDER + 1.0, -35.5), Vector3(2.8, 2.0, 0.6))
	for k in range(5):
		map._led(Vector3(9.9 + k * 0.5, UNDER + 1.6, -35.81), Vector3(0.06, 0.06, 0.01), [Color("5ee07a"), Color("ffb347"), Color("ff3a2a")][k % 3], 3.0, 0.4 + k * 0.1)
	map._lockers("concourse", HiveCore.EAST, -45.4, -42.6, Color("3e5650"))
	map._lockers("concourse", HiveCore.WEST, -38.4, -35.6, Color("3e5650"))
	# Benches back to back under the board, a kiosk machine, a bin.
	for x in [-6.5, 6.5]:
		map._bench(Vector3(x, UNDER, -40.74), 0.0, 2.4)
		map._bench(Vector3(x, UNDER, -41.26), PI, 2.4)
	map._house_prop("vending_machine", map._face_point(hall, HiveCore.EAST, -37.2, 0.0, -0.62), -PI / 2, {"far": 55.0})
	map._light(map._face_point(hall, HiveCore.EAST, -37.2, 1.5, -1.7), Color("e4fff2"), 0.9, 5.0, false, 0.2, 0.5, HiveCore.LAMP_FADE)
	map._model("metal_trash_can", Vector3(3.6, UNDER, -35.75), 0.0, {"far": 35.0})
	map._display(Vector3(-3.6, UNDER, -44.6), PI, 2.4, "station", "stele")
	# The ticket hall's barrier: a row of posts with belts, pushed aside where people ran.
	map._belt_posts(Vector3(-16.0, UNDER, -44.2), Vector3(-9.6, UNDER, -44.2), Color("1f6f5a"))
	map._belt_posts(Vector3(9.6, UNDER, -44.2), Vector3(16.0, UNDER, -44.2), Color("1f6f5a"))
	# What happened here.
	map._luggage(Vector3(-2.4, UNDER, -38.6), 4, 1.0)
	map._litter(Vector3(1.6, UNDER, -42.0), 1.8, 10)
	map._blot(Vector3(-8.0, UNDER, -43.4), 1.1, 0.7)
	map._smear(Vector3(-8.2, UNDER, -43.6), Vector3(-12.0, UNDER, -46.6), 0.3)
	map._covered(Vector3(15.6, UNDER, -39.8), 0.2)
	map._stores(Vector3(17.6, UNDER, -44.6), 3)

## The gantry crane over the line west of the car: two legs - one on the platform, one in
## the pit against the far wall -, its girder, the trolley over the line and its hook.
static func _crane(map: HiveMap) -> void:
	var yellow := Color(0.78, 0.62, 0.14)
	var dark := Color("1d2124")
	var top := UNDER + 5.5
	for leg in [-47.0, -61.4]:
		var foot := UNDER - (1.1 if leg < -55.0 else 0.0)
		var tall := top - foot
		map._part("plate", Vector3(CRANE_X, foot + tall * 0.5, leg), Vector3(0.5, tall, 0.6), yellow)
		map._hazard(Vector3(CRANE_X - 0.255, foot, leg), Vector3(CRANE_X - 0.255, foot + 1.4, leg), Vector3(0.008, 0.35, 0.6), 4)
		map._solid(Vector3(CRANE_X, foot + tall * 0.5, leg), Vector3(0.5, tall, 0.6))
		map._part("steel", Vector3(CRANE_X, foot + 0.1, leg), Vector3(0.9, 0.2, 1.0), dark)
	map._part("plate", Vector3(CRANE_X, top + 0.35, -54.2), Vector3(0.7, 0.7, 15.2), yellow)
	map._part("plate", Vector3(CRANE_X, top + 0.75, -54.2), Vector3(0.9, 0.1, 15.2), yellow.darkened(0.2))
	map._hazard(Vector3(CRANE_X - 0.36, top + 0.35, -61.6), Vector3(CRANE_X - 0.36, top + 0.35, -46.8), Vector3(0.008, 0.5, 0.925), 16)
	# The trolley over the line, its cables and the hook a metre over the car's roof.
	var trolley := Vector3(CRANE_X, top - 0.1, -57.4)
	map._part("steel", trolley, Vector3(1.2, 0.5, 1.3), dark)
	map._part("plate", trolley + Vector3(0, 0, 0.66), Vector3(1.0, 0.24, 0.02), yellow)
	for dx in [-0.18, 0.18]:
		map._pipe(trolley + Vector3(dx, -0.25, 0), trolley + Vector3(dx, -1.7, 0), 0.015, Color("2a2d2f"), 4)
	map._part("steel", trolley + Vector3(0, -1.85, 0), Vector3(0.5, 0.3, 0.3), Color("3b3d3e"))
	map._part("plate", trolley + Vector3(0, -2.1, 0), Vector3(0.12, 0.25, 0.12), yellow)
	map._wall_sign("HELIX  ·  25 t", Vector3(CRANE_X, top + 0.36, -46.58), 60, Color("17191b"))

## On the platform: the container at the west end, freight beside it, a trolley, the lane
## to the car's doors, what was dropped on the way.
static func _platform_things(map: HiveMap) -> void:
	var c := CONTAINER
	var s := CONTAINER_SIZE
	var rust := Color(0.42, 0.24, 0.16)
	map._part("plate", c + Vector3(0, s.y * 0.5, 0), s, rust)
	for i in range(13):
		map._part("plate", c + Vector3(-s.x * 0.5 + 0.25 + i * 0.46, s.y * 0.5, s.z * 0.5 + 0.02), Vector3(0.18, s.y - 0.2, 0.04), rust.darkened(0.18))
		map._part("plate", c + Vector3(-s.x * 0.5 + 0.25 + i * 0.46, s.y * 0.5, -s.z * 0.5 - 0.02), Vector3(0.18, s.y - 0.2, 0.04), rust.darkened(0.18))
	map._part("plate", c + Vector3(0, s.y + 0.03, 0), Vector3(s.x + 0.06, 0.06, s.z + 0.06), rust.darkened(0.3))
	for end in [-1.0, 1.0]:
		for x in [-0.4, 0.4]:
			map._part("steel", c + Vector3(end * (s.x * 0.5 + 0.03), 1.3, x), Vector3(0.05, 2.3, 0.06), Color("2a2d2f"))
	map._wall_sign("HLX  204417  ·  KÜHLFRACHT", c + Vector3(0, 1.9, s.z * 0.5 + 0.05), 70, Color(0.88, 0.86, 0.78))
	map._solid(c + Vector3(0, s.y * 0.5, 0), s)
	map._trolley(Vector3(-7.0, UNDER, -51.2), 0.4, 2)
	map._pallet(Vector3(16.8, UNDER, -53.2), 0.03, 1, 1.3)
	map._pallet(Vector3(18.6, UNDER, -53.25), -0.05, 3, 1.1)
	map._model("hand_truck", Vector3(25.6, UNDER, -52.6), 0.6, {"far": 40.0})
	map._hazard(Vector3(30.6, UNDER + 0.009, -46.6), Vector3(30.6, UNDER + 0.009, -49.8), Vector3(0.14, 0.018, 0.32), 10)
	map._floor_text("SCHLEUSE  3", Vector3(31.4, UNDER, -50.5), 54, Color("b8452f"), -PI / 2)
	map._barricade(Vector3(7.6, UNDER, -48.2), 0.15, 2.6)
	map._blot(Vector3(10.4, UNDER, -49.6), 1.2, 0.8)
	map._smear(Vector3(10.2, UNDER, -49.8), Vector3(3.4, UNDER, -53.4), 0.3)
	for i in range(3):
		map._covered(Vector3(-12.6 - i * 1.3, UNDER, -47.3 + map.random.randf_range(-0.15, 0.15)), PI / 2 + map.random.randf_range(-0.12, 0.12))
	map._luggage(Vector3(3.2, UNDER, -49.4), 4, 1.1)
	map._litter(Vector3(-4.0, UNDER, -50.0), 1.8, 9)
	map._stores(Vector3(-32.4, UNDER, -46.9), 3)
	map._model("industrial_storage_cart", Vector3(21.2, UNDER, -47.6), 1.2, {"far": 50.0})

## The signal box at the west end: the desk that brings the train up under its window onto
## the platform, the picture of the line on its back wall, a desk, lockers.
static func _booth(map: HiveMap) -> void:
	var booth: Dictionary = map.room_of["booth"]
	map._console("booth", HiveCore.EAST, -53.4, -50.0, [1, 3, 5])
	map._mimic_board("booth", HiveCore.WEST, -53.0, -47.0)
	map._lockers("booth", HiveCore.SOUTH, -47.6, -44.4)
	map._desk(Vector3(-42.0, UNDER, -48.6), PI / 2, 4)
	map._part("plate", Vector3(-39.0, UNDER + 3.165, -51.6), Vector3(0.5, 0.07, 1.5), Color("1d2022"))
	map._glow_box(Vector3(-39.0, UNDER + 3.115, -51.6), Vector3(0.1, 0.03, 1.36), Color("bfe0ff"), 4.5)
	map._light(Vector3(-39.0, UNDER + 2.7, -51.6), Color("bfe0ff"), 2.4, 10.0, false, 0.04, 0.3, HiveCore.LAMP_FADE)
	map._light(Vector3(-44.0, UNDER + 2.2, -48.0), Color("ffc890"), 1.4, 7.0, false, 0.0, 0.3, HiveCore.LAMP_FADE)
	map._office_chair(Vector3(-45.6, UNDER, -51.8), 2.2, true)
	map._litter(Vector3(-40.0, UNDER, -50.4), 1.5, 9)
	map._stencil("booth", HiveCore.SOUTH, -40.0, 2.5, "STELLWERK  N2", 90, Color(0.22, 0.24, 0.26))
	map._face_box(booth, HiveCore.NORTH, "steel", -46.6, -45.8, 1.15, 1.95, -0.16, -0.04, Color("4a5258"))
	map._face_box(booth, HiveCore.NORTH, "plain", -45.2, -44.9, 1.3, 1.7, -0.12, -0.04, Color("8f1d18"))

## The workshop (south-west), the depot (south-east) and Nadja's lock (east).
static func _side_rooms(map: HiveMap) -> void:
	# --- the workshop: a bench under its tools, a wheelset, the generator, shelves.
	map._against("workshop", HiveCore.WEST, -42.0, "steel_frame_shelves_01", {"height": 2.3})
	map._against("workshop", HiveCore.NORTH, -31.0, "metal_tool_chest", {"scale": 1.5})
	map._table(Vector3(-26.0, UNDER, -35.75), Vector3(2.6, 0.9, 0.9), Color("3c4246"))
	map._tool_board("workshop", HiveCore.SOUTH, -26.0, 2.6)
	map._pendant(Vector3(-26.0, UNDER + 4.0, -36.3), 1.3, Color("ffe2b0"), 12.0, 6.0, 50.0, 0.04)
	var axle := Vector3(-28.6, UNDER + 0.78, -41.4)
	for end in [-1.0, 1.0]:
		map.batch.cylinder(map.mats["steel"], axle + Vector3(end * 0.75 - 0.07, 0, 0), 0.46, 0.46, 0.14, Color("3b3d3e"), 16, Basis(Vector3(0, 0, 1), -PI / 2))
		map._part("plate", axle + Vector3(end * 0.45, -0.43, 0), Vector3(0.16, 0.7, 0.7), Color("8a6a1c"))
	map.batch.cylinder(map.mats["steel"], axle + Vector3(-1.0, 0, 0), 0.08, 0.08, 2.0, Color("5d6468"), 10, Basis(Vector3(0, 0, 1), -PI / 2))
	map._solid(axle + Vector3(0, -0.3, 0), Vector3(2.0, 0.96, 0.95))
	map._house_prop("generator", Vector3(-22.4, UNDER, -36.6), 0.4, {"far": 40.0})
	map._house_prop("gas_cylinder", Vector3(-34.9, UNDER, -44.6), 0.9, {"far": 40.0})
	map._stencil("workshop", HiveCore.NORTH, -31.0, 3.1, "WERKSTATT", 100, Color(0.2, 0.2, 0.2))
	map._stores(Vector3(-23.0, UNDER, -44.4), 3)
	# --- the depot: freight on pallets, shelves, the lane of the freight door.
	for spot in [[22.2, -44.6, 0, 1.4], [22.2, -42.9, 3, 1.1], [34.3, -45.0, 1, 1.3], [34.3, -36.6, 0, 1.2], [32.6, -36.5, 2, 1.0], [22.3, -36.8, 1, 1.5]]:
		map._pallet(Vector3(float(spot[0]), UNDER, float(spot[1])), map.random.randf_range(-0.05, 0.05), int(spot[2]), float(spot[3]))
	map._against("depot", HiveCore.EAST, -38.6, "steel_frame_shelves_01", {"height": 2.3})
	map._stripe(Vector3(25.6, UNDER, -45.8), Vector3(25.6, UNDER, -38.0), 0.12, Color("c9a227"))
	map._stripe(Vector3(28.4, UNDER, -45.8), Vector3(28.4, UNDER, -38.0), 0.12, Color("c9a227"))
	map._stencil("depot", HiveCore.SOUTH, 30.5, 3.3, "DEPOT   ·   N2", 100, Color(0.2, 0.2, 0.2))
	map._floor_text("FRACHT", Vector3(27.0, UNDER, -42.0), 70, Color("c9a227"))
	map._model("hand_truck", Vector3(33.4, UNDER, -40.6), 1.9, {"far": 40.0})
	# --- Nadja's lock: a door at its far end that never opens for anybody else.
	var airlock: Dictionary = map.room_of["airlock"]
	if not map._sealed_door("airlock", HiveCore.EAST, -50.5):
		map._face_box(airlock, HiveCore.EAST, "cladding", -51.5, -49.5, 0.0, 2.3, -0.06, 0.0, Color(0.5, 0.53, 0.55))
		map._face_glow(airlock, HiveCore.EAST, -50.7, -50.3, 2.36, 2.42, -0.03, 0.0, Color("ff3a2a"), 3.0)

# ---------------------------------------------------------------- the ways in

## The ways the infected come into the station (see HiveMap._lay_entries): up out of the
## track, out of the walls of the concourse and its floor, into each of the rooms off it.
static func ways(map: HiveMap) -> void:
	for x in [-17.0, -10.0, 11.0, 23.0, 28.0]:
		map._way_edge("platform", Vector3(float(x), UNDER, -55.0), Vector3(0, 0, 1))
	map._way_duct("concourse", HiveCore.SOUTH, -6.6)
	map._way_hole("concourse", HiveCore.SOUTH, 7.4)
	map._way_trench("concourse", -15.6, -41.0, 2)
	map._way_drop("booth", -41.0, -50.4, 1)
	map._way_drop("depot", 28.0, -41.2, 0)
	map._way_hole("depot", HiveCore.SOUTH, 29.4)
	map._way_drop("workshop", -25.0, -43.0, 0)
	map._way_hole("workshop", HiveCore.WEST, -37.4, "pipes")
