#!/usr/bin/env python3
"""Turns a photo of a gun into pixel art for the game. See README.md.

    gun_art.py photos/m1911.jpg --name m1911 --length 21.6
    gun_art.py photos/m1911.jpg --name m1911 --length 21.6 --compare
"""

import argparse
import hashlib
from pathlib import Path

from PIL import Image, ImageDraw

import ai
from pixelate import crop, pixelate
from styles import STYLES

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "frontend"
# The AI's steps are kept here, so trying another style takes a moment.
WORK = HERE / "work"
DEFAULT_STYLE = "painted-medium"
# A redraw whose outline overlaps the photo's less than this is a different gun.
MIN_OVERLAP = 0.9
# The hotbar and the game's asphalt, to judge the art against.
BACKGROUNDS = ("141415", "2a2e38", "56823f")


def cutout_of(photo: Path, name: str, flip: bool, turn: float, no_wood: bool = False) -> Image.Image:
    """The gun from the photo, level and facing right."""
    path = WORK / f"{name}-cutout.png"
    if not path.exists() or path.stat().st_mtime < photo.stat().st_mtime:
        print("Cutting the gun out of the photo...", flush=True)
        WORK.mkdir(exist_ok=True)
        ai.cut_out(Image.open(photo)).save(path)
    gun = Image.open(path)
    if flip:
        gun = gun.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    if turn:
        gun = gun.rotate(turn, Image.Resampling.BICUBIC, expand=True)
    if no_wood:
        # Without color, a photo's warm tint cannot pass for wood.
        gun = Image.merge("RGBA", [gun.convert("L")] * 3 + [gun.getchannel("A")])
    return crop(gun)


def overlap(a: Image.Image, b: Image.Image) -> float:
    """How much of two guns' outlines agree, from 0 to 1."""
    size = (256, 256)
    one, two = (set_of(crop(gun).getchannel("A").resize(size)) for gun in (a, b))
    return len(one & two) / len(one | two)


def set_of(mask: Image.Image) -> set[int]:
    return {i for i, value in enumerate(mask.tobytes()) if value > 127}


def redraw_of(cutout: Image.Image, name: str, what: str, seed: int, again: bool) -> Image.Image:
    # Another photo, the same one turned differently, or another description
    # needs its own redraw.
    source = hashlib.sha256(cutout.tobytes() + what.encode()).hexdigest()[:8]
    path = WORK / f"{name}-redraw-{source}-{seed}.png"
    if again or not path.exists():
        print("Painting a simplified gun. This takes about ten minutes without a graphics card...", flush=True)
        ai.redraw(cutout, what, seed).save(path)
    painted = crop(Image.open(path))
    match = overlap(cutout, painted)
    print(f"The painted outline matches the photo's by {match:.0%}.")
    if match < MIN_OVERLAP:
        print("That is low. Compare the two in work/: if the AI changed the shape, try another --seed.")
    return painted


def compare(arts: dict[str, Image.Image], path: Path) -> None:
    """One sheet with every style: enlarged, and under that at real size on game colors."""
    zoom_to, gap, columns = 576, 24, 2
    enlarged = {name: art.resize([side * (zoom_to // art.width) for side in art.size], Image.Resampling.NEAREST)
                for name, art in arts.items()}
    big = max(art.height for art in enlarged.values())
    small = max(art.height for art in arts.values()) + 20
    row = 40 + big + 16 + small + 2 * gap
    rows = -(-len(arts) // columns)
    sheet = Image.new("RGB", (gap + columns * (zoom_to + gap), rows * row + gap), "#2b2c2e")
    draw = ImageDraw.Draw(sheet)
    for i, (name, art) in enumerate(arts.items()):
        x, y = gap + i % columns * (zoom_to + gap), gap + i // columns * row
        draw.text((x, y), f"{i + 1}. {name}", fill="white", font_size=28)
        draw.text((x + zoom_to, y + 8), f"{art.width} x {art.height}", fill="#a9b0b8", font_size=18, anchor="ra")
        sheet.paste(enlarged[name], (x, y + 40), enlarged[name])
        wide = zoom_to // len(BACKGROUNDS)
        for j, color in enumerate(BACKGROUNDS):
            left, top = x + j * wide, y + 40 + big + 16
            draw.rectangle((left, top, left + wide - 1, top + small - 1), fill=f"#{color}")
            sheet.paste(art, (left + (wide - art.width) // 2, top + (small - art.height) // 2), art)
    sheet.save(path)
    print(f"Wrote {path}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("photo", type=Path, help="a side view of the whole gun")
    parser.add_argument("--name", required=True, help="the file name of the finished art, such as m1911")
    parser.add_argument("--length", type=float, required=True, help="how long the real one is, in centimeters")
    parser.add_argument("--what", default="gun", help="what the AI is told it repaints, such as \"claw hammer\"")
    parser.add_argument("--folder", default="guns", help="the folder in frontend/ for the finished art")
    parser.add_argument("--style", choices=STYLES, default=DEFAULT_STYLE)
    parser.add_argument("--compare", action="store_true", help="draw every style side by side in work/ instead")
    parser.add_argument("--flip", action="store_true", help="mirror the photo, if the gun points left")
    parser.add_argument("--turn", type=float, default=0.0, help="degrees to turn the gun, counterclockwise, to level it")
    parser.add_argument("--no-wood", action="store_true", help="draw everything as metal, for guns with no wood on them")
    parser.add_argument("--stock", action="store_true", help="for guns with a wooden stock, such as rifles")
    parser.add_argument("--seed", type=int, default=1, help="another number paints another version")
    parser.add_argument("--again", action="store_true", help="paint again, even if this seed was painted before")
    args = parser.parse_args()

    cutout = cutout_of(args.photo, args.name, args.flip, args.turn, args.no_wood)
    chosen = STYLES if args.compare else {args.style: STYLES[args.style]}
    painted = None
    if any(style.redraw for style in chosen.values()):
        painted = redraw_of(cutout, args.name, args.what, args.seed, args.again)
    arts = {name: pixelate(painted if style.redraw else cutout, style, args.length, cutout, args.stock) for name, style in chosen.items()}
    if args.compare:
        for name, art in arts.items():
            art.save(WORK / f"{args.name}-{name}.png")
        compare(arts, WORK / f"{args.name}-styles.png")
    else:
        path = GAME / args.folder / f"{args.name}.png"
        path.parent.mkdir(exist_ok=True)
        arts[args.style].save(path)
        print(f"Wrote {path}")


if __name__ == "__main__":
    main()
