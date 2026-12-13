class_name HarvesterShell
extends Node3D
## A grenade from the harvester's launcher: it flies in a high arc to a place that was
## chosen when it was fired, and a ring on the ground shows from the first moment on where
## that is. A roof or a wall in its way sets it off earlier. On a co-op guest's machine it
## is only shown (`cosmetic`); the host's blast is the one that counts.

const PULL := 14.0
const RING := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
uniform float share = 0.0;
void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float r = length(at);
	float rim = smoothstep(0.9, 0.95, r) * smoothstep(1.0, 0.97, r);
	// A second ring closes in on the middle: when it gets there, the grenade does.
	float goal = mix(0.95, 0.04, share);
	float near = smoothstep(0.05, 0.0, abs(r - goal));
	float fill = step(r, 0.95) * 0.03;
	float beat = 0.75 + 0.25 * sin(TIME * 18.0);
	ALBEDO = vec3(1.0, 0.16, 0.05) * (rim * 1.2 + near * 0.9 + fill) * beat;
}
"""

var game: Node3D
var shooter: Node
var cosmetic := false
var from := Vector3.ZERO
var to := Vector3.ZERO
var flight := 1.5
var clock := 0.0
var start := Vector3.ZERO
var mark: MeshInstance3D
var paint: ShaderMaterial
var last := Vector3.ZERO
static var ring_shader: Shader

func _ready() -> void:
	global_position = from
	last = from
	start = Vector3((to.x - from.x) / flight, (to.y - from.y) / flight + PULL * flight * 0.5, (to.z - from.z) / flight)
	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.06
	mesh.height = 0.2
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("3c4630")
	metal.roughness = 0.5
	mesh.material = metal
	body.mesh = mesh
	body.rotation.x = PI / 2
	add_child(body)
	var spark := OmniLight3D.new()
	spark.light_color = Color(1.0, 0.45, 0.2)
	spark.light_energy = 1.8
	spark.omni_range = 3.5
	add_child(spark)
	var tail: CPUParticles3D = game.fx.rag_flame()
	add_child(tail)
	tail.emitting = true
	if ring_shader == null:
		ring_shader = Shader.new()
		ring_shader.code = RING
	paint = ShaderMaterial.new()
	paint.shader = ring_shader
	mark = MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE * float(Harvester.BLAST[0]) * 2.0
	mark.mesh = disc
	mark.material_override = paint
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.top_level = true
	add_child(mark)
	mark.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), to + Vector3.UP * 0.06)
	game.sounds.play_on("shell_flight", self)

func _physics_process(delta: float) -> void:
	clock += delta
	paint.set_shader_parameter("share", clampf(clock / flight, 0.0, 1.0))
	var at := from + start * clock + Vector3.DOWN * PULL * 0.5 * clock * clock
	var hit := {}
	if clock > 0.15:
		hit = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(last, at, 1))
	if hit.is_empty() and clock < flight:
		if at.distance_to(last) > 0.01:
			look_at_from_position(at, at + (at - last), Vector3.UP if absf((at - last).normalized().y) < 0.98 else Vector3.RIGHT)
		last = at
		return
	if not cosmetic:
		var centre: Vector3 = (hit.position if not hit.is_empty() else to) + Vector3.UP * 0.2
		game.explode(centre, Harvester.BLAST[0], Harvester.BLAST[1], Harvester.BLAST[2], "frag", shooter if is_instance_valid(shooter) else null)
	queue_free()
