shader_type spatial;
render_mode cull_disabled;
// Concrete curbs. UV is the place across and along one in world units, and runs on
// down its sides. Grain and stains go by the place in the world, so that two curbs
// that meet look like one.

#include "res://map/ground/sunlit.gdshaderinc"

uniform vec3 color : source_color = vec3(0.60, 0.565, 0.50);
// Above 1, as for paint, or it would be dull once multiplied by IN_SUN.
uniform float brightness = 2.4;
// One pixel size for everything on the ground: 40 / 1.21.
uniform float pixels_per_meter = 33.0;
// From one joint to the next.
uniform float length_of_one = 3.6;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float patches(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = VERTEX;
	world_normal = NORMAL;
}

void fragment() {
	vec2 pixel = mod(floor((world_pos.xz + world_pos.y) * pixels_per_meter), 2048.0);
	float shade = 0.86 + 0.16 * hash(pixel) + 0.2 * (patches(pixel / 21.0) - 0.5) + 0.12 * (patches(pixel / 5.0) - 0.5);
	float along = floor(UV.y * pixels_per_meter);
	if (mod(along, floor(length_of_one * pixels_per_meter)) < 2.0) {
		shade *= 0.6;
	}
	ALBEDO = color * brightness * shade * IN_SUN;
	ROUGHNESS = 0.95;
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
}
