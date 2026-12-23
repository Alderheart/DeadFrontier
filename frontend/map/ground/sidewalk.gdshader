shader_type spatial;
render_mode cull_disabled;
// Sidewalk slabs that follow the path. Each vertex carries UV.x from -1 to 1
// across the path, its half width in UV.y, how far along the path it is in
// UV2.x, and a number for the path in UV2.y. One square slab spans the width,
// and slabs repeat along the path, so they turn with it at bends. Each slab is
// flipped and shaded by its own hash, which hides the repeat.

uniform sampler2D slab_texture : source_color, filter_nearest, repeat_enable;
uniform float texture_pixels = 64.0;
uniform vec4 tint : source_color = vec4(1.3, 1.26, 1.16, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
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
	f = (floor(f * texture_pixels) + 0.5) / texture_pixels;
	float h = hash(vec2(slab, UV2.y));
	if (h > 0.5) {
		f.x = 1.0 - f.x;
	}
	if (fract(h * 7.0) > 0.5) {
		f.y = 1.0 - f.y;
	}
	vec3 colour = texture(slab_texture, f).rgb * (0.93 + 0.12 * fract(h * 13.0));
	ALBEDO = colour * tint.rgb;
	ROUGHNESS = 0.95;
	// The ground's triangles face down, so the moon does not light them and the
	// tints are chosen for that. Where a sharp bend folds the path over, they face
	// up instead and shone white. Light every part alike.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, -1.0, 0.0, 0.0)).xyz);
}
