extends AreaKit
## Area (v0.95): the research cascade - after Henry's picture of the underground laboratory
## (D:\Games\AI Games\Nachtwache, "Unterirdisches ...-Forschungslabor"): a shaft of 92 by
## 88 metres and 24 high into which five terraces step down like a bowl, each a ring round
## the one below it, and at its bottom the red core of a reactor. See
## docs/konzept_neue_raeume.md.
##
##   ring 4  16.8  the gallery at the top: the glass control room in the north, the false
##                 windows with mountains, the way in (south, west or east)
##   ring 3  12.6  greenhouses west and east, planters
##   ring 2   8.4  experiments: specimen tanks east, glass laboratories west, the platform
##                 of crates with the mark in the north
##   ring 1   4.2  the aquariums in the wall under ring 2; two bridges to the ring round
##                 the core
##   floor    0    the core in its cage, steam, the supply tunnels that lead out (north,
##                 east, west) under the terraces
##
## THE WAYS. Between two rings there are always two flights, on opposite sides, each along
## the wall of the ring above with a landing at its head, so that every ring stays a whole
## way round; the flights of one ring lie turned against those of the next, so the way down
## goes round the shaft - a spiral, always with two ways. Railings along every edge, gaps
## only at the heads of the flights and the bridges. Every ring is a floor of its own for
## the paths (the walk rectangles of its four bands), the flights join them.
##
## In at the top, out at the bottom: whoever comes in has to go all the way down.

const W := 92.0
const D := 88.0
const TALL := 24.0
const H := [0.0, 4.2, 8.4, 12.6, 16.8]
## The inner edge of each ring: BOUNDS[0] is the floor of the pit, BOUNDS[k] the inner edge
## of ring k+1 (the outer one of ring k); BOUNDS[4] the whole hall.
const BOUNDS := [Rect2(31, 32, 30, 27), Rect2(24, 26, 44, 39), Rect2(16, 18, 60, 55), Rect2(7, 10, 78, 71), Rect2(0, 0, 92, 88)]
## The middle of the core.
const CORE := Vector2(46.0, 45.5)
const CORE_RING := Rect2(40, 39.5, 12, 12)
## The bridges from ring 1 to the ring round the core (at 4.2).
const BRIDGES := [Rect2(44.5, 32.0, 3.0, 7.5), Rect2(44.5, 51.5, 3.0, 7.5)]
## The control room on ring 4, against the north wall; the walkway in front of it.
const LEITSTAND := Rect2(30, 0.0, 32, 6.6)
## The world map on its wall (x), the way out at its back (x of the port).
const MAP_X := 38.0
## The flights between the rings: the ring they go up to, foot and head (on the centre line,
## x/z), the landing at the head (on the lower ring, at the upper ring's height), where one
## stands below and above.
const WIDE := 2.2
const FLIGHTS := [
	{"up": 4, "foot": Vector2(30.8, 79.8), "head": Vector2(24.0, 79.8), "landing": Rect2(21.6, 78.7, 2.4, 2.3), "low": Vector2(32.2, 79.8), "high": Vector2(22.8, 82.6)},
	{"up": 4, "foot": Vector2(61.2, 11.2), "head": Vector2(68.0, 11.2), "landing": Rect2(68.0, 10.0, 2.4, 2.3), "low": Vector2(59.8, 11.2), "high": Vector2(69.2, 8.4)},
	{"up": 3, "foot": Vector2(17.2, 36.0), "head": Vector2(17.2, 29.2), "landing": Rect2(16.0, 26.8, 2.3, 2.4), "low": Vector2(17.2, 37.4), "high": Vector2(14.4, 28.0)},
	{"up": 3, "foot": Vector2(74.8, 55.0), "head": Vector2(74.8, 61.8), "landing": Rect2(73.7, 61.8, 2.3, 2.4), "low": Vector2(74.8, 53.6), "high": Vector2(77.6, 63.0)},
	{"up": 2, "foot": Vector2(48.0, 63.8), "head": Vector2(54.8, 63.8), "landing": Rect2(54.8, 62.7, 2.4, 2.3), "low": Vector2(46.6, 63.8), "high": Vector2(56.0, 66.6)},
	{"up": 2, "foot": Vector2(44.0, 27.2), "head": Vector2(37.2, 27.2), "landing": Rect2(34.8, 26.0, 2.4, 2.3), "low": Vector2(45.4, 27.2), "high": Vector2(36.0, 24.4)}
]
## The railings are painted the yellow of a plant, as in Henry's picture.
const RAIL_TINT := Color("b08a1e")

## The flights from the core's ring down to the floor (west and east of it).
const CORE_FLIGHTS := [
	{"foot": Vector2(33.8, 45.5), "head": Vector2(40.0, 45.5), "low": Vector2(32.6, 45.5), "high": Vector2(41.2, 45.5)},
	{"foot": Vector2(58.2, 45.5), "head": Vector2(52.0, 45.5), "low": Vector2(59.4, 45.5), "high": Vector2(50.8, 45.5)}
]
## The supply tunnels from the pit to the hall's walls (x, z, w, d), and their ports.
const TUNNELS := {"n": Rect2(44, 0, 4, 32), "o": Rect2(61, 43.5, 31, 4), "w": Rect2(0, 43.5, 31, 4), "s": Rect2(44, 59, 4, 29)}
const TUNNEL_TALL := 3.6
## The glass laboratory on ring 2 (west) and the greenhouses on ring 3.
const LAB := Rect2(16.0, 40.0, 4.2, 12.0)
const HOUSES := [Rect2(7.6, 24.0, 4.8, 14.0), Rect2(7.6, 46.0, 4.8, 14.0), Rect2(79.6, 24.0, 4.8, 14.0), Rect2(79.6, 46.0, 4.8, 14.0)]
## The specimen tanks along the east wall of ring 2.
const TANKS := [30.0, 33.8, 37.6, 41.4, 45.2, 49.0]

func info() -> Dictionary:
	return {
		"id": "kaskade", "kind": "area", "label": "FORSCHUNGSKASKADE", "name": "Forschungskaskade (fünf Ebenen)", "class": "gross",
		"size": Vector2(W, D), "levels": H.duplicate(), "mood": "umbra",
		"staff": ["hive_lab2", "hive_lab", "hive_worker", "zombie_soldier"],
		"views": [
			["bild", Vector3(46, 18.6, 86.6), Vector3(46, 3.0, 40)],
			["oben_west", Vector3(3.5, 18.6, 22), Vector3(52, 5, 56)],
			["oben_ost", Vector3(88.5, 18.6, 70), Vector3(40, 5, 36)],
			["kern", Vector3(46, 1.62, 57.5), Vector3(46, 6, 45.5)],
			["aqua", Vector3(27.5, 5.82, 52), Vector3(24.2, 6.3, 34)],
			["gewaechshaus", Vector3(14.4, 14.4, 64), Vector3(10, 13.2, 44)],
			["tanks", Vector3(70, 10.2, 56), Vector3(75, 9.8, 32)],
			["leitstand", Vector3(46, 18.42, 5.6), Vector3(46, 17.6, 0.5)],
			["treppe", Vector3(36, 14.2, 79.8), Vector3(24, 16.8, 79.8)],
			["unten", Vector3(34, 1.62, 36), Vector3(56, 12, 60)],
			["kuehl", Vector3(30.0, 10.0, 69.0), Vector3(26, 9.2, 72.5)],
			["labor", Vector3(22.5, 10.0, 44.0), Vector3(17, 9.2, 46)]
		],
		"ports": [
			{"side": SOUTH, "at": 46.0, "y": 16.8, "room": "r4_s", "role": "in"},
			{"side": WEST, "at": 46.0, "y": 16.8, "room": "r4_w", "role": "in"},
			{"side": EAST, "at": 46.0, "y": 16.8, "room": "r4_o", "role": "in"},
			{"side": SOUTH, "at": 46.0, "y": 0.0, "room": "halle", "role": "in"},
			{"side": NORTH, "at": 57.0, "y": 16.8, "room": "leitstand", "role": "out"},
			{"side": NORTH, "at": 46.0, "y": 0.0, "room": "halle", "role": "out"},
			{"side": EAST, "at": 45.5, "y": 0.0, "room": "halle", "role": "out"},
			{"side": WEST, "at": 45.5, "y": 0.0, "room": "halle", "role": "out"}
		],
		# (v0.95, Henry) Its own riddle in every night: the strange unit and the face scanner
		# (PuzzleCascade). The plain objectives below stay for the checks.
		"riddle": "Die fremde Einheit besiegen und einen Toten scannen",
		"events": [
			{"kind": "restore", "goal": "Die drei Kühlkreisläufe des Kerns einschalten", "use": "[E] Kühlkreislauf einschalten", "count": 3, "after": 22.0, "progress": "KÜHLUNG FÄHRT HOCH"},
			{"kind": "hack", "goal": "Am Kernpult die Notabschaltung einleiten", "use": "[E] Notabschaltung einleiten", "seconds": 50.0, "progress": "KERN WIRD ABGESCHALTET", "radius": 15.0},
			{"kind": "hold", "goal": "Am Kern halten, bis er heruntergefahren ist", "seconds": 55.0, "progress": "KERN FÄHRT HERUNTER", "radius": 16.0}
		],
		"spots": {
			"goal": Vector3(46.0, 4.2, 40.6),
			"switches": [Vector3(34.5, 0, 35.5), Vector3(57.5, 0, 56.0), Vector3(21.5, 8.4, 58.0), Vector3(71.0, 8.4, 22.0), Vector3(14.2, 12.6, 42.0)]
		},
		"crowd": [["mauler", "mauler", "striker", "ripper", "charger", "leech"], 10, 8.0, [2, 4]],
		"posts": [
			["mauler", Vector3(40, 16.8, 84.5)], ["striker", Vector3(3.5, 16.8, 60)], ["mauler", Vector3(14, 12.6, 77)], ["ripper", Vector3(80, 12.6, 42)],
			["mauler", Vector3(21, 8.4, 30)], ["charger", Vector3(60, 8.4, 22)], ["mauler", Vector3(27.5, 4.2, 45)], ["mauler", Vector3(64.5, 4.2, 50)],
			["striker", Vector3(36, 0, 55)], ["mauler", Vector3(56, 0, 36)]
		],
		"strength": 8,
		"lines": {"enter": [], "event": ["line:m2_n_taunt"]},
		"caches": [["leit_spind", "leitstand", WEST, 3.2, "spind", "LEITSTAND"], ["labor_kiste", "labor", NORTH, 18.1, "kiste", "GLASLABOR"]],
		"station": ["leitstand", EAST, [["bench", 3.4]]],
		"supply": [Vector3(33.0, 0, 58.2), Vector3(0, 0, -1)]
	}

# ---------------------------------------------------------------- the rings

## The four bands of ring k (1..4): name suffix -> rectangle (n and s run the whole width).
static func bands(k: int) -> Dictionary:
	var inner: Rect2 = BOUNDS[k - 1]
	var outer: Rect2 = BOUNDS[k]
	var north := Rect2(outer.position.x, outer.position.y, outer.size.x, inner.position.y - outer.position.y)
	if k == 4:
		# (On top the control room fills the north band; the walkway runs in front of it.)
		north = Rect2(outer.position.x, LEITSTAND.end.y, outer.size.x, inner.position.y - LEITSTAND.end.y)
	return {
		"n": north,
		"s": Rect2(outer.position.x, inner.end.y, outer.size.x, outer.end.y - inner.end.y),
		"w": Rect2(outer.position.x, inner.position.y, inner.position.x - outer.position.x, inner.size.y),
		"o": Rect2(inner.end.x, inner.position.y, outer.end.x - inner.end.x, inner.size.y)
	}

## Where one walks on a band: clear of the wall behind it and of the railing at its edge,
## but on into the bands beside it (the corners are walked through).
static func band_walk(k: int, key: String, rect: Rect2) -> Rect2:
	var m := 0.55
	var inner: Rect2 = BOUNDS[k - 1]
	match key:
		"n":
			return Rect2(rect.position.x + m, rect.position.y + m, rect.size.x - m * 2.0, rect.size.y - m * 2.0)
		"s":
			return Rect2(rect.position.x + m, rect.position.y + m, rect.size.x - m * 2.0, rect.size.y - m * 2.0)
		"w":
			return Rect2(rect.position.x + m, inner.position.y - m, rect.size.x - m * 2.0, inner.size.y + m * 2.0)
	return Rect2(rect.position.x + m, inner.position.y - m, rect.size.x - m * 2.0, inner.size.y + m * 2.0)

func lay() -> void:
	room("halle", 0.0, 0, 0, W, D, TALL, "bighall", {
		"lamps": "none", "walk": walks(_floor_walks()), "seed": Vector2(o.x + 46.0, o.z + 56.0),
		"look": {"panel": Color(0.56, 0.58, 0.6), "wainscot": Color(0.2, 0.22, 0.24)}
	})
	# The ways in at the top go through the hall's wall where they are used.
	for port: Dictionary in [piece.get("in", {}), piece.get("out", {})]:
		if not port.is_empty() and float(port.y) > 0.1:
			cut("halle", int(port.side), float(port.at), AreaKit.PORT_WIDE + 0.6, float(port.y), float(port.y) + AreaKit.PORT_TALL + 0.35)
	_rings()
	_leitstand()
	_flights()
	_core_ring()
	_tunnels()
	_core()
	_aqua()
	_experiments()
	_greenhouses()
	_top()
	_air()
	_clutter()
	_models()
	_ways_in()
	point("goal", Vector3(46.0, 4.2, 40.6))
	point("middle", Vector3(46.0, 0.0, 56.0))
	point("top", Vector3(46.0, 16.8, 84.0))

func _floor_walks() -> Array:
	# The pit, and the tunnels from it to the walls (a little into the pit, to the wall's face).
	return [BOUNDS[0].grow(-0.55), Rect2(44.5, 0.2, 3.0, 32.6), Rect2(60.4, 44.0, 31.4, 3.0), Rect2(0.2, 44.0, 31.4, 3.0), Rect2(44.5, 58.4, 3.0, 29.4)]

## The rings: their rooms (for the paths), their floors (slabs that are walked on), the
## walls between them (risers, with what is set into them), railings along their edges.
func _rings() -> void:
	for k in range(1, 5):
		var b := bands(k)
		var h: float = H[k]
		var extra: Array = []
		# (The landings at the heads of the flights up to this ring are walked on as part of it.)
		for flight: Dictionary in FLIGHTS:
			if int(flight.up) == k:
				extra.append(flight.landing)
		for key: String in b:
			var rect: Rect2 = b[key]
			var walk_rects: Array = [band_walk(k, key, rect)]
			for land: Rect2 in extra:
				if _touches(land, rect):
					walk_rects.append(land.grow(-0.1))
			if k == 1 and (key == "n" or key == "s"):
				# (And the bridges to the core's ring, from this ring's north and south bands.)
				walk_rects.append(Rect2(45.0, 31.0, 2.0, 2.0) if key == "n" else Rect2(45.0, 58.0, 2.0, 2.0))
			room("r%d_%s" % [k, key], h, rect.position.x, rect.position.y, rect.size.x, rect.size.y, 3.2, "bighall", {
				"walls": false, "floor": false, "ceiling": false, "lamps": "none", "walk": walks(walk_rects)
			})
		for corner: Array in [["n", "w"], ["n", "o"], ["s", "w"], ["s", "o"]]:
			var a: Rect2 = b[corner[0]]
			var c: Rect2 = b[corner[1]]
			door("r%d_%s" % [k, corner[0]], "r%d_%s" % [k, corner[1]], c.get_center().x, c.size.x - 0.4, {"kind": "join"})
		_ring_floor(k, b)
		_riser(k)
		_ring_rails(k)
		_ring_lamps(k)

## The lamps of a ring: on the wall behind it (the riser of the ring above, or the hall's
## wall on top), warm, every so many metres, with their fittings.
func _ring_lamps(k: int) -> void:
	var outer: Rect2 = BOUNDS[k]
	var h: float = H[k]
	var gap := 13.0
	for line: Array in _edge_lines(outer):
		var a: Vector2 = line[0]
		var c: Vector2 = line[1]
		var into: Vector2 = line[2]
		var along_x := absf(a.y - c.y) < 0.01
		var span := (c.x - a.x) if along_x else (c.y - a.y)
		var count := maxi(1, int(span / gap))
		for i in range(count):
			var t := (i + 0.5) / count
			var spot := Vector3(lerpf(a.x, c.x, t), h + 2.9, lerpf(a.y, c.y, t)) + Vector3(into.x, 0, into.y) * 0.32
			if k == 4 and spot.z < LEITSTAND.end.y + 0.5:
				continue
			glow(spot, Vector3(0.6, 0.12, 0.16) if along_x else Vector3(0.16, 0.12, 0.6), Color("ffd9a8"), 6.0)
			block("plate", spot + Vector3(0, 0.1, 0) + Vector3(-into.x, 0, -into.y) * 0.08, Vector3(0.7, 0.08, 0.3) if along_x else Vector3(0.3, 0.08, 0.7), Color("1c1f22"), false)
			m._light(o + spot + Vector3(into.x, -0.4, into.y) * 1.2, Color("ffd6a6"), 2.3, 15.0, false, 0.0, 0.5, HiveCore.LAMP_FADE + 22.0)

static func _touches(a: Rect2, b: Rect2) -> bool:
	return a.grow(0.05).intersects(b)

func _ring_floor(k: int, b: Dictionary) -> void:
	var mats := ["darkfloor", "tread", "darkfloor", "betonfloor", "gloss"]
	var tints := [Color(0.5, 0.5, 0.5), Color(0.5, 0.52, 0.54), Color(0.42, 0.45, 0.5), Color(0.62, 0.62, 0.6), Color(0.6, 0.62, 0.66)]
	m._chunk("Kit", false)
	var h: float = H[k]
	for key: String in b:
		var rect: Rect2 = b[key]
		slab(rect, h, mats[k], tints[k], 0.4)
	# (A few wet patches, not the whole floor: under the pipes and at the edges.)
	for key: String in ["w", "o"]:
		var rect: Rect2 = b[key]
		wet_floor(Rect2(rect.position.x + 1.0, rect.get_center().y - 3.0, rect.size.x - 2.0, 6.0), h, Color(0.12, 0.13, 0.14), 1.4)
	for flight: Dictionary in FLIGHTS:
		if int(flight.up) == k:
			slab(flight.landing, h, "tread", Color(0.42, 0.44, 0.46), 0.3)
	# The edge: a steel nosing and a line of yellow paint along it.
	var edge: Rect2 = BOUNDS[k - 1]
	var y0 := h + 0.004
	for line: Array in _edge_lines(edge):
		var a: Vector3 = Vector3(line[0].x, y0, line[0].y)
		var c: Vector3 = Vector3(line[1].x, y0, line[1].y)
		var out: Vector2 = line[2]
		m._stripe(p(a.x - out.x * 0.5, a.y, a.z - out.y * 0.5), p(c.x - out.x * 0.5, c.y, c.z - out.y * 0.5), 0.12, Color("c9a227"))
		block("plate", (a + c) * 0.5 + Vector3(-out.x * 0.06, -0.05, -out.y * 0.06), Vector3(absf(c.x - a.x) + 0.12, 0.1, 0.12) if absf(out.y) > 0.5 else Vector3(0.12, 0.1, absf(c.z - a.z) + 0.12), Color("2a2e31"), false)

## The four edges of a rectangle as lines [from, to, the way out of it (into the rect)].
static func _edge_lines(r: Rect2) -> Array:
	return [
		[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(0, 1)],
		[Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), Vector2(0, -1)],
		[Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y), Vector2(1, 0)],
		[Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(-1, 0)]
	]

## The wall under the edge of ring k (round BOUNDS[k-1], from the ring below up to it):
## built in pieces round what is set into it (holes: [side, from, to, low, high] along
## that side, heights above the base), solid everywhere else.
func _riser(k: int) -> void:
	var r: Rect2 = BOUNDS[k - 1]
	var low: float = H[k - 1]
	var high: float = H[k]
	var holes := _holes(k)
	var looks := [["beton", Color(0.36, 0.36, 0.37)], ["plate", Color("23282c")], ["cladding", Color(0.64, 0.64, 0.6)], ["beton", Color(0.3, 0.36, 0.3)]]
	var look: Array = looks[k - 1]
	m._chunk("Kit", false)
	for side in [NORTH, SOUTH, WEST, EAST]:
		var along_x: bool = side == NORTH or side == SOUTH
		var a0: float = r.position.x if along_x else r.position.y
		var a1: float = r.end.x if along_x else r.end.y
		# (The wall lies outside the edge, under the ring above: its face is the edge.)
		var line: float = (r.position.y if side == NORTH else r.end.y) if along_x else (r.position.x if side == WEST else r.end.x)
		var outward := -1.0 if side == NORTH or side == WEST else 1.0
		var mine: Array = holes.filter(func(hole: Array) -> bool: return int(hole[0]) == side)
		mine.sort_custom(func(x: Array, y: Array) -> bool: return float(x[1]) < float(y[1]))
		var cursor := a0 - 0.4
		var pieces: Array = []
		for hole: Array in mine:
			if float(hole[1]) > cursor:
				pieces.append([cursor, float(hole[1]), low, high])
			if float(hole[3]) > low:
				pieces.append([float(hole[1]), float(hole[2]), low, float(hole[3])])
			if float(hole[4]) < high:
				pieces.append([float(hole[1]), float(hole[2]), float(hole[4]), high])
			cursor = maxf(cursor, float(hole[2]))
		if cursor < a1 + 0.4:
			pieces.append([cursor, a1 + 0.4, low, high])
		for piece_of: Array in pieces:
			var from := float(piece_of[0])
			var to := float(piece_of[1])
			var y0 := float(piece_of[2])
			var y1 := float(piece_of[3])
			# (It stops just under the ring floor above: its top in the plane of that floor
			# flickered through it as a grey strip along the edge.)
			if y1 >= high - 0.001:
				y1 = high - 0.03
			if to - from < 0.01 or y1 - y0 < 0.01:
				continue
			var centre := Vector3((from + to) * 0.5, (y0 + y1) * 0.5, line + outward * 0.2) if along_x else Vector3(line + outward * 0.2, (y0 + y1) * 0.5, (from + to) * 0.5)
			var size := Vector3(to - from, y1 - y0, 0.4) if along_x else Vector3(0.4, y1 - y0, to - from)
			block(str(look[0]), centre, size, look[1], true)
		# A skirting of dark steel at the foot and a cornice under the edge above.
		var foot := Vector3((a0 + a1) * 0.5, low + 0.1, line - outward * 0.03) if along_x else Vector3(line - outward * 0.03, low + 0.1, (a0 + a1) * 0.5)
		block("plate", foot, Vector3(a1 - a0, 0.2, 0.06) if along_x else Vector3(0.06, 0.2, a1 - a0), Color("15181a"), false)
		var crown := Vector3((a0 + a1) * 0.5, high - 0.22, line - outward * 0.05) if along_x else Vector3(line - outward * 0.05, high - 0.22, (a0 + a1) * 0.5)
		block("plate", crown, Vector3(a1 - a0 + 0.8, 0.44, 0.1) if along_x else Vector3(0.1, 0.44, a1 - a0 + 0.8), Color("1b1f22"), false)

## What is set into the risers: the mouths of the tunnels (k 1), the aquariums (k 2).
func _holes(k: int) -> Array:
	match k:
		1:
			return [[NORTH, 44.0, 48.0, 0.0, TUNNEL_TALL], [EAST, 43.5, 47.5, 0.0, TUNNEL_TALL], [WEST, 43.5, 47.5, 0.0, TUNNEL_TALL], [SOUTH, 44.0, 48.0, 0.0, TUNNEL_TALL]]
		2:
			var out: Array = []
			for tank: Array in _aquariums():
				out.append([tank[0], tank[1], tank[2], 4.2 + 0.45, 4.2 + 0.45 + 3.0])
			return out
	return []

## The aquariums in the wall under ring 2, seen from ring 1: [side, from, to] (clear of the
## flights that run along that wall).
static func _aquariums() -> Array:
	return [
		[NORTH, 25.5, 33.5], [NORTH, 49.0, 57.0], [NORTH, 59.0, 66.5],
		[SOUTH, 25.5, 34.0], [SOUTH, 36.0, 45.0], [SOUTH, 58.5, 66.5],
		[WEST, 29.0, 40.0], [WEST, 46.0, 62.0],
		[EAST, 29.0, 40.0], [EAST, 46.0, 62.0]
	]

## Railings along the inner edge of every ring, with gaps at the heads of the flights up
## to it and at the bridges; round the landings too.
func _ring_rails(k: int) -> void:
	var edge: Rect2 = BOUNDS[k - 1]
	var h: float = H[k]
	var gaps: Array = []
	for flight: Dictionary in FLIGHTS:
		if int(flight.up) == k:
			var land: Rect2 = flight.landing
			gaps.append(land)
			# Round the landing on its open sides (not the riser's, not the flight's).
			var head: Vector2 = flight.head
			for line: Array in _edge_lines(land):
				var a: Vector2 = line[0]
				var c: Vector2 = line[1]
				var mid := (a + c) * 0.5
				var on_riser := _on_edge(mid, edge)
				var at_flight := mid.distance_to(head) < 1.3
				if not on_riser and not at_flight:
					_rail(Vector3(a.x, h, a.y), Vector3(c.x, h, c.y))
	if k == 1:
		for bridge: Rect2 in BRIDGES:
			gaps.append(bridge)
	for line: Array in _edge_lines(edge):
		var a: Vector2 = line[0]
		var c: Vector2 = line[1]
		var along_x := absf(a.y - c.y) < 0.01
		var stretches: Array = [[a.x if along_x else a.y, c.x if along_x else c.y]]
		for gap: Rect2 in gaps:
			var g0 := gap.position.x if along_x else gap.position.y
			var g1 := gap.end.x if along_x else gap.end.y
			var crosses := gap.grow(0.1).has_point(Vector2((g0 + g1) * 0.5, a.y) if along_x else Vector2(a.x, (g0 + g1) * 0.5))
			if not crosses:
				continue
			var kept: Array = []
			for s: Array in stretches:
				if g1 <= float(s[0]) or g0 >= float(s[1]):
					kept.append(s)
					continue
				if g0 > float(s[0]):
					kept.append([s[0], g0])
				if g1 < float(s[1]):
					kept.append([g1, s[1]])
			stretches = kept
		for s: Array in stretches:
			if float(s[1]) - float(s[0]) < 0.3:
				continue
			var from := Vector3(float(s[0]), h, a.y) if along_x else Vector3(a.x, h, float(s[0]))
			var to := Vector3(float(s[1]), h, a.y) if along_x else Vector3(a.x, h, float(s[1]))
			_rail(from, to)

func _rail(from: Vector3, to: Vector3) -> void:
	m._chunk("Kit", false)
	m._guard_rail(o + from, o + to, RAIL_TINT)

static func _on_edge(spot: Vector2, r: Rect2) -> bool:
	return absf(spot.x - r.position.x) < 0.05 or absf(spot.x - r.end.x) < 0.05 or absf(spot.y - r.position.y) < 0.05 or absf(spot.y - r.end.y) < 0.05

# ---------------------------------------------------------------- the flights

func _flights() -> void:
	for flight: Dictionary in FLIGHTS:
		var up := int(flight.up)
		var low_h: float = H[up - 1]
		var high_h: float = H[up]
		var foot := Vector3((flight.foot as Vector2).x, low_h, (flight.foot as Vector2).y)
		var head := Vector3((flight.head as Vector2).x, high_h, (flight.head as Vector2).y)
		var land_low := Vector3((flight.low as Vector2).x, low_h, (flight.low as Vector2).y)
		var land: Rect2 = flight.landing
		var landing := Vector3(land.get_center().x, high_h, land.get_center().y)
		var land_high := Vector3((flight.high as Vector2).x, high_h, (flight.high as Vector2).y)
		_flight(foot, head, land_low, [landing], land_high, up - 1, up)
	for flight: Dictionary in CORE_FLIGHTS:
		var foot := Vector3((flight.foot as Vector2).x, 0.0, (flight.foot as Vector2).y)
		var head := Vector3((flight.head as Vector2).x, 4.2, (flight.head as Vector2).y)
		_flight(foot, head, Vector3((flight.low as Vector2).x, 0.0, (flight.low as Vector2).y), [], Vector3((flight.high as Vector2).x, 4.2, (flight.high as Vector2).y), 0, 1)

## A flight of concrete steps with a steel nosing, solid down to the floor it stands on,
## a handrail on its open side (the riser is on the other), and the way over it for the
## paths. (`via`: points at the upper height between its head and `land_high`.)
func _flight(foot: Vector3, head: Vector3, land_low: Vector3, via: Array, land_high: Vector3, low_ring: int, high_ring: int) -> void:
	m._chunk("Stairs", false)
	m._steps(o + foot, o + head, WIDE, "betonfloor", Color(0.58, 0.58, 0.56), o.y + foot.y)
	var run := Vector3(head.x - foot.x, 0, head.z - foot.z)
	var dir := run.normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	# The open side is the one away from the nearest wall of the ring above (the riser);
	# both sides open for the flights of the core.
	var sides: Array = [1.0, -1.0]
	if via.size() > 0:
		var riser_side := _riser_side(foot, head)
		sides = [-riser_side]
	for s in sides:
		m._handrail(o + foot, o + head, float(s) * (WIDE * 0.5 - 0.06), RAIL_TINT)
	# Solid under it (it is a block of concrete) and in the way of the paths below.
	m._chunk("Kit", false)
	var parts := 4
	for i in range(parts):
		var t0 := float(i) / parts
		var t1 := float(i + 1) / parts
		var a := foot.lerp(head, t0)
		var b := foot.lerp(head, t1)
		var top := foot.y + (head.y - foot.y) * t0
		if top - foot.y < 0.05:
			continue
		var centre := Vector3((a.x + b.x) * 0.5, foot.y + (top - foot.y) * 0.5, (a.z + b.z) * 0.5)
		var size := Vector3(absf(b.x - a.x) + 0.01, top - foot.y, WIDE) if absf(dir.x) > 0.5 else Vector3(WIDE, top - foot.y, absf(b.z - a.z) + 0.01)
		m._solid(o + centre, size, false)
	var blocked_from := foot.lerp(head, 0.18)
	var block_centre := (blocked_from + head) * 0.5
	m._register(o + Vector3(block_centre.x, foot.y + 1.0, block_centre.z), Vector3(absf(head.x - blocked_from.x) + 0.2, 2.0, WIDE) if absf(dir.x) > 0.5 else Vector3(WIDE, 2.0, absf(head.z - blocked_from.z) + 0.2))
	var route := PackedVector3Array([o + land_low, o + foot, o + head])
	for spot: Vector3 in via:
		route.append(o + spot)
	route.append(o + land_high)
	m._link(route, WIDE, lv(foot.y), lv(head.y))
	# A lamp at its foot.
	glow(foot - dir * 0.2 + Vector3(0, 0.05, 0) + side * 0.0, Vector3(0.12, 0.04, 0.12), Color("ffc27a"), 4.0)

## On which side of a flight (+1 / -1 of its left) the wall of the ring above stands.
func _riser_side(foot: Vector3, head: Vector3) -> float:
	var dir := Vector3(head.x - foot.x, 0, head.z - foot.z).normalized()
	var left := Vector3(-dir.z, 0, dir.x)
	var mid := (foot + head) * 0.5
	# The riser is the edge of the lower ring's outer rectangle nearest to the flight.
	var best := INF
	var best_side := 1.0
	for k in range(1, 5):
		var r: Rect2 = BOUNDS[k]
		for line: Array in _edge_lines(r):
			var a: Vector2 = line[0]
			var c: Vector2 = line[1]
			var along_x := absf(a.y - c.y) < 0.01
			var dist := absf(mid.z - a.y) if along_x else absf(mid.x - a.x)
			var within := (mid.x >= a.x - 0.5 and mid.x <= c.x + 0.5) if along_x else (mid.z >= a.y - 0.5 and mid.z <= c.y + 0.5)
			if within and dist < best:
				best = dist
				var to_wall := Vector3(0, 0, a.y - mid.z) if along_x else Vector3(a.x - mid.x, 0, 0)
				best_side = 1.0 if to_wall.dot(left) > 0.0 else -1.0
	return best_side

# ---------------------------------------------------------------- the core's ring

func _core_ring() -> void:
	gallery("kernring", 4.2, CORE_RING, [CORE_RING.grow(-0.5)], [[NORTH, 40.0, 44.5], [NORTH, 47.5, 52.0], [SOUTH, 40.0, 44.5], [SOUTH, 47.5, 52.0], [WEST, 39.5, 44.4], [WEST, 46.6, 51.5], [EAST, 39.5, 44.4], [EAST, 46.6, 51.5]], [Vector2(40.3, 39.8), Vector2(51.7, 39.8), Vector2(40.3, 51.2), Vector2(51.7, 51.2)])
	for k in range(BRIDGES.size()):
		var bridge: Rect2 = BRIDGES[k]
		gallery("steg_%d" % k, 4.2, bridge, [bridge.grow(-0.4)], [[WEST, bridge.position.y, bridge.end.y], [EAST, bridge.position.y, bridge.end.y]], [Vector2(bridge.get_center().x, bridge.get_center().y)])
		door("steg_%d" % k, "kernring", bridge.get_center().x, 2.6, {"kind": "join"})
		door("steg_%d" % k, "r1_n" if k == 0 else "r1_s", bridge.get_center().x, 2.6, {"kind": "join"})
		# Lamps along the bridge, low in its railings.
		for z in [bridge.position.y + 1.5, bridge.end.y - 1.5]:
			glow(Vector3(bridge.position.x + 0.1, 4.45, z), Vector3(0.05, 0.08, 0.3), Color("ffc27a"), 4.0)
			glow(Vector3(bridge.end.x - 0.1, 4.45, z), Vector3(0.05, 0.08, 0.3), Color("ffc27a"), 4.0)
	# The desk of the core on its ring, north of it.
	block("plate", Vector3(46.0, 4.2 + 0.55, 40.0), Vector3(3.2, 1.1, 0.7), Color(0.2, 0.22, 0.24))
	glow(Vector3(46.0, 4.2 + 1.12, 40.0), Vector3(2.8, 0.03, 0.5), Color("ff6a5a"), 3.0)
	for x in [44.9, 46.0, 47.1]:
		m._screen(Transform3D(Basis.IDENTITY, p(x, 4.2 + 1.35, 39.72)), Vector3.ZERO, Vector2(0.9, 0.42), 9, -1.0, 12.0, 180.0)

# ---------------------------------------------------------------- the tunnels

## The supply tunnels from the pit to the hall's walls, under the terraces: concrete, a
## line of red light, pipes. The one that is the way out this night ends at its gate; the
## others at a shutter that stays down.
func _tunnels() -> void:
	m._chunk("Kit", false)
	# Each: which side of the hall it ends at, its letter, the way its mouth looks into the pit.
	var specs := {
		"n": [NORTH, "N", Vector3(0, 0, 1), Vector3(46.0, 0.0, BOUNDS[0].position.y)],
		"s": [SOUTH, "S", Vector3(0, 0, -1), Vector3(46.0, 0.0, BOUNDS[0].end.y)],
		"o": [EAST, "O", Vector3(-1, 0, 0), Vector3(BOUNDS[0].end.x, 0.0, 45.5)],
		"w": [WEST, "W", Vector3(1, 0, 0), Vector3(BOUNDS[0].position.x, 0.0, 45.5)]
	}
	var used: Array = []
	for port: Dictionary in [piece.get("in", {}), piece.get("out", {})]:
		if not port.is_empty() and absf(float(port.y)) < 0.1:
			used.append(int(port.side))
	for key: String in TUNNELS:
		var t: Rect2 = TUNNELS[key]
		var spec: Array = specs[key]
		var along_z := key == "n" or key == "s"
		var long := t.size.y if along_z else t.size.x
		# Walls and roof.
		if along_z:
			for x in [t.position.x - 0.2, t.end.x + 0.2]:
				block("beton", Vector3(x, TUNNEL_TALL * 0.5, t.position.y + long * 0.5), Vector3(0.4, TUNNEL_TALL, long), Color(0.4, 0.4, 0.4))
		else:
			for z in [t.position.y - 0.2, t.end.y + 0.2]:
				block("beton", Vector3(t.position.x + long * 0.5, TUNNEL_TALL * 0.5, z), Vector3(long, TUNNEL_TALL, 0.4), Color(0.4, 0.4, 0.4))
		block("beton", Vector3(t.get_center().x, TUNNEL_TALL + 0.1, t.get_center().y), Vector3(t.size.x + 0.8, 0.2, t.size.y + 0.8), Color(0.34, 0.34, 0.34), false)
		# The pipes along its wall, the red line of light under its roof, its lamps.
		if along_z:
			m._pipe(p(t.end.x - 0.25, 2.8, t.position.y + 0.3), p(t.end.x - 0.25, 2.8, t.end.y - 0.3), 0.14, Color("4a3a2a"), 8, "steel")
			m._pipe(p(t.end.x - 0.25, 3.15, t.position.y + 0.3), p(t.end.x - 0.25, 3.15, t.end.y - 0.3), 0.08, Color("3a4246"), 8, "steel")
			strip(Vector3(t.position.x + 0.3, TUNNEL_TALL - 0.06, t.get_center().y), long - 1.0, false, Color("ff3a2a"), 5.0)
		else:
			m._pipe(p(t.position.x + 0.3, 2.8, t.end.y - 0.25), p(t.end.x - 0.3, 2.8, t.end.y - 0.25), 0.14, Color("4a3a2a"), 8, "steel")
			m._pipe(p(t.position.x + 0.3, 3.15, t.end.y - 0.25), p(t.end.x - 0.3, 3.15, t.end.y - 0.25), 0.08, Color("3a4246"), 8, "steel")
			strip(Vector3(t.get_center().x, TUNNEL_TALL - 0.06, t.position.y + 0.3), long - 1.0, true, Color("ff3a2a"), 5.0)
		var lamps := maxi(2, int(long / 9.0))
		for i in range(lamps):
			var at := (i + 0.5) / lamps
			var spot := Vector3(t.get_center().x, TUNNEL_TALL - 0.4, lerpf(t.position.y, t.end.y, at)) if along_z else Vector3(lerpf(t.position.x, t.end.x, at), TUNNEL_TALL - 0.4, t.get_center().y)
			light(spot, Color("ff5040"), 1.0, 7.0, 0.04, 0.6)
		# Its mouth into the pit: its name over it, hazard paint along its lintel.
		var out: Vector3 = spec[2]
		var mouth: Vector3 = (spec[3] as Vector3) + Vector3(0, TUNNEL_TALL + 0.35, 0) + out * 0.03
		var sign := m._wall_sign("VERSORGUNG  %s" % str(spec[1]), o + mouth, 60, Color("e8d9a0"), atan2(out.x, out.z))
		sign.shaded = false
		var across := Vector3(out.z, 0, -out.x)
		m._hazard(o + mouth - Vector3(0, 0.22, 0) - across * 2.0, o + mouth - Vector3(0, 0.22, 0) + across * 2.0, Vector3(0.4, 0.14, 0.04) if absf(across.x) > 0.5 else Vector3(0.04, 0.14, 0.4), 10)
		# The end at the hall's wall: the gate of the night's way (made by the layout), or a
		# shutter that stays down.
		if not used.has(int(spec[0])):
			var end := (spec[3] as Vector3)
			match key:
				"n":
					end = Vector3(46.0, 0.0, 0.3)
				"s":
					end = Vector3(46.0, 0.0, D - 0.3)
				"o":
					end = Vector3(W - 0.3, 0.0, 45.5)
				"w":
					end = Vector3(0.3, 0.0, 45.5)
			var shut := Vector3(t.size.x + 0.2, TUNNEL_TALL, 0.14) if along_z else Vector3(0.14, TUNNEL_TALL, t.size.y + 0.2)
			block("shutter", end + Vector3(0, TUNNEL_TALL * 0.5, 0), shut, Color(0.5, 0.52, 0.5), true)
			block("plain", end + Vector3(0, 0.12, 0) - out * 0.0, shut * Vector3(1, 0, 1) + Vector3(0.02, 0.24, 0.02), Color("c9a227"), false)
			glow(end + Vector3(0, TUNNEL_TALL - 0.25, 0) + (Vector3(0, 0, 0.1) if key == "n" else (Vector3(0, 0, -0.1) if key == "s" else (Vector3(-0.1, 0, 0) if key == "o" else Vector3(0.1, 0, 0)))), Vector3(0.3, 0.12, 0.06) if along_z else Vector3(0.06, 0.12, 0.3), Color("ff2a1a"), 5.0)

# ---------------------------------------------------------------- the core

## The red core: a tall vessel of glass in its cage, the glow inside it that breathes, the
## light it throws (the one lamp of the hall with shadows), steam round its foot, the pipes
## that carry its heat up to the roof.
func _core() -> void:
	m._chunk("Kit", false)
	var c := Vector3(CORE.x, 0.0, CORE.y)
	var red := Color(1.0, 0.16, 0.1)
	m._vessel(p(c.x, 0, c.z), 2.8, 15.0, red)
	var plasma := frost(Color(1.0, 0.12, 0.08), 0.5, 1.8)
	m.batch.cylinder(plasma, p(c.x, 1.15, c.z), 1.9, 1.9, 12.6, Color.WHITE, 20, Basis.IDENTITY, false)
	pulse_glow(plasma, 0.7, 1.3, 2.8)
	# Veins in the glass: dark tendrils that wind up through the red.
	for k in range(9):
		var turn := TAU * k / 9.0
		var last := p(c.x + cos(turn) * 1.2, 1.4, c.z + sin(turn) * 1.2)
		for j in range(1, 8):
			var t := j / 7.0
			var bend := turn + sin(t * 5.0 + k) * 0.6
			var next := p(c.x + cos(bend) * (1.2 + 0.5 * sin(t * 3.0 + k)), 1.4 + t * 11.5, c.z + sin(bend) * (1.2 + 0.5 * sin(t * 3.0 + k)))
			m._pipe(last, next, 0.06 * (1.0 - t * 0.6), Color("2a0606"), 5, "plain")
			last = next
	shadow_chunk("Kernkaefig")
	for k in range(20):
		var turn := TAU * (k + 0.5) / 20.0
		m._part("plate", p(c.x + cos(turn) * 3.55, 7.6, c.z + sin(turn) * 3.55), Vector3(0.1, 15.0, 0.1), Color("1a1c1d"))
	for high in [1.4, 4.2, 8.4, 12.6]:
		m.batch.cylinder(m.mats["steel"], p(c.x, high - 0.08, c.z), 3.62, 3.62, 0.16, Color("1a1c1d"), 24, Basis.IDENTITY, false)
	m._round_solid(p(c.x, 0, c.z), 3.62, 15.5)
	# (Nobody's way runs through it, on the floor nor on the ring round it.)
	m._register(p(c.x, 7.75, c.z), Vector3(7.4, 15.5, 7.4))
	m._chunk("Kit", false)
	var core := m._light(p(c.x, 7.0, c.z), Color("ff3a26"), 10.0, 40.0, true, 0.0, 2.4, HiveCore.LAMP_FADE + 60.0)
	core.shadow_bias = 0.06
	pulse(core, 8.0, 12.5, 2.8, 0.15)
	var foot := light(Vector3(c.x, 1.0, c.z + 5.0), Color("ff4030"), 3.0, 14.0, 0.0, 2.6)
	pulse(foot, 2.2, 3.6, 2.8, 0.2)
	var crown := m._light(p(c.x, 17.0, c.z), Color("ff4a30"), 4.0, 28.0, false, 0.0, 1.8, HiveCore.LAMP_FADE + 60.0)
	pulse(crown, 3.0, 5.0, 2.8, 0.15)
	# The pipes from its crown to the roof.
	for k in range(4):
		var turn := TAU * k / 4.0 + PI / 4.0
		var from := p(c.x + cos(turn) * 1.8, 15.0, c.z + sin(turn) * 1.8)
		var to := p(c.x + cos(turn) * 6.0, TALL - 0.3, c.z + sin(turn) * 6.0)
		m._pipe(from, from + Vector3(0, 3.0, 0), 0.3, Color("3a3f42"), 10, "steel")
		m._pipe(from + Vector3(0, 3.0, 0), to, 0.3, Color("3a3f42"), 10, "steel")
	# Steam round its foot, the warning paint round it on the floor.
	var cloud := mist(Vector3(c.x, 1.4, c.z), Vector3(14.0, 2.8, 14.0), 0.18, Color(1.0, 0.82, 0.78), true, 0.7)
	var stuff := cloud.material as FogMaterial
	wave(func(phase: float) -> void: stuff.density = 0.12 + 0.1 * (0.5 + 0.5 * sin(phase)), 5.2)
	for turn in range(4):
		var angle := TAU * turn / 4.0 + PI / 4.0
		var grate := Vector3(c.x + cos(angle) * 5.4, 0.0, c.z + sin(angle) * 5.4)
		block("plate", grate + Vector3(0, 0.012, 0), Vector3(1.4, 0.02, 1.4), Color("17191a"), false)
		drift(grate + Vector3(0, 0.15, 0), Vector3(1.0, 0.2, 1.0), 24, Color(0.95, 0.85, 0.82), {"size": 1.0, "life": 5.0, "rise": 0.45, "spread": 0.3, "grow": 4.0, "alpha": 0.2})
	for edge in [-1.0, 1.0]:
		m._hazard(p(c.x - 6.2, 0.012, c.z + edge * 6.2), p(c.x + 6.2, 0.012, c.z + edge * 6.2), Vector3(0.4, 0.012, 0.3), 31)
		m._hazard(p(c.x + edge * 6.2, 0.012, c.z - 6.0), p(c.x + edge * 6.2, 0.012, c.z + 6.0), Vector3(0.3, 0.012, 0.4), 30)
	# The pit's walls: the big letters of its level, red lamps, consoles.
	stencil("halle", NORTH, 20.0, 2.0, "C3", 400, Color(0.55, 0.12, 0.1))
	for spot in [Vector3(34.0, 2.6, 32.2), Vector3(58.0, 2.6, 32.2), Vector3(34.0, 2.6, 58.8), Vector3(58.0, 2.6, 58.8)]:
		glow(spot, Vector3(0.3, 0.14, 0.06), Color("ff3a2a"), 5.0)
	for spot in [Vector3(36.5, 0, 33.2), Vector3(55.5, 0, 57.8)]:
		block("plate", spot + Vector3(0, 0.55, 0), Vector3(1.8, 1.1, 0.7), Color("1d2124"))
		m._screen(Transform3D(Basis.IDENTITY, p(spot.x, 1.18, spot.z + (0.36 if spot.z < 40.0 else -0.36))), Vector3.ZERO, Vector2(0.6, 0.34), 9, -1.0, 0.0, 0.0 if spot.z < 40.0 else 180.0)
	for spot in [Vector3(32.0, 0, 40.0), Vector3(60.0, 0, 52.0), Vector3(50.0, 0, 33.0)]:
		cable(spot, Vector3(c.x + (spot.x - c.x) * 0.45, 0.0, c.z + (spot.z - c.z) * 0.45), 0.6)

# ---------------------------------------------------------------- ring 1: the aquariums

func _aqua() -> void:
	m._chunk("Kit", false)
	var r: Rect2 = BOUNDS[1]
	for tank: Array in _aquariums():
		var side := int(tank[0])
		var a := float(tank[1])
		var b := float(tank[2])
		var mid := (a + b) * 0.5
		var at: Vector3
		var out: Vector3
		match side:
			NORTH:
				at = Vector3(mid, 4.2 + 1.95, r.position.y)
				out = Vector3(0, 0, 1)
			SOUTH:
				at = Vector3(mid, 4.2 + 1.95, r.end.y)
				out = Vector3(0, 0, -1)
			WEST:
				at = Vector3(r.position.x, 4.2 + 1.95, mid)
				out = Vector3(1, 0, 0)
			_:
				at = Vector3(r.end.x, 4.2 + 1.95, mid)
				out = Vector3(-1, 0, 0)
		UmbraProps.aquarium(m, o + at, out, b - a, 3.0, 1.6)
	# Benches before them, the way one sits before an aquarium.
	for spot in [[Vector3(29.5, 4.2, 29.6), 0.0], [Vector3(62.0, 4.2, 29.6), 0.0], [Vector3(30.0, 4.2, 61.2), PI], [Vector3(27.6, 4.2, 54.0), PI / 2], [Vector3(64.4, 4.2, 36.0), -PI / 2]]:
		m._bench(o + (spot[0] as Vector3), float(spot[1]), 2.0)
	for x in [27.0, 40.0, 52.0, 65.0]:
		light(Vector3(x, 7.2, 29.0), Color("bfe6ff"), 0.8, 8.0, 0.0, 0.5)
		light(Vector3(x, 7.2, 62.0), Color("bfe6ff"), 0.8, 8.0, 0.0, 0.5)
	stencil("halle", SOUTH, 70.0, 6.0, "AQUA  ·  E1", 110, Color(0.4, 0.62, 0.7))

# ---------------------------------------------------------------- ring 2: experiments

func _experiments() -> void:
	m._chunk("Kit", false)
	# The specimen tanks along the east wall, each with one of them in it.
	var kinds := ["normalzombie", "striker", "leech", "normalzombie", "stalker", "striker"]
	var poses := ["adrift", "reaching", "curled", "adrift", "adrift", "reaching"]
	for i in range(TANKS.size()):
		UmbraProps.specimen_tank(m, p(74.4, 8.4, float(TANKS[i])), -PI / 2, str(kinds[i]), str(poses[i]), 0.78, 2.9)
	# Their desks across the walkway.
	for z in [33.0, 44.0]:
		UmbraProps.work_desk(m, p(69.4, 8.4, z), PI / 2, 1.8, int(z))
	# The glass laboratory on the west side.
	room("labor", 8.4, LAB.position.x, LAB.position.y, LAB.size.x, LAB.size.y, 3.4, "lab", {"bare": [WEST], "floor": false, "look": {"light": Color("e2f6ff"), "energy": 2.2}})
	pane("labor", EAST, LAB.position.y + 2.9, 3.8, 0.9, 2.8, "glass")
	pane("labor", EAST, LAB.end.y - 2.9, 3.8, 0.9, 2.8, "glass")
	opening("labor", EAST, LAB.get_center().y, 1.8, {"kind": "slide"})
	for z in [LAB.position.y + 1.6, LAB.end.y - 1.6]:
		UmbraProps.own_against(m, "labbench", p(16.2, 8.4, z), Vector3(1, 0, 0))
	UmbraProps.work_desk(m, p(18.6, 8.4, LAB.get_center().y + 1.6), -PI / 2, 1.6, 2)
	# The platform of crates in the north with the mark on its floor.
	UmbraProps.hex_floor(m, p(46.0, 8.4, 22.0), 3.6)
	for spot in [[Vector3(38.0, 8.4, 20.0), 0.0], [Vector3(39.8, 8.4, 20.2), 0.2], [Vector3(54.0, 8.4, 19.8), -0.1], [Vector3(55.6, 8.4, 21.6), PI / 2]]:
		UmbraProps.hard_case(m, o + (spot[0] as Vector3), float(spot[1]))
	UmbraProps.hard_case(m, p(38.8, 9.2, 20.1), 0.1, Vector3(1.2, 0.6, 0.7), false)
	# The wall under ring 3 that it looks at: dark panels with lit windows of the rooms
	# behind it, their numbers, the big letters of the level.
	var r: Rect2 = BOUNDS[2]
	for x in [24.0, 34.0, 58.0, 68.0]:
		_lit_window(Vector3(x, 8.4 + 2.2, r.position.y), Vector3(0, 0, 1), 6.0)
	for x in [26.0, 36.0, 56.0]:
		_lit_window(Vector3(x, 8.4 + 2.2, r.end.y), Vector3(0, 0, -1), 6.0)
	stencil("halle", EAST, 22.0, 10.4, "B2", 520, Color(0.6, 0.12, 0.1))
	UmbraProps.biohazard(m, p(r.end.x - 0.02, 8.4 + 2.4, 54.0), Vector3(-1, 0, 0), 0.8)
	for spot in [Vector3(24.0, 11.4, 22.0), Vector3(68.0, 11.4, 22.0), Vector3(24.0, 11.4, 69.0), Vector3(68.0, 11.4, 69.0), Vector3(20.0, 11.4, 46.0), Vector3(72.0, 11.4, 46.0)]:
		light(spot, Color("ffd8a8"), 1.2, 11.0, 0.03, 0.5)

## A window into a lit room behind a wall (only seen): frame, glass, light, a shape or two.
func _lit_window(at: Vector3, out: Vector3, wide: float) -> void:
	var yaw := atan2(out.x, out.z)
	var f := Transform3D(Basis(Vector3.UP, yaw), o + at)
	m._placed(f, "steel", Vector3(0, 0, 0.04), Vector3(wide + 0.2, 2.1, 0.08), Color("1c2023"))
	m._glow_box(f * Vector3(0, 0, 0.086), Vector3(wide, 1.8, 0.01), Color("dff0ff"), 3.2, f.basis)
	for k in range(3):
		m._placed(f, "plain", Vector3(-wide * 0.3 + k * wide * 0.3, -0.35, 0.095), Vector3(0.9, 0.7, 0.01), Color("1a2a33"))
	for k in range(1, 4):
		m._placed(f, "steel", Vector3(-wide * 0.5 + wide * k / 4.0, 0, 0.11), Vector3(0.06, 1.8, 0.04), Color("1c2023"))

# ---------------------------------------------------------------- ring 3: greenhouses

func _greenhouses() -> void:
	m._chunk("Kit", false)
	for house: Rect2 in HOUSES:
		UmbraProps.greenhouse(m, r(house.position.x, house.position.y, house.size.x, house.size.y), y(12.6), 2.6, [NORTH, SOUTH])
		# The houses are walked through (their doors at both ends), not into their tables.
		m._register(p(house.get_center().x, 12.6 + 1.0, house.get_center().y), Vector3(house.size.x, 2.0, house.size.y))
	# Planters along the north band and the south band.
	for x in [12.0, 22.0, 32.0, 56.0, 76.0, 84.0]:
		UmbraProps.planter(m, r(x - 1.6, 10.5, 3.2, 1.2), y(12.6))
	for x in [38.0, 50.0, 62.0, 74.0]:
		UmbraProps.planter(m, r(x - 1.6, 79.4, 3.2, 1.1), y(12.6))
	# The wall under ring 4 it looks at: green, overgrown, lit from below.
	var r4: Rect2 = BOUNDS[3]
	for line: Array in _edge_lines(r4):
		var a: Vector2 = line[0]
		var c: Vector2 = line[1]
		var out: Vector2 = line[2]
		var along_x := absf(a.y - c.y) < 0.01
		var span := (c.x - a.x) if along_x else (c.y - a.y)
		# A garden on the wall: panels of moss in steel frames, leaves standing out of them.
		var panels := int(span / 3.2)
		var leafy := RandomNumberGenerator.new()
		leafy.seed = int(span * 100.0) + int(a.x * 7.0 + a.y * 13.0)
		var face := Vector3(out.x, 0, out.y)
		for k in range(panels):
			var t := (k + 0.5) / panels
			var mid := Vector3(lerpf(a.x, c.x, t), 12.6 + 2.2, lerpf(a.y, c.y, t))
			# (Round four: the modelled panel of a living wall, every other one turned over so
			# that two side by side are not the same.)
			var foot := p(mid.x, 12.6 + 0.48, mid.z)
			var node := UmbraProps.own_against(m, "greenwall", foot, face, {"solid": false, "far": 45.0})
			if leafy.randf() < 0.5:
				(node.get_child(0) as Node3D).scale.x *= -1.0
		for k in range(maxi(1, int(span / 9.0))):
			var t := (k + 0.5) / maxi(1, int(span / 9.0))
			var at := Vector3(lerpf(a.x, c.x, t), 12.6 + 0.3, lerpf(a.y, c.y, t)) + Vector3(out.x, 0, out.y) * 0.3
			glow(at, Vector3(0.4, 0.06, 0.1) if along_x else Vector3(0.1, 0.06, 0.4), Color("e9ff9a"), 4.0)
	for spot in [Vector3(11.0, 15.4, 42.0), Vector3(81.0, 15.4, 42.0), Vector3(30.0, 15.4, 14.0), Vector3(62.0, 15.4, 77.0)]:
		light(spot, Color("ffd8b0"), 1.2, 12.0, 0.0, 0.5)

# ---------------------------------------------------------------- ring 4 and the roof

func _leitstand() -> void:
	room("leitstand", 16.8, LEITSTAND.position.x, LEITSTAND.position.y, LEITSTAND.size.x, LEITSTAND.size.y, 3.4, "panel", {"bare": [NORTH], "floor": false, "look": {"light": Color("cfe6ff"), "energy": 1.8}})
	door("leitstand", "r4_n", 37.0, 1.8, {"kind": "slide"})
	door("leitstand", "r4_n", 55.0, 1.8, {"kind": "slide"})
	pane("leitstand", SOUTH, 46.0, 14.0, 0.9, 2.9, "glass")
	pane("leitstand", SOUTH, 33.0, 4.0, 0.9, 2.9, "glass")
	pane("leitstand", SOUTH, 59.0, 4.0, 0.9, 2.9, "glass")
	m._chunk("Kit", false)
	# Its floor and the floor beside it (the north band's slab begins in front of it).
	slab(Rect2(0.0, 0.0, W, LEITSTAND.end.y), 16.8, "gloss", Color(0.6, 0.62, 0.66), 0.4)
	# The world map on the north wall, the desks in two rows before it.
	var wall_z := LEITSTAND.position.y + 0.25
	glow(Vector3(MAP_X, 16.8 + 2.0, wall_z), Vector3(9.0, 2.2, 0.04), Color("0a2a44"), 2.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	for k in range(140):
		var x := rng.randf_range(-4.2, 4.2)
		var yy := rng.randf_range(-0.9, 0.9)
		# (Land where a rough shape of continents says so.)
		var land := sin(x * 1.3) * cos(yy * 2.4) + 0.4 * sin(x * 3.1 + yy * 2.0)
		if land > 0.15:
			glow(Vector3(MAP_X + x, 16.8 + 2.0 + yy, wall_z + 0.03), Vector3(0.16, 0.1, 0.01), Color("5fd8ff"), 4.5)
	for spot in [Vector2(-3.0, 0.3), Vector2(3.5, -0.2), Vector2(-0.8, -0.6)]:
		glow(Vector3(MAP_X + spot.x, 16.8 + 2.0 + spot.y, wall_z + 0.04), Vector3(0.12, 0.12, 0.01), Color("ff3a2a"), 6.0)
	# The wall of screens beside the map: the cameras of the cascade, two rows of three.
	for row in range(2):
		for col in range(3):
			var centre := p(45.6 + col * 3.3, 16.8 + 1.55 + row * 1.0, wall_z + 0.06)
			m._placed(Transform3D(Basis.IDENTITY, centre), "plain", Vector3(0, 0, -0.03), Vector3(3.2, 0.95, 0.06), Color("0b0c0d"))
			m._screen(Transform3D(Basis.IDENTITY, centre), Vector3(0, 0, 0.002), Vector2(3.1, 0.86), 7 + (row * 3 + col) % 6)
	glow(Vector3(50.6, 16.8 + 2.62, wall_z + 0.05), Vector3(10.0, 0.03, 0.03), Color("5fd8ff"), 4.0)
	var map_title := m._wall_sign("LAGE  ·  STANDORTE UMBRA", p(MAP_X, 16.8 + 3.25, wall_z + 0.05), 40, Color("bfe8ff"), 0.0)
	map_title.shaded = false
	for x in [34.0, 38.0, 42.0]:
		UmbraProps.work_desk(m, p(x, 16.8, 3.4), 0.0, 1.8, int(x))
	for x in [40.0, 44.0]:
		UmbraProps.work_desk(m, p(x, 16.8, 5.6), 0.0, 1.8, int(x) + 1)
	# The table of the situation: round, lit from inside, a picture of the shaft over it.
	m.batch.cylinder(m.mats["steel"], p(51.5, 16.8, 3.3), 1.3, 1.1, 0.9, Color("23282b"), 24)
	glow(Vector3(51.5, 16.8 + 0.93, 3.3), Vector3(1.8, 0.02, 1.8), Color("5fd8ff"), 3.0)
	for k in range(5):
		var ring := 0.25 + k * 0.17
		for j in range(16):
			var turn := TAU * j / 16.0
			glow(Vector3(51.5 + cos(turn) * ring, 16.8 + 1.05 + k * 0.12, 3.3 + sin(turn) * ring), Vector3(0.05, 0.01, 0.05), Color("7fe6ff"), 3.0 + k * 0.4)
	m._round_solid(p(51.5, 16.8, 3.3), 1.3, 1.0)
	light(Vector3(51.5, 16.8 + 1.6, 3.3), Color("5fd8ff"), 0.9, 5.0, 0.0, 0.6)
	UmbraProps.camera(m, p(LEITSTAND.position.x + 0.22, 16.8 + 3.0, 1.2), Vector3(1, 0, 0))
	UmbraProps.camera(m, p(LEITSTAND.end.x - 0.22, 16.8 + 3.0, 1.2), Vector3(-1, 0, 0))
	UmbraProps.frame(m, p(LEITSTAND.position.x + 0.22, 16.8 + 1.8, 4.6), Vector3(1, 0, 0), 0.8, 1.1, "dna")
	UmbraProps.frame(m, p(LEITSTAND.end.x - 0.22, 16.8 + 1.8, 4.6), Vector3(-1, 0, 0), 0.8, 1.1, "cell")
	# Its roof seen from below and from the gallery: dark, with a strip of light along it.
	block("plate", Vector3(46.0, 16.8 + 3.55, 3.4), Vector3(LEITSTAND.size.x + 0.4, 0.3, LEITSTAND.size.y + 0.4), Color("1d2124"), true)
	glow(Vector3(46.0, 16.8 + 3.38, LEITSTAND.end.y + 0.12), Vector3(LEITSTAND.size.x, 0.05, 0.05), Color("cfe6ff"), 5.0)
	# The space beside it on the north band (not walked on): servers and cases.
	for x in [3.0, 9.0, 15.0, 21.0]:
		m._server_rack(p(x, 16.8, 1.2), 0.0, ["compute", "storage", "network"][int(x) % 3], "UMB-%02d" % int(x))
	m._chunk("Kit", false)
	for x in [66.0, 72.0, 78.0, 84.0]:
		UmbraProps.hard_case(m, p(x, 16.8, 2.6), 0.1 * x)
	for rect in [Rect2(0.2, 0.2, 29.6, 6.2), Rect2(62.2, 0.2, 29.6, 6.2)]:
		_rail(Vector3(rect.position.x, 16.8, rect.end.y + 0.1), Vector3(rect.end.x, 16.8, rect.end.y + 0.1))

func _top() -> void:
	m._chunk("Kit", false)
	# The false windows on the walls of the top gallery: mountains, a valley, a lake.
	# (Every window its own picture.)
	UmbraProps.fake_window(m, p(0.22, 20.0, 26.0), Vector3(1, 0, 0), 14.0, 4.6, "berge_tal", 3)
	UmbraProps.fake_window(m, p(0.22, 20.0, 66.0), Vector3(1, 0, 0), 14.0, 4.6, "fjord", 3)
	UmbraProps.fake_window(m, p(W - 0.22, 20.0, 26.0), Vector3(-1, 0, 0), 14.0, 4.6, "almwiese", 3)
	UmbraProps.fake_window(m, p(W - 0.22, 20.0, 66.0), Vector3(-1, 0, 0), 14.0, 4.6, "morgennebel", 3)
	UmbraProps.fake_window(m, p(22.0, 20.0, D - 0.22), Vector3(0, 0, -1), 16.0, 4.6, "gletscher", 3)
	UmbraProps.fake_window(m, p(70.0, 20.0, D - 0.22), Vector3(0, 0, -1), 16.0, 4.6, "herbstsee", 3)
	UmbraProps.fake_window(m, p(12.0, 21.4, 0.22), Vector3(0, 0, 1), 14.0, 3.6, "canyon", 3, false)
	UmbraProps.fake_window(m, p(80.0, 21.4, 0.22), Vector3(0, 0, 1), 14.0, 3.6, "hochplateau", 3, false)
	# The mark over the control room, red banners either side of it.
	UmbraProps.logo(m, p(46.0, 21.8, 0.3), 0.0, 2.6, false)
	var name := m._wall_sign("UMBRA  BIOSYSTEMS  ·  FORSCHUNGSKASKADE", p(46.0, 20.6, 0.32), 80, UmbraProps.INK, 0.0)
	name.shaded = false
	for x in [38.0, 54.0]:
		UmbraProps.banner(m, p(x, TALL - 0.4, 0.8), 0.0, 1.6, 5.2)
	for x in [26.0, 66.0]:
		UmbraProps.banner(m, p(x, TALL - 0.4, D - 0.8), PI, 1.6, 5.2)
	# The gallery: crates at the way in, benches, planters, cameras on the walls.
	for spot in [[Vector3(30.0, 16.8, 85.6), 0.0], [Vector3(31.6, 16.8, 86.0), 0.3], [Vector3(60.5, 16.8, 85.8), -0.1], [Vector3(84.5, 16.8, 84.6), 1.2]]:
		UmbraProps.hard_case(m, o + (spot[0] as Vector3), float(spot[1]))
	UmbraProps.hard_case(m, p(30.6, 17.6, 85.7), 0.15, Vector3(1.1, 0.6, 0.7), false)
	for spot in [[Vector3(3.6, 16.8, 36.0), PI / 2], [Vector3(88.4, 16.8, 56.0), -PI / 2], [Vector3(14.0, 16.8, 86.6), PI]]:
		m._bench(o + (spot[0] as Vector3), float(spot[1]), 2.2)
	for rect in [Rect2(1.0, 82.0, 4.0, 1.2), Rect2(87.0, 82.0, 4.0, 1.2), Rect2(1.0, 12.0, 1.2, 4.0), Rect2(89.8, 12.0, 1.2, 4.0)]:
		UmbraProps.planter(m, r(rect.position.x, rect.position.y, rect.size.x, rect.size.y), y(16.8))
	UmbraProps.camera(m, p(0.22, 22.6, 12.0), Vector3(1, 0, 0))
	UmbraProps.camera(m, p(W - 0.22, 22.6, 80.0), Vector3(-1, 0, 0))
	UmbraProps.camera(m, p(70.0, 22.6, D - 0.22), Vector3(0, 0, -1))
	UmbraProps.way_board(m, p(W - 0.22, 19.0, 40.0), Vector3(-1, 0, 0), 4.2, 2.4, "FORSCHUNGSKASKADE", ["E2  GEWÄCHSHÄUSER", "B2  EXPERIMENTE", "E1  AQUA", "C3  REAKTORKERN"])
	UmbraProps.way_board(m, p(0.22, 19.0, 52.0), Vector3(1, 0, 0), 4.2, 2.4, "FORSCHUNGSKASKADE", ["E2  GEWÄCHSHÄUSER", "B2  EXPERIMENTE", "E1  AQUA", "C3  REAKTORKERN"])
	# Lamps of the gallery: warm, low, along the walls.
	for z in [16.0, 30.0, 44.0, 58.0, 72.0]:
		light(Vector3(3.5, 19.6, z), Color("ffd2a0"), 1.0, 10.0, 0.0, 0.4)
		light(Vector3(W - 3.5, 19.6, z), Color("ffd2a0"), 1.0, 10.0, 0.0, 0.4)
		glow(Vector3(0.25, 17.9, z), Vector3(0.04, 0.3, 0.5), Color("ffc27a"), 5.0)
		glow(Vector3(W - 0.25, 17.9, z), Vector3(0.04, 0.3, 0.5), Color("ffc27a"), 5.0)
	for x in [10.0, 30.0, 62.0, 82.0]:
		light(Vector3(x, 19.6, D - 3.5), Color("ffd2a0"), 1.0, 10.0, 0.0, 0.4)
		light(Vector3(x, 19.6, 8.4), Color("ffd2a0"), 1.0, 10.0, 0.0, 0.4)
	# The roof: trusses across it, the ring of light over the core, ducts.
	for z in [12.0, 30.0, 58.0, 76.0]:
		truss(Vector3(1.0, TALL - 0.3, z), Vector3(W - 1.0, TALL - 0.3, z), 1.2)
	for x in [14.0, 78.0]:
		truss(Vector3(x, TALL - 0.3, 1.0), Vector3(x, TALL - 0.3, D - 1.0), 1.2)
	# Downlights over the top gallery: it is walked on first and was the darkest part.
	for spot in [Vector2(14, 84.5), Vector2(34, 84.5), Vector2(58, 84.5), Vector2(78, 84.5), Vector2(3.5, 22), Vector2(3.5, 46), Vector2(3.5, 70), Vector2(88.5, 22), Vector2(88.5, 46), Vector2(88.5, 70), Vector2(20, 8.3), Vector2(72, 8.3)]:
		var down := cone(Vector3(spot.x, TALL - 0.4, spot.y), Vector3(0, -1, 0), Color("fff1dc"), 6.0, 14.0, 52.0, 0.6)
		down.distance_fade_begin = 60.0
		glow(Vector3(spot.x, TALL - 0.36, spot.y), Vector3(0.5, 0.04, 0.5), Color("fff4e6"), 6.0)
	UmbraProps.ring_lamp(m, p(CORE.x, TALL - 1.2, CORE.y), 10.0, 4, 2.4, 34.0)
	UmbraProps.logo(m, p(CORE.x, TALL - 0.35, CORE.y + 4.5), 0.0, 4.0, false, true, PI / 2)
	for x in [8.0, 84.0]:
		m._pipe(p(x, TALL - 1.6, 2.0), p(x, TALL - 1.6, D - 2.0), 0.4, Color("2a2e31"), 10, "steel")
	for spot in [Vector3(20.0, TALL - 0.6, 20.0), Vector3(72.0, TALL - 0.6, 20.0), Vector3(20.0, TALL - 0.6, 68.0), Vector3(72.0, TALL - 0.6, 68.0), Vector3(46.0, TALL - 0.6, 16.0), Vector3(46.0, TALL - 0.6, 76.0), Vector3(12.0, TALL - 0.6, 45.0), Vector3(80.0, TALL - 0.6, 45.0)]:
		var lamp := cone(spot, Vector3(0, -1, 0), Color("dfe8ff"), 5.5, 32.0, 38.0, 1.0)
		lamp.distance_fade_begin = 90.0
		lamp.spot_attenuation = 0.8
		glow(spot + Vector3(0, -0.05, 0), Vector3(0.6, 0.05, 0.6), Color("eef3ff"), 6.0)

## What a place that was worked in has lying about: desks and cases on the bands, pipes
## that run down the corners of the shaft, cameras on every ring, barrels and crates by the
## core, sample fridges along the experiments.
func _clutter() -> void:
	m._chunk("Kit", false)
	# Ring 2, south: a row of work places looking over the shaft, sample fridges behind them.
	for x in [32.0, 38.0, 44.0, 64.0]:
		UmbraProps.work_desk(m, p(x, 8.4, 66.2), PI, 1.8, int(x))
	for x in [25.6, 26.4, 27.2, 64.6, 65.4]:
		UmbraProps.own_against(m, "fridge", p(x, 8.4, 73.0), Vector3(0, 0, -1))
	# Ring 2, north: the platform of crates gets a forklift's pallet and a trolley of cases.
	for spot in [Vector3(44.0, 8.4, 19.6), Vector3(48.0, 8.4, 19.6)]:
		UmbraProps.hard_case(m, o + spot, 0.0, Vector3(1.2, 0.7, 0.8))
	UmbraProps.hard_case(m, p(46.0, 9.1, 19.6), 0.1, Vector3(1.0, 0.5, 0.7), false)
	# Ring 1: the benches had a sign each, what swims there (one day).
	for spot in [[Vector3(30.0, 4.2 + 1.6, 26.25), Vector3(0, 0, 1)], [Vector3(62.0, 4.2 + 1.6, 64.75), Vector3(0, 0, -1)]]:
		UmbraProps.frame(m, o + (spot[0] as Vector3) + Vector3(-4.6, 0, 0), spot[1], 0.9, 0.6, "1a5a6a")
	# The pit: barrels and crates by the walls, a trolley with gas bottles.
	for spot in [Vector3(32.2, 0, 34.0), Vector3(33.0, 0, 34.2), Vector3(59.6, 0, 57.4), Vector3(58.8, 0, 57.8)]:
		m.batch.cylinder(m.mats["steel"], o + spot, 0.3, 0.3, 0.9, Color("8a6a1c"), 14)
		m._round_solid(o + spot, 0.32, 0.9)
	for spot in [[Vector3(59.0, 0, 34.0), 0.2], [Vector3(33.4, 0, 40.0), 1.4], [Vector3(58.6, 0, 50.0), -0.3]]:
		UmbraProps.hard_case(m, o + (spot[0] as Vector3), float(spot[1]))
	# Pipes down the corners of the shaft, from the roof to the pit's floor.
	for corner in [Vector2(31.4, 32.4), Vector2(60.6, 32.4), Vector2(31.4, 58.6), Vector2(60.6, 58.6)]:
		for k in range(3):
			var at := Vector3(corner.x + (0.35 * k if corner.x < 40.0 else -0.35 * k), 0.0, corner.y + (0.3 if corner.y < 40.0 else -0.3))
			m._pipe(o + at, o + at + Vector3(0, TALL - 0.5, 0), 0.12, [Color("3a4246"), Color("4a3a2a"), Color("2a5a3a")][k], 8, "steel")
	# Cameras on every ring, looking into the shaft.
	for k in range(1, 4):
		var r: Rect2 = BOUNDS[k]
		var h: float = H[k]
		UmbraProps.ceiling_camera(m, p(r.position.x + 0.5, h + 3.6, r.position.y + 0.5), p(CORE.x, h - 2.0, CORE.y))
		UmbraProps.ceiling_camera(m, p(r.end.x - 0.5, h + 3.6, r.end.y - 0.5), p(CORE.x, h - 2.0, CORE.y))
	# Big numbers of the levels on the walls under the rings, as in a car park.
	stencil("halle", WEST, 20.0, 18.2, "E4", 300, Color(0.6, 0.62, 0.64))
	stencil("halle", EAST, 70.0, 18.2, "E4", 300, Color(0.6, 0.62, 0.64))

## Models from Poly Haven (CC0): the laboratory's microscope, its glassware and burner,
## gas bottles, shelves with crates, a rack and a tool cart in the pit, switch boxes on
## its walls, extinguishers by the flights, ferns, a wet floor sign by the aquariums, and
## what lies on the desks.
func _models() -> void:
	UmbraProps.prop(m, "industrial_microscope", p(16.75, 8.4 + 0.9, 42.4), PI / 2, {"height": 0.42, "solid": false})
	UmbraProps.prop(m, "chemistry_set", p(16.75, 8.4 + 0.9, 49.6), PI / 2, {"width": 0.5, "solid": false})
	UmbraProps.prop(m, "bunsen_burner", p(16.75, 8.4 + 0.9, 50.8), 0.0, {"height": 0.22, "solid": false})
	# More benches along the experiments' platform in the north.
	for x in [28.0, 31.0, 60.0, 63.0]:
		UmbraProps.own_against(m, "labbench", p(x, 8.4, BOUNDS[2].position.y), Vector3(0, 0, 1))
	for z in [40.6, 41.3]:
		UmbraProps.prop(m, "propane_tank", p(19.7, 8.4, z), 0.0, {"height": 1.0})
	for z in [33.0, 44.0]:
		UmbraProps.desk_things(m, p(69.4, 8.4 + 0.78, z - 0.4), PI / 2, int(z))
	for x in [32.0, 38.0, 44.0, 64.0]:
		UmbraProps.desk_things(m, p(x, 8.4 + 0.78, 66.6), PI, int(x))
	for x in [36.0, 40.0]:
		UmbraProps.desk_things(m, p(x, 16.8 + 0.78, 3.0), 0.0, int(x))
	# Ring 2, west: shelves against the wall with crates on them and at their feet.
	for z in [55.4, 57.8]:
		UmbraProps.prop(m, "steel_frame_shelves_02", p(16.6, 8.4, z), PI / 2, {"height": 1.9})
	UmbraProps.prop(m, "plastic_crate_03", p(17.0, 8.4, 60.6), 0.2, {"height": 0.42})
	UmbraProps.prop(m, "industrial_pastic_container", p(17.2, 8.4, 61.6), 0.6, {"height": 0.5})
	# The pit: a rack and a tool cart, switch boxes on its walls.
	UmbraProps.prop(m, "worn_metal_rack", p(52.5, 0, 32.8), 0.0, {"height": 1.8})
	UmbraProps.prop(m, "tool_cart", p(40.0, 0, 57.6), PI, {"height": 0.9})
	UmbraProps.wall_prop(m, "utility_box_01", p(BOUNDS[0].position.x, 0.0, 50.5), Vector3(1, 0, 0), {"height": 1.4})
	UmbraProps.wall_prop(m, "power_box_01", p(BOUNDS[0].end.x, 1.3, 38.0), Vector3(-1, 0, 0), {"width": 0.55})
	UmbraProps.wall_prop(m, "power_box_01", p(BOUNDS[0].end.x, 1.3, 53.0), Vector3(-1, 0, 0), {"width": 0.55})
	# Extinguishers at the foot of the flights.
	for flight: Dictionary in FLIGHTS:
		var low: Vector2 = flight.low
		var h: float = H[int(flight.up) - 1]
		var land: Rect2 = flight.landing
		var toward := Vector2(land.get_center().x - low.x, land.get_center().y - low.y).normalized()
		var spot := low - toward * 1.2 + Vector2(-toward.y, toward.x) * 1.0
		UmbraProps.prop(m, "korean_fire_extinguisher_01", p(spot.x, h, spot.y), atan2(toward.x, toward.y), {"height": 0.6})
	# Ferns in boxes at the ends of the greenhouses, a sign by the aquariums, coffee up top.
	for spot in [Vector3(13.4, 12.6, 22.4), Vector3(13.4, 12.6, 61.6), Vector3(78.6, 12.6, 22.4), Vector3(78.6, 12.6, 61.6)]:
		UmbraProps.own(m, "planter", o + spot, PI / 2)
	UmbraProps.prop(m, "WetFloorSign_01", p(41.0, 4.2, 29.6), 0.5, {"height": 0.62})
	# Plant boxes along the railing of the top gallery, as in Henry's picture: green over the shaft.
	var edge4: Rect2 = BOUNDS[3]
	for x in [12.0, 30.0, 62.0, 80.0]:
		UmbraProps.own(m, "planter", p(x, 16.8, edge4.end.y + 0.5), 0.0)
	for z in [20.0, 34.0, 56.0, 70.0]:
		for side in [0, 1]:
			var x := edge4.position.x - 0.5 if side == 0 else edge4.end.x + 0.5
			UmbraProps.own(m, "planter", p(x, 16.8, z), PI / 2)
	UmbraProps.prop(m, "CoffeeCart_01", p(8.0, 16.8, 86.3), PI, {"height": 0.95})
	# The company's own furniture (tools/blender_make_umbra_props.py).
	for x in [52.0, 53.0]:
		UmbraProps.own_against(m, "vending", p(x, 16.8, D - 0.22), Vector3(0, 0, -1))
	UmbraProps.own_against(m, "cooler", p(55.0, 16.8, D - 0.22), Vector3(0, 0, -1))
	for x in [3.6, 4.3, 5.0]:
		UmbraProps.own_against(m, "rack", p(x + 21.0, 16.8, 0.22), Vector3(0, 0, 1))
	UmbraProps.own(m, "kiosk", p(38.0, 16.8, 83.4), PI)

func _air() -> void:
	mist(Vector3(46.0, 6.0, 45.5), Vector3(40.0, 10.0, 34.0), 0.035, Color(0.9, 0.62, 0.6), false, 0.5)
	drift(Vector3(46.0, 10.0, 45.5), Vector3(60.0, 14.0, 56.0), 160, Color(0.9, 0.9, 0.86), {"size": 0.03, "life": 12.0, "spread": 0.08, "alpha": 0.5})

## Where they come from: holes in the roof over every ring, pits in the floor of the core.
func _ways_in() -> void:
	drop("halle", 3.5, 30.0, 1, {"land": 16.8, "shaft": 2.0})
	drop("halle", W - 3.5, 70.0, 3, {"land": 16.8, "shaft": 2.0})
	drop("halle", 20.0, 76.0, 0, {"land": 12.6, "shaft": 2.0})
	drop("halle", 72.0, 14.0, 2, {"land": 12.6, "shaft": 2.0})
	drop("halle", 30.0, 20.0, 1, {"land": 8.4, "shaft": 2.0})
	drop("halle", 64.0, 70.0, 3, {"land": 8.4, "shaft": 2.0})
	drop("halle", 27.5, 36.0, 0, {"land": 4.2, "shaft": 2.0})
	drop("halle", 64.5, 56.0, 2, {"land": 4.2, "shaft": 2.0})
	trench("halle", 35.0, 52.0, 0)
	trench("halle", 57.0, 38.0, 2)
