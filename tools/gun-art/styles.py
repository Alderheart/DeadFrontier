"""The looks a gun can be drawn in, and the colors they share.

Every gun in the game should use one style, so they look like one set. The
colors are fixed here and not taken from the photo, so two photos in different
light still give guns that match.
"""

from dataclasses import dataclass, replace

# Dark to light. The dark end of each matches the characters' colors in
# frontend/tools/make_characters.gd.
STEEL = ["14161b", "1d1f24", "2b2e35", "3d424b", "5a606b", "7d8590", "a9b0b8", "d6dadd"]
WOOD = ["20140f", "2e2018", "412d21", "573d2c", "75492f", "965f38", "b67c4a", "d29d66"]
# For guns of bright steel with black parts. Most of STAINLESS is lighter than all of
# RUBBER, so the two stay apart.
STAINLESS = ["1d1f24", "3d424b", "5a606b", "7d8590", "a9b0b8", "d6dadd"]
RUBBER = ["14161b", "1d1f24", "23262c", "2b2e35", "343840", "3d424b"]
OUTLINE = "0b0c0f"

# An M1911, in centimeters.
SCALE_LENGTH = 21.6


@dataclass(frozen=True)
class Style:
    # How wide something SCALE_LENGTH long is, in pixels. The rest follow from their
    # real length, so a pixel is equally large on all of them.
    width: int = 96
    # How many tones each material gets. Fewer is bolder.
    tones: int = 6
    # Draw a dark line around the gun, so it stands out on any background.
    outline: bool = True
    # How much small detail is sharpened before the colors are reduced.
    detail: float = 0.8
    # Patches of one tone smaller than this many pixels melt into what is around
    # them. More looks hand-drawn, 1 keeps every scratch.
    patch: int = 6
    # 0 to 1. Mixes neighboring tones in a checker pattern.
    dither: float = 0.0
    # Light the top edges and shade the bottom ones, by this many tones.
    rim: int = 1
    # Below 0.5 makes the gun darker, above makes it lighter.
    middle: float = 0.45
    # Have the image model paint a simplified gun first.
    redraw: bool = False


CLEAN = Style()
STYLES = {
    "clean": CLEAN,
    "chunky": replace(CLEAN, width=56, tones=5, detail=1.1, patch=3),
    "gritty": replace(CLEAN, tones=5, patch=1, dither=0.9, detail=1.3, middle=0.38),
    "fine": replace(CLEAN, width=144, tones=8, patch=4, outline=False),
    "painted": replace(CLEAN, redraw=True),
    # Mark's pick for every gun, halfway between the two around it.
    "painted-medium": replace(CLEAN, width=76, tones=6, detail=0.95, patch=4, redraw=True),
    "painted-chunky": replace(CLEAN, width=56, tones=5, detail=1.1, patch=3, redraw=True),
}
