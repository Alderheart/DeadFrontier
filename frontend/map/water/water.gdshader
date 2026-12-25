shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// The top of rivers, lakes and streams. It is see-through, so the bank shows under it
// near the shore and the water darkens as it gets deeper. Ripples are drawn in the
// game's own pixels and drift the way the water flows.
//
// COLOR.rg is which way and how fast the water flows, from -1 to 1 packed into 0 to 1
// (see Waters.build()). COLOR.b is 1 for deep water and 0 for a stream.

#include "res://map/pixel_size.gdshaderinc"

uniform vec4 deep_colour : source_color = vec4(0.208, 0.345, 0.435, 1.0);
uniform vec4 shallow_colour : source_color = vec4(0.25, 0.37, 0.39, 1.0);
uniform vec4 crest_colour : source_color = vec4(0.47, 0.6, 0.65, 1.0);
// How much of what is under deep water and under a stream still shows.
uniform float deep_cover = 0.93;
uniform float shallow_cover = 0.62;
// How fast ripples drift on flowing water and on still water, in world units a second.
uniform float flow_speed = 0.9;
uniform float still_speed = 0.12;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Whole pixels of the world, so ripples are made of the same squares as everything.
	vec2 at = (floor(world_pos.xz * PIXELS_PER_UNIT / 2.0) + 0.5) * 2.0 / PIXELS_PER_UNIT;
	vec2 flow = COLOR.rg * 2.0 - 1.0;
	float fast = length(flow);
	// Still water ripples before a light wind.
	vec2 way = fast > 0.05 ? flow / fast : vec2(0.8, 0.6);
	float speed = fast > 0.05 ? fast * flow_speed : still_speed;
	vec2 along = vec2(dot(at, way), dot(at, vec2(-way.y, way.x)));
	// Long streaks down a current, rounder ripples on a lake.
	vec2 stretch = fast > 0.05 ? vec2(0.8, 3.4) : vec2(1.7, 3.1);
	float ripple = noise((along - vec2(TIME * speed, 0.0)) * stretch);
	ripple = 0.6 * ripple + 0.4 * noise((along - vec2(TIME * speed * 1.7, 3.1)) * stretch * 2.3);
	// Far off a pixel of the world is smaller than one of the screen, and ripples would
	// sparkle, so they fade out there.
	float small = max(fwidth(world_pos.x), fwidth(world_pos.z)) * PIXELS_PER_UNIT / 2.0;
	float seen = clamp(1.5 - small * 0.5, 0.0, 1.0);
	float deep = COLOR.b;
	vec3 colour = mix(shallow_colour.rgb, deep_colour.rgb, deep);
	float crest = step(0.74, ripple) * seen;
	float trough = step(ripple, 0.3) * seen;
	colour = mix(colour, crest_colour.rgb, crest * 0.4);
	colour *= 1.0 - trough * 0.16;
	// Seen at a slant, water shows the sky more than what is under it.
	float slant = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	colour = mix(colour, crest_colour.rgb, slant * 0.22);
	float cover = clamp(mix(shallow_cover, deep_cover, deep) + slant * 0.3 + crest * 0.1, 0.0, 1.0);
	// Far off it turns into the plain water of the far view (see FarLook), which begins
	// where the chunks end, so that no line shows between the two.
	float far_off = smoothstep(35.0, 60.0, length(VERTEX)) * deep;
	ALBEDO = mix(colour, deep_colour.rgb, far_off);
	ALPHA = mix(cover, 1.0, far_off);
	// As far.gdshader has it for water far off, so that the two look alike.
	ROUGHNESS = 0.15;
	SPECULAR = 0.8;
}
