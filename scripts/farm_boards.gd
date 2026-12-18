class_name FarmBoards
extends Node3D
## (v1.01, Henry: the boards of the farmhouse must not simply vanish when a round opens a
## part of it.) Everything that is nailed across an opening of the farm:
##   - The boards of the closed parts (CabinMap gates "wing" and "upper") come off one by
##     one, by hand. At StoryDirector.AREA_ROUNDS a route can already be free,
##     partly boarded or still complete. With the tools from the workshop or yard the
##     survivor prises the boards off while [E] is held. The first opening that is free
##     opens the part, the others keep their boards until somebody takes them away.
##   - Loose boards lie about the yard (pickups "boards+"). With them and the hammer the
##     survivor nails doorways shut himself, in the cellar too - there with fewer boards.
##   - The infected go round a boarded doorway if the way is short, or tear it down; the
##     C.R.U. kicks it in, a Crusher or a Juggernaut walks through it, a blast clears it.
## In a co-op match the host decides; a guest asks (NetLink.ask_planks) and both show what
## comes of it (present). Boards in the hands are each player's own, the tool is shared.

## The openings. `at`: the middle of the threshold, on the face of the wall the boards are
## nailed to; `yaw`: where that face looks; `wide`, `high`: the opening; `over`: how far
## boards reach past it; `mid`: how far behind the boards the middle of the wall is;
## `most`: how many boards it takes; `gate`: the barrier of the map that stands there;
## `stair`: the flight that begins right behind it.
const SLOTS := [
	{"id": "wing_hall", "at": Vector3(4.85, 0, 3.25), "yaw": -PI / 2, "wide": 3.5, "high": 2.5, "over": 0.3, "mid": 0.15, "most": 5, "gate": ["wing", 0], "rows": 7},
	{"id": "wing_supply", "at": Vector3(8.75, 0, -3.15), "yaw": PI, "wide": 2.5, "high": 2.35, "over": 0.3, "mid": 0.15, "most": 5, "gate": ["wing", 1], "rows": 6},
	{"id": "wing_side", "at": Vector3(13.22, 0, -1.62), "yaw": PI / 2, "wide": 1.9, "high": 2.3, "over": 0.2, "mid": 0.22, "most": 5, "gate": ["wing", 2], "rows": 6},
	{"id": "stairs", "at": Vector3(3.04, 0, -7.9), "yaw": PI / 2, "wide": 1.84, "high": 2.2, "over": 0.22, "mid": 0.1, "most": 4, "gate": ["upper", 0], "rows": 6, "stair": 0},
	{"id": "outer_gate", "at": Vector3(14.15, 0, -8.74), "yaw": PI, "wide": 1.8, "high": 2.1, "over": 0.0, "mid": 0.0, "most": 0, "gate": ["upper", 1], "rows": 0, "stair": 1},
	{"id": "front", "at": Vector3(0, 0, 8.84), "yaw": PI, "wide": 2.0, "high": 2.4, "over": 0.16, "mid": 0.16, "most": 5},
	{"id": "back", "at": Vector3(-3.5, 0, -8.84), "yaw": 0.0, "wide": 2.0, "high": 2.35, "over": 0.16, "mid": 0.16, "most": 5},
	{"id": "breach", "at": Vector3(-12.84, 0, -4.75), "yaw": PI / 2, "wide": 2.5, "high": 2.5, "over": 0.25, "mid": 0.16, "most": 5},
	{"id": "dining", "at": Vector3(-4.85, 0, 3.25), "yaw": PI / 2, "wide": 3.5, "high": 2.5, "over": 0.2, "mid": 0.15, "most": 5},
	{"id": "kitchen", "at": Vector3(-4.85, 0, -5.5), "yaw": PI / 2, "wide": 2.0, "high": 2.4, "over": 0.2, "mid": 0.15, "most": 5},
	{"id": "supply", "at": Vector3(4.85, 0, -5.5), "yaw": -PI / 2, "wide": 2.0, "high": 2.4, "over": 0.2, "mid": 0.15, "most": 5},
	{"id": "cellar_door", "at": Vector3(-2.64, 0, -7.9), "yaw": -PI / 2, "wide": 1.6, "high": 2.6, "over": 0.14, "mid": 0.1, "most": 3, "stair": 2, "needs": "cellar"},
	{"id": "cellar_way", "at": Vector3(4.5, 1.0, -13.64), "yaw": 0.0, "wide": 1.9, "high": 2.5, "over": 0.14, "mid": 0.16, "most": 3, "needs": "cellar"},
	{"id": "tunnel", "at": Vector3(0, 1.0, -25.0), "yaw": 0.0, "wide": 2.2, "high": 2.4, "over": -0.02, "mid": 0.1, "most": 3, "needs": "tunnel"}
]
## (A place with y 1 in the table stands on the floor of the cellar.)

## Seconds [E] is held for one board: to prise it off, to nail it on, to break the lock.
const PRY := 0.75
const NAIL := 1.1
const LOCK := 1.6
## When the hammer comes down while a board is nailed on, as shares of NAIL.
const BLOWS := [0.3, 0.62, 0.94]
## Boards a survivor can carry, and how many lie in one pile.
const CARRY := 6
const PILE := 3
## What one board stands: three blows of a Mauler.
const BOARD_HEALTH := 27.0
## The boards of the house itself count from here (those nailed on later from 0).
const OLD := 100
## A walker rather goes round than through: metres a board counts as, in a doorway (the
## grid's cells are half a metre) and at the foot of a flight.
const BOARD_WAY := 2.5
## Who does not stop at boards.
const HEAVY := ["crusher", "juggernaut", "bear", "bio_brute", "bio_beast", "boss", "harvester", "boner", "aberration", "amalgam"]
const KICK := 0.9
const DEBRIS_MOST := 30
## Where the tool lies: on the workbench in the workshop.
const BENCH := Vector3(-28.62, 0.985, -25.3)
const REACH := 1.9
const MELEE_VIEW := preload("res://scripts/melee_view.gd")

var game: Node3D
var slots: Array[Dictionary] = []
## The tool has been taken from the workbench (by either player).
var has_tool := false
## Boards this player carries.
var stock := 0
## Old boards he has prised off tonight.
var prised := 0
## Areas whose nails have come loose.
var loose: Dictionary = {}
## Numbers of the slots that have boards on them and stand in somebody's way.
var standing: Array[int] = []
var tool_at := BENCH
var bench: Node3D
var debris: Node3D
## What the survivor is doing: {"kind", "slot", "index"} and how far along (0 to 1).
var act: Dictionary = {}
var progress := 0.0
var wait_left := 0.0
var need_let_go := false
var ghost: Node3D
## Seconds until whoever pushes against boards kicks again, by body.
var kicks: Dictionary = {}
var friends_left := 0.0
## What the host told a guest before the guest's own house had been closed.
var told: Array = []
static var wood: Array = []
static var steel: Material
## The tools in his hands.
var views: Dictionary = {}
var raised := 0.0
var shown := ""

func _ready() -> void:
	debris = Node3D.new()
	debris.name = "Debris"
	add_child(debris)

func on_farm() -> bool:
	return game.farm_events.on_farm()

# ---------------------------------------------------------------- the openings

func _build() -> void:
	if not slots.is_empty():
		return
	var map: CabinMap = game.farm
	for number in range(SLOTS.size()):
		var entry: Dictionary = (SLOTS[number] as Dictionary).duplicate()
		var at: Vector3 = entry.at
		entry.level = 2 if at.y > 0.5 else 0
		entry.frame = Transform3D(Basis(Vector3.UP, float(entry.yaw)), Vector3(at.x, map.level_height(entry.level), at.z))
		entry.back = (entry.frame as Transform3D).affine_inverse()
		entry.planks = {}
		entry.opened = false
		var body := StaticBody3D.new()
		body.name = "Boards_" + str(entry.id)
		body.collision_layer = 0
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(float(entry.wide) + 0.1, float(entry.high) + 0.1, 0.22)
		shape.shape = box
		shape.position = Vector3(0, float(entry.high) * 0.5, -float(entry.mid) * 0.5)
		body.add_child(shape)
		add_child(body)
		body.global_transform = entry.frame
		entry.body = body
		entry.cells = _cells(map, entry)
		slots.append(entry)
	_build_bench()

## The cells of the path finder in the doorway: one row of them, in the middle of the wall.
func _cells(map: CabinMap, slot: Dictionary) -> Array:
	var out: Array = []
	if int(slot.get("stair", -1)) >= 0:
		return out
	var grid: AStarGrid2D = map.navigation[int(slot.level)]
	var middle: Vector3 = slot.frame.origin
	for dx in range(-6, 7):
		for dz in range(-6, 7):
			var cell := Vector2i(roundi(middle.x / CabinMap.CELL) + dx, roundi(middle.z / CabinMap.CELL) + dz)
			var here: Vector3 = slot.back * Vector3(cell.x * CabinMap.CELL, middle.y, cell.y * CabinMap.CELL)
			if absf(here.x) <= float(slot.wide) * 0.5 + 0.3 and absf(here.z + float(slot.mid)) <= 0.251 and grid.is_in_boundsv(cell):
				out.append(cell)
	return out

func slot_of(id: String) -> int:
	for number in range(slots.size()):
		if str(slots[number].id) == id:
			return number
	return -1

func count(number: int) -> int:
	return (slots[number].planks as Dictionary).size()

func _gate(slot: Dictionary) -> Dictionary:
	return game.farm.gates[slot.gate[0]][int(slot.gate[1])] if slot.has("gate") else {}

## Still part of a closed area: the map's own barrier stands there.
func _shut(slot: Dictionary) -> bool:
	return slot.has("gate") and not slot.opened and game.farm.is_locked(str(slot.gate[0]))

## Whether an opening is there at all for whoever wants to nail something across it: the
## cellar's only once the cellar is open.
func _there(slot: Dictionary) -> bool:
	if slot.id == "breach" and game.farm_events.siege.broken.has(0):
		return false
	return not slot.has("needs") or bool(game.farm.area_open.get(slot.needs, true))

## The body in the way, the detours and the list of what stands, after a change.
func _refresh(number: int) -> void:
	var slot: Dictionary = slots[number]
	var boards := count(number)
	var stands: bool = boards > 0 and not _shut(slot)
	(slot.body as StaticBody3D).collision_layer = CabinMap.RAIL_LAYER if stands else 0
	var map: CabinMap = game.farm
	var grid: AStarGrid2D = map.navigation[int(slot.level)]
	for cell: Vector2i in slot.cells:
		grid.set_point_weight_scale(cell, 1.0 + (boards * BOARD_WAY / CabinMap.CELL if stands else 0.0))
	if slot.has("stair"):
		# (Nobody tears down the barred gate at the outer stairs: it is in nobody's way.)
		map.stairs[int(slot.stair)]["bar"] = (INF if int(slot.most) == 0 else boards * BOARD_WAY) if stands else 0.0
	standing.erase(number)
	if stands and int(slot.most) > 0:
		standing.append(number)

# ---------------------------------------------------------------- the night

## Everything as it was before the first night: no boards of ours, the tool gone.
func clear() -> void:
	_drop_work()
	_place_tool(BENCH)
	has_tool = false
	stock = 0
	prised = 0
	loose.clear()
	told = []
	kicks.clear()
	for piece in debris.get_children():
		piece.queue_free()
	for number in range(slots.size()):
		_strip(number)
		slots[number].opened = false
		_refresh(number)
		var gate := _gate(slots[number])
		if gate.get("boards") != null:
			(gate.boards as Node3D).show()
	if bench != null:
		bench.hide()

func bury_door() -> void:
	var number := slot_of("breach")
	if number < 0:
		return
	if act.get("slot",-1) == number:
		_drop_work()
	_strip(number)
	_refresh(number)

func _strip(number: int) -> void:
	var planks: Dictionary = slots[number].planks
	for index in planks:
		if is_instance_valid(planks[index].node):
			planks[index].node.queue_free()
	planks.clear()

## Alternate positions are reachable from the starting yard before any gate opens.
func night_begins() -> void:
	if not on_farm():
		return
	_build()
	bench.visible = not has_tool
	if game.net.joined or game.check_mode or game.sandbox.on:
		return
	if game.story.enabled and randf() < 0.62:
		var spot: Vector3 = game.mission._spot([BENCH],12.0,2)
		_emit("tool_at", [spot + Vector3.UP*0.42])
	# One pile beside the workshop and two elsewhere.
	game.drop_pickup(Vector3(-26.0, 0, -20.6), "boards+")
	_lay_piles(2)

## A round begins: boards lie about again.
func round_begins(_number: int) -> void:
	if not on_farm() or game.net.joined or game.check_mode or game.sandbox.on:
		return
	_lay_piles(2)

func _lay_piles(amount: int) -> void:
	var lying: int = game.drops._lying("boards+")
	var taken: Array = []
	for i in range(mini(amount, 4 - lying)):
		var spot: Vector3 = game.mission._spot(taken, 16.0, 1)
		taken.append(spot)
		game.drop_pickup(spot, "boards+")

## The story has closed the house: the map's boards make room for ours, which look the
## same and come off one by one.
func take_over() -> void:
	if not on_farm():
		return
	_build()
	loose.clear()
	for number in range(slots.size()):
		var slot: Dictionary = slots[number]
		_strip(number)
		slot.opened = false
		if slot.has("gate") and game.farm.is_locked(str(slot.gate[0])):
			_dress(number)
		_refresh(number)
	if game.net.joined and not told.is_empty():
		_adopt(told)

## The old boards of a slot (all of them, or those in `only`).
func _dress(number: int, only: Array = []) -> void:
	var slot: Dictionary = slots[number]
	var gate := _gate(slot)
	if gate.get("boards") != null:
		(gate.boards as Node3D).hide()
	if int(slot.rows) == 0:
		# The barred gate: its padlock is what has to go.
		if only.is_empty() or OLD in only:
			slot.planks[OLD] = {"node": null, "health": BOARD_HEALTH, "rest": Transform3D(Basis.IDENTITY, Vector3(-0.85, 0.9, 0)), "size": Vector3(0.3, 0.3, 0.1)}
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = 51006 + number
	var wide := float(slot.wide)
	var high := float(slot.high)
	for i in range(int(slot.rows)):
		var y := 0.28 + (high - 0.5) * i / maxf(1.0, int(slot.rows) - 1.0) + dice.randf_range(-0.05, 0.05)
		var reach := dice.randf_range(0.1, float(slot.over))
		var size := Vector3(wide + reach * 2.0, dice.randf_range(0.14, 0.2), 0.032)
		var rest := Transform3D(Basis(Vector3.BACK, deg_to_rad(dice.randf_range(-3.5, 3.5))), Vector3(0, y, dice.randf_range(-0.004, 0.004)))
		if only.is_empty() or OLD + i in only:
			_plank(number, OLD + i, rest, size, i)
	for k in range(2):
		var lean := (1.0 if k == 0 else -1.0) * atan2(high - 0.7, wide)
		var index := OLD + int(slot.rows) + k
		if only.is_empty() or index in only:
			_plank(number, index, Transform3D(Basis(Vector3.BACK, lean), Vector3(0, high * 0.5, 0.036 + 0.033 * k)), Vector3(Vector2(wide, high - 0.7).length() + 0.1, 0.16, 0.03), index)

## Where the survivor's own boards go: the middle first, then above and below, one across.
func _place(slot: Dictionary, index: int) -> Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7301 + slots.find(slot) * 17 + index
	var wide := float(slot.wide)
	var high := float(slot.high)
	var reach := float(slot.over) * dice.randf_range(0.6, 1.0)
	if index == 3:
		var lean := atan2(high * 0.5, wide)
		return [Transform3D(Basis(Vector3.BACK, lean), Vector3(0, high * 0.52, 0.04)), Vector3(Vector2(wide, high * 0.5).length() + 0.05, 0.17, 0.03)]
	var y: float = [0.46, 0.68, 0.23, 0.0, 0.87][index] * high + dice.randf_range(-0.05, 0.05)
	return [Transform3D(Basis(Vector3.BACK, deg_to_rad(dice.randf_range(-5.0, 5.0))), Vector3(0, y, 0)), Vector3(wide + reach * 2.0, dice.randf_range(0.17, 0.21), 0.032)]

# ---------------------------------------------------------------- boards

static func _materials() -> void:
	if not wood.is_empty():
		return
	for tint: Color in [Color(0.62, 0.5, 0.38), Color(0.52, 0.43, 0.34), Color(0.7, 0.56, 0.41), Color(0.46, 0.39, 0.32)]:
		# (Not the material of the walls: that one lies in the world, and would swim over a
		# board that moves.)
		var paint := StandardMaterial3D.new()
		paint.albedo_texture = load("res://assets/surfaces/farm/siding_albedo.jpg")
		paint.normal_enabled = true
		paint.normal_texture = load("res://assets/surfaces/farm/siding_normal.jpg")
		paint.roughness = 0.86
		paint.albedo_color = tint * 1.5
		paint.uv1_triplanar = true
		paint.uv1_scale = Vector3.ONE * 0.6
		paint.uv1_offset = Vector3(wood.size() * 0.31, wood.size() * 0.17, 0)
		wood.append(paint)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("2a2826")
	iron.roughness = 0.55
	iron.metallic = 0.7
	steel = iron

## One board: the wood with a split end, and four nails.
static func _board(size: Vector3, tone: int, nails: bool) -> Node3D:
	_materials()
	var root := Node3D.new()
	var batch := MeshBatch.new()
	var paint: Material = wood[tone % wood.size()]
	batch.box(paint, Vector3.ZERO, size)
	# (The ends are never sawn straight.)
	var stub := 0.05 + 0.03 * (tone % 3)
	batch.box(paint, Vector3(size.x * 0.5 + stub * 0.5, size.y * 0.2, 0), Vector3(stub, size.y * 0.55, size.z * 0.96))
	batch.box(paint, Vector3(-size.x * 0.5 - stub * 0.4, -size.y * 0.18, 0), Vector3(stub * 0.8, size.y * 0.5, size.z * 0.96))
	if nails:
		for edge in [-1.0, 1.0]:
			for y in [-0.032, 0.034]:
				batch.box(steel, Vector3(edge * (size.x * 0.5 - 0.07), y, size.z * 0.5 + 0.004), Vector3(0.016, 0.016, 0.01))
	batch.commit(root, "Board", true)
	return root

func _plank(number: int, index: int, rest: Transform3D, size: Vector3, tone: int) -> void:
	var slot: Dictionary = slots[number]
	var node := _board(size, tone + number, true)
	node.name = "Plank_%d_%d" % [number, index]
	add_child(node)
	node.global_transform = (slot.frame as Transform3D) * rest
	slot.planks[index] = {"node": node, "health": BOARD_HEALTH, "rest": rest, "size": size, "tone": tone + number}

## The outermost board: the one that comes off next.
func _outer(number: int) -> int:
	var best := -1
	for index in slots[number].planks:
		best = maxi(best, int(index))
	return best

## A board, or a piece of one, that falls to the ground and stays there.
func _throw(at: Transform3D, size: Vector3, tone: int, push: Vector3) -> void:
	if debris.get_child_count() >= DEBRIS_MOST:
		debris.get_child(0).queue_free()
	var piece := RigidBody3D.new()
	piece.collision_layer = 0
	piece.collision_mask = 1
	piece.mass = 3.0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size + Vector3(0, 0, 0.01)
	shape.shape = box
	piece.add_child(shape)
	piece.add_child(_board(size, tone, true))
	debris.add_child(piece)
	piece.global_transform = at
	piece.linear_velocity = push
	piece.angular_velocity = Vector3(randf_range(-2.5, 2.5), randf_range(-1.5, 1.5), randf_range(-2.5, 2.5))
	var rest := piece.create_tween()
	rest.tween_interval(6.0)
	rest.tween_callback(piece.set_freeze_enabled.bind(true))

func _middle(slot: Dictionary) -> Vector3:
	return (slot.frame as Transform3D) * Vector3(0, float(slot.high) * 0.5, 0)

# ---------------------------------------------------------------- what happens, on both machines

func _emit(event: String, args: Array) -> void:
	game.net.send_planks(event, args)
	present(event, args)

## A guest's machine asks, every other one decides at once.
func _ask(event: String, args: Array) -> void:
	if game.net.joined:
		game.net.ask_planks(event, args)
	else:
		decide(event, args, false)

## The host decides about a wish of either player.
func decide(event: String, args: Array, guest: bool) -> void:
	if not on_farm():
		return
	_build()
	if event == "tool":
		if not has_tool:
			_emit("tool", [guest])
		return
	var number := int(args[0])
	var index := int(args[1])
	if number < 0 or number >= slots.size():
		return
	var slot: Dictionary = slots[number]
	match event:
		"pry":
			if slot.planks.has(index) and (not _shut(slot) or loose.has(str(slot.gate[0]))):
				_emit("pry", [number, index, guest])
		"nail":
			if index >= 0 and index < int(slot.most) and count(number) < int(slot.most) and not slot.planks.has(index) and not _shut(slot) and _there(slot) and not _occupied(slot):
				_emit("nail", [number, index, guest])

## Somebody stands in the opening: nothing can be nailed across it now.
func _occupied(slot: Dictionary) -> bool:
	var bodies: Array = game.survivors.duplicate()
	bodies.append_array(get_tree().get_nodes_in_group("infected"))
	for body: Variant in bodies:
		if not is_instance_valid(body) or (body is Infected and (body as Infected).dead) or body is Teammate:
			continue
		var here: Vector3 = slot.back * (body as Node3D).global_position
		if absf(here.x) < float(slot.wide) * 0.5 + 0.3 and absf(here.z + float(slot.mid) * 0.5) < 0.42 and absf(here.y) < 1.6:
			return true
	return false

func present(event: String, args: Array) -> void:
	_build()
	match event:
		"adler":
			game.weapon_finds.armoury(args[0])
		"tool_at":
			_place_tool(args[0])
		"tool":
			has_tool = true
			bench.hide()
			game.sounds.play_at("equip", tool_at, 2.0)
			game.hud.kill_feed("BRECHEISEN UND HAMMER", 0, false)
		"loosen":
			if args.size() > 1:
				_weather(int(args[1]), int(args[2]))
			_show_loose(str(args[0]), false)
		"pry":
			_come_off(int(args[0]), int(args[1]), bool(args[2]) == game.net.joined)
		"nail":
			_go_on(int(args[0]), int(args[1]), bool(args[2]) == game.net.joined)
		"break":
			_splinter(int(args[0]), int(args[1]), args[2])
		"bang":
			_shake(int(args[0]))
		"state":
			_adopt(args)

## (Host) The nails of an area have come loose.
func loosen(area: String) -> void:
	if loose.has(area) or not on_farm():
		return
	var chance := 0.0 if game.check_mode or game.sandbox.on else randf()
	var number := slot_of(["wing_hall","wing_supply","wing_side"].pick_random() if area == "wing" else "stairs")
	if chance >= 0.78 and area == "upper" and randf() < 0.5:
		number = slot_of("outer_gate")
	var remain := 0 if chance >= 0.78 else (randi_range(2,4) if chance >= 0.38 else -1)
	_emit("loosen", [area, number, remain])
	if remain == 0:
		game.notice("WEG OFFEN", "Ein Zugang zum Kaminzimmer ist frei." if area == "wing" else ("Die Außentreppe ist frei." if slots[number].id == "outer_gate" else "Die Innentreppe ist frei."), 4.5)
		return
	game.notice("DIE BRETTER SITZEN LOCKER", ("Das Kaminzimmer lässt sich jetzt aufhebeln." if area == "wing" else "Die Treppen nach oben lassen sich jetzt frei machen.") if has_tool else _tool_hint(), 6.0)

func _tool_hint() -> String:
	return "Werkzeug an der Werkbank in der Werkstatt" if tool_at == BENCH else "Werkzeug im Hof · prüft die Minikarte"

# Old boards can be missing at the scheduled unlock, never earlier. Keep user-built planks.
func _weather(number: int, remain: int) -> void:
	if remain < 0 or number < 0 or number >= slots.size() or slots[number].opened:
		return
	var slot: Dictionary = slots[number]
	for index in slot.planks.keys():
		if int(index) < OLD + remain:
			continue
		if is_instance_valid(slot.planks[index].node):
			slot.planks[index].node.queue_free()
		slot.planks.erase(index)
	if slot.planks.is_empty():
		_open(number,true)
	_refresh(number)

func _show_loose(area: String, at_once: bool) -> void:
	loose[area] = true
	var dice := RandomNumberGenerator.new()
	dice.seed = area.hash()
	for number in range(slots.size()):
		var slot: Dictionary = slots[number]
		if not slot.has("gate") or str(slot.gate[0]) != area:
			continue
		for index in slot.planks:
			var plank: Dictionary = slot.planks[index]
			if plank.node == null:
				continue
			# Each hangs on one end a little, and stands off the wall at the other.
			var end := -1.0 if dice.randf() < 0.5 else 1.0
			var grip := Vector3(end * float(plank.size.x) * 0.5, 0, 0)
			var turn := Basis(Vector3.BACK, end * deg_to_rad(dice.randf_range(0.5, 4.0))) * Basis(Vector3.UP, end * deg_to_rad(dice.randf_range(0.8, 2.6)))
			plank.rest = (plank.rest as Transform3D) * Transform3D(turn, grip - turn * grip)
			var goal: Transform3D = (slot.frame as Transform3D) * (plank.rest as Transform3D)
			if at_once:
				plank.node.global_transform = goal
			else:
				create_tween().tween_property(plank.node, "global_transform", goal, dice.randf_range(0.25, 0.9)).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		if not at_once:
			game.sounds.play_at("board_creak", _middle(slot), 2.0)
			game.fx.dust(_middle(slot), slot.frame.basis.z)

func _come_off(number: int, index: int, mine: bool) -> void:
	var slot: Dictionary = slots[number]
	if not slot.planks.has(index):
		return
	var plank: Dictionary = slot.planks[index]
	slot.planks.erase(index)
	var out: Vector3 = slot.frame.basis.z
	if plank.node != null:
		_throw(plank.node.global_transform, plank.size, int(plank.tone), out * 1.1 + Vector3(0, 0.6, 0) + (slot.frame.basis.x as Vector3) * randf_range(-0.6, 0.6))
		game.sounds.play_at("board_pop", plank.node.global_position, 2.0)
		game.fx.dust(plank.node.global_position, out)
		plank.node.queue_free()
	else:
		game.sounds.play_at("harvester_clang", (slot.frame as Transform3D) * (plank.rest as Transform3D).origin, -2.0, 1.3)
	# His own boards he takes along again; of the old ones every other is still good.
	if mine and index >= OLD:
		prised += 1
	if mine and plank.node != null and stock < CARRY and (index < OLD or prised % 2 == 1):
		stock += 1
		game.hud.kill_feed("BRETT  ·  %d VON %d" % [stock, CARRY], 0, false)
	_settle(number)

func _go_on(number: int, index: int, mine: bool) -> void:
	var slot: Dictionary = slots[number]
	if slot.planks.has(index):
		return
	var spot := _place(slot, index)
	_plank(number, index, spot[0], spot[1], index)
	if mine:
		stock = maxi(0, stock - 1)
	else:
		game.sounds.play_at("board_nail", _middle(slot), 2.0)
	_settle(number)

func _splinter(number: int, index: int, push: Vector3) -> void:
	var slot: Dictionary = slots[number]
	if not slot.planks.has(index):
		return
	var plank: Dictionary = slot.planks[index]
	slot.planks.erase(index)
	if plank.node != null:
		var at: Transform3D = plank.node.global_transform
		var size: Vector3 = plank.size
		var cut := size.x * randf_range(0.35, 0.65)
		for part in [[-size.x * 0.5 + cut * 0.5, cut], [size.x * 0.5 - (size.x - cut) * 0.5, size.x - cut]]:
			_throw(at * Transform3D(Basis.IDENTITY, Vector3(float(part[0]), 0, 0)), Vector3(float(part[1]), size.y, size.z), int(plank.tone), push * randf_range(1.5, 3.0) + Vector3(randf_range(-0.6, 0.6), randf_range(0.6, 1.8), randf_range(-0.6, 0.6)))
		game.sounds.play_at("board_break", at.origin, 4.0)
		game.fx.dust(at.origin, push if push.length() > 0.1 else Vector3.UP)
		plank.node.queue_free()
	_settle(number)

## A blow that the boards stand: they jump in their nails.
func _shake(number: int) -> void:
	var slot: Dictionary = slots[number]
	game.sounds.play_at("board_bang", _middle(slot), 3.0)
	for index in slot.planks:
		var plank: Dictionary = slot.planks[index]
		if plank.node == null:
			continue
		var rest: Transform3D = (slot.frame as Transform3D) * (plank.rest as Transform3D)
		plank.node.global_transform = rest * Transform3D(Basis(Vector3.BACK, randf_range(-0.02, 0.02)), Vector3(0, 0, randf_range(0.015, 0.04)))
		create_tween().tween_property(plank.node, "global_transform", rest, 0.16)

## After a board has come or gone: a slot of a closed area that is bare opens the area.
func _settle(number: int) -> void:
	var slot: Dictionary = slots[number]
	if slot.has("gate") and not slot.opened and count(number) == 0:
		_open(number, false)
	_refresh(number)

func _open(number: int, at_once: bool) -> void:
	var slot: Dictionary = slots[number]
	var area := str(slot.gate[0])
	var gate := _gate(slot)
	var map: CabinMap = game.farm
	var first := map.is_locked(area)
	slot.opened = true
	if first:
		map.open_part(area, int(slot.gate[1]))
	else:
		map.drop_gate(area, int(slot.gate[1]))
	if bool(gate.vanish):
		(gate.node as Node3D).hide()
	if str(slot.id) == "stairs" and not at_once:
		# What was piled up behind the boards topples and goes to pieces.
		var frame: Transform3D = slot.frame
		for i in range(7):
			_throw(frame * Transform3D(Basis.from_euler(Vector3(randf_range(-0.6, 0.6), randf_range(-0.4, 0.4), randf_range(-1.2, 1.2))), Vector3(randf_range(-0.5, 0.5), 0.4 + i * 0.2, -0.5)), Vector3(randf_range(0.5, 1.0), randf_range(0.2, 0.36), 0.03), i, frame.basis.z * randf_range(0.6, 1.8))
		game.sounds.play_at("board_break", _middle(slot), 5.0)
		game.sounds.play_at("harvester_crash", _middle(slot), -3.0)
		game.fx.dust(_middle(slot), frame.basis.z)
	if not first:
		return
	for other in range(slots.size()):
		if slots[other].has("gate") and str(slots[other].gate[0]) == area:
			_refresh(other)
	if not at_once and not game.net.joined and game.story.enabled:
		game.radio("area_" + area, 6.0)
		game.notice("BEREICH GEÖFFNET", str(StoryDirector.AREA_NOTES[area]), 4.5)

# ---------------------------------------------------------------- co-op

## Everything a guest has to know who comes into a running night.
func export_state() -> Array:
	var bodies: Array = []
	for number in range(slots.size()):
		bodies.append([slots[number].opened, slots[number].planks.keys()])
	return [has_tool, loose.keys(), bodies, tool_at]

func _adopt(state: Array) -> void:
	told = state
	if not on_farm():
		return
	_build()
	_place_tool(state[3] if state.size() > 3 else BENCH)
	has_tool = bool(state[0])
	bench.visible = not has_tool
	for area in state[1]:
		if not loose.has(str(area)):
			_show_loose(str(area), true)
	var bodies: Array = state[2]
	for number in range(mini(slots.size(), bodies.size())):
		var slot: Dictionary = slots[number]
		var wanted: Array = bodies[number][1]
		for index in slot.planks.keys():
			if not index in wanted:
				if slot.planks[index].node != null:
					slot.planks[index].node.queue_free()
				slot.planks.erase(index)
		for index in wanted:
			if int(index) < OLD and not slot.planks.has(int(index)):
				var spot := _place(slot, int(index))
				_plank(number, int(index), spot[0], spot[1], int(index))
		if bool(bodies[number][0]) and not slot.opened and slot.has("gate"):
			_open(number, true)
	for number in range(slots.size()):
		_refresh(number)

# ---------------------------------------------------------------- the tool

func _place_tool(at: Vector3) -> void:
	tool_at = at
	if bench != null:
		bench.global_position = at
		bench.get_node("FieldBox").visible = at != BENCH

func _build_bench() -> void:
	bench = Node3D.new()
	bench.name = "Tool"
	add_child(bench)
	var field_box := Node3D.new()
	field_box.name = "FieldBox"
	bench.add_child(field_box)
	var parts := MeshBatch.new()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.66
	parts.box(paint,Vector3(0,-0.23,0),Vector3(1.02,0.38,0.64),Color("53463b"))
	parts.box(paint,Vector3(0,-0.032,0),Vector3(1.05,0.056,0.68),Color("97542c"))
	for side in [-1,1]:
		parts.box(paint,Vector3(side*0.36,-0.23,0),Vector3(0.055,0.37,0.66),Color("252b2b"))
		parts.box(paint,Vector3(side*0.36,-0.085,0.336),Vector3(0.08,0.106,0.02),Color("94917f"))
	parts.commit(field_box,"FieldCase",false)
	_place_tool(tool_at)
	var hammer := (load("res://assets/models/farm/farm_hammer.glb") as PackedScene).instantiate() as Node3D
	hammer.transform = Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, PI / 2), Vector3(0.12, 0.02, -0.16))
	bench.add_child(hammer)
	var bar: Node3D = MELEE_VIEW.build("crowbar")
	(bar.get_node("Hands") as Node3D).free()
	for part in bar.find_children("*", "MeshInstance3D", true, false):
		var mesh := part as MeshInstance3D
		mesh.layers = 1
		mesh.material_override = WeaponView._plain(mesh.material_override)
	bar.transform = Transform3D(Basis(Vector3.UP, 0.12) * Basis(Vector3.BACK, PI / 2) * Basis(Vector3.UP, PI / 2), Vector3(0.18, 0.016, 0.24))
	bench.add_child(bar)
	var light := OmniLight3D.new()
	light.light_color = Color("ffd9a0")
	light.light_energy = 0.35
	light.omni_range = 1.3
	light.position = Vector3(0, 0.6, 0.2)
	bench.add_child(light)

## For the weapon racks of the melee shop: a crowbar bought there prises boards off too.
func can_pry() -> bool:
	return has_tool or "crowbar" in game.player.melee_owned

# ---------------------------------------------------------------- the survivor at work

## What [E] would do here. {}: nothing; otherwise "kind" ("tool", "need", "pry", "nail"),
## "slot" and "index".
func _offer(kind: String = "") -> Dictionary:
	var player: Survivor = game.player
	if slots.is_empty() or not on_farm() or player.down or game.mission.prompt() != "" or game.weapon_finds.prompt() != "" or game.drops.prompt() != "":
		return {}
	var here := player.global_position
	if not has_tool and kind == "" and here.distance_to(Vector3(tool_at.x, here.y, tool_at.z)) < 2.2 and absf(here.y) < 1.0:
		return {"kind": "tool"}
	var eye: Vector3 = player.camera.global_position
	var ahead: Vector3 = -player.camera.global_basis.z
	for number in range(slots.size()):
		var slot: Dictionary = slots[number]
		var back: Transform3D = slot.back
		var at := back * here
		if absf(at.y) > 1.3 or absf(at.z) > REACH or absf(at.x) > float(slot.wide) * 0.5 + 0.6:
			continue
		# Where he looks on the plane of the boards.
		var from := back * eye
		var line := back.basis * ahead
		if absf(line.z) < 0.05:
			continue
		var far := -from.z / line.z
		if far <= 0.0 or far > 2.8:
			continue
		var mark := from + line * far
		if absf(mark.x) > float(slot.wide) * 0.5 + 0.35 or mark.y < -0.1 or mark.y > float(slot.high) + 0.4:
			continue
		var boards := count(number)
		if _shut(slot):
			# (Nothing is said about boards that still sit tight: one sees it.)
			if boards == 0 or not loose.has(str(slot.gate[0])) or kind == "nail":
				continue
			return {"kind": "pry" if can_pry() else "need", "slot": number, "index": _outer(number)}
		if not _there(slot):
			continue
		var room: bool = boards < int(slot.most) and _outer(number) < OLD
		var nails: bool = room and stock > 0 and has_tool and absf(at.z + float(slot.mid) * 0.5) > 0.45
		var aimed := -1
		for index in slot.planks:
			var plank: Dictionary = slot.planks[index]
			var on: Vector3 = (plank.rest as Transform3D).affine_inverse() * mark
			if absf(on.y) < float(plank.size.y) * 0.5 + 0.06 and absf(on.x) < float(plank.size.x) * 0.5 and int(index) > aimed:
				aimed = int(index)
		if nails and kind != "pry" and (aimed < 0 or kind == "nail"):
			for index in range(int(slot.most)):
				if not slot.planks.has(index):
					return {"kind": "nail", "slot": number, "index": index}
		elif boards > 0 and kind != "nail" and can_pry():
			return {"kind": "pry", "slot": number, "index": aimed if aimed >= 0 and aimed < OLD else _outer(number)}
	return {}

## Called every frame; `held`: [E] is down and free for this.
func work(delta: float, held: bool) -> void:
	if friends_left <= 0.0:
		_let_friends_through()
	friends_left -= delta
	wait_left -= delta
	if not held:
		need_let_go = false
	if not held or need_let_go or slots.is_empty():
		_drop_work()
		return
	if wait_left > 0.0:
		return
	var offer := _offer(str(act.get("kind", "")))
	if not str(offer.get("kind", "")) in ["pry", "nail"]:
		# (What was begun is done: the other thing takes a new press.)
		need_let_go = not act.is_empty()
		_drop_work()
		return
	if act.is_empty() or int(act.slot) != int(offer.slot) or int(act.index) != int(offer.index):
		_rest_plank()
		act = offer
		progress = 0.0
		if str(act.kind) == "pry":
			game.sounds.play_at("board_creak", _middle(slots[int(act.slot)]), 1.0)
		else:
			_raise_board()
	var lock: bool = str(act.kind) == "pry" and int(slots[int(act.slot)].rows if slots[int(act.slot)].has("rows") else 1) == 0
	var before := progress
	progress += delta / (NAIL if str(act.kind) == "nail" else (LOCK if lock else PRY))
	if str(act.kind) == "nail":
		for blow: float in BLOWS:
			if before < blow and progress >= blow:
				game.sounds.play_at("board_nail", _middle(slots[int(act.slot)]), 1.0)
				game.player.trauma = minf(1.0, game.player.trauma + 0.05)
	_pose_board()
	if progress < 1.0:
		return
	progress = 0.0
	var done := act.duplicate()
	_free_ghost()
	act = {"kind": done.kind, "slot": -1, "index": -1}
	# (A guest waits for the host's word before the next board.)
	wait_left = 0.25 if game.net.joined else 0.06
	if str(done.kind) == "pry":
		game.player.trauma = minf(1.0, game.player.trauma + 0.12)
	_ask(str(done.kind), [done.slot, done.index])

func _drop_work() -> void:
	_rest_plank()
	_free_ghost()
	act = {}
	progress = 0.0

func _free_ghost() -> void:
	if is_instance_valid(ghost):
		ghost.queue_free()
	ghost = null

## The board he holds against the wall while he nails it on.
func _raise_board() -> void:
	_free_ghost()
	var slot: Dictionary = slots[int(act.slot)]
	var spot := _place(slot, int(act.index))
	ghost = _board(spot[1], int(act.index) + int(act.slot), false)
	add_child(ghost)
	ghost.global_transform = (slot.frame as Transform3D) * (spot[0] as Transform3D)

func _worked_plank() -> Dictionary:
	if act.is_empty() or str(act.kind) != "pry" or int(act.slot) < 0:
		return {}
	return slots[int(act.slot)].planks.get(int(act.index), {})

func _rest_plank() -> void:
	var plank := _worked_plank()
	if not plank.is_empty() and plank.node != null:
		plank.node.global_transform = (slots[int(act.slot)].frame as Transform3D) * (plank.rest as Transform3D)

## The board under the crowbar gives way at one end, in jerks; the one under the hammer is
## laid against the wall first.
func _pose_board() -> void:
	if act.is_empty() or int(act.slot) < 0:
		return
	var slot: Dictionary = slots[int(act.slot)]
	if str(act.kind) == "nail":
		if is_instance_valid(ghost):
			var side: float = signf((slot.back * game.player.global_position).z)
			var spot := _place(slot, int(act.index))
			var lift := 1.0 - smoothstep(0.0, 0.2, progress)
			ghost.global_transform = (slot.frame as Transform3D) * Transform3D(Basis.IDENTITY, Vector3(0, -0.35 * lift, 0.5 * side * lift)) * (spot[0] as Transform3D)
		return
	var plank := _worked_plank()
	if plank.is_empty() or plank.node == null:
		return
	var end := -1.0 if int(act.index) % 2 == 0 else 1.0
	var grip := Vector3(end * float(plank.size.x) * 0.5, 0, 0)
	var give := (floorf(progress * 3.0) + smoothstep(0.35, 0.8, fposmod(progress * 3.0, 1.0))) / 3.0
	var turn := Basis(Vector3.UP, end * 0.2 * give) * Basis(Vector3.BACK, sin(progress * 40.0) * 0.006)
	plank.node.global_transform = (slot.frame as Transform3D) * (plank.rest as Transform3D) * Transform3D(turn, grip - turn * grip)

## He has his hands full: no shot.
func at_work() -> bool:
	return not act.is_empty() or raised > 0.35

func use_share() -> float:
	return progress if not act.is_empty() else 0.0

func prompt() -> String:
	var offer: Dictionary = act if not act.is_empty() and int(act.slot) >= 0 else _offer()
	match str(offer.get("kind", "")):
		"tool":
			return "[E] Brecheisen und Hammer mitnehmen"
		"need":
			return "Die Nägel sitzen locker  ·  " + _tool_hint()
		"pry":
			return "[E] halten  ·  Schloss aufbrechen" if int(slots[int(offer.slot)].most) == 0 else "[E] halten  ·  Brett abhebeln"
		"nail":
			return "[E] halten  ·  Brett annageln  (%d dabei)" % stock
	return ""

func focused_object() -> Node3D:
	var offer: Dictionary = act if not act.is_empty() and int(act.slot) >= 0 else _offer()
	match str(offer.get("kind", "")):
		"tool":
			return bench
		"pry":
			return slots[int(offer.slot)].planks.get(int(offer.index), {}).get("node")
	return null

## [E] was pressed. True if that was for this.
func use() -> bool:
	var offer := _offer()
	if offer.is_empty():
		return false
	if str(offer.kind) == "tool":
		_ask("tool", [])
	return true

func markers() -> Array:
	var out: Array = []
	if loose.is_empty() or not on_farm():
		return out
	for number in range(slots.size()):
		var slot: Dictionary = slots[number]
		if not slot.has("gate") or not _shut(slot) or not loose.has(str(slot.gate[0])):
			continue
		if not can_pry():
			return [{"pos": tool_at + Vector3(0, 0.5, 0), "text": "WERKZEUG", "side": true}]
		out.append({"pos": _middle(slot), "text": "BRETTER", "side": true})
	return out

# ---------------------------------------------------------------- who wants through

## The number of the boarded opening right before a walker that his way leads through (-1:
## none). `reach`: from how far off he gets at the boards.
func barring(at: Vector3, path: PackedVector3Array, index: int, reach: float = 1.0) -> int:
	if standing.is_empty() or path.is_empty():
		return -1
	for number in standing:
		var slot: Dictionary = slots[number]
		var back: Transform3D = slot.back
		var here := back * at
		if absf(here.z) > reach or absf(here.y) > 1.7 or absf(here.x) > float(slot.wide) * 0.5 + 0.8:
			continue
		var last := here
		for k in range(index, mini(path.size(), index + 7)):
			var next := back * path[k]
			if signf(next.z) != signf(here.z) and absf(next.z) > 0.02:
				var share := absf(last.z) / maxf(0.001, absf(last.z) + absf(next.z))
				if absf(lerpf(last.x, next.x, share)) < float(slot.wide) * 0.5 + 0.35 and absf(next.y) < 2.2:
					return number
				break
			last = next
	return -1

## True if boards stand between two places (for what jumps at its prey).
func between(a: Vector3, b: Vector3) -> bool:
	for number in standing:
		var slot: Dictionary = slots[number]
		var from: Vector3 = slot.back * a
		var to: Vector3 = slot.back * b
		if signf(from.z) == signf(to.z) or absf(from.y) > 1.8:
			continue
		var share := absf(from.z) / maxf(0.001, absf(from.z) + absf(to.z))
		if absf(lerpf(from.x, to.x, share)) < float(slot.wide) * 0.5 + 0.2:
			return true
	return false

## The way out of his way the boards look from where somebody stands.
func facing(number: int, at: Vector3) -> Vector3:
	var slot: Dictionary = slots[number]
	return (slot.frame.basis.z as Vector3) * -signf((slot.back * at).z)

## (Host) A blow against the boards, from `at`.
func strike(number: int, damage: float, at: Vector3, heavy: bool = false) -> void:
	if game.net.joined or not number in standing:
		return
	var push := facing(number, at)
	var broke := false
	while count(number) > 0 and (damage > 0.0 or heavy):
		var index := _outer(number)
		var plank: Dictionary = slots[number].planks[index]
		plank.health = float(plank.health) - damage
		if plank.health > 0.0 and not heavy:
			break
		damage = -float(plank.health)
		broke = true
		_emit("break", [number, index, push])
	if not broke:
		_emit("bang", [number])

## (Host) Somebody without a blow of his own (a soldier, the Stalker) walks against boards:
## he kicks them in. True while they bar his way.
func shove(body: Node3D, path: PackedVector3Array, index: int, delta: float) -> bool:
	var number := barring(body.global_position, path, index, 0.95)
	if number < 0:
		return false
	var id := body.get_instance_id()
	kicks[id] = float(kicks.get(id, KICK * 0.5)) - delta
	if float(kicks[id]) <= 0.0:
		kicks[id] = KICK
		strike(number, BOARD_HEALTH, body.global_position, str(body.get("kind")) in HEAVY)
	return true

## (Host) A blast tears boards away.
func blast(center: Vector3, radius: float, power: float) -> void:
	for number in standing.duplicate():
		var slot: Dictionary = slots[number]
		var here: Vector3 = slot.back * center
		var near := Vector3(clampf(here.x, -float(slot.wide) * 0.5, float(slot.wide) * 0.5), clampf(here.y, 0.0, float(slot.high)), 0)
		var gap := here.distance_to(near)
		if gap < radius * 0.75 and power > 0.0:
			strike(number, power * (1.0 - gap / radius), center)

## Companions climb through between the boards: whoever nails himself in must not leave
## them to die outside.
func _let_friends_through() -> void:
	friends_left = 1.0
	if slots.is_empty():
		return
	for mate in game.mates.get_children():
		if mate is PhysicsBody3D:
			for slot in slots:
				(mate as PhysicsBody3D).add_collision_exception_with(slot.body)

# ---------------------------------------------------------------- the tool in his hands

## Called by the survivor after his weapon has been posed: while he works, the weapon is
## away and the tool in his hand.
func pose(player: Survivor, weapon: Node3D, delta: float) -> void:
	var busy := not act.is_empty() and not player.down and not player.menu_open
	if busy:
		shown = "claw" if str(act.kind) == "nail" else "crowbar"
	raised = move_toward(raised, 1.0 if busy else 0.0, delta * (7.0 if busy else 5.0))
	for id in views:
		if is_instance_valid(views[id]):
			views[id].visible = id == shown and raised > 0.0
	if raised <= 0.0 or shown == "":
		return
	weapon.hide()
	if not is_instance_valid(views.get(shown)):
		var built: Node3D = MELEE_VIEW.build(shown)
		player.camera.add_child(built)
		views[shown] = built
	var view: Node3D = views[shown]
	var place := Vector3(0.2, -0.2, -0.44)
	var angles := Vector3(-1.0, 0.3, 0.12)
	if shown == "crowbar":
		# The claw goes behind the board, and the bar is thrown back, three times.
		var beat := fposmod(progress * 3.0, 1.0) if busy else 0.0
		var pull := smoothstep(0.25, 0.75, beat) * (1.0 - smoothstep(0.85, 1.0, beat))
		place += Vector3(-0.02, 0.03, 0.06) * pull
		angles += Vector3(0.5, 0.1, -0.12) * pull
	else:
		# Drawn back over the shoulder, and down on the nail.
		var last := 0.0
		var next := 1.2
		for blow: float in BLOWS:
			if progress >= blow:
				last = blow
			elif blow < next:
				next = blow
		var share := clampf((progress - last) / maxf(0.05, next - last), 0.0, 1.0)
		var back := smoothstep(0.1, 0.6, share) * (1.0 - smoothstep(0.86, 1.0, share))
		place = Vector3(0.15, -0.17, -0.52) + Vector3(0.03, 0.04, 0.06) * back
		angles = Vector3(-0.75, 0.25, 0.3) + Vector3(0.95, -0.05, -0.1) * back
	place += Vector3(0.1, -0.4, 0.15) * (1.0 - smoothstep(0.0, 1.0, raised))
	view.transform = Transform3D(Basis.from_euler(angles), place)
	var hands := view.get_node_or_null("Hands") as Node3D
	if hands != null:
		var below := view.basis.inverse() * Vector3(0.35, -0.75, 0.55)
		hands.rotation.y = atan2(below.x, below.z) - MELEE_VIEW.reach_angle(shown)

# ---------------------------------------------------------------- loose boards, the test room

## A pile of loose boards as it lies in the yard.
static func pile() -> Node3D:
	var root := Node3D.new()
	for i in range(PILE):
		var board := _board(Vector3(1.5 - i * 0.14, 0.18, 0.032), i, i == 1)
		board.transform = Transform3D(Basis(Vector3.UP, [0.0, 0.16, -0.22][i]) * Basis(Vector3.RIGHT, -PI / 2), Vector3([0.0, 0.05, -0.06][i], 0.02 + i * 0.034, [0.12, -0.08, 0.04][i]))
		root.add_child(board)
	root.add_child(preload("res://scripts/pickup_view.gd").halo(Color("d8b27a"), Vector2(1.9, 1.2)))
	return root

## He walks over a pile. True if he took it.
func take_pile() -> bool:
	if stock >= CARRY:
		return false
	stock = mini(CARRY, stock + PILE)
	game.hud.kill_feed("BRETTER  ·  %d VON %d" % [stock, CARRY], 0, false)
	return true

## Test room: the tool and both hands full of boards.
func equip() -> void:
	_build()
	_emit("tool", [false])
	stock = CARRY

## Test room: the house as the story closes it, with its nails loose already.
func nail_shut() -> void:
	_build()
	var map: CabinMap = game.farm
	for area in ["wing", "upper"]:
		map.locked[area] = true
		map._move_gates(area, true, true)
	map._apply_locks()
	take_over()
	for area in ["wing", "upper"]:
		_emit("loosen", [area])

## Whether boards stand in somebody's way at an opening (for the checks).
func body_on(id: String) -> bool:
	return (slots[slot_of(id)].body as StaticBody3D).collision_layer != 0
