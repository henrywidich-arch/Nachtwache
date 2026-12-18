extends SceneTree
var faults := 0
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.team_enabled = false
	game.sandbox.visit(Sandbox.SURVEY_VISIT)
	var map: Node3D = game.cabin
	print("TERRAIN ",map.name," ",map.get("build_times"))
	if not map.has_method("terrain_height"):
		quit(1)
		return
	game.player.flashlight.visible = false
	game.hud.hide_menu()
	game.hud.play_ui.hide()
	var cam := Camera3D.new()
	game.add_child(cam)
	cam.fov = 56
	cam.current = true
	cam.far = 6000
	cam.cull_mask = 1
	for key in Sandbox.SURVEY_LABELS:
		game.sandbox.jump(key)
		var pos: Vector3 = map.points[key]
		if game.planner.map_key() != "appenweier_terrain" or not game.planner.where(pos).begins_with("E "):
			faults += 1
		print("Plan ",game.planner.where(pos))
		for i in 12:
			await physics_frame
		var hit := map.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pos+Vector3.UP*5,pos-Vector3.UP*6,1))
		if hit.is_empty() or absf(hit.position.y-pos.y)>0.25 or absf(game.player.position.y-pos.y)>0.4:
			faults+=1
		print(key," ",pos," actual ",hit.get("position")," player ",game.player.position)
		cam.position = pos + Vector3(85,150,178)
		cam.look_at(pos)
		if key == "sander":
			map.toggle_plots()
		var views := {
			"sander":[Vector3(42,128,168),Vector3(43,0,30)],
			"haus13a":[Vector3(20,5,11),Vector3(8,3,2)],
			"torbau":[Vector3(-8,42,58),Vector3(-12,0,1)],
			"wache":[Vector3(-48,15,44),Vector3(-22,2,81)],
			"drogerie":[Vector3(114,39,50),Vector3(128,0,-12)]}
		if views.has(key):
			cam.position = map.district.to_global(views[key][0])
			cam.look_at(map.district.to_global(views[key][1]))
		if key == "b3":
			cam.position = pos + Vector3(12,9,25)
			cam.look_at(pos)
		if DisplayServer.get_name()!="headless":
			for i in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			for arg in OS.get_cmdline_user_args():
				if arg.begins_with("--out="):
					root.get_texture().get_image().save_png(arg.trim_prefix("--out=").path_join("terrain_"+key+".png"))
	map.toggle_plots()
	var district: Node3D = map.district
	var state := map.get_world_3d().direct_space_state
	for door in [[Vector3(12,1,4.3),Vector3(8.5,1,4.3)], [Vector3(-23.5,1,13),Vector3(-23.5,1,9)], [Vector3(-9.2,1,-3),Vector3(-10.8,1,-3)]]:
		var trace := state.intersect_ray(PhysicsRayQueryParameters3D.create(district.to_global(door[0]),district.to_global(door[1]),1))
		var start := district.to_global(door[0]-Vector3.UP*0.88)
		var blocked: bool = game.player.test_move(Transform3D(Basis.IDENTITY,start),district.global_basis*(door[1]-door[0]))
		print("Door ",door[0]," obstruction ",trace.get("position")," player blocked ",blocked)
		if not trace.is_empty() or blocked:
			faults += 1
	for point in [Vector3(0,0,0),Vector3(-23,0,0),Vector3(109,0,-17),Vector3(-26,0,82),Vector3(153,0,-7)]:
		var at := district.to_global(point)
		var roof := state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*18,at+Vector3.UP,1))
		print("Building ",point," hit ",roof.get("position"))
		if roof.is_empty():
			faults += 1
	await flight_test(game)
	game.sandbox.visit(Sandbox.APPENWEIER_VISIT)
	for i in 12:
		await physics_frame
	await flight_test(game)
	game.sandbox.jump("yard_south")
	for i in 12:
		await physics_frame
	await flight_test(game)
	game.sandbox.toggle_flight()
	game.sandbox.leave_visit()
	if game.sandbox.flying:
		faults += 1
	await physics_frame
	print("TERRAIN faults ",faults," back ",game.cabin.name)
	quit(1 if faults else 0)

func flight_test(game: Node3D) -> void:
	var pilot: Survivor = game.player
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F6
	key.pressed = true
	pilot._unhandled_input(key)
	var start := pilot.position
	print("takeoff ",game.sandbox.flying," ",pilot.controlled," ",pilot.menu_open," ",pilot.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start+Vector3.UP*15,start-Vector3.UP*3,1)))
	Input.action_press("jump")
	for i in 30:
		await physics_frame
	Input.action_release("jump")
	await physics_frame
	var high := pilot.position
	for i in 10:
		await physics_frame
	if not game.sandbox.flying or high.y-start.y < 4 or pilot.position.distance_to(high)>0.05:
		faults += 1
	Input.action_press("crouch")
	for i in 10:
		await physics_frame
	Input.action_release("crouch")
	if pilot.position.y > high.y - 1:
		faults += 1
	pilot._unhandled_input(key)
	for i in 55:
		await physics_frame
	print("FLIGHT ",game.cabin.name," ",start," ",high," ",pilot.position)
	if game.sandbox.flying or not pilot.is_on_floor():
		faults += 1
