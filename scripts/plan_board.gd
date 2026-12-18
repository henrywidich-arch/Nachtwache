extends Node
## (v0.96) The planner of the test room (F3), for building a map on: Henry puts markers
## with a text of his own where he looks ("hier Weg", "Zaun weg") and draws arrows from
## marker to marker; aimed at, a marker or an arrow gets a new text or is deleted. All of
## it is kept at once in planung/<map>.json in the project folder (the agents building the
## map read it there), and F4 saves the map seen from above with every marker and arrow on
## it (planung/<map>_draufsicht.png, and close up around the markers *_nah.png).
## Markers are seen in the test room only, on the map they were set on.
## No class_name: game.gd preloads it.

const FOLDER := "res://planung"
const POINT_COLOR := Color("ffc34d")
const LINE_COLOR := Color("74d8ea")
const HOVER_COLOR := Color("ffffff")
const START_COLOR := Color("7fe3b4")
const DELETE_COLOR := Color("ff6b57")
const INK := Color("0f1317")
## How near the middle of the screen a marker (in pixels) or an arrow has to be to be aimed at.
const AIM_PIXELS := 42.0
const LINE_PIXELS := 16.0
const REACH := 600.0
const POLE := 2.6
## What the spots of the maps are called, for the line of a marker that says where it lies.
const PLACE_NAMES := {
	"yard_south": "Hof vor dem Haus", "hall": "Halle im Haus", "street": "Straße vor dem Haus", "fire_station": "Feuerwehr",
	"works": "Torbau", "garden": "Garten", "roundabout": "Kreisverkehr", "market": "Markt", "gallery": "Obergeschoss",
	"lab": "Labor", "landing": "Landeplatz", "barn": "Scheune"
}
## How the coordinates of a map lie (written into its file and onto its picture).
const LAYOUT := {
	"appenweier_terrain": "ETRS89 / UTM 32N · Ostwert 424194 + x · Nordwert 5376352 − z · Geländehöhe 146 + y in Metern.",
	"appenweier": "x: Meter nach Osten entlang der Sander Straße (Haus 13a bei x = 0, Feuerwehr bei x ≈ -28, Kreisverkehr bei x ≈ 272). z: Meter quer zur Straße (Haus 13a bei z = 0, Straße bei z ≈ 43, Garten und Felder hinter dem Haus bei z < 0). y: Höhe in Metern (0 = Boden).",
}
const PICTURE_SIDES := {
	"appenweier_terrain": "Norden oben (−z)  ·  Osten rechts (+x)  ·  ETRS89 / UTM 32N",
	"appenweier": "oben: hinter dem Haus (−z)  ·  unten: Sander Straße (+z)  ·  rechts: zum Kreisverkehr (+x)",
}

var game: Node3D
## Whether the planner is on (F3): the keys of the planner work, the hint stands below.
var active := false
var plan: Dictionary = {}
var plan_key := ""
## The markers in the world: a child of the map they belong to.
var marks: Node3D
var marks_for: Node
var ghost: MeshInstance3D
var materials := {}
## What the middle of the screen is on: {"kind": "point"/"line", "id": n}, or empty.
var hovered := {}
## Where the middle of the screen meets the world (Vector3.INF: nowhere near).
var aim := Vector3.INF
## The marker an arrow starts at (L, then L on its goal); -1: none.
var line_start := -1
## Entf deletes on the second press, within two seconds.
var delete_armed := {}
var delete_left := 0.0
var shooting := false
## Where the files go (tests set another folder; an exported game falls back to user://).
var folder := ""
var layer: CanvasLayer
var hint: Label
var dimmer: ColorRect
var dialog_title: Label
var field: LineEdit
var arrow_box: CheckBox
var pending := {}
var said := ""
var said_left := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	hint = Label.new()
	hint.anchor_left = 0.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_top = -132
	hint.offset_bottom = -78
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", Color("f2f4f5"))
	hint.add_theme_color_override("font_outline_color", INK)
	hint.add_theme_constant_override("outline_size", 8)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.hide()
	layer.add_child(hint)
	_build_dialog()

func _build_dialog() -> void:
	dimmer = ColorRect.new()
	dimmer.color = Color(0, 0, 0, 0.45)
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.hide()
	layer.add_child(dimmer)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.add_child(middle)
	var panel := PanelContainer.new()
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(INK, 0.96)
	plate.border_color = POINT_COLOR
	plate.set_border_width_all(2)
	plate.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", plate)
	middle.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	dialog_title = Label.new()
	dialog_title.add_theme_font_size_override("font_size", 24)
	dialog_title.add_theme_color_override("font_color", POINT_COLOR)
	column.add_child(dialog_title)
	field = LineEdit.new()
	field.name = "PlanText"
	field.custom_minimum_size = Vector2(620, 44)
	field.add_theme_font_size_override("font_size", 20)
	field.placeholder_text = "Was soll hier hin? (darf leer bleiben)"
	field.text_submitted.connect(func(_text: String) -> void: _close(true))
	column.add_child(field)
	arrow_box = CheckBox.new()
	arrow_box.text = "Pfeilspitze am Ziel (aus: einfache Linie)"
	arrow_box.button_pressed = true
	column.add_child(arrow_box)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	var ok := Button.new()
	ok.text = "  SPEICHERN (Enter)  "
	ok.pressed.connect(_close.bind(true))
	buttons.add_child(ok)
	var cancel := Button.new()
	cancel.text = "  ABBRECHEN (Esc)  "
	cancel.pressed.connect(_close.bind(false))
	buttons.add_child(cancel)

# ---------------------------------------------------------------- where and which map

## The name of the map's file: "appenweier", "villa", or the farm's.
func map_key() -> String:
	if game == null or not is_instance_valid(game.cabin):
		return ""
	var key := str(game.cabin.name).to_lower().strip_edges()
	return key if key != "" else "karte"

## The folder the files go to: planung/ in the project, or (an exported game, whose project
## cannot be written) planung/ in the player's folder.
func base() -> String:
	if folder != "":
		return folder
	var probe := ProjectSettings.globalize_path(FOLDER)
	if DirAccess.make_dir_recursive_absolute(probe) == OK:
		var test := FileAccess.open(FOLDER.path_join(".schreibtest"), FileAccess.WRITE)
		if test != null:
			test.close()
			DirAccess.remove_absolute(probe.path_join(".schreibtest"))
			# (The editor leaves the folder alone: no imports for the pictures.)
			if not FileAccess.file_exists(FOLDER.path_join(".gdignore")):
				var ignore := FileAccess.open(FOLDER.path_join(".gdignore"), FileAccess.WRITE)
				if ignore != null:
					ignore.close()
			return FOLDER
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://planung"))
	return "user://planung"

func file_of(name: String) -> String:
	return ProjectSettings.globalize_path(base().path_join(name))

func plan_file() -> String:
	return file_of(plan_key + ".json")

func load_plan(key: String) -> void:
	plan_key = key
	plan = {}
	if key != "":
		var text := FileAccess.get_file_as_string(plan_file())
		var read: Variant = JSON.parse_string(text) if text != "" else null
		if read is Dictionary:
			plan = read
	for list in ["punkte", "linien"]:
		if not (plan.get(list) is Array):
			plan[list] = []
	plan["karte"] = key
	plan["lage"] = str(LAYOUT.get(key, "x und z: Weltkoordinaten der Karte in Metern, y: Höhe in Metern."))
	if not plan.has("naechster_punkt"):
		plan["naechster_punkt"] = _next_id(plan.punkte)
	if not plan.has("naechste_linie"):
		plan["naechste_linie"] = _next_id(plan.linien)

func _next_id(list: Array) -> int:
	var most := 0
	for entry: Dictionary in list:
		most = maxi(most, int(entry.get("id", 0)))
	return most + 1

func save() -> bool:
	if plan_key == "":
		return false
	plan["gespeichert"] = Time.get_datetime_string_from_system(false, true)
	plan["anleitung"] = "Gesetzt im Testraum mit dem Planer (F3). punkte: Marker mit Text und Lage; linien: von Punkt-id nach Punkt-id, pfeil = Pfeilspitze am Ziel. Bild von oben: %s_draufsicht.png (F4)." % plan_key
	var out := FileAccess.open(plan_file(), FileAccess.WRITE)
	if out == null:
		push_error("PlanBoard: cannot write " + plan_file())
		return false
	out.store_string(JSON.stringify(plan, "\t", false))
	out.close()
	return true

## Where a spot lies, in words: in or by a building of the town, or by a named spot of the map.
func where(at: Vector3) -> String:
	if game.cabin.has_method("terrain_height"):
		var survey: Dictionary = game.cabin.survey
		var height: float = game.cabin.terrain_height(at) + float(survey.datum)
		return ("E %d   N %d   ·   %.1f m" % [roundi(float(survey.origin[0])+at.x),roundi(float(survey.origin[1])-at.z),height]).replace(".",",")
	var flat := Vector2(at.x, at.z)
	var best := ""
	var best_far := 30.0
	var town: Variant = game.cabin.get("town")
	if town is Dictionary:
		for entry: Dictionary in (town as Dictionary).get("buildings", []):
			var label := str(entry.get("name", ""))
			if label == "" and str(entry.get("number", "")) != "" and str(entry.get("street", "")) != "":
				label = "%s %s" % [entry.street, entry.number]
			if label == "":
				continue
			var poly := PackedVector2Array()
			for point: Array in entry.get("points", []):
				poly.append(Vector2(float(point[0]), float(point[1])))
			if poly.size() < 3:
				continue
			if Geometry2D.is_point_in_polygon(flat, poly):
				return "in/auf " + label
			var middle := Vector2.ZERO
			for point in poly:
				middle += point
			middle /= poly.size()
			if flat.distance_to(middle) < best_far:
				best_far = flat.distance_to(middle)
				best = "bei %s (%d m)" % [label, int(round(best_far))]
	if best != "":
		return best
	best_far = INF
	for spot: String in PLACE_NAMES:
		if game.cabin.points.has(spot):
			var there: Vector3 = game.cabin.points[spot]
			var far := flat.distance_to(Vector2(there.x, there.z))
			if far < best_far:
				best_far = far
				best = "%s (%d m)" % [PLACE_NAMES[spot], int(round(far))]
	return best

# ---------------------------------------------------------------- changing the plan

func point(id: int) -> Dictionary:
	for entry: Dictionary in plan.get("punkte", []):
		if int(entry.id) == id:
			return entry
	return {}

func line(id: int) -> Dictionary:
	for entry: Dictionary in plan.get("linien", []):
		if int(entry.id) == id:
			return entry
	return {}

func spot_of(entry: Dictionary) -> Vector3:
	return Vector3(float(entry.x), float(entry.y), float(entry.z))

func add_point(at: Vector3, text: String) -> int:
	var id := int(plan.naechster_punkt)
	plan.naechster_punkt = id + 1
	(plan.punkte as Array).append({"id": id, "text": text.strip_edges(), "x": snappedf(at.x, 0.1), "y": snappedf(at.y, 0.1), "z": snappedf(at.z, 0.1), "ort": where(at), "erstellt": Time.get_datetime_string_from_system(false, true)})
	_changed()
	return id

func add_line(from: int, to: int, text: String, arrow: bool = true) -> int:
	if point(from).is_empty() or point(to).is_empty() or from == to:
		return -1
	var id := int(plan.naechste_linie)
	plan.naechste_linie = id + 1
	(plan.linien as Array).append({"id": id, "von": from, "nach": to, "text": text.strip_edges(), "pfeil": arrow, "erstellt": Time.get_datetime_string_from_system(false, true)})
	_changed()
	return id

func set_text(kind: String, id: int, text: String, arrow: bool = true) -> void:
	var entry := point(id) if kind == "point" else line(id)
	if entry.is_empty():
		return
	entry["text"] = text.strip_edges()
	if kind == "line":
		entry["pfeil"] = arrow
	_changed()

## Deletes a marker (and the arrows at it) or an arrow.
func remove(kind: String, id: int) -> void:
	if kind == "point":
		plan.punkte = (plan.punkte as Array).filter(func(entry: Dictionary) -> bool: return int(entry.id) != id)
		plan.linien = (plan.linien as Array).filter(func(entry: Dictionary) -> bool: return int(entry.von) != id and int(entry.nach) != id)
		if line_start == id:
			line_start = -1
	else:
		plan.linien = (plan.linien as Array).filter(func(entry: Dictionary) -> bool: return int(entry.id) != id)
	hovered = {}
	_changed()

func _changed() -> void:
	save()
	_rebuild()

# ---------------------------------------------------------------- the markers in the world

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material.render_priority = 10
	material.albedo_color = Color(color, 0.92)
	return material

func _piece(mesh: Mesh, material: Material, at: Transform3D) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.transform = at
	marks.add_child(piece)
	return piece

func _label(text: String, at: Vector3, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0011
	label.font_size = 40
	label.outline_size = 12
	label.modulate = color
	label.outline_modulate = INK
	label.render_priority = 21
	label.outline_render_priority = 20
	label.width = 900
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	marks.add_child(label)

func _rebuild() -> void:
	if not is_instance_valid(marks_for):
		return
	if is_instance_valid(marks):
		marks.free()
	marks = Node3D.new()
	marks.name = "PlanMarks"
	marks_for.add_child(marks)
	materials.clear()
	var pole := CylinderMesh.new()
	pole.top_radius = 0.06
	pole.bottom_radius = 0.06
	pole.height = POLE
	var ball := SphereMesh.new()
	ball.radius = 0.32
	ball.height = 0.64
	for entry: Dictionary in plan.punkte:
		var at := spot_of(entry)
		var material := _material(POINT_COLOR)
		materials["point%d" % int(entry.id)] = material
		_piece(pole, material, Transform3D(Basis.IDENTITY, at + Vector3(0, POLE * 0.5, 0)))
		_piece(ball, material, Transform3D(Basis.IDENTITY, at + Vector3(0, POLE, 0)))
		var words := "#%d" % int(entry.id)
		if str(entry.text) != "":
			words += "  " + str(entry.text)
		_label(words, at + Vector3(0, POLE + 0.7, 0), POINT_COLOR)
	for entry: Dictionary in plan.linien:
		var from := point(int(entry.von))
		var to := point(int(entry.nach))
		if from.is_empty() or to.is_empty():
			continue
		var a := spot_of(from) + Vector3(0, 0.45, 0)
		var b := spot_of(to) + Vector3(0, 0.45, 0)
		var way := b - a
		if way.length() < 0.2:
			continue
		var material := _material(LINE_COLOR)
		materials["line%d" % int(entry.id)] = material
		var head := 1.3 if bool(entry.get("pfeil", true)) else 0.0
		var up := Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.FORWARD
		var shaft := BoxMesh.new()
		shaft.size = Vector3(0.26, 0.1, maxf(0.1, way.length() - head))
		var middle := a + way.normalized() * (way.length() - head) * 0.5
		_piece(shaft, material, Transform3D(Basis.looking_at(way, up), middle))
		if head > 0.0:
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.6
			cone.height = head
			cone.radial_segments = 12
			var turn := Basis(Quaternion(Vector3.UP, way.normalized()))
			_piece(cone, material, Transform3D(turn, b - way.normalized() * head * 0.5))
		if str(entry.text) != "":
			_label("→ " + str(entry.text), (a + b) * 0.5 + Vector3(0, 1.0, 0), LINE_COLOR)
	ghost = MeshInstance3D.new()
	var dot := SphereMesh.new()
	dot.radius = 0.22
	dot.height = 0.44
	ghost.mesh = dot
	ghost.material_override = _material(START_COLOR)
	ghost.hide()
	marks.add_child(ghost)

# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	if game == null or not is_instance_valid(game.cabin):
		return
	if game.cabin != marks_for:
		marks_for = game.cabin
		load_plan(map_key())
		line_start = -1
		hovered = {}
		_rebuild()
	var room: Node = game.sandbox
	if is_instance_valid(marks):
		marks.visible = bool(room.on) and not shooting
	if active and not bool(room.on):
		set_active(false)
	delete_left -= delta
	if delete_left <= 0.0:
		delete_armed = {}
	said_left -= delta
	var working: bool = active and game.is_playing() and str(game.overlay) == "" and not get_tree().paused
	hint.visible = working and not shooting
	if is_instance_valid(ghost):
		ghost.visible = false
	if not working:
		return
	_look()
	_paint()
	_write_hint()

## What the middle of the screen is on: a marker, an arrow, or a spot of the world.
func _look() -> void:
	var camera: Camera3D = game.player.camera
	var view := get_viewport().get_visible_rect().size
	var centre := view * 0.5
	aim = Vector3.INF
	var space := (game as Node3D).get_world_3d().direct_space_state
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * REACH)
	var skip: Array[RID] = []
	for body in game.survivors:
		if body is CollisionObject3D:
			skip.append((body as CollisionObject3D).get_rid())
	query.exclude = skip
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		aim = hit.position
	hovered = {}
	var nearest := AIM_PIXELS
	for entry: Dictionary in plan.punkte:
		for lift in [0.0, POLE]:
			var at := spot_of(entry) + Vector3(0, lift, 0)
			if camera.is_position_behind(at) or from.distance_to(at) > REACH:
				continue
			var off := camera.unproject_position(at).distance_to(centre)
			if off < nearest:
				nearest = off
				hovered = {"kind": "point", "id": int(entry.id)}
	if not hovered.is_empty():
		return
	nearest = LINE_PIXELS
	for entry: Dictionary in plan.linien:
		var a := spot_of(point(int(entry.von))) + Vector3(0, 0.45, 0) if not point(int(entry.von)).is_empty() else Vector3.INF
		var b := spot_of(point(int(entry.nach))) + Vector3(0, 0.45, 0) if not point(int(entry.nach)).is_empty() else Vector3.INF
		if a == Vector3.INF or b == Vector3.INF or camera.is_position_behind(a) or camera.is_position_behind(b):
			continue
		var close := Geometry2D.get_closest_point_to_segment(centre, camera.unproject_position(a), camera.unproject_position(b))
		if close.distance_to(centre) < nearest:
			nearest = close.distance_to(centre)
			hovered = {"kind": "line", "id": int(entry.id)}

func _paint() -> void:
	for key: String in materials:
		var color := POINT_COLOR if key.begins_with("point") else LINE_COLOR
		if key == "point%d" % line_start:
			color = START_COLOR
		if not hovered.is_empty() and key == "%s%d" % [hovered.kind, int(hovered.id)]:
			color = DELETE_COLOR if delete_armed == hovered else HOVER_COLOR
		(materials[key] as StandardMaterial3D).albedo_color = Color(color, 0.92)
	if is_instance_valid(ghost) and hovered.is_empty() and aim != Vector3.INF:
		ghost.global_position = aim + Vector3(0, 0.1, 0)
		ghost.visible = true

func _write_hint() -> void:
	var top := "PLANER  ·  %s Punkt  ·  %s Pfeil (Start, dann Ziel)  ·  %s Text ändern  ·  %s löschen  ·  %s Draufsicht  ·  %s aus" % [game.keys_of("plan_point",1), game.keys_of("plan_line",1), game.keys_of("plan_edit",1), game.keys_of("plan_delete",1), game.keys_of("plan_shot",1), game.keys_of("plan_toggle",1)]
	var now := ""
	if said_left > 0.0:
		now = said
	elif not hovered.is_empty():
		var entry := point(int(hovered.id)) if hovered.kind == "point" else line(int(hovered.id))
		var name := ("Punkt #%d" if hovered.kind == "point" else "Pfeil #%d") % int(hovered.id)
		if hovered.kind == "line":
			name += " (#%d → #%d)" % [int(entry.von), int(entry.nach)]
		now = "%s: „%s“" % [name, str(entry.get("text", ""))] if str(entry.get("text", "")) != "" else name
		if delete_armed == hovered:
			now += "  ·  Entf noch einmal: löschen"
	elif aim == Vector3.INF:
		now = "Zielt ins Leere – auf Boden, Wand oder Dach zielen."
	else:
		now = "Ziel: x %.1f  z %.1f  ·  %s" % [aim.x, aim.z, where(aim)]
	if line_start >= 0:
		now = "Pfeil von #%d: L auf den Zielpunkt (oder eine freie Stelle)  ·  L auf #%d bricht ab   |   %s" % [line_start, line_start, now]
	hint.text = top + "\n" + now + "   ·   " + _count(plan)

## "3 Punkte, 1 Pfeil".
func _count(of: Dictionary) -> String:
	var points := (of.get("punkte", []) as Array).size()
	var lines := (of.get("linien", []) as Array).size()
	return "%d %s, %d %s" % [points, "Punkt" if points == 1 else "Punkte", lines, "Pfeil" if lines == 1 else "Pfeile"]

func _say(words: String) -> void:
	said = words
	said_left = 2.5

# ---------------------------------------------------------------- keys

func set_active(on: bool) -> void:
	active = on
	line_start = -1
	delete_armed = {}
	if on:
		_say("Planer an: Gespeichert wird in " + plan_file())

func toggle() -> void:
	set_active(not active)
	if not active:
		game.hud.announce("PLANER AUS", "%s liegen in planung/%s.json." % [_count(plan), plan_key], 4)

func _input(event: InputEvent) -> void:
	if dimmer.visible:
		if event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
			_close(false)
			get_viewport().set_input_as_handled()
		return
	if game == null or not bool(game.sandbox.on) or not game.is_playing() or str(game.overlay) != "" or shooting:
		return
	if not (event is InputEventKey or event is InputEventMouseButton) or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("plan_toggle"):
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not active:
		return
	if event.is_action_pressed("plan_point"):
		if aim == Vector3.INF:
			_say("Kein Boden im Blick: Der Punkt braucht eine Stelle.")
		else:
			_ask({"do": "point", "at": aim}, "NEUER PUNKT #%d  ·  %s" % [int(plan.naechster_punkt), where(aim)], "")
	elif event.is_action_pressed("plan_line"):
		_line_key()
	elif event.is_action_pressed("plan_edit"):
		if hovered.is_empty():
			_say("Erst auf einen Punkt oder Pfeil zielen.")
		else:
			var entry := point(int(hovered.id)) if hovered.kind == "point" else line(int(hovered.id))
			_ask({"do": "edit", "kind": hovered.kind, "id": int(hovered.id)}, ("PUNKT #%d ÄNDERN" if hovered.kind == "point" else "PFEIL #%d ÄNDERN") % int(hovered.id), str(entry.get("text", "")), hovered.kind == "line", bool(entry.get("pfeil", true)))
	elif event.is_action_pressed("plan_delete"):
		if hovered.is_empty():
			_say("Erst auf einen Punkt oder Pfeil zielen.")
		elif delete_armed == hovered:
			remove(str(hovered.kind), int(hovered.id))
			delete_armed = {}
			_say("Gelöscht.")
		else:
			delete_armed = hovered.duplicate()
			delete_left = 2.0
	elif event.is_action_pressed("plan_shot"):
		shoot()
	else:
		return
	get_viewport().set_input_as_handled()

## L: the first press picks the start (the marker aimed at, or a new one where one looks),
## the second the goal; then the arrow's text is asked for.
func _line_key() -> void:
	var target := -1
	if not hovered.is_empty() and hovered.kind == "point":
		target = int(hovered.id)
	elif aim != Vector3.INF:
		target = add_point(aim, "")
	else:
		_say("Kein Boden im Blick.")
		return
	if line_start < 0:
		line_start = target
		return
	if target == line_start:
		line_start = -1
		_say("Pfeil abgebrochen.")
		return
	var from := line_start
	line_start = -1
	_ask({"do": "line", "from": from, "to": target}, "PFEIL  #%d → #%d" % [from, target], "", true, true)

# ---------------------------------------------------------------- asking for a text

func _ask(what: Dictionary, title: String, text: String, is_line: bool = false, arrow: bool = true) -> void:
	pending = what
	dialog_title.text = title
	field.text = text
	arrow_box.visible = is_line
	arrow_box.button_pressed = arrow
	dimmer.show()
	hint.hide()
	game.overlay = "plan"
	game.player.menu_open = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	field.grab_focus()
	field.caret_column = field.text.length()

func _close(ok: bool) -> void:
	if not dimmer.visible:
		return
	dimmer.hide()
	get_tree().paused = false
	game.overlay = ""
	game.player.menu_open = false
	if not bool(game.check_mode):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var what := pending
	pending = {}
	if not ok:
		return
	match str(what.get("do", "")):
		"point":
			var id := add_point(what.at, field.text)
			_say("Punkt #%d gespeichert." % id)
		"line":
			var id := add_line(int(what.from), int(what.to), field.text, arrow_box.button_pressed)
			_say("Pfeil #%d gespeichert." % id)
		"edit":
			set_text(str(what.kind), int(what.id), field.text, arrow_box.button_pressed)
			_say("Geändert.")

# ---------------------------------------------------------------- the picture from above

## The ground of the map, seen from above (x and z).
func map_rect() -> Rect2:
	var bounds: Variant = game.cabin.get("map_bounds")
	if bounds is Rect2 and (bounds as Rect2).has_area():
		return bounds
	var box := Rect2(-60, -60, 120, 120)
	for entry: Dictionary in plan.punkte:
		box = box.expand(Vector2(float(entry.x), float(entry.z)))
	return box.grow(10)

## Saves the map from above with the markers on it; with markers also a picture close up
## around them. Returns the files written.
func shoot() -> Array:
	if shooting or plan_key == "":
		return []
	shooting = true
	var written: Array = []
	var whole := file_of(plan_key + "_draufsicht.png")
	if await render(map_rect(), whole, 2600):
		written.append(whole)
	if not (plan.punkte as Array).is_empty():
		var first: Dictionary = plan.punkte[0]
		var box := Rect2(float(first.x), float(first.z), 0, 0)
		for entry: Dictionary in plan.punkte:
			box = box.expand(Vector2(float(entry.x), float(entry.z)))
		box = box.grow(25)
		var grow := maxf(0.0, 70.0 - box.size.x) * 0.5
		box = box.grow_individual(grow, 0, grow, 0)
		grow = maxf(0.0, 50.0 - box.size.y) * 0.5
		box = box.grow_individual(0, grow, 0, grow)
		var near := file_of(plan_key + "_draufsicht_nah.png")
		if await render(box, near, 2000):
			written.append(near)
	shooting = false
	if game.hud != null:
		var names := PackedStringArray()
		for file: String in written:
			names.append(file.get_file())
		game.hud.announce("DRAUFSICHT GESPEICHERT", ("Im Ordner planung: " + ", ".join(names)) if not written.is_empty() else "Kein Bild: Ohne Grafik (headless) lässt sich nichts aufnehmen.", 6)
	return written

## One picture of `rect` (x, z) from straight above, `width` pixels wide, to `file`.
func render(rect: Rect2, file: String, width: int) -> bool:
	var room: Node = game.sandbox
	var was_flat: bool = room.flat
	var was_day: bool = room.daylight
	if not was_day:
		room.set_daylight(true)
	room.set_flat(true)
	# (Far things are not drawn for the player: from above, all of them are.)
	var ranges := {}
	for node in game.cabin.find_children("*", "GeometryInstance3D", true, false):
		var piece := node as GeometryInstance3D
		if piece.visibility_range_end > 0.0:
			ranges[piece] = piece.visibility_range_end
			piece.visibility_range_end = 0.0
	var height := clampi(int(round(width * rect.size.y / maxf(1.0, rect.size.x))), 200, 4000)
	var view := SubViewport.new()
	view.size = Vector2i(width, height)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = rect.size.y
	camera.near = 1.0
	camera.far = 900.0
	camera.cull_mask = 1
	view.add_child(camera)
	var middle := rect.get_center()
	camera.position = Vector3(middle.x, 400.0, middle.y)
	camera.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	camera.current = true
	var drawing := Drawing.new()
	drawing.board = self
	drawing.camera = camera
	drawing.rect = rect
	drawing.size = Vector2(width, height)
	view.add_child(drawing)
	for i in range(5):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	var done := false
	if image != null and not image.is_empty():
		done = image.save_png(file) == OK
	view.queue_free()
	for piece: GeometryInstance3D in ranges:
		if is_instance_valid(piece):
			piece.visibility_range_end = float(ranges[piece])
	room.set_flat(was_flat)
	if not was_day:
		room.set_daylight(false)
	return done

## The markers, arrows, a grid of coordinates and a legend over the picture from above.
class Drawing extends Control:
	var board: Node
	var camera: Camera3D
	var rect: Rect2

	func _ready() -> void:
		queue_redraw()

	func _text(at: Vector2, words: String, size: int, color: Color) -> void:
		var font := ThemeDB.fallback_font
		draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 7, Color(0, 0, 0, 0.9))
		draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

	func _draw() -> void:
		var plan: Dictionary = board.plan
		var per_metre := size.y / rect.size.y
		# A grid every 10 or 50 metres, its numbers along the top and the left.
		var step := 10.0 if rect.size.x < 260.0 else 50.0
		var x := ceilf(rect.position.x / step) * step
		while x <= rect.end.x:
			var at := camera.unproject_position(Vector3(x, 0, rect.get_center().y))
			draw_line(Vector2(at.x, 0), Vector2(at.x, size.y), Color(1, 1, 1, 0.16), 1.0)
			_text(Vector2(at.x + 3, 18), "x %d" % int(x), 14, Color(1, 1, 1, 0.8))
			x += step
		var z := ceilf(rect.position.y / step) * step
		while z <= rect.end.y:
			var at := camera.unproject_position(Vector3(rect.get_center().x, 0, z))
			draw_line(Vector2(0, at.y), Vector2(size.x, at.y), Color(1, 1, 1, 0.16), 1.0)
			_text(Vector2(4, at.y - 3), "z %d" % int(z), 14, Color(1, 1, 1, 0.8))
			z += step
		for entry: Dictionary in plan.linien:
			var from: Dictionary = board.point(int(entry.von))
			var to: Dictionary = board.point(int(entry.nach))
			if from.is_empty() or to.is_empty():
				continue
			var a := camera.unproject_position(board.spot_of(from))
			var b := camera.unproject_position(board.spot_of(to))
			if a.distance_to(b) < 2.0:
				continue
			var way := (b - a).normalized()
			var side := Vector2(-way.y, way.x)
			var tip := b - way * 11.0
			var arrow := bool(entry.get("pfeil", true))
			draw_line(a, tip - way * (16.0 if arrow else 0.0), Color(0, 0, 0, 0.8), 8.0)
			draw_line(a, tip - way * (16.0 if arrow else 0.0), board.LINE_COLOR, 4.5)
			if arrow:
				var head := PackedVector2Array([tip, tip - way * 24.0 + side * 11.0, tip - way * 24.0 - side * 11.0])
				draw_colored_polygon(head, board.LINE_COLOR)
				draw_polyline(PackedVector2Array([head[0], head[1], head[2], head[0]]), Color(0, 0, 0, 0.8), 2.0)
			var words := "Pfeil %d" % int(entry.id)
			if str(entry.text) != "":
				words += "  " + str(entry.text)
			_text((a + b) * 0.5 + side * 14.0, words, 17, board.LINE_COLOR)
		for entry: Dictionary in plan.punkte:
			var at := camera.unproject_position(board.spot_of(entry))
			draw_circle(at, 11.0, Color(0, 0, 0, 0.85))
			draw_circle(at, 8.0, board.POINT_COLOR)
			var words := "#%d" % int(entry.id)
			if str(entry.text) != "":
				words += "  " + str(entry.text)
			_text(at + Vector2(14, 6), words, 19, board.POINT_COLOR)
		# The legend: the map, the date, what lies where, and ten metres.
		var key: String = board.plan_key
		var lines := PackedStringArray([
			"%s  ·  PLANUNG  ·  %s  ·  %s" % [key.to_upper(), Time.get_datetime_string_from_system(false, true).left(16), board._count(plan)],
			str(board.PICTURE_SIDES.get(key, "oben: −z  ·  rechts: +x")),
		])
		var box := Rect2(Vector2(54, 30), Vector2(760, 74))
		draw_rect(box, Color(0, 0, 0, 0.62))
		_text(box.position + Vector2(12, 26), lines[0], 19, Color("f2f4f5"))
		_text(box.position + Vector2(12, 52), lines[1], 15, Color("c9d2d6"))
		var bar := 10.0 * per_metre if rect.size.x < 260.0 else 50.0 * per_metre
		var origin := Vector2(box.position.x + 12, box.end.y + 22)
		draw_rect(Rect2(origin - Vector2(6, 18), Vector2(bar + 70, 30)), Color(0, 0, 0, 0.62))
		draw_line(origin, origin + Vector2(bar, 0), Color.WHITE, 3.0)
		_text(origin + Vector2(bar + 8, 6), "%d m" % (10 if rect.size.x < 260.0 else 50), 15, Color.WHITE)
