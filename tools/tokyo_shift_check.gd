extends SceneTree
var errors := 0
func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool,msg: String) -> void:
	if not ok:
		print("FAIL ",msg)
		errors+=1

func run() -> void:
	var game: Node3D = load("res://scenes/main.tscn").instantiate()
	game.check_mode = true
	root.add_child(game)
	await process_frame
	game.profile.stored=false
	game.profile.mission=2
	game.hive.resume_at="terminal"
	game.hive.tokyo_wanted=1
	game.hive.tokyo_job_wanted="system"
	game.start_run()
	await physics_frame
	var p: Survivor = game.player
	var m: HiveMap = game.cabin
	var tasks: TokyoTasks = game.hive.tokyo_tasks
	DirAccess.make_dir_recursive_absolute("res://tools/ui_review/tokyo_new")
	var bay: Vector3 = m.tokyo.origin+Vector3(15,16,67.5)
	var aisle := m.path_between(m.points.tokyo_lock,bay)
	verify(aisle.size()>1 and aisle[-1].distance_to(bay)<1.9,"maintenance bay")
	var searched := false
	for job in ["system","bahn","strom","suche","rettung","suche"]:
		m.night.tokyo_job=job
		m.night.seed=int(m.night.get("seed",0))+1
		if job=="suche":
			while bool(hash("patient%d"%int(m.night.seed))%2)!=searched:
				m.night.seed+=1
			searched=true
		tasks.setup()
		var s := tasks.shift
		var src: Vector3 = m.points.tokyo_lock
		p.global_position = m.points.tokyo_start
		tasks.update(0.01)
		tasks.display(0.01)
		verify(tasks.told and tasks.markers().size()==1,job+" announced")
		verify(not tasks.use(p,"tk_term",tasks.terminals[2].at),job+" skip")
		for t in tasks.terminals:
			var way := m.path_between(src,t.at)
			verify(way.size()>1 and way[-1].distance_to(t.at)<1.9,job+" path "+t.id+" "+str(way.size()))
			src=t.at
			if s.rescue and s.phase==2:
				var ticks := 0
				while s.arrived()==0 and ticks<1300:
					p.global_position=way[mini(way.size()-1,int(ticks*0.52))]
					tasks.update(0.1)
					tasks.display(0.1)
					ticks+=1
				verify(s.arrived()>0,job+" escort "+str(s.actors[0].pos-m.tokyo.origin))
			p.global_position=t.at+Vector3(0,0.05,1.7)
			p.rotation.y=0
			verify(tasks.prompt()!="" and tasks.use(p,"tk_term",t.at),job+" use "+t.id)
			tasks.update(0.2)
			if t.id=="cctv" and DisplayServer.get_name()!="headless":
				tasks.display(0.1)
				for k in 6:
					await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://tools/ui_review/tokyo_new/kamera.png")
			var progress: float = t.progress
			p.global_position+=Vector3(15,0,0)
			tasks.update(0.5)
			verify(t.progress==progress,job+" pause")
			p.global_position=t.at
			tasks.update(17.0)
			tasks.display(0.05)
			verify(t.state=="done",job+" complete "+t.id)
			var state := tasks.export()
			s.phase = 0
			tasks.adopt(state)
			verify(s.phase==int(state.shift.phase),job+" adopt")
		if s.extras.size()>0:
			var pt: Vector3 = s.extras[0].at
			p.global_position=pt
			verify(tasks.use(p,"tk_extra",pt) and not tasks.use(p,"tk_extra",pt),job+" one-time extra")
		p.global_position=tasks.core.at
		verify(tasks.use(p,"tk_core",tasks.core.at) and not tasks.pending(),job+" extraction")
		print("TASK ",job," phases ",s.phase," saved ",s.arrived())
	var s7 := tasks.shift
	s7.used |= 1
	s7._reveal_patrol()
	s7._reveal_patrol()
	var crates: WeaponFinds = game.weapon_finds
	verify(crates.pending.size()==1 and not crates.pending[0].has("adler"),"police crate")
	if not crates.pending.is_empty():
		crates.armoury(p.global_position)
		verify(crates.pending.size()==2 and crates.pending[0].has("adler"),"armoury priority")
		crates._take("adler")
		verify(crates.crate.global_position.distance_to(m.tokyo.origin+Vector3(16,10,17.5))<0.1,"patrol roof")
	print("TOKYO SHIFT faults ",errors)
	quit(1 if errors else 0)
