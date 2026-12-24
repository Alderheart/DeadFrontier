shader_type spatial;
render_mode cull_disabled;
// Tree crowns and trunks: a pixel-art texture laid on from the side it faces
// most, tinted by the vertex colour. Where a crown sits between the camera and
// the player, it thins out in a dither pattern so the player stays in view.

#include "res://map/pixel_size.gdshaderinc"

// Read as plain numbers, not as colour, so every renderer sees the same values.
uniform sampler2D albedo_texture : filter_linear_mipmap_anisotropic, repeat_enable;
// Pixels across the texture.
uniform float texture_pixels = 128.0;
// The texture's brightest pixel, as stored; it gets the colour at full strength.
uniform float brightest = 0.3;
uniform bool clear_view = true;
uniform vec3 player_pos;
uniform float clear_radius = 2.6;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (clear_view) {
		vec3 from = player_pos + vec3(0.0, 1.0, 0.0);
		vec3 sight = normalize(CAMERA_POSITION_WORLD - from);
		vec3 offset = world_pos - from;
		float along = dot(offset, sight);
		float off_line = length(offset - sight * along);
		float keep = along > 0.0 ? smoothstep(clear_radius * 0.6, clear_radius, off_line) : 1.0;
		// 4 x 4 ordered dither.
		int x = int(mod(FRAGCOORD.x, 4.0));
		int y = int(mod(FRAGCOORD.y, 4.0));
		int index = x + y * 4;
		float pattern[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
		if (keep < (pattern[index] + 0.5) / 16.0) {
			discard;
		}
	}
	vec3 n = abs(world_normal);
	vec2 at = n.y > max(n.x, n.z) ? world_pos.xz : (n.x > n.z ? vec2(world_pos.z, -world_pos.y) : vec2(world_pos.x, -world_pos.y));
	at *= PIXELS_PER_UNIT;
	vec2 texel = crisp(at) / texture_pixels;
	vec3 colour = read_crisp(albedo_texture, texel, dFdx(at) / texture_pixels, dFdy(at) / texture_pixels).rgb;
	float light = dot(colour, vec3(0.3, 0.59, 0.11));
	ALBEDO = COLOR.rgb * mix(0.5, 1.25, clamp(light / brightest, 0.0, 1.0));
	ROUGHNESS = 0.9;
}
