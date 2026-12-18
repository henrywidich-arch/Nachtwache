extends SceneTree
## The mutants in the second mission (v1.02): each gets through the corridors to the squad,
## and they come slowly more often, on top of the others.
##   Godot --headless --fixed-fps 60 --path . -s res://tools/hive_mutants_check.gd
var faults := 0
func _initialize() -> void:
	_run.call_deferred()
func _expect(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAULT ") + what)
	faults += 0 if ok else 1
func _run() -> void:
	var game: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 2
	game.team_enabled = false
	var player: Survivor = game.player
	var hive: HiveDirector = game.hive
	for place in ["descent", "terminal", "atrium", "labs"]:
		hive.resume_at = place
		game.start_run()
		for i in 60:
			await physics_frame
		var kinds: Array = Mutant.KINDS
		for kind: String in kinds:
			hive._clear_enemies()
			await physics_frame
			var at := Vector3.INF
			for k in 30:
				if at == Vector3.INF:
					at = hive._hidden_spot(14.0, 32.0)
			if at == Vector3.INF:
				_expect(false, "%s: no hidden spot" % place)
				break
			var one := hive._spawn(kind, at)
			one.alert = true
			var health := 0.0
			var least := INF
			var acts := {}
			var ticks := 0
			for i in 60 * 45:
				await physics_frame
				hive.pressure_left = 99.0
				hive.mutant_left = 99.0
				player.health = 100.0
				player.down = false
				ticks = i
				least = minf(least, one.global_position.distance_to(player.global_position))
				if one is Mutant and one.act != "":
					acts[one.act] = true
				if least < 2.4:
					break
			_expect(one is Mutant and least < 2.4, "%s: %s from %.0f m is there after %.1f s (%.1f m, %s)" % [place, kind, at.distance_to(player.global_position), ticks / 60.0, least, str(acts.keys())])
		hive._clear_enemies()
		await physics_frame
	# How often they come, along the mission and in the endless night.
	game.brood_on = true
	var came := []
	for stage: String in ["hold", "admin", "labs"]:
		hive.stage = stage
		hive.safe_now = false
		hive.mutant_left = 0.0
		var count := 0
		for i in 60 * 300:
			hive._run_mutants(1.0 / 60.0)
			if hive._mutants_standing() > 0:
				count += 1
				hive._clear_enemies()
				hive.mutant_left = maxf(0.0, hive.mutant_left)
		came.append([stage, hive.mutant_step(), count])
	_expect(came[0][2] >= 2 and came[2][2] > came[0][2], "they come slowly more often (stage, step, in five minutes): %s" % str(came))
	hive.stage = "labs"
	var usual := hive._crowd()
	hive._spawn("boner", hive._hidden_spot(8.0, 32.0))
	_expect(hive._crowd() == usual + 1, "a mutant takes nobody's place (%d, %d)" % [usual, hive._crowd()])
	print("HIVE_MUTANTS: %d faults" % faults)
	quit(1 if faults > 0 else 0)
