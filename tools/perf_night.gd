extends SceneTree
## (v0.95, Henry's lag.png: from some point of a night - the administration, after the
## research cascade - the game lagged all the time.) A night of mission two with the cascade
## in it: the frame time at the security desk of the administration before the squad has
## been in the cascade, then in the cascade, then at the same desk again; and the same desk
## in a night without the cascade. Prints what is drawn and what runs each time.
## With -Render: -s res://tools/perf_night.gd [-- --seed=N]

var game: Node3D

func _initialize() -> void:
	create_timer(900.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()

func _frames(count: int) -> void:
	for i in range(count):
		await process_frame

func _run() -> void:
	var wanted := -1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			wanted = int(arg.trim_prefix("--seed="))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 2
	var with_cascade := wanted
	var without := -1
	for seed_value in range(1, 400):
		var night := HiveLayout.plan(seed_value)
		var has := (night.get("areas", []) as Array).has("kaskade")
		if has and with_cascade < 0:
			with_cascade = seed_value
		if not has and without < 0 and not (night.get("areas", []) as Array).is_empty():
			without = seed_value
		if with_cascade >= 0 and without >= 0:
			break
	for pass_seed in [with_cascade, without]:
		game.hive.seed_wanted = pass_seed
		game.hive.night = {}
		game.hive.night_fresh = false
		game.start_run()
		await _frames(120)
		var map := game.cabin as HiveMap
		print("NIGHT seed=%d areas=%s" % [pass_seed, str(map.night.get("areas", []))])
		var desk: Vector3 = game.hive._point("security")
		await _at("seed %d security before" % pass_seed, desk)
		for piece: Dictionary in map.night.pieces:
			if str(piece.def) == "kaskade":
				await _at("seed %d kaskade" % pass_seed, map.points.get("%s_middle" % piece.id, piece.origin))
				await _at("seed %d security after kaskade" % pass_seed, desk)
		await _at("seed %d terminal" % pass_seed, map.points.get("terminal", desk))
	quit(0)

## What is drawn although it lies far from the eye (in view of the camera, visible in the
## tree): counted by the zone or node it hangs under.
func _far(label: String) -> void:
	var eye: Camera3D = game.player.camera
	var groups := {}
	for node in game.cabin.find_children("*", "VisualInstance3D", true, false):
		var thing := node as VisualInstance3D
		if not thing.is_visible_in_tree():
			continue
		var box := thing.get_aabb()
		var centre: Vector3 = thing.global_transform * box.get_center()
		var gap := centre.distance_to(eye.global_position)
		if gap < 60.0 or eye.is_position_behind(centre):
			continue
		var owner_node: Node = thing
		while owner_node.get_parent() != game.cabin and owner_node.get_parent() != null:
			owner_node = owner_node.get_parent()
		var key := "%s/%s" % [owner_node.name, thing.get_class()]
		var entry: Array = groups.get(key, [0, 0.0])
		entry[0] = int(entry[0]) + 1
		entry[1] = float(entry[1]) + (box.size.length() if thing is GeometryInstance3D else 0.0)
		groups[key] = entry
	var keys := groups.keys()
	keys.sort_custom(func(a, b) -> bool: return int(groups[a][0]) > int(groups[b][0]))
	for key in keys.slice(0, 25):
		print("FAR %s  %-44s %4d" % [label, key, int(groups[key][0])])

func _at(label: String, at: Vector3) -> void:
	var player: Survivor = game.player
	player.global_position = at + Vector3(0, 0.1, 0)
	player.velocity = Vector3.ZERO
	await _frames(40)
	var vp := root.get_viewport_rid()
	for heading in range(2):
		player.rotation.y = heading * PI
		await _frames(10)
		var frames := 0
		var spent := 0.0
		var cpu := 0.0
		var gpu := 0.0
		var script := 0.0
		var physics := 0.0
		var last := Time.get_ticks_usec()
		var end := last + 2000000
		while true:
			await process_frame
			var now := Time.get_ticks_usec()
			spent += (now - last) / 1000.0
			last = now
			frames += 1
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			script += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			if now >= end:
				break
		var n := maxi(1, frames)
		var lights := 0
		for node in game.find_children("*", "Light3D", true, false):
			if (node as Light3D).is_visible_in_tree() and (node as Light3D).light_energy > 0.0:
				lights += 1
		var particles := 0
		for node in game.find_children("*", "GPUParticles3D", true, false):
			if (node as GPUParticles3D).is_visible_in_tree() and (node as GPUParticles3D).emitting:
				particles += (node as GPUParticles3D).amount
		if "--far" in OS.get_cmdline_user_args() and gpu / n > 10.0:
			_far(label)
		print("SPOT %-34s look %d fps %4.0f mean %5.1f cpu %4.1f gpu %4.1f script %5.1f physics %5.1f draws %5d objects %5d prims %5.0fk lights %d particles %d nodes %d" % [label, heading, 1000.0 * frames / spent, spent / n, cpu / n, gpu / n, script / n, physics / n, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, lights, particles, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
