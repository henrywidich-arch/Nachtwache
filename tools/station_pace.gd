extends SceneTree
## How long the station takes when it is played well: a stand-in player walks (5.5 m/s, straight
## lines), shoots the nearest infected now and then, goes to the control room as soon as it can
## be used, switches the fuses and carries the fuel. Prints when each stage begins, what is
## said, how many infected came in each stage, and the seconds nothing was asked of the player.
##   Godot --headless --fixed-fps 60 --path . -s res://tools/station_pace.gd -- [--station=fuses|fuel|ready|both]

var game: Node3D
const SPEED := 5.5
const SHOT_EVERY := 1.1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 2
	game.profile.company = "fireteam"
	game.hive.seed_wanted = -1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--station="):
			game.hive.station_wanted = arg.trim_prefix("--station=")
	game.hive.resume_at = "descent"
	game.start_run()
	for i in range(30):
		await physics_frame
	var hive: HiveDirector = game.hive
	var player: Survivor = game.player
	player.set_physics_process(false)
	var t := 0.0
	var stage := ""
	var stage_at := 0.0
	var spawned := {}
	var known := {}
	var shot_left := SHOT_EVERY
	var said := ""
	var idle := {}
	var report: Array[String] = []
	var dt := 1.0 / 60.0
	while t < 600.0:
		await physics_frame
		t += dt
		player.health = 100.0
		if player.down:
			player.get_up()
		if hive.stage != stage:
			if stage != "":
				report.append("  %-8s %6.1f s  (%d infected, %.0f s nothing to do)" % [stage, t - stage_at, int(spawned.get(stage, 0)), float(idle.get(stage, 0.0))])
			stage = hive.stage
			stage_at = t
			print("%6.1f  STAGE %s  goal: %s" % [t, stage, hive.goal])
			if stage in ["board", "ride"]:
				print("        waiting: %s  stayers %s  leavers %d puppets %d talking %s" % [str(hive.lines.map(func(e: Dictionary) -> String: return str(e.get("cue", e.get("id", ""))))), str(hive.stayed), hive.leavers.size(), hive.puppets.size(), hive._stayers_talking()])
			if stage in ["ride", "terminal"]:
				break
		if game.hud.radio_label.text != said:
			said = game.hud.radio_label.text
			if said != "":
				print("%6.1f    %s" % [t, said.left(110)])
		# Who is new.
		for node in root.get_tree().get_nodes_in_group("infected"):
			var id: int = node.get_instance_id()
			if not known.has(id):
				known[id] = true
				spawned[stage] = int(spawned.get(stage, 0)) + 1
		# Shooting: the nearest one falls now and then.
		shot_left -= dt
		var nearest: Infected = null
		var best := 40.0
		for node in root.get_tree().get_nodes_in_group("infected"):
			var enemy := node as Infected
			if enemy == null or enemy.dead or enemy.absent:
				continue
			var gap := enemy.global_position.distance_to(player.global_position)
			if gap < best:
				best = gap
				nearest = enemy
		if shot_left <= 0.0 and nearest != null:
			shot_left = SHOT_EVERY
			nearest.receive_hit(9999.0, Vector3.FORWARD, true, null)
		# Where to go and what to use.
		var target := Vector3.INF
		var action := ""
		match stage:
			"descent":
				target = hive._point("lobby") + Vector3(0, 0, 1.0)
			"station":
				target = hive.marker if hive.marker != Vector3.INF else hive._point("platform")
				if nearest != null and best > 20.0:
					target = nearest.global_position
			"deal", "power", "hold", "nadja":
				if hive.use_key == "booth":
					target = hive.use_at
					action = "booth"
				elif hive._uses_fuel() and hive._fuel_in() < HiveDirector.FUEL_NEEDED and stage in HiveDirector.FUEL_STAGES:
					target = hive._fuel_goal()
					action = "fuel"
				elif hive._uses_fuses() and hive._fuses_on() < HiveDirector.FUSES.size() and stage in HiveDirector.FUSE_STAGES:
					var goal := hive._fuse_goal()
					for index in range(HiveDirector.FUSES.size()):
						if hive.fuse_at(index) == goal:
							target = hive.fuse_stand(index)
					action = "fuse"
				else:
					target = hive._point("platform")
			"board":
				target = hive._point("car_a")
		var busy := nearest != null and best < 30.0
		if target != Vector3.INF:
			var gap := target - player.global_position
			gap.y = 0.0
			if gap.length() > 0.5:
				busy = true
				player.global_position += gap.normalized() * minf(gap.length(), SPEED * dt)
				player.global_position.y = target.y + 0.05
			elif action == "booth":
				if not hive.use(player, "booth", hive.use_at):
					print("booth refused at %.1f m" % player.global_position.distance_to(hive.use_at))
				busy = true
			elif action == "fuse":
				hive.use(player, "fuse", player.global_position)
				busy = true
			elif action == "fuel":
				hive._use_fuel(player, "")
				busy = true
		if not busy:
			idle[stage] = float(idle.get(stage, 0.0)) + dt
	print("PACE (kind %s):" % hive.station_kind())
	for row in report:
		print(row)
	quit(0)
