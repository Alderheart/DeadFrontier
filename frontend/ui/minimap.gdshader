shader_type canvas_item;
// Draws the minimap as pixel art. It is given a tiny flat picture of the map
// in which every pixel's alpha says what is there (MapChunk's MINIMAP_
// constants), and gives each its texture, edges and shadow.

// The first pixel's place in the world, counted in minimap pixels, so textures
// stay on the ground as the player walks.
uniform vec2 corner;
// The map is round: where its middle is in the picture, and how far it reaches from there, in pixels.
uniform vec2 middle;
uniform float radius;

const vec3 GRASS = vec3(0.235, 0.310, 0.165);
const int BARE = 0;
const int AREA = 2;
const int WATER = 3;
const int ROAD = 4;
const int PATH = 5;
const int TREE = 6;
const int ROOF = 7;

float hash(vec2 p) {
	p = mod(p, 512.0); // sin() goes coarse far from zero on some phones
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec4 map_at(sampler2D map, ivec2 at) {
	return texelFetch(map, clamp(at, ivec2(0), textureSize(map, 0) - 1), 0);
}

int kind_of(vec4 pixel) {
	return int(round(pixel.a * 10.0));
}

// True when both pixels are solid and at least one is a roof, not a car or fence.
bool joined(int a, int b) {
	return min(a, b) >= ROOF && (a == ROOF || b == ROOF);
}

// True for roofs and doors, and for a gap one pixel wide between two of them.
// Buildings that touch leave such gaps here and there.
bool built(sampler2D map, ivec2 at) {
	if (kind_of(map_at(map, at)) >= ROOF) return true;
	return joined(kind_of(map_at(map, at + ivec2(-1, 0))), kind_of(map_at(map, at + ivec2(1, 0))))
			|| joined(kind_of(map_at(map, at + ivec2(0, -1))), kind_of(map_at(map, at + ivec2(0, 1))));
}

void fragment() {
	ivec2 at = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
	vec2 world = corner + vec2(at);
	vec4 here = map_at(TEXTURE, at);
	int kind = kind_of(here);
	int up = kind_of(map_at(TEXTURE, at + ivec2(0, -1)));
	int down = kind_of(map_at(TEXTURE, at + ivec2(0, 1)));
	int left = kind_of(map_at(TEXTURE, at + ivec2(-1, 0)));
	int right = kind_of(map_at(TEXTURE, at + ivec2(1, 0)));
	int up_left = kind_of(map_at(TEXTURE, at + ivec2(-1, -1)));
	float grit = hash(world);
	vec3 color = here.rgb;
	// Only a few set shades, as in the game's own textures.
	float shade = 1.0;
	if (kind == BARE || kind == AREA) {
		if (kind == BARE) color = GRASS;
		// Patches a few pixels wide, with single tufts over them.
		shade = hash(floor(world / 3.0) + 7.0) < 0.35 ? 0.9 : 1.0;
		shade *= grit < 0.14 ? 0.82 : (grit > 0.88 ? 1.22 : 1.0);
	} else if (kind == WATER) {
		// Short ripples lying east to west.
		float ripple = hash(vec2(floor((world.x + world.y * 2.0) / 4.0), world.y));
		shade = ripple > 0.82 ? 1.35 : (ripple < 0.2 ? 0.88 : 1.0);
		if (up != WATER || left != WATER) shade = 0.7;
	} else if (kind == ROAD) {
		shade = grit < 0.18 ? 0.87 : (grit > 0.9 ? 1.16 : 1.0);
		if (up < ROAD || down < ROAD || left < ROAD || right < ROAD) shade = 0.74;
	} else if (kind == PATH) {
		shade = grit < 0.3 ? 0.84 : (grit > 0.8 ? 1.15 : 1.0);
	} else if (kind == TREE) {
		shade = grit < 0.3 ? 0.88 : 1.0;
		if (up != TREE || left != TREE) shade = 1.3;
		if (down != TREE || right != TREE) shade = 0.72;
	} else if (kind == ROOF) {
		// Rows of shingles, lit from the top left.
		shade = mod(world.y, 3.0) < 1.0 ? 0.87 : (grit < 0.12 ? 0.93 : 1.0);
		if (!built(TEXTURE, at + ivec2(0, -1)) || !built(TEXTURE, at + ivec2(0, 1))
				|| !built(TEXTURE, at + ivec2(-1, 0)) || !built(TEXTURE, at + ivec2(1, 0))) {
			shade = 0.34;
		} else if (!built(TEXTURE, at + ivec2(0, -2)) || !built(TEXTURE, at + ivec2(-2, 0))) {
			shade = 1.14;
		}
	}
	if (kind < ROOF && built(TEXTURE, at)) {
		// The seam between two buildings.
		for (int i = 0; i < 4; i++) {
			ivec2 step_to = i < 2 ? ivec2(i * 2 - 1, 0) : ivec2(0, i * 2 - 5);
			vec4 beside = map_at(TEXTURE, at + step_to);
			if (kind_of(beside) == ROOF) color = beside.rgb;
		}
		shade = 0.6;
	} else if (kind < TREE && (up_left == ROOF || left == ROOF || up == ROOF)) {
		shade *= 0.6; // the shadow of a building
	}
	COLOR = vec4(min(color * shade, 1.0), distance(UV / TEXTURE_PIXEL_SIZE, middle) < radius ? 1.0 : 0.0);
}
