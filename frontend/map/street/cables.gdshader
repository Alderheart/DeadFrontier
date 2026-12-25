shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, shadows_disabled, depth_draw_never;
// Cables between power poles: flat strips that always face the camera (see
// PowerLines.draw()). Far away a real one is thinner than a pixel and would break up into
// dots, so there it stays about a pixel wide and gets fainter instead.

uniform vec3 color : source_color = vec3(0.12, 0.12, 0.13);
uniform float least_pixels = 1.3;
uniform float faintest = 0.4;

varying float strength;

void vertex() {
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 way = mat3(MODELVIEW_MATRIX) * NORMAL;
	vec3 side = cross(way, at.xyz);
	side = length(side) > 0.0001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	float pixel = 2.0 * max(-at.z, 0.0) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float half_width = max(UV.y, pixel * least_pixels * 0.5);
	strength = max(UV.y / half_width, faintest);
	VERTEX = at.xyz + side * UV.x * half_width;
	// Lit from above, whichever way it faces.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = strength;
}
