class_name SoldierVisual
extends Node3D
## A soldier seen from outside: the teammates Viper and Scorpion, and the other player of
## a co-op match. Both models were rigged by Mixamo. The rifle clips were made for Viper
## and are carried over to Scorpion the same way the infected share theirs.
## Legs and upper body are animated in two layers, so a soldier can keep walking while
## firing or reloading. The weapon rides in the right hand, lined up on the left one.

const VIPER_RIG := "res://assets/models/mixamo/viper_rig.fbx"
## speed: ground speed of the source character in m/s.
const CLIPS := {
	"idle": {"file": "viper_rig", "loop": true},
	"run": {"file": "soldier_run", "loop": true, "speed": 3.4},
	"walk": {"file": "soldier_walk", "loop": true, "speed": 1.1},
	"back": {"file": "soldier_walk_back", "loop": true, "speed": 0.85},
	"fire": {"file": "soldier_fire", "loop": true},
	# The first moment of the firing clip, held: the aimed stance.
	"aim": {"file": "soldier_fire", "loop": true, "end": 0.07},
	"reload": {"file": "soldier_reload"},
	"get_up": {"file": "soldier_get_up", "start": 0.4, "travel": true}
}
const UPPER_CLIPS := ["idle", "run", "walk", "back", "fire", "aim", "reload"]
## Clips recorded on Scorpion's rig: sidesteps, the crouch, the dodge roll, the throw of a
## grenade (mirrored, so that the weapon stays in the hand that holds it), hanging on a
## rope and coming down hard. They live in the animation library "move".
const SCORPION_RIG := "res://assets/models/mixamo/skorpion_rig.fbx"
const MOVES := {
	"strafe_right": {"file": "soldier_strafe", "loop": true, "speed": 1.9, "drift": 0.0},
	"strafe_left": {"mirror": "strafe_right"},
	"crouch": {"file": "soldier_crouch", "loop": true},
	"crouch_run": {"file": "soldier_crouch_run", "loop": true, "speed": 2.4},
	# The soldier's body moves through the roll by itself (CruSoldier.ROLL_SPEED): the clip
	# must not carry the model on top of that, or it jumps back when the roll is over.
	"roll": {"file": "soldier_roll", "rooted": true},
	"throw_right": {"file": "soldier_throw"},
	"throw": {"mirror": "throw_right"},
	"rope": {"file": "soldier_rope", "loop": true},
	"land": {"file": "soldier_land"},
	# Arms hanging at rest: the upper body of somebody who carries no weapon.
	"calm": {"file": "npc_idle", "loop": true}
}
const UPPER_MOVES := ["throw", "calm"]
## The throw is played from this share of the clip on, at this rate: wind-up and release.
const THROW_FROM := 0.22
const THROW_RATE := 1.5
## The falls every body can do, and gets up from again.
const FALLS := ["death_back", "death_forward"]
## More ways to go down, for somebody who stays there (see mortal): the falls of the
## infected (InfectedVisual.DEATHS says which fits which shot).
const DEATHS := ["death_side", "death_side_left", "death_headshot", "death_from_back", "death_from_front", "death_from_right", "death_from_left", "death_drop_back", "death_drop_left", "death_drop_right", "death_dying_back", "death_fall_back", "death_fall_forward", "death_fly_back", "death_bow_forward", "death_back_headshot"]
const RISE_RATE := 2.3
## weapon: what is carried. grip-relative points of each weapon are listed in WEAPONS.
const LOOKS := {
	"viper_stealth": {
		"label": "VIPER", "scene": preload("res://assets/models/viper_stealth.glb"), "textures": "res://assets/models/viper_stealth_",
		"source_height": 1.7, "height": 1.7, "weapon": "badger", "shot": "badger", "voice": "bot_hurt_female"
	},
	"albert": {
		"label": "ALBERT", "scene": preload("res://assets/models/albert.glb"), "textures": "res://assets/models/albert_",
		"source_height": 1.9, "height": 1.9, "weapon": "rifle", "shot": "shot", "voice": "bot_hurt_male"
	},
	"viper": {
		"label": "VIPER", "scene": preload("res://assets/models/mixamo/viper_rig.fbx"), "textures": "res://assets/models/viper_",
		"source_height": 1.7, "height": 1.7, "weapon": "badger", "shot": "badger", "voice": "bot_hurt_female"
	},
	"scorpion": {
		"label": "SCORPION", "scene": preload("res://assets/models/mixamo/skorpion_rig.fbx"), "textures": "res://assets/models/skorpion_",
		"source_height": 1.8, "height": 1.84, "weapon": "shotgun", "shot": "shotgun", "voice": "bot_hurt_male"
	},
	# The player's own model: what the co-op partner sees.
	"main": {
		"label": "FIRETEAM", "scene": preload("res://assets/models/main.glb"), "textures": "res://assets/models/main_",
		"source_height": 1.8, "height": 1.8, "weapon": "rifle", "shot": "shot", "voice": "bot_hurt_male"
	},
	"raven": {
		"label": "RAVEN", "scene": preload("res://assets/models/raven.glb"), "textures": "res://assets/models/raven_",
		"source_height": 1.82, "height": 1.82, "weapon": "badger", "shot": "badger", "voice": "bot_hurt_female"
	},
	# Helix's Containment Response Unit.
	"cru": {
		"label": "C.R.U.", "scene": preload("res://assets/models/cru.glb"), "textures": "res://assets/models/cru_",
		"source_height": 1.85, "height": 1.85, "weapon": "rifle", "shot": "shot", "voice": "bot_hurt_male"
	},
	"cru2": {
		"label": "C.R.U.", "scene": preload("res://assets/models/cru2.glb"), "textures": "res://assets/models/cru2_",
		"source_height": 1.85, "height": 1.85, "weapon": "shotgun", "shot": "shotgun", "voice": "bot_hurt_male"
	},
	# A third body, for variety in the ranks.
	"cru3": {
		"label": "C.R.U.", "scene": preload("res://assets/models/cru3.glb"), "textures": "res://assets/models/cru3_",
		"source_height": 1.85, "height": 1.85, "weapon": "rifle", "shot": "shot", "voice": "bot_hurt_male"
	},
	# The Elite: hood and gas mask, a plate carrier full of magazines, and an AK-47.
	"cruelite": {
		"label": "C.R.U. ELITE", "scene": preload("res://assets/models/cruelite.glb"), "textures": "res://assets/models/cruelite_",
		"source_height": 1.89, "height": 1.89, "weapon": "ak", "shot": "ak", "voice": "bot_hurt_male"
	},
	# The same two bodies with other kit: the squad leader and marksman carry rifles, the
	# heavy is a head taller than the rest.
	"cru_lead": {
		"label": "C.R.U.", "scene": preload("res://assets/models/cru2.glb"), "textures": "res://assets/models/cru2_",
		"source_height": 1.85, "height": 1.88, "weapon": "rifle", "shot": "shot", "voice": "bot_hurt_male"
	},
	"cru_heavy": {
		"label": "C.R.U.", "scene": preload("res://assets/models/cru.glb"), "textures": "res://assets/models/cru_",
		"source_height": 1.85, "height": 1.99, "weapon": "rifle", "shot": "shot", "voice": "bot_hurt_male"
	},
	# The three operators (see Operator), who are also looks the player can earn. eyes: their
	# eyes glow. at: where they are on the model as it stands at rest (x across, y up, z to
	# its front), facing: which way each looks, size: its radius. mask: a picture in the
	# model's UVs, white where the glass of the eyes is - with it the glass itself glows,
	# without it a bright disc lies on each eye (see _fit_eyes).
	# Phantom: slim, a mask with the two tubes of a night-vision set, an aerial on his helmet.
	"phantom": {
		"label": "PHANTOM", "scene": preload("res://assets/models/phantom.glb"), "textures": "res://assets/models/phantom_",
		"source_height": 1.945, "height": 1.945, "weapon": "badger", "shot": "badger", "voice": "bot_hurt_male",
		"eyes": {"mask": "res://assets/models/phantom_glow.png", "size": 0.018,
			"at": [Vector3(-0.0625, 1.753, 0.2), Vector3(0.051, 1.7625, 0.2)],
			"facing": [Vector3(-0.047, -0.058, 0.997), Vector3(-0.02, -0.055, 0.998)]}
	},
	# Havoc: the heaviest of them, hooded, a full mask with slanted lenses, one leg of metal.
	"havoc": {
		"label": "HAVOC", "scene": preload("res://assets/models/havoc.glb"), "textures": "res://assets/models/havoc_",
		"source_height": 1.94, "height": 2.0, "weapon": "shotgun", "shot": "shotgun", "voice": "bot_hurt_male",
		"eyes": {"mask": "res://assets/models/havoc_glow.png", "size": 0.031,
			"at": [Vector3(-0.0606, 1.7811, 0.1689), Vector3(0.043, 1.7896, 0.1735)],
			"facing": [Vector3(-0.571, -0.389, 0.723), Vector3(0.548, -0.267, 0.793)]}
	},
	# Ghost: a hood over a gas mask with round lenses, and a long coat.
	"ghost": {
		"label": "GHOST", "scene": preload("res://assets/models/ghost.glb"), "textures": "res://assets/models/ghost_",
		"source_height": 1.9, "height": 1.9, "weapon": "rifle", "shot": "shot", "voice": "bot_hurt_male",
		"eyes": {"mask": "res://assets/models/ghost_glow.png", "size": 0.025,
			"at": [Vector3(-0.0373, 1.6898, 0.1212), Vector3(0.0422, 1.6911, 0.1197)],
			"facing": [Vector3(-0.526, -0.329, 0.785), Vector3(0.455, -0.298, 0.839)]}
	},
	# The user's two plain men (Meshy, rigged for the game in Nachtwache-Modelle/dudes): a
	# skin for the player and a look for the squad, with a rifle - and, without one, the two
	# guests who wander about the villa's gallery (VillaGuests). They have no voice of their
	# own: the squad's lines are written for its own people, so these two say nothing.
	"dude_shorts": {
		"label": "STRANDTYP", "scene": preload("res://assets/models/dude_shorts.glb"), "textures": "res://assets/models/dude_shorts_",
		"source_height": 1.78, "height": 1.78, "weapon": "rifle", "shot": "shot", "voice": "bot_hurt_male"
	},
	"dude_turtleneck": {
		"label": "ROLLKRAGEN", "scene": preload("res://assets/models/dude_turtleneck.glb"), "textures": "res://assets/models/dude_turtleneck_",
		"source_height": 1.8, "height": 1.8, "weapon": "rifle", "shot": "shot", "voice": "bot_hurt_male"
	},
	# (v1.00) Simon Enton, Henry's fighter (Meshy, prepared in Nachtwache-Modelle/simon): a
	# companion only, with a voice and lines of his own (tools/voice_takes/z_simon.json).
	"simon": {
		"label": "SIMON", "scene": preload("res://assets/models/simon.glb"), "textures": "res://assets/models/simon_",
		"source_height": 1.906, "height": 1.88, "weapon": "rifle", "shot": "shot", "voice": "bot_hurt_male"
	},
	# (v1.00) The fire soldier and the Juggernaut (Meshy, from Henry's pictures; prepared in
	# Nachtwache-Modelle/feuerschutz and /juggernaut).
	"feuerschutz": {
		"label": "FEUERSCHUTZ", "scene": preload("res://assets/models/feuerschutz.glb"), "textures": "res://assets/models/feuerschutz_",
		# (Henry: a red suit and a red weapon, so that one knows him at a glance.)
		"source_height": 1.86, "height": 1.88, "weapon": "rifle", "shot": "shot", "voice": "bot_hurt_male", "gun_paint": Color(0.4, 0.02, 0.015)
	},
	"juggernaut": {
		"label": "JUGGERNAUT", "scene": preload("res://assets/models/juggernaut.glb"), "textures": "res://assets/models/juggernaut_",
		"source_height": 2.15, "height": 2.15, "weapon": "shotgun", "shot": "shotgun", "voice": "bot_hurt_male",
		# His helmet sits deep between the shoulders: he shoots from the chest, not from the cheek.
		# lower: how far both hands are moved from where the clips have them (right, left; metres
		# in the model). sway: how much of a hit he shows.
		"lower": [Vector3(0.0, -0.27, 0.02), Vector3(-0.13, -0.33, -0.04)], "left_turn": -1.0, "sway": 0.3
	},
	"guest_shorts": {
		"label": "STRANDTYP", "scene": preload("res://assets/models/dude_shorts.glb"), "textures": "res://assets/models/dude_shorts_",
		"source_height": 1.78, "height": 1.78, "weapon": "", "shot": "shot", "voice": "bot_hurt_male"
	},
	"guest_turtleneck": {
		"label": "ROLLKRAGEN", "scene": preload("res://assets/models/dude_turtleneck.glb"), "textures": "res://assets/models/dude_turtleneck_",
		"source_height": 1.8, "height": 1.8, "weapon": "", "shot": "shot", "voice": "bot_hurt_male"
	},
	# (v0.95) The scientist of the dissection lab (PuzzleDissection): a stand-in body until
	# Henry has made his own model.
	"forscher": {
		"label": "DR. VOSS", "scene": preload("res://assets/models/dude_turtleneck.glb"), "textures": "res://assets/models/dude_turtleneck_",
		"source_height": 1.8, "height": 1.78, "weapon": "", "shot": "shot", "voice": "bot_hurt_male"
	},
	"nadja": {
		"label": "NADJA", "scene": preload("res://assets/models/nadja.glb"), "textures": "res://assets/models/nadja_",
		"source_height": 1.68, "height": 1.68, "weapon": "", "shot": "badger", "voice": "bot_hurt_female"
	},
	"shopkeeper": {
		"label": "HÄNDLERIN", "scene": preload("res://assets/models/shopkeeper.glb"), "textures": "res://assets/models/shopkeeper_",
		"source_height": 1.66, "height": 1.66, "weapon": "badger", "shot": "badger", "voice": "bot_hurt_female"
	}
}
## Points of each weapon measured from where the firing hand holds it (-Z is forward).
const WEAPONS := {
	"badger": {"mount": Vector3.ZERO, "support": Vector3(0, 0.1, -0.325), "muzzle": Vector3(0, 0.13, -0.468)},
	"rifle": {"mount": Vector3(0, 0.075, -0.076), "support": Vector3(0, 0.087, -0.326), "muzzle": Vector3(0, 0.081, -0.756)},
	"shotgun": {"mount": Vector3.ZERO, "support": Vector3(0, 0.05, -0.43), "muzzle": Vector3(0, 0.105, -0.703)},
	"ak": {"mount": Vector3.ZERO, "support": Vector3(0, 0.055, -0.325), "muzzle": Vector3(0, 0.0764, -0.6253)}
}
## Weapons a companion can take up at a counter of the second mission for its looks alone
## (Teammate.take_up): the models of the survivor's own weapons (WeaponView.MODELS), held at
## their pistol grip; the muzzle is found on the model. Each says which of the carried
## weapons it stands in for - a companion keeps how its own weapon fires and what it does,
## so it only ever changes to one of the same family - and the sound of its shots. "ahead"
## moves a model forward in the hand where its stock is too long to end at the shoulder.
const LOOK_ONLY := {
	"rifle": {"family": "rifle", "shot": "shot"},
	"badger": {"family": "rifle", "shot": "badger"},
	"ak": {"family": "rifle", "shot": "ak"},
	"m14": {"family": "rifle", "shot": "m14", "model": true},
	"svd": {"family": "rifle", "shot": "svd", "model": true},
	"shotgun": {"family": "shotgun", "shot": "shotgun"},
	"autoshotgun": {"family": "shotgun", "shot": "autoshotgun", "model": true, "ahead": 0.13}
}

static var sampled: Dictionary = {}
static var rigs: Dictionary = {}
static var full: Dictionary = {}
static var upper: Dictionary = {}
static var moves: Dictionary = {}
static var full_moves: Dictionary = {}
static var upper_moves: Dictionary = {}
static var falls: Dictionary = {}
static var materials: Dictionary = {}
static var grips: Dictionary = {}

var look := "viper"
var config: Dictionary
var rig: Dictionary
var skeleton: Skeleton3D
var mesh_instance: MeshInstance3D
var ally_material: ShaderMaterial
var outline_left := 0.0

## An occluded ally keeps a thin cyan silhouette; visible skin and clothing stay normal.
func ally_outline(fallen: bool = false) -> void:
	set_physics_process(true)
	if ally_material == null:
		var shader := Shader.new()
		shader.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_back, shadows_disabled;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 outline_color : source_color = vec4(0.3, 0.85, 1.0, 0.95);
uniform bool world_occluded = false;
varying float body_depth;
void vertex() { body_depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z; }
void fragment() {
    if (!world_occluded) { discard; }
    float raw = textureLod(scene_depth, SCREEN_UV, 0.0).r;
    vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw);
    #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
    ndc.z = raw * 2.0 - 1.0;
    #endif
    vec4 scene = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
    float wall_depth = -scene.z / scene.w;
    float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
    // Viewmodels have a compressed, very near depth. A character's own torso is also
    // too close to its arms to qualify as an environmental occluder.
    if (wall_depth < 0.7 || body_depth <= wall_depth + 0.65 || rim < 0.52) { discard; }
    ALBEDO = outline_color.rgb;
    ALPHA = outline_color.a * smoothstep(0.52, 0.88, rim);
}
"""
		ally_material = ShaderMaterial.new()
		ally_material.shader = shader
		mesh_instance.material_overlay = ally_material
	ally_material.set_shader_parameter("outline_color", Color("ff7052") if fallen else Color("72dcf1"))
## Only static world collision can enable the outline; weapons and all characters
## use separate collision layers. Four rays, ten times a second, cover partial cover.
func _physics_process(delta: float) -> void:
	_update_outline(delta)

func _update_outline(delta: float) -> void:
	if ally_material == null or not is_inside_tree():
		return
	outline_left -= delta
	if outline_left > 0.0:
		return
	outline_left = 0.1
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var blocked := false
	var space := get_world_3d().direct_space_state
	var height := 0.45 if mode in ["down", "fall"] else (1.0 if crouched else float(config.height))
	for share: float in [0.2, 0.45, 0.7, 0.95]:
		var target: Vector3 = global_position + Vector3.UP * height * share
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(camera.global_position, target, 1))
		if not hit.is_empty() and (hit.position as Vector3).distance_to(target) > 0.12:
			blocked = true
			break
	ally_material.set_shader_parameter("world_occluded", blocked)

var legs: AnimationPlayer
var arms: AnimationPlayer
var shift: Node3D
var holder: Node3D
var gun: Node3D
var flash: Node3D
## What it carries (config.weapon until it takes up another one: see swap_weapon), the
## sound of its shots, and the joint the weapon hangs from.
var weapon_id := ""
var shot_sound := ""
var hand_mount: BoneAttachment3D
## The muzzles found on models of WeaponView.MODELS (see LOOK_ONLY).
static var muzzles: Dictionary = {}
var flash_left := 0.0
var model_scale := 1.0
var stride_scale := 1.0
## Set before the body enters the tree: it also gets the falls of DEATHS.
var mortal := false
## look -> the library of those falls.
static var deaths: Dictionary = {}
## "stand", "down", "rising", "roll", "rope" or "landing".
var mode := "stand"
## Seconds until a roll or a landing is over.
var busy_left := 0.0
## Kept low: behind cover, or while the weapon is being reloaded under fire.
var crouched := false
var throw_left := 0.0
var reload_left := 0.0
var reload_rate := 1.0
## Looking up (positive) or down, in radians; bends the spine.
var pitch := 0.0
var flinch := 0.0
var flinch_side := 1.0

func _ready() -> void:
	set_physics_process(false)
	config = LOOKS[look]
	weapon_id = str(config.weapon)
	shot_sound = str(config.shot)
	model_scale = float(config.height) / float(config.source_height)
	# Getting up starts where the body fell; `shift` carries that offset.
	shift = Node3D.new()
	shift.name = "Shift"
	add_child(shift)
	holder = Node3D.new()
	holder.name = "Model"
	# The source models face +Z; characters in this game face -Z.
	holder.rotation.y = PI
	holder.scale = Vector3.ONE * model_scale
	shift.add_child(holder)
	var imported := (config.scene as PackedScene).instantiate() as Node3D
	holder.add_child(imported)
	skeleton = InfectedVisual._find(imported, "Skeleton3D") as Skeleton3D
	mesh_instance = InfectedVisual._find(imported, "MeshInstance3D") as MeshInstance3D
	var bundled := InfectedVisual._find(imported, "AnimationPlayer")
	if bundled != null:
		bundled.free()
	if sampled.is_empty():
		sampled = InfectedVisual.sample(VIPER_RIG, CLIPS)
		moves = InfectedVisual.sample(SCORPION_RIG, MOVES)
	if not rigs.has(look):
		rigs[look] = InfectedVisual._analyse(skeleton)
		var layer: Array = [rigs[look].neck.index, rigs[look].head.index]
		for bone in rigs[look].spine:
			layer.append(bone.index)
		for arm in rigs[look].arms:
			for part in ["clav", "upper", "fore", "hand"]:
				layer.append(arm[part].index)
		full[look] = InfectedVisual._bake(skeleton, rigs[look], "", sampled)
		upper[look] = InfectedVisual._bake(skeleton, rigs[look], "", sampled, UPPER_CLIPS, layer)
		falls[look] = InfectedVisual._bake(skeleton, rigs[look], "zombie", {}, FALLS)
		full_moves[look] = InfectedVisual._bake(skeleton, rigs[look], "", moves)
		upper_moves[look] = InfectedVisual._bake(skeleton, rigs[look], "", moves, UPPER_MOVES, layer)
		materials[look] = _material()
	rig = rigs[look]
	stride_scale = float(rig.leg_length) / float(sampled.leg_length)
	mesh_instance.material_override = materials[look]
	legs = _player("Legs")
	legs.add_animation_library("", full[look])
	legs.add_animation_library("fall", falls[look])
	if mortal:
		if not deaths.has(look):
			deaths[look] = InfectedVisual._bake(skeleton, rig, "zombie", {}, DEATHS)
			InfectedVisual._add_more(deaths[look], skeleton, rig, "zombie", DEATHS)
		legs.add_animation_library("death", deaths[look])
	legs.add_animation_library("move", full_moves[look])
	arms = _player("Arms")
	arms.add_animation_library("", upper[look])
	arms.add_animation_library("move", upper_moves[look])
	_build_weapon()
	_fit_eyes()
	legs.play("idle")
	legs.seek(randf() * legs.current_animation_length, true)
	arms.play("idle")

## What the eyes of the operators glow with (see LOOKS, "eyes"): the colour of the glass
## where the look has a mask of it, and of the disc laid on an eye where it has none.
const EYE_GLOW := Color(0.1, 1.0, 2.6)

## The picture of this look's eye glass (see LOOKS, "eyes"), or null if it has none.
func _eye_mask() -> Texture2D:
	if not config.has("eyes") or not (config.eyes as Dictionary).has("mask") or not ResourceLoader.exists(str(config.eyes.mask)):
		return null
	return load(str(config.eyes.mask)) as Texture2D

## Whether the eyes of this look glow, by a mask in its material or by discs on its face.
func eyes_glow() -> bool:
	if not config.has("eyes") or skeleton == null:
		return false
	var mount := skeleton.find_child("Eyes", false, false)
	if mount == null:
		return false
	return (materials[look] as StandardMaterial3D).emission_enabled if _eye_mask() != null else mount.get_child_count() == (config.eyes.at as Array).size() + 1

## Eyes that glow, for looks that say where their eyes are. With a mask the glass glows by
## itself (see _material); without one a bright disc lies on each eye, turned the way the
## eye looks. Either way a faint light of the same colour falls on the face, fixed to the
## head.
func _fit_eyes() -> void:
	if not config.has("eyes") or skeleton == null:
		return
	var head: int = rig.head.index
	var mount := BoneAttachment3D.new()
	mount.name = "Eyes"
	skeleton.add_child(mount)
	mount.bone_idx = head
	var rest := skeleton.get_bone_global_rest(head).affine_inverse()
	var places: Array = config.eyes.at
	var middle := Vector3.ZERO
	var ahead := Vector3.ZERO
	var size := float(config.eyes.size)
	var masked := _eye_mask() != null
	for i in range(places.size()):
		var at: Vector3 = places[i]
		var facing: Vector3 = (config.eyes.facing[i] as Vector3).normalized() if (config.eyes as Dictionary).has("facing") else Vector3.BACK
		middle += at / float(places.size())
		ahead += facing / float(places.size())
		if masked:
			continue
		var ball := SphereMesh.new()
		ball.radius = size
		ball.height = size * 2.0
		ball.radial_segments = 12
		ball.rings = 6
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = EYE_GLOW
		var eye := MeshInstance3D.new()
		eye.mesh = ball
		eye.material_override = paint
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mount.add_child(eye)
		# Flat against the glass rather than a ball standing out of it.
		var turned := Basis.looking_at(facing, Vector3.UP) if absf(facing.y) < 0.95 else Basis.IDENTITY
		eye.transform = rest * Transform3D(turned * Basis.from_scale(Vector3(1.0, 1.0, 0.3)), at)
	var glow := OmniLight3D.new()
	glow.name = "Light"
	glow.light_color = Color("58b8ff")
	glow.light_energy = 0.55
	glow.omni_range = 0.7
	glow.shadow_enabled = false
	mount.add_child(glow)
	glow.transform = rest * Transform3D(Basis.IDENTITY, middle + ahead.normalized() * 0.1)

func _player(title: String) -> AnimationPlayer:
	var player := AnimationPlayer.new()
	player.name = title
	skeleton.get_parent().add_child(player)
	# Advanced by hand: first the legs, then the upper body on top, then the aim.
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return player

func _material() -> StandardMaterial3D:
	# The Mixamo export carries no textures; the mesh keeps the UVs of the original model.
	var base: String = config.textures
	var built := StandardMaterial3D.new()
	# The newer models bring their colour map as a JPEG.
	built.albedo_texture = load(base + ("diffuse.png" if ResourceLoader.exists(base + "diffuse.png") else "diffuse.jpg"))
	built.normal_enabled = true
	built.normal_texture = load(base + "normal.png")
	built.roughness_texture = load(base + "roughness.png")
	built.metallic = 1.0
	built.metallic_texture = load(base + "metallic.png")
	# Eyes of glass that glow: only where the look's mask is white.
	var glass := _eye_mask()
	if glass != null:
		built.emission_enabled = true
		built.emission = EYE_GLOW
		built.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		built.emission_texture = glass
		built.emission_energy_multiplier = 1.0
	return built

## Puts the weapon into the right hand so that, in the firing stance, it runs through
## both palms. The stance is the same for every clip, so it is worked out once per look.
func _build_weapon() -> void:
	if weapon_id == "":
		# Empty hands: there is nothing to hold, only a place where a muzzle would be.
		flash = Node3D.new()
		flash.hide()
		add_child(flash)
		return
	var data: Dictionary = _weapon_data(weapon_id)
	var right_hand: int = rig.arms[0].hand.index
	# Arms are sorted by x; the model faces +Z, so its right hand is the one at -x.
	var grip_key := look if weapon_id == str(config.weapon) else look + "/" + weapon_id
	if not grips.has(grip_key):
		# (Taken up later: the stance is worked out on the clip that runs, which goes on after.)
		var was := legs.current_animation
		var at := legs.current_animation_position if was != "" else 0.0
		legs.play("fire")
		legs.advance(0.0)
		_lower_weapon(1.0)
		var palms: Array[Vector3] = []
		for arm in rig.arms:
			var wrist := skeleton.get_bone_global_pose(arm.hand.index)
			var rest := skeleton.get_bone_global_rest(arm.hand.index)
			var reach := (rest.origin - skeleton.get_bone_global_rest(arm.fore.index).origin).normalized() * 0.085 / model_scale
			palms.append(wrist.origin + wrist.basis * (rest.basis.inverse() * reach))
		var along := (palms[1] - palms[0]).normalized()
		var aimed := Basis.looking_at(along, Vector3.UP) * Basis(Quaternion((data.support as Vector3).normalized(), Vector3.FORWARD))
		grips[grip_key] = skeleton.get_bone_global_pose(right_hand).affine_inverse() * Transform3D(aimed, palms[0])
		legs.stop()
		if was != "":
			legs.play(was)
			legs.seek(at, true)
	if hand_mount == null:
		hand_mount = BoneAttachment3D.new()
		hand_mount.name = "RightHand"
		skeleton.add_child(hand_mount)
		hand_mount.bone_idx = right_hand
	gun = Node3D.new()
	gun.name = "Weapon"
	gun.transform = grips[grip_key]
	hand_mount.add_child(gun)
	var model: Node3D
	if weapon_id == "badger":
		model = BadgerVisual.create()
	elif weapon_id == "shotgun":
		model = WeaponView.shotgun_model(false)
		(model.find_child("Shell", true, false) as Node3D).hide()
	elif weapon_id == "ak":
		model = WeaponView.build_ak_world()
	elif WeaponView.MODELS.has(weapon_id):
		model = WeaponView.model_scene(weapon_id, false)
	else:
		model = WeaponView.build_rifle_world()
	model.position = data.mount
	gun.add_child(model)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if config.has("gun_paint"):
		_paint_weapon(model, config.gun_paint)
	if not WEAPONS.has(weapon_id) and not muzzles.has(weapon_id):
		muzzles[weapon_id] = _find_muzzle(model, data.support)
	flash = Node3D.new()
	if WEAPONS.has(weapon_id):
		flash.position = data.muzzle
	else:
		# (Found on the model, which sits at its mount in the hand.)
		flash.position = (data.mount as Vector3) + muzzles.get(weapon_id, Vector3(0, 0.08, -0.7))
	flash.add_child(WeaponView.build_flash(true))
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffd39b")
	glow.light_energy = 2.2
	glow.omni_range = 5.0
	flash.add_child(glow)
	flash.hide()
	gun.add_child(flash)

static var gun_paints: Dictionary = {}

## Lacquers the whole weapon in one colour (LOOKS, "gun_paint"); grips and handguard darker.
func _paint_weapon(model: Node3D, color: Color) -> void:
	if not gun_paints.has(color):
		var pair: Array = []
		for shade: float in [1.0, 0.55]:
			var paint := StandardMaterial3D.new()
			paint.albedo_color = Color(color.r * shade, color.g * shade, color.b * shade)
			paint.metallic = 0.25
			paint.roughness = 0.42
			pair.append(paint)
		gun_paints[color] = pair
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null:
			continue
		for i in range(node.mesh.get_surface_count()):
			node.set_surface_override_material(i, gun_paints[color][1 if node.get_active_material(i) == WeaponView.shared("polymer", true) else 0])

## The grip-relative points of a weapon: its own (WEAPONS), or for one of WeaponView.MODELS
## held at its pistol grip, where its support hand goes (the muzzle is found on the model).
static func _weapon_data(id: String) -> Dictionary:
	if WEAPONS.has(id):
		return WEAPONS[id]
	if WeaponView.MODELS.has(id):
		var ahead := Vector3(0, 0, -float(LOOK_ONLY.get(id, {}).get("ahead", 0.0)))
		return {"mount": ahead, "support": (WeaponView.MODELS[id].support as Vector3) + ahead}
	return WEAPONS["rifle"]

## The front end of a model: the furthest point forward (-Z), at the height of the barrel
## (that of the support hand, a little above it).
static func _find_muzzle(model: Node3D, support: Vector3) -> Vector3:
	var front := 0.0
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		var box: AABB = mesh.mesh.get_aabb()
		var to_model: Transform3D = mesh.transform
		if model.is_inside_tree():
			to_model = model.global_transform.affine_inverse() * mesh.global_transform
		for corner in range(8):
			front = minf(front, (to_model * box.get_endpoint(corner)).z)
	if front > -0.2:
		front = -0.7
	return Vector3(0, support.y + 0.02, front - 0.02)

## Takes up another weapon (for its looks: see LOOK_ONLY). Returns whether it did.
func swap_weapon(id: String) -> bool:
	if id == weapon_id or id == "" or weapon_id == "" or not LOOK_ONLY.has(id) or skeleton == null:
		return false
	if is_instance_valid(gun):
		gun.queue_free()
	elif is_instance_valid(flash):
		flash.queue_free()
	gun = null
	flash = null
	weapon_id = id
	shot_sound = str(LOOK_ONLY[id].shot)
	_build_weapon()
	return true

func muzzle_position() -> Vector3:
	return flash.global_position

func head_position() -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(rig.head.index).origin

func _play(player: AnimationPlayer, clip: String, blend: float) -> void:
	if player.current_animation != clip:
		player.play(clip, blend)

## `velocity` is the real movement in world space. `aim` raises the weapon, `shooting`
## plays the recoil.
func animate(delta: float, velocity: Vector3, aim: bool, shooting: bool) -> void:
	flash_left -= delta
	flash.visible = flash_left > 0.0
	flinch = maxf(0.0, flinch - delta * 4.0)
	if mode == "roll" or mode == "landing":
		busy_left -= delta
		if busy_left <= 0.0:
			mode = "stand"
			legs.play("idle", 0.15)
			arms.play("idle", 0.15)
	if mode == "stand":
		var speed := Vector2(velocity.x, velocity.z).length()
		var forward := Vector3(-sin(global_rotation.y), 0, -cos(global_rotation.y))
		var paced := speed / (model_scale * stride_scale)
		var wanted := "idle"
		var rate := 1.0
		if speed > 0.25:
			var side := velocity.dot(Vector3(cos(global_rotation.y), 0, -sin(global_rotation.y)))
			if absf(side) > 0.75 * speed:
				wanted = "move/strafe_right" if side > 0.0 else "move/strafe_left"
			elif velocity.dot(forward) < -0.35 * speed:
				wanted = "back"
			elif crouched:
				wanted = "move/crouch_run"
			elif paced > 2.2 and not aim:
				wanted = "run"
			else:
				wanted = "walk"
			rate = clampf(paced / _clip_speed(wanted), 0.6, 1.9)
		elif crouched:
			wanted = "move/crouch"
		_play(legs, wanted, 0.2)
		legs.speed_scale = rate
		# Upper body: reloading beats throwing beats firing beats aiming beats whatever the
		# legs do. The sidestep and crouch clips have no weapon in them, so the weapon is
		# carried by the walking clip's upper body.
		var above := wanted
		var above_rate := rate
		if wanted.begins_with("move/"):
			above = "aim" if aim or crouched else "walk"
			above_rate = 1.0
		reload_left -= delta
		throw_left -= delta
		if throw_left > 0.0:
			above = "move/throw"
			above_rate = THROW_RATE
		elif reload_left > 0.0:
			above = "reload"
			above_rate = reload_rate
		elif shooting:
			above = "fire"
			above_rate = 1.0
		elif aim:
			above = "aim"
			above_rate = 1.0
		if weapon_id == "":
			above = "move/calm"
			above_rate = 1.0
		_play(arms, above, 0.14)
		arms.speed_scale = above_rate
	legs.advance(delta)
	if mode != "stand":
		return
	arms.advance(delta)
	if config.has("lower"):
		lowered = move_toward(lowered, 1.0 if arms.current_animation in ["aim", "fire"] else 0.0, delta * 6.0)
		_lower_weapon(smoothstep(0.0, 1.0, lowered))
	_square_up(delta)
	var bend := pitch + 0.25 * flinch
	if absf(bend) > 0.01 or flinch > 0.01:
		var spine: Array = rig.spine
		for bone in spine:
			_nudge(bone.index, Vector3(-bend, flinch_side * 0.3 * flinch, 0) / spine.size())

func _clip_speed(clip: String) -> float:
	if clip.begins_with("move/"):
		return float(moves.clips[clip.trim_prefix("move/")].speed)
	return float(sampled.clips[clip].speed)

## Throws itself forward into a roll that is over after `seconds`.
func roll(seconds: float) -> void:
	if mode != "stand":
		return
	mode = "roll"
	busy_left = seconds
	throw_left = 0.0
	flash.hide()
	legs.speed_scale = 1.0
	legs.play("move/roll", 0.06, float(moves.clips.roll.length) / maxf(0.2, seconds))

## The arm that does not hold the weapon lobs a grenade. Returns the seconds until it
## leaves the hand.
func throw() -> float:
	var length := float(moves.clips.throw.length)
	throw_left = length * (1.0 - THROW_FROM) / THROW_RATE
	arms.play("move/throw", 0.1, THROW_RATE)
	arms.seek(length * THROW_FROM, true)
	return length * (0.52 - THROW_FROM) / THROW_RATE

## Hangs on a rope, hand over hand, until land() is called.
func hang() -> void:
	mode = "rope"
	flash.hide()
	legs.speed_scale = 1.0
	legs.play("move/rope", 0.0)
	legs.seek(randf() * legs.current_animation_length, true)

## Lets go of the rope and takes the fall in the knees. Returns how long that takes.
func land() -> float:
	mode = "landing"
	busy_left = float(moves.clips.land.length) / 1.3
	legs.speed_scale = 1.0
	legs.play("move/land", 0.1, 1.3)
	return busy_left

## How far the upper body is turned so that the weapon points straight ahead (radians).
var squared := 0.0

## The aiming clips are made for hips that stand sideways. On legs that stand or walk
## straight ahead the weapon would point far past whoever is aimed at: so the spine is turned
## until the barrel points ahead again, and the head keeps looking along it.
func _square_up(delta: float) -> void:
	if weapon_id == "" or not is_instance_valid(gun):
		return
	var wanted := 0.0
	if arms.current_animation in ["aim", "fire"]:
		var barrel: Vector3 = skeleton.get_bone_global_pose(rig.arms[0].hand.index).basis * gun.transform.basis * Vector3.FORWARD
		wanted = clampf(-atan2(barrel.x, barrel.z), -1.3, 1.3)
	elif arms.current_animation in ["reload", "move/throw"]:
		wanted = squared
	squared = lerpf(squared, wanted, 1.0 - exp(-delta * 13.0))
	if absf(squared) < 0.01:
		return
	for bone in rig.spine:
		_nudge(bone.index, Vector3(0, squared, 0) / rig.spine.size())
	var head: int = rig.head.index
	var ahead: Vector3 = skeleton.get_bone_global_pose(head).basis * (skeleton.get_bone_global_rest(head).basis.inverse() * Vector3.BACK)
	_nudge(head, Vector3(0, clampf(-atan2(ahead.x, ahead.z), -0.8, 0.8) * minf(1.0, absf(squared) * 3.0), 0))

## How far the weapon has been taken down from the cheek (see LOOKS, "lower").
var lowered := 0.0

func _lower_weapon(share: float) -> void:
	if share <= 0.0 or not config.has("lower"):
		return
	var wrists: Array[Vector3] = []
	for arm in rig.arms:
		wrists.append(skeleton.get_bone_global_pose(arm.hand.index).origin)
	var goals: Array[Vector3] = []
	for i in range(2):
		goals.append(wrists[i] + (config.lower[i] as Vector3) * share)
	# The weapon turns with the line through both hands, and the hands with the weapon.
	var turn := Quaternion((wrists[1] - wrists[0]).normalized(), (goals[1] - goals[0]).normalized())
	for i in range(2):
		_reach_for(rig.arms[i], goals[i], turn)
	# The hand under the barrel turned further along it (left_turn, radians).
	_swing(rig.arms[1].hand.index, Quaternion(Vector3.UP, -float(config.get("left_turn", 0.0)) * share))

## Bends an arm so that its wrist comes to lie at `goal` (in the model); the elbow stays on
## the side where it was, the hand keeps its bearing and is turned by `turn`.
func _reach_for(arm: Dictionary, goal: Vector3, turn: Quaternion) -> void:
	var shoulder := skeleton.get_bone_global_pose(arm.upper.index).origin
	var elbow := skeleton.get_bone_global_pose(arm.fore.index).origin
	var hand := skeleton.get_bone_global_pose(arm.hand.index)
	var upper_length := shoulder.distance_to(elbow)
	var fore_length := elbow.distance_to(hand.origin)
	var way := goal - shoulder
	var far := clampf(way.length(), absf(upper_length - fore_length) + 0.01, upper_length + fore_length - 0.005)
	var ahead := way.normalized()
	var along := (upper_length * upper_length - fore_length * fore_length + far * far) / (2.0 * far)
	var out := (elbow - shoulder) - ahead * (elbow - shoulder).dot(ahead)
	out = out.normalized() if out.length() > 0.001 else Vector3.DOWN
	var bent := shoulder + ahead * along + out * sqrt(maxf(0.0, upper_length * upper_length - along * along))
	_swing(arm.upper.index, Quaternion((elbow - shoulder).normalized(), (bent - shoulder).normalized()))
	var wrist := skeleton.get_bone_global_pose(arm.hand.index).origin
	_swing(arm.fore.index, Quaternion((wrist - bent).normalized(), (shoulder + ahead * far - bent).normalized()))
	var now := skeleton.get_bone_global_pose(arm.hand.index).basis.get_rotation_quaternion()
	_swing(arm.hand.index, turn * hand.basis.get_rotation_quaternion() * now.inverse())

## Turns a bone by `by`, given in model space.
func _swing(index: int, by: Quaternion) -> void:
	var global := skeleton.get_bone_global_pose(index).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(index, skeleton.get_bone_pose_rotation(index) * (global.inverse() * by * global))

## Rotates a bone in model space on top of whatever the clips just posed.
func _nudge(index: int, euler: Vector3) -> void:
	var global := skeleton.get_bone_global_pose(index).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(index, skeleton.get_bone_pose_rotation(index) * (global.inverse() * Quaternion.from_euler(euler) * global))

func shot() -> void:
	flash_left = 0.05
	flash.rotation.z = randf() * TAU

## `strength`: above 1 it jerks the whole upper body round.
func hit(from_side: float, strength: float = 1.0) -> void:
	flinch = maxf(flinch, strength * float(config.get("sway", 1.0)))
	flinch_side = from_side

func reload(seconds: float) -> void:
	reload_left = seconds
	reload_rate = float(sampled.clips.reload.length) / maxf(0.3, seconds)

## Goes down and stays there until rise() is called. `clip`: one of FALLS or DEATHS; left
## out or unknown to this body, it falls on its face (`forward`) or on its back.
func fall(forward: bool = false, clip: String = "") -> void:
	mode = "down"
	reload_left = 0.0
	flash.hide()
	legs.speed_scale = 1.0
	var wanted := "fall/death_forward" if forward else "fall/death_back"
	for library in ["fall/", "death/"]:
		if clip != "" and legs.has_animation(library + clip):
			wanted = library + clip
	legs.play(wanted, 0.12, 1.25)

func _pelvis() -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(rig.pelvis.index).origin

## Stands up where the body lies. Returns how long it takes; call settle() afterwards.
## `seconds`: how long it is to take (somebody helps it up, and that takes its time);
## left out, it gets up at its own pace.
func rise(seconds: float = 0.0) -> float:
	var before := _pelvis()
	mode = "rising"
	legs.speed_scale = 1.0
	var rate := RISE_RATE if seconds <= 0.0 else float(sampled.clips.get_up.length) / seconds
	legs.play("get_up", 0.0, rate)
	legs.advance(0.0)
	var after := _pelvis()
	shift.global_position += Vector3(before.x - after.x, 0.0, before.z - after.z)
	return float(sampled.clips.get_up.length) / rate

## Whoever was helping it up has let go: it sinks back to where it lay.
func sink() -> void:
	mode = "down"
	if legs.current_animation == "get_up":
		legs.play("get_up", -1.0, -RISE_RATE * 1.5)

## Back on its feet: returns how far the body has to be moved so that it stands where
## the model is, and puts the model back onto the body.
func settle() -> Vector3:
	var offset := shift.global_position - global_position
	shift.position = Vector3.ZERO
	mode = "stand"
	legs.play("idle", 0.25)
	arms.play("idle", 0.25)
	return offset
