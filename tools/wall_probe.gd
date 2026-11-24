extends SceneTree
## Where the outside walls of Appenweier's house and works really stand (rays at them):
##   Godot --headless --path . -s res://tools/wall_probe.gd

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	for i in range(3):
		await process_frame
	game.team_enabled = false
	game.sandbox.visit_id = "appenweier"
	game.start_run(true)
	for i in range(10):
		await physics_frame
	game.player.global_position = Vector3(0, -40, 0)
	await physics_frame
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for ray in [[Vector3(20, 1.5, -2.0), Vector3(-1, 0, 0)], [Vector3(20, 3.2, 8.0), Vector3(-1, 0, 0)], [Vector3(20, 1.5, 8.0), Vector3(-1, 0, 0)], [Vector3(-2, 1.5, 20), Vector3(0, 0, -1)], [Vector3(-20, 4.0, 25), Vector3(0, 0, -1)], [Vector3(-20, 1.5, 25), Vector3(0, 0, -1)]]:
		var from: Vector3 = ray[0]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + (ray[1] as Vector3) * 30.0))
		print("ray from %s: %s" % [from, str(hit.get("position", "none"))])
	quit(0)
