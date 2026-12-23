shader_type canvas_item;
#include "res://shaders/winter_front.gdshaderinc"
uniform sampler2D layout_mask : filter_nearest, repeat_disable;
uniform sampler2D snow : source_color, repeat_disable;
uniform sampler2D outer_bank : source_color, repeat_disable;
uniform sampler2D inner_bank : source_color, repeat_disable;
uniform sampler2D straight_bank : source_color, repeat_disable;
uniform bool revealing = false;

bool ice_at(ivec2 cell) {
	ivec2 n = textureSize(layout_mask,0);
	if (any(lessThan(cell,ivec2(0))) || any(greaterThanEqual(cell,n))) return false;
	return texelFetch(layout_mask,cell,0).b > 0.5;
}

void fragment() {
	vec2 point = UV * vec2(textureSize(layout_mask,0));
	ivec2 cell = ivec2(floor(point));
	vec4 shape = texture(layout_mask,UV);
	if (shape.g < 0.5) discard;
	vec4 result = texture(snow,UV);
	if (shape.b > 0.5) {
		// Fold each quadrant to NW. Even a one-cell-wide lake can have
		// two opposite shores, four rounded ends or a concave corner.
		vec2 local = fract(point);
		vec2 q = min(local,1.0-local);
		ivec2 dx = ivec2(local.x < 0.5 ? -1 : 1,0);
		ivec2 dy = ivec2(0,local.y < 0.5 ? -1 : 1);
		bool x = ice_at(cell+dx);
		bool y = ice_at(cell+dy);
		vec4 tile;
		if (!x && !y) tile = texture(outer_bank,q + 0.5*smoothstep(vec2(0.16),vec2(0.5),q));
		else if (!x || !y) tile = texture(straight_bank,x ? q : q.yx);
		else if (!ice_at(cell+dx+dy)) tile = texture(inner_bank,q);
		else tile = texture(TEXTURE,clamp(local,vec2(0.01),vec2(0.99)));
		result.rgb = mix(result.rgb,tile.rgb,tile.a);
	}
	COLOR = result;
	if (revealing) COLOR.a *= winter_visibility(point);
}
