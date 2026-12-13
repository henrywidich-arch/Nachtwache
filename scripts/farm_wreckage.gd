class_name FarmWreckage
extends Node3D
## What the combine harvester (Harvester) can flatten on the farm, and where it can drive.
##
## Flattened are crates, barrels, bales, the paddock's fence, pumpkins, the scarecrow, the
## doghouse, the cart, the trough, the outhouse and the firewood (THINGS). Each is found by
## itself among what CabinMap built: its look, its collider and its place in the paths. A
## thing that is run over bursts into boards or straw, and the way over its place is free;
## restore() puts everything back for the next night.
##
## The way of the harvester: a coarse map of the yard (a cell a metre) made once by asking
## the physics what stands there, without the things it flattens, and how much room there is
## around every cell.

## [what it bursts into, how much of it, its sound, how much of the speed it costs, half its
## width and half its depth]
const THINGS := {
	"crate": ["wood", 8, 0.06, Vector2(0.55, 0.55)],
	"barrel": ["metal", 5, 0.05, Vector2(0.32, 0.32)],
	"roundbale": ["straw", 34, 0.16, Vector2(0.75, 0.75)],
	"bale": ["straw", 20, 0.09, Vector2(0.55, 0.55)],
	"pumpkin": ["pulp", 5, 0.0, Vector2(0.25, 0.25)],
	"scarecrow": ["straw", 14, 0.02, Vector2(0.4, 0.3)],
	"doghouse": ["wood", 9, 0.07, Vector2(0.5, 0.6)],
	"cart": ["wood", 16, 0.2, Vector2(1.1, 1.4)],
	"trough": ["metal", 6, 0.08, Vector2(0.5, 1.2)],
	"outhouse": ["wood", 22, 0.2, Vector2(0.65, 0.65)],
	"woodpile": ["wood", 22, 0.25, Vector2(0.9, 0.9)],
	"fence": ["wood", 5, 0.03, Vector2(1.2, 1.2)],
	# A stretch of the farmhouse's wall (CabinMap.HOUSE_BAYS): only when it is rammed, see ram_spot.
	"wall": ["wood", 30, 0.0, Vector2(1.5, 0.15)]
}
const AREA := Rect2i(-58, -54, 117, 117)
## How high the harvester is and what it simply rolls over.
const LOW := 0.42
const HIGH := 4.0
## Room it needs to either side of its middle (metres) to be sent through somewhere.
const ROOM := 2.75
const DEBRIS_MOST := 70

var cabin: CabinMap
var game: Node3D
## [{kind, at, yaw, half, node, many, index, frame, shape, rect, cells, gone, extra}]
var things: Array = []
var ways: AStarGrid2D
var room := PackedFloat32Array()
var debris: Array[RigidBody3D] = []
var dressed: Dictionary = {}
var dice := RandomNumberGenerator.new()

static func of(game_node: Node3D) -> FarmWreckage:
	var map: Node = game_node.cabin
	# (Only the farm: the other maps have no room for a harvester.)
	if not map is CabinMap or map.name != "Waldposten":
		return null
	var had := map.get_node_or_null("FarmWreckage") as FarmWreckage
	if had != null:
		return had
	var made := FarmWreckage.new()
	made.name = "FarmWreckage"
	made.cabin = map
	made.game = game_node
	map.add_child(made)
	made._gather()
	made._survey()
	return made

## Puts the farm back together (a new night), if anything was ever broken on it.
static func restore(game_node: Node3D) -> void:
	for map in game_node.get_children():
		var had := map.get_node_or_null("FarmWreckage") as FarmWreckage
		if had != null:
			had.mend()

# ---------------------------------------------------------------- what there is

func _gather() -> void:
	var house := Rect2(-CabinMap.HX, -CabinMap.HZ, CabinMap.HX * 2, CabinMap.HZ * 2).grow(0.4)
	for child in cabin.get_children():
		var node := child as Node3D
		if node == null:
			continue
		if node.has_meta("prop") and THINGS.has(str(node.get_meta("prop"))):
			var at := node.global_position
			if absf(at.y) < 0.2 and not house.has_point(Vector2(at.x, at.z)):
				_add(str(node.get_meta("prop")), node.global_transform, {"node": node})
		elif node is MultiMeshInstance3D and str(node.name).begins_with("Bales_"):
			var many := (node as MultiMeshInstance3D).multimesh
			var frames: Array = node.get_meta("frames", [])
			for i in range(frames.size()):
				var frame: Transform3D = frames[i]
				var at := frame.origin
				# (Those in the barn and on the trailer stay; one that lies on others falls with them.)
				if at.y < 0.8 and not house.has_point(Vector2(at.x, at.z)):
					_add("bale", frame, {"many": many, "index": i, "frame": frame})
	for section in cabin.fence_sections:
		var from: Vector2 = section.from
		var to: Vector2 = section.to
		var middle := (from + to) * 0.5
		var thing := _add("fence", Transform3D(Basis.IDENTITY, Vector3(middle.x, 0, middle.y)), {"nodes": section.nodes, "line": section.line, "from": from, "to": to})
		thing.half = (to - from).abs() * 0.5 + Vector2(0.06, 0.06)
	for bay in cabin.wall_bays:
		var thing := _add("wall", Transform3D(Basis.IDENTITY, bay.centre), {"nodes": bay.nodes, "wreck": bay.wreck, "shapes": bay.shapes, "rects": bay.rects, "out": bay.out, "area": bay.area, "run": Vector3.INF})
		thing.half = bay.half

func _add(kind: String, frame: Transform3D, more: Dictionary) -> Dictionary:
	var thing := {"kind": kind, "at": frame.origin, "half": THINGS[kind][3], "shape": null, "cells": [], "gone": false}
	thing.merge(more)
	if not kind in ["fence", "wall"]:
		thing.shape = _shape_at(frame.origin, THINGS[kind][3])
	things.append(thing)
	return thing

## The collider that belongs to a thing: it stands where the thing stands and is as small.
func _shape_at(at: Vector3, half: Vector2) -> CollisionShape3D:
	var best: CollisionShape3D = null
	var gap := 0.75
	for child in cabin.body.get_children():
		var node := child as CollisionShape3D
		if node == null or not node.shape is BoxShape3D:
			continue
		var size := (node.shape as BoxShape3D).size
		if maxf(size.x, size.z) > maxf(half.x, half.y) * 2.0 + 0.8 or size.y > 2.6 or absf(node.position.y - at.y - size.y * 0.5) > 0.3:
			continue
		var off := Vector2(node.position.x - at.x, node.position.z - at.z).length()
		if off < gap:
			gap = off
			best = node
	return best

# ---------------------------------------------------------------- where it can drive

func _cell(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x), roundi(at.z))

func _index(cell: Vector2i) -> int:
	return (cell.y - AREA.position.y) * AREA.size.x + cell.x - AREA.position.x

func _survey() -> void:
	var skip: Array = []
	for thing in things:
		if thing.shape != null:
			skip.append(thing.shape)
		if thing.has("line"):
			for shape in _line_shapes(int(thing.line)):
				if not shape in skip:
					skip.append(shape)
	var space := cabin.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, HIGH - LOW, 1.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 1 | 16
	var count := AREA.size.x * AREA.size.y
	var far := PackedFloat32Array()
	far.resize(count)
	for z in range(AREA.position.y, AREA.end.y):
		for x in range(AREA.position.x, AREA.end.x):
			query.transform.origin = Vector3(x, (HIGH + LOW) * 0.5, z)
			var solid := false
			for hit in space.intersect_shape(query, 8):
				var owner_body := hit.collider as CollisionObject3D
				var shape: Object = owner_body.shape_owner_get_owner(owner_body.shape_find_owner(int(hit.shape)))
				if owner_body is RigidBody3D or shape in skip:
					continue
				solid = true
				break
			far[_index(Vector2i(x, z))] = 0.0 if solid else 99.0
	# The trees of the forest have no colliders, but nobody wants to see it drive through one.
	for tree in cabin.forest_trees:
		if AREA.has_point(_cell(tree)):
			far[_index(_cell(tree))] = 0.0
	# How far the next obstacle is, spread from cell to cell in two sweeps.
	var wide := AREA.size.x
	for pass_number in range(2):
		for i in range(count):
			var at := i if pass_number == 0 else count - 1 - i
			var step := -1 if pass_number == 0 else 1
			var x := at % wide
			var near := far[at]
			for other in [[step, 1.0], [step * wide, 1.0], [step * (wide + 1), 1.414], [step * (wide - 1), 1.414]]:
				var to: int = at + int(other[0])
				if to < 0 or to >= count or absi(to % wide - x) > 1:
					continue
				near = minf(near, far[to] + float(other[1]))
			far[at] = near
	room = far
	ways = AStarGrid2D.new()
	ways.region = AREA
	ways.cell_size = Vector2.ONE
	ways.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	ways.update()
	for z in range(AREA.position.y, AREA.end.y):
		for x in range(AREA.position.x, AREA.end.x):
			var cell := Vector2i(x, z)
			var free := room[_index(cell)]
			if free < ROOM or x < AREA.position.x + 4 or z < AREA.position.y + 4 or x > AREA.end.x - 5 or z > AREA.end.y - 5:
				ways.set_point_solid(cell, true)
			else:
				# Wide ways are dearer to it than tight ones.
				ways.set_point_weight_scale(cell, 1.0 + 2.5 * clampf((5.0 - free) / 3.0, 0.0, 1.0))

	for thing in things:
		if thing.kind == "wall":
			thing.run = _run_to(thing)

## From where a stretch of wall can be rammed: straight before it, with room all the way.
func _run_to(thing: Dictionary) -> Vector3:
	var out: Vector3 = thing.out
	var side := Vector3(out.z, 0, -out.x)
	for spot in [[1.6, -2.0], [1.6, 2.0], [3.5, -2.1], [3.5, 2.1], [5.0, -2.1], [5.0, 2.1]]:
		if free_at(thing.at + out * float(spot[0]) + side * float(spot[1])) < 0.5:
			return Vector3.INF
	for far in [21.0, 19.0, 17.0, 15.0, 13.0]:
		var from: Vector3 = thing.at + out * far
		if free_at(from) >= ROOM and clear_line(from, thing.at + out * 6.0, 2.0) and not ways.is_point_solid(_cell(from)):
			return from
	return Vector3.INF

## The number of a wall that can be rammed now (-1: none), by chance, but rather a near one.
## `camper`: who hides in the house; then the wall next to him.
func ram_spot(at: Vector3, camper: Vector3 = Vector3.INF) -> int:
	var best := -1
	var least := INF
	for i in range(things.size()):
		var thing: Dictionary = things[i]
		if thing.kind != "wall" or thing.gone or thing.run == Vector3.INF:
			continue
		# (Not into rooms the night has not opened yet.)
		if thing.area != "" and cabin.locked.get(thing.area, false):
			continue
		var cost: float = at.distance_to(thing.run) + dice.randf() * 40.0
		if camper != Vector3.INF:
			cost = at.distance_to(thing.run) * 0.3 + camper.distance_to(thing.at) * 2.0
		if cost < least:
			least = cost
			best = i
	return best

func free_at(at: Vector3) -> float:
	var cell := _cell(at)
	return room[_index(cell)] if AREA.has_point(cell) else 0.0

## The nearest place it can stand at; Vector3.INF if there is none near.
func open_near(at: Vector3, reach: int = 12) -> Vector3:
	var cell := _cell(at)
	var best := Vector3.INF
	var gap := INF
	for z in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var here := cell + Vector2i(x, z)
			if ways.is_in_boundsv(here) and not ways.is_point_solid(here) and Vector2(x, z).length() < gap:
				gap = Vector2(x, z).length()
				best = Vector3(here.x, 0, here.y)
	return best

func way(from: Vector3, to: Vector3) -> PackedVector3Array:
	var found := PackedVector3Array()
	var start := open_near(from, 8)
	var goal := open_near(to, 12)
	if start == Vector3.INF or goal == Vector3.INF:
		return found
	for point in ways.get_point_path(_cell(start), _cell(goal)):
		found.append(Vector3(point.x, 0, point.y))
	return found

## Whether it could drive in a straight line (its width, `slack` more to each side).
func clear_line(from: Vector3, to: Vector3, width: float = 2.3) -> bool:
	var steps := int(ceil(from.distance_to(to)))
	for i in range(steps + 1):
		if free_at(from.lerp(to, float(i) / maxi(1, steps))) < width:
			return false
	return true

# ---------------------------------------------------------------- breaking

## What stands under a turned box (its middle, half its width and half its length, the
## way it looks): the numbers of the things.
func under(middle: Vector3, half: Vector2, yaw: float) -> Array:
	var found: Array = []
	var across := Vector3(cos(yaw), 0, -sin(yaw))
	var along := Vector3(-sin(yaw), 0, -cos(yaw))
	for i in range(things.size()):
		var thing: Dictionary = things[i]
		if thing.gone or thing.kind == "wall":
			continue
		var to: Vector3 = thing.at - middle
		if absf(to.x) > 8.0 or absf(to.z) > 8.0:
			continue
		var size: Vector2 = thing.half
		var wide := absf(across.x) * size.x + absf(across.z) * size.y
		var deep := absf(along.x) * size.x + absf(along.z) * size.y
		if absf(to.dot(across)) < half.x + wide and absf(to.dot(along)) < half.y + deep:
			found.append(i)
	return found

## Number `index` is run over, pushed the way `push` (m/s). Returns the share of its speed
## the harvester loses by it.
func smash(index: int, push: Vector3) -> float:
	if index < 0 or index >= things.size() or things[index].gone:
		return 0.0
	var thing: Dictionary = things[index]
	thing.gone = true
	var rule: Array = THINGS[thing.kind]
	if thing.has("node"):
		(thing.node as Node3D).hide()
	elif thing.has("many"):
		(thing.many as MultiMesh).set_instance_transform(int(thing.index), Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -20, 0)))
	elif thing.has("nodes"):
		for node in thing.nodes:
			(node as Node3D).hide()
		if thing.has("line"):
			_fence_shapes(int(thing.line))
	if thing.has("wreck"):
		for node in thing.wreck:
			(node as Node3D).show()
		for shape in thing.shapes:
			(shape as CollisionShape3D).set_deferred("disabled", true)
		game.sounds.play_at("harvester_crash", thing.at + Vector3.UP, 6.0, 0.6)
		game.player.shake_from(thing.at, 0.9, 26.0)
		for side in [-1.0, 0.0, 1.0]:
			game.fx.dust(thing.at + Vector3(thing.out.z, 0, -thing.out.x) * side + Vector3.UP * 1.2, thing.out)
	if thing.shape != null:
		(thing.shape as CollisionShape3D).set_deferred("disabled", true)
	_open(thing)
	_burst(thing, str(rule[0]), int(rule[1]), push)
	return float(rule[2])

## The paths over its place: free, unless something else stands there as well.
func _open(thing: Dictionary) -> void:
	if cabin.navigation.is_empty():
		return
	var grid: AStarGrid2D = cabin.navigation[0]
	var half: Vector2 = thing.half + Vector2.ONE * (CabinMap.NAV_MARGIN + 0.3)
	var at: Vector3 = thing.at
	var rect := Rect2(Vector2(at.x, at.z) - half, half * 2.0)
	var mine: Array = _rects_of(thing)
	for z in range(ceili(rect.position.y / CabinMap.CELL), floori(rect.end.y / CabinMap.CELL) + 1):
		for x in range(ceili(rect.position.x / CabinMap.CELL), floori(rect.end.x / CabinMap.CELL) + 1):
			var cell := Vector2i(x, z)
			if not grid.is_in_boundsv(cell) or not grid.is_point_solid(cell):
				continue
			var spot := Vector2(x, z) * CabinMap.CELL
			var held := false
			for other: Rect2 in cabin.obstacles[0]:
				if other.grow(0.001).has_point(spot) and not other in mine:
					held = true
					break
			if not held and not _still_held(spot):
				grid.set_point_solid(cell, false)
				(thing.cells as Array).append(cell)

## The obstacles of the map that are this thing - and those of whatever is broken already.
func _rects_of(_thing: Dictionary) -> Array:
	var found: Array = []
	for one in things:
		if not one.gone and not one.has("line"):
			continue
		if one.has("rects"):
			found.append_array(one.rects)
			continue
		for rect: Rect2 in cabin.obstacles[0]:
			if rect in found:
				continue
			if one.has("line"):
				var line: Array = cabin.fence_lines[int(one.line)]
				if rect.get_center().distance_to(((line[0] as Vector2) + (line[1] as Vector2)) * 0.5) < 0.05:
					found.append(rect)
			elif one.shape != null and rect.get_center().distance_to(Vector2(one.shape.position.x, one.shape.position.z)) < 0.05:
				found.append(rect)
	return found

## A fence is one obstacle for the map: the sections that still stand keep their cells.
func _still_held(spot: Vector2) -> bool:
	for one in things:
		if one.gone or not one.has("line"):
			continue
		var middle := Vector2(one.at.x, one.at.z)
		var half: Vector2 = one.half + Vector2.ONE * CabinMap.NAV_MARGIN
		if Rect2(middle - half, half * 2.0).has_point(spot):
			return true
	return false

func _line_shapes(line: int) -> Array:
	var ends: Array = cabin.fence_lines[line]
	var middle: Vector2 = ((ends[0] as Vector2) + (ends[1] as Vector2)) * 0.5
	var found: Array = []
	for child in cabin.rails.get_children():
		var node := child as CollisionShape3D
		if node != null and Vector2(node.position.x, node.position.z).distance_to(middle) < 0.05 and absf(node.position.y - 0.65) < 0.05:
			found.append(node)
	return found

## The one long collider of a fence gives way to one for each section that still stands.
func _fence_shapes(line: int) -> void:
	for shape in _line_shapes(line):
		if not shape.has_meta("section"):
			shape.set_deferred("disabled", true)
	for one in things:
		if int(one.get("line", -1)) != line:
			continue
		if one.gone:
			if one.has("own"):
				(one.own as CollisionShape3D).set_deferred("disabled", true)
		elif not one.has("own"):
			var box := BoxShape3D.new()
			box.size = Vector3((one.half as Vector2).x * 2.0, 1.3, (one.half as Vector2).y * 2.0)
			var shape := CollisionShape3D.new()
			shape.shape = box
			shape.position = one.at + Vector3(0, 0.65, 0)
			shape.set_meta("section", true)
			cabin.rails.add_child(shape)
			one.own = shape

func mend() -> void:
	for thing in things:
		if not thing.gone and not thing.has("own"):
			continue
		if thing.has("own"):
			(thing.own as Node).queue_free()
			thing.erase("own")
			for shape in _line_shapes(int(thing.line)):
				if not shape.has_meta("section"):
					shape.set_deferred("disabled", false)
		thing.gone = false
		if thing.has("node"):
			(thing.node as Node3D).show()
		elif thing.has("many"):
			(thing.many as MultiMesh).set_instance_transform(int(thing.index), thing.frame)
		elif thing.has("nodes"):
			for node in thing.nodes:
				(node as Node3D).show()
		if thing.has("wreck"):
			for node in thing.wreck:
				(node as Node3D).hide()
			for shape in thing.shapes:
				(shape as CollisionShape3D).set_deferred("disabled", false)
		if thing.shape != null:
			(thing.shape as CollisionShape3D).set_deferred("disabled", false)
		for cell in thing.cells:
			cabin.navigation[0].set_point_solid(cell, true)
		(thing.cells as Array).clear()
	for piece in debris:
		if is_instance_valid(piece):
			piece.queue_free()
	debris.clear()

# ---------------------------------------------------------------- what is left of it

func _paint(kind: String) -> Material:
	if dressed.has(kind):
		return dressed[kind]
	var paint := StandardMaterial3D.new()
	match kind:
		"wood":
			paint.albedo_color = Color(0.29, 0.22, 0.16)
		"metal":
			paint.albedo_color = Color(0.22, 0.15, 0.11)
			paint.metallic = 0.5
		"straw":
			paint.albedo_color = Color(0.5, 0.4, 0.2)
		_:
			paint.albedo_color = Color(0.62, 0.3, 0.08)
	paint.roughness = 0.9
	dressed[kind] = paint
	return paint

func _burst(thing: Dictionary, kind: String, amount: int, push: Vector3) -> void:
	var at: Vector3 = thing.at
	var half: Vector2 = thing.half
	var loud := -2.0 if amount > 6 else -7.0
	game.sounds.play_at("thud" if kind in ["straw", "pulp"] else ("harvester_crash" if kind == "wood" else "harvester_clang"), at + Vector3.UP * 0.6, loud, dice.randf_range(0.85, 1.15))
	game.fx.dust(at + Vector3(0, 0.6, 0), Vector3.UP)
	if kind == "straw":
		_straw(at, amount)
		return
	for i in range(amount):
		while debris.size() >= DEBRIS_MOST:
			var oldest: RigidBody3D = debris.pop_front()
			if is_instance_valid(oldest):
				oldest.queue_free()
		var size := Vector3(dice.randf_range(0.07, 0.14), dice.randf_range(0.02, 0.04), dice.randf_range(0.35, 1.0))
		if kind == "metal":
			size = Vector3(dice.randf_range(0.2, 0.45), 0.02, dice.randf_range(0.25, 0.5))
		elif kind == "pulp":
			size = Vector3.ONE * dice.randf_range(0.06, 0.14)
		var piece := RigidBody3D.new()
		piece.collision_layer = 0
		piece.collision_mask = 1
		piece.mass = 2.0
		piece.angular_damp = 0.6
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		piece.add_child(shape)
		var look := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		mesh.material = _paint(kind)
		look.mesh = mesh
		look.visibility_range_end = 45.0
		piece.add_child(look)
		add_child(piece)
		piece.global_position = at + Vector3(dice.randf_range(-half.x, half.x), dice.randf_range(0.2, 1.1), dice.randf_range(-half.y, half.y))
		piece.rotation = Vector3(dice.randf() * TAU, dice.randf() * TAU, dice.randf() * TAU)
		piece.linear_velocity = push * dice.randf_range(0.5, 1.25) + Vector3(dice.randf_range(-2.4, 2.4), dice.randf_range(1.5, 5.0), dice.randf_range(-2.4, 2.4))
		piece.angular_velocity = Vector3(dice.randf_range(-9, 9), dice.randf_range(-9, 9), dice.randf_range(-9, 9))
		debris.append(piece)
		# It lies still after a while and costs nothing any more.
		var rest := piece.create_tween()
		rest.tween_interval(6.0)
		rest.tween_callback(piece.set_freeze_enabled.bind(true))

func _straw(at: Vector3, amount: int) -> void:
	var blade := BoxMesh.new()
	blade.size = Vector3(0.014, 0.014, 0.2)
	blade.material = _paint("straw")
	var cloud := CPUParticles3D.new()
	cloud.mesh = blade
	cloud.amount = amount * 7
	cloud.lifetime = 2.2
	cloud.one_shot = true
	cloud.explosiveness = 0.95
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cloud.emission_box_extents = Vector3(0.6, 0.45, 0.6)
	cloud.direction = Vector3.UP
	cloud.spread = 75.0
	cloud.initial_velocity_min = 1.5
	cloud.initial_velocity_max = 6.0
	cloud.gravity = Vector3(0, -6.0, 0)
	cloud.damping_min = 1.0
	cloud.damping_max = 3.0
	cloud.angle_max = 360.0
	cloud.angular_velocity_min = -300.0
	cloud.angular_velocity_max = 300.0
	cloud.particle_flag_rotate_y = true
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.position = at + Vector3(0, 0.6, 0)
	add_child(cloud)
	cloud.emitting = true
	var settle := cloud.create_tween()
	settle.tween_interval(2.6)
	settle.tween_callback(cloud.queue_free)
	# A flat heap of it stays.
	var heap := MeshInstance3D.new()
	var mound := SphereMesh.new()
	mound.radius = 0.8
	mound.height = 0.2
	mound.radial_segments = 14
	mound.rings = 5
	mound.material = cabin.mats.get("straw", _paint("straw"))
	heap.mesh = mound
	heap.position = at
	heap.rotation.y = dice.randf() * TAU
	heap.scale = Vector3(dice.randf_range(0.8, 1.3), 1, dice.randf_range(0.8, 1.3))
	heap.visibility_range_end = 60.0
	var holder := RigidBody3D.new()
	holder.freeze = true
	holder.collision_layer = 0
	holder.collision_mask = 0
	holder.add_child(heap)
	add_child(holder)
	debris.append(holder)
