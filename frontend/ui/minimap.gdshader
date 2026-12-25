shader_type canvas_item;
// MapChunk stores the surface type in alpha. Keep terrain quiet so doors,
// contacts and the player's bearing stay legible at a glance.
uniform vec2 corner;
uniform vec2 middle;
uniform float radius;

void fragment() {
	vec4 sample_here = texture(TEXTURE, UV);
	int kind = int(round(sample_here.a * 10.0));
	vec3 ink = vec3(0.215, 0.20, 0.17);
	if (kind == 2) {
		ink = mix(ink, sample_here.rgb, 0.17);
	} else if (kind == 3) {
		ink = vec3(0.18, 0.32, 0.38);
	} else if (kind == 4) {
		ink = vec3(0.44, 0.42, 0.39);
	} else if (kind == 5) {
		ink = vec3(0.32, 0.33, 0.29);
	} else if (kind == 6) {
		ink = vec3(0.15, 0.16, 0.115);
	} else if (kind == 7) {
		ink = sample_here.rgb * 0.84;
		// Separate buildings from the surrounding road surface.
		for (int i = 0; i < 4; i++) {
			vec2 dir = i < 2 ? vec2(float(i * 2 - 1), 0.) : vec2(0., float(i * 2 - 5));
			if (texture(TEXTURE, UV + dir * TEXTURE_PIXEL_SIZE).a < 0.65) {
				ink *= 0.44;
			}
		}
	} else if (kind > 7) {
		// Entrances have a distinct violet source color. Other opaque marks
		// are fences, crates and vehicles.
		ink = sample_here.b > 0.85 && sample_here.g < 0.3
			? vec3(0.93, 0.78, 0.48) : mix(sample_here.rgb, vec3(0.14), 0.48);
	}
	vec2 grid = mod(floor(UV / TEXTURE_PIXEL_SIZE) + corner, 25.0);
	if (kind < 7 && min(grid.x, grid.y) < 1.0) {
		ink += vec3(0.038);
	}
	COLOR = vec4(ink, distance(UV / TEXTURE_PIXEL_SIZE, middle) < radius ? 1.0 : 0.0);
}
