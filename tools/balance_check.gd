extends SceneTree
## (v1.02) The Juggernaut's escort, the harvester and the open cellar, the grenadier.
##   Godot --headless --path . --fixed-fps 60 -s res://tools/balance_check.gd
var faults := 0
func _initialize() -> void:
	_go.call_deferred()
func _expect(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAULT ") + what)
	faults += 0 if ok else 1
func _frames(many: int) -> void:
	for i in many:
		await physics_frame
func _go() -> void:
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await _frames(5)
	game.intro_skipped = true
	game.team_enabled = false
	game.profile.mission = 1
	game.profile.mode = "story"
	game.start_run()
	await _frames(20)
	_expect(game.story.enabled and game.cabin.is_locked("cellar"), "a night of the story begins with the cellar shut")
	game.wave = 4
	game.harvester_due = 3
	var came := 0
	for i in 200:
		came += 1 if game._harvester_comes(false) else 0
	_expect(came > 140, "the harvester comes while it is shut (%d of 200)" % came)
	game.cabin.unlock("cellar", true)
	_expect(game._harvester_comes(false) or game._harvester_comes(false) or game._harvester_comes(false), "and still once it is open")
	game.player.global_position = Vector3(0, 0.1, 22)
	game.player.ward_left = 99999.0
	game.player.set_physics_process(false)
	game.phase = "wave"
	game.spawn_queue.assign([])
	var machine := game.spawn_enemy("harvester") as Harvester
	var far := 0.0
	var last := machine.global_position
	for i in 60 * 90:
		await physics_frame
		game.player.health = 100.0
		far += machine.global_position.distance_to(last)
		last = machine.global_position
	_expect(far > 150.0 and machine.shots == 0 and machine.charges == 0 and machine.rams == 0, "then it only drives about: %.0f m, %d shots, %d charges, %d walls" % [far, machine.shots, machine.charges, machine.rams])
	await process_frame
	_expect(game.hud.boss_box.visible, "its bar stands up in the yard")
	var below := Vector3.INF
	for at: Variant in game.cabin.points.values():
		if at is Vector3 and game.cabin.level_of(at) == 2:
			below = at
			break
	game.player.global_position = below + Vector3(0, 0.1, 0)
	await _frames(5)
	await process_frame
	_expect(not game.hud.boss_box.visible, "and not down in the cellar")
	game.player.global_position = Vector3(0, 0.1, 22)
	game.cabin.locked["cellar"] = true
	for i in 60 * 60:
		await physics_frame
		game.player.health = 100.0
	_expect(machine.shots + machine.charges + machine.rams > 0, "with the cellar shut it fights as ever (%d shots, %d charges)" % [machine.shots, machine.charges])
	machine.queue_free()
	game.boss = null
	await _frames(2)
	game.alive_count = 0
	game.phase = "wave"
	game.spawn_queue.assign([])
	game.player.ward_left = 99999.0
	game.player.set_physics_process(false)
	var lead: Infected = game.spawn_enemy("juggernaut")
	await _frames(4)
	var with: Array = game.counters.escort.duplicate()
	_expect(with.size() == 3 and with.all(func(one: Infected) -> bool: return one is CruSoldier and one.global_position.distance_to(lead.global_position) < 5.0), "three soldiers come with the Juggernaut (%s)" % str(with.map(func(one: Infected) -> String: return "%s %.1f m" % [one.kind, one.global_position.distance_to(lead.global_position)])))
	lead.max_health = 1.0e7
	lead.health = 1.0e7
	(with[0] as Infected).receive_hit(1.0e6, Vector3.BACK)
	await _frames(60 * 10)
	game.player.health = 100.0
	_expect(game.counters.escort.size() == 3 and game.alive_count == 4, "one that falls is followed by the next (%d, %d alive)" % [game.counters.escort.size(), game.alive_count])
	lead.receive_hit(1.0e9, Vector3.BACK)
	await _frames(20)
	_expect(lead.dead, "he falls")
	for node in get_nodes_in_group("infected"):
		if not (node as Infected).dead:
			(node as Infected).receive_hit(1.0e6, Vector3.BACK)
	await _frames(60 * 12)
	var left := 0
	for node in get_nodes_in_group("infected"):
		left += 1 if node is CruSoldier and not (node as Infected).dead else 0
	_expect(left == 0, "and with him nobody follows any more (%d)" % left)
	print("BALANCE: %d faults" % faults)
	quit(1 if faults > 0 else 0)
