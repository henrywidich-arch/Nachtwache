extends SceneTree
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		print("FAIL ", what)
		failures += 1

func run() -> void:
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	var hud: SurvivalHUD = game.hud
	hud.show_menu("controls")
	await process_frame
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_D
	hud.modal.find_child("Bind_move_forward_0", true, false).pressed.emit()
	Input.parse_input_event(key)
	await process_frame
	await process_frame
	check(game.bindings.move_right == [KEY_W] and key.is_action_pressed("move_forward"), "swap")
	key.pressed = false
	Input.parse_input_event(key)
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_XBUTTON2
	click.pressed = true
	hud.modal.find_child("Bind_jump_1", true, false).pressed.emit()
	game._input(click)
	check(click.is_action_pressed("jump") and game.bindings.jump.size()==2, "mouse")
	var saved: Dictionary = game.bindings.duplicate(true)
	game.restore_bindings({})
	check(game.bindings.move_right == [KEY_D], "reset")
	var disk := ConfigFile.new()
	disk.set_value("controls", "bindings", saved)
	var encoded := disk.encode_to_text()
	disk.clear()
	check(disk.parse(encoded)==OK,"settings format")
	game.restore_bindings(disk.get_value("controls","bindings",{}))
	check(game.bindings == saved and game.key_clashes().is_empty(), "reload")
	check(game.bind_key("reload",1,KEY_D)!="" and game.bindings == saved, "conflict")
	hud.modal.find_child("Bind_jump_1", true, false).pressed.emit()
	key.pressed = true
	key.physical_keycode = KEY_ESCAPE
	game._input(key)
	check(game.bindings == saved and hud.rebind_action == "", "cancel")
	game.bind_key("jump",1,0)
	check(not click.is_action_pressed("jump"), "remove")
	game.bind_key("ability",0,KEY_Q)
	check(game.keys_of("ability",1)=="Q" and game.bindings.syringe == [KEY_Y],"ability")
	var seen := {}
	for tab in preload("res://scripts/controls_menu.gd").GROUPS:
		hud.modal.find_child(tab,true,false).pressed.emit()
		await process_frame
		for action in game.bindings:
			if hud.modal.find_child("Bind_"+action+"_0",true,false):
				seen[action] = true
	check(seen.size() == game.bindings.size(),"coverage")
	hud.modal.find_child("ResetBindings",true,false).pressed.emit()
	check(game.bindings == game.BINDINGS,"reset button")
	if DisplayServer.get_name() != "headless":
		hud.modal.find_child("equipment",true,false).pressed.emit()
		for i in 16:
			await process_frame
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("res://tools/ui_review/controls")
		root.get_texture().get_image().save_png("res://tools/ui_review/controls/keys.png")
	print("BINDINGS OK? ", seen.size(), " actions, faults ", failures)
	quit(1 if failures else 0)
