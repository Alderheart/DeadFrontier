shader_type spatial;
// Plain boxes that bring their own colors, such as fences and crates: what a standard
// material with the vertex color as its color draws, and it can fade in.

#include "res://map/fade_in.gdshaderinc"

void fragment() {
	if (is_thinned(faded_in, FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = COLOR.rgb;
}
