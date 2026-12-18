extends SceneTree
## The six mutants (Mutant), what they can do, the mycelium and the rounds they come in.
##   powershell -ExecutionPolicy Bypass -File tools\godot_bg.ps1 " --fixed-fps 60 -s res://tools/mutants_check.gd"
##   with pictures: -Render "... -- --shots=<folder> [--only=fire,lash,...]"

const OPEN := Vector3(4.0, 0, 20.0)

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
	await create_timer(900.0, true, false, true).timeout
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

func _look(from: Vector3, to: Vector3, title: String, lit: bool = true, wait: int = 3) -> void:
	if shots == "":
		return
	for layer in game.find_children("*", "CanvasLayer", true, false):
		layer.offset = Vector2(9000, 0)
	var eye := Camera3D.new()
	eye.set_cull_mask_value(2, false)
	eye.fov = 55.0
	game.add_child(eye)
	eye.look_at_from_position(from, to)
	eye.current = true
	if lit:
		var lamp := OmniLight3D.new()
		lamp.omni_range = 14.0
		lamp.light_energy = 2.2
		eye.add_child(lamp)
		lamp.position = Vector3(0.8, 0.8, 0)
	for i in range(wait):
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(shots.path_join(title + ".png"))
	game.player.camera.current = true
	eye.queue_free()

func _side(one: Infected, title: String, far: float = 4.6, turn: float = 0.6) -> void:
	var way := one.facing().rotated(Vector3.UP, turn)
	await _look(one.global_position + way * far + Vector3.UP * 1.6, one.global_position + Vector3.UP * 1.1, title)

func _wipe() -> void:
	for node in game.enemies.get_children():
		if node is Infected and not (node as Infected).dead:
			(node as Infected)._retire()
		node.queue_free()
	game.alive_count = 0
	game.spawn_queue.clear()
	game.mycelium.clear()
	await _frames(3)

func _put(at: Vector3) -> void:
	game.player.global_position = at
	game.player.velocity = Vector3.ZERO
	game.player.health = 100.0

func _one(kind: String, at: Vector3, round_number: int = 5) -> Mutant:
	game.wave = round_number
	var made := game.spawn_enemy(kind, "", at) as Mutant
	made.alert = true
	return made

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
	game.sandbox.god = false
	if _wants("amalgam"):
		await _amalgam()
		await _wipe()
	for part: Array in [["bodies", _bodies], ["fire", _fire], ["walk", _walk], ["blows", _blows], ["lash", _lash], ["burst", _burst], ["spit", _spit], ["veil", _veil], ["spores", _spores], ["web", _web], ["climb", _climb], ["rounds", _rounds]]:
		if _wants(str(part[0])):
			print("--- ", part[0])
			await (part[1] as Callable).call()
			await _wipe()
	print("MUTANTS: %d faults" % faults.size())
	for fault in faults:
		print("  - ", fault)
	quit(1 if not faults.is_empty() else 0)

func _amalgam() -> void:
	_put(OPEN + Vector3.BACK * 8)
	var one := _one("amalgam", OPEN)
	one.special_cooldown = 99.0
	one.roared = true
	one.cooldown = 99.0 # Test each clip from rest after the approach.
	one.rush_wait = 99.0
	# Keep the approach clear of the parked vehicle and start facing the target.
	one.model.rotation.y = PI
	one.path = PackedVector3Array([game.player.global_position])
	one.repath_left = 3.0
	await _frames(24)
	_expect(one._clear_line(game.player.global_position, true), "clear sprint lane")
	# Exercise the real decision, giving the optional skip several chances.
	for attempt in 24:
		one.rush_wait = 0.0
		one._rush(0.0, game.player.global_position, one.global_position.distance_to(game.player.global_position), true)
		if one.rush_left > 0.0:
			break
	_expect(one.rush_left > 0.0, "starts a burst at a visible survivor")
	var ran := false
	for i in 64:
		await physics_frame
		if one.model.gait == "run" and one.velocity.length() > one.speed * 1.4:
			ran = true
	_expect(ran and one.rush_factor == 1.0, "Amalgam bursts into a run and slows again")
	one.rush_left = 0.6
	one._rush(0.016, game.player.global_position, 6.0, false)
	_expect(one.rush_left == 0.0 and one.rush_factor == 1.0, "no rush at a hidden or upstairs survivor")
	one.set_physics_process(false)
	var body := one.model as MutantVisual
	for i in 20:
		body.animate(1.0 / 60.0, 0)
	for clip in ["ama_slash", "ama_smash", "punch"]:
		one._begin_attack(clip, one.spec.attack_time, one.spec.strike_at, 2.3, 24)
		var worst := 0.0
		for i in range(75):
			body.animate(1.0 / 60.0, 0)
			if i >= 7 and i <= roundi(one.strike_time * 60):
				var head: int = body.rig.head.index
				var forward := body.skeleton.get_bone_global_pose(head).basis.orthonormalized() * (body.skeleton.get_bone_global_rest(head).basis.orthonormalized().inverse() * Vector3.BACK)
				worst = maxf(worst, absf(rad_to_deg(atan2(forward.x, forward.z))))
			if i == roundi(one.strike_time * 60) - 1:
				_expect(body.player.current_animation == clip and absf(body.player.current_animation_position - float(body._clip(clip).strike)) < 0.035, clip + " synced")
				var fist := body.skeleton.get_bone_global_pose(body.rig.arms[0].hand.index).origin
				_expect(fist.z > 1.0 and absf(fist.x) < 0.85, "%s hand reaches forward %s" % [clip, fist])
				await _side(one, "amalgam_" + clip, 4.2, 0.75)
		_expect(worst < 30, "%s wind-up yaw %.1f degrees" % [clip,worst])

func _bodies() -> void:
	_put(OPEN + Vector3(0, 0, 9))
	for kind: String in Mutant.KINDS:
		var one := _one(kind, OPEN)
		await _frames(40)
		var tall := one.model.head_position().y - one.global_position.y
		_expect(one.model is MutantVisual and tall > 1.1 and tall < 2.7, "%s stands, its head at %.2f m" % [kind, tall])
		for clip: String in [one.model.moves.run, one.model.moves.walk, one.model.moves.idle] + (one.model.moves.attacks as Array) + (one.model.config.deaths as Array):
			_expect(one.model.player.has_animation(clip), kind + " has " + clip)
		await _side(one, "body_" + kind)
		one.receive_hit(99999.0, Vector3.BACK)
		await _frames(100)
		if is_instance_valid(one):
			await _look(one.global_position + Vector3(2.6, 2.4, 2.6), one.global_position, "dead_" + kind)
		await _wipe()

## 225 hits and more: the bones always come back to where the clip has them.
func _fire() -> void:
	for kind: String in Mutant.KINDS:
		_put(OPEN + Vector3(0, 0, 7))
		game.sandbox.god = true
		var one := _one(kind, OPEN)
		await _frames(20)
		var body := one.model as MutantVisual
		var bones := body.skeleton
		var worst := 0.0
		for i in range(960):
			one.health = one.max_health
			one.global_position.x = OPEN.x
			one.global_position.z = OPEN.z
			if i % 4 == 0:
				one.receive_hit(1.0, Vector3.BACK if i % 8 == 0 else Vector3.RIGHT, i % 16 == 0)
			await physics_frame
			for bone: Dictionary in body.rig.spine:
				worst = maxf(worst, bones.get_bone_pose_rotation(bone.index).angle_to(bones.get_bone_rest(bone.index).basis.get_rotation_quaternion()))
			if i == 700:
				await _side(one, "fire_" + kind)
		var off := 0.0
		await _frames(150)
		for bone in range(bones.get_bone_count()):
			if bone != int(body.rig.pelvis.index):
				off = maxf(off, bones.get_bone_pose_position(bone).distance_to(bones.get_bone_rest(bone).origin) * body.model_scale)
		print("%s: the back at most %.0f degrees from its rest, joints %.3f m off at the end" % [kind, rad_to_deg(worst), off])
		_expect(worst < deg_to_rad(75.0), kind + " keeps its shape under 240 hits")
		game.sandbox.god = false
		await _wipe()

func _walk() -> void:
	for kind: String in Mutant.KINDS:
		_put(OPEN + Vector3(-1.0, 0, 11))
		game.sandbox.god = true
		var one := _one(kind, OPEN + Vector3(0, 0, -4.0))
		one.special_cooldown = 99.0
		var from := one.global_position
		await _frames(75)
		for k in range(4):
			await _side(one, "walk_%s_%d" % [kind, k], 4.2, 1.5)
			await _frames(9)
		await _frames(1)
		print("%s came %.1f m, speed %.2f, gait %s at rate %.2f" % [kind, from.distance_to(one.global_position), one.speed, one.model.gait, one.model.player.speed_scale])
		_expect(from.distance_to(one.global_position) > 1.2, kind + " comes")
		game.sandbox.god = false
		await _wipe()

func _blows() -> void:
	for kind: String in Mutant.KINDS:
		_put(OPEN + Vector3(0, 0, 1.6))
		var one := _one(kind, OPEN)
		one.special_cooldown = 99.0
		one.cooldown = 0.2
		var shot := false
		var hurt := false
		for i in range(260):
			await physics_frame
			if one.attack_clock > one.strike_time and not shot:
				shot = true
				await _side(one, "blow_" + kind, 3.8, 1.2)
			if game.player.health < 99.0:
				hurt = true
				break
		print("%s: %.0f harm" % [kind, 100.0 - game.player.health])
		_expect(hurt, kind + " strikes")
		await _wipe()
	var bone := _one("boner", OPEN)
	await _frames(5)
	_expect(bone.hide_share(bone.global_position + Vector3(0, 1.0, 0)) < 0.7 and is_equal_approx(bone.hide_share(bone.head_box.global_position), 1.0), "the Boner's plates hold, its head does not")

func _lash() -> void:
	_put(OPEN + Vector3(0, 0, 7))
	var one := _one("aberration", OPEN)
	await _frames(25)
	one.special_cooldown = 0.0
	var long := 0.0
	var taken := 0
	for i in range(150):
		await physics_frame
		long = maxf(long, (one.model as MutantVisual).arm_share())
		if one.act == "lash" and shots != "" and i % 12 == 0 and taken < 12:
			taken += 1
			await _look(one.global_position + Vector3(6.0, 2.0, 4.0), one.global_position + Vector3(0, 1.2, 3.2), "lash_%02d" % taken)
	print("the arm grew to %.1f times its length, %.0f harm" % [long, 100.0 - game.player.health])
	_expect(long > 3.0, "the arm stretches")
	_expect(game.player.health < 95.0, "the arm strikes who stands still")
	_expect((one.model as MutantVisual).arm_share() < 1.3, "the arm is back")
	# Who steps aside is missed.
	_put(OPEN + Vector3(0, 0, 7))
	one.global_position = OPEN
	one.act = ""
	one.special_cooldown = 0.0
	one.cooldown = 9.0
	for i in range(90):
		await physics_frame
		if one.act == "lash" and one.act_clock > Mutant.LASH_FIXED + 0.05 and game.player.global_position.x < OPEN.x + 2.0:
			game.player.global_position.x = OPEN.x + 2.6
	_expect(game.player.health > 99.0, "who steps aside is missed")
	# Killed in the middle of it.
	_put(OPEN + Vector3(0, 0, 7))
	await _wipe()
	one = _one("aberration", OPEN)
	await _frames(5)
	one.special_cooldown = 0.0
	for i in range(90):
		await physics_frame
		if one.act_clock > 1.0:
			break
	game.player.global_position.z += 14.0
	one.receive_hit(99999.0, Vector3.BACK)
	await _frames(3)

func _burst() -> void:
	_put(OPEN + Vector3(0, 0, 5.5))
	var one := _one("aberration", OPEN)
	await _frames(10)
	one.receive_hit(99999.0, Vector3.BACK)
	for i in range(30):
		await physics_frame
		if i == 22:
			await _look(OPEN + Vector3(5, 2.4, 5), OPEN + Vector3.UP, "burst")
	_expect(game.kit.dazzled > 0.5, "its burst spoils the sight")
	if shots != "":
		for layer in game.find_children("*", "CanvasLayer", true, false):
			layer.offset = Vector2.ZERO
		await _frames(8)
		root.get_viewport().get_texture().get_image().save_png(shots.path_join("bleary.png"))
	await _frames(260)
	_expect(game.kit.dazzled < 0.05, "the sight comes back")

func _spit() -> void:
	_put(OPEN + Vector3(0, 0, 9))
	var one := _one("amalgam", OPEN)
	await _frames(10)
	one.special_cooldown = 0.0
	one.cooldown = 99.0
	var pool: ProwlerPool = null
	for i in range(420):
		if pool != null:
			break
		await physics_frame
		if one.act == "spit" and shots != "" and i % 20 == 0:
			await _look(one.global_position + Vector3(4.5, 2.0, 5.0), one.global_position + Vector3(0, 1.2, 2.0), "spit_%03d" % i)
		if pool == null and not ProwlerPool.pools.is_empty():
			pool = ProwlerPool.pools[0]
	await _frames(40)
	_expect(pool != null and is_instance_valid(pool) and pool.tint == Mutant.ACID, "the acid lies, in its own colour")
	if pool != null and is_instance_valid(pool):
		await _look(pool.global_position + Vector3(3, 3, 3), pool.global_position, "pool")
	_expect(game.player.health < 99.0, "it hurts")
	for left in ProwlerPool.pools.duplicate():
		left.queue_free()
	await _frames(2)
	_expect(ProwlerPool.pools.is_empty(), "the pools are gone")
	one.receive_hit(99999.0, Vector3.BACK)
	await _frames(5)
	_expect(not ProwlerPool.pools.is_empty(), "it bleeds acid")
	for left in ProwlerPool.pools.duplicate():
		left.queue_free()

func _veil() -> void:
	_put(OPEN + Vector3(0, 0, 14))
	var one := _one("riplasher", OPEN + Vector3(0, 0, -6))
	await _frames(70)
	_expect(one.veiled, "it is veiled from afar")
	await _side(one, "veiled", 4.5, 0.7)
	one.receive_hit(5.0, Vector3.BACK)
	await _frames(20)
	_expect(not one.veiled and one.model.mesh_instance.transparency < 0.1, "a hit shows it")
	await _side(one, "shown", 4.5, 0.7)
	await _frames(140)
	print("veiled again: ", one.veiled, " at ", one.global_position.distance_to(game.player.global_position))
	one.receive_hit(99999.0, Vector3.BACK)
	await _frames(30)
	_expect(one.model.mesh_instance.transparency < 0.1, "dead it is seen")

func _spores() -> void:
	_put(OPEN + Vector3(0, 0, 12))
	game.sandbox.god = true
	var one := _one("sporehost", OPEN)
	var others: Array = []
	for i in range(5):
		others.append(game.spawn_enemy("mauler", "", OPEN + Vector3(-3.0 + i * 1.5, 0, -2.0)))
	await _frames(20)
	var before: float = others[2].max_health
	one.special_cooldown = 0.0
	for i in range(110):
		await physics_frame
		if one.act == "cast" and shots != "" and i % 25 == 0:
			await _look(one.global_position + Vector3(4.5, 2.2, 6.0), one.global_position + Vector3(0, 1.1, 0), "cast_%03d" % i)
	var taken: Array = others.filter(func(e: Infected) -> bool: return is_instance_valid(e) and e.infested)
	_expect(taken.size() == Mutant.CAST_MOST, "%d of the horde are infested" % taken.size())
	_expect(game.mycelium.patches.size() == 1, "mycelium grows")
	if not taken.is_empty():
		var other := taken[0] as Infected
		_expect(other.max_health > 1.3 * before, "they stand more")
		await _side(other, "infested", 2.4, 0.5)
		await _side(other, "infested_back", 2.4, 2.6)
		other.receive_hit(99999.0, Vector3.BACK)
		await _frames(20)
		_expect(game.gas.pockets.any(func(p: Dictionary) -> bool: return (p.pos as Vector3).distance_to(other.global_position) < 5.0), "a puff of spores is left")
	game.sandbox.god = false

func _web() -> void:
	var weed: Mycelium = game.mycelium
	game.boards._build()
	var number: int = game.boards.slot_of("front")
	var id := weed.grow_door(number)
	_expect(weed.patches.has(id), "it grows across the front door")
	var middle: Vector3 = weed.patches[id].at.origin
	_put(middle + Vector3(0, 0.05, 2.2))
	await _frames(int(Mycelium.GROWS * 60) + 10)
	await _look(middle + Vector3(0.6, 1.6, 3.2), middle + Vector3(0, 1.2, 0), "web_out")
	await _look(middle + Vector3(-0.8, 1.6, -2.6), middle + Vector3(0, 1.2, 0), "web_in")
	var player: Survivor = game.player
	var stopped := player.move_and_collide(Vector3(0, 0, -4.0))
	_expect(stopped != null and player.global_position.z > middle.z, "the survivor does not get through")
	var blows := 0
	while weed.patches.has(id) and blows < 9:
		weed.struck(player.global_position, Vector3.FORWARD, 2.0, 35.0)
		blows += 1
		if blows == 2:
			await _look(middle + Vector3(0.6, 1.6, 3.2), middle + Vector3(0, 1.2, 0), "web_torn")
	_expect(blows >= 2 and blows <= 4, "%d blows tear it" % blows)
	await _frames(3)
	_put(middle + Vector3(0, 0.05, 2.2))
	_expect(player.move_and_collide(Vector3(0, 0, -2.5)) == null, "then he gets through")
	id = weed.grow_door(number)
	await _frames(80)
	var shots_fired := 0
	while weed.patches.has(id) and shots_fired < 30:
		weed.shot(middle + Vector3(0, 1.4, 4), middle + Vector3(0, 1.4, -4), 30.0)
		shots_fired += 1
	_expect(shots_fired < 8, "%d shots tear it" % shots_fired)
	id = weed.grow_door(number)
	await _frames(80)
	game.explode(middle + Vector3(0, 1, 1), 4.0, 0.0, 150.0, "frag")
	_expect(not weed.patches.has(id), "a blast tears it")
	_expect(weed.grow_floor(OPEN), "it grows on the floor")
	await _frames(90)
	await _look(OPEN + Vector3(2.2, 2.0, 2.2), OPEN, "mat")
	weed.clear()
	weed.grow_floor(Vector3(0, 0, 5))
	await _frames(90)
	await _look(Vector3(2.0, 1.9, 7.2), Vector3(0, 0, 5), "mat_in")
	weed.clear()
	weed.grow_floor(OPEN)
	await _frames(90)
	_expect(weed.hold(OPEN + Vector3(0.5, 0, 0)) < 0.6 and is_equal_approx(weed.hold(OPEN + Vector3(4, 0, 0)), 1.0), "steps stick in it")
	var state: Array = weed.export_state()
	weed.present("state", state)
	_expect(weed.patches.size() == 1 and weed.export_state().size() == 1, "its state can be sent")
	_expect(is_equal_approx(weed.hold(OPEN), Mycelium.STICKS), "and is as it was")

func _climb() -> void:
	var map: CabinMap = game.cabin
	for area in map.area_open.keys():
		if area in ["upper", "wing"]:
			map.area_open[area] = true
	map.open_area("upper") if map.has_method("open_area") else null
	var probe := _one("stitchborn", OPEN)
	await _frames(2)
	var free: Array = map.windows.filter(func(w: Dictionary) -> bool: return probe._window_free(w))
	print("%d windows, %d to climb: %d below, %d above" % [map.windows.size(), free.size(), free.filter(func(w: Dictionary) -> bool: return w.level == 0).size(), free.filter(func(w: Dictionary) -> bool: return w.level == 1).size()])
	_expect(free.size() >= 8, "there are windows to climb")
	await _wipe()
	game.sandbox.god = true
	for level in [0, 1]:
		var pick: Array = free.filter(func(w: Dictionary) -> bool: return w.level == level)
		if pick.is_empty():
			_expect(false, "a window on level %d" % level)
			continue
		var gap: Dictionary = pick[0]
		_put(gap.inside - gap.out * 3.0 + Vector3.UP * 0.1)
		var one := _one("stitchborn", gap.foot + gap.out * 5.0)
		one.climb_wait = 0.0
		var stages := {}
		var highest := 0.0
		for i in range(600):
			await physics_frame
			highest = maxf(highest, one.global_position.y)
			if one.climb != "":
				var first := not stages.has(one.climb)
				stages[one.climb] = int(stages.get(one.climb, 0)) + 1
				var along: Vector3 = (one.window.out as Vector3).cross(Vector3.UP)
				if one.climb != "go" and int(stages[one.climb]) % (12 if one.climb == "up" else 7) == 1:
					await _look(one.window.at + one.window.out * 3.6 + along * 3.0 + Vector3.UP * 0.4, one.window.at, "climb_%d_%s_%02d" % [level, one.climb, stages[one.climb]])
			elif stages.has("in"):
				break
		print("level %d: %s, up to %.1f m, ends at %s" % [level, stages, highest, one.global_position])
		_expect(stages.has("in") and map.is_indoors(one.global_position) and map.level_of(one.global_position) == level, "it comes in through a window on level %d" % level)
		await _frames(90)
		_expect(one.global_position.y > map.level_height(level) - 0.2 and one.collision_mask != 0, "and stands on the floor there")
		await _wipe()
	# Shot off the wall.
	var above: Array = free.filter(func(w: Dictionary) -> bool: return w.level == 1)
	if not above.is_empty():
		var gap: Dictionary = above[0]
		_put(gap.inside - gap.out * 3.0 + Vector3.UP * 0.1)
		var one := _one("stitchborn", gap.foot + gap.out * 3.0)
		one.climb_wait = 0.0
		for i in range(400):
			await physics_frame
			if one.climb == "up" and one.global_position.y > 1.5:
				one.receive_hit(one.max_health * 0.3, gap.out * -1.0)
				break
		await _frames(120)
		_expect(one.climb != "up" and one.global_position.y < 0.5 and not one.dead, "a burst of shots takes it off the wall")
	game.sandbox.god = false

func _rounds() -> void:
	for number in range(1, 21):
		var many := Mutant.count_for(number)
		var drawn := Mutant.draw(number, many)
		var plain: Dictionary = game.roster_of(number)
		var all := 0
		for kind in plain:
			all += int(plain[kind])
		print("round %2d: %2d others (%d maulers, %d leeches), %d mutants at most %d at once: %s" % [number, all, plain.mauler, int(plain.get("leech", 0)), drawn.size(), Mutant.standing_most(number), drawn])
		_expect(drawn.size() == many and drawn.all(func(k: String) -> bool: return int(Mutant.FROM[k]) <= number), "round %d draws what may come" % number)
	_expect(Mutant.count_for(1) == 0 and Mutant.count_for(2) == 1, "the first comes in round 2")
	game.wave = 8
	game.check_mode = false
	game.spawn_queue.assign(["mauler", "mauler", "mauler", "mauler", "mauler", "mauler", "mauler", "mauler", "mauler", "mauler"])
	game._add_mutants()
	var sown: int = game.spawn_queue.filter(func(k: Variant) -> bool: return Mutant.is_one(str(k))).size()
	game.check_mode = true
	_expect(sown >= 3, "%d mutants spread over the round" % sown)
	for i in range(Mutant.standing_most(8)):
		_one("boner", OPEN + Vector3(i * 2.0, 0, 0), 8)
	game.spawn_queue.assign(["boner", "amalgam", "mauler"])
	_expect(game._mutants_wait() and str(game.spawn_queue[0]) == "mauler" and game.spawn_queue.size() == 3, "the others go first while enough of them stand")
	game.spawn_queue.assign(["boner"])
	_expect(not game._mutants_wait(), "the last ones wait")
	game.spawn_queue.clear()
