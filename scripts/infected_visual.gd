class_name InfectedVisual
extends Node3D
## Presentation shared by every infected: model, glowing eyes and animation.
## The animation clips come from Mixamo and were made for the hazmat Mauler. Each clip is
## sampled once and retargeted to every other skeleton by limb role (hips, spine, arms,
## legs), so all infected share the same set. A thin procedural layer on top adds bullet
## flinches, the Crusher's stoop and the Charger's swelling.
## All models face +Z in their own space; the holder turns them to face -Z like the game.

const FRAME := 1.0 / 30.0
const RIG_SCENE := "res://assets/models/mixamo/mauler_hazmat_rig.fbx"
const CLIP_FOLDER := "res://assets/models/mixamo/"
## Mixamo clips. speed: ground speed of the source character in m/s. strike: the moment a
## blow lands. start/end: the part of the file that is used. travel: movement along the
## facing is taken out of the clip and handed to the body as real motion. fall: the body
## ends on the ground. drift: scales sideways travel. lift: scales how high the hips rise
## above where they stand. rooted: the clip is played on the
## spot, whatever way its source travels (the body does the moving itself). mirror: a
## left/right flipped copy of another clip. set: only skeletons of that set get the clip.
const CLIPS := {
	"idle": {"file": "mauler_hazmat_rig", "loop": true},
	"shamble": {"file": "anim_walk_hunched", "loop": true, "speed": 0.38, "set": "zombie"},
	"drag": {"file": "anim_walk", "loop": true, "speed": 0.37, "set": "zombie"},
	"creep": {"file": "anim_walk_creep", "loop": true, "speed": 0.37, "set": "zombie"},
	"run": {"file": "anim_run", "loop": true, "speed": 2.7, "set": "zombie"},
	"feral": {"file": "anim_run_feral", "loop": true, "speed": 2.95, "set": "zombie"},
	"swipe": {"file": "anim_attack_swipe", "strike": 1.0, "end": 2.1, "set": "zombie"},
	"punch": {"file": "anim_attack_punch", "strike": 0.63, "set": "zombie"},
	"slam": {"file": "anim_attack_overhead", "strike": 1.47, "end": 2.7},
	"kick": {"file": "anim_attack_kick", "strike": 0.87, "end": 2.0, "set": "zombie"},
	"headbutt": {"file": "anim_attack_headbutt", "strike": 0.42, "end": 1.5, "set": "zombie"},
	"swipe_left": {"mirror": "swipe", "set": "zombie"},
	"punch_left": {"mirror": "punch", "set": "zombie"},
	# (v0.89) Mirrored gaits and blows: every individual limps, leans and lunges on a side
	# of its own (see _ready and pick_attack), so a horde does not move like one body.
	"shamble_left": {"mirror": "shamble", "set": "zombie"},
	"drag_left": {"mirror": "drag", "set": "zombie"},
	"creep_left": {"mirror": "creep", "set": "zombie"},
	"run_left": {"mirror": "run", "set": "zombie"},
	"feral_left": {"mirror": "feral", "set": "zombie"},
	"kick_left": {"mirror": "kick", "set": "zombie"},
	"recoil_left": {"mirror": "recoil", "set": "zombie"},
	# Kneeling over the floor and tearing at it: what one standing about does now and then.
	"feed": {"file": "anim_attack_bite", "loop": true, "set": "zombie"},
	"flinch": {"file": "anim_hit_flinch", "end": 1.3, "set": "zombie"},
	"recoil": {"file": "anim_hit_react_a", "end": 1.4, "set": "zombie"},
	"flinch_left": {"mirror": "flinch", "set": "zombie"},
	"stumble": {"file": "anim_hit_stumble", "travel": true, "set": "zombie"},
	"scream": {"file": "anim_scream", "set": "zombie"},
	"writhe": {"file": "anim_agony", "start": 1.0, "end": 3.4, "set": "zombie"},
	"death_back": {"file": "anim_death_back", "fall": true, "set": "zombie"},
	"death_forward": {"file": "anim_death_forward", "fall": true, "set": "zombie"},
	"death_side": {"file": "anim_death_stumble", "fall": true, "drift": 0.4, "set": "zombie"},
	"death_headshot": {"file": "anim_death_headshot", "fall": true, "set": "zombie"},
	"death_from_back": {"file": "anim_death_from_back", "fall": true, "set": "zombie"},
	"death_from_front": {"file": "anim_death_from_front", "fall": true, "set": "zombie"},
	"death_from_right": {"file": "anim_death_from_right", "fall": true, "set": "zombie"},
	"death_from_left": {"mirror": "death_from_right", "set": "zombie"},
	"death_drop_back": {"file": "anim_death_standing_back", "fall": true, "set": "zombie"},
	"death_drop_left": {"file": "anim_death_standing_left", "fall": true, "set": "zombie"},
	"death_drop_right": {"mirror": "death_drop_left", "set": "zombie"},
	"death_side_left": {"mirror": "death_side", "set": "zombie"},
	"mutant_walk": {"file": "anim_mutant_walk", "loop": true, "speed": 1.05, "set": "mutant"},
	"mutant_run": {"file": "anim_mutant_run", "loop": true, "speed": 2.1, "set": "mutant"},
	"mutant_swipe": {"file": "anim_mutant_swipe", "strike": 1.1, "end": 2.2, "set": "mutant"},
	"mutant_punch": {"file": "anim_mutant_punch", "strike": 0.3, "set": "mutant"},
	# The Crusher's leap. The clip jumps a metre and a half straight up; the body itself flies
	# far and low (Infected.LEAP_FLIGHT), so most of that height is taken out.
	"leap": {"file": "anim_mutant_jump", "strike": 1.63, "end": 2.8, "travel": true, "lift": 0.55, "set": "mutant"},
	"roar": {"file": "anim_mutant_roar", "start": 0.4, "end": 3.3, "set": "mutant"},
	"mutant_death": {"file": "anim_mutant_death", "fall": true, "set": "mutant"}
}
## Falls that were made on another rig, the soldier Scorpion's: a clip is read on the rig it
## was made for and then carried over like every other.
const MORE_RIG := "res://assets/models/mixamo/skorpion_rig.fbx"
const MORE := {
	"death_dying_back": {"file": "anim_death_dying_back", "fall": true, "set": "zombie"},
	"death_fall_back": {"file": "anim_death_fall_back", "fall": true, "set": "zombie"},
	"death_fall_forward": {"file": "anim_death_fall_forward", "fall": true, "set": "zombie"},
	"death_fly_back": {"file": "anim_death_fly_back", "fall": true, "set": "zombie"},
	"death_bow_forward": {"file": "anim_death_bow_forward", "fall": true, "set": "zombie"},
	"death_back_headshot": {"file": "anim_death_back_headshot", "fall": true, "set": "zombie"}
}
## (v0.89) Clips each read on the rig they were downloaded with (the file itself), so any
## Mixamo character will do; a file that is not there is left out.
## "flip": also a mirrored copy under that name. Downloaded 2026-10-29 on Y Bot.
const OWN := {
	"zidle_alert": {"file": "mx_idle_alert", "loop": true, "set": "zombie"},
	"zidle_look": {"file": "mx_idle_look", "loop": true, "set": "zombie"},
	"zidle_twitch": {"file": "mx_idle_twitch", "loop": true, "set": "zombie"},
	"zidle_stand": {"file": "mx_idle_stand", "loop": true, "set": "zombie"},
	"zidle_scratch": {"file": "mx_idle_scratch", "loop": true, "set": "zombie"},
	"zidle_upright": {"file": "mx_idle_upright", "loop": true, "set": "zombie"},
	"zwalk": {"file": "mx_walk_a", "loop": true, "rooted": true, "speed": 0.33, "set": "zombie", "flip": "zwalk_left"},
	"zwalk_lurch": {"file": "mx_walk_b", "loop": true, "rooted": true, "speed": 0.54, "set": "zombie", "flip": "zwalk_lurch_left"},
	"zwalk_limp": {"file": "mx_walk_injured", "loop": true, "rooted": true, "speed": 0.54, "set": "zombie", "flip": "zwalk_limp_left"},
	"zrun": {"file": "mx_run_a", "loop": true, "rooted": true, "speed": 2.97, "set": "zombie", "flip": "zrun_left"},
	"zrun_limp": {"file": "mx_walk_injured2", "loop": true, "rooted": true, "speed": 1.23, "set": "zombie", "flip": "zrun_limp_left"},
	"zjab": {"file": "mx_attack_jab", "strike": 0.67, "set": "zombie", "flip": "zjab_left"},
	"zpunch": {"file": "mx_attack_punch2", "strike": 1.27, "end": 2.1, "set": "zombie", "flip": "zpunch_left"},
	"zkick": {"file": "mx_attack_snapkick", "strike": 0.87, "end": 1.9, "set": "zombie", "flip": "zkick_left"},
	"zswipe": {"file": "mx_attack_swipe2", "strike": 1.07, "end": 2.0, "set": "zombie", "flip": "zswipe_left"},
	"ztwohand": {"file": "mx_attack_twohand", "strike": 1.47, "end": 2.6, "set": "zombie"},
	"zgrab": {"file": "mx_attack_grab", "strike": 1.43, "end": 2.3, "set": "zombie"},
	"zflinch": {"file": "mx_hit_flinch2", "end": 1.4, "set": "zombie", "flip": "zflinch_left"},
	"zhit_back": {"file": "mx_hit_back", "end": 1.9, "travel": true, "set": "zombie", "flip": "zhit_back_left"},
	"zdodge_right": {"file": "mx_dodge_right", "rooted": true, "set": "zombie", "flip": "zdodge_left"},
	"zscream": {"file": "mx_scream2", "set": "zombie"}
}
static var own_sets: Array = []
## (v0.89) What the new clips add to the old pools: stands for every zombie, gaits and
## blows for those that walk, run and strike like the ordinary ones.
const OWN_IDLES := ["idle", "zidle_alert", "zidle_look", "zidle_twitch", "zidle_stand", "zidle_scratch", "zidle_upright"]
const OWN_WALKS := ["zwalk", "zwalk_lurch", "zwalk_limp"]
const OWN_RUNS := ["zrun", "zrun_limp"]
const OWN_ATTACKS := ["zjab", "zpunch", "zkick", "zswipe", "ztwohand", "zgrab"]
## Which death fits which shot. Sides are the infected's own left and right.
const DEATHS := {
	"front": ["death_back", "death_drop_back", "death_from_front", "death_side", "death_side_left", "death_dying_back", "death_fall_back"],
	"head": ["death_headshot", "death_headshot", "death_back", "death_drop_back", "death_fall_back"],
	"behind": ["death_forward", "death_from_back", "death_from_front", "death_fall_forward", "death_bow_forward"],
	"behind_head": ["death_back_headshot", "death_back_headshot", "death_fall_forward", "death_forward"],
	"from_right": ["death_from_right", "death_drop_left"],
	"from_left": ["death_from_left", "death_drop_right"],
	# A hit from the front that was far harder than it took: thrown back.
	"hard": ["death_fly_back", "death_fly_back", "death_fall_back"]
}

## set: which clips the skeleton gets. moves: the clips a kind uses; where several are
## listed every individual picks one. pace: slowest and fastest playback of its gait.
const KINDS := {
	"mauler_hazmat": {
		"scene": preload("res://assets/models/mixamo/mauler_hazmat_rig.fbx"), "source_height": 1.7, "height": 1.78, "set": "zombie",
		"textures": "res://assets/models/meshy_zombie",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.592, "eye_gap": 0.0314, "eye_center": -0.0093, "eye_size": 0.011,
		"metallic": 0.25,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.6, 1.5]}
	},
	"mauler_female": {
		"scene": preload("res://assets/models/mauler_female.glb"), "source_height": 1.7, "height": 1.7, "set": "zombie",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.578, "eye_gap": 0.031, "eye_center": 0.0, "eye_size": 0.006,
		"metallic": 0.15,
		"moves": {"run": ["feral", "feral", "run"], "walk": ["shamble", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "headbutt"], "pace": [0.6, 1.5]}
	},
	"striker": {
		"scene": preload("res://assets/models/striker.glb"), "source_height": 1.7, "height": 1.74, "set": "zombie",
		"eye_color": Color(1.0, 0.72, 0.15), "eye_height": 1.56, "eye_gap": 0.0316, "eye_center": -0.0047, "eye_size": 0.01,
		"metallic": 0.15,
		"moves": {"run": ["feral"], "walk": ["creep"], "attacks": ["punch", "swipe", "punch_left", "swipe_left", "kick"], "pace": [0.7, 1.75]}
	},
	# The models below bring their textures as separate files ("maps" is the prefix) and
	# are already at their in-game height. "deaths" lists the falls a build may use: some
	# bodies end up in the floor in some of them.
	"normalzombie": {
		"scene": preload("res://assets/models/normalzombie.glb"), "source_height": 1.78, "height": 1.78, "set": "zombie",
		"maps": "res://assets/models/normalzombie_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.655, "eye_gap": 0.03, "eye_center": 0.042, "eye_size": 0.009,
		"metallic": 1.0,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.6, 1.5]}
	},
	"normalzombie2": {
		"scene": preload("res://assets/models/normalzombie2.glb"), "source_height": 1.78, "height": 1.78, "set": "zombie",
		"maps": "res://assets/models/normalzombie2_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.662, "eye_gap": 0.029, "eye_center": -0.012, "eye_size": 0.009,
		"metallic": 1.0,
		"moves": {"run": ["run", "feral"], "walk": ["drag", "shamble"], "attacks": ["punch", "swipe", "punch_left", "swipe_left", "kick"], "pace": [0.6, 1.5]}
	},
	# The Medic: a soldier-medic gone over, with the tanks of whatever it breathes out on its back.
	"mediczombie": {
		"scene": preload("res://assets/models/mediczombie.glb"), "source_height": 1.8, "height": 1.8, "set": "zombie",
		"maps": "res://assets/models/mediczombie_",
		"eye_color": Color(0.85, 1.0, 0.35), "eye_height": 1.674, "eye_gap": 0.031, "eye_center": -0.011, "eye_size": 0.009,
		"metallic": 1.0,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.6, 1.5]},
		"deaths": ["death_drop_back", "death_forward", "death_from_front", "death_from_left", "death_from_right", "death_bow_forward", "death_back_headshot"]
	},
	"zombiehelm": {
		"scene": preload("res://assets/models/zombiehelm.glb"), "source_height": 1.78, "height": 1.78, "set": "zombie",
		"maps": "res://assets/models/zombiehelm_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.607, "eye_gap": 0.034, "eye_center": -0.005, "eye_size": 0.008,
		"metallic": 1.0,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "headbutt"], "pace": [0.6, 1.5]}
	},
	# [hive] The Hive's staff, turned: ordinary infected in the clothes of the people who worked there, rigged like the
	# [hive] normalzombie (same bones, same clips). boomer2 is the second model of the exploding infected.
	# "mission": 2 - only the second mission brings them (HiveDirector.STAFF), so they are prepared when a night
	# there begins and not at the start of the game (see warm_up). The maps of all eight are imported smaller than
	# they were drawn (process/size_limit in their .import files: normal map 1024, roughness and metallic 512 -
	# 4.3 MB on the graphics card instead of 13.3 each; a close-up shows no difference).
	"hive_nurse": {
		"scene": preload("res://assets/models/hive_nurse.glb"), "mission": 2, "source_height": 1.8, "height": 1.8, "set": "zombie",
		"maps": "res://assets/models/hive_nurse_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.667, "eye_gap": 0.0345, "eye_center": 0.0025, "eye_size": 0.009,
		"metallic": 1.0,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.6, 1.5]},
		"deaths": ["death_back", "death_from_front", "death_side", "death_side_left", "death_dying_back", "death_fall_back", "death_headshot", "death_forward", "death_from_back", "death_fall_forward", "death_bow_forward", "death_from_right", "death_drop_left", "death_from_left", "death_drop_right", "death_fly_back"]
	},
	"hive_worker": {
		"scene": preload("res://assets/models/hive_worker.glb"), "mission": 2, "source_height": 1.72, "height": 1.72, "set": "zombie",
		"maps": "res://assets/models/hive_worker_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.581, "eye_gap": 0.0338, "eye_center": -0.0023, "eye_size": 0.009,
		"metallic": 1.0,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.6, 1.5]}
	},
	"hive_lab": {
		"scene": preload("res://assets/models/hive_lab.glb"), "mission": 2, "source_height": 1.74, "height": 1.74, "set": "zombie",
		"maps": "res://assets/models/hive_lab_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.595, "eye_gap": 0.033, "eye_center": -0.003, "eye_size": 0.009,
		"metallic": 1.0,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.6, 1.5]}
	},
	"hive_security": {
		"scene": preload("res://assets/models/hive_security.glb"), "mission": 2, "source_height": 1.8, "height": 1.8, "set": "zombie",
		"maps": "res://assets/models/hive_security_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.657, "eye_gap": 0.0325, "eye_center": 0.009, "eye_size": 0.009,
		"metallic": 1.0,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.6, 1.5]}
	},
	"hive_scientist": {
		"scene": preload("res://assets/models/hive_scientist.glb"), "mission": 2, "source_height": 1.8, "height": 1.8, "set": "zombie",
		"maps": "res://assets/models/hive_scientist_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.617, "eye_gap": 0.0385, "eye_center": 0.0, "eye_size": 0.009,
		"metallic": 1.0,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.6, 1.5]}
	},
	"hive_scientist2": {
		"scene": preload("res://assets/models/hive_scientist2.glb"), "mission": 2, "source_height": 1.78, "height": 1.78, "set": "zombie",
		"maps": "res://assets/models/hive_scientist2_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.638, "eye_gap": 0.0337, "eye_center": -0.0043, "eye_size": 0.009,
		"metallic": 1.0,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.6, 1.5]},
		"deaths": ["death_back", "death_drop_back", "death_from_front", "death_side", "death_side_left", "death_dying_back", "death_fall_back", "death_headshot", "death_forward", "death_from_back", "death_fall_forward", "death_bow_forward", "death_back_headshot", "death_drop_left", "death_drop_right", "death_fly_back"]
	},
	"hive_civilian": {
		"scene": preload("res://assets/models/hive_civilian.glb"), "mission": 2, "source_height": 1.78, "height": 1.78, "set": "zombie",
		"maps": "res://assets/models/hive_civilian_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.655, "eye_gap": 0.036, "eye_center": -0.001, "eye_size": 0.009,
		"metallic": 1.0,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.6, 1.5]}
	},
	# [figures] Four more looks of 2026-10-16 (his Meshy models bürozombie, bürozombie2, laborzombie, soldatzombie),
	# prepared like the Hive's staff (tools of the workshop Nachtwache-Modelle/figuren): 30,000 triangles, 22 bones,
	# maps baked over at 2048 and imported smaller (normal 1024, roughness and metallic 512). The soldier is no
	# staff of the Hive: he comes on the farm too, now and then (Infected.TYPES.mauler.rare).
	# A woman of the administration: white blouse, dark trousers, ID card, long hair.
	"hive_office": {
		"scene": preload("res://assets/models/hive_office.glb"), "mission": 2, "source_height": 1.7, "height": 1.7, "set": "zombie",
		"maps": "res://assets/models/hive_office_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.558, "eye_gap": 0.0355, "eye_center": 0.0015, "eye_size": 0.009,
		"metallic": 1.0,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.6, 1.5]}
	},
	# A man of the administration in a dark blue suit and tie.
	"hive_office2": {
		"scene": preload("res://assets/models/hive_office2.glb"), "mission": 2, "source_height": 1.8, "height": 1.8, "set": "zombie",
		"maps": "res://assets/models/hive_office2_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.636, "eye_gap": 0.034, "eye_center": 0, "eye_size": 0.009,
		"metallic": 1.0,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.6, 1.5]},
		# (Thrown back hard he would lie 0.16 m deep in the floor: that fall is left out.)
		"deaths": ["death_back", "death_drop_back", "death_from_front", "death_side", "death_side_left", "death_dying_back", "death_fall_back", "death_headshot", "death_forward", "death_from_back", "death_fall_forward", "death_bow_forward", "death_back_headshot", "death_from_right", "death_drop_left", "death_from_left", "death_drop_right"]
	},
	# A scientist in an open lab coat over a grey shirt, with an ID card.
	"hive_lab2": {
		"scene": preload("res://assets/models/hive_lab2.glb"), "mission": 2, "source_height": 1.78, "height": 1.78, "set": "zombie",
		"maps": "res://assets/models/hive_lab2_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.61, "eye_gap": 0.035, "eye_center": 0, "eye_size": 0.009,
		"metallic": 1.0,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.6, 1.5]},
		# (His coat is wide: in five falls it sinks 0.15-0.18 m into the floor, which are left out.)
		"deaths": ["death_back", "death_from_front", "death_dying_back", "death_fall_back", "death_headshot", "death_forward", "death_from_back", "death_bow_forward", "death_back_headshot", "death_from_right", "death_drop_left", "death_from_left", "death_drop_right"]
	},
	# A soldier in a camouflage uniform with a belt of pouches and a holster.
	"zombie_soldier": {
		"scene": preload("res://assets/models/zombie_soldier.glb"), "source_height": 1.82, "height": 1.82, "set": "zombie",
		"maps": "res://assets/models/zombie_soldier_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.674, "eye_gap": 0.036, "eye_center": -0.0005, "eye_size": 0.009,
		"metallic": 1.0,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.6, 1.5]}
	},
	"boomer2": {
		"scene": preload("res://assets/models/boomer2.glb"), "source_height": 1.85, "height": 1.85, "set": "zombie",
		"maps": "res://assets/models/boomer2_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.688, "eye_gap": 0.0445, "eye_center": -0.0015, "eye_size": 0.012,
		"metallic": 1.0,
		"moves": {"run": ["run"], "walk": ["shamble"], "attacks": ["punch"], "pace": [0.6, 1.5]},
		# It never lies down: it bursts, like the charger. No fall is allowed (the check of every fall in _arsenal skips such a kind).
		"deaths": []
	},
	# [burster 2026-12-12] The small exploding infected ("Platzer", Infected.TYPES.burster): a Meshy figure of
	# 12,000 triangles on a Meshy rig (tools/blender_make_burster.py); "glow": what shines of it (its growths).
	"burster": {
		"scene": preload("res://assets/models/burster.glb"), "source_height": 1.65, "height": 1.65, "set": "zombie",
		"glow": "res://assets/models/burster_glow.jpg",
		"eye_color": Color(1.0, 0.45, 0.08), "eye_height": 1.529, "eye_gap": 0.031, "eye_center": 0.0, "eye_size": 0.0085,
		"metallic": 0.0,
		"moves": {"run": ["run", "feral"], "walk": ["shamble", "drag"], "attacks": ["punch"], "pace": [0.6, 1.7]},
		# (It bursts, like the Charger: no fall.)
		"deaths": []
	},
	# [enemies 2026-10-24] The heavier Striker (Infected.TYPES.striker.rare): a woman in a gas mask and a torn
	# overall with bags of explosives; her growths burst much harder. Prepared like the figures (30,000 triangles,
	# 22 bones, maps baked over at 2048).
	"striker2": {
		"scene": preload("res://assets/models/striker2.glb"), "source_height": 1.76, "height": 1.76, "set": "zombie",
		"maps": "res://assets/models/striker2_",
		"eye_color": Color(1.0, 0.72, 0.15), "eye_height": 1.63, "eye_gap": 0.032, "eye_center": 0.001, "eye_size": 0.009,
		"metallic": 1.0,
		"moves": {"run": ["feral"], "walk": ["creep"], "attacks": ["punch", "swipe", "punch_left", "swipe_left", "kick"], "pace": [0.7, 1.75]},
		# (Falling forward her bags sink 0.18 m into the floor: that fall is left out.)
		"deaths": ["death_back", "death_back_headshot", "death_bow_forward", "death_drop_back", "death_drop_left", "death_drop_right", "death_dying_back", "death_fall_back", "death_fall_forward", "death_fly_back", "death_from_back", "death_from_front", "death_from_left", "death_from_right", "death_headshot", "death_side", "death_side_left"]
	},
	# [enemies 2026-10-24] The Weed infected (Infected.TYPES.mauler.rare): a hazmat suit overgrown with hemp, a
	# glowing violet eye behind the mask. When it dies it bursts into a green cloud that gets survivors high
	# (WeedHaze). Prepared like striker2.
	"weedzombie": {
		"scene": preload("res://assets/models/weedzombie.glb"), "source_height": 1.84, "height": 1.84, "set": "zombie",
		"maps": "res://assets/models/weedzombie_",
		"eye_color": Color(0.75, 0.3, 1.0), "eye_height": 1.643, "eye_gap": 0.026, "eye_center": 0.0025, "eye_size": 0.01,
		"metallic": 1.0,
		"moves": {"run": ["run", "run", "feral"], "walk": ["shamble", "drag", "creep"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.6, 1.5]},
		# (The plants stand far out of the suit: in most falls they would reach 0.2-0.3 m into the floor.)
		"deaths": ["death_headshot", "death_dying_back", "death_fall_back", "death_drop_left", "death_drop_right"]
	},
	# [gnomes 2026-10-26] The garden gnomes of the Weed high (WeedVisions): two Meshy gnomes, rigged like the figures
	# (16,000 triangles, 22 bones), one metre tall in the file; WeedVisions sizes each one.
	# Prepared at the start of every night like the others: on the spot the two would hold the game for 0.3 s.
	"gnome": {
		"scene": preload("res://assets/models/gnome.glb"), "source_height": 1.0, "height": 1.0, "set": "zombie",
		"maps": "res://assets/models/gnome_",
		"eye_color": Color(0.55, 1.0, 0.3), "eye_height": 0.656, "eye_gap": 0.045, "eye_center": 0.0015, "eye_size": 0.008,
		"metallic": 1.0,
		"moves": {"run": ["run", "feral"], "walk": ["shamble"], "attacks": ["swipe", "punch", "swipe_left", "punch_left", "kick", "headbutt"], "pace": [0.7, 2.8]},
		# (Shot in the back of the head his hat would reach 0.17 m into the floor: that fall is left out.)
		"deaths": ["death_back", "death_forward", "death_side", "death_headshot", "death_from_back", "death_from_front", "death_from_right", "death_drop_back", "death_drop_left", "death_from_left", "death_drop_right", "death_side_left", "death_dying_back", "death_fall_back", "death_fall_forward", "death_fly_back", "death_bow_forward"]
	},
	"gnome2": {
		"scene": preload("res://assets/models/gnome2.glb"), "source_height": 1.0, "height": 1.0, "set": "zombie",
		"maps": "res://assets/models/gnome2_",
		"eye_color": Color(0.8, 0.35, 1.0), "eye_height": 0.689, "eye_gap": 0.029, "eye_center": 0.003, "eye_size": 0.008,
		"metallic": 1.0,
		"moves": {"run": ["feral", "run"], "walk": ["creep"], "attacks": ["punch", "swipe", "punch_left", "swipe_left", "kick", "headbutt"], "pace": [0.7, 2.8]},
		# (Three falls take his hat 0.16-0.2 m into the floor or leave his hips too low: they are left out.)
		"deaths": ["death_forward", "death_side", "death_headshot", "death_from_back", "death_from_front", "death_from_right", "death_drop_back", "death_drop_left", "death_from_left", "death_drop_right", "death_side_left", "death_fall_back", "death_fall_forward", "death_fly_back", "death_bow_forward"]
	},
	"stalker": {
		"scene": preload("res://assets/models/stalker.glb"), "source_height": 2.0, "height": 2.0, "set": "zombie",
		"maps": "res://assets/models/stalker_",
		"eye_color": Color(0.85, 0.95, 1.0), "eye_height": 1.892, "eye_gap": 0.038, "eye_center": -0.002, "eye_size": 0.011,
		"metallic": 1.0,
		"deaths": ["death_back", "death_headshot", "death_forward", "death_from_back", "death_from_left", "death_from_right", "death_drop_left", "death_drop_right", "death_dying_back", "death_fall_back", "death_bow_forward", "death_back_headshot"],
		"moves": {"run": ["feral"], "walk": ["creep"], "attacks": ["swipe", "swipe_left", "punch", "punch_left"], "pace": [0.6, 1.6]}
	},
	"leech": {
		"scene": preload("res://assets/models/smallzombie.glb"), "source_height": 1.15, "height": 1.15, "set": "zombie",
		"maps": "res://assets/models/smallzombie_",
		"eye_color": Color(0.75, 1.0, 0.3), "eye_height": 0.956, "eye_gap": 0.053, "eye_center": 0.003, "eye_size": 0.008,
		"metallic": 1.0,
		"deaths": ["death_back", "death_headshot", "death_from_back", "death_from_left", "death_from_right", "death_drop_left", "death_drop_right", "death_side", "death_side_left", "death_dying_back", "death_fall_back", "death_fly_back"],
		"moves": {"run": ["feral"], "walk": ["creep"], "attacks": ["headbutt", "punch", "swipe"], "pace": [0.7, 2.2]}
	},
	"crusher": {
		"scene": preload("res://assets/models/crusher.glb"), "source_height": 1.7, "height": 2.65, "set": "mutant",
		# Where its head's hit zone sits (see skull_position): metres above its eyes along the
		# head's own up, and behind them - its skull and cap reach half a metre over its eyes.
		"skull": Vector2(0.17, 0.06),
		"eye_color": Color(0.2, 0.55, 1.0), "eye_height": 1.579, "eye_gap": 0.025, "eye_center": 0.0, "eye_size": 0.0065,
		"metallic": 0.18,
		"moves": {"run": ["mutant_run"], "walk": ["mutant_walk"], "attacks": ["slam", "mutant_swipe", "mutant_punch"], "pace": [0.5, 1.5]}
	},
	"charger": {
		"scene": preload("res://assets/models/charger.glb"), "source_height": 1.835, "height": 1.82, "set": "zombie",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.669, "eye_gap": 0.045, "eye_center": -0.0055, "eye_size": 0.008,
		"metallic": 0.0,
		"moves": {"run": ["run"], "walk": ["shamble"], "attacks": ["punch"], "pace": [0.6, 1.5]}
	},
	# [spiker 2026-11-17] The Spiker ("Stachler", Infected.TYPES.spiker): Henry's Meshy model with bony spines out
	# of its back, on its own skeleton (53 bones), 32,000 triangles. Its gaits, blows, falls and its two poses at
	# its prey are recorded motions put on it by tools/blender_spiker_motions.py (2026-12-13) and come in the file ("bundled", see
	# SPIKER_CLIPS); everything else (flinches, idle acts) it gets retargeted like the others.
	"spiker": {
		"scene": preload("res://assets/models/spiker.glb"), "source_height": 1.9, "height": 1.9, "set": "zombie",
		"maps": "res://assets/models/spiker_", "bundled": "spk_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.692, "eye_gap": 0.036, "eye_center": 0.021, "eye_size": 0.009,
		"metallic": 0.1, "idle": "spk_idle",
		"moves": {"run": ["spk_run"], "walk": ["spk_walk"], "attacks": ["spk_slash", "spk_slash_left", "spk_lunge"], "pace": [0.45, 1.7]},
		# Its own falls only: on its back the spines would go through the floor.
		"deaths": ["spk_death_forward", "spk_death_side"], "own_falls": true
	},
	# [spiker2 2026-12-12] The second look of the Spiker: Henry's Meshy figure with spines all over the body, 10,000
	# triangles, his own rig. Its clips are Meshy motions made from words and Mixamo's for
	# the blows, cut and timed by tools/blender_spiker_motions.py.
	"spiker2": {
		"scene": preload("res://assets/models/spiker2.glb"), "source_height": 1.9, "height": 1.9, "set": "zombie",
		"maps": "res://assets/models/spiker2_", "bundled": "spk2_",
		"eye_color": Color(1.0, 0.13, 0.05), "eye_height": 1.811, "eye_gap": 0.031, "eye_center": 0.0086, "eye_size": 0.008,
		"metallic": 0.1, "idle": "spk2_idle",
		"moves": {"run": ["spk2_run"], "walk": ["spk2_walk"], "attacks": ["spk2_slash", "spk2_slash_left", "spk2_lunge"], "pace": [0.6, 1.6]},
		"deaths": ["spk2_death_forward", "spk2_death_side"], "own_falls": true
	},
	# (2026-12-13) The figures of the farm's events, made with Meshy after Henry's pictures and
	# with motions of their own (tools/blender_make_event_figures.py). No glowing beads for
	# eyes: what glows on them is painted into their glow texture.
	"fire_zombie": {
		"scene": preload("res://assets/models/fire_zombie.glb"), "source_height": 1.8, "height": 1.8, "set": "zombie",
		"maps": "res://assets/models/fire_zombie_", "glow": 2.2, "bundled": "fz_", "metallic": 0.0, "idle": "fz_idle",
		"moves": {"run": ["fz_run"], "walk": ["fz_walk"], "attacks": ["fz_attack"], "pace": [0.6, 1.5]},
		"deaths": ["fz_death_forward"], "own_falls": true
	},
	"bio_brute": {
		"scene": preload("res://assets/models/bio_brute.glb"), "source_height": 2.2, "height": 2.35, "set": "zombie",
		"maps": "res://assets/models/bio_brute_", "glow": 2.0, "bundled": "brt_", "metallic": 0.1, "idle": "brt_idle",
		"moves": {"run": ["brt_run"], "walk": ["brt_walk"], "attacks": ["brt_slash", "brt_smash"], "pace": [0.6, 1.5]},
		"deaths": ["brt_death_forward"], "own_falls": true
	},
	# (v1.02) The six mutants of the later rounds (Mutant, MutantVisual), made the same way:
	# tools/blender_make_mutants.py.
	"boner": {
		"scene": preload("res://assets/models/boner.glb"), "source_height": 1.95, "height": 2.05, "set": "zombie",
		"maps": "res://assets/models/boner_", "bundled": "bon_", "metallic": 0.1, "idle": "bon_idle",
		"moves": {"run": ["bon_walk"], "walk": ["bon_walk"], "attacks": ["bon_slash", "bon_cleave"], "pace": [0.6, 2.6]},
		"deaths": ["bon_death_forward", "bon_death_side"], "own_falls": true
	},
	"aberration": {
		"scene": preload("res://assets/models/aberration.glb"), "source_height": 2.0, "height": 2.05, "set": "zombie",
		"maps": "res://assets/models/aberration_", "bundled": "abr_", "metallic": 0.1, "idle": "abr_idle",
		"moves": {"run": ["abr_walk"], "walk": ["abr_walk"], "attacks": ["abr_smash"], "pace": [0.6, 2.6]},
		"deaths": ["abr_death_forward"], "own_falls": true
	},
	"stitchborn": {
		"scene": preload("res://assets/models/stitchborn.glb"), "source_height": 1.85, "height": 1.85, "set": "zombie",
		"maps": "res://assets/models/stitchborn_", "bundled": "sti_", "metallic": 0.1, "idle": "sti_idle",
		"moves": {"run": ["sti_run"], "walk": ["sti_walk"], "attacks": ["sti_slash", "sti_grab"], "pace": [0.6, 1.5]},
		"deaths": ["sti_death_forward", "sti_death_side"], "own_falls": true
	},
	"sporehost": {
		"scene": preload("res://assets/models/sporehost.glb"), "source_height": 1.95, "height": 2.0, "set": "zombie",
		"maps": "res://assets/models/sporehost_", "glow": 1.6, "bundled": "spo_", "metallic": 0.1, "idle": "spo_idle",
		"moves": {"run": ["spo_walk"], "walk": ["spo_walk"], "attacks": ["spo_slash"], "pace": [0.6, 2.6]},
		"deaths": ["spo_death_forward", "spo_death_side"], "own_falls": true
	},
	"amalgam": {
		"scene": preload("res://assets/models/amalgam.glb"), "source_height": 2.4, "height": 2.4, "set": "zombie",
		"maps": "res://assets/models/amalgam_", "glow": 2, "bundled": "ama_", "metallic": 0.1, "idle": "ama_idle",
		"moves": {"run": ["ama_walk"], "walk": ["ama_walk"], "attacks": ["ama_slash", "ama_smash", "punch"], "pace": [0.6, 2.3]},
		"deaths": ["ama_death_forward"], "own_falls": true
	},
	"riplasher": {
		"scene": preload("res://assets/models/riplasher.glb"), "source_height": 2.2, "height": 2.25, "set": "zombie",
		"maps": "res://assets/models/riplasher_", "bundled": "rip_", "metallic": 0.1, "idle": "rip_idle",
		"moves": {"run": ["rip_run"], "walk": ["rip_walk"], "attacks": ["rip_slash"], "pace": [0.6, 1.9]},
		"deaths": ["rip_death_forward"], "own_falls": true
	}
}
## The clips in the Spiker's file, under their names in the game ("spk_" + the name in the file). speed: ground
## speed in m/s they were made for (printed by tools/blender_spiker_motions.py), strike: when the claw lands.
const SPIKER_CLIPS := {
	"spk_idle": {"loop": true}, "spk_walk": {"loop": true, "speed": 1.41}, "spk_run": {"loop": true, "speed": 2.53},
	"spk_slash": {"strike": 0.42}, "spk_slash_left": {"strike": 0.42}, "spk_lunge": {"strike": 0.52},
	"spk_threat": {}, "spk_watch": {"loop": true},
	"spk_death_forward": {"fall": true}, "spk_death_side": {"fall": true},
	"spk2_idle": {"loop": true}, "spk2_walk": {"loop": true, "speed": 0.68}, "spk2_run": {"loop": true, "speed": 3.15},
	"spk2_slash": {"strike": 0.42}, "spk2_slash_left": {"strike": 0.42}, "spk2_lunge": {"strike": 0.52}, "spk2_flinch": {},
	"spk2_threat": {}, "spk2_watch": {"loop": true},
	"spk2_death_forward": {"fall": true}, "spk2_death_side": {"fall": true},
	"fz_idle": {"loop": true}, "fz_walk": {"loop": true, "speed": 0.85}, "fz_run": {"loop": true, "speed": 5.32}, "fz_attack": {"strike": 0.52}, "fz_death_forward": {"fall": true},
	"brt_idle": {"loop": true}, "brt_walk": {"loop": true, "speed": 1.07}, "brt_run": {"loop": true, "speed": 2.54},
	"brt_slash": {"strike": 0.45}, "brt_smash": {"strike": 0.95}, "brt_roar": {}, "brt_death_forward": {"fall": true},
	"bon_idle": {"loop": true}, "bon_walk": {"loop": true, "speed": 0.35}, "bon_slash": {"strike": 0.85}, "bon_cleave": {"strike": 1.2}, "bon_roar": {}, "bon_death_forward": {"fall": true}, "bon_death_side": {"fall": true},
	"abr_idle": {"loop": true}, "abr_walk": {"loop": true, "speed": 0.39}, "abr_lash": {}, "abr_smash": {"strike": 1.0}, "abr_death_forward": {"fall": true},
	"sti_idle": {"loop": true}, "sti_walk": {"loop": true, "speed": 0.88}, "sti_run": {"loop": true, "speed": 5.55}, "sti_slash": {"strike": 0.6}, "sti_grab": {"strike": 0.5}, "sti_climb": {"loop": true}, "sti_death_forward": {"fall": true}, "sti_death_side": {"fall": true},
	"spo_idle": {"loop": true}, "spo_walk": {"loop": true, "speed": 0.42}, "spo_slash": {"strike": 0.65}, "spo_cast": {}, "spo_death_forward": {"fall": true}, "spo_death_side": {"fall": true},
	"ama_idle": {"loop": true}, "ama_walk": {"loop": true, "speed": 1.39}, "ama_slash": {"strike": 0.95}, "ama_smash": {"strike": 0.75}, "ama_spit": {}, "ama_roar": {}, "ama_death_forward": {"fall": true},
	"rip_idle": {"loop": true}, "rip_walk": {"loop": true, "speed": 0.72}, "rip_run": {"loop": true, "speed": 2.56}, "rip_slash": {"strike": 0.45}, "rip_roar": {}, "rip_death_forward": {"fall": true}
}
## Clips that came in a model's own file: name -> what _clip says about it.
static var bundled_clips: Dictionary = {}
## The animations read out of such a file, until the kind's library is built.
static var bundled_waiting: Dictionary = {}

## Bones generated for the unrigged Charger mesh: name, parent index, model position.
const CHARGER_BONES := [
	["hips", -1, Vector3(0, 0.67, 0)], ["spine", 0, Vector3(0, 0.92, 0)], ["chest", 1, Vector3(0, 1.27, 0)],
	["neck", 2, Vector3(0, 1.5, 0)], ["head", 3, Vector3(0, 1.58, 0)],
	["clav_a", 2, Vector3(-0.2, 1.42, 0)], ["arm_a", 5, Vector3(-0.33, 1.42, 0)], ["fore_a", 6, Vector3(-0.62, 1.42, 0)], ["hand_a", 7, Vector3(-0.88, 1.42, 0)],
	["clav_b", 2, Vector3(0.2, 1.42, 0)], ["arm_b", 9, Vector3(0.33, 1.42, 0)], ["fore_b", 10, Vector3(0.62, 1.42, 0)], ["hand_b", 11, Vector3(0.88, 1.42, 0)],
	["thigh_a", 0, Vector3(-0.17, 0.59, 0)], ["shin_a", 13, Vector3(-0.19, 0.3, 0)], ["foot_a", 14, Vector3(-0.2, 0.08, 0)],
	["thigh_b", 0, Vector3(0.17, 0.59, 0)], ["shin_b", 16, Vector3(0.19, 0.3, 0)], ["foot_b", 17, Vector3(0.2, 0.08, 0)]
]
const CHARGER_LIFT := 0.9192
const LIMBS := ["clav", "upper", "fore", "hand", "thigh", "shin", "foot", "toe"]

static var source: Dictionary = {}
## The clips of MORE, sampled on their own rig.
static var more: Dictionary = {}
static var rigs: Dictionary = {}
static var libraries: Dictionary = {}
static var materials: Dictionary = {}
static var eye_materials: Dictionary = {}
static var eye_offsets: Dictionary = {}
## What shows that a Medic's gas has strengthened a body: eyes of another colour, a green
## sheen that crawls over the skin, and a glow on the arms.
const BUFF_COLOR := Color(0.38, 1.0, 0.18)
const SHEEN_CODE := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.38, 1.0, 0.18);
void fragment() {
	// Bright where the skin turns away from the eye, and in bands that crawl upwards.
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float bands = 0.55 + 0.45 * sin(world.y * 16.0 - TIME * 5.0);
	float pulse = 0.8 + 0.2 * sin(TIME * 6.5);
	ALBEDO = tint * (rim * 0.85 + 0.015) * bands * pulse;
}
"""
static var sheen: ShaderMaterial
static var buff_eye: StandardMaterial3D
static var buff_glow: StandardMaterial3D
static var charger_mesh: ArrayMesh
## The Crusher's shell (v1.00, Henry: nothing futuristic): its body swells and the skin turns
## to callus, patch by patch. Thick crusts the colour of old bone and dried blood push out of
## it, between them it tears open, and raw flesh pulses in the cracks. The eyes run full of
## blood, and a dull red light lies on it so that it reads at night too.
## SHELL_PLATES: how many crusts lie across the skin's texture.
const SHELL_COLOR := Color(0.75, 0.1, 0.05)
const SHELL_PLATES := 26.0
const SHELL_CODE := """shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.75, 0.1, 0.05);
uniform float plates = 26.0;
uniform float amount = 0.0;
uniform float flare = 0.0;
uniform float swelling = 0.03;
uniform sampler2D skin : source_color, hint_default_white, filter_linear_mipmap;
vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i).x, hash2(i + vec2(1, 0)).x, f.x), mix(hash2(i + vec2(0, 1)).x, hash2(i + vec2(1, 1)).x, f.x), f.y);
}
// x: how far from the nearest crack, y: which crust it is.
vec2 crust(vec2 p) {
	p += (vec2(noise(p * 2.3), noise(p * 2.3 + 17.0)) - 0.5) * 0.75;
	vec2 cell = floor(p);
	vec2 in_cell = fract(p);
	float first = 8.0;
	float second = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 to = vec2(float(x), float(y));
			vec2 seed = hash2(cell + to);
			float gap = length(to + seed - in_cell);
			if (gap < first) {
				second = first;
				first = gap;
				id = seed.x;
			} else if (gap < second) {
				second = gap;
			}
		}
	}
	return vec2(second - first, id);
}
void vertex() {
	// The body swells under it, here more and there less.
	float lump = 0.35 + 0.65 * noise(UV * 14.0);
	VERTEX += NORMAL * swelling * amount * lump / max(length(MODEL_MATRIX[0].xyz), 0.0001);
}
void fragment() {
	vec2 c = crust(UV * plates);
	float grain = noise(UV * plates * 9.0) * 0.6 + noise(UV * plates * 23.0) * 0.4;
	float height = smoothstep(0.02, 0.3, c.x) * 0.75 + grain * 0.25;
	float crack = 1.0 - smoothstep(0.015, 0.085, c.x + (grain - 0.5) * 0.05);
	vec3 bone = mix(vec3(0.022, 0.012, 0.009), vec3(0.115, 0.082, 0.055), clamp(height * 0.85 + (c.y - 0.5) * 0.5, 0.0, 1.0));
	vec3 flesh = vec3(0.075, 0.004, 0.003);
	float pulse = 0.55 + 0.45 * sin(TIME * 5.5 + c.y * 4.0);
	ALBEDO = mix(bone * (0.65 + grain * 0.6), flesh, crack);
	ROUGHNESS = mix(0.88, 0.28, crack);
	SPECULAR = mix(0.25, 0.6, crack);
	// The crusts stand out: the light catches their edges.
	vec3 across = dFdx(VERTEX);
	vec3 up = dFdy(VERTEX);
	vec3 r1 = cross(up, NORMAL);
	vec3 r2 = cross(NORMAL, across);
	float area = dot(across, r1);
	vec3 slope = sign(area) * (dFdx(height) * r1 + dFdy(height) * r2);
	NORMAL = normalize(max(abs(area), 1e-7) * NORMAL - slope * 0.022);
	EMISSION = tint * crack * (0.015 + 0.05 * pulse + flare * 0.3) * amount;
	// It creeps over the skin patch by patch, from many places at once.
	float comes = noise(UV * 9.0) * 0.75 + c.y * 0.25;
	// It is the skin that turns, not what he wears: cap, vest and trousers (dark in his
	// picture) are only grown over at their edges.
	vec3 base = texture(skin, UV).rgb;
	float bare = smoothstep(0.045, 0.14, max(base.r, max(base.g, base.b)) + (grain - 0.5) * 0.05);
	ALPHA = smoothstep(comes - 0.12, comes + 0.04, amount * 1.2) * bare;
}
"""
static var shell_code: Shader
## The Crusher's guard (see _raise_guard), in the measures of its skeleton: which arm (0 its
## right, 1 its left), how far before the eyes the forearm lies, where along the forearm
## (0 elbow, 1 wrist) the eyes are behind it, how the forearm lies (across to the other
## side, upwards), where the elbow is kept (out to its own side, down, forward), and how far
## the head is drawn in behind it (radians).
const GUARD_ARM := 1
const GUARD_FRONT := 0.12
const GUARD_ALONG := 0.5
const GUARD_LIE := Vector2(1.0, 0.45)
const GUARD_ELBOW := Vector3(0.75, 0.2, 0.65)
const GUARD_TUCK := 0.22
## How far above the eyes the middle of the forearm lies (the head is ducked behind it).
const GUARD_RISE := 0.045
## The rest of the body behind the guard (radians, as far as the guard is up): how far the
## back hunches, how far the trunk twists the guarding shoulder forward, how far the head
## turns away from the arm and leans over, how the guarding shoulder rolls in and up, how
## far the other arm drops into a hanging claw (0 to 1), and the tremble and sway of a body
## that holds itself together (radians, and seconds of one sway).
const GUARD_HUNCH := 0.32
const GUARD_TWIST := 0.22
const GUARD_TURN := 0.38
const GUARD_LEAN := 0.14
const GUARD_ROLL := Vector2(0.3, 0.12)
const GUARD_CLAW := 0.6
const GUARD_TREMBLE := 0.035
const GUARD_SWAY := Vector2(0.06, 3.1)
## How the guard comes and goes: a spring - fast up with a little overshoot, slower down
## with a sag (stiffness, damping, up and down) - and how hard a blow on the arm jolts it.
const GUARD_SPRING := Vector4(70.0, 12.0, 38.0, 10.5)
const GUARD_JOLT := 0.9
static var shell_eye: StandardMaterial3D

var kind := "mauler_hazmat"
var config: Dictionary
var moves: Dictionary
var rig: Dictionary
var skeleton: Skeleton3D
var mesh_instance: MeshInstance3D
var player: AnimationPlayer
var holder: Node3D
var eyes: Node3D
var model_scale := 1.0
## How this skeleton's stride compares to the Mixamo source character.
var stride_scale := 1.0
var state := "move"
var gait := ""
var busy_left := 0.0
var phase := 0.0
var clock := 0.0
var move := 0.0
## Metres the current clip wants the body to move along its facing this frame.
var travel := 0.0
var travel_clip := ""
var travel_last := 0.0
var flinch := 0.0
var flinch_side := 1.0
var dying := false
var death_time := 0.0
var dissolving := false
var swell := 0.0
var duck := 0.0
var buffed := false
var buff_marks: Array[Node3D] = []
## The Crusher's shell as it is shown: its state ("", "tell" or "on"), how much of it lies
## over the skin (0 to 1), the seconds it has been in that state, and the flare that
## answers a hit on it.
var shell_state := ""
var shell := 0.0
var shell_for := 0.0
var shell_flare := 0.0
var shell_skin: ShaderMaterial
var shell_lamp: OmniLight3D
## The Crusher's guard: whether its forearm is wanted before its face, and how far up it
## is (0 to 1). It comes down by itself for whatever is no walking: a blow, a leap, a roar.
var guard_on := false
var guard := 0.0
var guard_speed := 0.0
## A blow on the guard: it jolts the arm and the head back, and dies away.
var guard_jolt := 0.0
## A dead body that has fallen loose (see topple): its parts, parents first, each
## {bone, body, offset} with the offset from the part to its bone; the joints between them;
## the seconds it has lain loose and the seconds it has lain still. The parts are gone
## once it is frozen where it lies; `loose_body` stays set, so no clip moves it again.
var loose_body := false
var limbs: Array = []
var limb_joints: Array[Joint3D] = []
var loose_for := 0.0
var still_for := 0.0
var fell_from := 0.0
## Bones torn off (sever): their parts are gone, and nothing loose drives them again.
var cut_bones: Array[int] = []
## (v0.89) Life while it stands: how much it is standing (0 walking, 1 still), the head's
## twitch (where it jerks to, where it is now, seconds to the next), and how far it leans
## into a quick step sideways (-1..1, from how it really moves, so a guest sees it too).
var still := 0.0
var twitch_goal := Vector3.ZERO
var twitch_now := Vector3.ZERO
var twitch_left := 2.0
var lean := 0.0
var last_spot := Vector3.INF
## (v0.89) The streaks the glowing eyes draw: world-space points [time, left, right] of the
## last TRAIL_TIME seconds, drawn as two fading ribbons with a glow round each eye.
const TRAIL_TIME := 0.35
const TRAIL_RANGE := 45.0
static var trail_materials: Dictionary = {}
static var trail_texture: GradientTexture2D
var trail: MeshInstance3D
var trail_mesh: ImmediateMesh
var trail_points: Array = []
## Clips one standing about may play now and then (see idle_act).
const IDLE_ACTS := ["feed", "writhe", "scream", "flinch", "recoil_left", "zidle_scratch", "zidle_look", "zidle_twitch", "zscream"]

func _ready() -> void:
	config = KINDS[kind]
	# Every individual settles on one walk and one run, so a horde does not move in step.
	moves = (config.moves as Dictionary).duplicate()
	moves["run"] = (moves.run as Array).pick_random()
	moves["walk"] = (moves.walk as Array).pick_random()
	model_scale = float(config.height) / float(config.source_height)
	holder = Node3D.new()
	holder.name = "Model"
	# The source models face +Z; characters in this game face -Z.
	holder.rotation.y = PI
	holder.scale = Vector3.ONE * model_scale
	add_child(holder)
	if kind == "charger":
		_build_charger()
	else:
		var imported := (config.scene as PackedScene).instantiate() as Node3D
		holder.add_child(imported)
		skeleton = _find(imported, "Skeleton3D") as Skeleton3D
		mesh_instance = _find(imported, "MeshInstance3D") as MeshInstance3D
		var bundled := _find(imported, "AnimationPlayer") as AnimationPlayer
		if bundled != null:
			if config.has("bundled") and not libraries.has(kind):
				_keep_bundled(bundled)
			bundled.free()
	if not rigs.has(kind):
		rigs[kind] = _analyse(skeleton)
	rig = rigs[kind]
	if not libraries.has(kind):
		libraries[kind] = _bake(skeleton, rig, str(config.set))
		_add_more(libraries[kind], skeleton, rig, str(config.set))
		_add_bundled(libraries[kind], skeleton, rig)
	stride_scale = float(rig.leg_length) / float(source.leg_length)
	if not materials.has(kind):
		materials[kind] = _material()
	mesh_instance.material_override = materials[kind]
	player = AnimationPlayer.new()
	player.name = "Clips"
	skeleton.get_parent().add_child(player)
	player.add_animation_library("", libraries[kind])
	# Advanced by hand so the procedural layer can be applied right after each step.
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_build_eyes()
	_build_trail()
	# (v0.89) Each one stands its own way; the ordinary ones may walk, run and strike with
	# the newer clips too (see OWN_*).
	var stands: Array = OWN_IDLES.filter(func(c): return player.has_animation(c))
	moves["idle"] = stands.pick_random() if not stands.is_empty() else "idle"
	if config.has("idle") and player.has_animation(str(config.idle)):
		moves["idle"] = str(config.idle)
	if str(moves.walk) in ["shamble", "drag", "creep"] and randf() < 0.45:
		var walks: Array = OWN_WALKS.filter(func(c): return player.has_animation(c))
		if not walks.is_empty():
			moves["walk"] = walks.pick_random()
	if str(moves.run) in ["run", "feral"] and randf() < 0.35:
		var runs: Array = OWN_RUNS.filter(func(c): return player.has_animation(c))
		if not runs.is_empty():
			moves["run"] = runs.pick_random()
	if (moves.attacks as Array).has("swipe"):
		var blows: Array = OWN_ATTACKS.filter(func(c): return player.has_animation(c))
		blows.shuffle()
		moves["attacks"] = (moves.attacks as Array) + blows.slice(0, 3)
	# Half of them walk, run and kick off the other foot (the mirrored clips).
	for move_kind in ["walk", "run"]:
		var flipped := str(moves[move_kind]) + "_left"
		if randf() < 0.5 and player.has_animation(flipped):
			moves[move_kind] = flipped
	phase = randf() * TAU
	twitch_left = randf_range(0.5, 3.0)
	player.play("idle")
	player.seek(randf() * player.current_animation_length, true)

static func _find(node: Node, type: String) -> Node:
	if node.is_class(type):
		return node
	for child in node.get_children():
		var found := _find(child, type)
		if found != null:
			return found
	return null

func _material() -> BaseMaterial3D:
	if config.has("maps"):
		# Separate texture files: <prefix>diffuse.jpg, normal.png, roughness.png, metallic.png.
		var prefix: String = config.maps
		var mapped := StandardMaterial3D.new()
		mapped.albedo_texture = load(prefix + "diffuse.jpg")
		mapped.normal_enabled = true
		mapped.normal_texture = load(prefix + "normal.png")
		mapped.roughness_texture = load(prefix + "roughness.png")
		mapped.metallic = float(config.metallic)
		mapped.metallic_texture = load(prefix + "metallic.png")
		if config.has("glow"):
			mapped.emission_enabled = true
			mapped.emission = Color.BLACK
			mapped.emission_texture = load(prefix + "glow.jpg")
			mapped.emission_energy_multiplier = float(config.glow)
		return mapped
	if config.has("textures"):
		# The Mixamo export carries no textures; the mesh keeps the UVs of the original model.
		var base: String = config.textures
		var built := StandardMaterial3D.new()
		built.albedo_texture = load(base + "_texture_0.png")
		built.normal_enabled = true
		built.normal_texture = load(base + "_normal.png")
		built.roughness_texture = load(base + "_texture_0_metallic_roughness.png")
		built.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		built.metallic_texture = built.roughness_texture
		built.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		built.metallic = float(config.metallic)
		built.roughness = 1.0
		return built
	var tuned := mesh_instance.mesh.surface_get_material(0).duplicate() as BaseMaterial3D
	tuned.metallic = float(config.metallic)
	tuned.roughness = 1.0
	if config.has("glow"):
		tuned.emission_enabled = true
		tuned.emission_texture = load(str(config.glow))
		tuned.emission = Color.BLACK
		tuned.emission_energy_multiplier = 1.5
	return tuned

# ---------------------------------------------------------------- rig discovery

static func _entry(skel: Skeleton3D, index: int) -> Dictionary:
	var global := skel.get_bone_global_rest(index).basis.orthonormalized().get_rotation_quaternion()
	return {"index": index, "global": global, "origin": skel.get_bone_global_rest(index).origin}

## Identifies hips, spine, head, arms and legs purely from the bone tree and rest positions,
## so the Mixamo rig and every UniRig export work regardless of how their bones are named.
static func _analyse(skel: Skeleton3D) -> Dictionary:
	var count := skel.get_bone_count()
	var kids: Array = []
	for i in range(count):
		kids.append([])
	var root := 0
	for i in range(count):
		var parent := skel.get_bone_parent(i)
		if parent < 0:
			root = i
		else:
			kids[parent].append(i)
	var lowest := PackedFloat32Array()
	var highest := PackedFloat32Array()
	var widest := PackedFloat32Array()
	var weight := PackedInt32Array()
	var depth := PackedInt32Array()
	for i in range(count):
		var origin := skel.get_bone_global_rest(i).origin
		lowest.append(origin.y)
		highest.append(origin.y)
		widest.append(absf(origin.x))
		weight.append(1)
		var level := 0
		var up := skel.get_bone_parent(i)
		while up >= 0:
			level += 1
			up = skel.get_bone_parent(up)
		depth.append(level)
	# Deepest bones first, so every subtree is complete before its parent reads it.
	var by_depth: Array = range(count)
	by_depth.sort_custom(func(a: int, b: int) -> bool: return depth[a] > depth[b])
	for i in by_depth:
		var parent := skel.get_bone_parent(i)
		if parent >= 0:
			lowest[parent] = minf(lowest[parent], lowest[i])
			highest[parent] = maxf(highest[parent], highest[i])
			widest[parent] = maxf(widest[parent], widest[i])
			weight[parent] += weight[i]
	var chain := func(start: int, length: int) -> Array:
		var result := [start]
		var bone := start
		while result.size() < length and not kids[bone].is_empty():
			var best: int = kids[bone][0]
			for child in kids[bone]:
				if weight[child] > weight[best]:
					best = child
			result.append(best)
			bone = best
		return result
	var pelvis := root
	while kids[pelvis].size() == 1:
		pelvis = kids[pelvis][0]
	var branches: Array = kids[pelvis].duplicate()
	branches.sort_custom(func(a: int, b: int) -> bool: return lowest[a] < lowest[b])
	var leg_roots := [branches[0], branches[1]]
	leg_roots.sort_custom(func(a: int, b: int) -> bool: return skel.get_bone_global_rest(a).origin.x < skel.get_bone_global_rest(b).origin.x)
	var spine_start: int = branches[branches.size() - 1]
	var spine := [spine_start]
	while kids[spine[spine.size() - 1]].size() == 1:
		spine.append(kids[spine[spine.size() - 1]][0])
	var chest: int = spine[spine.size() - 1]
	var upper: Array = kids[chest].duplicate()
	upper.sort_custom(func(a: int, b: int) -> bool: return widest[a] > widest[b])
	var arm_roots := [upper[0], upper[1]]
	var neck_root: int = upper[upper.size() - 1]
	var arm_side := func(bone: int) -> float:
		var links: Array = chain.call(bone, 4)
		return skel.get_bone_global_rest(links[links.size() - 1]).origin.x
	arm_roots.sort_custom(func(a: int, b: int) -> bool: return arm_side.call(a) < arm_side.call(b))
	var result := {"pelvis": _entry(skel, pelvis), "spine": [], "arms": [], "legs": []}
	for bone in spine:
		result.spine.append(_entry(skel, bone))
	var neck: Array = chain.call(neck_root, 2)
	result["neck"] = _entry(skel, neck[0])
	result["head"] = _entry(skel, neck[neck.size() - 1])
	for i in range(2):
		var links: Array = chain.call(arm_roots[i], 4)
		while links.size() < 4:
			links.append(links[links.size() - 1])
		result.arms.append({"clav": _entry(skel, links[0]), "upper": _entry(skel, links[1]), "fore": _entry(skel, links[2]), "hand": _entry(skel, links[3])})
		var leg: Array = chain.call(leg_roots[i], 4)
		var toe: int = leg[3] if leg.size() > 3 else -1
		while leg.size() < 3:
			leg.append(leg[leg.size() - 1])
		result.legs.append({"thigh": _entry(skel, leg[0]), "shin": _entry(skel, leg[1]), "foot": _entry(skel, leg[2]), "toe": toe})
	var first_leg: Dictionary = result.legs[0]
	result["leg_length"] = (first_leg.thigh.origin as Vector3).distance_to(first_leg.shin.origin) + (first_leg.shin.origin as Vector3).distance_to(first_leg.foot.origin)
	return result

## The animated bones as a flat list. key: limb role shared by all skeletons. to: the bone
## whose rest position gives this bone its direction. align: "aim" turns the bone to match
## the source's rest direction, "parent" reuses the alignment of the limb above it.
static func _links(rig: Dictionary) -> Array:
	var links: Array = [{"key": "pelvis", "index": rig.pelvis.index, "to": -1, "align": ""}]
	var spine: Array = rig.spine
	for j in range(spine.size()):
		links.append({"key": "spine", "share": float(j) / maxf(1.0, spine.size() - 1.0), "index": spine[j].index, "to": -1, "align": ""})
	links.append({"key": "neck", "index": rig.neck.index, "to": -1, "align": ""})
	links.append({"key": "head", "index": rig.head.index, "to": -1, "align": ""})
	for i in range(2):
		var arm: Dictionary = rig.arms[i]
		links.append({"key": "clav%d" % i, "index": arm.clav.index, "to": -1, "align": ""})
		links.append({"key": "upper%d" % i, "index": arm.upper.index, "to": arm.fore.index, "align": "aim"})
		links.append({"key": "fore%d" % i, "index": arm.fore.index, "to": arm.hand.index, "align": "aim"})
		links.append({"key": "hand%d" % i, "index": arm.hand.index, "to": -1, "align": "parent"})
		var leg: Dictionary = rig.legs[i]
		links.append({"key": "thigh%d" % i, "index": leg.thigh.index, "to": leg.shin.index, "align": "aim"})
		links.append({"key": "shin%d" % i, "index": leg.shin.index, "to": leg.foot.index, "align": "aim"})
		links.append({"key": "foot%d" % i, "index": leg.foot.index, "to": int(leg.toe), "align": "aim" if int(leg.toe) >= 0 else ""})
		if int(leg.toe) >= 0:
			links.append({"key": "toe%d" % i, "index": int(leg.toe), "to": -1, "align": "parent"})
	# Short limb chains repeat their last bone; keep each bone once.
	var seen := {}
	var unique: Array = []
	for link in links:
		if not seen.has(link.index):
			seen[link.index] = true
			unique.append(link)
	return unique

static func _aim(skel: Skeleton3D, link: Dictionary) -> Vector3:
	if int(link.to) < 0 or int(link.to) == int(link.index):
		return Vector3.ZERO
	var span := skel.get_bone_global_rest(int(link.to)).origin - skel.get_bone_global_rest(int(link.index)).origin
	return span.normalized() if span.length() > 0.0001 else Vector3.ZERO

## Parents-first order of every bone.
static func _order(skel: Skeleton3D) -> Array:
	var depth := {}
	for i in range(skel.get_bone_count()):
		var level := 0
		var up := skel.get_bone_parent(i)
		while up >= 0:
			level += 1
			up = skel.get_bone_parent(up)
		depth[i] = level
	var order: Array = range(skel.get_bone_count())
	order.sort_custom(func(a: int, b: int) -> bool: return depth[a] < depth[b] or (depth[a] == depth[b] and a < b))
	return order

# ---------------------------------------------------------------- clips and retargeting

static func _prepare_source() -> void:
	if source.is_empty():
		source = sample(RIG_SCENE, CLIPS)
		more = sample(MORE_RIG, MORE)
		own_sets.clear()
		for clip_name in OWN:
			var path: String = CLIP_FOLDER + str(OWN[clip_name].file) + ".fbx"
			if ResourceLoader.exists(path):
				var table := {clip_name: OWN[clip_name]}
				if OWN[clip_name].has("flip"):
					table[str(OWN[clip_name].flip)] = {"mirror": clip_name, "set": str(OWN[clip_name].get("set", ""))}
				own_sets.append(sample(path, table))

## Adds the clips of MORE and OWN to a library that was built for this skeleton.
static func _add_more(library: AnimationLibrary, skel: Skeleton3D, rig: Dictionary, clip_set: String, only: Array = []) -> void:
	_prepare_source()
	for from in [more] + own_sets:
		var extra := _bake(skel, rig, clip_set, from, only)
		for clip_name in extra.get_animation_list():
			library.add_animation(clip_name, extra.get_animation(clip_name))

## A model that brings clips of its own ("bundled" in KINDS: the prefix their names get in the game): they are read
## out of its file before its player is thrown away, and put into the library once that is built.
func _keep_bundled(bundled: AnimationPlayer) -> void:
	var prefix := str(config.bundled)
	var found := {}
	for clip_name in bundled.get_animation_list():
		found[prefix + str(clip_name)] = bundled.get_animation(clip_name).duplicate(true)
	bundled_waiting[kind] = found

## Puts the clips kept by _keep_bundled into this skeleton's library: each track pointed at the bone it moves, as
## the player of the infected sees it, and what _clip tells about them (SPIKER_CLIPS) with the ground speed in the
## Mixamo source's measure, as the retargeted gaits have it.
func _add_bundled(library: AnimationLibrary, skel: Skeleton3D, own_rig: Dictionary) -> void:
	if not bundled_waiting.has(kind):
		return
	var found: Dictionary = bundled_waiting[kind]
	bundled_waiting.erase(kind)
	var stride := float(own_rig.leg_length) / float(source.leg_length) * float(config.height) / float(config.source_height)
	for clip_name in found:
		var animation: Animation = found[clip_name]
		for track in range(animation.get_track_count() - 1, -1, -1):
			var bone := animation.track_get_path(track).get_concatenated_subnames()
			if bone == "" or skel.find_bone(bone) < 0:
				animation.remove_track(track)
				continue
			animation.track_set_path(track, NodePath("%s:%s" % [skel.name, bone]))
		var info: Dictionary = SPIKER_CLIPS.get(clip_name, {})
		animation.loop_mode = Animation.LOOP_LINEAR if info.get("loop", false) else Animation.LOOP_NONE
		library.add_animation(clip_name, animation)
		bundled_clips[clip_name] = {"length": animation.length, "frames": int(round(animation.length / FRAME)) + 1, "loop": bool(info.get("loop", false)), "fall": bool(info.get("fall", false)), "speed": float(info.get("speed", 0.0)) / stride, "strike": float(info.get("strike", 0.0)), "set": "", "travel": PackedFloat32Array()}

## The Spiker before its prey: "spk_threat" (the display) or "spk_watch" (crouched, watching) for `hold` seconds,
## unless something breaks it off first (wake).
func menace(clip_name: String, hold: float) -> void:
	# (The second look has the same poses under names of its own.)
	if clip_name.begins_with("spk_"):
		clip_name = str(config.get("bundled", "spk_")) + clip_name.trim_prefix("spk_")
	if dying or not player.has_animation(clip_name):
		return
	_begin(clip_name, 0.3, 1.0, 0.0, hold, "scream")

## Samples every clip of `table` on the rig it was made for: per limb role, how far the
## bone has turned away from its rest pose in model space, plus the movement of the hips.
static func sample(rig_scene: String, table: Dictionary) -> Dictionary:
	var scene := (load(rig_scene) as PackedScene).instantiate()
	var skel := _find(scene, "Skeleton3D") as Skeleton3D
	var rig := _analyse(skel)
	var links := _links(rig)
	var order := _order(skel)
	var count := skel.get_bone_count()
	var parents := PackedInt32Array()
	var rest_local: Array = []
	var rest_inverse: Array = []
	var by_name := {}
	for i in range(count):
		parents.append(skel.get_bone_parent(i))
		rest_local.append(skel.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion())
		rest_inverse.append(skel.get_bone_global_rest(i).basis.orthonormalized().get_rotation_quaternion().inverse())
		by_name[skel.get_bone_name(i)] = i
	var keys: Array = []
	var aims := {}
	var spine_count := 0
	for link in links:
		var key: String = link.key
		if key == "spine":
			key = "spine%d" % spine_count
			spine_count += 1
		keys.append(key)
		aims[key] = _aim(skel, link)
	var pelvis: int = rig.pelvis.index
	var pelvis_rest := skel.get_bone_global_rest(pelvis).origin
	var clips := {}
	for clip_name in table:
		var info: Dictionary = table[clip_name]
		if not info.has("file"):
			continue
		var clip_scene := (load(CLIP_FOLDER + str(info.file) + ".fbx") as PackedScene).instantiate()
		var clip_player := _find(clip_scene, "AnimationPlayer") as AnimationPlayer
		var animation := clip_player.get_animation(clip_player.get_animation_list()[0])
		var rotation_track := PackedInt32Array()
		rotation_track.resize(count)
		rotation_track.fill(-1)
		var position_track := -1
		for track in range(animation.get_track_count()):
			var bone: int = by_name.get(animation.track_get_path(track).get_concatenated_subnames(), -1)
			if bone < 0:
				continue
			if animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				rotation_track[bone] = track
			elif animation.track_get_type(track) == Animation.TYPE_POSITION_3D and bone == pelvis:
				position_track = track
		var first := float(info.get("start", 0.0))
		var length := minf(animation.length, float(info.get("end", animation.length))) - first
		var frames := int(round(length / FRAME)) + 1
		var turns := {}
		for key in keys:
			turns[key] = []
		var offsets: Array = []
		var travel := PackedFloat32Array()
		var globals: Array = []
		globals.resize(count)
		for frame in range(frames):
			var time := first + minf(length, frame * FRAME)
			for bone in order:
				var local: Quaternion = rest_local[bone]
				if rotation_track[bone] >= 0:
					local = animation.rotation_track_interpolate(rotation_track[bone], time)
				globals[bone] = local if parents[bone] < 0 else (globals[parents[bone]] as Quaternion) * local
			for k in range(links.size()):
				var bone: int = links[k].index
				(turns[keys[k]] as Array).append((globals[bone] as Quaternion) * (rest_inverse[bone] as Quaternion))
			var offset := Vector3.ZERO
			if position_track >= 0:
				offset = animation.position_track_interpolate(position_track, time) - pelvis_rest
			offset.x *= float(info.get("drift", 1.0))
			if offset.y > 0.0:
				offset.y *= float(info.get("lift", 1.0))
			if info.get("travel", false):
				travel.append(offset.z)
				offset.z = 0.0
			if info.get("rooted", false):
				offset.x = 0.0
				offset.z = 0.0
			offsets.append(offset)
		clips[clip_name] = {"length": length, "frames": frames, "loop": bool(info.get("loop", false)), "fall": bool(info.get("fall", false)), "speed": float(info.get("speed", 0.0)), "strike": float(info.get("strike", 0.0)) - first, "set": str(info.get("set", "")), "turns": turns, "offsets": offsets, "travel": travel}
		clip_scene.free()
	for clip_name in table:
		var info: Dictionary = table[clip_name]
		if info.has("mirror"):
			clips[clip_name] = _mirrored(clips[info.mirror], keys, str(info.get("set", "")))
	scene.free()
	return {"clips": clips, "aims": aims, "spine": spine_count, "leg_length": float(rig.leg_length), "hip_height": pelvis_rest.y}

## The same motion with left and right exchanged: limbs trade places and every turn is
## reflected, so one recorded clip gives two different-looking ones.
static func _mirrored(clip: Dictionary, keys: Array, clip_set: String) -> Dictionary:
	var turns := {}
	for key in keys:
		var other: String = key
		for limb in LIMBS:
			if other.begins_with(limb):
				other = limb + ("1" if other.ends_with("0") else "0")
		var flipped: Array = []
		for turn in clip.turns[other]:
			var q: Quaternion = turn
			flipped.append(Quaternion(q.x, -q.y, -q.z, q.w))
		turns[key] = flipped
	var offsets: Array = []
	for offset in clip.offsets:
		offsets.append(Vector3(-(offset as Vector3).x, (offset as Vector3).y, (offset as Vector3).z))
	var copy := clip.duplicate()
	copy["turns"] = turns
	copy["offsets"] = offsets
	copy["set"] = clip_set
	return copy

## Builds this skeleton's own copy of every clip. Limbs are first turned to the source's
## rest direction, then follow the source's motion, so an A-pose rig and a T-pose rig end
## up in the same stance. Feet are put back on the ground afterwards.
## `from` is the sampled clip set to use (the infected's by default), `only` limits the
## result to the named clips and `bones` to tracks for those bones.
static func _bake(skel: Skeleton3D, rig: Dictionary, clip_set: String, from: Dictionary = {}, only: Array = [], bones: Array = []) -> AnimationLibrary:
	_prepare_source()
	var src := source if from.is_empty() else from
	var links := _links(rig)
	var order := _order(skel)
	var count := skel.get_bone_count()
	var parents := PackedInt32Array()
	var rest_local: Array = []
	var rest_origin: Array = []
	for i in range(count):
		parents.append(skel.get_bone_parent(i))
		rest_local.append(skel.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion())
		rest_origin.append(skel.get_bone_rest(i).origin)
	# Per animated bone: which source role it follows and its aligned rest orientation.
	var follows := {}
	var bases := {}
	var spine_total: int = (rig.spine as Array).size()
	var spine_seen := 0
	var parent_align := Quaternion.IDENTITY
	for link in links:
		var key: String = link.key
		if key == "spine":
			key = "spine%d" % int(round(float(spine_seen) / maxf(1.0, spine_total - 1.0) * (int(src.spine) - 1)))
			spine_seen += 1
		var align := Quaternion.IDENTITY
		if str(link.align) == "aim":
			var own := _aim(skel, link)
			var wanted: Vector3 = src.aims.get(key, Vector3.ZERO)
			if own != Vector3.ZERO and wanted != Vector3.ZERO:
				align = Quaternion(own, wanted)
			parent_align = align
		elif str(link.align) == "parent":
			align = parent_align
		follows[int(link.index)] = key
		bases[int(link.index)] = align * skel.get_bone_global_rest(int(link.index)).basis.orthonormalized().get_rotation_quaternion()
	# Only animated bones and their ancestors need to be evaluated.
	var needed := {}
	for bone in follows:
		var up: int = bone
		while up >= 0 and not needed.has(up):
			needed[up] = true
			up = parents[up]
	var chain: Array = []
	for bone in order:
		if needed.has(bone):
			chain.append(bone)
	var pelvis: int = rig.pelvis.index
	var pelvis_rest := skel.get_bone_global_rest(pelvis).origin
	var ratio := pelvis_rest.y / float(src.hip_height)
	var feet: Array = []
	var rest_ground := INF
	for leg in rig.legs:
		for bone in [int(leg.foot.index), int(leg.toe)]:
			if bone >= 0:
				feet.append(bone)
				rest_ground = minf(rest_ground, skel.get_bone_global_rest(bone).origin.y)
	var library := AnimationLibrary.new()
	var globals: Array = []
	var origins: Array = []
	globals.resize(count)
	origins.resize(count)
	for clip_name in src.clips:
		var clip: Dictionary = src.clips[clip_name]
		if (str(clip.set) != "" and str(clip.set) != clip_set) or (not only.is_empty() and not only.has(clip_name)):
			continue
		var animation := Animation.new()
		animation.length = float(clip.length)
		animation.loop_mode = Animation.LOOP_LINEAR if clip.loop else Animation.LOOP_NONE
		var move_track := -1
		if bones.is_empty() or bones.has(pelvis):
			move_track = animation.add_track(Animation.TYPE_POSITION_3D)
			animation.track_set_path(move_track, NodePath("%s:%s" % [skel.name, skel.get_bone_name(pelvis)]))
		var tracks := {}
		for bone in follows:
			if not bones.is_empty() and not bones.has(bone):
				continue
			var track := animation.add_track(Animation.TYPE_ROTATION_3D)
			animation.track_set_path(track, NodePath("%s:%s" % [skel.name, skel.get_bone_name(bone)]))
			tracks[bone] = track
		var frames: int = clip.frames
		var placed: Array = []
		var lowest := INF
		var first_low := INF
		for frame in range(frames):
			var time := minf(float(clip.length), frame * FRAME)
			var hips: Vector3 = pelvis_rest + (clip.offsets[frame] as Vector3) * ratio
			var low := INF
			for bone in chain:
				var parent: int = parents[bone]
				var turn: Quaternion
				if follows.has(bone):
					turn = (clip.turns[follows[bone]][frame] as Quaternion) * (bases[bone] as Quaternion)
				elif parent >= 0:
					turn = (globals[parent] as Quaternion) * (rest_local[bone] as Quaternion)
				else:
					turn = rest_local[bone]
				globals[bone] = turn
				if bone == pelvis:
					origins[bone] = hips
				elif parent >= 0:
					origins[bone] = (origins[parent] as Vector3) + (globals[parent] as Quaternion) * (rest_origin[bone] as Vector3)
				else:
					origins[bone] = rest_origin[bone]
				if tracks.has(bone):
					var local: Quaternion = turn if parent < 0 else (globals[parent] as Quaternion).inverse() * turn
					animation.rotation_track_insert_key(tracks[bone], time, local.normalized())
			for bone in feet:
				low = minf(low, (origins[bone] as Vector3).y)
			lowest = minf(lowest, low)
			if frame == 0:
				first_low = low
			var above: int = parents[pelvis]
			if above >= 0:
				placed.append([time, (globals[above] as Quaternion).inverse() * (hips - (origins[above] as Vector3)), (globals[above] as Quaternion).inverse() * Vector3.UP])
			else:
				placed.append([time, hips, Vector3.UP])
		# A falling body is only grounded at its start; everything else by its lowest step.
		var lift := rest_ground - (first_low if clip.fall else lowest)
		if move_track >= 0:
			for entry in placed:
				animation.position_track_insert_key(move_track, entry[0], (entry[1] as Vector3) + (entry[2] as Vector3) * lift)
		library.add_animation(clip_name, animation)
	return library

## Prepares the kinds before the first round so no spawn has to wait for it: at the start
## of the game those of the first mission; with `mission` 2 - when a night of the second
## mission begins - also those that only it brings ("mission" in KINDS). Each of those costs
## an eighth of a second and its maps on the graphics card, which a session on the farm
## never has to pay. (A kind that turns up unprepared is prepared on the spot.)
static func warm_up(parent: Node, mission: int = 1) -> void:
	for kind_name in KINDS:
		if not libraries.has(kind_name) and int((KINDS[kind_name] as Dictionary).get("mission", 1)) <= mission:
			var probe := InfectedVisual.new()
			probe.kind = kind_name
			parent.add_child(probe)
			probe.free()
	if ResourceLoader.exists(RipperVisual.SCENE):
		RipperVisual.model_scene()
	# The Prowler of the second mission comes in a second look once it has fed.
	if mission >= 2:
		ProwlerVisual.body_scene("prowler_elite")

# ---------------------------------------------------------------- charger auto-rig

static func _charger_weights(v: Vector3) -> Array:
	var ax := absf(v.x)
	var side := smoothstep(-0.05, 0.05, v.x)
	var arm := smoothstep(0.27, 0.43, ax) * maxf(smoothstep(1.12, 1.24, v.y), smoothstep(0.42, 0.5, ax))
	var fore := smoothstep(0.55, 0.69, ax)
	var hand := smoothstep(0.82, 0.9, ax)
	var leg := (1.0 - smoothstep(0.5, 0.64, v.y)) * (1.0 - smoothstep(0.1, 0.2, v.z) * smoothstep(0.5, 0.58, v.y))
	var shin := 1.0 - smoothstep(0.26, 0.36, v.y)
	var foot := 1.0 - smoothstep(0.07, 0.13, v.y)
	var head := smoothstep(1.5, 1.6, v.y) * (1.0 - smoothstep(0.2, 0.3, ax))
	var torso := (1.0 - arm) * (1.0 - leg) * (1.0 - head)
	var chest := smoothstep(1.0, 1.3, v.y)
	var hips := 1.0 - smoothstep(0.62, 0.9, v.y)
	var arm_base := 10 if v.x > 0.0 else 6
	var pairs := [
		[0, torso * hips], [1, torso * maxf(0.0, 1.0 - chest - hips)], [2, torso * chest],
		[4, (1.0 - arm) * (1.0 - leg) * head],
		[arm_base, arm * (1.0 - fore)], [arm_base + 1, arm * fore * (1.0 - hand)], [arm_base + 2, arm * fore * hand],
		[13, leg * (1.0 - shin) * (1.0 - side)], [14, leg * shin * (1.0 - foot) * (1.0 - side)], [15, leg * shin * foot * (1.0 - side)],
		[16, leg * (1.0 - shin) * side], [17, leg * shin * (1.0 - foot) * side], [18, leg * shin * foot * side]
	]
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return pairs.slice(0, 4)

## The Charger arrives as a bare T-pose mesh. Skin it to a generated skeleton so it can
## share the animation clips of the rigged infected.
func _build_charger() -> void:
	if charger_mesh == null:
		var imported := (config.scene as PackedScene).instantiate()
		var source_mesh := (_find(imported, "MeshInstance3D") as MeshInstance3D).mesh
		var arrays := source_mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		bones.resize(vertices.size() * 4)
		weights.resize(vertices.size() * 4)
		for i in range(vertices.size()):
			var lifted := vertices[i] + Vector3(0, CHARGER_LIFT, 0)
			vertices[i] = lifted
			var influences := _charger_weights(lifted)
			var total := 0.0
			for pair in influences:
				total += float(pair[1])
			for slot in range(4):
				bones[i * 4 + slot] = int(influences[slot][0])
				weights[i * 4 + slot] = float(influences[slot][1]) / maxf(total, 0.0001)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		charger_mesh = ArrayMesh.new()
		charger_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		charger_mesh.surface_set_material(0, source_mesh.surface_get_material(0))
		imported.free()
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	for bone in CHARGER_BONES:
		skeleton.add_bone(bone[0])
	for i in range(CHARGER_BONES.size()):
		var parent: int = CHARGER_BONES[i][1]
		var origin: Vector3 = CHARGER_BONES[i][2]
		if parent >= 0:
			skeleton.set_bone_parent(i, parent)
			origin -= CHARGER_BONES[parent][2]
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, origin))
	skeleton.reset_bone_poses()
	holder.add_child(skeleton)
	mesh_instance = MeshInstance3D.new()
	mesh_instance.name = "Mesh"
	mesh_instance.mesh = charger_mesh
	skeleton.add_child(mesh_instance)
	mesh_instance.skeleton = NodePath("..")
	mesh_instance.skin = skeleton.create_skin_from_rest_transforms()

# ---------------------------------------------------------------- glowing eyes

func _build_eyes() -> void:
	if not config.has("eye_height"):
		eyes = Node3D.new()
		add_child(eyes)
		return
	if not eye_offsets.has(kind):
		# Find where the face surface is at eye level so the glow sits just in front of it.
		var vertices: PackedVector3Array = mesh_instance.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var height: float = config.eye_height
		var gap: float = config.eye_gap
		var centre: float = config.eye_center
		var front := -INF
		for v in vertices:
			if absf(v.y - height) < 0.018 and absf(absf(v.x - centre) - gap) < 0.016 and v.z > front:
				front = v.z
		if front == -INF:
			front = 0.1
		var head_rest: Transform3D = skeleton.get_bone_global_rest(rig.head.index)
		var offsets: Array[Vector3] = []
		for side in [-1.0, 1.0]:
			offsets.append(head_rest.affine_inverse() * Vector3(centre + side * gap, height, front + 0.004))
		eye_offsets[kind] = offsets
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = config.eye_color
		glow.emission_enabled = true
		glow.emission = config.eye_color
		glow.emission_energy_multiplier = 3.5
		eye_materials[kind] = glow
	var attachment := BoneAttachment3D.new()
	attachment.name = "Eyes"
	skeleton.add_child(attachment)
	attachment.bone_idx = rig.head.index
	eyes = attachment
	for offset in eye_offsets[kind]:
		var eye := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = float(config.eye_size)
		sphere.height = float(config.eye_size) * 2.0
		sphere.radial_segments = 8
		sphere.rings = 4
		eye.mesh = sphere
		eye.material_override = eye_materials[kind]
		eye.position = offset
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		attachment.add_child(eye)

## The streaks behind the eyes: one mesh in world space, rebuilt every step.
func _build_trail() -> void:
	trail_mesh = ImmediateMesh.new()
	trail = MeshInstance3D.new()
	trail.name = "EyeTrail"
	trail.mesh = trail_mesh
	trail.top_level = true
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)
	trail.global_transform = Transform3D.IDENTITY

## One additive material per colour of eye: bright in the middle, soft at the edges.
static func _trail_material(colour: Color) -> StandardMaterial3D:
	var key := colour.to_html()
	if trail_materials.has(key):
		return trail_materials[key]
	if trail_texture == null:
		var fade := Gradient.new()
		fade.set_color(0, Color.WHITE)
		fade.add_point(0.35, Color(1, 1, 1, 0.45))
		fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
		trail_texture = GradientTexture2D.new()
		trail_texture.gradient = fade
		trail_texture.fill = GradientTexture2D.FILL_RADIAL
		trail_texture.fill_from = Vector2(0.5, 0.5)
		trail_texture.fill_to = Vector2(0.5, 0.0)
		trail_texture.width = 64
		trail_texture.height = 64
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.vertex_color_use_as_albedo = true
	glow.albedo_texture = trail_texture
	glow.albedo_color = Color(colour.r, colour.g, colour.b, 1.0)
	glow.disable_receive_shadows = true
	trail_materials[key] = glow
	return glow

## Records where the eyes are and draws the streaks of the last TRAIL_TIME seconds: thin
## ribbons that fade from the eye backwards, and a soft glow round each eye that flickers
## a little. Only near a camera and while the eyes burn.
func _trail_step() -> void:
	if trail_mesh == null:
		return
	trail_mesh.clear_surfaces()
	var lit: Array = []
	if eyes != null and eyes.visible and is_visible_in_tree():
		for eye in eyes.get_children():
			if eye is MeshInstance3D and (eye as MeshInstance3D).visible:
				lit.append(eye)
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if lit.size() < 2 or camera == null:
		trail_points.clear()
		return
	var left: Vector3 = (lit[0] as Node3D).global_position
	var right: Vector3 = (lit[1] as Node3D).global_position
	var view := camera.global_position
	if view.distance_to(left) > TRAIL_RANGE:
		trail_points.clear()
		return
	# A jump (a teleport, a guest's copy catching up) starts a new streak instead of drawing one.
	if not trail_points.is_empty() and (trail_points[0][1] as Vector3).distance_to(left) > 0.5:
		trail_points.clear()
	trail_points.push_front([clock, left, right])
	while trail_points.size() > 2 and clock - float(trail_points.back()[0]) > TRAIL_TIME:
		trail_points.pop_back()
	var shown := lit[0] as MeshInstance3D
	var colour: Color = (shown.material_override as StandardMaterial3D).albedo_color if shown.material_override is StandardMaterial3D else Color(1, 0.13, 0.05)
	var size := float(config.eye_size) * model_scale * shown.scale.x
	var width := size * 1.4
	var flicker := 0.86 + 0.14 * sin(clock * 23.0 + phase) * sin(clock * 7.0 + phase * 2.0)
	trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _trail_material(colour))
	for side in [1, 2]:
		var count := trail_points.size()
		for i in range(count - 1):
			var a: Vector3 = trail_points[i][side]
			var b: Vector3 = trail_points[i + 1][side]
			if a.distance_squared_to(b) < 0.000004:
				continue
			var fade_a := 1.0 - clampf((clock - float(trail_points[i][0])) / TRAIL_TIME, 0.0, 1.0)
			var fade_b := 1.0 - clampf((clock - float(trail_points[i + 1][0])) / TRAIL_TIME, 0.0, 1.0)
			var across := (b - a).cross(view - a)
			if across.length_squared() < 0.0000001:
				continue
			across = across.normalized()
			var wa := across * width * (0.4 + 0.6 * fade_a)
			var wb := across * width * (0.4 + 0.6 * fade_b)
			var ca := Color(1, 1, 1, fade_a * fade_a * flicker)
			var cb := Color(1, 1, 1, fade_b * fade_b * flicker)
			_vertex(a - wa, Vector2(0.5, 0.0), ca)
			_vertex(a + wa, Vector2(0.5, 1.0), ca)
			_vertex(b + wb, Vector2(0.5, 1.0), cb)
			_vertex(a - wa, Vector2(0.5, 0.0), ca)
			_vertex(b + wb, Vector2(0.5, 1.0), cb)
			_vertex(b - wb, Vector2(0.5, 0.0), cb)
	# The glow round each eye, a little towards the camera so the face does not cut it; it
	# grows a little with distance, so far off the eyes still burn in the dark.
	var view_basis := camera.global_transform.basis
	for eye_spot in [left, right]:
		var spot: Vector3 = eye_spot + (view - eye_spot).normalized() * 0.03
		var radius := maxf(size * 5.0, view.distance_to(spot) * 0.0022)
		var x := view_basis.x * radius
		var y := view_basis.y * radius
		var c := Color(1, 1, 1, 0.75 * flicker)
		_vertex(spot - x - y, Vector2(0, 1), c)
		_vertex(spot + x - y, Vector2(1, 1), c)
		_vertex(spot + x + y, Vector2(1, 0), c)
		_vertex(spot - x - y, Vector2(0, 1), c)
		_vertex(spot + x + y, Vector2(1, 0), c)
		_vertex(spot - x + y, Vector2(0, 0), c)
	trail_mesh.surface_end()

func _vertex(at: Vector3, uv: Vector2, colour: Color) -> void:
	trail_mesh.surface_set_color(colour)
	trail_mesh.surface_set_uv(uv)
	trail_mesh.surface_add_vertex(at)

## Shows or takes away the marks of a Medic's gas.
func set_buffed(on: bool) -> void:
	if on == buffed or mesh_instance == null:
		return
	buffed = on
	if sheen == null:
		sheen = ShaderMaterial.new()
		var code := Shader.new()
		code.code = SHEEN_CODE
		sheen.shader = code
		buff_eye = StandardMaterial3D.new()
		buff_eye.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		buff_eye.albedo_color = BUFF_COLOR
		buff_eye.emission_enabled = true
		buff_eye.emission = BUFF_COLOR
		buff_eye.emission_energy_multiplier = 6.0
		var fade := Gradient.new()
		fade.set_color(0, Color.WHITE)
		fade.set_color(1, Color(1, 1, 1, 0))
		var soft := GradientTexture2D.new()
		soft.gradient = fade
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(0.5, 0.5)
		soft.fill_to = Vector2(0.5, 0.0)
		buff_glow = StandardMaterial3D.new()
		buff_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		buff_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		buff_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		buff_glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		buff_glow.billboard_keep_scale = true
		buff_glow.albedo_texture = soft
		buff_glow.albedo_color = Color(BUFF_COLOR.r, BUFF_COLOR.g, BUFF_COLOR.b, 0.32)
	_dress()
	for mark in buff_marks:
		mark.queue_free()
	buff_marks.clear()
	if not on or skeleton == null or not rig.has("arms"):
		return
	# A glow on each forearm and hand.
	for arm in rig.arms:
		for part in ["fore", "hand"]:
			var holder_bone := BoneAttachment3D.new()
			skeleton.add_child(holder_bone)
			holder_bone.bone_idx = int(arm[part].index)
			var glow := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2.ONE * (0.24 if part == "fore" else 0.2) / model_scale
			glow.mesh = quad
			glow.material_override = buff_glow
			glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder_bone.add_child(glow)
			buff_marks.append(holder_bone)

## What lies over the skin and burns in the eyes: the Crusher's shell before a Medic's sheen.
func _dress() -> void:
	var shelled := shell_skin != null and (shell_state != "" or shell > 0.01)
	mesh_instance.material_overlay = shell_skin if shelled else (sheen if buffed else null)
	var hard := shell_state == "on"
	for eye in eyes.get_children():
		if eye is MeshInstance3D and eye_materials.has(kind):
			(eye as MeshInstance3D).material_override = shell_eye if hard else (buff_eye if buffed else eye_materials[kind])
			(eye as MeshInstance3D).scale = Vector3.ONE * (1.5 if hard else (1.6 if buffed else 1.0))

## Shows the Crusher's shell: "" takes it away, "tell" lets it creep over the skin in
## fits and starts, "on" shuts it with a flare.
func set_shell(state: String) -> void:
	if state == shell_state or mesh_instance == null:
		return
	shell_state = state
	shell_for = 0.0
	if state == "on":
		shell_flare = 1.0
	if shell_skin == null:
		if shell_code == null:
			shell_code = Shader.new()
			shell_code.code = SHELL_CODE
			shell_eye = StandardMaterial3D.new()
			shell_eye.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			shell_eye.albedo_color = Color(0.9, 0.12, 0.08)
			shell_eye.emission_enabled = true
			shell_eye.emission = SHELL_COLOR
			shell_eye.emission_energy_multiplier = 3.0
		shell_skin = ShaderMaterial.new()
		shell_skin.shader = shell_code
		shell_skin.set_shader_parameter("plates", SHELL_PLATES)
		var worn := mesh_instance.get_active_material(0) as BaseMaterial3D
		if worn != null and worn.albedo_texture != null:
			shell_skin.set_shader_parameter("skin", worn.albedo_texture)
		shell_lamp = OmniLight3D.new()
		shell_lamp.light_color = SHELL_COLOR
		shell_lamp.omni_range = 4.0
		shell_lamp.shadow_enabled = false
		shell_lamp.light_energy = 0.0
		shell_lamp.position = Vector3(0, float(config.height) * 0.6, -1.0)
		add_child(shell_lamp)
	_dress()

## The shell grows, flickers and fades, frame by frame.
func _shell_step(delta: float) -> void:
	shell_for += delta
	var goal := 0.0
	var pace := 2.4
	if shell_state == "on":
		goal = 1.0
		pace = 7.0
	elif shell_state == "tell":
		# It comes in fits and starts, more of it each time.
		goal = clampf(0.15 + shell_for * 0.5, 0.0, 0.62) * (0.6 + 0.4 * sin(clock * 34.0) * sin(clock * 11.0))
		pace = 9.0
	var shown := shell > 0.01
	shell = move_toward(shell, goal, delta * pace)
	shell_flare = maxf(0.0, shell_flare - delta * 3.2)
	shell_skin.set_shader_parameter("amount", shell)
	shell_skin.set_shader_parameter("flare", shell_flare)
	shell_lamp.light_energy = shell * 0.45 + shell_flare * 0.4
	shell_lamp.visible = shell > 0.01
	if shown != (shell > 0.01):
		_dress()

# ---------------------------------------------------------------- animation

func _clip(clip_name: String) -> Dictionary:
	if bundled_clips.has(clip_name):
		return bundled_clips[clip_name]
	if source.clips.has(clip_name):
		return source.clips[clip_name]
	if more.clips.has(clip_name):
		return more.clips[clip_name]
	for from: Dictionary in own_sets:
		if from.clips.has(clip_name):
			return from.clips[clip_name]
	return source.clips.idle

## Advances the animation. `speed` is how fast the body really moves, so the stride
## matches the ground instead of sliding over it.
func animate(delta: float, speed: float) -> void:
	clock += delta
	_trail_step()
	_life_step(delta)
	flinch = maxf(0.0, flinch - delta * 4.5)
	travel = 0.0
	if shell_skin != null:
		_shell_step(delta)
	if guard_on or guard > 0.0 or absf(guard_speed) > 0.0:
		_guard_spring(delta)
	if dying:
		death_time += delta
		if dissolving:
			var shrink := clampf(1.0 - (death_time - 0.5) / 1.3, 0.0, 1.0)
			holder.scale = Vector3.ONE * model_scale * lerpf(0.05, 1.0, shrink)
		if death_time > 0.6 and eyes.visible:
			eyes.hide()
	elif busy_left > 0.0:
		busy_left -= delta
		if busy_left <= 0.0:
			state = "move"
			gait = ""
	if loose_body:
		_lie_loose(delta)
		return
	if state == "move" and not dying:
		_stride(speed, delta)
	_unnudge()
	player.advance(delta)
	if falling:
		_fall_on(delta)
		if loose_body:
			return
	if travel_clip != "" and state in ["stagger", "attack"]:
		if not (_clip(travel_clip).travel as PackedFloat32Array).is_empty():
			var z := _travel_at(travel_clip, player.current_animation_position)
			travel = (z - travel_last) * model_scale * stride_scale
			travel_last = z
	_overlay()

## Picks idle, walk or run for the current speed and plays it at the matching rate.
func _stride(speed: float, delta: float) -> void:
	var paced := speed / (model_scale * stride_scale)
	move = clampf(paced, 0.0, 1.0)
	var wanted := str(moves.get("idle", "idle"))
	var rate := 1.0
	if paced > 0.12:
		var walk: Dictionary = _clip(moves.walk)
		var run: Dictionary = _clip(moves.run)
		wanted = str(moves.run) if paced > sqrt(float(walk.speed) * float(run.speed)) else str(moves.walk)
		var pace: Array = moves.pace
		rate = clampf(paced / float(_clip(wanted).speed), float(pace[0]), float(pace[1]))
		phase += TAU * rate * delta / float(_clip(wanted).length)
	if wanted != gait:
		gait = wanted
		player.play(wanted, 0.22)
	player.speed_scale = rate

## How much it stands, where the head jerks to, and how it leans into a step sideways.
func _life_step(delta: float) -> void:
	var standing := 1.0 if state == "move" and not dying and move < 0.12 else 0.0
	still = move_toward(still, standing, delta * 2.5)
	# Now and then the head jerks somewhere and sinks back slowly; standing it does so
	# more often and further.
	twitch_left -= delta
	if twitch_left <= 0.0:
		twitch_left = randf_range(1.2, 3.5) if still > 0.5 else randf_range(2.5, 6.0)
		var reach := 1.0 if still > 0.5 else 0.45
		twitch_goal = Vector3(randf_range(-0.28, 0.32), randf_range(-0.7, 0.7), randf_range(-0.45, 0.45)) * reach
	twitch_now = twitch_now.lerp(twitch_goal, minf(1.0, delta * 16.0))
	twitch_goal = twitch_goal.move_toward(Vector3.ZERO, delta * 0.55)
	# Sideways speed, in the body's own frame: from where it really went, so it works on a
	# guest's copy as well.
	var here := global_position
	var sideways := 0.0
	if last_spot != Vector3.INF and delta > 0.0:
		var went := (here - last_spot) / delta
		sideways = went.dot(global_transform.basis.x)
	last_spot = here
	var wanted := clampf(sideways / 3.5, -1.0, 1.0) if not dying else 0.0
	lean = lerpf(lean, wanted, minf(1.0, delta * 12.0))

## Standing still is no statue: the back sways and breathes, the arms hang and swing a
## little, the head jerks now and then. A quick step aside leans the whole body into it.
func _life() -> void:
	if loose_body or dying or skeleton == null or not rig.has("spine"):
		return
	var spine: Array = rig.spine
	var n := float(maxi(1, spine.size()))
	var w := still * (0.0 if guard > 0.01 else 1.0)
	if w > 0.01:
		var breath := sin(clock * 1.7 + phase) * 0.035
		var sway := sin(clock * 0.75 + phase) * 0.09 + sin(clock * 0.31 + phase * 1.7) * 0.05
		var roll := sin(clock * 0.55 + phase * 0.6) * 0.07
		for bone in spine:
			_nudge(bone.index, Vector3(breath + 0.06, sway, roll) * w / n)
		if rig.has("arms"):
			var side := 0
			for arm in rig.arms:
				var swing := sin(clock * 1.1 + phase + side * 2.1) * 0.12
				_nudge(int(arm.upper.index), Vector3(swing, 0, 0) * w)
				side += 1
	var head_w := 0.35 + 0.65 * still
	if guard <= 0.01 and state in ["move", "scream"]:
		_nudge(rig.head.index, twitch_now * head_w)
	if absf(lean) > 0.02:
		# Skeleton space: the model faces +Z there and its +X is the body's left.
		for bone in spine:
			_nudge(bone.index, Vector3(0.12 * absf(lean), 0, lean * 0.42) / n)
		_nudge(rig.head.index, Vector3(0, 0, -lean * 0.2))

## How the clip itself had posed the bones that were nudged since the last _unnudge().
var posed: Dictionary = {}

## Takes all nudges back, before the clip moves on: a clip does not write every bone (those it
## never moves have no track, and none is written once it has ended), and there the nudges of
## every frame would add up and wring the body out of shape.
func _unnudge() -> void:
	for index: int in posed:
		skeleton.set_bone_pose_rotation(index, posed[index])
	posed.clear()

## Rotates a bone in model space on top of whatever the clip just posed.
func _nudge(index: int, euler: Vector3) -> void:
	if not posed.has(index):
		posed[index] = skeleton.get_bone_pose_rotation(index)
	var global := skeleton.get_bone_global_pose(index).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(index, skeleton.get_bone_pose_rotation(index) * (global.inverse() * Quaternion.from_euler(euler) * global))

func _overlay() -> void:
	_life()
	if flinch > 0.01:
		var spine: Array = rig.spine
		for bone in spine:
			_nudge(bone.index, Vector3(-0.3 * flinch, flinch_side * 0.42 * flinch, flinch_side * 0.12 * flinch) / spine.size())
		_nudge(rig.head.index, Vector3(-0.32 * flinch, flinch_side * 0.25 * flinch, 0))
	if duck > 0.01:
		# Bend at the knees and lean in, so the giant fits under a door frame.
		var bend := duck * 0.55
		for leg in rig.legs:
			_nudge(leg.thigh.index, Vector3(-bend, 0, 0))
			_nudge(leg.shin.index, Vector3(bend * 2.0, 0, 0))
			_nudge(leg.foot.index, Vector3(-bend, 0, 0))
		for bone in rig.spine:
			_nudge(bone.index, Vector3(duck * 0.5 / (rig.spine as Array).size(), 0, 0))
		var pelvis: int = rig.pelvis.index
		var drop := float(rig.leg_length) * (1.0 - cos(bend))
		var up := Vector3.UP
		var above := skeleton.get_bone_parent(pelvis)
		if above >= 0:
			up = skeleton.get_bone_global_pose(above).basis.inverse() * Vector3.UP
		skeleton.set_bone_pose_position(pelvis, skeleton.get_bone_pose_position(pelvis) - up * drop)
	if guard > 0.01:
		_raise_guard(clampf(guard, 0.0, 1.15))
	if swell > 0.0:
		var pulse := 1.0 + swell * (0.2 + 0.06 * sin(clock * 34.0))
		holder.scale = Vector3(pulse, 1.0 + swell * 0.04, pulse) * model_scale

## Turns a bone, in model space and on top of whatever it is posed as, so that what points
## along `from` comes to point along `to` - as far as `weight` says.
func _point(index: int, from: Vector3, to: Vector3, weight: float) -> void:
	if from.length_squared() < 0.000001 or to.length_squared() < 0.000001:
		return
	var turn := Quaternion.IDENTITY.slerp(Quaternion(from.normalized(), to.normalized()), weight)
	var global := skeleton.get_bone_global_pose(index).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(index, skeleton.get_bone_pose_rotation(index) * (global.inverse() * turn * global))

## The Crusher's forearm before its face. No clip does this: shoulder and elbow are turned
## so that the forearm lies across the eyes, a hand's breadth before them, whatever the
## clip does with the arm meanwhile - the legs and the other arm go on walking. The head
## is drawn in behind it a little.
func _raise_guard(weight: float) -> void:
	if not eye_offsets.has(kind) or not rig.has("arms"):
		return
	var arm: Dictionary = rig.arms[GUARD_ARM]
	var other: Dictionary = rig.arms[1 - GUARD_ARM]
	# Which side the guarding arm is on (+1: the skeleton's +X), and a slow sway and a
	# quick, uneven tremble - two waves that never quite meet.
	var side := signf(float((arm.upper.origin as Vector3).x)) if absf(float((arm.upper.origin as Vector3).x)) > 0.001 else 1.0
	var sway := sin(clock * TAU / GUARD_SWAY.y) * GUARD_SWAY.x * weight
	var shiver := Vector2(sin(clock * 27.0) + 0.6 * sin(clock * 43.0 + 1.3), sin(clock * 31.0 + 0.4) + 0.5 * sin(clock * 19.0)) * GUARD_TREMBLE * weight
	var jolt := guard_jolt
	# The back hunches and twists the guarding shoulder forward; it sways a little.
	var spine: Array = rig.spine
	for bone in spine:
		_nudge(bone.index, Vector3((GUARD_HUNCH * weight - 0.15 * jolt) / spine.size(), -side * GUARD_TWIST * weight / spine.size(), sway / spine.size()))
	# The guarding shoulder rolls in and comes up; the head ducks, turns away and leans over.
	_nudge(int(arm.clav.index), Vector3(0, -side * GUARD_ROLL.x * weight, side * GUARD_ROLL.y * weight))
	_nudge(rig.head.index, Vector3(GUARD_TUCK * weight - 0.3 * jolt + shiver.x, -side * GUARD_TURN * weight + shiver.y, side * GUARD_LEAN * weight))
	# The other arm drops into a hanging claw, fingers forward, twitching.
	_claw(other, side, weight * GUARD_CLAW)
	var head := skeleton.get_bone_global_pose(rig.head.index)
	var offsets: Array = eye_offsets[kind]
	var face: Vector3 = head * (((offsets[0] as Vector3) + (offsets[1] as Vector3)) * 0.5)
	# Which way the face looks, and which way the arm's own side lies from it.
	var ahead: Vector3 = (head.basis.orthonormalized() * (skeleton.get_bone_global_rest(rig.head.index).basis.orthonormalized().inverse() * Vector3(0, 0, 1))).normalized()
	var shoulder: Vector3 = skeleton.get_bone_global_pose(arm.upper.index).origin
	var elbow_now: Vector3 = skeleton.get_bone_global_pose(arm.fore.index).origin
	var hand_now: Vector3 = skeleton.get_bone_global_pose(arm.hand.index).origin
	var out := Vector3.UP.cross(ahead).normalized()
	if out.dot(shoulder - face) < 0.0:
		out = -out
	var upper_length := shoulder.distance_to(elbow_now)
	var fore_length := elbow_now.distance_to(hand_now)
	var before := face + ahead * (GUARD_FRONT - 0.04 * jolt) + Vector3.UP * (GUARD_RISE + shiver.x * 0.2)
	var pole := out * GUARD_ELBOW.x + Vector3.DOWN * GUARD_ELBOW.y + ahead * GUARD_ELBOW.z
	# The forearm is to pass before the eyes. Where its wrist has to be for that depends on
	# where the elbow ends up, and that on the wrist: three rounds settle it.
	var lie := (-out * GUARD_LIE.x + Vector3.UP * GUARD_LIE.y).normalized()
	var elbow := elbow_now
	var wrist := hand_now
	for i in range(3):
		wrist = before + lie * fore_length * (1.0 - GUARD_ALONG)
		var reach := wrist - shoulder
		var span := clampf(reach.length(), absf(upper_length - fore_length) + 0.005, upper_length + fore_length - 0.005)
		var along := reach.normalized()
		wrist = shoulder + along * span
		var near := (upper_length * upper_length - fore_length * fore_length + span * span) / (2.0 * span)
		var bend := (pole - along * pole.dot(along)).normalized()
		elbow = shoulder + along * near + bend * sqrt(maxf(0.0, upper_length * upper_length - near * near))
		lie = (wrist - elbow).normalized()
	_point(arm.upper.index, elbow_now - shoulder, elbow - shoulder, weight)
	var fore := skeleton.get_bone_global_pose(arm.fore.index).origin
	_point(arm.fore.index, skeleton.get_bone_global_pose(arm.hand.index).origin - fore, wrist - fore, minf(weight, 1.0))
	# The forearm trembles; the hand is clenched back against it.
	_nudge(int(arm.fore.index), Vector3(shiver.x, shiver.y, 0) * 1.4)
	_nudge(int(arm.hand.index), Vector3(-0.5 * weight, 0, side * 0.35 * weight))

## The arm that does not guard: it hangs down and a little forward, its hand turned up into
## a claw, twitching now and then.
func _claw(arm: Dictionary, guard_side: float, weight: float) -> void:
	if weight <= 0.01:
		return
	var out := Vector3(-guard_side, 0, 0)
	var ahead := Vector3(0, 0, 1)
	var twitch := maxf(0.0, sin(clock * 2.3) * sin(clock * 5.9)) * 0.35
	var shoulder: Vector3 = skeleton.get_bone_global_pose(arm.upper.index).origin
	var elbow: Vector3 = skeleton.get_bone_global_pose(arm.fore.index).origin
	_point(int(arm.upper.index), elbow - shoulder, out * 0.45 + Vector3.DOWN * 0.85 + ahead * (0.25 + twitch), weight)
	var fore: Vector3 = skeleton.get_bone_global_pose(arm.fore.index).origin
	var hand: Vector3 = skeleton.get_bone_global_pose(arm.hand.index).origin
	_point(int(arm.fore.index), hand - fore, ahead * (0.7 + twitch) + Vector3.DOWN * 0.6 + out * 0.15, weight)
	_nudge(int(arm.hand.index), Vector3(-0.6 * weight, 0, 0))

## The guard comes and goes like muscle, not like a hinge: a spring towards up or down,
## fast up with a little overshoot, slower down with a sag; a jolt dies away.
func _guard_spring(delta: float) -> void:
	var up := guard_on and not dying and state == "move"
	var goal := 1.0 if up else 0.0
	var steps := maxi(1, ceili(delta / 0.02))
	var dt := delta / steps
	for i in range(steps):
		var stiff: float = GUARD_SPRING.x if up else GUARD_SPRING.z
		var damp: float = GUARD_SPRING.y if up else GUARD_SPRING.w
		guard_speed += (stiff * (goal - guard) - damp * guard_speed) * dt
		guard = clampf(guard + guard_speed * dt, 0.0, 1.15)
	guard_jolt = move_toward(guard_jolt, 0.0, delta * 4.0)
	if not up and guard < 0.005 and absf(guard_speed) < 0.05:
		guard = 0.0
		guard_speed = 0.0

func _begin(clip_name: String, blend: float, rate: float, from: float, hold: float, next_state: String) -> void:
	player.speed_scale = 1.0
	player.play(clip_name, blend, rate)
	if from > 0.0:
		player.seek(from)
	state = next_state
	busy_left = hold
	gait = ""

## Starts an attack whose blow lands `strike_at` seconds from now. Returns the clip used.
func attack(duration: float, strike_at: float = 0.36, clip_name: String = "") -> String:
	if dying:
		return ""
	if clip_name == "":
		clip_name = (moves.attacks as Array).pick_random()
	var strike: float = _clip(clip_name).strike
	# Skip the slow start of the clip and speed the wind-up a little, so the hand arrives on time.
	var lead := minf(strike, strike_at * 1.45)
	_begin(clip_name, 0.1, lead / maxf(0.05, strike_at), strike - lead, duration, "attack")
	travel_clip = clip_name
	travel_last = 0.0
	if not (_clip(clip_name).travel as PackedFloat32Array).is_empty():
		travel_last = _travel_at(clip_name, strike - lead)
	return clip_name

func _travel_at(clip_name: String, seconds: float) -> float:
	var curve: PackedFloat32Array = _clip(clip_name).travel
	var at := clampf(seconds / FRAME, 0.0, curve.size() - 1.0)
	var low := int(at)
	return lerpf(curve[low], curve[mini(low + 1, curve.size() - 1)], at - low)

## A bullet jerks the upper body; `strength` is 0..1.
func hit(from_side: float, strength: float = 1.0) -> void:
	if guard > 0.5:
		# A blow on the guard jolts it, whatever else the hit does.
		guard_jolt = maxf(guard_jolt, GUARD_JOLT * clampf(0.5 + strength, 0.5, 1.0))
	if shell_state == "on":
		# It glances off the shell: a flare where a body would flinch.
		shell_flare = maxf(shell_flare, 0.55)
		return
	flinch = clampf(maxf(flinch, 0.45 + strength * 0.55), 0.0, 1.0)
	flinch_side = from_side

## A heavy hit interrupts whatever the infected was doing. Returns how long it is stunned.
func stagger(heavy: bool, clip_name: String = "") -> float:
	if dying:
		return 0.0
	if clip_name == "":
		clip_name = "stumble" if heavy else pick_flinch()
	var rate := 1.4
	var hold := (1.75 if clip_name == "stumble" else (1.6 if clip_name.begins_with("zhit_back") else 0.85)) / rate
	_begin(clip_name, 0.07, rate, 0.0, hold, "stagger")
	travel_clip = clip_name
	travel_last = 0.0
	return hold

func pick_flinch() -> String:
	var own := str(config.get("bundled", "")) + "flinch"
	if own != "flinch" and player.has_animation(own):
		return own
	var options := ["flinch"]
	for clip_name in ["recoil", "flinch_left", "recoil_left", "zflinch", "zflinch_left"]:
		if player.has_animation(clip_name):
			options.append(clip_name)
	return options.pick_random()

## A short halt with a scream, used when an infected notices its prey.
func scream(clip_name: String = "scream") -> float:
	if dying or not player.has_animation(clip_name):
		return 0.0
	match clip_name:
		"roar": _begin(clip_name, 0.2, 1.25, 0.0, 2.2, "scream")
		"brt_roar": _begin(clip_name, 0.2, 1.2, 0.0, 2.3, "scream")
		"writhe": _begin(clip_name, 0.2, 1.3, 0.0, 1.7, "scream")
		_: _begin(clip_name, 0.15, 1.3, 0.35, 1.25, "scream")
	return busy_left

## Which pool of DEATHS fits the shot: `forward` when hit from behind, `side` is where the
## bullet was heading across the body (negative: towards the body's left), `hard` when
## the hit was far more than it took.
static func death_pool(forward: bool, headshot: bool, side: float, hard: bool) -> String:
	if forward:
		return "behind_head" if headshot else "behind"
	if hard and randf() < 0.7:
		return "hard"
	if headshot and randf() < 0.7:
		return "head"
	if absf(side) > 0.55:
		return "from_right" if side < 0.0 else "from_left"
	return "front"

## The falls of a pool that this build can do: some bodies end up in the floor in some.
func _can_do(pool: String) -> Array:
	var options: Array = DEATHS[pool]
	if not config.has("deaths"):
		return options
	var allowed: Array = config.deaths
	return options.filter(func(clip: String) -> bool: return allowed.has(clip))

## The death that fits the shot (see death_pool).
func pick_death(forward: bool, headshot: bool = false, side: float = 0.0, hard: bool = false) -> String:
	if str(config.set) == "mutant":
		return "mutant_death"
	var options := _can_do(death_pool(forward, headshot, side, hard))
	# A build that can do none of them falls the plain way for that side.
	if options.is_empty():
		options = _can_do("behind" if forward else "front")
	if options.is_empty():
		options = config.deaths
	return options.pick_random()

## Falls and stays on the ground.
func die(clip_name: String) -> void:
	dying = true
	state = "dead"
	player.speed_scale = 1.0
	var pace := randf_range(1.2, 1.4)
	player.play(clip_name, 0.1, pace)
	# A body with falls of its own goes loose in the middle of them (see _fall_on).
	falling = bool(config.get("own_falls", false)) and player.has_animation(clip_name)
	fall_was.clear()

## (v0.96, Henry: between the Stachler's fall and its ragdoll it lay stiff for a moment.) A fall
## made for the body comes to rest at its end. So the ragdoll takes over while the body is still
## going down - its head lower than FALL_LOOSE of its height, or the clip nearly over - and every
## part goes on as fast as the clip moved it. By then it falls on its front or side, not on its spines.
const FALL_LOOSE := 0.42
var falling := false
## Where each bone was one step ago, in the world, and how long that step was.
var fall_was: Dictionary = {}
var fall_step := 0.0

func _fall_on(delta: float) -> void:
	if not player.is_playing():
		falling = false
		return
	var low := _bone_at(rig.head.index).y - global_position.y < FALL_LOOSE * float(config.height)
	var late := player.current_animation_position > player.current_animation_length * 0.82
	fall_step = delta
	if not fall_was.is_empty() and delta > 0.0 and death_time > 0.3 and (low or late) and topple(Vector3.ZERO, false, true):
		falling = false
		fall_was.clear()
		return
	for bone in skeleton.get_bone_count():
		fall_was[bone] = skeleton.global_transform * skeleton.get_bone_global_pose(bone)

## A part of the body that has just gone loose goes on as the clip moved its bone.
func _carry_on(limb: Dictionary) -> void:
	var body: RigidBody3D = limb.body
	var now := body.global_transform
	var was: Transform3D = (fall_was[int(limb.bone)] as Transform3D) * (limb.offset as Transform3D).affine_inverse()
	body.linear_velocity = ((now.origin - was.origin) / fall_step).limit_length(6.0)
	var turn := (now.basis.get_rotation_quaternion() * was.basis.get_rotation_quaternion().inverse()).normalized()
	if turn.w < 0.0:
		turn = -turn
	var angle := turn.get_angle()
	body.angular_velocity = (turn.get_axis() * angle / fall_step).limit_length(12.0) if angle > 0.0005 else Vector3.ZERO

## Sinks to its knees and shrinks away; used by the Crusher inside its acid cloud.
func dissolve() -> void:
	set_shell("")
	guard_on = false
	dying = true
	dissolving = true
	state = "dead"
	player.speed_scale = 1.0
	player.play("mutant_death" if player.has_animation("mutant_death") else "death_forward", 0.15, 1.0)

## Tears off the head or an arm: the bones shrink to nothing. Returns a marker on the
## stump that keeps following the body, for blood to pour from.
func sever(part: String) -> Node3D:
	var bone: int = rig.head.index
	if part == "arm0" or part == "arm1":
		bone = rig.arms[0 if part == "arm0" else 1].upper.index
	var stump := BoneAttachment3D.new()
	skeleton.add_child(stump)
	stump.bone_idx = skeleton.get_bone_parent(bone)
	var marker := Node3D.new()
	marker.position = skeleton.get_bone_rest(bone).origin
	stump.add_child(marker)
	skeleton.set_bone_pose_scale(bone, Vector3.ONE * 0.001)
	cut_bones.append(bone)
	# A body that already lies loose loses the parts of what is gone.
	for limb in limbs.duplicate():
		if _below_cut(int(limb.bone)):
			_drop_limb(limb)
	if part == "head":
		eyes.hide()
	return marker

# ---------------------------------------------------------------- falling loose

## At most this many dead bodies lie loose at once; one more freezes the oldest that has
## lain loose for RAGDOLL_SETTLE seconds, or else falls by its clip.
const RAGDOLL_MOST := 10
const RAGDOLL_SETTLE := 1.0
## Seconds a loose body is worked out before it is frozen where it lies; it is frozen
## sooner once no part of it has moved faster than x m/s for y seconds.
const RAGDOLL_SECONDS := 4.0
## Seconds its parts are swept against passing through the floor (continuous collision).
const RAGDOLL_SWEPT := 0.7
const RAGDOLL_STILL := Vector2(0.2, 0.5)
## A loose body has come apart when a part lies this far (a share of the figure's height)
## further from the pelvis than it began, or once it has fallen this many metres below where
## it died (out of the world): it falls by its clip instead.
const RAGDOLL_TEAR := 0.35
const RAGDOLL_DROP := 12.0
## What each part weighs (kg), and how thick it is (radius, as a share of the figure's height).
const LIMB_MASS := {"pelvis": 14.0, "chest": 16.0, "head": 5.0, "upper": 2.5, "fore": 1.8, "thigh": 8.0, "shin": 4.5}
const LIMB_RADIUS := {"pelvis": 0.07, "chest": 0.075, "head": 0.055, "upper": 0.03, "fore": 0.026, "thigh": 0.045, "shin": 0.034}
## How far elbows and knees bend (radians from straight), and the joints of the trunk, the
## neck, the shoulders and the hips (swing, twist).
const LIMB_BEND := 2.4
## How fast the trunk starts to tip over the way the body is thrown (rad/s, and more the
## harder it is thrown).
const LIMB_TIP := 1.6
## Which way a hinge's angle runs, as the physics engine counts it, against the way the
## limb bends about the hinge's axis.
const HINGE_SENSE := -1.0
const LIMB_CONES := {"waist": Vector2(0.45, 0.35), "neck": Vector2(0.7, 0.6), "shoulder": Vector2(1.4, 0.7), "hip": Vector2(1.1, 0.3)}
## Every body that lies loose right now, oldest first.
static var loose: Array = []
static var limb_surface: PhysicsMaterial

## The dead body falls loose: from the pose it has now, a ragdoll of capsules takes over its
## bones and is flung at `fling` (m/s, world space). The part that was hit - the head for a
## headshot, else the chest - takes the most of it, so the body turns as it goes. Severed
## parts stay gone. False for a body without such a skeleton (hounds, soldiers) or while
## too many lie loose that have only just fallen: that one falls by its clip.
func topple(fling: Vector3, headshot: bool = false, after_fall: bool = false) -> bool:
	if rig.is_empty() or not rig.has("pelvis") or skeleton == null or loose_body or dissolving or not is_inside_tree():
		return false
	# (A body with falls made for it plays them first: loose from the start, the Spiker would
	# lie on its spines. It goes loose once it is down - see die.)
	if config.get("own_falls", false) and not after_fall:
		return false
	loose = loose.filter(func(other: Variant) -> bool: return is_instance_valid(other) and (other as InfectedVisual).is_inside_tree() and not (other as InfectedVisual).limbs.is_empty())
	if loose.size() >= RAGDOLL_MOST:
		var oldest: InfectedVisual = loose[0]
		if oldest.loose_for < RAGDOLL_SETTLE:
			return false
		oldest._freeze()
	if limb_surface == null:
		limb_surface = PhysicsMaterial.new()
		limb_surface.friction = 0.9
		limb_surface.bounce = 0.05
	var size := float(config.height)
	var side := global_basis.x.normalized()
	var spine: Array = rig.spine
	var waist: int = spine[spine.size() / 2].index
	var pelvis_at := _bone_at(rig.pelvis.index)
	var waist_at := _bone_at(waist)
	var neck_at := _bone_at(rig.neck.index)
	var head_at := _bone_at(rig.head.index)
	var upright := (neck_at - waist_at).normalized()
	if waist_at.distance_to(pelvis_at) < 0.04 * size:
		waist_at = pelvis_at + upright * 0.1 * size
	var crown := (head_at - neck_at).normalized() if head_at.distance_to(neck_at) > 0.01 else upright
	var pelvis := _limb("pelvis", rig.pelvis.index, pelvis_at, waist_at, side, size)
	var chest := _limb("chest", waist, waist_at, neck_at, side, size)
	var head := _limb("head", rig.head.index, head_at, head_at + crown * 0.15 * size, side, size)
	_cone(pelvis, chest, waist_at, upright, side, LIMB_CONES.waist)
	_cone(chest, head, head_at, crown, side, LIMB_CONES.neck)
	for i in range(2):
		var arm: Dictionary = rig.arms[i]
		var shoulder := _bone_at(arm.upper.index)
		var elbow := _bone_at(arm.fore.index)
		var wrist := _bone_at(arm.hand.index)
		var upper := _limb("upper", arm.upper.index, shoulder, elbow, side, size)
		var fore := _limb("fore", arm.fore.index, elbow, wrist + (wrist - elbow) * 0.3, side, size)
		_cone(chest, upper, shoulder, (elbow - shoulder).normalized(), side, LIMB_CONES.shoulder)
		_hinge(upper, fore, elbow, (elbow - shoulder).normalized(), (wrist - elbow).normalized(), side)
	for i in range(2):
		var leg: Dictionary = rig.legs[i]
		var hip := _bone_at(leg.thigh.index)
		var knee := _bone_at(leg.shin.index)
		var ankle := _bone_at(leg.foot.index)
		var thigh := _limb("thigh", leg.thigh.index, hip, knee, side, size)
		var shin := _limb("shin", leg.shin.index, knee, ankle, side, size)
		_cone(pelvis, thigh, hip, (knee - hip).normalized(), side, LIMB_CONES.hip)
		_hinge(thigh, shin, knee, (knee - hip).normalized(), (ankle - knee).normalized(), -side)
	if limbs.is_empty():
		return false
	var struck: Dictionary = head if headshot and not head.is_empty() else chest
	# The trunk tips over the way it is thrown, so that no body stays kneeling upright.
	var way := Vector3(fling.x, 0, fling.z)
	var tip := Vector3.UP.cross(way.normalized()) * (LIMB_TIP + way.length() * 0.25) if way.length() > 0.05 else Vector3.ZERO
	for limb in limbs:
		var body: RigidBody3D = limb.body
		body.linear_velocity = fling * (1.6 if limb == struck else 0.85)
		if limb == pelvis or limb == chest:
			body.angular_velocity = tip
		if after_fall and fall_was.has(int(limb.bone)):
			_carry_on(limb)
	loose_body = true
	loose_for = 0.0
	still_for = 0.0
	fell_from = global_position.y
	loose.append(self)
	return true

func _bone_at(bone: int) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin

## True for a bone that is torn off or hangs on one that is.
func _below_cut(bone: int) -> bool:
	while bone >= 0:
		if cut_bones.has(bone):
			return true
		bone = skeleton.get_bone_parent(bone)
	return false

## One part of a loose body: a capsule from `from` to `to` that drives `bone`. Nothing
## collides with it but the world, and it with nothing else; empty for a severed part.
func _limb(key: String, bone: int, from: Vector3, to: Vector3, side: Vector3, size: float) -> Dictionary:
	if _below_cut(bone):
		return {}
	var radius := float(LIMB_RADIUS[key]) * size
	var along := to - from
	var up := along.normalized() if along.length() > 0.001 else Vector3.UP
	var across := side - up * side.dot(up)
	across = across.normalized() if across.length() > 0.05 else up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var body := RigidBody3D.new()
	body.top_level = true
	body.collision_layer = 0
	body.collision_mask = 1 | 16
	body.mass = float(LIMB_MASS[key])
	body.physics_material_override = limb_surface
	body.linear_damp = 0.1
	body.angular_damp = 2.5
	# (Thrown hard, a thin limb would pass through a floor and tear the body apart.)
	body.continuous_cd = true
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = maxf(along.length() + radius, radius * 2.0 + 0.01)
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	body.add_child(shape)
	add_child(body)
	body.global_transform = Transform3D(Basis(across, up, across.cross(up)), (from + to) * 0.5)
	var limb := {"bone": bone, "body": body, "joints": [], "offset": body.global_transform.affine_inverse() * (skeleton.global_transform * skeleton.get_bone_global_pose(bone))}
	if not limbs.is_empty():
		limb["reach"] = (limbs[0].body as RigidBody3D).global_position.distance_to(body.global_position)
	# (v0.94) Where the bone's parent lies, kept once: relative to the nearest part further up
	# that is driven too ("above"), or as it is (none such). _drive then needs no pose of the
	# whole skeleton worked out anew for every part (ten times a step for every loose body).
	var parent := skeleton.get_bone_parent(bone)
	limb["above"] = -1
	limb["rel"] = skeleton.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
	var up_bone := parent
	while up_bone >= 0:
		var found := false
		for other: Dictionary in limbs:
			if int(other.bone) == up_bone:
				found = true
				break
		if found:
			limb["above"] = up_bone
			limb["rel"] = skeleton.get_bone_global_pose(up_bone).affine_inverse() * skeleton.get_bone_global_pose(parent)
			break
		up_bone = skeleton.get_bone_parent(up_bone)
	limbs.append(limb)
	return limb

func _join(joint: Joint3D, a: Dictionary, b: Dictionary, frame: Transform3D) -> void:
	add_child(joint)
	joint.top_level = true
	joint.global_transform = frame
	joint.node_a = joint.get_path_to(a.body)
	joint.node_b = joint.get_path_to(b.body)
	limb_joints.append(joint)
	(a.joints as Array).append(joint)
	(b.joints as Array).append(joint)

## A ball joint (shoulder, hip, waist, neck) at `at`, twisting about `axis`, the way the
## child part points.
func _cone(a: Dictionary, b: Dictionary, at: Vector3, axis: Vector3, side: Vector3, spans: Vector2) -> void:
	if a.is_empty() or b.is_empty():
		return
	var across := side - axis * side.dot(axis)
	across = across.normalized() if across.length() > 0.05 else axis.cross(Vector3.UP).normalized()
	var joint := ConeTwistJoint3D.new()
	joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, spans.x)
	joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, spans.y)
	_join(joint, a, b, Transform3D(Basis(axis, across, axis.cross(across)), at))

## An elbow or a knee at `at`: it bends about `axis` - from straight (the parent's way,
## `upper`) as far as LIMB_BEND, never the wrong way - from however it is bent now (`lower`).
func _hinge(a: Dictionary, b: Dictionary, at: Vector3, upper: Vector3, lower: Vector3, axis: Vector3) -> void:
	if a.is_empty() or b.is_empty():
		return
	var ahead := lower - axis * lower.dot(axis)
	ahead = ahead.normalized() if ahead.length() > 0.05 else upper
	# How far it is bent now (positive: the way it bends), how far it may still straighten
	# and how far it may still fold.
	var bent := atan2(axis.dot(upper.cross(lower)), upper.dot(lower))
	var straighten := minf(0.0, -bent - 0.05)
	var fold := maxf(0.05, LIMB_BEND - bent)
	var joint := HingeJoint3D.new()
	joint.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
	joint.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, straighten if HINGE_SENSE > 0.0 else -fold)
	joint.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, fold if HINGE_SENSE > 0.0 else -straighten)
	_join(joint, a, b, Transform3D(Basis(ahead, axis.cross(ahead), axis), at))

## Takes one part of a loose body away, with its joints (a limb torn off as it lies).
func _drop_limb(limb: Dictionary) -> void:
	for joint in limb.joints:
		if is_instance_valid(joint):
			limb_joints.erase(joint)
			(joint as Node).queue_free()
	(limb.body as Node).queue_free()
	limbs.erase(limb)

## Sets every driven bone where its part lies, parents first, and keeps the infected's own
## place over the pelvis, so whatever hangs on it (flames, the hit zone) goes along.
func _drive() -> void:
	var host := get_parent() as Node3D
	if host is Infected and not limbs.is_empty():
		var hips: Vector3 = (limbs[0].body as RigidBody3D).global_position
		host.global_position = Vector3(hips.x, host.global_position.y, hips.z)
	var to_skeleton := skeleton.global_transform.affine_inverse()
	# (Parents first: each part's place in the skeleton is known by the time its children need it.)
	var placed := {}
	for limb in limbs:
		var bone: int = limb.bone
		var target: Transform3D = to_skeleton * (limb.body as RigidBody3D).global_transform * (limb.offset as Transform3D)
		placed[bone] = target
		var above := int(limb.get("above", -1))
		var parent_at: Transform3D = limb.get("rel", Transform3D.IDENTITY)
		if above >= 0 and placed.has(above):
			parent_at = (placed[above] as Transform3D) * parent_at
		var local := parent_at.affine_inverse() * target if skeleton.get_bone_parent(bone) >= 0 else target
		skeleton.set_bone_pose_position(bone, local.origin)
		skeleton.set_bone_pose_rotation(bone, local.basis.get_rotation_quaternion())

func _lie_loose(delta: float) -> void:
	if limbs.is_empty():
		return
	var was := loose_for
	loose_for += delta
	if _torn():
		_give_up()
		return
	# (v0.94) The sweep that keeps a thin part from passing through the floor is only needed
	# while the body is thrown; after that it is the dearest part of a loose body.
	if was < RAGDOLL_SWEPT and loose_for >= RAGDOLL_SWEPT:
		for limb in limbs:
			(limb.body as RigidBody3D).continuous_cd = false
	_drive()
	var fastest := 0.0
	for limb in limbs:
		fastest = maxf(fastest, (limb.body as RigidBody3D).linear_velocity.length())
	still_for = still_for + delta if fastest < RAGDOLL_STILL.x else 0.0
	if loose_for > RAGDOLL_SECONDS or (loose_for > 1.5 and still_for > RAGDOLL_STILL.y):
		_freeze()

## True once the loose body has come apart (a part far from where its joints hold it) or
## has dropped out of the world: then it is better to let it fall by its clip.
func _torn() -> bool:
	var hips := (limbs[0].body as RigidBody3D).global_position
	if not hips.is_finite() or hips.y < fell_from - RAGDOLL_DROP:
		return true
	var size := float(config.height)
	for limb in limbs:
		var at := (limb.body as RigidBody3D).global_position
		if not at.is_finite() or (limb.has("reach") and hips.distance_to(at) > float(limb.reach) + RAGDOLL_TEAR * size):
			return true
	return false

## A body that came apart: the parts go, and it falls by its death clip where it is.
func _give_up() -> void:
	_freeze()
	loose_body = false
	player.advance(0.0)

## Leaves the body lying as it is: the parts go, the bones stay where they put them.
func _freeze() -> void:
	if limbs.is_empty():
		return
	if is_inside_tree():
		_drive()
	for joint in limb_joints:
		if is_instance_valid(joint):
			joint.queue_free()
	limb_joints.clear()
	for limb in limbs:
		(limb.body as Node).queue_free()
	limbs.clear()
	loose.erase(self)

func pick_attack() -> String:
	var clip_name: String = (moves.attacks as Array).pick_random()
	# A blow may come off either side.
	if not clip_name.ends_with("_left") and randf() < 0.5 and player.has_animation(clip_name + "_left"):
		clip_name += "_left"
	return clip_name

## The clip of a heavy hit: stumbling on or knocked back.
func pick_stumble() -> String:
	var options := ["stumble"]
	for clip_name in ["zhit_back", "zhit_back_left"]:
		if player.has_animation(clip_name):
			options.append(clip_name)
	return options.pick_random()

## The step aside of a juke (Infected._juke): +1 to its right.
func dodge(side: float) -> void:
	var clip_name := "zdodge_right" if side > 0.0 else "zdodge_left"
	if dying or state != "move" or not player.has_animation(clip_name):
		return
	_begin(clip_name, 0.08, 2.4, 0.15, 0.52, "dodge")

## A clip that fits one standing about, or "" for none.
func idle_pick() -> String:
	var options: Array = []
	for clip_name in IDLE_ACTS:
		if player.has_animation(clip_name):
			options.append(clip_name)
	# Feeding is the most usual by far.
	if options.has("feed"):
		options.append("feed")
		options.append("feed")
	return "" if options.is_empty() else options.pick_random()

## Plays an idle clip for `hold` seconds (a loop such as feeding goes on that long), then
## goes back to standing. Interrupted by anything else.
func idle_act(clip_name: String, hold: float) -> void:
	if dying or not player.has_animation(clip_name):
		return
	match clip_name:
		"feed": _begin(clip_name, 0.45, randf_range(0.85, 1.1), randf() * 2.0, hold, "scream")
		"scream": _begin(clip_name, 0.25, 0.8, 0.35, hold, "scream")
		_: _begin(clip_name, 0.25, 0.85, 0.0, hold, "scream")

## How long an idle clip lasts when played by itself (a loop: as long as wanted).
func idle_length(clip_name: String) -> float:
	match clip_name:
		"feed": return randf_range(4.0, 9.0)
		"scream": return 1.6
		"writhe": return 2.6
		"zidle_scratch": return randf_range(3.5, 5.0)
		"zidle_look": return randf_range(3.0, 4.5)
		"zidle_twitch": return randf_range(2.5, 4.0)
		"zscream": return 2.4
	return 1.3

## Leaves whatever it does to stand and come (woken while feeding).
func wake() -> void:
	if dying or state != "scream":
		return
	state = "move"
	busy_left = 0.0
	gait = ""

## Only the Ripper leaps; everyone else ignores the call.
func pounce() -> void:
	pass

## The middle of the head's hit zone. For a look with a "skull" in KINDS it lies above and
## behind the eyes, along the head's own up, so that a shot at the forehead or the cap
## strikes it too, however the head is bent; otherwise it is the head bone.
func skull_position() -> Vector3:
	if not config.has("skull") or not eye_offsets.has(kind):
		return head_position()
	var head := skeleton.get_bone_global_pose(rig.head.index)
	var offsets: Array = eye_offsets[kind]
	var eyes: Vector3 = head * (((offsets[0] as Vector3) + (offsets[1] as Vector3)) * 0.5)
	var turn: Basis = head.basis.orthonormalized() * skeleton.get_bone_global_rest(rig.head.index).basis.orthonormalized().inverse()
	var skull: Vector2 = config.skull
	return skeleton.global_transform * (eyes + (turn * Vector3.UP * skull.x - turn * Vector3(0, 0, 1) * skull.y) / model_scale)

func head_position() -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(rig.head.index).origin
