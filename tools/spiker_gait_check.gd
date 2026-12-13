extends SceneTree
## Do the feet of both looks of the Spiker stay where they are while it comes at the survivor? Lets one of each run
## across the test room and measures how fast the foot that stands moves over the ground.
##   Godot --headless --fixed-fps 60 --path . -s res://tools/spiker_gait_check.gd

var game: Node3D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 1
	game.start_run(true)
	for i in range(30):
		await physics_frame
	for mate: Teammate in game.team:
		mate.set_physics_process(false)
		mate.visible = false
	game.sandbox.god = true
	var fine := true
	for turn in [["spiker", 0.0], ["spiker", 0.9], ["spiker2", 0.0], ["spiker2", 0.6]]:
		var look: String = turn[0]
		var one: Infected = game.sandbox.spawn(look)[0]
		if turn[1] > 0.0: # slow enough for its walk
			one.speed = turn[1]
		var model: InfectedVisual = one.model
		one.menace_wait = 99.0
		game.player.global_position = one.global_position + one.facing() * 14.0
		var toes := []
		for leg in model.rig.legs:
			toes.append(int(leg.foot.index))
		var was := [Vector3.ZERO, Vector3.ZERO]
		var seen := {}
		var here := one.global_position
		for i in range(60 * 5):
			await physics_frame
			if not is_instance_valid(one) or one.attack_clock >= 0.0:
				break
			var now: Array = toes.map(func(b: int) -> Vector3: return model._bone_at(b))
			var speed := Vector2(one.global_position.x - here.x, one.global_position.z - here.z).length() * 60.0
			here = one.global_position
			var clip := str(model.player.current_animation)
			if i > 40 and speed > 0.3 and model.state == "move":
				# the lower foot is the one it stands on
				var low := 0 if (now[0] as Vector3).y < (now[1] as Vector3).y else 1
				var slip := Vector2(now[low].x - was[low].x, now[low].z - was[low].z).length() * 60.0
				if not seen.has(clip):
					seen[clip] = {"slips": [], "speeds": []}
				seen[clip].slips.append(slip)
				seen[clip].speeds.append(speed)
			was = now
		for clip in seen:
			var slips: Array = seen[clip].slips
			slips.sort()
			var speeds: Array = seen[clip].speeds
			var mean: float = speeds.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / speeds.size()
			print("GAIT %s %s: body %.2f m/s, standing foot %.2f m/s (middle of %d steps)" % [look, clip, mean, slips[slips.size() / 2], slips.size()])
			if slips.size() > 30 and slips[slips.size() / 2] > mean * 0.35:
				fine = false
		if seen.is_empty():
			fine = false
			print("GAIT %s never walked" % look)
		game.sandbox.clear()
		await physics_frame
	print("GAITS %s" % ("OK" if fine else "FAILED"))
	quit(0 if fine else 1)
