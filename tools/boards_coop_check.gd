extends SceneTree
## The boards of the farmhouse (FarmBoards) in a co-op match, over the in-memory link of
## tools/coop_memory_check.gd: both see the same boards go and come, whoever works on them.
##   Godot --headless --path . -s res://tools/boards_coop_check.gd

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
		print("BOARDS_COOP_RESULT: timeout")
		quit(2))
	var host: Node3D = games[0]
	var guest: Node3D = games[1]
	var deadline := Time.get_ticks_msec() + 30000
	while not host.net.matched() and Time.get_ticks_msec() < deadline:
		await _wait(0.05)
	_expect(host.net.matched(), "both connect")
	host.net.broadcast_lobby()
	await _wait(0.3)
	for game in games:
		game.story_in_checks = true
		game.intro_skipped = true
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
	var ours: FarmBoards = host.boards
	var theirs: FarmBoards = guest.boards
	var hall := ours.slot_of("wing_hall")
	_expect(host.cabin.is_locked("wing") and guest.cabin.is_locked("wing") and theirs.count(hall) == 9, "the house is boarded up on both sides")
	var tool_spot: Vector3 = host.mission._spot([],12,2)+Vector3.UP*0.42
	ours._emit("tool_at",[tool_spot])
	await _wait(0.25)
	_expect(theirs.tool_at.is_equal_approx(tool_spot) and theirs.bench.global_position.is_equal_approx(tool_spot),"the guest sees the same field tools")
	theirs._ask("tool", [])
	await _wait(0.3)
	_expect(ours.has_tool and theirs.has_tool, "the guest takes the tool for both")
	theirs._ask("pry", [hall, theirs._outer(hall)])
	await _wait(0.3)
	_expect(ours.count(hall) == 9, "no board comes off before its time")
	host.story.round_over(1)
	await _wait(1.2)
	_expect(theirs.loose.has("wing"), "the nails are loose for both")
	for i in range(8):
		(theirs if i % 2 == 0 else ours)._ask("pry", [hall, ours._outer(hall)])
		await _wait(0.15)
	_expect(ours.count(hall) == 1 and theirs.count(hall) == 1 and theirs.stock > 0 and ours.stock > 0, "both prise boards off (%d / %d left, %d / %d in hand)" % [ours.count(hall), theirs.count(hall), ours.stock, theirs.stock])
	theirs._ask("pry", [hall, theirs._outer(hall)])
	await _wait(0.4)
	_expect(not host.cabin.is_locked("wing") and not guest.cabin.is_locked("wing"), "the wing is open for both")
	_expect(theirs.count(ours.slot_of("wing_side")) == 8 and theirs.body_on("wing_side"), "the side door is still boarded up at the guest")
	var front := ours.slot_of("front")
	theirs.stock = 3
	for index in range(3):
		theirs._ask("nail", [front, index])
		await _wait(0.15)
	_expect(ours.count(front) == 3 and theirs.count(front) == 3 and ours.body_on("front") and theirs.body_on("front") and theirs.stock == 0, "the guest nails the front door shut for both")
	theirs._ask("nail", [front, 1])
	await _wait(0.3)
	_expect(ours.count(front) == 3, "a place that is taken stays taken")
	ours.strike(front, 30.0, Vector3(0, 0, 11))
	await _wait(0.3)
	_expect(ours.count(front) == 2 and theirs.count(front) == 2, "a board the infected break is broken for both")
	theirs._strip(front)
	theirs.has_tool = false
	host.net.send_planks("state", ours.export_state())
	await _wait(0.3)
	_expect(theirs.count(front) == 2 and theirs.has_tool, "the whole state can be sent again")
	ours._emit("loosen",["upper",ours.slot_of("stairs"),3])
	await _wait(0.25)
	_expect(theirs.count(theirs.slot_of("stairs"))==3 and ours.count(ours.slot_of("stairs"))==3,"partial stair barricade for both")
	ours._emit("loosen",["upper",ours.slot_of("outer_gate"),0])
	await _wait(0.25)
	_expect(not host.cabin.is_locked("upper") and not guest.cabin.is_locked("upper"),"outer gate already open on both peers")
	ours._emit("adler",[Vector3(1,0,15)])
	await _wait(0.4)
	_expect(host.weapon_finds.armoury_at==guest.weapon_finds.armoury_at and guest.weapon_finds.pending[0][0]=="adler","personal Adler choice at shared case")
	# Finish the loose-board tweens before shutting down the two scenes.
	await _wait(1.0)
	for peer in peers:
		peer.other = null
	print("BOARDS_COOP_RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
