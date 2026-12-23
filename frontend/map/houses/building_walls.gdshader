shader_type spatial;
render_mode cull_disabled;
// All building walls share one mesh. Each vertex carries its floor (0 at the
// ground) in UV.x and its building's number in UV.y. UV2.x is 1 for inner walls
// upstairs, which only show in the building the player is in. From outside a
// building stands at its full height; once the player is in, the floors above
// the player's fade away. Walls never move: the camera tilts to look over them
// (see CameraRig).

uniform vec4 albedo : source_color = vec4(0.72, 0.67, 0.57, 1.0);
uniform float active_building = -1.0;
// The top floor shown, and how far it has faded in, from 0 to 1.
uniform float level = 0.0;
uniform float level_open = 1.0;
// How open the building the player is in is, from 0 to 1.
uniform float reveal = 0.0;
varying flat float fading;
varying flat float above;
uniform float floor_height = 3.6;
varying float over_floor;

void vertex() {
	bool here = abs(UV.y - active_building) < 0.5;
	fading = here && UV.x > 0.5 && abs(UV.x - level) < 0.5 ? 1.0 : 0.0;
	// Below 0 only in the strip between two floors, which reads as a ledge.
	over_floor = UV.x > 0.5 ? VERTEX.y - UV.x * floor_height : 1.0;
	above = here && UV.x > level + 0.5 ? 1.0 : 0.0;
	bool inner = UV2.x > 0.5;
	if (above > 0.5 ? inner || reveal > 0.99 : inner && !here) {
		VERTEX = vec3(0.0); // no size, so not drawn
	}
}

void fragment() {
	if (fading > 0.5 || above > 0.5) {
		// Dithered like the floors and the darkness, so it stays opaque.
		ivec2 p = ivec2(FRAGCOORD.xy) % 4;
		float threshold = float((p.x * 4 + p.y) * 7 % 16) / 16.0 + 1.0 / 32.0;
		if (above > 0.5 ? reveal > threshold : level_open < threshold) {
			discard;
		}
	}
	ALBEDO = albedo.rgb * (over_floor < 0.0 ? 0.45 : 1.0);
}
