extends SceneTree
## The Spiker ("Stachler", Infected.TYPES.spiker) in the test room: it brings its own clips (blender_rig_spiker.py),
## close to the survivor it stops to threaten or watch and then strikes, it falls with its own falls, and now and
## then a plain infected of a horde comes as one (Game.horde_kind). Headless:
##   Godot --headless --fixed-fps 60 --path . -s res://tools/spiker_check.gd
## Pictures of every clip (windowed, tools/godot_bg.ps1 -Render):
##   Godot --path . --resolution 1600x900 -s res://tools/spiker_check.gd -- --out=<folder>

var game: Node3D
var folder := ""
## Which of the two looks (--look=spiker2), and what its clips are called.
var look := "spiker"
var pre := "spk_"
var eye: Camera3D
var faults: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _frames(count: int) -> void:
	for i in range(count):
		await process_frame

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg == "--look=spiker2":
			look = "spiker2"
			pre = "spk2_"
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 1
	game.start_run(true)
	for i in range(30):
		await physics_frame
	for mate: Teammate in game.team:
		mate.set_physics_process(false)
		mate.visible = false
	if folder != "":
		await _shots()
	else:
		await _behaviour()
		_horde()
	print("SPIKER %s" % ("OK" if faults.is_empty() else "FAILED: " + "; ".join(faults)))
	quit(0 if faults.is_empty() else 1)

func _behaviour() -> void:
	var room: Sandbox = game.sandbox
	var player: Survivor = game.player
	room.god = true
	var made: Array = room.spawn(look)
	if made.size() != 1:
		faults.append("the test room put no Spiker down")
		return
	var one: Infected = made[0]
	var library: Array = one.model.player.get_animation_list()
	for clip in InfectedVisual.SPIKER_CLIPS:
		if str(clip).begins_with(pre) and not library.has(clip):
			faults.append("clip %s missing" % clip)
	var run: Dictionary = one.model._clip(pre + "run")
	var walk: Dictionary = one.model._clip(pre + "walk")
	print("SPIKER body: %d bones, %d clips, walk %.2f / run %.2f (source measure), stride %.2f, eyes %s" % [one.model.skeleton.get_bone_count(), library.size(), float(walk.speed), float(run.speed), one.model.stride_scale, one.model.eyes != null])
	if one.model.skeleton.get_bone_count() < 50 or not run.loop or float(run.speed) <= float(walk.speed):
		faults.append("its own gaits are not as made")
	# It comes at the survivor; close by it poses before it strikes.
	var posed := ""
	var struck := ""
	var moved := 0.0
	var start := one.global_position
	for i in range(60 * 14):
		await physics_frame
		moved = maxf(moved, one.global_position.distance_to(start))
		if one.menace != "" and posed == "":
			posed = str(one.model.player.current_animation)
			print("SPIKER poses at %.1f m: %s (%.1f s)" % [Vector2(one.global_position.x - player.global_position.x, one.global_position.z - player.global_position.z).length(), posed, one.menace_left])
		if posed != "" and one.attack_clock >= 0.0 and struck == "":
			struck = str(one.model.player.current_animation)
			print("SPIKER strikes with %s after %.1f s" % [struck, i / 60.0])
			break
	if posed not in [pre + "threat", pre + "watch"]:
		faults.append("it did not pose before its prey (%s, came %.1f m)" % [posed, moved])
	if not struck.begins_with(pre):
		faults.append("it did not strike with its own blows afterwards (%s)" % struck)
	# A hit breaks a pose off at once.
	one.menace_wait = 0.0
	player.global_position = one.global_position + one.facing() * 5.5
	var broke := false
	for i in range(60 * 6):
		await physics_frame
		if one.menace != "":
			one.receive_hit(5.0, -one.facing(), false, null)
			for k in range(3):
				await physics_frame
			broke = one.menace == ""
			break
	if not broke:
		faults.append("a hit did not break the pose off")
	one.receive_hit(99999.0, -one.facing(), false, null)
	await physics_frame
	var fell := str(one.model.player.current_animation)
	print("SPIKER falls: %s, loose %s" % [fell, one.model.loose_body])
	if not one.dead or not (fell.contains("death") or one.model.loose_body):
		faults.append("it did not fall its own way (%s)" % fell)

func _horde() -> void:
	game.check_mode = false
	game.wave = 1
	var early := 0
	for i in range(500):
		early += 1 if game.horde_kind("mauler") == "spiker" else 0
	game.wave = 5
	var got := 0
	for i in range(4000):
		got += 1 if game.horde_kind("mauler") == "spiker" else 0
	var others: bool = game.horde_kind("striker") == "striker"
	game.check_mode = true
	print("SPIKER horde: round 1 %d of 500, round 5 %d of 4000" % [early, got])
	if early != 0 or got < 150 or got > 350 or not others:
		faults.append("the horde share is off (%d, %d)" % [early, got])

func _shots() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var room: Sandbox = game.sandbox
	room.set_bare(true)
	game.player.set_physics_process(false)
	room.frozen = true
	var made: Array = room.spawn(look)
	if made.is_empty():
		faults.append("no Spiker")
		return
	var one: Infected = made[0]
	one.set_physics_process(false)
	one.model.rotation.y = 0.0
	eye = Camera3D.new()
	eye.fov = 40.0
	game.add_child(eye)
	eye.make_current()
	var at := one.global_position
	var model: InfectedVisual = one.model
	# Each: name, what to do, seconds to let it run, speed for the gait, camera side.
	var takes := [
		["idle", "", 0.8, 0.0, 0.1], ["walk", "", 0.5, 1.0, 0.5], ["run", "", 0.3, 3.6, 0.5],
		["threat", "spk_threat", 0.85, 0.0, 0.35], ["threat_scream", "spk_threat", 2.1, 0.0, 0.3], ["watch", "spk_watch", 1.0, 0.0, 0.4],
		["slash", "spk_slash", 0.42, 0.0, 0.3], ["lunge", "spk_lunge", 0.52, 0.0, 0.5],
		["death_forward", "spk_death_forward", 2.2, 0.0, 0.8], ["death_side", "spk_death_side", 2.2, 0.0, 0.5]
	]
	for take in takes:
		model.dying = false
		model.state = "move"
		model.busy_left = 0.0
		model.gait = ""
		var clip := str(take[1]).replace("spk_", pre)
		if clip.contains("death"):
			model.die(clip)
			model.player.speed_scale = 1.0
		elif clip in [pre + "slash", pre + "lunge"]:
			model.attack(1.2, float(model._clip(clip).strike), clip)
			model.player.speed_scale = 1.0
		elif clip != "":
			model.menace(clip, 30.0)
		var steps := int(float(take[2]) * 60.0)
		for i in range(steps):
			model.animate(1.0 / 60.0, float(take[3]))
		var side: float = take[4]
		var toward := Vector3(sin(side * PI), 0, -cos(side * PI))
		eye.global_position = at + toward * 4.2 + Vector3(0, 1.3, 0)
		eye.look_at(at + Vector3(0, 0.95 if not clip.contains("death") else 0.3, 0))
		await _frames(4)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("%s_%s.png" % [look, take[0]]))
		print("saved ", take[0])
		model.player.stop()
