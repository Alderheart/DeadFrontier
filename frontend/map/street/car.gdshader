shader_type spatial;
render_mode cull_disabled;
// Cars. Bodywork is grey in the texture with half its alpha, and takes its color
// from the vertices, or from `paint` for a car drawn on its own. Glass, rust,
// tires and the rest keep their own. As with street objects, whatever is between
// the camera and the player thins out in a dither pattern so the player stays in
// view.

#include "res://map/loot.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_nearest;
uniform vec3 paint : source_color = vec3(1.0);
uniform vec3 player_pos;
uniform float clear_radius = 1.7;
// For whoever sits in it: the glass is left out. Its colors are GLASS and SHINE in
// tools/make_cars.gd.
uniform bool from_inside = false;
const vec3 GLASS[6] = vec3[6](vec3(16.0, 23.0, 28.0), vec3(24.0, 35.0, 42.0), vec3(34.0, 50.0, 59.0),
		vec3(50.0, 71.0, 82.0), vec3(93.0, 120.0, 132.0), vec3(134.0, 160.0, 170.0));

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 from = player_pos + vec3(0.0, 1.0, 0.0);
	vec3 sight = normalize(CAMERA_POSITION_WORLD - from);
	vec3 offset = world_pos - from;
	float along = dot(offset, sight);
	float off_line = length(offset - sight * along);
	float keep = along > 0.4 ? smoothstep(clear_radius * 0.5, clear_radius, off_line) : 1.0;
	// 4 x 4 ordered dither.
	int index = int(mod(FRAGCOORD.x, 4.0)) + int(mod(FRAGCOORD.y, 4.0)) * 4;
	float pattern[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	if (keep < (pattern[index] + 0.5) / 16.0) {
		discard;
	}
	vec4 colour = texture(albedo_texture, UV);
	if (from_inside && colour.a > 0.75) {
		// Browsers get the colors as they are in the picture, and other renderers linear ones.
		vec3 shown = colour.rgb;
		if (!OUTPUT_IS_SRGB) {
			shown = mix(shown * 12.92, 1.055 * pow(shown, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, shown));
		}
		for (int i = 0; i < 6; i++) {
			if (distance(shown * 255.0, GLASS[i]) < 2.5) {
				discard;
			}
		}
	}
	float glow = from_inside ? 0.0 : loot_glow(UV2, COLOR.a, length(VERTEX));
	ALBEDO = mix(colour.a < 0.75 ? colour.rgb * COLOR.rgb * paint : colour.rgb, LOOT_YELLOW, glow);
	EMISSION = LOOT_YELLOW * glow * LOOT_SHINE;
	ROUGHNESS = 0.9;
}
