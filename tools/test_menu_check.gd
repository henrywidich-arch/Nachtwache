extends SceneTree
var game: Node3D
var faults := 0

func _initialize() -> void:
	run.call_deferred()

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	root.push_input(e,true)
	e.pressed = false
	root.push_input(e,true)

func expect(value: bool, label: String) -> void:
	if not value:
		print("FAIL ",label)
		faults += 1
	else:
		print("PASS ",label)

func returned(label: String) -> void:
	await process_frame
	await physics_frame
	var p: Survivor = game.player
	expect(not game.hud.modal.visible and game.overlay == "" and game.state == "playing" and not paused and p.controlled and not p.menu_open and p.camera.current,label)
	if DisplayServer.get_name() != "headless":
		var turn := InputEventMouseMotion.new()
		turn.relative = Vector2(26,12)
		var angle := p.rotation.y
		var pitch := p.camera.rotation.x
		root.push_input(turn,true)
		expect(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not is_equal_approx(angle,p.rotation.y) and not is_equal_approx(pitch,p.camera.rotation.x),label+" mouse look")

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.team_enabled = false
	game.sandbox.visit(Sandbox.SURVEY_VISIT)
	await physics_frame
	# Exercise the real cursor capture branch only on the hidden graphics desktop.
	game.check_mode = DisplayServer.get_name() == "headless"
	key(KEY_F1)
	await process_frame
	expect(game.overlay == "test" and game.hud.modal.visible and game.player.menu_open,"F1 open")
	var saved: String = game.profile.skin
	for title in ["CHARAKTERE", Profile.SKINS.ghost.label, Profile.SKINS.viper.label]:
		var found := false
		for button in game.hud.modal.find_children("*","Button",true,false):
			if button.text == title and button.is_visible_in_tree():
				button.pressed.emit()
				found = true
				break
		await process_frame
		expect(found, "F1 " + title)
	expect(game.kit.ability() == "adrenalin" and WeaponView.worn == "viper" and game.profile.skin == saved, "Trial changes ability and hands only")
	game.hud._test_tab("world")
	key(KEY_F1)
	await returned("F1 close")
	key(KEY_F1)
	key(KEY_ESCAPE)
	await returned("Escape close")
	key(KEY_F1)
	var back: Button
	for button in game.hud.modal.find_children("*","Button",true,false):
		if button.text.begins_with("ZURÜCK IN DEN TESTRAUM"):
			back = button
	expect(back != null,"back button")
	if back != null:
		back.pressed.emit()
	await returned("button close")
	key(KEY_F6)
	key(KEY_F1)
	game.hud._test_do("jump","haus13a")
	await returned("jump")
	expect(game.sandbox.flying,"kept flight")
	key(KEY_F6)
	key(KEY_F1)
	game.hud._test_do("plots")
	await returned("plots")
	key(KEY_ESCAPE)
	await process_frame
	key(KEY_ESCAPE)
	await returned("pause")
	key(KEY_F1)
	game.hud._test_do("shop")
	await process_frame
	key(KEY_ESCAPE)
	await returned("shop")
	game.sandbox.leave_visit()
	key(KEY_F1)
	key(KEY_F1)
	await returned("farm")
	print("MENU faults ",faults)
	quit(1 if faults else 0)
