shader_type spatial;
render_mode cull_disabled;
// Worn paint on the road, in the same size of pixel as the asphalt under it.
// Each line carries UV.x from -1 to 1 across it and its half width in UV.y.
// Pixels are missing here and there, more so in patches and along the sides.

uniform vec4 color : source_color = vec4(1.0, 0.97, 0.88, 1.0);
uniform float pixels_per_meter = 12.8;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float patches(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 pixel = floor(world_pos.xz * pixels_per_meter);
	float wear = 0.05 + 0.4 * smoothstep(0.55, 0.95, patches(pixel / 14.0));
	float from_side = (1.0 - abs(UV.x)) * UV.y;
	wear += 0.4 * (1.0 - smoothstep(0.0, 0.12, from_side));
	if (hash(pixel + 5.0) < wear) {
		discard;
	}
	ALBEDO = color.rgb * (0.82 + 0.18 * hash(pixel + 9.0));
	ROUGHNESS = 0.9;
}
