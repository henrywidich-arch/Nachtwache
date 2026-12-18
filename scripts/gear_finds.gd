class_name GearFinds
extends Node
## (v1.00, Henry) What can be found beside weapons and grenades, on the farm and in the
## second mission; all of it are pickups (Game.drop_pickup), so both players of a co-op
## match see the same things lying there:
##   vest          a ballistic vest: fills up part of the armour (VEST, at most to `top`)
##   gear:<id>     a piece of gear (Rewards.GEAR): worn at once, and for 7 days in the locker
##   supply        a crate that stands somewhere for a while, beeps, and is gone again;
##                 opened with [E] (RICHES: what is in it)
##   boards        loose boards, to nail doorways shut with (FarmBoards)
##   intel         a data capsule: only whoever plays Ghost has them, on his machine alone
## A "+" behind the kind ("vest+", "gear+:helm") means laid out, not dropped: it stays.

const VEST := 35.0
## Seconds things lie there.
const LIFE := {"vest": 45.0, "gear": 90.0, "supply": 80.0}
const GEAR_DAYS := 7
const MODELS := {
	"vest": "res://assets/finds/vest.glb", "supply": "res://assets/finds/gear_crate.glb", "intel": "res://assets/finds/intel.glb",
	"stiefel": "res://assets/finds/boots.glb", "handschuhe": "res://assets/finds/gloves.glb", "helm": "res://assets/finds/helmet.glb",
	"tragegurt": "res://assets/finds/harness.glb", "rucksack": "res://assets/finds/backpack.glb", "gasmaske": "res://assets/finds/gasmask.glb"
}
const TINTS := {"vest": Color("8fd08a"), "supply": Color("ffa640"), "intel": Color("62b8ff"), "gear": Color("ffd36b")}
## How often the dead leave them (before the level's and the character's share).
const DROP_VEST := 0.02
const DROP_GEAR := 0.0016
## What a supply crate gives.
const RICHES := {"gear": 42, "tokens": 20, "armour": 22, "marks": 16}
## Seconds until the first crate of a night, until the next after one that was missed, and
## after one that was opened.
const FIRST := Vector2(70, 130)
const MISSED := Vector2(60, 120)
const OPENED := Vector2(180, 300)
const REACH := 2.3
const REVEAL := 38.0
## Ids of what lies only on this machine (Ghost's capsules): far from those the host deals.
const OWN_IDS := 5000000

var game: Node3D
## Places of the second mission not yet put down: [place, kind], and Ghost's own.
var hidden: Array = []
var own_hidden: Array = []
var own_id := OWN_IDS
var supply_left := 0.0
var beep_left := 0.0
var dice := RandomNumberGenerator.new()

# ---------------------------------------------------------------- kinds

static func base_of(kind: String) -> String:
	return kind.get_slice(":", 0).trim_suffix("+")

static func gear_of(kind: String) -> String:
	return kind.get_slice(":", 1) if ":" in kind else ""

static func mine(kind: String) -> bool:
	return base_of(kind) in ["vest", "gear", "supply", "intel", "boards"]

static func life_of(kind: String) -> float:
	return INF if kind.get_slice(":", 0).ends_with("+") else float(LIFE.get(base_of(kind), INF))

static func word_of(kind: String) -> String:
	match base_of(kind):
		"vest":
			return "SCHUTZWESTE"
		"supply":
			return "NACHSCHUBKISTE"
		"intel":
			return "DATENKAPSEL"
		"boards":
			return "BRETTER"
		"gear":
			return str(Rewards.GEAR.get(gear_of(kind), {}).get("label", "AUSRÜSTUNG"))
	return ""

## The thing as it lies there: its model, a little light in its colour, a soft ring on the ground.
static func build(kind: String) -> Node3D:
	if base_of(kind) == "boards":
		return FarmBoards.pile()
	var root := Node3D.new()
	var base := base_of(kind)
	var what := gear_of(kind) if base == "gear" else base
	var path := str(MODELS.get(what, ""))
	if path == "":
		# (The medpack and whatever has no model: the bag of the dressings.)
		return preload("res://scripts/pickup_view.gd").build("health")
	var model := (load(path) as PackedScene).instantiate() as Node3D
	model.name = "Model"
	root.add_child(model)
	if what == "vest":
		# It lies on its back, a little propped up.
		model.rotation.x = -1.15
		model.position = Vector3(0, 0.12, 0.2)
	var tint: Color = TINTS[base]
	var light := OmniLight3D.new()
	light.name = "PickupGlow"
	light.light_color = tint
	light.light_energy = 0.9 if base == "supply" else 0.5
	light.omni_range = 3.2 if base == "supply" else 1.7
	light.omni_attenuation = 1.6
	light.position = Vector3(0, 1.1 if base == "supply" else 0.75, 0.35)
	root.add_child(light)
	root.add_child(preload("res://scripts/pickup_view.gd").halo(tint, Vector2(1.9, 1.5) if base == "supply" else Vector2(1.0, 0.85)))
	return root


# ---------------------------------------------------------------- where they come from

func clear() -> void:
	hidden.clear()
	own_hidden.clear()
	supply_left = 0.0
	own_id = OWN_IDS

func _open_ground() -> bool:
	return not game.sandbox.on and not game.check_mode and (game.hive.on or game.cabin == game.farm)

func night_begins() -> void:
	clear()
	dice.randomize()
	supply_left = dice.randf_range(FIRST.x, FIRST.y)
	if not _open_ground() or not game.hive.on or not (game.cabin is HiveMap):
		return
	var places := _hive_places(12)
	if not game.net.joined:
		for i in range(4):
			if not places.is_empty():
				hidden.append([places.pop_back(), "vest+"])
		for chance: float in [0.6, 0.25]:
			if not places.is_empty() and dice.randf() < chance:
				hidden.append([places.pop_back(), "gear+:" + pick_gear()])
	if game.kit.value("intel") > 0.0:
		for i in range(4):
			if not places.is_empty():
				own_hidden.append([places.pop_back(), "intel"])

## Free places in rooms of the facility, at random.
func _hive_places(count: int) -> Array:
	var map: HiveMap = game.cabin
	var rooms: Array = map.rooms.filter(func(room: Dictionary) -> bool:
		var size: Vector2 = (room.outer as Rect2).size
		return not bool(room.outdoor) and bool(room.get("nav", true)) and int(room.level) == map.deep and size.x >= 4.5 and size.y >= 4.5)
	rooms.shuffle()
	var out: Array = []
	for room: Dictionary in rooms:
		if out.size() >= count:
			break
		var inner: Rect2 = room.inner
		var at := inner.position + inner.size * Vector2(dice.randf_range(0.2, 0.8), dice.randf_range(0.2, 0.8))
		var spot := GrenadeFinds._free_spot(map, int(room.level), at, 8)
		if spot != Vector3.INF:
			out.append(spot)
	return out

func pick_gear() -> String:
	return str(Rewards.GEAR.keys()[dice.randi() % Rewards.GEAR.size()])

## A round of the farm begins: a vest every other round, seldom a piece of gear.
func round_begins(number: int) -> void:
	if not _open_ground() or game.hive.on:
		return
	var taken: Array = []
	if not game.net.joined and number >= 2:
		if dice.randf() < 0.55 and _lying("vest+") < 2:
			_lay(taken, "vest+")
		if dice.randf() < 0.12:
			_lay(taken, "gear+:" + pick_gear())
	if game.kit.value("intel") > 0.0 and dice.randf() < 0.7 and _lying("intel") < 2:
		_lay(taken, "intel")

func _lay(taken: Array, kind: String) -> void:
	var spot: Vector3 = game.mission._spot(taken, 14.0, 1)
	taken.append(spot)
	_put(spot, kind)

func _put(spot: Vector3, kind: String) -> void:
	if base_of(kind) == "intel":
		own_id += 1
		game.drop_pickup(spot, kind, own_id)
	else:
		game.drop_pickup(spot, kind)

func _lying(kind: String) -> int:
	return game.pickups.get_children().filter(func(crate: Node) -> bool: return str(crate.get_meta("kind", "")) == kind and not crate.is_queued_for_deletion()).size()

## Somebody has died (on the host): now and then he leaves something.
func fallen(enemy: Infected) -> void:
	if game.check_mode or game.sandbox.on:
		return
	var share: float = float(game.rules.drops) * (1.0 + game.kit.luck()) * (1.6 if enemy.spec.get("human", false) else 1.0)
	var roll := dice.randf()
	if roll < DROP_GEAR * share:
		game.drop_pickup(enemy.global_position, "gear:" + pick_gear())
	elif roll < (DROP_GEAR + DROP_VEST) * share:
		game.drop_pickup(enemy.global_position, "vest")

func _process(delta: float) -> void:
	if not game.is_playing():
		return
	_beep(delta)
	for list: Array in [hidden, own_hidden]:
		for i in range(list.size() - 1, -1, -1):
			for body in game.survivors:
				if is_instance_valid(body) and (body as Node3D).global_position.distance_to(list[i][0]) < REVEAL:
					_put(list[i][0], str(list[i][1]))
					list.remove_at(i)
					break
	if game.net.joined or not _open_ground():
		return
	if crate() != null:
		return
	supply_left -= delta
	if supply_left <= 0.0:
		supply_left = dice.randf_range(MISSED.x, MISSED.y)
		var spot := _supply_spot()
		if spot != Vector3.INF:
			game.drop_pickup(spot, "supply")
			game.notice("NACHSCHUBKISTE", "Ganz in der Nähe piept eine Kiste. Sie bleibt nicht lange.", 4.0)
		else:
			# (No room near him that can be reached: again in a moment, from where he is then.)
			supply_left = 5.0

## The supply crate that stands somewhere now (null: none).
func crate() -> Node3D:
	for thing in game.pickups.get_children():
		if str(thing.get_meta("kind", "")) == "supply" and not thing.is_queued_for_deletion():
			return thing
	return null

## Free ground not too near and not too far from the player.
func _supply_spot() -> Vector3:
	var here: Vector3 = game.player.global_position
	if not game.hive.on:
		for attempt in range(8):
			var spot: Vector3 = game.mission._spot([], 14.0, 1)
			var gap := spot.distance_to(here)
			if gap > 12.0 and gap < 60.0:
				return spot
		return Vector3.INF
	var map: HiveMap = game.cabin
	var level: int = map.level_of(here + Vector3(0, 0.3, 0))
	var rooms: Array = map.rooms.filter(func(room: Dictionary) -> bool:
		var outer: Rect2 = room.outer
		return not bool(room.outdoor) and bool(room.get("nav", true)) and int(room.level) == level and outer.size.x >= 4.0 and outer.size.y >= 4.0)
	rooms.shuffle()
	var tries := 0
	for room: Dictionary in rooms:
		var inner: Rect2 = room.inner
		var at := inner.position + inner.size * Vector2(dice.randf_range(0.2, 0.8), dice.randf_range(0.2, 0.8))
		var gap := at.distance_to(Vector2(here.x, here.z))
		if gap < 8.0 or gap > 45.0:
			continue
		tries += 1
		if tries > 6:
			break
		var spot := GrenadeFinds._free_spot(map, level, at, 6)
		# (Not behind a door that is still shut.)
		if spot != Vector3.INF and map.path_between(here, spot).size() >= 2:
			return spot
	return Vector3.INF

## The crate says where it is, faster when its time runs out; its light blinks with it.
func _beep(delta: float) -> void:
	var box := crate()
	if box == null:
		return
	var left := life_of("supply") - float(box.get_meta("age", 0.0))
	var light := box.get_node_or_null("PickupGlow") as OmniLight3D
	beep_left -= delta
	if light != null:
		light.light_energy = move_toward(light.light_energy, 0.5, delta * 4.0)
	if beep_left <= 0.0:
		beep_left = 0.45 if left < 12.0 else 1.7
		if light != null:
			light.light_energy = 2.6
		if not game.sounds.hush:
			game.sounds.play_at("click", box.global_position + Vector3(0, 0.6, 0), 4.0)

# ---------------------------------------------------------------- taking them

## The survivor walks over one. True if he took it.
func take(thing: Node3D) -> bool:
	var kind := str(thing.get_meta("kind"))
	var player: Survivor = game.player
	match base_of(kind):
		"boards":
			return game.boards.take_pile()
		"vest":
			if player.armor >= vest_top() - 0.5:
				return false
			wear_vest()
			return true
		"gear":
			var id := gear_of(kind)
			receive("gear:" + id)
			game.net.send_find("gear:" + id)
			return true
		"intel":
			receive("intel")
			return true
	return false

## Up to where a found vest fills the armour: half of it, or all if he wore better already.
func vest_top() -> float:
	return clampf(maxf(50.0, game.player.armor_top), 50.0, 100.0)

func wear_vest() -> void:
	var player: Survivor = game.player
	var before := player.armor
	player.armor = minf(vest_top(), player.armor + VEST)
	game.hud.kill_feed("SCHUTZWESTE  ·  +%d RÜSTUNG" % roundi(player.armor - before), 0, false)

func _at_hand() -> Node3D:
	var box := crate()
	if box == null or game.player.down:
		return null
	var off: Vector3 = box.global_position - game.player.global_position
	return box if absf(off.y) < 1.5 and Vector2(off.x, off.z).length() < REACH else null

func prompt() -> String:
	return "[E] Nachschubkiste öffnen" if _at_hand() != null else ""

func focused_object() -> Node3D:
	return _at_hand()

func markers() -> Array:
	var box := crate()
	if box == null:
		return []
	var gap: float = box.global_position.distance_to(game.player.global_position)
	if gap < 3.0 or gap > 30.0:
		return []
	return [{"pos": box.global_position + Vector3(0, 0.9, 0), "text": "NACHSCHUB", "side": true}]

## [E] was pressed. True if that was for the crate.
func use() -> bool:
	var box := _at_hand()
	if box == null:
		return false
	var what := draw_riches()
	receive(what)
	game.net.send_find(what)
	game.net.send_pickup_gone(int(box.get_meta("id")))
	box.queue_free()
	opened()
	return true

## (On the host: the next crate takes its time.)
func opened() -> void:
	supply_left = dice.randf_range(OPENED.x, OPENED.y)

func draw_riches() -> String:
	var total := 0
	for key: String in RICHES:
		total += int(RICHES[key])
	var roll := dice.randi() % total
	for key: String in RICHES:
		roll -= int(RICHES[key])
		if roll < 0:
			return "gear:" + pick_gear() if key == "gear" else key
	return "tokens"

## What was found, for the player of this machine (a partner gets the same).
func receive(what: String) -> void:
	var player: Survivor = game.player
	game.sounds.play_sound("buy")
	match base_of(what):
		"gear":
			var id := gear_of(what)
			if not Rewards.GEAR.has(id):
				return
			game.rewards.put_on(player, id)
			if not game.sandbox.on:
				game.rewards.add(id, GEAR_DAYS)
			game.hud.announce(str(Rewards.GEAR[id].label), ("%s  ·  Angelegt." % str(Rewards.SHORT[id])) if game.sandbox.on else "%s  ·  Angelegt – und für %d Tage in deinem Spind." % [str(Rewards.SHORT[id]), GEAR_DAYS], 4.5)
		"tokens":
			var sum := 150 + 10 * mini(20, maxi(1, game.wave))
			game.credits += sum
			game.hud.announce("NACHSCHUBKISTE", "+%d ◈" % sum, 3.0)
		"armour":
			player.armor_top = maxf(player.armor_top, 75.0)
			player.armor = maxf(player.armor, minf(100.0, player.armor + 60.0))
			player.resupply(0.6)
			game.hud.announce("NACHSCHUBKISTE", "+60 Rüstung und Munition für alle Waffen", 3.0)
		"marks":
			_marks(25)
			game.hud.announce("NACHSCHUBKISTE", "+25 Dienstmarken", 3.0)
		"intel":
			var sum := int(round(12.0 * game.kit.value("intel")))
			_marks(sum)
			game.credits += 40
			game.hud.announce("DATENKAPSEL", "+%d Dienstmarken  ·  +40 ◈" % sum, 3.0)

func _marks(sum: int) -> void:
	if not game.sandbox.on:
		game.profile.earn(sum)
		game.marks_found += sum
