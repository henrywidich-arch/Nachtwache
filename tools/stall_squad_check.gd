extends SceneTree
## Puts a companion on every free spot around the weapon stall, calls it to the front door
## and prints which ones need long or stay behind.
##   tools\godot_bg.ps1 "-s res://tools/stall_squad_check.gd"

func _steps(count: int) -> void:
	for i in range(count):
		await physics_frame

func _run() -> void:
	var game: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await _steps(10)
	game.team_enabled = true
	game.intro_skipped = true
	game.profile.mission = 1
	game.start_run()
	game.preparation_left = 9999.0
	await _steps(10)
	var map: Node3D = game.cabin
	game.player.controlled = false
	var late := 0
	var tried := 0
	var slowest := 0.0
	var body := CapsuleShape3D.new()
	body.radius = 0.34
	body.height = 1.75
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 1 | 16
	for x in [-2.7, -2.3, -1.9, -1.5, -1.0, -0.5, 0.0, 0.5, 1.0, 1.5, 1.9, 2.3, 2.7]:
		for z in [-2.4, -1.9, -1.5, -1.1, -0.7, -0.3, 0.1]:
			# (Nobody gets in behind the counter.)
			if absf(x) < 1.7 and z < -1.8:
				continue
			var spot := Vector3(x, 0.05, z)
			query.transform.origin = spot + Vector3(0, 0.93, 0)
			if not root.get_world_3d().direct_space_state.intersect_shape(query).is_empty():
				continue
			game.player.global_position = Vector3(0, 0.05, 7.0)
			var mate: Node3D = game.team[tried % game.team.size()]
			mate.global_position = spot
			mate.velocity = Vector3.ZERO
			tried += 1
			var took := 0
			while took < 480 and mate.global_position.distance_to(game.player.global_position) > 5.0:
				await physics_frame
				took += 1
			slowest = maxf(slowest, took / 60.0)
			if took > 260:
				late += 1
				print("LATE from %s after %.1f s at %s" % [spot, took / 60.0, mate.global_position])
	print("STALL_SQUAD_RESULT: %d spots, %d late, slowest %.1f s" % [tried, late, slowest])
	quit(1 if late > 0 else 0)

func _initialize() -> void:
	_run.call_deferred()
