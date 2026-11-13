extends SceneTree
## What the graphics card spends its time on, on a map: GPU milliseconds from four
## headings with everything on, then with one thing switched off at a time (shadows of
## the lamps, soft shadows, bounced light, ambient occlusion, fog, glow, plants, the
## mesh detail threshold). Needs graphics (tools/godot_bg.ps1 -Render):
##   -s res://tools/perf_gpu.gd -- [--map=farm|hive|tokyo|jungle]

var game: Node3D
var map_id := "farm"

func _initialize() -> void:
	create_timer(900.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in range(n):
		await process_frame

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			map_id = arg.trim_prefix("--map=")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	if map_id == "farm":
		game.profile.mission = 1
		game.start_run()
	elif map_id == "hive":
		game.profile.mission = 2
		game.start_run()
	else:
		game.profile.mission = 2
		game.start_run(true)
		await _frames(20)
		game.sandbox.visit({"tokyo": Sandbox.TOKYO_VISIT, "jungle": Sandbox.JUNGLE_VISIT, "boss": Sandbox.BOSS_VISIT}[map_id])
	await _frames(120)
	game.player.set_physics_process(false)
	var env: Environment = null
	for node in root.find_children("*", "WorldEnvironment", true, false):
		if (node as WorldEnvironment).environment != null:
			env = (node as WorldEnvironment).environment
	var base := await _gpu()
	print("GPU %s all on: %.2f ms (frame %.2f ms)" % [map_id, base[0], base[1]])
	var omni: Array = []
	for node in root.find_children("*", "Light3D", true, false):
		var lamp := node as Light3D
		if lamp.shadow_enabled and not lamp is DirectionalLight3D and lamp.name != "Flashlight":
			omni.append(lamp)
	await _try("lamp shadows off (%d)" % omni.size(), base, func(on: bool) -> void:
		for lamp: Light3D in omni:
			lamp.shadow_enabled = on)
	await _try("soft lamp shadows off", base, func(on: bool) -> void:
		for lamp: Light3D in omni:
			if on:
				lamp.light_size = float(lamp.get_meta("size", lamp.light_size))
			else:
				lamp.set_meta("size", lamp.light_size)
				lamp.light_size = 0.0)
	var sun: Array = []
	for node in root.find_children("*", "DirectionalLight3D", true, false):
		if (node as Light3D).shadow_enabled:
			sun.append(node)
	await _try("moon shadow off", base, func(on: bool) -> void:
		for lamp: Light3D in sun:
			lamp.shadow_enabled = on)
	await _try("flashlight shadow off", base, func(on: bool) -> void:
		game.player.flashlight.shadow_enabled = on)
	if env != null:
		for flag in ["ssil_enabled", "ssao_enabled", "ssr_enabled", "volumetric_fog_enabled", "glow_enabled", "sdfgi_enabled"]:
			var was: bool = env.get(flag)
			if not was:
				continue
			await _try(flag + " off", base, func(on: bool) -> void: env.set(flag, on))
	var plants: Array = []
	for node in root.find_children("*", "MultiMeshInstance3D", true, false):
		if (node as Node3D).visible:
			plants.append(node)
	await _try("multimeshes hidden (%d)" % plants.size(), base, func(on: bool) -> void:
		for node: Node3D in plants:
			node.visible = on)
	await _try("mesh LOD threshold 4 px", base, func(on: bool) -> void:
		root.mesh_lod_threshold = 1.0 if on else 4.0)
	var particles: Array = []
	for node in root.find_children("*", "GPUParticles3D", true, false):
		if (node as GPUParticles3D).emitting:
			particles.append(node)
	await _try("particles off (%d)" % particles.size(), base, func(on: bool) -> void:
		for node: GPUParticles3D in particles:
			node.visible = on)
	await _try("render scale 0.77 (FSR)", base, func(on: bool) -> void:
		root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if on else Viewport.SCALING_3D_MODE_FSR
		root.scaling_3d_scale = 1.0 if on else 0.77)
	print("GPU_DONE")
	quit(0)

func _try(label: String, base: Array, switch: Callable) -> void:
	switch.call(false)
	await _frames(20)
	var off := await _gpu()
	switch.call(true)
	await _frames(20)
	print("GPU   %-32s %.2f ms (saves %.2f), frame %.2f ms" % [label, off[0], base[0] - off[0], off[1]])

## Mean GPU and frame time over four headings, half a second each.
func _gpu() -> Array:
	var vp := root.get_viewport_rid()
	var gpu := 0.0
	var frames := 0
	var from := Time.get_ticks_usec()
	for heading in range(4):
		game.player.rotation.y = heading * PI * 0.5
		await _frames(6)
		var end := Time.get_ticks_usec() + 500000
		while Time.get_ticks_usec() < end:
			await process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			frames += 1
	return [gpu / maxf(1, frames), (Time.get_ticks_usec() - from) / 1000.0 / maxf(1, frames)]
