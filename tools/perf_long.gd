extends SceneTree
## (v0.95, Henry: "from some point on the map the game lags all the time") The frame rate
## over a whole night: the game runs as it is started (pass the bot's own arguments, e.g.
## --bot-check --bot-mode=villa --bot-speed=1 --bot-seconds=1200), and every few seconds
## this prints the stage, the frame time (mean, worst), CPU/GPU render time, script and
## physics time, nodes, objects drawn, draw calls, primitives, lights in the tree,
## particles that emit, enemies alive and bodies lying. A rise that stays is the lag.
## Needs graphics (tools/godot_bg.ps1 -Render):
##   -s res://tools/perf_long.gd -- --bot-check --bot-mode=villa --bot-speed=1 --bot-seconds=1200 [--every=5]

var game: Node3D
var every := 5.0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--every="):
			every = float(arg.trim_prefix("--every="))
	_run.call_deferred()

func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	print("LONG renderer %s, adapter %s" % [RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_name()])
	var vp := root.get_viewport_rid()
	while true:
		var frames := 0
		var spent := 0.0
		var worst := 0.0
		var cpu := 0.0
		var gpu := 0.0
		var script := 0.0
		var physics := 0.0
		var last := Time.get_ticks_usec()
		var end := last + int(every * 1000000.0)
		while true:
			await process_frame
			var now := Time.get_ticks_usec()
			var took := (now - last) / 1000.0
			last = now
			frames += 1
			spent += took
			worst = maxf(worst, took)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			script += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			if now >= end:
				break
		if not is_instance_valid(game):
			quit(0)
			return
		var n := maxi(1, frames)
		var lights := 0
		var particles := 0
		for node in game.find_children("*", "Light3D", true, false):
			if (node as Light3D).is_visible_in_tree() and (node as Light3D).light_energy > 0.0:
				lights += 1
		for node in game.find_children("*", "GPUParticles3D", true, false):
			if (node as GPUParticles3D).emitting and (node as GPUParticles3D).is_visible_in_tree():
				particles += 1
		for node in game.find_children("*", "CPUParticles3D", true, false):
			if (node as CPUParticles3D).emitting and (node as CPUParticles3D).is_visible_in_tree():
				particles += 1
		var alive := 0
		var bodies := 0
		for node in get_nodes_in_group("infected"):
			if (node as Infected).dead:
				bodies += 1
			else:
				alive += 1
		var stage := "-"
		if game.hive != null and game.hive.on:
			stage = str(game.hive.stage)
		var at: Vector3 = game.player.global_position if is_instance_valid(game.player) else Vector3.ZERO
		print("LONG t=%5.0f stage=%-12s fps=%5.0f mean=%5.1f worst=%6.1f cpu=%4.1f gpu=%4.1f script=%5.1f physics=%5.1f nodes=%6d objects=%5d draws=%5d prims=%5.0fk lights=%4d particles=%3d alive=%3d bodies=%3d at=%s" % [Time.get_ticks_msec() / 1000.0, stage, 1000.0 * frames / maxf(spent, 0.001), spent / n, worst, cpu / n, gpu / n, script / n, physics / n, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, lights, particles, alive, bodies, str(at.snapped(Vector3.ONE))])
