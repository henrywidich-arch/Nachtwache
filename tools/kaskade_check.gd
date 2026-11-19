extends SceneTree
## Checks the ways of the research cascade (scripts/areale/kaskade.gd, v0.95) on the map of
## the test room's showcase: from every way in to every way out, and from the way in to the
## middle of every band of every ring, the pit, the core's ring and each flight's landing,
## a path the path finder knows - and a body walks the longest of them (top south to the
## north tunnel) the way a companion moves (capsule, straight at the next point).
##   Godot --headless --fixed-fps 60 --path <project> -s res://tools/kaskade_check.gd
## Lines: WAY <from> -> <to> (none | ends n m off), WALK <name> ok|stuck at <point>,
## KASKADE ways=<n> bad=<n> walked=<n> stuck=<n>. Exit code 1 if anything was found.

const SPEED := 4.6
const GRAVITY := 22.0

func _initialize() -> void:
	create_timer(900.0).timeout.connect(func() -> void: quit(2))
	var map := HiveMap.new()
	map.night = HiveLayout.showcase()
	root.add_child(map)
	while not map.build_times.has("all"):
		await process_frame
	for id in map.areas:
		map.unlock(str(id), true)
	for door in map.doors:
		if str(door.kind) == "script":
			map.set_door(str(door.name), true, true)
	await physics_frame
	await physics_frame
	var piece := {}
	for entry: Dictionary in map.night.pieces:
		if str(entry.def) == "kaskade":
			piece = entry
	if piece.is_empty():
		print("KASKADE not in the showcase")
		quit(1)
		return
	var o: Vector3 = piece.origin
	var info := HiveLayout.info("kaskade")
	var ins: Array = []
	var outs: Array = []
	for port: Dictionary in info.ports:
		var spot := AreaKit.port_inside(o, info.size, port)
		if str(port.role) != "out":
			ins.append(["in %d@%.1f" % [int(port.side), float(port.y)], spot])
		if str(port.role) != "in":
			outs.append(["out %d@%.1f" % [int(port.side), float(port.y)], spot])
	var targets: Array = []
	var script: GDScript = load("res://scripts/areale/kaskade.gd")
	for k in range(1, 5):
		var bands: Dictionary = script.bands(k)
		for key: String in bands:
			var rect: Rect2 = bands[key]
			targets.append(["ring %d %s" % [k, key], o + Vector3(rect.get_center().x, float(script.H[k]), rect.get_center().y)])
	targets.append(["pit", o + Vector3(36.0, 0.0, 55.0)])
	targets.append(["core ring", o + Vector3(46.0, 4.2, 40.6)])
	for flight: Dictionary in script.FLIGHTS:
		var land: Rect2 = flight.landing
		targets.append(["landing %d" % int(flight.up), o + Vector3(land.get_center().x, float(script.H[int(flight.up)]), land.get_center().y)])
	for spot: Vector3 in (info.spots.switches as Array):
		targets.append(["switch", o + spot])
	for post: Array in info.posts:
		targets.append(["post %s" % str(post[0]), o + (post[1] as Vector3)])
	var ways := 0
	var bad := 0
	var longest: PackedVector3Array = PackedVector3Array()
	for a: Array in ins:
		for b: Array in outs + targets:
			ways += 1
			var route: PackedVector3Array = map.path_between(a[1], b[1])
			if route.is_empty() or route[route.size() - 1].distance_to(b[1]) > 2.0:
				bad += 1
				print("WAY %s -> %s%s" % [str(a[0]), str(b[0]), " (none)" if route.is_empty() else " (ends %.1f m off at %s)" % [route[route.size() - 1].distance_to(b[1]), str(route[route.size() - 1].snapped(Vector3.ONE * 0.1))]])
			elif str(a[0]).begins_with("in 2@16.8") and str(b[0]).begins_with("out 0@0"):
				longest = route
	# A body walks the way from the top (south) down to the north tunnel.
	var walked := 0
	var stuck := 0
	if longest.size() >= 2:
		walked += 1
		var at := await _walk(map, longest)
		if at != Vector3.INF:
			stuck += 1
			print("WALK top-south to north-tunnel stuck at %s (local %s)" % [str(at.snapped(Vector3.ONE * 0.1)), str((at - o).snapped(Vector3.ONE * 0.1))])
		else:
			print("WALK top-south to north-tunnel ok (%d points)" % longest.size())
	print("KASKADE ways=%d bad=%d walked=%d stuck=%d" % [ways, bad, walked, stuck])
	quit(0 if bad == 0 and stuck == 0 else 1)

## Walks a capsule along a route; INF when it got to the end, else where it stuck.
func _walk(map: HiveMap, route: PackedVector3Array) -> Vector3:
	var body := CharacterBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.75
	shape.shape = capsule
	shape.position = Vector3(0, 0.875, 0)
	body.add_child(shape)
	body.floor_snap_length = 0.5
	body.floor_max_angle = deg_to_rad(50.0)
	root.add_child(body)
	body.global_position = route[0] + Vector3(0, 0.1, 0)
	await physics_frame
	var step := 1
	var still := 0.0
	var last := body.global_position
	while step < route.size():
		var target := route[step]
		var flat := Vector3(target.x - body.global_position.x, 0, target.z - body.global_position.z)
		if flat.length() < 0.45:
			step += 1
			continue
		var move := flat.normalized() * SPEED
		body.velocity.x = move.x
		body.velocity.z = move.z
		body.velocity.y = 0.0 if body.is_on_floor() else body.velocity.y - GRAVITY / 60.0
		body.move_and_slide()
		await physics_frame
		if body.global_position.distance_to(last) < 0.02:
			still += 1.0 / 60.0
			if still > 2.0:
				var at := body.global_position
				body.queue_free()
				return at
		else:
			still = 0.0
		last = body.global_position
	body.queue_free()
	return Vector3.INF
