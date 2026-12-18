extends SceneTree
var out := ""
var faults := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	run.call_deferred()

func check(ok: bool, key: String) -> void:
	print("PASS " if ok else "FAIL ", key)
	faults += int(not ok)

func shot(id: String) -> void:
	for i in 5:
		await process_frame
	if out != "" and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(id+".png"))

func run() -> void:
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.rewards.stored = false
	game.profile.mission = 1
	game.profile.mode = "story"
	game.intro_skipped = true
	game.team_enabled = false
	game.start_run()
	for i in 3:
		await physics_frame
	var cam := Camera3D.new()
	game.add_child(cam)
	cam.current = true
	cam.cull_mask = 1
	cam.look_at_from_position(Vector3(0,1.6,20),Vector3(0,1.6,0))
	game.hud.play_ui.hide()
	var echo := preload("res://scripts/night_echo.gd").new()
	game.farm.add_child(echo)
	echo.dice.seed = 19
	var seen := echo.glimpse(cam,false)
	if not seen:
		cam.look_at(Vector3(0,1.6,42))
		seen = echo.glimpse(cam,false)
	check(seen,"farm silhouette")
	if echo.figure != null:
		await shot("echo_farm")
		cam.look_at(echo.figure.global_position + Vector3.UP*1.5)
		echo.advance(game,cam,0.1,2,false)
		check(echo.figure == null,"vanishes on focus")
	echo.cycle = 1
	echo.wait = -1
	echo.quiet = 6
	echo.walked = 2
	game.player.velocity = Vector3.ZERO
	echo.advance(game,cam,0.45,2,false)
	check(echo.answer == 0,"footfall after stopping")
	echo.advance(game,cam,0.2,2,true)
	check(echo.answer < 0,"cancel on radio")
	echo.free()
	game.return_to_menu()
	await process_frame
	game.profile.mission = 2
	game.profile.hive_mode = "mission"
	game.hive.night = HiveLayout.classic()
	if "--hub" in OS.get_cmdline_user_args():
		for seed_id in range(500):
			var night := HiveLayout.plan(seed_id)
			if night.get("hub",false) and not night.get("crash",false):
				game.hive.night = night
				break
	game.hive.night_fresh = true
	game.intro_skipped = true
	game.start_run()
	var d: HiveDirector = game.hive
	var map: HiveMap = d.map
	d.set_process(false)
	game.hud.play_ui.hide()
	game.player.set_physics_process(false)
	game.player.global_position = map.points.car_a
	d._enter("ride")
	d.stage_time = 0.6
	d._atmosphere(0.1)
	check(d.transit != null and d.transit.signs[0].text.contains("TÜREN"),"departure")
	d.stage_time = 2
	d._run_ride(0.1)
	var centre: Vector3 = map.points.car_b if d.run.car() == Vector3.INF else d.run.car()
	print("Arrival ",centre)
	if "--hub" in OS.get_cmdline_user_args():
		check(d.run.at_hub(), "hub layout")
	cam.current = true
	cam.look_at_from_position(centre+Vector3(-0.2,1.58,0.78),centre+Vector3(3.35,1.55,-1.92))
	map.feel(PackedVector3Array([centre]))
	var track := d.transit.tunnel
	var prior := 300.0
	var film := "--film" in OS.get_cmdline_user_args() and out != ""
	var timeline := [2.4,5.1,6.6,9.0,11.4,11.8,12.2,12.6,13.7,14.95]
	if film:
		timeline = [2.4,5.1,6.6]
		cam.fov = 68
		cam.look_at_from_position(centre+Vector3(1.9,1.59,-1.03),centre+Vector3(3.55,1.56,-3.85))
		for i in 150:
			timeline.append(8.75+i/24.0)
		timeline.append(14.99)
	for t in timeline:
		d.stage_time = t
		d._atmosphere(0.1)
		if not film or track.remaining > prior or track.remaining < 0:
			check(track.remaining <= prior and track.remaining >= 0,"distance %.1f" % t)
		prior = track.remaining
		if film and t >= 8.75:
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join("approach%03d.png"%roundi((t-8.75)*24)))
		else:
			await shot(("rail_hub_" if d.run.at_hub() else "rail_")+"%d"%roundi(t*10))
		if t == 5.1:
			check(map.ride_speed > 24 and d.transit.saved.size() == 8,"full speed and active lamps")
		if t == 6.6:
			check(d.transit.shade.visible and not map.ride_set[0].visible,"passenger and unlit tunnel")
		if absf(t-13.7) < 0.02:
			check(map.ride_speed < 6 and d.transit.signs[0].text.contains("ANKUNFT"),"braking")
	check(track.joined and track.remaining < 0.001 and track.shifted.size() > 0, "station stopped")
	var parts := track.shifted.duplicate()
	if not film:
		d.transit.crash = true
		d.transit.advance(9.2,cam)
		check(d.transit.signs[0].text == "NOTBREMSUNG","emergency route")
		d.transit.crash = false
	d.stage_time = 15.1
	d._run_ride(0.1)
	d._atmosphere(0.1)
	check(d.transit == null and not map.riding and map.ride_set[0].visible,"arrival and cleanup")
	if film:
		for i in range(150,174):
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join("approach%03d.png"%i))
	for item in parts:
		if is_instance_valid(item.node) and not is_equal_approx(item.node.position.x, item.x):
			check(false,"platform offset")
	game.return_to_menu()
	await process_frame
	print("TRANSIT faults ",faults)
	quit(1 if faults else 0)
