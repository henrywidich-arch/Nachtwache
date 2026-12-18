extends Node3D
## Hof 19 only. Weather follows the replicated round; no gameplay RNG or collision changes.
# precipitation, gusts, haze, dawn
const STAGES := [
	Vector4(0.32, 0.54, 0.78, 0), Vector4(0.44, 0.72, 0.88, 0),
	Vector4(0.61, 1.14, 1.06, 0), Vector4(0.79, 1.43, 1.13, 0),
	Vector4(0.96, 1.78, 1.2, 0), Vector4(1, 1.95, 1.22, 0),
	Vector4(0.82, 1.52, 1.1, 0), Vector4(0.59, 1.12, 1.03, 0),
	Vector4(0.09, 0.21, 0.93, 0), Vector4(0.025, 0.36, 0.64, 1)]
var game: Node3D
var farm: CabinMap
var weather: Vector4 = STAGES[0]
var stage := 0
var update_left := 0.0
var puddle := 0.76
var scars := 0.16
var fog: Array[FogVolume] = []
var trees: Array[MultiMeshInstance3D] = []
var tree_phases := PackedFloat32Array()
var drains: Array[GPUParticles3D] = []
var lamps: Array[Dictionary] = []
var prints: Array[Decal] = []
var sole: ImageTexture
var previous := Vector3.INF
var foot := 0
var sky: ShaderMaterial
var dice := RandomNumberGenerator.new()
var bolts := FarmEvents.new()
var echo := preload("res://scripts/night_echo.gd").new()
var noise_left := 13.0
var strike_left := 15.0
var damage := 0
var cloth: Dictionary = {}
var last_depth := -1.0

func start(world: Node3D) -> void:
	game = world
	farm = game.farm
	name = "FarmNight"
	add_child(bolts)
	add_child(echo)
	sky = farm.environment.sky.sky_material
	farm.flash_left = 0.0
	farm.brownout_wait = 120.0
	farm.brownout_left = 0.0
	for child in farm.get_children():
		if child is MultiMeshInstance3D and child.has_meta("wind_grove"):
			trees.append(child)
			var at := (child as MultiMeshInstance3D).multimesh.get_aabb().get_center()
			tree_phases.append(at.x * 0.09 + at.z * 0.04)
	for item in farm.flickers:
		var lamp: Light3D = item.light
		if item.wired and lamp.position.y > 0 and absf(lamp.position.x) < 13 and absf(lamp.position.z) < 9:
			lamps.append({"lamp":lamp, "color":lamp.light_color})
			lamp.light_color = lamp.light_color.lerp(Color("ffcd94"), 0.19)
	_make_fog()
	_make_drains()
	_make_sole()
	_apply()

func stop() -> void:
	WeaponView.rain_on_arms(0.0)
	game.sounds.rain_db = 0.0
	game.sounds.wind_db = 0.0
	farm.flash_left = 0.0
	farm.brownout_wait = 30.0
	farm.brownout_left = 0.0
	farm.storm_left = 14.0
	farm.moon.light_color = Color(0.56, 0.69, 0.92)
	farm.moon.light_energy = CabinMap.MOONLIGHT
	farm.environment.fog_light_color = Color(0.15, 0.18, 0.23)
	farm.environment.background_energy_multiplier = 1.0
	farm.environment.volumetric_fog_emission = Color(0.032, 0.043, 0.06)
	farm._sink(farm.below)
	sky.set_shader_parameter("dawn", 0.0)
	for item in lamps:
		item.lamp.light_color = item.color
	for tree in trees:
		tree.basis = Basis.IDENTITY
	_rain(1.0, 1.0, 0.0, 1.0)
	for mesh in cloth:
		if is_instance_valid(mesh) and mesh.material_override == cloth[mesh].wet:
			mesh.material_override = cloth[mesh].original
	hide()
	queue_free()

func advance(delta: float, viewer: Camera3D) -> void:
	var number := maxi(1, game.wave)
	var next := 1 + (number - 1) % 9 if game.endless else mini(10, number)
	if stage != next:
		stage = next
		strike_left = dice.randf_range(4, 9)
		noise_left = 3.5 if stage == 9 else dice.randf_range(10, 22)
		farm.brownout_wait = 4.0 if stage in [5, 6] else 10000.0
		_wreck(mini(number, 10))
	weather = weather.lerp(STAGES[stage - 1], 1.0 - exp(-delta * (0.105 if stage == 10 else 0.32)))
	puddle = move_toward(puddle, clampf(0.68 + weather.x * 0.39, 0.72, 1.0), delta * (0.002 if stage >= 9 else 0.028))
	scars = move_toward(scars, minf(1.0, 0.1 + number * 0.095), delta * 0.04)
	var above := 1.0 - farm.below
	echo.advance(game, viewer, delta, stage, stage == 10 or game.story.intro_left > 0.0 or game.radio_busy > 0)
	if stage in [5, 6] and farm.brownout_wait > 12.0:
		farm.brownout_wait = dice.randf_range(7.5, 12.0)
	strike_left -= delta
	if stage >= 3 and stage <= 8 and strike_left <= 0.0:
		strike_left = dice.randf_range(10, 18) if stage in [5, 6] else dice.randf_range(25, 49)
		if above > 0.98 and viewer != null and game.hud.display_options.lightning:
			var dir := -viewer.global_basis.z
			dir.y = 0
			dir = dir.normalized().rotated(Vector3.UP, dice.randf_range(-0.74, 0.74))
			bolts._bolt(dir * 96.0 + Vector3.UP * 4.0)
			farm.flash_left = 0.64
			farm.thunder.emit(dice.randf_range(0.85, 2.4))
	farm.flash_left = maxf(0, farm.flash_left - delta)
	var pulse := smoothstep(0.0, 0.64, farm.flash_left) * above if game.hud.display_options.lightning else 0.0
	farm.moon.light_energy = CabinMap.MOONLIGHT + weather.w * 0.72 + pulse * 1.75
	farm.environment.background_energy_multiplier = 1.0 + pulse * 3.4
	noise_left -= delta
	if noise_left < 0 and stage in [1, 2, 9] and above > 0.9:
		noise_left = dice.randf_range(25, 49)
		var here: Vector3 = game.player.global_position
		var far := here + Vector3(12, 2, -20).rotated(Vector3.UP, dice.randf_range(-PI, PI))
		game.sounds.play_at("growl" if stage == 9 else "screech", far, -7, 0.71)
		if stage == 9:
			game.sounds.play_at("growl", far + Vector3(5, 0, 1), -5, 0.94)
	_step()
	update_left -= delta
	if update_left <= 0 or last_depth != farm.below:
		last_depth = farm.below
		update_left = 0.08
		_apply()

func _apply() -> void:
	var env := farm.environment
	var d := weather.w
	var surface := 1.0 - farm.below
	env.fog_density = lerpf(0.007, 0.024 * weather.z, surface)
	env.volumetric_fog_density = lerpf(0.012, 0.03 * weather.z, surface)
	env.fog_light_color = Color(0.15, 0.18, 0.23).lerp(Color("c79382"), d * surface * 0.68)
	env.volumetric_fog_emission = Color(0.032, 0.043, 0.06).lerp(Color(0.15, 0.1, 0.081), d * surface)
	env.ambient_light_color = CabinMap.CELLAR_AMBIENT.lerp(CabinMap.NIGHT_AMBIENT.lerp(Color("e5c4ad"), d), surface)
	env.ambient_light_energy = lerpf(0.18, CabinMap.NIGHT_AMBIENT_ENERGY + d * 0.18, surface)
	farm.moon.light_color = Color(0.56, 0.69, 0.92).lerp(Color("ffce93"), d)
	sky.set_shader_parameter("dawn", snappedf(d, 0.025))
	game.sounds.rain_db = linear_to_db(maxf(0.05, weather.x))
	game.sounds.wind_db = linear_to_db(maxf(0.12, weather.y * 0.64))
	for i in fog.size():
		var bank := fog[i]
		bank.position.x = sin(farm.clock * 0.048 + i * 2.4) * 13.0
		bank.position.y = -0.62 + weather.z * 0.45
		bank.visible = surface > 0.0
	for i in trees.size():
		var tree := trees[i]
		var bend := (0.006 + 0.009 * sin(farm.clock * 1.47 - tree_phases[i])) * weather.y
		tree.basis = Basis(Vector3.RIGHT, Vector3(bend, 1, bend * 0.41), Vector3.BACK)
	_rain(weather.x, weather.y, scars, puddle)
	var sheltered := farm.is_indoors(game.player.global_position)
	WeaponView.rain_on_arms(move_toward(WeaponView.arm_rain,0.0 if sheltered else minf(puddle,weather.x),0.002 if sheltered else 0.018))
	for mate in game.team:
		if is_instance_valid(mate):
			_soak(mate.visual)
	if is_instance_valid(game.net.remote):
		_soak(game.net.remote.visual)
	if game.net.joined:
		for entry: Dictionary in game.hive.coop.friends.values():
			if entry.get("in_team", false):
				_soak(entry.body)

func _soak(body: SoldierVisual) -> void:
	if not is_instance_valid(body) or not is_instance_valid(body.mesh_instance):
		return
	var mesh := body.mesh_instance
	if not cloth.has(mesh):
		var original := mesh.material_override as StandardMaterial3D
		if original == null:
			return
		var wet := original.duplicate() as StandardMaterial3D
		cloth[mesh] = {"original":original, "wet":wet, "amount":0.0}
		mesh.material_override = wet
	var layer: Dictionary = cloth[mesh]
	var sheltered := farm.is_indoors(body.global_position)
	layer.amount = move_toward(layer.amount, 0.0 if sheltered else puddle, 0.002 if sheltered else 0.018)
	layer.wet.roughness = 1.0 - float(layer.amount) * 0.39
	layer.wet.albedo_color = layer.original.albedo_color.lerp(Color(0.77, 0.79, 0.82), layer.amount)

func _rain(amount: float, wind: float, wear: float, wet: float) -> void:
	var fx := farm.rain.get_node("RainFx")
	for part: GPUParticles3D in [farm.rain, fx.far, fx.mist, fx.splashes]:
		if part != null:
			part.amount_ratio = amount
	for part in drains:
		part.amount_ratio = amount
		part.visible = farm.below <= 0
	for paint in farm.wind_materials:
		paint.set_shader_parameter("wind", wind)
	for paint in farm.farm_materials:
		paint.set_shader_parameter("wetness", wet)
		paint.set_shader_parameter("rainfall", amount)
		paint.set_shader_parameter("scars", wear)

func _make_fog() -> void:
	var shader := Shader.new()
	shader.code = """shader_type fog;
	void fog() {
		vec2 p = WORLD_POSITION.xz;
		float w = sin(p.x*0.27 + p.y*0.3 - TIME*0.48) + sin(p.y*0.73 + p.x*0.11 - TIME*0.33);
		float bank = smoothstep(0.0, 0.32, min(min(UVW.x,1.0-UVW.x), min(UVW.z,1.0-UVW.z)));
		DENSITY = bank * (0.07 + 0.028*w) * (1.0-smoothstep(0.32, 0.98, UVW.y));
		ALBEDO = vec3(0.69,0.77,0.87);
		EMISSION = vec3(0.004,0.006,0.009) * bank * (1.0-UVW.y);
	}"""
	var paint := ShaderMaterial.new()
	paint.shader = shader
	for z in [-42.0, 33.0, 49.0]:
		var bank := FogVolume.new()
		bank.material = paint
		bank.size = Vector3(80, 2.8, 14)
		bank.position.z = z
		add_child(bank)
		fog.append(bank)

func _make_drains() -> void:
	var drop := preload("res://scripts/rain_fx.gd")._streak(0.014, 0.23, Color(0.69, 0.78, 0.86, 0.42), 0.52, 0.25)
	for lip in [Vector3(-10.6, 5.84, 10.02), Vector3(10.6, 5.84, 10.02), Vector3(0, 5.84, -10.02), Vector3(0, 2.65, 12.18)]:
		var width := 3.1 if lip.x != 0 else (13.7 if lip.z < 0 else 7.3)
		var water := GPUParticles3D.new()
		var flow := ParticleProcessMaterial.new()
		flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		flow.emission_box_extents = Vector3(width, 0.01, 0.03)
		flow.direction = Vector3(0.04, -1, 0.12 * signf(lip.z))
		flow.spread = 4
		flow.initial_velocity_min = 1.2
		flow.initial_velocity_max = 1.6
		flow.gravity = Vector3(0.35, -9.81, 0)
		water.process_material = flow
		water.amount = int(width * 26)
		water.lifetime = (sqrt(1.6 * 1.6 + 19.62 * lip.y) - 1.6) / 9.81
		water.draw_pass_1 = drop
		water.position = lip
		water.visibility_aabb = AABB(Vector3(-width-1, -7, -1), Vector3(width*2+2, 8, 2))
		water.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)
		drains.append(water)

func _make_sole() -> void:
	var image := Image.create(48, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 48:
			var p := Vector2((x-23.5)/21, (y-47.5)/45)
			var toe := Vector2(p.x, (p.y+0.38)/0.61).length()
			var heel := Vector2(p.x*1.17, (p.y-0.64)/0.35).length()
			var edge := minf(toe, heel)
			if edge < 1 and (edge > 0.81 or fposmod(y+absf(x-23)*0.46, 10) > 3.0):
				image.set_pixel(x, y, Color(0.12, 0.071, 0.038, 0.82 * (1.0-smoothstep(0.88, 1.0, edge))))
	image.generate_mipmaps()
	sole = ImageTexture.create_from_image(image)

func _step() -> void:
	var player: CharacterBody3D = game.player
	var at := player.global_position
	if not player.is_on_floor() or absf(at.y) > 0.12 or farm.is_indoors(at) or (absf(at.x) < 7.5 and at.z < 12.15 and at.z > 9):
		previous = Vector3.INF
		return
	var diff := at - previous
	if diff.length() < 0.76:
		return
	previous = at
	if diff.length() > 2.5:
		return
	var mark: Decal
	if prints.size() < 36:
		mark = Decal.new()
		mark.size = Vector3(0.154, 0.07, 0.325)
		mark.texture_albedo = sole
		mark.cull_mask = 1
		mark.distance_fade_enabled = true
		mark.distance_fade_begin = 9
		add_child(mark)
		prints.append(mark)
	else:
		mark = prints[foot % prints.size()]
	mark.rotation.y = atan2(-diff.x, -diff.z)
	mark.position = Vector3(at.x, 0.006, at.z) + mark.basis.x * (0.106 if foot % 2 else -0.106)
	mark.modulate.a = 1.0
	foot += 1
	if prints.size() == 36:
		for i in 9:
			prints[(foot + i) % 36].modulate.a = (i+1) * 0.1

func _wreck(number: int) -> void:
	# Cosmetic damage only. Every peer sees the same distribution of splinters.
	while damage < number:
		damage += 1
		if damage < 3:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = 1900 + damage
		var pile := MultiMeshInstance3D.new()
		var pieces := MultiMesh.new()
		pieces.transform_format = MultiMesh.TRANSFORM_3D
		var board := BoxMesh.new()
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color("755035") if damage < 7 else Color("36291f")
		board.material = wood
		pieces.mesh = board
		pieces.instance_count = 15
		for i in 15:
			var side := -1 if i % 2 else 1
			var pos := Vector3(rng.randf_range(-13,13), 0.022, side * rng.randf_range(10,14))
			if absf(pos.x) < 2:
				pos.x += 5.0
			var size := Vector3(rng.randf_range(0.09,0.68), 0.027, rng.randf_range(0.02,0.09))
			pieces.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf_range(-PI,PI)).scaled_local(size), pos))
		pile.multimesh = pieces
		add_child(pile)
		if damage in [7, 8]:
			var blaze := Node3D.new()
			blaze.position = Vector3(-30, 4.52, 23.25) if damage == 7 else Vector3(-31, 3.46, -22.4)
			add_child(blaze)
			FireLook.pool(blaze, 1.15, 1.45)
			var light := OmniLight3D.new()
			light.light_color = Color("ff792b")
			light.omni_range = 12
			light.light_energy = 5
			light.position.y = 0.85
			blaze.add_child(light)
