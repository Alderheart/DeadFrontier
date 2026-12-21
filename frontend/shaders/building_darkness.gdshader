shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Fills every building so its inside cannot be seen. Each vertex carries its
// building's number in UV.y, and the building the player is in fades away.
// The fade is dithered so the darkness stays opaque, which is much cheaper to
// draw on phones than see-through surfaces this big.

uniform vec3 color : source_color = vec3(0.02, 0.022, 0.03);
uniform float active_building = -1.0;
uniform float reveal = 0.0;

void fragment() {
	if (abs(UV.y - active_building) < 0.5) {
		// A 4x4 ordered dither, so each pixel vanishes at its own point in the fade.
		ivec2 p = ivec2(FRAGCOORD.xy) % 4;
		float threshold = float((p.x * 4 + p.y) * 7 % 16) / 16.0 + 1.0 / 32.0;
		if (reveal > threshold) {
			discard;
		}
	}
	ALBEDO = color;
}
