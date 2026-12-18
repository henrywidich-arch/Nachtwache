extends SceneTree
## The random events of the farm (FarmEvents), their four enemies, the harvester's lamps and
## the player's own blow.
##   powershell -ExecutionPolicy Bypass -File tools\godot_bg.ps1 " --fixed-fps 60 -s res://tools/farm_events_check.gd"
##   with pictures: -Render "... -- --shots=<folder> [--only=heli,barn,...]"

var game: Node3D
var faults: Array[String] = []
var shots := ""
var only: PackedStringArray = []

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	_watch.call_deferred()
	_run.call_deferred()

## Nothing here may hang for good.
func _watch() -> void:
	await create_timer(700.0, true, false, true).timeout
	print("TIMEOUT")
	quit(2)

func _expect(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAULT ") + what)
	if not ok:
		faults.append(what)

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _wants(part: String) -> bool:
	return only.is_empty() or part in only

func _look(from: Vector3, to: Vector3, title: String, wait: int = 6) -> void:
	if shots == "":
		return
	for layer in game.find_children("*", "CanvasLayer", true, false):
		layer.offset = Vector2(9000, 0)
	var eye := Camera3D.new()
	eye.fov = 62.0
	game.add_child(eye)
	eye.look_at_from_position(from, to)
	eye.current = true
	for i in range(wait):
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(shots.path_join(title + ".png"))
	print("saved ", title)
	game.player.camera.current = true
	eye.queue_free()

## A place round `at` under the open sky from which it can be seen, on the side of `toward`.
func _view(at: Vector3, toward: Vector3, far: float, high: float) -> Vector3:
	var space := game.get_world_3d().direct_space_state
	for turn: float in [0.0, 0.3, -0.3, 0.6, -0.6, 0.9, -0.9, 1.3, -1.3, 1.8, -1.8, 2.4, -2.4, 3.1]:
		var spot := at + toward.rotated(Vector3.UP, turn) * far + Vector3.UP * high
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(spot, spot + Vector3.UP * 30.0, 1)).is_empty():
			continue
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(spot, at + Vector3.UP * 3.2 + toward.rotated(Vector3.UP, turn) * 3.5, 1)).is_empty():
			return spot
	return at + toward * far + Vector3.UP * high

func _alive(kind: String) -> Array:
	return get_nodes_in_group("infected").filter(func(e: Node) -> bool: return (e as Infected).kind == kind and not (e as Infected).dead)

func _wipe() -> void:
	for node in game.enemies.get_children():
		if node is Infected and not (node as Infected).dead:
			(node as Infected)._retire()
		node.queue_free()
	game.alive_count = 0
	game.spawn_queue.clear()
	await _frames(3)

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
	var events: FarmEvents = game.farm_events
	_expect(events.on_farm(), "the events know the farm")
	if _wants("enemies"):
		await _enemies()
	if "portraits" in only:
		await _portraits()
	if _wants("heli"):
		await _heli(events)
	if _wants("barn"):
		await _barn(events)
	if _wants("coming"):
		await _coming(events)
	if _wants("draw"):
		_draw(events)
	if _wants("lamps"):
		await _lamps()
	if _wants("blow"):
		await _blow()
	print("FARM EVENTS: %d faults" % faults.size())
	for fault in faults:
		print("  - ", fault)
	quit(1 if not faults.is_empty() else 0)

## Many hits bend the back only for a moment: they must never add up.
func _under_fire(one: Infected, kind: String) -> void:
	var beast := one.model as BeastVisual
	var bones := beast.skeleton
	var worst := 0.0
	for i in range(900):
		one.health = one.max_health
		if i % 4 == 0:
			one.receive_hit(1.0, Vector3.BACK if i % 8 == 0 else Vector3.RIGHT)
		await physics_frame
		for bone in beast.spine_bones:
			var off := bones.get_bone_pose_rotation(bone).angle_to(bones.get_bone_rest(bone).basis.get_rotation_quaternion())
			worst = maxf(worst, off)
		if shots != "" and i == 600:
			var side := one.model.global_basis.x.normalized() * 4.6
			await _look(one.global_position + side + Vector3.UP * 1.5, one.global_position + Vector3.UP, "fire_" + kind)
	print("%s under fire: the back at most %.0f degrees from its rest" % [kind, rad_to_deg(worst)])
	_expect(worst < deg_to_rad(35.0), kind + " keeps its shape under fire")

func _enemies() -> void:
	var player: Survivor = game.player
	game.wave = 5
	for kind: String in ["fire_zombie", "bear", "bio_beast", "bio_brute", "shambler"]:
		player.global_position = Vector3(-4, 0.1, 22)
		player.health = 100.0
		game.sandbox.god = false
		var one: Infected = game.spawn_enemy(kind, "", Vector3(-4, 0, 34))
		var hurt := 0.0
		var top := 0.0
		var seen := {}
		var took := -1
		for i in range(1500):
			await physics_frame
			top = maxf(top, Vector2(one.velocity.x, one.velocity.z).length())
			seen[one.model.player.current_animation] = int(seen.get(one.model.player.current_animation, 0)) + 1
			if player.health < 100.0:
				hurt += 100.0 - player.health
				player.health = 100.0
				player.armor = 0.0
				if took < 0:
					took = i
			player.global_position = Vector3(-4, player.global_position.y, 22)
			if hurt > 60.0:
				break
		game.sandbox.god = true
		print("%s: hp %.0f, top speed %.1f, first hit after %.1f s, harm %.0f, clips %s" % [kind, one.max_health, top, took / 60.0, hurt, seen])
		_expect(hurt > 0.0, kind + " reaches the player and hurts him")
		if kind == "fire_zombie":
			_expect(one.flames != null and one.flames.emitting, "the fire zombie burns")
			one.ignite(5.0)
			_expect(one.burn_left <= 0.0, "fire does it nothing")
		if not one.flanks_hit.is_empty():
			# A shot from the side into the haunches hits it, and is none in the head.
			var chest: Vector3 = one.flanks_hit[1].global_position
			var side := one.model.global_basis.x.normalized()
			var hit := game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(chest + side * 4.0, chest - side * 2.0, 1 | 4 | 8)) as Dictionary
			_expect(not hit.is_empty() and hit.collider.has_meta("infected"), kind + " can be hit in its haunches")
			_expect(not one.head_struck(true, chest), kind + ": the haunches are not the head")
			_expect(one.head_struck(true, one.head_box.global_position), kind + ": the head is")
		if one.model is BeastVisual:
			await _under_fire(one, kind)
		var before := one.global_position
		one.receive_hit(99999.0, Vector3.BACK)
		await _frames(150)
		_expect(one.dead and before.distance_to(one.global_position) < 6.0, kind + " dies")
		await _wipe()
	if shots != "":
		await _portraits()

func _portraits() -> void:
	game.player.global_position = Vector3(30, 0.1, 30)
	for light in [true, false]:
		game.sandbox.set_daylight(light)
		var tag := "day" if light else "night"
		for kind: String in ["fire_zombie", "bear", "bio_beast", "bio_brute"]:
			var one: Infected = game.spawn_enemy(kind, "", Vector3(-9, 0, 30))
			await _frames(40)
			one.set_physics_process(false)
			for pose: Array in [["run", 1.5], ["swing", 1.2]]:
				if pose[0] == "run":
					for i in range(50):
						one.model.animate(1.0 / 60.0, float(one.spec.speed))
				else:
					one.model.attack(float(one.spec.attack_time), float(one.spec.strike_at), one.model.pick_attack())
					for i in range(int(float(one.spec.strike_at) * 60.0)):
						one.model.animate(1.0 / 60.0, 0.0)
				one.set_physics_process(true)
				await _frames(1)
				one.set_physics_process(false)
				var gaze: Vector3 = -one.model.global_basis.z if one.model is BeastVisual else one.model.global_basis.z
				gaze = (one.model.head_position() - one.global_position) if kind != "bio_brute" and kind != "fire_zombie" else gaze
				gaze.y = 0.0
				gaze = gaze.normalized() * (-1.0 if not one.model is BeastVisual else 1.0)
				var far := 3.4 if kind == "fire_zombie" else 4.6
				await _look(one.global_position + gaze.rotated(Vector3.UP, 0.7) * far + Vector3.UP * 1.5, one.global_position + Vector3.UP, "%s_%s_%s" % [tag, kind, pose[0]])
			await _wipe()

func _heli(events: FarmEvents) -> void:
	game.player.global_position = Vector3(0, 0.1, 18)
	game.sandbox.set_daylight(false)
	# There is room for it wherever the player may stand.
	var none := 0
	for at: Vector3 in [Vector3(0, 0, 18), Vector3(20, 0, 20), Vector3(-25, 0, 0), Vector3(29, 0, -20), Vector3(0, 0, -20), Vector3(0, 0, 0), Vector3(-16, 0, 31)]:
		game.player.global_position = at
		for i in range(4):
			if events._crash_site().is_empty():
				none += 1
	_expect(none == 0, "the helicopter finds room in the yard (%d of 28 without)" % none)
	game.player.global_position = Vector3(0, 0.1, 18)
	var before := _grid_state()
	_expect(events.begin("heli"), "the crash begins")
	var site: Vector3 = events.crash.at
	var yaw: float = events.crash.yaw
	print("site ", site, " yaw ", yaw)
	var front := Vector3(-sin(yaw), 0, -cos(yaw))
	var side := Vector3(front.z, 0, -front.x)
	var stand := _view(site, side, 15.0, 3.0)
	for at in [2.6, 4.4, 5.6]:
		while events.crash_clock >= 0.0 and events.crash_clock < at:
			await physics_frame
		await _look(stand + Vector3.UP, events.heli.global_position, "heli_fall_%d" % int(at * 10))
	while events.crash_clock >= 0.0:
		await physics_frame
	await _frames(20)
	await _look(stand, site + Vector3.UP, "heli_down")
	await _frames(1100)
	await _look(stand, site + Vector3.UP, "heli_side_night")
	await _look(_view(site, front, 13.0, 2.5), site + Vector3.UP, "heli_front_night")
	await _look(_view(site, -front, 18.0, 5.0), site, "heli_back_night")
	game.sandbox.set_daylight(true)
	await _frames(10)
	await _look(_view(site, -front, 18.0, 6.0), site - front * 2.0, "heli_back_day")
	await _look(_view(site, front, 13.0, 3.0), site + Vector3.UP, "heli_front_day")
	game.sandbox.set_daylight(false)
	_expect(events.embers.size() == 4, "burning ones have four places to come from")
	var loot: Array = game.pickups.get_children().map(func(c: Node) -> String: return str(c.get_meta("kind")))
	_expect("supply" in loot and GrenadeFinds.KIND in loot and "vest+" in loot, "loot lies by the wreck: %s" % [loot])
	_expect(_alive("fire_zombie").size() >= 3, "fire zombies come out of the fire (%d)" % _alive("fire_zombie").size())
	_expect(events.scalds(events.patches[0].at), "its fire scalds")
	_expect(not events.busy(), "the crash comes to an end")
	var way: PackedVector3Array = game.cabin.path_between(site + side * 9.0, site - side * 9.0)
	var through := false
	for point in way:
		if absf((point - site).dot(side)) < 1.3 and absf((point - site).dot(front)) < 4.5:
			through = true
	_expect(way.size() > 1 and not through, "nobody walks through the wreck")
	await _wipe()
	events.clear()
	_expect(_grid_state() == before, "a new night finds the old ways again")

func _grid_state() -> int:
	var grid: AStarGrid2D = game.cabin.navigation[0]
	var total := 0
	for x in range(-80, 80):
		for z in range(-80, 100):
			var cell := Vector2i(x, z)
			total += 1000 if grid.is_point_solid(cell) else int(grid.get_point_weight_scale(cell) * 10.0)
	return total

func _barn(events: FarmEvents) -> void:
	game.sandbox.set_daylight(false)
	game.player.global_position = Vector3(8, 0.1, -2)
	_expect(events.begin("barn"), "lightning strikes the barn")
	await _look(Vector3(19, 2.0, 4), Vector3(29, 10, -18), "barn_bolt", 3)
	await _frames(1200)
	await _look(Vector3(19, 2.0, 4), Vector3(29, 5, -18), "barn_night")
	await _look(Vector3(40, 3.0, -2), Vector3(31, 4, -18), "barn_night_east")
	await _look(Vector3(29, 1.7, -13.5), Vector3(29, 2.5, -24), "barn_inside")
	game.sandbox.set_daylight(true)
	await _frames(10)
	await _look(Vector3(19, 4.0, 4), Vector3(29, 5, -18), "barn_day")
	game.sandbox.set_daylight(false)
	_expect(_alive("fire_zombie").size() >= 3, "fire zombies come from the barn (%d)" % _alive("fire_zombie").size())
	for spot in events.embers:
		_expect(spot.distance_to(Vector3(29, 0, -20)) < 20.0, "a place by the barn: %s" % spot)
	_expect(not events.begin("barn"), "the barn burns only once")
	await _wipe()
	events.clear()

func _coming(events: FarmEvents) -> void:
	game.player.global_position = Vector3(0, 0.1, 18)
	for event: Array in [["bear", ["bear"]], ["bio", ["bio_beast", "bio_brute"]], ["horde", ["shambler"]]]:
		_expect(events.begin(str(event[0])), "the event %s begins" % event[0])
		await _frames(900)
		for kind: String in event[1]:
			var there := _alive(kind)
			_expect(not there.is_empty(), "%s: %d of %s" % [event[0], there.size(), kind])
			var nearest := 999.0
			for one: Infected in there:
				nearest = minf(nearest, one.global_position.distance_to(game.player.global_position))
			print("   nearest after 15 s: %.0f m" % nearest)
		if str(event[0]) == "horde":
			await _frames(1500)
			var near := 0
			for one: Infected in _alive("shambler"):
				if one.global_position.distance_to(game.player.global_position) < 25.0:
					near += 1
			print("   within 25 m after 40 s: %d" % near)
			var some: Infected = _alive("shambler")[0]
			await _look(_view(some.global_position, (game.player.global_position - some.global_position).normalized(), 7.0, 1.8), some.global_position + Vector3.UP, "horde_night")
		await _wipe()
	events.clear()

## How often what comes, drawn for many nights of eight rounds.
func _draw(events: FarmEvents) -> void:
	game.check_mode = false
	game.sandbox.on = false
	game.mode = "story"
	var count := {}
	var nights := 3000
	var total := 0
	for night in range(nights):
		events.clear()
		for number in range(1, game.ROUNDS.size() + 1):
			events.round_begins(number, number in [3, 5, 7])
			if events.waiting != "":
				var event := events.waiting
				events.waiting = ""
				events.happened[event] = number
				count[event] = int(count.get(event, 0)) + 1
				total += 1
				if number >= game.ROUNDS.size() or number < int(FarmEvents.EVENTS[event].from):
					faults.append("%s in round %d" % [event, number])
	print("events a night: %.2f" % (float(total) / nights))
	for event in count:
		print("   %s in %d %% of the nights" % [event, int(round(100.0 * count[event] / nights))])
	_expect(total > nights, "a night brings more than one event on average")
	events.clear()
	game.check_mode = true
	game.sandbox.on = true
	game.mode = "endless"

func _lamps() -> void:
	game.player.global_position = Vector3(0, 0.1, 18)
	var one: Harvester = game.spawn_enemy("harvester")
	await _frames(30)
	one.set_physics_process(false)
	var body: HarvesterVisual = one.model
	for i in range(2):
		var lamp := body.lamp_position(i)
		var ahead := one.facing()
		_expect(one.lamp_boxes[i].global_position.distance_to(lamp) < 0.3, "lamp %d has its hit box where it is" % i)
		var hit := game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(lamp + ahead * 8.0, lamp - ahead, 1 | 4 | 8)) as Dictionary
		_expect(not hit.is_empty() and (hit.position as Vector3).distance_to(lamp) < 0.3, "a bullet from the front reaches lamp %d (%.2f m)" % [i, 9.0 if hit.is_empty() else (hit.position as Vector3).distance_to(lamp)])
		if hit.is_empty():
			continue
		one.head_struck(true, hit.position)
		one.hide_share(hit.position)
		_expect(bool(body.lamp_dead[i]), "lamp %d goes out when it is shot" % i)
		await _look(one.global_position + ahead * 9.0 + Vector3.UP * 2.0, one.global_position + Vector3.UP * 1.8, "lamps_%d" % i)
	await _wipe()

func _blow() -> void:
	var player: Survivor = game.player
	player.global_position = Vector3(0, 0.1, 18)
	var one: Infected = game.spawn_enemy("mauler", "", player.global_position - player.global_basis.z * 1.2)
	one.set_physics_process(false)
	var had := one.health
	player.melee()
	await _frames(40)
	_expect(one.health < had, "the blow lands")
	for kind in ["push_swing", "push_hit", "push_male", "push_female", "fire_zombie", "bear_roar", "bear_growl", "bear_attack", "bear_death", "bio_screech", "bio_growl", "bio_death", "heli_fail", "heli_crash", "lightning_strike", "lamp_break"]:
		_expect(bool(game.sounds.recorded.get(kind, false)), "a recording for " + kind)
	for cue in ["event_heli", "event_heli_down", "event_barn", "event_bear", "event_horde", "event_bio"]:
		var line: Dictionary = Radio.pick(cue)
		_expect(not line.is_empty() and str(line.sound) != "", "Coleman has a recording for " + cue)
	await _wipe()
