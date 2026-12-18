class_name CruSoldier
extends Infected
## A soldier of Helix's Containment Response Unit: a human enemy that shoots, moves from
## cover to cover, flanks, throws grenades, throws itself out of the line of fire and looks
## after its squad. The infected leave the C.R.U. alone, and the C.R.U. leaves them alone.
## Health, hit zones, kill credit and the co-op mirror come from Infected; this script
## replaces how it thinks and moves.

## What each role fights with. burst and pause: shots in a row, then seconds of rest.
## magazine and reload: (v1.00, Henry) small enough that everyone has to load now and then, and
## long enough to use it: he kneels, calls it out and does not shoot.
## range: how far from its target it likes to stand; nothing he fires reaches much further
## (shot_reach), and from FULL_HARM of that way on it hurts less and less. flank: chance that this soldier
## works its way round the target instead of facing it. armour: share of damage it takes.
const ROLES := {
	"assault": {"damage": 3.5, "interval": 0.11, "burst": [3, 5], "pause": [0.8, 1.5], "magazine": 16, "reload": 3.0, "spread": 0.045, "pellets": 1, "sound": "shot", "range": [9.0, 18.0], "grenades": 1, "flank": 0.35, "armour": 1.0},
	"shotgunner": {"damage": 3.5, "interval": 1.0, "burst": [1, 2], "pause": [0.6, 1.1], "magazine": 4, "reload": 3.2, "spread": 0.09, "pellets": 7, "sound": "shotgun", "range": [4.0, 8.0], "grenades": 0, "flank": 0.5, "armour": 1.0},
	"heavy": {"damage": 2.6, "interval": 0.085, "burst": [10, 18], "pause": [1.3, 2.2], "magazine": 45, "reload": 4.5, "spread": 0.07, "pellets": 1, "sound": "shot", "range": [10.0, 19.0], "grenades": 0, "flank": 0.0, "armour": 0.7},
	"marksman": {"damage": 20.0, "interval": 1.9, "burst": [1, 1], "pause": [2.0, 3.0], "magazine": 3, "reload": 3.4, "spread": 0.006, "pellets": 1, "sound": "shot", "range": [19.0, 30.0], "grenades": 0, "flank": 0.15, "armour": 1.0},
	"medic": {"damage": 3.0, "interval": 0.13, "burst": [2, 4], "pause": [1.1, 1.9], "magazine": 14, "reload": 3.0, "spread": 0.05, "pellets": 1, "sound": "shot", "range": [11.0, 18.0], "grenades": 0, "flank": 0.0, "armour": 1.0},
	"commander": {"damage": 4.0, "interval": 0.11, "burst": [4, 6], "pause": [0.7, 1.2], "magazine": 18, "reload": 2.8, "spread": 0.04, "pellets": 1, "sound": "shot", "range": [10.0, 19.0], "grenades": 2, "flank": 0.2, "armour": 0.85},
	# elite: an AK-47, armour that stops four in ten of what hits him, and gas grenades
	# (gas: true) that leave a cloud where a frag would have burst.
	"elite": {"damage": 5.0, "interval": 0.1, "burst": [4, 7], "pause": [0.6, 1.1], "magazine": 20, "reload": 2.7, "spread": 0.036, "pellets": 1, "sound": "ak", "range": [10.0, 20.0], "grenades": 2, "flank": 0.45, "armour": 0.6, "gas": true},
	# shield: nothing gets through from the front; he turns slowly, never dodges and
	# never falls back. Run round him, or use something that explodes.
	# The operators (see Operator): one of a kind each, alone, and tougher than a squad.
	# Phantom works his way round with a suppressed carbine, Havoc comes close with a
	# shotgun, Ghost stays back with a rifle. operator: he never falls back to hide.
	"phantom": {"damage": 4.6, "interval": 0.085, "burst": [5, 8], "pause": [0.5, 0.9], "magazine": 20, "reload": 2.3, "spread": 0.034, "pellets": 1, "sound": "badger", "range": [8.0, 17.0], "grenades": 0, "flank": 0.85, "armour": 0.55, "operator": true},
	"havoc": {"damage": 4.0, "interval": 0.85, "burst": [2, 3], "pause": [0.5, 0.9], "magazine": 6, "reload": 2.9, "spread": 0.085, "pellets": 7, "sound": "shotgun", "range": [4.0, 9.0], "grenades": 0, "flank": 0.4, "armour": 0.45, "operator": true},
	"ghost": {"damage": 22.0, "interval": 1.5, "burst": [1, 1], "pause": [1.4, 2.2], "magazine": 4, "reload": 3.0, "spread": 0.005, "pellets": 1, "sound": "shot", "range": [17.0, 27.0], "grenades": 0, "flank": 0.3, "armour": 0.6, "operator": true},
	# fire: the fire brigade (see Infected.TYPES.cru_fire): a rifle, a thick suit, close up.
	"fire": {"damage": 3.6, "interval": 0.11, "burst": [4, 6], "pause": [0.8, 1.4], "magazine": 18, "reload": 3.0, "spread": 0.05, "pellets": 1, "sound": "shot", "range": [6.0, 13.0], "grenades": 0, "flank": 0.3, "armour": 0.85},
	# juggernaut: comes ever closer, never dodges, never falls back.
	"juggernaut": {"damage": 3.4, "interval": 0.8, "burst": [2, 4], "pause": [1.2, 1.9], "magazine": 8, "reload": 4.2, "spread": 0.1, "pellets": 8, "sound": "shotgun", "range": [2.0, 6.0], "grenades": 0, "flank": 0.0, "armour": 0.7, "steady": true},
	"shield": {"damage": 3.2, "interval": 0.3, "burst": [2, 3], "pause": [1.0, 1.7], "magazine": 8, "reload": 3.0, "spread": 0.05, "pellets": 1, "sound": "pistol", "range": [3.0, 6.5], "grenades": 0, "flank": 0.0, "armour": 1.0, "shield": true}
}
## The shield covers this angle to either side of where its bearer faces (radians), and
## he turns no faster than this (radians a second).
const SHIELD_ARC := 1.15
const SHIELD_TURN := 0.95
const BASTION_TURN := 1.25
const VISOR_HITS := 5
const VISOR_CENTER := Vector3(0,1.525,-0.021)
const VISOR_HALF := Vector2(0.345,0.107)
var visor_marks := PackedVector2Array()
## Seconds a target has to be in sight before the first shot, on normal difficulty.
const REACTION := 0.9
## Up to this share of their reach bullets do their whole harm; at its end FAR_HARM of it.
const FULL_HARM := 0.55
const FAR_HARM := 0.45
## A commander steadies everyone within this distance; a medic looks this far for wounded.
const COMMAND_RANGE := 14.0
const MEDIC_RANGE := 16.0
## Sideways dash out of the line of fire: speed and duration.
const ROLL_SPEED := 5.4
const ROLL_SECONDS := 0.72
## (v1.00, Henry) What a bullet still does where it strikes a soldier: his head is worth the
## aim, his vest holds much back, and in the arms and legs he bears the most. For the
## operators and the Juggernaut a shot in the head does what it always did.
const HEAD_SHARE := 1.3
const BODY_SHARE := 0.8
const ARM_SHARE := 0.62
const LEG_SHARE := 0.62
## The rank and file (not the operators, nor who is slow anyway) move at this share of their
## speed and turn no faster than this (radians a second): one can get round them.
const RANK_PACE := 0.84
const RANK_TURN := 2.4
## Nobody shoots further than this past where he faces.
const SHOOT_ARC := 0.5
## Below this share of his height are his legs; this far off his middle (in widths of him)
## are his arms.
const LEGS_TO := 0.47
const ARMS_FROM := 0.72
## Those who take everything without a flinch reel for a moment after losing this share of
## their health in one burst of fire.
const REEL_SHARE := 0.055
## The voices of the unit; every soldier has one of them for good.
const VOICES := ["cru", "cru2", "cru3", "cru4"]

var role: Dictionary
var body: CruVisual
## Where it wants to stand, and how long until it picks a new place.
var post := Vector3.INF
var post_left := 0.0
var ammo := 30
var reload_left := 0.0
var rounds_left := 0
var shot_wait := 0.0
var pause_wait := 1.0
## Shots still to be shown and heard (on both machines of a co-op match).
var volley := 0
var volley_gap := 0.1
var volley_clock := 0.0
var volley_sound := "shot"
var seen_for := 0.0
var grenades := 0
var grenade_wait := 5.0
var roll_left := 0.0
var roll_dir := Vector3.ZERO
var roll_wait := 0.0
## Seconds it keeps out of the fight after being badly hurt.
var retreating := 0.0
## Seconds its aim is off after the commander fell.
var rattled := 0.0
var boosted := false
var flanker := false
var flank_side := 1.0
var think_left := 0.0
var patient: CruSoldier
var heal_clock := 0.0
var stuck_for := 0.0
## Down on one knee.
var low := false
var contact_wait := 0.0
var push_wait := 6.0
var block_wait := 0.0
## The rest of what the rank and file call out (see _chatter): seconds until the next
## taunt, "lost them", "I am hit" and "suppressing" of this soldier.
var jeer_wait := 10.0
var lost_wait := 0.0
var ouch_wait := 0.0
var suppress_wait := 0.0
## How long the target was in sight the last time, and how long it has been hidden since.
var sight_held := 0.0
var hidden_for := 0.0

func _ready() -> void:
	super._ready()
	role = ROLES[str(spec.role)]
	body = model as CruVisual
	if kind == Counters.BASTION:
		add_to_group("bastion_visors")
	if kind != Counters.BASTION and role.get("shield", false) and not puppet and game.is_playing():
		game.tell_once("shield", "shield_seen")
	if str(spec.role) == "elite" and not puppet:
		game.tell_once("elite", "elite_seen")
	ammo = int(role.magazine)
	grenades = int(role.grenades)
	flanker = randf() < float(role.flank)
	flank_side = 1.0 if randf() < 0.5 else -1.0
	think_left = randf() * 0.4
	pause_wait = randf_range(0.5, 1.2)
	grenade_wait = randf_range(4.0, 9.0)
	jeer_wait = randf_range(8.0, 16.0)

## How sharp the unit is on this difficulty.
func _tactics() -> float:
	return float(game.rules.get("tactics", 1.0))

func _squad() -> Array:
	var out: Array = []
	for node in get_tree().get_nodes_in_group("infected"):
		if node is CruSoldier and not node.dead:
			out.append(node)
	return out

## How high above its feet the prey is looked for and shot at: lower when it ducks.
func _prey_height() -> float:
	return float(prey.chest_height()) if is_instance_valid(prey) and prey.has_method("chest_height") else 1.15

func _sight(target: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.55, 0), target + Vector3(0, _prey_height() - 0.05, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

# ---------------------------------------------------------------- what others see and hear

func show_cue(action: String, args: Array) -> void:
	match action:
		"visor":
			if kind != Counters.BASTION or dead or args[0].size() <= visor_marks.size():
				return
			visor_marks = args[0]
			body.call("show_visor",visor_marks)
			if bool(args[1]):
				var p := visor_marks[visor_marks.size()-1]
				var spot := body.shield.to_global(VISOR_CENTER+Vector3(p.x,p.y,0))
				if visor_marks.size() >= VISOR_HITS:
					game.sounds.play_at("lamp_break",spot,0.0,0.84)
					game.fx.lamp_burst(spot,facing())
				else:
					game.sounds.play_at("lamp_break",spot,-10.0,1.55)
					game.fx.dust(spot,facing())
		"brace", "bash":
			body.call("shield_motion", action)
			game.sounds.play_at("bolt", global_position + Vector3.UP, 2.0, 0.65)
		"volley":
			volley = int(args[0])
			volley_gap = float(args[1])
			volley_sound = str(args[2])
			volley_clock = 0.0
		"reload":
			body.soldier.reload(float(args[0]))
			game.sounds.play_at("mag_out", global_position + Vector3(0, 1.2, 0), -4.0)
		"dodge":
			body.soldier.roll(ROLL_SECONDS)
			game.sounds.play_at("step_grass", global_position, 3.0, 1.4)
		"crouch":
			body.soldier.crouched = bool(args[0])
		"grenade":
			body.soldier.throw()
			game.sounds.play_at("equip", global_position + Vector3(0, 1.4, 0), 2.0, 0.8)
			if (args[0] as Vector3).distance_to(game.player.global_position) < 11.0:
				if args.size() > 1 and bool(args[1]):
					game.hud.announce("GASGRANATE!", "Raus da – oder Maske auf!", 1.8)
				else:
					game.hud.announce("GRANATE!", "Weg da!", 1.4)
		"heal":
			game.sounds.play_at("pickup", global_position + Vector3.UP, -2.0)
		"block":
			# A bullet rings off the shield.
			var plate := global_position + Vector3(0, 1.1, 0) + facing() * 0.5
			game.fx.dust(plate + Vector3(randf_range(-0.2, 0.2), randf_range(-0.4, 0.4), 0), facing())
			game.sounds.play_at("bolt", plate, 1.0, randf_range(1.5, 1.9))
		_:
			super.show_cue(action, args)

## Muzzle flash, recoil and sound of a burst, shot by shot.
func _show_volley(delta: float) -> void:
	body.firing = volley > 0 and not dead
	if volley <= 0 or dead:
		return
	volley_clock -= delta
	if volley_clock <= 0.0:
		volley_clock = volley_gap
		volley -= 1
		body.soldier.shot()
		game.sounds.play_at(volley_sound, body.muzzle_position(), -5.0)
		if puppet:
			# A guest does not know where the bullets went; a tracer along the barrel shows
			# that it is being shot at.
			var muzzle := body.muzzle_position()
			game.fx.tracer(muzzle, muzzle + facing() * 40.0 + Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)))

## Shouts something, here and on the other player's machine.
func say(what: String) -> void:
	cue("say", [what])

## Which of the unit's voices is his: the same on both machines of a co-op match.
func voice() -> String:
	return VOICES[net_id % VOICES.size()]

## True if there is room to throw himself `way`: the whole length of the roll is free at
## knee and at chest height, and there is floor where it ends.
func _room_to_roll(way: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var reach := ROLL_SPEED * ROLL_SECONDS + 0.4
	for height in [0.45, 1.0]:
		var from := global_position + Vector3(0, height, 0)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * reach, 1 | 16, [get_rid()])).is_empty():
			return false
	var end := global_position + way * (reach - 0.4) + Vector3(0, 0.6, 0)
	return not space.intersect_ray(PhysicsRayQueryParameters3D.create(end, end + Vector3.DOWN * 1.3, 1)).is_empty()

# ---------------------------------------------------------------- damage

## Glass coordinates, clipped to the first solid hit and the moving frame.
func visor_intersection(origin: Vector3, direction: Vector3, limit: float) -> Vector2:
	if dead or not blocks(direction):
		return Vector2.INF
	var local := body.shield.to_local(origin) - VISOR_CENTER
	var ray := body.shield.global_basis.inverse() * direction
	if ray.z < 0.1 or local.z >= 0.0:
		return Vector2.INF
	var distance := -local.z / ray.z
	if distance > limit:
		return Vector2.INF
	var p := Vector2(local.x,local.y) + Vector2(ray.x,ray.y)*distance
	# Both the recessed glass and the lip of the frame must be in the line of sight.
	var edge := p - Vector2(ray.x,ray.y)*(0.059/ray.z)
	if not inside_visor(p) or not inside_visor(edge):
		return Vector2.INF
	return p

static func inside_visor(p: Vector2) -> bool:
	return p.is_finite() and absf(p.x) < VISOR_HALF.x and absf(p.y) < VISOR_HALF.y

func chip_visor(point: Vector2) -> void:
	if dead or kind != Counters.BASTION or visor_marks.size() >= VISOR_HITS or not inside_visor(point):
		return
	if puppet:
		game.net.report_visor(self,point)
	else:
		var marks := visor_marks.duplicate()
		marks.append(point)
		cue("visor",[marks,true])

func blocks(direction: Vector3) -> bool:
	if dead or not role.get("shield", false) or game.blasting:
		return false
	var flat := Vector3(direction.x, 0, direction.z)
	if kind == Counters.BASTION:
		return direction.normalized().y < -0.65 or (flat.length() > 0.01 and facing().angle_to(-flat) < SHIELD_ARC + 0.17)
	return flat.length() > 0.01 and facing().angle_to(-flat) < SHIELD_ARC

func hide_share(point: Vector3) -> float:
	if is_headshot(point) or point.distance_to(head_box.global_position) < float(spec.head_size) + 0.07:
		return 1.0 if role.get("operator", false) or role.get("steady", false) else HEAD_SHARE
	var from := point - global_position
	if from.y < float(spec.height) * LEGS_TO * (0.65 if low else 1.0):
		return LEG_SHARE
	var ahead := facing()
	if absf(from.x * ahead.z - from.z * ahead.x) > float(spec.radius) * ARMS_FROM:
		return ARM_SHARE
	return BODY_SHARE

func receive_hit(amount: float, direction: Vector3, headshot: bool = false, source: Node = null) -> void:
	if blocks(direction):
		if block_wait <= 0.0 and not puppet:
			block_wait = 0.09
			cue("block")
		return
	# What the armour stops; some of the player's weapons go through it.
	var stopped := 1.0 - float(role.armour)
	if source == null:
		stopped *= game.piercing
	super.receive_hit(amount * (1.0 - stopped), direction, headshot, source)
	if dead or puppet:
		return
	if str(spec.stagger) == "" and not role.get("shield", false) and stagger_cooldown <= 0.0 and burst >= max_health * REEL_SHARE:
		_stagger(false)
	threatened()
	# Badly hurt, the rank and file fall back to lick their wounds.
	if health < max_health * 0.35 and retreating <= 0.0 and not str(spec.role) in ["heavy", "commander", "shield"] and not role.get("operator", false) and not role.get("steady", false):
		retreating = randf_range(6.0, 9.0)
		post_left = 0.0
		say("retreat")
	elif ouch_wait <= 0.0 and not role.get("operator", false):
		# A hit he shrugs off is worth a curse now and then.
		ouch_wait = randf_range(6.0, 10.0)
		if randf() < 0.4:
			say("hit")

func _die(direction: Vector3, headshot: bool, source: Node = null, overkill: bool = false) -> void:
	super._die(direction, headshot, source, overkill)
	for ally in _squad():
		if ally.global_position.distance_to(global_position) < 16.0:
			ally.say("man_down")
			break
	if str(spec.role) == "commander":
		# Without its commander the squad loses its nerve for a while.
		for ally in _squad():
			ally.rattled = 5.0

## Share of a hit that gets past his armour when it stops only `left` of what it would.
func armour_share(left: float) -> float:
	return 1.0 - (1.0 - float(role.armour)) * clampf(left, 0.0, 1.0)

## The same as a factor on a hit before the plain armour is taken off it: what a guest of
## a co-op match reports to the host, who knows nothing of the guest's weapon.
func armour_gain(left: float) -> float:
	return armour_share(left) / maxf(0.05, float(role.armour))

## A shot came close or struck home: now and then the soldier throws itself aside.
func threatened(force: bool = false) -> void:
	if dead or roll_left > 0.0 or held_left > 0.0 or str(spec.role) in ["heavy", "shield"] or role.get("steady", false) or not is_instance_valid(prey):
		return
	# Never on a flight of stairs: there is a wall or a rail to either side.
	if game.cabin.has_method("on_stairs") and game.cabin.on_stairs(global_position):
		return
	if not force:
		if roll_wait > 0.0:
			return
		if randf() > 0.45 * _tactics():
			roll_wait = 1.0
			return
	roll_wait = randf_range(4.0, 7.0) / _tactics()
	var to: Vector3 = prey.global_position - global_position
	var across := Vector3(-to.z, 0, to.x).normalized() * (1.0 if randf() < 0.5 else -1.0)
	# Towards the side that has room; with none on either side he stays on his feet.
	if not _room_to_roll(across):
		across = -across
		if not _room_to_roll(across):
			return
	roll_dir = across
	roll_left = ROLL_SECONDS
	rounds_left = 0
	cue("dodge", [across])

# ---------------------------------------------------------------- behaviour

func _physics_process(delta: float) -> void:
	_show_volley(delta)
	if spec.has("tread") and not dead:
		_tread()
	if dead:
		_smoulder(delta)
		model.animate(delta, 0.0)
		return
	if puppet:
		_mirror(delta)
		return
	if not game.is_playing():
		return
	_burn(delta)
	if dead:
		return
	model.animate(delta, 0.0)
	head_box.global_position = model.head_position()
	think_left -= delta
	post_left -= delta
	pause_wait -= delta
	block_wait -= delta
	shot_wait -= delta
	grenade_wait -= delta
	roll_wait -= delta
	rattled -= delta
	retreating -= delta
	stagger_cooldown -= delta
	burst_left -= delta
	if burst_left <= 0.0:
		burst = 0.0
	if think_left <= 0.0 or not is_instance_valid(prey) or not prey.is_targetable():
		think_left = 0.4
		prey = game.nearest_survivor(global_position, prey)
		if is_instance_valid(quarry) and quarry.is_targetable():
			prey = quarry
		boosted = _near_commander()
		if str(spec.role) == "medic":
			_find_patient()
	var target: Vector3 = game.kit.where(prey)
	var to := target - global_position
	var distance := Vector2(to.x, to.z).length()
	var sees: bool = prey.is_targetable() and not game.kit.veiled(prey) and _sight(target)
	contact_wait -= delta
	if sees and seen_for <= 0.0 and contact_wait <= 0.0:
		contact_wait = 14.0
		say("contact")
	seen_for = seen_for + delta if sees else 0.0
	_chatter(delta, sees)
	if str(spec.role) == "commander":
		push_wait -= delta
		if push_wait <= 0.0:
			push_wait = randf_range(11.0, 18.0)
			say("push")
	if post == Vector3.INF or post_left <= 0.0:
		_choose_post(target)
	# --- where to go
	var direction := Vector3.ZERO
	var pace := 0.0
	if roll_left > 0.0:
		roll_left -= delta
		direction = roll_dir
		pace = ROLL_SPEED
	elif held_left > 0.0:
		held_left -= delta
	elif is_instance_valid(patient) and not patient.dead:
		# The medic's place is with the wounded.
		if patient.global_position.distance_to(global_position) > 1.8:
			direction = _steer(patient.global_position, delta)
			pace = speed
			heal_clock = 0.0
		else:
			heal_clock += delta
			if heal_clock >= 2.5:
				heal_clock = 0.0
				patient.health = minf(patient.max_health, patient.health + patient.max_health * 0.6)
				patient.retreating = 0.0
				patient = null
				cue("heal")
	else:
		var gap := Vector2(post.x - global_position.x, post.z - global_position.z).length()
		var stop_gap := 1.23 if kind == Counters.BASTION and sees else 0.7
		if gap > stop_gap or absf(post.y - global_position.y) > 1.2:
			direction = _steer(post, delta)
			# In sight of the target it advances at a walk, weapon up.
			pace = speed if gap > 5.0 or not sees else speed * 0.55
			if haste() > 1.0:
				pace = speed * haste()
	if roll_left <= 0.0 and rank():
		pace *= RANK_PACE
	# Getting nowhere: somewhere else will do.
	if pace > 0.5 and get_real_velocity().length() < pace * 0.2:
		stuck_for += delta
		# (At boards he is busy kicking them in: FarmBoards.shove.)
		if stuck_for > 0.8 and game.boards.barring(global_position, path, path_index) < 0:
			stuck_for = 0.0
			post_left = 0.0
	else:
		stuck_for = 0.0
	knock = knock.move_toward(Vector3.ZERO, delta * 16.0)
	velocity.x = direction.x * pace + knock.x
	velocity.z = direction.z * pace + knock.z
	if not is_on_floor():
		velocity.y -= delta * GRAVITY
	else:
		velocity.y = 0
	move_and_slide()
	# In a roll the body faces where it rolls; otherwise it keeps its eyes on the target.
	var look := direction
	if roll_left <= 0.0 and (sees or direction == Vector3.ZERO):
		look = Vector3(to.x, 0, to.z).normalized()
	if look.length() > 0.1:
		if role.get("shield", false):
			# Behind his shield he comes round slowly: whoever runs past him has his back.
			var turn_rate := BASTION_TURN if kind == Counters.BASTION else SHIELD_TURN
			model.rotation.y = rotate_toward(model.rotation.y, atan2(-look.x, -look.z), turn_rate * delta)
		else:
			var turn := angle_difference(model.rotation.y, atan2(-look.x, -look.z)) * minf(1.0, delta * 9.0)
			if roll_left <= 0.0 and not role.get("operator", false):
				turn = clampf(turn, -RANK_TURN * delta, RANK_TURN * delta)
			model.rotation.y += turn
	if kind == Counters.BASTION:
		if sees and distance < 1.65 and absf(to.y) < 2.1 and shot_wait <= 0.0 and held_left <= 0.0 and facing().dot(Vector3(to.x,0,to.z).normalized()) > 0.65:
			shot_wait = 1.8
			cue("bash")
			prey.receive_damage(float(spec.damage) * float(game.rules.harm), global_position)
		return
	body.soldier.pitch = lerpf(body.soldier.pitch, clampf(atan2(to.y, maxf(distance, 0.5)), -0.7, 0.7) if sees else 0.0, minf(1.0, delta * 8.0))
	# Down on one knee while the weapon is empty, while it hides, and to steady a long shot.
	var kneels: bool = roll_left <= 0.0 and pace < 0.5 and (reload_left > 0.0 or retreating > 0.0 or (str(spec.role) == "marksman" and sees))
	if kneels != low:
		low = kneels
		cue("crouch", [low])
	# --- the weapon
	var ready: bool = held_left <= 0.0 and roll_left <= 0.0 and retreating <= 0.0
	body.aiming = sees and reload_left <= 0.0 and roll_left <= 0.0
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			ammo = int(role.magazine)
	elif ammo <= 0:
		reload_left = float(role.reload)
		rounds_left = 0
		cue("reload", [reload_left])
		if randf() < 0.8:
			say("cover")
	elif sees and ready and distance < shot_reach() and seen_for > REACTION / _tactics() and (role.get("operator", false) or facing().angle_to(Vector3(to.x, 0, to.z)) < SHOOT_ARC):
		if rounds_left <= 0 and pause_wait <= 0.0:
			rounds_left = mini(ammo, randi_range(int(role.burst[0]), int(role.burst[1])))
			shot_wait = 0.0
			cue("volley", [rounds_left, float(role.interval), str(role.sound)])
			# The machine gunner calls his long bursts; the others only now and then.
			if suppress_wait <= 0.0 and not role.get("operator", false) and (str(spec.role) == "heavy" or randf() < 0.1):
				suppress_wait = randf_range(12.0, 20.0)
				say("suppress")
		if rounds_left > 0 and shot_wait <= 0.0:
			_fire(target, pace > 0.5)
		throw_grenade(target, distance)
	else:
		rounds_left = 0

## What a soldier calls out between the orders: a taunt now and then while he has the
## target in his sights, and "lost them" when a target he watched for a while stays out of
## sight. (The operators speak over the radio instead, see Operator.) The unit takes turns
## in Game.bark, so a squad never talks over itself.
func _chatter(delta: float, sees: bool) -> void:
	jeer_wait -= delta
	lost_wait -= delta
	ouch_wait -= delta
	suppress_wait -= delta
	if role.get("operator", false) or retreating > 0.0:
		return
	if sees:
		hidden_for = 0.0
		sight_held = seen_for
		if seen_for > 4.0 and jeer_wait <= 0.0:
			jeer_wait = randf_range(16.0, 30.0)
			if randf() < 0.6:
				say("taunt")
		return
	hidden_for += delta
	if sight_held > 1.5 and hidden_for > 3.0 and lost_wait <= 0.0:
		sight_held = 0.0
		lost_wait = randf_range(18.0, 28.0)
		say("lost")

## One of the plain soldiers (see RANK_PACE).
func rank() -> bool:
	return not role.get("operator", false) and not role.get("steady", false) and not role.get("shield", false)

## How much faster than usual he runs right now (see Operator).
func haste() -> float:
	return 1.0

## The steps of somebody very heavy are heard, and felt close by (spec.tread: how far
## apart they are).
var tread_at := Vector3.INF

func _tread() -> void:
	if tread_at == Vector3.INF:
		tread_at = global_position
	if tread_at.distance_to(global_position) < float(spec.tread):
		return
	tread_at = global_position
	game.sounds.play_at("thud", global_position, 1.0, randf_range(0.5, 0.58))
	game.player.shake_from(global_position, 0.12, 9.0)

func shot_reach() -> float:
	return minf(48.0, float(role.range[1]) + (3.0 if int(role.pellets) > 1 else 4.0))

func _fire(target: Vector3, moving: bool) -> void:
	if global_position.distance_to(target) > shot_reach():
		return
	rounds_left -= 1
	ammo -= 1
	shot_wait = float(role.interval)
	if rounds_left <= 0:
		pause_wait = randf_range(role.pause[0], role.pause[1]) * (0.75 if boosted else 1.0) / _tactics()
	var muzzle := body.muzzle_position()
	var aim := target + Vector3(0, _prey_height(), 0)
	var spread: float = float(role.spread) * (1.5 if moving else 1.0) * (1.6 if rattled > 0.0 else 1.0) * (0.75 if boosted else 1.0) / _tactics()
	# Somebody on the run is hard to hit.
	if prey is CharacterBody3D and (prey as CharacterBody3D).get_real_velocity().length() > 3.0:
		spread *= 1.6
	var harm: float = float(role.damage) * float(game.rules.harm)
	harm *= lerpf(1.0, FAR_HARM, clampf((global_position.distance_to(target) / shot_reach() - FULL_HARM) / (1.0 - FULL_HARM), 0.0, 1.0))
	for pellet in range(int(role.pellets)):
		var line := ((aim - muzzle).normalized() + Vector3(randf_range(-spread, spread), randf_range(-spread, spread) * 0.7, randf_range(-spread, spread))).normalized()
		var endpoint := muzzle + line * shot_reach()
		var query := PhysicsRayQueryParameters3D.create(muzzle, endpoint, 1 | 2, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			endpoint = hit.position
			var struck: Object = hit.collider
			# (Of the infected only the one he means to hit: the others soak up nothing, as ever.)
			if struck.has_method("receive_damage") and struck.has_method("is_targetable") and (not struck is Infected or struck == quarry):
				struck.receive_damage(harm, global_position, "bullet")
			elif pellet == 0 and randf() < 0.3:
				game.fx.dust(endpoint, hit.normal)
		if pellet < 3:
			game.fx.tracer(muzzle, endpoint)
	# A device has no body to hit; shots at it land by chance.
	if prey is MissionDirector.Target and randf() < 0.5:
		prey.receive_damage(harm, global_position)

## Lobs a grenade at a target that sits still. `force` skips the dice and the waiting.
func throw_grenade(target: Vector3, distance: float, force: bool = false) -> void:
	if grenades <= 0 or dead:
		return
	if not force:
		if grenade_wait > 0.0 or distance < 9.0 or distance > 24.0:
			return
		if prey is CharacterBody3D and (prey as CharacterBody3D).get_real_velocity().length() > 2.0:
			grenade_wait = 1.0
			return
		for ally in _squad():
			if ally.global_position.distance_to(target) < 7.0:
				grenade_wait = 2.0
				return
		if randf() > 0.5 * _tactics():
			grenade_wait = 3.0
			return
	grenades -= 1
	grenade_wait = randf_range(9.0, 14.0)
	pause_wait = 1.2
	rounds_left = 0
	cue("grenade", [target, bool(role.get("gas", false))])
	say("gas" if role.get("gas", false) else "frag")
	# The arm needs a moment before the grenade leaves the hand.
	get_tree().create_timer(0.45, false).timeout.connect(_release.bind(target, distance))

func _release(target: Vector3, distance: float) -> void:
	if dead or not is_inside_tree():
		return
	var bomb := Throwable.new()
	bomb.game = game
	bomb.kind = "gas" if role.get("gas", false) else "grenade"
	bomb.hostile = true
	bomb.havoc_frag = kind == "havoc"
	game.ordnance.add_child(bomb)
	var from := global_position + Vector3(0, 1.6, 0) + facing() * 0.4
	bomb.global_position = from
	# A lob that comes down on the target after `flight` seconds.
	var flight := 1.0 + distance / 22.0
	bomb.linear_velocity = Vector3((target.x - from.x) / flight, (target.y + 0.3 - from.y) / flight + 4.9 * flight, (target.z - from.z) / flight)
	bomb.fuse = flight + (0.95 if bomb.havoc_frag else 0.7)

func _near_commander() -> bool:
	for ally in _squad():
		if ally != self and str(ally.spec.role) == "commander" and ally.global_position.distance_to(global_position) < COMMAND_RANGE:
			return true
	return false

func _find_patient() -> void:
	var before := patient
	patient = null
	var best := MEDIC_RANGE
	for ally in _squad():
		if ally != self and ally.health < ally.max_health * 0.6 and not ally is Operator:
			var gap: float = ally.global_position.distance_to(global_position)
			if gap < best:
				best = gap
				patient = ally
	if patient != null and patient != before:
		say("medic")

## How far from its target it wants to stand: the nearest and the farthest.
func _reach() -> Vector2:
	return Vector2(float(role.range[0]), float(role.range[1]))

## Picks where to stand: at the role's distance from the target, with a line of fire, next
## to something solid if possible, away from the rest of the squad. Flankers work their
## way round; the wounded look for a place the target cannot see.
func _choose_post(target: Vector3) -> void:
	if kind == Counters.BASTION:
		post = target
		post_left = 0.28
		return
	post_left = randf_range(4.0, 8.0) / _tactics()
	var cabin: CabinMap = game.cabin
	var away := global_position - target
	var base := atan2(away.x, away.z)
	var squad := _squad()
	var best := Vector3.INF
	var best_score := -INF
	var reach := _reach()
	for attempt in range(16):
		var angle := base + randf_range(-0.9, 0.9)
		var gap := randf_range(reach.x, reach.y)
		if retreating > 0.0:
			gap = randf_range(26.0, 36.0)
		elif flanker:
			angle = base + flank_side * randf_range(1.0, 2.1)
		var place := target + Vector3(sin(angle), 0, cos(angle)) * gap
		var level := cabin.level_of(Vector3(place.x, target.y, place.z))
		var grid: AStarGrid2D = cabin.navigation[level]
		var cell := Vector2i(roundi(place.x / CabinMap.CELL), roundi(place.z / CabinMap.CELL))
		if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell) or cabin.is_toxic(place):
			continue
		place = Vector3(cell.x * CabinMap.CELL, game.floor_height(level), cell.y * CabinMap.CELL)
		var query := PhysicsRayQueryParameters3D.create(place + Vector3(0, 1.55, 0), target + Vector3(0, 1.1, 0), 1)
		var sees := get_world_3d().direct_space_state.intersect_ray(query).is_empty()
		var score := -0.1 * place.distance_to(global_position) + randf() * 0.5
		score += (-5.0 if sees else 3.0) if retreating > 0.0 else (4.0 if sees else 0.0)
		# Something solid next to it is worth having.
		var walls := 0
		for offset in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if grid.is_in_boundsv(cell + offset) and grid.is_point_solid(cell + offset):
				walls += 1
		score += minf(walls, 2) * 0.8
		for ally in squad:
			if ally != self and ally.post != Vector3.INF and ally.post.distance_to(place) < 2.5:
				score -= 3.0
		if score > best_score:
			best_score = score
			best = place
	post = best if best != Vector3.INF else target
	if flanker and retreating <= 0.0 and randf() < 0.3:
		say("flank")

## A co-op guest's copy: moved by the host's reports.
func _mirror(delta: float) -> void:
	global_position = global_position.lerp(net_position, minf(1.0, delta * 12.0))
	model.rotation.y = lerp_angle(model.rotation.y, net_yaw, minf(1.0, delta * 10.0))
	body.aiming = true
	model.animate(delta, 0.0)
	head_box.global_position = model.head_position()
