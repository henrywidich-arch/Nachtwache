extends RefCounted
## Geometry in metres relative to the sill. The load-bearing collision stays
## continuous while the visible boards, broken brick and spalled stone overlap.
var dice := RandomNumberGenerator.new()
var wood: Material
var stone: Material
var tile: Material
var heap := MeshBatch.new()
var scraps := MeshBatch.new()
var style := 0
var out := Vector3.RIGHT
var drift := Vector3.ZERO
var half := 1.0
const FLOOR := -3.30
const RUN := 4.4
const LIP := 0.68

func _init(map: Node3D, roll: int) -> void:
	dice.seed = roll
	wood = map.mats.get("splinter",map.mats["siding"])
	stone = map.mats.get("fracture",map.mats["stone"])
	tile = map.mats["roof"]

func _r(a: float,b: float) -> float:
	return dice.randf_range(a,b)

func _timber() -> Color:
	return Color("754e32").lightened(_r(0.0,0.19)).darkened(_r(0,0.32))

# A board split along the grain. Vary the length of fibres on both ends,
# leaving a lighter strip of fresh wood under the weathered surface.
func _split(b: MeshBatch, centre: Vector3, axis: Vector3, width: float, depth: float, up: Vector3, tint: Color) -> void:
	var x := axis.normalized()
	var z := x.cross(up).normalized()
	var y := z.cross(x)
	var span := axis.length()*0.5
	var fresh := Color("edbf83").darkened(_r(0.05,0.34))
	var count := 5 if width>0.14 else 3
	var start := -span
	var end := span
	for j in count:
		var step := width/count
		var d := centre+z*((j+0.5)*step-width*0.5)
		var tear := minf(0.44,span*0.49)
		start = -span+tear*_r(-0.15,0.75)
		end = span-tear*_r(-0.16,0.87)
		b.box(wood,d+x*(start+end)*0.5,Vector3(end-start,depth,step),tint.lightened(_r(0,0.027)),Basis(x,y,z))
		var a := d+x*end
		var tip := a+x*_r(0.04,tear+0.04)+y*depth*_r(-0.45,0.75)
		var left := a-z*step*0.5
		var right := a+z*step*0.5
		b.triangle(wood,left+y*depth*0.5,right+y*depth*0.5,tip,fresh)
		b.triangle(wood,right-y*depth*0.5,left-y*depth*0.5,tip,fresh)
		b.triangle(wood,right+y*depth*0.5,right-y*depth*0.5,tip,fresh.darkened(0.22))
		b.triangle(wood,left-y*depth*0.5,left+y*depth*0.5,tip,fresh.darkened(0.15))

func _rock(b: MeshBatch, p: Vector3, size: float, dark := false) -> void:
	var shape := Vector3(size,size*_r(0.44,0.94),size*_r(0.59,1.28))
	var tint := Color("63594b").lightened(_r(0,0.26)).darkened(_r(0.06,0.39))
	if dark:
		tint = tint.darkened(0.38)
	var basis := Basis.from_euler(Vector3(_r(-0.6,0.6),_r(-PI,PI),_r(-0.68,0.68)))
	if dice.randf()<0.27:
		b.box(stone,p,shape*1.52,Color("ad603e").lerp(tint,0.31),basis)
	else:
		# Offset two chipped caps so the individual stones have real fracture planes.
		var top := p+basis*(shape*Vector3(0.21,0.93,-0.16))
		var low := p+basis*(shape*Vector3(-0.15,-0.86,0.19))
		var edge: Array[Vector3] = []
		for i in 6:
			var angle := TAU*i/6.0
			edge.append(p+basis*(shape*Vector3(cos(angle)*_r(0.79,1.14),_r(-0.34,0.49),sin(angle)*_r(0.74,1.16))))
		for i in 6:
			b.triangle(stone,top,edge[(i+1)%6],edge[i],tint)
			b.triangle(stone,low,edge[i],edge[(i+1)%6],tint.darkened(0.26))

func _at(t: float, across: float) -> Vector3:
	return out*lerpf(LIP,RUN,t)+drift*t+Vector3(0,FLOOR*t,across)

func _face(a: Vector3,b: Vector3,c: Vector3) -> void:
	if (b-a).cross(c-a).y<0:
		heap.triangle(stone,a,c,b,Color("473b32"))
	else:
		heap.triangle(stone,a,b,c,Color("514238"))

func build(root: Node3D, normal: Vector3, shift: Vector3, radius: float, variant: int) -> void:
	out = normal
	drift = shift
	style = variant
	half = radius
	var slope := _at(1,0)-_at(0,0)
	var up := Vector3(-FLOOR*out.x,RUN-LIP,0).normalized()
	var sizes := [0.83,1.05,1.32]
	# A broken ridge running into two uneven talus fans, right down to the soil.
	var prev: Array[Vector3] = []
	for row in range(-2,17):
		var t := row/16.0
		var points: Array[Vector3] = []
		for j in range(-6,7):
			var side := signi(j)
			var bank := maxf(0,(absf(j)-3.0)/3.0)
			var spread := bank*(float(sizes[style])+_r(0.14,0.72)+sin(t*5+side)*0.25)
			var cross := side*(minf(absf(j)/3.0,1.0)*half+spread)
			var p := _at(maxf(0,t),cross)
			if row<0:
				p -= out*(-row)*0.34
			p.y = lerpf(p.y-0.085,FLOOR-0.12,pow(bank,1.28))
			p.y += _r(-0.057,0.033) if bank==0 else _r(-0.13,0.14)
			if row==16 or abs(j)==6:
				p.y = FLOOR-0.08
			points.append(p)
			if not prev.is_empty() and j>-6:
				var k := j+6
				_face(prev[k-1],prev[k],points[k])
				_face(prev[k-1],points[k],points[k-1])
				var mid := (prev[k-1]+prev[k]+points[k]+points[k-1])*0.25
				if bank>0:
					_rock(heap,mid,_r(0.23,0.52),true)
					_rock(heap,mid+Vector3.UP*0.09,_r(0.14,0.32))
		prev = points
	# Irregular masonry beneath a mess of loose, crossing fragments.
	for i in 235:
		var t := _r(0.0,1.03)
		var cross := _r(-half,half)
		var at := _at(t,cross)
		var size := _r(0.045,0.21) if style==2 else _r(0.035,0.155)
		if absf(cross)>half*0.8:
			size *= 1.65
		_rock(heap,at-up*size*0.32,size)
	for i in [51,70,26][style]:
		var t := _r(0.02,0.97)
		var along := _r(-0.7,0.7) if style==0 else _r(-1.54,1.54)
		var vec := slope.normalized().rotated(up,along)
		var wide := _r(0.055,0.23)
		var length := minf(_r(0.43,2.95 if style==0 else 1.79),0.45+minf(t,1-t)*9)
		var across := _r(-0.91,0.91)
		var p := _at(t,across)+up*_r(-0.058,0.052)
		_split(scraps,p,vec*length,wide,_r(0.038,0.105),up,_timber())
	if style == 0:
		# One side of the window, still attached to its sill and a split mullion.
		var centre := _at(0.46,-0.73)+up*0.17
		var rail := slope.normalized().rotated(up,0.42)
		var crossbar := rail.cross(up)
		_split(scraps,centre,rail*2.48,0.22,0.15,up,Color("946c49"))
		_split(scraps,centre+rail*0.92+crossbar*0.54,crossbar*1.55,0.16,0.12,up,Color("73543b"))
		_split(scraps,centre-rail*0.46+crossbar*0.48,crossbar*1.17,0.068,0.063,up,Color("8a7453"))
	elif style == 1:
		# A sheared section of cladding twists sideways on its remaining batten.
		var axis := slope.normalized().rotated(up,-0.83)
		var centre := _at(0.58,0.37)+up*0.086
		for i in 6:
			var at := centre+axis.cross(up)*(i-2.5)*0.206
			_split(scraps,at,axis*_r(1.02,2.4),0.19,0.058,up,Color("856344").darkened(i*0.039))
		_split(scraps,centre+up*0.057,axis.cross(up)*1.47,0.127,0.08,up,Color("482d22"))
	else:
		# Slipped brick courses around the chimney side.
		for i in 48:
			var at := _at(_r(0.22,0.94),_r(-1.22,1.28))
			var angle := Basis.from_euler(Vector3(_r(-0.5,0.5),_r(-PI,PI),_r(-1,1)))
			scraps.box(stone,at,Vector3(_r(0.19,0.39),0.135,0.17),Color("ad6544").darkened(_r(0,0.4)),angle)
	for i in [14,9,5][style]:
		var side := -1 if i%2 else 1
		var a := _at(_r(0.02,0.48),side*_r(0.84,1.27))
		var b := _at(_r(0.55,0.98),side*_r(0.84,1.69))
		a.y += _r(-0.24,0.43)
		b.y += _r(-0.27,0.1)
		_split(scraps,a.lerp(b,0.5),b-a,_r(0.095,0.235),_r(0.085,0.18),up,_timber())
	for i in 22:
		var p := out*_r(0.05,LIP)+Vector3.BACK*_r(-half,half)
		_rock(heap,p-Vector3.UP*0.045,_r(0.07,0.18))
	for i in 90:
		var p := out*_r(3.38,5.87)+Vector3(0,FLOOR+0.02,_r(-2.51,2.51))
		if i%6==0:
			_split(scraps,p,Vector3.RIGHT.rotated(Vector3.UP,_r(-PI,PI))*_r(0.32,1.56),0.13,0.055,Vector3.UP,_timber())
		else:
			_rock(heap,p,_r(0.04,0.22))
	_settle(root,heap,0.24,0.48,0.0)
	_settle(root,scraps,0.43,0.44,0.31)

func _settle(parent: Node3D, batch: MeshBatch, wait: float, duration: float, tilt: float) -> void:
	var layer := Node3D.new()
	parent.add_child(layer)
	batch.commit(layer,"Fracture")
	layer.hide()
	layer.rotation.z = out.x*tilt
	layer.position.y = -2.7 if tilt==0 else 1.18
	var fall := layer.create_tween()
	fall.tween_interval(wait)
	fall.tween_callback(layer.show)
	fall.tween_property(layer,"position:y",0.0,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if tilt==0 else Tween.EASE_IN)
	fall.parallel().tween_property(layer,"rotation:z",0.0,duration)
	fall.tween_property(layer,"position:y",0.048,0.065)
	fall.tween_property(layer,"position:y",0.0,0.1)

func _roof_point(x: float, z: float) -> Vector3:
	var across := clampf((-x-8.45)/5.35,0,1)
	var height := 1.0-absf(z)/9.9
	var drop := height*pow(across,1.35)*(3.92+0.38*sin(z*1.6)+0.23*sin(x*3.0))
	return Vector3(x,5.95+4.85*height-drop,z)

func _roof_panel(b: MeshBatch, x: float, z: float, dx: float, dz: float) -> void:
	var a := _roof_point(x,z)
	var c := _roof_point(x-dx,z+dz)
	var u := _roof_point(x-dx,z)
	var v := _roof_point(x,z+dz)
	var tint := Color("242527").lightened(_r(0.0,0.12))
	b.triangle(tile,a,u,c,tint)
	b.triangle(tile,a,c,v,tint)
	b.quad(wood,v,c,u,a,Color("382f25"))

func cave_in(game: Node3D, root: Node3D) -> void:
	plume(game,root,Vector3(-13.36,5.75,0),Vector3.LEFT,5.4,24,0.0)
	plume(game,root,Vector3(-15.53,0.57,0),Vector3.LEFT,4.8,25,0.9)
	var roof := MeshBatch.new()
	# The standing ridge ends at x=-8.45. Break the last roof trusses,
	# preserving the two eaves while the unsupported ridge sinks.
	for i in 7:
		var x := -8.45-i*0.77
		for j in 28:
			var z := (j-14)*9.9/14.0
			if i>3 and absf(z)<5.4 and dice.randf()<0.36:
				continue
			_roof_panel(roof,x,z,0.77,9.9/14.0)
		for j in 6:
			var a := _roof_point(x,-9.9+j*3.3)
			var b := _roof_point(x,-9.9+(j+1)*3.3)
			_split(roof,a.lerp(b,0.5)-Vector3.UP*0.136,b-a,0.165,0.215,Vector3.UP,_timber())
	for i in 15:
		var z := _r(-8,8)
		var a := _roof_point(-12.15,z)
		var b := a+Vector3(_r(-2.35,-1.05),_r(-1.22,-0.36),_r(-1.13,1.13))
		_split(roof,a.lerp(b,0.5),b-a,_r(0.09,0.26),0.11,Vector3.UP,_timber())
	var hinge := Node3D.new()
	root.add_child(hinge)
	hinge.position = Vector3(-8.45,6.2,0)
	var panel := Node3D.new()
	hinge.add_child(panel)
	panel.position = -hinge.position
	roof.commit(panel,"BuckledRoof")
	hinge.rotation.z = -0.22
	var drop := hinge.create_tween()
	drop.tween_property(hinge,"rotation:z",0.018,0.67).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_property(hinge,"rotation:z",0.0,0.19)
	# Broken wall studs and the remnants of the lintel.
	var frame := MeshBatch.new()
	for i in 18:
		var z := -3.9+i*0.47
		var a := Vector3(-13,6.23,z)
		var b := a+Vector3(_r(-0.74,0.04),-_r(0.15,1.28),_r(-0.21,0.21))
		_split(frame,a.lerp(b,0.5),b-a,0.16,0.15,Vector3.RIGHT,_timber())
		var base := Vector3(-13,3.33,z)
		_split(frame,base+Vector3.UP*0.17,Vector3(_r(-0.35,0.08),_r(0.24,0.93),0.1),0.14,0.16,Vector3.RIGHT,_timber())
	for side in [-1,1]:
		var a := Vector3(-13.1,6.12,side*4.4)
		var b := Vector3(-13.83,_r(3.55,4.87),side*0.58)
		_split(frame,a.lerp(b,0.5),b-a,0.26,0.24,Vector3.UP,_timber())
	frame.commit(root,"RupturedStuds")
	# Three independent panels break away from the gable and come to rest
	# across the rubble at different angles, leaving both walking lanes open.
	for i in 3:
		var z := (i-1)*2.68
		var wall := MeshBatch.new()
		var height := [4.1,5.15,3.66][i] as float
		for j in 19:
			if dice.randf()<0.24:
				continue
			var y := (j+0.5)*height/19
			_split(wall,Vector3(0,y,0),Vector3.BACK*_r(1.71,2.81),0.208,0.092,Vector3.LEFT,_timber())
		for edge in [-0.85,0.85]:
			_split(wall,Vector3(0.088,height*0.5,edge),Vector3.UP*height,0.14,0.15,Vector3.LEFT,Color("503921"))
		var piece := Node3D.new()
		root.add_child(piece)
		wall.commit(piece,"FallenWall")
		piece.position = Vector3(-13.12,3.3,z)
		var tumble := piece.create_tween()
		tumble.tween_interval(i*0.095)
		tumble.tween_property(piece,"rotation:z",1.33+i*0.095,1.08).set_trans(Tween.TRANS_SINE)
		tumble.parallel().tween_property(piece,"position:y",0.12+i*0.11,1.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tumble.parallel().tween_property(piece,"rotation:y",_r(-0.16,0.16),1.08)
		tumble.tween_property(piece,"rotation:z",1.48-i*0.11,0.21)
	var remains := MeshBatch.new()
	for i in 210:
		var p := Vector3(-13.28-_r(0,3.95),0,_r(-3.92,4.06))
		var size := _r(0.085,0.51)
		p.y = size*0.27+_r(0,0.73)*clampf((p.x+16.3)/3,0,1)
		_rock(remains,p,size)
	for i in 27:
		var p := Vector3(_r(-16.5,-13.7),_r(0.19,0.56),_r(-3.31,3.41))
		_split(remains,p,Vector3(_r(-2.1,2.1),_r(-0.51,0.53),_r(-1.7,1.7)),0.17,0.13,Vector3.UP,_timber())
	var scatter := Node3D.new()
	root.add_child(scatter)
	remains.commit(scatter,"GableDebris")
	scatter.hide()
	var impact := scatter.create_tween()
	impact.tween_interval(0.81)
	impact.tween_callback(scatter.show)
	for i in 16:
		var at := Vector3(-13.5,_r(3.4,6.7),_r(-6.3,6.3))
		game.fx.dust(at,Vector3.LEFT)
		impact.tween_callback(game.fx.dust.bind(Vector3(_r(-16,-13.6),0.48,at.z),Vector3.UP))
		impact.tween_interval(0.025)
	game.sounds.play_at("heli_crash",Vector3(-13,4,0),2.0,0.71)
	game.player.shake_from(Vector3(-13,4,0),0.85,38.0)

func fragment(parent: Node3D, index: int) -> Node3D:
	var piece := Node3D.new()
	parent.add_child(piece)
	var debris := MeshBatch.new()
	if index%3==0:
		_rock(debris,Vector3.ZERO,_r(0.06,0.2))
	else:
		_split(debris,Vector3.ZERO,Vector3.BACK*_r(0.34,1.52),_r(0.064,0.205),0.065,Vector3.LEFT,_timber())
	debris.commit(piece,"Shard",false)
	return piece

func plume(game: Node3D, parent: Node3D, centre: Vector3, normal: Vector3, spread: float, count: int, delay: float) -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = game.fx.soft_texture
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color("ae967f",0.48)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.billboard_keep_scale = true
	paint.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	paint.distance_fade_min_distance = 0.6
	paint.distance_fade_max_distance = 2.2
	var quad := QuadMesh.new()
	quad.material = paint
	for i in count:
		var dust := MeshInstance3D.new()
		dust.mesh = quad
		dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(dust)
		dust.position = centre+Vector3(0,_r(-0.3,0.65),_r(-spread,spread))
		dust.scale = Vector3.ONE*0.42
		dust.transparency = 1.0
		var duration := _r(1.02,1.86)
		var track := dust.create_tween()
		track.tween_interval(delay+_r(0,0.23))
		track.tween_property(dust,"transparency",0.15,0.13)
		track.parallel().tween_property(dust,"scale",Vector3.ONE*_r(2.4,4.35),duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		track.parallel().tween_property(dust,"position",dust.position+normal*_r(0.35,1.91)+Vector3.UP*_r(0.21,1.64),duration)
		track.parallel().tween_property(dust,"transparency",1.0,duration-0.13).from(0.15).set_delay(0.13)
		track.tween_callback(dust.queue_free)

# The west doorway is buried from outside. Local +X points into the room.
func bury_entrance(game: Node3D, jam: Node3D) -> void:
	var fill := MeshBatch.new()
	var timbers := MeshBatch.new()
	var crest := _r(-0.74,-0.38)
	# Rock and broken brick spill through the opening, high on one jamb and
	# spreading into a low tongue of rubble on the floorboards.
	for row in 11:
		var t := row/10.0
		var x := lerpf(-0.17,1.42,t)
		var width := lerpf(1.23,1.65,t)
		for j in 17:
			var z := lerpf(-width,width,j/16.0)+_r(-0.085,0.085)
			var profile := 2.45-0.64*absf(z-crest)+0.12*sin(z*5.0)
			var y := maxf(0.0,profile*pow(1-t,1.55)+_r(-0.1,0.1))
			var at := Vector3(x+_r(-0.06,0.06),y,z)
			_rock(fill,at,_r(0.12,0.26)*(1.0-0.5*t))
			if y>0.3:
				_rock(fill,at-Vector3.UP*0.23,_r(0.19,0.34),true)
			if absf(z)>1.05 and y>0.25:
				_rock(fill,Vector3(x,y*0.46,z),y*0.24,true)
	# Snapped studs still hang from the lintel. Others have slid down the slope.
	for i in 7:
		var a := Vector3(0,2.52,_r(-1.16,1.16))
		var b := a+Vector3(_r(0.04,0.33),-_r(0.15,0.61),_r(-0.19,0.19))
		_split(timbers,a.lerp(b,0.5),b-a,_r(0.06,0.16),0.095,Vector3.RIGHT,_timber())
	for pair in [
		[Vector3(-0.13,2.44,-0.97),Vector3(1.18,0.29,-0.52)],
		[Vector3(-0.18,1.49,1.12),Vector3(1.49,0.13,0.35)],
		[Vector3(0.11,1.78,-0.28),Vector3(0.74,0.83,0.81)],
		[Vector3(0.62,0.64,-1.23),Vector3(1.66,0.06,-0.09)]]:
		var a: Vector3 = pair[0]
		var b: Vector3 = pair[1]
		_split(timbers,a.lerp(b,0.5),b-a,_r(0.14,0.23),_r(0.09,0.17),Vector3.RIGHT,_timber())
	for i in 74:
		var p := Vector3(_r(1.15,2.32),0.026,_r(-1.84,1.84))
		if i%5==0:
			_split(timbers,p,Vector3.RIGHT.rotated(Vector3.UP,_r(-1.4,1.4))*_r(0.18,0.92),_r(0.04,0.13),0.037,Vector3.UP,_timber())
		else:
			_rock(fill,p,_r(0.02,0.098))
	fill.commit(jam,"Spill")
	timbers.commit(jam,"SnappedFrame")
	plume(game,jam,Vector3(0.38,0.41,0),Vector3.RIGHT,1.05,9,0.09)
