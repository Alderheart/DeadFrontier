shader_type spatial;
render_mode cull_disabled;
// Worn paint on the road. UV is the place on a painted line in meters from its
// middle, UV2 is half the line's size, and COLOR.r a number of its own. Pixels
// are the size of the asphalt's but turn with the line, so its sides are straight.
// Paint comes off in chips, mostly from the edges, and greys in broad patches.

uniform vec3 color : source_color = vec3(1.0, 0.93, 0.80);
// Far above 1, because the moon does not light the road (see sidewalk.gdshader),
// which would leave plain white a dull grey.
uniform float brightness = 1.75;
uniform float pixels_per_meter = 12.8;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float patches(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 pixel = floor(UV * pixels_per_meter);
	vec2 place = pixel + floor(COLOR.r * 977.0);
	vec2 from_edge = UV2 - abs((pixel + 0.5) / pixels_per_meter);
	float edge = 1.0 - smoothstep(0.0, 0.22, min(from_edge.x, from_edge.y));
	// Two sizes of noise together make chips of a few pixels, not specks.
	float chips = 0.65 * patches(place / 3.5) + 0.35 * hash(place);
	float worn = patches(place / 19.0 + 40.0);
	if (chips > 0.87 - 0.15 * edge - 0.22 * smoothstep(0.55, 0.95, worn)) {
		discard;
	}
	float shade = 1.0 - 0.3 * worn - 0.1 * hash(place + 9.0);
	ALBEDO = color * brightness * shade;
	ROUGHNESS = 0.95;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, -1.0, 0.0, 0.0)).xyz);
}
