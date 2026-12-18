extends SceneTree
## Pictures of everything that burns, and what it costs (FireLook). The same views with the
## fire of v1.01: add --old-fire.
##   powershell -ExecutionPolicy Bypass -File tools\godot_bg.ps1 -Render " --disable-vsync -s res://tools/fire_shots.gd -- --no-warm-up --out=<folder> [--only=pool,zombie,heli,barn,hearth,stream,cost] [--old-fire]"

var game: Node3D
var out := ""
var only: PackedStringArray = []

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	_watch.call_deferred()
	_run.call_deferred()

func _watch() -> void:
	await create_timer(170.0, true, false, true).timeout
	print("TIMEOUT")
	quit(2)

func _wants(part: String) -> bool:
	return only.is_empty() or part in only

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _look(from: Vector3, to: Vector3, title: String, count: int = 1) -> void:
	for layer in game.find_children("*", "CanvasLayer", true, false):
		layer.offset = Vector2(9000, 0)
	var eye := Camera3D.new()
	eye.fov = 60.0
	game.add_child(eye)
	eye.look_at_from_position(from, to)
	eye.current = true
	await _wait(0.4)
	for i in range(count):
		await _wait(0.12)
		await process_frame
		root.get_viewport().get_texture().get_image().save_png(out.path_join("%s%s.png" % [title, "" if count == 1 else "_%d" % i]))
	print("saved ", title)
	game.player.camera.current = true
	eye.queue_free()

func _cost(title: String, from: Vector3, to: Vector3) -> void:
	var eye := Camera3D.new()
	game.add_child(eye)
	eye.look_at_from_position(from, to)
	eye.current = true
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	await _wait(1.0)
	var gpu := 0.0
	var cpu := 0.0
	var start := Time.get_ticks_usec()
	for i in range(240):
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
		cpu += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	print("COST %-12s frame %.2f ms  gpu %.2f ms  process %.2f ms" % [title, (Time.get_ticks_usec() - start) / 240000.0, gpu / 240.0, cpu / 240.0])
	game.player.camera.current = true
	eye.queue_free()

func _run() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 1
	game.team_enabled = false
	game.start_run(true)
	await _wait(0.5)
	game.sandbox.god = true
	game.sandbox.set_daylight(false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var events: FarmEvents = game.farm_events
	game.player.global_position = Vector3(8, 0.1, -2)
	print("NEW FIRE " if FireLook.on() else "OLD FIRE")
	if _wants("hearth"):
		await _look(Vector3(8.6, 1.4, float(game.cabin.get_node("Fire").position.z) + 0.5), game.cabin.get_node("Fire").position + Vector3(0, 0.5, 0), "hearth")
	if _wants("pool"):
		game.fire.ignite(Vector3(-4, 0, 30))
		await _wait(2.0)
		await _look(Vector3(-4, 1.7, 22.5), Vector3(-4, 0.9, 30), "pool")
		await _look(Vector3(-4, 6.0, 25.5), Vector3(-4, 0.0, 30), "pool_above")
		game.sandbox.set_daylight(true)
		await _look(Vector3(-4, 1.7, 22.5), Vector3(-4, 0.9, 30), "pool_day")
		game.sandbox.set_daylight(false)
		game.fire.clear()
	if _wants("stream"):
		var stream: CPUParticles3D = game.fx.flame_stream()
		game.add_child(stream)
		stream.global_position = Vector3(-8, 1.3, 30)
		stream.look_at(Vector3(6, 1.3, 30))
		stream.emitting = true
		await _wait(1.2)
		await _look(Vector3(-3, 2.0, 22.0), Vector3(-3, 1.3, 30), "stream")
		await _look(Vector3(-9.2, 1.7, 29.7), Vector3(0, 1.2, 30.2), "stream_behind")
		stream.queue_free()
	if _wants("zombie"):
		for kind: String in ["fire_zombie", "mauler"]:
			var one: Infected = game.spawn_enemy(kind, "", Vector3(-9, 0, 30))
			for i in range(40):
				await physics_frame
			if kind == "mauler":
				one.ignite(30.0)
			one.velocity = Vector3.ZERO
			await _wait(1.2)
			one.process_mode = Node.PROCESS_MODE_DISABLED
			for fire: CPUParticles3D in one.find_children("*", "CPUParticles3D", true, false):
				fire.process_mode = Node.PROCESS_MODE_ALWAYS
			await _wait(0.5)
			var chest: Vector3 = one.model.head_position()
			chest.y -= 0.6
			var gaze := one.model.global_basis.z.normalized().rotated(Vector3.UP, 0.6)
			await _look(chest + gaze * 3.4 + Vector3.UP * 0.4, chest, kind)
			one.queue_free()
	if _wants("heli"):
		# (The same place in every run, so that pictures can be compared.)
		events.dice.seed = 7
		seed(7)
		events.begin("heli")
		var site: Vector3 = events.crash.at
		var front := Vector3(-sin(float(events.crash.yaw)), 0, -cos(float(events.crash.yaw)))
		while events.crash_clock >= 0.0 and events.crash_clock < 4.4:
			await process_frame
		await _look(site + Vector3(-12, 5, -8), events.heli.global_position, "heli_fall")
		while events.crash_clock >= 0.0:
			await process_frame
		await _wait(9.0)
		var side := Vector3(front.z, 0, -front.x)
		print("site ", site, " front ", front)
		await _look(site + side * 11.0 + front * 4.0 + Vector3.UP * 2.2, site + Vector3.UP * 1.6, "heli")
		await _look(site - front * 15.0 + side * 3.0 + Vector3.UP * 3.0, site + Vector3.UP * 1.2, "heli_back")
		await _cost("heli", site + side * 11.0 + Vector3.UP * 2.2, site + Vector3.UP * 1.6)
		events.clear()
	if _wants("barn"):
		events.begin("barn")
		await _wait(14.0)
		await _look(Vector3(19, 2.0, 4), Vector3(29, 6, -18), "barn")
		await _look(Vector3(40, 3.0, -2), Vector3(32, 4, -18), "barn_east")
		await _cost("barn", Vector3(19, 2.0, 4), Vector3(29, 6, -18))
		events.clear()
	for node in game.enemies.get_children():
		node.queue_free()
	if _wants("cost"):
		# Twenty burning infected and two pools, seen from close by.
		await _wait(0.5)
		await _cost("empty", Vector3(-4, 1.7, 22), Vector3(-4, 1.0, 32))
		var all: Array = []
		for i in range(20):
			var one: Infected = game.spawn_enemy("mauler", "", Vector3(-9 + (i % 5) * 2.2, 0, 27 + (i / 5) * 2.2))
			all.append(one)
		await _wait(0.5)
		for one: Infected in all:
			one.set_physics_process(false)
		await _cost("20 cold", Vector3(-4, 1.7, 22), Vector3(-4, 1.0, 32))
		for one: Infected in all:
			one._show_flames(true)
		await _cost("20 burning", Vector3(-4, 1.7, 22), Vector3(-4, 1.0, 32))
		game.fire.ignite(Vector3(-7, 0, 29))
		game.fire.ignite(Vector3(-1, 0, 29))
		await _cost("and 2 pools", Vector3(-4, 1.7, 22), Vector3(-4, 1.0, 32))
		await _look(Vector3(-4, 1.7, 22), Vector3(-4, 1.0, 32), "crowd")
	quit(0)
