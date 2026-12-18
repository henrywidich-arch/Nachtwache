class_name Skills
extends RefCounted
## The four classes (they replaced the three trees of abilities with their points).
##
## Whoever plays takes ONE class into a mission. It gives him at once
##   - a base ability ("base"),
##   - its special weapon ("weapon"): nothing that could be bought or found, but carried in
##     a place and on a key of its own (Survivor.KINDS.special) and loaded by what he does
##     (Survivor.charge_special),
## and from the levels of STAGE_LEVELS on four stages. Each stage is a choice of two, A or
## B, never both. A choice can be changed for nothing as long as no mission runs; a stage
## that is open counts with A until something else is chosen, so nobody goes without.
##
## Finished nights earn experience (from the career totals in the profile), experience
## gives levels: that stayed as it was with the trees.
##
## `gives`: key -> amount. The game asks for the keys through value(), which sums up the
## base and the open stages of the class in force. What every key does is said at the
## place that asks for it; the numbers are all here.
##
## In a co-op match everybody has his own class (both may take the same one). What a guest's
## abilities do to an enemy he works out himself and reports with the hit (NetLink).

## Experience for the career totals of the profile.
const WORTH := {"kills": 1, "special_kills": 4, "cru_kills": 6, "objectives": 60, "revives": 30, "victories": 500}
const LEVELS := 16
## The levels from which the four stages are open.
const STAGE_LEVELS := [2, 5, 8, 12]
const DEFAULT := "sturm"
## What was in force in a profile from the time of the three trees.
const FORMER := {"sweeper": "sturm", "hunter": "jaeger", "breacher": "grenadier"}

const CLASSES := {
	"sturm": {
		"label": "STURM", "focus": "Gegen die Masse: immer in Bewegung, immer am Feuern", "color": Color("ff9d5c"), "weapon": "minigun",
		"base": {"label": "SCHWUNG", "note": "Nach einem Abschuss lädst du 4 Sekunden lang 25 % schneller nach.", "gives": {"kill_reload": 0.25}},
		"stages": [
			[
				{"label": "DURCHSCHLAG", "note": "Gewehrkugeln durchschlagen den ersten Gegner.", "gives": {"pierce": 1.0}},
				{"label": "VOLLE TASCHEN", "note": "+40 % Reservemunition für alle Waffen.", "gives": {"reserve": 0.4}}
			],
			[
				{"label": "ADRENALIN", "note": "Nach einem Abschuss bist du 4 Sekunden lang 20 % schneller.", "gives": {"kill_speed": 0.2}},
				{"label": "DICKES FELL", "note": "25 % weniger Schaden, wenn vier Gegner nah an dir sind.", "gives": {"crowd_ward": 0.25}}
			],
			[
				{"label": "BLUTRAUSCH", "note": "Fünf schnelle Abschüsse füllen dein Magazin.", "gives": {"frenzy": 5.0}},
				{"label": "ZWEITE LUFT", "note": "Unter 30 Leben heilt dich jeder Abschuss um 6.", "gives": {"second_wind": 6.0}}
			],
			[
				{"label": "ENTFESSELT", "note": "Die Minigun läuft sofort, und du bleibst mit ihr voll beweglich.", "gives": {"special_ready": 1.0}},
				{"label": "GURTZUFÜHRUNG", "note": "Jeder Abschuss mit der Minigun gibt 8 Schuss zurück.", "gives": {"special_feed": 8.0}}
			]
		]
	},
	"jaeger": {
		"label": "JÄGER", "focus": "Gegen Spezial-Infizierte und Bosse: wenige Schüsse, die sitzen", "color": Color("ffc34d"), "weapon": "fifty",
		"base": {"label": "SCHWACHSTELLEN", "note": "+20 % Schaden gegen Spezial-Infizierte und Bosse.", "gives": {"damage_special": 0.2}},
		"stages": [
			[
				{"label": "RUHIGE HAND", "note": "Nach 1 Sekunde Zielen macht der erste Schuss 40 % mehr Schaden.", "gives": {"calm_shot": 0.4}},
				{"label": "PIRSCH", "note": "Zielen macht dich nicht mehr langsamer.", "gives": {"stalk": 1.0}}
			],
			[
				{"label": "TROPHÄE", "note": "Jeder erlegte Spezial-Infizierte heilt dich um 12.", "gives": {"trophy": 12.0}},
				{"label": "MARKIEREN", "note": "Dein Ziel nimmt 15 % mehr Schaden vom ganzen Team.", "gives": {"mark": 0.15}}
			],
			[
				{"label": "SPARSAM", "note": "Kopftreffer geben die Kugel zurück.", "gives": {"thrift": 1.0}},
				{"label": "ABSTAND", "note": "Alle 20 Sekunden stößt du einen Angreifer zurück.", "gives": {"keep_off": 20.0}}
			],
			[
				{"label": "VOLLTREFFER", "note": "Ein tödlicher Schuss mit der M107 kostet keine Kugel.", "gives": {"special_refund": 1.0}},
				{"label": "ERSCHÜTTERUNG", "note": "Treffer mit der M107 betäuben kurz, auch die Großen.", "gives": {"special_stun": 1.5}}
			]
		]
	},
	"grenadier": {
		"label": "GRENADIER", "focus": "Sprengstoff: räumt Türen, Höfe und Panzerung frei", "color": Color("74d8ea"), "weapon": "launcher",
		"base": {"label": "SPRENGMEISTER", "note": "Eigene Explosionen schaden dir 70 % weniger, und du trägst zwei Splittergranaten mehr.", "gives": {"own_blast": 0.7, "grenade_room": 2.0}},
		"stages": [
			[
				{"label": "GROSSE LADUNG", "note": "+15 % Radius für alle deine Explosionen.", "gives": {"blast_reach": 0.15}},
				{"label": "HOHLLADUNG", "note": "+30 % Explosionsschaden gegen Gepanzerte und Bosse.", "gives": {"blast_armour": 0.3}}
			],
			[
				{"label": "NACHSCHUB", "note": "Alle 20 Abschüsse bekommst du eine Splittergranate.", "gives": {"grenade_every": 20.0}},
				{"label": "KLEBELADUNG", "note": "Deine Splittergranaten haften, wo sie auftreffen, auch an Gegnern.", "gives": {"sticky": 1.0}}
			],
			[
				{"label": "DRUCKWELLE", "note": "Wer deine Explosion überlebt, ist 1,2 Sekunden benommen.", "gives": {"blast_daze": 1.2}},
				{"label": "PLATTENTRÄGER", "note": "Deine Rüstung hält 40 % länger.", "gives": {"armour_hold": 0.4}}
			],
			[
				{"label": "GROSSE TROMMEL", "note": "Der M32 fasst acht statt sechs Granaten.", "gives": {"special_rounds": 0.34}},
				{"label": "BRANDSATZ", "note": "Granaten aus dem M32 hinterlassen Feuer. Dich und dein Team verbrennt es nicht.", "gives": {"special_fire": 1.0}}
			]
		]
	},
	"sanitaeter": {
		"label": "SANITÄTER", "focus": "Hält das Team am Leben und hält den Schwarm fern", "color": Color("7fe3b4"), "weapon": "flamer",
		"base": {"label": "SCHNELLE HILFE", "note": "Du hilfst doppelt so schnell auf.", "gives": {"lift": 1.0}},
		"stages": [
			[
				{"label": "FELDSCHER", "note": "Wem du aufhilfst, dem kann 5 Sekunden lang nichts passieren.", "gives": {"raise_ward": 5.0}},
				{"label": "ZÄH", "note": "Dein Leben erholt sich von allein bis 85 statt bis 60.", "gives": {"regen_cap": 85.0}}
			],
			[
				{"label": "GROSSES FELD", "note": "Deine Heilgranaten wirken 35 % weiter und 50 % länger.", "gives": {"heal_wide": 1.0}},
				{"label": "KAMPFSTOFF", "note": "Wer in deinem Heilfeld steht, macht danach 8 Sekunden lang 15 % mehr Schaden.", "gives": {"heal_power": 1.0}}
			],
			[
				{"label": "SCHUTZENGEL", "note": "Liegt jemand am Boden, läufst du 25 % schneller und steckst 30 % weniger ein.", "gives": {"guardian_speed": 0.25, "guardian_ward": 0.3}},
				{"label": "LETZTE RESERVE", "note": "Einmal pro Einsatz stehst du von allein wieder auf.", "gives": {"last_reserve": 1.0}}
			],
			[
				{"label": "GROSSER TANK", "note": "Der Flammenwerfer fasst 50 % mehr.", "gives": {"special_rounds": 0.5}},
				{"label": "AUSGEBRANNT", "note": "Was du anzündest, platzt harmlos: Charger und Wucherungen tun niemandem mehr weh.", "gives": {"fire_tame": 1.0}}
			]
		]
	}
}
## Seconds a kill keeps its bearer quick (kill_reload, kill_speed).
const KILL_RUSH := 4.0
## Kills count as quick ones when no more than this lies between two of them (frenzy).
const FRENZY_GAP := 2.5
## How near the four have to be for crowd_ward, and how many it takes.
const CROWD_REACH := 5.0
const CROWD_COUNT := 4
## Seconds of aiming until the calm shot is ready.
const CALM_SECONDS := 1.0
## Seconds a mark stays on an enemy after the last hit.
const MARK_SECONDS := 5.0
## Below this much health the second wind blows.
const WIND_BELOW := 30.0

## The class in force.
var chosen := DEFAULT
## Class -> its four choices, 0 for A and 1 for B.
var picks: Dictionary = {}
## The level of the career (measure).
var level := 1
## While false, nothing here has any effect. (For the checks.)
var active := true

# ---------------------------------------------------------------- experience

## Experience a career is worth.
static func experience(totals: Dictionary) -> int:
	var sum := 0
	for key in WORTH:
		sum += int(totals.get(key, 0)) * int(WORTH[key])
	return sum

## Experience it takes to be at a level (the first costs nothing).
static func needed(at_level: int) -> int:
	return 250 * (at_level - 1) * at_level

static func level_of(amount: int) -> int:
	var out := 1
	while out < LEVELS and amount >= needed(out + 1):
		out += 1
	return out

## Takes the level from the career totals of the profile.
func measure(totals: Dictionary) -> void:
	level = level_of(experience(totals))

# ---------------------------------------------------------------- the classes

## How many stages are open at a level.
static func stages_at(at_level: int) -> int:
	return STAGE_LEVELS.filter(func(need: int) -> bool: return at_level >= need).size()

## The choice of a class at a stage (0 to 3): 0 for A, 1 for B.
func pick_of(id: String, stage: int) -> int:
	var list: Array = picks.get(id, [])
	return clampi(int(list[stage]), 0, 1) if stage < list.size() else 0

## Puts a class in force. True if there is such a class.
func choose(id: String) -> bool:
	if not CLASSES.has(id):
		return false
	chosen = id
	return true

## Chooses A (0) or B (1) at an open stage of a class. True if that could be chosen.
func pick(id: String, stage: int, option: int) -> bool:
	if not CLASSES.has(id) or stage < 0 or stage >= stages_at(level) or not option in [0, 1]:
		return false
	var list: Array = []
	for i in range(STAGE_LEVELS.size()):
		list.append(option if i == stage else pick_of(id, i))
	picks[id] = list
	return true

## Takes over what the profile holds: the choices by class and the class in force. One from
## the time of the three trees has neither: its tree's nearest relative is in force then.
func adopt(stored: Variant, named: String = "") -> void:
	picks.clear()
	chosen = named if CLASSES.has(named) else str(FORMER.get(named, DEFAULT))
	if stored is Dictionary:
		for id in stored:
			if not CLASSES.has(str(id)) or not stored[id] is Array:
				continue
			var list: Array = []
			for i in range(STAGE_LEVELS.size()):
				var held: Array = stored[id]
				list.append(clampi(int(held[i]), 0, 1) if i < held.size() and (held[i] is int or held[i] is float) else 0)
			picks[str(id)] = list

## The special weapon of the class in force ("" while the classes are switched off).
func special() -> String:
	return str(CLASSES[chosen].weapon) if active else ""

## The class whose special weapon this is, or "".
static func class_of(weapon: String) -> String:
	for id in CLASSES:
		if str(CLASSES[id].weapon) == weapon:
			return id
	return ""

# ---------------------------------------------------------------- what the game asks

## The sum of what the class in force gives under a key: its base and its open stages.
func value(key: String) -> float:
	if not active:
		return 0.0
	var mine: Dictionary = CLASSES[chosen]
	var sum := float((mine.base.gives as Dictionary).get(key, 0.0))
	for stage in range(stages_at(level)):
		sum += float((mine.stages[stage][pick_of(chosen, stage)].gives as Dictionary).get(key, 0.0))
	return sum

func has(key: String) -> bool:
	return value(key) > 0.0

## "common", "special" or "cru": what kind of enemy this is.
static func kind_of(enemy: Infected) -> String:
	if enemy.spec.get("human", false):
		return "cru"
	return "common" if enemy.kind in ["mauler", "shambler"] else "special"

## Whether an enemy counts as armoured for explosives: soldiers, and the bosses.
static func armoured(enemy: Infected) -> bool:
	return enemy.spec.get("human", false) or enemy.kind in ["crusher", "stalker", "prowler", "harvester", "bear"]

## Factor on what a survivor's hit does to an enemy. A guest of a co-op match works this
## out himself and reports the damage.
func damage_factor(enemy: Infected) -> float:
	return 1.0 + value("damage_special") if kind_of(enemy) == "special" else 1.0

## Factor on harm done to the survivor. `kind`: "blast" is an explosive of the survivors (a
## shell, a grenade, a mine - his own or his partner's); see Survivor.receive_damage.
func harm_factor(kind: String) -> float:
	return clampf(1.0 - value("own_blast"), 0.0, 1.0) if kind == "blast" else 1.0
