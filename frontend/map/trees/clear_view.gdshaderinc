// From above, greenery between the camera and the player thins out in a dither pattern, so
// that the player stays in view. Through the player's own eyes nothing does.
uniform bool clear_view = true;
uniform vec3 player_pos;
uniform float clear_radius = 2.6;

bool is_cleared(vec3 at, vec3 camera, vec2 screen) {
	if (!clear_view) {
		return false;
	}
	vec3 from = player_pos + vec3(0.0, 1.0, 0.0);
	vec3 sight = normalize(camera - from);
	vec3 offset = at - from;
	float along = dot(offset, sight);
	float off_line = length(offset - sight * along);
	float keep = along > 0.0 ? smoothstep(clear_radius * 0.6, clear_radius, off_line) : 1.0;
	// 4 x 4 ordered dither.
	int index = int(mod(screen.x, 4.0)) + int(mod(screen.y, 4.0)) * 4;
	float pattern[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return keep < (pattern[index] + 0.5) / 16.0;
}
