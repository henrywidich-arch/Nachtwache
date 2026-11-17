extends SceneTree
## (v0.94) Which seeds use which freight lifts of the old map (HiveLayout.seam_spec):
## prints the first seeds for each lift, for building and walking such a night.
##   Godot --headless --path . -s res://tools/lift_seeds.gd

func _initialize() -> void:
	var first := {}
	for s in range(1, 400):
		var night := HiveLayout.plan(s)
		var used: Array = (night.get("lifts", []) as Array).duplicate()
		for chain: Dictionary in night.get("chains", []):
			if HiveLayout.DOORS.has(str(chain.out)):
				used.append(str(chain.out))
		for id in used:
			if not first.has(id):
				first[id] = []
			if (first[id] as Array).size() < 4:
				(first[id] as Array).append(s)
	for id in first:
		print("LIFT %s: %s" % [id, str(first[id])])
	quit(0)
