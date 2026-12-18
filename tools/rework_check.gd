extends SceneTree
var game: Node3D
var out := ""
var faults := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		faults += 1
	print(("PASS " if ok else "FAIL ") + message)

func shot(title: String) -> void:
	for i in 7:
		await process_frame
	if out != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(title + ".png"))

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.rewards.stored = false
	game.profile.mission = 1
	game.profile.mode = "story"
	game.team_enabled = true
	var icons := preload("res://scripts/ui_symbols.gd")
	for key in icons.PATHS:
		var texture := icons.icon(key)
		if texture == null or texture.get_image().get_used_rect().size.x == 0:
			check(false, "icon " + key)
	for key in Rewards.GEAR:
		check(icons.item(key) != null, "reward " + key)
	for page in ["main","crates","crate_pool","locker","skins"]:
		game.hud.show_menu(page)
		await shot("update_"+page)
	game.intro_skipped = true
	game.start_run()
	game.preparation_left = 500
	var player: Survivor = game.player
	player.unlock("nitro")
	check(not player.data_for("nitro").has("burning"),"no fire on base")
	for n in range(1,4):
		player.raise("nitro","damage")
		check(is_equal_approx(float(player.data_for("nitro").get("burning",0)),[0.0,0.0,2.5,4.0][n]),"heat %d"%n)
	for id in Survivor.ORDER:
		var data: Dictionary = player.data_for(id)
		check(data.interval > 0 and data.magazine > 0 and player.weapon_models.has(id),id)
	player.unlock("mp7")
	game.hud.radio_panel.hide()
	game.hud.banner_label.hide()
	game.hud.detail_label.hide()
	for order in ["follow","hold","free"]:
		game.command_squad(order)
		await shot("team_"+order)
		check(game.hud.order_strip.visible and game.hud.shown_order.begins_with(order),"HUD "+order)
	check(player.weapon.find_children("*Smooth","MeshInstance3D",true,false).size()>0,"smooth hands")
	player.ammo = 0
	player.start_reload()
	await create_timer(0.55).timeout
	await shot("hand_pose")
	WeaponView.wear("viper")
	await shot("viper_pose")
	var fx: Node3D = game.fx
	var mark: Decal = fx.blood_mark(Vector3(0,0,20),2.6,Vector3.UP,"pool")
	var dry: Decal = fx.blood_mark(Vector3(0,0,0),1.2,Vector3.UP,"pool")
	check(mark.has_node("RainWash") and not dry.has_node("RainWash"), "rain respects shelter")
	game.hud.play_ui.hide()
	var eye := Camera3D.new()
	game.add_child(eye)
	eye.look_at_from_position(Vector3(0.65,2.15,21.8), Vector3(0,0,20))
	eye.current = true
	var lamp := OmniLight3D.new()
	eye.add_child(lamp)
	lamp.position = Vector3(1,0,0)
	lamp.light_energy = 2.4
	lamp.omni_range = 5
	game.wave = 6
	game.farm.night_cycle.advance(20,eye)
	await shot("fresh")
	fx.rain_blood.tick(12,1.0)
	await shot("washed")
	check(mark.modulate.a < 0.7 and dry.modulate.a == 1,"rain dilution")
	fx.charger_burst(Vector3(0,1,20))
	fx.ooze_puddle(Vector3(1,1,19))
	for i in 45:
		fx.blood_mark(Vector3(i*0.05,0,21),0.7,Vector3.UP,"spray")
	check(fx.rain_blood.active.size() <= 32,"bounded rain effects")
	await process_frame
	fx.clear()
	check(fx.rain_blood.active.is_empty(),"clean reset")
	print("REWORK: %d faults" % faults)
	quit(1 if faults else 0)
