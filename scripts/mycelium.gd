class_name Mycelium
extends Node3D
## (v1.02, Henry) What the Sporehost (Mutant) lets grow: mycelium across a doorway of the
## farmhouse, which nobody of the squad gets through until it is struck away, and mats of it
## on the floor, in which every step sticks. The infected walk through both. A blow, a shot,
## fire and blasts tear it; it withers by itself after a while.
## In a co-op match the host decides where it grows and what it still stands; a guest
## reports his blows (NetLink.ask_mycelium) and shows what comes of it (present).

## Bodies only the shots and blows of a survivor look for, and the one he walks against.
const LAYER := 1 << 10
const WALL := 1 << 11
## How many there are at once, how near a doorway must be to whoever seeds it, how far from
## each other they lie, seconds until they wither, and what they stand.
const MOST := 4
const NEAR := 11.0
const APART := 3.2
const LASTS := 75.0
const HEALTH := {"door": 130.0, "floor": 70.0}
const MAT := 1.7
## What is left of a survivor's pace in a mat.
const STICKS := 0.42
## It grows this long before it holds anybody.
const GROWS := 1.1
const PIECES := 6
const OUTDOORS := 3.4

var game: Node3D
## id -> {kind, at (Transform3D), wide, high, slot, health, age, root, pieces, body}
var patches: Dictionary = {}
var next_id := 1
static var flesh: ShaderMaterial
static var skin: ShaderMaterial
static var dot: StandardMaterial3D

const CODE := """shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx%s;
uniform vec3 pale : source_color = vec3(0.47, 0.42, 0.31);
uniform vec3 deep : source_color = vec3(0.2, 0.13, 0.08);
uniform float film = 0.0;
varying vec3 here;
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() {
	here = VERTEX;
	// It breathes.
	VERTEX += NORMAL * 0.006 * sin(TIME * 1.7 + VERTEX.x * 3.0 + VERTEX.y * 2.0);
}
void fragment() {
	float coarse = noise(here * 7.0);
	float fine = noise(here * 34.0);
	float vein = smoothstep(0.42, 0.5, noise(here * 11.0 + fine * 0.4)) * (1.0 - smoothstep(0.5, 0.58, noise(here * 11.0 + fine * 0.4)));
	ALBEDO = mix(deep, pale, clamp(coarse * 0.8 + fine * 0.45 - 0.15, 0.0, 1.0)) * COLOR.rgb;
	ALBEDO = mix(ALBEDO, pale * 1.15, vein * film);
	ROUGHNESS = mix(0.42, 0.85, fine);
	BACKLIGHT = pale * 0.25;
	EMISSION = pale * 0.012;
	if (film > 0.5) {
		float holes = smoothstep(0.3, 0.46, noise(here * 5.0 + 3.0) * 0.7 + fine * 0.3);
		ALPHA = clamp(holes * (0.5 + vein * 0.45 + coarse * 0.2), 0.0, 0.92);
	}
}
"""

static func _materials() -> void:
	if flesh != null:
		return
	for thin in [false, true]:
		var shader := Shader.new()
		shader.code = CODE % (", blend_mix, depth_prepass_alpha" if thin else "")
		if not thin:
			shader.code = shader.code.replace("\tif (film > 0.5) {\n\t\tfloat holes = smoothstep(0.3, 0.46, noise(here * 5.0 + 3.0) * 0.7 + fine * 0.3);\n\t\tALPHA = clamp(holes * (0.5 + vein * 0.45 + coarse * 0.2), 0.0, 0.92);\n\t}\n", "")
		var paint := ShaderMaterial.new()
		paint.shader = shader
		paint.set_shader_parameter("film", 1.0 if thin else 0.0)
		if thin:
			skin = paint
		else:
			flesh = paint

func clear() -> void:
	for id in patches:
		if is_instance_valid(patches[id].root):
			patches[id].root.queue_free()
	patches.clear()

# ---------------------------------------------------------------- where it grows (host)

func _doors() -> Array:
	if not game.farm_events.on_farm() or game.boards.slots.is_empty():
		return []
	var out: Array = []
	for number in range(game.boards.slots.size()):
		var slot: Dictionary = game.boards.slots[number]
		if int(slot.most) == 0 or slot.has("stair") or game.boards._shut(slot) or not game.boards._there(slot) or game.boards.count(number) > 0:
			continue
		if patches.values().any(func(patch: Dictionary) -> bool: return int(patch.slot) == number):
			continue
		out.append(number)
	return out

## The free doorway nearest to a place (-1: none near enough).
func _door_near(at: Vector3) -> int:
	var best := -1
	var gap := NEAR
	for number: int in _doors():
		var slot: Dictionary = game.boards.slots[number]
		var here: Vector3 = (slot.frame as Transform3D).origin
		if absf(here.y - at.y) < 1.5 and here.distance_to(at) < gap and not game.boards._occupied(slot):
			gap = here.distance_to(at)
			best = number
	return best

## Whether a Sporehost has something to seed here.
func wanted(_by: Infected, _target: Vector3) -> bool:
	return patches.size() < MOST

## The spores of `by` have burst: they take root in the next doorway, or on the floor
## between it and its prey.
func seed_by(by: Infected, target: Vector3) -> void:
	if game.net.joined or patches.size() >= MOST:
		return
	var door := _door_near(by.global_position)
	if door >= 0 and randf() < 0.75:
		grow_door(door)
		return
	var way: PackedVector3Array = game.cabin.path_between(by.global_position, target)
	for attempt in range(6):
		var spot := by.global_position + Vector3(randf_range(-3.0, 3.0), 0, randf_range(-3.0, 3.0))
		if way.size() > 4:
			# (Inside the house first, if its way leads there.)
			var within := Array(way.slice(3, -1)).filter(func(step: Vector3) -> bool: return game.cabin.is_indoors(step))
			spot = within.pick_random() if attempt < 4 and not within.is_empty() else way[clampi(randi_range(3, 12), 0, way.size() - 2)]
		if game.cabin.has_method("on_stairs") and game.cabin.on_stairs(spot):
			continue
		if grow_floor(spot):
			return

func grow_door(number: int) -> int:
	var slot: Dictionary = game.boards.slots[number]
	var frame: Transform3D = slot.frame
	return _plant("door", frame * Transform3D(Basis.IDENTITY, Vector3(0, 0, -float(slot.mid))), float(slot.wide), float(slot.high), number)

func grow_floor(at: Vector3) -> bool:
	for id in patches:
		if (patches[id].at as Transform3D).origin.distance_to(at) < APART:
			return false
	return _plant("floor", Transform3D(Basis(Vector3.UP, randf() * TAU), game.fx.floor_below(at + Vector3(0, 0.8, 0))), MAT * 2.0, 0.2, -1) > 0

func _plant(kind: String, at: Transform3D, wide: float, high: float, slot: int) -> int:
	var id := next_id
	next_id += 1
	_emit("grow", [id, kind, at, wide, high, slot, 0.0, float(HEALTH[kind])])
	return id

# ---------------------------------------------------------------- what tears it

func _emit(event: String, args: Array) -> void:
	game.net.send_mycelium(event, args)
	present(event, args)

## A patch takes `harm` (on a guest's machine: he tells the host).
func hurt(id: int, harm: float) -> void:
	if not patches.has(id) or harm <= 0.0:
		return
	if game.net.joined:
		game.net.ask_mycelium(id, harm)
		return
	var left := float(patches[id].health) - harm
	_emit("torn" if left > 0.0 else "gone", [id, left])

## A shot along a line: the mycelium it passes through on its way is torn; it flies on.
func shot(from: Vector3, to: Vector3, harm: float) -> void:
	if patches.is_empty():
		return
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, LAYER))
	if not hit.is_empty():
		game.fx.dust(hit.position, hit.normal)
		hurt(int((hit.collider as Node).get_meta("mycelium")), harm)

## A blow: returns how many it struck (for the sound and the feel of the blow).
func struck(origin: Vector3, ahead: Vector3, reach: float, harm: float) -> int:
	var count := 0
	for id: int in patches.keys():
		var patch: Dictionary = patches[id]
		var here: Vector3 = (patch.at as Transform3D).affine_inverse() * origin
		var near := Vector3(clampf(here.x, -float(patch.wide) * 0.5, float(patch.wide) * 0.5), clampf(here.y, 0.0, float(patch.high)), 0.0)
		if str(patch.kind) == "floor":
			near = Vector3(here.x, 0.0, here.z).limit_length(MAT)
		var to: Vector3 = (patch.at as Transform3D) * near - origin
		var flat := Vector3(to.x, 0, to.z)
		if absf(to.y) > 2.2 or flat.length() > reach + 0.2 or (flat.length() > 0.6 and flat.normalized().dot(Vector3(ahead.x, 0, ahead.z).normalized()) < 0.4):
			continue
		count += 1
		game.sounds.play_at("squish", origin + to, 0.0, 1.15)
		hurt(id, maxf(harm, 45.0))
	return count

func blast(center: Vector3, radius: float, harm: float) -> void:
	if game.net.joined:
		return
	for id: int in patches.keys():
		var gap := ((patches[id].at as Transform3D) * Vector3(0, float(patches[id].high) * 0.5, 0)).distance_to(center)
		if gap < radius + 0.8:
			hurt(id, harm)

func burn(from: Vector3, ahead: Vector3, reach: float, harm: float) -> void:
	shot(from, from + ahead * reach, harm)

## What is left of the pace of somebody who walks here.
func hold(at: Vector3) -> float:
	for id in patches:
		var patch: Dictionary = patches[id]
		if str(patch.kind) != "floor" or float(patch.age) < GROWS:
			continue
		var middle: Vector3 = (patch.at as Transform3D).origin
		if absf(at.y - middle.y) < 0.6 and Vector2(at.x - middle.x, at.z - middle.z).length() < MAT * 0.92:
			return STICKS
	return 1.0

# ---------------------------------------------------------------- what everybody sees

func present(event: String, args: Array) -> void:
	match event:
		"grow":
			_show(args)
		"torn":
			var patch: Dictionary = patches.get(int(args[0]), {})
			if not patch.is_empty():
				patch.health = float(args[1])
				_tear(patch)
		"gone":
			_drop(int(args[0]))
		"state":
			clear()
			for entry: Array in args:
				_show(entry)

func export_state() -> Array:
	var out: Array = []
	for id in patches:
		var patch: Dictionary = patches[id]
		out.append([id, patch.kind, patch.at, patch.wide, patch.high, patch.slot, patch.age, patch.health])
	return out

func _physics_process(delta: float) -> void:
	if patches.is_empty() or not game.is_playing():
		return
	for id: int in patches.keys():
		var patch: Dictionary = patches[id]
		patch.age = float(patch.age) + delta
		var grown := clampf(float(patch.age) / GROWS, 0.0, 1.0)
		if grown < 1.0 or not bool(patch.grown):
			_grow(patch, grown)
			if grown >= 1.0 and not _stands_in(patch):
				patch.grown = true
				# (Not round somebody who stands in it.)
				if str(patch.kind) == "door":
					(patch.body as StaticBody3D).collision_layer = LAYER | WALL
		if float(patch.age) > LASTS and not game.net.joined:
			_emit("gone", [id, 0.0])

## Whether the survivor of this machine stands where it wants to close up.
func _stands_in(patch: Dictionary) -> bool:
	if str(patch.kind) != "door":
		return false
	var here: Vector3 = (patch.at as Transform3D).affine_inverse() * (game.player as Node3D).global_position
	return absf(here.x) < float(patch.wide) * 0.5 + 0.35 and absf(here.z) < 0.55 and absf(here.y) < 1.6

func _grow(patch: Dictionary, share: float) -> void:
	for piece: Node3D in patch.pieces:
		var late := float(piece.get_index()) / PIECES * 0.35
		var s := smoothstep(late, late + 0.65, share)
		piece.scale = Vector3(s, s, maxf(0.05, s)) if str(patch.kind) == "door" else Vector3(s, maxf(0.05, s) * float(patch.tall), s)

func _show(args: Array) -> void:
	var id := int(args[0])
	if patches.has(id):
		return
	_materials()
	next_id = maxi(next_id, id + 1)
	var root := Node3D.new()
	root.name = "Patch_%d" % id
	add_child(root)
	root.global_transform = args[2]
	var patch := {"kind": str(args[1]), "at": args[2], "wide": float(args[3]), "high": float(args[4]), "slot": int(args[5]), "age": float(args[6]), "health": float(args[7]), "root": root, "pieces": [], "grown": false, "tall": 1.0}
	if patch.kind == "floor" and not game.cabin.is_indoors((args[2] as Transform3D).origin):
		# In the yard it has to stand out of the grass.
		patch.tall = OUTDOORS
	var dice := RandomNumberGenerator.new()
	dice.seed = 9107 + id * 31
	var body := StaticBody3D.new()
	body.collision_layer = LAYER
	body.collision_mask = 0
	body.set_meta("mycelium", id)
	var shape := CollisionShape3D.new()
	if patch.kind == "door":
		var box := BoxShape3D.new()
		box.size = Vector3(patch.wide, patch.high, 0.3)
		shape.shape = box
		shape.position.y = patch.high * 0.5
		patch.pieces = _web(root, patch.wide, patch.high, dice)
	else:
		var drum := CylinderShape3D.new()
		drum.radius = MAT
		drum.height = 0.24
		shape.shape = drum
		shape.position.y = 0.12
		patch.pieces = _mat(root, dice)
	body.add_child(shape)
	root.add_child(body)
	patch["body"] = body
	patches[id] = patch
	_grow(patch, clampf(float(patch.age) / GROWS, 0.0, 1.0))
	if float(patch.age) < GROWS:
		game.sounds.play_at("squish", root.global_position + Vector3.UP, 3.0, 0.6)
	_tear(patch, true)
	# A little light of its own, so that nobody runs into it blindly.
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.85, 0.75, 0.5)
	glow.light_energy = 0.3
	glow.omni_range = 2.4
	glow.shadow_enabled = false
	glow.position = Vector3(0, patch.high * 0.5 + 0.3, 0.6 if patch.kind == "door" else 0.0)
	root.add_child(glow)

## As much of it is still there as it still stands.
func _tear(patch: Dictionary, quiet: bool = false) -> void:
	var left := ceili(clampf(float(patch.health) / float(HEALTH[patch.kind]), 0.0, 1.0) * PIECES)
	var pieces: Array = patch.pieces
	for k in range(pieces.size()):
		var piece: Node3D = pieces[k]
		if k >= left and piece.visible:
			piece.hide()
			if not quiet:
				_shreds((piece.global_transform as Transform3D) * (piece.get_meta("middle") as Vector3), 10)

func _drop(id: int) -> void:
	var patch: Dictionary = patches.get(id, {})
	if patch.is_empty():
		return
	patches.erase(id)
	var root: Node3D = patch.root
	if not is_instance_valid(root):
		return
	game.sounds.play_at("splat", root.global_position + Vector3.UP, 4.0, 0.8)
	for piece: Node3D in patch.pieces:
		if piece.visible:
			_shreds(piece.global_transform * (piece.get_meta("middle") as Vector3), 8)
	root.queue_free()

## Torn bits that fall, and a little dust of spores.
func _shreds(at: Vector3, many: int) -> void:
	var bits := CPUParticles3D.new()
	var lump := SphereMesh.new()
	lump.radius = 0.05
	lump.height = 0.07
	lump.radial_segments = 6
	lump.rings = 3
	lump.material = flesh
	bits.mesh = lump
	bits.one_shot = true
	bits.explosiveness = 1.0
	bits.amount = many
	bits.lifetime = 0.9
	bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bits.emission_sphere_radius = 0.3
	bits.spread = 180.0
	bits.initial_velocity_min = 0.6
	bits.initial_velocity_max = 2.4
	bits.gravity = Vector3(0, -8.0, 0)
	bits.scale_amount_min = 0.5
	bits.scale_amount_max = 1.7
	game.fx.transient.add_child(bits)
	bits.global_position = at
	get_tree().create_timer(1.2, false).timeout.connect(bits.queue_free)

## A cloud of spores that flies off a body: many fine motes and a soft haze.
static func puff(at_game: Node3D, at: Vector3, reach: float) -> void:
	if dot == null:
		dot = StandardMaterial3D.new()
		dot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dot.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		# (Without it every mote is a metre wide.)
		dot.billboard_keep_scale = true
		dot.albedo_texture = at_game.fx.soft_texture
		dot.vertex_color_use_as_albedo = true
	for fine in [true, false]:
		var motes := CPUParticles3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		quad.material = dot
		motes.mesh = quad
		motes.one_shot = true
		motes.explosiveness = 0.92
		motes.amount = 130 if fine else 18
		motes.lifetime = 2.6
		motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		motes.emission_sphere_radius = 0.35
		motes.spread = 180.0
		motes.initial_velocity_min = reach * 0.25
		motes.initial_velocity_max = reach * 0.75
		motes.damping_min = reach * 0.25
		motes.damping_max = reach * 0.4
		motes.gravity = Vector3(0, -0.25, 0)
		motes.scale_amount_min = 0.04 if fine else 1.0
		motes.scale_amount_max = 0.1 if fine else 2.2
		motes.color = Color(0.4, 0.34, 0.2, 0.7) if fine else Color(0.2, 0.18, 0.11, 0.34)
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 1))
		fade.set_color(1, Color(1, 1, 1, 0))
		motes.color_ramp = fade
		at_game.fx.transient.add_child(motes)
		motes.global_position = at
		at_game.get_tree().create_timer(3.0, false).timeout.connect(motes.queue_free)

# ---------------------------------------------------------------- its shape

## A strand: a bent, knotty cord between two points.
static func _cord(tool: SurfaceTool, a: Vector3, b: Vector3, thick: float, sag: Vector3, dice: RandomNumberGenerator) -> void:
	const RINGS := 9
	const SIDES := 5
	var rings: Array = []
	var knots := dice.randf() * TAU
	for i in range(RINGS + 1):
		var t := i / float(RINGS)
		var at := a.lerp(b, t) + sag * 4.0 * t * (1.0 - t)
		if i > 0 and i < RINGS:
			at += Vector3(dice.randf_range(-1, 1), dice.randf_range(-1, 1), dice.randf_range(-1, 1)) * thick * 0.9
		# Thick where it holds on, thin in the middle.
		var girth := thick * (0.55 + 0.9 * pow(absf(t - 0.5) * 2.0, 1.6)) * (1.0 + 0.25 * sin(knots + t * 17.0))
		rings.append([at, girth])
	var along := (b - a).normalized()
	var side := along.cross(Vector3.FORWARD if absf(along.z) < 0.8 else Vector3.UP).normalized()
	var up := along.cross(side)
	var shade := dice.randf_range(0.7, 1.1)
	tool.set_color(Color(shade, shade, shade))
	for i in range(RINGS):
		for k in range(SIDES):
			var corners: Array = []
			for pick: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var angle := TAU * (int(pick[1]) % SIDES) / SIDES
				var out := side * cos(angle) + up * sin(angle)
				corners.append([(rings[pick[0]][0] as Vector3) + out * float(rings[pick[0]][1]), out])
			for order: int in [0, 1, 2, 0, 2, 3]:
				tool.set_normal(corners[order][1])
				tool.add_vertex(corners[order][0])

static func _lump(tool: SurfaceTool, at: Vector3, size: Vector3, dice: RandomNumberGenerator) -> void:
	const ROWS := 5
	const SIDES := 8
	var shade := dice.randf_range(0.6, 1.15)
	tool.set_color(Color(shade, shade * 0.96, shade * 0.88))
	var turn := dice.randf() * TAU
	var place := func(row: int, k: int) -> Vector3:
		var v := PI * row / ROWS
		var u := TAU * (k % SIDES) / SIDES + turn
		return Vector3(sin(v) * cos(u), cos(v), sin(v) * sin(u)) * (1.0 + 0.16 * sin(u * 3.0 + turn) * sin(v))
	for row in range(ROWS):
		for k in range(SIDES):
			var corners: Array = [place.call(row, k), place.call(row + 1, k), place.call(row + 1, k + 1), place.call(row, k + 1)]
			for order: int in [0, 1, 2, 0, 2, 3]:
				tool.set_normal((corners[order] as Vector3).normalized())
				tool.add_vertex(at + (corners[order] as Vector3) * size)

## A small cap on a stalk.
static func _cap(tool: SurfaceTool, at: Vector3, up: Vector3, size: float, dice: RandomNumberGenerator) -> void:
	_cord(tool, at, at + up * size * 2.2, size * 0.28, Vector3.ZERO, dice)
	_lump(tool, at + up * size * 2.2, Vector3(size, size * 0.55, size), dice)

static func _piece(root: Node3D, solid: SurfaceTool, film: SurfaceTool, middle: Vector3) -> Node3D:
	var node := MeshInstance3D.new()
	node.mesh = solid.commit()
	node.material_override = flesh
	node.set_meta("middle", middle)
	root.add_child(node)
	if film != null:
		var sheet := MeshInstance3D.new()
		sheet.mesh = film.commit()
		sheet.material_override = skin
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(sheet)
	return node

## The web across a doorway, in PIECES bundles: cords from frame to frame through a knot of
## its own, films between them, lumps and caps where they hold on.
static func _web(root: Node3D, wide: float, high: float, dice: RandomNumberGenerator) -> Array:
	var out: Array = []
	var rim := func(share: float) -> Vector3:
		# Once round the frame, from the left foot over the lintel to the right foot, and back
		# along the threshold.
		var length := high * 2.0 + wide * 2.0
		var at := fposmod(share, 1.0) * length
		if at < high:
			return Vector3(-wide * 0.5, at, 0)
		at -= high
		if at < wide:
			return Vector3(-wide * 0.5 + at, high, 0)
		at -= wide
		if at < high:
			return Vector3(wide * 0.5, high - at, 0)
		return Vector3(wide * 0.5 - (at - high), 0.02, 0)
	for k in range(PIECES):
		var solid := SurfaceTool.new()
		solid.begin(Mesh.PRIMITIVE_TRIANGLES)
		var film := SurfaceTool.new()
		film.begin(Mesh.PRIMITIVE_TRIANGLES)
		var column := k % 2
		var row := k / 2
		var knot := Vector3((column - 0.5) * wide * 0.5 + dice.randf_range(-0.12, 0.12) * wide, high * (0.2 + 0.3 * row) + dice.randf_range(-0.1, 0.1), dice.randf_range(-0.07, 0.07))
		var start := atan2(knot.y - high * 0.5, knot.x) / TAU
		var ends: Array = []
		for i in range(9):
			var anchor: Vector3 = rim.call(i / 9.0 + dice.randf_range(-0.05, 0.05) + start)
			anchor.z = dice.randf_range(-0.12, 0.12)
			ends.append(anchor)
			# (The far ones only now and then: the bundle belongs to its own corner.)
			var far := anchor.distance_to(knot) > wide * 0.75
			if not far or i % 3 == 0:
				_cord(solid, anchor, knot, dice.randf_range(0.014, 0.034) * (0.7 if far else 1.0), Vector3(0, -dice.randf_range(0.02, 0.12), dice.randf_range(-0.06, 0.06)), dice)
				_lump(solid, anchor, Vector3(dice.randf_range(0.06, 0.15), dice.randf_range(0.08, 0.2), dice.randf_range(0.05, 0.1)), dice)
				if dice.randf() < 0.45:
					_cap(solid, anchor, Vector3(-signf(anchor.x) * 0.5, 0.6, dice.randf_range(-0.7, 0.7)).normalized(), dice.randf_range(0.03, 0.065), dice)
		_lump(solid, knot, Vector3(0.1, 0.12, 0.07) * dice.randf_range(0.8, 1.5), dice)
		film.set_color(Color.WHITE)
		film.set_normal(Vector3.BACK)
		for i in range(ends.size()):
			var a: Vector3 = ends[i]
			var b: Vector3 = ends[(i + 1) % ends.size()]
			if a.distance_to(knot) > wide * 0.85 or b.distance_to(knot) > wide * 0.85 or a.distance_to(b) > wide:
				continue
			# Drawn in between the two cords, as skin is.
			var inward := a.lerp(b, 0.5).lerp(knot, 0.22)
			for triangle: Array in [[a, inward, knot], [inward, b, knot]]:
				for corner: Vector3 in triangle:
					film.add_vertex(corner)
		out.append(_piece(root, solid, film, knot))
	return out

## The mat on the floor, in PIECES sectors: creeping cords, lumps, a colony of caps.
static func _mat(root: Node3D, dice: RandomNumberGenerator) -> Array:
	var out: Array = []
	for k in range(PIECES):
		var solid := SurfaceTool.new()
		solid.begin(Mesh.PRIMITIVE_TRIANGLES)
		var film := SurfaceTool.new()
		film.begin(Mesh.PRIMITIVE_TRIANGLES)
		var middle := TAU * k / PIECES
		var tips: Array = []
		for i in range(6):
			var angle := middle + (i - 2.5) * TAU / PIECES / 5.0 + dice.randf_range(-0.06, 0.06)
			var reach := MAT * dice.randf_range(0.72, 1.05)
			var bend := Vector3(-sin(angle), 0, cos(angle)) * dice.randf_range(-0.18, 0.18)
			var tip := Vector3(cos(angle), 0, sin(angle)) * reach + Vector3(0, 0.008, 0)
			tips.append(tip)
			_cord(solid, tip, Vector3(cos(angle), 0, sin(angle)) * 0.1 + Vector3(0, 0.04, 0), dice.randf_range(0.018, 0.045), bend + Vector3(0, 0.03, 0), dice)
			for side in range(2):
				var at := tip * dice.randf_range(0.35, 0.75)
				var off := angle + dice.randf_range(0.5, 1.0) * (1.0 if side == 0 else -1.0)
				_cord(solid, at + Vector3(cos(off), 0, sin(off)) * dice.randf_range(0.25, 0.5), at + Vector3(0, 0.02, 0), dice.randf_range(0.01, 0.02), Vector3(0, 0.03, 0), dice)
		for i in range(5):
			var angle := middle + dice.randf_range(-0.5, 0.5)
			var at := Vector3(cos(angle), 0, sin(angle)) * dice.randf_range(0.15, 0.9) * MAT
			_lump(solid, at, Vector3(dice.randf_range(0.07, 0.2), dice.randf_range(0.04, 0.11), dice.randf_range(0.07, 0.2)), dice)
			_cap(solid, at + Vector3(dice.randf_range(-0.1, 0.1), 0.03, dice.randf_range(-0.1, 0.1)), Vector3(dice.randf_range(-0.35, 0.35), 1, dice.randf_range(-0.35, 0.35)).normalized(), dice.randf_range(0.025, 0.075), dice)
		film.set_color(Color.WHITE)
		film.set_normal(Vector3.UP)
		for i in range(tips.size() - 1):
			for corner: Vector3 in [Vector3(0, 0.03, 0), (tips[i] as Vector3) * 0.93 + Vector3(0, 0.012, 0), (tips[i + 1] as Vector3) * 0.93 + Vector3(0, 0.012, 0)]:
				film.add_vertex(corner)
		out.append(_piece(root, solid, film, Vector3(cos(middle), 0, sin(middle)) * MAT * 0.5 + Vector3(0, 0.1, 0)))
	return out

## Growths on the head, the shoulders and the back of a body the spores have taken.
static func overgrow(body: InfectedVisual) -> void:
	if body.skeleton == null or not body.rig.has("arms") or body.skeleton.has_node("Pilz"):
		return
	_materials()
	var dice := RandomNumberGenerator.new()
	dice.randomize()
	var spine: Array = body.rig.spine
	var places := [[int(body.rig.head.index), 0.1, 0.09], [int(spine[spine.size() - 1].index), 0.2, 0.15], [int(body.rig.arms[dice.randi() % 2].upper.index), 0.08, 0.08]]
	for k in range(places.size()):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var size := 1.0 / body.model_scale
		var reach := float(places[k][1]) * size
		for i in range(7):
			# (Model space: the body looks along +Z, the growths sit on top and behind.)
			var way := Vector3(dice.randf_range(-1, 1), dice.randf_range(0.1, 1), dice.randf_range(-1, 0.25)).normalized()
			var at := way * reach + (Vector3(0, 0.07 * size, 0) if k == 0 else Vector3.ZERO)
			_lump(tool, at * 0.9, Vector3.ONE * dice.randf_range(0.025, 0.055) * size, dice)
			_cap(tool, at, way, dice.randf_range(0.02, 0.042) * size, dice)
		var hold := BoneAttachment3D.new()
		hold.name = "Pilz" if k == 0 else "Pilz%d" % k
		body.skeleton.add_child(hold)
		hold.bone_idx = int(places[k][0])
		var node := MeshInstance3D.new()
		node.mesh = tool.commit()
		node.material_override = flesh
		# The mesh is built upright; the bone has its own rest.
		node.basis = body.skeleton.get_bone_global_rest(hold.bone_idx).basis.orthonormalized().inverse()
		hold.add_child(node)
