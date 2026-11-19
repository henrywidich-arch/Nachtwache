extends SceneTree
## Frame-rate audit over the maps: loads each place as a player meets it, looks round
## (four headings), then lets a fight run there, and prints per place the frame time
## (mean, 99th percentile, worst, hitches > 33 ms), CPU/GPU render time, script and
## physics time, draw calls, objects, primitives, nodes and the lights in view.
## Needs graphics (tools/godot_bg.ps1 -Render), vsync is switched off:
##   -s res://tools/perf_audit.gd -- [--only=farm,hive,station,tokyo,jungle,boss] [--fight=12] [--points]

var game: Node3D
var only: Array = []
var fight_seconds := 12.0
var dump_points := false
var prefetch := true
var rows: Array = []
## (v0.95) Pieces of the random part of mission two (or any test-room visit), visited as
## the test room does: --pieces=kaskade,empfang,weg:hub
var pieces: Array = []

func _initialize() -> void:
	create_timer(1500.0).timeout.connect(func() -> void:
		print("PERF_WATCHDOG")
		quit(1))
	_run.call_deferred()

func _frames(count: int) -> void:
	for i in range(count):
		await process_frame

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = Array(arg.trim_prefix("--only=").split(","))
		elif arg.begins_with("--fight="):
			fight_seconds = float(arg.trim_prefix("--fight="))
		elif arg == "--points":
			dump_points = true
		elif arg.begins_with("--pieces="):
			pieces = Array(arg.trim_prefix("--pieces=").split(","))
			if only.is_empty():
				only = ["-"]
		elif arg == "--no-prefetch":
			prefetch = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.sounds.prefetch_enabled = prefetch
	print("PERF renderer %s, adapter %s" % [RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_name()])
	if _wanted("farm"):
		await _farm()
	if _wanted("hive") or _wanted("station"):
		await _hive()
	if _wanted("tokyo"):
		await _visit("tokyo", Sandbox.TOKYO_VISIT)
	if _wanted("jungle"):
		await _visit("jungle", Sandbox.JUNGLE_VISIT)
	if _wanted("boss"):
		await _visit("boss", Sandbox.BOSS_VISIT)
	for piece: String in pieces:
		await _visit(piece, piece)
	print("")
	print("PERF_TABLE place | fps | mean ms | p99 ms | worst ms | hitches | cpu ms | gpu ms | script ms | physics ms | draws | objects | prims k | nodes | lights (shadow) | enemies")
	for row: String in rows:
		print("PERF_ROW " + row)
	print("PERF_DONE")
	quit(0)

func _wanted(id: String) -> bool:
	return only.is_empty() or only.has(id)

func _farm() -> void:
	game.profile.mission = 1
	var began := Time.get_ticks_msec()
	game.start_run()
	print("PERF load farm %d ms" % (Time.get_ticks_msec() - began))
	await _frames(60)
	await _look_round("farm start")
	await _fight("farm fight", "")

func _hive() -> void:
	game.profile.mission = 2
	game.visit_night = {}
	var began := Time.get_ticks_msec()
	game.start_run()
	print("PERF load hive %d ms" % (Time.get_ticks_msec() - began))
	await _frames(90)
	var map := game.cabin as HiveMap
	if dump_points:
		print("PERF points: ", ", ".join(PackedStringArray(map.points.keys())))
	for id in map.areas:
		map.unlock(str(id), true)
	var places := ["landing", "villa_hall", "villa", "mirror", "descent", "platform", "station", "car_b", "terminal", "atrium_south", "cafe", "labs_south", "hall"]
	if _wanted("hive"):
		await _look_round("hive start")
	for point: String in places:
		if not map.points.has(point):
			continue
		if point in ["platform", "station"] and not _wanted("station") and not _wanted("hive"):
			continue
		if not _wanted("hive") and not (point in ["platform", "station"]):
			continue
		_put(map.points[point])
		await _frames(40)
		await _look_round("hive " + point)
	if map.points.has("platform"):
		_put(map.points.platform)
		await _frames(30)
		await _fight("station fight", "")

func _visit(label: String, def: String) -> void:
	game.profile.mission = 2
	game.start_run(true)
	await _frames(20)
	var began := Time.get_ticks_msec()
	game.sandbox.visit(def)
	print("PERF load %s %d ms" % [label, Time.get_ticks_msec() - began])
	await _frames(90)
	await _look_round(label + " start")
	if label == "jungle":
		# The monkeys come by themselves: let them.
		await _fight(label + " fight", "-")
	elif label == "boss":
		await _fight(label + " fight", "-")
	else:
		await _fight(label + " fight", "")

func _put(at: Vector3) -> void:
	var player: Survivor = game.player
	player.global_position = at + Vector3(0, 0.08, 0)
	player.velocity = Vector3.ZERO

## Four headings, a second and a half each, measured together.
func _look_round(label: String) -> void:
	var player: Survivor = game.player
	player.camera.rotation.x = 0.0
	var samples := _new_samples()
	for heading in range(4):
		player.rotation.y = heading * PI * 0.5
		await _frames(8)
		await _measure(samples, 1.5)
	_report(label, samples)

## Enemies in front of the survivor (or what the place sends by itself with "-"),
## the bots and the survivor shooting back as they do.
func _fight(label: String, kind: String) -> void:
	if kind != "-":
		game.sandbox.count = 14
		game.sandbox.spawn("mauler" if kind == "" else kind)
	var samples := _new_samples()
	var player: Survivor = game.player
	var left := fight_seconds
	while left > 0.0:
		player.rotation.y += 0.6
		await _measure(samples, 1.0)
		left -= 1.0
	_report(label, samples)

func _new_samples() -> Dictionary:
	return {"frames": PackedFloat32Array(), "cpu": 0.0, "gpu": 0.0, "script": 0.0, "physics": 0.0, "draws": 0.0, "objects": 0.0, "prims": 0.0, "n": 0}

func _measure(samples: Dictionary, seconds: float) -> void:
	var vp := root.get_viewport_rid()
	var frames: PackedFloat32Array = samples.frames
	var last := Time.get_ticks_usec()
	var end := last + int(seconds * 1000000.0)
	while true:
		await process_frame
		var now := Time.get_ticks_usec()
		var took := (now - last) / 1000.0
		frames.append(took)
		if took > 33.4:
			print("PERF hitch %.1f ms: physics %.1f ms, nodes %d, objects %d, enemies %d" % [took, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), get_nodes_in_group("infected").size()])
		last = now
		samples.cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		samples.gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		samples.script += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		samples.physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		samples.draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		samples.objects += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		samples.prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		samples.n += 1
		if now >= end:
			break
	samples.frames = frames

func _report(label: String, samples: Dictionary) -> void:
	var frames: PackedFloat32Array = samples.frames
	var n := maxi(1, int(samples.n))
	var sorted := frames.duplicate()
	sorted.sort()
	var total := 0.0
	var hitches := 0
	for ms in frames:
		total += ms
		if ms > 33.4:
			hitches += 1
	var mean := total / maxf(1.0, frames.size())
	var p99: float = sorted[mini(sorted.size() - 1, int(sorted.size() * 0.99))] if sorted.size() > 0 else 0.0
	var worst: float = sorted[sorted.size() - 1] if sorted.size() > 0 else 0.0
	var lights := 0
	var shadowed := 0
	for node in game.find_children("*", "Light3D", true, false):
		var lamp := node as Light3D
		if lamp.is_visible_in_tree() and lamp.light_energy > 0.0:
			lights += 1
			if lamp.shadow_enabled:
				shadowed += 1
	var enemies := 0
	for node in get_nodes_in_group("infected"):
		if not (node as Infected).dead:
			enemies += 1
	var row := "%s | %.0f | %.1f | %.1f | %.1f | %d | %.1f | %.1f | %.1f | %.1f | %.0f | %.0f | %.0f | %d | %d (%d) | %d" % [label, 1000.0 / maxf(0.01, mean), mean, p99, worst, hitches, samples.cpu / n, samples.gpu / n, samples.script / n, samples.physics / n, samples.draws / n, samples.objects / n, samples.prims / n / 1000.0, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), lights, shadowed, enemies]
	rows.append(row)
	print("PERF_ROW " + row)
