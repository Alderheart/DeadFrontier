shader_type spatial;
render_mode cull_disabled;
// Floors, stairs and ceilings of every building, coloured by vertex. UV2.x is what they
// are made of (RoomFloors.Kind) and UV2.y which way that lies, in radians. UV.x is the floor
// they are on (0 at the ground) and UV.y their building's number. Like
// the walls, all of them show in a closed building, and those above the player's
// fade away in the one the player is in.

// floors.png holds a square for each kind, as roof_tiles.png does: red is how light a
// pixel is, green a number for the board or tile it is in, and blue is set where that
// began in the square to the left. The number picks a shade, another in each repeat.

#include "res://map/pixel_size.gdshaderinc"

uniform sampler2D pictures : filter_nearest, repeat_enable;
// The same picture, for how light a pixel is. The rest are numbers and cannot be blended.
uniform sampler2D pictures_light : filter_linear_mipmap_anisotropic, repeat_enable;
const float KINDS = 6.0;
// How much one board or tile differs from the next, by kind.
const float VARIED[6] = { 0.42, 0.12, 0.16, 0.0, 0.0, 0.0 };
uniform float active_building = -1.0;
uniform float level = 0.0;
uniform float level_open = 1.0;
uniform float reveal = 0.0;
varying flat float fading;
varying flat float above;
varying flat int kind;
varying flat vec2 way;
varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	kind = int(UV2.x + 0.5);
	way = vec2(cos(UV2.y), sin(UV2.y));
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	bool here = abs(UV.y - active_building) < 0.5;
	fading = here && UV.x > 0.5 && abs(UV.x - level) < 0.5 ? 1.0 : 0.0;
	above = here && UV.x > level + 0.5 ? 1.0 : 0.0;
	if (above > 0.5 && reveal > 0.99) {
		VERTEX = vec3(0.0); // no size, so not drawn
	}
}

void fragment() {
	if (fading > 0.5 || above > 0.5) {
		// Dithered, so it stays opaque.
		ivec2 p = ivec2(FRAGCOORD.xy) % 4;
		float threshold = float((p.x * 4 + p.y) * 7 % 16) / 16.0 + 1.0 / 32.0;
		if (above > 0.5 ? reveal > threshold : level_open < threshold) {
			discard;
		}
	}
	// A softer curve than the true one (2.2), so floors stay readable at night.
	vec3 colour = pow(COLOR.rgb, vec3(1.6));
	// Along the boards, and across them. On the sides of a step, across is up.
	vec2 at = vec2(dot(world_pos.xz, way), dot(world_pos.xz, vec2(-way.y, way.x)));
	if (abs(world_normal.y) < 0.5) {
		at = vec2(abs(dot(world_normal.xz, way)) > 0.7 ? at.y : at.x, -world_pos.y);
	}
	at *= PIXELS_PER_UNIT;
	float across = float(textureSize(pictures, 0).y);
	vec2 shape = vec2(1.0 / KINDS, 1.0) / across;
	vec2 light_at = crisp(at) / across;
	float place = clamp(fract(light_at.x), 0.5 / across, 1.0 - 0.5 / across);
	float light = read_crisp(pictures_light, vec2((place + float(kind)) / KINDS, light_at.y), dFdx(at) * shape, dFdy(at) * shape).r;
	vec2 pixel = floor(at);
	vec2 cell = floor(pixel / across);
	vec2 f = (pixel - cell * across + 0.5) / across;
	vec2 number = textureLod(pictures, vec2((f.x + float(kind)) / KINDS, f.y), 0.0).gb;
	cell.x -= step(0.5, number.y);
	float luck = hash(mod(cell, 64.0) + floor(number.x * 255.0 + 0.5) * vec2(0.37, 0.73));
	ALBEDO = colour * light * 1.6 * (1.0 + (luck - 0.5) * VARIED[kind]);
	ROUGHNESS = 0.95;
}
