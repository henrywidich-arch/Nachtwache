extends SceneTree
## Pictures of the HUD's markers (v0.93): mission 2 from the landing and at the station
## (fuses night), looking at the goal and turned away from it (arrow at the edge).
##   tools/godot_bg.ps1 -Render -GodotArgs "-s res://tools/marker_shots.gd -- --out=<folder>"

var out := ""

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	var main_scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	var game := (load(main_scene) as PackedScene).instantiate()
	root.add_child(game)
	await _frames(30)
	var profile: Profile = game.profile
	profile.stored = false
	game.story_in_checks = false
	profile.mission = 2
	game.hive.station_wanted = "fuses"
	game.hive.resume_at = "descent"
	game.start_run()
	await _frames(60)
	game.hive._end_intro()
	await _frames(20)
	game.spawn_queue.clear()
	await _shoot(game, "landing")
	# At the station, the train coming up: the control room and the fuses are marked.
	game.hive._enter("deal")
	game.player.global_position = game.hive._point("platform") + Vector3(0, 0.1, 6)
	await _frames(30)
	await _shoot(game, "bahnhof")
	quit(0)

func _shoot(game: Node3D, tag: String) -> void:
	for enemy in game.enemies.get_children():
		enemy.queue_free()
	game.hud.banner_left = 0
	game.hud.radio_left = 0
	var marks: Array = game.markers()
	print("MARKS %s: %s" % [tag, str(marks.map(func(m: Dictionary) -> String: return str(m.text)))])
	if marks.is_empty():
		return
	var look: Vector3 = (marks[0].pos as Vector3) - game.player.global_position
	game.player.rotation.y = atan2(-look.x, -look.z) + 0.25
	game.player.camera.rotation.x = 0.0
	await _frames(12)
	await _save(out.path_join(tag + "_vorne.png"))
	game.player.rotation.y += PI * 0.75
	await _frames(12)
	await _save(out.path_join(tag + "_weg.png"))

func _frames(count: int) -> void:
	for i in range(count):
		await process_frame

func _save(path: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
