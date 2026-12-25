// What building_walls.gdshader and roof.gdshader share to draw wear (see Decay). `p` is
// always a whole pixel of the texture, so that damage has the same pixels as the rest.

float decay_hash(vec2 p) {
	p = fract(mod(p, 1024.0) * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

// Smooth noise from 0 to 1, with one bump for about each unit.
float decay_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = p - cell;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(decay_hash(cell), decay_hash(cell + vec2(1.0, 0.0)), f.x), mix(decay_hash(cell + vec2(0.0, 1.0)), decay_hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

// Large patches with ragged edges, from 0 to 1. Little of it is above 0.7.
float decay_patches(vec2 p, float size) {
	return decay_noise(p / size) * 0.62 + decay_noise(p / size * 3.1 + 17.0) * 0.25 + decay_noise(p / size * 9.0 + 5.0) * 0.13;
}
