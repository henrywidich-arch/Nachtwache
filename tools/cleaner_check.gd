extends SceneTree
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 2
	game.team_enabled = false
	game.hive.resume_at = "labs"
	game.start_run()
	await physics_frame
	var fleet = game.hive.cleaners
	var ok: bool = fleet != null and fleet.bots.size() == 3
	for bot in fleet.bots:
		print(bot.room," ",bot.lane," x ",bot.root.position.x)
		game.player.position = bot.root.position + Vector3(1,0,0)
		game.fx.blood_mark(bot.root.position,0.65,Vector3.UP,"pool")
		var stain: Decal = game.fx.decals.back()
		var wall: Decal = game.fx.blood_mark(bot.root.position,0.4,Vector3.RIGHT,"splat")
		var count: int = fleet.cleaned
		for i in 270:
			fleet.tick(1.0/60)
		print("cleaned ",fleet.cleaned-count)
		ok = ok and fleet.cleaned>count and stain.is_queued_for_deletion() and not game.fx.decals.has(stain)
		ok = ok and wall.modulate.a == 1.0 and game.fx.decals.has(wall)
		var from_z: float = bot.root.position.z
		var before: int = bot.direction
		for i in 7200:
			fleet._drive(bot,1.0/60)
			if bot.root.position.z < bot.lane.x or bot.root.position.z > bot.lane.y:
				ok = false
			if bot.direction != before:
				break
		ok = ok and bot.direction != before and bot.speed == 0.0
		print("turn ",from_z," to ",bot.root.position.z," direction ",bot.direction)
	var bot: Node3D = fleet.bots.back().root
	for i in 3:
		game.fx.blood_mark(bot.position+Vector3(-0.15+i*0.21,0,-0.46-i*0.23),0.52,Vector3.UP,"pool")
	game.player.position = bot.position+Vector3(1.4,0.1,1.3)
	game.player.set_physics_process(false)
	var cam := Camera3D.new()
	game.add_child(cam)
	cam.fov = 52
	cam.current = true
	cam.cull_mask = 1
	game.hud.hide_menu()
	game.hud.play_ui.hide()
	var light := OmniLight3D.new()
	game.add_child(light)
	light.position = bot.position+Vector3(1,1.7,-1.2)
	light.light_energy = 1.6
	cam.position = bot.position+Vector3(0.94,0.69,-1.32)
	cam.look_at(bot.position+Vector3.UP*0.25)
	for i in 5:
		await process_frame
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join("cleaner.png"))
	print("CLEANERS ",ok)
	quit(0 if ok else 1)
