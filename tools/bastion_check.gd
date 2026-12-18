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
	var unit: CruSoldier = room.spawn("cru_bastion")[0]
	room.frozen = true
	var at := Vector3(2,0,16)
	unit.global_position = at
	unit.model.rotation.y = 0
	var light := OmniLight3D.new()
	game.add_child(light)
	light.position = at+Vector3(1.7,2.4,-1.7)
	light.omni_range = 6
	light.light_energy = 2.0
	for i in 3:
		await process_frame
	check(unit.model.player.has_animation("march") and unit.model.player.has_animation("brace"),"Meshy clips")
	check(unit.blocks(Vector3.DOWN) and unit.blocks(Vector3.BACK) and not unit.blocks(Vector3.FORWARD),"shield arc")
	if "--fall" in OS.get_cmdline_user_args():
		room.frozen = false
		game.player.global_position = at + Vector3.FORWARD*5
		cam.position = at+Vector3(-5.3,1.76,0.65)
		cam.look_at(at+Vector3(0,0.88,-0.6))
		unit.model.rotation.y = 0.0
		for i in 96:
			if i == 16:
				# Same bypass as a hit that went through the shield.
				game.blasting = true
				unit.hit_hard(9999,Vector3(0.25,0,1).normalized(),false,null,4.0)
				game.blasting = false
			await process_frame
			if i % 10 == 0:
				print(i," head ",unit.model.head_position()," shield ",unit.body.shield.global_position)
			await snap("fall%03d"%i)
		check(unit.model.loose_body and unit.model.head_position().y < 0.6,"settled")
		quit(1 if faults else 0)
		return
	for view in [Vector3(2.58,1.58,-3.12),Vector3(-3.55,1.45,-0.6),Vector3(2.3,1.6,2.45)]:
		cam.position = at+view
		cam.look_at(at+Vector3.UP)
		await snap("bastion_game" if view.z < -2 else ("side" if view.z < 0 else "back"))
	var hp := unit.health
	var center := unit.global_position+Vector3.UP*0.9
	game.explode(center,3,0,200,"blast",null,1,1.5)
	print("loss ",hp-unit.health," held ",unit.held_left)
	check(absf(hp-unit.health-10)<0.2 and unit.held_left<=0,"blast resistance")
	await create_timer(0.65).timeout
	unit.model.player.seek(0.7,true)
	unit.model.animate(0.016,0)
	cam.position = at+Vector3(-3.6,1.43,-1.23)
	cam.look_at(at+Vector3.UP)
	await snap("braced")
	hp = unit.health
	game.scorch(unit,100.0,Vector3.BACK)
	check(absf(hp-unit.health-6.0)<0.01 and unit.burn_left<=0.0,"fire resistance and no ignition")
	var player: Survivor = game.player
	player.position = at + Vector3.FORWARD * 2.4
	player.rotation.y = PI
	await physics_frame
	var saved_hp := unit.health
	var pane := unit.body.shield
	var sight := pane.to_global(CruSoldier.VISOR_CENTER)
	cam.position = sight + Vector3(0.13,0.06,-1.34)
	cam.look_at(sight)
	player.unlock("rifle")
	player.equip_weapon("rifle")
	game.check_mode = true
	await snap("visor_intact")
	for i in 5:
		player.shot_cooldown = 0.0
		player.camera.look_at(pane.to_global(CruSoldier.VISOR_CENTER+Vector3((i-2)*0.073,sin(i*3.8)*0.041,0)))
		player.shoot()
		check(unit.visor_marks.size()==i+1 and unit.health==saved_hp,"glass hit %s"%[i+1])
		if i==3:
			await create_timer(0.31).timeout
			await snap("visor_cracks")
	await create_timer(0.75).timeout
	await snap("visor_open")
	check(not unit.body.get("pane").visible,"glass removed")
	player.shot_cooldown = 0
	player.camera.look_at(pane.to_global(CruSoldier.VISOR_CENTER-Vector3.UP*0.17))
	player.shoot()
	check(unit.health==saved_hp,"frame stays solid")
	player.shot_cooldown = 0
	player.camera.look_at(pane.to_global(CruSoldier.VISOR_CENTER))
	player.shoot()
	check(unit.health<saved_hp,"damage through open visor")
	game.check_mode = false
	for id in ["rifle","sniper","svd","fifty"]:
		unit.health = 5000.0
		player.unlock(id)
		player.equip_weapon(id)
		player.shot_cooldown = 0.0
		player.camera.look_at(at+Vector3.UP)
		player.shoot()
		print(id," damage ",5000-unit.health)
		check((unit.health < 5000.0) == (id != "rifle"),"shield vs "+id)
	unit.health = saved_hp
	room.frozen = false
	game.player.global_position = at + Vector3.FORWARD * 2.4
	for i in 200:
		await physics_frame
		if unit.shot_wait > 0.0:
			break
	check(unit.shot_wait > 0.0 and unit.volley == 0,"close shield strike")
	var before := unit.model.rotation.y
	player.position = unit.position - unit.facing()*2.5
	for i in 60:
		await physics_frame
	var turn := absf(angle_difference(before,unit.model.rotation.y))
	print("turn ",turn)
	check(turn > 1.15 and turn < 1.35 and not unit.blocks((unit.position-player.position).normalized()),"faster turn, rear still open after one second")
	unit.receive_hit(9999,unit.facing())
	check(unit.dead,"death")
	check(unit.model.loose_body and unit.model.limbs.size()==11,"articulated fall")
	check(unit.body.shield.get_parent() is RigidBody3D,"released shield")
	for i in 285:
		await physics_frame
	check(unit.model.head_position().y < 0.65 and unit.model.head_position().y > -0.15,"head settled on ground")
	check(unit.body.shield.get_parent()==unit.model and unit.body.shield.global_position.y<0.7,"shield settled independently")
	var counter: Counters = game.counters
	var old_phase: String = game.phase
	game.phase = "wave"
	room.on = false
	counter.clear()
	game.spawn_queue.clear()
	for i in 6:
		game.spawn_enemy("mauler","",at)
	game.blast(center,2,0,9999)
	print("queued ",game.spawn_queue," remaining ",counter.blast_kills)
	check(game.spawn_queue.count(Counters.BASTION)==1,"six blast kills")
	for i in 24:
		counter.blast_kill()
	check(game.spawn_queue.count(Counters.BASTION)==2,"wave limit")
	counter.clear()
	game.hive.on = true
	for i in 6:
		counter.blast_kill()
	check(counter.in_hive("mauler")==Counters.BASTION and counter.in_hive("mauler")=="mauler","Hive")
	game.hive.on = false
	room.on = true
	game.phase = old_phase
	game.spawn_queue.clear()
	quit(1 if faults else 0)
