shader_type spatial;
render_mode cull_disabled;
// Roofs of all buildings share one mesh. Each vertex carries the floor its roof
// counts as in UV.x (one above the highest under it) and its building's number in
// UV.y, and fades like the walls. UV2 is the place on the slope in meters, across it and
// up it. The color is the roof's own, and its alpha times ten says what covers it
// (RoofMaker.Cover).
//
// roof_tiles.png holds a square for each kind of tile. Red is how light a pixel is,
// green a number for the tile it is in, and blue is set where that tile began in the
// square to the left. The number picks the tile's shade, a different one in each
// repeat, so the repeat does not show.

uniform sampler2D tiles : filter_nearest, repeat_enable;
uniform float kinds = 4.0;
// Meters across one square.
uniform float square_size = 7.0;
uniform float active_building = -1.0;
uniform float level = 0.0;
uniform float level_open = 1.0;
uniform float reveal = 0.0;
// Seen from almost straight above, slopes look alike. So how much more or less sun
// each one gets than level ground does is made larger by this, wherever the sun is.
uniform float contrast = 0.8;
varying flat float fading;
varying flat float above;
varying flat float kind;
// A whole number and flat, because luck() makes a tiny difference between two pixels
// into another shade, and tiles would flicker as the camera moves.
varying flat float building;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	kind = floor(COLOR.a * 10.0 + 0.5);
	building = mod(floor(UV.y + 0.5), 101.0);
	bool here = abs(UV.y - active_building) < 0.5;
	fading = here && abs(UV.x - level) < 0.5 ? 1.0 : 0.0;
	above = here && UV.x > level + 0.5 ? 1.0 : 0.0;
	if (above > 0.5 && reveal > 0.99) {
		VERTEX = vec3(0.0); // no size, so not drawn
	}
}

void fragment() {
	if (fading > 0.5 || above > 0.5) {
		// Dithered like the walls, so it stays opaque.
		ivec2 p = ivec2(FRAGCOORD.xy) % 4;
		float threshold = float((p.x * 4 + p.y) * 7 % 16) / 16.0 + 1.0 / 32.0;
		if (above > 0.5 ? reveal > threshold : level_open < threshold) {
			discard;
		}
	}
	vec3 colour = pow(COLOR.rgb, vec3(2.2));
	if (kind < 3.5) {
		// Up the slope is up in the picture.
		vec2 at = vec2(UV2.x, -UV2.y) / square_size;
		vec2 cell = floor(at);
		vec2 f = at - cell;
		vec3 pixel = texture(tiles, vec2((f.x + kind) / kinds, f.y)).rgb;
		cell.x -= step(0.5, pixel.b);
		float luck = hash(mod(cell, 64.0) + floor(pixel.g * 255.0 + 0.5) * vec2(0.37, 0.73) + building);
		// Most tiles are close to the roof's color, and a few much darker or lighter.
		float shade = mix(0.78, 1.22, luck) * (luck > 0.95 ? 1.18 : (luck < 0.06 ? 0.75 : 1.0));
		float warm = fract(luck * 17.0) - 0.5;
		colour *= mix(1.0, shade, kind < 2.5 ? 1.0 : 0.15) * pixel.r * 1.6;
		colour *= vec3(1.0 + warm * 0.2, 1.0, 1.0 - warm * 0.2);
	}
	ALBEDO = colour;
	ROUGHNESS = 0.95;
}

void light() {
	float level_ground = dot((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, LIGHT);
	float slope = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += max(slope + (slope - level_ground) * contrast, 0.0) * ATTENUATION * LIGHT_COLOR / PI;
}
