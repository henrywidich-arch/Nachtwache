extends SceneTree
## What came with v1.00: vests, gear and supply crates to be found, the small exploding
## infected, the new gases behind every mask, the characters with their gains, abilities
## and upgrades, DIENSTMARKEN and the shop for them. Nothing is saved. Headless:
##   -s res://tools/kit_check.gd -- --no-warm-up
## With pictures (tools/godot_bg.ps1 -Render): add --out=<folder>

var game: Node3D
var checks := 0
var failures := 0
var folder := ""

func _initialize() -> void:
	_run.call_deferred()

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", message])

func steps(count: int) -> void:
	for i in range(count):
		await physics_frame

func snap(name: String, wait: int = 12) -> void:
	if folder == "":
		return
	for i in range(wait):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))
	print("saved ", name)

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
	if folder != "":
		DirAccess.make_dir_recursive_absolute(folder)
	game = (load(str(ProjectSettings.get_setting("application/run/main_scene"))) as PackedScene).instantiate()
	root.add_child(game)
	for i in range(30):
		await process_frame
	game.profile.stored = false
	game.rewards.stored = false
	game.profile = Profile.new()
	game.profile.stored = false
	game.rewards.read({})
	_shop()
	await _menus()
	await _room()
	await _farm()
	await _hive()
	print("KIT_RESULT: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# ---------------------------------------------------------------- what is bought

func _shop() -> void:
	var book := Profile.new()
	book.stored = false
	book.read({"totals": {"missions": 12}, "skin": "viper"})
	expect(book.marks == 180 and book.skin == "main" and not book.playable("viper") and book.unlocked("viper") and book.may_pick("viper"), "An old profile starts with marks for what it has played; its characters have to be bought, but come along as companions as ever")
	book.marks = 900
	var bought: bool = book.buy("scorpion") and not book.buy("scorpion") and not book.buy("main")
	book.wear("scorpion")
	var raised: bool = book.raise("scorpion", 0) and book.raise("scorpion", 0) and not book.raise("scorpion", 0) and not book.raise("viper", 0) and not book.raise("scorpion", 3)
	expect(bought and raised and book.skin == "scorpion" and book.marks == 900 - 300 - 100 - 200 and book.rank("scorpion", 0) == 2, "A character is bought once, its upgrades rise in price, and nothing is bought without the marks for it (%d left)" % book.marks)
	var other := Profile.new()
	other.stored = false
	other.read(JSON.parse_string(JSON.stringify(book.kept())))
	expect(other.marks == book.marks and other.skin == "scorpion" and other.rank("scorpion", 0) == 2 and other.playable("scorpion"), "Marks, characters and upgrades survive being written and read")
	var whole := true
	for id: String in SurvivorKit.WHO:
		var data: Dictionary = SurvivorKit.WHO[id]
		whole = whole and Profile.SKINS.has(id) and (id == "main" or (SurvivorKit.ABILITIES.has(data.ability) and (data.lines as Array).size() == 3))
	for id: String in Rewards.GEAR:
		whole = whole and Rewards.SHORT.has(id)
	expect(whole and SurvivorKit.WHO.size() == Profile.SKINS.size() - 1 and not SurvivorKit.WHO.has("simon"), "Every character has an ability and three lines of upgrades")
	expect(game.key_clashes().is_empty(), "The key of the ability belongs to nothing else")

func _menus() -> void:
	game.hud.show_menu("main")
	await snap("title")
	var foot := 0.0
	for button: Control in game.hud.modal.find_children("*", "Button", true, false):
		foot = maxf(foot, button.get_global_rect().end.y)
	expect(foot <= 705.0, "The main menu still fits with one more entry (%.0f)" % foot)
	game.profile.marks = 460
	game.profile.bought = ["scorpion"]
	game.profile.ranks = {"scorpion": [2, 1, 0]}
	game.profile.service = {"scorpion": 6}
	game.profile.skin = "scorpion"
	for id: String in ["scorpion", "phantom", "main", "dude_turtleneck"]:
		game.hud.skin_pick = id
		game.hud.show_menu("skins")
		for i in range(6):
			await process_frame
		await snap("menu_" + id, 40)
		var low := 0.0
		for part: Control in game.hud.modal.find_children("*", "Label", true, false):
			if part.is_visible_in_tree():
				low = maxf(low, part.get_global_rect().end.y)
		# (Headless the lines are not laid out to their width: only a run with pictures tells.)
		expect(folder == "" or low <= 718.0, "The page of %s fits on the screen (%.0f)" % [id, low])
	var tabs: GDScript = load("res://scripts/character_menu.gd")
	tabs.tab = "gear"
	game.hud.show_menu("skins")
	await snap("menu_gear")
	(game.hud.modal.find_child("Gear_stiefel", true, false) as Button).pressed.emit()
	expect(game.profile.marks == 340 and game.rewards.dormant("stiefel"), "Gear for some days is bought with marks and waits in the locker")
	tabs.tab = "who"
	game.profile.skin = "main"
	game.profile.marks = 0

# ---------------------------------------------------------------- the test room

func _room() -> void:
	game.start_run(true)
	game.sandbox.god = false
	await steps(20)
	var player: Survivor = game.player
	var kit: SurvivorKit = game.kit
	var plain := player.reload_of("rifle")
	expect(is_equal_approx(kit.pace(), 1.0) and kit.ability() == "" and player.filter_capacity() == 0.0, "The plain soldier has no gains")
	# --- gear
	player.armor = 0.0
	game.drops.wear_vest()
	var once := player.armor
	game.drops.wear_vest()
	game.drops.wear_vest()
	expect(once == 35.0 and player.armor == 50.0, "A found vest fills up part of the armour, at most half of it for who wore nothing better")
	player.take_item("armor")
	player.armor = 60.0
	game.drops.wear_vest()
	expect(player.armor == 95.0, "Who wore heavy armour gets it mended beyond that")
	var heavy := player.carry_limit("heavy")
	for id: String in ["stiefel", "handschuhe", "tragegurt", "helm", "gasmaske", "rucksack"]:
		game.drops.receive("gear:" + id)
	expect(is_equal_approx(kit.pace(), 1.06) and is_equal_approx(player.reload_of("rifle"), plain * 0.9) and player.carry_limit("heavy") == heavy + 2 and player.mask_level == 2 and is_equal_approx(kit.harm_factor("burst", "special"), 0.75) and not game.rewards.has_item("helm"), "Boots, gloves, frame, helmet, mask and backpack do what they say at once, and the test room keeps none of it")
	# --- things on the ground
	game.sandbox.try_who("phantom")
	var spots: Array = game.sandbox.spots(9)
	var kinds := ["vest+", "gear+:stiefel", "gear+:handschuhe", "gear+:helm", "gear+:tragegurt", "gear+:gasmaske", "supply", "intel", "gear+:medpack"]
	for i in range(mini(spots.size(), kinds.size())):
		game.drop_pickup(spots[i], kinds[i])
	await steps(10)
	expect(kit.things().size() >= 8, "Phantom sees what lies about through walls (%d)" % kit.things().size())
	player.camera.rotation.x = -0.35
	await snap("finds", 30)
	var box: Node3D = game.drops.crate()
	player.global_position = box.global_position + Vector3(0, 0.05, 1.4)
	player.rotation.y = 0.0
	await steps(3)
	var asked: String = game.interaction_prompt()
	await snap("crate", 20)
	var used: bool = game.drops.use()
	await steps(2)
	expect(asked.contains("Nachschubkiste") and used and game.drops.crate() == null, "The supply crate is opened with [E] (%s)" % asked)
	for thing in game.pickups.get_children():
		thing.queue_free()
	player.global_position = game.cabin.player_start
	player.camera.rotation.x = 0.0
	# --- the small one that bursts
	game.sandbox.frozen = true
	await snap("pause", 2)
	var row: Array = game.sandbox.spots(3)
	var small: Infected = game.sandbox._one("burster", row[0])
	var big: Infected = game.sandbox._one("charger", row[1])
	await steps(20)
	expect(small.model.kind == "burster" and float(small.spec.damage) < float(big.spec.damage) and Infected.BURSTER_BLAST < Infected.CHARGER_BLAST, "The small one's blast is smaller and hurts less")
	await snap("burster", 30)
	game.sandbox.clear()
	game.sandbox.frozen = false
	await steps(5)
	# --- abilities
	for id: String in SurvivorKit.WHO:
		if id == "main":
			continue
		game.sandbox.try_who(id)
		await steps(1)
		var had := player.ammo
		player.health = 50.0
		kit.use_ability()
		var what := kit.ability()
		var works := false
		match what:
			"tarnung":
				works = kit.veiled(player) and kit.seems(player) == 4.0 * 1.3
			"adrenalin":
				works = kit.pace() > 1.25
			"bollwerk":
				works = is_equal_approx(kit.harm_factor("", "common"), 0.4)
			"dauerfeuer":
				player.shot_cooldown = 0.0
				player.trigger_held = false
				player.shoot()
				works = player.ammo == had and player.shot_cooldown > 0.0
			"falkenblick", "scan":
				works = kit.sees_enemies() >= 35.0
			"giftwolke":
				works = kit.flags() & SurvivorKit.CLOUD != 0 and player.filter_capacity() > 15.0
			"nachlieferung":
				await steps(2)
				works = game.pickups.get_child_count() >= 2
			"erfrischung":
				await steps(60)
				works = player.health > 55.0
			_:
				works = kit.wait_left > 0.0
		expect(works, "%s: %s works" % [id, what])
		if what in ["tarnung", "falkenblick", "giftwolke", "druckwelle"]:
			if what == "falkenblick":
				for spot in game.sandbox.spots(4):
					game.sandbox._one("mauler", spot)
			await snap("ability_" + what, 5 if what == "druckwelle" else 25)
		game.sandbox.clear()
		for thing in game.pickups.get_children():
			thing.queue_free()
		await steps(3)
	# --- nobody strikes whom he cannot see
	game.sandbox.try_who("ghost")
	player.health = 100.0
	var hunter: Infected = game.sandbox._one("mauler", player.global_position + Vector3(0, 0, 1.4))
	kit.use_ability()
	for i in range(150):
		await physics_frame
		kit.active_left = maxf(kit.active_left, 1.0)
	var spared := player.health == 100.0
	kit.active_left = 0.01
	for i in range(240):
		await physics_frame
	expect(spared and player.health < 100.0, "The infected beside him do not strike while he is veiled, and do again after it (%.0f)" % player.health)
	hunter.queue_free()
	game.sandbox.clear()
	# --- the gases
	game.sandbox.try_who("main")
	kit.gear.clear()
	player.mask_bonus = 0.0
	for kind: String in ["slow", "blind", "scent"]:
		game.gas.clear()
		player.health = 100.0
		game.sandbox.try_mask(0)
		var pocket: Dictionary = game.gas._add(player.global_position, 60.0, 1.0, 6.0, true, kind)
		await steps(330)
		var hit := false
		match kind:
			"slow":
				hit = is_equal_approx(kit.pace(), SurvivorKit.SLOW_TO)
			"blind":
				hit = kit.dazzled > 0.95
			"scent":
				hit = kit.scent_left > 0.0 and kit.seems(player) < 0.5
		expect(hit and player.health == 100.0 and str(pocket.kind) == kind, "Without a mask the gas %s does its own harm, and takes no health" % kind)
		await snap("gas_" + kind, 20)
		kit.scent_left = 0.0
		game.sandbox.try_mask(2)
		await steps(200)
		expect(is_equal_approx(kit.pace(), 1.0) and kit.dazzled == 0.0 and kit.scent_left == 0.0 and kit.gain == "", "A mask of the second level keeps %s away" % kind)
		game.sandbox.try_mask(4)
		await steps(10)
		var good := false
		match kind:
			"slow":
				good = kit.pace() > 1.1
			"blind":
				good = kit.sees_enemies() == 30.0
			"scent":
				good = kit.harm_factor("", "common") < 0.75 and kit.flags() & SurvivorKit.TAMER != 0
		expect(good, "A mask of the fourth level turns %s into a gain" % kind)
		game.sandbox.try_mask(0)
	game.gas.clear()
	await steps(120)
	for kind: String in GasField.KINDS:
		game.sandbox.try_mask(4)
		game.gas.clear()
		game.sandbox.puff(kind)
		await snap("cloud_" + kind, 60)
	game.gas.clear()
	game.return_to_menu()

# ---------------------------------------------------------------- a round of the farm

func _farm() -> void:
	game.team_enabled = false
	game.intro_skipped = true
	game.profile.mission = 1
	game.profile.mode = "endless"
	game.profile.bought = ["havoc"]
	game.profile.skin = "havoc"
	game.start_run()
	await steps(10)
	expect(game.kit.who() == "havoc" and int(game.player.items.grenade) == 1 and game.kit.trial == "", "Havoc begins with a grenade of his own")
	game.drops.supply_left = 0.01
	var stood := false
	for i in range(40):
		await physics_frame
		await process_frame
		if game.drops.crate() != null:
			stood = true
			break
		game.drops.supply_left = minf(game.drops.supply_left, 0.01)
	expect(stood, "A supply crate comes to stand somewhere on the farm")
	if stood:
		var box: Node3D = game.drops.crate()
		box.set_meta("age", GearFinds.LIFE.supply + 1.0)
		await steps(3)
		expect(game.drops.crate() == null and game.drops.supply_left > 30.0, "It is gone again when its time is over, and the next one takes a while")
	var found := {}
	for i in range(60):
		game.drops.round_begins(3)
		for thing in game.pickups.get_children():
			if thing.is_queued_for_deletion():
				continue
			found[GearFinds.base_of(str(thing.get_meta("kind")))] = int(found.get(GearFinds.base_of(str(thing.get_meta("kind"))), 0)) + 1
			thing.queue_free()
		await process_frame
	expect(int(found.get("vest", 0)) > 15 and int(found.get("gear", 0)) > 0 and int(found.get("gear", 0)) < int(found.get("vest", 0)) and not found.has("intel"), "Vests lie on the farm every other round, gear seldom, capsules only for Phantom %s" % str(found))
	game.wave = 5
	game.stats.kills = 100
	var pay: Dictionary = game.pay_of(false)
	var won: Dictionary = game.pay_of(true)
	expect(int(pay.marks) > 40 and int(won.marks) > int(pay.marks) + 30, "A mission is worth marks, a victory more (%d, %d)" % [int(pay.marks), int(won.marks)])
	game.finish(true)
	await snap("end_screen", 260)
	expect(game.profile.marks == int(game.last_pay.marks) and game.profile.marks > 0 and int(game.profile.service.havoc) == 1, "The end of a mission pays them out")
	game.return_to_menu()

# ---------------------------------------------------------------- the second mission

func _hive() -> void:
	game.profile.mission = 2
	game.profile.mode = "story"
	game.profile.bought = ["phantom"]
	game.profile.skin = "phantom"
	game.start_run()
	await steps(20)
	var vests: Array = game.drops.hidden.filter(func(entry: Array) -> bool: return str(entry[1]) == "vest+")
	expect(game.hive.on and vests.size() == 4 and game.drops.own_hidden.size() == 4, "Vests lie hidden in the facility, capsules for Phantom beside them (%d, %d)" % [vests.size(), game.drops.own_hidden.size()])
	var map: HiveMap = game.cabin
	var walkable := true
	for entry: Array in game.drops.hidden + game.drops.own_hidden:
		var cell: Vector2i = map.nearest_cell(entry[0], map.level_of(entry[0] + Vector3(0, 0.3, 0)))
		walkable = walkable and Vector2(cell.x * CabinMap.CELL, cell.y * CabinMap.CELL).distance_to(Vector2(entry[0].x, entry[0].z)) < 1.0
	expect(walkable, "All of them lie where one can walk")
	var stood := 0
	for i in range(20):
		var spot: Vector3 = game.drops._supply_spot()
		if spot != Vector3.INF and spot.distance_to(game.player.global_position) < 60.0:
			stood += 1
	expect(stood >= 4, "A supply crate finds a place near the player in the second mission as well (%d of 20 tries)" % stood)
	var before: int = game.pickups.get_child_count()
	game.player.global_position = (vests[0][0] as Vector3) + Vector3(0, 0.1, 2.0)
	game.player.velocity = Vector3.ZERO
	await steps(8)
	expect(game.pickups.get_child_count() > before and game.drops.hidden.size() < 6, "What is hidden is put down once somebody comes near")
	game.player.look_at(Vector3(vests[0][0].x, game.player.global_position.y, vests[0][0].z))
	game.player.camera.rotation.x = -0.5
	await snap("hive_vest", 40)
	var kinds := {}
	for i in range(400):
		kinds[game.gas.draw_kind()] = true
	expect(kinds.size() == 4, "All four gases leak in the facility")
	game.return_to_menu()
