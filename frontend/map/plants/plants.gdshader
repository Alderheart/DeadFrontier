shader_type spatial;
render_mode cull_disabled;
// Tufts of grass and flowers: flat pictures with see-through gaps, with their
// green parts in the vertex colour, so that they match the ground they grow on.

#include "res://map/fade_in.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_disable;
// The average brightness of the ground's grass, which is painted in the same greens.
uniform float average = 0.1;
// A little lighter than the ground, or tufts are lost in it on a small screen.
uniform float lift = 1.25;

void fragment() {
	vec4 colour = texture(albedo_texture, UV);
	if (colour.a < 0.5 || is_thinned(faded_in, FRAGCOORD.xy)) {
		discard;
	}
	// Lit from above like the ground, whichever side is seen.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	bool green = colour.g > colour.r && colour.g > colour.b;
	float light = dot(colour.rgb, vec3(0.3, 0.59, 0.11));
	// No alpha means the ground shows its grass as painted.
	vec3 grass = COLOR.a < 0.5 ? colour.rgb * COLOR.rgb : pow(COLOR.rgb, vec3(2.2)) * light / average;
	ALBEDO = green ? grass * lift : colour.rgb;
	ROUGHNESS = 0.95;
}
