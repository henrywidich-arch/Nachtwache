class_name Counters
extends RefCounted
## (v1.00, Henry) What Helix sends against the way the survivors fight. Who burns a lot gets
## fire soldiers (cru_fire), who sits in the cellar for long gets a Juggernaut. Only the host
## counts; a guest's fire reaches it through NetLink._burn.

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
## In the second mission: how often a plain soldier is a fire soldier instead once enough
## has burnt, and how often a plain infected is.
const HIVE_SOLDIER := 0.5
const HIVE_PLAIN := 0.06

var game: Node3D
var heat := 0.0
var camped := 0.0
## The fire soldier that comes in the middle of the round in which it got hot.
var sent := false

func clear() -> void:
	heat = 0.0
	camped = 0.0
	sent = false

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

func _below() -> bool:
	for survivor: Node3D in [game.player, game.net.remote]:
		if is_instance_valid(survivor) and not survivor.down and game.cabin.level_of(survivor.global_position) == 2:
			return true
	return false
