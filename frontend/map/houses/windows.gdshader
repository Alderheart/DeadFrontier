shader_type spatial;
render_mode cull_disabled;
// Windows of every building. UV.x is their floor and UV.y their building's number,
// and they come and go with the walls they are on, in the same dither pattern
// (see building_walls.gdshader). UV2 is the place in the picture, whose alpha is how much
// of the view it takes. Black vertices belong to an open window, where only what is solid
// is drawn here, and the panes by window_glass.gdshader. Green ones are stained glass, which
// glows with the daylight behind it when seen from indoors.

uniform sampler2D albedo_texture : source_color, filter_nearest;
uniform float active_building = -1.0;
uniform float level = 0.0;
uniform float level_open = 1.0;
uniform float reveal = 0.0;
// As in building_walls.gdshader.
uniform float opened = -1.0;
uniform vec2 opened_from_to = vec2(0.0);
global uniform float own_light;
varying flat float stained;
varying float indoors;
varying flat float fading;
varying flat float above;
varying flat float open;

void vertex() {
	open = 1.0 - COLOR.r;
	stained = open * COLOR.g;
	indoors = -dot(NORMAL, CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	bool here = abs(UV.y - active_building) < 0.5;
	fading = here && UV.x > 0.5 && abs(UV.x - level) < 0.5 ? 1.0 : 0.0;
	above = here && UV.x > level + 0.5 ? 1.0 : 0.0;
	float height = VERTEX.y - CUSTOM0.x;
	bool built = fract(UV.x) > 0.1 && abs(UV.y - opened) < 0.5 && height > opened_from_to.x && height < opened_from_to.y;
	if (built || (above > 0.5 && reveal > 0.99)) {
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
	vec4 colour = texture(albedo_texture, UV2);
	if (open > 0.5 && colour.a < 0.95) {
		discard;
	}
	ALBEDO = colour.rgb;
	if (stained > 0.5 && indoors > 0.0) {
		EMISSION = colour.rgb * own_light * 0.9;
	}
	ROUGHNESS = 0.9;
}
