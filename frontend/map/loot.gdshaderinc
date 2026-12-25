// The yellow highlight on whatever can be looted. Loot (map/loot.gd) marks it in the mesh.

const vec3 LOOT_YELLOW = vec3(1.0, 0.8, 0.03);
const float LOOT_LINE = 0.035;
const float LOOT_TINT = 0.22;
// How much of it shows without any light, so that it can be found at night.
const float LOOT_SHINE = 0.35;
// How far from the eye it starts to fade, and is gone: a room lights up, not a whole street.
const float LOOT_FADE = 9.0;
const float LOOT_GONE = 15.0;

// How yellow a spot is, from its UV2, the alpha of its vertex color and its distance.
float loot_glow(vec2 marks, float alpha, float away) {
	if (marks.x < 0.5) {
		return 0.0;
	}
	float edge = min(min(marks.x, marks.y) - 1.0, alpha * 4.0);
	// Thin lines far off would sparkle, so they get no thinner than a pixel.
	float line = 1.0 - smoothstep(LOOT_LINE, LOOT_LINE + fwidth(edge), edge);
	return mix(LOOT_TINT, 1.0, line) * (1.0 - smoothstep(LOOT_FADE, LOOT_GONE, away));
}
