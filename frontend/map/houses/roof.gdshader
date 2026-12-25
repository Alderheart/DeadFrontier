shader_type spatial;
render_mode cull_disabled;
// Roofs of all buildings share one mesh. Each vertex carries the floor its roof
// counts as in UV.x (one above the highest under it) and its building's number in
// UV.y, and fades like the walls. UV2 is the place on the slope in meters, across it and
// up it. The color is the roof's own, and its alpha times ten says what covers it
// (RoofMaker.Cover), and what that leaves over times a hundred how worn it is (Decay).
//
// roof_tiles.png holds a square for each kind of tile. Red is how light a pixel is,
// green a number for the tile it is in, and blue is set where that tile began in the
// square to the left. The number picks the tile's shade, a different one in each
// repeat, so the repeat does not show.

#include "res://map/pixel_size.gdshaderinc"
#include "res://map/houses/decay.gdshaderinc"

uniform sampler2D tiles : filter_nearest, repeat_enable;
// The same picture, for how light a pixel is. The rest are numbers and cannot be blended.
uniform sampler2D tiles_light : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float kinds = 4.0;
uniform float active_building = -1.0;
uniform float level = 0.0;
uniform float level_open = 1.0;
uniform float reveal = 0.0;
// The building someone in first person is in. The eaves over one part of a house can reach
// into the next room and hang below its ceiling, and must not be seen from there.
uniform float indoors = -1.0;
uniform float floor_height;
uniform float wall_height;
// Seen from almost straight above, slopes look alike. So how much more or less sun
// each one gets than level ground does is made larger by this, wherever the sun is.
uniform float contrast = 0.8;
varying float below_ceiling;
varying flat float fading;
varying flat float above;
varying flat float kind;
varying flat int wear;
// Above this in decay_patches() tiles have come off, by wear.
const float COMES_OFF[4] = { 2.0, 0.74, 0.64, 0.56 };
// A whole number and flat, because luck() makes a tiny difference between two pixels
// into another shade, and tiles would flicker as the camera moves.
varying flat float building;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	kind = floor(COLOR.a * 10.0 + 0.5);
	wear = int(max(COLOR.a * 100.0 - kind * 10.0, 0.0) + 0.5);
	building = mod(floor(UV.y + 0.5), 101.0);
	below_ceiling = abs(UV.y - indoors) < 0.5 ? (UV.x - 1.0) * floor_height + wall_height - ((MODEL_MATRIX * vec4(VERTEX, 1.0)).y - CUSTOM0.x) : -1.0;
	bool here = abs(UV.y - active_building) < 0.5;
	fading = here && abs(UV.x - level) < 0.5 ? 1.0 : 0.0;
	above = here && UV.x > level + 0.5 ? 1.0 : 0.0;
	if (above > 0.5 && reveal > 0.99) {
		VERTEX = vec3(0.0); // no size, so not drawn
	}
}

void fragment() {
	if (below_ceiling > 0.0) {
		discard;
	}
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
		vec2 at = vec2(UV2.x, -UV2.y) * PIXELS_PER_UNIT;
		float across = float(textureSize(tiles, 0).y);
		vec2 light_at = crisp(at) / across;
		vec2 shape = vec2(1.0 / kinds, 1.0) / across;
		vec2 along = dFdx(at) * shape;
		vec2 down = dFdy(at) * shape;
		// Counted in whole pixels, or one on the edge of a square may be read from the
		// square beside it.
		at = floor(at);
		vec2 cell = floor(at / across);
		vec2 f = (at - cell * across + 0.5) / across;
		vec3 pixel = textureLod(tiles, vec2((f.x + kind) / kinds, f.y), 0.0).rgb;
		pixel.r = read_crisp(tiles_light, vec2((clamp(fract(light_at.x), 0.5 / across, 1.0 - 0.5 / across) + kind) / kinds, light_at.y), along, down).r;
		cell.x -= step(0.5, pixel.b);
		float luck = hash(mod(cell, 64.0) + floor(pixel.g * 255.0 + 0.5) * vec2(0.37, 0.73) + building);
		// Most tiles are close to the roof's color, and a few much darker or lighter.
		float shade = mix(0.78, 1.22, luck) * (luck > 0.95 ? 1.18 : (luck < 0.06 ? 0.75 : 1.0));
		float warm = fract(luck * 17.0) - 0.5;
		colour *= mix(1.0, shade, kind < 2.5 ? 1.0 : 0.15) * pixel.r * 1.6;
		colour *= vec3(1.0 + warm * 0.2, 1.0, 1.0 - warm * 0.2);
		if (wear > 0 && kind < 2.5) {
			vec2 place = at + building * 53.0;
			float off = decay_patches(place, 70.0) - COMES_OFF[wear];
			// Whole tiles go, so the edge of a patch follows them.
			float gone = off + (luck - 0.5) * 0.14;
			if (gone > 0.0) {
				// Tar paper, and further in the boards that it was nailed to. In a ruin those
				// fall in as well, and only the rafters are left.
				float rafter = mod(at.x, 24.0);
				if (wear == 3 && off + (decay_hash(vec2(floor(at.y / 7.0), floor(at.x / 24.0))) - 0.5) * 0.06 > 0.1) {
					if (rafter > 4.0) {
						discard;
					}
					colour = vec3(0.13, 0.1, 0.07);
				} else if (gone > 0.07) {
					colour = vec3(0.17, 0.135, 0.095) * (0.75 + 0.5 * decay_hash(vec2(floor(at.y / 7.0), floor(at.x / 72.0))));
					colour *= mod(at.y, 7.0) < 1.0 ? 0.3 : 1.0;
				} else {
					colour = vec3(0.045, 0.045, 0.048) * (0.8 + 0.4 * decay_hash(at));
				}
			} else if (decay_patches(place + 400.0, 40.0) > 0.86 - float(wear) * 0.08) {
				colour = mix(colour, vec3(0.055, 0.075, 0.025), 0.65); // moss
			}
		}
	}
	ALBEDO = colour;
	ROUGHNESS = 0.95;
}

void light() {
	float level_ground = dot((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, LIGHT);
	float slope = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += max(slope + (slope - level_ground) * contrast, 0.0) * ATTENUATION * LIGHT_COLOR / PI;
}
