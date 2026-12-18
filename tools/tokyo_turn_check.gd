extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 2
	game.hive.resume_at = "terminal"
	game.hive.tokyo_wanted = 1
	game.hive.tokyo_job_wanted = "bahn"
	game.start_run()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var p: Survivor = game.player
	p.global_position = game.cabin.tokyo.origin + Vector3(0,0.06,0)
	for i in 45:
		await process_frame
	var hall: TokyoHall = game.cabin.tokyo
	if not game.sounds.dry or hall.find_child("SimRain", true, false) != null:
		print("FAIL rain in Tokyo")
		quit(1)
		return
	for source: AudioStreamPlayer3D in hall.find_children("*", "AudioStreamPlayer3D", true, false):
		if source.stream and source.stream.resource_path.ends_with("/rain.ogg"):
			print("FAIL Tokyo rain audio")
			quit(1)
			return
	print("TOKYO DRY OK")
	for lap in 2:
		var times: Array[float] = []
		var calls := 0
		var tris := 0
		var start := Time.get_ticks_usec()
		var last := start
		for i in 180:
			p.rotation.y = TAU*i/180.0
			await process_frame
			var now := Time.get_ticks_usec()
			times.append((now-last)*0.001)
			last = now
			calls += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			tris += int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("res://tools/ui_review/controls")
		root.get_texture().get_image().save_png("res://tools/ui_review/controls/crossing.png")
		times.sort()
		print("FPS lap %d %.1f median %.1f p95 %.1f max %.1f draw %.0f tris %.0f" % [lap,180000000.0/(last-start),times[90],times[171],times[-1],calls/180.0,tris/180.0])
	quit()
