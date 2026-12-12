extends RefCounted
## The choice a weapon find gives: three cards, one weapon goes with the survivor
## (Game.open_pick; WeaponFinds and HiveCaches).
const UI = preload("res://scripts/ui_kit.gd")

static func build(hud: SurvivalHUD, column: VBoxContainer) -> Control:
	var game: Node3D = hud.game
	var pick: Dictionary = game.pick
	column.position.y = 20
	var back := hud.back_button(game.resume_run)
	column.add_child(back)
	hud._gap(column, 4)
	column.add_child(hud.label(str(pick.title), 44, SurvivalHUD.IVORY, true))
	column.add_child(hud.label("NIMM EINE VON DREI WAFFEN  ·  WENN DU ZURÜCKGEHST, BLEIBT DIE WAHL HIER LIEGEN", 13, SurvivalHUD.MUTED, true))
	hud._gap(column, 14)
	var row := HBoxContainer.new()
	row.name = "Offers"
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	var first: Button = null
	for id: String in pick.offers:
		var button := _card(hud, row, id, (pick.rares as Dictionary).get(id, {}), bool(pick.stays))
		if first == null:
			first = button
	return first

static func _card(hud: SurvivalHUD, row: HBoxContainer, id: String, rare: Dictionary, stays: bool) -> Button:
	var game: Node3D = hud.game
	var player: Survivor = game.player
	var data: Dictionary = Survivor.WEAPONS[id]
	var mine: Dictionary = Skills.CLASSES[game.skills.chosen]
	var suits: bool = (WeaponFinds.FITS[game.skills.chosen] as Array).has(id)
	var panel := PanelContainer.new()
	var plate := UI.plate(false, 0.88, 14)
	if suits:
		plate.border_color = mine.color
	panel.add_theme_stylebox_override("panel", plate)
	panel.custom_minimum_size = Vector2(362, 0)
	row.add_child(panel)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	panel.add_child(list)
	var kind := Survivor.kind_of(id)
	list.add_child(hud.label("PASST ZU %s" % mine.label if suits else str(Survivor.KINDS[kind].label), 13, mine.color if suits else SurvivalHUD.MUTED, true))
	var show := WeaponShow.new()
	show.custom_minimum_size = Vector2(334, 170)
	list.add_child(show)
	show.show_weapon(id, rare.get("parts", []))
	list.add_child(hud.label(str(data.label), 24, SurvivalHUD.IVORY, true))
	if not rare.is_empty():
		_words(hud, list, HiveCaches.rare_title(id, rare), HiveCaches.GOLD)
	_words(hud, list, str(SurvivalHUD.SHOP_NOTES.get(id, "")), SurvivalHUD.MUTED, 56)
	var numbers: Dictionary = ShopScreen.figures(id)
	if not rare.is_empty():
		numbers = HiveCaches.rare_figures(numbers, rare)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 3)
	list.add_child(grid)
	for line: Array in [
		["SCHADEN", "%d × %d" % [int(data.pellets), int(round(float(numbers.harm) / int(data.pellets)))] if data.has("pellets") else str(int(round(numbers.harm)))],
		["FEUERRATE", "Einzeln" if data.get("semi", false) else "%d / min" % (int(round(float(numbers.rate) / 10.0)) * 10)],
		["MAGAZIN", "%d / %d" % [int(numbers.magazine), int(numbers.reserve)]],
		["NACHLADEN", ("%.1f s" % float(numbers.reload)).replace(".", ",")]
	]:
		var title := hud.label(str(line[0]), 12, SurvivalHUD.MUTED, true)
		title.custom_minimum_size.x = 130
		grid.add_child(title)
		grid.add_child(hud.label(str(line[1]), 15, SurvivalHUD.IVORY, true))
	var old := "" if player.inventory.has(id) else player.to_replace(id)
	var fate := "Du hast einen freien Platz dafür."
	if player.inventory.has(id):
		fate = "Du trägst sie schon: füllt ihre Munition auf."
	elif old != "":
		fate = "%s bleibt dafür hier liegen." % Survivor.WEAPONS[old].label if stays else "%s geht dafür, du bekommst %d ◈." % [Survivor.WEAPONS[old].label, game.trade_in(old)]
	_words(hud, list, fate, SurvivalHUD.AMBER if old != "" else SurvivalHUD.MINT, 40)
	var button := UI.big_button(hud, "NEHMEN", game.take_pick.bind(id), 334, 52)
	button.name = "Take_" + id
	list.add_child(button)
	return button

static func _words(hud: SurvivalHUD, parent: Control, text: String, tint: Color, tall: float = 0.0) -> void:
	var words := hud.label(text, 13, tint)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(334, tall)
	parent.add_child(words)
