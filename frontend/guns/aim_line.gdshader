shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// The dashes of AimLine. The mesh is one meter long and stretched, so the dashes
// are measured in world meters here to stay the same length.

uniform vec3 color : source_color = vec3(0.93, 0.91, 0.85);
uniform float dash = 0.45;
uniform float gap = 0.3;
// Solid by the gun and fainter further out, so it does not cut the view in two.
uniform float near_alpha = 0.8;
uniform float far_alpha = 0.3;
uniform float fade_length = 14.0;

varying float along;

void vertex() {
	along = -VERTEX.z * length(MODEL_MATRIX[2].xyz);
}

void fragment() {
	if (mod(along, dash + gap) > dash) {
		discard;
	}
	ALBEDO = color;
	ALPHA = mix(near_alpha, far_alpha, clamp(along / fade_length, 0.0, 1.0));
}
