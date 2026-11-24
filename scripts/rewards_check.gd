extends RefCounted
## Checks of the crates (v0.79): Rewards, WeaponSkins, the medpack, the gas leaks and the
## two menu pages. Run with --smoke-test --only=rewards.

static func run(v: Node, game: Node3D) -> void:
	var rewards := Rewards.new()
	rewards.stored = false
	game.rewards = rewards
	var hud: SurvivalHUD = game.hud
	# --- crates and what they give
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var none: Dictionary = rewards.open_crate(rng)
	rewards.grant_crate()
	rewards.grant_crate()
	var outcome: Dictionary = rewards.open_crate(rng)
	var prize: Dictionary = outcome.get("prize", {})
	var id := str(prize.get("id", ""))
	# (v0.86) The prize waits in the locker; its days start only once it is activated.
	var waits := rewards.dormant(id) and not rewards.holds(id) and rewards.has_item(id) and int(rewards.waiting.get(id, 0)) == int(prize.get("days", 0)) * Rewards.DAY
	rewards.clock_shift = 5 * Rewards.DAY
	var still_waits := rewards.dormant(id)
	rewards.clock_shift = 0
	rewards.activate(id)
	v.expect(none.is_empty() and rewards.crates == 1 and rewards.opened == 1 and waits and still_waits and rewards.holds(id) and not rewards.dormant(id) and (outcome.strip as Array)[int(outcome.at)] == prize and int(prize.days) in [1, 3, 7] and absi(rewards.left(id) - int(prize.days) * Rewards.DAY) < 5,
		"A crate opens only when there is one, gives one prize for 1, 3 or 7 days and the strip stops on it; the prize's days only start when it is activated (%s, %d days)" % [id, int(prize.get("days", 0))])
	var counts := {}
	var days := {}
	for i in range(3000):
		var drawn := Rewards.draw(rng)
		counts[Rewards.rarity(str(drawn.id))] = int(counts.get(Rewards.rarity(str(drawn.id)), 0)) + 1
		days[int(drawn.days)] = int(days.get(int(drawn.days), 0)) + 1
	v.expect(int(counts.get("legendary", 0)) < int(counts.get("epic", 0)) and int(counts.get("gear", 0)) > 600 and int(days.get(7, 0)) < int(days.get(3, 0)) and int(days.get(3, 0)) < int(days.get(1, 0)),
		"Legendary skins are rarer than epic ones; 7 days rarer than 3, 3 rarer than 1 (%s, %s)" % [str(counts), str(days)])
	# --- kinds of crate: (v0.95) every win gives one; plain on the easy levels, the good ones on the hard
	var tiers := Rewards.new()
	tiers.stored = false
	var easy_won := 0
	for i in range(1000):
		easy_won += int(tiers.earn("easy", rng))
	var plain_ok := true
	for i in range(400):
		var drawn := Rewards.draw(rng, "plain")
		plain_ok = plain_ok and int(drawn.days) == 1 and Rewards.rarity(str(drawn.id)) != "legendary"
	var hard_always := tiers.earn("hard", rng) and tiers.earn("nightmare", rng)
	var best_first: bool = tiers.next_tier() == "nightmare"
	var long_days := 0
	for i in range(1000):
		long_days += int(int(Rewards.draw(rng, "nightmare").days) > 1)
	var normal_won := 0
	for i in range(200):
		normal_won += int(tiers.earn("normal", rng))
	var plain_tier: bool = int(tiers.stock.plain) == easy_won + normal_won and int(tiers.stock.hard) == 1 and int(tiers.stock.nightmare) == 1
	v.expect(easy_won == 1000 and normal_won == 200 and plain_tier and plain_ok and hard_always and best_first and long_days > 500,
		"(v0.95) Every win gives a crate on every level: EASY and NORMAL the plain one, holding only one-day things without legendaries; SCHWER and ALBTRAUM the good ones, the best opens first, ALBTRAUM's last longer (%d of 1000 on easy, %d of 200 on normal, %d long)" % [easy_won, normal_won, long_days])
	# --- time
	rewards.owned.clear()
	rewards.waiting.clear()
	rewards.worn.clear()
	rewards.taken.clear()
	rewards.add("vektor/rifle", 1)
	var not_on_yet := rewards.skin_for("rifle") == ""
	rewards.wear("vektor/rifle")
	rewards.add("vektor/rifle", 3)
	var extended := absi(rewards.left("vektor/rifle") - 4 * Rewards.DAY) < 5
	var worn_at_once := not_on_yet and rewards.skin_for("rifle") == "vektor"
	rewards.add("toxin/rifle", 1)
	rewards.activate("toxin/rifle")
	rewards.clock_shift = 2 * Rewards.DAY
	rewards.prune()
	v.expect(extended and worn_at_once and not rewards.holds("toxin/rifle") and not rewards.owned.has("toxin/rifle") and rewards.skin_for("rifle") == "vektor" and rewards.holds("vektor/rifle") and rewards.left_words("vektor/rifle").begins_with("2 T") and not Rewards.known("drache/ak"),
		"The same prize again adds its days, a skin goes on its weapon when it is put on, what has run out is gone, and skins that were taken out of the game are not known any more")
	rewards.clock_shift = 0
	# --- (v0.95) seldom a skin for good
	var forever_hard := 0
	var forever_night := 0
	var forever_plain := 0
	var forever_gear := 0
	for i in range(6000):
		var a := Rewards.draw(rng, "hard")
		var b := Rewards.draw(rng, "nightmare")
		forever_hard += int(int(a.days) == Rewards.PERMANENT)
		forever_night += int(int(b.days) == Rewards.PERMANENT)
		forever_gear += int(int(a.days) == Rewards.PERMANENT and not "/" in str(a.id)) + int(int(b.days) == Rewards.PERMANENT and not "/" in str(b.id))
		forever_plain += int(int(Rewards.draw(rng, "plain").days) == Rewards.PERMANENT)
	rewards.owned.clear()
	rewards.waiting.clear()
	rewards.worn.clear()
	rewards.taken.clear()
	rewards.forever.clear()
	rewards.add("toxin/rifle", 3)
	rewards.add("toxin/rifle", Rewards.PERMANENT)
	rewards.add("toxin/rifle", 7)
	var forever_now := rewards.permanent("toxin/rifle") and rewards.holds("toxin/rifle") and not rewards.dormant("toxin/rifle") and not rewards.waiting.has("toxin/rifle") and rewards.items().has("toxin/rifle")
	rewards.wear("toxin/rifle")
	rewards.clock_shift = 3000 * Rewards.DAY
	rewards.prune()
	var forever_kept := rewards.holds("toxin/rifle") and rewards.skin_for("rifle") == "toxin" and rewards.left_words("toxin/rifle") == "DAUERHAFT"
	rewards.clock_shift = 0
	var reread := Rewards.new()
	reread.stored = false
	reread.read(JSON.parse_string(JSON.stringify({"forever": ["toxin/rifle", "medpack", "nix/rifle"], "worn": {"rifle": "toxin"}})))
	var forever_saved: bool = reread.forever == ["toxin/rifle"] and reread.skin_for("rifle") == "toxin"
	v.expect(forever_plain == 0 and forever_gear == 0 and forever_hard > 20 and forever_hard < 110 and forever_night > forever_hard and forever_now and forever_kept and forever_saved and Rewards.days_words(Rewards.PERMANENT) == "DAUERHAFT",
		"(v0.95) Seldom a crate gives a skin for good (never the plain crate, never gear; SCHWER %d, ALBTRAUM %d of 6000): it is held at once, never runs out, more days change nothing, and it is kept in the file" % [forever_hard, forever_night])
	rewards.forever.clear()
	# --- the loadout: skins (no weapons: v0.88), backpack, mask, medpacks
	rewards.owned.clear()
	rewards.waiting.clear()
	rewards.worn.clear()
	rewards.taken.clear()
	# (Two skins for weapons nobody starts with, and one for the M4A4.)
	var extra: Array = []
	for skin: String in WeaponSkins.SKINS:
		var weapon := str(WeaponSkins.SKINS[skin].weapons[0])
		if not weapon in Rewards.START and not extra.any(func(other: String) -> bool: return Rewards.weapon_of(other) == weapon):
			extra.append("%s/%s" % [skin, weapon])
	var first_id := str(extra[0]) if extra.size() > 0 else "vektor/rifle"
	var second_id := str(extra[1]) if extra.size() > 1 else "vektor/rifle"
	var wa := Rewards.weapon_of(first_id)
	var wb := Rewards.weapon_of(second_id)
	for item in [first_id, second_id, "vektor/rifle", "gasmaske", "medpack"]:
		rewards.add(item, 3)
	rewards.wear("vektor/rifle")
	rewards.take("gasmaske")
	rewards.take("medpack")
	rewards.wear(first_id)
	# (Without the backpack a weapon skin cannot be ticked to come along: only put on.)
	rewards.take(second_id)
	var one_slot: bool = not rewards.taken.has(second_id) and rewards.weapons_taken().is_empty() and rewards.skin_for(wa) == Rewards.skin_of(first_id)
	# With it one weapon comes along: the one ticked last.
	rewards.add("rucksack", 1)
	rewards.take("rucksack")
	rewards.take(second_id)
	rewards.take(first_id)
	var two_slots: bool = rewards.weapons_taken() == [wa]
	game.profile.mission = 1
	game.profile.mode = "story"
	game.team_enabled = false
	game.start_run()
	game.mission.plain()
	game.preparation_left = 9999.0
	await v.wait(0.2)
	var player: Survivor = game.player
	var carried: bool = extra.size() >= 2 and player.inventory.has(wa) and not player.inventory.has(wb) and player.inventory.has("rifle") and player.inventory.has("pistol")
	var limits: bool = player.backpack and player.carry_limit("primary") == 3 and player.carry_limit("heavy") == 2
	var skinned: bool = str(player.weapon_models[wa].get_meta("skin", "")) == Rewards.skin_of(first_id) and str(player.weapon_models["rifle"].get_meta("skin", "")) == "vektor" and str(player.weapon_models["pistol"].get_meta("skin", "")) == ""
	var stronger := true
	for line: String in WeaponSkins.SKINS[Rewards.skin_of(first_id)].boost:
		stronger = stronger and is_equal_approx(player.rare(wa, line), float(WeaponSkins.SKINS[Rewards.skin_of(first_id)].boost[line]))
	stronger = stronger and player.magazine_of("rifle") == int(round(30 * 1.1))
	var masked: bool = player.mask_level == Rewards.MASK_LEVEL and is_equal_approx(player.filter_capacity(), Survivor.MASK_SECONDS[2] * (1.0 + game.skills.value("filter") + Rewards.MASK_BONUS)) and player.filter_left > 0.0
	v.expect(one_slot and two_slots and carried and limits and skinned and stronger and masked and int(player.items.medpack) == Rewards.MEDPACKS,
		"A skin brings its weapon only with the backpack, and one (%s comes along, %s stays to be found); the backpack gives a place more for each kind, the crate's mask and two medpacks come along; skins give their small boost (carried %s limits %s skinned %s stronger %s masked %s)" % [wa, wb, carried, limits, skinned, stronger, masked])
	# A skin can be taken off again; the plain look comes back.
	var painted: bool = player.weapon_models[wa].find_children("*", "MeshInstance3D", true, false).any(func(m: Node) -> bool: return (m as MeshInstance3D).get_surface_override_material(0) is BaseMaterial3D and ((m as MeshInstance3D).get_surface_override_material(0) as BaseMaterial3D).detail_enabled)
	WeaponSkins.apply(player.weapon_models[wa], "")
	var plain: bool = not player.weapon_models[wa].find_children("*", "MeshInstance3D", true, false).any(func(m: Node) -> bool: return (m as MeshInstance3D).get_surface_override_material(0) is BaseMaterial3D and ((m as MeshInstance3D).get_surface_override_material(0) as BaseMaterial3D).detail_enabled)
	v.expect(painted and plain, "A skin paints the body of the weapon and comes off again without a trace")
	# --- the medpack
	player.global_position = Vector3(0, 0.05, 22.0)
	player.velocity = Vector3.ZERO
	await v.wait(0.3)
	player.health = 40.0
	player.throw_cooldown = 0.0
	player.place_medpack()
	var laid: bool = game.medpacks.packs.size() == 1 and int(player.items.medpack) == Rewards.MEDPACKS - 1
	game.medpacks.step(0.7)
	var first_heal: bool = player.health > 40.0
	var before := player.health
	game.medpacks.step(MedpackField.PULSE)
	var second: bool = player.health > before
	player.health = 1.0
	for i in range(MedpackField.CHARGES + 2):
		player.health = minf(player.health, 50.0)
		game.medpacks.step(MedpackField.PULSE)
	v.expect(laid and first_heal and second and game.medpacks.packs.is_empty(), "A medpack is set down, heals every few seconds whoever stands at it and bursts when its supply is used up")
	# --- gas leaks: patches that grow, bite without a mask, and say so
	var leak_at := Vector3(6.0, 0.0, 30.0)
	var made: int = game.gas.leak([leak_at])
	for i in range(10):
		game.gas._show(1.0)
	var bites: bool = game.gas.toxic_at(leak_at + Vector3(0, 1.0, 0)) and not game.gas.toxic_at(leak_at + Vector3(GasField.LEAK_RADIUS + 1.0, 1.0, 0))
	var told := false
	for pocket in game.gas.export_state()[1]:
		told = told or is_equal_approx(float(pocket[2]), GasField.LEAK_RADIUS)
	game.gas.clear()
	v.expect(made == 1 and bites and told, "A gas leak lies where it was let out, bites inside its edge and not beyond, and goes to the co-op guest as a leak")
	# --- a won mission gives a crate
	var crates_before := rewards.crates
	game.level = "hard"
	game.finish(true)
	await v.wait(0.2)
	var shown: bool = hud.modal.find_child("CrateEarned", true, false) != null
	v.expect(rewards.crates == crates_before + 1 and game.crate_won and shown, "A won mission gives a crate and the end screen says so")
	game.return_to_menu()
	await v.wait(0.2)
	# --- the pages
	hud.show_menu("main")
	await v.wait(0.1)
	var listed: bool = hud.modal.find_child("*KISTEN*", true, false) != null or _has_text(hud.modal, "KISTEN")
	hud.show_menu("crates")
	await v.wait(0.2)
	var open := hud.modal.find_child("OpenCrate", true, false) as Button
	var ready: bool = open != null and not open.disabled
	var held_before := rewards.items().size()
	if open != null:
		open.pressed.emit()
	await v.wait(0.6)
	var title := hud.modal.find_child("PrizeTitle", true, false) as Label
	var revealed: bool = title != null and rewards.opened >= 2
	hud.show_menu("locker")
	await v.wait(0.2)
	var rows := hud.modal.find_children("Item_*", "", true, false).size()
	hud.show_menu("crate_pool")
	await v.wait(0.1)
	var shown_pool := 0
	for skin: String in WeaponSkins.SKINS:
		shown_pool += int(hud.modal.find_child("Pool_" + skin, true, false) != null)
	v.expect(listed and ready and revealed and rows == rewards.items().size() and rows >= held_before and shown_pool == WeaponSkins.SKINS.size(),
		"KISTEN and SPIND are in the main menu; a crate opens with its strip and shows the prize, the locker lists what is held (%d rows), and WAS DRIN SEIN KANN shows every skin (%d)" % [rows, shown_pool])
	hud.show_menu("main")

	# --- every skin can be tried on in the test room, and nothing of it stays
	game.start_run(true)
	await v.wait(0.3)
	var sandbox: Sandbox = game.sandbox
	var tester: Survivor = game.player
	tester.equip_weapon("pistol", true)
	sandbox.try_skin("mondnacht")
	var to_rifle: bool = tester.current_weapon == "rifle" and str(tester.weapon_models["rifle"].get_meta("skin", "")) == "mondnacht" and is_equal_approx(tester.damage_of("rifle"), 28.0 * 1.05)
	tester.equip_weapon("pistol", true)
	var other_skin := ""
	for skin: String in WeaponSkins.SKINS:
		if str(WeaponSkins.SKINS[skin].weapons[0]) != "rifle":
			other_skin = skin
	var other_gun := str(WeaponSkins.SKINS[other_skin].weapons[0]) if other_skin != "" else ""
	sandbox.try_skin(other_skin)
	var on_hand: bool = other_skin != "" and tester.current_weapon == other_gun and str(tester.weapon_models[other_gun].get_meta("skin", "")) == other_skin
	# (v0.80) Every skin, one after the other, in the test room: it lands on its weapon,
	# and its picture is found (no magenta stand-in).
	var tried: Array[String] = []
	for skin: String in WeaponSkins.SKINS:
		var gun := str(WeaponSkins.SKINS[skin].weapons[0])
		sandbox.try_skin(skin)
		var model: Node = tester.weapon_models.get(gun)
		var picture := WeaponSkins.texture(skin)
		if tester.current_weapon != gun or model == null or str(model.get_meta("skin", "")) != skin or picture.get_width() <= 8:
			tried.append(skin)
	v.expect(tried.is_empty(), "Every skin goes on its own weapon in the test room, with its picture (wrong: %s)" % str(tried))
	# (v0.82) The Weed zombie can be called into the test room like the others.
	var weeds: Array = sandbox.spawn("weedzombie")
	var weed_ok: bool = not weeds.is_empty() and (weeds as Array).all(func(e: Variant) -> bool: return is_instance_valid(e) and (e as Infected).kind == "mauler" and str((e as Infected).visual_kind) == "weedzombie")
	v.expect(weed_ok, "The test room spawns the Weed zombie (%d)" % weeds.size())
	for e: Variant in weeds:
		if is_instance_valid(e):
			(e as Node).queue_free()
	# The two skins with a sound of their own play it on a kill now and then, the others never.
	var sounds: FieldAudio = game.sounds
	var plays_rose: bool = sounds.skin_kill("eisernerose", true)
	var plays_winkel: bool = sounds.skin_kill("toterwinkel", true)
	var quiet: bool = not sounds.skin_kill("kintsugi", true) and not sounds.skin_kill("eisernerose")
	var rare := 0
	for i in range(400):
		sounds.skin_heard = -1000.0
		rare += int(sounds.skin_kill("eisernerose"))
	if sounds.skin_voice != null:
		sounds.skin_voice.stop()
	v.expect(plays_rose and plays_winkel and quiet and rare > 15 and rare < 100,
		"EISERNE ROSE and TOTER WINKEL have kill sounds that come seldom (%d of 400 kills) and not right after each other; other skins have none" % rare)
	hud.show_menu("test")
	game.sandbox.tab = "player"
	hud.show_menu("test")
	var chips := 0
	for skin: String in WeaponSkins.SKINS:
		chips += int(hud.modal.find_child("TrySkin_" + skin, true, false) != null)
	game.return_to_menu()
	await v.wait(0.2)
	v.expect(to_rifle and on_hand and chips == WeaponSkins.SKINS.size() and game.rewards.trial.is_empty() and not rewards.holds("mondnacht/rifle"),
		"In the test room every skin can be tried: on the weapon in hand, a skin made for the M4A4 on the M4A4, with its boost - and nothing of it stays afterwards (to_rifle %s, on_hand %s, %d buttons)" % [to_rifle, on_hand, chips])
	hud.show_menu("main")

static func _has_text(node: Node, text: String) -> bool:
	if node is Button and text in (node as Button).text:
		return true
	for child in node.get_children():
		if _has_text(child, text):
			return true
	return false

## Pictures of the two pages and of a crate as it opens (needs graphics):
##   --smoke-test --only=rewards_shots --out=<folder>
static func shots(v: Node, game: Node3D) -> void:
	var folder := "user://rewards_shots"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(folder)
	var rewards := Rewards.new()
	rewards.stored = false
	game.rewards = rewards
	game.check_mode = false
	for skin: String in WeaponSkins.SKINS:
		rewards.add("%s/%s" % [skin, WeaponSkins.SKINS[skin].weapons[0]], [1, 3, 7][skin.length() % 3])
	for item in ["gasmaske", "medpack", "rucksack"]:
		rewards.add(item, 3)
	for i in range(3):
		rewards.grant_crate()
	var hud: SurvivalHUD = game.hud
	hud.show_menu("main")
	await _snap(v, folder.path_join("menu_main.png"))
	hud.show_menu("crates")
	await _snap(v, folder.path_join("kisten.png"))
	var open := hud.modal.find_child("OpenCrate", true, false) as Button
	open.pressed.emit()
	await v.wait(1.2)
	await _snap(v, folder.path_join("kisten_lauf.png"))
	await v.wait(6.0)
	await _snap(v, folder.path_join("kisten_gewonnen.png"))
	hud.show_menu("locker")
	await v.wait(0.6)
	await _snap(v, folder.path_join("spind.png"))
	var menu: Variant = preload("res://scripts/rewards_menu.gd")
	menu.pick = "gasmaske"
	hud.show_menu("locker")
	await _snap(v, folder.path_join("spind_maske.png"))
	game.hud.show_menu("crate_pool")
	await _snap(v, folder.path_join("kisten_inhalt.png"))
	game.check_mode = true

static func _snap(v: Node, path: String) -> void:
	await v.wait(0.5)
	await RenderingServer.frame_post_draw
	v.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)

## A picture of the test room's page with the skins (needs graphics).
static func test_shot(v: Node, game: Node3D) -> void:
	var folder := "user://rewards_shots"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(folder)
	game.start_run(true)
	await v.wait(0.5)
	game.sandbox.try_skin("sakura")
	game.sandbox.tab = "player"
	game.pause_run()
	game.hud.show_menu("test")
	await _snap(v, folder.path_join("testraum_skins.png"))
	game.resume_run()
	await v.wait(0.5)
	await _snap(v, folder.path_join("testraum_sakura.png"))
