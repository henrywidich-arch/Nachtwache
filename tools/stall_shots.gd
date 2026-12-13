extends SceneTree
## Pictures of the weapon stall on the farm (CabinMap._build_weapon_stall) in the running
## game: from where a player stands, from the sides and over the counter; what the
## shopkeeper does between the rounds, how she ducks when a round begins, hides and comes
## up again. Prints how high her head is over time. Needs graphics:
##   tools\godot_bg.ps1 -Render "-s res://tools/stall_shots.gd -- --out=C:/shots"

var game: Node3D
var camera: Camera3D
var folder := "user://stall_shots"

func _frames(count: int) -> void:
	for i in range(count):
		await process_frame

func _shot(name: String, from: Vector3, to: Vector3) -> void:
	camera.global_position = from
	camera.look_at(to)
	camera.current = true
	await _frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(name + ".jpg"), 0.9)

func _bone(id: String) -> Vector3:
	var keeper: Node3D = game.shopkeeper
	var skeleton: Skeleton3D = keeper.skeleton
	return (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(id)).origin).snapped(Vector3.ONE * 0.01)

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(folder)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await _frames(10)
	game.hud.hide_menu()
	game.team_enabled = false
	game.intro_skipped = true
	game.profile.mission = 1
	game.start_run()
	game.set_process(false)
	game.preparation_left = 9999.0
	game.hud.root.hide()
	camera = Camera3D.new()
	camera.fov = 62
	camera.cull_mask = 1
	game.add_child(camera)
	var keeper: Node3D = game.shopkeeper
	game.player.global_position = Vector3(0, 0.05, 6.0)
	await _frames(60)
	await _shot("01_halle", Vector3(0, 1.65, 3.2), Vector3(0, 1.3, -2.0))
	await _shot("02_vorne", Vector3(0, 1.65, 0.6), Vector3(0, 1.35, -2.2))
	await _shot("03_links", Vector3(-1.9, 1.65, 0.9), Vector3(0.2, 1.1, -2.2))
	await _shot("04_rechts", Vector3(2.6, 1.65, 0.6), Vector3(-0.2, 1.1, -2.2))
	for what: String in ["lean", "wipe", "stretch", "talk"]:
		for part in range(3):
			keeper._play(what, 0.0)
			keeper.left = 99.0
			keeper.player.seek(keeper.player.get_animation(what).length * [0.12, 0.45, 0.6][part], true)
			await _frames(2)
			print("POSE %s %d head %s hands %s %s" % [what, part, _bone("head"), _bone("hand_l"), _bone("hand_r")])
			await _shot("1_%s_%d" % [what, part], Vector3(0.7, 1.6, -0.2), Vector3(0, 1.25, -2.3))
		await _shot("1_%s_seite" % what, Vector3(1.35, 1.75, -2.4), Vector3(0, 1.0, -2.1))
	game.cabin.set_shop_open(false)
	var highest := 0.0
	for k in range(60):
		await _frames(4)
		if k in [1, 3, 5, 8, 12, 24]:
			await _shot("2_ducken_%02d" % k, Vector3(0.5, 1.65, -0.1), Vector3(0, 1.0, -2.2))
		if k % 6 == 0:
			print("DUCK %d %s %s head %.2f" % [k, keeper.stage, keeper.clip, _bone("head").y])
	for what: String in ["hide", "peek"]:
		keeper._play(what, 0.0)
		keeper.left = 99.0
		highest = 0.0
		for k in range(60):
			await _frames(3)
			highest = maxf(highest, _bone("head").y)
			if k % 20 == 10:
				await _shot("3_%s_%02d" % [what, k], Vector3(0.9, 2.2, -2.75), Vector3(0, 0.6, -2.2))
		print("HIDING %s head at most %.2f" % [what, highest])
	await _shot("3_versteckt_vorne", Vector3(0.4, 1.65, 0.4), Vector3(0, 1.1, -2.2))
	game.cabin.set_shop_open(true)
	for k in range(60):
		await _frames(5)
		if k in [4, 14, 24, 34, 44]:
			await _shot("4_auf_%02d" % k, Vector3(0.5, 1.65, -0.1), Vector3(0, 1.2, -2.2))
		if k % 6 == 0:
			print("RISE %d %s %s head %.2f" % [k, keeper.stage, keeper.clip, _bone("head").y])
	print("SHOTS_COMPLETE")
	quit()

func _initialize() -> void:
	_run.call_deferred()
