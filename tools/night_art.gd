extends SceneTree
## --source=<Blender export> saves the visual scene; --out=... also exports proof images.
var out := ""
var show: WeaponShow
const DEST := "res://assets/menu/items/"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--source="):
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_file(arg.trim_prefix("--source="), state) != OK:
				quit(1)
				return
			var root3d := doc.generate_scene(state)
			var pack := PackedScene.new()
			if pack.pack(root3d) != OK or ResourceSaver.save(pack, "res://assets/models/nightfall.scn") != OK:
				quit(1)
				return
			root3d.free()
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	if DisplayServer.get_name() == "headless":
		quit()
	else:
		go.call_deferred()

func go() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	show = WeaponShow.new()
	show.size = Vector2(448, 320)
	root.add_child(show)
	await process_frame
	var paths := {"crate":"res://assets/finds/gear_crate.glb", "vest":"res://assets/finds/vest.glb", "ammo":"res://assets/finds/ammo_crate.glb", "supply":"res://assets/finds/grenade_crate.glb"}
	for id: String in Rewards.GEAR:
		paths[id] = Rewards.GEAR[id].get("model","res://assets/models/shop/shop_medkit.glb")
	for id: String in paths:
		var obj := (load(paths[id]) as PackedScene).instantiate() as Node3D
		show.pivot.add_child(obj)
		obj.rotation_degrees = Vector3(0, 61, 0)
		var bounds := show._measure(obj)
		obj.position -= bounds.get_center()
		var width := maxf(bounds.size.z, bounds.size.y * 1.4 + bounds.size.x * 0.39)
		show.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		show.camera.size = width * 0.79
		show.camera.position = Vector3(4, 1.15, 0)
		show.camera.look_at(Vector3.ZERO)
		await snap(id)
		obj.free()
	show.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	show.size = Vector2(480, 224)
	await process_frame
	show.show_weapon("mp7")
	show.manual = true
	await snap("mp7")
	for skin: String in Rewards.SKIN_WEIGHTS:
		for id: String in WeaponSkins.SKINS[skin].get("weapons", Rewards.SKIN_WEAPONS):
			show.show_weapon(id)
			show.manual = true
			WeaponSkins.apply(show.models[id], skin)
			await snap(skin + "_" + id)
	quit()

func snap(id: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var pic := show.stage.get_texture().get_image()
	var box := pic.get_used_rect()
	if box.size.x < 10:
		push_error("Missing image " + id)
		return
	pic = pic.get_region(box.grow(3).intersection(Rect2i(Vector2i.ZERO, pic.get_size())))
	if out != "":
		pic.save_png(out.path_join(id+".png"))
	pic.generate_mipmaps()
	var tex := ImageTexture.create_from_image(pic)
	var result := ResourceSaver.save(tex, DEST+id+".res", ResourceSaver.FLAG_COMPRESS)
	print(id, " ", box, " ", error_string(result))
