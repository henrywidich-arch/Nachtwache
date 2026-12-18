shader_type spatial;
// Flames out of a film of 64 pictures (FireLook). Each particle plays a stretch of it, and two
// neighbouring pictures melt into each other. Light is added to the picture; `body` is the
// little that a flame covers, so that many on top of each other burn orange and not white.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D film_a : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D film_b : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
// Pictures across and down in each film.
uniform vec2 grid_a = vec2(15.0, 4.0);
uniform vec2 grid_b = vec2(16.0, 4.0);
// How much of the film one life shows (pictures).
uniform float run = 40.0;
// Standing flames only turn about the upright axis; a jet's face the eye and tumble.
uniform bool upright = true;
// Share of particles that show film_b.
uniform float share_b = 0.0;
uniform float power = 1.6;
uniform float power_b = 1.6;
uniform float body = 0.45;
uniform vec3 tint : source_color = vec3(1.0);
uniform float soft = 0.35;

varying flat vec4 cells;
varying flat float blend;
varying flat float second;

vec2 cell(float number, vec2 grid) {
	return vec2(mod(number, grid.x), floor(number / grid.x));
}

void vertex() {
	float dice = INSTANCE_CUSTOM.z;
	second = fract(dice * 13.7) < share_b ? 1.0 : 0.0;
	vec2 grid = second > 0.5 ? grid_b : grid_a;
	float first = fract(dice * 7.31) * max(0.0, grid.x * grid.y - 1.0 - run);
	float at = first + clamp(INSTANCE_CUSTOM.y, 0.0, 0.999) * run;
	cells = vec4(cell(floor(at), grid), cell(floor(at) + 1.0, grid));
	blend = fract(at);
	if (fract(dice * 29.3) < 0.5) {
		UV.x = 1.0 - UV.x;
	}
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 place = MODEL_MATRIX[3].xyz;
	mat4 turned;
	if (upright) {
		vec3 to_eye = normalize(CAMERA_POSITION_WORLD - place);
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_eye) + vec3(0.0001, 0.0, 0.0));
		// Seen from high above they lean towards the top of the picture instead of vanishing.
		vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, smoothstep(0.5, 0.95, abs(to_eye.y))));
		turned = mat4(vec4(right * size.x, 0.0), vec4(up * size.y, 0.0), vec4(to_eye * size.z, 0.0), vec4(place, 1.0));
	} else {
		float c = cos(INSTANCE_CUSTOM.x);
		float s = sin(INSTANCE_CUSTOM.x);
		vec3 right = INV_VIEW_MATRIX[0].xyz * c + INV_VIEW_MATRIX[1].xyz * s;
		vec3 up = INV_VIEW_MATRIX[1].xyz * c - INV_VIEW_MATRIX[0].xyz * s;
		turned = mat4(vec4(right * size.x, 0.0), vec4(up * size.y, 0.0), vec4(INV_VIEW_MATRIX[2].xyz * size.z, 0.0), vec4(place, 1.0));
	}
	MODELVIEW_MATRIX = VIEW_MATRIX * turned;
}

void fragment() {
	// (A hair inside its cell, so that the neighbour does not show at the rim.)
	vec2 inside = clamp(UV, vec2(0.012), vec2(0.988));
	vec2 grid = second > 0.5 ? grid_b : grid_a;
	vec2 one = (cells.xy + inside) / grid;
	vec2 two = (cells.zw + inside) / grid;
	vec3 fire;
	if (second > 0.5) {
		fire = mix(texture(film_b, one).rgb, texture(film_b, two).rgb, blend);
	} else {
		fire = mix(texture(film_a, one).rgb, texture(film_a, two).rgb, blend);
	}
	float strong = max(fire.r, max(fire.g, fire.b));
	if (strong < 0.004) {
		discard;
	}
	// No hard line where a flame stands in the ground or a wall, none right before the eye.
	float behind = textureLod(depth, SCREEN_UV, 0.0).r;
	vec4 spot = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, behind, 1.0);
	float room = VERTEX.z - spot.z / spot.w;
	float seen = COLOR.a * clamp(room / soft, 0.0, 1.0) * smoothstep(0.15, 0.7, -VERTEX.z);
	if (upright && second > 0.5) {
		// The broad film is cut off level at its foot: let it rise out of nothing.
		seen *= smoothstep(0.03, 0.26, 1.0 - UV.y);
	}
	ALBEDO = fire / strong * tint * COLOR.rgb * (second > 0.5 ? power_b : power);
	ALPHA = clamp(strong * body * seen, 0.0, 1.0);
	PREMUL_ALPHA_FACTOR = strong * seen;
}
