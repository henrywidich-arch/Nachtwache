extends Node3D
## Match state and all economy/round rules. Two modes: the story with its ten rounds and a
## real win state, and the endless night that goes on round after round until the squad
## falls (see mode). In both a round may bring a modifier (MODIFIERS).

## Who attacks in a plain round. Strikers join in round five, the Crusher closes the night.
## (Few Strikers, and not too many Chargers: a yard full of growths and blasts is no fun.)
## The mission director turns some rounds into hordes or mutant packs and adds tasks.
## (v1.00, Henry) Fewer Chargers, and more of the small ones that burst (Platzer).
## (Later that day: a third fewer Platzer and Rippers than at first; plain ones in their place.)
## (v1.02, Henry: the end was a crowd nobody could read.) The plain infected hardly grow in
## number any more; instead the mutants come, singly (Mutant.COUNTS, put in by begin_wave).
## (Later that day: some more plain ones again beside them, 18 instead of 13 in the last round.)
const ROUNDS := [
	{"mauler": 7, "charger": 1},
	{"mauler": 10, "charger": 1, "burster": 1},
	{"mauler": 12, "charger": 1, "burster": 2, "ripper": 1},
	{"mauler": 13, "charger": 2, "burster": 2, "ripper": 2, "healer": 1},
	{"mauler": 14, "charger": 2, "burster": 3, "striker": 1, "ripper": 2, "leech": 1, "healer": 1},
	{"mauler": 15, "charger": 2, "burster": 3, "striker": 1, "ripper": 2, "healer": 1, "crusher": 1},
	{"mauler": 16, "charger": 2, "burster": 3, "striker": 2, "ripper": 3, "leech": 1, "healer": 1},
	{"mauler": 16, "charger": 3, "burster": 3, "striker": 2, "ripper": 3, "healer": 2, "crusher": 1},
	{"mauler": 17, "charger": 3, "burster": 3, "striker": 2, "ripper": 3, "leech": 1, "healer": 2},
	{"mauler": 18, "charger": 3, "burster": 3, "striker": 2, "ripper": 3, "leech": 1, "healer": 2, "crusher": 1}
]
## Shares of the window's pixels the 3D picture can be drawn with (menu: 3D).
const RENDER_SCALES := [1.0, 0.85, 0.7, 0.6, 0.5, 0.4]
## A round begins only after the survivor deliberately holds the start key.
const WAVE_HOLD_SECONDS := 1.0
## What the end of a round gives back: health (all of it on normal difficulty; ammunition:
## see Survivor.ROUND_AMMO).
const ROUND_HEAL := 100.0
## Share of its price a weapon is worth when it is traded in for another.
const TRADE_IN := 0.5
## How far a flashbang thrown at the survivors blinds.
const BLIND_REACH := 16.0
## What is left of it for someone who has turned his back on it.
const BLIND_AWAY := 0.25
## How many shield bearers stand in the yard at once; one more comes as a plain soldier.
const SHIELD_LIMIT := 1
## The last round of a night with an end brings this share of what its table says.
const FINAL_SHARE := 0.8
## The operators Phantom, Havoc and Ghost (see Operator). In a night of the story as many
## of them come as the difficulty says, each in a round of his own and never two at once;
## OPERATOR_ROUNDS: the rounds for one, two and three of them (moved on by a round when a
## Crusher has that one, and never into the last). In the endless night one comes every
## few rounds from "first" on, two together from "two" on, all three from "three" on.
const OPERATOR_COUNT := {"easy": 1, "normal": 2, "hard": 3, "nightmare": 3}
const OPERATOR_ROUNDS := {1: [7], 2: [5, 9], 3: [3, 6, 9]}
const OPERATOR_ENDLESS := {"first": 5, "every": 4, "two": 13, "three": 25}
## How many attackers are in the yard at once, at the most: what a late round on normal
## difficulty comes to, and what no difficulty and no modifier gets past.
const MAX_ALIVE := 14
const ALIVE_LIMIT := 24
## The toughness of the infected (the rule "brood") up to which the yard takes the full
## crowd. Measured with the bot: 22 at once that take 1.8 times their health flow through
## the doors of the farm, 22 that take 2.2 times pile up in front of them. Where a level
## makes them tougher than this, fewer are let in at once (see alive_cap) - as many come
## in all as before, the round only lasts longer. (Thinning the crowd further - by the
## square of what each takes more - was tried too: then SCHWER presses less than NORMAL.)
const FULL_CROWD_BROOD := 1.8
## The endless mode past the end of ROUNDS: how much of the last round's numbers every
## further round adds.
const ENDLESS_GROWTH := 0.08
## The same for the plain infected: there the mutants do the growing.
const ENDLESS_HORDE := 0.04
## What a round can bring on top when modifiers are switched on. rules: factors on the
## night's rules for that round (Profile.DIFFICULTIES, and "health": what the enemies take;
## "loot": what a kill pays). from: the first round it may turn up in. A %s in the note
## stands for what the modifier turned up (PACKS).
const MODIFIERS := {
	"horde": {"label": "DOPPELTE HORDE", "note": "Doppelt so viele Angreifer.", "rules": {"horde": 2.0}, "from": 2},
	"pack": {"label": "RUDEL", "note": "Dreimal so viele %s wie sonst.", "from": 3},
	"fast": {"label": "HETZJAGD", "note": "Alle Gegner sind schneller.", "rules": {"pace": 1.22}, "from": 2},
	"tough": {"label": "ZÄHE BRUT", "note": "Alle Gegner halten die Hälfte mehr aus.", "rules": {"health": 1.5}, "from": 2},
	"strong": {"label": "BLUTRAUSCH", "note": "Jeder Treffer der Gegner tut mehr weh.", "rules": {"harm": 1.4}, "from": 2},
	"gas": {"label": "GIFTNACHT", "note": "Mehr Gas auf dem Hof, und es beißt schneller.", "rules": {"gas": 1.6}, "from": 2},
	"cru": {"label": "HELIX GREIFT EIN", "note": "Ein C.R.U.-Trupp kommt mitten in der Runde.", "from": 4},
	"boss": {"label": "SCHWERES KALIBER", "note": "Ein Crusher mischt sich unter die Horde.", "from": 5},
	"loot": {"label": "FETTE BEUTE", "note": "Abschüsse bringen doppelte Tokens, und es fällt mehr Nachschub.", "rules": {"loot": 2.0, "drops": 2.5}, "from": 2}
}
## The kinds a pack can be made of: what the note calls them, and the first round for each.
const PACKS := {"charger": ["Charger", 3], "burster": ["Platzer", 3], "ripper": ["Ripper", 3], "striker": ["Striker", 5]}
## Orders for the squad and how the HUD names them.
const ORDERS := {"follow": "FOLGT", "hold": "HÄLT", "free": "FREI"}
const ORDER_CALLS := {"follow": "BEI MIR BLEIBEN", "hold": "POSITION HALTEN", "free": "FREI BEWEGEN"}

var cabin: CabinMap
var player: Survivor
var hud: SurvivalHUD
var sounds: FieldAudio
var music: MusicDirector
var fx: CombatEffects
## Where bullets struck the walls (BulletHoles).
var holes: BulletHoles
## Empty cases thrown out of the weapons that have them (brass.gd).
var brass: BrassCasings
var preview_camera: Camera3D
var menu_light: SpotLight3D
var shop_camera: Camera3D
## Everyone the infected hunt: the player first, then teammates.
var survivors: Array[Node3D] = []
## Computer-controlled squad members; they join every solo match unless switched off.
var team: Array[Teammate] = []
var team_enabled := true
var mates: Node3D
var enemies: Node3D
var pickups: Node3D
## Thrown grenades and placed mines.
var ordnance: Node3D
var state := "menu"
var phase := "preparing"
var wave := 0
var credits := 120
## Shared income is replicated cumulatively; purchases and sales belong to each player.
var income_total := 0
var score := 0
var kills := 0
## What the player did besides kills tonight (Tally): the scoreboard shows it.
var tally := Tally.blank()
var elapsed := 0.0
var preparation_left := 12.0
var wave_hold := 0.0
var wave_start_sent := false
var wave_flashlight_pending := false
var spawn_queue: Array[String] = []
var remaining_to_spawn: int:
	get: return spawn_queue.size()
var alive_count := 0
var spawned_this_wave := 0
var spawn_left := 0.0
var last_spawn := -1
var boss: Infected
## What Helix sends against fire and against camping in the cellar.
var counters := Counters.new()
## (2026-12-13) What can happen on the farm in the middle of a round.
var farm_events: FarmEvents
## The boards of the farmhouse: prised off and nailed on by hand (v1.01).
var boards: FarmBoards
## What the Sporehost lets grow in doorways and on the floor.
var mycelium: Mycelium
## The operators on the field right now (see Operator), and the kinds that are still to
## come this night with the round each is due in: [[round, kind], ...].
var operators: Array = []
var operators_due: Array = []
## Off in the older automatic checks, which count what a round brings.
var operators_enabled := true
## The gap in the fence a C.R.U. squad is coming through, and how many have used it.
var cru_gate := -1
var cru_gate_uses := 0
var menu_time := 0.0
## True in automatic runs. Those never touch the player's saved profile, whoever sets it.
var check_mode := false:
	set(value):
		check_mode = value
		if value:
			profile.stored = false
## Link to the other player of a co-op match.
var net: NetLink
var next_net_id := 1
var next_pickup_id := 1
## Guest of a co-op match: how many infected the host still has to deal with.
var remote_remaining := 0
## Menu shown over a running co-op match ("pause" or "shop"); the match itself goes on.
var overlay := ""
## The list the weapon lockers showed last, kept while an equipment station of the second
## mission shows its own ("": no such station is open).
var locker_tab := ""
## Chosen difficulty, best runs and career totals.
var profile := Profile.new()
## "story": ten rounds and the way to Nadja. "endless": no story and no last round.
var mode := "story"
var endless: bool:
	get: return mode == "endless"
## Whether every round brings a modifier, the one of the running round ("" for none), what
## it turned up (the kind a pack is made of), and the one of the round before.
var modifiers_on := false
var modifier := ""
var modifier_arg := ""
var last_modifier := ""
## Difficulty of the running match and its rules (a row of Profile.DIFFICULTIES, changed
## for a round by its modifier).
var level := "normal"
var rules: Dictionary = Profile.DIFFICULTIES["normal"]
## What a level adds to the health of the infected (the rule "brood") counts. Off only in
## the checks of the rules, which count damage and kills against the health in
## Infected.TYPES; the bots and the co-op runs play real nights.
var brood_on := true
## What the whole squad did in this match, for the leaderboard.
var stats := {"kills": 0, "special_kills": 0, "cru_kills": 0, "revives": 0, "objectives": 0, "phantom": 0, "havoc": 0, "ghost": 0}
## Place of the last finished run on the leaderboard, 0 if it did not make the list.
var last_place := 0
var squad_order := "follow"
## The squad has said that the round's first infected are in sight; and the seconds until
## one of them says something into the quiet between two rounds (negative: nothing due).
var round_called := false
var idle_wait := -1.0
## She runs the weapon shop, stands behind its counter and hides under it during a round.
var shopkeeper: NpcVisual
## Radio lines wait their turn: [cue, seconds]. radio_busy counts down while one is heard.
var radio_queue: Array = []
var radio_busy := 0.0
## Who may call something out again at which tick (per speaker; the C.R.U. share one).
var bark_until: Dictionary = {}
## Until this tick the squad keeps its small talk to itself: a line of the mission's own
## dialogue is being said (the second mission). What cannot wait is called out all the same.
var talk_until := 0
const URGENT_CALLS := ["down", "grenade", "leech", "gas", "hurt", "leader_down", "thanks", "rescue", "frag", "molotov", "heal"]
## The squad's own calls are few: after any of them the whole squad keeps quiet for
## SQUAD_QUIET seconds, each member says something of his own at most every MATE_QUIET
## seconds, and the same thing again only after CALL_REST (or CALL_REST_DEFAULT) seconds.
## What cannot wait (URGENT_CALLS) is only held back by a voice still speaking.
const SQUAD_QUIET := 9.0
const MATE_QUIET := 20.0
const HIVE_QUIET := 1.6
const CALL_REST_DEFAULT := 30.0
const CALL_REST := {
	"kill": 60.0, "big_kill": 45.0, "multi_kill": 45.0, "reload": 45.0, "low_ammo": 40.0,
	"round": 90.0, "special": 35.0, "medic": 35.0, "cru": 40.0, "shield": 40.0,
	"arms_up": 120.0, "idle": 90.0, "mate_rescue": 25.0, "praise": 40.0,
}
## A kill of the survivor's that is worth a word to whoever of the squad stands within
## PRAISE_REACH of him: how often a shot to the head is, how often one of the special
## infected brought down, and the seconds until the squad says such a thing again.
const PRAISE_HEAD := 0.2
const PRAISE_SPECIAL := 0.55
const PRAISE_REACH := 14.0
const PRAISE_PAUSE := 35.0
## Until this moment (in milliseconds) [E] does nothing: the presses that shake off a
## Leech must not go on to open the shop next to it.
var interact_blocked_until := 0
## Plans the rounds and runs their tasks.
var mission: MissionDirector
## The crates of throwables to be found (GrenadeFinds).
var finds: GrenadeFinds
## The weapon crates (the town's, the endless night's), and the choice of one in three that a
## weapon find is on every map (WeaponFinds).
var weapon_finds: WeaponFinds
## (v1.00) Vests, gear, supply crates and data capsules to be found (GearFinds), and what
## the player's character and his gear can do (SurvivorKit).
var drops: GearFinds
var kit: SurvivorKit
## DIENSTMARKEN found in this run, and what its end gave: {marks, why}, and a piece of gear ("").
var marks_found := 0
var last_pay: Dictionary = {}
var gear_won := ""
## The thread through the night: clues, the hack module, the lab, Nadja, the way out.
var story: StoryDirector
## Gas that comes and goes in the yard and in the house.
var gas: GasField
## Fire on the ground, from Molotov cocktails.
var fire: FireField
var heal: HealField
## (v0.79) Medpacks set down on the floor (MedpackField), crates and the locker (Rewards).
var medpacks: MedpackField
var rewards := Rewards.new()
## Whether the night just ended gave a crate (the end screen says so).
var crate_won := false
## (v0.88) The crates this night gave (their tiers): a won mission's, and the endless
## night's for the time survived (endless_crates).
var crates_won: Array[String] = []
var endless_steps := 0
## True while a blast is being worked out: a shield does not stop that.
## (Also set for a bullet that goes through a shield.)
var blasting := false
## While the player's shot is being worked out: the share of what a soldier's armour stops
## that it still stops against the weapon that fired (see Survivor.WEAPONS, armour).
var piercing := 1.0
## The player's abilities (see Skills).
var skills := Skills.new()
var interaction_outline: Node3D
var show_fps := false
## What the shop has done for the squad this night: the level of each upgrade
## (Survivor.GOODS), and what a level is worth.
var squad_levels := {"squad_armor": 0, "squad_ammo": 0}
## Helping somebody up by hand - a companion or a co-op partner - takes holding [E] at
## his side for this long. Letting go or walking away starts it over.
const REVIVE_SECONDS := 2.2
## Seconds [E] has been held at the side of a co-op partner who is down, and how long
## until that counts as let go.
var partner_lift := 0.0
var partner_lift_held := 0.0
## How often one of the companions has gone down in this night (the bots report it).
var squad_downs := 0
## The companions: how far their weapons have improved by themselves (the step that was
## last told on the HUD), and the time of the night (elapsed) before which none of them
## throws again or opens another heal field. How often they did either, for the bots.
var squad_arms := 0
var squad_throw_ready := 0.0
var squad_treat_ready := 0.0
var squad_throws := 0
var squad_treats := 0
const SQUAD_HEALTH := 0.3
const SQUAD_DAMAGE := 0.2
## What the last finished night earned: {xp, level, raised} (see finish).
var last_gain: Dictionary = {}
## The round in which the Medic was last called out.
var medic_round := 0
## What Coleman has already said once this night.
var told: Dictionary = {}
## Share of the window's pixels the 3D picture is drawn with; the HUD is not affected.
var render_scale := 1.0
## Automatic checks run without the story unless one of them asks for it.
var story_in_checks := false
## Set by checks that want the story but not the cutscene at the start.
var intro_skipped := false
## Ring on the floor where the squad was told to hold.
var hold_marker: MeshInstance3D
## (v0.95) Somebody a riddle of a room has the squad bring through it (PuzzleDissection):
## helped up like the squad when down.
var escorted: Teammate
## The test room (see Sandbox): a match without rounds for trying things out.
var sandbox: Sandbox
## (v0.96) The test room's planner (F3): markers and arrows on a map, kept in planung/.
const PLAN_BOARD := preload("res://scripts/plan_board.gd")
var planner: Node
## The second mission (see HiveDirector), and the two maps: the farm, and the villa with
## what lies under it (built when it is first asked for, kept from then on). Only the one
## that is played on is in the world.
var hive: HiveDirector
## The small talk of the two companions (SquadBanter).
var banter: SquadBanter
## The way to the goal on the ground, shown with the middle mouse button.
var path_guide: PathGuide
var farm: CabinMap
var hive_map: HiveMap
## The third map, Appenweier (built the first time it is played; see its script).
const APPENWEIER := preload("res://scripts/appenweier_map.gd")
## The night a visit of the test room is built with ({}: the showcase; the picture run of
## the areas sets another with --areas-night=all).
var visit_night: Dictionary = {}

func _ready() -> void:
	_configure_input()
	cabin = $Waldposten
	farm = cabin
	kit = SurvivorKit.new()
	kit.name = "Kit"
	kit.game = self
	add_child(kit)
	drops = GearFinds.new()
	drops.name = "GearFinds"
	drops.game = self
	add_child(drops)
	enemies = Node3D.new()
	enemies.name = "Infected"
	add_child(enemies)
	pickups = Node3D.new()
	pickups.name = "Pickups"
	add_child(pickups)
	mates = Node3D.new()
	mates.name = "Team"
	add_child(mates)
	ordnance = Node3D.new()
	ordnance.name = "Ordnance"
	add_child(ordnance)
	net = NetLink.new()
	net.name = "Net"
	net.game = self
	add_child(net)
	sounds = FieldAudio.new()
	sounds.name = "Audio"
	add_child(sounds)
	music = MusicDirector.new()
	music.name = "Music"
	music.game = self
	add_child(music)
	fx = CombatEffects.new()
	fx.name = "Effects"
	fx.game = self
	add_child(fx)
	holes = BulletHoles.new()
	holes.game = self
	add_child(holes)
	brass = BrassCasings.new()
	brass.name = "Brass"
	brass.game = self
	add_child(brass)
	shopkeeper = NpcVisual.new()
	shopkeeper.name = "Shopkeeper"
	shopkeeper.game = self
	shopkeeper.look = "shopkeeper"
	add_child(shopkeeper)
	shopkeeper.position = CabinMap.KEEPER
	story = StoryDirector.new()
	story.name = "Story"
	story.game = self
	add_child(story)
	gas = GasField.new()
	gas.name = "Gas"
	gas.game = self
	add_child(gas)
	farm_events = FarmEvents.new()
	farm_events.name = "FarmEvents"
	farm_events.game = self
	add_child(farm_events)
	boards = FarmBoards.new()
	boards.name = "FarmBoards"
	boards.game = self
	add_child(boards)
	mycelium = Mycelium.new()
	mycelium.name = "Mycelium"
	mycelium.game = self
	add_child(mycelium)
	fire = FireField.new()
	fire.name = "Fire"
	fire.game = self
	add_child(fire)
	medpacks = MedpackField.new()
	medpacks.name = "Medpacks"
	medpacks.game = self
	add_child(medpacks)
	heal = HealField.new()
	heal.name = "Heal"
	heal.game = self
	add_child(heal)
	mission = MissionDirector.new()
	mission.name = "Mission"
	mission.game = self
	add_child(mission)
	finds = GrenadeFinds.new()
	finds.name = "GrenadeFinds"
	weapon_finds = WeaponFinds.new()
	weapon_finds.name = "WeaponFinds"
	weapon_finds.game = self
	add_child(weapon_finds)
	finds.game = self
	add_child(finds)
	sandbox = Sandbox.new()
	sandbox.name = "Sandbox"
	sandbox.game = self
	add_child(sandbox)
	planner = PLAN_BOARD.new()
	planner.name = "Planner"
	planner.set("game", self)
	add_child(planner)
	hive = HiveDirector.new()
	hive.name = "Hive"
	hive.game = self
	add_child(hive)
	banter = SquadBanter.new()
	banter.name = "Banter"
	banter.game = self
	add_child(banter)
	path_guide = PathGuide.new(self)
	add_child(path_guide)
	player = Survivor.new()
	player.name = "Survivor"
	player.game = self
	add_child(player)
	player.reset_survivor()
	survivors.append(player)
	# Builds every infected once now, so the first spawn of each type costs nothing.
	InfectedVisual.warm_up(self)
	preview_camera = Camera3D.new()
	preview_camera.name = "MenuCamera"
	preview_camera.fov = 58
	preview_camera.cull_mask = 1
	add_child(preview_camera)
	_aim_menu_camera()
	preview_camera.current = true
	# Cold light on the house so the menu backdrop reads through the fog.
	menu_light = SpotLight3D.new()
	menu_light.name = "MenuLight"
	menu_light.light_color = Color(0.62, 0.74, 1.0)
	menu_light.light_energy = 6.0
	menu_light.spot_range = 48
	menu_light.spot_angle = 38
	menu_light.spot_attenuation = 0.6
	menu_light.shadow_enabled = true
	menu_light.light_volumetric_fog_energy = 0.12
	preview_camera.add_child(menu_light)
	menu_light.position = Vector3(3.0, 5.0, 0)
	shop_camera = Camera3D.new()
	shop_camera.name = "ShopCamera"
	shop_camera.position = cabin.shop_view.position
	shop_camera.fov = 50
	# The survivor stands right in front of the counter; hide the first-person weapon (layer 2).
	shop_camera.cull_mask = 1
	add_child(shop_camera)
	shop_camera.look_at(cabin.shop_view.target)
	for arg in OS.get_cmdline_user_args():
		if arg.ends_with("-check") or arg.ends_with("-test") or arg == "--map-tour":
			# Automatic runs neither read nor change the player's saved profile.
			profile.stored = false
	# Nobody plays without a window either.
	if DisplayServer.get_name() == "headless":
		profile.stored = false
	profile.open()
	rewards.stored = profile.stored
	rewards.open()
	skills.adopt(profile.skills, profile.skill_tree)
	skills.measure(profile.totals)
	# What adopt() made of a profile from before the classes is kept from the next save on.
	profile.skill_tree = skills.chosen
	profile.skills = skills.picks.duplicate(true)
	if profile.stored:
		# What the player chose in the menu.
		var settings := ConfigFile.new()
		settings.load("user://nachtwache.cfg")
		set_render_scale(float(settings.get_value("video", "scale", default_render_scale())), false)
		for bus in FieldAudio.VOLUMES:
			sounds.set_volume(bus, float(settings.get_value("audio", bus, FieldAudio.VOLUMES[bus])))
		player.sensitivity = float(settings.get_value("controls", "sensitivity", 1.0)) * 0.0022
		player.set_crouch_mode(bool(settings.get_value("controls", "crouch_toggle", false)))
		show_fps = bool(settings.get_value("video", "show_fps", false))
		# The marks of the sights and the laser as the player set them up (reticle workshop).
		Reticle.load_from(settings)
		set_hole_level(int(settings.get_value("video", "holes", BulletHoles.DEFAULT_LEVEL)), false)
		shadow_level = clampi(int(settings.get_value("video", "shadows", 0)), 0, SHADOW_LEVELS.size() - 1)
		set_fps_limit(int(settings.get_value("video", "fps_limit", 0)), false)
		# (Only what was chosen: the project's own edge smoothing stays until then.)
		if settings.has_section_key("video", "smoothing"):
			set_smoothing(int(settings.get_value("video", "smoothing", 0)), false)
		if settings.has_section_key("video", "vsync"):
			set_vsync(bool(settings.get_value("video", "vsync", true)), false)
		# (Whoever left the game filling the screen gets it that way again.)
		if bool(settings.get_value("video", "fullscreen", false)) and DisplayServer.get_name() != "headless" and not check_mode:
			get_window().mode = Window.MODE_FULLSCREEN
	hud = SurvivalHUD.new()
	hud.name = "Interface"
	hud.game = self
	add_child(hud)
	interaction_outline = preload("res://scripts/interaction_focus.gd").new()
	interaction_outline.game = self
	add_child(interaction_outline)
	# A game started by hand opens on the login page; checks and tools go straight on.
	var plain_start: bool = Array(OS.get_cmdline_user_args()).all(func(arg: String) -> bool: return arg == "--no-warm-up" or arg.begins_with("--mp-version="))
	hud.show_menu("login" if plain_start and DisplayServer.get_name() != "headless" else "main")
	if DisplayServer.get_name() != "headless" and not "--no-warm-up" in OS.get_cmdline_user_args():
		_warm_up()
	cabin.thunder.connect(_on_thunder)
	get_window().focus_exited.connect(_on_focus_lost)
	var args := OS.get_cmdline_user_args()
	# --world goes straight into the open world in the making (scenes/world.tscn).
	if "--world" in args:
		get_tree().change_scene_to_file.call_deferred("res://scenes/world.tscn")
		return
	if "--no-team" in args:
		team_enabled = false
	# --scale=0.5 draws the 3D picture at half size for this start; nothing is saved.
	for arg in args:
		if arg.begins_with("--scale="):
			set_render_scale(float(arg.trim_prefix("--scale=")), false)
	# --squad=raven,viper picks the two bots for this start, whatever the profile says; an
	# operator among them (--squad=viper,havoc) joins at the station of the second mission.
	for arg in args:
		if arg.begins_with("--squad="):
			var picked: PackedStringArray = arg.trim_prefix("--squad=").split(",")
			if picked.size() == 2 and not profile.set_picks(picked[0], picked[1]) and Profile.SKINS.has(picked[0]) and Profile.SKINS.has(picked[1]):
				profile.squad = [picked[0], picked[1]]
	if "--smoke-test" in args:
		check_mode = true
		call_deferred("_run_smoke_test")
	elif "--visual-check" in args:
		check_mode = true
		call_deferred("_run_visual_check")
	elif "--bot-check" in args:
		check_mode = true
		call_deferred("_run_bot_check")
	elif "--squad-check" in args:
		check_mode = true
		call_deferred("_run_squad_check")
	elif "--team-check" in args:
		check_mode = true
		call_deferred("_run_team_check")
	elif "--menu-check" in args:
		check_mode = true
		call_deferred("_run_menu_check")
	elif "--shotgun-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_shotgun_check")
	elif "--prowler-check" in args:
		check_mode = true
		team_enabled = "--prowler-hive" in args
		var prowler_check := ProwlerCheck.new()
		prowler_check.game = self
		add_child(prowler_check)
		prowler_check.call_deferred("run_duel" if "--prowler-duel" in args else "run_way" if " ".join(OS.get_cmdline_user_args()).contains("--prowler-way=") else "run_paths" if "--prowler-paths" in args else "run_map" if "--prowler-map" in args else ("run_spit" if "--prowler-spit" in args else "run_attacks" if "--prowler-attacks" in args else "run_moves" if "--prowler-moves" in args else ("run_hive" if "--prowler-hive" in args else "run")))
	elif "--ripper-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_ripper_check")
	elif "--blast-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_blast_check")
	elif "--gas-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_gas_check")
	elif "--scene-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_scene_check")
	elif "--v9-check" in args:
		check_mode = true
		call_deferred("_run_v9_check")
	elif "--ump-check" in args:
		check_mode = true
		call_deferred("_run_ump_check")
	elif "--gun-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_gun_check")
	elif "--gun-anim" in args or "--gun-fps" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_gun_anim")
	elif "--story-check" in args:
		check_mode = true
		call_deferred("_run_story_check")
	elif "--intro-check" in args:
		check_mode = true
		call_deferred("_run_intro_check")
	elif "--weapons-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_weapons_check")
	elif "--cru-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_cru_check")
	elif "--v14-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_v14_check")
	elif "--v15-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_v15_check")
	elif "--classes-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_classes_check")
	elif "--falls-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_falls_check")
	elif "--crusher-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_crusher_check")
	elif "--boomer-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_boomer_check")
	elif "--heal-check" in args:
		check_mode = true
		call_deferred("_run_heal_check")
	elif "--map-check" in args:
		check_mode = true
		call_deferred("_run_map_check")
	elif "--router-check" in args:
		check_mode = true
		call_deferred("_run_router_check")
	elif "--ops-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_ops_check")
	elif "--sandbox-check" in args:
		check_mode = true
		call_deferred("_run_sandbox_check")
	elif "--figures-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_figures_check")
	elif "--finds-check" in args:
		check_mode = true
		call_deferred("_run_finds_check")
	elif "--throw-anim" in args:
		check_mode = true
		call_deferred("_run_throw_anim")
	elif "--ego-check" in args:
		check_mode = true
		call_deferred("_run_ego_check")
	elif "--gore-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_gore_check")
	elif "--ragdoll-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_ragdoll_check")
	elif "--villa-pictures" in args:
		check_mode = true
		call_deferred("_run_villa_pictures")
	elif "--hive-check" in args:
		check_mode = true
		call_deferred("_run_hive_check")
	elif "--areas-check" in args:
		check_mode = true
		call_deferred("_run_areas_check")
	elif "--areas-hud" in args:
		check_mode = true
		call_deferred("_run_areas_hud")
	elif "--stations-check" in args:
		check_mode = true
		HiveStations.pictures.call_deferred(self)
	elif "--shop-check" in args:
		check_mode = true
		team_enabled = true
		call_deferred("_run_shop_check")
	elif "--models-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_models_check")
	elif "--gear-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_gear_check")
	elif "--mission-check" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_mission_check")
	elif "--map-tour" in args:
		check_mode = true
		team_enabled = false
		call_deferred("_run_map_tour")
	elif "--crusher-states" in args:
		check_mode = true
		call_deferred("_run_crusher_states")
	elif "--crusher-head" in args:
		check_mode = true
		call_deferred("_run_crusher_head")
	elif "--crusher-ttk" in args:
		check_mode = true
		call_deferred("_run_crusher_ttk")
	elif "--coop-session-check" in args:
		check_mode = true
		call_deferred("_run_coop_session_check")
	elif "--ui-review-check" in args:
		check_mode = true
		call_deferred("_run_ui_review")
	elif "--mp-host-test" in args or "--mp-join-test" in args:
		check_mode = true
		call_deferred("_run_mp_test", "--mp-host-test" in args)

## Draws every infected and every effect once behind a black curtain, so the graphics
## card has its shaders ready before the first fight and not in the middle of it.
func _warm_up() -> void:
	var curtain := hud.veil()
	sounds.hush = true
	var stage := Node3D.new()
	add_child(stage)
	stage.global_position = preview_camera.global_position - preview_camera.global_basis.z * 7.0 - Vector3(0, 1.4, 0)
	var column := 0
	for kind in Infected.TYPES:
		# (The sharks only live where there is water: they are drawn the first time one comes.)
		if Infected.TYPES[kind].get("shark", false):
			continue
		for look in (Infected.TYPES[kind].visuals as Array) + ((Infected.TYPES[kind].get("rare", {}) as Dictionary).keys()):
			if look == "ripper" and not ResourceLoader.exists(RipperVisual.SCENE):
				continue
			var model := Infected.visual_for(look, Infected.TYPES[kind].get("human", false))
			model.kind = look
			stage.add_child(model)
			if model is ProwlerVisual:
				# Its glow of the last fight is a shader of its own.
				(model as ProwlerVisual).set_enraged(true)
			if look == "crusher":
				# So is the Crusher's shell.
				model.set_shell("on")
				model.shell_skin.set_shader_parameter("amount", 1.0)
			model.position = Vector3(column * 0.9 - 2.3, 0, 0)
			column += 1
	fx.warm_up(stage.global_position + Vector3(0, 0.4, 1.5))
	for i in range(10):
		await get_tree().process_frame
	stage.queue_free()
	fx.clear()
	brass.clear()
	sounds.hush = false
	var fade := create_tween()
	fade.tween_property(curtain, "color:a", 0.0, 0.7)
	fade.tween_callback(curtain.queue_free)

## Every key of the game: what it does -> the keys that do it (the first is the one the
## interface names). One key, one meaning: key_clashes() says which key two things share,
## and the help in the settings and on the HUD is written from this table (keys_of).
## 1 to 4 take the groups of what is carried in hand (Survivor.select_group); the squad's
## three orders lie beside them on 5, 6 and 7.
const BINDINGS := {
	"fire": [-MOUSE_BUTTON_LEFT], "aim": [-MOUSE_BUTTON_RIGHT], "show_way": [-MOUSE_BUTTON_MIDDLE],
	"cycle_prev": [-MOUSE_BUTTON_WHEEL_UP], "cycle_next": [-MOUSE_BUTTON_WHEEL_DOWN],
	"move_forward": [KEY_W], "move_left": [KEY_A], "move_back": [KEY_S], "move_right": [KEY_D], "sprint": [KEY_SHIFT], "jump": [KEY_SPACE], "crouch": [KEY_C],
	"reload": [KEY_R], "interact": [KEY_E], "flashlight": [KEY_F], "melee": [KEY_V], "syringe": [KEY_Q], "ability": [KEY_Y, -MOUSE_BUTTON_XBUTTON1],
	"weapon_1": [KEY_1], "weapon_2": [KEY_2], "weapon_3": [KEY_3], "weapon_4": [KEY_4], "weapon_5": [KEY_Z],
	"throw_grenade": [KEY_G], "throw_flash": [KEY_T], "throw_molotov": [KEY_H], "throw_heal": [KEY_J], "place_claymore": [KEY_B], "place_medpack": [KEY_K],
	"squad_follow": [KEY_5], "squad_hold": [KEY_6, KEY_X], "squad_free": [KEY_7],
	"next_wave": [KEY_N], "scoreboard": [KEY_TAB], "pause": [KEY_ESCAPE], "fullscreen": [KEY_F11], "test_menu": [KEY_F1], "skip_round": [KEY_F2],
	"test_flight": [KEY_F6], "plan_toggle": [KEY_F3], "plan_point": [KEY_P], "plan_line": [KEY_L], "plan_edit": [KEY_U], "plan_delete": [KEY_DELETE], "plan_shot": [KEY_F4]
}
## What a key is called where its name on the keyboard is not what OS.get_keycode_string says.
## (The bindings are places on the keyboard: where the English one has its Z, the German
## one has the Y.)
const KEY_NAMES := {KEY_SPACE: "Leertaste", KEY_ESCAPE: "Esc", KEY_SHIFT: "Shift", KEY_Z: "Y", KEY_Y: "Z"}

# Positive codes are physical keyboard positions, negative codes mouse buttons.
const MOUSE_NAMES := {-1:"Maus links", -2:"Maus rechts", -3:"Maus Mitte", -4:"Rad hoch", -5:"Rad runter", -6:"Rad links", -7:"Rad rechts", -8:"Maus 4", -9:"Maus 5"}
static var bindings: Dictionary = BINDINGS.duplicate(true)

static func key_name(code: int) -> String:
	if code < 0:
		return MOUSE_NAMES.get(code, "?")
	if DisplayServer.get_name() != "headless":
		var label := DisplayServer.keyboard_get_label_from_physical(code)
		if label != KEY_NONE and code not in [KEY_SHIFT, KEY_SPACE, KEY_ESCAPE]:
			return OS.get_keycode_string(label)
	return str(KEY_NAMES.get(code, OS.get_keycode_string(code)))

## Keys that more than one action of BINDINGS uses: "KEY: action, action". Empty is right.
static func key_clashes() -> Array:
	var users := {}
	for action in bindings:
		for key: int in bindings[action]:
			if not users.has(key):
				users[key] = []
			(users[key] as Array).append(action)
	var out: Array = []
	for key: int in users:
		if (users[key] as Array).size() > 1:
			out.append("%s: %s" % [key_name(key), ", ".join(PackedStringArray(users[key]))])
	return out

## The keys of an action as the interface names them ("6, X"); `most`: how many of them.
static func keys_of(action: String, most: int = 9) -> String:
	var names: Array = []
	for key: int in (bindings.get(action, []) as Array).slice(0, most):
		names.append(key_name(key))
	return ", ".join(PackedStringArray(names))

func _configure_input() -> void:
	var settings := ConfigFile.new()
	if profile.stored:
		settings.load("user://nachtwache.cfg")
	restore_bindings(settings.get_value("controls", "bindings", {}))

func restore_bindings(saved: Variant) -> void:
	bindings = BINDINGS.duplicate(true)
	if saved is Dictionary:
		for action in BINDINGS:
			var codes: Variant = saved.get(action, [])
			if codes is Array and codes.size() in [1, 2] and codes.all(func(k: Variant) -> bool:
				return k is int and (MOUSE_NAMES.has(k) or (k > 0 and k < KEY_UNKNOWN))):
				bindings[action] = codes.duplicate()
		if not key_clashes().is_empty():
			bindings = BINDINGS.duplicate(true)
	_apply_bindings()

func _apply_bindings() -> void:
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		else:
			Input.action_release(action)
			InputMap.action_erase_events(action)
		for code: int in bindings[action]:
			if code < 0:
				var button := InputEventMouseButton.new()
				button.button_index = -code
				InputMap.action_add_event(action, button)
			else:
				var key := InputEventKey.new()
				key.physical_keycode = code
				InputMap.action_add_event(action, key)

	if hud != null:
		hud.refresh_keys()

func bind_key(action: String, slot: int, code: int) -> String:
	var keys: Array = bindings[action]
	if code == 0:
		if slot != 1 or keys.size() < 2:
			return ""
		keys.pop_back()
	else:
		var old := int(keys[slot]) if slot < keys.size() else 0
		if old == code:
			return ""
		for other in bindings:
			var used: Array = bindings[other]
			var index := used.find(code)
			if index < 0:
				continue
			if old == 0:
				return "Bereits belegt. Zum Tauschen eine belegte Taste anklicken."
			used[index] = old
			break
		if slot == keys.size():
			keys.append(code)
		else:
			keys[slot] = code
	_apply_bindings()
	keep_setting("controls", "bindings", bindings)
	return ""

func is_playing() -> bool:
	return state == "playing"

func _input(event: InputEvent) -> void:
	if hud != null and hud.current_menu == "controls" and hud.rebind_action != "":
		if preload("res://scripts/controls_menu.gd").capture(hud, event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and hud != null and hud.modal.visible:
		return
	if event.is_action_pressed("pause") and not event.is_echo():
		if overlay != "" or state in ["paused", "shop", "bench", "pick"]:
			resume_run()
		elif state == "playing":
			pause_run()
	# The test room's menu opens and closes with its own key.
	if event.is_action_pressed("test_menu") and not event.is_echo() and sandbox.on:
		if overlay == "test":
			resume_run()
		elif state == "playing" and overlay == "":
			open_test()
	if event.is_action_pressed("show_way") and state == "playing" and overlay == "":
		show_way()
	if event.is_action_pressed("interact") and (state in ["shop", "bench", "pick"] or overlay in ["shop", "bench", "pick"]):
		resume_run()
		get_viewport().set_input_as_handled()
	if event.is_action_pressed("next_wave") and state == "playing" and phase == "preparing" and sandbox.on:
		sandbox.start_round()
	if event.is_action_pressed("flashlight") and not event.is_echo() and can_start_wave():
		wave_flashlight_pending = true
	if event.is_action_released("flashlight"):
		if wave_flashlight_pending and not wave_start_sent and can_start_wave():
			player.toggle_flashlight()
		wave_flashlight_pending = false
	for order in ORDERS:
		if event.is_action_pressed("squad_" + order) and not event.is_echo() and overlay == "":
			command_squad(order)
	if event.is_action_pressed("skip_round") and state == "playing" and not net.joined and not hive.on:
		skip_round()
	if event.is_action_pressed("fullscreen") and not event.is_echo():
		toggle_fullscreen()
	# A Mac keeps F11 for itself (it shows the desktop): Alt+Enter does the same everywhere.
	elif event is InputEventKey and event.pressed and not event.echo and event.alt_pressed and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		toggle_fullscreen()
		get_viewport().set_input_as_handled()

func _aim_menu_camera() -> void:
	preview_camera.position = (cabin.points.menu_camera as Vector3) + Vector3(1.8 * sin(menu_time * 0.07) if hud != null and hud.display_options.motion else 0.0, 0, 0)
	preview_camera.look_at(cabin.points.menu_target)

func _process(delta: float) -> void:
	_run_radio(delta)
	_update_wave_hold(delta)
	if state == "menu":
		menu_time += delta
		_aim_menu_camera()
	if not is_playing():
		return
	_update_pickups(delta)
	var space := ""
	if hive.on:
		if hive.stage == "ride":
			space = "tunnel"
		elif hive.stage in ["decon","labs","hall"]:
			space = "labs"
	elif cabin == farm:
		if cabin.level_of(player.global_position) == 2:
			space = "cellar"
		elif CabinMap.BARN.has_point(Vector2(player.global_position.x,player.global_position.z)):
			space = "barn"
	sounds.set_shelter(cabin.is_indoors(player.global_position),space)
	if not hive.on:
		mission.update(delta)
	# [E] held beside somebody who is down: he is helped up for as long as it is held.
	if Input.is_action_pressed("interact") and player.controlled and not player.menu_open:
		help_up(delta)
	boards.work(delta, Input.is_action_pressed("interact") and player.controlled and not player.menu_open and not player.down and fallen_mate() == null and not partner_needs_help())
	_endless_crates()
	if partner_lift_held > 0.0:
		partner_lift_held -= delta
		if partner_lift_held <= 0.0:
			partner_lift = 0.0
	# A guest only watches: the host runs the rounds.
	if net.joined:
		return
	elapsed += delta
	# Solo with a squad: the night is lost when nobody is left standing to help.
	if not net.active and player.down and rescuer() == null:
		finish(false)
		return
	# Co-op: the night is lost when both players are down.
	if net.active and player.down and (not is_instance_valid(net.remote) or not net.remote.is_targetable()):
		finish(false)
		return
	counters.support(delta)
	if phase == "preparing":
		if idle_wait > 0.0:
			idle_wait -= delta
			if idle_wait <= 0.0:
				var talker := squad_voice()
				if talker != null and randf() < 0.55:
					bark(talker, talker.look, "idle")
	elif phase == "wave":
		counters.tick(delta)
		farm_events.tick(delta)
		if farm_events.on_farm() and not sandbox.on:
			farm_events.siege.tick(self, delta)
		spawn_left -= delta
		if not spawn_queue.is_empty() and spawn_left <= 0 and alive_count < alive_cap() and _mutants_wait():
			spawn_enemy()
			spawn_left = maxf(0.4, 1.5 - wave * 0.09) / (1.0 + 0.3 * extra_guns()) * mission.interval_factor()
		if spawn_queue.is_empty() and alive_count == 0 and not farm_events.busy() and mission.round_clear():
			complete_wave()

## (v0.88) The endless night gives crates at plateaus of the time survived
## (Rewards.ENDLESS_STEPS): each player his own (a guest counts by the host's clock).
func _endless_crates() -> void:
	if not (endless or hive.endless) or sandbox.on or endless_steps >= Rewards.ENDLESS_STEPS.size():
		return
	if elapsed < float(Rewards.ENDLESS_STEPS[endless_steps][0]):
		return
	var got := Rewards.endless_tiers(level, endless_steps)
	endless_steps += 1
	for tier: String in got:
		rewards.grant_crate(tier)
	crates_won.append_array(got)
	crate_won = true
	hud.announce("%d MINUTEN ÜBERLEBT" % int(elapsed / 60.0), "+" + Rewards.tiers_words(got) + "  ·  im Hauptmenü unter KISTEN", 4.0)

func can_start_wave() -> bool:
	return state == "playing" and phase == "preparing" and not hive.on and not sandbox.on and overlay == "" and player.controlled and not player.menu_open and not player.down

## F remains the flashlight on a short press; an uninterrupted hold starts a round.
## N also accepts a hold, so an old binding never starts a round by accident.
func _update_wave_hold(delta: float) -> void:
	var held := Input.is_action_pressed("flashlight") or Input.is_action_pressed("next_wave")
	if not can_start_wave() or not held:
		wave_hold = 0.0
		if not held:
			wave_start_sent = false
		if not can_start_wave():
			wave_flashlight_pending = false
		return
	if wave_start_sent:
		return
	wave_hold = minf(WAVE_HOLD_SECONDS, wave_hold + delta)
	if wave_hold >= WAVE_HOLD_SECONDS:
		wave_start_sent = true
		wave_flashlight_pending = false
		if net.joined:
			net.request_next_wave()
		else:
			begin_wave()

func wave_hold_share() -> float:
	return clampf(wave_hold / WAVE_HOLD_SECONDS, 0.0, 1.0) if can_start_wave() else 0.0

func _clear_match_nodes() -> void:
	if is_instance_valid(farm) and farm.night_cycle != null:
		farm.night_cycle.stop()
		farm.night_cycle = null
	hive.coop.clear()
	for container in [enemies, pickups, mates, ordnance]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()
	mission.clear()
	story.clear()
	gas.clear()
	fire.clear()
	heal.clear()
	medpacks.clear()
	for key in squad_levels:
		squad_levels[key] = 0
	medic_round = 0
	told.clear()
	team.clear()
	squad_order = "follow"
	if hold_marker != null:
		hold_marker.hide()
	survivors.clear()
	survivors.append(player)
	fx.clear()
	brass.clear()
	boss = null
	counters.game = self
	counters.clear()
	farm_events.clear()
	boards.clear()
	mycelium.clear()

## The words under the opening banner: what is open tonight.
func opening_note() -> String:
	if cabin is APPENWEIER:
		return APPENWEIER.OPENING
	if endless:
		return "Endlosmodus: Runde um Runde, bis der Hof fällt. Das ganze Haus und das Labor stehen offen."
	if story.enabled:
		return "Zum Farmhaus! Kaminzimmer und Obergeschoss sind noch vernagelt. Werkzeug liegt in der Werkstatt."
	return "Vordertür, Hintertür, Seitentür, das Loch in der Küchenwand – und die Außentreppe zum Balkon."

## Everyone fighting besides the local player: teammates, or the co-op partner.
## How many attackers may be in the yard at once in the round that runs: more with the
## rounds, with a bigger squad and with what the level and the modifier make of the horde.
## Where the infected are tougher than FULL_CROWD_BROOD the crowd may weigh no more than
## the crowd of a plain round would at that toughness: it is as many fewer as each takes more.
func alive_cap() -> int:
	var crowd := mini(ALIVE_LIMIT, int(round(mini(MAX_ALIVE, 7 + wave) * float(rules.horde)))) + 2 * extra_guns()
	var brood := float(rules.get("brood", 1.0)) if brood_on else 1.0
	if brood > FULL_CROWD_BROOD:
		crowd = mini(crowd, int(round((mini(MAX_ALIVE, 7 + wave) + 2 * extra_guns()) * FULL_CROWD_BROOD / brood)))
	return crowd

func extra_guns() -> int:
	return team.size() + (1 if is_instance_valid(net.remote) else 0)

## Starts a night - or, with `test`, the test room (alone only): an endless night that
## never begins by itself and is kept nowhere.
func start_run(test: bool = false) -> void:
	get_tree().paused = false
	process_mode = Node.PROCESS_MODE_PAUSABLE
	overlay = ""
	wave_hold = 0.0
	wave_start_sent = false
	wave_flashlight_pending = false
	if net.hosting:
		net.start_match()
	_clear_match_nodes()
	FarmWreckage.restore(self)
	harvester_due = HARVESTER_FROM
	sandbox.end()
	hive.end()
	banter.reset()
	Radio.new_night()
	path_guide.hide_way()
	sandbox.on = test and not net.active
	var second: bool = (net.match_mission == 2 if net.joined else profile.mission == 2) and not test
	# The test room on the map of the second mission: every area of its random part, to
	# walk through alone (Sandbox.visit).
	# (v0.96) Or the test room on the third map, Appenweier (F1, page WELT).
	var town_visit: bool = sandbox.on and sandbox.visit_id in [Sandbox.APPENWEIER_VISIT,Sandbox.SURVEY_VISIT]
	var visit: bool = sandbox.on and sandbox.visit_id != "" and not town_visit
	# The third map: Appenweier (scripts/appenweier_map.gd), rounds like on the farm.
	var third: bool = (net.match_mission == 3 if net.joined else profile.mission == 3) and not test
	if third or town_visit:
		APPENWEIER.enter(self,town_visit and sandbox.visit_id == Sandbox.SURVEY_VISIT)
	else:
		use_map(second or visit, ((HiveLayout.showcase() if visit_night.is_empty() else visit_night) if visit else (net.match_night if second and net.joined else {})))
	if second:
		# The staff of the Hive: prepared the first time a night begins there, not before.
		InfectedVisual.warm_up(self, 2)
	# The host of a co-op match has already told a guest which difficulty is played.
	if not net.joined:
		level = profile.difficulty
		mode = "endless" if sandbox.on else ("villa" if second else profile.mode)
		modifiers_on = profile.modifiers and not sandbox.on and not second and not third
	elif second:
		mode = "villa"
		modifiers_on = false
	last_modifier = ""
	_set_modifier("")
	for key in stats:
		stats[key] = 0
	squad_downs = 0
	squad_arms = 0
	squad_throw_ready = 0.0
	squad_treat_ready = 0.0
	squad_throws = 0
	squad_treats = 0
	last_place = 0
	operators.clear()
	if not second:
		story.begin()
		if not net.joined:
			mission.prepare()
			# (The tasks of the farm need the farm: in Appenweier every round is a plain one.)
			if third or town_visit:
				mission.plain()
			plan_operators()
	for station in cabin.stations:
		if station.has("label"):
			(station.label as Label3D).text = "%s\n%d ◈" % [station.title, price(int(station.detail))]
	wave = 0
	credits = 120
	income_total = 0
	score = 0
	kills = 0
	tally = Tally.blank()
	holes.clear()
	elapsed = 0
	crates_won.clear()
	crate_won = false
	endless_steps = 0
	alive_count = 0
	# Where the last squad of the night before came in means nothing tonight (and on the
	# other map there may be no such place at all).
	cru_gate = -1
	cru_gate_uses = 0
	last_spawn = -1
	spawn_queue.clear()
	phase = "preparing"
	preparation_left = 12
	state = "playing"
	menu_light.hide()
	player.reset_survivor()
	if cabin == farm and not test:
		farm.night_cycle = preload("res://scripts/farm_night.gd").new()
		farm.add_child(farm.night_cycle)
		farm.night_cycle.start(self)
	# What his character gives him, and what he took along from the locker (crates, v0.79).
	marks_found = 0
	last_pay = {}
	gear_won = ""
	kit.begin([])
	rewards.equip(player)
	player.controlled = true
	player.camera.current = true
	# On a map with a landing zone the squad arrives there by helicopter.
	var arrival: bool = cabin.points.has("landing") and (not check_mode or story_in_checks) and not endless and not second
	if arrival:
		var pad: Vector3 = story.start_point()
		player.position = pad + Vector3(0, 0.05, 0)
		player.rotation.y = atan2(pad.x, pad.z)
		# The guest of a co-op match stands beside the host, not in the same spot.
		if net.joined:
			player.position += Basis(Vector3.UP, player.rotation.y) * Vector3(1.6, 0, 0)
	if net.active and net.partner != 0:
		net.spawn_remote()
	if team_enabled and not sandbox.on and not net.joined:
		_spawn_team()
	_show_shop_label(true)
	cabin.set_shop_open(true, true)
	hud.clear_feed()
	hud.hurt_events.clear()
	hud.hurt_left = 0.0
	hud.hide_menu()
	if sandbox.on:
		sandbox.begin()
		hud.announce("TESTRAUM", "F1 öffnet das Testmenü: Gegner, Waffen, Stimmen. Nichts hiervon zählt für dein Profil.", 9)
	elif second:
		hive.begin()
	elif arrival and not intro_skipped:
		# The arrival plays first; the round waits for it.
		preparation_left = StoryDirector.INTRO_SECONDS + 24.0
		story.play_intro()
	else:
		hud.announce("DIE NACHT BRICHT AN", opening_note(), 8)
		# (The radio's opening line names the farm: not said in Appenweier.)
		if not (cabin is APPENWEIER):
			_say("mission_start", 11.0)
	finds.night_begins()
	drops.night_begins()
	boards.night_begins()
	weapon_finds.clear()
	# (v0.93) The voices of this night are read in the background before they are needed.
	var speakers: Array = ["cru", "cru2", "cru3", "cru4"]
	for mate: Teammate in team:
		speakers.push_front(mate.look)
	if second:
		speakers.append_array(["coleman", "ghost", "nadja"])
	sounds.prefetch_voices(speakers)
	if shadow_level != 0 or cabin.has_meta("shadows_set"):
		apply_shadow_level()
	if not check_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Puts the map of a mission into the world: the farm, or the villa with what lies under
## it. The other one waits outside the world, as it is.
## `night`: the layout of the random part to build it with (HiveLayout); left out, the
## night the director prepares. A map built for another layout is built anew.
func use_map(second: bool, night: Dictionary = {}) -> void:
	var wanted: CabinMap = farm
	if second:
		if night.is_empty():
			night = hive.prepare_night()
		if is_instance_valid(hive_map) and hive_map.layout_key != str(night.get("key", "classic")):
			if hive_map.is_inside_tree():
				remove_child(hive_map)
			hive_map.queue_free()
			hive_map = null
		if not is_instance_valid(hive_map):
			hive_map = HiveMap.new()
			hive_map.name = "Villa"
			hive_map.night = night
		wanted = hive_map
	if cabin != wanted or not wanted.is_inside_tree():
		if cabin.is_inside_tree():
			remove_child(cabin)
		cabin = wanted
		add_child(cabin)
		move_child(cabin, 0)
	if second:
		hive_map.reset()
	shopkeeper.visible = not second
	_aim_shop_camera(cabin.shop_view)

func _aim_shop_camera(view: Dictionary) -> void:
	shop_camera.position = view.position
	shop_camera.look_at(view.target)

## Whether starting the night that is chosen builds the map of the second mission first
## (it takes a moment: the menu says so meanwhile).
func hive_needs_build() -> bool:
	if profile.mission == 3 and not net.joined:
		return not APPENWEIER.built(self)
	if profile.mission != 2 or net.joined:
		return false
	var night := hive.prepare_night()
	return not is_instance_valid(hive_map) or hive_map.layout_key != str(night.get("key", "classic"))

## Lays the way from the player to the nearest goal of the HUD on the ground for a few
## seconds (PathGuide); with no goal the banner says so.
func show_way() -> void:
	if player.down:
		return
	# (v0.95) A riddle of a room may show something of its own instead (the strange unit
	# of the cascade flashes).
	var riddle: AreaPuzzle = hive.run.puzzle if hive.on and hive.run != null and is_instance_valid(hive.run.puzzle) else (sandbox.puzzle if sandbox.on and is_instance_valid(sandbox.puzzle) else null)
	if riddle != null and not riddle.solved and riddle.show_way():
		return
	var from: Vector3 = player.global_position
	var to: Vector3 = path_guide.pick_goal(from, markers())
	if to == Vector3.INF:
		hud.announce("KEIN ZIEL", "Gerade gibt es keinen Ort, zu dem du musst.", 2.0)
		return
	path_guide.request(from, to)

## The places the HUD and the map in the corner point at.
func markers() -> Array:
	return nearest_of_each(all_markers(), player.global_position if is_instance_valid(player) else Vector3.INF)

## (v0.95) Every mark, also all of several things with the same word: the map in the corner
## shows them all (Henry: of several things to find only one was on the map); the marks on
## the screen keep only the nearest of each word.
func all_markers() -> Array:
	# (In the second mission also the side goals: the weapon caches the survivor knows of.)
	var test: Array = sandbox.convoy_marks() if sandbox.on else []
	test = drops.markers() + boards.markers() + test
	return hive.markers() + hive.caches.markers() + weapon_finds.markers() + test if hive.on else mission.markers() + weapon_finds.markers() + test

## Of several markers with the same word (canisters, fuses, switches, things to pick up)
## only the nearest one is shown (v0.86): the one to go to next, not all of them at once.
static func nearest_of_each(all: Array, here: Vector3) -> Array:
	if here == Vector3.INF:
		return all
	var best := {}
	for index in range(all.size()):
		var word := str(all[index].get("text", ""))
		var spot: Vector3 = all[index].pos
		if not best.has(word) or here.distance_squared_to(spot) < here.distance_squared_to(all[int(best[word])].pos):
			best[word] = index
	var out: Array = []
	for index in range(all.size()):
		if int(best[str(all[index].get("text", ""))]) == index:
			out.append(all[index])
	return out

## The second mission again, from the last checkpoint that was reached.
func retry_checkpoint() -> void:
	hive.resume_at = hive.checkpoint
	start_run()

func _exit_tree() -> void:
	for key in ["appenweier","appenweier_terrain"]:
		if has_meta(key) and is_instance_valid(get_meta(key)) and not get_meta(key).is_inside_tree():
			get_meta(key).free()
	# The map that is not in the world goes with the game.
	for map in [farm, hive_map]:
		if is_instance_valid(map) and not map.is_inside_tree():
			map.free()

## Who attacks in a plain round. Past the end of the table (the endless mode) the last
## round grows a little with every further one; every second of those brings a Crusher,
## and from round twenty on every fifth brings another.
func roster_of(number: int) -> Dictionary:
	if number <= ROUNDS.size():
		return ROUNDS[number - 1]
	var beyond := number - ROUNDS.size()
	var last: Dictionary = ROUNDS[ROUNDS.size() - 1]
	var grown := {}
	for kind in last:
		if kind != "crusher":
			grown[kind] = int(round(int(last[kind]) * (1.0 + (ENDLESS_HORDE if kind == "mauler" else ENDLESS_GROWTH) * beyond)))
	grown["crusher"] = (1 if beyond % 2 == 0 else 0) + (1 if number >= 20 and number % 5 == 0 else 0)
	return grown

## Puts a modifier into force for the running round (on a guest: the one the host drew),
## or with "" the night's plain rules again.
func _set_modifier(id: String, arg: String = "") -> void:
	modifier = id if MODIFIERS.has(id) else ""
	modifier_arg = arg
	rules = Profile.DIFFICULTIES.get(level, Profile.DIFFICULTIES["normal"])
	if modifier == "":
		return
	var changed: Dictionary = rules.duplicate()
	var factors: Dictionary = MODIFIERS[modifier].get("rules", {})
	for key in factors:
		changed[key] = float(changed.get(key, 1.0)) * float(factors[key])
	rules = changed

## What the running round's modifier does, in words.
func modifier_note() -> String:
	if modifier == "":
		return ""
	var note := str(MODIFIERS[modifier].note)
	return note % str(PACKS[modifier_arg][0]) if note.contains("%s") and PACKS.has(modifier_arg) else note

## Draws the modifier of the round that is about to begin: one that fits it, and not the
## one of the round before. The first round has none, nor has the end of the story.
func _draw_modifier() -> void:
	_set_modifier("")
	if not modifiers_on or wave < 2:
		return
	if not endless and (wave >= ROUNDS.size() or (story.enabled and story.stage in ["rescue", "evac"])):
		return
	var soldiers: bool = mission.wave_kind in ["cru", "mixed"]
	var options: Array = []
	for id in MODIFIERS:
		if wave < int(MODIFIERS[id].from) or id == last_modifier:
			continue
		# No soldiers on top of soldiers, no second Crusher, and nothing that multiplies
		# the infected in a round that hardly has any.
		if id == "cru" and (soldiers or mission.ambush_left > 0.0):
			continue
		if id == "boss" and int(roster_of(wave).get("crusher", 0)) > 0:
			continue
		if id in ["horde", "pack", "boss"] and mission.wave_kind == "cru":
			continue
		options.append(id)
	if options.is_empty():
		return
	var id: String = options[randi() % options.size()]
	var arg := ""
	if id == "pack":
		var kinds: Array = []
		for kind in PACKS:
			if wave >= int(PACKS[kind][1]) and (kind != "ripper" or ResourceLoader.exists(RipperVisual.SCENE)):
				kinds.append(kind)
		arg = str(kinds[randi() % kinds.size()])
	last_modifier = id
	_set_modifier(id, arg)

func begin_wave() -> void:
	if (not endless and wave >= ROUNDS.size()) or net.joined:
		return
	wave += 1
	round_called = false
	idle_wait = -1.0
	phase = "wave"
	spawn_queue.clear()
	mission.begin_round(wave)
	finds.round_begins(wave)
	drops.round_begins(wave)
	boards.round_begins(wave)
	_draw_modifier()
	var roster: Dictionary = roster_of(wave)
	if modifier == "pack":
		# Three times as many of one kind, and half a dozen at the least.
		roster = roster.duplicate()
		roster[modifier_arg] = maxi(2, int(roster.get(modifier_arg, 0))) * 3
	elif modifier == "cru":
		mission.ambush_left = randf_range(14.0, 26.0)
	for kind in roster:
		if kind == "crusher":
			continue
		# Until the hound's model is in the project, Maulers take its place.
		var entry: String = kind if kind != "ripper" or ResourceLoader.exists(RipperVisual.SCENE) else "mauler"
		# A bigger squad draws a bigger horde, a harder night more of everything and
		# above all more of the special infected.
		var amount: float = int(roster[kind]) * (1.0 + 0.35 * extra_guns()) * float(rules.horde) * mission.kind_factor(kind)
		# The last round is hard enough with what else it asks for.
		if not endless and wave >= ROUNDS.size():
			amount *= FINAL_SHARE
		if kind != "mauler":
			amount *= float(rules.specials)
		# One Medic is trouble enough early on; later there may be two or three.
		if kind == "healer":
			amount = minf(amount, 1.0 if wave < 6 else (2.0 if wave < 9 else 3.0))
		# A round that belongs to the C.R.U. brings hardly any infected.
		if amount < 0.5 and mission.kind_factor(kind) < 0.3:
			continue
		for i in range(maxi(1, int(round(amount)))):
			spawn_queue.append(entry)
	spawn_queue.append_array(mission.squad())
	spawn_queue.append_array(counters.for_round(wave))
	spawn_queue.shuffle()
	cru_gate = -1
	# The Crusher arrives once the round is well under way. Before the last round it comes
	# when the table says so, but not into a round that belongs to the C.R.U.; with the
	# story on, the early one comes with the round in which the lab is searched.
	var bosses := int(roster.get("crusher", 0))
	if endless or wave < ROUNDS.size():
		if story.enabled:
			bosses = 1 if story.stage == "lab" and story.given.has("lab_job") and not story.given.has("boss") else 0
			if bosses > 0:
				story.given["boss"] = true
		elif mission.kind_factor("crusher") < 0.3:
			bosses = 0
	if modifier == "boss":
		bosses += 1
	for i in range(bosses):
		spawn_queue.insert(int(spawn_queue.size() * 0.55), "crusher")
	# The operators come once the round is under way, before the Crusher would.
	var operators := operators_for(wave, bosses > 0)
	for kind in operators:
		spawn_queue.insert(int(spawn_queue.size() * 0.4), kind)
	if _harvester_comes(bosses > 0 or not operators.is_empty()):
		_plan_next_harvester()
		spawn_queue.insert(int(spawn_queue.size() * 0.3), "harvester")
	_add_mutants()
	farm_events.round_begins(wave, bosses > 0 or not operators.is_empty() or "harvester" in spawn_queue)
	gas.begin_round(wave, story.enabled and story.stage in ["module", "rescue", "evac"])
	if modifier == "gas":
		# More banks in the yard, sooner, and a part of the yard under the fog as well.
		gas.thicken()
		if cabin.gas_zone == "":
			cabin.set_gas(str(CabinMap.GAS_ZONES.keys()[randi() % CabinMap.GAS_ZONES.size()]))
	spawned_this_wave = 0
	spawn_left = 0.5
	present_wave_begin()
	net.send_round("begin", wave)

## (v1.02) The mutants of this round, spread evenly over it: none in the checks (they count
## on the plain table) and none in a round that belongs to the C.R.U.
func _add_mutants() -> void:
	if (check_mode and not brood_on) or mission.kind_factor("crusher") < 0.3:
		return
	var many := int(round(Mutant.count_for(wave) * float(rules.horde) * (1.0 + 0.2 * extra_guns())))
	if Mutant.count_for(wave) > 0:
		many = maxi(1, many) + (1 if mission.wave_kind == "elite" else 0)
	var drawn := Mutant.draw(wave, many)
	var room := spawn_queue.size()
	for i in range(drawn.size()):
		# (From the fifth part of the round on, so that it begins as a round does.)
		spawn_queue.insert(mini(spawn_queue.size(), int(room * (0.2 + 0.75 * i / float(drawn.size()))) + i), drawn[i])

## They come singly: while as many stand as the round allows (Mutant.STANDING), the next one
## lets the others go first. False: nobody else is left, it waits.
func _mutants_wait() -> bool:
	if not Mutant.is_one(str(spawn_queue[0])):
		return true
	var standing := 0
	for node in get_tree().get_nodes_in_group("infected"):
		if node is Mutant and not (node as Mutant).dead:
			standing += 1
	if standing < Mutant.standing_most(wave):
		return true
	for i in range(1, spawn_queue.size()):
		if not Mutant.is_one(str(spawn_queue[i])):
			var next: Variant = spawn_queue[i]
			spawn_queue.remove_at(i)
			spawn_queue.push_front(next)
			return true
	return false

## [harvester] Whether the combine harvester comes in this round: on the farm only, from
## HARVESTER_FROM on, nine times in ten in the first round that has room for it. Once it has
## been there it comes again only in three nights of ten, and HARVESTER_GAP rounds later at
## the earliest (in an endless night that is drawn anew after each). Never beside a Crusher or one of the
## operators (Phantom, Havoc, Ghost), and not in the last round.
## (v1.02, Henry) Once the cellar has been opened it comes still, but only drives about (Harvester.
## calm). (Without the story the cellar is open from the start: there it fights as ever.)
const HARVESTER_FROM := 3
const HARVESTER_SHARE := 0.9
const HARVESTER_AGAIN := 0.3
const HARVESTER_GAP := 4
const HARVESTER_NEVER := 1 << 30
## The first round in which it may come (again).
var harvester_due := HARVESTER_FROM

func _plan_next_harvester() -> void:
	harvester_due = wave + HARVESTER_GAP if randf() < HARVESTER_AGAIN else HARVESTER_NEVER

func cellar_opened() -> bool:
	return story.enabled and not cabin.is_locked("cellar")

func _harvester_comes(taken: bool) -> bool:
	if check_mode or taken or wave < harvester_due or cabin.name != "Waldposten":
		return false
	if not endless and wave >= ROUNDS.size():
		return false
	return randf() < HARVESTER_SHARE

## What both players of a co-op match see and hear when a round starts.
func present_wave_begin() -> void:
	if overlay == "shop":
		resume_run()
	var kind_label := str(MissionDirector.WAVES[mission.wave_kind].label)
	if story.enabled and story.stage == "evac":
		var goal := "Bringt Nadja zum Landeplatz und haltet ihn, bis der Helikopter unten ist."
		if not mission.task_of("jammer").is_empty():
			goal = "Schaltet den Störsender aus, damit der Pilot euch findet."
		elif not mission.task_of("flare").is_empty():
			goal = "Zündet das Landefeuer und sichert das Signal."
		hud.announce("LETZTE RUNDE  ·  EVAKUIERUNG", goal)
	elif modifier != "":
		hud.announce("RUNDE %02d" % wave + ("" if kind_label == "" else "  ·  " + kind_label), "MODIFIKATION  ·  %s  –  %s" % [MODIFIERS[modifier].label, modifier_note()], 6.5)
	else:
		hud.announce("RUNDE %02d" % wave + ("" if kind_label == "" else "  ·  " + kind_label), "Infizierte im Anmarsch. Haltet die Zugänge.")
	# New briefings already give the immediate order. Avoid a second, generic call.
	if not mission.tasks.any(func(t: Dictionary) -> bool: return t.kind in ["leak", "purge", "breach", "jammer", "flare", "witness", "coldchain", "archive", "sequence"]):
		_say(mission.opening_cue(), 7.0)
	sounds.play_sound("wave")
	# The shop closes for as long as the infected attack: the shopkeeper hides.
	cabin.set_shop_open(false)
	sounds.play_at("thud", shop_position())

## Which operators come in a round. In the story: those that are due (see plan_operators),
## one at a time, not beside a Crusher and not in the last round. In the endless night:
## by the round's number alone.
func operators_for(round_number: int, crusher: bool) -> Array:
	if not operators_enabled:
		return []
	if endless:
		var rule: Dictionary = OPERATOR_ENDLESS
		if round_number < int(rule.first) or (round_number - int(rule.first)) % int(rule.every) != 0:
			return []
		var kinds: Array = Operator.KINDS.duplicate()
		kinds.shuffle()
		return kinds.slice(0, 3 if round_number >= int(rule.three) else (2 if round_number >= int(rule.two) else 1))
	if operators_due.is_empty() or crusher or round_number >= ROUNDS.size() or round_number < int(operators_due[0][0]):
		return []
	return [str((operators_due.pop_front() as Array)[1])]

## Decides at the start of a night of the story which operators will come, and when.
func plan_operators() -> void:
	operators_due.clear()
	if endless or not operators_enabled:
		return
	var count: int = int(OPERATOR_COUNT.get(level, 2))
	var kinds: Array = Operator.KINDS.duplicate()
	kinds.shuffle()
	var rounds: Array = OPERATOR_ROUNDS[count]
	for i in range(count):
		operators_due.append([int(rounds[i]), str(kinds[i])])

## An operator has come through the fence: both players are told, and he says hello.
func operator_arrived(who: Operator) -> void:
	var name_shown := str(who.spec.label)
	notice(name_shown, "", 3.0)
	# He has the first word; command explains him afterwards, the first time one comes.
	op_radio(who.kind, "op_arrive", 6.0, true)
	tell_once("operator", "operator_seen", 8.0)

## An operator's bar is empty: he breaks off. The Fireteam gets what he was worth.
func operator_driven_off(who: Operator, source: Node = null) -> void:
	enemy_defeated(who, true, false, source)
	stats[who.kind] = int(stats.get(who.kind, 0)) + 1
	notice("%s ZIEHT SICH ZURÜCK" % who.spec.label, "+%d ◈" % int(round(int(who.spec.reward) * float(rules.get("loot", 1.0)))), 4.0)
	op_radio(who.kind, "op_leave", 6.0, true)

## An operator says something on the Fireteam's own radio, for both players. Small talk
## waits its turn and is dropped when the channel is busy; `must` lines are always said.
func op_radio(speaker: String, cue: String, seconds: float = 6.0, must: bool = false) -> void:
	if not must and (radio_busy > 0.0 or not radio_queue.is_empty()):
		return
	_say(cue, seconds, speaker)
	if not hive.on:
		net.send_radio(cue, seconds, speaker)

## A flashbang thrown at the survivors has gone off: whoever sees it is blinded, the squad
## holds its fire for a moment. In a co-op match the host tells the guest.
func blind(center: Vector3) -> void:
	if net.joined:
		return
	show_blind(center)
	net.send_blind(center)
	for mate in team:
		if not mate.down and mate.global_position.distance_to(center) < BLIND_REACH * 0.8:
			var query := PhysicsRayQueryParameters3D.create(center, mate.global_position + Vector3(0, 1.5, 0), 1)
			if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
				mate.hold_fire = maxf(mate.hold_fire, 2.6)

## What such a flashbang does to the player of this machine: white, and a ringing in the
## ears, the more the closer it was and the straighter he looked at it.
func show_blind(center: Vector3) -> void:
	fx.explosion(center, 2.4, "growth")
	sounds.play_at("pop", center, 5.0)
	var eye: Vector3 = player.camera.global_position
	var gap := eye.distance_to(center)
	if gap > BLIND_REACH or player.down:
		return
	var query := PhysicsRayQueryParameters3D.create(center, eye, 1)
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return
	var facing := (-player.camera.global_basis.z).dot((center - eye).normalized())
	var strength := clampf(1.2 - gap / BLIND_REACH, 0.0, 1.0) * lerpf(BLIND_AWAY, 1.0, clampf(facing * 0.5 + 0.5, 0.0, 1.0))
	if strength > 0.05:
		hud.blind(strength)
		sounds.play_sound("ring", lerpf(-14.0, 0.0, strength))

## (2026-11-17) Now and then a plain infected of a horde comes as a Spiker (Infected.TYPES.spiker): from the
## second round on, one in SPIKER_SHARE, never more than SPIKER_MOST at once. Not in the checks, which count kinds.
const SPIKER_SHARE := 0.06
const SPIKER_MOST := 2
const SPIKER_FROM := 2

func horde_kind(kind: String) -> String:
	if kind != "mauler" or check_mode or wave < SPIKER_FROM or randf() >= SPIKER_SHARE:
		return kind
	var standing := 0
	for node in get_tree().get_nodes_in_group("infected"):
		if (node as Infected).kind == "spiker" and not (node as Infected).dead:
			standing += 1
	return "spiker" if standing < SPIKER_MOST else kind

## Spawns the next queued infected, or a specific kind for tests and previews.
## `at`: the place it stands at (INF: it comes through one of the gaps).
func spawn_enemy(forced_kind: String = "", visual: String = "", at: Vector3 = Vector3.INF) -> Infected:
	var kind := forced_kind
	if kind == "":
		kind = farm_events.swap(horde_kind("mauler" if spawn_queue.is_empty() else str(spawn_queue.pop_front())))
	if kind == "cru_shield" and forced_kind == "":
		# A wall of shields is no fight any more: while one stands, the next comes without.
		var standing := 0
		for node in get_tree().get_nodes_in_group("infected"):
			if (node as Infected).kind == "cru_shield" and not (node as Infected).dead:
				standing += 1
		if standing >= SHIELD_LIMIT:
			kind = "cru_assault"
	var human: bool = Infected.TYPES[kind].get("human", false)
	var enemy: Infected = body_for(kind)
	enemy.game = self
	enemy.wave = maxi(1, wave)
	enemy.kind = kind
	enemy.visual_kind = visual
	var index := _pick_spawn()
	if human:
		# A squad comes through the fence together, four at a time by the same gap.
		if cru_gate < 0 or cru_gate_uses >= 4 or cru_gate >= cabin.spawn_points.size():
			cru_gate = index
			cru_gate_uses = 0
		index = cru_gate
		cru_gate_uses += 1
	last_spawn = index
	enemy.position = cabin.spawn_points[index] + Vector3(randf_range(-1.2, 1.2), 0.08, randf_range(-1.2, 1.2))
	if at == Vector3.INF and kind == "fire_zombie":
		# (Out of the fire, when one burns: FarmEvents.)
		at = farm_events.ember()
	if at != Vector3.INF:
		enemy.position = at + Vector3(0, 0.08, 0)
	if kind == "harvester":
		# It drives in from the edge of the yard, not through a gap.
		var gate := Harvester.entry(self)
		if gate != Vector3.INF:
			enemy.position = gate
	enemy.net_id = next_net_id
	next_net_id += 1
	enemies.add_child(enemy)
	net.send_spawn(enemy)
	spawned_this_wave += 1
	# (The jungle's monkeys belong to no round: see enemy_defeated.)
	if not Infected.TYPES[kind].get("apart", false):
		alive_count += 1
	if kind == "bear" and (not is_instance_valid(boss) or boss.dead):
		boss = enemy
	if kind == "crusher":
		boss = enemy
		hud.announce("CRUSHER", "", 3.0)
		sounds.play_at("roar", enemy.position + Vector3.UP * 2, 2.0)
	elif kind == "juggernaut" and (not is_instance_valid(boss) or boss.dead):
		# (His bar says who it is; no banner.)
		boss = enemy
	elif kind == "ripper" and forced_kind == "" and randf() < 0.5:
		sounds.play_at("dog_howl", enemy.position + Vector3.UP, 4.0)
	return enemy

## The right kind of body for a kind of enemy: an operator, a soldier, or one of the infected.
static func body_for(kind: String) -> Infected:
	if kind == "reisser":
		return preload("res://scripts/reisser.gd").new()
	var spec: Dictionary = Infected.TYPES[kind]
	if spec.get("boss", false):
		return BossMutant.new()
	if spec.get("operator", false):
		return Operator.new()
	if spec.get("prowler", false):
		return Prowler.new()
	if spec.get("shark", false):
		return Shark.new()
	if spec.get("harvester", false):
		return Harvester.new()
	if spec.get("monkey", false):
		return Monkey.new()
	if spec.get("mutant", false):
		return Mutant.new()
	return CruSoldier.new() if spec.get("human", false) else Infected.new()

## The infected come out of the gas on the side where the survivors are: through one of
## the nearer gaps in the fence, never the same one twice in a row.
func _pick_spawn() -> int:
	var anchor := player.global_position
	if is_instance_valid(net.remote) and net.remote.is_targetable() and (player.down or randf() < 0.5):
		anchor = net.remote.global_position
	var order: Array = range(cabin.spawn_points.size())
	order.sort_custom(func(a: int, b: int) -> bool: return cabin.spawn_points[a].distance_squared_to(anchor) < cabin.spawn_points[b].distance_squared_to(anchor))
	var near: Array = order.slice(0, maxi(4, int(order.size() * 0.55)))
	near.erase(last_spawn)
	return order[0] if near.is_empty() else near[randi() % near.size()]

## Puts the Stalker into the world. It does not count towards the round.
func spawn_stalker(at: Vector3, mode: String, prey: Node3D) -> Infected:
	var enemy := Infected.new()
	enemy.game = self
	enemy.wave = maxi(1, wave)
	enemy.kind = "stalker"
	enemy.haunt = mode
	enemy.prey = prey
	enemy.position = at + Vector3(0, 0.08, 0)
	enemy.net_id = next_net_id
	next_net_id += 1
	enemies.add_child(enemy)
	if mission.stalker_health > 0.0:
		enemy.health = mission.stalker_health
	net.send_spawn(enemy)
	return enemy

## The living survivor closest to `from`. The one already being chased is preferred a
## little, and a survivor on another storey counts as further away.
## Takes out the survivors whose bodies are gone (a co-op partner who left, a body freed
## with the others). Their entries would stop every loop over the typed list with an error.
func prune_survivors() -> void:
	for i in range(survivors.size() - 1, -1, -1):
		if not is_instance_valid(survivors[i]):
			survivors.remove_at(i)

func nearest_survivor(from: Vector3, current: Node3D = null) -> Node3D:
	prune_survivors()
	var best: Node3D = player
	var best_gap := INF
	for candidate in survivors:
		if not is_instance_valid(candidate) or not candidate.is_targetable():
			continue
		var span: Vector3 = candidate.global_position - from
		var gap := Vector2(span.x, span.z).length() + absf(span.y) * 2.5
		# Somebody the hunters overlook seems further away to them than he is.
		if candidate is Teammate:
			gap *= (candidate as Teammate).overlooked
		else:
			gap *= kit.seems(candidate)
		if candidate == current:
			gap *= 0.75
		if gap < best_gap:
			best_gap = gap
			best = candidate
	return best

## Everyone earns the full reward; their spending and sales remain independent.
func earn_tokens(amount: int) -> void:
	credits += maxi(0, amount)
	if not net.joined:
		income_total += maxi(0, amount)

## `killer` is the teammate who made the kill; empty means the player.
func enemy_defeated(enemy: Infected, by_team: bool, headshot: bool, killer: Node = null) -> void:
	if enemy.kind == "stalker":
		# It was never part of the round. Killing it is rare and ends its visits.
		if by_team:
			mission.stalker_dead = true
			notice("DER STALKER IST TOT", "+%d ◈" % int(enemy.spec.reward), 4.0)
	elif enemy.spec.get("apart", false):
		# (The monkeys of the jungle: no part of any round, see JungleLevel.)
		pass
	else:
		alive_count = maxi(0, alive_count - 1)
	if enemy == boss:
		boss = null
	if not by_team:
		return
	var points: int = int(round((int(enemy.spec.score) + (50 if headshot else 0)) * float(rules.score)))
	earn_tokens(int(round(int(enemy.spec.reward) * float(rules.get("loot", 1.0)))))
	score += points
	stats.kills += 1
	var human: bool = enemy.spec.get("human", false)
	if enemy is Operator:
		pass
	elif human:
		stats.cru_kills += 1
		_check_squad_gone()
	elif enemy.kind != "mauler":
		stats.special_kills += 1
	var sort: String = "common" if enemy.spec.get("apart", false) else Skills.kind_of(enemy)
	if killer == null:
		kills += 1
		player.scored(enemy.kind, sort, headshot)
		hud.kill_feed(str(enemy.spec.label), points, headshot)
		net.send_feed("PARTNER · %s" % enemy.spec.label, points, headshot, true, false)
		praise(enemy, headshot)
	elif killer is RemoteSurvivor:
		(killer as RemoteSurvivor).kills += 1
		hud.kill_feed("PARTNER · %s" % enemy.spec.label, points, headshot, true)
		net.send_feed(str(enemy.spec.label), points, headshot, false, true)
		net.send_scored(enemy.kind, sort, headshot)
	else:
		hud.kill_feed("%s · %s" % [killer.label, enemy.spec.label], points, headshot, true)
	if enemy.kind != "crusher":
		# Soldiers carry what a survivor needs; the infected rarely do.
		var roll := randf() / float(rules.drops) * (0.45 if human else 1.0) / (1.0 + kit.luck())
		if roll < 0.05:
			drop_pickup(enemy.global_position, "health")
		elif roll < 0.16:
			drop_pickup(enemy.global_position, "ammo")
		drops.fallen(enemy)

## The last soldier of a C.R.U. squad is down and no more are on their way.
func _check_squad_gone() -> void:
	for kind in spawn_queue:
		if kind.begins_with("cru_"):
			return
	for node in get_tree().get_nodes_in_group("infected"):
		if node is CruSoldier and not node.dead:
			return
	radio("cru_cleared", 5.0)

## A shot was fired along this line. C.R.U. soldiers it passes close by may throw
## themselves out of the way.
func alarm(origin: Vector3, direction: Vector3) -> void:
	if net.joined:
		return
	for node in get_tree().get_nodes_in_group("infected"):
		var trooper := node as CruSoldier
		if trooper == null or trooper.dead:
			continue
		var to: Vector3 = trooper.global_position + Vector3(0, 1.1, 0) - origin
		var along := to.dot(direction)
		if along > 1.0 and along < 70.0 and (to - direction * along).length() < 1.3:
			trooper.threatened()

## True where the air would hurt a survivor without a mask: beyond the fence, in gas that
## drifts over the yard, in a pocket, on a flooded ground floor, or in a Medic's cloud.
func toxic_at(pos: Vector3) -> bool:
	if cabin.is_toxic(pos) or gas.toxic_at(pos):
		return true
	for node in get_tree().get_nodes_in_group("infected"):
		if (node as Infected).in_cloud(pos):
			return true
	return false

## What kind of gas lies at a place: "toxic" wherever the air hurts (toxic_at), one of the
## other kinds of GasField.KINDS, or "".
func gas_kind_at(pos: Vector3) -> String:
	return "toxic" if toxic_at(pos) else gas.kind_at(pos)

## Which way something at a named place of the map looks (0 on maps that do not say).
func facing_of(place: String) -> float:
	var table: Variant = cabin.get("facings")
	return float((table as Dictionary).get(place, 0.0)) if table is Dictionary else 0.0

## Height of the floor of a storey: 0 ground, 1 upper floor, 2 the cellar.
func floor_height(level: int) -> float:
	return cabin.level_height(level) if cabin.has_method("level_height") else level * CabinMap.STOREY

func complete_wave() -> void:
	mission.end_round()
	gas.end_round()
	story.round_over(wave)
	_set_modifier("")
	earn_tokens(100)
	score += int(round(500 * float(rules.score)))
	if not endless and wave >= ROUNDS.size():
		radio("victory", 8.0)
		finish(true)
		return
	phase = "preparing"
	preparation_left = 0.0
	idle_wait = randf_range(8.0, 12.0)
	for mate in team:
		mate.revive(true)
	present_wave_done()
	net.send_round("done", wave)

## What both players of a co-op match see and hear when a round is survived.
func present_wave_done() -> void:
	_say("round_clear", 6.0)
	if player.down:
		player.get_up()
	# A round that is survived patches everybody up and brings half the ammunition back.
	player.health = minf(100, player.health + healing(ROUND_HEAL))
	player.resupply(Survivor.ROUND_AMMO)
	var mended := "volle Heilung" if healing(ROUND_HEAL) >= 100.0 else "+%d HP" % int(healing(ROUND_HEAL))
	hud.announce("RUNDE %02d ÜBERSTANDEN" % wave, "+100 ◈ · %s · halbe Munition zurück · Der Waffenshop ist geöffnet." % mended, 5)
	var speaker := squad_voice()
	if speaker != null and randf() < 0.6:
		bark(speaker, speaker.look, "clear")
	sounds.play_sound("clear")
	cabin.set_shop_open(true)
	sounds.play_at("click", shop_position())
	weapon_finds.round_over(wave)

## Test helper (F2): clears the current round at once.
func skip_round() -> void:
	if phase == "preparing":
		begin_wave()
	spawn_queue.clear()
	for node in get_tree().get_nodes_in_group("infected"):
		(node as Infected).receive_hit(99999, Vector3.FORWARD)

# ---------------------------------------------------------------- hazards

## Blast damage for the Charger and the Striker's growths. Walls shield the survivor.
## `armour`: factor on what it does to soldiers and bosses; `daze`: seconds whoever lives
## through it stands dazed (both a grenadier's, see Skills); `by`: the co-op partner, if it
## was his (the kills are his then).
func explode(center: Vector3, radius: float, player_damage: float, infected_damage: float, style: String, source: Node = null, armour: float = 1.0, daze: float = 0.0, by: Node = null, player_blast: bool = false) -> void:
	fx.explosion(center, radius, style)
	# ("boomer": the second exploding infected - no bang, something wet and heavy.)
	sounds.play_at("pop" if style == "growth" else ("boomer_burst" if style == "boomer" else "explosion"), center)
	net.send_explosion(center, radius, player_damage, style)
	prune_survivors()
	for survivor in survivors:
		# A blast without harm for the survivors (a Charger that burnt out) leaves them be.
		if player_damage <= 0.0 or not is_instance_valid(survivor) or not survivor.takes_local_damage() or not survivor.is_targetable():
			continue
		var chest: Vector3 = survivor.global_position + Vector3(0, 0.9, 0)
		var distance := chest.distance_to(center)
		if distance < radius:
			var query := PhysicsRayQueryParameters3D.create(center, chest, 1)
			var shielded := not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
			var falloff := 1.0 - distance / radius
			survivor.receive_damage(player_damage * float(rules.harm) * (0.35 + 0.65 * falloff) * (0.3 if shielded else 1.0), center, style if style in ["frag", "blast"] else "burst")
			if survivor == player and style == "growth" and not shielded:
				hud.flash(Color(1.0, 0.97, 0.82), 0.3 + 0.6 * falloff)
	player.shake_from(center, 1.0, radius * 4.0)
	# The gnomes of the Weed high live on this machine only: every machine's blasts reach its own.
	WeedVisions.blast(self, center, radius, infected_damage)
	if net.joined:
		# The host works out what the blast does to the infected.
		return
	blasting = true
	boards.blast(center, radius, infected_damage)
	mycelium.blast(center, radius, infected_damage)
	for node in get_tree().get_nodes_in_group("infected"):
		var enemy := node as Infected
		if enemy == source or enemy.dead:
			continue
		var gap := enemy.blast_gap(center)
		if gap < radius:
			# Whom it kills it throws up and away, hardest close to the middle.
			var throw := clampf(infected_damage / 14.0, 4.0, 8.0) * (1.0 - 0.5 * gap / radius)
			var bastion := enemy.kind == Counters.BASTION
			if bastion:
				enemy.cue("brace")
			var damage := infected_damage * (0.05 if bastion else 1.0)
			enemy.hit_hard(damage * (1.0 - 0.6 * gap / radius) * (armour if Skills.armoured(enemy) else 1.0), (enemy.global_position - center).normalized(), false, by, throw, 0.45)
			if player_blast and enemy.dead:
				counters.blast_kill()
			if daze > 0.0 and not enemy.dead and not bastion:
				enemy.stun(daze)
	blasting = false

## A shell from the launcher has gone off: of the survivors it hurts only the one who fired
## it (as a grenade would, on his own machine) - never a companion, and never the partner
## in a co-op match. The rest is a grenade's blast that spares every survivor.
func shell_blast(center: Vector3, shooter: Node, radius: float, survivor_damage: float, infected_damage: float) -> void:
	var survivor := shooter as Survivor
	if survivor != null and is_instance_valid(survivor) and survivor.takes_local_damage() and survivor.is_targetable():
		var reach := radius * (1.0 + skills.value("blast_reach"))
		var chest: Vector3 = survivor.global_position + Vector3(0, 0.9, 0)
		var distance := chest.distance_to(center)
		if distance < reach:
			var query := PhysicsRayQueryParameters3D.create(center, chest, 1)
			var shielded := not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
			var falloff := 1.0 - distance / reach
			survivor.receive_damage(survivor_damage * float(rules.harm) * (0.35 + 0.65 * falloff) * (0.3 if shielded else 1.0), center, "blast")
	blast(center, radius, 0.0, infected_damage)

## The blast of a grenade or a mine. In a co-op match the host works it out.
## `style` is "frag" for a grenade the C.R.U. threw: ballistic plates help against those.
## What the survivor of this machine sets off is wider, harder on armour or dazes with a
## grenadier's abilities. `mate`: the companion who threw it, whom those do nothing for.
func blast(center: Vector3, radius: float, survivor_damage: float, infected_damage: float, style: String = "blast", mate: Node = null) -> void:
	var armour := 1.0
	var daze := 0.0
	if style == "blast" and mate == null:
		radius *= 1.0 + skills.value("blast_reach")
		armour += skills.value("blast_armour")
		daze = skills.value("blast_daze")
	if net.joined:
		net.request_blast(center, radius, survivor_damage, infected_damage, armour, daze)
	else:
		explode(center, radius, survivor_damage, infected_damage, style, null, armour, daze, null, style == "blast" and mate == null)

## A gas grenade has come to rest: a cloud spreads from it, in a room as well as outside.
## In a co-op match the host decides; the guest gets the cloud with the next report.
func gas_burst(center: Vector3) -> void:
	if net.joined:
		return
	gas.burst(fx.floor_below(center + Vector3.UP * 0.3))

## (v0.79) A medpack is set down: the host lays it for both (MedpackField).
func medpack_drop(at: Vector3) -> void:
	var floor_at := fx.floor_below(at + Vector3.UP * 0.4)
	if net.joined:
		net.request_medpack(floor_at)
		return
	medpacks.drop(floor_at)
	net.send_medpack(floor_at)

## A heal grenade has come to rest: its field opens there (HealField). In a co-op match the
## host opens it for both. `level`: what it does beyond healing (HealField.RAISES ...).
func heal_burst(center: Vector3, level: int = 0) -> void:
	if net.joined:
		net.request_heal(center, level)
		return
	var at := fx.floor_below(center + Vector3.UP * 0.3)
	heal.open(at, level)
	net.send_heal(at, level)

## A Molotov cocktail has burst: the ground around it burns for a while. In a co-op match
## the host lights the fire for both. `by`: the partner, if the bottle was his.
func fire_burst(center: Vector3, by: Node = null, tame: bool = false) -> void:
	if net.joined:
		net.request_fire(center, tame)
		return
	var at := fx.floor_below(center + Vector3.UP * 0.3)
	fire.ignite(at, by, tame)
	net.send_fire(at, tame)

## Fire on an enemy: it goes round a shield, and whoever it touches burns on for a while.
## `source`: who gets the credit (empty for the player of this machine). `tame`: whoever
## lit it has the medic's ability that lets it go off harmlessly while it burns.
func scorch(enemy: Infected, damage: float, direction: Vector3, source: Node = null, seconds: float = 2.5, tame: bool = false) -> void:
	# Before the hit: the hit itself may be what sets a Charger off.
	if tame:
		enemy.burn_tame = true
	blasting = true
	enemy.receive_hit(damage * enemy.fire_share(), direction, false, source)
	blasting = false
	enemy.ignite(seconds, source, tame)

## A flashbang goes off: the infected that can see it reel for a few seconds.
func flash_bang(center: Vector3) -> void:
	if net.joined:
		net.request_flash(center)
		return
	show_flash(center)
	net.send_flash(center)
	for node in get_tree().get_nodes_in_group("infected"):
		var enemy := node as Infected
		var gap := enemy.global_position.distance_to(center)
		if enemy.dead or gap > 11.0:
			continue
		var query := PhysicsRayQueryParameters3D.create(center, enemy.global_position + Vector3(0, 1.0, 0), 1)
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			enemy.stun(5.5 - gap * 0.25)

## What a flashbang looks and sounds like, on both machines of a co-op match.
func show_flash(center: Vector3) -> void:
	fx.explosion(center, 2.4, "growth")
	sounds.play_at("pop", center, 5.0)
	var gap := player.global_position.distance_to(center)
	if gap < 9.0:
		hud.flash(Color(1.0, 1.0, 1.0), 0.25 + 0.7 * (1.0 - gap / 9.0))

## What a shop item costs right now, or -1 if the player cannot use another one.
func item_price(id: String) -> int:
	var data: Dictionary = Survivor.GOODS[id]
	match id:
		"mask":
			return -1 if player.mask_level >= 4 else price(int(data.prices[player.mask_level]))
		"vest":
			if player.armor >= 50.0:
				return -1
		"armor":
			if player.armor >= 100.0:
				return -1
		"plates":
			return -1 if player.plate_level >= data.prices.size() else price(int(data.prices[player.plate_level]))
		"sling":
			return -1 if player.extra_slots >= data.prices.size() else price(int(data.prices[player.extra_slots]))
		"heal_kit":
			return -1 if player.heal_level >= data.prices.size() else price(int(data.prices[player.heal_level]))
		"squad_armor", "squad_ammo":
			# Only for somebody who has a squad with him.
			var level := int(squad_levels[id])
			return -1 if team.is_empty() or level >= data.prices.size() else price(int(data.prices[level]))
		_:
			if int(player.items[id]) >= player.pocket(id):
				return -1
	return price(int(data.price))

## Buys gear or consumables at the open shop counter.
func buy_item(id: String) -> bool:
	if (state != "shop" and overlay != "shop") or not _at_counter() or not Survivor.GOODS.has(id):
		return false
	var cost := item_price(id)
	if cost < 0 or credits < cost:
		return false
	credits -= cost
	net.spend(cost)
	if squad_levels.has(id):
		squad_levels[id] = int(squad_levels[id]) + 1
		for mate in team:
			mate.outfit(int(squad_levels.squad_armor), int(squad_levels.squad_ammo))
		_gear_up_call()
	else:
		player.take_item(id)
	sounds.play_menu("buy")
	hud.refresh_counter()
	return true

## A squad upgrade was bought: one of the living companions says so.
func _gear_up_call() -> void:
	var living: Array = team.filter(func(mate: Teammate) -> bool: return not mate.down and not mate.unarmed)
	if not living.is_empty():
		var mate: Teammate = living.pick_random()
		bark(mate, mate.look, "gear_up")

## Buys a part for a weapon the survivor owns and fits it. A part that is owned already
## is put on or taken off for nothing.
func buy_part(id: String, part: String) -> bool:
	if (state != "shop" and overlay != "shop") or not _at_counter():
		return false
	if not Survivor.ATTACHMENTS.has(id) or not Survivor.ATTACHMENTS[id].has(part) or not player.inventory.has(id):
		return false
	if player.owns_part(id, part):
		sounds.play_menu("equip")
	else:
		var cost := price(int(Survivor.ATTACHMENTS[id][part].price))
		if credits < cost:
			return false
		credits -= cost
		net.spend(cost)
		sounds.play_menu("buy")
	player.fit(id, part)
	hud.refresh_counter()
	return true

## Takes a pickup away, also for the co-op partner who did not grab it.
func remove_pickup(id: int) -> void:
	for crate in pickups.get_children():
		if int(crate.get_meta("id")) == id:
			crate.queue_free()

## `id` is given when the host of a co-op match announces a pickup it dropped.
func drop_pickup(pos: Vector3, kind: String, id: int = 0) -> void:
	if id == 0:
		id = next_pickup_id
		next_pickup_id += 1
		net.send_pickup(id, pos, kind)
	var crate := preload("res://scripts/pickup_view.gd").build(kind)
	crate.set_meta("id", id)
	crate.set_meta("kind", kind)
	crate.set_meta("age", 0.0)
	pickups.add_child(crate)
	var ground := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.8, pos + Vector3.DOWN * 2.0, 1))
	var floor_y := (ground.position as Vector3).y if not ground.is_empty() and (ground.normal as Vector3).y > 0.5 else pos.y
	crate.set_meta("floor", floor_y)
	crate.global_position = Vector3(pos.x, floor_y + 0.012, pos.z)
	crate.rotation.y = fmod(float(id) * 2.4, TAU)

func _update_pickups(delta: float) -> void:
	for crate in pickups.get_children():
		var age: float = crate.get_meta("age") + delta
		crate.set_meta("age", age)
		# (A crate of throwables lies until it is found: GrenadeFinds.)
		var kind := str(crate.get_meta("kind"))
		if age > (GearFinds.life_of(kind) if GearFinds.mine(kind) else 30.0) + farm_events.keeps(crate.position) and kind != GrenadeFinds.KIND:
			crate.queue_free()
		elif kind == "supply":
			# (Opened with [E]: GearFinds.use.)
			continue
		elif Vector2(crate.position.x - player.position.x, crate.position.z - player.position.z).length() < 1.2 and absf(player.position.y - float(crate.get_meta("floor"))) < 1.5:
			if crate.get_meta("kind") == GrenadeFinds.KIND:
				if not finds.take(player, crate):
					continue
			elif GearFinds.mine(kind):
				if player.down or not drops.take(crate):
					continue
			elif crate.get_meta("kind") == "ammo":
				if player.reserve >= player.max_reserve():
					continue
				player.reserve = mini(player.max_reserve(), player.reserve + player.magazine_size())
				hud.kill_feed("MUNITION", 0, false)
			else:
				if player.health >= 100:
					continue
				player.health = minf(100, player.health + healing(35.0))
				hud.kill_feed("VERBANDSPÄCKCHEN", 0, false)
			sounds.play_sound("pickup")
			net.send_pickup_gone(int(crate.get_meta("id")))
			crate.queue_free()

func _on_thunder(delay: float) -> void:
	if state in ["playing", "menu"]:
		get_tree().create_timer(delay).timeout.connect(func() -> void: sounds.play_sound("thunder", -delay * 3.0))

# ---------------------------------------------------------------- stations

## Whether the survivor stands at a station of this kind ("shop", "upgrade"). In the test
## room the counter and the bench are wherever he is.
func _at(kind: String) -> bool:
	if sandbox.on:
		return true
	var station := closest_station()
	return not station.is_empty() and station.kind == kind

## Whether the survivor stands at an equipment station of the second mission
## (HiveStations): its counter sells attachments, gear, what is used up and what the squad
## wears - no weapons, and no tree of abilities is changed there.
func gear_only() -> bool:
	if sandbox.on:
		return false
	var station := closest_station()
	return not station.is_empty() and station.kind == "gear"

## Whether he stands at a counter that sells: a weapon shop, or an equipment station.
func _at_counter() -> bool:
	return _at("shop") or gear_only()

func closest_station() -> Dictionary:
	var best := {}
	var best_distance := 2.1
	for station in cabin.stations:
		# (v0.95: grown over in the garden laboratory until burnt free - PuzzleGarden.)
		if (station as Dictionary).has("overgrown"):
			continue
		var pos: Vector3 = station.pos
		var distance := Vector2(player.position.x - pos.x, player.position.z - pos.z).length()
		if distance < best_distance and absf(player.position.y - pos.y) < 1.5:
			best_distance = distance
			best = station
	return best

## A teammate lying within arm's reach.
func fallen_mate() -> Teammate:
	var squad: Array = team.duplicate()
	if is_instance_valid(story.nadja):
		squad.append(story.nadja)
	# (v0.95) Somebody a riddle of a room has the squad bring through it (PuzzleDissection).
	if is_instance_valid(escorted):
		squad.append(escorted)
	for mate in squad:
		if mate.down and mate.visual.head_position().distance_to(player.global_position + Vector3(0, 0.5, 0)) < 2.6:
			return mate
	return null

## An order for the whole squad. "hold" sends it to the spot under the crosshair; if that
## is no floor within reach, everyone holds where they stand.
func command_squad(order: String) -> void:
	if team.is_empty() or not is_playing():
		return
	squad_order = order
	var spot := Vector3.INF
	if order == "hold":
		var from := player.camera.global_position
		var query := PhysicsRayQueryParameters3D.create(from, from - player.camera.global_basis.z * 30.0, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and (hit.normal as Vector3).y > 0.6:
			spot = hit.position
	var side := Basis(Vector3.UP, player.rotation.y) * Vector3.RIGHT
	for i in range(team.size()):
		var mate := team[i]
		mate.order = order
		mate.repath_left = 0.0
		if order == "hold":
			var post: Vector3 = mate.global_position if spot == Vector3.INF else spot + side * (1.1 if i % 2 == 1 else -1.1)
			# Onto the nearest spot a body can actually stand on.
			var cell := cabin.nearest_cell(post)
			mate.hold_point = Vector3(cell.x * CabinMap.CELL, floor_height(cabin.level_of(post)), cell.y * CabinMap.CELL)
	if hold_marker == null:
		hold_marker = MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.5
		ring.outer_radius = 0.57
		ring.rings = 28
		ring.ring_segments = 6
		hold_marker.mesh = ring
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(0.45, 0.9, 1.0)
		hold_marker.material_override = glow
		hold_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hold_marker)
	hold_marker.visible = spot != Vector3.INF
	if hold_marker.visible:
		hold_marker.global_position = spot + Vector3(0, 0.04, 0)
	hud.kill_feed("TEAM  ·  %s" % ORDER_CALLS[order], 0, false, true)
	sounds.play_sound("click")
	var speaker := squad_voice()
	if speaker != null:
		bark(speaker, speaker.look, "order_" + order)

## The teammate closest to the player that is not down itself; it is the one that helps
## a downed player.
func rescuer() -> Teammate:
	var best: Teammate = null
	var best_gap := INF
	for mate in team:
		if not mate.down:
			var gap := mate.global_position.distance_squared_to(player.global_position)
			if gap < best_gap:
				best_gap = gap
				best = mate
	return best

func rescued_by(mate: Teammate) -> void:
	bark(mate, mate.look, "rescue")
	player.get_up()
	stats.revives += 1
	mate.tally.revives += 1
	hud.kill_feed("%s hilft dir auf" % mate.label, 0, false, true)
	sounds.play_sound("equip")

func _spawn_team() -> void:
	var slots := {profile.squad[0]: Vector3(-2.0, 0, 2.3), profile.squad[1]: Vector3(2.2, 0, 2.6)}
	for look in slots:
		var mate := Teammate.new()
		mate.game = self
		mate.look = look
		mate.slot = slots[look]
		mate.facing = player.rotation.y
		mates.add_child(mate)
		mate.global_position = player.global_position + Basis(Vector3.UP, player.rotation.y) * (slots[look] as Vector3)
		team.append(mate)
		survivors.append(mate)

func aims_at_object(node: Node3D) -> bool:
	return preload("res://scripts/interaction_focus.gd").aimed(self, node)

func focused_object() -> Node3D:
	if hive.on:
		var objective: Dictionary = hive.coop.nearby_use()
		if objective.has("node"):
			return objective.node
		var aside: Node3D = hive.side_focus()
		if aside != null:
			return aside
		return weapon_finds.focused_object() if weapon_finds.focused_object() != null else drops.focused_object()
	var thing: Node3D = mission.focused_object()
	if thing != null:
		return thing
	if weapon_finds.focused_object() != null:
		return weapon_finds.focused_object()
	return drops.focused_object() if drops.focused_object() != null else boards.focused_object()

func interaction_progress() -> float:
	var progress := maxf(help_share(), wave_hold_share())
	progress = maxf(progress, maxf(mission.use_share(), boards.use_share()))
	if hive.on and hive.progress >= 0.0:
		progress = maxf(progress, hive.progress)
	return clampf(progress, 0.0, 1.0)

func interaction_prompt() -> String:
	if player.clung_by != null:
		return "[E] SCHNELL DRÜCKEN  ·  %s abschütteln  %d %%" % [str(player.clung_by.spec.label).capitalize(), int(clampf(player.clung_by.shaken, 0.0, 1.0) * 100.0)]
	if player.mist_exposure > 0:
		if gas.flood_strength > GasField.BITE and absf(player.position.x) < CabinMap.HX and absf(player.position.z) < CabinMap.HZ:
			return "GIFTGAS · Nach oben!"
		if cabin.gas_zone == "lab" and cabin.is_toxic(player.position):
			return "GIFTGAS · Raus aus dem Labor! Ventil draußen schließen."
		return "GIFTGAS · Raus aus dem Gas!" if not cabin.is_toxic(player.position) else "GIFTGAS · Zurück zum Haus!"
	if kit.gas != "" and kit.gas != "toxic" and not kit.masked and weapon_finds.prompt() == "" and drops.prompt() == "":
		return str(GasField.KINDS[kit.gas].breath)
	if player.down:
		var helper := rescuer()
		if helper != null and not net.active:
			return "Am Boden · %s kommt dir zu Hilfe" % helper.label
		return "Am Boden · Dein Mitspieler kann dir mit [E] aufhelfen"
	var fallen := fallen_mate()
	if fallen != null:
		return "[E] halten  ·  %s aufhelfen" % fallen.label
	if partner_needs_help():
		return "[E] halten  ·  Mitspieler aufhelfen"
	if not hive.coop.fallen_nearby().is_empty():
		return "[E] halten · Begleiter aufhelfen"
	if hive.on:
		var hint := hive.prompt()
		if hint != "":
			return hint
	if sandbox.on and sandbox.convoy_prompt() != "":
		return sandbox.convoy_prompt()
	var task_prompt := mission.prompt()
	if task_prompt != "":
		return task_prompt
	if weapon_finds.prompt() != "":
		return weapon_finds.prompt()
	if drops.prompt() != "":
		return drops.prompt()
	if boards.prompt() != "":
		return boards.prompt()
	var station := closest_station()
	if station.is_empty():
		if player.ammo == 0 and player.reserve == 0 and Survivor.kind_of(player.current_weapon) != "special":
			return "Keine Munition · Nächster Versorgungspunkt [E]" if hive.on else "Keine Munition · Lagerraum im Haus oder Scheune [E]"
		return ""
	match station.kind:
		"ammo": return "Die Spezialwaffe lädt sich durch Abschüsse auf · andere Waffe in die Hand nehmen" if Survivor.kind_of(player.current_weapon) == "special" else "[E] %s-Munition auffüllen · %d ◈" % [player.weapon_label(), price(60)]
		"health": return "[E] +%d Gesundheit · %d ◈" % [int(healing(50.0)), price(100)]
		"upgrade": return "[E] Werkbank: %s verbessern" % player.weapon_label()
		"shop": return "[E] Waffenshop öffnen" if cabin.shop_open else "Waffenshop geschlossen · öffnet nach der Runde"
		"gear": return "[E] Ausrüstung: Aufsätze, Schutz, Granaten  ·  Waffen gibt es am Waffenschrank"
	return ""

## [E] is held at the side of somebody who is down (called every frame while it is): a
## companion gets up while it is held and stands after REVIVE_SECONDS; a co-op partner is
## told that he is up when the time is over. A medic is twice as fast, and whom he raises
## may be safe for a moment (Skills). True if somebody is being helped.
func help_up(delta: float) -> bool:
	var pace := 1.0 + skills.value("lift")
	if player.down:
		return false
	if not hive.coop.fallen_nearby().is_empty():
		return true
	var fallen := fallen_mate()
	if fallen != null:
		if fallen.lift(delta, pace):
			fallen.ward_left = skills.value("raise_ward")
			bark(fallen, fallen.look, "thanks")
			stats.revives += 1
			tally.revives += 1
		return true
	if partner_needs_help():
		partner_lift += delta * pace
		partner_lift_held = Teammate.LIFT_GRACE
		if partner_lift >= REVIVE_SECONDS:
			partner_lift = 0.0
			net.send_revive(skills.value("raise_ward"))
			stats.revives += 1
			tally.revives += 1
		return true
	return false

## How far along the help is that the player is giving (0 to 1; 0: he helps nobody).
func help_share() -> float:
	var nearby: Dictionary = hive.coop.fallen_nearby()
	if not nearby.is_empty():
		return clampf(float(nearby.get("lifted", 0.0)) / REVIVE_SECONDS, 0.0, 1.0)
	var fallen := fallen_mate()
	if fallen != null:
		return clampf(fallen.lifted / REVIVE_SECONDS, 0.0, 1.0)
	return clampf(partner_lift / REVIVE_SECONDS, 0.0, 1.0) if partner_needs_help() else 0.0

## The co-op partner lies within arm's reach.
func partner_needs_help() -> bool:
	return is_instance_valid(net.remote) and net.remote.down and net.remote.global_position.distance_to(player.global_position) < 2.8

func interact() -> void:
	if player.down:
		return
	if player.clung_by != null:
		interact_blocked_until = Time.get_ticks_msec() + 600
		# Every press loosens the Leech's grip; as a guest the host is told.
		if net.joined:
			net.send_shake(player.clung_by.net_id)
			player.clung_by.shaken = minf(1.0, player.clung_by.shaken + Infected.SHAKE_STEP)
		else:
			player.clung_by.shake()
		return
	if Time.get_ticks_msec() < interact_blocked_until:
		return
	if fallen_mate() != null or partner_needs_help():
		# Helping somebody up takes holding the key (see help_up): a press is its beginning.
		return
	if not hive.coop.fallen_nearby().is_empty():
		return
	if hive.on and hive.use():
		return
	if sandbox.on and sandbox.use_convoy():
		return
	if mission.interact():
		return
	if weapon_finds.use():
		return
	if drops.use():
		return
	if boards.use():
		return
	var station := closest_station()
	if station.is_empty():
		return
	if station.kind == "shop":
		if cabin.shop_open:
			open_shop()
		else:
			hud.announce("WAFFENSHOP GESCHLOSSEN", "Die Händlerin versteckt sich unter dem Tresen. Nach der Runde verkauft sie wieder.", 1.8)
			sounds.play_sound("click", 0.0, 0.7)
		return
	if station.kind == "upgrade":
		open_bench()
		return
	if station.kind == "gear":
		open_shop()
		return
	var cost := 0
	match station.kind:
		"ammo":
			if Survivor.kind_of(player.current_weapon) == "special":
				return
			if player.reserve == player.max_reserve():
				hud.announce("MUNITION VOLL", "Deine Reservemunition ist bereits aufgefüllt.", 1.7)
				return
			cost = price(60)
		"health":
			if player.health >= 100:
				hud.announce("ALLES IN ORDNUNG", "Du hast volle Gesundheit.", 1.7)
				return
			cost = price(100)
	if credits < cost:
		# Recovery prevents a permanent softlock after every bullet has been spent.
		if station.kind == "ammo" and player.ammo + player.reserve == 0:
			player.reserve = player.magazine_size()
			hud.announce("NOTRESERVE", "Ein Magazin kostenlos. Jeder Treffer zählt.", 2)
			sounds.play_sound("buy")
			return
		hud.announce("ZU WENIG TOKENS", "Abschüsse und überlebte Runden bringen Nachschub.", 2)
		return
	credits -= cost
	net.spend(cost)
	match station.kind:
		"ammo": player.reserve = player.max_reserve()
		"health": player.health = minf(100, player.health + healing(50.0))
	sounds.play_sound("buy")
	hud.announce("VERSORGT", station.title + " · Einsatzbereit.", 1.6)

## A radio line: subtitle and recording. Lines never talk over each other; one that
## arrives while another is heard waits, and when too many pile up the oldest is dropped.
func _say(cue: String, seconds: float = 7.0, speaker: String = "") -> void:
	# The second mission has one queue for everything that is said in it (HiveDirector).
	if hive.on and state not in ["menu", "win", "lose"]:
		hive.heard(cue, seconds, speaker)
		return
	radio_queue.append([cue, seconds, speaker])
	while radio_queue.size() > 4:
		radio_queue.pop_front()
	_run_radio(0.0)

func _run_radio(delta: float) -> void:
	radio_busy -= delta
	if radio_busy > 0.0 or radio_queue.is_empty():
		return
	var entry: Array = radio_queue.pop_front()
	speak_radio(str(entry[0]), float(entry[1]), str(entry[2]) if entry.size() > 2 else "")

## Says a radio line now: the recording, and its words on the radio's panel. Returns the
## seconds until the channel is free again (0 if there was nothing to say). `tint`: the
## ink of the words, for a speaker who is not command.
func speak_radio(cue: String, seconds: float, intruder: String = "", tint: Color = Color(0, 0, 0, 0)) -> float:
	if hive.on and net.hosting:
		net.send_radio(cue, seconds, intruder)
	# From the moment Nadja is out of her cell the voice of command is not Coleman's - and
	# in the second mission not until the channel has been cleared at the station.
	Radio.hijacked = (story.enabled and story.stage in ["escort", "evac", "done"]) or hive.channel_taken()
	# A line of command, or somebody else who has got into the channel (an operator).
	var line := Radio.pick(cue) if intruder == "" else Radio.bark(intruder, cue)
	if line.is_empty():
		return 0.0
	var length := 0.0
	if intruder != "":
		sounds.play_sound("glitch", -9.0)
	if str(line.sound) != "":
		length = sounds.play_voice(str(line.sound), bool(line.get("fake", false)))
		if bool(line.get("fake", false)):
			story.heard_fake(length)
	if length > 0.0:
		seconds = length + 0.7
		radio_busy = length + 0.35
	else:
		# Only read, not heard: the next line may follow sooner.
		radio_busy = minf(seconds, 3.0)
	hud.radio("%s:  %s" % [line.name, line.text], seconds, tint if tint.a > 0.0 else (Operator.TINT if intruder != "" else Color(0, 0, 0, 0)))
	return radio_busy

## (v1.00, Henry) Whose calls are also read on the radio's panel, not only heard.
const CAPTIONED := ["simon"]

## The words of a call on the radio's panel, as long as nothing of the mission is said there.
func caption(line: Dictionary, length: float) -> void:
	if radio_busy > 0.0 or Time.get_ticks_msec() < talk_until:
		return
	hud.radio_label.text = "%s:  %s" % [line.name, line.text]
	hud.radio_label.add_theme_color_override("font_color", HiveDirector.INK.get(str(line.speaker), SurvivalHUD.RADIO_INK))
	hud.radio_left = length + 0.7

## Somebody who stands in the world calls something out: a squad member, a C.R.U. soldier,
## the shopkeeper. Nobody talks over himself, and the C.R.U. take turns.
func bark(who: Node3D, speaker: String, cue: String, volume: float = 0.0, scripted: bool = false) -> bool:
	# The soldiers of the C.R.U. have several voices and take turns as one.
	var unit := speaker.begins_with("cru")
	var key: Variant = "cru" if unit else who.get_instance_id()
	var now := Time.get_ticks_msec()
	if now < int(bark_until.get(key, 0)):
		return false
	# While the mission's own dialogue is heard, the squad keeps its small talk to itself.
	if who is Teammate and now < talk_until and not cue in URGENT_CALLS:
		return false
	# (v0.95, Henry) ... and at the stations, while the story still has words waiting - also in
	# the breaths between them -, nothing of the squad's own breaks in (HiveDirector.story_telling).
	if who is Teammate and not scripted and not cue in URGENT_CALLS and hive.story_telling():
		return false
	# The squad's small talk is rationed (SQUAD_QUIET, MATE_QUIET, CALL_REST); lines of the
	# mission's own script are not.
	var rationed: bool = who is Teammate and not scripted and not cue in URGENT_CALLS
	var own_key := "quiet_%d" % who.get_instance_id()
	var cue_key := "quiet_%d_%s" % [who.get_instance_id(), cue]
	if rationed and (now < int(bark_until.get("quiet_squad", 0)) or now < int(bark_until.get(own_key, 0)) or now < int(bark_until.get(cue_key, 0))):
		return false
	var line := Radio.bark(speaker, cue)
	# A voice that has not recorded a line leaves it to the first voice of the unit.
	if unit and (line.is_empty() or str(line.sound) == ""):
		line = Radio.bark("cru", cue)
	if line.is_empty() or str(line.sound) == "":
		return false
	var length := sounds.speak_at(str(line.sound), who.global_position + Vector3(0, 1.6, 0), volume)
	bark_until[key] = now + int((length + (1.6 if unit else 0.5)) * 1000.0)
	if speaker in CAPTIONED and length > 0.0:
		caption(line, length)
	if rationed and length > 0.0:
		var after := now + int(length * 1000.0)
		# (v0.86) The second mission has much talk of its own: the squad keeps quieter there.
		var slower := HIVE_QUIET if hive.on else 1.0
		bark_until["quiet_squad"] = after + int(SQUAD_QUIET * slower * 1000.0)
		bark_until[own_key] = after + int(MATE_QUIET * slower * 1000.0)
		bark_until[cue_key] = after + int(float(CALL_REST.get(cue, CALL_REST_DEFAULT)) * 1000.0)
	return length > 0.0

## The member of the squad nearest to a place calls something out about it, if one stands
## within `reach` of it. Not more often than every few seconds for the same thing.
func squad_call(cue: String, at: Vector3, reach: float, pause: float = 12.0) -> bool:
	var now := Time.get_ticks_msec()
	if now < int(bark_until.get("call_" + cue, 0)):
		return false
	var nearest: Teammate = null
	for mate in team:
		if not mate.down and mate.global_position.distance_to(at) < reach and (nearest == null or mate.global_position.distance_to(at) < nearest.global_position.distance_to(at)):
			nearest = mate
	if nearest == null or not bark(nearest, nearest.look, cue):
		return false
	bark_until["call_" + cue] = now + int(pause * 1000.0)
	return true

## One of the squad calls something out that the squad as a whole says only every `pause`
## seconds (a pack around it, the leader down): whoever comes to it first says it.
func squad_says(mate: Teammate, cue: String, pause: float, volume: float = 0.0) -> bool:
	var now := Time.get_ticks_msec()
	if now < int(bark_until.get("call_" + cue, 0)) or not bark(mate, mate.look, cue, volume):
		return false
	bark_until["call_" + cue] = now + int(pause * 1000.0)
	return true

## The survivor has put an enemy down in a way that is worth a word: with a shot to the
## head, or one of the special infected. Whoever of the squad stands near him has that
## word for it - now and then, not every time (`sure`: every time; for the checks).
func praise(enemy: Infected, headshot: bool, sure: bool = false) -> bool:
	var special: bool = enemy.kind != "mauler" and not enemy.spec.get("human", false)
	if player.down or not (special or headshot):
		return false
	if not sure and randf() > (PRAISE_SPECIAL if special else PRAISE_HEAD):
		return false
	return squad_call("praise", player.global_position, PRAISE_REACH, PRAISE_PAUSE)

## Whether the class and its choices may be changed right now: before and after a mission,
## and anywhere in the test room - never in the middle of one.
func may_switch_class() -> bool:
	return state in ["menu", "win", "lose"] or sandbox.on

## Puts a class in force, at once and for nothing, and keeps that in the profile. True if
## it could. (A co-op partner is told nothing of it: what reaches him is worked out from
## the class in force at the moment it happens.)
func choose_class(id: String) -> bool:
	if not may_switch_class() or not skills.choose(id):
		return false
	profile.skill_tree = skills.chosen
	profile.save()
	_fit_class()
	return true

## Chooses A (0) or B (1) at a stage (0 to 3) of a class and keeps it in the profile.
func choose_option(id: String, stage: int, option: int) -> bool:
	if not may_switch_class() or not skills.pick(id, stage, option):
		return false
	profile.skills = skills.picks.duplicate(true)
	profile.save()
	_fit_class()
	return true

## In the test room the change counts at once: the special weapon comes along, full.
func _fit_class() -> void:
	if sandbox.on and skills.special() != "":
		player.inventory[skills.special()] = player.new_record(skills.special())

## One member of the squad that is on its feet, picked at random; null if there is none.
func squad_voice() -> Teammate:
	var able: Array = []
	for mate in team:
		if not mate.down:
			able.append(mate)
	return null if able.is_empty() else able[randi() % able.size()]

## A radio line for both players of a co-op match.
func radio(cue: String, seconds: float = 7.0) -> void:
	_say(cue, seconds)
	if not hive.on:
		net.send_radio(cue, seconds)

## Keeps something the player has set in a menu for the next start. Automatic runs keep
## nothing.
func keep_setting(section: String, key: String, value: Variant) -> void:
	if not profile.stored:
		return
	var settings := ConfigFile.new()
	settings.load("user://nachtwache.cfg")
	settings.set_value(section, key, value)
	settings.save("user://nachtwache.cfg")

## The settings' sliders: how loud everything, the music, the effects or the voices are.
func set_volume(bus: String, value: float) -> void:
	sounds.set_volume(bus, value)
	keep_setting("audio", bus, value)

## Fills the screen or goes back to a window: F11, Alt+Enter and the menu's button.
func toggle_fullscreen() -> void:
	var window := get_window()
	var filling := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	window.mode = Window.MODE_WINDOWED if filling else Window.MODE_FULLSCREEN
	keep_setting("video", "fullscreen", not filling)

## The 3D resolution a machine starts with until its player picks one in the menu. A Mac
## with a Retina display draws four pixels for every point of its screen: half is plenty.
func default_render_scale() -> float:
	if OS.get_name() != "macOS":
		return 1.0
	return clampf(1.0 / maxf(1.0, DisplayServer.screen_get_scale()), 0.5, 1.0)

## Draws the 3D picture with a share of the window's pixels and blows it up; below full
## size it is sharpened again on the way. `keep` writes the choice to the settings file.
func set_render_scale(value: float, keep: bool = true) -> void:
	render_scale = clampf(value, 0.3, 1.0)
	var view := get_viewport()
	view.scaling_3d_scale = render_scale
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if render_scale > 0.99 else Viewport.SCALING_3D_MODE_FSR
	# Bounced light and reflections on the farm only at the larger sizes.
	if is_instance_valid(farm):
		farm.set_rich_light(render_scale >= default_render_scale() * 0.8 - 0.01)
	if keep and profile.stored:
		var settings := ConfigFile.new()
		settings.load("user://nachtwache.cfg")
		settings.set_value("video", "scale", render_scale)
		settings.save("user://nachtwache.cfg")

## The menu's 3D button: the next smaller size, and after the smallest the full one again.
func next_render_scale() -> void:
	var index := 0
	for i in range(RENDER_SCALES.size()):
		if absf(float(RENDER_SCALES[i]) - render_scale) < 0.03:
			index = i
	set_render_scale(float(RENDER_SCALES[(index + 1) % RENDER_SCALES.size()]))
	hud.show_menu(hud.current_menu)

## What the graphics page offers besides the size of the picture: the frame rates that
## can be capped to (0: not at all), and the steps of edge smoothing.
const FPS_LIMITS := [0, 60, 90, 120, 144]
const SMOOTHING := [["AUS", Viewport.MSAA_DISABLED], ["2×", Viewport.MSAA_2X], ["4×", Viewport.MSAA_4X]]
var hole_level := BulletHoles.DEFAULT_LEVEL

func vsync_on() -> bool:
	return DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED

func set_vsync(on: bool, keep: bool = true) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED)
	if keep:
		keep_setting("video", "vsync", on)

## The frame rate the game is held to: an index into FPS_LIMITS.
func fps_limit_index() -> int:
	return maxi(0, FPS_LIMITS.find(Engine.max_fps))

func set_fps_limit(index: int, keep: bool = true) -> void:
	index = clampi(index, 0, FPS_LIMITS.size() - 1)
	Engine.max_fps = int(FPS_LIMITS[index])
	if keep:
		keep_setting("video", "fps_limit", index)

func smoothing_index() -> int:
	for i in range(SMOOTHING.size()):
		if int(SMOOTHING[i][1]) == int(get_viewport().msaa_3d):
			return i
	return 0

func set_smoothing(index: int, keep: bool = true) -> void:
	index = clampi(index, 0, SMOOTHING.size() - 1)
	get_viewport().msaa_3d = int(SMOOTHING[index][1]) as Viewport.MSAA
	if keep:
		keep_setting("video", "smoothing", index)

## How many bullet holes stay (BulletHoles.LEVELS): an index.
func set_hole_level(index: int, keep: bool = true) -> void:
	hole_level = clampi(index, 0, BulletHoles.LEVELS.size() - 1)
	holes.set_limit(int(BulletHoles.LEVELS[hole_level][1]))
	if keep:
		keep_setting("video", "holes", hole_level)

## (v0.93) The shadows of the map's lamps (the moon's and the flashlight's stay as they are):
## HOCH soft, as built; MITTEL hard edges (the soft ones cost the most, 1.4 ms a frame on the
## farm); NIEDRIG none at all (2.1 ms). An index into SHADOW_LEVELS.
const SHADOW_LEVELS := ["HOCH", "MITTEL", "NIEDRIG"]
var shadow_level := 0

func set_shadow_level(index: int, keep: bool = true) -> void:
	shadow_level = clampi(index, 0, SHADOW_LEVELS.size() - 1)
	apply_shadow_level()
	if keep:
		keep_setting("video", "shadows", shadow_level)

## Sets the lamps of the map that is in the world to the chosen shadows; what they were
## built with is kept on them (metadata), so that HOCH puts it back.
func apply_shadow_level() -> void:
	if not is_instance_valid(cabin):
		return
	cabin.set_meta("shadows_set", true)
	for node in cabin.find_children("*", "Light3D", true, false):
		var lamp := node as Light3D
		if lamp is DirectionalLight3D:
			continue
		if not lamp.has_meta("built_shadow"):
			if shadow_level == 0:
				continue
			lamp.set_meta("built_shadow", lamp.shadow_enabled)
			lamp.set_meta("built_size", lamp.light_size)
		var cast := bool(lamp.get_meta("built_shadow"))
		# (The test room's flat light holds the shadows off itself; it puts them back later.)
		if not lamp.has_meta("look_shadow"):
			lamp.shadow_enabled = cast and shadow_level < 2
		lamp.light_size = float(lamp.get_meta("built_size")) if shadow_level == 0 else 0.0

## A radio line that is only worth saying once a night.
func tell_once(key: String, cue: String, seconds: float = 6.0) -> void:
	if told.has(key) or net.joined:
		return
	told[key] = true
	radio(cue, seconds)

## A banner for both players of a co-op match.
func notice(title: String, detail: String, seconds: float = 3.0) -> void:
	hud.announce(title, detail, seconds)
	net.send_notice(title, detail, seconds)

## What something costs on this difficulty, rounded to fives.
func price(base: int) -> int:
	return int(round(base * float(rules.prices) * (1.0 - (minf(0.5, kit.value("shop")) if kit != null else 0.0)) / 5.0)) * 5

## What medicine restores on this difficulty.
func healing(base: float) -> float:
	return base * float(rules.healing)

func shop_position() -> Vector3:
	for station in cabin.stations:
		if station.kind == "shop":
			return (station.pos as Vector3) + Vector3(0, 1.6, 0.3)
	return Vector3.ZERO

# The terrain and other test maps can have a shop menu without a physical sign.
func _show_shop_label(shown: bool) -> void:
	var sign_node := cabin.get_node_or_null("WeaponShopLabel") as Node3D
	if sign_node != null:
		sign_node.visible = shown

func open_shop() -> void:
	if not is_playing() or (not cabin.shop_open and not sandbox.on): return
	if net.active:
		# A co-op match keeps running behind the shop menu.
		overlay = "shop"
		player.menu_open = true
	else:
		pause_run()
		state = "shop"
	if cabin.has_method("shop_view_at"):
		_aim_shop_camera(cabin.shop_view_at(player.global_position))
	shop_camera.current = true
	_show_shop_label(false)
	# An equipment station opens with its own list; the lockers keep the one they had.
	if gear_only():
		locker_tab = hud.shop_tab
		hud.shop_tab = str(closest_station().get("tab", "gear"))
	hud.show_menu("shop")

## The choice of one weapon out of three (WeaponFinds, HiveCaches): {title, offers, rares
## (weapon -> what makes it a rare one), stays (whether the weapon that goes stays there),
## take (called with the one that was chosen)}.
var pick: Dictionary = {}

func open_pick(choice: Dictionary) -> void:
	if not is_playing() or overlay != "":
		return
	pick = choice
	if net.active:
		# A co-op match keeps running behind the choice.
		overlay = "pick"
		player.menu_open = true
	else:
		pause_run()
		state = "pick"
	sounds.play_menu("equip")
	hud.show_menu("pick")

func take_pick(id: String) -> void:
	if state != "pick" and overlay != "pick":
		return
	resume_run()
	(pick.take as Callable).call(id)

## What a weapon the survivor carries is worth when it is traded in for another one.
func trade_in(id: String) -> int:
	# (A rare one, found in a cache of the second mission, is worth a little more.)
	return price(int(round(int(Survivor.WEAPONS[id].price) * TRADE_IN * (HiveCaches.RARE_WORTH if player.inventory.has(id) and player.inventory[id].has("rare") else 1.0))))

## The weapon that goes when `id` is bought: `instead_of` if that is one of those that can
## make room (Survivor.replaceable), otherwise the one Survivor.to_replace names; "" if
## there is room anyway.
func outgoing(id: String, instead_of: String = "") -> String:
	var old: String = player.to_replace(id)
	return instead_of if old != "" and instead_of != "" and player.replaceable(id).has(instead_of) else old

## What a weapon costs on the shelf.
func shelf(id: String) -> int:
	return price(int(Survivor.WEAPONS[id].price))

## What buying a weapon costs right now: its price, less what the weapon is worth that has
## to go because there is no place for both.
func weapon_cost(id: String, instead_of: String = "") -> int:
	var old := outgoing(id, instead_of)
	return shelf(id) - (0 if old == "" else trade_in(old))

## Buys a weapon at the open shop counter. Two primary slots come issued, three with
## the sling: without a place for it, the new one replaces a weapon of the same kind, which
## is traded in - `instead_of`, if the buyer named one that can make room.
func buy_weapon(id: String, instead_of: String = "") -> bool:
	if (state != "shop" and overlay != "shop") or not _at("shop"): return false
	if not Survivor.WEAPONS.has(id) or player.inventory.has(id): return false
	# The farm's shop sells every regular weapon, elsewhere only the standard ones: the others are
	# found there. The special one comes with the class.
	if not weapon_finds.stocks(id): return false
	var old := outgoing(id, instead_of)
	var cost := weapon_cost(id, instead_of)
	if credits < cost: return false
	credits -= cost
	net.spend(cost)
	player.unlock(id)
	if old != "":
		player.drop_weapon(old)
	sounds.play_menu("buy")
	hud.refresh_counter()
	return true

## Buys a melee weapon, or switches back to the free weapon bash.
func buy_melee(id: String) -> bool:
	if (state != "shop" and overlay != "shop") or not _at_counter() or not Survivor.MELEE_WEAPONS.has(id):
		return false
	if not player.melee_owned.has(id):
		var cost := price(int(Survivor.MELEE_WEAPONS[id].price))
		if credits < cost:
			return false
		credits -= cost
		player.melee_owned.append(id)
	player.melee_weapon = id
	sounds.play_menu("equip")
	hud.refresh_counter()
	return true

## Sells a carried weapon, with its upgrades. The issued fallback pistol always stays.
func sell_weapon(id: String) -> bool:
	if id == "pistol" or Survivor.kind_of(id) == "special": return false
	if (state != "shop" and overlay != "shop") or not _at("shop"): return false
	if not player.inventory.has(id) or player.other_weapon(id) == "": return false
	var worth := trade_in(id)
	if id == player.current_weapon:
		player.equip_weapon(player.other_weapon(id), true)
	player.drop_weapon(id)
	credits += worth
	net.spend(-worth)
	sounds.play_menu("buy")
	hud.refresh_counter()
	return true

# ---------------------------------------------------------------- the workbench

## Opens the workbench's menu: the weapons carried and what can be done to each.
func open_bench() -> void:
	if not is_playing(): return
	if net.active:
		# A co-op match keeps running behind the menu.
		overlay = "bench"
		player.menu_open = true
	else:
		pause_run()
		state = "bench"
	hud.show_menu("bench")

## What the next level of a line of the workbench costs for a weapon, or -1 if there is
## none (the line is full, or does nothing for this weapon).
func upgrade_price(id: String, line: String) -> int:
	if not player.inventory.has(id) or not Survivor.UPGRADES.has(line) or not Survivor.upgrade_fits(id, line):
		return -1
	var prices: Array = Survivor.UPGRADES[line].prices
	var have: int = player.upgrade(id, line)
	return -1 if have >= prices.size() else price(int(prices[have]))

## Buys the next level of a line of the workbench, for the weapon in hand or another one
## that is carried. The survivor has to stand at the bench.
func buy_upgrade(line: String, id: String = "") -> bool:
	if id == "":
		id = player.current_weapon
	if not _at("upgrade"): return false
	var cost := upgrade_price(id, line)
	if cost < 0 or credits < cost: return false
	credits -= cost
	net.spend(cost)
	player.raise(id, line)
	sounds.play_menu("buy")
	hud.refresh_counter()
	return true

# ---------------------------------------------------------------- flow

func pause_run() -> void:
	wave_hold = 0.0
	wave_flashlight_pending = false
	if net.active:
		# Nobody can stop time for the other player; only the menu opens.
		overlay = "pause"
		player.menu_open = true
		hud.show_menu("pause")
		return
	state = "paused"
	player.controlled = false
	# Only the coordinator and HUD remain active so Escape and buttons still work.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for node in [player, cabin, enemies, pickups, fx, sounds, ordnance, mission]:
		node.process_mode = Node.PROCESS_MODE_PAUSABLE
	get_tree().paused = true
	hud.show_menu("pause")

## The test room's menu. The room keeps running behind it.
func open_test() -> void:
	if not is_playing() or not sandbox.on:
		return
	overlay = "test"
	player.menu_open = true
	hud.show_menu("test")

func resume_run() -> void:
	var from_shop := (state == "shop" or overlay == "shop") and not sandbox.on
	get_tree().paused = false
	process_mode = Node.PROCESS_MODE_PAUSABLE
	overlay = ""
	player.menu_open = false
	state = "playing"
	player.controlled = true
	player.camera.current = true
	_show_shop_label(true)
	hud.hide_menu()
	if locker_tab != "":
		hud.shop_tab = locker_tab
		locker_tab = ""
	if not check_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if from_shop and not hive.on:
			mission.shop_scare()

## Co-op lobby: open a match for a partner, or join one.
func host_match() -> void:
	# The checks leave the router alone, unless one is told to try it (--mp-router).
	net.host(not check_mode or "--mp-router" in OS.get_cmdline_user_args())
	hud.show_menu("host")

func join_match(address: String) -> void:
	net.join(address)
	hud.show_menu("join")

func leave_lobby() -> void:
	net.close()
	hud.show_menu("main")

func return_to_menu() -> void:
	get_tree().paused = false
	process_mode = Node.PROCESS_MODE_PAUSABLE
	overlay = ""
	player.menu_open = false
	if net.active and state != "menu":
		net.close()
	state = "menu"
	player.controlled = false
	sandbox.end()
	# (The test room begins on the farm again when it is chosen in the menu.)
	sandbox.visit_id = ""
	hive.end()
	_clear_match_nodes()
	use_map(false)
	preview_camera.current = true
	menu_light.show()
	_show_shop_label(true)
	hud.play_ui.hide()
	hud.show_menu("main")

func finish(victory: bool) -> void:
	# The test room has no end and leaves nothing behind.
	if sandbox.on:
		return_to_menu()
		return
	net.send_finish(victory)
	var squad := "KOOP" if net.active else ("TEAM" if not team.is_empty() else "SOLO")
	var before := Skills.experience(profile.totals)
	last_place = profile.record(Profile.board(level, mode), {
		"map_id": 2 if hive.on else (1 if cabin == farm else 3),
		"variant": ("endless" if hive.on and hive.endless else "mission") if hive.on else mode,
		"length": str(hive.night.get("length", profile.length)) if hive.on else "",
		"score": score, "round": (hive.order.find(hive.stage) + 1) if hive.on else wave, "seconds": int(elapsed), "victory": victory, "kills": stats.kills,
		"special_kills": stats.special_kills, "cru_kills": stats.cru_kills, "revives": stats.revives,
		"phantom": stats.phantom, "havoc": stats.havoc, "ghost": stats.ghost,
		"objectives": stats.objectives, "team": squad, "date": Time.get_date_string_from_system()
	})
	# What the night was worth to the classes.
	var after := Skills.experience(profile.totals)
	last_gain = {"xp": after - before, "level": Skills.level_of(after), "raised": Skills.level_of(after) - Skills.level_of(before), "stages": Skills.stages_at(Skills.level_of(after)) - Skills.stages_at(Skills.level_of(before))}
	skills.measure(profile.totals)
	# A won mission gives a crate, opened in the menu (KISTEN): (v0.95) on every level,
	# the plain one on the easy levels, the good ones on the hard (Rewards.earn).
	# (v0.88) In the second mission the night's length makes the win worth more
	# (Rewards.earn_night); the endless night has given its crates while it ran.
	if victory and hive.on:
		crates_won.append_array(rewards.earn_night(level, str(hive.night.get("length", "medium"))))
	elif victory and rewards.earn(level):
		crates_won.append(str(Rewards.TIER_OF.get(level, "hard")))
	crate_won = not crates_won.is_empty()
	_pay(victory)
	overlay = ""
	player.menu_open = false
	state = "win" if victory else "lose"
	player.controlled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.play_ui.hide()
	hud.end_reveal = not check_mode
	hud.show_menu(state)

## (v1.00) What a mission that was played to its end is worth in DIENSTMARKEN, won or lost:
## the rounds (in the second mission the stages, in an endless night there the minutes),
## the enemies, the tasks and the victory, more on a harder level - and now and then a
## piece of gear for a week beside it, on every level.
func pay_of(victory: bool) -> Dictionary:
	var rounds: float = 8.0 * wave
	if hive.on:
		rounds = elapsed / 60.0 * 5.0 if hive.endless else 12.0 * maxi(0, hive.order.find(hive.stage))
	var base: float = rounds + int(stats.kills) / 10.0 + 5.0 * int(stats.objectives) + (60.0 if victory else 0.0)
	var who := kit.who()
	var sum := base * float(rules.score) * (1.0 + kit.value("marks") + profile.service_bonus(who))
	return {"marks": int(round(sum)), "found": marks_found, "who": who}

func _pay(victory: bool) -> void:
	last_pay = pay_of(victory)
	var who := str(last_pay.who)
	profile.service[who] = int(profile.service.get(who, 0)) + 1
	profile.earn(int(last_pay.marks))
	gear_won = ""
	if check_mode:
		return
	if randf() < (0.35 if victory else (0.12 if (hive.on and hive.order.find(hive.stage) >= 3) or wave >= 5 else 0.0)):
		gear_won = drops.pick_gear()
		rewards.add(gear_won, GearFinds.GEAR_DAYS)

func _on_focus_lost() -> void:
	if is_playing() and not check_mode and not net.active:
		pause_run()

func time_string() -> String:
	return "%02d:%02d" % [int(elapsed) / 60, int(elapsed) % 60]

func quit_game() -> void:
	get_tree().quit()

func _run_smoke_test() -> void:
	# Integration checks execute in the real Godot physics world.
	var runner = load("res://scripts/verification.gd").new()
	add_child(runner)
	await runner.run(self)

func _run_ui_review() -> void:
	var runner = load("res://tools/ui_review.gd").new()
	add_child(runner)
	await runner.run(self)

func _run_coop_session_check() -> void:
	var runner = load("res://tools/coop_session_check.gd").new()
	runner.name = "CoopCheck"
	runner.game = self
	add_child(runner)
	await runner.run()

func _run_mp_test(as_host: bool) -> void:
	# Two instances on one PC play a short co-op match against each other's reports.
	var runner = load("res://scripts/verification.gd").new()
	add_child(runner)
	await runner.coop(self, as_host)

## Where the Crusher's head is hit: in each pose (walking, guarding, leaping, striking,
## roaring, stooping) real rays from the survivor go to the eyes of the model and a little
## above and below them, and a real shot goes at its eyes; prints what they struck and
## what the shot took, and with --capture-dir pictures with the hit zones drawn over it.
##   hid.sh "--crusher-head" <capture folder>   (or headless, without pictures)
func _run_crusher_head() -> void:
	var runner = load("res://scripts/verification.gd").new()
	add_child(runner)
	await runner.crusher_head(self, _capture_dir() if "--shots" in OS.get_cmdline_user_args() else "")

## How long a Crusher lasts against every weapon (see the checks' crusher_ttk).
func _run_crusher_ttk() -> void:
	var runner = load("res://scripts/verification.gd").new()
	add_child(runner)
	await runner.crusher_ttk(self)

## How the squad keeps up across levels (scripts/squad_check.gd).
func _run_squad_check() -> void:
	var runner = load("res://scripts/squad_check.gd").new()
	add_child(runner)
	await runner.run(self)

func _run_bot_check() -> void:
	# A scripted survivor plays the real match loop at high speed and reports problems.
	var runner = load("res://scripts/verification.gd").new()
	add_child(runner)
	await runner.bot(self)

func _capture(folder: String, file: String) -> void:
	for i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(file))

func _place_player(pos: Vector3, yaw_degrees: float, pitch_degrees: float = 0.0) -> void:
	player.position = pos
	player.velocity = Vector3.ZERO
	player.rotation.y = deg_to_rad(yaw_degrees)
	player.camera.rotation.x = deg_to_rad(pitch_degrees)

func _capture_dir() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			return arg.trim_prefix("--capture-dir=")
	return "res://"

## A screenshot from a free camera, without the first-person weapon.
func _capture_from(folder: String, file: String, from: Vector3, target: Vector3, fov: float = 60.0) -> void:
	var observer := Camera3D.new()
	observer.cull_mask = 1
	observer.fov = fov
	add_child(observer)
	# A lamp on the camera, like the player's flashlight, so the subject can be seen.
	var lamp := SpotLight3D.new()
	lamp.light_energy = 3.2
	lamp.spot_range = 30
	lamp.spot_angle = 40
	lamp.light_volumetric_fog_energy = 0.2
	observer.add_child(lamp)
	observer.global_position = from
	observer.look_at(target)
	observer.current = true
	await _capture(folder, file)
	player.camera.current = true
	observer.queue_free()

## Pictures of the figures of 2026-10-16 (--figures-check --capture-dir=<folder>, optional
## --figures=prowler,sharks,pool): the Prowler that has fed in every clip, four moments of
## each, from the side and from the front, with its head's hit zone drawn in red; both
## sharks in every clip, lifted out of the water; and the sharks in the test pool - on
## patrol, giving warning at an open edge, lunging, holding a survivor in the water.
func _run_figures_check() -> void:
	var folder := _capture_dir()
	var parts := "prowler,sharks,pool"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--figures="):
			parts = arg.trim_prefix("--figures=")
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	await tick.call(1.0)
	start_run(true)
	await tick.call(1.0)
	hud.banner_left = 0
	hud.visible = false
	sandbox.frozen = true
	sandbox.god = true
	var yard: Vector3 = cabin.points.yard_south
	if "prowler" in parts:
		for look in ["prowler_elite", "prowler"]:
			var beast: Infected = spawn_enemy("prowler", look)
			beast.position = yard + Vector3(0, 0.05, -6.0)
			await get_tree().physics_frame
			beast.set_physics_process(false)
			beast.model.rotation.y = 0.0
			var body := beast.model as ProwlerVisual
			body.state = "stagger"
			body.busy_left = 9999.0
			# The head's hit zone, made visible.
			var mark := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = float(beast.spec.head_size)
			ball.height = ball.radius * 2.0
			mark.mesh = ball
			var red := StandardMaterial3D.new()
			red.albedo_color = Color(1.0, 0.1, 0.1, 0.35)
			red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mark.material_override = red
			beast.head_box.add_child(mark)
			var clips: Array = ["idle", "stalk", "trot", "run", "leap", "slash_l", "slash_r", "slam", "bite", "flinch", "stagger", "roar", "death", "turn_l", "turn_r", "pivot_l", "pivot_r", "brake", "shake", "pin", "charge_wind", "charge", "sweep", "spit"]
			if look == "prowler":
				clips = ["idle", "run", "bite", "pin"]
			var centre: Vector3 = beast.global_position + Vector3(0, 0.75, 0)
			for clip in clips:
				var length: float = body.player.get_animation(clip).length
				for step in range(4):
					body.player.play(clip)
					body.player.seek(length * step / 4.0 + 0.001, true)
					body.player.advance(0.0)
					await get_tree().process_frame
					beast.head_box.global_position = body.skull_position()
					await _capture_from(folder, "prowler_%s_%s_%d_side.png" % [look, clip, step], centre + Vector3(5.2, 0.4, 0), centre, 50.0)
					await _capture_from(folder, "prowler_%s_%s_%d_front.png" % [look, clip, step], centre + Vector3(2.4, 0.9, -3.8), centre, 50.0)
			sandbox.clear()
			await tick.call(0.2)
	if "sharks" in parts:
		var pool := sandbox.shark_pool()
		for look in ["shark3"]:
			var shark := Shark.spawn_in(self, pool.water, Vector3.INF, look)
			shark.set_physics_process(false)
			# Lifted over the deck, to be seen whole.
			var at := pool.arrival + Vector3(0, 1.3, -3.0)
			shark.global_position = at
			shark.heading = Vector3.RIGHT
			shark.model.rotation.y = atan2(-1.0, 0.0)
			var body := shark.model as SharkVisual
			body.state = "stagger"
			body.busy_left = 9999.0
			for clip in ["swim", "swim_fast", "turn_l", "turn_r", "lunge", "bite", "thrash", "death"]:
				var length: float = body.player.get_animation(clip).length
				for step in range(4):
					body.player.play(clip)
					body.player.seek(length * step / 4.0 + 0.001, true)
					body.player.advance(0.0)
					await get_tree().process_frame
					await _capture_from(folder, "shark_%s_%s_%d_side.png" % [look, clip, step], at + Vector3(0, 0.3, -6.5), at, 50.0)
					await _capture_from(folder, "shark_%s_%s_%d_high.png" % [look, clip, step], at + Vector3(-3.5, 3.5, -3.5), at, 50.0)
			# The jaws close up: wide open in the lunge and the bite.
			for moment in [["lunge", 0.5], ["bite", 0.15], ["swim", 0.3]]:
				body.player.play(str(moment[0]))
				body.player.seek(float(moment[1]), true)
				body.player.advance(0.0)
				await get_tree().process_frame
				var jaws := body.mouth_position()
				await _capture_from(folder, "shark_%s_jaws_%s.png" % [look, moment[0]], jaws + Vector3(1.9, 0.05, -0.9), jaws, 50.0)
			sandbox.clear()
			await tick.call(0.2)
	if "pool" in parts:
		var pool := sandbox.shark_pool()
		var water := pool.water
		sandbox.frozen = false
		sandbox.to_pool()
		var first := Shark.spawn_in(self, water, water.inside(Vector3(SharkPool.AT.x - 3.0, 0, SharkPool.AT.z), 1.0), "shark3")
		var second := Shark.spawn_in(self, water, water.inside(Vector3(SharkPool.AT.x + 5.0, 0, SharkPool.AT.z + 2.0), 1.0), "shark3")
		await tick.call(3.0)
		await _capture_from(folder, "pool_01_overview.png", SharkPool.AT + Vector3(-11.0, 6.5, -13.0), SharkPool.AT + Vector3(0, -0.5, 0), 60.0)
		await _capture(folder, "pool_02_deck.png")
		# At an open edge: the fin turns to him, comes on, lunges.
		_place_player(SharkPool.AT + Vector3(4.0, 0.1, -SharkPool.BASIN.y * 0.5 - 0.6), 180.0, -25.0)
		var shots := 0
		for i in range(900):
			await get_tree().physics_frame
			var one: Shark = first if first.mode in ["tell", "lunge"] else (second if is_instance_valid(second) and second.mode in ["tell", "lunge"] else null)
			if one != null and one.mode == "tell" and shots == 0:
				await _capture(folder, "pool_03_tell.png")
				await _capture_from(folder, "pool_04_tell_side.png", player.global_position + Vector3(-5.0, 2.5, 3.0), one.global_position, 60.0)
				shots = 1
			if one != null and one.mode == "lunge" and shots == 1 and one.mode_left < Shark.LUNGE - Shark.LUNGE_STRIKE + 0.05:
				await _capture(folder, "pool_05_lunge.png")
				await _capture_from(folder, "pool_06_lunge_side.png", player.global_position + Vector3(-4.5, 1.2, 3.5), one.global_position + Vector3(0, 0.5, 0), 60.0)
				shots = 2
				break
		# In the water.
		player.global_position = Vector3(SharkPool.AT.x + 4.0, water.bottom + 0.1, SharkPool.AT.z + 1.0)
		player.velocity = Vector3.ZERO
		for shark in [first, second]:
			if is_instance_valid(shark):
				shark.rest_left = 0.0
		for i in range(900):
			await get_tree().physics_frame
			if player.clung_by != null:
				await tick.call(0.6)
				await _capture_from(folder, "pool_07_hold.png", player.global_position + Vector3(-4.0, 3.8, -4.0), player.global_position + Vector3(0, 0.6, 0), 60.0)
				break
		print("FIGURES pool tell=%d first=%s/%d bites=%d second=%s held=%s" % [shots, first.mode, first.lunges, first.bites, second.mode if is_instance_valid(second) else "-", str(player.clung_by != null)])
	hud.visible = true
	print("FIGURES_CAPTURE_COMPLETE")
	get_tree().quit()

## Pictures of the Crusher's leap, seen from the side, a tenth of a second apart; then its
## blow from the front. Prints where it took off and where it came down.
func _run_crusher_check() -> void:
	var folder := _capture_dir()
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	await tick.call(1.5)
	start_run()
	set_process(false)
	mission.plain()
	preparation_left = 9999.0
	hud.banner_left = 0
	hud.radio_left = 0
	hud.play_ui.hide()
	var gap := 9.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--gap="):
			gap = float(arg.trim_prefix("--gap="))
	_place_player(Vector3(0, 0.05, 14.0), 180)
	player.health = 100000.0
	var giant := spawn_enemy("crusher")
	giant.position = Vector3(0, 0.05, 14.0 + gap)
	giant.alert = true
	giant.special_cooldown = 0.0
	await tick.call(0.25)
	var from: Vector3 = giant.global_position
	var seen := false
	for i in range(26):
		if giant.attack_clock >= 0.0 and not seen:
			seen = true
			from = giant.global_position
			print("CRUSHER leap begins at %s, %.1f m from the player" % [str(from.snapped(Vector3.ONE * 0.01)), from.distance_to(player.global_position)])
		await _capture_from(folder, "leap_%02d.png" % i, Vector3(9.5, 1.9, 14.0 + gap * 0.5), Vector3(0, 1.4, 14.0 + gap * 0.5), 62)
		await tick.call(0.07)
	print("CRUSHER came down at %s, %.1f m from the player; it travelled %.1f m; player health lost %.0f" % [str(giant.global_position.snapped(Vector3.ONE * 0.01)), giant.global_position.distance_to(player.global_position), from.distance_to(giant.global_position), 100000.0 - player.health])
	print("CRUSHER_CAPTURE_COMPLETE")
	get_tree().quit()

## Opens a match the way the menu does, router and all, and prints what the router said to
## the request for the port (NetLink.forward); then closes it again, which takes away what
## the router may have opened. Runs without a window:
##   Godot --headless --path . -- --router-check
func _run_router_check() -> void:
	await get_tree().create_timer(1.0).timeout
	var opened := net.host(true)
	var waited := 0.0
	while opened and net.forward == "" and waited < 12.0:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25
	print("ROUTER port=%d listening=%s forward=%s address=%s local=%s after %.1fs" % [NetLink.PORT, str(opened), net.forward if net.forward != "" else "no answer", net.public_address, ", ".join(net.local_addresses()), waited])
	net.close()
	await get_tree().create_timer(1.5).timeout
	print("ROUTER_CHECK_DONE")
	get_tree().quit()

## Pictures of the operators: the three side by side and each from close by, one of them
## in the player's view with his bar and his mark on the map, the moments of a flashbang
## (thrown, white, gone, back), a retreat, and the page of skins.
func _run_ops_check() -> void:
	var folder := _capture_dir()
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	await tick.call(1.5)
	start_run()
	set_process(false)
	mission.plain()
	preparation_left = 9999.0
	hud.banner_left = 0
	hud.radio_left = 0
	var stand := Vector3(0, 0.05, 24.0)
	_place_player(stand, 0)
	player.health = 100000.0
	# --- the three, standing still
	var line: Array = []
	for i in range(Operator.KINDS.size()):
		var one := spawn_enemy(str(Operator.KINDS[i]))
		one.set_physics_process(false)
		one.position = stand + Vector3(-1.6 + i * 1.6, 0, -7.0)
		one.model.rotation.y = PI
		line.append(one)
	await tick.call(0.8)
	hud.play_ui.hide()
	await _capture_from(folder, "ops_01_line.png", stand + Vector3(0, 1.5, -2.6), stand + Vector3(0, 1.05, -7.0), 48)
	for i in range(line.size()):
		var at: Vector3 = (line[i] as Infected).global_position
		await _capture_from(folder, "ops_02_%s.png" % Operator.KINDS[i], at + Vector3(0.35, 1.62, 1.5), at + Vector3(0, 1.5, 0), 40)
		await _capture_from(folder, "ops_03_%s_back.png" % Operator.KINDS[i], at + Vector3(-0.9, 1.3, -2.3), at + Vector3(0, 1.0, 0), 50)
	hud.play_ui.show()
	player.camera.current = true
	await tick.call(0.3)
	await _capture(folder, "ops_04_view.png")
	# --- one of them fights: the flashbang
	for i in range(1, line.size()):
		(line[i] as Infected)._retire()
		(line[i] as Infected).queue_free()
		alive_count -= 1
	var hunter := line[0] as Operator
	hunter.set_physics_process(true)
	hunter.flash_wait = 0.0
	var names := ["throw", "flight", "bang", "white", "gone", "clearing", "back", "after"]
	var shot := 0
	var clock := 0.0
	var phase_seen := ""
	while clock < 6.5 and shot < names.size():
		await tick.call(0.1)
		clock += 0.1
		var now := "throw" if hunter.vanish_in >= 0.0 and phase_seen == "" else phase_seen
		if hunter.absent and phase_seen in ["", "throw"]:
			now = "gone"
		elif not hunter.absent and phase_seen == "gone":
			now = "back"
		if now != phase_seen or (phase_seen in ["throw", "gone", "back"] and fmod(clock, 0.5) < 0.1):
			phase_seen = now
			await _capture(folder, "ops_05_flash_%d_%s.png" % [shot, names[shot]])
			shot += 1
	# --- his bar runs out
	hud.blind_left = 0.0
	hunter.receive_hit(hunter.max_health * 0.3, Vector3.BACK)
	await tick.call(0.3)
	await _capture(folder, "ops_06_hurt.png")
	hunter.receive_hit(999999.0, Vector3.BACK)
	await tick.call(0.25)
	await _capture(folder, "ops_07_leaving.png")
	await tick.call(1.2)
	await _capture(folder, "ops_08_gone.png")
	# (--skin-pick=<look>: the page with that look picked.)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--skin-pick="):
			hud.skin_pick = arg.trim_prefix("--skin-pick=")
	hud.show_menu("skins")
	await tick.call(0.4)
	await _capture(folder, "ops_09_skins.png")
	print("OPS stats=%s credits=%d operators=%d" % [str(stats), credits, operators.size()])
	print("OPS_CAPTURE_COMPLETE")
	get_tree().quit()

## Pictures of the test room: the main menu with its entry, the room by daylight, enemies
## called up and frozen, the four pages of its menu, and the night switched back on.
## Pictures of the second mission's map: --hive-check --capture-dir=<folder>, with
## --hive-part=<name> only the views whose names begin with that.
## Pictures of the throwables to be found in mission two (tools/ego_light_check.gd).
func _run_finds_check() -> void:
	var runner: Node = load("res://tools/ego_light_check.gd").new()
	add_child(runner)
	await runner.run_finds(self, _capture_dir())

## The throwables in the hand, recorded (tools/ego_light_check.gd).
func _run_throw_anim() -> void:
	var runner: Node = load("res://tools/ego_light_check.gd").new()
	add_child(runner)
	await runner.run_throws(self)

## Pictures of the weapon in the hands in many places (tools/ego_light_check.gd).
func _run_ego_check() -> void:
	var runner: Node = load("res://tools/ego_light_check.gd").new()
	add_child(runner)
	await runner.run(self, _capture_dir())

## Pictures of blood and gore by night and day, inside and out (tools/gore_check.gd).
func _run_gore_check() -> void:
	var runner: Node = load("res://tools/gore_check.gd").new()
	add_child(runner)
	await runner.run(self, _capture_dir())

## Pictures of bodies thrown by a pistol, a sniper rifle, the .50, a grenade and the
## sledgehammer, on the farm and in the second mission (tools/ragdoll_check.gd):
## --ragdoll-check --capture-dir=<folder> [--ragdoll-only=farm|hive].
func _run_ragdoll_check() -> void:
	var runner: Node = load("res://tools/ragdoll_check.gd").new()
	add_child(runner)
	await runner.run(self, _capture_dir())

## Pictures of the villa's pictures (VillaPictures) in two nights: every place on the walls
## seen from where one stands in the room (without a lamp on the camera: as the room's own
## light shows it), and a contact sheet of them all (villa_bilder_nacht<n>.png).
##   hid.sh "--villa-pictures" <capture folder>    (--villa-seeds=11,4242 for other nights)
func _run_villa_pictures() -> void:
	var folder := _capture_dir()
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	var seeds: Array = [11, 4242]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--villa-seeds="):
			seeds = Array(arg.trim_prefix("--villa-seeds=").split(",")).map(func(s: String) -> int: return int(s))
	await tick.call(1.0)
	profile.mission = 2
	profile.mode = "story"
	intro_skipped = true
	start_run()
	await tick.call(1.5)
	hive.set_process(false)
	hive.set_physics_process(false)
	for node in enemies.get_children():
		node.queue_free()
	alive_count = 0
	for mate in team:
		mate.hide()
		mate.set_physics_process(false)
	if is_instance_valid(hive.nadja):
		hive.nadja.hide()
	hud.play_ui.hide()
	player.set_physics_process(false)
	var pictures: VillaPictures = hive_map.pictures
	var observer := Camera3D.new()
	observer.fov = 58.0
	observer.cull_mask = 1
	add_child(observer)
	for night_index in range(seeds.size()):
		pictures.hang(int(seeds[night_index]))
		await tick.call(0.5)
		var shots: Array[String] = []
		for spot: Dictionary in pictures.spots:
			var entry: Dictionary = pictures.hung.get(str(spot.id), {})
			if entry.is_empty():
				continue
			var node: Node3D = entry.node
			var size: Vector2 = node.get_meta("size")
			var out := node.global_transform.basis.z.normalized()
			var centre := node.global_position
			# From eye height a few metres off; high pictures from further back.
			var high_up := centre.y - float(spot.floor) > 4.0
			var back := 6.0 if high_up else clampf(maxf(size.x, size.y) * 1.7, 2.4, 5.0)
			var eye := centre + out * back
			eye.y = centre.y - 0.6 if high_up else float(spot.floor) + 1.7
			player.global_position = Vector3(eye.x, eye.y - 1.6, eye.z)
			hive_map.force_zone(str(spot.zone), "show")
			observer.global_position = eye
			observer.look_at(centre)
			observer.current = true
			await tick.call(0.35)
			var file := "villa_bild_n%d_%s.png" % [night_index + 1, str(spot.id)]
			await _capture(folder, file)
			shots.append(file)
			print("VILLA_SHOT %s %s %s %s" % [file, str(entry.picture), str(entry.style), str(size)])
		# The contact sheet of this night.
		var cell := Vector2i(480, 270)
		var cols := 5
		var rows := int(ceil(shots.size() / float(cols)))
		var sheet := Image.create(cols * cell.x, rows * cell.y, false, Image.FORMAT_RGB8)
		sheet.fill(Color(0.06, 0.06, 0.06))
		for k in range(shots.size()):
			var shot := Image.load_from_file(folder.path_join(shots[k]))
			if shot == null or shot.is_empty():
				continue
			shot.convert(Image.FORMAT_RGB8)
			shot.resize(cell.x - 6, cell.y - 6, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, shot.get_size()), Vector2i((k % cols) * cell.x + 3, (k / cols) * cell.y + 3))
		sheet.save_png(folder.path_join("villa_bilder_nacht%d.png" % (night_index + 1)))
		print("VILLA_SHEET %d seed=%d shots=%d" % [night_index + 1, int(seeds[night_index]), shots.size()])
	player.camera.current = true
	get_tree().quit()

func _run_hive_check() -> void:
	var folder := _capture_dir()
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	var part := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hive-part="):
			part = arg.trim_prefix("--hive-part=")
	await tick.call(1.0)
	profile.mission = 2
	intro_skipped = true
	# --hive-intro: the arrival instead, a picture every second and a half.
	if "--hive-intro" in OS.get_cmdline_user_args():
		intro_skipped = false
		story_in_checks = true
		start_run()
		for shot in range(8):
			await tick.call(1.5)
			await _capture(folder, "hive_intro_%d.png" % shot)
		get_tree().quit()
		return
	var started := Time.get_ticks_msec()
	start_run()
	print("HIVE start_ms=%d rooms=%d doors=%d lamps=%d times=%s" % [Time.get_ticks_msec() - started, hive_map.rooms.size(), hive_map.doors.size(), hive_map.flickers.size(), str(hive_map.build_times)])
	# Nobody attacks while the pictures are taken, and every door stands open.
	hive.set_process(false)
	for node in enemies.get_children():
		node.queue_free()
	alive_count = 0
	for id in hive_map.areas:
		hive_map.unlock(str(id), true)
	for mate in team:
		mate.hide()
		mate.set_physics_process(false)
	if is_instance_valid(hive.nadja):
		hive.nadja.hide()
		hive.nadja.set_physics_process(false)
	if is_instance_valid(hive.heli):
		hive.heli.hide()
	await tick.call(1.5)
	# --hive-env=ssr,fog,ssao,glow switches those parts of the picture off, to see what each costs.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hive-env="):
			var off := arg.trim_prefix("--hive-env=").split(",")
			hive_map.environment.ssr_enabled = not off.has("ssr")
			hive_map.environment.volumetric_fog_enabled = not off.has("fog")
			hive_map.environment.ssao_enabled = not off.has("ssao")
			hive_map.environment.glow_enabled = not off.has("glow")
			if off.has("lamps"):
				for entry in hive_map.flickers:
					if entry.light is OmniLight3D and (entry.light as OmniLight3D).omni_range > 12.0:
						(entry.light as Light3D).visible = false
	if part == "":
		await _capture(folder, "hive_00_start.png")
	hud.play_ui.hide()
	# --hive-fps: no pictures, only how fast each view is drawn (with the screen's rhythm off).
	var timing := "--hive-fps" in OS.get_cmdline_user_args()
	if timing:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# --hive-crowd=<n> (with --hive-fps): so many infected are on the squad in every view
	# that is timed - what a hold costs.
	var crowd := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hive-crowd="):
			crowd = int(arg.trim_prefix("--hive-crowd="))
	for view in hive_map.tour():
		if part != "" and not str(view[0]).begins_with(part):
			continue
		if timing:
			if view.size() > 3:
				continue
			var line: Vector3 = (view[2] as Vector3) - ((view[1] as Vector3) + Vector3(0, 1.62, 0))
			_place_player((view[1] as Vector3) + Vector3(0, 0.05, 0), rad_to_deg(atan2(-line.x, -line.z)), rad_to_deg(atan2(line.y, Vector2(line.x, line.z).length())))
			if crowd > 0:
				var ahead := Vector3(line.x, 0, line.z).normalized()
				for k in range(crowd):
					var spot: Vector3 = (view[1] as Vector3) + ahead * randf_range(4.0, 13.0) + ahead.cross(Vector3.UP) * randf_range(-5.0, 5.0)
					var made: Infected = hive._place(["mauler", "mauler", "striker", "ripper", "charger", "leech"][k % 6], spot)
					if made != null:
						made.alert = true
						made.fresh = 0.0 if "--hive-plain" in OS.get_cmdline_user_args() else HiveEntries.FRESH_SECONDS
						hive.entries.fresh.append({"body": made})
				hive.entries.on = true
				hive.entries.map = hive_map
				for k in range(34):
					player.health = 100.0
					hive.entries._wear(0.05)
					await tick.call(0.05)
			else:
				await tick.call(1.7)
			print("HIVE_FPS %s fps=%d draws=%d tris=%d alive=%d" % [view[0], int(Engine.get_frames_per_second()), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), alive_count])
			if crowd > 0:
				for node in enemies.get_children():
					node.queue_free()
				alive_count = 0
				hive.entries.fresh.clear()
			continue
		if view.size() > 3 and bool(view[3]):
			player.position = (view[2] as Vector3) + Vector3(0, 0.05, 0)
			await tick.call(0.3)
			await _capture_from(folder, "hive_%s.png" % view[0], view[1], view[2], 62.0)
		else:
			await _shot_at(folder, "hive_%s.png" % view[0], view[1], view[2], 0.6)
		print("HIVE_VIEW %s draws=%d tris=%d fps=%d" % [view[0], int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), int(Engine.get_frames_per_second())])
	get_tree().quit()

## Pictures of the random part of mission two (HiveLayout): --areas-check
## --capture-dir=<folder> builds every piece (the showcase of the test room) and takes the
## views each piece names (its "views": from high up inside it and at eye height), and a
## look down every transition. --areas-part=<name>: only the pieces whose name begins so.
func _run_areas_check() -> void:
	var folder := _capture_dir()
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	var part := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--areas-part="):
			part = arg.trim_prefix("--areas-part=")
		# (A night with a chain in every seam: its pieces, and the freight lifts of the old
		# route it rides - part "lift" for those alone.)
		if arg == "--areas-night=all":
			visit_night = HiveLayout.every_seam()
	await tick.call(1.0)
	sandbox.visit_id = HiveLayout.POOL[0]
	start_run(true)
	await tick.call(2.0)
	hud.play_ui.hide()
	hud.banner_left = 0
	var map := cabin as HiveMap
	# --areas-flat: as with the test room's SCHATTEN & NEBEL AUS.
	if "--areas-flat" in OS.get_cmdline_user_args():
		sandbox.set_flat(true)
	print("AREAS rooms=%d doors=%d floors=%d times=%s" % [map.rooms.size(), map.doors.size(), map.floors.size(), str(map.build_times)])
	# (--areas-props: what the objectives are done with, instead of the pieces.)
	if "--areas-props" in OS.get_cmdline_user_args():
		await _areas_props(folder, map, part)
		get_tree().quit()
		return
	var seen := {}
	for piece: Dictionary in map.night.pieces:
		var def := str(piece.def)
		if part != "" and not def.begins_with(part):
			continue
		var info := HiveLayout.info(def)
		var origin: Vector3 = piece.origin
		var views: Array = []
		for view: Array in info.get("views", []):
			views.append([str(view[0]), origin + (view[1] as Vector3), origin + (view[2] as Vector3)])
		# --areas-look=name@x,y,z@x,y,z (piece coordinates, several allowed): only these views.
		var looks: Array = []
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--areas-look="):
				var bits := arg.trim_prefix("--areas-look=").split("@")
				var eye := bits[1].split_floats(",")
				var aim := bits[2].split_floats(",")
				looks.append([bits[0], origin + Vector3(eye[0], eye[1], eye[2]), origin + Vector3(aim[0], aim[1], aim[2])])
		if not looks.is_empty():
			views = looks
		# (A piece may name one more view of its own: "kapsel" in the cryo archive.)
		if (piece.get("points", {}) as Dictionary).has("kapsel_auge"):
			views.append(["kapsel", piece.points.kapsel_auge, piece.points.kapsel_ziel])
		if str(piece.kind) == "transition":
			var from: Vector3 = map.points.get("%s_in" % piece.id, Vector3.INF)
			var to: Vector3 = map.points.get("%s_out" % piece.id, Vector3.INF)
			if from != Vector3.INF and to != Vector3.INF:
				views.append(["gang", from + Vector3(0, 1.62, 0), to + Vector3(0, 1.4, 0)])
		var count := int(seen.get(def, 0))
		seen[def] = count + 1
		# --areas-fps: no pictures, only how long a frame of each view takes at eye level
		# (the screen's rhythm off; mean and the slowest tenth over two seconds).
		if "--areas-fps" in OS.get_cmdline_user_args():
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			for view: Array in views:
				player.position = (view[1] as Vector3) - Vector3(0, 1.5, 0)
				player.velocity = Vector3.ZERO
				var observer := Camera3D.new()
				observer.cull_mask = 1
				observer.fov = 72.0
				add_child(observer)
				observer.global_position = view[1]
				observer.look_at(view[2])
				observer.current = true
				await tick.call(1.5)
				var times: Array[float] = []
				var last := Time.get_ticks_usec()
				var began := last
				while Time.get_ticks_usec() - began < 2000000:
					await get_tree().process_frame
					var now := Time.get_ticks_usec()
					times.append((now - last) / 1000.0)
					last = now
				var mean := 0.0
				for value in times:
					mean += value
				mean /= maxf(1.0, times.size())
				times.sort()
				var slow := times[int(times.size() * 0.9)] if not times.is_empty() else 0.0
				print("AREAS_FPS %s %s ms=%.2f p90=%.2f fps=%d draws=%d" % [def, view[0], mean, slow, roundi(1000.0 / maxf(0.01, mean)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
				player.camera.current = true
				observer.queue_free()
			continue
		for view: Array in views:
			# (The survivor stands there first: the zones drawn are those of where he is.)
			player.position = (view[1] as Vector3) - Vector3(0, 1.5, 0)
			player.velocity = Vector3.ZERO
			await tick.call(0.5)
			await _capture_from(folder, "%s%s_%s.png" % [def, "" if count == 0 else "_%d" % count, view[0]], view[1], view[2], 72.0)
			print("AREAS_VIEW %s %s draws=%d fps=%d" % [def, view[0], int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Engine.get_frames_per_second())])
	# The real freight lifts in the rooms of the old route: from the room, and out of the cabin.
	for id: String in map.night.get("lifts", []):
		if (part != "" and part != "lift") or not map.points.has("lift_%s_mid" % id):
			continue
		var mid: Vector3 = map.points["lift_%s_mid" % id]
		var out: Vector2 = HiveCore.OUT[int(HiveLayout.LIFTS[id].door)]
		var ahead := Vector3(out.x, 0, out.y)
		for view: Array in [["raum", mid + ahead * 7.0 + Vector3(0, 1.62, 0), mid + Vector3(0, 1.2, 0)], ["kabine", mid - ahead * 1.4 + Vector3(0, 1.62, 0), mid + ahead * 6.0 + Vector3(0, 1.3, 0)]]:
			player.position = (view[1] as Vector3) - Vector3(0, 1.5, 0)
			player.velocity = Vector3.ZERO
			await tick.call(0.5)
			await _capture_from(folder, "lift_%s_%s.png" % [id, view[0]], view[1], view[2], 72.0)
			print("AREAS_VIEW lift_%s %s draws=%d" % [id, view[0], int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	get_tree().quit()

## Pictures of what is seen of the areas while playing (hud_*.png): the card of an area as
## the squad comes in, with the map in the corner, and a freight lift on its way and on
## arrival. A night with a chain in every seam; nobody attacks.
##   hid.sh "--areas-hud" <capture folder>
func _run_areas_hud() -> void:
	var folder := _capture_dir()
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	await tick.call(1.0)
	profile.mission = 2
	profile.mode = "story"
	intro_skipped = true
	hive.seed_wanted = -4
	hive.night = {}
	hive.night_fresh = false
	hive.resume_at = "g_crash"
	start_run()
	await tick.call(2.0)
	var map := hive_map
	var calm := func() -> void:
		for node in enemies.get_children():
			node.queue_free()
		alive_count = 0
	var areas: Array = (map.night.pieces as Array).filter(func(piece: Dictionary) -> bool: return str(piece.kind) == "area")
	for piece: Dictionary in areas.slice(0, 3):
		calm.call()
		hive._enter("a%d" % int(piece.area_index))
		var entry: Vector3 = map.points["%s_entry" % piece.id]
		var middle := HiveAreaRun._middle_of(map, piece)
		player.global_position = entry + Vector3(0, 0.1, 0)
		player.velocity = Vector3.ZERO
		player.rotation.y = atan2(-(middle.x - entry.x), -(middle.z - entry.z))
		player.camera.rotation.x = -0.05
		await tick.call(1.2)
		calm.call()
		await _capture(folder, "hud_card_%s.png" % piece.def)
	# A lift of the old route on its way down, from the back of its cabin.
	var chain: Dictionary = map.night.chains[1]
	calm.call()
	hive._enter("c1_lift")
	var mid: Vector3 = map.points["lift_%s_mid" % chain.out]
	var out: Vector2 = HiveCore.OUT[int(HiveLayout.LIFTS[chain.out].door)]
	player.global_position = mid - Vector3(out.x, 0, out.y) * 1.4 + Vector3(0, 0.1, 0)
	player.velocity = Vector3.ZERO
	player.rotation.y = atan2(-out.x, -out.y)
	player.camera.rotation.x = 0.28
	await tick.call(1.3)
	await _capture(folder, "hud_lift_ride.png")
	await tick.call(2.6)
	calm.call()
	await _capture(folder, "hud_lift_arrived.png")
	get_tree().quit()

## Pictures of what the objectives of the areas are done with (HiveAreaRun.lay_props):
## every objective an area offers, put up where it stands in a night, seen from the side
## the things face (props_<area>_<kind>_<n>.png).
func _areas_props(folder: String, map: HiveMap, part: String) -> void:
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	var props := AreaProps.new(hive)
	map.add_child(props)
	for piece: Dictionary in map.night.pieces:
		if str(piece.kind) != "area" or (part != "" and not str(piece.def).begins_with(part)):
			continue
		var p_info := HiveLayout.info(str(piece.def))
		var spots: Dictionary = p_info.get("spots", {})
		var middle := HiveAreaRun._middle_of(map, piece)
		for option: Dictionary in p_info.get("events", []):
			var event := option.duplicate(true)
			var kind := str(event.kind)
			if kind == "collect":
				event.items = range(mini(3, (spots.get("items", []) as Array).size()))
			if kind == "restore":
				event.switches = range(mini(3, (spots.get("switches", []) as Array).size()))
			if kind in ["hack", "hold", "lockdown"] and not spots.has("goal"):
				continue
			props.clear()
			await tick.call(0.1)
			var laid := HiveAreaRun.lay_props(props, map, piece, event)
			if kind == "lockdown":
				props.lockdown(true)
			var targets: Array = []
			for item: Dictionary in (laid.items as Array).slice(0, 2):
				targets.append([item.pos, 2.2])
			for place: Dictionary in (laid.places as Array).slice(0, 1):
				targets.append([place.pos, 2.4])
			var goal: Vector3 = (piece.origin as Vector3) + (spots.get("goal", Vector3.ZERO) as Vector3)
			if bool(laid.slot) or kind == "hack":
				targets.append([goal, 2.4])
			if kind in ["hold", "lockdown"]:
				targets.append([goal, 6.0])
			if kind == "lockdown" and map.points.has("%s_in" % piece.id):
				# (The way in, seen from just inside the area: its shutter and its light over it.)
				var way_in: Vector3 = map.points["%s_in" % piece.id]
				var inside: Vector3 = map.points.get("%s_entry" % piece.id, middle)
				targets.append([way_in, 0.0, way_in + Vector3(inside.x - way_in.x, 0, inside.z - way_in.z).normalized() * 5.0 + Vector3(0, 1.7, 0)])
			for n in range(targets.size()):
				var target: Vector3 = targets[n][0]
				# (From the side the thing faces.)
				var facing := HiveAreaRun._open_way(map, target, middle)
				var away := Vector3(facing.x - target.x, 0, facing.z - target.z)
				away = away.normalized() if away.length() > 0.5 else Vector3(0, 0, 1)
				var eye: Vector3 = targets[n][2] if (targets[n] as Array).size() > 2 else target + away * float(targets[n][1]) + Vector3(0, 1.75 if float(targets[n][1]) < 4.0 else 3.2, 0)
				player.position = eye - Vector3(0, 1.5, 0)
				player.velocity = Vector3.ZERO
				await tick.call(0.5)
				await _capture_from(folder, "props_%s_%s_%d.png" % [piece.def, kind, n], eye, target + Vector3(0, 0.9, 0), 70.0)
				print("AREAS_PROPS %s %s %d" % [piece.def, kind, n])
	props.queue_free()

const CRUSHER_SHOTS := ["plain", "tell", "shell", "guard", "both"]

func _run_sandbox_check() -> void:
	var folder := _capture_dir()
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	await tick.call(1.5)
	await _capture(folder, "test_00_main_menu.png")
	start_run(true)
	await tick.call(1.0)
	await _capture(folder, "test_01_room.png")
	hud.banner_left = 0
	sandbox.frozen = true
	for kind in ["crusher", "mauler", "charger", "ripper", "healer", "phantom", "havoc", "ghost", "cru_shield", "cru_elite"]:
		sandbox.spawn(kind)
	await tick.call(1.0)
	hud.radio_left = 0
	await _capture(folder, "test_02_enemies.png")
	open_test()
	for page in ["enemies", "player", "voices", "world"]:
		sandbox.tab = page
		hud.show_menu("test")
		if page == "voices":
			sandbox.say("phantom", "op_arrive", 0)
		await tick.call(0.5)
		await _capture(folder, "test_03_menu_%s.png" % page)
	sandbox.speaker = "coleman"
	sandbox.hijack = true
	sandbox.tab = "voices"
	hud.show_menu("test")
	sandbox.say("coleman", "round_begin", 0)
	await tick.call(0.5)
	await _capture(folder, "test_04_menu_voices_coleman.png")
	sandbox.hush()
	resume_run()
	sandbox.set_daylight(false)
	await tick.call(1.0)
	await _capture(folder, "test_05_night.png")
	pause_run()
	await tick.call(0.4)
	await _capture(folder, "test_06_pause.png")
	resume_run()
	print("SANDBOX alive=%d wave=%d credits=%d daylight=%s" % [sandbox.alive(), wave, credits, str(sandbox.daylight)])
	print("SANDBOX_CAPTURE_COMPLETE")
	get_tree().quit()

## Pictures of the Crusher's states, as the player sees them in the test room - by day and
## in the night of the farm: plain, with the shell creeping over it, behind its shell, with
## its forearm before its face, and both. `--side` adds the guard seen from its side and
## from above, `--menu` the test room's menu with the two switches.
##   hid.sh "--crusher-states" <capture folder>
## The Crusher's guard in motion: a frame every tenth of a second as it walks on the spot,
## raises its arm, takes a blow on it, holds, and lets it down again (crusher_motion_NN.png).
func _crusher_motion(folder: String, giant: Infected) -> void:
	# (Nothing else moves it: not the test room, not its own clock.)
	giant.remove_from_group("infected")
	giant.set_physics_process(false)
	sandbox.set_daylight(true)
	var at: Vector3 = giant.global_position
	var front: Vector3 = giant.facing()
	var beside := Vector3(-front.z, 0, front.x)
	for frame in range(20):
		if frame == 1:
			giant.set_guard(true)
		if frame == 9:
			giant.model.hit(1.0, 0.6)
		if frame == 15:
			giant.set_guard(false)
		for i in range(5):
			giant.model.animate(0.02, 1.4)
		var view: Vector3 = at + front * 2.5 + beside * (1.3 if "--other-side" not in OS.get_cmdline_user_args() else -1.3) + Vector3(0, 2.1, 0)
		await _capture_from(folder, "crusher_motion_%02d.png" % frame, view, at + Vector3(0, 1.85, 0), 55)
	print("CRUSHER_MOTION_COMPLETE")

func _run_crusher_states() -> void:
	var folder := _capture_dir()
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	await tick.call(1.5)
	start_run(true)
	await tick.call(1.0)
	hud.banner_left = 0
	hud.radio_left = 0
	sandbox.frozen = true
	var giant: Infected = sandbox.spawn("crusher")[0]
	if "--motion" in OS.get_cmdline_user_args():
		await _crusher_motion(folder, giant)
		get_tree().quit()
		return
	# Close enough to fill the picture.
	var toward := (player.global_position - giant.global_position).normalized()
	player.global_position = giant.global_position + Vector3(toward.x, 0, toward.z).normalized() * 2.7
	player.camera.look_at(giant.global_position + Vector3(0, 1.95, 0))
	for light in ["day", "night"]:
		sandbox.set_daylight(light == "day")
		await tick.call(0.8)
		for state in CRUSHER_SHOTS:
			giant.set_shell("on" if state in ["shell", "both"] else ("tell" if state == "tell" else ""))
			giant.set_guard(state in ["guard", "both"])
			await tick.call(0.55 if state == "tell" else 1.2)
			hud.banner_left = 0
			hud.radio_left = 0
			await _capture(folder, "crusher_%s_%s.png" % [light, state])
	if "--side" in OS.get_cmdline_user_args():
		sandbox.set_daylight(true)
		giant.set_shell("")
		giant.set_guard(true)
		await tick.call(1.0)
		var at: Vector3 = giant.global_position
		var front: Vector3 = giant.facing()
		var beside := Vector3(-front.z, 0, front.x)
		await _capture_from(folder, "crusher_guard_front.png", at + front * 2.6 + Vector3(0, 2.3, 0), at + Vector3(0, 2.1, 0), 50)
		await _capture_from(folder, "crusher_guard_left.png", at + beside * 2.6 + front * 0.6 + Vector3(0, 2.3, 0), at + Vector3(0, 2.1, 0), 50)
		await _capture_from(folder, "crusher_guard_right.png", at - beside * 2.6 + front * 0.6 + Vector3(0, 2.3, 0), at + Vector3(0, 2.1, 0), 50)
		await _capture_from(folder, "crusher_guard_low.png", at + front * 2.4 + Vector3(0, 1.1, 0), at + Vector3(0, 2.2, 0), 50)
	if "--menu" in OS.get_cmdline_user_args():
		open_test()
		sandbox.tab = "enemies"
		hud.show_menu("test")
		await tick.call(0.5)
		await _capture(folder, "crusher_menu.png")
	print("CRUSHER_STATES_CAPTURE_COMPLETE shell=%s guard=%s" % [giant.shell, str(giant.guarding())])
	get_tree().quit()

## Pictures of the shop's counter and of the workbench: every list, a weapon picked, the
## choice of what goes for it, a part on its weapon, a sale; then the lines of the bench.
func _run_shop_check() -> void:
	var folder := _capture_dir()
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	await tick.call(1.5)
	start_run()
	set_process(false)
	mission.plain()
	preparation_left = 9999.0
	hud.banner_left = 0
	hud.radio_left = 0
	wave = 7
	credits = 6000
	var bench := Vector3.ZERO
	for station in cabin.stations:
		if station.kind == "upgrade":
			bench = station.pos
	var counter: Vector3 = cabin.points.shop
	_place_player(counter + Vector3(0, 0.05, 0.6), 0)
	await tick.call(0.3)
	open_shop()
	await tick.call(0.6)
	await _capture(folder, "shop_01_weapons.png")
	hud.counter.pick("weapon", "g36")
	await tick.call(0.9)
	await _capture(folder, "shop_02_g36.png")
	# The grenade launcher (the M32) among the heavy weapons.
	hud._open_tab("heavy")
	await get_tree().create_timer(0.3).timeout
	hud.counter.pick("weapon", "launcher")
	await get_tree().create_timer(0.5).timeout
	await _capture(folder, "shop_02b_launcher.png")
	hud._open_tab("weapons")
	await get_tree().create_timer(0.3).timeout
	buy_weapon("g36")
	await tick.call(0.3)
	hud.counter.pick("weapon", "ak")
	await tick.call(0.6)
	await _capture(folder, "shop_03_swap.png")
	hud._open_tab("gear")
	hud.counter.pick("good", "sling")
	buy_item("sling")
	await tick.call(0.3)
	await _capture(folder, "shop_04_gear.png")
	hud._open_tab("weapons")
	hud.counter.pick("weapon", "m14")
	buy_weapon("m14")
	hud.counter.pick("weapon", "ak")
	await tick.call(0.6)
	await _capture(folder, "shop_05_choice.png")
	hud.counter.pick("weapon", "g36")
	await tick.call(0.6)
	await _capture(folder, "shop_06_owned.png")
	hud._open_tab("mods")
	hud.counter.pick("part", "g36", "reddot")
	await tick.call(0.7)
	await _capture(folder, "shop_07_part.png")
	buy_part("g36", "reddot")
	hud.counter.pick("part", "g36", "silencer")
	buy_part("g36", "silencer")
	await tick.call(0.9)
	await _capture(folder, "shop_08_fitted.png")
	for tab in ["sidearms", "heavy", "use", "team"]:
		hud._open_tab(tab)
		await tick.call(0.6)
		await _capture(folder, "shop_09_%s.png" % tab)
	resume_run()
	await tick.call(0.3)
	_place_player(bench + Vector3(0, 0.05, 1.0), 180)
	player.equip_weapon("g36", true)
	await tick.call(0.3)
	interact()
	await tick.call(0.8)
	await _capture(folder, "bench_01.png")
	for line in ["damage", "damage", "mags", "pouch", "drill"]:
		buy_upgrade(line)
	await tick.call(0.5)
	await _capture(folder, "bench_02_bought.png")
	hud.counter.pick("bench", "m14")
	await tick.call(0.7)
	await _capture(folder, "bench_03_other.png")
	print("SHOP state=%s menu=%s credits=%d g36=%s" % [state, hud.current_menu, credits, str(player.inventory.get("g36", {}))])
	print("SHOP_CAPTURE_COMPLETE")
	get_tree().quit()

## Pictures of the map in the corner: in the yard with every kind of enemy around, turned a
## quarter, on the upper floor and in the basement.
func _run_map_check() -> void:
	var folder := _capture_dir()
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	await tick.call(1.5)
	start_run()
	set_process(false)
	mission.plain()
	preparation_left = 9999.0
	hud.banner_left = 0
	hud.radio_left = 0
	cabin.unlock("upper", true)
	cabin.unlock("cellar", true)
	cabin.unlock("lab_room", true)
	var stand := Vector3(0, 0.05, 22.0)
	_place_player(stand, 0)
	for i in range(team.size()):
		team[i].global_position = stand + Vector3(-2.5 + i * 5.0, 0, 2.0)
		team[i].set_physics_process(false)
	# Common ones ahead, special ones to the left, soldiers to the right, one of each far
	# off and one upstairs.
	var cast := [
		["mauler", Vector3(-3, 0, -6)], ["mauler", Vector3(1, 0, -8)], ["mauler", Vector3(4, 0, -5)], ["mauler", Vector3(-1, 0, -3.5)],
		["charger", Vector3(-9, 0, -2)], ["striker", Vector3(-12, 0, 3)], ["ripper", Vector3(-7, 0, 5)], ["crusher", Vector3(-16, 0, -8)],
		["cru_assault", Vector3(9, 0, -1)], ["cru_heavy", Vector3(12, 0, 4)], ["cru_shield", Vector3(15, 0, -4)],
		["mauler", Vector3(30, 0, -60)], ["cru_assault", Vector3(60, 0, 10)], ["charger", Vector3(-50, 0, 30)],
	]
	for entry in cast:
		var foe := spawn_enemy(str(entry[0]))
		foe.set_physics_process(false)
		foe.position = stand + (entry[1] as Vector3)
	var above := spawn_enemy("mauler")
	above.set_physics_process(false)
	above.position = (cabin.points.gallery as Vector3) + Vector3(0, 0.05, 0)
	mission._start_task("codes")
	await tick.call(0.6)
	await _capture(folder, "map_yard.png")
	_place_player(stand, 90)
	await tick.call(0.3)
	await _capture(folder, "map_yard_turned.png")
	_place_player((cabin.points.hall as Vector3) + Vector3(0, 0.05, 0), 0)
	await tick.call(0.3)
	await _capture(folder, "map_hall.png")
	_place_player((cabin.points.gallery as Vector3) + Vector3(2.0, 0.05, 0), 0)
	await tick.call(0.3)
	await _capture(folder, "map_upper.png")
	_place_player((cabin.points.lab as Vector3) + Vector3(0, 0.05, 0), 0)
	await tick.call(0.4)
	await _capture(folder, "map_cellar.png")
	print("MAP_CAPTURE_COMPLETE")
	get_tree().quit()

## Pictures of the six falls that were recorded on Scorpion's rig (InfectedVisual.MORE): on
## six builds of the infected and on six soldiers, half way down and on the ground.
func _run_falls_check() -> void:
	var folder := _capture_dir()
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	await tick.call(1.5)
	start_run()
	set_process(false)
	mission.plain()
	preparation_left = 9999.0
	hud.banner_left = 0
	hud.radio_left = 0
	hud.play_ui.hide()
	var clips: Array = InfectedVisual.MORE.keys()
	var builds := ["mauler_hazmat", "mauler_female", "striker", "normalzombie", "zombiehelm", "normalzombie2"]
	var looks := ["cru", "cru2", "cru3", "cru_heavy", "cru_lead", "cruelite"]
	for group in ["infected", "soldiers"]:
		var line: Array = []
		for i in range(clips.size()):
			var body: Node3D
			if group == "infected":
				var one := InfectedVisual.new()
				one.kind = builds[i]
				body = one
			else:
				var one := CruVisual.new()
				one.kind = looks[i]
				body = one
			add_child(body)
			body.position = Vector3(-6.0 + i * 2.4, 0.05, 25.0)
			line.append(body)
		for step in range(20):
			for body in line:
				body.call("animate", 1.0 / 60.0, 0.0)
		for i in range(clips.size()):
			line[i].call("die", str(clips[i]))
		for stage in [["early", 30], ["mid", 40], ["late", 60], ["down", 260]]:
			for step in range(int(stage[1])):
				for body in line:
					body.call("animate", 1.0 / 60.0, 0.0)
			await _capture_from(folder, "%s_%s.png" % [group, stage[0]], Vector3(0, 2.4, 17.5), Vector3(0, 0.5, 25.0), 68)
		await _capture_from(folder, "%s_down_left.png" % group, Vector3(-3.6, 3.4, 21.2), Vector3(-3.6, 0.0, 25.0), 62)
		await _capture_from(folder, "%s_down_right.png" % group, Vector3(3.6, 3.4, 21.2), Vector3(3.6, 0.0, 25.0), 62)
		for body in line:
			body.queue_free()
		await tick.call(0.3)
	print("FALLS_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots of the newer models: Mauler bodies, Leech, Stalker, and the human looks.
func _run_models_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	_place_player(Vector3(0.2, 0.05, 0.6), 180)
	var posed: Array[Infected] = []
	var lineup := [["mauler", "normalzombie", -3.3], ["mauler", "normalzombie2", -2.0], ["mauler", "zombiehelm", -0.7], ["leech", "", 0.5], ["mauler", "mauler_hazmat", 1.7]]
	for entry in lineup:
		var enemy := spawn_enemy(entry[0], entry[1])
		enemy.position = Vector3(entry[2], 0.05, 4.4)
		enemy.set_physics_process(false)
		posed.append(enemy)
	var ghost := spawn_stalker(Vector3(3.2, 0, 4.8), "watch", player)
	ghost.set_physics_process(false)
	posed.append(ghost)
	for step in range(40):
		for enemy in posed:
			enemy.model.animate(1.0 / 60.0, 0.0 if enemy == ghost else float(enemy.spec.speed))
		await get_tree().process_frame
	await _capture(folder, "models_zombies.png")
	await _capture_from(folder, "models_stalker_close.png", Vector3(2.2, 1.75, 2.9), Vector3(3.2, 1.5, 4.8), 50)
	await _capture_from(folder, "models_leech_close.png", Vector3(0.2, 0.8, 3.0), Vector3(0.5, 0.6, 4.4), 45)
	for enemy in posed:
		enemy.queue_free()
	alive_count = 0
	# The human looks, each with the weapon its entry names.
	var figures: Array[SoldierVisual] = []
	var looks := ["main", "raven", "cru", "cru2", "nadja", "shopkeeper"]
	for i in range(looks.size()):
		var figure := SoldierVisual.new()
		figure.look = looks[i]
		add_child(figure)
		figure.position = Vector3(-3.3 + i * 1.3, 0.0, 4.4)
		figures.append(figure)
	for step in range(30):
		for figure in figures:
			figure.animate(1.0 / 60.0, Vector3.ZERO, false, false)
		await get_tree().process_frame
	await _capture(folder, "models_humans.png")
	await _capture_from(folder, "models_main_close.png", Vector3(-2.7, 1.5, 2.6), Vector3(-3.3, 1.2, 4.4), 45)
	await _capture_from(folder, "models_cru_close.png", Vector3(0.0, 1.5, 2.6), Vector3(-0.05, 1.2, 4.4), 50)
	for figure in figures:
		figure.queue_free()
	# The Stalker watching from the yard at night.
	_place_player(Vector3(0.0, 0.05, 12.5), 180)
	var watcher := spawn_stalker(Vector3(-2.5, 0, 24.0), "watch", player)
	watcher.set_physics_process(false)
	for step in range(20):
		watcher.model.animate(1.0 / 60.0, 0.0)
		await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	await _capture(folder, "models_stalker_yard.png")
	watcher.queue_free()
	# A Leech hanging on.
	_place_player(Vector3(0.0, 0.05, 2.0), 180, -22)
	var clinger := spawn_enemy("leech")
	clinger.position = Vector3(0.0, 0.05, 4.2)
	for i in range(200):
		await get_tree().physics_frame
		if player.clung_by == clinger:
			break
	await get_tree().create_timer(0.3).timeout
	await _capture(folder, "models_leech_cling.png")
	print("MODELS leech clung=%s" % str(player.clung_by == clinger))
	print("MODELS_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots of the shop tabs, the gear on the HUD, a thrown grenade and drifting gas.
func _run_gear_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	start_run()
	set_process(false)
	credits = 1500
	player.position = (cabin.points.shop as Vector3) + Vector3(0, 0.05, 0)
	await get_tree().create_timer(0.4).timeout
	open_shop()
	for tab in ["weapons", "gear", "use"]:
		hud._open_tab(tab)
		await _capture(folder, "shop_tab_%s.png" % tab)
	for id in ["vest", "mask", "mask", "grenade", "grenade", "flashbang", "claymore", "revive"]:
		buy_item(id)
	hud._open_tab("gear")
	await _capture(folder, "shop_tab_gear_bought.png")
	resume_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	_place_player(Vector3(0.0, 0.05, 3.0), 180, -8)
	await get_tree().create_timer(0.5).timeout
	await _capture(folder, "gear_hud.png")
	player.throw("grenade")
	await get_tree().create_timer(0.35).timeout
	await _capture(folder, "gear_grenade_flight.png")
	await get_tree().create_timer(2.05).timeout
	await _capture(folder, "gear_grenade_blast.png")
	player.place_claymore()
	await get_tree().create_timer(1.5).timeout
	_place_player(Vector3(0.0, 0.05, 1.2), 180, -30)
	await get_tree().create_timer(0.4).timeout
	await _capture(folder, "gear_claymore.png")
	cabin.set_gas("south")
	_place_player(Vector3(0.0, 0.05, 10.6), 180)
	await get_tree().create_timer(1.0).timeout
	await _capture(folder, "gas_from_porch.png")
	_place_player(Vector3(0.0, 0.05, 20.0), 0)
	await get_tree().create_timer(1.0).timeout
	await _capture(folder, "gas_inside.png")
	print("GEAR_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots of the tasks: their props in the world, the markers and the HUD lines.
func _run_mission_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	start_run()
	mission.plan[0] = {"wave": "classic", "tasks": ["codes", "generator"]}
	begin_wave()
	# The tasks run on the real clock; nothing is to attack while the pictures are taken.
	spawn_queue.clear()
	phase = "preparing"
	preparation_left = 9999.0
	await get_tree().create_timer(0.3).timeout
	hud.banner_left = 0
	hud.radio_left = 0
	var steps := [["mission_corpse.png", mission.tasks[0].items[0].pos, 2.4], ["mission_generator_off.png", mission.tasks[1].items[0].pos, 3.4]]
	for step in steps:
		await _look_at_item(step[1], step[2])
		await _capture(folder, step[0])
	mission.apply_use(int(mission.tasks[1].id), 0, 5.0)
	await get_tree().create_timer(0.6).timeout
	hud.banner_left = 0
	await _capture(folder, "mission_generator_on.png")
	_place_player(Vector3(0.0, 0.05, 12.5), 180)
	await get_tree().create_timer(0.5).timeout
	await _capture(folder, "mission_markers.png")
	for task in mission.tasks:
		task.state = "done"
	complete_wave()
	mission.plan[1] = {"wave": "classic", "tasks": ["power", "crate"]}
	begin_wave()
	spawn_queue.clear()
	phase = "preparing"
	preparation_left = 9999.0
	await get_tree().create_timer(0.4).timeout
	hud.banner_left = 0
	hud.radio_left = 0
	await _look_at_item(mission.tasks[0].items[0].pos, 2.2)
	await _capture(folder, "mission_breaker.png")
	await _look_at_item(mission.tasks[1].items[0].pos, 3.2)
	await _capture(folder, "mission_crate.png")
	_place_player(Vector3(0.4, 0.05, 2.0), 180)
	await get_tree().create_timer(0.5).timeout
	await _capture(folder, "mission_blackout_hall.png")
	print("MISSION_CAPTURE_COMPLETE")
	get_tree().quit()

## Stands the player a few steps from a task item, looking at it.
func _look_at_item(at: Vector3, gap: float) -> void:
	var from := at + Vector3(gap, 0.05, 0.6)
	var line := at + Vector3(0, 0.5, 0) - (from + Vector3(0, 1.62, 0))
	_place_player(from, rad_to_deg(atan2(-line.x, -line.z)), rad_to_deg(atan2(line.y, Vector2(line.x, line.z).length())))
	await get_tree().create_timer(0.5).timeout

## Screenshots of the menus: title screen, co-op lobby as host and as guest, weapon shop.
func _run_menu_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(2.0).timeout
	await _capture(folder, "menu_main.png")
	profile.mission = 2
	hud.show_menu("main")
	await get_tree().create_timer(0.3).timeout
	await _capture(folder, "menu_main_villa.png")
	hud.show_menu("board")
	await get_tree().create_timer(0.3).timeout
	await _capture(folder, "menu_board_villa.png")
	profile.mission = 1
	hud.show_menu("main")
	# Two made-up runs, so that the leaderboard has something to show.
	profile.record("normal", {"score": 58400, "round": 10, "seconds": 1265, "victory": true, "kills": 369, "team": "TEAM", "date": "2026-10-04"})
	profile.record("normal", {"score": 21350, "round": 6, "seconds": 640, "victory": false, "kills": 142, "team": "KOOP", "date": "2026-10-04"})
	hud.show_menu("board")
	await get_tree().create_timer(0.3).timeout
	await _capture(folder, "menu_board.png")
	hud.show_menu("main")
	host_match()
	await get_tree().create_timer(0.5).timeout
	await _capture(folder, "menu_host.png")
	leave_lobby()
	hud.show_menu("join")
	await get_tree().create_timer(0.3).timeout
	await _capture(folder, "menu_join.png")
	hud.show_menu("main")
	for mode in ["settings", "skins", "skills"]:
		hud.show_menu(mode)
		await get_tree().create_timer(0.3).timeout
		await _capture(folder, "menu_%s.png" % mode)
	hud.show_menu("main")
	team_enabled = false
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	# The readouts while playing, with something in every pocket.
	credits = 2600
	wave = 4
	player.unlock("ak")
	player.items.grenade = 2
	player.items.flashbang = 1
	player.mask_level = 2
	player.filter_left = 20.0
	player.armor = 50.0
	player.plate_level = 2
	player.health = 74.0
	_place_player(Vector3(0, 0.05, 12.5), 180)
	mission._start_task("codes")
	await get_tree().create_timer(0.8).timeout
	await _capture(folder, "menu_hud.png")
	pause_run()
	await get_tree().create_timer(0.3).timeout
	await _capture(folder, "menu_pause.png")
	resume_run()
	player.position = (cabin.points.shop as Vector3) + Vector3(0, 0.05, 0)
	await get_tree().create_timer(0.4).timeout
	open_shop()
	await _capture(folder, "menu_shop.png")
	for tab in ["mods", "use"]:
		hud._open_tab(tab)
		await get_tree().create_timer(0.3).timeout
		await _capture(folder, "menu_shop_%s.png" % tab)
	print("MENU_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots and numbers for the shotgun: hip, sights, blast, pump stroke, reload.
func _run_shotgun_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	_place_player(Vector3(-1.5, 0.05, 3.2), 200)
	player.unlock("shotgun")
	await get_tree().create_timer(0.8).timeout
	await _capture(folder, "shotgun_hip.png")
	Input.action_press("aim")
	await get_tree().create_timer(0.6).timeout
	await _capture(folder, "shotgun_aim.png")
	Input.action_release("aim")
	_place_player(Vector3(0.4, 0.05, 1.0), 180)
	var target := spawn_enemy("mauler", "mauler_hazmat")
	target.set_physics_process(false)
	target.position = Vector3(0.4, 0.05, 4.2)
	var far := spawn_enemy("mauler", "mauler_female")
	far.set_physics_process(false)
	far.position = Vector3(0.4, 0.05, 19.0)
	await get_tree().create_timer(0.5).timeout
	var pitch_before := player.camera.rotation.x
	player.shoot()
	print("SHOTGUN close: dead=%s health=%.0f/%.0f ammo=%d kick=%.3f trauma=%.2f" % [str(target.dead), target.health, target.max_health, player.ammo, player.camera.rotation.x - pitch_before, player.trauma])
	await _capture(folder, "shotgun_blast.png")
	await get_tree().create_timer(0.22).timeout
	await _capture(folder, "shotgun_pump.png")
	await get_tree().create_timer(0.9).timeout
	print("SHOTGUN settled pitch=%.3f pump_clock=%.2f" % [player.camera.rotation.x - pitch_before, player.pump_clock])
	await _capture(folder, "shotgun_gore.png")
	player.camera.rotation.x = 0.0
	await get_tree().physics_frame
	var probe := PhysicsRayQueryParameters3D.create(player.camera.global_position, player.camera.global_position - player.camera.global_basis.z * 90.0, 1 | 4 | 8, [player.get_rid()])
	var seen := get_world_3d().direct_space_state.intersect_ray(probe)
	print("SHOTGUN probe: ", "nothing" if seen.is_empty() else "%s at %.1f m" % [str(seen.collider), player.camera.global_position.distance_to(seen.position)], " cooldown=%.2f reload=%.2f ammo=%d far_at=%s" % [player.shot_cooldown, player.reload_left, player.ammo, str(far.global_position)])
	player.shoot()
	print("SHOTGUN far (18 m): health=%.0f/%.0f" % [far.health, far.max_health])
	await get_tree().create_timer(1.1).timeout
	player.ammo = 2
	player.start_reload()
	await get_tree().create_timer(1.0).timeout
	await _capture(folder, "shotgun_reload.png")
	await get_tree().create_timer(2.4).timeout
	print("SHOTGUN reload: ammo=%d reserve=%d loading=%s" % [player.ammo, player.reserve, str(player.loading_shells)])
	print("SHOTGUN_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots of the mutant hound: standing, galloping, in mid-leap and dead.
func _run_ripper_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	_place_player(Vector3(-1.5, 0.05, 13.0), 180)
	var hound := spawn_enemy("ripper")
	hound.position = Vector3(-0.5, 0.05, 16.0)
	hound.set_physics_process(false)
	for i in range(20):
		hound.model.animate(1.0 / 60.0, 0.0)
	await _capture_from(folder, "ripper_side.png", hound.position + Vector3(2.6, 0.9, 0.3), hound.position + Vector3(0, 0.5, 0), 45)
	await _capture_from(folder, "ripper_front.png", hound.position + Vector3(-0.8, 0.8, -2.4), hound.position + Vector3(0, 0.55, 0), 45)
	for i in range(14):
		hound.model.animate(1.0 / 60.0, 6.0)
	await _capture_from(folder, "ripper_gallop.png", hound.position + Vector3(2.6, 0.9, 0.3), hound.position + Vector3(0, 0.5, 0), 45)
	# Released far away: it sprints in, leaps and bites.
	hound.position = Vector3(-1.5, 0.05, 23.5)
	hound.set_physics_process(true)
	var leapt := false
	var airborne_height := 0.0
	var first_hit := -1.0
	var clock := 0.0
	while clock < 7.0:
		await get_tree().physics_frame
		clock += get_physics_process_delta_time()
		if hound.leap == "air":
			airborne_height = maxf(airborne_height, hound.global_position.y)
			if not leapt:
				leapt = true
				await _capture_from(folder, "ripper_leap.png", (hound.global_position + player.global_position) * 0.5 + Vector3(4.0, 1.2, 0.0), (hound.global_position + player.global_position) * 0.5 + Vector3(0, 0.6, 0), 60)
		if player.health < 100 and first_hit < 0.0:
			first_hit = clock
	print("RIPPER leapt=%s peak=%.2f first_hit=%.2f player_hp=%d distance=%.1f state=%s" % [str(leapt), airborne_height, first_hit, int(player.health), hound.global_position.distance_to(player.global_position), hound.model.state])
	await _capture(folder, "ripper_attack_view.png")
	hound.receive_hit(9999, Vector3.BACK)
	await get_tree().create_timer(1.6).timeout
	await _capture_from(folder, "ripper_dead.png", hound.global_position + Vector3(2.2, 1.2, 1.0), hound.global_position + Vector3(0, 0.2, 0), 50)
	print("RIPPER_CAPTURE_COMPLETE")
	get_tree().quit()

## A place to stand on the way from `start` to `goal`, `gap` metres before the goal.
func _back_from(goal: Vector3, start: Vector3, gap: float) -> Vector3:
	var route: PackedVector3Array = cabin.path_between(start, goal)
	if route.size() < 2:
		return goal
	var left := gap
	for i in range(route.size() - 1, 0, -1):
		var piece: float = route[i].distance_to(route[i - 1])
		if piece >= left:
			return route[i].lerp(route[i - 1], left / piece)
		left -= piece
	return route[0]

## Stands the player at `from`, looking at `target`, and takes a picture.
func _shot_at(folder: String, file: String, from: Vector3, target: Vector3, wait: float = 0.7, quiet: bool = true) -> void:
	var line := target - (from + Vector3(0, 1.62, 0))
	_place_player(from + Vector3(0, 0.05, 0), rad_to_deg(atan2(-line.x, -line.z)), rad_to_deg(atan2(line.y, Vector2(line.x, line.z).length())))
	await get_tree().create_timer(wait).timeout
	if quiet:
		hud.banner_left = 0
		hud.radio_left = 0
	await _capture(folder, file)

## Ends the round that is on and starts the next one, without anybody attacking.
func _next_quiet_round() -> void:
	if phase == "wave":
		for task in mission.tasks:
			if task.state == "active":
				task.state = "done"
		complete_wave()
	begin_wave()
	spawn_queue.clear()
	phase = "preparing"
	preparation_left = 9999.0

## Screenshots of the story's stations: the closed house, the module's crate, the cellar
## door, the lab, Nadja behind her glass and beside the squad, the helicopter on the ground.
func _run_story_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	story_in_checks = true
	intro_skipped = true
	start_run()
	mission.plain()
	preparation_left = 9999.0
	var spots: Dictionary = cabin.points
	var eye := Vector3(0, 1.3, 0)
	await get_tree().create_timer(1.0).timeout
	hud.banner_left = 0
	hud.radio_left = 0
	await _capture(folder, "story_01_arrival.png")
	# The house at first: planks across the lounge, a barricade on the stairs, the cellar sealed.
	await _shot_at(folder, "story_02_wing_shut.png", spots.hall + Vector3(-1.2, 0, 0.4), spots.wing + Vector3(-2.0, 1.2, 0.2))
	await _shot_at(folder, "story_03_stairs_shut.png", _back_from(spots.upper_gate, spots.hall, 2.6), spots.upper_gate + Vector3(-1.1, 1.1, 0))
	await _shot_at(folder, "story_04_cellar_door_sealed.png", Vector3(-4.75, 0, -6.2), Vector3(-2.4, 1.25, -7.7))
	await _shot_at(folder, "story_05_outer_stairs_shut.png", _back_from(spots.outer_gate, spots.side_door_out, 3.0), spots.outer_gate + Vector3(0, 1.2, 1.2))
	# Three rounds on, the house is open.
	for i in range(3):
		_next_quiet_round()
	for task in mission.tasks:
		task.state = "done"
	complete_wave()
	preparation_left = 9999.0
	await _shot_at(folder, "story_06_wing_open.png", spots.hall + Vector3(-1.2, 0, 0.4), spots.wing + Vector3(-2.0, 1.2, 0.2), 1.4)
	await _shot_at(folder, "story_07_stairs_open.png", _back_from(spots.upper_gate, spots.hall, 2.6), spots.upper_gate + Vector3(-1.1, 1.1, 0), 0.7, false)
	# Three clues give Nadja away; the next round brings the module.
	for i in range(3):
		mission._finish(mission._start_task("crate"), true)
	begin_wave()
	spawn_queue.clear()
	phase = "preparing"
	preparation_left = 9999.0
	var drop: Dictionary = mission.task_of("module")
	var crate: Vector3 = drop.items[0].pos
	_place_player(crate + Vector3(7.0, 0.05, 5.0), 0)
	# The helicopter is over the drop point after half its pass; a little later the
	# parachute is in the air.
	await get_tree().create_timer(StoryDirector.PASS_SECONDS * 0.5 - 0.6).timeout
	if is_instance_valid(story.heli):
		await _shot_at(folder, "story_08_flyover.png", crate + Vector3(16.0, 0, 12.0), story.heli.global_position, 0.05)
	await get_tree().create_timer(3.4).timeout
	await _shot_at(folder, "story_09_parachute.png", crate + Vector3(8.0, 0, 6.0), crate + Vector3(0, 9.0, 0), 0.05)
	await get_tree().create_timer(5.0).timeout
	await _shot_at(folder, "story_10_module_crate.png", crate + Vector3(2.6, 0, 1.4), crate + Vector3(0, 0.5, 0), 0.6, false)
	mission.apply_use(int(drop.id), 0, 99.0)
	await get_tree().create_timer(0.3).timeout
	# The cellar door: where the module goes, and the module at work.
	var hack: Dictionary = mission.task_of("hack")
	var door_view: Vector3 = _back_from(spots.cellar_hack, spots.hall, 1.9)
	await _shot_at(folder, "story_11_cellar_panel.png", door_view, spots.cellar_hack + eye, 0.8, false)
	mission.apply_use(int(hack.id), 0, 99.0)
	await _shot_at(folder, "story_12_hack_running.png", door_view, spots.cellar_hack + eye, 1.2)
	await _shot_at(folder, "story_13_hack_close.png", spots.cellar_hack + (door_view - spots.cellar_hack).normalized() * 1.05, spots.cellar_hack + Vector3(0, 1.25, 0), 0.5)
	hack.jams = []
	hack.left = 0.4
	await get_tree().create_timer(1.6).timeout
	await _shot_at(folder, "story_14_cellar_open.png", Vector3(-4.75, 0, -6.2), Vector3(-2.4, 1.25, -7.7), 0.6, false)
	# Down into the lab.
	complete_wave()
	begin_wave()
	spawn_queue.clear()
	phase = "preparing"
	preparation_left = 9999.0
	await _shot_at(folder, "story_15_cellar_stairs.png", _back_from(spots.lab_entry, spots.cellar_door, 7.0), spots.lab_entry + eye, 0.9)
	await _shot_at(folder, "story_16_lab.png", _back_from(spots.lab, spots.lab_entry, 7.5), spots.lab + eye, 0.9)
	await _shot_at(folder, "story_17_lab_north.png", spots.lab + Vector3(3.0, 0, 3.0), spots.tunnel_door + eye, 0.9)
	await _shot_at(folder, "story_18_nadja_glass.png", spots.lab_glass + Vector3(2.2, 0, 0.6), spots.nadja + Vector3(0, 1.3, 0), 1.2, false)
	await _shot_at(folder, "story_19_nadja_close.png", spots.lab_glass + Vector3(-0.5, 0, 0), spots.nadja + Vector3(0, 1.4, 0), 0.8)
	var drives: Dictionary = mission.task_of("drives")
	if not drives.is_empty():
		# The drives sit in the servers: seen from a step beside the spot in front of one,
		# looking at its bay.
		var spot: Vector3 = drives.items[0].pos
		var facing := float(drives.items[0].yaw)
		var ahead := Vector3(-sin(facing), 0, -cos(facing))
		await _shot_at(folder, "story_20_drive.png", spot + Vector3(ahead.z, 0, -ahead.x) * 0.9 - ahead * 0.5, spot + ahead * 0.7 + Vector3(0, 1.15, 0), 0.6, false)
		for task in mission.tasks:
			task.state = "done"
	# Her door.
	complete_wave()
	begin_wave()
	spawn_queue.clear()
	phase = "preparing"
	preparation_left = 9999.0
	var rescue: Dictionary = mission.task_of("rescue")
	var door_spot: Vector3 = spots.nadja_door
	await _shot_at(folder, "story_21_nadja_door.png", door_spot + Vector3(2.4, 0, 1.2), spots.nadja_hack + Vector3(0, 1.2, -0.8), 0.8, false)
	mission.apply_use(int(rescue.id), 0, 99.0)
	await _shot_at(folder, "story_22_rescue_running.png", door_spot + Vector3(1.6, 0, 0.6), spots.nadja_hack + Vector3(0, 1.25, 0), 1.2)
	# A third of the way through, the C.R.U. blow the tunnel.
	rescue.jams = []
	rescue.left = float(rescue.total) * 0.705
	_place_player(spots.lab + Vector3(2.0, 0.05, 2.5), 0)
	await get_tree().create_timer(0.35).timeout
	await _shot_at(folder, "story_23_tunnel_blast.png", spots.lab + Vector3(2.0, 0, 2.5), spots.tunnel_door + eye, 0.25, false)
	spawn_queue.clear()
	mission.ambush_left = -1.0
	await _shot_at(folder, "story_24_tunnel_open.png", spots.lab + Vector3(0.6, 0, 0.5), spots.tunnel_in + eye, 1.6)
	await _shot_at(folder, "story_25_tunnel.png", spots.tunnel_in + Vector3(0, 0, 1.2), spots.tunnel_in + Vector3(-3.0, 1.6, -3.5), 0.8)
	await _shot_at(folder, "story_26_bunker.png", spots.tunnel_out + Vector3(1.5, 0, 6.5), spots.tunnel_out + Vector3(0, 1.3, -1.5), 0.8)
	for foe in enemies.get_children():
		foe.queue_free()
	alive_count = 0
	spawn_queue.clear()
	rescue.left = 0.4
	_place_player(door_spot + Vector3(2.6, 0.05, 1.6), 0)
	await get_tree().create_timer(1.3).timeout
	await _shot_at(folder, "story_27_nadja_free.png", door_spot + Vector3(2.6, 0, 1.6), spots.nadja_door + Vector3(-1.2, 1.2, -1.0), 0.5, false)
	# She follows.
	await get_tree().create_timer(3.0).timeout
	if is_instance_valid(story.nadja):
		var behind: Vector3 = story.nadja.global_position
		await _shot_at(folder, "story_28_nadja_follows.png", player.global_position - Vector3(0, 0.05, 0), behind + Vector3(0, 1.2, 0), 0.3)
		await _capture_from(folder, "story_29_nadja_and_squad.png", spots.lab + Vector3(-1.5, 1.9, 0.5), behind.lerp(player.global_position, 0.5) + Vector3(0, 1.0, 0), 62.0)
	# The last round: to the helicopter.
	for foe in enemies.get_children():
		foe.queue_free()
	alive_count = 0
	spawn_queue.clear()
	complete_wave()
	begin_wave()
	spawn_queue.clear()
	phase = "preparing"
	preparation_left = 9999.0
	var evac: Dictionary = mission.task_of("evac")
	var pad: Vector3 = spots.landing
	_place_player(_back_from(pad, spots.front_door_out, 13.0) + Vector3(0, 0.05, 0), 0)
	if is_instance_valid(story.nadja):
		story.nadja.global_position = player.global_position + Vector3(1.2, 0, 0.8)
	evac.left = 9.0
	await get_tree().create_timer(4.6).timeout
	await _shot_at(folder, "story_30_evac_approach.png", _back_from(pad, spots.front_door_out, 13.0), story.heli.global_position if is_instance_valid(story.heli) else pad, 0.05, false)
	await get_tree().create_timer(5.2).timeout
	await _shot_at(folder, "story_31_evac_landed.png", _back_from(pad, spots.front_door_out, 13.0), pad + Vector3(0, 2.0, 0), 0.3, false)
	await _capture_from(folder, "story_32_evac_wide.png", pad + Vector3(13.0, 3.2, 9.0), pad + Vector3(0, 1.8, 0), 62.0)
	print("STORY stage=%s wave=%d nadja=%s heli=%s state=%s open=%s" % [story.stage, wave, str(is_instance_valid(story.nadja)), story.heli_job, state, str(story.export_state()[3])])
	if is_instance_valid(story.nadja):
		story.nadja.global_position = pad + Vector3(2.0, 0.05, 3.5)
	_place_player(pad + Vector3(3.0, 0.05, 4.5), 0)
	await get_tree().create_timer(1.2).timeout
	await _capture(folder, "story_33_victory.png")
	print("STORY end: state=%s stage=%s" % [state, story.stage])
	print("STORY_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots of the arrival: the helicopter, the ropes, the squad on the ground.
func _run_intro_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	# On a map without a landing zone the south yard stands in for it.
	if not cabin.points.has("landing"):
		cabin.points["landing"] = Vector3(2.0, 0, 27.0)
	story_in_checks = true
	start_run()
	var shots := [[0.5, "intro_0_first"], [2.7, "intro_1_approach"], [3.6, "intro_2_ropes"], [1.6, "intro_3_descent"], [1.6, "intro_4_second"], [1.8, "intro_5_down"], [1.6, "intro_6_leaving"]]
	for shot in shots:
		await get_tree().create_timer(float(shot[0])).timeout
		await _capture(folder, str(shot[1]) + ".png")
	await get_tree().create_timer(4.0).timeout
	await _capture(folder, "intro_7_start.png")
	print("INTRO state=%s controlled=%s intro_left=%.1f player=%s team=%d" % [state, str(player.controlled), story.intro_left, str(player.global_position.snapped(Vector3.ONE * 0.1)), team.size()])
	print("INTRO_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots of what came with v0.9: the Medic and its cloud, the shield bearer, gas in
## the yard and in the house, the blast of a grenade, the cabinet upstairs, the dead.
func _run_v9_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	team_enabled = false
	start_run()
	mission.plain()
	preparation_left = 9999.0
	hud.banner_left = 0
	hud.radio_left = 0
	var south := Vector3(0, 0, 13.0)
	# The Medic among a few of its own.
	var medic := spawn_enemy("healer")
	medic.set_physics_process(false)
	medic.position = south + Vector3(0, 0.05, 9.0)
	medic._drift(0.0)
	# Those the gas touches are strengthened; the last one stands outside it.
	var friends: Array = []
	for offset in [Vector3(-2.5, 0, 1.0), Vector3(2.2, 0, -1.5), Vector3(-0.9, 0, -3.4), Vector3(0.7, 0, -5.4)]:
		var friend := spawn_enemy("mauler")
		friend.set_physics_process(false)
		friend.position = medic.position + offset
		friend.rotation.y = PI
		friends.append(friend)
	for friend in friends:
		if medic.in_cloud((friend as Infected).global_position):
			(friend as Infected).soak()
	await _shot_at(folder, "v9_01_medic.png", south, medic.position + Vector3(0, 1.0, 0), 1.0)
	await _capture_from(folder, "v9_02_medic_above.png", medic.position + Vector3(6.0, 7.0, -9.0), medic.position + Vector3(0, 0.5, 0), 60.0)
	await _capture_from(folder, "v9_02b_buffed.png", medic.position + Vector3(-0.1, 1.5, -7.4), medic.position + Vector3(-0.1, 1.2, -4.4), 50.0)
	await _capture_from(folder, "v9_02c_medic_close.png", medic.position + Vector3(1.6, 1.6, -3.4), medic.position + Vector3(0, 1.1, 0), 50.0)
	print("V9 buffed: %s" % [friends.map(func(friend: Variant) -> bool: return (friend as Infected).warded > 0.0)])
	for foe in enemies.get_children():
		foe.queue_free()
	alive_count = 0
	# The shield bearer, from the front, from the side and from behind.
	var bearer := spawn_enemy("cru_shield")
	bearer.set_physics_process(false)
	bearer.position = south + Vector3(0, 0.05, 5.5)
	bearer.model.rotation.y = PI
	await get_tree().create_timer(0.6).timeout
	await _shot_at(folder, "v9_03_shield_front.png", south, bearer.position + Vector3(0, 1.1, 0), 0.5)
	await _capture_from(folder, "v9_04_shield_side.png", bearer.position + Vector3(2.6, 1.5, -1.2), bearer.position + Vector3(0, 1.0, -0.2), 55.0)
	await _capture_from(folder, "v9_05_shield_back.png", bearer.position + Vector3(-1.0, 1.6, 2.6), bearer.position + Vector3(0, 1.0, 0), 55.0)
	bearer.receive_hit(9999.0, Vector3.BACK)
	await get_tree().create_timer(1.3).timeout
	await _capture_from(folder, "v9_06_shield_down.png", bearer.position + Vector3(2.4, 1.6, -2.0), bearer.position + Vector3(0, 0.3, 0), 55.0)
	for foe in enemies.get_children():
		foe.queue_free()
	alive_count = 0
	# The third body of the C.R.U., beside the first.
	var ranks := [["cru", -0.9], ["cru3", 0.9]]
	for entry in ranks:
		var soldier := spawn_enemy("cru_assault", str(entry[0]))
		soldier.set_physics_process(false)
		soldier.position = south + Vector3(float(entry[1]), 0.05, 4.0)
		soldier.model.rotation.y = 0.0
	await get_tree().create_timer(0.6).timeout
	await _capture_from(folder, "v9_06b_cru3.png", south + Vector3(0.0, 1.5, 1.2), south + Vector3(0, 1.0, 4.0), 55.0)
	for foe in enemies.get_children():
		foe.queue_free()
	alive_count = 0
	# The Elite beside an ordinary soldier, weapons up.
	var pair: Array[CruSoldier] = []
	for entry in [["cru_assault", -0.9], ["cru_elite", 0.9]]:
		var trooper := spawn_enemy(str(entry[0])) as CruSoldier
		trooper.set_physics_process(false)
		trooper.position = south + Vector3(float(entry[1]), 0.05, 4.0)
		trooper.model.rotation.y = 0.0
		pair.append(trooper)
	for step in range(30):
		for trooper in pair:
			trooper.body.aiming = step > 10
			trooper.model.animate(1.0 / 60.0, 0.0)
	await get_tree().create_timer(0.3).timeout
	await _capture_from(folder, "v10_elite.png", south + Vector3(0.0, 1.5, 1.2), south + Vector3(0, 1.0, 4.0), 55.0)
	await _capture_from(folder, "v10_elite_close.png", south + Vector3(1.5, 1.75, 2.5), south + Vector3(0.9, 1.5, 4.0), 40.0)
	for foe in enemies.get_children():
		foe.queue_free()
	alive_count = 0
	# What his gas grenade leaves behind.
	gas.burst(south + Vector3(-5.0, 0, 6.0))
	await get_tree().create_timer(3.5).timeout
	await _shot_at(folder, "v10_gas_grenade.png", south + Vector3(-0.5, 0, 1.5), south + Vector3(-5.0, 1.0, 6.0), 0.4)
	gas.clear()
	# A pocket of gas in the yard, from outside and from inside.
	var pocket := gas._add(south + Vector3(9.0, 0, 9.0), 600.0, 1.0)
	await _shot_at(folder, "v9_07_gas_pocket.png", south + Vector3(-3.0, 0, -1.0), (pocket.pos as Vector3) + Vector3(0, 1.0, 0), 1.2)
	await _shot_at(folder, "v9_08_gas_inside.png", (pocket.pos as Vector3) + Vector3(1.0, 0, 1.0), south + Vector3(0, 1.4, -4.0), 2.6, false)
	pocket.going = true
	# Gas on the ground floor of the house: from the hall, and looking down from the gallery.
	gas._set_flood("on", 600.0)
	gas.flood_strength = 1.0
	await _shot_at(folder, "v9_09_flood_hall.png", Vector3(0, 0, 6.0), Vector3(0, 1.3, -2.0), 2.4, false)
	await _shot_at(folder, "v9_10_flood_gallery.png", cabin.points.gallery, Vector3(1.5, 0.5, 2.0), 1.0, false)
	gas._set_flood("", 0.0)
	gas.flood_strength = 0.0
	# The ammunition cabinet upstairs.
	var cabinet: Vector3 = cabin.stations[cabin.stations.size() - 1].pos
	await _shot_at(folder, "v9_11_upper_station.png", cabinet + Vector3(-2.6, 0, 1.4), cabinet + Vector3(0, 1.1, 0), 1.2)
	# A dead scientist of each kind; what the soldiers dropped is cleared away first.
	for crate in pickups.get_children():
		crate.queue_free()
	var places := [south + Vector3(-1.5, 0, 6.0), south + Vector3(2.0, 0, 6.0)]
	mission.lay_bodies(places, [PI * 0.5, PI * 0.5 + 0.6])
	mission._sync_props()
	# They lie there before any errand asks for them: no tag, no marker.
	await _shot_at(folder, "v9_12a_bodies_before.png", south + Vector3(0.2, 0, 2.2), south + Vector3(0.2, 0.2, 6.0), 0.5)
	var first := mission._start_task("codes")
	mission._sync_props()
	await _shot_at(folder, "v9_12_corpses.png", south + Vector3(0.2, 0, 2.2), south + Vector3(0.2, 0.2, 6.0), 0.8)
	await _capture_from(folder, "v9_12b_corpse_close.png", places[1] + Vector3(1.6, 1.5, -1.6), places[1] + Vector3(0, 0.2, 0.3), 55.0)
	# The blinking tags from the side: they lie on the backs.
	for i in range(2):
		var body := mission.body_props[i] as Node3D
		var tag: Vector3 = body.to_global(MissionDirector.CORPSES[MissionDirector.corpse_at(places[i])].back)
		await _capture_from(folder, "v9_12%s_tag_side.png" % ["e", "f"][i], tag + Vector3(0.9, 0.12, 0.5), tag + Vector3(0, -0.05, 0), 45.0)
	print("V9 corpses: %d and %d" % [MissionDirector.corpse_at(places[0]), MissionDirector.corpse_at(places[1])])
	# The same two as carriers of a sample case: the tag lies on the lid.
	mission.clear()
	mission.lay_bodies(places)
	mission._start_task("samples")
	mission._sync_props()
	for i in range(2):
		var lid: Vector3 = MissionDirector.CORPSES[MissionDirector.corpse_at(places[i])].case
		await _capture_from(folder, "v9_12%s_case.png" % ["c", "d"][i], places[i] + lid + Vector3(0.75, 0.7, 0.75), places[i] + lid + Vector3(0, -0.05, 0), 55.0)
		await _capture_from(folder, "v9_12%s_case_side.png" % ["c", "d"][i], places[i] + lid + Vector3(1.1, 0.08, 0.0), places[i] + lid + Vector3(0, -0.08, 0), 40.0)
	# The blast of a grenade, as it unfolds.
	_place_player(south + Vector3(0, 0.05, 0), 180)
	await get_tree().create_timer(0.5).timeout
	fx.explosion(south + Vector3(0, 0.4, 9.0), 6.5, "blast")
	var moments := [0.03, 0.07, 0.12, 0.2, 0.4, 1.0]
	for i in range(moments.size()):
		await get_tree().create_timer(float(moments[i])).timeout
		await _capture(folder, "v9_13_blast_%d.png" % (i + 1))
	# A shell from the launcher, held still in front of the lens.
	await get_tree().create_timer(2.5).timeout
	var grenade40 := Throwable.new()
	grenade40.game = self
	grenade40.kind = "grenade"
	grenade40.impact = true
	ordnance.add_child(grenade40)
	grenade40.freeze = true
	grenade40.set_physics_process(false)
	grenade40.global_position = south + Vector3(0.0, 1.4, 6.0)
	grenade40.shell.look_at(grenade40.global_position + Vector3(1.0, 0.12, 0.2))
	var lamp := OmniLight3D.new()
	lamp.light_energy = 1.2
	lamp.omni_range = 3.0
	add_child(lamp)
	lamp.global_position = grenade40.global_position + Vector3(0.2, 0.4, -0.5)
	await _capture_from(folder, "v9_14_shell.png", grenade40.global_position + Vector3(0.03, 0.07, -0.36), grenade40.global_position, 40.0)
	lamp.queue_free()
	grenade40.queue_free()
	print("V9_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots of a grenade's blast as it unfolds, and of a shell from the launcher.
func _run_blast_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	mission.plain()
	preparation_left = 9999.0
	var south := Vector3(0, 0, 13.0)
	_place_player(south + Vector3(0, 0.05, 0), 180)
	await get_tree().create_timer(1.0).timeout
	fx.explosion(south + Vector3(0, 0.4, 9.0), 6.5, "blast")
	var moments := [0.03, 0.07, 0.12, 0.2, 0.4, 1.0]
	for i in range(moments.size()):
		await get_tree().create_timer(float(moments[i])).timeout
		await _capture(folder, "blast_%d.png" % (i + 1))
	print("BLAST_CAPTURE_COMPLETE")
	get_tree().quit()

## Pictures of the heal grenade's field - a plain one and one that raises the fallen - from
## the survivor's eye, from above, and beside a fire and a bank of gas to tell them apart
## (--heal-check --capture-dir=<folder>).
func _run_heal_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	mission.plain()
	preparation_left = 9999.0
	var south := Vector3(0, 0, 13.0)
	_place_player(south + Vector3(0, 0.05, 0), 180)
	for mate in team:
		mate.set_physics_process(false)
	await get_tree().create_timer(1.0).timeout
	heal.open(south + Vector3(-4.5, 0, 9.0), 0)
	heal.open(south + Vector3(4.5, 0, 9.0), 1)
	if team.size() > 0:
		team[0].global_position = south + Vector3(4.5, 0.05, 9.0)
		team[0].strengthen(HealField.BUFF_SECONDS)
	await get_tree().create_timer(1.6).timeout
	await _capture_from(folder, "heal_1_eye.png", south + Vector3(0, 1.6, 0), south + Vector3(0, 0.6, 9.0), 62)
	await _capture_from(folder, "heal_2_above.png", south + Vector3(0.2, 13.0, 8.6), south + Vector3(0, 0, 9.0), 62)
	fire.ignite(south + Vector3(-4.5, 0, 17.5))
	gas._add(south + Vector3(4.5, 0, 17.5), 60.0, 1.0)
	await get_tree().create_timer(1.5).timeout
	await _capture_from(folder, "heal_3_beside_fire_and_gas.png", south + Vector3(0, 9.0, 3.0), south + Vector3(0, 0, 13.0), 62)
	print("HEAL_CAPTURE_COMPLETE fields=%d" % heal.fields.size())
	get_tree().quit()

## Pictures of the two exploding infected side by side, of the burst of each a few moments
## apart, and of the second one's puddle while it lies and while it dries away
## (--boomer-check --capture-dir=<folder>).
func _run_boomer_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	mission.plain()
	preparation_left = 9999.0
	var south := Vector3(0, 0, 13.0)
	_place_player(south + Vector3(0, 0.05, 0), 180)
	await get_tree().create_timer(1.0).timeout
	var eye := south + Vector3(0, 1.6, 1.0)
	var looks := ["charger", "boomer2"]
	var pair: Array[Infected] = []
	for i in range(2):
		var one := spawn_enemy("charger", looks[i])
		one.set_physics_process(false)
		one.position = south + Vector3(-1.1 + i * 2.2, 0.05, 5.0)
		pair.append(one)
	await get_tree().create_timer(0.6).timeout
	await _capture_from(folder, "boomer_0_pair.png", eye, south + Vector3(0, 1.0, 5.0), 50)
	pair[0].position = south + Vector3(-2.5, 0.05, 8.0)
	pair[1].position = south + Vector3(2.5, 0.05, 8.0)
	var waits := [0.1, 0.02, 0.06, 0.12, 0.3, 0.9]
	for i in range(2):
		var at: Vector3 = pair[i].global_position
		pair[i].receive_hit(9999.0, Vector3.BACK)
		for step in range(waits.size()):
			await get_tree().create_timer(float(waits[step])).timeout
			await _capture_from(folder, "boomer_%d_%s_%d.png" % [i + 1, looks[i], step + 1], eye + Vector3(at.x * 0.5, 0, 0), at + Vector3(0, 0.8, 0), 60)
		await _capture_from(folder, "boomer_%d_%s_floor.png" % [i + 1, looks[i]], at + Vector3(0.2, 7.5, -0.4), at, 60)
	if not fx.puddles.is_empty():
		var pool: Decal = fx.puddles[0]
		var life: Tween = pool.get_meta("life")
		life.custom_step(CombatEffects.PUDDLE_SECONDS + CombatEffects.PUDDLE_FADE * 0.6)
		await _capture_from(folder, "boomer_3_puddle_drying.png", pool.global_position + Vector3(0.2, 7.5, -0.4), pool.global_position, 60)
	print("BOOMER_CAPTURE_COMPLETE puddles=%d" % fx.puddles.size())
	get_tree().quit()

## Screenshots of what stands and lies around: each kind of dead body (with its case and,
## for two of them, the blinking tag of an errand), the trees at the edge of the yard, and
## that edge without its fence.
func _run_scene_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	mission.plain()
	preparation_left = 9999.0
	var south := Vector3(0, 0, 13.0)
	# One place for each kind of body: the kind follows from where it lies.
	var places: Array = []
	for kind in range(MissionDirector.CORPSES.size()):
		for step in range(400):
			var pos := south + Vector3(-6.0 + kind * 3.0 + (step % 20) * 0.5, 0, 6.0 + int(step / 20.0) * 0.5)
			if MissionDirector.corpse_at(pos) == kind:
				var apart := true
				for other in places:
					apart = apart and (other as Vector3).distance_to(pos) > 2.4
				if apart:
					places.append(pos)
					break
	var yaws: Array = []
	for place in places:
		yaws.append(PI * 0.5)
	mission.lay_bodies(places, yaws)
	mission._sync_props()
	print("SCENE bodies: %d of %d kinds, model trees: %d" % [places.size(), MissionDirector.CORPSES.size(), cabin.model_trees])
	var lamp := OmniLight3D.new()
	lamp.light_energy = 1.4
	lamp.omni_range = 6.0
	add_child(lamp)
	for i in range(places.size()):
		var place: Vector3 = places[i]
		lamp.global_position = place + Vector3(0.6, 2.2, -0.8)
		await _capture_from(folder, "scene_corpse_%d.png" % (i + 1), place + Vector3(1.9, 2.3, -1.9), place + Vector3(0, 0.15, 0.1), 50.0)
	lamp.queue_free()
	# Two of them carry what an errand asks for: the tag blinks on the lid of the case.
	mission._start_task("samples")
	mission._sync_props()
	await _shot_at(folder, "scene_corpses_errand.png", south + Vector3(0.0, 0, 1.5), south + Vector3(0.5, 0.2, 7.5), 0.9)
	mission.clear()
	# The edge of the yard, where the fence stood, and the trees beyond it.
	await _shot_at(folder, "scene_edge_south.png", Vector3(-12.0, 0, 38.0), Vector3(-20.0, 3.0, 60.0), 1.0)
	await _shot_at(folder, "scene_edge_west.png", Vector3(-34.0, 0, 8.0), Vector3(-60.0, 4.0, 2.0), 0.8)
	await _shot_at(folder, "scene_trees_from_house.png", Vector3(0, 0, 11.0), Vector3(14.0, 5.0, 60.0), 0.8)
	print("SCENE_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots of the gas: a bank in the yard as it spreads (from the ground, from above
## and from inside), gas over a side of the yard, the edge beyond the fence, a gas grenade's
## cloud and the flooded ground floor. Then the launcher's arc while it is aimed.
func _run_gas_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	mission.plain()
	preparation_left = 9999.0
	var south := Vector3(0, 0, 13.0)
	var start := south + Vector3(6.0, 0, 16.0)
	var bank: Dictionary = gas._start_bank(start)
	bank.heading = 0.4
	bank.grow = 5
	await _shot_at(folder, "gas_1_first_patch.png", south + Vector3(-6.0, 0, 2.0), start + Vector3(0, 0.8, 0), 6.0)
	for i in range(5):
		gas._spread(bank)
	print("GAS patches: %d, covered %d m2" % [gas.pockets.size(), int(gas.covered())])
	await _shot_at(folder, "gas_2_bank.png", south + Vector3(-6.0, 0, 2.0), start + Vector3(4.0, 0.8, 2.0), 6.5)
	# From above, to see how far it reaches.
	await _shot_at(folder, "gas_3_bank_far.png", Vector3(2.0, 0, 10.5), start + Vector3(5.0, 0.6, 3.0), 0.8)
	# Standing in it, without a mask: the haze, the warning and the first harm.
	var inside: Vector3 = (gas.pockets[1] as Dictionary).pos
	await _shot_at(folder, "gas_4_inside.png", inside + Vector3(0.5, 0, 0.5), south + Vector3(0, 1.4, -4.0), 4.2, false)
	# With a mask on.
	player.mask_level = 2
	player.filter_left = player.filter_capacity()
	player.health = 100.0
	await _shot_at(folder, "gas_5_inside_mask.png", inside + Vector3(0.5, 0, 0.5), start + Vector3(12.0, 1.0, 6.0), 1.6, false)
	player.mask_level = 0
	player.filter_left = 0.0
	player.health = 100.0
	gas.clear()
	# Gas over a whole side of the yard, seen from the house door.
	cabin.set_gas("south")
	await _shot_at(folder, "gas_6_side.png", Vector3(0, 0, 11.0), Vector3(4.0, 1.0, 34.0), 1.5)
	cabin.set_gas("")
	# The edge of the yard.
	await _shot_at(folder, "gas_7_fence.png", Vector3(-30.0, 0, 30.0), Vector3(-52.0, 1.5, 44.0), 0.8)
	# The cloud of a gas grenade.
	gas.burst(south + Vector3(-5.0, 0, 6.0))
	await get_tree().create_timer(3.5).timeout
	await _shot_at(folder, "gas_8_grenade.png", south + Vector3(-0.5, 0, 1.5), south + Vector3(-5.0, 1.0, 6.0), 0.4)
	gas.clear()
	# The ground floor under gas.
	gas._set_flood("on", 600.0)
	gas.flood_strength = 1.0
	player.health = 100.0
	await _shot_at(folder, "gas_9_flood_hall.png", Vector3(0, 0, 6.0), Vector3(0, 1.3, -2.0), 2.4, false)
	await _shot_at(folder, "gas_10_flood_gallery.png", cabin.points.gallery, Vector3(1.5, 0.5, 2.0), 1.0, false)
	gas._set_flood("", 0.0)
	gas.flood_strength = 0.0
	# The launcher, aimed: the arc of its shell.
	player.health = 100.0
	player.unlock("launcher")
	_place_player(south + Vector3(0, 0.05, 0), 180, 4.0)
	Input.action_press("aim")
	await get_tree().create_timer(0.8).timeout
	await _capture(folder, "gas_11_launcher_arc.png")
	Input.action_release("aim")
	print("GAS_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots of the UMP: from the hip, through each sight, the magazine change, and the
## shop tabs that sell its parts and the ballistic plates.
func _run_ump_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	_place_player(Vector3(0, 0.05, 12.5), 180)
	player.unlock("ump")
	# Each look: what is fitted, then a picture from the hip and one aimed.
	var looks := [["1_plain", []], ["2_reddot", ["reddot"]], ["3_scope", ["scope"]], ["4_silencer", ["scope", "reddot", "silencer"]]]
	for entry in looks:
		for part in entry[1]:
			player.fit("ump", str(part))
		await get_tree().create_timer(0.6).timeout
		await _capture(folder, "ump_%s_hip.png" % entry[0])
		Input.action_press("aim")
		await get_tree().create_timer(0.7).timeout
		await _capture(folder, "ump_%s_aim.png" % entry[0])
		Input.action_release("aim")
		await get_tree().create_timer(0.35).timeout
	# The magazine change, step by step.
	player.ammo = 3
	player.start_reload()
	var waits := [0.2, 0.22, 0.25, 0.35, 0.3, 0.22, 0.14, 0.14]
	for i in range(waits.size()):
		await get_tree().create_timer(float(waits[i])).timeout
		await _capture(folder, "ump_5_reload_%d.png" % (i + 1))
	await get_tree().create_timer(0.8).timeout
	print("UMP ammo=%d sound=%s flash=%.2f quiet=%s parts=%s" % [player.ammo, str(player.gun().sound), float(player.gun().flash), str(player.gun().get("quiet", false)), str(player.inventory.ump.fitted)])
	wave = 7
	credits = 5000
	var counter: Vector3 = cabin.points.shop
	_place_player(counter + Vector3(0, 0.05, 0.6), 0)
	await get_tree().create_timer(0.3).timeout
	open_shop()
	for tab in ["mods", "gear", "weapons", "heavy"]:
		hud._open_tab(tab)
		await get_tree().create_timer(0.4).timeout
		await _capture(folder, "ump_6_shop_%s.png" % tab)
	print("UMP_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots of a gun (--gun=ak, ump, mp7, mg2 ...): from the hip and aimed, with each
## sight if it takes parts, its magazine change, and what the shop shows of it. At night as
## in a mission; with --gun-day by the daylight of the test room, to see the model itself.
func _run_gun_check() -> void:
	var folder := _capture_dir()
	var id := "ak"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--gun="):
			id = arg.trim_prefix("--gun=")
	await get_tree().create_timer(1.5).timeout
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	mission.plain()
	preparation_left = 9999.0
	if "--gun-day" in OS.get_cmdline_user_args():
		cabin.set_daylight(true)
	_place_player(Vector3(0, 0.05, 12.5), 180)
	player.unlock(id)
	# Something to aim at: three infected standing still at 12, 20 and 30 metres.
	for gap in [12.0, 20.0, 30.0]:
		var foe := spawn_enemy("mauler")
		foe.set_physics_process(false)
		foe.position = Vector3((gap - 20.0) * 0.12, 0.05, 12.5 + gap)
		foe.rotation.y = 0.0
	# --gun-motion: frame sequences of the weapon in motion instead (see _gun_motion).
	if "--gun-motion" in OS.get_cmdline_user_args():
		await _gun_motion(folder, id)
		print("GUN_CAPTURE_COMPLETE")
		get_tree().quit()
		return
	var looks := [["1_plain", []], ["2_reddot", ["reddot"]], ["3_scope", ["scope"]], ["4_silencer", ["scope", "reddot", "silencer"]]]
	if not Survivor.ATTACHMENTS.has(id):
		looks = [["1_plain", []]]
	for entry in looks:
		for part in entry[1]:
			# (Only the parts this gun takes.)
			if (Survivor.ATTACHMENTS[id] as Dictionary).has(str(part)):
				player.fit(id, str(part))
		await get_tree().create_timer(0.6).timeout
		await _capture(folder, "%s_%s_hip.png" % [id, entry[0]])
		Input.action_press("aim")
		await get_tree().create_timer(0.7).timeout
		await _capture(folder, "%s_%s_aim.png" % [id, entry[0]])
		Input.action_release("aim")
		await get_tree().create_timer(0.35).timeout
	# --gun-fire: a picture of a shot, its flash at the muzzle.
	if "--gun-fire" in OS.get_cmdline_user_args():
		player.shot_cooldown = 0.0
		player.shoot()
		await _capture(folder, "%s_4b_fire.png" % id)
		await get_tree().create_timer(0.4).timeout
	player.ammo = 3
	player.start_reload()
	var waits := [0.2, 0.25, 0.28, 0.38, 0.33, 0.24, 0.16, 0.16]
	# The moments are those of a reload of two and a half seconds.
	var pace: float = float(Survivor.WEAPONS[id].reload_time) / 2.5
	if Survivor.WEAPONS[id].has("drum"):
		# A drum: swung open (2.1 s), three shells of a second each, shut again.
		waits = [0.5, 0.7, 0.8, 0.5, 0.35, 0.5, 2.6, 0.5]
		pace = 1.0
	for i in range(waits.size()):
		await get_tree().create_timer(float(waits[i]) * pace).timeout
		await _capture(folder, "%s_5_reload_%d.png" % [id, i + 1])
	await get_tree().create_timer(0.9 * pace).timeout
	print("SHOT gun=%s ammo=%d sound=%s parts=%s" % [id, player.ammo, str(player.gun().sound), str(player.inventory[id].get("fitted", {}))])
	# What the shop says about it: on the list it is sold on, as somebody sees it who has
	# not got it yet (in a round that has it), and its parts in the list of parts.
	var tab := str(Survivor.WEAPONS[id].get("group", "weapons"))
	credits = 3000
	if id != "rifle":
		player.equip_weapon("rifle", true)
		player.drop_weapon(id)
	_place_player((cabin.points.shop as Vector3) + Vector3(0, 0.05, 0.6), 0)
	await get_tree().create_timer(0.3).timeout
	open_shop()
	hud._open_tab(tab)
	hud.counter.pick("weapon", id)
	await get_tree().create_timer(0.9).timeout
	await _capture(folder, "%s_6_shop_%s.png" % [id, tab])
	if Survivor.ATTACHMENTS.has(id):
		buy_weapon(id)
		hud._open_tab("mods")
		hud.counter.pick("part", id, "reddot")
		await get_tree().create_timer(0.9).timeout
		await _capture(folder, "%s_6_shop_mods.png" % id)
	print("SHOP gun=%s tab=%s credits=%d owned=%s" % [id, tab, credits, str(player.inventory.has(id))])
	print("GUN_CAPTURE_COMPLETE")
	get_tree().quit()

## A weapon's animations one after another, step by step (--gun-anim, --gun=<id>): standing
## and looking about, firing a whole magazine from the hip, the reload after it, aiming in,
## firing aimed, aiming out, and the same with every part fitted. Recorded with the movie
## writer (--write-movie x.avi --fixed-fps 60), each frame is one physics step; a MARK line
## names the frame each part begins with. --gun-fps instead: no recording, vsync off, and the
## frame times of standing still against those of firing four magazines (with their cases).
func _run_gun_anim() -> void:
	var id := "hornet"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--gun="):
			id = arg.trim_prefix("--gun=")
	var timing := "--gun-fps" in OS.get_cmdline_user_args()
	await get_tree().create_timer(1.0).timeout
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	mission.plain()
	preparation_left = 9999.0
	cabin.set_daylight(not timing)
	_place_player(Vector3(0, 0.05, 12.5), 180)
	player.unlock(id)
	for gap in [6.0, 12.0, 20.0]:
		var foe := spawn_enemy("mauler")
		foe.set_physics_process(false)
		foe.position = Vector3((gap - 12.0) * 0.1, 0.05, 12.5 + gap)
		foe.rotation.y = 0.0
	if timing:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		await _steps(60)
		var still := await _frame_times(150, "", 0)
		var firing := await _frame_times(0, id, 4)
		print("GUN_FPS still avg=%.2fms p99=%.2fms max=%.2fms | firing avg=%.2fms p99=%.2fms max=%.2fms frames=%d | cases thrown=%d about=%d tinks=%d" % [still[0], still[1], still[2], firing[0], firing[1], firing[2], int(firing[3]), brass.thrown, brass.count(), brass.tinks])
		print("GUN_ANIM_COMPLETE")
		get_tree().quit()
		return
	await _steps(30)
	_mark("idle")
	for i in range(70):
		player.look_delta = Vector2(sin(i * 0.12) * 22.0, cos(i * 0.09) * 6.0)
		await get_tree().physics_frame
	await _steps(20)
	_mark("fire_hip")
	await _fire_out(0)
	await _steps(30)
	_mark("reload_empty")
	player.start_reload()
	await _steps(int(float(Survivor.WEAPONS[id].reload_time) * 60.0) + 20)
	_mark("aim_in")
	Input.action_press("aim")
	await _steps(30)
	_mark("fire_aim")
	await _fire_out(14)
	await _steps(15)
	_mark("aim_out")
	Input.action_release("aim")
	await _steps(35)
	for part in (Survivor.ATTACHMENTS.get(id, {}) as Dictionary):
		if str(part) != "scope":
			player.fit(id, str(part))
	await _steps(20)
	_mark("parts_aim_in")
	Input.action_press("aim")
	await _steps(30)
	_mark("parts_fire_aim")
	player.ammo = 24
	await _fire_out(12)
	await _steps(12)
	_mark("parts_reload")
	Input.action_release("aim")
	player.start_reload()
	await _steps(int(float(Survivor.WEAPONS[id].reload_time) * 60.0) + 20)
	_mark("end")
	print("GUN_ANIM gun=%s ammo=%d cases thrown=%d about=%d tinks=%d" % [id, player.ammo, brass.thrown, brass.count(), brass.tinks])
	print("GUN_ANIM_COMPLETE")
	get_tree().quit()

func _steps(count: int) -> void:
	for i in range(count):
		await get_tree().physics_frame

func _mark(title: String) -> void:
	print("MARK %s frame=%d" % [title, Engine.get_frames_drawn()])

## Holds the trigger down, a shot each physics step the weapon allows, until keep rounds
## are left (0: until it is empty and the slide stays back).
func _fire_out(keep: int) -> void:
	player.shot_cooldown = 0.0
	while player.ammo > keep:
		player.shoot()
		await get_tree().physics_frame
	player.trigger_held = false

## Frame times over count frames standing still, or (count 0) while firing as many
## magazines of the weapon, each reloaded: [average ms, 99th percentile ms, longest ms, frames].
func _frame_times(count: int, id: String, magazines: int) -> Array:
	var times: Array[float] = []
	var last := Time.get_ticks_usec()
	var left := magazines
	var frames := 0
	while (count > 0 and frames < count) or (count == 0 and left > 0):
		if count == 0 and player.reload_left <= 0.0:
			if player.ammo > 0:
				player.shoot()
			else:
				player.start_reload()
				left -= 1
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		frames += 1
	times.sort()
	var total := 0.0
	for time in times:
		total += time
	return [total / maxf(1.0, times.size()), times[int(times.size() * 0.99)], times[times.size() - 1], frames]

## --gun-check --gun-motion: the weapon in motion, a picture every few hundredths of a
## second of game time, with the game slowed to a fifth so that each is taken on time:
## a second of full fire, the trigger let go (what runs on), a reload, aiming in and out.
## A MOTION line for each picture gives its game time, the drum's angle and the bolt's way
## back (on a weapon that has them).
func _gun_motion(folder: String, id: String) -> void:
	await get_tree().create_timer(0.8).timeout
	player.ammo = player.magazine_size()
	var fire := func() -> void:
		player.shoot()
	var bolt := player.weapon.find_child("Bolt", true, false) as Node3D
	var rest: Vector3 = bolt.position if bolt != null else Vector3.ZERO
	Engine.time_scale = 0.2
	var start := Time.get_ticks_msec()
	var clock := 0.0
	for part in [["1_feuer", 26, 0.04], ["2_auslauf", 16, 0.06], ["3_nachladen", 22, 0.15], ["4_zielen_rein", 10, 0.035], ["5_zielen_raus", 10, 0.035]]:
		match str(part[0]):
			"1_feuer":
				get_tree().physics_frame.connect(fire)
			"2_auslauf":
				get_tree().physics_frame.disconnect(fire)
			"3_nachladen":
				player.ammo = 3
				player.start_reload()
			"4_zielen_rein":
				Input.action_press("aim")
			"5_zielen_raus":
				Input.action_release("aim")
		for i in range(int(part[1])):
			await get_tree().create_timer(float(part[2])).timeout
			clock += float(part[2])
			var file := "%s_%s_%02d.png" % [id, part[0], i + 1]
			await _capture(folder, file)
			print("MOTION %s t=%.2f turn=%.0f speed=%.1f bolt=%.3f ammo=%d" % [file, clock, rad_to_deg(player.rotor_turn), player.rotor_speed, (bolt.position - rest).z if bolt != null else 0.0, player.ammo])
	Engine.time_scale = 1.0
	print("MOTION took %d ms" % (Time.get_ticks_msec() - start))

## Screenshots of the newer weapons: from the hip, aimed, and the shop that sells them.
func _run_weapons_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	_place_player(Vector3(0, 0.05, 12.5), 180)
	for id in WeaponView.MODELS:
		player.unlock(id)
		await get_tree().create_timer(0.7).timeout
		await _capture(folder, "weapon_%s_hip.png" % id)
		Input.action_press("aim")
		await get_tree().create_timer(0.6).timeout
		await _capture(folder, "weapon_%s_aim.png" % id)
		Input.action_release("aim")
		await get_tree().create_timer(0.3).timeout
	wave = 7
	credits = 5000
	var counter: Vector3 = cabin.points.shop
	_place_player(counter + Vector3(0, 0.05, 0.6), 0)
	await get_tree().create_timer(0.3).timeout
	open_shop()
	hud._open_tab("heavy")
	await get_tree().create_timer(0.4).timeout
	await _capture(folder, "shop_heavy.png")
	hud._open_tab("weapons")
	await get_tree().create_timer(0.4).timeout
	await _capture(folder, "shop_weapons.png")
	print("WEAPONS_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots of what came with v0.14: the menus with the mode of the night and the
## abilities in service, the five new weapons, a blow with the weapon, fire, the soldiers'
## falls, the shop's new lists, a round with a modifier and the end of an endless night.
func _run_v14_check() -> void:
	var folder := _capture_dir()
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	await tick.call(2.0)
	# A career like a few good nights, so that there are points to spend.
	profile.totals = {"missions": 6, "victories": 3, "kills": 2505, "special_kills": 915, "cru_kills": 177, "revives": 16, "objectives": 43, "seconds": 5227}
	hud.show_menu("main")
	await tick.call(0.3)
	await _capture(folder, "menu_main.png")
	hud.show_menu("skills")
	await tick.call(0.3)
	await _capture(folder, "menu_skills.png")
	hud._open_settings("main")
	await tick.call(0.3)
	await _capture(folder, "menu_settings.png")
	profile.mode = "endless"
	profile.modifiers = true
	hud.show_menu("main")
	await tick.call(0.3)
	await _capture(folder, "menu_main_endless.png")
	profile.record(Profile.board("normal", "endless"), {"score": 48200, "round": 14, "seconds": 1820, "victory": false, "kills": 512, "team": "TEAM", "date": "2026-10-04"})
	hud.show_menu("board")
	await tick.call(0.3)
	await _capture(folder, "menu_board_endless.png")
	profile.mode = "story"
	profile.modifiers = false
	# --- the five new weapons
	start_run()
	set_process(false)
	mission.plain()
	preparation_left = 9999.0
	hud.banner_left = 0
	hud.radio_left = 0
	_place_player(Vector3(0, 0.05, 12.5), 180)
	for id in ["m14", "svd", "flamer", "nitro", "fifty"]:
		player.unlock(id)
		await tick.call(0.7)
		await _capture(folder, "weapon_%s_hip.png" % id)
		Input.action_press("aim")
		await tick.call(0.6)
		await _capture(folder, "weapon_%s_aim.png" % id)
		Input.action_release("aim")
		await tick.call(0.3)
	# The double rifle, broken open to be loaded.
	player.equip_weapon("nitro", true)
	await tick.call(0.5)
	player.ammo = 0
	player.start_reload()
	await tick.call(float(Survivor.WEAPONS.nitro.reload_time) * 0.45)
	await _capture(folder, "weapon_nitro_open.png")
	await tick.call(float(Survivor.WEAPONS.nitro.reload_time) * 0.6)
	# --- a blow with the weapon
	_place_player(Vector3(0, 0.05, 22.0), 180)
	player.equip_weapon("rifle", true)
	var near := spawn_enemy("mauler")
	near.position = Vector3(0.15, 0.05, 23.6)
	near.alert = true
	await tick.call(0.35)
	player.melee()
	await tick.call(0.1)
	await _capture(folder, "melee_swing.png")
	await tick.call(0.4)
	await _capture(folder, "melee_thrown.png")
	near.receive_hit(99999.0, Vector3.FORWARD)
	# --- the flamethrower
	await tick.call(0.6)
	var row: Array = []
	for i in range(4):
		var foe := spawn_enemy("mauler")
		foe.position = Vector3(-2.2 + i * 1.5, 0.05, 27.0 + (i % 2) * 1.6)
		foe.max_health = 900.0
		foe.health = 900.0
		foe.alert = true
		foe.held_left = 30.0
		row.append(foe)
	player.equip_weapon("flamer", true)
	await tick.call(0.6)
	for i in range(55):
		player.rotation.y = PI + sin(i * 0.11) * 0.22
		player.shoot()
		await get_tree().physics_frame
	player.flame_left = 3.0
	await _capture(folder, "flamer_fire.png")
	await _capture_from(folder, "flamer_side.png", Vector3(7.5, 2.4, 21.0), Vector3(0, 1.0, 26.0), 55)
	player.flame_left = 0.0
	for foe in row:
		foe.receive_hit(99999.0, Vector3.FORWARD)
	# --- the Molotov cocktail
	await tick.call(1.0)
	_place_player(Vector3(0, 0.05, 22.0), 180)
	player.equip_weapon("rifle", true)
	player.items.molotov = 1
	player.throw_cooldown = 0.0
	player.throw("molotov")
	var waited := 0
	while fire.fires.is_empty() and waited < 300:
		await get_tree().physics_frame
		waited += 1
	var burning: Vector3 = fire.fires[0].pos if not fire.fires.is_empty() else Vector3(0, 0, 34.0)
	for i in range(4):
		var foe := spawn_enemy("mauler" if i < 3 else "cru_assault")
		foe.position = burning + Vector3(-1.6 + i * 1.1, 0.05, 0.6 - (i % 2) * 1.2)
		foe.max_health = 1500.0
		foe.health = 1500.0
		foe.alert = true
		foe.held_left = 30.0
	await tick.call(1.3)
	await _capture(folder, "molotov_fire.png")
	await _capture_from(folder, "molotov_side.png", burning + Vector3(6.5, 2.6, -5.5), burning + Vector3(0, 0.7, 0), 55)
	await tick.call(5.5)
	await _capture_from(folder, "molotov_late.png", burning + Vector3(6.5, 2.6, -5.5), burning + Vector3(0, 0.7, 0), 55)
	fire.clear()
	for node in get_tree().get_nodes_in_group("infected"):
		(node as Infected).receive_hit(99999.0, Vector3.FORWARD)
	# --- the falls of the soldiers, six at a time
	var clips: Array = SoldierVisual.FALLS + SoldierVisual.DEATHS
	var kinds := ["cru_assault", "cru_shotgunner", "cru_heavy", "cru_marksman", "cru_medic", "cru_commander", "cru_elite", "cru_shield"]
	for group in range(2):
		var line: Array[CruSoldier] = []
		for i in range(6):
			var trooper := spawn_enemy(kinds[(group * 6 + i) % kinds.size()]) as CruSoldier
			trooper.position = Vector3(-6.0 + i * 2.4, 0.05, 25.0)
			trooper.set_physics_process(false)
			trooper.model.rotation.y = 0.0
			line.append(trooper)
		for step in range(20):
			for trooper in line:
				trooper.model.animate(1.0 / 60.0, 0.0)
		for i in range(6):
			line[i].model.die(str(clips[group * 6 + i]))
		for step in range(34):
			for trooper in line:
				trooper.model.animate(1.0 / 60.0, 0.0)
		await _capture_from(folder, "falls_%d_mid.png" % (group + 1), Vector3(0, 2.4, 17.5), Vector3(0, 0.5, 25.0), 68)
		for step in range(220):
			for trooper in line:
				trooper.model.animate(1.0 / 60.0, 0.0)
		await _capture_from(folder, "falls_%d_down.png" % (group + 1), Vector3(0, 2.4, 17.5), Vector3(0, 0.5, 25.0), 68)
		await _capture_from(folder, "falls_%d_left.png" % (group + 1), Vector3(-3.6, 3.4, 21.2), Vector3(-3.6, 0.0, 25.0), 62)
		await _capture_from(folder, "falls_%d_right.png" % (group + 1), Vector3(3.6, 3.4, 21.2), Vector3(3.6, 0.0, 25.0), 62)
		for trooper in line:
			trooper.queue_free()
		alive_count = 0
		await tick.call(0.3)
	# --- the shop's new lists
	start_run()
	set_process(false)
	mission.plain()
	preparation_left = 9999.0
	wave = 7
	credits = 5000
	var counter: Vector3 = cabin.points.shop
	_place_player(counter + Vector3(0, 0.05, 0.6), 0)
	await tick.call(0.3)
	open_shop()
	for tab in ["use", "weapons", "heavy"]:
		hud._open_tab(tab)
		await tick.call(0.4)
		await _capture(folder, "shop_%s.png" % tab)
	resume_run()
	team_enabled = true
	start_run()
	set_process(false)
	mission.plain()
	preparation_left = 9999.0
	credits = 2000
	_place_player(counter + Vector3(0, 0.05, 0.6), 0)
	await tick.call(0.3)
	open_shop()
	buy_item("squad_armor")
	hud._open_tab("team")
	await tick.call(0.4)
	await _capture(folder, "shop_team.png")
	resume_run()
	# --- a round with a modifier
	team_enabled = false
	profile.modifiers = true
	start_run()
	set_process(false)
	mission.plain()
	_place_player(Vector3(0, 0.05, 12.5), 180)
	begin_wave()
	spawn_queue.clear()
	complete_wave()
	begin_wave()
	await tick.call(0.6)
	await _capture(folder, "round_modifier.png")
	profile.modifiers = false
	# --- the end of an endless night
	profile.mode = "endless"
	start_run()
	set_process(false)
	wave = 14
	score = 48200
	kills = 512
	finish(false)
	await tick.call(0.5)
	await _capture(folder, "end_endless.png")
	print("V14_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots of what came with v0.15: the abilities page before and after one of the
## trees is chosen, the shop with a trade and a sling, the syringe's tile, the view when
## ducked, and the end of a round.
func _run_v15_check() -> void:
	var folder := _capture_dir()
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	await tick.call(2.0)
	profile.totals = {"missions": 6, "victories": 3, "kills": 2505, "special_kills": 915, "cru_kills": 177, "revives": 16, "objectives": 43, "seconds": 5227}
	hud.show_menu("main")
	await tick.call(0.3)
	await _capture(folder, "menu_main.png")
	hud.show_menu("skills")
	await tick.call(0.3)
	await _capture(folder, "skills_choose.png")
	choose_class("jaeger")
	hud.show_menu("skills")
	await tick.call(0.3)
	await _capture(folder, "skills_chosen.png")
	hud._open_settings("main")
	await tick.call(0.3)
	await _capture(folder, "menu_settings.png")
	start_run()
	set_process(false)
	mission.plain()
	preparation_left = 9999.0
	hud.banner_left = 0
	hud.radio_left = 0
	wave = 4
	credits = 1500
	var counter: Vector3 = cabin.points.shop
	_place_player(counter + Vector3(0, 0.05, 0.6), 0)
	await tick.call(0.3)
	open_shop()
	for tab in ["weapons", "sidearms", "heavy", "gear"]:
		hud._open_tab(tab)
		await tick.call(0.4)
		await _capture(folder, "shop_%s.png" % tab)
	buy_weapon("ak")
	buy_weapon("pistol")
	buy_weapon("sniper")
	buy_item("sling")
	hud._open_tab("weapons")
	await tick.call(0.4)
	await _capture(folder, "shop_weapons_after.png")
	resume_run()
	_place_player(Vector3(0, 0.05, 12.5), 180)
	player.equip_weapon("ak", true)
	await tick.call(0.7)
	await _capture(folder, "hud_standing.png")
	player.health = 45.0
	player.inject()
	await tick.call(0.3)
	await _capture(folder, "hud_syringe.png")
	await tick.call(0.8)
	player.set_crouched(true)
	await tick.call(0.6)
	await _capture(folder, "hud_ducked.png")
	Input.action_press("aim")
	await tick.call(0.5)
	await _capture(folder, "hud_ducked_aim.png")
	Input.action_release("aim")
	player.set_crouched(false)
	player.health = 30.0
	begin_wave()
	spawn_queue.clear()
	complete_wave()
	await tick.call(0.5)
	await _capture(folder, "round_done.png")
	print("V15_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots of the classes (--classes-check): the page of each, its special weapon in
## hand, the weapon crate beside the shop with its choice of three, and the shop.
func _run_classes_check() -> void:
	var folder := _capture_dir()
	var tick := func(seconds: float) -> Signal: return get_tree().create_timer(seconds).timeout
	await tick.call(2.0)
	# A career in the middle: three of the four stages are open.
	profile.totals = {"missions": 12, "victories": 5, "kills": 6000, "special_kills": 1500, "cru_kills": 200, "revives": 20, "objectives": 60, "seconds": 20000}
	skills.measure(profile.totals)
	for id: String in Skills.CLASSES:
		choose_class(id)
		choose_option(id, 1, 1)
		hud.show_menu("skills")
		await tick.call(0.3)
		await _capture(folder, "class_%s.png" % id)
	choose_class("sturm")
	start_run()
	set_process(false)
	mission.plain()
	preparation_left = 9999.0
	hud.banner_left = 0
	hud.radio_left = 0
	wave = 4
	credits = 1500
	var counter: Vector3 = cabin.points.shop
	_place_player(counter + Vector3(0, 0.05, 0.6), 0)
	await tick.call(0.3)
	weapon_finds.on_farm = true
	weapon_finds.round_over(4)
	hud.banner_left = 0
	print("CRATE at=%s shop=%s offers=%s" % [weapon_finds.crate.global_position, shop_position(), weapon_finds.pending])
	var crate_at: Vector3 = weapon_finds.crate.global_position
	var out := crate_at.direction_to(Vector3(counter.x, crate_at.y, counter.z))
	_place_player(crate_at + out * 1.8 + Vector3(0, 0.05, 0), 0)
	player.rotation.y = atan2(out.x, out.z)
	player.camera.look_at(crate_at + Vector3(0, 0.3, 0))
	await tick.call(0.6)
	await _capture(folder, "crate.png")
	interact_blocked_until = 0
	interact()
	await tick.call(0.8)
	await _capture(folder, "crate_pick.png")
	take_pick(str(pick.offers[1]))
	await tick.call(0.5)
	await _capture(folder, "crate_taken.png")
	hud.banner_left = 0
	_place_player(counter + Vector3(0, 0.05, 0.6), 0)
	await tick.call(0.3)
	open_shop()
	for tab in ["weapons", "heavy"]:
		hud._open_tab(tab)
		await tick.call(0.4)
		await _capture(folder, "shop_%s.png" % tab)
	resume_run()
	_place_player(Vector3(0, 0.05, 12.5), 180)
	await tick.call(0.4)
	player._select_slot(int(Survivor.KINDS.special.key))
	await tick.call(1.2)
	await _capture(folder, "special_hud.png")
	print("CLASSES_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots of the C.R.U.: the roles in a row, their moves, and a fire fight.
func _run_cru_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	_place_player(Vector3(0, 0.05, 13.0), 180)
	var kinds := ["cru_assault", "cru_shotgunner", "cru_heavy", "cru_marksman", "cru_medic", "cru_commander"]
	var line: Array[CruSoldier] = []
	for i in range(kinds.size()):
		var trooper := spawn_enemy(kinds[i]) as CruSoldier
		trooper.position = Vector3(-3.0 + i * 1.2, 0.05, 18.0)
		trooper.set_physics_process(false)
		trooper.model.rotation.y = 0.0
		line.append(trooper)
	for step in range(30):
		for trooper in line:
			trooper.body.aiming = step > 10
			trooper.model.animate(1.0 / 60.0, 0.0)
	await _capture_from(folder, "cru_lineup.png", Vector3(0, 1.5, 13.6), Vector3(0, 1.0, 18.0), 50)
	await _capture_from(folder, "cru_closeup.png", Vector3(-1.6, 1.6, 16.2), Vector3(-0.5, 1.2, 18.0), 45)
	# The moves: on one knee, sidestep, throw, roll.
	line[0].body.soldier.crouched = true
	line[1].body.soldier.throw()
	line[3].body.soldier.crouched = true
	for step in range(22):
		for i in range(line.size()):
			var trooper := line[i]
			if i == 2:
				trooper.position.x += 1.9 / 60.0
			if i == 4:
				trooper.position.x -= 1.9 / 60.0
			trooper.model.animate(1.0 / 60.0, 0.0)
	await _capture_from(folder, "cru_moves.png", Vector3(0, 1.4, 13.8), Vector3(0, 0.9, 18.0), 50)
	line[5].body.soldier.roll(0.72)
	for step in range(20):
		for trooper in line:
			trooper.model.animate(1.0 / 60.0, 0.0)
	await _capture_from(folder, "cru_roll.png", Vector3(3.0, 1.2, 15.0), Vector3(3.0, 0.6, 18.0), 45)
	for trooper in line:
		trooper.body.soldier.crouched = false
	# A fire fight: the squad out in the yard, the survivor on the porch.
	var spots := [Vector3(-9, 0.05, 30), Vector3(-4, 0.05, 33), Vector3(1, 0.05, 31), Vector3(6, 0.05, 34), Vector3(10, 0.05, 30), Vector3(3, 0.05, 37)]
	for i in range(line.size()):
		line[i].position = spots[i]
		line[i].set_physics_process(true)
	player.health = 100.0
	var clock := 0.0
	var shots := 0
	var rolls := 0
	var hurt_at := -1.0
	var taken := 0
	while clock < 9.0:
		await get_tree().physics_frame
		clock += get_physics_process_delta_time()
		for trooper in line:
			if trooper.volley > 0:
				shots += 1
			if trooper.roll_left > 0.0:
				rolls += 1
		if player.health < 100.0 and hurt_at < 0.0:
			hurt_at = clock
		# The survivor shoots back at whoever is nearest, so that they have to dodge.
		if int(clock * 4.0) != int((clock - get_physics_process_delta_time()) * 4.0):
			var nearest: CruSoldier = null
			for trooper in line:
				if not trooper.dead and (nearest == null or trooper.global_position.distance_to(player.global_position) < nearest.global_position.distance_to(player.global_position)):
					nearest = trooper
			if nearest != null:
				alarm(player.camera.global_position, (nearest.global_position + Vector3(0, 1.1, 0) - player.camera.global_position).normalized())
		if taken == 0 and clock > 3.0:
			taken = 1
			await _capture(folder, "cru_fight_view.png")
		if taken == 1 and clock > 6.0:
			taken = 2
			var mid := (line[1].global_position + line[2].global_position) * 0.5
			await _capture_from(folder, "cru_fight_side.png", mid + Vector3(7.0, 2.2, 4.0), mid + Vector3(0, 0.9, 0), 55)
	var gaps: Array = []
	for trooper in line:
		gaps.append(snappedf(trooper.global_position.distance_to(player.global_position), 0.1))
	print("CRU shots_frames=%d roll_frames=%d first_hurt=%.1f player_hp=%d gaps=%s" % [shots, rolls, hurt_at, int(player.health), str(gaps)])
	line[0].receive_hit(9999, Vector3.BACK)
	line[2].receive_hit(9999, Vector3.FORWARD, true)
	await get_tree().create_timer(1.6).timeout
	await _capture_from(folder, "cru_dead.png", line[0].global_position + Vector3(2.4, 1.3, 1.2), line[0].global_position + Vector3(0, 0.2, 0), 50)
	print("CRU_CAPTURE_COMPLETE")
	get_tree().quit()

## Screenshots of the squad: standing, fighting, down and getting up.
func _run_team_check() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(1.5).timeout
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	_place_player(Vector3(0.0, 0.05, 2.6), 180)
	team[0].global_position = Vector3(-1.5, 0.05, 2.3)
	team[1].global_position = Vector3(1.5, 0.05, 2.3)
	await get_tree().create_timer(1.2).timeout
	await _capture_from(folder, "team_front.png", Vector3(0.0, 1.5, 5.8), Vector3(0.0, 1.0, 2.3), 55)
	for mate in team:
		var at := mate.global_position
		var ahead := Vector3(-sin(mate.rotation.y), 0, -cos(mate.rotation.y))
		var beside := Vector3(-ahead.z, 0, ahead.x)
		await _capture_from(folder, "team_%s_front.png" % mate.look, at + ahead * 2.1 + Vector3(0, 1.3, 0), at + Vector3(0, 1.0, 0), 50)
		await _capture_from(folder, "team_%s_side.png" % mate.look, at + beside * 2.1 + Vector3(0, 1.3, 0), at + Vector3(0, 1.0, 0), 50)
		# The aimed stance: weapon up, as when a target is in sight.
		for i in range(30):
			mate.visual.animate(1.0 / 60.0, Vector3.ZERO, true, false)
		mate.set_physics_process(false)
		await _capture_from(folder, "team_%s_aim_side.png" % mate.look, at - beside * 2.1 + Vector3(0, 1.3, 0), at + Vector3(0, 1.0, 0), 50)
		await _capture_from(folder, "team_%s_aim_front.png" % mate.look, at + ahead * 2.1 + beside * 0.7 + Vector3(0, 1.4, 0), at + Vector3(0, 1.1, 0), 50)
		mate.set_physics_process(true)
	await _capture(folder, "team_first_person.png")
	_place_player(Vector3(0.4, 0.05, 1.2), 180)
	for mate in team:
		mate.global_position = player.global_position + Basis(Vector3.UP, player.rotation.y) * Vector3(mate.slot.x, 0, 0.6)
	# A fight: the infected come through the front door.
	wave = 4
	for i in range(6):
		var kinds := ["mauler", "mauler", "striker", "mauler", "charger", "mauler"]
		var enemy := spawn_enemy(kinds[i])
		enemy.position = Vector3(-2.0 + i * 0.9, 0.05, 7.0 + (i % 2) * 1.3)
	await get_tree().create_timer(1.0).timeout
	await _capture_from(folder, "team_fight_1.png", Vector3(-3.0, 2.0, 0.6), Vector3(0.6, 1.1, 4.0), 68)
	await get_tree().create_timer(0.5).timeout
	await _capture_from(folder, "team_fight_2.png", Vector3(3.6, 1.8, 0.7), Vector3(0.0, 1.1, 3.4), 68)
	await _capture(folder, "team_fight_view.png")
	await get_tree().create_timer(2.5).timeout
	print("TEAM kills viper=%d scorpion=%d alive=%d hp=%d/%d" % [team[0].kills, team[1].kills, alive_count, int(team[0].health), int(team[1].health)])
	# One of them goes down and is helped up again.
	for node in get_tree().get_nodes_in_group("infected"):
		node.queue_free()
	alive_count = 0
	# Out in the yard, where there is room to watch.
	_place_player(Vector3(0.0, 0.05, 15.0), 180)
	team[0].global_position = Vector3(-1.6, 0.05, 16.5)
	team[1].global_position = Vector3(1.6, 0.05, 16.5)
	await get_tree().create_timer(0.8).timeout
	var spot: Vector3 = team[0].global_position
	var watch := spot + Vector3(-3.2, 1.7, 1.2)
	team[0].receive_damage(999.0, spot + Vector3(0, 0, 3))
	await get_tree().create_timer(0.45).timeout
	await _capture_from(folder, "team_falling.png", watch, spot + Vector3(0, 0.7, -0.3), 60)
	await get_tree().create_timer(1.4).timeout
	await _capture_from(folder, "team_down.png", watch, spot + Vector3(0, 0.3, -0.5), 60)
	team[0].revive()
	await get_tree().create_timer(0.1).timeout
	await _capture_from(folder, "team_rising_0.png", watch, spot + Vector3(0, 0.4, -0.5), 60)
	await get_tree().create_timer(1.3).timeout
	await _capture_from(folder, "team_rising_1.png", watch, spot + Vector3(0, 0.6, -0.5), 60)
	await get_tree().create_timer(1.2).timeout
	await _capture_from(folder, "team_rising_2.png", watch, spot + Vector3(0, 0.8, -0.5), 60)
	await get_tree().create_timer(1.6).timeout
	await _capture_from(folder, "team_up_again.png", watch, spot + Vector3(0, 0.9, -0.5), 60)
	print("TEAM after rise: mode=%s targetable=%s pos=%s shift=%s" % [team[0].visual.mode, str(team[0].is_targetable()), str(team[0].global_position.snapped(Vector3.ONE * 0.01)), str(team[0].visual.shift.position)])
	print("FPS ", Engine.get_frames_per_second(), " draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("TEAM_CAPTURE_COMPLETE")
	get_tree().quit()

## Renders a set of reference screenshots: --visual-check --capture-dir=<folder>.
func _run_visual_check() -> void:
	var folder := _capture_dir()
	team_enabled = false
	await get_tree().create_timer(2.5).timeout
	await _capture(folder, "menu.png")
	start_run()
	set_process(false)
	hud.banner_left = 0
	hud.radio_left = 0
	# 1: every infected type lined up in the great hall.
	_place_player(Vector3(0.2, 0.05, 0.6), 180)
	var lineup := [["mauler", "mauler_hazmat", -3.5], ["mauler", "mauler_female", -2.2], ["charger", "", -0.8], ["striker", "", 0.7], ["ripper", "", 2.0], ["crusher", "", 3.6]]
	var posed: Array[Infected] = []
	for entry in lineup:
		var enemy := spawn_enemy(entry[0], entry[1])
		enemy.position = Vector3(entry[2], 0.05, 4.6 if entry[0] != "crusher" else 5.0)
		enemy.set_physics_process(false)
		posed.append(enemy)
	for step in range(40):
		for enemy in posed:
			enemy.model.animate(1.0 / 60.0, float(enemy.spec.speed))
		await get_tree().process_frame
	await _capture(folder, "lineup.png")
	for enemy in posed:
		enemy.queue_free()
	alive_count = 0
	hud.banner_left = 0
	# 2: first-person view with every weapon, hip and aimed.
	_place_player(Vector3(-1.5, 0.05, 3.2), 200)
	await get_tree().create_timer(0.6).timeout
	await _capture(folder, "view_rifle.png")
	for id in ["p90", "badger", "shotgun"]:
		player.unlock(id)
		await get_tree().create_timer(0.7).timeout
		await _capture(folder, "view_%s.png" % id)
		Input.action_press("aim")
		await get_tree().create_timer(0.6).timeout
		await _capture(folder, "view_%s_aim.png" % id)
		Input.action_release("aim")
	player.equip_weapon("p90")
	_place_player(Vector3(-1.5, 0.05, 3.2), 268)
	await get_tree().create_timer(0.6).timeout
	await _capture(folder, "view_p90_lounge.png")
	# The weapon shop: open between rounds, shuttered during a round, and its menu.
	_place_player(Vector3(0.5, 0.05, 1.4), 4)
	cabin.set_shop_open(true, true)
	await get_tree().create_timer(0.5).timeout
	await _capture(folder, "shop_open.png")
	cabin.set_shop_open(false, true)
	await get_tree().create_timer(0.5).timeout
	await _capture(folder, "shop_closed.png")
	cabin.set_shop_open(true, true)
	credits = 400
	player.inventory.erase("badger")
	player.inventory.erase("shotgun")
	player.equip_weapon("rifle", true)
	_place_player((cabin.points.shop as Vector3) + Vector3(0, 0.05, 0), 0)
	open_shop()
	await _capture(folder, "shop_menu.png")
	resume_run()
	set_process(false)
	hud.banner_left = 0
	# 3: a fight at the front door.
	_place_player(Vector3(0.6, 0.05, 2.6), 176)
	wave = 6
	for i in range(6):
		var kinds := ["mauler", "mauler", "charger", "striker", "mauler", "ripper"]
		var enemy := spawn_enemy(kinds[i])
		enemy.position = Vector3(-1.9 + i * 0.8, 0.05, 6.6 + (i % 2) * 1.4)
	set_process(false)
	await get_tree().create_timer(1.3).timeout
	player.shoot()
	await _capture(folder, "fight_door.png")
	# 3b: what bullets do to a Mauler: stumbling back, then falling.
	for node in get_tree().get_nodes_in_group("infected"):
		node.queue_free()
	fx.clear()
	brass.clear()
	alive_count = 0
	player.health = 100
	player.hurt_amount = 0
	hud.banner_left = 0
	_place_player(Vector3(0.4, 0.05, 2.4), 180)
	var victims: Array[Infected] = []
	for i in range(3):
		var victim := spawn_enemy("mauler", "mauler_hazmat" if i != 1 else "mauler_female")
		victim.position = Vector3(-1.3 + i * 1.5, 0.05, 6.6)
		victims.append(victim)
	await get_tree().create_timer(0.45).timeout
	victims[0].receive_hit(victims[0].max_health * 0.5, Vector3.BACK)
	victims[2].receive_hit(9999, Vector3.BACK)
	await get_tree().create_timer(0.3).timeout
	victims[1].receive_hit(9999, Vector3.BACK, true)
	await get_tree().create_timer(0.3).timeout
	await _capture(folder, "hit_reactions.png")
	await get_tree().create_timer(1.6).timeout
	await _capture(folder, "fallen.png")
	# 3c: the infected come up the stairs.
	for node in get_tree().get_nodes_in_group("infected"):
		node.queue_free()
	alive_count = 0
	player.health = 100
	player.hurt_amount = 0
	_place_player((cabin.points.upper_landing as Vector3) + Vector3(0, 0.05, 0), -21, -24)
	for i in range(3):
		var climber := spawn_enemy("mauler" if i != 1 else "striker")
		climber.position = (cabin.points.stairs_bottom as Vector3) + Vector3(0.9 * i, 0.05, 0.25 * (i - 1))
		climber.receive_hit(1.0, Vector3.LEFT)
	await get_tree().create_timer(2.3).timeout
	await _capture(folder, "stairs_climb.png")
	# 4: outside, with the horde coming through the gas.
	for node in get_tree().get_nodes_in_group("infected"):
		node.queue_free()
	alive_count = 0
	player.health = 100
	player.hurt_amount = 0
	hud.banner_left = 0
	_place_player(Vector3(0.0, 0.05, 10.6), 180)
	await get_tree().create_timer(0.8).timeout
	await _capture(folder, "yard_from_porch.png")
	_place_player(Vector3(-12.0, 0.05, -14.0), -50)
	await get_tree().create_timer(0.8).timeout
	await _capture(folder, "yard_back.png")
	_place_player(Vector3(-2.0, 0.05, 13.0), 185)
	for i in range(8):
		var kinds := ["mauler", "charger", "mauler", "striker", "mauler", "ripper", "mauler", "crusher"]
		var enemy := spawn_enemy(kinds[i])
		enemy.position = Vector3(-7.0 + i * 1.9, 0.05, 21.0 + (i % 3) * 2.0)
	await get_tree().create_timer(1.6).timeout
	await _capture(folder, "yard_horde.png")
	# 5: a Charger going off and a Crusher dying.
	for node in get_tree().get_nodes_in_group("infected"):
		node.queue_free()
	alive_count = 0
	_place_player(Vector3(0.5, 0.05, 3.0), 180)
	player.health = 100
	var bomb := spawn_enemy("charger")
	bomb.position = Vector3(0.3, 0.05, 8.0)
	bomb.set_physics_process(false)
	await get_tree().create_timer(0.4).timeout
	bomb.receive_hit(9999, Vector3.BACK)
	await get_tree().create_timer(0.22).timeout
	await _capture(folder, "charger_blast.png")
	await get_tree().create_timer(1.0).timeout
	await _capture(folder, "charger_aftermath.png")
	var runner := spawn_enemy("striker")
	runner.position = Vector3(-0.4, 0.05, 6.8)
	runner.set_physics_process(false)
	await get_tree().create_timer(0.3).timeout
	runner.receive_hit(9999, Vector3.BACK)
	runner.set_physics_process(true)
	await get_tree().create_timer(1.3).timeout
	await _capture(folder, "striker_growths.png")
	player.health = 100
	_place_player(Vector3(0.5, 0.05, -0.8), 180)
	var giant := spawn_enemy("crusher")
	giant.position = Vector3(0.2, 0.05, 4.6)
	giant.set_physics_process(false)
	await get_tree().create_timer(0.4).timeout
	giant.receive_hit(99999, Vector3.BACK)
	giant.set_physics_process(true)
	await get_tree().create_timer(1.2).timeout
	await _capture(folder, "crusher_acid.png")
	print("FPS ", Engine.get_frames_per_second(), " draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("VISUAL_CAPTURE_COMPLETE")
	get_tree().quit()

## A tour of the whole map from a free camera, plus a bird's-eye plan:
## --map-tour --capture-dir=<folder>.
func _run_map_tour() -> void:
	var folder := _capture_dir()
	await get_tree().create_timer(2.0).timeout
	start_run()
	set_process(false)
	hud.play_ui.hide()
	_place_player((cabin.points.shed as Vector3) + Vector3(0, 0.05, 0), 0)
	player.flashlight.visible = false
	await get_tree().create_timer(0.5).timeout
	var shots := [
		["out_front", Vector3(-9, 2.2, 31), Vector3(1, 3.6, 9), 62],
		["out_front_close", Vector3(9, 1.7, 17), Vector3(-1, 2.4, 9), 70],
		["out_back", Vector3(6, 2.2, -27), Vector3(-1, 3.0, -9), 65],
		["out_east", Vector3(31, 2.4, 4), Vector3(14, 3.2, -3), 60],
		["out_west", Vector3(-30, 2.4, 2), Vector3(-13, 2.5, -3), 60],
		["out_road", Vector3(0, 1.7, 44), Vector3(0, 2.5, 9), 60],
		["out_north_yard", Vector3(2, 1.7, -36), Vector3(4, 2.0, -9), 65],
		["barn_out", Vector3(14, 2.5, -9), Vector3(29, 3.5, -20), 62],
		["barn_in", Vector3(29, 1.7, -13.2), Vector3(29, 1.8, -27), 75],
		["garage_out", Vector3(-21, 2.2, -13), Vector3(-31, 1.6, -22.5), 60],
		["garage_in", Vector3(-27.2, 1.7, -20.2), Vector3(-35, 1.0, -24.5), 75],
		["guest_out", Vector3(-19, 2.2, 15), Vector3(-30, 1.6, 23), 60],
		["guest_in", Vector3(-27.0, 1.7, 21.2), Vector3(-33, 1.0, 25.5), 75],
		["shed_out", Vector3(20, 2.0, 17), Vector3(27.2, 1.2, 23.8), 60],
		["hall_north", Vector3(0, 1.7, 8.2), Vector3(0, 2.2, -2.5), 80],
		["hall_south", Vector3(0.8, 1.7, -1.4), Vector3(0, 1.6, 9), 80],
		["hall_up", Vector3(-4.2, 1.7, 7.8), Vector3(2.5, 4.6, 0.5), 80],
		["lounge", Vector3(5.7, 1.7, -2.4), Vector3(11.5, 1.0, 5.5), 80],
		["kitchen", Vector3(-5.6, 1.7, -1.6), Vector3(-12.5, 1.0, -6.5), 80],
		["dining", Vector3(-5.6, 1.7, 0.0), Vector3(-11, 0.8, 6.5), 80],
		["supply", Vector3(7.8, 1.7, -3.5), Vector3(12.4, 1.0, -6.5), 80],
		["stairs", Vector3(-4.3, 1.7, -4.2), Vector3(1.5, 1.4, -8.0), 80],
		["gallery", Vector3(-4.3, 5.0, 8.0), Vector3(3.0, 3.2, -1.0), 85],
		["upper_west", Vector3(-5.7, 5.0, -0.2), Vector3(-11.5, 3.9, 6.5), 80],
		["upper_east", Vector3(5.7, 5.0, -2.2), Vector3(11.5, 3.9, 6.5), 80],
		["upper_northwest", Vector3(-5.7, 5.0, -1.8), Vector3(-11.5, 3.9, -7.5), 80],
		["upper_northeast", Vector3(5.7, 5.0, -3.8), Vector3(11.8, 3.9, -8), 80],
		["landing", Vector3(-4.2, 5.0, -3.5), Vector3(2.5, 3.0, -8.0), 80],
		["balcony", Vector3(15.5, 5.0, 1.1), Vector3(14.0, 2.6, -7.0), 75]
	]
	var skip := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tour-from="):
			skip = int(arg.trim_prefix("--tour-from="))
	for index in range(skip, shots.size()):
		var shot: Array = shots[index]
		print("TOUR %d %s" % [index, shot[0]])
		await _capture_from(folder, "map_%s.png" % shot[0], shot[1], shot[2], shot[3])
	# Bird's-eye plan of the yard: no fog, an even light from straight above.
	cabin.environment.fog_enabled = false
	cabin.environment.volumetric_fog_enabled = false
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.6
	sun.rotation_degrees = Vector3(-90, 0, 0)
	add_child(sun)
	var above := Camera3D.new()
	above.projection = Camera3D.PROJECTION_ORTHOGONAL
	above.size = 104
	above.far = 300
	above.cull_mask = 1
	add_child(above)
	above.global_transform = Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0, 120, 4))
	above.current = true
	await _capture(folder, "map_plan.png")
	print("FPS ", Engine.get_frames_per_second(), " draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("MAP_TOUR_COMPLETE")
	get_tree().quit()
