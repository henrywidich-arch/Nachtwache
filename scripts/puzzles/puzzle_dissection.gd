extends AreaPuzzle
## (v0.95, Henry) The dissection lab: a scientist hides in the morgue. Only he knows the
## code of the way out. He follows the squad, but first he wants his code card from the
## specimen store; then he has to be brought to the gate's keypad, where he types the code.
## He carries no weapon: he has to be kept alive, and helped up when he falls.
##   step 0  find him in the morgue        step 2  bring him to the gate's keypad
##   step 1  bring him to the specimen     step 3  he types the code
##           store (he takes his card)

const HIDE := Vector3(3.5, 4.2, 22.0)
const STORE := Vector3(52.0, 4.2, 21.5)
## Seconds he needs at the store and at the keypad, and how near he has to be to them.
const FETCH_SECONDS := 5.0
const CODE_SECONDS := 7.0
const NEAR := 2.8
const HEALTH := 260.0

var hide_at := Vector3.ZERO
var store_at := Vector3.ZERO
var pad_at := Vector3.ZERO
var gate_at := Vector3.ZERO
var scientist: Teammate
var store: Node3D
var pad: Node3D
var pad_lamp: MeshInstance3D
var work := 0.0

func detail() -> String:
	return "Ein Forscher kennt den Code des Ausgangs  ·  ihn finden und sicher hinbringen"

func build() -> void:
	hide_at = floor_at(p(HIDE.x, HIDE.y, HIDE.z))
	store_at = floor_at(p(STORE.x, STORE.y, STORE.z))
	gate_at = point("out")
	if gate_at == Vector3.INF:
		gate_at = p(50.0, 8.4, 0.3)
	var middle := point("middle")
	var inward := (Vector3(middle.x, gate_at.y, middle.z) - gate_at).normalized() if middle != Vector3.INF else Vector3(0, 0, 1)
	pad_at = floor_at(gate_at + inward * 2.2 + inward.cross(Vector3.UP) * 1.8)
	_lay_store()
	_lay_pad(inward)
	_spawn_scientist()

## A cabinet of specimens with his card in it.
func _lay_store() -> void:
	store = stand(store_at, store_at + Vector3(-1, 0, 0), "Codekarte")
	box(store, Vector3(0, 0.9, -0.2), Vector3(1.2, 1.8, 0.45), mat(Color("d8e2e0"), 0.0, 0.4, 0.3))
	for y in [0.5, 1.0, 1.5]:
		box(store, Vector3(0, y, 0.03), Vector3(1.1, 0.03, 0.02), mat(Color("9aa3a6"), 0.0, 0.3, 0.8))
	box(store, Vector3(0.2, 1.05, 0.06), Vector3(0.14, 0.01, 0.09), mat(Color("ffcf4a"), 2.4), Vector3(-0.3, 0, 0))
	lamp(store, Vector3(0, 1.3, 0.4), Color("ffcf4a"), 0.5, 2.5)

## The keypad beside the gate: red until he has typed the code.
func _lay_pad(inward: Vector3) -> void:
	pad = stand(pad_at, pad_at - inward, "Tastenfeld")
	cyl(pad, Vector3(0, 0.55, 0), 0.06, 1.1, mat(Color("3a3f44"), 0.0, 0.5, 0.7))
	box(pad, Vector3(0, 1.2, 0), Vector3(0.4, 0.5, 0.12), mat(Color("2a2f33"), 0.0, 0.4, 0.6))
	box(pad, Vector3(0, 1.2, 0.065), Vector3(0.3, 0.36, 0.01), mat(Color("1b6b4a"), 1.4))
	pad_lamp = ball(pad, Vector3(0, 1.5, 0.06), 0.04, own_mat(Color("ff2a1a"), 3.0))

func _spawn_scientist() -> void:
	scientist = Teammate.new()
	scientist.game = game
	scientist.look = "forscher"
	scientist.slot = Vector3(1.2, 0, 2.4)
	scientist.facing = 0.0
	game.mates.add_child(scientist)
	scientist.max_health = HEALTH
	scientist.health = HEALTH
	scientist.overlooked = 1.6
	scientist.global_position = hide_at
	scientist.order = "hold"
	scientist.hold_point = hide_at
	game.escorted = scientist

# ---------------------------------------------------------------- every frame

func tick(delta: float) -> void:
	if not is_instance_valid(scientist):
		return
	var working := false
	match step:
		1:
			working = _at(store_at)
			if working:
				work += delta
				if work >= FETCH_SECONDS:
					work = 0.0
					step = 2
					scientist.order = "follow"
					game.sounds.play_at("pickup", store_at)
					game.hud.announce("CODEKARTE", "Er hat sie. Jetzt zum Tastenfeld am Ausgang.", 3.0)
		2:
			if _at(pad_at):
				step = 3
				work = 0.0
		3:
			working = _at(pad_at)
			if working:
				work += delta
				if fmod(work, 0.6) < delta:
					game.sounds.play_at("click", pad_at + Vector3(0, 1.2, 0), -2.0, 1.3)
				if work >= CODE_SECONDS:
					var tone := pad_lamp.material_override as StandardMaterial3D
					tone.albedo_color = Color("5effa0")
					tone.emission = Color("5effa0")
					game.sounds.play_at("beep", pad_at + Vector3(0, 1.4, 0))
					solved = true
			elif not scientist.down:
				step = 2
	# While he works he stays at his place; else he keeps with the survivor.
	if step >= 1 and not solved:
		if working and not scientist.down:
			scientist.order = "hold"
			scientist.hold_point = store_at if step == 1 else pad_at
		elif not scientist.down:
			scientist.order = "hold" if _going_to() != Vector3.INF and scientist.global_position.distance_to(_going_to()) < NEAR else "follow"

## He stands at a place (and is up).
func _at(spot: Vector3) -> bool:
	return not scientist.down and scientist.global_position.distance_to(spot) < NEAR and absf(scientist.global_position.y - spot.y) < 1.5

func _going_to() -> Vector3:
	match step:
		1:
			return store_at
		2, 3:
			return pad_at
	return Vector3.INF

# ---------------------------------------------------------------- what is shown and used

func goal() -> Vector3:
	if not is_instance_valid(scientist):
		return Vector3.INF
	if step == 0 or scientist.down:
		return scientist.global_position
	return _going_to()

func marks() -> Array:
	if step >= 1 and is_instance_valid(scientist) and not solved:
		return [{"pos": scientist.global_position, "text": "FORSCHER"}]
	return []

func lines() -> Array[String]:
	var out: Array[String] = []
	match step:
		0:
			out.append("Den Forscher in der Leichenhalle finden")
		1:
			out.append("Ihn zum Präparatelager bringen  ·  er holt seine Codekarte" + ("  %d %%" % int(100.0 * work / FETCH_SECONDS) if work > 0.0 else ""))
		2:
			out.append("Ihn zum Tastenfeld am Ausgang bringen")
		3:
			out.append("Er gibt den Code ein  ·  %d %%" % int(100.0 * work / CODE_SECONDS))
	if is_instance_valid(scientist):
		if scientist.down:
			out.append("Der Forscher ist am Boden  ·  [E] halten, um ihm aufzuhelfen")
		else:
			out.append("Forscher:  %d %%" % int(100.0 * scientist.health / scientist.max_health))
	return out

func uses() -> Array:
	if step == 0 and is_instance_valid(scientist) and not scientist.down:
		return [{"key": "talk", "at": scientist.global_position, "node": scientist.visual, "text": "[E] Den Forscher mitnehmen"}]
	return []

func act(key: String, _who: Node3D) -> bool:
	if key != "talk" or step != 0:
		return false
	step = 1
	scientist.order = "follow"
	game.survivors.append(scientist)
	game.sounds.play_sound("radio")
	game.hud.announce("DR. VOSS", "„Ich kenne den Code. Aber ohne meine Karte aus dem Präparatelager nützt er nichts.“", 4.5)
	return true

## He stays where he typed the code; nothing hunts him any more.
func ended() -> void:
	if is_instance_valid(scientist):
		game.survivors.erase(scientist)
		scientist.order = "hold"
		scientist.hold_point = pad_at
		game.hud.announce("TÜR OFFEN", "„Geht. Ich halte mich hier versteckt.“", 3.0)
	if game.escorted == scientist:
		game.escorted = null

func clear() -> void:
	if is_instance_valid(scientist):
		game.survivors.erase(scientist)
		scientist.queue_free()
	if game.escorted == scientist:
		game.escorted = null
	super.clear()
