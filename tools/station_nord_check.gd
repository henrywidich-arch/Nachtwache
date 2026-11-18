extends SceneTree
## (v0.95) The freight station (HiveStationNord): builds the second mission's map with it,
## walks every way the story at the station needs (stairs -> platform, the signal box, Nadja's
## door and her lock, the operators' way out of the depot, every fuse box, every canister and
## the tank, the car), checks that its caches, its console and its ways in are there, and how
## often the seeds give it. Headless:
##   Godot --headless --path . -s res://tools/station_nord_check.gd [-- --look=nord|werk]
## (The works station, HiveStationWerk, with --look=werk.)

func _initialize() -> void:
	create_timer(600.0).timeout.connect(func() -> void:
		print("STATION_NORD_WATCHDOG")
		quit(1))
	_run.call_deferred()

func _run() -> void:
	var faults: Array[String] = []
	var look := "nord"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--look="):
			look = arg.trim_prefix("--look=")
	var nord := 0
	for s in range(1, 401):
		if str(HiveLayout.old_route(HiveLayout.plan(s)).get("bahnhof", "")) == look:
			nord += 1
	print("STATION_NORD seeds with the %s station: %d / 400" % [look, nord])
	if nord < 80 or nord > 200:
		faults.append("share of nights with the freight station off: %d / 400" % nord)
	if str(HiveLayout.old_route(HiveLayout.classic()).get("bahnhof", "")) != "u1":
		faults.append("the classic night has not the old station")
	var map := HiveMap.new()
	map.night = HiveLayout.old_visit("bahnhof", look)
	root.add_child(map)
	while not map.build_times.has("all"):
		await process_frame
	if map.station_look() != look or map.station_kit() == null:
		faults.append("map does not know its station")
	var kit: Dictionary = map.station_kit().get_script_constant_map()
	for id in map.areas:
		map.unlock(str(id), true)
	map.set_door("nadja", true, true)
	map.set_door("car_a", true, true)
	for id in ["platform", "concourse" if look == "nord" else "gang_c", "booth", "airlock", "workshop", "depot", "track_a", "car_a"]:
		if not map.room_of.has(id):
			faults.append("room missing: " + id)
	var points: Dictionary = map.station_kit().call("points")
	for key in points:
		if (map.points.get(key, Vector3.INF) as Vector3).distance_to(points[key]) > 0.01:
			faults.append("point %s not the freight station's" % key)
	var u := HiveMap.UNDER
	var lobby: Vector3 = map.points.lobby
	var targets := {
		"platform": map.points.platform, "booth": map.points.booth, "nadja_door": map.points.nadja_door, "radio": map.points.radio,
		"supply_station": map.points.supply_station, "ops_stand": map.points.ops_stand, "car_a": map.points.car_a,
		"tank": Vector3(float(kit.TANK[0]), u, float(kit.TANK[1]))
	}
	for index in range(kit.FUSES.size()):
		var spec: Array = kit.FUSES[index]
		targets["fuse_%d" % index] = Vector3(float(spec[0]), u, float(spec[1]) + float(spec[2]) * 0.8)
	for index in range(kit.FUEL.size()):
		var spec: Array = kit.FUEL[index]
		targets["fuel_%d" % index] = Vector3(float(spec[0]), u, float(spec[1]))
	for key in targets:
		var to: Vector3 = targets[key]
		var route := map.path_between(lobby, to)
		var ends := route.size() > 0 and Vector2(route[route.size() - 1].x - to.x, route[route.size() - 1].z - to.z).length() < 1.6
		print("STATION_NORD way lobby -> %s %s: %d points, room %s" % [key, str(to), route.size(), str(map.room_at(to + Vector3(0, 0.3, 0)).get("id", "-"))])
		if not ends:
			faults.append("no way from the stairs to " + key)
	for pair in [["ops_from", "ops_stand"], ["nadja_door", "nadja_inside"], ["nadja_inside", "nadja_far"]]:
		var a: Vector3 = map.points[pair[0]]
		var b: Vector3 = map.points[pair[1]]
		var route := map.path_between(a, b)
		var ends := route.size() > 0 and Vector2(route[route.size() - 1].x - b.x, route[route.size() - 1].z - b.z).length() < 1.6
		print("STATION_NORD way %s -> %s: %d points" % [pair[0], pair[1], route.size()])
		if not ends:
			faults.append("no way %s -> %s" % [pair[0], pair[1]])
	var cached: Array[String] = []
	for site: Dictionary in map.caches:
		if str(site.id) in ["depot", "depot_kiste", "werkstatt"]:
			cached.append(str(site.id) + "@" + str(site.room))
	print("STATION_NORD caches: " + ", ".join(PackedStringArray(cached)))
	if cached.size() != 3:
		faults.append("the station's caches: " + str(cached))
	if not map.interaction_devices.has("booth"):
		faults.append("no console in the signal box")
	if map.door_of.get("steel", {}).is_empty() or map.door_of.get("nadja", {}).is_empty() or map.door_of.get("car_a", {}).is_empty():
		faults.append("a door of the story is missing")
	for fault in map.doorway_faults([]):
		var text := str(fault)
		for room in ["concourse", "platform", "booth", "depot", "workshop", "airlock"]:
			if text.contains(room):
				faults.append("doorway: " + text)
				break
	print("STATION_NORD build ms: %s" % str(map.build_times.get("_lay_station", -1)))
	for fault in faults:
		print("STATION_NORD FAULT " + fault)
	print("STATION_NORD_CHECK %s faults=%d" % ["OK" if faults.is_empty() else "FAILED", faults.size()])
	quit(0 if faults.is_empty() else 1)
