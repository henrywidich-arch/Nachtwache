extends SceneTree
## The combine harvester in a co-op match: two game worlds with real RPC serialization over
## the in-memory link of tools/coop_memory_check.gd. The guest must see it drive, see the
## same things broken, be caught by its reel, and see it die.
##   Godot --headless --path . -s res://tools/harvester_coop_check.gd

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
		print("HARVESTER_COOP_RESULT: timeout")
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
	var here := FarmWreckage.of(host)
	var there := FarmWreckage.of(guest)
	var same := here.things.size() == there.things.size()
	for i in range(mini(here.things.size(), there.things.size())):
		same = same and here.things[i].kind == there.things[i].kind and (here.things[i].at as Vector3).distance_to(there.things[i].at) < 0.05
	_expect(same, "both farms count the same things (%d / %d)" % [here.things.size(), there.things.size()])
	var one := host.spawn_enemy("harvester") as Harvester
	await _wait(0.5)
	var copy: Harvester = null
	for node in guest.enemies.get_children():
		if node is Harvester:
			copy = node
	_expect(copy != null, "the guest has a copy of it")
	if copy == null:
		quit(1)
		return
	var from := copy.global_position
	var most := 0.0
	for i in range(80):
		host.player.health = 100.0
		guest.player.health = 100.0
		await _wait(0.1)
		most = maxf(most, copy.global_position.distance_to(one.global_position))
	_expect(copy.global_position.distance_to(from) > 8.0 and most < 4.0, "the copy drives along (at most %.1f m behind)" % most)
	_expect(copy._body().reel_rate > 0.2, "its reel turns")
	one.cue("smash", [3, Vector3(4, 0, 0), 1.0])
	await _wait(0.3)
	_expect(here.things[3].gone and there.things[3].gone, "what breaks, breaks on both sides")
	var wall := -1
	for i in range(here.things.size()):
		if here.things[i].kind == "wall":
			wall = i
	one.cue("smash", [wall, Vector3(0, 0, -6), 0.0])
	await _wait(0.3)
	_expect(there.things[wall].gone and (there.things[wall].wreck[0] as Node3D).visible, "a rammed wall is broken on both sides")
	one.cue("fire", [one.global_position + Vector3(12, 0, 12), 1.2])
	await _wait(0.4)
	_expect(guest.ordnance.get_children().any(func(n: Node) -> bool: return n is HarvesterShell), "the guest sees the grenade")
	guest.player.global_position = one.global_position + one.facing() * 5.0
	for i in range(20):
		guest.player.global_position = one.global_position + one.facing() * 5.0
		await _wait(0.1)
	_expect(one.mown > 0 and guest.player.health <= 1.0, "the reel takes the guest down (%.0f)" % guest.player.health)
	one.receive_hit(1.0e6, Vector3.FORWARD, false)
	await _wait(5.0)
	_expect(one.blown_up and is_instance_valid(copy) and copy.dead and copy.blown_up, "it dies and blows up on both sides")
	print("HARVESTER_COOP_RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
