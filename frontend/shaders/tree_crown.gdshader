shader_type spatial;
render_mode cull_disabled;
// Tree crowns, coloured per vertex. Where a crown sits between the camera and
// the player, it thins out in a dither pattern so the player stays in view.

uniform vec3 player_pos;
uniform float clear_radius = 2.6;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 from = player_pos + vec3(0.0, 1.0, 0.0);
	vec3 sight = normalize(CAMERA_POSITION_WORLD - from);
	vec3 offset = world_pos - from;
	float along = dot(offset, sight);
	float off_line = length(offset - sight * along);
	float keep = along > 0.0 ? smoothstep(clear_radius * 0.6, clear_radius, off_line) : 1.0;
	// 4 x 4 ordered dither.
	int x = int(mod(FRAGCOORD.x, 4.0));
	int y = int(mod(FRAGCOORD.y, 4.0));
	int index = x + y * 4;
	float pattern[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	if (keep < (pattern[index] + 0.5) / 16.0) {
		discard;
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
}
