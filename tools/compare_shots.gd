extends SceneTree
## Pictures of the model comparison in the test room (F1 > WELT > MODELLVERGLEICH): the
## player's own view on arrival, and close views of both models from the same angle.
## Run windowed (tools/godot_bg.ps1 -Render):
##   Godot --path . --resolution 1600x900 -s res://tools/compare_shots.gd -- --out=<folder> [--night]

var game: Node3D
var folder := "user://compare_shots"

func _initialize() -> void:
	_run.call_deferred()

func _frames(count: int) -> void:
	for i in range(count):
		await process_frame

func _shot(file: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(file))

func _run() -> void:
	var night := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg == "--night":
			night = true
	DirAccess.make_dir_recursive_absolute(folder)
	# (A watchdog: a SceneTree script that errors never quits.)
	create_timer(240.0).timeout.connect(func() -> void:
		print("PROBLEM: timed out")
		quit(2))
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 1
	game.team_enabled = false
	game.start_run(true)
	await _frames(30)
	var room: Sandbox = game.sandbox
	var started := Time.get_ticks_msec()
	room.show_models()
	print("COMPARE built in %d ms" % (Time.get_ticks_msec() - started))
	if night:
		room.set_daylight(false)
	for path in room.model_facts:
		print("COMPARE ", path, " ", room.model_facts[path])
	await _frames(90)
	await _shot("01_ankunft.png")
	game.player.set_physics_process(false)
	var eye := Camera3D.new()
	eye.fov = 50.0
	game.add_child(eye)
	eye.make_current()
	room.set_bare(true)
	var half: float = Sandbox.MODEL_APART * 0.5
	# [name, eye, target] relative to the platform; each close view the same for both cars.
	var views := [
		["02_beide", Vector3(0, 2.6, 9.5), Vector3(0, 0.9, 0)],
		["03_high_nah", Vector3(-half + 0.9, 1.5, 2.4), Vector3(-half + 0.9, 0.8, 0)],
		["04_low_nah", Vector3(half + 0.9, 1.5, 2.4), Vector3(half + 0.9, 0.8, 0)],
		["05_high_vorn", Vector3(-half - 3.4, 1.4, 1.6), Vector3(-half, 0.7, 0)],
		["06_low_vorn", Vector3(half - 3.4, 1.4, 1.6), Vector3(half, 0.7, 0)],
		["07_high_rad", Vector3(-half + 1.4, 0.9, 1.9), Vector3(-half + 1.4, 0.6, 0)],
		["08_low_rad", Vector3(half + 1.4, 0.9, 1.9), Vector3(half + 1.4, 0.6, 0)],
	]
	for view: Array in views:
		eye.global_position = Sandbox.SHOWROOM_AT + (view[1] as Vector3)
		eye.look_at(Sandbox.SHOWROOM_AT + (view[2] as Vector3))
		await _shot(str(view[0]) + ".png")
	print("COMPARE done")
	quit(0)
