extends SceneTree
## (v0.94) InfectedVisual._drive keeps where each bone's parent lies instead of asking the
## skeleton for it: it must pose a loose body exactly as the old way did (each bone's
## parent read from the skeleton after the bones before it were set). Headless:
##   Godot --headless --path . -s res://tools/ragdoll_drive_check.gd

var game: Node3D

func _initialize() -> void:
	create_timer(300.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()

func _old_drive(model: InfectedVisual) -> void:
	var skeleton := model.skeleton
	var to_skeleton := skeleton.global_transform.affine_inverse()
	for limb in model.limbs:
		var bone: int = limb.bone
		var target: Transform3D = to_skeleton * (limb.body as RigidBody3D).global_transform * (limb.offset as Transform3D)
		var parent := skeleton.get_bone_parent(bone)
		if parent >= 0:
			target = skeleton.get_bone_global_pose(parent).affine_inverse() * target
		skeleton.set_bone_pose_position(bone, target.origin)
		skeleton.set_bone_pose_rotation(bone, target.basis.get_rotation_quaternion())

func _poses(model: InfectedVisual) -> Array:
	var out := []
	for limb in model.limbs:
		out.append(model.skeleton.get_bone_global_pose(int(limb.bone)))
	return out

func _run() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	for i in range(10):
		await process_frame
	game.start_run(true)
	for i in range(10):
		await process_frame
	game.sandbox.count = 6
	game.sandbox.spawn("mauler")
	for i in range(20):
		await physics_frame
	var models: Array = []
	for node in get_nodes_in_group("infected"):
		var enemy := node as Infected
		models.append(enemy.model)
		enemy.receive_damage(99999.0, enemy.global_position + Vector3(2, 0, 0), "", "")
	var worst := 0.0
	var checked := 0
	for wait in [6, 15, 40]:
		for i in range(wait):
			await physics_frame
		for model: InfectedVisual in models:
			if not is_instance_valid(model) or model.limbs.is_empty():
				continue
			model._drive()
			var new_way := _poses(model)
			_old_drive(model)
			var old_way := _poses(model)
			for k in range(new_way.size()):
				worst = maxf(worst, (new_way[k] as Transform3D).origin.distance_to((old_way[k] as Transform3D).origin))
			checked += 1
	print("RAGDOLL_DRIVE checked %d bodies, largest difference %.5f m" % [checked, worst])
	print("RAGDOLL_DRIVE " + ("OK" if checked > 0 and worst < 0.001 else "FAILED"))
	quit(0 if checked > 0 and worst < 0.001 else 1)
