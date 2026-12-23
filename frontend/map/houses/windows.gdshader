shader_type spatial;
render_mode cull_disabled;
// Windows of every building. UV.x is their floor and UV.y their building's number,
// and they come and go with the walls they are on, in the same dither pattern
// (see building_walls.gdshader). UV2 is the place in the picture.

uniform sampler2D albedo_texture : source_color, filter_nearest;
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
		ivec2 p = ivec2(FRAGCOORD.xy) % 4;
		float threshold = float((p.x * 4 + p.y) * 7 % 16) / 16.0 + 1.0 / 32.0;
		if (above > 0.5 ? reveal > threshold : level_open < threshold) {
			discard;
		}
	}
	ALBEDO = texture(albedo_texture, UV2).rgb;
	ROUGHNESS = 0.9;
}
