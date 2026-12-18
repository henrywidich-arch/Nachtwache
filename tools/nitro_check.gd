extends SceneTree
## The double rifle's burning bullets (WEAPONS.nitro: burning, blow, ricochet): they go
## through a row, set alight whoever they strike, throw back whoever still stands, and
## glance off a wall and off a shield to the next body, which no shot strikes twice.
##   Godot --headless --fixed-fps 60 --path . -s res://tools/nitro_check.gd
## Pictures (tools/godot_bg.ps1 -Render): -s res://tools/nitro_check.gd -- --out=<folder>

const STAND := Vector3(0, 0.05, 20)
var game: Node3D
var player: Survivor
var wall: StaticBody3D
var folder := ""
var faults: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _expect(ok: bool, text: String) -> void:
	print("%s: %s" % ["PASS" if ok else "FAIL", text])
	if not ok:
		faults.append(text)

func _steps(count: int) -> void:
	for i in range(count):
		await physics_frame

func _foe(kind: String, at: Vector3) -> Infected:
	var foe: Infected = game.spawn_enemy(kind)
	foe.set_physics_process(false)
	foe.global_position = at
	foe.look_at(Vector3(STAND.x, at.y, STAND.z), Vector3.UP, true)
	return foe

func _clear() -> void:
	for node in game.enemies.get_children():
		node.free()
	game.alive_count = 0
	game.fx.clear()
	player.health = 100.0

func _fire(at: Vector3) -> void:
	player.global_position = STAND
	player.velocity = Vector3.ZERO
	player.rotation = Vector3(0, PI, 0)
	player.camera.look_at(at)
	player.ammo = 2
	player.shot_cooldown = 0.0
	player.reload_left = 0.0
	player.trigger_held = false
	player.shoot()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	game.profile.mission = 1
	game.team_enabled = false
	game.intro_skipped = true
	game.start_run()
	game.set_process(false)
	player = game.player
	player.unlock("nitro")
	player.equip_weapon("nitro", true)
	player.set_physics_process(false)
	_clear()
	# A wall of its own, nine metres ahead.
	wall = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 4, 0.3)
	shape.shape = box
	wall.add_child(shape)
	var look := MeshInstance3D.new()
	var body := BoxMesh.new()
	body.size = box.size
	look.mesh = body
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.16, 0.14, 0.13)
	look.material_override = paint
	wall.add_child(look)
	game.add_child(wall)
	wall.global_position = Vector3(0, 2, 29)
	await _steps(5)
	if folder != "":
		await _shots()
		quit()
		return
	# --- through a row; the wall behind it sends the bullet on to one who stands aside
	var row: Array[Infected] = []
	for i in range(3):
		row.append(_foe("mauler", Vector3(0, 0.05, 24.0 + i * 1.3)))
	var aside := _foe("mauler", Vector3(-2.5, 0.05, 23.5))
	var all: Array[Infected] = row.duplicate()
	all.append(aside)
	for foe in all:
		foe.max_health = 5000.0
		foe.health = 5000.0
	await _steps(3)
	_fire(Vector3(0, 1.2, 24.0))
	var lost: Array = all.map(func(foe: Infected) -> int: return int(round(5000.0 - foe.health)))
	print("damage row and aside: ", lost)
	_expect(lost == [475, 356, 267, 0], "base damage and limited chain")
	_expect(all.all(func(foe: Infected) -> bool: return foe.burn_left <= 0.0), "no fire before upgrades")
	player.raise("nitro", "damage")
	player.raise("nitro", "damage")
	player.raise("nitro", "damage")
	row.pop_back().free()
	await _steps(3)
	_fire(Vector3(0, 1.2, 24.0))
	_expect(aside.health < 5000.0, "wall effect")
	_expect(row[0].burn_left >= 3.9 and aside.burn_left >= 3.9, "tier III fire")
	_expect(row[0].knock.length() > 3.0, "who still stands is thrown back (%.1f m/s)" % row[0].knock.length())
	var before := row[0].health
	row[0].set_physics_process(true)
	await _steps(330)
	_expect(before - row[0].health > 60.0 and row[0].burn_left <= 0.0, "the fire takes another %d and goes out" % int(before - row[0].health))
	# --- killed in flames
	_clear()
	await _steps(3)
	var weak := _foe("mauler", Vector3(0, 0.05, 25))
	await _steps(3)
	_fire(Vector3(0, 1.2, 25))
	_expect(weak.dead and weak.flames != null and weak.flames.emitting, "whoever it kills falls in flames")
	# --- a shield: no harm to the bearer, the bullet rings off to another
	_clear()
	await _steps(3)
	var bearer := _foe("cru_shield", Vector3(0, 0.05, 25))
	var other := _foe("mauler", Vector3(2.0, 0.05, 22.5))
	other.max_health = 5000.0
	other.health = 5000.0
	await _steps(3)
	var whole := bearer.health
	_fire(Vector3(0, 1.1, 25))
	_expect(bearer.blocks(Vector3.BACK) and bearer.health == whole and bearer.burn_left <= 0.0, "a shield still stops it")
	_expect(other.health < 5000.0, "it glances off the shield to another (%d)" % int(5000.0 - other.health))
	# --- nobody near, the floor, the sky: nothing happens
	_clear()
	await _steps(3)
	_fire(Vector3(0, 0, 23))
	_fire(Vector3(0, 30, 24))
	await _steps(90)
	_expect(player.health == 100.0, "a bullet that glances off spares the shooter")
	print("NITRO %s" % ("OK" if faults.is_empty() else "FAILED: " + "; ".join(faults)))
	quit(0 if faults.is_empty() else 1)

func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(file))

func _shots() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	game.hud.banner_left = 0
	game.hud.radio_left = 0
	for i in range(3):
		_foe("mauler", Vector3(-0.2 + i * 0.2, 0.05, 25.0 + i * 1.2))
	_foe("mauler", Vector3(-2.6, 0.05, 25.5))
	await _steps(60)
	player.set_physics_process(true)
	_fire(Vector3(0, 1.2, 25.0))
	for foe in game.enemies.get_children():
		foe.set_physics_process(true)
	for i in range(8):
		await process_frame
		await _save("nitro_%d.png" % i)
		await _steps(4)
	print("NITRO PICTURES")
