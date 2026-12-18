extends "res://scripts/appenweier_map.gd"
## Render just the authored buildings. The parent owns the sky, DGM, roads and planner.
var alignment: Dictionary

func _ready() -> void:
	set_process(false)
	town = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	map_bounds = Rect2(-105,-80,440,230)
	_begin_build()
	_noise_material("asphalt",5150,0.8,Vector3.ONE*0.3,0.86,0.7,0.62)
	_build_styles()
	ground = _floor("ground","SANDER STRASSE",0,map_bounds)
	_begin_zone("town","out")
	_own_dice(30813)
	_room("town",ground,map_bounds,0.0,"none",{"outdoor":true,"seed":Vector2(0,30)})
	_lay_yard()
	_lay_neighbours()
	_end_zone()
	for entry in town.buildings:
		if entry.role in ["house","works"] or (entry.street == "Sander Straße" and entry.number in ["13","13d"]):
			continue
		var id := str(entry.id)
		var offset: Array = alignment.offsets[id]
		var shift := Vector3(offset[0],offset[1],offset[2])
		var first := body.get_child_count()
		var rail := rails.get_child_count()
		_begin_zone(id,"out")
		_lay_buildings(id)
		if entry.kind == "fire_station":
			_lay_fire_station()
		_end_zone()
		zones[id].node.position = shift
		for i in range(first,body.get_child_count()):
			body.get_child(i).position += shift
		for i in range(rail,rails.get_child_count()):
			rails.get_child(i).position += shift
	_shared_dice()
	_lay_house()
	_lay_works()
	for door in doors:
		door.wings = false
	_compile()
	_commit()
	for mesh in find_children("*","MeshInstance3D",true,false):
		if mesh.visibility_range_end == 0:
			mesh.visibility_range_end = 780.0
