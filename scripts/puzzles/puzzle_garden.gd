extends AreaPuzzle
## (v0.95, Henry) The garden laboratory: its way out is overgrown and the gate's control is
## grown over too, and so are the weapon locker and the bench of the hall. A flamethrower
## lies somewhere up on the walkways, nearly empty; its fuel is found in canisters about the
## hall. Burn the growth off the control box on the wall and switch it on - its power takes
## a while to come up - then burn the gate free. The locker and the bench can be burnt free
## to use them. The flamethrower is laid down again when the gate is open.
##   step 0  find the flamethrower        step 3  the power comes up
##   step 1  burn the control box free    step 4  burn the gate free
##   step 2  [E] at the control box

## Where the flamethrower may lie: up on the walkways (local).
const FINDS := [Vector3(30.0, 4.2, 2.0), Vector3(15.0, 4.2, 21.5), Vector3(45.8, 4.2, 30.0)]
## Where the canisters of fuel may lie (local, on the floor of the hall); two of them.
const CANS := [Vector3(9.0, 0, 37.0), Vector3(38.5, 0, 31.5), Vector3(8.5, 0, 8.5), Vector3(42.0, 0, 6.0), Vector3(26.0, 0, 39.0)]
## The control box on a wall: local spot and which way its face looks (into the hall).
const BOXES := [[Vector3(47.7, 1.4, 26.0), Vector3(-1, 0, 0)], [Vector3(0.3, 1.4, 14.0), Vector3(1, 0, 0)]]
## Fuel in the flamethrower as it is found, what a canister gives, and the most it holds
## (shots of its stream: 0.06 s each).
const START_FUEL := 20
const CAN_FUEL := 70
const FUEL := 160
## Seconds the gate's power takes to come up once it is switched on.
const POWER_SECONDS := 17.0
## Seconds of flame a growth takes to burn away.
const GROWTH_HP := {"box": 1.6, "gate": 3.2, "station": 1.2}
const GREEN := Color("3d6b22")
const VEIN := Color("9cff4a")

## The canisters of fuel: {at, node, taken}.
var cans: Array = []
## Fuel taken up before the flamethrower was found.
var spare := 0
var power := 0.0
## The stations of the hall (weapon locker, bench) that are grown over.
var overgrown: Array = []
var find_at := Vector3.ZERO
var box_at := Vector3.ZERO
var box_face := Vector3.ZERO
var gate_at := Vector3.ZERO
var gate_in := Vector3.ZERO
var thrower: Node3D
var control: Node3D
var control_lamp: MeshInstance3D
## The growths: name -> {node, hp, at, radius, burning, solid}.
var growths: Dictionary = {}
## What the survivor carried before the flamethrower was lent to him.
var lent := false
var before := ""
var had_own: Dictionary = {}

func detail() -> String:
	return "Der Ausgang ist zugewuchert  ·  einen Flammenwerfer finden und den Weg freibrennen"

func build() -> void:
	var seed_value := absi(hash(str(piece.get("id", ""))))
	var find: Vector3 = FINDS[seed_value % FINDS.size()]
	find_at = floor_at(p(find.x, find.y, find.z))
	var box_pick: Array = BOXES[(seed_value / 3) % BOXES.size()]
	box_at = p((box_pick[0] as Vector3).x, (box_pick[0] as Vector3).y, (box_pick[0] as Vector3).z)
	box_face = box_pick[1]
	gate_at = point("out")
	if gate_at == Vector3.INF:
		gate_at = p(24.0, 0, 0.5)
	var size: Vector2 = piece.get("size", Vector2(48, 44))
	var local := gate_at - o
	if local.z < 0.8:
		gate_in = Vector3(0, 0, 1)
	elif local.z > size.y - 0.8:
		gate_in = Vector3(0, 0, -1)
	elif local.x < 0.8:
		gate_in = Vector3(1, 0, 0)
	else:
		gate_in = Vector3(-1, 0, 0)
	_lay_table()
	_lay_control()
	growths["box"] = _growth(box_at + box_face * 0.25, Vector3(1.5, 1.7, 0.7), box_face, 7, false, GROWTH_HP.box)
	growths["gate"] = _growth(gate_at + gate_in * 0.35 + Vector3(0, 1.7, 0), Vector3(3.6, 3.6, 0.9), gate_in, 16, true, GROWTH_HP.gate)
	# Two canisters of fuel about the hall.
	for k in range(2):
		var spot: Vector3 = CANS[(seed_value / 7 + k * 2) % CANS.size()]
		var at := floor_at(p(spot.x, 0, spot.z))
		cans.append({"at": at, "node": _canister(at), "taken": false})
	# The weapon locker and the bench of the hall, grown over: of no use until burnt free.
	var size_of: Vector2 = piece.get("size", Vector2(48, 44))
	var plan := Rect2(o.x, o.z, size_of.x, size_of.y)
	var cabin_map: CabinMap = game.cabin
	for station: Dictionary in cabin_map.stations:
		var at: Vector3 = station.pos
		if plan.has_point(Vector2(at.x, at.z)) and absf(at.y - o.y) < 2.0:
			station["overgrown"] = true
			overgrown.append(station)
			var key := "station_%d" % overgrown.size()
			var face := Vector3(0, 0, -1) if at.z > o.z + size_of.y * 0.5 else Vector3(0, 0, 1)
			growths[key] = _growth(at + Vector3(0, 1.0, 0) + face * 0.2, Vector3(1.6, 2.0, 0.6), face, 8, false, GROWTH_HP.station)
			growths[key]["station"] = station

## A potting table with the flamethrower on it and a canister of fuel beside it.
func _lay_table() -> void:
	var table := stand(find_at, find_at + Vector3(0, 0, 1), "Flammenwerfer_Tisch")
	box(table, Vector3(0, 0.82, 0), Vector3(1.6, 0.06, 0.8), mat(Color("4a4136"), 0.0, 0.8))
	for x in [-0.72, 0.72]:
		for z in [-0.32, 0.32]:
			box(table, Vector3(x, 0.4, z), Vector3(0.06, 0.8, 0.06), mat(Color("2c2c2c"), 0.0, 0.5, 0.6))
	for k in range(3):
		var pot := cyl(table, Vector3(-0.55 + k * 0.22, 0.93, -0.25), 0.08, 0.16, mat(Color("7a4a2a")))
		ball(pot, Vector3(0, 0.14, 0), 0.11, mat(Color("2f5a1c")), Vector3(1, 0.7, 1))
	thrower = Node3D.new()
	thrower.name = "Flammenwerfer"
	table.add_child(thrower)
	thrower.position = Vector3(0.15, 0.95, 0.05)
	thrower.rotation.y = 0.3
	# Two tanks on a frame, a hose and the lance.
	for x in [-0.09, 0.09]:
		cyl(thrower, Vector3(x, 0.0, -0.05), 0.075, 0.42, mat(Color("8a2a1e"), 0.0, 0.45, 0.4), Vector3(0, 0, PI * 0.5))
	box(thrower, Vector3(0, 0, 0.06), Vector3(0.5, 0.05, 0.05), mat(Color("1d1d1d"), 0.0, 0.4, 0.8))
	cyl(thrower, Vector3(0.05, 0.02, 0.32), 0.028, 0.62, mat(Color("2b2b2b"), 0.0, 0.35, 0.8), Vector3(PI * 0.5, 0, 0))
	cyl(thrower, Vector3(0.05, 0.02, 0.66), 0.04, 0.08, mat(Color("b0a07a"), 0.0, 0.3, 0.9), Vector3(PI * 0.5, 0, 0))
	ball(thrower, Vector3(0.05, 0.02, 0.71), 0.018, mat(Color("4aa8ff"), 6.0))
	lamp(thrower, Vector3(0, 0.4, 0.2), Color("ffb060"), 0.6, 2.6)

## A red canister of fuel standing on the floor.
func _canister(at: Vector3) -> Node3D:
	var can := stand(at, at + Vector3(0, 0, 1), "Brennstoff")
	box(can, Vector3(0, 0.3, 0), Vector3(0.34, 0.6, 0.22), mat(Color("b8241a"), 0.0, 0.5, 0.2))
	cyl(can, Vector3(0.1, 0.64, 0), 0.04, 0.08, mat(Color("222222")))
	box(can, Vector3(-0.04, 0.63, 0), Vector3(0.16, 0.04, 0.04), mat(Color("222222")))
	lamp(can, Vector3(0, 0.8, 0.2), Color("ff6a3a"), 0.4, 2.2)
	return can

## The control box of the gate on a wall: dark until it is switched on.
func _lay_control() -> void:
	control = stand(box_at, box_at + box_face, "Torsteuerung")
	box(control, Vector3(0, 0, 0.0), Vector3(0.7, 0.9, 0.22), mat(Color("3b4248"), 0.0, 0.5, 0.6))
	box(control, Vector3(0, 0.0, 0.115), Vector3(0.58, 0.76, 0.02), mat(Color("2a3034"), 0.0, 0.4, 0.5))
	box(control, Vector3(-0.15, 0.2, 0.13), Vector3(0.12, 0.2, 0.03), mat(Color("c8c8c8")))
	control_lamp = ball(control, Vector3(0.18, 0.25, 0.14), 0.04, own_mat(Color("ff2a1a"), 3.0))
	# Cables up the wall to the ceiling.
	cyl(control, Vector3(0.1, 1.6, -0.05), 0.03, 2.4, mat(Color("1a1a1a")))

## A growth of tendrils and leaves over something, its face to `face`: `size` is how wide,
## tall and thick it is. `blocks`: it stops whoever wants through it (the gate).
func _growth(at: Vector3, size: Vector3, face: Vector3, tendrils: int, blocks: bool, hp: float) -> Dictionary:
	var node := stand(at, at + face, "Bewuchs")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(piece.get("id", ""))) + tendrils
	var skin := own_mat(GREEN, 0.0, 0.85)
	var veins := own_mat(VEIN, 1.6)
	# Tendrils that wind over it from the floor and from its edges, bending as they go, a few
	# with glowing veins; leaves along them.
	for k in range(tendrils):
		var from := Vector3(rng.randf_range(-0.55, 0.55) * size.x, -0.5 * size.y + rng.randf_range(-0.1, 0.25) * size.y, rng.randf_range(-0.3, 0.2) * size.z)
		if k % 3 == 1:
			from.x = (0.55 if rng.randf() < 0.5 else -0.55) * size.x
			from.y = rng.randf_range(-0.4, 0.45) * size.y
		var to := Vector3(rng.randf_range(-0.5, 0.5) * size.x, rng.randf_range(-0.1, 0.55) * size.y, rng.randf_range(0.0, 0.4) * size.z)
		var bow := Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.2, 0.4), rng.randf_range(0.1, 0.5)) * maxf(size.x, size.y) * 0.4
		var thick := rng.randf_range(0.035, 0.075)
		var path := _tendril(node, from, to, bow, thick, skin)
		if k % 3 == 0:
			_tendril(node, from + Vector3(0, 0, 0.03), to + Vector3(0, 0, 0.03), bow, thick * 0.3, veins)
		for point in path.slice(1):
			if rng.randf() < 0.75:
				var leaf := ball(node, point + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.1, 0.1), 0.05), rng.randf_range(0.09, 0.2), skin, Vector3(1.6, 0.18, 0.75))
				leaf.rotation = Vector3(rng.randf_range(-1.2, 1.2), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))
	for k in range(maxi(2, tendrils / 4)):
		ball(node, Vector3(rng.randf_range(-0.4, 0.4) * size.x, rng.randf_range(-0.4, 0.4) * size.y, 0.25 * size.z), rng.randf_range(0.1, 0.18), own_mat(Color("c6ff6a"), 2.6))
	var body: StaticBody3D = null
	if blocks:
		body = solid(node, Vector3.ZERO, Vector3(size.x, size.y, maxf(0.6, size.z)))
	var fire := _fire(node, size)
	return {"node": node, "hp": hp, "full": hp, "at": at, "radius": maxf(size.x, size.y) * 0.5, "solid": body, "fire": fire, "skin": skin, "burnt": false, "burning": 0.0}

## A tendril from `from` to `to`, bowed out by `bow` in its middle: short pieces of tube
## along the curve, thinner towards its tip. Returns the points it passes.
func _tendril(parent: Node3D, from: Vector3, to: Vector3, bow: Vector3, thick: float, skin: Material) -> Array:
	var points: Array = []
	var pieces := 6
	for i in range(pieces + 1):
		var t := float(i) / pieces
		var mid := (from + to) * 0.5 + bow
		points.append(from.lerp(mid, t).lerp(mid.lerp(to, t), t))
	for i in range(pieces):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var long := a.distance_to(b)
		if long < 0.01:
			continue
		var tube := cyl(parent, (a + b) * 0.5, thick * lerpf(1.0, 0.45, float(i) / pieces), long + thick, skin, Vector3.ZERO, 6)
		var up := (b - a) / long
		var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
		tube.basis = Basis(side, up, side.cross(up)).orthonormalized()
	return points

## The flames on a growth while it burns (off until then).
func _fire(parent: Node3D, size: Vector3) -> CPUParticles3D:
	var flames := CPUParticles3D.new()
	flames.amount = 60
	flames.lifetime = 0.8
	flames.emitting = false
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flames.emission_box_extents = Vector3(size.x * 0.45, size.y * 0.45, 0.2)
	flames.direction = Vector3.UP
	flames.spread = 20.0
	flames.gravity = Vector3(0, 2.2, 0)
	flames.initial_velocity_min = 0.3
	flames.initial_velocity_max = 0.9
	flames.scale_amount_min = 0.12
	flames.scale_amount_max = 0.3
	var blob := SphereMesh.new()
	blob.radius = 0.5
	blob.height = 1.0
	blob.radial_segments = 6
	blob.rings = 3
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.55, 0.15, 0.85)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	blob.material = glow
	flames.mesh = blob
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.8, 0.3, 1.0))
	ramp.set_color(1, Color(0.6, 0.1, 0.0, 0.0))
	flames.color_ramp = ramp
	if FireLook.on():
		flames.free()
		flames = FireLook.flames(int(clampf(size.x * size.y * 2.5, 8.0, 26.0)), 0.6)
		flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		flames.emission_box_extents = Vector3(size.x * 0.45, size.y * 0.45, 0.2)
	parent.add_child(flames)
	var light := lamp(flames, Vector3(0, 0, 0.4), Color("ff8a2a"), 0.0, 6.0)
	light.name = "Glut"
	return flames

# ---------------------------------------------------------------- every frame

func tick(delta: float) -> void:
	_burn(delta)
	# A burnt locker or bench can be used again.
	for key: String in growths:
		var growth: Dictionary = growths[key]
		if growth.has("station") and bool(growth.burnt):
			(growth.station as Dictionary).erase("overgrown")
	match step:
		1:
			if bool(growths.box.burnt):
				step = 2
				squad("m2_locked")
		3:
			power = minf(1.0, power + delta / POWER_SECONDS)
			if fmod(clock, 1.5) < delta:
				game.sounds.play_at("beep", box_at, -8.0, 0.6 + power * 0.8)
			if power >= 1.0:
				step = 4
				game.sounds.play_at("bolt", gate_at + Vector3(0, 2.0, 0), 4.0)
				game.hud.announce("STROM DA", "Jetzt das zugewucherte Tor freibrennen.", 3.0)
		4:
			if bool(growths.gate.burnt):
				solved = true
	# (Run dry with growth left and no canister about: one more turns up.)
	if lent and _fuel() < 6 and step in [1, 4] and cans.all(func(can: Dictionary) -> bool: return bool(can.taken)):
		var spot: Vector3 = CANS[int(clock) % CANS.size()]
		var at := floor_at(p(spot.x, 0, spot.z))
		cans.append({"at": at, "node": _canister(at), "taken": false})
		game.hud.announce("KEIN BRENNSTOFF", "Irgendwo im Biotop steht noch ein Kanister.", 3.0)

## Whatever growth stands in the stream of the flamethrower burns down; once it is gone,
## its flames die out and what is left of it is charred.
func _burn(delta: float) -> void:
	var player: Survivor = game.player
	var firing := lent and player.current_weapon == "flamer" and player.flame_left > 0.0
	var eye := player.camera.global_position
	var ahead := -player.camera.global_basis.z
	for key: String in growths:
		var growth: Dictionary = growths[key]
		if bool(growth.burnt):
			continue
		var wanted := (key == "box" and step == 1) or (key == "gate" and step == 4) or growth.has("station")
		var to: Vector3 = (growth.at as Vector3) - eye
		var hit := firing and to.length() < Survivor.FLAME_REACH + float(growth.radius) and to.normalized().dot(ahead) > 0.9 - float(growth.radius) * 0.04
		if hit:
			growth.burning = 0.6
			if wanted:
				growth.hp = float(growth.hp) - delta
		growth.burning = maxf(0.0, float(growth.burning) - delta)
		var fire: CPUParticles3D = growth.fire
		fire.emitting = float(growth.burning) > 0.0 or float(growth.hp) < float(growth.full)
		(fire.get_node("Glut") as OmniLight3D).light_energy = 2.2 if fire.emitting else 0.0
		var share := clampf(float(growth.hp) / float(growth.full), 0.0, 1.0)
		(growth.skin as StandardMaterial3D).albedo_color = GREEN.lerp(Color("1b130c"), 1.0 - share)
		(growth.node as Node3D).scale = Vector3.ONE * lerpf(0.55, 1.0, share)
		if float(growth.hp) <= 0.0:
			growth.burnt = true
			puff((growth.at as Vector3), Color("ff9a3a"), 40, 3.0, 1.2)
			game.sounds.play_at("molotov", growth.at)
			var node: Node3D = growth.node
			var fade := node.create_tween()
			fade.tween_property(node, "scale", Vector3.ONE * 0.05, 1.4)
			fade.tween_callback(node.queue_free)
			if is_instance_valid(growth.solid):
				(growth.solid as Node).queue_free()

# ---------------------------------------------------------------- what is shown and used

func goal() -> Vector3:
	match step:
		0:
			return find_at
		1, 2, 3:
			return box_at - Vector3(0, 1.4, 0) + box_face * 0.6
		4:
			return gate_at + gate_in * 1.5
	return Vector3.INF

func marks() -> Array:
	var out: Array = []
	for can: Dictionary in cans:
		if not bool(can.taken):
			out.append({"pos": can.at, "text": "BRENNSTOFF"})
	if step <= 1:
		out.append({"pos": gate_at + gate_in * 1.5, "text": "TOR"})
	return out

func lines() -> Array[String]:
	var out: Array[String] = []
	match step:
		0:
			out.append("Den Flammenwerfer auf den Stegen finden")
		1:
			out.append("Den Bewuchs an der Torsteuerung abbrennen")
		2:
			out.append("Die Torsteuerung einschalten")
		3:
			out.append("Der Strom fährt hoch  ·  %d %%" % int(power * 100.0))
		4:
			out.append("Das zugewucherte Tor freibrennen")
	var left := cans.filter(func(can: Dictionary) -> bool: return not bool(can.taken)).size()
	if lent:
		out.append("Brennstoff:  %d %%%s" % [int(100.0 * _fuel() / FUEL), "  ·  %d Kanister im Biotop" % left if left > 0 else ""])
	elif spare > 0:
		out.append("Brennstoff gesammelt:  %d %%" % int(100.0 * spare / FUEL))
	if not overgrown.is_empty() and overgrown.any(func(station: Dictionary) -> bool: return station.has("overgrown")):
		out.append("Waffenschrank zugewuchert  ·  freibrennen, um ihn zu nutzen")
	return out

func uses() -> Array:
	var out: Array = []
	if step == 0 and is_instance_valid(thrower):
		out.append({"key": "take", "at": find_at, "node": thrower, "text": "[E] Flammenwerfer nehmen"})
	for k in range(cans.size()):
		var can: Dictionary = cans[k]
		if not bool(can.taken) and (not lent or _fuel() < FUEL):
			out.append({"key": "can_%d" % k, "at": can.at, "node": can.node, "text": "[E] Brennstoff aufnehmen"})
	if step == 2:
		out.append({"key": "switch", "at": box_at - Vector3(0, 1.4, 0) + box_face * 0.6, "node": control, "text": "[E] Torsteuerung einschalten"})
	return out

func act(key: String, _who: Node3D) -> bool:
	var player: Survivor = game.player
	if key.begins_with("can_"):
		var can: Dictionary = cans[int(key.trim_prefix("can_"))]
		can.taken = true
		if is_instance_valid(can.node):
			(can.node as Node).queue_free()
		if lent:
			var full := mini(FUEL, _fuel() + CAN_FUEL)
			player.inventory["flamer"].ammo = full
			if player.current_weapon == "flamer":
				player.ammo = full
		else:
			spare = mini(FUEL, spare + CAN_FUEL)
		game.sounds.play_sound("pickup")
		return true
	match key:
		"take":
			_lend()
			thrower.queue_free()
			step = 1
			game.hud.announce("FLAMMENWERFER", "Fast leer - Brennstoffkanister liegen im Biotop. Erst die Torsteuerung an der Wand freibrennen.", 4.0)
			return true
		"switch":
			(control_lamp.material_override as StandardMaterial3D).albedo_color = Color("ffb02e")
			(control_lamp.material_override as StandardMaterial3D).emission = Color("ffb02e")
			game.sounds.play_at("click", box_at)
			game.sounds.play_sound("wave")
			step = 3
			power = 0.0
			game.hud.announce("TORSTEUERUNG AN", "Der Strom fährt hoch - das dauert. Haltet durch.", 3.0)
			return true
	return false

## Fuel left in the borrowed flamethrower.
func _fuel() -> int:
	var player: Survivor = game.player
	if not player.inventory.has("flamer"):
		return 0
	return player.ammo if player.current_weapon == "flamer" else int(player.inventory["flamer"].ammo)

## The flamethrower is lent: in hand at once, with what is in its tanks and nothing more.
func _lend() -> void:
	var player: Survivor = game.player
	before = player.current_weapon
	if player.inventory.has("flamer"):
		had_own = (player.inventory["flamer"] as Dictionary).duplicate(true)
	player.inventory["flamer"] = {"ammo": mini(FUEL, START_FUEL + spare), "reserve": 0, "level": 0}
	spare = 0
	player.equip_weapon("flamer")
	lent = true

## The gate is open: the flamethrower is laid down again (or one's own is given back).
func ended() -> void:
	_free_stations()
	if not lent:
		return
	lent = false
	var player: Survivor = game.player
	if not is_instance_valid(player):
		return
	if player.current_weapon == "flamer" and before != "flamer":
		player.equip_weapon(before if player.inventory.has(before) else player.other_weapon("flamer"))
	if had_own.is_empty():
		if player.current_weapon != "flamer":
			player.inventory.erase("flamer")
	else:
		player.inventory["flamer"] = had_own
	if game.hud != null:
		game.hud.loadout()
	game.hud.announce("FLAMMENWERFER ABGELEGT", "Der Weg ist frei.", 2.5)

func clear() -> void:
	ended()
	_free_stations()
	super.clear()

## The stations of the hall are of use again whatever happened.
func _free_stations() -> void:
	for station: Dictionary in overgrown:
		station.erase("overgrown")
