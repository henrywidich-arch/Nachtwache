extends SceneTree
## The secret jungle (JungleLevel) in a real night of the second mission that has it: the
## portal stands in a room of the facility, stepping into it brings the survivor to the
## stone gate of the valley; the monkeys come in three waves, chase him, leap, claw and
## throw; when they are gone the treasure in the shrine pays out, and the gate leads back
## to the portal.
##   Godot --headless --fixed-fps 60 --path . -s res://tools/jungle_check.gd

var game: Node3D
var faults: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

func _run() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 2
	game.hive.jungle_wanted = 1
	game.hive.resume_at = "terminal"
	game.start_run()
	await _frames(60)
	var map := game.cabin as HiveMap
	if map == null or map.jungle == null:
		print("JUNGLE FAILED: no jungle on a night that should have it")
		quit(1)
		return
	var jungle: JungleLevel = map.jungle
	print("jungle: built in %d ms; %s; %d perches; key %s" % [int(map.build_times.get("jungle", -1)), str(jungle.counts), jungle.perches.size(), map.layout_key])
	if jungle.portal == null:
		faults.append("no portal in the facility")
		_finish()
		return
	print("portal in room %s at %s" % [jungle.portal_room, jungle.portal.global_position])
	for mate: Teammate in game.team:
		mate.set_physics_process(false)
		mate.set_process(false)
	var player: Survivor = game.player
	player.controlled = true
	# Into the portal.
	player.global_position = jungle.portal.global_position + Vector3(0, 0.1, 0)
	await _frames(20)
	if not jungle.inside(player.global_position):
		faults.append("the portal did not bring the survivor into the jungle (at %s)" % player.global_position)
		_finish()
		return
	await _frames(30)
	if map.here_zone != JungleLevel.ZONE:
		faults.append("in the jungle the zone is %s" % map.here_zone)
	var ground := player.global_position.y
	await _frames(30)
	if absf(player.global_position.y - ground) > 0.6:
		faults.append("the survivor does not stand on the ground of the valley (%.2f -> %.2f)" % [ground, player.global_position.y])
	# The first wave: let it come at him a while, then put them down.
	var frames := 0
	while jungle.stage != "wave" and frames < 600:
		await physics_frame
		frames += 1
	if jungle.stage != "wave" or jungle.monkeys.is_empty():
		faults.append("no wave came (stage %s)" % jungle.stage)
		_finish()
		return
	var tokens: int = game.credits
	var health_lost := 0.0
	var nearest_first := INF
	for one in jungle.monkeys:
		nearest_first = minf(nearest_first, (one as Node3D).global_position.distance_to(player.global_position))
	var nearest_late := INF
	for i in range(60 * 14):
		await physics_frame
		health_lost += maxf(0.0, 100.0 - player.health)
		player.health = 100.0
		if player.down:
			player.get_up()
		if i == 60 * 12:
			for one in jungle.monkeys:
				nearest_late = minf(nearest_late, (one as Node3D).global_position.distance_to(player.global_position))
	var leaps := 0
	var throws := 0
	var hits := 0
	for one in jungle.monkeys:
		leaps += (one as Monkey).leaps
		throws += (one as Monkey).throws
		hits += (one as Monkey).hits
	print("wave 1: %d monkeys, nearest %.1f m -> %.1f m, %d leaps, %d stones, %d blows landed, %.0f harm taken (controlled %s)" % [jungle.monkeys.size(), nearest_first, nearest_late, leaps, throws, hits, health_lost, player.controlled])
	if nearest_late > nearest_first - 4.0 and nearest_late > 6.0:
		faults.append("the monkeys did not come at him (%.1f -> %.1f m)" % [nearest_first, nearest_late])
	if health_lost <= 0.0:
		faults.append("nothing of the monkeys hurt him")
	# Down with every wave as it comes.
	var guard := 0
	while jungle.stage != "cleared" and guard < 60 * 60:
		guard += 1
		await physics_frame
		player.health = 100.0
		if player.down:
			player.get_up()
		for one in jungle.monkeys.duplicate():
			if is_instance_valid(one) and not (one as Monkey).dead:
				(one as Monkey).receive_hit(5000.0, Vector3.FORWARD, false, null)
	print("after the waves: stage %s, wave %d, %d ◈ earned" % [jungle.stage, jungle.wave_index, game.credits - tokens])
	if jungle.stage != "cleared":
		faults.append("the waves never ended (stage %s, wave %d)" % [jungle.stage, jungle.wave_index])
	# The treasure.
	var before: int = game.credits
	player.global_position = jungle.places.treasure + Vector3(0, 0.1, 0)
	await _frames(20)
	if not jungle.taken_treasure or game.credits - before < JungleLevel.TREASURE:
		faults.append("the treasure did not pay (%s, +%d)" % [jungle.taken_treasure, game.credits - before])
	# And back through the gate.
	player.global_position = jungle.gate_portal.global_position + Vector3(0, 0.1, 0)
	JunglePortal.rest_until = 0
	await _frames(20)
	if player.global_position.distance_to(jungle.portal.exit_spot()) > 2.5:
		faults.append("the gate did not lead back to the portal (at %s)" % player.global_position)
	_finish()

func _finish() -> void:
	print("JUNGLE %s" % ("OK" if faults.is_empty() else "FAILED: " + "; ".join(faults)))
	quit(0 if faults.is_empty() else 1)
