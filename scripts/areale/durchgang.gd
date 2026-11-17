extends AreaKit
## (v0.94, Henry: "immer nur Aufzüge ist langweilig") A short passage straight out of a room
## of the old map into a chain of areas: no lift, a few metres of corridor behind a gate
## in the old room's wall (HiveLayout.DOORS), and at its far end the way on into the first
## transition. It stands at the head of a chain where a lift's twin would stand; it runs
## west or east (its ports at both ends serve either way). The gate itself is made by
## HiveMap (_lay_walk_ins); the way on is the piece's "_out" port.

const LONG := 18.0
const WIDE := 4.4

func info() -> Dictionary:
	return {
		"id": "durchgang", "kind": "door", "label": "DURCHGANG", "name": "Durchgang", "class": "klein",
		"size": Vector2(LONG, WIDE), "levels": [0.0], "mood": "cold",
		"ports": [
			{"side": EAST, "at": WIDE * 0.5, "y": 0.0, "room": "gang", "role": "both"},
			{"side": WEST, "at": WIDE * 0.5, "y": 0.0, "room": "gang", "role": "both"}
		],
		"views": [["gang", Vector3(LONG - 1.0, 1.62, WIDE * 0.5), Vector3(0.0, 1.4, WIDE * 0.5)]]
	}

func lay() -> void:
	room("gang", 0.0, 0.0, 0.0, LONG, WIDE, 3.6, "panel", {"lamps": "none", "look": {"stripe": Color("c9a227")}})
	m._chunk("Kit", false)
	m._passage(n("gang"), {"step": 5.0, "energy": 2.2, "reach": 9.0, "dead": [1], "lines": [[-0.9, Color("c9a227")], [0.9, Color("c9a227")]], "tray": NORTH})
	# Crates left in it, pipes along the north wall.
	block("steel", Vector3(LONG - 3.6, 0.45, 0.8), Vector3(1.2, 0.9, 0.9), Color("4a5258"))
	block("steel", Vector3(4.4, 0.35, WIDE - 0.7), Vector3(1.0, 0.7, 0.8), Color("5a4a36"))
	m._pipe(p(0.3, 2.9, 0.25), p(LONG - 0.3, 2.9, 0.25), 0.07, Color("4a5a50"), 8, "steel")
	m._pipe(p(0.3, 3.15, 0.25), p(LONG - 0.3, 3.15, 0.25), 0.05, Color("6a4a2a"), 8, "steel")
	var gate: Dictionary = HiveLayout.DOORS.get(str(piece.get("door", "")), {})
	stencil("gang", SOUTH, LONG * 0.5, 2.2, str(gate.get("title", "DURCHGANG")), 110, Color(0.78, 0.6, 0.2))
	point("mid", Vector3(LONG * 0.5, 0, WIDE * 0.5))
	var from_east := int((piece.get("in", {}) as Dictionary).get("side", EAST)) == EAST
	point("in", Vector3(LONG - 1.0 if from_east else 1.0, 0, WIDE * 0.5))
