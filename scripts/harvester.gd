class_name Harvester
extends Infected
## The combine harvester: an infected farmer drives it over the yard (2026-12-13, Henry's
## idea and design). It drives like the heavy thing it is (no path-walking: its own steering
## with the rear wheels, slow to pull away and slow to stop), flattens what stands about
## (FarmWreckage) and tears apart whoever gets into the running reel in front - survivors at
## one blow, and the infected just as well, so that it can be lured through a horde.
## Now and then it revs up and charges at somebody (a second's warning: horn, engine,
## reel). With one hand the driver fires a grenade launcher at open ground near the
## survivors; a ring on the ground shows where the grenade comes down.
##
## To stop it one shoots the driver, who sits in the open cab: nothing harms the metal, and
## a blast only counts right beside him (BLAST_NEAR). Then it rolls to a stop and blows up;
## the wreck lies about for a while. It belongs to the round: the round ends when it does.
## The look and the ride are HarvesterVisual's. Host and guest of a co-op match both run
## that; what it does is the host's to decide (cues).

const METAL_SHARE := 0.0
## How near to the middle of a headlight a bullet has to land, or a blast has to go off.
const LAMP_NEAR := 0.3
const LAMP_BLAST := 2.6
## How near to the driver a blast has to go off to harm him.
const BLAST_NEAR := 2.4
## A flamethrower has to be held at him: the cosine of how far off it may point.
const FLAME_AIM := 0.965
## Who stays in the farmhouse for so many seconds while it is about draws it to the walls:
## it rams one after the other until he comes out. CAMP_AFTER: what is left of that time
## after a wall has gone.
const CAMP_SECONDS := 18.0
const CAMP_AFTER := 9.0
## Speeds (m/s), how fast it gets there, how hard it brakes.
const CRUISE := 5.2
const CHARGE := 10.5
const PULL := 2.3
const PULL_CHARGE := 4.2
const BRAKE := 5.0
## Between the axles, the tightest turn, the side force it takes in a bend.
const WHEELBASE := 2.16
const FRONT_AXLE := 0.78
const TIGHTEST := 4.4
const SIDE_MOST := 4.2
## The front: half its width, from where to where it reaches ahead of the origin.
const REEL_HALF := 2.3
const REEL_NEAR := 3.0
const REEL_FAR := 5.5
const REEL_TOP := 1.9
const BODY_HALF := Vector2(1.72, 2.9)
const BODY_HARM := 38.0
## The charge: from where to where, its wind-up, its longest time and the rest after it.
const CHARGE_RANGE := Vector2(10.0, 32.0)
const CHARGE_WIND := 1.1
const CHARGE_TIME := 4.5
const CHARGE_REST := Vector2(5.0, 9.0)
## The grenades: how often, how far, how long he aims, the blast.
const FIRE_REST := Vector2(4.5, 7.5)
const FIRE_RANGE := Vector2(9.0, 50.0)
const AIM_TIME := 0.9
const BLAST := [5.0, 62.0, 130.0]
## What it does to a boss that stands in its way.
const BOSS_HARM := 450.0
const COAST := 2.3
## The ramming of a house wall: how long it waits before the first and between two, and how
## many it breaks at most in one life.
const RAM_REST := Vector2(16.0, 28.0)
const RAM_MOST := 2
const RAM_AGAIN := 0.4
## How far the reel goes into the wall.
const RAM_DEPTH := 0.5
const WRECK_TIME := 40.0

var farm: FarmWreckage
var hull: AnimatableBody3D
var chest_box: StaticBody3D
## The headlights as targets of their own (see _struck_lamp).
var lamp_boxes: Array[StaticBody3D] = []
var yaw := 0.0
var pace := 0.0
var turning := 0.0
var mode := "drive"
var mode_left := 0.0
var route := PackedVector3Array()
var route_at := 0
var goal_left := 0.0
var charge_rest := 6.0
var fire_rest := 5.0
var aim_left := -1.0
var aim_spot := Vector3.ZERO
var stalled := 0.0
var back_turn := 1.0
var backs := 0
## Where it last hit something; wedged in (backs high, not moved), it forces its way out.
var stuck_at := Vector3.INF
var last_hit: Dictionary = {}
var metal := false
var flesh_frame := -1
var camped := 0.0
var announced := false
var metal_frame := -1
var engine: AudioStreamPlayer3D
var rattle: AudioStreamPlayer3D
var puppet_pace := 0.0
var wreck_left := -1.0
var blown_up := false
var blocked_cells: Array = []
## Counted for the checks.
var mown := 0
var smashed := 0
var shots := 0
var charges := 0
var reversals := 0
var rams := 0
var ram_rest := 12.0
var ram_most := RAM_MOST
var ram := -1
var ram_left := 0.0

## Where it comes into the yard: an open place at the edge, out of the survivors' sight.
static func entry(game_node: Node3D) -> Vector3:
	var land := FarmWreckage.of(game_node)
	if land == null:
		return Vector3.INF
	var best := Vector3.INF
	var rating := -INF
	for i in range(400):
		var cell := Vector2i(randi_range(-47, 47), randi_range(-46, 54))
		if not land.ways.is_in_boundsv(cell) or land.ways.is_point_solid(cell):
			continue
		var at := Vector3(cell.x, 0, cell.y)
		var near := INF
		for body in game_node.survivors:
			if is_instance_valid(body):
				near = minf(near, (body as Node3D).global_position.distance_to(at))
		var edge := maxf(absf(at.x), absf(at.z - 4.0))
		var worth := minf(near, 45.0) + edge * 0.8 + randf() * 14.0
		if near > 22.0 and worth > rating and land.free_at(at) > 4.0 and land.free_at(at - at.normalized() * 5.0) > 3.0 and land.way(at, Vector3(0, 0, 20)).size() > 4:
			rating = worth
			best = at
	return best

func _ready() -> void:
	super._ready()
	alert = true
	collision_layer = 0
	collision_mask = 0
	for role in voices:
		voices[role] = ""
	farm = FarmWreckage.of(game)
	yaw = model.rotation.y
	if not puppet:
		face_way()
	net_yaw = yaw
	charge_rest = randf_range(5.0, 8.0)
	fire_rest = randf_range(4.0, 6.0)
	ram_rest = randf_range(6.0, 16.0)
	ram_most = RAM_MOST if randf() < RAM_AGAIN else 1
	_build_hull()
	engine = _loop_player("truck_engine", 2.0, 14.0)
	rattle = _loop_player("harvester_reel", -2.0, 8.0)
	rattle.position = Vector3(0, 1, -4)
	if not is_instance_valid(game.boss):
		game.boss = self
	game.hud.announce("MÄHDRESCHER", "Weg von der Haspel: sie tötet sofort. Schieß auf den Fahrer.", 5)
	game.sounds.play_at("truck_horn", global_position + Vector3.UP * 3, 4.0, 0.72)

## Its nose down the way into the yard, so that it need not turn round between the trees.
func face_way() -> void:
	yaw = atan2(position.x, position.z)
	if farm != null:
		var inwards := farm.way(position, Vector3(0, 0, 20))
		if inwards.size() > 4:
			var to := inwards[mini(9, inwards.size() - 1)] - position
			yaw = atan2(-to.x, -to.z)
	model.rotation.y = yaw

func _body() -> HarvesterVisual:
	return model as HarvesterVisual

func _loop_player(kind_name: String, volume: float, reach: float) -> AudioStreamPlayer3D:
	var voice_player := AudioStreamPlayer3D.new()
	var sound := (load("res://assets/sounds/%s.wav" % kind_name) as AudioStreamWAV).duplicate() as AudioStreamWAV
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_begin = 0
	sound.loop_end = int(sound.get_length() * sound.mix_rate)
	voice_player.stream = sound
	voice_player.bus = "Field"
	voice_player.volume_db = volume
	voice_player.unit_size = reach
	voice_player.max_distance = 110.0
	voice_player.position = Vector3(0, 2, 0)
	model.add_child(voice_player)
	voice_player.play(randf() * sound.get_length() * 0.9)
	return voice_player

func _build_hull() -> void:
	hull = AnimatableBody3D.new()
	hull.sync_to_physics = false
	hull.collision_layer = 4
	hull.collision_mask = 0
	hull.set_meta("infected", self)
	model.add_child(hull)
	# The body behind the cab, deck and front wheels, rear wheels, roof, feeder, header.
	for part in [[Vector3(0, 2.15, 0.95), Vector3(2.4, 2.5, 3.8)], [Vector3(0, 0.95, -1.5), Vector3(2.6, 1.3, 2.4)], [Vector3(0, 0.85, -0.78), Vector3(3.36, 1.7, 1.7)], [Vector3(0, 0.55, 1.38), Vector3(2.5, 1.1, 1.1)], [Vector3(0, 3.28, -1.85), Vector3(2.0, 0.28, 2.0)], [Vector3(0, 0.95, -2.9), Vector3(1.1, 0.8, 1.2)], [Vector3(0, 0.62, -4.1), Vector3(4.4, 0.95, 2.0)]]:
		var box := BoxShape3D.new()
		box.size = part[1]
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = part[0]
		hull.add_child(shape)
	# The driver's chest is a hit zone like his head.
	chest_box = StaticBody3D.new()
	chest_box.collision_layer = 8
	chest_box.collision_mask = 0
	chest_box.set_meta("infected", self)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25
	capsule.height = 0.85
	var chest_shape := CollisionShape3D.new()
	chest_shape.shape = capsule
	chest_shape.position.y = -0.12
	chest_box.add_child(chest_shape)
	add_child(chest_box)
	for i in range(2):
		var lamp_box := StaticBody3D.new()
		lamp_box.collision_layer = 8
		lamp_box.collision_mask = 0
		lamp_box.set_meta("infected", self)
		var box := BoxShape3D.new()
		box.size = Vector3(0.36, 0.24, 0.16)
		var shape := CollisionShape3D.new()
		shape.shape = box
		lamp_box.add_child(shape)
		add_child(lamp_box)
		lamp_boxes.append(lamp_box)

# ---------------------------------------------------------------- being shot at

## Whether a bullet struck the driver or the machine.
func head_struck(_zone: bool, point: Vector3) -> bool:
	var body := _body()
	var head := body.head_position()
	metal = point.distance_to(body.chest_position() - Vector3(0, 0.12, 0)) > 0.62 and point.distance_to(head) > 0.36
	if metal:
		metal_frame = Engine.get_physics_frames()
	else:
		flesh_frame = Engine.get_physics_frames()
	return point.distance_to(head) < 0.24

## A bullet in one of the headlights puts it out. Whoever fired it sees that at once; the
## host tells the other player.
func _struck_lamp(point: Vector3, near: float = LAMP_NEAR) -> void:
	var body := _body()
	for i in range(2):
		if not body.lamp_dead[i] and body.lamp_position(i).distance_to(point) < near:
			if puppet:
				show_cue("lamp", [i])
				game.net.report_lamp(self, i)
			else:
				cue("lamp", [i])

func hide_share(point: Vector3) -> float:
	if metal and not dead:
		_struck_lamp(point)
	return METAL_SHARE if metal else 1.0

## (Asked right after a hit: whether that one rang off the metal.)
func hardened() -> bool:
	var now := Engine.get_physics_frames()
	return metal_frame == now and flesh_frame != now and not dead

## What does not reach the driver does not count.
func receive_hit(amount: float, direction: Vector3, headshot: bool = false, source: Node = null) -> void:
	if amount > 0.0:
		super.receive_hit(amount, direction, headshot, source)

func blast_gap(center: Vector3) -> float:
	if not puppet and not dead:
		_struck_lamp(center, LAMP_BLAST)
	var gap := chest().distance_to(center)
	return gap if gap < BLAST_NEAR else INF

func flame_point() -> Vector3:
	return chest()

func flame_cone(_wide: float) -> float:
	return FLAME_AIM

## (A fire on the ground burns under the machine, not in the cab.)
func in_ground_fire() -> bool:
	return false

func chest() -> Vector3:
	return _body().chest_position()

func facing() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))

func mouth() -> Vector3:
	return _body().head_position()

func blown(_direction: Vector3, _speed: float) -> void:
	pass

func shove(direction: Vector3, _speed: float, _seconds: float, damage: float, source: Node = null) -> void:
	receive_hit(damage * METAL_SHARE, direction, false, source)

## A flashbang: the driver lets go of everything for a moment.
func stun(seconds: float) -> void:
	if dead or seconds <= 0.0:
		return
	stalled = maxf(stalled, seconds * 0.7)
	aim_left = -1.0
	cue("stall", [stalled])

func _show_flames(on: bool) -> void:
	super._show_flames(on)
	if flames != null:
		flames.position = model.basis * Vector3(0.0, 1.9, -1.5)

# ---------------------------------------------------------------- the mind

func _physics_process(delta: float) -> void:
	if puppet:
		_follow(delta)
		return
	if dead:
		_run_out(delta)
		return
	if farm == null:
		_body().animate(delta, 0.0)
		return
	if burn_left > 0.0:
		_burn(delta)
		if dead:
			return
	mode_left -= delta
	goal_left -= delta
	charge_rest -= delta
	ram_rest -= delta
	ram_left -= delta
	stalled = maxf(0.0, stalled - delta)
	prey = game.nearest_survivor(global_position, prey)
	_watch_house(delta)
	var tame := calm()
	if tame and (mode in ["wind", "charge", "ram_wind", "ram"] or ram >= 0):
		# It lets go of whatever it was at.
		if mode != "drive":
			cue("rev", [false])
		mode = "drive"
		ram = -1
		goal_left = 0.0
	if not announced:
		announced = true
		_speak("harvester_seen", "harvester", 1.0 if not game.told.has("harvester") else 0.4)
		game.told["harvester"] = true
	var want := CRUISE
	var bend := 0.0
	var engine_pull := PULL
	match mode:
		"drive":
			# Ready to charge and nothing between: it turns its nose on him first.
			bend = _bend_to(prey.global_position if not tame and ram < 0 and not _camping() and charge_rest <= 0.0 and _may_turn_on() else _along_route(delta))
			# Slower where it has to turn hard, and where it gets tight.
			want = CRUISE * clampf(1.15 - absf(bend) * 0.75, 0.42, 1.0)
			if _room_ahead() < 3.0:
				want = minf(want, 2.4)
			if tame:
				pass
			elif charge_rest <= 0.0 and stalled <= 0.0 and not _camping() and _may_charge():
				mode = "wind"
				mode_left = CHARGE_WIND
				cue("rev", [true])
			elif ram >= 0:
				if ram_left <= 0.0 or farm.things[ram].gone:
					_give_up_ram()
				elif stalled <= 0.0 and _before_wall():
					mode = "ram_wind"
					if _camping():
						_speak("harvester_wall", "harvester_wall", 0.8)
					mode_left = CHARGE_WIND
					cue("rev", [true])
			elif ram_rest <= 0.0 and (rams < ram_most or _camping()) and stalled <= 0.0:
				_seek_wall()
		"wind":
			want = 1.6
			bend = _bend_to(prey.global_position)
			if mode_left <= 0.0:
				mode = "charge"
				mode_left = CHARGE_TIME
				charges += 1
		"ram_wind", "ram":
			want = 1.8 if mode == "ram_wind" else CHARGE
			engine_pull = PULL_CHARGE
			bend = clampf(_bend_to(farm.things[ram].at + farm.things[ram].out * 2.0 if _nose_to_wall() > 2.0 else global_position + facing() * 9.0), -0.6, 0.6)
			if mode == "ram_wind" and mode_left <= 0.0:
				mode = "ram"
				mode_left = 6.0
			elif mode == "ram" and mode_left <= 0.0:
				_give_up_ram()
		"charge":
			want = CHARGE
			engine_pull = PULL_CHARGE
			var to := prey.global_position - global_position
			# Once it is close it no longer follows: whoever jumps aside is safe.
			if to.length() > 8.5:
				bend = clampf(_bend_to(prey.global_position + _speed_of(prey) * 0.35), -0.6, 0.6)
			var past := to.dot(facing()) < -1.0 and to.length() > 5.0
			if mode_left <= 0.0 or past or _room_ahead(2.0 + pace * pace / (2.0 * BRAKE)) < 2.0:
				_end_charge()
		"back":
			want = -2.6
			bend = back_turn
			if mode_left <= 0.0:
				_next_goal()
	if stalled > 0.0:
		want = 0.0
		bend = 0.0
	_drive(delta, want, bend, engine_pull)
	_fight(delta)
	if tame:
		aim_left = -1.0
	else:
		_gunner(delta)

## (v1.02, Henry) Once the cellar has been opened in the story, or while every player is down
## there, it only drives about the yard: no grenades, no charge, no walls. Who stands in its
## way is run over all the same.
func calm() -> bool:
	if game.sandbox.on:
		return false
	if game.cellar_opened():
		return true
	var players := 0
	for one in game.survivors:
		if not is_instance_valid(one) or one is Teammate or not one.is_targetable():
			continue
		players += 1
		if game.cabin.level_of(one.global_position) != 2:
			return false
	return players > 0

## Counts how long the players have been in the farmhouse.
func _watch_house(delta: float) -> void:
	var inside := 0
	var players := 0
	for one in game.survivors:
		if not is_instance_valid(one) or one is Teammate or not one.is_targetable():
			continue
		players += 1
		if _in_house(one.global_position):
			inside += 1
	if players > 0 and inside == players:
		var was := camped
		camped = minf(camped + delta, CAMP_SECONDS + 4.0)
		if was < CAMP_SECONDS and camped >= CAMP_SECONDS and ram < 0:
			ram_rest = 0.0
	else:
		camped = maxf(0.0, camped - delta * 2.0)

static func _in_house(at: Vector3) -> bool:
	return absf(at.x) < CabinMap.HX and absf(at.z) < CabinMap.HZ and at.y > -0.8

func _camping() -> bool:
	return camped >= CAMP_SECONDS

## Command says something about it, or else somebody of the squad.
func _speak(line: String, call: String, share: float) -> void:
	if randf() < share and game.radio_busy <= 0.0 and game.radio_queue.is_empty():
		game.radio(line, 6.0)
	else:
		game.squad_call(call, global_position, 60.0, 10.0)

## Picks a wall and sets out for the place from where it can be rammed.
func _seek_wall() -> void:
	ram_rest = 8.0
	ram = farm.ram_spot(global_position, prey.global_position if _camping() and is_instance_valid(prey) else Vector3.INF)
	ram_left = 45.0
	if ram >= 0 and not _way_to_wall():
		ram = -1

func _way_to_wall() -> bool:
	var thing: Dictionary = farm.things[ram]
	var found := farm.way(global_position, thing.run)
	if found.size() < 2:
		return false
	var steps := int((thing.run as Vector3).distance_to(thing.at)) - 4
	for i in range(1, steps):
		found.append((thing.run as Vector3) - (thing.out as Vector3) * i)
	route = found
	route_at = 0
	goal_left = 40.0
	return true

func _give_up_ram() -> void:
	if mode != "drive":
		cue("rev", [false])
	ram = -1
	ram_rest = randf_range(RAM_REST.x, RAM_REST.y) * 0.5
	_next_goal()

func _nose_to_wall() -> float:
	var thing: Dictionary = farm.things[ram]
	return (global_position + facing() * REEL_FAR - thing.at).dot(thing.out)

## Straight before its wall, the nose at it, and far enough off to get up speed.
func _before_wall() -> bool:
	var thing: Dictionary = farm.things[ram]
	var off: Vector3 = global_position - thing.at
	var aside := off.dot(Vector3(thing.out.z, 0, -thing.out.x))
	var gap := off.dot(thing.out)
	return gap > 9.5 and gap < 24.0 and absf(aside) < 1.6 and facing().dot(-(thing.out as Vector3)) > 0.94

## Into the wall: the stretch breaks, it stands - and then it backs out again.
func _crash() -> void:
	var thing: Dictionary = farm.things[ram]
	cue("smash", [ram, -(thing.out as Vector3) * maxf(pace, 4.0), 0.0])
	cue("jolt", [1.0])
	cue("rev", [false])
	rams += 1
	ram = -1
	ram_rest = randf_range(RAM_REST.x, RAM_REST.y)
	camped = minf(camped, CAMP_SECONDS - CAMP_AFTER)
	_speak("harvester_hole", "harvester_wall", 0.5)
	charge_rest = maxf(charge_rest, 4.0)
	pace = 0.0
	turning = 0.0
	mode = "back"
	mode_left = 3.2
	back_turn = 0.0

func _end_charge() -> void:
	mode = "drive"
	charge_rest = randf_range(CHARGE_REST.x, CHARGE_REST.y)
	cue("rev", [false])
	_next_goal()

static func _speed_of(body: Node3D) -> Vector3:
	return (body as CharacterBody3D).velocity if body is CharacterBody3D else Vector3.ZERO

## How it would have to turn to get to a point: the wanted turn, radians a second.
func _bend_to(to: Vector3) -> float:
	var off := to - global_position
	if Vector2(off.x, off.z).length() < 0.5:
		return 0.0
	return clampf(angle_difference(yaw, atan2(-off.x, -off.z)) * 1.5, -1.4, 1.4)

## The narrowest place on the next metres straight ahead of the header.
func _room_ahead(reach: float = 5.0) -> float:
	var least := INF
	var step := 1.0
	while step <= reach:
		least = minf(least, farm.free_at(global_position + facing() * (REEL_FAR + step)))
		step += 1.0
	return least

func _may_turn_on() -> bool:
	if not is_instance_valid(prey) or not prey.is_targetable() or absf(prey.global_position.y) > 0.8:
		return false
	var gap := prey.global_position.distance_to(global_position)
	return gap > CHARGE_RANGE.x + 3.0 and gap < CHARGE_RANGE.y and farm.clear_line(global_position, prey.global_position, 2.0)

func _may_charge() -> bool:
	if not is_instance_valid(prey) or not prey.is_targetable() or absf(prey.global_position.y) > 0.8:
		return false
	var to := prey.global_position - global_position
	to.y = 0.0
	if to.length() < CHARGE_RANGE.x or to.length() > CHARGE_RANGE.y:
		return false
	if absf(angle_difference(yaw, atan2(-to.x, -to.z))) > 0.8:
		return false
	return farm.clear_line(global_position + facing() * 4.0, prey.global_position, 2.0)

## The point it steers for: some metres along its way.
func _along_route(_delta: float) -> Vector3:
	if goal_left <= 0.0 or route.is_empty() or route_at >= route.size() - 1:
		_next_goal()
	if route.is_empty():
		return global_position + facing() * 5.0
	while route_at < route.size() - 1 and route[route_at].distance_to(global_position) < 5.5:
		route_at += 1
	return route[route_at]

## Where to next: mostly through where a survivor is, else across the yard.
func _next_goal() -> void:
	mode = "drive"
	if ram >= 0:
		# (Something came between: it sets out for its wall once more.)
		if ram_left > 0.0 and not farm.things[ram].gone and _way_to_wall():
			return
		ram = -1
		ram_rest = 5.0
	goal_left = randf_range(8.0, 12.0)
	route_at = 0
	route = PackedVector3Array()
	var tame := calm()
	if not tame and charge_rest < 2.5 and is_instance_valid(prey):
		route = _run_up()
	if not tame and route.is_empty() and randf() < 0.7 and is_instance_valid(prey):
		var to := prey.global_position - global_position
		to.y = 0.0
		var beyond := prey.global_position + to.normalized() * 9.0
		route = farm.way(global_position, beyond)
		if route.size() < 6:
			route = farm.way(global_position, prey.global_position)
	var tries := 0
	while route.size() < 6 and tries < 8:
		tries += 1
		route = farm.way(global_position, Vector3(randf_range(-42, 42), 0, randf_range(-38, 46)))

## A way to a place from where it can charge at the survivor in a straight line, and on
## towards him, so that it gets there with its nose the right way. Empty if there is none.
func _run_up() -> PackedVector3Array:
	var aim := prey.global_position
	aim.y = 0.0
	var best := Vector3.INF
	var least := INF
	for i in range(48):
		var turn := TAU * i / 24.0
		var at := aim + Vector3(cos(turn), 0, sin(turn)) * (19.0 if i < 24 else 26.0)
		if farm.free_at(at) < FarmWreckage.ROOM or not farm.clear_line(at, aim, 2.0):
			continue
		var to := at - global_position
		# Near, and not a sharp turn at its end.
		var cost := to.length() + 10.0 * (1.0 - to.normalized().dot((aim - at).normalized()))
		if cost < least:
			least = cost
			best = at
	if best == Vector3.INF:
		return PackedVector3Array()
	var found := farm.way(global_position, best)
	if found.size() < 2:
		return PackedVector3Array()
	var steps := int(best.distance_to(aim))
	for i in range(1, steps):
		found.append(best.lerp(aim, float(i) / steps))
	goal_left = 16.0
	return found

# ---------------------------------------------------------------- driving

func _drive(delta: float, want: float, bend: float, engine_pull: float) -> void:
	var before := pace
	var rate := engine_pull if absf(want) > absf(pace) and signf(want) == signf(pace + want * 0.01) else BRAKE
	# (The pull builds up and falls off with the speed, as it does in something this heavy.)
	if rate == engine_pull:
		rate *= clampf(1.25 - absf(pace) / CHARGE, 0.35, 1.0)
	pace = move_toward(pace, want, rate * delta)
	# The rear wheels steer: how hard it can turn hangs on its speed.
	var most := minf(absf(pace) / TIGHTEST, SIDE_MOST / maxf(absf(pace), 0.5))
	turning = move_toward(turning, clampf(bend, -most, most), delta * 1.5)
	turning = clampf(turning, -most, most)
	var nose := global_position + facing() * FRONT_AXLE
	var new_yaw := wrapf(yaw + turning * delta, -PI, PI)
	var ahead := Vector3(-sin(new_yaw), 0, -cos(new_yaw))
	nose += ahead * pace * delta
	var place := nose - ahead * FRONT_AXLE
	place.y = 0.0
	if mode == "ram" and _nose_to_wall() < 4.0:
		# (The last metres go into the wall: nothing else is asked any more.)
		yaw = new_yaw
		global_position = place
		if _nose_to_wall() <= -RAM_DEPTH:
			_crash()
	elif _stands_free(place, new_yaw, pace):
		yaw = new_yaw
		global_position = place
		if backs > 0 and stuck_at.distance_to(global_position) > 5.0:
			backs = 0
	else:
		# Against something that does not give way: a jolt, and back.
		if backs == 0:
			stuck_at = global_position
		if absf(pace) > 2.0:
			cue("jolt", [clampf(absf(pace) / 8.0, 0.2, 1.0)])
		if mode in ["wind", "charge", "ram_wind", "ram"]:
			charge_rest = randf_range(CHARGE_REST.x, CHARGE_REST.y)
			cue("rev", [false])
		if mode == "back":
			_next_goal()
			pace = 0.0
			backs += 1
		else:
			mode = "back"
			reversals += 1
			mode_left = randf_range(1.6, 2.6) + minf(backs, 3) * 0.5
			# The tail swings so that the nose comes round to where it wants to go.
			var target := route[route_at] if route_at < route.size() else Vector3.ZERO
			back_turn = signf(_bend_to(target) + 0.001) * (1.0 if backs % 3 < 2 else -1.0)
			backs += 1
			pace = 0.0
	model.rotation.y = yaw
	velocity = facing() * pace
	var wheel := atan(turning * WHEELBASE / maxf(absf(pace), 0.6)) * (1.0 if pace >= 0.0 else -1.0)
	_show(delta, pace, (pace - before) / maxf(delta, 0.001), turning, wheel)

## Whether the whole of it would stand on free ground (only the end it moves towards).
func _stands_free(at: Vector3, turned: float, way: float) -> bool:
	var basis_now := Basis(Vector3.UP, turned)
	var spots := [Vector3(-2.15, 0, -5.1), Vector3(-1.0, 0, -5.2), Vector3(0, 0, -5.2), Vector3(1.0, 0, -5.2), Vector3(2.15, 0, -5.1), Vector3(-2.1, 0, -3.4), Vector3(2.1, 0, -3.4), Vector3(-1.5, 0, -0.8), Vector3(1.5, 0, -0.8)] if way >= 0.0 else [Vector3(-1.2, 0, 2.9), Vector3(0, 0, 2.9), Vector3(1.2, 0, 2.9), Vector3(-1.5, 0, 0.6), Vector3(1.5, 0, 0.6), Vector3(-2.15, 0, -3.8), Vector3(2.15, 0, -3.8)]
	if backs >= 4:
		# Wedged in: no corner of it counts any more, only its middle.
		spots = [Vector3(0, 0, -3.0 if way >= 0.0 else 2.0)] if backs < 8 else []
	for spot in spots:
		if farm.free_at(at + basis_now * spot) < 0.5 and not farm.free_at(global_position + model.basis * spot) < 0.5:
			return false
	return true

## What both machines of a co-op match show of the ride.
func _show(delta: float, speed_now: float, pulled: float, turn: float, wheel: float) -> void:
	var body := _body()
	body.ride(delta, speed_now, pulled, turn, wheel)
	head_box.global_position = body.head_position()
	chest_box.global_position = body.chest_position()
	for i in range(lamp_boxes.size()):
		lamp_boxes[i].global_position = body.lamp_position(i)
		lamp_boxes[i].rotation.y = yaw
	var effort := clampf(absf(speed_now) / CHARGE, 0.0, 1.0)
	engine.pitch_scale = lerpf(engine.pitch_scale, 0.0001 + (0.72 + effort * 0.75 + clampf(pulled, 0.0, 4.0) * 0.07 + (0.35 if body.reel_want > 1.0 else 0.0)) * (0.55 if stalled > 0.0 else 1.0), minf(1.0, delta * 3.0))
	rattle.pitch_scale = clampf(0.4 + body.reel_rate * 0.8, 0.3, 2.2)
	rattle.volume_db = lerpf(-30.0, 0.0, clampf(body.reel_rate / 0.6, 0.0, 1.0))
	var gap: float = game.player.global_position.distance_to(global_position)
	if absf(speed_now) > 3.0 and gap < 16.0 and Engine.get_physics_frames() % 12 == 0:
		game.player.shake_from(global_position, 0.1 + 0.16 * effort, 18.0)

# ---------------------------------------------------------------- what it hits

func _fight(_delta: float) -> void:
	var ahead := facing()
	var front := global_position + ahead * ((REEL_NEAR + REEL_FAR) * 0.5)
	var push := ahead * pace
	for index in farm.under(front, Vector2(REEL_HALF, (REEL_FAR - REEL_NEAR) * 0.5), yaw) + farm.under(global_position, BODY_HALF, yaw):
		if farm.things[index].gone:
			continue
		smashed += 1
		var cost := float(FarmWreckage.THINGS[farm.things[index].kind][2])
		cue("smash", [index, push, signf((farm.things[index].at - global_position).dot(Vector3(cos(yaw), 0, -sin(yaw))))])
		pace *= 1.0 - cost
	var now := Time.get_ticks_msec()
	for body in game.survivors:
		var who := body as Node3D
		if not is_instance_valid(who) or not who.is_targetable() or now - int(last_hit.get(who.get_instance_id(), -9999)) < 1000:
			continue
		var where := _struck_at(who.global_position, 0.3)
		# (Whoever stands behind a wall it breaks in is knocked about by the boards, not mown.)
		if where == "reel" and absf(who.global_position.x) < CabinMap.HX and absf(who.global_position.z) < CabinMap.HZ:
			where = "body"
		if where == "reel":
			last_hit[who.get_instance_id()] = now
			mown += 1
			cue("mow", [who.global_position, true])
			# (No vest helps against that: its own kind of harm, see Survivor.receive_damage.)
			who.receive_damage(9999.0, global_position, "reel", "harvester")
		elif where == "body" and absf(pace) > 1.8:
			last_hit[who.get_instance_id()] = now
			who.receive_damage(BODY_HARM * float(game.rules.harm), global_position, "", "harvester")
	for node in get_tree().get_nodes_in_group("infected"):
		var one := node as Infected
		if one == self or one.dead or one.absent or one.game != game:
			continue
		var where := _struck_at(one.global_position, float(one.spec.radius))
		if where == "" or (where == "body" and absf(pace) < 1.8):
			continue
		if now - int(last_hit.get(one.get_instance_id(), -9999)) < 1000:
			continue
		last_hit[one.get_instance_id()] = now
		var heavy: bool = one.spec.get("boss", false) or one.kind in ["crusher", "prowler", "stalker"] or one.spec.get("operator", false)
		if where == "reel":
			mown += 1
			cue("mow", [one.global_position, not heavy])
		# (Nobody is paid for what the harvester does.)
		one.uncredited = true
		game.blasting = true
		one.hit_hard(BOSS_HARM if heavy else 99999.0, ahead, false, self, 5.0 + absf(pace) * 0.5, 0.4)
		game.blasting = false
		if not one.dead:
			one.uncredited = false

## Which part of it a body at `at` touches: "reel", "body" or "".
func _struck_at(at: Vector3, girth: float) -> String:
	var off := at - global_position
	if absf(off.x) > 9.0 or absf(off.z) > 9.0 or off.y > REEL_TOP or off.y < -1.5:
		return ""
	var x := absf(off.dot(Vector3(cos(yaw), 0, -sin(yaw))))
	var z := off.dot(facing())
	if x < REEL_HALF + girth and z > REEL_NEAR and z < REEL_FAR + girth and _body().reel_rate > 0.2:
		return "reel"
	if x < BODY_HALF.x + girth and absf(z) < BODY_HALF.y + girth:
		return "body"
	return ""

# ---------------------------------------------------------------- the grenade launcher

func _gunner(delta: float) -> void:
	if stalled > 0.0:
		return
	if aim_left >= 0.0:
		aim_left -= delta
		if aim_left < 0.0:
			shots += 1
			cue("fire", [aim_spot, 0.9 + global_position.distance_to(aim_spot) / 26.0])
			fire_rest = randf_range(FIRE_REST.x, FIRE_REST.y)
		return
	fire_rest -= delta
	if fire_rest > 0.0 or mode in ["wind", "charge", "ram_wind", "ram"] or not is_instance_valid(prey) or not prey.is_targetable():
		return
	var gap := prey.global_position.distance_to(global_position)
	if gap < FIRE_RANGE.x or gap > FIRE_RANGE.y:
		return
	var spot := _open_ground(prey)
	if spot == Vector3.INF:
		fire_rest = 1.0
		return
	aim_spot = spot
	aim_left = AIM_TIME
	cue("aim", [spot])

## Open ground near a survivor: nothing over it and nothing on it.
func _open_ground(who: Node3D) -> Vector3:
	var space := get_world_3d().direct_space_state
	for i in range(14):
		var away := randf_range(0.8, 4.0) + i * 0.8
		var turn := randf() * TAU
		var at := who.global_position + _speed_of(who) * 0.9 + Vector3(cos(turn), 0, sin(turn)) * away
		at.y = 0.0
		if farm.free_at(at) < 0.9 or _struck_at(at, 5.0) != "":
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 14.0, at + Vector3.DOWN, 1))
		if not hit.is_empty() and (hit.position as Vector3).y < 0.4:
			return hit.position
	return Vector3.INF

# ---------------------------------------------------------------- what both sides see

func show_cue(action: String, args: Array) -> void:
	var body := _body()
	match action:
		"smash":
			if farm != null:
				farm.smash(int(args[0]), args[1] as Vector3)
			body.bump(float(args[2]), 0.8)
		"mow":
			var at: Vector3 = args[0]
			body.caught()
			body.bump(0.0, 0.35)
			game.sounds.play_at("harvester_mow", at + Vector3.UP, 4.0, randf_range(0.9, 1.1))
			for i in range(3):
				game.fx.blood(at + Vector3(randf_range(-0.4, 0.4), 0.7 + i * 0.3, randf_range(-0.4, 0.4)), (facing() + Vector3.UP * 0.6).normalized(), true)
			if bool(args[1]):
				game.fx.chunks(at + Vector3.UP, 9, 1.0, facing() * 4.0 + Vector3.UP * 2.0)
		"rev":
			body.reel_want = HarvesterVisual.REEL_CHARGE if bool(args[0]) else HarvesterVisual.REEL_WORK
			if bool(args[0]):
				game.sounds.play_at("truck_horn", global_position + Vector3.UP * 3, 5.0, 0.6)
		"jolt":
			body.bump(0.0, float(args[0]))
			game.sounds.play_at("harvester_clang", global_position + facing() * 4.5 + Vector3.UP, 2.0, 0.7)
			game.player.shake_from(global_position, 0.5 * float(args[0]), 20.0)
		"stall":
			stalled = float(args[0])
			body.reel_want = 0.0
			var again := create_tween()
			again.tween_interval(stalled)
			again.tween_callback(func() -> void:
				if not dead:
					_body().reel_want = HarvesterVisual.REEL_WORK)
		"lamp":
			var spot := body.lamp_position(int(args[0]))
			if body.break_lamp(int(args[0])):
				game.sounds.play_at("lamp_break", spot, 0.0, randf_range(0.95, 1.1))
				game.fx.lamp_burst(spot, facing())
		"aim":
			body.aim_at = args[0]
		"fire":
			var from := body.muzzle_position()
			var shell_now := HarvesterShell.new()
			shell_now.game = game
			shell_now.shooter = self
			shell_now.cosmetic = puppet
			shell_now.from = from
			shell_now.to = args[0]
			shell_now.flight = float(args[1])
			game.ordnance.add_child(shell_now)
			body.fired()
			game.sounds.play_at("launcher", from, 3.0, 0.9)
			game.fx.launch_smoke(from, (shell_now.to - from).normalized() + Vector3.UP * 0.5)
			var lower := create_tween()
			lower.tween_interval(0.6)
			lower.tween_callback(func() -> void: _body().aim_at = Vector3.INF)
		"die":
			_retire()
			body.die("")
			body.reel_want = 0.0
			body.aim_at = Vector3.INF
			wreck_left = COAST
			game.fx.blood(body.chest_position(), args[0] as Vector3, true)
			game.sounds.play_at("truck_hydraulic", global_position + Vector3.UP * 2, 2.0, 0.6)
		"hit", "burn":
			super.show_cue(action, args)

func _retire() -> void:
	super._retire()
	if is_instance_valid(chest_box):
		chest_box.collision_layer = 0
	for lamp_box in lamp_boxes:
		if is_instance_valid(lamp_box):
			lamp_box.collision_layer = 0

func _die(direction: Vector3, headshot: bool, source: Node = null, _overkill: bool = false) -> void:
	_retire()
	game.enemy_defeated(self, not uncredited, headshot, source)
	_speak("harvester_down", "harvester_down", 0.5)
	cue("die", [direction])

func _follow(delta: float) -> void:
	if dead:
		_run_out(delta)
		return
	var before := global_position
	var before_yaw := yaw
	global_position = global_position.lerp(net_position, minf(1.0, delta * 10.0))
	yaw = lerp_angle(yaw, net_yaw, minf(1.0, delta * 8.0))
	model.rotation.y = yaw
	stalled = maxf(0.0, stalled - delta)
	var seen := (global_position - before).dot(facing()) / maxf(delta, 0.001)
	var last := puppet_pace
	puppet_pace = lerpf(puppet_pace, seen, minf(1.0, delta * 8.0))
	turning = lerpf(turning, angle_difference(before_yaw, yaw) / maxf(delta, 0.001), minf(1.0, delta * 8.0))
	_show(delta, puppet_pace, (puppet_pace - last) / maxf(delta, 0.001), turning, atan(turning * WHEELBASE / maxf(absf(puppet_pace), 0.6)))

# ---------------------------------------------------------------- its end

## The driver is dead: it rolls on until it stands, and then it blows up.
func _run_out(delta: float) -> void:
	if blown_up:
		wreck_left -= delta
		_body().ride(delta, 0.0, 0.0, 0.0, _body().steer)
		if wreck_left < 0.0:
			_unblock()
			hull.collision_layer = 0
			global_position.y -= delta * 0.9
			if global_position.y < -5.0:
				queue_free()
		return
	wreck_left -= delta
	var before := pace if not puppet else puppet_pace
	var after := move_toward(before, 0.0, 3.2 * delta)
	var place := global_position + facing() * after * delta
	if farm == null or _stands_free(place, yaw, after):
		global_position = place
	else:
		after = 0.0
	pace = after
	puppet_pace = after
	_body().ride(delta, after, (after - before) / maxf(delta, 0.001), 0.0, _body().steer)
	engine.pitch_scale = maxf(0.2, engine.pitch_scale - delta * 0.35)
	engine.volume_db -= delta * 7.0
	rattle.volume_db -= delta * 9.0
	if wreck_left <= 0.0:
		_blow_up()

func _blow_up() -> void:
	blown_up = true
	wreck_left = WRECK_TIME
	engine.stop()
	rattle.stop()
	var centre := global_position + Vector3(0, 1.6, 0)
	if not puppet:
		game.explode(centre, 7.5, 55.0, 220.0, "frag", self)
	# The parts that come off, and the wreck that stays: a wall like any other.
	for part in _body().wreck():
		_throw_off(part as Node3D, centre)
	_body().bump(-1.0, 1.0)
	hull.remove_meta("infected")
	hull.collision_layer = 1
	_block()
	var fire := (game.fx.body_flames(2.6, 1.3) as CPUParticles3D)
	fire.position = Vector3(0, 1.4, 0.4)
	model.add_child(fire)
	fire.emitting = true
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.5, 0.18)
	glow.light_energy = 2.6
	glow.omni_range = 11.0
	glow.position = Vector3(0, 3.0, 0)
	model.add_child(glow)
	var fade := create_tween()
	fade.tween_interval(WRECK_TIME * 0.5)
	fade.tween_property(glow, "light_energy", 0.0, 8.0)
	fade.tween_callback(func() -> void: fire.emitting = false)

func _throw_off(part: Node3D, centre: Vector3) -> void:
	if part == null or not is_instance_valid(part):
		return
	var frame := part.global_transform
	var middle := frame.origin
	var mesh := part as MeshInstance3D
	var box := AABB()
	if mesh != null:
		box = mesh.get_aabb()
	else:
		for child in part.find_children("*", "MeshInstance3D", true, false):
			box = (child as Node3D).transform * (child as MeshInstance3D).get_aabb()
	middle = frame * box.get_center()
	var piece := RigidBody3D.new()
	piece.collision_layer = 0
	piece.collision_mask = 1
	piece.mass = 60.0
	var shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = (box.size * 0.8).max(Vector3.ONE * 0.1)
	shape.shape = solid
	piece.add_child(shape)
	game.ordnance.add_child(piece)
	piece.global_transform = Transform3D(frame.basis.orthonormalized(), middle)
	part.get_parent().remove_child(part)
	piece.add_child(part)
	part.global_transform = frame
	piece.add_collision_exception_with(hull)
	var away := middle - centre
	away.y = 0.0
	piece.linear_velocity = away.normalized() * randf_range(2.5, 5.0) + Vector3.UP * randf_range(5.0, 8.0)
	piece.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	var life := piece.create_tween()
	life.tween_interval(WRECK_TIME - 2.0)
	life.tween_callback(func() -> void: piece.collision_mask = 0)
	life.tween_interval(2.0)
	life.tween_callback(piece.queue_free)

## Nobody looks for a way through the wreck.
func _block() -> void:
	if farm == null:
		return
	var grid: AStarGrid2D = farm.cabin.navigation[0]
	var across := Vector3(cos(yaw), 0, -sin(yaw))
	var here := Vector2i(roundi(global_position.x / CabinMap.CELL), roundi(global_position.z / CabinMap.CELL))
	for z in range(-14, 15):
		for x in range(-14, 15):
			var cell := here + Vector2i(x, z)
			if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
				continue
			var off := Vector3(cell.x * CabinMap.CELL, 0, cell.y * CabinMap.CELL) - global_position
			var side := absf(off.dot(across))
			var along := off.dot(facing())
			if (side < BODY_HALF.x + 0.4 and absf(along) < BODY_HALF.y + 0.4) or (side < REEL_HALF + 0.4 and along > 2.5 and along < REEL_FAR + 0.3):
				grid.set_point_solid(cell, true)
				blocked_cells.append(cell)

func _unblock() -> void:
	if farm != null and is_instance_valid(farm) and not blocked_cells.is_empty():
		for cell in blocked_cells:
			farm.cabin.navigation[0].set_point_solid(cell, false)
	blocked_cells.clear()

func _exit_tree() -> void:
	_unblock()

# ---------------------------------------------------------------- for the companions

## Which way somebody at `at` has to run to get out of a harvester's way (zero: none near).
static func flee_from(tree: SceneTree, at: Vector3) -> Vector3:
	for node in tree.get_nodes_in_group("infected"):
		var one := node as Harvester
		if one == null or one.dead or absf(at.y) > 1.5:
			continue
		var off := at - one.global_position
		off.y = 0.0
		var ahead := off.dot(one.facing())
		var across := Vector3(cos(one.yaw), 0, -sin(one.yaw))
		var side := off.dot(across)
		if ahead > -4.0 and ahead < 10.0 + one.pace * 1.5 and absf(side) < 4.2:
			return (across * (1.0 if side >= 0.0 else -1.0) + one.facing() * (0.25 if ahead > 6.0 else -0.2)).normalized()
	return Vector3.ZERO
