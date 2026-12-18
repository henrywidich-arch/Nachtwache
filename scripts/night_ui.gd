extends RefCounted
const UI = preload("res://scripts/ui_kit.gd")


static func backdrop(hud: SurvivalHUD, mission: int) -> void:
	# The farm already has a live camera. Pan the captured villa without building the Hive.
	if mission != 2:
		return
	var view := UI.picture("res://assets/menu/villa.png", hud.modal)
	view.modulate = Color(0.82, 0.87, 0.94)
	if not hud.display_options.motion:
		return
	view.scale = Vector2.ONE * 1.12
	view.position = Vector2(-14, -32)
	var drift := view.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	drift.tween_property(view, "position", Vector2(-112, -15), 21)
	drift.tween_property(view, "position", Vector2(-14, -32), 21)

static func home(hud: SurvivalHUD, column: VBoxContainer) -> void:
	var profile: Profile = hud.game.profile
	var rank := Skills.level_of(Skills.experience(profile.totals))
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 14)
	strip.add_child(hud.label("STUFE  %02d" % rank, 15, UI.GOLD, true))
	strip.add_child(hud.label("%d EINSÄTZE    /    %d SIEGE" % [profile.totals.missions, profile.totals.victories], 14, SurvivalHUD.IVORY, true))
	column.add_child(strip)
	column.move_child(strip, 1)
	for button in column.get_children():
		if button is Button:
			button.custom_minimum_size.y = 52 if button.get_index() == 3 else 42
			button.add_theme_font_size_override("font_size", 21)
	for pair in [["CHARAKTERE", "TRUPP & AUSRÜSTUNG"], ["KARRIERE", "FORTSCHRITT"], ["TESTRAUM", "TRAINING & SYSTEM"]]:
		for child in column.get_children():
			if child is Button and child.text.begins_with(pair[0]):
				var caption := hud.label(pair[1], 13, SurvivalHUD.MUTED, true)
				caption.custom_minimum_size.y = 23
				caption.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
				column.add_child(caption)
				column.move_child(caption, child.get_index())
				break
	var id := profile.mission
	if id not in [1,2]:
		return
	var block := VBoxContainer.new()
	block.name = "NextMission"
	block.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	block.position = Vector2(-464, -75)
	block.custom_minimum_size.x = 380
	block.add_theme_constant_override("separation", 5)
	hud.modal.add_child(block)
	var endless := (profile.hive_mode if id == 2 else profile.mode) == "endless"
	var mode := "ENDLOS" if endless else ("GESCHICHTE" if id == 1 else "MISSION")
	UI.section(hud, block, "EINSATZ  0%d    /    %s" % [id, mode])
	block.add_child(hud.label("HOF 19" if id == 1 else "DIE VILLA", 48, SurvivalHUD.IVORY, true))
	var line := "Überlebe so viele Runden wie möglich." if endless else ("Halte den Hof bis zum Morgengrauen." if id == 1 else "Finde den geheimen Zugang zum Hive.")
	block.add_child(hud.label(line, 16, SurvivalHUD.IVORY))
	block.add_child(hud.label("%s    ·    %s" % [profile.rules().label, duration(id, endless, profile.length)], 14, UI.GOLD, true))

static func duration(id: int, endless: bool, length: String) -> String:
	if endless:
		return "OHNE ZEITLIMIT"
	if id == 1:
		return "CA. 20–35 MIN"
	return "CA. %s MIN" % str({"short":"25–40", "medium":"35–50", "long":"45–65", "max":"55–75"}.get(length, "35–50"))

static func history(profile: Profile, id: int, mode: String, level: String, length: String) -> String:
	var best := 0
	var fastest := 0
	for run: Dictionary in profile.best(Profile.board(level, "villa" if id == 2 else mode)):
		if int(run.get("map_id", 0)) != id or str(run.get("variant", "")) != mode:
			continue
		if id == 2 and mode != "endless" and run.get("length", "") != length:
			continue
		best = maxi(best, int(run.score))
		if run.victory and (fastest == 0 or int(run.seconds) < fastest):
			fastest = int(run.seconds)
	if fastest > 0:
		return "Gespeicherte Bestzeit   %02d:%02d" % [fastest / 60, fastest % 60]
	if best > 0:
		return "Bester Punktestand   %d" % best
	return "Einstiegstipp   Normal mit zwei Begleitern" if id == 1 else "Einstiegstipp   Kurze Route mit Begleitern"

static func companion(hud: SurvivalHUD, tile: Button, id: String, portrait: TextureRect) -> void:
	var note := str(Profile.SKINS[id].note).replace("von Anfang an", "Von Anfang an")
	if id in ["viper", "scorpion", "raven"]:
		note = "Truppmitglied mit Funkmeldungen" if hud.game.profile.may_pick(id) else hud.game.profile.progress(id)
	if tile.tooltip_text.is_empty():
		tile.tooltip_text = str(Profile.SKINS[id].label) + "\n" + note
	var description := tile.tooltip_text.get_slice("\n", tile.tooltip_text.count("\n"))
	tile.tooltip_text = ""
	var reveal := func() -> void:
		if hud.modal.get_node_or_null("CompanionDetail") != null:
			return
		var card := UI.panel(false, 0.98, 9)
		card.name = "CompanionDetail"
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.modal.add_child(card)
		card.position = Vector2(836, 132)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)
		row.add_child(UI.icon_rect(portrait.texture, 86))
		var copy := VBoxContainer.new()
		copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(copy)
		copy.add_child(hud.label(str(Profile.SKINS[id].label), 21, UI.GOLD, true))
		var detail := hud.label(description, 14, SurvivalHUD.IVORY)
		detail.custom_minimum_size.x = 240
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		copy.add_child(detail)
		for node in card.find_children("*", "Control", true, false):
			node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var close := func() -> void:
		var card := hud.modal.get_node_or_null("CompanionDetail")
		if card != null:
			hud.modal.remove_child(card)
			card.queue_free()
	tile.mouse_entered.connect(reveal)
	tile.mouse_exited.connect(close)
	tile.focus_entered.connect(reveal)
	tile.focus_exited.connect(close)
