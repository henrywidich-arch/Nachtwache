extends SceneTree
## On the hidden desktop with --out=<dir>, optionally --film for a frame sequence.
var out := ""
var film := false
var faults := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg == "--film":
			film = true
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	if not ok:
		faults += 1

func snap(id: String) -> void:
	if out == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(id + ".png"))

func run() -> void:
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.rewards.stored = false
	game.profile.mission = 1
	game.start_run(true)
	for i in 5:
		await process_frame
	var room: Sandbox = game.sandbox
	room.frozen = true
	game.hud.show_menu("test")
	for i in 4:
		await process_frame
	await snap("compare_menu")
	game.hud.hide_menu()
	var pair := room.spawn("boner_pair")
	check(pair.size() == 2, "pair")
	if pair.size() != 2:
		quit(1)
		return
	var a: MutantVisual = pair[0].model
	var b: MutantVisual = pair[1].model
	check(a.comparison == null and b.comparison != null, "isolated poses")
	check(pair[0].health == pair[1].health and pair[0].kind == pair[1].kind, "identical stats")
	print("leg zero ", b.skeleton.get_bone_name(b.rig.legs[0].thigh.index))
	room.set_physics_process(false)
	game.hud.play_ui.hide()
	var cam := Camera3D.new()
	game.add_child(cam)
	cam.fov = 40
	game.cabin.environment.tonemap_exposure *= 0.66
	cam.current = true
	cam.cull_mask = 1
	var center: Vector3 = (pair[0].global_position + pair[1].global_position) * 0.5
	center.y -= 0.08
	var front: Vector3 = game.player.global_position - center
	front.y = 0.0
	front = front.normalized()
	var right := front.cross(Vector3.UP) * -1
	for i in 2:
		pair[i].global_position = center + right * (i * 2.10 - 1.05)
		pair[i].model.rotation.y = atan2(-front.x,-front.z)
		pair[i].model.wake()
	var dt := 1.0 / 24.0
	var drift := Vector3.ZERO
	for frame in range(168):
		var speed := 1.35 if frame >= 36 and frame < 110 else 0.0
		if frame == 110:
			for m: MutantVisual in [a,b]:
				m.attack(1.55,0.85,"bon_cleave")
		drift += front * speed * dt
		for enemy: Infected in pair:
			enemy.global_position += front * speed * dt
			enemy.model.animate(dt,speed)
		cam.look_at_from_position(center + drift + front * 3.95 + Vector3.UP*1.35, center + drift + Vector3.UP*1.13)
		if frame == 70:
			for leg in b.rig.legs:
				print("ankle ", b.skeleton.get_bone_global_pose(leg.foot.index).origin)
			check(b.comparison.walking > 0.99 and b.skeleton.get_bone_global_pose(b.rig.head.index).origin.is_finite(), "stride")
		if film or frame in [31,70,126,133]:
			await process_frame
			await snap("ab%03d"%frame)
	room.clear()
	await process_frame
	var single := room.spawn("boner_b")
	check(single.size() == 1 and single[0].model.comparison != null, "single B")
	room.clear()
	await process_frame
	var old := room.spawn("boner")
	check(old.size() == 1 and old[0].model.comparison == null, "original after B")
	print("COMPARE faults ",faults)
	quit(1 if faults else 0)
