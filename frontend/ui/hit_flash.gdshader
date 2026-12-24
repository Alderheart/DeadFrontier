shader_type canvas_item;
// Red along the edges of the screen, most on the side a hit came from.

uniform float strength = 0.0;
// Towards what hit, with down as y. No length means from all round.
uniform vec2 from = vec2(0.0);
// Of the control, in its own units, and of the pixels it is drawn in.
uniform vec2 size = vec2(1000.0, 460.0);
uniform float pixel = 4.0;
uniform float depth = 70.0;
uniform vec3 color : source_color = vec3(0.62, 0.03, 0.04);
const float STEPS = 5.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 cell = floor(UV * size / pixel);
	vec2 at = (cell + 0.5) * pixel / size * 2.0 - 1.0;
	// How far from the nearest edge, in the control's units, so that it is as deep on all sides.
	vec2 room = (1.0 - abs(at)) * size / 2.0;
	float edge = 1.0 - smoothstep(0.0, depth, min(room.x, room.y));
	float side = 0.25 + 0.75 * smoothstep(0.1, 0.9, dot(normalize(at + 1e-4), from));
	float much = edge * side * strength;
	// In steps with ragged borders, like the rest of the pixel art.
	much = floor(much * STEPS + 0.25 + 0.5 * hash(cell)) / STEPS;
	COLOR = vec4(color, much * 0.85);
}
