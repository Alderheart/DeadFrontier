shader_type spatial;
render_mode cull_disabled;
// All building walls share one mesh. Each vertex carries its floor (0 at the
// ground) in UV.x and its building's number in UV.y. UV2.x is 1 for inner walls
// upstairs, which only show in the building the player is in. UV2.y is 0 for walls,
// and for a closed garage door the number of its paint. From outside a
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
varying flat float paint;
varying float height;

const vec3 PAINTS[4] = { vec3(0.62, 0.61, 0.57), vec3(0.47, 0.42, 0.33), vec3(0.24, 0.26, 0.28), vec3(0.23, 0.14, 0.09) };

void vertex() {
	paint = UV2.y;
	height = VERTEX.y;
	bool here = abs(UV.y - active_building) < 0.5;
	fading = here && UV.x > 0.5 && abs(UV.x - level) < 0.5 ? 1.0 : 0.0;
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
	ALBEDO = albedo.rgb;
	if (paint > 0.5) {
		// Four panels with a dark joint between them, as a door that rolls up has.
		float panel = fract(height / 0.7);
		ALBEDO = PAINTS[int(paint + 0.5) - 1] * (panel < 0.1 ? 0.45 : 1.0);
	}
}
