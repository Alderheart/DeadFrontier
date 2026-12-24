// Pixels to a world unit, the same as PixelSize.PER_UNIT in map/pixel_size.gd.
const float PIXELS_PER_UNIT = 33.058;

// These keep textures from sparkling as the camera moves. `at` is the place in
// texture pixels, not yet rounded.

// Where to read a texture that has a linear filter, so that its pixels keep crisp edges
// that are blended over one pixel of the screen. A texture's pixel is only about two of
// the screen's, so with a nearest filter its edges would jump about.
vec2 crisp(vec2 at) {
	vec2 edge = floor(at + 0.5);
	return edge + clamp((at - edge) / max(fwidth(at), vec2(0.0001)), -0.5, 0.5);
}

// Reads a texture there. `along` and `down` are how far `at` moves from one pixel of the
// screen to the next, divided by the texture's size. They pick a smaller copy where the
// texture's pixels are smaller than the screen's, and keep a street sharp that is seen at
// a slant. They cannot be worked out from `uv`, which jumps where a tile ends.
vec4 read_crisp(sampler2D picture, vec2 uv, vec2 along, vec2 down) {
	return textureGrad(picture, uv, along, down);
}
