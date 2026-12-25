// The meshes of roads and paths face down, so without this the sun would not reach
// them and no shadow would fall on them. Set NORMAL to up() to light them from above.
//
// Their colours were chosen when only the light of the sky fell on them. Multiplied
// by this, they look about the same in the noon sun as they did then, a little less blue.
const vec3 IN_SUN = vec3(0.3, 0.31, 0.34);

vec3 up(mat4 view_matrix) {
	return normalize((view_matrix * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

// On a hill they lie on a slope (see Terrain.drape()), and are lit as that. Pass the
// mesh's normal from vertex(), and set NORMAL to this.
vec3 up_the_slope(mat4 view_matrix, vec3 normal) {
	return normalize((view_matrix * vec4(normal.y < 0.0 ? -normal : normal, 0.0)).xyz);
}
