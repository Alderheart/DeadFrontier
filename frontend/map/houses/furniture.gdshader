shader_type spatial;
// Furniture: its pixel-art texture, tinted by vertex colour. Only the building
// the player is in has any, so this need not hide it from outside. The top floor
// shown comes and goes with its walls and floor, in the same dither pattern.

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
	ALBEDO = colour.rgb * COLOR.rgb;
	ROUGHNESS = 0.95;
}
