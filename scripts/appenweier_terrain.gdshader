shader_type spatial;
render_mode cull_back;
uniform sampler2D elevation : filter_nearest, repeat_disable;
uniform sampler2D atlas : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D meadow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 corner;
uniform vec2 extent;
uniform bool footprints = true;
varying vec2 world;
varying float distance_m;

float height_at(vec2 p) {
	return textureLod(elevation, (p+vec2(1.0))/(extent+vec2(2.0)),0.0).r;
}
void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
	vec2 p = world-corner;
	VERTEX.y = height_at(p);
	NORMAL = normalize(vec3(height_at(p-vec2(2,0))-height_at(p+vec2(2,0)),4.0,
		height_at(p-vec2(0,2))-height_at(p+vec2(0,2))));
	distance_m = length(CAMERA_POSITION_WORLD.xz-world);
}
void fragment() {
	vec4 data = texture(atlas,(world-corner+vec2(0.25))/extent);
	float field = data.g*255.0;
	vec3 grass = texture(meadow,world*0.18).rgb;
	vec3 grit = texture(stone,world*0.27).rgb;
	vec3 dirt = texture(soil,world*0.2).rgb;
	float grain = dot(grit,vec3(0.33));
	float fleck = dot(texture(stone,world*1.35).rgb,vec3(0.33));
	vec3 base = grass*vec3(0.8,0.94,0.74);
	base *= 0.9+0.18*sin(world.x*0.095+sin(world.y*0.051))*cos(world.y*0.07);
	if (field>50.0 && field<90.0) base=mix(base,dirt,0.63);
	if (field>92.0 && field<119.0) base *= vec3(0.46,0.66,0.49);
	if (field>=119.0 && field<169.0) base=mix(base,grit*0.8,0.36);
	if (field>=169.0 && field<227.0) base=grit*(field>200.0?0.34:0.68);
	if (field>=227.0) base=vec3(0.033,0.085,0.098)+0.06*grain;
	float road=data.r*255.0;
	vec3 asphalt=vec3(0.038,0.043,0.05)+grain*0.19+fleck*0.11;
	vec2 brick=world/vec2(0.29,0.145);
	brick.x+=mod(floor(brick.y),2.0)*0.5;
	vec2 joint=abs(fract(brick)-0.5);
	float mortar=smoothstep(0.43,0.49,max(joint.x,joint.y))*(1.0-smoothstep(7.0,28.0,distance_m));
	vec3 paving=(vec3(0.11,0.105,0.1)+grain*0.22)*(1.0-0.44*mortar);
	vec3 finish=mix(grit*0.51,paving,smoothstep(107.0,146.0,road));
	finish=mix(finish,asphalt,smoothstep(162.0,195.0,road));
	base=mix(base,finish,smoothstep(12.0,62.0,road));
	base=mix(base,vec3(0.78,0.75,0.63),smoothstep(0.035,0.37,data.a)*0.63);
	if (footprints) {
		base=mix(base,vec3(0.18,0.135,0.09)+0.35*grain,min(0.74,data.b*2.0));
		base=mix(base,vec3(0.95,0.73,0.38),smoothstep(0.41,0.94,data.b));
	}
	ALBEDO=base;
	ROUGHNESS=0.93-0.21*smoothstep(162.0,228.0,road);
}
