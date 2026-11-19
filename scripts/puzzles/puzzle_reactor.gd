extends AreaPuzzle
## (v0.95, Henry) The reactor shaft: two fuel rods at the foot of the core have overheated
## and the system is overloaded. Each is pulled out, carried in both hands (no weapon
## meanwhile) up to the cooling basin on the north gallery, cooled there, carried back and
## set in again. Once both are in, the shaft's way out opens.
##   a rod: "hot" (in the core) -> "carried" -> "cooling" (in the basin) -> "cool" ->
##          "back" (carried, cooled) -> "in"

## The sockets at the foot of the core (local), and the cooling basin on the north gallery.
const SOCKETS := [Vector3(19.9, 0, 16.0), Vector3(12.1, 0, 16.0)]
const BASIN := Vector3(20.0, 4.2, 3.6)
## Seconds a rod lies in the basin until it is cool.
const COOL_SECONDS := 9.0
const HOT := Color("ff6a1a")
const COLD := Color("6ad8ff")

## Each rod: {state, socket (world), node (in the world), left (seconds of cooling), slot}.
var rods: Array = []
var basin_at := Vector3.ZERO
var basin: Node3D
var warn: Array[MeshInstance3D] = []
var spin := 0.0

func detail() -> String:
	return "Überhitzte Brennstäbe überlasten das System  ·  ziehen, im Kühlbecken kühlen, wieder einsetzen"

func build() -> void:
	basin_at = p(BASIN.x, BASIN.y, BASIN.z)
	_lay_basin()
	for k in range(SOCKETS.size()):
		var at := p((SOCKETS[k] as Vector3).x, 0, (SOCKETS[k] as Vector3).z)
		var socket := stand(at, p(16, 0, 16), "Sockel")
		box(socket, Vector3(0, 0.25, 0), Vector3(0.8, 0.5, 0.8), mat(Color("3a3f44"), 0.0, 0.5, 0.7))
		cyl(socket, Vector3(0, 0.52, 0), 0.2, 0.06, mat(Color("1d1f21"), 0.0, 0.4, 0.8))
		var light := ball(socket, Vector3(0.32, 0.56, 0.32), 0.07, own_mat(Color("ff2a1a"), 4.0))
		warn.append(light)
		var rod := _rod(true)
		socket.add_child(rod)
		rod.position = Vector3(0, 1.1, 0)
		rods.append({"state": "hot", "socket": at, "node": rod, "left": 0.0, "slot": k, "base": socket})

## The basin of cold water with its steam, on the gallery.
func _lay_basin() -> void:
	basin = stand(basin_at, basin_at + Vector3(0, 0, 1), "Kuehlbecken")
	box(basin, Vector3(0, 0.45, 0), Vector3(1.8, 0.9, 1.0), mat(Color("4b5257"), 0.0, 0.45, 0.7))
	box(basin, Vector3(0, 0.88, 0), Vector3(1.6, 0.04, 0.8), mat(Color(0.3, 0.75, 0.95), 0.9, 0.05))
	for x in [-0.45, 0.45]:
		cyl(basin, Vector3(x, 1.1, -0.35), 0.03, 0.5, mat(Color("2a2a2a"), 0.0, 0.4, 0.8))
	lamp(basin, Vector3(0, 1.4, 0.4), COLD, 1.2, 4.0)

## A fuel rod: a long cylinder in a cage, glowing hot or cold.
func _rod(hot: bool) -> Node3D:
	var rod := Node3D.new()
	rod.name = "Brennstab"
	var glow := own_mat(HOT if hot else COLD, 3.5 if hot else 1.6)
	var core := cyl(rod, Vector3.ZERO, 0.07, 1.2, glow)
	core.name = "Kern"
	for k in range(4):
		var turn := TAU * k / 4.0
		cyl(rod, Vector3(cos(turn) * 0.1, 0, sin(turn) * 0.1), 0.012, 1.24, mat(Color("8a9096"), 0.0, 0.3, 0.9))
	for y in [-0.62, 0.62]:
		cyl(rod, Vector3(0, y, 0), 0.12, 0.05, mat(Color("2a2d30"), 0.0, 0.4, 0.8))
	var light := lamp(rod, Vector3(0, 0, 0.2), HOT if hot else COLD, 1.4 if hot else 0.6, 3.5)
	light.name = "Licht"
	return rod

func _tint(rod: Node3D, hot: bool) -> void:
	var core := rod.get_node_or_null("Kern") as MeshInstance3D
	if core != null:
		var skin := core.material_override as StandardMaterial3D
		skin.albedo_color = HOT if hot else COLD
		skin.emission = HOT if hot else COLD
		skin.emission_energy_multiplier = 3.5 if hot else 1.6
	var light := rod.get_node_or_null("Licht") as OmniLight3D
	if light != null:
		light.light_color = HOT if hot else COLD
		light.light_energy = 1.4 if hot else 0.6

# ---------------------------------------------------------------- every frame

func tick(delta: float) -> void:
	spin += delta
	for k in range(rods.size()):
		var rod: Dictionary = rods[k]
		var blink := str(rod.state) != "in" and fmod(spin + k * 0.3, 0.8) < 0.4
		var light := warn[k].material_override as StandardMaterial3D
		var tone := Color("5effa0") if str(rod.state) == "in" else (Color("ff2a1a") if blink else Color("3a0805"))
		light.albedo_color = tone
		light.emission = tone
		if str(rod.state) == "cooling":
			rod.left = float(rod.left) - delta
			var node: Node3D = rod.node
			if fmod(spin, 0.35) < delta:
				puff(node.global_position + Vector3(0, 0.6, 0), Color(0.85, 0.9, 0.95), 6, 1.2, 1.2)
			if float(rod.left) <= 0.0:
				rod.state = "cool"
				_tint(node, false)
				game.sounds.play_at("beep", basin_at + Vector3(0, 1.0, 0))
	if rods.all(func(rod: Dictionary) -> bool: return str(rod.state) == "in"):
		_cool_core()
		solved = true

## (Henry: once both rods are back in, the whole reactor turns blue.) Its glass glows cold
## blue over the orange, and the lamps of the shaft round the core turn blue as well.
func _cool_core() -> void:
	var core := p(16.0, 0, 16.0)
	var glow := StandardMaterial3D.new()
	# (Thick enough to hide the orange glow inside the glass.)
	glow.albedo_color = Color(0.3, 0.75, 1.0, 0.85)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.emission_enabled = true
	glow.emission = Color(0.35, 0.8, 1.0)
	glow.emission_energy_multiplier = 2.2
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	var shell := Node3D.new()
	shell.name = "Kern_kalt"
	add_child(shell)
	shell.global_position = core
	var sleeve := cyl(shell, Vector3(0, 6.5, 0), 3.35, 13.0, glow, Vector3.ZERO, 32)
	sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Its heart, cold now: a column of blue light in place of the orange one.
	var heart := cyl(sleeve, Vector3.ZERO, 2.9, 12.9, mat(Color(0.25, 0.7, 1.0), 3.0, 0.3), Vector3.ZERO, 24)
	heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for y in [2.0, 6.5, 11.0]:
		lamp(shell, Vector3(0, y, 0), COLD, 3.0, 14.0)
	var fade := shell.create_tween()
	sleeve.scale = Vector3(1.0, 0.02, 1.0)
	fade.tween_property(sleeve, "scale", Vector3.ONE, 2.5)
	for node in map.find_children("*", "Light3D", true, false):
		var light := node as Light3D
		var at := light.global_position
		if Vector2(at.x - core.x, at.z - core.z).length() < 12.0 and at.y > o.y - 1.0 and at.y < o.y + 14.0 and light.light_color.r > light.light_color.b:
			light.light_color = COLD.lerp(Color.WHITE, 0.15)
	puff(core + Vector3(0, 2.0, 0), COLD, 60, 4.0, 1.6)
	game.sounds.play_at("hiss", core, 6.0, 0.7)

# ---------------------------------------------------------------- what is shown and used

func _carried() -> Dictionary:
	for rod: Dictionary in rods:
		if str(rod.state) in ["carried", "back"]:
			return rod
	return {}

func goal() -> Vector3:
	var held := _carried()
	if not held.is_empty():
		return basin_at if str(held.state) == "carried" else (held.socket as Vector3)
	for rod: Dictionary in rods:
		if str(rod.state) == "cool":
			return basin_at
	for rod: Dictionary in rods:
		if str(rod.state) == "hot":
			return rod.socket
	return basin_at

func marks() -> Array:
	var out: Array = []
	for rod: Dictionary in rods:
		if str(rod.state) == "hot":
			out.append({"pos": rod.socket, "text": "BRENNSTAB"})
	if _carried().is_empty() and rods.any(func(rod: Dictionary) -> bool: return str(rod.state) == "cooling"):
		out.append({"pos": basin_at, "text": "KÜHLUNG"})
	return out

func lines() -> Array[String]:
	var out: Array[String] = []
	var placed := rods.filter(func(rod: Dictionary) -> bool: return str(rod.state) == "in").size()
	out.append("Brennstäbe gekühlt und eingesetzt:  %d / %d" % [placed, rods.size()])
	var held := _carried()
	if not held.is_empty():
		out.append("Du trägst einen %s Brennstab  ·  keine Waffe" % ("überhitzten" if str(held.state) == "carried" else "gekühlten"))
	for rod: Dictionary in rods:
		if str(rod.state) == "cooling":
			out.append("Kühlung:  noch %d s" % int(ceil(float(rod.left))))
	return out

func uses() -> Array:
	var out: Array = []
	var held := _carried()
	for rod: Dictionary in rods:
		match str(rod.state):
			"hot":
				if held.is_empty():
					out.append({"key": "pull_%d" % int(rod.slot), "at": rod.socket, "node": rod.node, "text": "[E] Überhitzten Brennstab ziehen"})
			"cool":
				if held.is_empty():
					out.append({"key": "take_%d" % int(rod.slot), "at": basin_at, "node": basin, "text": "[E] Gekühlten Brennstab nehmen"})
	if not held.is_empty():
		if str(held.state) == "carried":
			out.append({"key": "cool", "at": basin_at, "node": basin, "text": "[E] Brennstab ins Kühlbecken legen"})
		else:
			out.append({"key": "set", "at": held.socket, "node": held.base, "text": "[E] Brennstab einsetzen"})
	return out

func act(key: String, _who: Node3D) -> bool:
	var held := _carried()
	if key.begins_with("pull_") or key.begins_with("take_"):
		var rod: Dictionary = rods[int(key.get_slice("_", 1))]
		var node: Node3D = rod.node
		node.get_parent().remove_child(node)
		rod.state = "carried" if key.begins_with("pull_") else "back"
		take_in_hands("brennstab", node)
		node.position = Vector3(0.18, -0.34, -0.7)
		node.rotation = Vector3(0.0, 0.0, 0.5)
		node.scale = Vector3.ONE * 0.75
		game.sounds.play_at("hiss", rod.socket if key.begins_with("pull_") else basin_at)
		if key.begins_with("pull_"):
			game.hud.announce("ÜBERHITZT", "Zum Kühlbecken auf der Galerie im Norden. Solange du ihn trägst, keine Waffe.", 3.5)
		return true
	match key:
		"cool":
			var node: Node3D = held.node
			_release(node)
			basin.add_child(node)
			node.position = Vector3(-0.4 + 0.8 * int(held.slot), 1.05, 0)
			node.rotation = Vector3(0, 0, PI * 0.5)
			node.scale = Vector3.ONE
			held.state = "cooling"
			held.left = COOL_SECONDS
			game.sounds.play_at("hiss", basin_at, 4.0)
			puff(basin_at + Vector3(0, 1.0, 0), Color(0.9, 0.95, 1.0), 30, 2.4, 1.6)
			return true
		"set":
			var node: Node3D = held.node
			_release(node)
			(held.base as Node3D).add_child(node)
			node.position = Vector3(0, 1.1, 0)
			node.rotation = Vector3.ZERO
			node.scale = Vector3.ONE
			held.state = "in"
			game.sounds.play_at("bolt", held.socket)
			var left := rods.filter(func(rod: Dictionary) -> bool: return str(rod.state) != "in").size()
			game.hud.announce("EINGESETZT", ("Noch %d." % left) if left > 0 else "Das System ist nicht mehr überlastet.", 2.5)
			return true
	return false

## The rod leaves the survivor's hands (it is not freed with them).
func _release(node: Node3D) -> void:
	var player: Survivor = game.player
	if player.hands_view == node:
		player.hands_view = null
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	for part in node.find_children("*", "GeometryInstance3D", true, false):
		(part as GeometryInstance3D).layers = 1
	drop_hands()
