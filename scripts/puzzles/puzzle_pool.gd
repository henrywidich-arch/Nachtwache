extends AreaPuzzle
## (v0.95, Henry) The shark pool: the code key of the bulkhead lies at the bottom of the
## basin. Down there one swims without a weapon, and the sharks are there too. The key is
## taken up from the bottom and put into the reader by the bulkhead on the pump platform;
## then the bulkhead opens.
##   step 0  dive for the key        step 1  put it into the reader by the way out

## Where the key may lie on the bottom (local x, z), and the reader (beside the pump
## platform's way out, local).
const KEYS := [Vector3(12.0, 0, 12.0), Vector3(40.0, 0, 37.0), Vector3(27.0, 0, 9.0), Vector3(10.0, 0, 35.0)]
const READER := Vector3(51.0, 0, 6.6)
const BOTTOM := -2.5

var key_at := Vector3.ZERO
var reader_at := Vector3.ZERO
var key_node: Node3D
var reader: Node3D
var reader_lamp: MeshInstance3D
var has_key := false
var spin := 0.0

func detail() -> String:
	return "Der Schlüssel des Schotts liegt am Grund des Beckens  ·  hinabtauchen, ohne Waffe, und oben einsetzen"

func build() -> void:
	var seed_value := absi(hash(str(piece.get("id", ""))))
	var pick: Vector3 = KEYS[seed_value % KEYS.size()]
	key_at = p(pick.x, BOTTOM, pick.z)
	reader_at = p(READER.x, 0, READER.z)
	_lay_key()
	_lay_reader()

## A key card in a sealed case on the bottom, its light blinking so it is seen from above.
func _lay_key() -> void:
	key_node = stand(key_at, key_at + Vector3(0, 0, 1), "Schluessel")
	box(key_node, Vector3(0, 0.08, 0), Vector3(0.5, 0.16, 0.36), mat(Color("c9a227"), 0.0, 0.4, 0.5))
	box(key_node, Vector3(0, 0.17, 0), Vector3(0.22, 0.02, 0.14), mat(Color("ffcf4a"), 3.0))
	ball(key_node, Vector3(0.18, 0.2, 0.12), 0.035, own_mat(Color("ff4a2a"), 6.0)).name = "Blink"
	lamp(key_node, Vector3(0, 0.5, 0), Color("ffcf4a"), 1.4, 4.0)

## The reader by the bulkhead: red until the key is in.
func _lay_reader() -> void:
	var inward := Vector3(-1, 0, 0)
	reader = stand(reader_at, reader_at + inward, "Leser")
	cyl(reader, Vector3(0, 0.55, 0), 0.07, 1.1, mat(Color("3a3f44"), 0.0, 0.5, 0.7))
	box(reader, Vector3(0, 1.2, 0), Vector3(0.36, 0.46, 0.14), mat(Color("2a2f33"), 0.0, 0.4, 0.6))
	box(reader, Vector3(0, 1.12, 0.075), Vector3(0.2, 0.03, 0.02), mat(Color("111111")))
	reader_lamp = ball(reader, Vector3(0, 1.36, 0.075), 0.04, own_mat(Color("ff2a1a"), 3.0))

func tick(delta: float) -> void:
	spin += delta
	if is_instance_valid(key_node):
		var blink := key_node.get_node_or_null("Blink") as MeshInstance3D
		if blink != null:
			blink.visible = fmod(spin, 0.9) < 0.45

func goal() -> Vector3:
	return reader_at if has_key else key_at

func marks() -> Array:
	return [] if has_key else [{"pos": reader_at, "text": "LESER"}]

func lines() -> Array[String]:
	var out: Array[String] = []
	if has_key:
		out.append("Den Schlüssel oben am Schott einsetzen")
	else:
		out.append("Zum Schlüssel am Grund des Beckens tauchen")
		out.append("Im Wasser: [Leertaste] hoch, [C] runter  ·  keine Waffe")
	return out

func uses() -> Array:
	if not has_key and is_instance_valid(key_node):
		return [{"key": "take", "at": key_at, "node": key_node, "text": "[E] Schlüssel nehmen"}]
	if has_key:
		return [{"key": "insert", "at": reader_at, "node": reader, "text": "[E] Schlüssel einsetzen"}]
	return []

func act(key: String, _who: Node3D) -> bool:
	match key:
		"take":
			has_key = true
			key_node.queue_free()
			game.sounds.play_sound("pickup")
			game.hud.announce("SCHLÜSSEL", "Jetzt raus aus dem Wasser und zum Leser am Schott.", 3.0)
			return true
		"insert":
			var tone := reader_lamp.material_override as StandardMaterial3D
			tone.albedo_color = Color("5effa0")
			tone.emission = Color("5effa0")
			game.sounds.play_at("beep", reader_at + Vector3(0, 1.3, 0))
			game.sounds.play_at("bolt", reader_at)
			solved = true
			return true
	return false
