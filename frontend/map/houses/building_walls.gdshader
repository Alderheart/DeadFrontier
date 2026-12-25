shader_type spatial;
render_mode cull_disabled;
// All building walls share one mesh. Each vertex carries its floor (0 at the
// ground) in UV.x and its building's number in UV.y. UV2.x is 0 for walls, and for a
// closed garage door the number of its paint. UV2.y is what this face is made of
// (WallFinishes.Kind), and COLOR its color. From outside a
// building stands at its full height; once the player is in, the floors above
// the player's fade away. Walls never move: the camera tilts to look over them
// (see CameraRig).

#include "res://map/pixel_size.gdshaderinc"
#include "res://map/houses/numbered.gdshaderinc"

uniform sampler2D pictures : filter_nearest, repeat_enable;
// The same picture, for how light a pixel is.
uniform sampler2D pictures_light : filter_linear_mipmap_anisotropic, repeat_enable;
const float KINDS = 5.0;
const int BRICK = 2;
// How much one brick or board differs from the next, by kind.
const float VARIED[5] = { 0.0, 0.07, 0.45, 0.0, 0.14 };
// From one floor to the next: HousePlan.FLOOR_HEIGHT.
uniform float floor_height = 4.0;
// How high the board along the foot of the walls inside is, in pixels.
const float BASEBOARD = 7.0;
uniform float active_building = -1.0;
// The top floor shown, and how far it has faded in, from 0 to 1.
uniform float level = 0.0;
uniform float level_open = 1.0;
// How open the building the player is in is, from 0 to 1.
uniform float reveal = 0.0;
// The building with floors high up that are built around the player, and from where to where
// they are, above its ground floor. What stands in for them has a quarter added to UV.x.
uniform float opened = -1.0;
uniform vec2 opened_from_to = vec2(0.0);
varying flat float stands_in;
varying flat float fading;
varying flat float above;
varying flat float paint;
varying flat int kind;
varying flat float at_level;
varying float height;
varying vec3 world_pos;
varying vec3 world_normal;

const vec3 PAINTS[4] = { vec3(0.62, 0.61, 0.57), vec3(0.47, 0.42, 0.33), vec3(0.24, 0.26, 0.28), vec3(0.23, 0.14, 0.09) };

void vertex() {
	paint = UV2.x;
	kind = int(UV2.y + 0.5);
	at_level = UV.x;
	stands_in = fract(UV.x) > 0.1 && abs(UV.y - opened) < 0.5 ? 1.0 : 0.0;
	// A building on a hill is raised to its floor, which CUSTOM0 holds (see MeshBuilder.raise()).
	height = VERTEX.y - CUSTOM0.x;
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
	if (stands_in > 0.5 && height > opened_from_to.x && height < opened_from_to.y) {
		discard;
	}
	if (fading > 0.5 || above > 0.5) {
		// Dithered like the floors, so it stays opaque.
		ivec2 p = ivec2(FRAGCOORD.xy) % 4;
		float threshold = float((p.x * 4 + p.y) * 7 % 16) / 16.0 + 1.0 / 32.0;
		if (above > 0.5 ? reveal > threshold : level_open < threshold) {
			discard;
		}
	}
	// Along the wall, and down it.
	bool upright = abs(world_normal.y) < 0.5;
	vec2 at = upright ? vec2(dot(world_pos.xz, vec2(-world_normal.z, world_normal.x)), -world_pos.y) : world_pos.xz;
	at *= PIXELS_PER_UNIT;
	vec2 read = numbered(pictures, pictures_light, kind, KINDS, VARIED[kind], at, crisp(at), dFdx(at), dFdy(at));
	float light = read.x;
	// A softer curve than the true one (2.2), as for floors.
	vec3 colour = pow(COLOR.rgb, vec3(1.4));
	if (kind == BRICK) {
		// Mortar is much lighter than any brick in the picture, and has a color of its own.
		float mortar = clamp((read.y - 0.58) / 0.32, 0.0, 1.0);
		colour = mix(colour, vec3(0.62, 0.59, 0.54), mortar);
		light = mix(light * 1.1, 1.0, mortar);
	}
	if (kind > 0) {
		// Rain splashes dirt up the foot of a building.
		light *= mix(0.72, 1.0, smoothstep(-2.0, 26.0, floor(height * PIXELS_PER_UNIT)));
	} else if (upright) {
		float up = floor((height - at_level * floor_height) * PIXELS_PER_UNIT);
		if (up >= 0.0 && up < BASEBOARD) {
			colour = mix(colour, vec3(0.82, 0.8, 0.75), 0.85);
			light = up > BASEBOARD - 1.5 ? 1.12 : (up < 1.0 ? 0.6 : 0.96);
		}
	}
	ALBEDO = colour * light;
	ROUGHNESS = 0.95;
	if (paint > 0.5) {
		// Four panels with a dark joint between them, as a door that rolls up has.
		float panel = fract(height / 0.7);
		ALBEDO = PAINTS[int(paint + 0.5) - 1] * (panel < 0.1 ? 0.45 : 1.0);
	}
}
