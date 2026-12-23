shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform sampler2D snow : source_color, filter_linear, repeat_disable;
uniform sampler2D occupied : filter_nearest, repeat_disable;
uniform vec2 opening;
uniform float inset;
varying vec2 board_uv;

void vertex() {
	board_uv = (VERTEX-vec2(inset))/opening;
}

void fragment() {
	vec2 edge = min(board_uv,1.0-board_uv);
	float distance_in = min(edge.x,edge.y);
	vec2 clamped = clamp(board_uv,vec2(0.0),vec2(1.0));
	float filled = texture(occupied,clamped).r;
	// Snow laps over the ice only at the rim. On pressed cells the dark
	// inner face of the frame remains uncovered.
	float t = (board_uv.x+board_uv.y)*120.0;
	float width = 0.010+0.002*sin(t)+0.0015*sin(t*2.7);
	float powder = (1.0-filled)*smoothstep(-width,-0.001,distance_in);
	vec3 frost = texture(snow,clamped).rgb;
	COLOR.rgb = mix(COLOR.rgb,frost,powder);
	COLOR.rgb *= 1.0-0.18*filled*smoothstep(-0.012,0.0,distance_in);
}
