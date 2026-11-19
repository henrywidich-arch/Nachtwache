extends SceneTree
## (v0.94) Looks at the helicopter's landing ground on the lawn west or east of the villa:
## collision bodies standing on it or on the way to the house, and flat surfaces that lie
## at the same height over each other there (they flicker).
##   Godot --headless --path . -s res://tools/landing_probe.gd -- --landing=east

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var which := "east"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--landing="):
			which = arg.trim_prefix("--landing=")
	var map := HiveMap.new()
	map.night = HiveLayout.old_visit("landing", which)
	root.add_child(map)
	while not map.build_times.has("all"):
		await process_frame
	await physics_frame
	await physics_frame
	var pad: Vector3 = HiveMap.LANDING_PADS[which]
	print("pad %s at %s, landing spot %s" % [which, pad, map.points.get("landing", "?")])
	var zone := AABB(pad - Vector3(11, 0.05, 11), Vector3(22, 6, 22))
	# --- collision: every shape that reaches into the zone above the ground
	var bad := 0
	for node in _all(map):
		if node is CollisionShape3D and not (node as CollisionShape3D).disabled:
			var shape := node as CollisionShape3D
			var box := _shape_box(shape)
			if box.size == Vector3.ZERO or not box.intersects(zone):
				continue
			if box.end.y <= 0.06:
				continue
			bad += 1
			print("  solid %s  centre %s  size %s  (%s)" % [shape.get_parent().name, box.get_center().snapped(Vector3.ONE * 0.01), box.size.snapped(Vector3.ONE * 0.01), shape.get_path()])
	print("solids in zone: %d" % bad)
	# --- rays straight down on a grid over the pad and to the house: what is hit above ground
	var space := map.get_world_3d().direct_space_state
	var hits := {}
	for gx in range(-11, 12):
		for gz in range(-11, 12):
			var from := pad + Vector3(gx, 4.0, gz)
			var query := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -5, 0))
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				continue
			if (hit.position as Vector3).y > 0.08:
				var key := str(hit.collider.name) + "/" + str(hit.shape)
				hits[key] = hits.get(key, []) + [Vector2(from.x, from.z)]
	for key in hits:
		print("  ray blocked by %s at %d points, e.g. %s" % [key, hits[key].size(), hits[key][0]])
	# --- flat tops: visual surfaces whose top lies near the ground inside the pad's circle
	var tops := []
	for node in _all(map):
		if node is MeshInstance3D and node.is_visible_in_tree():
			var mesh := node as MeshInstance3D
			if mesh.mesh == null:
				continue
			for s in range(mesh.mesh.get_surface_count()):
				var arrays := mesh.mesh.surface_get_arrays(s)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var normals = arrays[Mesh.ARRAY_NORMAL]
				var index = arrays[Mesh.ARRAY_INDEX]
				if verts.is_empty() or index == null or normals == null:
					continue
				var xf := mesh.global_transform
				var levels := {}
				for i in range(0, index.size(), 3):
					var a := xf * verts[index[i]]
					var n: Vector3 = (xf.basis * (normals[index[i]] as Vector3)).normalized()
					if n.y < 0.95 or absf(a.y) > 0.2:
						continue
					var b := xf * verts[index[i + 1]]
					var c := xf * verts[index[i + 2]]
					var mid := (a + b + c) / 3.0
					if Vector2(mid.x - pad.x, mid.z - pad.z).length() > 9.0:
						continue
					var level := snappedf(a.y, 0.001)
					levels[level] = levels.get(level, 0) + 1
				for level in levels:
					tops.append([level, "%s#%d %s" % [mesh.name, s, str(mesh.get_active_material(s).resource_name if mesh.get_active_material(s) else "")], levels[level]])
	tops.sort_custom(func(x, y): return x[0] < y[0])
	for t in tops:
		print("  top y=%.3f  %s  (%d tris)" % [t[0], t[1], t[2]])
	_orphans(map)
	quit(0)

## Solid shapes in the park and the villa's ground floor that no visible surface fills:
## a grid of points inside each shape, each looked up in a hash of the visible triangles.
func _orphans(map: Node) -> void:
	var area := AABB(Vector3(-72, -0.5, -34), Vector3(144, 6.0, 130))
	var cell := 0.5
	var filled := {}
	for node in _all(map):
		if not (node is MeshInstance3D) or not node.is_visible_in_tree():
			continue
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or not area.intersects(mesh.global_transform * mesh.get_aabb()):
			continue
		var xf := mesh.global_transform
		var faces := mesh.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var a := xf * faces[i]
			var b := xf * faces[i + 1]
			var c := xf * faces[i + 2]
			if not area.has_point(a) and not area.has_point(b) and not area.has_point(c):
				continue
			# Mark the cells a triangle passes through (sampled).
			var long := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
			var steps := clampi(ceili(long / (cell * 0.5)), 1, 200)
			for u in range(steps + 1):
				for v in range(steps + 1 - u):
					var p := a + (b - a) * (float(u) / steps) + (c - a) * (float(v) / steps)
					filled[Vector3i((p / cell).floor())] = true
	var found := 0
	for node in _all(map):
		if not (node is CollisionShape3D) or (node as CollisionShape3D).disabled:
			continue
		var box := _shape_box(node)
		if box.size == Vector3.ZERO or not area.intersects(box) or box.size.x > 40 or box.size.z > 40:
			continue
		if box.end.y < 0.1 or box.position.y > 3.0:
			continue
		# Is there any visible surface in or right next to the box?
		var lo := Vector3i(((box.position - Vector3.ONE * 0.15) / cell).floor())
		var hi := Vector3i(((box.end + Vector3.ONE * 0.15) / cell).floor())
		var seen := false
		for x in range(lo.x, hi.x + 1):
			# (Above the ground's own cells: the lawn would count for everything.)
			for y in range(maxi(lo.y, 1), maxi(hi.y, 1) + 1):
				for z in range(lo.z, hi.z + 1):
					if filled.has(Vector3i(x, y, z)):
						seen = true
						break
				if seen: break
			if seen: break
		if not seen:
			found += 1
			var shape: CollisionShape3D = node
			for other in _all(map):
				if other is VisualInstance3D and other.is_visible_in_tree() and not (other is Light3D):
					var near: AABB = (other as VisualInstance3D).global_transform * (other as VisualInstance3D).get_aabb()
					if near.size.length() < 60.0 and near.grow(1.0).intersects(box):
						print("      near: %s %s aabb %s" % [other.get_class(), other.get_path(), near])
			print("  INVISIBLE solid centre %s size %s  %s  %s %s yaw %.1f" % [box.get_center().snapped(Vector3.ONE * 0.01), box.size.snapped(Vector3.ONE * 0.01), shape.get_path(), shape.shape.get_class(), shape.shape.get("size") if shape.shape is BoxShape3D else shape.shape.get("radius"), rad_to_deg(shape.global_basis.get_euler().y)])
	print("invisible solids: %d" % found)

func _all(node: Node) -> Array:
	var out := [node]
	for child in node.get_children():
		out.append_array(_all(child))
	return out

func _shape_box(shape: CollisionShape3D) -> AABB:
	var xf := shape.global_transform
	var s := shape.shape
	var local := AABB()
	if s is BoxShape3D:
		local = AABB(-(s as BoxShape3D).size * 0.5, (s as BoxShape3D).size)
	elif s is CylinderShape3D:
		var c := s as CylinderShape3D
		local = AABB(Vector3(-c.radius, -c.height * 0.5, -c.radius), Vector3(c.radius * 2, c.height, c.radius * 2))
	elif s is CapsuleShape3D:
		var c := s as CapsuleShape3D
		local = AABB(Vector3(-c.radius, -c.height * 0.5, -c.radius), Vector3(c.radius * 2, c.height, c.radius * 2))
	elif s is SphereShape3D:
		var r := (s as SphereShape3D).radius
		local = AABB(-Vector3.ONE * r, Vector3.ONE * r * 2)
	elif s is ConvexPolygonShape3D or s is ConcavePolygonShape3D:
		var pts: PackedVector3Array = s.points if s is ConvexPolygonShape3D else s.get_faces()
		if pts.is_empty():
			return AABB()
		local = AABB(pts[0], Vector3.ZERO)
		for p in pts:
			local = local.expand(p)
	else:
		return AABB()
	return xf * local
