// Reads the pictures of building_floor.gdshader and building_walls.gdshader. One holds a
// square for each kind, side by side. Red is how light a pixel is, green a number for the
// board, tile or brick it is in, and blue is set where that began in the square to the
// left. The number picks a shade, another in each repeat.

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// How light it is at `at`, in pixels. `sharp` is crisp(at), and `along` and `down` are how
// far `at` moves from one pixel of the screen to the next. `light_picture` is the same
// picture with a filter; the numbers cannot be blended. x has the shade of its board or
// brick in it, and y is the picture alone, from 0 to 1.
vec2 numbered(sampler2D picture, sampler2D light_picture, int kind, float kinds, float varied, vec2 at, vec2 sharp, vec2 along, vec2 down) {
	float across = float(textureSize(picture, 0).y);
	vec2 shape = vec2(1.0 / kinds, 1.0) / across;
	vec2 light_at = sharp / across;
	float place = clamp(fract(light_at.x), 0.5 / across, 1.0 - 0.5 / across);
	float light = read_crisp(light_picture, vec2((place + float(kind)) / kinds, light_at.y), along * shape, down * shape).r;
	vec2 pixel = floor(at);
	vec2 cell = floor(pixel / across);
	vec2 f = (pixel - cell * across + 0.5) / across;
	vec2 number = textureLod(picture, vec2((f.x + float(kind)) / kinds, f.y), 0.0).gb;
	cell.x -= step(0.5, number.y);
	float luck = hash(mod(cell, 64.0) + floor(number.x * 255.0 + 0.5) * vec2(0.37, 0.73));
	return vec2(light * 1.6 * (1.0 + (luck - 0.5) * varied), light);
}
