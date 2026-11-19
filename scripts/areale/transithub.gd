extends AreaKit
## Arrival (v0.95): the transit hub of the research complex - after Henry's picture of a
## second station: the train comes in at a platform of its own (the ride ends in its car,
## HiveMap.ride_areal), and the hall it stops in is the company's showroom: aquariums two
## storeys high along the back wall and two round ones like columns, the reception for
## those who come by train ("TRANSIT CHECK-IN") before the wall with the mark, a screen
## high on the wall that shows a river in a jungle, a ring of light under the ceiling, red
## lights in the floor along the platform, turnstiles before the way into the sector - and
## the security desk beside them, whose console opens it. (Fish later.)
## See docs/konzept_neue_raeume.md. On some nights the train comes in here instead of the
## terminal (HiveLayout: the hub).

const W := 64.0
const D := 37.0
const TALL := 10.0
## The platform's edge (z) and the car's middle.
const EDGE := 30.0
const CAR := Vector3(32.0, 0.0, 32.0)
## The way into the sector (x on the north wall), the turnstiles before it.
const GATE := 54.0
const TURNSTILES := [49.0, 51.6, 56.4, 59.0]

func info() -> Dictionary:
	return {
		"id": "transithub", "kind": "arrival", "label": "TRANSIT-HUB", "name": "Ankunft · Transit-Hub (zweiter Bahnhof)", "class": "gross",
		"size": Vector2(W, D), "levels": [0.0], "mood": "umbra",
		"staff": ["hive_office", "hive_security", "hive_civilian", "hive_lab"],
		"views": [
			["bild", Vector3(4.0, 1.8, 28.5), Vector3(40, 3.2, 4)],
			["aquarium", Vector3(20.0, 1.62, 18.0), Vector3(16, 4.0, 0)],
			["checkin", Vector3(20.0, 1.62, 16.0), Vector3(4, 2.0, 16)],
			["bahnsteig", Vector3(60.0, 1.7, 28.0), Vector3(10, 2.0, 31)],
			["tor", Vector3(40.0, 1.62, 22.0), Vector3(54, 2.0, 1)],
			["oben", Vector3(62.0, 8.6, 34.0), Vector3(24, 0, 8)],
			["automat", Vector3(59.0, 1.6, 4.4), Vector3(61.6, 1.0, 0.3)],
			["zug", Vector3(56.0, 2.2, 27.0), Vector3(48, 1.4, 32)]
		],
		"reach": [Rect2(-15.0, EDGE, 15.0, 7.0), Rect2(W, EDGE, 15.0, 7.0)],
		"ports": [{"side": NORTH, "at": GATE, "y": 0.0, "room": "halle", "role": "out"}],
		"goal": "Am Sicherheitsposten das Tor zum Sektor freigeben", "use": "[E] Tor zum Sektor freigeben",
		"crowd": [["mauler", "mauler", "striker", "ripper", "leech"], 8, 10.0, [2, 4]],
		"posts": [["mauler", Vector3(14, 0, 8)], ["mauler", Vector3(36, 0, 12)], ["striker", Vector3(46, 0, 6)], ["mauler", Vector3(8, 0, 26)], ["charger", Vector3(58, 0, 20)]],
		"strength": 5
	}

func lay() -> void:
	room("halle", 0.0, 0, 0, W, EDGE, TALL, "bighall", {
		"bare": [SOUTH], "lamps": "none",
		"look": {"floor": ["gloss", Color(0.74, 0.75, 0.77)], "ceiling": ["cladding", Color(0.5, 0.52, 0.54)], "panel": Color(0.62, 0.63, 0.64), "wainscot": Color(0.22, 0.23, 0.24), "strip_color": Color("fff1dc")}
	})
	room("gleis", 0.0, 0, EDGE, W, D - EDGE, TALL, "bighall", {"bare": [NORTH], "nav": false, "floor": false, "lamps": "none"})
	for side in [WEST, EAST]:
		opening("gleis", side, EDGE + 2.0, 5.4, {"kind": "join", "height": 4.6, "nav": false})
	# The car: its room is only a place (the car builds itself), its doorway the hall's.
	in_zone("wagen", "cold", func() -> void:
		room("wagen", 0.0, CAR.x - 7.0, EDGE, 14, 4, 2.6, "car", {"walls": false, "floor": false, "ceiling": false, "lamps": "none"})
		m._train_car(p(CAR.x, 0, CAR.z), NORTH))
	door("wagen", "halle", CAR.x, 2.4, {"kind": "script", "name": "%s_car" % str(piece.id), "height": 2.2})
	m._chunk("Kit", false)
	HiveAreale.track(m, n("gleis"), o.z + EDGE, -1.0)
	m._train_ends(p(CAR.x, 0, CAR.z))
	m._chunk("Kit", false)
	# The edge of the platform stops everybody but at the car's doors.
	for piece_x in [[0.0, CAR.x - 1.4], [CAR.x + 1.4, W]]:
		m._add_shape(m.rails, p((float(piece_x[0]) + float(piece_x[1])) * 0.5, 0.6, EDGE - 0.1), Vector3(float(piece_x[1]) - float(piece_x[0]), 1.2, 0.1))
	_platform()
	_aquariums()
	_checkin()
	_gate()
	_roof()
	_models()
	_ways_in()
	ride_tunnel(CAR)
	point("car", CAR)
	point("in", Vector3(CAR.x, 0, EDGE - 1.0))
	point("control", Vector3(GATE - 4.6, 0, 6.2))
	point("hall", Vector3(32.0, 0, 15.0))
	point("out", Vector3(GATE, 0, 2.6))
	point("middle", Vector3(30.0, 0, 15.0))

## The platform: the yellow line, the ribbed strip for the blind, the red lights in the
## floor along the edge, the drain, the clock and the boards.
func _platform() -> void:
	m._stripe(p(0.5, 0, EDGE - 0.75), p(W - 0.5, 0, EDGE - 0.75), 0.14, Color("c9a227"))
	block("plain", Vector3(W * 0.5, 0.006, EDGE - 1.25), Vector3(W - 1.0, 0.012, 0.5), Color(0.62, 0.62, 0.6), false)
	for k in range(int((W - 1.0) / 0.25)):
		block("plain", Vector3(0.6 + k * 0.25, 0.014, EDGE - 1.25), Vector3(0.04, 0.008, 0.44), Color(0.5, 0.5, 0.48), false)
	for k in range(16):
		var x := 2.0 + k * 4.0
		glow(Vector3(x, 0.012, EDGE - 0.35), Vector3(0.9, 0.012, 0.08), Color("ff2a1a"), 6.0)
	for x in [8.0, 24.0, 40.0, 56.0]:
		light(Vector3(x, 0.6, EDGE - 1.0), Color("ff3a2a"), 0.6, 4.0, 0.0, 0.3)
	block("plate", Vector3(W * 0.5, 0.01, EDGE - 2.0), Vector3(W - 1.0, 0.02, 0.3), Color("15181a"), false)
	m._station_clock(p(18.0, 5.6, EDGE - 1.4), 0.0, 1.0, 4.0, 47.0)
	m._hang_sign(p(46.0, 5.0, EDGE - 1.4), 0.0, 7.0, "BAHNSTEIG A  ·  FORSCHUNGSZUG", 1.4, Color("e8d9a0"), 70, 0.9)
	for x in [10.0, 26.0, 38.0, 54.0]:
		m._bench(p(x, 0, EDGE - 4.2), PI, 2.2)

## The back wall: two long aquariums one over the other, and two round ones like columns.
func _aquariums() -> void:
	m._chunk("Kit", false)
	# (Set out from the wall, in a casing of dark stone: the hall's wall stands behind them.)
	block("beton", Vector3(18.0, 0.3, 1.1), Vector3(23.4, 0.6, 1.9), Color(0.24, 0.25, 0.26), true)
	UmbraProps.aquarium(m, p(18.0, 2.4, 2.0), Vector3(0, 0, 1), 22.0, 3.6, 1.75)
	block("beton", Vector3(18.0, 4.55, 1.1), Vector3(23.4, 0.5, 1.9), Color(0.24, 0.25, 0.26), false)
	UmbraProps.aquarium(m, p(18.0, 7.0, 2.0), Vector3(0, 0, 1), 22.0, 4.0, 1.75)
	block("beton", Vector3(18.0, 9.5, 1.1), Vector3(23.4, 1.0, 1.9), Color(0.24, 0.25, 0.26), false)
	for x in [6.6, 29.4]:
		block("beton", Vector3(x, TALL * 0.5, 1.1), Vector3(0.6, TALL, 1.9), Color(0.24, 0.25, 0.26), true)
	UmbraProps.planter(m, r(7.0, 2.1, 22.0, 0.5), y(4.3), 0.3)
	for x in [33.0, 39.0]:
		UmbraProps.column_aquarium(m, p(x, 0.0, 4.2), 1.3, TALL)
	# Stone at the foot of the wall and a strip of light over the aquariums.
	glow(Vector3(18.0, 8.95, 2.06), Vector3(23.0, 0.05, 0.05), Color("bff2ff"), 5.0)

## The reception for those who come by train, before the wall with the company's mark.
func _checkin() -> void:
	m._chunk("Kit", false)
	UmbraProps.reception(m, p(6.0, 0.0, 16.0), PI / 2, 9.0, "TRANSIT CHECK-IN")
	block("beton", Vector3(0.32, 4.5, 16.0), Vector3(0.24, 8.6, 13.0), Color(0.3, 0.3, 0.31), false)
	UmbraProps.logo(m, p(0.45, 5.6, 16.0), PI / 2, 2.2, true)
	for k in range(4):
		var label := m._wall_sign(str(["FORSCHUNG", "ENTWICKLUNG", "BIOSICHERHEIT", "CONTAINMENT"][k]), p(0.47, 2.3 - k * 0.42, 20.0), 44, Color("cfd4d8"), PI / 2)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.position = p(0.47, 2.3 - k * 0.42, 20.0)
	m._glow_box(p(0.46, 1.7, 20.3), Vector3(0.01, 1.7, 0.04), UmbraProps.RED, 5.0)
	for z in [10.0, 22.0]:
		light(Vector3(1.6, 8.0, z), Color("ffe6c8"), 1.4, 10.0, 0.0, 0.3)
	# Plants and a lounge beside it.
	for spot in [Vector3(1.4, 0, 8.6), Vector3(1.4, 0, 23.6), Vector3(12.0, 0, 26.6)]:
		m.batch.cylinder(m.mats["steel"], o + spot, 0.46, 0.4, 0.8, Color("b9bfc2"), 18)
		m._plant(o + spot + Vector3(0, 0.8, 0), 1.8)
	UmbraProps.lounge(m, p(20.0, 0.0, 10.0), PI)
	UmbraProps.hex_floor(m, p(30.0, 0.0, 16.0), 5.5)
	UmbraProps.camera(m, p(0.22, 7.6, 2.0), Vector3(1, 0, 0))

## The way into the sector: the glass wall with its door, the turnstiles, the security desk
## that opens it, the board of ways, the screen with the river.
func _gate() -> void:
	m._chunk("Kit", false)
	for x in TURNSTILES:
		UmbraProps.own(m, "turnstile", p(float(x), 0.0, 5.2), PI / 2)
	railing(Vector3(45.0, 0.0, 5.2), Vector3(47.8, 0.0, 5.2))
	railing(Vector3(60.2, 0.0, 5.2), Vector3(W - 0.3, 0.0, 5.2))
	m._stripe(p(45.0, 0.0, 4.6), p(W - 0.3, 0.0, 4.6), 0.06, Color("d8262a"))
	# The security desk beside the way: a console with screens of the cameras.
	block("plate", Vector3(GATE - 4.6, 0.55, 5.6), Vector3(2.4, 1.1, 0.8), Color("1d2124"))
	for k in range(3):
		m._screen(Transform3D(Basis.IDENTITY, p(GATE - 5.4 + k * 0.8, 1.32, 6.02)), Vector3.ZERO, Vector2(0.7, 0.4), 7 + k, -1.0, 15.0, 0.0)
	glow(Vector3(GATE - 4.6, 1.12, 5.6), Vector3(2.2, 0.02, 0.6), Color("5fd8ff"), 3.0)
	light(Vector3(GATE - 4.6, 2.0, 6.6), Color("9fe6ff"), 1.0, 5.0, 0.0, 0.5)
	# Over the way: its words, red lamps either side, the board of ways beside it.
	var title := m._wall_sign("NUR FORSCHUNGSPERSONAL", p(GATE, 3.4, 0.25), 44, Color("e9edf0"), 0.0)
	title.shaded = false
	for side in [-1.0, 1.0]:
		glow(Vector3(GATE + side * 2.2, 2.0, 0.24), Vector3(0.12, 0.6, 0.05), UmbraProps.RED, 6.0)
	UmbraProps.way_board(m, p(W - 0.22, 5.6, 9.0), Vector3(-1, 0, 0), 6.0, 2.6, "TRANSIT-HUB", ["BAHNSTEIG A  FORSCHUNGSZUG", "BAHNSTEIG B  SHUTTLE", "LABORE A – D", "DEKONTAMINATION"])
	UmbraProps.biohazard(m, p(W - 0.22, 2.4, 2.4), Vector3(-1, 0, 0), 0.8)
	UmbraProps.frame(m, p(44.0, 2.2, 0.22), Vector3(0, 0, 1), 1.0, 2.0, "dna")
	# The screen high on the east wall: a river in a jungle.
	UmbraProps.fake_window(m, p(W - 0.22, 7.6, 22.0), Vector3(-1, 0, 0), 14.0, 3.6, "dschungel_fluss", 0, true)
	# Two more screens of nature: a lagoon over the check-in's lounge, a rain forest by the gate.
	UmbraProps.fake_window(m, p(44.0, 7.4, 0.22), Vector3(0, 0, 1), 6.0, 2.8, "lagune", 0, false)
	UmbraProps.fake_window(m, p(0.22, 8.0, 26.8), Vector3(1, 0, 0), 5.4, 2.4, "regenwald", 0, false)
	UmbraProps.camera(m, p(W - 0.22, 7.8, 33.0), Vector3(-1, 0, 0))
	UmbraProps.camera(m, p(42.0, 7.8, 0.22), Vector3(0, 0, 1))

func _roof() -> void:
	m._chunk("Kit", false)
	UmbraProps.ring_lamp(m, p(30.0, TALL - 1.0, 16.0), 6.0, 4, 2.2, 20.0)
	UmbraProps.logo(m, p(30.0, TALL - 0.12, 16.0), 0.0, 2.8, false, true, PI / 2)
	for x in [8.0, 20.0, 42.0, 54.0]:
		for z in [8.0, 22.0]:
			glow(Vector3(x, TALL - 0.06, z), Vector3(0.4, 0.02, 0.4), Color("fff4e6"), 6.0)
			light(Vector3(x, TALL - 1.0, z), Color("fff0dc"), 1.8, 13.0, 0.0, 0.3)
	for z in [4.0, 28.0]:
		m._pipe(p(1.0, TALL - 0.6, z), p(W - 1.0, TALL - 0.6, z), 0.22, Color("2a2e31"), 10, "steel")
	# Red bars of light under the roof over the track, as in a tunnel.
	for k in range(6):
		glow(Vector3(5.0 + k * 11.0, TALL - 0.2, 33.5), Vector3(4.0, 0.05, 0.1), Color("ff2a1a"), 5.0)

## Models from Poly Haven (CC0): coffee cart, extinguishers, alarms, the clock over the
## gate, cameras, plants, a wet floor sign by the aquariums, crates of the post.
func _models() -> void:
	UmbraProps.prop(m, "CoffeeCart_01", p(14.0, 0, 26.0), 0.0, {"height": 0.95})
	for spot in [[Vector3(46.4, 0, 1.0), 0.0], [Vector3(0.6, 0, 27.0), PI / 2], [Vector3(63.4, 0, 4.0), -PI / 2]]:
		UmbraProps.prop(m, "korean_fire_extinguisher_01", o + (spot[0] as Vector3), float(spot[1]), {"height": 0.62})
	UmbraProps.wall_prop(m, "fire_alarm", p(45.0, 2.1, 0.22), Vector3(0, 0, 1), {"width": 0.16})
	UmbraProps.wall_prop(m, "wall_clock", p(GATE, 4.5, 0.22), Vector3(0, 0, 1), {"width": 0.7})
	UmbraProps.wall_prop(m, "security_camera_02", p(W - 0.22, 6.4, 12.0), Vector3(-1, 0, 0), {"width": 0.42})
	UmbraProps.wall_prop(m, "security_camera_01", p(0.22, 6.4, 26.0), Vector3(1, 0, 0), {"width": 0.42})
	UmbraProps.prop(m, "WetFloorSign_01", p(24.0, 0, 3.8), 0.3, {"height": 0.62})
	for spot in [[Vector3(31.0, 0, 26.6), 0.0], [Vector3(47.0, 0, 26.6), 0.8]]:
		UmbraProps.own(m, "potplant", o + (spot[0] as Vector3), float(spot[1]), {"height": 1.0, "solid": "low"})
	UmbraProps.prop(m, "plastic_crate_03", p(GATE - 11.0, 0, 1.0), 0.1, {"height": 0.45})
	UmbraProps.prop(m, "plastic_crate_01", p(GATE - 11.0, 0.45, 1.0), 0.3, {"height": 0.3, "solid": false})
	UmbraProps.wall_prop(m, "utility_box_01", p(W - 0.22, 0.0, 28.0), Vector3(-1, 0, 0), {"height": 1.3})
	# The company's own furniture (tools/blender_make_umbra_props.py).
	for x in [60.6, 62.6]:
		UmbraProps.own_against(m, "vending", p(x, 0.0, 0.22), Vector3(0, 0, 1))
	UmbraProps.own(m, "kiosk", p(36.0, 0.0, 21.0), 0.0)
	UmbraProps.own(m, "kiosk", p(24.0, 0.0, 21.0), 0.0)
	for spot in [Vector3(15.0, 0, 6.4), Vector3(25.0, 0, 6.4), Vector3(41.0, 0, 8.0)]:
		UmbraProps.own(m, "monstera", o + spot, spot.x, {"height": 1.8, "solid": "low"})
	for spot in [[Vector3(20.5, 0, 27.4), 1.4], [Vector3(43.6, 0, 27.2), -1.2], [Vector3(44.5, 0, 26.6), -1.6]]:
		UmbraProps.own(m, "trolley", o + (spot[0] as Vector3), float(spot[1]))
	UmbraProps.own_against(m, "cooler", p(0.22, 0.0, 25.0), Vector3(1, 0, 0))
	# The hall's name, hung from the roof over the way to the gate.
	m._hang_sign(p(44.0, 6.4, 12.0), 0.0, 9.0, "FORSCHUNGSKOMPLEX  ·  TRANSIT-HUB", TALL - 6.8, Color("eef3ff"), 80, 1.0)
	# The board of the trains over the platform.
	UmbraProps.departures(m, p(24.0, TALL, 27.6), 0.0, [["21:52", "A", "FORSCHUNGSKOMPLEX", "PÜNKTLICH"], ["22:05", "B", "CONTAINMENT · BSL-4", "VERSPÄTET"], ["22:20", "A", "SEKTOR C · LABORE", "AUSFALL"], ["22:41", "B", "SHUTTLE OBERFLÄCHE", "VERSPÄTET"]], 4.2)
	# The head car of the research train before the car the squad rides in (only seen).
	UmbraProps.own(m, "train", p(CAR.x + 7.0 + 6.9, -0.62, CAR.z), -PI / 2, {"solid": false, "far": 90.0})

func _ways_in() -> void:
	for x in [8.0, 46.0, 58.0]:
		edge("halle", Vector3(x, 0, EDGE), Vector3(0, 0, -1))
	duct("halle", WEST, 4.0, {"sill": 3.0, "trunk": 5.4})
	drop("halle", 24.0, 22.0, 1)
	drop("halle", 46.0, 14.0, 3)
	hole("halle", NORTH, 36.0, "vent")
