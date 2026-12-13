shader_type canvas_item;
// The nerve gas on the eyes (SurvivorKit.dazzled): the picture swims, runs apart in its
// colours and goes soft, most of all towards the rim.
uniform float amount = 0.0;
uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
void fragment() {
	vec2 away = SCREEN_UV - vec2(0.5);
	float rim = smoothstep(0.05, 0.6, length(away));
	vec2 swim = vec2(sin(SCREEN_UV.y * 11.0 + TIME * 1.9), cos(SCREEN_UV.x * 9.0 + TIME * 1.5)) * 0.011 * amount;
	vec2 at = SCREEN_UV + swim;
	vec2 split = (away * 0.018 + vec2(0.004 * sin(TIME * 1.3), 0.0)) * amount;
	float soft = amount * (1.1 + 2.4 * rim);
	vec3 seen = vec3(textureLod(picture, at + split, soft).r, textureLod(picture, at, soft).g, textureLod(picture, at - split, soft).b);
	float breath = 0.82 + 0.18 * sin(TIME * 2.2);
	seen = mix(seen, seen * vec3(0.86, 0.72, 1.0) * breath, amount * (0.35 + 0.5 * rim));
	COLOR = vec4(seen, 1.0);
}
