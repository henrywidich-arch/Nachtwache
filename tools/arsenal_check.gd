extends SceneTree
## Actual first-person poses without the cost of loading a mission.
## -Render -Resolution 640x360 ... -s res://tools/arsenal_check.gd
class Room extends Node3D:
	var boards := FarmBoards.new()
	var skills := Skills.new()

const B = Survivor.Ballistics
var faults := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		faults += 1
		print("FAIL ",label)

# Stationary aimed fire against a centred 50 x 120 cm rectangle, no recoil.
# Keep pellet hits separate so distance costs both accuracy and impact.
func sample(p: Survivor, metres: float) -> float:
	var id := p.current_weapon
	var data := p.gun()
	var pellets := int(data.get("pellets",1))
	var spread := p.current_spread(true)
	var extra := float(B.SCATTER.get(id,0))
	var beyond := maxf(0, metres - float(B.PROFILE[id].x))
	var hits := 0
	for i in 2000:
		var points: Array = Survivor.shot_pattern(pellets, spread) if pellets > 1 else [Vector2(randf_range(-spread, spread),randf_range(-spread, spread))]
		for offset: Vector2 in points:
			var impact := offset * metres
			if extra > 0 and beyond > 0:
				impact += B.scatter(extra, true) * beyond
			if absf(impact.x) <= 0.25 and absf(impact.y) <= 0.6:
				hits += 1
	return hits * B.at_distance(id, data, 0, metres) / 2000.0

func check_feed(view: Node3D, id: String) -> void:
	var belt := view.get_node("Magazine/Belt") as WeaponView.BeltMotion
	var tip := belt.get_node("Round0") as Node3D
	var middle := belt.get_node("Round6") as Node3D
	var lip := belt.get_node("Round12") as Node3D
	WeaponView.pose_belt(view, 18, 1.0)
	var anchors := [tip.transform, lip.transform]
	var start := middle.position
	for i in 12:
		WeaponView.pose_belt(view, 18, 1.0, 1.0, 1.0 / 60, Vector2(0.008, 0.004))
	check(start.distance_to(middle.position) > 0.004 and anchors == [tip.transform, lip.transform], id+" belt anchors")
	for i in 90:
		WeaponView.pose_belt(view, 18, 1.0, 1.0, 1.0 / 60)
	check(start.distance_to(middle.position) < 0.001, id+" belt settles")
	WeaponView.pose_belt(view, 17, 0.01, 1.0, 0.01)
	check(belt.speed.y < -0.05 and tip.position.distance_to(anchors[0].origin) > 0.005, id+" feed impulse")
	WeaponView.pose_belt(view, 0, 1.0, 0.9, 0.01, Vector2.ZERO, 3)
	check(tip.visible and belt.get_node("Round2").visible and not belt.get_node("Round3").visible and not middle.visible, id+" partial box")
	var single := WeaponView.reload_step(id, 0.77, 1)
	WeaponView.pose_belt(view, 0, 1.0, 0.77, 0.01, Vector2.ZERO, 1)
	var gun: Dictionary = WeaponView.GUNS[id]
	var contact: Vector3 = Transform3D(single.basis, single.hand) * (gun.mount + gun.support + Vector3(0, 0.021, -0.029)) - gun.mount
	check(tip.visible and contact.distance_to(tip.position + Vector3(0, 0, -0.179)) < 0.001, id+" last cartridge")
	WeaponView.pose_belt(view, 0, 1.0)
	check(not tip.visible and not belt.get_node("Tracer0").visible, id+" cancelled refill")

func profile(p: Survivor) -> void:
	var id := p.current_weapon
	var data := p.gun()
	if not B.PROFILE.has(id):
		check(data.has("grenade") or data.has("flame"),id)
		var base := 224.0 if data.has("grenade") else 9.0
		for level in 4:
			p.weapon_level = level
			check(is_equal_approx(p.damage_of(id), base * (1 + 0.15 * level)), id+" special gain")
		p.weapon_level = 0
		return
	var pellets := int(data.get("pellets",1))
	var curve: Vector4 = B.PROFILE[id]
	for level in 4:
		p.weapon_level = level
		var near := B.at_distance(id, data, level, 5)
		check(is_equal_approx(near,p.damage_of(id)),id + " display")
		check(is_equal_approx(near*pellets, float(data.damage)*pellets + curve.w*level),id+" gain")
		var last := near
		for m in range(6,91):
			var hit := B.at_distance(id,data,level,m)
			check(hit <= last + 0.0001 and hit > 0,id+" falloff")
			last = hit
		check(is_equal_approx(last, near*curve.z),id+" floor")
	p.weapon_level = 0
	var close := sample(p,5)
	var mid := sample(p,20)
	var far := sample(p,40)
	print("RANGE %s %.2f %.2f %.2f" % [id,close,mid,far])
	if B.SCATTER.has(id) or pellets > 1:
		check(close > mid and mid > far and far < close*0.4,id+" short range")
	if id in ["sniper","svd","fifty","m14"]:
		check(far >= close * 0.99,id+" precision")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var render := DisplayServer.get_name() != "headless"
	var folder := "res://tools/ui_review/arsenal"
	var camera := Camera3D.new()
	camera.near = 0.05
	camera.fov = Survivor.BASE_FOV
	root.add_child(camera)
	var room := Room.new()
	room.add_child(room.boards)
	var p := Survivor.new()
	p.game = room
	p.movement = preload("res://scripts/player_movement.gd").new(p)
	var sheet := Image.create_empty(1200, 7*135, false, Image.FORMAT_RGB8)
	if render:
		DirAccess.make_dir_recursive_absolute(folder)
		var sky := Environment.new()
		sky.background_mode = Environment.BG_COLOR
		sky.background_color = Color(0.35,0.44,0.52)
		sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		sky.ambient_light_energy = 0.72
		sky.ambient_light_color = Color.WHITE
		camera.environment = sky
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-40,25,0)
		root.add_child(sun)
	var row := 0
	seed(1984)
	for id: String in Survivor.WEAPONS:
		var data: Dictionary = Survivor.WEAPONS[id]
		var view: Dictionary = WeaponView.VIEWS[id]
		p.inventory[id] = {"ammo":0, "reserve":40, "level":0}
		p.current_weapon = id
		profile(p)
		p.weapon = WeaponView.build(id)
		camera.add_child(p.weapon)
		p.weapon.position = view.hip
		p.weapon.rotation = (view.hip_angles as Vector3) * PI / 180
		if id in ["adler", "mg"]:
			check_feed(p.weapon, id)
		p.reload_pose = 0
		p.drum_phase = ""
		p.start_reload()
		var span := p.reload_left
		if span <= 0.0:
			print("FAIL reload ",id)
			quit(1)
			return
		var col := 0
		for i in range(101):
			var progress := i / 100.0
			p.reload_left = span * (1.0 - progress)
			if data.has("drum"):
				p.drum_phase = ["open","load","close"][mini(2, int(progress * 3))]
				p.drum_clock = minf(1.0, progress*3 - mini(2,int(progress*3))) * p.drum_time(p.drum_phase)
			p._animate_weapon(span / 100, false, false, false)
			var rig := p.weapon.get_node_or_null("Support") as WeaponView.SupportHand
			if rig != null:
				if i == 7:
					check(not rig.fingers.is_empty() and rig.fingers[0].get_blend_shape_value(0) > 0.7, id+" release grip")
					check(not rig.forearm.transform.is_equal_approx(Transform3D.IDENTITY), id+" cuff articulation")
				if i == 100:
					check(rig.opening == 0.0 and rig.forearm.transform == Transform3D.IDENTITY, id+" grip reset")
			if id in ["adler", "mg"]:
				var hand := p.weapon.get_node("Support") as Node3D
				var spec: Dictionary = WeaponView.GUNS[id]
				var grip: Vector3 = hand.transform * (spec.mount + spec.support) - spec.mount
				if i >= 15 and i <= 61:
					var box := p.weapon.get_node("Magazine") as Node3D
					check(grip.distance_to(box.position + spec.magazine_foot + Vector3.UP * 0.008) < 0.001, id+" box contact")
					if i >= 51:
						var leader := box.get_node("Belt/Tracer0") as Node3D
						check(leader.visible and leader.position.y > 0.06 and leader.position.y < 0.09, id+" fresh leader")
				if i >= 71 and i <= 86:
					var held := p.weapon.get_node("Magazine/Belt/Round1") as Node3D
					var pinch: Vector3 = hand.transform * (spec.mount + spec.support + Vector3(0, 0.021, -0.029)) - spec.mount
					check(held.visible and pinch.distance_to(held.position + Vector3(0, 0, -0.179)) < 0.001, id+" link follows pinch")
					check(grip.x < -0.043, id+" palm outside receiver")
				if i == 86:
					var first := p.weapon.get_node("Magazine/Belt/Tracer0") as Node3D
					check(first.position.distance_to(Vector3(-0.0141, 0.1276, 0)) < 0.001, id+" inserted")
				if i == 100:
					check(hand.transform.is_equal_approx(Transform3D.IDENTITY), id+" hand home")
			if render and i in [13,26,41,60,83]:
				await RenderingServer.frame_post_draw
				var frame := root.get_texture().get_image()
				frame.resize(240,135,Image.INTERPOLATE_LANCZOS)
				frame.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(frame,Rect2i(0,0,240,135), Vector2i(col*240,row%7*135))
				col += 1
		if not data.has("drum") and not data.has("shells"):
			p.inventory[id].drill = 2
			p.start_reload()
			check(is_zero_approx(p.reload_progress()) and p.reload_left < span,id+" fast start")
			p.reload_left *= 0.5
			check(is_equal_approx(p.reload_progress(),0.5),id+" fast midpoint")
			p.reload_left = 0
		row += 1
		if render and (row % 7 == 0 or row == Survivor.WEAPONS.size()):
			sheet.save_png(folder.path_join("reload_%d.png" % row))
			sheet.fill(Color.BLACK)
		p.weapon.free()
	p.free()
	room.free()
	print("ARSENAL ",row," faults ",faults)
	quit(1 if faults else 0)
