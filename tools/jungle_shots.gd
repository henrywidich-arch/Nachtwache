extends SceneTree
## Pictures of the secret jungle (JungleLevel), as the test room shows it (F1 > WELT >
## GEHEIM · DSCHUNGEL): the gate, the temple, the village on stilts, the rice terraces, the
## view from the shrine, the bridge, the three monkeys up close, a wave coming, and the
## portal in the facility. Run windowed (tools/godot_bg.ps1 -Render):
##   Godot --path . --resolution 1600x900 -s res://tools/jungle_shots.gd -- --out=<folder>

var game: Node3D
var folder := "user://jungle_shots"
var eye: Camera3D

func _initialize() -> void:
	_run.call_deferred()

func _frames(count: int) -> void:
	for i in range(count):
		await process_frame

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(folder)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 2
	game.start_run(true)
	await _frames(20)
	game.sandbox.visit(Sandbox.JUNGLE_VISIT)
	await _frames(60)
	var map := game.cabin as HiveMap
	if map == null or map.jungle == null:
		print("PROBLEM: no jungle")
		quit(1)
		return
	var jungle: JungleLevel = map.jungle
	game.sandbox.set_daylight(false)
	game.sandbox.set_bare(true)
	for mate: Teammate in game.team:
		mate.visible = false
	# Hold the monkeys back while the views are taken: the fight starts only once one is in.
	jungle.stage = "hold"
	game.player.global_position = jungle.w(0, 30.0, 70.0)
	game.player.set_physics_process(false)
	eye = Camera3D.new()
	eye.fov = 70.0
	eye.far = 600.0
	game.add_child(eye)
	eye.make_current()
	var views := [
		["01_ankunft", Vector3(0, 1.7, 55.0), Vector3(0, 5.0, -44.0)],
		["02_tempel", Vector3(7.0, 2.0, -12.0), Vector3(0, 6.0, -44.0)],
		["03_dorf", Vector3(16.0, 3.0, 24.0), Vector3(42.0, 2.0, 12.0)],
		["04_dorf_steg", Vector3(38.0, 3.3, 15.0), Vector3(30.0, 2.6, 5.0)],
		["05_terrassen", Vector3(-31.0, 3.0, 36.0), Vector3(-56.0, 0.5, 30.0)],
		["06_vom_tempel", Vector3(0, 10.0, -34.0), Vector3(0, 1.0, 20.0)],
		["07_fluss", Vector3(-12.0, 1.6, 20.0), Vector3(0, 1.0, 7.0)],
		["08_ziegelturm", Vector3(-18.0, 2.0, -18.0), Vector3(-30.0, 5.0, -30.0)]
	]
	for view in views:
		await _view(jungle, str(view[0]), view[1], view[2])
	# The three monkeys, standing still in the clearing before the gate.
	var kinds := ["monkey", "monkey_thrower", "ape"]
	var shown: Array = []
	for i in range(3):
		var monkey := Monkey.spawn_at(game, kinds[i], jungle.ground_at(-2.0 + i * 2.2, 49.0))
		shown.append(monkey)
	game.sandbox.frozen = true
	await _frames(5)
	for one in shown:
		(one as Monkey).set_physics_process(false)
		(one as Monkey).model.rotation.y = PI * 0.85
	for k in range(30):
		for one in shown:
			(one as Monkey).model.animate(1.0 / 60.0, 0.0)
		await process_frame
	await _view(jungle, "09_affen", Vector3(0.6, 1.1, 51.9), Vector3(0.4, 0.55, 49.0))
	# Walking and leaping.
	for k in range(14):
		(shown[0] as Monkey).model.animate(1.0 / 60.0, 5.5)
		(shown[2] as Monkey).model.animate(1.0 / 60.0, 3.0)
		await process_frame
	((shown[1] as Monkey).model as MonkeyVisual).throw_now(0.8)
	for k in range(14):
		(shown[1] as Monkey).model.animate(1.0 / 60.0, 0.0)
		await process_frame
	await _view(jungle, "10_affen_bewegt", Vector3(3.5, 1.3, 52.5), Vector3(0.2, 0.6, 49.0))
	for one in shown:
		(one as Monkey)._retire()
		(one as Monkey).queue_free()
	# A wave coming at the survivor.
	game.sandbox.frozen = false
	game.player.set_physics_process(true)
	game.player.global_position = jungle.w(0, 0.4, 30.0)
	game.player.rotation.y = 0.0
	jungle.stage = "asleep"
	var waited := 0
	while jungle.stage != "wave" and waited < 2000:
		await physics_frame
		waited += 1
	for i in range(60 * 5):
		await physics_frame
		game.player.health = 100.0
	print("wave: stage %s, %d monkeys, player at %s" % [jungle.stage, jungle.monkeys.size(), game.player.global_position])
	var nearest: Node3D = null
	for one in jungle.monkeys:
		if nearest == null or (one as Node3D).global_position.distance_to(game.player.global_position) < nearest.global_position.distance_to(game.player.global_position):
			nearest = one
	if nearest != null:
		var at: Vector3 = game.player.global_position + Vector3(0, 1.6, 0)
		var aim := nearest.global_position + Vector3(0, 0.5, 0)
		eye.global_position = at
		eye.look_at(aim)
		await _frames(3)
		await _grab("11_welle")
	for one in jungle.monkeys.duplicate():
		(one as Monkey).receive_hit(9999.0, Vector3.FORWARD, false, null)
	# The portal in the facility.
	if jungle.portal != null:
		var front: Vector3 = jungle.portal.global_position - jungle.portal.global_basis.z * 5.0 + Vector3(0, 1.7, 0)
		eye.global_position = front
		eye.look_at(jungle.portal.global_position + Vector3(0, 1.5, 0))
		await _frames(40)
		await _grab("12_portal_anlage")
	quit(0)

func _view(jungle: JungleLevel, file: String, from: Vector3, to: Vector3) -> void:
	eye.global_position = jungle.w(from.x, from.y, from.z)
	eye.look_at(jungle.w(to.x, to.y, to.z))
	await _frames(30)
	await _grab(file)

func _grab(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(file + ".png"))
	print("saved ", file)
