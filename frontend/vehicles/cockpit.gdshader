shader_type spatial;
render_mode cull_disabled;
// The inside of a car: the color of each face, broken up into pixels. They stay put on
// the car, as they are cut from where a spot is on it.

const float PIXELS = 66.0; // to a meter, as it is seen from up close

varying vec3 spot;
varying vec3 tint;

void vertex() {
	spot = VERTEX;
	tint = COLOR.rgb;
}

float speck(vec3 at) {
	return fract(sin(dot(at, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	// Off the faces, or those that lie right on the edge of a pixel would flicker.
	vec3 cell = floor(spot * PIXELS + 0.37);
	vec3 color = OUTPUT_IS_SRGB ? tint : pow(tint, vec3(2.2));
	ALBEDO = color * mix(0.85, 1.15, speck(cell));
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
