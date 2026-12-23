shader_type canvas_item;
render_mode blend_mix;
#include "res://shaders/winter_front.gdshaderinc"

uniform mat4 world_to_grid;
varying vec2 grid_point;

void vertex() {
	grid_point = (world_to_grid * MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	COLOR.a *= winter_visibility(grid_point);
}
