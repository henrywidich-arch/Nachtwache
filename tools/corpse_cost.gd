extends SceneTree
## (v0.94) What dead bodies cost in the simulation hall: ten infected killed at once, then
## the milliseconds of each physics step (script and engine) while their ragdolls lie loose,
## against the same with the bodies gone. Headless is enough:
##   Godot --headless --fixed-fps 60 --path . -s res://tools/corpse_cost.gd

var game: Node3D

func _initialize() -> void:
	create_timer(600.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()

func _steps(label: String, n: int) -> float:
	var spent := 0.0
	var worst := 0.0
	for i in range(n):
		await physics_frame
		await process_frame
		var took := (Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) + Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0
		spent += took
		worst = maxf(worst, took)
	var bodies := 0
	for node in game.enemies.get_children():
		if node is Infected and (node as Infected).dead:
			bodies += 1
	print("CORPSE %s: %.2f ms per frame (worst %.1f), bodies %d, loose %d, active %d" % [label, spent / n, worst, bodies, InfectedVisual.loose.filter(func(v: Variant) -> bool: return is_instance_valid(v) and not (v as InfectedVisual).limbs.is_empty()).size(), int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))])
	return spent / n

func _run() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	for i in range(10):
		await process_frame
	game.start_run(true)
	for i in range(10):
		await process_frame
	game.sandbox.visit(Sandbox.TOKYO_VISIT)
	for i in range(60):
		await process_frame
	var player: Survivor = game.player
	await _steps("empty", 60)
	game.sandbox.count = 10
	game.sandbox.spawn("mauler")
	for i in range(30):
		await physics_frame
	await _steps("standing", 60)
	for node in get_nodes_in_group("infected"):
		(node as Infected).receive_damage(99999.0, player.global_position, "", "")
	var loose := await _steps("loose 0-1 s", 60)
	loose += await _steps("loose 1-2 s", 60)
	await _steps("loose 2-4 s", 120)
	await _steps("lying", 120)
	for node in game.enemies.get_children():
		node.queue_free()
	await process_frame
	var gone := await _steps("gone", 60)
	print("CORPSE_DONE first two seconds cost %.2f ms per frame more than none" % (loose / 2.0 - gone))
	quit(0)
