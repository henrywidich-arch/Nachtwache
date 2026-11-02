extends SceneTree
## Hard goals for the way guide (PathGuide): from a start on each map, the way to many
## places that stand on or in things - the station's fuse boxes, fuel cans and tank, the
## weapon caches, the stations of the farm, every named point of the second mission near
## the start. Prints for each whether the band was found and how near its end comes to the
## ground under the goal (horizontally and in height).
##   Godot --headless --path . -s res://tools/path_guide_hard.gd [-- --verbose]

var failures := 0
var misses := 0
var tried := 0
var verbose := false
## --only=farm|m2_descent|m2_terminal|m2_atrium|m2_labs|m3[,...]
var only: PackedStringArray = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	verbose = "--verbose" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	var main_scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	var game := (load(main_scene) as PackedScene).instantiate()
	root.add_child(game)
	for i in range(30):
		await process_frame
	var profile: Profile = game.profile
	profile.stored = false
	game.story_in_checks = false
	var kept := profile.mission
	# --- the farm: every station
	profile.mission = 1
	game.start_run()
	await _frames(40)
	await _intro_off(game)
	var goals: Array = []
	for station: Dictionary in game.cabin.stations:
		goals.append(["station_" + str(station.get("id", goals.size())), station.pos])
	await _goals(game, "farm", goals)
	# --- the second mission, at the station and on
	profile.mission = 2
	for point: String in ["descent", "terminal", "atrium", "labs"]:
		game.hive.resume_at = point
		game.start_run()
		await _frames(60)
		await _intro_off(game)
		var hive: Node = game.hive
		goals = []
		if point == "descent":
			for index in range(3):
				goals.append(["fuse_%d" % index, hive.fuse_at(index) + Vector3(0, 0.9, 0)])
			for index in range(4):
				goals.append(["can_%d" % index, hive.fuel_at(index) + Vector3(0, 0.9, 0)])
			goals.append(["tank", hive.tank_at() + Vector3(0, 1.4, 0)])
		for site: Dictionary in hive.caches.sites:
			if (site.at as Vector3).distance_to(game.player.global_position) < 70.0:
				goals.append(["cache_" + str(site.get("id", "?")), (site.at as Vector3) + Vector3(0, 0.5, 0)])
		var here: Vector3 = game.player.global_position
		for id: String in hive.map.points:
			var spot: Vector3 = hive.map.points[id]
			if spot.distance_to(here) < 55.0 and spot.distance_to(here) > 4.0:
				goals.append(["pt_" + id, spot + Vector3(0, 1.4, 0)])
		for mark: Dictionary in game.markers():
			goals.append(["mark_" + str(mark.get("text", "")), mark.pos])
		await _goals(game, "m2_" + point, goals)
	# --- Appenweier
	profile.mission = 3
	game.start_run()
	await _frames(60)
	await _intro_off(game)
	goals = []
	for station: Dictionary in game.cabin.stations:
		goals.append(["station_" + str(station.get("id", goals.size())), station.pos])
	for mark: Dictionary in game.markers():
		goals.append(["mark_" + str(mark.get("text", "")), mark.pos])
	await _goals(game, "m3", goals)
	profile.mission = kept
	print("PATH_HARD_RESULT tried=%d failures=%d short=%d" % [tried, failures, misses])
	quit(1 if failures > 0 else 0)

func _intro_off(game: Node3D) -> void:
	if game.story.intro_left > 0.0:
		game.story._end_intro(true)
	if game.hive.on:
		game.hive._end_intro()
	await _frames(20)

func _goals(game: Node3D, tag: String, goals: Array) -> void:
	if not only.is_empty() and not tag in only:
		return
	var guide: PathGuide = game.path_guide
	var from: Vector3 = game.player.global_position
	for pair: Array in goals:
		var to: Vector3 = pair[1]
		tried += 1
		var started := Time.get_ticks_usec()
		if not guide.request(from, to):
			print("HARD %s/%s: refused" % [tag, pair[0]])
			failures += 1
			continue
		var waited := 0
		while guide.state == "baking" and waited < 900:
			await process_frame
			waited += 1
		var took := (Time.get_ticks_usec() - started) / 1000.0
		var ok := guide.shown() and guide.points.size() >= 2
		var end: Vector3 = guide.points[guide.points.size() - 1] if ok else Vector3.INF
		var flat := Vector2(end.x - to.x, end.z - to.z).length() if ok else INF
		var rise := absf(end.y - guide.goal.y) if ok else INF
		if not ok:
			failures += 1
		elif flat > 2.5 or rise > 1.2:
			misses += 1
		if verbose or not ok or flat > 2.5 or rise > 1.2:
			print("HARD %s/%s: ok=%s reaches=%s end_off=%.1f m height_off=%.1f m length=%.1f straight=%.1f %.0f ms to=%s end=%s" % [tag, pair[0], ok, guide.reaches, flat, rise, guide.length(), from.distance_to(to), took, str(to.snapped(Vector3.ONE * 0.1)), str(end.snapped(Vector3.ONE * 0.1))])
		guide.hide_way()

func _frames(count: int) -> void:
	for i in range(count):
		await process_frame
