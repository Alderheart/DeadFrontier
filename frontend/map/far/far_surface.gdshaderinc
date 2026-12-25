// How the far view's walls and roofs look and take the light, for far.gdshader, which
// draws them as plain shapes, and far_cards.gdshader, which draws them on flat cards.

// The frame of a window and what is inside it, as they look from afar.
uniform vec3 frame = vec3(0.75);
uniform vec3 pane = vec3(0.25);
// From one floor to the next, and where on it a window begins and ends: HousePlan
// and Windows have these.
uniform float floor_height = 4.0;
uniform vec2 window_height = vec2(0.95, 2.7);
// Where it begins and ends from side to side, as shares of the stretch of wall that
// each window has to itself (FarCell.WINDOW_ROOM).
uniform vec2 window_width = vec2(0.29, 0.71);
// How wide its frame is: as such a share, and in meters up and down.
uniform vec2 frame_width = vec2(0.033, 0.125);
// As roofs nearby (roof.gdshader).
uniform float contrast = 0.8;

// 1 inside a stretch from `from` to `to`, blended over one pixel, which is `pixel` wide.
float within(float at, float from, float to, float pixel) {
	return clamp((at - from) / pixel + 0.5, 0.0, 1.0) * clamp((to - at) / pixel + 0.5, 0.0, 1.0);
}

// Rain splashes dirt up the foot of a building, as in building_walls.gdshader.
float foot_of_wall(float height) {
	return mix(0.72, 1.0, smoothstep(-0.06, 0.79, height));
}

// A wall's color with its windows. `at.x` counts the windows along the wall. `at.y` is
// the height, less where a floor is higher than floor_height and its windows are too.
// `pixel` is how much of each a pixel covers.
vec3 with_windows(vec3 colour, vec2 at, vec2 pixel) {
	pixel = max(pixel, vec2(0.0001));
	vec2 spot = vec2(fract(at.x), mod(at.y, floor_height));
	float window = within(spot.x, window_width.x, window_width.y, pixel.x) * within(spot.y, window_height.x, window_height.y, pixel.y);
	float glass = within(spot.x, window_width.x + frame_width.x, window_width.y - frame_width.x, pixel.x) * within(spot.y, window_height.x + frame_width.y, window_height.y - frame_width.y, pixel.y);
	// Rows of windows that are a pixel or two each would sparkle, so from there on
	// the wall takes the color that it and its windows add up to.
	vec2 share = vec2(window_width.y - window_width.x, (window_height.y - window_height.x) / floor_height);
	vec2 rim = vec2(frame_width.x, frame_width.y / floor_height) * 2.0;
	float sharp = 1.0 - smoothstep(0.2, 0.5, max(pixel.x, pixel.y / floor_height));
	window = mix(share.x * share.y, window, sharp);
	glass = mix((share.x - rim.x) * (share.y - rim.y), glass, sharp);
	return colour * (1.0 - window) + frame * (window - glass) + pane * glass;
}

// How much sun a slope of a roof gets. What roof.gdshader does: a slope shows how much
// more or less it gets than level ground, and has no shine.
float sun_on_roof(float towards, float level_ground) {
	return max(towards + (towards - level_ground) * contrast, 0.0);
}

// The faint shine that the engine gives the shaders nearby, which have no light() of
// their own. It makes up half the light on a road, so it cannot be left out. `head_on`
// is how much is mirrored straight back.
float shine(vec3 normal, vec3 view, vec3 light, float roughness, float head_on) {
	float lit = max(dot(normal, light), 0.0);
	vec3 half_way = normalize(view + light);
	float to_half = clamp(dot(normal, half_way), 0.0, 1.0);
	float seen = max(dot(normal, view), 0.0001);
	float alpha = roughness * roughness;
	float spread = to_half * alpha;
	float lobe = alpha / (1.0 - to_half * to_half + spread * spread);
	float facets = lobe * lobe / PI;
	float hidden = 0.5 / mix(2.0 * lit * seen, lit + seen, alpha);
	float glance = 1.0 - clamp(dot(light, half_way), 0.0, 1.0);
	float mirror = head_on + (1.0 - head_on) * glance * glance * glance * glance * glance;
	return lit * facets * mirror * hidden;
}
