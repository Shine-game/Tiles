shader_type canvas_item;
#include "res://shaders/winter_front.gdshaderinc"
uniform sampler2D layout_mask : filter_nearest, repeat_disable;
uniform mat4 world_to_grid;
uniform bool revealing = false;
varying vec2 point;
varying flat vec2 owner_cell;

void vertex() {
	mat4 to_grid = world_to_grid * MODEL_MATRIX;
	point = (to_grid * vec4(VERTEX,0.0,1.0)).xy;
	owner_cell = floor(to_grid[3].xy);
}

void fragment() {
	vec2 n = vec2(textureSize(layout_mask,0));
	bool covered = texture(layout_mask,(owner_cell+0.5)/n).g > 0.5;
	vec2 sample_point = clamp(point,owner_cell+0.001,owner_cell+0.999);
	if (any(notEqual(floor(point),owner_cell))) {
		if (covered) {
			if (!revealing) discard;
			COLOR.a *= 1.0-winter_visibility(sample_point);
		}
		if (any(lessThan(point,vec2(0.0))) || any(greaterThanEqual(point,n))) discard;
		if (texture(layout_mask,point/n).r > 0.5) discard;
	}
	if (revealing && !covered) COLOR.a *= winter_visibility(sample_point);
}
