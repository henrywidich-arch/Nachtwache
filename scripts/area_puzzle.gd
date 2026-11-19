class_name AreaPuzzle
extends Node3D
## (v0.95, Henry) A riddle of a room of mission two's random part, in steps, instead of
## one of the plain objectives (HiveAreaRun): the garden laboratory's overgrown gate is
## burnt free with a flamethrower found in it (PuzzleGarden), the reactor's overheated rods
## are carried to the cooling and back (PuzzleReactor), a scientist is brought through the
## dissection lab (PuzzleDissection), the store's crane lifts the container off the way
## (PuzzleCrane), a strange unit is beaten in the research cascade and one of its dead is
## scanned (PuzzleCascade), the key is fetched from the bottom of the shark pool
## (PuzzlePool).
##
## The same riddle runs in a night (HiveAreaRun: event kind "puzzle") and in the test room
## (Sandbox: visit "raetsel:<area>"). It knows only the game, the map and its piece; it
## says where to go (goal, marks: never a word in the world - Henry: what is shut is seen
## to be shut), what [E] does near the survivor (uses, act) and when it is solved.

## Area -> the script of its riddle.
const KINDS := {
	"gartenlabor": "res://scripts/puzzles/puzzle_garden.gd",
	"reaktorschacht": "res://scripts/puzzles/puzzle_reactor.gd",
	"sezierlabor": "res://scripts/puzzles/puzzle_dissection.gd",
	"lagerhalle": "res://scripts/puzzles/puzzle_crane.gd",
	"kaskade": "res://scripts/puzzles/puzzle_cascade.gd",
	"haifischlabor": "res://scripts/puzzles/puzzle_pool.gd"
}
## How near [E] reaches to a thing of a riddle.
const REACH := 2.6

var game: Node3D
var map: HiveMap
var piece: Dictionary = {}
## The piece's corner in the world: its own spots are given from here.
var o := Vector3.ZERO
var solved := false
## Which step runs (each riddle counts its own).
var step := 0
## Seconds since the riddle began.
var clock := 0.0
## True in the test room: nobody else is there to send enemies.
var testing := false
var mats := {}

## The riddle of an area (null for one without).
static func make(owner_game: Node3D, owner_map: HiveMap, of_piece: Dictionary) -> AreaPuzzle:
	var def := str(of_piece.get("def", ""))
	if not KINDS.has(def):
		return null
	var made: AreaPuzzle = (load(str(KINDS[def])) as GDScript).new()
	made.game = owner_game
	made.map = owner_map
	made.piece = of_piece
	made.o = of_piece.get("origin", Vector3.ZERO)
	made.name = "Raetsel_%s" % str(of_piece.get("id", def))
	owner_map.add_child(made)
	made.build()
	return made

## A spot of the piece in the world.
func p(x: float, y: float, z: float) -> Vector3:
	return o + Vector3(x, y, z)

## A named point of the piece (its way out "out", its middle ...), or INF.
func point(key: String) -> Vector3:
	return map.points.get("%s_%s" % [str(piece.get("id", "")), key], Vector3.INF)

# ---------------------------------------------------------------- what a riddle fills in

## Puts up what the riddle is done with.
func build() -> void:
	pass

## Every frame while it runs.
func tick(_delta: float) -> void:
	pass

## Where the marker points now (INF: nowhere of its own).
func goal() -> Vector3:
	return Vector3.INF

## Further marks of what is still to do: [{pos, text}] (objective marks on the map).
func marks() -> Array:
	return []

## Lines under the stage's title.
func lines() -> Array[String]:
	return []

## What [E] can do now: [{key, at, node, text}].
func uses() -> Array:
	return []

## [E] was pressed for `key`.
func act(_key: String, _who: Node3D) -> bool:
	return false

## The key that lays the way on the ground was pressed: true if the riddle shows something
## of its own instead (PuzzleCascade: its men flash).
func show_way() -> bool:
	return false

## The card that says what is to be done when the squad comes in.
func detail() -> String:
	return ""

# ---------------------------------------------------------------- what the runner asks

func update(delta: float) -> void:
	if solved:
		return
	clock += delta
	tick(delta)

## The use nearest to `at` within reach: {key, at, node, text} or {}.
func near_use(at: Vector3, aimed_only: bool = true) -> Dictionary:
	var best := {}
	var best_gap := REACH
	for use: Dictionary in uses():
		var gap := at.distance_to(use.at)
		if gap >= best_gap:
			continue
		if aimed_only and use.has("node") and is_instance_valid(use.node) and not game.aims_at_object(use.node) and gap > 1.4:
			continue
		best = use
		best_gap = gap
	return best

func use_near(who: Node3D) -> bool:
	var near := near_use(who.global_position)
	return not near.is_empty() and act(str(near.key), who)

func prompt() -> String:
	return str(near_use(game.player.global_position).get("text", ""))

## The marks for the HUD and the map: the goal, and the rest of what is to do.
func markers() -> Array:
	var out: Array = []
	if solved:
		return out
	var at := goal()
	if at != Vector3.INF:
		out.append({"pos": at + Vector3(0, 1.4, 0), "text": "ZIEL"})
	for mark: Dictionary in marks():
		out.append({"pos": (mark.pos as Vector3) + Vector3(0, 1.4, 0), "text": str(mark.text), "side": true, "objective": true})
	return out

## The riddle is left: what the survivor holds of it is gone, the weapon back, and what it
## built goes with it.
func clear() -> void:
	drop_hands()
	queue_free()

## The riddle is solved: what it built stays as it ended (the burnt gate, the crane up),
## but nothing of it runs or is marked any more.
func finish() -> void:
	solved = true
	drop_hands()
	ended()

## What a riddle does once it is over (gives back what it lent).
func ended() -> void:
	pass

# ---------------------------------------------------------------- the survivor's hands

## Something taken in both hands: no weapon until it is set down (Survivor.hands_busy).
## `view` is what is seen of it before the camera.
func take_in_hands(what: String, view: Node3D) -> void:
	var player: Survivor = game.player
	drop_hands()
	player.hands_busy = what
	if view != null:
		player.camera.add_child(view)
		view.position = Vector3(0.12, -0.32, -0.62)
		view.rotation = Vector3(0.25, 0.35, 0.0)
		for part in view.find_children("*", "GeometryInstance3D", true, false):
			(part as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(part as GeometryInstance3D).layers = 2
		player.hands_view = view
	game.sounds.play_sound("pickup")

func drop_hands() -> void:
	var player: Survivor = game.player
	if not is_instance_valid(player):
		return
	if is_instance_valid(player.hands_view):
		player.hands_view.queue_free()
	player.hands_view = null
	player.hands_busy = ""

func holding(what: String = "") -> bool:
	var player: Survivor = game.player
	return is_instance_valid(player) and player.hands_busy != "" and (what == "" or player.hands_busy == what)

# ---------------------------------------------------------------- building

func mat(color: Color, glow: float = 0.0, rough: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f" % [color.to_html(), glow, rough, metal]
	if not mats.has(key):
		var made := StandardMaterial3D.new()
		made.albedo_color = color
		made.roughness = rough
		made.metallic = metal
		if glow > 0.0:
			made.emission_enabled = true
			made.emission = color
			made.emission_energy_multiplier = glow
		mats[key] = made
	return mats[key]

## A new material of its own (to be changed while the riddle runs).
func own_mat(color: Color, glow: float = 0.0, rough: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	return mat(color, glow, rough, metal).duplicate() as StandardMaterial3D

func box(parent: Node3D, at: Vector3, size: Vector3, material: Material, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return put(parent, mesh, at, material, turn)

func cyl(parent: Node3D, at: Vector3, radius: float, tall: float, material: Material, turn: Vector3 = Vector3.ZERO, sides: int = 14) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = tall
	mesh.radial_segments = sides
	mesh.rings = 1
	return put(parent, mesh, at, material, turn)

func ball(parent: Node3D, at: Vector3, radius: float, material: Material, squash: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	var made := put(parent, mesh, at, material)
	made.scale = squash
	return made

func put(parent: Node3D, mesh: Mesh, at: Vector3, material: Material, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = material
	made.position = at
	made.rotation = turn
	parent.add_child(made)
	return made

func lamp(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var made := OmniLight3D.new()
	made.light_color = color
	made.light_energy = energy
	made.omni_range = reach
	made.shadow_enabled = false
	made.position = at
	parent.add_child(made)
	return made

## A thing standing at a spot of the world, its front (+z) towards `toward`.
func stand(at: Vector3, toward: Vector3, title: String) -> Node3D:
	var node := Node3D.new()
	node.name = title
	add_child(node)
	node.global_position = at
	var look := Vector2(toward.x - at.x, toward.z - at.z)
	if look.length() > 0.1:
		node.rotation.y = atan2(look.x, look.y)
	return node

## A body that stops whoever walks (and shots): a box of `size` round its own middle.
func solid(parent: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = size
	shape.shape = form
	body.add_child(shape)
	body.position = at
	parent.add_child(body)
	return body

## Free floor near a spot (as HiveAreaRun puts its things).
func floor_at(at: Vector3) -> Vector3:
	return HiveAreaRun.free_spot(map, at)

## A burst of sparks or of fire where something happens.
func puff(at: Vector3, color: Color, amount: int = 24, up: float = 2.0, life: float = 0.9) -> void:
	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 0.85
	sparks.amount = amount
	sparks.lifetime = life
	sparks.direction = Vector3.UP
	sparks.spread = 70.0
	sparks.initial_velocity_min = up * 0.5
	sparks.initial_velocity_max = up
	sparks.gravity = Vector3(0, -3.0, 0)
	sparks.scale_amount_min = 0.04
	sparks.scale_amount_max = 0.09
	var dot := SphereMesh.new()
	dot.radius = 0.5
	dot.height = 1.0
	dot.radial_segments = 6
	dot.rings = 3
	dot.material = mat(color, 4.0)
	sparks.mesh = dot
	add_child(sparks)
	sparks.global_position = at
	sparks.emitting = true
	get_tree().create_timer(life + 0.5, false).timeout.connect(sparks.queue_free)

## Somebody says a line (Radio cue) where the night has a director; nothing in the test room.
func say(cue: String) -> void:
	if testing or not Radio.LINES.has(cue):
		return
	var director: HiveDirector = game.hive
	if director != null and director.on:
		director.line(cue)

func squad(cue: String) -> void:
	if testing or not Radio.BARKS.has(cue):
		return
	var director: HiveDirector = game.hive
	if director != null and director.on:
		director.talk(cue)
