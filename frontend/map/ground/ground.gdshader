shader_type spatial;
render_mode cull_disabled;
// Pixel-art ground: grass, asphalt or paving. The texture is laid in world
// space, one tile every `tile_size` meters, each tile turned one of four ways
// by its place on the map. Along tile edges, pixels are dithered between a tile
// and its neighbour, so the turns leave no seams.
//
// Roads and paths carry UV.x from -1 to 1 across them and their half width in
// UV.y; near their sides pixels drop out in a ragged edge into the grass.
// Areas like parks carry a colour per vertex, which tints the texture.

uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable;
uniform float tile_size = 5.0;
uniform float texture_pixels = 64.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool vertex_tint = false;
// The texture's average brightness, so vertex tints keep their colour.
uniform float average = 0.33;
uniform bool ragged_edge = false;
uniform float edge_width = 0.5;
// Pixels from a tile's edge that are dithered with its neighbour.
uniform float blend_pixels = 7.0;

varying vec3 world_pos;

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = world_pos.xz / tile_size;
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
	float pixel_noise = hash(floor(at * texture_pixels) + 17.0);
	// Half the pixels at the edge come from the neighbour, none past blend_pixels.
	bool from_other = pixel_noise < 0.5 * (1.0 - inside / blend_pixels);
	vec2 use_cell = from_other ? other : cell;
	vec2 local = texel - use_cell;
	vec3 colour = texture(albedo_texture, turn(local, use_cell)).rgb;

	if (vertex_tint) {
		float light = dot(colour, vec3(0.3, 0.59, 0.11));
		colour = pow(COLOR.rgb, vec3(2.2)) * light / average;
	}
	colour *= tint.rgb;

	if (ragged_edge) {
		float from_side = (1.0 - abs(UV.x)) * UV.y;
		if (from_side < edge_width * hash(floor(at * texture_pixels) + 3.0)) {
			discard;
		}
	}
	ALBEDO = colour;
	ROUGHNESS = 0.95;
}
