extends SceneTree
## (v0.94) Pictures of a fork of the old route of mission two (HiveLayout.old_route), as a
## night has it: every area open, every scripted door open but the wedged gates. Run with
## -Render (tools/godot_bg.ps1), never headless:
##   -s res://tools/fork_shots.gd -- --out=C:/shots --fork=entry=west
##       --view=name:x,y,z:x,y,z[:fov]  (as many as wanted)

func _initialize() -> void:
	create_timer(600.0).timeout.connect(func() -> void:
		print("SHOTS_WATCHDOG")
		quit(1))
	_run.call_deferred()

func _vector(text: String) -> Vector3:
	var parts := text.split(",")
	return Vector3(float(parts[0]), float(parts[1]), float(parts[2]))

func _run() -> void:
	var folder := "user://"
	var fork := "entry=west"
	var views: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		elif arg.begins_with("--fork="):
			fork = arg.trim_prefix("--fork=")
		elif arg.begins_with("--view="):
			views.append(arg.trim_prefix("--view=").split(":"))
	var pick := fork.split("=")
	var map := HiveMap.new()
	map.night = HiveLayout.old_visit(pick[0], pick[1])
	root.add_child(map)
	while not map.build_times.has("all"):
		await process_frame
	for id in map.areas:
		map.unlock(str(id), true)
	for id in map.door_of:
		if not str(id).ends_with("_wedged"):
			map.set_door(str(id), true)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.far = 400.0
	var torch := SpotLight3D.new()
	torch.spot_range = 30.0
	torch.spot_angle = 35.0
	torch.light_energy = 1.4
	camera.add_child(torch)
	for view: PackedStringArray in views:
		camera.position = _vector(view[1])
		camera.fov = float(view[3]) if view.size() > 3 else 75.0
		camera.look_at(_vector(view[2]), Vector3.UP)
		for i in range(40):
			map.feel(PackedVector3Array([camera.position]))
			await process_frame
		var image := root.get_texture().get_image()
		var path := folder.path_join(str(view[0]) + ".png")
		image.save_png(path)
		print("SHOT ", path)
	quit(0)
