class_name FarmEvents
extends Node3D
## (2026-12-13, Henry) What can happen on the farm in the middle of a round, at random, each
## of it announced by Coleman:
##   heli    a helicopter comes down in the yard: a furrow, a wreck with loot, a fire
##   barn    lightning strikes the barn and it burns
##   bear    the zombie bear comes out of the forest
##   horde   a slow crowd comes out of the forest, all from one side
##   bio     the two bioweapons are set loose
## From a fire on, burning infected come out of it for the rest of the night (swap, ember).
## The host decides and tells a guest of a co-op match (NetLink.send_farm_event), so that both
## see the same crash at the same place; what hurts a player every machine looks after itself.

## from: the first round it can happen in. heavy: not in a round that already brings a
## Crusher, a harvester or one of the operators. again: can come back in an endless night.
const EVENTS := {
	"heli": {"from": 2, "heavy": false, "again": false, "cue": "event_heli"},
	"barn": {"from": 2, "heavy": false, "again": false, "cue": "event_barn"},
	"horde": {"from": 3, "heavy": true, "again": true, "cue": "event_horde"},
	"bear": {"from": 4, "heavy": true, "again": true, "cue": "event_bear"},
	"bio": {"from": 5, "heavy": true, "again": true, "cue": "event_bio"}
}
## How likely a round brings one, and how much likelier after each round without (times the
## level's "events"). One event a round at the most, and none in the last round.
const CHANCE := 0.35
const CHANCE_MORE := 0.15
## The same in a round that already brings something big: only the fires can come there.
const CHANCE_HEAVY := 0.4
## Seconds into the round, and how many rounds lie between two of the same kind.
const WAIT := Vector2(10.0, 30.0)
const GAP := 4
## How often a plain infected of the rounds after a fire is a burning one instead, how many
## there are at once, and how many come out of the fire right away.
const BURNING_SHARE := 0.18
const BURNING_MOST := 4
const BURNING_FIRST := 4
## The horde: so many and one more each round, within these bounds.
const HORDE := 10
const HORDE_BOUNDS := Vector2i(9, 20)
## Places of the queue that the heavy ones take.
const ROOM_MADE := 4

## The flight of the failing helicopter (its sound is seven seconds long), how far it slides,
## and how much room it needs: ahead of its middle, behind it, to each side.
const FLIGHT := 6.1
const SLIDE_TIME := 1.0
const SLIDE := 8.5
const ROOM := Vector3(7.0, 11.5, 3.2)
const HEIGHT := 38.0
const FAR := 135.0
## What burns a survivor who stands in the flames, each second.
const SCALD := 12.0
const BARN_MIDDLE := Vector3(29, 0, -20)

var siege := preload("res://scripts/loft_siege.gd").new()
var game: Node3D
var dice := RandomNumberGenerator.new()
## What has happened tonight: name -> the round.
var happened: Dictionary = {}
var dry := 0
var waiting := ""
var wait_left := 0.0
## What is still to be done: [seconds, Callable].
var later: Array = []
## Where burning infected come from.
var embers: Array[Vector3] = []
## The fires on the ground: {at, radius}; and every flame that is shown: what fire_pool built.
var patches: Array = []
var flames: Array = []
var scald_tick := 0.0
var heli: Helicopter
var crash: Dictionary = {}
var crash_clock := -1.0
## What was changed of the map's ways: [grid, cell, weight].
var changed: Array = []
static var earth: StandardMaterial3D

func clear() -> void:
	siege.clear()
	# Ways of the harvester that were worked out round the wreck are no good without it.
	if not crash.is_empty() and not bool(crash.land) and game.cabin != null:
		var land := _harvester_land()
		if land != null:
			land.mend()
			land.get_parent().remove_child(land)
			land.queue_free()
	if not crash.is_empty() and game.farm != null:
		_clear_grass(false)
	for entry in changed:
		var grid: AStarGrid2D = entry[0]
		grid.set_point_solid(entry[1], false)
		grid.set_point_weight_scale(entry[1], entry[2])
	changed.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for flame in flames:
		if is_instance_valid(flame.node):
			flame.node.queue_free()
	happened.clear()
	later.clear()
	embers.clear()
	patches.clear()
	flames.clear()
	dry = 0
	waiting = ""
	heli = null
	crash = {}
	crash_clock = -1.0
	dice.randomize()

func on_farm() -> bool:
	return not game.hive.on and game.cabin == game.farm and game.cabin.name == "Waldposten"

## True while an event is still unrolling: the round waits for it.
func busy() -> bool:
	return not later.is_empty() or crash_clock >= 0.0

# ---------------------------------------------------------------- when

## A round begins (host). `heavy`: it already brings something big.
func round_begins(number: int, heavy: bool) -> void:
	if game.check_mode or game.sandbox.on or not on_farm():
		return
	if not game.endless and number >= game.ROUNDS.size():
		waiting = ""
		return
	if waiting != "":
		wait_left = minf(wait_left, 8.0)
		if heavy and bool(EVENTS[waiting].heavy):
			waiting = ""
		return
	var share := (CHANCE + CHANCE_MORE * dry) * float(game.rules.get("events", 1.0)) * (CHANCE_HEAVY if heavy else 1.0)
	var options := options_for(number, heavy)
	if options.is_empty() or dice.randf() >= share:
		if number >= 2:
			dry += 1
		return
	dry = 0
	waiting = str(options[dice.randi() % options.size()])
	wait_left = dice.randf_range(WAIT.x, WAIT.y)

func options_for(number: int, heavy: bool) -> Array:
	var out: Array = []
	for event: String in EVENTS:
		var about: Dictionary = EVENTS[event]
		if number < int(about.from) or (heavy and bool(about.heavy)):
			continue
		if happened.has(event) and not (game.endless and bool(about.again) and number - int(happened[event]) >= GAP):
			continue
		out.append(event)
		if bool(about.heavy):
			# (They have fewer rounds to come in than the fires, so they are drawn twice as often.)
			out.append(event)
	return out

## Every frame of a round (host).
func tick(delta: float) -> void:
	if waiting == "":
		return
	wait_left -= delta
	if wait_left <= 0.0:
		var event := waiting
		waiting = ""
		begin(event)

## Lets an event happen now (host; also the buttons of the test room). False: no room for it.
func begin(event: String) -> bool:
	if game.net.joined or not on_farm():
		return false
	match event:
		"heli":
			if not crash.is_empty():
				return false
			var site := _crash_site()
			if site.is_empty():
				return false
			present("heli", site)
			game.net.send_farm_event("heli", site)
		"barn":
			if happened.has("barn"):
				return false
			present("barn", [])
			game.net.send_farm_event("barn", [])
			_send_burning(5.0)
		"bear":
			_make_room()
			_after(2.5, _send.bind("bear", _gap_far()))
		"bio":
			_make_room()
			var gap := _gap_far()
			_after(2.0, _send.bind("bio_beast", gap + Vector3(1.2, 0, 0)))
			_after(2.6, _send.bind("bio_brute", gap - Vector3(1.2, 0, 0)))
		"horde":
			_send_horde()
	happened[event] = maxi(1, int(game.wave))
	game.radio(str(EVENTS[event].cue), 7.0)
	return true

func _after(seconds: float, what: Callable) -> void:
	later.append([seconds, what])

## The heavy ones come instead of some of the plain ones, not on top of all of them.
func _make_room() -> void:
	var queue: Array = game.spawn_queue
	for i in range(ROOM_MADE):
		var at := queue.find("mauler")
		if at < 0:
			return
		queue.remove_at(at)

func _send(kind: String, at: Vector3) -> void:
	var enemy: Infected = game.spawn_enemy(kind, "", at)
	if kind in ["bear", "bio_beast"]:
		enemy.cue("bellow")

## One of the three gaps that are furthest from the player.
func _gap_far() -> Vector3:
	var gaps: Array = game.cabin.spawn_points.duplicate()
	var here: Vector3 = game.player.global_position
	gaps.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(here) > b.distance_squared_to(here))
	return gaps[dice.randi() % 3]

## The slow horde: all from one side, through three gaps that lie next to each other.
func _send_horde() -> void:
	var points: Array[Vector3] = game.cabin.spawn_points
	var middle := dice.randi() % points.size()
	var many := clampi(int(round((HORDE + int(game.wave)) * float(game.rules.horde))), HORDE_BOUNDS.x, HORDE_BOUNDS.y)
	for i in range(many):
		var gap: Vector3 = points[posmod(middle + i % 3 - 1, points.size())]
		var spot := gap + Vector3(dice.randf_range(-2.0, 2.0), 0, dice.randf_range(-2.0, 2.0))
		_after(0.5 + i * 0.55, _send.bind("shambler", spot))

## The first burning ones come out of the fire one after the other.
func _send_burning(first: float) -> void:
	for i in range(BURNING_FIRST):
		_after(first + i * 2.6, func() -> void: game.spawn_enemy("fire_zombie"))

## Who comes in place of `kind` once something burns.
func swap(kind: String) -> String:
	if kind != "mauler" or embers.is_empty() or game.check_mode or dice.randf() >= BURNING_SHARE:
		return kind
	var standing := 0
	for node in get_tree().get_nodes_in_group("infected"):
		if (node as Infected).kind == "fire_zombie" and not (node as Infected).dead:
			standing += 1
	return "fire_zombie" if standing < BURNING_MOST else kind

## Where the next burning one comes out; INF: nothing burns, or somebody stands right there.
func ember() -> Vector3:
	var free: Array = embers.filter(func(spot: Vector3) -> bool:
		for body in game.survivors:
			if is_instance_valid(body) and (body as Node3D).global_position.distance_to(spot) < 6.0:
				return false
		return true)
	return free[dice.randi() % free.size()] if not free.is_empty() else Vector3.INF

# ---------------------------------------------------------------- what everybody sees

func present(event: String, args: Array) -> void:
	match event:
		"loft": siege.break_wall(game, int(args[0]), int(args[1]) if args.size()>1 else 0, int(args[2]) if args.size()>2 else 1)
		"heli": _start_flight(args[0], float(args[1]))
		"barn": _strike_barn()

func _process(delta: float) -> void:
	if game == null or not game.is_playing():
		return
	var due: Array = []
	for i in range(later.size() - 1, -1, -1):
		later[i][0] = float(later[i][0]) - delta
		if float(later[i][0]) <= 0.0:
			due.append(later[i][1])
			later.remove_at(i)
	for what: Callable in due:
		what.call()
	if crash_clock >= 0.0:
		_fly(delta)
	for flame in flames:
		if is_instance_valid(flame.node):
			var unrest := FireLook.flicker((flame.node as Node3D).position.x) if FireLook.on() else randf_range(0.8, 1.15)
			(flame.light as OmniLight3D).light_energy = float(flame.energy) * unrest
	scald_tick -= delta
	if scald_tick <= 0.0:
		scald_tick = 0.25
		var player: Survivor = game.player
		if player.is_targetable() and scalds(player.global_position):
			player.receive_damage(SCALD * 0.25 * float(game.rules.harm), Vector3.INF, "fire")

func scalds(at: Vector3) -> bool:
	for patch in patches:
		if absf(at.y - (patch.at as Vector3).y) < 1.6 and Vector2(at.x - patch.at.x, at.z - patch.at.z).length() < float(patch.radius):
			return true
	return false

## A fire that burns for the rest of the night. `size`: how big its flames are. `hurts`:
## whoever stands in it is burnt, and the others walk round it.
func _burn(at: Vector3, radius: float, size: float, hurts: bool, light: float = 3.0) -> void:
	var parts: Dictionary = game.fx.fire_pool(at, radius, size)
	var smoke := parts.smoke as CPUParticles3D
	smoke.amount = 16
	if FireLook.on():
		# It stands as a column over the fire and leans with the wind.
		smoke.lifetime = 5.5
		smoke.gravity = Vector3(0.28, 0.4, 0.12)
	else:
		var fire := parts.flames as CPUParticles3D
		fire.scale_amount_min *= size
		fire.scale_amount_max *= size
		fire.initial_velocity_max *= sqrt(size)
		smoke.lifetime = 5.0
		smoke.gravity = Vector3(0.25, 1.1, 0.1)
		smoke.scale_amount_min = 1.6 * size
		smoke.scale_amount_max = 3.0 * size
		smoke.position.y = 1.6 * size
	var lamp := parts.light as OmniLight3D
	lamp.omni_range = 9.0 * size
	lamp.position.y = 1.2 * size
	parts["energy"] = light
	flames.append(parts)
	if hurts:
		patches.append({"at": at, "radius": radius * 0.95})
		_change_ways(at, radius + 0.5, 0.0, 0.0, 0.0, 6.0)

func _crackle(at: Vector3) -> void:
	var loop := (game.sounds.clips["fire"][0] as AudioStreamWAV).duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_begin = 0
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	var voice := AudioStreamPlayer3D.new()
	voice.stream = loop
	voice.unit_size = 9.0
	voice.max_distance = 60.0
	voice.bus = "Field"
	voice.volume_db = float(FieldAudio.MIX["fire"][0])
	add_child(voice)
	voice.global_position = at
	if not game.sounds.hush:
		voice.play()

## Shuts the cells of a place (weight 0), or makes them dear to walk through. A round place
## of `radius`, or with `ahead` a long one: `ahead`, `behind` and `radius` to each side.
func _change_ways(at: Vector3, radius: float, ahead: float, behind: float, yaw: float, weight: float) -> void:
	var front := Vector3(-sin(yaw), 0, -cos(yaw))
	var side := Vector3(front.z, 0, -front.x)
	var reach := maxf(radius, maxf(ahead, behind)) + 1.0
	var grids := [[game.cabin.navigation[0], CabinMap.CELL]]
	# (Only when a harvester has been here: to work out its ways anew takes a moment, and
	# whoever does so later finds the wreck standing there.)
	var land := _harvester_land()
	if land != null and land.ways != null:
		grids.append([land.ways, 1.0])
	for entry in grids:
		var grid: AStarGrid2D = entry[0]
		var cell: float = entry[1]
		for x in range(floori((at.x - reach) / cell), ceili((at.x + reach) / cell) + 1):
			for z in range(floori((at.z - reach) / cell), ceili((at.z + reach) / cell) + 1):
				var here := Vector2i(x, z)
				if not grid.is_in_boundsv(here) or grid.is_point_solid(here):
					continue
				var off := Vector3(x * cell - at.x, 0, z * cell - at.z)
				var inside := off.length() < radius
				if ahead > 0.0:
					inside = absf(off.dot(side)) < radius and off.dot(front) < ahead and off.dot(front) > -behind
				if not inside:
					continue
				changed.push_front([grid, here, grid.get_point_weight_scale(here)])
				# (The harvester keeps right out of a fire.)
				if weight <= 0.0 or cell > 0.9:
					grid.set_point_solid(here, true)
				else:
					grid.set_point_weight_scale(here, weight)

func _harvester_land() -> FarmWreckage:
	return game.cabin.get_node_or_null("FarmWreckage") as FarmWreckage

func _open_cell(at: Vector3) -> Vector3:
	var cell: Vector2i = game.cabin.nearest_cell(at, 0)
	return Vector3(cell.x * CabinMap.CELL, 0, cell.y * CabinMap.CELL)

# ---------------------------------------------------------------- the barn

func _strike_barn() -> void:
	var top := Vector3(29, 7.9, -17)
	_bolt(top)
	game.cabin.flash_left = 0.8
	game.sounds.play_at("lightning_strike", top, 4.0)
	game.sounds.play_sound("thunder", 0.0)
	game.player.shake_from(top, 0.9, 60.0)
	happened["barn"] = maxi(1, int(game.wave))
	# The roof catches fire where it was struck, and from there the fire eats its way along.
	_burn(top - Vector3(0, 0.3, 0), 1.6, 1.8, false, 5.0)
	_crackle(top - Vector3(0, 3, 0))
	var course := [
		[1.6, Vector3(31.6, 6.9, -15.4), 1.5, 1.7, false], [2.8, Vector3(26.6, 6.9, -19.0), 1.5, 1.8, false],
		[4.0, Vector3(29.4, 7.6, -22.5), 1.6, 2.0, false], [5.2, Vector3(31.8, 6.8, -25.6), 1.5, 1.7, false],
		[6.2, Vector3(36.6, 0.0, -24.5), 1.3, 1.3, true], [7.4, Vector3(36.6, 0.0, -14.8), 1.3, 1.3, true]]
	for place in course:
		_after(float(place[0]), _burn.bind(place[1], place[2], place[3], place[4], 3.0))
	var soot := Decal.new()
	soot.texture_albedo = game.fx.soft_texture
	soot.modulate = Color(0.01, 0.01, 0.01, 0.0)
	soot.size = Vector3(17, 5.0, 22)
	soot.cull_mask = 1
	soot.upper_fade = 0.01
	soot.lower_fade = 0.01
	add_child(soot)
	soot.global_position = Vector3(29, 6.5, -20)
	soot.create_tween().tween_property(soot, "modulate:a", 0.9, 12.0)
	embers.append(_open_cell(BARN_MIDDLE + Vector3(0, 0, -10.5)))
	embers.append(_open_cell(BARN_MIDDLE + Vector3(9.5, 0, 0.5)))
	embers.append(_open_cell(BARN_MIDDLE + Vector3(9.0, 0, -8.5)))

## A bolt out of the clouds: a jagged line with two forks, there for a moment.
func _bolt(to: Vector3) -> void:
	var mesh := ImmediateMesh.new()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(9.0, 10.0, 14.0)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.disable_fog = true
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, paint)
	var main := _jagged(to, to + Vector3(dice.randf_range(-14, 14), 70, dice.randf_range(-14, 14)), 22, 2.6)
	_ribbon(mesh, main, 0.22)
	for fork: int in [7, 13]:
		var from: Vector3 = main[fork]
		_ribbon(mesh, _jagged(from, from + Vector3(dice.randf_range(-16, 16), -10.0 - fork * 0.6, dice.randf_range(-16, 16)), 9, 1.3), 0.08)
	mesh.surface_end()
	var shown := Node3D.new()
	add_child(shown)
	var line := MeshInstance3D.new()
	line.mesh = mesh
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.add_child(line)
	var flash := OmniLight3D.new()
	flash.light_color = Color(0.75, 0.85, 1.0)
	flash.light_energy = 30.0
	flash.omni_range = 70.0
	shown.add_child(flash)
	flash.global_position = to + Vector3.UP * 6.0
	# (Its tweens hang on it, so that they go with it when the night is cleared.)
	var fade := shown.create_tween()
	for beat in [[0.07, false], [0.05, true], [0.09, false], [0.06, true]]:
		fade.tween_interval(float(beat[0]))
		fade.tween_callback(shown.set_visible.bind(beat[1]))
	fade.tween_interval(0.14)
	fade.tween_callback(shown.queue_free)

func _jagged(from: Vector3, to: Vector3, steps: int, wild: float) -> Array:
	var out: Array = []
	for i in range(steps + 1):
		var loose := wild if i > 0 and i < steps else 0.0
		out.append(from.lerp(to, float(i) / steps) + Vector3(dice.randf_range(-loose, loose), 0, dice.randf_range(-loose, loose)))
	return out

## Two crossed strips along a line: something of it faces everybody.
func _ribbon(mesh: ImmediateMesh, line: Array, width: float) -> void:
	for across: Vector3 in [Vector3(width, 0, 0), Vector3(0, 0, width)]:
		for i in range(line.size() - 1):
			var a: Vector3 = line[i]
			var b: Vector3 = line[i + 1]
			for corner: Vector3 in [a - across, a + across, b + across, a - across, b + across, b - across]:
				mesh.surface_add_vertex(corner)

# ---------------------------------------------------------------- the helicopter

## [where its middle comes to rest, the way it looks there]; empty: no room in the yard.
func _crash_site() -> Array:
	var space := get_world_3d().direct_space_state
	var landing: Vector3 = game.cabin.points.get("landing", Vector3(-16, 0, 31))
	var best: Array = []
	var rating := -INF
	for attempt in range(900):
		var at := Vector3(dice.randf_range(-36, 36), 0, dice.randf_range(-32, 41))
		var yaw := dice.randf() * TAU
		var front := Vector3(-sin(yaw), 0, -cos(yaw))
		if at.distance_to(landing) < 17.0 or not _has_room(at, yaw):
			continue
		var near := INF
		for body in game.survivors:
			if is_instance_valid(body):
				for step in range(5):
					near = minf(near, (body as Node3D).global_position.distance_to(at - front * step * 3.5))
		if near < 12.0:
			continue
		# It comes in low over the ground behind it: nothing tall may stand there.
		var touch := at - front * SLIDE
		var low := PhysicsRayQueryParameters3D.create(touch + Vector3.UP * 2.5, touch - front * 26.0 + Vector3.UP * 13.0, 1)
		if not space.intersect_ray(low).is_empty():
			continue
		var worth := -absf(near - 24.0) + dice.randf() * 12.0
		if worth > rating:
			rating = worth
			best = [at, yaw]
	return best

func _has_room(at: Vector3, yaw: float) -> bool:
	var grid: AStarGrid2D = game.cabin.navigation[0]
	var front := Vector3(-sin(yaw), 0, -cos(yaw))
	var side := Vector3(front.z, 0, -front.x)
	var along := -maxf(ROOM.y, SLIDE + 2.0)
	while along <= ROOM.x:
		var off := -ROOM.z
		while off <= ROOM.z:
			var spot := at + front * along + side * off
			var cell := Vector2i(roundi(spot.x / CabinMap.CELL), roundi(spot.z / CabinMap.CELL))
			if not CabinMap.YARD.grow(-1.5).has_point(Vector2(spot.x, spot.z)) or not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
				return false
			off += 0.8
		along += 0.8
	return true

func _start_flight(at: Vector3, yaw: float) -> void:
	crash = {"at": at, "yaw": yaw, "down": false, "land": _harvester_land() != null}
	crash_clock = 0.0
	happened["heli"] = maxi(1, int(game.wave))
	heli = Helicopter.new()
	heli.game = game
	add_child(heli)
	heli.engine.stop()
	heli.engine.stream = game.sounds.clips["heli_fail"][0]
	heli.engine.volume_db = float(FieldAudio.MIX["heli_fail"][0])
	if not game.sounds.hush:
		heli.engine.play()
	# Its engine burns on the way down already.
	var trail: CPUParticles3D = game.fx.body_flames(1.8, 0.9)
	trail.amount = 46
	trail.lifetime = 0.9
	trail.scale_amount_min = 0.9
	trail.scale_amount_max = 1.9
	trail.position = Vector3(0, 3.4, 1.4)
	trail.name = "Trail"
	if FireLook.on():
		# Torn off by the wind of the fall: fire first, then the black trail.
		trail.mesh = FireLook.sheet("jet")
		trail.local_coords = false
		trail.angle_max = 360.0
		trail.lifetime = 0.7
		trail.scale_amount_min = 1.1
		trail.scale_amount_max = 2.0
		var soot := FireLook.smoke(40, 0.8, 1.5)
		soot.lifetime = 2.6
		soot.position = Vector3(0, 0.8, 0)
		soot.name = "Soot"
		trail.add_child(soot)
	heli.add_child(trail)
	if trail.has_node("Soot"):
		(trail.get_node("Soot") as CPUParticles3D).emitting = true
	trail.emitting = true
	var glow := OmniLight3D.new()
	glow.name = "TrailGlow"
	glow.light_color = Color(1.0, 0.5, 0.18)
	glow.light_energy = 6.0
	glow.omni_range = 22.0
	glow.position = Vector3(0, 4.5, 1.5)
	heli.add_child(glow)
	_fly(0.0)

func _fly(delta: float) -> void:
	crash_clock += delta
	if not is_instance_valid(heli):
		crash_clock = -1.0
		return
	var at: Vector3 = crash.at
	var yaw: float = crash.yaw
	var front := Vector3(-sin(yaw), 0, -cos(yaw))
	var side := Vector3(front.z, 0, -front.x)
	var touch := at - front * SLIDE
	if crash_clock < FLIGHT:
		var t := crash_clock / FLIGHT
		heli.global_position = touch - front * FAR * (1.0 - t) + side * sin(t * 8.0) * 10.0 * t * (1.0 - t) + Vector3.UP * HEIGHT * (1.0 - pow(t, 2.3))
		# Without its tail rotor it begins to turn about itself, and once round it is down.
		heli.rotation = Vector3(-0.22 * t, yaw + TAU * smoothstep(0.35, 1.0, t), sin(crash_clock * 3.1) * 0.3 * t)
		return
	if not bool(crash.down):
		crash.down = true
		_touch_down(touch)
	var s := clampf((crash_clock - FLIGHT) / SLIDE_TIME, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - s, 2.2)
	heli.global_position = touch.lerp(at, eased) + Vector3.UP * lerpf(0.0, -0.62, eased)
	heli.rotation = Vector3(lerpf(-0.16, -0.07, eased), yaw + sin(s * PI) * 0.12, lerpf(0.05, 0.24, eased))
	if s < 1.0:
		if Engine.get_process_frames() % 3 == 0:
			game.fx.dust(heli.global_position + front * 4.0 + side * randf_range(-1.6, 1.6) + Vector3.UP * 0.7, Vector3.UP)
		return
	crash_clock = -1.0
	_at_rest()

func _touch_down(touch: Vector3) -> void:
	game.sounds.play_at("heli_crash", touch + Vector3.UP, 4.0)
	game.player.shake_from(touch, 1.0, 60.0)
	_build_furrow()
	if not game.net.joined:
		game.explode(touch + Vector3.UP * 1.2, 6.5, 45.0, 400.0, "frag")

func _at_rest() -> void:
	var at: Vector3 = crash.at
	var yaw: float = crash.yaw
	var front := Vector3(-sin(yaw), 0, -cos(yaw))
	var side := Vector3(front.z, 0, -front.x)
	heli.set_process(false)
	for light: Light3D in [heli.beam, heli.beacon, heli.work_light, heli.cabin_glow]:
		light.hide()
	heli.get_node("Trail").queue_free()
	heli.get_node("TrailGlow").queue_free()
	# The rotor turns out, crooked.
	var rotor := heli.main_rotor
	rotor.rotation.z = 0.12
	rotor.create_tween().tween_property(rotor, "rotation:y", rotor.rotation.y + 5.0, 1.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_char(heli)
	# A wall like any other from now on.
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	for part in [[Vector3(0, 1.9, -0.6), Vector3(3.0, 3.6, 9.4)], [Vector3(0, 2.8, 6.8), Vector3(1.0, 1.4, 6.4)]]:
		var box := BoxShape3D.new()
		box.size = part[1]
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = part[0]
		body.add_child(shape)
	heli.add_child(body)
	_change_ways(at, 2.3, 6.0, 4.8, yaw, 0.0)
	game.player.shake_from(at, 0.6, 40.0)
	_burn(at + side * 2.9 - front * 1.2, 1.7, 1.7, true, 4.5)
	_burn(at - side * 3.1 + front * 2.6, 1.3, 1.3, true, 2.5)
	_after(0.8, _burn.bind(at - front * 9.5 + side * 1.2, 1.5, 1.4, true, 2.5))
	_after(1.5, _burn.bind(at + Vector3.UP * 3.0 - front * 1.4, 1.0, 1.9, false, 2.5))
	_crackle(at + Vector3.UP)
	for spot: Vector3 in [at - front * 12.5, at + side * 5.6, at - side * 5.8, at + front * 9.0]:
		embers.append(_open_cell(spot))
	if game.net.joined:
		return
	_after(1.4, func() -> void: game.radio("event_heli_down", 7.0))
	_send_burning(4.0)
	# What it carried lies round the wreck, out of the flames.
	var loot := ["supply", GrenadeFinds.KIND, "vest+", "ammo", "health"]
	if dice.randf() < 0.5:
		loot.append("gear+:" + game.drops.pick_gear())
	var places := [front * 7.6 + side * 1.0, front * 4.2 + side * 3.8, -front * 4.6 - side * 3.6, -front * 6.6 + side * 3.6, front * 6.2 - side * 3.4, -front * 2.4 - side * 4.6]
	for i in range(loot.size()):
		game.drop_pickup(_open_cell(at + (places[i] as Vector3)), str(loot[i]))

## Loot beside the wreck lies longer than what an enemy drops (Game._update_pickups).
func keeps(spot: Vector3) -> float:
	return 240.0 if not crash.is_empty() and spot.distance_to(crash.at) < 13.0 else 0.0

## Soot and burnt paint over the whole machine.
func _char(machine: Node3D) -> void:
	for node in machine.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		for i in range(part.mesh.get_surface_count()):
			var old := part.get_active_material(i) as BaseMaterial3D
			if old == null:
				continue
			var burnt := old.duplicate() as BaseMaterial3D
			burnt.albedo_color = (old.albedo_color * 0.34).lerp(Color(0.03, 0.028, 0.026), 0.35)
			burnt.albedo_color.a = old.albedo_color.a
			burnt.roughness = 0.95
			burnt.emission_enabled = false
			part.set_surface_override_material(i, burnt)

## The furrow it ploughs: torn-up soil, a dark rut with a bank on either side that grows
## towards the nose, where the soil is heaped up. [sideways, height]
const PROFILE := [[-2.9, -0.06], [-2.2, 0.16], [-1.65, 0.46], [-1.15, 0.2], [-0.6, 0.05], [0.0, 0.03], [0.6, 0.05], [1.15, 0.2], [1.65, 0.46], [2.2, 0.16], [2.9, -0.06]]

## Nothing grows in the furrow, and round it the grass is singed (foliage.gdshader).
func _clear_grass(on: bool) -> void:
	for node in game.farm.find_children("*", "MultiMeshInstance3D", true, false):
		var paint := (node as MultiMeshInstance3D).material_override as ShaderMaterial
		if paint == null and (node as MultiMeshInstance3D).multimesh.mesh.get_surface_count() > 0:
			paint = (node as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0) as ShaderMaterial
		if paint == null or paint.shader == null or not paint.shader.resource_path.ends_with("foliage.gdshader"):
			continue
		paint.set_shader_parameter("furrowed", 1.0 if on else 0.0)
		if on:
			paint.set_shader_parameter("furrow", Vector4(crash.at.x, crash.at.z, sin(crash.yaw), cos(crash.yaw)))

func _build_furrow() -> void:
	_clear_grass(true)
	var at: Vector3 = crash.at
	var yaw: float = crash.yaw
	var noise := FastNoiseLite.new()
	noise.seed = int(at.x * 91.0 + at.z * 17.0)
	noise.frequency = 0.55
	var length := SLIDE + 9.5
	var steps := 46
	var rows: Array = []
	for i in range(steps + 1):
		var t := float(i) / steps
		var along := length * t
		var rise := smoothstep(0.0, 0.16, t) * (0.75 + 0.6 * t) * (1.0 - smoothstep(0.82, 1.0, t))
		# Before the nose the rut closes and the soil lies in a heap.
		var heap := smoothstep(0.66, 0.8, t) * (1.0 - smoothstep(0.82, 1.0, t))
		var row: Array = []
		for j in range(PROFILE.size()):
			var x: float = float(PROFILE[j][0]) * (0.7 + 0.3 * smoothstep(0.0, 0.2, t)) * (1.0 - 0.75 * pow(smoothstep(0.78, 1.0, t), 2.0))
			var y: float = float(PROFILE[j][1]) * rise
			y += heap * (1.0 - absf(float(PROFILE[j][0])) / 2.9) * 0.62
			if j > 0 and j < PROFILE.size() - 1:
				x += noise.get_noise_2d(along * 2.0, j * 7.0) * 0.3
				y = maxf(0.02, y + noise.get_noise_2d(along * 3.0 + 40.0, j * 5.0) * 0.16 * rise)
			# (z runs from the place where it touched the ground towards the nose, at -z.)
			row.append(Vector3(x, y, SLIDE + 1.0 - along))
		rows.append(row)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(steps):
		for j in range(PROFILE.size() - 1):
			for corner: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				var spot: Vector3 = rows[corner[0]][corner[1]]
				var tone := lerpf(1.0, 0.42, 1.0 - clampf(absf(spot.x) / 1.3, 0.0, 1.0))
				tool.set_color(Color(tone, tone, tone))
				tool.set_uv(Vector2(spot.x, spot.z) * 0.42)
				tool.add_vertex(spot)
	tool.index()
	tool.generate_normals()
	tool.generate_tangents()
	if earth == null:
		earth = StandardMaterial3D.new()
		earth.albedo_texture = load("res://assets/surfaces/earth_albedo.png")
		earth.albedo_color = Color(0.42, 0.34, 0.27)
		earth.normal_enabled = true
		earth.normal_texture = load("res://assets/surfaces/earth_normal.png")
		earth.normal_scale = 1.6
		earth.roughness = 1.0
		earth.vertex_color_use_as_albedo = true
	var shown := MeshInstance3D.new()
	shown.mesh = tool.commit()
	shown.material_override = earth
	add_child(shown)
	shown.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	# Clods that were thrown aside, and the burnt ground round all of it.
	var clod := SphereMesh.new()
	clod.radius = 0.5
	clod.height = 0.8
	clod.radial_segments = 7
	clod.rings = 4
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = clod
	many.instance_count = 54
	for i in range(many.instance_count):
		var sideways := (1.0 if i % 2 == 0 else -1.0) * (2.0 + absf(noise.get_noise_1d(i * 13.0)) * 5.0)
		var back := SLIDE - length * (float(i) / many.instance_count)
		var big := 0.12 + absf(noise.get_noise_1d(i * 31.0 + 9.0)) * 0.6
		many.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(i, i * 2.0, i * 0.7)).scaled(Vector3(big, big * 0.7, big)), Vector3(sideways, big * 0.18, back)))
	var clods := MultiMeshInstance3D.new()
	clods.multimesh = many
	clods.material_override = earth
	add_child(clods)
	clods.global_transform = shown.global_transform
	for mark in [[at, 15.0, 0.92], [at + shown.global_basis.z * 8.0, 10.0, 0.75]]:
		var soot := Decal.new()
		soot.texture_albedo = game.fx.soft_texture
		soot.modulate = Color(0.015, 0.013, 0.012, float(mark[2]))
		soot.size = Vector3(float(mark[1]), 2.4, float(mark[1]))
		soot.cull_mask = 1
		soot.upper_fade = 0.2
		soot.lower_fade = 0.2
		add_child(soot)
		soot.global_position = mark[0]
