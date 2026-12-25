shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, shadows_disabled, depth_draw_never;
// Power poles and the cables between them from afar: each is a strip along a line that
// always faces the camera, as cables are nearby (see cables.gdshader). A pole is three or
// four such lines. One thinner than a pixel stays about a pixel wide and gets fainter
// instead, and all of them come out of the air gradually, between `gone_at` and
// `whole_at`: a pole 12 m high that is there from one frame to the next is seen at once.
//
// The normal is the way a line runs, UV.x which side of it a corner is on, UV.y half its
// thickness, and UV2 its chunk. The color says what it is made of in red, and in green
// whether it stands upright.

#include "res://map/far/far_hidden.gdshaderinc"

// Dark cable, weathered wood, and the gray steel of a transformer.
uniform vec3 cable : source_color = vec3(0.12, 0.12, 0.13);
uniform vec3 wood : source_color = vec3(0.46, 0.405, 0.34);
uniform vec3 steel : source_color = vec3(0.392, 0.424, 0.451);
uniform float least_pixels = 1.3;
uniform float faintest = 0.4;
// How far from the camera a line is all there, and where there is none of it left.
uniform float whole_at = 140.0;
uniform float gone_at = 190.0;

varying float strength;
varying vec3 colour;
varying float upright;
varying vec3 facing;
// Handed from fragment() to light().
varying float round;

void vertex() {
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 way = mat3(MODELVIEW_MATRIX) * NORMAL;
	vec3 side = cross(way, at.xyz);
	side = length(side) > 0.0001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	float pixel = 2.0 * max(-at.z, 0.0) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float half_width = max(UV.y, pixel * least_pixels * 0.5);
	strength = max(UV.y / half_width, faintest) * (1.0 - smoothstep(whole_at, gone_at, length(at.xyz)));
	// No width where the chunk is built and draws its own, so nothing is drawn.
	if (is_built(UV2)) {
		half_width = 0.0;
	}
	colour = COLOR.r < 0.25 ? cable : (COLOR.r < 0.75 ? wood : steel);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	// What lies level is lit from above, whichever way it faces. What stands is round:
	// its normal points at the camera, and light() works out the rest.
	vec3 towards = normalize(-at.xyz - up * dot(-at.xyz, up) + vec3(0.0, 0.0, 0.0001));
	upright = COLOR.g;
	facing = upright > 0.5 ? towards : up;
	NORMAL = facing;
	VERTEX = at.xyz + side * UV.x * half_width;
}

void fragment() {
	ALBEDO = colour;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = strength;
	round = upright;
	// A strip is seen from either side, and the engine would turn the normal round for
	// one of them.
	NORMAL = normalize(facing);
}

void light() {
	float lit = max(dot(NORMAL, LIGHT), 0.0);
	if (round > 0.5) {
		// The half of a round post that is seen, taken together: 0.785 of full light with
		// the sun behind the camera, a quarter with the sun to one side, none against it.
		float level = sqrt(max(1.0 - pow(dot(LIGHT, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 2.0), 0.0));
		float turn = level > 0.001 ? clamp(dot(NORMAL, LIGHT) / level, -1.0, 1.0) : 0.0;
		lit = level * 0.785 * pow(0.5 + 0.5 * turn, 1.5);
	}
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
