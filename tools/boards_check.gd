extends SceneTree
## The boards of the farmhouse (FarmBoards): the tool at the workbench, the loosened boards
## that are prised off, boards nailed across doorways, and who breaks them.
##   powershell -ExecutionPolicy Bypass -File tools\godot_bg.ps1 " --fixed-fps 60 -s res://tools/boards_check.gd"
##   with pictures: -Render "--fixed-fps 60 -s res://tools/boards_check.gd -- --shots=<folder>"

var game: Node3D
var boards: FarmBoards
var faults: Array[String] = []
var shots := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
	_watch.call_deferred()
	_run.call_deferred()

func _watch() -> void:
	await create_timer(600.0, true, false, true).timeout
	print("TIMEOUT")
	quit(2)

func _expect(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAULT ") + what)
	if not ok:
		faults.append(what)

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame

## The survivor stands at `at` and looks at `to`.
func _stand(at: Vector3, to: Vector3) -> void:
	var player: Survivor = game.player
	player.global_position = at
	player.velocity = Vector3.ZERO
	await physics_frame
	var off := to - player.camera.global_position
	player.rotation.y = atan2(-off.x, -off.z)
	player.camera.rotation.x = atan2(off.y, Vector2(off.x, off.z).length())
	await _frames(2)

func _press() -> void:
	game.interact()
	await _frames(2)

func _hold(seconds: float) -> void:
	Input.action_press("interact")
	await _frames(int(seconds * 60.0))

func _let_go() -> void:
	Input.action_release("interact")
	await _frames(3)

func _shot(title: String) -> void:
	if shots == "":
		return
	for i in range(4):
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(shots.path_join(title + ".png"))
	print("saved ", title)

func _look(from: Vector3, to: Vector3, title: String) -> void:
	if shots == "":
		return
	var eye := Camera3D.new()
	eye.fov = 70.0
	game.add_child(eye)
	eye.look_at_from_position(from, to)
	eye.current = true
	for layer in game.find_children("*", "CanvasLayer", true, false):
		layer.offset = Vector2(9000, 0)
	await _shot(title)
	for layer in game.find_children("*", "CanvasLayer", true, false):
		layer.offset = Vector2.ZERO
	game.player.camera.current = true
	eye.queue_free()

func _spot(id: String) -> int:
	return boards.slot_of(id)

## Nails a slot full, without the waiting.
func _fill(id: String) -> void:
	var slot: Dictionary = boards.slots[_spot(id)]
	for index in range(int(slot.most)):
		boards.decide("nail", [_spot(id), index], false)
	await _frames(2)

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
	game.story_in_checks = true
	game.intro_skipped = true
	game.start_run()
	boards = game.boards
	await _frames(5)
	await _closed_house()
	await _nailing()
	await _breaking()
	await _test_room()
	print("BOARDS: %d faults" % faults.size())
	for fault in faults:
		print("  - ", fault)
	quit(1 if not faults.is_empty() else 0)

func _closed_house() -> void:
	var map: CabinMap = game.cabin
	var hall := _spot("wing_hall")
	_expect(boards.count(hall) == 9 and boards.count(_spot("stairs")) == 8 and boards.bench.visible, "the house is boarded up (%d boards before the wing), the tool lies at the bench" % boards.count(hall))
	await _look(Vector3(0.5, 1.6, 3.6), Vector3(4.9, 1.2, 3.2), "01_zu")
	await _stand(Vector3(3.5, 0.05, 3.25), Vector3(4.85, 1.2, 3.25))
	_expect(boards.prompt() == "" and not boards.use(), "nothing is said about boards that sit tight")
	game.story.round_over(1)
	await _frames(70)
	_expect(map.is_locked("wing") and boards.loose.has("wing") and not boards.loose.has("upper"), "after round one the boards are loose, but still there")
	_expect("Werkzeug" in boards.prompt() and boards.markers().size() == 1, "without the tool the survivor learns where it is")
	await _look(Vector3(1.2, 1.6, 4.4), Vector3(4.9, 1.2, 3.2), "02_locker")
	await _hold(1.2)
	_expect(boards.count(hall) == 9, "without the tool no board comes off")
	await _let_go()
	# To the workbench.
	await _stand(Vector3(-28.6, 0.05, -24.0), Vector3(-28.6, 0.95, -25.4))
	_expect("mitnehmen" in game.interaction_prompt(), "the tool can be taken at the workbench: " + game.interaction_prompt())
	await _shot("03_werkbank")
	await _look(Vector3(-28.5, 1.75, -24.55), Vector3(-28.6, 0.95, -25.4), "04_werkzeug")
	await _press()
	_expect(boards.has_tool and not boards.bench.visible, "the tool is taken")
	_expect("Werkbank" in game.interaction_prompt(), "and the workbench is the workbench again: " + game.interaction_prompt())
	game.overlay = ""
	# Prising.
	await _stand(Vector3(3.5, 0.05, 3.25), Vector3(4.85, 1.2, 3.25))
	_expect("abhebeln" in game.interaction_prompt() and game.focused_object() != null, "now the boards can be prised off")
	await _hold(0.5)
	_expect(boards.at_work() and game.interaction_progress() > 0.4, "holding [E] works on the first board (%.2f)" % game.interaction_progress())
	await _shot("05_hebeln")
	await _frames(35)
	_expect(boards.count(hall) == 8 and map.is_locked("wing"), "the first board is off, the wing still shut")
	await _frames(190)
	await _shot("06_halb")
	var rounds := 0
	while boards.count(hall) > 0 and rounds < 900:
		rounds += 1
		await physics_frame
	await _let_go()
	_expect(not map.is_locked("wing") and not map.path_between(map.points.hall, map.points.wing).is_empty(), "with the last board the wing is open")
	_expect(boards.stock > 0 and boards.stock <= FarmBoards.CARRY, "some boards were worth keeping (%d)" % boards.stock)
	_expect(boards.count(_spot("wing_side")) == 8 and _spot("wing_side") in boards.standing and boards.body_on("wing_side"), "the side door keeps its boards")
	await _frames(60)
	await _look(Vector3(0.5, 1.7, 4.6), Vector3(4.9, 0.9, 3.2), "07_offen")
	# The survivor walks through.
	await _stand(Vector3(3.5, 0.05, 3.25), Vector3(7.0, 1.2, 3.25))
	Input.action_press("move_forward")
	await _frames(70)
	Input.action_release("move_forward")
	_expect(game.player.global_position.x > 5.6, "and one can walk in (x %.1f)" % game.player.global_position.x)
	# The stairs, from the outside gate.
	game.story.round_over(3)
	await _frames(5)
	await _stand(Vector3(14.0, 0.05, -9.9), Vector3(14.1, 1.0, -8.74))
	_expect("Schloss" in game.interaction_prompt(), "the gate of the outer stairs has a lock to break: " + game.interaction_prompt())
	await _hold(1.9)
	await _let_go()
	_expect(not map.is_locked("upper") and boards.count(_spot("stairs")) == 8, "it falls, and the upper floor is open from outside")
	var way: PackedVector3Array = map.path_between(map.points.yard_north, map.points.upper_west)
	_expect(not way.is_empty(), "there is a way up (%d steps)" % way.size())
	await _stand(Vector3(4.3, 0.05, -7.9), Vector3(3.0, 1.2, -7.9))
	await _look(Vector3(4.6, 1.7, -5.2), Vector3(3.0, 1.0, -7.9), "08_treppe_zu")
	await _hold(8 * 0.82 + 0.6)
	await _let_go()
	_expect(boards.count(_spot("stairs")) == 0 and not boards.body_on("stairs"), "the inner stairs are cleared too")
	await _frames(90)
	await _look(Vector3(4.6, 1.7, -5.2), Vector3(3.0, 0.8, -7.9), "09_treppe_frei")

func _nailing() -> void:
	var map: CabinMap = game.cabin
	var front := _spot("front")
	boards.stock = 0
	await _stand(Vector3(0, 0.05, 7.4), Vector3(0, 1.1, 8.84))
	_expect(boards.prompt() == "", "without boards a doorway is a doorway")
	game.drop_pickup(Vector3(0, 0, 7.4), "boards+")
	await _frames(3)
	_expect(boards.stock == 3, "a pile holds three boards")
	game.drop_pickup(Vector3(0, 0, 5.0), "boards+")
	await _look(Vector3(1.1, 1.5, 3.4), Vector3(0, 0.1, 5.0), "10_stapel")
	game.remove_pickup(game.next_pickup_id - 1)
	await _stand(Vector3(0, 0.05, 7.4), Vector3(0, 1.3, 8.84))
	_expect("annageln" in game.interaction_prompt(), "with boards in hand: " + game.interaction_prompt())
	await _hold(0.35)
	await _shot("11a_schlag")
	await _frames(18)
	await _shot("11_nageln")
	await _frames(int(3.1 * 60))
	await _let_go()
	_expect(boards.count(front) == 3 and boards.stock == 0, "three boards are on the front door (%d, %d left)" % [boards.count(front), boards.stock])
	_expect(boards.body_on("front"), "they bar the way")
	boards.stock = 6
	await _hold(3.4)
	await _let_go()
	_expect(boards.count(front) == 5 and boards.stock == 4, "five is the most (%d, %d left)" % [boards.count(front), boards.stock])
	await _look(Vector3(0.8, 1.6, 5.2), Vector3(0, 1.2, 8.9), "12_vordertuer")
	Input.action_press("move_forward")
	await _frames(60)
	Input.action_release("move_forward")
	_expect(game.player.global_position.z < 8.8, "the survivor does not get through either (z %.1f)" % game.player.global_position.z)
	var outside: Vector3 = map.points.front_door_out
	var round_way: PackedVector3Array = map.path_between(outside, map.points.hall)
	var through := false
	for point in round_way:
		through = through or (absf(point.x) < 1.2 and absf(point.z - 9.0) < 0.3)
	_expect(not round_way.is_empty(), "the path finder still knows a way in (%d steps, %s)" % [round_way.size(), "through the boards" if through else "round the house"])
	var eye: Vector3 = Vector3(0, 1.35, 7.0)
	var hit := game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + Vector3(0, 0, 6), 1))
	_expect(hit.is_empty() or (hit.position as Vector3).z > 9.4, "one can shoot between the boards")
	# Taking one's own boards off again gives them back.
	await _stand(Vector3(0, 0.05, 7.4), Vector3(0, 1.104, 8.84))
	var before := boards.stock
	boards.stock = 0
	await _hold(0.85)
	await _let_go()
	_expect(boards.count(front) == 4 and boards.stock == 1, "a board of one's own comes back into the hand (%d)" % boards.stock)
	boards.stock = before
	# Every opening takes boards, the cellar fewer.
	game.cabin.unlock("cellar", true)
	game.cabin.unlock("tunnel", true)
	game.cabin.unlock("lab_room", true)
	await _stand(Vector3(0, 0.05, 2.5), Vector3(0, 1.2, 0))
	for number in range(boards.slots.size()):
		var slot: Dictionary = boards.slots[number]
		if int(slot.most) == 0:
			continue
		for index in slot.planks.keys():
			boards.decide("pry", [number, index], false)
		await _fill(str(slot.id))
		_expect(boards.count(number) == int(slot.most) and boards.body_on(str(slot.id)), "%s takes %d boards" % [slot.id, slot.most])
		var out: Vector3 = slot.frame.basis.z
		var middle: Vector3 = boards._middle(slot)
		if not slot.id in ["front"]:
			await _look(middle + out * 2.6 + (slot.frame.basis.x as Vector3) * 0.7 + Vector3(0, 0.4, 0), middle, "20_" + str(slot.id))
	var down: PackedVector3Array = map.path_between(map.points.hall, map.points.lab)
	_expect(not down.is_empty() and not map.path_between(map.points.yard_south, map.points.hall).is_empty(), "boarded up everywhere, every place can still be reached")

func _breaking() -> void:
	var map: CabinMap = game.cabin
	game.sandbox.god = true
	game.wave = 2
	game.phase = "wave"
	var player: Survivor = game.player
	# Everything shut: a Mauler has to come through the boards.
	await _stand(Vector3(0, 0.05, 2.5), Vector3(0, 1.2, 9.0))
	var one: Infected = game.spawn_enemy("mauler", "", Vector3(0, 0, 11.5))
	one.alert = true
	var total := 0
	for number in boards.standing:
		total += boards.count(number)
	var at_first := total
	var clock := 0
	var first_blow := -1
	var first_board := -1
	var shot_done := false
	while clock < 60 * 60 and one.global_position.z > 7.0 and not one.dead:
		player.health = 100.0
		await physics_frame
		clock += 1
		if first_blow < 0 and one.at_boards >= 0:
			first_blow = clock
		if not shot_done and first_blow >= 0 and clock == first_blow + 16:
			shot_done = true
			await _look(Vector3(1.6, 1.6, 5.6), Vector3(0, 1.2, 9.0), "30_mauler")
		if first_board < 0 and boards.count(_spot("front")) < int(boards.slots[_spot("front")].most):
			first_board = clock
	var now := 0
	for number in boards.standing:
		now += boards.count(number)
	_expect(first_blow > 0, "a Mauler beats against the boards (after %.1f s)" % (first_blow / 60.0))
	_expect(one.global_position.z < 7.5 or now < at_first, "and gets in: first board after %.1f s, in the house after %.1f s" % [(first_board - first_blow) / 60.0, (clock - first_blow) / 60.0])
	await _look(Vector3(1.6, 1.6, 4.6), Vector3(0, 0.8, 8.9), "31_durchbrochen")
	await _wipe()
	# A Crusher does not stop; a Charger blows itself up there.
	for kind: String in ["crusher", "charger", "juggernaut", "leech", "striker"]:
		await _fill("front")
		await _stand(Vector3(0, 0.05, 2.5), Vector3(0, 1.2, 9.0))
		var body: Infected = game.spawn_enemy(kind, "", Vector3(0, 0, 11.8))
		body.alert = true
		clock = 0
		var front := _spot("front")
		# (What blows itself up leaves a board or two.)
		while clock < 60 * 25 and boards.count(front) > (3 if kind == "charger" else 0):
			player.health = 100.0
			player.global_position = Vector3(0, 0.05, 2.5)
			await physics_frame
			clock += 1
		_expect(boards.count(front) <= (3 if kind == "charger" else 0), "%s: the front door gives way after %.1f s" % [kind, clock / 60.0])
		await _wipe()
	player.global_position = Vector3(0, 0.05, 2.5)
	# A blast.
	await _fill("front")
	game.explode(Vector3(0, 1.0, 9.8), 5.0, 0.0, 120.0, "blast")
	await _frames(3)
	_expect(boards.count(_spot("front")) < 5, "a grenade tears boards away (%d left)" % boards.count(_spot("front")))
	# The cellar: three boards.
	for number in range(boards.slots.size()):
		for index in boards.slots[number].planks.keys():
			boards.decide("pry", [number, index], false)
	await _fill("cellar_door")
	await _stand(Vector3(-5.0, 0.05, -7.9), Vector3(-2.6, 1.2, -7.9))
	await _fill("cellar_way")
	player.global_position = map.points.lab
	await _frames(3)
	var diver: Infected = game.spawn_enemy("mauler", "", Vector3(-7.0, 0, -5.0))
	diver.alert = true
	clock = 0
	while clock < 60 * 60 and boards.count(_spot("cellar_way")) > 0:
		player.health = 100.0
		player.global_position = map.points.lab
		await physics_frame
		clock += 1
	_expect(boards.count(_spot("cellar_door")) < 3 and boards.count(_spot("cellar_way")) < 3, "one Mauler breaks through both doors of the cellar in %.1f s (%s)" % [clock / 60.0, diver.global_position])
	await _wipe()
	# A companion is not shut out.
	player.global_position = Vector3(0, 0.05, 4.0)
	await _fill("front")
	var mate := Teammate.new()
	mate.game = game
	mate.look = "cru"
	game.mates.add_child(mate)
	mate.global_position = Vector3(0, 0.05, 11.0)
	await _frames(70)
	_expect((boards.slots[_spot("front")].body as StaticBody3D) in mate.get_collision_exceptions(), "companions climb through")
	mate.queue_free()
	await _frames(2)

func _test_room() -> void:
	game.story_in_checks = false
	game.start_run(true)
	await _frames(5)
	_expect(boards.standing.is_empty() and not boards.has_tool and boards.stock == 0 and not game.cabin.is_locked("wing"), "a new night has no boards of the old one")
	boards.equip()
	boards.nail_shut()
	await _frames(70)
	_expect(boards.stock == 6 and game.cabin.is_locked("wing") and boards.count(_spot("wing_hall")) == 9, "the test room boards the house up")
	await _stand(Vector3(3.5, 0.05, 3.25), Vector3(4.85, 1.2, 3.25))
	_expect("abhebeln" in boards.prompt(), "and there the boards come off at once")
	game.start_run(true)
	await _frames(5)
	_expect(not game.cabin.is_locked("wing") and boards.debris.get_child_count() == 0, "and it is open again in the next one")
