// What the far view's shaders share. Each vertex carries the chunk it belongs to in UV2.
// Chunks that are built in full are drawn by MapChunk, so their vertices here are left
// out, and one mesh for many chunks hands over to them one chunk at a time. FarView
// sets which those are: a bit for each chunk in a square of 16 by 16 around the player,
// one whole number for each row.

uniform ivec2 built_from = ivec2(0);
uniform int built_rows[16];

bool is_built(vec2 owner) {
	ivec2 chunk = ivec2(floor(owner + 0.5)) - built_from;
	if (chunk.x < 0 || chunk.x > 15 || chunk.y < 0 || chunk.y > 15) {
		return false;
	}
	return ((built_rows[chunk.y] >> chunk.x) & 1) == 1;
}
