shader_type spatial;
// Furniture: its pixel-art texture, tinted by vertex colour. The floors of the
// building the player is in come and go with their walls, in the same dither
// pattern. In the mesh for closed buildings, UV2.y is the building's number, and
// the one the player is in is left out, because Town draws that.

uniform sampler2D albedo_texture : source_color, filter_nearest;
uniform float level_open = 1.0;
uniform float active_building = -1.0;

void vertex() {
	if (abs(UV2.y - active_building) < 0.5) {
		VERTEX = vec3(0.0); // no size, so not drawn
	}
}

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
