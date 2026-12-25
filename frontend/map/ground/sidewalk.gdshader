shader_type spatial;
render_mode cull_disabled;
// Sidewalk slabs that follow the path. Each vertex carries UV.x from -1 to 1
// across the path, its half width in UV.y, how far along the path it is in
// UV2.x, and a number for the path in UV2.y. One square slab spans the width,
// and slabs repeat along the path, so they turn with it at bends. Each slab is cut
// from its own place in the texture and shaded by its own hash, which hides the
// repeat. Pixels are the same size however wide the path, so the joints are drawn here.

#include "res://map/ground/sunlit.gdshaderinc"
#include "res://map/pixel_size.gdshaderinc"

uniform sampler2D slab_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.3, 1.26, 1.16, 1.0);
// Flat, because hash() makes a tiny difference between two pixels into another slab,
// and slabs would flicker as the camera moves.
varying flat float path;
varying vec3 slope;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	path = UV2.y;
	slope = NORMAL;
}

void fragment() {
	float width = max(UV.y * 2.0, 0.01);
	float along = UV2.x / width;
	float slab = floor(along);
	vec2 f = vec2(clamp((UV.x + 1.0) * 0.5, 0.0, 0.999), fract(along));
	// Slivers at sharp bends squeeze a whole slab into a pixel or two, and its dark
	// joints would show there as a row of dots.
	if (fwidth(UV2.x) > width * 0.15) {
		f.y = 0.5;
	}
	// A whole number of pixels to a slab, so none is cut in two at a joint.
	float count = max(round(width * PIXELS_PER_UNIT), 4.0);
	vec2 at = f * count;
	vec2 to_edge = min(at, count - at);
	float h = hash(vec2(slab, path));
	vec2 texture_pixels = vec2(textureSize(slab_texture, 0));
	vec2 from = floor(vec2(h, fract(h * 7.0)) * texture_pixels);
	// Not from `at`, which starts again at every slab.
	vec2 run = vec2(UV.x * UV.y, UV2.x) * PIXELS_PER_UNIT;
	vec2 blur = max(fwidth(run), vec2(0.0001));
	vec2 edge = floor(at + 0.5);
	vec2 read = edge + clamp((at - edge) / blur, -0.5, 0.5);
	vec3 colour = read_crisp(slab_texture, (read + from) / texture_pixels, dFdx(run) / texture_pixels, dFdy(run) / texture_pixels).rgb * (0.93 + 0.12 * fract(h * 13.0));
	// The joint between slabs, its worn lips, and the worn sides of the path. They are
	// blended over a pixel of the screen too, and fade where they are thinner than one.
	vec2 fade = min(1.0 / blur, 1.0);
	vec2 soft = min(blur, vec2(1.0)) * 0.5;
	float worn = 1.0 - 0.1 * fade.x * (1.0 - smoothstep(2.0 - soft.x, 2.0 + soft.x, to_edge.x));
	worn *= 1.0 - 0.14 * fade.y * (1.0 - smoothstep(2.0 - soft.y, 2.0 + soft.y, to_edge.y));
	worn *= 1.0 - 0.5 * fade.y * (1.0 - smoothstep(1.0 - soft.y, 1.0 + soft.y, to_edge.y));
	colour *= worn;
	ALBEDO = colour * tint.rgb * IN_SUN;
	ROUGHNESS = 0.95;
	// Also where a sharp bend folds the path over, so that every part is lit alike.
	NORMAL = up_the_slope(VIEW_MATRIX, slope);
}
