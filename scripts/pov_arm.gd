extends RefCounted
## Local coordinates in metres, with z measured from the wrist toward the elbow.
## Surface normals follow the twisted section and its longitudinal slope.
var batch: MeshBatch
var wrist: Vector3
var axis: Vector3
var across: Vector3
var up: Vector3
var length: float
var side: float

func build(target: MeshBatch, origin: Vector3, reach: Vector3, articulated := false) -> void:
	batch = target
	wrist = origin
	axis = reach.normalized()
	across = axis.cross(Vector3.UP).normalized()
	if across.length_squared() < 0.1:
		across = Vector3.RIGHT
	up = across.cross(axis).normalized()
	side = signf(reach.x) if absf(reach.x)>0.001 else 1.0
	length = maxf(0.355,reach.length()*1.42)
	# At the palm the leather and the bare wrist disappear into the hand mesh.
	_strip("arm_skin", 0.016 if articulated else -0.009, length, 38, 32)
	_strip("sleeve", 0.036, length, 50, 32)
	_strip("arm_roll", 0.174, length, 36, 32)
	_strip("arm_cuff", -0.005, 0.052, 17, 32)
	_strip("arm_seams", 0.012, 0.035, 8, 32)
	# Top stitching runs around the cuff. A second seam follows the outside tendon.
	for z in [0.015,0.032]:
		for i in 28:
			var a := TAU*i/28.0
			_thread("arm_thread",_point("arm_seams",z,a,0.00028),_point("arm_seams",z,a+0.131,0.00028),0.00042)
	for i in 11:
		var angle := PI/2 + side*0.91
		_thread("arm_piping",_point("sleeve",0.054+i*0.017,angle,0.0002),_point("sleeve",0.071+i*0.017,angle,0.0002),0.00083)
	# Curved panels with tucked edges, instead of a sphere on a straight cylinder.
	_strip("arm_guard",0.059,0.222,25,18,0.41,PI-0.41)
	for z in [0.061,0.148]:
		_strip("arm_straps",z,z+0.019,7,32)
		var buckle := _point("arm_straps",z+0.009,PI/2,0.0025)
		var frame := Basis(across,up,-axis)
		batch.box(WeaponView.shared("arm_straps"),buckle,Vector3(0.031,0.005,0.021),Color.WHITE,frame)
		batch.box(WeaponView.shared("arm_straps"),buckle+up*0.003,Vector3(0.019,0.003,0.012),Color.WHITE,frame)
	for i in 4:
		var z := 0.089+i*0.036
		_strip("arm_quilt",z,z+0.034,9,16,0.23,PI-0.23)
	_strip("arm_laces",0.052,0.207,32,5,PI/2-0.18,PI/2+0.18)
	for i in 9:
		var z := 0.053+0.017*i
		for edge in [-0.21,0.21]:
			var a := _point("arm_laces",z,PI/2+edge,0.002)
			var b := _point("arm_laces",z+0.017,PI/2-edge,0.002)
			_thread("arm_cord",a,b,0.00155)
			batch.ellipsoid(WeaponView.shared("arm_cord"),a,Vector3.ONE*0.0024,Color.WHITE,Basis.IDENTITY,8,4)

func _thread(key: String, a: Vector3, b: Vector3, radius: float) -> void:
	var v := b-a
	batch.cylinder(WeaponView.shared(key),a,radius,radius,v.length(),Color.WHITE,5,Basis(Quaternion(Vector3.UP,v.normalized())),false)

func _point(key: String, z: float, angle: float, offset: float = 0.0, t: float = 0.5, u: float = 0.5) -> Vector3:
	var curve := clampf(z/0.305,0.0,1.0)
	var twist := angle + side*(0.39*curve-0.14)
	var c := cos(twist)
	var s := sin(twist)
	var belly := smoothstep(0.021,0.22,z)-0.25*smoothstep(0.22,0.32,z)
	var w := 0.032+0.021*belly
	var h := 0.0265+0.020*belly
	var bump := offset
	var along := z
	var edge := smoothstep(0.0,0.18,minf(t,1.0-t))
	match key:
		"arm_skin":
			# Asymmetric extensor mass, paired tendons and the bony wrist.
			var ridge := 0.5+0.5*cos(3.0*twist-0.6*side+curve*1.6)
			bump += 0.0036*ridge*belly + 0.0011*cos(9.0*twist+curve)*maxf(s,0.0)*(1.0-belly)
			bump += 0.0021*pow(absf(c),6.0)*exp(-pow((z-0.03)/0.017,2.0))
			bump -= 0.003*(1.0-smoothstep(-0.009,0.016,z))
		"arm_cuff","arm_seams":
			w = 0.030+0.008*smoothstep(-0.005,0.027,z)
			h = 0.029+0.0055*smoothstep(-0.005,0.028,z)
			bump += 0.0011*cos(3*angle+0.8)*edge
			if key == "arm_seams":
				bump += 0.0006+0.0018*edge
			else:
				bump -= 0.0045*smoothstep(0.044,0.052,z)
				bump += 0.0016*exp(-pow((z-0.04)/0.0038,2))
		"arm_roll":
			w += 0.0105
			h += 0.012
			var hem := z-0.174
			along += (0.008*c + 0.004*sin(angle*3.0))*(1.0-t)
			bump += 0.008*sin(clampf(hem*48,0,PI))*pow(cos(hem*106+0.6*s),2)
			bump -= 0.013*(1.0-smoothstep(0.0,0.009,hem))
		_:
			w += 0.009
			h += 0.010
			var seam := z + 0.012*sin(twist+z*13.0) + 0.004*sin(3*twist-8*z)
			var fold := sin(seam*135.0) + 0.47*sin(seam*220.0+1.6*c)
			bump += 0.0019*fold + 0.0013*cos(5*twist+z*18.0)
			bump -= 0.005*(1.0-smoothstep(0.036,0.051,z))
			if key == "arm_guard":
				var round_edge := smoothstep(0.0,0.13,minf(u,1.0-u))*edge
				bump += 0.001+round_edge*(0.009+0.003*cos((u-0.5)*12.0))
				along += 0.012*(1.0-sin(PI*u))*(1.0-2.0*t)
			elif key == "arm_straps":
				bump += 0.001+edge*0.0035
			elif key == "arm_laces":
				bump += 0.001
			elif key == "arm_quilt":
				bump += 0.007*sin(t*PI)*sin(u*PI)
	var centre := wrist+axis*along + across*(side*0.006*belly) - up*(belly*0.003)
	return centre + across*c*(w+bump)+up*s*(h+bump)

func _strip(key: String, start: float, end: float, rings: int, sides: int, low: float=0.0, high: float=TAU) -> void:
	var surface := batch._surface(WeaponView.shared(key))
	var base := surface.vertices.size()
	var stride := sides+1
	for j in rings+1:
		var t := float(j)/rings
		for i in stride:
			var u := float(i)/sides
			surface.vertices.append(_point(key,lerpf(start,end,t),lerpf(low,high,u),0.0,t,u))
			surface.colors.append(WeaponView.SLEEVE if key=="sleeve" else Color.WHITE)
	for j in rings+1:
		for i in stride:
			var a := base+j*stride+i
			var before := a-1 if i>0 else (a+sides-1 if high==TAU else a)
			var after := a+1 if i<sides else (a-sides+1 if high==TAU else a)
			var tangent: Vector3 = surface.vertices[after]-surface.vertices[before]
			var along: Vector3 = surface.vertices[a+stride if j<rings else a]-surface.vertices[a-stride if j>0 else a]
			surface.normals.append(along.cross(tangent).normalized())
			if i<sides and j<rings:
				var b := a+stride
				surface.indices.append_array(PackedInt32Array([a,a+1,b,a+1,b+1,b]))
