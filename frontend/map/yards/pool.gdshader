shader_type spatial;
render_mode cull_disabled;
// A pool that looks deep, though its water is a flat shape on the ground, which has
// no holes. For each pixel this follows the view on down to the pool's walls or
// floor, and paints what it would meet there.
//
// Each vertex carries its place in the pool in UV, half the pool's size in UV2, and
// in CUSTOM0 how the pool is turned, how much is cut off its corners, and 1 for
// water that has gone green.

#include "res://map/pixel_size.gdshaderinc"

uniform float depth = 1.7;
uniform float water_line = 0.28;

varying vec3 world_pos;
varying flat vec3 facts;

float hash(vec2 p) {
	return fract(sin(dot(mod(p, 512.0), vec2(127.1, 311.7))) * 43758.5453);
}

// Soft blotches, from 0 to 1.
float blotches(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = smoothstep(0.0, 1.0, p - cell);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), part.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + 1.0), part.x), part.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facts = CUSTOM0.xyz;
}

void fragment() {
	vec2 at = (floor(UV * PIXELS_PER_UNIT) + 0.5) / PIXELS_PER_UNIT;
	vec3 view = normalize(world_pos - CAMERA_POSITION_WORLD);
	float c = cos(facts.x);
	float s = sin(facts.x);
	// Sideways for each unit down. Water bends the view towards straight down.
	vec2 lean = vec2(view.x * c + view.z * s, view.z * c - view.x * s) / max(-view.y, 0.2) * 0.8;
	// How far down each wall is met.
	vec2 to_side = (UV2 - at * sign(lean)) / max(abs(lean), vec2(0.0001));
	float down = min(to_side.x, to_side.y);
	bool on_x = to_side.x < to_side.y;
	for (int i = 0; i < 4 && facts.y > 0.0; i++) {
		vec2 way = vec2(i < 2 ? 1.0 : -1.0, i % 2 == 0 ? 1.0 : -1.0);
		float speed = dot(way, lean);
		if (speed > 0.0001) {
			down = min(down, (UV2.x + UV2.y - facts.y - dot(way, at)) / speed);
		}
	}
	bool floor_met = down > depth;
	down = clamp(down, 0.0, depth);
	vec2 spot = at + lean * down;
	vec2 tile = floor_met ? spot : vec2(on_x ? spot.y : spot.x, down);
	vec2 grid = fract(tile * 2.5);
	vec3 colour = mix(vec3(0.50, 0.66, 0.70), vec3(0.62, 0.76, 0.78), hash(floor(tile * 2.5)));
	if (grid.x < 0.1 || grid.y < 0.1) {
		colour *= 0.78;
	}
	if (!floor_met) {
		colour *= on_x ? 0.72 : 0.85;
	}
	float murky = facts.z;
	if (down > water_line) {
		float under = down - water_line;
		vec3 clear_water = colour * exp(-under * vec3(1.2, 0.5, 0.38));
		vec3 green_water = mix(vec3(0.07, 0.115, 0.04), colour * vec3(0.4, 0.55, 0.22), exp(-under * 2.2));
		colour = mix(clear_water, green_water, murky);
		// Light moving on the water, a few times a second as pixel art does.
		float beat = floor(TIME * 4.0) / 4.0;
		vec2 p = at * 1.7;
		float wave = sin(p.x * 2.1 + beat * 0.9 + sin(p.y * 1.7 + beat * 0.6) * 1.6) + sin(p.y * 2.6 - beat * 0.7 + sin(p.x * 1.3 - beat * 0.5) * 1.8);
		if (abs(wave - 0.3) < 0.13) {
			colour += mix(vec3(0.05, 0.08, 0.08), vec3(0.012, 0.018, 0.006), murky);
		}
		// Leaves and scum.
		if (murky > 0.5) {
			// Turned differently, no two pools have drifts in the same places.
			vec2 drift = at + facts.x * 40.0 + 100.0;
			float scum = blotches(drift * 0.45) * 0.65 + blotches(drift * 1.3) * 0.35;
			if (hash(floor(at * PIXELS_PER_UNIT / 2.0)) < 0.04 + max(scum - 0.52, 0.0) * 2.2) {
				colour = mix(vec3(0.16, 0.24, 0.06), vec3(0.24, 0.16, 0.06), step(0.75, hash(floor(at * PIXELS_PER_UNIT / 2.0) + 9.0)));
			}
		}
	}
	ALBEDO = colour;
	ROUGHNESS = 0.7;
}
