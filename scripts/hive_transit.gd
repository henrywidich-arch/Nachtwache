extends Node3D
## Presentation only. Both clients read the mission clock and the active car.
const Echo = preload("res://scripts/night_echo.gd")
const DEEP := preload("res://assets/sounds/hive_deep.wav")
const HISS := preload("res://assets/sounds/hive_hiss.wav")
const RATTLE := preload("res://assets/sounds/hive_way_rattle_2.wav")
const RUSH := preload("res://assets/sounds/hive_gust.wav")
static var wheels: AudioStreamWAV
var emergency := StandardMaterial3D.new()
var signs: Array[Label3D] = []
var bands: Array[OmniLight3D] = []
var tunnel := preload("res://scripts/rail_tunnel.gd").new()
var screens := StandardMaterial3D.new()
var panels: Array[Node3D] = []
var car: HiveMap
var shade: Node3D
var previous := -0.01
var rail: AudioStreamPlayer3D
var wind: AudioStreamPlayer3D
var motor: AudioStreamPlayer3D
var chosen := false
var lit := true
var crash := false
var hush := false
var saved: Array[Dictionary] = []

# Paired wheel impacts, sprung carriage resonance and short metallic tails.
static func prepare() -> void:
	if wheels != null:
		return
	var bytes := PackedByteArray()
	bytes.resize(48000)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1903
	var low := 0.0
	for i in 24000:
		var t := i / 16000.0
		var noise := rng.randf_range(-1,1)
		low = lerpf(low,noise,0.11)
		var sample := 0.16 * low + 0.046 * sin(TAU*48*t) + 0.025 * sin(TAU*82*t)
		for hit in [0.0,0.115,0.71,0.83]:
			var x := fposmod(t - float(hit),1.5)
			if x < 0.42:
				sample += (sin(TAU*78*x)*0.43 + sin(TAU*166*x)*0.18 + low*0.56)*exp(-x*16)
				sample += (noise*0.34 + sin(TAU*917*x)*0.11)*exp(-x*72)
		bytes.encode_s16(i*2, int(clampf(sample,-1,1)*31000))
	wheels = AudioStreamWAV.new()
	wheels.format = AudioStreamWAV.FORMAT_16_BITS
	wheels.mix_rate = 16000
	wheels.data = bytes

func start(map: HiveMap, centre: Vector3, derailed: bool, lights: bool, muted: bool) -> void:
	car = map
	crash = derailed
	lit = lights
	hush = muted
	global_position = centre
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("10161a")
	dark.metallic = 0.55
	dark.roughness = 0.78
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color("93652c")
	emergency.emission_enabled = true
	emergency.emission = Color("ff4318")
	emergency.albedo_color = Color("3b1007")
	emergency.emission_energy_multiplier = 0.0
	for side in [-1,1]:
		for half in [-1,1]:
			_box(self,Vector3(half * 3.95,2.01,side * 1.77),Vector3(5.3,0.042,0.085),emergency)
		var panel := Node3D.new()
		add_child(panel)
		panels.append(panel)
		panel.position = Vector3(0,2.435,1.43*side)
		if side > 0:
			panel.rotation.y = PI
		_box(panel,Vector3.ZERO,Vector3(2.28,0.32,0.075),dark)
		_box(panel,Vector3(0,-0.139,0.042),Vector3(2.19,0.01,0.01),trim)
		var sign_text := Label3D.new()
		panel.add_child(sign_text)
		sign_text.pixel_size = 0.0026
		sign_text.font_size = 52
		sign_text.outline_size = 1
		sign_text.position.z = 0.046
		signs.append(sign_text)
		var strip := OmniLight3D.new()
		add_child(strip)
		strip.position = Vector3(3.0*side,2.32,0)
		strip.omni_range = 5.3
		strip.light_energy = 0
		bands.append(strip)
	# Tint only the glass through the handover between the two identical cars.
	screens.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	screens.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screens.albedo_color = Color(0.002,0.004,0.006,0)
	for side in [-1,1]:
		_box(self,Vector3(0,1.5,side*1.905),Vector3(13.78,1.04,0.006),screens)
		_box(self,Vector3(side*6.9,1.5,0),Vector3(0.006,1.04,3.8),screens)
	add_child(tunnel)
	tunnel.build(map,not lights)
	shade = Echo.shade(self)
	shade.hide()
	if not hush:
		prepare()
		rail = Echo.sound(self,wheels,centre + Vector3(0,-0.8,0),-16,0.6,true)
		wind = Echo.sound(self,RUSH,centre + Vector3(3,1,0),-24,0.8,true)
		motor = Echo.sound(self,DEEP,centre + Vector3(-2,-0.5,0),-15,0.8,true)

func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	part.position = at

func _cue(t: float, when: float, sample: AudioStream, at: Vector3, volume: float, pitch: float) -> void:
	if not hush and previous < when and when <= t and t - when < 0.55:
		Echo.sound(self, sample, global_position + at, volume, pitch)

func advance(t: float, viewer: Camera3D) -> void:
	var fast := smoothstep(0.3,4.6,t)
	var braking := 0.0 if crash else smoothstep(10.3,14.95,t)
	var speed := fast * (1.0 - braking)
	var outage := smoothstep(5.35,5.95,t) * (1.0 - smoothstep(7.5,8.35,t))
	var danger := smoothstep(7.95,9.45,t) if crash else 0.0
	var warning := maxf(outage,danger)
	emergency.emission_energy_multiplier = 3.7 * warning
	var destination := "HUB" if car.night.get("hub",false) else "TERMINAL B"
	var message := "HELIX    /    " + destination
	if t < 1.65:
		message = "TÜREN VERRIEGELT"
	elif danger > 0.2:
		message = "NOTBREMSUNG"
	elif outage > 0.45:
		message = "HALT    /    HOF 19"
	elif braking > 0.15:
		message = "ANKUNFT    /    " + destination
	for sign_text in signs:
		sign_text.text = message
		sign_text.modulate = Color("ffc766").lerp(Color("ff4a30"),warning)
	for strip in bands:
		strip.light_color = Color("6bafff").lerp(Color("ff3214"),warning)
		strip.light_energy = 0.42 + 2.45 * warning + 0.55 * braking
	if car.riding:
		if saved.is_empty():
			for lamp: Node3D in car.ride_set:
				saved.append({"node":lamp, "visible":lamp.visible})
		car.ride_speed = speed * 25.0
		for item in saved:
			item.node.visible = false
		tunnel.advance(t,warning,crash)
	screens.albedo_color.a = smoothstep(1.0,1.57,t) * (1.0 - smoothstep(1.78,2.4,t))
	var settle := 0.0 if crash else smoothstep(13.65,14.95,t)
	for panel in panels:
		panel.position.y = 2.435 + 0.36 * settle
	for light in bands:
		light.light_energy *= 1.0 - settle
	if not hush:
		rail.pitch_scale = 0.46 + speed * 1.13
		rail.volume_db = -26 + speed * 16 - outage * 10
		motor.pitch_scale = 0.56 + speed * 0.85
		motor.volume_db = -17 + speed * 7 - outage * 12
		wind.volume_db = -32 + speed * 17 - outage * 12
		var quiet := 28.0 * settle
		rail.volume_db -= quiet
		wind.volume_db -= quiet
		motor.volume_db -= quiet
	_cue(t,0.42,HISS,Vector3(0,0.3,1.5),-9,0.76)
	_cue(t,1.15,RATTLE,Vector3(-3,0,0),-6,0.83)
	_cue(t,4.7,RATTLE,Vector3(4,2,0),-10,1.13)
	_cue(t,5.96,Echo.KNOCK,Vector3(2,1.6,-1.9),-3,0.79)
	_cue(t,6.83,Echo.KNOCK,Vector3(-2,1.6,1.9),-6,0.63)
	if crash:
		_cue(t,8.18,HISS,Vector3(3,0,0),-4,1.24)
		_cue(t,8.84,RATTLE,Vector3(1,2.5,0),-2,0.61)
	else:
		_cue(t,11.8,HISS,Vector3(3,0,0),-6,0.68)
		_cue(t,14.26,RATTLE,Vector3(-2,0,0),-6,0.68)
	# For one second a passenger keeps pace on the wrong side of the glass.
	if not chosen and t > 6.05 and viewer != null:
		chosen = true
		var local := to_local(viewer.global_position)
		var direction := -viewer.global_basis.z
		var side := 1 if direction.z > 0 else -1
		var x := local.x + direction.x * clampf(absf((2.28 * side - local.z) / maxf(0.25,absf(direction.z))), 0.3, 5.5)
		var pane := clampi(roundi((absf(x)-2.17)/1.93),0,2)
		shade.position = Vector3((2.17+1.93*pane) * (1 if x >= 0 else -1),0,side*2.28)
		shade.rotation.y = PI if side > 0 else 0.0
	shade.visible = chosen and t < 7.38 and car.riding
	previous = maxf(previous,t)

func finish() -> void:
	tunnel.restore()
	for item in saved:
		if is_instance_valid(item.node):
			item.node.visible = item.visible
	hide()
	queue_free()
