extends SceneTree
## Close, evenly lit pictures of the farm's furniture and props (no fog, no rain).
## Run with tools/godot_bg.ps1 -Render:
##   -s res://tools/prop_shots.gd -- --out=<folder> [--shots=a,b]
const U := 3.3
const VIEWS := {
	"piano": [Vector3(8.0, 1.6, 0.4), Vector3(5.6, 0.7, -0.8)],
	"clock": [Vector3(6.9, 1.6, -0.6), Vector3(6.4, 1.1, -2.6)],
	"bookshelf": [Vector3(7.6, 1.6, 7.6), Vector3(5.3, 1.1, 7.0)],
	"fireplace": [Vector3(9.9, 1.6, 5.6), Vector3(12.5, 1.2, 5.1)],
	"lounge_sofa": [Vector3(9.8, 1.6, 4.3), Vector3(10.4, 0.5, 1.9)],
	"kitchen_counter": [Vector3(-9.0, 1.7, -6.2), Vector3(-9.4, 0.9, -8.6)],
	"fridge": [Vector3(-6.2, 1.6, -6.2), Vector3(-5.8, 0.9, -8.5)],
	"island": [Vector3(-7.0, 1.7, -3.2), Vector3(-8.8, 1.1, -5.0)],
	"dining": [Vector3(-7.2, 1.7, 2.2), Vector3(-9.8, 0.6, 5.0)],
	"china": [Vector3(-7.6, 1.6, 7.0), Vector3(-5.4, 1.0, 7.2)],
	"dining_shelf": [Vector3(-11.6, 1.6, 1.4), Vector3(-12.0, 1.0, -0.7)],
	"radio": [Vector3(-2.8, 1.6, -0.2), Vector3(-4.5, 0.9, -0.9)],
	"coat_rack": [Vector3(-1.6, 1.6, 6.8), Vector3(-2.35, 1.0, 8.55)],
	"hall_crates": [Vector3(1.9, 1.6, 8.3), Vector3(4.3, 0.6, 7.6)],
	"hall_barrels": [Vector3(3.0, 1.6, -2.4), Vector3(4.4, 0.5, -0.8)],
	"supply_shelf": [Vector3(7.8, 1.6, -6.6), Vector3(7.0, 1.0, -8.6)],
	"wardrobe": [Vector3(0.8, 1.6, -5.6), Vector3(0, 1.0, -3.4)],
	"bed": [Vector3(-9.8, U + 1.7, -2.9), Vector3(-11.7, U + 0.4, -1.75)],
	"bed_master": [Vector3(8.4, U + 1.7, 4.6), Vector3(6.1, U + 0.5, 6.2)],
	"dresser": [Vector3(8.8, U + 1.6, 6.9), Vector3(8.8, U + 0.5, 8.55)],
	"ammo_boxes": [Vector3(-7.4, U + 1.7, 4.4), Vector3(-8.6, U + 0.7, 5.6)],
	"garage_chest": [Vector3(-30.5, 1.6, -23.4), Vector3(-31.6, 0.9, -25.6)],
	"gas_bottles": [Vector3(-28.0, 1.6, -23.6), Vector3(-27.5, 0.7, -25.6)],
	"engine_hoist": [Vector3(-32.4, 1.6, -20.0), Vector3(-34.5, 1.2, -21.2)],
	"wheelbarrow": [Vector3(28.2, 1.6, -18.6), Vector3(26.0, 0.4, -17.4)],
	"milk_cans": [Vector3(28.3, 1.6, -25.4), Vector3(26.6, 0.4, -26.4)],
	"saddle": [Vector3(32.2, 1.9, -18.0), Vector3(32.4, 1.3, -20.0)],
	"stove": [Vector3(-28.6, 1.6, 21.4), Vector3(-26.6, 0.8, 20.6)],
	"shed": [Vector3(27.6, 1.6, 22.6), Vector3(27.2, 0.9, 25.3)],
	"shed_tools": [Vector3(27.6, 1.5, 24.0), Vector3(29.4, 0.9, 23.1)],
	"stump_axe": [Vector3(22.4, 1.5, 18.9), Vector3(24.0, 0.5, 20.4)],
	"well": [Vector3(-15.8, 1.7, 16.0), Vector3(-19.0, 1.1, 13.0)],
	"outhouse": [Vector3(-21.4, 1.7, -1.8), Vector3(-24.5, 1.1, -4.0)],
	"scarecrow": [Vector3(15.6, 1.6, 34.6), Vector3(17.5, 1.2, 37.2)],
	"trough": [Vector3(37.2, 1.7, -0.8), Vector3(39.6, 0.3, 1.0)],
	"round_bale": [Vector3(33.0, 1.6, 2.4), Vector3(35.2, 0.7, 5.0)],
	"cart": [Vector3(6.8, 1.7, 25.6), Vector3(10.0, 0.7, 28.5)],
	"doghouse": [Vector3(6.9, 1.5, 12.6), Vector3(8.8, 0.5, 9.8)],
	"trailer": [Vector3(3.6, 1.9, -17.4), Vector3(6.2, 1.0, -21.2)],
	"pickup": [Vector3(6.8, 1.7, 24.2), Vector3(2.8, 0.8, 28.0)],
	"pickup_front": [Vector3(1.4, 1.3, 23.0), Vector3(2.4, 0.8, 26.5)],
	"sacks": [Vector3(28.6, 1.6, -23.6), Vector3(26.4, 0.4, -24.4)],
	"guest_wardrobe": [Vector3(-31.2, 1.6, 22.0), Vector3(-33.6, 1.0, 21.2)],
	"kitchen_shelf": [Vector3(-10.4, 1.6, -3.6), Vector3(-11.9, 1.0, -1.3)],
	"f_bobblehead": [Vector3(-3.3, 1.35, -0.2), Vector3(-4.28, 1.0, -0.5)],
	"f_wizard": [Vector3(-8.2, 1.5, -3.6), Vector3(-8.75, 1.1, -4.72)],
	"f_doll": [Vector3(10.7, 1.3, 3.5), Vector3(10.42, 0.65, 2.0)],
	"f_book": [Vector3(6.5, 1.7, -0.8), Vector3(5.27, 1.6, -1.0)],
	"f_purple": [Vector3(8.9, U + 1.6, 7.3), Vector3(9.0, U + 1.1, 8.58)],
	"woodpile": [Vector3(-16.8, 1.6, 6.0), Vector3(-14.0, 0.5, 8.4)]
}

const DARK := ["wheelbarrow", "milk_cans", "saddle", "shed", "shed_tools", "stump_axe", "well", "outhouse", "scarecrow", "trough", "round_bale", "cart", "doghouse", "trailer", "pickup", "woodpile"]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var folder := "user://"
	var wanted: Array = VIEWS.keys()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		elif arg.begins_with("--shots="):
			wanted = Array(arg.trim_prefix("--shots=").split(","))
	var map: Node3D = load("res://scripts/cabin.gd").new()
	root.add_child(map)
	var camera := Camera3D.new()
	camera.fov = 62
	camera.near = 0.05
	root.add_child(camera)
	camera.current = true
	var lamp := OmniLight3D.new()
	lamp.omni_range = 14
	lamp.light_energy = 1.6
	lamp.position = Vector3(0.4, 0.5, 0)
	camera.add_child(lamp)
	for i in range(40):
		await process_frame
	var env: Environment = map.environment
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	env.ambient_light_energy = 2.0
	map.rain.visible = false
	for name in wanted:
		camera.position = VIEWS[name][0]
		camera.look_at(VIEWS[name][1])
		# Out in the yard and in the dark sheds there is nothing but the moon.
		lamp.light_energy = 9.0 if name in DARK else 1.6
		env.ambient_light_energy = 7.0 if name in DARK else 2.0
		for i in range(16):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(folder.path_join(name + ".jpg"), 0.88)
	print("SHOTS_COMPLETE")
	quit()
