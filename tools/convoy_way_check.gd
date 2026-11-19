extends SceneTree
## (v0.94) The rocket launcher's night, as it is played (the menu's TOKIO-SIMULATION, seeds
## of --seeds=a..b): the director is taken up at the terminal, the steel door is blown, and a
## bot walks from the hall through the doorway to wherever the director's marker then is,
## stepping its own body along the way (CharacterBody3D.test_move), so that a wall in the
## way stops it as it would stop a player. It must go through the passage behind the door,
## never back through the hall's other doorway.
##   Godot --headless --fixed-fps 60 --path . -s res://tools/convoy_way_check.gd -- --seeds=1-6

var game: Node3D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var first := 1
	var last := 6
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="):
			var pair := arg.trim_prefix("--seeds=").split("-")
			first = int(pair[0])
			last = int(pair[pair.size() - 1])
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var faults: Array[String] = []
	for seed_value in range(first, last + 1):
		var fault := await _night(seed_value, out)
		if fault != "":
			faults.append("seed %d: %s" % [seed_value, fault])
	if faults.is_empty():
		print("CONVOY_WAY_CHECK OK")
	else:
		for f in faults:
			print("FAULT ", f)
		print("CONVOY_WAY_CHECK FAILED %d" % faults.size())
	quit(0 if faults.is_empty() else 1)

func _night(seed_value: int, out: String) -> String:
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
		await process_frame
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 2
	var night := HiveLayout.plan(seed_value, HiveLayout.ROOM_TOKYO)
	night["tokyo_job"] = TokyoTasks.CONVOY
	var hive: HiveDirector = game.hive
	hive.night = night
	hive.night_fresh = true
	hive.resume_at = "terminal"
	game.start_run()
	for i in range(60):
		await physics_frame
	var map: HiveMap = game.cabin
	var tasks: TokyoTasks = hive.tokyo_tasks
	var seams := []
	for chain: Dictionary in map.night.get("chains", []):
		seams.append("%s:%s>%s" % [chain.get("seam", "?"), chain.get("out", ""), chain.get("in", "")])
	print("seed %d: %s chains %s lifts %s" % [seed_value, map.night.get("key", ""), seams, map.night.get("lifts", [])])
	if tasks == null or tasks.convoy == null:
		return "no rocket launcher"
	for mate: Teammate in game.team:
		mate.set_physics_process(false)
		mate.set_process(false)
	tasks.convoy.told = true
	tasks.convoy._blow()
	for i in range(10):
		await physics_frame
	var player: Survivor = game.player
	var start: Vector3 = tasks.convoy.door_at() + Vector3(5.0, 0, 0)
	start.y = HiveMap.UNDER
	player.global_position = start + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	await physics_frame
	var goal: Vector3 = hive.marker
	if map.door_of.has("tk_breach_guard"):
		var mid := Vector3(40.0, HiveMap.UNDER, HiveMap.BREACH_Z)
		var inner: PackedVector3Array = map.path_between(mid, Vector3(0, HiveMap.UNDER, -355.0))
		print("  guard door open %s, from the passage to the checkpoint %d points, ends %s" % [map.door_open("tk_breach_guard"), inner.size(), inner[inner.size() - 1] if inner.size() > 0 else "-"])
		if "--probe" in OS.get_cmdline_user_args():
			var level := map.level_of(mid + Vector3(0, 0.3, 0))
			var grid: AStarGrid2D = map.navigation[level]
			for zz in range(-724, -706):
				var row := ""
				for xx in range(8, 50):
					var cell := Vector2i(xx, zz)
					row += "?" if not grid.is_in_boundsv(cell) else ("#" if grid.is_point_solid(cell) else ".")
				print("ROW %.1f %s" % [zz * 0.5, row])
			var strip: Rect2 = map.door_of.tk_breach_guard.strip
			print("STRIP ", strip)
			for rect in map.obstacles[level]:
				if (rect as Rect2).intersects(strip):
					print("OBSTACLE ", rect)
		for door: Dictionary in map.doors:
			if str(door.a) == "guard" or str(door.get("b", "")) == "guard":
				print("    door %s-%s %s shut=%s kind=%s pos=%s" % [door.a, door.get("b", ""), door.get("name", ""), door.shut, door.kind, door.pos])
	print("  after the blast: stage %s goal '%s' marker %s" % [hive.stage, hive.goal, goal.snapped(Vector3.ONE * 0.1)])
	# The bot walks: along the way the map gives, its body moved step by step.
	var hall_x: float = tasks.convoy.hall.origin.x - TokyoHall.TK_HALL
	var walked := 0.0
	var through := false
	var back_out := false
	var stuck := ""
	var steps := 0
	var visited: Array[String] = []
	while steps < 6000:
		var here := player.global_position
		if Vector2(here.x - goal.x, here.z - goal.z).length() < 2.0:
			break
		var route: PackedVector3Array = map.path_between(here, goal)
		if route.size() < 2:
			stuck = "no way from %s" % here.snapped(Vector3.ONE * 0.1)
			break
		var aim := route[1]
		if route.size() > 2 and Vector2(aim.x - here.x, aim.z - here.z).length() < 0.3:
			aim = route[2]
		var flat := Vector3(aim.x - here.x, 0, aim.z - here.z)
		var move := flat.limit_length(0.25)
		var hit := KinematicCollision3D.new()
		if player.test_move(player.global_transform, move + Vector3(0, 0.02, 0), hit, 0.001, true) and hit.get_normal().y < 0.5 and not _slide_door(map, hit):
			# (A wall: a slide along it as the body does, once; stopped if that does not help either.)
			var slid := move.slide(hit.get_normal())
			if slid.length() < 0.02 or player.test_move(player.global_transform, slid + Vector3(0, 0.02, 0)):
				var body := hit.get_collider() as CollisionObject3D
				var what := str(hit.get_collider())
				if body != null:
					var owner_id := body.shape_find_owner(hit.get_collider_shape_index())
					var node := body.shape_owner_get_owner(owner_id) as Node3D
					var shape := body.shape_owner_get_shape(owner_id, 0)
					what = "%s %s at %s size %s" % [body.get_path(), node.name if node != null else "?", node.global_position.snapped(Vector3.ONE * 0.01) if node != null else Vector3.ZERO, (shape as BoxShape3D).size if shape is BoxShape3D else str(shape)]
				var rooms: Array[String] = []
				for room: Dictionary in map.rooms:
					if (room.outer as Rect2).grow(0.5).has_point(Vector2(here.x, here.z)):
						rooms.append(str(room.id))
				stuck = "a wall at %s (%s; rooms %s)" % [(here + move).snapped(Vector3.ONE * 0.1), what, rooms]
				break
			move = slid
		player.global_position = here + move
		var room_id := str(map.room_at(here + move).get("id", "-"))
		if visited.is_empty() or visited[visited.size() - 1] != room_id:
			visited.append(room_id)
		walked += move.length()
		steps += 1
		if here.x < hall_x - 1.0 and absf(here.z - HiveMap.BREACH_Z) < 2.5:
			through = true
		# Back into the hall after having been in the passage, or round by the terminal.
		if through and here.x > hall_x + 1.0:
			back_out = true
		if steps % 4 == 0:
			await physics_frame
	var at := player.global_position
	print("  walked %.0f m in %d steps, ended at %s (%s), through the passage %s%s" % [walked, steps, at.snapped(Vector3.ONE * 0.1), str(map.room_at(at).get("id", "-")), through, "" if stuck == "" else ", STUCK: " + stuck])
	print("  rooms: ", " > ".join(PackedStringArray(visited)))
	if out != "":
		await _shot(out, "seed%d_end" % seed_value, Vector3(map.room_of.tokyo_breach.outer.position.x + 14.0, HiveMap.UNDER + 1.7, HiveMap.BREACH_Z), Vector3(map.room_of.tokyo_breach.outer.position.x - 4.0, HiveMap.UNDER + 1.3, HiveMap.BREACH_Z))
	if stuck != "":
		return "stuck: " + stuck
	if not through or back_out:
		return "the way to %s does not go through the blown door (stage %s)" % [goal.snapped(Vector3.ONE * 0.1), hive.stage]
	# (On a night whose marker lies at the far end of the administration it is a long walk.)
	if walked > 160.0:
		return "the way through the passage is %.0f m long" % walked
	return ""

## A sliding door opens by itself before whoever comes up to it: it does not stop the bot.
func _slide_door(map: HiveMap, hit: KinematicCollision3D) -> bool:
	var body := hit.get_collider() as CollisionObject3D
	if body == null:
		return false
	var node := body.shape_owner_get_owner(body.shape_find_owner(hit.get_collider_shape_index()))
	for door: Dictionary in map.doors:
		if door.get("shape") == node and str(door.kind) == "slide":
			return true
	return false

func _shot(folder: String, name: String, from: Vector3, to: Vector3) -> void:
	var camera := Camera3D.new()
	camera.fov = 70.0
	game.add_child(camera)
	camera.current = true
	game.player.global_position = from - Vector3(0, 1.6, 0)
	camera.global_position = from
	camera.look_at(to, Vector3.UP)
	for i in range(40):
		await process_frame
	var path := folder.path_join(name + ".png")
	root.get_texture().get_image().save_png(path)
	print("SHOT ", path)
	camera.queue_free()
