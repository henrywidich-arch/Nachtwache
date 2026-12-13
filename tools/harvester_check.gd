extends SceneTree
## The combine harvester (Harvester): whether it finds its way about the yard, flattens what
## stands there and puts it back, kills with the reel, throws its grenades, is stopped by
## shots at the driver and leaves the paths as they were.
##   Godot --headless --fixed-fps 60 --path . -s res://tools/harvester_check.gd
##   (windowed, with --shot=<folder>: pictures of it on the yard as well)
var game: Node3D
var faults: Array[String] = []
var shots := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shots = arg.trim_prefix("--shot=")
	_run.call_deferred()

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func expect(good: bool, what: String) -> void:
	print(("ok    " if good else "FAULT ") + what)
	if not good:
		faults.append(what)

func _length(from: Vector3, to: Vector3) -> float:
	var points: PackedVector3Array = game.cabin.path_between(from, to)
	var sum := 0.0
	for i in range(1, points.size()):
		sum += points[i].distance_to(points[i - 1])
	return sum

func _solid_cells() -> int:
	var grid: AStarGrid2D = game.cabin.navigation[0]
	var count := 0
	for z in range(grid.region.position.y, grid.region.end.y):
		for x in range(grid.region.position.x, grid.region.end.x):
			count += 1 if grid.is_point_solid(Vector2i(x, z)) else 0
	return count

func _run() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 1
	game.team_enabled = false
	game.start_run(true)
	await _frames(5)
	game.sandbox.god = true
	var player: Survivor = game.player
	var made: Array = game.sandbox.spawn("harvester")
	await _frames(40)
	expect(made.size() == 1 and made[0] is Harvester and made[0].global_position.distance_to(player.global_position) > 10.0, "the test room's button calls one")
	expect(game.sandbox.spawn("harvester").is_empty(), "and only one at a time")
	game.sandbox.clear()
	await _frames(5)
	var before := _solid_cells()
	var began := Time.get_ticks_msec()
	var farm := FarmWreckage.of(game)
	print("surveyed in %d ms, %d things" % [Time.get_ticks_msec() - began, farm.things.size()])
	var kinds := {}
	var loose := 0
	for thing in farm.things:
		kinds[thing.kind] = int(kinds.get(thing.kind, 0)) + 1
		if thing.shape == null and not thing.kind in ["fence", "pumpkin", "bale", "scarecrow"]:
			loose += 1
			print("  no collider: ", thing.kind, " ", thing.at)
	print(kinds)
	if "--map" in OS.get_cmdline_user_args():
		for z in range(farm.AREA.position.y, farm.AREA.end.y, 2):
			var row := ""
			for x in range(farm.AREA.position.x, farm.AREA.end.x):
				row += "#" if farm.room[farm._index(Vector2i(x, z))] < 0.5 else ("." if farm.ways.is_point_solid(Vector2i(x, z)) else " ")
			print(row)
	var entry := Harvester.entry(game)
	expect(entry != Vector3.INF, "it finds a place to come from: %s" % entry)
	# --- a drive of ninety seconds round a survivor who stands in the yard
	player.global_position = Vector3(0, 0.1, 22)
	var one := game.spawn_enemy("harvester") as Harvester
	one.yaw = atan2(one.position.x, one.position.z - 22.0)
	await _frames(2)
	var far := 0.0
	var fast := 0.0
	var still := 0
	var longest := 0
	var most_pitch := 0.0
	var most_roll := 0.0
	var last := one.global_position
	for i in range(60 * (10 if shots != "" else 90)):
		await physics_frame
		player.health = 100.0
		if i % 1800 == 0:
			player.global_position = [Vector3(0, 0.1, 22), Vector3(-25, 0.1, 25), Vector3(20, 0.1, 18), Vector3(-30, 0.1, -10), Vector3(28, 0.1, 0), Vector3(0, 0.1, 38)][(i / 1800) % 6]
		far += one.global_position.distance_to(last)
		last = one.global_position
		fast = maxf(fast, absf(one.pace))
		most_pitch = maxf(most_pitch, absf(one._body().pitch))
		most_roll = maxf(most_roll, absf(one._body().roll))
		still = still + 1 if absf(one.pace) < 0.3 else 0
		longest = maxi(longest, still)
		if i % 300 == 0:
			print("  %3d s  %s  %.1f m/s  %s" % [i / 60, one.global_position.snapped(Vector3.ONE * 0.1), one.pace, one.mode])
	print("drove %.0f m, top %.1f m/s, stood %.1f s at most, pitch %.3f roll %.3f, %d smashed, %d charges, %d shots, %d reversals, %d mown" % [far, fast, longest / 60.0, most_pitch, most_roll, one.smashed, one.charges, one.shots, one.reversals, one.mown])
	expect(far > 200.0, "it gets about")
	expect(one.charges > 0, "it charges")
	expect(longest < 60 * 4, "it does not get stuck")
	expect(one.shots > 4, "it fires")
	expect(most_pitch > 0.008 and most_roll > 0.008, "the body moves on its springs")
	# --- from wherever it comes in, it gets away
	var held := 0
	for k in range(0 if shots != "" else 25):
		var gate := Harvester.entry(game)
		one.global_position = gate
		one.face_way()
		one.pace = 0.0
		one.backs = 0
		one.mode = "drive"
		one.route = PackedVector3Array()
		var reached := 0.0
		for i in range(60 * 22):
			await physics_frame
			player.health = 100.0
			reached = maxf(reached, one.global_position.distance_to(gate))
		if reached < 12.0:
			held += 1
			print("  held at ", gate, " ", reached)
	expect(held == 0, "from 25 places it gets away")
	# --- a wall of the house: rammed, a way in for the infected, and it backs out
	farm.mend()
	await _frames(3)
	var ways_in := 0
	var walls := 0
	for i in range(farm.things.size()):
		var thing: Dictionary = farm.things[i]
		if thing.kind != "wall":
			continue
		walls += 1
		var from: Vector3 = thing.at + thing.out * 3.0
		var to: Vector3 = thing.at - thing.out * 3.0
		var was := _length(from, to)
		farm.smash(i, -thing.out * 6.0)
		await _frames(3)
		var now := _length(from, to)
		ways_in += 1 if thing.run != Vector3.INF and now < 7.5 and was > now + 3.0 else 0
	expect(walls == 5 and ways_in == 5, "five walls can be rammed, and each hole is a way in (%d / %d)" % [ways_in, walls])
	farm.mend()
	await _frames(3)
	if shots == "":
		player.global_position = Vector3(0, 0.1, 3)
		one.global_position = Vector3(0, 0, 36)
		one.face_way()
		one.mode = "drive"
		one.rams = 0
		one.ram_most = 1
		one.ram_rest = 0.0
		var waited := 0
		while one.rams == 0 and waited < 60 * 90:
			await physics_frame
			player.health = 100.0
			waited += 1
		var hole := one.global_position
		await _frames(60 * 8)
		expect(one.rams == 1 and one.global_position.distance_to(hole) > 4.0, "it rams one (after %d s) and backs out of it" % (waited / 60))
	# --- nothing but the driver can be harmed
	one.health = one.max_health
	var full := one.health
	one.head_struck(false, one.global_position + Vector3(0, 1.0, 0))
	var metal_share := one.hide_share(Vector3.ZERO)
	game.explode(one.global_position + one.facing() * -2.5 + Vector3.UP * 0.4, 6.0, 0.0, 400.0, "blast")
	var after_hull := one.health
	game.explode(one.chest() + Vector3(0, 0.4, 0), 6.0, 0.0, 400.0, "blast")
	expect(metal_share == 0.0 and after_hull == full and one.health < full, "only the driver can be harmed: metal %.1f, blast at the hull %.0f, at the cab %.0f" % [metal_share, full - after_hull, full - one.health])
	one.health = one.max_health
	# --- who hides in the house has its walls torn in, one after the other
	if shots == "":
		farm.mend()
		await _frames(3)
		player.global_position = Vector3(-9, 0.1, 7.5)
		one.global_position = Vector3(0, 0, 36)
		one.face_way()
		one.mode = "drive"
		one.rams = 0
		one.ram_most = 0
		one.ram = -1
		one.camped = 0.0
		var camp := 0
		var first := 0
		while one.rams < 2 and camp < 60 * 130:
			await physics_frame
			player.health = 100.0
			if player.down or not Harvester._in_house(player.global_position):
				player.global_position = Vector3(-9, 0.1, 7.5)
			camp += 1
			if one.rams == 1 and first == 0:
				first = camp
		expect(one.rams == 2, "who hides in the house loses its walls (first after %d s, second after %d s)" % [first / 60, camp / 60])
		farm.mend()
		await _frames(3)
	# --- the reel: an infected and a survivor
	one.global_position = Vector3(0, 0, 36)
	one.face_way()
	var victim: Infected = game.spawn_enemy("mauler")
	victim.set_physics_process(false)
	victim.global_position = one.global_position + one.facing() * 5.2
	await _frames(3)
	expect(not is_instance_valid(victim) or victim.dead, "the reel kills an infected")
	game.sandbox.god = false
	var downs := one.mown
	one.last_hit.clear()
	player.armor = 100.0
	player.global_position = one.global_position + one.facing() * 5.2 + Vector3.UP * 0.05
	await _frames(3)
	expect(one.mown > downs, "the reel catches the survivor, vest or not")
	game.sandbox.god = true
	# --- what it flattened
	var gone := 0
	for i in range(farm.things.size()):
		if not farm.things[i].gone:
			farm.smash(i, Vector3(4, 0, 0))
		gone += 1
	await _frames(5)
	var open := _solid_cells()
	expect(open < before, "broken things leave the way free (%d cells)" % (before - open))
	# --- shots at it
	var body := one._body()
	one.head_struck(false, one.global_position + Vector3(0, 2, 2.8))
	expect(is_equal_approx(one.hide_share(Vector3.ZERO), Harvester.METAL_SHARE), "the metal takes a fraction")
	expect(one.head_struck(true, body.head_position()) and is_equal_approx(one.hide_share(Vector3.ZERO), 1.0), "the driver's head is a head")
	var ahead := one.global_position + one.facing() * 14.0 + Vector3.UP * 2.6
	var ray := PhysicsRayQueryParameters3D.create(ahead, body.chest_position(), 4 | 8)
	var hit := one.get_world_3d().direct_space_state.intersect_ray(ray)
	expect(not hit.is_empty() and hit.collider in [one.chest_box, one.head_box], "from ahead the driver can be hit")
	if shots != "":
		await _pictures(one)
	one.receive_hit(1.0e6, Vector3.FORWARD, false)
	expect(one.dead and game.boss == null, "it dies")
	await _frames(60 * 4)
	expect(one.blown_up, "it blows up")
	if shots != "":
		await _look(one.global_position + Vector3(8, 3.5, 7), one.global_position + Vector3.UP * 1.5, "wreck")
	one.queue_free()
	await _frames(3)
	FarmWreckage.restore(game)
	await _frames(5)
	expect(_solid_cells() == before, "the farm is whole again (%d / %d cells)" % [_solid_cells(), before])
	print("HARVESTER CHECK: ", "all good" if faults.is_empty() else "%d faults: %s" % [faults.size(), faults])
	quit(0 if faults.is_empty() else 1)

func _look(from: Vector3, to: Vector3, title: String) -> void:
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.fov = 60
	eye.look_at_from_position(from, to)
	eye.current = true
	for i in range(8):
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(shots.path_join(title + ".png"))
	print("saved ", title)
	game.player.camera.current = true
	eye.queue_free()

func _pictures(one: Harvester) -> void:
	var farm_now := FarmWreckage.of(game)
	FarmWreckage.restore(game)
	for layer in game.find_children("*", "CanvasLayer", true, false):
		layer.offset = Vector2(9000, 0)
	for i in range(farm_now.things.size()):
		var thing: Dictionary = farm_now.things[i]
		if thing.kind != "wall":
			continue
		game.sandbox.set_daylight(true)
		one.set_physics_process(false)
		one.global_position = Vector3(40, 0, 40)
		var side := Vector3(thing.out.z, 0, -thing.out.x)
		await _look(thing.at + thing.out * 6.5 + side * 2.0 + Vector3.UP * 1.8, thing.at + Vector3.UP * 1.3, "wall%d_a" % i)
		one.global_position = thing.at + thing.out * 5.0
		one.yaw = atan2(thing.out.x, thing.out.z)
		one.model.rotation.y = one.yaw
		farm_now.smash(i, -thing.out * 7.0)
		await _frames(8)
		await _look(thing.at + thing.out * 4.0 + side * 8.0 + Vector3.UP * 2.6, thing.at + thing.out * 1.5 + Vector3.UP * 1.4, "wall%d_b" % i)
		one.global_position = Vector3(40, 0, 40)
		await _frames(60)
		await _look(thing.at + thing.out * 6.5 + side * 2.0 + Vector3.UP * 1.8, thing.at + Vector3.UP * 1.3, "wall%d_c" % i)
		await _look(thing.at - thing.out * 4.0 + side * 1.0 + Vector3.UP * 1.7, thing.at + Vector3.UP * 1.2, "wall%d_d" % i)
	one.set_physics_process(true)
	farm_now.mend()
	for night in [false, true]:
		game.sandbox.set_daylight(not night)
		one.global_position = Vector3(-10, 0, 33)
		one.yaw = -1.1
		one.mode = "drive"
		game.player.global_position = Vector3(20, 0.1, 22)
		await _frames(140)
		var at := one.global_position
		var f := one.facing()
		var side := Vector3(f.z, 0, -f.x)
		var tag := "night" if night else "day"
		await _look(at + f * 11 + side * 5 + Vector3.UP * 1.7, at + f * 1.5 + Vector3.UP * 1.6, tag + "_front")
		await _look(at + f * 3 - side * 11 + Vector3.UP * 2.2, at + f * 1 + Vector3.UP * 1.5, tag + "_side")
		await _look(at - f * 12 + side * 4 + Vector3.UP * 4, at + f * 4 + Vector3.UP, tag + "_back")
		one.fire_rest = 0.0
		for k in range(400):
			await physics_frame
			if one.shots > 0 and game.ordnance.get_child_count() > 0 and game.ordnance.get_child(0) is HarvesterShell:
				break
		await _frames(25)
		at = one.global_position
		for node in game.ordnance.get_children():
			if node is HarvesterShell:
				await _look(node.to + (node.to - at).normalized() * 11.0 + Vector3.UP * 4.0, node.to.lerp(at, 0.4) + Vector3.UP, tag + "_ring")
				break
