extends AreaKit
## Area (v0.95): the reception hall of UMBRA BIOSYSTEMS - after Henry's picture of a
## research company's lobby: polished stone, a long reception desk before the wall with
## the company's mark, a lounge before a wall of windows that is none (a picture of a
## mountain lake behind deep frames, so that nobody down here feels underground), the ring
## of light under the high ceiling, the hexagon in the floor, turnstiles before the glass
## wall of the decontamination lock, cameras in the corners. See docs/konzept_neue_raeume.md.
##
## On some nights the squad comes out here instead of in the terminal (HiveLayout: the
## first chain of a night ends in this hall and a freight lift takes them straight to the
## administration). It can also be visited in the test room.
##
##   halle      the hall itself (31 x 34, 8 high)
##   schleuse   the decontamination lock behind the glass wall in the north-east, the
##              ways out (north and east)
##   wache      the security post in the south-east corner, open to the hall

const W := 40.0
const D := 34.0
const TALL := 8.0
const HALL := Rect2(0, 0, 31, 34)
const LOCK := Rect2(31, 0, 9, 22)
const POST := Rect2(31, 22, 9, 12)
## The turnstiles before the glass wall (z), on the line x.
const GATE_X := 28.8
const GATES := [3.6, 6.6, 9.6, 14.4, 17.4, 20.4]

func info() -> Dictionary:
	return {
		"id": "empfang", "kind": "area", "label": "EMPFANGSHALLE", "name": "Empfangshalle (Lobby)", "class": "mittel",
		"size": Vector2(W, D), "levels": [0.0], "mood": "umbra",
		"staff": ["hive_office", "hive_office2", "hive_security", "hive_civilian"],
		"views": [
			["bild", Vector3(26.5, 1.7, 31.5), Vector3(8, 2.2, 6)],
			["empfang", Vector3(14.0, 1.62, 22.0), Vector3(3, 2.4, 14)],
			["fenster", Vector3(15.0, 1.62, 16.0), Vector3(14, 3.0, 0)],
			["schleuse", Vector3(14.0, 1.62, 14.0), Vector3(36, 2.2, 11)],
			["oben", Vector3(2.0, 7.0, 32.0), Vector3(24, 0, 8)],
			["innen", Vector3(35.5, 1.62, 20.5), Vector3(35.5, 1.8, 2.0)],
			["lounge", Vector3(14.0, 1.4, 12.0), Vector3(10, 0.6, 5)]
		],
		"ports": [
			{"side": SOUTH, "at": 16.0, "y": 0.0, "room": "halle", "role": "in"},
			{"side": WEST, "at": 28.5, "y": 0.0, "room": "halle", "role": "in"},
			{"side": EAST, "at": 12.0, "y": 0.0, "room": "schleuse", "role": "out"},
			{"side": NORTH, "at": 35.5, "y": 0.0, "room": "schleuse", "role": "out"}
		],
		"events": [
			{"kind": "hack", "goal": "Am Empfang die Sicherheitsschleuse freischalten", "use": "[E] Schleuse freischalten", "seconds": 40.0, "progress": "SCHLEUSE WIRD FREIGESCHALTET", "radius": 12.0},
			{"kind": "collect", "goal": "Zugangskarten im Empfang zusammensuchen", "word": "Zugangskarte", "use": "[E] Zugangskarte nehmen", "count": 3},
			{"kind": "lockdown", "goal": "Die Halle ist abgeriegelt – durchhalten", "seconds": 40.0, "progress": "ABRIEGELUNG"}
		],
		"spots": {
			"goal": Vector3(7.6, 0, 15.0),
			"items": [Vector3(4.2, 0, 3.6), Vector3(13.0, 0, 4.4), Vector3(24.0, 0, 3.4), Vector3(35.5, 0, 31.0), Vector3(2.4, 0, 31.0), Vector3(20.0, 0, 31.6)]
		},
		"crowd": [["mauler", "mauler", "striker", "leech", "ripper"], 8, 9.0, [2, 3]],
		"posts": [["mauler", Vector3(10, 0, 26)], ["mauler", Vector3(22, 0, 8)], ["striker", Vector3(35.5, 0, 28)], ["mauler", Vector3(4, 0, 30)], ["leech", Vector3(26, 0, 22)]],
		"strength": 6,
		"lines": {"enter": [], "event": ["line:m2_n_taunt"]},
		"caches": [["wache_spind", "wache", EAST, 26.0, "spind", "SICHERHEITSPOSTEN"], ["empfang_kiste", "halle", SOUTH, 6.0, "kiste", "EMPFANG"]],
		"supply": [Vector3(26.0, 0, 33.4), Vector3(0, 0, -1)]
	}

func lay() -> void:
	room("halle", 0.0, HALL.position.x, HALL.position.y, HALL.size.x, HALL.size.y, TALL, "bighall", {
		"lamps": "none",
		"look": {"floor": ["marble", Color(0.9, 0.9, 0.9)], "ceiling": ["cladding", Color(0.62, 0.64, 0.66)], "panel": Color(0.7, 0.71, 0.72), "wainscot": Color(0.28, 0.29, 0.3), "strip_color": Color("fff1dc")}
	})
	room("schleuse", 0.0, LOCK.position.x, LOCK.position.y, LOCK.size.x, LOCK.size.y, 4.2, "lab", {
		"look": {"light": Color("f2f8ff"), "energy": 2.8, "panel": Color(0.92, 0.94, 0.95), "wainscot": Color(0.7, 0.72, 0.74), "stripe": Color("d8262a")}
	})
	room("wache", 0.0, POST.position.x, POST.position.y, POST.size.x, POST.size.y, 3.6, "office", {"look": {"light": Color("dfe8ff"), "energy": 1.8}})
	# The lock: a glass wall to the hall with a sliding door, the turnstiles before it.
	door("halle", "schleuse", 12.0, 3.0, {"kind": "slide"})
	pane("halle", EAST, 5.5, 8.6, 0.05, 3.6, "glass", "schleuse")
	pane("halle", EAST, 18.0, 6.6, 0.05, 3.6, "glass", "schleuse")
	door("halle", "wache", 26.0, 3.6, {"kind": "frame"})
	pane("halle", EAST, 31.0, 3.6, 0.95, 2.4, "hatch", "wache")
	_hall()
	_reception()
	_window_wall()
	_lock()
	_post()
	_models()
	_ways_in()
	point("middle", Vector3(16.0, 0.0, 17.0))

func _hall() -> void:
	m._chunk("Kit", false)
	UmbraProps.hex_floor(m, p(16.0, 0.0, 17.5), 5.0)
	UmbraProps.ring_lamp(m, p(16.0, TALL - 0.9, 17.5), 4.4, 3, 2.2, 16.0)
	UmbraProps.logo(m, p(16.0, TALL - 0.12, 17.5), 0.0, 2.0, false, true, PI / 2)
	# The ceiling's coffers and the downlights in them, the line of light along the walls.
	for x in [5.0, 27.0]:
		for z in [6.0, 17.0, 28.0]:
			glow(Vector3(x, TALL - 0.06, z), Vector3(0.3, 0.02, 0.3), Color("fff4e6"), 6.0)
			light(Vector3(x, TALL - 0.8, z), Color("fff0dc"), 1.7, 11.0, 0.0, 0.3)
	for z in [3.0, 31.0]:
		block("plate", Vector3(15.5, TALL - 0.3, z), Vector3(31.0, 0.6, 0.4), Color("2a2d30"), false)
	glow(Vector3(15.5, TALL - 0.62, 31.2), Vector3(30.0, 0.04, 0.05), Color("fff1dc"), 5.0)
	# The way board over the lock and the poster beside it, the sign of danger by the door.
	UmbraProps.way_board(m, p(30.75, 5.4, 12.0), Vector3(-1, 0, 0), 5.6, 2.4, "FORSCHUNGSKOMPLEX", ["LABORE A – D", "BIOSICHERHEIT", "DEKONTAMINATION"])
	UmbraProps.frame(m, p(10.0, 2.0, D - 0.22), Vector3(0, 0, -1), 1.0, 1.9, "dna")
	UmbraProps.frame(m, p(0.22, 2.2, 24.6), Vector3(1, 0, 0), 1.6, 1.1, "mountain")
	UmbraProps.biohazard(m, p(30.75, 2.4, 22.6), Vector3(-1, 0, 0), 0.7)
	# The turnstiles, their rail along the line.
	for z in GATES:
		UmbraProps.own(m, "turnstile", p(GATE_X, 0.0, float(z)), 0.0)
	railing(Vector3(GATE_X, 0.0, 0.3), Vector3(GATE_X, 0.0, 2.8))
	railing(Vector3(GATE_X, 0.0, 21.2), Vector3(GATE_X, 0.0, 22.6))
	m._stripe(p(GATE_X + 0.6, 0.0, 0.4), p(GATE_X + 0.6, 0.0, 22.6), 0.06, Color("d8262a"))
	# Plants in big pots of steel, and the cameras in the corners.
	for spot in [Vector3(1.4, 0, 1.4), Vector3(29.4, 0, 1.4), Vector3(1.4, 0, 22.8), Vector3(29.4, 0, 32.6), Vector3(12.6, 0, 32.6), Vector3(19.4, 0, 32.6)]:
		m.batch.cylinder(m.mats["steel"], o + spot, 0.42, 0.36, 0.7, Color("b9bfc2"), 18)
		m._plant(o + spot + Vector3(0, 0.7, 0), 1.6)
	UmbraProps.camera(m, p(30.75, 6.4, 1.2), Vector3(-1, 0, 0))
	UmbraProps.camera(m, p(0.22, 6.4, 32.6), Vector3(1, 0, 0))
	UmbraProps.ceiling_camera(m, p(16.0, TALL - 0.05, 30.0), p(16.0, 0, 18.0))

## The desk of the reception before the wall with the mark.
func _reception() -> void:
	m._chunk("Kit", false)
	UmbraProps.reception(m, p(5.4, 0.0, 15.0), PI / 2, 11.0, "EMPFANG")
	# The wall behind it: dark stone, the mark, the words, a line of red.
	block("beton", Vector3(0.32, 4.0, 15.0), Vector3(0.24, 7.6, 14.0), Color(0.32, 0.32, 0.33), false)
	UmbraProps.logo(m, p(0.45, 4.9, 15.0), PI / 2, 2.0, true)
	m._glow_box(p(0.46, 1.4, 19.3), Vector3(0.01, 1.2, 0.04), UmbraProps.RED, 5.0)
	for k in range(3):
		var label := m._wall_sign(str(["FORSCHUNG", "ENTWICKLUNG", "BIOSICHERHEIT"][k]), p(0.47, 1.85 - k * 0.42, 19.4), 44, Color("cfd4d8"), PI / 2)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.position = p(0.47, 1.85 - k * 0.42, 19.0)
		label.shaded = true
	for z in [9.0, 21.0]:
		light(Vector3(1.4, 6.6, z), Color("ffe6c8"), 1.4, 9.0, 0.0, 0.3)
	# Flowers on the counter, the filing cabinet behind.
	m.batch.cylinder(m.mats["glass"], p(5.5, 1.19, 11.0), 0.08, 0.07, 0.3, Color.WHITE, 10)
	for k in range(7):
		var turn := TAU * k / 7.0
		m._part("plain", p(5.5 + cos(turn) * 0.1, 1.62, 11.0 + sin(turn) * 0.1), Vector3(0.12, 0.05, 0.08), Color("d8262a"), Vector3(30, rad_to_deg(turn), 0))
		m._part("plain", p(5.5 + cos(turn) * 0.05, 1.42, 11.0 + sin(turn) * 0.05), Vector3(0.01, 0.4, 0.01), Color("2f6b33"))
	# (The cabinet: drawers with handles and label slots, the binders stand on its top.)
	var cab := Transform3D(Basis(Vector3.UP, PI / 2), p(0.72, 0, 8.6))
	m._placed(cab, "plate", Vector3(0, 0.06, 0), Vector3(1.16, 0.12, 0.46), Color("15181a"))
	m._placed(cab, "plate", Vector3(0, 0.6, 0), Vector3(1.2, 0.96, 0.5), Color("2b3034"))
	m._placed(cab, "steel", Vector3(0, 1.09, 0), Vector3(1.22, 0.03, 0.52), Color("8a9094"))
	for row in range(3):
		for col in [-0.3, 0.3]:
			var y := 0.27 + row * 0.3
			m._placed(cab, "plate", Vector3(col, y, 0.252), Vector3(0.56, 0.27, 0.01), Color("353b40"))
			m._placed(cab, "steel", Vector3(col, y + 0.06, 0.262), Vector3(0.2, 0.025, 0.02), Color("a7adb1"))
			m._placed(cab, "plain", Vector3(col, y - 0.05, 0.259), Vector3(0.12, 0.05, 0.004), Color(0.86, 0.85, 0.8))
	UmbraProps.binders(m, p(0.62, 1.105, 8.764), PI / 2, 6)
	m._solid(p(0.72, 0.55, 8.6), Vector3(0.5, 1.1, 1.2))

## The wall of windows that are none, and the lounge before them.
func _window_wall() -> void:
	m._chunk("Kit", false)
	# (Each window its own picture: Henry did not want the same twice side by side.)
	UmbraProps.fake_window(m, p(8.0, 3.6, 0.22), Vector3(0, 0, 1), 11.4, 5.6, "alpensee", 3)
	UmbraProps.fake_window(m, p(21.0, 3.6, 0.22), Vector3(0, 0, 1), 11.4, 5.6, "bergsee_steg", 3)
	# Columns between them and at the ends, of dark steel.
	for x in [1.6, 14.5, 27.6]:
		block("steel", Vector3(x, TALL * 0.5, 0.5), Vector3(0.7, TALL, 0.6), Color("2a2e31"), true)
	UmbraProps.lounge(m, p(10.0, 0.0, 5.6), 0.0)
	UmbraProps.lounge(m, p(22.0, 0.0, 5.6), 0.0)
	for spot in [Vector3(4.2, 0, 3.0), Vector3(27.0, 0, 3.0)]:
		m._floor_lamp(o + spot, 1.0)

## The decontamination lock: white, sterile, red warning stripes, nozzles in its walls,
## the inner door to the research complex.
func _lock() -> void:
	m._chunk("Kit", false)
	for z in [4.0, 9.0, 15.0, 20.0]:
		for side in [-1.0, 1.0]:
			var x: float = 35.5 + float(side) * 4.25
			if side > 0.0 and absf(z - 12.0) < 2.5:
				continue
			glow(Vector3(x, 2.7, z), Vector3(0.04, 0.05, 0.4), Color("e9f6ff"), 5.0)
			for k in range(3):
				m.batch.cylinder(m.mats["steel"], p(x - side * 0.02, 1.0 + k * 0.6, z), 0.05, 0.05, 0.08, Color("cfd4d6"), 8, Basis(Vector3.BACK, PI / 2))
	m._hazard(p(31.4, 0.012, 23.0 - 1.4), p(39.6, 0.012, 23.0 - 1.4), Vector3(0.4, 0.012, 0.3), 20)
	m._hazard(p(31.4, 0.012, 0.6), p(39.6, 0.012, 0.6), Vector3(0.4, 0.012, 0.3), 20)
	for z in [5.0, 12.0, 19.0]:
		light(Vector3(35.5, 3.6, z), Color("f2f8ff"), 1.4, 7.0, 0.0, 0.3)
	var title := m._wall_sign("DEKONTAMINATION", p(31.22, 3.0, 12.0), 50, Color("e9edf0"), -PI / 2)
	title.shaded = false
	for side in [-1.0, 1.0]:
		glow(Vector3(31.0, 3.55, 12.0 + side * 1.6), Vector3(0.06, 0.06, 0.4), UmbraProps.RED, 6.0)
	UmbraProps.camera(m, p(39.78, 3.4, 2.0), Vector3(-1, 0, 0))

## The security post: a desk of screens that show the cameras, lockers, a coffee machine.
func _post() -> void:
	m._chunk("Kit", false)
	UmbraProps.work_desk(m, p(35.5, 0.0, 30.4), PI, 2.4, 3)
	for k in range(4):
		var frame := Transform3D(Basis(Vector3.UP, PI), p(34.5 + k * 0.7, 2.2, 33.75))
		m._placed(frame, "plain", Vector3(0, 0, -0.02), Vector3(0.66, 0.42, 0.04), Color("0b0c0d"))
		m._screen(frame, Vector3(0, 0, 0.002), Vector2(0.6, 0.36), 7 + k)
	m._lockers(n("wache"), EAST, o.z + 23.0, o.z + 25.0, Color("4a5a66"))
	light(Vector3(35.5, 3.0, 28.0), Color("dfe8ff"), 1.1, 7.0, 0.0, 0.3)

## Models from Poly Haven (CC0): fire extinguishers and alarms, the clock, cameras, the
## coffee cart, plants, a sign that the floor is wet, a cabinet in the post.
func _models() -> void:
	for spot in [[Vector3(30.3, 0, 8.6), -PI / 2], [Vector3(0.6, 0, 31.2), PI / 2], [Vector3(39.4, 0, 21.0), -PI / 2]]:
		UmbraProps.prop(m, "korean_fire_extinguisher_01", o + (spot[0] as Vector3), float(spot[1]), {"height": 0.62})
	UmbraProps.wall_prop(m, "fire_alarm", p(30.78, 2.1, 6.4), Vector3(-1, 0, 0), {"width": 0.16})
	UmbraProps.wall_prop(m, "fire_alarm", p(0.22, 2.1, 32.2), Vector3(1, 0, 0), {"width": 0.16})
	UmbraProps.wall_prop(m, "wall_clock", p(15.5, 6.2, D - 0.22), Vector3(0, 0, -1), {"width": 0.6})
	UmbraProps.wall_prop(m, "security_camera_01", p(29.4, 6.6, 0.22), Vector3(0, 0, 1), {"width": 0.42})
	UmbraProps.wall_prop(m, "security_camera_02", p(0.22, 6.6, 3.0), Vector3(1, 0, 0), {"width": 0.42})
	UmbraProps.prop(m, "CoffeeCart_01", p(27.6, 0, 30.6), -PI / 2, {"height": 0.95})
	UmbraProps.prop(m, "WetFloorSign_01", p(21.0, 0, 25.5), 0.4, {"height": 0.62})
	UmbraProps.own(m, "potplant", p(4.6, 0, 9.8), 0.0, {"height": 1.0, "solid": "low"})
	UmbraProps.own(m, "potplant", p(26.4, 0, 9.8), 1.0, {"height": 0.95, "solid": "low"})
	UmbraProps.prop(m, "drawer_cabinet", p(38.9, 0, 32.2), -PI / 2, {"height": 1.05})
	UmbraProps.desk_things(m, p(35.5, 0.78, 30.0), PI, 1)
	# The company's own furniture (tools/blender_make_umbra_props.py).
	UmbraProps.own_against(m, "cooler", p(0.22, 0.0, 6.2), Vector3(1, 0, 0))
	UmbraProps.own_against(m, "vending", p(2.4, 0.0, D - 0.22), Vector3(0, 0, -1))
	UmbraProps.own(m, "kiosk", p(25.6, 0.0, 26.0), -PI / 2)
	for spot in [Vector3(3.0, 0, 23.6), Vector3(14.0, 0, 9.6), Vector3(12.6, 0, 27.5)]:
		UmbraProps.own(m, "monstera", o + spot, spot.x, {"height": 1.7, "solid": "low"})
	UmbraProps.scanner(m, p(35.5, 0.0, 16.5), 0.0)
	UmbraProps.own_against(m, "rack", p(39.78, 0.0, 29.4), Vector3(-1, 0, 0))

func _ways_in() -> void:
	drop("halle", 8.0, 26.0, 1)
	drop("halle", 24.0, 12.0, 3)
	hole("halle", SOUTH, 22.5, "vent")
	duct("halle", WEST, 4.0, {"sill": 3.0, "trunk": 4.0})
	drop("wache", 37.0, 27.0, 0, {"shaft": 2.0})
