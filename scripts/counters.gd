class_name Counters
extends RefCounted
## (v1.00, Henry) What Helix sends against the way the survivors fight. Who burns a lot gets
## fire soldiers (cru_fire), who sits in the cellar for long gets a Juggernaut. Only the host
## counts; a guest's fire reaches it through NetLink._burn.

const BASTION := "cru_bastion"
const BLAST_STEP := 6
const BASTION_LIMIT := 2
var blast_kills := 0
var bastions := 0

const FIRE := "cru_fire"
const HEAVY := "juggernaut"
## Harm done with the flamethrower (it does about 150 a second to one enemy): so much brings
## the first fire soldier, so much more each further one, FIRE_MOST at most in a round. What
## has been burnt is half forgotten with every round.
const HEAT_FIRST := 2200.0
const HEAT_EACH := 2000.0
const FIRE_MOST := 4
const HEAT_KEPT := 0.5
## Without any of that one comes along now and then, from this round on.
const FIRE_FROM := 4
const FIRE_CHANCE := 0.12
## Seconds in the cellar during a round until the Juggernaut comes (time upstairs counts
## back half as fast), and how long there is peace after one.
## The story sends the survivors down there too, and its task stays open while they camp: so
## that time counts as well - only while a device is really running down there it counts half.
const CAMP_SECONDS := 55.0
const CAMP_BUSY := 0.5
const CAMP_PEACE := 150.0
## (v1.02, Henry) The Juggernaut never comes alone: so many soldiers with him, and as long as
## he lives the next one follows so many seconds after one has fallen. More for a bigger squad.
const ESCORT := 3
const ESCORT_GUNS := 0.5
const ESCORT_EVERY := 8.0
const ESCORT_KINDS := ["cru_assault", "cru_shotgunner", "cru_medic", "cru_assault", "cru_marksman", "cru_elite"]
## In the second mission: how often a plain soldier is a fire soldier instead once enough
## has burnt, and how often a plain infected is.
const HIVE_SOLDIER := 0.5
const HIVE_PLAIN := 0.06

var game: Node3D
var heat := 0.0
var camped := 0.0
## The fire soldier that comes in the middle of the round in which it got hot.
var sent := false
## Who came with the Juggernaut, how long until the next, and whose turn it is.
var escort: Array = []
var escort_wait := 0.0
var escort_next := 0
var escorted := 0
## The checks of single enemies want him alone.
var escorts_on := true

func blast_kill() -> void:
	if game.check_mode or game.sandbox.on or game.net.joined:
		return
	if not game.hive.on and (not game.farm_events.on_farm() or game.phase != "wave"):
		return
	blast_kills = mini(blast_kills + 1, BLAST_STEP * BASTION_LIMIT)
	if not game.hive.on and blast_kills >= BLAST_STEP and bastions < BASTION_LIMIT:
		game.spawn_queue.push_front(BASTION)
		blast_kills -= BLAST_STEP
		bastions += 1

func clear() -> void:
	blast_kills = 0
	bastions = 0
	heat = 0.0
	camped = 0.0
	sent = false
	escort.clear()
	escort_wait = 0.0
	escort_next = 0
	escorted = 0

func burnt(damage: float) -> void:
	heat = minf(heat + damage, HEAT_FIRST + HEAT_EACH * FIRE_MOST)
	if sent or game.phase != "wave" or game.check_mode or game.hive.on or game.sandbox.on or heat < HEAT_FIRST:
		return
	sent = true
	game.spawn_queue.push_front(FIRE)

## How many fire soldiers the fire so far has earned.
func fire_soldiers() -> int:
	return 0 if heat < HEAT_FIRST else mini(FIRE_MOST, 1 + int((heat - HEAT_FIRST) / HEAT_EACH))

## Who comes on top with the round that begins.
func for_round(number: int) -> Array:
	var out: Array = []
	bastions = 0
	if not game.sandbox.on and game.farm_events.on_farm():
		blast_kills = floori(blast_kills * 0.5)
		if blast_kills >= BLAST_STEP:
			out.append(BASTION)
			bastions += 1
			blast_kills -= BLAST_STEP
	var many := fire_soldiers()
	if many == 0 and not game.check_mode and number >= FIRE_FROM and randf() < FIRE_CHANCE:
		many = 1
	for i in range(many):
		out.append(FIRE)
	sent = many > 0
	heat *= HEAT_KEPT
	return out

## Who comes in place of `kind` in the second mission.
func in_hive(kind: String) -> String:
	if blast_kills >= BLAST_STEP and kind in ["cru_assault", "cru_shotgunner", "cru_elite", "mauler"]:
		blast_kills -= BLAST_STEP
		return BASTION
	if game.check_mode or heat < HEAT_FIRST:
		return kind
	if kind in ["cru_assault", "cru_shotgunner", "cru_elite"]:
		return FIRE if randf() < HIVE_SOLDIER else kind
	return FIRE if kind == "mauler" and randf() < HIVE_PLAIN else kind

## Every frame of a round on the farm: how long they have been down there.
func tick(delta: float) -> void:
	if game.hive.on or game.sandbox.on or game.phase != "wave" or game.check_mode:
		return
	if not _below():
		camped = maxf(0.0, camped - delta * 0.5) if camped > 0.0 else minf(0.0, camped + delta)
		return
	var busy := false
	for task in game.mission.tasks:
		if str(task.state) == "active" and str(task.kind) == "rescue" and not (task.items as Array).is_empty() and str(task.items[0].state) == "running":
			busy = true
	camped += delta * (CAMP_BUSY if busy else 1.0)
	if camped < CAMP_SECONDS:
		return
	camped = -CAMP_PEACE
	game.spawn_enemy(HEAVY)

## Every frame, in the test room as well: the soldiers round a Juggernaut.
func support(delta: float) -> void:
	if not escorts_on or game.check_mode or game.sandbox.frozen or game.net.joined:
		return
	var lead: Infected = null
	for node in game.get_tree().get_nodes_in_group("infected"):
		if (node as Infected).kind == HEAVY and not (node as Infected).dead and (node as Infected).game == game:
			lead = node
			break
	if lead == null:
		escorted = 0
		return
	var most := ESCORT + int(ceilf(game.extra_guns() * ESCORT_GUNS))
	if escorted != lead.get_instance_id():
		# He has just come: they come with him.
		escorted = lead.get_instance_id()
		escort.clear()
		for i in range(most):
			_join(lead.global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / most) * 1.6)
		escort_wait = ESCORT_EVERY
		return
	escort = escort.filter(func(one: Variant) -> bool: return is_instance_valid(one) and not (one as Infected).dead)
	if escort.size() >= most or game.alive_count >= game.ALIVE_LIMIT:
		escort_wait = ESCORT_EVERY
		return
	escort_wait -= delta
	if escort_wait <= 0.0:
		escort_wait = ESCORT_EVERY
		_join(Vector3.INF)

func _join(at: Vector3) -> void:
	var kind: String = ESCORT_KINDS[escort_next % ESCORT_KINDS.size()]
	escort_next += 1
	if at != Vector3.INF:
		# (Not into a wall or a fence: the nearest place one can walk to.)
		if game.cabin.has_method("nearest_cell"):
			var cell: Vector2i = game.cabin.nearest_cell(at)
			at = Vector3(cell.x * CabinMap.CELL, at.y, cell.y * CabinMap.CELL)
		at = game.fx.floor_below(at + Vector3.UP * 0.8)
	escort.append(game.spawn_enemy(kind, "", at))

func _below() -> bool:
	for survivor: Node3D in [game.player, game.net.remote]:
		if is_instance_valid(survivor) and not survivor.down and game.cabin.level_of(survivor.global_position) == 2:
			return true
	return false
