extends SceneTree
## (v0.95) The shark pool's riddle seen from the survivor's eyes: floating at the top, diving
## to the key, under water (the green-blue picture, the bubbles), and whether he swims (no
## weapon, up and down). With -Render: -s res://tools/swim_shots.gd -- --out=<dir>

var game: Node3D

func _initialize() -> void:
	create_timer(300.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()

func _frames(count: int) -> void:
	for i in range(count):
		await process_frame

func _run() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 2
	game.start_run(true)
	await _frames(20)
	game.sandbox.visit(Sandbox.PUZZLE_VISIT + "haifischlabor")
	await _frames(40)
	var riddle: AreaPuzzle = game.sandbox.puzzle
	var player: Survivor = game.player
	game.sandbox.god = true
	var key: Vector3 = riddle.key_at
	# Floating near the key, looking down at it.
	player.global_position = key + Vector3(3.0, 2.2, 3.0)
	player.velocity = Vector3.ZERO
	await _frames(40)
	print("SWIM floating y=%.2f surface=%.2f hands=%s under=%s" % [player.global_position.y, player.swim_surface, player.hands_busy, str(player.under_water)])
	var to := key - player.camera.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	player.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _frames(10)
	if out != "":
		await game._capture(out, "swim_1_top.png")
	# Down at the key.
	player.global_position = key + Vector3(1.2, 0.3, 1.2)
	player.velocity = Vector3.ZERO
	await _frames(5)
	to = key - player.camera.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	player.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _frames(20)
	print("SWIM bottom y=%.2f hands=%s under=%s prompt=%s" % [player.global_position.y, player.hands_busy, str(player.under_water), game.interaction_prompt()])
	if out != "":
		await game._capture(out, "swim_2_bottom.png")
	# Left alone it drifts up to the top again.
	await _frames(240)
	print("SWIM drifted y=%.2f (floats at %.2f)" % [player.global_position.y, player.swim_surface - 1.45])
	if out != "":
		await game._capture(out, "swim_3_drift.png")
	quit(0)
