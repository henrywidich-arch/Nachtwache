extends SceneTree
## (v0.93) The rocket launcher's night with a chain of areas after the terminal (seam s1):
## once the steel door is blown, the way on is the passage behind it - the director goes to
## lift T-2, which stands at the passage's end (HiveLayout.BREACH_LIFT), not in the
## terminal; walking from the hall through the doorway leads to it, and its ride brings the
## squad to the first area of the chain.
##   Godot --headless --fixed-fps 60 --path . -s res://tools/convoy_lift_check.gd

var game: Node3D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 2
	var night := HiveLayout.with_tokyo(HiveLayout.plan_with(3, false, {"s1": 1, "s3": 1}), true)
	night["tokyo_job"] = TokyoTasks.CONVOY
	var hive: HiveDirector = game.hive
	hive.night = night
	hive.night_fresh = true
	hive.resume_at = "terminal"
	game.start_run()
	for i in range(60):
		await physics_frame
	var faults: Array[String] = []
	var map: HiveMap = game.cabin
	var tasks: TokyoTasks = hive.tokyo_tasks
	if tasks == null or tasks.convoy == null or not HiveLayout.breach_lift(map.night):
		print("CONVOY_LIFT_CHECK FAILED: no rocket launcher night with lift T-2 behind the door")
		quit(1)
		return
	for mate: Teammate in game.team:
		mate.set_physics_process(false)
		mate.set_process(false)
	var player: Survivor = game.player
	var spec := HiveLayout.BREACH_LIFT
	var cabin := Vector3(spec.rect.get_center().x, HiveMap.UNDER, spec.rect.get_center().y)
	print("stage %s, marker %s" % [hive.stage, hive.marker])
	if map.door_open("lift_terminal_b"):
		faults.append("lift T-2 is open before the door is blown")
	# The rocket strikes.
	tasks.convoy.told = true
	tasks.convoy._blow()
	await physics_frame
	print("after the blast: stage %s, goal '%s', marker %s, list %s" % [hive.stage, hive.goal, hive.marker, tasks.convoy.summary()])
	if not hive.stage.ends_with("_lift"):
		faults.append("the director did not go on to the lift (stage %s)" % hive.stage)
	if hive.marker.distance_to(cabin) > 1.0:
		faults.append("the marker is not on lift T-2 behind the door (%s)" % hive.marker)
	if not map.door_open("lift_terminal_b"):
		faults.append("lift T-2 did not open")
	# From the hall in front of the blown door to the cabin: through the passage.
	var before: Vector3 = tasks.convoy.door_at() + Vector3(6.0, -1.6, 0.0)
	before.y = HiveMap.UNDER
	var route: PackedVector3Array = map.path_between(before, cabin)
	var walk := 0.0
	var via_terminal := false
	for k in range(route.size()):
		if k > 0:
			walk += route[k - 1].distance_to(route[k])
		if route[k].z > -345.0:
			via_terminal = true
	print("from the doorway to the lift: %d points, %.0f m%s" % [route.size(), walk, " (through the terminal!)" if via_terminal else ""])
	if route.size() < 2 or route[route.size() - 1].distance_to(cabin) > 1.5 or via_terminal or walk > 70.0:
		faults.append("no short way from the blown door to the lift")
	# (With -Render and --out=<folder>: pictures of the way from the doorway to the lift.)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			await _shots(arg.trim_prefix("--out="), tasks.convoy, cabin)
	# Into the cabin: it waits for the squad, rides, and brings him to the chain's first area.
	var stage_before := hive.stage
	player.global_position = cabin + Vector3(0.6, 0.1, 0.0)
	player.velocity = Vector3.ZERO
	var frames := 0
	while hive.stage == stage_before and frames < 60 * 16:
		await physics_frame
		frames += 1
		player.health = 100.0
		for enemy in game.enemies.get_children():
			enemy.queue_free()
	var piece := map.piece_at(player.global_position)
	print("after the ride (%.1f s): stage %s, player at %s in %s" % [frames / 60.0, hive.stage, player.global_position, piece.get("id", "-")])
	if not hive.stage.begins_with("a") or piece.is_empty():
		faults.append("the ride did not bring him into the chain (stage %s)" % hive.stage)
	if faults.is_empty():
		print("CONVOY_LIFT_CHECK OK")
	else:
		for f in faults:
			print("FAULT ", f)
		print("CONVOY_LIFT_CHECK FAILED %d" % faults.size())
	quit(0 if faults.is_empty() else 1)

func _shots(folder: String, convoy: TokyoConvoy, cabin: Vector3) -> void:
	var player: Survivor = game.player
	var camera := Camera3D.new()
	camera.fov = 70.0
	camera.far = 300.0
	game.add_child(camera)
	camera.current = true
	var door := convoy.door_at()
	var z := HiveMap.BREACH_Z
	var views := [
		["breach_hall", door + Vector3(12.0, 0.2, 3.0), door + Vector3(-4.0, -0.4, 0.0)],
		["breach_passage", Vector3(58.5, HiveMap.UNDER + 1.7, z), Vector3(28.0, HiveMap.UNDER + 1.3, z)],
		["breach_bay", Vector3(30.0, HiveMap.UNDER + 1.7, -358.5), cabin + Vector3(0, 1.2, 0)],
		["breach_lift", Vector3(29.2, HiveMap.UNDER + 1.7, cabin.z), cabin + Vector3(0, 1.3, 0)]
	]
	for view: Array in views:
		player.global_position = (view[1] as Vector3) - Vector3(0, 1.6, 0)
		player.velocity = Vector3.ZERO
		camera.global_position = view[1]
		camera.look_at(view[2], Vector3.UP)
		for i in range(40):
			await process_frame
		var path := folder.path_join(str(view[0]) + ".png")
		root.get_texture().get_image().save_png(path)
		print("SHOT ", path)
	camera.queue_free()
