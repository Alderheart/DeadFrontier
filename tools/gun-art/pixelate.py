"""Turns a cut-out picture of a gun into pixel art. Plain code: no AI, no chance.

The same picture and style always give the same pixels.
"""

import numpy as np
from PIL import Image
from scipy import ndimage

from styles import OUTLINE, RUBBER, SCALE_LENGTH, STAINLESS, STEEL, WOOD, Style

# A pixel this warm and this colorful is wood or leather, not metal.
WOOD_WARMTH = 0.022
# Bits smaller than this many pixels are dust from the cutout.
MIN_PIECE = 6
# Warm spots smaller than this share of the gun are reflections, not wood.
MIN_WOOD = 0.02
# The same for a gun with a wooden stock, whose wood a band can cut in two.
MIN_STOCK = 0.005
# The AI outlines a wooden stock in black, up to this many pixels wide.
STOCK_LINE = 2
# At most about this percentage of the metal gets the two lightest tones.
MAX_SHINE = 15
# Metal at least this light in the middle is bright steel, not a black gun.
BRIGHT = 0.5
# Black parts, such as rubber grips, are at most this light.
BLACK = 0.35
# A gun counts as steel with black parts when at least these shares of it are.
MIN_STEEL = 0.3
MIN_BLACK = 0.15
# Pieces of either smaller than this share of the gun are only details.
MIN_PART = 0.05
# Openings in the gun smaller than this many pixels may close.
MIN_HOLE = 4
# A pixel is drawn for a thin part that covers this much of it.
MIN_THIN = 0.3
METAL, WOODEN, BLACKENED = range(3)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.47
CROSS = ndimage.generate_binary_structure(2, 1)


def _rgb(color: str) -> list[int]:
    return [int(color[i:i + 2], 16) for i in (0, 2, 4)]


def _oklab(rgb: np.ndarray) -> np.ndarray:
    """Colors as the eye sees them: lightness, green to red, blue to yellow."""
    c = rgb / 255.0
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    lms = c @ np.array([[0.4122214708, 0.2119034982, 0.0883024619],
                        [0.5363325363, 0.6806995451, 0.2817188376],
                        [0.0514459929, 0.1073969566, 0.6299787005]])
    return np.cbrt(lms) @ np.array([[0.2104542553, 1.9779984951, 0.0259040371],
                                    [0.7936177850, -2.4285922050, 0.7827717662],
                                    [-0.0040720468, 0.4505937099, -0.8086757660]])


def crop(cutout: Image.Image) -> Image.Image:
    """Cuts away everything outside the gun."""
    solid = np.asarray(cutout.getchannel("A")) > 127
    if not solid.any():
        raise SystemExit("No gun was found in the picture.")
    rows, columns = np.flatnonzero(solid.any(1)), np.flatnonzero(solid.any(0))
    return cutout.crop((columns[0], rows[0], columns[-1] + 1, rows[-1] + 1))


def _shrink(cutout: Image.Image, width: int) -> tuple[np.ndarray, np.ndarray]:
    """The gun at its final size: colors, and how much of each pixel it covers."""
    size = (width, max(1, round(cutout.height * width / cutout.width)))
    pixels = np.asarray(cutout).astype(np.float32)
    cover = pixels[..., 3] / 255.0
    # Weighting by cover keeps the photo's background out of the edges.
    channels = [pixels[..., i] * cover for i in range(3)] + [cover]
    small = np.dstack([np.asarray(Image.fromarray(c).resize(size, Image.Resampling.BOX)) for c in channels])
    return small[..., :3] / np.maximum(small[..., 3:], 1e-3), small[..., 3]


def _blur_inside(values: np.ndarray, inside: np.ndarray, sigma: float) -> np.ndarray:
    weight = ndimage.gaussian_filter(inside.astype(np.float32), sigma)
    return ndimage.gaussian_filter(np.where(inside, values, 0.0), sigma) / np.maximum(weight, 1e-3)


def _merge_patches(tone: np.ndarray, material: np.ndarray, inside: np.ndarray, smallest: int) -> np.ndarray:
    """Gives patches of one tone with fewer than `smallest` pixels the tone around them."""
    tone = tone.copy()
    for size in range(2, smallest + 1):
        for kind in np.unique(material[inside]):
            part = inside & (material == kind)
            for value in np.unique(tone[part]):
                patches, _ = ndimage.label(part & (tone == value))
                for patch, box in enumerate(ndimage.find_objects(patches), 1):
                    # One pixel more on each side, to see the neighbors.
                    box = tuple(slice(max(s.start - 1, 0), s.stop + 1) for s in box)
                    here = patches[box] == patch
                    if here.sum() >= size:
                        continue
                    ring = ndimage.binary_dilation(here, CROSS) & ~here & part[box]
                    if ring.any():
                        tone[box][here] = np.bincount(tone[box][ring]).argmax()
    return tone


def _holes(solid: np.ndarray, least: float) -> int:
    """How many openings of at least `least` pixels go through it, such as a trigger guard's."""
    pieces, count = ndimage.label(~np.pad(solid, 1))
    return int((np.bincount(pieces.ravel())[1:] >= least).sum()) - 1


def _mend(cutout: Image.Image, cover: np.ndarray) -> np.ndarray:
    """Which pixels are part of the gun. On a small one, a trigger guard can be thinner
    than a pixel and break up. Then the thin parts are drawn a full pixel wide.
    """
    inside = cover > 0.5
    solid = np.asarray(cutout.getchannel("A")) > 127
    size = solid.shape[1] / cover.shape[1]
    if _holes(inside, MIN_HOLE) >= _holes(solid, MIN_HOLE * size * size):
        return inside
    # What a disk a little wider than a pixel does not fit into is thin.
    reach = ndimage.distance_transform_edt(np.pad(solid, 1))[1:-1, 1:-1]
    thick = ndimage.distance_transform_edt(reach < size * 0.75) < size * 0.75
    thin = Image.fromarray(np.uint8(solid & ~thick) * 255).resize(inside.shape[::-1], Image.Resampling.BOX)
    return inside | (np.asarray(thin) > MIN_THIN * 255)


def _stock_line(wood: np.ndarray, inside: np.ndarray) -> np.ndarray:
    """The black line the AI draws around a wooden stock, which is not metal."""
    metal = inside & ~wood
    # Neither a barrel nor a receiver is this thin.
    thick = ndimage.binary_opening(metal, np.ones((STOCK_LINE + 1, STOCK_LINE + 1)))
    by_wood = ndimage.binary_dilation(wood, CROSS, iterations=STOCK_LINE)
    by_edge = ndimage.binary_dilation(~inside, CROSS, iterations=STOCK_LINE)
    return metal & ~thick & by_wood & by_edge


def _is_steel_and_black(photo: Image.Image, width: int) -> bool:
    """Whether the photo shows bright steel with large black parts, such as rubber grips."""
    rgb, cover = _shrink(crop(photo), width)
    metal = cover > 0.5
    light = _blur_inside(_oklab(rgb)[..., 0], metal, 0.8)
    bright = (light[metal] > BRIGHT).mean()
    black = (light[metal] < BLACK).mean()
    return bright > MIN_STEEL and black > MIN_BLACK


def _black_parts(light: np.ndarray, metal: np.ndarray) -> np.ndarray:
    """The black parts of a gun known to have both bright steel and black."""
    smooth = _blur_inside(light, metal, 0.5)
    # Halfway between the two, wherever the AI's painting put them.
    split = smooth[metal].mean()
    for _ in range(10):
        split = (smooth[metal & (smooth < split)].mean() + smooth[metal & (smooth >= split)].mean()) / 2.0
    dark = metal & (smooth < split)
    # Dark lines on the steel are shadows, and light spots on the grip are screws.
    for color in (True, False):
        pieces, count = ndimage.label(metal & (dark == color))
        for piece in range(1, count + 1):
            if (pieces == piece).sum() < MIN_PART * metal.sum():
                dark[pieces == piece] = not color
    return dark


def pixelate(cutout: Image.Image, style: Style, length: float = SCALE_LENGTH,
             photo: Image.Image | None = None, stock: bool = False) -> Image.Image:
    """`cutout` is a side view of the gun with a transparent background,
    and `length` how long the real one is, in centimeters.

    When it was painted by the AI, `photo` is the cutout it was painted from. The
    AI tends to darken bright steel, and only the photo shows what it was.
    `stock` says that it has a wooden stock, as a rifle does.
    """
    # The outline goes around the gun, so leave room for it.
    border = 1 if style.outline else 0
    rgb, cover = _shrink(crop(cutout), round(style.width * length / SCALE_LENGTH) - 2 * border)
    rgb = np.pad(rgb, ((1, 1), (1, 1), (0, 0)))
    inside = np.pad(_mend(crop(cutout), cover), 1)
    pieces, count = ndimage.label(inside)
    for piece in range(1, count + 1):
        if (pieces == piece).sum() < MIN_PIECE:
            inside[pieces == piece] = False

    lab = _oklab(rgb)
    warmth = _blur_inside(lab[..., 1] * 0.5 + lab[..., 2], inside, 0.7 * style.width / 96)
    material = np.where(inside & (warmth > WOOD_WARMTH), WOODEN, METAL)
    pieces, count = ndimage.label(material == WOODEN)
    for piece in range(1, count + 1):
        if (pieces == piece).sum() < (MIN_STOCK if stock else MIN_WOOD) * inside.sum():
            material[pieces == piece] = METAL
    light = lab[..., 0]
    if stock:
        line = _stock_line(material == WOODEN, inside)
        # It takes the shade of the wood beside it.
        rows, columns = ndimage.distance_transform_edt(material != WOODEN, return_distances=False, return_indices=True)
        light = np.where(line, light[rows, columns], light)
        material[line] = WOODEN
    steel = _is_steel_and_black(photo or cutout, style.width)
    if steel:
        material[_black_parts(light, inside & (material == METAL))] = BLACKENED
    light = light + style.detail * (light - _blur_inside(light, inside, 1.2))

    # Level each material on its own, so a dark photo and a bright one agree.
    tone = np.zeros(inside.shape, int)
    height, width = inside.shape
    pattern = np.tile(BAYER, (height // 4 + 1, width // 4 + 1))[:height, :width]
    for kind in (METAL, WOODEN, BLACKENED):
        part = inside & (material == kind)
        if not part.any():
            continue
        low, middle, high = np.percentile(light[part], (2, 50, 98))
        level = np.clip((light - low) / max(high - low, 1e-3), 0.0, 1.0)
        center = np.clip((middle - low) / max(high - low, 1e-3), 0.05, 0.95)
        bright = kind == METAL and (steel or middle >= BRIGHT)
        level = level ** (np.log(style.middle + (0.1 if bright else 0.0)) / np.log(center))
        if kind == METAL and not bright:
            # A broad light side on a dark gun is not a highlight. Keep it a little
            # below the two lightest tones, so small differences do not reach them.
            broad = np.percentile(level[part], 100 - MAX_SHINE)
            level = level * min(1.0, (1.0 - 2.4 / style.tones) / max(broad, 1e-3))
        steps = np.floor(level * style.tones + pattern * style.dither)
        tone = np.where(part, np.clip(steps, 0, style.tones - 1).astype(int), tone)

    tone = _merge_patches(tone, material, inside, style.patch)
    top = inside & ~np.roll(inside, 1, 0)
    bottom = inside & ~np.roll(inside, -1, 0) & ~top
    tone = np.clip(tone + style.rim * top - style.rim * bottom, 0, style.tones - 1)

    out = np.zeros((*inside.shape, 4), np.uint8)
    for kind, colors in enumerate((STAINLESS if steel else STEEL, WOOD, RUBBER)):
        # Spread the tones over the whole range, however few there are.
        ramp = [colors[round(i * (len(colors) - 1) / (style.tones - 1))] for i in range(style.tones)]
        part = inside & (material == kind)
        out[part] = np.array([[*_rgb(c), 255] for c in ramp], np.uint8)[tone[part]]
    if style.outline:
        out[ndimage.binary_dilation(inside, CROSS) & ~inside] = [*_rgb(OUTLINE), 255]
    return crop(Image.fromarray(out))
