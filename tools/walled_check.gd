extends SceneTree
## A companion who has got into a hollow no way leads out of turns up by the survivor again,
## and an infected with a long reach walks round a wall instead of stopping before it.
##   Godot --headless --path . --fixed-fps 60 -s res://tools/walled_check.gd
var faults := 0
func _initialize() -> void:
	_go.call_deferred()
func _expect(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAULT ") + what)
	faults += 0 if ok else 1
func _go() -> void:
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	for i in 5: await physics_frame
	game.start_run()
	for i in 30: await physics_frame
	game.player.global_position = Vector3(0, 0.1, 2.6)
	var map: Node3D = game.cabin
	_expect(map.walled_in(Vector3(-0.5, 0, -2.6)), "the hollow counts as shut in")
	var wrong: Array = []
	var grid: AStarGrid2D = map.navigation[0]
	for x in range(-16, 17):
		for z in range(-12, 50):
			var at := Vector3(x * 0.5, 0, z * 0.5)
			if not grid.is_point_solid(Vector2i(x, z)) and map.walled_in(at):
				wrong.append(at)
	_expect(wrong.is_empty(), "no place one can walk to does (%s)" % str(wrong.slice(0, 5)))
	var mate: Teammate = game.team[0]
	mate.global_position = Vector3(-0.5, 0.05, -2.6)
	for i in 60 * 15:
		await physics_frame
		game.player.health = 100.0
	_expect(not map.walled_in(mate.global_position), "he is out again: %s" % mate.global_position)
	for other in game.team:
		other.set_physics_process(false)
		other.global_position = Vector3(0, 0.05, 40)
	game.player.set_physics_process(false)
	# A wall of the block between them: nearer than its reach, and no line.
	game.player.global_position = Vector3(-2.5, 0.05, -6.0)
	var beast: Infected = game.spawn_enemy("amalgam", "", Vector3(0, 0, 2.0))
	beast.health = 1.0e6
	var near := false
	for i in 60 * 25:
		await physics_frame
		game.player.health = 100.0
		near = near or (beast.global_position.distance_to(game.player.global_position) < 2.4 and beast._clear_line(game.player.global_position))
	_expect(near, "the Amalgam gets to him through the house (%s)" % beast.global_position)
	print("WALLED: %d faults" % faults)
	quit(1 if faults > 0 else 0)
