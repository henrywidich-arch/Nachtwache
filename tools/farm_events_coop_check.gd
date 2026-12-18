extends SceneTree
## The events of the farm (FarmEvents) in a co-op match, over the in-memory link of
## tools/coop_memory_check.gd: the guest must see the same crash at the same place, the same
## burning barn and the same enemies, and each lamp of the harvester that is shot out.
##   Godot --headless --path . -s res://tools/farm_events_coop_check.gd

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
		print("FARM_EVENTS_COOP_RESULT: timeout")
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
	_expect(host.farm_events.begin("heli"), "the crash begins at the host")
	await _wait(0.4)
	_expect(not guest.farm_events.crash.is_empty() and (guest.farm_events.crash.at as Vector3).distance_to(host.farm_events.crash.at) < 0.01 and absf(float(guest.farm_events.crash.yaw) - float(host.farm_events.crash.yaw)) < 0.01, "the guest sees it come down at the same place")
	_expect(not guest.farm_events.begin("bear"), "the guest begins nothing himself")
	await _wait(11.0)
	_expect(guest.farm_events.crash_clock < 0.0 and guest.farm_events.patches.size() == host.farm_events.patches.size() and guest.farm_events.patches.size() >= 3, "it burns on both sides (%d / %d)" % [host.farm_events.patches.size(), guest.farm_events.patches.size()])
	_expect(host.pickups.get_child_count() >= 5 and guest.pickups.get_child_count() == host.pickups.get_child_count(), "both find the loot (%d / %d)" % [host.pickups.get_child_count(), guest.pickups.get_child_count()])
	host.farm_events.begin("barn")
	await _wait(0.5)
	_expect(guest.farm_events.happened.has("barn"), "the barn burns for the guest too")
	for kind: String in ["fire_zombie", "bear", "bio_beast", "bio_brute", "shambler"]:
		var sent: Infected = host.spawn_enemy(kind, "", Vector3(-4, 0, 34))
		await _wait(0.5)
		var copy: Infected = null
		for node in guest.enemies.get_children():
			if node is Infected and (node as Infected).kind == kind and not (node as Infected).dead:
				copy = node
		_expect(copy != null and copy.model.get_script() == sent.model.get_script(), "the guest sees " + kind)
		if copy == null:
			continue
		if kind == "fire_zombie":
			_expect(copy.flames != null and copy.flames.emitting, "it burns at the guest too")
		if kind == "bear":
			_expect(guest.boss == copy, "its bar stands at the guest too")
		await _wait(1.0)
		sent.receive_hit(1.0e6, Vector3.BACK)
		await _wait(0.6)
		_expect(not is_instance_valid(copy) or copy.dead, kind + " dies at the guest too")
	var one := host.spawn_enemy("harvester") as Harvester
	await _wait(0.5)
	var machine: Harvester = null
	for node in guest.enemies.get_children():
		if node is Harvester:
			machine = node
	one.head_struck(true, one._body().lamp_position(0))
	one.hide_share(one._body().lamp_position(0))
	await _wait(0.4)
	_expect(bool(one._body().lamp_dead[0]) and bool(machine._body().lamp_dead[0]), "a lamp the host shoots is out at the guest")
	machine.head_struck(true, machine._body().lamp_position(1))
	machine.hide_share(machine._body().lamp_position(1))
	await _wait(0.4)
	_expect(bool(one._body().lamp_dead[1]) and bool(machine._body().lamp_dead[1]), "a lamp the guest shoots is out at the host")
	print("FARM_EVENTS_COOP_RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
