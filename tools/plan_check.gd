extends SceneTree
## (v0.96) The test room on Appenweier and its planner (scripts/plan_board.gd):
##   Godot --headless --path . -s res://tools/plan_check.gd
## With pictures (needs graphics: tools\godot_bg.ps1 -Render): -- --out=<folder>
## The check writes into user://plan_check (or --out), never into planung/.

var failures := 0

func expect(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		failures += 1

func _initialize() -> void:
	call_deferred("_run")

func frames(count: int) -> void:
	for i in range(count):
		await process_frame

func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	var up := event.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	await process_frame

func _run() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var game: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await frames(3)
	game.team_enabled = false
	var planner: Node = game.planner
	planner.folder = out if out != "" else "user://plan_check"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(planner.folder))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(planner.folder.path_join("appenweier.json")))
	expect((game.key_clashes() as Array).is_empty(), "The planner's keys clash with no other key (%s)" % str(game.key_clashes()))
	# The button on the page WELT of the test menu.
	game.start_run(true)
	await frames(10)
	game.open_test()
	game.sandbox.tab = "world"
	game.hud.show_menu("test")
	await frames(2)
	var button: Button = game.hud.modal.find_child("AppenweierVisitButton", true, false)
	expect(button != null, "The test menu's page WELT has the button for Appenweier")
	if button != null:
		button.pressed.emit()
	for i in range(240):
		await process_frame
		if str(game.cabin.name) == "Appenweier" and game.is_playing():
			break
	await frames(20)
	expect(str(game.cabin.name) == "Appenweier" and game.sandbox.on and game.sandbox.visit_id == "appenweier", "The button puts the test room onto Appenweier (map %s)" % game.cabin.name)
	var start: Vector3 = game.cabin.points.yard_south
	expect(game.player.global_position.distance_to(start) < 2.0, "One stands in the yard before the house 13a (%s)" % str(game.player.global_position))
	expect(planner.plan_key == "appenweier" and (planner.plan.punkte as Array).is_empty(), "The planner holds the (empty) plan of Appenweier")
	# Markers, an arrow, a new text, kept in the file.
	var a: int = planner.add_point(Vector3(0, 0, 30), "hier Weg")
	var b: int = planner.add_point(Vector3(-28, 0, 50), "Tor zur Feuerwehr")
	var arrow: int = planner.add_line(a, b, "Weg", true)
	planner.set_text("point", a, "hier Weg durch die Hecke")
	var text := FileAccess.get_file_as_string(planner.plan_file())
	var kept: Variant = JSON.parse_string(text)
	var ok := kept is Dictionary and (kept.punkte as Array).size() == 2 and (kept.linien as Array).size() == 1
	ok = ok and str(kept.punkte[0].text) == "hier Weg durch die Hecke" and int(kept.linien[0].von) == a and int(kept.linien[0].nach) == b and bool(kept.linien[0].pfeil)
	expect(ok, "Two markers and an arrow are written to %s at once" % planner.plan_file())
	expect(kept is Dictionary and str(kept.punkte[1].ort).contains("Feuerwehr") or str(kept.punkte[1].ort) != "", "A marker says where it lies (%s)" % (str(kept.punkte[1].ort) if kept is Dictionary else ""))
	# Read again from the file, as on the next start.
	planner.load_plan("appenweier")
	expect((planner.plan.punkte as Array).size() == 2 and int(planner.plan.naechster_punkt) == 3 and arrow == 1, "The plan is read back from its file")
	# With the keys: F3, look at the ground, P, a text, Enter.
	await press(KEY_F3)
	expect(planner.active, "F3 turns the planner on")
	game.player.global_position = Vector3(30, 0.1, 30)
	game.player.rotation.y = 0.0
	game.player.camera.rotation.x = -0.9
	await frames(4)
	expect(planner.aim != Vector3.INF, "The planner finds the ground where one looks (%s)" % str(planner.aim))
	await press(KEY_P)
	expect(planner.dimmer.visible and paused, "P asks for the marker's text, the game waits")
	planner.field.text = "Zaun hier weg"
	planner.field.text_submitted.emit(planner.field.text)
	await frames(2)
	var last: Dictionary = (planner.plan.punkte as Array).back()
	expect(not paused and str(last.text) == "Zaun hier weg" and (planner.plan.punkte as Array).size() == 3, "Enter keeps the marker with its text (%s)" % str(last))
	# Aimed at the new marker: L twice (onto a new spot) makes an arrow; Entf twice deletes.
	game.player.camera.rotation.x = -0.5
	var spot := Vector3(float(last.x), float(last.y), float(last.z))
	game.player.global_position = spot + Vector3(0, 0, 8)
	game.player.rotation.y = 0.0
	var eye: Vector3 = game.player.camera.global_position
	game.player.camera.rotation.x = -atan2(eye.y - spot.y, eye.z - spot.z)
	await frames(3)
	expect(not planner.hovered.is_empty() and str(planner.hovered.kind) == "point" and int(planner.hovered.id) == int(last.id), "Looking at a marker aims at it (%s)" % str(planner.hovered))
	await press(KEY_L)
	expect(planner.line_start == int(last.id), "L on the marker starts an arrow there")
	game.player.camera.rotation.x = -1.2
	await frames(3)
	await press(KEY_L)
	expect(planner.dimmer.visible, "L on another spot asks for the arrow's text")
	planner.field.text = "hier lang"
	planner._close(true)
	await frames(2)
	expect((planner.plan.linien as Array).size() == 2 and (planner.plan.punkte as Array).size() == 4, "The arrow and its new end marker are kept")
	game.player.camera.rotation.x = -atan2(eye.y - spot.y, eye.z - spot.z)
	await frames(3)
	await press(KEY_DELETE)
	expect((planner.plan.punkte as Array).size() == 4, "Entf once only asks")
	await press(KEY_DELETE)
	expect((planner.plan.punkte as Array).size() == 3 and (planner.plan.linien as Array).size() == 1, "Entf twice deletes the marker and its arrow")
	if out != "":
		# The pictures: from above (the planner's F4), and as one sees the markers.
		var written: Array = await planner.shoot()
		expect(written.size() == 2, "F4 saves the map from above and close up: %s" % str(written))
		game.player.global_position = Vector3(12, 0.1, 44)
		game.player.rotation.y = deg_to_rad(80)
		game.player.camera.rotation.x = deg_to_rad(-8)
		await frames(10)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("planer_ego.png"))
		game.open_test()
		game.sandbox.tab = "world"
		game.hud.show_menu("test")
		await frames(6)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("testmenue_welt.png"))
		game.resume_run()
	await press(KEY_F3)
	expect(not planner.active, "F3 turns it off again")
	# Back to the farm: the markers stay with their map.
	game.sandbox.leave_visit()
	await frames(10)
	expect(str(game.cabin.name) != "Appenweier" and planner.plan_key != "appenweier" and game.sandbox.on, "ZURÜCK ZUM HOF takes the test room back to the farm (%s)" % game.cabin.name)
	print("plan_check: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
