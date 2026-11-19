extends AreaKit
## Area: the flooded shark laboratory (after the user's concept pictures in
## D:\Games\AI Games\Nachtwache\pepepe\Nachtwache_Haifischlabor_2026-10-12). GREYBOX: the
## playable layout only; another helper builds its looks and its sharks later.
##
## A hall of 56 x 48 metres and 12 high whose floor is one deep basin. The way over it is
## low walkways of steel and concrete, their tops 20 cm over the water (SURFACE): along
## the south wall where one comes in, along the west wall, under the observation rooms
## along the north wall to the exit, and a causeway down the east side whose middle lies
## a few centimetres under water. From the west walkway a narrow connector (1.4 m) leads
## to an island in the middle with the pumps, and on to the causeway. In the north-east
## corner the pump platform lies before the way out, and a steel stair leads from it up
## to three observation rooms behind glass (level 4.2) that look down on the basin.
##
## The water: whoever leaves a walkway stands in deep water (HiveAreale: he wades slowly,
## after a moment it hurts, a jump at the edge pulls him back up). No railing keeps him
## from it - as in the pictures, most of them are gone; stumps show where they were.
## The infected never walk into it; one that is pushed in is gone (the sharks).
##
## For the helper who builds it in detail: the walkways are WALKS (rectangles of the
## frame) and slabs; the water is one basin (water()); the observation rooms are rooms
## on the level 4.2 of this piece; ports, spots, posts, caches and the stop are in info().

const SURFACE := -0.2
const BOTTOM := -2.5
## The walkways, in the frame of the piece (x, z, w, d).
const WALKS := [
	Rect2(0.2, 44.6, 55.6, 3.2),    # south, where one comes in
	Rect2(0.2, 3.2, 3.0, 41.4),     # west, along the wall
	Rect2(0.2, 0.2, 36.0, 3.0),     # north, under the observation rooms
	Rect2(36.2, 0.2, 19.6, 9.0),    # the pump platform before the way out
	Rect2(3.2, 25.2, 16.8, 1.6),    # the narrow connector to the island
	Rect2(20.0, 20.0, 14.0, 12.0),  # the island with the pumps
	Rect2(34.0, 25.2, 14.0, 1.6),   # from the island to the causeway
	Rect2(48.0, 9.2, 2.4, 35.4)     # the causeway down the east side
]
## Where the causeway lies under water (z from, to).
const SUNKEN := [20.0, 31.0]
## The open water the sharks swim in (x, z, w, d): the basin without the walkways and
## without the two flights of steps that lead up out of it.
const OPEN := [
	Rect2(3.2, 3.2, 33.0, 16.8), Rect2(36.2, 9.2, 11.8, 10.8),
	Rect2(3.2, 20.0, 16.8, 5.2), Rect2(34.0, 20.0, 14.0, 5.2),
	Rect2(3.2, 26.8, 16.8, 17.8), Rect2(34.0, 26.8, 14.0, 17.8), Rect2(20.0, 32.0, 1.0, 12.6), Rect2(23.2, 32.0, 10.8, 12.6),
	Rect2(50.4, 12.6, 5.4, 32.0)
]
## The steps up out of the water: on to the south walkway and on to the pump platform
## ([x, foot z, head z]).
const STEPS := [[22.1, 41.6, 44.6], [53.1, 12.6, 9.2]]
## The stretches of railing that are left (most of them are gone): from, to (local, on the
## walkway's edge). Behind them the sharks cannot reach anybody.
const RAILS := [[Vector3(26.0, 0, 44.66), Vector3(36.0, 0, 44.66)], [Vector3(20.06, 0, 21.0), Vector3(20.06, 0, 25.0)], [Vector3(50.34, 0, 33.0), Vector3(50.34, 0, 41.0)], [Vector3(33.94, 0, 28.0), Vector3(33.94, 0, 31.5)]]

func info() -> Dictionary:
	return {
		"id": "haifischlabor", "kind": "area", "label": "HAIFISCHLABOR", "name": "Haifischlabor (geflutet)", "class": "gross",
		"size": Vector2(56.0, 48.0), "levels": [0.0, 4.2], "mood": "water", "sharks": 2,
		"staff": ["hive_lab2", "hive_lab", "hive_worker"],
		"views": [["bild", Vector3(53, 2.2, 46.6), Vector3(24, 2.5, 8)], ["oben_sw", Vector3(4, 10.5, 45), Vector3(34, 0, 18)], ["oben_no", Vector3(52, 10.5, 3), Vector3(20, 0, 32)], ["auge_einstieg", Vector3(8, 1.62, 45.5), Vector3(27, 1, 26)], ["auge_engstelle", Vector3(4, 1.62, 26), Vector3(27, 1, 26)], ["auge_damm", Vector3(49.2, 1.62, 40), Vector3(49.2, 1, 12)], ["beobachtung", Vector3(18, 5.82, 2), Vector3(28, 0, 26)]],
		"ports": [
			{"side": SOUTH, "at": 8.0, "y": 0.0, "room": "halle", "role": "in"},
			{"side": WEST, "at": 20.0, "y": 0.0, "room": "halle", "role": "in"},
			{"side": NORTH, "at": 48.0, "y": 0.0, "room": "halle", "role": "out"},
			{"side": EAST, "at": 46.2, "y": 0.0, "room": "halle", "role": "out"}
		],
		# (v0.95, Henry) Its own riddle in every night: the key at the bottom (PuzzlePool). The
		# plain objectives below stay for the checks.
		"riddle": "Den Schlüssel vom Grund des Beckens holen",
		"events": [
			{"kind": "restore", "goal": "Die Pumpen anwerfen, damit das Schott aufgeht", "use": "[E] Pumpe anwerfen", "count": 2, "after": 20.0, "progress": "PUMPEN LAUFEN AN"},
			{"kind": "collect", "goal": "Die Sicherungen für das Schott finden", "word": "Sicherung", "use": "[E] Sicherung nehmen", "count": 3},
			{"kind": "hack", "goal": "Das Schott an der Pumpenplattform knacken lassen", "use": "[E] Schott überbrücken", "seconds": 45.0, "progress": "SCHOTT WIRD GEKNACKT", "radius": 12.0}
		],
		"spots": {
			"goal": Vector3(51.0, 0, 6.6),
			"switches": [Vector3(24.5, 0, 22.5), Vector3(31.0, 0, 29.5), Vector3(53.5, 0, 7.6)],
			"items": [Vector3(26.0, 0, 30.4), Vector3(49.2, 0, 38.0), Vector3(18.0, 4.2, 3.5), Vector3(1.7, 0, 32.0), Vector3(53.8, 0, 2.0), Vector3(6.0, 4.2, 3.0)]
		},
		"crowd": [["mauler", "mauler", "striker", "ripper", "leech"], 9, 9.0, [2, 4]],
		"posts": [["mauler", Vector3(30, 0, 46)], ["mauler", Vector3(1.7, 0, 30)], ["striker", Vector3(27, 0, 26)], ["mauler", Vector3(49.2, 0, 20)], ["ripper", Vector3(44, 0, 5)], ["mauler", Vector3(14, 0, 1.7)]],
		"strength": 7,
		"lines": {"enter": ["talk:m2_water"], "event": ["line:m2_n_taunt"]},
		"caches": [["beob_spind", "beob_w", EAST, 4.6, "spind", "BEOBACHTUNGSRAUM"], ["pumpen_kiste", "halle", EAST, 4.2, "kiste", "PUMPENPLATTFORM"]],
		"station": ["halle", SOUTH, [["cabinet", 30.0], ["bench", 33.6]]],
		"supply": [Vector3(18.0, 0, 47.2), Vector3(0, 0, -1)]
	}

func lay() -> void:
	var dark := Color(0.32, 0.34, 0.34)
	room("halle", 0.0, 0, 0, 56, 48, 12.0, "tech", {
		"floor": false, "walk": walks(_walk_inner()), "seed": Vector2(o.x + 8.0, o.z + 46.0),
		"lamps": "none"
	})
	# --- the basin and the walkways over it
	_sea()
	water(Rect2(0.2, 0.2, 55.6, 47.6), SURFACE, BOTTOM, true, true)
	shark_water(SURFACE, BOTTOM, OPEN)
	# Steps up out of the water, and the railings that are left.
	m._chunk("Stairs", false)
	for step: Array in STEPS:
		var foot := p(float(step[0]), BOTTOM, float(step[1]))
		var head := p(float(step[0]), 0.0, float(step[2]))
		m._steps(foot, head, 1.6, "betonfloor", Color(0.5, 0.5, 0.48))
		m._handrail(foot, head, 0.78)
	m._chunk("Kit", false)
	for rail: Array in RAILS:
		railing(rail[0], rail[1])
	m._chunk("Kit", false)
	for walk: Rect2 in WALKS:
		slab(walk, 0.0, "betonfloor", Color(0.56, 0.56, 0.54))
		_edges(walk)
	# The middle of the causeway lies a hand's breadth under water.
	var sunk := Rect2(48.0, float(SUNKEN[0]), 2.4, float(SUNKEN[1]) - float(SUNKEN[0]))
	m._areal_wet(r(sunk.position.x, sunk.position.y, sunk.size.x, sunk.size.y), y(0.06), y(0.0))
	# --- the island: two pumps, their housings, the console of the basin
	for spot in [Vector3(24.5, 0, 24.0), Vector3(31.0, 0, 28.0)]:
		block("plate", spot + Vector3(0, 0.9, 0), Vector3(2.6, 1.8, 1.8), Color(0.24, 0.27, 0.28))
		m._pipe(p(spot.x, 1.8, spot.z), p(spot.x, 12.0, spot.z), 0.35, Color(0.2, 0.22, 0.23), 10, "steel")
		glow(spot + Vector3(-1.32, 1.4, 0), Vector3(0.02, 0.1, 0.1), Color("ffb347"), 4.0)
	block("plate", Vector3(27.0, 0.6, 21.2), Vector3(3.0, 1.2, 0.8), Color(0.2, 0.22, 0.24))
	light(Vector3(27.0, 3.0, 26.0), Color("ffcf8a"), 2.2, 11.0, 0.05)
	# --- the pump platform: the big pump, its console, a short rail before the machine
	block("plate", Vector3(41.0, 1.0, 7.4), Vector3(5.0, 2.0, 2.4), Color(0.22, 0.24, 0.25))
	block("plate", Vector3(51.0, 0.6, 8.6), Vector3(3.0, 1.2, 0.8), Color(0.2, 0.22, 0.24))
	railing(Vector3(38.2, 0, 8.9), Vector3(43.8, 0, 8.9))
	light(Vector3(46.0, 3.4, 5.0), Color("ffcf8a"), 2.4, 12.0, 0.03)
	# --- the observation rooms over the north strip, behind glass, and the stair up to them
	var looks := {"look": {"light": Color("e2f6ff"), "energy": 2.6}}
	# (They begin at the face of the hall's wall, which is theirs on that side.)
	room("beob_w", 4.2, 0.2, 0.2, 11.8, 6.8, 3.2, "lab", _with(looks, {"bare": [NORTH, WEST]}))
	room("beob_m", 4.2, 12, 0.2, 12, 6.8, 3.2, "lab", _with({"look": {"light": Color("ff5a52"), "energy": 2.4}}, {"bare": [NORTH]}))
	room("beob_o", 4.2, 24, 0.2, 12, 6.8, 3.2, "lab", _with(looks, {"bare": [NORTH]}))
	door("beob_w", "beob_m", 1.8, 1.8, {"kind": "slide"})
	door("beob_m", "beob_o", 1.8, 1.8, {"kind": "slide"})
	opening("beob_o", EAST, 1.7, 2.0, {"kind": "frame"})
	for name in ["beob_w", "beob_m", "beob_o"]:
		var room_x := {"beob_w": 0.0, "beob_m": 12.0, "beob_o": 24.0}[name] as float
		pane(name, SOUTH, room_x + 6.0, 10.0, 0.9, 2.7, "glass")
	m._chunk("Kit", false)
	m._deck_stairs(p(44.0, 0, 1.7), p(36.8, 4.2, 1.7), lv(0.0), lv(4.2), p(45.2, 0, 1.7), p(35.0, 4.2, 1.7))
	# (The landing ends at the head of the flight: reaching 0.1 m over it, it stood as an edge
	# over the top step.)
	slab(Rect2(36.0, 0.4, 0.8, 2.6), 4.2, "tread", Color(0.42, 0.44, 0.46), 0.2)
	for x in [3.0, 15.0, 27.0, 35.4]:
		post(Vector2(x, 6.7), 4.2, 0.4)
	for name in ["beob_w", "beob_m", "beob_o"]:
		var middle: Vector2 = (m.room_of[n(name)].outer as Rect2).get_center()
		m._desk(Vector3(middle.x - 2.0, y(4.2), middle.y - 1.2), PI, m.random.randi_range(1, 5))
		m._office_chair(Vector3(middle.x + 1.5, y(4.2), middle.y), m.random.randf() * TAU, m.random.randf() < 0.5)
	# --- light at the walkways: warm lamps on the walls, low
	for spot in [Vector3(10, 2.4, 47.7), Vector3(30, 2.4, 47.7), Vector3(46, 2.4, 47.7), Vector3(0.3, 2.4, 12), Vector3(0.3, 2.4, 36), Vector3(55.7, 2.4, 20), Vector3(55.7, 2.4, 36)]:
		var into := Vector3(-0.5 if spot.x > 50 else (0.5 if spot.x < 1 else 0.0), 0, -0.5 if spot.z > 47 else 0.0)
		glow(spot, Vector3(0.2, 0.26, 0.2), Color("ffc27a"), 7.0)
		m._part("plate", o + spot + Vector3(0, 0.17, 0), Vector3(0.3, 0.06, 0.3), Color("2a2620"))
		light(spot + into * 1.2, Color("ffb866"), 1.8, 9.0, 0.04, 0.7)
	_mood()
	stencil("halle", NORTH, 48.0, 5.0, "AUSGANG", 110, Color(0.6, 0.5, 0.2))
	stencil("halle", SOUTH, 30.0, 6.5, "BECKEN  B-7", 260, Color(0.42, 0.5, 0.5))
	stencil("halle", WEST, 24.0, 6.5, "VORSICHT  ·  TIEFES WASSER", 90, Color(0.6, 0.5, 0.2))
	# --- ways in: out of the walls at the walkways, from the roof on to them
	hole("halle", SOUTH, 40.0, "pipes")
	hole("halle", WEST, 38.0, "breach")
	hole("halle", WEST, 9.0, "vent")
	duct("halle", SOUTH, 50.0, {"sill": 2.6, "trunk": 5.0})
	drop("halle", 12.0, 46.2, 1, {"shaft": 2.0})
	drop("halle", 1.7, 14.0, 2, {"shaft": 2.0})
	drop("halle", 27.0, 30.5, 3, {"shaft": 2.0})
	drop("halle", 49.2, 40.0, 0, {"shaft": 2.0})
	drop("beob_m", 18.0, 3.0, 1)
	drop("beob_o", 30.0, 4.0, 0)
	point("goal", Vector3(51.0, 0, 6.6))
	point("middle", Vector3(27.0, 0, 26.0))

## The walkways as walk rectangles: a quarter of a metre inside their edges (nobody is led
## along the very edge of the water), a little longer at their ends so that they reach
## into the walkways they meet, and never into a wall.
func _walk_inner() -> Array:
	var out: Array = []
	var hall := Rect2(0.64, 0.64, 54.72, 46.72)
	for walk: Rect2 in WALKS:
		var nav := walk.grow(-0.25)
		if walk.size.x >= walk.size.y * 2.0:
			nav = Rect2(walk.position.x - 0.5, walk.position.y + 0.25, walk.size.x + 1.0, walk.size.y - 0.5)
		elif walk.size.y >= walk.size.x * 2.0:
			nav = Rect2(walk.position.x + 0.25, walk.position.y - 0.5, walk.size.x - 0.5, walk.size.y + 1.0)
		out.append(nav.intersection(hall))
	return out

## The edge of a walkway: a yellow line, and a few stumps of the railing that was there.
func _edges(walk: Rect2) -> void:
	var long_x := walk.size.x >= walk.size.y
	for side in [-1.0, 1.0]:
		var a := p(walk.position.x, 0.0, walk.get_center().y + side * (walk.size.y * 0.5 - 0.06)) if long_x else p(walk.get_center().x + side * (walk.size.x * 0.5 - 0.06), 0.0, walk.position.y)
		var b := p(walk.end.x, 0.0, walk.get_center().y + side * (walk.size.y * 0.5 - 0.06)) if long_x else p(walk.get_center().x + side * (walk.size.x * 0.5 - 0.06), 0.0, walk.end.y)
		m._stripe(a, b, 0.08, Color("b8961e"))
		var count := int(a.distance_to(b) / 7.0)
		for k in range(count):
			if m.random.randf() < 0.55:
				continue
			var at := a.lerp(b, (k + 0.5) / maxf(1.0, count))
			var tall := m.random.randf_range(0.2, 0.9)
			m._part("plate", at + Vector3(0, tall * 0.5, 0), Vector3(0.06, tall, 0.06), Color("4a4030"))

static func _with(base: Dictionary, extra: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	out.merge(extra, true)
	return out

## The water of the basin, lit from below: the facility's water (HiveCore.FLOOD) with a
## teal glow of its own that the swell breaks up, brighter round the lamps in the basin.
const SEA := """shader_type spatial;
render_mode cull_back, shadows_disabled;
uniform sampler2D ripples : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.01, 0.06, 0.07);
uniform vec3 body : source_color = vec3(0.0, 0.1, 0.11);
uniform float floor_y = -9.6;
uniform vec4 lamps[8];
uniform vec4 tints[8];
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float depth = world.y - floor_y;
	if (depth < 0.006) {
		discard;
	}
	vec3 a = texture(ripples, world.xz * 0.19 + vec2(TIME * 0.011, TIME * 0.016)).rgb * 2.0 - 1.0;
	vec3 b = texture(ripples, world.xz * 0.43 + vec2(-TIME * 0.019, TIME * 0.008)).rgb * 2.0 - 1.0;
	vec2 tilt = (a.xy + b.xy) * 0.05;
	vec3 up = normalize(vec3(tilt.x, 1.0, tilt.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	float shore = smoothstep(0.006, 0.08, depth);
	ALBEDO = mix(vec3(0.045, 0.06, 0.06), deep, shore);
	ROUGHNESS = mix(0.22, 0.03, shore);
	METALLIC = 0.0;
	SPECULAR = 0.9;
	float c = texture(ripples, world.xz * 0.7 + vec2(TIME * 0.03, -TIME * 0.02)).r;
	float caustic = smoothstep(0.45, 0.8, c + (a.x + b.y) * 0.25);
	vec3 glow = body * (0.45 + 0.9 * caustic);
	for (int i = 0; i < 8; i++) {
		float reach = lamps[i].w;
		if (reach > 0.0) {
			vec2 off = world.xz - lamps[i].xz;
			glow += tints[i].rgb * tints[i].a * exp(-dot(off, off) / (reach * reach)) * (0.7 + 0.6 * caustic);
		}
	}
	EMISSION = glow * shore;
}
"""
## The lamps in the basin, under the water (local x, z), and their colours.
const DEEP_LAMPS := [Vector2(8, 22), Vector2(14, 40), Vector2(26, 36), Vector2(40, 30), Vector2(44, 12), Vector2(30, 8), Vector2(18, 10), Vector2(52, 30)]
const DEEP_TINTS := [Color("3affd8"), Color("2ad8ff"), Color("5aff8a"), Color("2ad8ff"), Color("3affd8"), Color("2ad8ff"), Color("5aff8a"), Color("3affd8")]

## The water's own material, made before the basin is (HiveAreale.water takes the one
## that is there for its depth).
func _sea() -> void:
	var shader := Shader.new()
	shader.code = SEA
	var sea := ShaderMaterial.new()
	sea.shader = shader
	sea.set_shader_parameter("ripples", (m.mats["flood"] as ShaderMaterial).get_shader_parameter("ripples"))
	sea.set_shader_parameter("floor_y", y(BOTTOM))
	var spots: Array[Vector4] = []
	var tints: Array[Vector4] = []
	for k in range(DEEP_LAMPS.size()):
		var at: Vector2 = DEEP_LAMPS[k]
		var tint: Color = DEEP_TINTS[k]
		spots.append(Vector4(o.x + at.x, 0.0, o.z + at.y, 1.3))
		tints.append(Vector4(tint.r, tint.g, tint.b, 0.65))
	sea.set_shader_parameter("lamps", spots)
	sea.set_shader_parameter("tints", tints)
	m.mats["flood_%.2f" % y(BOTTOM)] = sea

## The light and the air of the hall (after the user's pictures hai.jpeg and the shark lab
## set): deep teal water lit from below, a few hard white cones from hanging lamps
## through the mist, red warning lights high up, warm amber lamps along the walkways and
## the observation windows lit above.
func _mood() -> void:
	m._chunk("Kit", false)
	# The lamps under the water: they light the walkways' edges and the walls from below.
	for k in range(DEEP_LAMPS.size()):
		var at: Vector2 = DEEP_LAMPS[k]
		light(Vector3(at.x, SURFACE - 0.4, at.y), DEEP_TINTS[k], 1.5, 8.0, 0.0, 0.5)
	# Hanging lamps, hard white cones through the mist.
	for spot in [Vector3(27.0, 7.2, 26.0), Vector3(14.0, 7.6, 12.0), Vector3(42.0, 7.4, 17.0), Vector3(12.0, 7.4, 36.0), Vector3(40.0, 7.8, 38.0)]:
		m._pipe(p(spot.x, spot.y + 0.2, spot.z), p(spot.x, 12.0, spot.z), 0.015, Color("101010"), 4, "plain")
		m.batch.cylinder(m.mats["steel"], p(spot.x, spot.y - 0.05, spot.z), 0.42, 0.12, 0.3, Color("23272a"), 12)
		glow(Vector3(spot.x, spot.y - 0.06, spot.z), Vector3(0.5, 0.02, 0.5), Color("eaf8ff"), 7.0)
		var beam := cone(Vector3(spot.x, spot.y - 0.1, spot.z), Vector3.DOWN, Color("dff2ff"), 11.0, 14.0, 38.0, 3.0)
		beam.spot_attenuation = 0.7
	# Trusses under the roof, chains with hooks from them.
	for z in [10.0, 22.0, 34.0]:
		truss(Vector3(0.3, 11.8, z), Vector3(55.7, 11.8, z), 1.0)
	for spot in [Vector3(20.0, 10.8, 22.0), Vector3(36.0, 10.8, 34.0), Vector3(46.0, 10.8, 10.0)]:
		chain(spot, m.random.randf_range(3.4, 5.0))
	# Red warning lights high on the walls; two of them pulse.
	var k := 0
	for spot in [Vector3(0.3, 9.4, 8.0), Vector3(0.3, 9.4, 30.0), Vector3(55.7, 9.4, 14.0), Vector3(55.7, 9.4, 36.0), Vector3(20.0, 9.4, 47.7), Vector3(40.0, 9.4, 47.7), Vector3(8.0, 9.4, 0.3), Vector3(30.0, 9.4, 0.3)]:
		var into := Vector3(0.6 if spot.x < 1.0 else (-0.6 if spot.x > 55.0 else 0.0), 0, 0.6 if spot.z < 1.0 else (-0.6 if spot.z > 47.0 else 0.0))
		glow(spot + into * 0.15, Vector3(0.26, 0.2, 0.26), Color("ff2a1e"), 7.0)
		var red := light(spot + into * 1.2, Color("ff2a20"), 1.2, 7.0, 0.0, 1.6)
		if k % 4 == 1:
			pulse(red, 0.2, 1.8, 1.6)
		k += 1
	# Mist low over the water, and pipes along the walls.
	mist(Vector3(28.0, 0.5, 24.0), Vector3(55.0, 1.4, 47.0), 0.08, Color(0.72, 0.92, 0.92), false, 0.5)
	# A cold light from high up keeps the walls and the walkways in sight.
	for spot in [Vector3(14.0, 9.5, 24.0), Vector3(42.0, 9.5, 24.0), Vector3(28.0, 9.5, 40.0)]:
		light(spot, Color("9fd8e0"), 2.6, 24.0, 0.0, 0.8)
	for x in [0.5, 55.5]:
		m._pipe(p(x, 3.4, 0.6), p(x, 3.4, 47.4), 0.2, Color("2c3234"), 10, "steel")
		m._pipe(p(x, 9.0, 0.6), p(x, 9.0, 47.4), 0.3, Color("2a2f31"), 10, "steel")
	# Cables over the walkway where one comes in, and from the pumps to the island's edge.
	for pair in [[Vector3(4.0, 0.0, 47.4), Vector3(14.0, 0.0, 45.4)], [Vector3(20.0, 0.0, 47.5), Vector3(28.0, 0.0, 45.0)], [Vector3(38.0, 0.0, 47.4), Vector3(46.0, 0.0, 45.6)], [Vector3(24.5, 0.0, 25.0), Vector3(21.0, 0.0, 30.5)], [Vector3(31.0, 0.0, 29.0), Vector3(33.0, 0.0, 22.0)]]:
		cable(pair[0], pair[1], 0.6)
