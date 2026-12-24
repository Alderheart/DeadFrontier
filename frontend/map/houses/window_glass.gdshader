shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// The panes of open windows: see windows.gdshader for what the vertices carry. From
// outside, glass is darker, and more so at a slant and from afar, as it mirrors the sky.
// That also hides that rooms are only furnished nearby (see Town).

uniform sampler2D albedo_texture : source_color, filter_nearest;
uniform float active_building = -1.0;
uniform float level = 0.0;
uniform float level_open = 1.0;
uniform float reveal = 0.0;
// Between these distances the rooms behind it fade from view.
uniform float clear_to = 14.0;
uniform float dark_from = 30.0;
varying flat float shown;
varying vec3 at;
varying flat vec3 way_out;

void vertex() {
	bool here = abs(UV.y - active_building) < 0.5;
	shown = !here || UV.x < level - 0.5 ? 1.0 : UV.x > level + 0.5 ? 1.0 - reveal : level_open;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way_out = NORMAL;
}

void fragment() {
	vec4 colour = texture(albedo_texture, UV2);
	if (colour.a > 0.95 || colour.a < 0.05) {
		discard; // solid, or no glass left
	}
	vec3 to_camera = CAMERA_POSITION_WORLD - at;
	float away = length(to_camera);
	float facing = dot(way_out, to_camera) / away;
	float cover = colour.a;
	if (facing > 0.0) {
		cover = mix(cover, 0.8, pow(1.0 - facing, 3.0));
		cover = mix(cover, 0.93, smoothstep(clear_to, dark_from, away));
	} else {
		cover *= 0.4;
	}
	ALBEDO = colour.rgb;
	ROUGHNESS = 0.9;
	ALPHA = cover * shown;
}
