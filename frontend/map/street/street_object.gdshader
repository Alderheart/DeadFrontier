shader_type spatial;
render_mode cull_disabled;
// Street objects and fences: their pixel-art texture, with holes where it is clear,
// as in a bus shelter's glass, and tinted by the vertex color where there is one. Like tree crowns, whatever is between the camera and
// the player thins out in a dither pattern so the player stays in view.

#include "res://map/fade_in.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_nearest;
uniform vec3 player_pos;
uniform float clear_radius = 1.7;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 colour = texture(albedo_texture, UV);
	if (colour.a < 0.5) {
		discard;
	}
	vec3 from = player_pos + vec3(0.0, 1.0, 0.0);
	vec3 sight = normalize(CAMERA_POSITION_WORLD - from);
	vec3 offset = world_pos - from;
	float along = dot(offset, sight);
	float off_line = length(offset - sight * along);
	float keep = along > 0.4 ? smoothstep(clear_radius * 0.5, clear_radius, off_line) : 1.0;
	// Less of it is there too while its chunk fades in.
	if (is_thinned(min(keep, faded_in), FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = colour.rgb * COLOR.rgb;
	ROUGHNESS = 0.95;
}
