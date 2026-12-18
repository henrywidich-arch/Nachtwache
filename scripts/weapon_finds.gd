class_name WeaponFinds
extends Node
## Who gets which weapon. On the farm the shop sells the regular weapons. A drilled case
## may offer the Adler. On every other map:
##   - STANDARD: sold in the shop, always.
##   - everything else but the special weapons: FOUND. A find is always a choice of one out
##     of three (deal_three), and one of the three suits the class in force (FITS).
##   - the special weapons come with the class (Skills.CLASSES) and are neither sold nor
##     found, on the farm neither.
##
## In the town (Appenweier) a crate stands beside the weapon shop after every second
## round, in the endless night of the simulation hall beside the nearest weapon locker at
## the start and then every ENDLESS_EVERY seconds.
##
## One that was not used yet waits, with its choice, until it is (pending). In the
## second mission the finds lie in the weapon caches (HiveCaches), which offer the same
## way. In a co-op match every player has his own crate and his own choice: nothing of it
## is sent.

const STANDARD := ["rifle", "ak", "p90", "ump", "pistol", "usp", "g18", "deagle"]
## Class -> the found weapons that suit it.
const FITS := {
	"sturm": ["g36", "wirbel", "falke", "kobalt", "mp7", "badger", "hornet", "mg", "mg2"],
	"jaeger": ["m14", "svd", "sniper", "revolver", "badger", "nitro"],
	"grenadier": ["shotgun", "autoshotgun", "mg", "mg2", "nitro", "falke"],
	"sanitaeter": ["mp7", "shotgun", "hornet", "kobalt", "autoshotgun", "g36"]
}
## A crate comes after every one of so many rounds, and what its weapons are worth about
## (Survivor.WEAPONS, price) after the 2nd, the 4th, ... round.
const EVERY := 2
const WORTH := [320, 470, 620, 850]
const REACH := 2.2
const ENDLESS_EVERY := 180.0

var game: Node3D
## The crates still to be opened: each the three weapons it offers.
var pending: Array = []
## How many crates this endless night has had.
var sent := 0
var crate: Node3D
## (For the checks: crates on the farm as well.)
var on_farm := false

static func sells(id: String) -> bool:
	return STANDARD.has(id)

## Whether the shop of the map that is played sells it: on the farm and in the test room
## regular weapons, elsewhere the standard ones. The Adler is for sealed finds only.
func stocks(id: String) -> bool:
	if id == "adler":
		return game.sandbox.on
	return sells(id) or (full_shop() and Survivor.kind_of(id) != "special")

func full_shop() -> bool:
	return game.sandbox.on or (game.cabin == game.farm and not game.hive.on)

## The weapons that are only found, in the order of the shop.
static func found_only() -> Array[String]:
	var out: Array[String] = []
	for id: String in Survivor.ORDER:
		if id != "adler" and not STANDARD.has(id) and Survivor.kind_of(id) != "special":
			out.append(id)
	return out

## Three different weapons to choose from, worth about `worth`, none of them in `owned`
## (as long as there are others). `first`: one that is among them in any case. One of the
## three suits the class.
static func deal_three(rng: RandomNumberGenerator, class_id: String, owned: Array, worth: int, first: String = "") -> Array[String]:
	var out: Array[String] = []
	if first != "":
		out.append(first)
	var fits: Array = FITS.get(class_id, [])
	var suited := out.any(func(id: String) -> bool: return fits.has(id))
	while out.size() < 3:
		var pool: Array = found_only().filter(func(id: String) -> bool: return not out.has(id) and not owned.has(id))
		if pool.is_empty():
			pool = found_only().filter(func(id: String) -> bool: return not out.has(id))
		if not suited:
			var mine := pool.filter(func(id: String) -> bool: return fits.has(id))
			if not mine.is_empty():
				pool = mine
			suited = true
		# One of the four that come nearest to what it should be worth.
		pool.sort_custom(func(a: String, b: String) -> bool:
			var off_a := absi(int(Survivor.WEAPONS[a].price) - worth)
			var off_b := absi(int(Survivor.WEAPONS[b].price) - worth)
			return off_a < off_b if off_a != off_b else a < b)
		out.append(str(pool[rng.randi() % mini(4, pool.size())]))
	# (Not always in the same place of the three.)
	for k in range(2, 0, -1):
		var other := rng.randi_range(0, k)
		var swap := out[k]
		out[k] = out[other]
		out[other] = swap
	return out

# ---------------------------------------------------------------- the crate by the shop

## A night begins.
func clear() -> void:
	police_at = Vector3.INF
	armoury_at = Vector3.INF
	pending.clear()
	sent = 0
	_remove()

## Whether there are crates where this night is played.
var armoury_at := Vector3.INF

# A personal rooftop choice after decoding the patrol radio. A sealed armoury
# has priority and can be collected independently, even if discovered later.
var police_at := Vector3.INF

func patrol(at: Vector3, night_seed: int) -> void:
	if police_at != Vector3.INF:
		return
	police_at = at
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("police-%d" % night_seed)
	pending.insert(0 if armoury_at == Vector3.INF else 1, deal_three(rng, game.skills.chosen, game.player.inventory.keys(), 620))
	_place()

# Personal choice after the squad breaks the seal. Leave normal crate rolls alone.
func armoury(at: Vector3) -> void:
	if armoury_at != Vector3.INF or game.player.inventory.has("adler"):
		return
	armoury_at = at
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var options := deal_three(rng, game.skills.chosen, game.player.inventory.keys(), 950, "adler")
	options.erase("adler")
	options.push_front("adler")
	pending.push_front(options)
	_remove()
	_place()

func _here() -> bool:
	return not game.sandbox.on and (game.hive.endless if game.hive.on else (on_farm or not full_shop()))

## The endless night of the simulation hall has lasted so long.
func endless(seconds: float) -> void:
	if sent <= int(seconds / ENDLESS_EVERY):
		sent += 1
		round_over(sent * EVERY)

## A round is over (on every machine of a match).
func round_over(number: int) -> void:
	if not _here() or number <= 0 or number % EVERY != 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var owned: Array = game.player.inventory.keys()
	for offer: Array in pending:
		owned.append_array(offer)
	pending.append(deal_three(rng, game.skills.chosen, owned, WORTH[clampi(number / EVERY - 1, 0, WORTH.size() - 1)]))
	_place()
	if crate != null:
		game.hud.announce("WAFFENKISTE", "%s steht eine Kiste: Such dir eine von drei Waffen aus." % ("Beim Waffenschrank" if game.hive.on else "Neben dem Waffenshop"), 5.0)

func _remove() -> void:
	if is_instance_valid(crate):
		crate.queue_free()
	crate = null

func _place() -> void:
	if is_instance_valid(crate):
		return
	crate = null
	var at := armoury_at if armoury_at != Vector3.INF else (police_at if police_at != Vector3.INF else _spot())
	if at == Vector3.INF:
		# (No free ground by the shop: nobody goes without his choice.)
		at = game.player.global_position
	# (What lies in it to be seen is the longest of the three.)
	var shown: Array = (pending[0] as Array).filter(func(id: String) -> bool: return Survivor.kind_of(id) != "secondary")
	crate = build_view(str(pending[0][0] if shown.is_empty() else shown[0]))
	game.cabin.add_child(crate)
	crate.global_position = at
	var shop := _shop()
	crate.rotation.y = 0.0 if armoury_at != Vector3.INF or police_at != Vector3.INF else atan2(shop.x - at.x, shop.z - at.z) + PI / 2

## The weapon shop; in the simulation hall the locker that is nearest.
func _shop() -> Vector3:
	var best: Vector3 = game.shop_position()
	if game.hive.on:
		var gap := INF
		for station: Dictionary in game.cabin.stations:
			var off: float = (station.pos as Vector3).distance_to(game.player.global_position)
			if str(station.kind) == "shop" and off < gap:
				gap = off
				best = (station.pos as Vector3) + Vector3(0, 1.6, 0)
	return best

## Free ground in front of the shop, out of the way of its counter.
func _spot() -> Vector3:
	var from := _shop()
	if from == Vector3.ZERO:
		return Vector3.INF
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var body := BoxShape3D.new()
	body.size = Vector3(1.3, 0.9, 1.3)
	for ring: float in [2.7, 3.3, 2.3, 4.0, 4.8]:
		for step in range(16):
			var side := Vector3(sin(step * TAU / 16.0), 0, cos(step * TAU / 16.0))
			var at := from + side * ring
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at, 1)).is_empty():
				continue
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 2.2, 1))
			if ground.is_empty() or (ground.normal as Vector3).y < 0.95:
				continue
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = body
			query.collision_mask = 1 | 16
			query.transform = Transform3D(Basis.IDENTITY, (ground.position as Vector3) + Vector3(0, 0.52, 0))
			if space.intersect_shape(query, 1).is_empty():
				return ground.position
	return Vector3.INF

func _at_hand() -> bool:
	if not is_instance_valid(crate) or pending.is_empty() or (armoury_at == Vector3.INF and police_at == Vector3.INF and not _here()):
		return false
	var off: Vector3 = crate.global_position - game.player.global_position
	if absf(off.y) > 1.5 or Vector2(off.x, off.z).length() > REACH:
		return false
	# Beside a station (the shop's counter is near) [E] is the crate's if he looks at it.
	return game.closest_station().is_empty() or preload("res://scripts/interaction_focus.gd").aimed(game, crate)

func prompt() -> String:
	return "[E] Waffenkiste  ·  eine von drei Waffen wählen" if _at_hand() else ""

func focused_object() -> Node3D:
	return crate if _at_hand() else null

func markers() -> Array:
	# (Close by its own sign says it.)
	if not is_instance_valid(crate) or pending.is_empty() or (armoury_at == Vector3.INF and game.phase != "preparing" and not game.hive.on) or crate.global_position.distance_to(game.player.global_position) < 4.0:
		return []
	return [{"pos": crate.global_position + Vector3(0, 1.0, 0), "text": "WAFFENKISTE", "side": true}]

## [E] was pressed. True if that was for the crate.
func use() -> bool:
	if not _at_hand():
		return false
	game.open_pick({"title": "WAFFENKISTE", "offers": pending[0], "rares": {}, "stays": false, "take": _take})
	return true

func _take(id: String) -> void:
	if pending.is_empty() or not (pending[0] as Array).has(id):
		return
	if armoury_at != Vector3.INF:
		armoury_at = Vector3.INF
	else:
		police_at = Vector3.INF
	pending.pop_front()
	var player: Survivor = game.player
	var old := player.to_replace(id)
	var worth: int = 0 if old == "" else game.trade_in(old)
	player.unlock(id)
	if old != "":
		game.credits += worth
		player.drop_weapon(old)
	game.sounds.play_sound("pickup")
	game.hud.loadout()
	game.hud.announce(str(Survivor.WEAPONS[id].label), "Gehört dir für diese Nacht." if old == "" else "%s geht dafür, du bekommst %d ◈." % [Survivor.WEAPONS[old].label, worth], 4.0)
	_remove()
	if not pending.is_empty():
		_place()

## An open crate of olive steel with a weapon lying in it, and a soft light over it.
static func build_view(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "WeaponCrate"
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.62
	paint.metallic = 0.25
	var olive := Color("4a5136")
	var edge := Color("30352a")
	var foam := Color("17191a")
	var pieces := MeshBatch.new()
	pieces.box(paint, Vector3(0, 0.03, 0), Vector3(1.24, 0.06, 0.52), edge)
	for side: float in [-1.0, 1.0]:
		pieces.box(paint, Vector3(0, 0.19, side * 0.25), Vector3(1.24, 0.3, 0.03), olive)
		pieces.box(paint, Vector3(side * 0.605, 0.19, 0), Vector3(0.03, 0.3, 0.5), olive)
		pieces.box(paint, Vector3(side * 0.4, 0.19, 0.27), Vector3(0.05, 0.32, 0.02), edge)
		pieces.box(paint, Vector3(side * 0.64, 0.2, 0), Vector3(0.04, 0.04, 0.2), edge)
	pieces.box(paint, Vector3(0, 0.22, 0), Vector3(1.18, 0.02, 0.47), foam)
	# The lid, thrown back.
	pieces.box(paint, Vector3(0, 0.53, -0.3), Vector3(1.24, 0.5, 0.04), olive)
	pieces.box(paint, Vector3(0, 0.53, -0.275), Vector3(1.14, 0.42, 0.02), foam)
	for side: float in [-1.0, 1.0]:
		pieces.box(paint, Vector3(side * 0.4, 0.53, -0.325), Vector3(0.05, 0.52, 0.02), edge)
	pieces.commit(root, "Crate", false)
	if Survivor.WEAPONS.has(id):
		var model := WeaponView.display(id)
		var size: Vector3 = model.get_meta("size", Vector3(0.1, 0.2, 0.8))
		var fit := minf(1.0, 1.08 / maxf(0.1, size.z))
		model.transform = Transform3D((Basis(Vector3.UP, PI / 2) * Basis(Vector3.BACK, PI / 2)).scaled(Vector3.ONE * fit), Vector3(0, 0.24 + size.x * fit * 0.5, 0))
		root.add_child(model)
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.text = "WAFFENKISTE"
	tag.font_size = 26
	tag.pixel_size = 0.0034
	tag.outline_size = 8
	tag.outline_modulate = Color(0, 0, 0, 0.85)
	tag.modulate = Color("ffc34d")
	tag.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	tag.position = Vector3(0, 0.95, 0)
	tag.visibility_range_end = 24.0
	root.add_child(tag)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffd9a0")
	glow.light_energy = 0.16
	glow.omni_range = 2.4
	glow.position = Vector3(0, 0.95, 0.25)
	root.add_child(glow)
	return root
