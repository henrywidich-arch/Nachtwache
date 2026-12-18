extends Node3D
## Visual state is local to this hall. Gameplay replicates only failure level and blackout.
var hall: Node3D
var phase := -1
var outage := false
var clock := 0.0
var train: Node3D
var beacon: OmniLight3D
var lamps: Array = []
var district_lights: Array[OmniLight3D] = []
var warnings: Array[Label3D] = []
var silhouettes := Node3D.new()
var pa: AudioStreamPlayer3D
var arrival := -1.0
var cars: Array[Node3D] = []
var last_pa := ""
var call_left := 0.0
var rumble: AudioStreamPlayer3D

func build(owner_hall: Node3D) -> void:
	hall = owner_hall
	hall.add_child(self)
	position = hall.origin
	var m: HiveCore = hall.map
	m._chunk("NightShift",false)
	# Out of service warning lamps and the silhouettes behind the projection.
	add_child(silhouettes)
	var batch := MeshBatch.new()
	for x in [-12,-6,4,10]:
		var p := Vector3(x,16,67.1)
		batch.ellipsoid(m.mats.plain,p+Vector3.UP*1.72,Vector3(0.135,0.175,0.15),Color("0c131d"))
		batch.ellipsoid(m.mats.plain,p+Vector3.UP*1.16,Vector3(0.28,0.48,0.18),Color("0c131d"))
		for s in [-1,1]:
			batch.box(m.mats.plain,p+Vector3(0.115*s,0.42,0),Vector3(0.15,0.84,0.16),Color("0c131d"))
	batch.commit(silhouettes,"Observers",false)
	for p in [Vector3(-6,4.2,-21.89),Vector3(0,8.2,29.88),Vector3(-18,8.4,28.02)]:
		var label: Label3D = hall._tk_text("⚠  HELIX   /   FEHLER 07",p,0 if p.z<0 else PI,0.39,Color("ff682e"),1.7)
		warnings.append(label)
	for p in [Vector3(-6,0,-6),Vector3(5,0,9),Vector3(5,0,-21),Vector3(-18,0,4),Vector3(-29,0,29),Vector3(38,0,-8),Vector3(3,0,44),Vector3(-8,0,58)]:
		var lamp: OmniLight3D = hall._tk_light(p+Vector3.UP*2.7,Color("ff462c"),1.8,8.5)
		lamps.append(lamp)
		_steam(p)
		for k in 6:
			m._part("plate",p+Vector3(0.09*k,0.022,0),Vector3(0.045,0.025,0.57),Color("192127"))
			m._part("plain",p+Vector3(sin(k*17.0)*2,0.033,cos(k*9.0)*1.3),Vector3(0.14,0.01,0.21),Color("a19482"),Vector3(0,k*73,0))
	for x in [-7.25,7.25]:
		for z in [-9.0,12.0,26.0,49.0]:
			_banner(Vector3(x,3.8,z))
	for p in [Vector3(-4,1.42,13),Vector3(4,1.42,55),Vector3(-3,11.42,54)]:
		m._part("plate",p+Vector3(-1.75,0.0,0),Vector3(0.54,0.84,0.22),Color("192633"))
		m._part("softglow",p+Vector3(-1.75,0,-0.12),Vector3(0.41,0.61,0.03),Color("ff9f45"))
	beacon = hall._tk_light(Vector3(29,1.97,-3.8),Color("478bff"),1.1,7)
	_train(m)
	pa = _audio("station_pa",Vector3.ZERO,-6,32)
	rumble = _audio("express",Vector3(34,11,-20),-5,57)
	for child in m.get_children():
		if child is OmniLight3D and not lamps.has(child):
			if child.get_index()>=m.zone_child:
				district_lights.append(child)
	set_fault(0,false)

func _audio(id: String,p: Vector3,db: float,reach: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.position = p
	player.max_distance = reach
	player.unit_size = reach*0.34
	player.volume_db = db
	if AudioServer.get_bus_index("SFX")>=0:
		player.bus = "SFX"
	add_child(player)
	var path := "res://assets/tokyo/night/"+id+".ogg"
	if ResourceLoader.exists(path):
		player.stream = load(path)
	return player

func _steam(p: Vector3) -> void:
	var jet := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.35,1,0.1)
	pm.initial_velocity_min = 0.54
	pm.initial_velocity_max = 1.05
	pm.spread = 17
	pm.gravity = Vector3(0.15,0.02,0)
	pm.scale_min = 0.46
	pm.scale_max = 1.2
	var quad := QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void vertex(){ MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]); VERTEX.xy *= 0.3 + INSTANCE_CUSTOM.y * 1.7; COLOR.a = sin(INSTANCE_CUSTOM.y*3.14159); }
void fragment(){ vec2 p = UV - 0.5; ALBEDO = vec3(0.45,0.54,0.72); ALPHA = 0.092*COLOR.a*(1.0-smoothstep(0.05,0.49,length(p))); }"""
	quad.material = mat
	jet.draw_pass_1 = quad
	jet.process_material = pm
	jet.amount = 13
	jet.lifetime = 2.45
	jet.visibility_range_end = 29
	jet.visibility_aabb = AABB(Vector3(-2,-1,-2),Vector3(6,5,5))
	jet.position = p
	add_child(jet)

func _banner(p: Vector3) -> void:
	var mesh := PlaneMesh.new()
	mesh.orientation = PlaneMesh.FACE_Z
	mesh.size = Vector2(0.6,2.4)
	mesh.subdivide_depth = 10
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """shader_type spatial;
render_mode cull_disabled;
void vertex(){ VERTEX.z += UV.y*UV.y*(0.15*sin(TIME*3.1+MODEL_MATRIX[3].z+UV.y*5.0)+0.23); }
void fragment(){float line=step(abs(UV.x-0.5),0.435); ALBEDO=mix(vec3(0.87,0.68,0.35),vec3(0.39,0.012,0.02),line);float seal=length((UV-vec2(0.5,0.3))*vec2(1.,4.)); EMISSION=vec3(0.65,0.44,0.26)*(1.-smoothstep(0.23,0.25,seal));}"""
	mesh.material = mat
	var cloth := MeshInstance3D.new()
	cloth.mesh = mesh
	cloth.position = p
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cloth)
	hall.map._part("plate",p+Vector3(signf(p.x)*0.84,1.2,0),Vector3(2.4,0.06,0.06),Color("495054"))
	hall.map._part("plate",p+Vector3(signf(p.x)*0.37,-1.3,0),Vector3(0.07,5,0.07),Color("495054"))

func _train(m: HiveCore) -> void:
	train = Node3D.new()
	add_child(train)
	var b := MeshBatch.new()
	for z in [-10,0,10]:
		b.box(m.mats.lacquer,Vector3(0,1.8,z),Vector3(2.91,3.2,9.78),Color("ccd9df"))
		b.box(m.mats.neon,Vector3(0,1.1,z),Vector3(2.94,0.12,9.8),Color("38cafa"))
		for k in 7:
			b.box(m.mats.softglow,Vector3(0,2.18,z+k*1.34-4),Vector3(2.96,1.14,1.16),Color("ffd6a2"))
	for x in [-1,1]:
		b.box(m.mats.lampglass,Vector3(x,1.2,14.95),Vector3(0.33,0.19,0.1),Color.WHITE)
	b.commit(train,"S7",false)

func set_fault(value: int,blackout: bool) -> void:
	if value == phase and blackout == outage:
		return
	phase = value
	outage = blackout
	if is_instance_valid(hall.billboard) and hall.billboard.material_override is ShaderMaterial and hall.video_view!=null:
		hall.billboard.material_override.set_shader_parameter("energy",0.018 if blackout else (0.18 if phase==2 else 1.18))
	for entry in hall.ad_views:
		for wall in entry.walls:
			wall.material_override.set_shader_parameter("energy",0.018 if blackout else (0.22 if phase==2 else 1.05))
	for light in district_lights:
		light.visible = not blackout or light.position.y>=9.8
	for lamp in lamps:
		lamp.visible = phase>=2 or outage
	for sign in warnings:
		sign.visible = phase>0 or outage
		sign.text = "⚠   HELIX   /   NOTSTROM" if blackout else ("HELIX   /   PROJEKTION VERLOREN" if phase>=2 else "HELIX   /   SYNC  46 %")
	silhouettes.visible = phase == 1
	var mats: Dictionary = hall.map.mats
	for key in ["facade","facade_glitch","wire","facade_plain","neon","neon_buzz","shopglow","softglow","lampglass","adscreen"]:
		mats[key].set_shader_parameter("fault",3.0 if outage else float(phase))

func tick(delta: float,eye: Vector3,inside: bool) -> void:
	visible = inside
	if not inside:
		for loop in [rumble,pa]:
			if loop.playing:
				loop.stop()
		return
	if arrival<0:
		arrival = 0.0
		if hall.door and eye.y<5 and eye.x < -35:
			arrival = 7.0
			for child in hall.map.zones.tokyo.node.get_children():
				if str(child.name).begins_with("ArrivingS7") or child.has_meta("s7_origin"):
					cars.append(child)
	if arrival>0:
		arrival = maxf(0,arrival-delta)
		for car in cars:
			car.position.x = float(car.get_meta("s7_origin",0.0))-42.0*pow(arrival/7.0,2.0)
	pa.position = eye
	call_left -= delta
	var call := "dark_pa" if outage else ("failure_pa" if phase>=2 else "station_pa")
	if last_pa!=call and call_left<=0.0 and (call!="station_pa" or (phase==0 and absf(eye.z-34)<12)):
		var resource := "res://assets/tokyo/night/"+call+".ogg"
		if ResourceLoader.exists(resource):
			pa.stream = load(resource)
			pa.play()
			last_pa = call
			call_left = 12.0
	clock += delta
	beacon.light_energy = (0.25+1.5*pow(maxf(0.0,sin(clock*8)),4)) if not outage else 0.1
	var t := fmod(clock,31.0)
	var travel := clampf((minf(t,31.0-t)-1.0)/12.0,0.0,1.0)
	train.visible = travel>0 and phase<2 and not outage
	train.position = Vector3(34,10,10.0-102.0*pow(1.0-travel,2.0))
	rumble.position = train.position
	var passing := train.visible and travel < 1.0
	if passing and rumble.stream and not rumble.playing:
		rumble.play()
	elif not passing and rumble.playing:
		rumble.stop()
