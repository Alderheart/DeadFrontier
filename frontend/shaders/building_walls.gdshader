shader_type spatial;
render_mode cull_disabled;
// All building walls share one mesh. Each vertex carries its building's number
// in UV.y, 1 in UV.x if it is above a doorway, and the middle of its wall in UV2.
// Inside a building, its walls between the player and the camera drop low.

uniform vec4 albedo : source_color = vec4(0.72, 0.67, 0.57, 1.0);
uniform float active_building = -1.0;
uniform float cut = 0.0;
uniform vec2 player_xz;
uniform vec2 to_camera = vec2(0.0, 1.0);
uniform float low_height = 0.36;

void vertex() {
	if (cut > 0.0 && abs(UV.y - active_building) < 0.5) {
		float ahead = dot(UV2 - player_xz, to_camera);
		float lower = smoothstep(-0.3, 0.3, ahead) * cut;
		float target = UV.x > 0.5 ? -0.05 : min(VERTEX.y, low_height);
		VERTEX.y = mix(VERTEX.y, target, lower);
	}
}

void fragment() {
	ALBEDO = albedo.rgb;
}
