extends CruVisual
## The two Meshy clips share one skin. The controller supplies world movement.
const AVATAR := preload("res://assets/models/bastion.scn")
var skull := -1
var left := -1
var right := -1
var impulse := 0.0
var recoil := 0.0
var pace := 0.0
var pane: MeshInstance3D
var fracture: MeshInstance3D

func _ready() -> void:
	holder = AVATAR.instantiate()
	add_child(holder)
	holder.rotation.y = PI
	holder.scale = Vector3.ONE * 2.15
	skeleton = holder.find_children("*","Skeleton3D")[0]
	mesh_instance = holder.find_children("*","MeshInstance3D")[0]
	player = holder.get_node("AnimationPlayer")
	skull = skeleton.find_bone("mixamorig_Head")
	left = skeleton.find_bone("mixamorig_LeftHand")
	right = skeleton.find_bone("mixamorig_RightHand")
	eyes = Node3D.new()
	add_child(eyes)
	shield = Node3D.new()
	add_child(shield)
	_build_plate()
	player.play("march")
	player.seek(0.5,true)
	player.speed_scale = 0.0
	_pose()

func _build_plate() -> void:
	var batch := MeshBatch.new()
	var steel := StandardMaterial3D.new()
	steel.vertex_color_use_as_albedo = true
	steel.vertex_color_is_srgb = true
	steel.metallic = 0.42
	steel.roughness = 0.85
	steel.uv1_triplanar = true
	steel.uv1_scale = Vector3.ONE * 1.3
	steel.normal_enabled = true
	steel.normal_texture = preload("res://assets/surfaces/farm/metal_normal.jpg")
	steel.normal_scale = 0.52
	steel.roughness_texture = preload("res://assets/surfaces/farm/metal_roughness.jpg")
	var dark := Color("242729")
	var trim := Color("54595a")
	var shell_color := Color("363c40")
	var amber := Color("e39126")
	var pale := Color("ded7ba")
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("203236")
	glass.roughness = 0.15
	glass.metallic = 0.72
	# Recessed sight between the main plate and the sloped hood.
	batch.box(steel,Vector3(0,0.72,0),Vector3(1.02,1.35,0.085),dark)
	batch.box(steel,Vector3(0,1.82,0),Vector3(1.02,0.33,0.085),shell_color)
	pane = MeshInstance3D.new()
	var lens := BoxMesh.new()
	lens.size = Vector3(0.72,0.265,0.041)
	lens.material = glass
	pane.mesh = lens
	pane.position = Vector3(0,1.525,0)
	shield.add_child(pane)
	batch.box(steel,Vector3(0,2.035,0.29),Vector3(1.06,0.085,0.67),shell_color,Basis(Vector3.RIGHT,-0.19))
	# Inner ribs and hood lining remain visible when the unit turns.
	for x in [-0.32,0.0,0.32]:
		batch.box(steel,Vector3(x,1.985,0.3),Vector3(0.047,0.052,0.6),dark,Basis(Vector3.RIGHT,-0.19))
		batch.box(steel,Vector3(x,0.71,0.054),Vector3(0.052,1.29,0.048),trim)
	for y in [1.395,1.665,1.98]:
		batch.box(steel,Vector3(0,y,-0.05),Vector3(1.03,0.045,0.06),trim)
	for i in 3:
		batch.box(steel,Vector3(0,0.265+0.41*i,-0.049),Vector3(0.89,0.396,0.035),shell_color)
	for side in [-1.0,1.0]:
		var x := float(side)
		var wing := Basis(Vector3.UP,-x*0.98)
		batch.box(steel,Vector3(x*0.433,1.52,0),Vector3(0.174,0.27,0.09),dark)
		batch.box(steel,Vector3(x*0.56,1,0.091),Vector3(0.23,1.82,0.06),shell_color,wing)
		batch.box(steel,Vector3(x*0.482,1,-0.04),Vector3(0.056,1.91,0.06),trim)
		batch.box(steel,Vector3(x*0.49,2.042,0.29),Vector3(0.06,0.11,0.66),trim,Basis(Vector3.RIGHT,-0.19))
		batch.box(steel,Vector3(x*0.38,1.14,0.147),Vector3(0.045,0.5,0.046),dark)
		for y in [0.91,1.37]:
			batch.box(steel,Vector3(x*0.38,y,0.09),Vector3(0.052,0.055,0.18),trim)
		for y in [0.18,0.51,0.84,1.2,1.51,1.82]:
			batch.cylinder(steel,Vector3(x*0.48,y,-0.07),0.016,0.016,0.012,pale,6,Basis(Vector3.RIGHT,-PI/2))
		for y in [0.23,0.35,0.47]:
			batch.box(steel,Vector3(x*0.312,y,-0.071),Vector3(0.2,0.056,0.01),amber,Basis(Vector3.BACK,x*0.45))
		for y in [1.78,1.87]:
			batch.box(steel,Vector3(x*0.43,y,-0.079),Vector3(0.16,0.053,0.02),amber)
		batch.box(steel,Vector3(x*0.56,0.33,0.05),Vector3(0.24,0.28,0.025),amber,wing)
	# Lower grip for the hands moving inward during the brace.
	for x in [-0.31,0.31]:
		batch.box(steel,Vector3(x,0.91,0.154),Vector3(0.055,0.055,0.26),trim)
	batch.box(steel,Vector3(0,0.91,0.28),Vector3(0.67,0.056,0.056),dark)
	batch.box(steel,Vector3(0,0.08,-0.04),Vector3(1.04,0.098,0.093),trim)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1907
	for i in 85:
		batch.box(steel,Vector3(rng.randf_range(-0.4,0.4),rng.randf_range(0.13,1.27),-0.067),Vector3(rng.randf_range(0.008,0.064),0.002,0.002),trim,Basis(Vector3.BACK,rng.randf_range(-1,1)))
	batch.commit(shield,"Bastion")
	for line in [["C.R.U.",1.09,0.0039],["B A S T I O N   /   0 7",0.76,0.00094]]:
		var label := Label3D.new()
		label.text = line[0]
		label.font_size = 64
		label.pixel_size = line[2]
		label.outline_size = 0
		label.shaded = true
		label.modulate = pale
		label.rotation.y = PI
		label.position = Vector3(0,line[1],-0.073)
		shield.add_child(label)

func show_visor(marks: PackedVector2Array) -> void:
	if is_instance_valid(fracture):
		fracture.queue_free()
	pane.visible = marks.size() < CruSoldier.VISOR_HITS
	if not pane.visible:
		return
	var lines := MeshBatch.new()
	var ice := StandardMaterial3D.new()
	ice.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ice.vertex_color_use_as_albedo = true
	ice.vertex_color_is_srgb = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 19007
	for hit in marks:
		var centre := CruSoldier.VISOR_CENTER + Vector3(hit.x,hit.y,-0.002)
		lines.ellipsoid(ice,centre,Vector3(0.014,0.011,0.003),Color("d9edf1"))
		for i in 8:
			var p := hit
			var angle := rng.randf_range(-0.3,0.3) + i*TAU/8
			for step in rng.randi_range(2,5):
				angle += rng.randf_range(-0.54,0.54)
				var q := p + Vector2.from_angle(angle)*rng.randf_range(0.015,0.046)
				q = q.clamp(-CruSoldier.VISOR_HALF,CruSoldier.VISOR_HALF)
				var mid := (p+q)*0.5
				lines.box(ice,CruSoldier.VISOR_CENTER+Vector3(mid.x,mid.y,-0.002),Vector3(p.distance_to(q),0.004/(1+step*0.42),0.001),Color("bbd5df"),Basis(Vector3.BACK,(q-p).angle()))
				if q.abs().x >= CruSoldier.VISOR_HALF.x or q.abs().y >= CruSoldier.VISOR_HALF.y:
					break
				p = q
	fracture = lines.commit(shield,"GlassCracks",false)[0]

func _joint(index: int) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(index).origin

func _pose() -> void:
	var hands := to_local((_joint(left)+_joint(right))*0.5)
	shield.position = Vector3(hands.x*0.45,clampf((hands.y-1.11)*0.45,-0.028,0.05),minf(-0.54,hands.z-0.17)-impulse)
	shield.rotation.x = recoil - impulse*0.22

func animate(delta: float, _speed: float) -> void:
	if dying:
		_lie_loose(delta)
		return
	var here := global_position
	if last_position != Vector3.INF and delta > 0.0:
		pace = lerpf(pace, minf(1.8,here.distance_to(last_position)/delta),minf(1.0,delta*9))
	last_position = here
	busy_left = maxf(0,busy_left-delta)
	recoil = move_toward(recoil,0,delta*0.35)
	impulse = move_toward(impulse,0,delta*0.9)
	if player.current_animation == "brace" and player.current_animation_position < 2.0:
		player.speed_scale = 1.65
	else:
		if player.current_animation != "march":
			player.play("march",0.26)
			pace = maxf(0.78,pace)
		player.speed_scale = clampf(pace*1.65,0.0,2.15) if pace > 0.04 else 0.0
	_pose()

func shield_motion(action: String) -> void:
	if dying:
		return
	if action == "brace":
		recoil = 0.067
		player.play("brace",0.14,1.0)
		player.speed_scale = 1.65
	else:
		impulse = 0.23

func head_position() -> Vector3:
	return _joint(skull)+Vector3.UP*0.105

func skull_position() -> Vector3:
	return head_position()

func muzzle_position() -> Vector3:
	return shield.to_global(Vector3.UP)

func hit(_from_side: float, strength: float = 1.0) -> void:
	recoil = maxf(recoil,minf(0.03,0.016*strength))

func stagger(_heavy: bool, _clip_name: String = "") -> float:
	shield_motion("brace")
	busy_left = 0.52
	return busy_left

func die(_clip_name: String) -> void:
	if dying:
		return
	dying = true
	state = "dead"
	player.pause()

func topple(fling: Vector3, headshot: bool = false, after_fall: bool = false) -> bool:
	if loose_body:
		return true
	rig = _analyse(skeleton)
	config = {"height": 1.91}
	# Keep the momentum of the upper body, but let the boots drag.
	var push := (fling * 0.52).limit_length(2.85)
	push.y = clampf(push.y, -0.6, 0.35)
	var lean := -1.0 if _joint(left).y < _joint(right).y else 1.0
	push += global_basis.x * lean * 0.26
	_drop_shield(push, lean)
	if not super.topple(push, headshot, after_fall):
		_collapse(lean)
		return true
	for limb in limbs:
		var piece: RigidBody3D = limb.body
		var bone_name := skeleton.get_bone_name(limb.bone)
		if bone_name.ends_with("Leg"):
			piece.linear_velocity *= 0.18 if bone_name.ends_with("UpLeg") else 0.06
		elif bone_name.ends_with("Hips"):
			piece.linear_velocity.y -= 0.95
		elif bone_name.ends_with("ForeArm"):
			piece.linear_velocity += global_basis * Vector3(-0.45 if bone_name.contains("Left") else 0.45,-1.2,0.2)
		elif bone_name.ends_with("Spine1"):
			piece.angular_velocity += global_basis.y * lean * 1.35
	return true

func _drop_shield(push: Vector3, lean: float) -> void:
	var plate := RigidBody3D.new()
	plate.top_level = true
	plate.collision_layer = 0
	plate.collision_mask = 1 | 16
	plate.mass = 16.0
	plate.continuous_cd = true
	plate.angular_damp = 0.52
	plate.physics_material_override = PhysicsMaterial.new()
	plate.physics_material_override.friction = 0.78
	for box in [[Vector3(1.09,1.96,0.14), Vector3.ZERO], [Vector3(1.06,0.12,0.65), Vector3(0,1.01,0.29)]]:
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box[0]
		collider.shape = shape
		collider.position = box[1]
		if collider.position.y > 0.0:
			collider.rotation.x = -0.19
		plate.add_child(collider)
	add_child(plate)
	plate.global_transform = shield.global_transform.translated_local(Vector3.UP * 1.02)
	shield.reparent(plate, true)
	plate.linear_velocity = global_basis * Vector3(-lean*0.52,-0.5,-1.28) + push * 0.18
	plate.angular_velocity = global_basis * Vector3(-1.85,lean*0.65,lean*0.48)
	# Rejoin the corpse for its final fade, even if it slid away.
	var settle := create_tween()
	settle.tween_interval(4.2)
	settle.tween_callback(func() -> void:
		shield.reparent(self, true)
		plate.queue_free()
	)

# The shared ragdoll budget may be exhausted during a large wave.
func _collapse(lean: float) -> void:
	var fall := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for leg in rig.legs:
		_bend(fall,leg.thigh.index,Vector3.RIGHT,0.75,0.34)
		_bend(fall,leg.shin.index,Vector3.RIGHT,-1.35,0.38)
	for arm in rig.arms:
		_bend(fall,arm.upper.index,Vector3.RIGHT,-0.68,0.43)
	_bend(fall,skull,Vector3.RIGHT,-0.48,0.25)
	_bend(fall,rig.spine[1].index,Vector3.UP,lean*0.38,0.46)
	fall.tween_property(holder,"position:y",-0.4,0.39)
	fall.tween_property(holder,"rotation:z",lean*1.52,0.62).set_delay(0.16)
	fall.tween_property(holder,"position:y",0.15,0.39).from(-0.4).set_delay(0.39)

func _bend(fall: Tween, index: int, axis: Vector3, angle: float, duration: float) -> void:
	var start := skeleton.get_bone_pose_rotation(index)
	var end := start * Quaternion(axis,angle)
	fall.tween_method(func(t: float) -> void: skeleton.set_bone_pose_rotation(index,start.slerp(end,t)),0.0,1.0,duration)
