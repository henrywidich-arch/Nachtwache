class_name HiveLayout
extends RefCounted
## The random part of mission two: what comes after the station, laid out anew for every
## night from one number, its seed (the only thing a co-op host would have to send).
##
## Up to the station the night is what it always was. Then either the train comes in at a
## platform of its own ("ankunft"), or it is derailed in the tunnel ("absturz") and the
## squad goes the last stretch on foot and up an emergency stair. From there it goes
## through two to six AREAS ("Areale") of a pool (POOL; never one twice in a night), each
## joined to the next by a TRANSITION (TRANSITIONS: a corridor with laboratories at its
## sides, one with offices, a lock, a stairwell that changes the level). At the end a lock
## like the decontamination lock of the facility ("schleuse_ende") leads into the
## facility's research wing - the laboratory corridor, the hall of towers, the lift - which
## stays as it is (the end of the mission is fixed).
##
## Every piece is a script of scripts/areale (see AreaKit for what a piece says about
## itself). This class reads what they say, places them in the world - far east of the
## rest of the map, never two of them on top of each other, every way joined - and hands
## the result to HiveMap (which builds it) and HiveDirector (which runs it). Pieces are
## never turned: an area says on which sides it can be entered and left, and the corridors
## between them bend to fit.
##
## A night: {seed, key, classic, arrival, areas, pieces, links, checkpoint, transitions}.
## Each piece: {id, def, kind, index, origin, size, in, out, parts, heights, chain,
## room_in, room_out, shape, area_index, rooms, points}. The classic night (no random part,
## the facility as it was) is {"classic": true, "key": "classic"}.

## The heights the random part is built on: its floors lie one storey (STOREY) or two
## (LIFT) apart, starting at the walking height of the station.
const STOREY := 4.2
const LIFT := 8.4
const BASE := -9.6
## The heights a piece may stand on (its floor); its levels may reach up to TOP.
const LOWEST := -26.4
const HIGHEST := -9.6
const TOP := -1.2
## Where the way out of the arrival lies; nothing of the random part lies west of WEST.
const START := Vector3(320.0, -9.6, 0.0)
const WEST := 150.0
## Pieces that are not joined keep this far apart (metres, in the plan).
const APART := 6.0
## The old route of the facility after the ride is the night's spine; its SEAMS are the
## places between two of its parts where a chain of areas can be put in. A chain leaves
## part A through a freight lift (LIFTS: a cabin off a room of A; the squad rides it and
## steps out of its twin at the head of the chain), goes through its areas and comes back
## through the twin of a lift (or of the decontamination lock) into part B - the twin
## stands at the end of the chain, the real one in B, and whoever is in the one when its
## ride ends stands in the other. On a night with a crash the first chain begins in the
## tunnel and comes out by lift in the terminal, where the train would have come in.
##   from  the stage after which the chain begins ("" for the crash), to: the stage the
##         squad goes on with in part B
##   out   the lift it leaves A by ("" for the crash), in: the lift (or "decon") into B
const SEAMS := {
	"s0": {"from": "", "to": "terminal", "out": "", "in": "terminal_a"},
	"s1": {"from": "terminal", "to": "admin", "out": "terminal_b", "in": "admin_w"},
	"s2": {"from": "security", "to": "cafe", "out": "admin_o", "in": "cafe_s"},
	"s3": {"from": "lockdown", "to": "atrium", "out": "cafe_n", "in": "atrium"},
	"s4": {"from": "generator", "to": "labs", "out": "pump", "in": "decon"}
}
const SEAM_ORDER := ["s0", "s1", "s2", "s3", "s4"]
## (v0.94) Which freight lifts a seam uses is not always the same either: on some nights the
## chain after the terminal comes back up in V-2 at the east end of the corridor and the one
## after the security centre leaves by V-1 at its west end (`swap_v`, diced in _plan; their
## doors face the other way, so the chains are laid out for it), and on some the chain after
## the terminal leaves by T-1 instead of T-2 (both open west into the hall, so it is only a
## change of name: lift_swap, after the plan). Further on, the chain after the lockdown may
## leave by K-3 in the canteen's store instead of K-2 ("k3") and come back up by M-1 in the
## sick bay instead of B3 in the central hall ("m1"), and the one after the power is on may
## leave by G-1 in the generator room instead of P-1 in the pump room ("g1").
static func seam_spec(seam: String, pick: Dictionary = {}) -> Dictionary:
	var spec: Dictionary = (SEAMS[seam] as Dictionary).duplicate()
	match seam:
		"s1":
			if bool(pick.get("swap_v", false)):
				spec["in"] = "admin_o"
			if bool(pick.get("walk", false)):
				spec["out"] = "terminal_w"
			# (The west end of the corridor is the passage's that night, not lift V-1's.)
			if bool(pick.get("walk2", false)):
				spec["in"] = "admin_o"
		"s2":
			if bool(pick.get("swap_v", false)):
				spec["out"] = "admin_w"
			if bool(pick.get("walk2", false)):
				spec["out"] = "ring_w"
		"s3":
			if bool(pick.get("k3", false)):
				spec["out"] = "cafe_w"
			if bool(pick.get("walk3", false)):
				spec["out"] = "store_w"
			if bool(pick.get("m1", false)):
				spec["in"] = "med"
		"s4":
			if bool(pick.get("g1", false)):
				spec["out"] = "generator"
			if bool(pick.get("walk4", false)):
				spec["out"] = "maint_e"
	return spec

## A night's chain after the terminal leaves by T-1 (not on a night with the crash, whose
## chain comes up in T-1, nor on the rocket launcher's, whose T-2 stands behind the steel
## door: see BREACH_LIFT).
static func lift_swap(night: Dictionary) -> Dictionary:
	if bool(night.get("crash", false)) or bool(night.get("hub", false)) or TokyoTasks.job_of(night) == TokyoTasks.CONVOY:
		return night
	var lifts: Array = night.get("lifts", [])
	if not lifts.has("terminal_b"):
		return night
	var out := night.duplicate()
	out.lifts = lifts.duplicate()
	out.lifts[out.lifts.find("terminal_b")] = "terminal_a"
	out.chains = []
	for chain: Dictionary in night.get("chains", []):
		var copy := chain.duplicate()
		if str(copy.out) == "terminal_b":
			copy.out = "terminal_a"
			for piece: Dictionary in night.pieces:
				if str(piece.id) == str(copy.first):
					piece.lift = "terminal_a"
		out.chains.append(copy)
	var seed_mark := "s%d" % int(night.get("seed", 0))
	out.key = str(out.get("key", "")).replace(seed_mark, seed_mark + "~t1")
	return out

## (v0.94) The dice of the lifts of a seed (their own: the areas of a seed stay as they were).
static func lift_dice(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("hive-aufzug-%d" % seed_value)
	var out := {"swap_v": rng.randf() < 0.5, "t1": rng.randf() < 0.5, "k3": rng.randf() < 0.45, "m1": rng.randf() < 0.45, "g1": rng.randf() < 0.45}
	# (v0.94) The chain after the terminal is walked into through its west gate on some
	# nights - not on one with the simulation hall, whose way is the terminal's other side.
	var hall := tokyo_of(seed_value)
	out["walk"] = rng.randf() < 0.5 and not hall
	# (And the other seams: out of the corridor's west end, the canteen's store, the end of
	# the plant passage - the last not on a night with the hall, which lies east.)
	out["walk2"] = rng.randf() < 0.35
	out["walk3"] = rng.randf() < 0.35
	out["walk4"] = rng.randf() < 0.35 and not hall
	return out

## (v0.94) Ways into a chain of areas without a lift: a gate in a wall of a room of the old
## map and a short passage behind it (the piece WALK_DEF) that the chain goes on from. The
## room, the wall's side, where the doorway's middle lies on the wall (`mouth`, x and z of
## the plan), the way the passage runs from it (`toward`) and what the HUD calls it.
const DOORS := {
	"terminal_w": {"room": "terminal", "side": HiveCore.WEST, "mouth": Vector2(-40.0, -340.5), "toward": HiveCore.WEST, "title": "WESTTOR"},
	"ring_w": {"room": "ring_s", "side": HiveCore.WEST, "mouth": Vector2(-44.0, -365.0), "toward": HiveCore.WEST, "title": "WESTFLÜGEL"},
	"store_w": {"room": "cafe_store", "side": HiveCore.WEST, "mouth": Vector2(-38.0, -417.0), "toward": HiveCore.WEST, "title": "LAGERGANG"},
	"maint_e": {"room": "maint", "side": HiveCore.EAST, "mouth": Vector2(60.0, -469.0), "toward": HiveCore.EAST, "title": "OSTSTOLLEN"}
}
const WALK_DEF := "durchgang"
const WALK_LONG := 18.0
const WALK_WIDE := 4.4
## What a chain that lies beside the facility keeps clear of: the facility with its
## freight lifts' cabins, and the station far south of it.
const OLD_MAP := [Rect2(-48.6, -646.0, 113.0, 344.0), Rect2(-66.0, -76.0, 132.0, 52.0)]

static func walks_in(night: Dictionary) -> bool:
	return not walked_chains(night).is_empty()

## The chains of a night that are walked into (their indices).
static func walked_chains(night: Dictionary) -> Array:
	var out: Array = []
	var chains: Array = night.get("chains", [])
	for index in range(chains.size()):
		if DOORS.has(str((chains[index] as Dictionary).get("out", ""))):
			out.append(index)
	return out

## The mark a night's key gets for the lifts it uses other than the old ones (so that a map
## built with the old ones is built anew).
static func lift_mark(pick: Dictionary) -> String:
	var mark := ""
	for key in ["swap_v", "k3", "m1", "g1", "walk", "walk2", "walk3", "walk4", "hub", "skip"]:
		if bool(pick.get(key, false)):
			mark += "~" + str(key)
	return mark
## The freight lifts of the old map that the seams use (built only on a night that uses
## them): the room of the old map it opens on, the cabin (a rectangle of the plan on the
## facility's floor, CABIN square) and the side of the cabin its door is on. Each is where
## a fake lift door or a sealed door of the old map was, or where nothing stood.
const CABIN := 4.4
const LIFTS := {
	"terminal_a": {"room": "terminal", "rect": Rect2(40.0, -326.4, 4.4, 4.4), "door": HiveCore.WEST, "title": "LASTENAUFZUG  T-1"},
	"terminal_b": {"room": "terminal", "rect": Rect2(40.0, -340.2, 4.4, 4.4), "door": HiveCore.WEST, "title": "LASTENAUFZUG  T-2"},
	"admin_w": {"room": "ring_s", "rect": Rect2(-48.4, -367.2, 4.4, 4.4), "door": HiveCore.EAST, "title": "LASTENAUFZUG  V-1"},
	"admin_o": {"room": "ring_s", "rect": Rect2(44.0, -367.2, 4.4, 4.4), "door": HiveCore.WEST, "title": "LASTENAUFZUG  V-2"},
	"cafe_s": {"room": "cafeteria", "rect": Rect2(9.8, -405.0, 4.4, 4.4), "door": HiveCore.NORTH, "title": "LASTENAUFZUG  K-1"},
	"cafe_n": {"room": "cafeteria", "rect": Rect2(13.8, -439.4, 4.4, 4.4), "door": HiveCore.SOUTH, "title": "LASTENAUFZUG  K-2"},
	"atrium": {"room": "atrium", "rect": Rect2(11.8, -493.4, 4.4, 4.4), "door": HiveCore.SOUTH, "title": "AUFZUG  B3"},
	"pump": {"room": "pump", "rect": Rect2(55.6, -495.4, 4.4, 4.4), "door": HiveCore.SOUTH, "title": "LASTENAUFZUG  P-1"},
	# (v0.94) More of them, for the seams' other choices (seam_spec).
	"cafe_w": {"room": "cafe_store", "rect": Rect2(-42.4, -421.0, 4.4, 4.4), "door": HiveCore.EAST, "title": "LASTENAUFZUG  K-3"},
	"med": {"room": "med", "rect": Rect2(-32.0, -483.4, 4.4, 4.4), "door": HiveCore.SOUTH, "title": "LASTENAUFZUG  M-1"},
	"generator": {"room": "generator", "rect": Rect2(60.0, -458.0, 4.4, 4.4), "door": HiveCore.WEST, "title": "LASTENAUFZUG  G-1"}
}
## (v0.93) On the rocket launcher's night (TokyoConvoy) the terminal's gate is jammed and
## the way on is the blown steel door of the simulation hall: so the lift of seam s1 (T-2)
## does not stand in the terminal then, but in a bay at the end of the passage behind that
## door (HiveMap._lay_tokyo_breach). Its door faces the same way as in the terminal, so the
## chain laid out for the night fits it all the same.
const BREACH_LIFT := {"room": "tokyo_breach_bay", "rect": Rect2(34.0, -356.4, 4.4, 4.4), "door": HiveCore.WEST, "title": "LASTENAUFZUG  T-2"}

## Where a freight lift of the old map stands in this night (LIFTS, or BREACH_LIFT).
static func lift_spec(night: Dictionary, id: String) -> Dictionary:
	if id != "" and id == breach_out(night):
		var spec: Dictionary = BREACH_LIFT.duplicate()
		spec.title = str(LIFTS[id].title)
		return spec
	return LIFTS.get(id, {})

## (v0.94) The terminal's lift the chain after the terminal (seam s1) leaves by on the rocket
## launcher's night - T-2, or T-1 when the night swapped it (lift_swap, which a night whose
## job was chosen in the menu may still have) - that stands behind the steel door; "" for none.
static func breach_out(night: Dictionary) -> String:
	if TokyoTasks.job_of(night) != TokyoTasks.CONVOY:
		return ""
	for chain: Dictionary in night.get("chains", []):
		if str(chain.get("seam", "")) == "s1" and str(chain.get("out", "")) in ["terminal_a", "terminal_b"]:
			return str(chain.out)
	return ""

## Whether the blown steel door leads to a freight lift this night (not to the checkpoint).
static func breach_lift(night: Dictionary) -> bool:
	return breach_out(night) != ""
const LIFT_DEF := "aufzug"
## How many areas a night has in all its seams together: count -> weight (two to six,
## mostly three to five; where there are more than seams, a chain gets two in a row).
const AREA_COUNTS := {2: 1, 3: 4, 4: 5, 5: 3, 6: 2}
## (v0.88) How long a night of the second mission is, chosen in the play menu
## (Profile.length): how many areas it has in all. A longer night gives more and better
## crates when it is won (Rewards.earn_night). "" (the checks, old calls) dices AREA_COUNTS.
const LENGTHS := {
	"short": {"label": "KURZ", "counts": {2: 1}},
	"medium": {"label": "MITTEL", "counts": {3: 1, 4: 1}},
	"long": {"label": "LANG", "counts": {5: 1}},
	"max": {"label": "MAXIMAL", "counts": {6: 1}}
}
const LENGTH_ORDER := ["short", "medium", "long", "max"]
## The chains of a night lie this far apart (each has floors of its own).
const CHAIN_SPACING := 700.0
## How often a night tries to lay itself out before it falls back to a straight way.
const ATTEMPTS := 60
const STEP_TRIES := 24

## The pieces: what they are called and where their scripts are.
const POOL := ["haifischlabor", "gartenlabor", "reaktorschacht", "kryoarchiv", "isolationstrakt", "lagerhalle", "sezierlabor", "kaskade"]
const TRANSITIONS := ["laborgang", "buerogang", "schleuse", "treppenhaus"]
const ARRIVALS := ["ankunft", "absturz", "transithub"]
const END := "schleuse_ende"
const SCRIPTS := {
	"haifischlabor": "res://scripts/areale/haifischlabor.gd",
	"gartenlabor": "res://scripts/areale/gartenlabor.gd",
	"reaktorschacht": "res://scripts/areale/reaktorschacht.gd",
	"kryoarchiv": "res://scripts/areale/kryoarchiv.gd",
	"isolationstrakt": "res://scripts/areale/isolationstrakt.gd",
	"lagerhalle": "res://scripts/areale/lagerhalle.gd",
	"sezierlabor": "res://scripts/areale/sezierlabor.gd",
	"kaskade": "res://scripts/areale/kaskade.gd",
	"empfang": "res://scripts/areale/empfang.gd",
	"transithub": "res://scripts/areale/transithub.gd",
	"laborgang": "res://scripts/areale/laborgang.gd",
	"buerogang": "res://scripts/areale/buerogang.gd",
	"schleuse": "res://scripts/areale/schleuse.gd",
	"treppenhaus": "res://scripts/areale/treppenhaus.gd",
	"ankunft": "res://scripts/areale/ankunft.gd",
	"absturz": "res://scripts/areale/absturz.gd",
	"schleuse_ende": "res://scripts/areale/schleuse_ende.gd",
	"aufzug": "res://scripts/areale/aufzug.gd",
	"durchgang": "res://scripts/areale/durchgang.gd"
}

static var infos: Dictionary = {}

## The kit of a piece (a new one: it is built with it).
static func kit(def: String) -> AreaKit:
	var script: GDScript = load(str(SCRIPTS[def]))
	return script.new() as AreaKit

## What a piece says about itself (see AreaKit).
static func info(def: String) -> Dictionary:
	if not infos.has(def):
		infos[def] = kit(def).info()
	return infos[def]

## The pieces that can be built at all (those whose script is there).
static func pool() -> Array[String]:
	var out: Array[String] = []
	for id: String in POOL:
		if ResourceLoader.exists(str(SCRIPTS[id])):
			out.append(id)
	return out

static func transitions() -> Array[String]:
	var out: Array[String] = []
	for id: String in TRANSITIONS:
		if ResourceLoader.exists(str(SCRIPTS[id])):
			out.append(id)
	return out

## (v0.89) The old route after the ride is not the same every night either: its rooms stay
## (they are the building blocks), but where its desks stand and which ways through them
## are open is diced from the night's seed (dice of their own: the areas of a seed stay as
## they were). Both sides of a co-op night build the same from the seed.
##   desk     the room whose desk lifts the lockdown: security, archive, server, staff
##   block    a stretch of the long corridor of the administration that has caved in
##            ("" none, "east": round through the post room, "west": through the meeting room)
##   cafe     the way on to the canteen: "ring" (the gate off the corridor) or "staff" (that
##            gate is jammed; a gate from the staff room opens instead)
##   control  where the gate of the facility is opened in the terminal: "deck" (the control
##            room on the gallery) or an emergency desk on the floor of the hall ("west", "east")
## The classic night, the showcase and the checks keep the route as it always was.
##
## (v0.94, Henry: the fixed stretches still felt learnt by heart.) Four more forks, diced
## after the four above (so those stay what they were for a seed):
##   entry    how the squad gets from the terminal into the administration: "gate" (the
##            big gate to the checkpoint) or "west" (that gate is wedged; a service passage
##            off the terminal's west wall runs north to the open office - a long way round)
##   exit     the way on from the canteen once the lockdown is over: "north" (the gate to
##            the central hall), "west" (round through the store, a supply passage and the
##            sick bay - longer) or "east" (through the kitchen and a plant passage straight
##            into the plant rooms - shorter: the central hall is only passed at its edge)
##   power    where the emergency power of the lock is switched on: "generator", "pump" (the
##            pump room) or "west" (a distribution room behind the sick bay)
##   labs     the laboratory corridor: "corridor" (open) or caved in half-way, the way round
##            through laboratory B and quarantine ("west") or through the cold store, a
##            cooling passage and the flooded laboratory ("east")
const OLD_DESKS := ["security", "archive", "server", "staff"]
const OLD_BLOCKS := ["", "east", "west"]
const OLD_CAFE := ["ring", "staff"]
const OLD_CONTROLS := ["deck", "west", "east"]
const OLD_ENTRIES := ["gate", "west"]
const OLD_EXITS := ["north", "west", "east"]
const OLD_POWERS := ["generator", "pump", "west"]
const OLD_LABS := ["corridor", "west", "east"]
## (And before the station: in the villa the door from the hall to the dining room may be
## barricaded - "hall" open, the way round through salon and library "west", or through
## the gallery of paintings and the kitchen "east".)
const OLD_VILLAS := ["hall", "west", "east"]
## (And the decontamination lock into the research wing: "middle" as ever, or the middle one
## is jammed and a lock beside it leads into laboratory A ("west") or C ("east"). Never on a
## night whose last chain of areas ends in the twin of the middle one: see old_route.)
const OLD_LOCKS := ["middle", "west", "east"]
## (Where the helicopter sets the squad down: on the drive, or on the lawn west or east of
## the villa - HiveMap.LANDING_PADS.)
const OLD_LANDINGS := ["south", "west", "east"]
## (v0.95, Henry: a second station where the squad comes down after the villa - the same
## story, but built otherwise.) "u1" the hall as it always was, "nord" the freight station
## (HiveStationNord): a narrow platform with a concourse behind it, the signal box at the
## west end, Nadja's lock at the east end; "werk" the works station (HiveStationWerk): a
## maintenance hall with goods wagons parked on a siding, the signal box and Nadja's lock in
## its south wall, the depot at the west end. Diced with dice of their own, a third each.
const OLD_STATIONS := ["u1", "nord", "werk"]
## The forks of the old route in the order --hive-old= names them.
const OLD_KEYS := ["desk", "block", "cafe", "control", "entry", "exit", "power", "labs", "villa", "lock", "landing", "bahnhof"]
const OLD_CHOICES := {
	"desk": OLD_DESKS, "block": OLD_BLOCKS, "cafe": OLD_CAFE, "control": OLD_CONTROLS,
	"entry": OLD_ENTRIES, "exit": OLD_EXITS, "power": OLD_POWERS, "labs": OLD_LABS, "villa": OLD_VILLAS, "lock": OLD_LOCKS,
	"landing": OLD_LANDINGS, "bahnhof": OLD_STATIONS
}
## The route as it always was.
const OLD_CLASSIC := {"desk": "security", "block": "", "cafe": "ring", "control": "deck", "entry": "gate", "exit": "north", "power": "generator", "labs": "corridor", "villa": "hall", "lock": "middle", "landing": "south", "bahnhof": "u1"}
## (For the test room: a classic night whose key begins so carries the forks it wants in its
## "old": see old_visit and Sandbox.OLD_VISIT.)
const OLD_VISIT_KEY := "altweg"

## The classic night with one fork of the old route set (for the test room).
static func old_visit(fork: String, value: String) -> Dictionary:
	var night := classic()
	night.key = "%s_%s_%s" % [OLD_VISIT_KEY, fork, value]
	night["old"] = {fork: value}
	return night

static func old_route(night: Dictionary) -> Dictionary:
	var out := OLD_CLASSIC.duplicate()
	for arg in OS.get_cmdline_user_args():
		# (For pictures and checks: --hive-old=desk,block,cafe,control,entry,exit,power,labs;
		# words left out stay as they always were.)
		if arg.begins_with("--hive-old="):
			var words := arg.trim_prefix("--hive-old=").split(",")
			for i in range(mini(words.size(), OLD_KEYS.size())):
				out[OLD_KEYS[i]] = words[i]
			return out
	if str(night.get("key", "")).begins_with(OLD_VISIT_KEY):
		out.merge(night.get("old", {}), true)
		return out
	var seed_value := int(night.get("seed", 0))
	if bool(night.get("classic", true)) or seed_value <= 0:
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("hive-altbau-%d" % seed_value)
	out.desk = OLD_DESKS[rng.randi_range(0, OLD_DESKS.size() - 1)]
	out.block = OLD_BLOCKS[rng.randi_range(0, OLD_BLOCKS.size() - 1)]
	out.cafe = OLD_CAFE[rng.randi_range(0, OLD_CAFE.size() - 1)]
	out.control = OLD_CONTROLS[rng.randi_range(0, OLD_CONTROLS.size() - 1)]
	# Never quite the night one knows by heart: the desk in the security centre with the
	# corridor whole and the usual gate comes with the corridor caved in before it.
	if out.desk == "security" and out.block == "" and out.cafe == "ring":
		out.block = "east"
	# (v0.94) The forks further on: the wedged gate on not quite half the nights, the rest a
	# third each.
	out.entry = "west" if rng.randf() < 0.42 else "gate"
	# (Where the terminal's west gate leads into a chain of areas, its west wall is that
	# gate's: the service passage is not there that night.)
	if walks_in(night):
		out.entry = "gate"
	out.exit = OLD_EXITS[rng.randi_range(0, OLD_EXITS.size() - 1)]
	out.power = OLD_POWERS[rng.randi_range(0, OLD_POWERS.size() - 1)]
	out.labs = OLD_LABS[rng.randi_range(0, OLD_LABS.size() - 1)]
	# Past the canteen, too, never all of it as it always was.
	if out.exit == "north" and out.power == "generator" and out.labs == "corridor":
		out.labs = "west" if rng.randf() < 0.5 else "east"
	# The villa: the hall's door open on half the nights.
	out.villa = "hall" if rng.randf() < 0.5 else ("west" if rng.randf() < 0.5 else "east")
	out.lock = OLD_LOCKS[rng.randi_range(0, OLD_LOCKS.size() - 1)]
	# (v0.95, Henry: the start at the villa is always the usual one) The helicopter always sets
	# down on the drive. (The dice are still drawn, so that what is diced after stays a seed's.)
	if rng.randf() >= 0.4:
		rng.randf()
	out.landing = "south"
	for chain: Dictionary in night.get("chains", []):
		if str(chain.get("in", "")) == "decon":
			out.lock = "middle"
	# (v0.95) Which station the stairs come down to: dice of its own, so that every other
	# fork of a seed stays what it was.
	var station_rng := RandomNumberGenerator.new()
	station_rng.seed = hash("hive-bahnhof-%d" % seed_value)
	out.bahnhof = OLD_STATIONS[mini(int(station_rng.randf() * OLD_STATIONS.size()), OLD_STATIONS.size() - 1)]
	return out

static func classic() -> Dictionary:
	return {"classic": true, "key": "classic", "seed": 0, "pieces": [], "links": []}

static func opposite(side: int) -> int:
	return (side + 2) % 4

static func heading(side: int) -> Vector2:
	return HiveCore.OUT[side]

## The simulation hall (TokyoHall) east of the terminal is a room a night may have: so
## often, decided by the seed with dice of their own (the areas of a seed stay as they
## were). A night has it if its "tokyo" says so; its key says so as well, so that a map
## built without it is built anew (HiveMap.layout_key). The night goes to a co-op guest as
## it is (NetLink.start_match): both have the hall or neither.
const TOKYO_CHANCE := 0.4

static func tokyo_of(seed_value: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("hive-tokio-%d" % seed_value)
	return rng.randf() < TOKYO_CHANCE

## The same night with the hall or without it.
static func with_tokyo(night: Dictionary, on: bool) -> Dictionary:
	var out := night.duplicate()
	var key := str(out.get("key", "classic")).trim_suffix("+tokio")
	out["tokyo"] = on
	out["key"] = key + ("+tokio" if on else "")
	return out

## The room a night must have (chosen before the second mission starts, Profile.room):
## an area of POOL, or ROOM_TOKYO for the simulation hall; "" leaves it to chance.
const ROOM_TOKYO := "tokio"

## The rooms that can be chosen, in the order the menu goes through them ("" first).
static func rooms() -> Array[String]:
	var out: Array[String] = ["", ROOM_TOKYO]
	out.append_array(pool())
	return out

## What a choosable room is called in the menu.
static func room_label(id: String) -> String:
	if id == "":
		return "ZUFALL"
	if id == ROOM_TOKYO:
		return "TOKIO-SIMULATION"
	if pool().has(id):
		return str(info(id).get("label", id.to_upper()))
	return id.to_upper()

## The night of a seed: the old route as its spine, chains of areas in some of its seams
## (see SEAMS), and perhaps the simulation hall (tokyo_of). With `must` (an area of the
## pool, or ROOM_TOKYO) that room is surely in it; the rest stays as the dice say.
## With a `length` (LENGTHS) it has that many areas; the night keeps it (its "length").
static func plan(seed_value: int, must: String = "", length: String = "") -> Dictionary:
	if not LENGTHS.has(length):
		length = ""
	var night: Dictionary
	if must == ROOM_TOKYO:
		night = with_tokyo(_plan(seed_value, "", length, true), true)
	else:
		if not pool().has(must):
			must = ""
		# (v0.95) The research cascade comes on nights of its own (dice of their own, so that
		# the other nights stay what they were): it is then the first area of the night.
		var made := {}
		if must == "" and kaskade_of(seed_value):
			made = _plan(seed_value, KASKADE, length)
			# (Where it finds no room, the night is the one it would have been without it.)
			if not (made.get("areas", []) as Array).has(KASKADE):
				made = {}
		if made.is_empty():
			made = _plan(seed_value, must, length)
		night = with_tokyo(made, tokyo_of(seed_value) and not skips(made))
	if length != "":
		# (Before "+tokio", which with_tokyo takes off and puts on again.)
		night["length"] = length
		var hall := bool(night.get("tokyo", false))
		night["key"] = str(night.get("key", "")).trim_suffix("+tokio") + "+" + length + ("+tokio" if hall else "")
	if bool(lift_dice(seed_value).t1):
		night = lift_swap(night)
	return with_jungle(night, jungle_of(seed_value))

## The secret jungle (JungleLevel): on so many nights its portal stands somewhere in the
## facility, decided by the seed with dice of its own. Its mark is at the front of the key
## ("dschungel:"), out of the way of the marks at its end.
const JUNGLE_CHANCE := 0.3
const JUNGLE_KEY := "dschungel:"

static func jungle_of(seed_value: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("hive-dschungel-%d" % seed_value)
	return rng.randf() < JUNGLE_CHANCE

static func with_jungle(night: Dictionary, on: bool) -> Dictionary:
	var out := night.duplicate()
	var key := str(out.get("key", "classic")).trim_prefix(JUNGLE_KEY)
	out["jungle"] = on
	out["key"] = (JUNGLE_KEY if on else "") + key
	return out

## (v0.95) The research cascade (scripts/areale/kaskade.gd, Henry's terraced laboratory):
## so often a night has it, decided by dice of its own. LATER: areas of the pool that are
## only in a night that has them by such dice or by choice (Profile.room).
const KASKADE := "kaskade"
const KASKADE_CHANCE := 0.3
const LATER := ["kaskade"]
## (v0.95) Areas that are no part of the pool: the reception hall, where the first chain of
## a night ends that skips the terminal (see SKIP). In the showcase and the test room.
const EMPFANG := "empfang"
const HUB := "transithub"
## (v0.95, Henry: not always the main lobby after the train) How often the train comes in at
## the transit hub on a night it is not derailed, and how often the first chain after the
## crash or the hub skips the terminal (ending in the reception hall and a lift to the
## administration). Dice of their own: a night that has neither stays what it was.
const HUB_CHANCE := 0.4
const SKIP_CHANCE := 0.5

static func route_dice(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("hive-wege-%d" % seed_value)
	return {"hub": rng.randf() < HUB_CHANCE, "skip": rng.randf() < SKIP_CHANCE}

## Whether a night skips the terminal (and so has no simulation hall).
static func skips(night: Dictionary) -> bool:
	return bool(night.get("skip", false))
const SPECIAL := ["empfang"]

static func kaskade_of(seed_value: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("hive-kaskade-%d" % seed_value)
	return rng.randf() < KASKADE_CHANCE

## On a night with a crash the first chain begins in the tunnel.
static func _plan(seed_value: int, must: String = "", length: String = "", hall: bool = false) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("hive-areale-%d" % seed_value)
	var crash := rng.randf() < 0.5
	# (v0.95) The way after the ride, with dice of its own: the train may come in at the
	# transit hub instead of the terminal, and after the crash or the hub the first chain may
	# end in the reception hall and a lift to the administration - the terminal is skipped.
	var route := route_dice(seed_value)
	var hub := not crash and bool(route.hub)
	var skip := (crash or hub) and bool(route.skip) and not hall
	var order := pool()
	# (v0.95) Areas added later are not shuffled with the old ones: the night of a seed stays
	# what it was unless it is one of theirs.
	for later: String in LATER:
		if later != must:
			order.erase(later)
	_shuffle(rng, order)
	var count := mini(_weighted(rng, LENGTHS[length].counts if LENGTHS.has(length) else AREA_COUNTS), order.size())
	var per := seams_for(rng, crash or hub, count)
	var pick := lift_dice(seed_value)
	pick["hub"] = hub
	pick["skip"] = skip
	if skip:
		# (No chain after the terminal on a night that skips it: its areas come after the
		# security centre instead.)
		if per.has("s1"):
			per["s2"] = int(per.get("s2", 0)) + int(per.s1)
			per.erase("s1")
		pick.walk = false
	if hall:
		pick.walk = false
		pick.walk4 = false
	# (A chain walked into that finds no room beside the facility is ridden into after all.)
	var picks: Array = [pick]
	if bool(pick.get("walk", false)) or bool(pick.get("walk2", false)) or bool(pick.get("walk3", false)) or bool(pick.get("walk4", false)):
		var riding := pick.duplicate()
		for key in ["walk", "walk2", "walk3", "walk4"]:
			riding[key] = false
		picks.append(riding)
	for chosen: Dictionary in picks:
		var mark := lift_mark(chosen)
		for attempt in range(ATTEMPTS):
			var night := _night(rng, seed_value, crash, per, order, false, must, chosen)
			if not night.is_empty():
				night.tries = attempt + 1
				night.key = str(night.key).replace("s%d" % seed_value, "s%d%s" % [seed_value, mark])
				return night
		# What can always be laid: corridors as straight as they can be.
		for attempt in range(ATTEMPTS):
			var night := _night(rng, seed_value, crash, per, order, true, must, chosen)
			if not night.is_empty():
				night.key = str(night.key).replace("s%d" % seed_value, "s%d%s" % [seed_value, mark])
				night.tries = ATTEMPTS + attempt + 1
				return night
	# (Never seen: the night without areas but the crash's.)
	var least := {"s0": 1} if crash else {}
	var bare := _night(rng, seed_value, crash, least, order, false)
	bare.tries = ATTEMPTS * 2 + 1
	return bare

## How many areas each seam gets: the crash's always one, the others diced among the
## seams of the old route, one each (two only where there are more areas than seams).
static func seams_for(rng: RandomNumberGenerator, crash: bool, count: int) -> Dictionary:
	var per := {}
	var left := count
	if crash:
		per["s0"] = 1
		left -= 1
	var seams: Array = ["s1", "s2", "s3", "s4"]
	_shuffle(rng, seams)
	var k := 0
	while left > 0:
		var seam: String = seams[k % seams.size()]
		per[seam] = int(per.get(seam, 0)) + 1
		left -= 1
		k += 1
	return per

## A night with a given share of areas per seam (`per`: seam -> count), for the checks and
## the test room: nothing of it is diced but the corridors and the objectives.
static func plan_with(seed_value: int, crash: bool, per: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("hive-areale-with-%d" % seed_value)
	var order := pool()
	for attempt in range(ATTEMPTS * 2):
		var night := _night(rng, seed_value, crash, per, order, attempt >= ATTEMPTS)
		if not night.is_empty():
			night.tries = attempt + 1
			night.key = "w%d_%s_%s" % [seed_value, "c" if crash else "t", str(per.keys())]
			return night
	return {}

## A night with a chain in every seam, the crash first, and every area of the pool in it
## (for the checks and the tools: --hive-layout=all, HiveDirector.seed_wanted -4).
static func every_seam() -> Dictionary:
	var per := {}
	var seams: Array = ["s4", "s1", "s2", "s3", "s0"]
	for k in range(maxi(pool().size(), seams.size())):
		var seam: String = seams[k % seams.size()]
		per[seam] = int(per.get(seam, 0)) + 1
	var night := plan_with(1, true, per)
	if not night.is_empty():
		night.key = "all"
	return night

## One try at a night. {} if a chain got stuck.
static func _night(rng: RandomNumberGenerator, seed_value: int, crash: bool, per: Dictionary, order: Array, straight: bool, must: String = "", pick: Dictionary = {}) -> Dictionary:
	var pieces: Array = []
	var links: Array = []
	var chains: Array = []
	var areas: Array[String] = []
	var lifts: Array[String] = []
	var avail: Array = order.duplicate()
	for seam: String in SEAM_ORDER:
		var count := int(per.get(seam, 0))
		var hub := bool(pick.get("hub", false))
		if count <= 0 or (seam == "s0" and not crash and not hub):
			continue
		var spec: Dictionary = seam_spec(seam, pick)
		var skip := seam == "s0" and bool(pick.get("skip", false))
		if skip:
			# (v0.95) Out by a lift straight into the administration (the one the chain after
			# the terminal would come back up in), the reception hall the last area before it.
			spec["in"] = str(seam_spec("s1", pick)["in"])
			spec["to"] = "admin"
			count += 1
		var index := chains.size()
		var at := Vector3(START.x + index * CHAIN_SPACING, BASE, START.z)
		var want := {"chain": index, "count": count, "order": avail, "start_at": at}
		# (The chosen room comes first in the first chain that is laid.)
		if must != "" and not areas.has(must) and avail.has(must):
			want.must = must
		if skip:
			want.count = count
			want.last = EMPFANG
		if seam == "s0":
			want.start_def = HUB if hub else "absturz"
		elif DOORS.has(str(spec.out)):
			# (v0.94) A short passage straight out of the old room's wall (DOORS): the chain
			# lies right beside the facility then, on its floor, and keeps clear of it.
			var gate: Dictionary = DOORS[spec.out]
			want.start_def = WALK_DEF
			want.start_port = {"side": int(gate.toward), "at": WALK_WIDE * 0.5, "y": 0.0, "room": "gang", "role": "out"}
			want.start_in = {"side": opposite(int(gate.toward)), "at": WALK_WIDE * 0.5, "y": 0.0, "room": "gang", "role": "in"}
			var mouth: Vector2 = gate.mouth
			want.start_at = Vector3(mouth.x + HiveCore.OUT[int(gate.toward)].x * WALK_LONG, BASE, mouth.y + HiveCore.OUT[int(gate.toward)].y * WALK_LONG)
			want.west = -INF
			want.keep_off = OLD_MAP
		else:
			want.start_def = LIFT_DEF
			want.start_port = {"side": int(LIFTS[spec.out].door), "at": CABIN * 0.5, "y": 0.0, "room": "kabine", "role": "out"}
			want.start_at = Vector3(at.x, BASE - LIFT, at.z)
			lifts.append(str(spec.out))
		if str(spec.in) == "decon":
			want.end_def = END
		else:
			want.end_def = LIFT_DEF
			want.end_side = int(LIFTS[spec.in].door)
			lifts.append(str(spec.in))
		var made := _chain(rng, want, pieces, straight)
		if made.is_empty():
			return {}
		# (Which lift each twin stands for: its lettering is that one's.)
		if DOORS.has(str(spec.out)):
			made.pieces[0].door = str(spec.out)
		elif str(spec.out) != "":
			made.pieces[0].lift = str(spec.out)
		if str(spec.in) != "decon":
			made.pieces[made.pieces.size() - 1].lift = str(spec.in)
		pieces.append_array(made.pieces)
		links.append_array(made.links)
		for def: String in made.areas:
			areas.append(def)
			avail.erase(def)
		chains.append({
			"seam": seam, "from": str(spec.from), "to": str(spec.to), "out": str(spec.out), "in": str(spec.in),
			"first": str(made.pieces[0].id), "last": str(made.pieces[made.pieces.size() - 1].id), "areas": made.areas
		})
	if must != "" and not areas.has(must):
		return {}
	var index := 0
	for piece: Dictionary in pieces:
		if str(piece.kind) == "area":
			piece.area_index = index
			index += 1
	return {
		"classic": false, "seed": seed_value, "key": "s%d" % seed_value + ("+r_" + must if must != "" else ""), "must": must, "crash": crash, "arrival": "absturz" if crash else (HUB if bool(pick.get("hub", false)) else "terminal"),
		"hub": bool(pick.get("hub", false)) and not crash, "skip": bool(pick.get("skip", false)),
		"chains": chains, "areas": areas, "lifts": lifts, "pieces": pieces, "links": links, "checkpoint": -1, "tries": 0
	}

## Every area and every transition in one night, for the test room and the checks: the
## crash and its emergency stair, all areas in the order of the pool, and between them
## every kind of transition, to a lock like the decontamination lock; beside it a second,
## short way from the arrival platform to the twin of a freight lift.
static func showcase() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var kinds: Array = []
	var all := transitions()
	for i in range(pool().size() + SPECIAL.size() + 1):
		kinds.append(all[i % all.size()])
	var shown: Array = pool()
	shown.append_array(SPECIAL)
	var want := {"chain": 0, "start_def": "absturz", "start_at": START, "count": shown.size(), "order": shown, "kinds": kinds, "keep_order": true, "end_def": END}
	var first := {}
	for attempt in range(ATTEMPTS):
		first = _chain(rng, want, [], attempt >= ATTEMPTS - 10)
		if not first.is_empty():
			break
	var pieces: Array = first.pieces
	var links: Array = first.links
	var second := {"chain": 1, "start_def": "ankunft", "start_at": START + Vector3(0, 0, 230.0), "count": 0, "order": [], "kinds": ["buerogang"], "keep_order": true, "end_def": LIFT_DEF, "end_side": HiveCore.SOUTH}
	for attempt in range(ATTEMPTS):
		var more := _chain(rng, second, pieces, attempt >= ATTEMPTS - 10)
		if not more.is_empty():
			pieces.append_array(more.pieces)
			links.append_array(more.links)
			break
	# (v0.95) And the transit hub, the second station, with a short way to a lift's twin.
	var third := {"chain": 2, "start_def": HUB, "start_at": START + Vector3(0, 0, 460.0), "count": 0, "order": [], "kinds": ["laborgang"], "keep_order": true, "end_def": LIFT_DEF, "end_side": HiveCore.SOUTH}
	for attempt in range(ATTEMPTS):
		var more := _chain(rng, third, pieces, attempt >= ATTEMPTS - 10)
		if not more.is_empty():
			pieces.append_array(more.pieces)
			links.append_array(more.links)
			break
	return {
		"classic": false, "seed": -1, "key": "showcase", "showcase": true, "crash": true, "arrival": "absturz", "chains": [],
		"areas": first.areas, "lifts": [], "pieces": pieces, "links": links, "checkpoint": -1, "tries": 0
	}

static func _weighted(rng: RandomNumberGenerator, weights: Dictionary) -> int:
	var total := 0
	for key in weights:
		total += int(weights[key])
	var roll := rng.randi_range(1, total)
	for key in weights:
		roll -= int(weights[key])
		if roll <= 0:
			return int(key)
	return int(weights.keys()[0])

static func _shuffle(rng: RandomNumberGenerator, list: Array) -> void:
	for k in range(list.size() - 1, 0, -1):
		var other := rng.randi_range(0, k)
		var swap: Variant = list[k]
		list[k] = list[other]
		list[other] = swap

# ---------------------------------------------------------------- laying a chain out

## (The west limit and the rectangles of the old map a chain being laid keeps to: see _chain.)
static var _west := WEST
static var _keep_off: Array = []

## One try at a chain: its head (the crash, an arrival or the twin of a lift) with its way
## out on `start_at`, `count` areas of `order`, each joined to the last by a transition,
## and its end (the lock or the twin of a lift whose door is on `end_side`). `placed`: the
## pieces of the night so far (nothing may lie on them). Returns {pieces, links, areas} or
## {} if it got stuck. `straight`: corridors as straight as they can be (every area entered
## from the south and left to the north, no stairs).
static func _chain(rng: RandomNumberGenerator, want: Dictionary, placed: Array, straight: bool) -> Dictionary:
	var all: Array = placed.duplicate()
	var pieces: Array = []
	var links: Array = []
	var start: Vector3 = want.start_at
	var head_def := str(want.start_def)
	var h_info := info(head_def)
	var h_port: Dictionary = want.get("start_port", _ports(h_info, "out")[0])
	var h_xz := _port_xz(h_info, h_port)
	var h_origin := start - Vector3(h_xz.x, float(h_port.y), h_xz.y)
	var head := _piece(all.size(), head_def, h_info, h_origin, want.get("start_in", {}), h_port)
	head.chain = int(want.chain)
	# (v0.94) A chain beside the facility: no west limit, but the old map kept clear of.
	_west = float(want.get("west", WEST))
	_keep_off = want.get("keep_off", [])
	pieces.append(head)
	all.append(head)
	var order: Array = (want.order as Array).duplicate()
	var count := int(want.count)
	var kinds: Array = want.get("kinds", [])
	var keep_order := bool(want.get("keep_order", false))
	var last_kind := ""
	var stairs_used := 0
	var areas: Array[String] = []
	var cursor: Dictionary = head
	var placed_areas := 0
	var step := 0
	while true:
		var final := placed_areas >= count
		var choices: Array = [str(want.end_def)] if final else (order.slice(0, 1) if keep_order else order.duplicate())
		var forced := not final and placed_areas == 0 and order.has(str(want.get("must", "")))
		if forced:
			choices = [str(want.must)]
		# (v0.95) An area that has to be the chain's last (the reception hall of a night that
		# skips the terminal).
		var closing := not final and want.has("last") and placed_areas == count - 1
		if closing:
			forced = true
			choices = [str(want.last)]
		var done := false
		for tries in range(STEP_TRIES):
			if choices.is_empty():
				break
			var def: String = str(choices[0]) if keep_order or final or forced else str(choices[rng.randi() % choices.size()])
			var kind: String = str(kinds[step]) if step < kinds.size() else _pick_kind(rng, last_kind, stairs_used, straight)
			var made := _join(rng, all, cursor, kind, def, 0, straight, int(want.get("end_side", -1)) if final else -1)
			if made.is_empty():
				continue
			for entry: Dictionary in [made.transition, made.piece]:
				entry.chain = int(want.chain)
				pieces.append(entry)
				all.append(entry)
			links.append_array(made.links)
			last_kind = kind
			if kind == "treppenhaus":
				stairs_used += 1
			cursor = made.piece
			done = true
			if not final:
				order.erase(def)
				areas.append(def)
				placed_areas += 1
			break
		if not done:
			return {}
		step += 1
		if final:
			break
	return {"pieces": pieces, "links": links, "areas": areas}

static func _pick_kind(rng: RandomNumberGenerator, last: String, stairs_used: int, straight: bool) -> String:
	var options: Array[String] = []
	for id in transitions():
		if id == last:
			continue
		if id == "treppenhaus" and (stairs_used >= 2 or straight):
			continue
		options.append(id)
	if options.is_empty():
		options = transitions()
	return options[rng.randi() % options.size()]

## The ports of a piece of one role ("in" or "out"; "both" counts for either).
static func _ports(piece_info: Dictionary, role: String) -> Array:
	var out: Array = []
	for port: Dictionary in piece_info.get("ports", []):
		if str(port.role) == role or str(port.role) == "both":
			out.append(port)
	return out

static func _port_xz(piece_info: Dictionary, port: Dictionary) -> Vector2:
	var spot := AreaKit.port_spot(Vector3.ZERO, piece_info.size, port)
	return Vector2(spot.x, spot.z)

static func _piece(index: int, def: String, piece_info: Dictionary, origin: Vector3, in_port: Dictionary, out_port: Dictionary) -> Dictionary:
	var size: Vector2 = piece_info.size
	var heights: Array = []
	for level in piece_info.get("levels", [0.0]):
		heights.append(snappedf(origin.y + float(level), 0.01))
	var parts: Array = [Rect2(origin.x, origin.z, size.x, size.y)]
	for extra: Rect2 in piece_info.get("reach", []):
		parts.append(Rect2(origin.x + extra.position.x, origin.z + extra.position.y, extra.size.x, extra.size.y))
	return {
		"id": "p%d" % index, "def": def, "kind": str(piece_info.kind), "index": index, "origin": origin, "size": size,
		"in": in_port, "out": out_port, "parts": parts, "heights": heights, "chain": 0, "area_index": -1,
		"rooms": [], "points": {}, "shape": {}
	}

## Joins the next piece (`def`) to `cursor` through a transition of `kind`: the
## transition and the piece in their places and the doorways between them, or {} where
## nothing fits.
## (`in_side`: the side the next piece must be entered on - the twin of a lift, whose door
## is where the real one's is - or -1.)
static func _join(rng: RandomNumberGenerator, pieces: Array, cursor: Dictionary, kind: String, def: String, first: int, straight: bool, in_side: int = -1) -> Dictionary:
	var cursor_info := info(str(cursor.def))
	var next_info := info(def)
	var t_info := info(kind)
	# Which way out of the cursor: a port of its own (an arrival's is given).
	var outs: Array = [cursor.out] if not (cursor.out as Dictionary).is_empty() else _ports(cursor_info, "out")
	if (cursor.out as Dictionary).is_empty():
		var used_in: Dictionary = cursor["in"]
		outs = outs.filter(func(port: Dictionary) -> bool: return not (int(port.side) == int(used_in.get("side", -1)) and absf(float(port.at) - float(used_in.get("at", -99.0))) < 0.01 and absf(float(port.y) - float(used_in.get("y", -99.0))) < 0.01))
		if straight:
			outs = outs.filter(func(port: Dictionary) -> bool: return int(port.side) == HiveCore.NORTH)
	if outs.is_empty():
		return {}
	var out_port: Dictionary = outs[rng.randi() % outs.size()]
	var from := AreaKit.port_spot(cursor.origin, cursor.size, out_port)
	var s1 := int(out_port.side)
	# Never back south out of an area: the way goes on north, east or west.
	if s1 == HiveCore.SOUTH and not straight and str(cursor.kind) == "area":
		return {}
	var ins: Array = _ports(next_info, "in")
	if in_side >= 0:
		ins = ins.filter(func(port: Dictionary) -> bool: return int(port.side) == in_side)
	elif straight:
		ins = ins.filter(func(port: Dictionary) -> bool: return int(port.side) == HiveCore.SOUTH)
	if ins.is_empty():
		return {}
	var in_port: Dictionary = ins[rng.randi() % ins.size()]
	var end_side := opposite(int(in_port.side))
	var bend := end_side != s1
	if bend and ((straight and in_side < 0 and str(cursor.kind) == "area") or not bool(t_info.get("bends", true)) or end_side == opposite(s1)):
		return {}
	# The height on the far side of the transition.
	var rise := 0.0
	if float(t_info.get("rise", 0.0)) > 0.0:
		var up := from.y + LIFT
		var down := from.y - LIFT
		var can_up := up <= HIGHEST + 0.01
		var can_down := down >= LOWEST - 0.01
		if can_up and can_down:
			rise = LIFT if rng.randf() < 0.5 else -LIFT
		elif can_up:
			rise = LIFT
		elif can_down:
			rise = -LIFT
		else:
			return {}
	var lengths: Array = t_info.get("lengths", [10.0, 24.0])
	# (v0.94) Out of the passage beside the facility the first stretch may run further, so that
	# an area of any size finds room clear of the facility.
	var stretch := 2.6 if not _keep_off.is_empty() and str(cursor.kind) == "door" else 1.0
	var l1 := rng.randf_range(float(lengths[0]), float(lengths[1]) * stretch)
	var l2 := rng.randf_range(float(lengths[0]), float(lengths[1]))
	if bend:
		l1 = maxf(l1, float(t_info.width) + 8.0)
	var shape := shape_of(kind, t_info, Vector2(from.x, from.z), from.y, s1, end_side if bend else -1, snappedf(l1, 0.5), snappedf(l2, 0.5), rise)
	var end_xz: Vector2 = shape.end
	var end_y := from.y + rise
	var base := end_y - float(in_port.y)
	if base < LOWEST - 0.01 or base > HIGHEST + 0.01:
		return {}
	var top := base
	for level in next_info.get("levels", [0.0]):
		top = maxf(top, base + float(level))
	if top > TOP + 0.01:
		return {}
	var port_xz := _port_xz(next_info, in_port)
	var origin := Vector3(end_xz.x - port_xz.x, base, end_xz.y - port_xz.y)
	var transition := {
		"id": "p%d" % (first + pieces.size()), "def": kind, "kind": "transition", "index": first + pieces.size(), "origin": Vector3(0, from.y, 0), "size": Vector2.ZERO,
		"in": {}, "out": {}, "parts": shape.parts, "heights": [snappedf(from.y, 0.01), snappedf(end_y, 0.01)], "chain": 0, "area_index": -1,
		"rooms": [], "points": {}, "shape": shape, "room_in": str(shape.room_in), "room_out": str(shape.room_out)
	}
	var piece := _piece(first + pieces.size() + 1, def, next_info, origin, in_port, {})
	piece.event = choose_event(rng, next_info)
	# Does it fit: not on anything that is there, and nothing of it too far west.
	for part: Rect2 in (transition.parts as Array) + (piece.parts as Array):
		if part.position.x < _west:
			return {}
		# (v0.94) Clear of the old map, for a chain that lies beside it.
		if _clashes(part, _keep_off, APART):
			return {}
	for part: Rect2 in transition.parts:
		for other: Dictionary in pieces:
			var joined: bool = other == cursor
			if _clashes(part, other.parts, 0.0 if joined else APART):
				return {}
	for part: Rect2 in piece.parts:
		for other: Dictionary in pieces:
			if _clashes(part, other.parts, APART):
				return {}
		for mine: Rect2 in transition.parts:
			# (The transition's own rooms touch the piece where they meet; nothing else does.)
			if part.grow(-0.05).intersects(mine):
				return {}
	cursor.out = out_port
	var links: Array = []
	# The doorway from the cursor into the transition, and from the transition into the piece.
	var out_room := str(cursor.get("room_out", "")) if str(cursor.kind) == "transition" else str(out_port.room)
	links.append({"a": cursor.id, "a_room": out_room, "b": transition.id, "b_room": str(transition.room_in), "side": s1, "spot": from, "name": "%s_out" % cursor.id, "open": bool(out_port.get("open", false))})
	links.append({"a": transition.id, "a_room": str(transition.room_out), "b": piece.id, "b_room": str(in_port.room), "side": end_side, "spot": Vector3(end_xz.x, end_y, end_xz.y), "name": "%s_in" % piece.id, "open": true})
	return {"transition": transition, "piece": piece, "links": links}

static func _clashes(part: Rect2, others: Array, gap: float) -> bool:
	for other: Rect2 in others:
		if gap <= 0.0:
			if part.grow(-0.05).intersects(other.grow(-0.05)):
				return true
		elif part.grow(gap * 0.5).intersects(other.grow(gap * 0.5)):
			return true
	return false

# ---------------------------------------------------------------- what is to be done in an area

## The kinds of objective an area can have (see HiveDirector: what each wants done). No
## area is only walked through: each has a reason to stay and fight before its way out
## opens.
##   collect   find and pick up so many things that lie about the area (spots.items)
##   hack      a door is opened from a terminal: [E] there, then hold near it while it
##             works and more of them come (spots.goal)
##   restore   switch on two or three things (pumps, breakers) at their places
##             (spots.switches), then a short hold while it comes up
##   hold      stay at a place until the progress is full (spots.goal)
##   lockdown  the doors shut behind the squad, hold until they open again (spots.goal)
##   clear     every one of its guards has to fall (posts)
##   puzzle    (v0.95) the room's own riddle in steps (AreaPuzzle.KINDS)
const OBJECTIVES := ["collect", "hack", "restore", "hold", "lockdown", "clear", "puzzle"]

## One of the objectives an area allows (its "events"), for the night of `rng`; which of
## its spots are used is diced too.
static func choose_event(rng: RandomNumberGenerator, piece_info: Dictionary) -> Dictionary:
	var events: Array = piece_info.get("events", [])
	if events.is_empty():
		return {}
	var event: Dictionary = (events[rng.randi() % events.size()] as Dictionary).duplicate(true)
	# (v0.95, Henry) A room with a riddle of its own has it in every night (the die above is
	# still thrown, so that the rest of the night's dice stay as they were).
	if piece_info.has("riddle"):
		return {"kind": "puzzle", "goal": str(piece_info.riddle)}
	var spots: Dictionary = piece_info.get("spots", {})
	match str(event.kind):
		"collect":
			var places: Array = range((spots.get("items", []) as Array).size())
			_shuffle(rng, places)
			event.items = places.slice(0, mini(int(event.get("count", 3)), places.size()))
		"restore":
			var places: Array = range((spots.get("switches", []) as Array).size())
			_shuffle(rng, places)
			event.switches = places.slice(0, mini(int(event.get("count", 2)), places.size()))
	return event

## What is wrong with the objective of an area (empty: it can be done): its kind is
## known, and what it needs is there and lies inside the area.
static func event_faults(piece_info: Dictionary, event: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var kind := str(event.get("kind", ""))
	if not OBJECTIVES.has(kind):
		out.append("unknown objective '%s'" % kind)
		return out
	var spots: Dictionary = piece_info.get("spots", {})
	var size: Vector2 = piece_info.size
	match kind:
		"collect":
			if (event.get("items", []) as Array).size() < 2:
				out.append("collect without two things to find")
			for index: int in event.get("items", []):
				if not _inside(spots.items[index], size):
					out.append("a thing to find lies outside")
		"restore":
			if (event.get("switches", []) as Array).size() < 2:
				out.append("restore without two places")
			for index: int in event.get("switches", []):
				if not _inside(spots.switches[index], size):
					out.append("a switch lies outside")
		"clear":
			if (piece_info.get("posts", []) as Array).size() < 3:
				out.append("clear without guards")
		"puzzle":
			if not AreaPuzzle.KINDS.has(str(piece_info.get("id", ""))):
				out.append("puzzle without a riddle")
		_:
			if not spots.has("goal") or not _inside(spots.goal, size):
				out.append("%s without a place" % kind)
			if float(event.get("seconds", 0.0)) <= 0.0:
				out.append("%s without seconds" % kind)
	return out

static func _inside(spot: Vector3, size: Vector2) -> bool:
	return spot.x > 0.5 and spot.z > 0.5 and spot.x < size.x - 0.5 and spot.z < size.y - 0.5

# ---------------------------------------------------------------- the shape of a transition

## The rooms of a transition between a doorway at `from` (on the wall line of the piece
## behind it, which it leaves heading `s1`) and the piece ahead: one leg straight on, or
## two with a bend towards `s2`. A stairwell is three: a flat stretch, the stairs, a flat
## stretch. Returns {legs: [{name, rect, along}], rooms beside them ({name, rect, side,
## leg}), shaft, end (where its last doorway is), end_side, room_in, room_out, parts}.
static func shape_of(kind: String, t_info: Dictionary, from: Vector2, height: float, s1: int, s2: int, l1: float, l2: float, rise: float) -> Dictionary:
	var wide := float(t_info.width)
	var legs: Array = []
	var shaft := {}
	var end := Vector2.ZERO
	var end_side := s1
	var h1 := heading(s1)
	if rise != 0.0:
		# Flat, the stairs, flat: all in one line.
		var run := float(t_info.get("shaft", 18.0))
		var a := maxf(6.0, l1 * 0.5)
		var b := maxf(6.0, l2 * 0.5)
		legs.append({"name": "unten" if rise > 0.0 else "oben", "rect": _leg(from, s1, a, wide), "side": s1, "y": height, "length": a, "start": from})
		shaft = {"rect": _leg(from + h1 * a, s1, run, float(t_info.get("shaft_wide", wide))), "side": s1, "from": from + h1 * a, "run": run, "low": height if rise > 0.0 else height + rise, "high": height + rise if rise > 0.0 else height, "rise": rise}
		legs.append({"name": "oben" if rise > 0.0 else "unten", "rect": _leg(from + h1 * (a + run), s1, b, wide), "side": s1, "y": height + rise, "length": b, "start": from + h1 * (a + run)})
		end = from + h1 * (a + run + b)
	elif s2 < 0 and t_info.has("chamber"):
		# A lock: a stretch of corridor, the chamber between its two doors, a stretch.
		var room_long := float(t_info.chamber)
		var a := maxf(5.0, snappedf((l1 - room_long) * 0.5, 0.5))
		legs.append({"name": "gang1", "rect": _leg(from, s1, a, wide), "side": s1, "y": height, "length": a, "start": from})
		legs.append({"name": "kammer", "rect": _leg(from + h1 * a, s1, room_long, wide), "side": s1, "y": height, "length": room_long, "start": from + h1 * a})
		legs.append({"name": "gang2", "rect": _leg(from + h1 * (a + room_long), s1, a, wide), "side": s1, "y": height, "length": a, "start": from + h1 * (a + room_long)})
		end = from + h1 * (a * 2.0 + room_long)
	elif s2 < 0:
		legs.append({"name": "gang1", "rect": _leg(from, s1, l1, wide), "side": s1, "y": height, "length": l1, "start": from})
		end = from + h1 * l1
	else:
		var h2 := heading(s2)
		var corner := from + h1 * (l1 - wide * 0.5)
		var second := corner + h2 * (wide * 0.5)
		legs.append({"name": "gang1", "rect": _leg(from, s1, l1, wide), "side": s1, "y": height, "length": l1, "corner": corner, "turn": s2, "start": from})
		legs.append({"name": "gang2", "rect": _leg(second, s2, l2, wide), "side": s2, "y": height, "length": l2, "start": second})
		end = second + h2 * l2
		end_side = s2
	# The rooms beside the legs (laboratories, offices): not near either end of a leg nor
	# near a bend, where the next leg's rooms would be.
	var beside: Array = []
	var deep := float(t_info.get("beside", 0.0))
	if deep > 0.0 and rise == 0.0:
		for index in range(legs.size()):
			var leg: Dictionary = legs[index]
			var lead := 3.0 + (deep + 1.0 if index > 0 else 0.0)
			var tail := 3.0 + (wide + deep + 1.0 if leg.has("corner") else 0.0)
			var usable := float(leg.length) - lead - tail
			var cells := int(floor(usable / float(t_info.get("beside_long", 8.0))))
			if cells < 1:
				continue
			var long := usable / cells
			for cell in range(cells):
				for flank in [-1, 1]:
					var rect := _beside_rect(leg, leg.start, lead + cell * long, long, wide, deep, flank)
					beside.append({"name": "%s_%s%d" % [str(leg.name), "l" if flank < 0 else "r", cell], "rect": rect, "leg": str(leg.name), "flank": flank, "side": _flank_side(int(leg.side), flank)})
	var parts: Array = []
	for leg: Dictionary in legs:
		parts.append(leg.rect)
	if not shaft.is_empty():
		parts.append(shaft.rect)
	for room: Dictionary in beside:
		parts.append(room.rect)
	return {
		"kind": kind, "legs": legs, "beside": beside, "shaft": shaft, "end": end, "end_side": end_side, "width": wide,
		"room_in": str(legs[0].name), "room_out": str(legs[legs.size() - 1].name), "parts": parts, "from": from, "y": height, "rise": rise
	}

## A straight piece of corridor that starts on a wall line at `from` and runs `long`
## metres the way `side` looks, `wide` across.
static func _leg(from: Vector2, side: int, long: float, wide: float) -> Rect2:
	match side:
		HiveCore.NORTH:
			return Rect2(from.x - wide * 0.5, from.y - long, wide, long)
		HiveCore.SOUTH:
			return Rect2(from.x - wide * 0.5, from.y, wide, long)
		HiveCore.EAST:
			return Rect2(from.x, from.y - wide * 0.5, long, wide)
	return Rect2(from.x - long, from.y - wide * 0.5, long, wide)

## The side of a leg on its left (-1) or right (+1), looking the way it runs.
static func _flank_side(side: int, flank: int) -> int:
	return (side + (1 if flank > 0 else 3)) % 4

static func _beside_rect(leg: Dictionary, start: Vector2, offset: float, long: float, wide: float, deep: float, flank: int) -> Rect2:
	var side := int(leg.side)
	var dir := heading(side)
	var across := heading(_flank_side(side, flank))
	var a := start + dir * offset + across * (wide * 0.5)
	var b := start + dir * (offset + long) + across * (wide * 0.5 + deep)
	return Rect2(minf(a.x, b.x), minf(a.y, b.y), absf(b.x - a.x), absf(b.y - a.y))

# ---------------------------------------------------------------- what a night is

## Every height the pieces of a night have floors at, and for each the pieces on it.
static func heights_of(night: Dictionary) -> Dictionary:
	var out := {}
	for piece: Dictionary in night.get("pieces", []):
		for h in piece.heights:
			var key := snappedf(float(h), 0.01)
			if not out.has(key):
				out[key] = []
			(out[key] as Array).append(piece)
	return out

## True for a height of the lattice the pieces are joined on (their floors at BASE and
## LIFT steps from it): a floor there is shared by all pieces; the storeys between are a
## piece's own.
static func shared_height(h: float) -> bool:
	var steps := (BASE - h) / LIFT
	return absf(steps - roundf(steps)) < 0.01

## What a night says about itself, in one line (for the checks and the bot).
static func describe(night: Dictionary) -> String:
	if bool(night.get("classic", false)):
		return "classic"
	var parts: Array[String] = []
	for index in range((night.get("chains", []) as Array).size()):
		var chain: Dictionary = night.chains[index]
		var names: Array[String] = []
		for piece: Dictionary in night.pieces:
			if int(piece.get("chain", 0)) == index:
				names.append("%s@%d" % [str(piece.def), int(round(float((piece.origin as Vector3).y)))] if str(piece.kind) != "transition" else "(%s)" % str(piece.def))
		parts.append("%s[%s > %s: %s]" % [str(chain.seam), str(chain.from) if str(chain.from) != "" else "crash", str(chain.to), " ".join(PackedStringArray(names))])
	return "seed=%d %s%s %s" % [int(night.seed), "crash" if bool(night.get("crash", false)) else ("hub" if bool(night.get("hub", false)) else "train"), "+skip" if bool(night.get("skip", false)) else "", " ".join(PackedStringArray(parts))]

## The problems of a night, as words (an empty list: it is a good one). Checks the plan
## only, not a map: pieces that lie on each other, a part too far west, heights out of
## range, a way that is not joined from the arrival to the end.
static func faults(night: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if bool(night.get("classic", false)):
		return out
	var pieces: Array = night.pieces
	if pieces.is_empty():
		out.append("no pieces")
		return out
	var by_id := {}
	for piece: Dictionary in pieces:
		by_id[piece.id] = piece
	var joined := {}
	for link: Dictionary in night.links:
		joined["%s|%s" % [link.a, link.b]] = true
		joined["%s|%s" % [link.b, link.a]] = true
		if not by_id.has(link.a) or not by_id.has(link.b):
			out.append("link to a piece that is not there: %s" % str(link.name))
	for i in range(pieces.size()):
		var first: Dictionary = pieces[i]
		# (A chain walked into lies beside the facility: west of it, never on it.)
		var beside := walked_chains(night).has(int(first.get("chain", 0)))
		for part: Rect2 in first.parts:
			if part.position.x < WEST and not beside:
				out.append("%s lies too far west" % str(first.id))
			if beside and str(first.kind) != "door" and _clashes(part, OLD_MAP, APART - 0.01):
				out.append("%s lies on the old map" % str(first.id))
		for h in first.heights:
			if float(h) < LOWEST - 0.01 or float(h) > TOP + 0.01:
				out.append("%s has a floor at %.1f" % [str(first.id), float(h)])
		for j in range(i + 1, pieces.size()):
			var second: Dictionary = pieces[j]
			var gap := 0.0 if joined.has("%s|%s" % [first.id, second.id]) else APART - 0.01
			for part: Rect2 in first.parts:
				if _clashes(part, second.parts, gap):
					out.append("%s and %s lie on each other" % [str(first.id), str(second.id)])
					break
	# One way from the first piece of each chain to its last: every piece once, in order.
	var most := 0
	for piece: Dictionary in pieces:
		most = maxi(most, int(piece.get("chain", 0)))
	var chains: Array = night.get("chains", [])
	for chain in range(most + 1):
		var members: Array = pieces.filter(func(piece: Dictionary) -> bool: return int(piece.get("chain", 0)) == chain)
		if members.is_empty():
			continue
		var head: Dictionary = members[0]
		var tail: Dictionary = members[members.size() - 1]
		if not str(head.kind) in ["arrival", "lift", "door"]:
			out.append("chain %d does not begin with an arrival or a lift" % chain)
		if str(tail.def) != END and str(tail.kind) != "lift":
			out.append("chain %d does not end in the lock or a lift" % chain)
		# A seam's chain: its twins' doors are where the real lifts' doors are, and it has
		# an area at least.
		if chain < chains.size():
			var spec: Dictionary = chains[chain]
			if DOORS.has(str(spec.out)):
				if str(head.def) != WALK_DEF or int(head.out.side) != int(DOORS[spec.out].toward):
					out.append("chain %d does not begin in the passage behind %s" % [chain, str(spec.out)])
			elif str(spec.out) != "" and (str(head.def) != LIFT_DEF or int(head.out.side) != int(LIFTS[spec.out].door)):
				out.append("chain %d does not begin in the twin of lift %s" % [chain, str(spec.out)])
			if str(spec.out) == "" and not str(head.def) in ["absturz", HUB]:
				out.append("chain %d of the crash does not begin in the tunnel" % chain)
			if str(spec.in) != "decon" and (str(tail.def) != LIFT_DEF or int(tail["in"].side) != int(LIFTS[spec.in].door)):
				out.append("chain %d does not end in the twin of lift %s" % [chain, str(spec.in)])
			if str(spec.in) == "decon" and str(tail.def) != END:
				out.append("chain %d does not end in the twin of the lock" % chain)
			if members.filter(func(piece: Dictionary) -> bool: return str(piece.kind) == "area").is_empty():
				out.append("chain %d has no area" % chain)
		for k in range(members.size() - 1):
			if not joined.has("%s|%s" % [members[k].id, members[k + 1].id]):
				out.append("%s and %s are not joined" % [str(members[k].id), str(members[k + 1].id)])
	# Every area has something to be done there, and it can be done.
	for piece: Dictionary in pieces:
		if str(piece.kind) == "area":
			for fault in event_faults(info(str(piece.def)), piece.get("event", {})):
				out.append("%s (%s): %s" % [str(piece.id), str(piece.def), fault])
	var seen := {}
	for def: String in night.get("areas", []):
		if seen.has(def):
			out.append("%s twice" % def)
		seen[def] = true
	return out
