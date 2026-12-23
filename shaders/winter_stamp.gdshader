shader_type canvas_item;
render_mode unshaded, blend_mix;
#include "res://shaders/tile_surface.gdshaderinc"
#include "res://shaders/winter_front.gdshaderinc"

uniform float press;
uniform float pigment;
uniform vec4 first : source_color;
uniform vec4 second : source_color;

void fragment() {
	vec2 point = UV * float(grid_size);
	float pixel = max(fwidth(point.x),0.001);
	float tile = texture(occupancy_mask,UV).r;
	if (tile < 0.5) discard;
	// Use the joined silhouette of the played piece, including inside corners.
	// Neighbouring artwork and snow beyond the footprint are never shaded.
	float depth = -surface_distance(point,0.0);
	float coverage = smoothstep(0.0,pixel,depth);
	vec2 grad = vec2(dFdx(depth),dFdy(depth))/pixel;
	float light = clamp(dot(grad,vec2(0.56,0.83)),-1.0,1.0);
	float wall = 1.0-smoothstep(0.035,0.19,depth);
	float lip = 1.0-smoothstep(0.0,0.046,depth);
	vec3 packed_snow = vec3(0.72,0.80,0.91);
	vec3 slope = mix(vec3(0.98,1.0,1.0),vec3(0.27,0.43,0.62),0.5+0.5*light);
	vec3 snow = mix(mix(packed_snow,slope,wall),vec3(1.0),lip);
	// The face travels downward as the snow rises around its perimeter.
	// Depth is measured in tile units, independent of resolution.
	float face = -surface_distance(point-vec2(0.0,0.115*press),0.0);
	float inset = min(face,depth) - 0.04*press;
	float paint = pigment*smoothstep(-pixel,0.0,inset);
	vec3 ink = tile > 0.9 ? second.rgb : first.rgb;
	ink *= 1.0-press*(0.14+0.30*(1.0-smoothstep(0.0,0.10,inset)));
	ink = mix(ink,surface_lip(ink,-face,pixel),1.0-press);
	float impression = press*(0.59+wall*0.39);
	float alpha = paint+impression*(1.0-paint);
	vec3 rgb = (ink*paint+snow*impression*(1.0-paint))/max(alpha,0.0001);
	COLOR = vec4(rgb,coverage*alpha*(1.0-winter_visibility(point)));
}
