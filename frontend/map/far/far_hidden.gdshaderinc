// What the far view's shaders share. Each vertex carries the chunk it belongs to in UV2.
// Chunks that are built in full are drawn by MapChunk, so their vertices here are left
// out, and one mesh for many chunks hands over to them one chunk at a time. FarView
// sets which those are: a bit for each chunk in a square of 16 by 16 around the player,
// one whole number for each row.
//
// A building is in a cell twice: as plain walls and a roof, and as a flat card. Which of
// the two is drawn goes by how far off its chunk is, so that the shaders of both agree.

uniform ivec2 built_from = ivec2(0);
uniform int built_rows[16];
// Chunks whose middle is at least this far from the camera show their buildings flat.
uniform float flat_from = 200.0;
// The side of a chunk, in meters (WorldMap.CHUNK_SIZE).
uniform float chunk_size = 64.0;

bool is_built(vec2 owner) {
	ivec2 chunk = ivec2(floor(owner + 0.5)) - built_from;
	if (chunk.x < 0 || chunk.x > 15 || chunk.y < 0 || chunk.y > 15) {
		return false;
	}
	return ((built_rows[chunk.y] >> chunk.x) & 1) == 1;
}

bool is_flat(vec2 owner, vec3 camera) {
	vec2 middle = (floor(owner + 0.5) + 0.5) * chunk_size;
	return distance(middle, camera.xz) >= flat_from;
}
