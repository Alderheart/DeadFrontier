shader_type spatial;
render_mode cull_disabled;
// Floors and stairs of every building, coloured by vertex. UV.x is the floor
// they are on (0 at the ground) and UV.y their building's number. Like
// the walls, all of them show in a closed building, and those above the player's
// fade away in the one the player is in.

uniform float active_building = -1.0;
uniform float level = 0.0;
uniform float level_open = 1.0;
uniform float reveal = 0.0;
varying flat float fading;
varying flat float above;

void vertex() {
	bool here = abs(UV.y - active_building) < 0.5;
	fading = here && UV.x > 0.5 && abs(UV.x - level) < 0.5 ? 1.0 : 0.0;
	above = here && UV.x > level + 0.5 ? 1.0 : 0.0;
	if (above > 0.5 && reveal > 0.99) {
		VERTEX = vec3(0.0); // no size, so not drawn
	}
}

void fragment() {
	if (fading > 0.5 || above > 0.5) {
		// Dithered, so it stays opaque.
		ivec2 p = ivec2(FRAGCOORD.xy) % 4;
		float threshold = float((p.x * 4 + p.y) * 7 % 16) / 16.0 + 1.0 / 32.0;
		if (above > 0.5 ? reveal > threshold : level_open < threshold) {
			discard;
		}
	}
	// A softer curve than the true one (2.2), so floors stay readable at night.
	ALBEDO = pow(COLOR.rgb, vec3(1.6));
}
