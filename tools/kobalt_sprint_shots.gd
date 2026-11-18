extends SceneTree
## A weapon as the player sees it while running (player._animate_weapon's sprint pose), and
## from the side, close: checks that no part of it floats beside the gun.
##   tools/godot_bg.ps1 -Render -GodotArgs "-s res://tools/kobalt_sprint_shots.gd -- --out=<folder> [--gun=kobalt]"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var folder := "user://"
	var id := "kobalt"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		elif arg.begins_with("--gun="):
			id = arg.trim_prefix("--gun=")
	DirAccess.make_dir_recursive_absolute(folder)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.55, 0.66, 0.8)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.75, 0.78, 0.82)
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	root.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = Survivor.BASE_FOV + 5.0
	camera.near = 0.02
	root.add_child(camera)
	camera.current = true
	var gun := WeaponView.build(id)
	camera.add_child(gun)
	var view: Dictionary = WeaponView.VIEWS[id]
	for i in range(10):
		await process_frame
	gun.position = (view.hip as Vector3) + Vector3(0.012, -0.04, 0.035)
	gun.rotation = (view.hip_angles as Vector3) * (PI / 180.0) + Vector3(-0.22, 0.45, -0.14)
	await _save(folder.path_join(id + "_rennen.png"))
	gun.position = view.hip
	gun.rotation = (view.hip_angles as Vector3) * (PI / 180.0)
	await _save(folder.path_join(id + "_huefte.png"))
	for node in gun.find_children("*", "MeshInstance3D", true, false):
		var m := node as MeshInstance3D
		print("MESH ", gun.get_path_to(m), " visible=", m.is_visible_in_tree(), " aabb=", gun.global_transform.affine_inverse() * m.global_transform * m.get_aabb())
	camera.remove_child(gun)
	root.add_child(gun)
	gun.position = Vector3.ZERO
	gun.rotation = Vector3(0, PI * 0.5, 0)
	camera.fov = 40
	camera.position = Vector3(0.0, 0.05, 1.2)
	camera.look_at(Vector3(0.0, 0.0, 0.0))
	await _save(folder.path_join(id + "_seite.png"))
	camera.position = Vector3(0.6, 0.4, 0.9)
	camera.look_at(Vector3(0.0, 0.0, 0.0))
	await _save(folder.path_join(id + "_schraeg.png"))
	quit()

func _save(path: String) -> void:
	for i in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
