extends Node3D
## Cosmetic patrols. Stay on one clear lane in each corridor, without
## blocking the squad or influencing the host's spawns or navigation.
const LANES := ["checkpoint","spine","lab_corridor"]
var game: Node3D
var bots: Array[Dictionary] = []
var cleaned := 0

func setup(world: Node3D, map: HiveMap) -> void:
	game = world
	for room in map.rooms:
		if room.id not in LANES:
			continue
		var grid: AStarGrid2D = map.navigation[room.level]
		var rect: Rect2 = room.inner
		var best := Vector2.ZERO
		var x := 0.0
		# Choose the longest unbroken strip, leaving space at both ends.
		for lane in [-1.0,1.0,-0.5,0.5,0.0]:
			var column := roundi((rect.get_center().x+lane)/CabinMap.CELL)
			var start := ceili((rect.position.y+1.5)/CabinMap.CELL)
			for row in range(start,floori((rect.end.y-1.5)/CabinMap.CELL)+1):
				var free := true
				for dx in [-1,0,1]:
					var cell := Vector2i(column+dx,row)
					if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
						free = false
						break
				if not free:
					start = row+1
				elif (row-start)*CabinMap.CELL > best.y-best.x:
					x = column*CabinMap.CELL
					best = Vector2(start,row)*CabinMap.CELL
		if best.y-best.x < 3.0:
			continue
		var unit := _build(bots.size()+1)
		var base := Vector3(x,room.y,best.y)
		unit.root.position = base
		unit.lane = best
		unit.speed = 0.0
		unit.direction = -1
		unit.turn = 0.0
		unit.scrub_left = 0.0
		unit.next = 0.0
		unit.dirty = false
		unit.room = room.id
		unit.root.hide()
		bots.append(unit)

func _build(index: int) -> Dictionary:
	var bot := Node3D.new()
	bot.name = "HelixCare%02d"%index
	add_child(bot)
	var batch := MeshBatch.new()
	var coat := StandardMaterial3D.new()
	coat.vertex_color_use_as_albedo = true
	coat.vertex_color_is_srgb = true
	coat.roughness = 0.51
	coat.metallic = 0.22
	var rubber := Color("1b2328")
	var ivory := Color("b9c3bf")
	var trim := Color("df8536")
	var inlet := Color("415159")
	var led := StandardMaterial3D.new()
	led.emission_enabled = true
	led.emission = Color("57eeeb")
	led.emission_energy_multiplier = 2.8
	led.albedo_color = led.emission
	for piece in [[0.037,0.29,0.316,0.05,rubber],[0.087,0.316,0.32,0.07,inlet],[0.157,0.326,0.326,0.035,rubber],[0.192,0.319,0.319,0.017,trim],[0.209,0.317,0.29,0.11,ivory],[0.319,0.29,0.26,0.019,ivory]]:
		batch.cylinder(coat,Vector3.UP*piece[0],piece[1],piece[2],piece[3],piece[4],40)
	batch.cylinder(coat,Vector3(0,0.337,0.056),0.175,0.164,0.014,inlet,32)
	batch.cylinder(coat,Vector3(0,0.351,0.056),0.157,0.15,0.012,ivory,32)
	for i in 7:
		batch.box(coat,Vector3((i-3)*0.024,0.365,0.06),Vector3(0.012,0.005,0.11),inlet)
	batch.box(coat,Vector3(0,0.26,-0.29),Vector3(0.243,0.077,0.056),rubber)
	batch.box(led,Vector3(0,0.263,-0.321),Vector3(0.135,0.009,0.006))
	batch.cylinder(coat,Vector3(0,0.33,-0.16),0.074,0.065,0.052,rubber,24)
	batch.cylinder(led,Vector3(0,0.382,-0.16),0.064,0.064,0.008,Color.WHITE,24)
	batch.cylinder(coat,Vector3(0,0.39,-0.16),0.067,0.06,0.017,ivory,24)
	var rotors: Array[Node3D] = []
	for side in [-1,1]:
		batch.cylinder(coat,Vector3(side*0.215,0.069,0.03),0.069,0.069,0.051,rubber,18,Basis(Vector3.BACK,-side*PI/2))
		var brush := Node3D.new()
		bot.add_child(brush)
		brush.position = Vector3(side*0.199,0.022,-0.205)
		rotors.append(brush)
		var bristles := MeshBatch.new()
		for i in 12:
			var spin := Basis(Vector3.UP,TAU*i/12)
			bristles.box(coat,spin*Vector3(0.083,0,0),Vector3(0.144,0.03,0.028),inlet if i%3 else trim,spin*Basis(Vector3.UP,0.32))
		bristles.commit(brush,"Brush",false)
	batch.commit(bot,"Chassis")
	var label := Label3D.new()
	label.text = "H E L I X   /   C-%02d"%index
	label.pixel_size = 0.00072
	label.font_size = 30
	label.outline_size = 0
	label.modulate = rubber
	label.position = Vector3(0,0.227,-0.32)
	bot.add_child(label)
	label.rotation.y = PI
	var hum := AudioStreamPlayer3D.new()
	var sample := load("res://assets/sounds/hive_hum.wav").duplicate() as AudioStreamWAV
	sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sample.loop_end = int(sample.get_length()*sample.mix_rate)
	hum.stream = sample
	hum.volume_db = -17
	hum.max_distance = 9
	hum.unit_size = 2
	hum.pitch_scale = 1.65
	if AudioServer.get_bus_index("Field") >= 0:
		hum.bus = "Field"
	bot.add_child(hum)
	return {"root":bot,"brushes":rotors,"led":led,"hum":hum}

func tick(delta: float) -> void:
	if not is_inside_tree() or not game.player.is_inside_tree():
		return
	var ear: Vector3 = game.player.global_position
	for bot in bots:
		var robot: Node3D = bot.root
		var lane: Vector2 = bot.lane
		var nearest := Vector3(robot.position.x,robot.position.y,clampf(ear.z,lane.x,lane.y))
		robot.visible = ear.distance_squared_to(nearest) < 55.0*55.0
		if not robot.visible:
			if bot.hum.playing:
				bot.hum.stop()
			continue
		_drive(bot,delta)
		var gap := robot.position.distance_squared_to(ear)
		if gap > 900 or game.sounds.hush:
			if bot.hum.playing:
				bot.hum.stop()
		elif not bot.hum.playing:
			bot.hum.play()
		if gap > 900:
			continue
		if not bot.dirty and gap <= 14*14:
			bot.dirty = true
			# Leave the stains spread out even if first seen at a turning point.
			var start := clampf(robot.position.z+bot.direction*1.98,lane.x+0.93,lane.y-0.93)
			for i in 6:
				var p := robot.position
				p.x += sin(i*1.72)*0.32
				p.z = start+(i-2.5)*0.37
				game.fx.blood_mark(p,0.5+0.12*(i%3),Vector3.UP,"pool")
		bot.next -= delta
		if bot.next <= 0.0:
			bot.next = 0.15
			if _scrub(robot.position):
				bot.scrub_left = 0.48
		var scrubbing: bool = bot.scrub_left > 0.0
		var spin := delta*(15.0 if scrubbing else 9.0)
		bot.brushes[0].rotation.y += spin
		bot.brushes[1].rotation.y -= spin
		var light := Color("ff922c") if scrubbing else Color("57eeeb")
		if bot.led.emission != light:
			bot.led.emission = light
			bot.led.albedo_color = light
		bot.hum.pitch_scale = move_toward(bot.hum.pitch_scale,1.95 if scrubbing else 1.65,delta*1.6)

func _drive(bot: Dictionary, delta: float) -> void:
	var robot: Node3D = bot.root
	bot.scrub_left = maxf(0.0,bot.scrub_left-delta)
	if bot.turn > 0.0:
		bot.turn = maxf(0.0,bot.turn-delta)
		robot.rotation.y = (PI if bot.direction > 0 else 0.0)+PI*(1.0-smoothstep(0.0,1.25,bot.turn))
		if bot.turn == 0.0:
			bot.direction *= -1
		return
	var end_z: float = bot.lane.x if bot.direction < 0 else bot.lane.y
	var remaining := absf(robot.position.z-end_z)
	var cruise := 0.42 if bot.scrub_left > 0.0 else 0.82
	bot.speed = move_toward(bot.speed,minf(cruise,sqrt(2.4*remaining)),delta*1.2)
	robot.position.z = move_toward(robot.position.z,end_z,bot.speed*delta)
	if absf(robot.position.z-end_z) < 0.001:
		robot.position.z = end_z
		bot.speed = 0.0
		bot.turn = 1.25

func _scrub(at: Vector3) -> bool:
	var found := false
	for i in range(game.fx.decals.size()-1,-1,-1):
		var mark: Decal = game.fx.decals[i]
		if not is_instance_valid(mark) or not mark.has_meta("washable") or mark.global_basis.y.y<0.98:
			continue
		if mark.global_position.distance_squared_to(at)>0.21:
			continue
		found = true
		mark.modulate.a *= 0.41
		if mark.modulate.a < 0.09:
			game.fx.decals.remove_at(i)
			mark.queue_free()
			cleaned += 1
	return found
