class_name AbilityDial
extends Control
## The button of the character's ability on the HUD (SurvivorKit): a round key with its
## symbol, the letter to press under it, and a ring. Ready: lit, the ring whole, breathing.
## Running: the ring runs out in amber. Made ready again: dark, the ring fills, and the
## seconds stand in it. Nothing is shown for a character without one.

const SYMBOLS := preload("res://scripts/ui_symbols.gd")
const RADIUS := 18.0

var hud: CanvasLayer
var ready_flash := 0.0
var was_ready := true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	var kit: SurvivorKit = hud.game.kit
	visible = kit.ability() != ""
	if not visible:
		return
	var is_ready := kit.wait_left <= 0.0
	if is_ready and not was_ready:
		ready_flash = 1.0
	was_ready = is_ready
	ready_flash = maxf(0.0, ready_flash - delta * 1.4)
	queue_redraw()

func _draw() -> void:
	var kit: SurvivorKit = hud.game.kit
	var id := kit.ability()
	if id == "":
		return
	var middle := Vector2(size.x * 0.5, RADIUS + 4.0)
	var running := kit.active_left > 0.0
	var is_ready := kit.wait_left <= 0.0
	var tint: Color = SurvivalHUD.AMBER if running else (SurvivalHUD.CYAN if is_ready else SurvivalHUD.MUTED)
	draw_circle(middle, RADIUS, Color(0.02, 0.035, 0.05, 0.62))
	if is_ready:
		var breath := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
		draw_circle(middle, RADIUS, Color(tint.r, tint.g, tint.b, 0.08 + 0.07 * breath))
	if ready_flash > 0.0:
		draw_arc(middle, RADIUS + 9.0 * (1.0 - ready_flash), 0.0, TAU, 48, Color(tint.r, tint.g, tint.b, ready_flash), 2.0, true)
	draw_arc(middle, RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.14), 2.2, true)
	var share := 1.0
	if running:
		share = kit.active_left / maxf(0.01, kit.active_span)
	elif not is_ready:
		share = 1.0 - kit.wait_left / maxf(0.01, kit.wait_span)
	if share > 0.0:
		draw_arc(middle, RADIUS, -PI * 0.5, -PI * 0.5 + TAU * share, 48, tint, 2.2, true)
	var glyph := SYMBOLS.icon(str(SurvivorKit.ABILITIES[id].icon))
	var box := 18.0
	draw_texture_rect(glyph, Rect2(middle - Vector2(box, box) * 0.5, Vector2(box, box)), false, Color(tint.r, tint.g, tint.b, 1.0 if is_ready or running else 0.28))
	var font: Font = hud.display if hud.display != null else ThemeDB.fallback_font
	if not is_ready and not running:
		draw_string(font, middle + Vector2(-30, 5), str(ceili(kit.wait_left)), HORIZONTAL_ALIGNMENT_CENTER, 60, 15, SurvivalHUD.IVORY)
	# The key itself, drawn as one.
	var caption := str(hud.game.keys_of("ability", 1))
	var width := maxf(18, font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 8)
	var key := Rect2(middle + Vector2(-width * 0.5, RADIUS + 5.0), Vector2(width, 16))
	draw_rect(key, Color(0.02, 0.035, 0.05, 0.75))
	draw_rect(key, Color(tint.r, tint.g, tint.b, 0.9 if is_ready else 0.4), false, 1.5)
	draw_string(font, key.position + Vector2(0, 12.5), caption, HORIZONTAL_ALIGNMENT_CENTER, key.size.x, 12, SurvivalHUD.IVORY if is_ready else SurvivalHUD.MUTED)
