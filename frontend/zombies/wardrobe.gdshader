shader_type spatial;

uniform sampler2D clothes : source_color, filter_nearest, repeat_disable;
uniform vec3 choices;

void vertex() {
	// UV2 holds the horizontal stride on X for tops, Y for bottoms, both for shoes.
	float shoes = min(UV2.x, UV2.y);
	UV.x += dot(UV2 - vec2(shoes), choices.xy) + shoes * choices.z;
}

void fragment() {
	ALBEDO = texture(clothes, UV).rgb;
	ROUGHNESS = 0.95;
}
