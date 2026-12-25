shader_type spatial;
render_mode cull_disabled;
// Worn paint on the road. UV is the place on a painted line in meters from its
// middle, UV2 is half the line's size, COLOR.r a number of its own, and COLOR.g
// is 1 for yellow. Pixels are the size of the asphalt's but turn with the line, so
// its sides are straight. Paint comes off in chips, mostly from the edges, and
// greys in broad patches.

#include "res://map/ground/sunlit.gdshaderinc"
#include "res://map/pixel_size.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0, 0.93, 0.80);
uniform vec3 yellow : source_color = vec3(0.98, 0.72, 0.18);
// Above 1, or plain white would be a dull grey once multiplied by IN_SUN.
uniform float brightness = 2.5;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float patches(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

varying vec3 slope;

void vertex() {
	slope = NORMAL;
}

void fragment() {
	vec2 pixel = floor(UV * PIXELS_PER_UNIT);
	vec2 place = pixel + floor(COLOR.r * 977.0);
	vec2 from_edge = UV2 - abs((pixel + 0.5) / PIXELS_PER_UNIT);
	float edge = 1.0 - smoothstep(0.0, 0.22, min(from_edge.x, from_edge.y));
	// Three sizes of noise together make chips of a few pixels, not specks.
	float chips = 0.6 * patches(place / 9.0) + 0.25 * patches(place / 2.6 + 90.0) + 0.15 * hash(place);
	float worn = patches(place / 49.0 + 40.0);
	if (chips > 0.8 - 0.15 * edge - 0.22 * smoothstep(0.55, 0.95, worn)) {
		discard;
	}
	float shade = 1.0 - 0.3 * worn - 0.1 * hash(place + 9.0);
	ALBEDO = mix(color, yellow, COLOR.g) * brightness * shade * IN_SUN;
	ROUGHNESS = 0.95;
	NORMAL = up_the_slope(VIEW_MATRIX, slope);
}
