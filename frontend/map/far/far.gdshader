shader_type spatial;
render_mode shadows_disabled;
// The far view's buildings, roads and land (see FarView and FarCell): plain colors, one
// mesh for many chunks. The color of a vertex is what the same thing adds up to nearby
// (see FarLook), stored as a square root. Its alpha times five says what it is:
// 0 ground, 1 a strip of road or path, 2 a wall, 3 a roof, 4 water, 5 anything else,
// such as a steeple, which is never a card.
//
// Only fronts are drawn. Two houses in a row share a wall, and what each shows of it is
// behind the other's front, so nothing flickers there.

#include "res://map/far/far_hidden.gdshaderinc"
#include "res://map/far/far_surface.gdshaderinc"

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

// Bare ground, as it looks from afar.
uniform vec3 ground = vec3(0.3);

varying flat int kind;

void vertex() {
	kind = int(COLOR.a * 5.0 + 0.5);
	// From far enough off a building is a card (see far_cards.gdshader), and not this.
	bool as_card = (kind == WALL || kind == ROOF) && is_flat(UV2, CAMERA_POSITION_WORLD);
	if (is_built(UV2) || as_card) {
		VERTEX = vec3(0.0); // no size, so not drawn
	}
}

void fragment() {
	vec3 colour = COLOR.rgb * COLOR.rgb;
	ROUGHNESS = 0.95;
	if (kind == WALL) {
		// UV.y is the height above the ground, less where a floor is higher than
		// floor_height and its windows are too. UV.x counts the windows along the wall.
		colour *= foot_of_wall(UV.y);
		// Below zero is what goes on down from the floor to the ground of a hill.
		if (UV.x > NO_WINDOWS && UV.y >= 0.0) {
			colour = with_windows(colour, UV, fwidth(UV));
		}
	} else if (kind == STRIP) {
		// UV.x runs from -1 to 1 across. A road thinner than a pixel flickers as the
		// camera moves, so it fades into the grass before that.
		colour = mix(colour, ground, smoothstep(1.0, 3.0, fwidth(UV.x)));
	} else if (kind == WATER) {
		ROUGHNESS = WATER_ROUGHNESS;
		SPECULAR = WATER_SPECULAR;
	}
	if (kind == WATER) {
		// Level, whatever it lies on.
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	}
	ALBEDO = colour;
}

void light() {
	float towards = dot(NORMAL, LIGHT);
	if (kind == ROOF) {
		float level_ground = dot((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, LIGHT);
		DIFFUSE_LIGHT += sun_on_roof(towards, level_ground) * ATTENUATION * LIGHT_COLOR / PI;
	} else {
		// What the engine does for the shaders nearby.
		DIFFUSE_LIGHT += max(towards, 0.0) * ATTENUATION * LIGHT_COLOR / PI;
		float head_on = kind == WATER ? 0.16 * WATER_SPECULAR * WATER_SPECULAR : 0.04;
		SPECULAR_LIGHT += shine(NORMAL, VIEW, LIGHT, ROUGHNESS, head_on) * LIGHT_COLOR * ATTENUATION * SPECULAR_AMOUNT;
	}
}
