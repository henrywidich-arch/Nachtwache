extends AreaPuzzle
## (v0.95, Henry) The storage hall: a container stands before its way out. The crane is
## switched on at its desk in the office up on the gallery; then it rolls over the hall to
## the container - that takes a while, and the infected keep coming -, lets its hook down,
## lifts the container and carries it aside. Then the way out is free.
##   step 0  [E] at the crane's desk        step 2  the hook goes down and lifts
##   step 1  the crane rolls to the gate    step 3  it carries the container aside

const DESK := Vector3(6.6, 4.2, 6.6)
## Where the bridge of the crane waits (local z) and how high it runs.
const PARK_Z := 34.0
const BRIDGE_Y := 8.8
## Metres per second of the bridge and of its trolley, and of the hook.
const ROLL := 1.6
const HOOK := 0.9
## How high the container is lifted (its foot over the floor).
const LIFT_TO := 5.6

var desk_at := Vector3.ZERO
var desk: Node3D
var desk_lamp: MeshInstance3D
var gate_at := Vector3.ZERO
## Where the container stands (world) and whether it lies along x.
var box_at := Vector3.ZERO
var along_x := true
var bridge: Node3D
var trolley: Node3D
var hook: Node3D
var rope: MeshInstance3D
var container: Node3D
var beacon: MeshInstance3D
var beacon_light: OmniLight3D
## Where the bridge (z), the trolley (x) and the hook (height of its foot) are now.
var at_z := 0.0
var at_x := 0.0
var hook_y := 0.0
var aside := Vector2.ZERO
var hum := 0.0

func detail() -> String:
	return "Ein Container versperrt den Ausgang  ·  den Kran im Büro auf der Galerie einschalten"

func build() -> void:
	var size: Vector2 = piece.get("size", Vector2(52, 40))
	desk_at = p(DESK.x, DESK.y, DESK.z)
	gate_at = point("out")
	if gate_at == Vector3.INF:
		gate_at = p(26.0, 0, 0.3)
	var local := gate_at - o
	if local.z < 0.8 or local.z > size.y - 0.8:
		along_x = true
		box_at = Vector3(gate_at.x, o.y, gate_at.z + (2.6 if local.z < 0.8 else -2.6))
	else:
		along_x = false
		box_at = Vector3(gate_at.x + (2.6 if local.x < 0.8 else -2.6), o.y, gate_at.z)
	at_z = o.z + PARK_Z
	at_x = o.x + size.x * 0.5
	hook_y = o.y + BRIDGE_Y - 2.0
	# Aside: back towards the middle of the hall, over the free lane.
	aside = Vector2(o.x + size.x * 0.5, o.z + size.y * 0.5 + 6.0)
	_lay_desk()
	_lay_crane(size)
	_lay_container()
	_place()

func _lay_desk() -> void:
	desk = stand(desk_at, desk_at + Vector3(1, 0, 0), "Kransteuerung")
	box(desk, Vector3(0, 0.5, 0), Vector3(1.1, 1.0, 0.6), mat(Color("c9a227"), 0.0, 0.5, 0.3))
	box(desk, Vector3(0, 1.02, 0.05), Vector3(1.0, 0.06, 0.5), mat(Color("2a2d30"), 0.0, 0.5, 0.6), Vector3(-0.35, 0, 0))
	for k in range(3):
		cyl(desk, Vector3(-0.3 + k * 0.3, 1.1, 0.1), 0.035, 0.12, mat(Color("1a1a1a")))
	desk_lamp = ball(desk, Vector3(0.4, 1.12, 0.12), 0.05, own_mat(Color("ff2a1a"), 3.0))

## The bridge over the hall with its trolley, the hook and the rope, and a turning lamp.
func _lay_crane(size: Vector2) -> void:
	bridge = Node3D.new()
	bridge.name = "Kranbruecke"
	add_child(bridge)
	var yellow := mat(Color("d8a41e"), 0.0, 0.45, 0.4)
	box(bridge, Vector3(0, 0, 0), Vector3(size.x - 1.2, 0.6, 0.9), yellow)
	for x in [-(size.x * 0.5 - 0.9), size.x * 0.5 - 0.9]:
		box(bridge, Vector3(x, 0.2, 0), Vector3(0.9, 0.9, 1.6), mat(Color("3a3d40"), 0.0, 0.5, 0.7))
	trolley = Node3D.new()
	trolley.name = "Laufkatze"
	bridge.add_child(trolley)
	box(trolley, Vector3(0, -0.5, 0), Vector3(1.6, 0.7, 1.5), mat(Color("3b4045"), 0.0, 0.5, 0.7))
	beacon = ball(trolley, Vector3(0, -0.05, 0.8), 0.12, own_mat(Color("ff9a1a"), 0.5))
	beacon_light = lamp(trolley, Vector3(0, -0.3, 1.0), Color("ff9a1a"), 0.0, 9.0)
	rope = cyl(trolley, Vector3(0, -1.0, 0), 0.025, 1.0, mat(Color("151515"), 0.0, 0.4, 0.8))
	hook = Node3D.new()
	hook.name = "Haken"
	add_child(hook)
	box(hook, Vector3(0, 0.25, 0), Vector3(1.2, 0.3, 0.5), yellow)
	box(hook, Vector3(0, 0.0, 0), Vector3(0.2, 0.4, 0.2), mat(Color("2a2a2a"), 0.0, 0.4, 0.8))
	for x in [-1.8, 1.8]:
		cyl(hook, Vector3(x * 0.5, -0.4, 0), 0.015, 1.0, mat(Color("151515")), Vector3(0, 0, -0.9 if x < 0 else 0.9))

## The container before the gate: it stops whoever wants through until it hangs on the hook.
func _lay_container() -> void:
	container = Node3D.new()
	container.name = "Container"
	add_child(container)
	container.global_position = box_at
	container.rotation.y = 0.0 if along_x else PI * 0.5
	var skin := mat(Color("2f6f8a"), 0.0, 0.7, 0.3)
	box(container, Vector3(0, 1.3, 0), Vector3(6.0, 2.6, 2.4), skin)
	for k in range(13):
		box(container, Vector3(-2.9 + k * 0.48, 1.3, 1.21), Vector3(0.12, 2.4, 0.04), mat(Color("285f76"), 0.0, 0.7, 0.3))
		box(container, Vector3(-2.9 + k * 0.48, 1.3, -1.21), Vector3(0.12, 2.4, 0.04), mat(Color("285f76"), 0.0, 0.7, 0.3))
	for corner in [Vector3(-2.9, 2.62, -1.1), Vector3(2.9, 2.62, -1.1), Vector3(-2.9, 2.62, 1.1), Vector3(2.9, 2.62, 1.1)]:
		box(container, corner, Vector3(0.2, 0.06, 0.2), mat(Color("1d1d1d")))
	solid(container, Vector3(0, 1.3, 0), Vector3(6.0, 2.6, 2.4))

## Puts the bridge, trolley, rope and hook where they are now.
func _place() -> void:
	bridge.global_position = Vector3(o.x + float(piece.get("size", Vector2(52, 40)).x) * 0.5, o.y + BRIDGE_Y, at_z)
	trolley.global_position = Vector3(at_x, o.y + BRIDGE_Y, at_z)
	hook.global_position = Vector3(at_x, hook_y, at_z)
	var top := o.y + BRIDGE_Y - 0.85
	var long := maxf(0.2, top - (hook_y + 0.4))
	rope.mesh.height = long
	rope.global_position = Vector3(at_x, top - long * 0.5, at_z)

# ---------------------------------------------------------------- every frame

func tick(delta: float) -> void:
	if step >= 1:
		hum -= delta
		(beacon.material_override as StandardMaterial3D).emission_energy_multiplier = 6.0 if fmod(clock, 0.7) < 0.35 else 0.4
		beacon_light.light_energy = 2.4 if fmod(clock, 0.7) < 0.35 else 0.3
		if hum <= 0.0:
			hum = 1.1
			game.sounds.play_at("beep", trolley.global_position, -6.0, 0.6)
	match step:
		1:
			# Over to the container: first along the rails, then the trolley along the bridge.
			at_z = move_toward(at_z, box_at.z, ROLL * delta)
			if absf(at_z - box_at.z) < 0.01:
				at_x = move_toward(at_x, box_at.x, ROLL * delta)
				if absf(at_x - box_at.x) < 0.01:
					step = 2
					game.sounds.play_at("click", trolley.global_position, 4.0)
		2:
			var foot := box_at.y + 2.65
			hook_y = move_toward(hook_y, foot, HOOK * delta)
			if absf(hook_y - foot) < 0.01:
				step = 3
				game.sounds.play_at("bolt", hook.global_position, 4.0)
				game.hud.announce("KRAN", "Der Container wird angehoben.", 2.5)
		3:
			var foot := box_at.y + LIFT_TO + 2.65
			hook_y = move_toward(hook_y, foot, HOOK * delta)
			container.global_position = Vector3(at_x, hook_y - 2.65, at_z)
			if absf(hook_y - foot) < 0.01:
				at_z = move_toward(at_z, aside.y, ROLL * delta)
				at_x = move_toward(at_x, aside.x, ROLL * delta)
				container.global_position = Vector3(at_x, hook_y - 2.65, at_z)
				if Vector2(at_x, at_z).distance_to(aside) < 0.05 or Vector2(at_x, at_z).distance_to(Vector2(box_at.x, box_at.z)) > 7.0:
					solved = true
	_place()

# ---------------------------------------------------------------- what is shown and used

func goal() -> Vector3:
	if step == 0:
		return desk_at
	return box_at

func marks() -> Array:
	if step == 0:
		return [{"pos": box_at, "text": "CONTAINER"}]
	return []

func lines() -> Array[String]:
	var out: Array[String] = []
	match step:
		0:
			out.append("Den Kran im Büro auf der Galerie einschalten")
		1:
			out.append("Der Kran fährt zum Container  ·  haltet sie auf")
		2, 3:
			out.append("Der Kran hebt den Container an")
	return out

func uses() -> Array:
	if step == 0:
		return [{"key": "start", "at": desk_at, "node": desk, "text": "[E] Kran einschalten"}]
	return []

func act(key: String, _who: Node3D) -> bool:
	if key != "start" or step != 0:
		return false
	step = 1
	(desk_lamp.material_override as StandardMaterial3D).albedo_color = Color("5effa0")
	(desk_lamp.material_override as StandardMaterial3D).emission = Color("5effa0")
	game.sounds.play_at("click", desk_at)
	game.sounds.play_sound("wave")
	game.hud.announce("KRAN LÄUFT", "Er fährt zum Container. Das dauert - haltet sie auf.", 3.5)
	say("m2_n_taunt")
	return true
