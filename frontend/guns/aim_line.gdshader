shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// The look of AimLine. The mesh is one meter long and stretched, so the way along
// it is measured in world meters here to fade the same at any length.

uniform vec3 color : source_color = vec3(0.93, 0.91, 0.85);
// Solid by the gun and fainter further out, so it does not cut the view in two.
uniform float near_alpha = 0.85;
uniform float far_alpha = 0.35;
uniform float fade_length = 14.0;

varying float along;

void vertex() {
	along = -VERTEX.z * length(MODEL_MATRIX[2].xyz);
}

void fragment() {
	ALBEDO = color;
	ALPHA = mix(near_alpha, far_alpha, clamp(along / fade_length, 0.0, 1.0));
}
