extends Node3D
## The passenger car is the reference frame. Meshes travel west. Platform collision,
## door leaves, actors and navigation never move with the scenery.
const LENGTH := 12.0
const COUNT := 8
const PORTAL := 20.0
const STEEL := Color("343f45")
const INK := Color("161f24")
const GOLD := Color("dc9421")
var map: HiveMap
var sections: Array[Node3D] = []
var portal: Node3D
var end_wall: Node3D
var station: Node3D
var stock: Node3D
var shifted: Array[Dictionary] = []
var hidden: Array[Node3D] = []
var remaining := 0.0
var zone := "terminal"
var joined := false
var strip := StandardMaterial3D.new()
var amber := StandardMaterial3D.new()
var lamps: Array[OmniLight3D] = []
var plates: Array[Label3D] = []
var dim := false

# Integral of the same speed curve as the engine loop. No drift on a slow frame
# or when a guest has just joined. Final position and velocity both reach zero.
static func ramp(t: float, start: float, end: float) -> float:
	var u := clampf((t-start)/(end-start),0.0,1.0)
	return (end-start)*u*u*u*(1.0-0.5*u) + maxf(0.0,t-end)

static func distance_left(t: float) -> float:
	return maxf(0.0,25.0 * (10.175 - ramp(t,0.3,4.6) + ramp(t,10.3,14.95)))

func build(world: HiveMap, reduced: bool) -> void:
	map = world
	dim = reduced
	strip.emission_enabled = true
	strip.emission = Color("acdcf1")
	strip.emission_energy_multiplier = 1.65
	amber.emission_enabled = true
	amber.emission = Color("ff8426")
	amber.emission_energy_multiplier = 2.3
	stock = Node3D.new()
	add_child(stock)
	# Reuse three sets of surfaces across the eight bays.
	var prototypes: Array[Node3D] = []
	for i in COUNT:
		var variant := 2 if i % 4 == 2 else i % 2
		var section: Node3D
		if i < 3:
			section = _shell(variant)
			prototypes.append(section)
		else:
			section = prototypes[variant].duplicate() as Node3D
		add_child(section)
		sections.append(section)
	for i in COUNT:
		var variant := 2 if i % 4 == 2 else i % 2
		var section := sections[i]
		var side := 1 if variant == 1 else -1
		var glow := OmniLight3D.new()
		section.add_child(glow)
		glow.position = Vector3(1.7,2.4,side*3.1)
		glow.light_color = Color("ffaf61") if variant == 2 else Color("94c5e0")
		glow.omni_range = 5.3
		glow.light_energy = 0.0
		lamps.append(glow)
		for s in [-1,1]:
			var plate := Label3D.new()
			section.add_child(plate)
			plate.position = Vector3(-2.2,1.65,3.54*s)
			plate.rotation.y = PI if s > 0 else 0
			plate.pixel_size = 0.005
			plate.font_size = 54
			plate.modulate = Color("ffd481")
			plate.outline_size = 0
			plates.append(plate)
	portal = Node3D.new()
	add_child(portal)
	var b := MeshBatch.new()
	for side in [-1,1]:
		b.box(map.mats.plate,Vector3(0,1.6,3.7*side),Vector3(0.9,5.6,2.3),STEEL)
		for k in 12:
			b.box(map.mats.plain,Vector3(0,0.21+k*0.32,2.52*side),Vector3(0.88,0.315,0.035),GOLD if k%2 == 0 else INK)
		b.box(amber,Vector3(0.53,1.75,2.61*side),Vector3(0.09,2.7,0.1))
	b.box(map.mats.plate,Vector3(0,4.35,0),Vector3(1,1.2,6),INK)
	b.commit(portal,"Portal",false)
	# The dark head of the bore remains beyond the train, never through the car.
	end_wall = Node3D.new()
	add_child(end_wall)
	var tail := MeshBatch.new()
	for sign_x in [-1,1]:
		tail.box(map.mats.plain, Vector3(32*sign_x,1.5,0),Vector3(0.3,6.8,11),Color("060a0e"))
	tail.commit(end_wall,"Dark",false)
	hide()

func _shell(kind: int) -> Node3D:
	var span := Node3D.new()
	var b := MeshBatch.new()
	var wall: Material = map.mats.beton
	var metal: Material = map.mats.plate
	var rail: Material = map.mats.steel
	var axis := Basis(Vector3.BACK,-PI/2)
	b.box(wall,Vector3(0,-1.34,0),Vector3(12,0.32,9),Color("414a51"))
	b.box(wall,Vector3(0,5.1,0),Vector3(12,0.25,4.6),Color("50585c"))
	for j in 9:
		b.box(wall,Vector3(-5.4+j*1.33,-1.12,0),Vector3(0.32,0.16,2.8),STEEL)
	for s in [-1,1]:
		b.box(rail,Vector3(0,-0.98,s*0.75),Vector3(12,0.16,0.095),STEEL)
		var bevel := Basis(Vector3.RIGHT, s*0.82)
		b.box(wall,Vector3(0,4.05,s*3.21),Vector3(12,2.83,0.25),Color("737e86"),bevel)
		for j in 4:
			var x := -4.5 + j*3
			b.box(wall,Vector3(x,0.95,s*4.25),Vector3(3.0,4.32,0.32),Color("66727b") if j%2 == 0 else Color("535d67"))
			b.box(metal,Vector3(x-1.42,1.02,s*4.04),Vector3(0.085,4.22,0.12),INK)
		b.box(metal,Vector3(0,1.11,s*4.05),Vector3(12,0.205,0.08),Color("c97b24") if s < 0 else Color("357482"))
		b.box(metal,Vector3(0,0.09,s*3.48),Vector3(12,0.21,1.21),STEEL)
		for j in 4:
			var y := 0.46+j*0.132
			b.cylinder(rail,Vector3(-6,y,3.78*s),0.047,0.047,12,GOLD if j==2 else INK,8,axis,false)
		for j in 2:
			b.cylinder(rail,Vector3(-6,2.52+0.29*j,3.81*s),0.106,0.106,12,Color("895337") if j else STEEL,10,axis,false)
		for x in [-5.7,0.3]:
			b.box(metal,Vector3(x,1.05,3.53*s),Vector3(0.24,4.12,0.36),STEEL)
			b.box(metal,Vector3(x,3.8,2.86*s),Vector3(0.23,2.43,0.28),STEEL,bevel)
			for k in 4:
				b.box(metal,Vector3(x,1.28+0.145*k,3.34*s),Vector3(0.24,0.14,0.028),GOLD if k%2==0 else INK)
			b.box(metal,Vector3(x,2.71,3.43*s),Vector3(0.36,0.11,0.93),INK)
		b.box(metal,Vector3(-2.2,1.65,s*3.62),Vector3(1.85,0.56,0.12),INK)
		if kind == 2:
			b.box(metal,Vector3(2.4,1.36,s*3.78),Vector3(2.84,2.35,0.31),INK)
			for half in [-1,1]:
				b.box(metal,Vector3(2.4+half*0.58,1.26,s*3.58),Vector3(1.12,2.12,0.16),Color("855132"))
				b.box(metal,Vector3(2.4+half*0.58,1.66,s*3.47),Vector3(0.69,0.46,0.08),INK)
		if (kind == 1) == (s > 0) or kind == 2:
			b.box(metal,Vector3(1.85,2.31,s*3.52),Vector3(2.5,0.26,0.27),INK)
			b.box(amber if kind == 2 else strip,Vector3(1.85,2.31,s*3.37),Vector3(2.18,0.087,0.055))
		b.box(strip,Vector3(-4.3,0.97,s*3.66),Vector3(0.53,0.062,0.05))
	b.commit(span,"Lining",false)
	return span

func _enter_bore() -> void:
	var tube := "tunnel"
	for id in map.areal_rides:
		var record: Dictionary = map.areal_rides[id]
		if is_same(record.lamps,map.ride_set):
			zone = str(id)
			tube = str(record.zone)
			break
	for part in map.zones[tube].node.get_children():
		if part is MeshInstance3D and part.name.begins_with("Tube") and part.visible:
			hidden.append(part)
			part.hide()
	station = map.zones[zone].node
	# Keep the locomotive and freight visible through the end windows even while
	# the platform is culled. Share only their meshes, never duplicate any bodies.
	for part in station.get_children():
		if part is MeshInstance3D and part.name.begins_with("Train"):
			var copy := MeshInstance3D.new()
			copy.mesh = part.mesh
			stock.add_child(copy)
			copy.global_transform = part.global_transform
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	show()

func _platform() -> void:
	if not joined:
		joined = true
		stock.hide()
		for part in station.get_children():
			if not part is Node3D or part is CollisionObject3D or part is AudioStreamPlayer3D:
				continue
			if part.name.begins_with("Train") or (part is Label3D and part.text == "N-01"):
				continue
			if part is SpotLight3D and absf(part.global_position.z - global_position.z) < 0.1:
				continue
			if not part.find_children("*","CollisionObject3D",true,false).is_empty():
				continue
			shifted.append({"node":part,"x":part.position.x})
	# The hall is already on screen when the leading edge of the portal passes.
	# Leave the authoritative zone flags to HiveMap and the co-op snapshot.
	station.show()
	for item in shifted:
		if is_instance_valid(item.node):
			item.node.position.x = item.x + remaining

func advance(t: float, warning: float, crash: bool) -> void:
	if not map.riding:
		return
	if station == null:
		_enter_bore()
	remaining = distance_left(t)
	var mouth := remaining - PORTAL
	portal.position.x = mouth
	portal.visible = mouth < 34.0
	end_wall.visible = remaining > 33.0
	if not crash and remaining <= 33.0:
		_platform()
	var energy := (0.25 if dim else 1.0) * (1.0 - warning * 0.95)
	strip.emission_energy_multiplier = 0.11 + 1.7 * energy
	amber.emission_energy_multiplier = 0.4 + 2.2 * energy
	for i in COUNT:
		# Bays are numbered from the destination, so recycling happens well out
		# of sight and no section can run across the platform after the stop.
		var n := i + COUNT * maxi(0,ceili((mouth-43.0-i*LENGTH)/(COUNT*LENGTH)))
		var x := mouth - (n+0.5)*LENGTH
		sections[i].position.x = x
		sections[i].visible = absf(x) < 39.0
		lamps[i].light_energy = (1.0 - smoothstep(9.0,17.0,absf(x))) * 3.2 * energy
		var text := "N  •  %03d" % (n+1)
		for j in 2:
			var plate := plates[i*2+j]
			if plate.text != text:
				plate.text = text

func restore() -> void:
	for item in shifted:
		if is_instance_valid(item.node):
			item.node.position.x = item.x
	for part in hidden:
		if is_instance_valid(part):
			part.show()
	if joined and is_instance_valid(map):
		map._show_zones()
	shifted.clear()
	hidden.clear()
	hide()
