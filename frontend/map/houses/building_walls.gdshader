shader_type spatial;
render_mode cull_disabled;
// All building walls share one mesh. Each vertex carries its floor (0 at the
// ground) in UV.x and its building's number in UV.y. UV2.x is 0 for walls, and for a
// closed garage door the number of its paint. UV2.y is what this face is made of
// (WallFinishes.Kind), and COLOR its color, whose alpha is lower the more worn it is
// (Decay.marked()). From outside a
// building stands at its full height; once the player is in, the floors above
// the player's fade away. Walls never move: the camera tilts to look over them
// (see CameraRig).

#include "res://map/pixel_size.gdshaderinc"
#include "res://map/houses/numbered.gdshaderinc"
#include "res://map/houses/decay.gdshaderinc"

uniform sampler2D pictures : filter_nearest, repeat_enable;
// The same picture, for how light a pixel is.
uniform sampler2D pictures_light : filter_linear_mipmap_anisotropic, repeat_enable;
const float KINDS = 5.0;
const int SIDING = 1;
const int BRICK = 2;
const int STUCCO = 3;
const int BLOCKS = 4;
// Above this in decay_patches() the outer layer of a wall has come off, by wear.
const float COMES_OFF[4] = { 2.0, 0.76, 0.66, 0.56 };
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
varying flat int wear;
varying flat float at_level;
varying float height;
varying vec3 world_pos;
varying vec3 world_normal;

const vec3 PAINTS[4] = { vec3(0.62, 0.61, 0.57), vec3(0.47, 0.42, 0.33), vec3(0.24, 0.26, 0.28), vec3(0.23, 0.14, 0.09) };

void vertex() {
	paint = UV2.x;
	kind = int(UV2.y + 0.5);
	wear = int((1.0 - COLOR.a) * 3.0 + 0.5);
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

// Damage to a wall at the pixel `p` of it, `up` pixels above the floor of its building.
// `detail` goes to 0 where a pixel is smaller than one of the screen's, as thin lines
// would sparkle there.
void wear_down(vec2 p, float up, float detail, vec2 along, vec2 down, inout vec3 colour, inout float light) {
	float much = float(wear) / 3.0;
	bool outside = kind > 0;
	float patches = decay_patches(p, 58.0);
	float off = patches - COMES_OFF[wear];
	// Streaks that rain washed down, and dirt in broad clouds.
	float streaks = decay_noise(vec2(p.x / 5.0, p.y / 110.0)) * decay_noise(vec2(p.x / 31.0, p.y / 160.0) + 9.0);
	light *= 1.0 - (outside ? 0.5 : 0.3) * much * smoothstep(0.2, 0.75, streaks);
	light *= 1.0 - 0.35 * much * decay_noise(p / 90.0 + 40.0);
	if (kind == BRICK || kind == BLOCKS) {
		vec2 size = kind == BRICK ? vec2(16.0, 5.0) : vec2(32.0, 16.0);
		float row = floor(p.y / size.y);
		vec2 brick = vec2(floor((p.x + mod(row, 2.0) * size.x * 0.5) / size.x), row);
		vec2 on = vec2(mod(p.x + mod(row, 2.0) * size.x * 0.5, size.x), mod(p.y, size.y));
		float luck = decay_hash(brick + 3.0);
		// Whole ones fall out in the middle of a patch, and faces come off round it.
		float gone = off + (luck - 0.5) * 0.22;
		bool mortar = on.x < 1.0 || on.y < 1.0;
		if (gone > 0.09 && !mortar) {
			colour = vec3(0.13, 0.105, 0.09);
			light = on.y < 2.0 || on.x < 2.0 ? 0.35 : 0.9;
		} else if (gone > 0.0 && !mortar) {
			colour = mix(colour, kind == BRICK ? vec3(0.52, 0.29, 0.2) : vec3(0.42, 0.4, 0.37), 0.6);
			light *= 0.75 + 0.4 * decay_hash(floor(p / 2.0));
		}
	} else if (off > 0.0) {
		float rim = off < 0.012 ? 0.55 : 1.0;
		if (kind == SIDING) {
			// Bare gray wood under the paint, and further in no boards, only the planks behind them.
			float row = floor(p.y / 8.0);
			float board = decay_hash(vec2(floor((p.x + decay_hash(vec2(row, 7.0)) * 60.0) / 60.0), row));
			if (off + (board - 0.5) * 0.16 > 0.17) {
				vec2 plank = vec2(p.x + p.y, p.y - p.x) * 0.7;
				colour = vec3(0.3, 0.235, 0.17) * (0.75 + 0.4 * decay_hash(vec2(floor(plank.y / 11.0), 5.0)));
				light = mod(plank.y, 11.0) < 1.0 ? 0.35 : off < 0.2 ? 0.7 : 1.0;
			} else {
				float grain = decay_noise(vec2(p.x / 22.0, p.y * 0.9));
				colour = mix(vec3(0.42, 0.385, 0.335), vec3(0.6, 0.56, 0.5), grain);
				light *= rim;
			}
		} else if (off > 0.075 && kind == 0) {
			// The laths that plaster is spread on.
			float lath = mod(p.y, 6.0);
			colour = vec3(0.36, 0.27, 0.18) * (0.75 + 0.5 * decay_hash(vec2(floor(p.x / 26.0), floor(p.y / 6.0))));
			light = lath < 1.0 ? 0.18 : lath < 2.0 ? 0.75 : 1.0;
		} else if (kind == 0) {
			colour = vec3(0.6, 0.57, 0.51);
			light *= rim * (0.9 + 0.15 * decay_hash(p));
		} else {
			// Bricks under the plaster.
			vec2 brick = numbered(pictures, pictures_light, BRICK, KINDS, VARIED[BRICK], p + 0.5, p + 0.5, along, down);
			float mortar = clamp((brick.y - 0.58) / 0.32, 0.0, 1.0);
			colour = mix(vec3(0.42, 0.22, 0.15), vec3(0.5, 0.47, 0.42), mortar);
			light = (off < 0.02 ? 0.5 : 0.95) * mix(brick.x, 1.0, mortar);
		}
	}
	// Cracks run where one noise crosses another, here and there. Boards have none.
	if (kind != SIDING) {
		float some = decay_noise(p / 120.0 + 53.0);
		if (some > 0.74 - much * 0.34) {
			vec2 bent = p + (vec2(decay_noise(p / 7.0), decay_noise(p / 7.0 + 31.0)) - 0.5) * 9.0;
			float line = abs(decay_noise(bent / vec2(64.0, 88.0) + 71.0) - 0.5) * 70.0;
			light *= line < 0.5 ? mix(1.0, 0.4, detail) : 1.0;
		}
	}
	if (outside && up < 110.0) {
		// Moss and mold grow up from the ground.
		float green = decay_patches(p + 300.0, 34.0) + much * 0.3 - up / 130.0;
		if (green > 0.62) {
			colour = mix(colour, vec3(0.13, 0.17, 0.07), green > 0.72 ? 0.7 : 0.4);
		}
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
	if (wear > 0 && paint < 0.5 && upright) {
		vec2 wide = fwidth(at);
		wear_down(floor(at), height * PIXELS_PER_UNIT, 1.0 - smoothstep(0.7, 1.8, max(wide.x, wide.y)), dFdx(at), dFdy(at), colour, light);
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
