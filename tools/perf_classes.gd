extends SceneTree
## Script time per script during a fight: takes over _process and _physics_process of
## every scripted node (calls them itself, timed) and prints the milliseconds per frame
## each script costs, most first. Headless is enough:
##   Godot --headless --fixed-fps 60 --path . -s res://tools/perf_classes.gd -- [--map=farm|station|tokyo|jungle|boss] [--count=14] [--seconds=10]

var game: Node3D
var map_id := "station"
var count := 14
var seconds := 10.0
var taken_physics := {}
var taken_process := {}
var spent := {}
var frames := 0

func _initialize() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
		print("CLASSES_WATCHDOG")
		quit(1))
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in range(n):
		await process_frame

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			map_id = arg.trim_prefix("--map=")
		elif arg.begins_with("--count="):
			count = int(arg.trim_prefix("--count="))
		elif arg.begins_with("--seconds="):
			seconds = float(arg.trim_prefix("--seconds="))
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	if map_id == "farm":
		game.profile.mission = 1
		game.start_run()
	elif map_id.begins_with("stage:"):
		# (v0.95) A stage of mission two as a night has it: --map=stage:security[:seed]
		var parts := map_id.split(":")
		game.profile.mission = 2
		if parts.size() > 2:
			game.hive.seed_wanted = int(parts[2])
			game.hive.night = {}
			game.hive.night_fresh = false
		game.start_run()
		await _frames(60)
		var hive := game.cabin as HiveMap
		for id in hive.areas:
			hive.unlock(str(id), true)
		game.hive._enter(parts[1])
		await _frames(5)
		game.player.global_position = game.hive.marker + Vector3(0, 0.08, 0)
	elif map_id in ["tokyo", "jungle", "boss"]:
		game.profile.mission = 2
		game.start_run(true)
		await _frames(20)
		game.sandbox.visit({"tokyo": Sandbox.TOKYO_VISIT, "jungle": Sandbox.JUNGLE_VISIT, "boss": Sandbox.BOSS_VISIT}[map_id])
	else:
		game.profile.mission = 2
		game.start_run()
		await _frames(60)
		var hive := game.cabin as HiveMap
		for id in hive.areas:
			hive.unlock(str(id), true)
		game.player.global_position = (hive.points.platform as Vector3) + Vector3(0, 0.08, 0)
	await _frames(90)
	if count > 0 and map_id not in ["jungle", "boss"]:
		game.sandbox.count = count
		game.sandbox.spawn("mauler")
	await _frames(30)
	physics_frame.connect(_physics_tick)
	process_frame.connect(_process_tick)
	var from := Time.get_ticks_usec()
	var whole := 0
	while Time.get_ticks_usec() - from < int(seconds * 1000000.0):
		if whole % 20 == 0:
			_take_over()
		await process_frame
		whole += 1
	var wall := (Time.get_ticks_usec() - from) / 1000.0 / maxf(1.0, whole)
	physics_frame.disconnect(_physics_tick)
	process_frame.disconnect(_process_tick)
	var keys := spent.keys()
	keys.sort_custom(func(a, b) -> bool: return float(spent[a]) > float(spent[b]))
	var total := 0.0
	for key in keys:
		total += float(spent[key])
	print("CLASSES %s: frame %.2f ms, scripts %.2f ms per frame (%d frames, %d infected alive)" % [map_id, wall, total / 1000.0 / maxf(1, frames), whole, _alive()])
	for key in keys.slice(0, 30):
		print("CLASSES  %-34s %.3f ms" % [key, float(spent[key]) / 1000.0 / maxf(1, frames)])
	print("CLASSES_DONE")
	quit(0)

func _alive() -> int:
	var n := 0
	for node in get_nodes_in_group("infected"):
		if not (node as Infected).dead:
			n += 1
	return n

func _name(node: Node) -> String:
	var script: Script = node.get_script()
	return script.resource_path.get_file() if script != null else node.get_class()

func _take_over() -> void:
	for node in root.find_children("*", "", true, false):
		if node.get_script() == null:
			continue
		var id := node.get_instance_id()
		if node.is_physics_processing() and node.has_method("_physics_process"):
			node.set_physics_process(false)
			taken_physics[id] = node
		if node.is_processing() and node.has_method("_process"):
			node.set_process(false)
			taken_process[id] = node

func _physics_tick() -> void:
	var dt := 1.0 / Engine.physics_ticks_per_second
	_call(taken_physics, "_physics_process", dt, " (physics)")

func _process_tick() -> void:
	frames += 1
	_call(taken_process, "_process", game.get_process_delta_time(), "")

func _call(table: Dictionary, method: String, dt: float, tag: String) -> void:
	for id in table.keys():
		var node = table[id]
		if not is_instance_valid(node) or not (node as Node).is_inside_tree():
			table.erase(id)
			continue
		if not node.can_process():
			continue
		var t := Time.get_ticks_usec()
		node.call(method, dt)
		var key := _name(node) + tag
		var took := float(Time.get_ticks_usec() - t)
		spent[key] = float(spent.get(key, 0.0)) + took
		if took > 4000.0:
			print("CLASSES spike %s %.1f ms (%s)" % [key, took / 1000.0, node.name])
