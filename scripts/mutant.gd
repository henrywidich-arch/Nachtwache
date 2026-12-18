class_name Mutant
extends Infected
## (v1.02, Henry) The six new ones of the later rounds. They come singly, take a lot, and
## each has something of its own:
##   Boner      – slow, plated with bone: a shot at the body does little, his blows do a lot.
##   Aberration – its long arm stretches and strikes from far off; dead, it bursts and
##                whoever stands near sees badly for a moment.
##   Stitchborn – quick; climbs the walls of the farmhouse and comes in through a window.
##   Sporehost  – infects others of the horde (Infected.infest) and lets mycelium grow in
##                doorways and on the floor (Mycelium).
##   Amalgam    – the bioweapon of acid: spits it, leaves it on whom it strikes, bleeds it.
##   Riplasher  – the bioweapon that is hard to see until it strikes or is struck.
## The host decides; what is seen and heard goes to a guest as cues, as everything else.

const KINDS := ["boner", "stitchborn", "sporehost", "aberration", "riplasher", "amalgam"]
## The first round of each, how many a round brings (the last entry goes on for later
## rounds, see count_for), and how many stand at once from a round on.
const FROM := {"boner": 2, "stitchborn": 2, "sporehost": 3, "aberration": 4, "riplasher": 5, "amalgam": 7}
const COUNTS := [0, 1, 2, 2, 3, 3, 4, 5, 5, 6]
const COUNT_MOST := 12
const STANDING := [[1, 1], [5, 2], [8, 3], [14, 4]]

## The Boner's plates: what of a hit on the body gets through.
const PLATES := 0.55

## The Aberration's arm: from how far off it strikes, how near it is too near; seconds of
## the whole act, when the place it strikes at is fixed, and when it lands there; how wide
## it strikes, and what it does.
const LASH_RANGE := Vector2(3.2, 10.0)
const LASH_SECONDS := 2.2
const LASH_FIXED := 0.78
const LASH_LANDS := 1.12
const LASH_WIDE := 0.85
const LASH_HARM := 24.0
const LASH_WAIT := Vector2(3.5, 6.0)
## Its burst: reach and harm, and how far and how long it spoils the sight.
const BURST_REACH := 3.4
const BURST_HARM := 16.0
const BLEAR_REACH := 7.5

## The Amalgam's spit: range, when it leaves the mouth, seconds of the act, its pace.
const SPIT_RANGE := Vector2(4.5, 16.0)
const SPIT_AT := 0.85
const SPIT_SECONDS := 2.2
const SPIT_PACE := 13.0
const SPIT_WAIT := Vector2(5.0, 8.0)
const ACID := Color(0.82, 0.95, 0.1)
## What its acid goes on doing to whom it struck: so many bites, each this hard.
const CORRODE := Vector2i(4, 3)

## The Riplasher is veiled from this far off and beyond; a hit or a blow shows it for a while.
const VEIL_FROM := 3.6
const SHOWN_HIT := 1.6
const SHOWN_BLOW := 1.1

## The Sporehost: seconds between two bursts, when the spores fly, how far they reach, and
## how many of the horde one burst infects at the most.
const CAST_WAIT := Vector2(9.0, 14.0)
const CAST_SECONDS := 2.6
const CAST_AT := 1.15
const CAST_REACH := 7.5
const CAST_MOST := 3

## The Stitchborn: how fast it climbs (m/s), the seconds it needs through the window, how
## near its prey must be to a window (in metres, of the whole way), how long it looks for
## the foot of the wall, and the share of its health that shoots it off the wall.
const CLIMB_PACE := 2.6
const THROUGH := 0.55
const CLIMB_PATIENCE := 14.0
const CLIMB_WAIT := 6.0
const SHOT_OFF := 0.22

var act := ""
var act_clock := 0.0
var act_seconds := 0.0
var act_done := false
var aim := Vector3.ZERO
var shown_left := 0.0
var veiled := false
var stalk_pace := 1.0
## Climbing: "" / "go" (to the foot of the wall) / "up" / "in".
var climb := ""
var climb_clock := 0.0
var climb_wait := 1.0
var window: Dictionary = {}
var from_at := Vector3.ZERO
var hung := 0.0

static func is_one(what: String) -> bool:
	return what in KINDS

static func count_for(number: int) -> int:
	if number < 1:
		return 0
	if number <= COUNTS.size():
		return int(COUNTS[number - 1])
	return mini(COUNT_MOST, int(COUNTS[COUNTS.size() - 1]) + int((number - COUNTS.size()) * 0.5))

static func standing_most(number: int) -> int:
	var most := 1
	for step: Array in STANDING:
		if number >= int(step[0]):
			most = int(step[1])
	return most

## Who comes in a round: `many` of those that may come by then, each once before any comes
## a second time, and the newest of them for certain.
static func draw(number: int, many: int) -> Array:
	var open: Array = KINDS.filter(func(one: String) -> bool: return number >= int(FROM[one]))
	var out: Array = []
	if open.is_empty():
		return out
	var bag: Array = []
	while out.size() < many:
		if bag.is_empty():
			bag = open.duplicate()
			bag.shuffle()
			if out.is_empty():
				for one: String in open:
					if int(FROM[one]) == number:
						bag.erase(one)
						bag.push_front(one)
		out.append(bag.pop_front())
	return out

func _ready() -> void:
	super()
	special_cooldown = randf_range(1.5, 3.5)

# ---------------------------------------------------------------- what it does (host)

func _own(delta: float, target: Vector3, distance: float, same_floor: bool) -> bool:
	if climb != "":
		return _climb_on(delta, target)
	if act != "":
		return _act_on(delta, target)
	match kind:
		"aberration":
			if _free() and special_cooldown <= 0.0 and same_floor and distance > LASH_RANGE.x and distance < LASH_RANGE.y and _clear_line(target):
				_begin_act("lash", LASH_SECONDS)
				return true
		"amalgam":
			if rush_left <= 0.0 and _free() and special_cooldown <= 0.0 and distance > SPIT_RANGE.x and distance < SPIT_RANGE.y and _clear_line(target):
				_begin_act("spit", SPIT_SECONDS)
				return true
			_rush(delta, target, distance, same_floor)
		"sporehost":
			if _free() and special_cooldown <= 0.0 and distance < 26.0 and distance > float(spec.reach):
				special_cooldown = 2.0
				if not _hosts().is_empty() or game.mycelium.wanted(self, target):
					_begin_act("cast", CAST_SECONDS)
					return true
		"riplasher":
			shown_left = maxf(0.0, shown_left - delta)
			if attack_clock >= 0.0:
				shown_left = maxf(shown_left, SHOWN_BLOW)
			var hide := shown_left <= 0.0 and held_left <= 0.0 and burn_left <= 0.0 and distance > VEIL_FROM
			# Short, quiet steps outside striking range. Accelerate over the last
			# few metres, without a speed jump on the frame the veil breaks.
			var pace_goal := lerpf(1.0,0.68,smoothstep(VEIL_FROM,7.2,distance)) if hide else 1.0
			stalk_pace = move_toward(stalk_pace,pace_goal,delta*1.35)
			if hide != veiled:
				cue("veil", [hide])
		"stitchborn":
			climb_wait -= delta
			if climb_wait <= 0.0 and _free():
				climb_wait = 1.2
				if _choose_window(target):
					climb = "go"
					climb_clock = 0.0
					repath_left = 0.0
					return true
	return false

var rush_factor := 1.0
var rush_left := 0.0
var rush_wait := 0.65
const RUSH_TIME := 0.92

# Only the host chooses a burst. Keep pathfinding, collision and slows in Infected.
func _rush(delta: float, target: Vector3, distance: float, same_floor: bool) -> void:
	rush_wait -= delta
	rush_factor = 1.0
	if rush_left <= 0.0 and rush_wait > 0.0:
		return
	var toward := target - global_position
	toward.y = 0.0
	if not same_floor or not _free() or distance < 2.65 or distance > 13.0 or facing().dot(toward.normalized()) < 0.75 or not _clear_line(target, true):
		rush_left = 0.0
		rush_wait = maxf(rush_wait, 0.2)
		return
	if rush_left <= 0.0:
		if distance < 5.0:
			rush_wait = 0.4
			return
		if randf() < 0.35:
			rush_wait = 2.5
			return
		rush_left = RUSH_TIME
		rush_wait = randf_range(5.5, 8.0)
	rush_left = maxf(0.0, rush_left - delta)
	var drive := smoothstep(0.0, 0.2, RUSH_TIME - rush_left) * smoothstep(0.0, 0.24, rush_left)
	rush_factor += 0.72 * drive * smoothstep(2.65, 4.0, distance)

func _begin_attack(clip: String, duration: float, strike_at: float, reach: float, damage: float) -> void:
	if kind == "amalgam":
		# The heavy overhead blow still telegraphs longer than the jab.
		match clip:
			"ama_smash": strike_at = 0.52
			"ama_slash": strike_at = 0.40
			_: strike_at = 0.44
	super(clip, duration, strike_at, reach, damage)

func _free() -> bool:
	return alert and held_left <= 0.0 and attack_clock < 0.0 and is_on_floor()

func _begin_act(what: String, seconds: float) -> void:
	act = what
	act_clock = 0.0
	act_seconds = seconds
	act_done = false
	cue("act", [what, seconds])

func _act_on(delta: float, target: Vector3) -> bool:
	var toward := Vector3(target.x - global_position.x, 0, target.z - global_position.z).normalized()
	if held_left > 0.0:
		# Knocked out of it.
		_end_act()
		return false
	var before := act_clock
	act_clock += delta
	velocity.x = knock.x
	velocity.z = knock.z
	knock = knock.move_toward(Vector3.ZERO, delta * 16.0)
	velocity.y = 0.0 if is_on_floor() else velocity.y - delta * GRAVITY
	move_and_slide()
	match act:
		"lash":
			if before < LASH_FIXED and act_clock >= LASH_FIXED:
				# From here on it strikes where its prey is now: who steps aside is missed.
				var way := (target - global_position).limit_length(LASH_RANGE.y + 1.0)
				aim = global_position + way + Vector3(0, 1.15, 0)
				cue("lash", [aim])
			if not act_done and act_clock >= LASH_LANDS:
				act_done = true
				_lash()
			_ambient(delta, toward if act_clock < LASH_FIXED else Vector3.ZERO, act_clock < LASH_FIXED)
		"spit":
			if not act_done and act_clock >= SPIT_AT:
				act_done = true
				var ahead := target
				if prey is CharacterBody3D:
					var run: Vector3 = (prey as CharacterBody3D).velocity
					ahead += Vector3(run.x, 0, run.z) * 0.35
				var mouth_at: Vector3 = model.head_position() + facing() * 0.3
				cue("spit", [mouth_at, ahead, maxf(0.45, mouth_at.distance_to(ahead) / SPIT_PACE)])
			_ambient(delta, toward, true)
		"cast":
			if not act_done and act_clock >= CAST_AT:
				act_done = true
				cue("spores")
				for other: Infected in _hosts():
					other.infest()
				game.mycelium.seed_by(self, target)
			_ambient(delta, toward, act_clock < CAST_AT)
	if act_clock >= act_seconds:
		_end_act()
	return true

func _end_act() -> void:
	special_cooldown = {"lash": randf_range(LASH_WAIT.x, LASH_WAIT.y), "spit": randf_range(SPIT_WAIT.x, SPIT_WAIT.y)}.get(act, randf_range(CAST_WAIT.x, CAST_WAIT.y))
	act = ""
	cooldown = maxf(cooldown, 0.35)
	repath_left = 0.0

## The arm strikes along its line: everybody of the squad it meets is hit, not only its prey.
func _lash() -> void:
	var from := global_position + Vector3(0, 1.15, 0)
	game.sounds.play_at("thud", aim, 2.0, 1.2)
	game.prune_survivors()
	for survivor: Node3D in game.survivors:
		if not is_instance_valid(survivor) or not survivor.is_targetable():
			continue
		var chest: Vector3 = survivor.global_position + Vector3(0, 1.0, 0)
		var near := Geometry3D.get_closest_point_to_segment(chest, from, aim)
		if absf(chest.y - near.y) < 1.2 and Vector2(chest.x - near.x, chest.z - near.z).length() < LASH_WIDE and _clear_line(survivor.global_position) and not game.boards.between(global_position, survivor.global_position):
			survivor.receive_damage(LASH_HARM * harm(), global_position, "", Skills.kind_of(self))

## Those near by whom the spores can take.
func _hosts() -> Array:
	var out: Array = []
	for node in get_tree().get_nodes_in_group("infected"):
		var other := node as Infected
		if other != null and other != self and other.can_infest() and other.global_position.distance_to(global_position) < CAST_REACH:
			out.append(other)
	out.sort_custom(func(a: Infected, b: Infected) -> bool: return a.global_position.distance_squared_to(global_position) < b.global_position.distance_squared_to(global_position))
	return out.slice(0, CAST_MOST)

# ---------------------------------------------------------------- walls and windows

## The window through which it comes to its prey soonest. False: it goes on foot.
func _choose_window(target: Vector3) -> bool:
	var map: CabinMap = game.cabin
	if map.windows.is_empty() or map.is_indoors(global_position) or not map.is_indoors(target) or global_position.y > 1.0:
		return false
	var level := map.level_of(target)
	var best := INF
	for entry: Dictionary in map.windows:
		if int(entry.level) != level or not _window_free(entry):
			continue
		var way := global_position.distance_to(entry.foot) + (entry.inside as Vector3).distance_to(target) * 1.4
		if way < best and not _taken(entry):
			best = way
			window = entry
	return best < INF and not map.path_between(global_position, window.foot).is_empty()

## Nothing stands before or behind it, and the part of the house behind it is open.
func _window_free(entry: Dictionary) -> bool:
	var map: CabinMap = game.cabin
	if int(entry.boards) > 2:
		return false
	var area := map.area_of(entry.inside)
	if area != "" and not bool(map.area_open.get(area, true)):
		return false
	if not entry.has("free"):
		var space := get_world_3d().direct_space_state
		var foot: Vector3 = entry.foot
		var sill: Vector3 = entry.at
		var over := sill + Vector3(0, 0.55, 0)
		var out: Vector3 = entry.out
		var free: bool = space.intersect_ray(PhysicsRayQueryParameters3D.create(foot + Vector3(0, 0.4, 0), Vector3(foot.x, sill.y + 0.9, foot.z), 1)).is_empty()
		free = free and space.intersect_ray(PhysicsRayQueryParameters3D.create(over + out * 0.7, over - out * 0.9, 1)).is_empty()
		for spot: Array in [[foot, 0], [entry.inside, int(entry.level)]]:
			var at: Vector3 = spot[0]
			var grid: AStarGrid2D = map.navigation[int(spot[1])]
			var cell := Vector2i(roundi(at.x / CabinMap.CELL), roundi(at.z / CabinMap.CELL))
			free = free and grid.is_in_boundsv(cell) and not grid.is_point_solid(cell)
		entry["free"] = free
	return bool(entry.free)

## Another one is on its way through it.
func _taken(entry: Dictionary) -> bool:
	for node in get_tree().get_nodes_in_group("infected"):
		var other := node as Mutant
		if other != null and other != self and other.climb != "" and other.window.get("at") == entry.at:
			return true
	return false

func _climb_on(delta: float, target: Vector3) -> bool:
	climb_clock += delta
	var wall: Vector3 = -(window.out as Vector3)
	if climb == "go":
		var foot: Vector3 = window.foot
		var gap := Vector2(foot.x - global_position.x, foot.z - global_position.z)
		if held_left > 0.0:
			held_left -= delta
			velocity = Vector3(0, velocity.y, 0)
			_ambient(delta, Vector3.ZERO, false)
			move_and_slide()
			return true
		# (Somebody near by is worth more than the window; and so is the open door if its prey
		# came out meanwhile.)
		var near := global_position.distance_to(target)
		if climb_clock > CLIMB_PATIENCE or near < 3.0 or not game.cabin.is_indoors(target):
			_climb_off()
			return false
		if gap.length() < 0.55:
			climb = "up"
			hung = 0.0
			collision_mask = 0
			velocity = Vector3.ZERO
			from_at = global_position
			cue("climb", [true])
			return true
		var way := _steer(foot, delta)
		if gap.length() < 1.6:
			way = Vector3(gap.x, 0, gap.y).normalized()
		velocity.x = way.x * speed
		velocity.z = way.z * speed
		velocity.y = 0.0 if is_on_floor() else velocity.y - delta * GRAVITY
		move_and_slide()
		_ambient(delta, way, true)
		return true
	var sill: Vector3 = window.at
	if climb == "up":
		hung += delta
		var hold := sill + (window.out as Vector3) * 0.5
		var y := minf(sill.y - 0.45, global_position.y + CLIMB_PACE * delta)
		var settle := minf(1.0, hung / 0.25)
		global_position = Vector3(lerpf(from_at.x, hold.x, settle), maxf(y, global_position.y), lerpf(from_at.z, hold.z, settle))
		if y >= sill.y - 0.451:
			climb = "in"
			hung = 0.0
			from_at = global_position
			cue("window", [sill, wall])
	else:
		hung += delta
		var u := minf(1.0, hung / THROUGH)
		var goal: Vector3 = window.inside
		var flat := from_at.lerp(goal, smoothstep(0.1, 1.0, u))
		# Up over the sill first, then down to the floor.
		var over := sill.y + (0.1 if int(window.boards) < 2 else 0.22)
		flat.y = lerpf(from_at.y, over, smoothstep(0.0, 0.45, u)) if u < 0.5 else lerpf(over, goal.y, smoothstep(0.5, 1.0, u))
		global_position = flat
		if u >= 1.0:
			_climb_off()
			cooldown = minf(cooldown, 0.2)
			return false
	_ambient(delta, wall, true)
	return true

func _climb_off() -> void:
	if climb in ["up", "in"]:
		cue("climb", [false])
		collision_mask = 1 | 2 | 4 | 16
	climb = ""
	climb_wait = CLIMB_WAIT
	repath_left = 0.0

# ---------------------------------------------------------------- hits and death

func hide_share(point: Vector3) -> float:
	return PLATES if kind == "boner" and not point.distance_to(head_box.global_position) < float(spec.head_size) + 0.1 else 1.0

func receive_hit(amount: float, direction: Vector3, headshot: bool = false, source: Node = null) -> void:
	shown_left = maxf(shown_left, SHOWN_HIT)
	super(amount, direction, headshot, source)
	if not dead and climb == "up" and burst > max_health * SHOT_OFF:
		# Shot off the wall: it drops, and has to pick itself up.
		_climb_off()
		_stagger(true)

## It has struck somebody (asked by Infected when a blow lands).
func _landed(victim: Node3D) -> void:
	match kind:
		"amalgam":
			_corrode(victim)
		"boner", "aberration":
			game.sounds.play_at("thud", victim.global_position, 3.0)
			game.player.shake_from(global_position, 0.8, 8.0)

func _corrode(victim: Node3D) -> void:
	for i in range(CORRODE.x):
		await get_tree().create_timer(0.6, false).timeout
		if not is_instance_valid(self) or not is_instance_valid(victim) or not victim.is_targetable():
			return
		victim.receive_damage(CORRODE.y * harm(), Vector3.INF, "gas")

func bursts_wet() -> bool:
	return kind == "aberration" or super()

func _die(direction: Vector3, headshot: bool, source: Node = null, overkill: bool = false) -> void:
	if climb != "":
		climb = ""
	if kind != "aberration":
		super(direction, headshot, source, overkill)
		if kind == "amalgam":
			cue("bleed", [global_position])
		return
	_retire()
	game.enemy_defeated(self, not uncredited, headshot, source)
	cue("swell")
	create_tween().tween_callback(_tear).set_delay(0.28)

func _tear() -> void:
	cue("burst")
	game.explode(global_position + Vector3(0, 0.9, 0), BURST_REACH, 0.0 if burn_tame else BURST_HARM, 90.0, "boomer", self)
	queue_free()

# ---------------------------------------------------------------- what is seen and heard

func show_cue(action: String, args: Array) -> void:
	var body := model as MutantVisual
	match action:
		"act":
			body.perform(str(args[0]), float(args[1]))
			match str(args[0]):
				"lash": game.sounds.play_at("charger_roar", mouth(), 1.0, 0.75)
				"spit": game.sounds.play_at("gurgle", mouth(), 4.0, 0.7)
				"cast": game.sounds.play_at("gurgle", mouth(), 4.0, 0.55)
		"lash":
			body.reach(args[0])
			game.sounds.play_at("swing_heavy", mouth(), 6.0, 0.7)
			game.sounds.play_at("squish", mouth(), 0.0, 0.8)
		"spit":
			ProwlerPool.spit(game, args[0], args[1], float(args[2]), harm(), ACID)
			game.sounds.play_at("bio_screech", mouth(), -2.0, 1.2)
		"bleed":
			ProwlerPool.spill(game, game.fx.floor_below((args[0] as Vector3) + Vector3(0, 0.6, 0)), harm() * 0.7, ACID)
			game.sounds.play_at("hiss", args[0], 2.0, 0.7)
		"spores":
			Mycelium.puff(game, global_position + Vector3(0, 1.3, 0), CAST_REACH)
			game.sounds.play_at("pop", mouth(), 2.0, 0.55)
			game.sounds.play_at("hiss", mouth(), 2.0, 0.6)
		"veil":
			veiled = bool(args[0])
			body.veil(veiled)
			game.sounds.play_at("hiss", global_position + Vector3.UP, -12.0, 1.9 if veiled else 1.4)
		"climb":
			body.hang(bool(args[0]))
			if bool(args[0]):
				game.sounds.play_at("board_creak", global_position + Vector3.UP, 2.0, 1.2)
				game.sounds.play_at("striker_idle", mouth(), 2.0)
		"window":
			body.crawl(THROUGH * 1.15)
			game.sounds.play_at("board_break", args[0], 4.0)
			game.sounds.play_at("striker_attack", mouth(), 2.0)
			for i in range(4):
				game.fx.dust((args[0] as Vector3) + Vector3(randf_range(-0.3, 0.3), randf_range(0.1, 0.9), randf_range(-0.3, 0.3)), args[1])
		"bellow":
			body.roar()
			game.sounds.play_at(str(spec.roar), mouth(), 3.0)
			game.player.shake_from(global_position, 0.45, 20.0)
		"burst":
			super(action, args)
			# Its filth in the eyes: the picture swims for a few seconds.
			var player: Survivor = game.player
			if not player.down and player.global_position.distance_to(global_position) < BLEAR_REACH and _clear_line(player.global_position):
				game.kit.dazzled = maxf(game.kit.dazzled, 1.0)
		"die":
			if veiled:
				veiled = false
				body.veil(false)
			super(action, args)
		_:
			super(action, args)
