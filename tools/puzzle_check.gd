extends SceneTree
## (v0.95) The riddles of the rooms (AreaPuzzle), each played through in the test room as
## the button "raetsel:<area>" starts it: every step is gone through as a player would (he
## is put where the riddle points, [E] is pressed where it offers something, what has to
## burn is burnt, what has to die dies), and at every step the marker must point at
## something still to do. Headless:
##   Godot --headless --fixed-fps 60 --path . -s res://tools/puzzle_check.gd [-- --only=kaskade]

var game: Node3D
var faults: Array[String] = []
## --out=<dir> (with -Render): pictures of what each riddle puts up, and of the survivor's
## eye after each [E].
var out_dir := ""
var shot_count := 0
var seen: Dictionary = {}

func _shots(area: String, riddle: AreaPuzzle, tag: String) -> void:
	var spots: Array = []
	var goal := riddle.goal()
	if goal != Vector3.INF:
		spots.append(["goal", goal])
	for mark: Dictionary in riddle.marks():
		spots.append([str(mark.text).to_lower(), mark.pos])
	for use: Dictionary in riddle.uses():
		spots.append([str(use.key), use.at])
	if tag == "z":
		spots.append(["out", riddle.point("out")])
		spots.append(["middle", riddle.point("middle") + Vector3(0, 3.0, 0)])
	for k in range(spots.size()):
		var at: Vector3 = spots[k][1]
		if at == Vector3.INF:
			continue
		await _view(area, "%s_%d_%s" % [tag, k, str(spots[k][0])], at)

## A picture of a spot from a little way off, beside and above it, out of the room's middle.
func _view(area: String, file: String, at: Vector3) -> void:
	var middle: Vector3 = game.sandbox.puzzle.point("middle") if is_instance_valid(game.sandbox.puzzle) else at
	var from_dir := Vector3(middle.x - at.x, 0, middle.z - at.z)
	from_dir = from_dir.normalized() if from_dir.length() > 0.5 else Vector3(0, 0, 1)
	var eye := at + from_dir * 4.5 + Vector3(0, 2.0, 0) + from_dir.cross(Vector3.UP) * 1.2
	await game._capture_from(out_dir, "%s_%s.png" % [area, file], eye, at + Vector3(0, 0.8, 0), 62.0)

func _eye(area: String, file: String) -> void:
	shot_count += 1
	await game._capture(out_dir, "%s_eye_%02d_%s.png" % [area, shot_count, file])

func _initialize() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
		print("PUZZLE_WATCHDOG")
		quit(1))
	_run.call_deferred()

func _frames(count: int) -> void:
	for i in range(count):
		await process_frame

func _run() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 2
	game.start_run(true)
	await _frames(20)
	for area: String in AreaPuzzle.KINDS:
		if only != "" and area != only:
			continue
		await _play(area)
	print("PUZZLE_RESULT faults=%d" % faults.size())
	for fault in faults:
		print("PUZZLE_FAULT " + fault)
	quit(0 if faults.is_empty() else 1)

func _fault(area: String, text: String) -> void:
	faults.append("%s: %s" % [area, text])
	print("PUZZLE_FAULT %s: %s" % [area, text])

func _put(at: Vector3) -> void:
	var player: Survivor = game.player
	player.global_position = at + Vector3(0, 0.1, 0)
	player.velocity = Vector3.ZERO

## Turns the survivor's eye to a spot.
func _look(at: Vector3) -> void:
	var player: Survivor = game.player
	var to := at - player.camera.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	player.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())

func _play(area: String) -> void:
	var sandbox: Sandbox = game.sandbox
	shot_count = 0
	sandbox.visit(Sandbox.PUZZLE_VISIT + area)
	await _frames(40)
	var riddle: AreaPuzzle = sandbox.puzzle
	if riddle == null:
		_fault(area, "no riddle in the test room")
		return
	sandbox.god = true
	sandbox.frozen = true
	if out_dir != "":
		await _shots(area, riddle, "a")
	var steps := 0
	var last := ""
	var stuck := 0
	while not riddle.solved and steps < 400:
		steps += 1
		var goal := riddle.goal()
		var state := "%d|%s" % [riddle.step, str(riddle.lines())]
		stuck = stuck + 1 if state == last else 0
		last = state
		if stuck > 120:
			_fault(area, "stuck at step %d: %s" % [riddle.step, str(riddle.lines())])
			break
		var uses: Array = riddle.uses()
		if not uses.is_empty():
			var use: Dictionary = uses[0]
			_put(use.at - Vector3(0, 0, 0) + _beside(use.at))
			await _frames(2)
			_look(use.at + Vector3(0, 0.6, 0))
			await _frames(2)
			if not riddle.act(str(use.key), game.player):
				_fault(area, "[E] %s did nothing" % str(use.key))
				break
			print("PUZZLE %s step=%d used %s" % [area, riddle.step, str(use.key)])
			await _frames(3)
			if out_dir != "" and shot_count < 14:
				await _eye(area, "use_%s" % str(use.key))
			continue
		await _help(area, riddle, goal)
	if riddle.solved:
		print("PUZZLE_OK %s in %d moves" % [area, steps])
		if out_dir != "":
			# (What the end sets going - the cold glow of the reactor - takes a moment.)
			await create_timer(3.0).timeout
			await _shots(area, riddle, "z")
		riddle.finish()
		if game.player.hands_busy != "":
			_fault(area, "hands still busy after the riddle")
	else:
		_fault(area, "not solved: %s" % str(riddle.lines()))
	sandbox.drop_convoy()
	await _frames(5)

## Beside a spot, on its floor (not in it).
func _beside(at: Vector3) -> Vector3:
	return Vector3(0.9, 0, 0.9)

## What a player does where there is nothing to press: burn, kill, wait, walk along.
func _help(area: String, riddle: AreaPuzzle, goal: Vector3) -> void:
	match area:
		"gartenlabor":
			var growth: Dictionary = riddle.growths.box if riddle.step == 1 else riddle.growths.gate
			var at: Vector3 = growth.at
			_put(at + (riddle.box_face if riddle.step == 1 else riddle.gate_in) * 4.0 - Vector3(0, at.y - riddle.o.y - (4.2 if at.y - riddle.o.y > 4.0 else 0.0), 0))
			_look(at)
			var player: Survivor = game.player
			player.flame_left = 0.2
			await _frames(10)
		"sezierlabor":
			var scientist: Teammate = riddle.scientist
			var to: Vector3 = riddle.store_at if riddle.step == 1 else riddle.pad_at
			scientist.global_position = to
			_put(to + Vector3(1.5, 0, 0))
			await _frames(30)
		"kaskade":
			if riddle.step == 0:
				for man: Infected in riddle.unit:
					if is_instance_valid(man) and not man.dead:
						man.receive_hit(99999.0, Vector3.FORWARD, false, null)
				await _frames(20)
			else:
				for man: Infected in riddle.unit:
					if is_instance_valid(man) and man.dead:
						_put(man.global_position + Vector3(0.6, 0, 0))
						break
				await _frames(30)
		_:
			await _frames(30)
	if goal == Vector3.INF and not riddle.solved:
		print("PUZZLE %s step=%d no goal: %s" % [area, riddle.step, str(riddle.lines())])
