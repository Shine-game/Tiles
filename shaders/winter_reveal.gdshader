shader_type canvas_item;
render_mode blend_mix;

// One timing record per board cell. Work in board space so all layers,
// including flipped roofs, fences and lights, share the same moving edge.
uniform sampler2D fronts : filter_nearest, repeat_disable;
uniform mat4 world_to_grid;
uniform float visual_clock;
uniform float travel_seconds;
uniform float reveal_tail_seconds;
varying vec2 grid_point;

void vertex() {
	grid_point = (world_to_grid * MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 front = texture(fronts, grid_point / vec2(textureSize(fronts, 0)));
	vec2 offset = fract(grid_point) - vec2(0.5);
	float u = front.a > 0.5
		? 1.0 + 2.0 * dot(offset, front.gb)
		: 2.0 * max(abs(offset.x), abs(offset.y));
	float arrival = front.r + u * travel_seconds;
	COLOR.a *= smoothstep(arrival, arrival + reveal_tail_seconds, visual_clock);
}
