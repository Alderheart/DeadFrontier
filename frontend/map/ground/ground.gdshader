shader_type spatial;
render_mode cull_disabled;
// Pixel-art ground: grass, asphalt or paving. The texture is laid in world
// space, one tile every `tile_size` meters, each tile turned one of four ways
// by its place on the map. A texture can hold several tiles that fit together,
// the ones to use most often first. Along tile edges, pixels are dithered between a tile
// and its neighbour, so the turns leave no seams.
//
// Roads and paths carry UV.x from -1 to 1 across them and their half width in
// UV.y; near their sides pixels drop out in a ragged edge into the grass.
// Areas like parks carry a colour per vertex, which tints the texture.

#include "res://map/ground/sunlit.gdshaderinc"
#include "res://map/pixel_size.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 tile_size = vec2(4.84);
// Where the first tile starts, and its number on the map (see Town._anchor_ground).
uniform vec2 corner = vec2(0.0);
uniform vec2 first_cell = vec2(0.0);
// Tiles across and down in the texture, and pixels across one of them.
uniform ivec2 tiles = ivec2(1);
uniform float texture_pixels = 160.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool vertex_tint = false;
// For roads and paths, whose colours need it (see sunlit.gdshaderinc).
uniform bool in_sun = false;
// The texture's average brightness, so vertex tints keep their colour.
uniform float average = 0.33;
uniform bool ragged_edge = false;
uniform float edge_width = 0.5;
// Pixels from a tile's edge that are dithered with its neighbour.
uniform float blend_pixels = 18.0;

varying vec3 world_pos;
varying vec3 slope;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 turn(vec2 f, vec2 cell) {
	int r = int(hash(cell) * 4.0);
	if (r == 1) return vec2(f.y, 1.0 - f.x);
	if (r == 2) return vec2(1.0 - f.x, 1.0 - f.y);
	if (r == 3) return vec2(1.0 - f.y, f.x);
	return f;
}

// Turns a direction as turn() does a place.
vec2 turn_way(vec2 way, vec2 cell) {
	return turn(way, cell) - turn(vec2(0.0), cell);
}

vec3 tile_colour(vec2 local, vec2 cell, vec2 along, vec2 down) {
	vec2 name = mod(cell + first_cell, 1024.0);
	vec2 f = turn(fract(local), name);
	// Cubed, so the first tiles come up far more often than the last.
	float pick = hash(name + 71.0);
	int tile = int(pick * pick * pick * float(tiles.x * tiles.y));
	vec2 slot = vec2(float(tile % tiles.x), float(tile / tiles.x));
	return read_crisp(albedo_texture, (slot + f) / vec2(tiles), turn_way(along, name) / vec2(tiles), turn_way(down, name) / vec2(tiles)).rgb;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slope = NORMAL;
}

void fragment() {
	vec2 at = (world_pos.xz - corner) / tile_size;
	// Snap to the texture's pixels, so dithering happens in whole pixels.
	vec2 texel = (floor(at * texture_pixels) + 0.5) / texture_pixels;
	vec2 cell = floor(texel);
	vec2 f = texel - cell;
	// The nearest tile edge, and how far into the tile this pixel is.
	vec2 to_edge = min(f, 1.0 - f) * texture_pixels;
	vec2 step_out = vec2(f.x < 0.5 ? -1.0 : 1.0, f.y < 0.5 ? -1.0 : 1.0);
	vec2 other = cell;
	float inside = 1e6;
	if (to_edge.x < to_edge.y) {
		other.x += step_out.x;
		inside = to_edge.x;
	} else {
		other.y += step_out.y;
		inside = to_edge.y;
	}
	vec2 pixel = mod(floor(at * texture_pixels), 512.0);
	// Mostly by tufts of a few pixels, or it would look like dust.
	float pixel_noise = 0.7 * hash(floor(pixel / vec2(2.0, 4.0)) + 17.0) + 0.3 * hash(pixel + 17.0);
	// Half the pixels at the edge come from the neighbour, none past blend_pixels.
	bool from_other = pixel_noise < 0.5 * (1.0 - inside / blend_pixels);
	vec2 use_cell = from_other ? other : cell;
	vec2 local = crisp(at * texture_pixels) / texture_pixels - use_cell;
	vec3 colour = tile_colour(local, use_cell, dFdx(at), dFdy(at));

	if (vertex_tint) {
		float light = dot(colour, vec3(0.3, 0.59, 0.11));
		vec3 tinted = pow(COLOR.rgb, vec3(2.2));
		// Earth, straw and fallen leaves keep their own colour, only as dark as
		// the ground around them.
		bool grass = colour.g > colour.r;
		colour = (grass ? tinted * light : colour * dot(tinted, vec3(0.3, 0.59, 0.11))) / average;
	}
	colour *= tint.rgb;

	if (ragged_edge) {
		float from_side = (1.0 - abs(UV.x)) * UV.y;
		// Clumps of a few pixels, or the edge would look like dust.
		if (from_side < edge_width * (0.7 * hash(floor(pixel / 3.0) + 3.0) + 0.3 * hash(pixel + 3.0))) {
			discard;
		}
	}
	ALBEDO = in_sun ? colour * IN_SUN : colour;
	NORMAL = up_the_slope(VIEW_MATRIX, slope);
	ROUGHNESS = 0.95;
}
