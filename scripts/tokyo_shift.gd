extends RefCounted
## Host decides actions. Clients get the same layout from the night seed, then
## follow the host's checkpoint, event mask and evacuee positions.
const TITLES := {"bahn":"Letzte Bahn","suche":"Vermisst","strom":"Blackout","rettung":"Evakuierung","system":"Systembruch"}
const SITE := {
	"signal":[Vector3(-4,0,11),"S7 · NORD","Stellwerk entsperren",2.0],
	"cab":[Vector3(-27.9,10,34),"S7 · ZUGSPITZE","Schlüssel aus dem Führerstand nehmen",1.3],
	"tower":[Vector3(6,16,70),"LEITSTELLE","Zugangsschlüssel einlesen",7.0],
	"cctv":[Vector3(-3,10,47),"S7 · DACHSTEG","Kameras durchsuchen",5.0],
	"deck":[Vector3(-12,10,31.45),"S7 · GLEIS","Bahnstrom zuschalten",3.0],
	"fuse":[Vector3(-24.8,0,48),"PACHINKO","Sicherung hinter den Automaten einsetzen",2.5],
	"market":[Vector3(18.1,0,48.6),"YAMASHITA","Ersatzmodul aus dem Lagerfach nehmen",1.8],
	"server":[Vector3(48.5,0,-21.85),"TECH · SERVER","Modul einsetzen und Server hochfahren",12.0],
	"power":[Vector3(48.5,0,-21.85),"TECH · SERVER","Netz synchronisieren",6.0],
	"med":[Vector3(-5,0,18),"VERSORGUNG","Traumaset nehmen",1.5],
	"team":[Vector3(-18,10,34),"S7 · VERLETZTE","Sicherheitsteam versorgen",4.0],
	"safe":[Vector3(-65,0,0),"SCHLEUSE","Schleuse für die Gruppe sichern",3.0]
}
const CHAINS := {"bahn":["signal","cab","tower"],"suche":["cctv","find","safe"],"strom":["fuse","deck","power"],"rettung":["med","team","safe"],"system":["fuse","market","server"]}
const SEARCH := [Vector3(-3,16,70),Vector3(-14,10,34),Vector3(48.5,0,-18)]
const EVENT := ["Streife","Ausbruch","Lieferung","Feuer","Alarm","Störung","Notruf","Netzausfall","Zugschaden","Wartungsfach"]
var mode := ""
var seed_id := 0
var live := false
var events: Array[int] = []
var used := 0
var phase := 0
var actors: Array = []
var route: Array = []
var extras: Array = []
var game: Node3D
var hall: TokyoHall
var director: Node
var next_path := 0.0
var dialogue := -1
var rescue := false
var patrol_found := false

func _reveal_patrol() -> void:
	if not patrol_found and (used & 1):
		patrol_found = true
		game.weapon_finds.patrol(hall.origin+Vector3(16,10,17.5),seed_id)
		game.hud.announce("STREIFENFUNK","Waffenkiste auf dem Dach der Izakaya  ·  Zugang über die Feuertreppe",5)

func setup(owner: Node,room: TokyoHall,job: String,seed_value: int) -> void:
	director = owner
	game = owner.game
	hall = room
	mode = job
	seed_id = seed_value
	live = bool(hash("patient%d"%seed_id)%2)
	if not CHAINS.has(mode):
		return
	for id in CHAINS[mode]:
		var data: Array
		if id == "find":
			var i := posmod(hash("camera%d"%seed_id),SEARCH.size())
			data = [SEARCH[i],["KONTROLLRAUM","S7 · WAGEN","TECH · LOBBY"][i],"Forscher versorgen" if live else "Augen scannen",3.0]
		else:
			data = SITE[id]
		route.append({"id":id,"at":hall.origin+data[0],"label":data[1],"action":data[2],"seconds":data[3]})
	if mode=="suche" and not live:
		route[2] = {"id":"tower","at":hall.origin+Vector3(6,16,70),"label":"LEITSTELLE","action":"Irisprofil bestätigen","seconds":3.0}
	rescue = mode=="rettung" or (mode=="suche" and live)
	if rescue or mode=="suche":
		for i in (2 if mode=="rettung" else 1):
			var person := SoldierVisual.new()
			person.look = "guest_turtleneck" if mode=="suche" else ["viper","scorpion"][i]
			var p: Vector3 = route[1].at + Vector3(1.0*i,0,0)
			person.position = p
			game.add_child(person)
			if not rescue:
				person.rotation.z = PI*0.5
				person.position.y += 0.22
			actors.append({"body":person,"pos":person.position,"path":PackedVector3Array(),"safe":false})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("sim-extra%d"%seed_id)
	var count := rng.randi_range(1,3)
	while events.size()<count:
		var event := rng.randi_range(0,EVENT.size()-1)
		if not events.has(event):
			events.append(event)
	var places := [Vector3(-48,0,1.3),Vector3(-7,0,-27),Vector3(15,10,14),Vector3(4,0,-15),Vector3(28,0,-1),Vector3(-9,0,34),Vector3(-19,10,31),Vector3(4,0,57),Vector3(-14,10,36.8),Vector3(15,16,67.5)]
	for e in events:
		var at: Vector3 = hall.origin+places[e]
		var prop := _case(at,e)
		extras.append({"at":at,"prop":prop,"event":e})

func _case(at: Vector3,e: int) -> Node3D:
	var prop := Node3D.new()
	game.add_child(prop)
	prop.global_position = at
	var b := MeshBatch.new()
	var mats: Dictionary = hall.map.mats
	for k in 2:
		b.box(mats.plate,Vector3(0,0.26+0.36*k,0),Vector3(0.82,0.34,0.48),Color("354348"))
		for s in [-1,1]:
			b.box(mats.metal,Vector3(s*0.29,0.26+0.36*k,0),Vector3(0.065,0.36,0.5),Color("11181c"))
	b.box(mats.neon,Vector3(0,0.76,0),Vector3(0.84,0.032,0.5),Color("ff7c37") if e in [1,3,4,8] else Color("58f2bf"))
	b.commit(prop,"Equipment",false)
	if e==6:
		var body := SoldierVisual.new()
		body.look = "guest_turtleneck"
		body.position.x = 0.85
		prop.add_child(body)
	if e in [3,8]:
		var light := OmniLight3D.new()
		light.position.y = 1.2
		light.omni_range = 5
		light.light_color = Color("ff6727")
		light.light_energy = 3.2
		prop.add_child(light)
		var fire := GPUParticles3D.new()
		var pm := ParticleProcessMaterial.new()
		pm.gravity = Vector3(0,2.4,0)
		pm.direction = Vector3.UP
		pm.spread = 45
		pm.initial_velocity_min = 0.6
		pm.initial_velocity_max = 1.6
		pm.scale_min = 0.3
		pm.scale_max = 1
		var mesh := SphereMesh.new()
		mesh.radius = 0.085
		mesh.height = 0.35
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(2.4,0.45,0.06)
		mesh.material = mat
		fire.amount = 32
		fire.lifetime = 0.8
		fire.draw_pass_1 = mesh
		fire.process_material = pm
		fire.position.y = 0.7
		prop.add_child(fire)
	return prop

# Give the interaction a physical object appropriate to the room.
func furnish(stage: Dictionary,node: Node3D,light: Node3D) -> void:
	var id: String = stage.id
	if id in ["team","find"]:
		return
	var b := MeshBatch.new()
	var m: Dictionary = hall.map.mats
	if id in ["market","med","cab"]:
		for child in node.get_children():
			if child is MeshInstance3D and child!=light:
				child.visible=false
		var tint := Color("a33921") if id=="med" else Color("4a5a58")
		b.box(m.plate,Vector3.UP*0.36,Vector3(0.82,0.68,0.47),tint)
		b.box(m.metal,Vector3.UP*0.73,Vector3(0.84,0.07,0.49),Color("202b2e"))
		for s in [-1,1]:
			b.box(m.metal,Vector3(s*0.32,0.38,0),Vector3(0.046,0.76,0.49),Color("202b2e"))
		if id=="med":
			for size in [Vector3(0.35,0.05,0.093),Vector3(0.093,0.05,0.35)]:
				b.box(m.plain,Vector3.UP*0.78,size,Color.WHITE)
		else:
			b.box(m.neon,Vector3.UP*0.79,Vector3(0.28,0.035,0.16),Color("ffc360"))
			b.box(m.plate,Vector3.UP*0.82,Vector3(0.21,0.035,0.13),Color("122332"))
		light.position.y=0.92
		light.scale=Vector3.ONE*0.32
	elif id=="fuse":
		for child in node.get_children():
			if child is MeshInstance3D and child!=light and child.mesh is QuadMesh:
				child.visible=false
		for s in [-1,1]:
			b.box(m.metal,Vector3(0,1.05,s*0.36),Vector3(0.58,0.65,0.045),Color("656669"))
			for k in 4:
				b.box(m.plate,Vector3(-0.2+0.13*k,1.1,s*0.4),Vector3(0.104,0.35,0.068),Color("e5dfc2"))
				b.box(m.lacquer,Vector3(-0.2+0.13*k,1.04,s*0.46),Vector3(0.08,0.1,0.12),Color("d5461c"))
	else:
		for side in 4:
			var turn := Basis(Vector3.UP,side*PI*0.5)
			for k in 8:
				var width: float = [0.41,0.12,0.33,0.24,0.36,0.21,0.29,0.41][k]
				var tint := Color("58bdc5") if k>0 else Color("fdb839")
				b.box(m.softglow,turn*Vector3(-0.2+width*0.5,1.25-0.042*k,0.365),Vector3(width,0.017 if k==0 else 0.007,0.004),tint,turn)
			for col in 7:
				b.box(m.metal,turn*Vector3(-0.195+col*0.065,0.874,0.42),Vector3(0.051,0.016,0.057),Color("81939a"),turn)
		for k in 6:
			b.box(m.metal,Vector3(0,0.25+k*0.07,0),Vector3(0.72,0.026,0.72),Color("4e5e68"))
		for s in [-1,1]:
			b.box(m.plate,Vector3(0,0.83,s*0.4),Vector3(0.58,0.065,0.19),Color("32444e"))
	b.commit(node,"Fitting",false)

# One low-resolution still per search. Avoid a second continuously rendered world.
var camera_feed: SubViewport
var heat_delay := 0.0
var monitor: TextureRect
func camera_preview(visible: bool) -> void:
	if mode!="suche" or DisplayServer.get_name()=="headless":
		return
	if phase>0:
		if is_instance_valid(camera_feed) and not camera_feed.is_queued_for_deletion():
			camera_feed.get_meta("overlay").queue_free()
			camera_feed.queue_free()
		return
	if is_instance_valid(monitor):
		monitor.visible=visible
		return
	if not visible:
		return
	camera_feed=SubViewport.new()
	camera_feed.size=Vector2i(448,252)
	camera_feed.world_3d=hall.get_world_3d()
	camera_feed.render_target_update_mode=SubViewport.UPDATE_ONCE
	hall.add_child(camera_feed)
	var camera:=Camera3D.new()
	camera_feed.add_child(camera)
	var at: Vector3=route[1].at
	var offset := Vector3(2.9,2.55,0.45) if at.y-hall.origin.y>5 else Vector3(0.65,3.8,2.95)
	camera.position=at+offset
	camera.look_at(at+Vector3.UP*0.85)
	camera.current=true
	monitor=TextureRect.new()
	monitor.texture=camera_feed.get_texture()
	monitor.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	monitor.mouse_filter=Control.MOUSE_FILTER_IGNORE
	monitor.modulate=Color("89e0d4")
	var overlay:=CanvasLayer.new()
	overlay.name="S7Camera"
	overlay.layer=15
	camera_feed.set_meta("overlay",overlay)
	hall.add_child(overlay)
	overlay.add_child(monitor)
	monitor.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	monitor.offset_left=32
	monitor.offset_right=352
	monitor.offset_top=-90
	monitor.offset_bottom=90
	var caption:=Label.new()
	caption.text="◉  HELIX   /   CAM 07     "+route[1].label
	caption.position=Vector2(12,9)
	monitor.add_child(caption)

func clear() -> void:
	if is_instance_valid(camera_feed):
		camera_feed.get_meta("overlay").queue_free()
		camera_feed.queue_free()
	for entry in actors:
		if is_instance_valid(entry.body):
			entry.body.queue_free()
	for extra in extras:
		if is_instance_valid(extra.prop):
			extra.prop.queue_free()
	actors.clear()
	extras.clear()

func ready_for_step(i: int) -> bool:
	return i==phase and (i!=2 or not rescue or arrived()>0)

func arrived() -> int:
	var n := 0
	for person in actors:
		if person.safe:
			n+=1
	return n

func event_at(pos: Vector3) -> Dictionary:
	for item in extras:
		var e: int = item.event
		if used & (1<<e) or pos.distance_to(item.at)>2.35:
			continue
		return {"key":"tk_extra","at":item.at,"text":"[E]  "+["Polizeifunk auslesen","Kammer verriegeln","Lieferung öffnen","Brand löschen","Alarm abschalten","Projektor überbrücken","Verletzten versorgen","Notstrom aktivieren","Wagen sichern","Wartungsfach öffnen"][e]}
	return {}

func take_extra(who: Node3D,pos: Vector3) -> bool:
	var found := event_at(who.global_position)
	if found.is_empty() or pos.distance_to(found.at)>0.3:
		return false
	for item in extras:
		if item.at != found.at:
			continue
		var e: int = item.event
		used |= 1<<e
		item.prop.visible = false
		game.earn_tokens(75)
		if e in [2,9]:
			game.player.resupply(Survivor.ROUND_AMMO)
			game.net.supply_partner()
		game.hud.announce(EVENT[e].to_upper(),"Gesichert  ·  +75 ◈",3.0)
		_reveal_patrol()
		game.sounds.play_sound("clear")
		return true
	return false

func entered() -> void:
	if mode=="bahn":
		director.talk("m2_train")
	game.hud.announce(TITLES[mode],route[0].action+"  ·  "+route[0].label,5.0)

func step_done(index: int) -> void:
	phase = index+1
	if mode=="bahn" and index==0:
		for x in [-28,-23,-17]:
			director._place("mauler",hall.origin+Vector3(x,10,34))
	if mode=="bahn" and index==1:
		game.sounds.play_sound("wave")
		director._place("striker",hall.origin+Vector3(-6,10,31.5))
	if mode=="system" and index==1:
		director.talk("m2_offices")
	if phase==2:
		director._place("stalker" if mode=="strom" else "mauler",hall.origin+Vector3(-6,0,8))
	if phase==3 and rescue:
		game.earn_tokens(125*arrived())
	if phase<3:
		game.hud.announce(route[phase].label,route[phase].action if not (rescue and phase==2) else "Begleitet die Verletzten zur Westschleuse. Bleibt in ihrer Nähe.",5)

func update(delta: float,humans: Array) -> void:
	for item in extras:
		var e: int = item.event
		if used & (1<<e):
			continue
		for p in humans:
			var dist: float = p.global_position.distance_to(item.at)
			if dist<10 and not (used & (1<<(10+e))):
				used |= 1<<(10+e)
				game.hud.announce(EVENT[e].to_upper(),["Polizeifunk am Westtor","Versuchskammer offen","Lieferung auf dem Dachsteg","Feuer auf der Fahrbahn","Autoalarm im Osten","Störung am Bahnsteig","Verletzter am Gleis","Notstrom an der Südtreppe","Brand am Zug","Fach im Leitstand"][e],3)
				if e in [1,4,8]:
					game.sounds.play_at("wave",item.at,1.0)
					director._place("stalker" if e==1 else "striker",item.at+Vector3(-3,0,0))
	if phase!=2 or not rescue:
		return
	next_path-=delta
	for a in actors:
		if a.safe:
			continue
		var nearest: Node3D
		var radius := 14.0
		for p in humans:
			var d: float = p.global_position.distance_to(a.pos)
			if not p.down and d<radius:
				nearest = p
				radius = d
		if nearest==null:
			continue
		if a.pos.distance_to(route[2].at)<4.0:
			a.safe = true
			continue
		if next_path<=0:
			a.path = hall.map.path_between(a.pos,nearest.global_position)
		while not a.path.is_empty() and a.path[0].distance_to(a.pos)<0.28:
			a.path.remove_at(0)
		if not a.path.is_empty() and radius>1.45:
			a.pos = a.pos.move_toward(a.path[0],delta*3.65)
	if next_path<=0:
		next_path = 0.75

var finished := false

func finish() -> void:
	if finished:
		return
	finished = true
	camera_preview(false)
	for item in extras:
		item.prop.visible = false
	for a in actors:
		a.body.visible = false
	hall.night_fx.set_fault(2,false)

func present(delta: float) -> void:
	for a in actors:
		if not rescue:
			continue
		var body: SoldierVisual = a.body
		var diff: Vector3 = a.pos-body.global_position
		var v := diff.limit_length(delta*4.5)
		body.global_position+=v
		if v.length_squared()>0.00001:
			body.rotation.y = lerp_angle(body.rotation.y,atan2(-v.x,-v.z),minf(delta*11,1))
		body.animate(delta,v/maxf(delta,0.001),false,false)
	heat_delay = maxf(0,heat_delay-delta)
	for item in extras:
		item.prop.visible = not (used & (1<<int(item.event)))
		if item.prop.visible and item.event in [3,8] and heat_delay<=0 and not game.player.down and game.player.global_position.distance_to(item.at)<1.25:
			heat_delay=0.8
			game.player.receive_damage(5.0,item.at,"fire")
	var blackout := (mode=="strom" and phase<2) or (events.has(7) and phase==1 and not (used & (1<<7)))
	var fault := mini(2,phase)
	if (used & (1<<15)) and not (used & (1<<5)):
		fault = 2
	hall.night_fx.set_fault(fault,blackout)
	if dialogue!=phase and game.hud!=null and game.hud.radio_left<=0.0:
		dialogue=phase
		if phase==1:
			game.hud.radio("COLEMAN   /   Seht ihr die Fenster über der Straße? Da oben beobachtet uns jemand.",4.5)
		elif phase==2:
			game.hud.radio("HELIX   /   Projektionsfehler. Personal zur Westschleuse. Wiederhole …",4.0)

func snapshot() -> Dictionary:
	var people := []
	for a in actors:
		people.append([a.pos,a.safe])
	return {"phase":phase,"used":used,"people":people}

func adopt(data: Dictionary) -> void:
	if data.is_empty():
		return
	phase = int(data.phase)
	used = int(data.used)
	_reveal_patrol()
	for i in mini(actors.size(),data.people.size()):
		actors[i].pos=data.people[i][0]
		actors[i].safe=data.people[i][1]
