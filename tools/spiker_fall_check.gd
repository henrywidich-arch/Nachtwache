extends SceneTree
## How both looks of the Spiker fall: the own clip of the fall has to run into the loose body without a stop.
## Prints, for every fall, how high hips and head are and how fast they move, step by step, and fails if the body
## stands still for a moment before it has come to rest or jumps when it goes loose.
##   Godot --headless --fixed-fps 60 --path . -s res://tools/spiker_fall_check.gd [-- --long]
## Pictures, one every three steps (tools/godot_bg.ps1 -Render): -- --out=<folder>

const FALLS := {"spiker": ["spk_death_forward", "spk_death_side"], "spiker2": ["spk2_death_forward", "spk2_death_side"]}
var game: Node3D
var folder := ""
var long := false
var faults: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg == "--long":
			long = true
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
	game.sandbox.god = true
	game.sandbox.set_bare(true)
	if folder != "":
		DirAccess.make_dir_recursive_absolute(folder)
	for look in FALLS:
		for clip in FALLS[look]:
			await _fall(look, clip)
	print("FALLS %s" % ("OK" if faults.is_empty() else "FAILED: " + "; ".join(faults)))
	quit(0 if faults.is_empty() else 1)

func _fall(look: String, clip: String) -> void:
	game.sandbox.frozen = true
	var one: Infected = game.sandbox.spawn(look)[0]
	var model: InfectedVisual = one.model
	for i in range(20):
		await physics_frame
	model.config = model.config.duplicate()
	var eye: Camera3D
	if folder != "":
		eye = Camera3D.new()
		eye.fov = 45.0
		game.add_child(eye)
		eye.make_current()
		eye.global_position = one.global_position + Vector3(4.2, 1.5, -1.5)
		eye.look_at(one.global_position + Vector3(0, 0.6, 0))
	one.set_physics_process(true)
	one.dead = true
	one._retire()
	one.cue("die", [clip, false, one.facing() * -1.0, false, one.facing() * -2.0])
	var bones := [int(model.rig.pelvis.index), int(model.rig.head.index), int(model.rig.arms[0].fore.index), int(model.rig.arms[1].fore.index), int(model.rig.legs[0].shin.index), int(model.rig.legs[1].shin.index)]
	var was: Array = []
	var speeds: Array = []
	var heads: Array = []
	var went := -1
	var low := 9.0
	for i in range(240):
		await physics_frame
		if not is_instance_valid(one):
			break
		var now: Array = bones.map(func(b: int) -> Vector3: return model._bone_at(b))
		if not was.is_empty():
			var sum := 0.0
			for k in range(now.size()):
				sum += (now[k] as Vector3).distance_to(was[k]) * 60.0
			speeds.append(sum / now.size())
			heads.append((now[1] as Vector3).y - one.global_position.y)
		was = now
		if went < 0 and model.loose_body:
			went = speeds.size() - 1
		if long and i % 4 == 0:
			print("  %s t%.2f %s clip %.2f hips %.2f head %.2f speed %.2f" % [clip, i / 60.0, "LOOSE" if model.loose_body else "clip ", model.player.current_animation_position if model.player.is_playing() else -1.0, (now[0] as Vector3).y - one.global_position.y, (now[1] as Vector3).y - one.global_position.y, speeds[-1] if not speeds.is_empty() else 0.0])
		if folder != "" and i % 6 == 0 and i < 180:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(folder.path_join("%s_%02d.jpg" % [clip, i / 6]))
	low = heads.min()
	# The slowest tenth of a second around the change, against what moved just before.
	var before := 0.0
	var pause := 9.0
	var jump := 0.0
	if went > 8:
		for i in range(went - 8, went - 1):
			before += speeds[i] / 7.0
		for i in range(went - 6, mini(went + 6, speeds.size() - 6)):
			var mean := 0.0
			for k in range(6):
				mean += speeds[i + k] / 6.0
			pause = minf(pause, mean)
		for i in range(went - 1, went + 3):
			jump = maxf(jump, absf(speeds[i] - speeds[i - 1]))
	print("FALL %s: loose after %.2f s, speed before %.2f, slowest around it %.2f, biggest step %.2f m/s, head ends at %.2f" % [clip, went / 60.0, before, pause, jump, heads[-1]])
	if went < 0:
		faults.append("%s never goes loose" % clip)
	elif pause < 0.6:
		faults.append("%s stands still before it goes loose (%.2f m/s)" % [clip, pause])
	elif jump > 2.0:
		faults.append("%s jerks as it goes loose (%.2f m/s)" % [clip, jump])
	if heads[-1] > 0.55:
		faults.append("%s does not end on the floor (head at %.2f)" % [clip, heads[-1]])
	if is_instance_valid(eye):
		eye.queue_free()
	game.sandbox.clear()
	await physics_frame
