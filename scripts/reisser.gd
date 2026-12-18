extends Infected
const STAND := 1.95
const STEP := 0.65
const AREA := Rect2i(-38,-30,77,61)
var side_index := 0
var swing := 0.0
var strokes := 0
var contact := false
var lanes := AStarGrid2D.new()
var surveyed := 0
var trail := PackedVector3Array()
var retry_at := 0.0
var claw := 0.0
var victim: Node3D
var drive := Vector3.ZERO
var stuck := 0.0
var hunting := false
var retreat := 0.0

func mouth() -> Vector3:
	return model.skull_position()

func show_cue(action: String, args: Array) -> void:
	match action:
		"wrench":
			model.call("wrench",float(args[0]),int(args[1]) if args.size()>1 else 0)
			game.sounds.play_at("bear_attack",mouth(),2.0,0.73)
		"rake":
			model.call("rake",args[0])
			game.sounds.play_at("bear_attack",mouth(),1.0,0.95)
		"splinter":
			game.fx.dust(args[0],args[1])
			game.player.shake_from(args[0],0.28,19.0)
			game.sounds.play_at("bio_growl",args[0],4.0,0.71)
		_:
			super(action,args)

# A tall body cannot use the regular paths under porches or through doors.
# Sample the exterior in small strips during the first approach.
func _survey() -> void:
	if surveyed >= AREA.size.y:
		return
	if surveyed == 0:
		lanes.region = AREA
		lanes.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		lanes.update()
	var query := PhysicsShapeQueryParameters3D.new()
	var probe := CapsuleShape3D.new()
	probe.radius = 0.68
	probe.height = 5.18
	query.shape = probe
	query.collision_mask = 17
	var space := get_world_3d().direct_space_state
	for row in range(surveyed,mini(surveyed+2,AREA.size.y)):
		for x in range(AREA.position.x,AREA.end.x):
			var cell := Vector2i(x,row+AREA.position.y)
			var p := _point(cell)
			query.transform = Transform3D(Basis.IDENTITY,p+Vector3.UP*2.65)
			if (absf(p.x)<14 and absf(p.z)<10) or not space.intersect_shape(query,1).is_empty():
				lanes.set_point_solid(cell,true)
	surveyed += 2

func _point(cell: Vector2i) -> Vector3:
	return Vector3(cell.x*STEP,0,cell.y*STEP)

func _cell(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x/STEP),roundi(at.z/STEP)).clamp(AREA.position,AREA.end-Vector2i.ONE)

func _open(at: Vector3) -> Vector2i:
	var base := _cell(at)
	if not lanes.is_point_solid(base):
		return base
	var best := base
	var gap := INF
	for y in range(AREA.position.y,AREA.end.y):
		for x in range(AREA.position.x,AREA.end.x):
			var cell := Vector2i(x,y)
			var d := cell.distance_squared_to(base)
			if d < gap and not lanes.is_point_solid(cell):
				best = cell
				gap = d
	return best

func _goal(bay: Dictionary) -> Vector3:
	return Vector3(bay.centre.x,0,bay.centre.z)+bay.out*STAND

func _plan(target: Vector3) -> void:
	trail.clear()
	var start := _open(global_position)
	var shortest := INF
	var sites: Array = game.cabin.upper_bays
	var siege = game.farm_events.siege
	hunting = siege.broken.size() == sites.size()
	for i in range(sites.size()):
		if not hunting and siege.broken.has(i):
			continue
		var goal := _goal(sites[i])
		var cost := 0.0
		if hunting:
			if absf(target.x)>14 or absf(target.z)>10:
				goal = target
			else:
				cost = goal.distance_to(target)
		var cells := lanes.get_id_path(start,_open(goal))
		if cells.is_empty() or cost+cells.size()*STEP >= shortest:
			continue
		shortest = cost+cells.size()*STEP
		side_index = i
		trail.clear()
		for cell in cells:
			trail.append(_point(cell))
		if not hunting:
			trail.append(goal)
	retry_at = 1.4
	stuck = 0.0

func _walk(delta: float, dir: Vector3, pace: float) -> void:
	_ambient(delta,dir,true)
	# Ease changes in heading, with faster braking near the wall.
	drive = drive.move_toward(dir*pace,delta*(10.5 if pace>0 else 17.0))
	velocity.x = drive.x
	velocity.z = drive.z
	velocity.y = -0.5 if is_on_floor() else velocity.y-GRAVITY*delta
	var prev := global_position
	move_and_slide()
	if pace>0 and global_position.distance_to(prev)<pace*delta*0.18:
		stuck += delta
	else:
		stuck = 0

func _reachable(person: Node3D, radius: float) -> bool:
	if not is_instance_valid(person) or not person.is_targetable():
		return false
	var d := person.global_position-global_position
	if Vector2(d.x,d.z).length() > radius or d.y < -0.7 or d.y > 3.75:
		return false
	var from := global_position+Vector3.UP*(d.y+1.12)
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,person.global_position+Vector3.UP*1.12,17)).is_empty()

func _defend(delta: float) -> bool:
	claw -= delta
	if claw <= 0 and swing <= 0.2:
		for person in game.survivors:
			if _reachable(person,spec.reach) and (person.position.y < 2.0 or hunting or game.farm_events.siege.broken.has(side_index)):
				victim = person
				claw = 2.4
				struck = false
				break
	if claw <= 1.02 or not is_instance_valid(victim):
		return false
	var offset := victim.global_position-global_position
	var dir := Vector3(offset.x,0,offset.z).normalized()
	_walk(delta,dir,0)
	if claw+delta > 2.2 and claw <= 2.2:
		cue("rake",[Vector3(0,offset.y+1.32,-minf(3.0,Vector2(offset.x,offset.z).length()))])
	if claw <= 1.67 and not struck:
		struck = true
		if _reachable(victim,spec.reach+0.22) and facing().dot(dir)>0.42:
			victim.receive_damage(float(spec.damage)*harm(),global_position,"",Skills.kind_of(self))
	return true

func _own(delta: float, _target: Vector3, _distance: float, _same_floor: bool) -> bool:
	_survey()
	var siege = game.farm_events.siege
	if side_index >= game.cabin.upper_bays.size():
		return true
	retry_at -= delta
	swing -= delta
	if _defend(delta):
		return true
	var bay: Dictionary = game.cabin.upper_bays[side_index]
	var out: Vector3 = bay.out
	if retreat > 0:
		if swing > 0.21:
			_walk(delta,-out,0)
			return true
		retreat -= delta
		_walk(delta,Vector3.BACK*(-signf(bay.centre.z)),speed)
		if retreat <= 0:
			_plan(_target)
		return true
	if stuck > 0.9 and surveyed >= AREA.size.y:
		if not trail.is_empty():
			lanes.set_point_solid(_cell(trail[0]),true)
		_plan(_target)
		return true
	if hunting or siege.broken.has(side_index):
		if retry_at <= 0:
			_plan(_target)
			return true
	while not trail.is_empty() and global_position.distance_to(trail[0]) < 0.21:
		trail.remove_at(0)
	if trail.is_empty() and (hunting or siege.broken.has(side_index)):
		_walk(delta,-out,0)
		return true
	var diff: Vector3 = (_goal(bay) if trail.is_empty() else trail[0])-global_position
	diff.y = 0
	if diff.length() > 0.115:
		var pace := speed if trail.size()>1 else minf(speed,sqrt(15*diff.length()))
		_walk(delta,diff.normalized(),pace)
		return true
	_walk(delta,-out,0)
	if drive.length()>0.01 or facing().dot(-out) < 0.9998:
		return true
	if swing <= 0:
		swing = 2.25
		contact = false
		cue("wrench",[absf(global_position.x-bay.centre.x),strokes])
	if not contact and swing <= 1.37:
		contact = true
		strokes += 1
		cue("splinter",[bay.centre+Vector3.UP*1.33,out])
	if strokes >= 3 and swing < 1.04:
		var event := [side_index,siege.next_style(),randi()]
		game.farm_events.present("loft",event)
		if game.net.hosting:
			game.net.send_farm_event("loft",event)
		var start: Vector3 = siege.foot(side_index)
		for i in 2:
			var follower: Infected = game.spawn_enemy("mauler","",start+out*(1.18+i*1.95))
			follower.set_meta("breach_wave",true)
		strokes = 0
		retreat = 1.2
	return true
