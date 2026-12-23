// Common progressive reveal for sprites and their pressed snow.
uniform sampler2D fronts : filter_nearest, repeat_disable;
uniform float visual_clock;
uniform float travel_seconds;
uniform float reveal_tail_seconds;

float winter_visibility(vec2 point) {
	vec4 front = texture(fronts, point / vec2(textureSize(fronts, 0)));
	vec2 offset = fract(point) - vec2(0.5);
	float u = front.a > 0.5
		? 1.0 + 2.0 * dot(offset, front.gb)
		: 2.0 * max(abs(offset.x), abs(offset.y));
	float arrival = front.r + u * travel_seconds;
	return smoothstep(arrival, arrival + reveal_tail_seconds, visual_clock);
}
