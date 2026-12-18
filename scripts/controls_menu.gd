extends RefCounted
## Read the actual bindings, with one roomy category at a time.
const GROUPS := {
	"movement": {"title": "BEWEGUNG", "actions": ["move_forward", "move_left", "move_back", "move_right", "#Maus", "sprint", "jump", "crouch", "show_way"]},
	"combat": {"title": "WAFFEN", "actions": ["fire", "aim", "reload", "melee", "weapon_1", "weapon_2", "weapon_3", "weapon_4", "weapon_5", "cycle_prev", "cycle_next"]},
	"equipment": {"title": "AUSRÜSTUNG", "actions": ["interact", "ability", "flashlight", "syringe", "throw_grenade", "throw_flash", "throw_molotov", "throw_heal", "place_claymore", "place_medpack"]},
	"team": {"title": "TEAM & MENÜ", "actions": ["squad_follow", "squad_hold", "squad_free", "next_wave", "scoreboard", "pause", "fullscreen", "test_menu", "skip_round", "test_flight", "plan_toggle", "plan_point", "plan_line", "plan_edit", "plan_delete", "plan_shot"]}
}

const UI := preload("res://scripts/ui_kit.gd")
const HELP := "Taste anklicken, dann neu belegen. Belegte Tasten tauschen die Plätze. Esc bricht ab."

static func listen(hud: SurvivalHUD, action: String, slot: int) -> void:
	hud.rebind_action = action
	hud.rebind_slot = slot
	var cap: Button = hud.modal.find_child("Bind_%s_%d" % [action, slot], true, false)
	cap.text = "DRÜCKEN …"
	cap.release_focus()
	var hint: Label = hud.modal.find_child("BindingHint", true, false)
	hint.text = "Taste oder Maustaste drücken  ·  Esc zum Abbrechen"

static func refresh(hud: SurvivalHUD, message: String = "") -> void:
	var scroll: ScrollContainer = hud.modal.find_child("BindingScroll", true, false)
	hud.controls_scroll = scroll.scroll_vertical
	hud.controls_message = message
	hud.show_menu("controls")

static func capture(hud: SurvivalHUD, event: InputEvent) -> bool:
	var code := 0
	if event is InputEventKey:
		if not event.pressed or event.echo:
			return true
		code = event.physical_keycode if event.physical_keycode else event.keycode
		if code == KEY_ESCAPE:
			refresh(hud)
			return true
	elif event is InputEventMouseButton:
		if not event.pressed:
			return true
		code = -int(event.button_index)
	else:
		return false
	if code == 0 or code == KEY_UNKNOWN or (code < 0 and not hud.game.MOUSE_NAMES.has(code)):
		return true
	var result: String = hud.game.bind_key(hud.rebind_action, hud.rebind_slot, code)
	refresh(hud, result)
	return true

static func clear_second(hud: SurvivalHUD, action: String) -> void:
	hud.game.bind_key(action, 1, 0)
	refresh(hud)

static func reset(hud: SurvivalHUD) -> void:
	hud.game.restore_bindings({})
	hud.game.keep_setting("controls", "bindings", {})
	refresh(hud, "Standardbelegung wiederhergestellt.")

static func build(hud: SurvivalHUD, column: VBoxContainer) -> Control:
	hud.page_header(column, "STEUERUNG", "settings")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	column.add_child(tabs)
	var selected: Button
	for id: String in GROUPS:
		var tab := hud._chip(str(GROUPS[id].title), func() -> void:
			hud.controls_scroll = 0
			hud.controls_message = ""
			hud.controls_tab = id
			hud.show_menu("controls"), hud.controls_tab == id, 220)
		tab.name = id
		tab.add_theme_font_size_override("font_size", 17)
		tab.custom_minimum_size.y = 42
		tabs.add_child(tab)
		if hud.controls_tab == id:
			selected = tab
	var reset_button := UI.flat_button(hud, "STANDARD", reset.bind(hud), false, 154, 42, 16)
	reset_button.name = "ResetBindings"
	reset_button.tooltip_text = "Alle Tasten auf Standard zurücksetzen"
	tabs.add_child(reset_button)
	var hint := hud.label(HELP if hud.controls_message == "" else hud.controls_message, 16, SurvivalHUD.CYAN)
	hint.name = "BindingHint"
	column.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.name = "BindingScroll"
	scroll.custom_minimum_size = Vector2(1112, 418)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var bindings := VBoxContainer.new()
	bindings.name = "ControlsBindings"
	bindings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bindings.add_theme_constant_override("separation", 7)
	scroll.add_child(bindings)
	var rows: Array = hud.key_rows()
	for index in range(hud.KEY_HELP.size()):
		if not (GROUPS[hud.controls_tab].actions as Array).has(hud.KEY_HELP[index][0][0]):
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 24)
		bindings.add_child(row)
		var action := str(hud.KEY_HELP[index][0][0])
		var caps := HBoxContainer.new()
		caps.custom_minimum_size = Vector2(370, 40)
		row.add_child(caps)
		if action.begins_with("#"):
			caps.add_child(hud.label(str(rows[index][0]), 18, SurvivalHUD.MUTED))
		else:
			var keys: Array = hud.game.bindings[action]
			for slot in 2:
				var title: String = hud.game.key_name(keys[slot]) if slot < keys.size() else "+ Zweittaste"
				var cap := UI.flat_button(hud, title, listen.bind(hud, action, slot), false, 154, 40, 16)
				cap.name = "Bind_%s_%d" % [action, slot]
				cap.clip_text = true
				cap.tooltip_text = title
				caps.add_child(cap)
			if keys.size() > 1:
				var remove := UI.flat_button(hud, "×", clear_second.bind(hud, action), false, 40, 40, 19)
				remove.tooltip_text = "Zweittaste entfernen"
				caps.add_child(remove)
		var description := hud.label(str(rows[index][1]), 21, SurvivalHUD.IVORY)
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		description.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(description)
	scroll.set_deferred("scroll_vertical", hud.controls_scroll)
	return selected
