extends SceneTree
## The mutants and the mycelium in a co-op match, over the in-memory link of
## tools/coop_memory_check.gd: what the host's do must be seen and felt at the guest.
##   Godot --headless --path . -s res://tools/mutants_coop_check.gd

const PeerScript = preload("res://tools/memory_peer.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS: " if ok else "FAIL: ") + what)

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _run() -> void:
	set_meta("coop_memory_check", true)
	var games: Array = []
	var peers := [PeerScript.new(1), PeerScript.new(2)]
	peers[0].other = peers[1]
	peers[1].other = peers[0]
	for index in range(2):
		var viewport := SubViewport.new()
		viewport.name = "Host" if index == 0 else "Guest"
		viewport.own_world_3d = true
		viewport.size = Vector2i(640, 360)
		root.add_child(viewport)
		var api := SceneMultiplayer.new()
		set_multiplayer(api, viewport.get_path())
		var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
		game.check_mode = true
		viewport.add_child(game)
		game.team_enabled = false
		game.hive.seed_wanted = -1
		game.profile.mission = 1
		game.profile.skin = "main"
		game.net.hosting = index == 0
		game.net.joined = index == 1
		api.multiplayer_peer = peers[index]
		games.append(game)
	create_timer(240.0).timeout.connect(func() -> void:
		print("MUTANTS_COOP_RESULT: timeout")
		quit(2))
	var host: Node3D = games[0]
	var guest: Node3D = games[1]
	var deadline := Time.get_ticks_msec() + 30000
	while not host.net.matched() and Time.get_ticks_msec() < deadline:
		await _wait(0.05)
	_expect(host.net.matched(), "both connect")
	host.net.broadcast_lobby()
	await _wait(0.3)
	host.start_run()
	deadline = Time.get_ticks_msec() + 30000
	while guest.state == "menu" and Time.get_ticks_msec() < deadline:
		await _wait(0.1)
	_expect(guest.state != "menu", "the guest's night starts (%s)" % guest.state)
	await _wait(1.0)
	for game in games:
		game.player.set_physics_process(false)
	host.player.global_position = Vector3(0, 0.1, 18)
	guest.player.global_position = Vector3(1.5, 0.1, 18)
	for kind: String in Mutant.KINDS:
		var sent: Infected = host.spawn_enemy(kind, "", Vector3(-4, 0, 30))
		await _wait(0.4)
		var copy := _copy(guest, sent)
		_expect(copy != null and copy is Mutant and copy.model is MutantVisual, "the guest sees " + kind)
		if copy == null:
			continue
		match kind:
			"aberration":
				sent.cue("act", ["lash", 2.2])
				await _wait(0.6)
				sent.cue("lash", [Vector3(-4, 1.1, 24)])
				await _wait(0.32)
				_expect((copy.model as MutantVisual).arm_share() > 2.0, "its arm stretches at the guest (%.1f)" % (copy.model as MutantVisual).arm_share())
				await _wait(1.0)
				_expect((copy.model as MutantVisual).arm_share() < 1.3, "and comes back")
			"riplasher":
				var seen := false
				for i in range(60):
					await _wait(0.1)
					seen = seen or ((sent as Mutant).veiled and (copy as Mutant).veiled and copy.model.mesh_instance.transparency > 0.6)
				_expect(seen, "it is veiled at the guest")
			"amalgam":
				sent._begin_attack("punch", sent.spec.attack_time, sent.spec.strike_at, sent.spec.reach, sent.spec.damage)
				await _wait(0.2)
				_expect(copy.model.player.current_animation == "punch" and is_equal_approx(sent.strike_time, 0.44), "the guest sees the Amalgam punch")
				sent.cue("spit", [sent.mouth(), guest.player.global_position, 0.6])
				await _wait(1.2)
				_expect(ProwlerPool.pools.any(func(p: ProwlerPool) -> bool: return p.game == guest), "the acid lies at the guest too")
			"stitchborn":
				sent.cue("climb", [true])
				await _wait(0.3)
				_expect(copy.model.player.current_animation == "sti_climb", "it climbs at the guest")
				sent.cue("climb", [false])
		sent.receive_hit(1.0e6, Vector3.BACK)
		await _wait(0.8)
		_expect(not is_instance_valid(copy) or copy.dead, kind + " dies at the guest too")
	var plain: Infected = host.spawn_enemy("mauler", "", Vector3(-4, 0, 30))
	await _wait(0.4)
	plain.infest()
	await _wait(0.3)
	_expect(_copy(guest, plain) != null and _copy(guest, plain).infested, "an infested one is seen so")
	host.boards._build()
	var id: int = host.mycelium.grow_door(host.boards.slot_of("front"))
	host.mycelium.grow_floor(Vector3(0, 0, 4))
	await _wait(1.6)
	_expect(guest.mycelium.patches.size() == 2 and host.mycelium.patches.size() == 2, "mycelium grows on both sides")
	_expect((guest.mycelium.patches[id].body as StaticBody3D).collision_layer & Mycelium.WALL != 0, "it bars the guest's way")
	guest.mycelium.hurt(id, 60.0)
	await _wait(0.3)
	_expect(is_equal_approx(float(host.mycelium.patches[id].health), 70.0) and is_equal_approx(float(guest.mycelium.patches[id].health), 70.0), "the guest's blow tells on both")
	guest.mycelium.hurt(id, 100.0)
	await _wait(0.3)
	_expect(not host.mycelium.patches.has(id) and not guest.mycelium.patches.has(id), "and he tears it")
	guest.mycelium.clear()
	host.net.send_mycelium("state", host.mycelium.export_state())
	await _wait(0.3)
	_expect(guest.mycelium.patches.size() == 1, "a late guest gets what stands")
	for peer in peers:
		peer.other = null
	print("MUTANTS_COOP_RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _copy(guest: Node3D, sent: Infected) -> Infected:
	for node in guest.enemies.get_children():
		if node is Infected and (node as Infected).net_id == sent.net_id:
			return node
	return null
