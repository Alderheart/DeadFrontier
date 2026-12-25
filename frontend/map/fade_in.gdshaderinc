// A chunk that is built while the player looks that way does not put its cars, fences and
// other small things there from one frame to the next. They come in over a moment, a few
// more pixels of them each frame, as MapChunk.fade_in() counts `faded_in` up from 0 to 1 for
// each mesh. It is 1 for every mesh that nobody tells otherwise.
instance uniform float faded_in = 1.0;

// True for the pixels of a 4 x 4 pattern that are left out while only `share` of a thing
// is there.
bool is_thinned(float share, vec2 screen) {
	int index = int(mod(screen.x, 4.0)) + int(mod(screen.y, 4.0)) * 4;
	float pattern[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return share < (pattern[index] + 0.5) / 16.0;
}
