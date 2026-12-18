extends InfectedVisual
## The rib cage opens around a recessed face. All dimensions in metres.
const HIDE := Color("756359")
const TENDON := Color("763538")
const BONE := Color("d7b889")
const SCAB := Color("392427")
const GUM := Color("a5493c")
var flesh := ShaderMaterial.new()
var ember := StandardMaterial3D.new()
var trunk := Node3D.new()
var mask := Node3D.new()
var jaw := Node3D.new()
var legs: Array = []
var hooks: Array = []
var windup := 0.0
var recoil := 0.0
var collapse := 0.0
var grip_depth := 1.8
var rake_left := 0.0
var rake_point := Vector3.ZERO

func _rod(b: MeshBatch, a: Vector3, end: Vector3, r: float, tip: float, tint: Color) -> void:
	var axis := end - a
	b.cylinder(flesh, a, r, tip, axis.length(), tint, 10, Basis(Quaternion(Vector3.UP, axis.normalized())))

func _piece(b: MeshBatch, parent: Node3D, at := Vector3.ZERO) -> Node3D:
	var joint := Node3D.new()
	parent.add_child(joint)
	joint.position = at
	b.commit(joint, "Tissue")
	return joint

func _ready() -> void:
	moves = {"walk":"stride"}
	flesh.shader = preload("res://scripts/reisser_skin.gdshader")
	ember.emission_enabled = true
	ember.emission = Color("ff4815")
	ember.emission_energy_multiplier = 3.2
	ember.albedo_color = Color("ffb04a")
	add_child(trunk)
	trunk.add_child(mask)
	mask.add_child(jaw)
	var b := MeshBatch.new()
	# Narrow waist, twisted column and two uneven fans of broken ribs.
	b.ellipsoid(flesh, Vector3(0,-1.46,0.17),Vector3(0.42,0.35,0.32),HIDE)
	_rod(b, Vector3(0,-1.55,0.18),Vector3(-0.15,-0.41,0.17),0.19,0.36,SCAB)
	b.ellipsoid(flesh,Vector3(0,-0.19,0.07),Vector3(0.69,0.83,0.43),TENDON)
	for j in 17:
		var u := j / 16.0
		var v := Vector3(-0.13*sin(u*PI),-1.42+u*2.15,0.39+0.17*sin(u*PI))
		b.ellipsoid(flesh,v,Vector3(0.14,0.1,0.12),BONE.darkened(0.27))
		_rod(b,v,v+Vector3(0,0.05+u*u*0.52,0.13+u*0.28),0.09,0.004,HIDE)
	for s: float in [-1,1]:
		_rod(b,Vector3(0,-0.13,0),Vector3(s*0.84,s*0.16,0),0.38,0.26,HIDE)
		for j in 6:
			var w := 0.34+j*0.085
			var a := Vector3(-0.07,-1.1+j*0.21,0.24)
			var elbow := Vector3(w*s,a.y+0.12,0)
			var curl := Vector3(w*s*0.77,a.y-0.09,-w*0.66)
			var point := Vector3(s*(0.14+0.03*sin(j)),a.y-0.24,-w*0.77)
			var tint := BONE.darkened(j%3*0.09+0.14)
			_rod(b,a,elbow,0.094,0.086,tint)
			_rod(b,elbow,curl,0.09,0.064,tint)
			_rod(b,curl,point,0.065,0.015,tint)
			_rod(b,Vector3(0,-1.55,0),curl,0.052,0.023,TENDON)
		for j in 5:
			var n := Vector3(s*(0.43+j*0.112),0.22+s*0.15,0.21-j*0.083)
			var tip := n+Vector3(s*(0.05+j*0.129),1.04-j*0.14+s*0.27,0.36)
			_rod(b,n,tip,0.145,0.035,HIDE)
			_rod(b,tip,tip+Vector3(s*0.08,0.22,-0.16),0.039,0.001,BONE)
			b.ellipsoid(flesh,n,Vector3(0.21,0.25,0.22),SCAB.lightened(0.03*j))
			b.ellipsoid(flesh,n+Vector3(0,0.12,-0.19),Vector3(0.09,0.125,0.084),GUM)
		legs.append([_shaft(0.205,0.116),_shaft(0.139,0.071),_foot(s)])
		hooks.append([_shaft(0.27+s*0.06,0.119),_shaft(0.205,0.092),_hand(s)])
		# Pulled sinews, exposed marrow and uneven hooks along each shoulder.
		for j in 9:
			var root := Vector3(s*(0.39+j*0.058),0.17+s*0.15,-0.23)
			var knot := root+Vector3(s*0.17,0.09*sin(j*2.7),-0.09)
			var strand := Vector3(s*(0.22+0.032*j),-0.58+0.23*sin(j*3.4),-0.36)
			_rod(b,root,knot,0.048,0.029,TENDON)
			_rod(b,knot,strand,0.027,0.009,GUM if j%3 else BONE)
			b.ellipsoid(flesh,knot,Vector3(0.048,0.071,0.055),SCAB if j%2 else TENDON)
		for j in 4:
			var hook := Vector3(s*(0.62+j*0.1),0.29+s*0.17,0.01)
			var barb := hook+Vector3(s*0.21,0.35-j*0.05,-0.23)
			_rod(b,hook,barb,0.078,0.034,HIDE)
			_rod(b,barb,barb+Vector3(s*0.04,-0.04,-0.14),0.035,0.001,BONE)
	b.commit(trunk,"Cage")
	_face()
	animate(0.0,0.0)

func _face() -> void:
	var b := MeshBatch.new()
	var lower := MeshBatch.new()
	b.ellipsoid(flesh,Vector3.ZERO,Vector3(0.269,0.35,0.267),BONE,Basis.IDENTITY,16,10)
	b.ellipsoid(flesh,Vector3(0,-0.18,-0.21),Vector3(0.194,0.306,0.107),Color("1a0910"))
	for s: float in [-1,1]:
		var brow := Vector3(s*0.128,0.041,-0.23)
		b.ellipsoid(flesh,brow,Vector3(0.132,0.093,0.073),SCAB,Basis(Vector3.BACK,s*0.36))
		for j in 3:
			b.ellipsoid(ember,brow+Vector3(s*(j-1)*0.051,j*0.022,-0.071),Vector3.ONE*(0.029-j*0.005))
		for j in 5:
			var scar := Vector3(s*(0.035+j*0.028),0.122+j*0.021,-0.25+j*0.015)
			_rod(b,scar,scar+Vector3(-s*0.045,0.095,0.067),0.014,0.004,TENDON)
		var hinge := Vector3(s*0.204,-0.08,-0.15)
		var chin := Vector3(s*0.089,-0.51,-0.31)
		_rod(lower,hinge,chin,0.08,0.047,GUM)
		_rod(lower,chin,chin+Vector3(-s*0.076,0.13,-0.06),0.05,0.002,BONE)
		for j in 6:
			var tooth := Vector3(s*(0.022+j*0.029),-0.079-j*0.012,-0.321)
			_rod(b,tooth,tooth+Vector3(-s*0.02,-0.095-j%3*0.046,0.019),0.022,0.001,BONE)
			var p := hinge.lerp(chin,0.26+j*0.12)
			_rod(lower,p,p+Vector3(-s*0.083,0.088,-0.054),0.025,0.001,BONE)
	b.commit(mask,"Visage")
	lower.commit(jaw,"Mandible")

func _shaft(r: float, end: float) -> Node3D:
	var b := MeshBatch.new()
	b.ellipsoid(flesh,Vector3.ZERO,Vector3(r,r*0.68,r),HIDE)
	_rod(b,Vector3.ZERO,Vector3.UP*0.31,r*0.88,r*1.14,HIDE)
	_rod(b,Vector3.UP*0.31,Vector3.UP,r*1.14,end,SCAB)
	for i in 9:
		var d := Vector3(cos(i*TAU/9),0,sin(i*TAU/9))
		var v := d*r*1.07+Vector3.UP*0.31
		var tint := [TENDON,HIDE,SCAB][i%3] as Color
		_rod(b,d*r*0.74,v,r*0.23,r*0.215,tint)
		_rod(b,v,d*end+Vector3.UP,r*0.22,0.012,tint)
	return _piece(b,self)

func _foot(s: float) -> Node3D:
	var b := MeshBatch.new()
	b.ellipsoid(flesh,Vector3(0,0,-0.1),Vector3(0.15,0.131,0.31),SCAB)
	for j in 3:
		_rod(b,Vector3(0,0,-0.19),Vector3(s*(j-1)*0.159,-0.11,-0.58+j*0.064),0.082,0.006,BONE)
	return _piece(b,self)

func _hand(s: float) -> Node3D:
	var b := MeshBatch.new()
	b.ellipsoid(flesh,Vector3(0,-0.12,0),Vector3(0.225,0.28,0.142),TENDON)
	for j in 5:
		var a := Vector3(s*(j-2)*0.08,-0.18,0)
		var v := Vector3(a.x*1.75,-0.67+absf(j-2)*0.093,-0.11)
		var u := v+Vector3(-a.x*0.38,-0.23,-0.33)
		b.ellipsoid(flesh,v,Vector3.ONE*0.068,SCAB)
		b.ellipsoid(flesh,u,Vector3.ONE*0.049,HIDE)
		_rod(b,Vector3(0,0.12,0.076),a+Vector3.BACK*0.07,0.022,0.016,BONE)
		_rod(b,a+Vector3.BACK*0.07,v+Vector3.BACK*0.055,0.019,0.009,GUM)
		_rod(b,a,v,0.072,0.052,HIDE)
		_rod(b,v,u,0.059,0.039,SCAB)
		_rod(b,u,u+Vector3(-a.x*0.5,0.119,-0.205),0.041,0.002,BONE)
	return _piece(b,self)

func _link(node: Node3D, a: Vector3, b: Vector3) -> void:
	var axis := b-a
	node.transform = Transform3D(Basis(Quaternion(Vector3.UP,axis.normalized())).scaled_local(Vector3(1,axis.length(),1)),a)

const Motion := preload("res://scripts/reisser_motion.gd")
const STRIDE := 3.04
var mirrored := false
var grip_number := 0

func _sample(clip: Array, frame: float, channel: int) -> Vector3:
	var t := clampf(frame,0.0,clip.size()/6.0-1)
	var k := floori(t)*6+channel
	return (clip[k] as Vector3).lerp(clip[mini(k+6,clip.size()-6+channel)],t-floorf(t))

# Two equal-length segments bent toward a pole. Keep wrists and planted feet fixed.
func _bend(a: Vector3, b: Vector3, pole: Vector3, length: float) -> Vector3:
	var axis := b-a
	var radius := sqrt(maxf(0.012,length*length-axis.length_squared()*0.25))
	return (a+b)*0.5+pole.slide(axis.normalized()).normalized()*radius

func _stride_foot(side: float, t: float) -> Vector3:
	var swing := clampf((t-0.54)/0.46,0,1)
	var lift := sin(PI*swing)
	# Support leg travels exactly opposite to root movement. Swing leg catches up.
	var advance := STRIDE*(t-0.27-smoothstep(0,1,swing))
	return Vector3(side*(0.43+lift*0.105),0.13+0.38*lift*lift,advance)

func animate(delta: float, speed: float) -> void:
	if collapse >= 1.0:
		return
	clock += delta
	phase = fposmod(phase+speed*delta/STRIDE,1.0)
	move = move_toward(move,clampf(speed/1.45,0,1),delta*3.4)
	recoil = maxf(0,recoil-delta*3.1)
	windup = maxf(0,windup-delta)
	rake_left = maxf(0,rake_left-delta)
	if dying:
		collapse = minf(collapse+delta*0.82,1)
	var down := smoothstep(0,1,collapse)
	var tearing := windup>0
	var striking := rake_left>0
	var frame := (2.08-windup)*30 if tearing else (1.17-rake_left)*30
	var clip := Motion.GRIP if tearing else Motion.RAKE
	var action := 0.0
	if tearing or striking:
		action = smoothstep(0,3,frame)*smoothstep(0,4,(62 if tearing else 35)-frame)
	var flip := (striking and mirrored) or (tearing and grip_number == 1)
	var pose: Array[Vector3] = [Vector3.ZERO,Vector3(-0.15,0,0),Vector3(-1.02,1.2,-0.51),Vector3(1.02,1.74,-0.51),Vector3(-0.1,0,-0.25),Vector3.ZERO]
	for j in 6:
		pose[j] = pose[j].lerp(_sample(Motion.WALK,phase*36,j),move)
		if action > 0:
			var v := _sample(clip,frame,5-j if flip and j in [2,3] else j)
			if flip:
				if j in [1,4]:
					v *= Vector3(1,-1,-1)
				elif j==5:
					v = Vector3(v.y,v.x,v.z)
				else:
					v.x *= -1
			pose[j] = pose[j].lerp(v,action)
	if tearing and grip_number == 2:
		var heave := smoothstep(30,40,frame)*(1-smoothstep(40,56,frame))
		pose[0] += Vector3(0,-0.13,0.17)*heave
		pose[1].x += 0.13*heave
		pose[4].x -= 0.19*heave
	var breath := sin(clock*2.35)*(1-action)
	trunk.position = Vector3(0,4.52+breath*0.047,recoil*0.14)+pose[0]
	trunk.rotation = pose[1]+Vector3(recoil*0.18,0,0.034*sin(clock*1.6)*(1-action))
	mask.position = Vector3(0,0.12,-0.565)
	mask.rotation = pose[4]+Vector3(0.07*breath,0.14*sin(clock*1.61)*(1-action),0.032*sin(clock*7.7))
	jaw.rotation.x = -0.07+0.09*sin(clock*4.6)+0.4*action
	var contact := smoothstep(8,16,frame)*(1-smoothstep(16,28,frame)) if striking else 0.0
	var hold := smoothstep(11,21,frame)*(1-smoothstep(35,47,frame)) if tearing else 0.0
	for i in 2:
		var s := i*2.0-1.0
		var hip := trunk.transform*Vector3(0.25*s,-1.45,0.17)
		var cycle := fposmod(phase+i*0.5,1.0)
		var foot := Vector3(s*0.48,0.13,-s*0.24).lerp(_stride_foot(s,cycle),move)
		var knee := _bend(hip,foot,Vector3(s*0.31,0,-1),1.63)
		_link(legs[i][0],hip,knee)
		_link(legs[i][1],knee,foot)
		legs[i][2].position = foot
		legs[i][2].rotation.x = -0.36*move*sin(TAU*clampf((cycle-0.54)/0.46,0,1))
		var shoulder := trunk.transform*Vector3(s*0.82,s*0.16,0)
		var hand := pose[2+i]
		var flex := pose[5][i]
		hand.y += (1-action)*sin(clock*2+s)*0.065
		if tearing:
			hand.z += (1.95-grip_depth)*hold
			# Limit the leading claw at each wrist angle, including between keys.
			hand.z = maxf(hand.z,-grip_depth+0.207+0.645*cos(flex)+0.781*sin(flex))
		if i == (0 if flip else 1):
			hand += contact*(rake_point-Vector3(0,1.32,-2.60))
		var pole := Vector3(s*(0.56+pose[5].z),0.2-hold*0.48,1.0+hold*0.18)
		var elbow := _bend(shoulder,hand,pole,1.78+s*0.025)
		_link(hooks[i][0],shoulder,elbow)
		_link(hooks[i][1],elbow,hand)
		hooks[i][2].position = hand
		hooks[i][2].rotation = Vector3(flex,0,-s*0.26*contact)
	rotation.x = down*1.55
	position.y = down*0.63

func wrench(depth: float, number := 0) -> void:
	grip_number = number
	grip_depth = depth
	windup = 2.08

func rake(point: Vector3) -> void:
	mirrored = not mirrored
	rake_left = 1.17
	rake_point = point

func hit(_side: float, strength: float = 1.0) -> void:
	recoil = clampf(strength,0.15,1)

func pick_stumble() -> String:
	return ""

func scream(_clip: String = "scream") -> float:
	return 0.0

func pick_flinch() -> String:
	return ""

func stagger(_heavy: bool, _clip: String = "") -> float:
	return 0.0

func pick_death(_forward: bool, _headshot: bool = false, _side: float = 0.0, _hard: bool = false) -> String:
	return "fold"

func die(_clip: String) -> void:
	dying = true
	rake_left = 0
	windup = 0

func topple(_fling: Vector3, _headshot: bool = false, _after: bool = false) -> bool:
	return true

func sever(part: String) -> Node3D:
	if part == "head":
		mask.hide()
		return mask
	var arm: Array = hooks[0 if part == "arm0" else 1]
	arm[1].hide()
	arm[2].hide()
	return arm[1]

func set_buffed(_on: bool) -> void:
	pass

func head_position() -> Vector3:
	return mask.global_position

func skull_position() -> Vector3:
	return mask.global_position

func chest_position() -> Vector3:
	return trunk.global_position
