extends SceneTree
## (v0.94) The forks of the old route past the canteen and before the administration
## (HiveLayout.old_route entry, exit, power, labs) and the lifts of the seams: builds the
## second mission's map for every value of each fork, walks the ways it opens and checks
## that each one is open, that a wedged gate or a caved-in corridor really sends the squad
## round, that the switch of the lock's power is where the night says; and how often seeds
## give each fork and each lift. Headless:
##   Godot --headless --path . -s res://tools/old_forks_check.gd

func _initialize() -> void:
	create_timer(1500.0).timeout.connect(func() -> void:
		print("OLD_FORKS_WATCHDOG")
		quit(1))
	_run.call_deferred()

func _length(route: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, route.size()):
		total += route[i - 1].distance_to(route[i])
	return total

func _run() -> void:
	var faults: Array[String] = []
	# --- what the seeds give
	var counts := {}
	var lifts := {}
	var all_classic := 0
	for s in range(1, 601):
		var night := HiveLayout.plan(s)
		var plan := HiveLayout.old_route(night)
		for key in ["entry", "exit", "power", "labs"]:
			var tag := "%s=%s" % [key, plan[key]]
			counts[tag] = int(counts.get(tag, 0)) + 1
		if plan.entry == "gate" and plan.exit == "north" and plan.power == "generator" and plan.labs == "corridor":
			all_classic += 1
		for chain: Dictionary in night.get("chains", []):
			var tag := "%s:%s>%s" % [chain.seam, chain.out, chain["in"]]
			lifts[tag] = int(lifts.get(tag, 0)) + 1
		for fault in HiveLayout.faults(night):
			faults.append("seed %d: %s" % [s, fault])
		if HiveLayout.plan(s).key != night.key:
			faults.append("seed %d gives two keys" % s)
	print("seeds 1..600: ", counts)
	print("lifts: ", lifts)
	if all_classic > 0:
		faults.append("%d seeds give the old way past the canteen" % all_classic)
	for need in ["s1:terminal_a>admin_w", "s1:terminal_b>admin_o", "s2:admin_w>cafe_s", "s2:admin_o>cafe_s", "s3:cafe_w>", "s3:cafe_n>", ">med", ">atrium", "s4:generator>", "s4:pump>", "s1:terminal_w>"]:
		var found := false
		for tag: String in lifts:
			found = found or tag.contains(need)
		if not found:
			faults.append("no seed has " + need)
	# --- the maps
	var base := {"desk": "security", "block": "", "cafe": "ring", "control": "deck"}
	var cases := [
		{"entry": "gate", "exit": "north", "power": "generator", "labs": "corridor", "villa": "hall"},
		{"entry": "west", "exit": "west", "power": "pump", "labs": "west", "villa": "west", "lock": "west"},
		{"entry": "west", "exit": "east", "power": "west", "labs": "east", "villa": "east", "lock": "east"},
		{"entry": "gate", "exit": "east", "power": "pump", "labs": "west"},
		{"entry": "west", "exit": "north", "power": "west", "labs": "east"},
		{"entry": "gate", "exit": "west", "power": "generator", "labs": "corridor"}
	]
	var plain := {}
	for case: Dictionary in cases:
		var map := HiveMap.new()
		map.night = HiveLayout.classic()
		var route := base.duplicate()
		route.merge(case, true)
		map.old_route = route
		root.add_child(map)
		while not map.build_times.has("all"):
			await process_frame
		for id in map.areas:
			map.unlock(str(id), true)
		var name := ",".join(PackedStringArray([case.entry, case.exit, case.power, case.labs]))
		var p: Dictionary = map.points
		var into := _length(map.path_between(p.terminal, p.checkpoint))
		var to_atrium := _length(map.path_between(p.cafeteria, p.atrium))
		var to_maint := _length(map.path_between(p.cafeteria, p.generator))
		var power_at: Vector3 = p.get("power", p.generator)
		var to_power := _length(map.path_between(p.atrium, power_at))
		var through := _length(map.path_between(p.labs_south, p.cross))
		var across := _length(map.path_between(Vector3(0, HiveMap.UNDER, -534.0), Vector3(0, HiveMap.UNDER, -543.0)))
		var lock := str(case.get("lock", "middle"))
		var into_labs := map.path_between(p.atrium, p.labs_south)
		var by_middle := false
		for spot in into_labs:
			by_middle = by_middle or (absf(spot.x) < 3.0 and spot.z < -490.0 and spot.z > -500.0)
		print("  lock %s: atrium > labs %5.1f (through the middle lock: %s)" % [lock, _length(into_labs), by_middle])
		if into_labs.size() < 2 or (lock != "middle" and by_middle) or (lock == "middle" and not by_middle):
			faults.append("%s: the lock's way is not what it should be (%s)" % [name, lock])
		if lock != "middle" and not p.has("decon_side"):
			faults.append("%s: no point at the side lock" % name)
		var villa := str(case.get("villa", "hall"))
		var to_dining := _length(map.path_between(Vector3(0, 0, 16.0), p.dining))
		print("  villa %s: hall > dining %5.1f" % [villa, to_dining])
		if to_dining <= 0.0 or (villa != "hall" and to_dining < 25.0) or (villa == "hall" and to_dining > 15.0):
			faults.append("%s: the villa's way is not what it should be (%s, %.1f m)" % [name, villa, to_dining])
		print("%-28s into admin %5.1f  canteen>atrium %5.1f  canteen>plant %5.1f  atrium>power %5.1f  labs %5.1f  across %5.1f" % [name, into, to_atrium, to_maint, to_power, through, across])
		if name == "gate,north,generator,corridor":
			plain = {"into": into, "atrium": to_atrium, "maint": to_maint, "labs": through}
		for pair in [["into", into], ["canteen>atrium", to_atrium], ["canteen>plant", to_maint], ["atrium>power", to_power], ["labs", through]]:
			if float(pair[1]) <= 0.0:
				faults.append("%s: no way %s" % [name, pair[0]])
		# The gate the director opens is the one of this night.
		var gate: Dictionary = map.door_of.get("gate_admin", {})
		if gate.is_empty() or str(gate.kind) != "gate":
			faults.append(name + ": no gate_admin")
		elif case.entry == "west" and str(gate.a) != "terminal" and str(gate.get("b", "")) != "service_w_hatch":
			faults.append(name + ": gate_admin is not the hatch")
		if case.entry == "west" and not map.door_of.has("gate_admin_wedged"):
			faults.append(name + ": the big gate is not wedged")
		var north: Dictionary = map.door_of.get("gate_atrium", {})
		if north.is_empty() or str(north.kind) != "gate":
			faults.append(name + ": no gate_atrium")
		if case.exit != "north" and str(north.get("b", "")) == "north_link":
			faults.append(name + ": the north gate is the way on")
		var device: Node = map.interaction_devices.get("generator", null)
		if device == null:
			faults.append(name + ": nothing to switch the power on")
		elif case.power != "generator" and not str(device.name).begins_with("Console_"):
			faults.append(name + ": the power switch is the dead board")
		if case.power != "generator" and not p.has("power"):
			faults.append(name + ": no place of the power switch")
		for stage in ["admin", "atrium", "generator", "labs"]:
			var way: Dictionary = map.old_way(stage)
			if way.has("marker") and not p.has(str(way.marker)):
				faults.append("%s: the marker of %s (%s) is nowhere" % [name, stage, str(way.marker)])
		if not plain.is_empty():
			if case.entry == "west" and into < float(plain.into) + 60.0:
				faults.append("%s: the west passage is no way round (%.1f m)" % [name, into])
			if case.exit == "west" and to_atrium < float(plain.atrium) + 30.0:
				faults.append("%s: the store is no way round (%.1f m)" % [name, to_atrium])
			if case.exit == "east" and to_maint >= float(plain.maint) - 10.0:
				faults.append("%s: the kitchen is no shortcut to the generator (%.1f m)" % [name, to_maint])
			if case.labs != "corridor" and through <= float(plain.labs):
				faults.append("%s: the laboratories are no way round (%.1f m)" % [name, through])
		if case.labs != "corridor" and across < 25.0:
			faults.append("%s: the cave-in does not close the corridor (%.1f m)" % [name, across])
		map.queue_free()
		await process_frame
		await process_frame
	# The ways round are ways round, the shortcut a shortcut.
	print("plain: ", plain)
	if faults.is_empty():
		print("OLD_FORKS_OK")
		quit(0)
	else:
		for fault in faults:
			print("FAULT ", fault)
		quit(1)
