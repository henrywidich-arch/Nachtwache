class_name UmbraProps
extends RefCounted
## The finer furniture of UMBRA BIOSYSTEMS (v0.95, after Henry's three concept pictures: the
## lobby, the transit hub, the terraced laboratory): things built from many small parts so
## that they hold up from near - a dome camera on its wall arm, a monitor with its foot and
## bezel, a row of binders with labels on their spines, picture frames, turnstiles, fake
## windows with a landscape behind deep frames, aquarium walls, specimen tanks, greenhouses.
## Every function builds in world space into the map's current chunk (the caller chooses
## it, as the pieces' kit does), and says itself what is solid.
##
## The company of the facility is UMBRA BIOSYSTEMS (as in the reactor hall of the end); its
## mark is an eclipse: a silver ring, a dark disc before it, a thin red crescent of corona.

const RED := Color("d8262a")
const STEEL := Color("9aa1a6")
const DARK := Color("15181a")
const INK := Color("e9edf0")
## Where the landscape pictures behind the fake windows are (made for the game; a picture
## that is not there is painted by the code instead: see landscape()).
const LANDSCAPES := "res://assets/hive/umbra/"

# ---------------------------------------------------------------- helpers

static func _frame(at: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), at)

static func _box(m: HiveMap, frame: Transform3D, mat: String, local: Vector3, size: Vector3, color: Color, degrees: Vector3 = Vector3.ZERO) -> void:
	m._placed(frame, mat, local, size, color, degrees)

static func _glow(m: HiveMap, frame: Transform3D, local: Vector3, size: Vector3, color: Color, strength: float = 4.0) -> void:
	m._glow_box(frame * local, size, color, strength, frame.basis)

## A material of this kit, made once per map.
static func _mat(m: HiveMap, key: String, make: Callable) -> Material:
	if not m.mats.has(key):
		m.mats[key] = make.call()
	return m.mats[key]

# ---------------------------------------------------------------- the mark

## The mark of UMBRA BIOSYSTEMS on a wall: a brushed hexagon plate (`size` across) with the
## eclipse on it, seen along local +z of (at, yaw); with `words` the name under it.
static func logo(m: HiveMap, at: Vector3, yaw: float, size: float, words: bool = true, lit: bool = true, pitch: float = 0.0) -> void:
	# (pitch PI / 2: it looks down, under a ceiling.)
	var f := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), at)
	var face := f.basis * Basis(Vector3.RIGHT, PI / 2)
	# The plate: a hexagon of steel with a darker rim.
	m.batch.cylinder(m.mats["steel"], f * Vector3(0, 0, 0.0), size * 0.52, size * 0.52, 0.05, Color("2a2f33"), 6, face * Basis(Vector3.UP, PI / 6))
	m.batch.cylinder(m.mats["steel"], f * Vector3(0, 0, 0.05), size * 0.47, size * 0.47, 0.03, Color("b9c0c4"), 6, face * Basis(Vector3.UP, PI / 6))
	# The ring: thin bars around a circle.
	var ring := size * 0.3
	var bars := 28
	for k in range(bars):
		var turn := TAU * k / bars
		var mid := Vector3(cos(turn), sin(turn), 0) * ring
		m._placed(f, "steel", mid + Vector3(0, 0, 0.1), Vector3(size * 0.075, TAU * ring / bars + 0.01, 0.04), Color("e3e7ea"), Vector3(0, 0, rad_to_deg(turn)))
	# The corona: a red crescent, lit, on the right side of the ring.
	for k in range(12):
		var turn := -PI * 0.42 + PI * 0.84 * k / 11.0
		var mid := Vector3(cos(turn), sin(turn), 0) * (ring * 1.22)
		var thick := size * 0.05 * sin(PI * float(k) / 11.0) + 0.01
		if lit:
			m._glow_box(f * (mid + Vector3(0, 0, 0.1)), Vector3(thick, TAU * ring * 1.22 / 26.0 + 0.012, 0.03), RED, 5.5, f.basis * Basis(Vector3.BACK, turn))
		else:
			m._placed(f, "plain", mid + Vector3(0, 0, 0.1), Vector3(thick, TAU * ring * 1.22 / 26.0 + 0.012, 0.03), RED, Vector3(0, 0, rad_to_deg(turn)))
	# The dark disc of the moon, a little off the middle.
	m.batch.cylinder(m.mats["plain"], f * Vector3(-size * 0.05, 0.0, 0.08), ring * 0.86, ring * 0.86, 0.06, Color("0b0c0d"), 24, face)
	if words and pitch == 0.0:
		var name := m._wall_sign("UMBRA", f * Vector3(0, -size * 0.78, 0.05), int(size * 70.0), INK, yaw)
		name.shaded = true
		var sub := m._wall_sign("B I O S Y S T E M S", f * Vector3(0, -size * 1.08, 0.05), int(size * 26.0), Color("aab3b8"), yaw)
		sub.shaded = true

## A tall banner of red cloth hanging from a rod at `top` (local x across), the mark on it.
static func banner(m: HiveMap, top: Vector3, yaw: float, wide: float, tall: float) -> void:
	var f := _frame(top, yaw)
	m._placed(f, "steel", Vector3(0, 0.02, 0), Vector3(wide + 0.3, 0.06, 0.06), Color("2a2d30"))
	var cloth := RED.darkened(0.25)
	# The cloth in three strips that hang a little differently.
	for k in range(3):
		var x := -wide * 0.5 + wide * (k + 0.5) / 3.0
		m._placed(f, "cloth", Vector3(x, -tall * 0.5, 0.01 * (k - 1)), Vector3(wide / 3.0 + 0.005, tall, 0.02), cloth.lightened(0.04 * k))
	# Its lower end cut in a point.
	m.batch.triangle(m.mats["cloth"], f * Vector3(-wide * 0.5, -tall, 0.012), f * Vector3(wide * 0.5, -tall, 0.012), f * Vector3(0, -tall - wide * 0.35, 0.012), cloth)
	m.batch.triangle(m.mats["cloth"], f * Vector3(wide * 0.5, -tall, -0.012), f * Vector3(-wide * 0.5, -tall, -0.012), f * Vector3(0, -tall - wide * 0.35, -0.012), cloth)
	# The mark in white on it.
	var ring := wide * 0.26
	for k in range(22):
		var turn := TAU * k / 22.0
		for face in [0.02, -0.02]:
			m._placed(f, "plain", Vector3(cos(turn) * ring, -tall * 0.32 + sin(turn) * ring, face), Vector3(wide * 0.06, TAU * ring / 22.0 + 0.01, 0.005), Color("e9e4dc"), Vector3(0, 0, rad_to_deg(turn)))
	for face in [0.024, -0.024]:
		m.batch.cylinder(m.mats["plain"], f * Vector3(-wide * 0.04, -tall * 0.32, face), ring * 0.8, ring * 0.8, 0.004, Color("1a0d0d"), 20, f.basis * Basis(Vector3.RIGHT, PI / 2))

# ---------------------------------------------------------------- surveillance

## A dome camera on a wall arm: `at` on the wall's face, `out` the way the wall looks.
## Its red lamp blinks.
static func camera(m: HiveMap, at: Vector3, out: Vector3, _aim_down: float = 0.5) -> void:
	# (v0.95, round three: the modelled one, tools/blender_make_umbra_props.py "camera".)
	own_against(m, "camera", at - Vector3(0, 0.12, 0), out, {"solid": false, "far": 40.0})

## A box camera on a short arm under a ceiling, aimed down along local -z... `at` under the
## ceiling, looking towards `look`.
static func ceiling_camera(m: HiveMap, at: Vector3, look: Vector3) -> void:
	var to := (look - at)
	var yaw := atan2(to.x, to.z)
	var f := Transform3D(Basis(Vector3.UP, yaw), at)
	m._placed(f, "steel", Vector3(0, 0.0, 0), Vector3(0.14, 0.02, 0.14), Color("2a2e30"))
	m._placed(f, "steel", Vector3(0, -0.12, 0), Vector3(0.04, 0.24, 0.04), Color("2a2e30"))
	var pitch := clampf(atan2(-to.y, Vector2(to.x, to.z).length()), 0.1, 1.1)
	var head := f * Transform3D(Basis(Vector3.RIGHT, -pitch), Vector3(0, -0.26, 0))
	m._placed(head, "steel", Vector3(0, 0, 0.08), Vector3(0.13, 0.12, 0.34), Color("dfe2e2"))
	m._placed(head, "steel", Vector3(0, 0.075, 0.12), Vector3(0.17, 0.02, 0.4), Color("cfd3d3"))
	m.batch.cylinder(m.mats["plain"], head * Vector3(0, 0, 0.25), 0.045, 0.05, 0.03, Color("060708"), 12, head.basis * Basis(Vector3.RIGHT, PI / 2))
	m._led(head * Vector3(0.05, -0.04, 0.26), Vector3(0.012, 0.012, 0.012), Color("ff2020"), 6.0, 0.55)

# ---------------------------------------------------------------- the desk

## A flat monitor on its foot, seen from local +z of (at, yaw), `at` on the desk's top.
static func monitor(m: HiveMap, at: Vector3, yaw: float, wide: float = 0.6, _picture: int = 3, _tilt: float = 6.0) -> void:
	# (Round three: the modelled monitor, its foot on the desk.)
	own(m, "monitor", at, yaw, {"width": wide + 0.02, "solid": false, "far": 35.0})

## Binders standing in a row on a shelf or desk from `at` along local +x, their spines
## (with a label and a finger hole) looking along local +z.
static func binders(m: HiveMap, at: Vector3, yaw: float, _count: int = 5, _colors: Array = []) -> void:
	# (Round three: the modelled row of five binders, their spines with labels.)
	var f := _frame(at, yaw)
	own(m, "binders", f * Vector3(0.164, 0, 0), yaw, {"width": 0.42, "solid": false, "far": 30.0})

## A desk telephone.
static func phone(m: HiveMap, at: Vector3, yaw: float) -> void:
	var f := _frame(at, yaw)
	m._placed(f, "plain", Vector3(0, 0.03, 0), Vector3(0.2, 0.05, 0.18), Color("1a1c1e"), Vector3(12, 0, 0))
	m._placed(f, "plain", Vector3(-0.04, 0.07, -0.01), Vector3(0.05, 0.035, 0.2), Color("141618"))
	m._screen(f * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-70)), Vector3(0.05, 0.062, 0.02)), Vector3.ZERO, Vector2(0.06, 0.035), 2)
	for k in range(9):
		m._placed(f, "plain", Vector3(0.03 + (k % 3) * 0.022, 0.058 + 0.004 * (k / 3), 0.065 - (k / 3) * 0.022), Vector3(0.014, 0.006, 0.014), Color("6a6f73"))

## A picture in a frame on a wall: `at` on the wall's face, `out` the way the wall looks.
## `motif`: "dna", "cell", "mountain" or a colour field.
static func frame(m: HiveMap, at: Vector3, out: Vector3, wide: float, tall: float, motif: String = "dna") -> void:
	if motif == "dna":
		# (Round three: the modelled poster of the helix and the cell.)
		own_against(m, "poster", at - Vector3(0, tall * 0.5, 0), out, {"height": tall, "solid": false, "far": 40.0})
		return
	var f := Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), at)
	m._placed(f, "steel", Vector3(0, 0, 0.02), Vector3(wide + 0.08, tall + 0.08, 0.04), Color("1e2124"))
	m._placed(f, "plain", Vector3(0, 0, 0.042), Vector3(wide, tall, 0.004), Color("f1f1ee"))
	var art_w := wide * 0.8
	var art_h := tall * 0.8
	m._placed(f, "plain", Vector3(0, 0, 0.046), Vector3(art_w, art_h, 0.003), Color("0e1316"))
	match motif:
		"dna":
			var turns := 20
			for k in range(turns):
				var t := float(k) / (turns - 1)
				var y := -art_h * 0.42 + art_h * 0.84 * t
				var swing := sin(t * TAU * 1.6) * art_w * 0.3
				m._glow_box(f * Vector3(swing, y, 0.05), Vector3(0.035, 0.02, 0.004), Color("cfe8ff"), 3.0, f.basis)
				m._glow_box(f * Vector3(-swing, y, 0.05), Vector3(0.035, 0.02, 0.004), Color("ff4a4a"), 3.0, f.basis)
				if k % 2 == 0:
					m._placed(f, "plain", Vector3(0, y, 0.049), Vector3(absf(swing) * 2.0, 0.006, 0.002), Color("6a7a86"))
		"cell":
			m.batch.ellipsoid(m.mats[m.glow_key], f * Vector3(0, -art_h * 0.15, 0.05), Vector3(art_w * 0.3, art_w * 0.28, 0.006), Color(0.62, 0.12, 0.12), f.basis, 14, 4)
			for k in range(9):
				var turn := TAU * k / 9.0
				m._placed(f, "plain", Vector3(cos(turn) * art_w * 0.36, -art_h * 0.15 + sin(turn) * art_w * 0.34, 0.051), Vector3(0.05, 0.012, 0.002), Color("8a2a2a"), Vector3(0, 0, rad_to_deg(turn)))
		"mountain":
			m._placed(f, "plain", Vector3(0, art_h * 0.15, 0.048), Vector3(art_w, art_h * 0.7, 0.002), Color("6c93b8"))
			m.batch.triangle(m.mats["plain"], f * Vector3(-art_w * 0.45, -art_h * 0.1, 0.05), f * Vector3(art_w * 0.1, -art_h * 0.1, 0.05), f * Vector3(-art_w * 0.12, art_h * 0.3, 0.05), Color("dfe6ea"))
			m.batch.triangle(m.mats["plain"], f * Vector3(-art_w * 0.1, -art_h * 0.1, 0.05), f * Vector3(art_w * 0.48, -art_h * 0.1, 0.05), f * Vector3(art_w * 0.22, art_h * 0.18, 0.05), Color("9fb0ba"))
			m._placed(f, "plain", Vector3(0, -art_h * 0.28, 0.05), Vector3(art_w, art_h * 0.36, 0.002), Color("2e5a32"))
		_:
			m._placed(f, "plain", Vector3(0, 0, 0.048), Vector3(art_w * 0.9, art_h * 0.9, 0.002), Color(motif) if Color.html_is_valid(motif) else Color("44505a"))

# ---------------------------------------------------------------- the way in

## A turnstile gate of steel: a post with a lit arrow on top and two glass flaps. Solid
## only at its post (the flaps stand open: nobody has to pass a card any more).
static func turnstile(m: HiveMap, at: Vector3, yaw: float, open: bool = true) -> void:
	var f := _frame(at, yaw)
	m.batch.cylinder(m.mats["steel"], at, 0.2, 0.2, 1.02, Color("c3c8cb"), 16)
	m.batch.cylinder(m.mats["steel"], at + Vector3(0, 1.02, 0), 0.21, 0.2, 0.03, Color("8a9095"), 16)
	m._placed(f, "plain", Vector3(0, 1.05, 0.0), Vector3(0.24, 0.012, 0.3), Color("111315"))
	_glow(m, f, Vector3(0, 1.06, 0.06), Vector3(0.05, 0.004, 0.1), Color("3dff6a"), 5.0)
	_glow(m, f, Vector3(-0.04, 1.06, 0.1), Vector3(0.03, 0.004, 0.06), Color("3dff6a"), 5.0)
	_glow(m, f, Vector3(0.04, 1.06, 0.1), Vector3(0.03, 0.004, 0.06), Color("3dff6a"), 5.0)
	# The card reader on its face, a green light on its side.
	m._placed(f, "plain", Vector3(0.0, 0.88, 0.2), Vector3(0.12, 0.16, 0.02), Color("15181a"))
	m._led(f * Vector3(0.0, 0.94, 0.212), Vector3(0.05, 0.012, 0.004), Color("3dff6a"), 5.0, 0.0)
	_glow(m, f, Vector3(0.205, 0.55, 0.0), Vector3(0.006, 0.7, 0.04), Color("3dff6a"), 3.0)
	var swing := 80.0 if open else 0.0
	for side in [-1.0, 1.0]:
		var hinge := f * Transform3D(Basis(Vector3.UP, deg_to_rad(side * swing)), Vector3(side * 0.21, 0.75, 0.0))
		m.batch.box(m.mats["glass"], hinge * Vector3(side * 0.3, 0, 0), Vector3(0.6, 0.55, 0.02), Color.WHITE, hinge.basis)
		m._placed(hinge, "steel", Vector3(side * 0.6, 0, 0), Vector3(0.03, 0.57, 0.03), Color("aab0b4"))
	m._round_solid(at, 0.22, 1.05)

## A board with ways on it: a dark plate (`wide` x `tall`, its middle at `at`, on the face of
## a wall that looks `out`), a red stroke, a title and rows with arrows.
static func way_board(m: HiveMap, at: Vector3, out: Vector3, wide: float, tall: float, title: String, rows: Array) -> void:
	var yaw := atan2(out.x, out.z)
	var f := Transform3D(Basis(Vector3.UP, yaw), at)
	m._placed(f, "plate", Vector3(0, 0, 0.04), Vector3(wide, tall, 0.08), Color("1d2124"))
	m._placed(f, "steel", Vector3(0, tall * 0.5 - 0.02, 0.082), Vector3(wide, 0.03, 0.006), Color("6a7075"))
	m._glow_box(f * Vector3(-wide * 0.42, 0.05, 0.085), Vector3(0.05, tall * 0.7, 0.006), RED, 5.5, f.basis * Basis(Vector3.BACK, -0.35))
	var head := m._wall_sign(title, f * Vector3(-wide * 0.33, tall * 0.5 - 0.3, 0.09), 70, INK, yaw)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.position = f * Vector3(-wide * 0.36, tall * 0.5 - 0.3, 0.09)
	head.shaded = false
	var gap := (tall - 0.7) / maxf(1.0, rows.size())
	for k in range(rows.size()):
		var y := tall * 0.5 - 0.75 - gap * (k + 0.2)
		var label := m._wall_sign(str(rows[k]), f * Vector3(-wide * 0.33, y, 0.09), 44, Color("d8dee2"), yaw)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.position = f * Vector3(-wide * 0.33, y, 0.09)
		label.shaded = false
		# The arrow: a shaft and a head.
		m._placed(f, "plain", Vector3(wide * 0.4, y, 0.086), Vector3(0.22, 0.025, 0.004), Color("d8dee2"))
		m._placed(f, "plain", Vector3(wide * 0.47, y + 0.035, 0.086), Vector3(0.09, 0.022, 0.004), Color("d8dee2"), Vector3(0, 0, -40))
		m._placed(f, "plain", Vector3(wide * 0.47, y - 0.035, 0.086), Vector3(0.09, 0.022, 0.004), Color("d8dee2"), Vector3(0, 0, 40))
		if k < rows.size() - 1:
			m._placed(f, "plain", Vector3(0, y - gap * 0.5, 0.085), Vector3(wide * 0.8, 0.008, 0.004), Color("4a5257"))
	m._light(f * Vector3(0, 0, 0.9), Color("dfe8ff"), 0.5, 3.5, false, 0.0, 0.3, HiveCore.LAMP_FADE)

## The red sign of biological danger on a wall (lit).
static func biohazard(m: HiveMap, at: Vector3, out: Vector3, size: float = 0.9) -> void:
	var yaw := atan2(out.x, out.z)
	var f := Transform3D(Basis(Vector3.UP, yaw), at)
	m._placed(f, "plate", Vector3(0, 0, 0.03), Vector3(size, size * 1.25, 0.06), Color("120707"))
	for edge in [-1.0, 1.0]:
		m._glow_box(f * Vector3(0, edge * (size * 0.62 - 0.02), 0.065), Vector3(size - 0.04, 0.025, 0.006), RED, 5.0, f.basis)
		m._glow_box(f * Vector3(edge * (size * 0.5 - 0.02), 0, 0.065), Vector3(0.025, size * 1.25 - 0.04, 0.006), RED, 5.0, f.basis)
	# Three crescents round a ring.
	for k in range(3):
		var turn := PI / 2 + TAU * k / 3.0
		var c := Vector3(cos(turn), sin(turn), 0) * size * 0.14 + Vector3(0, size * 0.12, 0.066)
		for j in range(10):
			var a := turn + PI + (j / 9.0 - 0.5) * PI * 1.4
			m._glow_box(f * (c + Vector3(cos(a), sin(a), 0) * size * 0.12), Vector3(size * 0.05, size * 0.04, 0.004), RED, 6.0, f.basis * Basis(Vector3.BACK, a))
	var words := m._wall_sign("BIOGEFAHR", f * Vector3(0, -size * 0.32, 0.07), int(size * 50), RED.lightened(0.2), yaw)
	words.shaded = false
	var more := m._wall_sign("ZUTRITT NUR MIT FREIGABE", f * Vector3(0, -size * 0.45, 0.07), int(size * 22), RED.lightened(0.2), yaw)
	more.shaded = false
	m._light(f * Vector3(0, 0, 0.6), RED, 0.6, 3.0, false, 0.0, 0.5, HiveCore.LAMP_FADE)

## A big ring of light under a ceiling (`centre` its middle, `radius`), with a ring of
## steel inside it and a few lamps that carry its light down.
static func ring_lamp(m: HiveMap, centre: Vector3, radius: float, lamps: int = 3, energy: float = 1.6, reach: float = 14.0) -> void:
	var pieces := 40
	for k in range(pieces):
		var turn := TAU * (k + 0.5) / pieces
		var at := centre + Vector3(cos(turn), 0, sin(turn)) * radius
		var long := TAU * radius / pieces + 0.02
		var basis := Basis(Vector3.UP, -turn)
		m.batch.box(m.mats["steel"], at + Vector3(0, 0.12, 0), Vector3(0.5, 0.22, long), Color("2c3034"), basis)
		m._glow_box(at - Vector3(0, 0.02, 0), Vector3(0.34, 0.05, long), Color("f2f6ff"), 7.0, basis)
		var inner := centre + Vector3(cos(turn), 0, sin(turn)) * (radius * 0.62)
		m.batch.box(m.mats["steel"], inner + Vector3(0, 0.28, 0), Vector3(0.28, 0.34, TAU * radius * 0.62 / pieces + 0.02), Color("a8afb4"), basis)
		m._glow_box(inner + Vector3(0, 0.1, 0), Vector3(0.12, 0.03, TAU * radius * 0.62 / pieces + 0.02), Color("e9f0ff"), 5.0, basis)
	for k in range(lamps):
		var turn := TAU * k / lamps
		m._light(centre + Vector3(cos(turn), -0.6, sin(turn)) * Vector3(radius * 0.8, 1.0, radius * 0.8), Color("eef3ff"), energy, reach, false, 0.0, 0.6, HiveCore.LAMP_FADE + 10.0)

## A hexagon laid into a polished floor: dark stone in a dark outline, three smaller
## hexagons in its middle (the floor of the lobby and the hub).
static func hex_floor(m: HiveMap, centre: Vector3, radius: float) -> void:
	var y := centre.y + 0.006
	for k in range(6):
		var a := TAU * k / 6.0 + PI / 6.0
		var b := TAU * (k + 1) / 6.0 + PI / 6.0
		var p0 := centre + Vector3(cos(a), 0, sin(a)) * radius
		var p1 := centre + Vector3(cos(b), 0, sin(b)) * radius
		var mid := (p0 + p1) * 0.5
		m.batch.box(m.mats["plain"], Vector3(mid.x, y, mid.z), Vector3(p0.distance_to(p1) + 0.12, 0.004, 0.16), Color("1a1c1e"), Basis(Vector3.UP, -atan2(p1.z - p0.z, p1.x - p0.x)))
	for k in range(3):
		var turn := TAU * k / 3.0 + PI / 2
		var c := centre + Vector3(cos(turn), 0, sin(turn)) * radius * 0.26
		m.batch.cylinder(m.mats["gloss"], Vector3(c.x, y - 0.002, c.z), radius * 0.24, radius * 0.24, 0.006, Color("2a2d30"), 6, Basis(Vector3.UP, PI / 6))

# ---------------------------------------------------------------- the false windows

## A picture of a landscape for the windows that are none: a picture of the game's own if
## there is one (LANDSCAPES/<name>.jpg or .png), else one painted here: sky, mountains,
## forest and a lake or a river.
static func landscape(m: HiveMap, name: String) -> Texture2D:
	var key := "umbra_land_" + name
	if m.mats.has(key):
		return m.mats[key]
	for ext in [".jpg", ".png", ".webp"]:
		var path: String = LANDSCAPES + name + str(ext)
		if ResourceLoader.exists(path):
			m.mats[key] = load(path)
			return m.mats[key]
	var picture := _painted(name)
	m.mats[key] = ImageTexture.create_from_image(picture)
	return m.mats[key]

static func _painted(name: String) -> Image:
	var w := 512
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	var jungle := name.begins_with("jungle")
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.012
	var sky_top := Color("4f8fd8") if not jungle else Color("8fc4d8")
	var sky_low := Color("cfe6f7") if not jungle else Color("e6f1df")
	var ridge := PackedFloat32Array()
	var ridge2 := PackedFloat32Array()
	for x in range(w):
		ridge.append(h * (0.36 + 0.16 * noise.get_noise_1d(x * 0.9) + 0.1 * absf(sin(x * 0.013 + 1.3))))
		ridge2.append(h * (0.5 + 0.08 * noise.get_noise_1d(x * 2.3 + 400.0)))
	for y in range(h):
		for x in range(w):
			var t := float(y) / h
			var c := sky_top.lerp(sky_low, clampf(t * 1.6, 0.0, 1.0))
			# Clouds.
			var cloud := noise.get_noise_2d(x * 1.4, y * 4.0)
			if cloud > 0.25 and t < 0.4:
				c = c.lerp(Color(0.97, 0.98, 1.0), clampf((cloud - 0.25) * 3.0, 0.0, 0.8))
			if not jungle and y > ridge[x]:
				# Far mountains, snow on top.
				var depth := (y - ridge[x]) / (h * 0.25)
				c = Color("8b9bb0").lerp(Color("5d6f84"), clampf(depth, 0.0, 1.0))
				if depth < 0.12 + 0.08 * noise.get_noise_1d(x * 3.0):
					c = Color("eef3f7")
			if y > ridge2[x]:
				# The forest: dark green, lighter at its top.
				var d := (y - ridge2[x]) / (h * 0.2)
				c = Color("3f7a3a" if jungle else "2f5d33").lerp(Color("163a1c"), clampf(d, 0.0, 1.0))
				if jungle and noise.get_noise_2d(x * 6.0, y * 6.0) > 0.2:
					c = c.lightened(0.2)
			if t > 0.74:
				# Water, with the sky in it.
				var m_t := (t - 0.74) / 0.26
				c = Color("3d6f8c").lerp(Color("23465a"), m_t)
				if (x + y * 3) % 23 == 0:
					c = c.lightened(0.25)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return img

## A window that is a picture: a deep frame (`wide` x `tall`, its middle at `at`) on the
## face of a wall that looks `out`, mullions across it, a lit landscape behind a pane, and
## a little of its daylight in the room. Nothing goes through it.
static func fake_window(m: HiveMap, at: Vector3, out: Vector3, wide: float, tall: float, picture: String, mullions: int = 3, light: bool = true) -> void:
	var yaw := atan2(out.x, out.z)
	var f := Transform3D(Basis(Vector3.UP, yaw), at)
	var key := "umbra_window_" + picture
	var look: StandardMaterial3D = _mat(m, key, func() -> Material:
		var made := StandardMaterial3D.new()
		made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		made.albedo_texture = landscape(m, picture)
		made.albedo_color = Color(1.0, 1.0, 1.0)
		made.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return made)
	# The picture, a hand behind the pane, set back into the wall's face.
	var quad := QuadMesh.new()
	quad.size = Vector2(wide, tall)
	var shown := MeshInstance3D.new()
	shown.mesh = quad
	shown.material_override = look
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# (In front of the panels the wall is dressed with, which stand 4 cm out of its face.)
	shown.transform = Transform3D(f.basis, f * Vector3(0, 0, 0.065))
	shown.name = "FakeWindow"
	m.add_child(shown)
	# The frame: deep jambs, a sill, a head, and mullions across.
	var depth := 0.34
	var trim := Color("1b1f22")
	m._placed(f, "steel", Vector3(0, tall * 0.5 + 0.09, depth * 0.5), Vector3(wide + 0.36, 0.18, depth), trim)
	m._placed(f, "steel", Vector3(0, -tall * 0.5 - 0.09, depth * 0.5), Vector3(wide + 0.36, 0.18, depth), trim)
	m._placed(f, "steel", Vector3(0, -tall * 0.5 - 0.02, depth + 0.06), Vector3(wide + 0.3, 0.05, 0.14), Color("3a4044"))
	for edge in [-1.0, 1.0]:
		m._placed(f, "steel", Vector3(edge * (wide * 0.5 + 0.09), 0, depth * 0.5), Vector3(0.18, tall + 0.36, depth), trim)
	for k in range(1, mullions + 1):
		var x := -wide * 0.5 + wide * k / (mullions + 1)
		m._placed(f, "steel", Vector3(x, 0, 0.14), Vector3(0.09, tall, 0.14), trim)
	if mullions > 0:
		m._placed(f, "steel", Vector3(0, tall * 0.18, 0.14), Vector3(wide, 0.06, 0.1), trim)
	# The pane: glass over it all that the lamps of the room shine in.
	m.batch.box(m.mats["glass"], f * Vector3(0, 0, 0.2), Vector3(wide, tall, 0.01), Color.WHITE, f.basis)
	if light:
		var daylight := Color("dbeaff")
		var lamp := m._light(f * Vector3(0, tall * 0.1, 2.2), daylight, 1.1, maxf(6.0, wide * 0.9), false, 0.0, 0.25, HiveCore.LAMP_FADE + 10.0)
		lamp.light_specular = 0.25

# ---------------------------------------------------------------- water and glass

## The water of an aquarium: blue, lit from above, see-through (made once per height).
static func _aqua(m: HiveMap, low: float, tall: float, tint: Color) -> Material:
	return _mat(m, "umbra_aqua_%.2f_%.2f_%s" % [low, tall, tint.to_html()], func() -> Material:
		var made := (m.mats["fluid"] as ShaderMaterial).duplicate() as ShaderMaterial
		made.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
		made.set_shader_parameter("low", low)
		made.set_shader_parameter("tall", tall)
		made.set_shader_parameter("power", 0.75)
		made.set_shader_parameter("thin", 0.35)
		return made)

## An aquarium let into a wall: its front glass on the wall's face (its middle at `at`, the
## wall looks `out`), `wide` x `tall`, `deep` back into the wall. Water, sand, stones,
## plants that sway in the current, bubbles that rise, light from above. (Fish later.)
static func aquarium(m: HiveMap, at: Vector3, out: Vector3, wide: float, tall: float, deep: float = 1.4, tint: Color = Color(0.1, 0.55, 0.75)) -> void:
	var yaw := atan2(out.x, out.z)
	var f := Transform3D(Basis(Vector3.UP, yaw), at)
	var low := at.y - tall * 0.5
	# The box behind the glass: a dark back, its sides and lid, sand on its floor.
	m._placed(f, "plain", Vector3(0, 0, -deep), Vector3(wide, tall, 0.04), Color("06202a"))
	for edge in [-1.0, 1.0]:
		m._placed(f, "plain", Vector3(edge * wide * 0.5, 0, -deep * 0.5), Vector3(0.04, tall, deep), Color("082a36"))
	m._placed(f, "steel", Vector3(0, tall * 0.5 + 0.02, -deep * 0.5), Vector3(wide, 0.04, deep), Color("1e2225"))
	m._placed(f, "steel", Vector3(0, -tall * 0.5 - 0.02, -deep * 0.5), Vector3(wide, 0.04, deep), Color("1e2225"))
	# Nobody walks or climbs into it.
	m._solid(f * Vector3(0, 0, -deep * 0.5), Vector3(wide, tall, deep) if absf(out.z) > 0.5 else Vector3(deep, tall, wide))
	m._placed(f, "plain", Vector3(0, -tall * 0.5 + 0.12, -deep * 0.5), Vector3(wide, 0.24, deep), Color("bfae86"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at)
	for k in range(int(wide * 1.2)):
		var x := rng.randf_range(-wide * 0.45, wide * 0.45)
		var z := -rng.randf_range(0.3, deep - 0.25)
		var r := rng.randf_range(0.12, 0.38)
		m.batch.ellipsoid(m.mats["beton"], f * Vector3(x, -tall * 0.5 + 0.2 + r * 0.4, z), Vector3(r, r * 0.65, r * 0.8), Color(0.42, 0.4, 0.36).darkened(rng.randf() * 0.3), f.basis * Basis(Vector3.UP, rng.randf() * TAU), 8, 5)
	# Plants: ribbons of green that rise from the sand.
	for k in range(int(wide * 2.2)):
		var x := rng.randf_range(-wide * 0.47, wide * 0.47)
		var z := -rng.randf_range(0.2, deep - 0.15)
		var high := rng.randf_range(0.4, tall * 0.85)
		var lean := rng.randf_range(-12.0, 12.0)
		var tint_plant := Color("2f8a3a").lerp(Color("7fbf3a"), rng.randf())
		m._placed(f, "plain", Vector3(x, -tall * 0.5 + 0.24 + high * 0.5, z), Vector3(rng.randf_range(0.06, 0.16), high, 0.012), tint_plant, Vector3(0, rng.randf() * 180.0, lean))
		m._placed(f, "plain", Vector3(x + 0.04, -tall * 0.5 + 0.24 + high * 0.35, z + 0.03), Vector3(0.04, high * 0.7, 0.012), tint_plant.darkened(0.2), Vector3(0, rng.randf() * 180.0, -lean))
	# Bushes of weed and a few corals on the sand.
	for k in range(int(wide * 0.9)):
		var bush := Vector3(rng.randf_range(-wide * 0.46, wide * 0.46), -tall * 0.5 + 0.3, -rng.randf_range(0.25, deep - 0.2))
		var size := rng.randf_range(0.15, 0.4)
		var tint_bush := Color("2f7a3a").lerp(Color("9fd04a"), rng.randf()) if rng.randf() < 0.7 else Color("d8705a").lerp(Color("e8a0c0"), rng.randf())
		m.batch.ellipsoid(m.mats["cloth"], f * bush, Vector3(size, size * 0.8, size), tint_bush, f.basis, 7, 5)
	# The water, the bubbles, the glass.
	m.batch.box(_aqua(m, low, tall, tint), f * Vector3(0, -0.04, -deep * 0.5), Vector3(wide - 0.04, tall - 0.08, deep - 0.06), Color.WHITE, f.basis)
	for k in range(maxi(1, int(wide / 1.6))):
		var x := -wide * 0.5 + wide * (k + 0.5) / maxi(1, int(wide / 1.6))
		m.batch.cylinder(m.mats["bubbles"], f * Vector3(x, -tall * 0.5 + 0.24, -deep * 0.4), 0.12, 0.12, tall - 0.3, Color.WHITE, 10, f.basis, false)
	m.batch.box(m.mats["glass"], f * Vector3(0, 0, 0.0), Vector3(wide, tall, 0.03), Color.WHITE, f.basis)
	# The frame round it, a strip of light over the water, and the light it throws.
	var trim := Color("1e2225")
	m._placed(f, "steel", Vector3(0, tall * 0.5 + 0.08, -0.05), Vector3(wide + 0.3, 0.16, 0.2), trim)
	m._placed(f, "steel", Vector3(0, -tall * 0.5 - 0.08, -0.05), Vector3(wide + 0.3, 0.16, 0.2), trim)
	for edge in [-1.0, 1.0]:
		m._placed(f, "steel", Vector3(edge * (wide * 0.5 + 0.08), 0, -0.05), Vector3(0.16, tall + 0.3, 0.2), trim)
	m._glow_box(f * Vector3(0, tall * 0.5 - 0.06, -deep * 0.5), Vector3(wide - 0.1, 0.03, deep * 0.5), Color("bff2ff"), 6.0, f.basis)
	m._light(f * Vector3(0, 0, 0.9), Color("5fd0ff"), 1.0, maxf(4.0, wide * 0.7), false, 0.0, 0.6, HiveCore.LAMP_FADE)

## A round aquarium from floor to ceiling (a column of water), `base` its middle on the floor.
static func column_aquarium(m: HiveMap, base: Vector3, radius: float, tall: float) -> void:
	m.batch.cylinder(m.mats["steel"], base, radius + 0.18, radius + 0.18, 0.5, Color("23272a"), 28)
	m.batch.cylinder(m.mats["steel"], base + Vector3(0, tall - 0.4, 0), radius + 0.18, radius + 0.18, 0.4, Color("23272a"), 28)
	m._glow_box(base + Vector3(0, 0.52, 0), Vector3(radius * 1.2, 0.02, radius * 1.2), Color("bff2ff"), 3.0)
	m.batch.cylinder(m.mats["beton"], base + Vector3(0, 0.5, 0), radius - 0.05, radius - 0.05, 0.25, Color("bfae86"), 24)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(base)
	for k in range(14):
		var turn := rng.randf() * TAU
		var r := rng.randf_range(0.0, radius - 0.25)
		var high := rng.randf_range(0.6, tall * 0.7)
		m._part("plain", base + Vector3(cos(turn) * r, 0.75 + high * 0.5, sin(turn) * r), Vector3(0.05, high, 0.012), Color("2f8a3a").lerp(Color("8fcf4a"), rng.randf()), Vector3(rng.randf_range(-10, 10), rng.randf() * 180.0, rng.randf_range(-10, 10)))
	m.batch.cylinder(_aqua(m, base.y + 0.5, tall - 0.9, Color(0.12, 0.6, 0.8)), base + Vector3(0, 0.5, 0), radius - 0.03, radius - 0.03, tall - 0.9, Color.WHITE, 24)
	m.batch.cylinder(m.mats["bubbles"], base + Vector3(0, 0.75, 0), radius * 0.5, radius * 0.5, tall - 1.2, Color.WHITE, 14, Basis.IDENTITY, false)
	m.batch.cylinder(m.mats["glass"], base + Vector3(0, 0.5, 0), radius, radius, tall - 0.9, Color.WHITE, 28, Basis.IDENTITY, false)
	m._light(base + Vector3(0, tall * 0.55, 0), Color("5fd0ff"), 1.4, radius * 4.0 + 3.0, false, 0.0, 0.7, HiveCore.LAMP_FADE)
	m._round_solid(base, radius + 0.18, tall)

## A specimen tank: a glass column on a steel foot, green fluid, bubbles, one of the
## infected adrift in it (LabSpecimen), its cap with hoses, a screen on its foot. Solid.
static func specimen_tank(m: HiveMap, base: Vector3, yaw: float, kind: String = "normalzombie", pose: String = "adrift", radius: float = 0.75, tall: float = 2.8) -> void:
	var f := _frame(base, yaw)
	m.batch.cylinder(m.mats["steel"], base, radius + 0.22, radius + 0.25, 0.5, Color("2a2f33"), 24)
	m.batch.cylinder(m.mats["steel"], base + Vector3(0, 0.5, 0), radius + 0.12, radius + 0.12, 0.06, Color("8d959a"), 24)
	m.batch.cylinder(m.mats["steel"], base + Vector3(0, tall + 0.5, 0), radius + 0.15, radius + 0.1, 0.35, Color("2a2f33"), 24)
	m.batch.cylinder(m.mats["steel"], base + Vector3(0, tall + 0.85, 0), radius * 0.5, radius * 0.3, 0.25, Color("3a4044"), 16)
	for k in range(4):
		var turn := TAU * k / 4.0 + PI / 4
		var foot := base + Vector3(cos(turn), 0, sin(turn)) * (radius + 0.06)
		m._pipe(foot + Vector3(0, 0.5, 0), foot + Vector3(0, tall + 0.5, 0), 0.03, Color("4a5155"), 6, "steel")
	var fluid := _mat(m, "umbra_specimen_%.2f_%.2f" % [base.y, tall], func() -> Material:
		var made := (m.mats["fluid"] as ShaderMaterial).duplicate() as ShaderMaterial
		made.set_shader_parameter("low", base.y + 0.56)
		made.set_shader_parameter("tall", tall - 0.06)
		return made)
	m.batch.cylinder(fluid, base + Vector3(0, 0.56, 0), radius - 0.03, radius - 0.03, tall - 0.06, Color.WHITE, 24)
	m.batch.cylinder(m.mats["bubbles"], base + Vector3(0, 0.56, 0), radius * 0.62, radius * 0.62, tall - 0.06, Color.WHITE, 16, Basis.IDENTITY, false)
	m.batch.cylinder(m.mats["glass"], base + Vector3(0, 0.56, 0), radius, radius, tall - 0.06, Color.WHITE, 28, Basis.IDENTITY, false)
	m._glow_box(base + Vector3(0, 0.58, 0), Vector3(radius * 1.3, 0.02, radius * 1.3), Color(0.4, 1.0, 0.55), 4.0)
	m._screen(f, Vector3(0, 0.28, radius + 0.24), Vector2(0.34, 0.2), 6)
	m._led(f * Vector3(0.24, 0.28, radius + 0.25), Vector3(0.03, 0.03, 0.01), Color("52ff7a"), 5.0, 0.6)
	m._hose(f * Vector3(0.2, tall + 0.9, 0.1), f * Vector3(0.6, tall + 3.0, -0.6), 0.04, Color("101413"), 0.3)
	m._hose(f * Vector3(-0.2, tall + 0.9, -0.1), f * Vector3(-0.5, tall + 3.0, -0.8), 0.03, Color("1c2a22"), 0.4)
	m._light(base + Vector3(0, 1.6, 0) + f.basis * Vector3(0, 0, radius + 0.6), Color(0.42, 1.0, 0.5), 1.2, 4.5, false, 0.06, 0.9, HiveCore.LAMP_FADE)
	if not Engine.is_editor_hint():
		var body := LabSpecimen.create(kind, pose, radius - 0.08, tall - 0.1, 0.8, base.x * 1.7 + base.z)
		body.position = base + Vector3(0, 0.56, 0)
		body.rotation.y = yaw
		m.add_child(body)
	m._round_solid(base, radius + 0.25, tall + 1.1)

## Greenhouse: a long glass house with a steel frame and a pitched roof on a floor
## (`rect` in world x/z, `floor_y` its floor), rows of planting tables with plants under
## grow lights inside, doorways at the ends (`doors`: sides that have one, HiveCore sides).
## The glass is solid where there is no doorway.
static func greenhouse(m: HiveMap, rect: Rect2, floor_y: float, tall: float, doors: Array = []) -> void:
	var steel := Color("e1e4e4")
	var x0 := rect.position.x
	var x1 := rect.end.x
	var z0 := rect.position.y
	var z1 := rect.end.y
	var along_x := rect.size.x >= rect.size.y
	var ridge := tall + 1.1
	# Posts every 2 m along both long sides, and the ridge.
	var long := rect.size.x if along_x else rect.size.y
	var bays := maxi(2, roundi(long / 2.0))
	for k in range(bays + 1):
		var t := float(k) / bays
		for edge in [0.0, 1.0]:
			var at := Vector3(lerpf(x0, x1, t), floor_y, lerpf(z0, z1, edge)) if along_x else Vector3(lerpf(x0, x1, edge), floor_y, lerpf(z0, z1, t))
			m._part("steel", at + Vector3(0, tall * 0.5, 0), Vector3(0.07, tall, 0.07), steel)
		# The rafters up to the ridge.
		var a := Vector3(lerpf(x0, x1, t), floor_y + tall, z0) if along_x else Vector3(x0, floor_y + tall, lerpf(z0, z1, t))
		var b := Vector3(lerpf(x0, x1, t), floor_y + tall, z1) if along_x else Vector3(x1, floor_y + tall, lerpf(z0, z1, t))
		var top := (a + b) * 0.5 + Vector3(0, ridge - tall, 0)
		m._pipe(a, top, 0.035, steel, 5, "steel")
		m._pipe(b, top, 0.035, steel, 5, "steel")
	# The glass: walls between the posts, the two roof planes, the gable ends.
	var glass: Material = m.mats["glass"]
	var gaps: Dictionary = {}
	for side in doors:
		gaps[int(side)] = true
	var walls := [[HiveCore.NORTH, Vector3(x0, 0, z0), Vector3(x1, 0, z0)], [HiveCore.SOUTH, Vector3(x0, 0, z1), Vector3(x1, 0, z1)], [HiveCore.WEST, Vector3(x0, 0, z0), Vector3(x0, 0, z1)], [HiveCore.EAST, Vector3(x1, 0, z0), Vector3(x1, 0, z1)]]
	for wall: Array in walls:
		var side := int(wall[0])
		var a: Vector3 = wall[1]
		var b: Vector3 = wall[2]
		var mid := (a + b) * 0.5
		var span := a.distance_to(b)
		var turn := Basis(Vector3.UP, 0.0 if side == HiveCore.NORTH or side == HiveCore.SOUTH else PI / 2)
		if gaps.has(side):
			# A doorway 2 m wide in its middle.
			var dir := (b - a).normalized()
			for piece: Array in [[a, mid - dir * 1.0], [mid + dir * 1.0, b]]:
				var pa: Vector3 = piece[0]
				var pb: Vector3 = piece[1]
				var pm := (pa + pb) * 0.5
				m.batch.box(glass, Vector3(pm.x, floor_y + tall * 0.5, pm.z), Vector3(pa.distance_to(pb), tall, 0.02), Color.WHITE, turn)
				m._solid(Vector3(pm.x, floor_y + tall * 0.5, pm.z), Vector3(pa.distance_to(pb), tall, 0.1) if side == HiveCore.NORTH or side == HiveCore.SOUTH else Vector3(0.1, tall, pa.distance_to(pb)))
			m.batch.box(glass, Vector3(mid.x, floor_y + 2.4 + (tall - 2.4) * 0.5, mid.z), Vector3(2.0, tall - 2.4, 0.02), Color.WHITE, turn)
			m._part("steel", Vector3(mid.x, floor_y + 2.4, mid.z), Vector3(2.0, 0.08, 0.08) if side == HiveCore.NORTH or side == HiveCore.SOUTH else Vector3(0.08, 0.08, 2.0), steel)
		else:
			m.batch.box(glass, Vector3(mid.x, floor_y + tall * 0.5, mid.z), Vector3(span, tall, 0.02), Color.WHITE, turn)
			m._solid(Vector3(mid.x, floor_y + tall * 0.5, mid.z), Vector3(span, tall, 0.1) if side == HiveCore.NORTH or side == HiveCore.SOUTH else Vector3(0.1, tall, span))
	if along_x:
		for edge in [-1.0, 1.0]:
			var half := rect.size.y * 0.5
			var c := Vector3((x0 + x1) * 0.5, floor_y + tall + (ridge - tall) * 0.5, (z0 + z1) * 0.5 + edge * half * 0.5)
			var slope := atan2(ridge - tall, half)
			m.batch.box(glass, c, Vector3(rect.size.x, 0.02, sqrt(half * half + (ridge - tall) * (ridge - tall))), Color.WHITE, Basis(Vector3.RIGHT, edge * slope))
		m._pipe(Vector3(x0, floor_y + ridge, (z0 + z1) * 0.5), Vector3(x1, floor_y + ridge, (z0 + z1) * 0.5), 0.05, steel, 6, "steel")
	else:
		for edge in [-1.0, 1.0]:
			var half := rect.size.x * 0.5
			var c := Vector3((x0 + x1) * 0.5 + edge * half * 0.5, floor_y + tall + (ridge - tall) * 0.5, (z0 + z1) * 0.5)
			var slope := atan2(ridge - tall, half)
			m.batch.box(glass, c, Vector3(sqrt(half * half + (ridge - tall) * (ridge - tall)), 0.02, rect.size.y), Color.WHITE, Basis(Vector3.BACK, -edge * slope))
		m._pipe(Vector3((x0 + x1) * 0.5, floor_y + ridge, z0), Vector3((x0 + x1) * 0.5, floor_y + ridge, z1), 0.05, steel, 6, "steel")
	# Inside: planting tables along the long sides with plants, a path between them, grow
	# lights hung over them that glow pink-white.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(rect.position)
	var inner := rect.grow(-0.35)
	for edge in [0.0, 1.0]:
		var table: Rect2
		if along_x:
			table = Rect2(inner.position.x + 0.6, inner.position.y + (0.0 if edge == 0.0 else inner.size.y - 1.0), inner.size.x - 1.2, 1.0)
		else:
			table = Rect2(inner.position.x + (0.0 if edge == 0.0 else inner.size.x - 1.0), inner.position.y + 0.6, 1.0, inner.size.y - 1.2)
		var c := table.get_center()
		m._part("steel", Vector3(c.x, floor_y + 0.78, c.y), Vector3(table.size.x, 0.06, table.size.y), Color("8f979b"))
		m._part("plain", Vector3(c.x, floor_y + 0.86, c.y), Vector3(table.size.x - 0.06, 0.1, table.size.y - 0.06), Color("3b2a1d"))
		m._solid(Vector3(c.x, floor_y + 0.45, c.y), Vector3(table.size.x, 0.9, table.size.y))
		var count := int((table.size.x if along_x else table.size.y) / 0.45)
		for k in range(count):
			var t := (k + 0.5) / count
			var at := Vector3(lerpf(table.position.x, table.end.x, t) if along_x else c.x, floor_y + 0.92, c.y if along_x else lerpf(table.position.y, table.end.y, t))
			var size := rng.randf_range(0.18, 0.34)
			var green := Color("2e7d32").lerp(Color("9ccc65"), rng.randf())
			m.batch.ellipsoid(m.mats["cloth"], at + Vector3(0, size * 0.7, 0), Vector3(size, size * 1.1, size), green, Basis(Vector3.UP, rng.randf() * TAU), 7, 5)
			if rng.randf() < 0.3:
				m.batch.ellipsoid(m.mats["cloth"], at + Vector3(rng.randf_range(-0.1, 0.1), size * 1.6, rng.randf_range(-0.1, 0.1)), Vector3(size * 0.6, size * 0.8, size * 0.6), green.lightened(0.15), Basis.IDENTITY, 6, 4)
		# The grow light over the table.
		var lamp_at := Vector3(c.x, floor_y + tall - 0.4, c.y)
		m._part("steel", lamp_at + Vector3(0, 0.05, 0), Vector3(table.size.x - 0.4, 0.06, 0.25) if along_x else Vector3(0.25, 0.06, table.size.y - 0.4), Color("2a2d30"))
		m._glow_box(lamp_at, Vector3(table.size.x - 0.5, 0.02, 0.16) if along_x else Vector3(0.16, 0.02, table.size.y - 0.5), Color("ff9ee8"), 5.5)
	var mid := rect.get_center()
	m._light(Vector3(mid.x, floor_y + tall - 0.6, mid.y), Color("ffb8ee"), 1.4, maxf(rect.size.x, rect.size.y) * 0.6 + 2.0, false, 0.0, 1.2, HiveCore.LAMP_FADE)

## A planter of concrete with greenery in it, solid (`rect` in world x/z on `floor_y`).
static func planter(m: HiveMap, rect: Rect2, floor_y: float, high: float = 0.7) -> void:
	var c := rect.get_center()
	m._part("beton", Vector3(c.x, floor_y + high * 0.5, c.y), Vector3(rect.size.x, high, rect.size.y), Color(0.4, 0.41, 0.4))
	# (The soil stands a little over the rim: in one plane with it, the two flickered.)
	m._part("plain", Vector3(c.x, floor_y + high - 0.015, c.y), Vector3(rect.size.x - 0.16, 0.04, rect.size.y - 0.16), Color("2b2017"))
	m._solid(Vector3(c.x, floor_y + high * 0.5, c.y), Vector3(rect.size.x, high, rect.size.y))
	# (Round four: the modelled plants of a planter, "bed" in tools/blender_make_umbra_props.py,
	# set in rows into it; the blobs and flat fronds before looked like boxes of green.)
	var along_x := rect.size.x >= rect.size.y
	var long := rect.size.x if along_x else rect.size.y
	var short := rect.size.y if along_x else rect.size.x
	var count := maxi(1, roundi(long / 1.5))
	var rows := maxi(1, int(short / 0.55))
	var stretch := clampf(long / (count * 1.5), 0.7, 1.3)
	var yaw := 0.0 if along_x else PI / 2
	for row in range(rows):
		var across := (row + 0.5) / rows * short - short * 0.5
		for k in range(count):
			var t := (k + 0.5) / count * long - long * 0.5
			var at := Vector3(c.x + (t if along_x else across), floor_y + high - 0.01, c.y + (across if along_x else t))
			var node := own(m, "bed", at, yaw + (PI if (k + row) % 2 == 1 else 0.0), {"scale": stretch, "solid": false, "far": 45.0})
			if (k * 3 + row) % 4 == 1:
				node.scale.x = -1.0

## A hard case of the company: dark grey with ribs, catches and the mark in red-white.
static func hard_case(m: HiveMap, at: Vector3, yaw: float, size: Vector3 = Vector3(1.4, 0.8, 0.8), solid: bool = true) -> void:
	var f := _frame(at, yaw)
	m._placed(f, "plate", Vector3(0, size.y * 0.5, 0), size, Color("2c3134"))
	m._placed(f, "plate", Vector3(0, size.y * 0.62, 0), Vector3(size.x + 0.02, 0.04, size.z + 0.02), Color("1a1d1f"))
	for k in range(3):
		var x := -size.x * 0.35 + size.x * 0.35 * k
		m._placed(f, "plate", Vector3(x, size.y * 0.5, 0), Vector3(0.05, size.y + 0.01, size.z + 0.03), Color("23272a"))
	for edge in [-1.0, 1.0]:
		m._placed(f, "steel", Vector3(edge * size.x * 0.22, size.y * 0.62, size.z * 0.5 + 0.02), Vector3(0.1, 0.06, 0.03), Color("9aa0a4"))
	# The mark: a white disc with a red crescent.
	m.batch.cylinder(m.mats["plain"], f * Vector3(0, size.y * 0.32, size.z * 0.5 + 0.004), size.y * 0.16, size.y * 0.16, 0.006, Color("e7e2da"), 16, f.basis * Basis(Vector3.RIGHT, PI / 2))
	m.batch.cylinder(m.mats["plain"], f * Vector3(-size.y * 0.03, size.y * 0.32, size.z * 0.5 + 0.009), size.y * 0.12, size.y * 0.12, 0.006, Color("1a1012"), 16, f.basis * Basis(Vector3.RIGHT, PI / 2))
	m._placed(f, "plain", Vector3(size.y * 0.13, size.y * 0.32, size.z * 0.5 + 0.008), Vector3(0.03, size.y * 0.18, 0.004), RED)
	if solid:
		m._solid(at + Vector3(0, size.y * 0.5, 0), size, true, yaw)

## A desk of the company: a top of white stone on a dark steel frame, with a monitor,
## a keyboard, binders, a phone and a lamp on it. `pos` the middle of its front edge
## on the floor; it faces local +z (one sits on that side).
static func work_desk(m: HiveMap, pos: Vector3, yaw: float, long: float = 1.8, kit: int = 0) -> void:
	var f := _frame(pos, yaw)
	# (Round three: the modelled desk, tools/blender_make_umbra_props.py "desk".)
	own(m, "desk", f * Vector3(0, 0, -0.4), yaw, {"width": long, "solid": false, "far": 45.0})
	var top := f * Transform3D(Basis.IDENTITY, Vector3(0, 0.75, -0.4))
	monitor(m, top * Vector3(-0.15, 0, -0.12), yaw, 0.58, 1 + kit % 5)
	if kit % 2 == 0:
		monitor(m, top * Vector3(0.42, 0, -0.08), yaw - 0.4, 0.46, 3 + kit % 4)
	m._keyboard(top, Vector3(-0.15, 0, 0.18))
	m._placed(top, "plain", Vector3(0.18, 0.006, 0.2), Vector3(0.06, 0.012, 0.1), Color("15181a"))
	binders(m, top * Vector3(-long * 0.5 + 0.08, 0, -0.2), yaw, 3 + kit % 3)
	phone(m, top * Vector3(long * 0.5 - 0.3, 0, 0.1), yaw - 0.3)
	m._papers(top, Vector3(0.3, 0, 0.15), 3, 0.1)
	if kit % 3 == 1:
		m._mug(top, Vector3(0.55, 0, 0.18))
	m._solid(f * Vector3(0, 0.4, -0.4), Vector3(long, 0.8, 0.8), true, yaw)

## The reception desk of a lobby: a long counter of white stone with a band of light at its
## foot, a raised top of brushed steel, its name on its face with the red stroke, and
## behind it the work top with monitors, binders, a phone and a lamp. `centre` the middle
## of its front on the floor; it faces local +z (the visitors' side), `long` along local x.
static func reception(m: HiveMap, centre: Vector3, yaw: float, long: float, title: String) -> void:
	var f := _frame(centre, yaw)
	var deep := 0.9
	# The front: white stone panels with dark joints, set on a dark plinth that the light
	# under it shines on the floor from.
	m._placed(f, "plate", Vector3(0, 0.05, -deep * 0.5), Vector3(long - 0.1, 0.1, deep - 0.1), Color("111315"))
	var panels := maxi(2, roundi(long / 1.2))
	for k in range(panels):
		var x := -long * 0.5 + long * (k + 0.5) / panels
		m._placed(f, "plain", Vector3(x, 0.62, -0.05), Vector3(long / panels - 0.012, 1.04, 0.1), Color("e6e7e6"))
		m._placed(f, "plain", Vector3(x - long / panels * 0.5, 0.62, -0.002), Vector3(0.008, 1.04, 0.004), Color("9a9c9c"))
	m._glow_box(f * Vector3(0, 0.11, 0.02), Vector3(long - 0.2, 0.025, 0.04), Color("fff1dc"), 6.0, f.basis)
	m._light(f * Vector3(0, 0.2, 0.5), Color("ffe8c8"), 0.8, 3.5, false, 0.0, 0.0, HiveCore.LAMP_FADE)
	# The raised top and its lip of light.
	m._placed(f, "steel", Vector3(0, 1.16, -0.02), Vector3(long + 0.04, 0.05, 0.42), Color("b9bfc2"))
	m._glow_box(f * Vector3(0, 1.13, 0.19), Vector3(long - 0.1, 0.012, 0.012), Color("fff1dc"), 4.0, f.basis)
	# The work top behind it, lower, and the back of the front.
	m._placed(f, "plain", Vector3(0, 0.76, -deep + 0.3), Vector3(long, 0.04, 0.6), Color("d8d8d6"))
	m._placed(f, "plate", Vector3(0, 0.6, -0.12), Vector3(long, 1.1, 0.04), Color("1c1f22"))
	for edge in [-1.0, 1.0]:
		m._placed(f, "plain", Vector3(edge * (long * 0.5 - 0.03), 0.62, -deep * 0.5), Vector3(0.06, 1.12, deep), Color("e6e7e6"))
	# Its name, with the stroke.
	var words := m._wall_sign(title, f * Vector3(long * 0.08, 0.64, 0.012), 64, Color("2a2d30"), yaw)
	words.shaded = true
	m._placed(f, "plain", Vector3(-long * 0.08 - 0.22 - title.length() * 0.035, 0.64, 0.006), Vector3(0.04, 0.42, 0.006), RED, Vector3(0, 0, -18))
	m._placed(f, "plain", Vector3(long * 0.08, 0.48, 0.006), Vector3(title.length() * 0.065 + 0.2, 0.012, 0.004), Color("2a2d30"))
	# What is on the work top.
	var top := f * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.78, -deep + 0.3))
	var behind := yaw + PI
	monitor(m, top * Vector3(-long * 0.25, 0, 0.0), behind, 0.56, 3)
	monitor(m, top * Vector3(long * 0.2, 0, 0.0), behind - 0.2, 0.5, 1)
	m._keyboard(top, Vector3(-long * 0.25, 0, 0.28))
	binders(m, top * Vector3(long * 0.35, 0, -0.1), behind, 4, [Color("dfe1e0"), Color("dfe1e0"), Color("8a1f22"), Color("dfe1e0")])
	phone(m, top * Vector3(0.0, 0, 0.1), behind)
	m._desk_lamp(top, Vector3(-long * 0.42, 0, -0.05), 160.0)
	m._papers(top, Vector3(long * 0.05, 0, 0.18), 4, 0.12)
	for x in [-long * 0.25, long * 0.2]:
		m._office_chair(f * Vector3(x, 0, -deep - 0.5), yaw + PI)
	m._solid(f * Vector3(0, 0.6, -deep * 0.5), Vector3(long, 1.2, deep), true, yaw)

## A lounge: a black leather sofa and two chairs round a low table of glass, a rug under
## them, a lamp on either side (`centre` the middle of the table, the sofa behind it along
## local -z).
static func lounge(m: HiveMap, centre: Vector3, yaw: float) -> void:
	var f := _frame(centre, yaw)
	m._placed(f, "cloth", Vector3(0, 0.006, -0.3), Vector3(4.6, 0.012, 3.2), Color("3a3c3e"))
	m._sofa(f * Vector3(0, 0, -1.4), yaw, Color("1d1e20"), 2.6)
	# (Poly Haven, CC0: two lounge chairs and the table between them.)
	prop(m, "mid_century_lounge_chair", f * Vector3(-2.0, 0, 0.3), yaw + PI / 2, {"height": 0.82})
	prop(m, "mid_century_lounge_chair", f * Vector3(2.0, 0, 0.3), yaw - PI / 2, {"height": 0.82})
	prop(m, "modern_coffee_table_01", f * Vector3(0, 0, 0), yaw, {"width": 1.3})
	own(m, "potplant", f * Vector3(0.0, 0.42, 0.0), yaw, {"height": 0.5, "solid": false})
	for side in [-1.0, 1.0]:
		var stand := f * Vector3(side * 1.75, 0, -1.55)
		# (A side table: a top of dark wood on a thin black frame with a shelf, not a block.)
		m._placed(f, "furniture_wood", Vector3(side * 1.75, 0.585, -1.55), Vector3(0.52, 0.03, 0.52), Color("3a2a20"))
		m._placed(f, "plate", Vector3(side * 1.75, 0.2, -1.55), Vector3(0.46, 0.02, 0.46), Color("1c1f22"))
		for lx in [-0.23, 0.23]:
			for lz in [-0.23, 0.23]:
				m._placed(f, "steel", Vector3(side * 1.75 + lx, 0.285, -1.55 + lz), Vector3(0.025, 0.57, 0.025), Color("1a1c1e"))
		m._placed(f, "cloth", Vector3(side * 1.75 + 0.08, 0.235, -1.5), Vector3(0.24, 0.05, 0.3), Color("6b2a24"), Vector3(0, 12, 0))
		m._table_lamp(stand + Vector3(0, 0.6, 0), Color("d8d4c8"), 0.9)

# ---------------------------------------------------------------- models from Poly Haven (CC0)
## (v0.95, Henry: more assets, free ones from the internet where they fit.) The models of
## assets/hive/models (fetched by tools/fetch_assets.js from Poly Haven, CC0; see
## assets/hive/CREDITS.md), put into the rooms of UMBRA: a model standing on a floor.
static func prop(m: HiveMap, id: String, pos: Vector3, yaw: float, options: Dictionary = {}) -> Node3D:
	var opts := options.duplicate()
	if not opts.has("far"):
		opts["far"] = 50.0
	return m._model(id, pos, yaw, opts)

## (v0.95) The company's own furniture, modelled for the game (tools/blender_make_umbra_props.py):
## vending, kiosk, scanner, trolley, fridge, cooler, rack.
const OWN := "res://assets/hive/umbra/models/%s.glb"

static func own(m: HiveMap, id: String, pos: Vector3, yaw: float, options: Dictionary = {}) -> Node3D:
	return prop(m, OWN % id, pos, yaw, options)

## The same, its back against a wall (face: where its foot meets the wall's face).
static func own_against(m: HiveMap, id: String, face: Vector3, out: Vector3, options: Dictionary = {}) -> Node3D:
	var entry := m._model_entry(OWN % id)
	var bounds: AABB = entry.bounds
	var factor := float(options.get("scale", 1.0))
	if options.has("height"):
		factor = float(options.height) / maxf(0.001, bounds.size.y)
	var depth := bounds.size.z * factor
	return prop(m, OWN % id, face + out.normalized() * (depth * 0.5 + 0.03), atan2(out.x, out.z), options)

## A walk-through scanner: solid only at its pillars, one walks through it.
static func scanner(m: HiveMap, pos: Vector3, yaw: float) -> void:
	own(m, "scanner", pos, yaw, {"solid": false})
	var f := _frame(pos, yaw)
	for side in [-1.0, 1.0]:
		m._solid(f * Vector3(side * 0.53, 1.1, 0), Vector3(0.2, 2.2, 0.5), true, yaw)

## A model hung on a wall: `face` is where its foot touches the wall's face, `out` the way
## the wall looks. It is never solid (it hangs over the floor).
static func wall_prop(m: HiveMap, id: String, face: Vector3, out: Vector3, options: Dictionary = {}) -> Node3D:
	var entry := m._model_entry(id)
	var bounds: AABB = entry.bounds
	var factor := float(options.get("scale", 1.0))
	if options.has("height"):
		factor = float(options.height) / maxf(0.001, bounds.size.y)
	elif options.has("width"):
		factor = float(options.width) / maxf(0.001, maxf(bounds.size.x, bounds.size.z))
	var depth := bounds.size.z * factor
	var opts := options.duplicate()
	opts["solid"] = false
	if not opts.has("far"):
		opts["far"] = 40.0
	return m._model(id, face + out.normalized() * (depth * 0.5 + 0.01), atan2(out.x, out.z), opts)

## What lies on a desk of the company (models): a laptop, notepads, a clipboard, pens.
## `top` is the middle of the desk's top, turned by `yaw` (the sitter on local +z).
static func desk_things(m: HiveMap, top: Vector3, yaw: float, kind: int = 0) -> void:
	var f := _frame(top, yaw)
	match kind % 3:
		0:
			prop(m, "classic_laptop", f * Vector3(0.35, 0, 0.1), yaw + PI + 0.2, {"width": 0.34, "solid": false})
			prop(m, "office_notepads", f * Vector3(-0.45, 0, 0.15), yaw + 0.4, {"width": 0.22, "solid": false})
		1:
			prop(m, "clipboard", f * Vector3(0.4, 0, 0.12), yaw - 0.3, {"width": 0.3, "solid": false})
			prop(m, "stationery_supplies", f * Vector3(-0.5, 0, -0.1), yaw, {"width": 0.26, "solid": false})
		_:
			prop(m, "binder_notebook", f * Vector3(0.45, 0, 0.0), yaw + 0.6, {"width": 0.3, "solid": false})
			prop(m, "office_notepads", f * Vector3(-0.3, 0, 0.2), yaw - 0.5, {"width": 0.2, "solid": false})

## A board of the trains, hung on two rods under a ceiling (`top` the middle of its upper
## edge, yaw: it is read from local +z; both faces have the rows): a dark case, a header
## in white on blue, rows of amber lettering - time, platform, where to, how it runs.
static func departures(m: HiveMap, top: Vector3, yaw: float, rows: Array, drop: float = 1.0) -> void:
	var f := _frame(top - Vector3(0, drop, 0), yaw)
	var wide := 4.2
	var tall := 0.42 + rows.size() * 0.24
	m._placed(f, "plate", Vector3(0, -tall * 0.5, 0), Vector3(wide, tall, 0.18), Color("101214"))
	for edge in [-1.0, 1.0]:
		m._placed(f, "plain", Vector3(edge * (wide * 0.5 - 0.4), drop * 0.5, 0), Vector3(0.04, drop, 0.04), Color("101010"))
	for face in [0.0, PI]:
		var side := f * Transform3D(Basis(Vector3.UP, face), Vector3.ZERO)
		m._glow_box(side * Vector3(0, -0.16, 0.092), Vector3(wide - 0.1, 0.24, 0.006), Color("1d4f9a"), 3.0, side.basis)
		var head := m._wall_sign("ABFAHRT  ·  DEPARTURES", side * Vector3(-wide * 0.5 + 0.12, -0.16, 0.1), 38, Color("eef3ff"), yaw + face)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.position = side * Vector3(-wide * 0.5 + 0.12, -0.16, 0.1)
		head.shaded = false
		var clock := m._wall_sign("21:47", side * Vector3(wide * 0.5 - 0.4, -0.16, 0.1), 38, Color("eef3ff"), yaw + face)
		clock.shaded = false
		for k in range(rows.size()):
			var y := -0.42 - k * 0.24
			var row: Array = rows[k]
			var at := -wide * 0.5 + 0.12
			for c in range(row.size()):
				var words := m._wall_sign(str(row[c]), side * Vector3(at, y, 0.1), 30, Color("ffb23d") if c < row.size() - 1 else (Color("6ef08a") if str(row[c]) == "PÜNKTLICH" else Color("ff5a44")), yaw + face)
				words.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				words.position = side * Vector3(at, y, 0.1)
				words.shaded = false
				at += [0.55, 0.45, 1.9, 1.0][mini(c, 3)]
			m._placed(side, "plain", Vector3(0, y - 0.12, 0.093), Vector3(wide - 0.2, 0.006, 0.004), Color("2a2d30"))
