extends SceneTree
## Pictures of the test room's menu (F1), page WELT, scrolled down step by step, and whether
## every row heading is in it. With -Render: -s res://tools/test_menu_shots.gd -- --out=<dir>

var game: Node3D

func _initialize() -> void:
	create_timer(200.0).timeout.connect(func() -> void: quit(1))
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
	game.start_run(true)
	await _frames(30)
	game.sandbox.tab = "world"
	game.hud.show_menu("test")
	await _frames(10)
	var headings: Array[String] = []
	for node in game.hud.modal.find_children("*", "Label", true, false):
		var text := (node as Label).text
		if text.begins_with("MISSION") or text.begins_with("TOKIO") or text.begins_with("NEUE"):
			headings.append(text)
	print("MENU headings: ", headings)
	var scrolls: Array = (game.hud.modal as Node).find_children("*", "ScrollContainer", true, false)
	print("MENU scroll containers: %d" % scrolls.size())
	if out != "":
		await game._capture(out, "menu_0.png")
		for scroll in scrolls:
			var box := scroll as ScrollContainer
			for step in range(1, 4):
				box.scroll_vertical = step * 600
				await _frames(4)
				await game._capture(out, "menu_%d.png" % step)
	quit(0)
