extends SceneTree
## (v0.94) Walks a fork of the old route leg by leg and prints where a way breaks.
##   Godot --headless --path . -s res://tools/fork_probe.gd -- --fork=labs=east

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var fork := "labs=east"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fork="):
			fork = arg.trim_prefix("--fork=")
	var pick := fork.split("=")
	var map := HiveMap.new()
	map.night = HiveLayout.old_visit(pick[0], pick[1])
	root.add_child(map)
	while not map.build_times.has("all"):
		await process_frame
	for id in map.areas:
		map.unlock(str(id), true)
	var u := HiveMap.UNDER
	var legs := {
		"labs=east": [Vector3(0, u, -505), Vector3(10, u, -535), Vector3(30, u, -539), Vector3(34, u, -545), Vector3(34, u, -572), Vector3(31, u, -573), Vector3(0, u, -573)],
		"labs=west": [Vector3(0, u, -505), Vector3(-12, u, -530), Vector3(-7, u, -540), Vector3(-6, u, -550), Vector3(0, u, -573)],
		"villa=east": [Vector3(0, 0, 16), Vector3(15, 0, 15), Vector3(17, 0, 2), Vector3(0, 0, 2)],
		"villa=west": [Vector3(0, 0, 16), Vector3(-15, 0, 15), Vector3(-17, 0, 2), Vector3(0, 0, 2)],
		"exit=east": [Vector3(0, u, -420), Vector3(30, u, -414), Vector3(35.5, u, -440), Vector3(38.7, u, -447), Vector3(50, u, -455)]
	}
	var spots: Array = legs.get(fork, [])
	for i in range(spots.size() - 1):
		var a: Vector3 = spots[i]
		var b: Vector3 = spots[i + 1]
		var route := map.path_between(a, b)
		var room_a: Dictionary = map.room_at(a)
		var room_b: Dictionary = map.room_at(b)
		print("%s (%s) -> %s (%s): %d points" % [a, room_a.get("id", "-"), b, room_b.get("id", "-"), route.size()])
	for door in map.doors:
		if str(door.a) in ["cold_stub", "cold_gang", "cryo", "plant_e"] or str(door.get("b", "")) in ["cold_stub", "cold_gang", "plant_e"]:
			print("door %s -> %s at %s width %.1f kind %s shut %s" % [door.a, door.get("b", ""), door.pos, float(door.width), door.kind, door.shut])
	quit(0)
