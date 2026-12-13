class_name NpcVisual
extends Node3D
## Somebody who only stands there: the shopkeeper behind her counter, Nadja behind the
## glass. The body plays one of three standing clips (breathing, talking, looking about
## nervously); on top of that the head follows whoever comes near. The model faces +Z.
## (v0.99) The shopkeeper has more to do: between the rounds she leans on the counter,
## wipes it or stretches, when a round begins she ducks under it, and she comes up again
## when the round is over. She goes by the map's shop_open alone, so both players of a
## co-op match see it without a word over the net.

## Recorded on Scorpion's rig, like the soldiers' newer moves.
const CLIPS := {
	"idle": {"file": "npc_idle", "loop": true},
	"talk": {"file": "npc_talk", "loop": true},
	"nervous": {"file": "npc_nervous", "loop": true}
}
## What the shopkeeper does at her counter: made with Meshy (text to motion) and recorded
## on a Mixamo skeleton of its own, which lies in the first of the files. While she
## hides she sits on the floor; "peek" has her ears over the edge of the counter.
const SHOP_RIG := "res://assets/models/mixamo/npc_shop_lean.fbx"
const SHOP_CLIPS := {
	"lean": {"file": "npc_shop_lean", "rooted": true},
	"wipe": {"file": "npc_shop_wipe", "rooted": true},
	"stretch": {"file": "npc_shop_stretch", "rooted": true},
	"duck": {"file": "npc_shop_duck", "start": 0.2, "end": 1.6, "rooted": true},
	"hide": {"file": "npc_shop_sit", "start": 0.3, "end": 7.7, "rooted": true, "loop": true},
	"peek": {"file": "npc_shop_hide", "start": 0.6, "end": 5.0, "rooted": true},
	"rise": {"file": "npc_shop_rise", "rooted": true}
}
## Her round of things between the rounds, and what she does with a customer in front of her.
const ROUTINE := ["lean", "idle", "wipe", "lean", "stretch", "idle", "lean", "nervous"]
const SERVING := ["lean", "talk"]
## How far back from the counter she goes for the crouch (her knees need the room).
const STEP_BACK := 0.2
## From how near somebody counts as a customer.
const CUSTOMER := 2.6
## How far the head turns towards a visitor, and from how far away it notices one.
const HEAD_TURN := 0.75
const HEAD_NOD := 0.3
const NOTICE := 7.0

static var sampled: Dictionary = {}
static var shop_sampled: Dictionary = {}
static var libraries: Dictionary = {}

var game: Node3D
## A look from SoldierVisual.LOOKS: model, textures and height.
var look := "shopkeeper"
## The clip it plays; change it with act().
var clip := "idle"
var skeleton: Skeleton3D
var player: AnimationPlayer
var head := -1
## The shopkeeper: whether she minds the counter, what she is at ("up", "duck", "hide",
## "rise"), for how long still, her place in ROUTINE, and whether she serves somebody.
var keeper := false
var stage := "up"
var left := 0.0
var step := 0
var serving := false
var turn := 0.0
var nod := 0.0

func _ready() -> void:
	var config: Dictionary = SoldierVisual.LOOKS[look]
	var model := (config.scene as PackedScene).instantiate() as Node3D
	model.scale = Vector3.ONE * (float(config.height) / float(config.source_height))
	add_child(model)
	skeleton = InfectedVisual._find(model, "Skeleton3D") as Skeleton3D
	var mesh := InfectedVisual._find(model, "MeshInstance3D") as MeshInstance3D
	var bundled := InfectedVisual._find(model, "AnimationPlayer")
	if bundled != null:
		bundled.free()
	var base: String = config.textures
	var skin := StandardMaterial3D.new()
	skin.albedo_texture = load(base + ("diffuse.png" if ResourceLoader.exists(base + "diffuse.png") else "diffuse.jpg"))
	skin.normal_enabled = true
	skin.normal_texture = load(base + "normal.png")
	skin.roughness_texture = load(base + "roughness.png")
	skin.metallic = 1.0
	skin.metallic_texture = load(base + "metallic.png")
	mesh.material_override = skin
	if sampled.is_empty():
		sampled = InfectedVisual.sample(SoldierVisual.SCORPION_RIG, CLIPS)
	if not libraries.has(look):
		libraries[look] = InfectedVisual._bake(skeleton, InfectedVisual._analyse(skeleton), "", sampled)
		if look == "shopkeeper":
			if shop_sampled.is_empty():
				shop_sampled = InfectedVisual.sample(SHOP_RIG, SHOP_CLIPS)
			var more: AnimationLibrary = InfectedVisual._bake(skeleton, InfectedVisual._analyse(skeleton), "", shop_sampled)
			for id in more.get_animation_list():
				if not (libraries[look] as AnimationLibrary).has_animation(id):
					(libraries[look] as AnimationLibrary).add_animation(id, more.get_animation(id))
			(libraries[look] as AnimationLibrary).get_animation("hide").loop_mode = Animation.LOOP_PINGPONG
	player = AnimationPlayer.new()
	player.name = "Body"
	skeleton.get_parent().add_child(player)
	# Advanced by hand, so that the head can be turned on top of the clip.
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.add_animation_library("", libraries[look])
	player.play(clip)
	player.seek(randf() * player.current_animation_length, true)
	head = skeleton.find_bone("head")
	keeper = look == "shopkeeper" and game != null
	if keeper:
		# She goes on moving while the shop's menu has stopped the game (see _process).
		process_mode = Node.PROCESS_MODE_ALWAYS
		_play("lean", 0.0)

## Changes what the body does: "idle", "talk" or "nervous".
func act(what: String) -> void:
	if what != clip and CLIPS.has(what):
		clip = what
		player.play(what, 0.5)

## Plays a clip of the shopkeeper's from its start; `left` runs out shortly before its end,
## so that the next one is blended in while it still moves.
func _play(what: String, blend: float = 0.45) -> void:
	if what == clip and player.is_playing():
		player.stop(true)
	clip = what
	player.play(what, blend)
	player.seek(0.0, true)
	left = player.get_animation(what).length - 0.4

## The shopkeeper's day: customers, her routine, and the hiding place under the counter.
func _keep_shop(delta: float) -> void:
	var map: Node3D = game.cabin
	var open: bool = map.shop_open
	if open != (stage in ["up", "rise"]):
		if map.shop_at_once:
			stage = "up" if open else "hide"
			_play("lean" if open else "hide", 0.0)
		else:
			stage = "rise" if open else "duck"
			_play(stage, 0.25 if stage == "duck" else 0.4)
		return
	left -= delta
	position.z = move_toward(position.z, CabinMap.KEEPER.z - (0.0 if stage == "up" else STEP_BACK), delta * 0.45)
	match stage:
		"duck":
			if left <= 0.25:
				stage = "hide"
				_play("hide", 0.5)
				left = randf_range(9.0, 16.0)
		"hide":
			if left <= 0.0:
				_play("peek" if clip == "hide" else "hide", 0.6)
				if clip == "hide":
					left = randf_range(12.0, 24.0)
		"rise":
			if left <= 0.0:
				stage = "up"
				_play("lean", 0.6)
		_:
			var near: bool = is_instance_valid(game.player) and game.player.global_position.distance_to(global_position) < CUSTOMER
			# Somebody steps up: whatever else she was at, she turns to the customer.
			var called: bool = near and not serving and not SERVING.has(clip)
			serving = near
			if left <= 0.0 or called:
				step += 1
				var what: String = SERVING[step % SERVING.size()] if near else ROUTINE[step % ROUTINE.size()]
				_play(what, 0.6)

func _process(delta: float) -> void:
	if keeper:
		if not is_visible_in_tree() or (get_tree().paused and game.state != "shop"):
			return
		_keep_shop(delta)
	player.advance(delta)
	# Where to look: at the nearest visitor, otherwise wherever the clip looks.
	var want_turn := 0.0
	var want_nod := 0.0
	if game != null and is_instance_valid(game.player) and not (keeper and stage != "up"):
		var eye: Vector3 = game.player.camera.global_position
		var local := to_local(eye) - Vector3(0, 1.5, 0)
		if local.length() < NOTICE and local.z > -0.3:
			want_turn = clampf(atan2(local.x, local.z), -HEAD_TURN, HEAD_TURN)
			want_nod = clampf(-atan2(local.y, Vector2(local.x, local.z).length()), -HEAD_NOD, HEAD_NOD)
	turn = lerpf(turn, want_turn, minf(1.0, delta * 3.0))
	nod = lerpf(nod, want_nod, minf(1.0, delta * 3.0))
	if head >= 0 and (absf(turn) > 0.01 or absf(nod) > 0.01):
		# Turned in model space, on top of whatever the clip just posed.
		var pose := skeleton.get_bone_global_pose(head).basis.get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(head, skeleton.get_bone_pose_rotation(head) * (pose.inverse() * Quaternion.from_euler(Vector3(nod, turn, 0)) * pose))
