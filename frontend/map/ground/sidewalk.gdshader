shader_type spatial;
render_mode cull_disabled;
// Sidewalk slabs that follow the path. Each vertex carries UV.x from -1 to 1
// across the path, its half width in UV.y, how far along the path it is in
// UV2.x, and a number for the path in UV2.y. One square slab spans the width,
// and slabs repeat along the path, so they turn with it at bends. Each slab is
// flipped and shaded by its own hash, which hides the repeat.

#include "res://map/ground/sunlit.gdshaderinc"

uniform sampler2D slab_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform float texture_pixels = 64.0;
uniform vec4 tint : source_color = vec4(1.3, 1.26, 1.16, 1.0);
// Flat, because hash() makes a tiny difference between two pixels into another slab,
// and slabs would flicker as the camera moves.
varying flat float path;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	path = UV2.y;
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
	// The texture's pixels are about as big as the screen's and lie at any angle, so
	// picking the nearest one shimmers as the camera moves. Their edges are blended
	// over one pixel of the screen instead, and they fade out where they are smaller.
	vec2 pixels = vec2(fwidth(UV.x) * 0.5, fwidth(UV2.x) / width) * texture_pixels;
	vec2 at = f * texture_pixels;
	vec2 edge = floor(at + 0.5);
	f = (edge + clamp((at - edge) / max(pixels, 0.001), -0.5, 0.5)) / texture_pixels;
	float h = hash(vec2(slab, path));
	if (h > 0.5) {
		f.x = 1.0 - f.x;
	}
	if (fract(h * 7.0) > 0.5) {
		f.y = 1.0 - f.y;
	}
	vec3 colour = textureLod(slab_texture, f, log2(max(max(pixels.x, pixels.y), 1.0))).rgb * (0.93 + 0.12 * fract(h * 13.0));
	ALBEDO = colour * tint.rgb * IN_SUN;
	ROUGHNESS = 0.95;
	// Also where a sharp bend folds the path over, so that every part is lit alike.
	NORMAL = up(VIEW_MATRIX);
}
