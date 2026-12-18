shader_type spatial;
// Smoke over a fire (FireLook): a film of 64 pictures with its own light and shade, drawn
// dark over the picture. `COLOR` carries the glow of the fire below while it is young.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D film : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec2 grid = vec2(8.0, 8.0);
uniform float run = 46.0;
uniform float soft = 0.8;

varying flat vec4 cells;
varying flat float blend;

vec2 cell(float number) {
	return vec2(mod(number, grid.x), floor(number / grid.x));
}

void vertex() {
	float first = fract(INSTANCE_CUSTOM.z * 7.31) * (grid.x * grid.y - 1.0 - run);
	float at = first + clamp(INSTANCE_CUSTOM.y, 0.0, 0.999) * run;
	cells = vec4(cell(floor(at)), cell(floor(at) + 1.0));
	blend = fract(at);
	float size = length(MODEL_MATRIX[0].xyz);
	float c = cos(INSTANCE_CUSTOM.x);
	float s = sin(INSTANCE_CUSTOM.x);
	vec3 right = INV_VIEW_MATRIX[0].xyz * c + INV_VIEW_MATRIX[1].xyz * s;
	vec3 up = INV_VIEW_MATRIX[1].xyz * c - INV_VIEW_MATRIX[0].xyz * s;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right * size, 0.0), vec4(up * size, 0.0), vec4(INV_VIEW_MATRIX[2].xyz * size, 0.0), vec4(MODEL_MATRIX[3].xyz, 1.0));
}

void fragment() {
	vec2 inside = clamp(UV, vec2(0.012), vec2(0.988));
	vec4 puff = mix(texture(film, (cells.xy + inside) / grid), texture(film, (cells.zw + inside) / grid), blend);
	// The film's clouds fill their cell to the rim: let them run out before it.
	float rim = smoothstep(0.5, 0.34, length(UV - 0.5));
	float behind = textureLod(depth, SCREEN_UV, 0.0).r;
	vec4 spot = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, behind, 1.0);
	float room = VERTEX.z - spot.z / spot.w;
	ALBEDO = COLOR.rgb * (0.35 + puff.r * 4.0);
	ALPHA = puff.a * rim * COLOR.a * clamp(room / soft, 0.0, 1.0) * smoothstep(0.4, 1.8, -VERTEX.z);
}
