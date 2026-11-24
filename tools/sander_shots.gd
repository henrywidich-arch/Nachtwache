extends SceneTree
## (v0.96) Pictures of the Sander Straße around 13a in daylight, from the places Henry's
## reference photos were taken from, and the area from above (needs graphics):
##   tools\godot_bg.ps1 -Render "-s res://tools/sander_shots.gd -- --out=<folder> [--only=01,05] [--night]"

const VIEWS := [
	# [name, eye, target, fov]
	["01_einfahrt", Vector3(17.2, 1.65, 44.0), Vector3(14.0, 2.5, -4.0), 62.0],
	["02_hof_garage", Vector3(11.8, 1.65, 9.5), Vector3(15.5, 2.0, -8.0), 70.0],
	["03_giebel", Vector3(18.6, 1.7, 5.5), Vector3(10.0, 3.4, 2.4), 74.0],
	["04_13c", Vector3(17.0, 1.65, 24.0), Vector3(1.0, 1.8, 19.0), 66.0],
	["05_gasse", Vector3(9.0, 1.65, 13.4), Vector3(-25.0, 2.0, 12.5), 62.0],
	["06_strasse_13", Vector3(-5.0, 1.8, 47.0), Vector3(5.0, 2.5, 25.0), 66.0],
	["07_strasse_einfahrt", Vector3(19.0, 1.8, 49.0), Vector3(18.0, 2.0, 30.0), 72.0],
	["08_im_see", Vector3(62.0, 1.7, 14.0), Vector3(30.0, 3.5, -2.0), 66.0],
	["09_feuerwehr", Vector3(14.0, 1.7, 41.0), Vector3(-26.0, 3.0, 72.0), 62.0],
	["10_mais", Vector3(10.0, 1.7, 40.5), Vector3(14.0, 2.0, 75.0), 66.0],
	["11_feuerwehr_nah", Vector3(-12.0, 1.7, 46.0), Vector3(-34.0, 3.0, 76.0), 70.0],
	["12_bruecke", Vector3(-20.0, 1.8, 43.5), Vector3(-130.0, 4.0, 46.0), 60.0],
	["13_bergheimer", Vector3(-30.0, 1.8, 46.0), Vector3(-22.0, 3.0, 20.0), 66.0],
	["14_garten_nachbar", Vector3(17.2, 1.65, 37.0), Vector3(30.0, 1.5, 12.0), 66.0],
]

func _initialize() -> void:
	call_deferred("_run")

func frames(count: int) -> void:
	for i in range(count):
		await process_frame

func _run() -> void:
	var out := "res://tools/ui_review/sander"
	var only: Array = []
	var night := "--night" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var game: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await frames(3)
	game.team_enabled = false
	game.sandbox.visit_id = "appenweier"
	game.start_run(true)
	await frames(30)
	var room: Node = game.sandbox
	room.set_daylight(not night)
	room.set_flat(false)
	room.set_bare(true)
	game.hud.visible = false
	game.player.weapon.hide()
	game.planner.set_process(false)
	if is_instance_valid(game.planner.marks) and not ("--marks" in OS.get_cmdline_user_args()):
		game.planner.marks.hide()
	# The squad and the player out of the pictures.
	game.player.global_position = Vector3(0, -30, 0)
	var camera := Camera3D.new()
	camera.cull_mask = 1
	game.add_child(camera)
	var views: Array = VIEWS.duplicate()
	for arg in OS.get_cmdline_user_args():
		# --view=name:x,y,z:tx,ty,tz[:fov] for a picture of its own.
		if arg.begins_with("--view="):
			var bits := arg.trim_prefix("--view=").split(":")
			var eye := bits[1].split_floats(",")
			var aim := bits[2].split_floats(",")
			views.append([bits[0], Vector3(eye[0], eye[1], eye[2]), Vector3(aim[0], aim[1], aim[2]), float(bits[3]) if bits.size() > 3 else 66.0])
			only.append(bits[0].substr(0, 2))
	for view in views:
		if not only.is_empty() and not only.has(str(view[0]).substr(0, 2)):
			continue
		camera.fov = float(view[3])
		camera.global_position = view[1]
		camera.look_at(view[2])
		camera.current = true
		await frames(6)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out.path_join(str(view[0]) + ".png")))
	if "--fps" in OS.get_cmdline_user_args():
		# How long a frame takes from a few places (the vsync is off in these runs).
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		for spot in [[Vector3(17.2, 1.65, 44.0), Vector3(14.0, 2.0, -4.0)], [Vector3(10.0, 1.7, 40.5), Vector3(30.0, 1.5, 80.0)], [Vector3(-60.0, 1.8, 43.0), Vector3(-110.0, 4.0, 45.0)], [Vector3(12.0, 1.7, 6.0), Vector3(-5.0, 1.5, 30.0)]]:
			camera.global_position = spot[0]
			camera.look_at(spot[1])
			await frames(20)
			var began := Time.get_ticks_usec()
			await frames(120)
			print("frame at %s: %.2f ms" % [str(spot[0]), (Time.get_ticks_usec() - began) / 120000.0])
	if only.is_empty() or only.has("top"):
		# From above: 13a, the drive, the neighbours (x -40..70, z -35..60), and the street west.
		var board: Node = game.planner
		await board.render(Rect2(-45, -35, 120, 100), ProjectSettings.globalize_path(out.path_join("20_oben_13a.png")), 2000)
		await board.render(Rect2(-175, -40, 230, 140), ProjectSettings.globalize_path(out.path_join("21_oben_west.png")), 2000)
	print("sander_shots: done -> ", ProjectSettings.globalize_path(out))
	quit(0)
