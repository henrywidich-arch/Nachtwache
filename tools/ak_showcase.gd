extends SceneTree
## Close pictures of the AK-47 model on its own, as the game draws it (its baked textures in
## Godot's light): both sides, at a slant from the front and the back, near the receiver and
## the sights, from above and below; with --skin=<id> painted as that skin. Run with
## tools/godot_bg.ps1 -Render:
##   -s res://tools/ak_showcase.gd -- --out=<folder> [--prefix=nachher_] [--skin=eisernerose] [--scene=res://...glb]

const VIEWS := [
	# name, camera position, looked-at point, fov (Godot space: barrel along -Z, up +Y; the
	# origin is the pistol grip, the muzzle 62 cm before it)
	["seite_links", Vector3(-1.05, 0.06, -0.19), Vector3(0.0, 0.035, -0.19), 46.0],
	["seite_rechts", Vector3(1.05, 0.06, -0.19), Vector3(0.0, 0.035, -0.19), 46.0],
	["schraeg_vorn", Vector3(-0.62, 0.30, -0.78), Vector3(0.0, 0.04, -0.2), 42.0],
	["schraeg_hinten", Vector3(0.55, 0.32, 0.42), Vector3(0.0, 0.06, -0.15), 42.0],
	["nah_gehaeuse_rechts", Vector3(0.30, 0.13, -0.10), Vector3(0.0, 0.065, -0.12), 40.0],
	["nah_gehaeuse_links", Vector3(-0.30, 0.10, -0.08), Vector3(0.0, 0.06, -0.10), 40.0],
	["nah_visier", Vector3(-0.10, 0.22, 0.02), Vector3(0.0, 0.11, -0.26), 40.0],
	["nah_mündung", Vector3(-0.20, 0.13, -0.80), Vector3(0.0, 0.08, -0.52), 40.0],
	["nah_magazin", Vector3(-0.32, -0.12, -0.36), Vector3(0.0, -0.04, -0.21), 40.0],
	["nah_schaft", Vector3(-0.36, 0.12, 0.08), Vector3(0.0, 0.04, 0.13), 40.0],
	["ego", Vector3(0.0, 0.17, 0.30), Vector3(0.0, 0.10, -0.6), 60.0],
]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var folder := "user://"
	var prefix := ""
	var skin := ""
	var scene_path := WeaponView.AK_SCENE
	var only: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		elif arg.begins_with("--prefix="):
			prefix = arg.trim_prefix("--prefix=")
		elif arg.begins_with("--skin="):
			skin = arg.trim_prefix("--skin=")
		elif arg.begins_with("--scene="):
			scene_path = arg.trim_prefix("--scene=")
		elif arg.begins_with("--only="):
			only = Array(arg.trim_prefix("--only=").split(","))
	DirAccess.make_dir_recursive_absolute(folder)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.32, 0.36, 0.42)
	sky_material.sky_horizon_color = Color(0.55, 0.56, 0.58)
	sky_material.ground_bottom_color = Color(0.12, 0.11, 0.10)
	sky_material.ground_horizon_color = Color(0.4, 0.39, 0.38)
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.20, 0.205, 0.215)
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.ssao_radius = 0.05
	env.ssao_intensity = 1.2
	world.environment = env
	root.add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, -35, 0)
	key.light_energy = 1.6
	key.light_color = Color(1.0, 0.96, 0.9)
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 4.0
	root.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 150, 0)
	rim.light_energy = 0.7
	rim.light_color = Color(0.8, 0.88, 1.0)
	root.add_child(rim)
	var camera := Camera3D.new()
	camera.near = 0.005
	camera.far = 50
	root.add_child(camera)
	camera.current = true
	var gun := (load(scene_path) as PackedScene).instantiate() as Node3D
	root.add_child(gun)
	if skin != "":
		WeaponSkins.apply(gun, skin)
	for i in range(10):
		await process_frame
	for entry in VIEWS:
		if not only.is_empty() and not (entry[0] in only):
			continue
		camera.fov = entry[3]
		camera.position = entry[1]
		camera.look_at(entry[2])
		await _save(folder.path_join(prefix + str(entry[0]) + ".png"))
	quit()

func _save(path: String) -> void:
	for i in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
