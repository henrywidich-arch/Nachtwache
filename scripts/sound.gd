class_name FieldAudio
extends Node
## Plays every sound in the game. The clips are WAV files in assets/sounds, generated with
## ElevenLabs and levelled to one loudness; a missing file falls back to a synthesised
## stand-in, so the game never goes silent.
## Interface sounds play flat, creature and blast sounds are positioned in the world.

const FOLDER := "res://assets/sounds/"
## Mix per sound: [level in dB, random pitch spread, priority]. A higher priority keeps
## its voice when rapid fire uses up the pool.
const MIX := {
	# (2026-12-13) The player's own blow, and the events of the farm (FarmEvents).
	"push_swing": [-4.0, 0.06, 1], "push_hit": [0.0, 0.08, 1], "push_male": [-5.0, 0.05, 1], "push_female": [-5.0, 0.05, 1],
	"fire_zombie": [-4.0, 0.08, 0], "bear_roar": [3.0, 0.05, 2], "bear_growl": [-3.0, 0.08, 1], "bear_attack": [0.0, 0.06, 1], "bear_death": [1.0, 0.04, 2],
	"bio_screech": [2.0, 0.06, 2], "bio_growl": [-3.0, 0.08, 1], "bio_death": [0.0, 0.05, 2],
	"heli_fail": [4.0, 0.0, 2], "heli_crash": [5.0, 0.02, 2], "lightning_strike": [5.0, 0.03, 2], "lamp_break": [0.0, 0.06, 1],
	# (v1.01) Boards that are prised off, nailed on, beaten against and broken (FarmBoards).
	"board_creak": [-2.0, 0.08, 1], "board_pop": [-1.0, 0.07, 1], "board_nail": [-1.0, 0.05, 1], "board_bang": [0.0, 0.08, 1], "board_break": [1.0, 0.08, 1],
	"shot": [-3.0, 0.045, 0], "p90": [-5.0, 0.05, 0], "badger": [-3.0, 0.04, 0],
	"click": [-8.0, 0.03, 0], "mag_out": [-8.0, 0.04, 1], "mag_in": [-7.0, 0.04, 1], "bolt": [-7.0, 0.04, 1], "equip": [-6.0, 0.06, 1],
	"hurt": [-5.0, 0.08, 1], "step_wood": [-15.0, 0.1, 0], "step_grass": [-13.0, 0.1, 0],
	"hit": [-10.0, 0.08, 0], "headshot": [-5.0, 0.06, 0], "pickup": [-8.0, 0.0, 1], "buy": [-7.0, 0.0, 2],
	"radio": [-14.0, 0.0, 1], "wave": [-4.0, 0.0, 2], "clear": [-6.0, 0.0, 2],
	"shutter_open": [-1.0, 0.0, 2], "shutter_close": [-1.0, 0.0, 2],
	"explosion": [3.0, 0.08, 2], "pop": [0.0, 0.1, 1], "fuse": [-1.0, 0.05, 1], "squish": [3.0, 0.06, 2], "hiss": [-4.0, 0.0, 1],
	"thud": [-2.0, 0.08, 1], "swipe": [-6.0, 0.08, 0],
	"growl": [-6.0, 0.1, 0], "growl_female": [-7.0, 0.08, 0], "pain": [-6.0, 0.1, 0], "death": [-3.0, 0.1, 1],
	"gurgle": [-5.0, 0.1, 0], "screech": [-8.0, 0.08, 0], "roar": [2.0, 0.05, 2],
	"thunder": [-5.0, 0.08, 2], "wind": [-10.0, 0.0, 2], "rain": [-2.0, 0.0, 2],
	"shotgun": [2.0, 0.04, 1], "autoshotgun": [1.5, 0.03, 1], "shotgun_pump": [-4.5, 0.04, 1], "shell_in": [-7.0, 0.06, 1],
	"pistol": [-4.0, 0.05, 0], "revolver": [0.0, 0.04, 1], "sniper": [3.0, 0.03, 1], "launcher": [0.0, 0.05, 1], "minigun": [-6.0, 0.06, 0], "minigun_spin": [-10.0, 0.0, 1],
	"heli": [0.0, 0.0, 2], "beep": [-8.0, 0.0, 1], "ump": [-3.0, 0.04, 0], "ump_sil": [-4.0, 0.04, 0], "ak": [-1.0, 0.04, 0], "ak_sil": [-4.0, 0.04, 0], "mg": [-1.0, 0.05, 0],
	"mg2": [-1.0, 0.05, 0],
	"bot_hurt_male": [-7.0, 0.06, 1], "bot_hurt_female": [-7.0, 0.06, 1],
	"gore_burst": [4.0, 0.08, 2], "splat": [-6.0, 0.15, 0], "gib": [-9.0, 0.15, 0], "headpop": [-2.0, 0.1, 1], "bodyfall": [-8.0, 0.12, 0],
	"dog_growl": [-7.0, 0.1, 0], "dog_bark": [-2.0, 0.08, 1], "dog_bite": [-2.0, 0.08, 1], "dog_death": [-4.0, 0.08, 1], "dog_howl": [-1.0, 0.05, 1],
	"striker_attack": [-6.0, 0.08, 0], "striker_death": [-4.0, 0.08, 1], "striker_idle": [-2.0, 0.1, 0],
	"charger_roar": [-4.0, 0.08, 0], "crusher_pain": [-1.0, 0.06, 1], "crusher_attack": [0.0, 0.06, 1], "crusher_death": [3.0, 0.04, 2],
	"attack": [-6.0, 0.1, 0], "moan": [-9.0, 0.1, 0], "death_female": [-4.0, 0.08, 1], "pain_female": [-6.0, 0.08, 0],
	"melee": [0.0, 0.08, 1], "molotov": [1.0, 0.06, 2], "fire": [-7.0, 0.0, 1], "flamer": [-6.0, 0.0, 1],
	"m14": [0.0, 0.04, 0], "svd": [1.0, 0.04, 1], "fifty": [4.0, 0.03, 2], "nitro": [3.0, 0.04, 2], "syringe": [-4.0, 0.03, 1], "g36": [-2.0, 0.04, 0], "g36_sil": [-4.0, 0.04, 0],
	"g36_mag_out": [-7.0, 0.04, 1], "g36_mag_in": [-7.0, 0.04, 1], "g36_bolt": [-7.0, 0.04, 1],
	# The MP7 fires 950 times a minute and its file is a sharp one: at this level its
	# sustained fire is as loud to the ear as that of the other small guns (between the UMP
	# and the P90), not as loud as the AK's.
	"mp7": [-5.5, 0.05, 0], "mp7_sil": [-5.0, 0.04, 0],
	# The HORNISSE: 1200 a minute of a light round (tools/make_hornet_sounds.js).
	"hornet": [-7.0, 0.05, 0], "hornet_sil": [-6.0, 0.04, 0],
	# An empty case on the floor (tools/make_brass_sounds.js): quiet, and gives way to anything.
	"brass": [-15.0, 0.08, 0],
	# The WIRBEL (tools/make_wirbel_sounds.js): the G36's crack over the AK's body, and the
	# tick of the drum after it; as loud as the G36.
	"wirbel": [-2.0, 0.04, 0], "wirbel_sil": [-4.0, 0.04, 0],
	# The FALKE (tools/make_falke_sounds.js): the deeper, heavier report of the 7.62.
	"falke": [-1.5, 0.04, 0], "falke_sil": [-3.5, 0.04, 0],
	"ring": [-4.0, 0.0, 2], "glitch": [-6.0, 0.06, 1],
	# The M32: its drum swung open, a shell pushed home, the frame shut, the turn of the drum
	# after a shot, and its shell in flight (heard from the shell itself, see play_on).
	# The combine harvester (tools/make_harvester_sounds.js; its engine is the truck's).
	"harvester_reel": [-4.0, 0.0, 1], "harvester_crash": [0.0, 0.08, 1], "harvester_clang": [-2.0, 0.08, 1], "harvester_mow": [2.0, 0.06, 2], "truck_horn": [0.0, 0.02, 2], "truck_hydraulic": [-2.0, 0.04, 1],
	"m32_open": [-6.0, 0.03, 1], "m32_shell": [-6.0, 0.05, 1], "m32_close": [-5.0, 0.04, 1], "m32_turn": [-9.0, 0.06, 1], "shell_flight": [-6.0, 0.06, 1],
	# What a shooter hears when his own bullet lands (see confirm_hit; built by
	# tools/make_hit_sounds.js): in flesh, in a head, and the fuller answer to a kill. Their
	# files peak at -1.5 dB and are over in a tenth to a quarter of a second, so these levels
	# put a tick about as high as the crack of a rifle (the AK's shot peaks at -3 dB in the
	# mix, the G36's at -5) and well above every shot between 1 and 5 kHz, where it is heard.
	"hit_body": [-4.5, 0.06, 1], "hit_head": [-3.5, 0.045, 1], "hit_kill": [-3.5, 0.06, 1],
	# (v1.00, Henry; made with ElevenLabs) The same for a soldier: a dull blow on the vest, a
	# crack on the helmet, and armour that gives way.
	"soldat_body": [-3.0, 0.05, 1], "soldat_head": [-4.0, 0.04, 1], "soldat_kill": [-2.5, 0.04, 2],
	# The ding that answers a hit on an infected (see DING and confirm_hit; built by
	# tools/make_ding_sounds.js, which also measures them: `--against=<project>`). Four
	# families, each with a take for a hit, for a head and for a kill; one of them is played.
	# Their files peak at -3 dB. A tone is heard through a shot far better than a noise, so
	# these levels put a ding well below the crack of any rifle and still far above its shot
	# where the ding sounds (the family that is played: 24 dB above the G36, which rings
	# longest, and 4 dB above the SVD at the least). Hardly any spread of pitch (a few cents,
	# so that two strikes on one rung are not the same strike twice): the ladder needs them
	# in tune.
	"ding_glas": [-8.0, 0.004, 1], "ding_glas_head": [-7.0, 0.004, 1], "ding_glas_kill": [-9.0, 0.003, 1],
	"ding_messing": [-6.0, 0.004, 1], "ding_messing_head": [-5.0, 0.004, 1], "ding_messing_kill": [-8.0, 0.003, 1],
	"ding_tink": [-4.5, 0.004, 1], "ding_tink_head": [-4.0, 0.004, 1], "ding_tink_kill": [-6.0, 0.003, 1],
	"ding_spiel": [-9.0, 0.004, 1], "ding_spiel_head": [-8.0, 0.004, 1], "ding_spiel_kill": [-9.0, 0.003, 1],
	"ding_classic": [-7.0, 0.004, 1], "ding_classic_head": [-6.0, 0.004, 1], "ding_classic_kill": [-7.0, 0.003, 1],
	# The second exploding infected going off: wet and low, in place of the Charger's bang.
	"boomer_burst": [0.0, 0.07, 2],
	# The Prowler: its call carries through walls and corridors, the rest is as loud as a Crusher.
	"prowler_call": [3.0, 0.04, 2], "prowler_growl": [-3.0, 0.08, 1], "prowler_strike": [0.0, 0.07, 1], "prowler_leap": [1.0, 0.06, 2],
	"prowler_pain": [1.0, 0.06, 1], "prowler_roar": [4.0, 0.03, 2], "prowler_death": [3.0, 0.03, 2],
	# The Crusher's shell (built by tools/make_crusher_sounds.js): the grinding that warns of
	# it, the blow with which it shuts, its breaking up - all three must carry through gunfire -
	# and the dull knock a shooter hears in place of the ding when his bullet lands on it.
	"crusher_shell_tell": [1.0, 0.03, 2], "crusher_shell_on": [3.0, 0.03, 2], "crusher_shell_off": [1.0, 0.04, 2], "hit_shell": [-4.0, 0.07, 1],
	# The melee weapons' blows (tools/make_melee_sounds.js): a heavy blunt one is felt as much
	# as heard, a blade bites and tears; a heavy weapon is heard coming round.
	"melee_heavy": [3.0, 0.05, 2], "melee_blade": [1.0, 0.06, 2], "swing_heavy": [-7.0, 0.05, 1]
}
## Synthesised stand-ins: [seconds, sample rate]. Sounds without one borrow another's.
const SPECS := {
	"shot": [0.18, 22050], "p90": [0.18, 22050], "click": [0.18, 22050],
	"hurt": [0.18, 22050], "step_wood": [0.18, 22050], "wave": [1.1, 22050], "buy": [0.4, 22050],
	"hit": [0.18, 22050], "pickup": [0.3, 22050], "radio": [0.32, 22050],
	"explosion": [1.3, 11025], "pop": [0.55, 22050], "fuse": [0.55, 22050], "squish": [0.32, 22050],
	"thud": [0.35, 11025], "swipe": [0.25, 22050], "hiss": [1.6, 22050],
	"growl": [0.95, 16000], "gurgle": [0.8, 16000], "screech": [0.7, 22050], "roar": [1.7, 11025],
	"thunder": [3.2, 11025], "wind": [4.0, 11025], "rain": [3.0, 22050],
	# ring: the ears after a flashbang. glitch: a radio channel that somebody has got into.
	"ring": [3.4, 22050], "glitch": [0.34, 22050]
}
const STAND_INS := {
	"push_swing": "swipe", "push_hit": "thud", "push_male": "hurt", "push_female": "hurt", "fire_zombie": "growl",
	"bear_roar": "roar", "bear_growl": "growl", "bear_attack": "roar", "bear_death": "roar", "bio_screech": "screech", "bio_growl": "growl", "bio_death": "roar",
	"heli_fail": "wind", "heli_crash": "explosion", "lightning_strike": "explosion", "lamp_break": "hit",
	"badger": "p90", "mag_out": "click", "mag_in": "click", "bolt": "click", "equip": "click",
	"step_grass": "step_wood", "headshot": "hit", "clear": "buy", "shutter_open": "thud", "shutter_close": "thud",
	"growl_female": "growl", "pain": "growl", "death": "growl",
	"shotgun": "shot", "autoshotgun": "shot", "shotgun_pump": "click", "shell_in": "click", "bot_hurt_male": "hurt", "bot_hurt_female": "hurt",
	"ump": "shot", "ump_sil": "p90", "ak": "shot", "ak_sil": "p90", "mg": "shot", "pistol": "p90", "revolver": "shot", "sniper": "shot", "launcher": "thud", "minigun": "p90", "minigun_spin": "wind", "heli": "wind", "beep": "radio",
	"mg2": "shot",
	"gore_burst": "squish", "splat": "squish", "gib": "squish", "headpop": "pop", "bodyfall": "thud",
	"dog_growl": "growl", "dog_bark": "growl", "dog_bite": "squish", "dog_death": "growl", "dog_howl": "screech",
	"striker_attack": "screech", "striker_death": "screech", "striker_idle": "screech",
	"charger_roar": "gurgle", "crusher_pain": "roar", "crusher_attack": "roar", "crusher_death": "roar",
	"prowler_call": "screech", "prowler_growl": "growl", "prowler_strike": "growl", "prowler_leap": "screech", "prowler_pain": "screech", "prowler_roar": "roar", "prowler_death": "roar",
	"attack": "growl", "moan": "growl", "death_female": "growl", "pain_female": "growl",
	"melee": "thud", "molotov": "pop", "fire": "hiss", "flamer": "hiss", "m14": "shot", "svd": "shot", "fifty": "shot", "nitro": "shot", "syringe": "click", "g36": "shot", "g36_sil": "p90",
	"g36_mag_out": "click", "g36_mag_in": "click", "g36_bolt": "click",
	"mp7": "p90", "mp7_sil": "p90", "hornet": "p90", "hornet_sil": "p90", "brass": "click",
	"wirbel": "shot", "wirbel_sil": "p90", "falke": "shot", "falke_sil": "p90",
	"board_creak": "thud", "board_pop": "thud", "board_nail": "thud", "board_bang": "thud", "board_break": "thud",
	"harvester_reel": "wind", "harvester_crash": "thud", "harvester_clang": "thud", "harvester_mow": "hit", "truck_horn": "click", "truck_hydraulic": "wind",
	"m32_open": "click", "m32_shell": "click", "m32_close": "click", "m32_turn": "click", "shell_flight": "wind",
	"soldat_body": "hit", "soldat_head": "hit", "soldat_kill": "squish",
	"hit_body": "hit", "hit_head": "hit", "hit_kill": "squish", "boomer_burst": "squish",
	"ding_glas": "hit", "ding_glas_head": "hit", "ding_glas_kill": "hit", "ding_messing": "hit", "ding_messing_head": "hit", "ding_messing_kill": "hit",
	"ding_tink": "hit", "ding_tink_head": "hit", "ding_tink_kill": "hit", "ding_spiel": "hit", "ding_spiel_head": "hit", "ding_spiel_kill": "hit",
	"crusher_shell_tell": "hiss", "crusher_shell_on": "thud", "crusher_shell_off": "pop", "hit_shell": "hit",
	"melee_heavy": "thud", "melee_blade": "squish", "swing_heavy": "swipe"
}

## What the settings can turn up and down, and how loud each is to begin with (0 to 1):
## everything, the music, the sounds of the world, voices and radio, and (v1.00, Henry)
## Coleman, who has a bus of his own under "Voice".
const VOLUMES := {"Master": 1.0, "Music": 0.6, "SFX": 1.0, "Voice": 1.0, "Coleman": 1.0}
## How much lower the voice on a taken-over radio channel speaks (see play_voice).
const FAKE_PITCH := 0.955
## The answer to a hit (see confirm_hit). HIT_FLOOR: the least seconds between two ticks,
## so that a fast gun does not turn them into one noise (the minigun fires every 0.05 s:
## every other hit of it is answered). KILL_FLOOR: the same for the answer to a kill - a
## blast of shot that fells three is one kill to the ear. KILL_WINDOW: how long after a
## hit of his a guest's kill still counts as that bullet's. KILL_DUCK: how far the tick
## steps back (dB) under the answer to a kill.
## DRY: sounds that are played without the reverb of the world (straight on the bus the
## settings call "SFX"): the answers to a hit are the shooter's, not the yard's. (Every
## ding is one of them too, see _start.)
const DRY := ["hit_body", "hit_head", "hit_kill", "hit_shell", "soldat_body", "soldat_head", "soldat_kill"]
## The hitmarker: a dry click for a hit, brighter for a head, a short double-click for a
## kill. Soldiers have the same marker over a quiet physical impact. Custom files still
## come first for infected (OWN_HITS). DING names the family that is played:
## "ding_glas" (crystal, the clearest), "ding_messing" (a small brass bell), "ding_tink"
## (dry steel, the shortest) or "ding_spiel" (a glockenspiel, the roundest). All four are
## in assets/sounds, each with takes for a head ("_head") and for a kill ("_kill"); to
## hear another one in the game, change this line and nothing else.
const DING := "ding_classic"
## The ladder: dings that follow each other quickly climb, hit by hit, by these semitones
## above the first, and stay on the last rung while the hits go on. LADDER_PAUSE: the
## seconds without a hit after which the next one starts at the bottom again. A kill ends
## the climb as well: its answer is the chord the climb comes to rest on (see confirm_kill).
const LADDER := [0, 1, 2, 3, 4]
const LADDER_PAUSE := 0.65
const HIT_FLOOR := 0.055
const KILL_FLOOR := 0.09
const KILL_WINDOW := 0.7
const KILL_DUCK := -2.0
## Hit sounds of the player's own choosing. They are no part of the game and of its
## repository: if these files lie in the project folder, a bullet of his that hits an
## infected is answered with one of them instead of hit_body / hit_head (soldiers keep
## the game's own answer). OWN_LEVEL: their volume in dB.
const OWN_HITS := ["res://CombatArms_Zombie_Treffersounds/2_Treffer_Ding/MULTIDING1.wav", "res://CombatArms_Zombie_Treffersounds/2_Treffer_Ding/MULTIDING2.wav"]
const OWN_LEVEL := -8.0

var clips: Dictionary = {}
var recorded: Dictionary = {}
var last_variant: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var spatial: Array[AudioStreamPlayer3D] = []
var menu_voice: AudioStreamPlayer
var ambience: AudioStreamPlayer
var rain_db := 0.0
var wind_db := 0.0
var rain: AudioStreamPlayer
## No rain is heard (the test room by daylight).
var dry := false
var weather_filter: AudioEffectLowPassFilter
var room: AudioEffectReverb
var sheltered := false
var rng := RandomNumberGenerator.new()
## While set, nothing new is played (the warm-up at start shows effects without sound).
var hush := false
var radio_voice: AudioStreamPlayer
## Where the line on a taken-over channel still breaks up: [second, kind] in order; the
## seconds since it began; and how long until a break is over.
var breaks: Array = []
var fake_clock := 0.0
var mend_left := 0.0
## Recorded lines that were already played: path -> stream.
var speech: Dictionary = {}
## The answers to hits: when a bullet of this player last landed, when a tick and when the
## answer to a kill was last heard (seconds since the game started), and how often each
## has been played (the checks count them).
var hit_landed := -10.0
var hit_heard := -10.0
var kill_heard := -10.0
var answers := {"hit_body": 0, "hit_head": 0, "hit_kill": 0, "ding": 0, "ding_head": 0, "ding_kill": 0}
## The ladder (see LADDER): the rung of the last ding and when it was heard; and whether
## the last hit was answered with a ding (then its kill is, too).
var ladder_step := 0
var ladder_at := -10.0
var dinged := false
## How often a hit was answered with the dull knock (see confirm_dull).
var dulls := 0
## The player's own hit sounds that were found (see OWN_HITS), looked for once.
var own_hits: Array = []
var own_asked := false
var own_last := -1

func _ready() -> void:
	rng.seed = 707
	# The buses the settings reach. They come first: a bus can only send to one before it.
	for title in ["SFX", "Music", "Voice", "Coleman"]:
		if AudioServer.get_bus_index(title) < 0:
			var bus := AudioServer.bus_count
			AudioServer.add_bus()
			AudioServer.set_bus_name(bus, title)
			AudioServer.set_bus_send(bus, "Voice" if title == "Coleman" else "Master")
	for title in VOLUMES:
		set_volume(title, float(VOLUMES[title]))
	# A blast, gunfire and voices at once add up to more than the output can carry: a
	# limiter on everything turns the rest down for that moment instead of distorting.
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	# Rain and wind run through a low-pass so they sound muffled indoors; everything in
	# the world shares a touch of reverb that tightens inside the house.
	weather_filter = AudioServer.get_bus_effect(_bus("Weather", AudioEffectLowPassFilter.new()), 0) as AudioEffectLowPassFilter
	weather_filter.cutoff_hz = 9000
	_radio_bus(RADIO, "Voice")
	_radio_bus(RADIO_COLEMAN, "Coleman")
	room = AudioServer.get_bus_effect(_bus("Field", AudioEffectReverb.new()), 0) as AudioEffectReverb
	room.dry = 1.0
	room.wet = 0.08
	room.hipass = 0.25
	room.spread = 0.8
	for kind in MIX:
		clips[kind] = _load(kind)
	for i in range(18):
		var voice := AudioStreamPlayer.new()
		voice.bus = "Field"
		add_child(voice)
		voices.append(voice)
	for i in range(18):
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 5.0
		voice.max_distance = 70.0
		voice.max_db = 4.0
		voice.attenuation_filter_cutoff_hz = 9000
		voice.bus = "Field"
		add_child(voice)
		spatial.append(voice)
	# Purchases happen while the match is paused, so the menu needs a voice of its own.
	menu_voice = AudioStreamPlayer.new()
	menu_voice.process_mode = Node.PROCESS_MODE_ALWAYS
	menu_voice.bus = "SFX"
	add_child(menu_voice)
	ambience = _loop("wind", -16.0)
	rain = _loop("rain", -9.0)

## (v0.95, Henry: "Coleman needs his filter - he talks to you as if he stood beside you")
## What comes over the radio sounds like a radio: the recordings are clean, so the bus RADIO
## (under "Voice", whose volume the settings set) cuts the deep and the high end away, drives
## it a little and squeezes it. Every radio line goes through it (play_voice), and so does a
## line said in person that is heard from far off (radio_at).
const RADIO := "Radio"
## Coleman's: the same filters, but under his own bus - his volume comes after the
## compressor, which would otherwise take back what the settings turn down.
const RADIO_COLEMAN := "RadioColeman"
func _radio_bus(title: String, under: String) -> void:
	if AudioServer.get_bus_index(title) >= 0:
		return
	var bus := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus, title)
	AudioServer.set_bus_send(bus, under)
	# (Henry: too quiet at first - the band takes energy away, the compressor squeezed the
	# loud syllables down: the bus and the compressor's gain make it up, so that a radio line is
	# as loud as one said beside the player.)
	AudioServer.set_bus_volume_db(bus, 2.0)
	var low := AudioEffectHighPassFilter.new()
	low.cutoff_hz = 380.0
	AudioServer.add_bus_effect(bus, low)
	var high := AudioEffectLowPassFilter.new()
	high.cutoff_hz = 3200.0
	AudioServer.add_bus_effect(bus, high)
	var grit := AudioEffectDistortion.new()
	grit.mode = AudioEffectDistortion.MODE_CLIP
	grit.pre_gain = 4.0
	grit.drive = 0.22
	grit.post_gain = -4.0
	AudioServer.add_bus_effect(bus, grit)
	var squeeze := AudioEffectCompressor.new()
	squeeze.threshold = -16.0
	squeeze.ratio = 3.0
	squeeze.gain = 7.0
	AudioServer.add_bus_effect(bus, squeeze)

## A line said in person, heard over the radio because the one who says it stands far off
## (HiveDirector._voice): through RADIO, with the click of the channel. Returns its length.
var far_voice: AudioStreamPlayer
func radio_at(path: String) -> float:
	if hush:
		return 0.0
	if far_voice == null:
		far_voice = AudioStreamPlayer.new()
		far_voice.bus = RADIO
		add_child(far_voice)
	far_voice.stream = _speech(path)
	far_voice.volume_db = 3.0
	far_voice.play()
	play_sound("radio", -6.0)
	return far_voice.stream.get_length()

func _bus(title: String, effect: AudioEffect) -> int:
	var bus := AudioServer.get_bus_index(title)
	if bus < 0:
		bus = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(bus, title)
		AudioServer.set_bus_send(bus, "SFX")
		AudioServer.add_bus_effect(bus, effect)
	return bus

## Collects "<kind>.wav" or the numbered variants "<kind>_1.wav", "<kind>_2.wav", …
func _load(kind: String) -> Array:
	var found: Array = []
	if ResourceLoader.exists(FOLDER + kind + ".wav"):
		found.append(load(FOLDER + kind + ".wav"))
	else:
		var number := 1
		while ResourceLoader.exists("%s%s_%d.wav" % [FOLDER, kind, number]):
			found.append(load("%s%s_%d.wav" % [FOLDER, kind, number]))
			number += 1
	recorded[kind] = not found.is_empty()
	if found.is_empty():
		found.append(_synth(str(STAND_INS.get(kind, kind))))
	return found

func _loop(kind: String, volume: float) -> AudioStreamPlayer:
	var stream := clips[kind][0] as AudioStreamWAV
	if stream.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume
	player.bus = "Weather"
	add_child(player)
	player.play()
	return player

func _synth(kind: String) -> AudioStreamWAV:
	var duration: float = SPECS[kind][0]
	var rate: int = SPECS[kind][1]
	var count := int(duration * rate)
	var looped := kind in ["wind", "rain"]
	var samples := PackedFloat32Array()
	samples.resize(count)
	var soft := 0.0
	var slow := 0.0
	var phase := 0.0
	for i in range(count):
		var t := float(i) / rate
		var life := t / duration
		var noise := rng.randf_range(-1, 1)
		soft = soft * 0.9 + noise * 0.1
		slow = slow * 0.985 + noise * 0.015
		var value := 0.0
		match kind:
			"shot": value = (noise * 0.63 + sin(t * TAU * (95 - t * 210)) * 0.37) * exp(-t * 36)
			"p90": value = (noise * 0.70 + sin(t * TAU * (145 - t * 180)) * 0.30) * exp(-t * 46)
			"click": value = noise * exp(-t * 150) * 0.55
			"step_wood": value = (soft * 1.5 + sin(t * TAU * 65) * 0.2) * exp(-t * 30)
			"hurt": value = (soft * 1.5 + sin(t * TAU * 75) * 0.35) * exp(-t * 16)
			"wave": value = (sin(t * TAU * 180) + sin(t * TAU * 240)) * 0.22 * sin(PI * life)
			"buy": value = sin(t * TAU * (660 if t < 0.18 else 880)) * sin(PI * life) * 0.35
			"hit": value = noise * exp(-t * 65) * 0.3
			"pickup": value = sin(t * TAU * (880 if t < 0.12 else 1320)) * sin(PI * life) * 0.3
			"radio": value = (sin(t * TAU * 1250) * (1.0 if fmod(t, 0.16) < 0.07 else 0.0) * 0.25 + noise * 0.07) * sin(PI * life)
			"explosion": value = soft * 3.2 * exp(-t * 3.2) + sin(t * TAU * (58 - 20 * t)) * 0.8 * exp(-t * 4.5) + noise * exp(-t * 40) * 0.8
			"pop": value = noise * exp(-t * 22) * 0.9 + sin(t * TAU * (190 - 170 * t)) * 0.6 * exp(-t * 9) + soft * 1.5 * exp(-t * 7)
			"fuse":
				phase += TAU * (500 + 1900 * life * life) / rate
				value = (sin(phase) * 0.45 + noise * 0.25 * life) * (0.6 + 0.4 * sin(t * TAU * 40)) * minf(1.0, t * 30)
			"squish": value = soft * 3.0 * exp(-t * 14) * (1.0 + sin(t * TAU * 45))
			"thud": value = sin(t * TAU * (62 - 60 * t)) * exp(-t * 11) + slow * 5.0 * exp(-t * 16)
			"swipe": value = soft * 2.6 * sin(PI * life) * (0.4 + life)
			"hiss": value = (noise - soft * 2.0) * 0.4 * exp(-t * 1.6) * minf(1.0, t * 20)
			"growl":
				phase += TAU * (82 + 18 * sin(t * TAU * 3.1)) / rate
				value = (sin(phase) + 0.5 * sin(phase * 2) + 0.33 * sin(phase * 3) + 0.2 * sin(phase * 5)) * 0.32 + soft * 1.1
				value *= (0.6 + 0.4 * sin(t * TAU * 23)) * pow(sin(PI * life), 0.7) * 0.8
			"gurgle":
				phase += TAU * (60 + 25 * sin(t * TAU * 7)) / rate
				value = (sin(phase) + 0.5 * sin(phase * 2) + 0.3 * sin(phase * 4)) * 0.35 + soft * 1.4
				value *= (0.5 + 0.5 * sin(t * TAU * 14)) * pow(sin(PI * life), 0.7) * 0.8
			"screech":
				phase += TAU * (950 + 600 * life + 120 * sin(t * TAU * 31)) / rate
				value = (sin(phase) + 0.4 * sin(phase * 2) + noise * 0.25) * 0.4 * sin(PI * life)
			"roar":
				phase += TAU * (52 + 16 * sin(t * TAU * 1.3)) / rate
				for harmonic in range(1, 7):
					value += sin(phase * harmonic) / harmonic
				value = (value * 0.3 + slow * 4.0) * (0.65 + 0.35 * sin(t * TAU * 17)) * minf(1.0, t * 8) * exp(-t * 1.1)
			"thunder": value = slow * 7.0 * exp(-t * 1.1) * (0.6 + 0.4 * sin(t * TAU * 2.3 + sin(t * 5.0))) * minf(1.0, t * 6) + noise * exp(-t * 9) * 0.2
			"wind": value = slow * 4.5 * (0.6 + 0.15 * sin(t * TAU / duration))
			"rain": value = (noise * 0.5 - soft * 0.9) * (0.5 + slow * 2.5)
			"ring": value = (sin(t * TAU * 3150.0) * 0.5 + sin(t * TAU * 4420.0) * 0.25 + sin(t * TAU * 2380.0) * 0.12) * minf(1.0, t * 40.0) * exp(-t * 1.25) * 0.5
			"glitch":
				# Squares of jumping pitch, chopped: a burst of data where a voice should be.
				var step := int(t * 46.0)
				var tone := 380.0 + 1900.0 * absf(sin(step * 12.9898) * 43758.5453 - floorf(sin(step * 12.9898) * 43758.5453))
				value = (signf(sin(t * TAU * tone)) * 0.32 + noise * 0.12) * (1.0 if step % 3 != 1 else 0.0) * minf(1.0, t * 80.0) * minf(1.0, (duration - t) * 60.0)
		samples[i] = value
	if looped:
		# Blend the tail into the head so the loop has no seam.
		var overlap := int(0.3 * rate)
		count -= overlap
		for i in range(overlap):
			var blend := float(i) / overlap
			samples[i] = samples[i] * blend + samples[count + i] * (1.0 - blend)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var value := samples[i]
		if not looped:
			# A short fade prevents edge clicks.
			var t := float(i) / rate
			value *= minf(1, t * 600) * minf(1, (duration - t) * 100)
		bytes.encode_s16(i * 2, int(clampf(value, -1, 1) * 9000))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = rate
	clip.data = bytes
	return clip

## Next variant of a sound; never the same one twice in a row.
func _pick(kind: String) -> AudioStream:
	var options: Array = clips[kind]
	if options.size() == 1:
		return options[0]
	var index := rng.randi() % options.size()
	if index == int(last_variant.get(kind, -1)):
		index = (index + 1) % options.size()
	last_variant[kind] = index
	return options[index]

## A free voice, or the least important one that is no more important than the new sound.
func _claim(pool: Array, priority: int) -> Node:
	var now := Time.get_ticks_msec()
	var best: Node = null
	var best_rank := INF
	for voice in pool:
		if not voice.playing:
			return voice
		var rank: float = float(voice.get_meta("priority", 0)) * 1.0e12 + float(voice.get_meta("started", now))
		if rank < best_rank:
			best_rank = rank
			best = voice
	if best != null and int(best.get_meta("priority", 0)) > priority:
		return null
	return best

## How loud a bus of VOLUMES is set, 0 to 1.
func volume(title: String) -> float:
	var bus := AudioServer.get_bus_index(title)
	if bus < 0 or AudioServer.is_bus_mute(bus):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(bus))

func set_volume(title: String, value: float) -> void:
	var bus := AudioServer.get_bus_index(title)
	if bus < 0:
		return
	AudioServer.set_bus_mute(bus, value <= 0.004)
	AudioServer.set_bus_volume_db(bus, linear_to_db(clampf(value, 0.004, 1.0)))

func _start(voice: Node, kind: String, volume: float, pitch: float) -> void:
	# A voice of the world may have spoken a recorded line last. (What is no sound of the
	# world skips its reverb, which would hang an echo on every tick.)
	if voice != menu_voice:
		voice.bus = "SFX" if DRY.has(kind) or kind.begins_with("ding_") else "Field"
	var mix: Array = MIX[kind]
	voice.stream = _pick(kind)
	voice.volume_db = float(mix[0]) + volume
	voice.pitch_scale = pitch * (1.0 + rng.randf_range(-1.0, 1.0) * float(mix[1]))
	voice.set_meta("priority", int(mix[2]))
	voice.set_meta("started", Time.get_ticks_msec())
	voice.play()

## `volume` is an offset in dB on top of the sound's level in the mix.
func _inside_simulation() -> bool:
	var owner_game := get_parent()
	return owner_game != null and "music" in owner_game and owner_game.music is MusicDirector and owner_game.music.in_tokyo()

func play_sound(kind: String, volume: float = 0.0, pitch: float = 1.0) -> void:
	if kind in ["glitch", "beep", "radio"] and _inside_simulation():
		return
	if hush:
		return
	var voice := _claim(voices, int(MIX[kind][2]))
	if voice != null:
		_start(voice, kind, volume, pitch)

## A bullet of the player of this machine has hit an enemy, and he hears it. It does not
## come from where the enemy stands - it is the shooter's confirmation, and nobody else
## gets it. One call per shot, however many pellets landed. `killed`: the hit felled
## somebody, and the fuller answer comes on top.
## `infected`: what was hit is no soldier. A soldier is answered with the blow on his vest or
## his helmet (soldat_body, soldat_head); an infected with a ding (see DING) - or with the
## player's own files, where he has some (see OWN_HITS).
func confirm_hit(headshot: bool, killed: bool = false, infected: bool = false) -> void:
	if hush:
		return
	var now := Time.get_ticks_msec() * 0.001
	hit_landed = now
	if now - hit_heard >= HIT_FLOOR:
		hit_heard = now
		var kind := "hit_head" if headshot else "hit_body"
		answers[kind] += 1
		var level := KILL_DUCK if killed else 0.0
		dinged = false
		if not infected:
			play_sound("soldat_head" if headshot else "soldat_body", level)
		elif not _own_hit(level):
			_ding(headshot, level, now)
	on_soldier = not infected
	if killed:
		confirm_kill()

## The last hit of this player was on a soldier.
var on_soldier := false

## A bullet of the player of this machine has landed on what it hardly gets through (the
## Crusher's shell): a dull knock in place of the ding - he hears that the shot is wasted.
## It breaks the ladder of the dings, and it keeps their pace.
func confirm_dull() -> void:
	if hush:
		return
	var now := Time.get_ticks_msec() * 0.001
	hit_landed = now
	if now - hit_heard < HIT_FLOOR:
		return
	hit_heard = now
	dinged = false
	ladder_at = -10.0
	dulls += 1
	play_sound("hit_shell")

## The ding for a hit on an infected: a bell struck once, or twice and higher for a head.
## One rung higher than the ding before if that was only a moment ago (see LADDER).
func _ding(headshot: bool, volume: float, now: float) -> void:
	ladder_step = mini(ladder_step + 1, LADDER.size() - 1) if now - ladder_at <= LADDER_PAUSE else 0
	ladder_at = now
	dinged = true
	answers["ding_head" if headshot else "ding"] += 1
	play_sound(DING + ("_head" if headshot else ""), volume, rung())

## How much higher than written a ding on the rung that has been reached is played.
func rung() -> float:
	return pow(2.0, float(LADDER[ladder_step]) / 12.0)

## Plays one of the player's own hit sounds, not the same twice in a row; false if he
## has none.
func _own_hit(volume: float) -> bool:
	if not own_asked:
		own_asked = true
		for path in OWN_HITS:
			if ResourceLoader.exists(str(path)):
				var stream := load(str(path)) as AudioStream
				if stream != null:
					own_hits.append(stream)
	if own_hits.is_empty():
		return false
	var voice := _claim(voices, int(MIX["hit_body"][2]))
	if voice == null:
		return true
	var index := rng.randi() % own_hits.size()
	if own_hits.size() > 1 and index == own_last:
		index = (index + 1) % own_hits.size()
	own_last = index
	if voice != menu_voice:
		voice.bus = "SFX"
	voice.stream = own_hits[index]
	voice.volume_db = OWN_LEVEL + volume
	voice.pitch_scale = 1.0
	voice.set_meta("priority", int(MIX["hit_body"][2]))
	voice.set_meta("started", Time.get_ticks_msec())
	voice.play()
	return true

## The fuller answer to a kill. The host of a co-op match decides what a guest's hit
## does: the guest gets this when the kill is reported to him, if a bullet of his has
## only just landed (a kill by a grenade or by fire is not answered).
func confirm_kill() -> void:
	var now := Time.get_ticks_msec() * 0.001
	if hush or now - hit_landed > KILL_WINDOW or now - kill_heard < KILL_FLOOR:
		return
	kill_heard = now
	answers.hit_kill += 1
	if on_soldier:
		play_sound("soldat_kill")
	elif dinged:
		# A lower, rounder bell on the rung of the ding that killed: the octave below it and
		# its fifth. With the ding that makes a chord at rest - and the next climb begins at
		# the bottom.
		answers.ding_kill += 1
		play_sound(DING + "_kill", 0.0, rung())
		ladder_at = -10.0
	else:
		play_sound("hit_kill", -8.0)
		play_sound(DING + "_kill")

## (v0.80) A kill with a weapon whose skin has a sound of its own (WeaponSkins kill_sound):
## now and then that sound plays, never twice within a short time.
var skin_voice: AudioStreamPlayer
var skin_heard := -1000.0

func skin_kill(skin: String, forced: bool = false) -> bool:
	var path := str(WeaponSkins.SKINS.get(skin, {}).get("kill_sound", ""))
	if hush or path == "" or not ResourceLoader.exists(path):
		return false
	var now := Time.get_ticks_msec() * 0.001
	if not forced and (now - skin_heard < WeaponSkins.KILL_SOUND_PAUSE or rng.randf() >= WeaponSkins.KILL_SOUND_CHANCE):
		return false
	skin_heard = now
	if skin_voice == null:
		skin_voice = AudioStreamPlayer.new()
		skin_voice.bus = "SFX"
		skin_voice.volume_db = -3.0
		add_child(skin_voice)
	skin_voice.stream = _speech(path)
	skin_voice.play()
	return true

## Plays a sound at a place in the world so its direction and distance can be heard.
func play_at(kind: String, where: Vector3, volume: float = 0.0, pitch: float = 1.0) -> void:
	if hush:
		return
	var voice := _claim(spatial, int(MIX[kind][2])) as AudioStreamPlayer3D
	if voice != null:
		voice.position = where
		_start(voice, kind, volume, pitch)

## Plays a sound that travels with something in flight (a shell from the launcher).
func play_on(kind: String, target: Node3D, volume: float = 0.0) -> void:
	if hush:
		return
	var voice := AudioStreamPlayer3D.new()
	voice.unit_size = 4.0
	voice.max_distance = 50.0
	voice.attenuation_filter_cutoff_hz = 9000
	voice.bus = "Field"
	voice.stream = _pick(kind)
	voice.volume_db = float(MIX[kind][0]) + volume
	voice.pitch_scale = 1.0 + rng.randf_range(-1.0, 1.0) * float(MIX[kind][1])
	target.add_child(voice)
	voice.play()

func _speech(path: String) -> AudioStream:
	if not speech.has(path):
		_take_fetched()
	if not speech.has(path):
		speech[path] = load(path)
	return speech[path]

## (v0.93) The recorded lines are read from the disk in the background, long before anybody
## says them: loading one only when it was first said held the whole game for 10 to 65 ms
## (on a disk that a virus scanner watches) - the jolts in the middle of a fight, whenever a
## companion was hurt or a soldier called out. One thread of its own, at low priority, reads
## one file after the other (the shared worker threads stay free for the renderer): first the
## folders of this night's speakers, then the rest of assets/voice. What it has read is
## handed over in _process; a line that is wanted before that is loaded as before.
const VOICE_ROOT := "res://assets/voice/"
## False: no reading ahead (for measuring the difference: tools/perf_audit.gd --no-prefetch).
var prefetch_enabled := true
var fetch_thread: Thread
var fetch_lock := Mutex.new()
## Guarded by fetch_lock: the speakers to read first, what was read (path -> stream), stop.
var fetch_first: Array = []
var fetched: Dictionary = {}
var fetch_stop := false

func prefetch_voices(first: Array = []) -> void:
	# (Not in the checks without a screen: they run many short nights and quit at once.)
	if not prefetch_enabled or DisplayServer.get_name() == "headless":
		return
	fetch_lock.lock()
	fetch_first = first.duplicate()
	fetch_lock.unlock()
	if fetch_thread == null:
		fetch_thread = Thread.new()
		fetch_thread.start(_fetch_all, Thread.PRIORITY_LOW)

func _fetch_all() -> void:
	var folders: Array = []
	for name in ResourceLoader.list_directory(VOICE_ROOT):
		if name.ends_with("/"):
			folders.append(name.trim_suffix("/"))
	var done := {}
	while true:
		fetch_lock.lock()
		var order: Array = fetch_first + folders
		var stop := fetch_stop
		fetch_lock.unlock()
		if stop:
			return
		var next := ""
		for name in order:
			if folders.has(str(name)) and not done.has(str(name)):
				next = str(name)
				break
		if next == "":
			return
		done[next] = true
		var base := VOICE_ROOT + next + "/"
		for file in ResourceLoader.list_directory(base):
			if file.get_extension().to_lower() != "ogg":
				continue
			var stream := load(base + file) as AudioStream
			fetch_lock.lock()
			if stream != null:
				fetched[base + file] = stream
			stop = fetch_stop
			fetch_lock.unlock()
			if stop:
				return

## Takes over what the reading thread has finished.
func _take_fetched() -> void:
	if fetch_thread == null:
		return
	fetch_lock.lock()
	var ready := fetched
	fetched = {}
	fetch_lock.unlock()
	for path in ready:
		if not speech.has(path):
			speech[path] = ready[path]
		Radio.known[path] = true

func _stop_fetch() -> void:
	if fetch_thread != null:
		fetch_lock.lock()
		fetch_stop = true
		fetch_lock.unlock()
		fetch_thread.wait_to_finish()
		fetch_thread = null

## A recorded radio line. One at a time: a new line cuts off the one before. Returns its
## length in seconds. `fake`: the voice of somebody who sits on the channel and passes
## himself off as the speaker - a little lower, and it breaks up now and then.
func play_voice(path: String, fake: bool = false) -> float:
	if hush:
		return 0.0
	if radio_voice == null:
		radio_voice = AudioStreamPlayer.new()
		add_child(radio_voice)
	radio_voice.bus = RADIO_COLEMAN if path.contains("/coleman/") else RADIO
	radio_voice.stream = _speech(path)
	radio_voice.pitch_scale = FAKE_PITCH if fake else 1.0
	radio_voice.volume_db = 1.0
	radio_voice.play()
	var length := radio_voice.stream.get_length() / radio_voice.pitch_scale
	breaks.clear()
	if fake and not _inside_simulation():
		# Where the line breaks up: the first one early, so that nobody can miss it.
		var at := randf_range(0.5, 1.1)
		while at < length - 0.4:
			breaks.append([at, ["drop", "stutter", "sag"][rng.randi() % 3]])
			at += randf_range(1.3, 3.2)
	fake_clock = 0.0
	return length

## The voice on a taken-over channel breaks up: it drops out for a blink, says a syllable
## twice, or sags - and a burst of data is heard each time.
func _break_up(delta: float) -> void:
	if radio_voice == null or not radio_voice.playing:
		breaks.clear()
		return
	fake_clock += delta
	if mend_left > 0.0:
		mend_left -= delta
		if mend_left <= 0.0:
			radio_voice.volume_db = 1.0
			radio_voice.pitch_scale = FAKE_PITCH
	if breaks.is_empty() or fake_clock < float(breaks[0][0]):
		return
	var kind := str((breaks.pop_front() as Array)[1])
	play_sound("glitch", -7.0, randf_range(0.8, 1.3))
	match kind:
		"drop":
			radio_voice.volume_db = -60.0
			mend_left = randf_range(0.07, 0.13)
		"stutter":
			radio_voice.seek(maxf(0.0, radio_voice.get_playback_position() - randf_range(0.12, 0.2)))
		"sag":
			radio_voice.pitch_scale = FAKE_PITCH * 0.86
			mend_left = randf_range(0.16, 0.28)

## A recorded call of somebody who stands in the world. Returns its length in seconds, or
## 0 if no voice was free for it.
func speak_at(path: String, where: Vector3, volume: float = 0.0) -> float:
	if hush:
		return 0.0
	var voice := _claim(spatial, 1) as AudioStreamPlayer3D
	if voice == null:
		return 0.0
	voice.position = where
	voice.bus = "Voice"
	voice.stream = _speech(path)
	voice.volume_db = 1.0 + volume
	voice.pitch_scale = 1.0
	voice.set_meta("priority", 1)
	voice.set_meta("started", Time.get_ticks_msec())
	voice.play()
	return voice.stream.get_length()

## For menus: keeps playing while the match is paused.
func play_menu(kind: String, volume: float = 0.0) -> void:
	_start(menu_voice, kind, volume, 1.0)

# Room size, damping and wet mix. The running effect blends across thresholds.
const SPACES := {
	"barn": Vector3(0.61,0.54,0.14), "cellar": Vector3(0.34,0.39,0.17),
	"tunnel": Vector3(0.87,0.31,0.21), "labs": Vector3(0.53,0.36,0.15)
}
var acoustics := Vector3(0.8,0.35,0.07)

func set_shelter(indoors: bool, space: String = "") -> void:
	sheltered = indoors
	acoustics = SPACES.get(space,Vector3(0.3,0.65,0.11) if indoors else Vector3(0.8,0.35,0.07))

func _process(delta: float) -> void:
	_break_up(delta)
	if fetch_thread != null:
		_take_fetched()
	if weather_filter == null:
		return
	var blend := minf(1.0, delta * 3.0)
	weather_filter.cutoff_hz = lerpf(weather_filter.cutoff_hz, 1300.0 if sheltered else 9500.0, blend)
	rain.volume_db = lerpf(rain.volume_db, -80.0 if dry else float(MIX.rain[0]) + rain_db + (-7.0 if sheltered else 0.0), blend)
	ambience.volume_db = lerpf(ambience.volume_db, float(MIX.wind[0]) + wind_db + (-6.0 if sheltered else 0.0), blend)
	# A small boxy room inside, a wide open echo in the yard.
	room.room_size = lerpf(room.room_size, acoustics.x, blend)
	room.damping = lerpf(room.damping, acoustics.y, blend)
	room.wet = lerpf(room.wet, acoustics.z, blend)

func stop_all() -> void:
	for voice in voices:
		voice.stop()
		voice.stream = null
	for voice in spatial:
		voice.stop()
		voice.stream = null
	for loop in [ambience, rain, menu_voice]:
		if is_instance_valid(loop):
			loop.stop()
			loop.stream = null

func _exit_tree() -> void:
	_stop_fetch()
	stop_all()
