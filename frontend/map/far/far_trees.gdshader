shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// The far view's trees (see FarCell): a card for each, with a picture of its kind of tree
// seen from the side (far_trees.png, made by tools/make_far_trees.gd). All corners of a
// card are at the foot of its tree. UV says how far to move each, in meters to the side
// and up, and here they are moved so that the card faces the camera. The color is the
// tree's own shade, half for that of the picture, and its alpha times sixteen holds the
// number of the picture and whether it is turned round.

#include "res://map/far/far_hidden.gdshaderinc"

uniform sampler2D pictures : source_color, filter_linear_mipmap, repeat_disable;
// How many pictures there are side by side.
uniform float kinds = 6.0;

// How much of the light of its own it gives now, less at night (see Daylight).
global uniform float own_light;

varying vec2 place;
varying vec3 side;
varying flat float picture;
varying flat float turned;

void vertex() {
	int code = int(COLOR.a * 16.0);
	picture = float(code / 2);
	turned = float(code % 2);
	vec3 foot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 away = foot - CAMERA_POSITION_WORLD;
	side = normalize(vec3(-away.z, 0.0, away.x) + vec3(0.00001, 0.0, 0.0));
	// From 0 at the left to 1 at the right, and from 0 at the foot to 1 at the top.
	place = vec2(UV.x > 0.0 ? 1.0 : 0.0, UV.y > 0.0 ? 1.0 : 0.0);
	// Far cells are never moved or turned, so the world's way is the mesh's way.
	VERTEX += is_built(UV2) ? vec3(0.0) : side * UV.x + vec3(0.0, UV.y, 0.0);
	if (is_built(UV2)) {
		place = vec2(0.0);
	}
}

void fragment() {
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
	ROUGHNESS = 0.9;
}
