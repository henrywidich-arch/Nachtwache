extends RefCounted
## (v1.00, Henry) The shop between the missions, page CHARAKTERE of the main menu: what the
## DIENSTMARKEN of the missions buy for good - characters (SurvivorKit.WHO) and their
## upgrades - and, on the second tab, gear for a few days and crates (Rewards).
## A character is looked at from all sides before he is bought.

const UI := preload("res://scripts/ui_kit.gd")
const SYMBOLS := preload("res://scripts/ui_symbols.gd")
## Gear for some days, and a crate: what they cost.
const RENT_DAYS := 3
const RENT := 120
const CRATES := {"plain": 90, "hard": 220}
static var tab := "who"

static func build(hud: SurvivalHUD, column: VBoxContainer) -> Control:
	var profile: Profile = hud.game.profile
	UI.header(hud, column, "CHARAKTERE" if tab == "who" else "AUSRÜSTUNG", "DIENSTMARKEN BEKOMMST DU FÜR JEDEN EINSATZ, DEN DU ZU ENDE SPIELST  ·  WAS DU KAUFST, BLEIBT" if tab == "who" else "FÜR EIN PAAR TAGE  ·  LIEGT DANACH IM SPIND, DIE ZEIT LÄUFT AB DEM ANLEGEN", "main")
	_purse(hud, column, profile)
	if tab == "gear":
		return _gear(hud, column)
	return _who(hud, column)

static func _open(hud: SurvivalHUD, to: String) -> void:
	tab = to
	hud.show_menu("skins")

## What he has, at the top right, and the two tabs beside it.
static func _purse(hud: SurvivalHUD, column: VBoxContainer, profile: Profile) -> void:
	var row := HBoxContainer.new()
	row.name = "Purse"
	row.add_theme_constant_override("separation", 8)
	hud.modal.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.offset_top = 30
	row.offset_right = -84
	row.offset_left = -84
	row.add_child(UI.flat_button(hud, "CHARAKTERE", _open.bind(hud, "who"), tab == "who", 150, 40))
	row.add_child(UI.flat_button(hud, "AUSRÜSTUNG", _open.bind(hud, "gear"), tab == "gear", 150, 40))
	var box := UI.panel(false, 0.9, 7.0)
	var inside := HBoxContainer.new()
	inside.add_theme_constant_override("separation", 8)
	inside.add_child(UI.icon_rect(SYMBOLS.icon("tag"), 24, UI.GOLD))
	inside.add_child(hud.label("%d" % profile.marks, 24, UI.GOLD, true))
	inside.add_child(hud.label("DIENSTMARKEN", 12, SurvivalHUD.MUTED, true))
	box.add_child(inside)
	row.add_child(box)

static func _who(hud: SurvivalHUD, column: VBoxContainer) -> Control:
	var game: Node3D = hud.game
	var profile: Profile = game.profile
	if not SurvivorKit.WHO.has(hud.skin_pick):
		hud.skin_pick = profile.skin
	var id: String = hud.skin_pick
	var data: Dictionary = SurvivorKit.WHO[id]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	column.add_child(row)
	# Left: who there is.
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 250
	list.add_theme_constant_override("separation", 3)
	row.add_child(list)
	for other: String in SurvivorKit.WHO:
		var own: bool = profile.playable(other)
		var words := str(Profile.SKINS[other].label)
		var line := UI.flat_button(hud, words, _choose.bind(hud, other), other == id, 250, 42, 15)
		line.name = "Who_" + other
		line.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var face := UI.face(profile.outfit(other))
		if face != null:
			line.icon = face
			line.expand_icon = true
			line.add_theme_constant_override("icon_max_width", 32)
			line.add_theme_constant_override("h_separation", 10)
		var side := hud.label("✓" if profile.skin == other else ("" if own else "%d" % int(SurvivorKit.WHO[other].price)), 14, UI.INK if other == id else (UI.MINT if own else UI.GOLD), true)
		side.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if other == id:
			side.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		side.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		side.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		side.offset_right = -12
		side.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(side)
		list.add_child(line)
	# Middle: himself, and what can be done with him.
	var middle := VBoxContainer.new()
	middle.custom_minimum_size.x = 330
	middle.add_theme_constant_override("separation", 8)
	row.add_child(middle)
	var stage := UI.panel(false, 0.5, 2.0)
	var preview := WeaponShow.new()
	preview.name = "SkinPreview"
	preview.custom_minimum_size = Vector2(326, 400)
	stage.add_child(preview)
	middle.add_child(stage)
	preview.show_soldier(profile.outfit(id))
	var owned: bool = profile.playable(id)
	var act: Button
	if profile.skin == id:
		act = UI.flat_button(hud, "WIRD GESPIELT  ✓", hud._wear.bind(id), true, 330, 46, 18)
		act.disabled = true
	elif owned:
		act = UI.flat_button(hud, "SPIELEN", hud._wear.bind(id), true, 330, 46, 18)
	else:
		var price := int(data.price)
		act = UI.flat_button(hud, "KAUFEN  ·  %d" % price, _buy.bind(hud, id), true, 330, 46, 18)
		act.icon = SYMBOLS.icon("tag")
		act.add_theme_color_override("icon_normal_color", UI.INK)
		act.add_theme_color_override("icon_hover_color", UI.INK)
		act.add_theme_color_override("icon_focus_color", UI.INK)
		act.add_theme_color_override("icon_pressed_color", UI.INK)
		act.add_theme_color_override("icon_disabled_color", Color(UI.INK, 0.6))
		act.add_theme_constant_override("icon_max_width", 22)
		act.expand_icon = false
		act.disabled = profile.marks < price
	act.name = "Act"
	middle.add_child(act)
	if id == "viper":
		var outfits := HBoxContainer.new()
		for bot in [false, true]:
			var stealth := profile.outfit(id, bot) == "viper_stealth"
			var title := ("BOT" if bot else "DU") + (" · STEALTH" if stealth else " · KLASSIK")
			var choice := UI.flat_button(hud, title, _outfit.bind(hud, bot), stealth, 162, 34, 13)
			choice.name = "ViperBot" if bot else "ViperPlayer"
			choice.tooltip_text = "Outfit wechseln und in der Vorschau ansehen"
			outfits.add_child(choice)
		middle.add_child(outfits)
	if bool(Profile.SKINS[id].bot) and profile.unlocked(id):
		var in_squad: bool = profile.picks.has(id)
		var join := UI.flat_button(hud, "KOMMT ALS BEGLEITER MIT  ✓" if in_squad else "ALS BEGLEITER MITNEHMEN", hud._enlist.bind(id), false, 330, 32, 13)
		join.disabled = in_squad
		middle.add_child(join)
	# Right: what he can do.
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 466
	right.add_theme_constant_override("separation", 6)
	row.add_child(right)
	right.add_child(hud.label(str(Profile.SKINS[id].label), 30, SurvivalHUD.IVORY, true))
	_words(hud, right, str(data.text), 15, SurvivalHUD.MUTED)
	if not (data.perks as Array).is_empty():
		hud._gap(right, 2)
		UI.section(hud, right, "IMMER DABEI", 13)
		for perk: String in data.perks:
			_words(hud, right, "+  " + perk, 15, SurvivalHUD.IVORY)
	if str(data.ability) != "":
		hud._gap(right, 2)
		UI.section(hud, right, "FÄHIGKEIT  ·  TASTE %s" % hud.game.keys_of("ability", 1), 13)
		right.add_child(_ability(hud, str(data.ability)))
	if not (data.lines as Array).is_empty():
		hud._gap(right, 2)
		UI.section(hud, right, "AUSBAU", 13)
		for i in range((data.lines as Array).size()):
			right.add_child(_line(hud, id, i, owned))
	var missions := int(profile.service.get(id, 0))
	var bonus := profile.service_bonus(id)
	var next := ""
	for step: Array in Profile.SERVICE:
		if missions < int(step[0]):
			next = "  ·  ab %d Einsätzen +%d %% Dienstmarken" % [int(step[0]), roundi(float(step[1]) * 100.0)]
			break
	if owned:
		_words(hud, right, "%d Einsätze mit ihm%s%s" % [missions, "" if bonus <= 0.0 else "  ·  +%d %% Dienstmarken" % roundi(bonus * 100.0), next], 13, SurvivalHUD.MUTED)
	return act if not act.disabled else list.get_child(0)

static func _words(hud: SurvivalHUD, parent: Control, text: String, size: int, tint: Color) -> Label:
	var words := hud.label(text, size, tint)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size.x = 460
	parent.add_child(words)
	return words

static func _ability(hud: SurvivalHUD, id: String) -> Control:
	var data: Dictionary = SurvivorKit.ABILITIES[id]
	var box := UI.panel(false, 0.7, 9.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(UI.icon_rect(SYMBOLS.icon(str(data.icon)), 38, SurvivalHUD.CYAN))
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.add_child(hud.label(str(data.label), 17, SurvivalHUD.CYAN, true))
	var note := hud.label(str(data.note), 13, SurvivalHUD.IVORY)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 385
	words.add_child(note)
	var span := "" if float(data.seconds) <= 0.0 else "hält %d s  ·  " % int(data.seconds)
	words.add_child(hud.label("%sbereit nach %d s" % [span, int(data.wait)], 12, SurvivalHUD.MUTED))
	row.add_child(words)
	box.add_child(row)
	return box

## One line of upgrades: its name, three marks, and what the next one costs.
static func _line(hud: SurvivalHUD, id: String, index: int, owned: bool) -> Control:
	var profile: Profile = hud.game.profile
	var data: Array = SurvivorKit.WHO[id].lines[index]
	var row := HBoxContainer.new()
	row.name = "Line%d" % index
	row.add_theme_constant_override("separation", 12)
	var words := VBoxContainer.new()
	words.custom_minimum_size.x = 250
	words.add_theme_constant_override("separation", -2)
	words.add_child(hud.label(str(data[0]), 15, SurvivalHUD.IVORY, true))
	words.add_child(hud.label(str(data[3]), 12, SurvivalHUD.MUTED))
	row.add_child(words)
	var now := profile.rank(id, index)
	var dots := HBoxContainer.new()
	dots.add_theme_constant_override("separation", 5)
	dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in range(SurvivorKit.RANKS):
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(22, 8)
		dot.color = UI.GOLD if i < now else Color(1, 1, 1, 0.12)
		dots.add_child(dot)
	row.add_child(dots)
	var cost := profile.rank_price(id, index)
	if cost > 0:
		var button := UI.flat_button(hud, "%d" % cost, _raise.bind(hud, id, index), false, 92, 34, 15)
		button.name = "Raise"
		button.icon = SYMBOLS.icon("tag")
		button.add_theme_constant_override("icon_max_width", 18)
		button.disabled = not owned or profile.marks < cost
		row.add_child(button)
	else:
		var full := hud.label("VOLL", 14, UI.GOLD, true)
		full.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(full)
	return row

static func _outfit(hud: SurvivalHUD, bot: bool) -> void:
	var profile: Profile = hud.game.profile
	if bot:
		profile.stealth_bot = not profile.stealth_bot
	else:
		profile.stealth_player = not profile.stealth_player
	profile.save()
	hud.game.net.update_skin()
	hud.game.net.broadcast_lobby()
	_choose(hud, "viper")
	var preview := hud.find_child("SkinPreview", true, false) as WeaponShow
	if preview != null:
		preview.show_soldier(profile.outfit("viper", bot))

static func _choose(hud: SurvivalHUD, id: String) -> void:
	hud.skin_pick = id
	hud.show_menu("skins")

static func _buy(hud: SurvivalHUD, id: String) -> void:
	if hud.game.profile.buy(id):
		hud.game.sounds.play_menu("buy")
		# (Who buys somebody wants to play him.)
		hud._wear(id)

static func _raise(hud: SurvivalHUD, id: String, index: int) -> void:
	if hud.game.profile.raise(id, index):
		hud.game.sounds.play_menu("buy")
		hud.show_menu("skins")

# ---------------------------------------------------------------- gear and crates

static func _gear(hud: SurvivalHUD, column: VBoxContainer) -> Control:
	var game: Node3D = hud.game
	var profile: Profile = game.profile
	var rewards: Rewards = game.rewards
	var first: Control = null
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	column.add_child(grid)
	for id: String in Rewards.GEAR:
		var have := rewards.left_words(id) if rewards.has_item(id) else ""
		var button := _card(hud, grid, str(Rewards.GEAR[id].label), str(Rewards.SHORT[id]), id, "%d TAGE" % RENT_DAYS, have, RENT, func() -> void:
			if profile.marks < RENT:
				return
			profile.marks -= RENT
			profile.save()
			rewards.add(id, RENT_DAYS)
			game.sounds.play_menu("buy")
			hud.show_menu("skins"))
		button.name = "Gear_" + id
		if first == null:
			first = button
	for tier: String in CRATES:
		var cost := int(CRATES[tier])
		var button := _card(hud, grid, str(Rewards.TIERS[tier].label), "Waffenskin oder Ausrüstung", "crate", "ÖFFNEN UNTER KISTEN", "%d bereit" % int(rewards.stock.get(tier, 0)), cost, func() -> void:
			if profile.marks < cost:
				return
			profile.marks -= cost
			profile.save()
			rewards.grant_crate(tier)
			game.sounds.play_menu("buy")
			hud.show_menu("skins"))
		button.name = "Crate_" + tier
	return first

static func _card(hud: SurvivalHUD, parent: Control, title: String, note: String, icon: String, span: String, have: String, cost: int, buy: Callable) -> Button:
	var box := UI.panel(false, 0.85, 12.0)
	box.custom_minimum_size = Vector2(362, 122)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 4)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	top.add_child(UI.icon_rect(SYMBOLS.item(icon), 52))
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -1)
	words.add_child(hud.label(title, 18, SurvivalHUD.IVORY, true))
	words.add_child(hud.label(note, 13, SurvivalHUD.MUTED))
	top.add_child(words)
	inside.add_child(top)
	inside.add_child(hud.label(span + ("" if have == "" else "  ·  " + have), 12, SurvivalHUD.MUTED, true))
	var button := UI.flat_button(hud, "%d" % cost, buy, false, 120, 36, 16)
	button.icon = SYMBOLS.icon("tag")
	button.add_theme_constant_override("icon_max_width", 20)
	button.disabled = hud.game.profile.marks < cost
	inside.add_child(button)
	box.add_child(inside)
	parent.add_child(box)
	return button
