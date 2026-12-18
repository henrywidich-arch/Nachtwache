extends SceneTree

var faults := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		print("FAIL ", label)
		faults += 1

func block(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	root.add_child(body)

func run() -> void:
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	var profile: Profile = game.profile
	profile.stored = false
	profile.skin = "albert"
	profile.stealth_bot = true
	profile.stealth_player = false
	profile.read(profile.kept())
	check(profile.skin == "albert" and profile.outfit("viper", true) == "viper_stealth" and profile.outfit("viper") == "viper", "profile")
	if DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute("res://tools/ui_review/albert")
		for id in ["albert","viper"]:
			game.hud.skin_pick = id
			profile.stealth_player = true
			game.hud.show_menu("skins")
			for i in 12:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://tools/ui_review/albert/"+id+".png")
	game._spawn_team()
	for mate in game.team:
		if mate.look == "viper":
			check(mate.visual.look == "viper_stealth", "bot outfit")
	game.process_mode = Node.PROCESS_MODE_DISABLED
	var p: Survivor = game.player
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.set_physics_process(false)
	p.controlled = true
	p.menu_open = false
	p.rotation = Vector3.ZERO
	game.state = "playing"
	var start := Vector3(500,100,500)
	block(start - Vector3.UP*0.5, Vector3(30,1,30))
	block(start + Vector3(0,1,2), Vector3(4,3,0.12))
	await physics_frame
	for keys in [[], ["move_right"], ["move_left"], ["move_back","move_left"], ["move_forward","move_right"], ["move_back"]]:
		var origin := start + (Vector3.LEFT*5 if keys.size()==2 else Vector3.ZERO)
		p.global_position = origin
		p.velocity = Vector3.DOWN
		p.move_and_slide()
		check(p.is_on_floor(), "ground")
		for key in keys:
			Input.action_press(key)
		var dir := Input.get_vector("move_left","move_right","move_forward","move_back")
		if dir.is_zero_approx():
			dir = Vector2.UP
		game.kit.clear()
		game.kit.use_ability()
		for key in keys:
			Input.action_release(key)
		check(p.movement.dash_left>0 and game.kit.wait_left>0, "started")
		for k in 16:
			p.movement.step(1.0/60,Vector3.ZERO,0,false)
		var off := p.global_position-origin
		print("ALBERT ",keys, " ",off)
		if keys == ["move_back"]:
			check(off.z>1 and off.z<1.95,"wall stop")
		else:
			check(off.distance_to(Vector3(dir.x,0,dir.y).normalized()*4)<0.05,"distance")
		game.kit.use_ability()
		check(p.movement.dash_left == 0,"cooldown")
	game.kit.clear()
	p.global_position = start + Vector3.UP*3
	p.move_and_slide()
	game.kit.use_ability()
	check(game.kit.wait_left == 0,"air")
	print("ALBERT faults ",faults)
	quit(1 if faults else 0)
