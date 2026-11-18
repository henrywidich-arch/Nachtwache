extends SceneTree
## Pictures of the Striker's explosive growths (Effects.drop_growths: the bud of
## assets/models/growth_bud.glb): plain, heavy and spent ones lying before the player, and
## close up as their pulse quickens before they burst.
##   tools/godot_bg.ps1 -Render -GodotArgs "-s res://tools/growth_shots.gd -- --out=<folder>"

var game: Node3D
var folder := "user://"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(folder)
	_run.call_deferred()

func _shot(name: String) -> void:
	for i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("saved ", name)

func _run() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 1
	game.team_enabled = false
	game.start_run()
	await physics_frame
	game.begin_wave()
	for enemy in game.get_tree().get_nodes_in_group("infected"):
		enemy.queue_free()
	var player: Node3D = game.player
	player.set_physics_process(false)
	var front: Vector3 = player.global_position - player.global_basis.z * 2.2
	for i in range(120):
		await physics_frame
	print("bud model: ", not game.fx._growth_bud().is_empty())
	game.fx.drop_growths(front + Vector3(-0.6, 0.4, 0), 2, true)
	game.fx.drop_growths(front + Vector3(0.6, 0.4, 0), 2, true, false, true)
	game.fx.drop_growths(front + Vector3(0, 0.4, 0.6), 1, true, true)
	for growth in game.fx.growths:
		growth.fuse = 30.0
	print("growths dropped: ", game.fx.growths.size())
	for i in range(50):
		await physics_frame
	var middle := Vector3.ZERO
	for growth in game.fx.growths:
		middle += (growth.body as Node3D).global_position / game.fx.growths.size()
		print("growth at ", (growth.body as Node3D).global_position)
	for layer in game.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var camera := Camera3D.new()
	camera.fov = 50.0
	game.add_child(camera)
	camera.global_position = middle + Vector3(0.0, 1.1, 1.8)
	camera.look_at(middle)
	camera.current = true
	await _shot("growths")
	camera.fov = 22.0
	await _shot("growths_close")
	for growth in game.fx.growths:
		growth.fuse = 0.4
	for i in range(14):
		await physics_frame
	await _shot("growths_about_to_burst")
	quit()
