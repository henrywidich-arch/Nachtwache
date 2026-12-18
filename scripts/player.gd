class_name Survivor
extends CharacterBody3D
## Input and local weapon behaviour. Damage and rewards are resolved by Game.

const BASE_FOV := 74.0
## slot: number key, the one of the weapon's kind (KINDS). price: cost in the weapon shop.
## flash: size of the muzzle flash.
const WEAPONS := {
	"rifle": {"label": "M4A4", "slot": 1, "price": 0, "sound": "shot", "magazine": 30, "reserve_max": 180, "reload_time": 1.75, "interval": 0.115, "damage": 30.0, "head_multiplier": 2.7, "spread": 0.011, "kick": 0.011, "flash": 1.0, "cues": [[0.15, "mag_out"], [0.62, "mag_in"], [0.85, "bolt"]]},
	# The AK-47: harder hits, more kick. Parts: see ATTACHMENTS. cycle: its bolt carrier runs
	# back with every shot and throws a rifle case from the port on the right (casing).
	"ak": {"label": "AK-47", "slot": 1, "price": 300, "sound": "ak", "magazine": 30, "reserve_max": 180, "reload_time": 2.5, "interval": 0.1, "casing": "rifle", "cycle": true, "damage": 36.0, "head_multiplier": 2.6, "spread": 0.014, "kick": 0.014, "flash": 1.1, "cues": [[0.15, "mag_out"], [0.62, "mag_in"], [0.85, "bolt"]]},
	# The G36: the quickest and steadiest of the rifles, with a reload that sounds like no
	# other's. Parts: see ATTACHMENTS. casing: a rifle case flies from its port on the right.
	"g36": {"label": "G36", "slot": 1, "price": 450, "sound": "g36", "magazine": 30, "reserve_max": 240, "reload_time": 2.2, "interval": 0.08, "casing": "rifle", "damage": 33.0, "head_multiplier": 2.7, "spread": 0.0085, "kick": 0.009, "flash": 1.0, "cues": [[0.15, "g36_mag_out"], [0.62, "g36_mag_in"], [0.85, "g36_bolt"]]},
	# The WIRBEL (tools/blender_make_wirbel.py): a rifle whose magazine is a drum of 45 rounds
	# lying along the barrel on top; it turns on by one of its eight flutes with every shot
	# (rotor: steps to a turn, see _rotor). In its numbers it lies between the AK and the
	# M21E: 370 damage a second while it fires (AK 360, M21E 380), a magazine half as big
	# again as the AK's, a slower reload. Sold from round three. Parts: see ATTACHMENTS.
	"wirbel": {"label": "WIRBEL W-45", "slot": 1, "price": 600, "sound": "wirbel", "magazine": 45, "reserve_max": 270, "reload_time": 3.0, "interval": 0.095, "casing": "rifle", "damage": 37.0, "head_multiplier": 2.4, "spread": 0.016, "kick": 0.0125, "flash": 1.2, "rotor": 8, "cues": [[0.15, "mag_out"], [0.62, "mag_in"], [0.85, "bolt"]]},
	# The FALKE (tools/blender_make_falke.py): a battle rifle of the modern modular kind, grey-blue,
	# 7.62 from a straight box of twenty. It hits hardest of the automatic rifles and fires
	# slower than the G36: 460 a second while it fires (G36 440, WIRBEL 390), but it holds
	# twenty and kicks harder, and its reload is slow. Sold from round three. cycle: its
	# charging handle runs back with the bolt at every shot and its trigger moves (as on the
	# WIRBEL, without a drum). Parts: see ATTACHMENTS.
	"falke": {"label": "FALKE SK-17", "slot": 1, "price": 650, "sound": "falke", "magazine": 20, "reserve_max": 160, "reload_time": 2.6, "interval": 0.1, "casing": "rifle", "damage": 45.0, "head_multiplier": 2.5, "spread": 0.0105, "kick": 0.0165, "flash": 1.25, "punch": 1.15, "settle": 0.55, "cycle": true, "cues": [[0.15, "mag_out"], [0.62, "mag_in"], [0.85, "bolt"]]},
	# (v0.95) The KOBALT (tools/blender_make_kobalt.py): the service carbine of the blue C.R.U.
	# soldiers on the FALKE's frame, cobalt blue, a fine line of blue light laid into it, and a blue muzzle
	# flash (flash_color). Fine-tuned between the G36 and the FALKE: quick (770 a minute) and
	# steady, 32 rounds; its hits do less than the FALKE's, but it barely climbs, and its
	# reload is the quickest of the rifles sold from round three. glow: the
	# light in it glows up a little with every shot (WeaponView.glow_shot).
	"kobalt": {"label": "KOBALT K-9", "slot": 1, "price": 560, "sound": "g36", "magazine": 32, "reserve_max": 224, "reload_time": 2.05, "interval": 0.078, "casing": "rifle", "damage": 29.0, "head_multiplier": 2.8, "spread": 0.0078, "kick": 0.0078, "flash": 0.9, "flash_color": "6fb8ff", "glow": true, "settle": 0.62, "cycle": true, "cues": [[0.15, "g36_mag_out"], [0.62, "g36_mag_in"], [0.85, "g36_bolt"]]},
	"p90": {"label": "P90", "slot": 1, "price": 100, "sound": "p90", "magazine": 50, "reserve_max": 250, "reload_time": 2.15, "interval": 0.075, "damage": 27.0, "head_multiplier": 3.0, "spread": 0.016, "kick": 0.0072, "flash": 0.85},
	# cues: when in its reload each step is heard. Parts for it: see ATTACHMENTS.
	"ump": {"label": "UMP45", "slot": 1, "price": 220, "sound": "ump", "magazine": 25, "reserve_max": 200, "reload_time": 2.3, "interval": 0.1, "damage": 36.0, "head_multiplier": 2.8, "spread": 0.013, "kick": 0.0095, "flash": 0.9, "cues": [[0.15, "mag_out"], [0.62, "mag_in"], [0.85, "bolt"]]},
	# The MP7: small and very quick, its magazine in the pistol grip. It has no iron sights,
	# only the rail on top: it is aimed along that, or through a sight (see ATTACHMENTS).
	"mp7": {"label": "MP7", "slot": 1, "price": 280, "sound": "mp7", "magazine": 30, "reserve_max": 240, "reload_time": 2.0, "interval": 0.063, "damage": 25.0, "head_multiplier": 2.9, "spread": 0.012, "kick": 0.0068, "flash": 0.75, "cues": [[0.15, "mag_out"], [0.62, "mag_in"], [0.85, "bolt"]]},
	# quiet: a suppressed shot gives nobody the direction it came from.
	"badger": {"label": "HONEY BADGER", "slot": 1, "price": 350, "quiet": true, "sound": "badger", "magazine": 30, "reserve_max": 210, "reload_time": 1.9, "interval": 0.082, "damage": 32.0, "head_multiplier": 2.6, "spread": 0.008, "kick": 0.0085, "flash": 0.4},
	# pellets: shots per blast, each doing `damage`. shells: loaded one at a time, `reload_time`
	# each. punch: how hard the weapon slams back. settle: share of the muzzle climb that
	# comes back down by itself. push: how fast a blast from close by throws back whoever
	# it does not kill, in metres a second with every pellet on the body. slam: every shot also
	# jolts the gun in the hands up, back and aside (the automatic shotgun).
	# A shotgun is the weapon for a pack in a doorway. spread: the edge of its cone, which
	# the pellets fill evenly (shot_pattern). carry: shot goes on through a soft body - the
	# share of a pellet's force that reaches the next body behind, and the one behind that
	# (see _carry; armour, shields and the big ones stop it).
	"shotgun": {"label": "SCHROTFLINTE", "slot": 1, "price": 250, "sound": "shotgun", "magazine": 8, "reserve_max": 48, "reload_time": 0.4, "interval": 0.7, "damage": 24.0, "head_multiplier": 1.5, "spread": 0.1, "kick": 0.066, "flash": 2.2, "pellets": 12, "carry": [0.7, 0.5], "shells": true, "punch": 3.1, "settle": 0.72, "push": 8.5},
	# group: the shop tab it is sold on (which are sold at all: WeaponFinds.STANDARD).
	"pistol": {"label": "M9 PISTOLE", "slot": 2, "price": 60, "group": "sidearms", "sound": "pistol", "magazine": 15, "reserve_max": 120, "reload_time": 1.35, "interval": 0.15, "damage": 26.0, "head_multiplier": 3.0, "spread": 0.012, "kick": 0.014, "flash": 0.8},
	"usp": {"label": "USP .45", "slot": 2, "price": 260, "group": "sidearms", "sound": "pistol", "magazine": 12, "reserve_max": 120, "reload_time": 1.65, "interval": 0.22, "semi": true, "damage": 55.0, "head_multiplier": 2.7, "spread": 0.009, "kick": 0.021, "flash": 0.9},
	"g18": {"label": "G18 AUTOMATIK", "slot": 2, "price": 380, "group": "sidearms", "sound": "pistol", "magazine": 18, "reserve_max": 162, "reload_time": 1.8, "interval": 0.065, "damage": 24.0, "head_multiplier": 2.5, "spread": 0.018, "kick": 0.012, "flash": 0.65},
	"deagle": {"label": "DESERT EAGLE", "slot": 2, "price": 500, "group": "sidearms", "sound": "revolver", "magazine": 7, "reserve_max": 56, "reload_time": 2.0, "interval": 0.38, "semi": true, "damage": 125.0, "head_multiplier": 2.4, "spread": 0.008, "kick": 0.052, "flash": 1.5, "punch": 1.9, "settle": 0.75},
	# The HORNISSE (tools/blender_make_hornet.py): a machine pistol - a sidearm that empties
	# its long magazine in a second and a half, light rounds, good up close. Its interval is
	# under three physics steps, so that it really fires every third one: 1200 a minute.
	# Beside the G18 (900 a minute, 24 a hit, 18 rounds) it hits lighter and holds longer:
	# 320 a second while it fires, 480 a magazine (the G18: 360 and 432).
	"hornet": {"label": "HORNISSE MP-9", "slot": 2, "price": 380, "group": "sidearms", "sound": "hornet", "magazine": 30, "reserve_max": 180, "reload_time": 1.7, "interval": 0.049, "damage": 16.0, "head_multiplier": 2.4, "spread": 0.022, "kick": 0.0075, "flash": 0.7, "casing": "9mm", "buzz": 1.0, "cues": [[0.15, "mag_out"], [0.62, "mag_in"], [0.85, "bolt"]]},
	"revolver": {"label": ".44 MAGNUM", "slot": 2, "price": 220, "group": "sidearms", "sound": "revolver", "magazine": 6, "reserve_max": 60, "reload_time": 2.4, "interval": 0.5, "damage": 110.0, "head_multiplier": 2.4, "spread": 0.006, "kick": 0.05, "flash": 1.5, "punch": 2.0, "settle": 0.8},
	"autoshotgun": {"label": "AUTO-SCHROTFLINTE", "slot": 3, "price": 500, "group": "heavy", "sound": "autoshotgun", "magazine": 12, "reserve_max": 72, "reload_time": 2.0, "interval": 0.3, "damage": 16.0, "head_multiplier": 1.5, "spread": 0.085, "kick": 0.038, "flash": 2.0, "pellets": 10, "carry": [0.65, 0.4], "punch": 3.4, "settle": 0.7, "push": 4.5, "slam": 1.0},
	# scope: field of view through the sight. pierce: how many more bodies a bullet goes
	# through. bolt: the action is worked by hand after every shot.
	"sniper": {"label": "SCHARFSCHÜTZENGEWEHR", "slot": 3, "price": 450, "group": "heavy", "sound": "sniper", "magazine": 5, "reserve_max": 40, "reload_time": 2.6, "interval": 1.2, "damage": 260.0, "head_multiplier": 2.5, "spread": 0.03, "kick": 0.06, "flash": 1.6, "punch": 2.4, "settle": 0.85, "aim_spread": 0.18, "scope": 13.0, "pierce": 3, "bolt": true},
	# grenade: fires 40 mm shells that go off where they land. The launcher is the M32 of
	# Combat Arms: one shell a second (its shot takes as long), six in a revolving drum
	# that is loaded shell by shell (drum: see DRUM; reload_time is one shell). draw:
	# seconds after it is taken in hand before it can fire.
	"launcher": {"label": "M32 GRANATWERFER", "slot": 3, "price": 900, "group": "class", "sound": "launcher", "magazine": 6, "reserve_max": 18, "reload_time": 1.0, "interval": 1.0, "damage": 0.0, "head_multiplier": 1.0, "spread": 0.0, "kick": 0.05, "flash": 0.9, "punch": 2.2, "settle": 0.8, "grenade": true, "drum": true, "draw": 1.2},
	# spin: seconds the barrels need to come up to speed before the first shot.
	# The machine gun: a hundred rounds in the box and four boxes more. Shares its key with
	# the minigun.
	"mg": {"label": "MASCHINENGEWEHR", "slot": 3, "price": 800, "group": "heavy", "sound": "mg", "magazine": 100, "reserve_max": 400, "reload_time": 4.2, "interval": 0.085, "damage": 31.0, "head_multiplier": 2.2, "spread": 0.022, "kick": 0.0085, "flash": 1.2, "cues": [[0.14, "mag_out"], [0.6, "mag_in"], [0.86, "bolt"]]},
	# The M21E (its id is mg2), the second machine gun: heavier rounds from a drum of 75 that
	# hangs under it on the left and comes off whole. Shares its key with the machine gun and
	# the minigun.
	"adler": {"label": "ADLER MG 125", "slot": 3, "price": 1450, "group": "heavy", "sound": "mg2", "magazine": 125, "reserve_max": 250, "reload_time": 4.85, "interval": 0.08, "damage": 43.0, "head_multiplier": 2.2, "spread": 0.018, "kick": 0.012, "flash": 1.35, "cues": [[0.14, "mag_out"], [0.6, "mag_in"], [0.86, "bolt"]]},
	"mg2": {"label": "M21E", "slot": 3, "price": 950, "group": "heavy", "sound": "mg2", "magazine": 75, "reserve_max": 300, "reload_time": 4.0, "interval": 0.09, "damage": 38.0, "head_multiplier": 2.2, "spread": 0.02, "kick": 0.011, "flash": 1.3, "cues": [[0.14, "mag_out"], [0.6, "mag_in"], [0.86, "bolt"]]},
	"minigun": {"label": "MINIGUN", "slot": 3, "price": 1500, "group": "class", "sound": "minigun", "magazine": 200, "reserve_max": 600, "reload_time": 4.5, "interval": 0.045, "damage": 21.0, "head_multiplier": 1.8, "spread": 0.03, "kick": 0.0035, "flash": 1.1, "spin": 0.55},
	# semi: one shot for every pull of the trigger. zoom and aim_spread: see ATTACHMENTS.
	"m14": {"label": "M14", "slot": 1, "price": 320, "sound": "m14", "semi": true, "magazine": 20, "reserve_max": 140, "reload_time": 2.3, "interval": 0.2, "damage": 93.0, "head_multiplier": 2.6, "spread": 0.006, "kick": 0.028, "flash": 1.3, "punch": 1.6, "settle": 0.6, "zoom": 38.0, "aim_spread": 0.3, "pierce": 1},
	"svd": {"label": "SVD DRAGUNOW", "slot": 3, "price": 650, "group": "heavy", "sound": "svd", "semi": true, "magazine": 10, "reserve_max": 60, "reload_time": 2.7, "interval": 0.38, "damage": 165.0, "head_multiplier": 2.4, "spread": 0.02, "kick": 0.04, "flash": 1.4, "punch": 1.8, "settle": 0.85, "aim_spread": 0.32, "scope": 15.0, "pierce": 1},
	# The weapons of the group "class" are the special weapons of the classes
	# (Skills.CLASSES): neither sold nor found.
	# flame: no bullets but a stream of fire (see _flame); its magazine is its tank.
	"flamer": {"label": "FLAMMENWERFER", "slot": 3, "price": 700, "group": "class", "sound": "flamer", "magazine": 150, "reserve_max": 300, "reload_time": 3.2, "interval": 0.06, "damage": 9.0, "head_multiplier": 1.0, "spread": 0.0, "kick": 0.0, "flash": 0.0, "flame": true},
	# special: factor on what it does to special infected.
	# burning: its bullets burn - seconds whoever they strike goes on burning. blow: metres
	# a second a bullet throws back whoever is still standing after it, at any distance.
	# ricochet: how often a bullet glances off walls, floors and shields, looking for the
	# next body (see _ricochet). Two shots and a long reload have to be worth it.
	"nitro": {"label": "DOPPELBÜCHSE .600", "slot": 3, "price": 650, "group": "heavy", "sound": "nitro", "semi": true, "magazine": 2, "reserve_max": 36, "reload_time": 2.0, "interval": 0.25, "damage": 475.0, "head_multiplier": 1.8, "spread": 0.012, "kick": 0.085, "flash": 1.9, "punch": 3.0, "settle": 0.85, "zoom": 42.0, "aim_spread": 0.3, "special": 1.5, "pierce": 2, "blow": 8.0, "ricochet": 1},
	# shield: share of its damage that goes through a shield. armour: share of what a
	# soldier's armour stops that it still stops against this weapon.
	"fifty": {"label": "M107 KALIBER .50", "slot": 3, "price": 900, "group": "class", "sound": "fifty", "semi": true, "magazine": 5, "reserve_max": 30, "reload_time": 3.4, "interval": 0.7, "damage": 520.0, "head_multiplier": 2.0, "spread": 0.03, "kick": 0.075, "flash": 2.0, "punch": 3.0, "settle": 0.9, "aim_spread": 0.22, "scope": 11.0, "pierce": 4, "shield": 1.0, "armour": 0.0}
}
## Shots with these sounds are suppressed (what a co-op guest's shot is known by).
const QUIET_SOUNDS := ["badger", "ump_sil", "ak_sil", "g36_sil", "mp7_sil", "hornet_sil", "wirbel_sil", "falke_sil"]
const ORDER := ["rifle", "ak", "g36", "wirbel", "falke", "kobalt", "p90", "ump", "mp7", "badger", "m14", "shotgun", "pistol", "usp", "g18", "hornet", "revolver", "deagle", "autoshotgun", "sniper", "svd", "launcher", "mg", "mg2", "minigun", "flamer", "nitro", "fifty", "adler"]
## The three kinds of weapon: the key that takes one in hand, what the interface calls
## it, and the shop lists whose weapons are of that kind. Two primary slots come issued;
## a single sling adds a third. Heavy weapons and purchased sidearms keep one slot each.
const KINDS := {
	"primary": {"key": 1, "label": "PRIMÄRWAFFE", "groups": ["weapons"]},
	"heavy": {"key": 2, "label": "SCHWERE WAFFE", "groups": ["heavy"]},
	"secondary": {"key": 3, "label": "SEKUNDÄRWAFFE", "groups": ["sidearms"]},
	# The special weapon of the class (Skills.CLASSES): a place and a key of its own. It is
	# neither bought nor found and takes no ammunition; what it holds is its charge.
	"special": {"key": 5, "label": "SPEZIALWAFFE", "groups": ["class"]}
}
const Ballistics := preload("res://scripts/weapon_balance.gd")
## The rifles whose bullets go on through the first body with the ability for it.
const RIFLES := ["rifle", "ak", "g36", "wirbel", "falke", "kobalt", "badger"]
## What charges the special weapon, as a share of a full load: a kill by the kind of enemy
## (Skills.kind_of), the death of a boss, and damage to a boss (for all of its health). It
## does not charge itself: nothing counts that falls within SPECIAL_ECHO seconds of its
## last shot. A mission begins with SPECIAL_START of a load.
const SPECIAL_KILL := {"common": 0.025, "special": 0.06, "cru": 0.05}
const SPECIAL_BOSS_KILL := 0.2
const SPECIAL_BOSS_HARM := 0.8
const SPECIAL_ECHO := 2.5
const SPECIAL_START := 0.5
const BOSSES := ["crusher", "prowler", "harvester"]
## The fourth group, on key 4 (and on 3 for whoever carries no sidearm): what is thrown or
## laid, in the order the key steps through it. One of them is taken in hand and thrown
## (the mine: laid) with the trigger; each still has its own key as well (THROW_KEYS, B).
const THROW_GROUP_KEY := 4
const THROWABLES := ["grenade", "flashbang", "molotov", "heal", "claymore", "medpack"]
## What the workbench does to a weapon, line by line. key: where the weapon's record keeps
## the level of the line ("level" is the damage, as it always was). prices: one for each
## level, before the difficulty's factor. Damage steps depend on the weapon profile.
const UPGRADES := {
	"damage": {"label": "SCHADEN", "key": "level", "prices": [250, 250, 250]},
	"mags": {"label": "MAGAZIN", "key": "mags", "prices": [200], "step": 0.5},
	"pouch": {"label": "MUNITION", "key": "pouch", "prices": [150, 220], "step": 0.25},
	"drill": {"label": "NACHLADEN", "key": "drill", "prices": [180, 260], "step": 0.12},
	"brace": {"label": "STABILITÄT", "key": "brace", "prices": [150, 220], "step": 0.15}
}
## What a level of damage gives a weapon that fires no bullets (flame, shells): a share.
const UPGRADE_SHARE := 0.15
## Parts the shop sells for a weapon. slot: only one part per slot is on the weapon at a
## time. set: values of the weapon's table that the part replaces (aim_spread: how much of
## the scatter is left when aiming; zoom: field of view when aiming; scope: field of view
## through a telescopic sight; scope_turn: how much slower the view turns through it).
## scale: values it multiplies.
const PISTOL_PARTS := {
	"reddot": {"label": "KOMPAKTES ROTPUNKTVISIER", "price": 140, "slot": "sight", "note": "Kompaktes Reflexvisier für eine freie Sicht und präzisere Einzelschüsse.", "set": {"zoom": 43.0, "aim_spread": 0.45}},
	"scope": {"label": "PISTOLENVISIER 2,5×", "price": 220, "slot": "sight", "note": "Vergrößerndes Visier für kontrollierte Schüsse auf Distanz.", "set": {"scope": 29.0, "scope_turn": 0.5, "aim_spread": 0.3}},
	"silencer": {"label": "PISTOLENSCHALLDÄMPFER", "price": 170, "slot": "muzzle", "note": "Leiser Schuss und weniger Mündungsfeuer; der Mündungspunkt folgt dem Aufsatz.", "set": {"quiet": true, "flash": 0.25, "sound": "ump_sil"}, "scale": {"kick": 0.85}},
	"akimbo": {"label": "AKIMBO", "price": 450, "slot": "style", "note": "Linke Maustaste: linke Pistole. Rechte Maustaste: rechte Pistole. Eigene Magazine und Schussfolgen, nur Hüftfeuer; mehr Streuung und längeres Nachladen.", "set": {"akimbo": true}, "scale": {"spread": 2.0, "kick": 1.15}}
}
## The laser module (LaserSight): clamped to the side of the handguard, it throws a dot where
## the weapon points, in the colour of the reticle workshop - aimed from the hip without
## the sights. hip_spread: how much of the scatter from the hip is left (current_spread).
const LASER_PART := {"label": "LASERMODUL", "price": 150, "slot": "laser", "note": "Links am Handschutz: Ein Laserpunkt zeigt, wohin die Waffe zielt – genau schießen, ohne über Kimme und Korn zu gehen. Weniger Streuung aus der Hüfte. Farbe aus der Visier-Werkstatt.", "set": {"laser": true, "hip_spread": 0.7}}
const REVOLVER_PARTS := {
	"reddot": PISTOL_PARTS.reddot, "scope": PISTOL_PARTS.scope, "akimbo": PISTOL_PARTS.akimbo
}
const ATTACHMENTS := {
	"pistol": PISTOL_PARTS, "usp": PISTOL_PARTS, "g18": PISTOL_PARTS, "deagle": PISTOL_PARTS, "revolver": REVOLVER_PARTS,
	"rifle": {
		"reddot": {"label": "ROTPUNKTVISIER", "price": 120, "slot": "sight", "note": "Rundes Rotpunktvisier: heller Leuchtpunkt im klaren Glas statt Kimme und Korn, genauer beim Zielen", "set": {"zoom": 40.0, "aim_spread": 0.55}},
		"scope": {"label": "ZIELFERNROHR 4×", "price": 260, "slot": "sight", "note": "Vierfache Vergrößerung für Schüsse quer über den Hof", "set": {"scope": 18.0, "scope_turn": 0.36, "aim_spread": 0.35}},
		"silencer": {"label": "SCHALLDÄMPFER", "price": 180, "slot": "muzzle", "note": "Leise, wenig Mündungsfeuer – die C.R.U. weicht nicht mehr aus", "set": {"sound": "badger", "flash": 0.35, "quiet": true}, "scale": {"kick": 0.8, "spread": 0.92, "damage": 0.95}},
		"laser": LASER_PART
	},
	"g36": {
		"reddot": {"label": "KOMPAKTES ROTPUNKTVISIER", "price": 120, "slot": "sight", "note": "Ab Werk auf dem Tragegriff: das eigene, kompakte Rotpunktvisier des G36 – heller Leuchtpunkt im kantigen Gehäuse, genauer beim Zielen. Abnehmbar, wenn das Zielfernrohr drauf soll", "set": {"zoom": 40.0, "aim_spread": 0.55}},
		"scope": {"label": "ZIELFERNROHR 4×", "price": 260, "slot": "sight", "note": "Vierfache Vergrößerung für Schüsse quer über den Hof", "set": {"scope": 18.0, "scope_turn": 0.36, "aim_spread": 0.35}},
		"silencer": {"label": "SCHALLDÄMPFER", "price": 180, "slot": "muzzle", "note": "Leise, wenig Mündungsfeuer – die C.R.U. weicht nicht mehr aus", "set": {"sound": "g36_sil", "flash": 0.35, "quiet": true}, "scale": {"kick": 0.8, "spread": 0.92, "damage": 0.95}},
		"laser": LASER_PART
	},
	"ump": {
		"reddot": {"label": "ROTPUNKTVISIER", "price": 120, "slot": "sight", "note": "Rundes Rotpunktvisier: heller Leuchtpunkt, freie Sicht aufs Ziel, genauer beim Zielen", "set": {"zoom": 40.0, "aim_spread": 0.55}},
		"scope": {"label": "ZIELFERNROHR 4×", "price": 260, "slot": "sight", "note": "Vierfache Vergrößerung für Schüsse quer über den Hof", "set": {"scope": 18.0, "scope_turn": 0.36, "aim_spread": 0.35}},
		"silencer": {"label": "SCHALLDÄMPFER", "price": 180, "slot": "muzzle", "note": "Leise, wenig Mündungsfeuer – die C.R.U. weicht nicht mehr aus", "set": {"sound": "ump_sil", "flash": 0.32, "quiet": true}, "scale": {"kick": 0.75, "spread": 0.9, "damage": 0.95}},
		"laser": LASER_PART
	},
	"ak": {
		"reddot": {"label": "ROTPUNKTVISIER", "price": 120, "slot": "sight", "note": "Rundes Rotpunktvisier: heller Leuchtpunkt, freie Sicht aufs Ziel, genauer beim Zielen", "set": {"zoom": 40.0, "aim_spread": 0.55}},
		"scope": {"label": "ZIELFERNROHR 4×", "price": 260, "slot": "sight", "note": "Vierfache Vergrößerung: macht die AK zum Gewehr für die Distanz", "set": {"scope": 18.0, "scope_turn": 0.36, "aim_spread": 0.35}},
		"silencer": {"label": "SCHALLDÄMPFER", "price": 200, "slot": "muzzle", "note": "Leise, wenig Mündungsfeuer – die C.R.U. weicht nicht mehr aus", "set": {"sound": "ak_sil", "flash": 0.35, "quiet": true}, "scale": {"kick": 0.8, "spread": 0.92, "damage": 0.95}},
		"laser": LASER_PART
	},
	"hornet": {
		"reddot": {"label": "ROTPUNKTVISIER", "price": 110, "slot": "sight", "note": "Kleines Leuchtpunktvisier auf dem Schlitten: genauer beim Zielen", "set": {"zoom": 46.0, "aim_spread": 0.6}},
		"silencer": {"label": "SCHALLDÄMPFER", "price": 150, "slot": "muzzle", "note": "Leise, wenig Mündungsfeuer – die C.R.U. weicht nicht mehr aus", "set": {"sound": "hornet_sil", "flash": 0.25, "quiet": true}, "scale": {"kick": 0.8, "spread": 0.92, "damage": 0.95}}
	},
	"wirbel": {
		"reddot": {"label": "ROTPUNKTVISIER", "price": 120, "slot": "sight", "note": "Rundes Rotpunktvisier auf der Schiene über der Trommel: heller Leuchtpunkt, genauer beim Zielen", "set": {"zoom": 40.0, "aim_spread": 0.55}},
		"scope": {"label": "ZIELFERNROHR 4×", "price": 260, "slot": "sight", "note": "Vierfache Vergrößerung für Schüsse quer über den Hof", "set": {"scope": 18.0, "scope_turn": 0.36, "aim_spread": 0.35}},
		"silencer": {"label": "SCHALLDÄMPFER", "price": 200, "slot": "muzzle", "note": "Leise, wenig Mündungsfeuer – nur die Trommel tickt noch", "set": {"sound": "wirbel_sil", "flash": 0.35, "quiet": true}, "scale": {"kick": 0.8, "spread": 0.92, "damage": 0.95}},
		"laser": LASER_PART
	},
	"falke": {
		"reddot": {"label": "ROTPUNKTVISIER", "price": 120, "slot": "sight", "note": "Rundes Rotpunktvisier auf der langen Schiene: heller Leuchtpunkt, genauer beim Zielen", "set": {"zoom": 40.0, "aim_spread": 0.55}},
		"scope": {"label": "ZIELFERNROHR 4×", "price": 260, "slot": "sight", "note": "Vierfache Vergrößerung: mit dem schweren Kaliber das Gewehr für die Distanz", "set": {"scope": 18.0, "scope_turn": 0.36, "aim_spread": 0.35}},
		"silencer": {"label": "SCHALLDÄMPFER", "price": 220, "slot": "muzzle", "note": "Leise, wenig Mündungsfeuer – die C.R.U. weicht nicht mehr aus", "set": {"sound": "falke_sil", "flash": 0.35, "quiet": true}, "scale": {"kick": 0.8, "spread": 0.92, "damage": 0.95}},
		"laser": LASER_PART
	},
	"kobalt": {
		"reddot": {"label": "ROTPUNKTVISIER", "price": 120, "slot": "sight", "note": "Rundes Rotpunktvisier auf der langen Schiene: heller Leuchtpunkt, genauer beim Zielen", "set": {"zoom": 40.0, "aim_spread": 0.55}},
		"scope": {"label": "ZIELFERNROHR 4×", "price": 260, "slot": "sight", "note": "Vierfache Vergrößerung: ruhig wie die Waffe selbst, auf die Distanz", "set": {"scope": 18.0, "scope_turn": 0.36, "aim_spread": 0.35}},
		"silencer": {"label": "SCHALLDÄMPFER", "price": 200, "slot": "muzzle", "note": "Leise, kaum Mündungsfeuer – nur das blaue Licht verrät dich noch", "set": {"sound": "g36_sil", "flash": 0.35, "quiet": true}, "scale": {"kick": 0.8, "spread": 0.92, "damage": 0.95}},
		"laser": LASER_PART
	},
	"mp7": {
		"reddot": {"label": "ROTPUNKTVISIER", "price": 120, "slot": "sight", "note": "Rundes Rotpunktvisier: Die MP7 hat weder Kimme noch Korn – damit zielst du genau", "set": {"zoom": 40.0, "aim_spread": 0.55}},
		"scope": {"label": "ZIELFERNROHR 4×", "price": 260, "slot": "sight", "note": "Vierfache Vergrößerung für Schüsse quer über den Hof", "set": {"scope": 18.0, "scope_turn": 0.36, "aim_spread": 0.35}},
		"silencer": {"label": "SCHALLDÄMPFER", "price": 180, "slot": "muzzle", "note": "Leise, wenig Mündungsfeuer – die C.R.U. weicht nicht mehr aus", "set": {"sound": "mp7_sil", "flash": 0.3, "quiet": true}, "scale": {"kick": 0.8, "spread": 0.92, "damage": 0.95}},
		"laser": LASER_PART
	},
	# The P90 keeps its own ring sight and takes no other; the laser fits it.
	"p90": {"laser": LASER_PART}
}
## What the shop sells besides weapons. group: its tab in the shop. max: how many fit in
## the pockets. The mask is bought level by level.
const GOODS := {
	"grenade": {"label": "SPLITTERGRANATE", "price": 60, "max": 4, "group": "use", "note": "Taste G. Reißt alles im Umkreis mit – auch dich."},
	"flashbang": {"label": "BLENDGRANATE", "price": 45, "max": 4, "group": "use", "note": "Taste T. Betäubt Infizierte für einige Sekunden."},
	"molotov": {"label": "MOLOTOWCOCKTAIL", "price": 70, "max": 3, "group": "use", "note": "Taste H. Zerplatzt beim Aufschlag: Der Boden brennt einige Sekunden, und wer hindurchläuft, brennt weiter."},
	"claymore": {"label": "CLAYMORE", "price": 90, "max": 4, "group": "use", "note": "Taste B. Zündet, sobald etwas davor läuft."},
	"revive": {"label": "ADRENALINSPRITZE", "price": 300, "max": 1, "group": "use", "note": "Rettet dich einmal, wenn dein Leben auf null fällt."},
	"heal": {"label": "HEILGRANATE", "price": 90, "max": 2, "group": "use", "note": "Taste J. Öffnet für einige Sekunden ein Heilfeld: Wer darin steht – du, Mitspieler, Begleiter –, wird geheilt. Infizierten nützt es nichts."},
	# What makes the field of the heal grenade raise the fallen (Survivor.heal_level).
	"heal_kit": {"label": "HEILFELD: WIEDERBELEBUNG", "prices": [350], "group": "gear", "note": "Das Feld der Heilgranate richtet auch auf, wer darin am Boden liegt – aus der Ferne, ohne [E]. Wer so aufsteht, ist einige Sekunden gestärkt."},
	"vest": {"label": "SCHUTZWESTE", "price": 150, "group": "gear", "note": "50 Rüstung. Rüstung fängt 60 % jedes Treffers ab."},
	"armor": {"label": "SCHWERE RÜSTUNG", "price": 300, "group": "gear", "note": "100 Rüstung."},
	"plates": {"label": "BALLISTISCHE WESTE", "prices": [160, 260, 400], "group": "gear", "note": "C.R.U.-Kugeln und -Granaten: 25 / 40 / 55 % weniger Schaden"},
	"sling": {"label": "WAFFENGURT", "prices": [250], "group": "gear", "note": "Schaltet den dritten Primärwaffenplatz frei. Zwei Primärwaffen kannst du schon ohne Gurt tragen. Einmaliger Kauf für diesen Einsatz, keine weiteren Stufen."},
	"mask": {"label": "GASMASKE", "prices": [150, 250, 400, 600], "group": "gear", "note": "Vier Stufen: Filter für 8, 20, 45 und 120 Sekunden im Giftgas."},
	# For the two who come along (Game.squad_levels); nothing the survivor carries.
	"squad_armor": {"label": "TEAM: SCHUTZPLATTEN", "prices": [180, 300, 450], "group": "team", "note": "Deine Begleiter halten mehr aus: +30 % Leben je Stufe."},
	"squad_ammo": {"label": "TEAM: SCHARFE MUNITION", "prices": [180, 300, 450], "group": "team", "note": "Deine Begleiter treffen härter: +20 % Schaden je Stufe."}
}
## Seconds of clean air a mask of each level holds.
const MASK_SECONDS := [0.0, 8.0, 20.0, 45.0, 120.0]
## Share of a hit that armour takes instead of the body.
const ARMOR_SHARE := 0.6
## Share of what the C.R.U. shoot and throw that ballistic plates of each level take away.
const PLATE_SHARES := [0.0, 0.25, 0.4, 0.55]
## Moments of the shotgun's pump stroke after a shot, in seconds: back, then forward again.
const PUMP_BACK := 0.26
const PUMP_DONE := 0.56
const PUMP_TRAVEL := 0.09
## A pistol's slide (WeaponView.GUNS[id].slide): seconds to run back after a shot and to
## come home again, and the moment of a reload (0..1) the hand lets a locked slide go.
const SLIDE_BACK := 0.012
const SLIDE_HOME := 0.03
const SLIDE_DROP := 0.86
## Moments of a reload, as a share of its duration, and the sound each one makes.
const RELOAD_CUES := [[0.07, "mag_out"], [0.56, "mag_in"], [0.84, "bolt"]]
## The steps of loading a drum (the launcher, an M32), with the times of its first-person animations in
## Combat Arms: [seconds, the moment its sound is heard, the sound]. "open" swings the front
## frame out and tips the empty cases out, "load" pushes one shell home and winds the drum
## on (the shell counts from its sound on), "close" shuts the frame again. The workbench
## and the abilities make all of it quicker, like any reload.
const DRUM := {"open": [2.1, 0.134, "m32_open"], "load": [1.0, 0.4, "m32_shell"], "close": [1.034, 0.067, "m32_close"]}
## Seconds after a shot until the drum has turned on to the next chamber.
const DRUM_TURN := 0.16
## A blast of shot: SHOT_CORE of its pellets fly in an inner ring that reaches SHOT_CORE_REACH
## of the cone, the rest in an outer ring up to its edge.
const SHOT_CORE := 0.4
const SHOT_CORE_REACH := 0.45
## Scripted checks fire dead centre. A bot night that is to judge weapons against each
## other lets them scatter as a player's shots do (--bot-scatter sets this).
static var scatter_in_checks := false
var current_weapon := "rifle"
var inventory: Dictionary = {"rifle": {"ammo": 30, "reserve": 180, "level": 0}, "pistol": {"ammo": 15, "reserve": 120, "level": 0}}
var weapon_models: Dictionary = {}
var game: Node3D
var camera: Camera3D
var weapon: Node3D
var flash: Node3D
## The dot of a fitted laser module (_update_laser), made when it is first needed.
var laser: LaserSight
var flash_light: OmniLight3D
var flash_mesh: MeshInstance3D
## The light of the weapon in the hands: the room's colour coming back, a rim in the dark,
## the flashlight's bounce (view_light.gd).
var view_light: ViewLight
var left_flash: Node3D
var left_flash_left := 0.0
var flashlight: SpotLight3D
var last_harm := ""
var health := 100.0
## Health comes back by itself: REGEN_DELAY seconds after the last hit, REGEN_RATE a
## second, up to REGEN_CAP - no further, so that the dressings, the medkits and the heal
## fields still matter. Not while down; a hit stops it at once. (Each player his own.)
const REGEN_DELAY := 6.0
const REGEN_RATE := 3.5
const REGEN_CAP := 60.0
## Seconds until it begins again (set by every hit), and whether it is at work now.
var regen_wait := 0.0
var regenerating := false
var ammo: int:
	get: return int(inventory[current_weapon].ammo)
	set(value): _set_loaded(current_weapon, value)
var reserve: int:
	get: return reserve_cap(current_weapon) if infinite_ammo() else int(inventory[current_weapon].reserve)
	set(value):
		if not infinite_ammo():
			inventory[current_weapon].reserve = value
var weapon_level: int:
	get: return int(inventory[current_weapon].level)
	set(value): inventory[current_weapon].level = value
var sensitivity := 0.0022
var crouch_toggle := false
var controlled := false
## A menu lies over a running co-op match: no input, but the world goes on.
var menu_open := false
## Co-op: out of the fight until the partner helps or the round ends.
var down := false
## How much of his pace the survivor has in deep water (HiveAreale): 1 elsewhere.
var wade := 1.0
## (v0.95) What the survivor carries in both hands (an overheated rod, a scanner, the key
## out of the pool - AreaPuzzle), shown before the camera; "swim" while he swims (Henry: no
## weapon in the water). Not empty: no weapon, no throw, no blow until it is set down.
var hands_busy := ""
## The thing in his hands, as it is seen in front of him (AreaPuzzle puts it there).
var hands_view: Node3D
## (v0.95, Henry) The surface of the water he swims in (the shark pool: HiveAreale.run_waters),
## INF on land. He swims there: up with [Space], down with [C], no weapon.
var swim_surface := INF
## The camera is under water: the picture turns green-blue and wavers (_underwater).
var under_water := false
var water_view: CanvasLayer
var water_left := 0.0
var items := {"grenade": 0, "flashbang": 0, "molotov": 0, "claymore": 0, "revive": 0, "heal": 0, "medpack": 0}
## 1 once the improvement of the heal grenade is bought: its field raises the fallen.
var heal_level := 0
## Seconds the survivor is still strengthened (a heal field has put him back on his feet):
## he takes less and his shots do more, see HealField.
var buff_left := 0.0
## Seconds his shots still do HealField.POWER_DAMAGE (a medic's field with that ability).
var power_left := 0.0
## What the class in force keeps count of (see Skills.CLASSES): seconds a kill still drives
## him, quick kills in a row and the seconds since the last, kills towards the next grenade,
## seconds he has been aiming, seconds until he throws an attacker back again, and whether
## he has got up by himself already in this mission.
var kill_left := 0.0
var quick_kills := 0
var quick_left := 0.0
var grenade_kills := 0
var aim_held := 0.0
var calm := false
var keep_off_wait := 0.0
var reserve_used := false
## The special weapon: rounds earned that do not make a whole one yet, seconds until kills
## charge it again, the weapon that was in hand before it, and whether its last shot may
## still be given back.
var special_part := 0.0
var special_echo := 0.0
var before_special := ""
var refund_due := false
## Seconds left in which nothing can hurt somebody who has just been helped up.
const REVIVE_WARD := 3.0
var ward_left := 0.0
var armor := 0.0
## Level of the ballistic plates, 0 to 3.
var plate_level := 0
var mask_level := 0
var filter_left := 0.0
## True while the survivor stands in gas, with or without a mask.
var in_gas := false
var throw_cooldown := 0.0
## A grenade held ready ("grenade" or "flashbang", "" for none), how long it has been
## held, the seconds left until it leaves the hand once the key is let go (-1: still
## held), and how far the weapon has dipped out of the way (0 to 1).
## A shell from the launcher: how fast it leaves, and how much it is lobbed upwards. Slow
## enough to be watched on its way, and it comes down in an arc instead of going straight.
## (Speed and lift times 0.74 and Throwable.SHELL_PULL times 0.74 squared keep the arc.)
const LAUNCH_SPEED := 18.5
const LAUNCH_LIFT := 1.92
## Seconds of flight the aiming arc shows.
const LAUNCH_SHOWN := 4.8
const THROW_SWING := 0.42
const THROW_RECOVER := 0.32
const THROW_VIEW = preload("res://scripts/throw_view.gd")
var throw_model: Node3D
var throw_recover := 0.0
const THROW_AIM_AFTER := 0.2
## The key that readies and throws each thing.
const THROW_KEYS := {"grenade": "throw_grenade", "flashbang": "throw_flash", "molotov": "throw_molotov", "heal": "throw_heal", "claymore": "place_claymore", "medpack": "place_medpack"}
## A blow with the weapon (key V): how far it reaches and how wide (the cosine of half its
## angle), what it does, how fast whoever is struck is thrown back and for how long he
## reels, and the seconds until the next blow.
const MELEE_REACH := 2.2
const MELEE_CONE := 0.4
const MELEE_DAMAGE := 60.0
const MELEE_PUSH := 3.5
const MELEE_DAZE := 0.8
const MELEE_GAP := 0.6
const MELEE_WEAPONS := {
	"bash": {"label": "WAFFENSTOSS", "price": 0, "damage": MELEE_DAMAGE, "reach": MELEE_REACH, "gap": MELEE_GAP, "push": MELEE_PUSH, "daze": MELEE_DAZE, "targets": 1},
	"knife": {"label": "KAMPFMESSER", "price": 180, "damage": 75.0, "reach": 2.0, "gap": 0.45, "push": 3.5, "daze": 0.6, "targets": 1},
	"bat": {"label": "BASEBALLSCHLÄGER", "price": 250, "damage": 85.0, "reach": 2.8, "gap": 0.8, "push": 7.5, "daze": 1.4, "targets": 2},
	"machete": {"label": "MACHETE", "price": 350, "damage": 105.0, "reach": 2.7, "gap": 0.8, "push": 5.5, "daze": 1.2, "targets": 3},
	"crowbar": {"label": "BRECHEISEN", "price": 400, "damage": 125.0, "reach": 2.5, "gap": 0.85, "push": 6.0, "daze": 1.2, "targets": 2},
	"axe": {"label": "BRECHAXT", "price": 650, "damage": 180.0, "reach": 2.4, "gap": 1.1, "push": 8.0, "daze": 1.7, "targets": 1},
	"hammer": {"label": "VORSCHLAGHAMMER", "price": 800, "damage": 230.0, "reach": 2.7, "gap": 1.15, "push": 10.0, "daze": 2.0, "targets": 1}
}
## How each blow moves, in seconds: the weapon is drawn back over `windup`, brought round in
## `strike` - quick, and quicker towards the end - so that it lands at windup + strike; it
## follows through for `follow` and is taken back in `recover`. weight: how hard it lands
## (its sound, the blood, the jolt and the moment it sticks in the blow); edged: it cuts;
## style: how it is swung (see _melee_keys). The bash lands the moment it is pressed.
const MELEE_MOTION := {
	"bash": {"windup": 0.0, "strike": 0.0, "follow": 0.08, "recover": 0.24, "weight": 0.3, "edged": false, "style": "bash"},
	"knife": {"windup": 0.05, "strike": 0.05, "follow": 0.07, "recover": 0.2, "weight": 0.18, "edged": true, "style": "stab"},
	"bat": {"windup": 0.14, "strike": 0.07, "follow": 0.13, "recover": 0.3, "weight": 0.55, "edged": false, "style": "swing"},
	"machete": {"windup": 0.13, "strike": 0.07, "follow": 0.13, "recover": 0.28, "weight": 0.45, "edged": true, "style": "swing"},
	"crowbar": {"windup": 0.16, "strike": 0.08, "follow": 0.13, "recover": 0.3, "weight": 0.6, "edged": false, "style": "swing"},
	"axe": {"windup": 0.27, "strike": 0.09, "follow": 0.15, "recover": 0.36, "weight": 0.8, "edged": true, "style": "overhead"},
	"hammer": {"windup": 0.38, "strike": 0.1, "follow": 0.17, "recover": 0.4, "weight": 1.0, "edged": false, "style": "overhead"}
}
const MELEE_VIEW = preload("res://scripts/melee_view.gd")
var melee_weapon := "bash"
var melee_owned: Array[String] = ["bash"]
var melee_model: Node3D
## The melee weapons in the hands, built once each and kept hidden on the camera.
var melee_models: Dictionary = {}
var melee_left := 0.0
var melee_pending := false
var melee_kind := "bash"
## Seconds since the blow began, and how long it still sticks where it landed.
var melee_time := 0.0
var melee_stop := 0.0
## A blast of shot throws a body back with its full force up to PUSH_NEAR metres and not
## at all beyond PUSH_FAR; slower than PUSH_LEAST it moves nobody.
const PUSH_NEAR := 3.0
const PUSH_FAR := 12.0
const PUSH_LEAST := 0.8
## A bullet that glances off (ricochet): how far it still flies, the share of its force it
## keeps each time, and how far off its true way a body may stand that it still finds (dot).
const BOUNCE_REACH := 18.0
const BOUNCE_FORCE := 0.7
const BOUNCE_CONE := 0.35
## The syringe every survivor carries (key Q): the health it gives back, the seconds until
## it is ready again, and how long the hands are busy with it.
const SYRINGE_HEAL := 30.0
const SYRINGE_WAIT := 8.0
const SYRINGE_TIME := 0.75
## Ducked (key C, held by default): how high the eyes and the body are then, how fast the
## survivor moves, and the share of a weapon's scatter and kick that is left.
const STAND_HEIGHT := 1.75
const CROUCH_HEIGHT := 1.2
const CROUCH_EYE := 1.12
const CROUCH_SPEED := 2.4
const CROUCH_STEADY := 0.7
const CROUCH_RECOIL := 0.5
## Share of each weapon's full reserve that comes back when a round is over.
const ROUND_AMMO := 0.5
## The stream of the flamethrower: how far it reaches and how narrow it is (the cosine of
## half its angle).
const FLAME_REACH := 10.0
const FLAME_CONE := 0.962
var throw_kind := ""
## The throwable was taken in hand with the group's key: the trigger throws it (taken with
## its own key it flies when that key is let go).
var throw_in_hand := false
var fire_was := false
## What each group's key comes back to: kind -> the weapon of it last in hand, and the
## throwable last taken.
var last_of := {}
var last_throw := "grenade"
var throw_held := 0.0
var throw_swing := -1.0
var throw_pose := 0.0
## The Leech that is hanging on to this survivor, if any.
var clung_by: Infected
var reload_left := 0.0
var reload_span := 0.0
var reload_cue := 0
var shot_cooldown := 0.0
## The trigger has not been let go since the last shot: a weapon that fires single shots
## waits for that.
var trigger_held := false
var dual_cooldowns := Vector2.ZERO
var dual_triggers: Array[bool] = [false, false]
var dual_kick := Vector2.ZERO
var melee_cooldown := 0.0
## The swing of a blow with the weapon, 1 when it starts to 0 when it is over.
var melee_pose := 0.0
## Seconds until the syringe is ready again, and seconds the hands are still busy with it.
var syringe_wait := 0.0
var syringe_left := 0.0
## One sling for this night unlocks the third primary slot.
var extra_slots := 0
## The best armour he has worn in this run: up to there a found vest mends it (GearFinds).
var armor_top := 0.0
## (v0.79) The backpack from a crate (Rewards): one more place for every kind of weapon.
var backpack := false
## (v0.79) What the crate's gas mask adds to the filter, as a share (Rewards.MASK_BONUS).
var mask_bonus := 0.0
var crouched := false
## A held input owns the stance until release; scripted poses can still set it directly.
var crouch_from_input := false
var body_shape: CollisionShape3D
var movement: RefCounted
## Seconds the flamethrower's stream keeps showing after its last tick, and the seconds
## until its next hit marker.
var flame_left := 0.0
var flame_mark := 0.0
var flame_stream: CPUParticles3D
var flame_light: OmniLight3D
var flame_voice: AudioStreamPlayer
## Co-op guest: what the flamethrower did since the last report to the host (enemy ->
## damage), and the seconds until the next report.
var burn_report: Dictionary = {}
var burn_wait := 0.0
## The wall a piercing bullet ended in (what the ray said; empty: it hit none).
var pierce_wall: Dictionary = {}
var recoil := 0.0
## Muzzle climb that still has to settle back down.
var climb := 0.0
## Shotgun: seconds since the last blast while the pump is being worked; negative when idle.
var pump_clock := -1.0
## Seconds since the slide of the weapon in hand was last sent back by a shot.
var slide_clock := 1.0
## Seconds since the last shot of the weapon in hand: the machine gun's belt moves on by one
## round in the first moments after it (WeaponView.pose_belt).
var belt_clock := 1.0
var pump_cued := false
## Sniper rifle: seconds since the shot while the bolt is still to be worked.
var bolt_clock := -1.0
## Rotary gun: 0 at rest, 1 when the barrels are up to speed. Other weapons stay at 1.
var spin := 1.0
var spin_voice: AudioStreamPlayer
## The WIRBEL's drum (rotor in WEAPONS): every shot kicks it on with a speed that, left to
## run down by itself (ROTOR_TAU), turns it exactly one step; in full fire the kicks add up
## to a steady turn (a step per shot), and when the trigger is let go it runs on a little
## and stops. rotor_turn: its angle; rotor_speed: radians a second. rotor_kick: 1 at a shot,
## running down - the bolt's way back and forth.
const ROTOR_TAU := 0.3
## Below this speed (radians a second) the drum's pawl catches it (see _rotor).
const ROTOR_CATCH := 1.0
var rotor_turn := 0.0
var rotor_speed := 0.0
var rotor_kick := 0.0
var trigger_pull := 0.0
## Shell-by-shell reload: the chamber was empty, so the reload ends with a pump stroke.
var chamber_empty := false
## The drum of the launcher while it is loaded: the step it is in ("" for none, see DRUM), the
## seconds since that step began and whether its sound was heard. drum_turn counts the
## chambers the drum has turned on (one per shot, one back per shell loaded): the loaded
## chambers are the `ammo` ones from that one on. drum_clock_shot: seconds since the last
## shot while the drum still has to turn (negative when it has).
var drum_phase := ""
var drum_clock := 0.0
var drum_cued := false
var drum_turn := 0
var drum_shot := -1.0
var loading_shells := false
var jolt := 0.0
var reload_pose := 0.0
var hurt_amount := 0.0
var acid_amount := 0.0
var breath_time := 0.0
var rest_mix := 0.0
var bob_time := 0.0
var step_time := 0.0
var flash_left := 0.0
var mist_exposure := 0.0
var mist_damage_left := 0.0
var trauma := 0.0
var shake_clock := 0.0
var aim_blend := 0.0
var sprint_blend := 0.0
var look_delta := Vector2.ZERO
var sway := Vector2.ZERO
var landing := 0.0
var airborne := false
var shake_noise := FastNoiseLite.new()

## (v0.90, Henry: a little weaker and less glaring - 34 before.)
const TORCH_ENERGY := 25.0
## How much of TORCH_ENERGY the flashlight gives now (less right before a wall).
var torch_near := 1.0

## The flashlight dims while a wall is right ahead (from 6 m down to an eighth at 0.4 m),
## smoothly, so that the spot on it never burns out white.
func _torch_near(delta: float) -> void:
	if flashlight == null or not flashlight.visible:
		return
	var from := flashlight.global_position
	var ahead := -flashlight.global_basis.z
	var ask := PhysicsRayQueryParameters3D.create(from, from + ahead * 6.0)
	ask.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ask)
	var want := 1.0
	if not hit.is_empty():
		var gap := from.distance_to(hit.position)
		want = clampf(remap(gap * gap, 0.16, 36.0, 0.1, 1.0), 0.1, 1.0)
	torch_near = lerpf(torch_near, want, minf(1.0, delta * 10.0))
	var share := _torch_map_share()
	torch_map = share if torch_map < 0.0 else lerpf(torch_map, share, minf(1.0, delta * 3.0))
	flashlight.light_energy = TORCH_ENERGY * torch_near * torch_map

## (v0.78, Henry: in mission 2 the torch was too bright - a little less in the Tokyo
## simulation hall, clearly less in the rest of the facility. Mission 1 and 3 keep it.)
const TORCH_TOKYO := 0.82
const TORCH_HIVE := 0.6
## The share of TORCH_ENERGY the map the viewer is in allows (eased in _torch_near).
var torch_map := -1.0

func _torch_map_share() -> float:
	if game == null:
		return 1.0
	var map = game.cabin
	if map is TokyoMap:
		return TORCH_TOKYO
	if not map is HiveMap:
		return 1.0
	var hall: TokyoHall = (map as HiveMap).tokyo
	if is_instance_valid(hall):
		var at := global_position
		if TokyoHall.plan_of(hall.origin).has_point(Vector2(at.x, at.z)) and at.y > hall.origin.y - 4.0 and at.y < hall.origin.y + TokyoHall.TK_CEILING:
			return TORCH_TOKYO
	return TORCH_HIVE

func toggle_flashlight() -> void:
	flashlight.visible = not flashlight.visible
	game.sounds.play_sound("click", -6.0, 1.5)

func _ready() -> void:
	collision_layer = 2
	# World, infected and railings.
	collision_mask = 1 | 4 | 16 | Mycelium.WALL
	floor_snap_length = 0.25
	shake_noise.frequency = 1.6
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.75
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = 0.88
	add_child(shape)
	body_shape = shape
	movement = preload("res://scripts/player_movement.gd").new(self)
	camera = Camera3D.new()
	camera.name = "Eyes"
	camera.position.y = 1.62
	camera.near = 0.05
	camera.far = 240
	camera.fov = BASE_FOV
	add_child(camera)
	_build_weapon()
	dress_arms()
	flashlight = SpotLight3D.new()
	flashlight.name = "Flashlight"
	flashlight.position = Vector3(0.12, -0.12, -0.1)
	# (v0.77, Henry: too weak - in the dark the ground stayed black a few metres ahead. It
	# was about a tenth as strong as a torch has to be, and fell off nearly with the distance
	# itself (attenuation 0.9); now it is much stronger and falls off far more slowly,
	# so that it still finds the street at 25-35 m, in a wider cone with a bright core and a
	# soft rim. Close to a wall it dims itself (_torch_near) so that it does not burn white.)
	# (v0.90, Henry: the beam was glaring. Now it is a little warmer, wider and falls off
	# from its middle to its rim more gently - no hard bright disc -, its shadows softer.)
	flashlight.light_color = Color("f4ead2")
	flashlight.light_energy = TORCH_ENERGY
	flashlight.spot_range = 40
	flashlight.spot_angle = 40
	flashlight.spot_attenuation = 0.5
	flashlight.spot_angle_attenuation = 1.9
	flashlight.shadow_enabled = true
	flashlight.shadow_bias = 0.06
	flashlight.shadow_blur = 2.4
	flashlight.light_volumetric_fog_energy = 0.3
	# The beam sits just beside the weapon, so it must not light the viewmodel itself.
	flashlight.light_cull_mask = 1
	camera.add_child(flashlight)
	# (Until v0.69 one cold fill lit the view everywhere, as bright in the dark yard as in a
	# lit hall: view_light.gd lights it by the place instead.)
	view_light = ViewLight.new()
	view_light.name = "ViewLight"
	view_light.player = self
	camera.add_child(view_light)

func _build_weapon() -> void:
	weapon_models["rifle"] = WeaponView.build_gun("rifle")
	weapon_models["mg"] = WeaponView.build_gun("mg")
	weapon_models["adler"] = WeaponView.build_gun("adler")
	weapon_models["mg2"] = WeaponView.build_gun("mg2")
	weapon_models["g36"] = WeaponView.build_gun("g36")
	weapon_models["p90"] = WeaponView.build_p90()
	weapon_models["badger"] = WeaponView.build_gun("badger")
	weapon_models["shotgun"] = WeaponView.build_shotgun()
	weapon_models["ump"] = WeaponView.build_gun("ump")
	weapon_models["ak"] = WeaponView.build_gun("ak")
	weapon_models["mp7"] = WeaponView.build_gun("mp7")
	weapon_models["hornet"] = WeaponView.build_gun("hornet")
	weapon_models["wirbel"] = WeaponView.build_gun("wirbel")
	weapon_models["falke"] = WeaponView.build_gun("falke")
	weapon_models["kobalt"] = WeaponView.build_gun("kobalt")
	for id in WeaponView.MODELS:
		weapon_models[id] = WeaponView.build_model(id)
	for id in weapon_models:
		var view: Node3D = weapon_models[id]
		camera.add_child(view)
		view.position = WeaponView.VIEWS[id].hip
		view.hide()
	weapon = weapon_models["rifle"]
	weapon.show()
	flash = Node3D.new()
	flash.name = "Flash"
	flash_light = OmniLight3D.new()
	flash_light.light_color = Color("ffd39b")
	flash_light.light_energy = 3.5
	flash_light.omni_range = 7
	flash_light.light_cull_mask = 1
	flash.add_child(flash_light)
	flash_mesh = WeaponView.build_flash()
	flash.add_child(flash_mesh)
	# The flash lights the weapon and the hands too (the light above lights only the world).
	flash.add_child(ViewLight.flash_light())
	flash.visible = false
	weapon.add_child(flash)
	flash.position = WeaponView.VIEWS["rifle"].muzzle
	left_flash = flash.duplicate() as Node3D
	left_flash.name = "LeftFlash"
	weapon.add_child(left_flash)
	left_flash.hide()

## The infected only chase survivors who are still on their feet.
func is_targetable() -> bool:
	return health > 0.0

## Hazards hurt the survivors of the machine they run on; a co-op partner checks their own.
func takes_local_damage() -> bool:
	return true

func magazine_size() -> int:
	return magazine_of(current_weapon)

## What the magazine of a weapon holds: more with the workbench's bigger magazine.
func magazine_of(id: String, preview: String = "") -> int:
	var size := int(round(int(WEAPONS[id].magazine) * (1.0 + rare(id, "mags") + (game.skills.value("special_rounds") if id == game.skills.special() else 0.0))))
	if upgrade(id, "mags") + int(preview == "mags") > 0:
		size = size * 3 / 2
	if is_akimbo(id):
		size *= 2
	return size

func is_akimbo(id: String = "") -> bool:
	var key := current_weapon if id == "" else id
	return str((inventory.get(key, {}).get("fitted", {}) as Dictionary).get("style", "")) == "akimbo"

## The sum stays compatible with normal ammunition and cache records; each hand owns
## its share, so an empty pistol cannot borrow rounds from the other one.
func dual_rounds(id: String = "") -> Array:
	var key := current_weapon if id == "" else id
	var record: Dictionary = inventory[key]
	var capacity := magazine_of(key) / 2
	var total := clampi(int(record.ammo), 0, capacity * 2)
	var hands: Array = record.get("dual_ammo", [])
	if hands.size() != 2 or int(hands[0]) + int(hands[1]) != total or int(hands[0]) > capacity or int(hands[1]) > capacity:
		hands = [mini(capacity, ceili(total * 0.5)), total / 2]
		record["dual_ammo"] = hands
	return hands

func _set_loaded(id: String, value: int) -> void:
	var record: Dictionary = inventory[id]
	if is_akimbo(id):
		var hands := dual_rounds(id)
		var target := clampi(value, 0, magazine_of(id))
		var change := target - int(hands[0]) - int(hands[1])
		for hand in range(2):
			var amount := mini(change, magazine_of(id) / 2 - int(hands[hand])) if change >= 0 else -mini(-change, int(hands[hand]))
			hands[hand] = int(hands[hand]) + amount
			change -= amount
		record["dual_ammo"] = hands
		record.ammo = target
	else:
		record.ammo = value
		record.erase("dual_ammo")

# ---------------------------------------------------------------- the workbench

## What a rare weapon has of its own, as a share (0 for a plain one): "damage", "reload",
## "steady", "mags" or "reserve". Rare weapons are found in the caches of the second
## mission (HiveCaches); the workbench's levels come on top.
func rare(id: String, line: String) -> float:
	var own := float((inventory[id].get("rare", {}) as Dictionary).get(line, 0.0)) if inventory.has(id) else 0.0
	# (v0.79) A skin from a crate gives a little of its own (WeaponSkins.SKINS boost).
	return own + (game.rewards.boost(id, line) if game != null and "rewards" in game and game.rewards != null else 0.0)

## The level a line of the workbench has on a weapon.
func upgrade(id: String, line: String) -> int:
	return int(inventory[id].get(UPGRADES[line].key, 0)) if inventory.has(id) else 0

## Whether a line of the workbench does anything for a weapon: nothing to steady on one
## that does not kick, no bigger magazine for two barrels.
static func upgrade_fits(id: String, line: String) -> bool:
	# (The special weapon is never reloaded and has no reserve.)
	if kind_of(id) == "special" and line in ["pouch", "drill"]:
		return false
	match line:
		"brace":
			return float(WEAPONS[id].kick) > 0.0
		"mags":
			# A drum has six chambers and no more.
			return int(WEAPONS[id].magazine) >= 4 and not WEAPONS[id].has("drum")
	return UPGRADES.has(line)

## Raises a line of the workbench on a weapon by one level. What is bigger is filled at
## once: the magazine, the pockets.
func raise(id: String, line: String) -> void:
	var record: Dictionary = inventory[id]
	var before := reserve_cap(id)
	record[UPGRADES[line].key] = upgrade(id, line) + 1
	record.erase("tuned")
	match line:
		"mags":
			record.ammo = magazine_of(id)
		"pouch":
			record.reserve = int(record.reserve) + reserve_cap(id) - before

## What a weapon does with each shot as it is now, the workbench counted in (for lists).
func damage_of(id: String, preview: String = "") -> float:
	var data: Dictionary = WEAPONS[id]
	var level := upgrade(id, "damage") + int(preview == "damage")
	if data.has("grenade"):
		return Throwable.SHELL_DAMAGE * (1.0 + UPGRADE_SHARE * level)
	if data.has("flame"):
		return float(data.damage) * (1.0 + UPGRADE_SHARE * level)
	return Ballistics.per_round(id, data_for(id, preview), level)

## Seconds a reload of a weapon takes: quicker with the sweeper's hands and the workbench.
func reload_of(id: String, preview: String = "") -> float:
	return float(WEAPONS[id].reload_time) * _quicker(id, preview)

## Share of its time a reload of a weapon still takes.
func _quicker(id: String, preview: String = "") -> float:
	var factor := 1.0 - minf(0.6, (game.skills.value("kill_reload") if kill_left > 0.0 else 0.0) + float(UPGRADES.drill.step) * (upgrade(id, "drill") + int(preview == "drill")) + rare(id, "reload") + (game.kit.value("reload") if game != null and "kit" in game else 0.0))
	return factor * (1.25 if str((inventory.get(id, {}).get("fitted", {}) as Dictionary).get("style", "")) == "akimbo" else 1.0)

## Seconds one step of loading the drum takes (see DRUM).
func drum_time(step: String) -> float:
	return float(DRUM[step][0]) * _quicker(current_weapon)

func filter_capacity() -> float:
	return MASK_SECONDS[mask_level] * (1.0 + mask_bonus + game.kit.value("mask")) + game.kit.value("filter")

## How many of a thing from GOODS fit into the pockets.
func pocket(id: String) -> int:
	return int(GOODS[id].get("max", 1)) + (int(game.skills.value("grenade_room")) if id == "grenade" else 0)

## Takes what was bought at the shop counter.
func take_item(id: String) -> void:
	match id:
		"vest":
			armor = maxf(armor, 50.0)
			armor_top = maxf(armor_top, 50.0)
		"armor":
			armor = 100.0
			armor_top = 100.0
		"plates":
			plate_level = mini(PLATE_SHARES.size() - 1, plate_level + 1)
		"mask":
			mask_level = mini(4, mask_level + 1)
			filter_left = filter_capacity()
		"sling":
			extra_slots = 1
		"heal_kit":
			heal_level = 1
		_:
			items[id] = int(items[id]) + 1

## Takes a grenade, a flashbang or a Molotov cocktail in the hand. It is thrown when the
## key is let go; while it is held, a line shows where it will fly.
func ready_throw(kind: String) -> void:
	# (Its own key takes it over from whatever the group's key had put in the hand.)
	if throw_in_hand and throw_swing < 0.0:
		put_away()
	if down or int(items[kind]) <= 0 or throw_cooldown > 0.0 or throw_recover > 0.0 or throw_kind != "":
		return
	throw_kind = kind
	throw_held = 0.0
	throw_swing = -1.0
	game.sounds.play_sound("equip", -6.0, 1.5)

## The points of a flight that starts at `at` with `speed`, up to the first thing it strikes
## or until `seconds` have passed. `pull` is the share of gravity, `damp` the drag of the air.
func _flight(at: Vector3, speed: Vector3, seconds: float, pull: float, damp: float, mask: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	var space := get_world_3d().direct_space_state
	var step := 0.05
	points.append(at)
	for i in range(int(seconds / step)):
		speed += Vector3.DOWN * 9.8 * pull * step
		speed *= 1.0 - damp * step
		var next := at + speed * step
		var query := PhysicsRayQueryParameters3D.create(at, next, mask)
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			points.append(hit.position)
			break
		points.append(next)
		at = next
	return points

## What a grenade thrown now would do: the points of its flight up to the first thing it
## strikes (or until its fuse runs out).
func throw_path(kind: String) -> PackedVector3Array:
	# A bottle bursts on the first body it strikes; a grenade flies past them.
	var mask := (1 | 4 | 16) if Throwable.KINDS[kind].get("breaks", false) or (kind == "grenade" and game.skills.has("sticky")) else (1 | 16)
	return _flight(_throw_origin(), -camera.global_basis.z * 14.0 + Vector3.UP * 3.2 + velocity * 0.5, float(Throwable.KINDS[kind].fuse), 1.0, 0.3, mask)

func _throw_origin() -> Vector3:
	var eye := camera.global_position
	var origin := camera.to_global(Vector3(0.12, -0.02, -0.78))
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, origin, 1 | 16))
	return (hit.position as Vector3) - (origin - eye).normalized() * 0.08 if not hit.is_empty() else origin

func _animate_throw(delta: float) -> void:
	throw_recover = maxf(0.0, throw_recover - delta)
	if throw_kind == "" and throw_recover <= 0.0:
		if is_instance_valid(throw_model):
			throw_model.hide()
		return
	if down:
		if is_instance_valid(throw_model):
			throw_model.hide()
		return
	if throw_kind != "" and (not is_instance_valid(throw_model) or str(throw_model.get_meta("kind", "")) != throw_kind):
		if is_instance_valid(throw_model):
			throw_model.queue_free()
		throw_model = THROW_VIEW.build(throw_kind)
		camera.add_child(throw_model)
	if not is_instance_valid(throw_model):
		return
	throw_model.visible = not menu_open
	(throw_model.get_node("Prop") as Node3D).visible = throw_kind != ""
	var ready := Vector3(0.19, -0.16, -0.6)
	var release := Vector3(0.12, -0.02, -0.78)
	if throw_kind == "":
		var recover := 1.0 - throw_recover / THROW_RECOVER
		throw_model.position = release.lerp(Vector3(0.28, -0.55, -0.4), smoothstep(0.0, 1.0, recover))
		throw_model.rotation = Vector3(-0.55, 0.05, -0.15).lerp(Vector3(0.4, 0.3, 0.2), recover)
	elif throw_swing >= 0.0 and throw_kind in ["claymore", "medpack"]:
		# A mine is not thrown: it is set down a step ahead, the hand going down with it.
		var lower := smoothstep(0.0, 1.0, clampf(1.0 - throw_swing / THROW_SWING, 0.0, 1.0))
		throw_model.position = ready.lerp(Vector3(0.1, -0.52, -0.72), lower)
		throw_model.rotation = Vector3(0.15, -0.2, 0.1).lerp(Vector3(0.65, -0.15, 0.05), lower)
	elif throw_swing >= 0.0:
		var swing := clampf(1.0 - throw_swing / THROW_SWING, 0.0, 1.0)
		# Drawn back beside the head, then forward and out: the hand turns only a little, so
		# that the forearm behind it stays low and out of the eye (turned hard, it swept across
		# the whole picture, its cut end towards the eye).
		var windup := Vector3(0.3, 0.06, -0.38)
		throw_model.position = ready.lerp(windup, smoothstep(0.0, 0.45, swing)).lerp(release, smoothstep(0.45, 1.0, swing))
		throw_model.rotation = Vector3(0.15, -0.2, 0.1).lerp(Vector3(0.35, -0.35, 0.15), smoothstep(0.0, 0.45, swing)).lerp(Vector3(-0.55, 0.05, -0.15), smoothstep(0.45, 1.0, swing))
	else:
		throw_model.position = ready + Vector3(0, sin(bob_time) * 0.004, 0)
		throw_model.rotation = Vector3(0.15, -0.2, 0.1)
	if throw_model.visible:
		weapon.hide()

## Where a shell fired from the launcher now would fly: a shallow arc, a little above the
## line of sight at first and then falling under it.
func launch_path() -> PackedVector3Array:
	return _flight(camera.global_position - camera.global_basis.z * 0.7 - camera.global_basis.y * 0.12, -camera.global_basis.z * LAUNCH_SPEED + Vector3.UP * LAUNCH_LIFT, LAUNCH_SHOWN, Throwable.SHELL_PULL, Throwable.SHELL_DAMP, 1 | 4 | 16)

func _hold_throw(delta: float) -> void:
	# (The trigger counts when it is pulled, not while it is still held from a shot.)
	var pulled := Input.is_action_pressed("fire") and not fire_was
	fire_was = Input.is_action_pressed("fire")
	if throw_kind == "":
		return
	if down:
		throw_kind = ""
		throw_in_hand = false
		return
	throw_held += delta
	# In the hand it goes with the trigger; taken with its own key, when that key is let go.
	var let_go: bool = (pulled and throw_cooldown <= 0.0) if throw_in_hand else not Input.is_action_pressed(str(THROW_KEYS[throw_kind]))
	if throw_swing < 0.0 and let_go:
		throw_swing = THROW_SWING
		game.net.send_throw()
	if throw_swing >= 0.0:
		throw_swing -= delta
		if throw_swing <= 0.0:
			var kind := throw_kind
			var from_hand := throw_in_hand
			throw_kind = ""
			throw_swing = -1.0
			throw_in_hand = false
			if kind == "claymore":
				place_claymore()
			elif kind == "medpack":
				place_medpack()
			else:
				throw(kind)
			if from_hand and game.hud != null:
				game.hud.loadout()

## Throws a grenade, a flashbang or a Molotov cocktail where the survivor looks.
func throw(kind: String) -> void:
	if down or int(items[kind]) <= 0 or throw_cooldown > 0.0:
		return
	items[kind] = int(items[kind]) - 1
	throw_cooldown = 0.7
	throw_recover = THROW_RECOVER
	var body := Throwable.new()
	body.game = game
	body.kind = kind
	body.level = (HealField.RAISES if heal_level > 0 else 0) | (HealField.WIDE if game.skills.has("heal_wide") else 0) | (HealField.POWER if game.skills.has("heal_power") else 0)
	body.sticky = kind == "grenade" and game.skills.has("sticky")
	game.ordnance.add_child(body)
	body.global_position = _throw_origin()
	body.linear_velocity = -camera.global_basis.z * 14.0 + Vector3.UP * 3.2 + velocity * 0.5
	body.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	game.sounds.play_sound("push_swing", -5.0, 1.4)

## A blow with the weapon: whoever stands right in front is hurt a little, thrown back a
## step and reels for a moment. In a co-op match the host works out what it does.
func melee() -> void:
	if down or melee_cooldown > 0.0 or throw_kind != "" or throw_recover > 0.0:
		return
	var blade: Dictionary = MELEE_WEAPONS[melee_weapon]
	var motion: Dictionary = MELEE_MOTION[melee_weapon]
	melee_cooldown = float(blade.gap)
	melee_kind = melee_weapon
	melee_time = 0.0
	melee_stop = 0.0
	melee_left = float(motion.windup) + float(motion.strike) + float(motion.follow) + float(motion.recover)
	melee_pending = true
	melee_pose = 1.0
	if is_instance_valid(melee_model):
		melee_model.hide()
	melee_model = null
	if melee_weapon != "bash":
		if not is_instance_valid(melee_models.get(melee_weapon)):
			var built: Node3D = MELEE_VIEW.build(melee_weapon)
			built.hide()
			camera.add_child(built)
			melee_models[melee_weapon] = built
		melee_model = melee_models[melee_weapon]
	shot_cooldown = maxf(shot_cooldown, 0.35)
	# A light weapon whips out at once; a heavy one is heard when it comes round.
	if float(motion.windup) < 0.1:
		game.sounds.play_sound("push_swing")
	# (2026-12-13, Henry: the blow used to sound like an infected's.) The effort in the voice
	# of whoever the player is, not every time.
	if randf() < PUSH_VOICE:
		var look: Dictionary = SoldierVisual.LOOKS.get(game.kit.who(), {})
		game.sounds.play_sound("push_female" if str(look.get("voice", "")).ends_with("female") else "push_male")
	_advance_melee(0.0)

const PUSH_VOICE := 0.75

## Seconds from the key to the moment the blow lands.
func melee_windup(id: String) -> float:
	var motion: Dictionary = MELEE_MOTION.get(id, MELEE_MOTION.bash)
	return float(motion.windup) + float(motion.strike)

func _advance_melee(delta: float) -> void:
	if down or menu_open:
		melee_left = 0.0
		melee_pending = false
	if melee_left <= 0.0:
		melee_pose = 0.0
		return
	var motion: Dictionary = MELEE_MOTION[melee_kind]
	var before := melee_time
	# While the blow sticks, time stands still for it; whatever is left of the step goes on.
	var stuck := minf(melee_stop, delta)
	melee_stop -= stuck
	melee_time += delta - stuck
	melee_pose = maxf(0.001, 1.0 - melee_time / melee_left)
	if melee_time >= melee_left:
		melee_pose = 0.0
		melee_left = 0.0
	var windup := float(motion.windup)
	if windup >= 0.1 and before < windup and melee_time >= windup:
		# Coming round: the rush of air of a heavy weapon.
		game.sounds.play_sound("swing_heavy" if float(motion.weight) >= 0.7 else "push_swing", -1.0, 0.95)
	if melee_pending and melee_time >= melee_windup(melee_kind):
		melee_pending = false
		_melee_strike(MELEE_WEAPONS[melee_kind])

func _melee_strike(blade: Dictionary) -> void:
	var motion: Dictionary = MELEE_MOTION[melee_kind]
	var weight := float(motion.weight)
	var origin := camera.global_position
	var ahead := Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	var space := get_world_3d().direct_space_state
	var struck := 0
	for node in get_tree().get_nodes_in_group("infected"):
		var enemy := node as Infected
		if enemy.dead or enemy.game != game:
			continue
		var to := enemy.global_position - global_position
		var flat := Vector3(to.x, 0, to.z)
		var gap := flat.length() - float(enemy.spec.radius)
		if gap > float(blade.reach) or absf(to.y) > 1.6:
			continue
		# Whoever is close enough to touch is struck wherever he stands in front.
		if gap > 0.5 and flat.normalized().dot(ahead) < MELEE_CONE:
			continue
		var chest := enemy.global_position + Vector3(0, float(enemy.spec.height) * 0.55, 0)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, chest, 1)).is_empty():
			continue
		struck += 1
		var push := flat.normalized() if flat.length() > 0.05 else ahead
		var damage: float = float(blade.damage) * game.skills.damage_factor(enemy)
		# How hard the blow was, for the blood if it kills (CombatEffects.death).
		enemy.set_meta("melee_blow", [weight, bool(motion.edged)])
		if game.net.joined:
			game.net.report_shove(enemy, push, damage)
			enemy.show_cue("hit", [1.0, 0.5])
		else:
			enemy.shove(push, float(blade.push), float(blade.daze), damage)
		enemy.remove_meta("melee_blow")
		game.fx.melee_hit(enemy, chest.lerp(origin, 0.15), push, weight, bool(motion.edged))
		if struck >= int(blade.targets):
			break
	# The gnomes of the Weed high, which only this machine sees.
	struck += WeedVisions.melee(game, global_position, ahead, float(blade.reach), float(blade.damage))
	struck += game.mycelium.struck(global_position, ahead, float(blade.reach), float(blade.damage))
	if struck > 0:
		game.sounds.play_sound("melee_blade" if bool(motion.edged) else ("melee_heavy" if weight >= 0.7 else ("push_hit" if melee_kind == "bash" else "melee")), 0.0, randf_range(0.94, 1.04))
		game.hud.hit_marker(false)
		trauma = minf(1.0, trauma + 0.16 + 0.34 * weight)
		# The weapon sticks in the blow for a moment.
		melee_stop = 0.03 + 0.07 * weight
	else:
		# Into a wall or a door: a knock and some dust.
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin - camera.global_basis.z * minf(float(blade.reach), 2.0), 1, [get_rid()]))
		if not wall.is_empty():
			game.sounds.play_at("thud", wall.position, -4.0 + weight * 4.0, 1.25 - weight * 0.3)
			game.fx.dust(wall.position, wall.normal)
			trauma = minf(1.0, trauma + 0.1 + 0.15 * weight)
			melee_stop = 0.03 + 0.04 * weight

## Where the weapon is at each moment of a blow, in the camera's space: at rest out of the
## picture, drawn back, where it lands, and followed through. Its +Y is the weapon's length,
## its -Z the edge.
func _melee_keys(style: String) -> Array:
	var aim := func(at: Vector3, along: Vector3, edge: Vector3) -> Transform3D:
		var y := along.normalized()
		var z := (-edge - y * y.dot(-edge)).normalized()
		return Transform3D(Basis(y.cross(z), y, z), at)
	match style:
		"stab":
			return [aim.call(Vector3(0.24, -0.4, -0.26), Vector3(0.1, 0.55, -0.83), Vector3(0, -1, -0.5)),
				aim.call(Vector3(0.18, -0.15, -0.2), Vector3(0.06, 0.3, -0.95), Vector3(0, -1, -0.3)),
				aim.call(Vector3(0.1, -0.12, -0.34), Vector3(-0.38, 0.3, -0.87), Vector3(-0.5, -0.8, 0)),
				aim.call(Vector3(0.1, -0.14, -0.32), Vector3(-0.32, 0.35, -0.88), Vector3(-0.5, -0.8, 0))]
		"overhead":
			return [aim.call(Vector3(0.27, -0.45, -0.3), Vector3(0.35, 0.85, 0.35), Vector3(-0.3, 0.35, -0.9)),
				aim.call(Vector3(0.18, -0.12, -0.26), Vector3(0.35, 0.85, 0.38), Vector3(-0.35, 0.4, -0.85)),
				aim.call(Vector3(0.07, -0.19, -0.3), Vector3(-0.35, -0.08, -0.93), Vector3(-0.55, -0.83, 0.1)),
				aim.call(Vector3(0.02, -0.3, -0.33), Vector3(-0.4, -0.6, -0.7), Vector3(-0.45, -0.7, 0.55))]
		_:
			return [aim.call(Vector3(0.28, -0.42, -0.3), Vector3(0.35, 0.85, 0.4), Vector3(-0.5, 0.3, -0.8)),
				aim.call(Vector3(0.2, -0.15, -0.28), Vector3(0.45, 0.75, 0.5), Vector3(-0.5, 0.3, -0.8)),
				aim.call(Vector3(0.06, -0.19, -0.36), Vector3(-0.8, 0.25, -0.55), Vector3(-0.6, -0.5, 0.2)),
				aim.call(Vector3(-0.05, -0.3, -0.34), Vector3(-0.85, -0.3, 0.1), Vector3(-0.2, -0.8, 0.5))]

## The weapon's place at `time` into a blow: drawn back with care, brought round faster and
## faster, followed through, taken back.
func _melee_view(time: float) -> Transform3D:
	var motion: Dictionary = MELEE_MOTION[melee_kind]
	var keys := _melee_keys(str(motion.style))
	var windup := float(motion.windup)
	var land := windup + float(motion.strike)
	var follow := land + float(motion.follow)
	var blend := func(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
		return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), k)), a.origin.lerp(b.origin, k))
	if time < windup:
		var k := time / windup
		return blend.call(keys[0], keys[1], k * k * (3.0 - 2.0 * k))
	if time < land:
		var k := (time - windup) / maxf(0.001, land - windup)
		return blend.call(keys[1], keys[2], k * k)
	if time < follow:
		var k := (time - land) / maxf(0.001, follow - land)
		return blend.call(keys[2], keys[3], 1.0 - (1.0 - k) * (1.0 - k))
	var k := clampf((time - follow) / maxf(0.001, float(motion.recover)), 0.0, 1.0)
	return blend.call(keys[3], keys[0], k * k * (3.0 - 2.0 * k))

## How far the weapon itself is thrust out in a bash: out at once, held, drawn back.
func _bash_reach(time: float) -> float:
	if time < 0.06:
		return sin(time / 0.06 * PI * 0.5)
	return clampf(1.0 - (time - 0.06 - 0.06) / 0.24, 0.0, 1.0)

## Sets a mine down a step ahead, pointing where the survivor faces.
func place_claymore() -> void:
	if down or int(items.claymore) <= 0 or throw_cooldown > 0.0 or not is_on_floor():
		return
	items.claymore = int(items.claymore) - 1
	throw_cooldown = 0.7
	# The weapon dips while the mine is set down.
	throw_pose = 1.0
	var mine := Claymore.new()
	mine.game = game
	mine.facing = Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	game.ordnance.add_child(mine)
	mine.global_position = global_position + mine.facing * 0.9
	game.sounds.play_sound("bolt", -2.0)


## What a thing in the pockets is called: from the shop's list, or (the medpack, which
## comes only from crates) from the crates' gear.
static func item_label(kind: String) -> String:
	if GOODS.has(kind):
		return str(GOODS[kind].label)
	return str(Rewards.GEAR.get(kind, {}).get("label", kind.to_upper()))

## (v0.79) Sets a medpack from a crate down a step ahead (MedpackField): it heals whoever
## stands at it, a little every few seconds, until its supply is used up.
func place_medpack() -> void:
	if down or int(items.get("medpack", 0)) <= 0 or throw_cooldown > 0.0 or not is_on_floor():
		return
	items.medpack = int(items.medpack) - 1
	throw_cooldown = 0.7
	throw_pose = 1.0
	var facing := Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	game.medpack_drop(global_position + facing * 0.9)
	game.sounds.play_sound("equip", -2.0, 0.8)

## Whether a weapon wears a skin from a crate (its numbers are not the plain ones then).
func _skinned(id: String) -> bool:
	return game != null and "rewards" in game and game.rewards != null and game.rewards.skin_for(id) != ""
func max_reserve() -> int:
	return reserve_cap(current_weapon)

## How much ammunition for a weapon fits into the pockets; an ability makes them deeper.
## None for a special weapon: it is charged.
func reserve_cap(id: String, preview: String = "") -> int:
	if kind_of(id) == "special":
		return 0
	return int(round(int(WEAPONS[id].reserve_max) * (1.0 + game.skills.value("reserve") + float(UPGRADES.pouch.step) * (upgrade(id, "pouch") + int(preview == "pouch")) + rare(id, "reserve"))))

## The weapon in hand as it shoots now: its values from the table, changed by whatever is
## fitted to it.
func gun() -> Dictionary:
	return data_for(current_weapon)

func data_for(id: String, preview: String = "") -> Dictionary:
	if not inventory.has(id):
		return WEAPONS[id]
	var record: Dictionary = inventory[id]
	var on: Dictionary = record.get("fitted", {})
	var steadied := upgrade(id, "brace") + int(preview == "brace")
	var heat := upgrade(id, "damage") + int(preview == "damage") if id == "nitro" else 0
	if heat < 2 and on.is_empty() and steadied == 0 and not record.has("rare") and not _skinned(id):
		return WEAPONS[id]
	if preview != "" or not record.has("tuned"):
		var data: Dictionary = (WEAPONS[id] as Dictionary).duplicate()
		if heat >= 2:
			data["burning"] = 4.0 if heat >= 3 else 2.5
		data["kick"] = float(data.kick) * (1.0 - float(UPGRADES.brace.step) * steadied) * (1.0 - rare(id, "steady"))
		# (What a rare weapon has of its own: see rare.)
		data["spread"] = float(data.spread) * (1.0 - rare(id, "steady"))
		data["damage"] = float(data.damage) * (1.0 + rare(id, "damage"))
		for slot in on:
			var part: Dictionary = ATTACHMENTS[id][on[slot]]
			var replaced: Dictionary = part.get("set", {})
			for key in replaced:
				data[key] = replaced[key]
			var scaled: Dictionary = part.get("scale", {})
			for key in scaled:
				data[key] = float(data[key]) * float(scaled[key])
		if preview != "":
			return data
		record["tuned"] = data
	return record.tuned

## The part in a slot ("sight", "muzzle") of the weapon in hand, or "".
func fitted(slot: String) -> String:
	return str((inventory[current_weapon].get("fitted", {}) as Dictionary).get(slot, ""))

func owns_part(id: String, part: String) -> bool:
	return inventory.has(id) and (inventory[id].get("mods", []) as Array).has(part)

## Puts a part on a weapon the survivor owns, in place of what sat in its slot; a part
## that is on already comes off again.
func fit(id: String, part: String) -> void:
	var record: Dictionary = inventory[id]
	var owned: Array = record.get("mods", [])
	if not owned.has(part):
		owned.append(part)
	record["mods"] = owned
	var on: Dictionary = record.get("fitted", {})
	var slot := str(ATTACHMENTS[id][part].slot)
	if str(on.get(slot, "")) == part:
		on.erase(slot)
	else:
		on[slot] = part
	record["fitted"] = on
	record.erase("tuned")
	if slot == "style":
		record.erase("dual_ammo")
	if int(record.ammo) > magazine_of(id):
		var excess := int(record.ammo) - magazine_of(id)
		record.ammo = magazine_of(id)
		record.reserve = mini(reserve_cap(id), int(record.reserve) + excess)
	if id == current_weapon:
		_show_parts()

## Shows what is fitted to the weapon in hand and puts the muzzle flash at its muzzle.
func _show_parts() -> void:
	var on: Array = (inventory[current_weapon].get("fitted", {}) as Dictionary).values()
	for node in weapon.find_children("Mod_*", "Node3D", true, false):
		if str(node.name).begins_with("Mod_"):
			(node as Node3D).visible = on.has(str(node.name).trim_prefix("Mod_"))
	var support := weapon.get_node_or_null("HandSupport") as Node3D
	if support != null:
		support.visible = not on.has("akimbo")
	# Iron sights that fold lie down when a sight is fitted.
	var irons := weapon.find_child("Sights", true, false) as Node3D
	if irons != null and WeaponView.GUNS.has(current_weapon) and WeaponView.GUNS[current_weapon].get("folding", false):
		irons.visible = fitted("sight") == ""
	var muzzle: Vector3 = WeaponView.VIEWS[current_weapon].muzzle
	if on.has("silencer"):
		muzzle.z -= WeaponView.SILENCER_LENGTH
	flash.position = muzzle
	# (v0.95) A weapon may have a flash of its own colour (the KOBALT's is blue).
	var tint: String = str(WEAPONS.get(current_weapon, {}).get("flash_color", "ffd39b"))
	flash_light.light_color = Color(tint)
	var star := flash_mesh.mesh.surface_get_material(0) as BaseMaterial3D if flash_mesh != null and flash_mesh.mesh != null else null
	if star != null:
		star.albedo_color = Color(0.9, 1.5, 2.6) if tint != "ffd39b" else Color(2.0, 1.6, 1.1)
	var twin := weapon.get_node_or_null("Mod_akimbo") as Node3D
	left_flash.reparent(twin if on.has("akimbo") and twin != null else weapon, false)
	left_flash.position = muzzle
	left_flash_left = 0.0
	left_flash.hide()

func weapon_label() -> String:
	return weapon_title(current_weapon)

## The name of a carried weapon as the interface shows it (a rare one with its star).
func weapon_title(id: String) -> String:
	return ("★ " if inventory.has(id) and inventory[id].has("rare") else "") + str(WEAPONS[id].label)

## "primary", "secondary" or "heavy": the kind a weapon is of.
static func kind_of(id: String) -> String:
	if not WEAPONS.has(id):
		return ""
	var group := str(WEAPONS[id].get("group", "weapons"))
	for kind in KINDS:
		if (KINDS[kind].groups as Array).has(group):
			return kind
	return "primary"

## The weapons of a kind the survivor carries, in the order of ORDER.
func carried(kind: String) -> Array:
	return ORDER.filter(func(id: String) -> bool: return inventory.has(id) and kind_of(id) == kind)

func carry_limit(kind: String) -> int:
	return (2 + clampi(extra_slots, 0, 1) if kind == "primary" else 1) + int(backpack) + (int(game.kit.value("heavy")) if kind == "heavy" else 0)

## True if another weapon can be carried beside what is carried already.
func room_for(id: String) -> bool:
	if id == "pistol" or inventory.has(id):
		return true
	var kind := kind_of(id)
	var count := carried(kind).filter(func(other: String) -> bool: return other != "pistol").size()
	return count < carry_limit(kind)

## The weapon that has to go to make room for another one of its kind: the one in hand
## if it is of that kind, otherwise the first of them. "" if there is room anyway.
func to_replace(id: String) -> String:
	if room_for(id):
		return ""
	var same := carried(kind_of(id)).filter(func(other: String) -> bool: return other != "pistol")
	return current_weapon if same.has(current_weapon) else str(same[0])

## Every weapon of the same kind that could make room for another one. The one to_replace() names comes first; empty if there is room anyway.
func replaceable(id: String) -> Array:
	var first := to_replace(id)
	if first == "":
		return []
	var out: Array = [first]
	for kind in KINDS:
		var same := carried(kind).filter(func(other: String) -> bool: return other != "pistol")
		if kind == kind_of(id):
			for other in same:
				if not out.has(other):
					out.append(other)
	return out

## The weapon to take in hand when `id` goes: one of its kind if there is one, otherwise
## the first that is carried. "" if it is the only one.
func other_weapon(id: String) -> String:
	for other in carried(kind_of(id)):
		if other != id:
			return str(other)
	for other in ORDER:
		if other != id and inventory.has(other):
			return str(other)
	return ""

## Lays a weapon down for good, with whatever was fitted to it. Not the one in hand.
func drop_weapon(id: String) -> void:
	if id != current_weapon and id != "pistol" and kind_of(id) != "special":
		inventory.erase(id)

# ---------------------------------------------------------------- the class and its weapon

## The special weapon he carries: that of his class, or "" (in the test room he may have
## taken others; then it is the one in hand).
func special_weapon() -> String:
	if kind_of(current_weapon) == "special":
		return current_weapon
	var own: String = game.skills.special()
	if inventory.has(own):
		return own
	var others := carried("special")
	return "" if others.is_empty() else str(others[0])

## Puts the special weapon of the class in force on his back, with `share` of a full load,
## and takes that of any other class away.
func issue_special(share: float = SPECIAL_START) -> void:
	var own: String = game.skills.special()
	if kind_of(current_weapon) == "special" and current_weapon != own:
		equip_weapon(other_weapon(current_weapon), true)
	for id: String in carried("special"):
		if id != own:
			inventory.erase(id)
	special_part = 0.0
	if own != "" and not inventory.has(own):
		inventory[own] = new_record(own)
		inventory[own].ammo = int(ceil(magazine_of(own) * share))

## How full the special weapon is, 0 to 1.
func special_share() -> float:
	var id := special_weapon()
	if id == "":
		return 0.0
	return clampf((int(inventory[id].ammo) + special_part) / float(magazine_of(id)), 0.0, 1.0)

## Loads the special weapon by a share of a full load.
func charge_special(share: float) -> void:
	var id := special_weapon()
	if id == "" or share <= 0.0:
		return
	var size := magazine_of(id)
	var had := int(inventory[id].ammo)
	if had >= size:
		return
	special_part += share * size
	var whole := int(special_part)
	special_part -= whole
	inventory[id].ammo = mini(size, had + whole)
	if int(inventory[id].ammo) >= size:
		special_part = 0.0
		if game.hud != null and controlled:
			game.hud.kill_feed("%s VOLL GELADEN  ·  %s" % [WEAPONS[id].label, game.keys_of("weapon_%d" % int(KINDS.special.key), 1)], 0, false)
			game.sounds.play_sound("equip", -4.0, 1.3)

## He has killed an enemy (on a co-op guest's machine the host says so): what his class
## makes of it. `what`: the enemy's kind; `sort`: Skills.kind_of.
func scored(what: String, sort: String, headshot: bool) -> void:
	var skills: Skills = game.skills
	if special_echo <= 0.0:
		charge_special(SPECIAL_BOSS_KILL if what in BOSSES else float(SPECIAL_KILL.get(sort, 0.0)))
	elif current_weapon == skills.special():
		var record: Dictionary = inventory[current_weapon]
		if current_weapon == "minigun":
			record.ammo = mini(magazine_of(current_weapon), int(record.ammo) + int(skills.value("special_feed")))
		elif refund_due and skills.has("special_refund"):
			refund_due = false
			record.ammo = mini(magazine_of(current_weapon), int(record.ammo) + 1)
	if skills.has("grenade_every"):
		grenade_kills += 1
		if grenade_kills >= int(skills.value("grenade_every")):
			grenade_kills = 0
			if int(items.grenade) < pocket("grenade"):
				take_item("grenade")
				game.hud.kill_feed("NACHSCHUB  ·  SPLITTERGRANATE", 0, false)
	if down:
		return
	kill_left = Skills.KILL_RUSH
	if sort == "special":
		_mend(skills.value("trophy"))
	if health < Skills.WIND_BELOW:
		_mend(skills.value("second_wind"))
	if skills.has("frenzy"):
		quick_kills = quick_kills + 1 if quick_left > 0.0 else 1
		quick_left = Skills.FRENZY_GAP
		if quick_kills >= int(skills.value("frenzy")) and kind_of(current_weapon) != "special":
			quick_kills = 0
			if ammo < magazine_size():
				ammo = magazine_size()
				reload_left = 0.0
				loading_shells = false
				game.hud.kill_feed("BLUTRAUSCH  ·  MAGAZIN VOLL", 0, false)
				game.sounds.play_sound("mag_in")

func _mend(amount: float) -> void:
	if amount > 0.0 and health > 0.0:
		health = minf(100.0, health + amount)

## Counts down what the class keeps count of.
func _run_class(delta: float) -> void:
	power_left = maxf(0.0, power_left - delta)
	kill_left = maxf(0.0, kill_left - delta)
	quick_left = maxf(0.0, quick_left - delta)
	keep_off_wait = maxf(0.0, keep_off_wait - delta)
	special_echo = maxf(0.0, special_echo - delta)
	# In the test room it loads by itself.
	if game.sandbox != null and game.sandbox.on and special_echo <= 0.0:
		for id: String in carried("special"):
			if id != special_weapon():
				inventory[id].ammo = magazine_of(id)
		charge_special(0.15 * delta)

## Whether somebody of the team lies on the ground (for the medic).
func _mate_down() -> bool:
	if game.net.active and is_instance_valid(game.net.remote) and game.net.remote.down:
		return true
	return game.team.any(func(mate: Teammate) -> bool: return is_instance_valid(mate) and mate.down)

## What his class takes off a blow that hurts him.
func _class_ward() -> float:
	var skills: Skills = game.skills
	var left := 1.0
	if skills.has("crowd_ward"):
		var near := 0
		for node in get_tree().get_nodes_in_group("infected"):
			var enemy := node as Infected
			if not enemy.dead and enemy.global_position.distance_to(global_position) < Skills.CROWD_REACH:
				near += 1
		if near >= Skills.CROWD_COUNT:
			left -= skills.value("crowd_ward")
	if skills.has("guardian_ward") and _mate_down():
		left -= skills.value("guardian_ward")
	return left

## Somebody has struck him: now and then the hunter throws whoever it was back.
func _keep_off(from: Vector3) -> void:
	if not game.skills.has("keep_off") or keep_off_wait > 0.0 or from == Vector3.INF:
		return
	var best: Infected = null
	var best_gap := 3.2
	for node in get_tree().get_nodes_in_group("infected"):
		var enemy := node as Infected
		var gap := enemy.global_position.distance_to(global_position)
		if not enemy.dead and gap < best_gap:
			best_gap = gap
			best = enemy
	if best == null:
		return
	keep_off_wait = game.skills.value("keep_off")
	var push := best.global_position - global_position
	push.y = 0.0
	push = push.normalized() if push.length() > 0.05 else -global_basis.z
	if game.net.joined:
		game.net.report_shove(best, push, 0.0)
	else:
		best.shove(push, 7.5, 1.2, 0.0)
	game.sounds.play_sound("melee_heavy", -3.0, 0.9)

## The issued M9 always has reserve ammunition. Any sidearm used while down does too.
func infinite_ammo() -> bool:
	return current_weapon == "pistol" or (down and kind_of(current_weapon) == "secondary")

## Ammunition comes back when a round is over: for every weapon carried, `share` of what
## its pockets hold.
func resupply(share: float) -> void:
	for id in inventory:
		if kind_of(id) == "special":
			continue
		var cap := reserve_cap(id)
		inventory[id].reserve = mini(cap, int(inventory[id].reserve) + int(ceil(cap * share)))

## The syringe: some health back at once, then it has to be made ready again. Nothing
## happens at full health.
func inject() -> bool:
	if down or health <= 0.0 or health >= 100.0 or syringe_wait > 0.0 or throw_kind != "":
		return false
	syringe_wait = SYRINGE_WAIT
	syringe_left = SYRINGE_TIME
	shot_cooldown = maxf(shot_cooldown, SYRINGE_TIME)
	health = minf(100.0, health + game.healing(SYRINGE_HEAL))
	hurt_amount = 0.0
	game.sounds.play_sound("syringe")
	game.hud.flash(Color(0.45, 1.0, 0.75), 0.1)
	return true

func set_crouch_mode(toggle_mode: bool) -> void:
	crouch_toggle = toggle_mode
	crouch_from_input = not toggle_mode and (crouched or Input.is_action_pressed("crouch"))

## Ducks or stands up again. Standing up needs room above; ducking needs ground below.
func set_crouched(low: bool) -> void:
	if low == crouched or (low and (down or not is_on_floor())):
		return
	if not low:
		var top := global_position + Vector3(0, CROUCH_HEIGHT, 0)
		var query := PhysicsRayQueryParameters3D.create(top, top + Vector3(0, STAND_HEIGHT - CROUCH_HEIGHT + 0.05, 0), 1)
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return
	crouched = low
	var capsule := body_shape.shape as CapsuleShape3D
	capsule.height = CROUCH_HEIGHT if low else STAND_HEIGHT
	body_shape.position.y = capsule.height * 0.5

## How high above the feet a shot at this survivor is aimed, and where he is looked for.
func chest_height() -> float:
	return 0.72 if crouched else 1.15

## (v0.88) Parts a weapon comes with, owned and fitted from the start: the G36 its own
## compact red dot (WeaponView.COMPACT_DOT).
const STOCK_PARTS := {"g36": ["reddot"]}

## The record of a weapon just come by: a full load, and its parts from the factory.
func new_record(id: String) -> Dictionary:
	var record := {"ammo": int(WEAPONS[id].magazine), "reserve": reserve_cap(id), "level": 0}
	var parts: Array = STOCK_PARTS.get(id, [])
	if not parts.is_empty():
		var on := {}
		for part: String in parts:
			on[str(ATTACHMENTS[id][part].slot)] = part
		record["mods"] = parts.duplicate()
		record["fitted"] = on
	return record

## Adds a bought weapon with a full load and takes it in hand.
func unlock(id: String) -> bool:
	if inventory.has(id) or not WEAPONS.has(id): return false
	inventory[id] = new_record(id)
	equip_weapon(id)
	return true

func equip_weapon(id: String, silent: bool = false) -> bool:
	if not inventory.has(id): return false
	if down and kind_of(id) != "secondary": return false
	if id == current_weapon: return true
	if kind_of(id) == "special" and kind_of(current_weapon) != "special":
		before_special = current_weapon
	# Cancelling a reload never transfers rounds; each weapon owns its ammo.
	reload_left = 0
	reload_pose = 0.0
	loading_shells = false
	drum_phase = ""
	drum_shot = -1.0
	pump_clock = -1.0
	bolt_clock = -1.0
	spin = 0.0
	rotor_speed = 0.0
	rotor_kick = 0.0
	flash_left = 0
	left_flash_left = 0
	dual_cooldowns = Vector2.ZERO
	dual_triggers = [false, false]
	dual_kick = Vector2.ZERO
	recoil = 0
	# A heavy weapon takes a moment longer to bring up.
	shot_cooldown = float(WEAPONS[id].get("draw", 0.25))
	weapon.hide()
	current_weapon = id
	last_of[kind_of(id)] = id
	throw_in_hand = false
	weapon = weapon_models[id]
	weapon.show()
	# The new weapon rises into view from below.
	weapon.position = (WeaponView.VIEWS[id].hip as Vector3) + Vector3(0.02, -0.2, 0.06)
	weapon.rotation = Vector3(0.6, 0.2, 0)
	flash.reparent(weapon, false)
	left_flash.reparent(weapon, false)
	_show_parts()
	throw_kind = ""
	if not silent:
		game.sounds.play_sound("equip")
		if game.hud != null:
			game.hud.loadout()
	return true

## Number keys 1 to 4, one for each group of what is carried: 1 the primary weapons, 2
## the heavy ones, 3 the sidearms, 4 what is thrown or laid. The key of the group that is
## in hand steps on to the next of it; the key of another group takes what was last in
## hand of that one. Whoever carries no sidearm has the throwables on 3 as well. An empty
## group says so and changes nothing.
func _select_slot(slot: int) -> void:
	if slot == THROW_GROUP_KEY:
		select_throwable()
		return
	if slot == int(KINDS.special.key):
		_toggle_special()
		return
	for kind in KINDS:
		if int(KINDS[kind].key) != slot:
			continue
		var owned := carried(kind)
		if owned.is_empty():
			if kind == "secondary":
				select_throwable()
			else:
				game.hud.announce("KEINE %s" % KINDS[kind].label, "Im Waffenshop im Hauptraum neben dem Flur · offen zwischen den Runden", 2.5)
			return
		var back := str(last_of.get(kind, ""))
		if throw_in_hand:
			# Out of the throwables: back to the weapon, without stepping on.
			put_away()
			if owned.has(current_weapon):
				return
		elif owned.has(current_weapon):
			back = str(owned[(owned.find(current_weapon) + 1) % owned.size()])
		equip_weapon(back if owned.has(back) else str(owned[0]))

## The key of the special weapon: takes it in hand, and pressed again the weapon that was
## there before. An empty one stays on his back.
func _toggle_special() -> void:
	var owned := carried("special")
	if owned.is_empty():
		return
	if throw_in_hand:
		put_away()
	if kind_of(current_weapon) == "special":
		var next: int = owned.find(current_weapon) + 1
		if next < owned.size():
			equip_weapon(str(owned[next]))
		else:
			_leave_special()
		return
	var id := special_weapon() if owned.size() == 1 else str(owned[0])
	if int(inventory[id].ammo) <= 0:
		game.hud.announce("%s LÄDT  ·  %d %%" % [WEAPONS[id].label, int(special_share() * 100.0)], "Abschüsse und Treffer gegen Bosse laden sie auf.", 2.0)
		game.sounds.play_sound("click")
		return
	equip_weapon(id)

## Back to the weapon that was in hand before the special one.
func _leave_special() -> void:
	var back := before_special if inventory.has(before_special) else other_weapon(current_weapon)
	if back == "" or kind_of(back) == "special":
		back = str(inventory.keys().filter(func(id: String) -> bool: return kind_of(id) != "special")[0])
	equip_weapon(back)

## The throwables the survivor has, in the order of their key.
func throwables() -> Array:
	return THROWABLES.filter(func(kind: String) -> bool: return int(items[kind]) > 0)

## Key 4: takes a throwable in hand - the one last taken, or the next one if one is in
## hand already. The trigger throws it; a weapon's key puts it away again.
func select_throwable() -> void:
	var have := throwables()
	if have.is_empty():
		game.hud.announce("NICHTS ZUM WERFEN", "Granaten und Minen: im Waffenshop unter VERBRAUCH", 2.0)
		return
	if down or throw_swing >= 0.0 or (throw_kind != "" and not throw_in_hand):
		return
	var pick := str(have[(have.find(throw_kind) + 1) % have.size()]) if throw_in_hand else (last_throw if have.has(last_throw) else str(have[0]))
	throw_kind = pick
	throw_in_hand = true
	last_throw = pick
	throw_held = 0.0
	throw_swing = -1.0
	game.sounds.play_sound("equip", -6.0, 1.5)
	if game.hud != null:
		game.hud.loadout()

## Puts a throwable that was taken in hand away again: the weapon is in hand as before.
func put_away() -> void:
	throw_kind = ""
	throw_in_hand = false
	if game.hud != null:
		game.hud.loadout()

## Mouse wheel: the next weapon the survivor owns (the special one has its key).
func _cycle(step: int) -> void:
	var owned: Array = ORDER.filter(func(id: String) -> bool: return inventory.has(id) and kind_of(id) != "special")
	if owned.size() > 1:
		equip_weapon(owned[posmod(owned.find(current_weapon) + step, owned.size())])

func _unhandled_input(event: InputEvent) -> void:
	if not controlled or menu_open:
		return
	if down:
		# Stay on the ground, but keep covering the partner with a sidearm.
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			rotate_y(-event.relative.x * sensitivity)
			camera.rotation.x = clampf(camera.rotation.x - event.relative.y * sensitivity, -0.6, 1.0)
		if event.is_action_pressed("reload"):
			start_reload()
		return
	if game.sandbox.on:
		if event.is_action_pressed("test_flight") and not event.is_echo():
			game.sandbox.toggle_flight()
			return
		if game.sandbox.flying and (event.is_action("jump") or event.is_action("crouch")):
			return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var factor := 1.0
		if Input.is_action_pressed("aim"):
			factor = float(gun().get("scope_turn", 0.2)) if gun().has("scope") else 0.6
		rotate_y(-event.relative.x * sensitivity * factor)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * sensitivity * factor, -1.35, 1.35)
		look_delta += event.relative
	if event.is_action_pressed("flashlight"):
		if not game.can_start_wave() and not event.is_echo():
			toggle_flashlight()
	if event.is_action_pressed("interact"):
		game.interact()
	if hands_busy != "":
		# (Hands full: walking, looking, the lamp, [E], ducking and jumping - nothing of the
		# weapon or of what is thrown. Swimming, [C] takes him down instead.)
		if swim_surface != INF:
			return
		if event.is_action_pressed("crouch") and not event.is_echo():
			crouch_from_input = not crouch_toggle
			set_crouched(not crouched if crouch_toggle else true)
		if event.is_action_released("crouch") and not crouch_toggle:
			set_crouched(false)
			crouch_from_input = crouched
		if event.is_action_pressed("jump") and not event.is_echo():
			movement.queue_jump()
		return
	if event.is_action_pressed("reload"):
		start_reload()
	for slot in range(1, int(KINDS.special.key) + 1):
		if event.is_action_pressed("weapon_%d" % slot):
			_select_slot(slot)
	if event.is_action_pressed("throw_grenade"):
		ready_throw("grenade")
	if event.is_action_pressed("throw_flash"):
		ready_throw("flashbang")
	if event.is_action_pressed("throw_molotov"):
		ready_throw("molotov")
	if event.is_action_pressed("throw_heal"):
		ready_throw("heal")
	if event.is_action_pressed("melee"):
		melee()
	if event.is_action_pressed("syringe"):
		inject()
	if event.is_action_pressed("ability") and not event.is_echo():
		game.kit.use_ability()
	if event.is_action_pressed("crouch") and not event.is_echo():
		crouch_from_input = not crouch_toggle
		set_crouched(not crouched if crouch_toggle else true)
	if event.is_action_released("crouch") and not crouch_toggle:
		set_crouched(false)
		# Keep trying if a low ceiling prevents standing up at the moment of release.
		crouch_from_input = crouched
	if event.is_action_pressed("jump") and not event.is_echo():
		movement.queue_jump()
	if event.is_action_pressed("place_claymore") and not event.is_echo():
		# (Taken in the hand while B is held, set down when it is let go - as with G, T, H, J.)
		ready_throw("claymore")
	if event.is_action_pressed("place_medpack") and not event.is_echo():
		ready_throw("medpack")
	if event.is_action_pressed("cycle_prev"):
		_cycle(-1)
	elif event.is_action_pressed("cycle_next"):
		_cycle(1)

func _physics_process(delta: float) -> void:
	buff_left = maxf(0.0, buff_left - delta)
	ward_left = maxf(0.0, ward_left - delta)
	_regenerate(delta)
	_run_class(delta)
	if view_light != null:
		var env := get_world_3d().environment
		var ambient := Color(env.ambient_light_color * env.ambient_light_energy, 1.0) if env != null else Color(0.08, 0.08, 0.09)
		view_light.update(delta, camera.global_position, flashlight, ambient)
	_torch_near(delta)
	shot_cooldown = maxf(0, shot_cooldown - delta)
	dual_cooldowns = Vector2(maxf(0.0, dual_cooldowns.x - delta), maxf(0.0, dual_cooldowns.y - delta))
	dual_kick = Vector2(maxf(0.0, dual_kick.x - delta * 9.0), maxf(0.0, dual_kick.y - delta * 9.0))
	throw_cooldown = maxf(0, throw_cooldown - delta)
	melee_cooldown = maxf(0, melee_cooldown - delta)
	_advance_melee(delta)
	syringe_wait = maxf(0.0, syringe_wait - delta)
	syringe_left = maxf(0.0, syringe_left - delta)
	flame_left = maxf(0.0, flame_left - delta)
	flame_mark = maxf(0.0, flame_mark - delta)
	_show_flame(flame_left > 0.0)
	if not burn_report.is_empty():
		burn_wait -= delta
		if burn_wait <= 0.0:
			burn_wait = 0.2
			for enemy in burn_report:
				if is_instance_valid(enemy):
					game.net.report_burn(enemy, float(burn_report[enemy]), game.skills.value("fire_tame") > 0.0)
			burn_report.clear()
	_hold_throw(delta)
	throw_pose = move_toward(throw_pose, 1.0 if throw_kind != "" else 0.0, delta * (9.0 if throw_kind != "" else 4.5))
	# The line of the throw, once the key has been held for a moment.
	if throw_kind != "" and not throw_kind in ["claymore", "medpack"] and throw_swing < 0.0 and throw_held > THROW_AIM_AFTER and controlled:
		game.fx.show_arc(throw_path(throw_kind).slice(3))
	elif controlled and not down and not menu_open and WEAPONS[current_weapon].has("grenade") and ammo > 0 and reload_left <= 0.0 and Input.is_action_pressed("aim"):
		# Aiming with the launcher shows the arc of its shell.
		# The first points lie right in front of the eye and would only be in the way.
		game.fx.show_arc(launch_path().slice(5))
	else:
		game.fx.hide_arc()
	flash_left = maxf(0, flash_left - delta)
	flash.visible = flash_left > 0
	WeaponView.glow_fade(delta)
	left_flash_left = maxf(0.0, left_flash_left - delta)
	left_flash.visible = left_flash_left > 0.0 and is_akimbo()
	hurt_amount = move_toward(hurt_amount, 0, delta * 1.5)
	acid_amount = move_toward(acid_amount, 0, delta * 1.2)
	recoil = move_toward(recoil, 0, delta * 9)
	jolt = move_toward(jolt, 0, delta * 7)
	landing = move_toward(landing, 0, delta * 5)
	_shake(delta)
	if not controlled:
		return
	# The muzzle comes back down after a heavy kick.
	if climb > 0.0:
		var back := minf(climb, delta * (0.12 + climb * 4.0))
		camera.rotation.x -= back
		climb -= back
	if pump_clock >= 0.0:
		pump_clock += delta
		if not pump_cued and pump_clock >= PUMP_BACK - 0.06:
			pump_cued = true
			game.sounds.play_sound("shotgun_pump")
			game.fx.spent_shell(camera.global_transform * Vector3(0.16, -0.1, -0.35), global_basis.x * 2.2 + Vector3.UP * 1.6 + velocity)
		if pump_clock >= PUMP_DONE:
			pump_clock = -1.0
	if bolt_clock >= 0.0:
		bolt_clock += delta
		if bolt_clock >= 0.4:
			bolt_clock = -1.0
			jolt = 1.0
			game.sounds.play_sound("bolt")
	if drum_shot >= 0.0:
		drum_shot += delta
		if drum_shot >= DRUM_TURN:
			# The spring turns the drum on to the next chamber.
			drum_shot = -1.0
			drum_turn += 1
			game.sounds.play_sound("m32_turn")
	if drum_phase != "":
		_work_drum(delta)
	elif reload_left > 0 and loading_shells:
		reload_left = maxf(0, reload_left - delta)
		if reload_left == 0:
			# One shell slides into the tube; carry on until it is full.
			ammo += 1
			reserve -= 1
			jolt = 1.0
			game.sounds.play_sound("shell_in")
			if ammo < magazine_size() and reserve > 0:
				# The workbench's drill makes every shell quicker.
				reload_left = reload_of(current_weapon)
			else:
				loading_shells = false
				if chamber_empty:
					pump_clock = PUMP_BACK - 0.1
					pump_cued = false
					shot_cooldown = 0.4
	elif reload_left > 0:
		reload_left = maxf(0, reload_left - delta)
		# Magazine out, magazine in, bolt: each step is heard and nudges the weapon.
		var done := reload_progress()
		var cues: Array = WEAPONS[current_weapon].get("cues", RELOAD_CUES)
		while reload_cue < cues.size() and done >= float(cues[reload_cue][0]):
			game.sounds.play_sound(cues[reload_cue][1])
			jolt = 1.0
			reload_cue += 1
		if reload_left == 0:
			var count := mini(magazine_size() - ammo, reserve)
			ammo += count
			reserve -= count
	var blocked := menu_open or down
	weapon.visible = hands_busy == ""
	if is_instance_valid(hands_view):
		hands_view.visible = hands_busy != ""
	var input := Vector2.ZERO if blocked else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := transform.basis * Vector3(input.x, 0, input.y)
	var aiming: bool = Input.is_action_pressed("aim") and reload_left <= 0 and not menu_open and not bool(gun().get("akimbo", false)) and not movement.active() and hands_busy == ""
	var sprint: bool = Input.is_action_pressed("sprint") and not aiming and input.y < -0.1
	if not blocked and not crouch_toggle and crouch_from_input:
		var held := Input.is_action_pressed("crouch")
		set_crouched(held and not sprint)
		if not held and not crouched:
			crouch_from_input = false
	# Whoever starts to run stands up for it (if there is room to).
	if sprint and crouched:
		set_crouched(false)
		sprint = not crouched
	camera.position.y = lerpf(camera.position.y, 0.42 if down else (CROUCH_EYE if crouched else 1.62), minf(1.0, delta * 6.0 if down else delta * 10.0))
	var speed := 6.6 if sprint else 4.3
	aim_held = aim_held + delta if aiming else 0.0
	if aiming and not game.skills.has("stalk"):
		speed = 2.6
	if crouched:
		speed = minf(speed, CROUCH_SPEED)
	if WEAPONS[current_weapon].has("spin"):
		# The rotary gun weighs as much as a small child (nothing to who has learnt to run with it).
		speed *= 1.0 if game.skills.has("special_ready") else 0.72
	if kill_left > 0.0:
		speed *= 1.0 + game.skills.value("kill_speed")
	if game.skills.has("guardian_speed") and _mate_down():
		speed *= 1.0 + game.skills.value("guardian_speed")
	# Deep water (HiveAreale.run_waters): every step a struggle as well.
	speed *= wade * game.kit.pace() * game.mycelium.hold(global_position)
	if clung_by != null:
		# With a Leech hanging on, every step is a struggle (lost in v0.68's new movement).
		speed *= 0.55
		trauma = maxf(trauma, 0.28)
	var traversing := false
	if game.sandbox.on and game.sandbox.flying and not down:
		game.sandbox.fly_step(delta,input,blocked)
	else:
		traversing = movement.step(delta, direction, speed, blocked)
	if traversing:
		aiming = false
	_update_mist(delta)
	_underwater(delta)
	if position.y < game.cabin.abyss():
		position = game.cabin.player_start
	_fire_inputs(delta, Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not menu_open and not traversing and not (sprint and input.length() > 0.1) and hands_busy == "")
	var moving := input.length() > 0.1 and is_on_floor() and not traversing
	if moving:
		bob_time += delta * (12.5 if sprint else 8.5)
		step_time -= delta
		if step_time <= 0:
			_footstep(2.0 if sprint else 0.0)
			step_time = 0.3 if sprint else 0.45
	_animate_weapon(delta, aiming, sprint and moving, moving)
	_update_laser()
	_animate_throw(delta)
	# Through the telescopic sight only the picture in the lens is left.
	var sights: Dictionary = gun()
	var scoped := smoothstep(0.7, 1.0, aim_blend) if sights.has("scope") else 0.0
	game.hud.scope(scoped)
	if scoped > 0.6:
		weapon.hide()
	var zoom := float(sights.get("scope", sights.get("zoom", 50.0))) if aiming else (BASE_FOV + 5.0 if sprint and moving else BASE_FOV)
	if movement.dash_left > 0.0:
		zoom = BASE_FOV + 9.0 * sin(PI * movement.dash_left / movement.DASH_TIME)
	camera.fov = lerpf(camera.fov, zoom, minf(1, delta * 11))

## The pointer gate is supplied by locomotion; both triggers share the same input path.
func _fire_inputs(delta: float, allowed: bool) -> void:
	var firing := Input.is_action_pressed("fire") and allowed
	# A weapon that fires single shots wants the trigger let go before the next one.
	if not Input.is_action_pressed("fire"):
		trigger_held = false
	_spin(delta, firing)
	if is_akimbo():
		for hand in range(2):
			var held := Input.is_action_pressed("fire" if hand == 0 else "aim")
			if not held:
				dual_triggers[hand] = false
			if held and allowed and trigger_free(hand):
				shoot(hand)
	elif firing and spin >= 1.0 and trigger_free():
		shoot()
	# An empty special weapon goes back on his shoulder by itself.
	if kind_of(current_weapon) == "special" and ammo <= 0 and shot_cooldown <= 0.0 and not down and not game.sandbox.on:
		_leave_special()

## False while a weapon that fires single shots waits for the trigger to be let go.
func trigger_free(hand: int = 1) -> bool:
	return not ((dual_triggers[hand] if is_akimbo() else trigger_held) and WEAPONS[current_weapon].get("semi", false))

## The rotary gun has to come up to speed before it fires; every other weapon is ready.
func _spin(delta: float, firing: bool) -> void:
	var data: Dictionary = WEAPONS[current_weapon]
	if not data.has("spin"):
		spin = 1.0
		if spin_voice != null and spin_voice.playing:
			spin_voice.stop()
		return
	spin = move_toward(spin, 1.0 if firing and ammo > 0 and reload_left <= 0 else 0.0, delta / float(data.spin))
	if firing and ammo > 0 and game.skills.has("special_ready"):
		spin = 1.0
	var barrels := weapon.find_child("Barrels", true, false) as Node3D
	if barrels != null:
		barrels.rotation.z -= spin * 34.0 * delta
	if spin_voice == null:
		spin_voice = AudioStreamPlayer.new()
		var whir := game.sounds.clips["minigun_spin"][0] as AudioStreamWAV
		whir.loop_mode = AudioStreamWAV.LOOP_FORWARD
		whir.loop_begin = 0
		whir.loop_end = int(whir.get_length() * whir.mix_rate)
		spin_voice.stream = whir
		add_child(spin_voice)
	if spin > 0.02 and not game.sounds.hush:
		if not spin_voice.playing:
			spin_voice.play()
		spin_voice.pitch_scale = 0.45 + spin * 0.75
		spin_voice.volume_db = -24.0 + spin * 12.0
	elif spin_voice.playing:
		spin_voice.stop()

## The WIRBEL's moving parts, each frame: the drum turns on as its shots kicked it and runs
## down; a new one comes in at rest. The bolt (the charging handle on the left) runs back
## with each shot and is pulled back by the hand at the end of a reload; the trigger
## follows the finger.
func _rotor(delta: float) -> void:
	var data: Dictionary = WEAPONS[current_weapon]
	var done := reload_progress() if reload_left > 0.0 and not loading_shells else 1.0
	if done < 1.0:
		rotor_speed = 0.0
		# The full drum goes in with its index mark at the top of its window.
		if done > 0.4:
			rotor_turn = 0.0
	var step := TAU / float(data.get("rotor", 1))
	if rotor_speed >= ROTOR_CATCH:
		rotor_turn += rotor_speed * delta
	elif rotor_speed > 0.0:
		# Slow enough for the pawl: it is drawn on into the next notch and stops there, with
		# a flute (and its rounds) square in the window, never half way between two.
		var notch := ceilf(rotor_turn / step - 0.001) * step
		rotor_turn = move_toward(rotor_turn, notch, maxf(rotor_speed, ROTOR_CATCH * 0.6) * delta)
		if is_equal_approx(rotor_turn, notch):
			rotor_speed = 0.0
	rotor_turn = fmod(rotor_turn, TAU)
	rotor_speed *= exp(-delta / ROTOR_TAU)
	rotor_kick = move_toward(rotor_kick, 0.0, delta / minf(0.08, float(data.interval)))
	var clip := weapon.get_node_or_null("Magazine") as Node3D
	if data.has("rotor") and clip != null and clip.get_child_count() > 0:
		var drum := clip.get_child(0) as Node3D
		if not drum.has_meta("rest"):
			drum.set_meta("rest", drum.basis)
		# Clockwise, as the shooter sees it.
		drum.basis = (drum.get_meta("rest") as Basis) * Basis(Vector3.BACK, -rotor_turn)
	var bolt := weapon.find_child("Bolt", true, false) as Node3D
	if bolt != null:
		if not bolt.has_meta("rest"):
			bolt.set_meta("rest", bolt.position)
		# Back hard, forward a little slower; at the end of a reload the hand pulls it back.
		var stroke := 1.0 - rotor_kick
		var shot := smoothstep(0.0, 0.25, stroke) * (1.0 - smoothstep(0.4, 1.0, stroke)) if rotor_kick > 0.0 else 0.0
		var pulled := smoothstep(0.8, 0.86, done) * (1.0 - smoothstep(0.88, 0.95, done))
		bolt.position = (bolt.get_meta("rest") as Vector3) + Vector3(0, 0, float(WeaponView.GUNS[current_weapon].bolt_travel)) * maxf(shot, pulled)
	var trigger := weapon.find_child("Trigger", true, false) as Node3D
	if trigger != null:
		trigger_pull = move_toward(trigger_pull, 1.0 if trigger_held and reload_left <= 0.0 else 0.0, delta * 14.0)
		trigger.rotation.x = deg_to_rad(-16.0) * trigger_pull

## Fires a 40 mm shell that goes off where it lands.
func _launch(data: Dictionary) -> void:
	var shell := Throwable.new()
	shell.game = game
	shell.kind = "grenade"
	shell.impact = true
	shell.shooter = self
	shell.boost = 1.0 + UPGRADE_SHARE * weapon_level
	game.ordnance.add_child(shell)
	shell.global_position = camera.global_position - camera.global_basis.z * 0.7 - camera.global_basis.y * 0.12
	shell.linear_velocity = -camera.global_basis.z * LAUNCH_SPEED + Vector3.UP * LAUNCH_LIFT
	game.fx.launch_smoke(shell.global_position, -camera.global_basis.z)
	var kick: float = float(data.kick)
	camera.rotation.x = minf(1.35, camera.rotation.x + kick)
	climb += kick * float(data.get("settle", 0.0))
	if game.net.active:
		game.net.send_shot(camera.global_position, camera.global_position - camera.global_basis.z * 30.0, str(data.sound))

## The flamethrower: a stream of fire as far as FLAME_REACH. Whatever stands in its cone
## and in sight is scorched, and keeps burning.
func _flame(data: Dictionary) -> void:
	flame_left = 0.16
	var origin := camera.global_position
	var ahead := -camera.global_basis.z
	var space := get_world_3d().direct_space_state
	var touched := false
	var wasted := false
	for node in get_tree().get_nodes_in_group("infected"):
		var enemy := node as Infected
		if enemy.dead:
			continue
		var chest := enemy.flame_point()
		var to := chest - origin
		var gap := to.length()
		# Up close the stream is as wide as whoever stands in front of the nozzle.
		if gap > FLAME_REACH or to.normalized().dot(ahead) < enemy.flame_cone(FLAME_CONE if gap > 2.5 else 0.7):
			continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, chest, 1)).is_empty():
			continue
		# (On a fire soldier the mark says that it does next to nothing.)
		if enemy.fire_share() < Infected.FIRE_PROOF:
			wasted = true
		else:
			touched = true
		var damage: float = damage_of(current_weapon) * _bonus(data, enemy, false)
		if game.net.joined:
			# The host works out what the fire does; a guest reports it a few times a second.
			burn_report[enemy] = float(burn_report.get(enemy, 0.0)) + damage
		else:
			game.counters.burnt(damage)
			game.scorch(enemy, damage, to.normalized(), null, 2.5, game.skills.value("fire_tame") > 0.0)
	game.mycelium.burn(origin, ahead, FLAME_REACH, damage_of(current_weapon))
	if (touched or wasted) and flame_mark <= 0.0:
		flame_mark = 0.3
		game.hud.hit_marker(false, not touched, not touched)
		if not touched:
			game.sounds.confirm_dull()
	if game.net.active:
		game.net.send_shot(origin, origin + ahead * FLAME_REACH, str(data.sound))

## The stream of the flamethrower, its glow and its roar: on while it fires.
func _show_flame(on: bool) -> void:
	if flame_stream == null:
		if not on:
			return
		flame_stream = game.fx.flame_stream()
		camera.add_child(flame_stream)
		flame_light = OmniLight3D.new()
		flame_light.light_color = Color(1.0, 0.55, 0.2)
		flame_light.omni_range = 9.0
		flame_light.position = Vector3(0, -0.1, -3.2)
		flame_light.light_cull_mask = 1
		camera.add_child(flame_light)
		flame_voice = AudioStreamPlayer.new()
		var roar := (game.sounds.clips["flamer"][0] as AudioStreamWAV).duplicate() as AudioStreamWAV
		roar.loop_mode = AudioStreamWAV.LOOP_FORWARD
		roar.loop_begin = 0
		roar.loop_end = int(roar.get_length() * roar.mix_rate)
		flame_voice.stream = roar
		flame_voice.bus = "Field"
		flame_voice.volume_db = float(FieldAudio.MIX["flamer"][0])
		add_child(flame_voice)
	if on:
		flame_stream.global_position = _visible_muzzle()
		flame_stream.global_basis = camera.global_basis
		flame_light.light_energy = 2.65 * FireLook.flicker(0.0) if FireLook.on() else 2.2 + randf() * 0.9
	flame_stream.emitting = on
	flame_light.visible = on
	if on and not flame_voice.playing and not game.sounds.hush:
		flame_voice.play()
	elif not on and flame_voice.playing:
		flame_voice.stop()

## What a hit of this weapon is worth against this enemy beyond its plain damage: what
## the abilities add and what the weapon itself is made for. A guest of a co-op match,
## whose hits the host works out, also reports here what his weapon and his abilities
## take off a soldier's armour.
func _bonus(data: Dictionary, enemy: Infected, headshot: bool) -> float:
	var factor: float = game.skills.damage_factor(enemy)
	if headshot:
		factor *= 1.0 + game.kit.value("headshot")
	if calm:
		factor *= 1.0 + game.skills.value("calm_shot")
	if buff_left > 0.0:
		factor *= HealField.BUFF_DAMAGE
	if power_left > 0.0:
		factor *= HealField.POWER_DAMAGE
	factor *= game.heal.aim_at(global_position)
	if Skills.kind_of(enemy) == "special":
		factor *= float(data.get("special", 1.0))
	if game.net.joined and enemy is CruSoldier:
		factor *= (enemy as CruSoldier).armour_gain(float(data.get("armour", 1.0)))
	return factor

## Where the pellets of a blast go: offsets across and up from the line of aim (tangents),
## `spread` being the edge of the cone. Not thrown at random, which left clumps and holes:
## two rings round the middle, the inner one tight, the outer one wide, every pellet a
## little off its place. The middle of the cone kills what is aimed at, its rim reaches
## whoever stands beside.
static func shot_pattern(pellets: int, spread: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var inner := int(round(pellets * SHOT_CORE))
	for ring: Array in [[inner, SHOT_CORE_REACH], [pellets - inner, 1.0]]:
		var count: int = ring[0]
		var turn := randf()
		for i in range(count):
			var angle := (turn + (i + randf_range(-0.35, 0.35)) / count) * TAU
			out.append(Vector2.from_angle(angle) * spread * float(ring[1]) * randf_range(0.55, 1.0))
	return out

## Whether shot goes on through a body: through the soft ones. A soldier's armour stops it,
## and so do the Crusher, the Stalker and the Prowler - too much of them, shell or no shell.
static func lets_shot_through(enemy: Infected) -> bool:
	return not enemy.spec.get("human", false) and not enemy.kind in ["crusher", "stalker", "prowler", "bear", "bio_beast"] and not enemy.hardened()

## Shot goes on through a soft body: each pellet carries a share of its force into the
## next body behind, and a smaller one into the one behind that (the weapon's `carry`).
## What it does there is added to that body's part of the blast. A shield turned this way
## stops it, and a body that lets nothing through is the last one it reaches. Returns
## where the pellet finally stops.
func _carry(data: Dictionary, direction: Vector3, first: Infected, struck: Dictionary, origin: Vector3, from: Vector3) -> Vector3:
	var through: Array[RID] = [get_rid()]
	through.append_array(first.hit_rids())
	var stop := from
	for share: float in data.carry:
		var query := PhysicsRayQueryParameters3D.create(from, from + direction * 40.0, 1 | 4 | 8, through)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return from + direction * 40.0
		stop = hit.position
		var target: Object = hit.collider
		var head_zone: bool = target.has_meta("infected")
		if head_zone:
			target = target.get_meta("infected")
		if not target is Infected:
			return stop
		var enemy := target as Infected
		if enemy.blocks(direction):
			return stop
		var headshot := enemy.head_struck(head_zone, stop)
		var damage: float = Ballistics.at_distance(current_weapon, data, weapon_level, origin.distance_to(stop)) * share
		if headshot:
			damage *= maxf(1.0, float(data.head_multiplier) * float(enemy.spec.head_factor))
		damage *= enemy.hide_share(stop) * _bonus(data, enemy, headshot)
		var entry: Dictionary = struck.get(enemy, {"damage": 0.0, "headshot": false, "direction": direction, "through": false, "pellets": 0, "near": origin.distance_to(stop)})
		entry.damage += damage
		entry.pellets += share
		entry.headshot = entry.headshot or headshot
		struck[enemy] = entry
		if not lets_shot_through(enemy):
			return stop
		through.append_array(enemy.hit_rids())
	return stop

## A heavy bullet goes on through the body it hit: whoever stands behind is struck too,
## a little less hard each time. Returns where the bullet finally stops.
func _pierce(data: Dictionary, passes: int, direction: Vector3, first: Infected, struck: Dictionary, from: Vector3) -> Vector3:
	pierce_wall = {}
	var through: Array[RID] = [get_rid()]
	through.append_array(first.hit_rids())
	var force := 0.75
	var stop := from
	for i in range(passes):
		var query := PhysicsRayQueryParameters3D.create(from, from + direction * 60.0, 1 | 4 | 8, through)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return from + direction * 60.0
		stop = hit.position
		var target: Object = hit.collider
		var head_zone: bool = target.has_meta("infected")
		if head_zone:
			target = target.get_meta("infected")
		if not target is Infected:
			game.fx.dust(stop, hit.normal)
			if not target is CharacterBody3D:
				pierce_wall = hit
			return stop
		var enemy := target as Infected
		var headshot := enemy.head_struck(head_zone, stop)
		var damage := Ballistics.at_distance(current_weapon, data, weapon_level, camera.global_position.distance_to(stop)) * force
		if headshot:
			damage *= maxf(1.0, float(data.head_multiplier) * float(enemy.spec.head_factor))
		damage *= enemy.hide_share(stop) * _bonus(data, enemy, headshot)
		var entry: Dictionary = struck.get(enemy, {"damage": 0.0, "headshot": false, "direction": direction})
		entry.damage += damage
		entry.headshot = entry.headshot or headshot
		struck[enemy] = entry
		game.fx.blood(stop, direction, true)
		through.append_array(enemy.hit_rids())
		force *= 0.75
	return stop

## A burning bullet glances off what stopped it and flies on: towards the nearest body that
## stands roughly that way and in sight, else simply where the wall sends it. Every body is
## struck once by a shot. `hit`: the ray that ended at the wall or the shield.
func _ricochet(data: Dictionary, hit: Dictionary, direction: Vector3, struck: Dictionary) -> void:
	var skip: Array[RID] = [get_rid()]
	for enemy: Infected in struck:
		skip.append_array(enemy.hit_rids())
	var travelled := camera.global_position.distance_to(hit.position)
	var force := BOUNCE_FORCE
	var way := direction
	for i in range(int(data.ricochet)):
		# (Not back into the shield it has just rung off.)
		var stopper: Object = hit.collider
		if stopper.has_meta("infected"):
			stopper = stopper.get_meta("infected")
		if stopper is Infected:
			skip.append_array((stopper as Infected).hit_rids())
		var normal: Vector3 = hit.normal
		if normal.length() < 0.5:
			return
		var from: Vector3 = hit.position + normal * 0.06
		way = _bounce_way(from, way.bounce(normal).normalized(), normal, skip)
		game.sounds.play_at("bolt", from, -2.0, randf_range(1.2, 1.5))
		hit = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * BOUNCE_REACH, 1 | 4 | 8, skip))
		var stop: Vector3 = from + way * BOUNCE_REACH if hit.is_empty() else hit.position
		travelled += from.distance_to(stop)
		if data.has("burning"):
			game.fx.fire_trail(from, stop)
			game.net.send_fire_trail(from, stop)
		else:
			game.fx.tracer(from, stop)
		if hit.is_empty():
			return
		if data.has("burning"):
			game.fx.fire_hit(stop, hit.normal)
		var target: Object = hit.collider
		var head_zone: bool = target.has_meta("infected")
		if head_zone:
			target = target.get_meta("infected")
		if target is Infected and not (target as Infected).blocks(way):
			var enemy := target as Infected
			var headshot := enemy.head_struck(head_zone, stop)
			var damage := Ballistics.at_distance(current_weapon, data, weapon_level, travelled) * force
			if headshot:
				damage *= maxf(1.0, float(data.head_multiplier) * float(enemy.spec.head_factor))
			struck[enemy] = {"damage": damage * enemy.hide_share(stop) * _bonus(data, enemy, headshot), "headshot": headshot, "direction": way, "through": false}
			game.fx.blood(stop, way, true)
			return
		if not target is CharacterBody3D:
			game.holes.add(stop, hit.normal)
		force *= BOUNCE_FORCE

## Where a bullet flies that has glanced off at `from` and would go `way`: to the body
## closest to that way, if there is one in reach and in sight.
func _bounce_way(from: Vector3, way: Vector3, normal: Vector3, skip: Array[RID]) -> Vector3:
	var best := way
	var rating := -INF
	for node in get_tree().get_nodes_in_group("infected"):
		var enemy := node as Infected
		if enemy == null or enemy.dead or enemy.game != game or enemy.kind == "stalker" or skip.has(enemy.get_rid()):
			continue
		var chest := enemy.global_position + Vector3(0, float(enemy.spec.height) * 0.6, 0)
		var gap := from.distance_to(chest)
		if gap < 0.1 or gap > BOUNCE_REACH - 1.0:
			continue
		var to := (chest - from) / gap
		var fit := to.dot(way)
		if fit < BOUNCE_CONE or to.dot(normal) < 0.05 or fit - gap * 0.03 <= rating:
			continue
		if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, chest, 1)).is_empty():
			continue
		rating = fit - gap * 0.03
		best = to
	return best

## Floorboards inside the house, wet grass in the yard.
func _footstep(volume: float) -> void:
	game.sounds.play_sound("step_wood" if game.cabin.is_indoors(position) else "step_grass", volume)

func _shake(delta: float) -> void:
	trauma = maxf(0, trauma - delta * 1.7)
	shake_clock += delta * 28.0
	var power := trauma * trauma
	camera.h_offset = shake_noise.get_noise_1d(shake_clock) * power * 0.06
	camera.v_offset = shake_noise.get_noise_1d(shake_clock + 50.0) * power * 0.06
	camera.rotation.z = shake_noise.get_noise_1d(shake_clock + 100.0) * power * 0.05

func _animate_weapon(delta: float, aiming: bool, sprinting: bool, moving: bool) -> void:
	var view: Dictionary = WeaponView.VIEWS[current_weapon]
	aim_blend = move_toward(aim_blend, 1.0 if aiming else 0.0, delta * 7.5)
	sprint_blend = move_toward(sprint_blend, 1.0 if sprinting else 0.0, delta * 6.0)
	var aimed := smoothstep(0.0, 1.0, aim_blend)
	var loose := 1.0 - aimed * 0.85
	# A sight that was fitted has its own place for the eye.
	var sight := fitted("sight")
	var aim_at: Vector3 = WeaponView.sight_aim(current_weapon, sight) if sight != "" else view.aim
	var target: Vector3 = (view.hip as Vector3).lerp(aim_at, aimed)
	var angles: Vector3 = (view.hip_angles as Vector3) * (PI / 180.0) * (1.0 - aimed)
	if not inventory[current_weapon].get("fitted", {}).has("sight"):
		angles += (view.get("aim_angles", Vector3.ZERO) as Vector3) * (PI / 180.0) * aimed
	# A slight rise through the wrist while idle. Keep sights and action poses stable.
	breath_time = fmod(breath_time + delta * 1.68, TAU)
	rest_mix = lerpf(rest_mix, 1.0 if not moving and not sprinting and reload_left <= 0.0 and is_on_floor() else 0.0, 1.0 - exp(-delta * 6.0))
	var rest := rest_mix * (1.0 - aimed)
	target += Vector3(0.0016 * sin(breath_time - 0.7), 0.0026 * sin(breath_time), 0.0014 * cos(breath_time)) * rest
	angles.z += 0.004 * sin(breath_time + 0.6) * rest
	target += Vector3(0.012, -0.04, 0.035) * sprint_blend
	angles += Vector3(-0.22, 0.45, -0.14) * sprint_blend
	if moving:
		var stride := 1.7 if sprinting else 1.0
		target += Vector3(sin(bob_time) * 0.0065, -absf(cos(bob_time)) * 0.0065 + 0.003, 0) * loose * stride
		angles.z += sin(bob_time) * 0.012 * loose * stride
	target.y += sin(Time.get_ticks_msec() * 0.0017) * 0.0013 * loose
	# The weapon lags slightly behind the view when turning.
	sway = sway.lerp((look_delta * 0.0003).limit_length(0.03), minf(1, delta * 9))
	look_delta = Vector2.ZERO
	target += Vector3(-sway.x, sway.y, 0) * loose
	angles += Vector3(sway.y * 1.4, -sway.x * 1.8, -sway.x * 1.4) * loose
	var hand_kick := dual_kick.y if is_akimbo() else recoil
	target += Vector3(0, -velocity.y * 0.0035 - landing * 0.018, hand_kick * (0.018 if aiming else 0.03))
	angles.x += hand_kick * (0.018 if aiming else 0.045)
	var twin := weapon.get_node_or_null("Mod_akimbo") as Node3D
	if twin != null and is_akimbo():
		twin.position = Vector3(-0.28, 0, (dual_kick.x - dual_kick.y) * 0.03)
		twin.rotation.x = (dual_kick.x - dual_kick.y) * 0.045
	if drum_phase != "":
		# Turned over while the drum is open, and back again as it is closed.
		reload_pose = 1.0 - smoothstep(0.25, 0.95, drum_done()) if drum_phase == "close" else move_toward(reload_pose, 1.0, delta * 3.2)
	elif loading_shells:
		# Held low and tilted while the shells go in, one nudge per shell.
		reload_pose = move_toward(reload_pose, 1.0, delta * 5.0)
	elif reload_left > 0:
		reload_pose = sin(reload_progress() * PI)
	else:
		reload_pose = move_toward(reload_pose, 0.0, delta * 5.0)
	if reload_pose > 0.0:
		var low := Vector3(0.02, -0.075, 0.02) if loading_shells or WEAPONS[current_weapon].has("shells") else Vector3(0.025, -0.12, 0.03)
		var turn := Vector3(0.3, 0.2, -0.75) if loading_shells or WEAPONS[current_weapon].has("shells") else Vector3(0.55, 0.25, -0.6)
		if kind_of(current_weapon) == "secondary" and not is_akimbo():
			low = Vector3(-0.035, 0.045, -0.035)
			turn = Vector3(0.26, 0.32, -0.48)
		var lift: Vector3 = view.get("reload_low", low)
		var roll: Vector3 = view.get("reload_turn", turn)
		if drum_phase != "" and view.has("load_low"):
			# A drum is tipped muzzle down to let the cases out, then raised to be filled.
			var filling := smoothstep(0.5, 0.95, drum_done()) if drum_phase == "open" else 1.0
			lift = lift.lerp(view.load_low, filling)
			roll = roll.lerp(view.load_turn, filling)
		# Bring the receiver into view, away from the near plane.
		if current_weapon in RIFLES or current_weapon in ["ump", "mg", "mg2", "adler"]:
			lift += Vector3(-0.012, 0.025, -0.055)
		target += lift * reload_pose
		angles += roll * reload_pose
	# A magazine that really leaves the weapon, and the hand that changes it.
	var clip := weapon.get_node_or_null("Magazine") as Node3D
	if clip != null:
		var done := 1.0
		if reload_left > 0.0 and not loading_shells:
			done = reload_progress()
		var belted := current_weapon in ["mg", "adler"]
		var refill := mini(magazine_size(), ammo + reserve) if belted and done < 1.0 else ammo
		var step: Dictionary = WeaponView.reload_step(current_weapon, done, refill)
		clip.position = step.magazine
		var support := weapon.get_node("Support") as Node3D
		WeaponView.pose_support(support, step)
		# A belt-fed gun: the rounds of its belt move on with the shots, fewer as the box empties.
		belt_clock += delta
		if belted:
			var drive := Vector2(-sway.x, sway.y) * 0.42
			if moving:
				drive += Vector2(sin(bob_time), 0.55 * cos(bob_time * 2.0)) * (0.008 if sprinting else 0.004) * loose
			drive += Vector2(0.009, -0.005) * landing
			WeaponView.pose_belt(weapon, ammo, belt_clock, done, delta, drive, refill)
	# The WIRBEL: its drum turns, its bolt runs back, its trigger is pulled. The FALKE (cycle):
	# its charging handle and its trigger.
	if WEAPONS[current_weapon].has("rotor") or WEAPONS[current_weapon].has("cycle"):
		_rotor(delta)
	# The launcher: the drum turns on after each shot (and back for each shell loaded), the front
	# frame swings out while it is loaded, and the left hand brings the shells.
	if WEAPONS[current_weapon].has("drum"):
		WeaponView.pose_drum(weapon, drum_turn + (smoothstep(0.0, DRUM_TURN, drum_shot) if drum_shot >= 0.0 else 0.0), ammo, drum_phase, drum_done(), delta)
	# A double rifle breaks open while it is loaded: the barrels drop and come up again.
	if WeaponView.MODELS.has(current_weapon) and WeaponView.MODELS[current_weapon].has("open"):
		var barrels := weapon.find_child("Barrels", true, false) as Node3D
		if barrels != null:
			var done := reload_progress() if reload_left > 0.0 else 1.0
			barrels.rotation.x = deg_to_rad(float(WeaponView.MODELS[current_weapon].open)) * smoothstep(0.08, 0.24, done) * (1.0 - smoothstep(0.72, 0.9, done))
	# The pump hand drags the forend back and shoves it forward again.
	var slide := weapon.get_node_or_null("Slide") as Node3D
	if slide != null:
		var stroke := 0.0
		if pump_clock >= 0.0:
			stroke = smoothstep(PUMP_BACK - 0.14, PUMP_BACK, pump_clock) * (1.0 - smoothstep(PUMP_BACK + 0.06, PUMP_DONE - 0.04, pump_clock))
			target += Vector3(0.0, -0.012, 0.012) * stroke
			angles += Vector3(0.06, 0.03, -0.12) * stroke
		slide.position.z = stroke * PUMP_TRAVEL
	# A pistol's slide runs back with every shot and home again; after the last shot it stays
	# back until the hand lets it go near the end of the reload.
	var breech := weapon.get_node_or_null("Breech") as Node3D
	if breech != null:
		slide_clock += delta
		var travel: float = float(WeaponView.GUNS[current_weapon].get("slide", 0.0))
		var back := slide_clock / SLIDE_BACK if slide_clock < SLIDE_BACK else maxf(0.0, 1.0 - (slide_clock - SLIDE_BACK) / SLIDE_HOME)
		if ammo == 0:
			back = 1.0
			if reload_left > 0.0:
				var through := reload_progress()
				if through >= SLIDE_DROP:
					back = maxf(0.0, 1.0 - (through - SLIDE_DROP) * reload_span / SLIDE_HOME)
		breech.position.z = travel * back
	# A blow with the weapon: it is thrust forward and across, and comes back.
	if melee_pose > 0.0 and melee_kind == "bash":
		var swing := _bash_reach(melee_time)
		target += Vector3(-0.08, 0.035, -0.2) * swing
		angles += Vector3(-0.3, 0.75, 0.55) * swing
	# The syringe: the weapon is let down for as long as the hands are busy with it.
	if syringe_left > 0.0:
		var busy := sin(clampf(syringe_left / SYRINGE_TIME, 0.0, 1.0) * PI)
		target += Vector3(0.02, -0.15, 0.05) * busy
		angles += Vector3(0.4, 0.3, -0.3) * busy
	# A grenade in the other hand: the weapon dips out of the way.
	if throw_pose > 0.0:
		var dip := smoothstep(0.0, 1.0, throw_pose)
		target += Vector3(0.03, -0.17, 0.06) * dip
		angles += Vector3(0.45, 0.2, -0.25) * dip
	# Bring the weapon down while lifting over a ledge, then return it smoothly.
	target += Vector3(0.04, -0.2, 0.08) * float(movement.pose)
	angles += Vector3(0.35, 0.1, -0.12) * float(movement.pose)
	# Each reload step knocks the weapon for a moment.
	target += Vector3(0.0, -0.014, 0.008) * jolt
	angles += Vector3(0.05, 0.0, -0.09) * jolt
	# (A bash is quick: the weapon follows it closely.)
	var follow := 40.0 if melee_pose > 0.0 and melee_kind == "bash" else 18.0
	weapon.position = weapon.position.lerp(target, minf(1, delta * follow))
	weapon.rotation = weapon.rotation.lerp(angles, minf(1, delta * follow * 0.9))
	if is_instance_valid(melee_model):
		melee_model.visible = melee_pose > 0.0 and not down and not menu_open
		if melee_model.visible:
			weapon.hide()
			melee_model.transform = _melee_view(melee_time)
			# The hands turn about the handle so that the arms always come up from below.
			var hands := melee_model.get_node_or_null("Hands") as Node3D
			if hands != null:
				var below := melee_model.basis.inverse() * Vector3(0.35, -0.75, 0.55)
				hands.rotation.y = lerp_angle(hands.rotation.y, atan2(below.x, below.z) - MELEE_VIEW.reach_angle(melee_kind), minf(1.0, delta * 30.0))
	game.boards.pose(self, weapon, delta)

## (v0.95, Henry: "wenn man da reinfliegt, ist einfach nichts") Under water the picture
## turns green-blue, darkens with depth and wavers, bubbles rise before the eye; going in
## and coming up splash.
func _underwater(delta: float) -> void:
	var surface := INF
	if game.cabin != null and game.cabin.has_method("water_over"):
		surface = float(game.cabin.call("water_over", camera.global_position))
	else:
		swim_surface = INF
		if hands_busy == "swim":
			hands_busy = ""
	var now := surface != INF
	if now != under_water:
		under_water = now
		game.sounds.play_at("boomer_burst" if now else "gurgle", camera.global_position, -10.0, 1.6 if now else 0.9)
		if game.cabin.has_method("splash"):
			game.cabin.call("splash", camera.global_position)
	water_left = move_toward(water_left, 1.0 if now else 0.0, delta * 5.0)
	if water_left <= 0.0:
		if water_view != null:
			water_view.visible = false
		return
	if water_view == null:
		water_view = CanvasLayer.new()
		water_view.layer = 1
		var veil := ColorRect.new()
		veil.name = "Wasser"
		veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var paint := ShaderMaterial.new()
		var code := Shader.new()
		code.code = """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 1.0;
uniform float depth = 0.0;
uniform float clock = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	uv.x += sin(uv.y * 26.0 + clock * 2.1) * 0.004 * amount;
	uv.y += cos(uv.x * 21.0 + clock * 1.7) * 0.004 * amount;
	vec3 seen = textureLod(screen, uv, 1.2 * amount).rgb;
	vec3 water = vec3(0.05, 0.23, 0.27);
	float far = clamp(0.45 + depth * 0.18, 0.0, 0.85);
	vec3 tinted = mix(seen * vec3(0.45, 0.85, 0.9), water, far);
	float edge = smoothstep(0.35, 0.95, length(UV - vec2(0.5)) * 1.4);
	tinted *= 1.0 - edge * 0.55;
	float rays = pow(max(0.0, sin((UV.x + UV.y * 0.3) * 18.0 + clock * 0.6)), 8.0) * (1.0 - UV.y) * 0.08;
	COLOR = vec4(mix(seen, tinted + rays, amount), 1.0);
}"""
		paint.shader = code
		veil.material = paint
		water_view.add_child(veil)
		add_child(water_view)
		var bubbles := CPUParticles3D.new()
		bubbles.name = "Blasen"
		bubbles.amount = 26
		bubbles.lifetime = 1.6
		bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		bubbles.emission_box_extents = Vector3(0.5, 0.25, 0.2)
		bubbles.direction = Vector3.UP
		bubbles.spread = 15.0
		bubbles.gravity = Vector3(0, 1.2, 0)
		bubbles.initial_velocity_min = 0.2
		bubbles.initial_velocity_max = 0.5
		bubbles.scale_amount_min = 0.008
		bubbles.scale_amount_max = 0.02
		var dot := SphereMesh.new()
		dot.radius = 0.5
		dot.height = 1.0
		dot.radial_segments = 6
		dot.rings = 3
		var shine := StandardMaterial3D.new()
		shine.albedo_color = Color(0.8, 0.95, 1.0, 0.55)
		shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dot.material = shine
		bubbles.mesh = dot
		bubbles.position = Vector3(0, -0.3, -0.8)
		camera.add_child(bubbles)
	water_view.visible = true
	var veil_paint := (water_view.get_node("Wasser") as ColorRect).material as ShaderMaterial
	veil_paint.set_shader_parameter("amount", water_left)
	veil_paint.set_shader_parameter("depth", 0.0 if surface == INF else surface - camera.global_position.y)
	veil_paint.set_shader_parameter("clock", Time.get_ticks_msec() / 1000.0)
	var rising := camera.get_node_or_null("Blasen") as CPUParticles3D
	if rising != null:
		rising.emitting = now

func _update_mist(delta: float) -> void:
	mist_damage_left = maxf(0, mist_damage_left - delta)
	var air: String = game.gas_kind_at(position)
	var breathing := air != ""
	if breathing and not in_gas and controlled and not game.sounds.hush:
		# The gas is hard to see: the first breath of it is heard.
		game.sounds.play_sound("hiss", -9.0, 1.25)
	in_gas = breathing
	# (What the other gases do, and what a good mask makes of them: SurvivorKit.)
	var clean: bool = game.kit.breathe(air, delta)
	if game.kit.dazzled > 0.0 and controlled and not menu_open:
		# The nerve gas: the aim will not stay where it is put.
		var sway := Time.get_ticks_msec() * 0.001
		rotate_y(sin(sway * 1.7) * 0.0035 * game.kit.dazzled)
		camera.rotation.x = clampf(camera.rotation.x + sin(sway * 2.3 + 1.0) * 0.0025 * game.kit.dazzled, -1.35, 1.35)
	if breathing:
		if clean or air != "toxic":
			# A gas mask keeps the air clean for as long as its filter lasts.
			mist_exposure = 0
			return
		mist_exposure += delta
		# A harder night: the gas bites sooner and deeper.
		var gas: float = game.rules.gas
		if mist_exposure > 3.0 / sqrt(gas) and mist_damage_left <= 0:
			receive_damage(6.0 * gas, Vector3.INF, "gas")
			mist_damage_left = 1.0
	else:
		mist_exposure = 0
		# In clean air the filter slowly recovers.
		filter_left = minf(filter_capacity(), filter_left + delta * 0.6)

## Where the muzzle appears on screen, expressed as a world position for tracers.
## The empty case of the shot just fired flies from the weapon's port (brass.gd); like the
## muzzle, the port is placed where the eye sees it in the view's own field of view.
func _eject_case() -> void:
	var port := weapon.get_node_or_null("Port") as Node3D
	if port == null or game.get("brass") == null:
		return
	var local := camera.to_local(port.global_position)
	var ratio := tan(deg_to_rad(camera.fov) * 0.5) / tan(deg_to_rad(WeaponView.VIEW_FOV) * 0.5)
	game.brass.eject(camera.to_global(Vector3(local.x * ratio, local.y * ratio, local.z)), camera.global_basis, velocity, str(gun().get("casing", "9mm")))

func _visible_muzzle(source: Node3D = null) -> Vector3:
	var local := camera.to_local((flash if source == null else source).global_position)
	var ratio := tan(deg_to_rad(camera.fov) * 0.5) / tan(deg_to_rad(WeaponView.VIEW_FOV) * 0.5)
	return camera.to_global(Vector3(local.x * ratio, local.y * ratio, local.z))

## The laser module on the weapon in hand: its dot where the weapon points. That is the
## middle of the screen while the weapon is held as usual; as the weapon is turned away from
## that (a reload, a sprint, the recoil) the dot goes with it.
func _update_laser() -> void:
	var on := not down and not menu_open and is_instance_valid(weapon) and weapon.is_visible_in_tree() and inventory.has(current_weapon) and fitted("laser") == "laser"
	if laser == null:
		if not on:
			return
		laser = LaserSight.new()
		laser.name = "LaserDot"
		game.add_child(laser)
	if not on:
		laser.hide()
		return
	var view: Dictionary = WeaponView.VIEWS[current_weapon]
	var aimed := smoothstep(0.0, 1.0, aim_blend)
	var rest := (view.hip_angles as Vector3) * (PI / 180.0) * (1.0 - aimed)
	if fitted("sight") == "":
		rest += (view.get("aim_angles", Vector3.ZERO) as Vector3) * (PI / 180.0) * aimed
	var turn := weapon.basis * Basis.from_euler(rest).inverse()
	var mouth := weapon.find_child("LaserEmitter", true, false) as Node3D
	var emitter := _visible_muzzle(mouth) if mouth != null else camera.global_position
	laser.aim(camera.global_position, camera.global_basis * (turn * Vector3.FORWARD), emitter, camera.global_position, [get_rid()])

func current_spread(aiming: bool = false) -> float:
	var data := gun()
	var aim_factor := (0.6 if data.has("pellets") else 0.25) * float(data.get("aim_spread", 1.0)) if aiming else float(data.get("hip_spread", 1.0))
	var moving_penalty := 0.16 if Ballistics.SCATTER.has(current_weapon) else 0.4
	var motion_spread := 1.0 + clampf(Vector2(velocity.x, velocity.z).length() / 6.6, 0.0, 1.0) * moving_penalty
	return float(data.spread) * aim_factor * motion_spread * (CROUCH_STEADY if crouched else 1.0)

func shoot(hand: int = 1) -> void:
	if throw_recover > 0.0 or melee_left > 0.0 or movement.active() or game.boards.at_work():
		return
	if down and kind_of(current_weapon) != "secondary":
		return
	var data: Dictionary = gun()
	var dual := bool(data.get("akimbo", false))
	hand = clampi(hand, 0, 1)
	if drum_phase != "":
		# The drum cannot fire while it is open: the trigger has it closed first.
		if drum_phase != "close" and ammo > 0 and not trigger_held:
			_drum_step("close")
		trigger_held = true
		return
	if loading_shells and ammo > 0 and shot_cooldown <= 0:
		# A half-loaded shotgun can fire at once: the reload is simply broken off.
		loading_shells = false
		reload_left = 0.0
		shot_cooldown = 0.25
		return
	# No shooting with a grenade in the hand.
	if throw_kind != "":
		return
	if shot_cooldown > 0 or reload_left > 0:
		return
	if dual and (dual_cooldowns[hand] > 0.0 or not trigger_free(hand)):
		return
	if dual and int(dual_rounds()[hand]) <= 0:
		dual_triggers[hand] = true
		if ammo <= 0 and reserve > 0:
			start_reload()
		else:
			dual_cooldowns[hand] = 0.25
			game.sounds.play_sound("click")
		return
	if ammo <= 0:
		if reserve > 0:
			start_reload()
		else:
			shot_cooldown = 0.4
			game.sounds.play_sound("click")
		return
	var aiming := Input.is_action_pressed("aim") and not dual
	if dual:
		var hands := dual_rounds()
		if not game.kit.free_fire():
			hands[hand] = int(hands[hand]) - 1
			inventory[current_weapon].ammo = ammo - 1
		dual_cooldowns[hand] = float(data.interval)
		dual_triggers[hand] = true
	else:
		if not game.kit.free_fire() or kind_of(current_weapon) == "special":
			ammo -= 1
		trigger_held = true
		shot_cooldown = float(data.interval)
	# The first shot after a second of aiming is the calm one.
	calm = aiming and aim_held >= Skills.CALM_SECONDS
	aim_held = 0.0
	var is_special := kind_of(current_weapon) == "special"
	if is_special:
		special_echo = SPECIAL_ECHO
		refund_due = true
	if data.has("flame"):
		_flame(data)
		return
	# A suppressor leaves only a small, dim flash; a shotgun lights up the room.
	var blaze: float = data.flash
	var shot_flash := left_flash if dual and hand == 0 else flash
	var span := 0.03 if blaze < 0.5 else (0.075 if blaze > 1.5 else 0.045)
	# A weapon quicker than 0.06 s a shot: a flash of one physics step (a longer one burned
	# two steps of three, a steady ball of fire).
	if float(data.interval) < 0.06:
		span = 0.02
	if dual and hand == 0:
		left_flash_left = span
	else:
		flash_left = span
	# (v0.95) The lines of light on the KOBALT flare with every shot.
	if bool(data.get("glow", false)):
		WeaponView.glow_shot(current_weapon)
	(shot_flash.get_child(1) as MeshInstance3D).rotation.z = randf() * TAU
	(shot_flash.get_child(1) as MeshInstance3D).scale = Vector3.ONE * randf_range(0.75, 1.3) * blaze
	(shot_flash.get_child(0) as OmniLight3D).light_energy = 3.5 * blaze
	var on_view := shot_flash.get_node_or_null("ViewFlash") as OmniLight3D
	if on_view != null:
		on_view.light_energy = ViewLight.FLASH * blaze
	var punch: float = data.get("punch", 1.0)
	recoil = punch
	if dual:
		dual_kick[hand] = punch
	game.sounds.play_sound(data.sound)
	belt_clock = 0.0
	if data.has("casing"):
		slide_clock = 0.0
		_eject_case()
	# slam (the automatic shotgun): every shot throws the gun up and back into the shoulder,
	# rolled a little aside - a hard jolt that the hands catch again before the next.
	if data.has("slam"):
		var jolt: float = float(data.slam) * (0.6 if aiming else 1.0)
		weapon.rotation += Vector3(randf_range(0.85, 1.0) * 0.13, randf_range(-1.0, 1.0) * 0.03, randf_range(0.4, 1.0) * signf(randf() - 0.35) * 0.08) * jolt
		weapon.position += Vector3(randf_range(-1.0, 1.0) * 0.004, 0.012, 0.045) * jolt
	if data.has("buzz"):
		var knock: float = float(data.buzz) * (0.45 if aiming else 1.0)
		weapon.rotation += Vector3(randf_range(0.6, 1.0) * 0.045, randf_range(-1.0, 1.0) * 0.022, randf_range(-1.0, 1.0) * 0.035) * knock
		weapon.position += Vector3(randf_range(-1.0, 1.0) * 0.002, 0.003, 0.014) * knock
	if data.has("pellets"):
		# The blast shoves the whole view; a pump gun has to be worked before the next shot.
		trauma = minf(1.0, trauma + (0.44 if data.has("shells") else (0.38 if data.has("slam") else 0.24)))
		camera.fov += 4.4 if data.has("shells") else (3.6 if data.has("slam") else 2.3)
		if data.has("shells"):
			pump_clock = 0.0
			pump_cued = false
	if data.has("blow"):
		# Two barrels of .600: it goes through the whole view.
		trauma = minf(1.0, trauma + 0.5)
		camera.fov += 4.0
	if data.has("bolt"):
		bolt_clock = 0.0
	if data.has("rotor"):
		# The drum is kicked on by one step (see _rotor).
		rotor_speed += TAU / float(data.rotor) / ROTOR_TAU
		rotor_kick = 1.0
	elif data.has("cycle"):
		# The bolt runs back and home (see _rotor).
		rotor_kick = 1.0
		# (Its cases fly from the port on the right of its receiver: WEAPONS.wirbel.casing,
		# WeaponView.GUNS.wirbel.eject, brass.gd.)
	if data.has("grenade"):
		_launch(data)
		if data.has("drum"):
			drum_shot = 0.0
		return
	var origin := camera.global_position
	var muzzle := _visible_muzzle(shot_flash)
	var pellets := int(data.get("pellets", 1))
	# Scripted checks fire dead centre; live fire scatters from the hip.
	var spread := 0.0 if game.check_mode and not scatter_in_checks else current_spread(aiming)
	# Everything one blast does to the same infected is added up and lands as a single hit.
	var struck := {}
	var endpoint := origin - camera.global_basis.z * 90
	var marks := 0
	# A shot at the Crusher's head that struck the forearm before it.
	var blocked := false
	# A bullet scatters anywhere inside its square; shot has a pattern.
	var visors := get_tree().get_nodes_in_group("bastion_visors")
	var chips := {}
	var bypass_visor := current_weapon in ["sniper","svd","fifty"]
	var scatter: Array[Vector2] = []
	var extra := float(Ballistics.SCATTER.get(current_weapon, 0.0)) if spread > 0.0 else 0.0
	var split := float(Ballistics.PROFILE[current_weapon].x) if extra > 0.0 else 90.0
	if pellets > 1:
		scatter = shot_pattern(pellets, spread)
	for pellet in range(pellets):
		var off: Vector2 = scatter[pellet] if pellets > 1 else Vector2(randf_range(-spread, spread), randf_range(-spread, spread))
		var direction := (-camera.global_basis.z + camera.global_basis.x * off.x + camera.global_basis.y * off.y).normalized()
		# The close segment always resolves first, including cover and shield glass.
		var start := origin
		var hit: Dictionary
		var stopped := false
		var opening: CruSoldier = null
		for segment in (2 if extra > 0.0 else 1):
			var segment_length := split if segment == 0 else 90.0 - split
			if segment == 1:
				start = endpoint
				var fan := Ballistics.scatter(extra, aiming)
				direction = (direction + camera.global_basis.x * fan.x + camera.global_basis.y * fan.y).normalized()
			endpoint = start + direction * segment_length
			var query := PhysicsRayQueryParameters3D.create(start, endpoint, 1 | 4 | 8 | WeedVisions.LAYER, [get_rid()])
			hit = get_world_3d().direct_space_state.intersect_ray(query)
			if not visors.is_empty():
				var limit := start.distance_to(hit.position) if not hit.is_empty() else segment_length
				var glass_at := Vector2.INF
				var nearest: CruSoldier = null
				for node in visors:
					var guard := node as CruSoldier
					if guard.game != game:
						continue
					var point := guard.visor_intersection(start,direction,limit)
					if point == Vector2.INF:
						continue
					if guard.visor_marks.size() == CruSoldier.VISOR_HITS:
						if hit.get("collider") == guard or hit.get("collider") == guard.head_box:
							opening = guard
						continue
					var spot := guard.body.shield.to_global(CruSoldier.VISOR_CENTER+Vector3(point.x,point.y,0))
					limit = start.distance_to(spot)
					glass_at = point
					nearest = guard
				if nearest != null:
					chips[nearest] = glass_at
				if nearest != null and not bypass_visor:
					endpoint = start + direction * limit
					if pellet < 8:
						game.fx.tracer(muzzle,endpoint)
					stopped = true
			if stopped or not hit.is_empty():
				break
		if stopped:
			continue
		var impact: Vector3 = hit.get("position", endpoint)
		game.mycelium.shot(origin, impact, Ballistics.at_distance(current_weapon, data, weapon_level, origin.distance_to(impact)))
		# What a bullet that glances off does so from (empty: nothing).
		var glance: Dictionary = {}
		if not hit.is_empty():
			endpoint = hit.position
			var target: Object = hit.collider
			var head_zone: bool = target.has_meta("infected")
			if head_zone:
				target = target.get_meta("infected")
			var shielded: bool = target is Infected and (target as Infected).blocks(direction)
			# A shield stops a bullet; a few weapons shoot through it.
			var share: float = float(data.get("shield", 0.0)) if shielded else 1.0
			if shielded and (target as Infected).kind == Counters.BASTION and (target == opening or bypass_visor):
				share = 1.0
			if shielded and share <= 0.0:
				glance = hit
				# It rings off a shield: no blood, no harm, and the bullet stops there.
				if marks < 4:
					game.fx.dust(endpoint, hit.normal)
					game.sounds.play_at("bolt", endpoint, 0.0, randf_range(1.5, 1.9))
			elif target is Infected:
				var enemy := target as Infected
				# (Not behind the Crusher's forearm: there it is a shot at the body.)
				var headshot := enemy.head_struck(head_zone, hit.position)
				var damage := Ballistics.at_distance(current_weapon, data, weapon_level, origin.distance_to(endpoint))
				if headshot:
					damage *= maxf(1.0, float(data.head_multiplier) * float(enemy.spec.head_factor))
				damage *= share * enemy.hide_share(hit.position) * _bonus(data, enemy, headshot)
				var entry: Dictionary = struck.get(enemy, {"damage": 0.0, "headshot": false, "direction": direction, "through": false, "pellets": 0, "near": origin.distance_to(endpoint)})
				entry.damage += damage
				entry.pellets += 1
				entry.headshot = entry.headshot or headshot
				entry.through = entry.through or shielded
				struck[enemy] = entry
				if head_zone and enemy.guarding():
					blocked = true
				if marks < 4:
					if head_zone and enemy.guarding() and not enemy.hardened():
						# It strikes the forearm before the face: a dull thud and a puff, no spray
						# of a head.
						game.fx.dust(endpoint, -direction)
						game.fx.blood(endpoint, direction, false)
						game.sounds.play_at("thud", endpoint, -7.0, randf_range(1.5, 1.8))
					elif enemy.hardened():
						# It glances off the Crusher's shell: chips of it, no blood, and a clack.
						game.fx.dust(endpoint, hit.normal)
						game.sounds.play_at("bolt", endpoint, -3.0, randf_range(0.7, 0.9))
					else:
						game.fx.blood(endpoint, direction, headshot or pellets > 1 or enemy is CruSoldier)
			elif target is WeedVisions.Gnome:
				# One of the gnomes of the Weed high, which only this machine sees.
				var harm := Ballistics.at_distance(current_weapon, data, weapon_level, origin.distance_to(endpoint))
				WeedVisions.shot(game, target, harm, direction, endpoint)
			else:
				# A wall, a floor, a prop: it keeps the hole (a limited number of them).
				if not target is CharacterBody3D:
					game.holes.add(hit.position, hit.normal)
					glance = hit
				if marks < 4:
					game.fx.dust(endpoint, hit.normal)
			marks += 1
			var passes := int(data.get("pierce", 0))
			if passes == 0 and target is Infected and current_weapon in RIFLES and not (target as Infected).kind in BOSSES and game.skills.has("pierce"):
				passes = 1
			if passes > 0 and target is Infected and (not shielded or share > 0.0):
				endpoint = _pierce(data, passes, direction, target as Infected, struck, endpoint)
				glance = pierce_wall
			elif data.has("carry") and target is Infected and not shielded and lets_shot_through(target as Infected):
				endpoint = _carry(data, direction, target as Infected, struck, origin, endpoint)
		if data.has("burning"):
			game.fx.fire_trail(muzzle, endpoint)
			if not hit.is_empty():
				game.fx.fire_hit(hit.position, hit.normal)
			if not glance.is_empty() and endpoint.distance_to(hit.position) > 0.5:
				game.fx.fire_hit(endpoint, glance.normal)
		elif pellet < 8:
			game.fx.tracer(muzzle, endpoint)
		if not glance.is_empty() and data.has("ricochet"):
			_ricochet(data, glance, direction, struck)
	# Apply once per trigger after all pellets, so the breaking shot cannot hit twice.
	for guard: CruSoldier in chips:
		guard.chip_visor(chips[guard])
	# (Counted before the hits land: a body only gives what it had left.)
	Tally.shot(game.tally, struck)
	var any_head := false
	var any_kill := false
	var any_infected := false
	# Whatever landed, landed on the Crusher's shell: the answer says that it was wasted.
	var all_dull := true
	var marks_target: bool = game.skills.has("mark")
	var stuns: float = game.skills.value("special_stun") if current_weapon == "fifty" else 0.0
	for enemy in struck:
		var entry: Dictionary = struck[enemy]
		any_head = any_head or entry.headshot
		all_dull = all_dull and (enemy as Infected).hardened()
		any_infected = any_infected or not enemy is CruSoldier
		# A blast of shot from close by throws back whoever is still standing after it.
		var push := 0.0
		if data.has("push") and not bool(entry.get("through", false)):
			push = float(data.push) * float(entry.pellets) / pellets * clampf(1.0 - (float(entry.near) - PUSH_NEAR) / (PUSH_FAR - PUSH_NEAR), 0.0, 1.0)
		if data.has("blow") and not bool(entry.get("through", false)):
			push = float(data.blow)
		# A burning bullet sets alight before it strikes: whoever it kills falls in flames.
		if data.has("burning") and float(entry.damage) > 0.0:
			var tame: bool = game.skills.value("fire_tame") > 0.0
			if game.net.joined:
				game.net.report_burn(enemy, 0.0, tame, float(data.burning))
			else:
				(enemy as Infected).ignite(float(data.burning), null, tame)
		if not is_special and (enemy as Infected).kind in BOSSES:
			charge_special(minf(1.0, float(entry.damage) * (Infected.SHELL_SHARE if (enemy as Infected).hardened() else 1.0) / (enemy as Infected).max_health) * SPECIAL_BOSS_HARM)
		if game.net.joined:
			# The host decides what the hit does; show the flinch right away.
			game.net.report_hit(enemy, entry.damage, entry.direction, entry.headshot, bool(entry.get("through", false)), push, marks_target, stuns)
			if marks_target:
				(enemy as Infected).mark()
			(enemy as Infected).show_cue("hit", [1.0, float(entry.damage) / (enemy as Infected).max_health * 2.5])
		else:
			# A bullet that went through a shield is not stopped by it a second time.
			game.blasting = bool(entry.get("through", false))
			game.piercing = float(data.get("armour", 1.0))
			# A kill throws the body the way the shot went: the heavier the round, the further
			# (a close blast of shot as hard as it shoves).
			var throw := maxf(Infected.throw_for(float(data.damage) * maxf(1.0, float(entry.get("pellets", 1)))), push * 0.8)
			(enemy as Infected).hit_hard(entry.damage, entry.direction, entry.headshot, null, throw)
			game.blasting = false
			game.piercing = 1.0
			# (Felled, not merely gone: a Stalker that is shot at vanishes with its health.)
			any_kill = any_kill or ((enemy as Infected).dead and (enemy as Infected).health <= 0.0)
			if push >= PUSH_LEAST:
				(enemy as Infected).blown(entry.direction, push)
			if marks_target:
				(enemy as Infected).mark()
			if stuns > 0.0:
				(enemy as Infected).stun(stuns)
	calm = false
	# A shot in the head gives the bullet back (not that of the special weapon).
	if any_head and not is_special and pellets == 1 and game.skills.has("thrift"):
		ammo = mini(magazine_size(), ammo + 1)
	if not struck.is_empty() and all_dull and not any_kill:
		game.hud.hit_marker(false, true, true)
		game.sounds.confirm_dull()
	elif not struck.is_empty():
		game.hud.hit_marker(any_head, true, false, blocked and not any_head)
		# The shooter hears his hit: one answer for the whole shot, whatever it struck. (A
		# guest of a co-op match learns of a kill from the host, see SurvivalHUD.kill_feed.)
		# (v1.00, Henry: soldiers have sounds of their own, so that one hears whom one hits.)
		game.sounds.confirm_hit(any_head, any_kill, any_infected)
	# A suppressed shot gives nobody the direction it came from.
	if not data.get("quiet", false):
		game.alarm(origin, -camera.global_basis.z)
	if game.net.active:
		game.net.send_shot(origin, endpoint, str(data.sound), data.has("burning"))
	var kick: float = float(data.kick) * (0.55 if aiming and pellets == 1 else 1.0) * (CROUCH_RECOIL if crouched else 1.0)
	camera.rotation.x = minf(1.35, camera.rotation.x + kick)
	climb += kick * float(data.get("settle", 0.0))
	rotate_y(randf_range(-kick, kick) * 0.35)

# Keep sound, slide, magazine and arms on the same clock even when a buff expires.
func reload_progress() -> float:
	return clampf(1.0 - reload_left / maxf(0.001, reload_span), 0.0, 1.0)

func start_reload() -> void:
	if reload_left <= 0 and ammo < magazine_size() and reserve > 0 and WEAPONS[current_weapon].has("drum"):
		loading_shells = true
		_drum_step("open")
		return
	if reload_left <= 0 and ammo < magazine_size() and reserve > 0:
		reload_span = reload_of(current_weapon)
		reload_left = reload_span
		reload_cue = 0
		loading_shells = WEAPONS[current_weapon].has("shells")
		chamber_empty = ammo == 0
		if loading_shells:
			# The first shell takes a moment longer: the weapon has to be turned over.
			reload_left += 0.25

func _drum_step(step: String) -> void:
	drum_phase = step
	drum_clock = 0.0
	drum_cued = false
	reload_left = drum_time(step)

## Loading the drum, step by step: open it, a shell at a time until it is full, the
## reserve is empty or the trigger is pulled, then close it.
func _work_drum(delta: float) -> void:
	drum_clock += delta
	var length := drum_time(drum_phase)
	var cue: float = float(DRUM[drum_phase][1]) * _quicker(current_weapon)
	if not drum_cued and drum_clock >= cue:
		drum_cued = true
		jolt = 1.0
		game.sounds.play_sound(str(DRUM[drum_phase][2]))
		match drum_phase:
			"open":
				# The spent cases slide out of the open drum.
				var at: Vector3 = weapon.global_transform * WeaponView.drum_mouth()
				for i in range(magazine_size() - ammo):
					get_tree().create_timer(0.45 + i * 0.07).timeout.connect(func() -> void:
						if is_instance_valid(game) and is_instance_valid(weapon):
							game.fx.spent_shell(at + Vector3(randf_range(-0.03, 0.03), -0.04, randf_range(-0.03, 0.03)), Vector3(randf_range(-0.4, 0.4), -0.6, randf_range(-0.4, 0.4)) - global_basis.z * 0.6 + velocity, true))
			"load":
				ammo += 1
				reserve -= 1
				drum_turn -= 1
	# Kept above zero while the drum is worked, so that nothing else takes the hands.
	reload_left = maxf(0.001, length - drum_clock)
	if drum_clock < length:
		return
	match drum_phase:
		"open", "load":
			_drum_step("load" if ammo < magazine_size() and reserve > 0 else "close")
		_:
			drum_phase = ""
			reload_left = 0.0
			loading_shells = false
			shot_cooldown = 0.1

## How far the drum's step has come, 0 to 1 (1 when it is not being loaded).
func drum_done() -> float:
	return clampf(drum_clock / maxf(0.001, drum_time(drum_phase)), 0.0, 1.0) if drum_phase != "" else 1.0

## `kind`: "bullet" and "frag" (the C.R.U.'s), "gas", "acid", "blast" (an explosive of
## the survivors), "burst" (any other blast), or "" for a blow. `by`: what kind of enemy
## dealt it ("common", "special", "cru"), where that is known.
func _regenerate(delta: float) -> void:
	var top := maxf(REGEN_CAP, game.skills.value("regen_cap"))
	regen_wait = maxf(0.0, regen_wait - delta)
	regenerating = regen_wait <= 0.0 and not down and controlled and health > 0.0 and health < top
	if regenerating:
		health = minf(top, health + REGEN_RATE * delta)

func receive_damage(amount: float, from: Vector3 = Vector3.INF, kind: String = "", by: String = "") -> void:
	if not controlled or health <= 0 or ward_left > 0.0:
		return
	if game.kit.dodges(kind, by):
		# (Viper: the blow goes past her.)
		game.hud.kill_feed("AUSGEWICHEN", 0, false)
		game.hud.dodged()
		game.sounds.play_sound("equip", -6.0, 1.7)
		return
	var source_kind := kind
	amount *= game.skills.harm_factor(kind) * _class_ward() * game.kit.harm_factor(kind, by)
	if kind == "" and by != "":
		_keep_off(from)
	if buff_left > 0.0:
		amount *= HealField.BUFF_WARD
	# (From here on a blast is a blow like any other: armour takes its share of it.)
	if kind in ["blast", "burst"]:
		kind = ""
	# Ballistic plates take the edge off whatever the C.R.U. shoot and throw.
	var hostile := kind in ["bullet", "frag"]
	if hostile:
		amount *= 1.0 - float(PLATE_SHARES[plate_level])
		kind = ""
	# In the test room, with endless health: a hit shows and sounds as ever, but takes nothing.
	var spared: bool = game.sandbox.on and game.sandbox.god
	if armor > 0.0 and kind == "" and not spared:
		var absorbed := minf(armor, amount * ARMOR_SHARE)
		# (A grenadier's vest takes the same share of a hit and wears more slowly.)
		armor -= absorbed / (1.0 + game.skills.value("armour_hold"))
		amount -= absorbed
	if not spared and amount > 0.0:
		last_harm = str({"acid":"Säure", "fire":"Feuer", "water":"Wasser", "gas":"Gift", "bullet":"Beschuss", "blast":"Explosion", "frag":"Explosion", "burst":"Explosion"}.get(source_kind, "Nahkampf" if by != "" else "Treffer"))
	health = maxf(0, health - (0.0 if spared else amount))
	if amount > 0.0:
		regen_wait = REGEN_DELAY
		regenerating = false
	hurt_amount = minf(1.0, hurt_amount + 0.45 + amount * 0.02)
	if kind == "acid":
		acid_amount = 1.0
	else:
		trauma = minf(1.0, trauma + 0.3 + amount * 0.012)
	game.sounds.play_sound("hurt")
	if from != Vector3.INF and kind == "":
		game.hud.damage_from(from)
	if health <= 0 and game.sandbox.on:
		# Nobody stays down in the test room.
		health = 100.0
		hurt_amount = 0.3
		game.hud.announce("GEFALLEN", "Im Einsatz wärst du jetzt am Boden. Im Testraum stehst du sofort wieder.", 3.0)
	elif health <= 0:
		if game.skills.has("last_reserve") and not reserve_used:
			# The medic's last reserve: once in a mission he is up again by himself.
			reserve_used = true
			health = 50.0
			hurt_amount = 0.3
			ward_left = REVIVE_WARD
			game.hud.announce("LETZTE RESERVE", "Du stehst von allein wieder auf. Das geht nur einmal pro Einsatz.", 3.0)
			game.sounds.play_sound("syringe")
		elif int(items.revive) > 0:
			# The adrenaline shot keeps the survivor standing, once.
			items.revive = int(items.revive) - 1
			health = 50.0
			hurt_amount = 0.3
			game.hud.announce("ADRENALIN", "Die Spritze hält dich auf den Beinen.", 2.5)
			game.sounds.play_sound("equip")
		# With a partner or a standing squad the survivor goes down and can be helped up.
		elif (game.net.active and game.net.partner != 0) or game.rescuer() != null:
			go_down()
		else:
			game.tally.downs = int(game.tally.downs) + 1
			game.finish(false)

## Co-op: out of the fight, but the match goes on while the partner still stands.
func go_down() -> void:
	movement.reset()
	var sidearm := str(last_of.get("secondary", "pistol"))
	if not inventory.has("pistol"):
		unlock("pistol")
	if not inventory.has(sidearm) or kind_of(sidearm) != "secondary":
		sidearm = "pistol"
	down = true
	game.tally.downs = int(game.tally.downs) + 1
	put_away()
	equip_weapon(sidearm, true)
	ammo = magazine_size()
	shot_cooldown = 0.25
	reload_left = 0.0
	if drum_phase != "":
		drum_phase = ""
		loading_shells = false
	crouched = false
	crouch_from_input = false
	(body_shape.shape as CapsuleShape3D).height = STAND_HEIGHT
	body_shape.position.y = STAND_HEIGHT * 0.5
	var helper: Teammate = game.rescuer()
	if helper != null and not game.net.active:
		game.hud.announce("DU BIST AM BODEN", "%s kommt dir zu Hilfe." % helper.label, 5.0)
	else:
		game.hud.announce("DU BIST AM BODEN", "Decke deinen Mitspieler mit der Pistole. [E] halten: aufhelfen.", 5.0)

## Strengthened for `seconds` (a heal field has put him back on his feet).
func strengthen(seconds: float) -> void:
	buff_left = maxf(buff_left, seconds)

## `ward`: seconds in which nothing can hurt him (longer when a medic helped him up).
func get_up(ward: float = REVIVE_WARD) -> void:
	down = false
	health = 50.0
	hurt_amount = 0.0
	ward_left = maxf(REVIVE_WARD, ward)

## Camera shake that fades with distance from its source.
func shake_from(source: Vector3, strength: float, reach: float) -> void:
	trauma = minf(1.0, trauma + strength * clampf(1.0 - global_position.distance_to(source) / reach, 0.0, 1.0))

## The arms in the first-person view in the skin this player wears (each machine its own:
## a co-op partner sees this one from outside). Again at every start: the skin may have
## been changed in the menu since.
func dress_arms() -> void:
	if game != null and "profile" in game:
		WeaponView.wear(game.profile.outfit(game.profile.skin))

func reset_survivor() -> void:
	last_harm = ""
	dress_arms()
	movement.reset()
	ward_left = 0.0
	throw_recover = 0.0
	throw_cooldown = 0.0
	if is_instance_valid(throw_model):
		throw_model.queue_free()
	throw_model = null
	wade = 1.0
	position = game.cabin.player_start
	rotation = Vector3(0, PI, 0)
	camera.rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	health = 100
	# The carbine first: it may have been traded in during the last night.
	down = false
	inventory = {"rifle": {"ammo": int(WEAPONS.rifle.magazine), "reserve": reserve_cap("rifle"), "level": 0}, "pistol": {"ammo": int(WEAPONS.pistol.magazine), "reserve": reserve_cap("pistol"), "level": 0}}
	equip_weapon("rifle", true)
	before_special = ""
	issue_special()
	power_left = 0.0
	kill_left = 0.0
	quick_kills = 0
	quick_left = 0.0
	grenade_kills = 0
	aim_held = 0.0
	calm = false
	keep_off_wait = 0.0
	special_echo = 0.0
	reserve_used = false
	_show_parts()
	reload_left = 0
	reload_pose = 0.0
	loading_shells = false
	drum_phase = ""
	drum_turn = 0
	drum_shot = -1.0
	pump_clock = -1.0
	climb = 0.0
	shot_cooldown = 0
	hurt_amount = 0
	acid_amount = 0
	trauma = 0
	mist_exposure = 0
	mist_damage_left = 0
	items = {"grenade": 0, "flashbang": 0, "molotov": 0, "claymore": 0, "revive": 0, "heal": 0, "medpack": 0}
	trigger_held = false
	dual_triggers = [false, false]
	dual_cooldowns = Vector2.ZERO
	dual_kick = Vector2.ZERO
	crouched = false
	crouch_from_input = false
	(body_shape.shape as CapsuleShape3D).height = STAND_HEIGHT
	body_shape.position.y = STAND_HEIGHT * 0.5
	syringe_wait = 0.0
	syringe_left = 0.0
	extra_slots = 0
	backpack = false
	armor_top = 0.0
	mask_bonus = 0.0
	melee_cooldown = 0.0
	melee_pose = 0.0
	melee_left = 0.0
	melee_pending = false
	melee_weapon = "bash"
	melee_owned = ["bash"]
	if is_instance_valid(melee_model):
		melee_model.queue_free()
	melee_model = null
	flame_left = 0.0
	burn_report.clear()
	armor = 0.0
	plate_level = 0
	heal_level = 0
	buff_left = 0.0
	clung_by = null
	mask_level = 0
	filter_left = 0.0
	in_gas = false
	down = false
	menu_open = false
	flashlight.visible = true
