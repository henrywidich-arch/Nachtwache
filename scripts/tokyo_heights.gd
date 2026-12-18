extends RefCounted
## Local geometry, world-space walk rectangles and stair links, like the existing footbridge.
const STEEL := Color("394854")
const PALE := Color("c4cbd0")
const AMBER := Color("ffac49")
const ICE := Color("78eefb")
var h: Node3D
var m: HiveCore
var o: Vector3

func _init(hall: Node3D) -> void:
	h = hall
	m = hall.map
	o = hall.origin

func box(p: Vector3, size: Vector3, c := STEEL, mat := "plate", solid := false) -> void:
	m._part(mat,p,size,c)
	if solid:
		m._solid(p,size)

func rail(x: float,z: float,a: float,b: float,y := 10.0) -> void:
	m._guard_rail(Vector3(x,y,z),Vector3(a,y,b),STEEL)

func stairs(x: float, z: float, end: float, low: float, high: float, up: int, down: int) -> void:
	var a := Vector3(x,low,z)
	var b := Vector3(x,high,end)
	var d := Vector3.BACK * signf(end-z)
	for t in [0.26,0.63,0.97]:
		h._tk_light(a.lerp(b,t)+Vector3.UP*2.35,Color("9ddcff"),2.1,6)
	m._steps(a,b,2.8,"tread",STEEL)
	for s in [-1,1]:
		m._handrail(a,b,s*1.4)
		for j in 8:
			box(a.lerp(b,(j+0.5)/8.0)+Vector3(1.34*s,0.22,0),Vector3(0.06,0.08,0.32),AMBER,"neon")
	m._register(a.lerp(b,0.13)+Vector3.UP,Vector3(2.85,2.0,absf(end-z)*0.26))
	m._link(PackedVector3Array([o+a-d*1.3,o+a,o+b,o+b+d*1.25]),2.8,down,up)

func build() -> void:
	m._chunk("Skyline",true)
	var shift := Vector2(o.x,o.z)
	var bounds := Rect2(shift+Vector2(-31,11),Vector2(51,56))
	var upper := m._floor("tk_line","S7 · HOCHBAHN",o.y+10.0,bounds)
	var office := m._floor("tk_ops","SIM-KONTROLLE",o.y+16.0,Rect2(shift+Vector2(-17,53),Vector2(34,19)))
	var walk := [Rect2(shift+Vector2(-30.4,30.65),Vector2(36.8,6.7)),Rect2(shift+Vector2(-5.4,36),Vector2(4.8,18.3))]
	walk.append_array([Rect2(shift+Vector2(5.5,31),Vector2(6.1,5.7)),Rect2(shift+Vector2(8.42,16.3),Vector2(2.74,16.0)),Rect2(shift+Vector2(9,12.4),Vector2(9.4,6.5))])
	m._room("tk_train",upper,bounds,4.0,"none",{"outdoor":true,"walk":walk,"seed":shift+Vector2(-4,34)})
	m._room("tk_ops",office,Rect2(shift+Vector2(-17,66),Vector2(34,6)),7.8,"none",{"outdoor":true,"walk":[Rect2(shift+Vector2(-16,66.45),Vector2(32,4.85))],"seed":shift+Vector2(-3,67.5)})
	# Station, interchange, and a rooftop service route above the bus.
	for r: Rect2 in [Rect2(-31,30,38,8),Rect2(-6,38,6,16),Rect2(-17,66,34,6)]:
		var y := 16.0 if r.position.y == 66 else 10.0
		var p := Vector3(r.get_center().x,y-0.18,r.get_center().y)
		var size := Vector3(r.size.x,0.36,r.size.y)
		box(p,size,STEEL,"tread")
		m._solid(p,size,false)
	for x in [-30,-24,-18,-12,-6,0,6]:
		for z in [30.5,37.5]:
			box(Vector3(x,10.015,z),Vector3(5.4,0.025,0.18),AMBER,"plain")
	rail(-31,30,-5.5,30)
	rail(-2.5,30,7,30)
	rail(-31,30,-31,38)
	rail(-31,38,-6,38)
	rail(7,30,7,30.5)
	rail(7,37.3,7,38)
	# Rooftop overlooking the crossing and lantern alley, with its own stair.
	for area: Rect2 in [Rect2(7,30.5,5,6.8),Rect2(8,15.8,3.6,14.7),Rect2(11.6,11.65,7.4,7.7)]:
		var mid := area.get_center()
		var p := Vector3(mid.x,9.79,mid.y)
		var size := Vector3(area.size.x,0.42,area.size.y)
		box(p,size,STEEL,"tread")
		m._solid(p,size,false)
	rail(7,30.5,8,30.5)
	rail(8,30.5,8,15.8)
	rail(8,15.8,11.6,15.8)
	rail(11.6,15.8,11.6,11.65)
	rail(11.6,11.65,19,11.65)
	rail(19,11.65,19,19.35)
	rail(19,19.35,11.6,19.35)
	rail(11.6,19.35,11.6,30.5)
	rail(12,30.5,12,37.3)
	rail(7,37.3,8.35,37.3)
	rail(11.25,37.3,12,37.3)
	stairs(9.8,54.3,37.3,0,10,upper,h.ground)
	for x in [12.0,18.5]:
		for z in [12.2,18.8]:
			box(Vector3(x,9,z),Vector3(0.24,2.0,0.24))
			box(Vector3(x,10.95,z),Vector3(0.18,0.19,0.18),AMBER,"neon")
	box(Vector3(15.3,9.65,11.65),Vector3(7.5,0.11,0.1),AMBER,"neon")
	h.places.tokyo_roof=o+Vector3(15,10,14)
	h.places.tokyo_fireescape=o+Vector3(9.8,0,55.8)
	for p in [Vector3(15,12,14),Vector3(9.7,12,26),Vector3(-6,12.3,34),Vector3(-3,12,46)]:
		h._tk_light(p,Color("ffc38e"),2.7,9)
	rail(0,38,2.5,38)
	rail(5.5,38,7,38)
	for x in [-6,0]:
		rail(x,38,x,54)
		for z in [39,46,53]:
			box(Vector3(x,5,z),Vector3(0.36,10,0.36),STEEL,"formwork",true)
			box(Vector3(x,9.74,z),Vector3(0.42,0.12,1.8),ICE,"neon")
	rail(-6,54,-4.5,54)
	rail(-1.5,54,0,54)
	stairs(-4,13,30,0,10,upper,h.ground)
	stairs(4,55,38,0,10,upper,h.ground)
	stairs(-3,54,66,10,16,office,upper)
	for gate in [Vector3(-4,0,13),Vector3(4,0,55),Vector3(-3,10,54)]:
		var turn := 0.0 if gate.x>0 else PI
		for x in [-1.6,1.6]:
			box(gate+Vector3(x,1.8,0),Vector3(0.12,3.6,0.12))
		box(gate+Vector3.UP*3.4,Vector3(3.35,0.72,0.18),Color("0b202a"))
		h._tk_text("制御室  /  HELIX" if gate.y>0 else "S7  渋谷  ↑  BAHN",gate+Vector3(0,3.4,0.11 if turn==0 else -0.11),turn,0.24,ICE,1.45)
		h._tk_light(gate+Vector3.UP*2.7,ICE,1.1,5.0)
	m._chunk("ArrivingS7",false)
	_train()
	m._chunk("Skyline",true)
	_ops()
	var points := {"bahn":Vector3(-26,10,34),"dach":Vector3(-3,10,47),"leitstelle":Vector3(6,16,70),"nordtreppe":Vector3(-4,0,11),"suedtreppe":Vector3(4,0,57)}
	for key in points:
		h.places["tokyo_"+key] = o + points[key]

func _train() -> void:
	# Two connected cars. Sliding doors on both sides, a clear central aisle.
	for x in [-24.5,-14.5]:
		box(Vector3(x,13.12,34),Vector3(10,0.24,3.2),PALE,"lacquer")
		box(Vector3(x,12.95,34),Vector3(9.4,0.05,0.19),ICE,"lampglass")
		h._tk_light(Vector3(x,12.55,34),Color("bfd8ef"),1.25,5.6)
		for s in [-1,1]:
			var z: float = 34+s*1.52
			h._tk_light(Vector3(x,12.7,z+s*1.1),Color("ffe7c0"),2.65,6.2)
			for dx in [-3.1,3.1]:
				box(Vector3(x+dx,10.52,z),Vector3(3.8,1.04,0.12),PALE,"lacquer")
				box(Vector3(x+dx,10.85,z),Vector3(3.82,0.16,0.15),Color("7048b4"),"neon")
				box(Vector3(x+dx,12.63,z),Vector3(3.8,0.76,0.12),PALE,"lacquer")
				m._solid(Vector3(x+dx,11.45,z),Vector3(3.8,2.9,0.13))
				for post in [-1.85,0,1.85]:
					box(Vector3(x+dx+post,11.65,z),Vector3(0.09,1.28,0.13))
				box(Vector3(x+dx,10.43,z-s*0.28),Vector3(3.34,0.18,0.54),Color("275471"),"plain")
				for k in 5:
					var pole := Vector3(x+dx-1.28+0.64*k,12.62,z-s*0.65)
					box(pole,Vector3(0.023,0.6,0.023))
					box(pole-Vector3.UP*0.31,Vector3(0.16,0.035,0.04),AMBER)
			box(Vector3(x,12.77,z),Vector3(2.4,0.46,0.14))
			box(Vector3(x,12.58,z),Vector3(2.2,0.045,0.16),AMBER,"neon")
			var led: Label3D = h._tk_text("S7  •  運転見合せ",Vector3(x,12.81,z+s*0.082),PI if s<0 else 0.0,0.16,AMBER,1.2)
			led.set_meta("s7_origin",led.position.x)
	for x in [-29.5,-9.5]:
		box(Vector3(x,11.5,34),Vector3(0.16,3,3.1),PALE,"lacquer",true)
		box(Vector3(x,12.1,34),Vector3(0.19,1.14,2.8),Color("111922"),"plate")
		box(Vector3(x,11.18,34),Vector3(0.2,0.13,3.12),Color("613c94"),"neon")
		box(Vector3(x,12.86,34),Vector3(0.2,0.22,1.63),AMBER,"softglow")
		box(Vector3(x,10.23,34),Vector3(0.32,0.34,2.89),STEEL)
		for z in [33,35]:
			box(Vector3(x,10.75,z),Vector3(0.21,0.16,0.33),Color("fa5242"),"neon")
	box(Vector3(-28.9,10.55,34),Vector3(1,1.1,2.7),STEEL,"plate",true)
	box(Vector3(-28.8,11.13,34),Vector3(0.72,0.05,1.88),ICE,"adscreen")
	m._chunk("Skyline",true)
	for z in [31.15,36.85]:
		box(Vector3(-19,12.8,z),Vector3(6,0.72,0.12),Color("101c24"))
		h._tk_text("S7  /  SHIBUYA   渋谷",Vector3(-19,12.8,z+0.08),0.0,0.32,ICE,1.25)

func _ops() -> void:
	for x in [-16.8,16.8]:
		m._solid(Vector3(x,18,69),Vector3(0.5,4,6))
	for e in [[-17,-4.5],[-1.5,17]]:
		m._solid(Vector3((e[0]+e[1])*0.5,18,66),Vector3(e[1]-e[0],4,0.25))
	for x in [-13,-7,5,11]:
		m._solid(Vector3(x,16.55,68.2),Vector3(4,1.1,1))
		for k in [-1,0,1]:
			box(Vector3(x+k*1.13,17.53,68.06),Vector3(1.03,0.66,0.1))
			box(Vector3(x+k*1.13,17.53,68.12),Vector3(0.92,0.53,0.03),ICE,"adscreen")
			box(Vector3(x+k*1.13,17.15,68.45),Vector3(0.75,0.045,0.24),Color("20242a"))
		h._tk_light(Vector3(x,18.9,69.2),ICE,1.6,6)
	for i in 6:
		box(Vector3(-14+i*5.5,19.5,69),Vector3(3.5,0.08,0.24),PALE,"lampglass")

	# Recessed service bay behind the last bank of screens. Enter from the rear aisle.
	box(Vector3(13.45,17.7,67.8),Vector3(0.18,3.4,3.35),STEEL,"plate",true)
	box(Vector3(15.05,19.37,68.85),Vector3(3.35,0.16,5.5),STEEL)
	box(Vector3(13.45,18.96,70.48),Vector3(0.18,0.75,2.1),STEEL)
	box(Vector3(13.34,18.65,70.48),Vector3(0.06,0.07,1.7),AMBER,"neon")
	for z in [67,68.3,69.6,70.9]:
		box(Vector3(16.31,17.42,z),Vector3(0.58,2.84,1.23),Color("18252b"))
		for k in 11:
			box(Vector3(16,16.3+k*0.21,z),Vector3(0.06,0.155,1.11),STEEL)
			box(Vector3(15.96,16.3+k*0.21,z+0.38),Vector3(0.035,0.046,0.14),ICE if k%3 else AMBER,"softglow")
	m._solid(Vector3(16.3,17.42,68.95),Vector3(0.66,2.84,5.15))
	h._tk_light(Vector3(14.65,18.65,67.8),AMBER,1.35,4.0)
