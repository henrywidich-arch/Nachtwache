extends SceneTree
## Run headless or on the hidden desktop with --out=<dir>.
var out := ""

var faults := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	if not ok:
		faults += 1

func snap(id: String) -> void:
	if out == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(id + ".png"))

func run() -> void:
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.rewards.stored = false
	game.profile.mission = 1
	game.team_enabled = false
	game.start_run(true)
	for i in 5:
		await process_frame
	var room: Sandbox = game.sandbox
	game.hud.hide_menu()
	game.hud.play_ui.hide()
	var cam := Camera3D.new()
	game.add_child(cam)
	cam.fov = 43
	cam.current = true
	cam.cull_mask = 1
	if "--cavefilm" in OS.get_cmdline_user_args():
		await cavefilm(game,cam)
		quit()
		return
	if "--ruins" in OS.get_cmdline_user_args():
		await ruins(game,cam)
		quit(1 if faults>0 else 0)
		return
	if "--preview" in OS.get_cmdline_user_args():
		await preview(game,cam)
		quit()
		return
	var siege = game.farm_events.siege
	print("farm ",game.farm_events.on_farm()," ",game.cabin.upper_bays.size())
	for i in 3:
		var bay: Dictionary = game.cabin.upper_bays[i]
		var outdir: Vector3 = bay.out
		game.player.global_position = bay.centre-outdir*3
		game.player.rotation.y = atan2(outdir.x,0)
		await physics_frame
		print("site ",bay.centre," ",bay.nodes.size()," ",bay.shapes.size()," ",siege.origin(game,bay,false)," blind ",siege.origin(game,bay,true))
		var group := room.spawn("reisser")
		check(group.size()==1,"spawn")
		if group.is_empty():
			continue
		var giant: Infected = group[0]
		var reached := {}
		var nearest := INF
		for frame in 1350:
			await physics_frame
			if not siege.broken.has(i) and giant.model.get("windup") > 0.0:
				for arm in giant.model.get("hooks"):
					for finger in 5:
						var tip := Vector3((finger-2)*0.07,-0.781+absf(finger-2)*0.093,-0.645)
						var here: Vector3 = arm[2].to_global(tip)
						nearest = minf(nearest,(here-bay.centre).dot(outdir))
			if frame == 230 and i == 0:
				var pos := giant.global_position
				cam.global_position = pos-outdir*4.18+Vector3(0,1.9,8.35)
				cam.look_at(pos+Vector3.UP*3.1)
				await snap("reisser"+str(i))
			if i == 2 and frame == 55:
				var pos := giant.global_position
				cam.global_position = pos-outdir*5.45+Vector3(0,2.2,2.4)
				cam.fov = 62
				cam.look_at(pos+Vector3.UP*3.1)
				await snap("reisser1")
				cam.fov = 43
			if is_instance_valid(giant) and giant.get("strokes") == 1 and not giant.has_meta("captured"):
				giant.set_meta("captured",true)
				cam.global_position = bay.centre-outdir*2.15+Vector3.UP*1.54
				cam.look_at(giant.model.skull_position())
				await snap("grip"+str(i))
			if siege.broken.has(i):
				for z in get_nodes_in_group("infected"):
					if z.kind == "mauler":
						if z.position.y > 3.2 and absf(z.position.x)<12.1:
							reached[z.get_instance_id()] = true
						if z.loft_climb > 0.53 and z.loft_climb < 0.59 and not z.has_meta("shot"):
							z.set_meta("shot",true)
							cam.global_position = bay.centre+outdir*9.3+Vector3(0,0.3,5.3)
							cam.look_at(bay.centre+outdir*1.6)
							await snap("loch"+str(i))
				if reached.size() == 2:
					break
		check(siege.broken.has(i),"breach")
		check(nearest>0.15 and nearest<0.34,"claw distance %.3f" % nearest)
		check(reached.size()==2,"both climbed")
		var mid: Vector3 = bay.centre + Vector3.UP*0.49
		var ray := PhysicsRayQueryParameters3D.create(mid-outdir*0.52,mid+outdir*0.52,1 | 16)
		var space := game.get_world_3d().direct_space_state
		check(space.intersect_ray(ray).is_empty(),"opening clear")
		for z in get_nodes_in_group("infected"):
			print(z.kind," ",z.position," ",z.loft_climb)
		if i == 0:
			for frame in 5000:
				await physics_frame
				if frame%360 == 0:
					print("circuit ",frame,giant.position, " side ", giant.get("side_index"), " open ",siege.broken.keys()," trail ",giant.get("trail").size())
				if siege.broken.size()==3:
					break
			check(siege.broken.size()==3 and not giant.dead,"survives and opens all sites")
			var seen := {}
			for entry in siege.broken.values():
				seen[entry.style] = true
			check(seen.size()==3,"distinct debris")
			for tick in 150:
				await physics_frame
			check(not game.cabin.west_roof[0].visible and game.cabin.west_middle.shapes[0].disabled,"west collapse")
		if siege.broken.has(i):
			for other in get_nodes_in_group("infected"):
				other._retire()
				other.queue_free()
			await physics_frame
			var player: Survivor = game.player
			player.set_physics_process(false)
			player.position = siege.foot(i)+outdir*0.68+Vector3.UP*0.04
			player.velocity = Vector3.ZERO
			for step in 155:
				await physics_frame
				player.movement.step(1.0/60,-outdir,4.0,false)
				if absf(player.position.x)<12.36:
					break
			print("walk up ",player.position)
			check(player.position.y>3.2 and absf(player.position.x)<12.5,"walk up")
			for step in 155:
				await physics_frame
				player.movement.step(1.0/60,outdir,4.0,false)
				if absf(player.position.x)>17.9:
					break
			print("walk down ",player.position)
			check(player.position.y<0.2 and absf(player.position.x)>17.8,"walk down")
			player.set_physics_process(true)
			if i==0:
				var door := PhysicsRayQueryParameters3D.create(Vector3(-12.2,1,-4.75),Vector3(-13.8,1,-4.75),1)
				check(not space.intersect_ray(door).is_empty(),"jammed doorway")
		room.clear()
		await physics_frame
		await physics_frame
		check(not space.intersect_ray(ray).is_empty(),"wall solid again")
		check(game.cabin.west_gable[0].visible and not game.cabin.west_middle.shapes[0].disabled,"gable restored")
		check(bay.nodes[0].visible and not bay.shapes[0].disabled,"restored")
	# Fast-forward only the residence clock. Kill the real spawned giant before contact.
	game.alive_count = 1
	game.player.position = Vector3(0,0,0)
	siege.tick(game,80)
	check(not siege.spent,"no trigger downstairs")
	game.player.position = Vector3(-9,3.3,-5)
	game.player.rotation.y = -PI/2
	await physics_frame
	siege.tick(game,54)
	check(not siege.spent,"no premature trigger")
	game.player.position.y = 0
	siege.tick(game,1)
	game.player.position.y = 3.3
	siege.tick(game,2)
	check(not siege.spent,"downstairs reduces residence")
	siege.tick(game,2.1)
	var enemy := get_first_node_in_group("infected") as Infected
	check(siege.spent and enemy != null and enemy.kind == "reisser","automatic spawn")
	if enemy != null:
		check(siege._hidden(game,enemy.position),"out of view")
		game.player.position = enemy.position+Vector3.RIGHT*2.35
		game.player.ward_left = 0
		room.god = false
		var hp: float = game.player.health
		for f in 75:
			await physics_frame
			if f in [24,43,54]:
				cam.fov = 52
				cam.global_position = enemy.position+Vector3(4,2.1,7)
				cam.look_at(enemy.position+Vector3(0.7,2.76,0))
				await snap("swipe"+str(f))
		check(game.player.health<hp,"close attack")
		room.god = true
		enemy.receive_hit(99999, Vector3.LEFT,true)
		siege.tick(game,65)
		await physics_frame
		check(enemy.dead and siege.broken.is_empty() and get_nodes_in_group("infected").is_empty(),"interrupted and no repeat")
	quit(1 if faults > 0 else 0)

# Preview with --fixed-fps 30. Throttle wall-clock GPU use independently.
func preview(game: Node3D, cam: Camera3D) -> void:
	var upstairs := Vector3(10,3.3,7.435)
	game.player.position = upstairs
	game.player.rotation.y = PI*0.5
	await physics_frame
	var giant: Infected = game.sandbox.spawn("reisser")[0]
	Engine.time_scale = 1.0
	var t := 0.0
	for k in 430:
		OS.delay_msec(100)
		await process_frame
		t += game.get_process_delta_time()
		if t < 1.04:
			game.player.position = upstairs
		elif t < 2.64:
			game.player.position = Vector3(17,0.01,8.35)
		else:
			game.player.position = upstairs
		game.player.velocity = Vector3.ZERO
		if t < 3.38:
			cam.fov = 52
			cam.position = Vector3(13.9,2.32,13.38)
			cam.look_at(Vector3(18.9-t*0.42,2.96,7.45))
		else:
			cam.fov = 44
			cam.position = Vector3(18.5,2.9,15.4) if t < 9.85 else Vector3(22.4,3.8,13.3)
			cam.look_at(Vector3(14.98,3.1,7.44))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out.path_join("wrfinal_%04d.jpg"%k),0.94)
		if t>13.6:
			break
	print("Preview duration ",t)

func ruins(game: Node3D, cam: Camera3D) -> void:
	var siege = game.farm_events.siege
	var map: CabinMap = game.cabin
	cam.fov = 52
	for i in 3:
		siege.break_wall(game,i,i,701+i)
		for frame in 95:
			await physics_frame
		var bay: Dictionary = map.upper_bays[i]
		cam.position = bay.centre+bay.out*8.3+Vector3(0,0.65,4.6)
		cam.look_at(bay.centre+bay.out*1.65-Vector3.UP*0.68)
		await snap("pile"+str(i))
		if i==0:
			cam.position = Vector3(-9.45,1.58,-4.55)
			cam.look_at(Vector3(-13,1.10,-4.75))
			cam.fov = 53
			var light := game.player.flashlight.duplicate() as SpotLight3D
			cam.add_child(light)
			light.visible = true
			light.light_energy = 3.2
			for j in 4:
				await process_frame
			await snap("door_inside")
			light.queue_free()
			cam.fov = 52
		if i==1:
			check(map.west_gable[0].visible,"gable still standing")
	for frame in 120:
		await physics_frame
	check(not map.west_gable[0].visible and not map.west_roof[0].visible,"roof failed")
	cam.position = Vector3(-28,6.6,4)
	cam.fov = 48
	cam.look_at(Vector3(-13,4.6,0))
	await snap("ruin")
	cam.position = Vector3(-24,14,13)
	cam.look_at(Vector3(-10,6,0))
	await snap("roof")
	siege.clear()
	await physics_frame
	await physics_frame
	check(map.west_gable[0].visible and map.west_roof[0].visible,"west restored")

func cavefilm(game: Node3D, cam: Camera3D) -> void:
	var siege = game.farm_events.siege
	var map: CabinMap = game.cabin
	cam.fov = 49
	for frame in 340:
		OS.delay_msec(100)
		await process_frame
		var site := 0 if frame<78 else (2 if frame<160 else 1)
		var bay: Dictionary = map.upper_bays[site]
		if frame in [16,93,177]:
			siege.break_wall(game,site,site,701+site)
		if frame<160:
			var u := (frame if site==0 else frame-78)/80.0
			cam.position = bay.centre+bay.out*(9.6-u*1.25)+Vector3(0,1.1-u*0.68,4.4+u)
			cam.look_at(bay.centre+bay.out*1.69-Vector3.UP*0.6)
		else:
			var t := smoothstep(160,338,frame)
			cam.position = Vector3(-28+t*1.8,5.95+t*6.6,2.1+t*7.7)
			cam.look_at(Vector3(-13+t*1.4,4.41+t*0.95,0))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out.path_join("collapse_%04d.jpg"%frame),0.96)
	for entry in siege.broken.values():
		check(not entry.bay.nodes[0].visible,"wall removed")
	check(not map.west_roof[0].visible,"west roof collapse")
