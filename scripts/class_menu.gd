extends RefCounted
## The page of the four classes (Skills): the four on top, below them the one that is
## looked at - its special weapon, its base ability and its four stages of A or B. A click
## on a class looks at it and puts it in force.
const UI = preload("res://scripts/ui_kit.gd")
const WIDTH := 1112.0

static func build(hud: SurvivalHUD, column: VBoxContainer) -> Control:
	var game: Node3D = hud.game
	var skills: Skills = game.skills
	var may: bool = game.may_switch_class()
	column.position.y = 20
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 22)
	head.add_child(hud.back_button(hud.show_menu.bind("career")))
	head.add_child(hud.label("KLASSE", 36, SurvivalHUD.IVORY, true))
	var earned := Skills.experience(game.profile.totals)
	var status := "STUFE %d   ·   %d Erfahrung" % [skills.level, earned]
	if skills.level < Skills.LEVELS:
		status += "   ·   nächste Stufe bei %d" % Skills.needed(skills.level + 1)
	var standing := hud.label(status, 17, SurvivalHUD.MINT, true)
	standing.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(standing)
	column.add_child(head)
	column.add_child(hud.label("Eine Klasse pro Einsatz. Klasse und Wahlen kannst du vor jedem Einsatz kostenlos ändern." if may else "Im Einsatz bleibt die Klasse, wie sie ist. Ändern kannst du sie vor dem nächsten.", 14, SurvivalHUD.MUTED))
	hud._gap(column, 4)
	var row := HBoxContainer.new()
	row.name = "Classes"
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	var first: Control = null
	for id: String in Skills.CLASSES:
		var button := _class_button(hud, id, may)
		row.add_child(button)
		if id == skills.chosen:
			first = button
	hud._gap(column, 6)
	_detail(hud, column, skills.chosen, may)
	return first

static func _class_button(hud: SurvivalHUD, id: String, may: bool) -> Button:
	var game: Node3D = hud.game
	var data: Dictionary = Skills.CLASSES[id]
	var mine: bool = game.skills.chosen == id
	var button := hud._button("", func() -> void:
		game.choose_class(id)
		hud.show_menu("skills"), false, false)
	button.name = "Class_" + id
	button.custom_minimum_size = Vector2((WIDTH - 30.0) / 4.0, 116)
	button.disabled = not may and not mine
	var plate := UI.plate(mine, 0.88, 10)
	plate.border_color = data.color if mine else Color(data.color, 0.35)
	plate.border_width_top = 4
	var lit := plate.duplicate() as StyleBoxFlat
	lit.bg_color = lit.bg_color.lightened(0.07)
	for state in ["normal", "disabled", "pressed"]:
		button.add_theme_stylebox_override(state, plate)
	for state in ["hover", "focus"]:
		button.add_theme_stylebox_override(state, lit)
	var inside := HBoxContainer.new()
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(inside)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	inside.add_child(words)
	words.add_child(hud.label(str(data.label), 25, data.color, true))
	words.add_child(hud.label(str(Survivor.WEAPONS[data.weapon].label), 13, SurvivalHUD.IVORY, true))
	words.add_child(hud.label("AKTIV  ✓" if mine else "WÄHLEN", 13, SurvivalHUD.MINT if mine else SurvivalHUD.MUTED, true))
	var picture := TextureRect.new()
	picture.texture = UI.weapon_picture(str(data.weapon))
	picture.custom_minimum_size = Vector2(112, 0)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inside.add_child(picture)
	if not mine:
		inside.modulate.a = 0.8
	return button

static func _detail(hud: SurvivalHUD, column: VBoxContainer, id: String, may: bool) -> void:
	var skills: Skills = hud.game.skills
	var data: Dictionary = Skills.CLASSES[id]
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	column.add_child(top)
	var base := _box(hud, top, (WIDTH - 10.0) * 0.5, data.color)
	base.add_child(hud.label("SOFORT DABEI  ·  %s" % data.base.label, 16, data.color, true))
	_note(hud, base, str(data.base.note), (WIDTH - 10.0) * 0.5 - 24.0)
	var gun := _box(hud, top, (WIDTH - 10.0) * 0.5, data.color)
	gun.add_child(hud.label("SPEZIALWAFFE  ·  %s  ·  TASTE %s" % [Survivor.WEAPONS[data.weapon].label, hud.game.keys_of("weapon_%d" % int(Survivor.KINDS.special.key), 1)], 16, data.color, true))
	_note(hud, gun, "Startet halb geladen. Abschüsse und Schaden an Bossen laden sie auf, Munition gibt es für sie nicht.", (WIDTH - 10.0) * 0.5 - 24.0)
	var open := Skills.stages_at(skills.level)
	for stage in range(Skills.STAGE_LEVELS.size()):
		var row := HBoxContainer.new()
		row.name = "Stage_%d" % stage
		row.add_theme_constant_override("separation", 10)
		column.add_child(row)
		var free: bool = stage < open
		var mark := VBoxContainer.new()
		mark.custom_minimum_size.x = 112
		mark.alignment = BoxContainer.ALIGNMENT_CENTER
		mark.add_theme_constant_override("separation", -2)
		mark.add_child(hud.label("WAHL %d" % (stage + 1), 20, SurvivalHUD.IVORY if free else SurvivalHUD.MUTED, true))
		mark.add_child(hud.label("OFFEN" if free else "AB STUFE %d" % int(Skills.STAGE_LEVELS[stage]), 12, SurvivalHUD.MINT if free else SurvivalHUD.AMBER, true))
		row.add_child(mark)
		for option in range(2):
			row.add_child(_option(hud, id, stage, option, free, may))

static func _option(hud: SurvivalHUD, id: String, stage: int, option: int, free: bool, may: bool) -> Button:
	var game: Node3D = hud.game
	var data: Dictionary = Skills.CLASSES[id]
	var perk: Dictionary = data.stages[stage][option]
	var taken: bool = free and game.skills.pick_of(id, stage) == option
	var wide := (WIDTH - 132.0) * 0.5
	var button := hud._button("", func() -> void:
		game.choose_option(id, stage, option)
		hud.show_menu("skills"), false, false)
	button.name = "Option_%d_%s" % [stage, "AB"[option]]
	button.custom_minimum_size = Vector2(wide, 66)
	button.disabled = not free or not may
	var plate := UI.plate(false, 0.88, 10)
	plate.border_color = data.color if taken else Color(1, 1, 1, 0.1)
	plate.set_border_width_all(2 if taken else 1)
	if taken:
		plate.bg_color = plate.bg_color.lerp(data.color, 0.16)
	var lit := plate.duplicate() as StyleBoxFlat
	lit.bg_color = lit.bg_color.lightened(0.07)
	for state in ["normal", "disabled", "pressed"]:
		button.add_theme_stylebox_override(state, plate)
	for state in ["hover", "focus"]:
		button.add_theme_stylebox_override(state, lit)
	var words := VBoxContainer.new()
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", -1)
	button.add_child(words)
	words.add_child(hud.label("%s   %s%s" % ["AB"[option], perk.label, "   ✓" if taken else ""], 17, data.color if taken else SurvivalHUD.IVORY, true))
	_note(hud, words, str(perk.note), wide - 18.0)
	if not free:
		words.modulate.a = 0.5
	elif not taken:
		words.modulate.a = 0.75
	return button

static func _box(_hud: SurvivalHUD, parent: Control, wide: float, tint: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	var plate := UI.plate(false, 0.88, 10)
	plate.border_color = Color(tint, 0.4)
	panel.add_theme_stylebox_override("panel", plate)
	panel.custom_minimum_size = Vector2(wide, 0)
	parent.add_child(panel)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 1)
	panel.add_child(list)
	return list

static func _note(hud: SurvivalHUD, parent: Control, text: String, wide: float) -> void:
	var note := hud.label(text, 13, SurvivalHUD.IVORY)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = wide
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(note)
