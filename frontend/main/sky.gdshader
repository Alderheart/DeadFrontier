shader_type sky;
// The sky in first person. It fades into the haze above the street, and has blocky
// clouds that stand still. Daylight sets the time: the haze, how dark it is, and where
// the sun or the moon stands. It lays its orange over the sky as over everything else.

uniform vec3 haze : source_color = vec3(0.5);
uniform vec3 blue : source_color = vec3(0.27, 0.42, 0.58);
// How far up the haze still covers all of the sky.
uniform float hazy_to = 0.03;
uniform vec3 cloud : source_color = vec3(0.68, 0.70, 0.71);
uniform vec3 night_blue : source_color = vec3(0.02, 0.03, 0.07);
uniform vec3 night_cloud : source_color = vec3(0.07, 0.09, 0.14);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.78);
uniform vec3 moon_color : source_color = vec3(0.80, 0.84, 0.90);
// From 0 by day to 1 at night.
uniform float night = 0.0;
// The way to the sun or the moon, which of them it is, and how much of it shows.
uniform vec3 light_way = vec3(0.0, 1.0, 0.0);
uniform bool moon = false;
uniform float light_shown = 0.0;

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
	COLOR = mix(haze, mix(blue, night_blue, night), smoothstep(hazy_to, hazy_to + 0.52, up));
	if (up > hazy_to) {
		vec2 overhead = EYEDIR.xz / (up + 0.12);
		if (night > 0.0) {
			// One square pixel in a few of the cells of a grid.
			vec2 pixel = floor(overhead * 160.0);
			vec2 cell = floor(pixel / 9.0);
			float luck = hash(cell + 3.0);
			vec2 at = floor(vec2(hash(cell + 17.0), hash(cell + 29.0)) * 9.0);
			if (luck < 0.3 && pixel - cell * 9.0 == at) {
				COLOR += vec3(0.75, 0.82, 1.0) * (0.15 + 0.85 * fract(luck * 37.0)) * night * night * smoothstep(hazy_to, hazy_to + 0.3, up);
			}
		}
		// How much of what is behind them the clouds hide.
		float cover = 0.75;
		// The sun and the moon, in pixels of their own.
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), light_way));
		vec2 off = vec2(dot(EYEDIR, side), dot(EYEDIR, cross(light_way, side)));
		vec2 pixel = floor(off / 0.0065) + 0.5;
		if (dot(EYEDIR, light_way) > 0.0 && length(pixel) < 6.2) {
			// The moon has a few darker spots.
			float shade = moon ? 1.0 - 0.22 * step(0.55, patches(pixel * 0.42 + 5.0)) : 1.0;
			COLOR = mix(COLOR, (moon ? moon_color : sun_color) * shade, light_shown * smoothstep(hazy_to, hazy_to + 0.06, up));
			cover = 0.3; // they shine through
		}
		// A flat layer of cloud overhead, in square pixels.
		vec2 at = floor(overhead * 28.0) / 28.0;
		float thick = 0.6 * patches(at * 1.7 + 11.0) + 0.28 * patches(at * 4.3) + 0.12 * patches(at * 11.0);
		COLOR = mix(COLOR, mix(cloud, night_cloud, night), step(0.53, thick) * cover * smoothstep(hazy_to, hazy_to + 0.27, up));
	}
}
