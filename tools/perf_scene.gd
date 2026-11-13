extends SceneTree
## What a map puts on the graphics card: the lights with shadows (kind, range, where), the
## meshes with the most triangles (and how many copies), shadow casting of big meshes and
## the particle systems. Headless is enough:
##   Godot --headless --path . -s res://tools/perf_scene.gd -- [--map=farm|hive|tokyo|jungle|boss]

var game: Node3D
var map_id := "farm"

func _initialize() -> void:
	create_timer(600.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in range(n):
		await process_frame

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map="):
			map_id = arg.trim_prefix("--map=")
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored = false
	if map_id == "farm":
		game.profile.mission = 1
		game.start_run()
	elif map_id == "hive":
		game.profile.mission = 2
		game.start_run()
	else:
		game.profile.mission = 2
		game.start_run(true)
		await _frames(20)
		game.sandbox.visit({"tokyo": Sandbox.TOKYO_VISIT, "jungle": Sandbox.JUNGLE_VISIT, "boss": Sandbox.BOSS_VISIT}[map_id])
	await _frames(60)
	var lights := {}
	for node in root.find_children("*", "Light3D", true, false):
		var lamp := node as Light3D
		if not lamp.shadow_enabled or not lamp.is_visible_in_tree():
			continue
		var reach := 0.0
		if lamp is OmniLight3D:
			reach = (lamp as OmniLight3D).omni_range
		elif lamp is SpotLight3D:
			reach = (lamp as SpotLight3D).spot_range
		print("SCENE shadow light %s %s range %.0f energy %.1f at %s path %s" % [lamp.get_class(), lamp.name, reach, lamp.light_energy, lamp.global_position.snapped(Vector3.ONE * 0.1), str(lamp.get_path()).substr(0, 90)])
	var meshes := {}
	var total := 0
	var shadow_total := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var item := node as MeshInstance3D
		if item.mesh == null or not item.is_visible_in_tree():
			continue
		var tris := 0
		for s in range(item.mesh.get_surface_count()):
			var arrays := item.mesh.surface_get_arrays(s) if item.mesh is ArrayMesh else []
			if arrays.is_empty():
				continue
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			tris += (index as PackedInt32Array).size() / 3 if index != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		total += tris
		if item.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadow_total += tris
		var key := item.mesh.resource_path if item.mesh.resource_path != "" else ("%s/%s" % [item.get_parent().name, item.name])
		var entry: Array = meshes.get(key, [0, 0, 0.0, item.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF])
		entry[0] += 1
		entry[1] += tris
		entry[2] = item.visibility_range_end
		meshes[key] = entry
	var keys := meshes.keys()
	keys.sort_custom(func(a, b) -> bool: return int(meshes[a][1]) > int(meshes[b][1]))
	print("SCENE %s: %d k triangles in visible meshes, %d k of them cast shadows" % [map_id, total / 1000, shadow_total / 1000])
	for key in keys.slice(0, 30):
		var e: Array = meshes[key]
		print("SCENE mesh %-70s x%d %d k tris, shadow %s, range %.0f" % [str(key).substr(0, 70), e[0], int(e[1]) / 1000, str(e[3]), float(e[2])])
	var multis := 0
	var mm_groups := {}
	for node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := (node as MultiMeshInstance3D).multimesh
		if mm != null and mm.mesh != null and (node as Node3D).is_visible_in_tree():
			var tris := 0
			for s in range(mm.mesh.get_surface_count()):
				var arrays := mm.mesh.surface_get_arrays(s)
				var index: Variant = arrays[Mesh.ARRAY_INDEX]
				tris += (index as PackedInt32Array).size() / 3 if index != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			multis += tris * mm.visible_instance_count if mm.visible_instance_count >= 0 else tris * mm.instance_count
			var mk := "%s | shadow %s | range %.0f-%.0f" % [mm.mesh.resource_path if mm.mesh.resource_path != "" else str(node.get_parent().name) + "/" + str(node.name).left(18), str((node as GeometryInstance3D).cast_shadow != 0), (node as GeometryInstance3D).visibility_range_begin, (node as GeometryInstance3D).visibility_range_end]
			var me: Array = mm_groups.get(mk, [0, 0, 0])
			me[0] += 1
			me[1] += mm.instance_count
			me[2] += tris * mm.instance_count
			mm_groups[mk] = me
			if false:
				print("SCENE multimesh %s: %d x %d tris, shadow %s, range %.0f" % [str(node.get_path()).substr(0, 80), mm.instance_count, tris, str((node as GeometryInstance3D).cast_shadow != 0), (node as GeometryInstance3D).visibility_range_end])
	print("SCENE multimesh triangles %d k" % (multis / 1000))
	var mkeys := mm_groups.keys()
	mkeys.sort_custom(func(a, b) -> bool: return int(mm_groups[a][2]) > int(mm_groups[b][2]))
	for mk in mkeys.slice(0, 20):
		print("SCENE mm %s: %d nodes, %d instances, %d k tris" % [mk, mm_groups[mk][0], mm_groups[mk][1], int(mm_groups[mk][2]) / 1000])
	var particles := 0
	for node in root.find_children("*", "GPUParticles3D", true, false):
		if (node as GPUParticles3D).emitting:
			particles += (node as GPUParticles3D).amount
	print("SCENE emitting GPU particles %d" % particles)
	print("SCENE_DONE")
	quit(0)
