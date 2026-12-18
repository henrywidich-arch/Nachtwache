class_name Sandbox
extends Node
## The test room: the farm without a night. No rounds come by themselves, the whole house
## and the laboratory are open, nothing of it is kept in the profile. From its menu (F1)
## every kind of enemy can be put in front of the survivor, he can be made unkillable and
## given every weapon, and every recorded line of every speaker can be played.
## It is an endless night that never begins (Game.mode stays "endless"), so everything
## that asks whether there is a story or a last round answers as it does there.

## What can be put on the field, in the order of the menu: [kind, name on the button].
const INFECTED := [["mauler", "MAULER"], ["weedzombie", "WEED-ZOMBIE"], ["charger", "CHARGER"], ["burster", "PLATZER"], ["striker", "STRIKER"], ["ripper", "RIPPER"], ["spiker", "STACHLER"], ["spiker2", "STACHLER 2"], ["leech", "LEECH"], ["healer", "MEDIC"], ["stalker", "STALKER"], ["crusher", "CRUSHER"], ["harvester", "MÄHDRESCHER"], ["fire_zombie", "FEUERZOMBIE"], ["bear", "ZOMBIEBÄR"], ["bio_beast", "BIOWAFFE 4 BEINE"], ["bio_brute", "BIOWAFFE 2 BEINE"], ["reisser", "WANDREISSER"], ["boner", "BONER"], ["aberration", "ABERRATION"], ["stitchborn", "STITCHBORN"], ["sporehost", "SPOREHOST"], ["amalgam", "AMALGAM (SÄURE)"], ["riplasher", "RIPLASHER (TARNUNG)"], ["shambler", "SCHLURFER"], ["prowler", "PROWLER"], ["prowler_elite", "PROWLER (GEFRESSEN)"], ["boss", "SUBJEKT NULL (ENDBOSS)"], ["monkey", "AFFE"], ["monkey_thrower", "BRÜLLAFFE"], ["ape", "SILBERRÜCKEN"]]
## The sharks, which only live in water: a click takes the survivor to the test pool
## (SharkPool) and puts them into it. [look, name on the button]
const SHARKS := [["shark1", "HAI (VERSEUCHT)"], ["shark2", "HAI (BLAU)"]]
## The events of the farm (FarmEvents): [event, name on the button].
const EVENTS := [["heli", "HUBSCHRAUBER-ABSTURZ"], ["barn", "SCHEUNENBRAND"], ["bear", "ZOMBIEBÄR KOMMT"], ["horde", "LANGSAME HORDE"], ["bio", "BIOWAFFEN"]]
const SOLDIERS := [["cru_assault", "ASSAULT"], ["cru_shotgunner", "BREACHER"], ["cru_heavy", "HEAVY"], ["cru_marksman", "MARKSMAN"], ["cru_medic", "MEDIC"], ["cru_commander", "COMMANDER"], ["cru_shield", "SHIELD"], ["cru_bastion", "BASTION"], ["cru_elite", "ELITE"], ["cru_fire", "FEUERSCHUTZ"], ["juggernaut", "JUGGERNAUT"]]
const OPERATORS := [["phantom", "PHANTOM"], ["havoc", "HAVOC"], ["ghost", "GHOST"]]
## A whole C.R.U. squad as a late round sends it.
const SQUAD := ["cru_commander", "cru_shield", "cru_assault", "cru_assault", "cru_shotgunner", "cru_heavy", "cru_marksman", "cru_medic", "cru_elite"]
const COUNTS := [1, 3, 5, 10]
## The round whose strength the enemies have (their health grows with the rounds).
const STRENGTHS := [1, 5, 10, 20, 30]
## How ammunition is handed out: not at all, pockets that never empty (the weapon still
## has to be reloaded), or a magazine that never empties.
const AMMO := {"off": "WIE IM EINSATZ", "reserve": "RESERVE ENDLOS", "magazine": "MAGAZIN ENDLOS"}
const SLOW := [1.0, 0.5, 0.25]
## Whose lines can be played, in the order of the menu: [speaker, name on the button].
const SPEAKERS := [["phantom", "PHANTOM"], ["havoc", "HAVOC"], ["ghost", "GHOST"], ["coleman", "COLEMAN"], ["nadja", "NADJA"], ["viper", "VIPER"], ["scorpion", "SCORPION"], ["raven", "RAVEN"], ["simon", "SIMON"], ["cru", "C.R.U. 1"], ["cru2", "C.R.U. 2"], ["cru3", "C.R.U. 3"], ["cru4", "C.R.U. 4"], ["shop", "HÄNDLERIN"]]
## Places to jump to: [name on the button, point of the map (CabinMap.points), a step
## aside so that nobody lands inside a table].
const PLACES := [["HOF", "yard_south"], ["HALLE", "hall"], ["OBERGESCHOSS", "gallery"], ["LABOR", "lab"], ["LANDEPLATZ", "landing"], ["SCHEUNE", "barn"]]
## (v0.96) The test room on the third map (Appenweier, game.start_run), and its places.
const APPENWEIER_VISIT := "appenweier"
const SURVEY_VISIT := "appenweier_terrain"
const SURVEY_LABELS := {"schule":"SCHWARZWALDSCHULE","bahnhof":"BAHNHOF","b3":"B3 NACH OFFENBURG","kreisel":"KREISVERKEHR","sander":"SANDER STRASSE","haus13a":"HAUS 13A","torbau":"TORBAU","wache":"FEUERWEHR","drogerie":"DROGERIE"}
const TOWN_PLACES := [["HOF VOR 13A", "yard_south"], ["HAUS 13A", "hall"], ["SANDER STRASSE", "street"], ["TORBAU", "works"], ["GARTEN", "garden"], ["FEUERWEHR", "fire_station"], ["MARKT", "market"], ["KREISVERKEHR", "roundabout"]]
## How far in front of the survivor enemies are put, and how far apart.
const GAP := 8.0
const APART := 1.7
const SUPPLY := 999999

var game: Node3D
## True while the running match is the test room.
var on := false
var god := true
var ammo := "reserve"
## Enemies stand where they are and do nothing: for a look at them.
var frozen := false
var count := 1
var strength := 5
var daylight := true
var slow := 1.0
## For looking at a place: `flat` - no shadows and an even light everywhere, no fog;
## `bare` - the HUD and the weapon out of the picture while the menu is closed (F1 brings
## both back with the menu).
var flat := false
## Whether that even light is in force right now (the maps leave their moods alone then).
static var holding_flat := false
var bare := false
var holding_bare := false
var look_left := 0.0
## Whether the lamps and skies were last set for the flat light (and wait to be put back).
var lamps_held := false
## Coleman's lines as they sound once Nadja is out of her room.
var hijack := false
## What the menu shows: its tab, and whose lines.
var tab := "enemies"
var speaker := "phantom"
## The line being played, for the menu: "" when nothing is.
var now_playing := ""
var voice_left := 0.0
## Lines waiting to be played one after the other: [speaker, cue, index].
var queue: Array = []
## The piece of mission two's random part the survivor is visiting (HiveLayout: an area,
## a transition, an arrival, the lock at the end), "" in the test room on the farm. The
## test room is then the map of the second mission built with every piece there is
## (HiveLayout.showcase), every door open, nobody else there.
var visit_id := ""
## The test pool of the sharks, built the first time it is asked for.
var pool: SharkPool

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

# ---------------------------------------------------------------- begin and end

## Called when a match starts as the test room: everything a first look needs.
func begin() -> void:
	flying = false
	on = true
	god = true
	ammo = "reserve"
	frozen = false
	count = 1
	strength = 5
	hijack = false
	queue.clear()
	now_playing = ""
	voice_left = 0.0
	game.wave = strength
	game.credits = SUPPLY
	game.preparation_left = 99999.0
	game.skills.level = Skills.LEVELS
	jump("street" if visit_id == APPENWEIER_VISIT else "yard_south")
	set_daylight(true)
	set_slow(1.0)
	if visit_id != "":
		_place_visit()

## Called when the test room is left: the night comes back as it was.
func end() -> void:
	flying = false
	if game.kit.trial != "":
		WeaponView.wear(game.profile.outfit(game.profile.skin))
	game.kit.trial = ""
	if not on:
		return
	on = false
	queue.clear()
	voice_left = 0.0
	now_playing = ""
	game.skills.measure(game.profile.totals)
	if is_instance_valid(pool):
		pool.queue_free()
	pool = null
	# (The model comparison holds 2.7 million triangles and large textures: not in a night.)
	if is_instance_valid(showroom):
		showroom.queue_free()
	showroom = null
	set_daylight(false)
	set_slow(1.0)
	Radio.hijacked = false
	# (Skins tried on here are taken off again.)
	game.rewards.trial.clear()

func _process(delta: float) -> void:
	_keep_look(delta)
	if not on or not game.is_playing() or get_tree().paused:
		return
	if convoy != null:
		if not is_instance_valid(convoy.truck) or not is_instance_valid(convoy.hall):
			drop_convoy()
		else:
			convoy.update(delta)
			convoy.display(delta)
	# (v0.95, Henry: in the test room the sliding doors and locks did not open.) The director
	# tells them who is about in a night; here nobody does, so the test room does it.
	var hive_map := game.cabin as HiveMap
	if hive_map != null and not game.hive.on:
		feel_left -= delta
		if feel_left <= 0.0:
			feel_left = 0.12
			var actors := PackedVector3Array()
			for body in game.survivors:
				if is_instance_valid(body):
					actors.append((body as Node3D).global_position)
			for node in game.enemies.get_children():
				actors.append((node as Node3D).global_position)
			hive_map.feel(actors)
	if puzzle != null:
		if not is_instance_valid(puzzle):
			puzzle = null
		elif not puzzle.solved:
			puzzle.update(delta)
			if puzzle.solved:
				puzzle.finish()
				var map := game.cabin as HiveMap
				if map != null and map.points.has("%s_out" % puzzle.piece.id):
					map.set_port("%s_out" % puzzle.piece.id, true)
				game.sounds.play_sound("clear")
				game.hud.announce("RÄTSEL GELÖST", "So geht in einer Nacht die Tür auf. F1: Menü – auf der Seite WELT zu den anderen Räumen.", 5)
	# One line after the other.
	voice_left -= delta
	if voice_left <= 0.0:
		if queue.is_empty():
			if now_playing != "":
				now_playing = ""
				game.hud.test_line()
		else:
			var next: Array = queue.pop_front()
			say(str(next[0]), str(next[1]), int(next[2]), true)

func _physics_process(delta: float) -> void:
	if not on or not game.is_playing() or get_tree().paused:
		return
	var player: Survivor = game.player
	if visit_id == SURVEY_VISIT and game.cabin.has_method("focus_on"):
		game.cabin.focus_on(player.global_position)
	# No round comes by itself, and the shop never runs out of what he may spend.
	if game.phase == "preparing":
		game.preparation_left = 99999.0
	game.credits = SUPPLY
	if ammo != "off":
		for id in player.inventory:
			player.inventory[id].reserve = player.reserve_cap(id)
		if ammo == "magazine":
			player.inventory[player.current_weapon].ammo = player.magazine_of(player.current_weapon)
		for item in ["grenade", "flashbang", "molotov", "claymore", "heal"]:
			player.items[item] = int(player.pocket(item))
	# Whoever is frozen stands and breathes; nothing else of him runs.
	for node in get_tree().get_nodes_in_group("infected"):
		var enemy := node as Infected
		if enemy.dead:
			if enemy.has_meta("comparison_tag"):
				enemy.get_meta("comparison_tag").hide()
				enemy.remove_meta("comparison_tag")
			continue
		if enemy.is_physics_processing() == frozen:
			enemy.set_physics_process(not frozen)
		if frozen:
			enemy.velocity = Vector3.ZERO
			enemy.model.animate(delta, 0.0)

# ---------------------------------------------------------------- enemies

## Free places in front of the survivor, side by side: where he looks, on his storey.
func spots(number: int, paired := false) -> Array:
	var player: Survivor = game.player
	var cabin: CabinMap = game.cabin
	var ahead := Vector3(-sin(player.rotation.y), 0, -cos(player.rotation.y))
	var across := Vector3(ahead.z, 0, -ahead.x)
	var level := cabin.level_of(player.global_position)
	var grid: AStarGrid2D = cabin.navigation[level]
	var height: float = game.floor_height(level)
	var found: Array = []
	var standing: Array = get_tree().get_nodes_in_group("infected")
	# Rows of up to five, each row a little further away; a place inside a wall is left out
	# and the one beside it is tried, nearer and nearer until there is room.
	var reach := GAP
	while found.size() < number and reach > 1.5:
		for row in range(4):
			var before := found.size()
			for column in range(2 if paired else 5):
				if found.size() >= number:
					break
				var side := (column + 1) / 2 * (1 if column % 2 == 1 else -1)
				var offset := (column - 0.5) * 2.1 if paired else side * APART
				var place := player.global_position + ahead * (reach + row * APART) + across * offset
				var cell := Vector2i(roundi(place.x / CabinMap.CELL), roundi(place.z / CabinMap.CELL))
				if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
					continue
				var spot := Vector3(cell.x * CabinMap.CELL, height, cell.y * CabinMap.CELL)
				if cabin.has_method("terrain_height"):
					spot.y = cabin.terrain_height(spot)
				# Not behind a wall either: he wants to see what he asked for.
				var query := PhysicsRayQueryParameters3D.create(player.global_position + Vector3(0, 1.2, 0), spot + Vector3(0, 1.2, 0), 1)
				if not game.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
					continue
				var taken := false
				for other in found:
					if (other as Vector3).distance_to(spot) < APART * 0.8:
						taken = true
				# Nor where somebody stands already.
				for node in standing:
					if (node as Node3D).global_position.distance_to(spot) < APART * 0.8:
						taken = true
				if not taken:
					found.append(spot)
			if paired and found.size() - before == 1:
				found.pop_back()
		reach -= 2.5
	return found

## Puts `count` enemies of a kind in front of the survivor ("squad": a whole C.R.U. squad,
## whatever the count). Returns those that found a place.
func spawn(kind: String) -> Array:
	if kind.begins_with("shark"):
		return spawn_sharks(kind)
	var kinds: Array = []
	if kind == "boner_pair":
		kinds = ["boner", "boner_b"]
	elif kind == "squad":
		kinds = SQUAD.duplicate()
	else:
		for i in range(count):
			kinds.append(kind)
	# The Stalker is one of a kind.
	if kind in ["stalker","reisser"]:
		kinds = [kind]
	var places := spots(kinds.size(), kind == "boner_pair")
	if kind == "reisser":
		places.clear()
		places.append(game.player.global_position)
	if kind == "boner_pair":
		if places.size() < 2:
			game.hud.announce("ZU WENIG PLATZ", "Schau für den Vergleich auf eine freie Fläche.", 2.5)
			return []
		var right: Vector3 = game.player.global_basis.x
		if right.dot(places[1] - places[0]) < 0:
			places.reverse()
	var made: Array = []
	game.wave = strength
	for i in range(mini(kinds.size(), places.size())):
		var variant: bool = kinds[i] == "boner_b"
		var enemy: Infected = _one("boner" if variant else str(kinds[i]), places[i])
		if enemy != null:
			if variant:
				(enemy.model as MutantVisual).comparison = preload("res://scripts/boner_motion.gd").new()
			if kind == "boner_pair":
				var tag := Label3D.new()
				tag.text = "B   NEU" if variant else "A   ORIGINAL"
				tag.modulate = Color("ffcd52") if variant else Color.WHITE
				tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				tag.position.y = 2.35
				tag.font_size = 34
				tag.outline_size = 10
				enemy.add_child(tag)
				enemy.set_meta("comparison_tag", tag)
			made.append(enemy)
	if kind == "reisser":
		if made.is_empty():
			game.hud.announce("WANDREISSER", "Setze die Gegner auf Hof 19 zurück, um den Angriff erneut zu starten.", 3.0)
		else:
			var side := "Westseite" if game.player.position.x < 0 else "Ostseite"
			game.hud.announce("WANDREISSER", side + " des Bauernhauses", 2.5)
	elif made.is_empty():
		game.hud.announce("KEIN PLATZ", "Vor dir ist kein freier Boden. Dreh dich ins Freie.", 2.5)
	return made

func _one(kind: String, at: Vector3) -> Infected:
	var player: Survivor = game.player
	var enemy: Infected
	if kind == "stalker":
		# There is only ever one, and a dead one stays dead for a night: not here.
		var mission: MissionDirector = game.mission
		if is_instance_valid(mission.stalker):
			mission.stalker._retire()
			mission.stalker.queue_free()
		mission.stalker_dead = false
		mission.stalker_health = -1.0
		enemy = game.spawn_stalker(at, "hunt", player)
		mission.stalker = enemy
	elif kind == "weedzombie":
		# (v0.82) A Mauler in the Weed zombie's body: it bursts into its cloud when it falls.
		enemy = game.spawn_enemy("mauler", "weedzombie")
		enemy.position = at + Vector3(0, 0.08, 0)
	elif kind in ["spiker", "spiker2"]:
		# Each button brings its own look of the Spiker.
		enemy = game.spawn_enemy("spiker", kind)
		enemy.position = at + Vector3(0, 0.08, 0)
	elif kind == "reisser":
		if not game.farm_events.on_farm():
			return null
		for other in game.get_tree().get_nodes_in_group("infected"):
			if other.kind == "reisser" and not other.dead:
				return null
		var siege = game.farm_events.siege
		var index := 2 if player.position.x >= 0 else (0 if player.position.z < 0 else 1)
		if not siege.broken.is_empty():
			return null
		var bay: Dictionary = game.cabin.upper_bays[index]
		at = siege.origin(game, bay, false)
		if at == Vector3.INF:
			return null
		enemy = game.spawn_enemy(kind, "", at)
		enemy.set("side_index", index)
	elif kind == "harvester":
		# Only one at a time, and with a run-up: some way off, where there is room for it.
		for node in get_tree().get_nodes_in_group("infected"):
			if node is Harvester and not (node as Harvester).dead:
				return null
		var land := FarmWreckage.of(game)
		if land == null:
			return null
		enemy = game.spawn_enemy(kind)
		var spot := land.open_near(player.global_position - player.global_basis.z * 24.0, 14)
		if spot != Vector3.INF and spot.distance_to(player.global_position) > 12.0:
			enemy.position = spot
		at = enemy.position
		(enemy as Harvester).yaw = atan2(at.x - player.global_position.x, at.z - player.global_position.z)
	elif kind == "prowler_elite":
		# The Prowler as it looks once it has fed (HiveProwler.ELITE_FROM).
		enemy = game.spawn_enemy("prowler", "prowler_elite")
		enemy.position = at + Vector3(0, 0.08, 0)
	else:
		enemy = game.spawn_enemy(kind)
		enemy.position = at + Vector3(0, 0.08, 0)
	# (The Spiker here shows its poses every time it gets close: to look at them.)
	if kind in ["spiker", "spiker2"]:
		enemy.menace_always = true
	# He looks at whoever called him.
	var to := player.global_position - at
	enemy.model.rotation.y = atan2(-to.x, -to.z)
	if frozen:
		enemy.set_physics_process(false)
	return enemy

# ---------------------------------------------------------------- the sharks

## The test pool, built once and kept while the test room runs.
func shark_pool() -> SharkPool:
	if not is_instance_valid(pool):
		pool = SharkPool.new()
		game.add_child(pool)
	return pool

## Takes the survivor to the pool's deck, looking out over the water.
func to_pool() -> void:
	var where := shark_pool()
	var player: Survivor = game.player
	player.global_position = where.arrival
	player.velocity = Vector3.ZERO
	player.rotation.y = PI
	player.camera.rotation.x = -0.25

## Puts `count` sharks of a look into the pool (the survivor is taken there if he is not).
func spawn_sharks(look: String) -> Array:
	var where := shark_pool()
	if game.player.global_position.distance_to(where.arrival) > 40.0:
		to_pool()
	var made: Array = []
	game.wave = strength
	for i in range(clampi(count, 1, 3)):
		var shark := Shark.spawn_in(game, where.water, Vector3.INF, look)
		if shark != null:
			made.append(shark)
			if frozen:
				shark.set_physics_process(false)
	return made

## Takes every enemy off the field, without a kill being counted.
func clear() -> void:
	for node in game.enemies.get_children():
		var enemy := node as Infected
		if enemy != null and not enemy.dead:
			enemy._retire()
		node.queue_free()
	for node in game.ordnance.get_children():
		node.queue_free()
	game.alive_count = 0
	game.farm_events.clear()
	game.spawn_queue.clear()
	game.boss = null
	game.operators.clear()
	game.gas.clear()
	game.fire.clear()
	# A real round that was running is over with that.
	if game.phase == "wave":
		game.complete_wave()

## The Crusher's states, for a look at them: every Crusher in the room shuts its shell
## ("shell") or opens it, raises its forearm before its face ("guard") or drops it. In a
## frozen room it stays as it is; otherwise its clock goes on from there.
func crusher_state(what: String, on: bool) -> void:
	for node in get_tree().get_nodes_in_group("infected"):
		var enemy := node as Infected
		if enemy.kind != "crusher" or enemy.dead:
			continue
		if what == "shell":
			enemy.set_shell("on" if on else "")
		else:
			enemy.set_guard(on)

## True if a Crusher in the room is in that state.
func crusher_shows(what: String) -> bool:
	for node in get_tree().get_nodes_in_group("infected"):
		var enemy := node as Infected
		if enemy.kind == "crusher" and not enemy.dead and (enemy.shell == "on" if what == "shell" else enemy.guard):
			return true
	return false

func alive() -> int:
	var number := 0
	for node in get_tree().get_nodes_in_group("infected"):
		if not (node as Infected).dead:
			number += 1
	return number

# ---------------------------------------------------------------- the survivor

## Everything the shop sells besides weapons, at its best.
func kit() -> void:
	var player: Survivor = game.player
	for item in ["grenade", "flashbang", "molotov", "claymore", "revive", "heal"]:
		player.items[item] = int(player.pocket(item))
	player.items["medpack"] = Rewards.MEDPACKS
	player.armor = 100.0
	player.plate_level = Survivor.PLATE_SHARES.size() - 1
	player.mask_level = Survivor.MASK_SECONDS.size() - 1
	player.filter_left = player.filter_capacity()
	player.extra_slots = (Survivor.GOODS.sling.prices as Array).size()
	player.health = 100.0
	game.hud.loadout()

## Every weapon there is, each with full pockets. The number keys go through them by kind.
func arsenal() -> void:
	var player: Survivor = game.player
	for id in Survivor.WEAPONS:
		# (The table also names the two kinds, which are no weapons.)
		if not player.weapon_models.has(id) or player.inventory.has(id):
			continue
		player.inventory[id] = player.new_record(id)
	game.hud.loadout()

## (v1.00) Somebody else's kit, to be tried without buying him.
func try_who(id: String) -> void:
	if not on or not SurvivorKit.WHO.has(id):
		return
	var worn: Array = game.kit.gear.duplicate()
	game.player.movement.dash_left = 0.0
	game.kit.trial = id
	game.kit.begin(worn)
	WeaponView.wear(game.profile.outfit(id))

## A cloud of one of the gases where he looks.
func puff(kind: String) -> void:
	var at: Vector3 = spots(1)[0]
	if game.hive.on or game.cabin != game.farm:
		game.gas.leak([at], kind)
		return
	var patch: Dictionary = game.gas._add(at, 60.0, 0.6, 5.0, true, kind)
	patch["thrown"] = false
	game.gas._explain(kind)

func try_mask(level: int) -> void:
	var player: Survivor = game.player
	player.mask_level = clampi(level, 0, 4)
	player.filter_left = player.filter_capacity()
	game.kit.gain = ""
	game.kit.gain_left = 0.0

func lay(kind: String) -> void:
	game.drop_pickup(spots(1)[0], kind)

func heal() -> void:
	game.player.health = 100.0

## The two of the squad come along, or go.
func set_squad(with: bool) -> void:
	if with == (not game.team.is_empty()):
		return
	if with:
		game._spawn_team()
	else:
		for mate in game.team:
			game.survivors.erase(mate)
			mate.queue_free()
		game.team.clear()

## (v1.00) One companion is fetched to the survivor's side, with the first of the chosen
## squad beside him. The choice of the menu stays as it is.
func fetch(look: String) -> void:
	var chosen: Array = game.profile.squad.duplicate()
	set_squad(false)
	game.profile.squad = [look, str(chosen[0]) if str(chosen[0]) != look else str(chosen[1])]
	set_squad(true)
	game.profile.squad = chosen

# ---------------------------------------------------------------- the world

## Into a piece of the random part of mission two (see visit_id): the test room starts
## again on that map, and the survivor stands where one comes into the piece.
func visit(def: String) -> void:
	visit_id = def
	# The simulation hall is no piece of the showcase: the classic night with the hall.
	# The reactor hall of the end lies on every night's map: the classic one will do.
	if def == BOSS_VISIT:
		game.visit_night = HiveLayout.classic()
		game.start_run(true)
		return
	drop_convoy()
	if def.begins_with(PUZZLE_VISIT):
		# (v0.95) A room of the showcase with its riddle running (see _place_visit).
		game.visit_night = {}
	elif def == JUNGLE_VISIT or def == JUNGLE_PORTAL:
		# The secret jungle: the classic night with it and its portal.
		game.visit_night = HiveLayout.with_jungle(HiveLayout.classic(), true)
	elif def == TOKYO_VISIT or def == TOKYO_IZAKAYA or def.begins_with(TOKYO_HOUSE) or def == TOKYO_CONVOY:
		game.visit_night = HiveLayout.with_tokyo(HiveLayout.classic(), true)
		# (v0.91) The hall's job: the rocket launcher only for its own visit.
		game.visit_night["tokyo_job"] = TokyoTasks.CONVOY if def == TOKYO_CONVOY else TokyoTasks.STABLE
	elif def.begins_with(WALK_VISIT):
		# (v0.94) A night whose chain of areas is walked into through that gate (the first seed
		# that has it): the squad stands before the gate, in the old room.
		var gate := def.trim_prefix(WALK_VISIT)
		var found := false
		for seed_value in range(1, 400):
			var night := HiveLayout.plan(seed_value)
			for chain: Dictionary in night.get("chains", []):
				if str(chain.out) == gate:
					game.visit_night = night
					found = true
			if found:
				break
	elif def.begins_with(ROUTE_VISIT):
		# (v0.95) A night whose way after the ride is that one (the first seed that has it).
		var want := def.trim_prefix(ROUTE_VISIT)
		for seed_value in range(1, 400):
			var night := HiveLayout.plan(seed_value)
			var hub := bool(night.get("hub", false))
			var skip := HiveLayout.skips(night)
			var crash := bool(night.get("crash", false))
			if (want == "hub" and hub and not skip) or (want == "skip" and crash and skip) or (want == "hubskip" and hub and skip):
				game.visit_night = night
				break
	elif def.begins_with(OLD_VISIT):
		# (v0.94) A fork of the old route: the classic night with it (HiveLayout.old_visit).
		var pick := def.trim_prefix(OLD_VISIT).split("=")
		game.visit_night = HiveLayout.old_visit(pick[0], pick[1] if pick.size() > 1 else "")
	else:
		# (A piece of the showcase: whatever night an earlier visit asked for is not this one.)
		game.visit_night = {}
	game.start_run(true)

## (v0.94) The forks of the old route of mission two (HiveLayout.old_route), as visits
## "altweg:<fork>=<value>": the label of its button, where one stands and which way one
## looks, and what the test room says there.
const OLD_VISIT := "altweg:"
## (v0.95) The ways after the train ride (HiveLayout.route_dice), as visits "weg:<which>":
## the label of the button, the piece one stands in, and what the test room says there.
const ROUTE_VISIT := "weg:"
const ROUTES := [
	["hub", "ZUG KOMMT IM TRANSIT-HUB AN", "transithub", "In dieser Nacht fährt der Zug nicht ins Terminal, sondern in den Transit-Hub, den zweiten Bahnhof. Am Sicherheitsposten neben den Drehkreuzen geht das Tor zum Sektor auf."],
	["skip", "ABSTURZ · EMPFANGSHALLE · VERWALTUNG", "empfang", "Nach dem Absturz endet der erste Abschnitt in der Empfangshalle, und ein Lastenaufzug fährt direkt in die Verwaltung: das Terminal wird übersprungen."],
	["hubskip", "TRANSIT-HUB · EMPFANGSHALLE · VERWALTUNG", "empfang", "Der Zug kommt im Transit-Hub an, und der erste Abschnitt endet in der Empfangshalle: von dort geht es mit dem Aufzug direkt in die Verwaltung, ohne Terminal."]
]

static func route(def: String) -> Array:
	for entry: Array in ROUTES:
		if def == ROUTE_VISIT + str(entry[0]):
			return entry
	return []

## (v0.94) The gates of the old map that lead straight into a chain of areas, as visits
## "durchgang:<id>" (HiveLayout.DOORS): their buttons' labels.
const WALK_VISIT := "durchgang:"
const WALK_LABELS := {"terminal_w": "TERMINAL  ·  WESTTOR", "ring_w": "VERWALTUNG  ·  WESTFLÜGEL", "store_w": "KANTINE  ·  LAGERGANG", "maint_e": "TECHNIK  ·  OSTSTOLLEN"}
const OLD_FORKS := [
	["bahnhof", "nord", "BAHNHOF  ·  GÜTERBAHNHOF NORD", Vector3(0.0, -9.6, -38.0), 0.0, "In dieser Nacht führt die Treppe unter der Villa in den Güterbahnhof: eine Schalterhalle mit drei Bögen zum schmalen Bahnsteig, das Stellwerk am Westende, Nadjas Schleuse am Ostende, Werkstatt und Depot links und rechts der Halle."],
	["bahnhof", "werk", "BAHNHOF  ·  WERKBAHNHOF", Vector3(0.0, -9.6, -38.0), 0.0, "In dieser Nacht führt die Treppe unter der Villa in den Werkbahnhof: eine Wartungshalle mit abgestellten Güterwagen, das Stellwerk und Nadjas Schleuse an der Südwand, das Depot am Westende, die Werkstatt am Ostende."],
	["villa", "west", "VILLA  ·  UMWEG WESTFLÜGEL", Vector3(0.0, 0.0, 17.0), 0.0, "Die Tür von der Halle zum Speisesaal ist verbarrikadiert. Hinein geht es über Salon und Bibliothek."],
	["villa", "east", "VILLA  ·  UMWEG OSTFLÜGEL", Vector3(0.0, 0.0, 17.0), 0.0, "Die Tür von der Halle zum Speisesaal ist verbarrikadiert. Hinein geht es über die Gemäldegalerie und die Küche."],
	["entry", "west", "TERMINAL  ·  VERSORGUNGSGANG WEST", Vector3(-30.0, -9.6, -339.0), PI / 2, "Das große Tor zur Kontrolle klemmt. Der Weg in die Verwaltung führt durch die Luke links und den langen Versorgungsgang nach Norden ins Großraumbüro."],
	["exit", "west", "KANTINE  ·  UMWEG ÜBER LAGER", Vector3(-19.0, -9.6, -418.0), PI / 2, "Nach der Abriegelung klemmt das Nordtor. Weiter geht es durchs Lager, den Versorgungsgang und die Krankenstation in den Zentralraum."],
	["exit", "east", "KANTINE  ·  KÜCHE ZUR TECHNIK", Vector3(19.0, -9.6, -411.0), -PI / 2, "Nach der Abriegelung klemmt das Nordtor. Der Technikgang hinter der Küche führt direkt in die Technik – der kurze Weg."],
	["power", "pump", "NOTSTROM  ·  PUMPENRAUM", Vector3(50.0, -9.6, -474.0), 0.0, "Der Schalter für den Notstrom der Schleuse steht diesmal im Pumpenraum; die Tafel im Generatorraum ist tot."],
	["power", "west", "NOTSTROM  ·  VERTEILER WEST", Vector3(-35.0, -9.6, -466.0), 2.48, "Der Notstrom wird diesmal im Verteiler hinter der Krankenstation eingeschaltet – quer durch den Zentralraum nach Westen."],
	["lock", "west", "SCHLEUSE  ·  WEST INS LABOR A", Vector3(0.0, -9.6, -478.0), 0.0, "Die mittlere Schleuse in die Forschung klemmt. Die Schleuse links daneben führt direkt ins Labor A."],
	["lock", "east", "SCHLEUSE  ·  OST INS LABOR C", Vector3(0.0, -9.6, -478.0), 0.0, "Die mittlere Schleuse in die Forschung klemmt. Die Schleuse rechts daneben führt direkt ins Labor C."],
	["labs", "west", "LABORGANG  ·  UMWEG WEST", Vector3(0.0, -9.6, -522.0), 0.0, "Der Laborgang ist verschüttet. Der Umweg führt durch Labor B und die Quarantäne zurück in den Gang."],
	["labs", "east", "LABORGANG  ·  KÜHLGANG OST", Vector3(0.0, -9.6, -522.0), 0.0, "Der Laborgang ist verschüttet. Der Umweg führt durchs Kryolager und den langen Kühlgang an die Ostseite der Kreuzung."]
]

static func old_fork(def: String) -> Array:
	for fork: Array in OLD_FORKS:
		if def == "%s%s=%s" % [OLD_VISIT, fork[0], fork[1]]:
			return fork
	return []

## The secret jungle of mission two (JungleLevel): at its stone gate, where the portal
## brings one; and the portal itself, in the room of the facility it stands in this night.
const JUNGLE_VISIT := "dschungel"
const JUNGLE_PORTAL := "dschungel_portal"

## The simulation hall of mission two, as a place of the test room's visits (TokyoHall).
const TOKYO_VISIT := "tokyo"
## The same hall, but standing before the TOKYO RAMEN IZAKAYA (TokyoHall._tk_izakaya),
## looking at its front: for looking at new buildings quickly.
const TOKYO_IZAKAYA := "tokyo_izakaya"
## Before one of the landmark houses of the hall (TokyoLandmarks.HOUSES): "tokyo:<id>".
const TOKYO_HOUSE := "tokyo:"
## The reactor hall with the end boss of mission two (BossArena, BossFight): at its gate.
const BOSS_VISIT := "boss"
## (v0.91) The hall in the rocket launcher's night (TokyoConvoy): beside the launcher, the
## whole job to play through - escort, firing place, rocket, the door blown open.
const TOKYO_CONVOY := "tokyo_konvoi"
## That job while it runs in the test room (no director there: see _process).
var convoy: TokyoConvoy

func drop_convoy() -> void:
	if convoy != null:
		convoy.clear()
	convoy = null
	if puzzle != null and is_instance_valid(puzzle):
		puzzle.clear()
	puzzle = null

## (v0.95) A room with its riddle (AreaPuzzle), as visit "raetsel:<area>".
const PUZZLE_VISIT := "raetsel:"
const PUZZLE_LABELS := {"gartenlabor": "GARTENLABOR  ·  FLAMMENWERFER", "reaktorschacht": "REAKTORSCHACHT  ·  BRENNSTÄBE", "sezierlabor": "SEZIERLABOR  ·  FORSCHER", "lagerhalle": "LAGERHALLE  ·  KRAN", "kaskade": "KASKADE  ·  FREMDE EINHEIT", "haifischlabor": "HAIBECKEN  ·  SCHLÜSSEL"}
## The riddle that runs in the test room.
var puzzle: AreaPuzzle
## Seconds until the sliding doors are told again who is about (see _process).
var feel_left := 0.0

## [E] for the launcher of the test room's visit. True if it was for it.
func use_convoy() -> bool:
	if _riddle_on() and puzzle.use_near(game.player):
		return true
	if convoy == null:
		return false
	var near := convoy.near_use(game.player.global_position)
	return not near.is_empty() and convoy.use(game.player, str(near.key))

func _riddle_on() -> bool:
	return puzzle != null and is_instance_valid(puzzle) and not puzzle.solved

func convoy_prompt() -> String:
	if _riddle_on() and puzzle.prompt() != "":
		return puzzle.prompt()
	return "" if convoy == null else str(convoy.near_use(game.player.global_position).get("text", ""))

func convoy_lines() -> Array[String]:
	if _riddle_on():
		return puzzle.lines()
	return [] as Array[String] if convoy == null else convoy.summary()

func convoy_marks() -> Array:
	if _riddle_on():
		return puzzle.markers()
	return [] if convoy == null else convoy.markers()

## Back to the test room on the farm.
func leave_visit() -> void:
	drop_convoy()
	visit_id = ""
	game.start_run(true)

## Where a piece of the showcase is entered, and which way one looks there.
func visit_spot(def: String) -> Array:
	var map := game.cabin as HiveMap
	if map == null:
		return []
	if def == TOKYO_VISIT and is_instance_valid(map.tokyo):
		return [map.points.tokyo_start, 0.0]
	if def == TOKYO_CONVOY and is_instance_valid(map.tokyo):
		# (Behind and beside the launcher, looking at it.)
		return [map.tokyo.origin + Vector3(61.0, 0.05, 31.0), atan2(-5.0, 7.0)]
	if def.begins_with(WALK_VISIT) and map.points.has("walk_" + def.trim_prefix(WALK_VISIT)):
		var gate: Dictionary = HiveLayout.DOORS.get(def.trim_prefix(WALK_VISIT), {})
		var out: Vector2 = HiveCore.OUT[int(gate.get("toward", HiveCore.WEST))]
		var at: Vector3 = map.points["walk_" + def.trim_prefix(WALK_VISIT)] - Vector3(out.x, 0, out.y) * 4.0
		return [at, atan2(-out.x, -out.y)]
	if def.begins_with(OLD_VISIT) and not old_fork(def).is_empty():
		return [old_fork(def)[3], float(old_fork(def)[4])]
	if def.begins_with(ROUTE_VISIT) and not route(def).is_empty():
		return visit_spot(str(route(def)[2]))
	if def.begins_with(PUZZLE_VISIT):
		return visit_spot(def.trim_prefix(PUZZLE_VISIT))
	if def == BOSS_VISIT and map.points.has("boss_vorraum"):
		return [map.points.boss_vorraum, 0.0]
	if def == JUNGLE_VISIT and map.points.has("jungle_arrive"):
		return [map.points.jungle_arrive, 0.0]
	if def == JUNGLE_PORTAL and map.jungle != null and map.jungle.portal != null:
		# A few steps before it, looking at it.
		return [map.jungle.portal.global_position - map.jungle.portal.global_basis.z * 4.5, map.jungle.portal.global_rotation.y + PI]
	if def.begins_with(TOKYO_HOUSE) and is_instance_valid(map.tokyo) and map.tokyo.landmarks != null:
		var house := def.trim_prefix(TOKYO_HOUSE)
		if map.points.has("tokyo_lm_" + house) and map.tokyo.landmarks.views.has(house):
			return [map.points["tokyo_lm_" + house], float(map.tokyo.landmarks.views[house][1])]
	if def == TOKYO_IZAKAYA and is_instance_valid(map.tokyo) and map.points.has("tokyo_izakaya"):
		# (Looking south, at its front.)
		return [map.points.tokyo_izakaya, PI]
	# (v0.91) Beside the TOKYO NEXT BUS, on its door side, the cars further down (VehicleKit).
	if def == TOKYO_CARS and is_instance_valid(map.tokyo):
		return [map.tokyo.origin + Vector3(-9.0, 0.05, 38.5), atan2(-4.5, -6.5)]
	for piece: Dictionary in map.night.get("pieces", []):
		if str(piece.def) != def:
			continue
		var id := str(piece.id)
		var at: Vector3 = map.points.get("%s_entry" % id, map.points.get("%s_in" % id, Vector3.INF))
		if at == Vector3.INF:
			continue
		var ahead: Vector3 = map.points.get("%s_middle" % id, map.points.get("%s_leave" % id, map.points.get("%s_out" % id, map.points.get("%s_mid" % id, at + Vector3(0, 0, -5)))))
		return [at, atan2(-(ahead.x - at.x), -(ahead.z - at.z))]
	return []

func _place_visit() -> void:
	if visit_id == SURVEY_VISIT:
		jump("schule")
		game.hud.announce("APPENWEIER  ·  GELÄNDE","F1 → Welt zum Ortswechsel und für die Grundrisse. F3 öffnet den Planer.",7)
		return
	if visit_id == APPENWEIER_VISIT:
		game.hud.announce("TESTRAUM  ·  APPENWEIER", "Die dritte Karte, ohne Runde. F3: Planer – Punkte mit Text und Pfeile setzen, alles wird gespeichert. F1: Menü – auf der Seite WELT zu den Orten der Karte und zurück zum Hof.", 9)
		return
	var map := game.cabin as HiveMap
	if map == null:
		return
	for id in map.areas:
		map.unlock(str(id), true)
	for door in map.doors:
		# (A gate that is wedged this night stays so: v0.94, HiveLayout.old_route.)
		if str(door.kind) == "script" and not str(door.name).ends_with("_wedged"):
			map.set_door(str(door.name), true, true)
	for name in map.areal_signs:
		map.set_port(str(name), true, true)
	var spot := visit_spot(visit_id)
	if spot.is_empty():
		return
	# (The sharks of a piece with deep water swim in it, as in a night.)
	for piece: Dictionary in map.night.get("pieces", []):
		if str(piece.def) == visit_id and int(piece.get("chain", 0)) == 0:
			game.hive.run.release_sharks(piece)
	var player: Survivor = game.player
	player.global_position = (spot[0] as Vector3) + Vector3(0, 0.08, 0)
	player.velocity = Vector3.ZERO
	player.rotation.y = float(spot[1])
	player.camera.rotation.x = 0.0
	if visit_id == BOSS_VISIT:
		game.hive.boss.game = game
		game.hive.boss.start_test()
		return
	if visit_id == JUNGLE_VISIT:
		map.jungle.told_way = true
		game.hud.announce("TESTRAUM  ·  DSCHUNGEL", "Das geheime Level. Gleich kommen die Affen in drei Wellen; danach öffnet sich der Schrein oben im Tempel. Das Steintor hinter dir führt zum Portal in der Anlage.", 8)
		return
	if visit_id == JUNGLE_PORTAL:
		game.hud.announce("TESTRAUM  ·  DSCHUNGEL-PORTAL", "So steht es in einer Nacht irgendwo in der Anlage (in drei von zehn Nächten). Hineingehen bringt dich in den Dschungel.", 8)
		return
	if visit_id == TOKYO_CONVOY and is_instance_valid(map.tokyo) and is_finite(map.tokyo.breach_z):
		drop_convoy()
		convoy = TokyoConvoy.new(game, map.tokyo, map, null)
		convoy.setup()
		convoy.told = true
		game.hud.announce("TESTRAUM  ·  RAKETENWERFER", "Tokio-Halle, Auftrag Raketenwerfer: [E] am Fahrzeug schickt ihn los. Begleite ihn zur Stahltür an der Westwand, halte die Feuerstellung – dann fliegt die Rakete.", 8)
		return
	if visit_id.begins_with(WALK_VISIT):
		game.hud.announce("TESTRAUM  ·  " + str(WALK_LABELS.get(visit_id.trim_prefix(WALK_VISIT), "DURCHGANG")), "Durch dieses Tor und den kurzen Gang dahinter geht es in dieser Nacht direkt ins nächste Areal, ohne Aufzug.", 8)
		return
	if visit_id.begins_with(PUZZLE_VISIT):
		# (v0.95) The room's riddle runs as in a night; its way out is shut until it is solved.
		var area := visit_id.trim_prefix(PUZZLE_VISIT)
		for piece: Dictionary in map.night.get("pieces", []):
			if str(piece.def) == area and int(piece.get("chain", 0)) == 0:
				if map.points.has("%s_out" % piece.id):
					map.set_port("%s_out" % piece.id, false, true)
				puzzle = AreaPuzzle.make(game, map, piece)
				if puzzle != null:
					puzzle.testing = true
					game.hud.announce("TESTRAUM  ·  " + str(PUZZLE_LABELS.get(area, area.to_upper())), puzzle.detail(), 8)
				break
		return
	if visit_id.begins_with(ROUTE_VISIT):
		var way := route(visit_id)
		if not way.is_empty():
			game.hud.announce("TESTRAUM  ·  " + str(way[1]), str(way[3]) + " F1: Menü – auf der Seite WELT zu den anderen Wegen.", 9)
		return
	if visit_id.begins_with(OLD_VISIT):
		var fork := old_fork(visit_id)
		if not fork.is_empty():
			game.hud.announce("TESTRAUM  ·  " + str(fork[2]), str(fork[5]) + " F1: Menü – auf der Seite WELT zu den anderen Varianten.", 8)
		return
	var label := "Tokio-Simulationshalle"
	if visit_id.begins_with(TOKYO_HOUSE):
		label = "Tokio · " + str(TokyoLandmarks.HOUSES.get(visit_id.trim_prefix(TOKYO_HOUSE), {}).get("label", "Bus & Autos" if visit_id == TOKYO_CARS else visit_id))
	elif visit_id == TOKYO_IZAKAYA:
		label = "Tokio · Ramen Izakaya"
	elif visit_id != TOKYO_VISIT:
		label = str(HiveLayout.info(visit_id).get("name", visit_id))
	game.hud.announce("TESTRAUM  ·  " + label.to_upper(), "Mission 2, Zufallsteil. F1: Menü – auf der Seite WELT geht es zu den anderen Arealen und zurück zum Hof.", 7)

var flying := false

func toggle_flight() -> void:
	if not on or not game.is_playing() or game.overlay != "":
		return
	var pilot: Survivor = game.player
	flying = not flying
	pilot.movement.reset()
	pilot.velocity = Vector3.ZERO
	pilot.crouch_from_input = false
	pilot.set_crouched(false)
	if flying:
		game.hud.announce("FLUGMODUS", "WASD bewegen · Leertaste hoch · C runter · Shift schnell · F6 beenden", 5)
	else:
		game.hud.announce("FLUGMODUS AUS", "Die Schwerkraft ist wieder aktiv.", 2)

func fly_step(delta: float, stick: Vector2, blocked: bool) -> void:
	var pilot: Survivor = game.player
	if blocked:
		pilot.velocity = Vector3.ZERO
		return
	var lift := Input.get_axis("crouch","jump")
	var direction := pilot.camera.global_basis * Vector3(stick.x,0,stick.y) + Vector3.UP*lift
	var pace := 65.0 if Input.is_action_pressed("sprint") else 12.0
	pilot.velocity = direction.limit_length(1.0)*pace
	pilot.move_and_slide()
	if visit_id in [SURVEY_VISIT,APPENWEIER_VISIT]:
		var bounds: Rect2 = game.cabin.map_bounds.grow(-1.0)
		var pos := pilot.global_position
		pos.x = clampf(pos.x,bounds.position.x,bounds.end.x)
		pos.z = clampf(pos.z,bounds.position.y,bounds.end.y)
		pos.y = minf(pos.y,220.0)
		pilot.global_position = pos

func jump(point: String) -> void:
	var cabin: CabinMap = game.cabin
	if not cabin.points.has(point):
		return
	var player: Survivor = game.player
	var at: Vector3 = cabin.points[point]
	if visit_id == SURVEY_VISIT and cabin.has_method("terrain_height"):
		cabin.focus_on(at)
		player.rotation.y = float({"schule":1.02,"sander":-1.94,"bahnhof":0.0,"b3":2.7,"kreisel":2.75,"haus13a":1.22,"torbau":-0.35,"wache":2.79,"drogerie":-0.35}.get(point,0.0))
		player.camera.rotation.x = -0.07
		game.hud.announce(str(SURVEY_LABELS.get(point,"APPENWEIER")),"Geländehöhe %.1f m" % (at.y+146.0),2.5)
	player.global_position = at + Vector3(0, 0.18 if visit_id == SURVEY_VISIT else 0.08, 0)
	player.velocity = Vector3.ZERO
	# In the yard he looks at the house; elsewhere he keeps his heading.
	if point == "yard_south" or (visit_id == APPENWEIER_VISIT and point == "street"):
		player.rotation.y = 0.0
		player.camera.rotation.x = 0.0

# ---------------------------------------------------------------- model comparison

## (v0.95) Henry's Meshy model "Neon Nightfall" twice, side by side: as Meshy's high poly and
## as its low poly with a baked normal map. Both are imported without LODs, so that what is
## seen up close is what each file holds. The files stay on his PC (.gitignore): the high
## poly is over GitHub's 100 MB limit.
const MODEL_PAIR := [
	["res://assets/models/vergleich/neon_nightfall_highpoly.glb", "HIGH POLY"],
	["res://assets/models/vergleich/neon_nightfall_lowpoly.glb", "LOW POLY + NORMAL MAP"]]
## A platform of its own high above whatever map is loaded (nothing else is up there, and
## the cellar's haze, which goes by the eye's height, does not reach it).
const SHOWROOM_AT := Vector3(0, 300, 0)
const SHOWROOM_SIZE := Vector2(20.0, 14.0)
const PEDESTAL_HEIGHT := 0.3
const MODEL_APART := 6.0
## Meshy hands it over about 1.9 m long: it is a sports car, shown at the size of one.
const MODEL_LENGTH := 4.5
var showroom: Node3D
## What each model holds, for the signs and for the checks: path → {tris, verts, megabytes, normal}.
var model_facts := {}

## F1 > WELT > MODELLVERGLEICH: builds the platform the first time and puts the player before it.
func show_models() -> void:
	if not is_instance_valid(showroom):
		_build_showroom()
	var player: Survivor = game.player
	player.global_position = SHOWROOM_AT + Vector3(0, 0.08, 6.0)
	player.velocity = Vector3.ZERO
	player.rotation.y = 0.0
	player.camera.rotation.x = deg_to_rad(-12.0)
	var missing := 0
	for pair: Array in MODEL_PAIR:
		if not ResourceLoader.exists(str(pair[0])):
			missing += 1
	if missing > 0:
		game.hud.announce("TESTRAUM  ·  MODELLVERGLEICH", "Die Modelldateien fehlen auf diesem PC (assets/models/vergleich, nicht auf GitHub).", 8)
	else:
		game.hud.announce("TESTRAUM  ·  MODELLVERGLEICH", "Links High Poly, rechts Low Poly mit Normal Map – geh nah ran und um beide herum. F1: Menü – HINSPRINGEN führt zurück.", 9)

func _build_showroom() -> void:
	showroom = Node3D.new()
	showroom.name = "ModelShowroom"
	game.add_child(showroom)
	showroom.global_position = SHOWROOM_AT
	var floor_look := StandardMaterial3D.new()
	floor_look.albedo_color = Color(0.16, 0.16, 0.18)
	floor_look.roughness = 0.85
	var stand_look := StandardMaterial3D.new()
	stand_look.albedo_color = Color(0.32, 0.32, 0.35)
	stand_look.roughness = 0.6
	# The floor, and walls round it that cannot be jumped (the visible rail is low).
	_show_block(Vector3(0, -0.2, 0), Vector3(SHOWROOM_SIZE.x, 0.4, SHOWROOM_SIZE.y), floor_look, true)
	for side: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var along_x := absf(side.z) > 0.5
		var length := SHOWROOM_SIZE.x if along_x else SHOWROOM_SIZE.y
		var at := Vector3(side.x * SHOWROOM_SIZE.x * 0.5, 0, side.z * SHOWROOM_SIZE.y * 0.5)
		var rail := Vector3(length, 0.9, 0.12) if along_x else Vector3(0.12, 0.9, length)
		_show_block(at + Vector3(0, 0.45, 0), rail, stand_look, false)
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(length, 6.0, 0.4) if along_x else Vector3(0.4, 6.0, length)
		shape.shape = box
		wall.add_child(shape)
		showroom.add_child(wall)
		wall.position = at + Vector3(0, 3.0, 0)
	# Light of its own (the night has no sun), the same for both.
	for index in MODEL_PAIR.size():
		var x := (float(index) - 0.5) * MODEL_APART
		_show_block(Vector3(x, PEDESTAL_HEIGHT * 0.5, 0), Vector3(MODEL_LENGTH + 0.8, PEDESTAL_HEIGHT, 2.8), stand_look, true)
		var lamp := SpotLight3D.new()
		lamp.light_energy = 8.0
		lamp.spot_range = 12.0
		lamp.spot_angle = 40.0
		lamp.shadow_enabled = true
		showroom.add_child(lamp)
		lamp.position = Vector3(x, 6.0, 4.0)
		lamp.look_at(showroom.global_position + Vector3(x, PEDESTAL_HEIGHT + 0.3, 0))
		_show_model(index, Vector3(x, PEDESTAL_HEIGHT, 0))
	var fill := OmniLight3D.new()
	fill.light_energy = 1.2
	fill.omni_range = 18.0
	showroom.add_child(fill)
	fill.position = Vector3(0, 5.0, -4.0)

func _show_block(at: Vector3, size: Vector3, look: Material, solid: bool) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = look
	mesh.mesh = box
	showroom.add_child(mesh)
	mesh.position = at
	if solid:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var form := BoxShape3D.new()
		form.size = size
		shape.shape = form
		body.add_child(shape)
		showroom.add_child(body)
		body.position = at

## One model on its pedestal, its sign in front: name, triangles, file size, normal map.
func _show_model(index: int, top: Vector3) -> void:
	var path := str(MODEL_PAIR[index][0])
	var sign := Label3D.new()
	sign.font_size = 44
	sign.outline_size = 10
	sign.pixel_size = 0.004
	sign.modulate = Color(1.0, 0.95, 0.8) if index == 0 else Color(0.75, 0.92, 1.0)
	showroom.add_child(sign)
	sign.position = top + Vector3(0, 2.3, 0)
	var facts := {"tris": 0, "verts": 0, "megabytes": 0.0, "normal": false, "normal_size": 0, "colour_size": 0}
	if not ResourceLoader.exists(path):
		sign.text = "%s\n(Datei fehlt)" % MODEL_PAIR[index][1]
		return
	var scene := load(path) as PackedScene
	var model := scene.instantiate() as Node3D
	model.name = "Model%d" % index
	showroom.add_child(model)
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var shape := mesh.mesh as ArrayMesh
		if shape == null:
			continue
		for surface in shape.get_surface_count():
			var indices: int = shape.surface_get_array_index_len(surface)
			var points: int = shape.surface_get_array_len(surface)
			facts.tris += (indices if indices > 0 else points) / 3
			facts.verts += points
			var look := mesh.get_active_material(surface) as BaseMaterial3D
			if look != null and look.normal_texture != null:
				# (The importer switches it on for a glTF normal map; make sure of it.)
				look.normal_enabled = true
				facts.normal = true
				facts.normal_size = look.normal_texture.get_width()
			if look != null and look.albedo_texture != null:
				facts.colour_size = look.albedo_texture.get_width()
		var box: AABB = model.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	# Standing on the pedestal, its middle over the pedestal's middle.
	var grow := MODEL_LENGTH / maxf(0.01, maxf(bounds.size.x, bounds.size.z))
	model.scale = Vector3.ONE * grow
	model.position = top - Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * grow
	var file := FileAccess.open(path, FileAccess.READ)
	if file != null:
		facts.megabytes = float(file.get_length()) / 1048576.0
	model_facts[path] = facts
	sign.text = "%s\n%s Dreiecke · %s Punkte\nDatei %.0f MB · Farbe %d px\nNormal Map: %s" % [
		MODEL_PAIR[index][1], _grouped(int(facts.tris)), _grouped(int(facts.verts)), float(facts.megabytes),
		int(facts.colour_size), ("JA, %d px" % int(facts.normal_size)) if facts.normal else "NEIN"]

## 2703932 → "2.703.932".
static func _grouped(number: int) -> String:
	var text := str(number)
	var out := ""
	while text.length() > 3:
		out = "." + text.right(3) + out
		text = text.left(text.length() - 3)
	return text + out

## Daylight: no fog, no rain, an even light and a sun - to look at things (CabinMap).
## Off: the night as it is in a mission.
func set_daylight(bright: bool) -> void:
	daylight = bright
	(game.cabin as CabinMap).set_daylight(bright)
	game.sounds.dry = bright

func set_flat(value: bool) -> void:
	flat = value
	look_left = 0.0
	_keep_look(0.0)

func set_bare(value: bool) -> void:
	bare = value
	_keep_look(0.0)

## Holds both switches - lights and places built later (a visit) get them as well - and
## puts everything back as it was once they are off or the test room is left.
func _keep_look(delta: float) -> void:
	var flat_now := flat and on
	holding_flat = flat_now
	look_left -= delta
	# (v0.93) Only while the switch is on, and once more to put things back: the search
	# through every node of the world for lamps took 10 ms on the second mission's map - a
	# jolt twice a second in every night, test room or not.
	if look_left <= 0.0 and (flat_now or lamps_held):
		lamps_held = flat_now
		look_left = 0.5
		for node in get_tree().root.find_children("*", "Light3D", true, false):
			var lamp := node as Light3D
			if flat_now:
				if not lamp.has_meta("look_shadow"):
					lamp.set_meta("look_shadow", lamp.shadow_enabled)
				lamp.shadow_enabled = false
			elif lamp.has_meta("look_shadow"):
				lamp.shadow_enabled = bool(lamp.get_meta("look_shadow"))
				lamp.remove_meta("look_shadow")
		for node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			var world := node as WorldEnvironment
			if world.environment == null:
				continue
			var sky := world.environment
			if flat_now and not world.has_meta("look_env"):
				world.set_meta("look_env", [sky.ambient_light_source, sky.ambient_light_color, sky.ambient_light_energy, sky.fog_enabled, sky.volumetric_fog_enabled])
				sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				sky.ambient_light_color = Color(0.85, 0.85, 0.85)
				sky.ambient_light_energy = 1.2
				sky.fog_enabled = false
				sky.volumetric_fog_enabled = false
			elif not flat_now and world.has_meta("look_env"):
				var kept: Array = world.get_meta("look_env")
				sky.ambient_light_source = int(kept[0])
				sky.ambient_light_color = kept[1]
				sky.ambient_light_energy = float(kept[2])
				sky.fog_enabled = bool(kept[3])
				sky.volumetric_fog_enabled = bool(kept[4])
				world.remove_meta("look_env")
	var hidden: bool = bare and on and game.state == "playing" and str(game.overlay) == ""
	if game.hud != null:
		game.hud.visible = not hidden
	if game.player != null and is_instance_valid(game.player.weapon):
		if hidden:
			game.player.weapon.hide()
		elif holding_bare:
			game.player.weapon.show()
	holding_bare = hidden

func set_slow(scale: float) -> void:
	slow = scale
	Engine.time_scale = scale

## A flashbang as an operator throws it, three steps in front of the survivor.
func flash() -> void:
	var player: Survivor = game.player
	var ahead := -player.camera.global_basis.z
	game.show_blind(player.camera.global_position + ahead * 3.0)

## A real round of the endless night, with the number after the strength chosen.
func start_round() -> void:
	if game.phase != "preparing":
		return
	game.wave = strength - 1
	game.begin_wave()

# ---------------------------------------------------------------- voices

## Every line a speaker has: [{cue, index, text, sound, radio}], radio lines first.
## `sound` is "" for a line without a recording.
func lines_of(who: String) -> Array:
	var found: Array = []
	for cue in Radio.LINES:
		if str(Radio.LINES[cue][0]) == who:
			var variants: Array = Radio.LINES[cue][1]
			for i in range(variants.size()):
				found.append({"cue": str(cue), "index": i, "text": str(variants[i]), "sound": Radio._sound(who, str(cue), i), "radio": true})
	for cue in Radio.BARKS:
		if (Radio.BARKS[cue] as Dictionary).has(who):
			var variants: Array = Radio.BARKS[cue][who]
			for i in range(variants.size()):
				found.append({"cue": str(cue), "index": i, "text": str(variants[i]), "sound": Radio._sound(who, str(cue), i), "radio": Operator.KINDS.has(who) and str(cue).begins_with("op_")})
	return found

## Plays one line, as the game would: Coleman on the taken-over channel if that is switched
## on, an operator's radio line with the noise of somebody getting into the channel.
func say(who: String, cue: String, index: int, queued: bool = false) -> void:
	if not queued:
		queue.clear()
	var radio_line: bool = Radio.LINES.has(cue) and str(Radio.LINES[cue][0]) == who
	var variants: Array = Radio.LINES[cue][1] if radio_line else Radio.BARKS[cue][who]
	var text := str(variants[index])
	var sound := Radio._sound(who, cue, index)
	var fake: bool = hijack and who == "coleman"
	var intruder: bool = Operator.KINDS.has(who) and cue.begins_with("op_")
	if intruder:
		game.sounds.play_sound("glitch", -9.0)
	var length := 0.0
	if sound != "":
		length = game.sounds.play_voice(sound, fake)
	var shown := "%s:  %s" % [Radio.NAMES[who], Radio.garbled(text) if fake else text]
	voice_left = (length if length > 0.0 else 1.6) + 0.45
	now_playing = shown if sound != "" else shown + "   (keine Aufnahme)"
	# What comes over the radio shows where the radio shows; a call is only heard (but for
	# those whose calls are read in the game too).
	if radio_line or intruder or who in game.CAPTIONED:
		game.hud.radio(shown, voice_left + 0.4, Operator.TINT if intruder else HiveDirector.INK.get(who, Color(0, 0, 0, 0)) if who in game.CAPTIONED else Color(0, 0, 0, 0))
	game.hud.test_line()

## Plays everything a speaker has, one line after the other.
func say_all(who: String) -> void:
	hush()
	for line in lines_of(who):
		if str(line.sound) != "":
			queue.append([who, line.cue, line.index])

func hush() -> void:
	queue.clear()
	voice_left = 0.0
	now_playing = ""
	if game.sounds.radio_voice != null:
		game.sounds.radio_voice.stop()
	game.hud.test_line()

## (v0.79) Tries a skin on (WeaponSkins): on the weapon in hand, or - for a skin made for
## one weapon only - on that one, which is handed over if need be. "" takes the skin off the
## weapon in hand. It counts like a won one (its boost too) until the test room is left.
func try_skin(skin: String) -> void:
	var player: Survivor = game.player
	var weapon := player.current_weapon
	if skin != "" and WeaponSkins.SKINS[skin].has("weapons") and not weapon in WeaponSkins.SKINS[skin].weapons:
		weapon = str(WeaponSkins.SKINS[skin].weapons[0])
		if not player.inventory.has(weapon):
			player.inventory[weapon] = player.new_record(weapon)
		player.equip_weapon(weapon, true)
	if skin == "":
		game.rewards.trial[weapon] = ""
	else:
		game.rewards.trial[weapon] = skin
	if player.inventory.has(weapon):
		(player.inventory[weapon] as Dictionary).erase("tuned")
	WeaponSkins.apply(player.weapon_models.get(weapon), game.rewards.skin_for(weapon))
	game.hud.loadout()

## (v0.91) The bus and the cars of the simulation hall (VehicleKit), visited like one of
## its houses: standing beside the bus.
const TOKYO_CARS := TOKYO_HOUSE + "autos"
