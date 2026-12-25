shader_type spatial;
render_mode cull_disabled;
// Bridges: concrete, wood and painted steel, all from the picture of concrete that
// paths have, laid by where a face is in the world so that its pixels are the size of
// everything else's. COLOR.rgb tints it. COLOR.a says what it is: 0 concrete, 0.5 wood,
// 1 steel (see BridgeMaker). Wood has boards drawn across UV.x, in world units.

#include "res://map/pixel_size.gdshaderinc"
#include "res://map/ground/sunlit.gdshaderinc"
#include "res://map/fade_in.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile_size = 4.84;
uniform float texture_pixels = 160.0;
// The picture's average brightness, so tints keep their colour.
uniform float average = 0.5;
uniform float board_width = 0.24;

varying vec3 world_pos;
varying vec3 world_normal;

float hash(float p) {
	return fract(sin(p * 127.1) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// The far view has a bridge's road but not what carries it, so that comes in gradually.
	if (is_thinned(faded_in, FRAGCOORD.xy)) {
		discard;
	}
	// The picture as seen along the axis the face looks down most.
	vec3 facing = abs(world_normal);
	vec2 at = facing.y > 0.6 ? world_pos.xz : (facing.x > facing.z ? world_pos.zy : world_pos.xy);
	at /= tile_size;
	vec2 pixel = crisp(at * texture_pixels) / texture_pixels;
	vec3 colour = read_crisp(albedo_texture, pixel, dFdx(at), dFdy(at)).rgb / average;
	float light = dot(colour, vec3(0.3, 0.59, 0.11));
	if (COLOR.a > 0.75) {
		// Paint hides most of what is under it.
		colour = vec3(mix(1.0, light, 0.45));
	} else if (COLOR.a > 0.25) {
		// Boards, each a shade of its own, with a dark joint between them.
		float across = UV.x / board_width;
		float board = floor(across);
		float in_board = fract(across) * board_width * PIXELS_PER_UNIT;
		colour = vec3(mix(1.0, light, 0.7)) * (1.6 + 0.5 * hash(board));
		if (in_board < 1.0) {
			colour *= 0.55;
		}
	}
	// As dark as paths, which are of the same concrete (see sunlit.gdshaderinc).
	ALBEDO = colour * COLOR.rgb * IN_SUN * 1.25;
	ROUGHNESS = COLOR.a > 0.75 ? 0.6 : 0.95;
}
