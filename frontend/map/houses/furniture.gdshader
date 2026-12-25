shader_type spatial;
// Furniture: its pixel-art texture, tinted by vertex colour. The floors of the
// building the player is in come and go with their walls, in the same dither
// pattern.

#include "res://map/loot.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_nearest;
uniform float level_open = 1.0;

void fragment() {
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	float threshold = float((p.x * 4 + p.y) * 7 % 16) / 16.0 + 1.0 / 32.0;
	if (level_open < threshold) {
		discard;
	}
	vec4 colour = texture(albedo_texture, UV);
	if (colour.a < 0.5) {
		discard; // between the streaks on a shower's glass
	}
	float glow = loot_glow(UV2, COLOR.a, length(VERTEX));
	ALBEDO = mix(colour.rgb * COLOR.rgb, LOOT_YELLOW, glow);
	EMISSION = LOOT_YELLOW * glow * LOOT_SHINE;
	ROUGHNESS = 0.95;
}
