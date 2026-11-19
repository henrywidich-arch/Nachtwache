extends SceneTree
## (v0.94) Where the stutters in the simulation hall come from: the test room's visit to
## the hall, then phases - idle, infected coming one by one, a fight with them, all of them
## killed - and for each frame over 25 ms what happened in it (a spawn, a death, how many
## physics steps it had). Run with -Render (tools/godot_bg.ps1):
##   -s res://tools/tokyo_hitch.gd [-- --kind=mauler --count=14]

var game: Node3D
var frames := PackedFloat32Array()
var events: Array[String] = []
var hitches: Array[String] = []
var last_physics := 0

func _initialize() -> void:
	create_timer(600.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()

func _tick(phase: String, note: String = "") -> void:
	var before := Time.get_ticks_usec()
	await process_frame
	var took := (Time.get_ticks_usec() - before) / 1000.0
	var steps := Engine.get_physics_frames() - last_physics
	last_physics = Engine.get_physics_frames()
	frames.append(took)
	if took > 25.0:
		hitches.append("%s %.1f ms steps=%d enemies=%d %s" % [phase, took, steps, get_nodes_in_group("infected").size(), note])

func _phase(phase: String, seconds: float, each: Callable = Callable(), every := 1.0) -> void:
	var start := frames.size()
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	var next := Time.get_ticks_msec()
	while Time.get_ticks_msec() < end:
		var note := ""
		if each.is_valid() and Time.get_ticks_msec() >= next:
			next += int(every * 1000.0)
			var t := Time.get_ticks_usec()
			each.call()
			note = "after a call of %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0)
		await _tick(phase, note)
	print("HITCH_MON %s process=%.1f ms physics=%.1f ms active=%d pairs=%d islands=%d nodes=%d corpses=%d" % [phase, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)), int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)), int(Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), _corpses()])
	var part := frames.slice(start)
	var sorted := part.duplicate()
	sorted.sort()
	var sum := 0.0
	for f in part:
		sum += f
	print("HITCH_PHASE %s frames=%d mean=%.1f p95=%.1f p99=%.1f worst=%.1f" % [phase, part.size(), sum / maxf(1.0, part.size()), sorted[int(sorted.size() * 0.95)], sorted[int(sorted.size() * 0.99)], sorted[sorted.size() - 1]])

func _corpses() -> int:
	var n := 0
	for node in game.enemies.get_children():
		if node is Infected and (node as Infected).dead:
			n += 1
	return n

func _run() -> void:
	var kind := "mauler"
	var count := 14
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--kind="):
			kind = arg.trim_prefix("--kind=")
		if arg.begins_with("--count="):
			count = int(arg.trim_prefix("--count="))
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	for i in range(10):
		await process_frame
	game.start_run(true)
	for i in range(10):
		await process_frame
	game.sandbox.visit(Sandbox.TOKYO_VISIT)
	for i in range(120):
		await process_frame
	last_physics = Engine.get_physics_frames()
	var player: Survivor = game.player
	await _phase("idle", 6.0, func() -> void: player.rotation.y += 0.7, 0.5)
	game.sandbox.count = 1
	var made := 0
	await _phase("arrive", float(count), func() -> void:
		game.sandbox.spawn(kind)
		made += 1, 1.0)
	await _phase("fight", 8.0, func() -> void: player.rotation.y += 0.7, 0.5)
	await _phase("deaths", 6.0, func() -> void:
		var alive := get_nodes_in_group("infected")
		if not alive.is_empty():
			(alive[0] as Infected).receive_damage(99999.0, player.global_position, "", ""), 0.4)
	await _phase("after", 4.0)
	# (The same with the bodies gone: what they cost.)
	for node in game.enemies.get_children():
		node.queue_free()
	await _phase("cleared", 4.0)
	for h in hitches:
		print("HITCH ", h)
	print("HITCH_DONE %d hitches over 25 ms in %d frames" % [hitches.size(), frames.size()])
	quit(0)
