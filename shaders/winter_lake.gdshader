shader_type canvas_item;
#include "res://shaders/winter_front.gdshaderinc"
uniform sampler2D layout_mask : filter_nearest, repeat_disable;
uniform sampler2D depth_map : filter_linear, repeat_disable;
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

// Board-space ripples keep the glints continuous across sprite boundaries.
vec3 ice_color(vec3 base, vec2 point, vec2 uv) {
	vec2 size = vec2(textureSize(depth_map,0));
	float distance_to_edge = 2.0 * texture(depth_map,(uv*(size-1.0)+0.5)/size).r;
	float depth = smoothstep(0.25,1.65,distance_to_edge);
	float ice = smoothstep(0.27,0.38,distance_to_edge)*smoothstep(0.10,0.19,base.g-base.r);
	vec3 tint = mix(vec3(1.05,1.035,1.01),vec3(0.58,0.82,0.95),depth);
	float drift = sin(point.x*3.1+point.y*1.7+TIME*0.55);
	float ripple = sin(dot(point,vec2(4.0,14.0))+TIME*1.15+1.6*drift+sin(point.x*5.0+TIME*0.7));
	float glint = smoothstep(0.78,1.0,ripple)*smoothstep(0.25,1.0,sin(point.x*9.0-point.y*3.0-TIME+drift));
	float shimmer = 0.009*ripple + 0.042*glint;
	return mix(base,base*tint+vec3(shimmer),ice);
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
		// Freeze the previous snow beneath a standing tree without
		// restarting the tree's reveal or uncovering the old firs.
		float cover = revealing && shape.a > 0.5 ? smoothstep(0.0,2.0*travel_seconds+reveal_tail_seconds,visual_clock) : 1.0;
		result.rgb = mix(result.rgb,ice_color(tile.rgb,point,UV),tile.a*cover);
	}
	COLOR = result;
	if (revealing) COLOR.a *= winter_visibility(point);
}
