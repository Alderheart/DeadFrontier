shader_type spatial;
render_mode shadows_disabled;
// The far view's buildings, roads and land (see FarView and FarCell): plain colors, one
// mesh for many chunks. The color of a vertex is what the same thing adds up to nearby
// (see FarLook), stored as a square root. Its alpha times five says what it is:
// 0 ground, 1 a strip of road or path, 2 a wall, 3 a roof, 4 water, 5 anything else.
//
// Only fronts are drawn. Two houses in a row share a wall, and what each shows of it is
// behind the other's front, so nothing flickers there.

#include "res://map/far/far_hidden.gdshaderinc"

const int GROUND = 0;
const int STRIP = 1;
const int WALL = 2;
const int ROOF = 3;
const int WATER = 4;
// A wall with windows has more than this in UV.x.
const float NO_WINDOWS = -5.0;
// What Town gives its water: how rough it is, and how much it mirrors head-on, which
// is 0.16 times its metallic_specular squared.
const float WATER_ROUGHNESS = 0.15;
const float WATER_SPECULAR = 0.8;

// The frame of a window and what is inside it, as they look from afar, and bare ground.
uniform vec3 frame = vec3(0.75);
uniform vec3 pane = vec3(0.25);
uniform vec3 ground = vec3(0.3);
// From one floor to the next, and where on it a window begins and ends: HousePlan
// and Windows have these.
uniform float floor_height = 4.0;
uniform vec2 window_height = vec2(0.95, 2.7);
// Where it begins and ends from side to side, as shares of the stretch of wall that
// each window has to itself (FarCell.WINDOW_ROOM).
uniform vec2 window_width = vec2(0.29, 0.71);
// How wide its frame is: as such a share, and in meters up and down.
uniform vec2 frame_width = vec2(0.033, 0.125);
// As roofs nearby (roof.gdshader).
uniform float contrast = 0.8;

varying flat int kind;
// How high above the ground, in meters.
varying float height;

// 1 inside a stretch from `from` to `to`, blended over one pixel, which is `pixel` wide.
float within(float at, float from, float to, float pixel) {
	return clamp((at - from) / pixel + 0.5, 0.0, 1.0) * clamp((to - at) / pixel + 0.5, 0.0, 1.0);
}

void vertex() {
	kind = int(COLOR.a * 5.0 + 0.5);
	// Cells are not moved or turned, and the ground is level.
	height = VERTEX.y;
	if (is_built(UV2)) {
		VERTEX = vec3(0.0); // no size, so not drawn
	}
}

void fragment() {
	vec3 colour = COLOR.rgb * COLOR.rgb;
	ROUGHNESS = 0.95;
	if (kind == WALL) {
		// Rain splashes dirt up the foot of a building, as in building_walls.gdshader.
		colour *= mix(0.72, 1.0, smoothstep(-0.06, 0.79, height));
		if (UV.x > NO_WINDOWS) {
			// UV.x counts the windows along the wall. UV.y is the height, less where
			// a floor is higher than floor_height and its windows are too.
			vec2 pixel = max(fwidth(UV), vec2(0.0001));
			vec2 at = vec2(fract(UV.x), mod(UV.y, floor_height));
			float window = within(at.x, window_width.x, window_width.y, pixel.x) * within(at.y, window_height.x, window_height.y, pixel.y);
			float glass = within(at.x, window_width.x + frame_width.x, window_width.y - frame_width.x, pixel.x) * within(at.y, window_height.x + frame_width.y, window_height.y - frame_width.y, pixel.y);
			// Rows of windows that are a pixel or two each would sparkle, so from there
			// on the wall takes the color that it and its windows add up to.
			vec2 share = vec2(window_width.y - window_width.x, (window_height.y - window_height.x) / floor_height);
			vec2 rim = vec2(frame_width.x, frame_width.y / floor_height) * 2.0;
			float sharp = 1.0 - smoothstep(0.2, 0.5, max(pixel.x, pixel.y / floor_height));
			window = mix(share.x * share.y, window, sharp);
			glass = mix((share.x - rim.x) * (share.y - rim.y), glass, sharp);
			colour = colour * (1.0 - window) + frame * (window - glass) + pane * glass;
		}
	} else if (kind == STRIP) {
		// UV.x runs from -1 to 1 across. A road thinner than a pixel flickers as the
		// camera moves, so it fades into the grass before that.
		colour = mix(colour, ground, smoothstep(1.0, 3.0, fwidth(UV.x)));
	} else if (kind == WATER) {
		ROUGHNESS = WATER_ROUGHNESS;
		SPECULAR = WATER_SPECULAR;
	}
	if (kind == GROUND || kind == STRIP || kind == WATER) {
		// Lit from above whichever way its triangles face, like the ground nearby.
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	}
	ALBEDO = colour;
}

void light() {
	float towards = dot(NORMAL, LIGHT);
	if (kind == ROOF) {
		// What roof.gdshader does: a slope shows how much more or less sun it gets
		// than level ground, and has no shine.
		float level_ground = dot((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, LIGHT);
		DIFFUSE_LIGHT += max(towards + (towards - level_ground) * contrast, 0.0) * ATTENUATION * LIGHT_COLOR / PI;
	} else {
		// What the engine does for the shaders nearby, which have no light() of their
		// own. Its faint shine makes up half the light on a road, so it cannot be left out.
		float lit = max(towards, 0.0);
		DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
		vec3 half_way = normalize(VIEW + LIGHT);
		float to_half = clamp(dot(NORMAL, half_way), 0.0, 1.0);
		float seen = max(dot(NORMAL, VIEW), 0.0001);
		float alpha = ROUGHNESS * ROUGHNESS;
		float spread = to_half * alpha;
		float lobe = alpha / (1.0 - to_half * to_half + spread * spread);
		float facets = lobe * lobe / PI;
		float hidden = 0.5 / mix(2.0 * lit * seen, lit + seen, alpha);
		float glance = 1.0 - clamp(dot(LIGHT, half_way), 0.0, 1.0);
		float head_on = kind == WATER ? 0.16 * WATER_SPECULAR * WATER_SPECULAR : 0.04;
		float mirror = head_on + (1.0 - head_on) * glance * glance * glance * glance * glance;
		SPECULAR_LIGHT += lit * facets * mirror * hidden * LIGHT_COLOR * ATTENUATION * SPECULAR_AMOUNT;
	}
}
