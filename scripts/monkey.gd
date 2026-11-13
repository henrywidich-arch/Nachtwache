class_name Monkey
extends Infected
## A monkey of the secret jungle (JungleLevel). Three kinds (Infected.TYPES, "monkey": true):
##   monkey         - small and quick, zigzags in, leaps at one from a few metres and claws;
##                    it jumps up onto ledges, walkways and the steps of the temple.
##   monkey_thrower - the red-faced one: keeps its distance and throws stones, runs off when
##                    one comes close.
##   ape            - the big one: slow to start, then a charge, and a blow with both fists
##                    on the ground that throws everyone near it about.
## It does not walk the map's paths (the jungle has none for it): it runs straight at its
## prey, jumps where something is in the way and around it if that does not help.
## Health, hit zones, kill credit and the co-op copy come from Infected. It belongs to no
## round (spec "apart"): nothing of a night waits for it.

const FALL_PULL := 18.0
## How far it notices survivors, and how far it gives up on them.
const SENSE := 46.0
## The leap (monkey): between these distances, this fast over the ground, this long a rest
## after it; what it does on landing on somebody.
const LEAP_NEAR := 2.8
const LEAP_FAR := 8.5
const LEAP_PACE := 10.0
const LEAP_REST := Vector2(2.2, 3.8)
const LEAP_HARM := 11.0
## The thrower: the distance it likes, how often it throws, how hard a stone hits.
const THROW_NEAR := 7.0
const THROW_FAR := 15.0
const THROW_EVERY := Vector2(2.0, 3.4)
const STONE_HARM := 10.0
const STONE_SPEED := 17.0
## The ape: its blow on the ground (reach, harm at the middle), the wind-up, the rest after.
const POUND_REACH := 3.0
const POUND_HARM := 30.0
const POUND_WIND := 0.75
const POUND_REST := 2.4
## A jump over what is in the way.
const HOP := 6.6
const HOP_APE := 5.4

var mode := "roam"
var mode_left := 0.0
var home := Vector3.INF
var roam_to := Vector3.INF
var leap_rest := 1.0
var throw_rest := 2.0
var pound_rest := 1.0
var think_left := 0.0
var stuck_for := 0.0
var side_step := 0.0
var zig := 1.0
var struck_this := false
var landed_on := false
var voice_player: AudioStreamPlayer3D
var call_left := 2.0
var stretch_shown := 0.0
## How many it hit and leapt, for the checks.
var leaps := 0
var throws := 0
var pounds := 0
## Blows, leaps and stones that struck somebody.
var hits := 0

static func is_monkey(kind_name: String) -> bool:
	return bool(Infected.TYPES.get(kind_name, {}).get("monkey", false))

## Puts a monkey of `kind_name` into the world at `at` (falling from `drop` metres above it:
## out of the trees). Host or single player only; it goes to a co-op guest like any other.
static func spawn_at(game_node: Node3D, kind_name: String, at: Vector3, drop: float = 0.0) -> Monkey:
	var monkey := game_node.body_for(kind_name) as Monkey
	if monkey == null:
		return null
	monkey.game = game_node
	monkey.wave = maxi(1, int(game_node.wave))
	monkey.kind = kind_name
	monkey.position = at + Vector3(0, 0.1 + drop, 0)
	monkey.net_id = game_node.next_net_id
	game_node.next_net_id += 1
	game_node.enemies.add_child(monkey)
	game_node.net.send_spawn(monkey)
	return monkey

func _ready() -> void:
	super._ready()
	alert = true
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.4
	for role in ["voice", "idle", "strike", "pain", "death"]:
		voices[role] = ""
	voice_player = AudioStreamPlayer3D.new()
	voice_player.bus = "Field"
	voice_player.unit_size = 5.0 if kind == "ape" else 3.5
	voice_player.max_distance = 60.0
	voice_player.position = Vector3(0, float(spec.head), 0)
	add_child(voice_player)
	zig = -1.0 if randf() < 0.5 else 1.0
	leap_rest = randf_range(0.4, 1.6)
	throw_rest = randf_range(1.0, 2.2)
	call_left = randf_range(0.5, 3.0)

func _model() -> MonkeyVisual:
	return model as MonkeyVisual

# ---------------------------------------------------------------- whom it goes for

func _choose() -> void:
	var best: Node3D = null
	var best_d := SENSE
	for body in game.survivors:
		var one := body as Node3D
		if not is_instance_valid(one) or not one.has_method("is_targetable") or not one.call("is_targetable"):
			continue
		var d := one.global_position.distance_to(global_position) - (2.0 if one == prey else 0.0)
		if d < best_d:
			best_d = d
			best = one
	if best != null and prey == null:
		cue("call", ["screech"])
	prey = best

# ---------------------------------------------------------------- the mind

func _physics_process(delta: float) -> void:
	if puppet:
		_follow(delta)
		stretch_shown = maxf(0.0, stretch_shown - delta * 1.6)
		_model().stretch = stretch_shown
		return
	if dead:
		if slide.length() > 0.05:
			_slide_on(delta)
		model.animate(delta, 0.0)
		return
	var body := _model()
	# (Where it was put: the test room moves it after it came into the world.)
	if home == Vector3.INF:
		home = global_position
	think_left -= delta
	mode_left -= delta
	leap_rest -= delta
	throw_rest -= delta
	pound_rest -= delta
	cooldown -= delta
	held_left -= delta
	stagger_cooldown -= delta
	if burn_left > 0.0:
		_burn(delta)
		if dead:
			return
	if think_left <= 0.0:
		think_left = 0.45
		_choose()
	var on_floor := is_on_floor()
	if not on_floor:
		velocity.y -= FALL_PULL * delta
	var want := Vector3.ZERO
	var look := Vector3.ZERO
	var pace := speed
	if held_left > 0.0:
		# Knocked back: it stands and takes it.
		want = Vector3.ZERO
	elif mode == "leap":
		_run_leap(delta)
		_move(delta, Vector3(velocity.x, 0, velocity.z), 0.0, true)
		_face(Vector3(velocity.x, 0, velocity.z), delta)
		body.stretch = 1.0 if not on_floor else move_toward(body.stretch, 0.0, delta * 4.0)
		body.animate(delta, Vector2(velocity.x, velocity.z).length())
		_ambient(delta, Vector3.ZERO, false)
		return
	elif mode == "strike":
		look = _to_prey()
		if attack_clock >= 0.0:
			attack_clock += delta
			if not struck and attack_clock >= strike_time:
				struck = true
				_land_blow()
			if attack_clock >= attack_length:
				attack_clock = -1.0
				mode = "hunt"
	elif mode == "pound":
		look = _to_prey()
		attack_clock += delta
		if not struck and attack_clock >= POUND_WIND:
			struck = true
			_pound()
		if attack_clock >= POUND_WIND + 0.6:
			mode = "hunt"
			pound_rest = POUND_REST
	elif mode == "throw":
		look = _to_prey()
		attack_clock += delta
		if not struck and attack_clock >= 0.45:
			struck = true
			_throw()
		if attack_clock >= 0.8:
			mode = "hunt"
			throw_rest = randf_range(THROW_EVERY.x, THROW_EVERY.y)
	elif prey == null or not is_instance_valid(prey):
		mode = "roam"
		want = _roam_way()
		pace = speed * 0.4
		look = want
	else:
		mode = "hunt"
		var result := _hunt(delta, on_floor)
		want = result[0]
		pace = result[1]
		look = want if want.length() > 0.1 else _to_prey()
	body.stretch = move_toward(body.stretch, 0.0, delta * 4.0)
	_move(delta, want * pace, pace, on_floor)
	_face(look, delta)
	body.animate(delta, Vector2(velocity.x, velocity.z).length())
	_ambient(delta, Vector3.ZERO, false)

func _to_prey() -> Vector3:
	if prey == null or not is_instance_valid(prey):
		return Vector3.ZERO
	var to := prey.global_position - global_position
	to.y = 0.0
	return to

## Which way it wants to go while hunting and how fast; starts its attacks.
func _hunt(_delta: float, on_floor: bool) -> Array:
	var to := _to_prey()
	var d := to.length()
	var dy := prey.global_position.y - global_position.y
	var dir := to / maxf(d, 0.01)
	var across := Vector3(-dir.z, 0, dir.x)
	match kind:
		"monkey_thrower":
			if throw_rest <= 0.0 and on_floor and d < THROW_FAR + 6.0 and _clear_to(prey):
				_begin_throw()
				return [Vector3.ZERO, 0.0]
			if d < THROW_NEAR:
				return [(-dir + across * zig * 0.6).normalized(), speed * 1.05]
			if d > THROW_FAR:
				return [(dir + across * zig * 0.25).normalized(), speed]
			if randf() < 0.01:
				zig = -zig
			return [across * zig, speed * 0.55]
		"ape":
			if d < POUND_REACH - 0.6 and absf(dy) < 1.6 and pound_rest <= 0.0 and on_floor:
				_begin_pound()
				return [Vector3.ZERO, 0.0]
			# A charge from further off, a heavy walk near by.
			return [dir, speed * (1.35 if d > 6.0 else 1.0)]
		_:
			var reach := float(spec.reach)
			if d < reach and absf(dy) < 1.4 and cooldown <= 0.0:
				_begin_strike()
				return [Vector3.ZERO, 0.0]
			# Up onto what the prey stands on (a walkway, a step of the temple) or at it.
			var wants_up := dy > 1.1 and d < 6.5
			if on_floor and leap_rest <= 0.0 and ((d > LEAP_NEAR and d < LEAP_FAR and dy > -1.5) or wants_up) and _clear_to(prey):
				_begin_leap(prey.global_position)
				return [Vector3.ZERO, 0.0]
			# Zigzagging in: harder to hit.
			var weave := sin(Time.get_ticks_msec() * 0.004 + net_id) * 0.55 * clampf((d - 2.0) / 6.0, 0.0, 1.0)
			return [(dir + across * weave * zig).normalized(), speed]

func _roam_way() -> Vector3:
	if roam_to == Vector3.INF or global_position.distance_to(roam_to) < 1.2 or mode_left <= 0.0:
		mode_left = randf_range(3.0, 6.0)
		roam_to = home + Vector3(randf_range(-6.0, 6.0), 0, randf_range(-6.0, 6.0))
		if randf() < 0.35:
			return Vector3.ZERO
	var to := roam_to - global_position
	to.y = 0.0
	return to.normalized() if to.length() > 0.5 else Vector3.ZERO

## Moves with the wanted ground velocity; jumps when it runs into something, and goes round
## it when that did not help.
func _move(delta: float, want: Vector3, pace: float, on_floor: bool) -> void:
	if side_step > 0.0:
		side_step -= delta
		want = Vector3(-want.z, 0, want.x) * zig
	var flat := Vector3(velocity.x, 0, velocity.z)
	flat = flat.move_toward(want, (16.0 if on_floor else 3.0) * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	var before := global_position
	move_and_slide()
	if mode == "leap" or pace <= 0.2:
		stuck_for = 0.0
		return
	var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length() / maxf(delta, 0.001)
	if on_floor and moved < pace * 0.35 and want.length() > 0.2:
		stuck_for += delta
		if stuck_for > 0.25 and is_on_wall():
			velocity.y = HOP_APE if kind == "ape" else HOP
			stuck_for = 0.0
			if randf() < 0.4:
				side_step = randf_range(0.5, 1.0)
				zig = -zig
	else:
		stuck_for = maxf(0.0, stuck_for - delta)
	# Fallen out of the world: gone.
	if global_position.y < home.y - 30.0:
		_retire()
		queue_free()

func _face(look: Vector3, delta: float) -> void:
	if look.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-look.x, -look.z), minf(delta * 10.0, 1.0))

# ---------------------------------------------------------------- the monkey's leap and claws

func _begin_leap(target: Vector3) -> void:
	var from := global_position
	var flat := Vector3(target.x - from.x, 0, target.z - from.z)
	var d := flat.length()
	# Lands a little short of the prey, so that it lands on it and not past it.
	var t := clampf(d / LEAP_PACE, 0.35, 0.85)
	var rise := target.y - from.y + 0.25
	velocity = flat / t
	velocity.y = rise / t + 0.5 * FALL_PULL * t
	mode = "leap"
	mode_left = t + 0.6
	landed_on = false
	leaps += 1
	cue("leap")

func _run_leap(_delta: float) -> void:
	if not landed_on and prey != null and is_instance_valid(prey):
		var chest := prey.global_position + Vector3(0, 0.9, 0)
		var me := global_position + Vector3(0, 0.35, 0)
		if me.distance_to(chest) < 1.15:
			landed_on = true
			prey.call("receive_damage", LEAP_HARM * harm(), global_position, "", "special")
			hits += 1
			_hurt_show(prey)
			# Off it again, backwards.
			var back := Vector3(global_position.x - prey.global_position.x, 0, global_position.z - prey.global_position.z).normalized()
			velocity = back * 4.0 + Vector3.UP * 3.0
	if (is_on_floor() and mode_left < 0.45 + 0.6 - 0.1) or mode_left <= 0.0:
		mode = "hunt"
		leap_rest = randf_range(LEAP_REST.x, LEAP_REST.y)
		cooldown = 0.35

func _begin_strike() -> void:
	mode = "strike"
	attack_clock = 0.0
	attack_length = float(spec.attack_time)
	strike_time = float(spec.strike_at)
	struck = false
	cooldown = float(spec.attack_gap)
	cue("attack", ["swipe", attack_length, strike_time])

func _land_blow() -> void:
	if prey == null or not is_instance_valid(prey):
		return
	var to := prey.global_position - global_position
	if Vector2(to.x, to.z).length() <= float(spec.reach) + 0.6 and absf(to.y) < 1.6:
		prey.call("receive_damage", float(spec.damage) * harm(), global_position, "", Skills.kind_of(self))
		hits += 1
		_hurt_show(prey)

func _hurt_show(one: Node3D) -> void:
	game.fx.blood(one.global_position + Vector3(0, 1.0, 0), (one.global_position - global_position).normalized(), false)
	if one == game.player:
		game.player.shake_from(global_position, 0.35, 6.0)

# ---------------------------------------------------------------- the thrower

func _clear_to(one: Node3D) -> bool:
	var from := global_position + Vector3(0, float(spec.head), 0)
	var to := one.global_position + Vector3(0, 1.2, 0)
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _begin_throw() -> void:
	mode = "throw"
	attack_clock = 0.0
	struck = false
	cue("throw")

func _throw() -> void:
	if prey == null or not is_instance_valid(prey):
		return
	throws += 1
	var from := global_position + Vector3(0, float(spec.head) + 0.2, 0) + facing() * 0.3
	# Aimed a little ahead of where the prey runs.
	var target := prey.global_position + Vector3(0, 1.1, 0)
	if prey is CharacterBody3D:
		target += (prey as CharacterBody3D).velocity * clampf(from.distance_to(target) / STONE_SPEED, 0.0, 1.0) * 0.6
	target += Vector3(randf_range(-0.6, 0.6), randf_range(-0.2, 0.4), randf_range(-0.6, 0.6))
	var stone := MonkeyStone.launch(game, from, target, STONE_SPEED, true, self)
	stone.harm = STONE_HARM * harm()
	cue("stone", [from, target])

# ---------------------------------------------------------------- the ape

func _begin_pound() -> void:
	mode = "pound"
	attack_clock = 0.0
	struck = false
	cue("pound_wind")

func _pound() -> void:
	pounds += 1
	var centre := global_position + facing() * 1.2
	for body in game.survivors:
		var one := body as Node3D
		if not is_instance_valid(one) or not one.has_method("is_targetable") or not one.call("is_targetable"):
			continue
		var gap := Vector2(one.global_position.x - centre.x, one.global_position.z - centre.z).length()
		if gap < POUND_REACH and absf(one.global_position.y - centre.y) < 1.8:
			one.call("receive_damage", POUND_HARM * (1.0 - gap / POUND_REACH * 0.5) * harm(), global_position, "", "special")
			if one is CharacterBody3D:
				var away := Vector3(one.global_position.x - centre.x, 0, one.global_position.z - centre.z).normalized()
				(one as CharacterBody3D).velocity += away * 6.0 + Vector3.UP * 3.5
	cue("pound", [centre])

# ---------------------------------------------------------------- what is seen and heard

func show_cue(action: String, args: Array) -> void:
	var body := _model()
	match action:
		"leap":
			body.pounce()
			stretch_shown = 1.0
			_say("screech")
		"attack":
			body.attack(float(args[1]), float(args[2]))
			game.sounds.play_at("swipe", global_position + Vector3.UP * 0.7, -3.0, 1.35)
			if randf() < 0.6:
				_say("chatter")
		"throw":
			body.throw_now(0.8)
			if randf() < 0.5:
				_say("chatter")
		"stone":
			if puppet:
				MonkeyStone.launch(game, args[0] as Vector3, args[1] as Vector3, STONE_SPEED, false, self)
		"pound_wind":
			body.scream()
			_say("roar")
		"pound":
			body.attack(0.5)
			var at := args[0] as Vector3
			game.sounds.play_at("thud", at, 4.0, 0.7)
			game.player.shake_from(at, 0.9, 14.0)
			for i in range(8):
				var way := Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0))
				game.fx.dust(at + way * randf_range(0.6, 2.2) + Vector3.UP * 0.1, Vector3.UP + way * 0.5)
		"call":
			_say(str(args[0]))
			if kind == "ape":
				body.scream()
		"hit":
			body.hit(float(args[0]), float(args[1]))
			if randf() < 0.35:
				_say("screech")
		"stagger":
			body.stagger(str(args[0]) == "stumble")
		"die":
			body.pick_death(false, false, randf_range(-1.0, 1.0))
			body.die("death")
			game.fx.death(self, bool(args[1]), args[2] as Vector3, bool(args[3]))
			var thrown: Vector3 = args[4] if args.size() > 4 else (args[2] as Vector3) * THROW.x
			slide = Vector3(thrown.x, 0, thrown.z) * SLIDE_SHARE
			_say("death")
			_remove_after(8.0)
		_:
			super.show_cue(action, args)

func _say(call_name: String) -> void:
	if voice_player == null:
		return
	if call_name == "screech" and kind == "ape":
		call_name = "roar"
	var stream := MonkeyVoice.pick(call_name if kind != "ape" or call_name == "death" or call_name == "roar" else "grunt")
	if stream == null:
		return
	voice_player.stream = stream
	voice_player.pitch_scale = randf_range(0.92, 1.1) * (0.75 if kind == "ape" and call_name == "death" else 1.0)
	voice_player.volume_db = 2.0 if kind == "ape" else -1.0
	voice_player.play()

## Its voice now and then (instead of the growl of the infected), and the head's hit zone.
func _ambient(delta: float, _look: Vector3, _turn: bool) -> void:
	head_box.global_position = model.skull_position()
	call_left -= delta
	if call_left <= 0.0 and not dead:
		call_left = randf_range(2.5, 7.0) if alert else randf_range(6.0, 12.0)
		if not voice_player.playing:
			_say(["hoo", "chatter", "hoo", "screech"].pick_random() if kind != "ape" else "grunt")

## Thrown about by a blast, burnt, blinded: like the others, but it takes no shield.
func stun(seconds: float) -> void:
	if dead:
		return
	held_left = maxf(held_left, seconds * 0.6)
	cue("stagger", ["stumble"])

func _die(direction: Vector3, headshot: bool, source: Node = null, overkill: bool = false) -> void:
	_retire()
	game.enemy_defeated(self, not uncredited, headshot, source)
	cue("die", ["death", headshot, direction, overkill, fling])
