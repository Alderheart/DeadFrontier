shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// The far view's flat things (see FarCell): a card for each tree, and one for each part of
// a building that is far enough off. All corners of a card are at one spot on the ground,
// the foot of the tree or the middle of the building, and UV says which corner each is.
// Here they are moved so that the card faces the camera.
//
// A tree's card has a picture of its kind of tree seen from the side (far_trees.png, made
// by tools/make_far_trees.gd), and UV is how far to move the corner, in meters to the
// side and up. The color is the tree's own shade, half for that of the picture, and its
// alpha times sixteen holds the number of the picture and whether it is turned round.
//
// A building's card has an alpha of one. It is a box under a roof with a ridge, and what
// is drawn on the card is what that box looks like from where the camera is: the two
// walls that face it, each lit its own way, and over them the outline of the roof. So a
// building looks the same as a card and as the plain shape in far.gdshader that takes
// its place nearer by. The box is in CUSTOM0: which way its ridge runs, as an angle, half
// its length along the ridge, half its width, and how high its walls are. CUSTOM1 has how
// much the roof rises, how far the ridge ends before each end of the box (for a hip),
// and how many rows of windows there are to a floor: none for zero, and below zero the
// card is a roof alone. CUSTOM2 is the roof's color, and its alpha times 255 says more:
// 1 and 2 for a gable at the end that the ridge comes from and at the one it runs to, 4
// and 8 for a single slope: 4 if it is high on the side that the ridge's way points to
// after a quarter turn from x towards z, and 8 if on the other.

#include "res://map/far/far_hidden.gdshaderinc"
#include "res://map/far/far_surface.gdshaderinc"

uniform sampler2D pictures : source_color, filter_linear_mipmap, repeat_disable;
// How many pictures there are side by side.
uniform float kinds = 6.0;
// How much wall there is to a window, and the shortest wall that has one (FarCell has both).
uniform float window_room = 3.8;
uniform float no_windows = 2.4;

// How much of the light of its own it gives now, less at night (see Daylight).
global uniform float own_light;

// A tree: from 0 at the left to 1 at the right, and from 0 at the foot to 1 at the top.
// A building: meters to the right of its middle, and meters up from its floor.
varying vec2 place;
varying vec3 side;
// The number of a tree's picture. Below zero for a building.
varying flat float picture;
varying flat float turned;
// A building's box as the camera sees it: how much of a step along the ridge, and of
// one across it, goes sideways on the card, then half its length and half its width.
varying flat vec4 box;
// Which of its ends and of its long sides face the camera, as 1 or -1 along the ridge
// and across it.
varying flat vec2 facing;
// How high the walls are, how much the roof rises, and where the top of the roof is on
// the card: its middle and half its width.
varying flat vec4 roof_shape;
// Whether the end that faces the camera is a gable, which side a single slope is high
// on (0 for two slopes), and the rows of windows.
varying flat vec3 details;
varying flat vec3 roof_colour;
varying flat vec2 ridge_way;
// For light(): 1 on a roof.
varying float on_roof;

void vertex() {
	bool gone = is_built(UV2);
	vec3 spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 away = spot - CAMERA_POSITION_WORLD;
	side = normalize(vec3(-away.z, 0.0, away.x) + vec3(0.00001, 0.0, 0.0));
	if (COLOR.a < 0.9) {
		int code = int(COLOR.a * 16.0);
		picture = float(code / 2);
		turned = float(code % 2);
		place = vec2(UV.x > 0.0 ? 1.0 : 0.0, UV.y > 0.0 ? 1.0 : 0.0);
		// Far cells are never moved or turned, so the world's way is the mesh's way.
		VERTEX += gone ? vec3(0.0) : side * UV.x + vec3(0.0, UV.y, 0.0);
	} else {
		picture = -1.0;
		// Nearer by, far.gdshader draws it as a plain shape.
		gone = gone || !is_flat(UV2, CAMERA_POSITION_WORLD);
		ridge_way = vec2(cos(CUSTOM0.x), sin(CUSTOM0.x));
		vec2 across_way = vec2(-ridge_way.y, ridge_way.x);
		vec2 forward = normalize(away.xz + vec2(0.00001, 0.0));
		box = vec4(dot(ridge_way, side.xz), dot(across_way, side.xz), CUSTOM0.y, CUSTOM0.z);
		facing = vec2(dot(ridge_way, forward) > 0.0 ? -1.0 : 1.0, dot(across_way, forward) > 0.0 ? -1.0 : 1.0);
		float half_width = box.z * abs(box.x) + box.w * abs(box.y);
		int more = int(CUSTOM2.a * 255.0 + 0.5);
		float lean = (more & 4) != 0 ? 1.0 : ((more & 8) != 0 ? -1.0 : 0.0);
		float gable = (more & (facing.x > 0.0 ? 2 : 1)) != 0 ? 1.0 : 0.0;
		details = vec3(gable, lean, CUSTOM1.w);
		// A single slope ends at the wall that it leans on. A ridge is over the middle,
		// and shorter where an end is hipped.
		float top_at = lean != 0.0 ? lean * box.w * box.y : (CUSTOM1.y - CUSTOM1.z) * 0.5 * box.x;
		float top_width = (lean != 0.0 ? box.z : box.z - (CUSTOM1.y + CUSTOM1.z) * 0.5) * abs(box.x);
		roof_shape = vec4(CUSTOM0.w, CUSTOM1.x, top_at, max(top_width, 0.0));
		roof_colour = CUSTOM2.rgb * CUSTOM2.rgb;
		place = vec2(UV.x * half_width, UV.y * (CUSTOM0.w + CUSTOM1.x));
		VERTEX += gone ? vec3(0.0) : side * place.x + vec3(0.0, place.y, 0.0);
	}
	if (gone) {
		place = vec2(0.0);
	}
}

void fragment() {
	// Asked before anything is left out, as it is not known beside a pixel that is.
	vec2 pixel = fwidth(place);
	on_roof = 0.0;
	ROUGHNESS = 0.9;
	if (picture >= 0.0) {
		float across = turned > 0.5 ? 1.0 - place.x : place.x;
		vec4 tree = texture(pictures, vec2((clamp(across, 0.002, 0.998) + picture) / kinds, 1.0 - place.y));
		if (tree.a < 0.5) {
			discard;
		}
		// Lit as a round crown and not as the flat card it is: each clump of leaves nearby
		// is lit as if it faced out of the crown and up, never down (see TreeKit). The crown
		// is the upper part of the picture, and its heart is here.
		vec2 out_of = vec2(place.x * 2.0 - 1.0, max((place.y - 0.62) / 0.38, 0.0));
		// The way to the camera.
		vec3 towards = normalize(cross(side, vec3(0.0, 1.0, 0.0)));
		vec3 bulge = side * out_of.x + vec3(0.0, out_of.y, 0.0) + towards * sqrt(max(1.0 - dot(out_of, out_of), 0.0));
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(bulge) + vec3(0.0, 0.7, 0.0), 0.0)).xyz);
		ALBEDO = tree.rgb * COLOR.rgb * 2.0;
		// Leaves let some light through, so the shaded side is never black.
		EMISSION = ALBEDO * 0.25 * own_light;
	} else {
		float walls_top = roof_shape.x;
		float rise = roof_shape.y;
		vec2 across_way = vec2(-ridge_way.y, ridge_way.x);
		// Half of what the long sides and the ends take up on the card.
		float long_half = box.z * abs(box.x);
		float end_half = box.w * abs(box.y);
		// The middle of the end that faces the camera, on the card.
		float end_at = facing.x * box.z * box.x;
		float end_side = end_at < 0.0 ? -1.0 : 1.0;
		bool on_end = place.x * end_side > long_half - end_half;
		vec3 colour = COLOR.rgb * COLOR.rgb;
		vec3 normal = on_end ? vec3(ridge_way.x, 0.0, ridge_way.y) * facing.x : vec3(across_way.x, 0.0, across_way.y) * facing.y;
		if (place.y > walls_top) {
			float up = (place.y - walls_top) / max(rise, 0.0001);
			float half_width = long_half + end_half;
			if (rise <= 0.0 || up > 1.0 || place.x < mix(-half_width, roof_shape.z - roof_shape.w, up) || place.x > mix(half_width, roof_shape.z + roof_shape.w, up)) {
				discard;
			}
			// Under the roof an end is wall: up to the tip of a gable, or to a single slope.
			float along_end = (place.x - end_at) / (abs(box.y) < 0.0001 ? 0.0001 : box.y);
			float wall_to = details.y != 0.0 ? details.y * along_end / box.w * 0.5 + 0.5 : (details.x > 0.5 ? 1.0 - abs(place.x - end_at) / max(end_half, 0.0001) : 0.0);
			if (abs(place.x - end_at) <= end_half && up <= wall_to) {
				normal = vec3(ridge_way.x, 0.0, ridge_way.y) * facing.x;
			} else {
				// The slope that faces the camera, or the only one.
				vec2 down_way = details.y != 0.0 ? -details.y * across_way : facing.y * across_way;
				normal = normalize(vec3(down_way.x * rise, box.w * (details.y != 0.0 ? 2.0 : 1.0), down_way.y * rise));
				colour = roof_colour;
				on_roof = 1.0;
				ROUGHNESS = 0.95;
			}
		} else {
			if (details.z < 0.0) {
				discard;
			}
			colour *= foot_of_wall(place.y);
			// How far along its wall this is, from the wall's middle, and half that
			// wall's length.
			float shown = on_end ? box.y : box.x;
			shown = abs(shown) < 0.0001 ? 0.0001 : shown;
			float along = (place.x - (on_end ? end_at : -end_side * end_half)) / shown;
			float half_length = on_end ? box.w : box.z;
			// Below zero is what goes on down from the floor to the ground of a hill.
			if (details.z > 0.0 && half_length * 2.0 >= no_windows && place.y >= 0.0) {
				// As many windows as fit stand in the middle of the wall, as on the
				// plain shape (see FarCell._add_walls()).
				float room = half_length * 2.0 / window_room;
				float from = (max(floor(room + 0.5), 1.0) - room) * 0.5;
				colour = with_windows(colour, vec2(from + (along + half_length) / window_room, place.y * details.z), vec2(pixel.x / abs(shown) / window_room, pixel.y * details.z));
			}
			ROUGHNESS = 0.95;
		}
		NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
		ALBEDO = colour;
	}
}

void light() {
	float towards = dot(NORMAL, LIGHT);
	if (on_roof > 0.5) {
		float level_ground = dot((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, LIGHT);
		DIFFUSE_LIGHT += sun_on_roof(towards, level_ground) * ATTENUATION * LIGHT_COLOR / PI;
	} else {
		// What the engine does where there is no light() at all, which trees had here before
		// buildings shared their shader.
		DIFFUSE_LIGHT += max(towards, 0.0) * ATTENUATION * LIGHT_COLOR / PI;
		SPECULAR_LIGHT += shine(NORMAL, VIEW, LIGHT, ROUGHNESS, 0.04) * LIGHT_COLOR * ATTENUATION * SPECULAR_AMOUNT;
	}
}
