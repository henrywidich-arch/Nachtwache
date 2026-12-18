extends SceneTree
# Source files are the two animated, textured GLBs from Meshy.
func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0].trim_prefix("--out=")
	var avatar: Node3D
	var clips := AnimationLibrary.new()
	for id in ["march", "brace"]:
		var doc := GLTFDocument.new()
		var data := GLTFState.new()
		assert(doc.append_from_file(dir.path_join(id+"Anim.glb"), data) == OK)
		var scene := doc.generate_scene(data, 48)
		var ap: AnimationPlayer = scene.find_children("*","AnimationPlayer")[0]
		var clip := ap.get_animation(ap.get_animation_list()[0])
		print(id,clip.length)
		for i in clip.get_track_count():
			if clip.track_get_type(i) == Animation.TYPE_POSITION_3D and str(clip.track_get_path(i)).ends_with("Hips"):
				for j in clip.track_get_key_count(i):
					var v: Vector3 = clip.track_get_key_value(i,j)
					clip.track_set_key_value(i,j,Vector3(0,v.y,0))
		clips.add_animation(id,clip)
		if id == "march":
			# End on the next planted step and ease the seam into frame zero.
			clip.length = 2.73
			for i in clip.get_track_count():
				while clip.track_get_key_count(i) > 1 and clip.track_get_key_time(i,clip.track_get_key_count(i)-1) > 2.49:
					clip.track_remove_key(i,clip.track_get_key_count(i)-1)
				clip.track_insert_key(i,clip.length,clip.track_get_key_value(i,0))
			clip.loop_mode = Animation.LOOP_LINEAR
			ap.remove_animation_library("")
			avatar = scene
			ap.add_animation_library("",clips)
		else:
			scene.free()
	var packed := PackedScene.new()
	var result := packed.pack(avatar)
	if result == OK:
		result = ResourceSaver.save(packed,dir.path_join("bastion.scn"),ResourceSaver.FLAG_COMPRESS)
	avatar.free()
	quit(result)
