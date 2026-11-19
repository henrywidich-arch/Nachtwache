extends AreaPuzzle
## (v0.95, Henry) The research cascade: a strange unit is in it before the squad, here to
## carry something off. Its men take more than the C.R.U. and each has a small bar over his
## head. They have to be beaten; and a face scanner lies somewhere on the terraces - taken
## to one of their dead (they stay where they fall), it reads his face for Coleman, who
## wants to know who they are.
##   step 0  beat the unit (the scanner may be found meanwhile)
##   step 1  scan the face of one of the dead

## Where the unit stands when the squad comes in (local), and what each of them is.
const POSTS := [Vector3(34.5, 0, 35.5), Vector3(57.5, 0, 56.0), Vector3(46.0, 4.2, 44.0), Vector3(21.5, 8.4, 58.0), Vector3(71.0, 8.4, 22.0)]
const UNIT_KINDS := ["cru_elite", "cru_assault", "cru_elite", "cru_assault", "cru_marksman"]
## Which soldier skins stand in for the unit's own until it has one.
const LOOKS := ["cruelite", "cru_heavy", "cruelite", "cru_lead", "cru_heavy"]
## How much more each of them takes than a C.R.U. soldier of his kind.
const TOUGHER := 1.8
## Where the scanner may lie (local), and seconds a scan takes.
const SCANNERS := [Vector3(14.2, 12.6, 42.0), Vector3(71.0, 8.4, 30.0), Vector3(21.5, 4.2, 30.0)]
const SCAN_SECONDS := 4.0
const BAR_SIZE := Vector2i(64, 7)

var unit: Array[Infected] = []
var bars: Dictionary = {}
var scanner_at := Vector3.ZERO
var scanner: Node3D
var has_scanner := false
var scan := 0.0
var scanned_at := Vector3.INF
var spawned := false

func detail() -> String:
	return "Eine fremde Einheit plündert die Kaskade  ·  sie besiegen und einen Toten mit dem Gesichtsscanner erfassen"

func build() -> void:
	var seed_value := absi(hash(str(piece.get("id", ""))))
	var pick: Vector3 = SCANNERS[seed_value % SCANNERS.size()]
	scanner_at = floor_at(p(pick.x, pick.y, pick.z))
	_lay_scanner()

## A case on a bench with the scanner in it: a grip with a screen and a lens.
func _lay_scanner() -> void:
	var bench := stand(scanner_at, scanner_at + Vector3(0, 0, 1), "Scanner_Tisch")
	box(bench, Vector3(0, 0.78, 0), Vector3(1.2, 0.05, 0.6), mat(Color("d6dcdc"), 0.0, 0.4, 0.4))
	for x in [-0.55, 0.55]:
		box(bench, Vector3(x, 0.39, 0), Vector3(0.05, 0.78, 0.55), mat(Color("8a9399"), 0.0, 0.4, 0.8))
	box(bench, Vector3(0, 0.86, 0), Vector3(0.5, 0.1, 0.34), mat(Color("1d2226"), 0.0, 0.6, 0.3))
	scanner = Node3D.new()
	scanner.name = "Gesichtsscanner"
	bench.add_child(scanner)
	scanner.position = Vector3(0, 0.94, 0)
	box(scanner, Vector3(0, 0, 0), Vector3(0.16, 0.05, 0.24), mat(Color("2a3036"), 0.0, 0.4, 0.6))
	box(scanner, Vector3(0, 0.03, 0.02), Vector3(0.12, 0.01, 0.12), mat(Color("4af0ff"), 2.4))
	cyl(scanner, Vector3(0, 0.0, -0.13), 0.03, 0.04, mat(Color("ff4040"), 3.0), Vector3(PI * 0.5, 0, 0))
	lamp(scanner, Vector3(0, 0.3, 0.1), Color("4af0ff"), 0.6, 2.4)

## The unit, on its posts: tougher than the C.R.U., a bar over each.
func _spawn_unit() -> void:
	spawned = true
	for k in range(POSTS.size()):
		var spot := floor_at(p((POSTS[k] as Vector3).x, (POSTS[k] as Vector3).y, (POSTS[k] as Vector3).z))
		var man: Infected = game.spawn_enemy(str(UNIT_KINDS[k]), str(LOOKS[k]))
		if not is_instance_valid(man):
			continue
		man.position = spot + Vector3(0, 0.08, 0)
		man.max_health *= TOUGHER
		man.health = man.max_health
		man.set_meta("keep_body", true)
		man.add_to_group("fremde_einheit")
		unit.append(man)
		_bar(man)

## A small bar over his head: red for what he has left.
func _bar(man: Infected) -> void:
	var sprite := Sprite3D.new()
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.no_depth_test = false
	sprite.pixel_size = 0.0105
	sprite.shaded = false
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.position = Vector3(0, float(man.spec.get("height", 1.8)) + 0.38, 0)
	sprite.visibility_range_end = 40.0
	man.add_child(sprite)
	var image := Image.create(BAR_SIZE.x, BAR_SIZE.y, false, Image.FORMAT_RGBA8)
	var texture := ImageTexture.create_from_image(image)
	sprite.texture = texture
	bars[man] = {"sprite": sprite, "image": image, "texture": texture, "shown": -1}
	_paint(man)

func _paint(man: Infected) -> void:
	var bar: Dictionary = bars[man]
	var share := clampf(man.health / maxf(1.0, man.max_health), 0.0, 1.0)
	var filled := int(round(share * (BAR_SIZE.x - 2)))
	if filled == int(bar.shown):
		return
	bar.shown = filled
	var image: Image = bar.image
	image.fill(Color(0.05, 0.05, 0.06, 0.85))
	image.fill_rect(Rect2i(1, 1, BAR_SIZE.x - 2, BAR_SIZE.y - 2), Color(0.25, 0.04, 0.04, 0.9))
	if filled > 0:
		image.fill_rect(Rect2i(1, 1, filled, BAR_SIZE.y - 2), Color("ff4a3a"))
	(bar.texture as ImageTexture).update(image)

# ---------------------------------------------------------------- every frame

func tick(delta: float) -> void:
	if not spawned:
		_spawn_unit()
	for man: Infected in unit:
		if not bars.has(man):
			continue
		if not is_instance_valid(man) or man.dead:
			if is_instance_valid(man) and is_instance_valid(bars[man].sprite):
				(bars[man].sprite as Node).queue_free()
			bars.erase(man)
			continue
		_paint(man)
	if step == 0 and _alive() == 0:
		step = 1
		game.sounds.play_sound("clear")
		game.hud.announce("EINHEIT BESIEGT", "Wer sind die? Mit dem Gesichtsscanner einen der Toten erfassen." if not has_scanner else "Jetzt einen der Toten scannen.", 4.0)
	if step == 1 and scan > 0.0:
		var body := _body_near(game.player.global_position)
		if body == null:
			scan = 0.0
		else:
			scan += delta
			if fmod(scan, 0.4) < delta:
				game.sounds.play_at("beep", body.global_position + Vector3(0, 0.5, 0), -6.0, 1.4)
			if scan >= SCAN_SECONDS:
				scanned_at = body.global_position
				puff(body.global_position + Vector3(0, 0.4, 0), Color("4af0ff"), 30, 1.6, 0.9)
				game.hud.announce("SCAN GESENDET", "Coleman bekommt die Daten.", 3.0)
				solved = true

func _alive() -> int:
	return unit.filter(func(man: Infected) -> bool: return is_instance_valid(man) and not man.dead).size()

## A dead man of the unit within reach of `at`, or null.
func _body_near(at: Vector3) -> Infected:
	for man: Infected in unit:
		if is_instance_valid(man) and man.dead and man.global_position.distance_to(at) < REACH:
			return man
	return null

# ---------------------------------------------------------------- what is shown and used

func goal() -> Vector3:
	# (Henry: the unit is not pointed out by a marker - it is on the map, and the key that
	# shows the way makes each of them flash for a moment: see show_way.)
	if step == 0:
		return Vector3.INF
	if not has_scanner:
		return scanner_at
	for man: Infected in unit:
		if is_instance_valid(man) and man.dead:
			return man.global_position
	return Vector3.INF

func marks() -> Array:
	var out: Array = []
	if not has_scanner:
		out.append({"pos": scanner_at, "text": "SCANNER"})
	return out

func lines() -> Array[String]:
	var out: Array[String] = []
	if step == 0:
		out.append("Fremde Einheit:  noch %d von %d" % [_alive(), unit.size()])
	else:
		out.append("Einen Toten mit dem Gesichtsscanner erfassen" + ("  ·  %d %%" % int(100.0 * scan / SCAN_SECONDS) if scan > 0.0 else ""))
	out.append("Gesichtsscanner:  " + ("dabei" if has_scanner else "irgendwo auf den Terrassen"))
	return out

func uses() -> Array:
	var out: Array = []
	if not has_scanner and is_instance_valid(scanner):
		out.append({"key": "take", "at": scanner_at, "node": scanner, "text": "[E] Gesichtsscanner nehmen"})
	if has_scanner and step == 1 and scan <= 0.0:
		var body := _body_near(game.player.global_position)
		if body != null:
			out.append({"key": "scan", "at": body.global_position, "text": "[E] Gesicht scannen"})
	return out

func act(key: String, _who: Node3D) -> bool:
	match key:
		"take":
			has_scanner = true
			scanner.queue_free()
			game.sounds.play_sound("pickup")
			game.hud.announce("GESICHTSSCANNER", "Damit lässt sich einer von ihnen erfassen - wenn er tot ist.", 3.0)
			return true
		"scan":
			scan = 0.001
			return true
	return false

## The key that lays the way on the ground: while the unit stands, each of its men flashes
## instead - a light that blinks three times over him, seen through the walls.
func show_way() -> bool:
	if step != 0 or _alive() == 0:
		return false
	for man: Infected in unit:
		if not is_instance_valid(man) or man.dead:
			continue
		var flash := Sprite3D.new()
		var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in range(32):
			for x in range(32):
				var r := Vector2(x - 15.5, y - 15.5).length() / 15.5
				image.set_pixel(x, y, Color(1.0, 0.25, 0.2, clampf(1.0 - r, 0.0, 1.0) * (1.4 - r)))
		flash.texture = ImageTexture.create_from_image(image)
		flash.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		flash.no_depth_test = true
		flash.shaded = false
		flash.pixel_size = 0.03
		flash.render_priority = 10
		flash.position = Vector3(0, float(man.spec.get("height", 1.8)) * 0.6, 0)
		man.add_child(flash)
		var blink := flash.create_tween()
		for k in range(3):
			blink.tween_property(flash, "modulate:a", 1.0, 0.12)
			blink.tween_property(flash, "modulate:a", 0.0, 0.33)
		blink.tween_callback(flash.queue_free)
	game.sounds.play_sound("beep", -4.0)
	return true

## The dead stay till the night is over or left; their bars go.
func clear() -> void:
	for man: Infected in unit:
		if is_instance_valid(man):
			man.queue_free()
	unit.clear()
	super.clear()
