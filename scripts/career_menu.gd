extends RefCounted
## Two career destinations: the class, and the characters (character_menu.gd).
const SYMBOLS = preload("res://scripts/ui_symbols.gd")

static func build(hud: SurvivalHUD, column: VBoxContainer) -> Control:
	hud.page_header(column, "KARRIERE", "main")
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 28)
	column.add_child(choices)
	var first: Button
	for entry in [["KLASSE", "skills", "class"], ["CHARAKTERE", "skins", "skins"]]:
		var button := hud._button(str(entry[0]), hud.show_menu.bind(entry[1]))
		button.custom_minimum_size = Vector2(440, 168)
		button.icon = SYMBOLS.icon(str(entry[2]))
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 36)
		button.add_theme_constant_override("h_separation", 24)
		choices.add_child(button)
		if first == null:
			first = button
	return first
