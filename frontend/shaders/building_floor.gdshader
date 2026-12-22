shader_type spatial;
render_mode cull_disabled;
// Floors and stairs of every building, coloured by vertex. UV.x is the floor
// they are on (0 at the ground) and UV.y their building's number. UV2.x is 1
// for things only seen with the building open. Like the walls, upper floors
// show only in the building the player is in, up to the player's floor.

uniform float active_building = -1.0;
uniform float floor_height = 3.6;
uniform float level = 0.0;
uniform float level_open = 1.0;
varying flat float fading;

void vertex() {
	bool here = abs(UV.y - active_building) < 0.5;
	fading = here && UV.x > 0.5 && abs(UV.x - level) < 0.5 ? 1.0 : 0.0;
	if (!here && (UV.x > 0.5 || UV2.x > 0.5) || UV.x > level + 0.5) {
		VERTEX = vec3(0.0); // no size, so not drawn
	}
}

void fragment() {
	if (fading > 0.5) {
		// Dithered like the darkness, so it stays opaque.
		ivec2 p = ivec2(FRAGCOORD.xy) % 4;
		float threshold = float((p.x * 4 + p.y) * 7 % 16) / 16.0 + 1.0 / 32.0;
		if (level_open < threshold) {
			discard;
		}
	}
	// A softer curve than the true one (2.2), so floors stay readable at night.
	ALBEDO = pow(COLOR.rgb, vec3(1.6));
}
