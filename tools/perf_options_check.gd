extends SceneTree
## Checks the v0.93 smoothness work in a real window (tools/godot_bg.ps1 -Render):
## the lamp shadow setting (HOCH / MITTEL / NIEDRIG and back), the voices read ahead in the
## background, and that far or unseen infected are posed less often but still walk.
##   -s res://tools/perf_options_check.gd

var game: Node3D
var checks := 0
var failures := 0

func expect(ok: bool, text: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + text)
	else:
		failures += 1
		print("FAIL: " + text)

func _initialize() -> void:
	create_timer(600.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in range(n):
		await process_frame

func _lamps() -> Array:
	var found: Array = []
	for node in game.cabin.find_children("*", "Light3D", true, false):
		if not node is DirectionalLight3D:
			found.append(node)
	return found

func _run() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 1
	game.start_run()
	await _frames(30)
	var built := {}
	for lamp: Light3D in _lamps():
		built[lamp] = [lamp.shadow_enabled, lamp.light_size]
	var soft := built.keys().filter(func(l: Light3D) -> bool: return bool(built[l][0]) and float(built[l][1]) > 0.0)
	expect(not soft.is_empty(), "the farm has lamps with soft shadows (%d)" % soft.size())
	game.set_shadow_level(1, false)
	expect(soft.all(func(l: Light3D) -> bool: return l.shadow_enabled and l.light_size == 0.0), "MITTEL: the lamps keep their shadows, with hard edges")
	game.set_shadow_level(2, false)
	expect(built.keys().all(func(l: Light3D) -> bool: return not l.shadow_enabled), "NIEDRIG: no lamp casts a shadow")
	expect(game.player.flashlight.shadow_enabled, "NIEDRIG: the flashlight keeps its shadow")
	game.set_shadow_level(0, false)
	expect(built.keys().all(func(l: Light3D) -> bool: return l.shadow_enabled == bool(built[l][0]) and is_equal_approx(l.light_size, float(built[l][1]))), "HOCH: every lamp is as it was built")
	# A new night with MITTEL chosen gets it on its lamps too.
	game.set_shadow_level(1, false)
	game.start_run()
	await _frames(30)
	expect(_lamps().filter(func(l: Light3D) -> bool: return l.shadow_enabled).all(func(l: Light3D) -> bool: return l.light_size == 0.0), "MITTEL holds for the lamps of the next night")
	game.set_shadow_level(0, false)
	# The voices are read in the background.
	var sounds = game.sounds
	expect(sounds.fetch_thread != null, "a thread reads the voices ahead")
	var waited := 0
	while sounds.speech.size() < 200 and waited < 1200:
		await _frames(5)
		waited += 5
	expect(sounds.speech.size() >= 200, "voices have arrived from the thread (%d after %d frames)" % [sounds.speech.size(), waited])
	var some: String = sounds.speech.keys()[0]
	var from := Time.get_ticks_usec()
	var stream: AudioStream = sounds._speech(some)
	expect(stream != null and Time.get_ticks_usec() - from < 2000, "a line read ahead is at hand at once")
	# Far infected: posed less often, still on their way.
	game.sandbox.count = 1
	var enemy: Infected = game.spawn_enemy("mauler")
	await _frames(10)
	enemy.global_position = game.player.global_position + Vector3(0, 0.1, 25)
	enemy.alert = true
	game.player.rotation.y = 0.0
	await _frames(5)
	expect(enemy._pose_every() == 3, "an infected 25 m behind the survivor is posed every third frame (%d)" % enemy._pose_every())
	var start := enemy.global_position
	await _frames(90)
	expect(enemy.global_position.distance_to(start) > 1.0, "it still walks (%.1f m in 1.5 s, every %d)" % [enemy.global_position.distance_to(start), enemy._pose_every()])
	enemy.global_position = game.player.global_position + Vector3(0, 0.1, -6)
	await _frames(3)
	expect(enemy._pose_every() == 1, "near and in view it is posed every frame")
	print("PERF_OPTIONS_RESULT: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
