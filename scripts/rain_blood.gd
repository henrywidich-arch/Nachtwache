extends RefCounted
## A second, shallow layer beneath the existing blood decals on the open farm.
## The source mask diffuses downstream; the wash accumulates in rain seconds.
const LIMIT := 32
const LOOK := """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
uniform sampler2D pigment : source_color, repeat_disable, filter_linear_mipmap;
uniform float water;
uniform float rain;
uniform vec2 flow;
uniform float seed;
uniform float amber;
uniform float opacity = 1.0;
varying vec2 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
float mask(vec2 p) {
	return texture(pigment, clamp(p,vec2(0.0),vec2(1.0))).a *
		(1.0-smoothstep(0.455,0.5,max(abs(p.x-0.5),abs(p.y-0.5))));
}
vec2 drops(vec2 p, float t) {
	vec2 cell = floor(p);
	vec2 h = fract(sin(vec2(dot(cell,vec2(37.1,79.7)),dot(cell,vec2(121.5,31.3))))*43758.5);
	float phase = fract(t + h.x*9.0);
	vec2 d = fract(p) - 0.5 - (h-0.5)*0.32;
	float r = length(d);
	float band = (r - phase*0.34)*58.0;
	return d / max(r,0.001) * sin(band) * exp(-abs(band)*0.49) * (1.0-phase);
}
void fragment() {
	vec2 rings = (drops(world*3.1,TIME*1.72) + drops(world*4.3+0.21,TIME*2.15))*rain;
	vec2 p = (UV-0.5)*1.85+0.5;
	vec2 side = vec2(-flow.y,flow.x);
	float t = TIME*0.83;
	float eddy = sin(dot(world,vec2(16.0,12.0))-t+seed)*0.023 + sin(dot(world,vec2(-7.0,30.0))+t)*0.016;
	vec2 q = p - flow*water*0.08 + side*eddy*water + rings*0.027;
	float body = mask(q);
	float trail = 0.0;
	for(int i=1;i<=5;i++){
		float f = float(i)/5.0;
		vec2 delta = flow*f*water*0.34;
		float swirl = f*water*(0.088+eddy);
		trail += (mask(q-delta+side*swirl)+mask(q-delta-side*swirl))*(1.0-0.48*f);
	}
	trail *= 0.135;
	float shade = clamp(body*0.54+trail,0.0,1.0);
	ALBEDO = mix(vec3(0.24,0.028,0.016),vec3(0.052,0.002,0.001),shade);
	ALBEDO = mix(ALBEDO, vec3(0.47, 0.065, 0.008), amber);
	ROUGHNESS = 0.105;
	SPECULAR = 0.68;
	NORMAL_MAP = vec3(0.5+rings*0.39,1.0);
	ALPHA = opacity * clamp((trail*0.78+body*0.37)*smoothstep(0.0,0.14,water)*(1.0-0.66*water),0.0,0.76);
}"""
var shader: Shader
var patch: PlaneMesh
var active: Array[Dictionary] = []
var elapsed := 0.0

func add(mark: Decal, amber: bool = false) -> void:
	if shader == null:
		shader = Shader.new()
		shader.code = LOOK
		patch = PlaneMesh.new()
		patch.size = Vector2.ONE
	if active.size() >= LIMIT:
		var old: Dictionary = active.pop_front()
		if is_instance_valid(old.layer):
			old.layer.queue_free()
	var layer := MeshInstance3D.new()
	layer.name = "RainWash"
	layer.mesh = patch
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.visibility_range_end = 22
	layer.visibility_range_end_margin = 3
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.set_shader_parameter("pigment", mark.texture_albedo)
	var dir := mark.global_basis.inverse() * Vector3(1,0,0.44)
	paint.set_shader_parameter("flow", Vector2(dir.x, dir.z).normalized())
	paint.set_shader_parameter("seed", mark.global_position.x)
	paint.set_shader_parameter("amber", float(amber))
	layer.material_override = paint
	mark.add_child(layer)
	layer.position.y = -0.074
	layer.scale = Vector3(mark.size.x * 1.85, 1, mark.size.z * 1.85)
	active.append({"mark":mark, "layer":layer, "wet":0.0, "amber":amber})

func tick(delta: float, intensity: float) -> void:
	elapsed += delta
	if elapsed < 0.08:
		return
	for i in range(active.size()-1,-1,-1):
		var item := active[i]
		if not is_instance_valid(item.mark) or not is_instance_valid(item.layer):
			active.remove_at(i)
			continue
		var mark := item.mark as Decal
		item.wet = minf(1, float(item.wet) + elapsed * intensity / 22.0)
		if item.amber:
			item.layer.material_override.set_shader_parameter("opacity", mark.modulate.a)
		else:
			mark.modulate.a = 1.0 - 0.83 * float(item.wet)
		item.layer.scale = Vector3(mark.size.x * 1.85, 1, mark.size.z * 1.85)
		item.layer.material_override.set_shader_parameter("water", sqrt(float(item.wet)))
		item.layer.material_override.set_shader_parameter("rain", intensity)
	elapsed = 0.0
