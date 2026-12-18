extends "res://scripts/appenweier_map.gd"
## North-up survey in ETRS89 / UTM 32N. Separate planner file from the rotated
## hand-built street. Rendering and collisions sample the same 2 m lattice.
const DATA_GRID := "res://data/appenweier_terrain.dat"
const INFO := "res://data/appenweier_terrain.json"
const BLOCK := 256
const WINDOW := 320
var heights := PackedFloat32Array()
var row_size: int
var surface: ShaderMaterial
var streets: Image
var outlines := true
var survey: Dictionary
var district: Node3D
var signs: Array[Label3D] = []

func _ready() -> void:
	var began := Time.get_ticks_msec()
	survey = JSON.parse_string(FileAccess.get_file_as_string(INFO))
	var rect: Array = survey.bounds
	map_bounds = Rect2(rect[0],rect[1],rect[2],rect[3])
	_begin_build()
	_build_environment()
	_build_styles()
	ground = _floor("ground","APPENWEIER · GELÄNDE",0,map_bounds)
	_begin_zone("town","out")
	_room("town",ground,map_bounds,0,"none",{"outdoor":true})
	_end_zone()
	_commit()
	_load_ground()
	var fit: Dictionary = survey.block
	district = preload("res://scripts/appenweier_block.gd").new()
	district.name = "SanderStrasse"
	district.alignment = fit
	district.position = Vector3(fit.x,fit.y,fit.z)
	district.rotation.y = fit.yaw
	district.scale = Vector3.ONE*float(fit.scale)
	add_child(district)
	var spots := {"haus13a":Vector3(14,0,4.3),"torbau":Vector3(-23.5,0,17),"wache":Vector3(-38,0,60),"drogerie":Vector3(109,0,12)}
	for id in spots:
		var spot := district.to_global(spots[id])
		survey.places[id] = [spot.x,0,spot.z]
	for key in survey.places:
		var pos: Array = survey.places[key]
		var at := Vector3(pos[0],0,pos[2])
		at.y = terrain_height(at)
		points[key] = at
		var label := Label3D.new()
		label.text = ("%s   ·   %.1f m" % [str(Sandbox.SURVEY_LABELS[key]),at.y+float(survey.datum)]).replace(".",",")
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.fixed_size = true
		label.pixel_size = 0.0007
		label.font_size = 31
		label.modulate = Color("ffe6ae")
		label.outline_size = 8
		label.position = at+Vector3.UP*3.1
		label.visibility_range_end = 120 if spots.has(key) else 450
		add_child(label)
		signs.append(label)
	player_start = points.schule+Vector3.UP*0.2
	points.yard_south = points.schule
	points.menu_camera = player_start + Vector3(1,3,5)
	points.menu_target = player_start
	shop_view = {"position":points.menu_camera,"target":player_start}
	navigation.append(_grid(Rect2i(-WINDOW/2,-WINDOW/2,WINDOW,WINDOW)))
	focus_on(player_start)
	for i in 12:
		var place := player_start+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/12.0)*29
		place.y = terrain_height(place)
		spawn_points.append(place)
	build_times["all"] = Time.get_ticks_msec()-began

func _load_ground() -> void:
	var file := FileAccess.open(DATA_GRID,FileAccess.READ)
	row_size = int(map_bounds.size.x*0.5)+1
	var rows := int(map_bounds.size.y*0.5)+1
	var raw := file.get_buffer(row_size*rows*2)
	heights.resize(row_size*rows)
	var datum := float(survey.datum)
	for i in heights.size():
		heights[i] = raw.decode_u16(i*2)*0.01-datum
	var altitude := Image.create_from_data(row_size,rows,false,Image.FORMAT_RF,heights.to_byte_array())
	var cover := Image.new()
	var result := cover.load_png_from_buffer(file.get_buffer(file.get_length()-file.get_position()))
	if result != OK:
		push_error("Appenweier surface data: "+error_string(result))
		return
	streets = cover.duplicate()
	streets.convert(Image.FORMAT_R8)
	cover.generate_mipmaps()
	surface = ShaderMaterial.new()
	surface.shader = preload("res://scripts/appenweier_terrain.gdshader")
	surface.set_shader_parameter("elevation",ImageTexture.create_from_image(altitude))
	surface.set_shader_parameter("atlas",ImageTexture.create_from_image(cover))
	surface.set_shader_parameter("corner",map_bounds.position)
	surface.set_shader_parameter("extent",map_bounds.size)
	for key in ["meadow","stone","dirt"]:
		surface.set_shader_parameter("soil" if key=="dirt" else key,load("res://assets/surfaces/farm/"+key+"_albedo.jpg"))
	# Share the mesh over all 120 tiles. No flattened street polygons or floating curbs.
	var tile := PlaneMesh.new()
	tile.size = Vector2.ONE*BLOCK
	tile.subdivide_width = BLOCK/2-1
	tile.subdivide_depth = BLOCK/2-1
	tile.material = surface
	for z in range(0,int(map_bounds.size.y),BLOCK):
		for x in range(0,int(map_bounds.size.x),BLOCK):
			var part := MeshInstance3D.new()
			part.mesh = tile
			part.position = Vector3(map_bounds.position.x+x+BLOCK*0.5,0,map_bounds.position.y+z+BLOCK*0.5)
			part.custom_aabb = AABB(Vector3(-128,-12,-128),Vector3(256,72,256))
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(part)
	var shape := HeightMapShape3D.new()
	shape.map_width = row_size
	shape.map_depth = rows
	var scaled := heights.duplicate()
	for i in scaled.size():
		scaled[i] *= 0.5
	shape.map_data = scaled
	var solid := CollisionShape3D.new()
	solid.shape = shape
	solid.scale = Vector3.ONE*2
	var mid := map_bounds.get_center()
	solid.position = Vector3(mid.x,0,mid.y)
	body.add_child(solid)
	for dir: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		var edge := mid+map_bounds.size*dir*0.5
		var wall := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1 if dir.x!=0 else map_bounds.size.x,145,1 if dir.y!=0 else map_bounds.size.y)
		wall.shape = box
		wall.position = Vector3(edge.x,20,edge.y)
		body.add_child(wall)

func terrain_height(at: Vector3) -> float:
	var p := (Vector2(at.x,at.z)-map_bounds.position)*0.5
	p = p.clamp(Vector2.ZERO,map_bounds.size*0.5-Vector2.ONE*0.001)
	var i := floori(p.y)*row_size+floori(p.x)
	return lerpf(lerpf(heights[i],heights[i+1],fposmod(p.x,1)),lerpf(heights[i+row_size],heights[i+row_size+1],fposmod(p.x,1)),fposmod(p.y,1))

func toggle_plots() -> void:
	outlines = not outlines
	surface.set_shader_parameter("footprints",outlines)
	for sign in signs:
		sign.visible = outlines

## Keep the local map small enough for a half-metre navigation grid.
func focus_on(at: Vector3) -> void:
	var grid := navigation[0]
	var cell := Vector2i((Vector2(at.x,at.z)/CELL).round())
	if not plan_pictures.is_empty() and grid.region.grow(-90).has_point(cell):
		return
	grid.region = Rect2i(cell-Vector2i.ONE*(WINDOW/2),Vector2i.ONE*WINDOW)
	grid.update()
	var top := grid.region.position-Vector2i(map_bounds.position/CELL)
	plan_pictures.clear()
	plan_pictures.append(streets.get_region(Rect2i(top,grid.region.size)))
	plan_stamp += 1

func path_between(from: Vector3,to: Vector3) -> PackedVector3Array:
	var route := PackedVector3Array([from])
	var steps := clampi(ceili(from.distance_to(to)/2.0),1,256)
	for i in range(1,steps+1):
		var p := from.lerp(to,float(i)/steps)
		p.y = terrain_height(p)
		route.append(p)
	return route

func nearest_cell(pos: Vector3, _level: int = -1) -> Vector2i:
	return Vector2i((Vector2(pos.x,pos.z)/CELL).round())
