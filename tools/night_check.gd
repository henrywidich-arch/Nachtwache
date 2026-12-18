extends SceneTree
## Offscreen captures are optional. Without --out this runs headlessly.
var output := ""
var game: Node3D
var faults := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
	_run.call_deferred()

func check(ok: bool, description: String) -> void:
	print(("PASS " if ok else "FAIL ") + description)
	if not ok:
		faults += 1

func snap(title: String) -> void:
	for i in 5:
		await process_frame
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		var pic := root.get_texture().get_image()
		pic.save_png(output.path_join(title + ".png"))

func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.rewards.stored = false
	game.profile.mission = 1
	game.profile.mode = "story"
	game.profile.hive_mode = "mission"
	game.team_enabled = true
	for menu in ["main", "settings", "display", "play"]:
		game.hud.show_menu(menu)
		await snap("new_"+menu)
	game.hud.modal.find_child("Pick_viper", true, false).mouse_entered.emit()
	await snap("portrait")
	game.profile.mission = 2
	game.hud.show_menu("main")
	await snap("villa_main")
	game.hud.show_menu("play")
	await snap("villa_menu")
	var list := game.hud.modal.find_child("CompanionSection", true, false) as Control
	check(list.get_global_rect().end.y <= root.get_visible_rect().end.y, "Hive companions fit")
	game.hud.show_menu("display")
	await process_frame
	var sliders: Array = game.hud.modal.find_children("*", "HSlider", true, false)
	sliders[2].value = 1.28
	check(game.hud.radio_sample.get_theme_font_size("font_size") == 19, "subtitle size")
	sliders[2].value = 1
	sliders[0].value = 1.22
	check(game.hud.minimap.scale.x > 1.2, "map size")
	sliders[0].value = 1
	game.hud.display_options.team = true
	game.profile.mission = 1
	game.intro_skipped = true
	game.start_run()
	var cycle: Node3D = game.farm.night_cycle
	game.preparation_left = 900
	game.hud.radio_panel.hide()
	game.hud.banner_label.hide()
	game.hud.detail_label.hide()
	await snap("start")
	print("Groves ",cycle.trees.size()," lamps ",cycle.lamps.size()," clothes ",cycle.cloth.size())
	check(cycle.trees.size() > 0 and cycle.lamps.size() > 0, "trees and house lights")
	for n in [1,3,5,6,7,8,9,10]:
		game.wave = n
		cycle.advance(1.0, game.player.camera)
		cycle.strike_left = 200
		cycle.advance(45.0, game.player.camera)
		if n in [1,5,8,9,10]:
			await snap("stage%d"%n)
		if n == 5:
			check(game.farm.rain.amount_ratio > 0.9, "storm")
		if n == 9:
			check(game.farm.rain.amount_ratio < 0.12, "quiet")
	check(cycle.weather.w > 0.95 and cycle.damage == 10, "dawn and wreckage")
	game.player.ward_left = 0.0
	game.player.receive_damage(3, Vector3.INF, "fire")
	check(game.player.last_harm == "Feuer", "last damage type")
	game.hud.show_menu("lose")
	await snap("summary")
	game.mode = "endless"
	cycle.advance(45, game.player.camera)
	check(cycle.weather.w < 0.01, "endless night")
	game.return_to_menu()
	check(game.farm.night_cycle == null and game.sounds.rain_db == 0.0 and game.farm.rain.amount_ratio == 1, "reset")
	print("FARM NIGHT: %d faults" % faults)
	quit(1 if faults else 0)
