class_name MonkeyStone
extends Node3D
## A stone thrown by a monkey (Monkey, the red-faced kind): it flies in an arc and hurts
## whom it hits. Only the host's stone (`real`) hurts; a co-op guest sees a copy.

const GRAVITY := 9.8
const LIFE := 4.0
const REACH := 0.55

var game: Node3D
var velocity := Vector3.ZERO
var real := true
var harm := 10.0
var thrower: Node3D
var life := LIFE

static var look: StandardMaterial3D
static var shape: SphereMesh

static func launch(game_node: Node3D, from: Vector3, target: Vector3, speed: float, hurts: bool, by: Node3D) -> MonkeyStone:
	var stone := MonkeyStone.new()
	stone.game = game_node
	stone.real = hurts
	stone.thrower = by
	var flat := Vector3(target.x - from.x, 0, target.z - from.z)
	var t := clampf(flat.length() / speed, 0.25, 1.6)
	stone.velocity = (target - from) / t + Vector3.UP * 0.5 * GRAVITY * t
	if look == null:
		look = StandardMaterial3D.new()
		look.albedo_color = Color(0.42, 0.4, 0.36)
		look.roughness = 0.95
		shape = SphereMesh.new()
		shape.radius = 0.07
		shape.height = 0.13
		shape.radial_segments = 8
		shape.rings = 4
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.material_override = look
	stone.add_child(mesh)
	game_node.add_child(stone)
	stone.global_position = from
	return stone

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var from := global_position
	velocity.y -= GRAVITY * delta
	var to := from + velocity * delta
	rotation += Vector3(7.0, 5.0, 3.0) * delta
	if real:
		for body in game.survivors:
			var one := body as Node3D
			if not is_instance_valid(one) or not one.has_method("is_targetable") or not one.call("is_targetable"):
				continue
			var chest := one.global_position + Vector3(0, 1.0, 0)
			if Geometry3D.get_closest_point_to_segment(chest, from, to).distance_to(chest) < REACH + 0.25:
				one.call("receive_damage", harm, from, "", "special")
				game.sounds.play_at("thud", chest, -4.0, 1.6)
				if one == game.player:
					game.player.shake_from(from, 0.3, 4.0)
				queue_free()
				return
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		game.fx.dust(hit.position, hit.normal)
		game.sounds.play_at("thud", hit.position, -10.0, 1.8)
		queue_free()
		return
	global_position = to
