extends SceneTree
## What came with the enemies of v1.00: the fire soldier and the Juggernaut and what calls
## them (Counters), where a soldier can be hurt (CruSoldier.hide_share), the abilities of
## the three operators, the Crusher's hardened skin, the Scorpion's thinner cloud, the tiny
## symbols on the HUD and the music for all of it. Headless:
##   -s res://tools/counter_check.gd -- --no-warm-up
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
	game.start_run(true)
	await steps(20)
	if "--night" in OS.get_cmdline_user_args():
		game.sandbox.set_daylight(false)
		await steps(10)
	await _soldiers()
	await _operators()
	await _looks()
	await _counters()
	print("COUNTER_RESULT: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _put(kind: String, away: float = 4.0, side: float = 0.0) -> Infected:
	var player: Survivor = game.player
	var ahead := -player.global_basis.z
	return game.sandbox._one(kind, player.global_position + ahead * away + player.global_basis.x * side)

func _soldiers() -> void:
	var player: Survivor = game.player
	game.counters.escorts_on = false
	game.sandbox.frozen = true
	var plain := _put("cru_assault") as CruSoldier
	await steps(4)
	var feet := plain.global_position
	plain.head_box.global_position = plain.model.head_position()
	var across := Vector3(plain.facing().z, 0, -plain.facing().x)
	var head := plain.hide_share(plain.head_box.global_position)
	var chest := plain.hide_share(feet + Vector3(0, 1.2, 0))
	var arm := plain.hide_share(feet + Vector3(0, 1.2, 0) + across * 0.28)
	var leg := plain.hide_share(feet + Vector3(0, 0.4, 0))
	expect(head > 1.0 and chest < 0.9 and arm < chest and leg < chest, "A soldier is hurt most in the head (%.2f), less in the chest (%.2f), least in arms and legs (%.2f, %.2f)" % [head, chest, arm, leg])
	game.sandbox.clear()
	await steps(3)
	# --- the two new ones
	var fire := _put("cru_fire", 3.4, -0.9) as CruSoldier
	var heavy := _put("juggernaut", 3.6, 0.9) as CruSoldier
	await steps(10)
	await snap("neue_gegner", 40)
	for who: CruSoldier in [fire, heavy]:
		who.body.aiming = true
		who.body.firing = true
	for i in range(40):
		fire.body.animate(0.03, 0.0)
		heavy.body.animate(0.03, 0.0)
	await snap("anschlag", 3)
	heavy.model.rotation.y += 1.4
	fire.model.rotation.y -= 1.4
	await snap("anschlag_seite", 3)
	heavy.model.rotation.y -= 1.4
	heavy.model.hit(1.0, 1.0)
	heavy.body.animate(0.02, 0.0)
	game.fx.blood(heavy.global_position + Vector3(0, 1.4, 0) + heavy.facing() * 0.4, -heavy.facing(), true)
	await snap("treffer", 4)
	var before := fire.health
	game.scorch(fire, 100.0, Vector3.FORWARD)
	var hurt := before - fire.health
	var other := _put("cru_assault", 6.0, 3.0)
	await steps(2)
	var had := other.health
	game.scorch(other, 100.0, Vector3.FORWARD)
	expect(hurt < 8.0 and fire.burn_left <= 0.0 and had - other.health > 90.0 and other.burn_left > 0.0, "Fire does next to nothing to the fire soldier, and he does not burn (%.1f against %.1f)" % [hurt, had - other.health])
	heavy.roll_wait = 0.0
	heavy.prey = player
	heavy.threatened(true)
	heavy.receive_hit(heavy.max_health * 0.95, Vector3.FORWARD)
	expect(heavy.roll_left <= 0.0 and heavy.retreating <= 0.0, "The Juggernaut neither dodges nor falls back")
	expect(game.hud.boss_box.visible or game.boss == heavy, "His bar is on the screen")
	game.sandbox.clear()
	await steps(3)
	# They walk and shoot.
	game.sandbox.frozen = false
	heavy = _put("juggernaut", 12.0) as CruSoldier
	var from := heavy.global_position
	var first := player.health
	game.sandbox.god = false
	var shot := false
	for i in range(900):
		await physics_frame
		player.health = maxf(player.health, 60.0)
		if player.health < first - 1.0 or player.armor < 0.0:
			shot = true
			break
	expect(shot and heavy.global_position.distance_to(from) > 2.0, "The Juggernaut comes up and shoots (%.1f m walked)" % heavy.global_position.distance_to(from))
	await snap("juggernaut_kampf", 4)
	game.sandbox.god = true
	game.sandbox.clear()
	await steps(5)

func _operators() -> void:
	game.sandbox.frozen = false
	for kind: String in Operator.KINDS:
		var who := _put(kind, 10.0) as Operator
		who.flash_wait = 999.0
		who.ability_wait = 999.0
		await steps(50)
		if not is_instance_valid(who.prey):
			who.prey = game.player
		var thrown: int = game.ordnance.get_child_count()
		who.roll_left = 0.0
		var did := who.use_ability()
		match kind:
			"ghost":
				await steps(60)
				await process_frame
				expect(did and who.cloak_left > 0.0 and who.body.cloaked and who.body.cloak_shown, "Ghost's suit hides him")
				await snap("ghost_getarnt", 6)
				var bare: Variant = who.body.mesh_instance.get_meta("bare") if who.body.mesh_instance.has_meta("bare") else null
				who.cue("hit", [1.0, 0.1])
				expect(who.body.glitch > 0.2, "A hit makes the suit flicker")
				who._drop_ability()
				await steps(60)
				expect(not who.body.cloak_shown and who.body.mesh_instance.material_override == bare, "It goes off again and he looks as before")
			"phantom":
				var from := who.global_position
				var most := 0.0
				for i in range(80):
					await physics_frame
					most = maxf(most, Vector2(who.velocity.x, who.velocity.z).length())
					if i == 30:
						await snap("phantom_sprint", 1)
				expect(did and most > who.speed * 1.9 and who.global_position.distance_to(from) > 2.0, "Phantom rushes round his prey (%.1f m/s, %.1f usually)" % [most, who.speed])
			"havoc":
				await steps(55)
				expect(did and game.ordnance.get_child_count() >= thrown + 3, "Havoc throws three grenades in one go (%d)" % (game.ordnance.get_child_count() - thrown))
				await snap("havoc_salve", 1)
		who.receive_hit(who.max_health * 0.2, Vector3.FORWARD)
		expect(who.held_left > 0.0 and who.body.soldier.flinch > 1.0, "%s reels when a burst has hurt him" % kind)
		who._drop_ability()
		game.sandbox.clear()
		await steps(160)

func _looks() -> void:
	var player: Survivor = game.player
	game.sandbox.frozen = true
	var giant := _put("crusher", 4.2)
	await steps(10)
	await snap("crusher_offen", 30)
	giant.set_shell("tell")
	for i in range(8):
		giant.model.animate(0.1, 0.0)
	await snap("crusher_warnt", 2)
	giant.set_shell("on")
	for i in range(20):
		giant.model.animate(0.1, 0.0)
	await snap("crusher_verhaertet", 20)
	expect(giant.model.shell > 0.9, "The Crusher's skin hardens")
	game.sandbox.clear()
	await steps(5)
	# --- the cloud
	game.sandbox.try_who("scorpion")
	await steps(2)
	var foe := _put("cru_assault", 8.0)
	game.hud.banner_label.text = ""
	game.kit.use_ability()
	player.strengthen(20.0)
	await snap("wolke", 90)
	var ids: Array = game.hud.buff_strip.entries().map(func(entry: Array) -> String: return entry[0])
	expect(game.hud.banner_label.text == "" and ids.has("ability") and ids.has("buff"), "An ability and a gain show as tiny symbols, no banner (%s)" % str(ids))
	await snap("wolke_spaeter", 60)
	foe.queue_free()
	game.sandbox.clear()
	game.sandbox.frozen = false

func _counters() -> void:
	game.sandbox.frozen = true
	var music: MusicDirector = game.music
	var heard := {}
	for kind: String in ["crusher", "juggernaut", "phantom"]:
		_put(kind, 5.0)
		await steps(2)
		heard[kind] = music.current_phase()
		game.sandbox.clear()
		await steps(3)
	expect(heard == {"crusher": "crusher", "juggernaut": "crusher", "phantom": "operator"}, "Each of the big ones brings his music (%s)" % str(heard))
	# --- a real night
	game.team_enabled = false
	game.intro_skipped = true
	game.profile.mission = 1
	game.profile.mode = "endless"
	game.start_run()
	await steps(10)
	var counts: Counters = game.counters
	expect(counts.heat == 0.0 and counts.fire_soldiers() == 0, "A night begins cold")
	game.phase = "wave"
	game.wave = 5
	counts.burnt(Counters.HEAT_FIRST + 1.0)
	expect(game.spawn_queue.has("cru_fire") and counts.sent, "Enough fire brings a fire soldier in the same round")
	counts.burnt(Counters.HEAT_EACH * 2.0)
	var next := counts.for_round(6)
	expect(next.size() == 3 and counts.heat < Counters.HEAT_EACH * 2.0, "The next round brings more of them (%d)" % next.size())
	var below := Vector3.INF
	for at: Variant in game.cabin.points.values():
		if at is Vector3 and game.cabin.level_of(at) == 2:
			below = at
			break
	expect(below != Vector3.INF, "There is a place in the cellar")
	game.player.global_position = below + Vector3(0, 0.1, 0)
	await steps(3)
	# (With the task of the story open that sends one down there.)
	game.mission.tasks.append({"kind": "drives", "state": "active", "items": []})
	counts.camped = 10.0
	counts.tick(5.0)
	game.mission.tasks.pop_back()
	expect(is_equal_approx(counts.camped, 15.0), "The time in the cellar is counted (%.1f)" % counts.camped)
	var came := false
	for i in range(12):
		counts.camped = Counters.CAMP_SECONDS
		counts.tick(0.1)
		if counts.camped < 0.0:
			came = true
			break
	var there := false
	for node in game.enemies.get_children():
		there = there or (node as Infected).kind == "juggernaut"
	expect(came and there, "Who camps down there gets a Juggernaut")
	# He finds the way down.
	var near := INF
	game.player.ward_left = 9999.0
	for i in range(60 * 75):
		await physics_frame
		game.player.ward_left = 9999.0
		for node in game.enemies.get_children():
			var one := node as Infected
			if one.kind == "juggernaut" and not one.dead and game.cabin.level_of(one.global_position) == 2:
				near = minf(near, one.global_position.distance_to(game.player.global_position))
		if near < 9.0:
			break
	expect(near < 9.0, "He comes down into the cellar (%.1f m)" % near)
	await snap("juggernaut_keller", 2)
