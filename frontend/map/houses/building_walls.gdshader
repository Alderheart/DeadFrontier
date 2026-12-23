shader_type spatial;
render_mode cull_disabled;
// All building walls share one mesh. Each vertex carries its building's number
// in UV.y, and the middle of its piece of wall in UV2. UV.x is twice its floor
// (0 at the ground), plus 1 if it is above a doorway.
// Inside a building, walls between the player and the camera drop low. Upper
// floors only show in the building the player is in, up to the player's floor.

uniform vec4 albedo : source_color = vec4(0.72, 0.67, 0.57, 1.0);
uniform float active_building = -1.0;
uniform float cut = 0.0;
uniform vec2 player_xz;
uniform vec2 to_camera = vec2(0.0, 1.0);
uniform float low_height = 0.36;
uniform float floor_height = 3.6;
// The top floor shown, and how far it has risen, from 0 to 1.
uniform float level = 0.0;
uniform float level_open = 1.0;

void vertex() {
	float own = floor(UV.x / 2.0 + 0.1);
	bool lintel = UV.x - own * 2.0 > 0.5;
	bool here = abs(UV.y - active_building) < 0.5;
	float base = own * floor_height;
	bool top = here && abs(own - level) < 0.5;
	if (own > 0.5 && (!here || own > level + 0.5)) {
		VERTEX = vec3(0.0); // no size, so not drawn
	} else if (here && cut > 0.0) {
		float ahead = dot(UV2 - player_xz, to_camera);
		// Floors below stand whole again once this one is over them.
		float lower = smoothstep(-0.3, 0.3, ahead) * cut * (top ? 1.0 : 1.0 - level_open);
		float target = lintel ? base - 0.05 : min(VERTEX.y, base + low_height);
		VERTEX.y = mix(VERTEX.y, target, lower);
	}
	if (top && own > 0.5) {
		VERTEX.y = mix(min(VERTEX.y, base - 0.1), VERTEX.y, level_open);
	}
}

void fragment() {
	ALBEDO = albedo.rgb;
}
