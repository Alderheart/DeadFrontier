shader_type spatial;
render_mode skip_vertex_transform, cull_disabled;
// Moves and draws every piece of blood. A piece is written once by blood.gd, and
// where it is at any moment is worked out here, so blood in the air costs the
// processor nothing. What each number of a piece means is in Blood._launch().

uniform float now = 0.0;
// Blood on floors higher than this is on a floor that is not shown.
uniform float highest = 1000.0;
uniform float gravity = 20.0;
uniform float drag = 2.4;
// Twice as fine as the pixels of the ground textures.
uniform float pixels_per_meter = 25.6;
uniform vec3 fresh : source_color = vec3(0.60, 0.045, 0.055);
uniform vec3 dried : source_color = vec3(0.27, 0.045, 0.055);
uniform vec3 bone : source_color = vec3(0.62, 0.55, 0.44);

const float DROP = 0.0;
const float STREAK = 1.0;
const float CHUNK = 2.0;
const float POOL = 3.0;
// How much wider than in the air a drop is on the ground.
const float SPLAT = 3.3;
const float SPREAD_TIME = 0.09;
const float DRY_TIME = 7.0;
const float FADE_TIME = 3.0;

varying vec3 world_pos;
varying flat vec2 middle;
varying flat vec2 along; // which way a splat is drawn out
varying flat vec2 radii; // along that way, and across. Zero in the air
varying flat vec3 look; // seed, seconds on the ground, share that has faded
varying flat float kind;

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
	float birth = MODEL_MATRIX[1].x;
	float flight = MODEL_MATRIX[1].y;
	float size = MODEL_MATRIX[1].z;
	float reach = MODEL_MATRIX[2].x;
	float life = MODEL_MATRIX[2].y;
	float stretch = MODEL_MATRIX[2].z;
	vec3 at = MODEL_MATRIX[3].xyz;
	kind = floor(INSTANCE_CUSTOM.x + 0.5);
	float seed = INSTANCE_CUSTOM.y;
	float age = now - birth;
	float floor_y = at.y + velocity.y * flight - 0.5 * gravity * flight * flight;

	float t = clamp(age, 0.0, flight);
	float across = length(velocity.xz);
	vec2 way = across > 0.01 ? velocity.xz / across : vec2(0.0, 1.0);
	float gone = across * (1.0 - exp(-drag * t)) / drag;
	float speed = gone < reach ? across * exp(-drag * t) : 0.0;
	at.xz += way * min(gone, reach);
	at.y += velocity.y * t - 0.5 * gravity * t * t;
	vec3 going = vec3(way.x * speed, velocity.y - gravity * t, way.y * speed);
	float landed = age - flight;

	middle = at.xz;
	along = way;
	radii = vec2(0.0);
	look = vec3(seed, max(landed, 0.0), clamp((age - life + FADE_TIME) / FADE_TIME, 0.0, 1.0));
	vec3 normal = NORMAL;
	vec3 point;
	if (age < 0.0 || age > life || floor_y > highest) {
		point = at + VERTEX * 0.0; // no size, so not drawn
	} else if (kind == POOL || (kind == DROP && landed >= 0.0)) {
		if (kind == POOL) {
			radii = vec2(size, size * 0.8) * (1.0 - exp(-1.1 * age));
		} else {
			float spread = size * SPLAT * mix(0.45, 1.0, min(landed / SPREAD_TIME, 1.0));
			radii = spread * vec2(1.0 + 0.16 * speed, 1.0);
		}
		// The mesh pressed flat is a diamond, which has to hold the whole ellipse.
		vec2 flat_point = VERTEX.xz * 1.5 * radii.yx;
		at.xz += vec2(way.y, -way.x) * flat_point.x + way * flat_point.y;
		// Just above road paint, each at its own height so that they do not flicker.
		point = vec3(at.x, floor_y + 0.02 + seed * 0.006 + (kind == POOL ? 0.0 : 0.007), at.z);
		normal = vec3(0.0, 1.0, 0.0);
	} else if (kind == CHUNK) {
		// It bounces once and then lies there.
		float bounce = 0.36 * (gravity * flight - velocity.y);
		float hop = clamp(landed, 0.0, 2.0 * bounce / gravity);
		at.xz += way * speed * 0.45 * hop;
		at.y += bounce * hop - 0.5 * gravity * hop * hop;
		float turn = seed * 40.0 + (t + hop) * (9.0 + 9.0 * seed);
		mat3 spin = mat3(vec3(cos(turn), sin(turn), 0.0), vec3(-sin(turn), cos(turn), 0.0), vec3(0.0, 0.0, 1.0));
		float yaw = seed * 90.0;
		spin = mat3(vec3(cos(yaw), 0.0, -sin(yaw)), vec3(0.0, 1.0, 0.0), vec3(sin(yaw), 0.0, cos(yaw))) * spin;
		// Sinks away at the end.
		point = at + spin * (VERTEX * vec3(1.5, 0.8, 1.0) * size) + vec3(0.0, size * (0.6 - 2.0 * look.z), 0.0);
		normal = spin * NORMAL;
		look.z = 0.0;
	} else {
		float left = kind == STREAK ? 1.0 - age / life : 1.0;
		vec3 ahead = normalize(going + vec3(0.0, 0.001, 0.0));
		vec3 side = normalize(cross(ahead, abs(ahead.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		mat3 turned = mat3(side, ahead, cross(side, ahead));
		float long_by = 1.0 + stretch * length(going);
		// Widest near the front, with a tail behind, as liquid is in flight.
		vec3 shape = VERTEX * size * vec3(left, VERTEX.y < 0.0 ? 2.0 * long_by : 0.8 * long_by, left) * (kind == DROP ? 0.8 : 1.0);
		point = at + turned * shape;
		// Leaning towards the light takes away most of the facets, which made it look like gems.
		normal = turned * NORMAL + vec3(0.0, 2.2, 0.0);
		look.z = 0.0;
	}
	world_pos = point;
	VERTEX = (VIEW_MATRIX * vec4(point, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
}

void fragment() {
	float seed = look.x;
	vec3 color = fresh * (0.7 + 0.5 * fract(seed * 7.0));
	float glow = 0.35;
	if (radii.x > 0.0) {
		vec2 pixel = floor(world_pos.xz * pixels_per_meter);
		vec2 off = (pixel + 0.5) / pixels_per_meter - middle;
		vec2 local = vec2(dot(off, along), dot(off, vec2(along.y, -along.x))) / radii;
		float far = length(local);
		vec2 way = far > 0.001 ? local / far : vec2(1.0, 0.0);
		// Two sizes of lobe around the edge.
		float edge = 0.5 + 0.35 * patches(way * 1.6 + seed * 91.0) + 0.2 * patches(way * 4.0 + seed * 57.0);
		// Small splats always keep a pixel or so.
		if (far > max(edge, 0.6 / (pixels_per_meter * radii.y)) || hash(pixel + 3.0) < look.z) {
			discard;
		}
		float dry = min(look.y / DRY_TIME, 1.0);
		float rim = far > edge - 0.16 ? 0.72 : 1.0;
		color = mix(color * 0.8, dried, 0.25 + 0.6 * dry) * rim * (0.88 + 0.2 * hash(pixel));
		// Wet blood glints.
		if (hash(pixel + 11.0) > 0.95 && far < edge - 0.2) {
			color = mix(color, vec3(0.75, 0.32, 0.3), 0.5 * (1.0 - dry));
		}
		glow = 0.15 * (1.0 - dry);
	} else if (kind == CHUNK) {
		color = seed > 0.8 ? bone : color * 0.62;
		glow = 0.1;
	}
	if (!FRONT_FACING && radii.x > 0.0) {
		NORMAL = -NORMAL;
	}
	ALBEDO = color;
	EMISSION = color * glow; // so that it shows in shadows too
	ROUGHNESS = 0.9;
}
