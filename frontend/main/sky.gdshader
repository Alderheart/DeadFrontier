shader_type sky;
// The daytime sky in first person. It fades into the haze above the street, and has
// blocky clouds that stand still. Nothing in it changes, so it is drawn cheaply;
// Daylight lays its orange over it as over everything else.

uniform vec3 haze : source_color = vec3(0.5);
uniform vec3 blue : source_color = vec3(0.27, 0.42, 0.58);
// How far up the haze still covers all of the sky.
uniform float hazy_to = 0.03;
uniform vec3 cloud : source_color = vec3(0.68, 0.70, 0.71);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float patches(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void sky() {
	float up = max(EYEDIR.y, 0.0);
	COLOR = mix(haze, blue, smoothstep(hazy_to, hazy_to + 0.52, up));
	if (up > hazy_to) {
		// A flat layer of cloud overhead, in square pixels.
		vec2 at = floor(EYEDIR.xz / (up + 0.12) * 28.0) / 28.0;
		float thick = 0.6 * patches(at * 1.7 + 11.0) + 0.28 * patches(at * 4.3) + 0.12 * patches(at * 11.0);
		COLOR = mix(COLOR, cloud, step(0.53, thick) * 0.75 * smoothstep(hazy_to, hazy_to + 0.27, up));
	}
}
