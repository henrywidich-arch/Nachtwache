extends Node
## Run with Godot --headless --path <project> -- --smoke-test.
var failures := 0
var checks := 0
## Cues the hooks of the voices name that the tables do not hold yet (see _standins).
var unwritten: Array[String] = []

func expect(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)
		print("FAIL: " + description)

func frames(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func face(game: Node3D, pos: Vector3, yaw: float) -> void:
	game.player.position = pos
	game.player.velocity = Vector3.ZERO
	game.player.rotation = Vector3(0, yaw, 0)
	game.player.camera.rotation = Vector3.ZERO

## Stands beside a task's item and looks at it: since v0.68 [E] works on what is aimed at
## (interaction_focus.gd), not on what is merely near.
func aim_item(game: Node3D, task: Dictionary, index: int, offset: Vector3) -> void:
	var prop: Node3D = null
	# (From the given side first; where a wall is in the way, from the other sides.)
	for turn in range(4):
		# (Dropped from a little above, so that it stands on the ground where the ground is.)
		game.player.position = (task.items[index].pos as Vector3) + offset.rotated(Vector3.UP, turn * PI * 0.5) + Vector3(0, 0.5, 0)
		game.player.velocity = Vector3.ZERO
		await frames(12)
		# (A prop is put up once somebody comes near it.)
		game.mission.update(0.05)
		prop = game.mission.props.get("%d:%d" % [int(task.id), index])
		if prop == null:
			return
		game.player.camera.look_at(preload("res://scripts/interaction_focus.gd").bounds(prop).get_center())
		if game.aims_at_object(prop):
			return

## [E] in mission two as the player presses it since v0.68: looking at the nearest thing of
## the area's task (an item, a switch, the fuse box or the terminal), else at the device the
## stage wants used, then using it.
func _use_hive(game: Node3D) -> bool:
	_aim_hive(game)
	return game.hive.use()

## Looks at what [E] in mission two would be for (see _use_hive); the bot does it too.
## (v0.95) Whether an undone switch or thing of the running area's objective is within reach.
func _task_near(hive: HiveDirector, here: Vector3) -> bool:
	if hive.run == null or hive.run.task.is_empty():
		return false
	for list: String in ["items", "places"]:
		for item: Dictionary in hive.run.task.get(list, []):
			if not bool(item.get("taken", item.get("done", false))) and here.distance_to(item.pos) < 2.4:
				return true
	return false

func _aim_hive(game: Node3D) -> void:
	var hive: HiveDirector = game.hive
	var run: HiveAreaRun = hive.run
	var eye: Camera3D = game.player.camera
	var here: Vector3 = game.player.global_position
	var target: Node3D = null
	var best := INF
	if not run.task.is_empty():
		for list: String in ["items", "places"]:
			for item: Dictionary in run.task.get(list, []):
				if bool(item.get("taken", item.get("done", false))) or not is_instance_valid(item.get("node")):
					continue
				var gap: float = here.distance_to(item.pos)
				if gap < best and gap < HiveAreaRun.PICK_REACH:
					best = gap
					target = item.node
		if target == null and run.props != null:
			for device: Dictionary in [run.props.fuse_box, run.props.screen]:
				if not device.is_empty() and is_instance_valid(device.get("node")) and here.distance_to((device.node as Node3D).global_position) < 2.6:
					target = device.node
	if target == null:
		target = hive.map.interaction_devices.get(hive.use_key)
	if target != null:
		eye.look_at(preload("res://scripts/interaction_focus.gd").bounds(target).get_center())

## A place to stand in front of a station: one metre from it, towards `room`.
func beside(game: Node3D, kind: String, room: Vector3, index: int = 0) -> Vector3:
	var found := 0
	for station in game.cabin.stations:
		if station.kind == kind:
			if found == index:
				var pos: Vector3 = station.pos
				return pos + pos.direction_to(Vector3(room.x, pos.y, room.z)) + Vector3(0, 0.05, 0)
			found += 1
	return Vector3.ZERO

func run(game: Node3D) -> void:
	# The operators stay out of the older checks, which count what a round brings; the block
	# that is about them lets them in.
	game.operators_enabled = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	game.set_process(false)
	# The rule checks below count exact kills and damage, so they run without the squad -
	# and against the health in Infected.TYPES, without what a level adds to it. (The checks
	# of that toughness switch it on for themselves, see _toughness.)
	game.team_enabled = false
	game.brood_on = false
	# (The new voice cues are written later: stand-ins keep the hooks working while they are missing.)
	_standins()
	# --only=threats runs one of the later blocks on its own (handy while working on it);
	# --only=operators,sandbox runs several, one after the other.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			for block in arg.trim_prefix("--only=").split(","):
				print("BLOCK " + block)
				await call("_" + block, game)
			game.sounds.stop_all()
			await wait(0.2)
			print("INTEGRATION_RESULT: %d checks, %d failures (only %s)" % [checks, failures, arg.trim_prefix("--only=")])
			get_tree().call_deferred("quit", 0 if failures == 0 else 1)
			return
	await _coop_controls(game)
	await _coop_hive(game)
	await _feedback(game)
	var cabin: CabinMap = game.cabin
	expect(game.state == "menu", "Project opens on the menu")
	var spots: Dictionary = cabin.points
	var lift := Vector3(0, 0.1, 0)
	var kinds := {}
	for station in cabin.stations:
		kinds[station.kind] = int(kinds.get(station.kind, 0)) + 1
	expect(cabin.stations.size() == 7 and kinds.get("shop") == 1 and kinds.get("upgrade") == 1 and kinds.get("ammo") == 3 and kinds.get("health") == 2 and cabin.level_of(cabin.stations[6].pos) == 1, "Supply stations in the house and the outbuildings, a workbench and a weapon shop exist")
	# --- navigation
	var rooms := ["hall", "lounge", "kitchen", "dining", "supply", "stair_hall", "gallery", "upper_landing", "upper_west", "upper_east", "upper_northwest", "upper_northeast", "balcony", "barn", "garage", "guest_cabin", "shed"]
	for point in cabin.spawn_points:
		var path: PackedVector3Array = cabin.path_between(point, spots.hall)
		expect(path.size() > 2 and path[path.size() - 1].distance_to(spots.hall) < 0.4, "Spawn has a complete path into the house: " + str(point))
	for room in rooms:
		var target: Vector3 = spots[room]
		var path: PackedVector3Array = cabin.path_between(cabin.spawn_points[0], target)
		# A named place may sit next to furniture: the way ends on the nearest free spot.
		expect(path.size() > 2 and path[path.size() - 1].distance_to(target) < 0.8, "The infected can reach the " + room)
	var highest := 0.0
	for step in cabin.path_between(spots.hall, spots.upper_west):
		highest = maxf(highest, step.y)
	expect(absf(highest - CabinMap.STOREY) < 0.1 and cabin.level_of(spots.upper_west) == 1 and cabin.level_of(spots.hall) == 0, "The way to the upper floor leads over a staircase")
	expect(cabin.is_toxic(spots.gas) and not cabin.is_toxic(spots.yard_south) and not cabin.is_toxic(spots.barn) and not cabin.is_toxic(Vector3.ZERO), "Gas lies beyond the fence; the yard and the house are safe")
	# --- the infected come from the side of the yard where the survivor is
	game.player.position = (spots.barn as Vector3) + lift
	var gaps: Array = []
	for point in cabin.spawn_points:
		gaps.append(point.distance_to(spots.barn))
	gaps.sort()
	var near_only := true
	var repeated := false
	for i in range(30):
		var pick: int = game._pick_spawn()
		near_only = near_only and cabin.spawn_points[pick].distance_to(spots.barn) <= float(gaps[6]) + 0.01
		repeated = repeated or pick == game.last_spawn
		game.last_spawn = pick
	expect(near_only and not repeated, "The infected arrive through the nearer gaps in the fence, never twice through the same one")
	# --- movement
	game.start_run()
	await frames(12)
	expect(game.player.is_on_floor(), "Player stands on the floor")
	expect(game.player.health == 100 and game.player.ammo == 30, "Fresh match restores health and weapon")
	var start_z: float = game.player.position.z
	Input.action_press("move_forward")
	await frames(24)
	Input.action_release("move_forward")
	expect(game.player.position.z > start_z + 0.8, "WASD input drives the physical player controller")
	await frames(10)
	Input.action_press("jump")
	await frames(2)
	Input.action_release("jump")
	await frames(8)
	expect(game.player.position.y > 0.3, "Jump lifts the player off the floor")
	await frames(35)
	# --- every infected model is rigged and animated
	game.begin_wave()
	var expected_bones := {"mauler_hazmat": 25, "mauler_female": 68, "striker": 68, "crusher": 28, "charger": 19, "normalzombie": 22, "normalzombie2": 22, "zombiehelm": 22, "leech": 22, "zombie_soldier": 22, "hive_office": 22, "hive_office2": 22, "hive_lab2": 22}
	var owners := {"mauler_hazmat": "mauler", "mauler_female": "mauler", "striker": "striker", "crusher": "crusher", "charger": "charger", "normalzombie": "mauler", "normalzombie2": "mauler", "zombiehelm": "mauler", "leech": "leech", "zombie_soldier": "mauler", "hive_office": "mauler", "hive_office2": "mauler", "hive_lab2": "mauler"}
	for visual in expected_bones:
		var specimen: Infected = game.spawn_enemy(owners[visual], visual)
		specimen.set_physics_process(false)
		var model: InfectedVisual = specimen.model
		var rig: Dictionary = model.rig
		expect(model.skeleton.get_bone_count() == expected_bones[visual] and rig.arms.size() == 2 and rig.legs.size() == 2 and rig.spine.size() >= 2, "%s has a skeleton with detected spine, arms and legs" % visual)
		var thigh: int = rig.legs[0].thigh.index
		model.animate(0.3, 3.0)
		var before := model.skeleton.get_bone_pose_rotation(thigh)
		model.animate(0.17, 3.0)
		expect(before.angle_to(model.skeleton.get_bone_pose_rotation(thigh)) > 0.05, "%s run cycle moves real skeleton bones" % visual)
		var library: AnimationLibrary = InfectedVisual.libraries[visual]
		var wanted_clips := ["mutant_walk", "slam", "leap", "mutant_death"] if visual == "crusher" else ["run", "stumble", "death_back", "death_from_left", "kick", "swipe_left"]
		var complete := true
		for clip in wanted_clips:
			complete = complete and library.has_animation(clip)
		expect(complete and library.get_animation_list().size() >= 9, "%s carries the retargeted Mixamo clips, mirrored variants included" % visual)
		# Feet stay near the ground through the whole run cycle.
		var lowest := INF
		for step in range(12):
			model.animate(0.07, 3.0)
			for leg in rig.legs:
				lowest = minf(lowest, model.skeleton.get_bone_global_pose(leg.foot.index).origin.y)
		var rest_foot: float = model.skeleton.get_bone_global_rest(rig.legs[0].foot.index).origin.y
		expect(absf(lowest - rest_foot) < 0.08, "%s keeps its feet on the ground while running" % visual)
		specimen.queue_free()
	game.alive_count = 0
	game.boss = null
	await frames(2)
	expect(game.sounds.recorded["shot"] and game.sounds.recorded["badger"] and game.sounds.recorded["growl"] and game.sounds.recorded["rain"] and (game.sounds.clips["growl"] as Array).size() == 3, "Recorded sound effects are loaded, with variants")
	var fresh := true
	for sound in ["shotgun", "autoshotgun", "shotgun_pump", "shell_in", "dog_growl", "dog_bite", "dog_death", "gore_burst", "headpop", "bodyfall", "striker_attack", "crusher_death", "bot_hurt_male", "bot_hurt_female"]:
		fresh = fresh and bool(game.sounds.recorded.get(sound, false))
	expect(fresh, "The recordings for the shotgun, the hound, the squad and the gore are loaded")
	# --- hit reactions: flinch, stumble with knock-back, falling
	face(game, Vector3(0, 0.05, 1.0), PI)
	var lurker: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	lurker.position = Vector3(0, 0.05, 19.0)
	lurker.lurk_left = 30.0
	await wait(1.0)
	expect(not lurker.alert and lurker.position.z > 17.9 and lurker.position.z < 18.9, "A distant Mauler shambles slowly until it notices the survivor")
	lurker.receive_hit(1.0, Vector3.BACK)
	expect(lurker.alert, "A shot wakes a shambling Mauler")
	lurker.position = Vector3(0, 0.05, 7.0)
	# Moved by hand, so its old route is void.
	lurker.repath_left = 0.0
	await wait(0.6)
	var stumble_from: float = lurker.position.z
	expect(stumble_from < 6.6 and lurker.model.gait == str(lurker.model.moves.run), "An alert Mauler runs at the survivor")
	lurker.receive_hit(lurker.max_health * 0.5, Vector3.BACK)
	expect(lurker.held_left > 0.5 and lurker.model.state == "stagger" and lurker.model.flinch > 0.5, "Concentrated fire makes a Mauler stumble")
	await wait(0.8)
	expect(lurker.position.z > stumble_from + 0.2, "The stumble really knocks the body backwards")
	lurker.cooldown = 0.0
	lurker.attack_clock = 0.1
	lurker._stagger(false)
	expect(lurker.attack_clock < 0.0, "A stagger breaks off an attack")
	var lurker_model: InfectedVisual = lurker.model
	lurker.receive_hit(9999, Vector3.BACK)
	await wait(1.9)
	expect(lurker_model.dying and lurker_model.head_position().y < 0.75, "A killed Mauler falls and stays on the ground")
	# --- far from the fight the infected hurry
	var straggler: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	straggler.position = Vector3(0, 0.05, 44.0)
	straggler.receive_hit(1.0, Vector3.BACK)
	await wait(1.6)
	var hurried: float = straggler.get_real_velocity().length()
	straggler.position = Vector3(0, 0.05, 8.0)
	straggler.repath_left = 0.0
	await wait(0.6)
	# (A quick one - v0.88 gaits - is held at HURRY_TOP: it cannot gain the full half.)
	expect(hurried > minf(straggler.speed * 1.5, Infected.HURRY_TOP * 0.95) and straggler.get_real_velocity().length() < straggler.speed * 1.15, "An infected far from its prey hurries and slows to its own pace when it gets close")
	straggler.receive_hit(9999, Vector3.BACK)
	game.kills = 0
	game.credits = 120
	game.score = 0
	# --- shooting
	face(game, Vector3(0, 0.05, 1.0), PI)
	var enemy: Infected = game.spawn_enemy("mauler")
	enemy.set_physics_process(false)
	enemy.position = Vector3(0, 0.05, 4.0)
	await frames(3)
	game.player.shoot()
	expect(is_equal_approx(enemy.health, enemy.max_health - 28.0 * 2.7), "Real camera raycast scores a headshot with the head multiplier")
	await frames(10)
	game.player.shoot()
	expect(enemy.dead and game.kills == 1, "A second headshot kills the Mauler")
	expect(game.player.ammo == 28 and game.credits == 145 and game.score == 150, "Shots consume ammo; the kill awards supplies and score with headshot bonus")
	game.player.start_reload()
	await wait(1.9)
	expect(game.player.ammo == 30 and game.player.reserve == 178, "Reload transfers exactly the missing rounds from reserve")
	# --- walls and windows
	var blocked: Infected = game.spawn_enemy("mauler")
	blocked.set_physics_process(false)
	blocked.position = (spots.wall_out as Vector3) + Vector3(0, 0.05, 0)
	face(game, (spots.wall_in as Vector3) + Vector3(0, 0.05, 0), PI)
	await frames(3)
	game.player.shoot()
	expect(blocked.health == blocked.max_health, "The house wall blocks rifle fire")
	var health_before: float = game.player.health
	blocked.cooldown = 0
	for i in range(8):
		blocked._physics_process(0.1)
	expect(game.player.health == health_before and blocked.attack_clock < 0.0, "The house wall blocks melee attacks")
	blocked.position = (spots.window_out as Vector3) + Vector3(0, 0.05, 0)
	face(game, (spots.window_in as Vector3) + Vector3(0, 0.05, 0), PI / 2)
	await frames(12)
	game.player.shoot()
	expect(blocked.health < blocked.max_health, "Shots pass through a window opening")
	Input.action_press("move_forward")
	await frames(50)
	Input.action_release("move_forward")
	expect(game.player.position.x > -CabinMap.HX + 0.3 and game.player.position.x < float(spots.window_in.x) - 0.3, "The window sill keeps the player inside")
	blocked.receive_hit(9999, Vector3.FORWARD)
	# --- melee with a wind-up
	face(game, Vector3(0, 0.05, 3.0), PI)
	var mauler: Infected = game.spawn_enemy("mauler")
	mauler.set_physics_process(false)
	mauler.position = Vector3(0, 0.05, 3.9)
	await frames(3)
	health_before = game.player.health
	mauler.cooldown = 0
	mauler._physics_process(0.016)
	expect(mauler.attack_clock >= 0.0 and game.player.health == health_before, "A Mauler winds up before its claws land")
	for i in range(5):
		mauler._physics_process(0.1)
	expect(game.player.health == health_before - 9.0, "The Mauler's strike inflicts real melee damage")
	mauler.receive_hit(9999, Vector3.FORWARD)
	# --- Charger
	game.player.health = 100
	face(game, Vector3(0, 0.05, 1.0), PI)
	var charger: Infected = game.spawn_enemy("charger")
	charger.position = Vector3(0, 0.05, 3.0)
	var alive_before: int = game.alive_count
	var kills_before: int = game.kills
	await wait(1.0)
	expect(not is_instance_valid(charger) and game.player.health < 100 and game.alive_count == alive_before - 1 and game.kills == kills_before, "A Charger that reaches the player detonates and hurts; nobody is credited")
	expect(game.hud.splatter_left > 0.0 and game.fx.decals.size() >= 12, "A Charger bursting nearby covers the room and the screen in blood")
	game.player.health = 100
	face(game, Vector3(0, 0.05, -5.0), PI)
	var bomb: Infected = game.spawn_enemy("charger")
	bomb.set_physics_process(false)
	bomb.position = Vector3(0, 0.05, 4.5)
	var bystander: Infected = game.spawn_enemy("mauler")
	bystander.set_physics_process(false)
	bystander.position = Vector3(1.4, 0.05, 4.5)
	await frames(3)
	bomb.receive_hit(9999, Vector3.BACK)
	expect(bomb.dead and is_instance_valid(bomb), "A shot Charger swells for a moment before it bursts")
	await wait(0.5)
	expect(not is_instance_valid(bomb) and bystander.health < bystander.max_health and game.player.health == 100, "A shot Charger explodes, tears into infected nearby and spares a distant player")
	if not bystander.dead:
		bystander.receive_hit(9999, Vector3.FORWARD)
	# --- Striker
	face(game, Vector3(0, 0.05, 3.0), PI)
	var striker: Infected = game.spawn_enemy("striker", "striker")
	striker.set_physics_process(false)
	striker.position = Vector3(0, 0.05, 4.6)
	await frames(3)
	striker.receive_hit(striker.max_health * 0.6, Vector3.BACK)
	expect(game.fx.growths.size() == 1 and not striker.dead, "A wounded Striker sheds one explosive growth")
	striker.receive_hit(9999, Vector3.BACK)
	expect(game.fx.growths.size() == 4, "A killed Striker drops three more growths")
	game.player.health = 100
	# (Counted in steps of the game, as the fuses are: a busy machine must not decide this.)
	await frames(216)
	expect(game.fx.growths.is_empty() and game.player.health < 100, "The growths burst after a short fuse and injure a player who stays close")
	# --- Crusher
	game.player.health = 100
	face(game, Vector3(0, 0.05, 3.0), PI)
	# One that comes before the last round is not yet fully grown.
	var early_round: int = game.wave
	game.wave = 6
	var young: Infected = game.spawn_enemy("crusher")
	young.set_physics_process(false)
	game.wave = game.ROUNDS.size()
	var crusher: Infected = game.spawn_enemy("crusher")
	game.wave = early_round
	crusher.set_physics_process(false)
	crusher.position = Vector3(0, 0.05, 5.2)
	expect(game.boss == crusher and crusher.max_health >= 2000 and young.max_health < crusher.max_health * 0.6 and int(game.ROUNDS[5].get("crusher", 0)) == 1, "The Crusher is tracked as the boss with a deep health pool; an early one is weaker")
	young._retire()
	young.queue_free()
	game.alive_count -= 1
	expect(crusher.is_headshot(crusher.global_position + Vector3(0, 2.3, 0)) and not crusher.is_headshot(crusher.global_position + Vector3(0, 1.7, 0)), "The Crusher's head sits above a normal survivor")
	crusher.set_physics_process(true)
	await frames(6)
	expect(crusher.head_box.global_position.y > 2.1, "The Crusher's head hit zone follows its skull above the body capsule")
	crusher.set_physics_process(false)
	face(game, Vector3(0, 0.05, 3.0), PI)
	game.player.camera.look_at(crusher.head_box.global_position)
	var crusher_health: float = crusher.health
	await frames(8)
	game.player.shoot()
	expect(is_equal_approx(crusher.health, crusher_health - 28.0 * 2.7 * float(Infected.TYPES.crusher.head_factor)), "A shot at the Crusher's head counts as a headshot with the weapon's own factor")
	# (A hit at a time, with a breath between: it bears no more of one, see Infected.BULK_HIT.)
	for i in range(6):
		crusher.receive_hit(crusher.max_health * 0.1, Vector3.BACK)
		crusher.breathe(Infected.BULK_TIME * 4.0)
	expect(crusher.enraged and not crusher.dead, "A Crusher that has lost half its health goes berserk")
	crusher.receive_hit(99999, Vector3.BACK)
	expect(crusher.dead and game.boss == null and game.fx.clouds.size() == 1, "A dead Crusher leaves an acid cloud")
	await wait(1.2)
	expect(game.fx.in_acid(game.player.global_position) and game.player.health < 100, "Standing in the acid cloud burns the player")
	# --- stations
	game.start_run()
	game.player.position = beside(game, "ammo", spots.supply)
	game.credits = 60
	game.player.reserve = 0
	game.interact()
	expect(game.player.reserve == 180 and game.credits == 0, "Ammo station refills reserve and charges 60")
	game.player.ammo = 0
	game.player.reserve = 0
	game.interact()
	expect(game.player.reserve == 30 and game.credits == 0, "Emergency reserve prevents an ammunition softlock")
	game.player.position = beside(game, "health", spots.supply)
	game.credits = 100
	game.player.health = 20
	game.interact()
	expect(game.player.health == 70 and game.credits == 0, "Medical station heals 50 and charges 100")
	game.player.position = beside(game, "upgrade", spots.garage)
	game.credits = 1000
	game.interact()
	var at_bench: bool = game.state == "bench" and game.hud.current_menu == "bench"
	for i in range(4): game.buy_upgrade("damage")
	game.resume_run()
	expect(at_bench and game.state == "playing" and game.player.weapon_level == 3 and game.credits == 250, "The workbench opens its menu; its damage line caps at level three without overcharging")
	game.player.position = Vector3(11.5, 0.05, -6.0)
	expect(game.closest_station().kind == "health", "Between two stations the nearer one answers")
	game.player.position = beside(game, "ammo", spots.barn, 1)
	game.credits = 60
	game.player.reserve = 0
	game.interact()
	expect(game.player.reserve == 180 and game.credits == 0, "The barn has a second ammunition station")
	game.player.position = Vector3(0, CabinMap.STOREY + 0.05, -2.2)
	expect(game.closest_station().is_empty(), "A station cannot be used through the floor from the storey above")
	# --- gas
	game.player.position = (spots.gas as Vector3) + lift
	game.player.health = 100
	game.player._update_mist(3.1)
	expect(game.player.health == 94, "Toxic gas damages a player who stays beyond the fence")
	game.player.position = Vector3(0, 0.1, 0)
	game.player._update_mist(0.1)
	expect(game.player.mist_exposure == 0, "Returning to the yard stops the gas exposure")
	# --- pause
	game.pause_run()
	var seconds: float = game.elapsed
	await get_tree().process_frame
	expect(get_tree().paused and not game.player.controlled and game.elapsed == seconds, "Pause freezes gameplay and releases control")
	game.resume_run()
	expect(not get_tree().paused and game.player.controlled, "Resume restores control and simulation")
	game.return_to_menu()
	game.start_run()
	# --- the infected physically walk in through the entrances
	game.begin_wave()
	for entrance in [["front_door", "hall", "the front door"], ["breach", "kitchen", "the breach in the kitchen wall"], ["back_door", "stair_hall", "the back door"], ["side_door", "lounge", "the side door"]]:
		var outside: Vector3 = spots[entrance[0] + "_out"]
		var inside: Vector3 = spots[entrance[0] + "_in"]
		var walker: Infected = game.spawn_enemy("mauler")
		walker.position = outside + lift
		game.player.position = (spots[entrance[1]] as Vector3) + lift
		game.player.health = 100
		await wait(3.2)
		expect(walker.position.distance_to(inside) < walker.position.distance_to(outside) - 1.0, "A Mauler walks in through " + entrance[2] + " using navigation and collision")
		walker.receive_hit(9999, Vector3.FORWARD)
	# --- both staircases carry the infected up, and the survivor too
	for way in [["stairs", "upper_landing", "the staircase in the house"], ["outer_stairs", "balcony", "the outer stairs to the balcony"]]:
		var climber: Infected = game.spawn_enemy("mauler")
		climber.position = (spots[way[0] + "_bottom"] as Vector3) + lift
		game.player.position = (spots[way[1]] as Vector3) + lift
		game.player.health = 100
		climber.receive_hit(1.0, Vector3.BACK)
		await wait(6.0)
		expect(climber.position.y > CabinMap.STOREY - 0.3 and climber.position.distance_to(game.player.position) < 4.0, "A Mauler climbs " + way[2] + " to reach a survivor upstairs")
		climber.receive_hit(9999, Vector3.FORWARD)
	game.player.health = 100
	face(game, (spots.stairs_bottom as Vector3) + lift, PI / 2)
	Input.action_press("move_forward")
	await frames(150)
	Input.action_release("move_forward")
	expect(game.player.position.y > CabinMap.STOREY - 0.2 and game.player.is_on_floor(), "The survivor walks up the stairs to the upper floor")
	face(game, (spots.gallery as Vector3) + lift, PI)
	await frames(20)
	expect(game.player.is_on_floor() and absf(game.player.position.y - CabinMap.STOREY) < 0.15 and cabin.is_indoors(game.player.position), "The gallery above the hall carries the survivor")
	# --- all ten rounds
	game.return_to_menu()
	game.start_run()
	var total := 0
	game.mission.plain()
	for round_index in range(game.ROUNDS.size()):
		game.begin_wave()
		var count: int = game.remaining_to_spawn
		var roster: Dictionary = game.ROUNDS[round_index]
		var planned := 0
		for kind in roster:
			# The last round brings a share of its table only; the Crusher comes whole.
			var share := float(game.FINAL_SHARE) if round_index == game.ROUNDS.size() - 1 and kind != "crusher" else 1.0
			planned += maxi(1, int(round(int(roster[kind]) * share)))
		expect(count == planned, "Round %d has the specified population of %d" % [round_index + 1, planned])
		if round_index == 4:
			expect("striker" in game.spawn_queue, "Strikers join in round five")
		if round_index == game.ROUNDS.size() - 1:
			expect("crusher" in game.spawn_queue, "The Crusher arrives in the final round")
		total += count
		for i in range(count):
			var target: Infected = game.spawn_enemy()
			target.receive_hit(99999, Vector3.FORWARD)
		expect(game.alive_count == 0 and game.remaining_to_spawn == 0, "Round %d can be cleared" % (round_index + 1))
		game.complete_wave()
		if round_index < game.ROUNDS.size() - 1:
			expect(game.phase == "preparing", "A cleared round opens a resupply interval")
	expect(game.state == "win" and game.kills == total, "All ten rounds end in victory with %d kills" % total)
	game.start_run()
	await frames(4)
	expect(game.kills == 0 and game.score == 0 and game.enemies.get_child_count() == 0 and game.player.weapon_level == 0 and game.fx.growths.is_empty(), "Restart clears enemies, hazards, score and upgrades")
	# --- weapon shop: open between rounds, shuttered during them
	expect(cabin.shop_open and game.phase == "preparing", "The weapon shop is open before the first round")
	expect(not game.player.equip_weapon("p90") and game.player.current_weapon == "rifle", "P90 cannot be equipped before purchase")
	game.player.ammo = 7
	game.player.reserve = 17
	game.player.weapon_level = 2
	game.player.position = (spots.shop as Vector3) + lift
	game.credits = 99
	# Three slings: what is bought below is carried beside the carbine, not instead of it.
	game.player.extra_slots = 3
	game.interact()
	expect(game.state == "shop" and get_tree().paused, "E at the open weapon shop opens its menu and pauses combat")
	expect(not game.buy_weapon("p90") and game.credits == 99, "Insufficient funds cannot buy the P90")
	game.credits = 120
	expect(game.buy_weapon("p90") and game.credits == 20, "P90 purchase deducts exactly 100 supplies")
	expect(game.player.current_weapon == "p90" and game.player.ammo == 50 and game.player.reserve == 250, "Purchased P90 is equipped with its own 50-round magazine")
	expect(not game.buy_weapon("p90") and game.credits == 20, "Repeated purchase never charges again")
	game.credits = 349
	expect(not game.buy_weapon("badger") and not game.player.inventory.has("badger"), "The Honey Badger costs more than 349 supplies")
	game.credits = 350
	expect(game.buy_weapon("badger") and game.credits == 0 and game.player.current_weapon == "badger" and game.player.ammo == 30 and game.player.reserve == 210, "Honey Badger purchase deducts 350 and equips it fully loaded")
	game.resume_run()
	game.player.equip_weapon("rifle")
	expect(game.player.ammo == 7 and game.player.reserve == 17 and game.player.weapon_level == 2, "Switching restores the rifle's separate ammo and upgrade")
	game.player._select_slot(1)
	game.player._select_slot(1)
	expect(game.player.current_weapon == "badger", "Key 1 takes the primary weapons in turn: after the P90 the Honey Badger")
	# (Since v0.68 everybody carries the M9 as well: the wheel passes it on the way round.)
	game.player._cycle(1)
	var wheel_pistol: bool = game.player.current_weapon == "pistol"
	game.player._cycle(1)
	expect(wheel_pistol and game.player.current_weapon == "rifle", "The mouse wheel cycles through owned weapons, the issued pistol among them")
	game.player._select_slot(2)
	var no_sidearm: bool = game.player.current_weapon == "rifle"
	game.player._select_slot(1)
	expect(no_sidearm and game.player.current_weapon == "p90" and game.player.weapon_level == 0, "P90 has its own upgrade level")
	face(game, Vector3(0, 0.05, 1.0), PI)
	game.begin_wave()
	expect(not cabin.shop_open, "The shop shutter comes down when a round begins")
	game.player.position = (spots.shop as Vector3) + lift
	game.interact()
	expect(game.state == "playing" and "geschlossen" in game.interaction_prompt(), "A closed shop cannot be opened during a round")
	face(game, Vector3(0, 0.05, 1.0), PI)
	var p90_target: Infected = game.spawn_enemy("mauler")
	p90_target.set_physics_process(false)
	p90_target.position = Vector3(0, 0.05, 4.0)
	await frames(20)
	game.player.shoot()
	expect(is_equal_approx(p90_target.health, p90_target.max_health - 23.0 * 3.0) and game.player.ammo == 49, "P90 fires a real damaging shot and consumes its own ammo")
	game.player.equip_weapon("badger")
	p90_target.health = p90_target.max_health
	await frames(20)
	game.player.shoot()
	expect(is_equal_approx(p90_target.health, p90_target.max_health - 34.0 * 2.6) and game.player.ammo == 29, "The suppressed Honey Badger hits harder than the other weapons")
	game.player.equip_weapon("p90")
	game.player.ammo = 1
	game.player.reserve = 2
	game.player.start_reload()
	await wait(2.3)
	expect(game.player.ammo == 3 and game.player.reserve == 0 and game.player.reload_cue == 3, "P90 reload plays its three steps and cannot create ammunition")
	game.player.ammo = 10
	game.player.reserve = 20
	game.player.start_reload()
	game.player.equip_weapon("rifle")
	game.player.equip_weapon("p90")
	expect(game.player.reload_left == 0 and game.player.ammo == 10 and game.player.reserve == 20, "Switching during reload cancels it without transferring rounds")
	game.player.position = beside(game, "ammo", spots.supply)
	game.credits = 60
	game.interact()
	expect(game.player.reserve == 250 and game.credits == 0, "Ammo station uses the equipped P90's reserve capacity")
	game.spawn_queue.clear()
	p90_target.receive_hit(9999, Vector3.FORWARD)
	game.complete_wave()
	expect(cabin.shop_open and game.phase == "preparing", "The shop reopens as soon as the round is survived")
	game.start_run()
	expect(not game.player.inventory.has("p90") and game.player.current_weapon == "rifle", "Restart resets purchased weapons cleanly")
	# --- gear from the shop
	game.start_run()
	game.credits = 2000
	game.player.position = (spots.shop as Vector3) + lift
	game.interact()
	expect(game.item_price("grenade") == 60 and game.buy_item("grenade") and game.buy_item("grenade") and game.player.items.grenade == 2 and game.credits == 1880, "Grenades are bought one at a time")
	for i in range(4):
		game.buy_item("grenade")
	expect(game.player.items.grenade == 4 and game.item_price("grenade") == -1 and game.credits == 1760, "The pockets hold four grenades and no more")
	expect(game.buy_item("vest") and game.player.armor == 50.0 and game.buy_item("armor") and game.player.armor == 100.0 and not game.buy_item("vest") and game.credits == 1310, "A vest gives 50 armour, heavy armour 100")
	expect(game.buy_item("mask") and game.buy_item("mask") and game.player.mask_level == 2 and game.item_price("mask") == 400 and game.credits == 910, "The gas mask is bought level by level")
	# The bigger magazine is the workbench's now: bought there, for the weapon in hand.
	var counter_place: Vector3 = game.player.position
	game.player.position = beside(game, "upgrade", spots.garage)
	var roomy: bool = not game.buy_item("mags") and game.buy_upgrade("mags") and game.player.magazine_size() == 45 and game.player.ammo == 45 and not game.buy_upgrade("mags") and game.credits == 710
	game.player.position = counter_place
	expect(roomy, "A bigger magazine from the workbench holds half as much again")
	expect(game.buy_item("flashbang") and game.buy_item("claymore") and game.buy_item("revive") and not game.buy_item("revive") and game.credits == 275, "Flashbangs, mines and one adrenaline shot are on sale too")
	game.resume_run()
	game.player.receive_damage(20.0, Vector3(0, 0, 5))
	expect(game.player.health == 92.0 and game.player.armor == 88.0, "Armour takes 60 % of a hit")
	# Grenade: the blast, and the throw itself.
	face(game, Vector3(0, 0.05, 0.0), PI)
	var pack: Array[Infected] = []
	for i in range(3):
		var victim: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
		victim.set_physics_process(false)
		victim.position = Vector3(-1.0 + i, 0.05, 7.5)
		pack.append(victim)
	await frames(3)
	var health_then: float = game.player.health
	game.blast(Vector3(0, 0.3, 7.5), Throwable.BLAST[0], Throwable.BLAST[1], Throwable.BLAST[2])
	expect(pack[0].dead and pack[1].dead and pack[2].dead and game.player.health == health_then, "A grenade blast kills the pack around it and spares who keeps away")
	game.player.throw("grenade")
	expect(game.player.items.grenade == 3 and game.ordnance.get_child_count() == 1, "G throws a grenade")
	game.player.throw("grenade")
	expect(game.player.items.grenade == 3, "A second throw has to wait a moment")
	await wait(2.9)
	expect(game.ordnance.get_child_count() == 0, "The grenade goes off when its fuse has burnt down")
	# Flashbang: stuns what can see it.
	var dazed: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	dazed.set_physics_process(false)
	dazed.position = Vector3(1.0, 0.05, 6.0)
	var shielded: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	shielded.set_physics_process(false)
	shielded.position = (spots.wall_out as Vector3) + Vector3(0, 0.05, 0)
	await frames(3)
	game.flash_bang((spots.wall_in as Vector3) + Vector3(0, 1.0, 0))
	var behind_wall: float = shielded.held_left
	game.flash_bang(Vector3(0, 1.0, 3.0))
	expect(dazed.held_left > 3.5 and behind_wall == 0.0, "A flashbang stuns the infected that can see it, not those behind a wall")
	dazed.receive_hit(9999, Vector3.BACK)
	shielded.receive_hit(9999, Vector3.BACK)
	# Claymore.
	face(game, Vector3(0, 0.05, 1.0), PI)
	await frames(4)
	game.player.throw_cooldown = 0.0
	game.player.place_claymore()
	expect(game.player.items.claymore == 0 and game.ordnance.get_child_count() == 1, "B sets a mine down in front of the survivor")
	var walker_in: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	walker_in.position = Vector3(0, 0.05, 8.0)
	walker_in.receive_hit(1.0, Vector3.BACK)
	var tripped := false
	for i in range(360):
		await get_tree().physics_frame
		if game.ordnance.get_child_count() == 0:
			tripped = true
			break
	expect(tripped and walker_in.dead, "The mine goes off when an infected walks in front of it")
	# Adrenaline.
	game.player.health = 30
	game.player.armor = 0.0
	game.player.receive_damage(500.0)
	expect(game.player.health == 50.0 and not game.player.down and game.state == "playing" and game.player.items.revive == 0, "The adrenaline shot saves the survivor once")
	# Gas mask and drifting gas.
	game.player.health = 100
	game.player.position = (spots.gas as Vector3) + lift
	game.player._update_mist(5.0)
	expect(game.player.filter_left == 15.0 and game.player.mist_exposure == 0.0 and game.player.health == 100.0, "A gas mask keeps the air clean while its filter lasts")
	game.player._update_mist(16.0)
	game.player._update_mist(3.1)
	expect(game.player.filter_left == 0.0 and game.player.health == 94.0, "With the filter used up the gas hurts again")
	game.player.position = Vector3(0, 0.1, 0)
	game.player._update_mist(10.0)
	expect(is_equal_approx(game.player.filter_left, 6.0), "In clean air the filter recovers")
	cabin.set_gas("north")
	expect(cabin.is_toxic(spots.yard_north) and not cabin.is_toxic(spots.barn) and not cabin.is_toxic(spots.yard_south) and not cabin.is_toxic(spots.stair_hall), "Drifting gas covers one side of the yard; buildings stay safe")
	cabin.set_gas("")
	expect(not cabin.is_toxic(spots.yard_north), "The gas clears again")
	game.mission.plan[0] = {"wave": "classic", "tasks": [], "gas": "east"}
	game.begin_wave()
	var drifted: String = cabin.gas_zone
	game.spawn_queue.clear()
	game.complete_wave()
	expect(drifted == "east" and cabin.gas_zone == "" and cabin.gas_cloud != null and not cabin.gas_cloud.visible, "A round can bring gas, and it is gone when the round is over")
	# --- missions: round kinds and tasks
	game.start_run()
	var mission: MissionDirector = game.mission
	var plain: bool = mission.plan.size() == game.ROUNDS.size()
	for index in [0, 1, game.ROUNDS.size() - 1]:
		plain = plain and mission.plan[index].wave == "classic" and (mission.plan[index].tasks as Array).is_empty()
	expect(plain, "The night is planned in advance; the first two rounds and the last stay plain")
	mission.plan[0] = {"wave": "horde", "tasks": ["codes"]}
	game.begin_wave()
	expect(mission.wave_kind == "horde" and game.remaining_to_spawn == 11 + 1, "A horde round brings far more Maulers")
	game.spawn_queue.clear()
	var codes: Dictionary = mission.tasks[0]
	var outside := true
	for item in codes.items:
		var place: Vector3 = item.pos
		outside = outside and not (absf(place.x) < CabinMap.HX and absf(place.z) < CabinMap.HZ) and not cabin.is_toxic(place) and cabin.path_between(spots.hall, place).size() > 2
	expect(mission.tasks.size() == 1 and codes.items.size() == 2 and outside and not mission.round_clear() and mission.markers().size() == 2, "Dead Helix researchers lie somewhere on the farm, within reach")
	mission.update(0.1)
	expect(mission.props.size() == 2 and "Zugangscodes bergen  0/2" in mission.summary()[0], "A task shows in the world and on the HUD")
	mission.trickle_left = 0.0
	game.alive_count = 0
	mission.update(0.1)
	expect(game.remaining_to_spawn == 1, "While a task is open, more infected keep coming")
	game.spawn_queue.clear()
	var supplies_before: int = game.credits
	await aim_item(game, codes, 0, Vector3(0.8, 0.1, 0))
	expect("Zugangscode bergen" in game.interaction_prompt(), "Near a task item the prompt says what to do")
	# (Since v0.68 a body is searched with a single press of [E], not held.)
	for index in range(2):
		await aim_item(game, codes, index, Vector3(0.8, 0.1, 0))
		game.interact()
		mission.update(0.4)
	expect(codes.state == "done" and mission.round_clear() and game.credits == supplies_before + 150 and game.stats.objectives == 1 and mission.markers().is_empty(), "A press of E at each body recovers the codes; the task pays out")
	# Generator: start it, the infected attack it, it stalls and is restarted.
	game.complete_wave()
	mission.plan[1] = {"wave": "classic", "tasks": ["generator"]}
	game.begin_wave()
	game.spawn_queue.clear()
	var defence: Dictionary = mission.tasks[0]
	var machine: Dictionary = defence.items[0]
	mission.update(0.1)
	var dummy: Node3D = mission.targets.values()[0]
	expect(game.survivors.size() == 2 and not dummy.is_targetable() and "starten" in mission.summary()[0], "A generator waits in the yard to be started")
	await aim_item(game, defence, 0, Vector3(1.5, 0.1, 0))
	Input.action_press("interact")
	for step in range(5):
		mission.update(0.4)
	Input.action_release("interact")
	expect(machine.state == "running" and defence.left == MissionDirector.GENERATOR_SECONDS and dummy.is_targetable(), "Holding E starts the generator and its clock")
	game.player.position = (spots.hall as Vector3) + lift
	var raider: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	raider.position = (machine.pos as Vector3) + Vector3(2.4, 0.05, 0.4)
	await wait(3.2)
	expect(float(machine.health) < MissionDirector.GENERATOR_HEALTH and raider.prey == dummy, "The infected go for a running generator and beat on it")
	raider.receive_hit(9999, Vector3.BACK)
	mission.damage_item(machine, 9999.0)
	mission.update(1.0)
	expect(machine.state == "stalled" and defence.left == MissionDirector.GENERATOR_SECONDS and "AUSGEFALLEN" in mission.summary()[0] and not dummy.is_targetable(), "A wrecked generator stalls and its clock stops")
	await aim_item(game, defence, 0, Vector3(1.5, 0.1, 0))
	expect("neu starten" in game.interaction_prompt(), "A stalled generator can be restarted")
	Input.action_press("interact")
	for step in range(5):
		mission.update(0.4)
	Input.action_release("interact")
	defence.left = 0.5
	mission.update(1.0)
	expect(machine.state == "done" and defence.state == "done" and game.stats.objectives == 2 and mission.round_clear(), "A generator that has run its time completes the task")
	# Blackout in a mutant round.
	game.complete_wave()
	mission.plan[2] = {"wave": "elite", "tasks": ["power"]}
	game.begin_wave()
	expect(mission.wave_kind == "elite" and game.remaining_to_spawn == 5 + 3 + 3, "A mutant round brings few infected, most of them special")
	game.spawn_queue.clear()
	# The lamps follow on the next drawn frame.
	await wait(0.2)
	var dark := not cabin.powered
	for entry in cabin.flickers:
		if entry.wired:
			dark = dark and (entry.light as Light3D).light_energy == 0.0
	expect(dark and mission.tasks[0].items.size() == 3, "A blackout takes every wired lamp on the farm")
	Input.action_press("interact")
	for index in range(mission.tasks[0].items.size()):
		await aim_item(game, mission.tasks[0], index, Vector3(0.8, 0.1, 0))
		for step in range(3):
			mission.update(0.4)
	Input.action_release("interact")
	await wait(0.2)
	expect(cabin.powered and mission.tasks[0].state == "done" and game.stats.objectives == 3, "Resetting all three breakers brings the light back")
	# Supply crate, and a second task that runs out of time.
	game.complete_wave()
	mission.plan[3] = {"wave": "classic", "tasks": ["crate", "codes"]}
	game.begin_wave()
	game.spawn_queue.clear()
	var copy := MissionDirector.new()
	copy.game = game
	copy.adopt(mission.export_state())
	expect(copy.tasks.size() == 2 and copy.tasks[0].kind == "crate" and copy.tasks[1].items.size() == 2 and (copy.tasks[1].items[1].pos as Vector3) == (mission.tasks[1].items[1].pos as Vector3), "The tasks reach a co-op guest as the host has them")
	copy.free()
	await aim_item(game, mission.tasks[0], 0, Vector3(1.4, 0.1, 0))
	Input.action_press("interact")
	for step in range(6):
		mission.update(0.4)
	Input.action_release("interact")
	expect(mission.tasks[0].state == "done" and game.pickups.get_child_count() >= 3 and game.stats.objectives == 4, "Opening the supply crate spills ammunition and a dressing")
	mission.tasks[1].left = 0.3
	mission.update(0.5)
	expect(mission.tasks[1].state == "failed" and mission.round_clear() and game.stats.objectives == 4, "A task that runs out of time is lost, and the round can end")
	game.start_run()
	expect(game.mission.tasks.is_empty() and game.mission.props.is_empty() and game.survivors.size() == 1 and cabin.powered, "A new night clears every task away")
	# --- the Leech
	face(game, Vector3(0, 0.05, 1.0), PI)
	var leech: Infected = game.spawn_enemy("leech")
	leech.position = Vector3(0, 0.05, 4.0)
	var clung := false
	for i in range(180):
		await get_tree().physics_frame
		if game.player.clung_by == leech:
			clung = true
			break
	expect(clung and leech.clung_to == game.player and leech.global_position.distance_to(game.player.global_position) < 1.0, "A Leech jumps on the survivor and holds on")
	var health_clung: float = game.player.health
	var from_z: float = game.player.position.z
	Input.action_press("move_forward")
	await frames(45)
	Input.action_release("move_forward")
	var dragged: float = game.player.position.z - from_z
	expect(game.player.health < health_clung and dragged > 0.6 and dragged < 2.3 and "abschütteln" in game.interaction_prompt(), "It gnaws at the survivor, who can still move, but slowly (%.1f m)" % dragged)
	for press in range(7):
		game.interact()
	expect(game.player.clung_by == null and leech.clung_to == null and leech.health == leech.max_health - 15.0 and leech.held_left > 0.5, "Hammering E shakes the Leech off, hurt and dazed")
	leech.cling_cooldown = 0.0
	leech.held_left = 0.0
	clung = false
	for i in range(240):
		await get_tree().physics_frame
		if game.player.clung_by == leech:
			clung = true
			break
	leech.receive_hit(9999, Vector3.BACK)
	expect(clung and leech.dead and game.player.clung_by == null, "A Leech that is shot lets go")
	game.player.health = 100
	# --- the Stalker
	mission = game.mission
	game.begin_wave()
	game.spawn_queue.clear()
	face(game, Vector3(0, 0.05, 16.0), PI)
	await frames(3)
	var watcher: Infected = mission.stage_sighting("watch")
	expect(watcher != null and watcher.kind == "stalker" and watcher.haunt == "watch" and game.alive_count == 0 and watcher.global_position.distance_to(game.player.global_position) > 14.0, "The Stalker appears in the distance and is no part of the round")
	var stood: Vector3 = watcher.global_position
	game.player.rotation.y += PI
	await wait(0.6)
	expect(is_instance_valid(watcher) and not watcher.dead and watcher.global_position.distance_to(stood) < 0.3 and game.player.health == 100.0, "It only stands and watches")
	game.player.look_at(Vector3(stood.x, game.player.global_position.y, stood.z))
	await wait(1.3)
	expect(not is_instance_valid(watcher) or watcher.dead, "Looked at for a moment, it is gone")
	await frames(10)
	var shot_at: Infected = game.spawn_stalker(Vector3(0, 0, 34.0), "watch", game.player)
	var supplies_then: int = game.credits
	var kills_then: int = game.kills
	shot_at.receive_hit(50.0, Vector3.BACK)
	expect(shot_at.dead and game.credits == supplies_then and game.kills == kills_then and mission.stalker_health == 900.0, "Shot while it watches, it vanishes unharmed and nobody is paid")
	await frames(10)
	# Creeping up: it moves while nobody looks and stands still while it is watched.
	face(game, Vector3(0, 0.05, 16.0), 0.0)
	var hunter: Infected = game.spawn_stalker(Vector3(0, 0, 34.0), "hunt", game.player)
	await wait(1.5)
	var crept: float = 34.0 - hunter.global_position.z
	game.player.rotation.y = PI
	await wait(0.4)
	var frozen_at: Vector3 = hunter.global_position
	await wait(1.0)
	expect(crept > 6.0 and hunter.global_position.distance_to(frozen_at) < 0.3, "A hunting Stalker creeps up unseen and freezes when it is looked at (%.1f m)" % crept)
	game.player.rotation.y = 0.0
	var grabbed := false
	for i in range(420):
		await get_tree().physics_frame
		if game.player.health < 100.0:
			grabbed = true
			break
	await wait(1.2)
	expect(grabbed and game.player.health == 70.0 and (not is_instance_valid(hunter) or hunter.dead), "It gets its prey by the throat and is gone again")
	game.player.health = 100
	await frames(10)
	var driven_off: Infected = game.spawn_stalker(Vector3(0, 0, 34.0), "hunt", game.player)
	driven_off.receive_hit(230.0, Vector3.BACK)
	await frames(10)
	var returned: Infected = game.spawn_stalker(Vector3(0, 0, 34.0), "hunt", game.player)
	expect(driven_off.dead and mission.stalker_health == 670.0 and returned.health == 670.0 and not mission.stalker_dead, "Enough fire drives it off, and it comes back wounded")
	returned.vanish()
	await frames(10)
	# Sprinting through the view.
	var runner: Infected = game.spawn_stalker(Vector3(-8.0, 0, 24.0), "dash", game.player)
	runner.dash_to = Vector3(8.0, 0, 24.0)
	await wait(0.6)
	var sprinted: float = runner.global_position.x + 8.0 if is_instance_valid(runner) else 0.0
	await wait(2.5)
	expect(sprinted > 3.5 and (not is_instance_valid(runner) or runner.dead), "It sprints across the view and vanishes (%.1f m in 0.6 s)" % sprinted)
	await frames(10)
	# The rare scare at the shop counter.
	face(game, (spots.shop as Vector3) + lift, 0.0)
	var scare: Infected = mission.shop_scare(true)
	expect(scare != null and game.player.health == 90.0 and scare.global_position.distance_to(game.player.global_position) < 1.2 and mission.scare_done, "Very rarely the Stalker stands right in front of whoever leaves the shop")
	await wait(1.2)
	expect(not is_instance_valid(scare) or scare.dead, "After the scare it is gone")
	await frames(10)
	var last_visit: Infected = game.spawn_stalker(Vector3(0, 0.0, 6.0), "hunt", game.player)
	supplies_then = game.credits
	last_visit.receive_hit(9999.0, Vector3.BACK)
	expect(mission.stalker_dead and game.credits == supplies_then + 500 and mission.stage_sighting("watch") == null and mission.shop_scare(true) == null, "Killed for good, the Stalker does not come back that night")
	game.start_run()
	# --- difficulty: more than tougher skin
	expect(game.rules.label == "NORMAL" and game.price(60) == 60 and not game.profile.stored, "Checks run on normal difficulty and leave the saved profile alone")
	game.profile.difficulty = "hard"
	game.start_run()
	expect(game.rules.label == "SCHWER" and game.price(60) == 70 and game.price(250) == 300 and (cabin.stations[0].label as Label3D).text.ends_with("70 ◈"), "A harder night raises the prices, on the signs too")
	game.begin_wave()
	expect(game.remaining_to_spawn == 9 + 2, "A harder night brings more infected, above all special ones")
	game.spawn_queue.clear()
	face(game, Vector3(0, 0.05, 1.0), PI)
	var tough: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	tough.set_physics_process(false)
	tough.position = Vector3(0, 0.05, 4.0)
	expect(tough.max_health == 95.0, "A harder night does not make the infected bullet sponges")
	await frames(3)
	game.player.shoot()
	await frames(10)
	game.player.shoot()
	expect(tough.dead and game.score == 225 and game.stats.kills == 1 and game.stats.special_kills == 0, "A harder night multiplies the score")
	game.player.position = beside(game, "health", spots.supply)
	game.credits = 200
	game.player.health = 20
	game.interact()
	expect(game.player.health == 60 and game.credits == 80, "On hard, first aid costs 120 and restores 40")
	game.player.position = (spots.gas as Vector3) + lift
	game.player._update_mist(2.5)
	expect(is_equal_approx(game.player.health, 60.0 - 9.6), "On hard, the gas bites sooner and deeper")
	game.player.position = Vector3(0, 0.1, 0)
	game.player._update_mist(0.1)
	game.profile.difficulty = "easy"
	game.start_run()
	game.begin_wave()
	expect(game.rules.label == "LEICHT" and game.remaining_to_spawn == 6 + 1 and game.price(100) == 85, "An easy night is smaller and cheaper")
	game.profile.difficulty = "normal"
	game.start_run()
	# --- leaderboard
	var board := Profile.new()
	board.stored = false
	var first: int = board.record("normal", {"score": 500, "round": 3, "seconds": 200, "victory": false, "kills": 20})
	var second: int = board.record("normal", {"score": 900, "round": 10, "seconds": 700, "victory": true, "kills": 250, "revives": 2})
	var third: int = board.record("normal", {"score": 700, "round": 6, "seconds": 400, "victory": false, "kills": 90})
	expect(first == 1 and second == 1 and third == 2 and board.best("normal").size() == 3 and int(board.best("normal")[0].score) == 900 and int(board.best("normal")[2].score) == 500, "Finished runs are ranked by score")
	expect(board.totals.missions == 3 and board.totals.victories == 1 and board.totals.kills == 360 and board.totals.revives == 2, "The career totals add up over all runs")
	for i in range(12):
		board.record("hard", {"score": i * 10, "round": 1, "seconds": 60, "victory": false, "kills": i})
	expect(board.best("hard").size() == Profile.KEEP and int(board.best("hard")[0].score) == 110 and board.record("hard", {"score": 1, "round": 1, "seconds": 60, "victory": false, "kills": 0}) == 0 and board.best("easy").is_empty(), "Each difficulty keeps its own ten best runs")
	game.finish(false)
	expect(game.state == "lose" and game.last_place >= 1 and game.profile.best("normal").size() >= 2, "A finished night is filed on the leaderboard of its difficulty")
	game.start_run()
	# --- shotgun
	game.credits = 250
	game.player.extra_slots = 1
	game.player.position = (spots.shop as Vector3) + lift
	game.interact()
	expect(game.buy_weapon("shotgun") and game.credits == 0 and game.player.current_weapon == "shotgun" and game.player.ammo == 8 and game.player.reserve == 48, "Shotgun purchase deducts 250 and equips it with eight shells")
	game.resume_run()
	game.player._select_slot(1)
	var other: String = game.player.current_weapon
	game.player._select_slot(1)
	game.player._select_slot(4)
	expect(other == "rifle" and game.player.current_weapon == "shotgun", "Key 1 takes the carbine and the shotgun in turn; key 4 is no weapon's any more")
	face(game, Vector3(0, 0.05, 1.0), PI)
	var close_target: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	close_target.set_physics_process(false)
	close_target.position = Vector3(0, 0.05, 4.0)
	var far_target: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	far_target.set_physics_process(false)
	far_target.position = Vector3(0, 0.05, 27.0)
	# Enough health to take the shot in the head and still stand.
	far_target.max_health = 400.0
	far_target.health = 400.0
	await frames(20)
	var pitch_before: float = game.player.camera.rotation.x
	game.player.shoot()
	expect(close_target.dead and game.player.ammo == 7, "One shotgun blast at close range kills a Mauler")
	expect(game.player.camera.rotation.x > pitch_before + 0.04 and game.player.pump_clock >= 0.0 and game.player.trauma > 0.2, "The blast kicks the view and the pump has to be worked")
	game.player.shoot()
	expect(game.player.ammo == 7, "The shotgun cannot fire again before the pump stroke is done")
	await wait(1.1)
	face(game, Vector3(0, 0.05, 1.0), PI)
	await frames(3)
	# (What the first blast carried on through the body in front of it has reached it already.)
	var far_before: float = far_target.health
	game.player.shoot()
	var far_loss: float = far_before - far_target.health
	expect(not far_target.dead and far_loss > 0.0 and far_loss < int(Survivor.WEAPONS.shotgun.pellets) * float(Survivor.WEAPONS.shotgun.damage) * 1.5 * 0.4, "At long range the shot has lost most of its force")
	far_target.receive_hit(9999, Vector3.BACK)
	await wait(1.1)
	game.player.ammo = 2
	var shells_before: int = game.player.reserve
	game.player.start_reload()
	# (A shell goes in every 0.4 s, the first after 0.65 s.)
	await wait(0.85)
	expect(game.player.ammo == 3 and game.player.loading_shells, "Shells go into the tube one at a time")
	await wait(2.4)
	expect(game.player.ammo == 8 and int(Survivor.WEAPONS.shotgun.magazine) == 8 and game.player.reserve == shells_before - 6 and not game.player.loading_shells, "The reload stops when the tube is full and uses exactly six shells")
	game.player.ammo = 1
	game.player.start_reload()
	await wait(0.85)
	game.player.shoot()
	expect(game.player.ammo == 2 and not game.player.loading_shells and game.player.reload_left == 0.0, "Firing breaks off a half-finished shotgun reload")
	# --- a blast from close by throws back whoever it does not kill
	await wait(1.1)
	game.player.ammo = 6
	face(game, Vector3(0, 0.05, 1.0), PI)
	var sturdy: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	sturdy.max_health = 5000.0
	sturdy.health = 5000.0
	sturdy.position = Vector3(0, 0.05, 3.6)
	sturdy.held_left = 30.0
	await frames(12)
	var blast_from: float = sturdy.global_position.z
	game.player.shoot()
	var blast_harm: float = 5000.0 - sturdy.health
	var blast_speed: float = sturdy.knock.length()
	await frames(45)
	var blast_way: float = sturdy.global_position.z - blast_from
	sturdy.receive_hit(99999.0, Vector3.BACK)
	# From further away than a blast reaches, a body is hurt but stays where it is.
	await wait(1.1)
	face(game, Vector3(0, 0.05, 1.0), PI)
	var faraway: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	faraway.max_health = 5000.0
	faraway.health = 5000.0
	faraway.position = Vector3(0, 0.05, 15.0)
	faraway.held_left = 30.0
	await frames(12)
	game.player.shoot()
	var blast_far: bool = faraway.health < 5000.0 and faraway.knock == Vector3.ZERO
	faraway.receive_hit(99999.0, Vector3.BACK)
	var pump_gun: Dictionary = Survivor.WEAPONS.shotgun
	var auto_gun: Dictionary = Survivor.WEAPONS.autoshotgun
	expect(blast_harm >= int(pump_gun.pellets) * float(pump_gun.damage) and float(pump_gun.damage) * int(pump_gun.pellets) > 200.0 and blast_speed > 3.0 and blast_way > 0.3 and blast_far and float(pump_gun.push) > float(auto_gun.push) and str(auto_gun.sound) == "autoshotgun" and bool(game.sounds.recorded.get("autoshotgun", false)) and float(auto_gun.damage) * int(auto_gun.pellets) > 130.0, "A blast from close by does more than 200 damage and throws back whoever is still standing (%.1f m/s, %.2f m); further away it only hurts. The automatic shotgun has a shot of its own" % [blast_speed, blast_way])
	# --- shot goes on through soft bodies: four in a line, the fourth is out of its reach
	await wait(1.1)
	game.player.ammo = 6
	face(game, Vector3(0, 0.05, 1.0), PI)
	var shot_row: Array[Infected] = []
	for shot_i in range(4):
		var shot_body: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
		shot_body.set_physics_process(false)
		shot_body.max_health = 5000.0
		shot_body.health = 5000.0
		shot_body.position = Vector3(0, 0.05, 4.0 + shot_i * 0.9)
		shot_row.append(shot_body)
	await frames(12)
	game.player.shoot()
	var shot_lost: Array[float] = []
	for shot_body in shot_row:
		shot_lost.append(5000.0 - shot_body.health)
		shot_body.receive_hit(99999.0, Vector3.BACK)
	var shot_carry: Array = pump_gun.carry
	var shot_through: bool = shot_lost[0] >= float(pump_gun.damage) * int(pump_gun.pellets) - 0.01 and absf(shot_lost[1] / shot_lost[0] - float(shot_carry[0])) < 0.001 and absf(shot_lost[2] / shot_lost[0] - float(shot_carry[1])) < 0.001 and shot_lost[3] == 0.0 and shot_carry.size() == 2 and float(shot_carry[0]) < 1.0 and float(shot_carry[1]) < float(shot_carry[0])
	# A soldier's armour stops it: nothing reaches whoever stands behind him.
	await wait(1.1)
	var shot_guard: Infected = game.spawn_enemy("cru_assault")
	shot_guard.set_physics_process(false)
	shot_guard.max_health = 5000.0
	shot_guard.health = 5000.0
	shot_guard.position = Vector3(0, 0.05, 4.0)
	var shot_behind: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	shot_behind.set_physics_process(false)
	shot_behind.position = Vector3(0, 0.05, 4.9)
	await frames(12)
	game.player.shoot()
	var shot_stopped: bool = shot_guard.health < 5000.0 and shot_behind.health == shot_behind.max_health and not Survivor.lets_shot_through(shot_guard) and Survivor.lets_shot_through(shot_behind)
	shot_guard.receive_hit(9999999.0, Vector3.BACK)
	shot_behind.receive_hit(99999.0, Vector3.BACK)
	# The cone: two rings evenly round the middle, nothing beyond its edge.
	var shot_cone: Array[Vector2] = Survivor.shot_pattern(int(pump_gun.pellets), float(pump_gun.spread))
	var shot_core := 0
	var shot_rim: Array[float] = []
	var shot_widest := 0.0
	for shot_off in shot_cone:
		shot_widest = maxf(shot_widest, shot_off.length())
		if shot_off.length() <= float(pump_gun.spread) * Survivor.SHOT_CORE_REACH + 0.0001:
			shot_core += 1
		else:
			shot_rim.append(shot_off.angle())
	shot_rim.sort()
	var shot_gap := 0.0
	for shot_i in range(shot_rim.size()):
		shot_gap = maxf(shot_gap, fposmod(shot_rim[(shot_i + 1) % shot_rim.size()] - shot_rim[shot_i], TAU))
	var shot_even: bool = shot_cone.size() == int(pump_gun.pellets) and shot_core == int(round(int(pump_gun.pellets) * Survivor.SHOT_CORE)) and shot_widest <= float(pump_gun.spread) + 0.0001 and shot_gap < TAU / 3.0
	# At range it is no rifle: at 20 m a blast with every pellet on the body does less in a
	# second than the AK-47.
	var shot_fades: bool = is_equal_approx(Survivor.shot_force(8.0), 1.0) and is_equal_approx(Survivor.shot_force(17.0), 0.5) and is_equal_approx(Survivor.shot_force(40.0), Survivor.SHOT_LEAST) and float(pump_gun.damage) * int(pump_gun.pellets) * Survivor.shot_force(20.0) / float(pump_gun.interval) < float(Survivor.WEAPONS.ak.damage) / float(Survivor.WEAPONS.ak.interval)
	expect(shot_through and shot_stopped and shot_even and shot_fades and int(pump_gun.pellets) == 12 and int(auto_gun.pellets) == 10 and float(pump_gun.spread) > float(Survivor.WEAPONS.ak.spread) * 5.0 and (auto_gun.carry as Array).size() == 2 and float(auto_gun.carry[0]) < float(shot_carry[0]), "A blast of shot goes on through two soft bodies, weaker each time, and stops in a soldier's armour; its pellets fill a wide cone evenly; at 20 m a rifle does more")
	# --- Ripper
	game.player.health = 100
	face(game, Vector3(0, 0.05, 1.0), PI)
	var hound: Infected = game.spawn_enemy("ripper")
	hound.position = Vector3(0, 0.05, 7.5)
	# Its first leap normally waits a random moment; here it must come at once.
	hound.special_cooldown = 0.0
	var hound_model: InfectedVisual = hound.model
	expect(hound_model is RipperVisual and hound_model.skeleton.get_bone_count() == 29, "The Ripper is a four-legged model with its own skeleton")
	var leapt := false
	var peak := 0.0
	for i in range(170):
		await get_tree().physics_frame
		if hound.leap == "air":
			leapt = true
			peak = maxf(peak, hound.global_position.y)
	expect(leapt and peak > 0.3, "A Ripper leaps at its prey from a distance")
	expect(game.player.health < 100, "The Ripper's pounce and bite hurt the survivor")
	hound.receive_hit(9999, Vector3.BACK)
	var hound_dead: bool = hound.dead
	await wait(1.5)
	expect(hound_dead and is_instance_valid(hound_model) and hound_model.dying, "A shot Ripper goes down")
	# --- gore
	game.player.health = 100
	face(game, Vector3(0, 0.05, 1.0), PI)
	var torn: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	torn.set_physics_process(false)
	torn.position = Vector3(0, 0.05, 4.0)
	await frames(3)
	var torn_model: InfectedVisual = torn.model
	var marks: int = game.fx.decals.size()
	torn.receive_hit(9999, Vector3.BACK, true)
	expect(torn_model.skeleton.get_bone_pose_scale(torn_model.rig.head.index).x < 0.01 and not torn_model.eyes.visible, "An overkill headshot tears the head off")
	await wait(1.3)
	expect(game.fx.decals.size() >= mini(marks + 3, CombatEffects.MAX_DECALS) and game.fx.decals.size() <= CombatEffects.MAX_DECALS, "Blood stays on the floor where an infected died, within the decal budget")
	# --- squad
	game.team_enabled = true
	game.start_run()
	await frames(4)
	expect(game.team.size() == 2 and game.survivors.size() == 3 and game.team[0].label == "VIPER" and game.team[1].label == "SCORPION", "Viper and Scorpion join a solo match")
	game.begin_wave()
	expect(game.remaining_to_spawn == int(round(7 * 1.7)) + int(round(1 * 1.7)), "A squad of three draws a bigger horde")
	game.spawn_queue.clear()
	face(game, Vector3(0, 0.05, 1.0), PI)
	var prey: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	prey.position = Vector3(0, 0.05, 7.5)
	var supplies: int = game.credits
	var fell := false
	for i in range(480):
		await get_tree().physics_frame
		if not is_instance_valid(prey) or prey.dead:
			fell = true
			break
	expect(fell and game.kills == 0 and game.team[0].kills + game.team[1].kills == 1 and game.credits == supplies + 25, "The squad shoots infected on its own; the supplies go to the team")
	# --- the squad keeps its distance
	var buddy: Teammate = game.team[1]
	game.player.position = buddy.global_position + Vector3(0.35, 0, 0.1)
	await wait(1.6)
	expect(Vector2(buddy.global_position.x - game.player.position.x, buddy.global_position.z - game.player.position.z).length() > 1.7, "A teammate makes room when the survivor stands right next to it")
	face(game, (spots.front_door_out as Vector3) + Vector3(0, 0.1, 7.0), PI)
	await wait(5.0)
	var nearest := INF
	var furthest := 0.0
	for follower in game.team:
		var space: float = Vector2(follower.global_position.x - game.player.position.x, follower.global_position.z - game.player.position.z).length()
		nearest = minf(nearest, space)
		furthest = maxf(furthest, space)
	expect(furthest < 7.0 and nearest > 1.8, "The squad catches up with the survivor and stops a few steps away (%.1f to %.1f m)" % [nearest, furthest])
	# --- squad orders
	face(game, Vector3(0, 0.05, 1.0), PI)
	for follower in game.team:
		follower.global_position = Vector3(2.4 * signf(follower.slot.x), 0.05, -0.6)
	game.player.camera.rotation.x = deg_to_rad(-25.0)
	await frames(3)
	game.command_squad("hold")
	var post: Vector3 = game.hold_marker.global_position
	expect(game.team[0].order == "hold" and game.squad_order == "hold" and game.hold_marker.visible and absf(post.z - 4.6) < 0.5 and absf(post.x) < 0.3, "The hold order marks the floor under the crosshair")
	await wait(3.0)
	face(game, (spots.front_door_out as Vector3) + Vector3(0, 0.1, 7.0), PI)
	await wait(2.5)
	var held := true
	for follower in game.team:
		held = held and Vector2(follower.global_position.x - post.x, follower.global_position.z - post.z).length() < 2.0
	expect(held, "A squad told to hold stays at its post when the survivor walks away")
	# Standing there, nobody turns with the survivor: one can walk around them.
	var looks: Array = []
	for follower in game.team:
		looks.append(follower.rotation.y)
	game.player.rotation.y += 2.2
	await wait(1.0)
	var steady := true
	for i in range(game.team.size()):
		steady = steady and absf(angle_difference(game.team[i].rotation.y, float(looks[i]))) < 0.05
	expect(steady, "A squad member that stands does not turn when the survivor turns")
	game.command_squad("follow")
	await wait(5.0)
	var back := true
	for follower in game.team:
		back = back and follower.global_position.distance_to(game.player.global_position) < 7.5
	expect(back and not game.hold_marker.visible and game.team[1].order == "follow", "Told to follow, the squad comes back to the survivor")
	var lure: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	lure.set_physics_process(false)
	# Out of sight in the shed, so nobody can simply shoot it from where they stand.
	lure.position = (spots.shed as Vector3) + Vector3(0, 0.05, 0)
	var before: Array = []
	for follower in game.team:
		before.append(follower.global_position.distance_to(lure.position))
	await wait(1.5)
	var stayed: float = absf(game.team[1].global_position.distance_to(lure.position) - float(before[1]))
	game.command_squad("free")
	await wait(3.0)
	expect(stayed < 2.0 and (not is_instance_valid(lure) or lure.dead or game.team[1].global_position.distance_to(lure.position) < float(before[1]) - 5.0), "A squad set free goes after the infected on its own")
	if is_instance_valid(lure) and not lure.dead:
		lure.receive_hit(9999, Vector3.BACK)
	game.command_squad("follow")
	face(game, Vector3(0, 0.05, 1.0), PI)
	for follower in game.team:
		follower.global_position = Vector3(2.4 * signf(follower.slot.x), 0.05, -0.6)
	var mate: Teammate = game.team[0]
	mate.receive_damage(999.0, mate.global_position + Vector3(0, 0, 3))
	expect(mate.down and not mate.is_targetable(), "A teammate without health goes down and is left alone by the infected")
	game.player.position = mate.global_position + Vector3(0.8, 0, 0)
	await frames(3)
	expect(game.fallen_mate() == mate and "aufhelfen" in game.interaction_prompt(), "A fallen teammate can be helped up")
	# A press alone does not do it any more: [E] has to be held while it gets up.
	game.interact()
	var pressed_only: bool = mate.down and game.help_share() == 0.0
	var held_for := 0.0
	while mate.down and held_for < 6.0:
		game.help_up(0.05)
		held_for += 0.05
	expect(pressed_only and not mate.down and mate.health == 60.0 and game.stats.revives == 1 and absf(held_for - float(game.REVIVE_SECONDS)) < 0.11, "Holding E for %.1f seconds helps the teammate back on its feet" % held_for)
	# --- the squad rescues the player
	game.player.health = 100
	game.player.receive_damage(500.0)
	expect(game.player.down and game.state == "playing" and not game.player.is_targetable() and "Hilfe" in game.interaction_prompt(), "With a squad standing, the survivor goes down instead of dying")
	var rescued := false
	for i in range(720):
		await get_tree().physics_frame
		if not game.player.down:
			rescued = true
			break
	expect(rescued and game.player.health == 50.0 and game.stats.revives == 2, "A teammate runs over and helps the survivor up")
	game.team[1].receive_damage(999.0)
	game.complete_wave()
	expect(not game.team[1].down and game.team[1].health == 100.0, "A survived round puts the whole squad back on its feet")
	for follower in game.team:
		follower.rising_left = 0.0
		follower.receive_damage(999.0)
	game.player.health = 100
	# (Helped up a moment ago, he is still warded for a few seconds: that has run out.)
	game.player.ward_left = 0.0
	game.player.receive_damage(500.0)
	expect(game.state == "lose", "With the whole squad down, the survivor's fall ends the night")
	game.team_enabled = false
	game.start_run()
	expect(game.team.is_empty() and game.survivors.size() == 1 and game.mates.get_child_count() == 0, "Without a squad the survivor fights alone")
	game.player.receive_damage(150)
	expect(game.state == "lose" and not game.player.controlled, "Zero health ends the run")
	await _newer(game)
	await _story(game)
	await _kit(game)
	await _threats(game)
	await _later(game)
	await _latest(game)
	await _arsenal(game)
	await _loadout(game)
	await _squadwork(game)
	await _overhaul(game)
	await _breacher(game)
	await _wish(game)
	await _operators(game)
	await _figures(game)
	await _dudes(game)
	await _sandbox(game)
	await _hive(game)
	await _areas(game)
	await _squad_levels(game)
	await _fp_feel(game)
	await _villa_pictures(game)
	await _voices(game)
	game.sounds.stop_all()
	await wait(0.2)
	print("INTEGRATION_RESULT: %d checks, %d failures" % [checks, failures])
	get_tree().call_deferred("quit", 0 if failures == 0 else 1)

## What came with v0.11: gas that lies over the yard as wide, thin banks and spreads, a
## launcher that lobs its shell, a finer mark in the reflex sight, more calls for the
## squad, and the trees of abilities (which are out of service: the checks switch them on
## for themselves and off again).
func _latest(game: Node3D) -> void:
	var player: Survivor = game.player
	var cabin: CabinMap = game.cabin
	var spots: Dictionary = cabin.points
	game.team_enabled = false
	game.start_run()
	game.mission.plain()
	game.preparation_left = 9999.0
	game.gas.clear()
	# --- a bank of gas spreads over the yard
	var seed_at: Vector3 = (spots.yard_south as Vector3) + Vector3(6.0, 0, 14.0)
	var bank: Dictionary = game.gas._start_bank(seed_at)
	bank.heading = 0.4
	bank.grow = 5
	var alone: int = game.gas.pockets.size()
	for i in range(5):
		game.gas._spread(bank)
	var patches: int = game.gas.pockets.size()
	var joined := true
	var outdoors := true
	for i in range(1, patches):
		var nearest := INF
		for j in range(i):
			nearest = minf(nearest, (game.gas.pockets[i].pos as Vector3).distance_to(game.gas.pockets[j].pos) - float(game.gas.pockets[j].radius))
		# Each new patch overlaps one that was there before, and none lies under a roof.
		joined = joined and nearest < float(game.gas.pockets[i].radius) * 0.5
		outdoors = outdoors and not cabin.is_indoors(game.gas.pockets[i].pos)
	var material: ShaderMaterial = (game.gas.pockets[0].volume as FogVolume).material as ShaderMaterial
	expect(alone == 1 and patches >= 4 and joined and outdoors and game.gas.covered() > 500.0 and material != null and material.shader.get_mode() == Shader.MODE_FOG and float(GasField.YARD_HAZE) < 0.45, "A bank of gas spreads patch by patch over the yard, as a thin haze (%d patches, %d m2)" % [patches, int(game.gas.covered())])
	for pocket in game.gas.pockets:
		pocket.strength = 1.0
	var middle: Vector3 = game.gas.pockets[patches - 1].pos
	face(game, middle + Vector3(0, 0.05, 0), 0.0)
	player.health = 100.0
	player.mask_level = 2
	player.filter_left = player.filter_capacity()
	await frames(4)
	game.hud._process(0.1)
	var warned: bool = player.in_gas and game.hud.gear_label.text.contains("IM GAS") and player.health == 100.0
	face(game, (spots.hall as Vector3) + Vector3(0, 0.05, 0), 0.0)
	await frames(4)
	game.hud._process(0.1)
	expect(warned and not player.in_gas and not game.hud.gear_label.text.contains("IM GAS") and game.toxic_at(middle + Vector3(0, 0.1, 0)) and not game.toxic_at(spots.hall), "The gas is hard to see, so the mask says when its filter is at work; the house stays clear")
	game.gas.end_round()
	var leaving := true
	for pocket in game.gas.pockets:
		leaving = leaving and bool(pocket.going)
	expect(leaving and game.gas.banks.is_empty(), "When the round is over the bank thins out")
	game.gas.clear()
	player.mask_level = 0
	player.filter_left = 0.0
	# --- the launcher lobs its shell
	face(game, Vector3(0, 0.05, 22.0), PI)
	player.unlock("launcher")
	await frames(3)
	var flight: PackedVector3Array = player.launch_path()
	var top := -INF
	for point in flight:
		top = maxf(top, point.y)
	var landing: Vector3 = flight[flight.size() - 1]
	var reach := Vector2(landing.x - flight[0].x, landing.z - flight[0].z).length()
	Input.action_press("aim")
	await frames(5)
	var shown: bool = game.fx.arc_dots != null and game.fx.arc_dots.visible
	Input.action_release("aim")
	await frames(4)
	player.shot_cooldown = 0.0
	player.shoot()
	await frames(2)
	var shell: Throwable = null
	for node in game.ordnance.get_children():
		if node is Throwable and node.impact:
			shell = node
	var lobbed: bool = shell != null and is_equal_approx(shell.gravity_scale, Throwable.SHELL_PULL) and shell.linear_velocity.y > 1.0 and shell.linear_velocity.length() < 28.0
	if shell != null:
		shell.queue_free()
	expect(top > flight[0].y + 0.2 and landing.y < 0.4 and reach > 14.0 and reach < 30.0 and shown and not game.fx.arc_dots.visible and lobbed, "The launcher lobs its shell in an arc, and aiming shows where it will come down (%.1f m when held level)" % reach)
	# --- the mark of the reflex sight
	player.unlock("ak")
	player.equip_weapon("ak", true)
	var smallest := INF
	for node in (player.weapon.get_node("Mod_reddot") as Node3D).get_children():
		if node is MeshInstance3D and (node as MeshInstance3D).mesh is QuadMesh:
			smallest = minf(smallest, ((node as MeshInstance3D).mesh as QuadMesh).size.x)
	expect(smallest > 0.003 and smallest < 0.008 and (WeaponView.materials.dot_bright as StandardMaterial3D).albedo_color.r >= 1.5, "The dot of the reflex sight is bright and easy to see, small against its lens (%.1f mm)" % (smallest * 1000.0))
	# --- more calls for the squad
	var rich := true
	for cue in ["reload", "kill", "special", "cru", "grenade", "down", "thanks", "rescue", "stalker", "clear", "leech", "order_follow", "order_hold", "order_free", "round", "hurt", "gas", "idle"]:
		for speaker in ["viper", "scorpion", "raven"]:
			rich = rich and (Radio.BARKS[cue][speaker] as Array).size() >= 3
	for cue in ["medic", "shield", "big_kill"]:
		for speaker in ["viper", "scorpion", "raven"]:
			rich = rich and (Radio.BARKS[cue][speaker] as Array).size() >= 2
	game.round_called = true
	game.phase = "preparing"
	game.begin_wave()
	var fresh: bool = not game.round_called
	game.spawn_queue.clear()
	game.phase = "preparing"
	game.preparation_left = 9999.0
	expect(rich and fresh and (Radio.BARKS.gas.cru as Array).size() >= 2 and not game.squad_call("gas", player.global_position, 20.0), "The squad has at least three ways to say most things, and new things to say")
	# --- the trees of abilities
	var skills: Skills = game.skills
	var totals := {"kills": 1697, "special_kills": 635, "cru_kills": 91, "objectives": 28, "revives": 10, "victories": 3}
	var counted := true
	var abilities := 0
	var ids := {}
	for tree in Skills.TREES:
		var ranks := 0
		var tier := 1
		for skill in Skills.TREES[tree].skills:
			ranks += int(skill.ranks)
			counted = counted and str(skill.id).begins_with(tree + "_") and not ids.has(skill.id) and int(skill.tier) >= tier and int(skill.tier) <= 3 and Skills.note(skill, 1) != "" and not Skills.note(skill, 1).contains("%s")
			tier = int(skill.tier)
			ids[skill.id] = true
		# (The breacher has more ranks than a player has points: there he chooses.)
		counted = counted and ranks >= Skills.LEVELS - 1 and ranks <= (22 if tree == "breacher" else Skills.LEVELS + 2) and (Skills.TREES[tree].skills as Array).size() >= 7
		abilities += (Skills.TREES[tree].skills as Array).size()
	expect(counted and abilities == 27 and Skills.TREES.size() == 3 and Skills.experience(totals) == 8263 and Skills.level_of(0) == 1 and Skills.level_of(499) == 1 and Skills.level_of(500) == 2 and Skills.level_of(8263) == 6 and Skills.level_of(9999999) == Skills.LEVELS, "Three trees of abilities with seven to nine abilities each, and levels enough for about one tree; a career gives experience and levels")
	game.hud.show_menu("skills")
	var marked := false
	for node in game.hud.modal.find_children("*", "Label", true, false):
		marked = marked or (node as Label).text == "IN WARTUNG"
	# No tree is in force yet: each offers itself, and each takes points.
	var chips := 0
	var picks := 0
	for node in game.hud.modal.find_children("*", "Button", true, false):
		if (node as Button).text == "+":
			chips += 1
		if (node as Button).text == "AKTIVIEREN":
			picks += 1
	var unchosen: bool = skills.chosen == "" and chips == abilities and picks == 3 and skills.barred("sweeper_damage", totals) == "" and skills.value("damage_common") == 0.0
	# One of them is put in force, then another, then the first again: nothing is lost.
	# (In the menu before a night; in the middle of one the tree stays as it is.)
	var midway: bool = game.state == "playing" and not game.may_switch_tree() and not game.choose_tree("sweeper") and skills.chosen == ""
	game.state = "menu"
	var took: bool = midway and game.choose_tree("sweeper") and skills.chosen == "sweeper" and game.profile.skill_tree == "sweeper" and game.choose_tree("hunter") and game.profile.skill_tree == "hunter" and not game.choose_tree("nonsense") and game.choose_tree("sweeper") and skills.chosen == "sweeper"
	game.hud.show_menu("skills")
	chips = 0
	picks = 0
	var undo := false
	for node in game.hud.modal.find_children("*", "Button", true, false):
		if (node as Button).text == "+":
			chips += 1
		if (node as Button).text == "AKTIVIEREN":
			picks += 1
		undo = undo or (node as Button).text.begins_with("PUNKTE ZURÜCK")
	game.hud.hide_menu()
	game.state = "playing"
	var other_way: bool = skills.barred("hunter_damage", totals) == "" and skills.weapon_barred("nitro") == "3 Punkte in JÄGER"
	# With an empty career there is no level, so no point to spend.
	var career: Dictionary = game.profile.totals.duplicate()
	for key in game.profile.totals:
		game.profile.totals[key] = 0
	var pointless: bool = not game.learn_skill("sweeper_damage") and skills.barred("sweeper_damage", game.profile.totals) == "Kein Punkt frei"
	game.profile.totals = career
	game.reset_skills()
	expect(Skills.IN_SERVICE and skills.active and not marked and unchosen and took and chips == abilities and picks == 2 and undo and other_way and pointless and skills.chosen == "" and game.profile.skill_tree == "" and skills.ranks.is_empty() and game.profile.skills.is_empty() and skills.value("damage_common") == 0.0 and skills.harm_factor("bullet", "cru") == 1.0 and skills.shield_share("sniper") == 0.0, "The abilities are in service: every tree takes points, one of the three is in force and another can be put in force at will; without a level nothing can be bought, and without a rank nothing has an effect")
	# --- what they do
	skills.active = true
	skills.chosen = "breacher"
	var early: String = skills.barred("breacher_charge", totals)
	var bought := 0
	for id in ["breacher_armour", "breacher_armour", "breacher_armour", "breacher_charge", "breacher_plates"]:
		if skills.learn(id, totals):
			bought += 1
	var poor: bool = not skills.learn("breacher_plates", totals) and skills.barred("breacher_plates", totals) == "Kein Punkt frei"
	expect(early.begins_with("Erst 3 Punkte") and bought == 5 and poor and skills.spent("breacher") == 5 and skills.spent("sweeper") == 0 and skills.points_left(totals, "breacher") == 0 and skills.points_left(totals, "sweeper") == 5 and skills.points_left(totals, "hunter") == 5 and Skills.points(totals) == 5 and skills.rank("breacher_armour") == 3 and not skills.learn("breacher_armour", {"kills": 999999}), "Points open an ability rank by rank; the higher rows need points in their tree first, and what is spent in one tree leaves the other two their full number")
	# A shield and the sniper rifle.
	var bearer := game.spawn_enemy("cru_shield") as CruSoldier
	bearer.set_physics_process(false)
	bearer.position = Vector3(0, 0.05, 30.0)
	bearer.model.rotation.y = 0.0
	face(game, Vector3(0, 0.05, 22.0), PI)
	player.unlock("sniper")
	await frames(3)
	var sound: float = bearer.health
	skills.active = false
	player.climb = 0.0
	player.shot_cooldown = 0.0
	player.shoot()
	await frames(2)
	var stopped: bool = bearer.health == sound and bearer.blocks(Vector3.BACK)
	skills.active = true
	# The kick of the first shot has lifted the muzzle: level it again.
	face(game, Vector3(0, 0.05, 22.0), PI)
	player.climb = 0.0
	player.shot_cooldown = 0.0
	player.bolt_clock = -1.0
	player.shoot()
	await frames(2)
	expect(stopped and bearer.health < sound and not game.blasting and is_equal_approx(skills.shield_share("ak"), 0.75) and is_equal_approx(skills.shield_share("sniper"), 0.75), "With the breacher's ability against armour a bullet goes through a shield that stops it otherwise: a quarter of it for each rank")
	bearer.receive_hit(99999.0, Vector3.FORWARD)
	# Armour, and what the survivor takes.
	var elite := game.spawn_enemy("cru_elite") as CruSoldier
	elite.set_physics_process(false)
	elite.position = Vector3(4.0, 0.05, 30.0)
	await frames(2)
	var whole: float = elite.health
	elite.receive_hit(100.0, Vector3.RIGHT)
	var pierced: float = whole - elite.health
	elite.health = whole
	elite.receive_hit(100.0, Vector3.RIGHT, false, player)
	var plain: float = whole - elite.health
	elite.receive_hit(99999.0, Vector3.FORWARD)
	player.health = 100.0
	player.plate_level = 0
	player.armor = 0.0
	player.receive_damage(10.0, Vector3.INF, "bullet", "cru")
	expect(is_equal_approx(pierced, 90.0) and is_equal_approx(plain, 60.0) and is_equal_approx(player.health, 100.0 - 10.0 * 0.92) and is_equal_approx(skills.armour_left(), 0.25), "Armour stops less of the player's fire, and bullets hurt him less")
	# The other two trees, rank by rank.
	skills.reset()
	skills.ranks = {"sweeper_damage": 3, "sweeper_reload": 3, "sweeper_ammo": 2, "sweeper_head": 2, "sweeper_skin": 3, "hunter_filter": 2, "hunter_skin": 3, "hunter_damage": 2, "hunter_acid": 2}
	var mauler: Infected = game.spawn_enemy("mauler")
	mauler.set_physics_process(false)
	mauler.position = Vector3(-4.0, 0.05, 30.0)
	var crusher: Infected = game.spawn_enemy("charger")
	crusher.set_physics_process(false)
	crusher.position = Vector3(-8.0, 0.05, 30.0)
	await frames(2)
	player.mask_level = 2
	skills.chosen = "hunter"
	var filter: float = player.filter_capacity()
	var hunting: bool = is_equal_approx(skills.damage_factor(crusher, true), 1.16) and is_equal_approx(skills.harm_factor("", "special"), 0.7) and is_equal_approx(skills.harm_factor("gas", ""), 0.7) and is_equal_approx(skills.harm_factor("acid", ""), 0.6) and is_equal_approx(filter, 20.0 * 1.5) and is_equal_approx(skills.damage_factor(mauler, false), 1.0) and is_equal_approx(skills.harm_factor("", "common"), 1.0) and player.reserve_cap("rifle") == 180
	skills.chosen = "sweeper"
	player.mask_level = 0
	player.equip_weapon("rifle", true)
	player.ammo = 3
	player.reload_left = 0.0
	player.start_reload()
	var quick: float = player.reload_left
	player.reload_left = 0.0
	player.ammo = int(Survivor.WEAPONS.rifle.magazine)
	expect(hunting and is_equal_approx(skills.damage_factor(mauler, false), 1.24) and is_equal_approx(skills.damage_factor(mauler, true), 1.48) and is_equal_approx(skills.damage_factor(crusher, true), 1.0) and is_equal_approx(skills.harm_factor("", "common"), 0.76) and is_equal_approx(skills.harm_factor("", "special"), 1.0) and is_equal_approx(skills.harm_factor("acid", ""), 1.0) and is_equal_approx(quick, float(Survivor.WEAPONS.rifle.reload_time) * 0.76) and player.reserve_cap("rifle") == 234, "The other abilities count rank by rank, and only those of the tree in force: harder hits, a thicker skin, a longer filter, quicker hands, deeper pockets")
	for foe in [mauler, crusher]:
		foe.receive_hit(99999.0, Vector3.FORWARD)
	# Taken back, with nothing left behind.
	skills.reset()
	skills.active = Skills.IN_SERVICE
	skills.adopt({"sweeper_damage": 9, "nonsense": 2})
	var taken: bool = skills.rank("sweeper_damage") == 3 and not skills.ranks.has("nonsense")
	skills.reset()
	expect(taken and skills.value("reload") == 0.0 and player.reserve_cap("rifle") == 180 and game.profile.skills.is_empty(), "Taken back, the abilities leave no trace; what the profile holds is checked before it is taken in")
	# --- the M4A4 is the starting rifle: a model with a magazine and iron sights of its own
	player.equip_weapon("rifle", true)
	var m4: Node3D = player.weapon
	var m4_gun: Dictionary = WeaponView.GUNS.rifle
	var irons := m4.find_child("Sights", true, false) as Node3D
	var over_irons: Vector3 = WeaponView.VIEWS.rifle.aim
	var lined: bool = is_equal_approx(over_irons.y, -((m4_gun.mount as Vector3).y + float(m4_gun.irons))) and over_irons.x == 0.0
	player.fit("rifle", "reddot")
	var folded: bool = irons != null and not irons.visible and (m4.get_node("Mod_reddot") as Node3D).visible and WeaponView.sight_aim("rifle", "reddot").y <= over_irons.y + 0.0005
	player.fit("rifle", "reddot")
	expect(str(Survivor.WEAPONS.rifle.label) == "M4A4" and m4.get_node_or_null("Magazine") != null and m4.get_node_or_null("Support") != null and irons != null and irons.visible and lined and folded and (WeaponView.reload_step("rifle", 0.38).magazine as Vector3).length() > 0.2 and Survivor.ATTACHMENTS.has("rifle"), "The starting rifle is the M4A4: its magazine leaves the gun, the eye looks through its iron sights, and they fold away under a fitted sight")
	# --- five kinds of dead bodies, and model trees at the edge of the open yard
	var kinds := {}
	var complete := true
	for x in range(40):
		kinds[MissionDirector.corpse_at(Vector3(x * 0.5, 0, 20.0 + x * 1.5))] = true
	for entry in MissionDirector.CORPSES:
		complete = complete and ResourceLoader.exists(str(entry.scene)) and (entry.back as Vector3).y > 0.2 and (entry.case as Vector3).y > 0.15
	var holder := Node3D.new()
	game.add_child(holder)
	var spot := Vector3.ZERO
	for x in range(200):
		if MissionDirector.CORPSES[MissionDirector.corpse_at(Vector3(x * 0.5, 0, 30.0))].has("loose"):
			spot = Vector3(x * 0.5, 0, 30.0)
	var anchors: Dictionary = game.mission._body(holder, spot)
	var beside: bool = holder.get_node_or_null("Case") != null and anchors.has("loose") and absf((holder.get_node("Case") as Node3D).position.x - (anchors.case as Vector3).x) < 0.001
	holder.queue_free()
	expect(MissionDirector.CORPSES.size() == 5 and kinds.size() == 5 and complete and beside and not CabinMap.OUTER_FENCE and cabin.model_trees >= 60 and cabin.tree_kinds == CabinMap.TREE_MODELS.size() and cabin.tree_kinds >= 7, "Five kinds of dead lie on the farm, the new ones with a case stood beside them; the yard has no fence, and %d trees at its edge are models of %d kinds" % [cabin.model_trees, cabin.tree_kinds])
	# --- the machine gun
	var owned: bool = player.unlock("mg")
	var mg: Node3D = player.weapon
	expect(owned and player.current_weapon == "mg" and player.ammo == 100 and player.max_reserve() == 400 and int(Survivor.WEAPONS.mg.slot) == int(Survivor.WEAPONS.minigun.slot) and Survivor.ORDER.has("mg") and str(Survivor.WEAPONS.mg.group) == "heavy" and mg.get_node_or_null("Magazine") != null and mg.find_child("Feed", true, false) != null and game.sounds.recorded.get("mg", false), "The machine gun carries a hundred rounds in its box and four boxes more, and shares its key with the minigun")
	# --- the M21E, the second machine gun (its id is mg2): its drum has textures of its own
	# and comes off whole. Its front post stands lower than its rear sight, so it is tipped up
	# a little when aimed.
	var mg2_owned: bool = player.unlock("mg2")
	var mg2_full: bool = player.ammo == 75 and player.max_reserve() == 300
	var mg2: Node3D = player.weapon
	var mg2_gun: Dictionary = WeaponView.GUNS.mg2
	var mg2_aim: Vector3 = WeaponView.VIEWS.mg2.aim
	var mg2_lined: bool = absf(mg2_aim.y + (mg2_gun.mount as Vector3).y + float(mg2_gun.irons)) < 0.005 and float((WeaponView.VIEWS.mg2.aim_angles as Vector3).x) > 0.0 and mg2_aim.x == 0.0 and (WeaponView.VIEWS.mg2.muzzle as Vector3).is_equal_approx((mg2_gun.mount as Vector3) + (mg2_gun.muzzle as Vector3))
	var mg2_drum := mg2.get_node_or_null("Magazine") as Node3D
	var mg2_paint := false
	# The drum hangs as a drum does: its own axis along the barrel (so it is wider across the
	# gun than it is deep along it), in the middle under the gun, forward of the pistol grip.
	var mg2_hung := false
	if mg2_drum != null:
		var mg2_body := mg2.find_child("Body", true, false) as MeshInstance3D
		var mg2_shell := mg2_drum.find_child("*", true, false) as MeshInstance3D
		if mg2_body != null and mg2_shell != null:
			var mg2_skin := mg2_shell.get_surface_override_material(0) as BaseMaterial3D
			mg2_paint = mg2_skin != null and mg2_skin.albedo_texture != null and mg2_skin != mg2_body.get_surface_override_material(0)
			var mg2_box: AABB = mg2_shell.transform * mg2_shell.get_aabb()
			mg2_hung = mg2_box.size.x > 0.15 and mg2_box.size.x > mg2_box.size.z * 1.3 and absf(mg2_box.get_center().x) < 0.01 and mg2_box.end.z < (mg2_gun.mount as Vector3).z and mg2_box.end.y < (mg2_gun.mount as Vector3).y + float(mg2_gun.rail)
	# What the player reads of it: its name, in the hand and on the shop's list of heavy
	# weapons, where it stands right after the machine gun.
	var mg2_named: bool = str(Survivor.WEAPONS.mg2.label) == "M21E" and player.weapon_label() == "M21E" and str(Survivor.WEAPONS.mg.label) == "MASCHINENGEWEHR" and Survivor.ORDER.find("mg2") == Survivor.ORDER.find("mg") + 1 and str(Survivor.WEAPONS.mg2.group) == "heavy" and str(SurvivalHUD.SHOP_NOTES.get("mg2", "")).contains("Trommel")
	# The reload: the drum leaves the gun, and a full one comes back.
	player.ammo = 5
	player.start_reload()
	var mg2_away := 0.0
	for i in range(int(float(Survivor.WEAPONS.mg2.reload_time) * 60.0) + 20):
		await get_tree().physics_frame
		if mg2_drum != null:
			mg2_away = maxf(mg2_away, mg2_drum.position.length())
	expect(mg2_owned and player.current_weapon == "mg2" and mg2_full and mg2_named and Survivor.kind_of("mg2") == "heavy" and mg2_drum != null and mg2_lined and mg2_paint and mg2_hung and (WeaponView.reload_step("mg2", 0.38).magazine as Vector3).length() > 0.2 and mg2_away > 0.2 and mg2_drum.position.length() < 0.001 and player.ammo == 75 and bool(game.sounds.recorded.get("mg2", false)) and float(Survivor.WEAPONS.mg2.damage) > float(Survivor.WEAPONS.mg.damage) and int(Survivor.WEAPONS.mg2.magazine) < int(Survivor.WEAPONS.mg.magazine), "The M21E is a second machine gun beside the old one: 75 harder rounds in a drum with textures of its own, which hangs in the middle under the gun with its round faces to the muzzle and to the shooter and comes off when it is reloaded; it is aimed over its iron sights")
	game.team_enabled = true
	game.start_run()

## Puts every attacker of the running round down and takes the rest of it off the list.
## The lowest point of a body's skin as it is posed now (every third vertex).
func _mesh_low(body: InfectedVisual) -> float:
	var skel: Skeleton3D = body.skeleton
	var inst: MeshInstance3D = body.mesh_instance
	if inst == null or inst.skin == null:
		return NAN
	var skin: Skin = inst.skin
	var mats: Array = []
	for bind in range(skin.get_bind_count()):
		var bone := skin.get_bind_bone(bind)
		if bone < 0:
			bone = skel.find_bone(skin.get_bind_name(bind))
		mats.append(skel.get_bone_global_pose(bone) * skin.get_bind_pose(bind))
	var low := INF
	var to_world: Transform3D = skel.global_transform
	for surface in range(inst.mesh.get_surface_count()):
		var arrays: Array = inst.mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if verts.is_empty() or bones.is_empty():
			return NAN
		var per: int = bones.size() / verts.size()
		for v in range(0, verts.size(), 3):
			var at := Vector3.ZERO
			for k in range(per):
				var weight: float = weights[v * per + k]
				if weight > 0.0:
					at += ((mats[bones[v * per + k]] as Transform3D) * verts[v]) * weight
			low = minf(low, (to_world * at).y)
	return low

func _wipe(game: Node3D) -> void:
	game.spawn_queue.clear()
	for node in get_tree().get_nodes_in_group("infected"):
		(node as Infected).receive_hit(99999.0, Vector3.FORWARD)

## What came with v0.14: a blow with the weapon, fire, single shots, a weapon for each tree
## of abilities, upgrades for the squad, Nadja's thicker skin, more voices for the C.R.U.,
## soldiers who do not roll into walls, the endless night and the modifiers.
func _arsenal(game: Node3D) -> void:
	var player: Survivor = game.player
	var cabin: CabinMap = game.cabin
	var spots: Dictionary = cabin.points
	var skills: Skills = game.skills
	var stand := Vector3(0, 0.05, 22.0)
	game.profile.mode = "story"
	game.profile.modifiers = false
	game.team_enabled = false
	game.start_run()
	game.mission.plain()
	game.preparation_left = 9999.0
	game.gas.clear()
	skills.reset()
	# --- a blow with the weapon
	face(game, stand, PI)
	var near: Infected = game.spawn_enemy("mauler")
	near.position = stand + Vector3(0, 0, 1.5)
	var behind: Infected = game.spawn_enemy("mauler")
	behind.position = stand + Vector3(0, 0, -1.5)
	behind.set_physics_process(false)
	await frames(2)
	var sound: float = near.health
	var start: float = near.global_position.z
	player.melee()
	var struck: bool = near.held_left >= Survivor.MELEE_DAZE - 0.01 and near.knock.z > 2.0 and is_equal_approx(near.health, sound - Survivor.MELEE_DAMAGE)
	var spared: bool = behind.health == behind.max_health and behind.knock == Vector3.ZERO
	player.melee()
	var once: bool = player.melee_cooldown > 0.0 and is_equal_approx(near.health, sound - Survivor.MELEE_DAMAGE)
	await frames(24)
	var thrown: float = near.global_position.z - start
	expect(struck and spared and once and thrown > Survivor.MELEE_PUSH * 0.05 and near.held_left > 0.2 and InputMap.has_action("melee"), "A weapon bash damages and pushes the enemy in front, briefly staggers it and has a cooldown (%.1f m)" % thrown)
	# The heavy ones are held up, and nothing moves the Crusher.
	var giant: Infected = game.spawn_enemy("crusher")
	giant.set_physics_process(false)
	giant.position = stand + Vector3(34.0, 0, 6.0)
	await frames(2)
	giant.shove(Vector3.BACK, Survivor.MELEE_PUSH, Survivor.MELEE_DAZE, Survivor.MELEE_DAMAGE)
	giant.blown(Vector3.BACK, float(Survivor.WEAPONS.shotgun.push))
	expect(giant.knock == Vector3.ZERO and giant.held_left > 0.0 and giant.held_left < 1.0 and giant.health < giant.max_health and not Survivor.lets_shot_through(giant), "The Crusher is only held up for a moment by a blow, and not moved at all: not by a blast of shot either, and no shot goes on through it")
	_wipe(game)
	game.boss = null
	await frames(2)
	# --- the Molotov cocktail
	game.credits = 500
	player.position = (spots.shop as Vector3) + Vector3(0, 0.05, 0)
	game.interact()
	var sold: bool = game.buy_item("molotov") and int(player.items.molotov) == 1 and game.credits == 430 and game.item_price("squad_armor") == -1 and not game.buy_item("squad_armor")
	game.resume_run()
	face(game, stand, PI)
	await frames(2)
	var flight: PackedVector3Array = player.throw_path("molotov")
	player.throw_cooldown = 0.0
	player.throw("molotov")
	var waited := 0
	while game.fire.fires.is_empty() and waited < 300:
		await get_tree().physics_frame
		waited += 1
	var lit: bool = game.fire.fires.size() == 1 and int(player.items.molotov) == 0
	var center: Vector3 = game.fire.fires[0].pos if lit else stand
	var landed: bool = lit and flight.size() > 4 and Vector2(center.x - flight[flight.size() - 1].x, center.z - flight[flight.size() - 1].z).length() < 2.5
	var walker: Infected = game.spawn_enemy("mauler")
	walker.position = center + Vector3(0.6, 0.05, 0)
	walker.max_health = 400.0
	walker.health = 400.0
	walker.alert = true
	walker.held_left = 60.0
	await frames(40)
	# Two bites of the fire at the least in that time.
	var burnt: bool = walker.health < 370.0 and walker.burn_left > 0.0 and walker.flames != null and walker.flames.emitting
	# The fire bites whoever stands in it, the thrower as well.
	player.health = 100.0
	face(game, center + Vector3(0, 0.05, 0), 0.0)
	await frames(20)
	var scorched: bool = player.health < 100.0 and game.fire.burning_at(player.global_position)
	face(game, stand + Vector3(-20.0, 0, 0), PI)
	var kept: float = player.health
	walker.global_position = center + Vector3(9.0, 0.05, 0)
	var left: float = walker.health
	await frames(45)
	var burns_on: bool = walker.health < left and not game.fire.burning_at(walker.global_position) and player.health == kept
	if lit:
		game.fire.fires[0].left = 0.05
	await frames(8)
	expect(sold and landed and burnt and scorched and burns_on and game.fire.fires.is_empty() and InputMap.has_action("throw_molotov") and game.hud.tiles.has("molotov"), "A Molotov cocktail bursts where it strikes: the ground burns, enemies in it burn and burn on outside it, and the fire spares nobody who stands in it")
	_wipe(game)
	player.health = 100.0
	# --- five more weapons
	var arms := true
	for id in ["m14", "svd", "flamer", "nitro", "fifty"]:
		arms = arms and Survivor.WEAPONS.has(id) and Survivor.ORDER.has(id) and WeaponView.MODELS.has(id) and WeaponView.VIEWS.has(id) and ResourceLoader.exists(str(WeaponView.MODELS[id].scene)) and SurvivalHUD.SHOP_NOTES.has(id) and player.weapon_models.has(id) and game.sounds.clips.has(str(Survivor.WEAPONS[id].sound))
	var scoped: bool = Survivor.WEAPONS.svd.has("scope") and Survivor.WEAPONS.fifty.has("scope") and not Survivor.WEAPONS.m14.has("scope") and not Survivor.WEAPONS.nitro.has("scope")
	var heard := true
	for kind in ["m14", "svd", "fifty", "nitro", "melee", "molotov", "fire", "flamer"]:
		heard = heard and bool(game.sounds.recorded.get(kind, false))
	expect(arms and scoped and heard and (game.sounds.clips.melee as Array).size() == 3 and Survivor.ORDER.size() == Survivor.WEAPONS.size(), "Five more weapons: each has a model, a view, a sound and a line in the shop; their shots, the blow, the bottle and both fires are recordings")
	# A single shot for every pull of the trigger.
	player.unlock("m14")
	await frames(2)
	player.shot_cooldown = 0.0
	var rounds: int = player.ammo
	player.shoot()
	var held: bool = player.trigger_held and not player.trigger_free() and player.ammo == rounds - 1
	player.equip_weapon("rifle", true)
	var automatic: bool = player.trigger_free()
	player.equip_weapon("m14", true)
	await frames(2)
	# The double rifle breaks open while it is loaded.
	player.unlock("nitro")
	var hinge := player.weapon.find_child("Barrels", true, false) as Node3D
	player.ammo = 0
	player.start_reload()
	var dropped := 0.0
	for i in range(int(float(Survivor.WEAPONS.nitro.reload_time) * 60.0) + 12):
		await get_tree().physics_frame
		if hinge != null:
			dropped = minf(dropped, hinge.rotation.x)
	expect(hinge != null and dropped < -0.45 and absf(hinge.rotation.x) < 0.001 and player.ammo == 2 and player.reload_left <= 0.0, "The double rifle breaks open to be loaded and closes again (%d degrees)" % int(round(rad_to_deg(-dropped))))
	player.inventory.erase("nitro")
	player.equip_weapon("m14", true)
	expect(rounds == 20 and held and automatic and player.trigger_free() and not Survivor.WEAPONS.rifle.has("semi") and Survivor.WEAPONS.svd.get("semi", false), "The M14 fires one shot for every pull of the trigger; the carbine keeps firing")
	# --- a weapon for each tree of abilities
	game.credits = 9000
	game.wave = 2
	# Slings, so that what is bought here is carried and not traded in.
	player.extra_slots = 3
	player.position = (spots.shop as Vector3) + Vector3(0, 0.05, 0)
	game.interact()
	var shut: bool = not game.buy_weapon("flamer") and not game.buy_weapon("nitro") and not game.buy_weapon("fifty") and skills.weapon_barred("fifty") == "3 Punkte in BRECHER" and skills.weapon_barred("m14") == "" and game.credits == 9000
	skills.chosen = "sweeper"
	var early: bool = not game.buy_weapon("flamer") and skills.weapon_barred("flamer") == "3 Punkte in SÄUBERER"
	skills.ranks = {"sweeper_damage": 3}
	# Points in a tree that is not in force do not open its weapon.
	skills.chosen = "hunter"
	var resting: bool = not game.buy_weapon("flamer") and skills.weapon_barred("flamer") == "SÄUBERER nicht aktiv"
	skills.chosen = "sweeper"
	var first: bool = resting and game.buy_weapon("flamer") and not game.buy_weapon("fifty") and not game.buy_weapon("nitro") and player.current_weapon == "flamer"
	skills.reset()
	skills.chosen = "breacher"
	skills.ranks = {"breacher_armour": 2, "breacher_plates": 1}
	var others: bool = game.buy_weapon("fifty") and not game.buy_weapon("nitro") and game.buy_weapon("svd")
	skills.reset()
	skills.chosen = "hunter"
	skills.ranks = {"hunter_damage": 3}
	others = others and game.buy_weapon("nitro") and not game.buy_weapon("flamer")
	# The tree in force is changed at the counter, at once: its page has the three of them.
	skills.ranks = {"hunter_damage": 3, "sweeper_damage": 3}
	game.hud._open_tab("class")
	await frames(2)
	var tree_chips: Array = []
	for node in game.hud.modal.find_children("*", "Button", true, false):
		if (node as Button).text in ["SÄUBERER", "JÄGER", "BRECHER"]:
			tree_chips.append(node)
	var carried_then: Array = player.inventory.keys()
	var offered: bool = tree_chips.size() == 3 and game.may_switch_tree() and skills.chosen == "hunter" and skills.weapon_barred("flamer") == "SÄUBERER nicht aktiv"
	if tree_chips.size() == 3:
		(tree_chips[0] as Button).pressed.emit()
	await frames(2)
	var swapped: bool = offered and skills.chosen == "sweeper" and game.profile.skill_tree == "sweeper" and skills.rank("hunter_damage") == 3 and skills.rank("sweeper_damage") == 3 and player.inventory.keys() == carried_then and player.inventory.has("nitro") and skills.weapon_barred("flamer") == "" and skills.weapon_barred("nitro") == "JÄGER nicht aktiv" and is_equal_approx(skills.value("damage_common"), 0.24) and skills.value("damage_special") == 0.0
	game.hud._open_tab("weapons")
	game.resume_run()
	# Away from the counter, in the middle of the night, it stays as it is.
	var stayed: bool = not game.may_switch_tree() and not game.choose_tree("hunter") and skills.chosen == "sweeper"
	game.wave = 0
	skills.reset()
	game.profile.skill_tree = ""
	expect(swapped and stayed, "At the open shop counter the tree in force is changed at once: the abilities of the other tree count from then on and its weapon is the one on sale, every tree keeps its points and the survivor what he carries; in the middle of the night it cannot be changed")
	expect(shut and early and first and others and Skills.weapon_tree("flamer") == "sweeper" and Skills.weapon_tree("nitro") == "hunter" and Skills.weapon_tree("fifty") == "breacher" and Skills.weapon_tree("svd") == "", "Each tree of abilities has a weapon of its own, which the shop sells only while that tree is in force and three points are in it")
	# The .50 against a shield and against armour, with no ability at all.
	var bearer := game.spawn_enemy("cru_shield") as CruSoldier
	bearer.set_physics_process(false)
	bearer.position = Vector3(0, 0.05, 30.0)
	bearer.model.rotation.y = 0.0
	var elite := game.spawn_enemy("cru_elite") as CruSoldier
	elite.set_physics_process(false)
	elite.position = Vector3(6.0, 0.05, 30.0)
	var charger: Infected = game.spawn_enemy("charger")
	charger.set_physics_process(false)
	charger.position = Vector3(-6.0, 0.05, 30.0)
	var mauler: Infected = game.spawn_enemy("mauler")
	mauler.set_physics_process(false)
	mauler.position = Vector3(-10.0, 0.05, 30.0)
	face(game, stand, PI)
	player.unlock("fifty")
	await frames(3)
	var shielded: bool = bearer.blocks(Vector3.BACK)
	var whole: float = bearer.health
	player.climb = 0.0
	player.shot_cooldown = 0.0
	player.shoot()
	await frames(2)
	var through: bool = shielded and (bearer.dead or bearer.health < whole) and game.piercing == 1.0 and not game.blasting
	var sturdy: float = elite.health
	game.piercing = float(Survivor.WEAPONS.fifty.armour)
	elite.receive_hit(50.0, Vector3.RIGHT)
	game.piercing = 1.0
	var bare: float = sturdy - elite.health
	elite.health = sturdy
	elite.receive_hit(50.0, Vector3.RIGHT)
	var stopped: float = sturdy - elite.health
	expect(through and is_equal_approx(bare, 50.0) and is_equal_approx(stopped, 30.0) and is_equal_approx(elite.armour_gain(0.0), 1.0 / 0.6) and is_equal_approx(elite.armour_gain(1.0), 1.0), "The .50 goes through a shield and through armour by itself")
	expect(is_equal_approx(player._bonus(Survivor.WEAPONS.nitro, charger, false), 1.5) and is_equal_approx(player._bonus(Survivor.WEAPONS.nitro, mauler, false), 1.0) and is_equal_approx(player._bonus(Survivor.WEAPONS.fifty, charger, false), 1.0), "The double rifle is made for the special infected: half as much again against them")
	_wipe(game)
	await frames(2)
	# The flamethrower.
	var target: Infected = game.spawn_enemy("mauler")
	target.position = stand + Vector3(0, 0, 6.0)
	var aside: Infected = game.spawn_enemy("mauler")
	aside.position = stand + Vector3(6.0, 0, 1.0)
	for foe in [target, aside]:
		foe.max_health = 500.0
		foe.health = 500.0
		foe.alert = true
		foe.held_left = 60.0
	face(game, stand, PI)
	player.unlock("flamer")
	await frames(3)
	var tank: int = player.ammo
	player.shot_cooldown = 0.0
	player.shoot()
	await frames(2)
	var alight: bool = target.health < 500.0 and target.burn_left > 0.0 and aside.health == 500.0 and aside.burn_left <= 0.0 and player.ammo == tank - 1 and player.flame_stream != null and player.flame_stream.emitting
	await frames(16)
	expect(tank == 150 and alight and not player.flame_stream.emitting and not player.flame_voice.playing, "The flamethrower scorches what stands in its stream and sets it alight; what stands beside it is spared, and the stream stops with the trigger")
	_wipe(game)
	# --- Nadja takes more, and is hunted less
	game.story._free_nadja()
	var nadja: Teammate = game.story.nadja
	await frames(2)
	face(game, stand, PI)
	nadja.global_position = stand + Vector3(6.0, 0, 0)
	var between: Vector3 = stand + Vector3(4.0, 0, 0)
	var chosen: Node3D = game.nearest_survivor(between)
	var close: Node3D = game.nearest_survivor(stand + Vector3(5.5, 0, 0))
	nadja.receive_damage(100.0)
	expect(is_equal_approx(nadja.max_health, StoryDirector.NADJA_HEALTH) and float(StoryDirector.NADJA_HEALTH) > 200.0 and chosen == player and close == nadja and not nadja.down and is_equal_approx(nadja.health, StoryDirector.NADJA_HEALTH - 100.0 * Teammate.ARMOUR), "Nadja takes far more than the squad does, and the hunters go for the others first unless she is much nearer")
	game.story.clear()
	# --- more voices for the C.R.U.
	var voices := {}
	for id in range(8):
		var recruit := CruSoldier.new()
		recruit.net_id = id
		voices[recruit.voice()] = true
		recruit.free()
	var written := true
	for cue in ["contact", "frag", "gas", "flank", "cover", "man_down", "retreat", "push", "medic", "taunt", "lost", "hit", "suppress"]:
		for speaker in CruSoldier.VOICES:
			written = written and (Radio.BARKS[cue] as Dictionary).has(speaker) and str(Radio.NAMES[speaker]) == "C.R.U." and str(Radio.bark(speaker, cue).sound) != ""
	# A voice that has not recorded a line leaves it to the first voice of the unit.
	var trooper := game.spawn_enemy("cru_assault") as CruSoldier
	trooper.set_physics_process(false)
	trooper.position = Vector3(0, 0.05, 30.0)
	await frames(2)
	var hidden: Array = []
	for i in range((Radio.BARKS.contact.cru3 as Array).size()):
		hidden.append("%scru3/contact_%d.ogg" % [Radio.VOICE_FOLDER, i + 1])
		Radio.known[hidden[-1]] = false
	game.bark_until.clear()
	var spoken: bool = game.bark(trooper, "cru3", "contact")
	var turn: bool = not game.bark(trooper, "cru", "contact")
	for path in hidden:
		Radio.known.erase(path)
	game.bark_until.clear()
	expect(voices.size() == 4 and CruSoldier.VOICES.size() == 4 and written and spoken and turn, "The soldiers of the C.R.U. have four recorded voices, one for good each; a line a voice has not recorded is left to the first, and they still take turns")
	# --- more ways for a soldier to go down, and each of them ends on the ground
	var falls: Array = SoldierVisual.FALLS + SoldierVisual.DEATHS
	var hips := Vector2(INF, -INF)
	var lowest := INF
	var highest := -INF
	var odd := ""
	var played := 0
	for look in ["cru", "cru2", "cru3", "cru_heavy", "cru_lead", "cruelite"]:
		for clip in falls:
			var body := CruVisual.new()
			body.kind = look
			game.add_child(body)
			body.position = Vector3(60.0, 0.0, 80.0)
			for step in range(6):
				body.animate(1.0 / 30.0, 0.0)
			body.die(str(clip))
			if body.soldier.legs.current_animation.ends_with(str(clip)):
				played += 1
			for step in range(170):
				body.animate(1.0 / 30.0, 0.0)
			var bones: Skeleton3D = body.soldier.skeleton
			var low := INF
			for bone in range(bones.get_bone_count()):
				low = minf(low, (bones.global_transform * bones.get_bone_global_pose(bone).origin).y)
			var hip: float = (bones.global_transform * bones.get_bone_global_pose(int(body.soldier.rig.pelvis.index)).origin).y
			var head: float = body.head_position().y
			hips = Vector2(minf(hips.x, hip), maxf(hips.y, hip))
			lowest = minf(lowest, low)
			highest = maxf(highest, head)
			if low < -0.2 or hip < 0.03 or hip > 0.5 or head > 0.75:
				odd += " %s/%s (lowest %.2f, hips %.2f, head %.2f)" % [look, clip, low, hip, head]
			body.free()
	expect(falls.size() == 18 and played == 108 and odd == "", "A soldier has eighteen ways to go down, and every one of them ends on the ground: hips %.2f to %.2f m up, head at most %.2f m, nothing lower than %.2f m%s" % [hips.x, hips.y, highest, lowest, odd])
	var picked := {}
	var known := true
	for i in range(300):
		var fall: String = (trooper.model as CruVisual).pick_death(i % 4 == 0, i % 3 == 0, [-0.8, 0.0, 0.8][i % 3], i % 5 == 0)
		picked[fall] = true
		known = known and falls.has(fall)
	expect(picked.size() >= 15 and known, "Which fall it is depends on where the shot came from (%d of them turned up)" % picked.size())
	# --- the infected: every fall a build may do ends on the ground, bones and skin
	InfectedVisual._prepare_source()
	var recorded: Array = []
	for table in [InfectedVisual.source.clips, InfectedVisual.more.clips]:
		for clip in table:
			if bool(table[clip].fall) and str(table[clip].set) == "zombie":
				recorded.append(clip)
	var pooled := true
	for pool in InfectedVisual.DEATHS:
		for clip in InfectedVisual.DEATHS[pool]:
			pooled = pooled and recorded.has(clip)
	var sunk := ""
	var deepest := 0.0
	var bodies := 0
	var doable := true
	var flung := 0
	for kind in InfectedVisual.KINDS:
		var build: Dictionary = InfectedVisual.KINDS[kind]
		# The Charger never lies down: it bursts - in either of its two bodies.
		if str(build.set) != "zombie" or kind in ["charger", "boomer2"]:
			continue
		var size: float = float(build.height) / 1.78
		var asked := false
		for clip in recorded:
			if build.has("deaths") and not (build.deaths as Array).has(clip):
				continue
			var body := InfectedVisual.new()
			body.kind = kind
			game.add_child(body)
			body.position = Vector3(60.0, 0.0, 80.0)
			for step in range(6):
				body.animate(1.0 / 30.0, 0.0)
			body.die(str(clip))
			var playing: bool = body.player.current_animation == str(clip)
			for step in range(150):
				body.animate(1.0 / 30.0, 0.0)
			var bones: Skeleton3D = body.skeleton
			var low := INF
			for bone in range(bones.get_bone_count()):
				low = minf(low, (bones.global_transform * bones.get_bone_global_pose(bone).origin).y)
			var hip: float = (bones.global_transform * bones.get_bone_global_pose(int(body.rig.pelvis.index)).origin).y
			var head: float = body.head_position().y
			var skin: float = _mesh_low(body)
			deepest = minf(deepest, skin)
			bodies += 1
			if not playing or low < -0.2 * size or hip < 0.03 * size or hip > 0.5 * size or head > 0.75 * size or not skin >= -0.16:
				sunk += " %s/%s (bones %.2f, hips %.2f, head %.2f, skin %.2f)" % [kind, clip, low, hip, head, skin]
			if not asked:
				asked = true
				# What it picks, it can do; a hit far harder than it took throws it back.
				for i in range(60):
					var fall: String = body.pick_death(i % 4 == 0, i % 3 == 0, [-0.8, 0.0, 0.8][i % 3], i % 5 == 0)
					doable = doable and body.player.has_animation(fall) and (not build.has("deaths") or (build.deaths as Array).has(fall))
				for i in range(20):
					if body.pick_death(false, false, 0.0, true) == "death_fly_back":
						flung += 1
			body.free()
	expect(recorded.size() == 18 and InfectedVisual.MORE.size() == 6 and pooled and bodies > 130 and sunk == "" and doable and flung >= 30, "The infected have eighteen falls, six of them recorded on another rig; every one a build may do ends on the ground (%d bodies, skin at most %.2f m deep)%s, and a hit far harder than it took often throws a body back" % [bodies, -deepest, sunk])
	# --- the roll is played where the body is: the clip itself carries nobody away
	var roller := SoldierVisual.new()
	roller.look = "cru"
	game.add_child(roller)
	roller.position = Vector3(60.0, 0.0, 84.0)
	for step in range(5):
		roller.animate(1.0 / 60.0, Vector3.ZERO, false, false)
	var hip_bone: int = roller.rig.pelvis.index
	var hip_rest: Vector3 = roller.skeleton.global_transform * roller.skeleton.get_bone_global_pose(hip_bone).origin
	roller.roll(CruSoldier.ROLL_SECONDS)
	var carried := 0.0
	for step in range(int(CruSoldier.ROLL_SECONDS * 60.0) - 2):
		roller.animate(1.0 / 60.0, Vector3.ZERO, false, false)
		var hip_now: Vector3 = roller.skeleton.global_transform * roller.skeleton.get_bone_global_pose(hip_bone).origin
		carried = maxf(carried, Vector2(hip_now.x - hip_rest.x, hip_now.z - hip_rest.z).length())
	roller.free()
	expect(carried < 0.15, "The roll is played where the soldier's body is: its clip carries the model no further than %.2f m from it" % carried)
	# --- no roll without room for it
	trooper.prey = player
	face(game, stand, PI)
	var stair: Dictionary = cabin.stairs[0]
	var flight_middle: Vector3 = ((stair.foot as Vector3) + (stair.head as Vector3)) * 0.5
	trooper.global_position = flight_middle
	trooper.threatened(true)
	var stays: bool = cabin.on_stairs(flight_middle) and trooper.roll_left <= 0.0
	trooper.global_position = Vector3(0, 0.05, 30.0)
	await frames(2)
	trooper.threatened(true)
	var rolls: bool = not cabin.on_stairs(trooper.global_position) and trooper.roll_left > 0.0
	# Between two walls that are closer than a roll is long.
	trooper.roll_left = 0.0
	trooper.global_position = (spots.stair_hall as Vector3) + Vector3(0, 0.05, 0)
	await frames(2)
	var room := 0
	for way in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		if trooper._room_to_roll(way):
			room += 1
	expect(stays and rolls and room < 4, "A soldier throws himself aside in the open, never on a flight of stairs and never towards a wall (%d of 4 ways free in the stair hall)" % room)
	_wipe(game)
	# --- upgrades for the squad
	game.team_enabled = true
	game.start_run()
	game.mission.plain()
	game.preparation_left = 9999.0
	game.credits = 2000
	player.position = (spots.shop as Vector3) + Vector3(0, 0.05, 0)
	game.interact()
	var mate: Teammate = game.team[0]
	var price: int = game.item_price("squad_armor")
	game.bark_until.clear()
	game.talk_until = 0
	for one in game.team:
		Radio.last.erase(one.look + "/gear_up")
	var kit: bool = game.buy_item("squad_armor") and game.buy_item("squad_ammo") and game.buy_item("squad_ammo")
	var said_gear := false
	for one in game.team:
		said_gear = said_gear or Radio.last.has(one.look + "/gear_up")
	expect(said_gear, "Somebody of the squad says so when an upgrade for the squad is bought")
	var outfit: bool = is_equal_approx(mate.max_health, 130.0) and is_equal_approx(mate.health, 130.0) and is_equal_approx(mate.damage_factor, 1.4) and is_equal_approx(game.team[1].max_health, 130.0)
	game.buy_item("squad_ammo")
	var full: bool = game.item_price("squad_ammo") == -1 and not game.buy_item("squad_ammo") and int(game.squad_levels.squad_ammo) == 3
	game.resume_run()
	mate.receive_damage(100.0)
	var hurt: float = mate.health
	mate.revive(true)
	expect(price == 180 and kit and outfit and full and game.credits == 2000 - 180 - 180 - 300 - 450 and is_equal_approx(hurt, 130.0 - 100.0 * Teammate.ARMOUR) and is_equal_approx(mate.health, 130.0), "The shop upgrades the squad: more health and harder hits, level by level")
	game.start_run()
	expect(int(game.squad_levels.squad_armor) == 0 and int(game.squad_levels.squad_ammo) == 0 and is_equal_approx(game.team[0].max_health, 100.0) and is_equal_approx(game.team[0].damage_factor, 1.0), "A new night starts with a squad as it was")
	# --- points are spent, kept and taken back
	var career: Dictionary = game.profile.totals.duplicate()
	for key in game.profile.totals:
		game.profile.totals[key] = 0
	game.profile.totals.victories = 3
	# (Two points at this level: two for each tree.)
	game.state = "menu"
	var learnt: bool = game.learn_skill("sweeper_damage") and game.profile.skill_tree == "sweeper" and game.learn_skill("hunter_damage") and game.learn_skill("sweeper_damage") and not game.learn_skill("sweeper_damage") and int(game.profile.skills.get("sweeper_damage", 0)) == 2 and int(game.profile.skills.get("hunter_damage", 0)) == 1 and skills.chosen == "sweeper" and skills.points_left(game.profile.totals, "sweeper") == 0 and skills.points_left(game.profile.totals, "hunter") == 1 and skills.points_left(game.profile.totals, "breacher") == 2 and game.choose_tree("hunter") and game.profile.skill_tree == "hunter" and skills.spent() == 3
	# The points of one tree back: the other keeps its own, and the tree in force stays so.
	game.reset_skills("sweeper")
	var one_back: bool = skills.spent("sweeper") == 0 and skills.rank("hunter_damage") == 1 and skills.chosen == "hunter" and game.profile.skill_tree == "hunter" and not game.profile.skills.has("sweeper_damage") and int(game.profile.skills.get("hunter_damage", 0)) == 1 and skills.points_left(game.profile.totals, "sweeper") == 2
	game.reset_skills()
	var returned: bool = skills.ranks.is_empty() and skills.chosen == "" and game.profile.skills.is_empty() and game.profile.skill_tree == "" and skills.points_left(game.profile.totals, "sweeper") == 2
	# A profile saved while the trees shared one pool: its points stay where they were put,
	# and the other two trees have as many free as the level gives.
	var old := Skills.new()
	old.adopt({"sweeper_damage": 1, "hunter_damage": 1}, "")
	var carried_over: bool = old.rank("sweeper_damage") == 1 and old.rank("hunter_damage") == 1 and old.chosen == "sweeper" and old.points_left(game.profile.totals, "sweeper") == 1 and old.points_left(game.profile.totals, "hunter") == 1 and old.points_left(game.profile.totals, "breacher") == 2 and old.barred("breacher_armour", game.profile.totals) == "" and old.barred("sweeper_reload", game.profile.totals) == ""
	game.state = "playing"
	game.profile.totals = career
	expect(learnt and one_back and returned and carried_over, "A point counts in all three trees: each has the full number to itself (the first spent puts its tree in force); they are kept in the profile, the points of one tree are taken back for nothing, and an old profile keeps its points and has the rest free")
	# --- the endless night
	game.team_enabled = false
	game.profile.mode = "endless"
	game.start_run()
	var open: bool = game.endless and not game.story.enabled and game.mission.plan.size() == game.ROUNDS.size() and game.opening_note().begins_with("Endlosmodus")
	# The rounds past the tenth are planned as the night goes; here they are plain ones.
	while game.mission.plan.size() < 12:
		game.mission.plan.append(game.mission._plan_round(game.mission.plan.size(), MissionDirector.NO_END))
	game.mission.plain()
	game.wave = game.ROUNDS.size() + 1
	game.phase = "preparing"
	game.begin_wave()
	var twelfth: Dictionary = game.roster_of(12)
	var beyond: bool = game.wave == 12 and game.phase == "wave" and game.mission.plan.size() >= 12 and int(twelfth.mauler) == 26 and int(twelfth.crusher) == 1 and int(game.roster_of(11).crusher) == 0 and int(game.roster_of(20).crusher) == 2 and game.roster_of(3) == game.ROUNDS[2] and game.spawn_queue.size() >= 50 and game.mission.opening_cue() != "round_final"
	_wipe(game)
	game.boss = null
	game.complete_wave()
	game.hud._process(0.1)
	var goes_on: bool = game.state == "playing" and game.phase == "preparing" and game.hud.wave_label.text == "ENDLOS  ·  RUNDE 12"
	var late: Infected = game.spawn_enemy("mauler")
	var paced: bool = late.max_health > 150.0
	game.wave = 40
	var later: Infected = game.spawn_enemy("mauler")
	paced = paced and later.max_health > late.max_health * 2.0 and later.speed < (2.45 + 0.07 * 19) * 1.09
	game.wave = 12
	_wipe(game)
	var plain_before: int = game.profile.best(game.level).size()
	game.finish(false)
	var filed: bool = game.state == "lose" and game.profile.best(Profile.board(game.level, "endless")).size() == 1 and game.profile.best(game.level).size() == plain_before and int(game.profile.best(Profile.board(game.level, "endless"))[0].round) == 12 and game.last_gain.has("xp")
	game.profile.runs.erase(Profile.board(game.level, "endless"))
	game.profile.mode = "story"
	expect(open and beyond and goes_on and paced and filed, "The endless night has no story and no last round: the rounds grow on past the tenth, and the night is filed under a list of its own")
	# --- modifiers
	game.profile.modifiers = true
	game.start_run()
	game.mission.plain()
	game.phase = "preparing"
	game.begin_wave()
	var plain_first: bool = game.modifiers_on and game.modifier == "" and game.rules == Profile.DIFFICULTIES[game.level]
	_wipe(game)
	game.complete_wave()
	var seen := {}
	var fitting := true
	var twice := false
	var before := ""
	for i in range(7):
		game.phase = "preparing"
		game.begin_wave()
		seen[game.modifier] = true
		twice = twice or game.modifier == before
		before = game.modifier
		game.hud._process(0.1)
		fitting = fitting and game.modifier != "" and game.wave >= int(game.MODIFIERS[game.modifier].from) and game.hud.detail_label.text.begins_with("MODIFIKATION") and game.hud.detail_label.text.contains(str(game.MODIFIERS[game.modifier].label)) and game.modifier_note() != "" and not game.modifier_note().contains("%s")
		_wipe(game)
		game.boss = null
		game.complete_wave()
		fitting = fitting and game.modifier == "" and game.rules == Profile.DIFFICULTIES[game.level]
	expect(plain_first and fitting and not twice and seen.size() >= 3 and game.wave == 8, "With modifiers on, every round after the first brings one and says so; none comes twice in a row, and the round's end takes it back (%s)" % str(seen.keys()))
	# What they do.
	var base: Dictionary = Profile.DIFFICULTIES[game.level]
	game._set_modifier("horde")
	var doubled: bool = is_equal_approx(float(game.rules.horde), 2.0 * float(base.horde)) and is_equal_approx(float(game.rules.harm), float(base.harm))
	game._set_modifier("tough")
	var brute: Infected = game.spawn_enemy("mauler")
	var hard: bool = is_equal_approx(brute.max_health, 1.5 * (95.0 + 7.0 * (game.wave - 1)))
	game._set_modifier("fast")
	var quick: bool = is_equal_approx(float(game.rules.pace), 1.22 * float(base.pace))
	game._set_modifier("pack", "ripper")
	var named: bool = game.modifier_note() == "Dreimal so viele Ripper wie sonst."
	game._set_modifier("loot")
	var purse: int = game.credits
	brute.receive_hit(99999.0, Vector3.FORWARD)
	var paid: bool = game.credits == purse + 2 * int(Infected.TYPES.mauler.reward)
	game._set_modifier("nonsense")
	expect(doubled and hard and quick and named and paid and game.modifier == "" and game.rules == base and game.MODIFIERS.size() == 9, "A modifier changes the rules of its round: a bigger horde, tougher or faster enemies, a pack of one kind, richer loot")
	game.profile.modifiers = false
	game.team_enabled = true
	game.start_run()

## Carrying limits, the single primary sling, trading in, keys
## by kind, the syringe, ducking, a round's end that heals and resupplies, and one shield
## bearer at a time.
func _loadout(game: Node3D) -> void:
	var player: Survivor = game.player
	var spots: Dictionary = game.cabin.points
	var stand := Vector3(0, 0.05, 22.0)
	game.profile.mode = "story"
	game.profile.modifiers = false
	game.team_enabled = false
	game.start_run()
	game.mission.plain()
	game.preparation_left = 9999.0
	game.skills.reset()
	# --- three kinds of weapon
	var keyed := true
	var kinds := {}
	for id in Survivor.ORDER:
		var kind := Survivor.kind_of(id)
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		keyed = keyed and int(Survivor.WEAPONS[id].slot) == int({"primary": 1, "secondary": 2, "heavy": 3}[kind]) and int(Survivor.KINDS.primary.key) == 1 and int(Survivor.KINDS.heavy.key) == 2 and int(Survivor.KINDS.secondary.key) == 3
	expect(keyed and int(kinds.primary) == 12 and int(kinds.secondary) == 6 and int(kinds.heavy) == 10 and Survivor.kind_of("flamer") == "heavy" and Survivor.kind_of("shotgun") == "primary" and Survivor.kind_of("revolver") == "secondary", "Every weapon is a primary, a secondary or a heavy one, including the three new sidearms , the HORNISSE, the WIRBEL and the FALKE")
	# --- two issued primary slots; a third trades in a chosen primary
	game.credits = 1000
	player.position = (spots.shop as Vector3) + Vector3(0, 0.05, 0)
	# (The shop opens on the list it was left on.)
	game.hud.shop_tab = "weapons"
	game.interact()
	# The picture of the weapon that is picked as the shop opens: its camera stands where the
	# weapon fills the picture, although the shop was not laid out yet when it was picked.
	await frames(3)
	var shop_show: WeaponShow = game.hud.counter.stage
	expect(shop_show.shown == "rifle" and shop_show.is_visible_in_tree() and shop_show.size.x > 200.0 and shop_show.camera.position.length() > 0.5 and shop_show.camera.position.length() < 5.0, "The shop shows the picture of the first weapon of its list as it opens (its camera stands %.1f m from it)" % shop_show.camera.position.length())
	var first_cost: int = game.weapon_cost("ak")
	var swapped: bool = game.buy_weapon("ak") and player.inventory.has("ak") and player.inventory.has("rifle") and player.current_weapon == "ak" and game.credits == 700
	var beside: bool = player.inventory.has("pistol") and game.buy_weapon("sniper") and player.inventory.size() == 4 and game.credits == 700 - 450
	var offer: int = game.weapon_cost("p90", "ak")
	var goes: String = player.to_replace("p90")
	player.equip_weapon("sniper", true)
	var traded: bool = game.buy_weapon("p90", "ak") and not player.inventory.has("ak") and player.inventory.has("rifle") and player.inventory.has("sniper") and player.current_weapon == "p90" and game.credits == 250 + 50
	player.drop_weapon("rifle")
	# The carbine everybody starts with can be had back for nothing.
	game.hud._open_tab("weapons")
	var listed := false
	for node in game.hud.counter.row_buttons:
		listed = listed or ((node as Button).text == "M4A4" and str(game.hud.counter.weapon_state("rifle")[0]) == "0 ◈")
	var back: bool = game.buy_weapon("rifle") and player.inventory.has("rifle") and player.inventory.has("p90") and game.credits == 300
	expect(first_cost == 300 and swapped and beside and offer == 100 - 150 and goes == "rifle" and traded and listed and back and game.trade_in("sniper") == 225 and game.trade_in("rifle") == 0, "Two primary weapons fit without a sling; the third trades in the chosen primary, while the heavy weapon and fallback pistol stay")
	player.drop_weapon("p90")
	# The keys.
	player._select_slot(3)
	var sidearm: String = player.current_weapon
	player._select_slot(2)
	var heavy: String = player.current_weapon
	player._select_slot(1)
	var primary: String = player.current_weapon
	player._select_slot(7)
	player._cycle(1)
	var wheel: String = player.current_weapon
	var key_inventory: Dictionary = player.inventory.duplicate(true)
	var key_slots: int = player.extra_slots
	# --- the number keys by group: 1 primary, 2 heavy, 3 sidearms, 4 what is thrown
	var key_blank := {"ammo": 5, "reserve": 10, "level": 0}
	var key_items: Dictionary = player.items.duplicate()
	player.extra_slots = 3
	player.inventory = {"rifle": key_blank.duplicate(), "ak": key_blank.duplicate(), "sniper": key_blank.duplicate(), "mg": key_blank.duplicate()}
	player.equip_weapon("rifle", true)
	player.last_of = {"primary": "rifle"}
	for key_item in Survivor.THROWABLES:
		player.items[key_item] = 0
	player.items.molotov = 1
	player.items.heal = 1
	player.put_away()
	player.last_throw = "grenade"
	player.throw_cooldown = 0.0
	var key_walk: Array = []
	for key_press in [1, 1, 1, 2, 2, 1, 2]:
		player._select_slot(key_press)
		key_walk.append(player.current_weapon)
	# No sidearm: 3 takes the throwables as 4 does; the weapon stays what it was.
	var key_throws: Array = []
	for key_press in [3, 4, 4]:
		player._select_slot(key_press)
		key_throws.append("%s/%s/%s" % [player.throw_kind, str(player.throw_in_hand), player.current_weapon])
	var key_lines: Array = game.hud.group_lines()
	var key_shown: bool = key_lines.size() == 4 and str(key_lines[0].key) == "1" and str(key_lines[1].kind) == "heavy" and str(key_lines[1].key) == "2" and str(key_lines[2].kind) == "secondary" and bool(key_lines[2].empty) and str(key_lines[3].key) == "4" and bool(key_lines[3].held) and not bool(key_lines[1].held) and int(key_lines[0].more) == 1 and str(key_lines[0].text).contains("+1") and str(key_lines[0].text).contains("AK-47") and int(key_lines[3].more) == 1
	# A weapon's key puts the throwable away without stepping on; 4 comes back to the last one.
	player._select_slot(2)
	var key_back: bool = player.current_weapon == "mg" and not player.throw_in_hand and player.throw_kind == "" and bool(game.hud.group_lines()[1].held)
	player._select_slot(4)
	player._select_slot(4)
	var key_again: bool = player.throw_kind == "heal" and player.throw_in_hand
	# The trigger throws what is in the hand.
	# (By the survivor's own steps: the shop is open here and the night stands still.)
	player._hold_throw(0.02)
	var key_waits: bool = player.throw_kind == "heal" and player.throw_swing < 0.0
	Input.action_press("fire")
	player._hold_throw(0.02)
	player._hold_throw(Survivor.THROW_SWING + 0.02)
	Input.action_release("fire")
	player._hold_throw(0.02)
	var key_thrown: bool = key_waits and int(player.items.heal) == 0 and not player.throw_in_hand and player.throw_kind == ""
	# Empty groups change nothing; with a sidearm 3 is the sidearms' key.
	player.items.molotov = 0
	player._select_slot(3)
	player._select_slot(4)
	var key_empty: bool = player.current_weapon == "mg" and player.throw_kind == "" and player.throwables().is_empty()
	player.inventory = {"rifle": key_blank.duplicate(), "pistol": key_blank.duplicate()}
	player.equip_weapon("rifle", true)
	player.items.molotov = 1
	player._select_slot(2)
	var key_none: bool = player.current_weapon == "rifle"
	player._select_slot(3)
	var key_side: bool = player.current_weapon == "pistol" and player.throw_kind == ""
	player.put_away()
	player.items = key_items
	expect(key_walk == ["ak", "rifle", "ak", "sniper", "mg", "ak", "mg"] and key_throws == ["molotov/true/mg", "heal/true/mg", "molotov/true/mg"] and key_shown and key_back and key_again and key_thrown and key_empty and key_none and key_side, "The number keys go by group: 1 steps through the primary weapons, 2 through the heavy ones, 3 the sidearms - or what is thrown, for whoever has none - and 4 what is thrown, which the trigger throws; another group's key takes what was last in hand of it (%s, %s)" % [str(key_walk), str(key_throws)])
	# One key, one meaning; the help names every action once and reads its keys from the bindings.
	var key_helped := {}
	var key_twice := false
	for key_entry in SurvivalHUD.KEY_HELP:
		for key_action: String in key_entry[0]:
			if not key_action.begins_with("#"):
				key_twice = key_twice or key_helped.has(key_action)
				key_helped[key_action] = true
	var key_whole := true
	for key_action: String in game.BINDINGS:
		key_whole = key_whole and key_helped.has(key_action) and InputMap.has_action(key_action) and InputMap.action_get_events(key_action).size() == (game.BINDINGS[key_action] as Array).size()
	var key_rows: Array = game.hud.key_rows()
	var key_orders := false
	for key_row in key_rows:
		key_orders = key_orders or (str(key_row[0]) == "6, X" and str(key_row[1]).contains("halten"))
	expect((game.key_clashes() as Array).is_empty() and key_whole and not key_twice and key_helped.size() == (game.BINDINGS as Dictionary).size() and key_rows.size() == SurvivalHUD.KEY_HELP.size() and key_orders and game.keys_of("squad_follow") == "5" and game.keys_of("squad_free") == "7" and game.keys_of("weapon_4") == "4" and not InputMap.has_action("weapon_5") and not InputMap.has_action("weapon_0"), "No key means two things (%s); the squad's orders lie on 5, 6 and 7, and the help of the keys is written from the bindings, every action once" % str(game.key_clashes()))
	player.inventory = key_inventory
	player.extra_slots = key_slots
	player.equip_weapon(wheel, true)
	expect(sidearm == "pistol" and heavy == "sniper" and primary == "rifle" and wheel == "pistol" and player.current_weapon == "pistol", "Keys 1, 2 and 3 take the primary, the heavy and the secondary weapon in hand; the wheel goes through all of them")
	# --- one sling adds exactly the third primary slot
	player.unlock("ak")
	game.credits = 2000
	var sling_price: int = game.item_price("sling")
	var roomy: bool = not player.room_for("ump") and game.buy_item("sling") and player.extra_slots == 1 and player.room_for("ump") and player.to_replace("ump") == ""
	var both: bool = game.buy_weapon("ump") and player.carried("primary") == ["rifle", "ak", "ump"] and game.credits == 2000 - 250 - 220
	var again: bool = player.room_for("revolver") and game.weapon_cost("revolver") == 220 and game.buy_weapon("revolver") and player.inventory.has("pistol") and not player.room_for("usp") and not player.room_for("mg") and not player.room_for("p90") and player.replaceable("usp") == ["revolver"]
	var full: bool = player.extra_slots == 1 and (Survivor.GOODS.sling.prices as Array).size() == 1 and game.item_price("sling") == -1 and not game.buy_item("sling")
	game.resume_run()
	expect(sling_price == 250 and roomy and both and again and full, "The sling can be bought once and adds only a third primary slot, with no extra sidearm or heavy slots")
	# A new night starts with the carbine alone, also after it was traded in.
	player.equip_weapon("ak", true)
	player.drop_weapon("rifle")
	var gone: bool = not player.inventory.has("rifle") and player.current_weapon == "ak" and player.extra_slots == 1
	game.start_run()
	game.mission.plain()
	game.preparation_left = 9999.0
	await frames(3)
	expect(gone and player.current_weapon == "rifle" and player.inventory.size() == 2 and player.inventory.has("rifle") and player.inventory.has("pistol") and player.extra_slots == 0 and player.ammo == 30, "A new night starts with the carbine and issued sidearm, without slings, also after the carbine was traded in")
	# --- the syringe
	player.health = 40.0
	var given: bool = player.inject() and is_equal_approx(player.health, 70.0) and player.syringe_wait > 7.0
	game.hud._process(0.1)
	var counting: bool = (game.hud.tiles.syringe[1] as Label).text == "8"
	var waits: bool = not player.inject() and is_equal_approx(player.health, 70.0)
	player.syringe_wait = 0.0
	player.health = 90.0
	var capped: bool = player.inject() and is_equal_approx(player.health, 100.0)
	player.syringe_wait = 0.0
	var needless: bool = not player.inject() and player.syringe_wait == 0.0
	game.hud._process(0.1)
	expect(given and counting and waits and capped and needless and (game.hud.tiles.syringe[1] as Label).text == "+" and float(Survivor.SYRINGE_HEAL) == 30.0 and float(Survivor.SYRINGE_WAIT) >= 5.0, "The syringe on Q gives 30 health back, up to full health, and has to be made ready again for some seconds")
	# --- ducking
	face(game, stand, PI)
	await frames(3)
	var wall := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 1.05, 0.1)
	slab.shape = box
	wall.add_child(slab)
	game.add_child(wall)
	wall.global_position = stand + Vector3(0, 0.525, 0.45)
	var watcher := game.spawn_enemy("cru_assault") as CruSoldier
	watcher.set_physics_process(false)
	watcher.position = stand + Vector3(0, 0, 8.0)
	watcher.prey = player
	await frames(3)
	var seen_standing: bool = watcher._sight(player.global_position) and is_equal_approx(player.chest_height(), 1.15)
	player.set_crouched(true)
	await frames(30)
	var low: bool = player.crouched and is_equal_approx((player.body_shape.shape as CapsuleShape3D).height, Survivor.CROUCH_HEIGHT) and player.camera.position.y < 1.2 and player.chest_height() < 0.8
	var hidden: bool = not watcher._sight(player.global_position)
	# The burst he fires anyway goes into the wall.
	player.health = 100.0
	watcher.ammo = 30
	for i in range(12):
		watcher.rounds_left = 1
		watcher._fire(player.global_position, false)
	var covered: bool = player.health == 100.0
	player.set_crouched(false)
	await frames(30)
	var up: bool = not player.crouched and is_equal_approx((player.body_shape.shape as CapsuleShape3D).height, Survivor.STAND_HEIGHT) and player.camera.position.y > 1.5
	wall.queue_free()
	watcher.receive_hit(99999.0, Vector3.FORWARD)
	expect(seen_standing and low and hidden and covered and up, "Ducked, the survivor is lower: a soldier does not see him behind a wall a metre high, and what he fires goes into it")
	# --- a round's end heals and brings half the ammunition back
	game.credits = 500
	player.unlock("pistol")
	player.equip_weapon("rifle", true)
	player.health = 35.0
	player.reserve = 0
	player.inventory.pistol.reserve = 100
	game.phase = "preparing"
	game.begin_wave()
	_wipe(game)
	game.complete_wave()
	expect(is_equal_approx(player.health, 100.0) and player.reserve == 90 and int(player.inventory.pistol.reserve) == 120 and game.hud.detail_label.text.contains("halbe Munition") and float(game.ROUND_HEAL) == 100.0, "A round that is survived heals the survivor and brings half of each weapon's ammunition back")
	# --- one shield bearer at a time
	game.spawn_queue.clear()
	for i in range(3):
		game.spawn_queue.append("cru_shield")
	var came: Array = []
	var bearer: Infected = null
	for i in range(3):
		var soldier: Infected = game.spawn_enemy()
		soldier.set_physics_process(false)
		came.append(soldier.kind)
		if soldier.kind == "cru_shield":
			bearer = soldier
	bearer.receive_hit(99999.0, Vector3.FORWARD)
	bearer.receive_hit(99999.0, Vector3.BACK)
	game.blasting = true
	bearer.receive_hit(99999.0, Vector3.FORWARD)
	game.blasting = false
	game.spawn_queue.append("cru_shield")
	var next: Infected = game.spawn_enemy()
	next.set_physics_process(false)
	var forced: Infected = game.spawn_enemy("cru_shield")
	forced.set_physics_process(false)
	expect(came == ["cru_shield", "cru_assault", "cru_assault"] and bearer.dead and next.kind == "cru_shield" and forced.kind == "cru_shield" and MissionDirector.SQUAD_ORDER.count("cru_shield") == 1 and not MissionDirector.REINFORCEMENTS.has("cru_shield") and int(game.SHIELD_LIMIT) == 1, "Only one shield bearer stands in the yard at a time: while he does, the next one comes without a shield")
	_wipe(game)
	# --- the G36
	game.preparation_left = 9999.0
	game.credits = 2000
	player.extra_slots = 1
	player.position = (spots.shop as Vector3) + Vector3(0, 0.05, 0)
	game.interact()
	var got: bool = game.buy_weapon("g36") and player.current_weapon == "g36" and player.inventory.has("rifle") and game.credits == 2000 - 450 and player.ammo == 30 and player.max_reserve() == 240
	var g36: Node3D = player.weapon
	var g36_gun: Dictionary = WeaponView.GUNS.g36
	var g36_view: Dictionary = WeaponView.VIEWS.g36
	# Aimed, the line over rear and front sight goes through the middle of the picture.
	var on_line: bool = is_equal_approx((g36_view.aim as Vector3).y, -((g36_gun.mount as Vector3).y + float(g36_gun.irons))) and (g36_view.aim as Vector3).x == 0.0 and (g36_view.muzzle as Vector3).is_equal_approx((g36_gun.mount as Vector3) + (g36_gun.muzzle as Vector3))
	var plain_sound: String = str(player.gun().sound)
	var heard_g36 := true
	for kind in ["g36", "g36_sil", "g36_mag_out", "g36_mag_in", "g36_bolt"]:
		heard_g36 = heard_g36 and bool(game.sounds.recorded.get(kind, false))
	# (v0.88) It comes with its own compact red dot fitted (Survivor.STOCK_PARTS).
	var sighted: bool = player.fitted("sight") == "reddot" and player.owns_part("g36", "reddot") and (g36.get_node("Mod_reddot") as Node3D).visible and game.buy_part("g36", "scope") and (g36.get_node("Mod_scope") as Node3D).visible and not (g36.get_node("Mod_reddot") as Node3D).visible and player.gun().has("scope")
	var hushed: bool = game.buy_part("g36", "silencer") and (g36.get_node("Mod_silencer") as Node3D).visible and str(player.gun().sound) == "g36_sil" and bool(player.gun().quiet) and game.credits == 2000 - 450 - 260 - 180
	# Every suppressed shot is known as one, also when a co-op guest fires it.
	for id in Survivor.ATTACHMENTS:
		for part in Survivor.ATTACHMENTS[id]:
			var changed: Dictionary = Survivor.ATTACHMENTS[id][part].get("set", {})
			if changed.get("quiet", false):
				hushed = hushed and Survivor.QUIET_SOUNDS.has(str(changed.sound)) and game.sounds.clips.has(str(changed.sound))
	# A carried rifle exposes its optic, muzzle and laser slots directly under its statistics.
	game.hud._open_tab("mods")
	game.hud.counter.pick("weapon", "g36")
	var dots: int = game.hud.counter.detail.find_child("AttachmentSlots", true, false).get_child_count()
	game.resume_run()
	# The reload: the magazine leaves the weapon and comes back, with sounds of its own.
	player.ammo = 5
	player.start_reload()
	var clip := g36.get_node_or_null("Magazine") as Node3D
	var left_well := 0.0
	for i in range(int(float(Survivor.WEAPONS.g36.reload_time) * 60.0) + 20):
		await get_tree().physics_frame
		if clip != null:
			left_well = maxf(left_well, clip.position.length())
	var cued := true
	for cue in Survivor.WEAPONS.g36.cues:
		cued = cued and str(cue[1]).begins_with("g36_")
	expect(got and on_line and plain_sound == "g36" and heard_g36 and sighted and hushed and dots == 3 and Survivor.ATTACHMENTS.size() == 15 and clip != null and g36.get_node_or_null("Support") != null and left_well > 0.15 and clip.position.length() < 0.001 and player.ammo == 30 and cued and Survivor.kind_of("g36") == "primary" and float(Survivor.WEAPONS.g36.damage) > float(Survivor.WEAPONS.rifle.damage) and float(Survivor.WEAPONS.g36.interval) < float(Survivor.WEAPONS.rifle.interval), "The G36 retains its shot, physical reload, aligned sights and working attachments in the new weapon editor")
	_wipe(game)
	# --- the MP7: its magazine comes out of the pistol grip, and it has no iron sights
	game.preparation_left = 9999.0
	game.credits = 2000
	player.extra_slots = 1
	player.inventory = {"rifle": {"ammo": 30, "reserve": 180, "level": 0}}
	player.equip_weapon("rifle", true)
	player.position = (spots.shop as Vector3) + Vector3(0, 0.05, 0)
	game.interact()
	var mp7_got: bool = game.buy_weapon("mp7") and player.current_weapon == "mp7" and player.inventory.has("rifle") and game.credits == 2000 - 280 and player.ammo == 30 and player.max_reserve() == 240
	var mp7: Node3D = player.weapon
	var mp7_gun: Dictionary = WeaponView.GUNS.mp7
	var mp7_view: Dictionary = WeaponView.VIEWS.mp7
	# Aimed, the eye looks along the top of the rail, just above it.
	var mp7_rail: bool = float(mp7_gun.irons) == float(mp7_gun.rail) and (mp7_view.aim as Vector3).y < -((mp7_gun.mount as Vector3).y + float(mp7_gun.rail)) and (mp7_view.aim as Vector3).x == 0.0 and (mp7_view.muzzle as Vector3).is_equal_approx((mp7_gun.mount as Vector3) + (mp7_gun.muzzle as Vector3))
	# The magazine goes straight down out of the grip.
	var mp7_way: Vector3 = WeaponView.reload_step("mp7", 0.38).magazine
	var mp7_down: bool = mp7_way.y < -0.15 and absf(mp7_way.x) < 0.01 and str(mp7_gun.hands) == "grip"
	var mp7_plain: String = str(player.gun().sound)
	# Its three parts: the sights take each other's place on the rail, the suppressor has a
	# shot of its own, which a co-op partner's machine knows as a quiet one.
	var mp7_dot: bool = game.buy_part("mp7", "reddot") and (mp7.get_node("Mod_reddot") as Node3D).visible and player.fitted("sight") == "reddot"
	var mp7_scoped: bool = game.buy_part("mp7", "scope") and (mp7.get_node("Mod_scope") as Node3D).visible and not (mp7.get_node("Mod_reddot") as Node3D).visible and player.gun().has("scope")
	var mp7_hushed: bool = game.buy_part("mp7", "silencer") and (mp7.get_node("Mod_silencer") as Node3D).visible and str(player.gun().sound) == "mp7_sil" and bool(player.gun().quiet) and Survivor.QUIET_SOUNDS.has("mp7_sil") and game.credits == 2000 - 280 - 120 - 260 - 180
	# Its three customization slots (sight, muzzle, laser) are on the weapon's own page.
	game.hud._open_tab("mods")
	game.hud.counter.pick("weapon", "mp7")
	var mp7_listed: int = game.hud.counter.detail.find_child("AttachmentSlots", true, false).get_child_count()
	var mp7_heard: bool = mp7_plain == "mp7" and bool(game.sounds.recorded.get("mp7", false)) and bool(game.sounds.recorded.get("mp7_sil", false)) and FieldAudio.MIX.has("mp7") and FieldAudio.MIX.has("mp7_sil")
	game.resume_run()
	player.ammo = 3
	player.start_reload()
	var mp7_clip := mp7.get_node_or_null("Magazine") as Node3D
	var mp7_out := 0.0
	for i in range(int(float(Survivor.WEAPONS.mp7.reload_time) * 60.0) + 20):
		await get_tree().physics_frame
		if mp7_clip != null:
			mp7_out = maxf(mp7_out, mp7_clip.position.length())
	expect(mp7_got and mp7_rail and mp7_down and mp7_dot and mp7_scoped and mp7_hushed and mp7_listed == 3 and mp7_heard and mp7_clip != null and mp7.get_node_or_null("Support") != null and mp7_out > 0.12 and mp7_clip.position.length() < 0.001 and player.ammo == 30 and Survivor.kind_of("mp7") == "primary" and str(Survivor.WEAPONS.mp7.label) == "MP7" and Survivor.ORDER.find("mp7") == Survivor.ORDER.find("ump") + 1 and float(Survivor.WEAPONS.mp7.interval) < float(Survivor.WEAPONS.p90.interval) and SurvivalHUD.SHOP_NOTES.has("mp7"), "The MP7 is a quick primary weapon whose magazine comes out of its pistol grip; it has no iron sights and is aimed along its rail or through a fitted sight, and takes a suppressor with a shot of its own")
	_wipe(game)
	# --- the HORNISSE: a machine pistol among the sidearms, from round three on
	game.preparation_left = 9999.0
	game.credits = 2000
	game.wave = 2
	player.extra_slots = 1
	player.inventory = {"rifle": {"ammo": 30, "reserve": 180, "level": 0}}
	player.equip_weapon("rifle", true)
	player.position = (spots.shop as Vector3) + Vector3(0, 0.05, 0)
	game.interact()
	var hn_early: bool = not game.buy_weapon("hornet") and not player.inventory.has("hornet")
	game.wave = 3
	game.hud._open_tab("sidearms")
	var hn_shelved := false
	for entry: Dictionary in game.hud.counter.entries:
		hn_shelved = hn_shelved or str(entry.get("id", "")) == "hornet"
	var hn_price: int = game.shelf("hornet")
	var hn_got: bool = game.buy_weapon("hornet") and player.current_weapon == "hornet" and player.inventory.has("rifle") and game.credits == 2000 - hn_price and player.ammo == 30
	var hornet: Node3D = player.weapon
	var hn_dot: bool = game.buy_part("hornet", "reddot") and (hornet.get_node("Mod_reddot") as Node3D).visible and player.fitted("sight") == "reddot"
	var hn_hushed: bool = game.buy_part("hornet", "silencer") and (hornet.get_node("Mod_silencer") as Node3D).visible and str(player.gun().sound) == "hornet_sil" and bool(player.gun().quiet) and Survivor.QUIET_SOUNDS.has("hornet_sil") and not Survivor.ATTACHMENTS.hornet.has("scope")
	var hn_heard: bool = bool(game.sounds.recorded.get("hornet", false)) and bool(game.sounds.recorded.get("hornet_sil", false)) and FieldAudio.MIX.has("hornet") and FieldAudio.MIX.has("hornet_sil")
	game.resume_run()
	# Its rate: held down for a second (sixty physics steps) it fires twenty rounds.
	player.ammo = 30
	player.shot_cooldown = 0.0
	player.reload_left = 0.0
	var hn_fired := 0
	# The slide runs back with each shot and home again: seen back and seen home, again and again.
	var hn_breech := hornet.get_node_or_null("Breech") as Node3D
	var hn_travel: float = float(WeaponView.GUNS.hornet.slide)
	var hn_back := 0
	var hn_home := 0
	var hn_cases: int = game.brass.thrown
	for i in range(60):
		var before: int = player.ammo
		player.shoot()
		hn_fired += before - player.ammo
		await get_tree().physics_frame
		if hn_breech != null:
			hn_back += 1 if hn_breech.position.z > hn_travel * 0.5 else 0
			hn_home += 1 if hn_breech.position.z < hn_travel * 0.3 else 0
	player.trigger_held = false
	# Every shot threw a case, and they lie about.
	var hn_thrown: int = game.brass.thrown - hn_cases
	var hn_about: int = game.brass.count()
	# The last shot leaves the slide back.
	player.ammo = 1
	player.shot_cooldown = 0.0
	player.shoot()
	await frames(3)
	var hn_locked: bool = hn_breech != null and player.ammo == 0 and is_equal_approx(hn_breech.position.z, hn_travel)
	# The reload: the magazine leaves the grip downwards and comes back full; the slide stays
	# back until the hand lets it go near the end, then it is home.
	player.start_reload()
	var hn_clip := hornet.get_node_or_null("Magazine") as Node3D
	var hn_out := 0.0
	var hn_held := true
	var hn_steps := int(float(Survivor.WEAPONS.hornet.reload_time) * 60.0)
	for i in range(hn_steps + 20):
		await get_tree().physics_frame
		if hn_clip != null:
			hn_out = maxf(hn_out, hn_clip.position.length())
		if i < int(hn_steps * 0.8) and hn_breech != null:
			hn_held = hn_held and is_equal_approx(hn_breech.position.z, hn_travel)
	var hn_released: bool = hn_breech != null and hn_breech.position.z < 0.0005
	var hn_way: Vector3 = WeaponView.reload_step("hornet", 0.38).magazine
	# The cases lie a few seconds and are gone.
	for k in range(20):
		game.brass._physics_process(0.5)
	var hn_gone: bool = game.brass.count() == 0
	# A partner's HORNISSE in co-op throws its cases as well (by the sound of the shot).
	var hn_partner := RemoteSurvivor.new()
	hn_partner.game = game
	game.mates.add_child(hn_partner)
	hn_partner.global_position = player.global_position + Vector3(1.4, 0, 0.6)
	await frames(2)
	var hn_before_partner: int = game.brass.thrown
	hn_partner.show_shot(hn_partner.global_position + Vector3(0, 1.4, -10), "hornet")
	hn_partner.show_shot(hn_partner.global_position + Vector3(0, 1.4, -10), "p90")
	var hn_partner_cases: int = game.brass.thrown - hn_before_partner
	hn_partner.queue_free()
	await frames(2)
	expect(hn_back >= 15 and hn_home >= 15 and hn_thrown == hn_fired and hn_about > 0 and hn_locked and hn_held and hn_released and hn_gone and hn_partner_cases == 1 and hornet.get_node_or_null("Port") != null and BrassCasings.SOUNDS.has("hornet") and BrassCasings.SOUNDS.has("hornet_sil"), "The HORNISSE's slide runs back and home with every shot and stays back after the last one until the reload lets it go; every shot throws a case, which lies a while and is gone, in a co-op partner's hand too (back %d, home %d, cases %d of %d shots, about %d, partner %d)" % [hn_back, hn_home, hn_thrown, hn_fired, hn_about, hn_partner_cases])
	expect(hn_early and hn_shelved and hn_got and hn_dot and hn_hushed and hn_heard and hn_fired >= 19 and hn_fired <= 21 and hn_clip != null and hn_out > 0.1 and hn_way.y < -0.1 and hn_clip.position.length() < 0.001 and player.ammo == 30 and Survivor.kind_of("hornet") == "secondary" and int(Survivor.KINDS.secondary.key) == 3 and Survivor.ORDER.find("hornet") == Survivor.ORDER.find("g18") + 1 and float(Survivor.WEAPONS.hornet.interval) < float(Survivor.WEAPONS.pistol.interval) and float(Survivor.WEAPONS.hornet.damage) < float(Survivor.WEAPONS.pistol.damage) and SurvivalHUD.SHOP_NOTES.has("hornet") and Skills.WISHES.sweeper.plain.has("hornet"), "The HORNISSE is a sidearm on key 3, sold from round three: it fires twenty rounds a second, takes a red dot and a suppressor of its own sound, and its magazine leaves the grip and comes back full (fired %d, shelved %s, bought %s)" % [hn_fired, hn_shelved, hn_got])
	_wipe(game)
	# --- the WIRBEL: a rifle whose drum magazine turns with every shot, from round three on
	game.preparation_left = 9999.0
	game.credits = 3000
	game.wave = 2
	player.extra_slots = 1
	player.inventory = {"rifle": {"ammo": 30, "reserve": 180, "level": 0}}
	player.equip_weapon("rifle", true)
	player.position = (spots.shop as Vector3) + Vector3(0, 0.05, 0)
	game.interact()
	var wb_early: bool = not game.buy_weapon("wirbel") and not player.inventory.has("wirbel")
	game.wave = 3
	game.hud._open_tab("weapons")
	var wb_shelved := false
	for entry: Dictionary in game.hud.counter.entries:
		wb_shelved = wb_shelved or str(entry.get("id", "")) == "wirbel"
	var wb_price: int = game.shelf("wirbel")
	var wb_got: bool = game.buy_weapon("wirbel") and player.current_weapon == "wirbel" and player.inventory.has("rifle") and game.credits == 3000 - wb_price and player.ammo == 45 and player.max_reserve() == 270
	var wirbel: Node3D = player.weapon
	var wb_dot: bool = game.buy_part("wirbel", "reddot") and (wirbel.get_node("Mod_reddot") as Node3D).visible and player.fitted("sight") == "reddot"
	var wb_scoped: bool = game.buy_part("wirbel", "scope") and (wirbel.get_node("Mod_scope") as Node3D).visible and not (wirbel.get_node("Mod_reddot") as Node3D).visible and player.gun().has("scope")
	var wb_hushed: bool = game.buy_part("wirbel", "silencer") and (wirbel.get_node("Mod_silencer") as Node3D).visible and str(player.gun().sound) == "wirbel_sil" and bool(player.gun().quiet) and Survivor.QUIET_SOUNDS.has("wirbel_sil")
	var wb_heard: bool = bool(game.sounds.recorded.get("wirbel", false)) and bool(game.sounds.recorded.get("wirbel_sil", false)) and FieldAudio.MIX.has("wirbel") and FieldAudio.MIX.has("wirbel_sil")
	game.resume_run()
	# Held down for a second (sixty physics steps) it fires ten rounds; the drum turns all
	# the while, about a step (an eighth of a turn) a shot, and the bolt runs back.
	player.ammo = 45
	player.shot_cooldown = 0.0
	player.reload_left = 0.0
	var wb_drum := (wirbel.get_node("Magazine") as Node3D).get_child(0) as Node3D
	var wb_bolt := wirbel.find_child("Bolt", true, false) as Node3D
	var wb_bolt_rest: Vector3 = wb_bolt.position if wb_bolt != null else Vector3.ZERO
	var wb_fired := 0
	var wb_turned := 0.0
	var wb_angle: float = player.rotor_turn
	var wb_bolt_back := 0.0
	var wb_cases: int = game.brass.thrown
	for i in range(60):
		var before: int = player.ammo
		player.shoot()
		wb_fired += before - player.ammo
		await get_tree().physics_frame
		wb_turned += wrapf(player.rotor_turn - wb_angle, -PI, PI)
		wb_angle = player.rotor_turn
		if wb_bolt != null:
			wb_bolt_back = maxf(wb_bolt_back, wb_bolt.position.z - wb_bolt_rest.z)
	player.trigger_held = false
	# Every shot threw a rifle case out of the port on the right (brass.gd).
	var wb_thrown: int = game.brass.thrown - wb_cases
	var wb_steady: float = player.rotor_speed
	var wb_step: float = TAU / float(Survivor.WEAPONS.wirbel.rotor)
	# Let go, it runs on a little further and stops.
	var wb_coast := 0.0
	for i in range(90):
		await get_tree().physics_frame
		wb_coast += wrapf(player.rotor_turn - wb_angle, -PI, PI)
		wb_angle = player.rotor_turn
	var wb_still: bool = player.rotor_speed == 0.0
	var wb_shown: bool = wb_drum != null and wb_drum.basis.is_equal_approx((wb_drum.get_meta("rest") as Basis) * Basis(Vector3.BACK, -player.rotor_turn))
	# The reload: the drum goes out to the left and a full one comes in, at rest.
	player.ammo = 2
	player.start_reload()
	var wb_clip := wirbel.get_node_or_null("Magazine") as Node3D
	var wb_out := 0.0
	var wb_left := 0.0
	for i in range(int(float(Survivor.WEAPONS.wirbel.reload_time) * 60.0) + 20):
		await get_tree().physics_frame
		if wb_clip != null:
			wb_out = maxf(wb_out, wb_clip.position.length())
			wb_left = minf(wb_left, wb_clip.position.x)
	var wb_numbers: bool = float(Survivor.WEAPONS.wirbel.damage) > float(Survivor.WEAPONS.ak.damage) and float(Survivor.WEAPONS.wirbel.damage) < float(Survivor.WEAPONS.mg2.damage) and int(Survivor.WEAPONS.wirbel.price) > int(Survivor.WEAPONS.ak.price) and int(Survivor.WEAPONS.wirbel.price) < int(Survivor.WEAPONS.mg2.price) and int(Survivor.WEAPONS.wirbel.magazine) > int(Survivor.WEAPONS.ak.magazine)
	expect(wb_early and wb_shelved and wb_got and wb_dot and wb_scoped and wb_hushed and wb_heard and wb_fired >= 9 and wb_fired <= 11 and wb_turned > wb_step * (wb_fired - 4) and wb_turned < wb_step * (wb_fired + 1) and wb_steady > wb_step / 0.1 * 0.6 and wb_bolt_back > 0.03 and wb_coast > deg_to_rad(60.0) and wb_coast < deg_to_rad(200.0) and wb_still and wb_shown and wb_clip != null and wb_out > 0.12 and wb_left < -0.12 and wb_clip.position.length() < 0.001 and player.ammo == 45 and player.rotor_turn == 0.0 and wb_numbers and Survivor.kind_of("wirbel") == "primary" and Survivor.ORDER.find("wirbel") == Survivor.ORDER.find("g36") + 1 and SurvivalHUD.SHOP_NOTES.has("wirbel") and Skills.WISHES.breacher.plain.has("wirbel") and str(WeaponView.GUNS.wirbel.hands) == "grip", "The WIRBEL is a primary weapon sold from round three: ten rounds a second from a drum of 45 that turns a step with every shot, runs on when the trigger is let go and stops; the bolt runs back with each shot; the drum leaves to the left in a reload and comes back full; three parts (fired %d, turned %.0f°, coast %.0f°, bolt %.3f, out %.2f)" % [wb_fired, rad_to_deg(wb_turned), rad_to_deg(wb_coast), wb_bolt_back, wb_out])
	expect(wb_thrown == wb_fired and wirbel.get_node_or_null("Port") != null and str(Survivor.WEAPONS.wirbel.casing) == "rifle" and BrassCasings.KINDS.has("rifle") and BrassCasings.SOUNDS.get("wirbel", "") == "rifle", "The WIRBEL throws a rifle case out of its port with every shot (%d cases, %d shots)" % [wb_thrown, wb_fired])
	_wipe(game)
	# --- the laser module (on the P90 too) and the reticle workshop
	game.preparation_left = 9999.0
	game.credits = 2000
	player.inventory = {"rifle": {"ammo": 30, "reserve": 180, "level": 0}}
	player.equip_weapon("rifle", true)
	player.position = (spots.shop as Vector3) + Vector3(0, 0.05, 0)
	game.interact()
	var p90_got: bool = game.buy_weapon("p90") and player.current_weapon == "p90"
	var p90_view: Node3D = player.weapon
	var plain_hip := player.current_spread(false)
	var plain_aimed := player.current_spread(true)
	var lit: bool = game.buy_part("p90", "laser") and player.fitted("laser") == "laser" and (p90_view.get_node("Mod_laser") as Node3D).visible and p90_view.find_child("LaserEmitter", true, false) != null and not game.buy_part("p90", "reddot")
	var steadier: bool = player.current_spread(false) < plain_hip * 0.75 and is_equal_approx(player.current_spread(true), plain_aimed)
	game.resume_run()
	for i in range(4):
		await get_tree().physics_frame
	var dotted: bool = player.laser != null and player.laser.visible
	# A colour chosen in the workshop paints the sights' marks and the laser at once.
	Reticle.choose(Color(0.1, 1.0, 0.2), 1.5, 1.5, 1.0)
	var ring := p90_view.find_child("Reticle", true, false) as Node3D
	var painted: bool = (WeaponView.materials.ring_dot as StandardMaterial3D).albedo_color.g > 1.0 and ring != null and is_equal_approx((ring.get_child(0) as Node3D).scale.x, 1.5) and Reticle.laser_color().g > 0.9
	Reticle.reset()
	# The P90's magazine change: the empty one leaves the picture before a full one goes on.
	var p90_gone: Vector3 = WeaponView.reload_step("p90", 0.45).magazine
	var p90_back: Vector3 = WeaponView.reload_step("p90", 0.7).magazine
	expect(p90_got and lit and steadier and dotted and painted and p90_gone.length() > 0.4 and p90_back.length() < 0.001, "The laser module fits the P90 as well: its dot shows where the weapon points and it scatters less from the hip; the reticle workshop paints the marks; the empty magazine leaves the picture before a full one goes on")
	_wipe(game)
	# --- the keys
	var bound := {}
	for action in ["syringe", "melee", "crouch", "flashlight", "squad_follow", "squad_free", "squad_hold"]:
		var codes: Array = []
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				codes.append((event as InputEventKey).physical_keycode)
		bound[action] = codes
	expect(bound.syringe == [KEY_Q] and bound.melee == [KEY_V] and bound.crouch == [KEY_C] and bound.flashlight == [KEY_F] and bound.squad_follow == [KEY_5] and bound.squad_free == [KEY_7] and bound.squad_hold == [KEY_6, KEY_X], "Q is the syringe, V the blow, C ducks; the orders for the squad lie on 5, 6 and 7 (and X still holds)")
	game.team_enabled = true
	game.start_run()

## What came with v0.10: the AK-47 and its parts, the C.R.U. Elite and his gas, grenades
## that are readied and aimed before they fly, music that follows the night, the settings
## and the readouts of the new interface.
func _later(game: Node3D) -> void:
	var player: Survivor = game.player
	var mission: MissionDirector = game.mission
	game.team_enabled = false
	game.start_run()
	mission.plain()
	game.preparation_left = 9999.0
	game.credits = 3000
	# --- the AK-47, bought at the shop
	player.extra_slots = 1
	player.position = (game.cabin.points.shop as Vector3) + Vector3(0, 0.05, 0)
	game.interact()
	var bought: bool = game.buy_weapon("ak")
	var view: Node3D = player.weapon
	expect(bought and game.credits == 2700 and player.current_weapon == "ak" and int(Survivor.WEAPONS.ak.slot) == int(Survivor.WEAPONS.rifle.slot) and view.get_node_or_null("Magazine") != null and view.get_node_or_null("Support") != null and not (view.get_node("Mod_reddot") as Node3D).visible and float(Survivor.WEAPONS.ak.damage) > float(Survivor.WEAPONS.rifle.damage), "The AK-47 is a rifle of its own on the carbine's key: it hits harder, and its magazine leaves the gun")
	var purse: int = game.credits
	var glass: Vector3 = WeaponView.sight_aim("ak", "reddot")
	expect(game.buy_part("ak", "reddot") and player.fitted("sight") == "reddot" and (view.get_node("Mod_reddot") as Node3D).visible and game.credits == purse - 120 and float(player.gun().zoom) == 40.0 and glass.y < (WeaponView.VIEWS.ak.aim as Vector3).y - 0.003 and glass.z > -0.2 and (WeaponView.reload_step("ak", 0.38).magazine as Vector3).length() > 0.2, "The AK-47 takes parts like the UMP; through the reflex sight the eye is above the iron sights and close to the glass")
	game.resume_run()
	face(game, Vector3(0, 0.05, 22.0), PI)
	# --- the C.R.U. Elite
	var elite := game.spawn_enemy("cru_elite") as CruSoldier
	elite.set_physics_process(false)
	elite.position = Vector3(3.0, 0.05, 34.0)
	var grunt := game.spawn_enemy("cru_assault") as CruSoldier
	grunt.set_physics_process(false)
	grunt.position = Vector3(-3.0, 0.05, 34.0)
	await frames(2)
	expect(str(elite.spec.role) == "elite" and elite.max_health > grunt.max_health and float(elite.role.damage) > float(grunt.role.damage) and float(elite.role.armour) < float(grunt.role.armour) and elite.grenades == 2 and str(elite.body.soldier.config.weapon) == "ak" and elite.body.find_child("Lenses", true, false) != null and mission.squad(9.0).has("cru_elite"), "The C.R.U. Elite is tougher and hits harder than an ordinary soldier, carries an AK-47 and wears a mask whose lenses glow")
	var clouds: int = game.gas.pockets.size()
	elite.throw_grenade(player.global_position + Vector3(0, 0, 3.0), 12.0, true)
	await wait(0.7)
	var canister: Throwable = null
	for node in game.ordnance.get_children():
		if node is Throwable and str(node.kind) == "gas":
			canister = node
	var thrown: bool = canister != null and canister.hostile and elite.grenades == 1
	if canister != null:
		canister.fuse = 0.0
	await frames(4)
	var cloud: Dictionary = game.gas.pockets[game.gas.pockets.size() - 1] if game.gas.pockets.size() > clouds else {}
	var spreads := false
	if not cloud.is_empty():
		cloud.strength = 1.0
		var middle: Vector3 = cloud.pos
		spreads = bool(cloud.indoors) and bool(cloud.thrown) and float(cloud.radius) < GasField.POCKET_RADIUS and game.gas.toxic_at(middle + Vector3(1.0, 0.1, 0)) and not game.gas.toxic_at(middle + Vector3(6.0, 0.1, 0))
	expect(thrown and spreads, "The Elite throws gas grenades: where one comes to rest, a small cloud spreads that fills a room as well")
	game.gas.clear()
	for foe in [elite, grunt]:
		foe.receive_hit(99999.0, Vector3.BACK)
	# --- a grenade is readied, aimed and thrown
	face(game, Vector3(0, 0.05, 22.0), PI)
	player.health = 100.0
	player.items.grenade = 2
	player.throw_cooldown = 0.0
	var rounds: int = player.ammo
	Input.action_press("throw_grenade")
	player.ready_throw("grenade")
	await wait(0.45)
	player.shoot()
	var path: PackedVector3Array = player.throw_path("grenade")
	var held: bool = player.throw_kind == "grenade" and int(player.items.grenade) == 2 and player.throw_pose > 0.5 and path.size() > 8 and game.fx.arc_dots != null and game.fx.arc_dots.visible and player.ammo == rounds
	Input.action_release("throw_grenade")
	await wait(0.45)
	var flying := false
	for node in game.ordnance.get_children():
		if node is Throwable and str(node.kind) == "grenade" and not node.hostile:
			flying = true
			node.queue_free()
	expect(held and flying and player.throw_kind == "" and int(player.items.grenade) == 1 and not game.fx.arc_dots.visible, "A grenade is taken in the hand, its flight is shown while the key is held, and it is thrown when the key is let go")
	# --- music that follows the night
	var music: MusicDirector = game.music
	var parts := 0
	for key in MusicDirector.PHASES:
		if not music.tracks_for(key).is_empty():
			parts += 1
	var heard: Array = []
	for step in [["preparing", 2], ["wave", 2], ["wave", 6], ["wave", game.ROUNDS.size() - 1], ["wave", game.ROUNDS.size()]]:
		game.phase = str(step[0])
		game.wave = int(step[1])
		heard.append(music.current_phase())
	game.phase = "preparing"
	game.wave = 1
	expect(parts == MusicDirector.PHASES.size() and heard == ["warten", "welle", "harte_welle", "kurz_vor_ende", "letzte_runde"], "The music follows the night: calm between the rounds, harder as they go on, tracks of its own for the last one (%s)" % str(heard))
	# --- settings and readouts
	game.sounds.set_volume("Music", 0.25)
	var quarter: bool = absf(game.sounds.volume("Music") - 0.25) < 0.01
	game.sounds.set_volume("Music", 0.0)
	var silent: bool = game.sounds.volume("Music") == 0.0
	game.sounds.set_volume("Music", float(FieldAudio.VOLUMES.Music))
	game.hud.show_menu("settings")
	var sliders: int = game.hud.modal.find_children("*", "HSlider", true, false).size()
	game.hud.hide_menu()
	expect(quarter and silent and sliders == 5 and AudioServer.get_bus_index("Voice") > 0 and AudioServer.get_bus_send(AudioServer.get_bus_index("Field")) == &"SFX", "Everything, the music, the effects and the voices can be turned up and down on their own")
	# Every menu and every list of the shop can be built.
	var built := 0
	for mode in ["main", "pause", "win", "lose", "settings", "host", "join", "board", "skins", "skills"]:
		game.hud.show_menu(mode)
		if game.hud.current_menu == mode and game.hud.modal.find_children("*", "Button", true, false).size() > 0:
			built += 1
	for tab in SurvivalHUD.SHOP_TABS:
		game.hud._open_tab(str(tab[0]))
		if game.hud.shop_tab == str(tab[0]) and game.hud.modal.find_children("*", "ScrollContainer", true, false).size() >= 1:
			built += 1
	game.hud.hide_menu()
	expect(built == 10 + SurvivalHUD.SHOP_TABS.size(), "Every menu and every list of the shop can be opened (%d)" % built)
	game.hud._process(0.1)
	var tile: Array = game.hud.tiles.grenade
	game.hud.loadout()
	expect((tile[1] as Label).text == "1" and game.hud.loadout_box.get_child_count() >= 2 and game.hud.loadout_left > 0.0, "What is in the pockets shows as tiles beside the weapon, and changing weapons lists what is carried")
	# --- the Prowler, the four-legged hunter of mission two
	game.start_run()
	mission.plain()
	game.preparation_left = 9999.0
	face(game, Vector3(0, 0.05, 22.0), PI)
	var prowl_count: int = game.alive_count
	var prowl_a := game.spawn_enemy("prowler") as Prowler
	prowl_a.position = Vector3(0, 0.08, 34.0)
	var prowl_body := prowl_a.model as ProwlerVisual
	var prowl_clips := 0
	for prowl_clip in ["idle", "stalk", "trot", "run", "leap", "slash_l", "slash_r", "slam", "bite", "flinch", "stagger", "roar", "death"]:
		if prowl_body != null and prowl_body.player.has_animation(prowl_clip):
			prowl_clips += 1
	expect(prowl_body != null and prowl_clips == 13 and prowl_a.flanks.size() == 2 and float(prowl_a.spec.radius) <= float(Infected.TYPES.crusher.radius) and game.boss == prowl_a and prowl_a.gauge() == Vector2(prowl_a.max_health, prowl_a.max_health) and game.fx.get_script() != null, "The Prowler brings its own body with thirteen clips, is no wider than a Crusher (the doors), can be hit at shoulders and haunches too, and has the bar on the HUD")
	var prowl_top := 0.0
	var prowl_modes := {}
	for prowl_step in range(840):
		await get_tree().physics_frame
		player.health = 100.0
		prowl_modes[prowl_a.mode] = true
		var prowl_run: Vector3 = prowl_a.get_real_velocity()
		prowl_top = maxf(prowl_top, Vector2(prowl_run.x, prowl_run.z).length())
		if prowl_a.landed >= 1 and prowl_modes.has("circle") and prowl_modes.has("back"):
			break
	expect(prowl_top > 7.5 and prowl_modes.has("circle") and prowl_modes.has("back") and (prowl_modes.has("strike") or prowl_modes.has("leap")) and prowl_a.landed >= 1, "It comes in at a gallop, goes round its prey, attacks and springs back out of reach (top %.1f m/s, %d landed)" % [prowl_top, prowl_a.landed])
	# A visit: it cannot die, a blast knocks it off its feet, and it breaks off when it has had enough.
	prowl_a.leap = ""
	prowl_a.mode = "circle"
	prowl_a.attack_clock = -1.0
	prowl_a.stagger_cooldown = 0.0
	prowl_a.held_left = 0.0
	prowl_a.nerve = 300.0
	prowl_a.driven = 0.0
	var prowl_health: float = prowl_a.health
	prowl_a.receive_hit(120.0, Vector3.BACK, false)
	var prowl_reeled: bool = prowl_a.mode == "reel" and prowl_a.held_left > 0.2
	var prowl_bar: Vector2 = prowl_a.gauge()
	prowl_a.receive_hit(100.0, Vector3.BACK, true)
	prowl_a.receive_hit(100.0, Vector3.BACK, false)
	var prowl_left: bool = prowl_a.leaving and prowl_a.broke_hurt and not prowl_a.dead and prowl_a.health == prowl_health and not prowl_a.is_targetable() and game.boss != prowl_a
	prowl_a.receive_hit(99999.0, Vector3.BACK, false)
	prowl_left = prowl_left and not prowl_a.dead
	var prowl_gone := false
	for prowl_step in range(600):
		await get_tree().physics_frame
		if not is_instance_valid(prowl_a):
			prowl_gone = true
			break
	expect(prowl_reeled and prowl_bar == Vector2(180.0, 300.0) and prowl_left and prowl_gone and game.alive_count == prowl_count, "On a visit a blast knocks it off its feet, the bar shows what it still takes, and when that is gone it breaks off unhurt, runs and is gone")
	# The last fight: enraged, and now it dies.
	var prowl_b := game.spawn_enemy("prowler") as Prowler
	prowl_b.position = Vector3(0, 0.08, 31.0)
	prowl_b.max_health = HiveProwler.end_health(2)
	prowl_b.health = prowl_b.max_health
	prowl_b.enrage()
	var prowl_rage: bool = prowl_b.enraged and prowl_b.mode == "reel" and prowl_b.held_left > 1.0 and (prowl_b.model as ProwlerVisual).glow != null and prowl_b.nerve == 0.0
	var prowl_purse: int = game.credits
	prowl_b.receive_hit(prowl_b.max_health - 10.0, Vector3.BACK, false)
	var prowl_stands: bool = not prowl_b.dead and prowl_b.gauge().x == 10.0
	prowl_b.flanks[0].receive_hit(50.0, Vector3.BACK, false)
	expect(prowl_rage and prowl_stands and prowl_b.dead and prowl_b.flanks[0].dead and game.credits > prowl_purse and game.alive_count == prowl_count and game.boss == null, "Enraged it roars and glows, its bar is its health, and a hit on its flank is a hit on it: it can be killed, and that pays")
	var prowl_never := true
	for prowl_stage in ["landing", "villa", "mirror", "descent", "station", "nadja", "deal", "power", "hold", "board", "ride", "terminal", "lockdown", "decon", "exit"]:
		prowl_never = prowl_never and not HiveProwler.comes_in(prowl_stage, 99.0)
	var prowl_comes := true
	for prowl_stage in ["admin", "security", "cafe", "atrium", "generator", "labs"]:
		prowl_comes = prowl_comes and HiveProwler.comes_in(prowl_stage, 99.0) and not HiveProwler.comes_in(prowl_stage, 3.0)
	expect(prowl_never and prowl_comes and not HiveProwler.comes_in("hall", 99.0) and HiveProwler.nerve_on(3) > HiveProwler.nerve_on(0) and HiveProwler.stay_on(9) == HiveProwler.stay_on(HiveProwler.BOLD_MOST) and HiveProwler.end_health(2) < HiveProwler.end_health(0) and HiveProwler.end_health(99) == HiveProwler.end_health(HiveProwler.WEAR_MOST) and game.hive.prowl != null and HiveDirector.ORDER.find(HiveProwler.FIRST_STAGE) > HiveDirector.ORDER.find("ride"), "In mission two it comes from the administration on and not during the hold in the canteen, the lock or the first seconds of a stage, takes more with every visit, and comes to the last fight weakened if it was driven off by force")
	expect(HiveProwler.rest_after(true) >= 60.0 and HiveProwler.rest_after(false) >= 40.0 and HiveProwler.LURK_RETURN.x >= 30.0 and HiveProwler.HALL_REST >= 30.0 and HiveProwler.gap_after(99) >= HiveProwler.REST.x * 0.9, "Once gone, the Prowler rests: driven off it is not back for over a minute, whatever section the squad walks into, and the last fight in the hall waits for that rest too")
	# --- what it can do: the pin, the charge, the sweep, and getting out of the fire
	var prowl_d := game.spawn_enemy("prowler") as Prowler
	prowl_d.position = Vector3(1.2, 0.08, 23.5)
	prowl_d.set_physics_process(false)
	prowl_d.prey = player
	player.health = 100.0
	prowl_d._start_pin()
	var prowl_held: bool = prowl_d.mode == "pin" and player.clung_by == prowl_d and game.interaction_prompt().contains("Prowler")
	for prowl_step in range(45):
		prowl_d._physics_process(1.0 / 60.0)
	var prowl_torn: bool = player.health < 100.0 and prowl_d.global_position.distance_to(player.global_position) < Prowler.PIN_STAND + 0.2
	# Two presses of the key, not one and not seven.
	prowl_d.shaken = 0.0
	prowl_d.shake()
	var prowl_once: bool = player.clung_by == prowl_d
	prowl_d.shake()
	var prowl_shaken: bool = player.clung_by == null and prowl_d.mode == "reel" and prowl_d.pin_cooldown > 5.0
	prowl_d.held_left = 0.0
	prowl_d.pin_cooldown = 0.0
	prowl_d.prey = player
	prowl_d._start_pin()
	prowl_d.receive_hit(Prowler.PIN_BREAK * prowl_d.level + 1.0, Vector3.BACK, false)
	expect(prowl_held and prowl_torn and prowl_once and prowl_shaken and player.clung_by == null and prowl_d.mode == "reel" and not prowl_d.dead, "Its pounce can pin the survivor: it stands over him and tears at him until he has shaken it off with [E] or it has been shot off him")
	player.health = 100.0
	face(game, Vector3(0, 0.05, 22.0), PI)
	prowl_d.global_position = Vector3(0.0, 0.08, 31.0)
	prowl_d.model.rotation.y = 0.0
	prowl_d.held_left = 0.0
	prowl_d.mode = "circle"
	prowl_d.charge_cooldown = 0.0
	prowl_d._start_charge(player.global_position)
	var prowl_winds: bool = prowl_d.mode == "wind" and (prowl_d.model as ProwlerVisual).state == "stagger"
	var prowl_ran := false
	for prowl_step in range(150):
		prowl_d._physics_process(1.0 / 60.0)
		prowl_ran = prowl_ran or prowl_d.mode == "charge"
		if prowl_d.mode == "circle":
			break
	var prowl_through: bool = prowl_d.charge_hit.has(player) and player.health < 100.0 and Vector2(player.velocity.x, player.velocity.z).length() > 2.0 and prowl_d.global_position.z < 22.0
	player.health = 100.0
	player.velocity = Vector3.ZERO
	face(game, Vector3(0, 0.05, 22.0), PI)
	prowl_d.global_position = Vector3(0.0, 0.08, 24.4)
	prowl_d.model.rotation.y = 0.0
	prowl_d.sweeping = true
	prowl_d._land_blow(2.4, true, player.global_position)
	expect(prowl_winds and prowl_ran and prowl_through and player.health < 100.0 and Vector2(player.velocity.x, player.velocity.z).length() > 2.0 and ProwlerVisual.BLOWS.has("sweep") and (prowl_d.model as ProwlerVisual).player.has_animation("pin") and (prowl_d.model as ProwlerVisual).player.has_animation("charge") and (prowl_d.model as ProwlerVisual).player.has_animation("charge_wind") and (prowl_d.model as ProwlerVisual).player.has_animation("sweep"), "It rakes the ground and charges straight through whoever stands in its way, and its sweep hurts and throws aside everybody in front of it")
	player.health = 100.0
	player.velocity = Vector3.ZERO
	prowl_d.global_position = Vector3(0.0, 0.08, 30.0)
	prowl_d.mode = "circle"
	prowl_d.leap = ""
	prowl_d.nerve = 5000.0
	prowl_d.driven = 0.0
	prowl_d.stagger_cooldown = 5.0
	prowl_d.evade_cooldown = 0.0
	var prowl_side: float = prowl_d.orbit
	for prowl_step in range(4):
		prowl_d.receive_hit(50.0, Vector3.BACK, false)
	# (Somewhere to hide from the shooter: it goes there; nothing to get behind: it goes in at once - v0.65.)
	var prowl_dodged: bool = prowl_d.mode == "evade" or (prowl_d.mode == "rush" and prowl_d.attack_left <= 0.0)
	player.reload_left = 1.0
	var prowl_reloading: float = prowl_d.worth(player)
	player.reload_left = 0.0
	player.health = 40.0
	var prowl_hurt: float = prowl_d.worth(player)
	player.health = 100.0
	expect(prowl_dodged and prowl_d.orbit == -prowl_side and prowl_d.evade_cooldown > 0.0 and prowl_reloading > prowl_d.worth(player) + 1.0 and prowl_hurt > prowl_d.worth(player) + 0.5, "Hit hard on its way in it does not stand and take it: it breaks off and gets out of the line of fire, or with nothing to hide behind goes in at once; and whoever reloads or is hurt is worth more to it as prey")
	prowl_d._retire()
	prowl_d.queue_free()
	# It does not hang about in view: a short stalk, then it commits; shot at meanwhile, at once.
	var prowl_h := game.spawn_enemy("prowler") as Prowler
	prowl_h.set_physics_process(false)
	prowl_h.global_position = Vector3(0.0, 0.08, 30.0)
	prowl_h.prey = player
	prowl_h.nerve = 5000.0
	prowl_h._set_mode("circle")
	prowl_h.attack_left = 9.0
	prowl_h.stagger_cooldown = 9.0
	prowl_h.evade_cooldown = 9.0
	prowl_h.receive_hit(20.0, Vector3.BACK, false)
	var prowl_shot_in: bool = prowl_h.attack_left <= 0.1
	prowl_h._set_mode("circle")
	prowl_h.attack_left = 9.0
	for prowl_step in range(int(Prowler.CIRCLE_MOST * 60.0) + 6):
		prowl_h._physics_process(1.0 / 60.0)
		if prowl_h.mode != "circle":
			break
	var prowl_committed: bool = prowl_h.mode != "circle" or prowl_h.attack_left <= 0.0
	prowl_h._set_mode("lurk")
	prowl_h.lurk_left = 5.0
	prowl_h.tight_for = 0.0
	prowl_h.receive_hit(20.0, Vector3.BACK, false)
	expect(prowl_shot_in and prowl_committed and prowl_h.lurk_left <= 0.3 and prowl_h.tight_for >= Prowler.SHIFT_AFTER.y and Prowler.WAIT.y <= 1.5 and Prowler.LURK_SECONDS.y <= 2.5, "The Prowler goes round its prey only briefly before it commits, at once when it is shot at meanwhile, and it does not wait long in front of a place it does not follow")
	prowl_h._retire()
	prowl_h.queue_free()
	# --- its spit, and the pool it leaves
	player.health = 100.0
	player.velocity = Vector3.ZERO
	face(game, Vector3(0, 0.05, 22.0), PI)
	var prowl_e := game.spawn_enemy("prowler") as Prowler
	prowl_e.set_physics_process(false)
	prowl_e.global_position = Vector3(0.0, 0.08, 34.0)
	prowl_e.model.rotation.y = 0.0
	prowl_e.prey = player
	prowl_e.mode = "circle"
	# (It stands on the ground: a body that was only put somewhere does not know that yet.)
	prowl_e.velocity = Vector3(0, -9.0, 0)
	prowl_e.move_and_slide()
	prowl_e.spit_cooldown = 0.0
	prowl_e.still_for = 0.0
	var prowl_moving: bool = not prowl_e._may_spit(player.global_position, 12.0)
	prowl_e.still_for = Prowler.SPIT_STILL.y + 1.0
	var prowl_close: bool = not prowl_e._may_spit(player.global_position, Prowler.SPIT_RANGE.x - 1.0)
	var prowl_may: bool = prowl_e._may_spit(player.global_position, 12.0)
	prowl_e.clung_to = player
	var prowl_holding: bool = not prowl_e._may_spit(player.global_position, 12.0)
	prowl_e.clung_to = null
	prowl_e._start_spit()
	var prowl_tell: bool = prowl_e.mode == "spit" and (prowl_e.model as ProwlerVisual).state == "stagger" and ProwlerPool.globs.is_empty() and not prowl_e._may_spit(player.global_position, 12.0) and prowl_e.spit_cooldown == Prowler.SPIT_REST
	prowl_e.spits = Prowler.SPIT_MOST
	prowl_e.spit_cooldown = 0.0
	var prowl_spent: bool = not prowl_e._may_spit(player.global_position, 12.0)
	for prowl_step in range(int(Prowler.SPIT_WIND * 60.0) + 4):
		prowl_e._physics_process(1.0 / 60.0)
	var prowl_stood: Vector3 = player.global_position
	var prowl_glob: ProwlerPool.Glob = ProwlerPool.globs[0] if ProwlerPool.globs.size() == 1 else null
	expect(prowl_moving and prowl_close and prowl_may and prowl_holding and prowl_tell and prowl_spent and prowl_glob != null and prowl_glob.to.distance_to(prowl_stood) < 0.1 and ProwlerPool.pools.is_empty(), "The Prowler spits only at somebody who has stayed put, from a distance, not while it holds anybody and not again soon; it shows it first, and the glob flies to where he stood")
	# The survivor walks on: the glob comes down where he was, and the pool lies there.
	face(game, Vector3(7.0, 0.05, 22.0), PI)
	if prowl_glob != null:
		prowl_glob.set_physics_process(false)
		for prowl_step in range(90):
			if is_instance_valid(prowl_glob) and not prowl_glob.is_queued_for_deletion():
				prowl_glob._physics_process(1.0 / 60.0)
	var prowl_pool: ProwlerPool = ProwlerPool.pools[0] if ProwlerPool.pools.size() == 1 else null
	var prowl_missed: bool = prowl_pool != null and player.health == 100.0 and Vector2(prowl_pool.global_position.x - prowl_stood.x, prowl_pool.global_position.z - prowl_stood.z).length() < 0.3
	var prowl_in := false
	var prowl_rim := false
	var prowl_spares := false
	var prowl_fades := false
	var prowl_walks := false
	if prowl_pool != null:
		prowl_pool.set_physics_process(false)
		prowl_pool._physics_process(ProwlerPool.TICK + 0.1)
		prowl_rim = player.health == 100.0 and ProwlerPool.at(player.global_position) == null
		var prowl_dummy: Infected = game.spawn_enemy("mauler")
		prowl_dummy.set_physics_process(false)
		prowl_dummy.global_position = prowl_pool.global_position + Vector3(0.5, 0.05, 0.0)
		var prowl_was: float = prowl_dummy.health
		face(game, prowl_pool.global_position + Vector3(0, 0.05, ProwlerPool.RADIUS - 0.4), PI)
		prowl_pool._physics_process(ProwlerPool.TICK + 0.1)
		prowl_in = player.health < 100.0 and player.health >= 100.0 - ProwlerPool.HARM * prowl_pool.worth - 0.01 and ProwlerPool.at(player.global_position) == prowl_pool
		prowl_spares = prowl_dummy.health == prowl_was
		prowl_dummy._retire()
		prowl_dummy.queue_free()
		# Whoever walks by himself is led out of it and not into it.
		var prowl_inside: Vector3 = player.global_position
		var prowl_out: Vector3 = ProwlerPool.step_out(prowl_inside, prowl_inside, 0.5)
		prowl_walks = prowl_out.distance_to(prowl_pool.global_position) > prowl_inside.distance_to(prowl_pool.global_position) + 0.4 and ProwlerPool.step_out(prowl_inside, prowl_stood + Vector3(6, 0, 0), 0.5) == prowl_stood + Vector3(6, 0, 0)
		# In its last seconds it shrinks, and then it is gone.
		var prowl_full: float = prowl_pool.reach()
		prowl_pool.left = ProwlerPool.FADING * 0.5
		prowl_fades = prowl_full == ProwlerPool.RADIUS and prowl_pool.reach() < prowl_full * 0.8
		prowl_pool._physics_process(ProwlerPool.FADING)
		prowl_fades = prowl_fades and ProwlerPool.pools.is_empty()
	expect(prowl_missed and prowl_rim and prowl_in and prowl_spares and prowl_walks and prowl_fades, "The glob misses who has walked on; the pool hurts who stands in it by ticks and nobody past its rim, does nothing to the infected, a walker is led out of it, and it shrinks and is gone")
	player.health = 100.0
	prowl_e._retire()
	prowl_e.queue_free()
	# --- where it has room: the map of mission two
	var prowl_mission: int = game.profile.mission
	var prowl_skipped: bool = game.intro_skipped
	game.profile.mission = 2
	game.intro_skipped = true
	game.hive.resume_at = "labs"
	game.start_run()
	await frames(3)
	var prowl_dir: HiveProwler = game.hive.prowl
	var prowl_wide: Vector3 = game.hive._point("junction")
	var prowl_tight: Vector3 = game.hive._point("control")
	expect(prowl_dir.open_ground(prowl_wide) >= HiveProwler.ROOM_MIN and prowl_dir.open_ground(game.hive._point("hall_end")) >= HiveProwler.ROOM_MIN and prowl_dir.open_ground(game.hive._point("cafeteria")) >= HiveProwler.ROOM_MIN and prowl_dir.open_ground(prowl_tight) < HiveProwler.ROOM_STAY and prowl_dir.open_ground(game.hive._point("car_a")) < HiveProwler.ROOM_STAY and prowl_dir.width_of(prowl_wide) >= 6.0 and not prowl_dir.may_follow(prowl_wide, prowl_tight) and not prowl_dir.wide_way(prowl_wide, game.hive._point("car_a")), "The ring, the canteen and the hall are ground it comes to (%d m2 at the junction); the control room and a carriage are not (%d m2), and no wide way leads into them" % [int(prowl_dir.open_ground(prowl_wide)), int(prowl_dir.open_ground(prowl_tight))])
	# In something tight no call comes; in the open it does, and the first time it shows itself.
	face(game, prowl_tight + Vector3(0, 0.05, 0), 0.0)
	prowl_dir.wait_left = 0.0
	for prowl_step in range(150):
		await get_tree().physics_frame
		game.hive.stage_time = 30.0
		player.health = 100.0
	var prowl_quiet: bool = not prowl_dir.visiting and prowl_dir.call_left < 0.0
	prowl_dir.visits = 0
	prowl_dir.shown = false
	face(game, prowl_wide + Vector3(0, 0.05, 0), 0.0)
	for prowl_step in range(600):
		await get_tree().physics_frame
		game.hive.stage_time = 30.0
		player.health = 100.0
		if prowl_dir.visiting:
			break
	var prowl_c: Prowler = prowl_dir.beast
	var prowl_came: bool = prowl_dir.visiting and is_instance_valid(prowl_c) and prowl_c.herald and prowl_c.roomy.is_valid() and prowl_dir.wide_way(prowl_c.global_position, prowl_wide)
	# The squad withdraws into something tight: it does not follow, waits, and goes - undriven.
	var prowl_lurks := false
	var prowl_near := 99.0
	if prowl_came:
		face(game, prowl_tight + Vector3(0, 0.05, 0), 0.0)
		# (Up to 40 s: it has to get there, settle into waiting and wait out Prowler.LURK_SECONDS
		# - 15 s were sometimes not enough, on next as well.)
		for prowl_step in range(2400):
			await get_tree().physics_frame
			game.hive.stage_time = 30.0
			player.health = 100.0
			if not is_instance_valid(prowl_c) or prowl_c.leaving:
				break
			prowl_c.prey = player
			prowl_lurks = prowl_lurks or prowl_c.mode == "lurk"
			prowl_near = minf(prowl_near, prowl_c.global_position.distance_to(player.global_position))
	expect(prowl_quiet and prowl_came and prowl_lurks and prowl_near > 6.0 and (not is_instance_valid(prowl_c) or (prowl_c.leaving and not prowl_c.broke_hurt)) and prowl_dir.wounds == 0, "It does not come to a squad in a tight place; it comes to one in the open, and when they withdraw into something tight it waits outside and goes without having been driven off (never nearer than %.0f m)" % prowl_near)
	# Its way: what it has learnt it does not get through, its ways leave out - and only its.
	var prowl_way_from: Vector3 = game.hive._point("junction")
	var prowl_way_to: Vector3 = game.hive._point("security")
	var prowl_g := Prowler.new()
	prowl_g.game = game
	prowl_g.kind = "prowler"
	prowl_g.uncounted = true
	prowl_g.position = prowl_way_from + Vector3(0, 0.08, 0)
	game.enemies.add_child(prowl_g)
	prowl_g.set_physics_process(false)
	var prowl_shared: PackedVector3Array = game.cabin.path_between(prowl_way_from, prowl_way_to)
	var prowl_mid: Vector3 = prowl_shared[prowl_shared.size() / 2] if prowl_shared.size() > 4 else prowl_way_from
	var prowl_level: int = game.cabin.level_of(prowl_mid)
	var prowl_cells := {}
	for prowl_dx in range(-2, 3):
		for prowl_dz in range(-2, 3):
			prowl_cells[Vector2i(roundi(prowl_mid.x / CabinMap.CELL) + prowl_dx, roundi(prowl_mid.z / CabinMap.CELL) + prowl_dz)] = Time.get_ticks_msec() / 1000.0
	Prowler.blocked.clear()
	Prowler.blocked_map = game.cabin.get_instance_id()
	Prowler.blocked[prowl_level] = prowl_cells
	var prowl_own: PackedVector3Array = prowl_g.way_between(prowl_way_from, prowl_way_to)
	var prowl_avoids := true
	for prowl_point in prowl_own:
		prowl_avoids = prowl_avoids and Vector2(prowl_point.x - prowl_mid.x, prowl_point.z - prowl_mid.z).length() > 0.6
	var prowl_others: bool = game.cabin.path_between(prowl_way_from, prowl_way_to) == prowl_shared
	Prowler.blocked.clear()
	expect(prowl_shared.size() > 4 and prowl_avoids and prowl_others, "The Prowler's ways leave out what it has learnt it does not get through, and nobody else's way changes for that")
	# Another way round: out of sight it is gone, and it comes again on its prey's level, out of
	# everybody's sight, at a distance, growling first. (Seeded: the same places every time.)
	seed(4242)
	face(game, prowl_wide + Vector3(0, 0.05, 0), 0.0)
	prowl_g.global_position = prowl_way_to + Vector3(0, 0.08, 0)
	prowl_g.prey = player
	prowl_g.nerve = 0.0
	prowl_g.roomy = prowl_dir.may_follow
	prowl_g.width = prowl_dir.width_of
	prowl_g.ground = prowl_dir.open_ground
	prowl_g.mode = "close"
	prowl_g.shift_rest = 0.0
	prowl_g._start_shift()

	for prowl_step in range(300):
		prowl_g._physics_process(1.0 / 60.0)
		if prowl_g.shift_phase == "away":
			break
	var prowl_hidden: bool = prowl_g.shift_phase == "away" and not prowl_g.is_targetable() and prowl_g.collision_layer == 0 and prowl_g.absent
	var prowl_back := Vector3.INF
	for prowl_step in range(int((Prowler.SHIFT_HIDDEN + Prowler.SHIFT_GIVE_UP) * 60.0) + 30):
		prowl_g._physics_process(1.0 / 60.0)
		if prowl_g.shift_phase == "warn":
			prowl_back = prowl_g.global_position
			break
	var prowl_off: float = Vector2(prowl_back.x - player.global_position.x, prowl_back.z - player.global_position.z).length() if prowl_back != Vector3.INF else -1.0
	var prowl_fair: bool = prowl_back != Vector3.INF and prowl_off >= Prowler.SHIFT_REACH.x - 0.6 and prowl_off <= Prowler.SHIFT_REACH.y + 0.6 and game.cabin.level_of(prowl_back) == game.cabin.level_of(player.global_position) and not prowl_g._seen_by_any(prowl_back) and prowl_g.is_targetable() and prowl_g.shift_rest > Prowler.SHIFT_REST - Prowler.SHIFT_HIDDEN - Prowler.SHIFT_GIVE_UP - 1.0
	var prowl_rests: bool = prowl_g.shift_rest > 0.0
	# (The dice of the rest of the run are their own again.)
	randomize()
	expect(prowl_hidden and prowl_fair and prowl_rests and prowl_g.mode == "shift", "Out of sight the Prowler can be gone and come again on its prey's level - %.0f m off him, where nobody of the squad can see, growling first - and not again for a while" % prowl_off)
	# Through narrow parts at a prowl, in the open at a gallop.
	prowl_g.shift_phase = ""
	prowl_g._set_mode("close")
	prowl_g.global_position = prowl_way_from + Vector3(0, 0.08, 0)
	prowl_g.prey = player
	face(game, prowl_way_to + Vector3(0, 0.05, 0), 0.0)
	prowl_g.width = func(_at: Vector3) -> float: return 2.0
	prowl_g.roomy = Callable()
	var prowl_slow := 0.0
	for prowl_step in range(90):
		prowl_g._physics_process(1.0 / 60.0)
		prowl_slow = maxf(prowl_slow, prowl_g.gait_pace)
	expect(prowl_slow > 0.5 and prowl_slow <= Prowler.NARROW_PACE + 0.01, "Where the passage is narrow it goes at a prowl, not a gallop (%.1f m/s)" % prowl_slow)
	prowl_g._retire()
	prowl_g.queue_free()
	game.return_to_menu()
	game.profile.mission = prowl_mission
	game.intro_skipped = prowl_skipped
	game.team_enabled = true
	game.start_run()

## What came with v0.9: the Medic and its cloud, the C.R.U. shield bearer, a Crusher before
## the last round, gas that comes and goes, errands upstairs, a blast worth the name.
func _threats(game: Node3D) -> void:
	var cabin: CabinMap = game.cabin
	var spots: Dictionary = cabin.points
	var player: Survivor = game.player
	var mission: MissionDirector = game.mission
	game.team_enabled = false
	game.start_run()
	mission.plain()
	game.preparation_left = 9999.0
	# --- the Medic
	face(game, Vector3(0, 0.05, 22.0), PI)
	var medic: Infected = game.spawn_enemy("healer")
	medic.position = Vector3(0, 0.05, 29.5)
	var hurt: Infected = game.spawn_enemy("mauler")
	hurt.position = medic.wisp_position(1)
	hurt.health = 40.0
	hurt.alert = false
	var far: Infected = game.spawn_enemy("mauler")
	far.set_physics_process(false)
	far.position = medic.position + Vector3(12.0, 0, 3.0)
	far.health = 40.0
	await wait(1.2)
	expect(medic.cloud != null and medic.cloud.get_child_count() == Infected.WISPS.size() and hurt.health > 44.0 and hurt.warded > 0.0 and hurt.model.buffed and far.health == 40.0 and far.warded <= 0.0 and not far.model.buffed and hurt.get_collision_exceptions().has(medic), "A Medic's gas strengthens every infected it touches, and nobody else: it mends, one sees it, and nobody gets stuck behind the Medic")
	hurt.set_physics_process(false)
	var mended := hurt.health
	hurt.receive_hit(20.0, Vector3.FORWARD)
	expect(is_equal_approx(mended - hurt.health, 20.0 * Infected.CLOUD_WARD) and medic.global_position.distance_to(player.global_position) > 6.5, "Whoever the gas has strengthened takes less harm, and the Medic itself keeps back")
	var beside_medic := medic.wisp_position(3)
	expect(game.toxic_at(beside_medic) and not game.toxic_at(medic.global_position + Vector3(-9.0, 0, 0)) and player.health == 100.0, "The gas poisons the air for survivors inside it")
	# Away from the gas the strength lasts a while and then wears off.
	hurt.set_physics_process(true)
	hurt.position = medic.position + Vector3(14.0, 0, -4.0)
	hurt.warded = 0.4
	await wait(0.7)
	expect(hurt.warded <= 0.0 and not hurt.model.buffed, "Out of the gas the strength wears off again")
	hurt.set_physics_process(false)
	medic.receive_hit(9999.0, Vector3.FORWARD)
	await frames(3)
	expect(medic.dead and medic.cloud == null and not game.toxic_at(beside_medic), "With the Medic dead its gas lifts")
	for foe in [hurt, far]:
		foe.receive_hit(9999.0, Vector3.FORWARD)
	# --- the shield bearer
	var bearer := game.spawn_enemy("cru_shield") as CruSoldier
	bearer.set_physics_process(false)
	bearer.position = Vector3(0, 0.05, 28.0)
	bearer.model.rotation.y = 0.0
	await frames(2)
	var full := bearer.health
	bearer.receive_hit(60.0, Vector3.BACK)
	var after_front := bearer.health
	bearer.receive_hit(60.0, Vector3.RIGHT)
	var after_side := bearer.health
	expect(after_front == full and after_side < full and bearer.blocks(Vector3.BACK) and not bearer.blocks(Vector3.FORWARD) and (bearer.model as CruVisual).shield != null, "A shield stops what comes from the front, and nothing else")
	game.explode(bearer.position + Vector3(0, 0.5, -2.0), 5.0, 0.0, 100.0, "blast")
	expect(bearer.health < after_side and not game.blasting and player.health == 100.0, "A blast goes round the shield")
	# He comes round slowly: whoever runs past him has his back for a while.
	bearer.set_physics_process(true)
	face(game, Vector3(0, 0.05, 34.0), 0.0)
	var yaw_before: float = bearer.model.rotation.y
	await wait(1.0)
	var turned := absf(angle_difference(yaw_before, bearer.model.rotation.y))
	expect(turned > 0.4 and turned < 1.3 and not bearer.blocks((bearer.global_position - player.global_position).normalized()), "The shield bearer turns slowly: a second after being passed his back is still open (%.2f rad)" % turned)
	var behind: Vector3 = bearer.facing()
	bearer.receive_hit(9999.0, behind)
	expect(bearer.dead and MissionDirector.SQUAD_ORDER[1] == "cru_shield", "Shot in the back he falls; every squad of the C.R.U. brings one")
	# --- the Crusher before the last round (round six a plain one: the plan may give it to
	# the C.R.U., which the second half of this check does on purpose)
	# (Without the story, which may claim a late round for its own fight.)
	var story_was: bool = game.story.enabled
	game.story.enabled = false
	game.wave = 5
	mission.plan[5] = {"wave": "classic", "tasks": []}
	game.begin_wave()
	var early: bool = game.spawn_queue.has("crusher")
	var medics: int = game.spawn_queue.count("healer")
	game.spawn_queue.clear()
	game.wave = 5
	mission.plan[5] = {"wave": "cru", "tasks": []}
	game.begin_wave()
	expect(early and medics == 1 and not game.spawn_queue.has("crusher"), "A Crusher and a Medic come in round six, but no Crusher into a round of the C.R.U.")
	game.story.enabled = story_was
	game.spawn_queue.clear()
	mission.wave_kind = "classic"
	game.phase = "preparing"
	game.preparation_left = 9999.0
	game.gas.clear()
	# --- gas that comes and goes
	expect(GasField.pockets_for(1) == 0 and GasField.pockets_for(2) == 1 and GasField.pockets_for(3) == 2 and GasField.pockets_for(5) == 2 and GasField.pockets_for(8) == 3, "Banks of gas come with the rounds")
	var where: Vector3 = (spots.yard_south as Vector3) + Vector3(5.0, 0, 6.0)
	var pocket: Dictionary = game.gas._add(where, 60.0, 1.0)
	expect(game.gas.toxic_at(where + Vector3(2.0, 0.05, 0)) and game.toxic_at(where) and not game.gas.toxic_at(where + Vector3(9.5, 0, 0)) and not game.gas.toxic_at(where + Vector3(0, 3.4, 0)) and (mission.export_state()[2] as Array).size() == 3 and (game.gas.export_state()[1] as Array).size() == 1, "A pocket of gas poisons the yard where it lies, and the other player is told")
	face(game, where + Vector3(1.0, 0.05, 0), 0.0)
	player.health = 100.0
	player.mask_level = 0
	player.filter_left = 0.0
	await wait(4.6)
	expect(player.health < 100.0 and str(game.interaction_prompt()).contains("Raus aus dem Gas"), "Without a mask the pocket hurts after a few breaths")
	player.health = 100.0
	player.mask_level = 2
	player.filter_left = player.filter_capacity()
	await wait(2.0)
	expect(player.health == 100.0 and player.filter_left < player.filter_capacity() - 1.0, "A gas mask keeps its wearer safe while the filter lasts")
	pocket.going = true
	pocket.strength = 0.01
	# Long enough for the last of it to go whatever the frame rate is.
	await wait(0.3)
	expect(game.gas.pockets.is_empty() and not game.toxic_at(where), "A pocket thins out and is gone")
	player.mask_level = 0
	player.filter_left = 0.0
	game.gas._set_flood("on", 30.0)
	game.gas.flood_strength = 1.0
	face(game, (spots.hall as Vector3) + Vector3(0, 0.05, 0), 0.0)
	await frames(6)
	expect(game.toxic_at(player.global_position) and not game.toxic_at(spots.gallery) and not game.toxic_at((spots.barn as Vector3) + Vector3(0, 0.1, 0)) and not game.toxic_at(spots.lab) and str(game.interaction_prompt()).contains("Nach oben"), "Gas on the ground floor leaves the upper floor, the cellar and the outbuildings clear")
	game.gas.end_round()
	await wait(1.8)
	expect(game.gas.flood_state == "" and not game.toxic_at(player.global_position), "When the round is over the gas goes")
	cabin.lock_all()
	var planned := false
	for i in range(30):
		game.gas.begin_round(8)
		planned = planned or game.gas.flood_wait > 0.0
	var barred := planned
	cabin.unlock("upper", true)
	for i in range(40):
		game.gas.begin_round(8)
		planned = planned or game.gas.flood_wait > 0.0
	expect(not barred and planned and game.gas.wanted == 3, "The gas alarm in the house only comes once the upper floor is open")
	game.gas.clear()
	# --- the dead lie on the farm all night
	mission.clear()
	mission._lay_bodies()
	mission._sync_props()
	var lying: int = mission.bodies.size()
	var all_there: bool = mission.body_props.size() == lying
	var loot: Dictionary = mission._start_task("codes")
	var on_the_dead := true
	for item in loot.items:
		var found := false
		for body in mission.bodies:
			if (body.pos as Vector3).is_equal_approx(item.pos) and body.codes:
				found = true
		on_the_dead = on_the_dead and found
	var told: Array = mission.export_state()[2]
	mission._drop_tasks()
	mission._sync_props()
	expect(lying == MissionDirector.BODY_COUNT and all_there and on_the_dead and told.size() == 3 and (told[2] as Array).size() == lying and mission.bodies.size() == lying and mission.body_props.size() == lying and is_instance_valid(mission.body_props[0]), "The dead scientists lie on the farm all night: an errand sends the squad to them, and they stay when it is over")
	# --- errands upstairs
	mission.upstairs_share = 1.0
	var codes: Dictionary = mission._start_task("codes")
	var high: Vector3 = codes.items[0].pos
	expect(cabin.level_of(high) == 1 and cabin.level_of(codes.items[1].pos) == 0 and not cabin.path_between(spots.hall, high).is_empty(), "One of the dead can lie on the upper floor of the farmhouse")
	cabin.lock_all()
	var grounded: Dictionary = mission._start_task("codes")
	expect(cabin.level_of(grounded.items[0].pos) == 0, "While the upper floor is barred nothing is put up there")
	for area in cabin.AREAS:
		cabin.unlock(area, true)
	mission.upstairs_share = 0.0
	mission.clear()
	# --- the blast of a grenade, and the shell that brings it
	game.fx.explosion(Vector3(0, 0.4, 40.0), 6.5, "blast")
	face(game, Vector3(0, 0.05, 22.0), PI)
	player.health = 100.0
	player.unlock("launcher")
	await wait(0.4)
	player.shot_cooldown = 0.0
	player.shoot()
	await frames(2)
	var shell: Throwable = null
	for node in game.ordnance.get_children():
		if node is Throwable and node.impact:
			shell = node
	expect(game.fx.ring_texture != null and game.fx.puff_textures.size() == 3 and shell != null and shell.shell != null and shell.lock_rotation and shell.find_children("*", "CPUParticles3D", false, false).size() == 1, "A grenade's blast throws a ring over the ground, and a shell from the launcher draws smoke behind it")
	await wait(1.6)
	# --- the picture: the 3D resolution from the menu
	var view: Viewport = game.get_viewport()
	game.set_render_scale(0.5, false)
	var halved: bool = is_equal_approx(view.scaling_3d_scale, 0.5) and view.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR
	game.set_render_scale(0.05, false)
	var bounded: bool = is_equal_approx(view.scaling_3d_scale, 0.3)
	game.set_render_scale(1.0, false)
	var first: float = game.default_render_scale()
	expect(halved and bounded and is_equal_approx(view.scaling_3d_scale, 1.0) and view.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR and first >= 0.5 and first <= 1.0, "The 3D picture can be drawn with fewer pixels and is blown up again; at full size it is left alone")
	await _toughness(game)
	await _hit_answer(game)
	await _ding_answer(game)
	await _second_exploder(game)
	await _crusher_shell(game)
	await _crusher_guard(game)
	await _crusher_toughness(game)
	await _crusher_head_zone(game)
	await _hive_staff(game)
	game.team_enabled = true
	game.start_run()
	await _companions(game)

## The companions: they take more than they did, and helping one up takes holding [E]
## while it gets up.
func _companions(game: Node3D) -> void:
	var player: Survivor = game.player
	game.mission.plain()
	game.preparation_left = 9999.0
	await frames(3)
	var mate: Teammate = game.team[0]
	for one in game.team:
		one.set_physics_process(false)
	mate.health = mate.max_health
	mate.receive_damage(100.0)
	expect(not mate.down and is_equal_approx(mate.health, mate.max_health - 100.0 * Teammate.ARMOUR) and Teammate.ARMOUR <= 0.56 and Teammate.ARMOUR >= 0.45 and mate.max_health / Teammate.ARMOUR >= 143.0 * 1.3, "A companion stands a third more than it did: it goes down after %.0f points of harm, not after 143" % (mate.max_health / Teammate.ARMOUR))
	# Down, and the survivor beside it: a press does nothing, holding [E] gets it up.
	var need: float = game.REVIVE_SECONDS
	var helped: int = int(game.stats.revives)
	mate.receive_damage(9999.0)
	face(game, mate.global_position + Vector3(0.9, 0, 0), 0.0)
	await frames(2)
	var asks: bool = mate.down and game.fallen_mate() == mate and game.interaction_prompt().contains("[E] halten") and game.help_share() == 0.0
	game.interact()
	asks = asks and mate.down and int(game.stats.revives) == helped
	var held := 0.0
	while held < need * 0.5:
		game.help_up(0.05)
		held += 0.05
	game.hud._process(0.05)
	var halfway: bool = mate.down and mate.visual.mode == "rising" and absf(game.help_share() - 0.5) < 0.06 and game.hud.hold_bar.visible and absf(game.hud.hold_bar.value - game.help_share()) < 0.01
	# Let go: it sinks back, and the help starts over.
	mate._recover(Teammate.LIFT_GRACE + 0.05)
	game.hud._process(0.05)
	var let_go: bool = mate.down and mate.lifted == 0.0 and game.help_share() == 0.0 and mate.visual.mode == "down" and not game.hud.hold_bar.visible
	# Walking away does the same.
	game.help_up(0.6)
	player.global_position = mate.global_position + Vector3(9.0, 0, 0)
	var nobody: bool = not game.help_up(0.6)
	mate._recover(Teammate.LIFT_GRACE + 0.05)
	var walked_off: bool = nobody and mate.down and mate.lifted == 0.0
	expect(need >= 2.0 and need <= 2.5 and asks and halfway and let_go and walked_off, "Helping a companion up takes holding [E] for %.1f s: a press does nothing, the HUD shows how far it is, and letting go or walking away starts it over" % need)
	face(game, mate.global_position + Vector3(0.9, 0, 0), 0.0)
	held = 0.0
	while mate.down and held < 6.0:
		game.help_up(0.05)
		held += 0.05
	mate._recover(0.05)
	expect(not mate.down and absf(held - need) < 0.11 and is_equal_approx(mate.health, mate.max_health * 0.6) and int(game.stats.revives) == helped + 1 and mate.collision_layer == 2 and mate.visual.mode == "stand" and mate.is_targetable(), "Held all the way, it gets up while it is held and stands after %.1f s" % held)
	# Left alone it still gets up by itself after a while, as before.
	mate.receive_damage(9999.0)
	mate._recover(Teammate.DOWN_SECONDS + 0.1)
	expect(not mate.down and mate.rising_left > 0.0, "Left alone, a companion still gets up by itself after %.0f s" % Teammate.DOWN_SECONDS)
	mate._recover(6.0)
	await _heal_grenade(game)
	await _squad_awake(game)
	game.start_run()

## The companions do a little more: their weapons keep up with the night and the level,
## they throw into a knot of infected and harm no survivor with it, they open a heal field
## for whoever is hurt, help each other up, and shoot first at what holds the survivor down.
func _squad_awake(game: Node3D) -> void:
	var player: Survivor = game.player
	var mate: Teammate = game.team[0]
	var other: Teammate = game.team[1]
	_wipe_all(game)
	await wait(0.5)
	game.fx.clear()
	game.fire.clear()
	game.heal.clear()
	for node in game.ordnance.get_children():
		node.queue_free()
	for one in game.team:
		one.set_physics_process(false)
		one.revive(true)
		one._recover(8.0)
		one.buff_left = 0.0
	# --- their weapons improve by themselves, and make up a share of the level's toughness
	var level_before: String = game.level
	game.wave = 1
	game.squad_arms = 0
	var plain: float = mate.arms()
	game.wave = 5
	game.bark_until.clear()
	game.talk_until = 0
	for cue in ["frag", "molotov", "heal", "mate_rescue", "rescue", "arms_up"]:
		Radio.last.erase(mate.look + "/" + cue)
	mate._keep_up()
	var said_up: bool = Radio.last.has(mate.look + "/arms_up")
	expect(said_up, "The squad calls out a better weapon step")
	var stepped: bool = is_equal_approx(plain, 1.0) and Teammate.arms_level(1) == 0 and Teammate.arms_level(1 + Teammate.ARMS_EVERY) == 1 and Teammate.arms_level(60) == Teammate.ARMS_TOP and is_equal_approx(mate.arms(), 1.0 + Teammate.ARMS_STEP * Teammate.arms_level(5)) and int(game.squad_arms) == Teammate.arms_level(5) and is_equal_approx(mate.strength(), mate.damage_factor * mate.arms() * lerpf(Teammate.GREEN_DAMAGE, 1.0, mate.seasoned()))
	game.brood_on = true
	game.level = "hard"
	game._set_modifier("")
	var hard_brood: float = float(Profile.DIFFICULTIES.hard.brood)
	var kept_up: bool = hard_brood > 1.0 and is_equal_approx(mate.arms(), (1.0 + Teammate.ARMS_STEP * Teammate.arms_level(5)) * (1.0 + Teammate.ARMS_BROOD * (hard_brood - 1.0)))
	game.brood_on = false
	game.level = level_before
	game._set_modifier("")
	expect(stepped and kept_up, "The companions' weapons improve by themselves - a step every %d rounds, said on the HUD - and make up %.0f %% of what a level's infected take more" % [Teammate.ARMS_EVERY, Teammate.ARMS_BROOD * 100.0])
	# --- a knot of infected: something is thrown into it, never at a survivor's feet
	face(game, Vector3(0, 0.05, 22.0), PI)
	mate.global_position = Vector3(1.5, 0.05, 23.0)
	other.global_position = Vector3(-1.5, 0.05, 22.5)
	var knot_at := Vector3(0, 0, 35.0)
	var pack: Array = []
	for i in range(5):
		var one: Infected = game.spawn_enemy("mauler")
		one.set_physics_process(false)
		one.position = knot_at + Vector3(cos(i * 1.26) * 1.2, 0.05, sin(i * 1.26) * 1.2)
		one.max_health = 4000.0
		one.health = 4000.0
		pack.append(one)
	await frames(3)
	mate.crowd = 0
	var spot: Vector3 = mate._knot()
	var found: bool = spot != Vector3.INF and spot.distance_to(knot_at) < 1.7
	(pack[3] as Infected).position.x += 40.0
	(pack[4] as Infected).position.x += 40.0
	await frames(2)
	var too_few: bool = mate._knot() == Vector3.INF
	(pack[3] as Infected).position.x -= 40.0
	(pack[4] as Infected).position.x -= 40.0
	player.global_position = knot_at + Vector3(3.0, 0.05, 0)
	await frames(2)
	var not_at_his_feet: bool = mate._knot() == Vector3.INF
	# What it throws goes off among them - and does nothing to the survivors beside it.
	other.global_position = knot_at + Vector3(-2.0, 0.05, 0.5)
	player.health = 100.0
	player.armor = 0.0
	var bomb: Throwable = mate._lob("grenade", knot_at)
	var lobbed: bool = bomb.friendly and bomb.kind == "grenade" and bomb.linear_velocity.y > 0.0 and bomb.fuse > 0.5 and bomb.fuse < 2.3
	bomb.linear_velocity = Vector3.ZERO
	bomb.global_position = knot_at + Vector3(0, 0.3, 0)
	bomb.fuse = 0.0
	await frames(3)
	var harmless: bool = (pack[0] as Infected).health < 4000.0 and player.health == 100.0 and is_equal_approx(other.health, other.max_health) and not other.down
	var bottle: Throwable = mate._lob("molotov", knot_at)
	var bottle_tame: bool = bottle.friendly and bottle.kind == "molotov"
	bottle.linear_velocity = Vector3.ZERO
	bottle.global_position = knot_at + Vector3(0, 0.3, 0)
	bottle.fuse = 0.0
	await frames(3)
	var fire: FireField = game.fire
	var tame: bool = bottle_tame and fire.fires.size() == 1 and bool(fire.fires[0].tame) and fire.burning_at(player.global_position) and not fire.scalds(player.global_position)
	await wait(0.7)
	tame = tame and player.health == 100.0 and (pack[1] as Infected).burn_left > 0.0
	fire.clear()
	fire.ignite(game.fx.floor_below(player.global_position + Vector3.UP * 0.3))
	tame = tame and fire.scalds(player.global_position)
	fire.clear()
	expect(found and too_few and not_at_his_feet and lobbed and harmless and tame, "A companion throws into a knot of %d infected, never where a survivor stands within %.0f m; its grenade and its fire hurt the infected and no survivor (a bottle of the player's own still burns him)" % [Teammate.KNOT_COUNT, Teammate.THROW_SAFE])
	# --- rare, and with rests: one throw, then none for a while - not by the other either
	face(game, Vector3(0, 0.05, 22.0), PI)
	other.global_position = Vector3(-1.5, 0.05, 22.5)
	for node in game.ordnance.get_children():
		node.queue_free()
	await frames(2)
	for one in game.team:
		one.treat_rest = 999.0
		one.throw_rest = 0.0
		one.target = pack[0]
		one.crowd = 0
	game.squad_throw_ready = 0.0
	var thrown_before: int = game.squad_throws
	game.bark_until.clear()
	game.talk_until = 0
	for cue in ["frag", "molotov", "heal", "mate_rescue", "rescue", "arms_up"]:
		Radio.last.erase(mate.look + "/" + cue)
	mate._awake()
	var said_throw: bool = Radio.last.has(mate.look + "/frag") != Radio.last.has(mate.look + "/molotov")
	expect(said_throw, "A companion who throws calls what it is: a bottle is a molotov, a grenade a frag")
	other._awake()
	mate.throw_rest = 0.0
	mate._awake()
	var in_flight := 0
	for node in game.ordnance.get_children():
		if node is Throwable and (node as Throwable).friendly and not node.is_queued_for_deletion():
			in_flight += 1
	var rested: bool = in_flight == 1 and game.squad_throws == thrown_before + 1 and float(game.squad_throw_ready) >= float(game.elapsed) + Teammate.SQUAD_THROW_REST - 0.01 and Teammate.THROW_REST.x >= 30.0
	for node in game.ordnance.get_children():
		node.queue_free()
	for one in pack:
		_take_off(game, one as Infected)
	await frames(2)
	# --- a heal field for the survivor when he is low, and none when he is not
	for one in game.team:
		one.throw_rest = 999.0
		one.treat_rest = 0.0
		one.target = null
		one.health = one.max_health
	game.squad_treat_ready = 0.0
	player.health = 90.0
	mate._awake()
	var not_needed: bool = game.ordnance.get_child_count() == 0 and mate._wounded() == null
	player.health = 30.0
	var treats_before: int = game.squad_treats
	game.bark_until.clear()
	game.talk_until = 0
	for cue in ["frag", "molotov", "heal", "mate_rescue", "rescue", "arms_up"]:
		Radio.last.erase(mate.look + "/" + cue)
	mate._awake()
	other._awake()
	var said_heal: bool = Radio.last.has(mate.look + "/heal")
	expect(said_heal, "A companion who opens a heal field calls it out")
	var can: Throwable = null
	var cans := 0
	for node in game.ordnance.get_children():
		if node is Throwable and (node as Throwable).kind == "heal":
			can = node
			cans += 1
	var treated: bool = cans == 1 and can.friendly and game.squad_treats == treats_before + 1 and mate.treat_rest > 0.0 and float(game.squad_treat_ready) > float(game.elapsed)
	if can != null:
		can.linear_velocity = Vector3.ZERO
		can.global_position = player.global_position + Vector3(0.4, 0.3, 0)
		can.fuse = 0.0
	await frames(3)
	treated = treated and not game.heal.field_at(player.global_position).is_empty() and mate._wounded() == null
	game.heal.clear()
	player.health = 100.0
	expect(rested and not_needed and treated, "It stays rare - after a throw nobody of the squad throws for %.0f s - and a companion opens a heal field at the survivor's feet when he is below %.0f %% of his health, not otherwise" % [Teammate.SQUAD_THROW_REST, Teammate.TREAT_BELOW * 100.0])
	# --- they help each other up, unless they were told to hold; and what holds the
	# survivor down, or comes near somebody who is being helped, is shot first
	face(game, Vector3(0, 0.05, 10.0), PI)
	mate.global_position = Vector3(-10.0, 0.05, 30.0)
	other.global_position = Vector3(6.0, 0.05, 30.0)
	other.receive_damage(9999.0)
	mate.order = "follow"
	var goes: bool = other.down and mate._may_tend(INF) and mate.tending == other and not mate._may_tend(1.0)
	mate.order = "hold"
	var holds: bool = not mate._may_tend(INF)
	mate.order = "follow"
	var far: Infected = game.spawn_enemy("mauler")
	far.set_physics_process(false)
	far.position = Vector3(4.0, 0.05, 32.5)
	var nearer: Infected = game.spawn_enemy("mauler")
	nearer.set_physics_process(false)
	nearer.position = Vector3(-6.0, 0.05, 38.0)
	var leech: Infected = game.spawn_enemy("leech")
	leech.set_physics_process(false)
	leech.position = Vector3(-10.0, 0.05, 40.0)
	await frames(3)
	mate.target = null
	var as_ever: bool = mate._pick_target() == nearer
	other.lifted = 0.5
	mate.target = null
	var covers: bool = mate._pick_target() == far
	other.lifted = 0.0
	leech.clung_to = player
	mate.target = null
	var frees: bool = mate._pick_target() == leech
	leech.clung_to = null
	mate._may_tend(INF)
	mate.global_position = other.global_position + Vector3(1.0, 0, 0)
	game.bark_until.clear()
	game.talk_until = 0
	for cue in ["frag", "molotov", "heal", "mate_rescue", "rescue", "arms_up"]:
		Radio.last.erase(mate.look + "/" + cue)
	var held := 0.0
	while other.down and held < 6.0:
		mate._lift_friend(0.05)
		held += 0.05
	other._recover(0.05)
	var said_help: bool = Radio.last.has(mate.look + "/mate_rescue") and not Radio.last.has(mate.look + "/rescue")
	expect(said_help, "A companion who helps a fallen friend up says so (mate_rescue, not the call for the survivor)")
	expect(goes and holds and as_ever and covers and frees and not other.down and absf(held - Teammate.TEND_SECONDS) < 0.2 and mate.tending == null, "A companion goes to help a fallen one up (%.1f s at its side) unless it was told to hold or something is at its throat; a Leech on the survivor is shot before anything else, and whoever comes near somebody who is being helped before what is merely nearer" % held)
	for one in [far, nearer, leech]:
		_take_off(game, one)
	game.wave = 1
	await frames(2)

## The heal grenade: where it comes to rest a field opens that heals the survivors in it
## and nobody else; improved, the field raises whoever lies in it, and strengthened.
func _heal_grenade(game: Node3D) -> void:
	var player: Survivor = game.player
	var field: HealField = game.heal
	var mate: Teammate = game.team[0]
	var other: Teammate = game.team[1]
	# (The checks let the field's time pass themselves.)
	field.set_physics_process(false)
	var sold: bool = Survivor.GOODS.has("heal") and str(Survivor.GOODS.heal.group) == "use" and int(Survivor.GOODS.heal.max) >= 1 and int(Survivor.GOODS.heal.price) > 0 and Survivor.GOODS.has("heal_kit") and str(Survivor.GOODS.heal_kit.group) == "gear" and "use" in HiveStations.TABS and "gear" in HiveStations.TABS and InputMap.has_action("throw_heal") and Survivor.THROW_KEYS.has("heal") and Throwable.KINDS.has("heal")
	var pocket := false
	for entry in SurvivalHUD.TILES:
		pocket = pocket or str(entry[0]) == "heal"
	var asked: int = game.item_price("heal_kit")
	player.take_item("heal_kit")
	sold = sold and pocket and asked > 0 and game.item_price("heal_kit") == -1 and player.heal_level == 1
	player.heal_level = 0
	face(game, Vector3(0, 0.05, 22.0), PI)
	player.items.heal = 1
	player.throw_cooldown = 0.0
	player.throw("heal")
	var can: Throwable = null
	for node in game.ordnance.get_children():
		if node is Throwable and (node as Throwable).kind == "heal":
			can = node
	var thrown: bool = can != null and int(player.items.heal) == 0
	if can != null:
		can.fuse = 0.0
	await frames(3)
	expect(sold and thrown and not is_instance_valid(can) and field.fields.size() == 1 and int(field.fields[0].level) == 0, "The heal grenade is sold with the other grenades and thrown like them (key J); where it comes to rest its field opens. Its improvement is sold with the equipment")
	# In the field: the survivor and a companion are healed. Outside it, and the infected, are not.
	field.clear()
	var at := Vector3(0, 0, 27.0)
	field.open(at, 0)
	face(game, at + Vector3(1.0, 0.05, 0), PI)
	player.health = 40.0
	player.armor = 0.0
	mate.global_position = at + Vector3(-1.0, 0.05, 0.6)
	mate.health = mate.max_health * 0.3
	other.global_position = at + Vector3(HealField.RADIUS + 2.5, 0.05, 0)
	other.health = other.max_health * 0.3
	var foe: Infected = game.spawn_enemy("mauler")
	foe.set_physics_process(false)
	foe.position = at + Vector3(0, 0.05, -1.2)
	await frames(2)
	foe.health = foe.max_health * 0.5
	field.step(2.0)
	var healed: bool = player.health >= 40.0 + HealField.HEAL_PER_SECOND * 1.5 and player.health <= 40.0 + HealField.HEAL_PER_SECOND * 2.6 and mate.health >= mate.max_health * (0.3 + HealField.MATE_SHARE_PER_SECOND * 1.5) and mate.health <= mate.max_health * (0.3 + HealField.MATE_SHARE_PER_SECOND * 2.6)
	var only_them: bool = is_equal_approx(other.health, other.max_health * 0.3) and is_equal_approx(foe.health, foe.max_health * 0.5) and not field.field_at(foe.global_position).is_empty() and field.field_at(other.global_position).is_empty()
	# One who lies in a plain field stays down.
	mate.receive_damage(9999.0)
	field.step(HealField.RAISE_SECONDS + 1.0)
	expect(healed and only_them and mate.down, "The field heals the survivor (to %.0f from 40) and a companion in it, not whoever stands outside and not the infected; a plain field raises nobody" % player.health)
	# Improved, it raises whoever lies in it - a companion and the survivor himself - and
	# they get up strengthened: they take less, and their shots do more.
	field.clear()
	field.open(at, 1)
	var plain_shot: float = mate.strength()
	var plain_bonus: float = player._bonus(Survivor.WEAPONS.rifle, foe, false)
	player.go_down()
	field.step(HealField.RAISE_SECONDS + 0.6)
	var raised: bool = not mate.down and mate.rising_left > 0.0 and mate.buff_left > 0.0 and not player.down and player.buff_left > 0.0
	mate._recover(6.0)
	var before: float = mate.health
	mate.receive_damage(50.0)
	var warded: bool = is_equal_approx(before - mate.health, 50.0 * Teammate.ARMOUR * HealField.BUFF_WARD) and is_equal_approx(mate.strength(), plain_shot * HealField.BUFF_DAMAGE) and mate.name_tag.text.contains("GESTÄRKT")
	player.health = 100.0
	player.armor = 0.0
	# (Raised by the field, he is also unhurtable for the first seconds: that has run out.)
	player.ward_left = 0.0
	player.receive_damage(20.0)
	game.hud._process(0.05)
	warded = warded and is_equal_approx(100.0 - player.health, 20.0 * HealField.BUFF_WARD) and is_equal_approx(player._bonus(Survivor.WEAPONS.rifle, foe, false), plain_bonus * HealField.BUFF_DAMAGE) and game.hud.armor_label.text.contains("GESTÄRKT")
	# The strength wears off, and so does the field.
	player.buff_left = 0.01
	mate.buff_left = 0.01
	mate.set_physics_process(true)
	await frames(3)
	mate.set_physics_process(false)
	field.step(HealField.SECONDS + 1.0)
	expect(raised and warded and HealField.BUFF_WARD < 1.0 and HealField.BUFF_DAMAGE > 1.0 and player.buff_left == 0.0 and mate.buff_left <= 0.0 and not mate.name_tag.text.contains("GESTÄRKT") and field.fields.is_empty(), "Improved, the field raises whoever lies in it after %.1f s, from a distance; they get up strengthened for %.0f s (the HUD says so), and both wear off" % [HealField.RAISE_SECONDS, HealField.BUFF_SECONDS])
	foe.receive_hit(99999.0, Vector3.FORWARD)
	field.set_physics_process(true)

## The plain infected of the second mission: many of them wear what the Hive's people wore -
## a few at the villa and the station, most of them in the facility. The farm knows none.
func _hive_staff(game: Node3D) -> void:
	var hive: HiveDirector = game.hive
	var staff_above: Array = HiveDirector.STAFF.above[0]
	var staff_below: Array = HiveDirector.STAFF.below[0]
	# Every look named is a body of its own, built like the plain ones.
	var known := true
	var plain: Dictionary = InfectedVisual.KINDS.normalzombie
	for look in staff_above + staff_below:
		var build: Dictionary = InfectedVisual.KINDS.get(str(look), {})
		# (The soldier also comes on the farm, as a rare look: mission 1.)
		known = known and not build.is_empty() and str(build.set) == "zombie" and int(build.get("mission", 1)) == (1 if look == "zombie_soldier" else 2) and (build.moves as Dictionary).hash() == (plain.moves as Dictionary).hash() and absf(float(build.height) - 1.76) < 0.09 and not (Infected.TYPES.mauler.visuals as Array).has(look)
	var late := 0
	for kind in InfectedVisual.KINDS:
		if int((InfectedVisual.KINDS[kind] as Dictionary).get("mission", 1)) == 2:
			late += 1
	expect(known and late == 10 and staff_below.size() == 11 and staff_above.size() == 4 and staff_below.has("hive_scientist") and staff_below.has("hive_lab") and staff_below.has("hive_nurse") and not staff_above.has("hive_scientist") and float(HiveDirector.STAFF.above[1]) < 0.5 and float(HiveDirector.STAFF.below[1]) > 0.5 and float(HiveDirector.STAFF.below[1]) < 1.0, "The Hive's staff: eleven looks for the plain infected of the second mission (ten its own), built like the plain ones, prepared when a night there begins")
	# How often the director hands them out, stage by stage; the special kinds keep their looks.
	var stage_before: String = hive.stage
	var shares := {}
	var strays := 0
	var specials := 0
	for stage in ["landing", "villa", "station", "hold", "terminal", "lockdown", "labs", "hall"]:
		hive.stage = stage
		var facility: bool = HiveDirector.ORDER.find(stage) >= HiveDirector.ORDER.find("terminal")
		var worn := 0
		for i in range(1000):
			var look: String = hive.look_for("mauler")
			if look != "":
				worn += 1
				if not (staff_below if facility else staff_above).has(look):
					strays += 1
		shares[stage] = worn / 1000.0
		for kind in ["striker", "ripper", "leech", "charger", "healer", "crusher", "stalker", "cru_assault"]:
			if hive.look_for(kind) != "":
				specials += 1
	var seldom := true
	var mostly := true
	for stage in shares:
		if HiveDirector.ORDER.find(stage) >= HiveDirector.ORDER.find("terminal"):
			mostly = mostly and absf(float(shares[stage]) - float(HiveDirector.STAFF.below[1])) < 0.1
		else:
			seldom = seldom and absf(float(shares[stage]) - float(HiveDirector.STAFF.above[1])) < 0.1
	expect(seldom and mostly and strays == 0 and specials == 0, "At the villa and the station now and then one of the plain infected is a guard, a worker or a civilian (%.0f %%); in the facility most are its staff (%.0f %%); the special kinds keep their looks" % [float(shares.villa) * 100.0, float(shares.labs) * 100.0])
	# What the director spawns in the facility: Maulers in every number, in the staff's clothes.
	_wipe_all(game)
	await wait(0.5)
	hive.stage = "labs"
	game.wave = 8
	var seen := {}
	var maulers := true
	var woman := true
	for i in range(40):
		var one: Infected = hive._spawn("mauler", Vector3(0, 0.05, 30.0 + i * 0.1))
		one.set_physics_process(false)
		seen[one.model.kind] = int(seen.get(one.model.kind, 0)) + 1
		maulers = maulers and one.kind == "mauler" and one.spec == Infected.TYPES.mauler and is_equal_approx(one.max_health, 95.0 + 7.0 * 7.0) and one.model.skeleton.get_bone_count() >= 22 and not one.alert
		if Infected.FEMALE_LOOKS.has(one.model.kind):
			woman = woman and str(one.voices.death) == "death_female"
		else:
			woman = woman and str(one.voices.death) == "death"
		_take_off(game, one)
	var in_staff := 0
	for look in seen:
		if staff_below.has(look):
			in_staff += int(seen[look])
	# One of them falls like any Mauler.
	var fallen: Infected = hive._spawn("mauler", Vector3(0, 0.05, 30.0))
	var tries := 0
	while not staff_below.has(fallen.model.kind) and tries < 40:
		_take_off(game, fallen)
		fallen = hive._spawn("mauler", Vector3(0, 0.05, 30.0))
		tries += 1
	fallen.set_physics_process(false)
	await frames(3)
	var kills_then: int = game.kills
	fallen.receive_hit(9999.0, Vector3.FORWARD, true)
	await frames(3)
	var lies: bool = staff_below.has(fallen.model.kind) and fallen.dead and game.kills == kills_then + 1 and fallen.model.dying and fallen.model.player.current_animation.begins_with("death")
	hive.stage = stage_before
	expect(maulers and woman and in_staff >= 16 and seen.size() >= 5 and lies, "In the facility the director's plain infected are Maulers in every number, %d of 40 in the clothes of the staff (%d looks seen); the woman of the laboratory has a woman's voice, and one of them falls like any other" % [in_staff, seen.size()])
	# On the farm nothing changes: a Mauler there wears one of the five looks it always had
	# (or, now and then, the soldier's: see _figures).
	var old: Array = (Infected.TYPES.mauler.visuals as Array) + (Infected.TYPES.mauler.rare as Dictionary).keys()
	var farm := true
	for i in range(40):
		var one: Infected = game.spawn_enemy("mauler")
		one.set_physics_process(false)
		farm = farm and old.has(one.model.kind)
		_take_off(game, one)
	expect(farm and Infected.TYPES.mauler.visuals == ["mauler_hazmat", "mauler_female", "normalzombie", "normalzombie2", "zombiehelm"] and old.size() == 7, "On the farm the plain infected look as they always did, and now and then like a soldier or the Weed infected")
	_wipe_all(game)
	await wait(0.5)

## Takes an enemy off the field without a death: nothing bursts, nobody is paid.
func _take_off(game: Node3D, enemy: Infected) -> void:
	enemy._retire()
	enemy.queue_free()
	game.alive_count = maxi(0, game.alive_count - 1)

## The Crusher's shell: once the giant has been hurt it comes by the clock - a warning, the
## shell, a pause - cuts whatever strikes it to a quarter, lets nothing hold it up, makes
## it faster, lies over its body for everybody to see, and answers a hit with a dull knock.
func _crusher_shell(game: Node3D) -> void:
	var player: Survivor = game.player
	var sounds: FieldAudio = game.sounds
	_wipe_all(game)
	await wait(0.6)
	face(game, Vector3(0, 0.05, 22.0), PI)
	player.health = 100.0
	player.equip_weapon("rifle", true)
	var built := true
	for kind in ["crusher_shell_tell", "crusher_shell_on", "crusher_shell_off", "hit_shell"]:
		built = built and bool(sounds.recorded.get(kind, false))
	var round_now: int = game.wave
	game.wave = game.ROUNDS.size()
	var giant: Infected = game.spawn_enemy("crusher")
	giant.set_physics_process(false)
	giant.position = Vector3(0, 0.05, 33.0)
	var body: InfectedVisual = giant.model
	# Unhurt it has no shell, and its clock stands.
	giant._harden(30.0)
	var waits: bool = giant.shell == "" and not giant.shell_armed and not giant.hardened()
	# Hurt, it warns - and is still as open as ever for that second.
	giant.receive_hit(giant.max_health * (Infected.SHELL_FIRST + 0.02), Vector3.BACK)
	giant._harden(0.01)
	var armed: bool = giant.shell_armed and giant.shell == ""
	giant._harden(2.0)
	var warns: bool = giant.shell == "tell" and not giant.hardened() and body.shell_state == "tell"
	var health: float = giant.health
	giant.receive_hit(100.0, Vector3.BACK)
	var open: bool = is_equal_approx(giant.health, health - 100.0)
	for i in range(6):
		body.animate(0.1, 0.0)
	var creeps: bool = body.shell > 0.02 and body.shell < 0.7 and body.mesh_instance.material_overlay == body.shell_skin
	# Then it is shut: a quarter of a bullet gets through, a quarter of the fire, and neither
	# a blow nor a flashbang holds it up.
	giant._harden(Infected.SHELL_TELL + 0.01)
	var shut: bool = giant.hardened() and is_equal_approx(giant.shell_left, Infected.SHELL_SECONDS)
	health = giant.health
	giant.receive_hit(100.0, Vector3.BACK)
	var bullet: bool = is_equal_approx(giant.health, health - 100.0 * Infected.SHELL_SHARE)
	# (A Medic's gas adds nothing to the shell; without the shell it counts as ever.)
	health = giant.health
	giant.warded = 5.0
	giant.receive_hit(100.0, Vector3.BACK)
	bullet = bullet and is_equal_approx(giant.health, health - 100.0 * Infected.SHELL_SHARE)
	giant.warded = 0.0
	health = giant.health
	giant.ignite(1.0)
	giant._burn(Infected.BURN_TICK)
	var fire: bool = is_equal_approx(giant.health, health - Infected.BURN_DPS * Infected.BURN_TICK * Infected.SHELL_SHARE)
	giant.burn_left = 0.0
	giant.cue("burn", [false])
	giant.held_left = 0.0
	giant.stun(4.0)
	giant.shove(Vector3.BACK, 5.0, 1.0, 0.0)
	var unmoved: bool = giant.held_left <= 0.0
	for i in range(4):
		body.animate(0.1, 0.0)
	var eye: MeshInstance3D = body.eyes.get_child(0) as MeshInstance3D
	var shows: bool = body.shell > 0.95 and body.mesh_instance.material_overlay == body.shell_skin and body.shell_lamp.visible and body.shell_lamp.light_energy > 0.9 and eye.material_override == InfectedVisual.shell_eye
	# A Medic's sheen waits under it.
	body.set_buffed(true)
	var over_sheen: bool = body.mesh_instance.material_overlay == body.shell_skin
	# The shooter hears and sees that his bullet is wasted; the bar of the boss says why.
	player.camera.look_at(giant.global_position + Vector3(0, 1.2, 0))
	await frames(4)
	var dings: int = int(sounds.answers.ding) + int(sounds.answers.ding_head)
	var dulls: int = sounds.dulls
	health = giant.health
	sounds.hit_heard = -10.0
	player.shot_cooldown = 0.0
	player.shoot()
	var shot_shut: float = health - giant.health
	var dull: bool = sounds.dulls == dulls + 1 and int(sounds.answers.ding) + int(sounds.answers.ding_head) == dings and game.hud.hit_is_dull and shot_shut > 0.0
	await frames(3)
	var named: bool = (game.hud.boss_box.get_child(0) as Label).text.ends_with("GEHÄRTET")
	# It opens again, and the next shell is a pause away.
	giant._harden(Infected.SHELL_SECONDS + 0.01)
	var opens: bool = giant.shell == "" and not giant.hardened() and giant.shell_left >= Infected.SHELL_PAUSE.x - Infected.SHELL_TELL - 0.01 and giant.shell_left <= Infected.SHELL_PAUSE.y - Infected.SHELL_TELL
	for i in range(8):
		body.animate(0.1, 0.0)
	var bare: bool = body.shell <= 0.01 and body.mesh_instance.material_overlay == InfectedVisual.sheen and not body.shell_lamp.visible and eye.material_override == InfectedVisual.buff_eye
	body.set_buffed(false)
	bare = bare and body.mesh_instance.material_overlay == null and eye.material_override == InfectedVisual.eye_materials["crusher"]
	await wait(0.2)
	health = giant.health
	sounds.hit_heard = -10.0
	player.shot_cooldown = 0.0
	player.shoot()
	var shot_open: float = health - giant.health
	var rings: bool = sounds.dulls == dulls + 1 and int(sounds.answers.ding) + int(sounds.answers.ding_head) == dings + 1 and not game.hud.hit_is_dull and is_equal_approx(shot_shut, shot_open * Infected.SHELL_SHARE)
	expect(built and waits and armed and warns and open and creeps and shut and opens, "The Crusher's shell comes by the clock once it has lost a tenth of its health: a second of warning in which it is still open, %.0f seconds shut, %.0f to %.0f open" % [Infected.SHELL_SECONDS, Infected.SHELL_PAUSE.x, Infected.SHELL_PAUSE.y])
	expect(bullet and fire and unmoved, "Behind its shell a quarter of everything gets through - bullets and fire alike, no less under a Medic's gas - and neither a blow nor a flashbang holds it up")
	expect(shows and over_sheen and bare, "The shell shows: amber plates over the whole body, eyes of the same colour and a light around it - over a Medic's sheen, and gone when it opens")
	expect(dull and named and rings, "A bullet on the shell is answered with a dull knock and a mark of its own, and the boss's bar says GEHÄRTET; on the open Crusher it dings again (%.1f against %.1f)" % [shot_shut, shot_open])
	# It is faster behind its shell. (Near enough that it does not hurry: see HURRY_FROM.)
	face(game, Vector3(0, 0.05, 19.0), PI)
	giant.special_cooldown = 99.0
	giant.set_shell("")
	giant.set_physics_process(true)
	await wait(0.8)
	var slow: float = Vector2(giant.velocity.x, giant.velocity.z).length()
	giant.set_shell("on")
	await wait(0.5)
	var fast: float = Vector2(giant.velocity.x, giant.velocity.z).length()
	giant.set_physics_process(false)
	# The test room shuts and opens it at a click.
	game.sandbox.crusher_state("shell", false)
	var room_open: bool = not giant.hardened() and not game.sandbox.crusher_shows("shell")
	game.sandbox.crusher_state("shell", true)
	expect(slow > 1.0 and fast > slow * 1.15 and fast < slow * 1.25 and room_open and giant.hardened() and game.sandbox.crusher_shows("shell"), "Behind its shell the Crusher walks a fifth faster (%.2f against %.2f m/s), and the test room shuts and opens the shell at a click" % [fast, slow])
	_take_off(game, giant)
	game.boss = null
	# How much longer it lasts under steady fire: half as long again at the most, never twice.
	var lasts: Array = []
	for dps in [110.0, 240.0]:
		for shelled in [false, true]:
			var sum := 0.0
			for run in range(6):
				var dummy: Infected = game.spawn_enemy("crusher")
				dummy.set_physics_process(false)
				dummy.position = Vector3(0, 0.05, 36.0)
				var seconds := 0.0
				# (Down to its last breath, not beyond: no cloud, no points.)
				while dummy.health > 30.0 and seconds < 200.0:
					seconds += 0.05
					if shelled:
						dummy._harden(0.05)
					dummy.receive_hit(float(dps) * 0.05, Vector3.BACK)
				sum += seconds
				_take_off(game, dummy)
			lasts.append(sum / 6.0)
	await wait(0.3)
	_wipe_all(game)
	game.fx.clear()
	game.boss = null
	game.wave = round_now
	var slower: float = float(lasts[1]) / float(lasts[0])
	var slower_fast: float = float(lasts[3]) / float(lasts[2])
	expect(slower > 1.2 and slower < 1.6 and slower_fast > 1.15 and slower_fast < 1.6, "Under steady fire a grown Crusher lasts %.1f s in place of %.1f (%.2f times as long), under heavy fire %.1f in place of %.1f (%.2f): longer, not twice as long" % [lasts[1], lasts[0], slower, lasts[3], lasts[2], slower_fast])

## The Crusher's guard: shot in the head, it raises a forearm before its face, and a shot
## at the head is one at the body as long as it is there. It takes the arm down to strike
## and after a few seconds, and leaves the head open for a while.
func _crusher_guard(game: Node3D) -> void:
	var player: Survivor = game.player
	var sounds: FieldAudio = game.sounds
	_wipe_all(game)
	await wait(0.6)
	face(game, Vector3(0, 0.05, 22.0), PI)
	player.health = 100.0
	player.equip_weapon("rifle", true)
	var giant: Infected = game.spawn_enemy("crusher")
	giant.position = Vector3(0, 0.05, 27.0)
	giant.special_cooldown = 99.0
	giant.cooldown = 99.0
	var body: InfectedVisual = giant.model
	await frames(6)
	giant.set_physics_process(false)
	# One shot in the head is one in the head; the second brings the arm up.
	player.camera.look_at(giant.head_box.global_position)
	await frames(6)
	var heads: int = int(sounds.answers.ding_head)
	var health: float = giant.health
	sounds.hit_heard = -10.0
	player.shot_cooldown = 0.0
	player.shoot()
	var head_shot: float = health - giant.health
	giant._ward(0.1)
	var open: bool = int(sounds.answers.ding_head) == heads + 1 and giant.head_hits == 1 and not giant.guard
	giant.receive_hit(10.0, Vector3.BACK, true)
	giant._ward(0.1)
	var raised: bool = giant.guard and body.guard_on and not giant.guarding()
	for i in range(10):
		body.animate(0.05, 0.0)
	# The forearm really lies before the eyes.
	var arm: Dictionary = body.rig.arms[InfectedVisual.GUARD_ARM]
	var skeleton: Skeleton3D = body.skeleton
	var elbow: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(arm.fore.index).origin
	var wrist: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(arm.hand.index).origin
	var offsets: Array = InfectedVisual.eye_offsets["crusher"]
	var eyes: Vector3 = skeleton.global_transform * (skeleton.get_bone_global_pose(body.rig.head.index) * (((offsets[0] as Vector3) + (offsets[1] as Vector3)) * 0.5))
	var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(eyes, elbow, wrist)
	var before: float = (nearest - eyes).dot(giant.facing())
	var covered: bool = giant.guarding() and body.guard > 0.95 and nearest.distance_to(eyes) < 0.32 and before > 0.03 and nearest.distance_to(elbow) > 0.1 and nearest.distance_to(wrist) > 0.1
	# It moves like muscle: the arm overshoots a little, a blow on it jolts it, and it trembles.
	var peak := 0.0
	var spare: InfectedVisual = body
	spare.guard = 0.0
	spare.guard_speed = 0.0
	for i in range(30):
		spare.animate(0.02, 0.0)
		peak = maxf(peak, spare.guard)
	spare.hit(1.0, 0.5)
	var jolted: bool = spare.guard_jolt > 0.5
	for i in range(20):
		spare.animate(0.05, 0.0)
	expect(peak > 1.01 and peak < 1.15 and jolted and spare.guard_jolt < 0.01 and absf(spare.guard - 1.0) < 0.05, "The guard comes up like muscle, not like a hinge: past its mark a little (%.2f) and back, jolted by a blow on it" % peak)
	expect(open and raised and covered, "Shot twice in the head within a moment, the Crusher raises a forearm before its face: it lies %.2f m before its eyes, which are behind the middle of it" % before)
	# Behind it a shot at the head is one at the body - whoever says otherwise.
	heads = int(sounds.answers.ding_head)
	var plain: int = int(sounds.answers.ding)
	health = giant.health
	sounds.hit_heard = -10.0
	player.shot_cooldown = 0.0
	player.shoot()
	var guarded_shot: float = health - giant.health
	giant.receive_hit(10.0, Vector3.BACK, true)
	expect(int(sounds.answers.ding_head) == heads and int(sounds.answers.ding) == plain + 1 and not game.hud.hit_is_head and guarded_shot > 0.0 and guarded_shot < head_shot - 1.0 and giant.head_hits == 0 and not giant.head_struck(true, giant.head_box.global_position), "Behind the forearm a shot at the head is one at the body: %.1f in place of %.1f, the plain ding and no mark of a headshot" % [guarded_shot, head_shot])
	# To strike it takes the arm down, and the head is open for that blow.
	body.attack(1.15, 0.5, "slam")
	for i in range(8):
		body.animate(0.05, 0.0)
	var strikes: bool = giant.guard and body.guard < 0.4 and not giant.guarding() and giant.head_struck(true, giant.head_box.global_position)
	for i in range(20):
		body.animate(0.05, 0.0)
	strikes = strikes and giant.guarding()
	# After a few seconds it comes down, and stays down for a while whatever strikes the head.
	giant._ward(Infected.GUARD_SECONDS.y + 0.1)
	var down: bool = not giant.guard and not body.guard_on and giant.guard_rest >= Infected.GUARD_REST.x
	giant.receive_hit(10.0, Vector3.BACK, true)
	giant.receive_hit(10.0, Vector3.BACK, true)
	giant._ward(0.1)
	var rests: bool = not giant.guard and giant.head_hits == 2
	giant._ward(Infected.GUARD_REST.y)
	var forgets: bool = not giant.guard and giant.head_hits == 0
	# Now and then it raises it by itself.
	giant._ward(Infected.GUARD_IDLE.y)
	expect(strikes and down and rests and forgets and giant.guard, "It takes the arm down to strike - the head is open for that blow - and after %.0f to %.1f seconds; then the head stays open for %.0f at the least, and now and then the arm goes up by itself" % [Infected.GUARD_SECONDS.x, Infected.GUARD_SECONDS.y, Infected.GUARD_REST.x])
	# The test room raises and drops it at a click, and it goes with the shell.
	game.sandbox.crusher_state("guard", false)
	var dropped: bool = not giant.guard and not game.sandbox.crusher_shows("guard")
	game.sandbox.crusher_state("guard", true)
	game.sandbox.crusher_state("shell", true)
	for i in range(12):
		body.animate(0.05, 0.0)
	expect(dropped and giant.guarding() and giant.hardened() and game.sandbox.crusher_shows("guard") and body.shell > 0.95 and body.guard > 0.95, "The test room raises and drops the arm at a click, and the Crusher can be behind its shell and its arm at once")
	_take_off(game, giant)
	game.boss = null
	await wait(0.2)

## The Crusher's toughness: what it bears (BULK_*) and its level. Its time to kill is worked
## out as crusher_ttk does it - the game's own shots, then a fight at the weapon's pace with
## shell and guard by their clocks - with the dice fixed, for a few weapons of every class,
## plain and as good as they get: none of them tears it apart in seconds, none needs for ever,
## and ALBTRAUM makes it last longer against each of them.
func _crusher_toughness(game: Node3D) -> void:
	var player: Survivor = game.player
	var skills: Skills = game.skills
	_wipe_all(game)
	await wait(0.5)
	face(game, Vector3(0, 0.05, 22.0), PI)
	player.health = 100000.0
	var kept_inventory: Dictionary = player.inventory.duplicate(true)
	var kept_weapon: String = player.current_weapon
	var kept_tree: String = skills.chosen
	var kept_ranks: Dictionary = skills.ranks.duplicate()
	var kept_rules: Dictionary = game.rules
	var kept_brood: bool = game.brood_on
	var round_now: int = game.wave
	seed(4711)
	game.wave = game.ROUNDS.size()
	game.brood_on = true
	game.rules = Profile.DIFFICULTIES.normal
	var giant: Infected = game.spawn_enemy("crusher")
	giant.position = Vector3(0, 0.05, 34.0)
	await frames(6)
	giant.set_physics_process(false)
	# One huge hit takes BULK_HIT of it; a hail takes the full rate, then a share of the rest.
	var base: float = giant.max_health
	giant.receive_hit(2000.0, Vector3.BACK)
	var one_hit: float = base - giant.health
	giant.health = base
	giant.bulk = 0.0
	for i in range(30):
		giant.receive_hit(30.0, Vector3.BACK)
	var hail: float = base - giant.health
	var room: float = base * Infected.BULK_RATE * Infected.BULK_TIME
	var bears: bool = is_equal_approx(one_hit, base * Infected.BULK_HIT) and is_equal_approx(hail, room + (900.0 - room) * Infected.BULK_SHARE)
	giant.bulk = 50.0
	giant.breathe(Infected.BULK_TIME)
	bears = bears and is_equal_approx(giant.bulk, 50.0 / exp(1.0))
	# The level: NORMAL keeps its 2400, ALBTRAUM makes it so much tougher as the horde.
	game.rules = Profile.DIFFICULTIES.nightmare
	var hard_one: Infected = game.spawn_enemy("crusher")
	var ladder: float = float(Profile.DIFFICULTIES.nightmare.brood) / float(Profile.DIFFICULTIES.normal.brood)
	var laddered: bool = is_equal_approx(base, float(Infected.TYPES.crusher.health)) and is_equal_approx(hard_one.max_health, base * ladder) and is_equal_approx(hard_one.toughened, ladder)
	_take_off(game, hard_one)
	game.rules = Profile.DIFFICULTIES.normal
	expect(bears and laddered, "The Crusher bears %.0f of one huge hit and %.0f of a hail of 900, and ALBTRAUM makes it %.2f times as tough as NORMAL (%.0f)" % [one_hit, hail, ladder, base * ladder])
	# Weapon by weapon: [weapon, as good as it gets, NORMAL from, to].
	var bands := [["pistol", false, 18.0, 45.0], ["rifle", false, 10.0, 30.0], ["fifty", false, 8.0, 25.0], ["launcher", false, 10.0, 32.0],
		["nitro", true, 5.0, 16.0], ["minigun", true, 5.0, 14.0], ["rifle", true, 5.0, 16.0], ["revolver", true, 6.0, 20.0]]
	var fair := true
	var harder := true
	var notes: Array = []
	for band in bands:
		var id := str(band[0])
		_crusher_arm(game, id, bool(band[1]), "breacher" if Skills.heavy_gear(id) else "hunter")
		var pull: Dictionary = await _crusher_pull(game, giant, id)
		game.rules = Profile.DIFFICULTIES.normal
		var plain := _crusher_fight(game, giant, id, pull, false, base, 4)
		game.rules = Profile.DIFFICULTIES.nightmare
		var worst := _crusher_fight(game, giant, id, pull, false, base * ladder, 4)
		game.rules = Profile.DIFFICULTIES.normal
		fair = fair and plain >= float(band[2]) and plain <= float(band[3])
		harder = harder and worst >= plain * 1.2 and worst >= 9.0
		notes.append("%s%s %.0f/%.0f s" % [id, "+" if bool(band[1]) else "", plain, worst])
	expect(fair and harder, "No weapon tears a grown Crusher apart in seconds, none needs for ever, and ALBTRAUM makes it last longer against each (NORMAL / ALBTRAUM): %s" % ", ".join(PackedStringArray(notes)))
	_take_off(game, giant)
	game.boss = null
	skills.chosen = kept_tree
	skills.ranks = kept_ranks
	player.inventory = kept_inventory
	player.current_weapon = ""
	player.equip_weapon(kept_weapon, true)
	game.rules = kept_rules
	game.brood_on = kept_brood
	game.wave = round_now
	player.health = 100.0
	randomize()
	await wait(0.2)

## The Crusher's head: a real ray at its visible head - the eyes, the forehead and cap above
## them, a little beside - strikes its head zone in every pose (walking, guarding, leaping,
## striking, roaring, stooping); a real shot at its forehead pays more than one at its body
## while the arm is down, and strikes the forearm (as much as the body, a mark of its own)
## while it is up.
func _crusher_head_zone(game: Node3D) -> void:
	var player: Survivor = game.player
	_wipe_all(game)
	await wait(0.5)
	face(game, Vector3(0, 0.05, 22.0), PI)
	player.health = 100.0
	player.equip_weapon("rifle", true)
	var round_now: int = game.wave
	game.wave = game.ROUNDS.size()
	var giant: Infected = game.spawn_enemy("crusher")
	game.wave = round_now
	giant.position = Vector3(0, 0.05, 28.0)
	await frames(4)
	giant.set_physics_process(false)
	giant.model.rotation.y = 0.0
	var struck := true
	var paid := true
	var notes: Array = []
	for pose in ["walk", "guard", "leap", "slam", "roar", "stoop"]:
		_crusher_pose(giant, str(pose))
		await get_tree().physics_frame
		await get_tree().physics_frame
		var eyes := _crusher_eyes(giant)
		var misses := 0
		for aim in [Vector3(0, 0.3, 0), Vector3(0, 0.15, 0), Vector3.ZERO, Vector3(0, -0.08, 0), Vector3(0.15, 0.1, 0), Vector3(-0.15, 0.1, 0)]:
			if _crusher_ray(game, player.camera.global_position, eyes + aim) != "head":
				misses += 1
		struck = struck and misses == 0
		giant.health = giant.max_health
		giant.bulk = 0.0
		player.camera.look_at(eyes + Vector3(0, 0.2, 0))
		player.shot_cooldown = 0.0
		player.reload_left = 0.0
		player.ammo = 30
		player.shoot()
		var took: float = giant.max_health - giant.health
		if pose == "guard":
			paid = paid and giant.guarding() and is_equal_approx(took, 28.0) and game.hud.hit_is_blocked and not game.hud.hit_is_head
		else:
			paid = paid and took > 28.0 * 2.0 and game.hud.hit_is_head
		notes.append("%s %.0f" % [pose, took])
	_crusher_pose(giant, "walk")
	expect(struck, "A ray at the Crusher's visible head - its eyes, its forehead and cap, a little beside - strikes its head in every pose: walking, guarding, leaping, striking, roaring, stooping")
	expect(paid, "A shot at its forehead pays: %s against 28 at the body; behind the raised arm it strikes the forearm, with a mark of its own" % ", ".join(PackedStringArray(notes)))
	_take_off(game, giant)
	game.boss = null
	await wait(0.2)

## The second exploding infected: a Charger in another body, with a burst of its own -
## low, wide, the colour of blood orange, and a puddle that lies there for a while.
func _second_exploder(game: Node3D) -> void:
	var player: Survivor = game.player
	var fx: CombatEffects = game.fx
	_wipe_all(game)
	await wait(0.6)
	fx.clear()
	game.wave = 3
	# Roughly every second Charger wears the new body, and it is a Charger in every number.
	var worn := {}
	var same := true
	for i in range(24):
		var one: Infected = game.spawn_enemy("charger")
		one.set_physics_process(false)
		worn[one.model.kind] = int(worn.get(one.model.kind, 0)) + 1
		same = same and one.kind == "charger" and one.spec == Infected.TYPES.charger and is_equal_approx(one.max_health, 85.0 + 4.0 * 2.0) and str(one.voices.voice) == "charger_roar" and one.bursts_wet() == (one.model.kind == "boomer2")
		_take_off(game, one)
	await frames(2)
	var boomer: Infected = game.spawn_enemy("charger", "boomer2")
	boomer.set_physics_process(false)
	boomer.position = Vector3(0, 0.05, 30.0)
	var body: InfectedVisual = boomer.model
	var library: AnimationLibrary = InfectedVisual.libraries["boomer2"]
	var rigged: bool = body.kind == "boomer2" and body.skeleton.get_bone_count() == 22 and library.has_animation("run") and library.has_animation("shamble") and library.has_animation("stumble") and library.has_animation("scream") and body.eyes != null
	body.swell = 1.0
	body.animate(0.05, 0.0)
	var swells: bool = body.holder.scale.x > body.model_scale * 1.1
	body.swell = 0.0
	expect(Infected.TYPES.charger.visuals == ["charger", "boomer2"] and worn.size() == 2 and int(worn.get("boomer2", 0)) >= 3 and int(worn.get("charger", 0)) >= 3 and same and rigged and swells and boomer.bursts_wet() and (game.sounds.clips.boomer_burst as Array).size() == 3 and bool(game.sounds.recorded.boomer_burst), "The second exploding infected is a Charger in another body: about every second one wears it (%d of 24), with the same numbers, the same voice and the same swelling" % int(worn.get("boomer2", 0)))
	# Shot, it bursts like the Charger - and looks nothing like it.
	face(game, Vector3(0, 0.05, 18.0), PI)
	player.health = 100.0
	var bystander: Infected = game.spawn_enemy("mauler")
	bystander.set_physics_process(false)
	bystander.position = Vector3(1.4, 0.05, 30.0)
	await frames(3)
	boomer.receive_hit(9999.0, Vector3.BACK)
	var swollen: bool = boomer.dead and is_instance_valid(boomer) and fx.puddles.is_empty()
	await wait(0.5)
	var orange := 0
	var burnt := 0
	for mark in fx.decals:
		if is_instance_valid(mark) and (mark.modulate == CombatEffects.OOZE or mark.modulate == CombatEffects.OOZE_DARK):
			orange += 1
		elif is_instance_valid(mark) and mark.texture_albedo == fx.soft_texture:
			burnt += 1
	var pool: Decal = fx.puddles[0] if fx.puddles.size() == 1 else null
	var lies: bool = pool != null and pool.texture_albedo == fx.puddle_texture and pool.texture_emission == fx.puddle_texture and pool.emission_energy > 0.0 and Vector2(pool.global_position.x, pool.global_position.z).distance_to(Vector2(0, 30.0)) < 0.3 and absf(pool.global_position.y) < 0.3
	expect(swollen and not is_instance_valid(boomer) and bystander.health < bystander.max_health and player.health == 100.0 and orange >= 16 and burnt == 0 and lies and CombatEffects.OOZE.r > 0.6 and CombatEffects.OOZE.g > CombatEffects.BLOOD.g * 5.0 and CombatEffects.OOZE.g < 0.4, "Shot, it swells and bursts wet: it tears into those around it like the Charger, but leaves no burn - %d splashes the colour of blood orange and one puddle under it" % orange)
	# The puddle does nothing to whoever stands in it; it spreads, lies there and dries away.
	var grown := false
	if pool != null:
		face(game, pool.global_position + Vector3(0.3, 0.05, 0.3), PI)
		var first_size: float = pool.size.x
		await wait(1.7)
		grown = pool.size.x > first_size and is_equal_approx(pool.size.x, CombatEffects.PUDDLE_SIZE) and player.health == 100.0 and is_equal_approx(pool.modulate.a, 1.0)
		var life: Tween = pool.get_meta("life")
		life.custom_step(CombatEffects.PUDDLE_SECONDS + CombatEffects.PUDDLE_FADE * 0.5)
		grown = grown and pool.modulate.a < 0.75 and pool.modulate.a > 0.25 and pool.emission_energy < CombatEffects.PUDDLE_GLOW
		life.custom_step(CombatEffects.PUDDLE_FADE)
		await frames(3)
	expect(grown and fx.puddles.is_empty() and not is_instance_valid(pool) and CombatEffects.PUDDLE_SECONDS >= 8.0, "Its puddle spreads to %.1f m, harms nobody who stands in it, and dries away after a while" % CombatEffects.PUDDLE_SIZE)
	# The Charger itself bursts as it always did: fire, a burn on the floor, no puddle.
	face(game, Vector3(0, 0.05, 18.0), PI)
	var plain: Infected = game.spawn_enemy("charger", "charger")
	plain.set_physics_process(false)
	plain.position = Vector3(6.0, 0.05, 30.0)
	await frames(3)
	var marks_before: int = fx.decals.size()
	plain.receive_hit(9999.0, Vector3.BACK)
	await wait(0.5)
	var charred := 0
	for mark in fx.decals:
		if is_instance_valid(mark) and mark.texture_albedo == fx.soft_texture:
			charred += 1
	var as_ever: bool = not is_instance_valid(plain) and fx.puddles.is_empty() and charred == 1 and fx.decals.size() > marks_before
	# One that reaches a survivor goes off and hurts, in either body; nobody is credited.
	player.health = 100.0
	face(game, Vector3(0, 0.05, 22.0), PI)
	var runner: Infected = game.spawn_enemy("charger", "boomer2")
	runner.position = Vector3(0, 0.05, 24.0)
	var kills_then: int = game.kills
	game.hud.splatter_left = 0.0
	await wait(1.1)
	expect(as_ever and not is_instance_valid(runner) and player.health < 100.0 and game.kills == kills_then and game.hud.splatter_left > 0.0 and fx.puddles.size() == 1, "The Charger bursts as it always did, and the second one that reaches a survivor goes off and hurts like it")
	player.health = 100.0
	_wipe_all(game)
	await wait(0.5)
	fx.clear()

## What a shooter hears when his own bullet lands: a tick for flesh, a brighter one for a
## head, a fuller one on top for a kill - one answer per shot, and none for anybody else.
func _hit_answer(game: Node3D) -> void:
	game.profile.mission = 1
	game.profile.mode = "story"
	game.team_enabled = false
	game.start_run()
	game.set_process(false)
	game.mission.plain()
	var player: Survivor = game.player
	var sounds: FieldAudio = game.sounds
	var built := true
	var brief := true
	for kind in ["hit_body", "hit_head", "hit_kill"]:
		built = built and bool(sounds.recorded.get(kind, false)) and (sounds.clips[kind] as Array).size() >= 3 and float(FieldAudio.MIX[kind][0]) <= 0.0 and float(FieldAudio.MIX[kind][0]) >= -9.0 and float(FieldAudio.MIX[kind][1]) > 0.0
		for clip in sounds.clips[kind]:
			brief = brief and (clip as AudioStream).get_length() < 0.3
	expect(built and brief and (sounds.clips.hit_body as Array).size() == 4 and FieldAudio.HIT_FLOOR >= 0.03 and FieldAudio.HIT_FLOOR <= 0.09, "The answers to a hit are built: several takes each for flesh, a head and a kill, none longer than three tenths of a second")
	_wipe_all(game)
	await wait(0.5)
	face(game, Vector3(0, 0.05, 22.0), PI)
	player.health = 100.0
	player.equip_weapon("rifle", true)
	player.ammo = 30
	var target: Infected = game.spawn_enemy("mauler")
	target.set_physics_process(false)
	target.position = Vector3(0, 0.05, 25.0)
	target.max_health = 5000.0
	target.health = 5000.0
	await frames(3)
	# --- hit sounds of the player's own come first for the infected, and only for them
	var own_a := AudioStreamWAV.new()
	var own_b := AudioStreamWAV.new()
	sounds.own_asked = true
	sounds.own_hits = [own_a, own_b]
	sounds.hit_heard = -10.0
	sounds.confirm_hit(false, false, true)
	var own_first: AudioStream = _latest_stream(sounds)
	await wait(FieldAudio.HIT_FLOOR + 0.08)
	sounds.confirm_hit(true, false, true)
	var own_second: AudioStream = _latest_stream(sounds)
	await wait(FieldAudio.HIT_FLOOR + 0.08)
	sounds.confirm_hit(false, false, false)
	var soldier: AudioStream = _latest_stream(sounds)
	expect([own_a, own_b].has(own_first) and [own_a, own_b].has(own_second) and own_first != own_second and (sounds.clips[FieldAudio.DING] as Array).has(soldier), "Custom files answer infected hits without repeating; soldiers get the classic hitmarker over a quiet impact")
	# (From here on the game's own answers are meant: the player's are set aside.)
	sounds.own_hits.clear()
	sounds.hit_landed = -10.0
	sounds.hit_heard = -10.0
	sounds.kill_heard = -10.0
	await wait(0.2)
	# In the chest, and again in the same instant: one tick.
	var heard: Dictionary = sounds.answers.duplicate()
	player.camera.rotation.x = -0.2
	player.shot_cooldown = 0.0
	player.shoot()
	var in_flesh: bool = target.health < 5000.0 and int(sounds.answers.hit_body) == int(heard.hit_body) + 1 and int(sounds.answers.hit_head) == int(heard.hit_head) and int(sounds.answers.hit_kill) == int(heard.hit_kill)
	var playing := false
	for voice in sounds.voices:
		playing = playing or (voice.playing and (sounds.clips[FieldAudio.DING] as Array).has(voice.stream) and voice.bus == "SFX")
	player.shot_cooldown = 0.0
	player.shoot()
	var floored: bool = int(sounds.answers.hit_body) == int(heard.hit_body) + 1
	await wait(FieldAudio.HIT_FLOOR + 0.08)
	# In the head.
	player.camera.rotation.x = 0.0
	player.shot_cooldown = 0.0
	player.shoot()
	var in_head: bool = int(sounds.answers.hit_head) == int(heard.hit_head) + 1 and int(sounds.answers.hit_body) == int(heard.hit_body) + 1 and int(sounds.answers.hit_kill) == int(heard.hit_kill)
	expect(in_flesh and playing and floored and in_head, "A bullet that lands is answered at once and flat, in flesh with one tick and in a head with another; two in the same instant are one")
	# Somebody else's hit is his own business, and so is a blow or a blast.
	var ticks: int = int(sounds.answers.hit_body) + int(sounds.answers.hit_head)
	target.receive_hit(30.0, Vector3.FORWARD, true, game.net.remote if is_instance_valid(game.net.remote) else target)
	game.explode(target.global_position + Vector3(0, 0.5, 0), 3.0, 0.0, 40.0, "blast")
	game.hud.kill_feed("PARTNER · MAULER", 100, false, true)
	game.hud.kill_feed("MAULER", 100, false)
	var others: bool = int(sounds.answers.hit_body) + int(sounds.answers.hit_head) == ticks and int(sounds.answers.hit_kill) == int(heard.hit_kill)
	# The hit that kills.
	await wait(FieldAudio.HIT_FLOOR + 0.08)
	target.health = 1.0
	player.shot_cooldown = 0.0
	player.shoot()
	var felled: bool = target.dead and int(sounds.answers.hit_kill) == int(heard.hit_kill) + 1 and int(sounds.answers.hit_head) == int(heard.hit_head) + 2
	# A kill that a guest of a co-op match is told of: answered if his bullet has only just landed.
	await wait(FieldAudio.KILL_FLOOR + 0.05)
	sounds.confirm_kill()
	var told: bool = int(sounds.answers.hit_kill) == int(heard.hit_kill) + 2
	sounds.hit_landed -= FieldAudio.KILL_WINDOW + 0.1
	await wait(FieldAudio.KILL_FLOOR + 0.05)
	sounds.confirm_kill()
	expect(others and felled and told and int(sounds.answers.hit_kill) == int(heard.hit_kill) + 2, "Nobody hears another's hit, nor a blast; the hit that kills gets the fuller answer, and a guest gets it when the host reports his kill")
	# A blast of shot is one tick, however many pellets land; and a bullet that goes through
	# three and fells them all is one tick and one answer to the kills.
	await wait(0.6)
	player.unlock("shotgun")
	player.equip_weapon("shotgun", true)
	player.ammo = 6
	var sturdy: Infected = game.spawn_enemy("mauler")
	sturdy.set_physics_process(false)
	sturdy.position = Vector3(0, 0.05, 24.5)
	sturdy.max_health = 5000.0
	sturdy.health = 5000.0
	await frames(3)
	heard = sounds.answers.duplicate()
	player.camera.rotation.x = -0.2
	player.shot_cooldown = 0.0
	player.shoot()
	var pellets: bool = sturdy.health < 5000.0 - 2.5 * float(Survivor.WEAPONS.shotgun.damage) and int(sounds.answers.hit_body) == int(heard.hit_body) + 1 and int(sounds.answers.hit_head) == int(heard.hit_head) and int(sounds.answers.hit_kill) == int(heard.hit_kill)
	sturdy.receive_hit(99999.0, Vector3.FORWARD)
	await wait(0.6)
	player.unlock("sniper")
	player.equip_weapon("sniper", true)
	player.ammo = 5
	var row: Array = []
	for i in range(3):
		var one: Infected = game.spawn_enemy("mauler")
		one.set_physics_process(false)
		one.position = Vector3(0, 0.05, 24.3 + i * 0.9)
		one.health = 1.0
		row.append(one)
	await frames(3)
	heard = sounds.answers.duplicate()
	player.camera.rotation.x = -0.2
	player.shot_cooldown = 0.0
	player.shoot()
	var fallen := 0
	for one in row:
		if (one as Infected).dead:
			fallen += 1
	expect(pellets and fallen == 3 and int(sounds.answers.hit_body) + int(sounds.answers.hit_head) == int(heard.hit_body) + int(heard.hit_head) + 1 and int(sounds.answers.hit_kill) == int(heard.hit_kill) + 1, "A blast of shot is one tick, and one bullet through three that fells them all (%d) is one tick and one answer: nothing piles up" % fallen)
	player.camera.rotation.x = 0.0
	player.equip_weapon("rifle", true)
	_wipe_all(game)
	await wait(0.5)

## True if a voice is playing one of the takes of `kind` right now, dry, and at `pitch`.
func _sounding(sounds: FieldAudio, kind: String, pitch: float = 0.0) -> bool:
	for voice in sounds.voices:
		if voice.playing and (sounds.clips[kind] as Array).has(voice.stream) and voice.bus == "SFX" and (pitch <= 0.0 or absf(voice.pitch_scale / pitch - 1.0) < 0.006):
			return true
	return false

## The ding: a hit on an infected is answered with a bell that climbs from hit to hit while
## they follow each other quickly; a head rings twice and higher; the kill brings the chord
## the climb comes to rest on. Soldiers keep the fleshy answer, and the player's own files
## come before all of it.
func _ding_answer(game: Node3D) -> void:
	game.profile.mission = 1
	game.profile.mode = "story"
	game.team_enabled = false
	game.start_run()
	game.set_process(false)
	game.mission.plain()
	var player: Survivor = game.player
	var sounds: FieldAudio = game.sounds
	var ding: String = FieldAudio.DING
	var families := ["ding_classic", "ding_glas", "ding_messing", "ding_tink", "ding_spiel"]
	var built := true
	for family in families:
		for suffix in ["", "_head", "_kill"]:
			var kind: String = str(family) + str(suffix)
			var takes: Array = sounds.clips.get(kind, [])
			built = built and bool(sounds.recorded.get(kind, false)) and takes.size() == (4 if str(suffix) == "" else 3) and FieldAudio.MIX.has(kind) and float(FieldAudio.MIX[kind][0]) <= -3.0 and float(FieldAudio.MIX[kind][1]) <= 0.006
			for clip in takes:
				var seconds: float = (clip as AudioStream).get_length()
				built = built and seconds > 0.08 and seconds < (0.85 if str(suffix) == "_kill" else 0.6)
	var ladder: Array = FieldAudio.LADDER
	var top: int = ladder.size() - 1
	var rising: bool = ladder.size() >= 4 and ladder.size() <= 7 and float(ladder[0]) == 0.0 and float(ladder[top]) <= 7.0
	for i in range(1, ladder.size()):
		rising = rising and float(ladder[i]) > float(ladder[i - 1]) and float(ladder[i]) - float(ladder[i - 1]) <= 2.0
	expect(built and rising and ding == "ding_classic" and FieldAudio.LADDER_PAUSE >= 0.3 and FieldAudio.LADDER_PAUSE <= 1.5, "The classic hitmarker and four optional bell families have body, head and kill variants; the classic click is active and rapid hits climb in small steps")
	# Hit after hit on an infected: every ding a rung higher, and on the last rung it stays.
	_wipe_all(game)
	await wait(FieldAudio.LADDER_PAUSE + 0.4)
	face(game, Vector3(0, 0.05, 22.0), PI)
	player.health = 100.0
	player.equip_weapon("rifle", true)
	player.ammo = 30
	var target: Infected = game.spawn_enemy("mauler")
	target.set_physics_process(false)
	target.position = Vector3(0, 0.05, 25.0)
	target.max_health = 5000.0
	target.health = 5000.0
	var spare: Infected = game.spawn_enemy("mauler")
	spare.set_physics_process(false)
	spare.position = Vector3(0, 0.05, 26.6)
	spare.max_health = 5000.0
	spare.health = 5000.0
	await frames(3)
	var heard: Dictionary = sounds.answers.duplicate()
	var climbed := true
	player.camera.rotation.x = -0.2
	for i in range(ladder.size() + 2):
		player.shot_cooldown = 0.0
		player.shoot()
		var rung: int = mini(i, top)
		climbed = climbed and sounds.ladder_step == rung and is_equal_approx(sounds.rung(), pow(2.0, float(ladder[rung]) / 12.0)) and _sounding(sounds, ding, sounds.rung()) and sounds.dinged
		await wait(FieldAudio.HIT_FLOOR + 0.06)
	var counted: bool = int(sounds.answers.ding) == int(heard.ding) + ladder.size() + 2 and int(sounds.answers.hit_body) == int(heard.hit_body) + ladder.size() + 2 and int(sounds.answers.ding_head) == int(heard.ding_head) and int(sounds.answers.ding_kill) == int(heard.ding_kill) and not _sounding(sounds, "hit_body")
	# After a pause the next one starts at the bottom again.
	await wait(FieldAudio.LADDER_PAUSE + 0.2)
	player.shot_cooldown = 0.0
	player.shoot()
	var again: bool = sounds.ladder_step == 0 and _sounding(sounds, ding, 1.0)
	expect(climbed and counted and again and target.health < 5000.0 and is_equal_approx(sounds.rung(), 1.0), "A hit on an infected is answered with a ding, and hits that follow each other quickly climb the ladder rung by rung (%d rungs, %d semitones) and stay on the last; after a pause it starts at the bottom" % [ladder.size(), int(ladder[top])])
	# A head: the take for a head, a rung higher. Then the hit that kills: the lower bell on
	# the rung of the ding that killed - and the next hit starts at the bottom at once.
	await wait(FieldAudio.HIT_FLOOR + 0.06)
	player.camera.rotation.x = 0.0
	player.shot_cooldown = 0.0
	player.shoot()
	var head: bool = int(sounds.answers.ding_head) == int(heard.ding_head) + 1 and int(sounds.answers.hit_head) == int(heard.hit_head) + 1 and sounds.ladder_step == 1 and _sounding(sounds, ding + "_head", pow(2.0, float(ladder[1]) / 12.0))
	await wait(FieldAudio.HIT_FLOOR + 0.06)
	target.health = 1.0
	player.camera.rotation.x = -0.2
	player.shot_cooldown = 0.0
	player.shoot()
	var killing: float = pow(2.0, float(ladder[2]) / 12.0)
	var chord: bool = target.dead and int(sounds.answers.ding_kill) == int(heard.ding_kill) + 1 and int(sounds.answers.hit_kill) == int(heard.hit_kill) + 1 and _sounding(sounds, ding + "_kill", killing) and _sounding(sounds, ding, killing) and not _sounding(sounds, "hit_kill")
	await wait(FieldAudio.HIT_FLOOR + 0.06)
	player.shot_cooldown = 0.0
	player.shoot()
	var restarted: bool = spare.health < 5000.0 and sounds.ladder_step == 0 and is_equal_approx(sounds.rung(), 1.0)
	expect(head and chord and restarted, "A head rings with its own take, a rung higher; the hit that kills brings the lower bell on the rung of its ding, and the next hit starts at the bottom")
	# A soldier keeps the fleshy answer, for the hit and for the kill.
	_take_off(game, spare)
	await wait(FieldAudio.LADDER_PAUSE + 0.2)
	var soldier := game.spawn_enemy("cru_assault") as CruSoldier
	soldier.set_physics_process(false)
	soldier.position = Vector3(0, 0.05, 25.0)
	soldier.max_health = 5000.0
	soldier.health = 5000.0
	await frames(3)
	heard = sounds.answers.duplicate()
	player.shot_cooldown = 0.0
	player.shoot()
	var fleshy: bool = soldier.health < 5000.0 and int(sounds.answers.ding) == int(heard.ding) and int(sounds.answers.hit_body) == int(heard.hit_body) + 1 and _sounding(sounds, "hit_body") and not sounds.dinged
	await wait(FieldAudio.HIT_FLOOR + 0.06)
	soldier.health = 1.0
	player.shot_cooldown = 0.0
	player.shoot()
	fleshy = fleshy and soldier.dead and int(sounds.answers.ding_kill) == int(heard.ding_kill) and int(sounds.answers.ding) == int(heard.ding) and int(sounds.answers.hit_kill) == int(heard.hit_kill) + 1 and _sounding(sounds, "hit_kill")
	# Hit sounds of the player's own choosing come before the ding - and then the kill is
	# answered as it was before there were dings.
	await wait(FieldAudio.LADDER_PAUSE + 0.2)
	var own: AudioStream = (sounds.clips.click as Array)[0]
	sounds.own_hits = [own]
	var last: Infected = game.spawn_enemy("mauler")
	last.set_physics_process(false)
	last.position = Vector3(0, 0.05, 25.0)
	last.max_health = 5000.0
	last.health = 5000.0
	await frames(3)
	heard = sounds.answers.duplicate()
	player.shot_cooldown = 0.0
	player.shoot()
	var theirs := false
	for voice in sounds.voices:
		theirs = theirs or (voice.playing and voice.stream == own and voice.bus == "SFX")
	theirs = theirs and int(sounds.answers.ding) == int(heard.ding) and not sounds.dinged
	await wait(FieldAudio.HIT_FLOOR + 0.06)
	last.health = 1.0
	player.shot_cooldown = 0.0
	player.shoot()
	theirs = theirs and last.dead and int(sounds.answers.ding_kill) == int(heard.ding_kill) and int(sounds.answers.hit_kill) == int(heard.hit_kill) + 1 and _sounding(sounds, "hit_kill")
	sounds.own_hits = []
	expect(fleshy and theirs, "A soldier keeps the fleshy answer for the hit and for the kill; and where the player has hit sounds of his own, they come before the ding")
	player.camera.rotation.x = 0.0
	_wipe_all(game)
	await wait(0.5)

## How much the infected take: a ladder over the difficulties. What was tried as the
## difficulty "Zombie-Test" is NORMAL's own now, the easier level asks less, each harder
## one clearly more; and "Zombie-Test" itself is gone from the menu.
func _toughness(game: Node3D) -> void:
	var order: Array = Profile.ORDER
	var climbs: bool = order == ["easy", "normal", "hard", "nightmare"] and Profile.DIFFICULTIES.size() == order.size()
	var before := 1.0
	var steps := ""
	for level in order:
		var brood: float = float((Profile.DIFFICULTIES[level] as Dictionary).get("brood", 0.0))
		# Every step is felt (a quarter of the old health and more), and the hardest is no slog.
		climbs = climbs and brood >= before + 0.25 and brood <= 3.0
		before = brood
		steps += " %.1f" % brood
	expect(climbs and is_equal_approx(float(Profile.DIFFICULTIES.normal.brood), 1.8) and float(Profile.DIFFICULTIES.easy.brood) >= 1.25, "The toughness of the infected is a ladder over the difficulties (%s ): NORMAL has what Zombie-Test had, the easier level asks less, each harder one clearly more" % steps)
	# "Zombie-Test" is gone from the menu; a profile that still has it selected comes up on
	# NORMAL, and the lists of its best runs stay in the file as they were.
	var book := Profile.new()
	book.stored = false
	var labels := ""
	var round_trip := true
	for i in range(order.size()):
		labels += str(book.rules().label) + " "
		round_trip = round_trip and order.has(book.difficulty)
		book.next_difficulty()
	var old := Profile.new()
	old.stored = false
	var its_runs := [{"score": 900.0, "round": 3.0, "seconds": 300.0, "victory": false, "kills": 40.0}]
	var saved := {"difficulty": "zombie_test", "mission": 2.0, "mode": "endless", "totals": {"kills": 12.0},
		"runs": {"zombie_test": its_runs, "villa_zombie_test": its_runs, "endless_zombie_test": its_runs, "normal": [{"score": 500.0, "round": 2.0, "seconds": 200.0, "victory": false, "kills": 20.0}], "nonsense": [1.0]}}
	old.read(saved)
	var came_up: bool = old.difficulty == "normal" and str(old.rules().label) == "NORMAL" and old.mission == 2 and old.mode == "endless" and int(old.totals.kills) == 12 and old.best("normal").size() == 1
	old.record(Profile.board("normal", "story"), {"score": 700, "round": 2, "seconds": 250, "victory": false, "kills": 30})
	var back: Dictionary = old.kept()
	var lists: Dictionary = back.runs
	expect(not order.has("zombie_test") and not Profile.DIFFICULTIES.has("zombie_test") and not labels.contains("ZOMBIE") and round_trip and book.difficulty == "normal" and Profile.RETIRED.has("zombie_test") and came_up and str(back.difficulty) == "normal" and lists.get("zombie_test") == its_runs and lists.get("villa_zombie_test") == its_runs and lists.get("endless_zombie_test") == its_runs and (lists.normal as Array).size() == 2 and not lists.has("nonsense"), "Zombie-Test is gone from the menu (%s); a saved profile that still has it comes up on NORMAL, and the lists of its runs stay in the file untouched" % labels.strip_edges())
	# In a night: the horde takes what its level says; Helix's people and the fights of
	# their own keep their health on every level.
	var level_before: String = game.level
	var took := {}
	for level in ["plain"] + order:
		game.brood_on = str(level) != "plain"
		game.level = "normal" if str(level) == "plain" else str(level)
		game._set_modifier("")
		for kind in Infected.TYPES:
			if str(kind) == "ripper" and not ResourceLoader.exists(RipperVisual.SCENE):
				continue
			# (As a guest's machine builds them: nobody arrives, nothing is counted.)
			var one: Infected = game.body_for(str(kind))
			one.game = game
			one.kind = str(kind)
			# (The heavier Striker is tougher by itself: measure the plain one.)
			one.visual_kind = "striker" if str(kind) == "striker" else ""
			one.wave = 4
			one.puppet = true
			game.enemies.add_child(one)
			took["%s/%s" % [level, kind]] = one.max_health
			one._retire()
			one.queue_free()
	var tougher := true
	var untouched := true
	var horde := 0
	var apart := 0
	for kind in Infected.TYPES:
		if not took.has("plain/%s" % kind):
			continue
		var plain: float = took["plain/%s" % kind]
		var own: bool = Infected.TYPES[kind].get("human", false) or str(kind) in Infected.BROOD_APART
		horde += 0 if own else 1
		apart += 1 if own else 0
		for level in order:
			var tested: float = took["%s/%s" % [level, kind]]
			if str(kind) == "crusher":
				# (It keeps NORMAL's health and goes up and down from there, see Infected.toughened.)
				untouched = untouched and is_equal_approx(tested, plain * float(Profile.DIFFICULTIES[level].brood) / float(Profile.DIFFICULTIES.normal.brood))
			elif own:
				untouched = untouched and is_equal_approx(tested, plain)
			else:
				tougher = tougher and is_equal_approx(tested, plain * float(Profile.DIFFICULTIES[level].brood))
	# A night that is played has it switched on by itself.
	game.brood_on = true
	game.level = "normal"
	game._set_modifier("")
	game.wave = 1
	var met: Infected = game.spawn_enemy("mauler")
	met.set_physics_process(false)
	var standard: bool = is_equal_approx(met.max_health, 95.0 * float(Profile.DIFFICULTIES.normal.brood)) and is_equal_approx(met.health, met.max_health)
	_take_off(game, met)
	# The yard: where a level's infected are tougher than it takes at full crowd, fewer of
	# them are let in at once - so few that the crowd weighs less, not more.
	var caps := {}
	game.wave = 9
	for level in order:
		game.level = str(level)
		game._set_modifier("")
		caps[level] = game.alive_cap()
	game.brood_on = false
	game.level = "hard"
	game._set_modifier("")
	var as_before: int = game.alive_cap()
	var weight: float = int(caps.normal) * float(Profile.DIFFICULTIES.normal.brood)
	var thinned: bool = int(caps.normal) == game.MAX_ALIVE and int(caps.easy) < int(caps.normal) and int(caps.hard) < int(caps.normal) and int(caps.nightmare) < int(caps.hard) and int(caps.nightmare) >= 6 and int(caps.hard) * float(Profile.DIFFICULTIES.hard.brood) <= weight and int(caps.nightmare) * float(Profile.DIFFICULTIES.nightmare.brood) <= int(caps.hard) * float(Profile.DIFFICULTIES.hard.brood) and as_before == 20 and float(Profile.DIFFICULTIES.normal.brood) <= game.FULL_CROWD_BROOD
	game.level = level_before
	game._set_modifier("")
	expect(thinned, "The yard takes the full crowd on NORMAL (%d at once late in a night); where the infected are tougher, fewer are let in at once (SCHWER %d, ALBTRAUM %d instead of %d and more), and as many come in all" % [int(caps.normal), int(caps.hard), int(caps.nightmare), as_before])
	expect(tougher and untouched and standard and horde >= 6 and apart >= 14 and Infected.BROOD_APART.has("crusher") and Infected.BROOD_APART.has("stalker") and Infected.BROOD_APART.has("prowler"), "In a night the horde (%d kinds) takes what its level says - a Mauler of the first round %.0f on NORMAL - while the C.R.U., the operators, the Stalker and the Prowler keep their health on every level and the Crusher keeps NORMAL's and goes with the level from there (%d kinds apart)" % [horde, 95.0 * float(Profile.DIFFICULTIES.normal.brood), apart])
	await frames(3)

## What came with v0.8: the UMP and the parts for it, ballistic plates, lamps on the C.R.U.
func _kit(game: Node3D) -> void:
	var spots: Dictionary = game.cabin.points
	var player: Survivor = game.player
	game.team_enabled = false
	game.start_run()
	game.mission.plain()
	# --- the UMP at the shop
	game.credits = 3000
	player.extra_slots = 3
	player.position = (spots.shop as Vector3) + Vector3(0, 0.05, 0)
	game.interact()
	expect(game.buy_weapon("ump") and player.current_weapon == "ump" and player.magazine_size() == 25 and game.credits == 2780, "The shop sells the UMP")
	var view: Node3D = player.weapon_models["ump"]
	var clip := view.get_node_or_null("Magazine") as Node3D
	var hand := view.get_node_or_null("Support") as Node3D
	expect(clip != null and hand != null and clip.get_child_count() == 1 and not (view.get_node("Mod_reddot") as Node3D).visible and not (view.get_node("Mod_silencer") as Node3D).visible, "The UMP has a magazine and a hand of their own, and nothing fitted when new")
	expect(not game.buy_part("p90", "reddot") and not game.buy_part("ump", "bayonet") and game.credits == 2780, "Parts are only sold for the weapons that take them")
	var plain_kick := float(player.gun().kick)
	var plain_muzzle: Vector3 = player.flash.position
	expect(game.buy_part("ump", "reddot") and player.fitted("sight") == "reddot" and game.credits == 2660 and (view.get_node("Mod_reddot") as Node3D).visible and float(player.gun().zoom) == 40.0 and not Survivor.WEAPONS.ump.has("zoom"), "A red dot is bought, fitted and changes how the UMP aims")
	expect(game.buy_part("ump", "scope") and player.fitted("sight") == "scope" and game.credits == 2400 and player.gun().has("scope") and not player.gun().has("zoom") and (view.get_node("Mod_scope") as Node3D).visible and not (view.get_node("Mod_reddot") as Node3D).visible, "A second sight takes the place of the first")
	expect(game.buy_part("ump", "reddot") and player.fitted("sight") == "reddot" and game.credits == 2400 and game.buy_part("ump", "reddot") and player.fitted("sight") == "" and game.credits == 2400 and not player.gun().has("zoom"), "A part that is owned goes on and comes off for nothing")
	expect(game.buy_part("ump", "silencer") and game.credits == 2220 and str(player.gun().sound) == "ump_sil" and player.gun().quiet and float(player.gun().kick) < plain_kick and absf(player.flash.position.z - (plain_muzzle.z - WeaponView.SILENCER_LENGTH)) < 0.001 and Survivor.QUIET_SOUNDS.has("ump_sil") and str(Survivor.WEAPONS.ump.sound) == "ump", "A suppressor changes the sound, the recoil and where the muzzle is")
	expect(game.sounds.clips.has("ump") and game.sounds.clips.has("ump_sil"), "The UMP has its own shot, with and without suppressor")
	# --- two weapons on one key take turns
	expect(game.buy_weapon("p90") and player.current_weapon == "p90", "The P90 is bought as well")
	player._select_slot(1)
	var second := player.current_weapon
	player._select_slot(1)
	var third := player.current_weapon
	player._select_slot(1)
	expect(second == "ump" and third == "rifle" and player.current_weapon == "p90" and player.fitted("sight") == "" and player.flash.position.is_equal_approx(WeaponView.VIEWS.p90.muzzle), "Weapons of one kind take turns on their key, each with its own muzzle")
	player._select_slot(1)
	game.resume_run()
	# --- the magazine really leaves the weapon
	var half: Dictionary = WeaponView.reload_step("ump", 0.38)
	expect((half.magazine as Vector3).length() > 0.2 and (WeaponView.reload_step("ump", 0.0).magazine as Vector3) == Vector3.ZERO and (WeaponView.reload_step("ump", 1.0).hand as Vector3) == Vector3.ZERO and (WeaponView.reload_step("ump", 0.83).hand as Vector3).length() > 0.05 and (WeaponView.reload_step("p90", 0.4).magazine as Vector3).length() > 0.3, "The magazine change has its steps: out (the empty one out of the picture), in, and a slap on the cocking handle")
	player.ammo = 4
	player.start_reload()
	var out_of_well := 0.0
	var moved_hand := 0.0
	for i in range(170):
		await get_tree().physics_frame
		out_of_well = maxf(out_of_well, clip.position.length())
		moved_hand = maxf(moved_hand, hand.position.length())
	expect(out_of_well > 0.2 and moved_hand > 0.2 and player.ammo == 25 and clip.position.length() < 0.001 and hand.position.length() < 0.001, "Reloading the UMP pulls its magazine out and puts a full one in")
	# --- ballistic plates
	game.credits = 1000
	player.position = (spots.shop as Vector3) + Vector3(0, 0.05, 0)
	game.interact()
	expect(game.item_price("plates") == 160 and game.buy_item("plates") and game.buy_item("plates") and player.plate_level == 2 and game.credits == 580 and game.buy_item("plates") and game.item_price("plates") == -1 and not game.buy_item("plates") and game.credits == 180, "Ballistic plates are bought in three levels")
	game.resume_run()
	player.plate_level = 2
	player.health = 100.0
	player.armor = 0.0
	player.receive_damage(40.0, Vector3.ZERO, "bullet")
	var after_bullet := player.health
	player.receive_damage(20.0, Vector3.ZERO, "frag")
	var after_frag := player.health
	player.receive_damage(10.0)
	expect(is_equal_approx(after_bullet, 76.0) and is_equal_approx(after_frag, 64.0) and is_equal_approx(player.health, 54.0), "Plates take 40 % off bullets and fragments, and nothing off a bite")
	player.health = 100.0
	player.armor = 50.0
	player.receive_damage(40.0, Vector3.ZERO, "bullet")
	expect(is_equal_approx(player.health, 90.4) and is_equal_approx(player.armor, 35.6), "Armour takes its share of what the plates let through")
	# --- what the C.R.U. shoot is a bullet, and they can be seen
	player.armor = 0.0
	player.health = 100.0
	player.plate_level = 3
	face(game, Vector3(0, 0.05, 22.0), PI)
	var trooper := game.spawn_enemy("cru_assault") as CruSoldier
	trooper.set_physics_process(false)
	trooper.position = Vector3(0, 0.05, 28.0)
	await frames(3)
	var body := trooper.model as CruVisual
	expect(body.lamp != null and body.lamp.visible and body.lamp.get_parent() == body.soldier.gun and body.beacons.size() == 3, "A C.R.U. soldier carries a weapon lamp and a red marker light")
	trooper.ammo = 60
	for i in range(40):
		if player.health < 100.0:
			break
		trooper.rounds_left = 1
		trooper._fire(player.global_position, false)
	var harm: float = float(trooper.role.damage) * float(game.rules.harm)
	expect(player.health < 100.0 and is_equal_approx(100.0 - player.health, harm * 0.45), "A C.R.U. bullet is stopped by the plates as far as they go")
	trooper.receive_hit(9999.0, Vector3.FORWARD)
	expect(trooper.dead and not body.lamp.visible and not body.beacons[0].visible, "His lamps go out with him")
	# --- nothing in the shop runs off the screen
	var rows := {}
	for id in Survivor.ORDER:
		if int(Survivor.WEAPONS[id].price) > 0:
			var tab := str(Survivor.WEAPONS[id].get("group", "weapons"))
			rows[tab] = int(rows.get(tab, 0)) + 1
	for id in Survivor.GOODS:
		rows[Survivor.GOODS[id].group] = int(rows.get(Survivor.GOODS[id].group, 0)) + 1
	# The list of parts shows those for what is carried: one primary weapon, as a rule.
	var parts := 0
	var most := 0
	for id in Survivor.ATTACHMENTS:
		parts += (Survivor.ATTACHMENTS[id] as Dictionary).size()
		most = maxi(most, (Survivor.ATTACHMENTS[id] as Dictionary).size())
	rows["melee"] = Survivor.MELEE_WEAPONS.size()
	var widest := 0
	for tab in rows:
		widest = maxi(widest, int(rows[tab]))
	expect(rows.size() == SurvivalHUD.SHOP_TABS.size() and rows.size() == 8 and widest <= 11 and int(rows.weapons) == 11 and int(rows.heavy) == 7 and int(rows.sidearms) == 6 and int(rows.melee) == 7 and not rows.has("mods") and not Survivor.GOODS.has("mags") and parts == 54 and int(rows.get("class", 0)) == 3 and int(rows.team) == 2, "The eight shop lists include six sidearms and seven melee options; attachments live on the weapon pages (%s)" % str(rows))
	game.team_enabled = true
	game.start_run()
	expect(player.plate_level == 0 and not player.inventory.has("ump"), "A new night starts without plates and without the UMP")

## Holds [E] on whatever task item is in reach for a few seconds of mission time.
func _hold(game: Node3D, seconds: float = 3.2) -> void:
	# Since v0.68 [E] works on what is aimed at, and what is picked up takes a single press.
	var near: Array = game.mission.nearest_item()
	if not near.is_empty():
		var prop: Node3D = game.mission.props.get("%d:%d" % [int(near[0].id), int(near[1])])
		if prop != null:
			game.player.camera.look_at(preload("res://scripts/interaction_focus.gd").bounds(prop).get_center())
		if str(near[0].items[near[1]].kind) in MissionDirector.PICKUPS:
			game.interact()
			game.mission.update(0.1)
			return
	Input.action_press("interact")
	var steps := int(ceil(seconds / 0.4))
	for step in range(steps):
		game.mission.update(0.4)
	Input.action_release("interact")

## Lets a device of the story run until its task is over, restarting it whenever it
## stalls. Returns how often that was.
func _run_device(game: Node3D, task: Dictionary) -> int:
	var stalls := 0
	for step in range(600):
		if task.state != "active":
			break
		if str(task.items[0].state) == "stalled":
			stalls += 1
			_hold(game, 2.4)
		game.mission.update(0.5)
	return stalls

## The story, from the first clue to the helicopter. Only on a map that has the lab.
func _story(game: Node3D) -> void:
	var cabin: CabinMap = game.cabin
	if not cabin.has_method("unlock") or not cabin.points.has("nadja_hack"):
		print("SKIP: this map has no lab, the story is not checked")
		return
	var mission: MissionDirector = game.mission
	var story: StoryDirector = game.story
	var spots: Dictionary = cabin.points
	var lift := Vector3(0, 0.05, 0)
	game.story_in_checks = true
	game.intro_skipped = true
	game.team_enabled = false
	game.start_run()
	mission.plain()
	expect(story.enabled and game.player.global_position.distance_to(spots.landing) < 1.0 and is_instance_valid(story.nadja_npc), "With the story on, the squad starts at the landing zone and Nadja waits in the lab")
	expect(cabin.is_locked("upper") and cabin.is_locked("wing") and cabin.is_locked("cellar") and cabin.path_between(spots.hall, spots.upper_west).is_empty() and cabin.path_between(spots.hall, spots.lab).is_empty() and not cabin.path_between(spots.landing, spots.hall).is_empty(), "At first the upper floor, a wing and the cellar are closed")
	# Rounds one to three: the house opens up.
	game.begin_wave()
	game.spawn_queue.clear()
	game.complete_wave()
	expect(not cabin.is_locked("wing") and cabin.is_locked("upper") and not cabin.path_between(spots.hall, spots.wing).is_empty(), "After the first round more rooms open")
	for i in range(2):
		game.begin_wave()
		game.spawn_queue.clear()
		game.complete_wave()
	expect(not cabin.is_locked("upper") and not cabin.path_between(spots.hall, spots.upper_west).is_empty() and cabin.is_locked("cellar"), "After the third round the stairs are free")
	# Finished errands are clues.
	for i in range(3):
		mission._finish(mission._start_task("crate"), true)
	expect(story.intel == 3 and story.contact and story.errand("codes") == "samples", "Three finished errands give Nadja away, and she takes over the errands")
	# Round four: the hack module comes by helicopter.
	game.begin_wave()
	game.spawn_queue.clear()
	var drop: Dictionary = mission.task_of("module")
	expect(story.stage == "module" and not drop.is_empty() and str(drop.items[0].state) == "falling", "The helicopter drops the hack module")
	mission.update(0.1)
	expect(is_instance_valid(story.heli) and story.heli_job == "pass" and mission.nearest_item().is_empty(), "The crate hangs on its parachute while the helicopter passes")
	for step in range(40):
		mission.update(0.5)
	face(game, (drop.items[0].pos as Vector3) + Vector3(1.2, 0.05, 0), 0.0)
	expect(str(drop.items[0].state) == "" and not mission.nearest_item().is_empty(), "The crate lands and can be opened")
	_hold(game)
	mission.update(0.1)
	var hack: Dictionary = mission.task_of("hack")
	expect(drop.state == "done" and not hack.is_empty() and str(hack.items[0].state) == "", "With the module in hand, the cellar door asks for it")
	face(game, (spots.cellar_door as Vector3) + lift, 0.0)
	expect((spots.cellar_door as Vector3).distance_to(spots.cellar_hack) < MissionDirector.USE_RANGE and not mission.targets.is_empty(), "The module is put on from where one stands at the door")
	_hold(game)
	expect(str(hack.items[0].state) == "running" and float(hack.left) > 60.0 and mission.targets.values()[0].is_targetable(), "The module runs once it is clamped on, and draws the infected")
	var stalls := _run_device(game, hack)
	expect(hack.state == "done" and stalls >= 1 and not cabin.is_locked("cellar") and story.stage == "lab" and not cabin.path_between(spots.hall, spots.lab).is_empty(), "The hack jams, is restarted and opens the cellar")
	game.complete_wave()
	# Round five: down into the lab.
	game.begin_wave()
	game.spawn_queue.clear()
	var drives: Dictionary = mission.task_of("drives")
	# They are the drives of servers that stand in the lab from the start: three different
	# racks, each with a spot in front of it that can be walked to.
	var racks := {}
	for item in drives.get("items", []):
		var rack: int = mission._server_at(item.pos)
		var way: PackedVector3Array = cabin.path_between(spots.lab, item.pos)
		if rack >= 0 and not way.is_empty() and way[way.size() - 1].distance_to(item.pos) < 0.6 and (cabin.servers[rack].drive as Node3D).visible:
			racks[rack] = cabin.servers[rack].drive
	expect(not drives.is_empty() and drives.items.size() == 3 and cabin.level_of(drives.items[0].pos) == 2 and racks.size() == 3, "Nadja asks for the drives in the lab: those of three of the servers that stand there (%s of %d)" % [str(racks.keys()), cabin.servers.size()])
	face(game, (spots.lab_glass as Vector3) + lift, 0.0)
	mission.update(0.2)
	mission.update(0.2)
	expect(story.entered and story.met and cabin.is_locked("lab_room"), "Down in the lab the squad finds Nadja behind glass")
	for item in drives.items:
		face(game, (item.pos as Vector3) + Vector3(0, 0.05, 0), 0.0)
		_hold(game)
	var gone := 0
	for rack in racks:
		if not (racks[rack] as Node3D).visible:
			gone += 1
	expect(drives.state == "done" and gone == 3, "The drives are pulled, and gone from their bays")
	game.complete_wave()
	# Round six: her door.
	game.begin_wave()
	game.spawn_queue.clear()
	var rescue: Dictionary = mission.task_of("rescue")
	expect(story.stage == "rescue" and mission.wave_kind == "mixed" and not rescue.is_empty(), "Two rounds after the cellar, her door is next and Helix sends everything")
	face(game, (spots.nadja_door as Vector3) + lift, 0.0)
	expect((spots.nadja_door as Vector3).distance_to(spots.nadja_hack) < MissionDirector.USE_RANGE, "The module reaches her door from where one stands")
	_hold(game)
	var jams := _run_device(game, rescue)
	game.spawn_queue.clear()
	expect(rescue.state == "done" and jams >= 2 and not cabin.is_locked("tunnel") and not cabin.is_locked("lab_room") and story.stage == "escort", "Her door opens after two jams, and the C.R.U. has blown the tunnel")
	expect(is_instance_valid(story.nadja) and story.nadja.unarmed and not is_instance_valid(story.nadja_npc) and game.survivors.has(story.nadja) and not game.team.has(story.nadja), "Nadja is out and follows the squad, unarmed")
	game.complete_wave()
	# The last round: to the helicopter.
	game.begin_wave()
	game.spawn_queue.clear()
	var evac: Dictionary = mission.task_of("evac")
	expect(game.wave == game.ROUNDS.size() and story.stage == "evac" and not evac.is_empty(), "With Nadja out, the next round is the last")
	mission.update(0.1)
	expect(is_instance_valid(story.heli) and story.heli_job == "evac" and not story.everyone_aboard(spots.landing), "The helicopter is on its way to the landing zone")
	for step in range(90):
		mission.update(1.0)
	expect(str(evac.items[0].state) == "landed" and game.state == "playing", "The helicopter lands and waits")
	story.nadja.global_position = (spots.landing as Vector3) + Vector3(1.5, 0.05, 0)
	face(game, (spots.landing as Vector3) + Vector3(-1.0, 0.05, 0), 0.0)
	mission.update(0.5)
	expect(game.state == "win" and story.stage == "done", "With everyone at the helicopter the night is won")
	# --- the arrival is filmed from outside, without the weapon in the survivor's hands
	game.intro_skipped = false
	game.start_run()
	await frames(3)
	var filmed: bool = story.intro_left > 0.0 and is_instance_valid(story.intro_camera) and story.intro_camera.current and not game.player.controlled and not game.player.flashlight.visible
	var hands_hidden := true
	var cameras := 0
	for node in get_tree().root.find_children("*", "Camera3D", true, false):
		if node != game.player.camera:
			cameras += 1
			hands_hidden = hands_hidden and ((node as Camera3D).cull_mask & 2) == 0
	story._end_intro(true)
	await frames(2)
	expect(filmed and cameras >= 3 and hands_hidden and (game.player.camera.cull_mask & 2) != 0 and game.player.camera.current and game.player.controlled and game.player.flashlight.visible, "The arrival is filmed by a camera of its own; like every camera but the survivor's, it does not show the weapon in his hands, and his lamp stays dark until he is down")
	game.story_in_checks = false
	game.intro_skipped = false
	game.start_run()
	expect(not game.story.enabled and not cabin.is_locked("cellar") and not is_instance_valid(game.story.nadja), "A night without the story has every door open")
	await _spoken(game)

## Lets the director of the second mission take its next turn: what is said there runs
## with the picture, and under load several steps of the physics pass between two pictures.
func _turn(hive: HiveDirector) -> void:
	var before := hive.clock
	# (Nobody of the squad is in the middle of a call the director would wait for.)
	hive.game.bark_until.clear()
	for i in range(40):
		await get_tree().process_frame
		if hive.clock != before:
			return

## The new voice cues are written later (tools/voice_takes, RadioTakes): while a cue the hooks
## name is missing from the tables, a one-line stand-in takes its place, so that the hooks can
## be checked. `unwritten` lists what the real tables lack.
func _standins() -> void:
	unwritten.clear()
	for need: Array in HiveVoice.needs():
		var cue := str(need[1])
		for speaker: String in need[2]:
			if str(need[0]) == "line":
				if not Radio.LINES.has(cue):
					unwritten.append("line " + cue)
					Radio.LINES[cue] = [speaker, ["Stand-in for " + cue + "."]]
			else:
				if not Radio.BARKS.has(cue):
					Radio.BARKS[cue] = {}
				if not (Radio.BARKS[cue] as Dictionary).has(speaker):
					unwritten.append("bark %s/%s" % [cue, speaker])
					Radio.BARKS[cue][speaker] = ["Stand-in for " + cue + "."]

## What waits in the director's queue, as "kind:cue" (a talk of several voices once).
func _queued(hive: HiveDirector) -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in hive.lines:
		var tag := "%s:%s" % [entry.kind, entry.get("cue", entry.get("id", ""))]
		if out.is_empty() or out[-1] != tag:
			out.append(tag)
	return out

## What a hook adds to an empty queue.
func _adds(hive: HiveDirector, action: Callable) -> Array[String]:
	hive.lines.clear()
	action.call()
	return _queued(hive)

## The takes of a cue of one speaker that have a recording.
func _recorded_takes(speaker: String, cue: String, count: int) -> int:
	var found := 0
	for index in range(count):
		found += 1 if Radio._sound(speaker, cue, index) != "" else 0
	return found

## The takes from index `from` on that have no recording (their paths are added to `out`).
func _unrecorded(speaker: String, cue: String, from: int, count: int, out: Array[String]) -> void:
	for index in range(from, count):
		var path := "%s%s/%s_%d.ogg" % [Radio.VOICE_FOLDER, speaker, cue, index + 1]
		if not ResourceLoader.exists(path):
			out.append(path.trim_prefix(Radio.VOICE_FOLDER))

## Whether a cue is said once the picker has run 30 times, never the same recording twice in a row.
func _varies(picker: Callable) -> bool:
	var before := "-"
	for i in range(30):
		var sound := str(picker.call().sound)
		if sound == before:
			return false
		before = sound
	return true

## What was added in v0.62: the voices of the random part of the second mission and of the
## companions' own actions. The hooks are checked without dice and without timers, with
## stand-ins for the takes that are not written yet.
func _voices(game: Node3D) -> void:
	var hive: HiveDirector = game.hive
	var run: HiveAreaRun = hive.run
	# --- (1) every cue the hooks name is written, for each who is to say it
	var gap := "" if unwritten.is_empty() else " - not written yet (%d): %s" % [unwritten.size(), str(unwritten.slice(0, 6))]
	expect(unwritten.is_empty(), "Every cue the voice hooks name (%d) is written, for each speaker who is to say it%s" % [HiveVoice.needs().size(), gap])
	# --- (2) no silent cue: every take of RadioTakes has its recording
	var silent: Array[String] = []
	var takes := 0
	for cue: String in RadioTakes.LINES:
		var extra: int = (RadioTakes.LINES[cue][1] as Array).size()
		takes += extra
		_unrecorded(str(RadioTakes.LINES[cue][0]), cue, (Radio.LINES[cue][1] as Array).size() - extra, (Radio.LINES[cue][1] as Array).size(), silent)
	for cue: String in RadioTakes.BARKS:
		for speaker: String in RadioTakes.BARKS[cue]:
			var extra: int = (RadioTakes.BARKS[cue][speaker] as Array).size()
			takes += extra
			_unrecorded(speaker, cue, (Radio.BARKS[cue][speaker] as Array).size() - extra, (Radio.BARKS[cue][speaker] as Array).size(), silent)
	expect(silent.is_empty(), "Every later take (%d) has a recording%s" % [takes, "" if silent.is_empty() else " - without: %d, e.g. %s" % [silent.size(), str(silent.slice(0, 4))]])
	# --- (3) the picker never says a recording twice in a row (a talk of several voices: one take for all, another next time)
	var stuck: Array[String] = []
	var sampled := 0
	for cue: String in Radio.LINES:
		var speaker := str(Radio.LINES[cue][0])
		if _recorded_takes(speaker, cue, (Radio.LINES[cue][1] as Array).size()) >= 2:
			sampled += 1
			if not _varies(func() -> Dictionary: return Radio.pick(cue)):
				stuck.append(cue)
	for cue: String in Radio.BARKS:
		if RadioTakes.PAIRED.has(cue):
			continue
		for speaker: String in Radio.BARKS[cue]:
			if _recorded_takes(speaker, cue, (Radio.BARKS[cue][speaker] as Array).size()) >= 2:
				sampled += 1
				if not _varies(func() -> Dictionary: return Radio.bark(speaker, cue)):
					stuck.append(speaker + "/" + cue)
	for cue: String in RadioTakes.PAIRED:
		var speakers: Array = (Radio.BARKS[cue] as Dictionary).keys()
		var count := 1000
		for speaker: String in speakers:
			count = mini(count, (Radio.BARKS[cue][speaker] as Array).size())
		var pool: Array = []
		for index in range(count):
			var heard := true
			for speaker: String in speakers:
				heard = heard and Radio._sound(speaker, cue, index) != ""
			if heard:
				pool.append(index)
		if pool.is_empty():
			pool = range(count)
		Radio.pair_state.erase(cue)
		var previous := -1
		sampled += 1
		for turn in range(12):
			var used := {}
			for speaker: String in speakers:
				used[(Radio.BARKS[cue][speaker] as Array).find(Radio.bark(speaker, cue).text)] = true
			if used.size() != 1 or (pool.size() > 1 and used.has(previous)):
				stuck.append(cue)
				break
			previous = int(used.keys()[0])
	expect(stuck.is_empty(), "The picker never repeats the last take (%d cues with two or more recordings tried)%s" % [sampled, "" if stuck.is_empty() else " - repeated: " + str(stuck.slice(0, 5))])
	# --- (4a) the companions: which calls break through the talk lock
	var urgent: bool = true
	for cue in ["frag", "molotov", "heal"]:
		urgent = urgent and game.URGENT_CALLS.has(cue)
	for cue in ["arms_up", "gear_up", "mate_rescue"]:
		urgent = urgent and not game.URGENT_CALLS.has(cue)
	expect(urgent and game.URGENT_CALLS.has("rescue"), "A grenade, a bottle and a heal field are called out through the talk of the mission; a better weapon, new gear and a hand for a fallen friend wait for it to be over")
	# --- (4b) the hooks of the director: the arrival, the crash, an area
	var kept := {"on": run.on, "pieces": run.piece_of, "task": run.task, "ride": run.ride, "lock": run.lock_left, "stage": hive.stage, "progress": hive.progress, "guards": hive.guards, "lines": hive.lines}
	run.on = true
	run.task = {}
	run.ride = {}
	run.lock_left = 0.0
	var area := {"id": "p9", "kind": "area", "def": "haifischlabor", "event": {"kind": "collect"}}
	run.piece_of = {"a0": area, "a0_out": area}
	hive.stage = "a0"
	hive.progress = -1.0
	HiveVoice.roll = 0.0
	HiveVoice.reset()
	var arrival := _adds(hive, func() -> void: HiveVoice.entered(hive, "g_arrive"))
	var old: Array = [{"kind": "radio", "cue": "m2_ride"}, {"kind": "squad", "cue": "m2_arrived", "who": "viper"}, {"kind": "squad", "cue": "m2_arrived", "who": "raven"}, {"kind": "radio", "cue": "m2_terminal"}]
	hive.lines = old.duplicate(true)
	HiveVoice.entered(hive, "g_crash")
	var crash := _queued(hive)
	expect(arrival == ["radio:m2_sector", "squad:m2_sector_c", "radio:m2_n_sector"] and crash == ["radio:m2_ride", "squad:m2_crash", "radio:m2_derail", "squad:m2_crash_after", "squad:m2_arrived", "radio:m2_terminal"], "Arriving in the sector Coleman, the squad and Nadja have a word; at the crash the squad shouts and Coleman answers before the words about the arrival - %s / %s" % [str(arrival), str(crash)])
	var gone: Array = Radio.LINES["m2_derail"]
	Radio.LINES.erase("m2_derail")
	hive.lines = old.duplicate(true)
	HiveVoice.entered(hive, "g_crash")
	var without := _queued(hive)
	Radio.LINES["m2_derail"] = gone
	expect(not without.has("radio:m2_derail") and without.has("squad:m2_crash") and without.size() == 5, "A cue that is not written is left out and nothing else breaks")
	var entering := _adds(hive, func() -> void: HiveVoice.entered(hive, "a0"))
	HiveVoice.roll = 0.99
	var squad_way := _adds(hive, func() -> void: HiveVoice.entered(hive, "a0"))
	hive.lines = [{"kind": "radio", "cue": "m2_x"}, {"kind": "radio", "cue": "m2_y"}, {"kind": "radio", "cue": "m2_z"}]
	HiveVoice.entered(hive, "a0")
	var piled := _queued(hive)
	HiveVoice.roll = 0.0
	expect(entering == ["radio:m2_area_haifischlabor", "radio:m2_n_area_haifischlabor"] and squad_way == ["radio:m2_area_haifischlabor", "squad:m2_area_haifischlabor"] and piled == ["radio:m2_x", "radio:m2_y", "radio:m2_z", "radio:m2_area_haifischlabor"], "An area: Coleman says where they are, then Nadja or the squad has a word, never both and never on top of a full queue - %s / %s / %s" % [str(entering), str(squad_way), str(piled)])
	# --- (4c) the objectives, one kind after the other
	HiveVoice.entered(hive, "a0")
	run.task = {"kind": "collect", "state": "reach", "time": 0.0, "items": [{"taken": false}, {"taken": false}, {"taken": false}, {"taken": false}]}
	var collect: Array = [_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1))]
	run.task.state = "work"
	collect.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	for index in range(4):
		run.task.items[index].taken = true
		collect.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	collect.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	var collected: bool = str(collect) == str([[], ["radio:obj_collect_start"], ["radio:obj_collect_3", "call:obj_found"], ["radio:obj_collect_2", "call:obj_found"], ["radio:obj_collect_1", "call:obj_found"], [], []])
	HiveVoice.roll = 0.99
	HiveVoice.entered(hive, "a0")
	run.task = {"kind": "collect", "state": "work", "time": 0.0, "items": [{"taken": false}, {"taken": false}]}
	HiveVoice.watch(hive, 0.1)
	run.task.items[0].taken = true
	var quiet_find := _adds(hive, func() -> void: HiveVoice.watch(hive, 0.1))
	HiveVoice.roll = 0.0
	expect(collected and quiet_find == ["radio:obj_collect_1"], "Collecting: a word when it begins, and for each of the last three things found - and the squad's shout only now and then - %s" % str(collect))
	HiveVoice.entered(hive, "a0")
	run.task = {"kind": "hack", "state": "work", "time": 0.0}
	var hacked: Array = [_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1))]
	run.task.state = "hacking"
	hive.progress = 0.2
	hacked.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	hive.progress = 0.6
	hacked.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	hacked.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	HiveVoice.entered(hive, "a0")
	run.task = {"kind": "restore", "state": "work", "time": 0.0, "places": [{"done": false}, {"done": false}, {"done": false}]}
	var restored: Array = [_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1))]
	for index in range(3):
		run.task.places[index].done = true
		restored.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	run.task.state = "rising"
	restored.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	expect(str(hacked) == str([[], ["radio:obj_hack_start", "call:obj_hack", "radio:m2_n_obj_hack"], ["radio:obj_hack_half"], []]) and str(restored) == str([["radio:obj_restore_start", "radio:m2_n_obj_restore"], ["radio:obj_restore_switch", "call:obj_switch"], ["radio:obj_restore_switch", "call:obj_switch"], [], ["radio:obj_restore_rising"]]), "Hacking: the start and the half, Nadja now and then; restoring: the start, each switch but the last, and the power coming up - %s / %s" % [str(hacked), str(restored)])
	HiveVoice.entered(hive, "a0")
	run.task = {"kind": "hold", "state": "work", "time": 0.0}
	var held: Array = [_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1))]
	run.task.state = "holding"
	hive.progress = 0.2
	held.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	hive.progress = 0.6
	held.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	held.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	HiveVoice.entered(hive, "a0")
	run.task = {"kind": "lockdown", "state": "work", "time": 0.0}
	HiveVoice.watch(hive, 0.1)
	run.task.state = "holding"
	hive.progress = 0.7
	var locked := _adds(hive, func() -> void: HiveVoice.watch(hive, 0.1))
	HiveVoice.entered(hive, "a0")
	var guards: Array = []
	for i in range(5):
		guards.append(Infected.new())
	hive.guards = guards
	run.task = {"kind": "clear", "state": "work", "time": 0.0}
	var cleared: Array = [_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1))]
	for index in range(3):
		(guards[index] as Infected).dead = true
		cleared.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	expect(str(held) == str([[], ["radio:obj_hold_start", "radio:m2_n_obj_hold"], ["radio:obj_hold_half"], []]) and locked.is_empty() and str(cleared) == str([["radio:obj_clear_start"], [], ["radio:obj_clear_few"], []]), "Holding: the start and the half; a lockdown has its own words already; clearing: the start, and a word when only a few are left - %s / %s / %s" % [str(held), str(locked), str(cleared)])
	hive.guards = []
	for guard in guards:
		(guard as Infected).free()
	# --- (4d) the end of an objective, by its kind
	var ended := true
	var report := ""
	for kind in HiveVoice.DONE_LINES:
		var piece := {"id": "p9", "kind": "area", "def": "haifischlabor", "event": {"kind": kind}}
		run.piece_of = {"a0": piece, "a0_out": piece}
		run.task = {}
		HiveVoice.roll = 0.0
		hive.lines = [{"kind": "radio", "cue": "m2_x"}]
		HiveVoice.entered(hive, "a0_out")
		var said := _queued(hive)
		HiveVoice.roll = 0.99
		hive.lines = [{"kind": "radio", "cue": "m2_x"}]
		HiveVoice.entered(hive, "a0_out")
		var plain := _queued(hive)
		hive.lines = [{"kind": "radio", "cue": "m2_x"}, {"kind": "call", "cue": "clear"}]
		HiveVoice.roll = 0.0
		HiveVoice.entered(hive, "a0_out")
		var after_clear := _queued(hive)
		var cue: String = HiveVoice.DONE_LINES[kind]
		if said != ["radio:" + cue, "radio:m2_x", "call:obj_done"] or plain != ["radio:" + cue, "radio:m2_x"] or after_clear != ["radio:" + cue, "radio:m2_x", "call:clear"]:
			ended = false
			report += " %s: %s %s %s" % [kind, str(said), str(plain), str(after_clear)]
	HiveVoice.roll = 0.0
	expect(ended and HiveVoice.DONE_LINES.size() == 6, "Every kind of objective has its word when it is done, before the rest of the queue, and the squad adds a shout unless it is shouting already%s" % report)
	# --- (4e) the freight lifts and the lock at the end
	run.piece_of = {"a0": area, "a1": area}
	run.task = {}
	HiveVoice.entered(hive, "a1")
	run.ride = {"phase": "wait"}
	var lift: Array = [_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1))]
	run.ride = {"phase": "ride"}
	lift.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	lift.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	run.ride = {}
	lift.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	lift.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	run.ride = {"phase": "ride"}
	HiveVoice.watch(hive, 0.1)
	run.ride = {}
	var arriving := _adds(hive, func() -> void: HiveVoice.entered(hive, "a0"))
	hive.stage = "g_lock"
	HiveVoice.entered(hive, "g_lock")
	run.lock_left = -1.0
	var lock: Array = [_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1))]
	run.lock_left = 5.0
	lock.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	run.lock_left = 4.0
	lock.append(_adds(hive, func() -> void: HiveVoice.watch(hive, 0.1)))
	hive.lines = [{"kind": "radio", "cue": "m2_labs"}]
	HiveVoice.entered(hive, "labs")
	var opened := _queued(hive)
	expect(str(lift) == str([[], ["squad:m2_lift_in", "radio:m2_n_lift"], [], ["squad:m2_lift_out"], []]) and arriving == ["squad:m2_lift_out", "radio:m2_area_haifischlabor", "radio:m2_n_area_haifischlabor"] and str(lock) == str([[], ["radio:m2_n_decon", "squad:m2_decon"], []]) and opened == ["radio:m2_lock_done", "radio:m2_labs"], "A lift ride and the lock at the end are talked through, the word about the lift before the area it leads to, the lock's before the laboratories - %s / %s / %s / %s" % [str(lift), str(arriving), str(lock), str(opened)])
	# --- (4f) never a flood
	hive.stage = "a0"
	run.piece_of = {"a0": area, "a0_out": area}
	HiveVoice.entered(hive, "a0")
	run.task = {"kind": "hold", "state": "work", "time": 0.0}
	HiveVoice.watch(hive, 0.1)
	run.task.state = "holding"
	hive.progress = 0.2
	hive.lines = [{"kind": "radio", "cue": "m2_x"}, {"kind": "radio", "cue": "m2_y"}, {"kind": "radio", "cue": "m2_z"}]
	HiveVoice.watch(hive, 0.1)
	var crowded := _queued(hive)
	HiveVoice.entered(hive, "a0")
	run.task = {"kind": "hold", "state": "work", "time": 0.0}
	HiveVoice.watch(hive, 0.1)
	run.task.state = "holding"
	hive.lines.clear()
	for i in range(HiveVoice.QUEUE_LIMIT):
		hive.line("m2_x%d" % i)
	HiveVoice.watch(hive, 0.1)
	expect(crowded == ["radio:m2_x", "radio:m2_y", "radio:m2_z", "radio:obj_hold_start"] and hive.lines.size() == HiveVoice.QUEUE_LIMIT, "The words of the random part never flood the queue: optional ones wait for room, and a full queue takes nothing")
	# --- what was borrowed is put back
	HiveVoice.roll = -1.0
	HiveVoice.reset()
	run.on = kept.on
	run.piece_of = kept.pieces
	run.task = kept.task
	run.ride = kept.ride
	run.lock_left = kept.lock
	hive.stage = kept.stage
	hive.progress = kept.progress
	hive.guards = kept.guards
	hive.lines = kept.lines
	await frames(1)

## What is said in the second mission (v0.24): its own lines instead of stand-ins, one
## queue for the radio and the squad, the taken channel until the station.
func _spoken(game: Node3D) -> void:
	var hive: HiveDirector = game.hive
	var hud: SurvivalHUD = game.hud
	var profile: Profile = game.profile
	var kept_mission: int = profile.mission
	# --- everything the director says is written, and everything written for it is said
	var source := FileAccess.get_file_as_string("res://scripts/hive.gd")
	var finder := RegEx.new()
	finder.compile("(line|face|talk|radio)\\(\"(m2_[a-z_0-9]+)\"")
	var used := {}
	var unknown: Array[String] = []
	var said_at: Array = finder.search_all(source)
	# (What is said when it is settled who goes on stands in a table: ["face", "m2_..."].)
	finder.compile("\\[\"(line|face|talk)\", \"(m2_[a-z_0-9]+)\"")
	said_at.append_array(finder.search_all(source))
	for found: RegExMatch in said_at:
		var cue := found.get_string(2)
		used[found.get_string(1) + ":" + cue] = true
		if (found.get_string(1) == "talk" and not Radio.BARKS.has(cue)) or (found.get_string(1) != "talk" and not Radio.LINES.has(cue)):
			unknown.append(cue)
	# What the voice hooks say stands in hive_voice.gd: the m2_ cues it names count as said, and
	# so do the cues of the areas (named after them there); the cues that came later (RadioTakes)
	# are not reported when nobody says them yet.
	finder.compile("\"(m2_[a-z_0-9]+)\"")
	for found: RegExMatch in finder.search_all(FileAccess.get_file_as_string("res://scripts/hive_voice.gd")):
		used["line:" + found.get_string(1)] = true
		used["talk:" + found.get_string(1)] = true
	for def in HiveVoice.AREAS:
		for cue in ["m2_area_" + def, "m2_n_area_" + def]:
			used["line:" + cue] = true
			used["talk:" + cue] = true
	var later: Array[String] = []
	for cue: String in RadioTakes.LINES:
		later.append(cue)
	for cue: String in RadioTakes.BARKS:
		later.append(cue)
	var unsaid: Array[String] = []
	for cue: String in Radio.LINES:
		if cue.begins_with("m2_") and not later.has(cue) and not (used.has("line:" + cue) or used.has("face:" + cue) or used.has("radio:" + cue)):
			unsaid.append(cue)
	for cue: String in Radio.BARKS:
		if cue.begins_with("m2_") and not later.has(cue) and not used.has("talk:" + cue):
			unsaid.append(cue)
	expect(unknown.is_empty() and unsaid.is_empty() and not source.contains("say(\""), "Every line written for the second mission is said somewhere in it, and nothing is said there that is not written%s" % ("" if unknown.is_empty() and unsaid.is_empty() else " - unknown: %s, never said: %s" % [str(unknown), str(unsaid)]))
	# --- a night of the second mission
	game.return_to_menu()
	await frames(2)
	profile.mission = 2
	game.team_enabled = true
	game.radio_queue.clear()
	game.radio_busy = 0.0
	game.start_run()
	await frames(3)
	await _turn(hive)
	if not hive.on:
		expect(false, "The second mission starts for the check of what is said in it")
		profile.mission = kept_mission
		return
	# Command's first words: over the radio, and not in a voice that can be trusted.
	var first: String = hud.radio_label.text
	var taken: bool = hive.channel_taken() and Radio.hijacked and first.begins_with("COLEMAN:") and first.contains("#") and hive.line_left > 2.0
	var fake_sound: bool = str(Radio.pick("m2_arrival").sound) == "" or is_equal_approx(game.sounds.radio_voice.pitch_scale, game.sounds.FAKE_PITCH)
	# A line of the game's own takes its turn in the same queue.
	game.radio("mate_down", 5.0)
	var one_queue: bool = game.radio_queue.is_empty() and hive.lines.size() == 1 and str(hive.lines[0].kind) == "game" and hud.radio_label.text == first
	hive.lines.clear()
	# --- the squad among itself: who is there and on his feet, in the order written
	var viper: Teammate = null
	var scorpion: Teammate = null
	for mate: Teammate in game.team:
		if mate.look == "viper":
			viper = mate
		elif mate.look == "scorpion":
			scorpion = mate
	if viper == null or scorpion == null:
		expect(false, "Viper and Scorpion are the squad of the check")
	else:
		var said: Array[String] = []
		var shown := hud.radio_label.text
		hive.talk("m2_colonel")
		var parts: int = hive.lines.size()
		for turn in range(8):
			hive.line_left = 0.0
			game.bark_until.clear()
			await _turn(hive)
			if hud.radio_label.text != shown:
				shown = hud.radio_label.text
				said.append(shown.get_slice(":", 0))
		# While one of them says his line the other keeps small talk to himself - but not a cry for help.
		hive.talk("m2_train")
		hive.line_left = 0.0
		await _turn(hive)
		var busy: bool = shown != hud.radio_label.text and hud.radio_label.text.begins_with("SCORPION:") and hive.line_left > 0.5
		var hushed: bool = not game.bark(viper, "viper", "kill") and game.bark(viper, "viper", "down")
		hive.lines.clear()
		game.bark_until.clear()
		# Down, he says nothing; and a word that waited too long is not said at all.
		viper._go_down(Vector3.INF)
		shown = hud.radio_label.text
		hive.talk("m2_colonel")
		var alone: Array[String] = []
		for turn in range(8):
			hive.line_left = 0.0
			await _turn(hive)
			if hud.radio_label.text != shown:
				shown = hud.radio_label.text
				alone.append(shown.get_slice(":", 0))
		viper.revive(true)
		hive.talk("m2_station")
		hive.clock += HiveDirector.STALE + 1.0
		hive.line_left = 0.0
		await _turn(hive)
		var stale: bool = hive.lines.is_empty() and hud.radio_label.text == shown
		# A line of the mission waits for a call somebody of the squad is in the middle of.
		game.talk_until = 0
		var calling: bool = game.bark(scorpion, "scorpion", "reload") and hive._squad_calling()
		hive.line("m2_depot")
		hive.line_left = 0.0
		var clock_before: float = hive.clock
		for step in range(40):
			await get_tree().process_frame
			if hive.clock != clock_before:
				break
		var waited: bool = calling and hive.lines.size() == 1 and hive.call_wait > 0.0 and hud.radio_label.text == shown
		hive.lines.clear()
		stale = stale and waited
		if not (parts == 3 and said == ["VIPER", "SCORPION"] and alone == ["SCORPION"] and busy and hushed and stale):
			print("SPOKEN_SQUAD parts=%d busy=%s hushed=%s stale=%s scorpion: down=%s visible=%s health=%.0f rising=%.2f at=%s  viper: down=%s  player at=%s stage=%s alive=%d" % [parts, busy, hushed, stale, scorpion.down, scorpion.visible, scorpion.health, scorpion.rising_left, str(scorpion.global_position.snapped(Vector3.ONE * 0.1)), viper.down, str(game.player.global_position.snapped(Vector3.ONE * 0.1)), hive.stage, game.alive_count])
		expect(parts == 3 and said == ["VIPER", "SCORPION"] and alone == ["SCORPION"] and busy and hushed and stale, "The squad talks among itself in the order its lines are written; who is not there or is down says nothing, small talk waits while a line is said, a line waits for a call that is being made, and a word that comes too late is dropped (%s / %s)" % [str(said), str(alone)])
	# --- once the channel is cleared, command's words come through whole
	hive.lines.clear()
	hive.done["radio_clear"] = true
	hive.line("m2_power")
	hive.line_left = 0.0
	await _turn(hive)
	var whole: String = hud.radio_label.text
	var clean_sound: bool = str(Radio.pick("m2_power").sound) == "" or is_equal_approx(game.sounds.radio_voice.pitch_scale, 1.0)
	# Nadja over the loudspeakers, in her own ink; and nothing of all this in the game's own queue.
	hive.line("m2_n_lock")
	hive.line_left = 0.0
	await _turn(hive)
	var speakers: bool = hud.radio_label.text.begins_with("NADJA:") and hud.radio_label.get_theme_color("font_color").is_equal_approx(HiveDirector.INK.nadja)
	if not (taken and fake_sound and one_queue and clean_sound and speakers and game.radio_queue.is_empty()):
		print("SPOKEN taken=%s fake_sound=%s one_queue=%s clean_sound=%s speakers=%s queue=%d first=%s whole=%s now=%s" % [taken, fake_sound, one_queue, clean_sound, speakers, game.radio_queue.size(), first, whole, hud.radio_label.text])
	expect(taken and fake_sound and one_queue and not hive.channel_taken() and whole.begins_with("COLEMAN:") and not whole.contains("#") and clean_sound and speakers and game.radio_queue.is_empty(), "Until the channel is cleared at the station command's lines come through a taken channel, after it whole; the game's own radio lines wait in the same queue, and Nadja speaks over the loudspeakers")
	# --- the new calls of the squad: a word for a good shot, the leader down, a pack
	if viper != null and scorpion != null:
		var player: Survivor = game.player
		var map := game.cabin as HiveMap
		hive.set_process(false)
		hive.lines.clear()
		_wipe_all(game)
		await frames(2)
		game.talk_until = 0
		game.round_called = true
		# Scorpion stands by the survivor, Viper has been sent far off.
		viper.order = "hold"
		viper.hold_point = map.points.forecourt
		viper.global_position = map.points.forecourt
		scorpion.global_position = player.global_position + Vector3(1.5, 0, 1.0)
		var beast: Infected = game.spawn_enemy("mauler")
		beast.position = player.global_position + Vector3(0, 0.08, -9.0)
		var freak: Infected = game.spawn_enemy("striker")
		freak.position = player.global_position + Vector3(2.0, 0.08, -9.0)
		game.bark_until.clear()
		var plain: bool = not game.praise(beast, false, true)
		var praised: bool = game.praise(beast, true, true) and game.bark_until.has("call_praise")
		var again: bool = not game.praise(beast, true, true)
		game.bark_until.clear()
		var special: bool = game.praise(freak, false, true)
		game.bark_until.clear()
		scorpion.down = true
		var nobody: bool = not game.praise(freak, true, true)
		scorpion.down = false
		_wipe_all(game)
		await frames(2)
		expect(plain and praised and again and special and nobody and Radio.bark("phantom", "praise").size() > 0 and Radio.bark("main", "praise").is_empty(), "Whoever of the squad stands near has a word for a shot to the head or a special infected brought down by the survivor - not for an ordinary kill, not twice in a row, and nobody from far off")
		# The survivor goes down: the one who comes for him says so, once.
		game.bark_until.clear()
		player.go_down()
		for turn in range(40):
			await get_tree().physics_frame
			if game.bark_until.has("call_leader_down"):
				break
		var coming: bool = game.bark_until.has("call_leader_down") and scorpion.leader_called and not viper.leader_called and game.rescuer() == scorpion
		player.get_up()
		player.health = 100.0
		await get_tree().physics_frame
		await get_tree().physics_frame
		# A pack around one of the squad: he says so, and the squad not again for a while.
		game.bark_until.clear()
		for index in range(Teammate.HORDE_COUNT):
			var one: Infected = game.spawn_enemy("mauler")
			one.position = scorpion.global_position + Vector3(cos(index * 1.05) * 4.0, 0.08, sin(index * 1.05) * 4.0)
		for turn in range(120):
			await get_tree().physics_frame
			if game.bark_until.has("call_horde"):
				break
		var packed: bool = game.bark_until.has("call_horde") and scorpion.crowd >= Teammate.HORDE_COUNT and not game.squad_says(scorpion, "horde", Teammate.HORDE_PAUSE)
		_wipe_all(game)
		viper.order = "follow"
		expect(coming and not scorpion.leader_called and packed and Radio.BARKS.has("low_ammo") and Radio.BARKS.leader_down.has("ghost"), "When the survivor goes down the one who comes for him calls it out, once; a pack around one of the squad is called out, and not again right away")
		# The squad's small talk is rationed: after one call the others keep quiet a while, the
		# same voice does not say the same thing again soon, and a cry for help still comes.
		game.sounds.stop_all()
		game.bark_until.clear()
		game.talk_until = 0
		var first_call: bool = game.bark(scorpion, scorpion.look, "kill")
		var kept_quiet: bool = not game.bark(viper, viper.look, "reload")
		var cried: bool = game.bark(viper, viper.look, "down")
		var rest_ms: int = int(game.bark_until.get("quiet_%d_kill" % scorpion.get_instance_id(), 0)) - Time.get_ticks_msec()
		game.bark_until.erase(scorpion.get_instance_id())
		game.bark_until.erase("quiet_squad")
		game.bark_until.erase("quiet_%d" % scorpion.get_instance_id())
		var no_repeat: bool = not game.bark(scorpion, scorpion.look, "kill")
		game.bark_until.clear()
		expect(first_call and kept_quiet and cried and no_repeat and rest_ms > int(float(game.CALL_REST.kill) * 1000.0) - 500, "The squad calls things out seldom: after one call the others keep quiet, the same word comes again only after a long while, a cry for help comes all the same")
		hive.set_process(true)
	# --- the arrival is filmed: what command says meanwhile is read on the lower bar
	game.story_in_checks = true
	game.radio_queue.clear()
	game.radio_busy = 0.0
	game.start_run()
	await frames(3)
	await _turn(hive)
	await _turn(hive)
	var filmed: bool = hive.intro_left > 0.0 and not hud.play_ui.visible and is_instance_valid(hive.caption) and hive.caption.text.begins_with("COLEMAN:") and hive.caption.text == hud.radio_label.text
	hive._end_intro()
	await frames(2)
	expect(filmed and not is_instance_valid(hive.caption) and hud.play_ui.visible and hud.radio_left >= 3.0 and game.player.controlled, "While the arrival at the villa is filmed, command's first words are read on the lower bar of the picture, and after it on the radio's panel for long enough")
	game.story_in_checks = false
	Radio.hijacked = false
	await _company(game)
	await _station_kinds(game)
	await _banter(game)
	game.return_to_menu()
	await frames(2)
	profile.mission = kept_mission
	game.team_enabled = false
	game.start_run()
	await frames(2)

## The checks of v0.79 on their own (--only=v079): the kinds of the station, the small talk.
func _v079(game: Node3D) -> void:
	game.story_in_checks = false
	game.profile.mission = 2
	await _station_kinds(game)
	await _banter(game)

## How the train at the station is got going (v0.79): drawn per night by the host, one of
## three kinds - and what there is to do, what is said and when the train leaves fit it.
func _station_kinds(game: Node3D) -> void:
	var hive: HiveDirector = game.hive
	var profile: Profile = game.profile
	var kept_squad: Array = profile.squad.duplicate()
	var kept_company: String = profile.company
	var bots_were: bool = game.team_enabled
	profile.company = "fireteam"
	profile.squad = ["viper", "scorpion"]
	game.team_enabled = true
	var failed: Array[String] = []
	for kind: String in ["fuses", "fuel", "ready", "both"]:
		hive.station_wanted = kind
		game.radio_queue.clear()
		game.radio_busy = 0.0
		game.start_run()
		await frames(3)
		await _turn(hive)
		hive.lines.clear()
		hive._enter("deal")
		var cues: Array = hive.lines.map(func(entry: Dictionary) -> String: return str(entry.get("cue", "")))
		var told: bool = hive.station_kind() == kind and (cues.has("m2_s_" + kind) if kind != "both" else not cues.any(func(cue: String) -> bool: return cue.begins_with("m2_s_")))
		told = told and hive.goal == str(HiveDirector.DEAL_GOALS.get(kind, HiveDirector.STAGES.deal[1]))
		await frames(3)
		var fuses_there: bool = hive.fuse_boxes.size() == HiveDirector.FUSES.size()
		var fuel_there: bool = hive.fuel_cans.size() == HiveDirector.FUEL.size()
		var things: bool = fuses_there == (kind in ["fuses", "both"]) and fuel_there == (kind in ["fuel", "both"])
		things = things and (hive._fuse_near(hive.fuse_stand(0)) >= 0) == fuses_there and (hive._can_near(hive.fuel_at(0), "host") >= 0) == fuel_there
		# (v0.93) Only the marks of what this night asks for: fuses or fuel, not both.
		var words: Array = hive.markers().map(func(mark: Dictionary) -> String: return str(mark.get("text", "")))
		var marked: bool = words.has("SICHERUNG") == (kind in ["fuses", "both"]) and words.has("BENZIN") == (kind in ["fuel", "both"])
		hive.lines.clear()
		hive.done["power_said"] = true
		hive._enter("hold")
		cues = hive.lines.map(func(entry: Dictionary) -> String: return str(entry.get("cue", "")))
		var said: bool = cues.has(str(HiveDirector.POWER_LINES.get(kind, "m2_power"))) and (cues.has("m2_r_phantom") == (kind == "ready"))
		# (A train that stood ready pulls out within seconds.)
		var start: float = hive.progress
		await frames(30)
		var paced: bool = kind != "ready" or (hive.progress - start > 0.025 and hive.progress < 0.2)
		hive.progress = 1.0
		await frames(3)
		var waits: bool = hive.stage == ("board" if kind == "ready" else "hold")
		if kind in ["fuses", "both"]:
			for index in range(HiveDirector.FUSES.size()):
				hive.done["fuse_%d" % index] = true
		if kind in ["fuel", "both"]:
			for index in range(HiveDirector.FUEL_NEEDED):
				hive.done["can_%d" % index] = "in"
		hive.progress = 1.0
		await frames(3)
		var leaves: bool = hive.stage in ["board", "ride"]
		if not (told and things and marked and said and paced and waits and leaves):
			failed.append("%s told=%s things=%s marked=%s said=%s paced=%s waits=%s leaves=%s stage=%s cues=%s" % [kind, told, things, marked, said, paced, waits, leaves, hive.stage, str(cues)])
	hive.station_wanted = ""
	profile.squad = kept_squad
	profile.company = kept_company
	game.team_enabled = bots_were
	if not failed.is_empty():
		print("STATION ", " | ".join(PackedStringArray(failed)))
	expect(failed.is_empty(), "The station's train is got going one of three ways, drawn for the night: its fuses (no fuel, it leaves only with all three on), its fuel (no fuses), or it stands ready and pulls out within seconds while those who stay say over the radio that they hold the platform - each told by an operator and by command; the station of v0.78 is kept for the checks")

## The companions' small talk (v0.79): exchanges of two to four lines for every pair of them,
## none twice before the others, said when it is quiet - in the facility through the
## director's queue, on the farm from the banter itself.
func _banter(game: Node3D) -> void:
	var hive: HiveDirector = game.hive
	var talks: Dictionary = SquadBanter.all_talks()
	var by_pair := {}
	var shaped := true
	for id: String in talks:
		var pair := SquadBanter.pair_of(id)
		by_pair[pair] = int(by_pair.get(pair, 0)) + 1
		var lines: Array = talks[id]
		shaped = shaped and lines.size() >= 2 and lines.size() <= 4
		for entry: Array in lines:
			shaped = shaped and pair.split("_").has(str(entry[0])) and Radio.BARKS.has(str(entry[1]))
	var squad_pairs: bool = int(by_pair.get("scorpion_viper", 0)) >= 8 and int(by_pair.get("raven_scorpion", 0)) >= 8 and int(by_pair.get("raven_viper", 0)) >= 8
	var every_pair := true
	for a in HiveVoice.MATES:
		for b in HiveVoice.MATES:
			if str(a) < str(b):
				every_pair = every_pair and int(by_pair.get("%s_%s" % [a, b], 0)) >= 2
	# No exchange twice before the pair has had all of its own.
	var banter: SquadBanter = game.banter
	SquadBanter.heard.clear()
	var picked: Array = []
	# (On the farm five of theirs fit: those for anywhere, and the one of the farm.)
	for i in range(5):
		var id := banter.choose("viper", "scorpion", "m1")
		if id != "":
			SquadBanter.heard[id] = true
			picked.append(id)
	var fresh: bool = picked.size() == 5
	var distinct := fresh
	for id in picked:
		distinct = distinct and picked.count(id) == 1
	SquadBanter.heard.clear()
	# In the facility: queued for the director, heard and read in turn.
	var kept_squad: Array = game.profile.squad.duplicate()
	var kept_company: String = game.profile.company
	game.profile.squad = ["viper", "raven"]
	game.profile.company = "fireteam"
	game.team_enabled = true
	hive.resume_at = "terminal"
	game.start_run()
	await frames(3)
	hive._clear_enemies()
	hive.lines.clear()
	hive.line_left = -10.0
	game.radio_queue.clear()
	game.radio_busy = 0.0
	game.talk_until = 0
	for mate: Teammate in game.team:
		mate.global_position = game.player.global_position + Vector3(1.5, 0, 0)
	banter.eager = true
	var queued: Array = []
	for i in range(20):
		await get_tree().process_frame
		queued = hive.lines.filter(func(entry: Dictionary) -> bool: return bool(entry.get("banter", false)))
		if not queued.is_empty():
			break
	var in_hive: bool = queued.size() >= 2 and queued.all(func(entry: Dictionary) -> bool: return str(entry.cue).begins_with("bt_raven_viper_") and str(entry.who) in ["viper", "raven"])
	banter.eager = false
	var shown := ""
	if in_hive:
		hive.line_left = 0.0
		await _turn(hive)
		shown = game.hud.radio_label.text
		in_hive = shown.begins_with("VIPER:  ") or shown.begins_with("RAVEN:  ")
	# On the farm, between two rounds.
	hive.lines.clear()
	game.return_to_menu()
	await frames(2)
	var kept_mission: int = game.profile.mission
	game.profile.mission = 1
	game.start_run()
	await frames(3)
	game.radio_queue.clear()
	game.radio_busy = 0.0
	game.talk_until = 0
	for mate: Teammate in game.team:
		mate.global_position = game.player.global_position + Vector3(1.5, 0, 0)
	banter.eager = true
	var on_farm := false
	for i in range(60):
		await get_tree().process_frame
		if not banter.playing.is_empty() or game.hud.radio_label.text.begins_with("RAVEN:  ") or game.hud.radio_label.text.begins_with("VIPER:  "):
			on_farm = SquadBanter.heard.keys().any(func(id: String) -> bool: return id.begins_with("raven_viper_"))
			break
	banter.eager = false
	banter.playing.clear()
	game.return_to_menu()
	await frames(2)
	game.profile.mission = kept_mission
	game.profile.squad = kept_squad
	game.profile.company = kept_company
	if not (shaped and squad_pairs and every_pair and distinct and in_hive and on_farm):
		print("BANTER shaped=%s squad_pairs=%s every_pair=%s fresh=%s distinct=%s in_hive=%s on_farm=%s pairs=%s picked=%s shown=%s" % [shaped, squad_pairs, every_pair, fresh, distinct, in_hive, on_farm, str(by_pair), str(picked), shown])
	expect(shaped and squad_pairs and every_pair and distinct and in_hive and on_farm, "The companions talk among themselves when it is quiet: %d exchanges of two to four lines, at least eight for each pair of the squad and two for every other pair of the six, none twice before the others, queued in the facility and said on the farm" % talks.size())
	# (v0.93) Every pair opens a night with its own exchange, once; and a call comes again
	# only after all its other variants were heard in that night.
	SquadBanter.heard.clear()
	SquadBanter.night_pairs.clear()
	var openers := true
	for a in HiveVoice.MATES:
		for b in HiveVoice.MATES:
			if str(a) < str(b):
				var first := banter.choose(str(a), str(b), "m1")
				openers = openers and (SquadBanter.TAGS.get(first, []) as Array).has("start")
				SquadBanter.night_pairs[SquadBanter.pair_of(first)] = true
				var later := banter.choose(str(a), str(b), "m1")
				openers = openers and later != "" and not (SquadBanter.TAGS.get(later, []) as Array).has("start")
	SquadBanter.night_pairs.clear()
	SquadBanter.heard.clear()
	Radio.new_night()
	var kills: Array = []
	for i in range((Radio.BARKS["kill"]["viper"] as Array).size()):
		if Radio._sound("viper", "kill", i) != "":
			kills.append(i)
	var said_kills := {}
	for i in range(kills.size()):
		Radio.bark("viper", "kill")
		said_kills[int(Radio.last["viper/kill"])] = true
	var round_whole: bool = said_kills.size() == kills.size()
	Radio.new_night()
	if not (openers and round_whole):
		print("BANTER_V093 openers=%s round_whole=%s (%d of %d)" % [openers, round_whole, said_kills.size(), kills.size()])
	expect(openers and round_whole, "Every pair of the six opens a night with an exchange of its own (and never again that night), and a call says all %d of its variants before one comes twice" % kills.size())

## Who goes on from the station of the second mission (v0.29): the squad, or two of the
## three operators, chosen in the main menu. Whoever stays or goes says why.
func _company(game: Node3D) -> void:
	var hive: HiveDirector = game.hive
	var hud: SurvivalHUD = game.hud
	var profile: Profile = game.profile
	var kept: String = profile.company
	var kept_squad: Array = profile.squad.duplicate()
	# --- the picker (v0.79): two of the squad, the plain men and the operators are ticked on
	# the page that starts a game while bots come along; an operator joins at the station of
	# the second mission and is greyed out on the other maps; the page still fits the screen.
	var kept_picks: Array = profile.picks.duplicate()
	profile.squad = ["viper", "scorpion"]
	profile.picks = ["viper", "scorpion"]
	profile.settle_picks()
	profile.mission = 2
	var bots_were: bool = game.team_enabled
	game.team_enabled = true
	game.return_to_menu()
	hud.show_menu("play")
	await frames(2)
	var chips := {}
	var bottom := 0.0
	for node in hud.modal.find_children("Pick_*", "Button", true, false):
		chips[str(node.name).trim_prefix("Pick_")] = node
		bottom = maxf(bottom, (node as Button).get_global_rect().end.y)
	var all_there: bool = chips.size() == Profile.CANDIDATES.size() and (chips.viper as Button).text.begins_with("✓") and not (chips.havoc as Button).disabled
	hud._pick_companion("havoc")
	await frames(1)
	var one_op: bool = profile.picks == ["scorpion", "havoc"] and profile.company == "havoc" and profile.squad == ["scorpion", "viper"] and profile.goer() == "scorpion"
	hud._pick_companion("ghost")
	var two_ops: bool = profile.picks == ["havoc", "ghost"] and profile.company == "havoc_ghost" and profile.squad == ["scorpion", "viper"] and profile.goer() == ""
	hud._pick_companion("raven" if profile.unlocked("raven") else "viper")
	hud._pick_companion("scorpion")
	var squad_only: bool = profile.company == "fireteam" and profile.squad == profile.picks
	profile.mission = 1
	hud.show_menu("play")
	await frames(1)
	var greyed := false
	for node in hud.modal.find_children("Pick_havoc", "Button", true, false):
		greyed = (node as Button).disabled
	profile.mission = 2
	game.team_enabled = bots_were
	hud.show_menu("main")
	# (A file from before v0.79: its company's operators are the picks, its squad walks to the station.)
	var old := Profile.new()
	old.stored = false
	old.read({"squad": ["viper", "raven"], "company": "phantom_havoc", "totals": {"victories": 1}})
	var understood: bool = Profile.known_company("operators") == "phantom_havoc" and Profile.known_company("") == "fireteam" and Profile.known_company("havoc") == "havoc" and Profile.pair_of("havoc_ghost") == ["havoc", "ghost"] and Profile.pair_of("fireteam").is_empty() and old.picks == ["phantom", "havoc"] and old.squad == ["viper", "raven"] and old.company == "phantom_havoc"
	if not (all_there and one_op and two_ops and squad_only and greyed and understood):
		print("PICKER all=%s one=%s two=%s squad=%s greyed=%s understood=%s picks=%s squad=%s company=%s" % [all_there, one_op, two_ops, squad_only, greyed, understood, str(profile.picks), str(profile.squad), profile.company])
	expect(all_there and one_op and two_ops and squad_only and greyed and understood and bottom > 300.0 and bottom <= hud.get_viewport().get_visible_rect().size.y, "The page that starts a game ticks two companions: one operator joins at the station in the place of one of the squad who walks there, two take both places, the operators are greyed out on the first map, a choice of an older version is understood, and the page fits the screen (it ends at %d of %d)" % [int(bottom), int(hud.get_viewport().get_visible_rect().size.y)])
	profile.picks = kept_picks
	profile.squad = kept_squad.duplicate()
	profile.company = kept
	# --- the squad goes on: the three operators say why they stay, and Ghost keeps the relay
	var read: Array[String] = await _settle(game, "fireteam", ["viper", "scorpion"])
	var plain: bool = _in_order(read, [["phantom", "m2_p_tunnel"], ["havoc", "m2_a_havoc"], ["ghost", "m2_a_ghost"], ["viper", "m2_a_viper"], ["scorpion", "m2_a_scorpion"], ["coleman", "m2_a_coleman"]])
	plain = plain and _looks(game.team) == ["viper", "scorpion"] and hive.puppets.is_empty() and hive.stayed.is_empty() and _posts(hive) == ["ghost:relay"]
	# --- Phantom and Havoc go: Ghost stays on the relay, the squad says why it holds the station
	read = await _settle(game, "phantom_havoc", ["viper", "scorpion"])
	var first: bool = _in_order(read, [["phantom", "m2_p_join"], ["phantom", "m2_b_phantom"], ["havoc", "m2_b_havoc"], ["ghost", "m2_a_ghost"], ["viper", "m2_b_viper"], ["scorpion", "m2_b_scorpion"], ["coleman", "m2_b_coleman"]])
	var armed := true
	for mate: Teammate in game.team:
		armed = armed and not mate.unarmed and game.survivors.has(mate) and mate.label == str(Radio.NAMES[mate.look]) and mate.name_tag.visible
	var out_of_it := true
	for leaver: Dictionary in hive.leavers:
		var stayer: Teammate = leaver.node
		# (v0.86: who keeps the relay on the platform stays armed; who goes into the tunnel is not.)
		out_of_it = out_of_it and stayer.unarmed != bool(leaver.keep) and not game.team.has(stayer) and not game.survivors.has(stayer) and str(stayer.order) == "hold" and not stayer.name_tag.visible
	first = first and _looks(game.team) == ["phantom", "havoc"] and armed and out_of_it and game.team[1].gun == Teammate.GUNS.shotgun and game.extra_guns() == 2 and hive.stayed == ["viper", "scorpion"] and _posts(hive) == ["viper:tunnel", "scorpion:tunnel", "ghost:relay"] and hive.puppets.is_empty()
	# Later only the one who stayed calls over the radio.
	hive.lines.clear()
	var before_calls: String = hud.radio_label.text
	hive.line("m2_p_alive")
	hive.line("m2_h_tunnel")
	hive.line_left = 0.0
	await _turn(hive)
	var silent: bool = hud.radio_label.text == before_calls and hive.lines.is_empty()
	hive.line("m2_g_list")
	hive.line_left = 0.0
	await _turn(hive)
	silent = silent and _is(hud.radio_label.text, "ghost", "m2_g_list")
	# The squad is gone once it has reached the tunnel; when the doors of the train open
	# Viper calls a last word over from there; and once the train has left nobody is seen.
	for leaver: Dictionary in hive.leavers:
		(leaver.node as Teammate).global_position = (leaver.node as Teammate).hold_point
	hive.line_left = 0.0
	await _turn(hive)
	await _turn(hive)
	var gone: bool = _posts(hive) == ["ghost:relay"]
	hive.lines.clear()
	hive._enter("board")
	read.clear()
	var shown: String = hud.radio_label.text
	for turn in range(6):
		hive.line_left = 0.0
		await _turn(hive)
		if hud.radio_label.text != shown:
			shown = hud.radio_label.text
			read.append(shown)
	var parting: bool = read.size() == 2 and _is(read[0], "coleman", "m2_board") and _is(read[1], "viper", "m2_stay")
	hive._station_left()
	await frames(2)
	gone = gone and hive.leavers.is_empty() and hive.puppets.is_empty()
	# A companion who goes down gets up again by himself: none of them dies.
	var rises := false
	if game.team.size() == 2:
		var fallen: Teammate = game.team[1]
		fallen._go_down(Vector3.INF)
		fallen.down_left = 0.05
		for turn in range(30):
			await get_tree().physics_frame
			if not fallen.down:
				break
		rises = not fallen.down and fallen.health > 0.0
	if not (plain and first and silent and gone and parting and rises):
		print("COMPANY plain=%s first=%s silent=%s gone=%s parting=%s rises=%s posts=%s read=%s" % [plain, first, silent, gone, parting, rises, str(_posts(hive)), str(read)])
	expect(plain and first and silent and gone and parting and rises, "When the squad goes on, the three operators say why they stay and Ghost keeps the relay; when Phantom and Havoc go, they are the survivor's two companions, armed like the squad, Ghost stays on the relay and is the only one who calls later, the squad says why it holds the station, leaves the fight, and Viper calls a last word when the doors of the train open")
	# --- the other two pairs, with Raven in the squad: she keeps the relay when Ghost goes
	read = await _settle(game, "phantom_ghost", ["scorpion", "raven"])
	var second: bool = _in_order(read, [["phantom", "m2_p_join"], ["phantom", "m2_b_phantom"], ["ghost", "m2_b_ghost"], ["havoc", "m2_a_havoc"], ["scorpion", "m2_b_scorpion"], ["raven", "m2_b_raven"], ["coleman", "m2_b_coleman"]])
	second = second and _looks(game.team) == ["phantom", "ghost"] and _posts(hive) == ["scorpion:tunnel", "raven:relay"] and hive.puppets.is_empty()
	read = await _settle(game, "havoc_ghost", ["viper", "scorpion"])
	var third: bool = _in_order(read, [["havoc", "m2_c_havoc"], ["ghost", "m2_b_ghost"], ["havoc", "m2_b_havoc"], ["phantom", "m2_c_phantom"], ["viper", "m2_b_viper"], ["scorpion", "m2_b_scorpion"], ["coleman", "m2_b_coleman"]])
	third = third and _looks(game.team) == ["havoc", "ghost"] and _posts(hive) == ["viper:tunnel", "scorpion:tunnel"] and hive.puppets.is_empty()
	# When Ghost keeps the relay himself, Raven has her other word for staying.
	read = await _settle(game, "phantom_havoc", ["viper", "raven"])
	var other: bool = _in_order(read, [["phantom", "m2_p_join"], ["phantom", "m2_b_phantom"], ["havoc", "m2_b_havoc"], ["ghost", "m2_a_ghost"], ["viper", "m2_b_viper"], ["raven", "m2_stay"], ["coleman", "m2_b_coleman"]])
	other = other and _posts(hive) == ["viper:tunnel", "raven:tunnel", "ghost:relay"]
	if not (second and third and other):
		print("COMPANY second=%s third=%s other=%s posts=%s read=%s" % [second, third, other, str(_posts(hive)), str(read)])
	expect(second and third and other, "Whichever two of the operators go, the talk fits: Phantom and Ghost go and Havoc stays for the tunnel, Havoc and Ghost go and Phantom stays for it, and Raven keeps the relay when Ghost goes - or has another word when he keeps it himself")
	# --- one operator alone (v0.79): he says he comes along, the two others why they stay,
	# the one of the squad who walked to the station in his place says he holds it, the one
	# who was picked has a word for him, and command one for all; with Ghost gone Raven keeps
	# the relay.
	profile.picks = ["scorpion", "havoc"]
	read = await _settle(game, "havoc", ["scorpion", "viper"])
	var single: bool = _in_order(read, [["havoc", "m2_d_havoc"], ["phantom", "m2_p_tunnel"], ["ghost", "m2_a_ghost"], ["viper", "m2_d_stay"], ["scorpion", "m2_d_go"], ["coleman", "m2_d_coleman"]])
	single = single and _looks(game.team) == ["scorpion", "havoc"] and _posts(hive) == ["viper:tunnel", "ghost:relay"] and hive.stayed == ["viper"] and game.team[1].slot == Vector3(2.2, 0, 2.6)
	var single_read := read.duplicate()
	profile.picks = ["viper", "ghost"]
	read = await _settle(game, "ghost", ["viper", "raven"])
	var relay: bool = _in_order(read, [["ghost", "m2_d_ghost"], ["phantom", "m2_p_tunnel"], ["havoc", "m2_a_havoc"], ["raven", "m2_b_raven"], ["viper", "m2_d_go"], ["coleman", "m2_d_coleman"]])
	relay = relay and _looks(game.team) == ["viper", "ghost"] and _posts(hive) == ["raven:relay"]
	if not (single and relay):
		print("COMPANY single=%s relay=%s posts=%s team=%s read=%s / %s" % [single, relay, str(_posts(hive)), str(_looks(game.team)), str(single_read), str(read)])
	expect(single and relay, "With one operator picked he joins at the station in the place of the one of the squad who walked there, the others say why they stay, and the talk fits who stays: Viper holds the platform when Havoc goes with Scorpion, Raven keeps the relay when Ghost goes with Viper")
	profile.picks = ["viper", "scorpion"]
	# --- the train is brought up while they are still talking: command's word about it
	# comes first, they talk on over it, and nobody is gone before he has said his part
	profile.company = "fireteam"
	profile.squad = ["viper", "scorpion"]
	game.radio_queue.clear()
	game.radio_busy = 0.0
	game.start_run()
	await frames(3)
	await _turn(hive)
	hive.lines.clear()
	hive._enter("deal")
	for turn in range(120):
		if hive.stage == "power":
			break
		hive.line_left = 0.0
		hive.hold_left = 0.0
		await _turn(hive)
	var waiting: int = hive.lines.size()
	hive._enter("hold")
	var at_once: bool = hive.stage == "hold" and hive.done.has("parted") and waiting >= 2 and str(hive.lines[0].get("cue", "")) == "m2_power" and hive.puppets.size() == 2 and _posts(hive) == ["ghost:relay"]
	for puppet: Dictionary in hive.puppets:
		(puppet.node as Node3D).global_position = puppet.goal
	hive.line_left = 0.0
	await _turn(hive)
	# (v0.94: who stays has said why before command came back; only command's word on it is left.)
	var power_first: bool = _is(hud.radio_label.text, "coleman", "m2_power")
	read.clear()
	shown = hud.radio_label.text
	for turn in range(60):
		if hive.lines.is_empty() and hive.puppets.is_empty():
			break
		hive.line_left = 0.0
		await _turn(hive)
		if hud.radio_label.text != shown:
			shown = hud.radio_label.text
			read.append(shown)
	var talked_on: bool = _in_order(read, [["coleman", "m2_a_coleman"]]) and hive.puppets.is_empty() and hive.stage == "hold"
	if not (at_once and power_first and talked_on):
		print("COMPANY at_once=%s power_first=%s talked_on=%s waiting=%d read=%s" % [at_once, power_first, talked_on, waiting, str(read)])
	expect(at_once and power_first and talked_on, "The train can be brought up while they are still talking it over: the roads part at once, command's word about the train is the next thing said, the talk goes on over the fight, and the two who walk into the tunnel are not gone before they have said their part")
	# --- brought up at once, as soon as the operators come: nobody waits for the talk. The
	# roads part when command has got to the train, and his word about it comes after his
	# first words of his own, not in the taken channel.
	game.radio_queue.clear()
	game.radio_busy = 0.0
	game.start_run()
	await frames(3)
	await _turn(hive)
	hive.lines.clear()
	hive._enter("deal")
	var booth_open: bool = hive.use_key == "booth"
	hive._enter("hold")
	var cues: Array = hive.lines.map(func(entry: Dictionary) -> String: return str(entry.get("cue", "")))
	var in_order: bool = cues.find("m2_power") == cues.find("m2_truth") + 1 and cues.find("m2_truth") > 0
	var not_yet: bool = hive.stage == "hold" and not hive.done.has("parted")
	for turn in range(240):
		if hive.done.has("parted") and hive.lines.is_empty() and hive.puppets.is_empty():
			break
		hive.line_left = 0.0
		hive.hold_left = 0.0
		for puppet: Dictionary in hive.puppets:
			if bool(puppet.leaving) and is_instance_valid(puppet.node):
				(puppet.node as Node3D).global_position = puppet.goal
		await _turn(hive)
	var parted_later: bool = hive.done.has("parted") and hive.stage == "hold" and not hive.channel_taken()
	if not (booth_open and in_order and not_yet and parted_later):
		print("COMPANY early booth=%s order=%s not_yet=%s parted=%s cues=%s" % [booth_open, in_order, not_yet, parted_later, str(cues)])
	expect(booth_open and in_order and not_yet and parted_later, "The control room can be used as soon as the operators come: the train comes up while they talk, command's word about it waits for his own voice, and the roads part once he has spoken")
	# --- a night taken up behind the station begins with the chosen two, before it with the squad
	profile.company = "havoc_ghost"
	hive.resume_at = "terminal"
	game.start_run()
	await frames(3)
	var resumed: Array[String] = _looks(game.team)
	var counted: bool = game.team.size() == 2 and game.survivors.has(game.team[0]) and hive.leavers.is_empty()
	# (A choice kept by v0.25 to v0.28, when all three came along, is Phantom and Havoc.)
	profile.company = "operators"
	hive.resume_at = "descent"
	game.start_run()
	await frames(3)
	expect(resumed == ["havoc", "ghost"] and counted and _looks(game.team) == ["viper", "scorpion"] and hive.company == "phantom_havoc" and hive.pair == ["phantom", "havoc"], "Taken up behind the station the night begins with the two chosen operators at the survivor's side, taken up before it with the squad")
	profile.company = kept
	profile.squad = kept_squad
	Radio.hijacked = false

## A night of the second mission in which the talk at the station is played for one choice
## of company and one squad, every line over as soon as it has begun, until the roads have
## parted. Returns what was read on the radio's panel, in its order.
func _settle(game: Node3D, company: String, squad: Array) -> Array[String]:
	var hive: HiveDirector = game.hive
	var hud: SurvivalHUD = game.hud
	game.profile.company = company
	game.profile.squad = squad
	game.team_enabled = true
	game.radio_queue.clear()
	game.radio_busy = 0.0
	game.start_run()
	await frames(3)
	await _turn(hive)
	hive.lines.clear()
	hive._enter("deal")
	var read: Array[String] = []
	var shown: String = hud.radio_label.text
	for turn in range(240):
		if hive.done.has("parted") and hive.lines.is_empty() and hive.puppets.is_empty():
			break
		hive.line_left = 0.0
		hive.hold_left = 0.0
		for puppet: Dictionary in hive.puppets:
			if bool(puppet.leaving) and is_instance_valid(puppet.node):
				(puppet.node as Node3D).global_position = puppet.goal
		await _turn(hive)
		if hud.radio_label.text != shown:
			shown = hud.radio_label.text
			read.append(shown)
	return read

## What stands on the radio's panel when a speaker says the first variant of a line.
func _words(speaker: String, cue: String) -> String:
	var variants: Array = Radio.BARKS[cue][speaker] if Radio.BARKS.has(cue) and (Radio.BARKS[cue] as Dictionary).has(speaker) else Radio.LINES[cue][1]
	return "%s:  %s" % [Radio.NAMES[speaker], variants[0]]

## Whether a text on the radio's panel is what the speaker says in this cue: any of its takes
## (the picker chooses among them).
func _is(text: String, speaker: String, cue: String) -> bool:
	var variants: Array = Radio.BARKS[cue][speaker] if Radio.BARKS.has(cue) and (Radio.BARKS[cue] as Dictionary).has(speaker) else Radio.LINES[cue][1]
	for variant: String in variants:
		if text == "%s:  %s" % [Radio.NAMES[speaker], variant]:
			return true
	return false

## Whether these lines ([speaker, cue] each) were read in this order (others may come between),
## the last of them last of all.
func _in_order(read: Array[String], parts: Array) -> bool:
	if parts.is_empty() or read.is_empty() or not _is(read[read.size() - 1], str(parts[-1][0]), str(parts[-1][1])):
		return false
	var at := 0
	for text: String in read:
		if at < parts.size() and _is(text, str(parts[at][0]), str(parts[at][1])):
			at += 1
	return at == parts.size()

## Whether what was read ends with these lines ([speaker, cue] each), in this order.
func _tail(read: Array[String], parts: Array) -> bool:
	if read.size() < parts.size():
		return false
	for index in range(parts.size()):
		if not _is(read[read.size() - parts.size() + index], str(parts[index][0]), str(parts[index][1])):
			return false
	return true

func _looks(team: Array) -> Array[String]:
	var looks: Array[String] = []
	for mate: Teammate in team:
		looks.append(mate.look)
	return looks

## Who stays at the station and where his post is: "look:relay" or "look:tunnel".
func _posts(hive: HiveDirector) -> Array[String]:
	var posts: Array[String] = []
	for leaver: Dictionary in hive.leavers:
		if is_instance_valid(leaver.node):
			var stayer: Teammate = leaver.node
			var relay: bool = stayer.hold_point.distance_to(hive._point("radio")) < 0.5
			posts.append("%s:%s" % [stayer.look, "relay" if relay and bool(leaver.keep) else ("tunnel" if stayer.hold_point.distance_to(hive._point("ops_from")) < 3.0 and not bool(leaver.keep) else "?")])
	return posts


func map_point(game: Node3D, id: String) -> Vector3:
	return (game.cabin as HiveMap).points[id]

## What came with v0.7: voices, the C.R.U., six more weapons, more errands, skins.
func _newer(game: Node3D) -> void:
	var cabin: CabinMap = game.cabin
	var mission: MissionDirector = game.mission
	# This block measures a solo squad size and the first bark, even when run after others.
	game.team_enabled = false
	game.bark_until.clear()
	# --- voices
	var opening := Radio.pick("mission_start")
	expect(str(opening.sound) != "" and ResourceLoader.exists(str(opening.sound)) and opening.name == "COLEMAN", "Coleman's radio lines are recorded")
	# For this check only the first variant of the cue counts as recorded.
	var horde: Array = Radio.LINES.round_horde[1]
	var hidden: Array = []
	for i in range(1, horde.size()):
		hidden.append("%s%s/round_horde_%d.ogg" % [Radio.VOICE_FOLDER, str(Radio.LINES.round_horde[0]), i + 1])
		Radio.known[hidden[-1]] = false
	var same := true
	for i in range(8):
		same = same and str(Radio.pick("round_horde").text) == str(horde[0])
	for path in hidden:
		Radio.known.erase(path)
	expect(horde.size() > 1 and same, "A cue with one recorded variant is never read from another one")
	expect(str(Radio.bark("viper", "reload").sound) != "" and str(Radio.bark("scorpion", "kill").sound) != "" and str(Radio.bark("cru", "contact").sound) != "" and Radio.bark("main", "reload").is_empty(), "The squad and the C.R.U. have recorded calls")
	game.start_run()
	game.radio_queue.clear()
	game.radio_busy = 0.0
	game._say("round_begin")
	game._say("round_clear")
	expect(game.radio_queue.size() == 1 and game.radio_busy > 1.0, "A radio line waits until the one before is over")
	game._run_radio(60.0)
	expect(game.radio_queue.is_empty(), "A waiting radio line follows when the channel is free")
	# Earlier blocks fill the positional sound pool with impacts; this checks bark order.
	game.sounds.stop_all()
	game.bark_until.clear()
	expect(game.bark(game.player, "viper", "reload") and not game.bark(game.player, "viper", "kill"), "Nobody calls out two things at once")
	# --- the C.R.U.
	face(game, Vector3(0, 0.05, 22.0), PI)
	var trooper := game.spawn_enemy("cru_assault") as CruSoldier
	# It keeps its grenade until the check asks for it.
	trooper.grenades = 0
	expect(trooper != null and trooper.model is CruVisual and trooper.spec.human, "A C.R.U. soldier is an armed human")
	trooper.position = Vector3(0, 0.05, 35.0)
	# (Up to nine seconds: whether its first bursts land is chance, and in a long run the
	# soldier sometimes took longer than the four and a half seconds this waited.)
	for i in range(90):
		await wait(0.1)
		if trooper.ammo < int(trooper.role.magazine) and game.player.health < 100.0:
			break
	expect(trooper.ammo < int(trooper.role.magazine) and game.player.health < 100.0, "A C.R.U. soldier shoots at a survivor it can see")
	trooper.roll_wait = 0.0
	trooper.threatened(true)
	expect(trooper.roll_left > 0.0, "A near miss makes a C.R.U. soldier throw itself aside")
	await wait(1.0)
	trooper.grenades = 1
	var bombs_before: int = game.ordnance.get_child_count()
	trooper.throw_grenade(game.player.global_position, 13.0, true)
	await wait(0.7)
	var thrown: Throwable = null
	for node in game.ordnance.get_children():
		if node is Throwable and node.hostile:
			thrown = node
	expect(thrown != null and game.ordnance.get_child_count() == bombs_before + 1 and trooper.grenades == 0, "A C.R.U. soldier throws a grenade")
	if thrown != null:
		thrown.queue_free()
	var cru_before: int = game.stats.cru_kills
	trooper.receive_hit(9999.0, Vector3.FORWARD)
	expect(trooper.dead and game.stats.cru_kills == cru_before + 1, "A fallen C.R.U. soldier is counted on its own")
	game.wave = 6
	mission.wave_kind = "cru"
	var squad := mission.squad()
	expect(squad.size() == 5 and squad.has("cru_elite") and squad.has("cru_marksman") and game.mission.squad(9.0).has("cru_commander"), "A C.R.U. squad grows with the rounds and brings specialists")
	mission.plan[6] = {"wave": "cru", "tasks": []}
	game.spawn_queue.clear()
	game.begin_wave()
	var soldiers := 0
	for kind in game.spawn_queue:
		if kind.begins_with("cru_"):
			soldiers += 1
	expect(mission.wave_kind == "cru" and soldiers == 6 and game.spawn_queue.size() - soldiers <= 3, "A C.R.U. round brings a squad and hardly any infected")
	game.spawn_queue.clear()
	mission.wave_kind = "classic"
	expect(float(Profile.DIFFICULTIES.hard.tactics) > float(Profile.DIFFICULTIES.easy.tactics), "A harder night makes the C.R.U. sharper")
	# --- the newer weapons
	game.start_run()
	face(game, Vector3(0, 0.05, 22.0), PI)
	var first: Infected = game.spawn_enemy("mauler")
	var second: Infected = game.spawn_enemy("mauler")
	first.position = Vector3(0, 0.05, 30.0)
	second.position = Vector3(0, 0.05, 33.0)
	first.set_physics_process(false)
	second.set_physics_process(false)
	await frames(4)
	var player: Survivor = game.player
	expect(player.unlock("sniper") and player.current_weapon == "sniper" and player.ammo == 5, "The sniper rifle can be taken in hand")
	player.shot_cooldown = 0.0
	player.shoot()
	expect(first.dead and second.dead and player.ammo == 4 and player.bolt_clock >= 0.0, "A sniper bullet goes through two bodies, then the bolt is worked")
	player.unlock("launcher")
	player.shot_cooldown = 0.0
	var shells_before: int = game.ordnance.get_child_count()
	player.shoot()
	var shell: Throwable = game.ordnance.get_child(game.ordnance.get_child_count() - 1) as Throwable
	expect(game.ordnance.get_child_count() == shells_before + 1 and shell != null and shell.impact and player.ammo == 5, "The launcher fires a grenade that goes off on impact")
	if shell != null:
		shell.queue_free()
	player.unlock("minigun")
	var cold: bool = player.spin < 1.0
	player._spin(0.3, true)
	player._spin(0.3, true)
	player.shot_cooldown = 0.0
	player.shoot()
	expect(cold and player.spin >= 1.0 and player.ammo == 199, "The rotary gun fires once its barrels are up to speed")
	player.unlock("autoshotgun")
	player.shot_cooldown = 0.0
	player.shoot()
	expect(player.ammo == int(Survivor.WEAPONS.autoshotgun.magazine) - 1 and int(Survivor.WEAPONS.autoshotgun.magazine) == 12 and player.pump_clock < 0.0, "The automatic shotgun needs no pump stroke")
	expect(player.equip_weapon("pistol", true) and player.ammo == 15 and player.unlock("revolver") and player.ammo == 6 and int(Survivor.WEAPONS.minigun.from_round) > int(Survivor.WEAPONS.launcher.from_round), "An issued pistol and a purchasable revolver are available, the heaviest weapons only late in the night")
	# --- holding a position
	game.start_run()
	var hold: Dictionary = mission._start_task("zone")
	var ground: Vector3 = hold.items[0].pos
	face(game, Vector3(0, 0.05, 2.5), PI)
	mission.update(1.0)
	expect(float(hold.items[0].use) == 0.0 and "Position halten" in mission.summary()[0], "A position waits for somebody to stand on it")
	face(game, ground + Vector3(1.0, 0.05, 0), 0.0)
	for step in range(100):
		if hold.state == "active":
			mission.update(0.5)
	expect(hold.state == "done" and game.stats.objectives == 1, "Standing on the marked ground long enough holds the position")
	# --- skins
	var profile: Profile = game.profile
	var wins: int = profile.totals.victories
	profile.totals.victories = 0
	var locked: bool = not profile.unlocked("raven")
	profile.enlist("raven")
	var kept: bool = not profile.squad.has("raven")
	profile.totals.victories = 1
	profile.enlist("raven")
	profile.wear("raven")
	expect(locked and kept and profile.squad.has("raven") and profile.skin == "raven" and profile.squad.size() == 2, "Finishing a night unlocks Raven for the squad, and wearing her skin does not take her out of it")
	game.team_enabled = true
	game.start_run()
	var looks: Array = []
	for mate in game.team:
		looks.append(mate.look)
	expect(looks.has("raven") and looks.size() == 2, "The chosen squad comes along")
	game.team_enabled = false
	profile.totals.victories = wins
	profile.skin = "main"
	profile.squad = ["viper", "scorpion"]
	game.start_run()

## Manual preparation and the guest's landing cutscene. No network or player saves are
## needed for this regression block; the separate session check exercises real peers.
func _feedback(game: Node3D) -> void:
	var runner = load("res://tools/feedback_check.gd").new()
	add_child(runner)
	await runner.run(game)
	checks += runner.checks
	failures += runner.failures
	runner.queue_free()

func _movement(game: Node3D) -> void:
	var runner = load("res://tools/movement_check.gd").new()
	add_child(runner)
	await runner.run(game)
	checks += runner.checks
	failures += runner.failures
	runner.queue_free()

func _coop_controls(game: Node3D) -> void:
	game.profile.mission = 1
	game.profile.mode = "story"
	game.team_enabled = false
	game.start_run()
	game._process(90.0)
	expect(game.phase == "preparing" and game.wave == 0 and game.cabin.shop_open, "Mission one waits indefinitely before the first wave with the shop open")
	Input.action_press("flashlight")
	game._update_wave_hold(game.WAVE_HOLD_SECONDS * 0.4)
	var started: bool = game.wave == 0 and game.wave_hold_share() > 0.0
	Input.action_release("flashlight")
	game._update_wave_hold(0.01)
	expect(started and game.wave_hold == 0.0 and game.wave == 0, "Releasing F before the hold finishes cancels the wave start")
	Input.action_press("flashlight")
	game._update_wave_hold(game.WAVE_HOLD_SECONDS * 0.5)
	game.pause_run()
	var cancelled: bool = game.wave_hold == 0.0
	Input.action_release("flashlight")
	game.resume_run()
	game._update_wave_hold(0.01)
	expect(cancelled and game.wave == 0, "Pausing cancels a partially held wave start")
	var lamp: bool = game.player.flashlight.visible
	var tap := InputEventAction.new()
	tap.action = "flashlight"
	tap.pressed = true
	game._input(tap)
	game.player._unhandled_input(tap)
	tap.pressed = false
	game._input(tap)
	expect(game.player.flashlight.visible != lamp and game.wave == 0, "A short F press still toggles the flashlight during preparation")
	Input.action_press("flashlight")
	game._update_wave_hold(game.WAVE_HOLD_SECONDS)
	game._update_wave_hold(game.WAVE_HOLD_SECONDS)
	expect(game.wave == 1 and game.phase == "wave", "Holding F starts exactly one wave")
	Input.action_release("flashlight")
	game._update_wave_hold(0.01)
	game.complete_wave()
	game._process(90.0)
	expect(game.wave == 1 and game.phase == "preparing" and game.cabin.shop_open, "The next wave also waits indefinitely after a round is survived")
	# Reproduce the production ordering: the guest starts its intro, then receives the
	# first authoritative story snapshot. That snapshot must not clear a running intro.
	game.return_to_menu()
	game.net.set_physics_process(false)
	game.net.joined = true
	game.net.partner = 1
	game.story_in_checks = true
	game.intro_skipped = false
	game.start_run()
	var filmed: bool = game.story.enabled and game.story.intro_left > 0.0 and is_instance_valid(game.net.remote) and not game.net.remote.visible
	var state: Array = game.story.export_state()
	game.story.adopt(state)
	var kept: bool = game.story.intro_left > 0.0
	game.story._end_intro(true)
	expect(filmed and kept and game.net.remote.is_visible_in_tree() and game.net.remote.visual.mesh_instance.is_visible_in_tree() and game.player.controlled and game.hud.play_ui.visible, "The first story snapshot preserves the guest's cutscene; ending it reveals the host and restores controls")
	game.return_to_menu()
	game.net.set_physics_process(true)
	game.story_in_checks = false
	game.intro_skipped = false
	game.team_enabled = false

## Exercise the host-to-guest mission-two state transfer in the real map, including a
## random area's interactive props. This also runs when local networking is unavailable.
func _coop_hive(game: Node3D) -> void:
	game.net.set_physics_process(false)
	game.team_enabled = false
	game.intro_skipped = true
	game.profile.mission = 2
	game.hive.seed_wanted = 6
	game.start_run()
	game.hive.set_process(false)
	game.hive.prowl.set_process(false)
	var night: Dictionary = game.hive.night.duplicate(true)
	var layout: String = game.hive_map.layout_key
	expect(game.hive.on and game.mode == "villa" and layout == str(night.key), "Mission two builds the selected random layout for a co-op session")
	var area := ""
	for id: String in game.hive.run.piece_of:
		if id.begins_with("a") and not id.ends_with("_out") and str(game.hive.run.piece_of[id].get("event", {}).get("kind", "")) in ["collect", "restore"]:
			area = id
			break
	# (v0.95: most rooms have riddles of their own now; one area is given things to find.)
	if area == "":
		for id: String in game.hive.run.piece_of:
			var spots: Dictionary = HiveLayout.info(str(game.hive.run.piece_of[id].def)).get("spots", {})
			if id.begins_with("a") and not id.ends_with("_out") and (spots.get("items", []) as Array).size() >= 2:
				game.hive.run.piece_of[id].event = {"kind": "collect", "goal": "Prüfen", "word": "Probe", "use": "[E] Probe nehmen", "items": [0, 1]}
				area = id
				break
	expect(area != "", "The regression night has an interactive random objective")
	var used := false
	if area != "":
		game.hive._enter(area)
		var piece: Dictionary = game.hive.run.piece_of[area]
		game.hive.run._begin_task(piece, piece.event, {}, Vector3.ZERO)
		game.hive.run.task.state = "work"
		var kind: String = game.hive.run.task.kind
		var key := "items" if kind == "collect" else "places"
		var item: Dictionary = game.hive.run.task[key][0]
		var other := RemoteSurvivor.new()
		other.game = game
		game.mates.add_child(other)
		other.global_position = item.pos + Vector3(0, 0.05, 0)
		used = game.hive.use(other, "g_item" if kind == "collect" else "g_switch", item.pos)
		used = used and bool(item.get("taken", item.get("done", false)))
		other.queue_free()
	expect(used, "A remote human can complete an area interaction without moving the host")
	# The fuel of the station: the other human takes up a canister and fills it in, on the host.
	var stage_was: String = game.hive.stage
	game.hive.stage = "deal"
	var carrier := RemoteSurvivor.new()
	carrier.game = game
	game.mates.add_child(carrier)
	carrier.global_position = game.hive.fuel_at(1) + Vector3(0, 0.05, 0)
	var picked: bool = game.hive.use(carrier, "can", game.hive.fuel_at(1)) and str(game.hive.done.get("can_1", "")) == "guest" and game.hive._fuel_carried("host") < 0
	var far_off: bool = not game.hive.use(carrier, "tank", game.hive.tank_at())
	carrier.global_position = game.hive.tank_at() + Vector3(0, 0.05, 0)
	var poured: bool = game.hive.use(carrier, "tank", game.hive.tank_at()) and game.hive._fuel_in() == 1 and str(game.hive.done.get("can_1", "")) == "in"
	carrier.queue_free()
	game.hive.stage = stage_was
	expect(picked and far_off and poured, "A remote human takes up a canister of fuel at the station and fills it into the train at its tank, decided on the host")
	game.hive.map.unlock("descent", true)
	game.hive.map.set_door("car_a", true, true)
	game.hive.checkpoint = "descent"
	var snapshot: Dictionary = game.hive.coop.export_state().duplicate(true)
	# The guest has another mission selected locally; only the received match settings
	# decide which map it loads, and no menu preference is overwritten.
	game.return_to_menu()
	game.profile.mission = 1
	game.net.joined = true
	game.net.partner = 1
	game.net.match_mission = 2
	game.net.match_night = night
	game.hive.night = night
	game.hive.night_fresh = true
	game.start_run()
	game.hive.coop.adopt(snapshot)
	expect(game.hive.on and game.mode == "villa" and game.profile.mission == 1 and game.hive_map.layout_key == layout, "A guest loads the host's mission and exact random layout while keeping its menu selection")
	expect(game.hive.stage == str(snapshot.stage) and game.hive.checkpoint == "descent" and not game.hive.map.is_locked("descent") and game.hive.map.door_open("car_a") and game.hive._fuel_in() == 1, "Mission stage, checkpoint, scripted doors and the fuel in the train survive the host-to-guest snapshot")
	var completed := 0
	for key in ["items", "places"]:
		for item: Dictionary in game.hive.run.task.get(key, []):
			completed += int(bool(item.get("taken", item.get("done", false))))
	expect(completed > 0 and not game.hive.coop.friends.is_empty() and game.team.is_empty(), "The guest sees completed objective props and friendly characters without duplicating AI")
	# Another snapshot updates the same replicas instead of adding another NPC each time.
	var friends: int = game.hive.coop.friends.size()
	game.hive.coop.adopt(snapshot)
	expect(game.hive.coop.friends.size() == friends and game.hive.summary() == game.hive.coop.summary, "Repeated snapshots reuse friendly bodies and show the authoritative objective summary")
	game.return_to_menu()
	game.net.set_physics_process(true)
	game.hive.set_process(true)
	game.hive.prowl.set_process(true)
	game.hive.seed_wanted = -2
	game.profile.mission = 1
	game.intro_skipped = false

## Below this much health the bot of --bot-check is healed at once.
const BOT_FLOOR := 70.0

## The enemies within reach of the survivor, nearest first, for the bot's log.
func _near(game: Node3D, reach: float) -> String:
	var found: Array = []
	for node in get_tree().get_nodes_in_group("infected"):
		var enemy := node as Infected
		var distance := enemy.global_position.distance_to(game.player.global_position)
		if distance <= reach and not enemy.dead:
			found.append([distance, "%s %.1fm %s" % [enemy.kind, distance, enemy.model.state]])
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var names: Array = []
	for entry in found.slice(0, 6):
		names.append(entry[1])
	return "[" + ", ".join(PackedStringArray(names)) + "]"

## Run with -- --bot-check [--bot-seconds=180] [--bot-pos=x,z] [--bot-round=1]
## [--bot-speed=4] [--bot-mode=endless] [--bot-level=hard] [--bot-duel=ghost]
## [--bot-company=phantom_havoc|phantom_ghost|havoc_ghost] [--bot-weapon=mp7 or
## mp7:silencer,reddot: the weapon the bot fights the night with, and what is fitted to
## it] [--bot-tree=sweeper|hunter|breacher: every rank of that tree, and it in force]
## [--bot-ranks=breacher_heavy:3,breacher_frag:3: these ranks of it instead of all]
## [--bot-vest: heavy armour, new with every round]. With a window (no --headless)
## it also reports the frame rate; use
## --bot-speed=1 for numbers that match real play. A simple aim-bot holds a
## position while the real spawner runs, which exercises navigation, special infected and
## round flow over a long stretch and reports infected that get stuck on the way.
func bot(game: Node3D) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var limit := 180.0
	var post := Vector3(0, 0.05, 2.6)
	var first_round := 1
	var pace := 4.0
	var frames_seen := 0
	var frame_time := 0.0
	var slowest := 0.0
	var hitches := 0
	# --bot-duel=ghost: no round, only this one operator of round --bot-round against the bot.
	var duel := ""
	var hunter: Operator = null
	var harm := 0.0
	var next_look := 2.0
	var next_grenade := 0.0
	# --bot-weapon=mg2 or --bot-weapon=mp7:silencer,reddot: what the bot shoots with.
	var arm := ""
	# --bot-tree=breacher: the bot has every rank of that tree, and that tree is in force.
	# --bot-vest: it wears heavy armour, bought anew in every break.
	var tree := ""
	var build := ""
	var vest := "--bot-vest" in OS.get_cmdline_user_args()
	# --bot-scatter: the bot's shots scatter as a player's do from the hip (checks fire dead
	# centre otherwise, which flatters whatever fires pellets).
	Survivor.scatter_in_checks = "--bot-scatter" in OS.get_cmdline_user_args()
	# --bot-reach=10: the bot holds its fire until somebody is this near, as whoever
	# carries a shotgun does (it shoots at anything within 40 m otherwise).
	var reach := 40.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bot-reach="):
			reach = float(arg.trim_prefix("--bot-reach="))
		if arg.begins_with("--bot-weapon="):
			arm = arg.trim_prefix("--bot-weapon=")
		if arg.begins_with("--bot-tree="):
			tree = arg.trim_prefix("--bot-tree=")
		if arg.begins_with("--bot-ranks="):
			build = arg.trim_prefix("--bot-ranks=")
		if arg.begins_with("--bot-round="):
			first_round = int(arg.trim_prefix("--bot-round="))
		if arg.begins_with("--bot-seconds="):
			limit = float(arg.trim_prefix("--bot-seconds="))
		if arg.begins_with("--bot-pos="):
			var parts := arg.trim_prefix("--bot-pos=").split(",")
			post = Vector3(float(parts[0]), 0.05, float(parts[1]))
		if arg.begins_with("--bot-speed="):
			pace = maxf(0.25, float(arg.trim_prefix("--bot-speed=")))
		# Only for this run: nothing of it is saved.
		if arg.begins_with("--bot-duel="):
			duel = arg.trim_prefix("--bot-duel=")
		if arg.begins_with("--bot-mode="):
			game.profile.mode = arg.trim_prefix("--bot-mode=")
			# --bot-mode=villa: the second mission.
			if game.profile.mode == "villa":
				game.profile.mode = "story"
				game.profile.mission = 2
		if arg.begins_with("--bot-level="):
			game.profile.difficulty = arg.trim_prefix("--bot-level=")
		# --bot-company=phantom_ghost: in the second mission those two operators go on from the
		# station (also phantom_havoc, havoc_ghost; "operators" is understood as phantom_havoc).
		if arg.begins_with("--bot-company="):
			game.profile.company = arg.trim_prefix("--bot-company=")
	Engine.time_scale = pace
	await wait(1.0)
	if Skills.TREES.has(tree):
		game.skills.active = true
		game.skills.ranks.clear()
		for skill in Skills.TREES[tree].skills:
			game.skills.ranks[str(skill.id)] = int(skill.ranks)
		if build != "":
			# Only what a player of the last level can have: the ranks named, no more of each
			# than there are.
			game.skills.adopt({}, tree)
			for entry in build.split(","):
				var pair: PackedStringArray = entry.split(":")
				if pair.size() == 2 and not Skills.find(pair[0]).is_empty():
					game.skills.ranks[pair[0]] = clampi(int(pair[1]), 0, int(Skills.find(pair[0]).ranks))
		game.skills.chosen = tree
		# The bot names a weapon as its wish: --bot-wish=mg, or the first of the tree's list.
		var wished := ""
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--bot-wish="):
				wished = arg.trim_prefix("--bot-wish=")
		if not game.skills.wish_list(tree).has(wished) and not game.skills.wish_list(tree).is_empty():
			wished = game.skills.wish_list(tree)[0]
		game.skills.wishes[tree] = wished
		print("BOT_TREE %s ranks=%d wish=%s shelf=%d from_round=%d" % [tree, game.skills.spent(tree), game.skills.wish(), game.shelf(wished) if game.skills.wish() != "" else 0, game.weapon_round(wished) if game.skills.wish() != "" else 0])
	# (v0.94) --bot-from=terminal: the second mission taken up at that checkpoint.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bot-from="):
			game.hive.resume_at = arg.trim_prefix("--bot-from=")
	game.start_run()
	# On the map of the second mission the bot walks instead (--bot-mode=villa).
	if game.hive.on:
		await _hive_bot(game, limit)
		return
	# The bot holds one spot and cannot do tasks: plain rounds, unless asked otherwise.
	if not "--bot-tasks" in OS.get_cmdline_user_args():
		game.mission.plain()
	game.wave = first_round - 1
	game.player.position = post
	# The bot does not run from gas in the house, so it gets the best mask there is.
	game.player.mask_level = 4
	game.player.filter_left = game.player.filter_capacity()
	if arm != "":
		var wanted: PackedStringArray = arm.split(":")
		if Survivor.WEAPONS.has(wanted[0]):
			game.player.unlock(wanted[0])
			if wanted.size() > 1 and Survivor.ATTACHMENTS.has(wanted[0]):
				for part in wanted[1].split(","):
					if (Survivor.ATTACHMENTS[wanted[0]] as Dictionary).has(part):
						game.player.fit(wanted[0], part)
		print("BOT_WEAPON %s label=%s sound=%s fitted=%s" % [game.player.current_weapon, game.player.weapon_label(), str(game.player.gun().sound), str(game.player.inventory[game.player.current_weapon].get("fitted", {}))])
	var heals := 0
	var blasts := 0
	var watched := {}
	var stuck := {}
	var next_report := 15.0
	var seen := {"mauler": 0, "charger": 0, "striker": 0, "ripper": 0, "crusher": 0}
	var counted := {}
	var last_phase := "preparing"
	var wave_began := 0.0
	var durations: Array[String] = []
	var last_tick := Time.get_ticks_usec()
	var last_frame := Engine.get_process_frames()
	if duel != "":
		game.preparation_left = 99999.0
		game.wave = first_round
		hunter = game.spawn_enemy(duel) as Operator
	var health_before: float = game.player.health
	var was_down := false
	var blows := 0
	while game.state == "playing" and game.elapsed < limit:
		await get_tree().physics_frame
		# What hits hard, and what takes the survivor off his feet.
		var lost: float = health_before - game.player.health
		harm += maxf(0.0, lost)
		if duel != "":
			if not is_instance_valid(hunter):
				print("BOT_DUEL over at t=%.1f harm=%.0f driven_off=%d" % [game.elapsed, harm, int(game.stats.get(duel, 0))])
				break
			if game.elapsed >= next_look:
				next_look += 2.0
				print("BOT_DUEL t=%05.1f gap=%4.1f bar=%.2f absent=%s leaving=%s aiming=%s state=%s at=%s harm=%.0f mates_up=%d" % [game.elapsed, hunter.global_position.distance_to(game.player.global_position), hunter.health / hunter.max_health, str(hunter.absent), str(hunter.leaving), str((hunter.model as CruVisual).aiming), hunter.model.state, str(hunter.global_position.snapped(Vector3.ONE * 0.1)), harm, game.team.filter(func(mate: Teammate) -> bool: return not mate.down).size()])
		if (lost >= 30.0 and blows < 40) or (game.player.down and not was_down) or game.state != "playing":
			blows += 1
			print("BOT_BLOW -%.0f at t=%.1f round=%d left=%.0f down=%s state=%s mates_up=%d near=%s" % [lost, game.elapsed, game.wave, game.player.health, str(game.player.down), game.state, game.team.filter(func(mate: Teammate) -> bool: return not mate.down).size(), _near(game, 7.0)])
		was_down = game.player.down
		# Frame times of rendered frames, once the first second of loading is over.
		if Engine.get_process_frames() != last_frame:
			var now := Time.get_ticks_usec()
			var spent := (now - last_tick) / 1000.0 / float(Engine.get_process_frames() - last_frame)
			last_tick = now
			last_frame = Engine.get_process_frames()
			if game.elapsed > 0.5:
				frames_seen += 1
				frame_time += spent
				slowest = maxf(slowest, spent)
				if spent > 60.0 and hitches < 12:
					hitches += 1
					var newest := "-"
					if game.enemies.get_child_count() > 0:
						var last_one := game.enemies.get_child(game.enemies.get_child_count() - 1) as Infected
						newest = "%s/%s" % [last_one.kind, last_one.visual_kind]
					print("BOT_HITCH %.0f ms at t=%.1f round=%d alive=%d spawned=%d growths=%d clouds=%d decals=%d flash=%.2f brownout=%.2f newest=%s process=%.1f ms physics=%.1f ms" % [spent, game.elapsed, game.wave, game.alive_count, game.spawned_this_wave, game.fx.growths.size(), game.fx.clouds.size(), game.fx.decals.size(), game.cabin.flash_left, game.cabin.brownout_left, newest, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
		if game.phase == "preparing" and duel == "":
			# A bot deliberately starts the next wave; the live game has no countdown.
			game.begin_wave()
		if game.phase != last_phase:
			if game.phase == "wave":
				wave_began = game.elapsed
				if vest:
					game.player.take_item("armor")
			else:
				durations.append("%d:%ds" % [game.wave, int(game.elapsed - wave_began)])
			last_phase = game.phase
		# The bot is here to see the whole night, not to survive it: nothing that hits takes
		# more than BOT_FLOOR at once (the Crusher's blow with its quake comes to 62).
		if game.player.health < BOT_FLOOR:
			game.player.health = 100
			heals += 1
		health_before = game.player.health
		if game.player.reserve == 0:
			game.player.reserve = game.player.max_reserve()
		blasts = maxi(blasts, game.fx.growths.size())
		var best: Infected = null
		var best_distance := 2000.0
		for node in get_tree().get_nodes_in_group("infected"):
			var enemy := node as Infected
			var id := enemy.get_instance_id()
			if not counted.has(id):
				counted[id] = true
				seen[enemy.kind] = int(seen.get(enemy.kind, 0)) + 1
			var distance := enemy.global_position.distance_to(game.player.global_position)
			# An infected that barely moves for a long while, far from its target, is stuck.
			# (Soldiers and operators hold a post and shoot from it: they do not count.)
			var record: Dictionary = watched.get(id, {"pos": enemy.global_position, "since": game.elapsed})
			if record.pos.distance_to(enemy.global_position) > 0.6:
				record = {"pos": enemy.global_position, "since": game.elapsed}
			elif game.elapsed - float(record.since) > 7.0 and distance > 3.5 and not stuck.has(id) and enemy.kind != "stalker" and not enemy.spec.get("human", false) and not (enemy.kind == "healer" and distance < Infected.CLOUD_KEEP + 1.0):
				stuck[id] = "%s at %s (player %.1f m away) state=%s alert=%s held=%.1f attack=%.1f path=%d/%d floor=%s speed=%.2f" % [enemy.kind, enemy.global_position.snapped(Vector3.ONE * 0.1), distance, enemy.model.state, str(enemy.alert), enemy.held_left, enemy.attack_clock, enemy.path_index, enemy.path.size(), str(enemy.is_on_floor()), enemy.get_real_velocity().length()]
				for i in range(enemy.get_slide_collision_count()):
					var other: Object = enemy.get_slide_collision(i).get_collider()
					if other is Infected:
						var blocker := other as Infected
						stuck[id] += " | blocked by %s at %s dead=%s state=%s held=%.1f attack=%.1f cd=%.1f hp=%d dist=%.1f fuse=%.1f" % [blocker.kind, blocker.global_position.snapped(Vector3.ONE * 0.1), str(blocker.dead), blocker.model.state, blocker.held_left, blocker.attack_clock, blocker.cooldown, int(blocker.health), blocker.global_position.distance_to(game.player.global_position), blocker.fuse_left]
					elif other != null:
						stuck[id] += " | touching %s (%s)" % [str(other.get("name")), other.get_class()]
			watched[id] = record
			var eye: Vector3 = game.player.camera.global_position
			var aim: Vector3 = enemy.global_position + Vector3(0, float(enemy.spec.height) * 0.62, 0)
			var query := PhysicsRayQueryParameters3D.create(eye, aim, 1)
			# Behind a shield that faces the bot: anybody else comes first.
			var rank := distance + (1000.0 if enemy.blocks(enemy.global_position - game.player.global_position) else 0.0)
			if distance < reach and rank < best_distance and get_viewport().world_3d.direct_space_state.intersect_ray(query).is_empty():
				best = enemy
				best_distance = rank
		if best != null:
			var to: Vector3 = best.global_position + Vector3(0, float(best.spec.height) * 0.62, 0) - game.player.camera.global_position
			game.player.rotation.y = atan2(-to.x, -to.z)
			game.player.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
			if best_distance < 1000.0:
				game.player.shoot()
			elif game.elapsed >= next_grenade:
				# Only he is left, and the bot cannot walk round him: a grenade does.
				next_grenade = game.elapsed + 3.0
				game.player.items.grenade = 1
				game.player.throw_cooldown = 0.0
				game.player.throw("grenade")
		game.player.position.x = post.x
		game.player.position.z = post.z
		if game.elapsed >= next_report:
			next_report += 15.0
			print("BOT t=%03d round=%d alive=%d queued=%d kills=%d score=%d hp=%d heals=%d" % [int(game.elapsed), game.wave, game.alive_count, game.remaining_to_spawn, game.kills, game.score, int(game.player.health), heals])
	# Rain and wind are short loops; after minutes of play they must still be running.
	var squad_kills := 0
	for mate in game.team:
		squad_kills += mate.kills
	# Who is still on the field when the bot stops (a night that does not end has somebody left).
	for node in get_tree().get_nodes_in_group("infected"):
		var rest := node as Infected
		if rest != null and not rest.dead:
			print("BOT_LEFT %s at %s absent=%s health=%.0f away=%.1f" % [rest.kind, rest.global_position.snapped(Vector3.ONE * 0.1), str(rest.absent), rest.health, rest.global_position.distance_to(game.player.global_position)])
			var chest: Vector3 = rest.global_position + Vector3(0, float(rest.spec.height) * 0.6, 0)
			var prey_at := "-" if not is_instance_valid(rest.prey) else "%s %s" % [rest.prey.get_class() if not rest.prey is Teammate else (rest.prey as Teammate).label, str(rest.prey.global_position.snapped(Vector3.ONE * 0.1))]
			print("BOT_LEFT   prey=%s alert=%s held=%.1f player at %s sees=%s" % [prey_at, str(rest.alert), rest.held_left, str(game.player.global_position.snapped(Vector3.ONE * 0.1)), str(game.player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(game.player.camera.global_position, chest, 1)).is_empty())])
			for mate in game.team:
				print("BOT_LEFT   %s at %s down=%s order=%s target=%s sees=%s ammo=%d reload=%.1f hold_fire=%.1f" % [mate.label, str(mate.global_position.snapped(Vector3.ONE * 0.1)), str(mate.down), mate.order, "-" if mate.target == null else mate.target.kind, str(mate._sees(chest)), mate.ammo, mate.reload_left, mate.hold_fire])
	print("BOT_SQUAD downs=%d revives=%d throws=%d heal_fields=%d arms=%d" % [game.squad_downs, int(game.stats.revives), game.squad_throws, game.squad_treats, game.squad_arms])
	print("BOT_RESULT state=%s round=%d kills=%d squad_kills=%d score=%d heals=%d seen=%s stuck=%d weather_loops=%s" % [game.state, game.wave, game.kills, squad_kills, game.score, heals, str(seen), stuck.size(), str(game.sounds.rain.playing and game.sounds.ambience.playing)])
	print("BOT_ROUNDS ", " ".join(PackedStringArray(durations)))
	print("BOT_TIME %.0f s  harm=%.0f  tree=%s  vest=%s" % [game.elapsed, harm, tree if tree != "" else "-", str(vest)])
	if frames_seen > 0 and DisplayServer.get_name() != "headless":
		print("BOT_FRAMES speed=%.1f average=%.1f ms (%.0f fps) slowest=%.0f ms frames=%d draw_calls=%d" % [pace, frame_time / frames_seen, 1000.0 * frames_seen / frame_time, slowest, frames_seen, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	for id in stuck:
		print("BOT_STUCK ", stuck[id])
	game.sounds.stop_all()
	Engine.time_scale = 1.0
	await wait(0.2)
	get_tree().call_deferred("quit", 0)

## Shoots the nearest infected in sight, like the bot run does. Returns true if it fired.
func _snap_shot(game: Node3D) -> bool:
	var best: Infected = null
	var best_distance := 45.0
	for node in get_tree().get_nodes_in_group("infected"):
		var enemy := node as Infected
		# (Somebody stood there for a look - the Crusher of the co-op check - is left alone.)
		if enemy.dead or enemy.has_meta("staged"):
			continue
		var distance := enemy.global_position.distance_to(game.player.global_position)
		var aim: Vector3 = enemy.global_position + Vector3(0, float(enemy.spec.height) * 0.62, 0)
		var query := PhysicsRayQueryParameters3D.create(game.player.camera.global_position, aim, 1)
		if distance < best_distance and get_viewport().world_3d.direct_space_state.intersect_ray(query).is_empty():
			best = enemy
			best_distance = distance
	if best == null:
		return false
	var to: Vector3 = best.global_position + Vector3(0, float(best.spec.height) * 0.62, 0) - game.player.camera.global_position
	game.player.rotation.y = atan2(-to.x, -to.z)
	game.player.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	game.player.shoot()
	return true

## Nobody is to attack while the story is walked through.
func _sweep(game: Node3D) -> void:
	game.spawn_queue.clear()
	game.mission.ambush_left = -1.0
	for foe in game.enemies.get_children():
		if foe is Infected and not foe.dead:
			foe.receive_hit(99999, Vector3.BACK)

## A quiet round for the story walk: begun, and over at once.
func _quiet_round(game: Node3D, finish: bool) -> void:
	game.begin_wave()
	game.spawn_queue.clear()
	await wait(0.5)
	if finish:
		for task in game.mission.tasks:
			if task.state == "active":
				task.state = "done"
		game.complete_wave()
		game.preparation_left = 9999.0

## The story in a co-op match. The host walks through its stations without a fight, the
## guest reports what of it arrived. Run both instances with --mp-story added.
func coop_story(game: Node3D, as_host: bool, tag: String) -> void:
	var cabin: CabinMap = game.cabin
	var story: StoryDirector = game.story
	var pad: Vector3 = cabin.points.landing
	if not as_host:
		var stages: Array = []
		var kinds: Array = []
		var puppet := false
		var machine := false
		var shut_at_first := false
		var first := true
		var patience := 0.0
		while game.state == "playing" and patience < 70.0:
			await wait(0.1)
			patience += 0.1
			if first and story.enabled:
				first = false
				shut_at_first = cabin.is_locked("upper") and cabin.is_locked("wing") and cabin.is_locked("cellar")
			if story.enabled and not stages.has(story.stage):
				stages.append(story.stage)
			for task in game.mission.tasks:
				if not kinds.has(task.kind):
					kinds.append(task.kind)
			puppet = puppet or is_instance_valid(story.nadja_puppet)
			machine = machine or is_instance_valid(story.heli)
			# The helicopter does not leave without the guest.
			if story.stage == "evac":
				game.player.position = pad + Vector3(2.0, 0.05, 2.5)
		await wait(0.5)
		print("%s_STORY state=%s enabled=%s shut_at_first=%s stages=%s tasks=%s open=%s nadja_seen=%s helicopter_seen=%s start=%s" % [tag, game.state, str(story.enabled), str(shut_at_first), str(stages), str(kinds), str(story.export_state()[3]), str(puppet), str(machine), str(game.player.position.distance_to(pad) < 12.0)])
		game.sounds.stop_all()
		await wait(0.3)
		get_tree().call_deferred("quit", 0)
		return
	var mission: MissionDirector = game.mission
	mission.plain()
	game.preparation_left = 9999.0
	await wait(1.5)
	print("%s story enabled=%s cellar_shut=%s" % [tag, str(story.enabled), str(cabin.is_locked("cellar"))])
	# Three rounds open the house, three errands give Nadja away.
	for i in range(3):
		await _quiet_round(game, true)
	for i in range(3):
		mission._finish(mission._start_task("crate"), true)
	await wait(0.6)
	# The module comes down, goes onto the cellar door and opens it.
	await _quiet_round(game, false)
	var drop: Dictionary = mission.task_of("module")
	drop.items[0].health = 0.2
	await wait(0.8)
	mission.apply_use(int(drop.id), 0, 99.0)
	await wait(0.6)
	var hack: Dictionary = mission.task_of("hack")
	mission.apply_use(int(hack.id), 0, 99.0)
	hack.jams = []
	hack.left = 0.3
	await wait(1.2)
	print("%s cellar open=%s stage=%s" % [tag, str(not cabin.is_locked("cellar")), story.stage])
	game.complete_wave()
	game.preparation_left = 9999.0
	# The drives, then her door: the tunnel is blown on the way, and she comes out.
	await _quiet_round(game, true)
	await _quiet_round(game, false)
	var rescue: Dictionary = mission.task_of("rescue")
	mission.apply_use(int(rescue.id), 0, 99.0)
	rescue.jams = []
	rescue.left = float(rescue.total) * 0.702
	await wait(0.8)
	_sweep(game)
	rescue.left = 0.3
	await wait(1.2)
	_sweep(game)
	print("%s rescue stage=%s nadja=%s tunnel_open=%s" % [tag, story.stage, str(is_instance_valid(story.nadja)), str(not cabin.is_locked("tunnel"))])
	await wait(2.0)
	# The last round: everybody to the helicopter. The host waits in the house until it
	# has landed and the guest stands beside it.
	game.player.position = (cabin.points.hall as Vector3) + Vector3(0, 0.05, 0)
	game.complete_wave()
	await _quiet_round(game, false)
	var evac: Dictionary = mission.task_of("evac")
	await wait(0.5)
	if not evac.is_empty():
		evac.left = 1.0
	await wait(2.2)
	var waiting: bool = game.state == "playing" and not evac.is_empty() and str(evac.items[0].state) == "landed"
	var guest_there: bool = is_instance_valid(game.net.remote) and game.net.remote.global_position.distance_to(pad) < 9.0
	print("%s helicopter waits=%s guest_at_pad=%s" % [tag, str(waiting), str(guest_there)])
	game.player.position = pad + Vector3(-2.0, 0.05, 2.0)
	if is_instance_valid(story.nadja):
		story.nadja.global_position = pad + Vector3(1.5, 0.05, -2.0)
	var patience := 0.0
	while game.state == "playing" and patience < 12.0:
		await wait(0.1)
		patience += 0.1
		_sweep(game)
	await wait(0.5)
	print("%s_STORY state=%s stage=%s wave=%d open=%s partner_aboard=%s" % [tag, game.state, story.stage, game.wave, str(story.export_state()[3]), str(guest_there)])
	game.sounds.stop_all()
	await wait(0.3)
	get_tree().call_deferred("quit", 0)

## What the guest of the co-op check sends at the Crusher: a hit of a size nobody deals.
const GIANT_PROBE := 400.0

## A place a few metres from the posts of the co-op pair that both of them see, with room
## for a Crusher to stand; Vector3.INF if there is none.
func _stage_spot(posts: Array) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var middle: Vector3 = ((posts[0] as Vector3) + (posts[1] as Vector3)) * 0.5
	for radius in [4.5, 3.5, 6.0]:
		for i in range(16):
			var spot: Vector3 = middle + Vector3(cos(i * TAU / 16.0), 0, sin(i * TAU / 16.0)) * float(radius)
			var clear: bool = space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3(0, 0.3, 0), spot + Vector3(0, 2.7, 0), 1)).is_empty()
			clear = clear and not space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3(0, 0.6, 0), spot + Vector3(0, -0.6, 0), 1)).is_empty()
			for post in posts:
				for height in [1.64, 2.3]:
					clear = clear and space.intersect_ray(PhysicsRayQueryParameters3D.create((post as Vector3) + Vector3(0, 1.6, 0), spot + Vector3(0, float(height), 0), 1)).is_empty()
			if clear:
				return spot
	return Vector3.INF

## Run two instances: one with -- --mp-host-test, one with -- --mp-join-test.
## Each plays the first rounds with a simple aim-bot and prints what it saw of the other.
func coop(game: Node3D, as_host: bool) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tag := "MP_HOST" if as_host else "MP_GUEST"
	# With --mp-story the two play the story instead of a fight.
	var story_run := "--mp-story" in OS.get_cmdline_user_args()
	if story_run:
		game.story_in_checks = true
		game.intro_skipped = true
	var seconds := 26.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mp-seconds="):
			seconds = float(arg.trim_prefix("--mp-seconds="))
	await wait(0.5)
	if as_host:
		game.host_match()
	else:
		# --mp-address=<address> joins a host somewhere else than on this machine (or this
		# machine by the router's address, which tells whether the router lets a guest in).
		var address := "127.0.0.1"
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--mp-address="):
				address = arg.trim_prefix("--mp-address=")
		game.join_match(address)
	if "--mp-clash" in OS.get_cmdline_user_args():
		# One of the two was started as another version (--mp-version=): neither may get
		# into a match, and whoever can know why has to be told.
		var told := 0.0
		var met := false
		# (The side that plays an old version - "none" - is told nothing: it waits as long
		# as the other needs to find out.)
		while told < 14.0 and game.net.clash == "" and not (met and told > 6.0):
			await wait(0.25)
			told += 0.25
			met = met or game.net.partner != 0
		await wait(0.5)
		# What the lobby says, and whether a match could be started from it.
		var lobby := ""
		for node in game.hud.modal.find_children("*", "Label", true, false):
			if (node as Label).text.contains("VERSIONEN"):
				lobby = "shown"
		var start_open := false
		for node in game.hud.modal.find_children("*", "Button", true, false):
			if (node as Button).text.contains("EINSATZ ZU ZWEIT") and not (node as Button).disabled:
				start_open = true
		print("%s_CLASH after %.1fs met=%s phase=%s partner=%d matched=%s state=%s menu=%s lobby=%s start_open=%s clash=%s" % [tag, told, str(met), game.net.phase, game.net.partner, str(game.net.matched()), game.state, game.hud.current_menu, lobby, str(start_open), game.net.clash])
		# The host waits a moment longer, so that the guest is not cut off before it has printed.
		if as_host:
			await wait(2.5)
		get_tree().call_deferred("quit", 0)
		return
	var waited := 0.0
	while waited < 45.0 and (game.net.partner == 0 if as_host else game.state != "playing"):
		await wait(0.25)
		waited += 0.25
	print("%s connected=%s after %.1fs phase=%s" % [tag, str(game.net.partner != 0), waited, game.net.phase])
	if game.net.partner == 0:
		print("%s_RESULT no partner" % tag)
		get_tree().call_deferred("quit", 1)
		return
	if as_host:
		await wait(0.6)
		game.start_run()
		await wait(1.0)
		if not story_run:
			game.mission.plan[0] = {"wave": "classic", "tasks": ["codes"]}
			game.begin_wave()
			# A modifier, as a later round would draw one: the guest has to hear of it.
			game._set_modifier("strong")
			game.net.send_round("begin", game.wave)
	if story_run:
		await coop_story(game, as_host, tag)
		return
	var post := Vector3(-0.8, 0.05, 2.6) if as_host else Vector3(0.9, 0.05, 2.6)
	var home := post
	var working := false
	game.player.position = post
	var clock := 0.0
	var seen_peak := 0
	var shots := 0
	var lowest_health := 100.0
	var partner_moved := false
	var skipped := false
	var partner_downed := false
	var revived := false
	var bought := false
	var soldier_sent := false
	# The second exploding infected: what the host sent, the look of every Charger each side
	# saw (by its number, which both sides share), and the puddles that lay about.
	var wet_step := 0
	# (A heal grenade of the guest: the host opens its field, and both sides must see it.)
	var heal_thrown := false
	var heal_seen := false
	var wet_one: Infected = null
	var charger_looks := {}
	var wet_puddles := 0
	var cru_seen := false
	var cru_fired := false
	var cru_walked := 0.0
	var cru_last := Vector3.INF
	# What came with v0.14: on the host, enemies thrown back and set alight by the guest;
	# on the guest, the blows struck and the flames seen; on both, the bottle's fire.
	var shoved := false
	var alight := false
	var fire_seen := false
	var bottle_thrown := false
	var ducked := false
	var blows := 0
	var modifier_seen := ""
	# The newer weapons: for the last quarter of the fight the host takes the M21E in hand
	# and the guest the MP7, with its suppressor on for the last seconds; each side has to
	# hear the other's like any weapon (see RemoteSurvivor.shots_shown). volley: shots still
	# to be fired with what was just taken in hand, whether or not anything stands before it.
	var rearmed := 0
	var volley := 0
	# --mp-operator: an operator comes into the fight (see below).
	var op_run := "--mp-operator" in OS.get_cmdline_user_args()
	var op: Operator = null
	var op_step := 0
	var op_seen := false
	var op_away := false
	var op_bar := 1.0
	var op_blind := 0.0
	var op_voice := false
	var op_left := false
	# The Crusher's shell and guard (not in a run with an operator): the host stands a Crusher
	# that does nothing before both, lets its shell creep, shuts it, raises its arm, opens
	# and drops both again. The guest fires one real shot at its copy behind shell and arm
	# and sends two hits of a size nobody else deals (GIANT_PROBE), each with the claim of a
	# headshot: one on the shell behind the arm, one on the open giant. The host keeps it
	# alive and notes what those two took off it and whether they counted as shots in the
	# head; both print what they saw. (The aim-bots leave it alone, see _snap_shot: they
	# have a round to fight.)
	var giant: Infected = null
	var giant_step := 0
	var giant_from := seconds * 0.5
	var giant_wait := 0.0
	var giant_placed := false
	var giant_drops: Array = []
	var giant_states: Array = []
	var giant_shell := 0.0
	var giant_guard := 0.0
	var giant_bar := false
	var giant_dull := false
	var giant_seen := false
	var giant_dulls := -1
	var giant_gone := false
	# The guest as a breacher: see below, where his blast goes off on the shell.
	var cracker_wait := 0.0
	var cracker_sent := false
	while clock < seconds and game.state == "playing":
		await get_tree().physics_frame
		clock += get_physics_process_delta_time()
		seen_peak = maxi(seen_peak, get_tree().get_nodes_in_group("infected").size())
		lowest_health = minf(lowest_health, game.player.health)
		if game.player.reserve == 0:
			game.player.reserve = game.player.max_reserve()
		if _snap_shot(game):
			shots += 1
		game.player.position.x = post.x
		game.player.position.z = post.z
		if is_instance_valid(game.net.remote):
			partner_moved = partner_moved or game.net.remote.global_position.distance_to(Vector3.ZERO) > 0.5
			partner_downed = partner_downed or game.net.remote.down
		fire_seen = fire_seen or not game.fire.fires.is_empty()
		# The guest ducks for a while early on; the host has to see its partner lower.
		if as_host:
			ducked = ducked or (is_instance_valid(game.net.remote) and game.net.remote.crouched)
		elif clock > seconds * 0.1 and not ducked:
			ducked = true
			game.player.set_crouched(true)
		elif clock > seconds * 0.2 and game.player.crouched:
			game.player.set_crouched(false)
		if game.modifier != "":
			modifier_seen = "%s harm=%.2f" % [game.modifier, float(game.rules.harm)]
		if rearmed == 0 and clock > seconds * 0.75 and not game.player.down:
			rearmed = 1
			game.player.unlock("mg2" if as_host else "mp7")
			volley = 5
		elif rearmed == 1 and not as_host and clock > seconds * 0.88 and game.player.current_weapon == "mp7":
			rearmed = 2
			game.player.fit("mp7", "silencer")
			volley = 5
		if volley > 0 and not game.player.down:
			var loaded: int = game.player.ammo
			game.player.shoot()
			if game.player.ammo < loaded:
				volley -= 1
		var within: Infected = null
		for foe in game.enemies.get_children():
			if not foe is Infected or foe.dead:
				continue
			if as_host:
				shoved = shoved or foe.knock.length() > 0.5
				alight = alight or foe.burn_left > 0.0
			else:
				alight = alight or (foe.flames != null and foe.flames.emitting)
				# The nearest one; a blow only reaches it when it stands close enough, but what
				# is reported to the host can be tried on any of them.
				if within == null or foe.global_position.distance_to(game.player.global_position) < within.global_position.distance_to(game.player.global_position):
					within = foe
		if op_run:
			# This run is about what both sides see of him, not about surviving him: whoever
			# is on his feet stays there.
			if not game.player.down and game.player.health > 0.0:
				game.player.health = maxf(game.player.health, 70.0)
			if as_host:
				# He comes in by the front door, is hurt after a while and driven off in the end.
				if op_step == 0 and clock > 4.0:
					op_step = 1
					op = game.spawn_enemy("ghost") as Operator
					op.position = Vector3(0.0, 0.05, 6.4)
					op.flash_wait = 1.5
				elif op_step == 1 and clock > 15.0 and is_instance_valid(op) and not op.absent:
					op_step = 2
					op.health = op.max_health * 0.8
				elif op_step == 2 and clock > 26.0 and is_instance_valid(op) and not op.absent:
					op_step = 3
					op.receive_hit(999999.0, Vector3.BACK)
			var here := false
			for foe in game.enemies.get_children():
				if foe is Operator and not (foe as Operator).dead:
					here = true
					op_seen = true
					op_away = op_away or (foe as Operator).absent
					op_bar = minf(op_bar, (foe as Operator).health / (foe as Operator).max_health)
			op_left = op_seen and not here
			op_blind = maxf(op_blind, game.hud.blind_left)
			op_voice = op_voice or game.hud.radio_label.text.begins_with("GHOST:")
		if not as_host and clock > seconds * 0.25 and not game.player.down:
			if not bottle_thrown:
				bottle_thrown = true
				game.fire_burst((game.cabin.points.front_door_out as Vector3) + Vector3(0, 0.3, 3.0))
			if within != null and game.player.melee_cooldown <= 0.0 and blows < 3:
				var to: Vector3 = within.global_position - game.player.global_position
				game.player.rotation.y = atan2(-to.x, -to.z)
				game.player.melee()
				if to.length() > 2.0:
					game.player.melee_cooldown = 1.0
					game.net.report_shove(within, to.normalized(), Survivor.MELEE_DAMAGE)
				game.net.report_burn(within, 12.0)
				blows += 1
		# Early on the guest buys ammunition: the team's supplies are kept by the host.
		if not as_host and clock > seconds * 0.2 and not bought:
			bought = true
			var before: int = game.credits
			game.player.position = beside(game, "ammo", game.cabin.points.supply)
			game.player.reserve = 0
			game.interact()
			print("MP_GUEST bought ammunition: credits %d -> %d reserve=%d" % [before, game.credits, game.player.reserve])
		# Later the guest walks out to the first dead researcher and holds [E] there.
		if not as_host and clock > seconds * 0.64 and clock < seconds * 0.64 + 3.0 and not game.mission.tasks.is_empty() and not game.player.down:
			post = (game.mission.tasks[0].items[0].pos as Vector3) + Vector3(0.8, 0.05, 0)
			game.player.health = 100
			Input.action_press("interact")
			working = true
		elif working:
			working = false
			Input.action_release("interact")
			post = home
		# Halfway through, the guest lets itself be struck down to try the help-up path.
		if not as_host and clock > seconds * 0.45 and not skipped:
			skipped = true
			game.player.receive_damage(500.0)
			print("MP_GUEST down=%s health=%.0f" % [str(game.player.down), game.player.health])
		# Past the middle the host lets a C.R.U. soldier in at the front door; both sides
		# note what they see of it.
		if as_host and clock > seconds * 0.55 and not soldier_sent:
			soldier_sent = true
			var soldier: Infected = game.spawn_enemy("cru_assault")
			soldier.position = (game.cabin.points.front_door_out as Vector3) + Vector3(0, 0.05, 2.0)
			soldier.health = 700.0
		# A third of the way in the host puts the second exploding infected into the yard and
		# sets it off two seconds later (harmlessly: this is about what both sides see of it).
		if as_host and not op_run:
			if giant_step == 0 and clock > giant_from:
				giant_step = 1
				var spot := _stage_spot([Vector3(-0.8, 0.05, 2.6), Vector3(0.9, 0.05, 2.6)])
				if spot != Vector3.INF:
					giant_placed = true
					giant = game.spawn_enemy("crusher")
					giant.set_physics_process(false)
					giant.set_meta("staged", true)
					giant.position = spot
			elif is_instance_valid(giant) and not giant.dead:
				# (It stands still, so nothing of it runs by itself: its picture is moved here.)
				giant.model.animate(get_physics_process_delta_time(), 0.0)
				var drop: float = giant.max_health - giant.health
				if drop >= GIANT_PROBE * Infected.SHELL_SHARE * 0.9:
					giant_drops.append("%s:%.0f:%d" % ["shut" if giant.hardened() else "open", drop, giant.head_hits])
				giant.health = giant.max_health
				if giant_step == 1 and clock > giant_from + 1.0:
					giant_step = 2
					giant.set_shell("tell")
				elif giant_step == 2 and clock > giant_from + 2.0:
					giant_step = 3
					giant.set_shell("on")
					giant.set_guard(true)
				elif giant_step == 3 and clock > giant_from + 6.0:
					giant_step = 4
					giant.set_shell("")
					giant.set_guard(false)
				elif giant_step == 4 and clock > giant_from + 8.5:
					giant_step = 5
					giant._retire()
					giant.cue("vanish")
					game.alive_count = maxi(0, game.alive_count - 1)
					game.boss = null
		elif not as_host and not op_run:
			if giant == null:
				for foe in get_tree().get_nodes_in_group("infected"):
					if (foe as Infected).kind == "crusher":
						giant = foe as Infected
						giant.set_meta("staged", true)
			elif not is_instance_valid(giant) or giant.dead:
				giant_gone = true
				if giant_dulls < 0:
					giant_dulls = game.sounds.dulls
			else:
				giant_seen = true
				var state: String = giant.shell if giant.shell != "" else "open"
				if not giant_states.has(state):
					giant_states.append(state)
				giant_shell = maxf(giant_shell, giant.model.shell)
				giant_guard = maxf(giant_guard, giant.model.guard)
				giant_bar = giant_bar or (game.hud.boss_box.get_child(0) as Label).text.ends_with("GEHÄRTET")
				var way: Vector3 = (giant.global_position - game.player.global_position).normalized()
				if giant_step == 0 and giant.hardened() and giant.guarding():
					giant_wait += get_physics_process_delta_time()
					if giant_wait > 0.6 and not giant_dull:
						# Real shots at the head behind the arm, on the shell, until one has landed.
						var dulls: int = game.sounds.dulls
						var to: Vector3 = giant.head_box.global_position - game.player.camera.global_position
						game.player.rotation.y = atan2(-to.x, -to.z)
						game.player.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
						game.sounds.hit_heard = -10.0
						game.player.shot_cooldown = 0.0
						game.player.reload_left = 0.0
						game.player.ammo = maxi(game.player.ammo, 2)
						game.player.shoot()
						giant_dull = game.sounds.dulls == dulls + 1 and game.hud.hit_is_dull
					if giant_wait > 2.2:
						giant_step = 1
						giant_wait = 0.0
						game.net.report_hit(giant, GIANT_PROBE, way, true)
				elif giant_step == 1 and giant.hardened() and not cracker_sent:
					# The guest as a breacher with the last ability: half a second after his
					# first hit a blast of his, as hard as that hit, right on the shell. The
					# host knows nothing of his tree, and three times as much of it must
					# still arrive there (in one drop or in two).
					cracker_wait += get_physics_process_delta_time()
					if cracker_wait > 0.5:
						cracker_sent = true
						var ranks_then: Dictionary = game.skills.ranks.duplicate()
						var tree_then: String = game.skills.chosen
						game.skills.ranks = {"breacher_shell": 1}
						game.skills.chosen = "breacher"
						game.blast(giant.global_position + Vector3(0, 0.9, 0), 1.5, 0.0, GIANT_PROBE)
						game.skills.ranks = ranks_then
						game.skills.chosen = tree_then
				elif giant_step == 1 and giant.shell == "" and not giant.guard:
					giant_wait += get_physics_process_delta_time()
					if giant_wait > 0.7:
						giant_step = 2
						game.net.report_hit(giant, GIANT_PROBE, way, true)
		if as_host and clock > seconds * 0.3 and wet_step == 0:
			wet_step = 1
			wet_one = game.spawn_enemy("charger", "boomer2")
			wet_one.set_physics_process(false)
			wet_one.position = (game.cabin.points.front_door_out as Vector3) + Vector3(4.0, 0.05, 7.0)
			wet_one.burn_tame = true
		elif as_host and clock > seconds * 0.3 + 2.0 and wet_step == 1:
			wet_step = 2
			if is_instance_valid(wet_one) and not wet_one.dead:
				wet_one.receive_hit(9999.0, Vector3.BACK)
		for foe in game.enemies.get_children():
			if foe is Infected and (foe as Infected).kind == "charger" and (foe as Infected).model != null:
				charger_looks[(foe as Infected).net_id] = str((foe as Infected).model.kind)
		wet_puddles = maxi(wet_puddles, game.fx.puddles.size())
		if not as_host and not heal_thrown and clock > seconds * 0.55:
			heal_thrown = true
			game.heal_burst(game.player.global_position, 0)
		heal_seen = heal_seen or not game.heal.fields.is_empty()
		for foe in game.enemies.get_children():
			if foe is CruSoldier and not foe.dead:
				cru_seen = true
				cru_fired = cru_fired or foe.volley > 0
				if cru_last != Vector3.INF:
					cru_walked += foe.global_position.distance_to(cru_last)
				cru_last = foe.global_position
		if as_host and game.partner_needs_help() and not revived:
			# Helping up takes holding [E] for a moment: the host holds it.
			var helped_before: int = int(game.stats.revives)
			game.help_up(get_physics_process_delta_time())
			if int(game.stats.revives) > helped_before:
				revived = true
				print("MP_HOST helped the partner up")
	# The host calls the night off; the guest has to hear about it.
	if as_host:
		game.finish(false)
	else:
		var patience := 0.0
		while game.state == "playing" and patience < 6.0:
			await wait(0.1)
			patience += 0.1
	await wait(0.5)
	var items_done := 0
	var items_total := 0
	for task in game.mission.tasks:
		for item in task.items:
			items_total += 1
			if item.done:
				items_done += 1
	print("%s_TASKS tasks=%d items=%d done=%d props=%d" % [tag, game.mission.tasks.size(), items_total, items_done, game.mission.props.size()])
	print("%s_HEAL field_seen=%s" % [tag, str(heal_seen)])
	# What this side heard of its own hits: never more ticks than shots fired here, never
	# more answers to a kill than kills made here.
	print("%s_ANSWERS shots=%d ticks=%d kill_answers=%d own_kills=%d dings=%d ding_kills=%d" % [tag, shots, int(game.sounds.answers.hit_body) + int(game.sounds.answers.hit_head), int(game.sounds.answers.hit_kill), game.kills, int(game.sounds.answers.ding) + int(game.sounds.answers.ding_head), int(game.sounds.answers.ding_kill)])
	# Both sides must name the same look for the same Charger, and both must have seen the
	# puddle of the one the host set off.
	var seen_looks: Array = []
	var numbers: Array = charger_looks.keys()
	numbers.sort()
	for number in numbers:
		seen_looks.append("%d:%s" % [int(number), str(charger_looks[number])])
	print("%s_CHARGERS looks=%s puddles=%d" % [tag, ",".join(PackedStringArray(seen_looks)), wet_puddles])
	if not op_run:
		if as_host:
			print("MP_HOST_CRUSHER placed=%s steps=%d probes=%s" % [str(giant_placed), giant_step, ",".join(PackedStringArray(giant_drops))])
		else:
			print("MP_GUEST_CRUSHER seen=%s states=%s shell=%.2f arm=%.2f bar=%s dull_answers=%d head_shot_dull=%s probes=%d gone=%s breacher_blast=%s" % [str(giant_seen), ",".join(PackedStringArray(giant_states)), giant_shell, giant_guard, str(giant_bar), giant_dulls, str(giant_dull), giant_step, str(giant_gone), str(cracker_sent)])
	# The weapon this side ended with, and which weapons of the partner it was shown shots
	# of (by their sound, as they come across) and how many.
	var partner_shots: Array = []
	if is_instance_valid(game.net.remote):
		var sounds_shown: Array = game.net.remote.shots_shown.keys()
		sounds_shown.sort()
		for sound in sounds_shown:
			partner_shots.append("%s:%d" % [str(sound), int(game.net.remote.shots_shown[sound])])
	print("%s_WEAPONS own=%s sound=%s partner=%s" % [tag, game.player.current_weapon, str(game.player.gun().sound), ",".join(PackedStringArray(partner_shots))])
	var partner_at := Vector3.ZERO
	var partner_health := -1.0
	if is_instance_valid(game.net.remote):
		partner_at = game.net.remote.global_position
		partner_health = game.net.remote.health
	if op_run:
		print("%s_OPERATOR seen=%s away=%s bar=%.2f blind=%.1f voice=%s left=%s driven_off=%d" % [tag, str(op_seen), str(op_away), op_bar, op_blind, str(op_voice), str(op_left), int(game.stats.ghost)])
	print("%s_RESULT state=%s wave=%d phase=%s infected_peak=%d shots=%d kills=%d credits=%d score=%d own_health=%.0f lowest=%.0f down=%s partner_at=%s partner_health=%.0f partner_seen_down=%s partner_moved=%s pickups=%d" % [tag, game.state, game.wave, game.phase, seen_peak, shots, game.kills, game.credits, game.score, game.player.health, lowest_health, str(game.player.down), str(partner_at.snapped(Vector3.ONE * 0.1)), partner_health, str(partner_downed), str(partner_moved), game.pickups.get_child_count()])
	print("%s_CRU seen=%s fired=%s walked=%.1f team_kills=%d team_cru_kills=%d" % [tag, str(cru_seen), str(cru_fired), cru_walked, int(game.stats.kills), int(game.stats.cru_kills)])
	print("%s_V14 %s=%s alight=%s fire=%s modifier=%s ducked=%s" % [tag, "shoved" if as_host else "blows", str(shoved) if as_host else str(blows), str(alight), str(fire_seen), modifier_seen, str(ducked)])
	game.sounds.stop_all()
	await wait(0.3)
	get_tree().call_deferred("quit", 0)

## Lets the night run for a while with the mission director at work, as it is in a game.
func _work(game: Node3D, seconds: float, until: Callable = Callable()) -> void:
	for i in range(int(seconds * 60.0)):
		game.mission.update(1.0 / 60.0)
		await get_tree().physics_frame
		if until.is_valid() and until.call():
			return

## One task of a kind with its things laid out at `places`.
func _task_at(game: Node3D, kind: String, item: String, places: Array) -> Dictionary:
	var task: Dictionary = game.mission._start_task(kind)
	task.items.clear()
	for place in places:
		task.items.append(game.mission._item(item, place))
	task.brief = 0.0
	return task

## What came with v0.17: a squad that takes over tasks (one ability in each tree), shotguns
## through shields, a squad that finds its feet over the first rounds, a fuller last round.
func _squadwork(game: Node3D) -> void:
	var player: Survivor = game.player
	var mission: MissionDirector = game.mission
	var skills: Skills = game.skills
	var stand := Vector3(0, 0.05, 22.0)
	game.profile.mode = "story"
	game.profile.modifiers = false
	game.team_enabled = true
	game.start_run()
	mission.plain()
	mission.sighting_left = 99999.0
	game.preparation_left = 9999.0
	skills.reset()
	skills.active = true
	face(game, stand, PI)
	# --- a companion that is left alone gets its breath back (no clock: its own steps)
	var mender: Teammate = game.team[0]
	var mend_from: float = mender.max_health * 0.4
	mender.health = mend_from
	mender.unhurt = 0.0
	mender.mend(Teammate.MEND_AFTER - 0.5)
	var mend_waits: bool = is_equal_approx(mender.health, mend_from)
	mender.mend(1.0)
	mender.mend(4.0)
	var mend_gains: bool = is_equal_approx(mender.health, mend_from + mender.max_health * Teammate.MEND_RATE * 5.0)
	var mend_before: float = mender.health
	mender.receive_damage(10.0)
	var mend_hit: float = mender.health
	mender.mend(Teammate.MEND_AFTER - 0.5)
	var mend_stops: bool = mend_hit < mend_before and mender.unhurt < Teammate.MEND_AFTER and is_equal_approx(mender.health, mend_hit)
	mender.down = true
	mender.mend(60.0)
	var mend_not_down: bool = is_equal_approx(mender.health, mend_hit)
	mender.down = false
	mender.mend(600.0)
	var mend_capped: bool = is_equal_approx(mender.health, mender.max_health * Teammate.MEND_TOP)
	mender.health = mender.max_health
	mender.mend(600.0)
	expect(mend_waits and mend_gains and mend_stops and mend_not_down and mend_capped and is_equal_approx(mender.health, mender.max_health) and Teammate.MEND_AFTER >= 3.0 and Teammate.MEND_RATE <= 0.03 and Teammate.MEND_TOP <= 1.0, "A companion that has not been hit for five seconds gets health back slowly, up to three quarters; a hit stops it at once, and whoever is down does not mend")
	var team: Array = game.team
	for i in range(team.size()):
		(team[i] as Teammate).global_position = stand + Vector3(-1.8 + i * 3.6, 0, -2.0)
		(team[i] as Teammate).velocity = Vector3.ZERO
	await frames(5)
	# --- one such ability in each tree
	var trees := {}
	for tree in Skills.TREES:
		for skill in Skills.TREES[tree].skills:
			for key in skill.gives:
				if MissionDirector.SQUAD_JOBS.has(key) and int(skill.ranks) == 1:
					trees[tree] = key
	var kinds := {}
	for key in MissionDirector.SQUAD_JOBS:
		for kind in MissionDirector.SQUAD_JOBS[key]:
			kinds[kind] = int(kinds.get(kind, 0)) + 1
	expect(team.size() == 2 and trees.size() == 3 and trees.sweeper == "squad_search" and trees.hunter == "squad_switch" and trees.breacher == "squad_guard" and kinds.size() == 9 and kinds.values().max() == 1, "Each tree has an ability that lets the squad take over tasks, and each a different kind of them")
	# --- without it the squad leaves the tasks to the player
	skills.chosen = "sweeper"
	var codes := _task_at(game, "codes", "corpse", [stand + Vector3(6.0, 0, -3.0), stand + Vector3(-6.0, 0, -3.0)])
	await _work(game, 2.5)
	var idle: bool = mission._open_items(codes) == 2 and (team[0] as Teammate).job.is_empty() and (team[1] as Teammate).job.is_empty()
	# --- with it they search the dead by themselves
	skills.ranks = {"sweeper_squad": 1}
	var done_before: int = game.stats.objectives
	var named := [false]
	await _work(game, 14.0, func() -> bool:
		named[0] = named[0] or "\n".join(mission.summary()).contains("hilft")
		return str(codes.state) == "done")
	expect(idle and str(codes.state) == "done" and game.stats.objectives == done_before + 1 and named[0] and player.global_position.distance_to(stand) < 0.5, "Without the ability the squad leaves the dead alone; with it the two search them for the codes while the player stands by")
	# --- somebody told to hold a place stays there
	for mate in team:
		(mate as Teammate).order = "hold"
		(mate as Teammate).hold_point = (mate as Teammate).global_position
	var more := _task_at(game, "codes", "corpse", [stand + Vector3(5.0, 0, -4.0)])
	await _work(game, 2.5)
	var held: bool = mission._open_items(more) == 1 and (team[0] as Teammate).job.is_empty() and (team[1] as Teammate).job.is_empty()
	for mate in team:
		(mate as Teammate).order = "follow"
	await _work(game, 12.0, func() -> bool: return str(more.state) == "done")
	expect(held and str(more.state) == "done", "Somebody who was told to hold a place takes no job; sent on again, the job gets done")
	# --- the hunter's squad switches things on, and leaves the dead alone
	skills.chosen = "hunter"
	skills.ranks = {"hunter_squad": 1}
	var power := _task_at(game, "power", "breaker", [stand + Vector3(5.0, 0, -3.0), stand + Vector3(-5.0, 0, -3.0)])
	var dark: bool = not game.cabin.powered
	var left_alone := _task_at(game, "codes", "corpse", [stand + Vector3(0.0, 0, -6.0)])
	await _work(game, 14.0, func() -> bool: return str(power.state) == "done")
	expect(dark and str(power.state) == "done" and game.cabin.powered and mission._open_items(left_alone) == 1, "The hunter's squad throws the breakers and the light is back; searching the dead is not what it has learnt")
	left_alone.state = "done"
	# --- the breacher's squad stands guard and starts what stands still
	skills.chosen = "breacher"
	skills.ranks = {"breacher_squad": 1}
	var zone := _task_at(game, "zone", "zone", [stand + Vector3(13.0, 0, -2.0)])
	await _work(game, 7.0, func() -> bool: return float(zone.items[0].use) > 0.02)
	var guarded: bool = float(zone.items[0].use) > 0.02 and str(zone.items[0].state) == "held" and player.global_position.distance_to(zone.items[0].pos) > MissionDirector.ZONE_RADIUS
	zone.state = "done"
	var engine := _task_at(game, "generator", "generator", [stand + Vector3(-7.0, 0, -3.0)])
	engine.left = -1.0
	await _work(game, 12.0, func() -> bool: return str(engine.items[0].state) == "running")
	var started: bool = str(engine.items[0].state) == "running"
	mission._stall(engine, engine.items[0])
	var stalled: bool = str(engine.items[0].state) == "stalled"
	await _work(game, 10.0, func() -> bool: return str(engine.items[0].state) == "running")
	var module := {"kind": "hack", "done": false, "state": "", "use": 0.0}
	var theirs: bool = not mission._squad_item({"state": "active"}, module)
	module.state = "stalled"
	theirs = theirs and mission._squad_item({"state": "active"}, module)
	expect(guarded and started and stalled and str(engine.items[0].state) == "running" and theirs, "The breacher's squad holds a marked position, starts the generator and starts it again when it stands still; the hack module it only starts again")
	engine.state = "done"
	skills.reset()
	# --- shotguns go through a shield with the breacher's ability against armour
	skills.chosen = "breacher"
	var bounced: bool = skills.shield_share("shotgun") == 0.0 and skills.shield_share("autoshotgun") == 0.0
	var bearer := game.spawn_enemy("cru_shield") as CruSoldier
	bearer.set_physics_process(false)
	bearer.position = Vector3(0, 0.05, 27.0)
	bearer.model.rotation.y = 0.0
	face(game, stand, PI)
	player.unlock("shotgun")
	await frames(3)
	var sound: float = bearer.health
	player.shot_cooldown = 0.0
	player.shoot()
	await frames(2)
	var stopped: bool = bearer.health == sound and bearer.blocks(Vector3.BACK)
	skills.ranks = {"breacher_armour": 2}
	face(game, stand, PI)
	player.climb = 0.0
	player.shot_cooldown = 0.0
	player.pump_clock = -1.0
	player.shoot()
	await frames(2)
	var through: float = sound - bearer.health
	expect(bounced and stopped and through > 0.0 and through <= int(Survivor.WEAPONS.shotgun.pellets) * float(Survivor.WEAPONS.shotgun.damage) * 1.5 * 0.5 + 0.01 and bearer.knock == Vector3.ZERO and skills.shield_share("shotgun") == 0.5 and skills.shield_share("autoshotgun") == 0.5 and skills.shield_share("rifle") == 0.5, "With two ranks of the breacher's ability against armour both shotguns shoot through a shield with half their force (%.0f), and it throws nobody back" % through)
	bearer.receive_hit(99999.0, Vector3.FORWARD)
	skills.reset()
	# --- the squad finds its feet over the first rounds
	var mate := team[0] as Teammate
	for other in team:
		# The one with a rifle: one bullet a shot.
		if int((other as Teammate).gun.pellets) == 1:
			mate = other
	var by_round := {}
	for number in [1, 4, 7, 12]:
		game.wave = number
		by_round[number] = lerpf(Teammate.GREEN_DAMAGE, 1.0, mate.seasoned())
	# On open ground beside the player, where the jobs before have not left it.
	mate.order = "hold"
	mate.hold_point = stand + Vector3(0.9, 0, 0.6)
	mate.global_position = mate.hold_point
	mate.velocity = Vector3.ZERO
	var dummy: Infected = game.spawn_enemy("mauler", "mauler_hazmat")
	dummy.set_physics_process(false)
	dummy.max_health = 50000.0
	dummy.health = 50000.0
	dummy.position = mate.global_position + Vector3(0, 0, 5.0)
	await frames(3)
	var least := {}
	for number in [1, 7]:
		game.wave = number
		var low := INF
		for shot in range(8):
			var before: float = dummy.health
			mate.ammo = 30
			mate._shoot(dummy.global_position + Vector3(0, 0.9, 0), false)
			if before - dummy.health > 0.01:
				low = minf(low, before - dummy.health)
		least[number] = low
	game.wave = 1
	mate.target = null
	mate.think_left = 0.0
	mate.hold_fire = 0.0
	mate.global_position = mate.hold_point
	dummy.position = mate.global_position + Vector3(0, 0, 6.0)
	await frames(8)
	var waits: bool = mate.target == dummy and mate.hold_fire > 0.3
	dummy.receive_hit(999999.0, Vector3.BACK)
	game.wave = 0
	var body_shot: float = float(mate.gun.damage)
	expect(is_equal_approx(by_round[1], Teammate.GREEN_DAMAGE) and by_round[4] > by_round[1] and by_round[4] < 1.0 and by_round[7] == 1.0 and by_round[12] == 1.0 and is_equal_approx(least[1], body_shot * Teammate.GREEN_DAMAGE) and is_equal_approx(least[7], body_shot * (1.0 + Teammate.ARMS_STEP * Teammate.arms_level(7))) and waits and Teammate.GREEN_DAMAGE < 0.6, "In the first round the squad's shots do %d %% of what they do from round %d on, and it holds its fire for a moment on somebody new (%s, %s, %s, factor %.2f)" % [int(Teammate.GREEN_DAMAGE * 100.0), Teammate.SEASONED_ROUND, str(least), str(by_round), str(waits), mate.damage_factor])
	# --- the last round
	expect(float(game.FINAL_SHARE) > 0.7 and float(game.FINAL_SHARE) < 0.9, "The last round brings a little more than it did, and still less than its table says")
	_wipe(game)
	game.team_enabled = false
	game.start_run()

## What came with v0.18: a Crusher that is a danger, a harder M14, a shell that can be
## watched on its way, points for all three trees with one of them in force, fire that
## lets a Charger and a Striker's growths go off harmlessly, a map in the corner, a shop
## that sells and takes back, a workbench with five lines, the holographic sight, a
## lobby that says what the router said.
func _overhaul(game: Node3D) -> void:
	var player: Survivor = game.player
	var skills: Skills = game.skills
	game.profile.mode = "survival"
	game.profile.modifiers = false
	game.team_enabled = false
	game.start_run()
	game.mission.plain()
	game.preparation_left = 9999.0
	skills.reset()
	skills.active = true
	_wipe(game)
	await frames(4)
	# --- the Crusher leaps far and low, and lands next to its prey
	face(game, Vector3(0, 0.05, 14.0), PI)
	player.health = 100.0
	var giant: Infected = game.spawn_enemy("crusher")
	giant.position = Vector3(0, 0.05, 24.0)
	giant.alert = true
	giant.special_cooldown = 0.0
	var took_off := Vector3.ZERO
	var flew := false
	var rose := 0.0
	for i in range(60 * 7):
		await get_tree().physics_frame
		if giant.jump == "air" and not flew:
			flew = true
			took_off = giant.global_position
		rose = maxf(rose, giant.global_position.y)
		if flew and giant.jump == "":
			break
	var came_down: Vector3 = giant.global_position
	var short := Vector2(came_down.x - player.global_position.x, came_down.z - player.global_position.z).length()
	giant.set_physics_process(false)
	expect(flew and took_off.distance_to(came_down) > 6.5 and short < 3.0 and rose < 0.6 and player.health < 100.0 and float(Infected.LEAP_RANGE.y) >= 11.0, "The Crusher leaps at prey ten metres away and comes down next to it (%.1f m flown, %.1f m short of it)" % [took_off.distance_to(came_down), short])
	# --- where it lands the ground shakes
	face(game, came_down + Vector3(2.0, 0, 0), PI)
	player.health = 100.0
	giant._quake(null)
	var shaken: float = 100.0 - player.health
	player.health = 100.0
	giant._quake(player)
	var spared: bool = player.health == 100.0
	face(game, came_down + Vector3(Infected.QUAKE_REACH + 1.0, 0, 0), PI)
	giant._quake(null)
	var kind: Dictionary = Infected.TYPES.crusher
	expect(is_equal_approx(float(kind.damage) * Infected.LEAP_BLOW, 44.0 * 1.05) and is_equal_approx(Infected.QUAKE_HARM, 19.5) and Infected.LEAP_SHAKE.x < 1.3, "The leap hurts a quarter less than before v0.54: its blow %.0f (was 62), the quake %.1f in its middle (was 26), and it shakes the view less" % [float(kind.damage) * Infected.LEAP_BLOW, Infected.QUAKE_HARM])
	expect(shaken > 5.0 and shaken < float(Infected.QUAKE_HARM) and spared and player.health == 100.0 and float(kind.speed) >= 2.5 and float(kind.damage) >= 40.0, "Its landing hurts whoever stands near (%.0f at two metres), but not twice whom it struck, and nobody further off" % shaken)
	giant._retire()
	giant.queue_free()
	game.alive_count -= 1
	game.boss = null
	await frames(3)
	# --- the M14 hits hard and goes through a body
	face(game, Vector3(0, 0.05, 14.0), PI)
	player.health = 100.0
	var row: Array = []
	for i in range(2):
		var body: Infected = game.spawn_enemy("mauler")
		body.set_physics_process(false)
		body.position = Vector3(0, 0.05, 19.0 + i * 1.4)
		body.health = 1000.0
		row.append(body)
	await frames(3)
	player.unlock("m14")
	player.equip_weapon("m14", true)
	player.camera.look_at((row[0] as Infected).global_position + Vector3(0, 1.1, 0))
	await frames(8)
	player.shot_cooldown = 0.0
	player.shoot()
	var first_loss: float = 1000.0 - (row[0] as Infected).health
	var second_loss: float = 1000.0 - (row[1] as Infected).health
	var rifle: Dictionary = Survivor.WEAPONS.m14
	expect(first_loss >= 99.0 and second_loss > 20.0 and int(rifle.pierce) == 1 and float(rifle.damage) * 1.0 / float(rifle.interval) > float(Survivor.WEAPONS.rifle.damage) / float(Survivor.WEAPONS.rifle.interval), "The M14 hits hard and its bullet goes on through a body (%.0f and %.0f)" % [first_loss, second_loss])
	for body in row:
		(body as Infected)._retire()
		(body as Infected).queue_free()
		game.alive_count -= 1
	await frames(2)
	# --- the launcher's shell takes its time
	face(game, Vector3(0, 0.05, 22.0), PI)
	player.unlock("launcher")
	player.equip_weapon("launcher", true)
	await frames(3)
	var flight: PackedVector3Array = player.launch_path()
	var landing: Vector3 = flight[flight.size() - 1]
	var reach := Vector2(landing.x - flight[0].x, landing.z - flight[0].z).length()
	var seconds := (flight.size() - 1) * 0.05
	expect(reach > 14.0 and reach < 30.0 and seconds > 1.0 and reach / seconds < 18.5 and float(Survivor.LAUNCH_SPEED) < 20.0 and float(Survivor.LAUNCH_SHOWN) >= seconds, "The launcher's shell can be watched on its way: %.1f m in %.2f seconds when held level" % [reach, seconds])
	# --- the launcher is an M32: one shell a second from a drum that is loaded shell by shell
	player.ammo = 6
	await frames(3)
	var m32_view: Node3D = player.weapon_models["launcher"]
	var m32_full_drum: int = m32_view.find_children("Round*", "", true, false).filter(func(node: Node) -> bool: return (node as Node3D).visible).size()
	player.shot_cooldown = 0.0
	var m32_turned := player.drum_turn
	player.shoot()
	var m32_once: bool = player.ammo == 5 and is_equal_approx(player.shot_cooldown, 1.0) and player.drum_shot >= 0.0
	await wait(0.3)
	m32_once = m32_once and player.drum_turn == m32_turned + 1
	player.shot_cooldown = 0.0
	player.trigger_held = false
	player.start_reload()
	var m32_opened: bool = player.drum_phase == "open" and player.loading_shells and player.reload_left > 1.0
	player._work_drum(player.drum_time("open"))
	var m32_filling: bool = player.drum_phase == "load" and player.ammo == 5
	WeaponView.pose_drum(m32_view, player.drum_turn, player.ammo, "load", 0.3, 1.0)
	var m32_swung: float = absf((m32_view.find_child("Front", true, false) as Node3D).rotation.z)
	var m32_carried: bool = (m32_view.get_node("Held") as Node3D).visible
	var m32_stock := player.reserve
	player._work_drum(player.drum_time("load"))
	var m32_loaded: bool = player.ammo == 6 and player.reserve == m32_stock - 1 and player.drum_phase == "close"
	player._work_drum(player.drum_time("close"))
	var m32_shut: bool = player.drum_phase == "" and not player.loading_shells and player.reload_left == 0.0
	# One more shot, then the trigger breaks the reload off: the drum is closed first.
	player.shot_cooldown = 0.0
	player.shoot()
	player.trigger_held = false
	player.start_reload()
	player._work_drum(player.drum_time("open"))
	player.trigger_held = false
	player.shoot()
	var m32_broken: bool = player.drum_phase == "close" and player.ammo == 5
	player._work_drum(player.drum_time("close"))
	expect(str(Survivor.WEAPONS.launcher.label) == "M32 GRANATWERFER" and not Survivor.WEAPONS.has("m32") and str(WeaponView.MODELS.launcher.scene).ends_with("m32.glb") and m32_full_drum == 6 and m32_once and m32_opened and m32_filling and m32_swung > 0.8 and m32_carried and m32_loaded and m32_shut and m32_broken and not Survivor.upgrade_fits("launcher", "mags"), "The launcher is the M32: it fires a shell a second and turns its drum on; its drum swings open, is filled shell by shell and closed, and the trigger closes it early")
	# --- points are spread over the trees, and one tree is in force
	player.inventory.erase("launcher")
	player.equip_weapon("rifle", true)
	var career: Dictionary = game.profile.totals.duplicate()
	for key in game.profile.totals:
		game.profile.totals[key] = 0
	game.profile.totals.victories = 40
	game.reset_skills()
	var spread := true
	for id in ["sweeper_damage", "sweeper_damage", "sweeper_damage", "sweeper_fire", "hunter_damage", "hunter_damage", "hunter_damage", "hunter_squad"]:
		spread = spread and game.learn_skill(id)
	# (Eight points at this level, for each tree: the sweeper has all of them spent below.)
	for id in ["sweeper_reload", "sweeper_reload", "sweeper_reload", "sweeper_skin"]:
		spread = spread and game.learn_skill(id)
	var all_in: bool = Skills.level_of(Skills.experience(game.profile.totals)) == 9 and skills.points_left(game.profile.totals, "sweeper") == 0 and skills.points_left(game.profile.totals, "hunter") == 4 and skills.points_left(game.profile.totals, "breacher") == 8 and skills.spent("sweeper") == 8 and skills.spent("hunter") == 4 and not game.learn_skill("sweeper_skin") and skills.barred("sweeper_skin", game.profile.totals) == "Kein Punkt frei" and skills.barred("breacher_armour", game.profile.totals) == ""
	var sweeping: bool = skills.chosen == "sweeper" and is_equal_approx(skills.value("damage_common"), 0.24) and skills.value("fire_tame") == 1.0 and skills.value("damage_special") == 0.0 and skills.value("squad_switch") == 0.0
	game.state = "menu"
	var switched: bool = game.choose_tree("hunter")
	game.state = "playing"
	var hunting: bool = skills.chosen == "hunter" and is_equal_approx(skills.value("damage_special"), 0.24) and skills.value("squad_switch") == 1.0 and skills.value("damage_common") == 0.0 and skills.value("fire_tame") == 0.0 and skills.spent() == 12
	# A row of a tree opens by the points in that tree, however many are in the others.
	var rows: bool = skills.barred("breacher_charge", {"victories": 9999}).begins_with("Erst 3 Punkte") and skills.barred("hunter_trophy", {"victories": 9999}).begins_with("Erst 7 Punkte") and skills.barred("sweeper_pierce", {"victories": 9999}) == ""
	game.hud.show_menu("main")
	var named := ""
	for node in game.hud.modal.find_children("*", "Button", true, false):
		if (node as Button).text == "KARRIERE":
			named = (node as Button).text
	game.hud.show_menu("skills")
	var marks := 0
	for node in game.hud.modal.find_children("*", "Label", true, false):
		if (node as Label).text == "AKTIV":
			marks += 1
	game.hud.hide_menu()
	# The profile keeps the ranks of every tree and the tree in force.
	var kept := Skills.new()
	kept.adopt(game.profile.skills, game.profile.skill_tree)
	var stored: bool = game.profile.skill_tree == "hunter" and kept.chosen == "hunter" and kept.spent("sweeper") == 8 and kept.spent("hunter") == 4 and kept.rank("sweeper_fire") == 1
	game.profile.totals = career
	game.reset_skills()
	expect(spread and all_in and sweeping and switched and hunting and rows and named == "KARRIERE" and marks == 1 and stored and skills.spent() == 0, "Points go into each of the trees; only the tree in force counts, another can be put in force without losing a point, and the profile keeps all of it")
	# --- what the sweeper's flamethrower sets alight goes off without harm
	var post := Vector3(0, 0.05, 22.0)
	skills.chosen = "sweeper"
	skills.ranks = {"sweeper_damage": 3, "sweeper_fire": 1}
	player.unlock("flamer")
	player.equip_weapon("flamer", true)
	var harms: Array = []
	var torn: Array = []
	for tame in [true, false]:
		if not tame:
			skills.ranks.erase("sweeper_fire")
		_wipe(game)
		await frames(3)
		face(game, post, PI)
		player.health = 100.0
		var bomb: Infected = game.spawn_enemy("charger")
		bomb.set_physics_process(false)
		bomb.position = post + Vector3(0, 0, 2.2)
		bomb.health = 1.0
		var near_it: Infected = game.spawn_enemy("mauler")
		near_it.set_physics_process(false)
		near_it.position = post + Vector3(2.4, 0, 3.4)
		near_it.health = 2000.0
		await frames(3)
		player.shot_cooldown = 0.0
		player.shoot()
		await wait(0.5)
		harms.append(100.0 - player.health)
		torn.append(2000.0 - near_it.health)
	expect(harms[0] == 0.0 and harms[1] > 10.0 and torn[0] > 20.0 and torn[1] > 20.0, "A Charger the sweeper's flamethrower set alight bursts without harming him (%.0f; without the ability %.0f), and still tears the infected beside it apart" % [harms[0], harms[1]])
	# A Striker's growths: charred, and they only fizzle out.
	skills.ranks = {"sweeper_damage": 3, "sweeper_fire": 1}
	_wipe(game)
	await frames(3)
	face(game, post, PI)
	player.health = 100.0
	var runner: Infected = game.spawn_enemy("striker", "striker")
	runner.set_physics_process(false)
	runner.position = post + Vector3(0, 0, 2.0)
	runner.shed = true
	runner.health = 1.0
	await frames(3)
	player.shot_cooldown = 0.0
	player.shoot()
	await frames(3)
	var charred := 0
	for growth in game.fx.growths:
		if growth.spent:
			charred += 1
	await wait(3.6)
	var fizzled: bool = charred == 3 and game.fx.growths.is_empty() and player.health == 100.0
	# The fire has to be burning: once it is out, a Charger is as dangerous as ever.
	var late: Infected = game.spawn_enemy("charger")
	late.set_physics_process(false)
	late.position = post + Vector3(0, 0, 2.2)
	await frames(2)
	game.scorch(late, 1.0, Vector3.FORWARD, null, 0.2, true)
	var lit: bool = late.burn_tame and late.burn_left > 0.0
	late._burn(0.3)
	var out: bool = not late.burn_tame and late.burn_left <= 0.0
	late.receive_hit(99999.0, Vector3.FORWARD)
	await wait(0.5)
	expect(fizzled and lit and out and player.health < 100.0 and Skills.tree_of("sweeper_fire") == "sweeper" and int(Skills.find("sweeper_fire").tier) == 2, "The growths of a Striker that burnt come off charred and only fizzle out; once the fire is out a Charger is as dangerous as before")
	_wipe(game)
	await wait(0.5)
	skills.reset()
	player.health = 100.0
	player.inventory.erase("flamer")
	player.equip_weapon("rifle", true)
	# --- the map in the corner
	_wipe(game)
	await frames(3)
	var map: Minimap = game.hud.minimap
	map._draw_plans()
	var drawn: bool = map.plans.size() == 3
	for level in range(map.plans.size()):
		drawn = drawn and Vector2i((map.plans[level] as Texture2D).get_size()) == game.cabin.navigation[level].region.size
	face(game, post, 0.0)
	var shown := {}
	for entry in [["mauler", Vector3(0, 0, -8.0)], ["cru_assault", Vector3(8.0, 0, 0)], ["charger", Vector3(-8.0, 0, 0)], ["mauler", Vector3(0, 0, 70.0)]]:
		var body: Infected = game.spawn_enemy(str(entry[0]))
		body.set_physics_process(false)
		body.position = post + (entry[1] as Vector3)
		shown[body] = true
	var ghost: Infected = game.spawn_stalker(post + Vector3(3.0, 0, -3.0), "watch", player)
	ghost.set_physics_process(false)
	await frames(3)
	var spots: Array = map.marks()
	var reds: Array = spots.filter(func(mark: Dictionary) -> bool: return mark.color == Minimap.COMMON)
	var blues: Array = spots.filter(func(mark: Dictionary) -> bool: return mark.color == Minimap.SOLDIER)
	var ambers: Array = spots.filter(func(mark: Dictionary) -> bool: return mark.color == Minimap.SPECIAL)
	var placed: bool = spots.size() == 4 and reds.size() == 2 and blues.size() == 1 and ambers.size() == 1
	if placed:
		var near_red: Dictionary = reds[0] if not reds[0].rim else reds[1]
		var far_red: Dictionary = reds[1] if not reds[0].rim else reds[0]
		# Ahead is up, right is right; what is too far off sits on the rim, behind is down.
		placed = (near_red.at as Vector2).y < -15.0 and absf((near_red.at as Vector2).x) < 2.0 and (blues[0].at as Vector2).x > 15.0 and absf((blues[0].at as Vector2).y) < 2.0 and (ambers[0].at as Vector2).x < -15.0
		placed = placed and far_red.rim and is_equal_approx((far_red.at as Vector2).y, Minimap.SIZE * 0.5 - Minimap.RIM) and not near_red.rim and str(blues[0].shape) == "square" and str(ambers[0].shape) == "ring" and str(near_red.shape) == "dot"
	# Turned a quarter to the left, what stood on the left is ahead.
	face(game, post, PI * 0.5)
	var turned: Array = map.marks().filter(func(mark: Dictionary) -> bool: return mark.color == Minimap.SPECIAL)
	var follows: bool = turned.size() == 1 and (turned[0].at as Vector2).y < -15.0 and absf((turned[0].at as Vector2).x) < 2.0
	# Somebody on another floor is pale.
	face(game, post, 0.0)
	for body in shown:
		if (body as Infected).kind == "cru_assault":
			(body as Infected).position = (game.cabin.points.gallery as Vector3) + Vector3(0, 0.05, 0)
	await frames(2)
	var pale := false
	for mark in map.marks():
		pale = pale or (is_equal_approx((mark.color as Color).a, Minimap.ELSEWHERE) and (mark.color as Color).is_equal_approx(Color(Minimap.SOLDIER, Minimap.ELSEWHERE)))
	var corner: bool = map.get_parent() == game.hud.play_ui and map.offset_right == -20.0 and map.offset_top == 12.0 and is_equal_approx(map.offset_right - map.offset_left, Minimap.SIZE)
	expect(drawn and placed and follows and pale and corner and Minimap.COMMON != Minimap.SPECIAL and Minimap.SPECIAL != Minimap.SOLDIER and Minimap.COMMON != Minimap.SOLDIER, "A map in the top right corner: walls of each level, ahead is up; common infected, special ones and soldiers each in a colour of their own, the far ones on its rim, those on another floor pale, the Stalker never")
	ghost._retire()
	ghost.queue_free()
	for body in shown:
		(body as Infected)._retire()
		(body as Infected).queue_free()
		game.alive_count -= 1
	await frames(2)
	# --- the shop: a weapon can be sold, and what goes for a new one can be chosen
	game.start_run()
	game.mission.plain()
	game.preparation_left = 9999.0
	skills.reset()
	var hud: SurvivalHUD = game.hud
	var shelf: Vector3 = game.cabin.points.shop
	var bench := Vector3.ZERO
	for station in game.cabin.stations:
		if station.kind == "upgrade":
			bench = (station.pos as Vector3) + Vector3(0, 0.05, 1.0)
	game.wave = 3
	game.credits = 3000
	player.position = shelf + Vector3(0, 0.05, 0.6)
	game.interact()
	var screen: ShopScreen = hud.counter
	var opened: bool = game.state == "shop" and screen != null and screen.mode == "shop"
	var lone: bool = not game.sell_weapon("pistol") and player.inventory.has("rifle")
	var armed: bool = game.sell_weapon("rifle") and not player.inventory.has("rifle") and player.current_weapon == "pistol" and game.credits == 3000
	var back: bool = game.buy_weapon("ak") and game.sell_weapon("ak") and player.current_weapon == "pistol" and game.credits == 3000 - 300 + 150
	# Two rifles are carried without a sling (v0.68); a third takes the place of the one the
	# buyer names.
	var two: bool = game.buy_weapon("g36") and game.buy_weapon("m14") and player.carried("primary").size() == 2 and game.credits == 2850 - 450 - 320
	var choices: Array = player.replaceable("ak")
	var usual: String = game.outgoing("ak")
	var picks_one: bool = choices.size() == 2 and usual == "m14" and choices[0] == "m14" and choices.has("g36") and game.weapon_cost("ak") == 300 - 160 and game.weapon_cost("ak", "g36") == 300 - 225 and game.outgoing("ak", "pistol") == "m14"
	var chosen: bool = game.buy_weapon("ak", "g36") and player.inventory.has("ak") and player.inventory.has("m14") and not player.inventory.has("g36") and game.credits == 2080 - 75
	expect(opened and lone and armed and back and two and picks_one and chosen and hud.counter == screen, "The shop takes a weapon back for half its price (never the last one), and the buyer chooses which weapon goes for a new one")
	# --- its screen: a list, the weapon picked in it turning in a picture, one button
	hud._open_tab("weapons")
	screen.pick("weapon", "g36")
	var rifles := 0
	for id in Survivor.ORDER:
		if str(Survivor.WEAPONS[id].get("group", "weapons")) == "weapons":
			rifles += 1
	var shown_gun: Node3D = screen.stage.models.get("g36")
	var bare := shown_gun != null
	if bare:
		for node in shown_gun.find_children("*", "", true, false):
			bare = bare and not str(node.name).begins_with("Hand") and str(node.name) != "Support"
		bare = bare and (shown_gun.get_meta("size") as Vector3).z > 0.6 and shown_gun.find_child("Magazine", true, false) != null and shown_gun.find_child("Mod_reddot", true, false) != null
	var offered: bool = screen.row_buttons.size() == rifles and screen.stage.shown == "g36" and screen.stage.visible and screen.action != null and screen.action.text.begins_with("TAUSCHEN") and not screen.action.disabled
	screen.pick("weapon", "ak")
	var mine: bool = screen.action.text.begins_with("VERKAUFEN") and str(screen.weapon_state("ak")[0]).begins_with("DABEI")
	# A part is shown on its weapon before it is bought.
	screen.pick("weapon", "ak")
	screen.editor_slot = "sight"
	screen.editor_part = "scope"
	screen._fill_detail()
	var tried: bool = (screen.stage.models.ak as Node3D).find_child("Mod_scope", true, false).visible and not player.owns_part("ak", "scope") and screen.action.text.begins_with("KAUFEN")
	screen.editor_slot = ""
	screen.editor_part = ""
	# What gets used up is bought from its line.
	hud._open_tab("use")
	var quick: Button = null
	for shelf_row in screen.row_buttons:
		if (shelf_row as Button).text == str(Survivor.GOODS.grenade.label):
			for child in (shelf_row as Button).get_children():
				if child is Button:
					quick = child
	var before_buy: int = game.credits
	if quick != null:
		quick.pressed.emit()
	expect(bare and offered and mine and tried and quick != null and int(player.items.grenade) == 1 and game.credits == before_buy - 60 and hud.counter == screen and screen.stock("grenade").begins_with("●○"), "The shop's screen lists what is on sale, shows the picked weapon by itself (no hands) with a part tried on, and stays as it is when something is bought")
	game.resume_run()
	# --- the workbench: five lines to choose from, each for one weapon
	player.position = bench
	player.equip_weapon("ak", true)
	game.credits = 3000
	game.interact()
	screen = hud.counter
	var benched: bool = game.state == "bench" and screen.mode == "bench" and screen.row_buttons.size() == player.inventory.size() and str(screen.picked.get("id", "")) == "ak"
	var plain_kick: float = float(player.gun().kick)
	var plain_cap: int = player.reserve_cap("ak")
	var plain_reload: float = player.reload_of("ak")
	var pockets: int = player.reserve
	var raised := true
	for line in ["damage", "mags", "pouch", "drill", "brace"]:
		raised = raised and game.upgrade_price("ak", line) == game.price(int(Survivor.UPGRADES[line].prices[0])) and game.buy_upgrade(line)
	var worked: bool = is_equal_approx(player.damage_of("ak"), float(Survivor.WEAPONS.ak.damage) + 10.0) and player.magazine_size() == 45 and player.ammo == 45 and player.reserve_cap("ak") == int(round(plain_cap * 1.25)) and player.reserve == pockets + player.reserve_cap("ak") - plain_cap and is_equal_approx(player.reload_of("ak"), plain_reload * 0.88) and is_equal_approx(float(player.gun().kick), plain_kick * 0.85)
	var paid: bool = game.credits == 3000 - 250 - 200 - 150 - 180 - 150 and game.upgrade_price("ak", "mags") == -1 and not game.buy_upgrade("mags") and game.upgrade_price("ak", "pouch") == 220
	# Another weapon has lines of its own; not every line is for every weapon.
	var own_lines: bool = player.upgrade("m14", "damage") == 0 and game.buy_upgrade("damage", "m14") and player.upgrade("m14", "damage") == 1 and player.upgrade("ak", "damage") == 1
	var fitting: bool = not Survivor.upgrade_fits("nitro", "mags") and not Survivor.upgrade_fits("flamer", "brace") and Survivor.upgrade_fits("flamer", "damage") and screen.line_effect("ak", "damage").contains("→")
	game.resume_run()
	# What was done to a weapon goes with it.
	player.position = shelf + Vector3(0, 0.05, 0.6)
	game.interact()
	player.equip_weapon("pistol", true)
	var gone: bool = game.sell_weapon("ak") and game.buy_weapon("ak") and player.upgrade("ak", "damage") == 0 and player.magazine_of("ak") == 30
	game.resume_run()
	expect(benched and raised and worked and paid and own_lines and fitting and gone and game.state == "playing", "The workbench has five lines to choose from (damage, magazine, pockets, reload, steadiness), each for one weapon and each with its price; they go with the weapon")
	# --- the reflex sight is a compact round red dot, on every gun that takes one
	var sights := 0
	# (Since v0.68 the sidearms take the reflex sight as well: their mounts are WeaponView.MOD_MOUNTS.)
	var seated := true
	for id in Survivor.ATTACHMENTS:
		var gun_view: Node3D = player.weapon_models[id]
		var spec: Dictionary = WeaponView.mod_mount(id)
		var part := gun_view.get_node_or_null("Mod_reddot") as Node3D
		if part == null:
			seated = false
			continue
		var bodies := 0
		var panes := 0
		var finest := INF
		var mark_z := 0.0
		for node in part.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh.mesh is QuadMesh:
				panes += 1
				if (mesh.mesh as QuadMesh).size.x < finest:
					finest = (mesh.mesh as QuadMesh).size.x
					mark_z = mesh.position.z
			elif mesh.get_surface_override_material(0) == WeaponView.holo_material and mesh.layers == 2:
				bodies += 1
		var rail_y: float = (spec.mount as Vector3).y + float(spec.rail)
		var size: float = WeaponView.dot_size(id)
		var tube_z: float = (spec.mount as Vector3).z + float(spec.optic)
		var centre: float = (spec.mount as Vector3).y + WeaponView.sight_height(id, "reddot")
		var eye: Vector3 = WeaponView.sight_aim(id, "reddot")
		# One body and three panes (lens, glow, dot); the dot sits on the lens near the front of
		# the tube; the eye is behind the tube on its axis; the tube stands on the rail, and its
		# lens is clear above iron sights that stay up.
		seated = seated and bodies == 1 and panes == 3 and absf(mark_z - (tube_z - WeaponView.DOT_LENGTH * size * 0.2)) < 0.002
		seated = seated and is_equal_approx(-eye.y, centre) and is_equal_approx(-eye.z, tube_z + WeaponView.DOT_LENGTH * size * 0.5 + WeaponView.DOT_EYE * size)
		seated = seated and (bool(spec.get("folding", false)) or centre - WeaponView.DOT_RADIUS * size > (spec.mount as Vector3).y + float(spec.irons)) and centre - (WeaponView.DOT_RADIUS + WeaponView.DOT_WALL) * size >= rail_y - 0.0005
		sights += 1
	expect(sights == 15 and seated and WeaponView.dot_size("revolver") < 1.0 and WeaponView.dot_size("rifle") == 1.0 and WeaponView.holo_material != null and WeaponView.holo_material.use_fov_override, "The reflex sight is a compact round red dot on all fourteen guns that take parts: it stands on the rail, its lens clear above the iron sights, the dot in the middle")
	# --- the lobby says what the router said
	var link: NetLink = game.net
	var sorted: bool = NetLink.reachable("203.0.113.7") and NetLink.reachable("172.32.1.1") and not NetLink.reachable("192.168.178.27") and not NetLink.reachable("10.0.0.5") and not NetLink.reachable("172.20.1.1") and not NetLink.reachable("100.72.3.4") and not NetLink.reachable("192.0.0.2") and not NetLink.reachable("")
	var said := {}
	for outcome in ["open", "refused", "walled", "none"]:
		link.hosting = true
		link._forwarded("203.0.113.7", outcome)
		game.hud.show_menu("host")
		var words := ""
		for node in game.hud.modal.find_children("*", "Label", true, false):
			words += (node as Label).text + "\n"
		said[outcome] = words
		link.close()
	game.hud.hide_menu()
	var truthful: bool = str(said.open).contains("geöffnet") and str(said.open).contains("203.0.113.7") and str(said.refused).contains("NICHT von selbst") and not str(said.refused).contains("geöffnet") and str(said.walled).contains("nicht direkt erreichbar") and not str(said.walled).contains("203.0.113.7") and str(said.none).contains("keine automatische Freigabe")
	# An answer that comes after the match was closed changes nothing.
	link._forwarded("203.0.113.7", "open")
	expect(sorted and truthful and link.forward == "" and link.public_address == "" and link.router == null and not link.hosting, "The host's lobby says what the router said to the request for the port - opened, refused, or no address of its own - and nothing of it outlasts the match")

## What a blast of this style, set off two metres in front of the survivor, takes off his
## health ("blast": an explosive of his own; anything else: somebody else's).
func _blast_harm(game: Node3D, style: String) -> float:
	var player: Survivor = game.player
	player.health = 100.0
	player.armor = 0.0
	var centre: Vector3 = player.global_position + Vector3(0, 0.9, 0) - player.global_basis.z * 2.0
	if style == "blast":
		game.blast(centre, Throwable.BLAST[0], Throwable.BLAST[1], 0.0)
	else:
		game.explode(centre, Throwable.BLAST[0], Throwable.BLAST[1], 0.0, style)
	var lost: float = 100.0 - player.health
	player.health = 100.0
	return lost

## The wish of a tree of abilities: one weapon of the tree's list, named by the player,
## that is cheaper and earlier in the farm's shop. (What it does to the caches of the
## second mission: _hive_wish.)
func _wish(game: Node3D) -> void:
	var player: Survivor = game.player
	var skills: Skills = game.skills
	game.profile.mode = "survival"
	game.profile.modifiers = false
	game.team_enabled = false
	game.start_run()
	game.mission.plain()
	game.preparation_left = 9999.0
	skills.reset()
	skills.wishes.clear()
	skills.active = true
	_wipe(game)
	await frames(3)
	# --- the lists: one ability with two ranks in each tree, lists that differ
	var shaped := true
	var all_plain := {}
	var all_heavy := {}
	for tree: String in Skills.TREES:
		var skill: Dictionary = Skills.find(tree + "_wish")
		var plain: Array = Skills.WISHES[tree].plain
		var heavy: Array = Skills.WISHES[tree].heavy
		shaped = shaped and not skill.is_empty() and int(skill.ranks) == 2 and Skills.tree_of(tree + "_wish") == tree and plain.size() >= 2 and heavy.size() >= 2
		for id: String in plain:
			shaped = shaped and Survivor.WEAPONS.has(id) and int(Survivor.WEAPONS[id].slot) != 3 and not HiveCaches.sells(id)
			all_plain[id] = int(all_plain.get(id, 0)) + 1
		for id: String in heavy:
			shaped = shaped and Survivor.WEAPONS.has(id) and int(Survivor.WEAPONS[id].slot) == 3 and not HiveCaches.sells(id) and Skills.weapon_tree(id) == ""
			all_heavy[id] = int(all_heavy.get(id, 0)) + 1
		for other: String in Skills.TREES:
			if other != tree:
				var shared := 0
				for id: String in plain + heavy:
					shared += 1 if (Skills.WISHES[other].plain as Array).has(id) or (Skills.WISHES[other].heavy as Array).has(id) else 0
				# (Two trees may share a weapon that fits both; no list is half another's.)
				shaped = shaped and shared * 2 < plain.size() + heavy.size()
	var covered := true
	for id: String in HiveCaches.found_only():
		covered = covered and (all_plain.has(id) or all_heavy.has(id))
	expect(shaped and covered, "Each tree has a wish with two ranks and a list of its own - light weapons for the first rank, heavy ones for the second -; a weapon is in two lists at the most where it fits both, and every weapon that has to be found can be wished for in some tree")
	# --- naming it: by rank, by tree in force, and safely from a profile
	var none: bool = skills.wish_list("sweeper").is_empty() and not skills.set_wish("sweeper", "shotgun") and skills.wish() == ""
	skills.ranks = {"sweeper_damage": 3, "sweeper_wish": 1, "breacher_heavy": 3, "breacher_wish": 2}
	skills.chosen = "sweeper"
	var first: bool = skills.wish_list("sweeper") == (["p90", "mp7", "shotgun", "hornet"] as Array[String]) and not skills.set_wish("sweeper", "minigun") and not skills.set_wish("sweeper", "m14") and skills.set_wish("sweeper", "shotgun") and skills.wish() == "shotgun"
	var second: bool = skills.wish_list("breacher").has("mg") and skills.set_wish("breacher", "mg") and skills.wish() == "shotgun" and skills.wish("breacher") == "mg"
	skills.chosen = "breacher"
	var switched: bool = skills.wish() == "mg"
	# (A rank taken back: the heavy wish rests, and counts again with the rank.)
	skills.ranks["breacher_wish"] = 1
	var rests: bool = skills.wish() == ""
	skills.ranks["breacher_wish"] = 2
	var cycled: Array[String] = []
	skills.wishes["hunter"] = ""
	skills.ranks["hunter_wish"] = 2
	for i in range(6):
		skills.wishes["hunter"] = skills.next_wish("hunter")
		cycled.append(str(skills.wishes["hunter"]))
	var kept := Skills.new()
	kept.adopt({"sweeper_wish": 2, "hunter_wish": 5}, "sweeper")
	kept.adopt_wishes({"sweeper": "minigun", "hunter": "launcher", "breacher": "nonsense", "nobody": "mg", "x": 7})
	var safe: bool = kept.wish() == "minigun" and kept.wish("hunter") == "" and kept.wishes.size() == 1 and kept.rank("hunter_wish") == 2
	kept.adopt_wishes("nonsense")
	safe = safe and kept.wishes.is_empty() and kept.wish() == ""
	var written: bool = game.set_wish("breacher", "launcher") and str(game.profile.wishes.get("breacher", "")) == "launcher" and (game.profile.kept().wishes as Dictionary).has("breacher") and not game.set_wish("breacher", "sniper")
	expect(none and first and second and switched and rests and cycled == (["m14", "badger", "revolver", "sniper", "svd", ""] as Array[String]) and safe and written, "A wish is named out of the tree's list - a heavy weapon only with the second rank -, the one that counts is that of the tree in force, a click goes through the list and back to none, it is kept with the profile, and what a profile holds that is no wish is left out")
	# --- on the farm: cheaper, and where the shop has it from a round on, earlier
	skills.set_wish("breacher", "launcher")
	var early: bool = game.weapon_round("launcher") == int(Survivor.WEAPONS.launcher.from_round) - Skills.WISH_ROUNDS and game.weapon_round("mg") == int(Survivor.WEAPONS.mg.from_round) and game.weapon_round("rifle") == 0
	var cheap: bool = game.shelf("launcher") == game.price(int(round(int(Survivor.WEAPONS.launcher.price) * (1.0 - Skills.WISH_CUT)))) and game.shelf("mg") == game.price(int(Survivor.WEAPONS.mg.price))
	skills.open_all = false
	game.credits = 5000
	game.wave = int(Survivor.WEAPONS.launcher.from_round) - Skills.WISH_ROUNDS
	game.cabin.set_shop_open(true, true)
	player.position = beside(game, "shop", Vector3.ZERO)
	game.open_shop()
	var before: int = game.credits
	var bought: bool = game.state == "shop" and not game.buy_weapon("mg2") and game.buy_weapon("launcher") and before - game.credits == game.price(int(round(int(Survivor.WEAPONS.launcher.price) * (1.0 - Skills.WISH_CUT))))
	game.resume_run()
	skills.chosen = "sweeper"
	var others: bool = game.weapon_round("launcher") == int(Survivor.WEAPONS.launcher.from_round) and game.shelf("launcher") == game.price(int(Survivor.WEAPONS.launcher.price)) and game.shelf("shotgun") < game.price(int(Survivor.WEAPONS.shotgun.price))
	expect(early and cheap and bought and others, "On the farm the weapon wished for costs a quarter less and is in the shop two rounds earlier (the launcher from round %d); with another tree in force it is that tree's wish that counts" % game.weapon_round("launcher"))
	# --- the page: the wish is named there, by a click
	game.state = "menu"
	skills.chosen = "breacher"
	game.hud.show_menu("skills")
	var shown := 0
	var chip: Button = null
	for node in game.hud.modal.find_children("*", "Button", true, false):
		if (node as Button).text.begins_with("WUNSCH"):
			shown += 1
			if (node as Button).text.contains(str(Survivor.WEAPONS.launcher.label)):
				chip = node as Button
	var had_chip: bool = chip != null
	if had_chip:
		chip.pressed.emit()
	await frames(2)
	var clicked: bool = had_chip and skills.wish() == "mg" and str(game.profile.wishes.get("breacher", "")) == "mg"
	game.hud.hide_menu()
	game.state = "playing"
	expect(shown == 3 and clicked, "The page of abilities shows the wish of every tree that has the rank with the weapon's name, and a click on it names the next of the list")
	_wipe(game)
	skills.reset()
	skills.wishes.clear()
	game.profile.wishes = {}
	game.wave = 0
	player.inventory.erase("launcher")
	player.equip_weapon("rifle", true)
	await frames(3)

## What a wish does to the caches of the second mission (called with its map loaded):
## dealt 200 nights with and without it.
func _hive_wish(game: Node3D, sites: Array) -> void:
	var caches: HiveCaches = game.hive.caches
	var skills: Skills = game.skills
	var certain := true
	var report: Array[String] = []
	for wish: String in ["shotgun", "m14", "mg", "minigun"]:
		var heavy: bool = int(Survivor.WEAPONS[wish].slot) == 3
		var plain_early := 0
		var anywhere := 0
		var sealed_with := 0
		for night in range(1, 201):
			var without: Dictionary = HiveCaches.deal(night, sites)
			var with: Dictionary = HiveCaches.deal(night, sites, wish)
			var places: Array = []
			for index: int in with:
				if str(with[index]) == wish:
					places.append(index)
			# Exactly one cache holds it, in the villa or the station; a light one never
			# behind a lock.
			certain = certain and places.size() == 1 and with == HiveCaches.deal(night, sites, wish)
			if places.size() == 1:
				var place: Dictionary = sites[places[0]]
				certain = certain and int(place.depth) <= HiveCaches.WISH_DEPTH and (heavy or not bool(place.sealed)) and with.size() >= without.size() and with.size() <= without.size() + 1
				sealed_with += 1 if bool(place.sealed) else 0
			for index: int in without:
				if str(without[index]) == wish:
					anywhere += 1
					plain_early += 1 if int(sites[index].depth) <= HiveCaches.WISH_DEPTH else 0
		# (Without the wish: not in every night, and that early in fewer than three of
		# four - for a heavy one in none: the dice put those deep into the facility.)
		certain = certain and anywhere < 200 and plain_early < 150
		report.append("%s %d/%d" % [wish, anywhere, plain_early])
	var plain_deal: Dictionary = HiveCaches.deal(7, sites)
	var no_wish: bool = HiveCaches.deal(7, sites, "") == plain_deal and HiveCaches.deal(7, sites, "rifle") == plain_deal and HiveCaches.deal(7, sites, "nonsense") == plain_deal
	# A night that begins: the wish of the tree in force is the night's own.
	var ranks_then: Dictionary = skills.ranks.duplicate()
	var tree_then: String = skills.chosen
	var wishes_then: Dictionary = skills.wishes.duplicate()
	skills.ranks = {"hunter_damage": 3, "hunter_wish": 1}
	skills.chosen = "hunter"
	skills.wishes = {"hunter": "m14"}
	caches.begin("landing")
	var lies := 0
	for site: Dictionary in caches.sites:
		lies += 1 if str(site.holds) == "m14" and str(site.state) == "shut" and int(site.depth) <= HiveCaches.WISH_DEPTH and not bool(site.sealed) else 0
	var begun: bool = caches.wish == "m14" and lies == 1
	skills.ranks = ranks_then
	skills.chosen = tree_then
	skills.wishes = wishes_then
	caches.begin("landing")
	expect(certain and no_wish and begun and caches.wish == "", "In 200 nights of the second mission the weapon wished for lies every time in exactly one cache of the villa or the station - a light one never behind a lock -, where the dice alone leave it out of some nights and put it that early in far fewer (of 200 nights without the wish, with it at all / that early: %s); no wish and a weapon that cannot be wished for deal the night as ever, and a night that begins takes the wish of the tree in force" % ", ".join(PackedStringArray(report)))

## The breacher's tree: heavy gear, explosives and armour - his own blasts are a scratch to
## him, and his are the only hits that go through the Crusher's shell.
func _breacher(game: Node3D) -> void:
	var player: Survivor = game.player
	var skills: Skills = game.skills
	game.profile.mode = "survival"
	game.profile.modifiers = false
	game.team_enabled = false
	game.start_run()
	game.mission.plain()
	game.preparation_left = 9999.0
	skills.reset()
	skills.active = true
	_wipe(game)
	await frames(4)
	var stand := Vector3(0, 0.05, 22.0)
	face(game, stand, PI)
	await frames(2)
	# --- the tree, and what a profile saved with the old one keeps of it
	var entries: Array = Skills.TREES.breacher.skills
	var full := {}
	var all_ranks := 0
	for entry: Dictionary in entries:
		full[str(entry.id)] = int(entry.ranks)
		all_ranks += int(entry.ranks)
	var old := Skills.new()
	old.adopt({"breacher_armour": 3, "breacher_plates": 2, "breacher_frag": 3, "breacher_shield": 1, "breacher_head": 3, "breacher_shield2": 1, "breacher_squad": 1}, "breacher")
	var moved: bool = old.chosen == "breacher" and old.rank("breacher_armour") == 3 and old.rank("breacher_plates") == 2 and old.rank("breacher_frag") == 3 and old.rank("breacher_squad") == 1 and old.spent("breacher") == 9 and old.ranks.size() == 4
	var texts: bool = Skills.note(Skills.find("breacher_frag"), 3) == "Eigene Explosionen schaden dir 90 % weniger, fremde 36 %" and Skills.note(Skills.find("breacher_frag"), 1) == "Eigene Explosionen schaden dir 30 % weniger, fremde 12 %" and Skills.note(Skills.find("breacher_plates"), 3) == "Westen fangen 60 % mehr ab, Kugeln schaden 24 % weniger" and Skills.note(Skills.find("breacher_charge"), 2) == "Deine Sprengsätze: +30 % Schaden, +20 % Radius" and Skills.note(Skills.find("breacher_shell"), 1) == "Crusher-Panzer: schweres Gerät, Sprengsätze 75 % durch" and Skills.note(Skills.find("sweeper_damage"), 3) == "+24 % Schaden gegen gewöhnliche Infizierte"
	var gear: bool = Skills.heavy_gear("mg") and Skills.heavy_gear("mg2") and Skills.heavy_gear("minigun") and Skills.heavy_gear("launcher") and Skills.heavy_gear("shotgun") and Skills.heavy_gear("autoshotgun") and Skills.heavy_gear("sniper") and Skills.heavy_gear("fifty") and not Skills.heavy_gear("rifle") and not Skills.heavy_gear("ak") and not Skills.heavy_gear("revolver") and not Skills.heavy_gear("nonsense")
	expect(entries.size() == 10 and all_ranks == 22 and str(Skills.TREES.breacher.focus) == "Schweres Gerät, Sprengstoff, Panzerung" and moved and texts and gear, "The breacher's tree is one of heavy gear, explosives and armour: nine abilities with more ranks than a player has points; a profile saved with the old tree keeps its points in the abilities that are still there and has the others free; heavy gear is the shotguns and whatever is carried as a heavy weapon")
	# --- his own explosives are a scratch to him, and other blasts hurt him less
	player.plate_level = 0
	skills.chosen = "breacher"
	var plain_harm: float = _blast_harm(game, "blast")
	skills.ranks = {"breacher_frag": 1}
	var first_harm: float = _blast_harm(game, "blast")
	skills.ranks = {"breacher_frag": 3}
	var own_harm: float = _blast_harm(game, "blast")
	var charger_harm: float = _blast_harm(game, "charger")
	var frag_harm: float = _blast_harm(game, "frag")
	var shares: bool = is_equal_approx(skills.harm_factor("blast", ""), Skills.OWN_BLAST_LEFT) and is_equal_approx(skills.harm_factor("burst", ""), 0.64) and is_equal_approx(skills.harm_factor("frag", "cru"), 0.64) and is_equal_approx(skills.harm_factor("", "common"), 1.0)
	skills.chosen = "sweeper"
	var other_harm: float = _blast_harm(game, "blast")
	skills.chosen = "breacher"
	expect(plain_harm > 20.0 and is_equal_approx(first_harm, plain_harm * 0.7) and is_equal_approx(own_harm, plain_harm * 0.1) and own_harm < 5.0 and is_equal_approx(charger_harm, plain_harm * 0.64) and is_equal_approx(frag_harm, plain_harm * 0.64) and is_equal_approx(other_harm, plain_harm) and shares and is_equal_approx(Skills.OWN_BLAST_LEFT, 0.1), "A shell of his own two metres away takes %.1f off a breacher with every rank of the ability, a tenth of the %.1f it takes off anybody else (seven tenths with one rank); a Charger's blast and a grenade of the C.R.U. hurt him 36 %% less; with another tree in force none of it counts" % [own_harm, plain_harm])
	# --- his explosives reach further and hit harder
	var dummy: Infected = game.spawn_enemy("mauler")
	var rim: Infected = game.spawn_enemy("mauler")
	for foe: Infected in [dummy, rim]:
		foe.set_physics_process(false)
		foe.max_health = 5000.0
		foe.health = 5000.0
	dummy.position = Vector3(0, 0.05, 44.0)
	rim.position = Vector3(7.0, 0.05, 44.0)
	await frames(2)
	var at := Vector3(0, 0.95, 44.0)
	skills.ranks = {}
	game.blast(at, 6.5, 0.0, 280.0)
	var small_hit: float = 5000.0 - dummy.health
	var small_rim: float = 5000.0 - rim.health
	dummy.health = 5000.0
	skills.ranks = {"breacher_charge": 2}
	game.blast(at, 6.5, 0.0, 280.0)
	var big_hit: float = 5000.0 - dummy.health
	var big_rim: float = 5000.0 - rim.health
	# (A grenade thrown at the survivors is nobody's own: it stays as it is.)
	dummy.health = 5000.0
	rim.health = 5000.0
	game.blast(at, 6.5, 0.0, 280.0, "frag")
	var foreign: bool = is_equal_approx(5000.0 - dummy.health, 280.0) and rim.health == 5000.0
	dummy.health = 5000.0
	expect(is_equal_approx(small_hit, 280.0) and small_rim == 0.0 and is_equal_approx(big_hit, 364.0) and is_equal_approx(big_rim, 364.0 * (1.0 - 0.6 * 7.0 / 7.8)) and foreign and game.shell_gain == 1.0, "With the bigger charge a breacher's blast hits 30 %% harder (%.0f against %.0f) and reaches a fifth further: an infected seven metres away, out of reach before, takes %.0f" % [big_hit, small_hit, big_rim])
	# --- heavy gear in his hands
	skills.ranks = full
	var harder: bool = is_equal_approx(skills.damage_factor(dummy, false, "mg"), 1.24) and is_equal_approx(skills.damage_factor(dummy, true, "shotgun"), 1.24) and is_equal_approx(skills.damage_factor(dummy, false, "rifle"), 1.0) and is_equal_approx(skills.damage_factor(dummy, false), 1.0)
	var loaded: bool = player.reserve_cap("launcher") == 25 and player.reserve_cap("mg") == 560 and player.reserve_cap("rifle") == 180 and is_equal_approx(player.reload_of("mg"), float(Survivor.WEAPONS.mg.reload_time) * 0.7) and is_equal_approx(player.reload_of("rifle"), float(Survivor.WEAPONS.rifle.reload_time))
	var steady: bool = is_equal_approx(skills.steadier("minigun"), 0.5) and is_equal_approx(skills.steadier("shotgun"), 0.5) and skills.steadier("rifle") == 0.0 and is_equal_approx(skills.value("carry"), 0.5)
	player.unlock("launcher")
	await frames(2)
	var drum: bool = player.current_weapon == "launcher" and player.max_reserve() == 25 and is_equal_approx(player.drum_time("load"), float(Survivor.DRUM.load[0]) * 0.7)
	face(game, stand, PI)
	player.climb = 0.0
	player.shot_cooldown = 0.0
	player.shoot()
	var kicked: float = player.camera.rotation.x
	var shell_boost := 0.0
	for node in game.ordnance.get_children():
		if node is Throwable and (node as Throwable).impact:
			shell_boost = (node as Throwable).boost
			node.queue_free()
	skills.chosen = "sweeper"
	var resting: bool = player.reserve_cap("launcher") == 18 and is_equal_approx(player.reload_of("mg"), float(Survivor.WEAPONS.mg.reload_time)) and is_equal_approx(skills.damage_factor(dummy, false, "mg"), 1.0) and skills.steadier("minigun") == 0.0
	skills.chosen = "breacher"
	expect(harder and loaded and steady and drum and absf(kicked - float(Survivor.WEAPONS.launcher.kick) * 0.5) < 0.002 and is_equal_approx(shell_boost, 1.24) and resting, "Heavy gear in a breacher's hands: a quarter more damage (the launcher's shell too), loaded 30 %% faster - its drum as well -, 40 %% more in reserve (25 shells for 18), half the kick (%.3f); the carbine stays as it is, and so does all of it with another tree in force" % kicked)
	# --- his vest takes the same share of a hit and lasts longer
	skills.chosen = "sweeper"
	player.health = 100.0
	player.armor = 100.0
	player.receive_damage(50.0, Vector3.INF, "")
	var worn: float = 100.0 - player.armor
	var through: float = 100.0 - player.health
	skills.chosen = "breacher"
	player.health = 100.0
	player.armor = 100.0
	player.receive_damage(50.0, Vector3.INF, "")
	expect(is_equal_approx(worn, 30.0) and is_equal_approx(through, 20.0) and is_equal_approx(100.0 - player.armor, 30.0 / 1.6) and is_equal_approx(100.0 - player.health, 20.0), "A breacher's vest takes the same share of a hit and gives 60 %% more before it is used up (%.2f armour for a hit that costs anybody else %.0f)" % [100.0 - player.armor, worn])
	player.armor = 0.0
	player.health = 100.0
	# --- the Crusher's shell: only his heavy gear and his explosives go through it
	# (A grown one: of a young one no single blast takes more than BULK_HIT.)
	var round_was: int = game.wave
	game.wave = game.ROUNDS.size()
	var giant: Infected = game.spawn_enemy("crusher")
	game.wave = round_was
	giant.set_physics_process(false)
	giant.position = Vector3(-14.0, 0.05, 44.0)
	await frames(3)
	giant.set_shell("on")
	var whole: float = giant.health
	var chest: Vector3 = giant.global_position + Vector3(0, 0.9, 0)
	skills.ranks = {"breacher_heavy": 3}
	var held: bool = giant.hardened() and is_equal_approx(skills.damage_factor(giant, false, "mg"), 1.24) and is_equal_approx(skills.shell_gain(), 1.0)
	game.blast(chest, 6.5, 0.0, 280.0)
	var dulled: float = whole - giant.health
	giant.health = whole
	skills.ranks = {"breacher_heavy": 3, "breacher_shell": 1}
	var breaks: bool = is_equal_approx(skills.shell_gain(), 3.0) and is_equal_approx(skills.damage_factor(giant, false, "mg"), 1.24 * 3.0) and is_equal_approx(skills.damage_factor(giant, true, "launcher"), 1.24 * 3.0) and is_equal_approx(skills.damage_factor(giant, false, "rifle"), 1.0) and is_equal_approx(skills.damage_factor(giant, false), 1.0)
	game.blast(chest, 6.5, 0.0, 280.0)
	var cracked: float = whole - giant.health
	giant.health = whole
	# Open, it takes what it always took.
	giant.set_shell("")
	var open: bool = not giant.hardened() and is_equal_approx(skills.damage_factor(giant, false, "mg"), 1.24)
	game.blast(chest, 6.5, 0.0, 280.0)
	var bare: float = whole - giant.health
	expect(held and breaks and open and is_equal_approx(dulled, 280.0 * Infected.SHELL_SHARE) and is_equal_approx(cracked, 280.0 * 0.75) and is_equal_approx(bare, 280.0) and game.shell_gain == 1.0, "Behind its shell the Crusher takes a quarter of a blast (%.0f) - of a breacher's with the last ability three quarters (%.0f), and of his heavy gear as well; the carbine rings off as ever, and an open Crusher takes what it always took (%.0f)" % [dulled, cracked, bare])
	# --- the Prowler: what staggers it and what shoots it off somebody is a matter of weight
	# (Prowler.HEAVY_SHOCK, PIN_BREAK); a breacher's shell has that weight as far as its
	# blast reaches, where anybody else's has it only near the middle.
	skills.ranks = full
	var shell_hit: float = float(Throwable.BLAST[2]) * (1.0 + skills.value("damage_heavy")) * (1.0 + skills.value("blast_power"))
	var edge := 1.0 - 0.6
	expect(is_equal_approx(shell_hit, 280.0 * 1.24 * 1.3) and float(Throwable.BLAST[2]) * edge < Prowler.HEAVY_SHOCK and shell_hit * edge >= Prowler.HEAVY_SHOCK and float(Throwable.BLAST[2]) < Prowler.PIN_BREAK and shell_hit >= Prowler.PIN_BREAK, "A breacher's shell from the launcher (%.0f at its middle, %.0f at its rim) still staggers the Prowler at the rim of its blast and shoots it off whoever it has pinned with one hit; anybody else's (%.0f, %.0f) does neither there" % [shell_hit, shell_hit * edge, float(Throwable.BLAST[2]), float(Throwable.BLAST[2]) * edge])
	_wipe(game)
	skills.reset()
	player.inventory.erase("launcher")
	player.equip_weapon("rifle", true)
	await frames(3)

## What came with v0.19: the operators Phantom, Havoc and Ghost - tough, never killed, gone
## behind a flashbang and back from somewhere else, loud on the Fireteam's radio -, their
## looks as skins, and a voice of command that is not Coleman's once Nadja is out.
func _operators(game: Node3D) -> void:
	var player: Survivor = game.player
	var hud: SurvivalHUD = game.hud
	game.operators_enabled = true
	game.profile.mode = "survival"
	game.profile.modifiers = false
	game.team_enabled = false
	game.start_run()
	game.mission.plain()
	game.preparation_left = 9999.0
	game.skills.reset()
	_wipe(game)
	await frames(4)
	# --- three of a kind
	var complete := true
	for kind in Operator.KINDS:
		var spec: Dictionary = Infected.TYPES[kind]
		complete = complete and bool(spec.get("operator", false)) and bool(spec.human) and CruSoldier.ROLES.has(str(spec.role)) and bool(CruSoldier.ROLES[str(spec.role)].get("operator", false)) and float(spec.health) >= 1200.0
		complete = complete and SoldierVisual.LOOKS.has(kind) and SoldierVisual.LOOKS[kind].has("eyes") and Radio.NAMES.has(kind) and Profile.SKINS.has(kind) and str(Profile.SKINS[kind].need) == kind
		for cue in ["op_arrive", "op_taunt", "op_flash", "op_hurt", "op_down", "op_leave", "contact", "cover", "flank"]:
			complete = complete and not Radio.bark(kind, cue).is_empty()
	expect(complete and Operator.KINDS.size() == 3 and Radio.LINES.has("operator_seen"), "Three operators - Phantom, Havoc, Ghost - each with a body, a role, a look with eyes that glow, a skin to earn and a line for everything he has to say")
	# --- one of them on the field: a soldier with a bar who is told from the rest
	var open := Vector3(0, 0.05, 24.0)
	face(game, open, 0.0)
	player.health = 100.0
	var purse: int = game.credits
	game.radio_queue.clear()
	game.radio_busy = 0.0
	var hunter: Infected = game.spawn_enemy("phantom")
	hunter.set_physics_process(false)
	hunter.position = open + Vector3(0, 0, -10.0)
	await frames(3)
	hud._process(0.05)
	var bar_shown: bool = (hud.operator_rows[0][2] as Control).visible and (hud.operator_rows[0][0] as Label).text == "PHANTOM" and not (hud.operator_rows[1][2] as Control).visible
	var marks: Array = hud.minimap.marks().filter(func(mark: Dictionary) -> bool: return mark.color == Minimap.SOLDIER)
	var glowing := hunter.model.find_child("Eyes", true, false)
	var talked: bool = hud.radio_label.text.begins_with("PHANTOM:") and hud.radio_label.get_theme_color("font_color") == Operator.TINT
	expect(hunter is Operator and game.operators.has(hunter) and Skills.kind_of(hunter) == "cru" and bar_shown and marks.size() == 1 and float(marks[0].size) == 4.0 and glowing != null and glowing.find_child("Light", false, false) != null and (hunter.model as CruVisual).soldier.eyes_glow() and talked and game.alive_count == 1, "An operator is a soldier with a bar on the screen, a big mark on the map, eyes that glow, and a word for the Fireteam on its own radio")
	# --- he cannot be killed: with his bar empty he breaks off, and the Fireteam is paid
	var whole: float = hunter.max_health
	hunter.receive_hit(whole * 0.2, Vector3.BACK, false)
	var hurts: bool = hunter.health < whole and hunter.health > whole * 0.8
	hunter.receive_hit(99999.0, Vector3.BACK, false)
	var off: bool = (hunter as Operator).leaving and hunter.absent and not hunter.model.visible and int(game.stats.phantom) == 1 and game.credits == purse + int(Infected.TYPES.phantom.reward) and game.alive_count == 0 and int(game.stats.cru_kills) == 0
	await wait(1.2)
	hud._process(0.05)
	expect(hurts and off and not is_instance_valid(hunter) and game.operators.is_empty() and not (hud.operator_rows[0][2] as Control).visible and hud.radio_label.text.begins_with("PHANTOM:"), "With his bar empty an operator does not die: he breaks off and is gone, and the Fireteam gets what he was worth")
	# --- a flashbang, and he is somewhere else
	face(game, open, 0.0)
	player.health = 5000.0
	hud.blind_left = 0.0
	var ghost: Operator = game.spawn_enemy("ghost") as Operator
	ghost.position = open + Vector3(0, 0, -10.0)
	await frames(3)
	var stood: Vector3 = ghost.global_position
	ghost.flash_wait = 0.0
	var thrown := false
	var gone := false
	var blinded := 0.0
	for i in range(60 * 3):
		await get_tree().physics_frame
		for node in game.ordnance.get_children():
			thrown = thrown or (node is Throwable and (node as Throwable).kind == "flashbang" and (node as Throwable).hostile)
		blinded = maxf(blinded, hud.blind_left)
		if ghost.absent:
			gone = true
			break
	var unreachable: bool = gone and ghost.collision_layer == 0 and hud.minimap.marks().filter(func(mark: Dictionary) -> bool: return mark.color == Minimap.SOLDIER).is_empty()
	var before_hit: float = ghost.health
	ghost.receive_hit(500.0, Vector3.BACK, false)
	unreachable = unreachable and ghost.health == before_hit
	var back := false
	for i in range(60 * 4):
		await get_tree().physics_frame
		blinded = maxf(blinded, hud.blind_left)
		if not ghost.absent:
			back = true
			break
	var moved: float = ghost.global_position.distance_to(stood)
	var from_prey: float = Vector2(ghost.global_position.x - player.global_position.x, ghost.global_position.z - player.global_position.z).length()
	expect(thrown and gone and unreachable and blinded > 0.5 and back and ghost.model.visible and ghost.collision_layer == 4 and moved > 2.0 and from_prey > Operator.BACK.x - 1.0 and from_prey < Operator.BACK.y + 1.0, "An operator throws a flashbang that blinds the player, is gone behind it - out of reach and off the map - and comes back somewhere else (%.1f m away from where he stood, blind for %.1f s)" % [moved, blinded])
	# Badly hit he breaks contact at once, whatever his clock says.
	ghost.set_physics_process(true)
	ghost.flash_wait = 999.0
	ghost.health = ghost.max_health * 0.5
	var fled := false
	for i in range(60 * 4):
		await get_tree().physics_frame
		if ghost.absent:
			fled = true
			break
	expect(fled and ghost.breaks_done >= 1 and not ghost.leaving, "Hit hard, an operator breaks contact at once")
	# A hunter does not wait outside for somebody who stays in the house. (With others in
	# the yard: alone he comes at once.)
	game.alive_count += 5
	ghost.unseen_for = 0.0
	var far_reach: Vector2 = ghost._reach()
	ghost.unseen_for = Operator.CLOSE_AFTER + Operator.CLOSE_OVER * 0.5
	var nearing: Vector2 = ghost._reach()
	ghost.unseen_for = Operator.CLOSE_AFTER + Operator.CLOSE_OVER
	var close_reach: Vector2 = ghost._reach()
	ghost.unseen_for = 0.0
	game.alive_count -= 5
	var last_reach: Vector2 = ghost._reach()
	expect(far_reach == Vector2(20.0, 34.0) and nearing.y < far_reach.y and nearing.y > close_reach.y and close_reach == Operator.CLOSE_REACH and last_reach == Operator.CLOSE_REACH, "An operator who has lost sight of his prey comes nearer, whatever his weapon would like (%s, then %s, then %s) - and so does the last one left of a round" % [str(far_reach), str(nearing), str(close_reach)])
	ghost.set_physics_process(false)
	ghost._retire()
	ghost.queue_free()
	game.alive_count = 0
	player.health = 100.0
	hud.blind_left = 0.0
	await frames(3)
	# --- what a flashbang does to whoever looks at it
	face(game, open, 0.0)
	game.show_blind(open + Vector3(0, 1.2, -4.0))
	var faced: float = hud.blind_left
	hud.blind_left = 0.0
	hud.blind_peak = 0.0
	face(game, open, PI)
	await frames(2)
	game.show_blind(open + Vector3(0, 1.2, -4.0))
	var turned_away: float = hud.blind_left
	hud.blind_left = 0.0
	face(game, open, 0.0)
	await frames(2)
	game.show_blind(open + Vector3(0, 1.2, -40.0))
	var far_off: float = hud.blind_left
	expect(faced > 2.0 and turned_away > 0.5 and turned_away < faced and far_off == 0.0 and game.sounds.clips.has("ring") and game.sounds.clips.has("glitch"), "A flashbang blinds longer the straighter one looks at it (%.1f s against %.1f s), and not at all from far off" % [faced, turned_away])
	hud.blind_left = 0.0
	# --- who comes when
	var mode_before: String = game.mode
	var counts := {}
	var apart := true
	for level in Profile.ORDER:
		game.level = level
		game.mode = "story"
		game.plan_operators()
		counts[level] = game.operators_due.size()
		var rounds := {}
		var kinds := {}
		for entry in game.operators_due:
			rounds[int(entry[0])] = true
			kinds[str(entry[1])] = true
			apart = apart and int(entry[0]) < game.ROUNDS.size() and Operator.KINDS.has(str(entry[1]))
		apart = apart and rounds.size() == game.operators_due.size() and kinds.size() == game.operators_due.size()
	game.level = "hard"
	game.plan_operators()
	var first_round: int = int(game.operators_due[0][0])
	var early: bool = game.operators_for(first_round - 1, false).is_empty() and game.operators_due.size() == 3
	var beside_boss: bool = game.operators_for(first_round, true).is_empty() and game.operators_due.size() == 3
	var came: Array = game.operators_for(first_round, false)
	var never_last: bool = game.operators_for(game.ROUNDS.size(), false).is_empty()
	game.mode = "endless"
	var endless_counts := {}
	for number in [4, 5, 6, 9, 13, 21, 25, 26, 29]:
		endless_counts[number] = game.operators_for(number, false).size()
	game.mode = mode_before
	game.level = game.profile.difficulty
	game.operators_due.clear()
	expect(int(counts.easy) == 1 and int(counts.normal) == 2 and int(counts.hard) == 3 and int(counts.nightmare) == 3 and apart and early and beside_boss and came.size() == 1 and never_last and endless_counts == {4: 0, 5: 1, 6: 0, 9: 1, 13: 2, 21: 2, 25: 3, 26: 0, 29: 3}, "The harder the night, the more operators come - one, two, three - each in a round of his own, never beside a Crusher, never in the last; the endless night brings one, later two, in the end all three at once (%s)" % str(endless_counts))
	# --- their looks are skins for whoever drove them off
	var book := Profile.new()
	book.stored = false
	var locked: bool = not book.unlocked("phantom") and not book.unlocked("havoc") and not book.unlocked("ghost")
	book.record("normal", {"victory": false, "score": 10, "seconds": 60, "kills": 3, "havoc": 1})
	expect(locked and book.unlocked("havoc") and not book.unlocked("ghost") and int(book.totals.havoc) == 1 and book.progress("ghost").contains("0 / 1"), "An operator's look is a skin for whoever has driven him off once")
	# --- once Nadja is out, the voice of command is not Coleman's
	# (On the farm: a block before may have left the second mission running, whose director
	# has the radio then and whose channel is taken until the station - the check failed so
	# now and then in a full run.)
	if game.hive.on:
		game.profile.mission = 1
		game.start_run()
		await frames(3)
	var story: StoryDirector = game.story
	var was_on: bool = story.enabled
	var was_at: String = story.stage
	story.enabled = true
	story.stage = "lab"
	game.radio_queue.clear()
	game.radio_busy = 0.0
	game._say("round_clear")
	var honest: bool = not Radio.hijacked and not hud.radio_label.text.contains("#")
	story.stage = "escort"
	game.radio_queue.clear()
	game.radio_busy = 0.0
	game._say("round_clear")
	var taken: bool = Radio.hijacked and hud.radio_label.text.begins_with("COLEMAN:") and hud.radio_label.text.contains("#")
	var said: Dictionary = Radio.pick("evac_start")
	var nadja_line: Dictionary = Radio.pick("nadja_static")
	# (Back before her escape the channel is honest again - checked in the lab, since the
	# stage an earlier block left the story in may be a later one.)
	story.stage = "lab"
	game.radio_queue.clear()
	game.radio_busy = 0.0
	game._say("round_clear")
	var honest_again: bool = not Radio.hijacked
	story.stage = was_at
	story.enabled = was_on
	game.radio_queue.clear()
	game.radio_busy = 0.0
	game._say("round_clear")
	# Every line of command loses a letter then, a short one ("Clear.") too - it came
	# through whole before, so now and then the check above found nothing lost.
	var every_lost := true
	for variant: Variant in Radio.LINES["round_clear"][1]:
		every_lost = every_lost and Radio.garbled(str(variant)).contains("#")
	expect(honest and taken and bool(said.fake) and str(said.sound) != "" and not bool(nadja_line.fake) and honest_again and is_equal_approx(float(game.sounds.FAKE_PITCH), 0.955) and Radio.LINES.has("nadja_channel") and every_lost, "From the moment Nadja is out of her cell the lines of command come over a taken-over channel: lower, breaking up, a letter lost here and there - and only command's (honest %s, taken %s, fake %s, again %s, hive %s, every line %s)" % [honest, taken, bool(said.fake), honest_again, game.hive.on, every_lost])
	game.radio_queue.clear()
	game.radio_busy = 0.0
	# --- two versions of the game cannot play together, and both are told so
	# (In the lobby, that is: with a match running it would also end the match.)
	var net: NetLink = game.net
	var state_before: String = game.state
	game.state = "menu"
	net.close()
	net.clash = ""
	net.partner = 7
	net._on_hello(net.version)
	var same: bool = net.matched() and net.clash == ""
	hud.show_menu("join")
	net._on_hello("0.18")
	var other: bool = not net.matched() and net.partner == 7 and net.clash.contains("v0.18") and net.clash.contains("v" + NetLink.VERSION)
	# Such a host starts nothing here.
	var run_before: int = game.wave
	game.wave = 77
	net._begin("hard")
	other = other and game.wave == 77 and game.state == "menu"
	game.wave = run_before
	var written := ""
	for node in hud.modal.find_children("*", "Label", true, false):
		written += (node as Label).text + " "
	# One that never says its version is one from before the greeting.
	net.clash = ""
	net.partner_version = ""
	net.hello_left = 0.05
	net._process(0.1)
	var silent: bool = net.clash.contains("ältere") and not net.matched()
	net.close()
	net.clash = ""
	game.state = state_before
	hud.show_menu("main")
	var stamp := ""
	for node in hud.modal.find_children("*", "Label", true, false):
		stamp += (node as Label).text + " "
	expect(same and other and silent and written.contains("VERSIONEN PASSEN NICHT") and written.contains("v0.18") and stamp.contains("v" + NetLink.VERSION) and net.hello != null and net.hello.name == "Hello", "Two players with different versions of the game are told so in the lobby instead of getting into a match that cannot work; one that never says its version counts as an older one")
	hud.hide_menu()

## What came with v0.20: the test room - the farm without a night, where every enemy can
## be called, nothing can kill, every weapon is to be had and every recorded line can be
## played, and of which nothing is kept.
func _sandbox(game: Node3D) -> void:
	var player: Survivor = game.player
	var hud: SurvivalHUD = game.hud
	var room: Sandbox = game.sandbox
	var cabin: CabinMap = game.cabin
	var runs_before: int = game.profile.best(Profile.board(game.profile.difficulty, "endless")).size()
	var kept_mode: String = game.profile.mode
	# As it is reached in play: from the main menu.
	game.return_to_menu()
	await frames(2)
	game.team_enabled = true
	game.start_run(true)
	await frames(3)
	var yard: Vector3 = cabin.points.yard_south
	expect(room.on and game.mode == "endless" and not game.story.enabled and game.team.is_empty() and game.state == "playing" and game.phase == "preparing" and game.credits == Sandbox.SUPPLY and game.wave == 5 and player.global_position.distance_to(yard) < 1.0 and game.profile.mode == kept_mode, "The test room is a match of its own: no story, no squad, no bill, the survivor in the yard - and the mode chosen for the next night is left alone")
	expect(cabin.daylight and not cabin.environment.fog_enabled and not cabin.environment.volumetric_fog_enabled and not cabin.rain.visible and cabin.sun != null and cabin.sun.visible and game.sounds.dry, "It begins by daylight: no fog, no rain, a sun")
	# No round comes by itself.
	game.set_process(true)
	game.preparation_left = 0.4
	await wait(1.2)
	game.set_process(false)
	expect(game.phase == "preparing" and game.wave == 5 and game.alive_count == 0 and game.preparation_left > 1000.0, "No round begins by itself in the test room")
	# --- every kind of enemy, where he looks
	var kinds: Array = []
	for group in [Sandbox.INFECTED, Sandbox.SOLDIERS, Sandbox.OPERATORS]:
		for entry in group:
			kinds.append(str(entry[0]))
	# (The sharks only live in water: they have buttons of their own, which take him to their pool.)
	var all_there := not Sandbox.SHARKS.is_empty()
	for kind in Infected.TYPES:
		all_there = all_there and (kinds.has(str(kind)) or str(kind) == "shark")
	room.frozen = true
	var placed := true
	var told := ""
	for kind in kinds:
		var made: Array = room.spawn(kind)
		var good: bool = made.size() == 1
		if good:
			var one: Infected = made[0]
			var gap: float = Vector2(one.global_position.x - player.global_position.x, one.global_position.z - player.global_position.z).length()
			# In front of him (he looks north, towards the house), at about the distance asked for.
			good = one.kind == (kind if kind != "prowler_elite" else "prowler") and one.model.kind == (kind if kind != "prowler_elite" else "prowler_elite") if kind.begins_with("prowler") else one.kind == kind
			# (The weed zombie is a plain Mauler in a look of its own.)
			if kind == "weedzombie":
				good = one.kind == "mauler" and one.model.kind == "weedzombie"
			# (The Spiker has two looks, each with a button of its own.)
			if kind in ["spiker", "spiker2"]:
				good = one.kind == "spiker" and one.model.kind == kind
			good = good and one.wave == 5 and gap > 3.0 and gap < Sandbox.GAP + 6.0 and one.global_position.z < player.global_position.z - 2.0 and not one.is_physics_processing()
		if not good:
			placed = false
			told += kind + " "
		room.clear()
		await frames(2)
	expect(all_there and placed and room.alive() == 0 and game.alive_count == 0 and game.operators.is_empty(), "Every kind of enemy the game has - %d of them - can be put in front of the survivor and taken away again %s" % [kinds.size(), told])
	# Several at once, and a whole C.R.U. squad.
	room.count = 5
	var pack: Array = room.spawn("mauler")
	var apart := pack.size() == 5
	for i in range(pack.size()):
		for j in range(i):
			apart = apart and (pack[i] as Infected).global_position.distance_to((pack[j] as Infected).global_position) > 1.0
	room.clear()
	await frames(2)
	room.count = 1
	var squad: Array = room.spawn("squad")
	var squad_kinds := {}
	for soldier in squad:
		squad_kinds[(soldier as Infected).kind] = true
	expect(apart and squad.size() == Sandbox.SQUAD.size() and squad_kinds.has("cru_shield") and squad_kinds.has("cru_elite") and squad_kinds.has("cru_commander"), "Five at a click stand side by side, and a whole C.R.U. squad comes at one")
	room.clear()
	await frames(2)
	# Frozen, they stand; set free, they come.
	room.frozen = true
	var walker: Infected = room.spawn("mauler")[0]
	var stood: Vector3 = walker.global_position
	await frames(50)
	var still: bool = walker.global_position.distance_to(stood) < 0.05 and not walker.is_physics_processing()
	room.frozen = false
	await frames(150)
	expect(still and is_instance_valid(walker) and walker.is_physics_processing() and walker.global_position.distance_to(stood) > 0.5, "Frozen enemies stand where they were put; set free, they come for him")
	room.clear()
	await frames(2)
	# --- nothing kills
	player.health = 100.0
	player.armor = 50.0
	player.receive_damage(500.0)
	var unhurt: bool = player.health == 100.0 and player.armor == 50.0 and not player.down and game.state == "playing"
	room.god = false
	player.receive_damage(60.0)
	var hurt: bool = player.health < 100.0
	player.receive_damage(5000.0)
	expect(unhurt and hurt and player.health == 100.0 and not player.down and game.state == "playing" and hud.banner_label.text == "GEFALLEN", "With endless health nothing takes anything; without it he can be hurt, and stands again at once when he falls")
	room.god = true
	player.armor = 0.0
	# --- ammunition
	player.inventory[player.current_weapon].reserve = 0
	player.inventory[player.current_weapon].ammo = 3
	player.items.grenade = 0
	await frames(3)
	var pockets: bool = player.reserve == player.max_reserve() and player.ammo == 3 and int(player.items.grenade) == int(Survivor.GOODS.grenade.max)
	room.ammo = "magazine"
	await frames(3)
	var magazine: bool = player.ammo == player.magazine_size()
	room.ammo = "off"
	player.inventory[player.current_weapon].reserve = 7
	player.inventory[player.current_weapon].ammo = 2
	await frames(3)
	expect(pockets and magazine and player.reserve == 7 and player.ammo == 2, "Ammunition as he likes it: pockets that never empty, a magazine that never empties, or as in a mission")
	room.ammo = "reserve"
	# --- every weapon, and the counter wherever he stands
	room.arsenal()
	room.kit()
	var armed: bool = player.inventory.size() == player.weapon_models.size() and player.inventory.has("minigun") and player.inventory.has("nitro") and player.armor == 100.0 and player.mask_level == 4 and int(player.items.claymore) == 4
	player.inventory = {"rifle": {"ammo": 30, "reserve": 180, "level": 0}}
	player.equip_weapon("rifle", true)
	game.open_shop()
	var counter: bool = game.state == "shop" and game.closest_station().is_empty()
	# One that only comes late in a night, and one of a tree of abilities he may not have.
	var late: bool = game.buy_weapon("minigun")
	var classy: bool = game.buy_weapon("nitro") and player.inventory.has("nitro")
	player.items.grenade = 0
	var sold: bool = game.buy_item("grenade") and int(player.items.grenade) == 1
	game.resume_run()
	game.open_bench()
	var benched: bool = game.state == "bench" and game.buy_upgrade("damage") and player.upgrade(player.current_weapon, "damage") == 1
	game.resume_run()
	expect(armed and counter and late and classy and sold and benched and game.credits > 900000, "Every weapon at a click, and shop and workbench wherever he stands, with everything on offer and nothing to pay")
	# --- the voices
	var spoken := 0
	var recorded := 0
	for entry in Sandbox.SPEAKERS:
		for line in room.lines_of(str(entry[0])):
			spoken += 1
			if str(line.sound) != "":
				recorded += 1
	var written := 0
	for cue in Radio.LINES:
		written += (Radio.LINES[cue][1] as Array).size()
	for cue in Radio.BARKS:
		for who in Radio.BARKS[cue]:
			written += (Radio.BARKS[cue][who] as Array).size()
	var phantom_written := 0
	for cue in Radio.LINES:
		phantom_written += (Radio.LINES[cue][1] as Array).size() if str(Radio.LINES[cue][0]) == "phantom" else 0
	for cue in Radio.BARKS:
		phantom_written += (Radio.BARKS[cue]["phantom"] as Array).size() if (Radio.BARKS[cue] as Dictionary).has("phantom") else 0
	var shop_recorded := 0
	for line in room.lines_of("shop"):
		shop_recorded += 1 if str(line.sound) != "" else 0
	room.say("phantom", "op_taunt", 1)
	var taunt: bool = room.now_playing.begins_with("PHANTOM:") and room.voice_left > 0.5 and hud.radio_label.text.begins_with("PHANTOM:") and game.sounds.radio_voice.playing
	room.say("ghost", "contact", 0)
	var call_heard: bool = room.now_playing.begins_with("GHOST:") and not hud.radio_label.text.begins_with("GHOST:")
	room.hijack = true
	room.say("coleman", "round_clear", 0)
	var taken: bool = hud.radio_label.text.begins_with("COLEMAN:") and hud.radio_label.text.contains("#") and is_equal_approx(game.sounds.radio_voice.pitch_scale, game.sounds.FAKE_PITCH)
	room.hijack = false
	room.say("coleman", "round_clear", 0)
	var honest: bool = not hud.radio_label.text.contains("#") and is_equal_approx(game.sounds.radio_voice.pitch_scale, 1.0)
	# All of one speaker, one after the other.
	room.say_all("shop")
	var queued: int = room.queue.size()
	await wait(0.3)
	var first_of_all: bool = room.now_playing.begins_with("HÄNDLERIN:") and room.queue.size() == queued - 1
	room.hush()
	expect(spoken == written and recorded <= spoken and room.lines_of("phantom").size() == phantom_written and taunt and call_heard and taken and honest and queued == shop_recorded and queued > 0 and first_of_all and room.now_playing == "" and room.queue.is_empty(), "Every line of every speaker (%d, %d recorded) can be played from the test room - Coleman on the taken-over channel too - one by one or all of the recorded ones of a speaker in a row" % [spoken, recorded])
	# --- the menu
	game.open_test()
	var pages := {}
	for page in ["enemies", "player", "voices", "world"]:
		room.tab = page
		hud.show_menu("test")
		var words := ""
		for node in hud.modal.find_children("*", "Button", true, false):
			words += (node as Button).text + " | "
		pages[page] = words
	var opened: bool = game.overlay == "test" and hud.current_menu == "test" and player.menu_open and not get_tree().paused
	# A click on a page: the Crusher from the first, the light from the last.
	hud._test_spawn("crusher")
	var called: bool = room.alive() == 1 and is_instance_valid(game.boss)
	hud._test_do("clear")
	hud._test_set("daylight", false)
	var dark: bool = not cabin.daylight and cabin.environment.fog_enabled and cabin.rain.visible and not cabin.sun.visible
	hud._test_set("daylight", true)
	hud._test_do("jump", "lab")
	var jumped: bool = game.overlay == "" and player.global_position.y < CabinMap.CELLAR + 0.5 and absf(player.global_position.z - (cabin.points.lab as Vector3).z) < 1.0
	room.jump("yard_south")
	expect(opened and str(pages.enemies).contains("CRUSHER") and str(pages.enemies).contains("PHANTOM") and str(pages.enemies).contains("GANZER TRUPP") and str(pages.player).contains("UNENDLICH LEBEN") and str(pages.player).contains("ALLE WAFFEN") and str(pages.voices).contains("ALLE NACHEINANDER") and str(pages.voices).contains("HAVOC") and str(pages.world).contains("TAGESLICHT") and called and room.alive() == 0 and dark and cabin.daylight and jumped, "The test room's menu has a page for enemies, one for the survivor, one for the voices and one for the world, and the room goes on behind it")
	# --- a real round on request, and none of it is kept
	room.strength = 3
	room.start_round()
	await frames(5)
	var began: bool = game.phase == "wave" and game.wave == 3 and game.spawn_queue.size() + game.alive_count > 0
	room.clear()
	await frames(3)
	var over: bool = game.phase == "preparing" and game.alive_count == 0 and game.state == "playing"
	game.finish(false)
	expect(began and over and game.state == "menu" and not room.on and not cabin.daylight and cabin.environment.fog_enabled and not game.sounds.dry and not game.skills.open_all and is_equal_approx(Engine.time_scale, 1.0) and game.profile.best(Profile.board(game.profile.difficulty, "endless")).size() == runs_before, "A real round can be started and ended from the test room, and leaving it brings the night back as it was - with nothing on the leaderboard")
	game.team_enabled = false
	game.start_run()
	expect(not room.on and game.mode == kept_mode and game.credits == 120 and cabin.environment.fog_enabled and not game.skills.open_all and game.team.is_empty(), "The next night is an ordinary one again")

## Takes every enemy off the field, also those a shot from the front would not (a shield).
## What the voice that was started last is playing (see FieldAudio._start).
func _latest_stream(sounds: Node) -> AudioStream:
	var latest: Node = null
	for voice in sounds.voices:
		if voice.has_meta("started") and (latest == null or int(voice.get_meta("started")) >= int(latest.get_meta("started"))):
			latest = voice
	return null if latest == null else latest.stream

func _wipe_all(game: Node3D) -> void:
	_wipe(game)
	for node in get_tree().get_nodes_in_group("infected"):
		var enemy := node as Infected
		if not enemy.dead:
			enemy._die(Vector3.FORWARD, false)

## The second mission (v0.21): its own map beside the farm, a night without rounds that
## goes from stage to stage, doors that open with the mission, checkpoints.
func _hive(game: Node3D) -> void:
	var player: Survivor = game.player
	var hive: HiveDirector = game.hive
	var profile: Profile = game.profile
	var kept_mode: String = profile.mode
	var farm: CabinMap = game.farm
	# --- the mission is chosen in the main menu, and what a night is filed under
	var kept_mission: int = profile.mission
	var hud: SurvivalHUD = game.hud
	profile.mode = "story"
	profile.mission = 1
	game.return_to_menu()
	await frames(2)
	hud.show_menu("play")
	var words := ""
	var mode_button: Button = null
	for node in hud.modal.find_children("*", "Button", true, false):
		words += (node as Button).text + " | "
	for node in hud.modal.find_children("*", "Label", true, false):
		words += (node as Label).text + " | "
	var first_play: String = profile.play()
	hud._choose_mission(2)
	for node in hud.modal.find_children("*", "Button", true, false):
		if node.name == "MODUS":
			mode_button = node as Button
	expect(words.contains("MISSION STARTEN") and words.contains("RAUM ÖFFNEN") and first_play == "story" and profile.mission == 2 and profile.play() == "villa" and profile.mode == "story" and words.contains("MODUS") and mode_button != null and not mode_button.disabled and profile.hive_mode in ["mission", "endless"] and Profile.board("normal", "villa") == "villa_normal" and Profile.board("normal", "story") == "normal", "Both missions are chosen on the play page; the second has leaderboards of its own and a mode of its own (v0.88: MISSION or ENDLOS), which leaves the farm's alone")
	profile.mode = "endless"
	hud._next_board()
	var after_villa: String = profile.play()
	hud._next_board()
	var after_story: String = profile.play()
	hud._next_board()
	expect(after_villa == "story" and after_story == "endless" and profile.play() == "villa" and profile.mission == 2, "The list of the best goes from the story to the endless night to the second mission and round again")
	profile.mode = "story"
	# --- a night on the other map
	game.return_to_menu()
	await frames(2)
	game.team_enabled = true
	# (As after a night on the farm whose last C.R.U. squad came through its last gap: the
	# other map has fewer places to come in by.)
	game.cru_gate = farm.spawn_points.size() - 1
	game.cru_gate_uses = 1
	game.start_run()
	await frames(3)
	var map := game.cabin as HiveMap
	if map == null:
		expect(false, "The second mission has a map of its own")
		profile.mode = kept_mode
		profile.mission = kept_mission
		return
	var landing: Vector3 = map.points.landing_out
	expect(hive.on and game.mode == "villa" and not game.story.enabled and game.cabin != farm and not farm.is_inside_tree() and map.is_inside_tree() and game.state == "playing" and game.phase == "preparing" and hive.stage == "landing" and player.global_position.distance_to(landing) < 1.5 and game.team.size() == 2 and is_instance_valid(hive.nadja) and game.credits == 120, "The second mission is a night on its own map: the farm is out of the world, the squad and Nadja stand on the landing ground, no story of the farm runs")
	var shops := 0
	var benches := 0
	for station in map.stations:
		# (v0.90: the stops of the simulation hall come on top, see TokyoHall.TK_STOPS.)
		if bool(station.get("tokyo", false)):
			continue
		shops += 1 if str(station.kind) == "shop" else 0
		benches += 1 if str(station.kind) == "upgrade" and not station.get("outpost", false) else 0
	# (A night with the simulation hall has its footbridge as a sixth floor.)
	var storeys := 6 if is_instance_valid(map.tokyo) else 5
	# (The reactor hall of the end and its roof are two more, see BossArena.)
	if map.boss_arena != null:
		storeys += 2
	expect(map.floors.size() == storeys and map.navigation.size() == storeys and map.rooms.size() >= 50 and shops == 4 and benches == 4 and map.plans().size() == storeys and map.level_label(map.under) == "BAHNHOF" and map.abyss() < HiveMap.UNDER - 5.0, "The map has five floors (six with the simulation hall), more than fifty rooms and four supply points, each with ammunition, first aid, a workbench and a weapon locker (%d rooms, %d doors)" % [map.rooms.size(), map.doors.size()])
	# --- no round comes by itself; the guards of the house come out when the squad nears it
	var quiet: bool = game.alive_count == 0
	player.global_position = Vector3(0, 0.05, 50)
	game.set_process(true)
	game.preparation_left = 0.3
	await wait(0.8)
	game.set_process(false)
	expect(quiet and game.phase == "preparing" and game.preparation_left > 1000.0 and game.alive_count >= 4 and game.wave == 2, "No round ever begins here: the mission posts its own enemies (%d at the villa)" % game.alive_count)
	_wipe_all(game)
	hive.set_process(false)
	await frames(3)
	# --- every area is shut at the start, and every way is there once it is open
	var shut: bool = map.is_locked("descent") and map.is_locked("station") and map.is_locked("admin") and map.is_locked("hall") and map.path_between(map.points.dining, map.points.vestibule).is_empty() and not map.door_open("car_a")
	for id in map.areas:
		map.unlock(str(id), true)
	var legs := [
		["landing", "front_door"], ["front_door", "hall"], ["hall", "gallery"], ["hall", "salon"], ["hall", "galerie"], ["hall", "library"], ["hall", "kitchen"], ["hall", "dining"],
		["dining", "vestibule"], ["vestibule", "lobby"], ["lobby", "platform"], ["platform", "booth"], ["platform", "depot"], ["platform", "supply_station"],
		["terminal", "control"], ["terminal", "gate_admin"], ["gate_admin", "checkpoint"], ["checkpoint", "supply_checkpoint"], ["checkpoint", "junction"], ["junction", "office"],
		["junction", "security"], ["junction", "server"], ["junction", "spine"], ["spine", "cafeteria"], ["cafeteria", "atrium"], ["atrium", "supply_atrium"], ["atrium", "maint"],
		["maint", "pump"], ["maint", "generator"], ["atrium", "decon"], ["decon", "labs"], ["labs", "cross"], ["cross", "hall_end"], ["hall_end", "lift"]
	]
	var broken: Array[String] = []
	var longest := 0.0
	for leg in legs:
		var route: PackedVector3Array = map.path_between(map.points[leg[0]], map.points[leg[1]])
		if route.is_empty() or route[route.size() - 1].distance_to(map.points[leg[1]]) > 2.5:
			broken.append("%s > %s" % [leg[0], leg[1]])
		longest = maxf(longest, map._length(route))
	expect(shut and broken.is_empty(), "Every way of the mission can be walked once its door is open, and none before%s" % ("" if broken.is_empty() else " - broken: " + ", ".join(PackedStringArray(broken))))
	# Every room can be reached from where its part of the map is entered.
	var cut_off: Array[String] = []
	for id in ["car_a", "car_b", "nadja"]:
		map.set_door(id, true, true)
	for room in map.rooms:
		if room.get("nav", true) == false or bool(room.outdoor):
			continue
		var level: int = room.level
		var from: Vector3 = map.points.landing if level in [map.ground, map.upper] else (map.points.platform if level == map.under else map.points.terminal)
		# (The corridor to the reactor hall is reached by the freight lift: from where it stops.)
		if level == map.boss_level:
			from = map.points.boss_start
		var middle: Rect2 = room.outer
		var cell: Vector2i = map._free_near(level, middle.get_center(), 12)
		if room.has("walk"):
			cell = map._free_near(level, (room.walk[0] as Rect2).get_center(), 12)
		if cell.x > 99999 or map.path_between(from, Vector3(cell.x * CabinMap.CELL, map.level_height(level), cell.y * CabinMap.CELL)).is_empty():
			cut_off.append(str(room.id))
	expect(cut_off.is_empty(), "No room is cut off from the rest%s" % ("" if cut_off.is_empty() else ": " + ", ".join(PackedStringArray(cut_off))))
	# --- on foot, with real steps: down the stairwell, and up to two galleries
	var climbs: Array[String] = []
	for walk in [["down the stairwell", Vector3(0, 0.05, -7.4), 9.0, HiveMap.UNDER, -28.0], ["up to the gallery of the hall", Vector3(5.5, 0.05, 20.4), 3.2, HiveMap.STOREY_VILLA, 11.8], ["up to the gallery of the terminal", Vector3(-26, HiveMap.UNDER + 0.05, -332.8), 3.2, HiveMap.DECK, -340.6]]:
		face(game, walk[1], 0.0)
		await frames(4)
		Input.action_press("move_forward")
		await frames(int(float(walk[2]) * 60.0))
		Input.action_release("move_forward")
		await frames(6)
		if absf(player.global_position.y - float(walk[3])) > 0.35 or player.global_position.z > float(walk[4]):
			climbs.append("%s: at %s" % [walk[0], str(player.global_position.snapped(Vector3.ONE * 0.1))])
	# Through a door that slides open for whoever comes: from the platform into the control room.
	face(game, Vector3(26.5, HiveMap.UNDER + 0.05, -38.4), PI)
	await frames(10)
	Input.action_press("move_forward")
	await frames(100)
	Input.action_release("move_forward")
	await frames(6)
	if str(map.room_at(player.global_position).get("id", "")) != "booth":
		climbs.append("through the sliding door of the control room: at %s" % str(player.global_position.snapped(Vector3.ONE * 0.1)))
	expect(climbs.is_empty(), "The stairs can be walked on foot: down the stairwell behind the mirror, up to the gallery of the hall and up to the gallery of the terminal%s" % ("" if climbs.is_empty() else " - not: " + ", ".join(PackedStringArray(climbs))))
	map.reset()
	map.lock_all()
	# --- the stages, one after the other (the survivor is set down where each one ends)
	hive.set_process(true)
	var reached: Array[String] = []
	var step := func(place: String, wanted: String) -> void:
		player.global_position = (map.points[place] as Vector3) + Vector3(0, 0.05, 0)
		for mate in game.team:
			mate.global_position = player.global_position + Vector3(1.2, 0, 0.8)
		await frames(8)
		reached.append(hive.stage)
		if hive.stage != wanted:
			print("HIVE_STEP %s: stage is %s, wanted %s" % [place, hive.stage, wanted])
	await step.call("front_door", "villa")
	_wipe_all(game)
	await step.call("dining", "mirror")
	hive.nadja.global_position = (map.points.keypad as Vector3) + Vector3(0, 0.05, 0.4)
	await frames(10)
	var working: bool = hive.progress >= 0.0 and hive.stage == "mirror" and map.is_locked("descent")
	hive.progress = 0.995
	await frames(30)
	var opened: bool = hive.stage == "descent" and not map.is_locked("descent") and hive.checkpoint == "descent" and not map.path_between(map.points.dining, map.points.vestibule).is_empty()
	expect(reached == ["villa", "mirror"] and working and opened, "Reaching the villa and its dining room moves the mission on; Nadja works the lock by the mirror, and when she is done the way down is open and a checkpoint is set (%s)" % str(reached))
	_wipe_all(game)
	reached.clear()
	await step.call("lobby", "station")
	var guarded: int = hive._guards_left()
	_wipe_all(game)
	await frames(4)
	hive.stage_time = 5.0
	await frames(6)
	var leaving: bool = hive.stage == "nadja" and map.door_open("nadja") and not game.survivors.has(hive.nadja)
	hive.stage_time = 12.5
	await frames(12)
	var locked_in: bool = not map.door_open("nadja") and hive.channel_taken()
	# What is said carries the rest of the scene. Here every line is over as soon as it
	# has begun, and nobody has to walk anywhere: who spoke, in which order?
	var dealt := false
	var early := false
	var heard: Array[String] = []
	var shown := ""
	for turn in range(300):
		if hive.stage == "power" and hive.puppets.is_empty() and hive.lines.is_empty():
			break
		hive.line_left = 0.0
		hive.hold_left = 0.0
		game.bark_until.clear()
		for puppet: Dictionary in hive.puppets:
			if bool(puppet.leaving) and is_instance_valid(puppet.node):
				(puppet.node as Node3D).global_position = puppet.goal
		await _turn(hive)
		if hive.stage == "deal" and not dealt:
			dealt = hive.nadja_gone and not is_instance_valid(hive.nadja) and hive.puppets.size() == 3
		# (The control room can be used while the last words are still being said.)
		early = early or (hive.stage == "power" and not hive.lines.is_empty())
		if hud.radio_label.text != shown:
			shown = hud.radio_label.text
			heard.append(("~" if shown.contains("#") else "") + shown.get_slice(":", 0))
	var order := ",".join(PackedStringArray(heard))
	# (What was said on the way here is still being said: it comes first. A "~" marks words that came through a taken channel.)
	# (v0.94: one of the squad has a word for Nadja, one for the operators and one for Coleman;
	# who stays and who goes is settled before Ghost clears the channel, command's word on it
	# comes last.)
	var told_pattern := RegEx.create_from_string("NADJA,(VIPER|SCORPION),(VIPER|SCORPION),PHANTOM,HAVOC,PHANTOM,HAVOC,GHOST,VIPER,SCORPION,GHOST,GHOST,COLEMAN,COLEMAN,(VIPER|SCORPION),COLEMAN$")
	# (v0.95: the operators' broken calls on the way down - PHANTOM - come before as well.)
	var told_at := told_pattern.search(order)
	var told: bool = told_at != null and order.contains("~COLEMAN") and order.rfind("~COLEMAN") < told_at.get_start() and not hive.channel_taken()
	if not told:
		print("HIVE_STATION heard: ", order)
		print("HIVE_STATION state: stage=%s time=%.2f clock=%.2f hold=%s/%.2f line=%.2f queued=%s joined=%s" % [hive.stage, hive.stage_time, hive.clock, hive.hold_id, hive.hold_left, hive.line_left, str(hive.lines.slice(0, 3)), str(game.net.joined)])
	expect(reached == ["station"] and guarded >= 6 and leaving and locked_in and dealt and early and hive.stage == "power" and hive.puppets.is_empty(), "At the station the guards have to fall; then Nadja leaves through a door that shuts behind her, the three operators come and go, and the train can be started while the last words are still being said (%d guards)" % guarded)
	var relay_kept: bool = hive.leavers.size() == 1 and bool(hive.leavers[0].keep) and str((hive.leavers[0].node as Teammate).look) == "ghost" and game.team.size() == 2
	expect(told and relay_kept, "What is said at the station comes in its order, nobody talking over anybody: Nadja through the glass, the squad about her, the three operators, - once Ghost has cleared the channel - a Coleman whose words come through whole, and then who stays and who goes, each with his reason; Ghost stays at the relay")
	player.global_position = (map.points.booth as Vector3) + Vector3(0, 0.05, 0)
	player.camera.look_at(preload("res://scripts/interaction_focus.gd").bounds(map.interaction_devices.booth).get_center())
	await frames(4)
	var asked: bool = hive.prompt() != "" and game.interaction_prompt() == hive.prompt()
	game.interact()
	await frames(4)
	var holding: bool = hive.stage == "hold" and hive.progress >= 0.0
	hive.progress = 0.999
	await frames(20)
	# Without fuel the train does not leave: the canisters are found about the station,
	# carried one at a time and filled in at the tank beside the car.
	var dry: bool = hive.stage == "hold" and hive.progress_text.contains("BENZIN") and not map.door_open("car_a")
	var fuelled := true
	for index in range(HiveDirector.FUEL_NEEDED):
		_wipe_all(game)
		player.global_position = hive.fuel_at(index) + Vector3(0, 0.05, 0)
		await frames(3)
		var seen_can: bool = hive.prompt().contains("Benzinkanister") and hive.fuel_cans.size() == HiveDirector.FUEL.size()
		game.interact()
		await frames(2)
		var taken: bool = str(hive.done.get("can_%d" % index, "")) == "host" and not hive.prompt().contains("Benzinkanister")
		player.global_position = hive.tank_at() + Vector3(0, 0.05, 0)
		await frames(3)
		var seen_tank: bool = hive.prompt().contains("Benzin in den Zug")
		game.interact()
		await frames(2)
		var filled: bool = str(hive.done.get("can_%d" % index, "")) == "in" and hive._fuel_in() == index + 1
		if not (seen_can and taken and seen_tank and filled):
			print("HIVE_FUEL %d: seen_can=%s taken=%s seen_tank=%s filled=%s prompt=%s at=%s" % [index, seen_can, taken, seen_tank, filled, hive.prompt(), str(hive.fuel_at(index))])
		fuelled = fuelled and seen_can and taken and seen_tank and filled
	await frames(20)
	expect(dry and fuelled, "The train needs fuel: without it it does not leave, and canisters found about the station are taken up and filled in at the tank, one at a time")
	var boarding: bool = hive.stage == "board" and map.door_open("car_a")
	_wipe_all(game)
	player.global_position = (map.points.car_a as Vector3) + Vector3(0, 0.05, 0)
	await frames(110)
	var rolling: bool = hive.stage == "ride" and not map.door_open("car_a")
	hive.stage_time = 1.7
	await frames(6)
	var moved: bool = player.global_position.distance_to(map.points.car_b) < 2.0 and map.riding and map.room_at(game.team[0].global_position).get("id", "") == "car_b" and hive.leavers.is_empty() and hive.puppets.is_empty()
	hive.stage_time = HiveDirector.RIDE_SECONDS + 0.1
	await frames(6)
	expect(asked and holding and boarding and rolling and moved and hive.stage == "terminal" and not map.riding and map.door_open("car_b") and hive.checkpoint == "terminal", "The train is brought up from the control room while the platform is held; then the squad boards, the doors close, and the car is the one at the terminal")
	_wipe_all(game)
	reached.clear()
	player.global_position = (map.points.control as Vector3) + Vector3(0, 0.05, 0)
	player.camera.look_at(preload("res://scripts/interaction_focus.gd").bounds(map.interaction_devices.control).get_center())
	await frames(4)
	game.interact()
	await frames(4)
	reached.append(hive.stage)
	var gate_up: bool = not map.is_locked("admin")
	_wipe_all(game)
	await step.call("junction", "security")
	player.global_position = (map.points.security as Vector3) + Vector3(0, 0.05, 0)
	player.camera.look_at(preload("res://scripts/interaction_focus.gd").bounds(map.interaction_devices.security).get_center())
	await frames(4)
	game.interact()
	await frames(4)
	reached.append(hive.stage)
	_wipe_all(game)
	await step.call("cafeteria", "lockdown")
	var sealed: bool = map.is_locked("cafe") and map.path_between(map.points.cafeteria, map.points.junction).is_empty() and not map.path_between(map.points.cafeteria, (map.points.cafeteria as Vector3) + Vector3(6, 0, 4)).is_empty()
	hive.progress = 0.999
	await frames(20)
	reached.append(hive.stage)
	expect(reached == ["admin", "security", "cafe", "lockdown", "atrium"] and gate_up and sealed and not map.is_locked("cafe") and not map.is_locked("atrium") and hive.checkpoint == "atrium", "The gate of the terminal opens from the control room, the way north from the security centre; the canteen shuts the squad in for a while and then lets it on (%s)" % str(reached))
	_wipe_all(game)
	reached.clear()
	await step.call("atrium", "generator")
	# (v0.94: wherever this night's switch of the lock's power is, HiveMap.old_way.)
	player.global_position = (map.points.get("power", map.points.generator) as Vector3) + Vector3(0, 0.05, 0)
	player.camera.look_at(preload("res://scripts/interaction_focus.gd").bounds(map.interaction_devices.generator).get_center())
	await frames(4)
	game.interact()
	await frames(4)
	reached.append(hive.stage)
	_wipe_all(game)
	player.global_position = (map.points.decon as Vector3) + Vector3(0, 0.05, 0)
	await frames(6)
	hive.progress = 0.999
	await frames(20)
	reached.append(hive.stage)
	_wipe_all(game)
	await step.call("cross", "hall")
	_wipe_all(game)
	player.global_position = (map.points.hall_end as Vector3) + Vector3(0, 0.05, 0)
	await frames(6)
	hive.progress = 0.999
	await frames(20)
	reached.append(hive.stage)
	_wipe_all(game)
	player.global_position = (map.points.lift as Vector3) + Vector3(0, 0.05, 0)
	await frames(8)
	# The freight lift goes down to the last corridor (BossFight), its gate to the reactor hall
	# and the end boss; when it has fallen and the squad has Nadja, the mission is won.
	reached.append(hive.stage)
	_wipe_all(game)
	player.global_position = (map.points.boss_door as Vector3) + Vector3(0, 0.05, 0)
	await frames(8)
	reached.append(hive.stage)
	var boss_ok: bool = hive.boss.state == "intro"
	hive.boss._skip_intro()
	await frames(8)
	boss_ok = boss_ok and is_instance_valid(game.boss) and game.boss is BossMutant and (game.boss as BossMutant).awake and not map.door_open("boss_gate")
	if is_instance_valid(game.boss):
		game.boss.receive_hit(game.boss.max_health * 3.0, Vector3.FORWARD)
	await frames(8)
	boss_ok = boss_ok and hive.boss.state == "won"
	hive.boss.won_left = 0.0
	await frames(4)
	hive.boss._finish()
	await frames(8)
	var last_word: bool = (not game.radio_queue.is_empty() and str(game.radio_queue[-1][0]) == "m2_end") or hud.radio_label.text.contains("losing your signal")
	expect(reached == ["generator", "decon", "labs", "hall", "exit", "boss_gang", "boss"] and boss_ok and game.state == "win" and hive.on and hive.checkpoint == "boss_gang" and last_word and hive.lines.is_empty(), "Power for the sluice, the sluice, the laboratories, the containment hall, the freight lift down to the reactor hall and its end boss end the mission, and the last word is Coleman's (%s, state %s)" % [str(reached), game.state])
	# --- taking it up again at a checkpoint
	hive.resume_at = "terminal"
	game.start_run()
	await frames(4)
	expect(hive.on and hive.stage == "terminal" and hive.checkpoint == "terminal" and player.global_position.distance_to(map.points.car_b) < 1.5 and not is_instance_valid(hive.nadja) and not map.is_locked("station") and map.is_locked("admin") and map.door_open("car_b") and game.credits >= 900 and game.cabin == map, "A defeat can be taken up at the last checkpoint: the squad stands in the car at the terminal, what lies behind it is open, what lies ahead is shut")
	# --- nobody hangs on small things on the floor: what the rule of the builders calls
	# small (CabinMap.snag_kind - low, a post, a pot plant) has no collider, on this map and
	# on the farm, unless a builder wanted it firm; and the rule has let things go at all.
	# (tools/snag_check.gd lists them and walks a body over every floor.)
	var hive_small: Array = map.snags()
	var farm_small: Array = farm.snags()
	var hive_gone: int = int(map.snag_dropped.low) + int(map.snag_dropped.thin) + int(map.snag_dropped.small)
	var farm_gone: int = int(farm.snag_dropped.low) + int(farm.snag_dropped.thin) + int(farm.snag_dropped.small)
	var plant_at := Vector3(-23.0, 0.4, 21.0)
	var plant_solid := false
	for entry in map.floor_solids():
		if Vector2((entry.at as Vector3).x - plant_at.x, (entry.at as Vector3).z - plant_at.z).length() < 0.3 and float(entry.wide) < 0.7:
			plant_solid = true
	var first_small := "" if hive_small.is_empty() and farm_small.is_empty() else ", the first: %s" % str((hive_small + farm_small)[0].at)
	expect(hive_small.is_empty() and farm_small.is_empty() and hive_gone >= 60 and farm_gone >= 5 and int(farm.snag_dropped.thin) == 0 and not plant_solid, "Small things on the floor are not solid: none of them has a collider in mission two or on the farm, the builders have let %d and %d of them go, and the posts of the farm stand (%d and %d left solid%s)" % [hive_gone, farm_gone, hive_small.size(), farm_small.size(), first_small])
	# --- what the passes over the map's design added: the plan of the Hive on its walls,
	# the lockdown's light and horn with the lock of the canteen, the flooded stretch of
	# the laboratory corridor, the voices of the place
	# (A screen is known by what it shows: two of a name under one node lose theirs.)
	var plans_shown := 0
	var wet := false
	for node in map.find_children("*", "MeshInstance3D", true, false):
		var drawn := node as MeshInstance3D
		if drawn.mesh == null or drawn.mesh.get_surface_count() == 0:
			continue
		var shows: Material = drawn.mesh.surface_get_material(0)
		if shows == map.plan.get("material"):
			plans_shown += 1
		elif shows == map.mats["flood"] and drawn.get_aabb().grow(0.3).has_point(Vector3(0, HiveMap.UNDER + 0.3, -558.0)):
			wet = true
	expect(plans_shown >= 12, "The plan of the Hive is shown in at least twelve places of the map (%d screens)" % plans_shown)
	map.unlock("cafe", true)
	await frames(2)
	var alarm_off: bool = not map.alarm_on and not map.alarm_node.visible
	map.lock("cafe", true)
	await frames(2)
	var alarm_seen: bool = map.alarm_on and map.alarm_node.visible and map.sound != null and bool(map.sound.get("alarm_on"))
	map.unlock("cafe", true)
	await frames(2)
	var alarm_gone: bool = not map.alarm_on and not map.alarm_node.visible and not bool(map.sound.get("alarm_on"))
	map.lock("cafe", true)
	map.set_alarm(false)
	var voices: Vector2i = map.sound.call("count")
	expect(alarm_off and alarm_seen and alarm_gone and not map.alarm_on, "The lockdown's red light and its horn come with the lock of the canteen and go when it opens")
	expect(wet and map.room_of.has("flooded") and map.drip_mesh != null and map.spark_mesh != null and voices.x >= 12 and voices.x == voices.y, "Water stands in the laboratory corridor under drips and sparks, and every voice of the map has its sound (%d of %d)" % [voices.y, voices.x])
	# --- the tower hall: the house's towers in ranks with room for the Prowler between
	# them, one torn open; and the terminals in the walls of the facility - two films for all
	# their screens, and none of them played in a run without a window
	var hall_room: Dictionary = map.room_of.get("containment", {})
	var towers_all := 0
	for tower_kind in map.tower_count:
		towers_all += int(map.tower_count[tower_kind])
	var hall_ground: float = hive.prowl.open_ground(map.points.hall_end)
	var hall_wide: float = hive.prowl.width_of(map.points.hall_end)
	var hall_ways: bool = not map.path_between(map.points.hall_end, map.points.lift).is_empty() and not map.path_between(map.points.hall_end, map.points.hall_end + Vector3(-26.0, 0, 22.0)).is_empty()
	expect(not hall_room.is_empty() and float(hall_room.height) >= 14.0 and int(map.tower_count.get("shaft", 0)) == 4 and int(map.tower_count.get("burst", 0)) == 1 and int(map.tower_count.get("cage", 0)) >= 8 and int(map.tower_count.get("tank", 0)) >= 8 and hall_ground >= HiveProwler.ROOM_MIN and hall_wide >= HiveProwler.WIDE and hall_ways and map.hall_life != null, "The containment hall is the tower hall: %d towers and pumps in ranks, one of them torn open, ways from its middle to the lift and into its corners, and room for the Prowler in its middle (%d m2, %.1f m wide)" % [towers_all, int(hall_ground), hall_wide])
	var term_screens: int = map.terminals.call("count")
	var term_films: Vector2i = map.terminals.call("players")
	var term_shared: bool = map.terminals.call("shared")
	var term_both: bool = int(map.terminals.call("count", "specimen")) >= 5 and int(map.terminals.call("count", "crucible")) >= 5
	var term_still: bool = DisplayServer.get_name() != "headless" or (term_films == Vector2i.ZERO and not bool(map.terminals.get("films")))
	var term_tags: int = map.find_children("*TerminalTag*", "Label3D", true, false).size()
	expect(term_screens >= 12 and term_screens == map.terminal_places.size() and term_tags == term_screens - 1 and term_both and term_shared and term_films.x <= 2 and term_still, "Terminals in the walls of the facility: %d screens show two loops, every loop on one surface for all its screens, and no film is played in a run without a window (%d players)" % [term_screens, term_films.x])
	# --- the ways in: holes in ceilings and walls, windows, the edge of the platform - where
	# they are, that somebody who comes through one stands on free ground from which he gets
	# at the survivor, that the director uses them to flank, and what camping brings
	var ways: HiveEntries = hive.entries
	hive.set_process(false)
	hive.prowl.set_process(false)
	_wipe_all(game)
	for id in map.areas:
		map.unlock(str(id), true)
	for mate in game.team:
		mate.set_physics_process(false)
		mate.global_position = (map.points.landing as Vector3) + Vector3(2, 0.05, 0)
	await frames(3)
	var way_rooms := {}
	var way_kinds := {}
	var way_faults: Array[String] = []
	for entry in map.entries:
		way_rooms[str(entry.room)] = int(way_rooms.get(str(entry.room), 0)) + 1
		way_kinds[str(entry.kind)] = int(way_kinds.get(str(entry.kind), 0)) + 1
		var way_land: Vector3 = entry.land
		if way_land == Vector3.INF:
			way_faults.append("%s: no ground" % entry.id)
			continue
		var way_level: int = map.level_of(way_land + Vector3(0, 0.3, 0))
		var way_from: Vector3 = map.points.landing if way_level in [map.ground, map.upper] else (map.points.platform if way_level == map.under else map.points.terminal)
		var way_cell := Vector2i(roundi(way_land.x / CabinMap.CELL), roundi(way_land.z / CabinMap.CELL))
		if not bool(entry.get("fixed", false)) and map.navigation[way_level].is_point_solid(way_cell):
			way_faults.append("%s: its ground is closed" % entry.id)
		elif map.path_between(way_land, way_from).is_empty():
			way_faults.append("%s: no way from it" % entry.id)
		elif is_instance_valid(entry.node) == (str(entry.kind) == "edge"):
			way_faults.append("%s: nothing to rattle" % entry.id)
	expect(map.entries.size() >= 100 and way_faults.is_empty() and way_kinds.size() == 7 and int(way_kinds.get("walk", 0)) >= 12 and int(way_kinds.get("drop", 0)) >= 30 and int(way_kinds.get("hole", 0)) >= 30 and int(way_kinds.get("duct", 0)) >= 10 and int(way_kinds.get("window", 0)) >= 8, "The map has more than a hundred ways in through ceilings, walls, windows and over the edge of the platforms, each leading to free ground that is joined to the rest (%d: %s)%s" % [map.entries.size(), str(way_kinds), "" if way_faults.is_empty() else " - " + ", ".join(PackedStringArray(way_faults.slice(0, 6)))])
	var thin: Array[String] = []
	for need in [["ring_s", 8], ["spine", 4], ["lab_corridor", 5], ["cross", 4], ["maint", 4], ["platform", 7], ["stairs", 1], ["stair_lobby", 1], ["terminal", 6], ["cafeteria", 6], ["atrium", 6], ["containment", 6], ["dining", 2], ["checkpoint", 2]]:
		if int(way_rooms.get(str(need[0]), 0)) < int(need[1]):
			thin.append("%s has %d" % [need[0], int(way_rooms.get(str(need[0]), 0))])
	expect(thin.is_empty(), "Every long passage - the ring, the spine, the laboratory corridor, the crossing, the plant passage, the stairs, the platform - and every hall that is held has its ways in%s" % ("" if thin.is_empty() else ": " + ", ".join(PackedStringArray(thin))))
	# Where a squad could sit tight: every room with a single door, and every supply point
	# under a roof. (Nadja's lock is hers alone, and nobody stays in the car of a train.)
	var snug: Array[String] = []
	for room in map.rooms:
		if bool(room.outdoor) or room.get("nav", true) == false or room.get("walls", true) == false or (room.doors as Array).size() != 1 or str(room.id) == "airlock" or str(room.id) == "boss_lift":
			continue
		if not way_rooms.has(str(room.id)):
			snug.append(str(room.id))
	var far_supply := 0
	for station in map.stations:
		if str(station.kind) != "shop" or not map.is_indoors(station.pos):
			continue
		var nearest_way := INF
		for entry in map.entries:
			nearest_way = minf(nearest_way, (entry.land as Vector3).distance_to(station.pos))
		if nearest_way > 14.0:
			far_supply += 1
	expect(snug.is_empty() and far_supply == 0 and way_rooms.has("booth") and way_rooms.has("control") and way_rooms.has("guard") and way_rooms.has("generator") and way_rooms.has("security"), "Every room with a single door has a way in of its own, every room the mission sends the squad into, and every supply point under a roof has one near%s" % ("" if snug.is_empty() else " - without: " + ", ".join(PackedStringArray(snug))))
	# --- somebody comes through each kind of them
	hive.stage = "admin"
	hive.stage_time = 30.0
	var through: Array[String] = []
	var longest_way := 0.0
	for trial in [["ring_s_drop", Vector3(-33, 0, -365)], ["ring_s_hole", Vector3(-27, 0, -365)], ["ring_s_duct", Vector3(-15, 0, -365)], ["dining_window", Vector3(0, 0, 5.6)], ["kitchen_cellar", Vector3(17, 0, 5)], ["platform_edge", Vector3(-18, 0, -45)]]:
		var way_index := -1
		for k in range(map.entries.size()):
			if way_index < 0 and str(map.entries[k].id).begins_with(str(trial[0])):
				way_index = k
		if way_index < 0:
			through.append("%s: missing" % trial[0])
			continue
		var way: Dictionary = map.entries[way_index]
		var goal: Vector3 = way.land
		face(game, Vector3((trial[1] as Vector3).x, goal.y + 0.05, (trial[1] as Vector3).z), 0.0)
		await frames(2)
		var comer: Infected = ways.come(way_index, "mauler")
		if comer == null:
			through.append("%s: nobody came" % way.id)
			continue
		var began_at := comer.global_position
		var carried: bool = comer.entering == ways and began_at.distance_to(goal) > 0.6
		var steps := 0
		while is_instance_valid(comer) and comer.entering != null and steps < 150:
			await frames(1)
			steps += 1
		longest_way = maxf(longest_way, steps / 60.0)
		var stands: bool = is_instance_valid(comer) and not comer.dead and Vector2(comer.global_position.x - goal.x, comer.global_position.z - goal.z).length() < 0.5 and absf(comer.global_position.y - goal.y) < 0.3
		var gap_before: float = comer.global_position.distance_to(player.global_position) if stands else 0.0
		var reaches: bool = stands and not map.path_between(comer.global_position, player.global_position).is_empty()
		await frames(80)
		var nearer: bool = is_instance_valid(comer) and (comer.dead or comer.global_position.distance_to(player.global_position) < gap_before - 0.5)
		if not (carried and stands and reaches and nearer and steps < 80 and absf(steps / 60.0 - ways.seconds(way_index)) < 0.2):
			through.append("%s: carried %s stands %s reaches %s nearer %s after %d steps (meant %.2f s)" % [way.id, str(carried), str(stands), str(reaches), str(nearer), steps, ways.seconds(way_index)])
		_wipe_all(game)
		await frames(2)
	expect(through.is_empty() and longest_way < 1.25, "Out of a ceiling, out of a hole in a wall, out of a duct, through a window, out of the cellar and up from the track: whoever comes through is carried to free ground within about a second and goes for the survivor from there (the longest took %.2f s)%s" % [longest_way, "" if through.is_empty() else " - " + "; ".join(PackedStringArray(through))])
	# Shot on the way down, the body still comes down; and not everybody fits through.
	var drop_way := -1
	for k in range(map.entries.size()):
		if drop_way < 0 and str(map.entries[k].id).begins_with("office_drop"):
			drop_way = k
	face(game, (map.points.office as Vector3) + Vector3(-6, 0.05, 6), 0.0)
	var faller: Infected = ways.come(drop_way, "striker")
	await frames(8)
	var in_the_air: bool = faller.global_position.y > HiveMap.UNDER + 1.0 and faller.entering == ways
	faller.receive_hit(99999.0, Vector3.FORWARD)
	await frames(50)
	var came_down: bool = faller.dead and faller.entering == null and absf(faller.global_position.y - HiveMap.UNDER) < 0.2
	var size_matters: bool = not ways.send("crusher") and not ways.send("prowler") and not ways.send("cru_assault") and not ways.send("cru_shield") and ways.due.is_empty()
	expect(in_the_air and came_down and size_matters, "An infected shot on its way out of a ceiling falls to the floor like any other; the Crusher, the Prowler and the soldiers cannot use a way in at all")
	_wipe_all(game)
	await frames(2)
	# --- the director: not in the first seconds of a stage, never where nobody keeps coming,
	# and mostly from behind and from the side
	var truce := true
	# (v0.94: from Nadja's door on the station is under attack while the story is told.)
	for id in ["station", "nadja", "board", "ride"]:
		truce = truce and not HiveDirector.PRESSURE.has(id)
	face(game, Vector3(0, HiveMap.UNDER + 0.05, -365), -PI / 2)
	await frames(2)
	hive.stage_time = 2.0
	var too_soon: bool = not ways.send("mauler")
	hive.stage_time = 30.0
	ways.camp_time = 0.0
	var sides := {"behind": 0, "beside": 0, "ahead": 0}
	var near_ones := 0
	var looks := -player.global_basis.z
	for k in range(240):
		var pick := ways.choose()
		if pick < 0:
			continue
		var to_way: Vector3 = (map.entries[pick].land as Vector3) - player.global_position
		var side := Vector2(looks.x, looks.z).normalized().dot(Vector2(to_way.x, to_way.z).normalized())
		sides["behind" if side < -0.25 else ("beside" if side < 0.55 else "ahead")] += 1
		if to_way.length() < HiveEntries.KEEP:
			near_ones += 1
	expect(truce and too_soon and near_ones == 0 and int(sides.behind) > int(sides.ahead) * 1.5 and int(sides.behind) + int(sides.beside) + int(sides.ahead) >= 200, "Nobody comes through a way in during the first seconds of a stage or while there is a truce; in a passage they come mostly behind the survivor's back, never on top of him (behind %d, beside %d, ahead %d)" % [int(sides.behind), int(sides.beside), int(sides.ahead)])
	# --- a stage runs: most of those who keep coming take a way in, with a warning first
	hive.stage = "lockdown"
	ways.came = 0
	ways.passed = 0
	ways.used.clear()
	ways.told.clear()
	hud.banner_left = 0.0
	var warned := 0
	for k in range(600):
		hive.stage_time += 0.05
		hive._run_pressure(0.05)
		warned = maxi(warned, ways.coming())
		ways.camp_time = 0.0
		ways._process(0.05)
		if game.alive_count >= 6:
			_wipe_all(game)
	var open_share: float = float(ways.came) / maxf(1.0, ways.came + ways.passed)
	# (a way in pours: what came were packs, out of several ways in)
	var mouths := {}
	for index in ways.used:
		mouths[index] = true
	# (Three packs out of two ways in are the least a fair run of the dice gives in half a
	# minute: one delivery in eight still comes the old way, and the choice of a way in is random.)
	expect(ways.packs >= 3 and ways.biggest >= 3 and ways.came >= ways.packs * 2 and mouths.size() >= 2 and hive._crowd() == int(HiveDirector.PRESSURE.lockdown[1]) + game.extra_guns(), "A way in pours: in half a minute of the lockdown %d came in %d packs (the biggest %d) out of %d ways in, and %d may be alive at once" % [ways.came, ways.packs, ways.biggest, mouths.size(), hive._crowd()])
	expect(ways.came >= 4 and warned >= 1 and open_share > 0.4 and ways.told.has("hole"), "While a stage runs, most of those who keep coming are announced at a way in and come through it - the first time the survivor is told what the noise means -; the others come as before, from where nobody looks (%d of %d)" % [ways.came, ways.came + ways.passed])
	_wipe_all(game)
	await frames(2)
	# --- a pack: one behind the other, each a step beside the one before; and whoever is
	# fresh out of a way in is quicker, takes less and deals less for a few seconds - and
	# it shows
	var pour_way := -1
	for k in range(map.entries.size()):
		if pour_way < 0 and str(map.entries[k].id).begins_with("ring_s_drop"):
			pour_way = k
	var pour: Dictionary = map.entries[pour_way]
	face(game, (pour.land as Vector3) + Vector3(7, 0.05, 2), 0.0)
	await frames(2)
	var places := {}
	var fanned: bool = ways.spot(pour, 0) == pour.land
	for fan in range(1, 7):
		var place: Vector3 = ways.spot(pour, fan)
		places[place.snapped(Vector3.ONE * 0.05)] = true
		fanned = fanned and (place == pour.land or is_equal_approx(place.distance_to(pour.land), HiveEntries.FAN))
	ways.due.clear()
	ways.came = 0
	ways.packs = 0
	var four: Array[String] = ["mauler", "striker", "mauler", "mauler"]
	ways.announce(pour_way, "mauler", four)
	var queued: bool = ways.coming() == 4 and is_equal_approx(float(ways.due[3].left) - float(ways.due[0].left), 3 * HiveEntries.GAP) and ways.rested[pour_way] > ways.clock + 3 * HiveEntries.GAP
	var first_alone := false
	for k in range(150):
		await frames(1)
		if ways.came == 1 and ways.coming() == 3:
			first_alone = true
	var fresh_ones := 0
	var newcomer: Infected = null
	for node in game.enemies.get_children():
		if node is Infected and (node as Infected).fresh > 0.0 and not (node as Infected).dead:
			fresh_ones += 1
			newcomer = node
	var harm_rule := float(game.rules.harm)
	var bonus := false
	var dusted := false
	var worn := false
	if newcomer != null:
		newcomer.fresh = HiveEntries.FRESH_SECONDS
		await frames(2)
		var had: float = newcomer.health
		newcomer.receive_hit(20.0, Vector3.FORWARD)
		bonus = is_equal_approx(had - newcomer.health, 20.0 * HiveEntries.FRESH_WARD) and is_equal_approx(newcomer.harm(), harm_rule * HiveEntries.FRESH_HARM)
		dusted = newcomer.model.mesh_instance.material_overlay == null
		newcomer.fresh = 0.02
		await frames(4)
		had = newcomer.health
		newcomer.receive_hit(20.0, Vector3.FORWARD)
		worn = newcomer.fresh == 0.0 and is_equal_approx(had - newcomer.health, 20.0) and is_equal_approx(newcomer.harm(), harm_rule) and newcomer.model.mesh_instance.material_overlay == null
	expect(fanned and places.size() >= 3 and queued and first_alone and ways.came == 4 and ways.packs == 1, "A pack comes through a way in one behind the other, %.1f s apart, each a step beside the one before (%d places around the landing), and the way in rests after the last of them" % [HiveEntries.GAP, places.size()])
	expect(fresh_ones >= 1 and bonus and dusted and worn and HiveEntries.FRESH_PACE > 1.0, "Fresh out of a way in a body is quicker, takes %d %% less and deals %d %% less for %d seconds, with nothing laid over its skin; then it is as any other" % [roundi((1.0 - HiveEntries.FRESH_WARD) * 100), roundi((1.0 - HiveEntries.FRESH_HARM) * 100), roundi(HiveEntries.FRESH_SECONDS)])
	_wipe_all(game)
	await frames(2)
	# --- the two places that were empty: the terminal has somebody coming now, on to its
	# gallery too; the canteen's ceiling opens all over
	var on_deck := 0
	var deck_reached := true
	var term_ways := 0
	var cafe_drops := 0
	for way in map.entries:
		if str(way.room) == "terminal":
			term_ways += 1
			if absf((way.land as Vector3).y - HiveMap.DECK) < 0.3:
				on_deck += 1
				deck_reached = deck_reached and not map.path_between(way.land, map.points.control).is_empty() and not map.path_between(way.land, map.points.terminal).is_empty()
		elif str(way.room) == "cafeteria" and str(way.kind) == "drop":
			cafe_drops += 1
	var every_pack := true
	for id: String in HiveDirector.PRESSURE:
		var sizes: Array = HiveDirector.PRESSURE[id][4]
		every_pack = every_pack and int(sizes[0]) >= 1 and int(sizes[1]) >= int(sizes[0]) and (id == "landing" or int(sizes[1]) >= 2)
	expect(HiveDirector.PRESSURE.has("terminal") and term_ways >= 13 and on_deck >= 5 and deck_reached and cafe_drops >= 8 and every_pack, "The terminal has infected coming while it lasts, through %d ways in - %d of them come down on its gallery, from where they reach the control room and the hall -, and the canteen's ceiling has %d holes" % [term_ways, on_deck, cafe_drops])
	# --- the other looks of a way in: a wall torn open into a dark cavity, a door forced
	# half open, a ceiling come down, a trench under gratings, a pipe chase that burst
	var way_looks := {}
	for way in map.entries:
		var look := str(way.get("look", "pipes" if str(way.get("skin", "")) == "pipes" else ""))
		way_looks[look] = int(way_looks.get(look, 0)) + 1
	var other_ways: Array[String] = []
	var out_of_sight := true
	for trial in [["ring_s_breach", Vector3(24, 0, -365)], ["terminal_gate", Vector3(16, 0, -340)], ["ring_s_fall", Vector3(-11, 0, -364.5)], ["maint_trench", Vector3(39, 0, -469.2)]]:
		var way_index := -1
		for k in range(map.entries.size()):
			if way_index < 0 and str(map.entries[k].id).begins_with(str(trial[0])):
				way_index = k
		if way_index < 0:
			other_ways.append("%s: missing" % trial[0])
			continue
		var way: Dictionary = map.entries[way_index]
		var goal: Vector3 = way.land
		face(game, Vector3((trial[1] as Vector3).x, goal.y + 0.05, (trial[1] as Vector3).z), 0.0)
		await frames(2)
		var comer: Infected = ways.come(way_index, "mauler")
		if comer == null:
			other_ways.append("%s: nobody came" % way.id)
			continue
		# (Out of a cavity: where it begins nobody in the room sees it - a wall is between.)
		if str(way.look) == "breach":
			var eye: Vector3 = player.global_position + Vector3(0, 1.6, 0)
			var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, comer.global_position + Vector3(0, 1.2, 0), 1))
			out_of_sight = out_of_sight and not hit.is_empty() and comer.global_position.distance_to(way.at) > 3.5
		var steps := 0
		while is_instance_valid(comer) and comer.entering != null and steps < 240:
			await frames(1)
			steps += 1
		var stands: bool = is_instance_valid(comer) and not comer.dead and Vector2(comer.global_position.x - goal.x, comer.global_position.z - goal.z).length() < 0.5 and absf(comer.global_position.y - goal.y) < 0.3
		var gap_before: float = comer.global_position.distance_to(player.global_position) if stands else 0.0
		var reaches: bool = stands and not map.path_between(comer.global_position, player.global_position).is_empty()
		await frames(80)
		var nearer: bool = is_instance_valid(comer) and (comer.dead or comer.global_position.distance_to(player.global_position) < gap_before - 0.5)
		if not (stands and reaches and nearer and absf(steps / 60.0 - ways.seconds(way_index)) < 0.25 and steps < 170):
			other_ways.append("%s: stands %s reaches %s nearer %s after %d steps (meant %.2f s)" % [way.id, str(stands), str(reaches), str(nearer), steps, ways.seconds(way_index)])
		_wipe_all(game)
		await frames(2)
	# (The cavity belongs to its room and is ground like any other as far as its slab:
	# whoever stands in it is found there. Behind the slab, where they wait, nobody gets;
	# the trench is no ground at all.)
	var nook_room := ""
	var nook_open := false
	var behind_closed := false
	var pit_closed := false
	var cornered := false
	var torn_way := {}
	for way in map.entries:
		if torn_way.is_empty() and str(way.id).begins_with("ring_s_breach"):
			torn_way = way
	for host in map.rooms:
		if str(host.id) == "ring_s" and host.has("nooks") and not torn_way.is_empty():
			var nook: Rect2 = host.nooks[0]
			var nook_inside := Vector3(nook.get_center().x, HiveMap.UNDER + 0.1, nook.get_center().y)
			var nook_wait: Vector3 = (torn_way.path as PackedVector3Array)[0]
			var nook_grid: AStarGrid2D = map.navigation[int(host.level)]
			nook_room = str(map.room_at(nook_inside).get("id", ""))
			nook_open = not nook_grid.is_point_solid(Vector2i(roundi(nook_inside.x / CabinMap.CELL), roundi(nook_inside.z / CabinMap.CELL))) and bool(map.is_indoors(nook_inside)) and not map.path_between(nook_inside, torn_way.land).is_empty()
			behind_closed = nook_grid.is_point_solid(Vector2i(roundi(nook_wait.x / CabinMap.CELL), roundi(nook_wait.z / CabinMap.CELL)))
			face(game, nook_inside, 0.0)
			await frames(2)
			var nook_hunter: Infected = hive._place("mauler", (torn_way.land as Vector3) + (torn_way.out as Vector3) * 3.0)
			if nook_hunter != null:
				nook_hunter.alert = true
				for k in range(420):
					await frames(1)
					if not cornered and is_instance_valid(nook_hunter) and nook_hunter.global_position.distance_to(player.global_position) < 1.8:
						cornered = true
			_wipe_all(game)
			await frames(2)
		if str(host.id) == "maint" and host.has("pits"):
			var pit: Rect2 = host.pits[0]
			pit_closed = map.navigation[int(host.level)].is_point_solid(Vector2i(roundi(pit.get_center().x / CabinMap.CELL), roundi(pit.get_center().y / CabinMap.CELL)))
	expect(other_ways.is_empty() and out_of_sight and int(way_looks.get("breach", 0)) >= 6 and int(way_looks.get("gate", 0)) >= 5 and int(way_looks.get("fall", 0)) >= 2 and int(way_looks.get("trench", 0)) >= 5 and int(way_looks.get("pipes", 0)) >= 6, "A way in has other looks too - %d walls torn open into a dark cavity (they come round a slab at its back, out of sight, and walk out), %d doors forced half open, %d ceilings come down, %d trenches under gratings, %d burst pipe chases -, and a body comes through each as it is meant to%s" % [int(way_looks.get("breach", 0)), int(way_looks.get("gate", 0)), int(way_looks.get("fall", 0)), int(way_looks.get("trench", 0)), int(way_looks.get("pipes", 0)), "" if other_ways.is_empty() else ": " + "; ".join(PackedStringArray(other_ways))])
	expect(nook_room == "ring_s" and nook_open and behind_closed and cornered and pit_closed, "A cavity behind a torn wall counts as its room and is ground like any other as far as its slab - an infected finds whoever stands in it -; behind the slab and over a trench nobody walks (%s, open %s, behind closed %s, found %s, trench closed %s)" % [nook_room, str(nook_open), str(behind_closed), str(cornered), str(pit_closed)])
	# --- camping: staying put is noticed, and answered from the nearest ways in - the one
	# in the survivor's own room among them -, sooner and with more
	face(game, Vector3(27.5, HiveMap.UNDER + 0.05, -410.0), 0.0)
	hive.stage = "lockdown"
	hive.stage_time = 30.0
	ways.camp_at = Vector3.INF
	await frames(30)
	var counting: bool = ways.camp_time > 0.3 and ways.camp_time < 0.8 and ways.heat() == 0.0 and ways.haste() == 1.0 and ways.more() == 0
	face(game, Vector3(27.5, HiveMap.UNDER + 0.05, -420.0), 0.0)
	await frames(6)
	var moved_on: bool = ways.camp_time < 0.2
	face(game, Vector3(27.5, HiveMap.UNDER + 0.05, -410.0), 0.0)
	await frames(6)
	ways.camp_time = HiveEntries.CAMP_AFTER + HiveEntries.CAMP_FULL + 1.0
	var hot: bool = ways.heat() == 1.0 and is_equal_approx(ways.haste(), HiveEntries.CAMP_HASTE) and ways.more() == HiveEntries.CAMP_MORE
	var nearest_three: Array = ways.found(player.global_position).slice(0, HiveEntries.CAMP_NEAREST)
	var own_room := 0
	var strays := 0
	ways.came = 0
	ways.passed = 0
	ways.used.clear()
	for k in range(600):
		hive.stage_time += 0.05
		hive._run_pressure(0.05)
		ways.camp_time = HiveEntries.CAMP_AFTER + HiveEntries.CAMP_FULL + 1.0
		ways._process(0.05)
		if game.alive_count >= 10:
			_wipe_all(game)
	for index in ways.used:
		var close := false
		for item: Array in nearest_three:
			close = close or int(item[1]) == index
		if str(map.entries[index].room) == "kitchen_f":
			own_room += 1
		elif not close and (map.entries[index].land as Vector3).distance_to(player.global_position) > 22.0:
			strays += 1
	expect(counting and moved_on and hot and ways.used.size() >= 12 and ways.passed == 0 and own_room >= 3 and strays == 0, "A survivor who stays in one place is noticed after a while: then everybody comes through the ways in nearest to him - also the one in his own room -, sooner than the stage says and a few more at once (%d in half a minute, %d of them in his room)" % [ways.used.size(), own_room])
	_wipe_all(game)
	for mate in game.team:
		mate.set_physics_process(true)
	hive.prowl.set_process(true)
	hive.set_process(true)
	await frames(3)
	# --- the weapon caches off the way, and the lockers' short list
	await _hive_caches(game)
	# --- and back to the farm
	game.return_to_menu()
	await frames(3)
	profile.mode = "story"
	profile.mission = 1
	var home: bool = game.cabin == farm and farm.is_inside_tree() and not map.is_inside_tree() and not hive.on and game.state == "menu" and not game.sounds.dry
	game.team_enabled = false
	game.start_run()
	await frames(3)
	expect(home and game.cabin == farm and game.mode == "story" and not hive.on and game.phase == "preparing" and game.credits == 120 and player.global_position.y > -1.0 and not farm.path_between(farm.points.yard_south, farm.points.hall).is_empty(), "Back in the menu the farm is in the world again, and the next night there is an ordinary one")
	# --- the farm is untouched by the caches: its shop sells every weapon, as it always did
	game.credits = 5000
	game.wave = 9
	player.position = (farm.points.shop as Vector3) + Vector3(0, 0.05, 0)
	game.open_shop()
	var on_sale := 0
	var farm_note := false
	for tab: String in ["weapons", "sidearms", "heavy", "class"]:
		hud._open_tab(tab)
		for entry: Dictionary in hud.counter.entries:
			on_sale += 1 if str(entry.get("kind", "")) == "weapon" else 0
			farm_note = farm_note or str(entry.get("head", "")).contains("Waffenlagern")
	var farm_sells: bool = game.buy_weapon("g36") and player.inventory.has("g36")
	game.resume_run()
	var no_side := true
	for marker in game.markers():
		no_side = no_side and not marker.has("side")
	expect(on_sale == Survivor.ORDER.size() and not farm_note and farm_sells and no_side and not hive.caches.on and hive.caches.prompt() == "", "On the farm nothing has changed: its shop lists and sells every weapon (%d), and no cache is a side goal there" % on_sale)
	profile.mode = kept_mode
	profile.mission = kept_mission
	# --- nothing stands in a doorway of the map: no wall, no plinth or wainscot that runs
	# on through it, no rib, no model. A second map is built for this, apart from the tree
	# and with every one of its boxes noted (see HiveCore.doorway_faults, which
	# tools/door_check.gd prints in full).
	MeshBatch.watched.clear()
	MeshBatch.watching = true
	var probe := HiveMap.new()
	probe._ready()
	MeshBatch.watching = false
	var in_doorways: Array = probe.doorway_faults(MeshBatch.watched)
	var doorways: int = probe.doorways_tried().size()
	MeshBatch.watched.clear()
	probe.free()
	var first_find := "" if in_doorways.is_empty() else ", the first: %s in %s" % [in_doorways[0].what, in_doorways[0].door]
	expect(doorways >= 50 and in_doorways.is_empty(), "No doorway of the second mission's map has anything standing in it (%d doorways tried, %d finds%s)" % [doorways, in_doorways.size(), first_find])

## The weapon caches of the second mission (HiveCaches): what its lockers still sell,
## where the other weapons lie, how a cache is opened and what a checkpoint keeps.
func _hive_caches(game: Node3D) -> void:
	var player: Survivor = game.player
	var hive: HiveDirector = game.hive
	var hud: SurvivalHUD = game.hud
	game.return_to_menu()
	await frames(2)
	game.profile.mission = 2
	game.start_run()
	await frames(3)
	var map := game.cabin as HiveMap
	var caches: HiveCaches = hive.caches
	hive.set_process(false)
	hive.prowl.set_process(false)
	# (The ways in begin their night a frame behind the director, and whether they have by
	# now hangs on how the frames fell: begun here, or a pack announced below is wiped when
	# they do.)
	hive.entries.begin()
	hive.entries.seen = hive.clock
	for mate in game.team:
		mate.set_physics_process(false)
	_wipe_all(game)
	# --- the lockers sell the short list, and nothing else
	game.credits = 5000
	game.wave = 9
	face(game, beside(game, "shop", map.points.supply_lz), 0.0)
	game.open_shop()
	var listed: Array[String] = []
	var note := false
	for tab: String in ["weapons", "sidearms", "heavy", "class"]:
		hud._open_tab(tab)
		for entry: Dictionary in hud.counter.entries:
			if str(entry.get("kind", "")) == "weapon":
				listed.append(str(entry.id))
			note = note or str(entry.get("head", "")).contains("Waffenlagern")
	var refused: bool = not game.buy_weapon("g36") and not game.buy_weapon("minigun") and not player.inventory.has("g36")
	var plain: bool = game.buy_weapon("ak") and player.inventory.has("ak") and player.inventory.has("pistol")
	# (The trees of abilities at a locker: the weapon of a tree under the rule it always had -
	# three points, the tree in force -, the tree in force changed on the spot, and what he
	# carries of the other tree stays his until he trades it in.)
	var ranks_then: Dictionary = game.skills.ranks.duplicate()
	var tree_then: String = game.skills.chosen
	game.skills.ranks = {"sweeper_damage": 3, "breacher_heavy": 3, "hunter_damage": 2}
	game.skills.chosen = "sweeper"
	var own_tree: bool = game.may_switch_tree() and not game.buy_weapon("fifty") and not game.buy_weapon("nitro") and game.buy_weapon("flamer") and player.inventory.has("flamer")
	var changed: bool = game.choose_tree("breacher") and player.inventory.has("flamer") and player.current_weapon == "flamer" and game.skills.weapon_barred("flamer") == "SÄUBERER nicht aktiv" and not game.buy_weapon("nitro")
	var other_tree: bool = game.buy_weapon("fifty") and player.inventory.has("fifty") and game.choose_tree("hunter") and game.skills.weapon_barred("nitro") == "3 Punkte in JÄGER" and not game.buy_weapon("nitro")
	game.skills.ranks = ranks_then
	game.skills.chosen = tree_then
	game.profile.skill_tree = tree_then
	expect(own_tree and changed and other_tree, "At a locker of the second mission the weapon of a tree is sold under the rule it always had; the tree in force is changed there on the spot, the weapon of the tree left behind stays in his hands, and the locker sells that of the new one")
	game.resume_run()
	var short := listed.size() == HiveCaches.STANDARD.size()
	for id in listed:
		short = short and HiveCaches.sells(id)
	var only_found := HiveCaches.found_only()
	expect(short and note and refused and plain and listed.has("rifle") and listed.has("pistol") and listed.has("flamer") and listed.has("nitro") and listed.has("fifty") and only_found.size() >= 12 and only_found.has("minigun") and not only_found.has("rifle"), "The weapon lockers of the second mission sell the standard weapons only - the carbine, one rifle, one submachine gun, the sidearm and the weapons of the trees (%s) -, say where the others are, and refuse the rest" % ", ".join(PackedStringArray(listed)))
	player.inventory = {"rifle": {"ammo": 30, "reserve": 180, "level": 0}}
	player.equip_weapon("rifle", true)
	# --- every night a share of the places holds a cache, other ones from night to night,
	# the dearer weapons deeper in and behind a lock
	var sites: Array[Dictionary] = map.caches
	var dealt_now: Dictionary = HiveCaches.deal(caches.night, sites)
	var as_dealt := true
	var live_now := 0
	for index in range(sites.size()):
		var holds := str(sites[index].holds)
		live_now += 1 if str(sites[index].state) == "shut" else 0
		as_dealt = as_dealt and holds == str(dealt_now.get(index, "")) and (str(sites[index].state) == "shut") == dealt_now.has(index)
	var seen := {}
	var same := 0
	var fewest := 99
	var most := 0
	var standard_found := 0
	var worth := {"plain": 0.0, "sealed": 0.0, "shallow": 0.0, "deep": 0.0}
	var count := {"plain": 0, "sealed": 0, "shallow": 0, "deep": 0}
	var before: Dictionary = {}
	for night in range(1, 41):
		var dealt: Dictionary = HiveCaches.deal(night, sites)
		same += 1 if dealt == before else 0
		before = dealt
		fewest = mini(fewest, dealt.size())
		most = maxi(most, dealt.size())
		var twice := {}
		for index: int in dealt:
			seen[index] = true
			var weapon := str(dealt[index])
			standard_found += 1 if HiveCaches.sells(weapon) or not Survivor.WEAPONS.has(weapon) or twice.has(weapon) else 0
			twice[weapon] = true
			var price := float(Survivor.WEAPONS[weapon].price)
			var lock := "sealed" if bool(sites[index].sealed) else "plain"
			worth[lock] += price
			count[lock] += 1
			if int(sites[index].depth) <= 1 or int(sites[index].depth) == 3:
				var where := "deep" if int(sites[index].depth) == 3 else "shallow"
				worth[where] += price
				count[where] += 1
	var again: bool = HiveCaches.deal(7, sites) == HiveCaches.deal(7, sites)
	var by_depth: bool = float(worth.deep) / maxf(1.0, count.deep) > float(worth.shallow) / maxf(1.0, count.shallow) * 1.6 and float(worth.sealed) / maxf(1.0, count.sealed) > float(worth.plain) / maxf(1.0, count.plain) * 1.4
	expect(sites.size() >= 24 and as_dealt and live_now == dealt_now.size() and live_now >= 8 and live_now < sites.size() and seen.size() == sites.size() and same == 0 and again and fewest >= 8 and most <= 16 and standard_found == 0 and by_depth, "A night deals a share of the places a cache each (%d of %d tonight, %d to %d in forty nights, every place in some of them, no two nights alike); what is in it is never a standard weapon nor twice the same, the dearer ones deeper in and behind a lock (%d on average in a plain one, %d in a sealed one)" % [live_now, sites.size(), fewest, most, int(float(worth.plain) / maxf(1.0, count.plain)), int(float(worth.sealed) / maxf(1.0, count.sealed))])
	# --- nobody knows of a cache before he has come near it or read of it
	for id in map.areas:
		map.unlock(str(id), true)
	caches.fill_all({"werkstatt": "revolver", "depot_kiste": "shotgun", "depot": "mg", "scanner": "mp7"})
	face(game, map.points.landing_out, 0.0)
	var unknown: bool = caches.markers().is_empty() and caches.summary().is_empty() and hive.prompt() == ""
	var shop_index := caches._index_of("werkstatt")
	var shed: Dictionary = sites[shop_index]
	face(game, (shed.stand as Vector3) + (shed.frame as Transform3D).basis.z * 6.0 + Vector3(0, 0.05, 0), 0.0)
	caches._notice(player.global_position)
	var side_marks: Array = game.markers()
	var lines: Array[String] = hive.summary()
	var noticed: bool = bool(shed.known) and not caches.markers().is_empty() and bool(caches.markers()[0].get("side", false)) and hive.markers().size() <= 1 and (hive.markers().is_empty() or not hive.markers()[0].has("side")) and side_marks.size() == hive.markers().size() + caches.markers().size() and " ".join(PackedStringArray(lines)).contains("NEBENZIEL") and (lines.is_empty() or not lines[0].contains("NEBENZIEL") or hive.goal == "")
	var board_known := 0
	var board_read := false
	for board in caches.boards:
		if str(board.group) == "station":
			face(game, Vector3((board.at as Vector3).x, HiveMap.UNDER + 0.05, (board.at as Vector3).z + 2.0), 0.0)
			caches._notice(player.global_position)
			board_read = bool(board.read) and is_instance_valid(board.marks) and (board.marks as MeshInstance3D).mesh != null
	for site in sites:
		board_known += 1 if str(site.group) == "station" and bool(site.known) else 0
	var screens_name := 0
	for screen in caches.screens:
		screens_name += 1 if int(screen.names) >= 0 and (screen.line as Label3D).text.contains("WAFFENLAGER") else 0
	expect(unknown and noticed and board_read and board_known == 3 and caches.boards.size() >= 8 and screens_name >= 4, "A cache is a side goal once the survivor has come near it or has read a display that marks tonight's caches (%d displays, %d terminals name the nearest): a line under the stage's goal and a small mark beside the stage's own, never in its place" % [caches.boards.size(), screens_name])
	# --- a plain one is searched and gives what it holds; a found weapon is his like a bought one
	face(game, (shed.stand as Vector3) + Vector3(0, 0.05, 0), 0.0)
	player.camera.look_at(preload("res://scripts/interaction_focus.gd").bounds(shed.node).get_center())
	var ask := hive.prompt()
	game.interact_blocked_until = 0
	game.interact()
	var searching: bool = str(shed.state) == "opening" and hive.prompt() == ""
	for k in range(4):
		caches._process(0.5)
	var not_yet: bool = str(shed.state) == "opening"
	for k in range(4):
		caches._process(0.5)
	var lies_ready: bool = str(shed.state) == "open" and hive.prompt().contains(str(Survivor.WEAPONS.revolver.label)) and not player.inventory.has("revolver")
	game.interact()
	var got: bool = player.inventory.has("revolver") and player.current_weapon == "revolver" and player.inventory.has("rifle") and str(shed.state) == "empty" and player.ammo == int(Survivor.WEAPONS.revolver.magazine) and player.reserve == player.reserve_cap("revolver")
	player.shot_cooldown = 0.0
	player.shoot()
	var fired: bool = player.ammo == int(Survivor.WEAPONS.revolver.magazine) - 1
	face(game, beside(game, "shop", map.points.supply_station, 1), 0.0)
	game.open_shop()
	hud._open_tab("sidearms")
	var carried := false
	for entry: Dictionary in hud.counter.entries:
		carried = carried or (str(entry.get("id", "")) == "revolver" and str(entry.get("tag", "")).begins_with("DABEI"))
	game.resume_run()
	# Fill the second issued primary slot so this cache exercises a replacement.
	player.unlock("ak")
	player.equip_weapon("revolver", true)
	var crate: Dictionary = sites[caches._index_of("depot_kiste")]
	face(game, (crate.stand as Vector3) + Vector3(0, 0.05, 0), 0.0)
	player.camera.look_at(preload("res://scripts/interaction_focus.gd").bounds(crate.node).get_center())
	game.interact()
	for k in range(8):
		caches._process(0.5)
	var swap_note: bool = hive.prompt().contains("bleibt hier")
	game.interact()
	var swapped: bool = player.inventory.has("shotgun") and not player.inventory.has("rifle") and str(crate.holds) == "rifle" and str(crate.state) == "open"
	game.interact()
	var back: bool = player.inventory.has("rifle") and not player.inventory.has("shotgun") and str(crate.holds) == "shotgun"
	expect(ask.contains("durchsuchen") and searching and not_yet and lies_ready and got and fired and carried and swap_note and swapped and back, "A plain cache is searched in a few seconds beside it and gives what it holds: the weapon is the survivor's like a bought one - loaded, in the hand, on the lockers' list -, and one he has no place for trades places with the one he carries")
	# --- a sealed one opens only while he stays, and they come for it
	_wipe_all(game)
	# (Nobody is on his way any more from the checks before: what was announced there and has
	# not come yet would count against the pack that answers the cache, now more, now less.)
	hive.entries.due.clear()
	var cage: Dictionary = sites[caches._index_of("depot")]
	face(game, (cage.stand as Vector3) + Vector3(0, 0.05, 0), 0.0)
	player.camera.look_at(preload("res://scripts/interaction_focus.gd").bounds(cage.node).get_center())
	var warns := hive.prompt()
	var tasks_before: int = game.stats.objectives
	caches.answered = 0
	var through: int = hive.entries.came
	hive.stage = "station"
	game.interact()
	for k in range(10):
		caches._process(0.5)
	var half := float(cage.left)
	var came: int = caches.answered
	var held: bool = str(cage.state) == "opening" and bool(cage.near) and is_equal_approx(half, HiveCaches.SEALED_SECONDS - 5.0) and " ".join(PackedStringArray(caches.summary())).contains("WIRD GEÖFFNET")
	# (Held down beside it - the Prowler's pin, a Leech - or on the ground: he has not left.)
	player.down = true
	player.clung_by = null
	for k in range(2):
		caches._process(0.5)
	player.down = false
	held = held and is_equal_approx(float(cage.left), half - 1.0)
	half = float(cage.left)
	# (Nine metres off, into the room. Along the wall it used to be: through the wall of the
	# depot and out of the map, from where the game puts him back on the landing ground.)
	face(game, (cage.stand as Vector3) + (cage.frame as Transform3D).basis.z * 9.0 + Vector3(0, 0.05, 0), 0.0)
	for k in range(10):
		caches._process(0.5)
	var stopped: bool = is_equal_approx(float(cage.left), half) and not bool(cage.near) and caches.answered == came and " ".join(PackedStringArray(caches.summary())).contains("UNTERBROCHEN") and not caches.markers().is_empty()
	# (Counted as they come through a way in, not by who of them still stands a moment
	# later: whoever of the squad is near shoots at them at once.)
	await wait(2.8)
	var standing := 0
	for node in get_tree().get_nodes_in_group("infected"):
		standing += 1 if not (node as Infected).dead else 0
	var bodies: int = maxi(standing, hive.entries.came - through)
	_wipe_all(game)
	face(game, (cage.stand as Vector3) + Vector3(0, 0.05, 0), 0.0)
	player.camera.look_at(preload("res://scripts/interaction_focus.gd").bounds(cage.node).get_center())
	cage.answer = 999.0
	for k in range(41):
		caches._process(0.5)
	var open: bool = str(cage.state) == "open" and game.stats.objectives == tasks_before + 1 and hive.prompt().contains("nehmen")
	game.interact()
	var heavy: bool = player.inventory.has("mg") and player.current_weapon == "mg" and str(cage.state) == "empty"
	expect(warns.contains(str(int(HiveCaches.SEALED_SECONDS))) and held and came >= 2 and bodies >= 2 and stopped and open and heavy, "A sealed cache takes %d seconds beside it: it goes on only while the survivor stays near (held down or on the ground as well), stands still when he walks off and goes on when he is back - and for as long as it lasts packs come for it, in a stage in which nobody comes by himself as well (%d in five seconds, %d through the ways in, %d of them standing)" % [int(HiveCaches.SEALED_SECONDS), came, bodies, standing])
	# Strikers and Chargers are thinned wherever this mission dices a kind, and in the farm's rounds.
	var thin := {"striker": 0, "charger": 0, "ripper": 0}
	for thinned: String in thin:
		for k in range(4000):
			thin[thinned] += 1 if HiveDirector.pick([thinned]) == thinned else 0
	var farm := {"striker": 0, "charger": 0}
	for roster: Dictionary in game.ROUNDS:
		for thinned: String in farm:
			farm[thinned] += int(roster.get(thinned, 0))
	expect(absf(int(thin.striker) / 4000.0 - float(HiveDirector.THIN.striker)) < 0.05 and absf(int(thin.charger) / 4000.0 - float(HiveDirector.THIN.charger)) < 0.04 and int(thin.ripper) == 4000 and float(HiveDirector.THIN.striker) < float(HiveDirector.THIN.charger) and int(farm.striker) < int(farm.charger), "Strikers come less often than the dice choose them, Chargers a little less (%d and %d of 4000; %d and %d in the farm's ten rounds)" % [int(thin.striker), int(thin.charger), int(farm.striker), int(farm.charger)])
	_wipe_all(game)
	# --- a checkpoint keeps what was found before it, and nothing that was found after it
	var night_was := caches.night
	hive._checkpoint("descent", 0)
	var later: Dictionary = sites[caches._index_of("scanner")]
	face(game, (later.stand as Vector3) + Vector3(0, 0.05, 0), 0.0)
	player.camera.look_at(preload("res://scripts/interaction_focus.gd").bounds(later.node).get_center())
	game.interact()
	for k in range(8):
		caches._process(0.5)
	game.interact()
	var found_after: bool = player.inventory.has("mp7") and str(later.state) == "open"
	game.retry_checkpoint()
	await frames(3)
	hive.set_process(false)
	hive.prowl.set_process(false)
	_wipe_all(game)
	sites = map.caches
	var kept_ok: bool = hive.checkpoint == "descent" and caches.night == night_was and player.inventory.has("mg") and player.inventory.has("revolver") and player.inventory.has("rifle") and not player.inventory.has("mp7") and not player.inventory.has("ak")
	var places_ok: bool = str(sites[caches._index_of("depot")].state) == "empty" and str(sites[caches._index_of("werkstatt")].state) == "empty" and str(sites[caches._index_of("scanner")].state) == "shut" and str(sites[caches._index_of("scanner")].holds) == "mp7" and bool(sites[caches._index_of("depot")].known)
	game.return_to_menu()
	await frames(2)
	game.start_run()
	await frames(3)
	hive.set_process(false)
	var fresh: bool = hive.checkpoint == "landing" and caches.kept.is_empty() and player.inventory.size() == 2 and player.inventory.has("rifle") and player.inventory.has("pistol") and caches.night != night_was
	expect(found_after and kept_ok and places_ok and fresh, "A defeat taken up again at a checkpoint is the same night: the caches opened before that checkpoint stay open and the weapons found by then are in the survivor's hands again, what was found after it lies in its cache again - and a new night is dealt anew")
	# --- rare weapons: how often, what they have of their own, and that they stay rare
	await _hive_rare(game)
	# --- none of them stands on the main way, and each can be walked to
	for id in map.areas:
		map.unlock(str(id), true)
	for door in map.doors:
		map._shut_door(door, false, true)
	map.route_cache.clear()
	var way: Array[Vector3] = []
	var stops: Array = ["landing_out"]
	for id: String in HiveDirector.ORDER:
		var stop := str(HiveDirector.STAGES[id][2])
		if stop != "" and map.points.has(stop):
			stops.append(stop)
	for k in range(stops.size() - 1):
		for point in map.path_between(map.points[stops[k]], map.points[stops[k + 1]]):
			way.append(point)
	var nearest := INF
	var nearest_id := ""
	var cut_off := ""
	var in_way_rooms := 0
	var way_rooms := {}
	for point in way:
		var room := map.room_at(point + Vector3(0, 0.3, 0))
		if not room.is_empty():
			way_rooms[str(room.id)] = true
	for site in sites:
		var stand: Vector3 = site.stand
		for point in way:
			if absf(point.y - stand.y) < 2.0 and Vector2(point.x - stand.x, point.z - stand.z).length() < nearest:
				nearest = Vector2(point.x - stand.x, point.z - stand.z).length()
				nearest_id = str(site.id)
		in_way_rooms += 1 if way_rooms.has(str(site.room)) else 0
		var from: Vector3 = map.points.terminal if int(site.level) >= map.deep else (map.points.platform if int(site.level) == map.under else map.points.hall)
		if map.path_between(from, stand).is_empty():
			cut_off += str(site.id) + " "
	expect(way.size() > 400 and nearest >= 5.0 and in_way_rooms <= 1 and cut_off == "", "No cache stands on the main way - the nearest (%s) is %.1f m beside it, at the dead end of a gallery; no other is in a room the way leads through - and every one can be walked to%s" % [nearest_id, nearest, "" if cut_off == "" else " (not: %s)" % cut_off])
	# --- the workbenches and equipment stations between the supply points
	await _hive_stations(game, way)
	_hive_wish(game, map.caches)
	hive.prowl.set_process(true)
	hive.set_process(true)

## The workbenches and the equipment stations between the supply points of the second
## mission (HiveStations): their models, where they stand, what each opens and what it
## does not. `way` is the main way of the mission, point by point; every area is open.
func _hive_stations(game: Node3D, way: Array[Vector3]) -> void:
	var player: Survivor = game.player
	var hive: HiveDirector = game.hive
	var hud: SurvivalHUD = game.hud
	var map := game.cabin as HiveMap
	hive.set_process(false)
	hive.prowl.set_process(false)
	_wipe_all(game)
	# --- the four models: one mesh with one surface each, lit, with what glows, man-high
	var looks_ok := true
	var heaviest := 0
	for look: String in HiveStations.LOOKS:
		var file: String = map._model_path(str(HiveStations.LOOKS[look].model))
		var meshes := 0
		var surfaces := 0
		var triangles := 0
		var lit := false
		if ResourceLoader.exists(file):
			var probe: Node = (load(file) as PackedScene).instantiate()
			for node in probe.find_children("*", "MeshInstance3D", true, false):
				var mesh := (node as MeshInstance3D).mesh as ArrayMesh
				meshes += 1
				surfaces += mesh.get_surface_count()
				for surface in range(mesh.get_surface_count()):
					triangles += mesh.surface_get_array_index_len(surface) / 3
					var material := mesh.surface_get_material(surface) as BaseMaterial3D
					lit = lit or (material != null and material.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and material.albedo_texture != null and material.emission_enabled and material.emission_texture != null)
			probe.free()
		var size: Vector3 = HiveStations.size_of(map, look) if meshes > 0 else Vector3.ZERO
		heaviest = maxi(heaviest, triangles)
		looks_ok = looks_ok and meshes == 1 and surfaces == 1 and lit and triangles > 8000 and triangles < 30000 and size.y > 2.05 and size.y < 2.45 and size.x > 1.5 and size.x < 2.9 and size.z > 0.5 and size.z < 1.2
	expect(looks_ok and HiveStations.LOOKS.size() == 4, "The four station models load - two workbenches, two equipment stations -, each one mesh with one lit surface whose lamps and displays glow, a little over man-high and at most %d triangles" % heaviest)
	# --- where they stand: at three places between the supply points, each walked to, with
	# free ground before it, and none where something of the mission or a cache is used
	var posts: Array = HiveStations.outposts(map)
	var places := {}
	var benches := 0
	var counters := 0
	var cut_off := ""
	var cramped := ""
	var crowded := ""
	var deaf := ""
	var beside_way := 0
	var furthest := 0.0
	for station: Dictionary in posts:
		var stand: Vector3 = station.stand
		var facing: Vector3 = station.facing
		var level: int = map.level_of(stand + Vector3(0, 0.3, 0))
		var title := "%s/%s " % [station.site, station.look]
		places[str(station.room)] = true
		benches += 1 if str(station.kind) == "upgrade" else 0
		counters += 1 if str(station.kind) == "gear" else 0
		var steps := map.path_between(map.points.platform if level == map.under else map.points.terminal, stand)
		if steps.size() < 2 or steps[steps.size() - 1].distance_to(stand) > 0.9:
			cut_off += title
		# (A lane of two and a half metres before it: the squad and the Prowler pass. The
		# first cell before a thing belongs to it on the grid.)
		var grid: AStarGrid2D = map.navigation[level]
		for k in range(2, 8):
			var spot: Vector3 = (station.pos as Vector3) + facing * (k * 0.5)
			var cell := Vector2i(roundi(spot.x / CabinMap.CELL), roundi(spot.z / CabinMap.CELL))
			if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
				cramped += title
				break
		for site in map.caches:
			if (site.stand as Vector3).distance_to(stand) < 3.0:
				crowded += title
		if not HiveStations.wall_free(map, station):
			crowded += title
		for name: String in ["keypad", "booth", "control", "security", "generator"]:
			if (map.points[name] as Vector3).distance_to(station.pos) < 4.7:
				crowded += title
		face(game, stand + Vector3(0, 0.05, 0), 0.0)
		if game.closest_station().get("pos", Vector3.INF) != station.pos or hive.prompt() != "":
			deaf += title
		var gap := INF
		for point in way:
			if absf(point.y - stand.y) < 2.0:
				gap = minf(gap, Vector2(point.x - stand.x, point.z - stand.z).length())
		beside_way += 1 if gap < 8.0 else 0
		furthest = maxf(furthest, gap)
	var shops := 0
	var supply_looks: Array[String] = []
	for station in map.stations:
		# (v0.90: the stops of the simulation hall come on top, see TokyoHall.TK_STOPS.)
		if bool(station.get("tokyo", false)):
			continue
		shops += 1 if str(station.kind) == "shop" else 0
		if str(station.kind) == "upgrade" and not station.get("outpost", false):
			supply_looks.append(str(station.get("look", "")))
	expect(posts.size() == 6 and benches == 3 and counters == 3 and places.size() == 3 and cut_off == "" and cramped == "" and crowded == "" and deaf == "" and beside_way >= 4 and furthest < 30.0 and shops == 4 and " ".join(PackedStringArray(supply_looks)) == "bay bench bay bench", "Between the four supply points stand three workbenches and three equipment stations at three places (%s): each can be walked to and answers there, stands before plain wall - no door, no window, no terminal behind it - with a lane of two and a half metres before it, clear of the caches and of what the mission has used; %d of the six within eight metres of the main way, none more than %.0f m off; the workbench of each supply point is one of the two upgrade models in turn%s" % [", ".join(PackedStringArray(places.keys())), beside_way, furthest, "" if cut_off + cramped + crowded + deaf == "" else " (cut off: %s; cramped: %s; crowded: %s; deaf: %s)" % [cut_off, cramped, crowded, deaf]])
	# --- they come at a distance: no two workbenches and no two counters that sell stand
	# nearer to each other than HiveStations.MIN_APART on foot (a workbench and a counter
	# side by side are one stop), and before every place that is held there is one of each
	var functions := {"workbench": [], "counter": []}
	for station in map.stations:
		# (v0.90: the stops of the simulation hall come on top, see TokyoHall.TK_STOPS.)
		if bool(station.get("tokyo", false)):
			continue
		var kind := str(station.kind)
		if kind not in ["upgrade", "gear", "shop"]:
			continue
		var before_it: Vector3 = station.get("stand", Vector3.INF)
		if before_it == Vector3.INF:
			before_it = (station.view.position as Vector3) - Vector3(0, 1.55, 0)
		(functions["workbench" if kind == "upgrade" else "counter"] as Array).append(before_it)
	var closest := INF
	var closest_of := ""
	var doubled := 0
	for function: String in functions:
		var spots: Array = functions[function]
		for a in range(spots.size()):
			for b in range(a + 1, spots.size()):
				# (Between the station and the terminal lies the train: no way on foot.)
				var steps := map.path_between(spots[a], spots[b])
				if steps.is_empty():
					continue
				var gap := (spots[a] as Vector3).distance_to(steps[0])
				for k in range(1, steps.size()):
					gap += steps[k].distance_to(steps[k - 1])
				doubled += 1 if gap < HiveStations.MIN_APART else 0
				if gap < closest:
					closest = gap
					closest_of = function
	var unready := ""
	var longest := 0.0
	for fight: String in ["platform", "cafeteria", "hall_end"]:
		for function: String in functions:
			var nearest_stop := INF
			for spot: Vector3 in functions[function]:
				var steps := map.path_between(spot, map.points[fight])
				if steps.is_empty():
					continue
				var gap := spot.distance_to(steps[0])
				for k in range(1, steps.size()):
					gap += steps[k].distance_to(steps[k - 1])
				nearest_stop = minf(nearest_stop, gap)
			longest = maxf(longest, nearest_stop)
			if nearest_stop > HiveStations.BEFORE_FIGHT:
				unready += "%s/%s " % [fight, function]
	expect((functions.workbench as Array).size() == 7 and (functions.counter as Array).size() == 7 and doubled == 0 and closest >= HiveStations.MIN_APART and unready == "" and longest <= HiveStations.BEFORE_FIGHT, "The stops come at a distance: seven workbenches and seven counters that sell on the whole way, no two of a kind nearer to each other than %d m on foot (the nearest two: %s, %.0f m), and before each place that is held - the platform, the canteen, the hall of towers - one of each within %d m (the furthest: %.0f m)%s" % [int(HiveStations.MIN_APART), closest_of, closest, int(HiveStations.BEFORE_FIGHT), longest, "" if unready == "" else " (none before: %s)" % unready])
	# --- a workbench between the supply points is a workbench: the same screen, the same
	# prices, the gold line of a rare weapon - and nothing else is sold there
	var bench: Dictionary = {}
	var rack: Dictionary = {}
	var cabinet: Dictionary = {}
	for station: Dictionary in posts:
		if str(station.kind) == "upgrade" and bench.is_empty():
			bench = station
		if str(station.look) == "rack" and rack.is_empty():
			rack = station
		if str(station.look) == "cabinet" and cabinet.is_empty():
			cabinet = station
	game.credits = 5000
	game.wave = 9
	hud.shop_tab = "weapons"
	if not player.inventory.has("g36"):
		player.unlock("g36")
		hive.caches.make_rare("g36", {"damage": 0.12})
	player.equip_weapon("g36", true)
	face(game, (bench.stand as Vector3) + Vector3(0, 0.05, 0), 0.0)
	var bench_prompt: String = game.interaction_prompt()
	game.interact()
	var bench_open: bool = game.state == "bench" and hud.current_menu == "bench" and get_tree().paused and not game.shop_camera.current
	hud.counter.pick("bench", "g36")
	var gold := ""
	for node in hud.counter.detail.find_children("*", "Label", true, false):
		if (node as Label).text.contains("SELTEN"):
			gold = (node as Label).text
	var level_then: int = player.upgrade("g36", "mags")
	var cost: int = game.upgrade_price("g36", "mags")
	var paid: bool = cost == game.price(int(Survivor.UPGRADES.mags.prices[level_then])) and game.buy_upgrade("mags", "g36") and game.credits == 5000 - cost and player.upgrade("g36", "mags") == level_then + 1
	var only_bench: bool = not game.buy_weapon("ak") and not game.buy_item("grenade") and not game.buy_part("g36", "silencer") and not game.gear_only()
	game.resume_run()
	expect(bench_prompt.begins_with("[E] Werkbank") and bench_open and gold == HiveCaches.rare_title("g36", player.inventory.g36.rare) and paid and only_bench and game.state == "playing" and not get_tree().paused, "A workbench between the supply points opens the workbench's screen and stops the fight like any other, shows a rare weapon's gold line (%s), sells a level at the price it has everywhere (%d) - and no weapon, no gear, no attachment" % [gold, cost])
	# --- an equipment station: owned weapons expose their attachment editors alongside
	# gear, consumables and squad supplies; no weapon is bought or sold there.
	var gear_ok := true
	var opened: Array[String] = []
	for station: Dictionary in [rack, cabinet]:
		game.credits = 5000
		player.items.grenade = 0
		face(game, (station.stand as Vector3) + Vector3(0, 0.05, 0), 0.0)
		var said: String = game.interaction_prompt()
		game.interact()
		opened.append(hud.shop_tab)
		var view: Dictionary = station.view
		var seen: bool = game.state == "shop" and hud.current_menu == "shop" and get_tree().paused and game.gear_only() and game.shop_camera.current and game.shop_camera.global_position.distance_to(view.position) < 0.01
		var chips: Array[String] = []
		for chip in hud.counter.tabs.get_children():
			chips.append((chip as Button).text)
		# Only carried weapons may appear, and no workbench or class tree.
		var strays := 0
		for tab in SurvivalHUD.SHOP_TABS:
			hud._open_tab(str(tab[0]))
			strays += 0 if hud.shop_tab in HiveStations.TABS and (hud.shop_tab == str(tab[0])) == (str(tab[0]) in HiveStations.TABS) else 1
			for entry: Dictionary in hud.counter.entries:
				strays += 1 if (str(entry.get("kind", "")) == "weapon" and not player.inventory.has(str(entry.id))) or str(entry.get("kind", "")) == "bench" or entry.has("trees") else 0
		hud.counter._show_carried("g36")
		strays += 0 if hud.shop_tab == "weapons" and str(hud.counter.picked.get("kind", "")) == "weapon" else 1
		var tree_then: String = game.skills.chosen
		var refused: bool = not game.buy_weapon("ak") and not player.inventory.has("ak") and player.inventory.size() >= 2 and not game.sell_weapon("g36") and player.inventory.has("g36") and not game.may_switch_tree() and not game.choose_tree("breacher" if tree_then != "breacher" else "hunter") and game.skills.chosen == tree_then and not game.buy_upgrade("mags", "g36")
		var before: int = game.credits
		var part: String = "silencer" if station == rack else "scope"
		# (Squad supplies only sell with a squad: without one, KEIN TEAM, see ShopScreen.)
		var sold: bool = game.buy_item("grenade") and int(player.items.grenade) == 1 and game.buy_item("mask") and (game.team.is_empty() or game.buy_item("squad_armor")) and game.buy_part("g36", part) and player.owns_part("g36", part)
		var spent: int = game.price(int(Survivor.GOODS.grenade.price)) + game.price(int(Survivor.GOODS.mask.prices[player.mask_level - 1])) + (0 if game.team.is_empty() else game.price(int(Survivor.GOODS.squad_armor.prices[int(game.squad_levels.squad_armor) - 1]))) + game.price(int(Survivor.ATTACHMENTS.g36[part].price))
		game.resume_run()
		gear_ok = gear_ok and said.begins_with("[E] Ausrüstung") and seen and " ".join(PackedStringArray(chips)) == "WAFFEN PISTOLEN SCHWER AUSRÜSTUNG VERBRAUCH TEAM" and strays == 0 and refused and sold and game.credits == before - spent and game.state == "playing" and hud.shop_tab == "weapons" and game.locker_tab == ""
	# (And a weapon locker is what it was.)
	face(game, beside(game, "shop", map.points.supply_station, 1), 0.0)
	game.open_shop()
	var locker: bool = not game.gear_only() and game.may_switch_tree() and hud.shop_tab == "weapons" and hud.counter.tabs.get_child_count() == SurvivalHUD.SHOP_TABS.size()
	game.resume_run()
	expect(gear_ok and " ".join(PackedStringArray(opened)) == "weapons gear" and locker, "Equipment stations expose attachment editors for carried weapons alongside gear, consumables and squad supplies at normal prices; they never buy or sell weapons, upgrade statistics or change classes, while weapon lockers retain the full shop")
	# --- on the map in the corner, and after a defeat taken up again
	face(game, (bench.stand as Vector3) + Vector3(0, 0.05, 0), 0.0)
	await frames(2)
	var shapes := {}
	for mark: Dictionary in hud.minimap.marks():
		if (mark.color as Color).is_equal_approx(Minimap.STATION) or (mark.color as Color).is_equal_approx(Color(Minimap.STATION, Minimap.ELSEWHERE)):
			shapes[str(mark.shape)] = int(shapes.get(str(mark.shape), 0)) + 1
	face(game, (map.points.supply_station as Vector3) + Vector3(0, 0.05, 0), 0.0)
	var at_supply := {}
	for mark: Dictionary in hud.minimap.marks():
		if (mark.color as Color).is_equal_approx(Minimap.STATION):
			at_supply[str(mark.shape)] = int(at_supply.get(str(mark.shape), 0)) + 1
	var count_then := map.stations.size()
	game.retry_checkpoint()
	await frames(3)
	hive.set_process(false)
	hive.prowl.set_process(false)
	_wipe_all(game)
	face(game, (bench.stand as Vector3) + Vector3(0, 0.05, 0), 0.0)
	var still: bool = map.stations.size() == count_then and HiveStations.outposts(map).size() == 6 and game.interaction_prompt().begins_with("[E] Werkbank") and is_instance_valid(bench.sign) and (bench.sign as Label3D).text == HiveStations.BENCH_WORD
	expect(int(shapes.get("box", 0)) >= 1 and int(at_supply.get("box", 0)) == 1 and int(at_supply.get("plus", 0)) == 1 and int(at_supply.get("dot", 0)) == 2 and still, "The map in the corner shows the stations of the second mission as far as it reaches - a workbench a hollow square, a counter that sells a cross, ammunition and first aid a dot - and a defeat taken up again leaves every station as it was")

## Rare weapons in the caches of the second mission (HiveCaches.rare_of): how often there
## is one, what makes it one, and that it stays one.
func _hive_rare(game: Node3D) -> void:
	var player: Survivor = game.player
	var hive: HiveDirector = game.hive
	var hud: SurvivalHUD = game.hud
	var map := game.cabin as HiveMap
	var caches: HiveCaches = hive.caches
	var sites: Array[Dictionary] = map.caches
	hive.set_process(false)
	hive.prowl.set_process(false)
	# --- how often: over six hundred nights dealt from fixed seeds
	var drawn := {"plain": 0, "sealed": 0}
	var rare_ones := {"plain": 0, "sealed": 0}
	var nights_without := 0
	var most := 0
	var faults := 0
	var with_parts := 0
	var with_both := 0
	var bare := 0
	var lines_seen := {}
	for night in range(1, 601):
		var dealt: Dictionary = HiveCaches.deal(night, sites)
		var rares: Dictionary = HiveCaches.deal_rare(night, sites, dealt)
		nights_without += 1 if rares.is_empty() else 0
		most = maxi(most, rares.size())
		for index: int in dealt:
			drawn["sealed" if bool(sites[index].sealed) else "plain"] += 1
		for index: int in rares:
			rare_ones["sealed" if bool(sites[index].sealed) else "plain"] += 1
			var weapon := str(dealt[index])
			var rare: Dictionary = rares[index]
			var parts: Array = rare.get("parts", [])
			var own := 0
			for line: String in HiveCaches.RARE_LINES:
				if rare.has(line):
					own += 1
					lines_seen[line] = true
					faults += 0 if (HiveCaches.RARE_FITS.get(weapon, ["damage"]) as Array).has(line) and is_equal_approx(float(rare[line]), float(HiveCaches.RARE_LINES[line][0])) else 1
			var slots := {}
			for part: String in parts:
				# Only a part that weapon takes, and one for a slot.
				if not Survivor.ATTACHMENTS.has(weapon) or not Survivor.ATTACHMENTS[weapon].has(part) or slots.has(str(Survivor.ATTACHMENTS[weapon][part].slot)):
					faults += 1
				else:
					slots[str(Survivor.ATTACHMENTS[weapon][part].slot)] = true
			faults += 0 if own <= 1 and (own == 1 or not parts.is_empty()) and not HiveCaches.sells(weapon) else 1
			with_parts += 1 if not parts.is_empty() else 0
			with_both += 1 if not parts.is_empty() and own == 1 else 0
			bare += 1 if not parts.is_empty() and own == 0 else 0
	var plain_share := float(rare_ones.plain) / maxf(1.0, drawn.plain)
	var sealed_share := float(rare_ones.sealed) / maxf(1.0, drawn.sealed)
	var a_night := float(int(rare_ones.plain) + int(rare_ones.sealed)) / 600.0
	var same_again: bool = HiveCaches.deal_rare(7, sites, HiveCaches.deal(7, sites)) == HiveCaches.deal_rare(7, sites, HiveCaches.deal(7, sites))
	expect(absf(plain_share - HiveCaches.RARE_PLAIN) < 0.03 and absf(sealed_share - HiveCaches.RARE_SEALED) < 0.04 and a_night > 1.0 and a_night < 2.8 and nights_without > 18 and nights_without < 150 and most <= 8 and faults == 0 and with_parts > 20 and with_both > 5 and bare > 5 and lines_seen.size() == HiveCaches.RARE_LINES.size() and same_again, "A found weapon is a rare one now and then: in %.1f %% of the plain caches and %.1f %% of the sealed ones over six hundred nights (%.1f a night, none in %d of them), each with one thing of its own that fits the weapon, attachments only on a weapon that takes them and one for a slot (%d with parts, %d of them with both), and a night is dealt the same again" % [plain_share * 100.0, sealed_share * 100.0, a_night, nights_without, with_parts, with_both])
	# --- a rare one arrives better than a plain one of its kind, and the workbench comes on top
	for id in map.areas:
		map.unlock(str(id), true)
	_wipe_all(game)
	player.unlock("g36")
	var plain_harm: float = player.damage_of("g36")
	var plain_shot: float = float(player.gun().damage)
	var plain_kick: float = float(player.gun().kick)
	var plain_worth: int = game.trade_in("g36")
	player.equip_weapon("rifle", true)
	player.drop_weapon("g36")
	player.unlock("revolver")
	var plain_reload: float = player.reload_of("revolver")
	player.equip_weapon("rifle", true)
	player.drop_weapon("revolver")
	caches.fill_all({"scanner": "g36", "werkstatt": "revolver", "depot_kiste": "m14", "buero": "mg"}, {"scanner": {"damage": 0.12, "parts": ["reddot"]}, "werkstatt": {"reload": 0.15}, "depot_kiste": {"mags": 0.2, "steady": 0.15}})
	var locker: Dictionary = sites[caches._index_of("scanner")]
	face(game, (locker.stand as Vector3) + Vector3(0, 0.05, 0), 0.0)
	player.camera.look_at(preload("res://scripts/interaction_focus.gd").bounds(locker.node).get_center())
	game.interact_blocked_until = 0
	game.interact()
	for k in range(8):
		caches._process(0.5)
	var offer := hive.prompt()
	var glints: bool = (locker.tag as Label3D).text.contains("SELTEN") and (locker.shine as OmniLight3D).light_color.is_equal_approx(HiveCaches.GOLD) and is_instance_valid(locker.get("glint")) and (locker.glint as CPUParticles3D).emitting
	game.interact()
	var record: Dictionary = player.inventory.get("g36", {})
	var better: bool = record.has("rare") and is_equal_approx(player.damage_of("g36"), plain_harm * 1.12) and is_equal_approx(float(player.gun().damage), plain_shot * 1.12) and is_equal_approx(float(player.gun().kick), plain_kick) and player.fitted("sight") == "reddot" and player.owns_part("g36", "reddot") and player.fitted("muzzle") == "" and float(player.gun().get("zoom", 0.0)) == 40.0 and player.weapon_label().begins_with("★") and player.ammo == player.magazine_size() and game.trade_in("g36") > plain_worth
	player.raise("g36", "damage")
	var on_top: bool = is_equal_approx(player.damage_of("g36"), plain_harm * 1.12 + float(Survivor.UPGRADES.damage.step)) and is_equal_approx(float(player.gun().damage), plain_shot * 1.12)
	# (What the lockers say of it, and that what they sell is never a rare one.)
	face(game, beside(game, "shop", map.points.supply_station, 1), 0.0)
	game.credits = 5000
	game.open_shop()
	hud._open_tab("weapons")
	hud.counter.pick("weapon", "g36")
	var said := ""
	for node in hud.counter.detail.find_children("*", "Label", true, false):
		said += (node as Label).text + " | "
	var shop_numbers: Dictionary = HiveCaches.rare_figures(ShopScreen.figures("g36"), record.get("rare", {}))
	var bought: bool = player.inventory.has("pistol") and not player.inventory.pistol.has("rare") and not game.sell_weapon("pistol")
	game.resume_run()
	var shed: Dictionary = sites[caches._index_of("werkstatt")]
	face(game, (shed.stand as Vector3) + Vector3(0, 0.05, 0), 0.0)
	player.camera.look_at(preload("res://scripts/interaction_focus.gd").bounds(shed.node).get_center())
	game.interact()
	for k in range(8):
		caches._process(0.5)
	game.interact()
	var no_parts: bool = player.inventory.has("revolver") and player.inventory.revolver.has("rare") and not player.inventory.revolver.has("fitted") and is_equal_approx(player.reload_of("revolver"), plain_reload - float(Survivor.WEAPONS.revolver.reload_time) * 0.15) and is_equal_approx(player.damage_of("revolver"), float(Survivor.WEAPONS.revolver.damage))
	var shown: bool = said.contains("SELTEN") and said.contains("12 % Schaden") and said.contains("Rotpunktvisier") and float(shop_numbers.harm) > float(ShopScreen.figures("g36").harm) and hud.counter.line_effect("g36", "damage").contains(ShopScreen._plain(plain_harm * 1.12 + float(Survivor.UPGRADES.damage.step)))
	expect(offer.contains("SELTEN") and offer.contains("12 % Schaden") and offer.contains("Rotpunktvisier") and glints and better and on_top and no_parts and bought and shown, "A rare weapon is seen as one in its cache and in what [E] offers, and arrives better than a plain one of its kind - a G36 that hits 12 % harder with a red dot fitted, a Magnum that reloads 15 % quicker and has no parts, as it takes none -, the workbench's levels come on top, the lockers show what it has and pay more for it, and what they sell is never rare")
	# --- it stays rare: laid down in a cache and taken back, and after a checkpoint
	var crate: Dictionary = sites[caches._index_of("depot_kiste")]
	player.equip_weapon("g36", true)
	face(game, (crate.stand as Vector3) + Vector3(0, 0.05, 0), 0.0)
	player.camera.look_at(preload("res://scripts/interaction_focus.gd").bounds(crate.node).get_center())
	game.interact()
	for k in range(8):
		caches._process(0.5)
	game.interact()
	var m14_mag: int = player.magazine_of("m14") if player.inventory.has("m14") else 0
	var laid_down: bool = player.inventory.has("m14") and not player.inventory.has("g36") and str(crate.holds) == "g36" and (crate.record as Dictionary).has("rare") and m14_mag == 24 and player.ammo == 24 and hive.prompt().contains("SELTEN")
	game.interact()
	var taken_back: bool = player.inventory.has("g36") and player.inventory.g36.has("rare") and is_equal_approx(player.damage_of("g36"), plain_harm * 1.12 + float(Survivor.UPGRADES.damage.step)) and player.fitted("sight") == "reddot" and str(crate.holds) == "m14" and float((crate.record as Dictionary).get("rare", {}).get("mags", 0.0)) == 0.2
	player.inventory.g36.reserve = 0
	player.reserve = player.max_reserve()
	var refilled: bool = player.inventory.g36.has("rare") and player.reserve == player.reserve_cap("g36")
	hive._checkpoint("descent", 0)
	game.retry_checkpoint()
	await frames(3)
	hive.set_process(false)
	hive.prowl.set_process(false)
	_wipe_all(game)
	sites = map.caches
	crate = sites[caches._index_of("depot_kiste")]
	var after: bool = hive.checkpoint == "descent" and player.inventory.has("g36") and player.inventory.g36.has("rare") and is_equal_approx(player.damage_of("g36"), plain_harm * 1.12) and player.owns_part("g36", "reddot") and str((player.inventory.g36.get("fitted", {}) as Dictionary).get("sight", "")) == "reddot" and player.inventory.has("revolver") and is_equal_approx(player.reload_of("revolver"), plain_reload - float(Survivor.WEAPONS.revolver.reload_time) * 0.15) and str(crate.holds) == "m14" and (crate.record as Dictionary).has("rare")
	expect(laid_down and taken_back and refilled and after, "A rare weapon stays rare for the night: laid down in a cache for another and taken back it is what it was, with its level and its sight; its ammunition is bought like any other's; and after a defeat taken up again at a checkpoint the ones found before it are rare again, with the parts they came with, and the one left in a cache lies there as it was")

## The bot of --bot-check on the map of the second mission (--bot-mode=villa): it follows
## the marker along the map's paths, shoots what it sees, uses what the mission wants
## used, and reports how long every stage took, where it could not go on and what the
## path finding cost.
func _hive_bot(game: Node3D, limit: float) -> void:
	var hive: HiveDirector = game.hive
	var map := game.cabin as HiveMap
	var player: Survivor = game.player
	var last_stage := hive.stage
	var stage_began := 0.0
	var stages: Array[String] = []
	var heals := 0
	var route := PackedVector3Array()
	var route_at := 0
	var repath := 0.0
	var waited := 0.0
	var lost: Array[String] = []
	var seen := {}
	var counted := {}
	var next_report := 20.0
	var most_alive := 0
	var next_grenade := 0.0
	var side_goal := Vector3.INF
	var side_wait := 0.0
	var fight_time := 0.0
	# (The heavy blows it took: what a defeat was lost by.)
	var blows: Array[String] = []
	var health_seen: float = player.health
	var near_seen := "-"
	# (A physics step lasts longer in game time while the bot runs faster than real time.)
	var step := Engine.time_scale / float(Engine.physics_ticks_per_second)
	while game.state == "playing" and game.elapsed < limit:
		await get_tree().physics_frame
		if health_seen - player.health >= 50.0:
			blows.append("%s t=%d %d-%d %s squad_down=%d" % [hive.stage, int(game.elapsed), int(health_seen), int(health_seen - player.health), near_seen, game.team.filter(func(mate: Teammate) -> bool: return mate.down).size()])
		if hive.stage != last_stage:
			stages.append("%s:%ds" % [last_stage, int(game.elapsed - stage_began)])
			print("BOT_STAGE %s after %ds at t=%d kills=%d alive=%d heals=%d" % [last_stage, int(game.elapsed - stage_began), int(game.elapsed), game.kills, game.alive_count, heals])
			last_stage = hive.stage
			stage_began = game.elapsed
			waited = 0.0
			repath = 0.0
		if player.health < BOT_FLOOR:
			player.health = 100
			heals += 1
		if player.reserve == 0:
			player.reserve = player.max_reserve()
		health_seen = player.health
		most_alive = maxi(most_alive, game.alive_count)
		# --- shoot the nearest enemy in sight
		var best: Infected = null
		var best_distance := 2000.0
		var nearest_any: Infected = null
		var nearest_gap := INF
		for node in get_tree().get_nodes_in_group("infected"):
			var enemy := node as Infected
			if enemy.dead:
				continue
			var id := enemy.get_instance_id()
			if not counted.has(id):
				counted[id] = true
				seen[enemy.kind] = int(seen.get(enemy.kind, 0)) + 1
			var distance := enemy.global_position.distance_to(player.global_position)
			if distance < nearest_gap:
				nearest_gap = distance
				nearest_any = enemy
			var aim: Vector3 = enemy.global_position + Vector3(0, float(enemy.spec.height) * 0.62, 0)
			var query := PhysicsRayQueryParameters3D.create(player.camera.global_position, aim, 1)
			# Behind a shield that faces the bot: anybody else comes first.
			var rank := distance + (1000.0 if enemy.blocks(enemy.global_position - player.global_position) else 0.0)
			if distance < 45.0 and rank < best_distance and get_viewport().world_3d.direct_space_state.intersect_ray(query).is_empty():
				best = enemy
				best_distance = rank
		if best != null:
			var to: Vector3 = best.global_position + Vector3(0, float(best.spec.height) * 0.62, 0) - player.camera.global_position
			player.rotation.y = atan2(-to.x, -to.z)
			player.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
			if best_distance < 1000.0:
				player.shoot()
			elif game.elapsed >= next_grenade:
				# Only he is left in sight: a grenade goes round his shield.
				next_grenade = game.elapsed + 3.0
				player.items.grenade = 1
				player.throw_cooldown = 0.0
				player.throw("grenade")
			best_distance = fmod(best_distance, 1000.0)
		near_seen = ("%s %.0fm" % [nearest_any.kind, nearest_gap]) if nearest_any != null else "-"
		# --- use what is to be used: what the stage wants used, and a plain weapon cache
		# the bot stands before (a sealed one it leaves alone)
		if hive.use_at != Vector3.INF and player.global_position.distance_to(hive.use_at) < 2.6:
			# (Since v0.68 [E] acts on what is aimed at: the bot looks at it first.)
			_aim_hive(game)
			game.interact()
		elif _task_near(hive, player.global_position):
			# (v0.95) A switch or a thing of an area's objective: [E] is only offered once it is
			# aimed at, so the bot looks at it first, as above.
			_aim_hive(game)
			game.interact()
		elif hive._fuse_near(player.global_position) >= 0 or hive._can_near(player.global_position, "host") >= 0 or hive._tank_near(player.global_position, "host"):
			# (The station's fuses and fuel: [E] where they are, as a player does.)
			game.interact()
		else:
			hive.caches.bot_use()
		# --- where to: the marker; guards that hide are looked for
		var goal := Vector3.INF
		var marks: Array = hive.markers()
		if not marks.is_empty():
			goal = (marks[0].pos as Vector3) - Vector3(0, 1.4, 0)
		if hive.stage == "station" and hive._guards_left() > 0 and best == null:
			for guard in hive.guards:
				if is_instance_valid(guard) and not (guard as Infected).dead:
					goal = (guard as Infected).global_position
					break
		# (A plain weapon cache near its way comes first: it turns off to it.)
		side_wait -= step
		if side_wait <= 0.0:
			side_wait = 1.0
			side_goal = hive.caches.bot_goal(player.global_position)
		if side_goal != Vector3.INF and goal != Vector3.INF:
			goal = side_goal
		# Standing and shooting while somebody is close; otherwise on towards the goal.
		var fighting := best != null and best_distance < 9.0
		# (v0.94) Where they keep coming as fast as it shoots - the villa's side rooms on a night
		# its hall door is barricaded - it stood and shot for ever: after a while of standing it
		# walks on shooting, as a player would.
		fight_time = fight_time + step if fighting else maxf(0.0, fight_time - step * 2.0)
		if fight_time > 12.0:
			fighting = false
			if fight_time > 16.0:
				fight_time = 0.0
		if goal != Vector3.INF and not fighting and hive.intro_left <= 0.0:
			repath -= step
			if repath <= 0.0:
				repath = 0.8
				route = map.path_between(player.global_position, goal)
				route_at = 0
			var here := player.global_position
			var budget := 5.2 * step
			while budget > 0.0 and route_at < route.size():
				var to_point := route[route_at] + Vector3(0, 0.05, 0) - here
				var gap := to_point.length()
				if gap <= budget:
					here = route[route_at] + Vector3(0, 0.05, 0)
					route_at += 1
					budget -= gap
				else:
					here += to_point / gap * budget
					budget = 0.0
			# The Prowler's pool: he does not walk into it, and out of it if it lies where he stands.
			here = ProwlerPool.step_out(here, player.global_position, 5.2 * step)
			if best == null and here.distance_to(player.global_position) > 0.001:
				var ahead := here - player.global_position
				player.rotation.y = atan2(-ahead.x, -ahead.z)
			player.global_position = here
			player.velocity = Vector3.ZERO
			# No way to a goal that is not reached yet: something is wrong with the map.
			if route.is_empty() and player.global_position.distance_to(goal) > 3.0:
				waited += step
				if waited > 12.0 and lost.size() < 12:
					waited = 0.0
					lost.append("%s: no way from %s to %s" % [hive.stage, str(player.global_position.snapped(Vector3.ONE * 0.1)), str(goal.snapped(Vector3.ONE * 0.1))])
		if game.elapsed >= next_report:
			next_report += 20.0
			print("BOT t=%04d stage=%s alive=%d kills=%d hp=%d heals=%d at=%s progress=%.2f nearest=%s" % [int(game.elapsed), hive.stage, game.alive_count, game.kills, int(player.health), heals, str(player.global_position.snapped(Vector3.ONE * 0.1)), hive.progress, ("%s %.0fm" % [nearest_any.kind, nearest_gap]) if nearest_any != null else "-"])
	stages.append("%s:%ds" % [last_stage, int(game.elapsed - stage_began)])
	var squad_kills := 0
	for mate in game.team:
		squad_kills += mate.kills
	print("BOT_SQUAD downs=%d revives=%d throws=%d heal_fields=%d arms=%d" % [game.squad_downs, int(game.stats.revives), game.squad_throws, game.squad_treats, game.squad_arms])
	print("BOT_RESULT state=%s stage=%s t=%d kills=%d squad_kills=%d score=%d heals=%d most_alive=%d seen=%s lost=%d paths=%d path_ms_each=%.3f" % [game.state, hive.stage, int(game.elapsed), game.kills, squad_kills, game.score, heals, most_alive, str(seen), lost.size(), map.path_calls, (map.path_usec / 1000.0) / maxf(1.0, float(map.path_calls))])
	print("BOT_STAGES ", " ".join(PackedStringArray(stages)))
	var carried: Array[String] = []
	for id: String in Survivor.ORDER:
		if player.inventory.has(id):
			carried.append(id)
	print("BOT_CACHES opened=%d carries=%s" % [hive.caches.opened, ",".join(PackedStringArray(carried))])
	var wish_at := "-"
	for site: Dictionary in hive.caches.sites:
		if hive.caches.wish != "" and str(site.holds) == hive.caches.wish or (site.has("held") and str(site.get("held", "")) == hive.caches.wish and hive.caches.wish != ""):
			wish_at = "%s depth=%d sealed=%s state=%s" % [str(site.id), int(site.depth), str(site.sealed), str(site.state)]
	print("BOT_WISH wish=%s lies=%s carried=%s" % [hive.caches.wish if hive.caches.wish != "" else "-", wish_at, str(player.inventory.has(hive.caches.wish))])
	var company: Array[String] = []
	for mate in game.team:
		company.append("%s:%d%s@%dm" % [mate.look, mate.kills, " down" if mate.down else "", int(mate.global_position.distance_to(player.global_position))])
	company.append("survivor%s" % (" down" if player.down else ""))
	if is_instance_valid(hive.nadja) and not hive.nadja_gone:
		company.append("nadja%s" % (" down %ds" % int(hive.nadja_down) if hive.nadja.down else ""))
	print("BOT_COMPANY ", " ".join(PackedStringArray(company)))
	print("BOT_BLOWS %d of fifty and more at once; the last: %s" % [blows.size(), "  |  ".join(PackedStringArray(blows.slice(maxi(0, blows.size() - 5))))])
	for entry in lost:
		print("BOT_LOST ", entry)
	game.sounds.stop_all()
	Engine.time_scale = 1.0
	await wait(0.2)
	get_tree().call_deferred("quit", 0)

# ---------------------------------------------------------------- the Crusher's toughness

## What one pull of the trigger (one blow, one shell, one item) brings to a Crusher, measured
## with the game's own code: the real shot, its pellets, factors and abilities, against a
## Crusher that stands still - as it arrives, before the Crusher's own rules (its shell,
## its bulk) take their share. Keys: body, head (aimed at the open head), guard (at the head
## behind its arm), and the same behind its shell (shut_body, shut_head, shut_guard).
func _crusher_pull(game: Node3D, giant: Infected, id: String) -> Dictionary:
	var player: Survivor = game.player
	var data: Dictionary = Survivor.WEAPONS.get(id, {})
	var gap := 12.0
	if id in ["shotgun", "autoshotgun"]:
		gap = 5.0
	elif id == "flamer":
		gap = 4.0
	elif id == "melee":
		gap = 1.6
	elif id in ["sniper", "svd", "fifty", "nitro", "m14"]:
		gap = 20.0
	elif id in ["mg", "mg2", "minigun"]:
		gap = 15.0
	giant.global_position = Vector3(0, 0.05, 22.0 + gap)
	giant.head_box.global_position = giant.model.skull_position()
	# (The physics world learns of the move with its next step.)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var found := {}
	for shut in [false, true]:
		for aim in ["body", "head", "guard"]:
			if id in ["launcher", "grenade", "claymore", "molotov", "melee", "flamer"] and aim != "body":
				found[("shut_" if shut else "") + aim] = found[("shut_" if shut else "") + "body"]
				continue
			var sum := 0.0
			var tries := 8 if int(data.get("pellets", 1)) > 1 or aim != "body" else 4
			for i in range(tries):
				giant.health = giant.max_health
				giant.shell = "on" if shut else ""
				giant.guard = aim == "guard"
				giant.model.guard = 1.0 if aim == "guard" else 0.0
				giant.head_hits = 0
				giant.burn_left = 0.0
				giant.set("bulk", -1e9)
				player.loading_shells = false
				var target: Vector3 = giant.head_box.global_position if aim != "body" else giant.global_position + Vector3(0, 1.25, 0)
				player.camera.look_at(target)
				player.shot_cooldown = 0.0
				player.reload_left = 0.0
				player.trigger_held = false
				player.spin = 1.0
				player.ammo = 50
				match id:
					"melee":
						player.melee_cooldown = 0.0
						player.melee()
					"launcher":
						game.blast(giant.global_position + Vector3(0, 0.9, 0) - Vector3(0, 0, 0.6), Throwable.BLAST[0], 0.0, float(Throwable.BLAST[2]) * (1.0 + Survivor.UPGRADE_SHARE * player.weapon_level + game.skills.value("damage_heavy")))
					"grenade":
						game.blast(giant.global_position + Vector3(0, 0.15, -1.0), Throwable.BLAST[0], 0.0, float(Throwable.BLAST[2]))
					"claymore":
						game.blast(giant.global_position + Vector3(0, 0.45, -1.3), Claymore.BLAST[0], 0.0, float(Claymore.BLAST[2]))
					_:
						player.shoot()
				sum += giant.max_health - giant.health
			# (Behind the shell only its share arrived: what was fired at it is that much more.)
			found[("shut_" if shut else "") + aim] = sum / tries / (Infected.SHELL_SHARE if shut else 1.0)
	giant.shell = ""
	giant.guard = false
	giant.model.guard = 0.0
	giant.burn_left = 0.0
	giant.health = giant.max_health
	return found

## Seconds a fight takes against a Crusher of `health`, firing without a break at the
## weapon's own pace (its magazine, its reload), the Crusher's shell and guard by their
## own clocks; `pull` from _crusher_pull. Averaged over `runs` fights.
func _crusher_fight(game: Node3D, giant: Infected, id: String, pull: Dictionary, head: bool, health: float, runs: int = 3) -> float:
	var player: Survivor = game.player
	var data: Dictionary = player.gun() if Survivor.WEAPONS.has(id) else {}
	var interval: float = Survivor.MELEE_GAP if id == "melee" else float(data.get("interval", 1.0))
	var magazine: int = player.magazine_of(id) if Survivor.WEAPONS.has(id) else 1000
	var reload: float = player.reload_of(id) if Survivor.WEAPONS.has(id) else 0.0
	if data.has("shells") or data.has("drum"):
		reload = reload * magazine + 0.25
	var total := 0.0
	var dt := 0.02
	for run in range(runs):
		giant.max_health = health
		giant.health = health
		if giant.get("toughened") != null:
			giant.toughened = float(game.rules.get("brood", 1.0)) / float(Profile.DIFFICULTIES.normal.get("brood", 1.0))
		giant.shell = ""
		giant.shell_armed = false
		giant.shell_left = 0.0
		giant.guard = false
		giant.guard_left = 0.0
		giant.guard_rest = 0.0
		giant.guard_idle = randf_range(Infected.GUARD_IDLE.x, Infected.GUARD_IDLE.y) * 0.6
		giant.head_hits = 0
		giant.head_hits_left = 0.0
		giant.burn_left = 0.0
		giant.model.guard = 0.0
		var t := 0.0
		giant.enraged = true
		var ammo := magazine
		var next := float(data.get("spin", 0.0))
		var loading := 0.0
		giant.set("bulk", 0.0)
		while giant.health > 40.0 and t < 400.0:
			t += dt
			giant._harden(dt)
			giant._ward(dt)
			if giant.has_method("breathe"):
				giant.call("breathe", dt)
			giant.model.guard = 1.0 if giant.guard else 0.0
			if id == "flamer":
				if giant.health < 40.0:
					break
				giant._burn(dt)
			next -= dt
			if loading > 0.0:
				loading -= dt
				if loading <= 0.0:
					ammo = magazine
				continue
			if next > 0.0:
				continue
			var shut := giant.hardened()
			var open_head := head and not giant.guarding()
			var key := ("shut_" if shut else "") + ("head" if open_head else ("guard" if head else "body"))
			# (The last pull ends it; the Crusher is not let die, which would leave a cloud.)
			var lands: float = float(pull[key]) * (Infected.SHELL_SHARE if shut else 1.0)
			if giant.get("bulk") != null:
				var base: float = giant.max_health / float(giant.toughened)
				var room := maxf(0.0, base * float(giant.BULK_RATE) * giant.BULK_TIME - float(giant.bulk))
				lands = minf(minf(lands, room) + maxf(0.0, lands - room) * giant.BULK_SHARE, base * giant.BULK_HIT)
			if giant.health - lands <= 0.0:
				break
			giant.receive_hit(float(pull[key]), Vector3.BACK, open_head)
			if id == "flamer":
				giant.ignite(2.5)
			next = interval
			ammo -= 1
			if ammo <= 0:
				loading = reload
		total += t
	giant.burn_left = 0.0
	return total / runs

## Puts a weapon into the survivor's hands as it comes (`best` false) or as good as the
## game lets it get: the workbench's every level, a rare one's damage and what else it can
## have, and the tree that serves it best against a Crusher with all its ranks.
func _crusher_arm(game: Node3D, id: String, best: bool, tree: String) -> void:
	var player: Survivor = game.player
	var skills: Skills = game.skills
	skills.chosen = tree if best else ""
	skills.ranks = {}
	if best:
		for line in Skills.TREES[tree].skills:
			skills.ranks[str(line.id)] = int(line.ranks)
	if not Survivor.WEAPONS.has(id):
		return
	if not player.inventory.has(id):
		player.inventory[id] = {"ammo": int(Survivor.WEAPONS[id].magazine), "reserve": 999, "level": 0}
	var record: Dictionary = player.inventory[id]
	record.erase("tuned")
	record.erase("rare")
	record["level"] = 3 if best else 0
	record["mags"] = 1 if best else 0
	record["drill"] = 2 if best else 0
	if best:
		var rare := {}
		for line in HiveCaches.RARE_FITS.get(id, ["damage"]):
			rare[line] = float(HiveCaches.RARE_LINES[line][0])
		record["rare"] = rare
	player.current_weapon = ""
	player.equip_weapon(id, true)
	player.reserve = 999

## The table of how long a Crusher lasts against every weapon of the game, on NORMAL and
## on the highest level, plain and as good as it gets, aimed at the body and at the head:
## a Crusher of round 6, 8 and 10 on the farm (mission two's two are as strong as the one
## of round 8). Prints TTK lines.  Godot --headless --path . -- --crusher-ttk
func crusher_ttk(game: Node3D) -> void:
	var player: Survivor = game.player
	game.team_enabled = false
	var levels: Array = ["normal", Profile.DIFFICULTIES.keys()[Profile.DIFFICULTIES.size() - 1]]
	var arms: Array = Survivor.ORDER.duplicate()
	arms.append_array(["melee", "grenade", "claymore"])
	var trees: Array = Skills.TREES.keys()
	for level in levels:
		game.profile.difficulty = str(level)
		game.start_run()
		game.mission.plain()
		game.preparation_left = 99999.0
		await wait(0.5)
		player.health = 100000.0
		face(game, Vector3(0, 0.05, 22.0), PI)
		var healths: Array = []
		for wave in [6, 8, 10]:
			game.wave = wave
			var one: Infected = game.spawn_enemy("crusher")
			healths.append(one.max_health)
			_take_off(game, one)
		game.wave = 10
		var giant: Infected = game.spawn_enemy("crusher")
		giant.position = Vector3(0, 0.05, 34.0)
		await frames(6)
		giant.set_physics_process(false)
		print("TTK_LEVEL %s crusher r6=%.0f r8=%.0f r10=%.0f" % [level, healths[0], healths[1], healths[2]])
		for id in arms:
			for best in [false, true]:
				var fastest := {}
				for tree in (trees if best else [""]):
					_crusher_arm(game, str(id), best, str(tree))
					var pull: Dictionary = await _crusher_pull(game, giant, str(id))
					var row := {"tree": tree, "pull": pull}
					for head in [false, true]:
						var times: Array = []
						for h in healths:
							times.append(_crusher_fight(game, giant, str(id), pull, head, float(h)))
						row["head" if head else "body"] = times
					if fastest.is_empty() or float(row.body[2]) < float(fastest.body[2]):
						fastest = row
				for aim in ["body", "head"]:
					var t: Array = fastest[aim]
					var p: Dictionary = fastest.pull
					print("TTK %s %s %s %s r6=%.1f r8=%.1f r10=%.1f pull=%.0f/%.0f shut=%.0f tree=%s" % [level, "best" if best else "plain", id, aim, t[0], t[1], t[2], float(p[aim]), float(p["guard"]), float(p["shut_" + aim]), fastest.tree])
				await frames(1)
	print("TTK_COMPLETE")
	get_tree().quit()

# ---------------------------------------------------------------- the Crusher's head

## Puts a standing Crusher into a pose: "walk", "guard", "leap", "slam", "roar", "stoop".
func _crusher_pose(giant: Infected, pose: String) -> void:
	var body: InfectedVisual = giant.model
	giant.set_guard(false)
	body.guard = 0.0
	body.guard_speed = 0.0
	body.duck = 0.0
	body.state = "move"
	body.busy_left = 0.0
	match pose:
		"guard":
			giant.set_guard(true)
		"leap":
			body.attack(Infected.LEAP_SECONDS, Infected.LEAP_STRIKE, "leap")
		"slam":
			body.attack(float(giant.spec.attack_time), float(giant.spec.strike_at), "slam")
		"roar":
			body.scream("roar")
		"stoop":
			body.duck = 1.0
	var steps := {"walk": 12, "guard": 14, "leap": 18, "slam": 10, "roar": 14, "stoop": 6}
	for i in range(int(steps.get(pose, 10))):
		body.animate(0.05, 1.4 if pose in ["walk", "guard", "stoop"] else 0.0)
	giant.head_box.global_position = body.skull_position()

## Where the visible head of the model is: the middle between its eyes, and which way it looks.
func _crusher_eyes(giant: Infected) -> Vector3:
	var body: InfectedVisual = giant.model
	var skeleton: Skeleton3D = body.skeleton
	var offsets: Array = InfectedVisual.eye_offsets[body.kind]
	return skeleton.global_transform * (skeleton.get_bone_global_pose(body.rig.head.index) * (((offsets[0] as Vector3) + (offsets[1] as Vector3)) * 0.5))

## How high above its feet the model reaches (its skinned mesh, as posed).
func _crusher_top(giant: Infected) -> float:
	var body: InfectedVisual = giant.model
	var box: AABB = body.mesh_instance.get_aabb()
	return (body.mesh_instance.global_transform * box).end.y - giant.global_position.y

## What a ray from `from` to `to` strikes first: "head", "body", "world" or "nothing".
func _crusher_ray(game: Node3D, from: Vector3, to: Vector3) -> String:
	var query := PhysicsRayQueryParameters3D.create(from, from + (to - from).normalized() * 40.0, 1 | 4 | 8, [game.player.get_rid()])
	var hit := game.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return "nothing"
	var what: Object = hit.collider
	if what.has_meta("infected"):
		return "head"
	if what is Infected:
		return "body"
	return "world"

func crusher_head(game: Node3D, folder: String) -> void:
	var player: Survivor = game.player
	game.team_enabled = false
	game.start_run()
	game.mission.plain()
	game.preparation_left = 99999.0
	await wait(0.5)
	player.health = 100000.0
	face(game, Vector3(0, 0.05, 22.0), PI)
	game.wave = game.ROUNDS.size()
	var giant: Infected = game.spawn_enemy("crusher")
	giant.position = Vector3(0, 0.05, 28.0)
	await frames(4)
	giant.set_physics_process(false)
	giant.model.rotation.y = 0.0
	if folder != "":
		var red := StandardMaterial3D.new()
		red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		red.albedo_color = Color(1, 0.1, 0.1, 0.45)
		red.no_depth_test = true
		var ball := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		for shape in giant.head_box.get_children():
			if shape is CollisionShape3D and (shape as CollisionShape3D).shape is SphereShape3D:
				sphere.radius = ((shape as CollisionShape3D).shape as SphereShape3D).radius
				sphere.height = sphere.radius * 2.0
		ball.mesh = sphere
		ball.material_override = red
		giant.head_box.add_child(ball)
		var blue := red.duplicate() as StandardMaterial3D
		blue.albedo_color = Color(0.2, 0.5, 1.0, 0.25)
		for shape in giant.get_children():
			if shape is CollisionShape3D and (shape as CollisionShape3D).shape is CapsuleShape3D:
				var pill := MeshInstance3D.new()
				var capsule := CapsuleMesh.new()
				capsule.radius = ((shape as CollisionShape3D).shape as CapsuleShape3D).radius
				capsule.height = ((shape as CollisionShape3D).shape as CapsuleShape3D).height
				pill.mesh = capsule
				pill.material_override = blue
				pill.position = (shape as CollisionShape3D).position
				giant.add_child(pill)
	for pose in ["walk", "guard", "leap", "slam", "roar", "stoop"]:
		_crusher_pose(giant, str(pose))
		await get_tree().physics_frame
		await get_tree().physics_frame
		var eyes := _crusher_eyes(giant)
		var eye_cam: Vector3 = player.camera.global_position
		var marks: Array = []
		for lift in [0.4, 0.3, 0.2, 0.1, 0.0, -0.1]:
			marks.append("%+.2f:%s" % [lift, _crusher_ray(game, eye_cam, eyes + Vector3(0, float(lift), 0))])
		for aside in [-0.2, 0.2]:
			marks.append("x%+.2f:%s" % [aside, _crusher_ray(game, eye_cam, eyes + Vector3(float(aside), 0.1, 0))])
		# The top of the model's head: the highest point of the mesh near the head bone.
		marks.append("top=%.2f" % _crusher_top(giant))
		# A real shot at the eyes: what it takes, and whether it was one in the head.
		giant.health = giant.max_health
		giant.bulk = 0.0
		player.camera.look_at(eyes)
		player.shot_cooldown = 0.0
		player.reload_left = 0.0
		player.ammo = 30
		var heads: int = int(game.sounds.answers.ding_head)
		game.sounds.hit_heard = -10.0
		player.shoot()
		var took: float = giant.max_health - giant.health
		print("HEAD pose=%s eyes_up=%.2f zone_up=%.2f zone_off=%.2f capsule_top=%.2f rays=%s shot=%.1f head_answer=%s" % [pose, eyes.y - giant.global_position.y, giant.head_box.global_position.y - giant.global_position.y, giant.head_box.global_position.distance_to(eyes), float(giant.spec.height), " ".join(PackedStringArray(marks)), took, str(int(game.sounds.answers.ding_head) > heads)])
		if folder != "":
			var at: Vector3 = giant.global_position
			await game._capture_from(folder, "head_%s.png" % pose, at + Vector3(2.6, 2.0, -2.2), at + Vector3(0, 1.9, 0), 50)
	# Alive: it walks at the survivor, who keeps his sights on its eyes and fires.
	giant.set_guard(false)
	giant.model.state = "move"
	giant.health = giant.max_health
	giant.position = Vector3(0, 0.05, 40.0)
	giant.special_cooldown = 99.0
	giant.set_physics_process(true)
	var tally := {}
	var took_live := 0.0
	var shots := 0
	var head_answers: int = int(game.sounds.answers.ding_head)
	var dulls: int = game.sounds.dulls
	for frame in range(240):
		await get_tree().physics_frame
		player.health = 100000.0
		var eyes := _crusher_eyes(giant)
		var seen := _crusher_ray(game, player.camera.global_position, eyes)
		tally[seen] = int(tally.get(seen, 0)) + 1
		player.camera.look_at(eyes)
		player.ammo = 30
		var before: float = giant.health
		if player.shot_cooldown <= 0.0:
			shots += 1
		player.shoot()
		took_live += before - giant.health
	giant.set_physics_process(false)
	print("HEAD_LIVE rays=%s shots=%d took=%.0f head_answers=%d dull=%d guard=%s shell=%s" % [str(tally), shots, took_live, int(game.sounds.answers.ding_head) - head_answers, game.sounds.dulls - dulls, str(giant.guard), giant.shell])
	print("HEAD_COMPLETE")
	get_tree().quit()

# ---------------------------------------------------------------- the random part of mission two

## The random part of mission two after the station (HiveLayout, HiveAreale, HiveAreaRun):
## many nights laid out from their seeds, the map with every piece built and walked, a
## night run through from its arrival to the research wing - every kind of objective
## done once -, both arrivals after the ride, a checkpoint that keeps its night, deep
## water, and the test room's visits to every piece.
## A few frames of every kind: the director and the map run on the idle frames, and after
## a heavy one several physics frames may pass without one between them.
func _idle_frames() -> void:
	for i in range(3):
		await get_tree().process_frame
		await get_tree().physics_frame

## Which kind of objective each area of a night is given by the checks (area index ->
## kind): every kind once, each in an area that has what it needs; the others are cleared.
static func _area_kinds(areas: Array) -> Dictionary:
	var fits: Array = []
	for piece: Dictionary in areas:
		var spots: Dictionary = HiveLayout.info(str(piece.def)).get("spots", {})
		var can: Array = ["clear"]
		if (spots.get("items", []) as Array).size() >= 2:
			can.append("collect")
		if (spots.get("switches", []) as Array).size() >= 2:
			can.append("restore")
		if spots.has("goal"):
			can.append_array(["hack", "hold", "lockdown"])
		# (v0.95) The rooms with a riddle of their own (AreaPuzzle).
		if AreaPuzzle.KINDS.has(str(piece.def)):
			can.append("puzzle")
		fits.append(can)
	var chosen: Array = []
	chosen.resize(areas.size())
	_assign_kinds(fits, 0, chosen, {})
	var out := {}
	for k in range(areas.size()):
		out[int(areas[k].area_index)] = "clear" if chosen[k] == null else str(chosen[k])
	return out

static func _assign_kinds(fits: Array, at: int, chosen: Array, used: Dictionary) -> bool:
	if used.size() == HiveLayout.OBJECTIVES.size():
		return true
	if at >= fits.size():
		return false
	for kind: String in HiveLayout.OBJECTIVES:
		if not used.has(kind) and (fits[at] as Array).has(kind):
			chosen[at] = kind
			used[kind] = true
			if _assign_kinds(fits, at + 1, chosen, used):
				return true
			used.erase(kind)
			chosen[at] = null
	# (This one is cleared, and the kinds go to the others.)
	return _assign_kinds(fits, at + 1, chosen, used)

static func haifischlabor_bottom() -> float:
	return float((load("res://scripts/areale/haifischlabor.gd") as GDScript).get_script_constant_map().get("BOTTOM", -1.6)) + 0.05

## The dissection laboratory (scripts/areale/sezierlabor.gd), on the showcase map: from
## each of its four ports - the two ways in and the two ways out, used or not in a night -
## every other port, every place of its objectives, every post, every cache and the ground
## every way in leads to can be walked to, on all three of its heights; the floors are
## joined by at least three ways each (cellar - hall floor, hall floor - upper floor); the
## crawl tunnel is low and no path leads through it.
func _sezierlabor_walks(probe: HiveMap) -> void:
	var piece := {}
	for entry: Dictionary in probe.night.pieces:
		if str(entry.def) == "sezierlabor" and int(entry.chain) == 0:
			piece = entry
	if piece.is_empty():
		expect(false, "The dissection laboratory is part of the showcase night")
		return
	var p_info := HiveLayout.info("sezierlabor")
	var origin: Vector3 = piece.origin
	var size: Vector2 = p_info.size
	var starts: Array = []
	for port: Dictionary in p_info.ports:
		starts.append(AreaKit.port_inside(origin, size, port))
	var goals: Array = starts.duplicate()
	var spots: Dictionary = p_info.spots
	goals.append(origin + (spots.goal as Vector3))
	for spot: Vector3 in (spots.switches as Array) + (spots.items as Array):
		goals.append(origin + spot)
	for post: Array in p_info.posts:
		goals.append(origin + (post[1] as Vector3))
	var prefix := "%s_" % str(piece.id)
	var cache_count := 0
	for site: Dictionary in probe.caches:
		if str(site.id).begins_with(prefix):
			cache_count += 1
			goals.append(site.stand)
	var ways := 0
	var no_ground: Array[String] = []
	for entry: Dictionary in probe.entries:
		if not str(entry.room).begins_with(prefix):
			continue
		ways += 1
		if (entry.land as Vector3) == Vector3.INF:
			no_ground.append(str(entry.id))
		else:
			goals.append(entry.land)
	var unwalked: Array[String] = []
	for from: Vector3 in starts:
		for goal: Vector3 in goals:
			if from.distance_to(goal) < 0.5:
				continue
			var route: PackedVector3Array = probe.path_between(from, goal)
			if route.is_empty() or route[route.size() - 1].distance_to(goal) > 2.0:
				unwalked.append("%s > %s" % [str((from - origin).snapped(Vector3.ONE * 0.1)), str((goal - origin).snapped(Vector3.ONE * 0.1))])
	# The ways between its floors, by the heights they join.
	var rect := Rect2(origin.x, origin.z, size.x, size.y)
	var low_mid := 0
	var mid_high := 0
	for stair: Dictionary in probe.stairs:
		var foot: Vector3 = stair.foot
		var head: Vector3 = stair.head
		if not rect.has_point(Vector2(foot.x, foot.z)) or not rect.has_point(Vector2(head.x, head.z)):
			continue
		var a := roundi((probe.level_height(int(stair.low)) - origin.y) * 10.0)
		var b := roundi((probe.level_height(int(stair.high)) - origin.y) * 10.0)
		if a == 0 and b == 42:
			low_mid += 1
		elif a == 42 and b == 84:
			mid_high += 1
	var tunnel: Dictionary = probe.room_of.get(prefix + "kriechgang", {})
	var tunnel_mid := origin + Vector3(32.0, 4.2, 41.0)
	var tunnel_level := probe.level_of(tunnel_mid + Vector3(0, 0.3, 0))
	var tunnel_cell := Vector2i(roundi(tunnel_mid.x / CabinMap.CELL), roundi(tunnel_mid.z / CabinMap.CELL))
	var low_doors := true
	for door: Dictionary in tunnel.get("doors", []):
		low_doors = low_doors and float(door.height) <= 1.45 and not bool(door.get("nav", true))
	var tunnel_ok: bool = not tunnel.is_empty() and float(tunnel.height) < 1.5 and float(tunnel.height) > CabinMap.CELL * 2.0 and (tunnel.doors as Array).size() == 2 and low_doors and probe.navigation[tunnel_level].is_point_solid(tunnel_cell)
	var told := "%d places from 4 ports, %d ways in, %d caches, %d / %d ways between the floors" % [goals.size(), ways, cache_count, low_mid, mid_high]
	if not unwalked.is_empty():
		told += " - not walked: " + ", ".join(PackedStringArray(unwalked.slice(0, 6)))
	if not no_ground.is_empty():
		told += " - no ground: " + ", ".join(PackedStringArray(no_ground.slice(0, 4)))
	expect(unwalked.is_empty() and no_ground.is_empty() and ways >= 30 and cache_count == 3 and low_mid >= 3 and mid_high >= 3 and tunnel_ok, "The dissection laboratory: from each of its ports every other port, every place of its objectives, every post, every cache and the ground of every way in can be walked to on all three heights - cellar and pit, hall floor, upper floor -, which are joined by three ways each; its crawl tunnel is 1.45 m high and only the survivor goes through it (%s)" % told)

## The three objectives of the dissection laboratory, each done once in the night of the
## checks (its stage entered again for each): the tissue samples collected from its rooms,
## the cold chamber's lock bridged and held, the emergency power switched on for the
## shutters - and each time its way out opens.
func _sezierlabor_events(game: Node3D, map: HiveMap, areas: Array) -> void:
	var player: Survivor = game.player
	var hive: HiveDirector = game.hive
	var index := -1
	for k in range(areas.size()):
		if str(areas[k].def) == "sezierlabor":
			index = k
	if index >= 0:
		index = int(areas[index].area_index)
	if index < 0:
		expect(false, "The dissection laboratory is one of the areas of the night of the checks")
		return
	var piece: Dictionary = (areas.filter(func(entry: Dictionary) -> bool: return str(entry.def) == "sezierlabor"))[0]
	var origin: Vector3 = piece.origin
	var p_info := HiveLayout.info("sezierlabor")
	var spots: Dictionary = p_info.spots
	var put := func(at: Vector3) -> void:
		player.global_position = at + Vector3(0, 0.08, 0)
		player.velocity = Vector3.ZERO
		for mate in game.team:
			mate.global_position = at + Vector3(0.9, 0.08, 0.9)
			mate.velocity = Vector3.ZERO
	var done: Array[String] = []
	var failed: Array[String] = []
	for option: Dictionary in p_info.events:
		var event := option.duplicate(true)
		var kind := str(event.kind)
		if kind == "collect":
			event.items = range((spots.items as Array).size())
		if kind == "restore":
			event.switches = range((spots.switches as Array).size())
		piece.event = event
		map.set_port("%s_out" % piece.id, false, true)
		hive._enter("a%d" % index)
		_wipe_all(game)
		put.call(map.points["%s_entry" % piece.id])
		await _idle_frames()
		var shut_before: bool = not map.door_open("%s_out" % piece.id)
		match kind:
			"collect":
				for spot_index: int in event.items:
					put.call(origin + (spots.items[spot_index] as Vector3) + Vector3(0.7, 0, 0.0))
					await _idle_frames()
					_use_hive(game)
					await _idle_frames()
			"restore":
				for spot_index: int in event.switches:
					put.call(origin + (spots.switches[spot_index] as Vector3) + Vector3(0.9, 0, 0.0))
					await _idle_frames()
					_use_hive(game)
					await _idle_frames()
				hive.progress = 0.99999
				await _idle_frames()
			"hack":
				put.call(origin + (spots.goal as Vector3) + Vector3(0.9, 0, 0))
				await _idle_frames()
				_use_hive(game)
				await _idle_frames()
				hive.progress = 0.99999
				await _idle_frames()
		if hive.stage == "a%d_out" % index and shut_before and map.door_open("%s_out" % piece.id):
			done.append(kind)
		else:
			failed.append("%s at %s (stage %s, task %s)" % [kind, str((player.global_position - origin).snapped(Vector3.ONE * 0.1)), hive.stage, str(hive.run.task.get("state", "-"))])
	expect(failed.is_empty() and done.size() == 3, "The dissection laboratory's objectives can each be done, and each opens its way out: tissue samples from seven rooms on all three heights, the cold chamber's lock held, the emergency power switched on at four places (%s)%s" % [", ".join(PackedStringArray(done)), "" if failed.is_empty() else " - not: " + ", ".join(PackedStringArray(failed))])

func _areas(game: Node3D) -> void:
	var player: Survivor = game.player
	var hive: HiveDirector = game.hive
	var profile: Profile = game.profile
	var kept_mode: String = profile.mode
	var kept_mission: int = profile.mission
	# --- 200 nights, from their seeds alone
	var bad: Array[String] = []
	var counts := {}
	var arrivals := {}
	var kinds := {}
	var defs := {}
	var objectives := {}
	var by_arrival := {}
	var seams := {}
	for seed_value in range(1, 201):
		var night := HiveLayout.plan(seed_value)
		var again := HiveLayout.plan(seed_value)
		var faults := HiveLayout.faults(night)
		var first_origins := (night.pieces as Array).map(func(piece: Dictionary) -> Vector3: return piece.origin)
		var second_origins := (again.pieces as Array).map(func(piece: Dictionary) -> Vector3: return piece.origin)
		if HiveLayout.describe(night) != HiveLayout.describe(again) or str(first_origins) != str(second_origins):
			faults.append("another night the second time")
		if not faults.is_empty():
			bad.append("%d: %s" % [seed_value, faults[0]])
		# (The reception hall of a night that skips the terminal comes on top of its areas.)
		var n: int = (night.areas as Array).filter(func(def: String) -> bool: return not HiveLayout.SPECIAL.has(def)).size()
		counts[n] = int(counts.get(n, 0)) + 1
		arrivals[night.arrival] = int(arrivals.get(night.arrival, 0)) + 1
		by_arrival[night.arrival] = seed_value
		var night_chains: Array = night.get("chains", [])
		if (bool(night.crash) or bool(night.get("hub", false))) != (not night_chains.is_empty() and str(night_chains[0].seam) == "s0"):
			bad.append("%d: the crash without its chain to the terminal" % seed_value)
		for chain: Dictionary in night_chains:
			seams[chain.seam] = int(seams.get(chain.seam, 0)) + 1
			if str(chain.seam) != "s0" and (not HiveDirector.ORDER.has(str(chain.from)) or not HiveDirector.ORDER.has(str(chain.to))):
				bad.append("%d: a seam between stages that are not there" % seed_value)
		for piece: Dictionary in night.pieces:
			if str(piece.kind) == "transition":
				kinds[piece.def] = true
			elif str(piece.kind) == "area":
				defs[piece.def] = true
				objectives[str(piece.event.kind)] = true
	var in_range := true
	for n in counts:
		in_range = in_range and HiveLayout.AREA_COUNTS.has(int(n))
	# (v0.95) The kinds of objective a night can give its areas: a room with a riddle always
	# has its riddle, the others one of their own objectives.
	var reachable := {}
	for def: String in HiveLayout.pool():
		var info_of := HiveLayout.info(def)
		if info_of.has("riddle"):
			reachable["puzzle"] = true
		else:
			for option: Dictionary in info_of.get("events", []):
				reachable[str(option.kind)] = true
	if reachable.size() < HiveLayout.OBJECTIVES.size():
		# (What no night can give any more: the check of the kinds asks for what can be.)
		for kind: String in HiveLayout.OBJECTIVES:
			if not reachable.has(kind):
				objectives[kind] = true
	expect(bad.is_empty() and in_range and counts.size() == HiveLayout.AREA_COUNTS.size() and arrivals.size() == 3 and seams.size() == HiveLayout.SEAMS.size() and kinds.size() == HiveLayout.TRANSITIONS.size() and defs.size() == HiveLayout.pool().size() + HiveLayout.SPECIAL.size() and objectives.size() == HiveLayout.OBJECTIVES.size(), "200 nights of mission two are laid out from their seeds: the old route of the facility as their spine, chains of areas in some of its seams - each from a freight lift (or the crash in the tunnel) to the twin of a lift (or of the lock), no piece on another, no area twice, every area with an objective that can be done - and the same night again from the same seed; two to six areas (%s), both arrivals, every seam (%s), every transition, area and kind of objective (%d / %d / %d)%s" % [str(counts), str(seams), kinds.size(), defs.size(), objectives.size(), "" if bad.is_empty() else " - " + ", ".join(PackedStringArray(bad.slice(0, 5)))])
	var classic := hive.prepare_night()
	hive.night_fresh = false
	expect(bool(classic.get("classic", false)) and str(HiveAreale.wanted_from_args().get("key", "")) == "classic", "A check that asks for no night of its own gets the classic one (the facility as it was)")
	# --- every piece built once (the showcase of the test room) and walked
	MeshBatch.watched.clear()
	MeshBatch.watching = true
	var probe := HiveMap.new()
	probe.night = HiveLayout.showcase()
	probe._ready()
	MeshBatch.watching = false
	# The cryo archive: a few pods of clear glass along the middle lane, the sleeper in
	# each plainly seen (his own colours, turned to the lane); the rest stay frosted.
	var clear_ones := probe.find_child("SleepersClear", true, false) as MultiMeshInstance3D
	var frosted_ones := probe.find_child("Sleepers", true, false) as MultiMeshInstance3D
	var seen_clear: bool = clear_ones != null and frosted_ones != null and clear_ones.multimesh.instance_count >= 3 and clear_ones.multimesh.instance_count <= 4 and frosted_ones.multimesh.instance_count > 20 and (clear_ones.material_override as BaseMaterial3D).albedo_color.v > 0.8 and (frosted_ones.material_override as BaseMaterial3D).albedo_color.v < 0.4
	expect(seen_clear, "In the cryo archive three or four pods along the middle lane have clear glass, the sleeper in them plainly seen; the others stay frosted (%s clear)" % (str(clear_ones.multimesh.instance_count) if clear_ones != null else "none"))
	var in_doorways: Array = probe.doorway_faults(MeshBatch.watched)
	MeshBatch.watched.clear()
	var small: Array = probe.snags().filter(func(entry: Dictionary) -> bool: return (entry.at as Vector3).x > HiveLayout.WEST)
	for id in probe.areas:
		probe.unlock(str(id), true)
	for door in probe.doors:
		if str(door.kind) == "script":
			probe.set_door(str(door.name), true, true)
	var broken: Array[String] = []
	var pieces := 0
	for piece: Dictionary in probe.night.pieces:
		pieces += 1
		var p_info := HiveLayout.info(str(piece.def))
		var from: Vector3 = probe.points.get("%s_entry" % piece.id, probe.points.get("%s_in" % piece.id, Vector3.INF))
		var goals: Array = []
		if probe.points.has("%s_leave" % piece.id):
			goals.append(probe.points["%s_leave" % piece.id])
		elif probe.points.has("%s_out" % piece.id):
			goals.append(probe.points["%s_out" % piece.id])
		var spots: Dictionary = p_info.get("spots", {})
		if spots.has("goal"):
			goals.append((piece.origin as Vector3) + (spots.goal as Vector3))
		for spot: Vector3 in (spots.get("switches", []) as Array) + (spots.get("items", []) as Array):
			goals.append((piece.origin as Vector3) + spot)
		for post: Array in p_info.get("posts", []):
			goals.append((piece.origin as Vector3) + (post[1] as Vector3))
		for goal: Vector3 in goals:
			var route: PackedVector3Array = probe.path_between(from, goal)
			if route.is_empty() or route[route.size() - 1].distance_to(goal) > 2.0:
				broken.append("%s %s" % [piece.def, str((goal - (piece.origin as Vector3)).snapped(Vector3.ONE * 0.1))])
	for chain in [0, 1]:
		var members: Array = (probe.night.pieces as Array).filter(func(piece: Dictionary) -> bool: return int(piece.chain) == chain and str(piece.kind) != "transition")
		for k in range(members.size() - 1):
			var from: Vector3 = probe.points.get("%s_leave" % members[k].id, Vector3.INF)
			var to: Vector3 = probe.points.get("%s_entry" % members[k + 1].id, Vector3.INF)
			var route: PackedVector3Array = probe.path_between(from, to)
			if route.is_empty() or route[route.size() - 1].distance_to(to) > 2.0:
				broken.append("%s > %s" % [members[k].def, members[k + 1].def])
	# (In the shark laboratory's basin, a step beside the narrow connector to its island.)
	var deep_spot := Vector3.INF
	for piece: Dictionary in probe.night.pieces:
		if str(piece.def) == "haifischlabor":
			deep_spot = (piece.origin as Vector3) + Vector3(12.0, haifischlabor_bottom(), 27.7)
	var climb := probe.climb_out(deep_spot + Vector3(0, 0.05, 0)) if deep_spot != Vector3.INF else Vector3.INF
	var findings := "%d in doorways, %d small things solid, %d not walkable" % [in_doorways.size(), small.size(), broken.size()]
	if not in_doorways.is_empty():
		findings += " - first in a doorway: %s in %s" % [in_doorways[0].what, in_doorways[0].door]
	if not broken.is_empty():
		findings += " - " + ", ".join(PackedStringArray(broken.slice(0, 6)))
	expect(pieces >= HiveLayout.POOL.size() + HiveLayout.TRANSITIONS.size() + 3 and in_doorways.is_empty() and small.is_empty() and broken.is_empty() and not probe.waters.is_empty() and climb != Vector3.INF and climb.y > deep_spot.y + 1.0, "Every area, transition and arrival can be built: nothing stands in a doorway, nothing small is solid, and from where each is entered every way out, every place of its objectives and every post can be walked to, and from each to the next (%s); out of deep water one climbs on to the walkway beside it" % findings)
	_sezierlabor_walks(probe)
	probe.free()
	# --- a night with a chain of areas in every seam of the old route, from the crash in the
	# tunnel to the research wing: every area of the pool, every kind of objective once
	profile.mode = "story"
	profile.mission = 2
	game.team_enabled = true
	hive.seed_wanted = -4
	hive.night = {}
	hive.resume_at = "g_crash"
	hive.night_fresh = false
	game.start_run()
	await _idle_frames()
	var map := game.cabin as HiveMap
	var run: HiveAreaRun = hive.run
	var chains: Array = map.night.get("chains", [])
	var areas: Array = (map.night.pieces as Array).filter(func(piece: Dictionary) -> bool: return str(piece.kind) == "area")
	var old_kept := true
	for old in ["terminal", "admin", "security", "cafe", "lockdown", "atrium", "generator", "labs", "hall", "exit"]:
		old_kept = old_kept and hive.order.has(old)
	var lifts_before := true
	for index in range(chains.size()):
		var chain: Dictionary = chains[index]
		if str(chain.seam) != "s0":
			var before := "g_lock" if str(chain.in) == "decon" else str(chain.to)
			lifts_before = lifts_before and hive.order.find("c%d_lift" % index) >= 0 and hive.order.find("c%d_lift" % index) < hive.order.find(before) and hive.order.find("c%d_lift" % index) > hive.order.find(str(chain.from))
	var began: bool = hive.on and run.on and hive.stage == "g_crash" and map.layout_key == "all" and chains.size() == HiveLayout.SEAMS.size() and areas.size() == HiveLayout.pool().size() and old_kept and lifts_before and hive.order.has("g_lock") and not hive.order.has("decon")
	expect(began, "A night with areas in every seam keeps the old route of the facility - terminal, administration, security, canteen, lockdown, atrium, generator, research wing, hall, lift - and puts each chain of areas with its freight lift between two of its parts (%s)" % ", ".join(PackedStringArray(hive.order.slice(hive.order.find("ride")))))
	# --- the map in the corner on every piece of the night: the floor one stands on is one of
	# the chain's (named by its sector) and its picture is open ground there - at every way
	# in, at every place of an objective; the lifts are marked
	var unmapped: Array[String] = []
	var mapped := 0
	for piece: Dictionary in map.night.pieces:
		var spots_here: Array = []
		for key in ["%s_entry" % piece.id, "%s_mid" % piece.id]:
			if map.points.has(key):
				spots_here.append(map.points[key])
		if str(piece.kind) == "area":
			var p_spots: Dictionary = HiveLayout.info(str(piece.def)).get("spots", {})
			for list_key in ["items", "switches"]:
				for local: Vector3 in p_spots.get(list_key, []):
					spots_here.append(HiveAreaRun.free_spot(map, (piece.origin as Vector3) + local))
			if p_spots.has("goal"):
				spots_here.append(HiveAreaRun.free_spot(map, (piece.origin as Vector3) + (p_spots.goal as Vector3)))
		for spot: Vector3 in spots_here:
			var lvl := map.level_of(spot + Vector3(0, 0.3, 0))
			var label := map.level_label(lvl)
			var region: Rect2i = map.navigation[lvl].region
			var cell := map.nearest_cell(spot, lvl)
			var near := Vector2(cell.x * CabinMap.CELL - spot.x, cell.y * CabinMap.CELL - spot.z).length() < 0.8
			var open_ground: bool = map.plan_pictures[lvl].get_pixelv(cell - region.position).r < 0.5
			var named := label.begins_with("SEKTOR %s" % HiveAreaRun.sector(piece)) or label.ends_with("· OBEN")
			if absf(float(map.floors[lvl].y) - spot.y) < 1.0 and near and open_ground and named:
				mapped += 1
			else:
				unmapped.append("%s %s at %s (%s, floor %.1f)" % [piece.def, piece.id, str(spot.snapped(Vector3.ONE * 0.1)), label, float(map.floors[lvl].y)])
	var lifts_marked: int = map.lift_marks().size()
	expect(unmapped.is_empty() and mapped > 50 and lifts_marked == (map.night.lifts as Array).size() * 2, "The map in the corner knows every piece of the night: wherever one stands in an area, a transition or a lift - its way in, every place of its objective - it shows the floor of that height (named SEKTOR and the chain's letter) with open ground there, and it marks the night's lifts, the real ones and their twins (%d places, %d lifts)%s" % [mapped, lifts_marked, "" if unmapped.is_empty() else " - not: " + ", ".join(PackedStringArray(unmapped.slice(0, 6)))])
	var put := func(at: Vector3) -> void:
		player.global_position = at + Vector3(0, 0.08, 0)
		player.velocity = Vector3.ZERO
		for mate in game.team:
			mate.global_position = at + Vector3(0.9, 0.08, 0.9)
			mate.velocity = Vector3.ZERO
	var done_kinds: Array[String] = []
	var failed: Array[String] = []
	var seams_done: Array[String] = []
	var seams_failed: Array[String] = []
	var sharks := 0
	var kinds_of := _area_kinds(areas)
	var shown: Array[String] = []
	var unshown: Array[String] = []
	for index in range(chains.size()):
		var chain: Dictionary = chains[index]
		var members: Array = (map.night.pieces as Array).filter(func(piece: Dictionary) -> bool: return int(piece.chain) == index)
		var head: Dictionary = members[0]
		var tail: Dictionary = members[members.size() - 1]
		var in_chain: Array = members.filter(func(piece: Dictionary) -> bool: return str(piece.kind) == "area")
		var first_stage := "a%d" % int(in_chain[0].area_index)
		var seam_ok := true
		if str(chain.seam) == "s0":
			# Down the tunnel and up the emergency stair.
			put.call(map.points["%s_exit" % head.id])
			await _idle_frames()
			var escaped: bool = hive.stage == "g_escape"
			put.call(map.points["%s_top" % head.id])
			await _idle_frames()
			seam_ok = escaped and hive.stage == first_stage
		else:
			# The part of the old route before the seam is done as ever: the stage the old route
			# would go on with is the chain's lift instead.
			_wipe_all(game)
			match str(chain.seam):
				"s1", "s2", "s4":
					hive._enter(str(chain.from))
					await _idle_frames()
					put.call(hive.use_at + Vector3(0.9, 0, 0))
					await _idle_frames()
					_use_hive(game)
				"s3":
					put.call(map.points.cafeteria)
					hive._enter("lockdown")
					hive.progress = 0.99999
			await _idle_frames()
			# (And a way leads to it from where the survivor stands - in the canteen, closed off by
			# its lockdown, too.)
			var to_lift: bool = hive.stage == "c%d_lift" % index and map.door_open("lift_%s" % chain.out) and not map.path_between(player.global_position, map.points["lift_%s_mid" % chain.out]).is_empty()
			# Into the real lift: its door shuts, it rides, and the squad stands in its twin.
			put.call(map.points["lift_%s_mid" % chain.out])
			await _idle_frames()
			var riding: bool = str(run.ride.get("phase", "")) == "ride" and not map.door_open("lift_%s" % chain.out)
			# (The cabin shows the floors on its way, and the map in the corner shows the lift.)
			riding = riding and is_instance_valid(run.ride_fx) and (run.ride.fx.sign as Label3D).text.begins_with("UG ") and game.hud.minimap.marks().any(func(mark: Dictionary) -> bool: return str(mark.shape) == "lift")
			if not run.ride.is_empty():
				run.ride.left = 0.01
			await _idle_frames()
			var twin: Rect2 = map.room_of["%s_kabine" % head.id].outer
			seam_ok = to_lift and riding and hive.stage == first_stage and twin.grow(0.6).has_point(Vector2(player.global_position.x, player.global_position.z)) and map.door_open("%s_out" % head.id)
		for k in range(in_chain.size()):
			var piece: Dictionary = in_chain[k]
			var area := int(piece.area_index)
			var kind: String = str(kinds_of.get(area, "clear"))
			# (The objective of each area is set here: every kind once.)
			var p_info := HiveLayout.info(str(piece.def))
			var spots: Dictionary = p_info.get("spots", {})
			var event := {}
			for option: Dictionary in p_info.get("events", []):
				if str(option.kind) == kind:
					event = option.duplicate(true)
			if event.is_empty():
				event = {"kind": kind, "goal": "Prüfen", "seconds": 30.0, "count": 2, "after": 10.0}
			if kind == "collect":
				event.items = range(mini(3, (spots.get("items", []) as Array).size()))
			if kind == "restore":
				event.switches = range(mini(2, (spots.get("switches", []) as Array).size()))
			var unfit := (kind == "collect" and (event.items as Array).size() < 2) or (kind == "restore" and (event.switches as Array).size() < 2) or (kind in ["hack", "hold", "lockdown"] and not spots.has("goal"))
			if unfit:
				kind = "clear"
				event = {"kind": "clear", "goal": "Säubern"}
			piece.event = event
			# (Entered again, so that it begins with the objective set here.)
			hive._enter("a%d" % area)
			if str(piece.def) == "haifischlabor":
				for node in game.enemies.get_children():
					if node is Shark and not (node as Shark).dead and (node as Shark).water == map.shark_waters.get(str(piece.id)):
						sharks += 1
			_wipe_all(game)
			var origin: Vector3 = piece.origin
			put.call(map.points["%s_entry" % piece.id])
			await _idle_frames()
			var shut_before: bool = not map.door_open("%s_out" % piece.id)
			# (Its card: the area's name and sector, then what is to be done.)
			var carded: bool = game.hud.banner_label.text.contains("SEKTOR %s" % HiveAreaRun.sector(piece)) and game.hud.detail_label.text != ""
			var looks := false
			match kind:
				"collect":
					var things: Array = run.task.get("items", [])
					looks = not things.is_empty() and things.all(func(entry: Dictionary) -> bool: return is_instance_valid(entry.node) and is_instance_valid(entry.base))
					for spot_index: int in event.items:
						put.call(origin + (spots.items[spot_index] as Vector3) + Vector3(0.7, 0, 0.0))
						await _idle_frames()
						_use_hive(game)
						await _idle_frames()
					# (What was picked up is gone; the desk, the locker or the shelf stays.)
					looks = looks and things.all(func(entry: Dictionary) -> bool: return not is_instance_valid(entry.node) and is_instance_valid(entry.base))
					if bool(run.task.get("slot", false)):
						put.call(origin + (spots.goal as Vector3) + Vector3(0.9, 0, 0))
						await _idle_frames()
						_use_hive(game)
						await _idle_frames()
				"restore":
					for spot_index: int in event.switches:
						put.call(origin + (spots.switches[spot_index] as Vector3) + Vector3(0.9, 0, 0.0))
						await _idle_frames()
						_use_hive(game)
						await _idle_frames()
						# (Its wheel turns or its lever goes up, its lamp goes green.)
						looks = not run.props.turning.is_empty()
					hive.progress = 0.99999
					await _idle_frames()
				"hack":
					put.call(origin + (spots.goal as Vector3) + Vector3(0.9, 0, 0))
					await _idle_frames()
					var locked_screen: bool = not run.props.screen.is_empty() and (run.props.screen.line as Label3D).text == "GESPERRT"
					_use_hive(game)
					hive.progress = 0.5
					await _idle_frames()
					looks = locked_screen and (run.props.screen.line as Label3D).text.begins_with("ÜBERBRÜCKUNG") and (run.props.screen.fill as Node3D).scale.x > 0.4
					hive.progress = 0.99999
					await _idle_frames()
				"hold", "lockdown":
					put.call(origin + (spots.goal as Vector3) + Vector3(0.9, 0, 0))
					await _idle_frames()
					if kind == "lockdown" and map.door_open("%s_in" % piece.id):
						failed.append("%s: the lockdown left the way in open" % piece.def)
					hive.progress = 0.5
					await _idle_frames()
					# (Half the ring is lit; in a lockdown the red lights turn and the shutter is down.)
					looks = run.props.lit_cells() >= AreaProps.CELLS / 2 - 1 and run.props.lit_cells() <= AreaProps.CELLS / 2 + 1
					if kind == "lockdown":
						looks = looks and run.props.beacons.size() >= 2 and bool(run.props.beacons[0].on) and not run.props.shutters.is_empty() and bool(run.props.shutters[0].down)
					hive.progress = 0.99999
					await _idle_frames()
				"clear":
					looks = true
					await _idle_frames()
					for guard in hive.guards:
						if is_instance_valid(guard) and not (guard as Infected).dead:
							(guard as Infected)._die(Vector3.FORWARD, false)
					if not run.task.is_empty():
						run.task.time = 5.0
					await _idle_frames()
				"puzzle":
					# (Its steps are played through by tools/puzzle_check.gd: here it is put up and
					# its end opens the way.)
					looks = run.puzzle != null and run.puzzle.goal() != Vector3.INF
					if run.puzzle != null:
						run.puzzle.solved = true
					await _idle_frames()
			if carded and looks:
				shown.append(kind)
			else:
				unshown.append("%s:%s (card %s, things %s)" % [piece.def, kind, str(carded), str(looks)])
			if hive.stage == "a%d_out" % area and shut_before and map.door_open("%s_out" % piece.id):
				done_kinds.append("%s:%s" % [piece.def, kind])
			else:
				failed.append("%s:%s at %s (stage %s, task %s)" % [piece.def, kind, str(player.global_position.snapped(Vector3.ONE * 0.1)), hive.stage, str(run.task.get("state", "-"))])
			# On through the transition into the next area of the chain.
			if k + 1 < in_chain.size():
				put.call(map.points["%s_entry" % in_chain[k + 1].id])
				await _idle_frames()
				seam_ok = seam_ok and hive.stage == "a%d" % int(in_chain[k + 1].area_index)
		if str(chain.in) == "decon":
			# The lock at the end: its twin's gate shuts, and the squad stands in the facility's.
			put.call(map.points["%s_entry" % tail.id] if map.points.has("%s_entry" % tail.id) else map.points["%s_mid" % tail.id])
			await _idle_frames()
			var locking: bool = hive.stage == "g_lock"
			put.call(map.points["%s_mid" % tail.id])
			await _idle_frames()
			var sealed: bool = not map.door_open("%s_in" % tail.id) and run.lock_left > 0.0
			run.lock_left = 0.01
			await _idle_frames()
			var real_lock: Vector3 = map.points.decon
			var squad_in := true
			for mate in game.team:
				squad_in = squad_in and mate.global_position.distance_to(real_lock) < 8.0
			seam_ok = seam_ok and locking and sealed and hive.stage == "labs" and player.global_position.distance_to(real_lock) < 6.0 and map.door_open("gate_research") and squad_in
		else:
			# Back in the cabin of the lift's twin at the chain's end, and up into the old route.
			put.call(map.points["%s_mid" % tail.id])
			await _idle_frames()
			var riding: bool = str(run.ride.get("phase", "")) == "ride" and not map.door_open("%s_in" % tail.id)
			if not run.ride.is_empty():
				run.ride.left = 0.01
			await _idle_frames()
			var real: Rect2 = map.room_of["lift_%s" % chain.in].outer
			# (The old stage it leads to may already be over: the lift of the canteen opens into it.)
			seam_ok = seam_ok and riding and hive.order.find(hive.stage) >= hive.order.find(str(chain.to)) and real.grow(0.6).has_point(Vector2(player.global_position.x, player.global_position.z)) and map.door_open("lift_%s" % chain.in) and not map.path_between(player.global_position, hive.marker).is_empty()
		seam_ok = seam_ok and run.passed.has(index) and run.redirect(str(chain.to)) == str(chain.to)
		if seam_ok:
			seams_done.append("%s %s>%s" % [chain.seam, chain.from, chain.to])
		else:
			seams_failed.append("%s %s>%s (stage %s at %s)" % [chain.seam, chain.from, chain.to, hive.stage, str(player.global_position.snapped(Vector3.ONE * 0.1))])
	expect(seams_failed.is_empty() and seams_done.size() == chains.size() and hive.stage == "labs", "Every seam of the old route leads through its areas and back: the part before it is done as ever (the gate opened at the terminal, the lock lifted in security, the lockdown of the canteen sat out, the emergency power switched on), then a freight lift rides down into the first area, and from the last one a lift's twin rides up into the next part of the old route - or the twin of the lock ends the last chain in the facility's own lock (%s)%s" % [", ".join(PackedStringArray(seams_done)), "" if seams_failed.is_empty() else " - not: " + ", ".join(PackedStringArray(seams_failed))])
	var kinds_done := {}
	for entry: String in done_kinds:
		kinds_done[entry.get_slice(":", 1)] = true
	expect(failed.is_empty() and done_kinds.size() == areas.size() and kinds_done.size() == HiveLayout.OBJECTIVES.size(), "In every area the way out stays shut until its objective is done, and opens then: things found and picked up, places switched on, a door hacked open, a place held, a lockdown sat out, the guards felled (%s)%s" % [", ".join(PackedStringArray(done_kinds)), "" if failed.is_empty() else " - not: " + ", ".join(PackedStringArray(failed))])
	expect(sharks >= 2 and map.shark_waters.size() >= 1, "In the shark laboratory two sharks swim in the open water between its walkways (%d)" % sharks)
	var kinds_shown := {}
	for entry: String in shown:
		kinds_shown[entry] = true
	expect(unshown.is_empty() and kinds_shown.size() == HiveLayout.OBJECTIVES.size(), "Entering an area shows its card - its name, its sector, what is to be done - and its objective has things of its own: what is to be found lies on a desk, in a locker, a crate, on a shelf or in a fridge and is gone once picked up; a valve's wheel turns or a lever goes up; a terminal's screen goes from GESPERRT to the progress of the hack; the ring of a hold point lights up with the progress; a lockdown turns red lights and lets a shutter down (%s)%s" % [", ".join(PackedStringArray(kinds_shown.keys())), "" if unshown.is_empty() else " - not: " + ", ".join(PackedStringArray(unshown))])
	# --- fuses: found, then slotted into the fuse box at the area's goal
	var fused := false
	for piece: Dictionary in areas:
		var p_info := HiveLayout.info(str(piece.def))
		var spots: Dictionary = p_info.get("spots", {})
		var fuse_event := {}
		for option: Dictionary in p_info.get("events", []):
			if str(option.kind) == "collect" and AreaProps.look_of(option) == "fuse":
				fuse_event = option.duplicate(true)
		if fuse_event.is_empty() or not spots.has("goal") or (spots.get("items", []) as Array).size() < 2:
			continue
		fuse_event.items = range(mini(3, (spots.items as Array).size()))
		piece.event = fuse_event
		var area := int(piece.area_index)
		hive._enter("a%d" % area)
		_wipe_all(game)
		map.set_port("%s_out" % piece.id, false, true)
		put.call(map.points["%s_entry" % piece.id])
		await _idle_frames()
		for spot_index: int in fuse_event.items:
			put.call((piece.origin as Vector3) + (spots.items[spot_index] as Vector3) + Vector3(0.7, 0, 0.0))
			await _idle_frames()
			_use_hive(game)
			await _idle_frames()
		var waiting: bool = bool(run.task.get("slot", false)) and hive.stage == "a%d" % area and not map.door_open("%s_out" % piece.id) and hive.marker.distance_to(HiveAreaRun.free_spot(map, (piece.origin as Vector3) + (spots.goal as Vector3))) < 0.5
		put.call((piece.origin as Vector3) + (spots.goal as Vector3) + Vector3(0.9, 0, 0))
		await _idle_frames()
		var asked: bool = hive.use_key == "g_slot" and hive.use_text.contains("Sicherungen")
		_use_hive(game)
		await _idle_frames()
		fused = waiting and asked and hive.stage == "a%d_out" % area and map.door_open("%s_out" % piece.id) and (run.props.fuse_box.slots as Array).all(func(fuse: Node3D) -> bool: return fuse.visible)
		break
	expect(fused, "Fuses that are found are not enough: the way out opens when they are slotted into the fuse box at the area's goal ([E] Sicherungen einsetzen), and they glow in it then")
	# --- the whole way of a chain in one ask of the path finder (as somebody far behind asks
	# for it): from the lift's twin or the crashed car to the chain's last piece, also where it
	# has to leave a floor by one flight and come back to it by another
	var long_found: Array[String] = []
	for index in range(chains.size()):
		var members: Array = (map.night.pieces as Array).filter(func(piece: Dictionary) -> bool: return int(piece.chain) == index)
		var from: Vector3 = map.points.get("%s_mid" % members[0].id, map.points.get("%s_car" % members[0].id, Vector3.INF))
		var to: Vector3 = map.points.get("%s_entry" % members[members.size() - 1].id, Vector3.INF)
		# (Every door open, as at the end of a night.)
		for id in map.areas:
			map.unlock(str(id), true)
		for door in map.doors:
			if str(door.kind) == "script":
				map.set_door(str(door.name), true, true)
		var whole: PackedVector3Array = map.path_between(from, to)
		if not whole.is_empty() and whole[whole.size() - 1].distance_to(to) < 2.0:
			long_found.append("%s %.0f m" % [chains[index].seam, map._length(whole)])
	expect(long_found.size() == chains.size(), "The path finder finds the whole way of every chain at once, from its lift's twin (or the crashed car) to its last piece - also where it leaves a floor by one flight and comes back to it by another (%s)" % ", ".join(PackedStringArray(long_found)))
	# (A night whose crashed car lies on the floor of the first area after it, with only the
	# emergency stair up and a stairwell down between them: its way leaves that floor and
	# comes back to it, and is found at once all the same.)
	var loop_night := {}
	for seed_value in range(1, 400):
		var candidate := HiveLayout.plan(seed_value)
		var first: Array = (candidate.pieces as Array).filter(func(piece: Dictionary) -> bool: return int(piece.chain) == 0)
		if bool(candidate.crash) and first.size() >= 3 and str(first[1].def) == "treppenhaus" and is_equal_approx((first[2].origin as Vector3).y, (first[0].origin as Vector3).y):
			loop_night = candidate
			break
	var looped := ""
	if not loop_night.is_empty():
		var loop_map := HiveMap.new()
		loop_map.night = loop_night
		loop_map._ready()
		for id in loop_map.areas:
			loop_map.unlock(str(id), true)
		for door in loop_map.doors:
			if str(door.kind) == "script":
				loop_map.set_door(str(door.name), true, true)
		var car: Vector3 = loop_map.points["%s_car" % loop_night.pieces[0].id]
		var area_in: Vector3 = loop_map.points["%s_entry" % loop_night.pieces[2].id]
		var way: PackedVector3Array = loop_map.path_between(car, area_in)
		var highest := -INF
		for spot in way:
			highest = maxf(highest, spot.y)
		if not way.is_empty() and way[way.size() - 1].distance_to(area_in) < 2.0 and highest > car.y + 2.0:
			looped = "seed %d, %.0f m, up to %.1f m over the tunnel" % [int(loop_night.seed), loop_map._length(way), highest - car.y]
		loop_map.free()
	expect(looped != "", "The path finder also finds a way that leaves a floor by one flight and comes back to it by another: from a crashed car up the emergency stair and down a stairwell into the area on the tunnel's floor (%s)" % looped)
	await _sezierlabor_events(game, map, areas)
	# --- a defeat taken up again keeps its night: the same map, not built anew, the chains
	# before the checkpoint behind the squad
	var built := map
	hive.resume_at = "atrium"
	game.start_run()
	await _idle_frames()
	var at_atrium: bool = game.cabin == built and hive.stage in ["atrium", "generator"] and hive.run.on and hive.run.passed.size() == 4 and (game.cabin as HiveMap).layout_key == "all"
	hive.resume_at = "labs"
	game.start_run()
	await _idle_frames()
	expect(at_atrium and game.cabin == built and hive.stage == "labs" and hive.run.on and hive.run.passed.size() == chains.size(), "A night taken up again at a checkpoint is the same night: its map is not built again, and the chains of areas before the checkpoint are not asked for again")
	# --- both arrivals after the ride
	var arrived: Array[String] = []
	for arrival in ["terminal", "absturz"]:
		hive.seed_wanted = int(by_arrival.get(arrival, 1))
		hive.resume_at = ""
		hive.night_fresh = false
		game.start_run()
		await _idle_frames()
		map = game.cabin as HiveMap
		_wipe_all(game)
		put.call(map.points.car_a)
		hive._enter("ride")
		hive.stage_time = 1.7
		await _idle_frames()
		var car: Vector3 = hive.run.car() if arrival == "absturz" else map.points.car_b
		var in_car: bool = player.global_position.distance_to(car) < 7.5
		hive.stage_time = HiveAreaRun.CRASH_AT + 0.1 if arrival == "absturz" else HiveDirector.RIDE_SECONDS + 0.1
		await _idle_frames()
		var wanted := "g_crash" if arrival == "absturz" else "terminal"
		var door := "%s_car" % str(map.night.pieces[0].id) if arrival == "absturz" else "car_b"
		if in_car and hive.stage == wanted and map.door_open(door) and not bool(map.night.classic):
			arrived.append(arrival)
	expect(arrived.size() == 2, "After the station the train either comes in at the terminal as ever or is derailed in the tunnel: the ride ends in the car of that arrival, and its doors open (%s)" % ", ".join(PackedStringArray(arrived)))
	hive.seed_wanted = -2
	hive.resume_at = ""
	# --- the test room: into pieces of the random part, alone
	game.return_to_menu()
	await _idle_frames()
	var visited: Array[String] = []
	for def in [HiveLayout.ARRIVALS[1], HiveLayout.POOL[0], HiveLayout.TRANSITIONS[3], HiveLayout.END]:
		game.sandbox.visit(str(def))
		await _idle_frames()
		var spot: Array = game.sandbox.visit_spot(str(def))
		var here: Dictionary = (game.cabin as HiveMap).piece_at(player.global_position) if game.cabin is HiveMap else {}
		if game.sandbox.on and game.team.is_empty() and not hive.on and not spot.is_empty() and player.global_position.distance_to(spot[0]) < 1.0 and str(here.get("def", "")) == str(def):
			visited.append(str(def))
	var labels := true
	for group: Array in [HiveLayout.ARRIVALS, HiveLayout.POOL, HiveLayout.TRANSITIONS, [HiveLayout.END]]:
		for def in group:
			labels = labels and str(HiveLayout.info(str(def)).get("name", "")) != ""
	game.sandbox.leave_visit()
	await _idle_frames()
	expect(visited.size() == 4 and labels and game.cabin == game.farm and game.sandbox.visit_id == "", "In the test room the pieces of mission two's random part can be walked alone - each has a German name on its button - and back to the farm (%s)" % ", ".join(PackedStringArray(visited)))
	# (v0.94) The forks of the fixed route, each a button of the test room.
	var forked: Array[String] = []
	for fork: Array in Sandbox.OLD_FORKS:
		var fork_id := "%s%s=%s" % [Sandbox.OLD_VISIT, fork[0], fork[1]]
		game.sandbox.visit(fork_id)
		await _idle_frames()
		var fork_map := game.cabin as HiveMap
		var wedged_shut := true
		if fork_map != null:
			for door_name in ["gate_admin_wedged", "gate_atrium_wedged", "villa_dining_wedged", "gate_decon_wedged"]:
				if fork_map.door_of.has(door_name) and fork_map.door_open(door_name):
					wedged_shut = false
		if fork_map != null and str(fork_map.old_route.get(str(fork[0]), "")) == str(fork[1]) and player.global_position.distance_to(fork[3]) < 1.0 and wedged_shut:
			forked.append(fork_id)
	# (And the gates that lead straight into a chain of areas: a night that has each.)
	for gate: String in Sandbox.WALK_LABELS:
		var walk_id := Sandbox.WALK_VISIT + gate
		game.sandbox.visit(walk_id)
		await _idle_frames()
		var walk_map := game.cabin as HiveMap
		var spot: Array = game.sandbox.visit_spot(walk_id)
		if walk_map != null and walk_map.uses_walk(gate) and not spot.is_empty() and player.global_position.distance_to(spot[0]) < 1.0 and walk_map.door_open("walk_" + gate):
			forked.append(walk_id)
		else:
			print("WALK_VISIT %s: map %s uses %s spot %s at %s open %s" % [gate, str(walk_map != null), str(walk_map != null and walk_map.uses_walk(gate)), str(spot), str(player.global_position), str(walk_map != null and walk_map.door_open("walk_" + gate))])
	game.sandbox.leave_visit()
	await _idle_frames()
	expect(forked.size() == Sandbox.OLD_FORKS.size() + Sandbox.WALK_LABELS.size() and game.cabin == game.farm and HiveLayout.old_route(HiveLayout.plan(7)) == HiveLayout.old_route(HiveLayout.plan(7)), "In the test room every fork of mission two's fixed route can be visited as a night has it, its wedged gates shut, and every gate that leads straight into a chain of areas (%d of %d)" % [forked.size(), Sandbox.OLD_FORKS.size() + Sandbox.WALK_LABELS.size()])
	game.return_to_menu()
	await _idle_frames()
	profile.mode = kept_mode
	profile.mission = kept_mission

# ---------------------------------------------------------------- the figures of 2026-10-16

## The figures of 2026-10-16: four more looks of the plain infected (the administration,
## the laboratories, a soldier), the Prowler once it has fed, and the infected sharks of the
## flooded laboratory with their test pool.
## The user's two plain men: a skin for the player, a look for the squad (silent), and the
## two guests who wander about the villa's gallery (VillaGuests).
func _dudes(game: Node3D) -> void:
	var player: Survivor = game.player
	var profile: Profile = game.profile
	var kept_mission: int = profile.mission
	var kept_squad: Array = profile.squad.duplicate()
	var kept_skin: String = profile.skin
	# --- the looks: open from the start, for the player and the squad; the guests unarmed
	var looks := true
	for id in ["dude_shorts", "dude_turtleneck"]:
		looks = looks and Profile.SKINS.has(id) and bool(Profile.SKINS[id].bot) and profile.unlocked(id) and SoldierVisual.LOOKS.has(id) and str(SoldierVisual.LOOKS[id].weapon) == "rifle"
		looks = looks and Radio.bark(id, "kill").is_empty() and Radio.bark(id, "reload").is_empty() and not Radio.NAMES.has(id)
	for id in ["guest_shorts", "guest_turtleneck"]:
		looks = looks and SoldierVisual.LOOKS.has(id) and str(SoldierVisual.LOOKS[id].weapon) == "" and not Profile.SKINS.has(id)
	looks = looks and SoldierVisual.LOOKS.guest_shorts.scene == SoldierVisual.LOOKS.dude_shorts.scene
	profile.wear("dude_turtleneck")
	var worn: bool = profile.skin == "dude_turtleneck" and str(profile.kept().skin) == "dude_turtleneck"
	# The co-op partner is shown in this look (NetLink._skin takes what Profile.SKINS knows).
	game.net._skin("dude_shorts")
	var partner: bool = game.net.partner_skin == "dude_shorts"
	game.net.partner_skin = "main"
	expect(looks and worn and partner, "The two plain men are skins from the start - for the player, seen by a co-op partner, and for the squad, where they have no lines - and unarmed guests")
	# --- the squad in their looks, on the second mission: they come along and keep quiet
	profile.squad = ["dude_shorts", "dude_turtleneck"]
	profile.mission = 2
	game.return_to_menu()
	await frames(2)
	game.team_enabled = true
	game.start_run()
	await frames(3)
	var map := game.cabin as HiveMap
	if map == null:
		expect(false, "The second mission starts with the plain men in the squad")
		profile.mission = kept_mission
		profile.squad = kept_squad
		profile.skin = kept_skin
		return
	var squad: bool = game.team.size() == 2
	var silent := true
	for mate: Teammate in game.team:
		squad = squad and mate.look in ["dude_shorts", "dude_turtleneck"] and mate.visual != null and mate.visual.skeleton.get_bone_count() == 22 and mate.label in ["STRANDTYP", "ROLLKRAGEN"]
		for cue in ["kill", "reload", "rescue", "order_follow", "m2_villa"]:
			silent = silent and not game.bark(mate, mate.look, cue)
	expect(squad and silent and game.hive.on, "With the plain men as the squad the second mission starts, and they say nothing")
	# --- the guests on the gallery
	var guests := map.find_child("VillaGuests", true, false) as VillaGuests
	var two: bool = guests != null and guests.guests.size() == 2
	var bodiless := true
	if guests != null:
		bodiless = guests.find_children("*", "CollisionObject3D", true, false).is_empty()
		for guest in guests.guests:
			var body: SoldierVisual = guest.body
			two = two and body.look in ["guest_shorts", "guest_turtleneck"] and is_equal_approx(body.global_position.y, HiveMap.STOREY_VILLA)
		for mate in game.survivors:
			bodiless = bodiless and not (mate is SoldierVisual)
	# Four minutes on the gallery (the survivor down in the hall, out of their notice): they
	# walk from place to place now and then, stand far more than they walk, never go near
	# the shut doors or the stairs, and stay apart.
	player.global_position = Vector3(0, 0.05, 20.0)
	var moved := 0
	var walking := 0
	var standing := 0
	var clear := true
	var apart := true
	if two:
		var before: Array = [guests.guests[0].body.position, guests.guests[1].body.position]
		for i in range(2400):
			guests._process(0.1)
			for k in range(2):
				var body: SoldierVisual = guests.guests[k].body
				var at := body.position
				if int(guests.guests[k].target) != int(guests.guests[k].spot):
					walking += 1
				else:
					standing += 1
				clear = clear and absf(at.x) < 2.3 and at.z > 9.0 and at.z < 11.0 and absf(absf(at.x) - 3.2) > 0.85
				if at.distance_to(before[k]) > 0.5:
					moved += 1
					before[k] = at
			apart = apart and guests.guests[0].body.position.distance_to(guests.guests[1].body.position) > 0.6
	# The survivor comes up to one of them: he turns to him.
	var turned := false
	if two:
		var guest: Dictionary = guests.guests[0]
		guest.target = guest.spot
		var body: SoldierVisual = guest.body
		player.global_position = body.global_position + Vector3(2.0, 0.0, 0.0)
		for i in range(30):
			guests._process(0.1)
		var to: Vector3 = player.global_position - body.global_position
		turned = absf(angle_difference(body.rotation.y, atan2(-to.x, -to.z))) < 0.15
	expect(two and bodiless and moved >= 4 and standing > 3 * walking and clear and apart and turned, "Two guests wander about the villa's gallery: mostly they stand, now and then they walk to another place between the shut doors, apart, without a body to bump into or shoot, and turn to the survivor when he comes near (moved %d times, %d standing to %d walking; %s)" % [moved, standing, walking, str([two, bodiless, clear, apart, turned])])
	game.return_to_menu()
	await frames(2)
	game.team_enabled = false
	profile.mission = kept_mission
	profile.squad = kept_squad
	profile.skin = kept_skin

func _figures(game: Node3D) -> void:
	var player: Survivor = game.player
	var room: Sandbox = game.sandbox
	game.return_to_menu()
	await frames(2)
	game.team_enabled = false
	game.start_run(true)
	await frames(3)
	room.frozen = false
	_wipe_all(game)
	await wait(0.3)
	# --- the new looks: built like the plain ones, every clip, the women's voices for her
	var built := true
	var told := ""
	for look in ["hive_office", "hive_office2", "hive_lab2", "zombie_soldier"]:
		var one: Infected = game.spawn_enemy("mauler", look)
		one.set_physics_process(false)
		one.position = Vector3(0, 0.05, 30.0)
		var body: InfectedVisual = one.model
		var library: AnimationLibrary = InfectedVisual.libraries[look]
		var good: bool = body.kind == look and body.skeleton.get_bone_count() == 22 and body.rig.arms.size() == 2 and body.rig.legs.size() == 2 and body.rig.spine.size() >= 2 and library.has_animation("run") and library.has_animation("swipe") and library.has_animation("death_back") and library.has_animation("kick") and body.eyes != null and one.spec == Infected.TYPES.mauler
		var thigh: int = body.rig.legs[0].thigh.index
		body.animate(0.3, 3.0)
		var before := body.skeleton.get_bone_pose_rotation(thigh)
		body.animate(0.17, 3.0)
		good = good and before.angle_to(body.skeleton.get_bone_pose_rotation(thigh)) > 0.05
		good = good and (str(one.voices.death) == "death_female") == (look == "hive_office")
		if not good:
			told += look + " "
		built = built and good
		_take_off(game, one)
	expect(built, "Four more looks of the plain infected - a woman and a man of the administration, a scientist, a soldier - have the plain ones' skeleton and every clip, and run on it %s" % told)
	# The soldier now and then on the farm too; never pushing the plain looks out.
	var soldiers := 0
	for i in range(2000):
		if Infected.pick_look(Infected.TYPES.mauler) == "zombie_soldier":
			soldiers += 1
	var always: bool = Infected.pick_look({"visuals": ["normalzombie"], "rare": {"zombie_soldier": 1.0}}) == "zombie_soldier"
	var never: bool = Infected.pick_look({"visuals": ["normalzombie"], "rare": {"zombie_soldier": 0.0}}) == "normalzombie"
	expect(always and never and soldiers > 40 and soldiers < 240 and int((InfectedVisual.KINDS.zombie_soldier as Dictionary).get("mission", 1)) == 1, "On the farm about one plain infected in seventeen is a soldier of the cordon (%d of 2000)" % soldiers)
	# In the second mission each part of the facility brings more of its own people, and
	# all the others still come.
	var hive: HiveDirector = game.hive
	var kept_stage: String = hive.stage
	var shares := {}
	var mixed := true
	var groups := {"admin": ["hive_office", "hive_office2"], "labs": ["hive_lab2", "hive_lab", "hive_scientist", "hive_scientist2"], "security": ["zombie_soldier", "hive_security"], "terminal": ["hive_office", "hive_office2"]}
	for stage in groups:
		hive.stage = str(stage)
		var seen := {}
		var worn := 0
		for i in range(3000):
			var look: String = hive.look_for("mauler")
			if look != "":
				worn += 1
				seen[look] = int(seen.get(look, 0)) + 1
		var own := 0
		for look in groups[stage]:
			own += int(seen.get(look, 0))
		shares[stage] = float(own) / maxf(1.0, worn)
		for look in (HiveDirector.STAFF.below[0] as Array):
			mixed = mixed and float(seen.get(look, 0)) / maxf(1.0, worn) > 0.01
	hive.stage = kept_stage
	expect(mixed and float(shares.admin) > 0.3 and float(shares.labs) > 0.45 and float(shares.security) > 0.35 and float(shares.terminal) < 0.25, "In the facility the offices bring their clerks (%.0f %%), the laboratories their scientists (%.0f %%), the security centre its guards and soldiers (%.0f %%) - and every other look still comes there" % [float(shares.admin) * 100.0, float(shares.labs) * 100.0, float(shares.security) * 100.0])
	# --- the Prowler once it has fed
	var clips := ["idle", "stalk", "trot", "run", "leap", "slash_l", "slash_r", "slam", "bite", "flinch", "stagger", "roar", "death", "turn_l", "turn_r", "pivot_l", "pivot_r", "brake", "shake", "pin", "charge_wind", "charge", "sweep", "spit"]
	face(game, Vector3(0, 0.05, 22.0), PI)
	player.health = 100.0
	# (Frozen, as in the test room: nothing of them runs but the clip that is shown.)
	room.frozen = true
	var whole := true
	var struck := true
	var notes: Array = []
	for look in ["prowler", "prowler_elite"]:
		var beast := game.spawn_enemy("prowler", look) as Prowler
		beast.position = Vector3(0, 0.05, 31.0)
		await frames(3)
		beast.set_physics_process(false)
		beast.position = Vector3(0, 0.05, 31.0)
		beast.model.rotation.y = 0.0
		for flank in beast.flanks:
			flank.position = Vector3(0, flank.height, -flank.along)
		var body := beast.model as ProwlerVisual
		body.state = "stagger"
		body.busy_left = 999.0
		for clip in clips:
			whole = whole and body.player.has_animation(str(clip))
		whole = whole and body.skeleton.get_bone_count() == 66 and body.kind == look
		var misses := 0
		for pose in [["idle", 1.0], ["stalk", 0.3], ["run", 0.2], ["leap", 0.5], ["slash_l", 0.3], ["bite", 0.25], ["pin", 0.4], ["spit", 0.85], ["roar", 0.9], ["sweep", 0.5], ["charge", 0.1], ["slam", 0.47], ["slam", 0.3]]:
			body.player.play(str(pose[0]))
			body.player.seek(float(pose[1]), true)
			body.player.advance(0.0)
			await get_tree().process_frame
			beast.head_box.global_position = body.skull_position()
			await get_tree().physics_frame
			await get_tree().physics_frame
			for point in _skull_skin(body):
				if _crusher_ray(game, player.camera.global_position, point) != "head":
					misses += 1
					if misses <= 3:
						var probe := game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(player.camera.global_position, point + (point - player.camera.global_position).normalized() * 2.0, 1 | 4 | 8, [player.get_rid()]))
						print("SKULL_MISS %s %s point %s zone %s answer %s at %s by %s %s beast %s" % [look, str(pose[0]), str(point), str(beast.head_box.global_position), _crusher_ray(game, player.camera.global_position, point), str(probe.get("position")), str(probe.get("collider")), (probe.get("collider") as Node).get_class() if probe.get("collider") else "", str(beast.global_position)])
		notes.append("%s %d" % [look, misses])
		struck = struck and misses == 0
		# A real shot at the middle of its skull.
		body.player.play("idle")
		body.player.seek(1.0, true)
		body.player.advance(0.0)
		await get_tree().process_frame
		beast.head_box.global_position = body.skull_position()
		await get_tree().physics_frame
		await get_tree().physics_frame
		var aim: Vector3 = _skull_skin(body)[0]
		player.camera.look_at(aim)
		player.shot_cooldown = 0.0
		player.reload_left = 0.0
		player.ammo = 30
		var health_before: float = beast.health
		player.shoot()
		struck = struck and beast.health < health_before and game.hud.hit_is_head
		if look == "prowler_elite":
			whole = whole and body.size > ProwlerVisual.SIZE and beast.flanks[0].along > 0.66
		_take_off(game, beast)
		game.boss = null
		await frames(2)
	player.camera.rotation = Vector3.ZERO
	room.frozen = false
	expect(whole and not HiveProwler.fed(0, false) and not HiveProwler.fed(9, false) and HiveProwler.fed(0, true), "The mutated Prowler: his model on the Prowler's own skeleton with all 24 clips, a little bigger; it comes so only in the last fight, never on a visit before it")
	expect(struck, "Rays at the visible skull of both Prowlers - its middle, front, top and sides - strike the head's zone in twelve clips, and a shot there counts in the head (misses: %s)" % ", ".join(PackedStringArray(notes)))
	# --- the sharks: their pool, and a shark that never leaves its water
	var made: Array = room.spawn("shark1")
	var pool: SharkPool = room.pool
	var water: SharkWater = pool.water
	var shark: Shark = made[0] if made.size() == 1 else null
	expect(shark != null and shark.kind == "shark" and shark.water == water and water.holds(shark.global_position, 0.3) and player.global_position.distance_to(pool.arrival) < 1.0 and shark.model is SharkVisual and (shark.model as SharkVisual).player.has_animation("lunge"), "The test room has a shark pool: a click takes the survivor there and puts a shark into its water")
	for node in game.enemies.get_children():
		if node != shark and node is Infected:
			_take_off(game, node as Infected)
	var kept := true
	var hunger := 0
	for i in range(600):
		await get_tree().physics_frame
		kept = kept and water.over(shark.global_position) and shark.global_position.y <= water.surface + 0.25 and shark.global_position.y >= water.bottom
		if shark.lunges > 0 or shark.bites > 0:
			hunger += 1
	var shown := absf((water.surface - shark.global_position.y) - shark._cruise_depth()) < 0.2
	expect(kept and hunger == 0 and shown, "The shark swims in its water and never leaves it, its fin above the surface, and leaves alone who stands back from the edge")
	# Behind one of the railings that are left nobody is taken.
	var hx: float = SharkPool.BASIN.x * 0.5
	var hz: float = SharkPool.BASIN.y * 0.5
	face(game, SharkPool.AT + Vector3(-hx + 3.0, 0.1, -hz - 0.6), PI)
	for i in range(600):
		await get_tree().physics_frame
		if shark.lunges > 0 or shark.bites > 0:
			hunger += 1
	expect(hunger == 0 and not shark._open_to(player), "Behind a railing at the edge the shark cannot reach him")
	# At an open edge: the warning, then the lunge and the bite.
	room.god = false
	player.health = 100.0
	face(game, SharkPool.AT + Vector3(4.0, 0.1, -hz - 0.6), PI)
	var told_first := false
	var told_for := 0
	var waked := false
	var bit := false
	for i in range(1200):
		await get_tree().physics_frame
		player.health = maxf(player.health, 60.0)
		if shark.mode == "tell":
			told_for += 1
			told_first = told_first or shark.bites == 0
			waked = waked or shark.wake.emitting
		if shark.bites > 0:
			bit = true
			break
	var hurt: bool = player.health < 100.0
	room.god = true
	expect(bit and told_first and told_for >= int(Shark.TELL * 50.0) and waked and shark.lunges >= 1 and hurt and water.over(shark.global_position), "At an open edge it gives warning - its fin turns to him and comes on with a wake for %.1f s - then lunges out of the water and bites; its body stays in the water" % (told_for / 60.0))
	# In the water it seizes him and drags him off; three presses of [E] free him.
	var bottom: float = water.bottom + 0.1
	player.global_position = Vector3(SharkPool.AT.x + 4.0, bottom, SharkPool.AT.z)
	player.velocity = Vector3.ZERO
	shark.rest_left = 0.0
	var seized := false
	var stand := player.global_position
	for i in range(900):
		await get_tree().physics_frame
		if player.clung_by == shark:
			seized = true
			break
		# He stands where he is (the body of the shark brushing past does not shove him off).
		player.global_position = Vector3(stand.x, player.global_position.y, stand.z)
		player.velocity = Vector3(0, player.velocity.y, 0)
	if not seized:
		print("SEIZE_MISS mode=%s prey=%s in_water=%s rest=%.1f shark=%s player=%s over=%s" % [shark.mode, str(shark.prey), str(shark.in_water(player)), shark.rest_left, str(shark.global_position), str(player.global_position), str(water.over(player.global_position))])
	var held_at := player.global_position
	await frames(60)
	var dragged := player.global_position.distance_to(held_at)
	shark.shake()
	shark.shake()
	var still_held: bool = player.clung_by == shark
	shark.shake()
	expect(seized and still_held and player.clung_by == null and dragged > 0.3 and shark.mode == "dive", "Who is in the deep water it seizes and drags off (%.1f m); three presses of [E] shake it off" % dragged)
	face(game, pool.arrival, PI)
	# Shots: what lies deep is hardly hurt; at the surface it takes them, and it can be killed.
	shark.set_physics_process(false)
	var at := water.inside(Vector3(SharkPool.AT.x + 3.0, 0, SharkPool.AT.z - 2.0), 1.0)
	shark.global_position = Vector3(at.x, water.bottom + 0.5, at.z)
	var deep_before: float = shark.health
	shark.receive_hit(100.0, Vector3.FORWARD)
	var deep_took: float = deep_before - shark.health
	shark.global_position = Vector3(at.x, water.surface - shark._cruise_depth(), at.z)
	shark._place_shape()
	shark.head_box.global_position = shark.model.skull_position()
	var top_before: float = shark.health
	shark.receive_hit(100.0, Vector3.FORWARD)
	var top_took: float = top_before - shark.health
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.camera.look_at(shark.global_position + Vector3(0, 0.25, 0))
	player.shot_cooldown = 0.0
	player.reload_left = 0.0
	player.ammo = 30
	var shot_before: float = shark.health
	player.shoot()
	var shot_took: float = shot_before - shark.health
	shark.set_physics_process(true)
	shark.receive_hit(99999.0, Vector3.FORWARD)
	var killed: bool = shark.dead and not shark.is_in_group("infected")
	await wait(4.5)
	var sunk: bool = is_instance_valid(shark) and water.over(shark.global_position) and shark.global_position.y < water.bottom + 0.8
	player.camera.rotation = Vector3.ZERO
	expect(deep_took <= 100.0 * Shark.SHOT_LEAST + 0.01 and top_took > 80.0 and shot_took > 0.0 and killed and sunk, "Through deep water a shot does little (%.0f of 100), at the surface it tells (%.0f), a real shot strikes it, and it can be killed: it sinks to the bottom" % [deep_took, top_took])
	room.clear()
	await frames(2)
	game.return_to_menu()
	await frames(2)

## Points of the visible skull of a Prowler: the middle of the skin that only its head
## joint moves, and halfway from there to the furthest such skin in front, on top and at
## either side - carried by the pose it has now, as the graphics card carries them.
func _skull_skin(body: ProwlerVisual) -> Array[Vector3]:
	var skel: Skeleton3D = body.skeleton
	var inst: MeshInstance3D = body.mesh_instance
	var skin: Skin = inst.skin
	var head := skel.find_bone("Bone_019")
	# The skull is what the head joint and the joints below it (the jaw, the throat) move.
	var mats: Array[Transform3D] = []
	var in_head: Array[bool] = []
	for i in range(skin.get_bind_count()):
		var which := skin.get_bind_bone(i)
		if which < 0:
			which = skel.find_bone(skin.get_bind_name(i))
		mats.append(skel.global_transform * skel.get_bone_global_pose(which) * skin.get_bind_pose(i))
		var up := which
		while up >= 0 and up != head:
			up = skel.get_bone_parent(up)
		in_head.append(up == head)
	var arrays: Array = inst.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per: int = bones.size() / verts.size()
	var points: Array[Vector3] = []
	for v in range(verts.size()):
		var share := 0.0
		var at := Vector3.ZERO
		for k in range(per):
			var weight: float = weights[v * per + k]
			if weight <= 0.0:
				continue
			var bind: int = bones[v * per + k]
			at += (mats[bind] * verts[v]) * weight
			if in_head[bind]:
				share += weight
		if share >= 0.95:
			points.append(at)
	var middle := Vector3.ZERO
	for point in points:
		middle += point
	middle /= maxf(1.0, points.size())
	var out: Array[Vector3] = [middle]
	var toward := (body.get_viewport().get_camera_3d().global_position - middle) if body.get_viewport().get_camera_3d() != null else Vector3.BACK
	for axis in [Vector3(toward.x, 0, toward.z).normalized(), Vector3.UP, Vector3.RIGHT, Vector3.LEFT]:
		var far := middle
		var best := -INF
		for point in points:
			var reach: float = (point - middle).dot(axis)
			if reach > best:
				best = reach
				far = point
		out.append(middle.lerp(far, 0.5))
	return out

# ---------------------------------------------------------------- the squad across levels

## The squad across levels (after v0.63: "vor allem mit dem Folgen haben die dann
## Probleme ... im Sezierlabor"). In the dissection laboratory the survivor goes from its
## pit up to the hall and the gallery and down again, and every time he stops both
## companions are with him on his floor; no flight anywhere has an edge at its ends that a
## body does not get over (and where one is, a companion steps up); a freight lift waits until the squad is in; a
## companion cut off from him turns up near him, but never where he sees it.
## (The survivor is walked along the path finder's ways, as scripts/squad_check.gd walks
## him, which measures the same in every place with several levels.)
func _squad_levels(game: Node3D) -> void:
	var player: Survivor = game.player
	var hive: HiveDirector = game.hive
	var profile: Profile = game.profile
	var kept_mode: String = profile.mode
	var kept_mission: int = profile.mission
	profile.mode = "story"
	profile.mission = 2
	game.team_enabled = true
	hive.seed_wanted = -4
	hive.night = {}
	hive.night_fresh = false
	hive.resume_at = "labs"
	game.start_run()
	await _idle_frames()
	var map := game.cabin as HiveMap
	var helper = load("res://scripts/squad_check.gd").new()
	add_child(helper)
	helper.game = game
	helper.map = map
	helper.player = player
	helper.mates = game.team.duplicate()
	for mate: Teammate in helper.mates:
		helper.stats[mate.label] = helper._fresh()
	# Nobody comes while the squad is watched: no stages (physics), no pressure of the night
	# (the director's _process sends infected, which knocked companions down before the lift
	# check now and then), no Prowler.
	hive.set_physics_process(false)
	hive.set_process(false)
	hive.prowl.end()
	hive.prowl.set_process(false)
	helper._calm()
	for mate: Teammate in helper.mates:
		if mate.down:
			mate.revive(true)
	player.set_physics_process(false)
	for id in map.areas:
		map.unlock(str(id), true)
	for door in map.doors:
		if str(door.kind) == "script":
			map.set_door(str(door.name), true, true)
	for name in map.areal_signs:
		map.set_port(str(name), true, true)
	Engine.time_scale = 4.0
	# --- the dissection laboratory, from the pit to the gallery and back
	var lab: Dictionary = {}
	for piece: Dictionary in map.night.pieces:
		if str(piece.def) == "sezierlabor":
			lab = piece
	var spots: Array = helper._piece_spots(lab) if not lab.is_empty() else []
	var heights := {}
	for spot: Vector3 in spots:
		heights[snappedf(spot.y, 0.1)] = true
	var with_him := 0
	var legs := 0
	var lost: Array[String] = []
	if spots.size() >= 4:
		helper._put_all(spots[0])
		for mate: Teammate in helper.mates:
			mate.order = "follow"
		await helper._wait_for(2.0)
		for k in range(1, spots.size()):
			await helper._walk_to(spots[k])
			legs += 1
			var spent := 0.0
			var near_all := false
			while spent < 15.0 and not near_all:
				await get_tree().physics_frame
				spent += get_physics_process_delta_time()
				helper._watch(get_physics_process_delta_time())
				near_all = helper.mates.all(func(mate: Teammate) -> bool: return helper._near(mate))
			if near_all:
				with_him += 1
			else:
				var away: Array[String] = []
				for mate: Teammate in helper.mates:
					if not helper._near(mate):
						away.append("%s at %s (path %d at %d to %s, following %s, lost %.0f s, queued %.1f)" % [mate.label, str(mate.global_position.snapped(Vector3.ONE * 0.1)), mate.path.size(), mate.path_index, str(mate.path[mate.path.size() - 1].snapped(Vector3.ONE * 0.1)) if mate.path.size() > 0 else "-", str(mate.following), mate.lost_for, mate.queued_for])
				lost.append("%s (%s)" % [str((spots[k] as Vector3).snapped(Vector3.ONE * 0.1)), ", ".join(PackedStringArray(away))])
	var seen_jumps := 0
	for mate: Teammate in helper.mates:
		seen_jumps += int(helper.stats[mate.label].seen)
	expect(legs >= 8 and heights.size() >= 3 and with_him == legs and seen_jumps == 0, "In the dissection laboratory the companions follow the survivor over all its heights - the pit, the hall, the gallery - and are with him on his floor every time he stops (%d of %d stops, %d heights)%s" % [with_him, legs, heights.size(), "" if lost.is_empty() else " - not at: " + ", ".join(PackedStringArray(lost.slice(0, 4)))])
	# --- the flights: no edge at either end of any of them (in the areas, the transitions and
	# the old map) that a body of a companion's size does not get over by itself - and the
	# step-up still lifts it over such an edge where one is (here a sill laid for the check)
	var lips: Array = map.flight_lips()
	var stuck_on: Array[String] = []
	var walker := _capsule_body(map)
	for index in range(map.stairs.size()):
		var points: PackedVector3Array = map.stairs[index].points
		for way in ["up", "down"]:
			var route := points.duplicate()
			if way == "down":
				route.reverse()
			if not await _walk_body(walker, route, false):
				stuck_on.append("%d %s at %s" % [index, way, str(walker.global_position.snapped(Vector3.ONE * 0.1))])
	expect(lips.is_empty() and stuck_on.is_empty(), "No flight of the night - in the areas, the transitions, the old facility - has an edge at its head or its foot higher than a body steps over: the floor meets the top step flush, and a body of a companion's size walks up and down every one of them without help (%d flights%s%s)" % [map.stairs.size(), "" if lips.is_empty() else ", edges at " + ", ".join(PackedStringArray(lips.map(func(lip: Dictionary) -> String: return "%d (%.2f m)" % [int(lip.index), float(lip.height)]))), "" if stuck_on.is_empty() else ", stuck: " + ", ".join(PackedStringArray(stuck_on))])
	var floor_at: Vector3 = map.points.terminal
	var sill := StaticBody3D.new()
	var sill_shape := CollisionShape3D.new()
	var sill_box := BoxShape3D.new()
	sill_box.size = Vector3(3.0, 0.12, 0.3)
	sill_shape.shape = sill_box
	sill.add_child(sill_shape)
	map.add_child(sill)
	sill.global_position = floor_at + Vector3(0, 0.06, -2.0)
	await get_tree().physics_frame
	var over_sill := []
	for helped in [false, true]:
		var ok: bool = await _walk_body(walker, PackedVector3Array([floor_at, floor_at + Vector3(0, 0, -4.0)]), helped)
		over_sill.append(ok)
	sill.queue_free()
	walker.queue_free()
	expect(not over_sill[0] and over_sill[1], "Where an edge is all the same (a sill of 0.12 m), a companion steps up onto it by itself, which its round foot alone does not do (without: %s, with: %s)" % ["over" if over_sill[0] else "stuck", "over" if over_sill[1] else "stuck"])
	# --- a freight lift waits for the squad: both walk in before its door shuts
	var boarded := ""
	var lift_note := ""
	var chain_index := -1
	for k in range((map.night.chains as Array).size()):
		if str(map.night.chains[k].out) != "":
			chain_index = k
			break
	if chain_index >= 0:
		var id := str(map.night.chains[chain_index].out)
		var mid: Vector3 = map.points["lift_%s_mid" % id]
		var out: Vector2 = HiveCore.OUT[int(HiveLayout.LIFTS[id].door)]
		var cell := map.nearest_cell(mid + Vector3(out.x, 0, out.y) * 9.0, map.level_of(mid + Vector3(0, 0.3, 0)))
		# (Companions knocked down earlier in the level are stood up first, nobody else is about,
		# and he sets off only once both stand with him: this is about boarding.)
		helper._calm()
		for mate: Teammate in helper.mates:
			if mate.down:
				mate.revive(true)
			mate.order = "follow"
		helper._put_all(Vector3(cell.x * CabinMap.CELL, mid.y, cell.y * CabinMap.CELL))
		var settled := 0.0
		while settled < 20.0 and not helper.mates.all(func(mate: Teammate) -> bool: return not mate.down and helper._near(mate)):
			await get_tree().physics_frame
			settled += get_physics_process_delta_time()
			helper._watch(get_physics_process_delta_time())
		await helper._wait_for(0.5)
		var run: HiveAreaRun = hive.run
		hive.stage = "c%d_lift" % chain_index
		run.enter("c%d_lift" % chain_index)
		await helper._walk_to(mid)
		var cabin: Rect2 = map.room_of["lift_%s" % id].outer
		var spent := 0.0
		var inside := 0
		var waited := false
		while not run.ride.is_empty() and str(run.ride.get("phase", "")) == "wait" and spent < 20.0:
			inside = 0
			for mate: Teammate in helper.mates:
				if cabin.grow(0.3).has_point(Vector2(mate.global_position.x, mate.global_position.z)):
					inside += 1
			waited = waited or bool(run.ride.get("boarding", false))
			run.update(get_physics_process_delta_time())
			await get_tree().physics_frame
			spent += get_physics_process_delta_time()
			helper._watch(get_physics_process_delta_time())
		# (Whether it had to wait: they may have come in with him.)
		if str(run.ride.get("phase", "")) == "ride" and inside == helper.mates.size():
			boarded = "%s, %.1f s%s" % [id, spent, ", it waited for them" if waited else ", they came in with him"]
		else:
			lift_note = "phase %s, %d of %d in, waited %s, %.1f s, down %s" % [str(run.ride.get("phase", "-")), inside, helper.mates.size(), str(waited), spent, str(helper.mates.map(func(mate: Teammate) -> bool: return mate.down))]
		if not run.ride.is_empty():
			run.ride.left = 0.01
			run.update(0.02)
	expect(boarded != "", "A freight lift with the survivor in it waits for the squad (Wartet auf das Team): both companions walk into the cabin before its door shuts (%s)" % (boarded if boarded != "" else lift_note))
	# --- far behind: it is not put next to him while he looks its way; when he turns away
	# it turns up near him, behind him, where he does not see it. (It is held where it is
	# meanwhile - only its way of coming back, Teammate._rejoin, runs.)
	var hidden_return := false
	var stayed_while_seen := false
	var mate0: Teammate = helper.mates[0]
	helper._put_all(map.points.terminal)
	await helper._wait_for(1.0)
	var here := player.global_position
	var far_spot := Vector3.INF
	var level := map.level_of(here + Vector3(0, 0.3, 0))
	for angle_step in range(36):
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * angle_step / 36.0)
		for reach: float in [46.0, 43.0, 40.0]:
			var cell := map.nearest_cell(here + dir * reach, level)
			var spot := Vector3(cell.x * CabinMap.CELL, here.y, cell.y * CabinMap.CELL)
			var query := PhysicsRayQueryParameters3D.create(here + Vector3(0, 1.6, 0), spot + Vector3(0, 1.0, 0), 1)
			if spot.distance_to(here) > Teammate.LOST_REACH + 1.0 and spot.distance_to(here + dir * reach) < 1.5 and get_viewport().world_3d.direct_space_state.intersect_ray(query).is_empty():
				far_spot = spot
				break
		if far_spot != Vector3.INF:
			break
	if far_spot != Vector3.INF:
		var look := far_spot - here
		player.rotation.y = atan2(-look.x, -look.z)
		mate0.set_physics_process(false)
		mate0.global_position = far_spot + Vector3(0, 0.05, 0)
		var spent := 0.0
		while spent < 2.0:
			await get_tree().physics_frame
			spent += get_physics_process_delta_time()
			mate0._rejoin(get_physics_process_delta_time(), player, true)
		stayed_while_seen = mate0.global_position.distance_to(far_spot) < 0.5
		player.rotation.y += PI
		spent = 0.0
		while spent < 2.0 and mate0.global_position.distance_to(far_spot) < 4.0:
			await get_tree().physics_frame
			spent += get_physics_process_delta_time()
			mate0._rejoin(get_physics_process_delta_time(), player, true)
		hidden_return = mate0.global_position.distance_to(player.global_position) < 10.0 and not mate0._seen_by(player, mate0.global_position)
		mate0.set_physics_process(true)
	expect(far_spot != Vector3.INF and stayed_while_seen and hidden_return, "A companion left far behind (%.0f m) is not put next to the survivor while he looks its way; when he turns away it turns up near him, behind him, where he does not see it (in sight: %s, after he turned: %s)" % [far_spot.distance_to(here) if far_spot != Vector3.INF else 0.0, "it stayed" if stayed_while_seen else "it jumped", "behind him" if hidden_return else "not back"])
	Engine.time_scale = 1.0
	helper.queue_free()
	hive.prowl.set_process(true)
	hive.set_process(true)
	hive.set_physics_process(true)
	player.set_physics_process(true)
	hive.seed_wanted = -2
	hive.resume_at = ""
	game.return_to_menu()
	await _idle_frames()
	game.team_enabled = false
	profile.mode = kept_mode
	profile.mission = kept_mission

## A body of a companion's size (Teammate: a capsule 0.3 m round, 1.75 m tall) on the
## map, for walking it over flights and edges.
func _capsule_body(map: Node3D) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 1 | 4 | 16
	body.floor_snap_length = 0.3
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.75
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = 0.88
	body.add_child(shape)
	map.add_child(body)
	return body

## Walks a body from point to point as a companion moves (straight at the next one; with
## `helped` its step-up too). True if it got to the last one.
func _walk_body(body: CharacterBody3D, route: PackedVector3Array, helped: bool) -> bool:
	body.global_position = route[0] + Vector3(0, 0.05, 0)
	body.velocity = Vector3.ZERO
	await get_tree().physics_frame
	var at := 1
	var still := 0.0
	var last := body.global_position
	while at < route.size():
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		var to := route[at] - body.global_position
		if Vector2(to.x, to.z).length() < 0.35:
			at += 1
			continue
		var dir := Vector3(to.x, 0, to.z).normalized()
		body.velocity = Vector3(dir.x * 4.6, 0.0 if body.is_on_floor() else body.velocity.y - 22.0 * dt, dir.z * 4.6)
		body.move_and_slide()
		if helped:
			Teammate.step_up(body, dir)
		if body.global_position.distance_to(last) > 0.25:
			last = body.global_position
			still = 0.0
		else:
			still += dt
		if still > 1.0:
			return false
	return true

## What came with fp-feel: health that comes back by itself, the throwable seen in the hand
## (the right one, its name where the ammunition is), and throwables to be found in the
## second mission.
func _fp_feel(game: Node3D) -> void:
	var player: Survivor = game.player
	game.profile.mission = 1
	game.profile.mode = "story"
	game.team_enabled = false
	game.start_run()
	game.set_process(false)
	game.mission.plain()
	game.preparation_left = 9999.0
	await frames(3)
	# --- health comes back after REGEN_DELAY seconds without a hit, up to REGEN_CAP
	player.health = 41.0
	player.receive_damage(1.0)
	var hit_at: float = player.health
	await frames(int(Survivor.REGEN_DELAY * 60.0) - 30)
	var waited: bool = is_equal_approx(player.health, hit_at) and not player.regenerating
	await frames(90)
	var rising: bool = player.health > hit_at + Survivor.REGEN_RATE * 0.5 and player.regenerating
	# (A hit stops it at once.)
	var before_hit: float = player.health
	player.receive_damage(2.0)
	await frames(30)
	var stopped: bool = is_equal_approx(player.health, before_hit - 2.0) and not player.regenerating
	player.health = Survivor.REGEN_CAP - 1.0
	player.regen_wait = 0.0
	await frames(60)
	var capped: bool = is_equal_approx(player.health, Survivor.REGEN_CAP) and not player.regenerating
	# (Not while down.)
	player.health = 20.0
	player.regen_wait = 0.0
	player.down = true
	await frames(60)
	var not_down: bool = is_equal_approx(player.health, 20.0)
	player.down = false
	player.health = 100.0
	await frames(2)
	var full_stays: bool = is_equal_approx(player.health, 100.0) and not player.regenerating
	expect(waited and rising and stopped and capped and not_down and full_stays and Survivor.REGEN_CAP < 100.0, "After %d s without a hit health comes back, %.1f a second up to %d - a hit stops it at once, and it does not while down" % [int(Survivor.REGEN_DELAY), Survivor.REGEN_RATE, int(Survivor.REGEN_CAP)])
	# --- the throwable in the hand: each its own, the one chosen, its name where the ammunition is
	for kind in Survivor.THROWABLES:
		player.items[kind] = 1
	player.throw_kind = ""
	player.throw_in_hand = false
	player.last_throw = "grenade"
	var shapes := {}
	var right := true
	for k in range(Survivor.THROWABLES.size()):
		player.select_throwable()
		await frames(3)
		var held := str(player.throw_kind)
		var model: Node3D = player.throw_model
		var prop: Node3D = model.get_node_or_null("Prop") if model != null else null
		game.hud._process(0.05)
		right = right and model != null and model.visible and str(model.get_meta("kind", "")) == held and prop != null and prop.get_child_count() >= 2 and game.hud.reserve_label.text == Survivor.item_label(held) and game.hud.ammo_label.text == "1" and not player.weapon.visible
		# (What a model is made of tells them apart.)
		var made: Array = []
		for part in prop.get_children():
			made.append("%s:%s" % [(part as MeshInstance3D).mesh.get_class(), str(((part as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.to_html(false))])
		shapes[held] = ",".join(PackedStringArray(made))
	var each_own: bool = shapes.size() == Survivor.THROWABLES.size()
	for a: String in shapes:
		for b: String in shapes:
			each_own = each_own and (a == b or shapes[a] != shapes[b])
	# A weapon's key puts it away again.
	player._select_slot(1)
	await frames(3)
	var away: bool = player.throw_kind == "" and player.weapon.visible
	# The mine's key (B) takes it in the hand too before it is set down.
	player.ready_throw("claymore")
	await frames(3)
	var mine_held: bool = player.throw_kind == "claymore" and player.throw_model != null and str(player.throw_model.get_meta("kind", "")) == "claymore" and player.throw_model.visible
	player.put_away()
	await frames(2)
	expect(right and each_own and away and mine_held, "Key 4 takes the chosen throwable in the hand - each its own model, the one shown being the one chosen, its name and count where the ammunition is shown -, a weapon's key puts it away, and the mine's key shows the mine in the hand first")
	# --- throwables to be found in the second mission
	var kept_mission: int = game.profile.mission
	game.profile.mission = 2
	game.intro_skipped = true
	game.hive.seed_wanted = 4242
	game.start_run()
	game.set_process(false)
	await frames(30)
	var finds: HiveFinds = game.hive.finds
	var map: Node3D = game.hive.map
	var one: Array = HiveFinds.deal(map, 1234)
	var again: Array = HiveFinds.deal(map, 1234)
	var other: Array = HiveFinds.deal(map, 98765)
	var same := one.size() == again.size()
	for i in range(mini(one.size(), again.size())):
		same = same and (one[i].at as Vector3).is_equal_approx(again[i].at) and str(one[i].kind) == str(again[i].kind)
	var differs := one.size() != other.size()
	for i in range(mini(one.size(), other.size())):
		differs = differs or not (one[i].at as Vector3).is_equal_approx(other[i].at)
	var spaced := true
	var kinds := {}
	for a: Dictionary in one:
		kinds[str(a.kind)] = true
		for b: Dictionary in one:
			if a != b:
				spaced = spaced and (a.at as Vector3).distance_to(b.at) >= HiveFinds.SPACING
		for door: Dictionary in map.doors:
			if Vector2((door.pos as Vector3).x - (a.at as Vector3).x, (door.pos as Vector3).z - (a.at as Vector3).z).length() < 2.2 and int(door.level) == map.level_of((a.at as Vector3) + Vector3(0, 0.3, 0)):
				spaced = false
	var handful: bool = one.size() >= 4 and one.size() <= HiveFinds.COUNT and kinds.size() >= 2
	# The night's finds lie there, glinting; one is taken with [E] while it is aimed at.
	finds.begin(1234)
	await frames(30)
	var laid: bool = finds.finds.size() == one.size()
	for find: Dictionary in finds.finds:
		laid = laid and is_instance_valid(find.node) and (find.node as Node3D).get_node_or_null("Glint") != null
	var first: Dictionary = finds.finds[0]
	var kind := str(first.kind)
	player.items[kind] = 0
	var stand: Vector3 = (first.at as Vector3) + Vector3(sin(float(first.yaw)), 0, cos(float(first.yaw))) * 1.5
	var free_side := 0.0
	for turn in range(8):
		var try: Vector3 = (first.at as Vector3) + Vector3(1.5, 0, 0).rotated(Vector3.UP, turn * PI * 0.25)
		var gap: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create((first.at as Vector3) + Vector3(0, 0.6, 0), try + Vector3(0, 1.6, 0), 1))
		var room: float = 9.0 if gap.is_empty() else (gap.position as Vector3).distance_to(first.at)
		if room > free_side:
			free_side = room
			stand = try
	face(game, stand + Vector3(0, 0.05, 0), 0.0)
	await frames(3)
	player.camera.look_at((first.at as Vector3) + Vector3(0, 0.45, 0))
	await frames(10)
	var asks: bool = game.interaction_prompt().contains(str(Survivor.GOODS[kind].label)) and game.interaction_prompt().contains("[E]") and game.focused_object() == first.node
	game.interact()
	await frames(2)
	var taken: bool = int(player.items[kind]) == 1 and bool(first.taken) and not is_instance_valid(first.node)
	# Pockets that are full leave a find where it is.
	var second: Dictionary = finds.finds[1]
	var kind2 := str(second.kind)
	player.items[kind2] = int(Survivor.GOODS[kind2].max)
	second.seen = true
	var marked: bool = finds.seen_spots().has(second.at) or player.global_position.distance_to(second.at) >= HiveFinds.MARK_REACH
	face(game, (second.at as Vector3) + Vector3(1.5, 0.05, 0), 0.0)
	await frames(3)
	player.camera.look_at((second.at as Vector3) + Vector3(0, 0.45, 0))
	await frames(5)
	var full_prompt: String = game.interaction_prompt()
	finds.use()
	var left_there: bool = not bool(second.taken) and int(player.items[kind2]) == int(Survivor.GOODS[kind2].max)
	expect(same and differs and spaced and handful and laid and asks and taken and left_there and marked, "Mission two lays a handful of throwables out each night, the same for the same night and others for another, apart and out of the doorways; each glints, is taken with [E] while aimed at, and stays where it is while the pockets are full (%d finds: %s; prompt %s / %s)" % [one.size(), str(kinds.keys()), str(asks), full_prompt])
	game.hive.seed_wanted = -2
	game.profile.mission = kept_mission
	game.start_run()
	await frames(3)

# ---------------------------------------------------------------- the villa's pictures

## His pictures on the villa's walls (after v0.69): every place on a wall has a picture in a
## frame made for it, none twice in a night, Noah's photograph over the salon's fire; another
## night hangs others, the same night the same (also on the other side of a co-op night); the
## frames lie flat on their walls and nothing stands in front of them.
func _villa_pictures(game: Node3D) -> void:
	var profile: Profile = game.profile
	var kept_mission: int = profile.mission
	var kept_mode: String = profile.mode
	profile.mode = "story"
	profile.mission = 2
	game.intro_skipped = true
	game.start_run()
	await frames(4)
	var map := game.cabin as HiveMap
	var pictures: VillaPictures = map.pictures
	var ids: Array = pictures.spots.map(func(spot: Dictionary) -> String: return str(spot.id))
	# --- the choice, from the seeds of many nights
	var faults: Array[String] = []
	var sets := {}
	for night_seed in range(1, 61):
		var chosen := VillaPictures.choose(ids, night_seed)
		var again := VillaPictures.choose(ids, night_seed)
		if str(chosen) != str(again):
			faults.append("%d: another choice the second time" % night_seed)
		if chosen.size() != ids.size():
			faults.append("%d: %d of %d places" % [night_seed, chosen.size(), ids.size()])
		var seen := {}
		for spot_id in chosen:
			if seen.has(chosen[spot_id]):
				faults.append("%d: %s twice" % [night_seed, str(chosen[spot_id])])
			seen[chosen[spot_id]] = true
		if str(chosen.get(VillaPictures.BOYS_SPOT, "")) != "die_boys":
			faults.append("%d: not the boys over the fire" % night_seed)
		var others: Array = chosen.values()
		others.sort()
		sets[str(others)] = true
	expect(ids.size() >= 15 and VillaPictures.available().size() == VillaPictures.CATALOG.size() and faults.is_empty() and sets.size() >= 55, "Every night hangs a picture in every one of the villa's %d places, no picture twice, Noah's photograph over the salon's fire - and others from night to night (%d different choices in 60 nights), the same again for the same night (as a guest of a co-op night builds it)%s" % [ids.size(), sets.size(), "" if faults.is_empty() else " - " + ", ".join(PackedStringArray(faults.slice(0, 4)))])
	# --- what hangs: in a frame of its own proportions, within its place
	var framed: Array[String] = []
	var wrong: Array[String] = []
	for spot: Dictionary in pictures.spots:
		var entry: Dictionary = pictures.hung.get(str(spot.id), {})
		if entry.is_empty() or not is_instance_valid(entry.node):
			wrong.append("%s: empty" % str(spot.id))
			continue
		var node: Node3D = entry.node
		var texture := pictures.texture_of(str(entry.picture))
		var picture: Vector2 = node.get_meta("picture")
		var size: Vector2 = node.get_meta("size")
		var ratio := float(texture.get_width()) / float(texture.get_height())
		var canvas := node.get_node_or_null("Leinwand") as MeshInstance3D
		var frame := node.get_node_or_null("Rahmen") as MeshInstance3D
		if canvas == null or frame == null or (frame.mesh as ArrayMesh).get_surface_count() < 2:
			wrong.append("%s: no frame or no canvas" % str(spot.id))
		elif absf(picture.x / picture.y - ratio) > 0.01 * ratio or size.x > float(spot.wide) + 0.001 or size.y > float(spot.tall) + 0.001:
			wrong.append("%s: %s in %.2f x %.2f" % [str(spot.id), str(size), float(spot.wide), float(spot.tall)])
		else:
			framed.append(str(entry.style))
	var styles := {}
	for style in framed:
		styles[style] = true
	expect(wrong.is_empty() and framed.size() == pictures.spots.size() and styles.size() >= 3, "Every picture hangs in a frame made for it - in its own proportions, within its place on the wall - in a style that suits it (%s)%s" % [", ".join(PackedStringArray(styles.keys())), "" if wrong.is_empty() else " - " + ", ".join(PackedStringArray(wrong.slice(0, 4)))])
	# --- flat on the wall, nothing in front of it
	await frames(3)
	var space := map.get_world_3d().direct_space_state
	var off_wall: Array[String] = []
	for spot: Dictionary in pictures.spots:
		var entry: Dictionary = pictures.hung.get(str(spot.id), {})
		if entry.is_empty():
			continue
		var node: Node3D = entry.node
		var size: Vector2 = node.get_meta("size")
		var out := node.global_transform.basis.z.normalized()
		var right := node.global_transform.basis.x.normalized()
		for corner in [Vector2(-0.45, -0.45), Vector2(0.45, -0.45), Vector2(-0.45, 0.45), Vector2(0.45, 0.45), Vector2.ZERO]:
			var on_face: Vector3 = node.global_position + right * corner.x * size.x + Vector3.UP * corner.y * size.y
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(on_face + out * 0.6, on_face - out * 0.3, 1))
			# (The wall's face lies a centimetre behind the frame's back; nothing solid in front.)
			var gap: float = (hit.position as Vector3).distance_to(on_face) * (1.0 if out.dot(on_face - (hit.position as Vector3)) > 0.0 else -1.0) if not hit.is_empty() else INF
			if hit.is_empty() or gap < -0.001 or gap > float(spot.get("off", 0.01)) + 0.04:
				off_wall.append("%s (%s)" % [str(spot.id), "no wall" if hit.is_empty() else "%.3f m" % gap])
				break
	expect(off_wall.is_empty(), "Every frame lies flat against its wall (a centimetre off it, or off the chimney breast it hangs on), with nothing standing in front of it%s" % ("" if off_wall.is_empty() else " - not: " + ", ".join(PackedStringArray(off_wall.slice(0, 5)))))
	# --- another night, other pictures; the same night again, the same
	var first := {}
	for spot_id in pictures.hung:
		first[spot_id] = pictures.hung[spot_id].picture
	pictures.hang(424242)
	await frames(2)
	var changed := 0
	for spot_id in pictures.hung:
		if str(pictures.hung[spot_id].picture) != str(first.get(spot_id, "")):
			changed += 1
	var night_seed := int(map.night.get("seed", 0))
	pictures.hang(night_seed)
	await frames(2)
	var back := true
	for spot_id in first:
		back = back and str(pictures.hung.get(spot_id, {}).get("picture", "")) == str(first[spot_id])
	expect(changed >= pictures.spots.size() / 2 and back, "Another night hangs other pictures (%d of %d places changed) and takes the old ones down; this night again hangs the same" % [changed, pictures.spots.size()])
	game.return_to_menu()
	await frames(2)
	profile.mission = kept_mission
	profile.mode = kept_mode

## Henry's wishes of 27 October (v0.78): a room of the random part chosen before the second
## mission is surely in the night; a shell from the launcher spares the team and the co-op
## partner (only who fired it can be hurt); the automatic shotgun jolts hard in the hands.
func _room_shell_slam(game: Node3D) -> void:
	var all_in := true
	for room: String in HiveLayout.rooms():
		for s in [3, 11, 29, 404]:
			var night := HiveLayout.plan(s, room)
			if room == HiveLayout.ROOM_TOKYO:
				all_in = all_in and bool(night.get("tokyo", false))
			elif room != "":
				all_in = all_in and (night.areas as Array).has(room) and HiveLayout.faults(night).is_empty() and str(night.key).contains(room)
	var kept_room: String = game.profile.room
	game.profile.room = ""
	game.profile.next_room()
	var first: String = game.profile.room
	game.profile.room = kept_room
	expect(all_in and first == HiveLayout.ROOM_TOKYO and HiveLayout.plan(5).key == HiveLayout.plan(5, "").key and HiveLayout.rooms().size() == HiveLayout.pool().size() + 2, "A room chosen for the second mission is in every night; without a choice the nights stay as they were")
	game.profile.mission = 1
	game.start_run()
	await frames(3)
	var player: Survivor = game.player
	player.health = 100.0
	player.armor = 0.0
	var at: Vector3 = player.global_position + Vector3(0, 0.9, 0) - player.global_basis.z * 1.2
	game.shell_blast(at, null, Throwable.BLAST[0], float(Throwable.BLAST[1]), 0.0)
	await frames(2)
	var spared: bool = player.health >= 100.0
	game.shell_blast(at, player, Throwable.BLAST[0], float(Throwable.BLAST[1]), 0.0)
	await frames(2)
	var own: bool = player.health < 100.0
	player.health = 100.0
	expect(spared and own, "A shell from the launcher hurts nobody of the team but the one who fired it")
	player.unlock("autoshotgun")
	player.equip_weapon("autoshotgun", true)
	await wait(1.0)
	var before: Vector3 = player.weapon.rotation
	player.shot_cooldown = 0.0
	player.shoot()
	var jolt: float = player.weapon.rotation.x - before.x
	expect(player.current_weapon == "autoshotgun" and jolt > 0.1 and player.recoil >= 3.0, "The automatic shotgun jolts up and back with every shot (%.2f rad)" % jolt)

## (v0.88) The endless night of the second mission: set down in the simulation hall, a
## stage without end that gets worse, crates at the plateaus of the time survived.
func _hive_endless(game: Node3D) -> void:
	var hive: HiveDirector = game.hive
	var kept_mission: int = game.profile.mission
	var kept_skipped: bool = game.intro_skipped
	var kept_stored: bool = game.rewards.stored
	game.rewards.stored = false
	game.profile.mission = 2
	game.intro_skipped = true
	hive.endless_wanted = true
	game.start_run()
	await frames(3)
	hive.endless_wanted = false
	var player: Survivor = game.player
	var inside: bool = is_instance_valid(hive.map.tokyo) and TokyoHall.plan_of(hive.map.tokyo.origin).has_point(Vector2(player.global_position.x, player.global_position.z))
	var started: bool = hive.endless and hive.stage == "endless" and inside and game.credits == HiveDirector.ENDLESS_CREDITS and not is_instance_valid(hive.nadja)
	var first: Array = hive._endless_plan()
	hive.stage_time = HiveDirector.ENDLESS_RAMP * 4.0 + 1.0
	var later: Array = hive._endless_plan()
	var worse: bool = int(later[1]) > int(first[1]) and float(later[2]) < float(first[2]) and (later[0] as Array).size() > (first[0] as Array).size() and hive._crowd() > 0
	# (The checks drive the game by hand: game._process is off here.)
	hive._update(0.016)
	var stronger: bool = game.wave > int(HiveDirector.STAGES.endless[3])
	var before: int = game.rewards.crates
	game.level = "normal"
	game.elapsed = float(Rewards.ENDLESS_STEPS[0][0]) + 1.0
	game._endless_crates()
	game._endless_crates()
	var crated: bool = game.rewards.crates == before + 1 and game.crates_won == ["plain"] and game.endless_steps == 1
	expect(started and worse and stronger and crated, "The endless night of the second mission sets the squad down in the simulation hall with money to spend and no end but its fall; it gets worse with time (%d -> %d alive, %.1f -> %.1f s) and gives a crate at the first plateau (started %s worse %s stronger %s crated %s)" % [int(first[1]), int(later[1]), float(first[2]), float(later[2]), started, worse, stronger, crated])
	game.return_to_menu()
	game.profile.mission = kept_mission
	game.intro_skipped = kept_skipped
	game.rewards.stored = kept_stored

## (v0.79) Crates, skins, the locker, the medpack and gas leaks: see rewards_check.gd.
func _rewards(game: Node3D) -> void:
	await preload("res://scripts/rewards_check.gd").run(self, game)

func _rewards_shots(game: Node3D) -> void:
	await preload("res://scripts/rewards_check.gd").shots(self, game)

func _rewards_test_shot(game: Node3D) -> void:
	await preload("res://scripts/rewards_check.gd").test_shot(self, game)

# ---------------------------------------------------------------- the rocket launcher (v0.91)

## The rocket launcher's night of the simulation hall (TokyoConvoy): in the test room the
## whole job is played through - sent off, escorted round the hall, broken down and mended,
## its firing place held, the rocket, the steel door blown open; then in a night of the
## second mission the gate from the terminal stays jammed and the blown door leads on to the
## administration. (tools/convoy_check.gd checks the road and the passage on their own.)
func _convoy(game: Node3D) -> void:
	var player: Survivor = game.player
	var hive: HiveDirector = game.hive
	var profile: Profile = game.profile
	var kept_mission: int = profile.mission
	game.return_to_menu()
	await _idle_frames()
	game.start_run(true)
	await _idle_frames()
	game.sandbox.visit(Sandbox.TOKYO_CONVOY)
	await _idle_frames()
	var convoy: TokyoConvoy = game.sandbox.convoy
	var map := game.cabin as HiveMap
	var built: bool = convoy != null and is_instance_valid(convoy.truck) and map != null and not map.door_open(TokyoConvoy.DOOR) and not hive.on
	expect(built, "In the test room the button for the rocket launcher's job puts the survivor in the Tokyo hall beside the launcher, its steel door shut")
	if not built:
		return
	var truck := convoy.truck
	player.global_position = truck.to_global(Vector3(2.6, 0.05, -3.0))
	var prompt: String = game.sandbox.convoy_prompt()
	var sent: bool = game.sandbox.use_convoy()
	expect(sent and prompt.contains("losschicken") and convoy.phase == "drive", "[E] at the launcher sends it off (%s)" % prompt)
	# Alone it waits; beside it, it rolls and runs over what stands in front of it.
	player.global_position = truck.global_position + Vector3(40, 0, 0)
	for i in range(20):
		convoy.update(0.1)
	var waited: bool = convoy.travelled < 0.5 and convoy.stalled == "alone"
	var ran_over := false
	var broke_and_mended := false
	for i in range(4000):
		if convoy.phase in ["fire", "open"]:
			break
		player.global_position = truck.to_global(Vector3(3.2, 0.05, 0.0))
		player.health = 100.0
		if i == 60:
			var victim: Infected = game.spawn_enemy("mauler")
			victim.global_position = truck.to_global(Vector3(0, 0.1, -5.6))
			convoy.update(0.05)
			ran_over = victim.dead
		if i == 200:
			convoy.armour = 0.5
			var at_it: Infected = game.spawn_enemy("mauler")
			at_it.global_position = truck.to_global(Vector3(1.9, 0.1, 0.0))
			at_it.set_physics_process(false)
			for k in range(8):
				convoy.update(0.1)
			_wipe_all(game)
			var broken: bool = convoy.broken
			var near: Dictionary = convoy.near_use(player.global_position)
			var fixing: bool = str(near.get("key", "")) == "tk_fix" and convoy.use(player, "tk_fix")
			for k in range(100):
				convoy.update(0.1)
			broke_and_mended = broken and fixing and not convoy.broken and convoy.armour > 50.0
		convoy.update(0.1)
		convoy.display(0.1)
		if i % 25 == 0:
			_wipe_all(game)
			await get_tree().process_frame
	expect(waited and ran_over and broke_and_mended, "The launcher rolls only with somebody near it, runs over an infected in its way, breaks down when they wear it down and is mended with [E] (waited %s, ran over %s, mended %s)" % [waited, ran_over, broke_and_mended])
	var raised: float = truck.raise
	for i in range(40):
		convoy.display(0.05)
		await get_tree().process_frame
	var opened: bool = convoy.phase == "open" and map.door_open(TokyoConvoy.DOOR) and is_instance_valid(convoy.wreck) and not is_instance_valid(convoy.door_node) and not is_instance_valid(convoy.rocket)
	expect(opened and raised > 0.95, "At its firing place it raises its launcher, holds, and its rocket blows the steel door open (phase %s, raised %.2f)" % [convoy.phase, raised])
	var road := map.path_between(map.tokyo.origin + Vector3(-60, 0.05, TokyoConvoy.DOOR_Z), map.points.checkpoint)
	game.sandbox.leave_visit()
	await _idle_frames()
	expect(road.size() > 1, "Through the blown door a passage leads to the checkpoint of the administration")
	# --- in a night of the second mission
	game.return_to_menu()
	await _idle_frames()
	profile.mission = 2
	hive.tokyo_wanted = 1
	hive.tokyo_job_wanted = TokyoTasks.CONVOY
	hive.resume_at = "terminal"
	hive.night_fresh = false
	game.start_run()
	await _idle_frames()
	map = game.cabin as HiveMap
	var night_ok: bool = hive.on and hive.tokyo_tasks != null and hive.tokyo_tasks.convoy != null and hive.stage == "terminal" and hive._tokyo_pending()
	var gate_shut: bool = night_ok and hive.use_key != "control"
	expect(night_ok and gate_shut, "A night with the rocket launcher's job: the gate from the terminal stays shut while the hall's steel door holds")
	if night_ok:
		var c: TokyoConvoy = hive.tokyo_tasks.convoy
		var snapshot: Dictionary = hive.coop.export_state().get("tokyo", {})
		c.phase = "aim"
		c.travelled = c.length
		c.aim = 1.0
		c.aim_time = 99.0
		c._launch(true)
		for i in range(40):
			c.display(0.05)
			await get_tree().process_frame
		expect(c.phase == "open" and hive.stage in ["admin", "security"] and map.door_open(TokyoConvoy.DOOR) and not map.is_locked("admin") and snapshot.has("convoy"), "When the rocket has blown the door the night goes on into the administration (stage %s)" % hive.stage)
	hive.tokyo_wanted = -1
	hive.tokyo_job_wanted = ""
	hive.resume_at = ""
	profile.mission = kept_mission
	game.return_to_menu()
	await _idle_frames()
