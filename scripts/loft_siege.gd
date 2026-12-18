extends RefCounted
## One attempt per night. Only actual players build up residence time.
const LIMIT := 55.0
const RUN := 4.4
const LANDING := 0.68
var residence := {}
var spent := false
var retry := 0.0
var broken: Dictionary = {}
var blocked_cells: Array = []
var collapse: Node3D
const Fracture := preload("res://scripts/farm_collapse.gd")

func clear() -> void:
	if is_instance_valid(collapse):
		var map := collapse.get_parent()
		_toggle(map.west_middle,false)
		for node in map.west_roof+map.west_gable:
			node.show()
		collapse.queue_free()
		collapse = null
	for entry in broken.values():
		if is_instance_valid(entry.root):
			_toggle(entry.bay,false)
			entry.root.queue_free()
	for pair in blocked_cells:
		pair[0].set_point_solid(pair[1],false)
	blocked_cells.clear()
	broken.clear()
	residence.clear()
	spent = false
	retry = 0

func _up(p: Vector3) -> bool:
	return p.y >= 3.05 and p.y < 6.2 and absf(p.x) < 13.1 and absf(p.z) < 9.1

func _people(game: Node3D) -> Array:
	var people := [game.player]
	if is_instance_valid(game.net.remote):
		people.append(game.net.remote)
	return people

func tick(game: Node3D, delta: float) -> void:
	if spent or game.wave == 9 or game.alive_count <= 0 or game.cabin.upper_bays.size() < 3:
		return
	retry -= delta
	for person in _people(game):
		var id: int = person.get_instance_id()
		var upstairs: bool = person.is_targetable() and _up(person.global_position)
		residence[id] = clampf(float(residence.get(id,0.0)) + delta*(1.0 if upstairs else -3.0),0,LIMIT)
		if not upstairs or residence[id] < LIMIT or retry > 0:
			continue
		retry = 1.0
		var order := [0,1,2]
		order.sort_custom(func(a,b): return person.position.distance_squared_to(game.cabin.upper_bays[a].centre) < person.position.distance_squared_to(game.cabin.upper_bays[b].centre))
		for i in order:
			var bay: Dictionary = game.cabin.upper_bays[i]
			var at := origin(game,bay,true)
			if at == Vector3.INF:
				continue
			spent = true
			var giant: Infected = game.spawn_enemy("reisser","",at)
			giant.set("side_index",i)
			giant.model.rotation.y = atan2(bay.out.x,0)
			return

func _hidden(game: Node3D, at: Vector3) -> bool:
	var space := game.get_world_3d().direct_space_state
	for person in _people(game):
		var eye: Vector3 = person.global_position + Vector3.UP*1.6
		var ahead: Vector3 = -person.global_basis.z
		if person == game.player:
			eye = person.camera.global_position
			ahead = -person.camera.global_basis.z
		if eye.distance_to(at) < 8:
			return false
		if ahead.dot((at+Vector3.UP*3-eye).normalized()) < -0.19:
			continue
		for y in [0.6,2.4,4.6,6.35]:
			for z in [-1.4,0.0,1.4]:
				var end := at + Vector3(0,y,z)
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye,end,1)).is_empty():
					return false
	return true

func origin(game: Node3D, bay: Dictionary, blind: bool) -> Vector3:
	var base := Vector3(bay.centre.x,0,bay.centre.z)
	var space := game.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	query.shape = box
	query.collision_mask = 1 | 16
	# The eastern lane ends at a fence. Keep the entire approach on the house side.
	for length: float in ([8] if bay.out.x > 0 else [14,11,8]):
		for offset: float in [0,-4,4,-7,7]:
			var start: Vector3 = base+bay.out*length+Vector3.BACK*offset
			var goal: Vector3 = base+bay.out*1.95
			box.size = Vector3(1.28,5.15,start.distance_to(goal)+1.28)
			query.transform = Transform3D(Basis.looking_at(goal-start),start.lerp(goal,0.5)+Vector3.UP*2.61)
			if space.intersect_shape(query,1).is_empty() and (not blind or _hidden(game,start)):
				return start
	return Vector3.INF

func _toggle(bay: Dictionary, opened: bool) -> void:
	for node in bay.nodes:
		node.visible = not opened
	for shape in bay.shapes:
		shape.set_deferred("disabled",opened)
	for node in bay.wreck:
		node.visible = opened

func next_style() -> int:
	var available := [0,1,2]
	for entry in broken.values():
		available.erase(entry.style)
	return available.pick_random() if not available.is_empty() else 0

func break_wall(game: Node3D, index: int, style := 0, rubble_seed := 1) -> void:
	if broken.has(index) or index < 0 or index >= game.cabin.upper_bays.size():
		return
	var bay: Dictionary = game.cabin.upper_bays[index]
	_toggle(bay,true)
	var rubble := Node3D.new()
	broken[index] = {"bay":bay, "root":rubble, "climber":null}
	game.cabin.add_child(rubble)
	rubble.position = bay.centre
	var out: Vector3 = bay.out
	var lip := out*LANDING
	var rng := RandomNumberGenerator.new()
	rng.seed = rubble_seed
	var half := [1.01,1.14,1.25][style] as float
	var drift: Vector3 = Vector3.BACK*([0.0,0.54,-0.51][style]+rng.randf_range(-0.09,0.09))
	broken[index].style = style
	broken[index].drift = drift
	var slope: Vector3 = out*(RUN-LANDING)-Vector3.UP*bay.centre.y+drift
	var fracture := Fracture.new(game.cabin,rubble_seed)
	fracture.build(rubble,out,drift,half,style)
	var ramp := StaticBody3D.new()
	rubble.add_child(ramp)
	broken[index].ramp = ramp
	# A single convex hull joins the slope and the flat landing. A box ending
	# directly at the wall catches the lower hemisphere of a walking capsule.
	var hull := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for z in [-half,half]:
		var edge := Vector3(0,0.015,z)
		points.append(edge-out*0.24)
		points.append(edge+lip)
		points.append(edge+lip+slope-Vector3.UP*0.02)
		points.append(edge+lip+slope-Vector3.UP*0.18)
		points.append(edge-out*0.24-Vector3.UP*0.19)
		# Solid core and flared foot. Keep the uphill face unchanged.
		points.append(Vector3(0,-bay.centre.y,z*1.6))
		points.append(Vector3(out.x*2.35,-bay.centre.y,z*1.55))
	hull.points = points
	var surface := CollisionShape3D.new()
	surface.shape = hull
	ramp.add_child(surface)
	ramp.collision_layer = 0
	ramp.create_tween().tween_callback(ramp.set_collision_layer.bind(1)).set_delay(0.79)
	for actor in game.get_tree().get_nodes_in_group("infected"):
		if actor.kind == "reisser":
			actor.add_collision_exception_with(ramp)
	if index == 0:
		_seal_door(game,rubble,fracture)
	if broken.size()==3 and not game.cabin.west_middle.is_empty():
		collapse = Node3D.new()
		game.cabin.add_child(collapse)
		var sequence := collapse.create_tween()
		sequence.tween_interval(0.86)
		sequence.tween_callback(_give_way.bind(game,rubble_seed))
	fracture.plume(game,rubble,Vector3.UP*0.74,out,1.24,9,0.02)
	fracture.plume(game,rubble,out*3.53+Vector3.DOWN*2.7,out,1.85,10,0.58)
	for i in 23:
		var shard := fracture.fragment(rubble,i)
		var from := Vector3(0,randf_range(0.3,2.6),randf_range(-1,1))
		shard.position = from
		var push := out*randf_range(1.6,5.7)+Vector3(0,randf_range(0.4,3.8),randf_range(-2,2))
		var toss := shard.create_tween()
		toss.tween_method(_toss.bind(shard,from,push),0.0,1.27,1.27)
		toss.tween_callback(shard.queue_free)
		if i%3 == 0:
			game.fx.dust(rubble.global_position+from,out)
	game.sounds.play_at("heli_crash",bay.centre,0.0,1.31)
	game.player.shake_from(bay.centre,0.62,24.0)

func _give_way(game: Node3D, seed_value: int) -> void:
	var map: CabinMap = game.cabin
	_toggle(map.west_middle,true)
	for node in map.west_roof+map.west_gable:
		node.hide()
	Fracture.new(map,seed_value+143).cave_in(game,collapse)

func _toss(t: float, board: Node3D, from: Vector3, push: Vector3) -> void:
	board.position = from+push*t+Vector3.DOWN*6.8*t*t
	board.rotation = Vector3(push.z,3,push.y)*t
	if board.position.y < -3.2:
		board.hide()

func _box(body: StaticBody3D, at: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.transform = Transform3D(basis,at)
	body.add_child(shape)

func _seal_door(game: Node3D, rubble: Node3D, fracture: Fracture) -> void:
	game.boards.bury_door()
	var jam := StaticBody3D.new()
	rubble.add_child(jam)
	jam.global_position = Vector3(-13,0,-4.75)
	fracture.bury_entrance(game,jam)
	_box(jam,Vector3.UP*1.25,Vector3(0.46,2.5,2.5))
	var grid: AStarGrid2D = game.cabin.navigation[0]
	for z in range(-12,-6):
		var cell := Vector2i(-26,z)
		if not grid.is_point_solid(cell):
			blocked_cells.append([grid,cell])
			grid.set_point_solid(cell,true)
	for enemy in game.get_tree().get_nodes_in_group("infected"):
		enemy.path.clear()
		enemy.repath_left = 0

func foot(index: int) -> Vector3:
	var bay: Dictionary = broken[index].bay
	return Vector3(bay.centre.x,0,bay.centre.z)+bay.out*RUN+broken[index].drift

func route(z: Infected, delta: float, target: Vector3) -> bool:
	if broken.is_empty():
		return false
	if z.loft_climb < 0:
		if not _up(target) and not z.has_meta("breach_wave"):
			return false
		z.loft_gate = -1
		for i in broken:
			if z.global_position.distance_squared_to(foot(i)) < 36:
				z.loft_gate = i
				break
	if not broken.has(z.loft_gate):
		return false
	var entry: Dictionary = broken[z.loft_gate]
	var bay: Dictionary = entry.bay
	var out: Vector3 = bay.out
	var start := foot(z.loft_gate)
	if z.loft_climb < 0:
		var last_climber: Infected = entry.climber if is_instance_valid(entry.climber) else null
		var diff := z.global_position-start
		if absf(diff.y)>0.6 or diff.dot(out)<-0.8 or diff.length()>6 or absf(diff.z)>3:
			return false
		if is_instance_valid(last_climber) and not last_climber.dead and last_climber.loft_climb >= 0 and last_climber.loft_climb < 0.29:
			return false
		if Vector2(diff.x,diff.z).length() > 0.24:
			# A barricade or a player can cut the approach off after the collapse.
			z.loft_approach += delta
			if z.loft_approach > 6:
				return false
			var dir := Vector3(-diff.x,0,-diff.z).normalized()
			z._ambient(delta,dir,true)
			z.velocity = dir*z.speed+Vector3.DOWN*1.8
			z.move_and_slide()
			return true
		entry.climber = z
		z.loft_climb = 0.0
		z.velocity = Vector3.ZERO
	z.loft_climb = minf(1,z.loft_climb+delta*0.34)
	z._ambient(delta,-out,true)
	var t := z.loft_climb
	if t < 0.81:
		z.global_position = start.lerp(bay.centre+out*LANDING,t/0.81)
	else:
		z.global_position = bay.centre+out*lerpf(LANDING,-1.14,(t-0.81)/0.19)
	if t >= 1:
		z.loft_climb = -1
		z.loft_approach = 0
		z.remove_meta("breach_wave")
		z.path.clear()
		z.repath_left = 0
	return true
