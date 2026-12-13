class_name BuffStrip
extends Control
## (v1.00, Henry) What works on the survivor right now, as very small symbols in a row at the
## bottom of the screen: each in a thin ring that runs out with it. Good things are green or
## blue, bad ones amber or red. They take the place of the banners that used to say it.

const SYMBOLS := preload("res://scripts/ui_symbols.gd")
const RADIUS := 10.0
const GAP := 27.0
const GOOD := Color("7fe0b0")
const BAD := Color("ff9a4d")
const WORSE := Color("ff5a4d")

var hud: CanvasLayer
## The most that was ever left of an effect since it began, for the ring.
var spans: Dictionary = {}
var shown: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	shown = entries()
	for id: String in spans.keys():
		if not shown.any(func(entry: Array) -> bool: return entry[0] == id):
			spans.erase(id)
	queue_redraw()

## What is at work: [id, symbol, colour, what is left of it (seconds, or a share with span 1), span or 0].
func entries() -> Array:
	var player: Survivor = hud.game.player
	var kit: SurvivorKit = hud.game.kit
	var out: Array = []
	if player == null or kit == null:
		return out
	if player.ward_left > 0.0:
		out.append(["ward", "shield", SurvivalHUD.CYAN, player.ward_left, 0.0])
	if player.buff_left > 0.0:
		out.append(["buff", "heal", GOOD, player.buff_left, 0.0])
	if player.power_left > 0.0:
		out.append(["power", "bolt", GOOD, player.power_left, 0.0])
	if kit.active_left > 0.0 and kit.ability() != "":
		out.append(["ability", str(SurvivorKit.ABILITIES[kit.ability()].icon), SurvivalHUD.AMBER, kit.active_left, kit.active_span])
	if kit.gain != "":
		out.append(["gain", {"toxic": "heal", "slow": "speed", "blind": "eye", "scent": "ghost"}.get(kit.gain, "mask"), GOOD, kit.gain_left, SurvivorKit.GAIN_LASTS])
	if player.in_gas:
		if player.filter_left > 0.0:
			out.append(["mask", "mask", SurvivalHUD.CYAN, player.filter_left, player.filter_capacity()])
		else:
			out.append(["gas", "cloud", WORSE, 1.0, 1.0])
	if kit.scent_left > 0.0:
		out.append(["scent", "drop", BAD, kit.scent_left, SurvivorKit.SCENT_LASTS])
	if kit.drowsy > 0.05:
		out.append(["drowsy", "speed", BAD, kit.drowsy, 1.0])
	if kit.dazzled > 0.05:
		out.append(["dazzled", "eye", BAD, kit.dazzled, 1.0])
	return out

func _draw() -> void:
	var x := (size.x - (shown.size() - 1) * GAP) * 0.5
	for entry: Array in shown:
		var id := str(entry[0])
		var left := float(entry[3])
		spans[id] = maxf(float(spans.get(id, 0.0)), left)
		var span := float(entry[4]) if float(entry[4]) > 0.0 else float(spans[id])
		var tint: Color = entry[2]
		var at := Vector2(x, size.y * 0.5)
		draw_circle(at, RADIUS, Color(0.02, 0.035, 0.05, 0.5))
		draw_arc(at, RADIUS, -PI * 0.5, -PI * 0.5 + TAU * clampf(left / maxf(0.01, span), 0.0, 1.0), 28, Color(tint, 0.9), 1.6, true)
		draw_texture_rect(SYMBOLS.icon(str(entry[1])), Rect2(at - Vector2(6, 6), Vector2(12, 12)), false, tint)
		x += GAP
