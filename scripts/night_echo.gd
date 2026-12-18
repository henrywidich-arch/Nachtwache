extends Node3D
## A local sighting. No physics body, navigation, enemy group, or shared random draws.
const FIGURE := preload("res://assets/models/boner.glb")
const KNOCK := preload("res://assets/sounds/hive_way_knock.wav")
const SCRAPE := preload("res://assets/sounds/hive_way_scrabble.wav")
const WOOD := preload("res://assets/sounds/step_wood_2.wav")
const GRASS := preload("res://assets/sounds/step_grass_1.wav")
var wait := 23.0
var quiet := 0.0
var walked := 0.0
var stopped := 0.0
var last := Vector3.INF
var cycle := 0
var figure: Node3D
var age := 0.0
var answer := -1.0
var behind := Vector3.ZERO
var nearby := false
var scan := 0.0
var stage := 0
var dice := RandomNumberGenerator.new()

static func sound(parent: Node3D, stream: AudioStream, at: Vector3, db: float, pitch: float, loop := false) -> AudioStreamPlayer3D:
	var ear := AudioStreamPlayer3D.new()
	ear.bus = "Field" if AudioServer.get_bus_index("Field") >= 0 else "Master"
	ear.stream = stream
	if loop and stream is AudioStreamWAV:
		var wave := stream.duplicate() as AudioStreamWAV
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wave.loop_begin = 0
		wave.loop_end = roundi(wave.get_length() * wave.mix_rate)
		ear.stream = wave
	else:
		ear.finished.connect(ear.queue_free)
	ear.unit_size = 4
	ear.max_distance = 22
	ear.volume_db = db
	ear.pitch_scale = pitch
	parent.add_child(ear)
	ear.global_position = at
	ear.play()
	return ear

static func shade(parent: Node3D) -> Node3D:
	var shape := FIGURE.instantiate() as Node3D
	parent.add_child(shape)
	var ink := ShaderMaterial.new()
	ink.shader = Shader.new()
	ink.shader.code = """
shader_type spatial;
render_mode unshaded;
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0), 3.0);
	ALBEDO = vec3(0.001,0.002,0.004) + vec3(0.055,0.088,0.115) * edge;
}
"""
	for part: MeshInstance3D in shape.find_children("*","MeshInstance3D",true,false):
		part.material_override = ink
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var clips := shape.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if clips != null and clips.has_animation("idle"):
		clips.play("idle")
		clips.seek(1.3, true)
		clips.speed_scale = 0.34
	return shape

func clear() -> void:
	if is_instance_valid(figure):
		figure.hide()
		figure.queue_free()
		figure = null
	answer = -1.0
	quiet = 0.0
	walked = 0.0
	last = Vector3.INF

# Find an actual visible floor patch off the centre of the view. Never project through walls.
func glimpse(cam: Camera3D, inside: bool) -> bool:
	var eye := cam.global_position
	var forward := -cam.global_basis.z
	forward.y = 0
	if forward.length_squared() < 0.35:
		return false
	var space := cam.get_world_3d().direct_space_state
	var first := -1 if dice.randf() < 0.5 else 1
	var angle := atan(tan(deg_to_rad(cam.fov * 0.5)) * cam.get_viewport().get_visible_rect().size.aspect() * 0.69)
	for i in 6:
		var dir := forward.normalized().rotated(Vector3.UP, angle * first * (1 if i % 2 == 0 else -1))
		var at := eye + dir * ((9.5 if inside else 19.0) - floorf(i / 2.0) * (2 if inside else 3))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at - Vector3.UP * 2.6, 1))
		if hit.is_empty() or hit.normal.y < 0.94 or eye.y - hit.position.y < 1.15:
			continue
		var floor_at: Vector3 = hit.position
		if not cam.is_position_in_frustum(floor_at + Vector3.UP * 1.4):
			continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, floor_at + Vector3.UP * 1.55, 1)).is_empty():
			continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(floor_at + Vector3.UP * 0.1, floor_at + Vector3.UP * 2, 1)).is_empty():
			continue
		figure = shade(self)
		figure.scale = Vector3.ONE * 1.12
		figure.global_position = floor_at
		figure.look_at(Vector3(eye.x, floor_at.y, eye.z), Vector3.UP, true)
		age = 0.0
		return true
	return false

func advance(game: Node3D, cam: Camera3D, delta: float, chapter: int, blocked: bool) -> void:
	if stage != chapter:
		stage = chapter
		if stage == 9:
			wait = 6.0
	if blocked or cam == null or not game.is_playing() or game.player.down or game.overlay != "" or game.sounds.hush:
		clear()
		return
	var here := cam.global_position
	scan -= delta
	if scan <= 0.0:
		scan = 0.6
		nearby = false
		for enemy in game.enemies.get_children():
			if enemy is Infected and not enemy.dead and here.distance_squared_to(enemy.global_position) < 225:
				nearby = true
				break
	if nearby:
		clear()
		return
	if last != Vector3.INF and last.distance_squared_to(here) > 16.0:
		clear()
	var moving := Vector2(game.player.velocity.x, game.player.velocity.z).length() > 0.8
	last = here
	if is_instance_valid(figure):
		age += delta
		var toward := (figure.global_position + Vector3.UP * 1.5 - here).normalized()
		var focus := -cam.global_basis.z.dot(toward)
		if age > 2.1 or focus > 0.962 or focus < 0.24:
			clear()
		return
	if answer >= 0.0:
		var old := answer
		answer += delta
		if old < 0.54 and answer >= 0.54:
			sound(self, WOOD if game.cabin.is_indoors(here) else GRASS, behind + cam.global_basis.x * 0.42, -7, 0.79)
		if answer > 1.65:
			sound(self, KNOCK, behind - cam.global_basis.x * 2.6, -12, 0.72)
			answer = -1.0
		return
	wait -= delta
	quiet += delta
	if moving:
		stopped = 0
		walked += delta
	else:
		stopped += delta
		if stopped > 1.1:
			walked = 0
	if wait > 0 or quiet < 3.0:
		return
	var inside: bool = game.cabin.is_indoors(here)
	if cycle % 3 == 1 and walked > 1.0 and stopped < 0.32:
		return
	if cycle % 3 == 1 and walked > 1.0:
		behind = here + cam.global_basis.z * 3.1 - Vector3.UP * 1.25
		sound(self, WOOD if inside else GRASS, behind, -5, 0.91)
		answer = 0
	elif cycle % 3 == 1 and wait > -12:
		return
	elif cycle % 3 == 0 and glimpse(cam, inside):
		sound(self, SCRAPE, figure.global_position + Vector3.UP, -6, 0.77)
	else:
		var side := 1.0 if dice.randf() > 0.5 else -1.0
		sound(self, KNOCK, here + cam.global_basis.x * side * 4.8 + Vector3.UP * 1.3, -9, 0.67)
	cycle += 1
	wait = dice.randf_range(31, 57) if stage != 9 else 19.0
