shader_type canvas_item;
render_mode unshaded, blend_mix;
#include "res://shaders/winter_front.gdshaderinc"

uniform sampler2D shapes : filter_nearest, repeat_disable;
uniform bool revealing = false;

// Distance inward from the exposed snowbank, measured in cells. A path
// port removes its wall. A missing diagonal leaves a concave fence corner.
float bank_distance(vec2 pos, int sides, int corners, bool pile) {
	if (pile) {
		vec2 edge = abs(pos-0.5)-vec2(0.23);
		return 0.23-length(max(edge,vec2(0.0)));
	}
	bool right = pos.x > 0.5;
	bool bottom = pos.y > 0.5;
	vec2 d = min(pos, 1.0 - pos);
	bool across = (sides & (right ? 2 : 8)) != 0;
	bool along = (sides & (bottom ? 4 : 1)) != 0;
	if (across && along) {
		int corner = bottom ? (right ? 4 : 8) : (right ? 2 : 1);
		return (corners & corner) != 0 ? 1.0 : length(d);
	}
	if (across) return d.y;
	if (along) return d.x;
	vec2 arc = max(vec2(0.22) - d, vec2(0.0));
	return min(min(d.x,d.y), 0.22 - length(arc));
}

void fragment() {
	vec4 shape = texture(shapes,UV);
	if (shape.a < 0.5) discard;
	vec2 point = UV * vec2(textureSize(shapes,0));
	vec2 p = fract(point);
	int sides = int(round(shape.r * 255.0));
	int corners = int(round(shape.g * 255.0));
	bool pile = shape.b > 0.5;
	float d = bank_distance(p,sides,corners,pile);
	// Screen-fixed light, independent of sprite mirroring and rotation.
	vec2 light = vec2(0.012,0.019);
	float slope = clamp((bank_distance(p+light,sides,corners,pile)
		- bank_distance(p-light,sides,corners,pile))*22.0,-1.0,1.0);
	// The rail centers sit 37.5/255 cells inside the tile. Leave the
	// painted rails clear between the outer snow slope and contact shade.
	float ridge = smoothstep(-0.04,0.01,d)*(1.0-smoothstep(0.015,0.080,d));
	float wall = smoothstep(0.018,0.068,d)*(1.0-smoothstep(0.092,0.147,d));
	float foot = smoothstep(0.142,0.167,d)*(1.0-smoothstep(0.17,0.27,d));
	float shade = wall*(0.21+0.29*slope) + foot*(0.12+0.13*slope);
	float white = ridge*0.68 + wall*max(-slope,0.0)*0.46;
	float alpha = clamp(abs(shade)+white,0.0,1.0);
	vec3 ink = mix(vec3(0.15,0.32,0.52),vec3(0.99,1.0,1.0),
		(white+max(-shade,0.0))/max(alpha,0.001));
	if (revealing) alpha *= winter_visibility(point);
	COLOR = vec4(ink,alpha);
}
