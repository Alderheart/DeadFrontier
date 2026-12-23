shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Dims the inside of every closed building: one see-through layer over what can be
// seen of it from above and through its doors. It hides nothing, so Town hides the
// zombies in there. Each vertex carries its floor (0 at the ground) in UV.x and its
// building's number in UV.y. In the building the player is in it fades away, except
// over the parts of the house lower than the player's floor.

uniform vec3 color : source_color = vec3(0.02, 0.022, 0.03);
// How much of the light inside it takes away, from 0 to 1.
uniform float strength = 0.5;
uniform float active_building = -1.0;
uniform float reveal = 0.0;
uniform float level = 0.0;
uniform float level_open = 1.0;
varying flat float amount;

void vertex() {
	amount = 1.0;
	if (abs(UV.y - active_building) < 0.5) {
		bool lower = UV.x < level - 0.5;
		amount = !lower ? 1.0 - reveal : (UV.x > level - 1.5 ? level_open : 1.0);
	}
	// Sides facing away would dim what already is by the lid or the near side.
	vec3 to_camera = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (amount < 0.01 || dot(NORMAL, to_camera) < 0.0) {
		VERTEX = vec3(0.0); // no size, so not drawn
	}
}

void fragment() {
	ALBEDO = color;
	ALPHA = strength * amount;
}
