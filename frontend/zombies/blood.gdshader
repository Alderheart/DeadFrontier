shader_type spatial;
render_mode skip_vertex_transform, cull_disabled;
// Draws every piece of blood as pixels on a flat square. A piece is written once by
// blood.gd, and how it looks at any moment is worked out here, so blood costs the
// processor nothing while it is about. What each number means is in Blood._put().

#include "res://map/pixel_size.gdshaderinc"

uniform float now = 0.0;
// Blood on floors higher than this is on a floor that is not shown.
uniform float highest = 1000.0;
uniform float gravity = 16.0;
uniform float drag = 5.0;
uniform vec3 fresh : source_color = vec3(0.50, 0.03, 0.04);
uniform vec3 dried : source_color = vec3(0.23, 0.035, 0.045);

// How much of the light of its own it gives now, less at night (see Daylight).
global uniform float own_light;

const float SPLASH = 0.0;
const float MIST = 1.0;
const float SPECK = 2.0;
const float STAIN = 3.0;
const float POOL = 4.0;
const float DRY_TIME = 6.0;
const float FADE_TIME = 3.0;
// Seconds a stain takes to reach its far end.
const float SPREAD_TIME = 0.12;

varying vec2 local; // meters from the middle of the piece
varying flat vec2 aim; // the way the blood goes, in the same directions
varying flat vec4 look; // kind, seed, age, life
varying flat vec4 shape; // size, half angle, coarseness, how much of an arc

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float patches(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 velocity = MODEL_MATRIX[0].xyz;
	float age = now - MODEL_MATRIX[1].x;
	float life = MODEL_MATRIX[1].y;
	float size = MODEL_MATRIX[1].z;
	vec3 at = MODEL_MATRIX[3].xyz;
	float kind = floor(INSTANCE_CUSTOM.x + 0.5);
	look = vec4(kind, INSTANCE_CUSTOM.y, age, life);
	shape = vec4(size, MODEL_MATRIX[2].xyz);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 normal = INV_VIEW_MATRIX[2].xyz;
	vec3 point = at;
	local = VERTEX.xy * size;
	aim = vec2(0.0);
	if (age < 0.0 || age > life || at.y > highest) {
		point = at; // no size, so not drawn
	} else if (kind == STAIN || kind == POOL) {
		// Just above road paint, each at its own height so that they do not flicker.
		// On a hill it leans with the ground (see Blood._put()).
		point = at + vec3(local.x, 0.02 + INSTANCE_CUSTOM.y * 0.006 + (kind == POOL ? 0.0 : 0.007) + dot(local, INSTANCE_CUSTOM.zw), local.y);
		normal = vec3(0.0, 1.0, 0.0);
		aim = normalize(velocity.xz + vec2(0.0, 1e-5));
	} else if (kind == SPECK) {
		at.xz += velocity.xz * (1.0 - exp(-drag * 0.4 * age)) / (drag * 0.4);
		at.y += velocity.y * age - 0.5 * gravity * age * age;
		vec3 going = vec3(velocity.x, velocity.y - gravity * age, velocity.z);
		vec3 side = normalize(cross(going, normal) + vec3(1e-5, 0.0, 0.0));
		// A thin line as long as the way it goes in a moment, as a camera would catch it.
		point = at + side * VERTEX.x * size + going * VERTEX.y * 0.011;
	} else {
		at += velocity * (1.0 - exp(-drag * age)) / drag;
		at.y -= kind == MIST ? 1.2 * age * age : 0.0;
		if (kind == MIST) {
			local *= 1.0 + 0.9 * age / life;
		}
		point = at + right * local.x + up * local.y;
		aim = vec2(dot(velocity, right), dot(velocity, up));
		aim = length(aim) > 0.01 ? normalize(aim) : vec2(0.0);
	}
	VERTEX = (VIEW_MATRIX * vec4(point, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
}

// True where one layer of specks, `cell` meters apart, has one. They thin out with
// distance and away from the middle of the spray, and are drawn out along their way.
bool specks(vec2 at, float cell, float chance, float seed) {
	// Turned at random, so that the rows of cells do not show.
	vec2 turn = vec2(cos(seed * 47.0), sin(seed * 47.0));
	at = vec2(dot(at, turn), dot(at, vec2(-turn.y, turn.x)));
	vec2 ahead = vec2(dot(aim, turn), dot(aim, vec2(-turn.y, turn.x)));
	vec2 home = floor(at / cell);
	vec2 jitter = vec2(hash(home + seed * 71.0), hash(home + seed * 37.0 + 9.0));
	vec2 middle = (home + 0.3 + 0.4 * jitter) * cell;
	float far = length(middle) / shape.x;
	if (far > 1.0) {
		return false;
	}
	vec2 way = normalize(middle + 1e-5);
	float off = acos(clamp(dot(way, ahead), -1.0, 1.0)) / shape.y;
	float inside = shape.y > 3.0 ? 1.0 : 1.0 - smoothstep(0.35, 1.0, off);
	// Close in, blood lies thick. An arc is thick along its far edge instead.
	float along = mix((1.0 - far) * (1.0 - far) * 1.6, 1.4 - 9.0 * abs(far - 0.72), shape.w);
	if (hash(home + seed * 13.0 + 5.0) > chance * inside * along) {
		return false;
	}
	vec2 d = at - middle;
	d = vec2(dot(d, way), dot(d, vec2(way.y, -way.x)));
	float radius = cell * (0.16 + 0.22 * hash(home + seed * 53.0));
	return length(d / vec2(1.0 + 1.3 * far, 1.0)) < radius;
}

void fragment() {
	float kind = look.x;
	float seed = look.y;
	float age = look.z;
	float gone = age / look.w;
	vec2 pixel = floor(local * PIXELS_PER_UNIT);
	vec2 at = (pixel + 0.5) / PIXELS_PER_UNIT;
	float far = length(at) / shape.x;
	vec2 way = normalize(at + 1e-5);
	vec3 color = fresh * (0.8 + 0.35 * hash(pixel + seed * 31.0));
	float glow = 0.3;
	if (kind == SPLASH) {
		// Ragged fingers that shoot out, further the way the blow goes, and break up.
		float finger = patches(way * 3.2 + seed * 83.0);
		float reach = (0.18 + 0.82 * finger * finger * 1.5) * (0.65 + 0.45 * dot(way, aim));
		reach *= 1.0 - (1.0 - min(gone * 2.2, 1.0)) * (1.0 - min(gone * 2.2, 1.0)) * 0.75;
		if (far > min(reach, 1.0) || far < gone * gone * 0.6 || hash(pixel + 7.0) < gone * gone * 0.9) {
			discard;
		}
		color *= far < reach * 0.55 ? 1.25 : 0.8;
	} else if (kind == MIST) {
		if (hash(pixel + seed * 17.0) > (1.0 - far * far) * (1.0 - gone) * 0.55) {
			discard;
		}
	} else if (kind == SPECK) {
		color = fresh * 0.95;
	} else {
		float edge = 0.5 + 0.35 * patches(way * 1.6 + seed * 91.0) + 0.15 * patches(way * 4.0 + seed * 57.0);
		bool wet;
		if (kind == POOL) {
			edge *= 1.0 - exp(-0.7 * age);
			wet = far < edge;
		} else {
			wet = far < min(age / SPREAD_TIME, 1.0) && (specks(at, 0.30 * shape.z, 0.8, seed)
					|| specks(at, 0.17 * shape.z, 0.75, seed + 1.0) || specks(at, 0.085, 0.6, seed + 2.0));
		}
		if (!wet || hash(pixel + 3.0) < (age - look.w + FADE_TIME) / FADE_TIME) {
			discard;
		}
		float dry = min(age / DRY_TIME, 1.0);
		color = mix(color, dried, 0.25 + 0.65 * dry);
		if (kind == POOL) {
			color *= far > edge - 0.12 ? 0.75 : 1.0;
			// Wet blood glints.
			if (hash(pixel + 11.0) > 0.97 && far < edge - 0.2) {
				color = mix(color, vec3(0.6, 0.25, 0.24), 0.5 * (1.0 - dry));
			}
		}
		glow = 0.1;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = color;
	EMISSION = color * glow * own_light; // so that it shows in shadows too
	ROUGHNESS = 0.9;
}
