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
	game.hive.tokyo_job_wanted=TokyoTasks.CONVOY
	game.start_run()
	await physics_frame
	var p: Survivor = game.player
	var m: HiveMap = game.cabin
	var tasks: TokyoTasks = game.hive.tokyo_tasks

	var c := tasks.convoy
	m.night.erase("tokyo_job")
	for i in [1,2]:
		m.night.tokyo_central=i==2
		var seed_value := 1
		while posmod(hash("s7-incident%d"%seed_value),3)!=i:
			seed_value+=1
		m.night.seed=seed_value
		c.setup()
		verify(c.central==(i==2) and c.incident==i,"route")
		c.phase="drive"
		c.travelled=40.2
		c._place_truck(c.travelled,0)
		p.global_position=c.truck_at()
		c._drive(0.1)
		verify(c.stalled=="road" and c.broken==(i==2),"stop")
		verify(not c.use(p,"tk_fix") and not c.use(p,"tk_road"),"skip")
		p.global_position=c.equipment.global_position
		verify(c.use(p,"tk_road") and not c.use(p,"tk_road"),"equipment")
		var state := c.export()
		c.serviced=false
		c.adopt(state)
		verify(c.serviced and not c.equipment.visible,"adopt")
		p.global_position=c.truck_at()
		if i==2:
			verify(c.use(p,"tk_fix"),"repair")
			c.update(TokyoConvoy.FIX_SECONDS+0.1)
		c._drive(0.1)
		verify(not c.broken and c.stalled!="road","resume")
	print("TOKYO CONVOY faults ",errors)
	quit(1 if errors else 0)
