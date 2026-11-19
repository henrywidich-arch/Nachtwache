extends SceneTree
## (v0.95) Which part of the director's frame (HiveDirector._process) costs what at a stage
## of a night: the director's own _process is switched off and its parts are called here,
## each timed; prints the mean and the worst of each, and every call over 3 ms.
## Headless: --fixed-fps 60 -s res://tools/perf_hive_parts.gd -- --stage=security [--seed=4] [--seconds=30]

var game: Node3D
var hive: HiveDirector
var spent := {}
var worst := {}
var calls := 0

func _initialize() -> void:
	create_timer(600.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()

func _frames(count: int) -> void:
	for i in range(count):
		await process_frame

func _run() -> void:
	var stage := "security"
	var seed_value := -1
	var seconds := 30.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			stage = arg.trim_prefix("--stage=")
		elif arg.begins_with("--seed="):
			seed_value = int(arg.trim_prefix("--seed="))
		elif arg.begins_with("--seconds="):
			seconds = float(arg.trim_prefix("--seconds="))
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 2
	game.team_enabled = true
	hive = game.hive
	if seed_value >= 0:
		hive.seed_wanted = seed_value
		hive.night = {}
		hive.night_fresh = false
	game.start_run()
	await _frames(60)
	var map := game.cabin as HiveMap
	for id in map.areas:
		map.unlock(str(id), true)
	hive._enter(stage)
	await _frames(5)
	game.player.global_position = hive.marker + Vector3(0, 0.08, 0)
	game.sandbox.god = true
	game.player.health = 100000.0
	hive.set_process(false)
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame
		_frame(get_root().get_process_delta_time() if false else 1.0 / 60.0)
		game.player.health = 100.0
	var keys := spent.keys()
	keys.sort_custom(func(a, b) -> bool: return float(spent[a]) > float(spent[b]))
	print("PARTS %s: %d frames, %d alive" % [stage, calls, get_nodes_in_group("infected").filter(func(n: Node) -> bool: return not (n as Infected).dead).size()])
	for key in keys:
		print("PARTS  %-18s mean %.3f ms  worst %.2f ms" % [key, float(spent[key]) / 1000.0 / maxf(1, calls), float(worst[key]) / 1000.0])
	quit(0)

func _time(part: String, job: Callable) -> void:
	var t := Time.get_ticks_usec()
	job.call()
	var took := Time.get_ticks_usec() - t
	spent[part] = float(spent.get(part, 0.0)) + took
	worst[part] = maxf(float(worst.get(part, 0.0)), took)
	if took > 3000:
		print("PARTS spike %s %.1f ms at frame %d" % [part, took / 1000.0, calls])

func _frame(delta: float) -> void:
	calls += 1
	hive.clock += delta
	hive.stage_time += delta
	_time("heli", func() -> void: hive._run_heli(delta))
	_time("fuses+fuel", func() -> void:
		hive._show_fuses()
		hive._show_fuel())
	hive.safe_left -= delta
	if hive.safe_left <= 0.0:
		hive.safe_left = 0.25
		_time("safe", func() -> void: hive.safe_now = hive._anybody_safe())
	hive.shop_left -= delta
	if hive.shop_left <= 0.0:
		hive.shop_left = 2.0
		_time("shopping", func() -> void: hive._send_shopping())
	_time("lines", func() -> void: hive._run_lines(delta))
	_time("nadja", func() -> void: hive._watch_nadja(delta))
	_time("update", func() -> void: hive._update(delta))
	_time("voice", func() -> void: HiveVoice.watch(hive, delta))
	_time("puppets", func() -> void: hive._run_puppets(delta))
	_time("leavers", func() -> void: hive._run_leavers(delta))
	_time("overrun", func() -> void: hive._run_overrun())
	_time("pressure", func() -> void: hive._run_pressure(delta))
	_time("loiterers", func() -> void: hive._run_loiterers(delta))
