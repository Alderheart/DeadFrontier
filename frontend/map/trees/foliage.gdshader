shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// The leaves of trees: flat pictures of sprays (see Foliage), tinted by the vertex color.
// Each is lit as a part of the round crown it belongs to, not as the flat card it is, so
// that the crown has a light and a dark side and single cards do not stand out. No shadows
// fall on them, and they cast theirs through simpler shapes: both save a phone much work.

#include "res://map/pixel_size.gdshaderinc"
#include "res://map/trees/clear_view.gdshaderinc"

// Read as plain numbers, not as color: red is how light a pixel is.
uniform sampler2D albedo_texture : filter_linear_mipmap, repeat_disable;

// How much of the light of its own it gives now, less at night (see Daylight).
global uniform float own_light;

varying vec3 world_pos;
varying vec3 crown_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	crown_normal = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec2 size = vec2(textureSize(albedo_texture, 0));
	vec2 at = UV * size;
	vec4 leaf = read_crisp(albedo_texture, crisp(at) / size, dFdx(UV), dFdy(UV));
	// A card seen from its side would show as a streak. Its leaves drop out one by one as
	// it turns away.
	vec3 card = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float turned = abs(dot(card, normalize(VERTEX)));
	vec2 clump_of_pixels = floor(at / 3.0);
	float luck = fract(sin(dot(clump_of_pixels, vec2(12.9898, 78.233))) * 43758.5453);
	if (turned < 0.06 + luck * 0.2) {
		discard;
	}
	if (leaf.a < 0.5 || is_cleared(world_pos, CAMERA_POSITION_WORLD, FRAGCOORD.xy)) {
		discard;
	}
	// The back of a card would otherwise be lit from the other side.
	NORMAL = normalize(crown_normal);
	ALBEDO = COLOR.rgb * mix(0.42, 1.5, leaf.r);
	// Leaves let some light through, so the shaded side is never black.
	EMISSION = ALBEDO * 0.25 * own_light;
	ROUGHNESS = 0.9;
}
