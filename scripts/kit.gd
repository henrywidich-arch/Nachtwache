class_name SurvivorKit
extends Node
## (v1.00, Henry) What the character the player wears can do (WHO): small gains that are
## always there, an ability on its own key (use_ability, [Z]) and three lines of upgrades
## that are bought for good with DIENSTMARKEN (Profile.marks). Beside it what every gas
## does to whoever breathes it (breathe) and what is worn of the gear that was found
## (GEAR_VALUES, Rewards.GEAR).
##
## Every machine of a co-op match works out its own player; what the infected have to know
## of the partner's comes with his state as a number (flags / NetLink._state).

## base: what is always there. lines: the upgrades, each `step` more per rank on `key`.
## ability: one of ABILITIES. price: DIENSTMARKEN, once.
const WHO := {
	"main": {"price": 0, "ability": "", "base": {}, "text": "Der Soldat ohne Besonderheiten. Er gehört dir von Anfang an.", "perks": [], "lines": []},
	"dude_shorts": {"price": 200, "ability": "erfrischung", "base": {"luck": 0.2},
		"text": "Hat immer mehr Glück als Verstand.", "perks": ["Gegner lassen 20 % öfter etwas fallen"],
		"lines": [["GLÜCKSPILZ", "luck", 0.1, "Noch öfter Beute"], ["GRÖSSERE FLASCHE", "power", 0.25, "Erfrischung heilt mehr"], ["KÜHLBOX", "wait", 0.12, "Erfrischung ist schneller wieder da"]]},
	"albert": {"price": 0, "ability": "dash", "base": {},
		"text": "Geht auf kurze Distanz und löst sich blitzschnell aus dem Getümmel.", "perks": [],
		"lines": [["ANTRITT", "dash_range", 0.25, "Dash reicht 25 cm weiter"], ["ATEMPAUSE", "wait", 0.06, "Dash lädt schneller auf"], ["FINGERFERTIG", "reload", 0.035, "Schneller nachladen"]]},
	"viper": {"price": 300, "ability": "adrenalin", "base": {"speed": 0.05, "reload": 0.1, "dodge": 0.08},
		"text": "Schnell, wendig und schwer zu treffen.", "perks": ["5 % schneller zu Fuß", "Lädt 10 % schneller nach", "8 % der Hiebe gehen ins Leere"],
		"lines": [["LEICHTE SOHLEN", "speed", 0.015, "Noch schneller zu Fuß"], ["REFLEXE", "dodge", 0.03, "Mehr Hiebe gehen ins Leere"], ["HERZSCHLAG", "time", 0.2, "Adrenalin hält länger"]]},
	"scorpion": {"price": 300, "ability": "giftwolke", "base": {"filter": 20.0, "mask": 0.5, "gas": 1.0, "harm_gas": 0.3},
		"text": "Zu Hause, wo andere husten.", "perks": ["Eingebauter Gasschutz für 20 s", "Jede Gasmaske hält 50 % länger", "Seine Maske wirkt eine Stufe besser"],
		"lines": [["FILTERPATRONEN", "filter", 10.0, "Eingebauter Gasschutz hält länger"], ["DICHTUNG", "mask", 0.25, "Gasmasken halten länger"], ["GIFTDRÜSE", "time", 0.25, "Lähmwolke hält länger"]]},
	"dude_turtleneck": {"price": 350, "ability": "nachlieferung", "base": {"shop": 0.1, "marks": 0.1},
		"text": "Kennt jemanden, der jemanden kennt.", "perks": ["10 % Rabatt im Waffenshop", "10 % mehr Dienstmarken"],
		"lines": [["STAMMKUNDE", "shop", 0.03, "Mehr Rabatt im Waffenshop"], ["BUCHHALTER", "marks", 0.05, "Mehr Dienstmarken"], ["KURZE WEGE", "wait", 0.12, "Nachlieferung kommt öfter"]]},
	"raven": {"price": 400, "ability": "falkenblick", "base": {"headshot": 0.08, "luck": 0.1},
		"text": "Sieht alles und trifft genau.", "perks": ["Kopftreffer machen 8 % mehr Schaden", "Gegner lassen 10 % öfter etwas fallen"],
		"lines": [["RUHIGE HAND", "headshot", 0.03, "Kopftreffer machen mehr Schaden"], ["SPÜRNASE", "luck", 0.08, "Öfter Beute"], ["SCHARFER BLICK", "time", 0.25, "Falkenblick hält länger"]]},
	"cru": {"price": 450, "ability": "bollwerk", "base": {"harm_shot": 0.25, "armour": 25.0},
		"text": "Geborgte Panzerung, ehrlich verdient.", "perks": ["25 % weniger Schaden durch Kugeln und Granaten der C.R.U.", "Startet mit 25 Rüstung"],
		"lines": [["PLATTENTRÄGER", "armour", 15.0, "Startet mit mehr Rüstung"], ["KERAMIK", "harm_shot", 0.07, "Kugeln tun weniger weh"], ["STANDFEST", "time", 0.2, "Bollwerk hält länger"]]},
	"cru2": {"price": 500, "ability": "dauerfeuer", "base": {"harm_blast": 0.25, "reload": 0.05},
		"text": "Geht als Erster durch die Tür.", "perks": ["25 % weniger Schaden durch Explosionen", "Lädt 5 % schneller nach"],
		"lines": [["SPRENGSCHILD", "harm_blast", 0.07, "Explosionen tun weniger weh"], ["GRIFFWECHSEL", "reload", 0.04, "Lädt schneller nach"], ["LANGER GURT", "time", 0.2, "Dauerfeuer hält länger"]]},
	"havoc": {"price": 600, "ability": "druckwelle", "base": {"harm_blast": 0.5, "grenades": 1.0},
		"text": "Sprengstoff ist seine Muttersprache.", "perks": ["50 % weniger Schaden durch Explosionen", "Startet mit einer Splittergranate"],
		"lines": [["GRANATENGÜRTEL", "grenades", 1.0, "Startet mit mehr Granaten"], ["GEHÄRTET", "harm_blast", 0.08, "Explosionen tun weniger weh"], ["WUCHT", "power", 0.2, "Druckwelle reicht weiter"]]},
	"phantom": {"price": 650, "ability": "scan", "base": {"sense": 25.0, "intel": 1.0, "luck": 0.05},
		"text": "Findet, was andere übersehen.", "perks": ["Sieht Kisten und Ausrüstung durch Wände", "Nur für ihn liegen Datenkapseln im Einsatz"],
		"lines": [["REICHWEITE", "sense", 8.0, "Sieht weiter durch Wände"], ["DECHIFFRIERER", "intel", 0.35, "Datenkapseln sind mehr wert"], ["SIGNAL", "wait", 0.12, "Scan ist schneller wieder da"]]},
	"ghost": {"price": 700, "ability": "tarnung", "base": {"quiet": 1.0, "speed": 0.03},
		"text": "Man hat ihn nie kommen sehen.", "perks": ["Infizierte greifen lieber andere an", "3 % schneller zu Fuß"],
		"lines": [["TARNFELD", "time", 0.15, "Tarnung hält länger"], ["LADESPULE", "wait", 0.1, "Tarnung ist schneller wieder da"], ["LAUTLOS", "speed", 0.015, "Noch schneller zu Fuß"]]}
}
const RANKS := 3
const RANK_PRICES := [100, 200, 350]
## seconds: how long it lasts (0: at once). wait: until it can be used again.
const ABILITIES := {
	"erfrischung": {"label": "ERFRISCHUNG", "icon": "drop", "seconds": 5.0, "wait": 60.0, "note": "Heilt dich in 5 Sekunden um 40 Leben."},
	"dash": {"label": "DASH", "icon": "speed", "seconds": 0.0, "wait": 6.0, "note": "Am Boden 4 m in Bewegungsrichtung ausweichen. Ohne Richtung nach vorn. Kein Schutz vor Treffern."},
	"adrenalin": {"label": "ADRENALIN", "icon": "speed", "seconds": 6.0, "wait": 50.0, "note": "Läuft und lädt deutlich schneller, weicht öfter aus."},
	"giftwolke": {"label": "LÄHMWOLKE", "icon": "cloud", "seconds": 7.0, "wait": 50.0, "note": "Eine Wolke, in der Infizierte nur noch halb so schnell sind."},
	"nachlieferung": {"label": "NACHLIEFERUNG", "icon": "crate", "seconds": 0.0, "wait": 120.0, "note": "Weste, Munition und Verband fallen dir vor die Füße."},
	"falkenblick": {"label": "FALKENBLICK", "icon": "eye", "seconds": 8.0, "wait": 45.0, "note": "Zeigt alle Gegner im Umkreis von 40 Metern durch Wände."},
	"bollwerk": {"label": "BOLLWERK", "icon": "shield", "seconds": 5.0, "wait": 60.0, "note": "Du steckst 60 % weniger ein."},
	"dauerfeuer": {"label": "DAUERFEUER", "icon": "bolt", "seconds": 6.0, "wait": 60.0, "note": "Schießen verbraucht keine Munition."},
	"druckwelle": {"label": "DRUCKWELLE", "icon": "wave", "seconds": 0.0, "wait": 40.0, "note": "Wirft alles zurück, was dir zu nahe kommt."},
	"tarnung": {"label": "TARNUNG", "icon": "ghost", "seconds": 8.0, "wait": 75.0, "note": "Unsichtbar: Gegner greifen dich nicht an und suchen dich dort, wo du verschwunden bist."},
	"scan": {"label": "SCAN", "icon": "scan", "seconds": 10.0, "wait": 60.0, "note": "Zeigt alles Wertvolle auf der ganzen Karte und Gegner in der Nähe."}
}
## What found gear gives while it is worn (the rest of it: Rewards.put_on).
const GEAR_VALUES := {"stiefel": {"speed": 0.06}, "handschuhe": {"reload": 0.1}, "helm": {"harm_blast": 0.25}, "tragegurt": {"heavy": 1.0}}

## The gases: until the sedative has its full weight, until the lure clings, and how long
## it goes on clinging in clean air.
const SLOW_TO := 0.58
const SCENT_AFTER := 4.0
const SCENT_LASTS := 10.0
## What a good mask makes of them goes on for a moment outside.
const GAIN_LASTS := 5.0
const CLOUD_REACH := 7.0
const TAME_REACH := 9.0
const WAVE_REACH := 6.5
## Bits of flags(). From 8 on: the luck in percent.
const VEILED := 1
const SCENTED := 2
const TAME := 4
const TAMER := 8
const QUIET := 16
const CLOUD := 32

var game: Node3D
## In the test room: the character to try out ("" = the one that is worn).
var trial := ""
## Gear worn in this run: from the locker, and what was found tonight.
var gear: Array = []
var active_left := 0.0
var active_span := 1.0
var wait_left := 0.0
var wait_span := 1.0
## Where he vanished, or where his cloud stands.
var spot := Vector3.ZERO
## What he breathes ("" = clean air) and whether a filter keeps it from him.
var gas := ""
var masked := false
## 0..1: how far the sedative, the nerve gas have got; seconds under the lure, and of its smell.
var drowsy := 0.0
var dazzled := 0.0
var lured := 0.0
var scent_left := 0.0
## What a good mask gives: the gas, how good, seconds left.
var gain := ""
var gain_tier := 0
var gain_left := 0.0
var rouse_left := 0.0

# ---------------------------------------------------------------- who he is

func who() -> String:
	if trial != "" and game.sandbox != null and game.sandbox.on:
		return trial
	return str(game.profile.skin) if WHO.has(str(game.profile.skin)) else "main"

func ability() -> String:
	return str(WHO[who()].ability)

## What one character has of something, his upgrades counted in.
func value_of(id: String, key: String) -> float:
	var data: Dictionary = WHO[id]
	var sum := float((data.base as Dictionary).get(key, 0.0))
	for i in range((data.lines as Array).size()):
		if str(data.lines[i][1]) == key:
			sum += float(data.lines[i][2]) * game.profile.rank(id, i)
	return sum

## What the player has of something now: his character, his gear, an ability that runs.
func value(key: String) -> float:
	var sum := value_of(who(), key)
	for id: String in gear:
		sum += float((GEAR_VALUES.get(id, {}) as Dictionary).get(key, 0.0))
	if on("adrenalin"):
		sum += float({"speed": 0.25, "reload": 0.3, "dodge": 0.15}.get(key, 0.0))
	return sum

func on(id: String) -> bool:
	return active_left > 0.0 and ability() == id

## How fast he is on his feet.
func pace() -> float:
	var factor := 1.0 + value("speed")
	factor *= lerpf(1.0, SLOW_TO, drowsy)
	if gain == "slow":
		factor *= 1.0 + (0.16 if gain_tier >= 4 else 0.09)
	return factor

## What is left of a hit. `kind`, `by`: as in Survivor.receive_damage.
func harm_factor(kind: String, by: String) -> float:
	var factor := 1.0
	match kind:
		"blast", "burst":
			factor -= value("harm_blast")
		"bullet", "frag":
			factor -= value("harm_shot")
		"gas":
			factor -= value("harm_gas")
	if on("bollwerk"):
		factor *= 0.4
	if gain == "scent" and kind == "" and by in ["common", "special"]:
		factor *= 0.7 if gain_tier >= 4 else 0.85
	return clampf(factor, 0.1, 1.0)

## Whether a blow goes past him.
func dodges(kind: String, by: String) -> bool:
	if kind != "" or not by in ["common", "special"]:
		return false
	var chance := value("dodge")
	return chance > 0.0 and randf() < minf(chance, 0.45)

func free_fire() -> bool:
	return on("dauerfeuer")

# ---------------------------------------------------------------- a run begins

## `taken`: the gear that comes along from the locker.
func begin(taken: Array) -> void:
	clear()
	gear = taken.duplicate()
	var player: Survivor = game.player
	player.armor = maxf(player.armor, value("armour"))
	player.items.grenade = mini(player.pocket("grenade"), int(player.items.grenade) + int(value("grenades")))
	player.filter_left = player.filter_capacity()

func clear() -> void:
	_show_veil(false)
	gear.clear()
	active_left = 0.0
	wait_left = 0.0
	gas = ""
	masked = false
	drowsy = 0.0
	dazzled = 0.0
	lured = 0.0
	scent_left = 0.0
	gain = ""
	gain_tier = 0
	gain_left = 0.0

## Something found in this run is worn at once.
func put_on(id: String) -> void:
	if not gear.has(id):
		gear.append(id)

# ---------------------------------------------------------------- the ability

func wait_of(id: String) -> float:
	return float(ABILITIES[id].wait) * (1.0 - minf(0.6, value("wait")))

func seconds_of(id: String) -> float:
	return float(ABILITIES[id].seconds) * (1.0 + value("time"))

func use_ability() -> void:
	var id := ability()
	var player: Survivor = game.player
	if id == "" or player.down or not player.controlled or not game.is_playing():
		return
	if active_left > 0.0:
		return
	if wait_left > 0.0:
		game.sounds.play_sound("click", -6.0, 0.7)
		return
	if id == "dash" and not player.movement.start_dash(4.0 + value("dash_range")):
		return
	active_span = maxf(0.6, seconds_of(id))
	active_left = active_span
	# (In the test room it is ready again at once.)
	wait_span = 1.0 if game.sandbox.on else wait_of(id)
	wait_left = wait_span if id == "dash" else wait_span + active_left
	spot = player.global_position
	var power := 1.0 + value("power")
	show_ability(id, spot, power)
	game.net.send_ability(id, spot, power)
	if id == "tarnung":
		_show_veil(true)
	if not game.net.joined:
		work(id, spot, power, player)

## What everybody sees and hears of it.
func show_ability(id: String, at: Vector3, power: float = 1.0) -> void:
	match id:
		"druckwelle":
			game.fx.explosion(at + Vector3(0, 0.45, 0), WAVE_REACH * clampf(power, 1.0, 2.0), "wave")
			game.sounds.play_at("explosion", at, -4.0)
			game.player.shake_from(at, 0.6, 14.0)
		"giftwolke":
			game.sounds.play_at("hiss", at, 2.0)
			_cloud(at)
		"dash", "tarnung", "scan", "falkenblick":
			game.sounds.play_at("equip", at, -3.0)
		"nachlieferung":
			game.sounds.play_at("pickup", at, 0.0)
		_:
			game.sounds.play_at("syringe", at, -2.0)

## What it does to the world (on the host's machine).
func work(id: String, at: Vector3, power: float, by: Node3D) -> void:
	match id:
		"druckwelle":
			var reach := WAVE_REACH * clampf(power, 1.0, 2.0)
			for node in get_tree().get_nodes_in_group("infected"):
				var enemy := node as Infected
				if enemy == null or enemy.dead or enemy.game != game:
					continue
				var way := enemy.global_position - at
				if absf(way.y) > 2.0 or way.length() > reach:
					continue
				way.y = 0.0
				way = way.normalized() if way.length() > 0.1 else Vector3.FORWARD
				enemy.receive_hit(0.0 if enemy is Harvester else 30.0, way, false, null if by == game.player else by)
				if not enemy.dead:
					enemy.blown(way, 9.0)
					enemy.stun(1.1)
		"nachlieferung":
			var ahead := Basis(Vector3.UP, by.rotation.y)
			var what := ["vest", "ammo", "health"]
			for i in range(3):
				game.drop_pickup(at + ahead * Vector3((i - 1) * 0.9, 0, -1.5), what[i])

## The cloud of the Scorpion: the haze of the gases, in a green of its own.
func _cloud(at: Vector3) -> void:
	var tint := Color(0.36, 0.9, 0.5)
	var volume := FogVolume.new()
	volume.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	volume.size = Vector3(CLOUD_REACH * 2.0, 3.0, CLOUD_REACH * 2.0)
	# (Henry: to be seen, not to be blind in.)
	var air := GasField.haze(0.07, 0.03, true, tint)
	volume.material = air
	# The stain on the ground and a few thin puffs along the rim show how far it reaches; in
	# the middle the sight stays free.
	var stain := Decal.new()
	stain.texture_albedo = game.fx.soft_texture
	stain.modulate = Color(tint.r * 0.55, tint.g * 0.55, tint.b * 0.55, 0.22)
	stain.size = Vector3(CLOUD_REACH * 2.2, 2.4, CLOUD_REACH * 2.2)
	stain.cull_mask = 1
	stain.upper_fade = 0.3
	stain.lower_fade = 0.3
	stain.position.y = -0.6
	volume.add_child(stain)
	var puffs := GasField.smoke_wisps(CLOUD_REACH, tint)
	var sheet := puffs.mesh.duplicate() as QuadMesh
	sheet.size = Vector2(2.6, 1.5)
	var paint := sheet.material.duplicate() as StandardMaterial3D
	paint.albedo_color.a = 0.13
	paint.proximity_fade_enabled = true
	paint.proximity_fade_distance = 0.8
	paint.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	paint.distance_fade_min_distance = 1.5
	paint.distance_fade_max_distance = 5.0
	sheet.material = paint
	puffs.mesh = sheet
	puffs.amount = 26
	puffs.lifetime = 2.6
	puffs.explosiveness = 0.15
	puffs.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	puffs.emission_ring_axis = Vector3.UP
	puffs.emission_ring_radius = CLOUD_REACH * 0.95
	puffs.emission_ring_inner_radius = CLOUD_REACH * 0.7
	puffs.emission_ring_height = 0.2
	volume.add_child(puffs)
	game.ordnance.add_child(volume)
	volume.global_position = at + Vector3(0, 0.9, 0)
	puffs.position.y = -0.5
	puffs.emitting = true
	var lasts := float(ABILITIES.giftwolke.seconds) * (1.0 + value("time"))
	var fade := volume.create_tween()
	fade.tween_property(air, "shader_parameter/amount", 1.0, 0.4)
	fade.tween_interval(maxf(0.1, lasts - 1.4))
	fade.tween_callback(func() -> void: puffs.emitting = false)
	fade.tween_property(air, "shader_parameter/amount", 0.0, 1.0)
	fade.parallel().tween_property(stain, "modulate:a", 0.0, 1.0)
	fade.tween_interval(1.6)
	fade.tween_callback(volume.queue_free)

## While he cannot be seen, what he holds is only a shimmer to himself too.
func _show_veil(hidden: bool) -> void:
	var player: Survivor = game.player
	if not is_instance_valid(player) or not is_instance_valid(player.weapon):
		return
	for mesh: Node in player.weapon.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).transparency = 0.62 if hidden else 0.0

func _physics_process(delta: float) -> void:
	if not game.is_playing():
		return
	var player: Survivor = game.player
	if active_left > 0.0:
		active_left = maxf(0.0, active_left - delta)
		if ability() == "erfrischung" and not player.down:
			player.health = minf(100.0, player.health + 40.0 * (1.0 + value("power")) / active_span * delta)
		if active_left <= 0.0 and ability() == "tarnung":
			_show_veil(false)
			game.sounds.play_sound("equip", -6.0, 0.8)
	if wait_left > 0.0:
		wait_left = maxf(0.0, wait_left - delta)
		if wait_left <= 0.0 and ability() != "":
			game.sounds.play_sound("equip", -8.0, 1.5)
	scent_left = maxf(0.0, scent_left - delta)
	if gain_left > 0.0:
		gain_left -= delta
		if gain_left <= 0.0:
			gain = ""
			gain_tier = 0
	if not game.net.joined:
		rouse_left -= delta
		if rouse_left <= 0.0:
			rouse_left = 0.8
			_rouse()

# ---------------------------------------------------------------- the gases

## How good a mask he wears against gas: its level, and what his character adds.
func tier() -> int:
	return game.player.mask_level + int(value("gas"))

## Called every step with the gas he stands in. True if a filter keeps it from him.
func breathe(kind: String, delta: float) -> bool:
	var player: Survivor = game.player
	gas = kind
	masked = kind != "" and player.filter_left > 0.0
	var open := kind != "" and not masked
	drowsy = move_toward(drowsy, 1.0 if open and kind == "slow" else 0.0, delta * (0.7 if kind == "slow" else 0.5))
	dazzled = move_toward(dazzled, 1.0 if open and kind == "blind" else 0.0, delta * (0.6 if kind == "blind" else 0.3))
	if open and kind == "scent":
		lured += delta
		if lured >= SCENT_AFTER:
			if scent_left <= 0.0:
				game.sounds.play_sound("hurt", -8.0, 0.8)
			scent_left = SCENT_LASTS
	else:
		lured = maxf(0.0, lured - delta)
	if masked:
		# (The other gases wear a filter only half as fast as the poison.)
		player.filter_left = maxf(0.0, player.filter_left - delta * (1.0 if kind == "toxic" else 0.5))
		var good := tier()
		if good >= (4 if kind == "toxic" else 3):
			gain = kind
			gain_tier = good
			gain_left = GAIN_LASTS
	if gain == "toxic" and player.health > 0.0 and not player.down:
		player.health = minf(maxf(player.health, 80.0), player.health + 1.5 * delta)
	return masked

## Those who only wander about come for whoever smells of the lure.
func _rouse() -> void:
	for who_smells: Node3D in [game.player, game.net.remote]:
		if not is_instance_valid(who_smells) or flags_of(who_smells) & SCENTED == 0:
			continue
		for node in get_tree().get_nodes_in_group("infected"):
			var enemy := node as Infected
			if enemy != null and not enemy.dead and not enemy.alert and enemy.game == game and enemy.global_position.distance_to(who_smells.global_position) < 26.0:
				if enemy.loiter:
					enemy.rouse()
				else:
					enemy.lurk_left = 0.0

# ---------------------------------------------------------------- what the enemies make of him

## What the host has to know of this machine's player.
func flags() -> int:
	var out := 0
	if on("tarnung"):
		out |= VEILED
	if scent_left > 0.0:
		out |= SCENTED
	if gain == "scent":
		out |= TAMER if gain_tier >= 4 else TAME
	if value("quiet") > 0.0:
		out |= QUIET
	if on("giftwolke"):
		out |= CLOUD
	return out | (int(value("luck") * 100.0) << 8)

func flags_of(survivor: Node3D) -> int:
	if survivor == game.player:
		return flags()
	return int(survivor.kit_flags) if survivor is RemoteSurvivor else 0

func veiled(survivor: Node3D) -> bool:
	return is_instance_valid(survivor) and flags_of(survivor) & VEILED != 0

## Where the enemies believe somebody to be: there where he vanished, while he is veiled.
func where(survivor: Node3D) -> Vector3:
	if veiled(survivor):
		return spot if survivor == game.player else (survivor as RemoteSurvivor).kit_spot
	return survivor.global_position

## How far away somebody seems to them, as a factor (Game.nearest_survivor).
func seems(survivor: Node3D) -> float:
	var bits := flags_of(survivor)
	if bits & 255 == 0:
		return 1.0
	var factor := 1.0
	if bits & VEILED != 0:
		factor *= 4.0
	if bits & SCENTED != 0:
		factor *= 0.35
	if bits & TAMER != 0:
		factor *= 1.5
	if bits & QUIET != 0:
		factor *= 1.3
	return factor

## What slows an infected where it is: the Scorpion's cloud, somebody it is tame towards.
func drag(enemy: Infected) -> float:
	var factor := 1.0
	for survivor: Node3D in [game.player, game.net.remote]:
		if not is_instance_valid(survivor):
			continue
		var bits := flags_of(survivor)
		if bits & (CLOUD | TAME | TAMER) == 0:
			continue
		if bits & CLOUD != 0:
			var at: Vector3 = spot if survivor == game.player else (survivor as RemoteSurvivor).kit_spot
			if enemy.global_position.distance_to(at) < CLOUD_REACH:
				factor = minf(factor, 0.8 if enemy.kind == "crusher" else 0.5)
		if bits & (TAME | TAMER) != 0 and enemy.global_position.distance_to(survivor.global_position) < TAME_REACH:
			factor = minf(factor, 0.78 if bits & TAMER != 0 else 0.88)
	return factor

## How much more often the dead leave something: the luckier of the two players.
func luck() -> float:
	var best := value("luck")
	if is_instance_valid(game.net.remote):
		best = maxf(best, float(int(game.net.remote.kit_flags) >> 8) * 0.01)
	return best

# ---------------------------------------------------------------- what he sees through walls

## How far he sees enemies through walls now (0: not at all), and things worth having.
func sees_enemies() -> float:
	if on("falkenblick"):
		return 40.0
	if on("scan"):
		return 35.0
	if gain == "blind":
		return 30.0 if gain_tier >= 4 else 20.0
	return 0.0

func sees_things() -> float:
	return 400.0 if on("scan") else value("sense")

## Things worth having within his sight: {pos, text}.
func things() -> Array:
	var reach := sees_things()
	if reach <= 0.0:
		return []
	var out: Array = []
	for crate: Node3D in game.pickups.get_children():
		var kind := str(crate.get_meta("kind", ""))
		var word := GearFinds.word_of(kind)
		if kind == GrenadeFinds.KIND:
			word = "WURFWAFFE"
		if word != "":
			out.append({"pos": crate.global_position + Vector3(0, 0.4, 0), "text": word})
	if is_instance_valid(game.weapon_finds.crate):
		out.append({"pos": game.weapon_finds.crate.global_position + Vector3(0, 0.6, 0), "text": "WAFFENKISTE"})
	if game.hive.on:
		for site: Dictionary in game.hive.caches.sites:
			if game.hive.caches._wanted(site) and game.hive.caches._reachable(site, game.player.global_position):
				out.append({"pos": (site.at as Vector3) + Vector3(0, 0.5, 0), "text": "WAFFENLAGER"})
	var here: Vector3 = game.player.global_position
	return out.filter(func(thing: Dictionary) -> bool: return (thing.pos as Vector3).distance_to(here) < reach)
